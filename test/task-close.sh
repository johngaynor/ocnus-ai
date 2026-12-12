# Tests for putting a card's sessions away with `task close`: its write-up
# session, or its build session once the build phase has started, `task
# start` putting the write-up session away once the build tab is open, and
# `task handoff` parking a card once its agent has asked the human.
# Sourced by test/run.sh.

# What the task areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/task.sh"

# --- tasks: putting the write-up session away -------------------------------

# demo's tabs, open in the app and in herdr-core: ABC-122's write-up tab,
# whose agent is in t1, in the state $1; ABC-2's write-up tab, t2, whose
# agent's turn has ended; and ABC-122's build tab, abc-122-x, t3, whose agent
# is working. Another space has a write-up tab of ABC-122 too: tx in the app,
# ty in herdr-core.
write_up_tabs() {
  core_terminals ABC-122:t1 ABC-2:t2 abc-122-x:t3
  herdr_tabs ABC-122:t1 ABC-2:t2 abc-122-x:t3
  close_term t1 "$1"; close_term t2 done; close_term t3 working
}

# The space demo, with the tabs write_up_tabs opens, for `task close`. sleep
# returns at once.
close_demo() {
  space_made demo
  stub_core; stub_sleep
  write_up_tabs "$1"
  app_in_hc_log
  : > "$TMP/hc-calls.log"; : > "$TMP/herdr-calls.log"
}

# Fail if anything was asked of a terminal or tab other than ABC-122's
# write-up: t2, ABC-2's write-up; t3, the build tab; tx and ty, the other
# space's write-up tab. With build as $1, it is ABC-122's build tab,
# abc-122-x, that is put away, and t1, its write-up, that is left with the
# rest.
close_left_the_rest() {
  local t left='t2 t3 tx ty' tab=ABC-122 what="ABC-122's write-up" asked=''
  [ "${1:-}" != build ] || left='t1 t2 tx ty' tab=abc-122-x what="ABC-122's build tab"
  for t in $left; do
    ! grep -Eq "^(wait|send|kill|keys|interrupt) $t( |\$)" "$TMP/hc-calls.log" ||
      fail "asked something of $t, which is not $what: $(cat "$TMP/hc-calls.log")"
  done
  # No line asked of the app, or none but the close: a here-string of no
  # lines still gives grep -v an empty one.
  asked=$(grep '^app do ' "$TMP/hc-calls.log")
  [ -z "$asked" ] || ! grep -vqxF "app do tab.close {\"id\":\"tb-$tab\"}" <<<"$asked" ||
    fail "asked the app to do more than close $what: $asked"
}

# Make the step $1, with the status $2 and what comes next $3, ABC-122's
# latest hand-off in demo, as `task close` reads it to pick the session it
# puts away. The row is put straight into the store, which a hand-off for
# another card makes first.
#   close_row <step> <status> [<next>]
close_row() {
  [ -f "$HOME/.config/ocnus/ocnus.db" ] ||
    printf 'step: define\nstatus: done\nnext: plan\nsummary: Done.\n' | "$E" task handoff demo ABC-9 >/dev/null ||
    fail "could not make the hand-off store"
  store_q "insert into handoffs (at, space, card, step, status, next)
    values ('$(date -u +%Y-%m-%dT%H:%M:%SZ)', 'demo', 'ABC-122', '$1', '$2', nullif('${3:-}', ''));" >/dev/null
}

# Fail unless the run $1 started `task close` for the card $2 of demo,
# detached, with no labels, so that neither the app nor `host` counts it as
# an agent: `task close demo <card> --write-up`, named ocnus-close-<card>,
# for its write-up session, which the flag keeps it to once the card's build
# phase has started; with research as $3, `task close demo <card>`, named
# ocnus-close-<card>, for a research card's session; or, with build as $3,
# `task close demo <card>`, named ocnus-close-build-<card>, for its build
# session. With a question's id as $4, as the close that parks a card is
# started, it is named after that question (close_name), and the command
# ends with --asked and that id.
#   close_started <run> <card> [research | build] [<the question's id>]
close_started() {
  local run=$1 card=$2 kind=${3:-} asked=${4:-} name want
  if [ "$kind" = build ]; then name=$(close_name "$card" build "$asked"); else name=$(close_name "$card" '' "$asked"); fi
  want=$(jq -cn --arg e "$REPO/cli/ocnus" --arg c "$card" --arg kind "$kind" --arg asked "$asked" \
    '[$e, "task", "close", "demo", $c] + (if $kind == "" then ["--write-up"] else [] end)
      + (if $asked == "" then [] else ["--asked", $asked] end)')
  [ "$(jq -c '.[(index("--") + 1):]' <<< "$run")" = "$want" ] ||
    fail "did not start $(jq -r '.[1:] | join(" ")' <<< "$want"): $run"
  jq -e --arg n "$name" '.[:index("--")] as $o
    | ($o | index("--bg")) and ($o | index("--no-parent")) and ($o | index("--rm"))
      and $o[($o | index("--name")) + 1] == $n and ($o | index("--label") | not) and ($o | index("--keep") | not)' \
    <<< "$run" >/dev/null || fail "task close for $card was not started detached, named $name and with no labels: $run"
}

# Once the build tab is open, `task start` starts `task close` for the
# card's write-up session, after the build tab, and says so, with the app
# open or closed, run in the write-up tab, as the write-up agent runs it.
case_task_start_puts_the_write_up_away() {
  task_demo api
  linear_answers "$(card_answer ABC-122 'Insert task here' feat)"
  write_up_tabs working
  local run out a given=()
  out=$(HC_TERMINAL_ID=t1 "$E" task start demo ABC-122 2>"$TMP/err") || fail "task start exited non-zero: $(cat "$TMP/err")"
  run=$(close_run ABC-122)
  [ -n "$run" ] || { fail "did not start task close for ABC-122: $(cat "$TMP/hc-runs.jsonl" 2>&1)"; return; }
  close_started "$run" ABC-122
  [ "$(grep -c '' "$TMP/hc-runs.jsonl")" = 1 ] || fail "started more than task close: $(cat "$TMP/hc-runs.jsonl")"
  case $out in
    *"agent     starting in the tab"*"write-up  ABC-122's write-up session is put away once its agent's turn ends"*"Opened task"*) ;;
    *) fail "did not say the write-up session is put away, after the build tab: $out" ;;
  esac
  ! grep -Eq '^(send|wait|kill) ' "$TMP/hc-calls.log" || fail "task start itself asked an agent something: $(hc_calls)"
  # With the app closed, the build tab is a run of its own, and comes first.
  rm -rf "$T" "$TMP/hc-runs.jsonl"; git -C "$API" worktree prune; git -C "$API" branch -q -D feat/abc-122-insert-task-here
  app_closed
  out=$(HC_TERMINAL_ID=t1 "$E" task start demo ABC-122 2>"$TMP/err") || fail "task start exited non-zero with the app closed: $(cat "$TMP/err")"
  [ "$(grep -c '' "$TMP/hc-runs.jsonl")" = 2 ] || { fail "expected the build tab, then task close: $(cat "$TMP/hc-runs.jsonl")"; return; }
  [ "$(sed -n 1p "$TMP/hc-runs.jsonl" | jq -r '.[-1]')" = 'ocnus task build demo ABC-122' ] ||
    fail "the build tab was not started first: $(cat "$TMP/hc-runs.jsonl")"
  close_started "$(sed -n 2p "$TMP/hc-runs.jsonl")" ABC-122
  # What herdr-core was given, run as it runs it, in a terminal of its own,
  # once the write-up agent's turn ends: /exit goes without that terminal's
  # identity, which hc would mark it with as a message, and the tab ends.
  while IFS= read -r a; do given+=("$a"); done < <(sed -n 2p "$TMP/hc-runs.jsonl" | jq -r '.[(index("--") + 1):][]')
  stub_sleep
  close_term t1 done after-wait; close_term t1 shell after-send
  : > "$TMP/hc-calls.log"; callers_afresh
  out=$(HC_TERMINAL_ID=c-$(close_name ABC-122) "${given[@]}" 2>&1) || fail "the close herdr-core was given exited non-zero: $out"
  [ "$(send_callers)" = 'send t1 -' ] ||
    fail "the close herdr-core was given sent /exit with the identity of its terminal: $(send_callers)"
  grep -qx 'kill t1' "$TMP/hc-calls.log" || fail "the close herdr-core was given did not end the write-up tab: $(hc_calls)"
}

# When `task start` stopped before it opened the build tab, for anything but
# a card it held, the write-up session stays open, and its agent is idle
# when the human runs `task start` again, once what stopped it is fixed, in
# any terminal: it starts the same `task close`.
case_task_start_later_puts_the_write_up_away() {
  task_demo api
  linear_answers "$(card_answer ABC-122 'Insert task here' feat)"
  write_up_tabs idle
  local run out
  out=$(unset HC_TERMINAL_ID; "$E" task start demo ABC-122 2>"$TMP/err") || fail "task start exited non-zero: $(cat "$TMP/err")"
  run=$(close_run ABC-122)
  [ -n "$run" ] || { fail "did not start task close for ABC-122: $(cat "$TMP/hc-runs.jsonl" 2>&1)"; return; }
  close_started "$run" ABC-122
  case $out in *"write-up  ABC-122's write-up session is put away"*) ;; *) fail "did not say so: $out" ;; esac
}

# A sub-issue's write-up session is its parent's, in the tab named after the
# parent. A card with no write-up tab open starts as it does today.
case_task_start_puts_the_parents_write_up_away() {
  task_demo api
  linear_answers "$(card_answer ABC-122 'Insert task here' feat ABC-100)"
  local out
  out=$("$E" task start demo ABC-122 2>"$TMP/err") || fail "task start exited non-zero: $(cat "$TMP/err")"
  [ ! -s "$TMP/hc-runs.jsonl" ] || [ -z "$(close_run ABC-100)$(close_run ABC-122)" ] ||
    fail "started task close with no write-up tab open: $(cat "$TMP/hc-runs.jsonl")"
  case $out in *write-up*) fail "spoke of a write-up session with none open: $out" ;; esac
  rm -rf "$T" "$TMP/hc-runs.jsonl"; git -C "$API" worktree prune; git -C "$API" branch -q -D feat/abc-122-insert-task-here
  core_terminals ABC-100:t1 ABC-2:t2
  herdr_tabs ABC-100:t1 ABC-2:t2
  close_term t1 working; close_term t2 done
  out=$("$E" task start demo ABC-122 2>"$TMP/err") || fail "task start exited non-zero: $(cat "$TMP/err")"
  close_started "$(close_run ABC-100)" ABC-100
  [ -z "$(close_run ABC-122)" ] || fail "started task close for ABC-122, which has no write-up tab"
  case $out in *"write-up  ABC-100's write-up session is put away once its agent's turn ends"*) ;; *) fail "did not say the parent's is put away: $out" ;; esac
  # Without a key, Linear names no parent, so it stays open.
  rm -rf "$T" "$TMP/hc-runs.jsonl"; git -C "$API" worktree prune; git -C "$API" branch -q -D feat/abc-122-insert-task-here
  unset LINEAR_API_KEY
  "$E" task start demo ABC-122 --type feat --title 'Insert task here' >/dev/null 2>"$TMP/err" ||
    fail "task start exited non-zero with no key: $(cat "$TMP/err")"
  [ -z "$(close_run ABC-100)" ] || fail "started task close for the parent with no key to name it"
}

# A card `task start` holds, because a card that blocks it is not done yet,
# waits in Linear, which holds all there is to know of it: nothing is made
# for it and no build tab is opened. Its write-up session is put away all the
# same, as it is once a build tab opens, and for a sub-issue the session of
# the card it was sliced from, since the watch opens a new build tab when it
# starts the card. It says so after it says the card is held, and that the
# watch starts the card; with the chain off, it says to start it yourself.
# Before this change the write-up session stayed open until `task start` was
# run again.
case_task_start_that_holds_puts_the_write_up_away() {
  task_demo api
  linear_answers "$(blocked_card_answer ABC-122 'Insert task here' feat Todo '{"ABC-121":"In Progress"}')"
  write_up_tabs working
  local run out
  out=$(HC_TERMINAL_ID=t1 "$E" task start demo ABC-122 2>&1) && fail "task start exited zero for a held card: $out"
  run=$(close_run ABC-122)
  [ -n "$run" ] || { fail "did not start task close for a held card: $(cat "$TMP/hc-runs.jsonl" 2>&1) $out"; return; }
  close_started "$run" ABC-122
  [ "$(grep -c '' "$TMP/hc-runs.jsonl")" = 1 ] || fail "started more than task close: $(cat "$TMP/hc-runs.jsonl")"
  case $out in
    *"ABC-122 is held: a card that blocks it is not done yet, so no task was made for it."*"  blocker   ABC-121, in In Progress, blocks ABC-122"*"ABC-122 stays in Todo. ocnus's watch starts it once the cards that block it are done."*"  write-up  ABC-122's write-up session is put away once its agent's turn ends"*) ;;
    *) fail "did not say the card is held, that the watch starts it, then that the write-up session is put away: $out" ;;
  esac
  case $out in *'Run this again'*) fail "still says to run task start again: $out" ;; esac
  [ ! -e "$T" ] || fail "made a tasks folder for a held card: $(ls -R "$T" 2>&1)"
  [ -z "$(git -C "$API" branch --list 'feat/*')" ] || fail "made a branch for a held card: $(git -C "$API" branch --list)"
  ! grep -q '^do tab\.new ' "$TMP/herdr-calls.log" 2>/dev/null || fail "opened a build tab for a held card: $(cat "$TMP/herdr-calls.log")"
  ! grep -Eq '^(send|wait|kill) ' "$TMP/hc-calls.log" || fail "task start itself asked an agent something: $(hc_calls)"
  [ "$(curl_count)" = 1 ] || fail "asked Linear $(curl_count) times, not once for the card: $(curl_calls)"
  [ -z "$(changes_sent)" ] || fail "asked Linear to change a held card: $(changes_sent)"
  ! grep -q '  start ' <<<"$("$E" task log demo ABC-122 2>/dev/null)" || fail "recorded a start for a held card"

  # A sub-issue was written up in the tab of the card it was sliced from.
  rm -f "$TMP/hc-runs.jsonl"
  core_terminals ABC-100:t1 ABC-2:t2
  herdr_tabs ABC-100:t1 ABC-2:t2
  close_term t1 working; close_term t2 done
  linear_answers "$(blocked_card_answer ABC-122 'Insert task here' feat Todo '' ABC-100 '{"ABC-90":"Todo"}')"
  out=$(HC_TERMINAL_ID=t1 "$E" task start demo ABC-122 2>&1) && fail "task start exited zero for a sub-issue whose parent is blocked: $out"
  close_started "$(close_run ABC-100)" ABC-100
  [ -z "$(close_run ABC-122)" ] || fail "started task close for ABC-122, which has no write-up tab"
  [ -z "$(close_run ABC-2)" ] || fail "started task close for another card's write-up"
  case $out in *"  write-up  ABC-100's write-up session is put away once its agent's turn ends"*) ;; *) fail "did not say the parent's write-up session is put away: $out" ;; esac

  # With the chain off, the watch will not start the card, and it says so.
  rm -f "$TMP/hc-runs.jsonl"
  "$E" chain off >/dev/null || fail "chain off exited non-zero"
  out=$(HC_TERMINAL_ID=t1 "$E" task start demo ABC-122 2>&1) && fail "task start exited zero for a held card with the chain off: $out"
  case $out in
    *"ABC-122 stays in Todo. The chain is off, so ocnus's watch will not start it"*'ocnus chain on'*) ;;
    *) fail "did not say the watch will not start the card with the chain off: $out" ;;
  esac
  close_started "$(close_run ABC-100)" ABC-100
}

# A task start that stops starts no `task close`, and asks no agent anything:
# before it makes the task, and after it has made it but could not open its
# tab.
case_task_start_that_stops_leaves_the_write_up_open() {
  task_demo api
  linear_answers "$(card_answer ABC-122 'Insert task here' feat)"
  write_up_tabs done
  git -C "$API" branch -q feat/abc-122-insert-task-here
  HC_TERMINAL_ID=t1 "$E" task start demo ABC-122 >/dev/null 2>"$TMP/err" && fail "task start exited zero with the branch there"
  [ -z "$(close_run ABC-122)" ] || fail "started task close when it stopped before making the task"
  git -C "$API" branch -q -D feat/abc-122-insert-task-here
  stand_in "$TMP/bin/herdr-app" <<EOF
#!/usr/bin/env bash
echo "\$*" >> "$TMP/herdr-calls.log"
[ "\$1" = status ] && echo '  "layout": "test",'
[ "\$1" = ls ] && cat "$TMP/herdr-ls.json"
[ "\$2" = tab.new ] && exit 1
exit 0
EOF
  HC_TERMINAL_ID=t1 "$E" task start demo ABC-122 >/dev/null 2>"$TMP/err" && fail "task start exited zero when the tab could not be opened"
  [ -d "$T/abc-122-insert-task-here/api" ] || fail "did not make the task"
  [ -z "$(close_run ABC-122)" ] || fail "started task close when the build tab did not open"
  ! grep -Eq '^(send|wait|kill) ' "$TMP/hc-calls.log" || fail "asked an agent something: $(hc_calls)"
  ! grep -q 'tab\.close' "$TMP/herdr-calls.log" || fail "closed a tab: $(cat "$TMP/herdr-calls.log")"
}

# With the app open, `task close` waits while the write-up agent's turn goes
# on, then ends the session with /exit, waits for its shell to come back,
# and only then closes the tab named after the card. Then it ends what is
# still labelled for that tab in herdr-core. Nothing else is touched, and no
# file on the machine changes.
case_task_close_waits_for_the_turn_then_exits() {
  close_demo working
  close_term t1 done after-wait
  close_term t1 shell after-send
  local before out
  before=$(machine_snapshot)
  out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-122 2>&1) || fail "task close exited non-zero: $out"
  [ "$(close_order)" = 'get t1 --json
wait t1
get t1 --json
send t1 /exit
get t1 --json
app do tab.close {"id":"tb-ABC-122"}
kill t1' ] || fail "did not wait for the turn, send /exit, wait for the shell, then close the tab: $(close_order)"
  close_left_the_rest
  [ "$(machine_snapshot)" = "$before" ] || fail "changed a file on the machine"
  case $out in *"ABC-122"*"/exit"*"closing ABC-122"*) ;; *) fail "did not say what it did: $out" ;; esac
}

# With the app closed, the write-up tab is its terminals in herdr-core. An
# agent whose turn has ended, as with a card task start held, gets /exit at
# once, with no wait, and its terminal is ended once its shell is back. The
# app is asked nothing.
case_task_close_ends_the_terminals_with_the_app_closed() {
  close_demo idle
  close_term t1 shell after-send
  app_closed
  local out
  out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-122 2>&1) || fail "task close exited non-zero: $out"
  [ "$(close_order)" = 'get t1 --json
send t1 /exit
get t1 --json
kill t1' ] || fail "did not send /exit at once, then end the terminal once its shell was back: $(close_order)"
  ! grep -q . <<<"$(grep -v '^status' "$TMP/herdr-calls.log")" || fail "asked the closed app something: $(cat "$TMP/herdr-calls.log")"
  close_left_the_rest
  case $out in *"ending t1 in herdr-core"*) ;; *) fail "did not say it ended t1: $out" ;; esac
}

# While the agent has not exited, nothing is ended: after /exit, it checks
# every second for 30 seconds, then leaves the tab open and says so. Each
# second it reads the screen too, and presses no key at a screen that is not
# Claude Code's exit dialog about background work: one hc cannot read, a
# permission prompt with the same footer, Claude Code's dialog that asks to
# background the session, and the exit dialog's text quoted in the
# transcript above an empty prompt box, with its status line or without. A
# program in the tab that reports no status is not ended either.
case_task_close_ends_nothing_while_the_agent_runs() {
  close_demo done
  local what out screen=$TMP/hc-read-t1.after-send.txt
  for what in 'a screen hc cannot read' 'a permission prompt' 'the dialog to background the session' \
    'the dialog quoted in the transcript' 'the dialog quoted above a prompt box alone'; do
    write_up_tabs done
    rm -f "$TMP/hc-read-t1.txt" "$TMP/sleep-calls.log"
    case $what in
      'a permission prompt')
        printf '%s\n' '⏺ Bash(rm -rf build)' '' '────────────────────────────────────────' ' Bash command' '' \
          '   rm -rf build' '' ' Do you want to proceed?' ' ❯ 1. Yes' '   2. No, and tell Claude what to do differently' '' \
          ' Enter to confirm · Esc to cancel' > "$screen" ;;
      'the dialog to background the session')
        printf '%s\n' '▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔' '  Background this session?' \
          '  It keeps running, and you can open it again from the agent view.' '' '  ❯ 1. Background and exit' '    2. Stay' '' \
          '  Enter to confirm · Esc to cancel' > "$screen" ;;
      'the dialog quoted in the transcript')
        exit_dialog_screen "$screen"
        printf '%s\n' '────────────────────────────────────────' '❯ ' '────────────────────────────────────────' \
          '  ? for shortcuts' >> "$screen" ;;
      'the dialog quoted above a prompt box alone')
        exit_dialog_screen "$screen"
        printf '%s\n' '────────────────────────────────────────' '❯ ' '────────────────────────────────────────' >> "$screen" ;;
      *) rm -f "$screen" ;;
    esac
    : > "$TMP/hc-calls.log"
    out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-122 2>&1) && fail "task close exited zero with the agent still running at $what: $out"
    [ "$(grep -c '^send t1 /exit$' "$TMP/hc-calls.log")" = 1 ] || fail "did not send /exit once at $what: $(hc_calls)"
    grep -qx 'read t1' "$TMP/hc-calls.log" || fail "did not read the screen at $what: $(hc_calls)"
    ! grep -q '^keys ' "$TMP/hc-calls.log" || fail "pressed a key at $what: $(hc_calls)"
    [ "$(sleeps)" = "$(printf '1 %.0s' $(seq 30) | sed 's/ $//')" ] || fail "did not check every second for 30 seconds at $what: $(sleeps)"
    ! grep -Eq '^(kill |app do )' "$TMP/hc-calls.log" || fail "ended something while the agent ran at $what: $(close_order)"
    case $out in *"t1 did not exit within 30 seconds of /exit, so it is left running"*) ;; *) fail "did not say the agent did not exit at $what: $out" ;; esac
  done
  : > "$TMP/hc-calls.log"
  close_term t1 program
  out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-122 2>&1) && fail "task close exited zero with a program in the tab: $out"
  ! grep -Eq '^(send |kill |app do )' "$TMP/hc-calls.log" || fail "ended a program that reports no status: $(close_order)"
  # With --detach, as the card list's Close runs it, it says why on its
  # error output, in its own words, for the card list to show, and neither
  # ends nor waits for anything, here or in herdr-core.
  : > "$TMP/hc-calls.log"
  local err
  err=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-122 --detach 2>&1 >/dev/null) &&
    fail "task close --detach exited zero with a program in the tab: $err"
  case $err in
    "ocnus: t1, in ABC-122's write-up tab, runs a program that reports no status"*'Nothing was changed.') ;;
    *) fail "task close --detach did not say why on its error output: $err" ;;
  esac
  ! grep -Eq '^(send |wait |kill |keys |interrupt |run |app do )' "$TMP/hc-calls.log" ||
    fail "asked something of a terminal or tab, or started something: $(hc_calls)"
}

# The line of hc-calls.log where the call $1, a whole line, first is, or
# nothing.
call_line() { grep -nxF -m 1 "$1" "$TMP/hc-calls.log" 2>/dev/null | cut -d: -f1; }

# When /exit leaves the agent at Claude Code's exit dialog, since background
# work still runs in its session, `task close` reads the screen, presses 1,
# Exit and stop tasks, once, says so, and closes the tab once the agent's
# shell is back, exiting 0. So it is for the dialog with three choices and
# with two, as with agent view off, from `task close`, as `task start` and
# `task handover` run it, and from `task close --detach`, as Close in the
# card list runs it. When hc refuses the key, it says hc's reason, and
# leaves the tab open. Before this change it pressed nothing, waited 30
# seconds, and left the tab open. So it is too where hc says the agent is
# working and that it started on /exit, as it does while background work
# runs and while the dialog is up, once the turn file says stop since the
# card's latest hand-off and no go since /exit; and where hc says idle and
# started while the turn file still says go from the second /exit is sent
# in, as from a turn that ended with no stop after its go, which stands for
# that second here by a time ahead of it: that go was there before /exit.
# Before LAB-570 each said the agent took /exit as a message, and left the
# tab open.
case_task_close_confirms_the_background_work_exit_dialog() {
  close_demo idle
  close_row new done define
  local flag dialog out sent pressed closed
  for dialog in three two 'started, after a stop' "started, at a go of /exit's second"; do
    for flag in '' --detach; do
      rm -rf "$HOME/.config/ocnus/turns"; rm -f "$TMP/hc-send-starts"
      write_up_tabs idle
      rm -f "$TMP/hc-read-t1.txt"
      close_term t1 idle after-send
      case $dialog in
        'started, after a stop')
          write_up_tabs working && close_term t1 working after-send && turn_at ABC-122 write-up stop t1 ;;
        started*) turn_at ABC-122 write-up go t1 -5 ;;
      esac
      [ "${dialog#started}" = "$dialog" ] || : > "$TMP/hc-send-starts"
      exit_dialog_screen "$TMP/hc-read-t1.after-send.txt" "$([ "$dialog" = two ] && echo two)"
      close_term t1 shell after-keys
      : > "$TMP/hc-calls.log"
      out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-122 $flag 2>&1) ||
        fail "task close $flag exited non-zero at the dialog with $dialog choices: $out"
      [ "$(grep -c '^keys ' "$TMP/hc-calls.log")" = 1 ] && [ -n "$(call_line 'keys t1 1')" ] ||
        fail "task close $flag did not press 1 once in t1 at the dialog with $dialog choices: $(hc_calls)"
      sent=$(call_line 'send t1 /exit') pressed=$(call_line 'keys t1 1')
      closed=$(call_line 'app do tab.close {"id":"tb-ABC-122"}')
      [ -n "$sent" ] && [ -n "$pressed" ] && [ -n "$closed" ] && [ "$sent" -lt "$pressed" ] && [ "$pressed" -lt "$closed" ] ||
        fail "task close $flag did not send /exit, press 1, then close the tab, at the dialog with $dialog choices: $(hc_calls)"
      grep -qxF '  agent     t1 asks to confirm the exit, as background work still runs there: chose Exit and stop tasks' <<< "$out" ||
        fail "task close $flag did not say it chose Exit and stop tasks at the dialog with $dialog choices: $out"
      close_left_the_rest
    done
  done
  # hc refuses the key.
  rm -rf "$HOME/.config/ocnus/turns"; rm -f "$TMP/hc-send-starts"
  write_up_tabs idle
  rm -f "$TMP/hc-read-t1.txt" "$TMP/hc-get-t1.after-keys.json"
  close_term t1 idle after-send
  exit_dialog_screen "$TMP/hc-read-t1.after-send.txt"
  : > "$TMP/hc-keys-fails"; : > "$TMP/hc-calls.log"
  out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-122 2>&1) && fail "task close exited zero when hc refused the key: $out"
  grep -qxF '  agent     could not press 1 in t1 (the terminal did not take the keys), so it is left running' <<< "$out" ||
    fail "task close did not say hc's reason for refusing the key: $out"
  ! grep -Eq '^(kill |app do )' "$TMP/hc-calls.log" || fail "task close ended something hc did not take the key in: $(close_order)"
}

# A Claude Code agent that is idle in the card's tab but reports no status
# to Herdr, its claude carrying the card's turn hooks for the phase and its
# turn file saying start or stop, written from that terminal since the
# card's latest hand-off, is put away as one whose agent reports idle: with
# --detach, as the card list's Close runs it, it gets /exit at once, and the
# tab closes once its shell is back. So it is in the write-up tab, and in
# the task's tab for the build session. Before this change Close refused it,
# as a program that reports no status.
case_task_close_puts_away_an_idle_agent_that_reports_no_status() {
  close_demo idle
  close_row define needs-human
  close_term t1 claude:ABC-122:write-up; close_term t1 shell after-send
  turn_at ABC-122 write-up start t1
  local out
  : > "$TMP/hc-calls.log"; rm -f "$TMP/hc-runs.jsonl"
  out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-122 --detach 2>&1) || fail "task close --detach exited non-zero for the write-up agent: $out"
  [ "$(close_order)" = 'get t1 --json
send t1 /exit
get t1 --json
app do tab.close {"id":"tb-ABC-122"}
kill t1' ] || fail "did not send /exit at once, wait for the shell, then close the write-up tab: $(close_order)"
  [ ! -s "$TMP/hc-runs.jsonl" ] || fail "left the agent to a close in herdr-core: $(cat "$TMP/hc-runs.jsonl")"
  close_left_the_rest
  case $out in *"Put away ABC-122's write-up session") ;; *) fail "did not put the write-up session away: $out" ;; esac
  # The build session, in the task's tab.
  close_row build failed
  write_up_tabs idle
  close_term t3 claude:ABC-122:build; close_term t3 shell after-send
  turn_at ABC-122 build stop t3
  : > "$TMP/hc-calls.log"
  out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-122 --detach 2>&1) || fail "task close --detach exited non-zero for the build agent: $out"
  [ "$(close_order t3)" = 'get t3 --json
send t3 /exit
get t3 --json
app do tab.close {"id":"tb-abc-122-x"}
kill t3' ] || fail "did not send /exit at once, wait for the shell, then close the task's tab: $(close_order t3)"
  [ ! -s "$TMP/hc-runs.jsonl" ] || fail "left the build agent to a close in herdr-core: $(cat "$TMP/hc-runs.jsonl")"
  close_left_the_rest build
}

# A program in the card's tab that reports no status and is not the card's
# own agent at rest is never ended: Close refuses it, as a program that
# reports no status, and sends, waits for, ends and closes nothing. That is a
# program whose arguments lack the card's turn hooks, as an editor or a
# command the human runs in the tab, whatever the turn file says; a claude
# given another card's turn hooks, or those of the card's other phase; and
# the card's own claude whose turn file says go, as in a turn, says start
# from another terminal, or says stop from before the card's latest
# hand-off.
case_task_close_leaves_alone_what_is_not_the_cards_resting_agent() {
  close_demo idle
  close_row define needs-human
  store_q "update handoffs set at = strftime('%Y-%m-%dT%H:%M:%SZ', 'now', '-300 seconds') where card = 'ABC-122';" >/dev/null
  local what err
  for what in 'a program without the hooks' "another card's hooks" "the other phase's hooks" 'a turn going on' \
      "another terminal's start" 'a stop before the hand-off'; do
    rm -rf "$HOME/.config/ocnus/turns"
    close_term t1 claude:ABC-122:write-up
    case $what in
      'a program without the hooks') close_term t1 program && turn_at ABC-122 write-up stop t1 ;;
      "another card's hooks")
        close_term t1 claude:ABC-2:write-up && turn_at ABC-122 write-up start t1 && turn_at ABC-2 write-up start t1
        ;;
      "the other phase's hooks")
        close_term t1 claude:ABC-122:build && turn_at ABC-122 write-up start t1 && turn_at ABC-122 build start t1
        ;;
      'a turn going on') turn_at ABC-122 write-up go t1 ;;
      "another terminal's start") turn_at ABC-122 write-up start t2 ;;
      'a stop before the hand-off') turn_at ABC-122 write-up stop t1 400 ;;
    esac
    : > "$TMP/hc-calls.log"; rm -f "$TMP/hc-runs.jsonl"
    err=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-122 --detach 2>&1 >/dev/null) &&
      fail "task close --detach exited zero ($what): $err"
    case $err in
      "ocnus: t1, in ABC-122's write-up tab, runs a program that reports no status"*'Nothing was changed.') ;;
      *) fail "task close --detach did not refuse it as a program that reports no status ($what): $err" ;;
    esac
    ! grep -Eq '^(send |wait |kill |keys |interrupt |run |app do )' "$TMP/hc-calls.log" ||
      fail "asked something of a terminal or tab, or started something ($what): $(hc_calls)"
  done
}

# Run from an agent's terminal outside the card's tab, such as a Brainstorm
# chat's, t6, `task close` sends /exit without that terminal's identity,
# HC_TERMINAL_ID, which hc would mark it with as a message from t6, so that
# Claude Code reads it as the command. Then the tab closes. Its other calls
# to hc still carry t6. With --detach too. Before this change, /exit carried
# t6.
case_task_close_sends_exit_bare_from_an_agents_terminal() {
  close_demo idle
  local flag out others
  for flag in '' --detach; do
    write_up_tabs idle
    close_term t1 shell after-send
    : > "$TMP/hc-calls.log"; callers_afresh
    out=$(HC_TERMINAL_ID=t6 "$E" task close demo ABC-122 $flag 2>&1) || fail "task close $flag exited non-zero: $out"
    [ "$(send_callers)" = 'send t1 -' ] ||
      fail "task close $flag sent /exit with the identity of the terminal it ran in: $(send_callers)"
    others=$(hc_callers | grep -v '^send ') || true
    [ -n "$others" ] && ! grep -vq ' t6$' <<< "$others" ||
      fail "task close $flag ran another hc call without the identity of the terminal it ran in: $others"
    [ "$(close_order)" = 'get t1 --json
send t1 /exit
get t1 --json
app do tab.close {"id":"tb-ABC-122"}
kill t1' ] || fail "task close $flag did not send /exit, wait for the shell, then close the tab: $(close_order)"
    close_left_the_rest
  done
}

# When the agent begins a turn on /exit, as one does that takes it as a
# message and not as the command, its turn hooks write go from its terminal,
# and `task close` says so at once, with no checks for 30 seconds, no key
# pressed, ends nothing and leaves the tab open: for an agent hc says is
# idle, whose turn file said start before /exit, and for one hc says is
# working whose turn file said stop, as one whose ended turn left a shell
# running. A session with no turn file, as one started before the hooks,
# is told by hc saying it started on /exit, at once too. When hc refuses
# /exit, it says hc's reason, and ends nothing either. With --detach too.
case_task_close_says_at_once_when_exit_is_not_read_as_the_command() {
  close_demo idle
  close_row new done define
  local flag out hc
  for flag in '' --detach; do
    for hc in idle working 'no turn file'; do
      rm -rf "$HOME/.config/ocnus/turns"; mkdir -p "$HOME/.config/ocnus/turns/demo"
      rm -f "$TMP/hc-send-turn-t1"
      case $hc in
        idle) close_term t1 idle && turn_at ABC-122 write-up start t1 60 ;;
        working) close_term t1 working && turn_at ABC-122 write-up stop t1 ;;
        *) close_term t1 idle ;;
      esac
      [ "$hc" = 'no turn file' ] || printf '%s' "$(turn_file demo ABC-122 write-up)" > "$TMP/hc-send-turn-t1"
      rm -f "$TMP/hc-send-fails" "$TMP/sleep-calls.log"; : > "$TMP/hc-send-starts"; : > "$TMP/hc-calls.log"
      out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-122 $flag 2>&1) &&
        fail "task close $flag exited zero when the agent took /exit as a message (hc $hc): $out"
      [ "$(grep -c '^send t1 /exit$' "$TMP/hc-calls.log")" = 1 ] || fail "task close $flag did not send /exit once (hc $hc): $(hc_calls)"
      [ -z "$(sleeps)" ] || fail "task close $flag waited for an agent that took /exit as a message (hc $hc): $(sleeps)"
      ! grep -Eq '^(kill |keys |app do )' "$TMP/hc-calls.log" ||
        fail "task close $flag pressed a key or ended something while the agent ran (hc $hc): $(hc_calls)"
      case $out in
        *"t1 took /exit as a message, not as the command, and began a turn on it, so it is left running"*"left ABC-122's write-up tab open"*) ;;
        *) fail "task close $flag did not say at once that the agent took /exit as a message (hc $hc): $out" ;;
      esac
    done
    close_term t1 idle
    rm -f "$TMP/hc-send-turn-t1" "$TMP/hc-send-starts" "$TMP/sleep-calls.log"; : > "$TMP/hc-send-fails"; : > "$TMP/hc-calls.log"
    out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-122 $flag 2>&1) && fail "task close $flag exited zero when hc refused /exit: $out"
    [ -z "$(sleeps)" ] || fail "task close $flag waited for an agent hc did not send /exit to: $(sleeps)"
    ! grep -Eq '^(kill |app do )' "$TMP/hc-calls.log" || fail "task close $flag ended something hc did not send /exit to: $(close_order)"
    case $out in
      *"could not send /exit to t1 (the terminal did not take the text), so it is left running"*"left ABC-122's write-up tab open"*) ;;
      *) fail "task close $flag did not say hc's reason for refusing /exit: $out" ;;
    esac
  done
}

# With --detach, as the card list's Close runs it, an agent whose turn has
# ended is put away at once, in the same run: /exit, then its shell, then
# the tab named after the card closes, with nothing started in herdr-core,
# so that what goes wrong comes back to the card list. Nothing else changes:
# only ABC-122's write-up is touched, Linear is asked nothing, the store's
# rows are as they were, and a research card that has not ended keeps its
# task.
case_task_close_detach_puts_an_ended_turn_away_at_once() {
  research_demo api
  "$E" task new demo ABC-1 >/dev/null 2>&1 || fail "task new exited non-zero for a research card"
  [ -f "$RT/api/.git" ] || { fail "task new made no task: $(ls -A "$T" 2>&1)"; return; }
  printf 'step: plan\nstatus: failed\nreason: the human closed the card\n' | "$E" task handoff demo ABC-122 >/dev/null ||
    fail "could not record a hand-off for ABC-122"
  stub_sleep
  # The tabs write_up_tabs opens, and ABC-1's, t4, whose agent is idle.
  core_terminals ABC-122:t1 ABC-2:t2 abc-122-x:t3 ABC-1:t4
  herdr_tabs ABC-122:t1 ABC-2:t2 abc-122-x:t3 ABC-1:t4
  close_term t1 idle; close_term t2 done; close_term t3 working; close_term t4 idle
  close_term t1 shell after-send; close_term t4 shell after-send
  app_in_hc_log
  local rows out
  rows=$(store_q 'select * from handoffs order by id')
  : > "$TMP/hc-calls.log"; rm -f "$TMP/curl-calls.log"
  out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-122 --detach 2>&1) || fail "task close --detach exited non-zero: $out"
  [ "$(close_order)" = 'get t1 --json
send t1 /exit
get t1 --json
app do tab.close {"id":"tb-ABC-122"}
kill t1' ] || fail "did not send /exit at once, wait for the shell, then close the tab: $(close_order)"
  ! grep -Eq '^(wait|run) ' "$TMP/hc-calls.log" || fail "waited, or started something in herdr-core: $(hc_calls)"
  ! grep -Eq '^(wait|send|kill) t4' "$TMP/hc-calls.log" || fail "asked something of ABC-1's tab: $(hc_calls)"
  close_left_the_rest
  case $out in *"/exit"*"closing ABC-122"*"Put away ABC-122's write-up session") ;; *) fail "did not say what it did: $out" ;; esac
  [ "$(curl_count)" = 0 ] || fail "asked Linear something: $(curl_calls)"
  [ "$(store_q 'select * from handoffs order by id')" = "$rows" ] || fail "the store's rows changed: $(store_q 'select * from handoffs')"
  # A research card that has not ended keeps its task.
  : > "$TMP/hc-calls.log"
  out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-1 --detach 2>&1) || fail "task close --detach exited non-zero for a research card: $out"
  grep -qxF 'app do tab.close {"id":"tb-ABC-1"}' "$TMP/hc-calls.log" || fail "did not close the research card's tab: $(hc_calls)"
  [ -f "$RT/api/.git" ] || fail "threw away the task of a research card that has not ended: $out"
  [ "$(curl_count)" = 0 ] || fail "asked Linear something for the research card: $(curl_calls)"
}

# With --detach, an agent whose turn goes on is never ended, nor waited for
# in the run: herdr-core is given the wait, as `task start` gives it, in one
# hc run named ocnus-close-abc-122 that runs `task close demo ABC-122
# --write-up`, detached, with no labels, and the run exits 0 having sent
# nothing and ended nothing. A second press, while that close waits, says so
# and starts nothing more. When herdr-core cannot start it, the run fails,
# saying why, and the tab stays.
case_task_close_detach_hands_a_turn_that_goes_on_to_herdr_core() {
  close_demo working
  local out run
  out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-122 --detach 2>&1) || fail "task close --detach exited non-zero: $out"
  [ "$(grep -c '' "$TMP/hc-runs.jsonl" 2>/dev/null)" = 1 ] || { fail "did not start one thing in herdr-core: $(cat "$TMP/hc-runs.jsonl" 2>&1)"; return; }
  run=$(close_run ABC-122)
  [ -n "$run" ] || { fail "did not start task close for ABC-122: $(cat "$TMP/hc-runs.jsonl")"; return; }
  close_started "$run" ABC-122
  ! grep -Eq '^(send|wait|kill|keys|interrupt) |^app do ' "$TMP/hc-calls.log" || fail "ended or waited for something: $(hc_calls)"
  case $out in *"ABC-122's write-up session is put away once its agent's turn ends"*) ;; *) fail "did not say herdr-core waits for the turn: $out" ;; esac
  # A second press, while that close waits.
  close_waits ABC-122
  : > "$TMP/hc-calls.log"
  out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-122 --detach 2>&1) || fail "a second task close --detach exited non-zero: $out"
  case $out in *"ABC-122's write-up session is already waiting to be put away"*) ;; *) fail "did not say a close is already waiting: $out" ;; esac
  [ "$(grep -c '' "$TMP/hc-runs.jsonl")" = 1 ] || fail "started something more: $(cat "$TMP/hc-runs.jsonl")"
  ! grep -Eq '^(send|wait|kill) |^app do ' "$TMP/hc-calls.log" || fail "ended or waited for something at the second press: $(hc_calls)"
  # herdr-core cannot start it.
  close_ends ABC-122
  : > "$TMP/hc-live-ocnus-close-abc-122"
  out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-122 --detach 2>&1 >/dev/null) &&
    fail "task close --detach exited zero when herdr-core could not start the close: $out"
  case $out in "ocnus: ABC-122's write-up session stays open: herdr-core could not start what puts it away"*) ;; *) fail "did not say why on its error output: $out" ;; esac
  ! grep -Eq '^(send|wait|kill) |^app do ' "$TMP/hc-calls.log" || fail "ended or waited for something when herdr-core could not start the close: $(hc_calls)"
}

# With --detach, as the card list's Close and the web page's run it, a card
# another machine holds in Linear is that machine's: task close asks Linear
# who holds it, as task resume does, and stops, saying which machine holds
# it, before it asks anything of a terminal or a tab, so that its session
# here is left as it is and nothing is recorded. A card another machine has
# taken from here since is recorded as handed over, and nothing of it here
# is put away either.
case_task_close_detach_stops_at_a_card_another_machine_holds() {
  close_demo idle
  close_term t1 shell after-send
  local out rows
  close_row build needs-human
  held_by_b ABC-122
  rows=$(store_q 'select * from handoffs order by id')
  out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-122 --detach 2>&1) &&
    fail "task close --detach exited zero for a card mac-b holds: $out"
  case $out in *"$(held_says ABC-122) Nothing was closed.") ;; *) fail "did not say mac-b holds the card: $out" ;; esac
  ! grep -Eq '^(get|send|wait|kill|keys|interrupt|run) |^app do ' "$TMP/hc-calls.log" ||
    fail "asked something of a terminal or a tab for a card mac-b holds: $(hc_calls)"
  [ "$(store_q 'select * from handoffs order by id')" = "$rows" ] || fail "the store's rows changed: $(store_q 'select * from handoffs')"
  taken_by_b ABC-122
  out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-122 --detach 2>&1) &&
    fail "task close --detach exited zero for a card mac-b took: $out"
  case $out in *"$(taken_says ABC-122) Nothing was closed.") ;; *) fail "did not say mac-b took the card: $out" ;; esac
  taken_recorded ABC-122
  ! grep -Eq '^(get|send|wait|kill|keys|interrupt|run) |^app do ' "$TMP/hc-calls.log" ||
    fail "asked something of a terminal or a tab for a card mac-b took: $(hc_calls)"
}

# Run in the write-up tab itself, it would wait on its own turn: it refuses,
# and changes nothing. With no write-up tab open, there is nothing to do.
# Once the card is in its build phase, the tab it would close is its build
# tab: run there, as by the card's build agent, it refuses the same way. With
# no build tab open, there is nothing to do, and the card's write-up tab,
# still open, is left as it is, for --write-up. Before this change, a card
# in its build phase had its write-up tab closed.
case_task_close_refuses_its_own_tab() {
  close_demo done
  close_term t1 shell after-send
  local before out
  before=$(machine_snapshot)
  out=$(HC_TERMINAL_ID=t1 "$E" task close demo ABC-122 2>&1) && fail "task close exited zero in the write-up tab: $out"
  case $out in *"ABC-122"*"write-up tab"*) ;; *) fail "did not say why: $out" ;; esac
  ! grep -Eq '^(wait|send|kill) |^app do ' "$TMP/hc-calls.log" || fail "did something: $(close_order)"
  [ "$(machine_snapshot)" = "$before" ] || fail "changed a file on the machine"
  out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-9 2>&1) || fail "task close exited non-zero with no write-up tab: $out"
  case $out in *"ABC-9"*) ;; *) fail "did not say there is no write-up tab of ABC-9: $out" ;; esac
  out=$("$E" task close demo 2>&1) && fail "task close exited zero with no card"
  out=$("$E" task close demo abc 2>&1) && fail "task close exited zero for a bad card"
  # In its build phase, in its build tab.
  close_row build failed
  before=$(machine_snapshot)
  : > "$TMP/hc-calls.log"
  out=$(HC_TERMINAL_ID=t3 "$E" task close demo ABC-122 2>&1) && fail "task close exited zero in the build tab: $out"
  case $out in
    *"this runs in ABC-122's build tab, in t3, so it would wait on its own turn."*'Nothing was changed.') ;;
    *) fail "did not say why, run in the build tab: $out" ;;
  esac
  ! grep -Eq '^(wait|send|kill) |^app do ' "$TMP/hc-calls.log" || fail "did something, run in the build tab: $(hc_calls)"
  # With no build tab open.
  core_terminals ABC-122:t1 ABC-2:t2
  herdr_tabs ABC-122:t1 ABC-2:t2
  : > "$TMP/hc-calls.log"
  out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-122 2>&1) || fail "task close exited non-zero with no build tab: $out"
  case $out in
    "Nothing to put away: no build tab of ABC-122's, named abc-122 or starting with abc-122-, is open in the space for 'demo'") ;;
    *) fail "did not say there is no build tab of ABC-122's: $out" ;;
  esac
  ! grep -Eq '^(wait|send|kill) |^app do ' "$TMP/hc-calls.log" || fail "did something with no build tab open: $(hc_calls)"
  [ "$(machine_snapshot)" = "$before" ] || fail "changed a file on the machine for a card in its build phase"
}

# A card in its build phase, as its latest hand-off says, here a build step
# that failed, has its build session put away. With --detach, as the card
# list's Close runs it on the card's row, a build agent whose turn has ended
# is put away at once, in the same run, with nothing started in herdr-core:
# `task close` ends the build agent in its task's tab with /exit, waits for
# its shell, then closes that tab, the one named after the task's folder,
# and ends what is still labelled for it in herdr-core. Nothing else changes:
# the task's folder, its worktree and its branch stay, for `task finish` or
# the human, no file on the machine changes, the card's write-up tab, still
# open here, and the other tabs are asked nothing, Linear is asked nothing,
# and the store's rows are as they were. A build agent that has not exited
# once /exit is sent keeps its tab: the run fails, saying so on its error
# output and naming the tab, for the card list to show. `task close` alone
# does the same: with the app closed, the build tab is its terminals in
# herdr-core, and the app is asked nothing. Before this change `task close`
# looked only for the tab named after the card.
case_task_close_puts_the_build_session_away() {
  task_demo api
  linear_answers "$(card_answer ABC-122 X feat)"
  "$E" task start demo ABC-122 >/dev/null 2>"$TMP/err" || { fail "task start exited non-zero: $(cat "$TMP/err")"; return; }
  [ -f "$T/abc-122-x/api/.git" ] || { fail "task start made no task: $(ls -A "$T" 2>&1)"; return; }
  printf 'step: build\nstatus: failed\nreason: the tests cannot be made to pass\n' | "$E" task handoff demo ABC-122 >/dev/null ||
    fail "could not record that ABC-122's build step failed"
  stub_sleep
  # The write-up agent's turn has ended too, so that a `task close` that
  # took its tab would end it, and fail here, rather than wait on it.
  write_up_tabs idle
  close_term t3 idle; close_term t3 shell after-send
  app_in_hc_log
  local rows before out
  rows=$(store_q 'select * from handoffs order by id')
  before=$(machine_snapshot)
  : > "$TMP/hc-calls.log"; rm -f "$TMP/curl-calls.log" "$TMP/hc-runs.jsonl"
  out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-122 --detach 2>&1) || fail "task close --detach exited non-zero: $out"
  [ "$(close_order t3)" = 'get t3 --json
send t3 /exit
get t3 --json
app do tab.close {"id":"tb-abc-122-x"}
kill t3' ] || fail "did not send /exit to the build agent at once, wait for its shell, then close the task's tab: $(close_order t3)"
  ! grep -Eq '^(wait|run) ' "$TMP/hc-calls.log" && [ ! -s "$TMP/hc-runs.jsonl" ] ||
    fail "waited, or started something in herdr-core, for a turn that has ended: $(hc_calls)"
  close_left_the_rest build
  case $out in
    *"Putting away ABC-122's build session"*"/exit"*"closing abc-122-x"*"Put away ABC-122's build session") ;;
    *) fail "did not say what it did: $out" ;;
  esac
  case $out in *Throwing*) fail "threw the task away: $out" ;; esac
  [ "$(machine_snapshot)" = "$before" ] || fail "changed a file on the machine"
  [ -d "$T/abc-122-x" ] && [ -f "$T/abc-122-x/api/.git" ] || fail "removed the task's folder or its worktree: $(ls -A "$T" 2>&1)"
  [ "$(worktrees_of "$API")" = 2 ] || fail "removed the task's worktree: $(git -C "$API" worktree list)"
  [ "$(branch_of "$T/abc-122-x/api")" = feat/abc-122-x ] && has_branch "$API" feat/abc-122-x ||
    fail "the task's branch is gone, or its worktree is off it: $(git -C "$API" branch --list)"
  [ "$(curl_count)" = 0 ] || fail "asked Linear something: $(curl_calls)"
  [ "$(store_q 'select * from handoffs order by id')" = "$rows" ] || fail "the store's rows changed: $(store_q 'select * from handoffs')"
  # A build agent that has not exited once /exit is sent: the tab stays.
  write_up_tabs idle
  close_term t3 idle; close_term t3 working after-send
  : > "$TMP/hc-calls.log"
  out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-122 --detach 2>&1 >/dev/null) &&
    fail "task close --detach exited zero with the build agent still running: $out"
  case $out in
    "ocnus: left ABC-122's build tab open, since what runs there has not ended. Close the tab abc-122-x yourself once it has.") ;;
    *) fail "task close --detach did not say on its error output that the build tab is left open: $out" ;;
  esac
  ! grep -Eq '^(kill|run) |^app do ' "$TMP/hc-calls.log" ||
    fail "closed the tab, ended a terminal or started something with the build agent still running: $(hc_calls)"
  # With the app closed: /exit at once, then its terminal is ended.
  write_up_tabs idle
  close_term t3 done; close_term t3 shell after-send
  app_closed
  : > "$TMP/hc-calls.log"; : > "$TMP/herdr-calls.log"
  out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-122 2>&1) || fail "task close exited non-zero with the app closed: $out"
  [ "$(close_order t3)" = 'get t3 --json
send t3 /exit
get t3 --json
kill t3' ] || fail "with the app closed, did not send /exit, then end the build tab's terminal once its shell was back: $(close_order t3)"
  ! grep -q . <<<"$(grep -v '^status' "$TMP/herdr-calls.log")" || fail "asked the closed app something: $(cat "$TMP/herdr-calls.log")"
  close_left_the_rest build
  [ "$(machine_snapshot)" = "$before" ] || fail "changed a file on the machine with the app closed"
}

# Once `task start` has opened a card's build tab and recorded the start, the
# card's latest hand-off is of its build phase, and `task close` alone would
# put its build session away. With --write-up, as `task start` runs it
# (start_close), it keeps to the card's write-up session: only the tab named
# after the card is put away, and the build tab, whose agent works, is asked
# nothing. Before this change `task close` took no --write-up.
case_task_close_write_up_leaves_the_build_tab() {
  close_demo idle
  close_term t1 shell after-send
  close_row start done refresh
  : > "$TMP/hc-calls.log"
  local out
  out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-122 --write-up 2>&1) || fail "task close --write-up exited non-zero: $out"
  [ "$(close_order)" = 'get t1 --json
send t1 /exit
get t1 --json
app do tab.close {"id":"tb-ABC-122"}
kill t1' ] || fail "did not send /exit to the write-up agent, wait for its shell, then close the write-up tab: $(close_order)"
  close_left_the_rest
  case $out in
    *"Putting away ABC-122's write-up session"*"closing ABC-122"*"Put away ABC-122's write-up session") ;;
    *) fail "did not say it put the write-up session away: $out" ;;
  esac
  # An option it does not know is refused with its usage, which names both,
  # and --task in a form of its own.
  out=$("$E" task close demo ABC-122 --build 2>&1) && fail "task close took an option it does not know: $out"
  case $out in *'usage: ocnus task close <space> <card> [--write-up] [--detach], or: ocnus task close <space> <card> --task'*) ;; *) fail "did not give its usage: $out" ;; esac
}

# `task close` picks the session by the card's latest hand-off, as `task log`
# picks the tab it looks for the card's agent in: at new, define, plan,
# breakdown, research and quick, the steps of the write-up phase and the two
# in its place, it is the tab named after the card, and at any later step,
# from start on, the build tab. With no hand-off recorded it is the write-up
# tab. Only that one is put away each time, and nothing is asked of the
# other. Before this change it was the write-up tab at every step.
case_task_close_picks_the_session_by_the_cards_step() {
  close_demo idle
  local step out
  for step in '' new define plan breakdown research quick start refresh build review pr; do
    case $step in
      '') ;;
      new) close_row new done define ;;
      start) close_row start done refresh ;;
      *) close_row "$step" failed ;;
    esac
    write_up_tabs idle
    close_term t3 idle; close_term t1 shell after-send; close_term t3 shell after-send
    : > "$TMP/hc-calls.log"
    out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-122 2>&1) ||
      fail "task close exited non-zero with ${step:-no hand-off} latest: $out"
    case $step in
      start | refresh | build | review | pr)
        grep -qxF 'send t3 /exit' "$TMP/hc-calls.log" && grep -qxF 'app do tab.close {"id":"tb-abc-122-x"}' "$TMP/hc-calls.log" ||
          fail "with $step latest, did not put the build session away: $(close_order t3)"
        close_left_the_rest build
        case $out in *"Put away ABC-122's build session") ;; *) fail "with $step latest, did not say it put the build session away: $out" ;; esac
        ;;
      *)
        grep -qxF 'send t1 /exit' "$TMP/hc-calls.log" && grep -qxF 'app do tab.close {"id":"tb-ABC-122"}' "$TMP/hc-calls.log" ||
          fail "with ${step:-no hand-off} latest, did not put the write-up session away: $(close_order)"
        close_left_the_rest
        case $out in *"Put away ABC-122's write-up session") ;; *) fail "with ${step:-no hand-off} latest, did not say it put the write-up session away: $out" ;; esac
        ;;
    esac
  done
}

# Once the human has closed a card as done during its write-up, its latest
# hand-off is that end, done with merged next at define, plan or breakdown,
# and `task handoff` starts `task close --write-up` for it, as for a research
# card's end. Those steps are write-up steps, so `task close` puts away the
# tab named after the card, with --write-up or without: it ends the
# write-up agent with /exit, waits for its shell and closes that tab, and
# asks nothing of the build tab or the other tabs. It throws away no task,
# as it does only for a research card that has ended: a folder of the
# card's under the space's tasks is left as it was, and nothing on the
# machine changes.
case_task_close_puts_a_closed_write_up_away() {
  close_demo idle
  local step pin out before
  close_row new done define
  mkdir -p "$P/demo/tasks/abc-122-x" && echo notes > "$P/demo/tasks/abc-122-x/notes.txt"
  for step in define plan breakdown; do
    close_row "$step" done merged
    for pin in '' --write-up; do
      write_up_tabs idle
      close_term t3 idle; close_term t1 shell after-send; close_term t3 shell after-send
      before=$(machine_snapshot)
      : > "$TMP/hc-calls.log"
      out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-122 $pin 2>&1) ||
        fail "task close $pin exited non-zero after a closed $step end: $out"
      [ "$(close_order)" = 'get t1 --json
send t1 /exit
get t1 --json
app do tab.close {"id":"tb-ABC-122"}
kill t1' ] || fail "after a closed $step end, task close $pin did not send /exit, wait for the shell, then close the write-up tab: $(close_order)"
      close_left_the_rest
      case $out in
        *"Putting away ABC-122's write-up session"*"Put away ABC-122's write-up session") ;;
        *) fail "after a closed $step end, task close $pin did not say it put the write-up session away: $out" ;;
      esac
      case $out in *Throwing*) fail "after a closed $step end, task close $pin threw a task away: $out" ;; esac
      [ "$(machine_snapshot)" = "$before" ] || fail "after a closed $step end, task close $pin changed a file on the machine"
    done
  done
  [ "$(cat "$P/demo/tasks/abc-122-x/notes.txt" 2>&1)" = notes ] || fail "the card's folder under tasks is gone"
}

# With --detach, as the card list's Close runs it on the row of a card in
# its build phase, a build agent whose turn goes on is never ended, nor
# waited for in the run: herdr-core is given the wait, in one hc run that
# runs `task close demo ABC-122`, detached, with no labels. It is named
# ocnus-close-build-abc-122, so that it does not clash with the
# ocnus-close-abc-122 that `task start` started for the card's write-up
# session, which still waits here. A second press, while that close waits,
# says so and starts nothing more. The command herdr-core was given, run as
# herdr-core runs it, in a terminal of its own, waits for the build agent's
# turn to end, then sends /exit, waits for its shell and closes the build
# tab, and asks nothing of the write-up tab. A program in the build tab that
# reports no status stops Close: it says why on its error output, in its
# own words, naming the tab, for the card list to show, and neither ends nor
# starts anything. Before this change it found no tab to put away.
case_task_close_detach_hands_a_build_agents_turn_to_herdr_core() {
  close_demo idle
  close_row start done refresh
  close_waits ABC-122
  : > "$TMP/hc-calls.log"
  local out run err a given=()
  out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-122 --detach 2>&1) || fail "task close --detach exited non-zero: $out"
  [ "$(grep -c '' "$TMP/hc-runs.jsonl" 2>/dev/null)" = 1 ] || { fail "did not start one thing in herdr-core: $(cat "$TMP/hc-runs.jsonl" 2>&1) $out"; return; }
  run=$(close_run ABC-122 build)
  [ -n "$run" ] || { fail "did not start task close for ABC-122's build session: $(cat "$TMP/hc-runs.jsonl")"; return; }
  close_started "$run" ABC-122 build
  ! grep -Eq '^(send|wait|kill|keys|interrupt) |^app do ' "$TMP/hc-calls.log" || fail "ended or waited for something: $(hc_calls)"
  case $out in *"ABC-122's build session is put away once its agent's turn ends"*) ;; *) fail "did not say herdr-core waits for the turn: $out" ;; esac
  # A second press, while that close waits.
  close_waits ABC-122 build
  : > "$TMP/hc-calls.log"
  out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-122 --detach 2>&1) || fail "a second task close --detach exited non-zero: $out"
  case $out in *"ABC-122's build session is already waiting to be put away"*) ;; *) fail "did not say a close is already waiting: $out" ;; esac
  [ "$(grep -c '' "$TMP/hc-runs.jsonl")" = 1 ] || fail "started something more: $(cat "$TMP/hc-runs.jsonl")"
  ! grep -Eq '^(send|wait|kill) |^app do ' "$TMP/hc-calls.log" || fail "ended or waited for something at the second press: $(hc_calls)"
  # What herdr-core was given, run as it runs it, in that terminal: the
  # build agent's turn goes on, then ends.
  while IFS= read -r a; do given+=("$a"); done < <(jq -r '.[(index("--") + 1):][]' <<< "$run")
  close_term t3 done after-wait; close_term t3 shell after-send
  : > "$TMP/hc-calls.log"
  out=$(HC_TERMINAL_ID=c-$(close_name ABC-122 build) "${given[@]}" 2>&1) || fail "the close herdr-core was given exited non-zero: $out"
  [ "$(close_order t3)" = 'get t3 --json
wait t3
get t3 --json
send t3 /exit
get t3 --json
app do tab.close {"id":"tb-abc-122-x"}
kill t3' ] || fail "the close herdr-core was given did not wait for the build agent's turn, send /exit, wait for the shell, then close the build tab: $(close_order t3)"
  close_left_the_rest build
  case $out in
    *"t3 is working: waiting for its turn to end"*"/exit"*"closing abc-122-x"*"Put away ABC-122's build session") ;;
    *) fail "the close herdr-core was given did not say what it did: $out" ;;
  esac
  [ "$(grep -c '' "$TMP/hc-runs.jsonl")" = 1 ] || fail "the close herdr-core was given started something more: $(cat "$TMP/hc-runs.jsonl")"
  # A program in the build tab that reports no status.
  close_ends ABC-122 build
  close_term t3 program
  : > "$TMP/hc-calls.log"
  err=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-122 --detach 2>&1 >/dev/null) &&
    fail "task close --detach exited zero with a program in the build tab: $err"
  case $err in
    "ocnus: t3, in ABC-122's build tab, runs a program that reports no status"*'Close the tab abc-122-x yourself once it is done with. Nothing was changed.') ;;
    *) fail "task close --detach did not say why on its error output: $err" ;;
  esac
  ! grep -Eq '^(send |wait |kill |keys |interrupt |run |app do )' "$TMP/hc-calls.log" ||
    fail "asked something of a terminal or tab, or started something: $(hc_calls)"
  [ "$(grep -c '' "$TMP/hc-runs.jsonl")" = 1 ] || fail "started something for a tab it cannot close: $(cat "$TMP/hc-runs.jsonl")"
}

# With --detach, as the card list's Close runs it on the row of a card whose
# build agent is overdue, its own turn ended while the first of the
# subagents it started has run for 30 minutes, as when one has hung
# (agents.sh), the agent is put away at once, in the same run, as one whose
# turn has ended: hc says it is working, and the subagent's tool calls keep
# the turn hooks' file at go, for as long as it hangs, so a close left to
# herdr-core would wait on it for ever. Under 30 minutes, while it is
# delegating, the close is left to herdr-core, as for any turn that goes on.
# Before this change it was left to herdr-core past 30 minutes too, where it
# waited for as long as the subagent hung.
case_task_close_detach_puts_an_overdue_agent_away_at_once() {
  close_demo idle
  close_row build done review
  local d out
  d=$(sub_dir demo ABC-122 build)
  mkdir -p "$d"
  turn_at ABC-122 build go t3
  printf 'stop %s t3\n' "$(date +%s)" > "$d/turn"
  printf 'ocnus-defects %s t3\n' "$(($(date +%s) - 1740))" > "$d/agent.a1"
  out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-122 --detach 2>&1) || fail "task close --detach exited non-zero at 29 minutes: $out"
  [ -n "$(close_run ABC-122 build)" ] || fail "did not leave the close of a delegating agent to herdr-core: $(cat "$TMP/hc-runs.jsonl" 2>&1) $out"
  ! grep -Eq '^(send|kill) |^app do ' "$TMP/hc-calls.log" || fail "ended something of a delegating agent's: $(hc_calls)"
  # Past 30 minutes.
  printf 'ocnus-defects %s t3\n' "$(($(date +%s) - 1860))" > "$d/agent.a1"
  close_term t3 shell after-send
  : > "$TMP/hc-calls.log"; rm -f "$TMP/hc-runs.jsonl"
  out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-122 --detach 2>&1) || fail "task close --detach exited non-zero at 31 minutes: $out"
  [ "$(close_order t3)" = 'get t3 --json
send t3 /exit
get t3 --json
app do tab.close {"id":"tb-abc-122-x"}
kill t3' ] || fail "did not send /exit to the overdue agent at once, wait for its shell, then close the task's tab: $(close_order t3)"
  ! grep -Eq '^(wait|run) ' "$TMP/hc-calls.log" && [ ! -s "$TMP/hc-runs.jsonl" ] ||
    fail "waited, or started something in herdr-core, for an overdue agent: $(hc_calls)"
  close_left_the_rest build
  case $out in
    *"Putting away ABC-122's build session"*"/exit"*"closing abc-122-x"*"Put away ABC-122's build session") ;;
    *) fail "did not say what it did: $out" ;;
  esac
  # With the hung subagent listed in Claude Code's exit dialog, the agent
  # reads /exit as the command, while hc says it started on it and the
  # subagent's tool calls go on writing go into the turn hooks' file. The
  # subagent hooks' turn file marks the agent's own prompts alone, and still
  # says stop, so the close takes no turn to have begun on /exit: it chooses
  # "Exit and stop tasks" and puts the session away. Before this change's
  # second round it said the agent took /exit as a message.
  write_up_tabs idle
  rm -f "$TMP/hc-get-t3.after-send.json"
  close_term t3 shell after-keys
  exit_dialog_screen "$TMP/hc-read-t3.txt"
  : > "$TMP/hc-send-starts"
  printf '%s' "$(turn_file demo ABC-122 build)" > "$TMP/hc-send-turn-t3"
  : > "$TMP/hc-calls.log"; rm -f "$TMP/hc-runs.jsonl"
  out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-122 --detach 2>&1) ||
    fail "task close --detach exited non-zero for an overdue agent at the exit dialog: $out"
  grep -qx 'keys t3 1' "$TMP/hc-calls.log" || fail "did not choose Exit and stop tasks for an overdue agent: $(hc_calls) $out"
  case $out in *"Put away ABC-122's build session") ;; *) fail "did not put the overdue agent's session away at the exit dialog: $out" ;; esac
}

# With --detach, as the card list's Close runs it on the row of a card whose
# build agent looks hung (agents.sh), working with no sign of work for 10
# minutes and nothing of the card's to wait on, the agent is put away at
# once, in the same run: Esc is pressed in its terminal, once, to end the
# turn that would never end, and once hc says it is idle, /exit is sent, as
# for an agent whose turn has ended. So it is once it is still working 5
# seconds after Esc, which no longer looks hung, as when Esc is written into
# its transcript, a sign of work, or hc's status changes. At 9 minutes the
# close is left to herdr-core, as for any turn that goes on. Before this
# change it was left to herdr-core past 10 minutes too, where it waited on
# the turn for ever.
case_task_close_detach_ends_a_hung_agent() {
  close_demo idle
  close_row build done review
  local out row ago after
  for row in 540:idle 660:idle 660:working; do
    ago=${row%%:*} after=${row#*:}
    close_term t3 claude:ABC-122:build
    jq -c --argjson ms "$((($(date +%s) - ago) * 1000))" '.status = {app: "claude-code", state: "working"} | .status_ms = $ms' \
      "$TMP/hc-get-t3.json" > "$TMP/hc-get-t3.new" && mv "$TMP/hc-get-t3.new" "$TMP/hc-get-t3.json"
    turn_at ABC-122 build go t3 "$((ago + 30))"
    turn_tools ABC-122 build pre "$((ago + 40))" t3 post "$ago" t3
    close_term t3 "$after" after-keys
    close_term t3 shell after-send
    : > "$TMP/hc-calls.log"; rm -f "$TMP/hc-runs.jsonl" "$TMP/sleep-calls.log"
    out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-122 --detach 2>&1) || { fail "task close --detach exited non-zero for $row: $out"; continue; }
    if [ "$ago" = 540 ]; then
      [ -n "$(close_run ABC-122 build)" ] || fail "did not leave the close of a working agent to herdr-core: $(cat "$TMP/hc-runs.jsonl" 2>&1) $out"
      ! grep -Eq '^(send|kill|keys) |^app do ' "$TMP/hc-calls.log" || fail "ended something of a working agent's: $(hc_calls)"
      continue
    fi
    [ "$(grep -E '^(get t3 |keys t3 |wait t3|send t3 |kill |app do )' "$TMP/hc-calls.log" | uniq)" = 'get t3 --json
keys t3 esc
get t3 --json
send t3 /exit
get t3 --json
app do tab.close {"id":"tb-abc-122-x"}
kill t3' ] || fail "$after after Esc: did not press Esc in the hung agent's terminal, send /exit, wait for its shell, then close the task's tab: $(hc_calls)"
    if [ "$after" = idle ]; then
      [ -z "$(sleeps)" ] || fail "waited after Esc for an agent that was idle: $(sleeps)"
    else
      [ "$(sleeps)" = '1 1 1 1 1' ] || fail "did not give the agent still working after Esc 5 seconds: $(sleeps)"
    fi
    ! grep -Eq '^(wait|run) ' "$TMP/hc-calls.log" && [ ! -s "$TMP/hc-runs.jsonl" ] ||
      fail "$after after Esc: waited, or started something in herdr-core, for a hung agent: $(hc_calls)"
    close_left_the_rest build
    case $out in
      *"Putting away ABC-122's build session"*"t3 looks hung"*"Esc"*"/exit"*"closing abc-122-x"*"Put away ABC-122's build session") ;;
      *) fail "$after after Esc: did not say what it did: $out" ;;
    esac
  done
}

# --- tasks: parking a card once its agent asks the human --------------------

# The sessions the parking cases record, as `task new` and `task build`
# would have chosen them.
PARK_WRITE=44444444-4444-4444-8444-444444444444
PARK_BUILD=55555555-5555-4555-8555-555555555555

# The block of a needs-human hand-off at the step $1, as an agent records
# its question.
asks_at() { printf 'step: %s\nstatus: needs-human\nquestion: Which way?\noptions: this way | that way\n' "$1"; }

# Record asks_at's question at the step $1 for the card $2 of demo, as its
# agent records it, run in the terminal $3 of its tab, with what it says on
# its error output in $TMP/err, and its id in PARK_ID. Fail unless it is
# recorded and printed back as it is.
#   park_ask <step> <card> <terminal>
PARK_ID=''
park_ask() {
  local out
  : > "$TMP/err"
  out=$(asks_at "$1" | HC_TERMINAL_ID=$3 "$E" task handoff demo "$2" 2>"$TMP/err") ||
    { fail "task handoff exited non-zero for $2's question at $1: $(cat "$TMP/err")"; return; }
  [ "$out" = "$(asks_at "$1")" ] || fail "did not print $2's question at $1 back as it is: $out"
  PARK_ID=$(store_q "select max(id) from handoffs where space = 'demo' and card = '$2'")
}

# Run the `task close` that the hc run $1 gave herdr-core, as herdr-core runs
# it, in a terminal of its own, printing what it says, and exit as it exits.
#   park_close_runs <run>
park_close_runs() {
  local a given=()
  while IFS= read -r a; do given+=("$a"); done < <(jq -r '.[(index("--") + 1):][]' <<< "$1")
  [ "${#given[@]}" -gt 0 ] || { echo "no command in the run: $1"; return 1; }
  HC_TERMINAL_ID=c-park "${given[@]}" 2>&1
}

# How many closes that park the card $1 were started, one for each question,
# whatever its id: runs of `task close` for it with --asked.
park_closes() {
  [ -f "$TMP/hc-runs.jsonl" ] || { echo 0; return; }
  jq -s --arg c "$1" '[.[] | select(index("--asked") != null and index($c) != null)] | length' "$TMP/hc-runs.jsonl"
}

# Once a write-up agent has asked the human, here at define, `task handoff`
# parks the card: it records the question, prints the block back as it is,
# and starts `task close demo ABC-122 --write-up` for the card's write-up
# session, detached in herdr-core as `task start` starts it, saying so on its
# error output. The hand-off itself asks no agent anything, and Linear
# nothing. That close, run as herdr-core runs it, waits for the turn that
# asked to end, then sends /exit, waits for the shell, and closes the tab
# named after the card, with the app open, or ends its terminal in
# herdr-core with the app closed, asking the app nothing. An agent that has
# not exited 30 seconds after /exit is never ended: its tab stays open, and
# the close says so and exits non-zero. No other tab is touched, Linear is
# asked nothing, and the store keeps its rows as they were. Before this
# change an agent that asked the human stayed in its tab until they answered.
case_a_question_parks_the_write_up_session() {
  close_demo working
  stub claude
  close_row new done define
  session_at ABC-122 write-up "$PARK_WRITE" 10:00:00
  write_transcript "$PARK_WRITE" "$P/demo" >/dev/null
  rm -f "$TMP/curl-calls.log" "$TMP/hc-runs.jsonl"
  local run out rows
  park_ask define ABC-122 t1
  run=$(close_run ABC-122 '' "$PARK_ID")
  [ -n "$run" ] || { fail "did not start task close for ABC-122: $(cat "$TMP/hc-runs.jsonl" 2>&1) $(cat "$TMP/err")"; return; }
  close_started "$run" ABC-122 '' "$PARK_ID"
  [ "$(grep -c '' "$TMP/hc-runs.jsonl")" = 1 ] || fail "started more than task close: $(cat "$TMP/hc-runs.jsonl")"
  grep -qF "write-up  ABC-122's write-up session is put away once its agent's turn ends" "$TMP/err" ||
    fail "did not say the write-up session is put away: $(cat "$TMP/err")"
  ! grep -Eq '^(send|wait|kill) |^app do ' "$TMP/hc-calls.log" || fail "the hand-off itself asked an agent something: $(hc_calls)"
  rows=$(store_q 'select * from handoffs order by id')
  # The turn that asked goes on, then ends.
  close_term t1 done after-wait; close_term t1 shell after-send
  : > "$TMP/hc-calls.log"
  out=$(park_close_runs "$run") || fail "the close herdr-core was given exited non-zero: $out"
  [ "$(close_order)" = 'get t1 --json
wait t1
get t1 --json
send t1 /exit
get t1 --json
app do tab.close {"id":"tb-ABC-122"}
kill t1' ] || fail "did not wait for the turn that asked, send /exit, wait for the shell, then close the tab: $(close_order)"
  close_left_the_rest
  case $out in *"Put away ABC-122's write-up session") ;; *) fail "did not say it put the session away: $out" ;; esac
  # With the app closed.
  write_up_tabs working
  close_term t1 done after-wait; close_term t1 shell after-send
  app_closed
  : > "$TMP/hc-calls.log"; : > "$TMP/herdr-calls.log"
  out=$(park_close_runs "$run") || fail "the close exited non-zero with the app closed: $out"
  [ "$(close_order)" = 'get t1 --json
wait t1
get t1 --json
send t1 /exit
get t1 --json
kill t1' ] || fail "with the app closed, did not wait for the turn, send /exit, then end the terminal once its shell was back: $(close_order)"
  ! grep -q . <<<"$(grep -v '^status' "$TMP/herdr-calls.log")" || fail "asked the closed app something: $(cat "$TMP/herdr-calls.log")"
  close_left_the_rest
  # An agent that does not exit.
  rm -f "$TMP/herdr-closed"
  write_up_tabs done
  : > "$TMP/hc-calls.log"
  out=$(park_close_runs "$run") && fail "the close exited zero with the agent still running: $out"
  [ "$(grep -c '^send t1 /exit$' "$TMP/hc-calls.log")" = 1 ] || fail "did not send /exit once: $(hc_calls)"
  ! grep -Eq '^(kill |app do )' "$TMP/hc-calls.log" || fail "ended something while the agent ran: $(close_order)"
  case $out in *"left ABC-122's write-up tab open"*) ;; *) fail "did not say the tab is left open: $out" ;; esac
  [ "$(curl_count)" = 0 ] || fail "asked Linear something: $(curl_calls)"
  [ "$(store_q 'select * from handoffs order by id')" = "$rows" ] || fail "the store's rows changed: $(store_q 'select * from handoffs')"
}

# A research card's agent that has asked the human is parked the same way:
# `task close demo ABC-1`, named ocnus-close-abc-1, for its research
# session, which puts the session away once the turn that asked ends and
# closes the card's tab, and keeps the task `task new` made for it, since
# the card has not ended.
case_a_question_parks_a_research_session() {
  research_demo api
  "$E" task new demo ABC-1 >/dev/null 2>&1 || fail "task new exited non-zero for a research card"
  [ -f "$RT/api/.git" ] || { fail "task new made no task: $(ls -A "$T" 2>&1)"; return; }
  local session run out
  session=$(sessions_of ABC-1 | awk '$1 == "write-up" && $2 == "claude" { s = $3 } END { print s }')
  [ -n "$session" ] || { fail "task new recorded no session for ABC-1: $(sessions_of ABC-1)"; return; }
  write_transcript "$session" "$RT/api" >/dev/null
  stub_sleep
  core_terminals ABC-1:t4
  herdr_tabs ABC-1:t4
  close_term t4 working
  app_in_hc_log
  : > "$TMP/hc-calls.log"; rm -f "$TMP/hc-runs.jsonl"
  park_ask research ABC-1 t4
  run=$(close_run ABC-1 '' "$PARK_ID")
  [ -n "$run" ] || { fail "did not start task close for ABC-1: $(cat "$TMP/hc-runs.jsonl" 2>&1) $(cat "$TMP/err")"; return; }
  close_started "$run" ABC-1 research "$PARK_ID"
  grep -qF "research  ABC-1's research session is put away once its agent's turn ends" "$TMP/err" ||
    fail "did not say the research session is put away: $(cat "$TMP/err")"
  close_term t4 done after-wait; close_term t4 shell after-send
  : > "$TMP/hc-calls.log"
  out=$(park_close_runs "$run") || fail "the close herdr-core was given exited non-zero: $out"
  [ "$(close_order t4)" = 'get t4 --json
wait t4
get t4 --json
send t4 /exit
get t4 --json
app do tab.close {"id":"tb-ABC-1"}
kill t4' ] || fail "did not wait for the turn that asked, send /exit, wait for the shell, then close the tab: $(close_order t4)"
  case $out in *Throwing*) fail "threw away the task of a research card that has not ended: $out" ;; esac
  [ -f "$RT/api/.git" ] || fail "the research card's task is gone: $(ls -A "$T" 2>&1)"
}

# A build agent that has asked the human, here at the build step, is parked
# the same way: `task close demo ABC-122`, named ocnus-close-build-abc-122,
# for the card's build session, which puts the session away once the turn
# that asked ends and closes the tab named after the task's folder. The
# task's folder, its worktree and its branch stay, no file on the machine
# changes, the card's write-up tab and the other tabs are asked nothing, and
# Linear is asked nothing, so the card stays where it is.
case_a_question_parks_the_build_session() {
  task_demo api
  stub claude
  linear_answers "$(card_answer ABC-122 X feat)"
  "$E" task start demo ABC-122 >/dev/null 2>"$TMP/err" || { fail "task start exited non-zero: $(cat "$TMP/err")"; return; }
  [ -f "$T/abc-122-x/api/.git" ] || { fail "task start made no task: $(ls -A "$T" 2>&1)"; return; }
  session_at ABC-122 build "$PARK_BUILD" 10:00:00
  write_transcript "$PARK_BUILD" "$T/abc-122-x/api" >/dev/null
  stub_sleep
  write_up_tabs idle
  close_term t3 working
  app_in_hc_log
  local run out before
  : > "$TMP/hc-calls.log"; rm -f "$TMP/curl-calls.log" "$TMP/hc-runs.jsonl"
  park_ask build ABC-122 t3
  [ -z "$(close_run ABC-122 '' "$PARK_ID")" ] || fail "started task close for ABC-122's write-up session: $(cat "$TMP/hc-runs.jsonl")"
  run=$(close_run ABC-122 build "$PARK_ID")
  [ -n "$run" ] || { fail "did not start task close for ABC-122's build session: $(cat "$TMP/hc-runs.jsonl" 2>&1) $(cat "$TMP/err")"; return; }
  close_started "$run" ABC-122 build "$PARK_ID"
  grep -qF "ABC-122's build session is put away once its agent's turn ends" "$TMP/err" ||
    fail "did not say the build session is put away: $(cat "$TMP/err")"
  before=$(machine_snapshot)
  close_term t3 done after-wait; close_term t3 shell after-send
  : > "$TMP/hc-calls.log"
  out=$(park_close_runs "$run") || fail "the close herdr-core was given exited non-zero: $out"
  [ "$(close_order t3)" = 'get t3 --json
wait t3
get t3 --json
send t3 /exit
get t3 --json
app do tab.close {"id":"tb-abc-122-x"}
kill t3' ] || fail "did not wait for the turn that asked, send /exit, wait for the shell, then close the task's tab: $(close_order t3)"
  close_left_the_rest build
  case $out in *Throwing*) fail "threw the task away: $out" ;; esac
  [ "$(machine_snapshot)" = "$before" ] || fail "changed a file on the machine"
  [ -d "$T/abc-122-x" ] && [ -f "$T/abc-122-x/api/.git" ] || fail "removed the task's folder or its worktree: $(ls -A "$T" 2>&1)"
  [ "$(worktrees_of "$API")" = 2 ] || fail "removed the task's worktree: $(git -C "$API" worktree list)"
  [ "$(branch_of "$T/abc-122-x/api")" = feat/abc-122-x ] && has_branch "$API" feat/abc-122-x ||
    fail "the task's branch is gone, or its worktree is off it: $(git -C "$API" branch --list)"
  [ "$(curl_count)" = 0 ] || fail "asked Linear something: $(curl_calls)"
}

# A stacked slice whose pr step waits for the pull request below to open,
# as pr waiting, asks the human nothing, but is parked as a question parks
# it: `task close demo ABC-122 --asked <the wait's id>`, for the card's build
# session, which puts the session away once the turn that recorded the wait
# ends and closes the task's tab, leaving the task, its worktree and its
# branch as they are. Linear is asked nothing, so the card stays where it
# is. The slice below has its task on this machine, as one that can still
# open its pull request has. Its wait for the checks of its pull requests,
# pr checking, which asks the human nothing either, starts the same close,
# with that wait's id.
case_a_wait_for_the_pull_request_below_or_the_checks_parks_the_build_session() {
  task_demo api
  stub claude
  linear_answers "$(card_answer ABC-122 X feat)"
  "$E" task start demo ABC-122 >/dev/null 2>"$TMP/err" || { fail "task start exited non-zero: $(cat "$TMP/err")"; return; }
  [ -f "$T/abc-122-x/api/.git" ] || { fail "task start made no task: $(ls -A "$T" 2>&1)"; return; }
  session_at ABC-122 build "$PARK_BUILD" 10:00:00
  write_transcript "$PARK_BUILD" "$T/abc-122-x/api" >/dev/null
  stack_recorded demo ABC-122 ABC-121 api feat/abc-121-y
  mkdir -p "$T/abc-121-y"
  stub_sleep
  write_up_tabs idle
  close_term t3 working
  app_in_hc_log
  local run out id wait='step: pr
status: waiting
summary: The pull request of ABC-121, the slice below, is not open yet, so nothing was pushed.'
  : > "$TMP/hc-calls.log"; rm -f "$TMP/curl-calls.log" "$TMP/hc-runs.jsonl"
  out=$(printf '%s\n' "$wait" | HC_TERMINAL_ID=t3 "$E" task handoff demo ABC-122 2>"$TMP/err") ||
    { fail "task handoff exited non-zero for the wait: $(cat "$TMP/err")"; return; }
  [ "$out" = "$wait" ] || fail "did not print the wait back as it is: $out"
  id=$(store_q "select max(id) from handoffs where space = 'demo' and card = 'ABC-122'")
  run=$(close_run ABC-122 build "$id")
  [ -n "$run" ] || { fail "the wait did not start task close for ABC-122's build session: $(cat "$TMP/hc-runs.jsonl" 2>&1) $(cat "$TMP/err")"; return; }
  close_started "$run" ABC-122 build "$id"
  close_term t3 done after-wait; close_term t3 shell after-send
  : > "$TMP/hc-calls.log"
  out=$(park_close_runs "$run") || fail "the close herdr-core was given exited non-zero: $out"
  [ "$(close_order t3)" = 'get t3 --json
wait t3
get t3 --json
send t3 /exit
get t3 --json
app do tab.close {"id":"tb-abc-122-x"}
kill t3' ] || fail "did not wait for the turn that recorded the wait, send /exit, wait for the shell, then close the task's tab: $(close_order t3)"
  close_left_the_rest build
  [ -d "$T/abc-122-x" ] && [ -f "$T/abc-122-x/api/.git" ] || fail "removed the task's folder or its worktree: $(ls -A "$T" 2>&1)"
  [ "$(branch_of "$T/abc-122-x/api")" = feat/abc-122-x ] || fail "the task's worktree is off its branch"
  [ "$(curl_count)" = 0 ] || fail "asked Linear something: $(curl_calls)"
  local checks='step: pr
status: checking
summary: Opened acme/api#7 into main.'
  rm -f "$TMP/hc-runs.jsonl"
  out=$(printf '%s\n' "$checks" | HC_TERMINAL_ID=t3 "$E" task handoff demo ABC-122 2>"$TMP/err") ||
    { fail "task handoff exited non-zero for the wait for the checks: $(cat "$TMP/err")"; return; }
  [ "$out" = "$checks" ] || fail "did not print the wait for the checks back as it is: $out"
  id=$(store_q "select max(id) from handoffs where space = 'demo' and card = 'ABC-122'")
  run=$(close_run ABC-122 build "$id")
  [ -n "$run" ] || { fail "the wait for the checks did not start task close for ABC-122's build session: $(cat "$TMP/hc-runs.jsonl" 2>&1) $(cat "$TMP/err")"; return; }
  close_started "$run" ABC-122 build "$id"
}

# Only a session ocnus can continue is parked, so that an answer can bring
# it back. A card with no session recorded for its phase, one whose session
# runs on another harness, one whose transcript Claude Code no longer keeps,
# and any card while the harness here is another one, or not on the PATH,
# or while Herdr's hc is not installed, start no close, and say nothing of
# one: their agents stay in their tabs, as before this change. Each question
# is recorded and printed back all the same.
case_a_question_parks_no_session_ocnus_cannot_continue() {
  close_demo working
  stub claude
  close_row new done define
  rm -f "$TMP/hc-runs.jsonl"
  park_ask define ABC-122 t1
  [ ! -s "$TMP/err" ] || fail "said something with no session recorded: $(cat "$TMP/err")"
  session_at ABC-122 write-up '' 09:00:00
  park_ask define ABC-122 t1
  [ ! -s "$TMP/err" ] || fail "said something for another harness's session: $(cat "$TMP/err")"
  session_at ABC-122 write-up "$PARK_WRITE" 10:00:00
  park_ask define ABC-122 t1
  [ ! -s "$TMP/err" ] || fail "said something for a session with no transcript: $(cat "$TMP/err")"
  write_transcript "$PARK_WRITE" "$P/demo" >/dev/null
  OCNUS_HARNESS=codex park_ask define ABC-122 t1
  [ ! -s "$TMP/err" ] || fail "said something with another harness here: $(cat "$TMP/err")"
  mv "$TMP/bin/hc" "$TMP/bin/hc-away"
  park_ask define ABC-122 t1
  [ ! -s "$TMP/err" ] || fail "said something with no hc: $(cat "$TMP/err")"
  mv "$TMP/bin/hc-away" "$TMP/bin/hc"
  rm "$TMP/bin/claude"
  park_ask define ABC-122 t1
  [ ! -s "$TMP/err" ] || fail "said something with claude not on the PATH: $(cat "$TMP/err")"
  [ ! -s "$TMP/hc-runs.jsonl" ] || fail "started something in herdr-core: $(cat "$TMP/hc-runs.jsonl")"
  [ "$(store_q "select count(*) from handoffs where card = 'ABC-122' and status = 'needs-human'")" = 6 ] ||
    fail "did not record each question: $(store_q "select step, status from handoffs where card = 'ABC-122'")"
  # With all of it in place, the same question parks the card.
  stub claude
  park_ask define ABC-122 t1
  [ "$(park_closes ABC-122)" = 1 ] || fail "did not start task close once a session could be continued: $(cat "$TMP/hc-runs.jsonl" 2>&1)"
}

# A card resumed with `task resume` stays open until its agent asks again,
# however long the human takes to answer: once the close that parked it has
# put its session away and its tab is closed, `task resume` opens the tab
# again, and the agent's answered hand-off, and then its done one, start no
# close. Only its next question, at plan, parks it again, for the same
# session.
case_a_resumed_card_stays_open_until_it_asks_again() {
  card_demo
  agent_stub claude
  close_row new done define
  session_at ABC-122 write-up "$PARK_WRITE" 10:00:00
  write_transcript "$PARK_WRITE" "$P/demo" >/dev/null
  core_terminals ABC-122:t1
  herdr_tabs ABC-122:t1
  close_term t1 working
  rm -f "$TMP/hc-runs.jsonl"
  local out
  park_ask define ABC-122 t1
  [ "$(park_closes ABC-122)" = 1 ] || { fail "the question did not park the card: $(cat "$TMP/hc-runs.jsonl" 2>&1) $(cat "$TMP/err")"; return; }
  # The close has put the session away, and the tab is closed.
  core_terminals
  herdr_tabs
  : > "$TMP/herdr-calls.log"
  out=$(unset HC_TERMINAL_ID; "$E" task resume demo ABC-122 2>&1) || fail "task resume exited non-zero: $out"
  [ "$(tab_calls)" = 1 ] || fail "task resume did not open the card's tab: $(cat "$TMP/herdr-calls.log")"
  # The agent runs in its tab again, takes the answer, and goes on.
  core_terminals ABC-122:t1
  herdr_tabs ABC-122:t1
  close_term t1 working
  out=$(printf 'step: define\nstatus: answered\nanswer: this way\n' | HC_TERMINAL_ID=t1 "$E" task handoff demo ABC-122 2>&1) ||
    fail "the answered hand-off was not recorded: $out"
  out=$(printf 'step: define\nstatus: done\nnext: plan\nsummary: Wrote the Specification.\n' | HC_TERMINAL_ID=t1 "$E" task handoff demo ABC-122 2>&1) ||
    fail "the done hand-off was not recorded: $out"
  [ "$(park_closes ABC-122)" = 1 ] || fail "an answered or done hand-off started a close: $(cat "$TMP/hc-runs.jsonl")"
  case $out in *'put away'*) fail "the done hand-off said the session is put away: $out" ;; esac
  park_ask plan ABC-122 t1
  [ "$(park_closes ABC-122)" = 2 ] || fail "the next question did not park the card again: $(cat "$TMP/hc-runs.jsonl")"
  close_started "$(close_run ABC-122 '' "$PARK_ID")" ABC-122 '' "$PARK_ID"
}

# ABC-122 of demo waiting on its question at define, asked in its write-up
# tab, t1, whose agent's turn goes on, for the parking cases that run the
# close it started: the space as close_demo makes it, claude on the PATH,
# the card's write-up session recorded with its transcript, and the
# question's close in PARK_RUN, its id in PARK_ID.
park_demo() {
  close_demo working
  stub claude
  close_row new done define
  session_at ABC-122 write-up "$PARK_WRITE" 10:00:00
  write_transcript "$PARK_WRITE" "$P/demo" >/dev/null
  rm -f "$TMP/hc-runs.jsonl"
  park_ask define ABC-122 t1
  PARK_RUN=$(close_run ABC-122 '' "$PARK_ID")
  [ -n "$PARK_RUN" ] || fail "did not start task close for ABC-122: $(cat "$TMP/hc-runs.jsonl" 2>&1) $(cat "$TMP/err")"
}
PARK_RUN=''

# The close that parks a card puts the session away only while the card
# still waits on its question once the turn has ended. An answer typed in
# the tab before then is taken by the agent, which records it: the close
# waits for that turn, sends no /exit, closes nothing, says why and exits 0.
# So does a close whose question the agent has asked again since: the
# second question's close, which starts beside it while it waits, since it
# holds a name of its own, puts the session away. A card the human closed
# meanwhile, as done at plan, is put away all the same while no close of its
# end waits. Before this change the close sent /exit to the agent that took
# the answer, and the second question's close found the first one's name
# taken, and started none.
case_a_parking_close_leaves_a_session_that_has_moved_on() {
  park_demo
  [ -n "$PARK_RUN" ] || return
  local out q=$PARK_ID
  printf 'step: define\nstatus: answered\nanswer: this way\n' | HC_TERMINAL_ID=t1 "$E" task handoff demo ABC-122 >/dev/null 2>&1 ||
    fail "could not record the agent's answered hand-off"
  close_term t1 done after-wait
  : > "$TMP/hc-calls.log"
  out=$(park_close_runs "$PARK_RUN") || fail "the close exited non-zero once the question was answered: $out"
  grep -qx 'wait t1' "$TMP/hc-calls.log" || fail "did not wait for the turn that took the answer: $(close_order)"
  ! grep -Eq '^(send |kill )|^app do ' "$TMP/hc-calls.log" || fail "sent /exit or closed the tab of a session that took an answer: $(close_order)"
  case $out in
    *"ABC-122 no longer waits on its question $q, so the session in t1 is left as it is"*"Left ABC-122's write-up session as it is, and its tab open") ;;
    *) fail "did not say it left the session that took an answer: $out" ;;
  esac
  # The same question asked again, while the first one's close still waits.
  close_waits ABC-122 '' "$q"
  park_ask plan ABC-122 t1
  [ -n "$(close_run ABC-122 '' "$PARK_ID")" ] && [ "$PARK_ID" != "$q" ] ||
    fail "did not start a close for the question asked again: $(cat "$TMP/hc-runs.jsonl") $(cat "$TMP/err")"
  ! grep -q 'already waiting' "$TMP/err" || fail "took the first question's close for the second's: $(cat "$TMP/err")"
  close_ends ABC-122 '' "$q"
  write_up_tabs done
  : > "$TMP/hc-calls.log"
  out=$(park_close_runs "$PARK_RUN") || fail "the first question's close exited non-zero once another was asked: $out"
  ! grep -Eq '^(send |kill )|^app do ' "$TMP/hc-calls.log" || fail "the first question's close put the session away: $(close_order)"
  case $out in *"no longer waits on its question $q"*) ;; *) fail "did not say the first question no longer waits: $out" ;; esac
  # The card closed meanwhile.
  close_row plan done merged
  write_up_tabs done
  close_term t1 shell after-send
  : > "$TMP/hc-calls.log"
  out=$(park_close_runs "$PARK_RUN") || fail "the close exited non-zero once the card was closed: $out"
  [ "$(close_order)" = 'get t1 --json
send t1 /exit
get t1 --json
app do tab.close {"id":"tb-ABC-122"}
kill t1' ] || fail "did not put away the session of a card closed meanwhile: $(close_order)"
}

# A research card closed while the close that parks it waits, here as the
# turn that asked goes on, has that close put its session away, and its task
# thrown away once the agent has exited, when no close of its end waits, as
# here, where the end was recorded without `task handoff`. Before this change
# the close told whether the card had ended as it started, and kept the
# task.
case_a_parking_close_throws_away_a_research_card_closed_meanwhile() {
  research_demo api
  "$E" task new demo ABC-1 >/dev/null 2>&1 || fail "task new exited non-zero for a research card"
  [ -f "$RT/api/.git" ] || { fail "task new made no task: $(ls -A "$T" 2>&1)"; return; }
  local session run out
  session=$(sessions_of ABC-1 | awk '$1 == "write-up" && $2 == "claude" { s = $3 } END { print s }')
  write_transcript "$session" "$RT/api" >/dev/null
  stub_sleep
  core_terminals ABC-1:t4
  herdr_tabs ABC-1:t4
  close_term t4 working
  app_in_hc_log
  rm -f "$TMP/hc-runs.jsonl"
  park_ask research ABC-1 t4
  run=$(close_run ABC-1 '' "$PARK_ID")
  [ -n "$run" ] || { fail "did not start task close for ABC-1: $(cat "$TMP/err")"; return; }
  # The human closes the card while the close waits on the turn.
  mv "$TMP/bin/hc" "$TMP/hc-core"
  { printf '#!/usr/bin/env bash\nT=%q\nDB=%q\n' "$TMP" "$HOME/.config/ocnus/ocnus.db"; cat <<'HC'; } | stand_in "$TMP/bin/hc"
if [ "$1" = wait ]; then
  PATH=/usr/bin:/bin sqlite3 -init /dev/null -batch "$DB" "insert into handoffs (at, space, card, step, status, next)
    values (strftime('%Y-%m-%dT%H:%M:%SZ', 'now'), 'demo', 'ABC-1', 'research', 'done', 'merged');" >/dev/null 2>&1
fi
exec "$T/hc-core" "$@"
HC
  close_term t4 done after-wait; close_term t4 shell after-send
  : > "$TMP/hc-calls.log"
  out=$(park_close_runs "$run") || fail "the close exited non-zero: $out"
  grep -qx 'app do tab.close {"id":"tb-ABC-1"}' "$TMP/hc-calls.log" || fail "did not close the research card's tab: $(close_order t4)"
  [ ! -e "$RT" ] || fail "kept the task of a research card that ended while the close waited: $out"
}

# hc holds a send back while someone has a draft in the tab's input, and
# types it after what they send. The close that parks a card looks at the
# agent every second while it waits: once what they send starts the agent's
# turn, it stops the send at once, and gives hc 10 seconds at most with the
# agent still idle, so that /exit is never typed after their answer. Either
# way it closes nothing, and says why, exiting 0. An agent that exits by
# itself while the send is held has it stopped too, and its tab closed.
# Before this change hc typed /exit after an answer sent within 10 seconds.
case_a_parking_close_stops_an_exit_hc_holds_back() {
  park_demo
  [ -n "$PARK_RUN" ] || return
  # A send waits for the draft to be sent, which it never is, for a minute
  # at most, then types.
  mv "$TMP/bin/hc" "$TMP/hc-core"
  { printf '#!/usr/bin/env bash\nT=%q\n' "$TMP"; cat <<'HC'; } | stand_in "$TMP/bin/hc"
if [ "$1" = send ]; then
  printf '%s\n' "$$" > "$T/send-held"
  n=0
  while [ ! -e "$T/draft-sent" ] && [ "$n" -lt 1200 ]; do
    PATH=/usr/bin:/bin sleep 0.05
    n=$((n + 1))
  done
  : > "$T/send-typed"
fi
exec "$T/hc-core" "$@"
HC
  local out
  close_term t1 done after-wait
  : > "$TMP/hc-calls.log"; rm -f "$TMP/sleep-calls.log"
  out=$(park_close_runs "$PARK_RUN") || fail "the close exited non-zero with /exit held back: $out"
  [ "$(sleeps)" = '1 1 1 1 1 1 1 1 1 1' ] || fail "did not give hc 10 seconds to send /exit: $(sleeps)"
  [ ! -e "$TMP/send-typed" ] || fail "waited for the send held back"
  [ ! -e "$TMP/send-held" ] || ! kill -0 "$(cat "$TMP/send-held")" 2>/dev/null || fail "left the send held back running"
  ! grep -Eq '^kill |^app do ' "$TMP/hc-calls.log" || fail "closed the tab with /exit held back: $(close_order)"
  case $out in
    *"hc still held /exit back after 10 seconds, as it does while someone writes in t1, so the session there is left as it is"*"Left ABC-122's write-up session as it is, and its tab open") ;;
    *) fail "did not say it left the session with /exit held back: $out" ;;
  esac
  # Someone sends their answer as hc holds /exit back: the agent works on it
  # at the second look.
  park_hold_then working
  out=$(park_close_runs "$PARK_RUN") || fail "the close exited non-zero once the agent took what was sent: $out"
  [ "$(sleeps)" = '1 1' ] || fail "did not stop the send once the agent took what was sent: $(sleeps)"
  [ ! -e "$TMP/send-typed" ] || fail "waited for the send held back once the agent took what was sent"
  [ ! -e "$TMP/send-held" ] || ! kill -0 "$(cat "$TMP/send-held")" 2>/dev/null || fail "left the send held back running"
  ! grep -Eq '^kill |^app do ' "$TMP/hc-calls.log" || fail "closed the tab of the agent that took what was sent: $(close_order)"
  case $out in
    *"t1 is working while hc held /exit back, as once someone sends something there, so the session there is left as it is"*"Left ABC-122's write-up session as it is, and its tab open") ;;
    *) fail "did not say it left the agent that took what was sent: $out" ;;
  esac
  # The agent exits by itself as hc holds /exit back.
  park_hold_then shell
  out=$(park_close_runs "$PARK_RUN") || fail "the close exited non-zero once the agent exited by itself: $out"
  [ ! -e "$TMP/send-typed" ] || fail "waited for the send held back once the agent had exited"
  [ ! -e "$TMP/send-held" ] || ! kill -0 "$(cat "$TMP/send-held")" 2>/dev/null || fail "left the send held back running once the agent had exited"
  grep -qx 'app do tab.close {"id":"tb-ABC-122"}' "$TMP/hc-calls.log" || fail "did not close the tab once the agent had exited: $(close_order)"
  # A hung agent, which Esc ends but leaves working, as when Esc is written
  # into its transcript: given 5 seconds, it gets /exit, and while hc holds
  # /exit back the close goes on waiting for the send, which goes through at
  # the second second, then closes the tab. One that writes go meanwhile, as
  # an answer it takes does, has the send stopped, and is left as it is.
  local row
  for row in 'Esc leaves it working' 'an answer taken as hc holds /exit back'; do
    park_hung
    if [ "$row" = 'Esc leaves it working' ]; then
      stand_in "$TMP/bin/sleep" <<EOF
#!/usr/bin/env bash
echo "\$*" >> "$TMP/sleep-calls.log"
[ "\$(grep -c '' "$TMP/sleep-calls.log")" = 7 ] || exit 0
: > "$TMP/draft-sent"
n=0
while [ ! -s "$TMP/send-held" ] && [ "\$n" -lt 200 ]; do /bin/sleep 0.05; n=\$((n + 1)); done
while kill -0 "\$(cat "$TMP/send-held")" 2>/dev/null && [ "\$n" -lt 400 ]; do /bin/sleep 0.05; n=\$((n + 1)); done
EOF
    else
      stand_in "$TMP/bin/sleep" <<EOF
#!/usr/bin/env bash
echo "\$*" >> "$TMP/sleep-calls.log"
[ "\$(grep -c '' "$TMP/sleep-calls.log")" != 6 ] || printf 'go %s t1\n' "\$(/bin/date +%s)" > "$(turn_file demo ABC-122 write-up)"
EOF
    fi
    out=$(park_close_runs "$PARK_RUN") || fail "$row: the close exited non-zero for a hung agent: $out"
    grep -qx 'keys t1 esc' "$TMP/hc-calls.log" || fail "$row: did not press Esc for the hung agent: $(close_order)"
    if [ "$row" = 'Esc leaves it working' ]; then
      [ "$(sleeps)" = '1 1 1 1 1 1 1' ] || fail "$row: did not give the agent 5 seconds after Esc, then wait 2 for the send: $(sleeps)"
      [ -e "$TMP/send-typed" ] || fail "$row: stopped the send of /exit to the hung agent"
      grep -qx 'app do tab.close {"id":"tb-ABC-122"}' "$TMP/hc-calls.log" || fail "$row: did not close the tab once the agent had exited: $(close_order) $out"
      case $out in *"t1 looks hung"*"Esc"*"ending the session in t1 with /exit"*) ;; *) fail "$row: did not say it pressed Esc, then sent /exit: $out" ;; esac
    else
      [ "$(sleeps)" = '1 1 1 1 1 1' ] || fail "$row: did not stop the send once the agent wrote go: $(sleeps)"
      [ ! -e "$TMP/send-typed" ] || fail "$row: waited for the send held back once the agent wrote go"
      ! grep -Eq '^kill |^app do ' "$TMP/hc-calls.log" || fail "$row: closed the tab of the agent that wrote go: $(close_order)"
      case $out in
        *"t1 is working while hc held /exit back, as once someone sends something there, so the session there is left as it is"*) ;;
        *) fail "$row: did not say it left the agent that wrote go: $out" ;;
      esac
    fi
    [ ! -e "$TMP/send-held" ] || ! kill -0 "$(cat "$TMP/send-held")" 2>/dev/null || fail "$row: left the send held back running"
  done
}

# For case_a_parking_close_stops_an_exit_hc_holds_back: t1's write-up agent
# hung, as hang_state reads it: working with no sign of work for 11 minutes,
# its turn going on with no tool of its open, its transcript written as long
# ago, and its command line carrying the write-up turn hooks. Once Esc is
# pressed it is still working, and once /exit is typed its shell is back.
# The calls and the sleeps are logged afresh.
park_hung() {
  rm -f "$TMP/send-held" "$TMP/send-typed" "$TMP/draft-sent" "$TMP/sleep-calls.log"
  close_term t1 claude:ABC-122:write-up
  jq -c --argjson ms "$((($(date +%s) - 660) * 1000))" '.status = {app: "claude-code", state: "working"} | .status_ms = $ms' \
    "$TMP/hc-get-t1.json" > "$TMP/hc-get-t1.new" && mv "$TMP/hc-get-t1.new" "$TMP/hc-get-t1.json"
  turn_at ABC-122 write-up go t1 690
  turn_tools ABC-122 write-up pre 700 t1 post 660 t1
  perl -e 'utime $ARGV[0], $ARGV[0], $ARGV[1] or exit 1' "$(($(date +%s) - 680))" "$(write_transcript "$PARK_WRITE" "$P/demo")" ||
    fail "could not date the write-up session's transcript"
  close_term t1 working after-keys
  close_term t1 shell after-send
  : > "$TMP/hc-calls.log"
}

# For case_a_parking_close_stops_an_exit_hc_holds_back: t1's agent done with
# its turn once waited for, then, at the second second the close sleeps while
# hc holds /exit back, $1 as close_term takes it, with the calls and sleeps
# logged afresh.
#   park_hold_then <working | shell>
park_hold_then() {
  rm -f "$TMP/send-held" "$TMP/send-typed" "$TMP/sleep-calls.log"
  close_term t1 done after-wait
  close_term t1 "$1" later
  stand_in "$TMP/bin/sleep" <<EOF
#!/usr/bin/env bash
echo "\$*" >> "$TMP/sleep-calls.log"
[ "\$(grep -c '' "$TMP/sleep-calls.log")" != 2 ] || mv "$TMP/hc-get-t1.later.json" "$TMP/hc-get-t1.json"
EOF
  : > "$TMP/hc-calls.log"
}

# While the close that parks a card waits, the card is closing, not parked:
# its tab may yet close, with whatever runs in it. `task resume` refuses it,
# saying why, whether its tab is closed or holds only its shell, and opens,
# starts and types nothing, and `task log` gives it parked false. Once the
# close has ended, the card is parked, and `task resume` brings it back,
# though closes still wait that park another card, or a card of the same ID
# in another space, each named after its own question.
case_nothing_resumes_a_card_while_its_session_is_put_away() {
  park_demo
  [ -n "$PARK_RUN" ] || return
  claude_links_made
  agent_stub claude
  local out
  # The agent has exited, and the tab is closed.
  core_terminals
  herdr_tabs
  close_waits ABC-122 '' "$PARK_ID"
  : > "$TMP/herdr-calls.log"; : > "$TMP/hc-calls.log"
  out=$(unset HC_TERMINAL_ID; "$E" task resume demo ABC-122 2>&1) && fail "task resume exited zero while the close waited: $out"
  case $out in
    *"ABC-122's write-up session is being put away: a task close waits in herdr-core for its agent's turn to end, and its tab may close yet. Try again once it has ended. Nothing was changed.") ;;
    *) fail "task resume did not say the session is being put away: $out" ;;
  esac
  [ "$(tab_calls)" = 0 ] && ! grep -Eq '^(run|send) ' "$TMP/hc-calls.log" || fail "task resume opened, started or typed something: $(hc_calls)"
  out=$("$E" task log demo --json) || fail "task log --json exited non-zero"
  [ "$(jq -c '[.cards[] | select(.card == "ABC-122") | .parked]' <<< "$out" 2>&1)" = '[false]' ] ||
    fail "task log gives the card as parked while the close waits: $(jq -c '.cards[] | select(.card == "ABC-122")' <<< "$out" 2>&1)"
  # The tab holds only its shell, and the card list's Close waits to put it
  # away.
  core_terminals ABC-122:t1
  herdr_tabs ABC-122:t1
  close_term t1 shell
  close_waits ABC-122
  : > "$TMP/hc-calls.log"
  out=$(unset HC_TERMINAL_ID; "$E" task resume demo ABC-122 2>&1) && fail "task resume exited zero with its shell in the tab while the close waited: $out"
  ! grep -Eq '^(run|send) ' "$TMP/hc-calls.log" || fail "task resume typed into the tab's shell: $(hc_calls)"
  # The close has ended, while others wait for ABC-7 of demo and ABC-122 of
  # another space.
  close_ends ABC-122
  core_terminals
  herdr_tabs
  local when other
  when=$(date -u +%Y-%m-%dT%H:%M:%SZ)
  for other in "demo ABC-7" "elsewhere ABC-122"; do
    set -- $other
    store_q "insert into handoffs (at, space, card, step, status, next) values ('$when', '$1', '$2', 'define', 'done', 'plan');" >/dev/null
    close_waits "$2" '' "$(store_q "select max(id) from handoffs where space = '$1' and card = '$2'")"
  done
  : > "$TMP/herdr-calls.log"
  out=$("$E" task log demo --json) || fail "task log --json exited non-zero"
  [ "$(jq -c '[.cards[] | select(.card == "ABC-122") | .parked]' <<< "$out" 2>&1)" = '[true]' ] ||
    fail "task log does not give the card as parked once the close ended: $(jq -c '.cards[] | select(.card == "ABC-122")' <<< "$out" 2>&1)"
  out=$(unset HC_TERMINAL_ID; "$E" task resume demo ABC-122 2>&1) || fail "task resume exited non-zero once the close ended: $out"
  [ "$(tab_calls)" = 1 ] || fail "task resume did not open the card's tab: $(cat "$TMP/herdr-calls.log")"
}

# --asked takes a question's id, in digits, and is never given with
# --detach or --task: anything else gives the usage, with nothing asked of
# a terminal or tab.
case_task_close_asked_takes_a_question_id() {
  close_demo idle
  local args out
  for args in '--asked' '--asked x1' "--asked 1'" '--asked 1 --detach' '--asked 1 --task'; do
    : > "$TMP/hc-calls.log"
    # shellcheck disable=SC2086
    out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-122 $args 2>&1) && fail "task close $args exited zero: $out"
    case $out in *'or: ocnus task close <space> <card> [--write-up] --asked <question>'*) ;; *) fail "task close $args did not give its usage: $out" ;; esac
    ! grep -Eq '^(send|wait|kill|run) |^app do ' "$TMP/hc-calls.log" || fail "task close $args did something: $(hc_calls)"
  done
  out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-122 --asked '' 2>&1) && fail "task close with an empty --asked exited zero: $out"
}

# The close that parks a card holds a name of its own, for its question, so
# that no other close finds it taken: the card list's Close, with --detach on
# an agent whose turn goes on, starts its own close beside it, as `task
# start` and a research card's end do. Once the turn ends, the close that
# parks the card gives way to that one, which puts the session away: it
# sends no /exit, closes nothing, says why and exits 0. Before this change
# Close found the name taken, started nothing, and said the session was
# already waiting to be put away.
case_a_parking_close_holds_no_name_another_close_needs() {
  park_demo
  [ -n "$PARK_RUN" ] || return
  local out
  close_waits ABC-122 '' "$PARK_ID"
  out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-122 --detach 2>&1) || fail "Close exited non-zero beside the close that parks the card: $out"
  [ -n "$(close_run ABC-122)" ] || fail "Close started no close of its own beside the close that parks the card: $(cat "$TMP/hc-runs.jsonl") $out"
  case $out in *'already waiting'*) fail "Close took the close that parks the card for its own: $out" ;; esac
  # Close's own close waits, and the turn that asked ends.
  close_waits ABC-122
  close_term t1 done after-wait
  : > "$TMP/hc-calls.log"
  out=$(park_close_runs "$PARK_RUN") || fail "the close that parks the card exited non-zero beside Close's: $out"
  ! grep -Eq '^(send |kill )|^app do ' "$TMP/hc-calls.log" || fail "the close that parks the card did not give way to Close's: $(close_order)"
  case $out in
    *"another task close, ocnus-close-abc-122, puts ABC-122's session away, so the session in t1 is left as it is"*"Left ABC-122's write-up session as it is, and its tab open") ;;
    *) fail "did not say it gave way to Close's close: $out" ;;
  esac
}

# A card whose agent asked, then ended its turn with a background shell its
# session started still running, is parked all the same, though hc says the
# agent is working for as long as that shell runs: the turn hooks wrote stop
# from t1 after the question (turns.sh), so the close that parks the card
# reads the agent as idle, sends /exit, waits for the shell, and closes the
# tab, without ever waiting on the turn with hc wait. With the app closed,
# it ends the tab's terminal in herdr-core the same way. Before this change
# the close waited with hc wait for as long as the shell ran, which could be
# for ever.
case_a_parking_close_puts_away_an_ended_turn_while_a_shell_runs() {
  park_demo
  [ -n "$PARK_RUN" ] || return
  local out
  turn_at ABC-122 write-up stop t1
  # What hc would say once a wait came back: a wait is never asked for.
  close_term t1 done after-wait
  # /exit is read as the command, and Claude Code asks whether to stop the
  # shell, while hc says it started on /exit.
  : > "$TMP/hc-send-starts"
  close_term t1 shell after-keys
  exit_dialog_screen "$TMP/hc-read-t1.txt"
  : > "$TMP/hc-calls.log"
  out=$(park_close_runs "$PARK_RUN") || fail "the close exited non-zero: $out"
  [ "$(close_order)" = 'get t1 --json
send t1 /exit
get t1 --json
app do tab.close {"id":"tb-ABC-122"}
kill t1' ] || fail "did not send /exit to the agent whose turn had ended, wait for the shell, then close the tab, without waiting on the turn: $(close_order)"
  grep -qx 'keys t1 1' "$TMP/hc-calls.log" || fail "did not choose Exit and stop tasks: $(hc_calls)"
  close_left_the_rest
  case $out in *"Put away ABC-122's write-up session") ;; *) fail "did not say it put the session away: $out" ;; esac
  # With the app closed.
  write_up_tabs working
  close_term t1 done after-wait; close_term t1 shell after-keys
  app_closed
  : > "$TMP/hc-calls.log"; : > "$TMP/herdr-calls.log"
  out=$(park_close_runs "$PARK_RUN") || fail "the close exited non-zero with the app closed: $out"
  [ "$(close_order)" = 'get t1 --json
send t1 /exit
get t1 --json
kill t1' ] || fail "with the app closed, did not send /exit at once, then end the terminal once its shell was back: $(close_order)"
  grep -qx 'keys t1 1' "$TMP/hc-calls.log" || fail "with the app closed, did not choose Exit and stop tasks: $(hc_calls)"
  close_left_the_rest
}

# An agent whose turn is still going after it asked is waited on as before
# this change, however long hc says it is working: one that called a tool
# after its question, as one running a command in the foreground, whose
# turn file says go, and one that has written no stop since the question,
# as one still writing its reply, whose turn file has the stop of an older
# turn. The close that parks the card waits with hc wait, and sends /exit
# only once hc says the turn has ended. So does one whose session was
# started before the turn hooks, with no turn file at all, as park_demo's
# other cases show.
case_a_parking_close_waits_on_a_turn_that_goes_on() {
  park_demo
  [ -n "$PARK_RUN" ] || return
  local what out
  for what in 'go after the question' 'stop before the question'; do
    case $what in
      'go after the question') turn_at ABC-122 write-up go t1 ;;
      *) turn_at ABC-122 write-up stop t1 120 ;;
    esac
    write_up_tabs working
    close_term t1 done after-wait; close_term t1 shell after-send
    rm -f "$TMP/herdr-closed"
    : > "$TMP/hc-calls.log"
    out=$(park_close_runs "$PARK_RUN") || fail "the close exited non-zero ($what): $out"
    [ "$(close_order)" = 'get t1 --json
wait t1
get t1 --json
send t1 /exit
get t1 --json
app do tab.close {"id":"tb-ABC-122"}
kill t1' ] || fail "did not wait for the turn, then send /exit once it had ended ($what): $(close_order)"
    close_left_the_rest
  done
}

# The turn file speaks for the terminal it was written from alone. With a
# second agent in the card's tab, t5, which hc says is working and which
# wrote no stop of its own, beside t1, whose agent asked and ended its turn,
# the close that parks the card sends /exit to t1 without waiting on it, but
# waits for t5's turn with hc wait, and sends it /exit only once hc says
# that turn has ended. The card list's Close leaves such a tab to a close in
# herdr-core, sending nothing. Before this change's fix, one stop of the
# card's made every terminal of the tab idle, and t5 got /exit in the
# middle of its turn.
case_a_parking_close_waits_on_another_agent_in_the_tab() {
  park_demo
  [ -n "$PARK_RUN" ] || return
  local out log sent waited
  core_terminals ABC-122:t1,t5 ABC-2:t2 abc-122-x:t3
  herdr_tabs ABC-122:t1,t5 ABC-2:t2 abc-122-x:t3
  close_term t1 working; close_term t2 done; close_term t3 working; close_term t5 working
  turn_at ABC-122 write-up stop t1
  close_term t5 done after-wait
  : > "$TMP/hc-calls.log"; rm -f "$TMP/hc-runs.jsonl"
  out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-122 --detach 2>&1) || fail "Close exited non-zero: $out"
  [ -n "$(close_run ABC-122)" ] || fail "Close did not leave t5's turn to a close in herdr-core: $out"
  ! grep -Eq '^(send|kill) ' "$TMP/hc-calls.log" || fail "Close sent or ended something while t5 worked: $(hc_calls)"
  # The close that parks the card.
  close_term t1 shell after-send; close_term t5 shell after-send
  : > "$TMP/hc-calls.log"
  out=$(park_close_runs "$PARK_RUN") || fail "the close exited non-zero: $out"
  log=$(cat "$TMP/hc-calls.log")
  ! grep -qx 'wait t1' <<< "$log" || fail "waited on t1, whose turn had ended: $log"
  grep -qx 'send t1 /exit' <<< "$log" || fail "did not send /exit to t1: $log"
  waited=$(grep -nx -m 1 'wait t5' <<< "$log" | cut -d: -f1)
  sent=$(grep -nx -m 1 'send t5 /exit' <<< "$log" | cut -d: -f1)
  [ -n "$waited" ] && [ -n "$sent" ] && [ "$waited" -lt "$sent" ] ||
    fail "did not wait for t5's turn before sending it /exit: $log"
  case $out in *"Put away ABC-122's write-up session") ;; *) fail "did not say it put the session away: $out" ;; esac
}

# A card whose agent asked, then ended its turn with a background shell its
# session started still running, leaves no process of the session's behind
# once the close that parks it has put the session away. It is set up as
# case_a_parking_close_puts_away_an_ended_turn_while_a_shell_runs is, hc
# saying the agent is working while the turn file says stop, with a real
# process tree under the terminal (agent_tree). The agent exits on /exit
# itself, or waits at Claude Code's exit dialog, as it does while background
# work runs there, until the close presses 1, Exit and stop tasks, once.
# Either way it exits alone, as Claude Code exits without ending its
# background shells, which leaves the sleep running with no parent of the
# session's. The close stops it, leaves running a sleep that is not under
# the agent, and closes the tab. Before this change the session's sleep was
# left running, and before LAB-545 the close pressed nothing at the dialog
# and left the tab open with the agent and its sleep running.
case_a_parking_close_leaves_no_shell_of_the_session_running() {
  park_demo
  [ -n "$PARK_RUN" ] || return
  local how out other
  for how in 'on /exit' 'at the exit dialog'; do
    write_up_tabs working
    rm -f "$TMP"/hc-read-t1*.txt "$TMP"/hc-get-t1.after-*.json "$TMP/hc-send-ends-t1" "$TMP/hc-keys-ends-t1" \
      "$TMP/term.pid" "$TMP/agent.pid" "$TMP/shell.pid"
    agent_tree
    [ -n "$SHELL_PID" ] || { fail "could not start the agent's process tree ($how)"; return; }
    other=$(/bin/sleep 300 </dev/null >/dev/null 2>&1 & echo $!)
    turn_at ABC-122 write-up stop t1
    term_pids "$TMP/hc-get-t1.json" "$TERM_PID" "$AGENT_PID"
    if [ "$how" = 'on /exit' ]; then
      close_term t1 shell after-send
      term_pids "$TMP/hc-get-t1.after-send.json" "$TERM_PID" "$TERM_PID"
      printf '%s\n' "$AGENT_PID" > "$TMP/hc-send-ends-t1"
    else
      close_term t1 idle after-send
      term_pids "$TMP/hc-get-t1.after-send.json" "$TERM_PID" "$AGENT_PID"
      exit_dialog_screen "$TMP/hc-read-t1.after-send.txt"
      close_term t1 shell after-keys
      term_pids "$TMP/hc-get-t1.after-keys.json" "$TERM_PID" "$TERM_PID"
      printf '%s\n' "$AGENT_PID" > "$TMP/hc-keys-ends-t1"
    fi
    : > "$TMP/hc-calls.log"
    out=$(park_close_runs "$PARK_RUN") || fail "the close exited non-zero ($how): $out"
    grep -qx 'send t1 /exit' "$TMP/hc-calls.log" || fail "did not send /exit to t1 ($how): $(hc_calls)"
    if [ "$how" = 'on /exit' ]; then
      ! grep -q '^keys ' "$TMP/hc-calls.log" || fail "pressed a key though the agent exited on /exit: $(hc_calls)"
    else
      [ "$(grep -c '^keys ' "$TMP/hc-calls.log")" = 1 ] && grep -qx 'keys t1 1' "$TMP/hc-calls.log" ||
        fail "did not press 1 once in t1 at the exit dialog: $(hc_calls)"
    fi
    proc_ends "$AGENT_PID" || fail "the stand-in did not end the agent, $AGENT_PID ($how)"
    proc_ends "$SHELL_PID" || fail "left the session's background shell, $SHELL_PID, running ($how): $out"
    proc_runs "$other" || fail "stopped $other, which is not under the agent ($how): $out"
    grep -qxF "  agent     stopping what the session in t1 left running: $SHELL_PID" <<< "$out" ||
      fail "did not say it stopped the session's background shell, $SHELL_PID, alone ($how): $out"
    grep -qxF 'app do tab.close {"id":"tb-ABC-122"}' "$TMP/hc-calls.log" || fail "did not close the tab ($how): $(hc_calls)"
    case $out in *"Put away ABC-122's write-up session") ;; *) fail "did not say it put the session away ($how): $out" ;; esac
    kill "$other" "$SHELL_PID" "$AGENT_PID" "$TERM_PID" 2>/dev/null || true
  done
}
