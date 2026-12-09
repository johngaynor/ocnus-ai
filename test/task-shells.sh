# Tests for `task shells`: listing the Bash shells a card's agent has
# running, and ending one it left running (cli/lib/shells.sh). Sourced by
# test/run.sh.

# What the task areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/task.sh"

# The lines of sh the agent of shells_demo runs (agent_tree): a Bash shell as
# Claude Code starts one, which sources a shell snapshot and evals the
# command, here a sleep, quoted as Claude Code quotes it, its pid in
# shell.pid; and a sleep that is no shell, its pid in other.pid.
shells_agent() {
  cat <<'EOF'
/bin/sh -c "source $1/shell-snapshots/snapshot-zsh-1.sh 2>/dev/null || true && eval '/bin/sleep 300 || echo '\''done'\''' < /dev/null && pwd -P >/dev/null" &
echo $! > "$1/shell.pid"
/bin/sleep 300 &
echo $! > "$1/other.pid"
EOF
}

# The command the shell of shells_agent runs, as `task shells` gives it.
SHELLS_CMD="/bin/sleep 300 || echo 'done'"

# The space demo, where ABC-122's agent asked the human at define 11 minutes
# ago, and its write-up tab, ABC-122, in herdr-core's terminal t1, reads as
# working, as it has for as long, with a real process tree under it
# (agent_tree): the agent runs a Bash shell, whose sleep is SLEEP_PID, and a
# sleep that is no shell, OTHER_PID. hc says the terminal's own process is
# TERM_PID and its foreground's AGENT_PID. Fails when the tree did not start.
shells_demo() {
  local n=0
  "$E" space new demo >/dev/null
  stub_core
  core_terminals ABC-122:t1
  hc_term t1 working '' agent 660
  printf 'step: define\nstatus: needs-human\nquestion: Which way?\noptions: this way | that way\n' |
    "$E" task handoff demo ABC-122 >/dev/null 2>&1 || fail "could not record ABC-122's question"
  store_q "update handoffs set at = strftime('%Y-%m-%dT%H:%M:%SZ', 'now', '-660 seconds') where card = 'ABC-122';" >/dev/null
  # The snapshot the shell sources: a POSIX sh exits when the file it
  # sources is not there.
  mkdir -p "$TMP/shell-snapshots"
  : > "$TMP/shell-snapshots/snapshot-zsh-1.sh"
  agent_tree "$(shells_agent)"
  SLEEP_PID=''
  while [ -n "$SHELL_PID" ] && [ -z "$SLEEP_PID" ] && [ "$n" -lt 100 ]; do
    SLEEP_PID=$(awk -v p="$SHELL_PID" '$2 == p && !n++ { print $1 }' <<< "$(ps -A -o pid=,ppid=)")
    [ -n "$SLEEP_PID" ] || /bin/sleep 0.05
    n=$((n + 1))
  done
  OTHER_PID=$(cat "$TMP/other.pid" 2>/dev/null)
  [ -n "$SLEEP_PID" ] && [ -n "$OTHER_PID" ] || { fail "could not start the agent's process tree"; return 1; }
  term_pids "$TMP/hc-get-t1.json" "$TERM_PID" "$AGENT_PID"
  : > "$TMP/hc-calls.log"
}
OTHER_PID='' SLEEP_PID=''

# End what shells_demo started.
shells_done() {
  kill "$SLEEP_PID" "$SHELL_PID" "$OTHER_PID" "$AGENT_PID" "$TERM_PID" 2>/dev/null || true
}

# Fail unless each of the processes given still runs.
#   all_run <what it was doing> <pid>...
all_run() {
  local what=$1 p
  shift
  for p in "$@"; do proc_runs "$p" || fail "$what, and $p, which it was not to end, no longer runs"; done
}

# Only hc's reads were asked: what terminals it has and what one is doing.
only_hc_reads() {
  ! grep -Evx 'ls --json --label ocnus\.space=demo|get t1 --json|get ty --json' "$TMP/hc-calls.log" >/dev/null 2>&1 ||
    fail "asked hc for more than what its terminals are doing: $(hc_calls)"
}

# A card whose agent asked, then ended its turn while a Bash shell its
# session started still runs: `task shells` names that shell, how long it has
# run and the command it runs, and says the turn has ended, as the turn file
# says stop. The agent's other child, a sleep that is no shell, and the sleep
# under the shell are not listed. --json says the same, with the tab and the
# terminal.
case_task_shells_names_the_shell_the_agent_left_running() {
  shells_demo || return
  local out json
  turn_at ABC-122 write-up stop t1
  out=$("$E" task shells demo ABC-122 2>&1) || fail "task shells exited non-zero: $out"
  case $out in
    "ABC-122's agent, in t1 of the tab ABC-122, has 1 shell running, and its turn has ended:"$'\n'*) ;;
    *) fail "did not say the agent has one shell and its turn has ended: $out" ;;
  esac
  grep -Eqx "  $SHELL_PID +for [0-9]+s +/bin/sleep 300 \|\| echo 'done'" <<< "$out" ||
    fail "did not list the shell $SHELL_PID with its command: $out"
  ! grep -Eq "(^| )($OTHER_PID|$SLEEP_PID|$AGENT_PID)( |\$)" <<< "$out" ||
    fail "listed a process that is not the agent's Bash shell: $out"
  grep -qxF 'End one with: ocnus task shells demo ABC-122 --end <pid>' <<< "$out" || fail "did not say how to end one: $out"
  json=$("$E" task shells demo ABC-122 --json 2>&1) || fail "task shells --json exited non-zero: $json"
  [ "$(jq -c --argjson p "$SHELL_PID" '[.space, .card, .tab, .terminal, .turn, (.shells | length),
      (.shells[0] | .pid == $p, (.seconds | type), (.for | type), .command)]' <<< "$json" 2>&1)" = \
    "[\"demo\",\"ABC-122\",\"ABC-122\",\"t1\",\"ended\",1,true,\"number\",\"string\",$(jq -n --arg c "$SHELLS_CMD" '$c')]" ] ||
    fail "--json did not give the shell and the turn: $json"
  only_hc_reads
  all_run "task shells listed the shells" "$SHELL_PID" "$SLEEP_PID" "$OTHER_PID" "$AGENT_PID"
  shells_done
}

# With no turn file, as for a session started without the turn hooks,
# whether the turn has ended is not known, and with the file at go, written
# from that terminal, the turn goes on, and nothing says how to end a shell.
case_task_shells_says_where_the_turn_stands() {
  shells_demo || return
  local out
  out=$("$E" task shells demo ABC-122 2>&1) || fail "task shells exited non-zero: $out"
  case $out in
    "ABC-122's agent, in t1 of the tab ABC-122, has 1 shell running, and whether its turn has ended is not known:"*'End one with'*) ;;
    *) fail "did not say whether the turn has ended is not known: $out" ;;
  esac
  [ "$("$E" task shells demo ABC-122 --json | jq -r .turn)" = 'not known' ] || fail "--json did not say the turn is not known"
  turn_at ABC-122 write-up go t1
  out=$("$E" task shells demo ABC-122 2>&1) || fail "task shells exited non-zero: $out"
  case $out in
    "ABC-122's agent, in t1 of the tab ABC-122, has 1 shell running, and its turn goes on:"*) ;;
    *) fail "did not say the turn goes on: $out" ;;
  esac
  case $out in *'End one with'*) fail "said how to end a shell while the turn goes on: $out" ;; esac
  [ "$("$E" task shells demo ABC-122 --json | jq -r .turn)" = 'going on' ] || fail "--json did not say the turn goes on"
  # A go written from another terminal says nothing of this one's turn.
  turn_at ABC-122 write-up go t9
  [ "$("$E" task shells demo ABC-122 --json | jq -r .turn)" = 'not known' ] || fail "took another terminal's go for t1's"
  shells_done
}

# --end ends the shell it names and the sleep under it, with TERM, and
# nothing else: the agent, its other child and the terminal's own process
# still run, and hc is asked nothing but what it shows. It ends one whose
# turn is not known, as no turn file says.
case_task_shells_ends_that_shell_alone() {
  shells_demo || return
  local out
  out=$("$E" task shells demo ABC-122 --end "$SHELL_PID" 2>&1) || fail "task shells --end exited non-zero: $out"
  proc_ends "$SHELL_PID" || fail "did not end the shell $SHELL_PID: $out"
  proc_ends "$SLEEP_PID" || fail "did not end the sleep $SLEEP_PID under the shell: $out"
  all_run "task shells --end ended the shell" "$OTHER_PID" "$AGENT_PID" "$TERM_PID"
  [ "$out" = "Ending the shell $SHELL_PID of ABC-122's agent, in t1: $SHELLS_CMD
  shell     stopping the shell and what runs under it: $SHELL_PID $SLEEP_PID
Ended the shell $SHELL_PID of ABC-122's agent" ] || fail "did not say what it ended: $out"
  only_hc_reads
  shells_done
}

# --end refuses a process the listing does not have, whether the agent's
# other child, the sleep under the shell, or a process that is not under the
# agent at all, and the shell itself while the turn file says the turn goes
# on, when the shell may be the command the agent waits on. Each exits
# non-zero, saying why, and ends nothing.
case_task_shells_ends_nothing_it_does_not_list() {
  shells_demo || return
  local out p
  for p in "$OTHER_PID" "$SLEEP_PID" "$AGENT_PID" "$TERM_PID" 1; do
    if out=$("$E" task shells demo ABC-122 --end "$p" 2>&1); then fail "--end $p exited zero: $out"; fi
    case $out in
      "ocnus: $p is no shell of ABC-122's agent, in t1, so it was not ended."*'Nothing was ended.') ;;
      *) fail "--end $p did not say it is no shell of the agent's: $out" ;;
    esac
  done
  turn_at ABC-122 write-up go t1
  if out=$("$E" task shells demo ABC-122 --end "$SHELL_PID" 2>&1); then fail "--end exited zero while the turn goes on: $out"; fi
  case $out in
    "ocnus: ABC-122's agent, in t1, is in a turn, which may be waiting on the shell $SHELL_PID, so it was not ended. Nothing was ended.") ;;
    *) fail "--end did not say the turn goes on: $out" ;;
  esac
  all_run "task shells --end refused" "$SHELL_PID" "$SLEEP_PID" "$OTHER_PID" "$AGENT_PID" "$TERM_PID"
  only_hc_reads
  shells_done
}

# With the agent's terminal holding its own shell, no agent runs, and with
# no tab of the card's open, none either: each says so, --json with no tab,
# terminal or turn, and --end ends nothing.
case_task_shells_with_no_agent_running() {
  local out
  "$E" space new demo >/dev/null
  stub_core
  core_terminals ABC-122:t1
  hc_term t1 none '' shell
  printf 'step: define\nstatus: needs-human\nquestion: Which way?\noptions: this way | that way\n' |
    "$E" task handoff demo ABC-122 >/dev/null 2>&1 || fail "could not record ABC-122's question"
  out=$("$E" task shells demo ABC-122 2>&1) || fail "task shells exited non-zero: $out"
  [ "$out" = "No agent of ABC-122's runs in t1, of the tab ABC-122, so it has no shell." ] || fail "did not say no agent runs: $out"
  out=$("$E" task shells demo ABC-122 --json 2>&1) || fail "task shells --json exited non-zero: $out"
  [ "$out" = '{"space":"demo","card":"ABC-122","tab":null,"terminal":null,"turn":null,"shells":[]}' ] ||
    fail "--json did not say no agent runs: $out"
  if out=$("$E" task shells demo ABC-122 --end 1 2>&1); then fail "--end exited zero with no agent running: $out"; fi
  [ "$out" = "ocnus: no agent of ABC-122's runs in the space for 'demo', so it has no shell 1. Nothing was ended." ] ||
    fail "--end did not say no agent runs: $out"
  core_terminals ABC-9:t2
  out=$("$E" task shells demo ABC-122 2>&1) || fail "task shells exited non-zero with no tab open: $out"
  [ "$out" = "No tab of ABC-122's is open in the space for 'demo', so no agent of its runs, and it has no shell." ] ||
    fail "did not say no tab is open: $out"
}

# It takes a space and a card, with --json or with --end and a process ID,
# and says how to run it otherwise.
case_task_shells_says_how_to_run_it() {
  "$E" space new demo >/dev/null
  local args out
  for args in 'demo' 'demo ABC-122 ABC-123' 'demo ABC-122 --json --end 1' 'demo ABC-122 --end' 'demo ABC-122 --all'; do
    # shellcheck disable=SC2086
    if out=$("$E" task shells $args 2>&1); then fail "task shells $args exited zero: $out"; fi
    case $out in *'usage: ocnus task shells <space> <card> [--json], or: ocnus task shells <space> <card> --end <pid>'*) ;;
      *) fail "task shells $args did not say how to run it: $out" ;;
    esac
  done
  if out=$("$E" task shells demo ABC-122 --end 12x 2>&1); then fail "--end 12x exited zero: $out"; fi
  case $out in "ocnus: '12x' is not a process ID."*) ;; *) fail "--end 12x did not say it is no process ID: $out" ;; esac
  if out=$("$E" task shells demo 'ABC 122' 2>&1); then fail "a card that is no card ID exited zero: $out"; fi
  case $out in "ocnus: 'ABC 122' is not a card ID like ABC-122."*) ;; *) fail "did not refuse a card that is no card ID: $out" ;; esac
}
