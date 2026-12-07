# Tests for a card's readings, step by step, as JSON: `host report --card`
# (cli/lib/host.sh). The Mac's own tools are stand-ins (stub_host), and so is
# herdr-core (stub_core). Sourced by test/run.sh.

# What the host areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/host.sh"

# --- a card's readings, step by step ----------------------------------------

# 2026-11-29 11:00 UTC, an hour before NOW: when these cases' cards start.
BEGAN=$((NOW - 3600))

# A hand-off of the card $2 of demo at the time $1, in seconds since 1970,
# put straight into the store, as handoff_row puts one at the time it runs:
#   handoff_at <at> <card> <step> <status> [<next>]
handoff_at() {
  local db=$HOME/.config/ocnus/ocnus.db
  [ -f "$db" ] || "$E" task handoff demo ZZZ-9 <<< "$BLOCK" >/dev/null || fail "could not make the store"
  sqlite3 -init /dev/null "$db" "insert into handoffs (at, space, card, step, status, next)
    values (strftime('%Y-%m-%dT%H:%M:%SZ', $1, 'unixepoch'), 'demo', '$2', '$3', '$4', nullif('${5:-}', ''));" ||
    fail "could not put a hand-off for $2"
}
# ABC-1's hand-offs from its start at BEGAN to its merge, 16 minutes and 41
# seconds later, each at so many seconds after BEGAN: a question in plan
# that waited 3 minutes, 3 minutes between its approval and `task start`, a
# review step that sent the work back to the build step, and pull requests
# that waited on the human.
card_handoffs() {
  local secs rest
  while read -r secs rest; do
    # shellcheck disable=SC2086
    handoff_at $((BEGAN + secs)) ABC-1 $rest
  done <<'EOF'
0 new done define
65 define done plan
120 plan needs-human
300 plan answered
360 plan done breakdown
420 breakdown done start
600 start done build
700 build done review
760 review done build
800 build done review
840 review done pr
900 pr needs-human
1000 pr answered
1001 pr done merged
EOF
}
# A reading at $1 covering the $2 seconds before it, with the CPU $3% busy,
# $4 MB of memory used and memory pressure $5: 1 normal, 2 warning, 4
# critical. Each is NULL for a figure that was not read.
#   host_reading <at> <secs> <cpu busy> <mem used MB> <mem pressure>
host_reading() {
  host_sql "insert into readings (at, secs, agents, cpu_busy, mem_used_mb, mem_pressure) values ($1, $2, 1, $3, $4, $5);" >/dev/null
}
# $2 readings in a row, 10 seconds each, the first at $1, with normal memory
# pressure. The CPU of the reading numbered i, from 1, is $3% busy, and its
# memory used $4 MB, each a number or SQL that works it out from i: 20.5 and
# 3000 when left out. No case gives the CPU a whole number where it reads
# it back, since a jq before 1.7 prints 20.0 as 20.
#   readings_in_a_row <first at> <count> [<cpu busy> [<mem used MB>]]
readings_in_a_row() {
  host_sql "with recursive r(i) as (select 1 union all select i + 1 from r where i < $2)
    insert into readings (at, secs, agents, cpu_busy, mem_used_mb, mem_pressure)
    select $1 + 10 * (i - 1), 10, 1, ${3:-20.5}, ${4:-3000}, 1 from r;" >/dev/null
}
# The readings of ABC-1's steps as JSON, or of the card $1's; fails when it
# exits non-zero. The line goes to stderr, so that it is not taken for JSON.
card_report() {
  "$E" host report --card demo "${1:-ABC-1}" --json 2>"$TMP/err" ||
    fail "host report --card demo ${1:-ABC-1} --json exited non-zero: $(cat "$TMP/err")" >&2
}
# Fail unless jq's filter $2 gives $3, on one line, for the JSON $1.
json_is() {
  local got
  got=$(printf '%s' "$1" | jq -c "$2" 2>&1)
  [ "$got" = "$3" ] || fail "$2 is $got, not $3, in: $1"
}
# Each step of the JSON $1 on a line, without its points.
steps_of() {
  printf '%s' "$1" | jq -c '.steps[] | [.run, .step, .start, .end, .seconds, .open, .readings, .recorded]' 2>&1
}
# Each point of the step numbered $2, from 0, of the JSON $1, on a line.
points_of() {
  printf '%s' "$1" | jq -c ".steps[$2].points[] | [.start, .end, .seconds, .cpu_busy, .mem_used_mb, .mem_pressure]" 2>&1
}
# Fail unless the steps of the JSON $1 are $2, as steps_of prints them. $3
# says when.
steps_are() {
  [ "$(steps_of "$1")" = "$2" ] || fail "wrong steps $3: $(steps_of "$1"), not $2, in: $1"
}

# Each step runs from the hand-off before its first to its last, as `task
# log` times it, so plan holds its wait on the human, and the time between
# the approval and `task start` is no step's. A reading counts for the part
# of it in the step, and its figures are the whole host's: not those of the
# agents, nor of the card's share.
case_card_report_gives_each_steps_readings() {
  report_demo
  card_handoffs
  # A reading every 10 seconds from BEGAN, for 16 minutes and 50 seconds.
  readings_in_a_row $((BEGAN + 10)) 101 'i * 0.5 + 0.26' '3000 + i'
  host_sql "update readings set mem_pressure = 2 where at = $((BEGAN + 30));
    update readings set mem_pressure = 4 where at = $((BEGAN + 50));
    update readings set cpu_busy = null, mem_used_mb = null, mem_pressure = null where at = $((BEGAN + 60));
    update readings set cpu_agents = 77.7, cpu_rest = 1.1, mem_agents_mb = 7, mem_rest_mb = 9;
    insert into shares (at, card, phase, step, open, cpu, mem_mb) select at, 'ABC-1', 'build', 'build', 1, 88.8, 8 from readings;" >/dev/null
  local out log want
  out=$(card_report)
  [ "$(printf '%s\n' "$out" | wc -l | tr -d ' ')" = 1 ] || fail "not one line: $out"
  json_is "$out" '[.space, .card, .recording]' '["demo","ABC-1",true]'
  want='[1,"define","2026-11-29T11:00:00Z","2026-11-29T11:01:05Z",65,false,7,65]
[1,"plan","2026-11-29T11:01:05Z","2026-11-29T11:06:00Z",295,false,30,295]
[1,"breakdown","2026-11-29T11:06:00Z","2026-11-29T11:07:00Z",60,false,6,60]
[1,"build","2026-11-29T11:10:00Z","2026-11-29T11:11:40Z",100,false,10,100]
[1,"review","2026-11-29T11:11:40Z","2026-11-29T11:12:40Z",60,false,6,60]
[1,"build","2026-11-29T11:12:40Z","2026-11-29T11:13:20Z",40,false,4,40]
[1,"review","2026-11-29T11:13:20Z","2026-11-29T11:14:00Z",40,false,4,40]
[1,"pr","2026-11-29T11:14:00Z","2026-11-29T11:16:41Z",161,false,17,161]'
  steps_are "$out" "$want" 'for a merged card'
  # The same spans from `task log --json` alone: a step starts at the `at`
  # of the row before its first and ends at the `at` of its last, and its
  # seconds are its rows' together, its wait's included.
  log=$("$E" task log demo ABC-1 --json 2>&1) || fail "task log --json exited non-zero: $log"
  want=$(printf '%s' "$log" | jq -c '.steps as $r | reduce range(0; $r | length) as $i ([];
    if $r[$i].kind == "start" then .
    elif $i > 0 and $r[$i - 1].step == $r[$i].step
    then .[:-1] + [.[-1] | .end = $r[$i].at | .seconds += ($r[$i].seconds // 0)]
    else . + [{step: $r[$i].step, start: $r[[$i - 1, 0] | max].at, end: $r[$i].at, seconds: ($r[$i].seconds // 0)}] end)' 2>&1)
  json_is "$out" '[.steps[] | {step, start, end, seconds}]' "$want"
  [ "$(printf '%s' "$log" | jq -c '[.steps[] | select(.kind == "wait") | [.step, .seconds]]')" = '[["plan",180],["pr",100]]' ] ||
    fail "task log does not time the waits this case counts on: $log"
  # define's readings, one by one: the last is the 5 seconds of its reading
  # that are in define, and the rest of that reading is plan's first.
  want='["2026-11-29T11:00:00Z","2026-11-29T11:00:10Z",10,0.8,3001,"normal"]
["2026-11-29T11:00:10Z","2026-11-29T11:00:20Z",10,1.3,3002,"normal"]
["2026-11-29T11:00:20Z","2026-11-29T11:00:30Z",10,1.8,3003,"warning"]
["2026-11-29T11:00:30Z","2026-11-29T11:00:40Z",10,2.3,3004,"normal"]
["2026-11-29T11:00:40Z","2026-11-29T11:00:50Z",10,2.8,3005,"critical"]
["2026-11-29T11:00:50Z","2026-11-29T11:01:00Z",10,null,null,null]
["2026-11-29T11:01:00Z","2026-11-29T11:01:05Z",5,3.8,3007,"normal"]'
  [ "$(points_of "$out" 0)" = "$want" ] || fail "wrong points for define: $(points_of "$out" 0)"
  json_is "$out" '.steps[1].points[0] | [.start, .end, .seconds, .cpu_busy, .mem_used_mb, .mem_pressure]' \
    '["2026-11-29T11:01:05Z","2026-11-29T11:01:10Z",5,3.8,3007,"normal"]'
  # A reading taken while plan waited on the human is plan's.
  json_is "$out" '[.steps[1].points[] | select(.end == "2026-11-29T11:03:20Z") | [.start, .seconds, .cpu_busy, .mem_used_mb]]' \
    '[["2026-11-29T11:03:10Z",10,10.3,3020]]'
  # The last second of pr is the first of the reading after its merge.
  json_is "$out" '.steps[7].points[-1] | [.start, .end, .seconds, .cpu_busy, .mem_used_mb, .mem_pressure]' \
    '["2026-11-29T11:16:40Z","2026-11-29T11:16:41Z",1,50.8,3101,"normal"]'
  # Every step's points are its readings, and their seconds its recorded time.
  json_is "$out" '[.steps[] | (.points | length) == .readings and ([.points[].seconds] | add) == .recorded] | all' true
  # No reading between the approval and `task start` is in any step.
  json_is "$out" '[.steps[].points[] | select(.end > "2026-11-29T11:07:00Z" and .end <= "2026-11-29T11:10:00Z")] | length' 0
}

# The step a card is in now runs to now, is marked open, and has its
# readings so far: the step the latest hand-off names as next, when an agent
# runs it, as `task new`'s row names define and `task start`'s the build
# step. A card that is approved and not yet started, or whose step failed,
# is in none. Nor is a card that ocnus's watch asked the human about, as a
# canceled card holds it, or whose answer to that the human gave: no agent
# runs the start step.
case_card_report_gives_the_step_under_way_so_far() {
  report_demo
  # A reading every 10 seconds for the 5 minutes from BEGAN.
  readings_in_a_row $((BEGAN + 10)) 30
  local out define='[1,"define","2026-11-29T11:00:00Z","2026-11-29T11:01:00Z",60,false,6,60]' rest
  handoff_at "$BEGAN" ABC-2 new done define
  steps_are "$(card_report ABC-2)" '[1,"define","2026-11-29T11:00:00Z","2026-11-29T12:00:00Z",3600,true,30,300]' 'with task new alone'
  handoff_at $((BEGAN + 60)) ABC-2 define done plan
  out=$(card_report ABC-2)
  steps_are "$out" "$define
[1,\"plan\",\"2026-11-29T11:01:00Z\",\"2026-11-29T12:00:00Z\",3540,true,24,240]" 'with plan under way'
  json_is "$out" '.steps[1].points | [length, .[0].start, .[-1].end]' '[24,"2026-11-29T11:01:00Z","2026-11-29T11:05:00Z"]'
  # Later, the step has run for longer, and has the readings taken since.
  host_tool 1 date $((NOW + 100))
  host_reading $((NOW + 50)) 10 35.5 3100 2
  out=$(card_report ABC-2)
  steps_are "$out" "$define
[1,\"plan\",\"2026-11-29T11:01:00Z\",\"2026-11-29T12:01:40Z\",3640,true,25,250]" 'with plan under way, 100 seconds later'
  json_is "$out" '.steps[1].points[-1] | [.start, .end, .seconds, .cpu_busy, .mem_used_mb, .mem_pressure]' \
    '["2026-11-29T12:00:40Z","2026-11-29T12:00:50Z",10,35.5,3100,"warning"]'
  host_tool 1 date "$NOW"
  # Approved, and not yet started: `task start` is no step an agent runs.
  handoff_at $((BEGAN + 120)) ABC-2 plan done breakdown
  handoff_at $((BEGAN + 180)) ABC-2 breakdown done start
  rest="$define
[1,\"plan\",\"2026-11-29T11:01:00Z\",\"2026-11-29T11:02:00Z\",60,false,6,60]
[1,\"breakdown\",\"2026-11-29T11:02:00Z\",\"2026-11-29T11:03:00Z\",60,false,6,60]"
  steps_are "$(card_report ABC-2)" "$rest" 'for a card approved and not yet started'
  handoff_at $((BEGAN + 200)) ABC-2 start needs-human
  steps_are "$(card_report ABC-2)" "$rest" "for a card the watch asked the human about"
  handoff_at $((BEGAN + 220)) ABC-2 start answered
  steps_are "$(card_report ABC-2)" "$rest" "for a card whose answer to the watch's question was given"
  handoff_at $((BEGAN + 240)) ABC-2 start done build
  steps_are "$(card_report ABC-2)" "$rest
[1,\"build\",\"2026-11-29T11:04:00Z\",\"2026-11-29T12:00:00Z\",3360,true,6,60]" 'with task start alone'
  handoff_at $((BEGAN + 300)) ABC-2 build failed
  rest="$rest
[1,\"build\",\"2026-11-29T11:04:00Z\",\"2026-11-29T11:05:00Z\",60,false,6,60]"
  steps_are "$(card_report ABC-2)" "$rest" 'for a card whose build step failed'
  # `task new` again starts another run of the card, and its define step.
  handoff_at $((BEGAN + 400)) ABC-2 new done define
  steps_are "$(card_report ABC-2)" "$rest
[2,\"define\",\"2026-11-29T11:06:40Z\",\"2026-11-29T12:00:00Z\",3200,true,0,0]" 'for a card started again'
}

# A step whose question still waits runs to now and is open, and so does one
# whose question was answered, until its next hand-off: the time it waited
# on the human is the step's.
case_card_report_gives_a_step_whose_question_waits() {
  report_demo
  readings_in_a_row $((BEGAN + 10)) 30
  local out define='[1,"define","2026-11-29T11:00:00Z","2026-11-29T11:01:00Z",60,false,6,60]'
  local open="$define
[1,\"plan\",\"2026-11-29T11:01:00Z\",\"2026-11-29T12:00:00Z\",3540,true,24,240]"
  handoff_at "$BEGAN" ABC-3 new done define
  handoff_at $((BEGAN + 60)) ABC-3 define done plan
  handoff_at $((BEGAN + 120)) ABC-3 plan needs-human
  out=$(card_report ABC-3)
  steps_are "$out" "$open" 'with a question waiting'
  # The readings taken since the question are the step's too.
  json_is "$out" '.steps[1].points | [length, .[0].start, .[-1].end]' '[24,"2026-11-29T11:01:00Z","2026-11-29T11:05:00Z"]'
  handoff_at $((BEGAN + 200)) ABC-3 plan answered
  steps_are "$(card_report ABC-3)" "$open" 'with the question answered'
  handoff_at $((BEGAN + 260)) ABC-3 plan done breakdown
  steps_are "$(card_report ABC-3)" "$define
[1,\"plan\",\"2026-11-29T11:01:00Z\",\"2026-11-29T11:04:20Z\",200,false,20,200]
[1,\"breakdown\",\"2026-11-29T11:04:20Z\",\"2026-11-29T12:00:00Z\",3340,true,4,40]" 'once plan handed on'
}

# A card whose pull requests have merged, and whose task is finished, its
# folder gone, still gives its steps and their readings: they come from the
# hand-offs and the readings alone.
case_card_report_outlives_the_task() {
  report_demo
  card_handoffs
  readings_in_a_row $((BEGAN + 10)) 101
  [ -z "$(ls -A "$P/demo/tasks" 2>/dev/null)" ] || fail "the space has a task: $(ls -A "$P/demo/tasks")"
  local out
  out=$(card_report)
  json_is "$out" '[.steps[] | .step]' '["define","plan","breakdown","build","review","build","review","pr"]'
  json_is "$out" '[.steps[] | .open] | any' false
  json_is "$out" '[.steps[] | .readings]' '[7,30,6,10,6,4,4,17]'
  json_is "$out" '[.steps[] | .points | length]' '[7,30,6,10,6,4,4,17]'
}

# Each point of the step numbered $2, from 0, of the JSON $1 whose figures
# are not the 20.5%, 3000 MB and normal pressure readings_in_a_row gives:
# its number, from 0, and its figures.
odd_points() {
  printf '%s' "$1" | jq -c "[.steps[$2].points | to_entries[]
    | select(.value.cpu_busy != 20.5 or .value.mem_used_mb != 3000 or .value.mem_pressure != \"normal\")
    | [.key, .value.cpu_busy, .value.mem_used_mb, .value.mem_pressure]]" 2>&1
}

# A step of 2 hours and 30 minutes with a reading every 10 seconds, 900 of
# them, comes back as 60 points, each standing for 150 seconds of it and its
# 15 readings: their average CPU and memory, and the worst memory pressure.
case_card_report_thins_a_long_step_to_60_points() {
  report_demo
  handoff_at $((NOW - 9600)) ABC-4 new done define
  handoff_at $((NOW - 600)) ABC-4 define done plan
  readings_in_a_row $((NOW - 9590)) 900
  local out
  out=$(card_report ABC-4)
  json_is "$out" '.steps[0] | [.step, .seconds, .readings, .recorded, (.points | length)]' '["define",9000,900,9000,60]'
  # Every reading's seconds are in a point: together they are the recorded time.
  json_is "$out" '[.steps[0].points[] | .seconds] | [unique, add]' '[[150],9000]'
  # The points say the part of the step each stands for, one after the other, from the
  # step's start to its end.
  json_is "$out" '.steps[0].points | [.[0].start, .[0].end, .[1].start, .[59].start, .[59].end]' \
    '["2026-11-29T09:20:00Z","2026-11-29T09:22:30Z","2026-11-29T09:22:30Z","2026-11-29T11:47:30Z","2026-11-29T11:50:00Z"]'
  json_is "$out" '.steps[0].points | [range(1; length) as $i | .[$i].start == .[$i - 1].end] | all' true
  [ "$(odd_points "$out" 0)" = '[]' ] || fail "a point's figures are not its readings': $(odd_points "$out" 0)"
  # One reading in 15 with more CPU and memory, and critical pressure, raises
  # its own point's average, and no other: the 100th is in the 7th part.
  host_sql "update readings set cpu_busy = 95.5, mem_used_mb = 6000, mem_pressure = 4 where at = $((NOW - 8600));
    update readings set mem_pressure = 2 where at = $((NOW - 4600));" >/dev/null
  out=$(card_report ABC-4)
  [ "$(odd_points "$out" 0)" = '[[6,25.5,3200,"critical"],[33,20.5,3000,"warning"]]' ] ||
    fail "one reading did not count toward its own point alone: $(odd_points "$out" 0)"
  json_is "$out" '[.steps[0].points[] | .seconds] | [unique, add]' '[[150],9000]'
  # A figure that some of a point's readings lack is the average of the
  # rest, and one that none of them has is null, not 0: the 11th part has
  # no CPU, and the 14th one reading with no memory.
  host_sql "update readings set cpu_busy = null where at > $((NOW - 8100)) and at <= $((NOW - 7950));
    update readings set mem_used_mb = null where at = $((NOW - 7600));" >/dev/null
  out=$(card_report ABC-4)
  [ "$(odd_points "$out" 0)" = '[[6,25.5,3200,"critical"],[10,null,3000,"normal"],[33,20.5,3000,"warning"]]' ] ||
    fail "a figure no reading in a point had is not null: $(odd_points "$out" 0)"
  json_is "$out" '.steps[0].points[10] | [.start, .end, .seconds]' '["2026-11-29T09:45:00Z","2026-11-29T09:47:30Z",150]'
}

# A step with 60 readings comes back reading by reading, however long it
# ran, and one with 61 as 60 points: a reading that two parts share
# counts toward each for its seconds in it.
case_card_report_gives_60_readings_one_by_one() {
  report_demo
  handoff_at "$BEGAN" ABC-5 new done define
  handoff_at $((BEGAN + 1200)) ABC-5 define done plan
  handoff_at $((BEGAN + 1810)) ABC-5 plan done breakdown
  # 60 readings in the first 10 of define's 20 minutes, and 61 in plan's 10
  # minutes and 10 seconds, the 7th of them busier.
  readings_in_a_row $((BEGAN + 10)) 60
  readings_in_a_row $((BEGAN + 1210)) 61
  host_sql "update readings set cpu_busy = 86.5 where at = $((BEGAN + 1270));" >/dev/null
  local out
  out=$(card_report ABC-5)
  json_is "$out" '.steps[0] | [.step, .seconds, .readings, .recorded, (.points | length)]' '["define",1200,60,600,60]'
  json_is "$out" '.steps[0].points | [(map(.seconds) | unique), .[0].start, .[59].end]' \
    '[[10],"2026-11-29T11:00:00Z","2026-11-29T11:10:00Z"]'
  json_is "$out" '.steps[1] | [.step, .seconds, .readings, .recorded, (.points | length)]' '["plan",610,61,610,60]'
  json_is "$out" '[.steps[1].points[] | .seconds] | add' 610
  # Each part is a 60th of the 610 seconds, to the second: the 6th is 11
  # seconds, the 6th reading and the first second of the 7th, and the 7th
  # part the other 9 seconds of that reading and the first of the 8th.
  json_is "$out" '[.steps[1].points[5, 6] | [.start, .end, .seconds, .cpu_busy]]' \
    '[["2026-11-29T11:20:50Z","2026-11-29T11:21:01Z",11,26.5],["2026-11-29T11:21:01Z","2026-11-29T11:21:11Z",10,79.9]]'
  json_is "$out" '[.steps[1].points | to_entries[] | select(.value.cpu_busy != 20.5) | .key]' '[5,6]'
}

# Time with no reading has no point, so it is never given as idle or as 0:
# in a step given reading by reading, in one that is thinned, where a
# part with no reading gives no point and one recorded for some of its seconds says for
# how many of its seconds, and in a step with no reading at all.
case_card_report_gives_no_figures_for_missing_time() {
  report_demo
  handoff_at $((NOW - 7200)) ABC-6 new done define
  handoff_at $((NOW - 6600)) ABC-6 define done plan
  handoff_at $((NOW - 600)) ABC-6 plan done breakdown
  # define's 10 minutes have readings in their first and last 30 seconds.
  readings_in_a_row $((NOW - 7190)) 3
  readings_in_a_row $((NOW - 6620)) 3
  # plan's 100 minutes have them in their first 7 minutes and 30 seconds, and
  # in their last 5 minutes: 75 readings, so its points are parts of 100
  # seconds.
  readings_in_a_row $((NOW - 6590)) 45
  readings_in_a_row $((NOW - 890)) 30
  local out
  out=$(card_report ABC-6)
  json_is "$out" '.steps[0] | [.step, .seconds, .readings, .recorded]' '["define",600,6,60]'
  json_is "$out" '[.steps[0].points[] | .start]' \
    '["2026-11-29T10:00:00Z","2026-11-29T10:00:10Z","2026-11-29T10:00:20Z","2026-11-29T10:09:30Z","2026-11-29T10:09:40Z","2026-11-29T10:09:50Z"]'
  json_is "$out" '.steps[1] | [.step, .seconds, .readings, .recorded]' '["plan",6000,75,750]'
  [ "$(printf '%s' "$out" | jq -c '.steps[1].points[] | [.start, .end, .seconds]')" = '["2026-11-29T10:10:00Z","2026-11-29T10:11:40Z",100]
["2026-11-29T10:11:40Z","2026-11-29T10:13:20Z",100]
["2026-11-29T10:13:20Z","2026-11-29T10:15:00Z",100]
["2026-11-29T10:15:00Z","2026-11-29T10:16:40Z",100]
["2026-11-29T10:16:40Z","2026-11-29T10:18:20Z",50]
["2026-11-29T11:45:00Z","2026-11-29T11:46:40Z",100]
["2026-11-29T11:46:40Z","2026-11-29T11:48:20Z",100]
["2026-11-29T11:48:20Z","2026-11-29T11:50:00Z",100]' ] ||
    fail "a part with no reading has a point, or one recorded for some of its seconds does not say so: $(printf '%s' "$out" | jq -c '.steps[1].points[] | [.start, .end, .seconds]')"
  # Its figures are those of the readings it has: none is brought down by
  # the time with none.
  json_is "$out" '[.steps[0, 1].points[] | [.cpu_busy, .mem_used_mb, .mem_pressure]] | unique' '[[20.5,3000,"normal"]]'
  # breakdown is under way, with no reading yet.
  json_is "$out" '.steps[2] | [.step, .open, .seconds, .readings, .recorded, .points]' '["breakdown",true,600,0,0,[]]'
  json_is "$out" '[.steps[].points[] | select(.seconds == 0 or .cpu_busy == 0 or .mem_used_mb == 0)] | length' 0
}

# With recording off, the JSON says so, and still lists the card's steps,
# each with no readings. So it does with recording on and the readings gone.
# Neither makes the host folder or the readings.
case_card_report_says_when_recording_is_off() {
  export TZ=UTC
  host_demo
  host_tool 1 date "$NOW"
  card_handoffs
  local out before steps='["define","plan","breakdown","build","review","build","review","pr"]'
  before=$(machine_snapshot)
  out=$(card_report)
  printf '%s' "$out" | jq -e . >/dev/null || fail "not JSON with recording off: $out"
  [ ! -s "$TMP/err" ] || fail "said something on stderr with recording off: $(cat "$TMP/err")"
  json_is "$out" '[.space, .card, .recording]' '["demo","ABC-1",false]'
  json_is "$out" '[.steps[] | .step]' "$steps"
  json_is "$out" '.steps[1] | [.start, .end, .seconds, .open]' '["2026-11-29T11:01:05Z","2026-11-29T11:06:00Z",295,false]'
  json_is "$out" '[.steps[] | [.readings, .recorded, .points]] | unique' '[[0,0,[]]]'
  [ ! -e "$(host_dir)" ] || fail "made the host folder with recording off"
  [ "$(machine_snapshot)" = "$before" ] ||
    fail "changed the machine with recording off: $(diff <(printf '%s\n' "$before") <(machine_snapshot))"
  recording_on
  rm -f "$(host_db)"
  out=$(card_report)
  json_is "$out" '[.space, .card, .recording]' '["demo","ABC-1",true]'
  json_is "$out" '[.steps[] | .step]' "$steps"
  json_is "$out" '[.steps[] | [.readings, .recorded, .points]] | unique' '[[0,0,[]]]'
  [ ! -e "$(host_db)" ] || fail "made the readings with none there"
}

# A card with no hand-offs has no steps: with no store, which it does not
# make, and with a store that holds other cards' alone. A reader finds the
# same keys either way, as from `task log --json`.
case_card_report_with_no_handoffs_has_no_steps() {
  export TZ=UTC
  host_demo
  host_tool 1 date "$NOW"
  local out none='{"space":"demo","card":"ABC-1","recording":false,"steps":[]}'
  out=$(card_report)
  [ "$out" = "$none" ] || fail "with no store, printed: $out"
  [ ! -e "$HOME/.config/ocnus/ocnus.db" ] || fail "made the hand-off store"
  handoff_at "$BEGAN" ABC-2 new done define
  out=$(card_report)
  [ "$out" = "$none" ] || fail "with no hand-offs for the card, printed: $out"
  # A card ID is taken in lower case too, as the task commands take it.
  out=$("$E" host report --card demo abc-2 --json 2>&1) || fail "exited non-zero for a card in lower case: $out"
  json_is "$out" '[.card, (.steps | length), .steps[0].step]' '["ABC-2",1,"define"]'
  recording_on
  out=$(card_report)
  [ "$out" = '{"space":"demo","card":"ABC-1","recording":true,"steps":[]}' ] || fail "with recording on, printed: $out"
}

# The card form only reads. After it has given a merged card's steps, and a
# step under way that it thins, nothing on the machine has changed, the
# hand-offs and the readings included, and herdr-core was asked nothing.
case_card_report_changes_nothing() {
  report_demo
  card_handoffs
  # ABC-4's define step is under way, 2 hours and 40 minutes long, with
  # readings for all but its last 10 minutes: 60 parts of 160 seconds,
  # the last 3 of them with no reading.
  handoff_at $((NOW - 9600)) ABC-4 new done define
  readings_in_a_row $((NOW - 9590)) 900
  : > "$TMP/hc-calls.log"
  local before out
  before=$(machine_snapshot)
  out=$(card_report)
  json_is "$out" '[.steps[] | .readings]' '[7,30,6,10,6,4,4,17]'
  out=$(card_report ABC-4)
  json_is "$out" '.steps[0] | [.step, .open, .seconds, .readings, .recorded, (.points | length)]' '["define",true,9600,900,9000,57]'
  [ "$(machine_snapshot)" = "$before" ] ||
    fail "the card form changed the machine: $(diff <(printf '%s\n' "$before") <(machine_snapshot))"
  [ -z "$(hc_calls)" ] || fail "asked herdr-core something: $(hc_calls)"
}

# Fail unless `host report` with the arguments after $1 exits 1, prints
# nothing on stdout, and says on stderr what was wrong: words that match $1,
# a pattern as `case` reads one.
#   card_refused <pattern> <argument>...
card_refused() {
  local want=$1 out code=0
  shift
  out=$("$E" host report "$@" 2>"$TMP/err") || code=$?
  [ "$code" = 1 ] || fail "host report $* exited $code, not 1: $(cat "$TMP/err")"
  [ -z "$out" ] || fail "host report $* printed on stdout: $out"
  # shellcheck disable=SC2254
  case $(cat "$TMP/err") in
    $want) ;;
    *) fail "host report $* did not say what was wrong, as in $want: $(cat "$TMP/err")" ;;
  esac
}

# A request the card form cannot make sense of is refused, with exit 1, a
# message on stderr that says what was wrong, and nothing on stdout, so that
# a program never reads words as JSON. Nothing on the machine changes.
case_card_report_refuses_what_it_cannot_read() {
  report_demo
  card_handoffs
  readings_in_a_row $((BEGAN + 10)) 30
  local before store=$HOME/.config/ocnus/ocnus.db
  before=$(machine_snapshot)
  # --card without a space and a card.
  card_refused '*--card takes a space and a card*' --card
  card_refused '*--card takes a space and a card*' --card --json
  card_refused '*--card takes a space and a card*' --card demo
  card_refused '*--card takes a space and a card*' --card demo --json
  card_refused '*--card takes a space and a card*' --json --card demo
  # --card without --json, and --json without --card.
  card_refused '*--card needs --json*' --card demo ABC-1
  card_refused '*--json needs --card*' --json
  card_refused '*--json needs --card*' 7d --json
  card_refused '*--json needs --card*' --json 2026-11-29
  # A period beside them, or any other word, and either of them twice.
  card_refused "*'7d' does not go with --card*" 7d --card demo ABC-1 --json
  card_refused "*'7d' does not go with --card*" --card demo ABC-1 --json 7d
  card_refused "*'2026-11-01..2026-11-29' does not go with --card*" --card demo ABC-1 2026-11-01..2026-11-29 --json
  card_refused "*'--from' does not go with --card*" --card demo ABC-1 --json --from
  card_refused '*--card is given once*' --card demo ABC-1 --card demo ABC-2 --json
  card_refused '*--json is given once*' --card demo ABC-1 --json --json
  # A space that does not exist, and a card that is not a card ID.
  card_refused "*no ocnus space called 'nope'*" --card nope ABC-1 --json
  card_refused "*no ocnus space called 'Demo'*" --card Demo ABC-1 --json
  card_refused "*'ABC' is not a card ID*" --card demo ABC --json
  card_refused "*'7d' is not a card ID*" --card demo 7d --json
  card_refused "*is not a card ID*" --card demo "ABC-1' or '1' = '1" --json
  # Each message names the form.
  card_refused '*ocnus host report --card <space> <card> --json*' --card demo
  card_refused '*ocnus host report --card <space> <card> --json*' --json
  card_refused '*ocnus host report --card <space> <card> --json*' --card demo ABC-1
  # sqlite3 is not there to read the stores with.
  OCNUS_SQLITE=no-such-sqlite3 card_refused '*no-such-sqlite3 is not installed*' --card demo ABC-1 --json
  [ "$(machine_snapshot)" = "$before" ] ||
    fail "a refused request changed the machine: $(diff <(printf '%s\n' "$before") <(machine_snapshot))"

  # A store that cannot be read is an error, not a card with no readings or
  # no steps. The readings first: a file that is no database, then a
  # database whose readings are not the recorder's.
  cp "$(host_db)" "$TMP/readings.db"
  printf 'not a database\n' > "$(host_db)"
  before=$(machine_snapshot)
  card_refused "*could not read the readings in $(host_db)*" --card demo ABC-1 --json
  rm -f "$(host_db)"
  sqlite3 -init /dev/null "$(host_db)" 'create table readings (at integer, secs integer, cpu_busy real);' ||
    fail "could not make readings of another shape"
  card_refused "*could not read the readings in $(host_db)*" --card demo ABC-1 --json
  cp "$TMP/readings.db" "$(host_db)"
  card_report >/dev/null
  # Then the hand-offs, with the readings as they were.
  printf 'not a database\n' > "$store"
  before=$(machine_snapshot)
  card_refused "*could not read the hand-offs in $store*" --card demo ABC-1 --json
  [ "$(machine_snapshot)" = "$before" ] ||
    fail "a store it could not read was changed: $(diff <(printf '%s\n' "$before") <(machine_snapshot))"
}

# The keys that the table numbered $1, from 1, of those headed Key names, in
# the doc kept in $TMP/section: each word in backticks in a row's first
# cell, sorted, with a space after each.
doc_keys() {
  awk -v want="$1" '
    /^ *[|] Key [|]/ { n++; on = 1; next }
    on && !/^ *[|]/ { on = 0 }
    on && n == want && !/^ *[|]-/ { split($0, cell, "|"); print cell[2] }' "$TMP/section" |
    grep -o '`[a-z_]*`' | tr -d '`' | LC_ALL=C sort | tr '\n' ' '
}

# `ocnus help`, guide/recording-the-host.md, the file README.md's index gives
# for recording the host, and the opening
# of herdr's docs on it and their file on the card form, give the form that
# asks for a card's readings, and so does the usage a wrong `host` command
# gets. Their file on a worktree names it. The file on the card form has a
# table for the top of the JSON, one for a step and one for a point, and each
# names every key the JSON has there, and no other: the keys are read from
# the JSON itself, so one added later is found missing. The case's copy of
# the repo has no docs, so they are read where the tests run from.
case_card_report_is_in_the_help_and_the_readmes() {
  report_demo
  card_handoffs
  readings_in_a_row $((BEGAN + 10)) 101
  local form='ocnus host report --card <space> <card> --json' g=herdr/guide/recording-the-host
  local f out level filter want got
  "$E" help >"$TMP/help" 2>&1 || fail "help exited non-zero"
  grep -qF -- "$form" "$TMP/help" || fail "ocnus help does not give the form: $form"
  out=$("$E" host nonsense 2>&1) && fail "host nonsense exited zero"
  case $out in *'report --card <space> <card> --json'*) ;; *) fail "the usage of host does not name the form: $out" ;; esac
  cp "$ROOT/guide/recording-the-host.md" "$TMP/section" 2>/dev/null || fail "there is no guide/recording-the-host.md"
  grep -qF -- "$form" "$TMP/section" || fail "guide/recording-the-host.md does not give the form: $form"
  for f in "$g/overview.md" "$g/card-report.md"; do
    [ -f "$ROOT/$f" ] || { fail "there is no $f"; continue; }
    grep -qF -- "$form" "$ROOT/$f" || fail "$f does not give the form: $form"
  done
  grep -qF -- 'host report --card' "$ROOT/$g/in-a-worktree.md" ||
    fail "$g/in-a-worktree.md does not name the card form"
  # The tables are the file on the card form's.
  cp "$ROOT/$g/card-report.md" "$TMP/section" || { fail "could not read $g/card-report.md"; return; }
  out=$(card_report)
  level=0
  for filter in 'keys' '[.steps[] | keys[]] | unique' '[.steps[].points[] | keys[]] | unique'; do
    level=$((level + 1))
    want=$(printf '%s' "$out" | jq -r "$filter | .[]" 2>&1 | LC_ALL=C sort | tr '\n' ' ')
    got=$(doc_keys "$level")
    [ -n "$want" ] || fail "the JSON has no keys at level $level: $out"
    [ "$got" = "$want" ] ||
      fail "$g/card-report.md's table $level of the card form's keys names '$got', and the JSON has '$want'"
  done
}
