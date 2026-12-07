# `task report`: how much of the human's time the cards merged in a period
# took, from the hand-off log. Sourced by cli/ocnus.
#
# For each card merged in the period, in one space or in every space, it
# gives the review rounds the card took to pass, the risk tier its review
# step set, the questions it asked the human and the time it spent waiting
# on them, then the totals for the period, so that a change to the
# lifecycle can be shown to save the human's time rather than move it. It
# reads the hand-off store alone, through the
# log's view (log_view, in handoff.sh), which times each row and marks the
# human's answer to a question as a wait, and changes nothing.

REPORT_USAGE='usage: ocnus task report <space> [<period>] [--json], or: ocnus task report --all [<period>] [--json]'

# What a card counts in the report, from its rows up to its merge in the
# period, which is its latest row that is done with merged next and not the
# end of a card closed before it was built (CLOSED_STEPS): a pull request's
# merge, or the merge of a sliced card's last slice, whose step is merged.
#   - rounds: the review step's done rows up to and including its first done
#     with pr next, when it passed. A round after that, such as once the
#     default branch was merged in, counts for nothing. null for a card with
#     no review of its own, such as a sliced card.
#   - risk: the tier, high, normal or low, of its last review done row that
#     has one: the review step sets it each round from the files the change
#     touches (sdlc-review). null for a card with no such row, such as one
#     reviewed before the review step set a tier, or a sliced card.
#   - questions: its needs-human rows, from every step.
#   - waited_seconds: the time from each question to its answer, all added
#     up: the log's wait rows.
# It prints a line of JSON for each card of the space $1 merged from the
# second $2 to the second $3, which $4 compares a merge's time with: < or <=.
# With no store, it prints nothing.
#   report_cards <space> <start> <end> <the comparison with the end>
report_cards() {
  local at="cast(strftime('%s', at) as integer)"
  [ -e "$STORE" ] || return 0
  store "$STORE" "$(log_view "$1" ''),
    merges as (
      select card, max(id) as id from shown
      where status = 'done' and next = 'merged' and step not in ($CLOSED_STEPS_SQL)
        and $at >= $2 and $at $4 $3
      group by card),
    passes as (
      select m.card as card, m.id as merge,
        coalesce((select min(p.id) from shown p where p.card = m.card and p.step = 'review'
          and p.status = 'done' and p.next = 'pr' and p.id < m.id), m.id) as passed
      from merges m)
    select json_object('space', $(sql_str "$1"), 'card', p.card, 'merged', s.at,
        'rounds', (select nullif(count(*), 0) from shown r where r.card = p.card and r.step = 'review'
          and r.status = 'done' and r.id <= p.passed),
        'risk', (select k.risk from shown k where k.card = p.card and k.step = 'review' and k.status = 'done'
          and k.risk is not null and k.id < p.merge order by k.id desc limit 1),
        'questions', (select count(*) from shown q where q.card = p.card and q.status = 'needs-human'
          and q.id < p.merge),
        'waited_seconds', (select coalesce(sum(w.seconds), 0) from shown w where w.card = p.card
          and w.kind = 'wait' and w.id < p.merge))
    from passes p join shown s on s.id = p.merge;"
}

# SQL that reads the cards report_cards printed, as the JSON list $1, into
# the table ordered, newest merge first, each with n its place, and works
# out the table totals: how many cards, how many had a review and the
# rounds they took, and the questions and the waits of them all.
#   report_tables <the cards, as a JSON list>
report_tables() {
  printf '%s' "with cards as (
      select json_extract(value, '\$.space') as space, json_extract(value, '\$.card') as card,
        json_extract(value, '\$.merged') as merged, json_extract(value, '\$.rounds') as rounds,
        json_extract(value, '\$.risk') as risk,
        json_extract(value, '\$.questions') as questions, json_extract(value, '\$.waited_seconds') as waited
      from json_each($(sql_str "$1"))),
    ordered as (select *, row_number() over (order by merged desc, space, card) as n from cards),
    totals as (
      select count(*) as cards, count(rounds) as reviewed, coalesce(sum(rounds), 0) as rounds,
        coalesce(sum(questions), 0) as questions, coalesce(sum(waited), 0) as waited
      from cards)"
}

# The report as one line of JSON: the spaces it covers, the period, as it
# was given and as its first second and the second it ends at in UTC, each
# card, and the totals. A total per card, or per reviewed card, is null
# when there is no card to divide by.
#   report_json <cards> <spaces, as SQL values> <period> <start> <end>
report_json() {
  store ':memory:' "$(report_tables "$1")
    select json_object('spaces', json_array($2), 'period', $(sql_str "$3"),
      'from', strftime('%Y-%m-%dT%H:%M:%SZ', $4, 'unixepoch'), 'to', strftime('%Y-%m-%dT%H:%M:%SZ', $5, 'unixepoch'),
      'cards', (select json_group_array(json_object('space', space, 'card', card, 'merged', merged,
            'rounds', rounds, 'risk', risk, 'questions', questions, 'waited_seconds', waited, 'waited', $(sql_took waited)))
          from (select * from ordered order by n)),
      'totals', (select json_object('cards', cards, 'reviewed', reviewed, 'rounds', rounds,
            'rounds_per_reviewed', case when reviewed > 0 then round(rounds * 1.0 / reviewed, 2) end,
            'questions', questions,
            'questions_per_card', case when cards > 0 then round(questions * 1.0 / cards, 2) end,
            'waited_seconds', waited, 'waited', $(sql_took waited),
            'waited_per_card_seconds', case when cards > 0 then waited / cards end,
            'waited_per_card', case when cards > 0 then $(sql_took '(waited / cards)') end)
          from totals));"
}

# The report in words: a line for each card, newest merge first, with its
# space first when it covers every space, then the totals; or a line that
# says no card merged in the period.
#   report_words <cards> <where: 'demo' or every space> <period> <start> <end> <all: 1 or 0>
report_words() {
  local from="strftime('%Y-%m-%d %H:%M', $4, 'unixepoch', 'localtime')"
  local to="strftime('%Y-%m-%d %H:%M', $5, 'unixepoch', 'localtime')" none=$2
  [ "$6" = 0 ] || none='any space'
  store ':memory:' "$(report_tables "$1"),
    widths as (select max(length(card)) as cw, max(length(space)) as sw from cards)
    select line from (
      select 0 as part, 0 as n,
        $(sql_str "Cards merged in $2 from ") || $from || ' to ' || $to || $(sql_str " ($3), newest first:") as line
      from totals where cards > 0
      union all
      select 0, 0, $(sql_str "No card merged in $none from ") || $from || ' to ' || $to || $(sql_str " ($3).")
      from totals where cards = 0
      union all
      select 1, n, printf('  %s%-*s  merged %s  %-16s  %-12s  %-12s  %s',
          case when $6 = 1 then printf('%-*s  ', sw, space) else '' end, cw, card,
          strftime('%Y-%m-%d %H:%M', merged, 'localtime'),
          case when rounds is null then 'not reviewed' when rounds = 1 then '1 review round'
            else rounds || ' review rounds' end,
          case when risk is null then 'no risk tier' else risk || ' risk' end,
          case questions when 0 then 'no question' when 1 then '1 question' else questions || ' questions' end,
          case when waited = 0 then 'no wait' else 'waited ' || $(sql_took waited) end)
      from ordered, widths
      union all
      select 2, 0, 'In all, ' || cards || case cards when 1 then ' card:' else ' cards:' end
      from totals where cards > 0
      union all
      select 2, 1, '  review rounds to pass  ' || case when reviewed = 0 then 'no card was reviewed'
          else rounds || ' over ' || reviewed || case reviewed when 1 then ' reviewed card' else ' reviewed cards' end
            || ', ' || printf('%.1f', rounds * 1.0 / reviewed) || ' per reviewed card' end
      from totals where cards > 0
      union all
      select 2, 2, '  questions              ' || questions || ', ' || printf('%.1f', questions * 1.0 / cards) || ' per card'
      from totals where cards > 0
      union all
      select 2, 3, '  waiting on the human   ' || $(sql_took waited) || ', ' || $(sql_took '(waited / cards)') || ' per card'
      from totals where cards > 0)
    order by part, n;"
}

# `task report <space> [<period>] [--json]`, or `task report --all
# [<period>] [--json]` for every space at once, in the order `space ls`
# lists them. The period takes the words `host report` takes (period_bounds,
# in host.sh), 30 days back from now when none is given. A period that
# reaches now ends now, and holds a card merged this very second.
task_report() {
  local json=0 all=0 a
  local args=()
  for a in "$@"; do
    case $a in
      --json) json=1 ;;
      --all) all=1 ;;
      -*) die "$REPORT_USAGE" ;;
      *) args+=("$a") ;;
    esac
  done
  set -- ${args[@]+"${args[@]}"}
  local spaces period where
  if [ "$all" = 1 ]; then
    [ "$#" -le 1 ] || die "$REPORT_USAGE"
    period=${1:-30d} where='every space'
    spaces=$(space_names)
  else
    [ -n "${1:-}" ] || die "$REPORT_USAGE"
    space_named "$1" || die "there is no ocnus space called '$1'. See: ocnus space ls"
    [ "$#" -le 2 ] || die "$REPORT_USAGE"
    period=${2:-30d} where="'$1'"
    spaces=$1
  fi
  have_sqlite || die "$SQLITE is not installed, so no hand-offs have been recorded on this machine."
  period_bounds "$period"
  local start=$PERIOD_START end=$PERIOD_END op='<'
  [ "$start" -lt "$PERIOD_NOW" ] || die "'$period' has not started yet, so no card has merged in it."
  if [ "$end" -ge "$PERIOD_NOW" ]; then end=$PERIOD_NOW op='<='; fi

  local space found cards='' names=''
  while IFS= read -r space; do
    [ -n "$space" ] || continue
    names="$names${names:+, }$(sql_str "$space")"
    found=$(report_cards "$space" "$start" "$end" "$op") ||
      die "could not read the hand-offs in $STORE. It may not be ocnus's store."
    [ -z "$found" ] || cards="$cards${cards:+,}${found//$'\n'/,}"
  done <<< "$spaces"
  if [ "$json" = 1 ]; then
    report_json "[$cards]" "$names" "$period" "$start" "$end" || die "could not put the report together."
  else
    report_words "[$cards]" "$where" "$period" "$start" "$end" "$all" || die "could not put the report together."
  fi
}
