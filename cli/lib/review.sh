# `task report`: how much of the human's time the cards merged in a period
# took, from the hand-off log; `task findings`: the findings the review step
# recorded on a space's cards in one repo; `task miss`, which records a card
# whose merged work needed a fix or a revert; and `task replay`, which runs
# the review step's defect pass again on the work each miss merged, and says
# which of the bugs it finds now. Sourced by cli/ocnus.
#
# For each card merged in the period, in one space or in every space, it
# gives the review rounds the card took to pass, the risk tier its review
# step set, the questions it asked the human, the time it spent waiting on
# them and the misses recorded on it, then the totals for the period, so
# that a change to the lifecycle can be shown to save the human's time
# rather than move it, and not at the cost of bugs. It reads the hand-off
# store alone, through the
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
#   - misses: each miss recorded on the card (task_miss), oldest first,
#     whenever it was recorded, with when, the repo, the file and the line,
#     the card that fixed it or the commit that reverted it, and the pull
#     request the bug came in by; none when $5 says the store has no misses
#     table.
# It prints a line of JSON for each card of the space $1 merged from the
# second $2 to the second $3, which $4 compares a merge's time with: < or <=,
# whose merge was recorded on this machine, as digest_cards counts one
# (digest.sh). With no store, it prints nothing.
#   report_cards <space> <start> <end> <the comparison with the end> <misses kept: 1 or 0>
report_cards() {
  local at="cast(strftime('%s', at) as integer)" misses="'[]'"
  [ -e "$STORE" ] || return 0
  [ "$5" != 1 ] || misses="coalesce((select json_group_array(json_object('at', at, 'repo', repo, 'path', path,
      'line', line, 'fix', fix, 'revert', revert, 'pull', pull))
    from (select * from misses where space = $(sql_str "$1") and card = p.card order by id)), '[]')"
  store "$STORE" "$(log_view "$1" ''),
    merges as (
      select card, max(id) as id from shown
      where status = 'done' and next = 'merged' and step not in ($CLOSED_STEPS_SQL) and origin is null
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
          and w.kind = 'wait' and w.id < p.merge),
        'misses', json($misses))
    from passes p join shown s on s.id = p.merge;"
}

# SQL that reads the cards report_cards printed, as the JSON list $1, into
# the table ordered, newest merge first, each with n its place, and works
# out the table totals: how many cards, how many had a review and the
# rounds they took, and the questions, the waits and the misses of them all.
#   report_tables <the cards, as a JSON list>
report_tables() {
  printf '%s' "with cards as (
      select json_extract(value, '\$.space') as space, json_extract(value, '\$.card') as card,
        json_extract(value, '\$.merged') as merged, json_extract(value, '\$.rounds') as rounds,
        json_extract(value, '\$.risk') as risk,
        json_extract(value, '\$.questions') as questions, json_extract(value, '\$.waited_seconds') as waited,
        json_extract(value, '\$.misses') as misses, json_array_length(value, '\$.misses') as missed
      from json_each($(sql_str "$1"))),
    ordered as (select *, row_number() over (order by merged desc, space, card) as n from cards),
    totals as (
      select count(*) as cards, count(rounds) as reviewed, coalesce(sum(rounds), 0) as rounds,
        coalesce(sum(questions), 0) as questions, coalesce(sum(waited), 0) as waited,
        coalesce(sum(missed), 0) as missed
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
            'rounds', rounds, 'risk', risk, 'questions', questions, 'waited_seconds', waited, 'waited', $(sql_took waited),
            'misses', json(misses)))
          from (select * from ordered order by n)),
      'totals', (select json_object('cards', cards, 'reviewed', reviewed, 'rounds', rounds,
            'rounds_per_reviewed', case when reviewed > 0 then round(rounds * 1.0 / reviewed, 2) end,
            'questions', questions,
            'questions_per_card', case when cards > 0 then round(questions * 1.0 / cards, 2) end,
            'waited_seconds', waited, 'waited', $(sql_took waited),
            'waited_per_card_seconds', case when cards > 0 then waited / cards end,
            'waited_per_card', case when cards > 0 then $(sql_took '(waited / cards)') end,
            'misses', missed,
            'misses_per_card', case when cards > 0 then round(missed * 1.0 / cards, 2) end)
          from totals));"
}

# The report in words: a line for each card, newest merge first, with its
# space first when it covers every space, and a line under it for each of
# its misses, then the totals; or a line that says no card merged in the
# period.
#   report_words <cards> <where: 'demo' or every space> <period> <start> <end> <all: 1 or 0>
report_words() {
  local from="strftime('%Y-%m-%d %H:%M', $4, 'unixepoch', 'localtime')"
  local to="strftime('%Y-%m-%d %H:%M', $5, 'unixepoch', 'localtime')" none=$2
  [ "$6" = 0 ] || none='any space'
  store ':memory:' "$(report_tables "$1"),
    widths as (select max(length(card)) as cw, max(length(space)) as sw from cards)
    select line from (
      select 0 as part, 0 as n, 0 as k,
        $(sql_str "Cards merged in $2 from ") || $from || ' to ' || $to || $(sql_str " ($3), newest first:") as line
      from totals where cards > 0
      union all
      select 0, 0, 0, $(sql_str "No card merged in $none from ") || $from || ' to ' || $to || $(sql_str " ($3).")
      from totals where cards = 0
      union all
      select 1, n, 0, printf('  %s%-*s  merged %s  %-16s  %-12s  %-12s  %s',
          case when $6 = 1 then printf('%-*s  ', sw, space) else '' end, cw, card,
          strftime('%Y-%m-%d %H:%M', merged, 'localtime'),
          case when rounds is null then 'not reviewed' when rounds = 1 then '1 review round'
            else rounds || ' review rounds' end,
          case when risk is null then 'no risk tier' else risk || ' risk' end,
          case questions when 0 then 'no question' when 1 then '1 question' else questions || ' questions' end,
          case when waited = 0 then 'no wait' else 'waited ' || $(sql_took waited) end)
      from ordered, widths
      union all
      select 1, n, 1 + m.key, '    miss: ' || json_extract(m.value, '\$.repo') || '/' || json_extract(m.value, '\$.path')
          || ':' || json_extract(m.value, '\$.line') || ', '
          || case when json_extract(m.value, '\$.fix') is not null then 'fixed by ' || json_extract(m.value, '\$.fix')
            else 'reverted by ' || json_extract(m.value, '\$.revert') end
          || coalesce(', in ' || json_extract(m.value, '\$.pull'), '')
      from ordered, json_each(ordered.misses) m
      union all
      select 2, 0, 0, 'In all, ' || cards || case cards when 1 then ' card:' else ' cards:' end
      from totals where cards > 0
      union all
      select 2, 1, 0, '  review rounds to pass  ' || case when reviewed = 0 then 'no card was reviewed'
          else rounds || ' over ' || reviewed || case reviewed when 1 then ' reviewed card' else ' reviewed cards' end
            || ', ' || printf('%.1f', rounds * 1.0 / reviewed) || ' per reviewed card' end
      from totals where cards > 0
      union all
      select 2, 2, 0, '  questions              ' || questions || ', ' || printf('%.1f', questions * 1.0 / cards) || ' per card'
      from totals where cards > 0
      union all
      select 2, 3, 0, '  waiting on the human   ' || $(sql_took waited) || ', ' || $(sql_took '(waited / cards)') || ' per card'
      from totals where cards > 0
      union all
      select 2, 4, 0, '  misses                 ' || missed || ', ' || printf('%.1f', missed * 1.0 / cards) || ' per card'
      from totals where cards > 0)
    order by part, n, k;"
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

  local space found cards='' names='' kept=0
  if misses_kept; then kept=1; fi
  while IFS= read -r space; do
    [ -n "$space" ] || continue
    names="$names${names:+, }$(sql_str "$space")"
    found=$(report_cards "$space" "$start" "$end" "$op" "$kept") ||
      die "could not read the hand-offs in $STORE. It may not be ocnus's store."
    [ -z "$found" ] || cards="$cards${cards:+,}${found//$'\n'/,}"
  done <<< "$spaces"
  if [ "$json" = 1 ]; then
    report_json "[$cards]" "$names" "$period" "$start" "$end" || die "could not put the report together."
  else
    report_words "[$cards]" "$where" "$period" "$start" "$end" "$all" || die "could not put the report together."
  fi
}

FINDINGS_USAGE='usage: ocnus task findings <space> <repo>'

# The findings the review step recorded on the cards of the space $1 in the
# repo $2, a line each: its card, the time of its round, its grade and its
# class of bug. Each review done row's findings: line holds its round's
# findings, as <Grade> <repo>: <class of bug>, separated by | (task_handoff,
# in handoff.sh), which a recursive table splits into items. A class a card
# found in two rounds is one finding, at its later round. Newest first, and
# within a round most severe first. It reads the store through the log's
# view (log_view, in handoff.sh), which gives a store made before the
# findings line the column, as null, so that it reads as having none, and
# changes nothing. With no store, it prints nothing.
#   findings_lines <space> <repo>
findings_lines() {
  [ -e "$STORE" ] || return 0
  store "$STORE" "$(log_view "$1" ''),
    reviewed as (
      select id, findings || '|' as rest from shown
      where step = 'review' and status = 'done' and findings is not null),
    items(id, item, rest) as (
      select id, null, rest from reviewed
      union all
      select id, trim(substr(rest, 1, instr(rest, '|') - 1)), substr(rest, instr(rest, '|') + 1)
      from items where rest <> ''),
    parsed as (
      select id, substr(item, 1, instr(item, ' ') - 1) as grade,
        substr(item, instr(item, ' ') + 1, instr(item, ':') - instr(item, ' ') - 1) as repo,
        trim(substr(item, instr(item, ':') + 1)) as class
      from items where instr(item, ' ') > 0 and instr(item, ':') > instr(item, ' ')),
    kept as (
      select s.card as card, p.grade as grade, p.class as class, max(p.id) as id
      from parsed p join shown s on s.id = p.id
      where p.repo = $(sql_str "$2") and p.class <> ''
      group by s.card, p.grade, p.class),
    widths as (select max(length(card)) as cw from kept)
    select printf('  %-*s  %s  %-9s  %s', cw, k.card, strftime('%Y-%m-%d %H:%M', s.at, 'localtime'), k.grade, k.class)
    from kept k join shown s on s.id = k.id, widths
    order by k.id desc, case k.grade when 'Critical' then 0 when 'Important' then 1 else 2 end, k.class;"
}

# `task findings <space> <repo>`: the findings the review step recorded on
# the space's cards in the repo, newest first, so that it can tell a finding
# of the same kind as one an earlier card had (sdlc-review). The repo is a
# folder's name, as the findings: line gives it.
task_findings() {
  [ "$#" -eq 2 ] || die "$FINDINGS_USAGE"
  local space=$1 repo=$2 found
  case $repo in '' | -* | *[!A-Za-z0-9._-]*) die "$FINDINGS_USAGE" ;; esac
  space_named "$space" || die "there is no ocnus space called '$space'. See: ocnus space ls"
  have_sqlite || die "$SQLITE is not installed, so no hand-offs have been recorded on this machine."
  found=$(findings_lines "$space" "$repo") ||
    die "could not read the hand-offs in $STORE. It may not be ocnus's store."
  if [ -z "$found" ]; then
    say "No findings recorded on any card in the repo $repo of '$space'."
    return 0
  fi
  say "Findings recorded on cards in the repo $repo of '$space', newest first:"
  printf '%s\n' "$found"
}

MISS_USAGE='usage: ocnus task miss <space> <card> --at <repo>/<path>:<line> (--fix <card> | --revert <commit>)'

# A miss is a card whose merged work turned out to need a fix or a revert,
# with where the bug was. Each is a row of the misses table of the hand-off
# store, made on its first use, as brief_keep (brief.sh) makes the briefs
# table: when it was recorded, the space, the card, the repo, the file from
# the repo's root and the line of the bug, the card that fixed it or the
# commit that reverted it, and the card's pull request in that repo, null
# when its merge names none there. `task report` gives each merged card's
# misses, beside the time the review step saves.

# Does the store have the misses table? It is made only to record a miss, so
# a store without it has none, and what only reads never makes it.
misses_kept() {
  local n
  [ -e "$STORE" ] || return 1
  n=$(store "$STORE" "select count(*) from sqlite_master where type = 'table' and name = 'misses';") || return 1
  [ "$n" = 1 ]
}

# The pull request of the card's merge in the repo at $1: the URL in the
# merge's summary $2, as merge_record (merges.sh) writes it, `Merged on
# <forge>: <each URL>.`, or `Merged by ocnus on <forge>: <each URL>.` for a
# card ocnus merged itself, whose repo is the repo's origin on the forge
# (forge_repo and forge_pull, in forge.sh), in any case, as GitHub and
# GitLab take them. It sets MISS_PULL to it, or leaves it empty when there
# is none, and says why in MISS_WHY.
#   miss_pull <the repo's folder> <the merge's summary>
MISS_PULL='' MISS_WHY=''
miss_pull() {
  local word words=() repo
  MISS_PULL='' MISS_WHY=''
  if ! forge_repo "$1"; then
    MISS_WHY=$FORGE_WHY
    return 0
  fi
  repo=$(printf '%s' "$FORGE_REPO" | tr '[:upper:]' '[:lower:]')
  read -ra words <<< "$2"
  for word in ${words[@]+"${words[@]}"}; do
    word=${word#'('}
    while :; do
      case $word in *[.,\;\)]) word=${word%?} ;; *) break ;; esac
    done
    forge_pull "$word" || continue
    [ "$(printf '%s' "$FORGE_PULL_REPO" | tr '[:upper:]' '[:lower:]')" = "$repo" ] || continue
    MISS_PULL=$word
    return 0
  done
  MISS_WHY="its merge names no $FORGE_PULL of $FORGE_REPO"
}

# `task miss <space> <card> --at <repo>/<path>:<line> (--fix <card> |
# --revert <commit>)`: record that the card's merged work needed a fix or a
# revert, with the file and line of the bug, so that `task report` counts
# the misses beside the time the review step saves. The card must have its
# merge recorded in the space, as report_cards takes one, and the repo must
# be one of the space's. What it refuses, it says why, and records nothing.
task_miss() {
  local space='' card='' at='' fix='' revert='' args=()
  while [ "$#" -gt 0 ]; do
    case $1 in
      --at | --fix | --revert)
        [ "$#" -ge 2 ] || die "$MISS_USAGE"
        case $1 in
          --at) [ -z "$at" ] || die "$MISS_USAGE"; at=$2 ;;
          --fix) [ -z "$fix" ] || die "$MISS_USAGE"; fix=$2 ;;
          --revert) [ -z "$revert" ] || die "$MISS_USAGE"; revert=$2 ;;
        esac
        shift 2
        ;;
      -*) die "$MISS_USAGE" ;;
      *) args+=("$1"); shift ;;
    esac
  done
  [ "${#args[@]}" -eq 2 ] && [ -n "$at" ] || die "$MISS_USAGE"
  space=${args[0]} card=${args[1]}
  space_named "$space" || die "there is no ocnus space called '$space'. See: ocnus space ls"
  [[ $card =~ $CARD_RE ]] || die "'$card' is not a card ID like ABC-122."
  card=$(printf '%s' "$card" | tr '[:lower:]' '[:upper:]')

  # Where the bug was: the repo's folder name, the file from the repo's
  # root, and the line, from 1.
  local at_re='^([A-Za-z0-9._-]+)/([^/[:cntrl:]][^[:cntrl:]]*):([1-9][0-9]*)$'
  [[ $at =~ $at_re ]] ||
    die "'--at $at' is not where a bug was. Give the repo's folder name, the file from the repo's root and the line, as in --at api/app/orders.py:31. Nothing was recorded."
  local repo=${BASH_REMATCH[1]} path=${BASH_REMATCH[2]} line=${BASH_REMATCH[3]}

  # What put it right: a card that fixed it, or a commit that reverted it.
  if [ -n "$fix" ] && [ -n "$revert" ]; then
    die "give either --fix <card> or --revert <commit>, not both: a miss is put right by one card that fixed it or by one commit that reverted it. Nothing was recorded."
  fi
  if [ -z "$fix" ] && [ -z "$revert" ]; then
    die "give what put the miss right: --fix <card>, the card that fixed it, or --revert <commit>, the commit that reverted it. Nothing was recorded."
  fi
  if [ -n "$fix" ]; then
    [[ $fix =~ $CARD_RE ]] || die "'--fix $fix' is not a card ID like ABC-122. Nothing was recorded."
    fix=$(printf '%s' "$fix" | tr '[:lower:]' '[:upper:]')
  else
    local hex_re='^[0-9A-Fa-f]{7,40}$'
    [[ $revert =~ $hex_re ]] ||
      die "'--revert $revert' is not a commit: give its hash, 7 to 40 hex characters, as in --revert 1a2b3c4. Nothing was recorded."
    revert=$(printf '%s' "$revert" | tr '[:upper:]' '[:lower:]')
  fi

  # The repo, one of the space's.
  local dir r folder='' names=''
  dir=$(space_dir "$space")
  while IFS= read -r r; do
    [ -n "$r" ] || continue
    names="$names${names:+, }${r##*/}"
    [ "${r##*/}" != "$repo" ] || folder=$r
  done < <(space_repos "$dir")
  [ -n "$folder" ] ||
    die "'$repo' is not one of the repos of '$space'${names:+ ($names)}, so a bug cannot have been there. Nothing was recorded."

  have_sqlite || die "$SQLITE is not installed, so no hand-offs have been recorded on this machine, and no miss can be."
  # The card's merge, as report_cards takes one: its latest row done with
  # merged next that is not the end of a card closed before it was built,
  # or the merge of a sliced card's last slice, whose step is merged. found
  # is the machine that recorded it, its origin, empty for this one, then
  # :merged: and its summary. A merge another machine recorded, which came
  # here with a stack's log (stack_merged_sql, in stack.sh), is in that
  # machine's report, not this one's, so its miss goes there. A store made
  # before the origin column has only rows recorded here.
  local s c found='' origin="''"
  s=$(sql_str "$space") c=$(sql_str "$card")
  if [ -e "$STORE" ]; then
    case " $(store_added) " in *" origin "*) origin="coalesce(origin, '')" ;; esac
    found=$(store "$STORE" "select $origin || ':merged:' || coalesce(summary, '') from handoffs
      where space = $s and card = $c
        and ((status = 'done' and next = 'merged' and step not in ($CLOSED_STEPS_SQL)) or step = 'merged')
      order by id desc limit 1;") || die "could not read the hand-offs in $STORE. It may not be ocnus's store."
  fi
  case $found in
    :merged:*) ;;
    *:merged:*) die "$card's merge was recorded on ${found%%:merged:*}, which shipped it, and came here only with a stack handed over, so its misses go in that machine's report: record this one there. Nothing was recorded." ;;
    *) die "$card has no merge recorded in '$space', so its work cannot have missed anything yet: a miss is a bug in work that has merged (see: ocnus task log $space $card). Nothing was recorded." ;;
  esac

  local pull
  miss_pull "$folder" "${found#*:merged:}"
  pull=$MISS_PULL
  store "$STORE" "create table if not exists misses (
      id integer primary key, at text not null, space text not null, card text not null,
      repo text not null, path text not null, line integer not null, fix text, revert text, pull text);
    insert into misses (at, space, card, repo, path, line, fix, revert, pull)
    values ($(sql_str "$(date -u +%Y-%m-%dT%H:%M:%SZ)"), $s, $c, $(sql_str "$repo"), $(sql_str "$path"), $line,
      $(sql_str "$fix"), $(sql_str "$revert"), $(sql_str "$pull"));" ||
    die "the miss was not recorded: could not write to $STORE."
  local by
  if [ -n "$fix" ]; then by="fixed by $fix"; else by="reverted by $revert"; fi
  say "Recorded a miss on $card in '$space': $repo/$path:$line, $by${pull:+, in $pull}."
  [ -n "$pull" ] ||
    say "  note      recorded without the $FORGE_PULL the bug came in by, since none was found in $repo: $MISS_WHY."
}

REPLAY_USAGE='usage: ocnus task replay <space> [<card>] [--json], or: ocnus task replay --all [<card>] [--json]'
# How many lines from a miss's line a finding may be on and still be its bug.
REPLAY_NEAR=5

# `task replay` runs the review step's defect pass again on the work each
# miss merged, so that a change to the review step, its skill, its prompt or
# its model, is judged by how many of the bugs it let through before it
# finds now. For each miss, oldest first, it asks the forge for the commit
# that merged the miss's pull request (forge_merge_commit, in forge.sh),
# fetches it into the space's repo, and makes a worktree of it, detached, in a folder
# of its own that mktemp makes in TMPDIR. There it runs the ocnus-defects subagent
# (agents/ocnus-defects.md), as the review step starts it on its first
# round, on the range from the merge's first parent, the default branch as
# it was, to the merge: claude -p, started as an agent is (brief_make, in
# brief.sh), without the variables of a Claude Code session, ANTHROPIC_API_KEY
# and ANTHROPIC_AUTH_TOKEN, and with billing on api with the apiKeyHelper
# that gives it the saved key. The prompt gives it what the review step
# gives it and nothing of the miss: the worktree, the range, and the parts of
# the repo's REVIEW.md on how to judge what it finds, as that commit has
# them. A finding that names the miss's file, within REPLAY_NEAR lines of its
# line, is the miss found. The worktree and its folder are removed once the
# pass is done, and on any exit too. Each replay is a model call, and it
# fetches into the space's repos and makes worktrees there, so a worktree's
# copy of ocnus refuses it, as it does every command that changes the
# machine.

# What replay_one found of a miss: its outcome, found, missed or
# not_replayed; the commit that merged it; the finding that is its bug, with
# its grade, file and line, and its first line as the report gave it; and
# why it was not replayed.
R_OUTCOME='' R_MERGE='' R_GRADE='' R_FPATH='' R_FLINE='' R_FINDING='' R_WHY=''
# The worktree a replay is making or running in, its repo, and its folder,
# which replay_clean removes.
REPLAY_REPO='' REPLAY_WT='' REPLAY_SCRATCH=''

# The misses of the spaces $1, a line each, to replay, oldest first, or only
# those of the card $2 when one is given: a line each, its values apart by
# SESSION_SEP: the space, the card, when it was recorded, the repo, the file,
# the line, the card that fixed it, the commit that reverted it and the pull
# request the bug came in by, each empty for none.
#   replay_rows <the spaces, a line each> <card, or empty>
replay_rows() {
  local names='' space
  while IFS= read -r space; do
    [ -n "$space" ] || continue
    names="$names${names:+, }$(sql_str "$space")"
  done <<< "$1"
  [ -n "$names" ] || return 0
  store -separator "$SESSION_SEP" "$STORE" "select space, card, at, repo, path, line,
      coalesce(fix, ''), coalesce(revert, ''), coalesce(pull, '')
    from misses where space in ($names)${2:+ and card = $(sql_str "$2")} order by id;"
}

# The folder of the space $1's repo named $2, or nothing when the space has
# no such repo now.
#   replay_folder <space> <repo>
replay_folder() {
  local dir r
  dir=$(space_dir "$1") || return 0
  while IFS= read -r r; do
    [ -n "$r" ] || continue
    if [ "${r##*/}" = "$2" ]; then
      printf '%s\n' "$r"
      return 0
    fi
  done < <(space_repos "$dir")
}

# The parts of the REVIEW.md on stdin that say how to judge a finding, each
# under its heading, as the review step gives them to the defect pass:
# ## Failures, ## Ignore and ## Don't nitpick, each up to the next heading.
replay_review_parts() {
  awk '/^##?[ \t]/ { keep = ($0 ~ /^##[ \t]+(Failures|Ignore|Don.*t nitpick)[ \t]*$/) } keep'
}

# Write the prompt of the defect pass on the merge $3 of the pull request
# $4, in the worktree $2 of the repo $1, whose own folder is $5: what the
# review step gives the defect pass on a first round (sdlc-review), and
# nothing of the miss, so that the pass does not look where it was told to.
#   replay_prompt <repo> <worktree> <merge> <pull request> <the repo's folder>
replay_prompt() {
  local repo=$1 wt=$2 merge=$3 pull=$4 folder=$5 md parts
  printf '%s\n\n' "Run the review step's defect pass on one change, which has merged. \`ocnus task replay\` runs it again on merged work, as the review step ran it on the change's first round, so there are no findings of earlier rounds."
  printf '%s\n' "- **The worktree:** $wt, of the repo $repo, at $merge, the commit that merged $pull into the default branch."
  printf '%s\n\n' "- **The range:** $merge^1..$merge, all that $pull merged, from the default branch as it was before. \`git log --oneline $merge^1..$merge\` lists its commits, and \`git diff $merge^1 $merge\` shows what they changed together."
  if md=$(git -C "$folder" show "$merge:REVIEW.md" 2>/dev/null); then
    parts=$(printf '%s\n' "$md" | replay_review_parts)
    if [ -n "$parts" ]; then
      printf '%s\n\n%s\n' "The parts of $repo's REVIEW.md on how to judge what you find, as $merge has them:" "$parts"
    else
      printf '%s\n' "$repo's REVIEW.md at $merge has none of the parts on how to judge what you find, so judge its findings as your profile says."
    fi
  else
    printf '%s\n' "$repo has no REVIEW.md at $merge, so judge its findings as your profile says."
  fi
}

# Read the defect pass's report $1 for the finding that is the miss at the
# line $4 of the file $3 of the repo $2: a finding's first line, as
# `- **<Grade>** \`<path>:<line>\` <class>: <scenario>`, whose path is the
# miss's, from the repo's root or with the repo's name before it, and whose
# line, or range of lines, is within REPLAY_NEAR lines of the miss's. Of
# several, the nearest, then the first. It sets R_OUTCOME to found, with the
# finding in R_GRADE, R_FPATH, R_FLINE and R_FINDING, or to missed.
#   replay_match <report> <repo> <path> <line>
replay_match() {
  local report=$1 repo=$2 path=$3 line=$4 l grade place fpath from to d best=-1
  local re='^[[:space:]]*[-*][[:space:]]+[*][*](Critical|Important|Minor)[*][*][[:space:]]+`([^`]+)`'
  local place_re='^(.+):([0-9]+)(-([0-9]+))?$'
  R_OUTCOME=missed
  while IFS= read -r l; do
    [[ $l =~ $re ]] || continue
    grade=${BASH_REMATCH[1]} place=${BASH_REMATCH[2]}
    [[ $place =~ $place_re ]] || continue
    fpath=${BASH_REMATCH[1]} from=$((10#${BASH_REMATCH[2]})) to=${BASH_REMATCH[4]:-}
    if [ -n "$to" ]; then to=$((10#$to)); else to=$from; fi
    fpath=${fpath#./}
    [ "$fpath" = "$path" ] || [ "$fpath" = "$repo/$path" ] || continue
    if [ "$line" -lt "$from" ]; then
      d=$((from - line))
    elif [ "$line" -gt "$to" ]; then
      d=$((line - to))
    else
      d=0
    fi
    [ "$d" -le "$REPLAY_NEAR" ] || continue
    if [ "$best" -lt 0 ] || [ "$d" -lt "$best" ]; then
      best=$d R_OUTCOME=found R_GRADE=$grade R_FPATH=$fpath R_FLINE=$from
      R_FINDING=$(printf '%s' "$l" | sed 's/^[[:space:]]*//')
    fi
  done <<< "$report"
}

# Remove the worktree a replay made, and its folder, whatever stage it got
# to: on its way, at its end, and on any exit.
replay_clean() {
  if [ -n "$REPLAY_WT" ] && [ -n "$REPLAY_REPO" ]; then
    git -C "$REPLAY_REPO" worktree remove --force "$REPLAY_WT" </dev/null >/dev/null 2>&1 || true
  fi
  [ -z "$REPLAY_SCRATCH" ] || rm -rf "$REPLAY_SCRATCH"
  REPLAY_REPO='' REPLAY_WT='' REPLAY_SCRATCH=''
}

# Replay the defect pass on one miss: the one in the file $3 at the line $4
# of the repo $2 of the space $1, which came in by the pull request $5. It
# sets what it found in the R_ values, and never fails: what stops it is
# said in R_WHY, with R_OUTCOME not_replayed.
#   replay_one <space> <repo> <path> <line> <pull request, or empty>
replay_one() {
  local space=$1 repo=$2 path=$3 line=$4 pull=$5 folder merge said rc=0 result error tmp=${TMPDIR:-/tmp}
  local sha_re='^([0-9a-f]{40}|[0-9a-f]{64})$'
  R_OUTCOME=not_replayed R_MERGE='' R_GRADE='' R_FPATH='' R_FLINE='' R_FINDING='' R_WHY=''
  if [ -z "$pull" ]; then
    R_WHY="no $FORGE_PULL was recorded with it, so there is no merged diff to replay"
    return 0
  fi
  folder=$(replay_folder "$space" "$repo")
  if [ -z "$folder" ] || ! is_repo "$folder"; then
    R_WHY="$repo is not one of the repos of '$space' now"
    return 0
  fi
  if ! forge_pull "$pull"; then
    R_WHY="$pull is not a $FORGE_PULL on $FORGE_NAME"
    return 0
  fi
  # In TMPDIR, from a template that names it, as progress_begin makes its
  # folder (progress.sh): given none, macOS's mktemp picks a folder of its
  # own whatever TMPDIR says.
  if ! REPLAY_SCRATCH=$(mktemp -d "${tmp%/}/ocnus-replay.XXXXXX"); then
    REPLAY_SCRATCH=''
    R_WHY='could not make a folder to replay it in'
    return 0
  fi
  if ! forge_merge_commit "$REPLAY_SCRATCH/pull.json" "$pull"; then
    R_WHY="$FORGE_NAME did not give $pull: $FORGE_WHY"
    replay_clean
    return 0
  fi
  merge=$FORGE_MERGE_COMMIT
  if [ "$merge" = open ]; then
    R_WHY="$FORGE_NAME says $pull has not merged, so it gives no merge commit"
    replay_clean
    return 0
  fi
  if ! [[ $merge =~ $sha_re ]]; then
    R_WHY="$FORGE_NAME gives no merge commit for $pull"
    replay_clean
    return 0
  fi
  R_MERGE=$merge
  # The space's repo may not have the merge yet: the forge has it, at the
  # origin, whose default branch it is on.
  if ! git -C "$folder" cat-file -e "$merge^{commit}" 2>/dev/null; then
    if ! said=$(git -C "$folder" fetch -q --no-tags origin "$merge" </dev/null 2>&1); then
      R_WHY="could not fetch $merge from the origin of $repo: $(brief_said "$said")"
      replay_clean
      return 0
    fi
  fi
  if ! git -C "$folder" rev-parse -q --verify "$merge^1^{commit}" >/dev/null 2>&1; then
    R_WHY="$repo does not have the commit before $merge, so there is no diff to replay"
    replay_clean
    return 0
  fi
  REPLAY_REPO=$folder REPLAY_WT=$REPLAY_SCRATCH/$repo
  if ! said=$(git -C "$folder" worktree add -q --detach "$REPLAY_WT" "$merge" </dev/null 2>&1); then
    R_WHY="could not make a worktree of $repo at $merge: $(brief_said "$said")"
    replay_clean
    return 0
  fi
  replay_prompt "$repo" "$REPLAY_WT" "$merge" "$pull" "$folder" > "$REPLAY_SCRATCH/prompt"
  local args=(-p --agent=ocnus-defects --no-session-persistence --strict-mcp-config --output-format=json)
  # The account the agents run on (profile_args): with billing on api, the
  # apiKeyHelper that gives claude the saved key, which is in no argument.
  [ "$SET_BILLING" != api ] || args+=("--settings={\"apiKeyHelper\":\"$(json_str "$(billing_helper)")\"}")
  if (without_claude_session; cd "$REPLAY_WT" && exec env -u ANTHROPIC_API_KEY -u ANTHROPIC_AUTH_TOKEN claude "${args[@]}") \
      < "$REPLAY_SCRATCH/prompt" > "$REPLAY_SCRATCH/out" 2> "$REPLAY_SCRATCH/err"; then
    rc=0
  else
    rc=$?
  fi
  # Claude Code's JSON is one value: its answer is .result, and is_error is
  # true when it is not one.
  result=$(jq -rs 'last | if type == "object" and (.result | type) == "string" then .result else empty end' \
    "$REPLAY_SCRATCH/out" 2>/dev/null) || result=''
  error=$(jq -rs 'last | if type == "object" then (.is_error == true | tostring) else "none" end' \
    "$REPLAY_SCRATCH/out" 2>/dev/null) || error=none
  said=$(brief_said "$(cat "$REPLAY_SCRATCH/err" 2>/dev/null)")
  [ -n "$said" ] || said=$(brief_said "$result")
  replay_clean
  if [ "$rc" != 0 ]; then
    R_WHY="claude exited $rc${said:+, saying: $said}"
  elif [ "$error" = none ]; then
    R_WHY="claude's answer was not the JSON ocnus asked for${said:+. It said: $said}"
  elif [ "$error" = true ]; then
    R_WHY="claude could not run the defect pass${said:+: $said}"
  else
    replay_match "$result" "$repo" "$path" "$line"
  fi
}

# `task replay <space> [<card>] [--json]`, or `task replay --all [<card>]
# [--json]` for every space at once: replay the defect pass on each miss
# recorded in the space, or on the card given, oldest first, and say of each
# whether the pass found its bug, then how many it found of those replayed,
# and how many could not be replayed. In words, each miss's line is printed
# as its replay ends; with --json, the whole as one line, at the end.
task_replay() {
  local json=0 all=0 a
  local args=()
  for a in "$@"; do
    case $a in
      --json) json=1 ;;
      --all) all=1 ;;
      -*) die "$REPLAY_USAGE" ;;
      *) args+=("$a") ;;
    esac
  done
  set -- ${args[@]+"${args[@]}"}
  local spaces where card=''
  if [ "$all" = 1 ]; then
    [ "$#" -le 1 ] || die "$REPLAY_USAGE"
    card=${1:-} where='every space'
    spaces=$(space_names)
  else
    [ -n "${1:-}" ] || die "$REPLAY_USAGE"
    space_named "$1" || die "there is no ocnus space called '$1'. See: ocnus space ls"
    [ "$#" -le 2 ] || die "$REPLAY_USAGE"
    card=${2:-} where="'$1'"
    spaces=$1
  fi
  if [ -n "$card" ]; then
    [[ $card =~ $CARD_RE ]] || die "'$card' is not a card ID like ABC-122."
    card=$(printf '%s' "$card" | tr '[:lower:]' '[:upper:]')
  fi
  have_sqlite || die "$SQLITE is not installed, so no hand-offs have been recorded on this machine, and no miss either."
  need_jq
  local rows='' names
  if misses_kept; then
    rows=$(replay_rows "$spaces" "$card") || die "could not read the misses in $STORE. It may not be ocnus's store."
  fi
  names=$(printf '%s\n' "$spaces" | jq -Rnc '[inputs | select(. != "")]')
  if [ -z "$rows" ]; then
    if [ "$json" = 1 ]; then
      jq -cn --argjson spaces "$names" --arg card "$card" \
        '{spaces: $spaces, card: (if $card == "" then null else $card end), misses: [], found: 0, replayed: 0,
          not_replayed: 0}'
    else
      say "No miss is recorded${card:+ on $card} in $where, so there is nothing to replay."
    fi
    return 0
  fi

  # Every reason no miss could be replayed is found before any is.
  settings_check
  command -v claude >/dev/null 2>&1 ||
    die "claude is not on your PATH, so no miss was replayed: the defect pass runs in Claude Code."
  [ -f "$AGENTS_HOME/ocnus-defects.md" ] ||
    die "the ocnus-defects agent profile is not in $AGENTS_HOME, so the defect pass could not run, and no miss was replayed. Run: ocnus update"
  if [ "$SET_BILLING" = api ] && [ -z "$SAVED_ANTHROPIC_KEY" ]; then
    die "billing is on api, and no Anthropic API key is saved, so no miss was replayed: each replay is a model call, paid for as the agents are. Save one with: ocnus billing key, or go back to the subscription with: ocnus billing subscription"
  fi

  # Each miss's values, and the widths of its card, its place and its space.
  local lines=() l m_space m_card m_at m_repo m_path m_line m_fix m_revert m_pull cw=0 pw=0 sw=0 place
  while IFS= read -r l; do
    [ -n "$l" ] || continue
    lines+=("$l")
    IFS=$SESSION_SEP read -r m_space m_card m_at m_repo m_path m_line m_fix m_revert m_pull <<< "$l"
    place="$m_repo/$m_path:$m_line"
    [ "${#m_card}" -le "$cw" ] || cw=${#m_card}
    [ "${#place}" -le "$pw" ] || pw=${#place}
    [ "${#m_space}" -le "$sw" ] || sw=${#m_space}
  done <<< "$rows"

  REPLAY_REPO='' REPLAY_WT='' REPLAY_SCRATCH=''
  trap replay_clean EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM
  [ "$json" = 1 ] || say "Replaying the review step's defect pass on each miss recorded${card:+ on $card} in $where, oldest first:"
  local found=0 replayed=0 skipped=0 items='' item said lead=''
  for l in ${lines[@]+"${lines[@]}"}; do
    IFS=$SESSION_SEP read -r m_space m_card m_at m_repo m_path m_line m_fix m_revert m_pull <<< "$l"
    replay_one "$m_space" "$m_repo" "$m_path" "$m_line" "$m_pull"
    case $R_OUTCOME in
      found) found=$((found + 1)) replayed=$((replayed + 1)) said="found: $R_GRADE at $R_FPATH:$R_FLINE" ;;
      missed) replayed=$((replayed + 1)) said=missed ;;
      *) skipped=$((skipped + 1)) said="not replayed: $R_WHY" ;;
    esac
    if [ "$json" = 1 ]; then
      item=$(jq -cn --arg space "$m_space" --arg card "$m_card" --arg at "$m_at" --arg repo "$m_repo" \
        --arg path "$m_path" --argjson line "$m_line" --arg fix "$m_fix" --arg revert "$m_revert" \
        --arg pull "$m_pull" --arg merge "$R_MERGE" --arg outcome "$R_OUTCOME" --arg grade "$R_GRADE" \
        --arg fpath "$R_FPATH" --arg fline "$R_FLINE" --arg text "$R_FINDING" --arg why "$R_WHY" '
        def none: if . == "" then null else . end;
        {space: $space, card: $card, at: $at, repo: $repo, path: $path, line: $line, fix: ($fix | none),
          revert: ($revert | none), pull: ($pull | none), merge: ($merge | none), outcome: $outcome,
          finding: (if $outcome == "found" then {grade: $grade, path: $fpath, line: ($fline | tonumber), text: $text}
            else null end),
          why: ($why | none)}') || die "could not put the replay of $m_card's miss together."
      items="$items${items:+,}$item"
    else
      [ "$all" != 1 ] || lead=$(printf '%-*s  ' "$sw" "$m_space")
      printf '  %s%-*s  %-*s  %s\n' "$lead" "$cw" "$m_card" "$pw" "$m_repo/$m_path:$m_line" "$said"
    fi
  done
  replay_clean
  trap - EXIT INT TERM

  if [ "$json" = 1 ]; then
    jq -cn --argjson spaces "$names" --arg card "$card" --argjson misses "[$items]" \
      --argjson found "$found" --argjson replayed "$replayed" --argjson skipped "$skipped" \
      '{spaces: $spaces, card: (if $card == "" then null else $card end), misses: $misses, found: $found,
        replayed: $replayed, not_replayed: $skipped}'
    return 0
  fi
  local of=misses last
  [ "$replayed" != 1 ] || of=miss
  last="Found $found of $replayed $of."
  if [ "$skipped" = 1 ]; then
    last="$last 1 was not replayed."
  elif [ "$skipped" -gt 1 ]; then
    last="$last $skipped were not replayed."
  fi
  say "$last"
}
