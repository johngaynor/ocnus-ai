# Stand-ins for herdr-app and for herdr-core's hc, what they were asked, and
# what they answer with: the tabs Herdr has open and the terminals herdr-core
# runs. Sourced by test/run.sh.

# The last thing asked of Herdr.
last_call() { tail -n 1 "$TMP/herdr-calls.log"; }

# Every call made to the stand-in `hc`, one line each: `stub hc` and the
# stand-ins below all log them here.
hc_calls() { cat "$TMP/hc-calls.log" 2>/dev/null; }
# How many terminals herdr-core was asked to start.
hc_runs() { hc_calls | grep -c '^run ' || true; }
# What was sent to a terminal, as hc logs it, a line each.
sends() { grep '^send ' "$TMP/hc-calls.log" 2>/dev/null || true; }

# A stand-in for `hc` that knows what each terminal is doing, for tests of
# what `task log` says about a card's agent. It logs each call's arguments on
# one line, answers `hc get <t> --json` with $TMP/hc-get-<t>.json, and fails
# as hc does for any other terminal, or any other command. The environment
# each call sees goes in hc-env.log, as stub_core's does.
stub_hc_status() {
  cat > "$TMP/bin/hc" <<EOF
#!/usr/bin/env bash
echo "\$*" >> "$TMP/hc-calls.log"
{ printf '@@ %s\n' "\${*:1:2}"; env; } >> "$TMP/hc-env.log"
if [ "\$1" = get ] && [ "\${3:-}" = --json ] && [ -f "$TMP/hc-get-\$2.json" ]; then
  cat "$TMP/hc-get-\$2.json"
  exit 0
fi
echo '{"error":{"kind":"not_found","message":"no such terminal"}}' >&2
exit 3
EOF
  chmod +x "$TMP/bin/hc"
}

# A stand-in for herdr-core's `hc`, for tests of the agents ocnus starts
# and labels in it. It logs each call's arguments on one line of
# hc-calls.log, and answers:
#   server status    with the core, or fails while $TMP/core-stopped exists
#   server start     by removing $TMP/core-stopped, or fails and leaves it
#                    while $TMP/core-wont-start exists
#   run              with the new terminal's address, t9. Its arguments go in
#                    $TMP/hc-run.json as a JSON list, one string each, since
#                    the first message they end with has several lines, and
#                    the same list goes on a line of $TMP/hc-runs.jsonl, which
#                    keeps every run. A run with --name <name> fails instead,
#                    running nothing and writing neither, while
#                    $TMP/hc-live-<name> exists: as hc refuses a name that a
#                    live terminal holds.
#   ls --json        with $TMP/hc-ls.json, or no terminals, keeping those whose
#                    "labels" have every --label given. As the real one does,
#                    it shows no labels: `get` does.
#   get <t> --json   with $TMP/hc-get-<t>.json, as stub_hc_status does
#   send <t> <text>, wait <t>
#                    by moving $TMP/hc-get-<t>.after-send.json, or
#                    .after-wait.json, over $TMP/hc-get-<t>.json when it is
#                    there: what hc shows once the agent has exited, or once
#                    its turn has ended. A send ends first, with TERM, the
#                    process whose pid $TMP/hc-send-ends-<t> holds, when it
#                    is there, as the agent exits on /exit and leaves what it
#                    started running. When $TMP/hc-send-turn-<t> is there,
#                    holding the path of a turn file, a send writes go into
#                    that file, as from <t>, as an agent that took the text
#                    as its prompt does through its turn hooks. A send then
#                    moves .after-send.next.json, when it is there, to
#                    .after-send.json, for the send after it, as for a
#                    message that starts a turn before /exit ends it.
#                    A send fails, as hc refusing it, with hc's reason, while
#                    $TMP/hc-send-fails exists.
#                    Otherwise it prints hc's result, whose started, whether
#                    the agent began a turn on the text, is true while
#                    $TMP/hc-send-starts exists, as when it took /exit as a
#                    message, and false otherwise.
#   read <t> --lines 0
#                    with the screen in $TMP/hc-read-<t>.txt, as exit_dialog
#                    writes it, or an empty screen, or fails as hc refusing it
#                    while $TMP/hc-read-fails exists
#   keys <t> <keys>...
#                    by moving $TMP/hc-get-<t>.after-keys.json over
#                    $TMP/hc-get-<t>.json when it is there: what hc shows once
#                    the agent has exited on the keys, as on its choice in
#                    Claude Code's exit dialog
#   label, keep, kill
#                    by doing nothing
# and fails as hc does for anything else. The environment each call sees goes
# in hc-env.log (see in_claude_session), and the HC_TERMINAL_ID it sees on a
# line of hc-callers.log (hc_callers).
stub_core() {
  { printf '#!/usr/bin/env bash\nT=%q\n' "$TMP"; cat <<'EOF'; } > "$TMP/bin/hc"
printf '%s\n' "$*" >> "$T/hc-calls.log"
{ printf '@@ %s\n' "${*:1:2}"; env; } >> "$T/hc-env.log"
printf '%s %s\n' "${*:1:2}" "${HC_TERMINAL_ID:--}" >> "$T/hc-callers.log"
case $1 in
  server)
    case ${2:-} in
      status)
        if [ -e "$T/core-stopped" ]; then
          echo '{"error":{"kind":"unavailable","message":"herdr-core is not running"}}' >&2
          exit 1
        fi
        echo '{"core":{"name":"test"},"live":0,"version":"0.1.22"}'
        exit 0 ;;
      start)
        if [ -e "$T/core-wont-start" ]; then
          echo 'herdr-core did not start: address already in use' >&2
          exit 1
        fi
        rm -f "$T/core-stopped"
        exit 0 ;;
    esac ;;
  run)
    shift
    prev=''
    for a in "$@"; do
      [ "$a" != -- ] || break
      if [ "$prev" = --name ] && [ -e "$T/hc-live-$a" ]; then
        printf '{"error":{"kind":"conflict","message":"a live terminal is called %s already"}}\n' "$a" >&2
        exit 1
      fi
      # herdr-core's own rule for a name.
      if [ "$prev" = --name ]; then
        case $a in
          [abcdefghijklmnopqrstuvwxyz0123456789]*) ;;
          *) a='' ;;
        esac
        case $a in *[!abcdefghijklmnopqrstuvwxyz0123456789._-]*) a='' ;; esac
        if [ -z "$a" ] || [ "${#a}" -gt 32 ]; then
          printf '{"error":{"kind":"bad_request","message":"use 1-32 of a-z 0-9 - _ . starting with a letter or digit"}}\n' >&2
          exit 1
        fi
      fi
      prev=$a
    done
    # Through NULs, not jq's --args, which would take --bg for its own.
    printf '%s\0' "$@" | jq -Rsc 'split("\u0000") | .[:-1]' > "$T/hc-run.json"
    cat "$T/hc-run.json" >> "$T/hc-runs.jsonl"
    echo '{"address":"t9","state":"live"}'
    exit 0 ;;
  ls)
    out=$(cat "$T/hc-ls.json" 2>/dev/null) || out='{"terminals":[]}'
    while [ "$#" -gt 0 ]; do
      if [ "$1" = --label ]; then
        out=$(printf '%s' "$out" | jq -c --arg k "${2%%=*}" --arg v "${2#*=}" \
          '.terminals |= map(select((.labels // {})[$k] == $v))')
        shift
      fi
      shift
    done
    printf '%s' "$out" | jq -c 'del(.terminals[].labels)'
    exit 0 ;;
  get)
    if [ "${3:-}" = --json ] && [ -f "$T/hc-get-$2.json" ]; then
      cat "$T/hc-get-$2.json"
      exit 0
    fi ;;
  send | wait)
    if [ "$1" = send ] && [ -e "$T/hc-send-fails" ]; then
      echo '{"error":{"kind":"busy","message":"the terminal did not take the text"}}' >&2
      exit 1
    fi
    [ "$1" != send ] || [ ! -f "$T/hc-send-ends-${2:-}" ] || kill "$(cat "$T/hc-send-ends-$2")" 2>/dev/null
    [ ! -f "$T/hc-get-${2:-}.after-$1.json" ] || mv "$T/hc-get-$2.after-$1.json" "$T/hc-get-$2.json"
    if [ "$1" = send ] && [ -f "$T/hc-send-turn-${2:-}" ]; then
      printf 'go %s %s\n' "$(date +%s)" "$2" > "$(cat "$T/hc-send-turn-$2")"
    fi
    [ "$1" != send ] || [ ! -f "$T/hc-get-${2:-}.after-send.next.json" ] ||
      mv "$T/hc-get-$2.after-send.next.json" "$T/hc-get-$2.after-send.json"
    if [ "$1" = send ]; then
      started=false
      [ ! -e "$T/hc-send-starts" ] || started=true
      printf '{"turn":1,"status":"idle","started":%s}\n' "$started"
    fi
    exit 0 ;;
  read)
    if [ -e "$T/hc-read-fails" ]; then
      echo '{"error":{"kind":"not_found","message":"no such terminal"}}' >&2
      exit 3
    fi
    cat "$T/hc-read-${2:-}.txt" 2>/dev/null
    exit 0 ;;
  keys)
    [ ! -f "$T/hc-get-${2:-}.after-keys.json" ] || mv "$T/hc-get-$2.after-keys.json" "$T/hc-get-$2.json"
    exit 0 ;;
  label | keep | kill) exit 0 ;;
esac
echo '{"error":{"kind":"not_found","message":"no such terminal"}}' >&2
exit 3
EOF
  chmod +x "$TMP/bin/hc"
}

# What Claude Code 2.1.341 shows in the terminal $1 once it has read /exit as
# the command while background work its session started still runs: its
# "Background work is running" dialog, under the end of the agent's last
# reply, with "Exit and stop tasks" picked, for stub_core's `hc read` to
# print. Without --lines, hc reads the screen alone, as here.
#   exit_dialog <terminal>
exit_dialog() {
  cat > "$TMP/hc-read-$1.txt" <<'EOF'
  step: build
  status: done
  next: review

✻ Baked for 24m 59s · done 4:42 AM
▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔
  Background work is running
  The following will stop when you exit:

  shell · Wait for test run to finish and show result

  ❯ 1. Exit and stop tasks
    2. Move to background and exit
    3. Stay

  Enter to confirm · Esc to cancel
EOF
}

# herdr-core slow to answer: the stand-in for hc that is in place, whichever
# it is, waits $1 seconds, with the real sleep, before each answer.
hc_waits() {
  mv "$TMP/bin/hc" "$TMP/bin/hc-quick"
  printf '#!/usr/bin/env bash\n/bin/sleep %s\nexec %q "$@"\n' "$1" "$TMP/bin/hc-quick" > "$TMP/bin/hc"
  chmod +x "$TMP/bin/hc"
}

# The arguments of the last `hc run` after its --: the command it runs. The
# session ID an agent's claude is given, as --session-id=<ID>, is new at each
# start, so it is set aside: the ID alone goes in $TMP/hc-session, which is
# empty when the command had none, and the arguments are printed without it.
hc_run_argv() {
  jq -r '.[(index("--") + 1):][] | select(startswith("--session-id=")) | ltrimstr("--session-id=")' \
    "$TMP/hc-run.json" > "$TMP/hc-session" 2>/dev/null
  jq -c '.[(index("--") + 1):] | map(select(startswith("--session-id=") | not))' "$TMP/hc-run.json" 2>&1
}
# Its arguments before the --: its options.
hc_run_opts() { jq -c '.[:index("--")]' "$TMP/hc-run.json" 2>&1; }
# The value of the label $1 that the last `hc run` gave, or nothing.
hc_run_label() {
  jq -r --arg k "$1" '. as $a | [range(0; index("--")) | select($a[.] == "--label") | $a[. + 1]]
    | map(select(startswith($k + "="))) | (.[0] // "") | ltrimstr($k + "=")' "$TMP/hc-run.json" 2>/dev/null
}
# Each call stub_core's hc was given, in order, a line each: its first two
# arguments, then the HC_TERMINAL_ID it saw, or - for none. hc marks text
# sent from the terminal that variable names as a message from that
# terminal, so a send that must be read as a command sees none. A line of
# its own for each call, since hc-env.log mixes up the blocks of two calls
# made at once, as a send in the background and a get are.
hc_callers() { cat "$TMP/hc-callers.log" 2>/dev/null; }
# The terminal each send went to, and the HC_TERMINAL_ID it saw, or - for
# none, a line each, as hc_callers prints them.
send_callers() { hc_callers | grep '^send ' || true; }
# Start hc_callers afresh.
callers_afresh() { rm -f "$TMP/hc-callers.log"; }

# The calls that started ocnus's watch on the merges, from every `hc run`
# made, one line each, as JSON lists of their arguments.
merges_runs() { grep -F '"ocnus-merges"' "$TMP/hc-runs.jsonl" 2>/dev/null || true; }

# The tabs Herdr has open in demo's space, which the stub herdr-app prints for
# `herdr-app ls`: one argument per tab, its name and its terminals, as
# ABC-122:t1 or abc-122-fix-it:t2,t3 (ABC-122: for a tab with none). Another
# space, for another folder, has tabs of the same names, whose terminal tx
# hc knows nothing about, so a card's agent is looked for in its own space
# alone.
herdr_tabs() {
  local dir spec tabs='[]'
  dir=$(cd -P "$P/demo" && pwd)
  for spec in "$@"; do
    tabs=$(jq -c --arg name "${spec%%:*}" --arg terms "${spec#*:}" \
      '. + [{id: ("tb-" + $name), name: $name, active: false, settled: false,
        terminals: [$terms | splits(",") | select(. != "") | {terminal: ., status: null}]}]' <<< "$tabs")
  done
  jq -n --arg dir "$dir" --arg other "$TMP/elsewhere" --argjson tabs "$tabs" \
    '{recent: [], spaces: [
      {id: "sp-other", name: "other", folder: $other, tabs: [
        {id: "tb-x1", name: "ABC-122", terminals: [{terminal: "tx", status: "blocked"}]},
        {id: "tb-x2", name: "abc-122-fix-it", terminals: [{terminal: "tx", status: "blocked"}]}]},
      {id: "sp-demo", name: "demo", folder: $dir, tabs: $tabs}]}' > "$TMP/herdr-ls.json"
}

# The terminals herdr-core runs, which stub_core prints for `hc ls --json`,
# labelled as `task new` and `task start` label an agent's terminal: one
# argument per tab of demo's space, its name and its terminals, as
# ABC-122:t1 or abc-122-fix-it:t2,t3, each labelled with the space, the card
# and the tab. Another space has a terminal, ty, labelled with a tab named
# ABC-122, whose agent hc says is blocked, so a card's agent is looked for
# among its own space's terminals alone. hc_term, run after this, gives each
# terminal's `hc get` the same labels.
core_terminals() {
  local spec terms='[]'
  for spec in "$@"; do
    terms=$(jq -c --arg name "${spec%%:*}" --arg terms "${spec#*:}" '
      (($name | ascii_upcase | capture("^(?<c>[A-Z]+-[0-9]+)") | .c) // $name) as $card
      | . + [$terms | splits(",") | select(. != "")
        | {address: ., agent: "claude-code", state: "live",
           labels: {"ocnus.space": "demo", "ocnus.card": $card, "ocnus.tab": $name}}]' <<< "$terms")
  done
  jq -n --argjson terms "$terms" '{terminals: ($terms + [{address: "ty", agent: "claude-code", state: "live",
    labels: {"ocnus.space": "other", "ocnus.card": "ABC-122", "ocnus.tab": "ABC-122"}}])}' > "$TMP/hc-ls.json"
  printf '%s\n' '{"address":"ty","pid":4300,"state":"live","labels":{"ocnus.space":"other","ocnus.card":"ABC-122","ocnus.tab":"ABC-122"},"foreground":{"pid":4301,"name":"2.1.332"},"status":{"app":"claude-code","state":"blocked","kind":"permission"},"status_ms":null,"reported":true}' \
    > "$TMP/hc-get-ty.json"
}

# What hc says about the terminal $1: its status $2 (blocked, error, working,
# done or idle, or none for one that has reported none), the kind $3 a
# blocked one gives (permission, question or auth, or nothing), and $4 what
# is in its foreground: agent, a program other than its shell (the default),
# shell, its own shell, as when the agent has exited or never started, or
# claude:<card>:<phase>, a claude that `task new` or `task build` started for
# that card of demo in that phase, whose arguments carry its turn hooks
# (turn_argv, in turns.sh). A
# status changed $5 seconds ago, or 125 when it is not given. Its labels are
# the ones core_terminals gave it, or none. Its pids are ones no machine
# gives, above the highest of macOS, 99999, and of Linux, 4194304, since
# `task close` lists what runs under the agent's pid with the real ps
# (close_procs, in close.sh), and stops what it left running.
#   hc_term <terminal> <status> [<kind>] [<foreground>] [<seconds ago>]
hc_term() {
  local t=$1 state=$2 kind=${3:-} fg=${4:-agent} ago=${5:-125} status=null ms=null fgpid=9904201 labels='{}' argv=''
  case $fg in
    agent) ;;
    claude:*:*) argv=",\"argv\":$(turn_argv "$(printf '%s' "$fg" | cut -d: -f2)" "${fg##*:}")" ;;
    *) fgpid=9904200 ;;
  esac
  if [ "$state" != none ]; then
    status=$(jq -cn --arg s "$state" --arg k "$kind" \
      '{app: "claude-code", state: $s} + (if $k == "" then {} else {kind: $k} end)')
    ms=$(( ($(date +%s) - ago) * 1000 ))
  fi
  [ ! -f "$TMP/hc-ls.json" ] ||
    labels=$(jq -c --arg t "$t" 'first(.terminals[]? | select(.address == $t) | .labels) // {}' "$TMP/hc-ls.json")
  printf '{"address":"%s","pid":9904200,"state":"live","argv":["/bin/zsh","-l"],"labels":%s,"foreground":{"pid":%s,"name":"2.1.332"%s},"status":%s,"status_ms":%s,"reported":%s}\n' \
    "$t" "$labels" "$fgpid" "$argv" "$status" "$ms" "$([ "$state" = none ] && echo false || echo true)" > "$TMP/hc-get-$t.json"
}

# The name start_close gives the terminal that runs `task close` for the card
# $1: ocnus-close-<the card in lower case> for its write-up or research
# session, or, with build as $2, ocnus-close-build-<the card in lower case>
# for its build session; or, with a question's id as $3, for the close that
# parks the card once its agent asked it, ocnus-close-asked-<that id>, or
# ocnus-close-build-asked-<that id>, named after the question alone.
#   close_name <card> [build] [<the question's id>]
close_name() {
  if [ -n "${3:-}" ]; then printf 'ocnus-close-%sasked-%s\n' "${2:+$2-}" "$3"; return; fi
  printf 'ocnus-close-%s%s\n' "${2:+$2-}" "$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')"
}

# herdr-core runs a `task close` for the card $1 that waits for its agent's
# turn to end, as start_close starts it: a live terminal named as close_name
# names it, the close of its build session with build as $2, the one that
# parks the card for the question whose id is $3, with no labels,
# which `hc ls --json` lists with its name, `hc get` answers for by that
# name, and whose name hc refuses to another run (stub_core). Run it after
# core_terminals, which writes the list afresh. close_ends takes it away
# again, as once it has ended.
#   close_waits <card> [build] [<the question's id>]
close_waits() {
  local name
  name=$(close_name "$@")
  [ -f "$TMP/hc-ls.json" ] || echo '{"terminals":[]}' > "$TMP/hc-ls.json"
  jq -c --arg n "$name" '.terminals += [{address: ("c-" + $n), name: $n, agent: null, state: "live"}]' \
    "$TMP/hc-ls.json" > "$TMP/hc-ls.next" && mv "$TMP/hc-ls.next" "$TMP/hc-ls.json"
  printf '{"address":"c-%s","name":"%s","pid":4800,"state":"live","labels":{},"status":null}\n' "$name" "$name" \
    > "$TMP/hc-get-$name.json"
  : > "$TMP/hc-live-$name"
}
#   close_ends <card> [build] [<the question's id>]
close_ends() {
  local name
  name=$(close_name "$@")
  jq -c --arg n "$name" '.terminals |= map(select(.name != $n))' "$TMP/hc-ls.json" > "$TMP/hc-ls.next" &&
    mv "$TMP/hc-ls.next" "$TMP/hc-ls.json"
  rm -f "$TMP/hc-get-$name.json" "$TMP/hc-live-$name"
}

# A stand-in for herdr-app that logs its calls, and the environment each one
# sees in herdr-env.log, says Herdr is running only when $1 is running, and
# answers `ls` with the tabs herdr_tabs wrote, exiting with $2 (0 when left
# out).
herdr_as() {
  cat > "$TMP/bin/herdr-app" <<EOF
#!/usr/bin/env bash
echo "\$*" >> "$TMP/herdr-calls.log"
{ printf '@@ %s\n' "\${*:1:2}"; env; } >> "$TMP/herdr-env.log"
if [ "\$1" = status ] && [ "$1" = running ]; then echo '  "layout": "test",'; fi
if [ "\$1" = ls ]; then cat "$TMP/herdr-ls.json"; exit ${2:-0}; fi
exit 0
EOF
  chmod +x "$TMP/bin/herdr-app"
}
