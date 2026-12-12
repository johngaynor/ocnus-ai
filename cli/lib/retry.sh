# The retries: ocnus's watch types continue into a card's agent that hit an
# API error waiting can fix, as if typed in its tab. Sourced by cli/ocnus.
#
# Claude Code reports error to Herdr when a turn ends on an API error, after
# its own retries have run out, and leaves the session at its prompt, so a
# message typed there starts a new turn. Herdr's status says only error.
# Which error it was comes only from Claude Code's StopFailure hook, which
# the turn hooks give turn-mark's fail (turns.sh): it writes the turn file
# stop, and beside it <turn file>.error, "<type> <time> <terminal>". A turn
# that ends without an error, stop, removes it and the count beside it.
#
# The types it retries are the ones waiting can fix, RETRY_TYPES: a server
# error, server_error, and an overloaded API, which Claude Code may name
# overloaded, a rate limit, rate_limit, the output limit, max_output_tokens,
# and an unknown error, unknown, as turn-mark names a type it cannot read
# too. Any other, such as a failed sign-in, authentication_failed, billing,
# billing_error, an account on hold, account_on_hold, or a bad request,
# invalid_request, is not retried, nor is a type Claude Code adds later. It retries an agent RETRY_WAITS
# after its latest error, 1, 5 and then 15 minutes, 3 retries in all, and
# keeps the count beside the turn file, <turn file>.retries, "<count> <time
# of the last retry>". A hand-off newer than the last retry starts the count
# afresh, as does a turn that ends without an error.
#
# A retry goes only where all of these hold (retry_state, then tell_send in
# tell.sh): the error is of a type it retries; the turn file still says the
# stop the error was written with, so the agent has taken no prompt since;
# the .error file is the turn file of the phase the card is in (close_kind,
# in close.sh); the card is this machine's (holder_check); no `task close`
# waits to put the session away (session_closing); and hc says the agent of
# the card's tab is stopped on an error, in the terminal the .error file
# names. It goes with `task tell`'s send, tell_send, which types it as the
# human's words are typed, and is recorded as a message from ocnus's watch,
# with which retry it was, so that `task log` shows it (tell_record).
#
# ocnus's watch runs retry_pass on every pass (task_merges, in merges.sh),
# and runs on while a retry is left (retry_left), sleeping only until the
# next one when that comes sooner than its minute (retry_next). merges_wake
# starts it for one, as the launchd agent's wake does every minute, so a
# retry goes within a minute of its time, with the Herdr app open or closed.
# An .error whose agent Herdr says has left the error, as once its tab
# closed, is removed, so that the watch does not run on for it.

# The seconds after the agent's latest error that each retry waits, the
# first, the second and the third.
RETRY_WAITS=(60 300 900)
# The types of error a retry is for, a space before and after each.
RETRY_TYPES=' server_error overloaded rate_limit max_output_tokens unknown '

# The plain words for the type of error $1, as RETRY_WORDS, for what `task
# log` says of an agent that hit it (card_agent, in agents.sh): one for each
# of the 13 types Claude Code's StopFailure gives, as "a server error" for
# server_error. A type it does not know, as one Claude Code adds later, is
# given as it is written.
#   retry_words <type>
RETRY_WORDS=''
retry_words() {
  case $1 in
    server_error) RETRY_WORDS='a server error' ;;
    overloaded) RETRY_WORDS='an overloaded API' ;;
    rate_limit) RETRY_WORDS='a rate limit' ;;
    max_output_tokens) RETRY_WORDS='the output limit' ;;
    unknown) RETRY_WORDS='an unknown error' ;;
    authentication_failed) RETRY_WORDS='a failed sign-in' ;;
    billing_error) RETRY_WORDS='billing' ;;
    account_on_hold) RETRY_WORDS='an account on hold' ;;
    oauth_org_not_allowed) RETRY_WORDS='an organisation not allowed' ;;
    invalid_request) RETRY_WORDS='a bad request' ;;
    model_not_found) RETRY_WORDS='a model not found' ;;
    verification_required) RETRY_WORDS='verification required' ;;
    cloud_credential_error) RETRY_WORDS='cloud credentials' ;;
    *) RETRY_WORDS=$1 ;;
  esac
}

# The space, the card and the phase of the .error file $1, as RETRY_SPACE,
# RETRY_CARD and RETRY_PHASE: turns/<space>/<card>.<phase>.error. It fails
# for a file of any other name.
#   retry_parse <.error file>
RETRY_SPACE='' RETRY_CARD='' RETRY_PHASE=''
retry_parse() {
  local base=${1##*/} space=${1%/*}
  RETRY_SPACE=${space##*/} RETRY_CARD='' RETRY_PHASE=''
  base=${base%.error}
  RETRY_PHASE=${base##*.} RETRY_CARD=${base%.*}
  valid_name "$RETRY_SPACE" && [[ $RETRY_CARD =~ $CARD_RE ]] || return 1
  case $RETRY_PHASE in write-up | build) ;; *) return 1 ;; esac
}

# Where the retries of the agent of the card $2 of the space $1, in the
# phase $3, stand, as RETRY_STATE:
#   none           no error to retry: no .error file, or the turn file has
#                  moved on since the error, or it is not the phase the card
#                  is in
#   not-retryable  the error is of a type no retry is for
#   spent          its 3 retries have been made
#   waiting        a retry is to come, at RETRY_DUE
#   due            a retry is due, since RETRY_DUE
# RETRY_NTH is which retry is next, 1 to 3, for waiting and due, RETRY_DUE
# when it falls due, in seconds since 1970, RETRY_TYPE the error's type and
# RETRY_TERMINAL the terminal the error was written from.
#   retry_state <space> <card ID, in upper case> <write-up | build>
RETRY_STATE=none RETRY_NTH=0 RETRY_DUE='' RETRY_TYPE='' RETRY_TERMINAL=''
retry_state() {
  local file=$TURNS_DIR/$1/$2.$3 type='' at='' term='' line='' count=0 last='' handed='' phase=write-up
  RETRY_STATE=none RETRY_NTH=0 RETRY_DUE='' RETRY_TYPE='' RETRY_TERMINAL=''
  valid_name "$1" && [[ $2 =~ $CARD_RE ]] || return 0
  [ -f "$file.error" ] || return 0
  read -r type at term 2>/dev/null < "$file.error" || [ -n "$type" ] || return 0
  case $at in '' | *[!0123456789]*) return 0 ;; esac
  [ -n "$term" ] || return 0
  # The turn file says the stop fail wrote with the error, and nothing since.
  [ -f "$file" ] || return 0
  read -r line 2>/dev/null < "$file" || [ -n "$line" ] || return 0
  [ "$line" = "stop $at $term" ] || return 0
  [ "$(close_kind "$1" "$2")" != build ] || phase=build
  [ "$3" = "$phase" ] || return 0
  RETRY_TYPE=$type RETRY_TERMINAL=$term
  case $RETRY_TYPES in *" $type "*) ;; *) RETRY_STATE=not-retryable; return 0 ;; esac
  if [ -f "$file.retries" ]; then
    read -r count last 2>/dev/null < "$file.retries" || true
    case $count in '' | *[!0123456789]*) count=0 ;; esac
    case $last in '' | *[!0123456789]*) last=0 ;; esac
  fi
  # A hand-off newer than the last retry starts the count afresh.
  if [ "$count" -gt 0 ] && have_sqlite && [ -f "$STORE" ]; then
    handed=$(store "$STORE" "select cast(strftime('%s', at) as integer) from handoffs
      where space = $(sql_str "$1") and card = $(sql_str "$2") order by id desc limit 1;" 2>/dev/null) || handed=''
    case $handed in '' | *[!0123456789]*) ;; *) [ "$handed" -le "$last" ] || count=0 ;; esac
  fi
  if [ "$count" -ge "${#RETRY_WAITS[@]}" ]; then
    RETRY_STATE=spent
    return 0
  fi
  RETRY_NTH=$((count + 1)) RETRY_DUE=$((at + RETRY_WAITS[count]))
  if [ "$(date +%s)" -ge "$RETRY_DUE" ]; then RETRY_STATE=due; else RETRY_STATE=waiting; fi
}

# Whether a retry is left, due or waiting, for any card's agent in any
# space, for the watch to run on, and for merges_wake to start it. It reads
# the .error files and the store, and asks hc nothing.
retry_left() {
  local f
  for f in "$TURNS_DIR"/*/*.error; do
    [ -f "$f" ] && retry_parse "$f" || continue
    retry_state "$RETRY_SPACE" "$RETRY_CARD" "$RETRY_PHASE"
    case $RETRY_STATE in due | waiting) return 0 ;; esac
  done
  return 1
}

# The time the next retry that waits falls due, in seconds since 1970, for
# the watch to sleep no longer than till then. It fails when none waits. A
# retry already due is not counted: the pass has tried it, and the next pass,
# a minute on, tries it again.
retry_next() {
  local f next=''
  for f in "$TURNS_DIR"/*/*.error; do
    [ -f "$f" ] && retry_parse "$f" || continue
    retry_state "$RETRY_SPACE" "$RETRY_CARD" "$RETRY_PHASE"
    [ "$RETRY_STATE" = waiting ] || continue
    [ -n "$next" ] && [ "$next" -le "$RETRY_DUE" ] || next=$RETRY_DUE
  done
  [ -n "$next" ] || return 1
  printf '%s\n' "$next"
}

# ocnus's watch's pass on the retries: type continue into each card's agent
# whose retry is due, as the head of this file says, count it in the
# .retries file and record it as a message from ocnus's watch. An .error
# whose agent Herdr says has left the error, or whose card is another
# machine's now or whose space has gone, is removed. One whose agent cannot
# be told about now, as while hc cannot answer for it or a close waits for
# it, is left for the next pass.
retry_pass() {
  local f dir='' n=${#RETRY_WAITS[@]} space card count
  have_hc || return 0
  for f in "$TURNS_DIR"/*/*.error; do
    [ -f "$f" ] && retry_parse "$f" || continue
    space=$RETRY_SPACE card=$RETRY_CARD
    retry_state "$space" "$card" "$RETRY_PHASE"
    [ "$RETRY_STATE" = due ] || continue
    dir=''
    [ ! -d "$SPACES/$space" ] || dir=$(cd -P "$SPACES/$space" && pwd) || dir=''
    if [ -z "$dir" ]; then
      rm -f "$f"
      continue
    fi
    if ! tell_send "$space" "$dir" "$card" continue "$RETRY_TERMINAL"; then
      [ "$TELL_GONE" = 0 ] || rm -f "$f"
      continue
    fi
    count="$RETRY_NTH $(date +%s)"
    { printf '%s\n' "$count" > "${f%.error}.retries.new" && mv -f "${f%.error}.retries.new" "${f%.error}.retries"; } 2>/dev/null ||
      rm -f "$f" "${f%.error}.retries.new"
    say "ocnus: typed continue into $card's agent, $TELL_TERMINAL in the tab $TELL_TAB, after its $RETRY_TYPE: retry $RETRY_NTH of $n."
    tell_record "$space" "$card" continue "ocnus's watch, retry $RETRY_NTH of $n" ||
      say "  note      the retry was sent, but could not be recorded in $STORE, so task log does not show it"
  done
}
