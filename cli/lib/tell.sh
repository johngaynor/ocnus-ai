# `task tell`: type the human's message into a card's agent's tab, as if
# typed there, and press Enter, which the web page's card view sends
# (web/server.mjs, POST /api/tell). Sourced by cli/ocnus.
#
# The card's agent is the one `task screen` finds (screen.sh): the one
# card_seen finds in the tab of the phase the card is in (agents.sh). The
# message goes as `task answer` sends the human's own words (answer_send, in
# asks.sh): with hc_send_command (common.sh), which drops HC_TERMINAL_ID, so
# that it arrives as typed in the tab, line breaks and all, and not as a
# message from the terminal this runs in, after --, so that hc never takes
# a message that starts with a dash for its options, and never with
# --force. It goes to an agent that is idle, done with its turn or working,
# which Claude Code queues, as it does what is typed in its tab while it
# works, and to one that hit an error, since Claude Code leaves the session
# at its prompt after an API error, so that the message starts a new turn.
# Nothing is typed while the agent waits on a prompt or a dialog in its tab,
# or is not running, while Herdr cannot list the space's tabs, while a
# `task close` waits to put its session away (session_closing), for a card another machine holds (holder_check), nor
# from inside an agent's session (answer_from_agent), since a message is the
# human's own: it exits non-zero and says why. It exits zero once hc says
# the agent's terminal took the message, and records the message then, which
# `task log` shows among the card's hand-offs (tell_record). A message it
# could not record is said in a note, and it still exits zero, since the
# message was typed all the same.
#
# The send is tell_send, which ocnus's watch uses too, to type continue into
# an agent that hit an error waiting can fix (retry_pass, in retry.sh), and
# into a hung agent once Esc has stopped its turn (hang_pass). It records
# that message with who sent it, ocnus's watch and which retry it was, which
# `task log` shows on the message's row. Esc goes with tell_interrupt, after
# the same checks as a send (tell_check), and is recorded alone when
# continue is held back.

TELL_USAGE='usage: ocnus task tell <space> <card> <text>'

# Make the messages table on its first use: each message `task tell` typed
# into a card's agent's tab, when it was sent, in UTC, as store_handoff times
# a hand-off, its text as it was sent, line breaks and all, and who sent it,
# null for the human, or ocnus's watch and which retry it was, for a retry
# (retry.sh). It goes in a store that has the hand-offs' table too
# (store_ready), which `task log` reads in any store. Reading never makes it,
# so a store made before messages were recorded has none, and gives no
# messages. A table made before the sender was kept is given the column, as
# sessions_ready gives its table one (sessions.sh): two at once may both
# find it missing, and when adding it fails, it is there all the same if the
# other added it.
messages_ready() {
  store_ready &&
    store "$STORE" 'create table if not exists messages (
      id integer primary key, at text not null, space text not null,
      card text not null, text text not null, sender text);' || return 1
  messages_have_sender && return 0
  store "$STORE" 'alter table messages add column sender text;' && return 0
  messages_have_sender
}

# Whether the store's messages table has the sender column, which a table
# made before the sender was kept has not, until a message is recorded.
messages_have_sender() {
  [ -e "$STORE" ] && [ "$(store "$STORE" "select count(*) from pragma_table_info('messages') where name = 'sender';" 2>/dev/null)" = 1 ]
}

# Whether the store has the messages table. It fails with 2 when the store
# cannot be read at all.
store_has_messages() {
  local n
  [ -e "$STORE" ] || return 1
  n=$(store "$STORE" "select count(*) from sqlite_master where type = 'table' and name = 'messages';") || return 2
  [ "$n" = 1 ]
}

# Record a message the card's agent's terminal took, timed now, from the
# sender $4, or from the human when it is not given. It fails when it could
# not: with no sqlite3, or a store it cannot write.
#   tell_record <space> <card> <text> [<sender>]
tell_record() {
  local sender=null
  [ -z "${4:-}" ] || sender=$(sql_str "$4")
  have_sqlite && messages_ready &&
    store "$STORE" "insert into messages (at, space, card, text, sender)
      values ($(sql_str "$(date -u +%Y-%m-%dT%H:%M:%SZ)"), $(sql_str "$1"), $(sql_str "$2"), $(sql_str "$3"), $sender);"
}

# Find the agent of the card $3 of the space $1, whose folder is $2, as
# `task tell` types into it: the agent card_seen finds in the tab of the
# phase the card is in (close_kind), while it is idle, done with its turn,
# working or stopped on an error, which leaves AGENT_SEEN, AGENT_MS,
# AGENT_TAB and AGENT_TERMINAL as card_seen sets them. With a terminal as
# $4, as ocnus's watch gives it, only while the agent is $5 in that
# terminal: error, stopped on an error, as when $5 is not given, idle, idle
# or done with its turn, or working. It finds none for a card another
# machine holds (holder_check), while Herdr cannot list the space's tabs,
# while a `task close` waits to put its session away (session_closing), or
# while the agent waits on a prompt or a dialog, is not running or does not
# say what it is doing. It fails with why in TELL_WHY, a sentence that ends
# "Nothing was typed." TELL_GONE is 1 when it failed because the agent is
# not as $5 says in the terminal $4: what Herdr said of it is known, and is
# something else, as once the human typed in its tab or its tab closed, or
# the card is another machine's now. It is 0 otherwise, as while what the
# agent does cannot be told, or a close waits for it.
#   tell_check <space> <the space's folder> <card ID, in upper case> [<terminal> [error | idle | working]]
TELL_TERMINAL='' TELL_TAB='' TELL_WHY='' TELL_GONE=0
tell_check() {
  local name=$1 dir=$2 card=$3 want=${4:-} state=${5:-error} low='' kind='' step=new t='' words='stopped on an error'
  TELL_TERMINAL='' TELL_TAB='' TELL_WHY='' TELL_GONE=0
  low=$(printf '%s' "$card" | tr '[:upper:]' '[:lower:]')
  if ! holder_check "$name" "$card"; then
    TELL_WHY="$card is not this machine's to tell: $HOLDER_WHY Nothing was typed."
    [ -z "$want" ] || TELL_GONE=1
    return 1
  fi

  # The tab of the phase the card is in, as `task screen` picks it.
  kind=$(close_kind "$name" "$card")
  [ "$kind" != build ] || step=build
  agents_read "$name" "$dir"
  [ "$AGENTS_ON" = 1 ] || {
    TELL_WHY="neither herdr-core nor the Herdr app could list the tabs of the space for '$name', so $card's agent could not be found. Nothing was typed."
    return 1
  }
  ! session_closing "$name" "$card" "$low" || { TELL_WHY="$(resume_closing_why "$card" "$kind") Nothing was typed."; return 1; }
  card_seen "$card" "$low" "$step"
  t=$AGENT_TERMINAL
  case $AGENT_SEEN in
    idle | done | working | error) [ -n "$t" ] || TELL_WHY="which terminal $card's agent runs in is not known. Nothing was typed." ;;
    blocked) TELL_WHY="$card's agent waits on a prompt or a dialog in its tab: answer that first. Nothing was typed." ;;
    closed) TELL_WHY="$card's agent is not running: no tab of $card's is open in the space for '$name'. Nothing was typed." ;;
    none) TELL_WHY="$card's agent is not running: its tab $AGENT_TAB holds its own shell alone. Nothing was typed." ;;
    *) TELL_WHY="what $card's agent is doing is not known: its tab $AGENT_TAB runs a program that reports no status, or hc cannot answer for it. Nothing was typed." ;;
  esac
  case $state in
    idle) words='idle or done with its turn' ;;
    working) words=working ;;
  esac
  if [ -n "$want" ] && [ -z "$TELL_WHY" ] && { ! tell_state_is "$state" "$AGENT_SEEN" || [ "$t" != "$want" ]; }; then
    TELL_WHY="$card's agent is not $words in $want: it is $AGENT_SEEN${t:+ in $t}. Nothing was typed."
  fi
  if [ -n "$TELL_WHY" ]; then
    # With a terminal given, the agent has moved on once Herdr says it is
    # doing something else, or is as wanted in another terminal.
    if [ -n "$want" ]; then
      case $AGENT_SEEN in
        idle | done | working | blocked | closed | none | error)
          tell_state_is "$state" "$AGENT_SEEN" && [ -z "$t" ] || TELL_GONE=1
          ;;
      esac
    fi
    return 1
  fi
}

# Whether what Herdr says of an agent, $2, is the state $1 tell_check wants:
# error or working as it is, and idle as idle or done.
#   tell_state_is <error | idle | working> <what Herdr says>
tell_state_is() {
  case $1 in
    idle) [ "$2" = idle ] || [ "$2" = done ] ;;
    *) [ "$2" = "$1" ] ;;
  esac
}

# Type the text $4 into the tab of the agent of the card $3 of the space $1,
# whose folder is $2, as `task tell` does, after --, without HC_TERMINAL_ID
# and with no --force: the agent tell_check finds, while it is idle, done
# with its turn, working or stopped on an error. With a terminal as $5, as
# ocnus's watch gives it for a retry, only while the agent is $6 in that
# terminal: error, stopped on an error, as when $6 is not given, or idle,
# idle or done with its turn, as once Esc has stopped a hung agent's turn
# (hang_pass, in retry.sh). It types nothing when tell_check finds no agent.
# It sets TELL_TERMINAL and TELL_TAB to the terminal and the tab it typed
# into once hc says the terminal took the text, and fails with why it did
# not in TELL_WHY, a sentence that ends "Nothing was typed.", with TELL_GONE
# as tell_check sets it.
#   tell_send <space> <the space's folder> <card ID, in upper case> <text> [<terminal> [error | idle]]
tell_send() {
  local text=$4 t='' why=''
  tell_check "$1" "$2" "$3" "${5:-}" "${6:-error}" || return 1
  t=$AGENT_TERMINAL
  if ! why=$(hc_send_command "$t" -- "$text" 2>&1 >/dev/null); then
    why=$(hc_reason "$why")
    TELL_WHY="hc did not type the message into $t, the terminal of $3's agent in the tab $AGENT_TAB: ${why:-it gave no reason}. Nothing was typed."
    return 1
  fi
  TELL_TERMINAL=$t TELL_TAB=$AGENT_TAB
}

# The seconds tell_interrupt waits, after Esc, for the agent's turn to stop.
TELL_ESC_WAIT=15

# Press Esc in the terminal $4, where the agent of the card $3 of the space
# $1, whose folder is $2, works, as if pressed in its tab, to end a turn
# whose call to the model has stopped, as ocnus's watch does for a hung
# agent (hang_pass, in retry.sh): only while tell_check finds the agent
# working in that terminal. It presses it with close_press_esc (close.sh),
# without HC_TERMINAL_ID, then waits for the agent to stop working, with
# `hc wait` for up to TELL_ESC_WAIT seconds, whatever it is doing then. It
# sets TELL_TERMINAL and TELL_TAB to the terminal and the tab once hc took
# the key, and fails with why it did not in TELL_WHY, a sentence that ends
# "Nothing was pressed.", with TELL_GONE as tell_check sets it.
#   tell_interrupt <space> <the space's folder> <card ID, in upper case> <terminal>
tell_interrupt() {
  local t='' why=''
  if ! tell_check "$1" "$2" "$3" "$4" working; then
    TELL_WHY="${TELL_WHY% Nothing was typed.} Nothing was pressed."
    return 1
  fi
  t=$AGENT_TERMINAL
  if ! why=$(close_press_esc "$t" 2>&1 >/dev/null); then
    why=$(hc_reason "$why")
    TELL_WHY="hc did not press Esc in $t, the terminal of $3's agent in the tab $AGENT_TAB: ${why:-it gave no reason}. Nothing was pressed."
    return 1
  fi
  TELL_TERMINAL=$t TELL_TAB=$AGENT_TAB
  hc_cmd wait "$t" --timeout "$TELL_ESC_WAIT" >/dev/null 2>&1 || true
}

task_tell() {
  local name=${1:-} card=${2:-} text='' dir='' plain=''
  [ "$#" -ge 3 ] && [ -n "$name" ] || die "$TELL_USAGE"
  shift 2
  text=$*
  ! answer_from_agent ||
    die "this runs inside the session of an agent ocnus started, and only the human sends a card's agent a message. Nothing was typed."
  dir=$(space_dir "$name")
  [[ $card =~ $CARD_RE ]] || die "'$card' is not a card ID like ABC-122. $TELL_USAGE"
  card=$(printf '%s' "$card" | tr '[:lower:]' '[:upper:]')
  text=${text#"${text%%[![:space:]]*}"}
  text=${text%"${text##*[![:space:]]}"}
  [ -n "$text" ] || die "the message is empty. Nothing was typed. $TELL_USAGE"
  # A line break or a tab is the human's own, in their own words. Any other
  # control character, such as an escape, would be typed into the agent's
  # terminal as a key.
  plain=${text//$'\n'/}
  plain=${plain//$'\t'/}
  case $plain in
    *[[:cntrl:]]*) die "the message has a control character in it. Give plain text. Nothing was typed." ;;
  esac
  command -v jq >/dev/null 2>&1 || die "jq is not installed, so $card's agent could not be found. Nothing was typed."
  have_hc || die "Herdr's hc is not installed, so $card's agent could not be found. Nothing was typed."
  tell_send "$name" "$dir" "$card" "$text" || die "$TELL_WHY"
  say "$card's agent's terminal, $TELL_TERMINAL in the tab $TELL_TAB, took the message."
  tell_record "$name" "$card" "$text" ||
    say "  note      the message was sent, but could not be recorded in $STORE, so task log does not show it"
}
