# Tests for the turn hooks (cli/lib/turns.sh): the Claude Code hooks every
# agent is given, which write where its turn is to the turn file of its
# card's phase through cli/turn-mark, and `task close` reading that file to
# tell that a turn has ended while hc still says the agent is working.
# Sourced by test/run.sh.

# What the task areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/task.sh"

# The turn hooks among the hooks on stdin, as hooks_in prints them, sorted:
# those whose command runs the case's copy of cli/turn-mark.
turn_hooks_in() { hooks_in | grep -F "'$REPO/cli/turn-mark'" | sort; }

# The turn hooks of the card $1 of demo in the phase $2, as turn_hooks_in
# prints them: start as a session starts, is resumed or is cleared, go as it
# is compacted, a prompt is taken and a tool is called, and stop as a turn
# ends, on an error or not.
want_turn_hooks() {
  local start go stop
  start=$(turn_line start demo "$1" "$2") go=$(turn_line go demo "$1" "$2") stop=$(turn_line stop demo "$1" "$2")
  printf '%s\n' "PreToolUse * command $go" "SessionStart startup|resume|clear command $start" \
    "SessionStart compact command $go" "Stop - command $stop" \
    "StopFailure - command $stop" "UserPromptSubmit - command $go" | sort
}

# Fail unless the turn file $1 is one line, the mark $2, a time in whole
# seconds from $3 to $4, and the terminal $5, or no terminal when $5 is
# empty. $6 says which write it was.
#   turn_is <file> <start | go | stop> <from> <to> <terminal, or ''> <which>
turn_is() {
  local mark at term want
  [ "$(grep -c '' "$1" 2>/dev/null)" = 1 ] || { fail "the turn file is not one line ($6): $(cat "$1" 2>&1)"; return; }
  read -r mark at term < "$1"
  want="$mark $at${5:+ $5}"
  [ "$(cat "$1")" = "$want" ] && [ "$mark" = "$2" ] && [ "$term" = "$5" ] && [[ $at =~ ^[0-9]+$ ]] ||
    { fail "the turn file is not $2, a time in seconds and ${5:-no terminal} ($6): $(cat "$1")"; return; }
  [ "$at" -ge "$3" ] && [ "$at" -le "$4" ] || fail "the turn file's time is not now ($6): $at not in $3..$4"
}

# Make hc say that the terminal $1's status last changed $2 seconds ago.
#   status_since <terminal> <seconds ago>
status_since() {
  jq -c --argjson ms "$((($(date +%s) - $2) * 1000))" '.status_ms = $ms' "$TMP/hc-get-$1.json" > "$TMP/hc-get-$1.new" &&
    mv "$TMP/hc-get-$1.new" "$TMP/hc-get-$1.json"
}

# Every agent `task new` and `task build` start gets the turn hooks, whether
# the host is recorded or not, for its card's turn file in its phase,
# write-up or build, whose folder is made as it starts. Each hook's command,
# run by a shell as Claude Code runs it, in the agent's terminal, with the
# tool call on stdin, writes that file, with that terminal: start as the
# session starts, go before a tool runs, and stop once the turn has ended.
case_task_new_and_task_build_give_the_turn_hooks() {
  card_demo
  local cmd f before after
  "$E" task new demo ABC-122 >/dev/null 2>"$TMP/err" || fail "task new exited non-zero: $(cat "$TMP/err")"
  [ "$(tab_argv | jq -r '.[]' | turn_hooks_in)" = "$(want_turn_hooks ABC-122 write-up)" ] ||
    fail "task new's agent did not start with the turn hooks: $(diff <(want_turn_hooks ABC-122 write-up) <(tab_argv | jq -r '.[]' | turn_hooks_in))"
  [ -d "$HOME/.config/ocnus/turns/demo" ] || fail "did not make the space's folder of turn files"
  f=$(turn_file demo ABC-122 write-up)
  [ ! -e "$f" ] || fail "wrote the turn file before the agent ran: $(cat "$f")"
  cmd=$(tab_argv | jq -r '.[]' | sed -n 's/^--settings=//p' |
    jq -r '.hooks.SessionStart[] | select(.matcher == "startup|resume|clear") | .hooks[0].command')
  before=$(/bin/date +%s)
  HC_TERMINAL_ID=t1 sh -c "$cmd" < /dev/null || fail "the SessionStart turn hook exited non-zero"
  turn_is "$f" start "$before" "$(/bin/date +%s)" t1 "the session started"
  cmd=$(tab_argv | jq -r '.[]' | sed -n 's/^--settings=//p' | jq -r '.hooks.PreToolUse[-1].hooks[0].command')
  printf '%s' '{"hook_event_name":"PreToolUse","tool_name":"Bash","tool_input":{"command":"echo hunter2"}}' |
    HC_TERMINAL_ID=t1 sh -c "$cmd" || fail "the PreToolUse turn hook exited non-zero"
  after=$(/bin/date +%s)
  turn_is "$f" go "$before" "$after" t1 "a tool called"
  ! grep -q hunter2 "$f" || fail "wrote what the tool was called with: $(cat "$f")"
  cmd=$(tab_argv | jq -r '.[]' | sed -n 's/^--settings=//p' | jq -r '.hooks.Stop[0].hooks[0].command')
  HC_TERMINAL_ID=t1 sh -c "$cmd" < /dev/null || fail "the Stop turn hook exited non-zero"
  turn_is "$f" stop "$before" "$(/bin/date +%s)" t1 "the turn ended"
  # The build agent, for the build phase's file.
  agent_stub claude
  mkdir -p "$P/demo/tasks/abc-1-x/api"
  (cd "$P/demo/tasks/abc-1-x/api" && "$E" task build demo ABC-1) >/dev/null 2>"$TMP/err" ||
    fail "task build exited non-zero: $(cat "$TMP/err")"
  [ "$(agent_args | turn_hooks_in)" = "$(want_turn_hooks ABC-1 build)" ] ||
    fail "task build's agent did not start with the turn hooks: $(diff <(want_turn_hooks ABC-1 build) <(agent_args | turn_hooks_in))"
}

# turn-mark writes the whole turn file, the mark, the time in whole seconds
# and the terminal its agent runs in, HC_TERMINAL_ID, replacing what was
# there, and leaves nothing else in its folder, for each of its marks:
# start, go and stop. With no HC_TERMINAL_ID, or one that is not a
# terminal's address, it names no terminal. It never reads
# its stdin, where Claude Code gives a hook what the tool was called with,
# prints nothing, since what some hooks print goes into the agent's context,
# and exits 0 whatever happens, since a hook that exits 2 stops the tool. A
# mark it does not know is not written, and once the folder has gone it
# writes nothing, and makes no folder.
case_turn_mark_writes_the_whole_turn_file() {
  local dir=$HOME/.config/ocnus/turns/demo f out code=0 before after id
  f=$dir/ABC-1.build
  mkdir -p "$dir"
  before=$(/bin/date +%s)
  out=$(printf '%s\n' '{"session_id":"s1","hook_event_name":"PreToolUse","tool_name":"Bash","tool_input":{"command":"echo hunter2"}}' |
    HC_TERMINAL_ID=t7 "$REPO/cli/turn-mark" go "$f" 2>&1) || code=$?
  after=$(/bin/date +%s)
  [ "$code" = 0 ] || fail "exited $code"
  [ -z "$out" ] || fail "printed something: $out"
  turn_is "$f" go "$before" "$after" t7 go
  ! grep -q hunter2 "$f" || fail "wrote what the tool was called with: $(cat "$f")"
  out=$(HC_TERMINAL_ID=t7 "$REPO/cli/turn-mark" stop "$f" </dev/null 2>&1) || fail "exited non-zero for stop: $out"
  [ -z "$out" ] || fail "printed something for stop: $out"
  turn_is "$f" stop "$before" "$(/bin/date +%s)" t7 "stop after go"
  out=$(HC_TERMINAL_ID=t7 "$REPO/cli/turn-mark" start "$f" </dev/null 2>&1) || fail "exited non-zero for start: $out"
  [ -z "$out" ] || fail "printed something for start: $out"
  turn_is "$f" start "$before" "$(/bin/date +%s)" t7 "start after stop"
  out=$(env -u HC_TERMINAL_ID "$REPO/cli/turn-mark" stop "$f" </dev/null 2>&1) || fail "exited non-zero with no terminal: $out"
  turn_is "$f" stop "$before" "$(/bin/date +%s)" '' "no HC_TERMINAL_ID"
  for id in 't1 x' 't1;rm' '$(id)' "t1'" ''; do
    out=$(HC_TERMINAL_ID=$id "$REPO/cli/turn-mark" go "$f" </dev/null 2>&1) || fail "exited non-zero with HC_TERMINAL_ID '$id': $out"
    turn_is "$f" go "$before" "$(/bin/date +%s)" '' "HC_TERMINAL_ID '$id'"
  done
  for out in "begin $f" "pre $f" "lunch $f" "go" ""; do
    # shellcheck disable=SC2086
    out=$(HC_TERMINAL_ID=t7 "$REPO/cli/turn-mark" $out </dev/null 2>&1) || fail "exited non-zero with: $out"
    [ -z "$out" ] || fail "printed something: $out"
  done
  [ "$(cut -d' ' -f1 "$f")" = go ] && [ "$(cut -d' ' -f3 "$f")" = '' ] || fail "wrote a mark it does not know: $(cat "$f")"
  [ "$(ls -A "$dir")" = ABC-1.build ] || fail "left something else in the folder: $(ls -A "$dir")"
  rm -rf "$HOME/.config/ocnus/turns"
  out=$(HC_TERMINAL_ID=t7 "$REPO/cli/turn-mark" go "$f" </dev/null 2>&1) || fail "exited non-zero once the folder had gone: $out"
  [ -z "$out" ] || fail "printed something once the folder had gone: $out"
  [ ! -e "$HOME/.config/ocnus/turns" ] || fail "wrote once the folder had gone: $(find "$HOME/.config/ocnus/turns")"
}

# The card list's Close, `task close --detach`, on ABC-122's write-up tab,
# t1, whose agent hc says is working, once the card has a hand-off recorded,
# 5 minutes ago: it reads the turn file of the card's write-up phase. Only a
# stop written from t1, at or after that hand-off and no earlier than hc
# says t1's status last changed, is a turn that has ended, which it puts away
# at once, with /exit, and closes the tab. A file that is not there, says
# go, has a stop older than the hand-off, written from another terminal or
# from none, older than t1's last change of status, as when a session
# started there since without the hooks, is another phase's or another
# space's, or is not a mark and a time, is a turn that goes on, which it
# leaves to a close in herdr-core, as before this change, sending nothing.
case_task_close_reads_the_turn_file() {
  "$E" space new demo >/dev/null
  stub_core; stub_sleep
  core_terminals ABC-122:t1
  herdr_tabs ABC-122:t1
  close_term t1 working
  printf 'step: define\nstatus: done\nnext: plan\nsummary: Wrote it.\n' | "$E" task handoff demo ABC-122 >/dev/null 2>&1 ||
    fail "could not record ABC-122's hand-off"
  store_q "update handoffs set at = strftime('%Y-%m-%dT%H:%M:%SZ', 'now', '-300 seconds') where card = 'ABC-122';" >/dev/null
  local what out f
  f=$(turn_file demo ABC-122 write-up)
  for what in 'no file' 'go now' 'stop before the hand-off' "another terminal's stop" 'stop from no terminal' \
      "stop before t1's status changed" "the build phase's stop" "another space's stop" 'stop with no time' 'stop with no number'; do
    rm -rf "$HOME/.config/ocnus/turns"
    close_term t1 working
    case $what in
      'go now') turn_at ABC-122 write-up go t1 ;;
      'stop before the hand-off') turn_at ABC-122 write-up stop t1 400 ;;
      "another terminal's stop") turn_at ABC-122 write-up stop t2 ;;
      'stop from no terminal') turn_at ABC-122 write-up stop t1 && printf 'stop %s\n' "$(/bin/date +%s)" > "$f" ;;
      "stop before t1's status changed") turn_at ABC-122 write-up stop t1 120 && status_since t1 60 ;;
      "the build phase's stop") turn_at ABC-122 build stop t1 ;;
      "another space's stop")
        mkdir -p "$HOME/.config/ocnus/turns/other"
        printf 'stop %s t1\n' "$(/bin/date +%s)" > "$(turn_file other ABC-122 write-up)"
        ;;
      'stop with no time') turn_at ABC-122 write-up stop t1 && printf 'stop\n' > "$f" ;;
      'stop with no number') turn_at ABC-122 write-up stop t1 && printf 'stop 1x t1\n' > "$f" ;;
    esac
    : > "$TMP/hc-calls.log"; rm -f "$TMP/hc-runs.jsonl"
    out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-122 --detach 2>&1) || fail "Close exited non-zero ($what): $out"
    [ -n "$(close_run ABC-122)" ] || fail "did not leave the turn to a close in herdr-core ($what): $out"
    ! grep -Eq '^(send|kill) ' "$TMP/hc-calls.log" || fail "sent or ended something ($what): $(hc_calls)"
  done
  # A stop from t1 after the hand-off, and after t1's status last changed,
  # as when the turn that asked began.
  rm -rf "$HOME/.config/ocnus/turns"
  close_term t1 working
  status_since t1 200
  turn_at ABC-122 write-up stop t1 120
  close_term t1 shell after-send
  : > "$TMP/hc-calls.log"; rm -f "$TMP/hc-runs.jsonl"
  out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-122 --detach 2>&1) || fail "Close exited non-zero once the turn had ended: $out"
  [ -z "$(close_run ABC-122)" ] || fail "left a turn that had ended to a close in herdr-core: $(cat "$TMP/hc-runs.jsonl")"
  grep -qx 'send t1 /exit' "$TMP/hc-calls.log" || fail "did not send /exit once the turn had ended: $(hc_calls)"
  ! grep -qx 'wait t1' "$TMP/hc-calls.log" || fail "waited on a turn that had ended: $(hc_calls)"
  case $out in *"Put away ABC-122's write-up session") ;; *) fail "did not put the session away: $out" ;; esac
}
