# The Trace of a card: its latest run on one timeline, step by step, for the
# opened agent in Herdr. Sourced by cli/ocnus.
#
# `task log <space> <card> --json` gives it as trace (task_log, in
# handoff.sh). It is worked out here, as SQL on the view of the card's
# hand-offs that the rest of the log reads (log_view), so that it cannot
# disagree with the log, and the mod that draws it formats nothing and holds
# no rules: every state, time and text arrives from here.
#
# The run is the card's latest, its rows since its latest `new` row, which
# `task new` records. Its time is cut into stretches, one for each of its
# hand-offs that has a time in the log, as long as that time, of one of three
# kinds:
#   work   a step's own time, from the hand-off before to this one
#   wait   an answer's time, from the question to the human's answer
#   both   a time the log says includes waiting on the human: a step that
#          followed a question whose answer was not recorded
# Then, when something is still going on, one more stretch, open, from the
# latest hand-off to now: a wait while a question waits on the human, or
# work on the step under way, the step that was answered or the one that
# comes next after one that is done, as agents.sh tells a step under way. An
# answer to the question ocnus's watch asks about a card it could not start
# (chain.sh), start answered, is no agent's to take, so nothing is under way
# after it.
# Stretches lie end to end, each at its offset, the seconds of those before
# it, so a time the log does not count, such as the time between the
# approval and `task start`, takes no room. Nor does the pr step's wait for
# the pull request of the slice below to open (pr waiting), or for the
# checks of its pull requests (pr checking), which is no wait on the human
# and no step's work: the row after it, which the log times as that wait,
# its kind below or checks, has no stretch, and while the card still waits
# nothing is open.
#
# A pass is each time the card was in a step: its hand-offs of one step in a
# row, as `host report --card` and `task events` count a step, from the
# hand-off before the first to the last, with its stretches. The step under
# way, when it has no hand-off yet, has a pass of its open stretch alone.
# `start` has a pass with no time, since its row has none, but for the wait
# on the human that ends with the answer to the watch's question, which the
# log times as it times any answer. `new` has no pass: it is no step. A row
# of `setup`, start's old name, is start's.
#
# Each of the nine steps has its passes, its time and its wait, the sums of
# its passes', and whether any of its hand-offs has flags. Its state is the
# first of these that holds:
#   now          the card stands on it, as `task log` places the card
#                (stand_sql, in handoff.sh)
#   done         it has a hand-off in the run
#   not logged   the card has gone past it, and its log has nothing for it
#   not reached  the card has not come to it
# A card whose pull requests have merged stands on no step: it has gone past
# them all.

# SQL for the tables the Trace is worked out in, to follow the view of one
# card's hand-offs (log_view) in a query. trace_json reads them.
#   tr_rows      the run's rows, with each one's time in seconds, t
#   tr_grouped   each with g, the number of the pass it is in
#   tr_open      the stretch still going on, if any: its kind, its pass, its
#                step, and o, its place after the rows
#   tr_placed    every stretch, in order, with its start s and end e in
#                seconds, and its place, the offset it is drawn at
#   tr_timed     each pass: its step, its start and end, its seconds, how
#                many of them were waits, its place and whether it is open
#   tr_order     the nine steps in order, each with its place, nth
#   tr_at        the place of the step the card stands on, 10 for none
#   tr_steps     the nine steps, each with its state, seconds and waits,
#                and whether a hand-off of it has flags
#   tr_run       the run: its seconds, how many were waits, and whether a
#                stretch is open
trace_sql() {
  local s n=0 order=''
  for s in $COUNT_STEPS; do
    n=$((n + 1))
    order="$order${order:+, }('$s', $n)"
  done
  printf "tr_rows as (
      select id, case step when 'setup' then 'start' else step end as step, status, next, kind, before,
        seconds, after, flags, cast(strftime('%%s', at) as integer) as t
      from shown where run is (select max(run) from shown)),
    tr_grouped as (
      select *, sum(starts) over (order by id rows between unbounded preceding and current row) as g
      from (select *, case when lag(step) over (order by id) is step then 0 else 1 end as starts from tr_rows)),
    tr_open as (
      select case when status = 'needs-human' then 'wait' else 'work' end as kind,
        case when status in ('needs-human', 'answered') then step else next end as step,
        case when status in ('needs-human', 'answered') or next is step then g
          else (select max(g) from tr_grouped) + 1 end as g,
        id + 0.5 as o, t, max(cast(strftime('%%s', 'now') as integer) - t, 0) as seconds
      from tr_grouped
      where after is null and (status = 'needs-human' or (status = 'answered' and step <> 'start')
        or (status = 'done' and coalesce(next, '') not in ('', 'start', 'setup', 'merged')))),
    tr_placed as (
      select *, coalesce(sum(seconds) over (order by o rows between unbounded preceding and 1 preceding), 0) as place
      from (
        select g, id as o, t - seconds as s, t as e,
          case when kind = 'wait' then 'wait' when before = 'needs-human' then 'both' else 'work' end as kind,
          seconds, 0 as open
        from tr_grouped where seconds is not null and coalesce(before, '') not in ('waiting', 'checking')
        union all
        select g, o, t, t + seconds, kind, seconds, 1 from tr_open)),
    tr_passes as (
      select g, step, min(id) as first_id, min(t) as s, max(t) as e from tr_grouped where step <> 'new' group by g
      union all
      select g, step, null, t, t from tr_open where g not in (select g from tr_grouped)),
    tr_timed as (
      select p.g, p.step,
        coalesce((select min(s) from tr_placed x where x.g = p.g), p.s) as s,
        coalesce((select max(e) from tr_placed x where x.g = p.g), p.e) as e,
        coalesce((select sum(seconds) from tr_placed x where x.g = p.g), 0) as seconds,
        coalesce((select sum(seconds) from tr_placed x where x.g = p.g and kind = 'wait'), 0) as waited,
        coalesce((select min(place) from tr_placed x where x.g = p.g),
          (select coalesce(sum(seconds), 0) from tr_placed x where x.o < p.first_id)) as place,
        exists (select 1 from tr_placed x where x.g = p.g and open) as open
      from tr_passes p),
    tr_order (step, nth) as (values %s),
    tr_at (nth) as (
      select coalesce((select nth from tr_order where step = (select %s from tr_rows where after is null)), %s)),
    tr_steps as (
      select o.step, o.nth,
        case when o.nth = (select nth from tr_at) then 'now'
          when exists (select 1 from tr_timed p where p.step = o.step) then 'done'
          when o.nth < (select nth from tr_at) then 'not logged'
          else 'not reached' end as state,
        coalesce((select sum(seconds) from tr_timed p where p.step = o.step), 0) as seconds,
        coalesce((select sum(waited) from tr_timed p where p.step = o.step), 0) as waited,
        exists (select 1 from tr_grouped r where r.step = o.step and r.flags is not null) as flagged
      from tr_order o),
    tr_run as (
      select coalesce(sum(seconds), 0) as seconds,
        coalesce(sum(case when kind = 'wait' then seconds else 0 end), 0) as waited,
        coalesce(max(open), 0) as open
      from tr_placed)" "$order" "$(stand_sql)" "$((n + 1))"
}

# SQL for the Trace as one JSON object, from the tables of trace_sql, or null
# for a card with no hand-off. entries is the table of the card's hand-offs,
# each as `task log --json` gives it among its steps, by its id. Every time
# is given in seconds and as text, as `task log` words it: seconds and took,
# the whole time, and waited and waited_for, how much of it was waiting on
# the human. A pass's start and end are in UTC, as the hand-offs' times are,
# and its clock is when it began, as a hand-off's clock is.
trace_json() {
  local bool="json(case when @ then 'true' else 'false' end)"
  printf "(select case when exists (select 1 from tr_rows) then json_object(
      'run', (select max(run) from shown),
      'seconds', r.seconds, 'took', %s, 'waited', r.waited, 'waited_for', %s, 'open', %s,
      'steps', (select json_group_array(json(step)) from (
        select json_object('step', st.step, 'state', st.state,
          'seconds', st.seconds, 'took', %s, 'waited', st.waited, 'waited_for', %s, 'flags', %s,
          'passes', (select json_group_array(json(pass)) from (
            select json_object(
              'start', strftime('%%Y-%%m-%%dT%%H:%%M:%%SZ', p.s, 'unixepoch'),
              'end', strftime('%%Y-%%m-%%dT%%H:%%M:%%SZ', p.e, 'unixepoch'),
              'clock', strftime('%%H:%%M', p.s, 'unixepoch', 'localtime'),
              'seconds', p.seconds, 'took', %s, 'waited', p.waited, 'waited_for', %s,
              'offset', p.place, 'open', %s,
              'stretches', (select json_group_array(json(stretch)) from (
                select json_object('kind', x.kind, 'seconds', x.seconds, 'offset', x.place, 'open', %s) as stretch
                from tr_placed x where x.g = p.g order by x.o)),
              'handoffs', (select json_group_array(json(entry)) from (
                select e.entry from entries e join tr_grouped h on h.id = e.id where h.g = p.g order by e.id))) as pass
            from tr_timed p where p.step = st.step order by p.g))) as step
        from tr_steps st order by st.nth))) end from tr_run r)" \
    "$(sql_took r.seconds)" "$(sql_took r.waited)" "${bool//@/r.open}" \
    "$(sql_took st.seconds)" "$(sql_took st.waited)" "${bool//@/st.flagged}" \
    "$(sql_took p.seconds)" "$(sql_took p.waited)" "${bool//@/p.open}" "${bool//@/x.open}"
}

# The links of the pull requests named in the text of the run's pr
# hand-offs, as jq takes them from the card's JSON, as `task log --json`
# prints it: each link once, the first seen first, in the order of the
# hand-offs and, in each, of its lines, summary to reason. So it holds the
# links the pr step's question names, and those its answers and the merge
# name, once the watch has recorded it. A link is one that `task asks` takes
# from a question's text (ask_pulls, in asks.sh): one that the forge's
# FORGE_PULL_RE matches (forge.sh), which jq is given as $pull_re, as in
# jq --arg pull_re "$FORGE_PULL_RE" "$TRACE_PULLS".
# shellcheck disable=SC2016
TRACE_PULLS='.run as $run
  | .pulls = (reduce ([.steps[] | select(.run == $run and .step == "pr")
      | (.summary, .flags, .question, .options, .answer, .reason) | strings
      | match($pull_re; "g").string][]) as $u
    ([]; if any(.[]; . == $u) then . else . + [$u] end))'
