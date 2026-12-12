# Tests for the retries (cli/lib/retry.sh): ocnus's watch types continue
# into a card's agent that hit an API error waiting can fix, 1, 5 and 15
# minutes after its latest error, 3 retries in all, and never for an error
# waiting can't fix, and presses Esc in a hung agent, then types continue,
# 1, 5 and 15 minutes after it is counted as hung, on the same count.
# Sourced by test/run.sh.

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
# The keys the watch pressed in a terminal, a line each, as hc was asked.
retry_keys() { grep '^keys ' "$TMP/hc-calls.log" 2>/dev/null || true; }

# ABC-1's agent at the step $1 hung, as hang_state reads it, for $2 seconds:
# hc says t1 is working, its status unchanged that long, its command line
# carrying the turn hooks of the step's phase (turn_argv); its turn file
# says go from t1, written as the tool call it made began, 40 seconds
# before that, and the .tools file says that call ended $2 seconds ago,
# with none of t1's open. Once Esc is pressed, hc says t1 is $3: idle, when
# it is not given, as once the turn has stopped, or working. Run it after
# retry_card, which lists t1 in the step's tab.
#   retry_hung <plan | build> <seconds quiet> [idle | working]
retry_hung() {
  local phase
  phase=$(retry_phase "$1")
  hc_term t1 "${3:-idle}" '' "claude:ABC-1:$phase"
  mv "$TMP/hc-get-t1.json" "$TMP/hc-get-t1.after-keys.json"
  hc_term t1 working '' "claude:ABC-1:$phase" "$2"
  turn_at ABC-1 "$phase" go t1 "$(($2 + 40))"
  turn_tools ABC-1 "$phase" pre "$(($2 + 40))" t1 post "$2" t1
}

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

# A card's agent hung, as hang_state reads it, for 661 seconds, a minute
# past the 10 that count it hung, at plan, in the write-up phase, or at
# build, in the build phase, with the Herdr app running or stopped: a pass
# of ocnus's watch presses Esc in its terminal once, as typed there, without
# the watch's own HC_TERMINAL_ID, then, once hc says the agent is idle,
# types continue into it, counts the try in the count it shares with the
# error retries, and records it as a message from ocnus's watch, which the
# card's log shows. It is the first case in which the watch presses a key in
# an agent. Once Esc is pressed, continue is not typed while hc says the
# agent is still working, nor while hc refuses it, nor once its turn file
# says a newer go, as the human's prompt writes: the try is counted and
# recorded as Esc alone, and a later pass that finds the agent idle, its
# turn file as it was, types continue then, once.
# Nothing is pressed for an agent hung 630 seconds, whose try is still to
# come; for one that has moved on, as one whose turn file was written since
# or whose tool call ended since; for one hc says is idle, as after the
# human's own Esc, which writes the .calm file that has the watch pass over
# it until its turn file changes; while a close waits for its session; in a
# space whose retries are off; or for a card another machine holds, which
# is passed over too.
case_task_merges_recovers_a_hung_agent() {
  retry_demo
  local row step herdr phase f out i=0
  for row in 'plan running' 'plan stopped' 'build running' 'build stopped'; do
    step=${row%% *} herdr=${row#* }
    phase=$(retry_phase "$step") f=$(turn_file demo ABC-1 "$phase")
    rm -rf "$HOME/.config/ocnus/turns"
    retry_card "$step" 3600 working "$herdr"
    retry_hung "$step" 661
    merges --once
    [ "$MERGES_CODE" = 0 ] || fail "$row: the pass exited $MERGES_CODE: $MERGES_OUT"
    [ "$(retry_keys)" = 'keys t1 esc' ] || fail "$row: did not press Esc in t1 once: $(retry_keys)"
    grep -qx 'keys t1 -' "$TMP/hc-callers.log" || fail "$row: pressed it as the watch's terminal: $(cat "$TMP/hc-callers.log")"
    [ "$(retry_sends)" = 'send t1 -- continue' ] || fail "$row: did not type continue into t1 once: $(retry_sends)"
    awk '/^keys /{k=NR} /^send /{s=NR} END{exit !(k && s && k < s)}' "$TMP/hc-calls.log" ||
      fail "$row: did not press Esc before it typed continue: $(cat "$TMP/hc-calls.log")"
    case $(cat "$f.retries" 2>&1) in "1 "[0-9]*) ;; *) fail "$row: did not count try 1: $(cat "$f.retries" 2>&1)" ;; esac
    case $MERGES_OUT in *"pressed Esc in ABC-1's agent"*"then typed continue: retry 1 of 3 after a hang"*) ;;
      *) fail "$row: did not say it pressed Esc and typed continue: $MERGES_OUT" ;; esac
    i=$((i + 1))
    [ "$(retry_messages | grep -c '')" = "$i" ] && [ "$(retry_messages | tail -n 1)" = "continue|ocnus's watch, retry 1 of 3 after a hang" ] ||
      fail "$row: did not record the try as ocnus's watch's: $(retry_messages)"
    out=$("$E" task log demo ABC-1 2>&1)
    grep -Eq "  message    sent to the agent by ocnus's watch, retry 1 of 3 after a hang\$" <<< "$out" && grep -qx '    text: continue' <<< "$out" ||
      fail "$row: the card's log does not show the try: $out"
  done

  # Once Esc is pressed, continue is held back: each row's name says why,
  # then the try, then what a later pass types once hc says the agent is
  # idle. The watch's own Esc is not taken for the human's: while the turn
  # file holds the line it held before that Esc, the later pass types
  # continue, once, though the 3 tries are spent, and a pass after that
  # types nothing more. A prompt taken while tell_interrupt waits moved the
  # turn file on, so no continue is held back for it: its count has no esc,
  # and once the human presses Esc on that turn, 700 seconds on, the later
  # pass types nothing and passes over the agent, though the prompt's go
  # was written in the wait, before the pass took the time again.
  local try='' later='' mark='' stamp='' word='' held='' why=''
  for row in 'hc still says working|1|continue' 'hc refuses the send|1|continue' \
      'a prompt taken since|1|none' 'the third try, hc still says working|3|continue'; do
    IFS='|' read -r row try later <<< "$row"
    rm -rf "$HOME/.config/ocnus/turns"
    f=$(turn_file demo ABC-1 build)
    retry_card build 3600 working
    case $row in
      'hc still says working') retry_hung build 661 working ;;
      'hc refuses the send') retry_hung build 661; : > "$TMP/hc-send-fails" ;;
      'a prompt taken since')
        retry_hung build 661
        stand_in "$TMP/hc-real" < "$TMP/bin/hc"
        stand_in "$TMP/bin/hc" <<EOF
#!/usr/bin/env bash
[ "\$1" != keys ] || printf 'go %s t1\n' "\$(date +%s)" > "$f"
[ "\$1" != wait ] || /bin/sleep 1
exec "$TMP/hc-real" "\$@"
EOF
        ;;
      'the third try, hc still says working') turn_retries ABC-1 build 2 2000; retry_hung build 1501 working ;;
    esac
    merges --once
    [ "$row" != 'a prompt taken since' ] || stand_in "$TMP/bin/hc" < "$TMP/hc-real"
    rm -f "$TMP/hc-send-fails"
    [ "$MERGES_CODE" = 0 ] || fail "$row: the pass exited $MERGES_CODE: $MERGES_OUT"
    [ "$(retry_keys)" = 'keys t1 esc' ] || fail "$row: did not press Esc in t1 once: $(retry_keys)"
    [ "$(retry_sends)" = "$([ "$row" = 'hc refuses the send' ] && echo 'send t1 -- continue')" ] ||
      fail "$row: typed continue all the same: $(retry_sends)"
    held=' esc' why='holds continue back, since'
    [ "$later" = continue ] || held='' why='types no continue, since its turn file says it took a prompt since Esc'
    case $(cat "$f.retries" 2>&1) in "$try "[0-9]*[0-9]"$held") ;; *) fail "$row: did not count try $try as Esc alone: $(cat "$f.retries" 2>&1)" ;; esac
    case $MERGES_OUT in *"pressed Esc in ABC-1's agent, t1, which looked hung, and $why"*"retry $try of 3 after a hang"*) ;;
      *) fail "$row: did not say why it typed no continue: $MERGES_OUT" ;; esac
    i=$((i + 1))
    [ "$(retry_messages | grep -c '')" = "$i" ] && [ "$(retry_messages | tail -n 1)" = "Esc|ocnus's watch, retry $try of 3 after a hang" ] ||
      fail "$row: did not record the try as Esc alone: $(retry_messages)"

    # A later pass, with hc saying the agent is idle. The human's prompt
    # had its turn, and they pressed Esc on it, 700 seconds on.
    rm -f "$TMP/hc-calls.log" "$TMP/hc-callers.log"
    hc_term t1 idle '' claude:ABC-1:build 5
    if [ "$later" = none ]; then
      read -r mark stamp word < "$f"; printf '%s %s %s\n' "$mark" "$((stamp - 700))" "$word" > "$f"
      read -r mark stamp word < "$f.retries"; printf '%s %s%s\n' "$mark" "$((stamp - 700))" "${word:+ $word}" > "$f.retries"
      rm -f "$f.tools"
    fi
    merges --once
    [ "$MERGES_CODE" = 0 ] || fail "$row, later: the pass exited $MERGES_CODE: $MERGES_OUT"
    [ -z "$(retry_keys)" ] || fail "$row, later: pressed a key again: $(retry_keys)"
    if [ "$later" = continue ]; then
      [ ! -e "$f.calm" ] || fail "$row, later: took the watch's own Esc for the human's, and passed over the agent: $(cat "$f.calm")"
      [ "$(retry_sends)" = 'send t1 -- continue' ] || fail "$row, later: did not type continue once the agent stopped: $(retry_sends) $MERGES_OUT"
      grep -qx 'send t1 -' "$TMP/hc-callers.log" || fail "$row, later: typed it as the watch's terminal's message: $(cat "$TMP/hc-callers.log")"
      case $(cat "$f.retries" 2>&1) in "$try "[0-9]*[0-9]) ;; *) fail "$row, later: did not keep try $try, its continue sent: $(cat "$f.retries" 2>&1)" ;; esac
      case $MERGES_OUT in *"typed continue into ABC-1's agent"*"retry $try of 3 after a hang"*) ;;
        *) fail "$row, later: did not say it typed continue: $MERGES_OUT" ;; esac
      i=$((i + 1))
      [ "$(retry_messages | grep -c '')" = "$i" ] && [ "$(retry_messages | tail -n 1)" = "continue|ocnus's watch, retry $try of 3 after a hang" ] ||
        fail "$row, later: did not record the continue: $(retry_messages)"
      # And no more after that.
      rm -f "$TMP/hc-calls.log"
      merges --once
      [ -z "$(retry_keys)$(retry_sends)" ] || fail "$row, after: pressed or typed again: $(retry_keys) $(retry_sends)"
    else
      [ -z "$(retry_sends)" ] || fail "$row, later: took the human's Esc for its own, and typed into an agent that took a prompt: $(retry_sends)"
      [ "$(cat "$f.calm" 2>&1)" = "$(cat "$f")" ] || fail "$row, later: did not pass over the agent the human stopped: $(cat "$f.calm" 2>&1)"
    fi
  done

  # Nothing pressed: each row's name says why, then whether the agent is
  # passed over until its turn file changes.
  for row in 'hung 630 seconds|-' 'turn file written since|-' 'a tool call ended since|-' 'hc says idle|calm' \
      'a close waits|-' 'retries off in the space|-' 'another machine holds the card|calm'; do
    rm -rf "$HOME/.config/ocnus/turns"
    rm -f "$P/demo/retry"
    f=$(turn_file demo ABC-1 build)
    case ${row%|*} in
      'hung 630 seconds') retry_card build 3600 working; retry_hung build 630 ;;
      'turn file written since') retry_card build 3600 working; retry_hung build 661; turn_at ABC-1 build go t1 30 ;;
      'a tool call ended since') retry_card build 3600 working; retry_hung build 661; turn_tools ABC-1 build pre 701 t1 post 30 t1 ;;
      'hc says idle') retry_card build 3600 idle; retry_hung build 661; hc_term t1 idle '' claude:ABC-1:build 661 ;;
      'a close waits') retry_card build 3600 working running closing; retry_hung build 661 ;;
      'retries off in the space') retry_card build 3600 working; retry_hung build 661; printf 'off\n' > "$P/demo/retry" ;;
      'another machine holds the card') retry_card build 3600 working; retry_hung build 661; held_by_b ABC-1 ;;
    esac
    merges --once
    [ "$MERGES_CODE" = 0 ] || fail "${row%|*}: the pass exited $MERGES_CODE: $MERGES_OUT"
    [ -z "$(retry_keys)" ] || fail "${row%|*}: pressed a key in the agent: $(retry_keys)"
    [ -z "$(retry_sends)" ] || fail "${row%|*}: typed into the agent: $(retry_sends)"
    [ ! -e "$f.retries" ] || fail "${row%|*}: counted a try: $(cat "$f.retries")"
    if [ "${row#*|}" = calm ]; then
      [ "$(cat "$f.calm" 2>&1)" = "$(cat "$f")" ] || fail "${row%|*}: did not pass over the agent till its turn file changes: $(cat "$f.calm" 2>&1)"
    else
      [ ! -e "$f.calm" ] || fail "${row%|*}: passed over an agent a later pass may try: $(cat "$f.calm")"
    fi
  done
  rm -f "$P/demo/retry"
  [ "$(retry_messages | grep -c '')" = "$i" ] || fail "recorded a message it did not send: $(retry_messages)"
}

# Each retry waits from the agent's latest error: the second 5 minutes, the
# third 15, and none goes once 3 have been made. Each try for a hung agent
# waits the same from when it was counted hung, 10 minutes after its last
# sign of work, on the same count, so an agent retried once for an error has
# 2 tries left for a hang. Each row: an error or a hang, the retries made
# before, how long ago the last of them was, how many seconds old the error
# is, or how long the agent has been quiet, then the retry it types, or
# none. A hand-off newer than the last retry starts the count afresh, so
# the error after it gets retry 1 again, as does an error after a hand-off
# with retries left, and so does a turn that ends without an error, whose
# stop removes the count. The watch sleeps only until the next retry when
# that comes sooner than its minute, and runs on while one is left, with no
# card waiting on its merge; once none is left, it ends.
RETRY_SPACING='error|0|-|45|none
error|0|-|61|1
error|1|400|285|none
error|1|400|301|2
error|2|1000|885|none
error|2|1000|901|3
error|3|2000|5000|none
error|3 after a hand-off|600|61|1
error|2 after a hand-off|600|61|1
hang|0|-|630|none
hang|0|-|661|1
hang|1|1000|885|none
hang|1|1000|901|2
hang|2|2000|1485|none
hang|2|2000|1501|3
hang|3|3000|5000|none
hang|3 after a hand-off|600|661|1
hang|3 then a stop|600|661|1'
case_task_merges_spaces_the_retries() {
  retry_demo
  local kind made last age want f out n
  f=$(turn_file demo ABC-1 build)
  while IFS='|' read -r kind made last age want; do
    rm -rf "$HOME/.config/ocnus/turns"
    case $made in
      *'after a hand-off') retry_card build 120 ;;
      *) retry_card build ;;
    esac
    n=${made%% *}
    [ "$n" = 0 ] || turn_retries ABC-1 build "$n" "$last"
    if [ "$kind" = hang ]; then
      # The turn that ended since writes stop, then the agent's next turn
      # starts.
      [ "$made" != '3 then a stop' ] || HC_TERMINAL_ID=t1 "$REPO/cli/turn-mark" stop "$f"
      retry_hung build "$age"
    else
      turn_error ABC-1 build rate_limit t1 "$age"
    fi
    merges --once
    [ "$MERGES_CODE" = 0 ] || fail "$kind, $made made, ${age}s: the pass exited $MERGES_CODE: $MERGES_OUT"
    if [ "$want" = none ]; then
      [ -z "$(retry_sends)$(retry_keys)" ] || fail "$kind, $made made, ${age}s: retried too soon: $(retry_keys) $(retry_sends)"
    else
      [ "$(retry_sends)" = 'send t1 -- continue' ] || fail "$kind, $made made, ${age}s: did not retry: $(retry_sends)"
      case $(cat "$f.retries") in "$want "[0-9]*) ;; *) fail "$kind, $made made, ${age}s: did not count retry $want: $(cat "$f.retries")" ;; esac
      case $MERGES_OUT in *"retry $want of 3"*) ;; *) fail "$kind, $made made, ${age}s: did not say retry $want: $MERGES_OUT" ;; esac
    fi
  done <<< "$RETRY_SPACING"

  # An agent retried once for an error, by the watch, hangs in the turn the
  # retry started: the hang gets retry 2.
  rm -rf "$HOME/.config/ocnus/turns"
  retry_card build
  turn_error ABC-1 build server_error t1 61
  merges --once
  [ "$(retry_sends)" = 'send t1 -- continue' ] || fail "did not retry the error before the hang: $(retry_sends) $MERGES_OUT"
  # The retry was 1000 seconds ago, and the agent has been quiet for 901.
  turn_retries ABC-1 build "$(cut -d' ' -f1 "$f.retries")" 1000
  retry_card build 3600 working
  retry_hung build 901
  merges --once
  [ "$(retry_keys)" = 'keys t1 esc' ] && [ "$(retry_sends)" = 'send t1 -- continue' ] ||
    fail "did not retry the hang after the error's retry: $(retry_keys) $(retry_sends) $MERGES_OUT"
  case $(cat "$f.retries") in "2 "[0-9]*) ;; *) fail "the hang did not count retry 2 after the error's 1: $(cat "$f.retries")" ;; esac
  [ "$(retry_messages | tail -n 2 | tr '\n' '/')" = "continue|ocnus's watch, retry 1 of 3/continue|ocnus's watch, retry 2 of 3 after a hang/" ] ||
    fail "did not record the error's retry, then the hang's: $(retry_messages)"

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
  # A try for a hung agent due in 40 seconds: it sleeps no more than that.
  rm -rf "$HOME/.config/ocnus/turns"
  retry_card build 3600 working
  retry_hung build 620
  rm -f "$TMP/sleep-calls.log"
  out=$(HC_TERMINAL_ID=t9 "$E" task merges 2>&1) || fail "the watch exited non-zero with a hang's try to come: $out"
  case $(sleeps) in [1-9] | [123][0-9] | 40) ;; *) fail "slept '$(sleeps)', not until the hang's try 40 seconds on" ;; esac
  rm -rf "$HOME/.config/ocnus/turns"
  retry_card build
  turn_error ABC-1 build server_error t1 20
  # None left: the watch ends after its pass.
  turn_retries ABC-1 build 3 30
  rm -f "$TMP/sleep-calls.log"
  out=$(HC_TERMINAL_ID=t9 "$E" task merges 2>&1) || fail "the watch exited non-zero with no retry left: $out"
  [ -z "$(sleeps)" ] || fail "the watch slept with no retry left: $(sleeps)"
}
