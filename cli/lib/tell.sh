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

TELL_USAGE='usage: ocnus task tell <space> <card> <text>'

# Make the messages table on its first use: each message `task tell` typed
# into a card's agent's tab, when it was sent, in UTC, as store_handoff times
# a hand-off, and its text as it was sent, line breaks and all. It goes in a
# store that has the hand-offs' table too (store_ready), which `task log`
# reads in any store. Reading never makes it, so a store made before
# messages were recorded has none, and gives no messages.
messages_ready() {
  store_ready &&
    store "$STORE" 'create table if not exists messages (
      id integer primary key, at text not null, space text not null,
      card text not null, text text not null);'
}

# Whether the store has the messages table. It fails with 2 when the store
# cannot be read at all.
store_has_messages() {
  local n
  [ -e "$STORE" ] || return 1
  n=$(store "$STORE" "select count(*) from sqlite_master where type = 'table' and name = 'messages';") || return 2
  [ "$n" = 1 ]
}

# Record a message the card's agent's terminal took, timed now. It fails when
# it could not: with no sqlite3, or a store it cannot write.
#   tell_record <space> <card> <text>
tell_record() {
  have_sqlite && messages_ready &&
    store "$STORE" "insert into messages (at, space, card, text)
      values ($(sql_str "$(date -u +%Y-%m-%dT%H:%M:%SZ)"), $(sql_str "$1"), $(sql_str "$2"), $(sql_str "$3"));"
}

task_tell() {
  local name=${1:-} card=${2:-} text='' dir='' low='' kind='' step=new plain='' t='' why=''
  [ "$#" -ge 3 ] && [ -n "$name" ] || die "$TELL_USAGE"
  shift 2
  text=$*
  ! answer_from_agent ||
    die "this runs inside the session of an agent ocnus started, and only the human sends a card's agent a message. Nothing was typed."
  dir=$(space_dir "$name")
  [[ $card =~ $CARD_RE ]] || die "'$card' is not a card ID like ABC-122. $TELL_USAGE"
  card=$(printf '%s' "$card" | tr '[:lower:]' '[:upper:]')
  low=$(printf '%s' "$card" | tr '[:upper:]' '[:lower:]')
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
  holder_check "$name" "$card" || die "$card is not this machine's to tell: $HOLDER_WHY Nothing was typed."

  # The tab of the phase the card is in, as `task screen` picks it.
  kind=$(close_kind "$name" "$card")
  [ "$kind" != build ] || step=build
  agents_read "$name" "$dir"
  [ "$AGENTS_ON" = 1 ] ||
    die "neither herdr-core nor the Herdr app could list the tabs of the space for '$name', so $card's agent could not be found. Nothing was typed."
  ! session_closing "$name" "$card" "$low" || die "$(resume_closing_why "$card" "$kind") Nothing was typed."
  card_seen "$card" "$low" "$step"
  t=$AGENT_TERMINAL
  case $AGENT_SEEN in
    idle | done | working | error) [ -n "$t" ] || die "which terminal $card's agent runs in is not known. Nothing was typed." ;;
    blocked) die "$card's agent waits on a prompt or a dialog in its tab: answer that first. Nothing was typed." ;;
    closed) die "$card's agent is not running: no tab of $card's is open in the space for '$name'. Nothing was typed." ;;
    none) die "$card's agent is not running: its tab $AGENT_TAB holds its own shell alone. Nothing was typed." ;;
    *) die "what $card's agent is doing is not known: its tab $AGENT_TAB runs a program that reports no status, or hc cannot answer for it. Nothing was typed." ;;
  esac

  if ! why=$(hc_send_command "$t" -- "$text" 2>&1 >/dev/null); then
    why=$(hc_reason "$why")
    die "hc did not type the message into $t, the terminal of $card's agent in the tab $AGENT_TAB: ${why:-it gave no reason}. Nothing was typed."
  fi
  say "$card's agent's terminal, $t in the tab $AGENT_TAB, took the message."
  tell_record "$name" "$card" "$text" ||
    say "  note      the message was sent, but could not be recorded in $STORE, so task log does not show it"
}
