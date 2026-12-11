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

# The messages `task tell` has recorded in the store, oldest first, each as
# its card, a bar and its text, or nothing while the store has no messages
# table.
told_kept() {
  [ "$(store_q "select count(*) from sqlite_master where type = 'table' and name = 'messages'")" = 1 ] || return 0
  store_q "select card || '|' || text from messages order by id"
}

# A message of the human's with a line break in it, a list that starts with
# a dash, as hc's options do, and characters a shell or a page would make
# something else of.
TELL_LINES=$(printf '%s\n%s' '- Run the tests again, then say what failed: $HOME `pwd` *' '- <b>only</b> the "web" & task-tell areas.')

# Each row: the step ABC-122's latest hand-off is at, the tab its agent is in
# for it, the terminal there, what hc says it is doing, then the message.
TELL_ROWS="define|ABC-122|t1|idle|--help
build|abc-122-fix-it|t2|done|  Carry on with item 3.
build|abc-122-fix-it|t2|working|Stop after this test run.
define|ABC-122|t1|error|Go on."

# A card's agent that is idle, done with its turn, working or stopped on an
# error, in the write-up tab or in the task's tab: `task tell` types the
# message into its terminal with hc send, as one argument after --, so that
# a message that starts with a dash, as --help does, is hc's text and not
# its option, trimmed of the spaces around it, without the HC_TERMINAL_ID
# of the terminal it runs in, so that the agent takes it as typed in its tab
# and not as that terminal's message, and with no --force, and says that
# the terminal took it. An agent stopped on an error takes it as one at its
# prompt does, since Claude Code leaves the session there after an API
# error. A message with a line break in it goes the same way, as one
# argument, line break and all.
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
# prompt, with no tab of ABC-122's open, with its terminal
# holding its own shell alone, running a program that reports no status,
# with Herdr not running, so that neither herdr-core nor the Herdr app lists
# the space's tabs, with a `task close` waiting to put its session away, or
# with hc refusing the text. It is refused, too, with no message, for a card that is no card
# ID, an empty message, one with a control character in it, and from inside
# an agent's session. Each exits non-zero and says why, hc is asked to send
# nothing, but for the send it refuses, and no message is recorded.
TELL_REFUSED="blocked|ABC-122|Go on.|ocnus: ABC-122's agent waits on a prompt or a dialog in its tab: answer that first. Nothing was typed.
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
    [ -z "$(told_kept)" ] || fail "recorded a message it did not type ($row): $(told_kept)"
  done <<< "$TELL_REFUSED"

  out=$("$E" task tell nowhere ABC-122 'Go on.' 2>&1) && fail "task tell exited zero for a space that is not there: $out"
  case $out in "ocnus: no space called 'nowhere'."*) ;; *) fail "did not refuse a space that is not there: $out" ;; esac
  rm -f "$TMP/hc-send-fails"
  hide_cmd hc
  out=$("$E" task tell demo ABC-122 'Go on.' 2>&1) && fail "task tell exited zero with no hc: $out"
  [ "$out" = "ocnus: Herdr's hc is not installed, so ABC-122's agent could not be found. Nothing was typed." ] ||
    fail "did not say hc is not installed: $out"
  [ -z "$(told_kept)" ] || fail "recorded a message it did not type: $(told_kept)"
}

# Each message the agent's terminal took is recorded, and the card's own log
# shows it at its time among the hand-offs, as a message row with its text
# made one line, the text's line breaks and tabs as spaces, and --json gives
# each as it was sent, oldest first, in messages. A message moves nothing:
# where the card stands and the step it stands on are as they were before
# it. A store with no messages table, as one made before messages were
# recorded, gives an empty list, and reading the log makes none. A store
# that cannot be written takes no message, and task tell says so, exiting 0,
# since the message was typed all the same. A message `task tell` sends is
# the human's, with no sender, and a table made before the sender was kept
# is read so, and given the column by the next message recorded.
case_task_tell_records_the_message_in_the_log() {
  local out stood second flat want
  local store=$HOME/.config/ocnus/ocnus.db
  space_made demo
  core_for_tell
  core_terminals ABC-122:t1
  hc_term t1 idle
  printf 'step: define\nstatus: done\nnext: plan\nsummary: Did it.\n' |
    "$E" task handoff demo ABC-122 >/dev/null 2>&1 || fail "could not record ABC-122's define"
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero before any message: $out"
  [ "$(jq -c .messages <<< "$out")" = '[]' ] || fail "gave messages with no messages table: $out"
  [ "$(store_q "select count(*) from sqlite_master where name = 'messages'")" = 0 ] ||
    fail "reading the log made a messages table"
  stood=$(jq -c '[.state, .stand]' <<< "$out")

  out=$("$E" task tell demo ABC-122 "$TELL_LINES" 2>&1) || fail "task tell exited non-zero: $out"
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero: $out"
  [ "$(jq -c '[.state, .stand]' <<< "$out")" = "$stood" ] ||
    fail "a message moved the card from $stood: $(jq -c '[.state, .stand]' <<< "$out")"
  printf 'step: plan\nstatus: done\nnext: breakdown\nsummary: Planned.\n' |
    "$E" task handoff demo ABC-122 >/dev/null 2>&1 || fail "could not record ABC-122's plan"
  stood=$("$E" task log demo ABC-122 --json | jq -c '[.state, .stand]')
  second=$'Stop after\tthis test run.'
  out=$("$E" task tell demo ABC-122 "$second" 2>&1) || fail "task tell exited non-zero the second time: $out"
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero: $out"
  [ "$(jq -c '[.state, .stand]' <<< "$out")" = "$stood" ] ||
    fail "the second message moved the card from $stood: $(jq -c '[.state, .stand]' <<< "$out")"

  # A minute apart each, so that where each message goes is the time's alone.
  store_q "update handoffs set at = case step when 'define' then '2026-01-01T10:00:00Z' else '2026-01-01T10:02:00Z' end;
    update messages set at = case when id = (select min(id) from messages) then '2026-01-01T10:01:00Z'
      else '2026-01-01T10:03:00Z' end;" >/dev/null
  out=$(TZ=UTC "$E" task log demo ABC-122) || fail "task log exited non-zero: $out"
  flat=${TELL_LINES//$'\n'/ }
  want="2026-01-01T10:00:00Z define
2026-01-01T10:01:00Z message
    text: $flat
2026-01-01T10:02:00Z plan
2026-01-01T10:03:00Z message
    text: Stop after this test run."
  [ "$(awk '/^20[0-9][0-9]-/ { print $1 " " $2; next } /^    text: / { print }' <<< "$out")" = "$want" ] ||
    fail "the log does not show each message at its time among the hand-offs: $out"
  grep -qxF '2026-01-01T10:01:00Z  message    sent to the agent' <<< "$out" ||
    fail "the log does not say the message was sent to the agent: $out"
  out=$(TZ=UTC "$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero: $out"
  want=$(jq -cn --arg a "$TELL_LINES" --arg b "$second" \
    '[{at: "2026-01-01T10:01:00Z", clock: "10:01", text: $a, sender: null},
      {at: "2026-01-01T10:03:00Z", clock: "10:03", text: $b, sender: null}]')
  [ "$(jq -c .messages <<< "$out")" = "$want" ] || fail "--json does not give the messages as sent: $(jq -c .messages <<< "$out")"
  [ "$(jq -c '[.steps[].step]' <<< "$out")" = '["define","plan"]' ] || fail "a message is among the steps: $out"

  chmod 444 "$store"
  out=$("$E" task tell demo ABC-122 'Go on.' 2>&1) || fail "task tell exited non-zero on a store it cannot write: $out"
  [ "$out" = "ABC-122's agent's terminal, t1 in the tab ABC-122, took the message.
  note      the message was sent, but could not be recorded in $store, so task log does not show it" ] ||
    fail "did not say the message was sent but not recorded: $out"
  chmod 644 "$store"
  [ "$(store_q 'select count(*) from messages')" = 2 ] || fail "recorded a message in a store it cannot write: $(told_kept)"

  # A messages table made before the sender was kept: the log reads its
  # message as the human's, with no sender, and leaves the table as it is,
  # and the next message recorded gives the table the column.
  store_q "drop table messages;
    create table messages (id integer primary key, at text not null, space text not null,
      card text not null, text text not null);
    insert into messages (at, space, card, text) values ('2026-01-01T10:01:00Z', 'demo', 'ABC-122', 'Old one.');" >/dev/null
  out=$(TZ=UTC "$E" task log demo ABC-122) || fail "task log exited non-zero on a table made before the sender: $out"
  grep -qxF '2026-01-01T10:01:00Z  message    sent to the agent' <<< "$out" ||
    fail "the log does not show a message of a table made before the sender: $out"
  out=$(TZ=UTC "$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero on a table made before the sender: $out"
  [ "$(jq -c '.messages' <<< "$out")" = '[{"at":"2026-01-01T10:01:00Z","clock":"10:01","text":"Old one.","sender":null}]' ] ||
    fail "--json does not give a message of a table made before the sender: $(jq -c .messages <<< "$out")"
  [ "$(store_q "select count(*) from pragma_table_info('messages') where name = 'sender'")" = 0 ] ||
    fail "reading the log gave the table the sender column"
  out=$("$E" task tell demo ABC-122 'New one.' 2>&1) || fail "task tell exited non-zero on a table made before the sender: $out"
  [ "$(store_q "select text || '|' || coalesce(sender, 'the human') from messages order by id")" = 'Old one.|the human
New one.|the human' ] || fail "did not record the message in the table made before the sender: $(store_q 'select * from messages')"
}
