# Tests for `ocnus task events` (cli/lib/events.sh), which lists what a
# card's agents did, step by step, from the transcripts Claude Code keeps of
# the sessions ocnus records as it starts them (cli/lib/sessions.sh). The
# cases run the real CLI with the real sqlite3 and jq, with hand-offs put in
# the store at set times and transcripts written as Claude Code 2.1.337
# writes them, by the tx_ helpers in test/helpers.sh. Sourced by
# test/run.sh.

# The sessions of ABC-122's agents: the write-up agent's and the build
# agent's.
W=5f1c2a90-0d1e-4a7b-9c3d-00000000000a
B=5f1c2a90-0d1e-4a7b-9c3d-00000000000b
# A hand-off of another card, which makes the store.
BLOCK='step: build
status: done
next: review
summary: Built the export.'

# The space demo, in UTC, so that an event's clock is its time's, and the
# folders ABC-122's agents ran in: the space's, in SPACE_DIR, where the
# write-up agent runs, and the task's worktree of api, in WT, where the build
# agent runs. WT is never made: Claude Code keeps a session's transcript
# whether its folder is there or not.
ev_demo() {
  export TZ=UTC
  mkdir -p "$P/demo"
  SPACE_DIR=$P/demo
  WT=$P/demo/tasks/abc-122-export-orders-as-csv/api
}

# A hand-off of the card $2 of demo at $1, HH:MM:SS on TX_DAY, put straight
# into the store, as `task handoff` would put it at that time. The store is
# made first when it has no hand-offs yet, with one of another card.
#   ev_handoff <time> <card> <step> <status> [<next>]
ev_handoff() {
  local db=$HOME/.config/ocnus/ocnus.db
  sqlite3 -init /dev/null "$db" 'select count(*) from handoffs;' >/dev/null 2>&1 ||
    "$E" task handoff demo ZZZ-9 <<< "$BLOCK" >/dev/null || fail "could not make the store"
  sqlite3 -init /dev/null "$db" "insert into handoffs (at, space, card, step, status, next)
    values ('$(tx_second "$1")', 'demo', '$2', '$3', '$4', nullif('${5:-}', ''));" ||
    fail "could not put a hand-off for $2"
}
# The hand-offs of the card $1, one a line on stdin: the time, then the step,
# the status and what comes next, as ev_handoff takes them.
ev_handoffs() {
  local card=$1 at rest
  while read -r at rest; do
    [ -n "$at" ] || continue
    # shellcheck disable=SC2086
    ev_handoff "$at" "$card" $rest
  done
}

# The command an agent records a hand-off of ABC-122 with, as the skills
# give it: the block in a heredoc, with the step $1 and the status $2, then
# each argument after them as a line of its own.
#   handoff_cmd <step> <status> [<line>...]
handoff_cmd() {
  local step=$1 status=$2 line
  shift 2
  printf "ocnus task handoff demo ABC-122 <<'EOF'\nstep: %s\nstatus: %s\n" "$step" "$status"
  for line in "$@"; do printf '%s\n' "$line"; done
  printf 'EOF'
}

# Run `ocnus task events demo` with the arguments given: what it printed in
# out, what it said on stderr in err, and its exit code in code.
run_events() {
  code=0
  out=$("$E" task events demo "$@" 2>"$TMP/events-err") || code=$?
  err=$(cat "$TMP/events-err")
}
# Run it as run_events does, and fail unless it exits zero, saying nothing on
# stderr.
events_ok() {
  run_events "$@"
  [ "$code" = 0 ] || fail "task events demo $* exited $code: $err"
  [ -z "$err" ] || fail "task events demo $* said on stderr: $err"
}
# What jq's filter $1 gives for the JSON in out, a value a line.
ej() { printf '%s' "$out" | jq -c "$1" 2>&1; }
# Fail unless jq's filter $1 gives $2 for the JSON in out.
ej_is() {
  local got
  got=$(ej "$1")
  [ "$got" = "$2" ] || fail "$1 is $got, not $2, in: $out"
}
# Fail unless the events of the step numbered $1, from 0, in the JSON in
# out, are $2: an event a line, its kind and its text as a JSON list.
events_are() {
  local got
  got=$(ej ".steps[$1].events[] | [.kind, .text]")
  [ "$got" = "$2" ] || fail "the events of step $1 are:
$got
not:
$2"
}

# Run `ocnus task` with the arguments after $1, and fail unless it exits 1,
# prints nothing on stdout and says on stderr what matches the pattern $1.
#   events_refused <pattern> <argument>...
events_refused() {
  local want=$1 o e c=0
  shift
  o=$("$E" task "$@" 2>"$TMP/refused-err") || c=$?
  e=$(cat "$TMP/refused-err")
  [ "$c" = 1 ] || fail "task $* exited $c, not 1: $o $e"
  [ -z "$o" ] || fail "task $* printed on stdout: $o"
  case $e in $want) ;; *) fail "task $* did not say $want: $e" ;; esac
}

# ABC-122's build agent, started a second before `task start` recorded its
# row at 11:00:00, with one event of each kind in the build step, which its
# question has kept open.
one_of_each() {
  ev_handoff 11:00:00 ABC-122 start done build
  session_at ABC-122 build "$B" 10:59:59
  tx_new "$B" "$WT" 10:59:59
  tx_bash "$B" 1 11:01:00 'ocnus linear read ABC-122' "Read the card's Plan"
  tx_out "$B" 1 11:01:01 'ABC-122  Export orders as CSV'
  tx_edit "$B" 2 11:02:00 "$WT/app/export.py" 'pass' 'return rows'
  tx_bash "$B" 3 11:03:00 'ocnus tests run npm test' 'Run the tests'
  tx_fail "$B" 3 11:04:30 $'FAIL: export_keeps_the_header\n885 passed, 2 failed'
  tx_bash "$B" 4 11:05:00 "git commit -m 'feat: export orders as CSV'" 'Commit the export'
  tx_out "$B" 4 11:05:01 $'[feat/abc-122-export-orders-as-csv 1a2b3c4] feat: export orders as CSV\n 1 file changed, 3 insertions(+)'
  tx_bash "$B" 5 11:06:00 "$(handoff_cmd build needs-human 'question: Which format should the export use?' 'options: CSV | JSON')" \
    'Ask which format to use'
  ev_handoff 11:06:00 ABC-122 build needs-human
  tx_out "$B" 5 11:06:01 $'step: build\nstatus: needs-human'
  tx_say "$B" 11:07:00 'CSV, please'
}

# --- the list ---------------------------------------------------------------

# One command lists what the card's agents did, oldest first: in words, the
# card, then each step with its start, then a line an event with its time,
# its kind and its text; with --json, the same events as one line, each with
# at and clock, as `task log --json` gives them, its kind and its text. A
# card with no hand-offs says so, and its JSON has no steps.
task_events_lists_what_the_agents_did() {
  ev_demo
  events_ok ABC-122
  [ "$out" = "No hand-offs recorded for ABC-122 in 'demo'." ] || fail "with no store: $out"
  events_ok ABC-122 --json
  [ "$out" = '{"space":"demo","card":"ABC-122","steps":[]}' ] || fail "with no store, the JSON: $out"
  one_of_each
  events_ok ABC-122
  local words=$out want
  want="ABC-122 in 'demo'
build      2026-11-29T11:00:00Z, under way
  11:01  command   Read the card's Plan
  11:02  edit      Edited 1 file: app/export.py
  11:03  test run  Ran the tests: 885 passed, 2 failed
  11:05  commit    Committed 1a2b3c4 \"feat: export orders as CSV\"
  11:06  question  Asked you: Which format should the export use?
  11:07  answer    You said: CSV, please"
  [ "$words" = "$want" ] || fail "wrong list:
$words
not:
$want"
  events_ok ABC-122 --json
  [ "$(printf '%s\n' "$out" | wc -l | tr -d ' ')" = 1 ] || fail "not one line: $out"
  ej_is '[.space, .card, (.steps | length)]' '["demo","ABC-122",1]'
  ej_is '.steps[0] | [.run, .step, .start, .open, .recorded]' '[0,"build","2026-11-29T11:00:00Z",true,true]'
  ej_is '[.steps[0].events[].at]' \
    '["2026-11-29T11:01:00Z","2026-11-29T11:02:00Z","2026-11-29T11:03:00Z","2026-11-29T11:05:00Z","2026-11-29T11:06:00Z","2026-11-29T11:07:00Z"]'
  ej_is '[.steps[0].events[].kind]' '["command","edit","test run","commit","question","answer"]'
  ej_is '[.steps[0].events[] | (.at | type) == "string" and (.clock | type) == "string" and (.kind | type) == "string" and (.text | type) == "string"] | all' true
  # The same events as the words give, line for line.
  local from_json
  from_json=$(printf '%s' "$out" | jq -r '.steps[0].events[] | "  \(.clock)  \(.kind + "         " | .[0:9]) \(.text)"')
  [ "$from_json" = "$(printf '%s\n' "$words" | sed -n '3,$p')" ] ||
    fail "the JSON's events are not the words':
$from_json"
  # A card with no hand-offs, in a store that has some.
  events_ok ABC-999
  [ "$out" = "No hand-offs recorded for ABC-999 in 'demo'." ] || fail "for a card with no hand-offs: $out"
  events_ok ABC-999 --json
  [ "$out" = '{"space":"demo","card":"ABC-999","steps":[]}' ] || fail "for a card with no hand-offs, the JSON: $out"
  # A card in lower case is the card.
  events_ok abc-122 --json
  ej_is '[.card, (.steps[0].events | length)]' '["ABC-122",6]'
}

# What it cannot make sense of is refused on stderr, with exit 1 and nothing
# on stdout, so that a program never reads words as JSON: a space that does
# not exist, a card that is not a card ID, a --step that is not a step an
# agent runs, and an option it does not know.
task_events_refuses_what_it_cannot_make_sense_of() {
  ev_demo
  one_of_each
  events_refused '*usage: ocnus task events <space> <card> \[--step <step>\] \[--json\]*' events
  events_refused '*usage: ocnus task events*' events --json
  events_refused "*there is no ocnus space called 'nope'*" events nope ABC-122
  events_refused "*there is no ocnus space called 'nope'*" events nope ABC-122 --json
  events_refused "*there is no ocnus space called 'Demo'*" events Demo ABC-122 --json
  events_refused '*which card?*ocnus task events demo <card>*' events demo
  events_refused '*which card?*' events demo --json
  events_refused "*'ABC' is not a card ID*" events demo ABC --json
  events_refused "*is not a card ID*" events demo "ABC-122' or '1' = '1" --json
  events_refused "*'start' is not a step an agent runs*define plan breakdown research quick refresh build review pr*" events demo ABC-122 --step start --json
  events_refused "*'merged' is not a step an agent runs*" events demo ABC-122 --step merged
  events_refused "*'Build' is not a step an agent runs*" events demo ABC-122 --step Build --json
  events_refused "*'' is not a step an agent runs*" events demo ABC-122 --step '' --json
  events_refused '*--step takes the step to list*' events demo ABC-122 --step
  events_refused '*--step takes the step to list*' events demo ABC-122 --json --step
  events_refused '*--step is given once*' events demo ABC-122 --step build --step review --json
  events_refused '*usage: ocnus task events*' events demo ABC-122 --steps
  events_refused '*usage: ocnus task events*' events demo ABC-122 --json --refresh
  events_refused '*usage: ocnus task events*' events demo ABC-122 build
  OCNUS_SQLITE=no-such-sqlite3 events_refused '*no-such-sqlite3 is not installed*' events demo ABC-122 --json
  sqlite3 -init /dev/null "$HOME/.config/ocnus/ocnus.db" 'drop table handoffs;' || fail "could not drop the hand-offs"
  events_refused "*could not read the hand-offs in $HOME/.config/ocnus/ocnus.db*" events demo ABC-122 --json
  hide_cmd jq
  events_refused '*jq is not installed*' events demo ABC-122 --json
}

# --- under its step ---------------------------------------------------------

# ABC-122 from `task new` to its merge, with a write-up and a build session:
# the review step sends the work back to the build step once, the write-up
# agent runs `task start` after breakdown's hand-off, and the build agent
# starts a second before `task start` records its row.
written_up_and_built() {
  ev_handoffs ABC-122 <<'EOF'
11:00:00 new done define
11:01:00 define done plan
11:03:00 plan done breakdown
11:04:00 breakdown needs-human
11:05:00 breakdown answered
11:05:10 breakdown done start
11:06:00 start done build
11:10:00 build done review
11:12:00 review done build
11:15:00 build done review
11:17:00 review done pr
11:18:00 pr needs-human
11:20:00 pr done merged
EOF
  session_at ABC-122 write-up "$W" 11:00:00
  session_at ABC-122 build "$B" 11:05:58
  tx_new "$W" "$SPACE_DIR" 10:59:59 'Write up Linear card ABC-122.'
  tx_bash "$W" 1 11:00:30 'ocnus linear read ABC-122' 'Read the card'
  tx_out "$W" 1 11:00:31 'ABC-122  Export orders as CSV'
  tx_bash "$W" 2 11:01:00 "$(handoff_cmd define done 'next: plan' 'summary: Wrote the Specification.')" "Record define's hand-off"
  tx_out "$W" 2 11:01:01 'step: define'
  tx_bash "$W" 3 11:02:00 'grep -rn export app' 'Find the export code'
  tx_out "$W" 3 11:02:01 'app/export.py:1:def export'
  tx_bash "$W" 4 11:03:00 "$(handoff_cmd plan done 'next: breakdown' 'summary: Wrote the Plan.')" "Record plan's hand-off"
  tx_out "$W" 4 11:03:01 'step: plan'
  tx_bash "$W" 5 11:04:00 "$(handoff_cmd breakdown needs-human 'question: One piece. Approve it?' 'options: approve | change it')" \
    'Ask for the approval'
  tx_out "$W" 5 11:04:01 'step: breakdown'
  tx_say "$W" 11:04:50 'approve'
  tx_bash "$W" 6 11:05:00 "$(handoff_cmd breakdown answered 'answer: approve')" 'Record the approval'
  tx_out "$W" 6 11:05:01 'step: breakdown'
  tx_bash "$W" 7 11:05:10 "$(handoff_cmd breakdown done 'next: start' 'summary: Approved.')" "Record breakdown's hand-off"
  tx_out "$W" 7 11:05:11 'step: breakdown'
  tx_bash "$W" 8 11:05:20 'ocnus task start demo ABC-122' 'Start the build'
  tx_out "$W" 8 11:06:05 "Opened task 'abc-122-export-orders-as-csv'"
  tx_reply "$W" 11:06:10 'Started ABC-122.'
  tx_new "$B" "$WT" 11:05:58
  tx_bash "$B" 1 11:05:59 'ocnus linear read ABC-122' "Read the card's Plan"
  tx_out "$B" 1 11:06:01 'ABC-122  Export orders as CSV'
  tx_edit "$B" 2 11:07:00 "$WT/app/export.py" 'pass' 'return rows'
  tx_bash "$B" 3 11:10:00 "$(handoff_cmd build done 'next: review' 'summary: Built it.')" "Record the build step's hand-off"
  tx_out "$B" 3 11:10:01 'step: build'
  tx_bash "$B" 4 11:11:00 'ocnus tests run npm test' 'Run the tests'
  tx_out "$B" 4 11:11:30 '885 passed'
  tx_bash "$B" 5 11:12:00 "$(handoff_cmd review done 'next: build' 'summary: Item 2 is not met.')" 'Send item 2 back'
  tx_out "$B" 5 11:12:01 'step: review'
  tx_edit "$B" 6 11:13:00 "$WT/app/test_export.py" 'old' 'new'
  tx_bash "$B" 7 11:15:00 "$(handoff_cmd build done 'next: review' 'summary: Met item 2.')" "Record the second build step's hand-off"
  tx_out "$B" 7 11:15:01 'step: build'
  tx_bash "$B" 8 11:16:00 'git log --oneline -3' 'Read the commits'
  tx_out "$B" 8 11:16:01 '1a2b3c4 feat: export orders as CSV'
  tx_bash "$B" 9 11:17:00 "$(handoff_cmd review done 'next: pr' 'summary: All met.')" "Record the review step's hand-off"
  tx_out "$B" 9 11:17:01 'step: review'
  tx_bash "$B" 10 11:17:30 'git push -u origin HEAD' 'Push the branch'
  tx_out "$B" 10 11:17:31 'branch set up to track origin'
  tx_bash "$B" 11 11:18:00 "$(handoff_cmd pr needs-human 'question: The pull request is open. Merge it?' 'options: merged')" \
    'Wait for the merge'
  tx_out "$B" 11 11:18:01 'step: pr'
  tx_reply "$B" 11:20:30 'Merged.'
}

# The question ocnus's watch asks about a card it could not start, as a
# canceled card holds it (chain.sh), and the human's answer to it, are no
# step's, as `host report` has them: with both between the approval and the
# start, the card has the same steps as without them, and the write-up
# agent's `task start`, which `task start` held, is under breakdown still.
# Before this change they made a step of start, under way while the
# question waited.
task_events_gives_the_watchs_question_no_step() {
  ev_demo
  written_up_and_built
  sqlite3 -init /dev/null "$HOME/.config/ocnus/ocnus.db" "delete from handoffs where card = 'ABC-122';" ||
    fail "could not take ABC-122's hand-offs out"
  ev_handoffs ABC-122 <<'EOF'
11:00:00 new done define
11:01:00 define done plan
11:03:00 plan done breakdown
11:04:00 breakdown needs-human
11:05:00 breakdown answered
11:05:10 breakdown done start
11:05:30 start needs-human
11:05:45 start answered
11:06:00 start done build
11:10:00 build done review
11:12:00 review done build
11:15:00 build done review
11:17:00 review done pr
11:18:00 pr needs-human
11:20:00 pr done merged
EOF
  events_ok ABC-122 --json
  ej_is '[.steps[] | [.run, .step, .start, .end, .open, .recorded]]' '[[1,"define","2026-11-29T11:00:00Z","2026-11-29T11:01:00Z",false,true],[1,"plan","2026-11-29T11:01:00Z","2026-11-29T11:03:00Z",false,true],[1,"breakdown","2026-11-29T11:03:00Z","2026-11-29T11:05:10Z",false,true],[1,"build","2026-11-29T11:06:00Z","2026-11-29T11:10:00Z",false,true],[1,"review","2026-11-29T11:10:00Z","2026-11-29T11:12:00Z",false,true],[1,"build","2026-11-29T11:12:00Z","2026-11-29T11:15:00Z",false,true],[1,"review","2026-11-29T11:15:00Z","2026-11-29T11:17:00Z",false,true],[1,"pr","2026-11-29T11:17:00Z","2026-11-29T11:20:00Z",false,true]]'
  events_are 2 '["question","Asked you: One piece. Approve it?"]
["answer","You said: approve"]
["command","Record the approval"]
["command","Record breakdown'"'"'s hand-off"]
["command","Start the build"]'
  # While the question waits, no step is under way.
  sqlite3 -init /dev/null "$HOME/.config/ocnus/ocnus.db" "delete from handoffs where card = 'ABC-122' and at > '$(tx_second 11:05:30)';" ||
    fail "could not take ABC-122's later hand-offs out"
  events_ok ABC-122 --json
  ej_is '[.steps[] | [.step, .open]]' '[["define",false],["plan",false],["breakdown",false]]'
}

# Each event is under the step it happened in, each time the card was in a
# step, timed as `task log` times it: the command that records a hand-off
# is in the step it ends, the write-up agent's `task start` is under
# breakdown, nothing a session wrote is in the other phase's steps, and the
# build agent's first command is under build, though it came a second before
# `task start` recorded its row. --step gives one step alone, every time the
# card was in it.
task_events_puts_each_event_under_its_step() {
  ev_demo
  written_up_and_built
  events_ok ABC-122 --json
  ej_is '[.steps[] | [.run, .step, .start, .end, .open, .recorded]]' '[[1,"define","2026-11-29T11:00:00Z","2026-11-29T11:01:00Z",false,true],[1,"plan","2026-11-29T11:01:00Z","2026-11-29T11:03:00Z",false,true],[1,"breakdown","2026-11-29T11:03:00Z","2026-11-29T11:05:10Z",false,true],[1,"build","2026-11-29T11:06:00Z","2026-11-29T11:10:00Z",false,true],[1,"review","2026-11-29T11:10:00Z","2026-11-29T11:12:00Z",false,true],[1,"build","2026-11-29T11:12:00Z","2026-11-29T11:15:00Z",false,true],[1,"review","2026-11-29T11:15:00Z","2026-11-29T11:17:00Z",false,true],[1,"pr","2026-11-29T11:17:00Z","2026-11-29T11:20:00Z",false,true]]'
  # The same spans from `task log --json` alone: a step starts at the `at`
  # of the row before its first and ends at the `at` of its last.
  local log want
  log=$("$E" task log demo ABC-122 --json 2>&1) || fail "task log --json exited non-zero: $log"
  want=$(printf '%s' "$log" | jq -c '.steps as $r | reduce range(0; $r | length) as $i ([];
    if $r[$i].kind == "start" then .
    elif $i > 0 and $r[$i - 1].step == $r[$i].step then .[:-1] + [.[-1] | .end = $r[$i].at]
    else . + [{step: $r[$i].step, start: $r[[$i - 1, 0] | max].at, end: $r[$i].at}] end)' 2>&1)
  ej_is '[.steps[] | {step, start, end}]' "$want"
  events_are 0 '["command","Read the card"]
["command","Record define'"'"'s hand-off"]'
  events_are 1 '["command","Find the export code"]
["command","Record plan'"'"'s hand-off"]'
  events_are 2 '["question","Asked you: One piece. Approve it?"]
["answer","You said: approve"]
["command","Record the approval"]
["command","Record breakdown'"'"'s hand-off"]
["command","Start the build"]'
  events_are 3 '["command","Read the card'"'"'s Plan"]
["edit","Edited 1 file: app/export.py"]
["command","Record the build step'"'"'s hand-off"]'
  ej_is '.steps[3].events[0].at' '"2026-11-29T11:05:59Z"'
  events_are 4 '["test run","Ran the tests: 885 passed"]
["command","Send item 2 back"]'
  events_are 5 '["edit","Edited 1 file: app/test_export.py"]
["command","Record the second build step'"'"'s hand-off"]'
  events_are 6 '["command","Read the commits"]
["command","Record the review step'"'"'s hand-off"]'
  events_are 7 '["command","Push the branch"]
["question","Asked you: The pull request is open. Merge it?"]'
  # One step alone: both times the card was in review, and nothing else.
  events_ok ABC-122 --step review --json
  ej_is '[.space, .card]' '["demo","ABC-122"]'
  ej_is '[.steps[] | [.step, .start, .end]]' '[["review","2026-11-29T11:10:00Z","2026-11-29T11:12:00Z"],["review","2026-11-29T11:15:00Z","2026-11-29T11:17:00Z"]]'
  events_are 0 '["test run","Ran the tests: 885 passed"]
["command","Send item 2 back"]'
  events_are 1 '["command","Read the commits"]
["command","Record the review step'"'"'s hand-off"]'
  events_ok ABC-122 --step review
  want="ABC-122 in 'demo'
review     2026-11-29T11:10:00Z
  11:11  test run  Ran the tests: 885 passed
  11:12  command   Send item 2 back
review     2026-11-29T11:15:00Z
  11:16  command   Read the commits
  11:17  command   Record the review step's hand-off"
  [ "$out" = "$want" ] || fail "wrong list for --step review:
$out"
  # A step the card has not been in yet has no entry.
  ev_handoffs ABC-7 <<'EOF'
11:00:00 new done define
EOF
  events_ok ABC-7 --step pr --json
  [ "$out" = '{"space":"demo","card":"ABC-7","steps":[]}' ] || fail "for a step the card has not been in: $out"
  events_ok ABC-7 --step pr
  [ "$out" = "ABC-7 in 'demo' has not been in pr." ] || fail "for a step the card has not been in, in words: $out"
}

# A quick card's quick step is a step of the write-up phase, as define, plan
# and breakdown are: its write-up session's events go under it, the question,
# the human's answer and the write-up agent's `task start` among them, and
# --step quick lists it alone.
task_events_lists_a_quick_cards_quick_step() {
  ev_demo
  ev_handoffs ABC-122 <<'EOF'
11:00:00 new done quick
11:02:00 quick needs-human
11:03:00 quick answered
11:03:10 quick done start
11:04:00 start done refresh
EOF
  session_at ABC-122 write-up "$W" 11:00:00
  tx_new "$W" "$SPACE_DIR" 10:59:59 'Write up Linear card ABC-122 on the quick path.'
  tx_bash "$W" 1 11:00:30 'ocnus linear read ABC-122' 'Read the card'
  tx_out "$W" 1 11:00:31 'ABC-122  Say No orders yet on the empty orders page'
  tx_bash "$W" 2 11:02:00 "$(handoff_cmd quick needs-human 'question: Approve ABC-122 on the quick path, and start its build phase?' \
    'options: approve and start | take the full write-up instead | change something')" 'Ask for the approval'
  tx_out "$W" 2 11:02:01 'step: quick'
  tx_say "$W" 11:02:50 'approve and start'
  tx_bash "$W" 3 11:03:00 "$(handoff_cmd quick answered 'answer: approve and start')" 'Record the approval'
  tx_out "$W" 3 11:03:01 'step: quick'
  tx_bash "$W" 4 11:03:10 "$(handoff_cmd quick done 'next: start' 'summary: Approved.')" "Record the quick step's hand-off"
  tx_out "$W" 4 11:03:11 'step: quick'
  tx_bash "$W" 5 11:03:20 'ocnus task start demo ABC-122' 'Start the build phase'
  tx_out "$W" 5 11:04:05 "Opened task 'abc-122-say-no-orders-yet-on'"
  events_ok ABC-122 --step quick --json
  ej_is '[.steps[] | [.run, .step, .start, .end, .open, .recorded]]' '[[1,"quick","2026-11-29T11:00:00Z","2026-11-29T11:03:10Z",false,true]]'
  events_are 0 '["command","Read the card"]
["question","Asked you: Approve ABC-122 on the quick path, and start its build phase?"]
["answer","You said: approve and start"]
["command","Record the approval"]
["command","Record the quick step'"'"'s hand-off"]
["command","Start the build phase"]'
}

# --- each kind's line -------------------------------------------------------

# ABC-122's build agent, started at 11:00:00 with `task start`'s row, its
# build step under way.
building() {
  ev_handoff 11:00:00 ABC-122 start done build
  session_at ABC-122 build "$B" 11:00:00
  tx_new "$B" "$WT" 11:00:00
}

# Edits made one after another are one event, which names each file once,
# from the folder the agent runs in, or by its whole path outside it. A Read
# between them is no event, so it parts nothing; a command is. An edit that
# failed is left out.
task_events_joins_edits_one_after_another() {
  ev_demo
  building
  tx_edit "$B" 1 11:01:00 "$WT/app/export.py" 'a' 'b'
  tx_read "$B" 2 11:01:10 "$WT/app/test_export.py" 'def test(): pass'
  tx_write "$B" 3 11:01:20 "$WT/app/test_export.py" 'def test_export(): pass'
  tx_edit "$B" 4 11:01:30 "$WT/app/export.py" 'b' 'c'
  tx_edit "$B" 5 11:01:40 "$WT/app/views.py" 'x' 'y' failed
  tx_write "$B" 6 11:01:45 "$WT/app/new.py" 'z' failed
  tx_reply "$B" 11:01:50 'Now the README.'
  tx_bash "$B" 7 11:02:00 'bash -n app/export.sh' 'Check the syntax'
  tx_out "$B" 7 11:02:01 ''
  tx_edit "$B" 8 11:03:00 "$WT/README.md" 'old' 'new'
  tx_write "$B" 9 11:03:10 /tmp/notes.md 'notes'
  tx_write "$B" 10 11:03:20 "$WT/README.md" 'all new'
  events_ok ABC-122 --json
  ej_is '[.steps[0].events[] | [.at, .kind, .text, .files, .count]]' '[["2026-11-29T11:01:00Z","edit","Edited 2 files: app/export.py, app/test_export.py",["app/export.py","app/test_export.py"],2],["2026-11-29T11:02:00Z","command","Check the syntax",null,null],["2026-11-29T11:03:00Z","edit","Edited 2 files: README.md, /tmp/notes.md",["README.md","/tmp/notes.md"],2]]'
  ej_is '[.steps[0].events[] | keys]' '[["at","clock","count","files","kind","text"],["at","clock","kind","text"],["at","clock","count","files","kind","text"]]'
}

# A test run says how many cases passed and how many failed, from the last
# line it printed with <n> passed, or from the first command after it that
# names its output file and printed such a line, as for a run in the
# background, or one whose output went to a file. Without such a line it has
# no totals, and with no result yet, or in the background with no notice
# that it ended, it is still going: never 0. A command that only mentions
# `ocnus tests run`, in a heredoc, is a command.
task_events_gives_each_test_runs_totals() {
  ev_demo
  building
  local s=$TMP/scratch
  tx_bash "$B" 1 11:01:00 'ocnus tests run npm test' 'Run the whole suite'
  tx_fail "$B" 1 11:02:00 $'FAIL: a_case\nFAIL: another_case\n885 passed, 2 failed'
  tx_bash "$B" 2 11:03:00 'OCNUS_TEST_JOBS=1 ocnus tests run npm test -- task' 'Run the task tests'
  tx_out "$B" 2 11:03:30 $'> test/run.sh task\n\n902 passed'
  tx_bash "$B" 3 11:04:00 "ocnus tests run npm test > $s/suite.out 2>&1; echo \"exit \$?\" >> $s/suite.out" \
    'Run the suite in the background' background
  tx_bg "$B" 3 11:04:01 "$HOME/.claude/tasks/b3.output"
  tx_bash "$B" 4 11:05:00 "tail -n 3 $s/suite.out" 'See how far the suite has got'
  tx_out "$B" 4 11:05:01 '> test/run.sh'
  tx_ended "$B" 3 11:09:00
  tx_bash "$B" 5 11:09:10 "tail -n 3 $s/suite.out" 'Read how the suite ended'
  tx_out "$B" 5 11:09:11 $'929 passed\nexit 0'
  tx_bash "$B" 6 11:10:00 'ocnus tests run npm test > "$S/again.out" 2>&1' 'Run the suite again'
  tx_out "$B" 6 11:12:00 ''
  tx_bash "$B" 7 11:12:10 "S=$s; tail -n 1 \"\$S/again.out\"" 'Read how it ended'
  tx_out "$B" 7 11:12:11 '930 passed, 0 failed'
  tx_bash "$B" 8 11:13:00 'ocnus tests run test/run.sh --case task a_case /tmp/count' 'Run one case'
  tx_out "$B" 8 11:13:05 ''
  tx_bash "$B" 9 11:14:00 "$(handoff_cmd build done 'next: review' 'summary: Ran ocnus tests run npm test, and it passed.')" \
    "Record the build step's hand-off"
  tx_out "$B" 9 11:14:01 'step: build'
  tx_bash "$B" 10 11:15:00 'ocnus tests run npm test -- install > /tmp/install.out 2>&1' 'Run the install tests in the background' background
  tx_bg "$B" 10 11:15:01 /tmp/b10.output
  tx_ended "$B" 10 11:16:00
  tx_bash "$B" 11 11:17:00 'ocnus tests run npm test -- host > /tmp/host.out 2>&1' 'Run the host tests in the background' background
  tx_bg "$B" 11 11:17:01 /tmp/b11.output
  tx_bash "$B" 12 11:18:00 'ocnus tests run npm test' 'Run the suite once more'
  events_ok ABC-122 --json
  local got want
  got=$(ej '.steps[0].events[] | [.kind, .passed, .failed, .running, .text]')
  want='["test run",885,2,false,"Ran the tests: 885 passed, 2 failed"]
["test run",902,null,false,"Ran the tests: 902 passed"]
["test run",929,null,false,"Ran the tests: 929 passed"]
["command",null,null,null,"See how far the suite has got"]
["command",null,null,null,"Read how the suite ended"]
["test run",930,0,false,"Ran the tests: 930 passed, 0 failed"]
["command",null,null,null,"Read how it ended"]
["test run",null,null,false,"Ran the tests, no totals"]
["command",null,null,null,"Record the build step'"'"'s hand-off"]
["test run",null,null,false,"Ran the tests, no totals"]
["test run",null,null,true,"Running the tests"]
["test run",null,null,true,"Running the tests"]'
  [ "$got" = "$want" ] || fail "wrong test runs:
$got
not:
$want"
  ej_is '[.steps[0].events[] | select(.kind == "test run") | keys] | unique' '[["at","clock","failed","kind","passed","running","text"]]'
}

# A commit gives its short hash and its subject, from git's own line, or
# from a `git log --oneline` line after it: the one whose subject is the
# first line of the message the command gave, or the first when it gave
# none, as when a merge is concluded with --no-edit. A commit that printed
# neither, or that failed, is a command.
task_events_gives_each_commits_hash_and_subject() {
  ev_demo
  building
  local fix
  fix=$(cat <<'CMD'
git commit -q -m "$(cat <<'EOF'
fix: keep the header

The header row was dropped.
EOF
)" && git log --oneline --reverse -3
CMD
)
  tx_bash "$B" 1 11:01:00 "git add -A && git commit -m 'feat: export orders as CSV'" 'Commit the export'
  tx_out "$B" 1 11:01:01 $'[feat/abc-122-export-orders-as-csv 1a2b3c4] feat: export orders as CSV\n 2 files changed, 9 insertions(+)'
  tx_bash "$B" 2 11:02:00 "$fix" 'Commit the fix'
  tx_out "$B" 2 11:02:01 $'0aa0aa0 chore: start\n1a2b3c4 feat: export orders as CSV\n5e6f7a8 fix: keep the header'
  tx_bash "$B" 3 11:03:00 'git commit --no-edit -q && git log --oneline -2' 'Conclude the merge of main'
  tx_out "$B" 3 11:03:01 $'9f8e7d6 Merge remote-tracking branch \'origin/main\' into feat/abc-122-export-orders-as-csv\n5e6f7a8 fix: keep the header'
  tx_bash "$B" 4 11:04:00 "git commit -q -m 'docs: say so'" 'Commit the docs'
  tx_out "$B" 4 11:04:01 ''
  tx_bash "$B" 5 11:05:00 "git commit -m 'feat: more'" 'Commit the rest'
  tx_fail "$B" 5 11:05:01 'husky - pre-commit hook exited with code 1'
  tx_bash "$B" 6 11:06:00 'git -C /tmp/api commit -m "fix: escape the \"quotes\""' 'Commit in api'
  tx_out "$B" 6 11:06:01 '[main 7b7b7b7] fix: escape the "quotes"'
  tx_bash "$B" 7 11:07:00 "git commit -q -m 'fix: other' && git log --oneline -1" 'Commit another fix'
  tx_out "$B" 7 11:07:01 '1111111 chore: something else'
  tx_bash "$B" 8 11:08:00 'git log --oneline -1' 'Read the last commit'
  tx_out "$B" 8 11:08:01 '1a2b3c4 feat: export orders as CSV'
  events_ok ABC-122 --json
  local got want
  got=$(ej '.steps[0].events[] | [.kind, .hash, .subject, .text]')
  want='["commit","1a2b3c4","feat: export orders as CSV","Committed 1a2b3c4 \"feat: export orders as CSV\""]
["commit","5e6f7a8","fix: keep the header","Committed 5e6f7a8 \"fix: keep the header\""]
["commit","9f8e7d6","Merge remote-tracking branch '"'"'origin/main'"'"' into feat/abc-122-export-orders-as-csv","Committed 9f8e7d6 \"Merge remote-tracking branch '"'"'origin/main'"'"' into feat/abc-122-export-orders-as-csv\""]
["command",null,null,"Commit the docs"]
["command",null,null,"Commit the rest"]
["commit","7b7b7b7","fix: escape the \"quotes\"","Committed 7b7b7b7 \"fix: escape the \"quotes\"\""]
["command",null,null,"Commit another fix"]
["command",null,null,"Read the last commit"]'
  [ "$got" = "$want" ] || fail "wrong commits:
$got
not:
$want"
  ej_is '[.steps[0].events[] | select(.kind == "commit") | keys] | unique' '[["at","clock","hash","kind","subject","text"]]'
}

# A command, any other command the agent ran, says what it was for, as the
# agent described it when it ran it, or the program it ran when it gave no
# description, whether it worked, failed or is still going. Every text is
# one line of at most 200 characters. Calls to other tools are no events.
task_events_says_what_each_command_was_for() {
  ev_demo
  building
  local long
  long=$(printf 'word %.0s' $(seq 1 60))
  tx_bash "$B" 1 11:01:00 "sed -n '1,20p' cli/lib/events.sh" 'Read the start of events.sh'
  tx_out "$B" 1 11:01:01 '# What a card'
  tx_bash "$B" 2 11:02:00 'git status --short'
  tx_out "$B" 2 11:02:01 ' M app/export.py'
  tx_bash "$B" 3 11:03:00 'S=/tmp/x; "$S/one.sh" task a_case'
  tx_out "$B" 3 11:03:01 'ok'
  tx_bash "$B" 4 11:04:00 'cd /tmp/x && npm install'
  tx_fail "$B" 4 11:04:30 'npm ERR! code ENOENT'
  tx_bash "$B" 5 11:05:00 'true' "$long"
  tx_out "$B" 5 11:05:01 ''
  tx_bash "$B" 6 11:06:00 'true' $'Two\tlines,\nand an \033[31mescape'
  tx_out "$B" 6 11:06:01 ''
  tx_read "$B" 7 11:07:00 "$WT/app/export.py" 'def export(): pass'
  tx_call "$B" 8 11:08:00 Grep '{"pattern":"export","path":"app"}'
  tx_out "$B" 8 11:08:01 'app/export.py'
  tx_call "$B" 9 11:09:00 Skill '{"skill":"sdlc-build"}'
  tx_out "$B" 9 11:09:01 'Launching skill: sdlc-build'
  tx_call "$B" 10 11:10:00 mcp__linear-server__get_issue '{"id":"ABC-122"}'
  tx_out "$B" 10 11:10:01 '{"title":"Export orders as CSV"}'
  tx_call "$B" 11 11:11:00 Agent '{"description":"Look around","prompt":"Find the export"}'
  tx_out "$B" 11 11:11:01 'Found it.'
  tx_bash "$B" 12 11:12:00 'npm test -- --watch=false' 'Run the tests without ocnus'
  events_ok ABC-122 --json
  local got want
  got=$(ej '.steps[0].events[] | [.kind, .text]')
  want='["command","Read the start of events.sh"]
["command","Ran git"]
["command","Ran one.sh"]
["command","Ran npm"]
["command","'"$(printf '%s' "$long" | cut -c1-197)"'..."]
["command","Two lines, and an [31mescape"]
["command","Run the tests without ocnus"]'
  [ "$got" = "$want" ] || fail "wrong commands:
$got
not:
$want"
  ej_is '[.steps[0].events[] | .text | length <= 200] | all' true
  ej_is '.steps[0].events[4].text | length' 200
}

# A question is what the agent asked the human in a needs-human hand-off
# that was recorded, and an answer what the human said to the agent: not
# ocnus's first message, a message from ocnus's watch, brief, a skill's
# text, a summary Claude Code made of the conversation, or its notice that a
# command ended.
task_events_lists_questions_and_answers() {
  ev_demo
  building
  tx_say "$B" 11:00:30 'brief'
  tx_say "$B" 11:00:40 $'<command-message>brief</command-message>\n<command-name>/brief</command-name>'
  tx_line "$B" 11:00:41 '{"type":"user","isMeta":true,"message":{"role":"user","content":[{"type":"text","text":"Base directory for this skill: /x/brief"}]},"sourceToolUseID":"toolu_s"}'
  tx_bash "$B" 1 11:01:00 "$(handoff_cmd build needs-human 'summary: Two formats are asked for.' 'question: Which format should the export use?' 'options: CSV | JSON')" \
    'Ask which format to use'
  tx_out "$B" 1 11:01:01 $'step: build\nstatus: needs-human'
  tx_say "$B" 11:02:00 'CSV'
  tx_bash "$B" 2 11:03:00 "$(handoff_cmd build needs-human 'question: And the header?')" 'Ask about the header'
  tx_fail "$B" 2 11:03:01 "ocnus: a hand-off with status needs-human needs a 'options:' line."
  tx_bash "$B" 3 11:04:00 "$(handoff_cmd build answered 'answer: CSV')" "Record the human's answer"
  tx_out "$B" 3 11:04:01 'step: build'
  tx_say "$B" 11:05:00 'ocnus-merges: acme/api#7 is in conflict with its default branch. Bring it up to date, as sdlc-pr says.'
  tx_line "$B" 11:05:30 '{"type":"user","message":{"role":"user","content":"and keep the header row"},"origin":{"kind":"human"},"promptSource":"queued"}'
  tx_line "$B" 11:06:00 '{"type":"user","isCompactSummary":true,"message":{"role":"user","content":"This session is being continued from a previous conversation."}}'
  tx_ended "$B" 9 11:06:30
  tx_line "$B" 11:07:00 '{"type":"user","message":{"role":"user","content":[{"type":"text","text":"[Request interrupted by user]"}]}}'
  tx_say "$B" 11:08:00 $'<command-message>sdlc-review</command-message>\n<command-name>/sdlc-review</command-name>\n<command-args>ABC-122</command-args>'
  events_ok ABC-122 --json
  local got want
  got=$(ej '.steps[0].events[] | [.kind, .text]')
  want='["question","Asked you: Which format should the export use?"]
["answer","You said: CSV"]
["command","Ask about the header"]
["command","Record the human'"'"'s answer"]
["answer","You said: and keep the header row"]
["answer","You said: /sdlc-review ABC-122"]'
  [ "$got" = "$want" ] || fail "wrong questions and answers:
$got
not:
$want"
}

# --- no code ----------------------------------------------------------------

# No event holds a file's contents or a diff, whether it would come from an
# edit, from a command's own text or from what a command printed: every
# place code can be in a transcript holds a marker, and neither the words
# nor the JSON does.
task_events_never_gives_code() {
  ev_demo
  building
  local mark=QX7Z_CODE_MARK commit
  commit=$(printf '%s\n' "git commit -m \"\$(cat <<'EOF'" 'feat: export orders as CSV' '' "The body says $mark." 'EOF' ')"')
  tx_edit "$B" 1 11:01:00 "$WT/app/export.py" "old $mark" "new $mark"
  tx_write "$B" 2 11:02:00 "$WT/app/new.py" "print('$mark')"
  tx_bash "$B" 3 11:03:00 "cat > /tmp/x.sh <<'EOF'
echo $mark
EOF" 'Write a script'
  tx_out "$B" 3 11:03:01 ''
  tx_bash "$B" 4 11:04:00 "sed -i '' 's/$mark/y/' app/export.py"
  tx_out "$B" 4 11:04:01 ''
  tx_bash "$B" 5 11:05:00 'grep -rn y app' 'Find it'
  tx_out "$B" 5 11:05:01 "app/export.py:3: $mark"
  tx_bash "$B" 6 11:06:00 'ocnus tests run npm test' 'Run the tests'
  tx_fail "$B" 6 11:07:00 "FAIL: export_works: expected $mark
868 passed, 2 failed"
  tx_bash "$B" 7 11:08:00 "$commit" 'Commit the export'
  tx_out "$B" 7 11:08:01 $'[feat/abc-122-export-orders-as-csv 1a2b3c4] feat: export orders as CSV\n 1 file changed'
  tx_reply "$B" 11:09:00 "I changed $mark to y."
  tx_reply "$B" 11:09:10 "Thinking about $mark." thinking
  tx_bash "$B" 8 11:10:00 "$(handoff_cmd build needs-human "summary: Changed $mark." 'question: Keep the change?' 'options: yes | no')" \
    'Ask whether to keep it'
  tx_out "$B" 8 11:10:01 "summary: Changed $mark."
  grep -q "$mark" "$(tx_file "$B")" || fail "the transcript has no marker to leave out"
  events_ok ABC-122
  case $out in *"$mark"*) fail "the words give code: $out" ;; esac
  case $out in *'Edited 2 files: app/export.py, app/new.py'*'Ran sed'*'Ran the tests: 868 passed, 2 failed'*'Committed 1a2b3c4'*'Asked you: Keep the change?'*) ;;
    *) fail "the words do not list the events: $out" ;;
  esac
  events_ok ABC-122 --json
  case $out in *"$mark"*) fail "the JSON gives code: $out" ;; esac
  ej_is '[.steps[0].events[].kind]' '["edit","command","command","command","test run","commit","question"]'
}

# --- while it works, and after the merge ------------------------------------

# While the agent works, its step is open and lists what it has done so far:
# a command with no result yet, and not the last line, which Claude Code is
# still writing.
task_events_lists_what_the_agent_has_done_so_far() {
  ev_demo
  ev_handoff 11:00:00 ABC-122 start done build
  session_at ABC-122 build "$B" 10:59:59
  tx_new "$B" "$WT" 10:59:59
  tx_bash "$B" 1 11:01:00 'ocnus linear read ABC-122' "Read the card's Plan"
  tx_out "$B" 1 11:01:01 'ABC-122  Export orders as CSV'
  tx_edit "$B" 2 11:02:00 "$WT/app/export.py" 'pass' 'return rows'
  tx_bash "$B" 3 11:03:00 'npm install' 'Install what the tests need'
  printf '%s' '{"parentUuid":null,"isSidechain":false,"type":"assistant","timestamp":"2026-11-29T11:04:00.250Z","message":{"content":[{"type":"tool_use","id":"toolu_9","name":"Bash","input":{"command":"ls' \
    >> "$(tx_file "$B")"
  events_ok ABC-122 --json
  ej_is '[.steps[] | [.step, .start, .open, .recorded]]' '[["build","2026-11-29T11:00:00Z",true,true]]'
  ej_is '.steps[0].end > "2026-11-29T11:04:00Z"' true
  events_are 0 '["command","Read the card'"'"'s Plan"]
["edit","Edited 1 file: app/export.py"]
["command","Install what the tests need"]'
  events_ok ABC-122
  case $out in *'build      2026-11-29T11:00:00Z, under way'*'11:03  command   Install what the tests need') ;;
    *) fail "the words do not list the step under way: $out" ;;
  esac
}

# Once the card has merged and its task is finished, the list is still given,
# for as long as Claude Code keeps the transcript.
task_events_lists_a_merged_cards_events() {
  ev_demo
  ev_handoffs ABC-122 <<'EOF'
11:00:00 start done build
11:05:00 build done review
11:08:00 review done pr
11:09:00 pr needs-human
11:20:00 pr done merged
EOF
  session_at ABC-122 build "$B" 10:59:59
  tx_new "$B" "$WT" 10:59:59
  tx_edit "$B" 1 11:02:00 "$WT/app/export.py" 'pass' 'return rows'
  tx_bash "$B" 2 11:05:00 "$(handoff_cmd build done 'next: review' 'summary: Built it.')" "Record the build step's hand-off"
  tx_out "$B" 2 11:05:01 'step: build'
  tx_bash "$B" 3 11:06:00 'ocnus tests run npm test' 'Run the tests'
  tx_out "$B" 3 11:07:00 '885 passed'
  tx_bash "$B" 4 11:09:00 "$(handoff_cmd pr needs-human 'question: Merge it?' 'options: merged')" 'Wait for the merge'
  tx_out "$B" 4 11:09:01 'step: pr'
  [ ! -e "$P/demo/tasks" ] || fail "the case has a task folder"
  events_ok ABC-122 --json
  ej_is '[.steps[] | [.step, .end, .open, .recorded, (.events | length)]]' \
    '[["build","2026-11-29T11:05:00Z",false,true,2],["review","2026-11-29T11:08:00Z",false,true,1],["pr","2026-11-29T11:20:00Z",false,true,1]]'
  events_are 1 '["test run","Ran the tests: 885 passed"]'
  events_are 2 '["question","Asked you: Merge it?"]'
}

# --- not recorded -----------------------------------------------------------

# A step shows as not recorded, in words and in --json, never as a step in
# which the agent did nothing, when its agent's session was not recorded, or
# when Claude Code no longer keeps the transcript. A step that is recorded
# and holds nothing that counts has no events. The step under way is
# recorded once its agent's session has a transcript, before the agent has
# written anything in it.
task_events_says_when_a_step_is_not_recorded() {
  ev_demo
  # ABC-1 has no session at all, as for a card from before sessions were
  # recorded.
  ev_handoffs ABC-1 <<'EOF'
11:00:00 new done define
11:01:00 define done plan
11:02:00 plan done breakdown
EOF
  events_ok ABC-1 --json
  ej_is '[.steps[] | [.step, .open, .recorded, .events]]' '[["define",false,false,null],["plan",false,false,null],["breakdown",true,false,null]]'
  events_ok ABC-1
  local want="ABC-1 in 'demo'
define     2026-11-29T11:00:00Z
  not recorded
plan       2026-11-29T11:01:00Z
  not recorded
breakdown  2026-11-29T11:02:00Z, under way
  not recorded"
  [ "$out" = "$want" ] || fail "wrong words for a card with no session:
$out"
  # ABC-2's session is recorded, and Claude Code no longer keeps its
  # transcript.
  local w2=5f1c2a90-0d1e-4a7b-9c3d-000000000002
  ev_handoffs ABC-2 <<'EOF'
11:00:00 new done define
11:01:00 define done plan
EOF
  session_at ABC-2 write-up "$w2" 11:00:00
  tx_new "$w2" "$SPACE_DIR" 11:00:00 'Write up Linear card ABC-2.'
  tx_bash "$w2" 1 11:00:30 'ocnus linear read ABC-2' 'Read the card'
  tx_out "$w2" 1 11:00:31 'ABC-2  Second card'
  events_ok ABC-2 --json
  ej_is '[.steps[] | [.step, .recorded, (.events | length)]]' '[["define",true,1],["plan",true,0]]'
  rm "$(tx_file "$w2")"
  events_ok ABC-2 --json
  ej_is '[.steps[] | [.step, .recorded, .events]]' '[["define",false,null],["plan",false,null]]'
  # ABC-3 was written up before sessions were recorded, and built after: its
  # build session is the only one recorded. Its review step has only a Read
  # and a reply, which are no events.
  local b3=5f1c2a90-0d1e-4a7b-9c3d-000000000003
  ev_handoffs ABC-3 <<'EOF'
11:00:00 new done define
11:01:00 define done plan
11:02:00 plan done breakdown
11:03:00 breakdown done start
11:04:00 start done build
11:06:00 build done review
EOF
  session_at ABC-3 build "$b3" 11:03:59
  tx_new "$b3" "$WT" 11:03:59
  tx_bash "$b3" 1 11:05:00 'ocnus tests run npm test' 'Run the tests'
  tx_out "$b3" 1 11:05:30 '885 passed'
  tx_bash "$b3" 2 11:06:00 'ocnus task handoff demo ABC-3' "Record the build step's hand-off"
  tx_out "$b3" 2 11:06:00 'step: build'
  tx_read "$b3" 3 11:07:00 "$WT/app/export.py" 'def export(): pass'
  tx_reply "$b3" 11:07:30 'Checking item 1.'
  events_ok ABC-3 --json
  ej_is '[.steps[] | [.step, .open, .recorded, (.events | if . == null then null else length end)]]' \
    '[["define",false,false,null],["plan",false,false,null],["breakdown",false,false,null],["build",false,true,2],["review",true,true,0]]'
  ej_is '.steps[4].events' '[]'
  events_ok ABC-3 --step review
  want="ABC-3 in 'demo'
review     2026-11-29T11:06:00Z, under way
  nothing to list"
  [ "$out" = "$want" ] || fail "wrong words for a recorded step with nothing to list:
$out"
  # ABC-4's build agent runs in another harness, whose session has no ID.
  ev_handoffs ABC-4 <<'EOF'
11:00:00 start done build
EOF
  session_at ABC-4 build '' 11:00:00
  events_ok ABC-4 --json
  ej_is '[.steps[] | [.step, .open, .recorded, .events]]' '[["build",true,false,null]]'
  # ABC-5's review step has just opened: its agent has written nothing in it
  # yet, and its session has a transcript, so it is recorded, with nothing.
  local b5=5f1c2a90-0d1e-4a7b-9c3d-000000000005
  ev_handoffs ABC-5 <<'EOF'
11:00:00 start done build
11:05:00 build done review
EOF
  session_at ABC-5 build "$b5" 10:59:59
  tx_new "$b5" "$WT" 10:59:59
  tx_bash "$b5" 1 11:05:00 'ocnus task handoff demo ABC-5' "Record the build step's hand-off"
  tx_out "$b5" 1 11:05:00 'step: build'
  events_ok ABC-5 --json
  ej_is '[.steps[] | [.step, .open, .recorded, .events]]' \
    '[["build",false,true,[{"at":"2026-11-29T11:05:00Z","clock":"11:05","kind":"command","text":"Record the build step'"'"'s hand-off"}]],["review",true,true,[]]]'
}

# --- the docs ---------------------------------------------------------------

# `ocnus help` lists the command, the task docs, in their file
# guide/tasks/task-events.md, say what each kind's line holds, what the list
# never holds and when a step is not recorded, the bullet for the command in Hand-offs, in its file
# herdr/guide/hand-offs/task-events.md, names every key of the JSON, read
# from the JSON itself, and the glossary says what an event is. The case's copy of the repo has no docs, so they
# are read where the tests are.
task_events_is_in_the_docs() {
  local help tasks bullet glossary key kind
  help=$("$E" help) || fail "help exited non-zero"
  case $help in *'ocnus task events <space> <card> [--step <step>] [--json]'*) ;; *) fail "ocnus help does not list task events" ;; esac
  tasks=$(cat "$ROOT/guide/tasks/task-events.md" 2>/dev/null) || fail "there is no guide/tasks/task-events.md"
  for key in 'ocnus task events my-space ABC-122' '`not recorded`' 'never gives' '`--step`'; do
    case $tasks in *"$key"*) ;; *) fail "guide/tasks/task-events.md does not say: $key" ;; esac
  done
  glossary=$(awk '/^## / { on = ($0 == "## Event") } on' "$ROOT/GLOSSARY.md")
  [ -n "$glossary" ] || fail "the glossary has no Event"
  for kind in edit 'test run' command commit question answer; do
    case $tasks in *"**$kind**"*) ;; *) fail "guide/tasks/task-events.md does not say what the kind $kind holds" ;; esac
    case $glossary in *"**$kind**"*) ;; *) fail "the glossary's Event does not name the kind $kind" ;; esac
  done
  ev_demo
  one_of_each
  events_ok ABC-122 --json
  bullet=$(awk '/^- \*\*/ { on = ($0 ~ /^- \*\*`task events`/) } on' "$ROOT/herdr/guide/hand-offs/task-events.md")
  [ -n "$bullet" ] || { fail "herdr/guide/hand-offs/task-events.md has no bullet for task events"; return; }
  case $bullet in *'ocnus task events <space> <card> [--step <step>] [--json]'*) ;; *) fail "the bullet does not give the command" ;; esac
  for key in $(ej '[paths | .[-1] | strings] | unique | .[]' | tr -d '"'); do
    case $bullet in *"\`$key\`"*) ;; *) fail "the task events bullet in herdr/guide/hand-offs/task-events.md does not name the key \`$key\`" ;; esac
  done
  for key in files count passed failed running hash subject; do
    case $(ej "[paths | .[-1] | strings] | index(\"$key\") != null") in true) ;; *) fail "the JSON has no key $key: $out" ;; esac
  done
}

CASES="task_events_lists_what_the_agents_did task_events_refuses_what_it_cannot_make_sense_of
  task_events_puts_each_event_under_its_step task_events_lists_a_quick_cards_quick_step
  task_events_gives_the_watchs_question_no_step
  task_events_joins_edits_one_after_another
  task_events_gives_each_test_runs_totals task_events_gives_each_commits_hash_and_subject
  task_events_says_what_each_command_was_for task_events_lists_questions_and_answers
  task_events_never_gives_code task_events_lists_what_the_agent_has_done_so_far
  task_events_lists_a_merged_cards_events task_events_says_when_a_step_is_not_recorded
  task_events_is_in_the_docs"
