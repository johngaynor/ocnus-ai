# The turn files the turn hooks write (cli/lib/turns.sh), and the command
# line of a claude given those hooks, as hc shows it. Sourced by test/run.sh.

# The turn file of the card $2 of the space $1 in the phase $3, which the
# turn hooks write and `task close` reads (turns.sh).
#   turn_file <space> <card> <phase>
turn_file() { printf '%s' "$HOME/.config/ocnus/turns/$1/$2.$3"; }

# Write the turn file of the card $1 of demo in the phase $2 as cli/turn-mark
# writes it from the terminal $4, with the mark $3, start, go or stop, made
# $5 seconds before now, or now when it is not given.
#   turn_at <card> <phase> <start | go | stop> <terminal> [<seconds ago>]
turn_at() {
  mkdir -p "$HOME/.config/ocnus/turns/demo"
  printf '%s %s %s\n' "$3" "$(($(date +%s) - ${5:-0}))" "$4" > "$(turn_file demo "$1" "$2")"
}

# The arguments of a claude that `task new` or `task build` started for the
# card $1 of demo in the phase $2, as one JSON list, as hc gives a
# terminal's foreground: its --settings= carries the turn hooks for that
# card and phase as turn_hooks writes them, each running the case's copy of
# cli/turn-mark with its mark and the card's turn file.
#   turn_argv <card> <phase>
turn_argv() {
  jq -cn --arg mark "$REPO/cli/turn-mark" --arg file "$(turn_file demo "$1" "$2")" '
    def hook($m): [{type: "command", command: ("'"'"'" + $mark + "'"'"' " + $m + " '"'"'" + $file + "'"'"'")}];
    {hooks: {SessionStart: [{matcher: "startup|resume|clear", hooks: hook("start")}, {matcher: "compact", hooks: hook("go")}],
      UserPromptSubmit: [{hooks: hook("go")}], PreToolUse: [{matcher: "*", hooks: hook("pre")}],
      PostToolUse: [{matcher: "*", hooks: hook("post")}], PostToolUseFailure: [{matcher: "*", hooks: hook("post")}],
      PostToolBatch: [{hooks: hook("batch")}], Stop: [{hooks: hook("stop")}], StopFailure: [{hooks: hook("fail")}]}} as $settings
    | ["claude", "--agent=ocnus-build", ("--settings=" + ($settings | tojson)),
       "--session-id=0b1c2d3e-0000-4000-8000-000000000001", "Carry on."]'
}

# The turn of the agent of the card $1 of demo in the phase $2 ended on the
# API error $3, from the terminal $4, $5 seconds before now, or now when it
# is not given, as cli/turn-mark's fail writes it: the turn file says stop,
# and the .error file beside it gives the type, with the same time and
# terminal.
#   turn_error <card> <phase> <type> <terminal> [<seconds ago>]
turn_error() {
  local at
  at=$(($(date +%s) - ${5:-0}))
  mkdir -p "$HOME/.config/ocnus/turns/demo"
  printf 'stop %s %s\n' "$at" "$4" > "$(turn_file demo "$1" "$2")"
  printf '%s %s %s\n' "$3" "$at" "$4" > "$(turn_file demo "$1" "$2").error"
}

# ocnus's watch has typed $3 retries into the agent of the card $1 of demo in
# the phase $2, the last of them $4 seconds before now, as the .retries file
# beside its turn file keeps the count (retry.sh).
#   turn_retries <card> <phase> <count> <seconds ago>
turn_retries() {
  mkdir -p "$HOME/.config/ocnus/turns/demo"
  printf '%s %s\n' "$3" "$(($(date +%s) - $4))" > "$(turn_file demo "$1" "$2").retries"
}

# The .tools file beside the turn file of the card $1 of demo in the phase
# $2, as cli/turn-mark's pre, post and batch add to it, with a line for each
# three words after: the mark, pre, post or batch, how many seconds before
# now it was made, and the terminal it was written from. With none, the file
# is empty.
#   turn_tools <card> <phase> [<pre | post | batch> <seconds ago> <terminal>]...
turn_tools() {
  local f now
  mkdir -p "$HOME/.config/ocnus/turns/demo"
  f=$(turn_file demo "$1" "$2").tools now=$(date +%s)
  shift 2
  : > "$f"
  while [ "$#" -ge 3 ]; do
    printf '%s %s %s\n' "$1" "$((now - $2))" "$3" >> "$f"
    shift 3
  done
}
