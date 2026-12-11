# Tests for `task tell`: the human's message, typed into a card's agent's tab
# as if typed there (cli/lib/tell.sh), which the web page's card view sends.
# Sourced by test/run.sh.

# What the task areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/task.sh"

# stub_core's hc, with each send's arguments kept as well, a JSON list of
# strings on a line of $TMP/hc-sends.jsonl, so that a case can tell a text
# sent as one argument from one split into several, and `hc ls` failing, as
# while herdr-core is not running, while $TMP/hc-ls-fails exists.
core_for_tell() {
  stub_core
  stand_in "$TMP/bin/hc-core" < "$TMP/bin/hc"
  { printf '#!/usr/bin/env bash\nT=%q\n' "$TMP"; cat <<'EOF'; } | stand_in "$TMP/bin/hc"
if [ "${1:-}" = send ]; then
  printf '%s\0' "$@" | jq -Rsc 'split("\u0000") | .[:-1]' >> "$T/hc-sends.jsonl"
fi
if [ "${1:-}" = ls ] && [ -e "$T/hc-ls-fails" ]; then
  echo 'error: herdr-core is not running' >&2
  exit 1
fi
exec "$T/bin/hc-core" "$@"
EOF
}

# What hc was asked to send, a JSON list of each send's arguments a line.
sends_kept() { cat "$TMP/hc-sends.jsonl" 2>/dev/null || true; }

# A message of the human's with a line break in it, a list that starts with
# a dash, as hc's options do, and characters a shell or a page would make
# something else of.
TELL_LINES=$(printf '%s\n%s' '- Run the tests again, then say what failed: $HOME `pwd` *' '- <b>only</b> the "web" & task-tell areas.')

# Each row: the step ABC-122's latest hand-off is at, the tab its agent is in
# for it, the terminal there, what hc says it is doing, then the message.
TELL_ROWS="define|ABC-122|t1|idle|--help
build|abc-122-fix-it|t2|done|  Carry on with item 3.
build|abc-122-fix-it|t2|working|Stop after this test run."

# A card's agent that is idle, done with its turn or working, in the
# write-up tab or in the task's tab: `task tell` types the message into its
# terminal with hc send, as one argument after --, so that a message that
# starts with a dash, as --help does, is hc's text and not its option,
# trimmed of the spaces around it, without the HC_TERMINAL_ID of the
# terminal it runs in, so that the agent takes it as typed in its tab and
# not as that terminal's message, and with no --force, and says that the
# terminal took it. A message with a line break in it goes the same way, as
# one argument, line break and all.
case_task_tell_types_the_words_as_typed() {
  local step tab t state text sent out
  space_made demo
  core_for_tell
  while IFS='|' read -r step tab t state text; do
    rm -f "$TMP"/hc-get-*.json "$TMP/hc-sends.jsonl"
    core_terminals "$tab:$t"
    hc_term "$t" "$state"
    printf 'step: %s\nstatus: done\nnext: review\nsummary: Did it.\n' "$step" |
      "$E" task handoff demo ABC-122 >/dev/null 2>&1 || fail "could not record ABC-122's $step"
    callers_afresh
    out=$(HC_TERMINAL_ID=t9 "$E" task tell demo abc-122 "$text" 2>&1) ||
      { fail "task tell exited non-zero for a $state agent: $out"; continue; }
    [ "$out" = "ABC-122's agent's terminal, $t in the tab $tab, took the message." ] ||
      fail "did not say the $state agent's terminal took the message: $out"
    sent=$(printf '%s' "$text" | sed 's/^ *//; s/ *$//')
    [ "$(sends_kept)" = "$(jq -cn --arg t "$t" --arg m "$sent" '["send", $t, "--", $m]')" ] ||
      fail "did not send the message to the $state agent once, as one argument after --, trimmed: $(sends_kept)"
    [ "$(send_callers)" = "send $t -" ] || fail "sent the message as from the terminal task tell ran in: $(send_callers)"
  done <<< "$TELL_ROWS"

  rm -f "$TMP"/hc-get-*.json "$TMP/hc-sends.jsonl"
  core_terminals ABC-122:t1
  hc_term t1 idle
  printf 'step: define\nstatus: done\nnext: review\nsummary: Did it.\n' |
    "$E" task handoff demo ABC-122 >/dev/null 2>&1 || fail "could not record ABC-122's define"
  out=$("$E" task tell demo ABC-122 "$TELL_LINES" 2>&1) || fail "task tell exited non-zero for a message of two lines: $out"
  [ "$(sends_kept)" = "$(jq -cn --arg m "$TELL_LINES" '["send", "t1", "--", $m]')" ] ||
    fail "did not send a message of two lines as one argument after --, line break and all: $(sends_kept)"
}

# What `task tell` refuses, typing nothing: each row a name for it, the card
# and the message `task tell demo` is given, - for none, then what it says.
# The agent is idle in ABC-122's tab, unless the row's setup, which the case
# reads from the row's name, has it otherwise: blocked on a permission
# prompt, hit an error, with no tab of ABC-122's open, with its terminal
# holding its own shell alone, running a program that reports no status,
# with Herdr not running, so that neither herdr-core nor the Herdr app lists
# the space's tabs, with a `task close` waiting to put its session away, or
# with hc refusing the text. It is refused, too, with no message, for a card that is no card
# ID, an empty message, one with a control character in it, and from inside
# an agent's session. Each exits non-zero and says why, and hc is asked to
# send nothing, but for the send it refuses.
TELL_REFUSED="blocked|ABC-122|Go on.|ocnus: ABC-122's agent waits on a prompt or a dialog in its tab: answer that first. Nothing was typed.
error|ABC-122|Go on.|ocnus: ABC-122's agent hit an error in its tab, so nothing was typed. Look in its tab.
closed|ABC-122|Go on.|ocnus: ABC-122's agent is not running: no tab of ABC-122's is open in the space for 'demo'. Nothing was typed.
shell|ABC-122|Go on.|ocnus: ABC-122's agent is not running: its tab ABC-122 holds its own shell alone. Nothing was typed.
no status|ABC-122|Go on.|ocnus: what ABC-122's agent is doing is not known: its tab ABC-122 runs a program that reports no status, or hc cannot answer for it. Nothing was typed.
no Herdr|ABC-122|Go on.|ocnus: neither herdr-core nor the Herdr app could list the tabs of the space for 'demo', so ABC-122's agent could not be found. Nothing was typed.
closing|ABC-122|Go on.|ocnus: ABC-122's write-up session is being put away: a task close waits in herdr-core for its agent's turn to end, and its tab may close yet. Try again once it has ended. Nothing was typed.
refused|ABC-122|Go on.|ocnus: hc did not type the message into t1, the terminal of ABC-122's agent in the tab ABC-122: the terminal did not take the text. Nothing was typed.
no message|ABC-122|-|ocnus: usage: ocnus task tell <space> <card> <text>
no card ID|ABC 122|Go on.|ocnus: 'ABC 122' is not a card ID like ABC-122. usage: ocnus task tell <space> <card> <text>
empty|ABC-122|  |ocnus: the message is empty. Nothing was typed. usage: ocnus task tell <space> <card> <text>
control|ABC-122|Go on.|ocnus: the message has a control character in it. Give plain text. Nothing was typed.
an agent's session|ABC-122|Go on.|ocnus: this runs inside the session of an agent ocnus started, and only the human sends a card's agent a message. Nothing was typed."

# Each of TELL_REFUSED's rows, then a space that is not there, and no hc.
case_task_tell_types_nothing_it_cannot_deliver() {
  local row card text said out sends args
  space_made demo
  core_for_tell
  printf 'step: define\nstatus: done\nnext: review\nsummary: Did it.\n' |
    "$E" task handoff demo ABC-122 >/dev/null 2>&1 || fail "could not record ABC-122's define"
  while IFS='|' read -r row card text said; do
    rm -f "$TMP"/hc-get-*.json "$TMP/hc-ls.json" "$TMP"/hc-live-* "$TMP/hc-send-fails" "$TMP/hc-ls-fails"
    core_terminals ABC-122:t1
    hc_term t1 idle
    case $row in
      blocked) hc_term t1 blocked permission ;;
      error) hc_term t1 error ;;
      closed) core_terminals ABC-9:t2 ;;
      shell) hc_term t1 none '' shell ;;
      'no status') hc_term t1 none ;;
      'no Herdr') : > "$TMP/hc-ls-fails" ;;
      closing) close_waits ABC-122 ;;
      refused) : > "$TMP/hc-send-fails" ;;
      empty) text=$'  \n\t ' ;;
      control) text=$'Go on.\033[201~' ;;
    esac
    args=("$card")
    [ "$text" = - ] || args+=("$text")
    : > "$TMP/hc-calls.log"
    if [ "$row" = "an agent's session" ]; then
      out=$(OCNUS_CARD=ABC-7 "$E" task tell demo "${args[@]}" 2>&1) && fail "task tell exited zero for $row: $out"
    else
      out=$("$E" task tell demo "${args[@]}" 2>&1) && fail "task tell exited zero for $row: $out"
    fi
    [ "$out" = "$said" ] || fail "did not say why it typed nothing ($row): $out"
    sends=$(grep -c '^send ' "$TMP/hc-calls.log" || true)
    if [ "$row" = refused ]; then
      [ "$sends" = 1 ] || fail "did not ask hc to send once ($row): $(hc_calls)"
    else
      [ "$sends" = 0 ] || fail "asked hc to send ($row): $(hc_calls)"
    fi
  done <<< "$TELL_REFUSED"

  out=$("$E" task tell nowhere ABC-122 'Go on.' 2>&1) && fail "task tell exited zero for a space that is not there: $out"
  case $out in "ocnus: no space called 'nowhere'."*) ;; *) fail "did not refuse a space that is not there: $out" ;; esac
  rm -f "$TMP/hc-send-fails"
  hide_cmd hc
  out=$("$E" task tell demo ABC-122 'Go on.' 2>&1) && fail "task tell exited zero with no hc: $out"
  [ "$out" = "ocnus: Herdr's hc is not installed, so ABC-122's agent could not be found. Nothing was typed." ] ||
    fail "did not say hc is not installed: $out"
}
