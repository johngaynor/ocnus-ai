# Tests for the subagent hooks (cli/lib/subagents.sh): the Claude Code hooks
# every agent is given, which record through cli/agent-mark each subagent it
# runs and where its own turn is, in the folder of its card's phase, for
# `task log` to tell that it has ended its turn to wait on them. What `task
# log` and the card list make of the folder is in test/handoff-view.sh and
# test/handoff-cards.sh. Sourced by test/run.sh.

# What the task areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/task.sh"

# The subagent hooks among the hooks on stdin, as hooks_in prints them,
# sorted: those whose command runs the case's copy of cli/agent-mark.
sub_hooks_in() { hooks_in | grep -F "'$REPO/cli/agent-mark'" | sort; }

# The subagent hooks of the card $1 of demo in the phase $2, as sub_hooks_in
# prints them: clear and go as a session starts or is continued, go as a
# prompt is taken, stop as a turn ends, on an error or not, and start and end
# as a subagent starts and ends.
want_sub_hooks() {
  local go stop
  go=$(sub_line go demo "$1" "$2") stop=$(sub_line stop demo "$1" "$2")
  printf '%s\n' "SessionStart startup|resume command $(sub_line clear demo "$1" "$2")" \
    "SessionStart startup|resume command $go" "Stop - command $stop" "StopFailure - command $stop" \
    "SubagentStart - command $(sub_line start demo "$1" "$2")" "SubagentStop - command $(sub_line end demo "$1" "$2")" \
    "UserPromptSubmit - command $go" | sort
}

# The command of the hook of the event $1 the agent was given, in the
# --settings= among the arguments on stdin, one a line: the $2nd hook, 1 when
# it is not given, of the last group of that event.
#   hook_command <event> [<nth>]
hook_command() {
  sed -n 's/^--settings=//p' | jq -r --arg e "$1" --argjson n "${2:-1}" '.hooks[$e][-1].hooks[$n - 1].command'
}

# Fail unless the file $1 is one line: $2, a time in whole seconds from $3 to
# $4, and the terminal $5, or no terminal when $5 is empty. $6 says which
# write it was.
#   line_is <file> <first word> <from> <to> <terminal, or ''> <which>
line_is() {
  local first at term
  [ "$(grep -c '' "$1" 2>/dev/null)" = 1 ] || { fail "$1 is not one line ($6): $(cat "$1" 2>&1)"; return; }
  read -r first at term < "$1"
  [ "$(cat "$1")" = "$first $at${5:+ $5}" ] && [ "$first" = "$2" ] && [ "$term" = "$5" ] && [[ $at =~ ^[0-9]+$ ]] ||
    { fail "$1 is not $2, a time in seconds and ${5:-no terminal} ($6): $(cat "$1")"; return; }
  [ "$at" -ge "$3" ] && [ "$at" -le "$4" ] || fail "$1's time is not now ($6): $at not in $3..$4"
}

# What SubagentStart or SubagentStop gives a hook on its stdin, for the
# subagent whose id is $2 and whose type is $3, with a prompt beside them,
# which must never reach a file.
#   sub_input <SubagentStart | SubagentStop> <id> <type>
sub_input() {
  jq -cn --arg e "$1" --arg id "$2" --arg type "$3" \
    '{session_id: "s1", hook_event_name: $e, agent_id: $id, agent_type: $type, prompt: "hunter2",
      last_assistant_message: "hunter2", transcript_path: "/tmp/hunter2.jsonl"}'
}

# Every agent `task new` and `task build` start gets the subagent hooks,
# whether the host is recorded or not, for its card's folder in its phase,
# write-up or build, which is made as it starts. Each hook's command, run by
# a shell as Claude Code runs it, in the agent's terminal, with what Claude
# Code gives it on stdin, writes that folder, with that terminal: a record
# of the subagent as it starts, which goes as it ends, and the agent's own
# turn. Before this change an agent had no such hooks.
case_task_new_and_task_build_give_the_subagent_hooks() {
  card_demo
  local cmd d before after
  "$E" task new demo ABC-122 >/dev/null 2>"$TMP/err" || fail "task new exited non-zero: $(cat "$TMP/err")"
  [ "$(tab_argv | jq -r '.[]' | sub_hooks_in)" = "$(want_sub_hooks ABC-122 write-up)" ] ||
    fail "task new's agent did not start with the subagent hooks: $(diff <(want_sub_hooks ABC-122 write-up) <(tab_argv | jq -r '.[]' | sub_hooks_in))"
  d=$(sub_dir demo ABC-122 write-up)
  [ -d "$d" ] || fail "did not make the card's folder for its phase"
  [ -z "$(ls -A "$d" 2>/dev/null)" ] || fail "wrote in the folder before the agent ran: $(ls -A "$d")"
  before=$(/bin/date +%s)
  cmd=$(tab_argv | jq -r '.[]' | hook_command SubagentStart)
  HC_TERMINAL_ID=t1 sh -c "$cmd" <<< "$(sub_input SubagentStart a1b2c3 ocnus-defects)" ||
    fail "the SubagentStart hook exited non-zero"
  line_is "$d/agent.a1b2c3" ocnus-defects "$before" "$(/bin/date +%s)" t1 'a subagent started'
  cmd=$(tab_argv | jq -r '.[]' | hook_command Stop)
  HC_TERMINAL_ID=t1 sh -c "$cmd" < /dev/null || fail "the Stop hook exited non-zero"
  after=$(/bin/date +%s)
  line_is "$d/turn" stop "$before" "$after" t1 'the turn ended'
  cmd=$(tab_argv | jq -r '.[]' | hook_command SubagentStop)
  HC_TERMINAL_ID=t1 sh -c "$cmd" <<< "$(sub_input SubagentStop a1b2c3 ocnus-defects)" ||
    fail "the SubagentStop hook exited non-zero"
  [ ! -e "$d/agent.a1b2c3" ] || fail "the SubagentStop hook left the subagent's record: $(cat "$d/agent.a1b2c3")"
  ! grep -rq hunter2 "$d" || fail "wrote what Claude Code gave the hook: $(grep -r hunter2 "$d")"
  # The build agent, for the build phase's folder.
  agent_stub claude
  mkdir -p "$P/demo/tasks/abc-1-x/api"
  (cd "$P/demo/tasks/abc-1-x/api" && "$E" task build demo ABC-1) >/dev/null 2>"$TMP/err" ||
    fail "task build exited non-zero: $(cat "$TMP/err")"
  [ "$(agent_args | sub_hooks_in)" = "$(want_sub_hooks ABC-1 build)" ] ||
    fail "task build's agent did not start with the subagent hooks: $(diff <(want_sub_hooks ABC-1 build) <(agent_args | sub_hooks_in))"
  [ -d "$(sub_dir demo ABC-1 build)" ] || fail "did not make the build phase's folder"
}

# agent-mark writes the folder's turn file whole for go and stop, the mark,
# the time in whole seconds and the terminal its agent runs in,
# HC_TERMINAL_ID, replacing what was there; writes agent.<id> for start,
# the subagent's type, the time and the terminal; removes it for end; and
# removes every agent.<id> for clear, leaving the turn file. It leaves
# nothing else in the folder. With no HC_TERMINAL_ID, or one that is not a
# terminal's address, it names no terminal. It prints nothing, since what
# some hooks print goes into the agent's context, and exits 0 whatever
# happens. A mark it does not know is not written, and once the folder has
# gone it writes nothing, and makes no folder.
case_agent_mark_writes_and_removes_its_files() {
  local d=$HOME/.config/ocnus/subagents/demo/ABC-1.build out code=0 before id m
  mkdir -p "$d"
  before=$(/bin/date +%s)
  out=$(HC_TERMINAL_ID=t7 "$REPO/cli/agent-mark" go "$d" </dev/null 2>&1) || code=$?
  [ "$code" = 0 ] || fail "exited $code for go"
  [ -z "$out" ] || fail "printed something for go: $out"
  line_is "$d/turn" go "$before" "$(/bin/date +%s)" t7 go
  out=$(HC_TERMINAL_ID=t7 "$REPO/cli/agent-mark" stop "$d" </dev/null 2>&1) || fail "exited non-zero for stop: $out"
  [ -z "$out" ] || fail "printed something for stop: $out"
  line_is "$d/turn" stop "$before" "$(/bin/date +%s)" t7 'stop after go'
  for id in a1 a2 b_3-x; do
    out=$(HC_TERMINAL_ID=t7 "$REPO/cli/agent-mark" start "$d" <<< "$(sub_input SubagentStart "$id" ocnus-defects)" 2>&1) ||
      fail "exited non-zero for start: $out"
    [ -z "$out" ] || fail "printed something for start: $out"
    line_is "$d/agent.$id" ocnus-defects "$before" "$(/bin/date +%s)" t7 "start $id"
  done
  out=$(HC_TERMINAL_ID=t7 "$REPO/cli/agent-mark" end "$d" <<< "$(sub_input SubagentStop a2 ocnus-defects)" 2>&1) ||
    fail "exited non-zero for end: $out"
  [ -z "$out" ] || fail "printed something for end: $out"
  [ "$(ls -A "$d" | sort | tr '\n' ' ')" = 'agent.a1 agent.b_3-x turn ' ] ||
    fail "end did not remove the subagent's record alone: $(ls -A "$d")"
  out=$(HC_TERMINAL_ID=t7 "$REPO/cli/agent-mark" end "$d" <<< "$(sub_input SubagentStop a9 ocnus-defects)" 2>&1) ||
    fail "exited non-zero to end a subagent with no record: $out"
  out=$(env -u HC_TERMINAL_ID "$REPO/cli/agent-mark" stop "$d" </dev/null 2>&1) || fail "exited non-zero with no terminal: $out"
  line_is "$d/turn" stop "$before" "$(/bin/date +%s)" '' 'no HC_TERMINAL_ID'
  for id in 't1 x' 't1;rm' '$(id)' "t1'" ''; do
    out=$(HC_TERMINAL_ID=$id "$REPO/cli/agent-mark" go "$d" </dev/null 2>&1) || fail "exited non-zero with HC_TERMINAL_ID '$id': $out"
    line_is "$d/turn" go "$before" "$(/bin/date +%s)" '' "HC_TERMINAL_ID '$id'"
  done
  out=$(HC_TERMINAL_ID=t7 "$REPO/cli/agent-mark" clear "$d" </dev/null 2>&1) || fail "exited non-zero for clear: $out"
  [ -z "$out" ] || fail "printed something for clear: $out"
  [ "$(ls -A "$d")" = turn ] || fail "clear did not remove the records alone: $(ls -A "$d")"
  for m in "pre $d" "lunch $d" "go" "go $d/nowhere" ""; do
    # shellcheck disable=SC2086
    out=$(HC_TERMINAL_ID=t7 "$REPO/cli/agent-mark" $m </dev/null 2>&1) || fail "exited non-zero with: $m"
    [ -z "$out" ] || fail "printed something with '$m': $out"
  done
  [ "$(cut -d' ' -f1 "$d/turn")" = go ] && [ "$(cut -d' ' -f3 "$d/turn")" = '' ] ||
    fail "wrote a mark it does not know: $(cat "$d/turn")"
  [ "$(ls -A "$d")" = turn ] || fail "left something else in the folder: $(ls -A "$d")"
  rm -rf "$HOME/.config/ocnus/subagents"
  for m in go stop start clear; do
    out=$(HC_TERMINAL_ID=t7 "$REPO/cli/agent-mark" "$m" "$d" <<< "$(sub_input SubagentStart a1 ocnus-defects)" 2>&1) ||
      fail "exited non-zero for $m once the folder had gone: $out"
    [ -z "$out" ] || fail "printed something for $m once the folder had gone: $out"
  done
  [ ! -e "$HOME/.config/ocnus/subagents" ] || fail "wrote once the folder had gone: $(find "$HOME/.config/ocnus/subagents")"
}

# agent-mark keeps only two values of what SubagentStart and SubagentStop
# give it on stdin: the subagent's id, which names its record, and its type,
# which the record holds. A prompt, a reply or a path beside them never
# reaches a file. An id that is not letters, digits, _ and - alone, or that
# is not there, writes nothing and removes nothing, so no record is written
# outside the folder. A type that holds anything else is written as
# subagent. Input that is not JSON writes nothing. For go, stop and clear it
# never reads its stdin.
case_agent_mark_keeps_only_the_id_and_the_type() {
  local d=$HOME/.config/ocnus/subagents/demo/ABC-1.build out id type got
  mkdir -p "$d"
  : > "$d/agent.keep"
  for id in '../x' 'a b' 'a/b' '.x' '' 'a;b' "$(printf 'a\nb')"; do
    out=$(HC_TERMINAL_ID=t7 "$REPO/cli/agent-mark" start "$d" <<< "$(sub_input SubagentStart "$id" ocnus-defects)" 2>&1) ||
      fail "exited non-zero for the id '$id': $out"
    out=$(HC_TERMINAL_ID=t7 "$REPO/cli/agent-mark" end "$d" <<< "$(sub_input SubagentStop "$id" ocnus-defects)" 2>&1) ||
      fail "exited non-zero to end the id '$id': $out"
  done
  for out in '{"agent_type":"Explore"}' '{"agent_id":["a1"]}' '{"agent_id":{"id":"a1"}}' '["a1"]' \
      'not json' 'agent_id: a1' ''; do
    HC_TERMINAL_ID=t7 "$REPO/cli/agent-mark" start "$d" <<< "$out" >/dev/null 2>&1 ||
      fail "exited non-zero for the input '$out'"
  done
  [ "$(ls -A "$d")" = agent.keep ] || fail "wrote or removed a record for an id it should refuse: $(ls -A "$d")"
  [ "$(ls -A "$HOME/.config/ocnus/subagents/demo")" = ABC-1.build ] ||
    fail "wrote outside the folder: $(find "$HOME/.config/ocnus/subagents")"
  for type in 'ocnus-defects' 'superpowers:code-reviewer' 'Explore' 'a.b_c' 'two words' 'a;rm' '$(id)' '' "$(printf 'a\nb')"; do
    HC_TERMINAL_ID=t7 "$REPO/cli/agent-mark" start "$d" <<< "$(sub_input SubagentStart t1 "$type")" >/dev/null 2>&1 ||
      fail "exited non-zero for the type '$type'"
    got=$(cut -d' ' -f1 "$d/agent.t1" 2>/dev/null)
    case $type in
      ocnus-defects | superpowers:code-reviewer | Explore | a.b_c) [ "$got" = "$type" ] || fail "wrote the type '$type' as '$got'" ;;
      *) [ "$got" = subagent ] || fail "wrote the type '$type' as '$got', not subagent" ;;
    esac
    [ "$(grep -c '' "$d/agent.t1")" = 1 ] || fail "the record for the type '$type' is not one line: $(cat "$d/agent.t1")"
  done
  for out in go stop clear; do
    HC_TERMINAL_ID=t7 "$REPO/cli/agent-mark" "$out" "$d" <<< hunter2 >/dev/null 2>&1 || fail "exited non-zero for $out"
  done
  ! grep -rq hunter2 "$d" || fail "wrote what Claude Code gave the hook: $(grep -r hunter2 "$d")"
  HC_TERMINAL_ID=t7 "$REPO/cli/agent-mark" start "$d" <<< "$(sub_input SubagentStart a1 ocnus-defects)" >/dev/null 2>&1
  ! grep -rq hunter2 "$d" || fail "wrote the prompt beside the id and the type: $(grep -r hunter2 "$d")"
}

# As a session starts or is continued, its SessionStart hooks drop the
# records of the subagents an earlier session started, since none of them
# runs on in it, and mark its turn as going on. A SessionStart after /clear
# or a compaction runs neither: the same session goes on, and so do its
# subagents. So a card whose session was continued shows no subagent its
# earlier session left behind.
case_a_started_or_continued_session_drops_the_old_records() {
  card_demo
  local d cmd n
  "$E" task new demo ABC-122 >/dev/null 2>"$TMP/err" || fail "task new exited non-zero: $(cat "$TMP/err")"
  d=$(sub_dir demo ABC-122 write-up)
  [ "$(tab_argv | jq -r '.[]' | sed -n 's/^--settings=//p' | jq -r '.hooks.SessionStart[-1].matcher')" = 'startup|resume' ] ||
    fail "the subagent hooks run at a SessionStart other than a start or a resume"
  printf 'ocnus-defects 100 t1\n' > "$d/agent.old"
  printf 'stop 100 t1\n' > "$d/turn"
  for n in 1 2; do
    cmd=$(tab_argv | jq -r '.[]' | hook_command SessionStart "$n")
    HC_TERMINAL_ID=t1 sh -c "$cmd" <<< '{"hook_event_name":"SessionStart","source":"resume"}' ||
      fail "SessionStart hook $n exited non-zero"
  done
  # The first drops the records, and the second marks the turn as going on.
  [ "$(ls -A "$d")" = turn ] || fail "the old records are left: $(ls -A "$d")"
  [ "$(cut -d' ' -f1,3 "$d/turn")" = 'go t1' ] || fail "the turn is not going on: $(cat "$d/turn")"
}
