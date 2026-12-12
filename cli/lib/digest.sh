# `task digest`: the cards merged on a day, in one space or in every space,
# each with its title and the links to its pull requests, so that the human,
# and an agent, can read what shipped without opening each card or pull
# request. Sourced by cli/ocnus.
#
# A card is in a day's digest when ocnus's watch recorded its merge that
# day, in local time: its latest row of the day that is done with merged
# next and is not the end of a card closed before it was built
# (CLOSED_STEPS), as `task report` counts a merge (review.sh). Only that row
# counts, never who merged the pull requests or the answer before it, so a
# card the human merged on the forge and one ocnus merged are listed alike.
# Its pull requests are the links in that row's summary, where merge_record
# (merges.sh) writes them, `Merged on GitHub: <each URL>.`, or `Merged by
# ocnus on GitHub: <each URL>.` for a card ocnus merged itself. A sliced card's
# merge, recorded once its last slice merged (merge_whole, in handoff.sh),
# names that slice and no link: the slices' own lines carry them.
#
# The titles come from Linear, asked once for the day's cards, or once for
# each DIGEST_TITLES of them. With no key, or Linear out of reach, each card
# shows its ID alone and the digest says why: the rest of the digest needs
# neither curl nor jq. Nothing is kept: any day's digest is worked out from
# the store when it is asked for, so a merge the watch records late is in it
# all the same. It reads the store alone, through the log's view (log_view,
# in handoff.sh), and changes nothing.

DIGEST_USAGE='usage: ocnus task digest <space> [<day>] [--json], or: ocnus task digest --all [<day>] [--json]'

# The cards of the space $1 merged from the second $2 to the second $3,
# which $4 compares a merge's time with: < or <=, a line of JSON each:
#   {"space":"demo","card":"ABC-1","merged":"2026-11-28T10:00:00Z","pulls":["https://github.com/acme/api/pull/7"],"last_slice":null}
# pulls are the links in the merge row's summary, in the order it names
# them, each once: each word that starts with http:// or https:// once a (
# or a < before it is dropped, without the punctuation after it. last_slice
# is the slice a sliced card's merge names, null for any other card. A merge
# is counted only where it was recorded: one another machine recorded,
# which came here with a card's log, as a pickup carries the merge of a
# stack's slice below (stack_merged_sql, in stack.sh), says what that
# machine shipped, and its origin names it. With no store, it prints
# nothing.
#   digest_cards <space> <start> <end> <the comparison with the end>
digest_cards() {
  local at="cast(strftime('%s', at) as integer)"
  [ -e "$STORE" ] || return 0
  store "$STORE" "$(log_view "$1" ''),
    merges as (
      select max(id) as id from shown
      where status = 'done' and next = 'merged' and step not in ($CLOSED_STEPS_SQL) and origin is null
        and $at >= $2 and $at $4 $3
      group by card),
    words(id, n, word, rest) as (
      select m.id, 0, '', replace(coalesce(s.summary, ''), char(9), ' ') || ' '
      from merges m join shown s on s.id = m.id
      union all
      select id, n + 1, ltrim(substr(rest, 1, instr(rest, ' ') - 1), '(<'), substr(rest, instr(rest, ' ') + 1)
      from words where rest <> ''),
    links as (
      select id, rtrim(word, '.,;:!?)>''\"') as url, min(n) as n from words
      where word like 'http://_%' or word like 'https://_%'
      group by id, rtrim(word, '.,;:!?)>''\"'))
    select json_object('space', $(sql_str "$1"), 'card', s.card, 'merged', s.at,
        'pulls', json((select json_group_array(url) from (select url from links l where l.id = m.id order by n))),
        'last_slice', case when s.step = 'merged' and instr(s.summary, ', the last of ') > 1
          then substr(s.summary, 1, instr(s.summary, ',') - 1) end)
    from merges m join shown s on s.id = m.id;"
}

# How many cards one question to Linear asks the titles of: a day with more
# merged cards asks once for each this many. Each costs Linear 1.2 points,
# far under its cap of 10,000 a question.
DIGEST_TITLES=100
# The titles of some cards, by their team's key and their number, archived
# or not: a card that is done is archived once archiving is on. A card in
# Linear's trash comes back too, with the title it had. Each team's key and
# numbers are an and of their own in the filter's or: Linear joins the
# fields of one item of an or with or too, so {team, number} in one item
# would match every card of the team.
DIGEST_TITLES_QUERY='query($filter: IssueFilter, $first: Int) {
  issues(first: $first, filter: $filter, includeArchived: true) {
    nodes { identifier title }
  }
}'
# The titles of the cards in $1, a JSON list of cards as digest_cards prints
# them, as one JSON object of each ID Linear has to its title, with every
# control character made a space, as `task ls` shows titles. It stops, as
# die does, saying why on stderr, when curl, jq or a key is missing, or when
# Linear cannot be asked or its answer read. The Shipped section asks it on
# a timer, so it asks through the cache (linear_ask_cached, in
# linear-cache.sh).
#   digest_titles <the cards, as a JSON list>
digest_titles() {
  local key='' ids='' count=0 at=0 vars='' data='' titles='{}'
  linear_tools
  key=$(linear_saved_key) || exit 1
  ids=$(jq -c '[.[] | .card? | strings | ascii_upcase | select(test("^[A-Z][A-Z0-9]*-[0-9]+$"))] | unique' <<< "$1" 2>/dev/null) ||
    die "could not read the day's cards to ask Linear for their titles."
  count=$(jq -r 'length' <<< "$ids" 2>/dev/null) || count=0
  while [ "$at" -lt "${count:-0}" ]; do
    vars=$(jq -c --argjson at "$at" --argjson n "$DIGEST_TITLES" '.[$at:($at + $n)]
      | {first: length,
         filter: {or: (group_by(sub("-[0-9]+$"; ""))
           | map({and: [{team: {key: {eq: (.[0] | sub("-[0-9]+$"; ""))}}},
                         {number: {in: map(sub("^.*-"; "") | tonumber)}}]}))}}' <<< "$ids" 2>/dev/null) ||
      die "could not put a question to Linear together."
    data=$(linear_ask_cached "$key" "$DIGEST_TITLES_QUERY" "$vars") || exit 1
    # Judged by what jq prints: some versions exit zero on an empty answer,
    # and an answer with no list of cards is not Linear saying it has none.
    titles=$(jq -c --argjson titles "$titles" "$PLAIN_DEF"'
      if (.issues.nodes | type) != "array" then error("no list of cards")
      else $titles + ([.issues.nodes[] | select((.identifier | type) == "string" and (.title | type) == "string")
        | {key: .identifier, value: (.title | plain)}] | from_entries) end' <<< "$data" 2>/dev/null) || titles=
    case $titles in
      '{'*) ;;
      *) die "Linear's answer was not one ocnus can read. Something between this machine and Linear may be answering for it." ;;
    esac
    at=$((at + DIGEST_TITLES))
  done
  printf '%s\n' "$titles"
}

# SQL that reads the cards digest_cards printed, as the JSON list $1, with
# their titles, the JSON object $2, into the table ordered, newest merge
# first, each with n its place.
#   digest_tables <the cards, as a JSON list> <the titles, as a JSON object>
digest_tables() {
  printf '%s' "with cards as (
      select json_extract(value, '\$.space') as space, json_extract(value, '\$.card') as card,
        json_extract(value, '\$.merged') as merged, json_extract(value, '\$.pulls') as pulls,
        json_extract(value, '\$.last_slice') as last_slice,
        json_extract($(sql_str "$2"), '\$.\"' || json_extract(value, '\$.card') || '\"') as title
      from json_each($(sql_str "$1"))),
    ordered as (select *, row_number() over (order by merged desc, space, card) as n from cards)"
}

# The digest as one line of JSON: the spaces it covers, the day, its first
# second and the second it ends at in UTC, why the titles could not be read,
# or null, and each card.
#   digest_json <cards> <titles> <spaces, as SQL values> <day> <start> <end> <why the titles are missing>
digest_json() {
  store ':memory:' "$(digest_tables "$1" "$2")
    select json_object('spaces', json_array($3), 'day', $(sql_str "$4"),
      'from', strftime('%Y-%m-%dT%H:%M:%SZ', $5, 'unixepoch'), 'to', strftime('%Y-%m-%dT%H:%M:%SZ', $6, 'unixepoch'),
      'titles', $(sql_str "$7"),
      'cards', (select json_group_array(json_object('space', space, 'card', card, 'title', title, 'merged', merged,
            'pulls', json(pulls), 'last_slice', last_slice))
          from (select * from ordered order by n)));"
}

# The digest in words: a line for each card, newest merge first, with its
# space first when it covers every space, its ID, the time of its merge and
# its title, and a line under it for each of its pull requests, or for a
# sliced card the slice whose merge made it count as merged; then why the
# titles are missing, when they are. A day with no card merged says that
# nothing shipped.
#   digest_words <cards> <titles> <where: 'demo' or every space> <day> <so far: 1 or 0> <all: 1 or 0> <why the titles are missing>
digest_words() {
  local none=$3 when=$4
  [ "$6" = 0 ] || none='any space'
  [ "$5" = 0 ] || when="$when so far"
  store ':memory:' "$(digest_tables "$1" "$2"),
    widths as (select max(length(card)) as cw, max(length(space)) as sw from cards)
    select line from (
      select 0 as part, 0 as n, 0 as k, $(sql_str "Shipped in $3 on $when, newest first:") as line
      from (select count(*) as c from cards) where c > 0
      union all
      select 0, 0, 0, $(sql_str "Nothing shipped in $none on $when.")
      from (select count(*) as c from cards) where c = 0
      union all
      select 1, n, 0, rtrim(printf('  %s%-*s  merged %s  %s',
          case when $6 = 1 then printf('%-*s  ', sw, space) else '' end, cw, card,
          strftime('%H:%M', merged, 'localtime'), coalesce(title, '')))
      from ordered, widths
      union all
      select 1, n, 1 + p.key, '    ' || p.value
      from ordered, json_each(ordered.pulls) p
      union all
      select 1, n, 1, '    its last slice merged: ' || last_slice
      from ordered where last_slice is not null and json_array_length(pulls) = 0
      union all
      select 1, n, 1, '    no pull request named'
      from ordered where last_slice is null and json_array_length(pulls) = 0
      union all
      select 2, 0, 0, $(sql_str "Titles are not shown: $7.")
      from (select count(*) as c from cards) where c > 0 and $(sql_str "$7") is not null)
    order by part, n, k;"
}

# `task digest <space> [<day>] [--json]`, or `task digest --all [<day>]
# [--json]` for every space at once, in the order `space ls` lists them. The
# day is a local one, a date like 2026-11-29, today when none is given. A day
# that reaches now ends now, and holds a card merged this very second.
task_digest() {
  local json=0 all=0 a=''
  local args=()
  for a in "$@"; do
    case $a in
      --json) json=1 ;;
      --all) all=1 ;;
      -*) die "$DIGEST_USAGE" ;;
      *) args+=("$a") ;;
    esac
  done
  set -- ${args[@]+"${args[@]}"}
  local spaces='' day='' where=''
  if [ "$all" = 1 ]; then
    [ "$#" -le 1 ] || die "$DIGEST_USAGE"
    day=${1:-} where='every space'
    spaces=$(space_names)
  else
    [ -n "${1:-}" ] || die "$DIGEST_USAGE"
    space_named "$1" || die "there is no ocnus space called '$1'. See: ocnus space ls"
    [ "$#" -le 2 ] || die "$DIGEST_USAGE"
    day=${2:-} where="'$1'"
    spaces=$1
  fi
  have_sqlite || die "$SQLITE is not installed, so no hand-offs have been recorded on this machine."
  local now='' start='' end='' op='<' sofar=0
  now=$(date +%s)
  if [ -z "$day" ]; then
    day=$(store ':memory:' "select date($now, 'unixepoch', 'localtime');") && [ -n "$day" ] ||
      die "could not work out today's date."
  fi
  host_day "$day" || die "'$day' is not a day: give a date like 2026-11-29, or none for today."
  start=$DAY_START end=$DAY_END
  [ "$start" -le "$now" ] || die "'$day' has not started yet, so no card has merged on it."
  if [ "$end" -gt "$now" ]; then end=$now op='<=' sofar=1; fi

  local space='' found='' cards='' names=''
  while IFS= read -r space; do
    [ -n "$space" ] || continue
    names="$names${names:+, }$(sql_str "$space")"
    found=$(digest_cards "$space" "$start" "$end" "$op") ||
      die "could not read the hand-offs in $STORE. It may not be ocnus's store."
    [ -z "$found" ] || cards="$cards${cards:+,}${found//$'\n'/,}"
  done <<< "$spaces"

  # The titles, when a card merged: why they are missing is the first
  # sentence of what stopped the question.
  local titles='{}' why='' said=''
  if [ -n "$cards" ]; then
    if said=$(digest_titles "[$cards]" 2>&1); then
      case $said in '{'*) titles=$said ;; *) why=$(first_sentence "$said") ;; esac
    else
      why=$(first_sentence "$said")
      [ -n "$why" ] || why='Linear could not be asked'
    fi
  fi
  if [ "$json" = 1 ]; then
    digest_json "[$cards]" "$titles" "$names" "$day" "$start" "$end" "$why" || die "could not put the digest together."
  else
    digest_words "[$cards]" "$titles" "$where" "$day" "$sofar" "$all" "$why" || die "could not put the digest together."
  fi
}
