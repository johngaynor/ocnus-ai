# Tests for the retries (cli/lib/retry.sh): ocnus's watch types continue
# into a card's agent that hit an API error waiting can fix, 1, 5 and 15
# minutes after its latest error, 3 retries in all, and never for an error
# waiting can't fix. Sourced by test/run.sh.

# What the task areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/task.sh"

# The space demo, with stand-ins for hc, gh and sleep, and ABC-1's define
# recorded, so that the store is there. Nothing has woken a watch.
retry_demo() {
  space_made demo
  stub_core
  stub_gh
  stub_sleep
  printf 'step: define\nstatus: done\nnext: plan\nsummary: Did it.\n' |
    "$E" task handoff demo ABC-1 >/dev/null 2>&1 || fail "could not record ABC-1's define"
}

# ABC-1's latest hand-off is at the step $1, recorded $2 seconds ago, or an
# hour ago when it is not given, and its agent is in its tab for that step,
# in the terminal t1, which hc says is $3, error when it is not given: the
# write-up tab, ABC-1, at plan, and the task's tab, abc-1-x, at build. The
# Herdr app is $4, running or stopped, and running when it is not given. A
# close waits for the agent's session with closing as $5, and no tab is
# open with closed as $3.
#   retry_card <plan | build> [<seconds ago>] [<what hc says>] [running | stopped] [closing]
retry_card() {
  local tab=ABC-1 build=''
  [ "$1" = plan ] || tab=abc-1-x build=build
  store_q "delete from handoffs where card = 'ABC-1' and step != 'define';
    insert into handoffs (at, space, card, step, status, next, summary)
      values (strftime('%Y-%m-%dT%H:%M:%SZ', 'now', '-${2:-3600} seconds'), 'demo', 'ABC-1', '$1', 'done',
        '$([ "$1" = plan ] && echo breakdown || echo review)', 'Did it.');" >/dev/null
  rm -f "$TMP/hc-ls.json" "$TMP"/hc-get-t1*.json "$TMP"/hc-live-*
  if [ "${3:-error}" = closed ]; then
    core_terminals
    herdr_tabs
  else
    core_terminals "$tab:t1"
    hc_term t1 "${3:-error}"
    herdr_tabs "$tab:t1"
  fi
  [ "${5:-}" != closing ] || close_waits ABC-1 $build
  herdr_as "${4:-running}"
  rm -f "$TMP/hc-calls.log" "$TMP/hc-callers.log" "$TMP/sleep-calls.log"
}

# The phase a step's agent runs in.
retry_phase() { if [ "$1" = plan ]; then printf 'write-up'; else printf 'build'; fi; }

# What the watch typed into a terminal, a line each, as hc was asked.
retry_sends() { grep '^send ' "$TMP/hc-calls.log" 2>/dev/null || true; }

# ABC-1's messages, each as its text, a bar and its sender, oldest first.
retry_messages() {
  [ "$(store_q "select count(*) from sqlite_master where type = 'table' and name = 'messages'")" = 1 ] || return 0
  store_q "select text || '|' || coalesce(sender, '') from messages where card = 'ABC-1' order by id"
}

# The types of error a retry is for, and the types Claude Code names that it
# is not for.
RETRY_YES='server_error overloaded rate_limit max_output_tokens unknown'
RETRY_NO='authentication_failed billing_error invalid_request oauth_org_not_allowed account_on_hold model_not_found verification_required cloud_credential_error'

# A card's agent whose turn ended on an error waiting can fix, 61 seconds
# ago, at plan, in the write-up phase, or at build, in the build phase, with
# the Herdr app running or stopped: a pass of ocnus's watch types continue
# into its terminal once, as the human's words are typed, without the
# watch's own HC_TERMINAL_ID, counts the retry, and records it as a message
# from ocnus's watch, which the card's log shows. It is the first case in
# which ocnus's watch types into an agent with an error. Nothing is typed
# for an error 30 seconds old, which is kept for later; for an agent that
# has left the error, as hc saying working, its turn file saying go since,
# its tab closed or another error in another terminal; while a close waits
# for its session, which is kept; in a space whose retries are off, which
# keeps it too; or for an error of any type waiting can't fix. An .error whose agent has left the error, but for the go, is
# removed, so that the watch does not run on for it.
case_task_merges_retries_an_agent_that_hit_an_error() {
  retry_demo
  local row step herdr type phase f out i=0
  set -- $RETRY_YES
  for row in 'plan running' 'plan stopped' 'build running' 'build stopped' 'build running'; do
    step=${row%% *} herdr=${row#* } type=$1
    shift
    phase=$(retry_phase "$step") f=$(turn_file demo ABC-1 "$phase")
    rm -rf "$HOME/.config/ocnus/turns"
    retry_card "$step" 3600 error "$herdr"
    turn_error ABC-1 "$phase" "$type" t1 61
    merges --once
    [ "$MERGES_CODE" = 0 ] || fail "$row, $type: the pass exited $MERGES_CODE: $MERGES_OUT"
    [ "$(retry_sends)" = 'send t1 -- continue' ] || fail "$row, $type: did not type continue into t1 once: $(retry_sends)"
    grep -qx 'send t1 -' "$TMP/hc-callers.log" || fail "$row, $type: typed it as the watch's terminal's message: $(cat "$TMP/hc-callers.log")"
    case $(cat "$f.retries" 2>&1) in "1 "[0-9]*) ;; *) fail "$row, $type: did not count retry 1: $(cat "$f.retries" 2>&1)" ;; esac
    i=$((i + 1))
    [ "$(retry_messages | grep -c '')" = "$i" ] && [ "$(retry_messages | tail -n 1)" = "continue|ocnus's watch, retry 1 of 3" ] ||
      fail "$row, $type: did not record the retry as ocnus's watch's: $(retry_messages)"
    out=$("$E" task log demo ABC-1 2>&1)
    grep -Eq "  message    sent to the agent by ocnus's watch, retry 1 of 3\$" <<< "$out" && grep -qx '    text: continue' <<< "$out" ||
      fail "$row, $type: the card's log does not show the retry: $out"
    out=$("$E" task log demo ABC-1 --json 2>&1)
    [ "$(jq -c '[.messages[-1] | .text, .sender]' <<< "$out")" = "[\"continue\",\"ocnus's watch, retry 1 of 3\"]" ] ||
      fail "$row, $type: --json does not give the retry's sender: $(jq -c .messages <<< "$out")"
  done

  # Nothing typed: each row's name says why, then whether the .error stays.
  for row in 'too soon|kept' 'hc says working|gone' 'go since the error|kept' 'tab closed|gone' \
      'another terminal in error|gone' 'a close waits|kept' 'retries off in the space|kept'; do
    rm -rf "$HOME/.config/ocnus/turns"
    rm -f "$P/demo/retry"
    f=$(turn_file demo ABC-1 build)
    case ${row%|*} in
      'too soon') retry_card build; turn_error ABC-1 build server_error t1 30 ;;
      'hc says working') retry_card build 3600 working; turn_error ABC-1 build server_error t1 61 ;;
      'go since the error') retry_card build; turn_error ABC-1 build server_error t1 61; turn_at ABC-1 build go t1 ;;
      'tab closed') retry_card build 3600 closed; turn_error ABC-1 build server_error t1 61 ;;
      'another terminal in error') retry_card build; turn_error ABC-1 build server_error t2 61 ;;
      'a close waits') retry_card build 3600 error running closing; turn_error ABC-1 build server_error t1 61 ;;
      'retries off in the space') retry_card build; turn_error ABC-1 build server_error t1 61; printf 'off\n' > "$P/demo/retry" ;;
    esac
    merges --once
    [ "$MERGES_CODE" = 0 ] || fail "${row%|*}: the pass exited $MERGES_CODE: $MERGES_OUT"
    [ -z "$(retry_sends)" ] || fail "${row%|*}: typed into the agent: $(retry_sends)"
    [ ! -e "$f.retries" ] || fail "${row%|*}: counted a retry: $(cat "$f.retries")"
    if [ "${row#*|}" = kept ]; then
      [ -e "$f.error" ] || fail "${row%|*}: removed the .error, which a later pass retries"
    else
      [ ! -e "$f.error" ] || fail "${row%|*}: kept the .error of an agent that has left the error"
    fi
  done
  rm -f "$P/demo/retry"

  # An error waiting can't fix, at plan and at build.
  for type in $RETRY_NO; do
    for step in plan build; do
      rm -rf "$HOME/.config/ocnus/turns"
      retry_card "$step"
      turn_error ABC-1 "$(retry_phase "$step")" "$type" t1 3600
      merges --once
      [ "$MERGES_CODE" = 0 ] || fail "$type, $step: the pass exited $MERGES_CODE: $MERGES_OUT"
      [ -z "$(retry_sends)" ] || fail "$type, $step: retried an error waiting can't fix: $(retry_sends)"
    done
  done
  [ "$(retry_messages | grep -c '')" = "$i" ] || fail "recorded a message it did not send: $(retry_messages)"
}

# Each retry waits from the agent's latest error: the second 5 minutes, the
# third 15, and none goes once 3 have been made. Each row: the retries made
# before, how long ago the last of them was, how many seconds old the error
# is, then the retry it types, or none. A hand-off newer than the last
# retry starts the count afresh, so the error after it gets retry 1 again,
# as does an error after a hand-off with retries left. The watch sleeps
# only until the next retry when that comes sooner than its minute, and
# runs on while one is left, with no card waiting on its merge; once none
# is left, it ends.
RETRY_SPACING='0|-|45|none
0|-|61|1
1|400|285|none
1|400|301|2
2|1000|885|none
2|1000|901|3
3|2000|5000|none
3 after a hand-off|600|61|1
2 after a hand-off|600|61|1'
case_task_merges_spaces_the_retries() {
  retry_demo
  local made last age want f out n
  f=$(turn_file demo ABC-1 build)
  while IFS='|' read -r made last age want; do
    rm -rf "$HOME/.config/ocnus/turns"
    case $made in
      *'after a hand-off') retry_card build 120 ;;
      *) retry_card build ;;
    esac
    turn_error ABC-1 build rate_limit t1 "$age"
    n=${made%% *}
    [ "$n" = 0 ] || turn_retries ABC-1 build "$n" "$last"
    merges --once
    [ "$MERGES_CODE" = 0 ] || fail "$made made, error ${age}s old: the pass exited $MERGES_CODE: $MERGES_OUT"
    if [ "$want" = none ]; then
      [ -z "$(retry_sends)" ] || fail "$made made, error ${age}s old: retried too soon: $(retry_sends)"
    else
      [ "$(retry_sends)" = 'send t1 -- continue' ] || fail "$made made, error ${age}s old: did not retry: $(retry_sends)"
      case $(cat "$f.retries") in "$want "[0-9]*) ;; *) fail "$made made, error ${age}s old: did not count retry $want: $(cat "$f.retries")" ;; esac
      case $MERGES_OUT in *"retry $want of 3"*) ;; *) fail "$made made, error ${age}s old: did not say retry $want: $MERGES_OUT" ;; esac
    fi
  done <<< "$RETRY_SPACING"

  # The sleep: the first retry is due in 40 seconds, so the watch sleeps no
  # more than that, and runs on, with no card waiting on its merge.
  rm -rf "$HOME/.config/ocnus/turns"
  retry_card build
  turn_error ABC-1 build server_error t1 20
  stub_sleep_ends_at 1
  out=$(HC_TERMINAL_ID=t9 "$E" task merges 2>&1) || fail "the watch exited non-zero with a retry to come: $out"
  case $(sleeps) in [1-9] | [123][0-9] | 40) ;; *) fail "slept '$(sleeps)', not until the retry 40 seconds on" ;; esac
  # A retry 5 minutes on: it sleeps its minute.
  turn_retries ABC-1 build 1 30
  rm -f "$TMP/sleep-calls.log"
  out=$(HC_TERMINAL_ID=t9 "$E" task merges 2>&1) || fail "the watch exited non-zero with a retry 5 minutes on: $out"
  [ "$(sleeps)" = 60 ] || fail "slept '$(sleeps)', not its minute, with the retry minutes away"
  # None left: the watch ends after its pass.
  turn_retries ABC-1 build 3 30
  rm -f "$TMP/sleep-calls.log"
  out=$(HC_TERMINAL_ID=t9 "$E" task merges 2>&1) || fail "the watch exited non-zero with no retry left: $out"
  [ -z "$(sleeps)" ] || fail "the watch slept with no retry left: $(sleeps)"
}
