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
# is compacted and a prompt is taken, pre as a tool is called, post as one
# ends or fails, batch as a batch of them resolves, stop as a turn ends, and
# fail as one ends on an error.
want_turn_hooks() {
  local start go stop post
  start=$(turn_line start demo "$1" "$2") go=$(turn_line go demo "$1" "$2") stop=$(turn_line stop demo "$1" "$2")
  post=$(turn_line post demo "$1" "$2")
  printf '%s\n' "PreToolUse * command $(turn_line pre demo "$1" "$2")" \
    "PostToolUse * command $post" "PostToolUseFailure * command $post" \
    "PostToolBatch - command $(turn_line batch demo "$1" "$2")" \
    "SessionStart startup|resume|clear command $start" \
    "SessionStart compact command $go" "Stop - command $stop" \
    "StopFailure - command $(turn_line fail demo "$1" "$2")" "UserPromptSubmit - command $go" | sort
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

# Fail unless the .tools file beside the turn file $1 holds a line for each
# mark after $5, in order, pre, post or batch, each with a time in whole
# seconds from $2 to $3 and the terminal $4, and nothing that was in the
# hook's stdin. $5 says which write it was.
#   tools_are <turn file> <from> <to> <terminal> <which> [<pre | post | batch>]...
tools_are() {
  local f=$1.tools from=$2 to=$3 t=$4 which=$5 mark at term rest n=0 want
  shift 5
  [ -f "$f" ] || { fail "no .tools file ($which)"; return; }
  ! grep -q hunter2 "$f" || fail "wrote what the hook was given in the .tools file ($which): $(cat "$f")"
  [ "$(grep -c '' "$f")" = "$#" ] || { fail "the .tools file is not $# lines ($which): $(cat "$f")"; return; }
  while read -r mark at term rest; do
    n=$((n + 1))
    want=${!n}
    [ "$mark" = "$want" ] && [ "$term" = "$t" ] && [ -z "$rest" ] && [[ $at =~ ^[0-9]+$ ]] &&
      [ "$at" -ge "$from" ] && [ "$at" -le "$to" ] ||
      fail "line $n of the .tools file is not $want, a time from $from to $to and $t ($which): $(cat "$f")"
  done < "$f"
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
# The hooks of a tool's start and end add to the .tools file beside it, pre
# and post, each with that terminal, the end's hooks, PostToolUse and
# PostToolUseFailure, leaving the turn file as it was. The hook of a batch
# that has resolved, PostToolBatch, writes go and adds batch, and stop
# empties it.
case_task_new_and_task_build_give_the_turn_hooks() {
  card_demo
  local cmd f before after ev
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
  tools_are "$f" "$before" "$after" t1 'a tool called' pre
  for ev in PostToolUse PostToolUseFailure; do
    cmd=$(tab_argv | jq -r '.[]' | sed -n 's/^--settings=//p' | jq -r ".hooks.$ev[-1].hooks[0].command")
    printf '%s' "{\"hook_event_name\":\"$ev\",\"tool_name\":\"Bash\",\"tool_response\":\"hunter2\"}" |
      HC_TERMINAL_ID=t1 sh -c "$cmd" || fail "the $ev turn hook exited non-zero"
    turn_is "$f" go "$before" "$after" t1 "$ev left the turn file"
  done
  tools_are "$f" "$before" "$(/bin/date +%s)" t1 'a tool ended, then failed' pre post post
  cmd=$(tab_argv | jq -r '.[]' | sed -n 's/^--settings=//p' | jq -r '.hooks.PostToolBatch[-1].hooks[0].command')
  after=$(/bin/date +%s)
  printf '%s' '{"hook_event_name":"PostToolBatch","tool_calls":[{"tool_name":"Bash","tool_input":{"command":"echo hunter2"},"tool_response":"hunter2"}]}' |
    HC_TERMINAL_ID=t1 sh -c "$cmd" || fail "the PostToolBatch turn hook exited non-zero"
  turn_is "$f" go "$after" "$(/bin/date +%s)" t1 "a batch resolved"
  ! grep -q hunter2 "$f" || fail "wrote what the batch's tools were called with: $(cat "$f")"
  tools_are "$f" "$before" "$(/bin/date +%s)" t1 'a batch resolved' pre post post batch
  cmd=$(tab_argv | jq -r '.[]' | sed -n 's/^--settings=//p' | jq -r '.hooks.Stop[0].hooks[0].command')
  HC_TERMINAL_ID=t1 sh -c "$cmd" < /dev/null || fail "the Stop turn hook exited non-zero"
  turn_is "$f" stop "$before" "$(/bin/date +%s)" t1 "the turn ended"
  [ ! -s "$f.tools" ] || fail "the Stop turn hook did not empty the .tools file: $(cat "$f.tools")"
  cmd=$(tab_argv | jq -r '.[]' | sed -n 's/^--settings=//p' | jq -r '.hooks.StopFailure[0].hooks[0].command')
  printf '%s' '{"hook_event_name":"StopFailure","error":"rate_limit"}' |
    HC_TERMINAL_ID=t1 sh -c "$cmd" || fail "the StopFailure turn hook exited non-zero"
  turn_is "$f" stop "$before" "$(/bin/date +%s)" t1 "the turn ended on an error"
  case $(cat "$f.error" 2>&1) in "rate_limit "*" t1") ;; *) fail "the StopFailure turn hook wrote no .error: $(cat "$f.error" 2>&1)" ;; esac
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
# start, go, stop and fail, which writes stop, and the error's type alone
# in the .error file beside it, which stop removes with the .retries. pre,
# as a tool is called, writes go, and adds a line to the .tools file beside
# it, "pre <time> <terminal>"; post, as a tool ends or fails, adds
# "post <time> <terminal>" there and leaves the turn file as it was; batch,
# as a batch of tool calls resolves, writes go and adds "batch <time>
# <terminal>", but for a subagent's batch, whose JSON has an agent_id at its
# top, and one whose JSON with an agent_id in it cannot be read; start, go,
# stop and fail empty it. With
# no HC_TERMINAL_ID, or one that is not a terminal's address, it names no
# terminal. It never reads its stdin but for fail's type and batch's
# agent_id, where Claude Code gives a hook what the tool was called with,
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
  # pre and post, as a tool is called and as it ends, two of them at once,
  # one ending with a failure.
  local mark line
  rm -f "$f"
  for mark in pre pre post post; do
    [ "$mark" != post ] || printf 'go 5 t7\n' > "$f"
    out=$(printf '%s\n' '{"hook_event_name":"PostToolUse","tool_input":{"command":"echo hunter2"},"tool_response":"hunter2"}' |
      HC_TERMINAL_ID=t7 "$REPO/cli/turn-mark" "$mark" "$f" 2>&1) || fail "exited non-zero for $mark: $out"
    [ -z "$out" ] || fail "printed something for $mark: $out"
    if [ "$mark" = pre ]; then
      turn_is "$f" go "$before" "$(/bin/date +%s)" t7 "$mark"
    else
      [ "$(cat "$f")" = 'go 5 t7' ] || fail "post changed the turn file: $(cat "$f")"
    fi
  done
  tools_are "$f" "$before" "$(/bin/date +%s)" t7 'two tools called, then ended' pre pre post post
  # batch, as a batch of tool calls resolves: the main thread's, whose JSON
  # has no agent_id at its top, as for a session started with --agent, adds
  # a line, and a subagent's, or JSON with an agent_id that cannot be read,
  # none.
  local input adds
  for input in '{"hook_event_name":"PostToolBatch","tool_calls":[{"tool_name":"Bash","tool_input":{"command":"echo hunter2"},"tool_response":"hunter2"}]}|batch' \
      '{"agent_type":"ocnus-build","tool_calls":[]}|batch' '{"tool_calls":[{"tool_name":"Agent","tool_input":{"agent_id":"a1"}}]}|batch' '|batch' \
      '{"agent_id":"a1","agent_type":"ocnus-defects","tool_calls":[{"tool_response":"hunter2"}]}|' 'not json, "agent_id": "a1"|'; do
    adds=${input##*|} input=${input%|*}
    printf 'go 5 t7\n' > "$f"
    : > "$f.tools"
    out=$(printf '%s' "$input" | HC_TERMINAL_ID=t7 "$REPO/cli/turn-mark" batch "$f" 2>&1) || fail "exited non-zero for batch ($input): $out"
    [ -z "$out" ] || fail "printed something for batch ($input): $out"
    turn_is "$f" go "$before" "$(/bin/date +%s)" t7 "batch ($input)"
    # shellcheck disable=SC2086
    tools_are "$f" "$before" "$(/bin/date +%s)" t7 "batch ($input)" $adds
  done
  # start, go, stop and fail each empty it.
  for mark in start go stop fail; do
    printf 'pre 5 t7\n' > "$f.tools"
    out=$(HC_TERMINAL_ID=t7 "$REPO/cli/turn-mark" "$mark" "$f" </dev/null 2>&1) || fail "exited non-zero for $mark after pre: $out"
    [ ! -s "$f.tools" ] || fail "$mark did not empty the .tools file: $(cat "$f.tools")"
    read -r line _ < "$f"
    [ "$line" = "${mark/fail/stop}" ] || fail "$mark did not write the turn file: $(cat "$f")"
  done
  rm -f "$f.error"
  # fail, for a turn that ended on an API error: the turn file says stop,
  # and the .error beside it the error's type from the hook's JSON, alone,
  # with the same time and terminal; a type missing, not a string or not a
  # word of lower-case letters and underscores is unknown.
  local hook want stop err
  for hook in '{"session_id":"s1","hook_event_name":"StopFailure","error":"server_error","error_details":"hunter2","last_assistant_message":"hunter2"}|server_error' \
      '{"error":"rate_limit"}|rate_limit' '{"error":"Rate-Limit"}|unknown' '{"error":"rm -rf ~"}|unknown' \
      '{"error":{"type":"server_error"}}|unknown' '{"hook_event_name":"StopFailure"}|unknown' '["server_error"]|unknown' \
      'not json|unknown' '|unknown'; do
    want=${hook##*|} hook=${hook%|*}
    out=$(printf '%s' "$hook" | HC_TERMINAL_ID=t7 "$REPO/cli/turn-mark" fail "$f" 2>&1) || fail "exited non-zero for fail ($hook): $out"
    [ -z "$out" ] || fail "printed something for fail ($hook): $out"
    turn_is "$f" stop "$before" "$(/bin/date +%s)" t7 "fail ($hook)"
    read -r _ stop _ < "$f"
    err=$(cat "$f.error" 2>&1)
    [ "$err" = "$want $stop t7" ] || fail "the .error is not '$want $stop t7' ($hook): $err"
  done
  ! grep -q hunter2 "$f" "$f.error" || fail "wrote what the hook was given: $(cat "$f" "$f.error")"
  printf '2 %s\n' "$before" > "$f.retries"
  out=$(HC_TERMINAL_ID=t7 "$REPO/cli/turn-mark" go "$f" </dev/null 2>&1) || fail "exited non-zero for go after fail: $out"
  [ -e "$f.error" ] && [ -e "$f.retries" ] || fail "go removed the .error or the .retries: $(ls -A "$dir")"
  out=$(HC_TERMINAL_ID=t7 "$REPO/cli/turn-mark" stop "$f" </dev/null 2>&1) || fail "exited non-zero for stop: $out"
  [ -z "$out" ] || fail "printed something for stop: $out"
  turn_is "$f" stop "$before" "$(/bin/date +%s)" t7 "stop after go"
  [ ! -e "$f.error" ] && [ ! -e "$f.retries" ] || fail "stop did not remove the .error and the .retries: $(ls -A "$dir")"
  out=$(HC_TERMINAL_ID=t7 "$REPO/cli/turn-mark" start "$f" </dev/null 2>&1) || fail "exited non-zero for start: $out"
  [ -z "$out" ] || fail "printed something for start: $out"
  turn_is "$f" start "$before" "$(/bin/date +%s)" t7 "start after stop"
  out=$(env -u HC_TERMINAL_ID "$REPO/cli/turn-mark" stop "$f" </dev/null 2>&1) || fail "exited non-zero with no terminal: $out"
  turn_is "$f" stop "$before" "$(/bin/date +%s)" '' "no HC_TERMINAL_ID"
  for id in 't1 x' 't1;rm' '$(id)' "t1'" ''; do
    out=$(HC_TERMINAL_ID=$id "$REPO/cli/turn-mark" go "$f" </dev/null 2>&1) || fail "exited non-zero with HC_TERMINAL_ID '$id': $out"
    turn_is "$f" go "$before" "$(/bin/date +%s)" '' "HC_TERMINAL_ID '$id'"
  done
  for out in "begin $f" "prep $f" "lunch $f" "go" "pre" "batch" ""; do
    # shellcheck disable=SC2086
    out=$(HC_TERMINAL_ID=t7 "$REPO/cli/turn-mark" $out </dev/null 2>&1) || fail "exited non-zero with: $out"
    [ -z "$out" ] || fail "printed something: $out"
  done
  [ "$(cut -d' ' -f1 "$f")" = go ] && [ "$(cut -d' ' -f3 "$f")" = '' ] || fail "wrote a mark it does not know: $(cat "$f")"
  [ "$(ls -A "$dir")" = ABC-1.build ] || fail "left something else in the folder: $(ls -A "$dir")"
  rm -rf "$HOME/.config/ocnus/turns"
  for mark in go pre post batch; do
    out=$(HC_TERMINAL_ID=t7 "$REPO/cli/turn-mark" "$mark" "$f" </dev/null 2>&1) || fail "exited non-zero for $mark once the folder had gone: $out"
    [ -z "$out" ] || fail "printed something for $mark once the folder had gone: $out"
  done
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
  space_made demo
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
