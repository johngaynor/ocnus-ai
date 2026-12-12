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
#
# The retries are on in every space until the human turns them off there,
# with `ocnus space retry <name> off` (space_retry), which writes the
# space's retry file, holding off, as `space automerge` keeps auto merge in
# its automerge file (automerge.sh), but the other way round: on removes
# the file. In a space whose retries are off, retry_state says off for
# every card, before all else, so no retry goes, none is left for the watch
# to run on for, and an agent that hits an error there stays at the error,
# its card Stuck at once, as before the retries. Its .error is kept.

# A hung agent: one whose call to the model has stopped without the turn
# ending on an error, as on a request that times out or a connection that
# drops. Claude Code tells Herdr it is working for as long as it waits, so
# nothing else sees it: `task log` shows such an agent as hung (card_agent,
# in agents.sh), and its card as Stuck, and `task close` presses Esc to end
# its turn before /exit (end_agent, in close.sh).
#
# hang_state counts an agent as hung when all of these hold:
#   - hc says its terminal is working;
#   - the turn file of the card's phase says go, written from that terminal
#     (turns.sh), so its turn goes on: an agent that ended its turn to wait
#     for a command or test run in the background has it at stop;
#   - no tool of that terminal's runs, as the turn hooks' .tools file
#     counts them: a pre with no post after it, and no batch line of the
#     terminal's since, is a command, a test run or a subagent the agent
#     waits on in the foreground, while a call that is denied, which gets
#     no post, is over once its batch has resolved;
#   - no subagent from that terminal runs, in the foreground or the
#     background (subagents_running, in subagents.sh);
#   - its command line, as hc gives it, carries the card's turn hook that
#     marks a batch of tool calls that has resolved, since a session started
#     before the turn hooks marked one, or with another harness, writes go
#     at each tool call and no end, so a long command would look like a
#     hang;
#   - for HANG_SECS, 10 minutes, there has been no sign of work: no turn
#     mark, no line in the .tools file, no change of the status hc gives,
#     and no write to the session's transcript, its output.
# A command the agent left running in the background while its turn goes
# on does not hold it off: only what it waits on does.

# The seconds with no sign of work after which an agent that waits on
# nothing is hung.
HANG_SECS=600

# Whether the agent in the terminal $4 of the card $2 of the space $1, in the
# phase $3, is hung, as the notes above say, as HANG_STATE: hung or none. $5
# is when hc says the terminal's status last changed, in milliseconds since
# 1970, which card_seen and close_doing_in read while hc says it is working,
# and $6 what `hc get --json` said of the terminal, which it asks hc for when
# it is not given. HANG_QUIET is then the seconds since the agent last
# showed a sign of work, and 0 for none. It asks nothing more once one of
# the checks fails, the cheap ones first, so that a working agent costs no
# more than reading its turn file until it has been quiet for HANG_SECS.
#   hang_state <space> <card ID, in upper case> <write-up | build> <terminal> <status ms> [<hc get's answer>]
HANG_STATE=none HANG_QUIET=0
hang_state() {
  local file now last mark='' at='' term='' out='' n='' tools='' newest='' began='' phase='' harness='' session='' log='' written='' got=${6:-} hook
  HANG_STATE=none HANG_QUIET=0
  valid_name "$1" && [[ $2 =~ $CARD_RE ]] && [ -n "$4" ] || return 0
  case $3 in write-up | build) ;; *) return 0 ;; esac
  case ${5:-} in '' | *[!0123456789]*) return 0 ;; esac
  now=$(date +%s) last=$(($5 / 1000))
  [ $((now - last)) -ge "$HANG_SECS" ] || return 0
  # Its turn goes on, as from that terminal, quiet since.
  file=$TURNS_DIR/$1/$2.$3
  [ -f "$file" ] || return 0
  read -r mark at term 2>/dev/null < "$file" || [ -n "$mark" ] || return 0
  [ "$mark" = go ] && [ "$term" = "$4" ] || return 0
  case $at in '' | *[!0123456789]*) return 0 ;; esac
  [ "$at" -le "$last" ] || last=$at
  [ $((now - last)) -ge "$HANG_SECS" ] || return 0
  # No tool of that terminal's runs, and no tool of the session's has been
  # called or ended, nor a batch of them resolved, since: the count of its
  # tools and the newest line's time.
  if [ -f "$file.tools" ]; then
    out=$(LC_ALL=C awk -v t="$4" '
      ($1 == "pre" || $1 == "post" || $1 == "batch") && $2 ~ /^[0-9]+$/ {
        if ($2 + 0 > newest) newest = $2 + 0
        if ($3 == t && NF == 3) { if ($1 == "pre") n++; else if ($1 == "batch") n = 0; else if (n > 0) n-- }
      }
      END { printf "%d %d\n", n, newest }' "$file.tools" 2>/dev/null) || return 0
    read -r n tools <<< "$out"
    case $n$tools in '' | *[!0123456789]*) return 0 ;; esac
    [ "$n" = 0 ] || return 0
    [ "$tools" -le "$last" ] || last=$tools
    [ $((now - last)) -ge "$HANG_SECS" ] || return 0
  fi
  ! subagents_running "$1" "$2" "$3" "$4" || return 0
  # The session's transcript, written as the agent works.
  newest=$(newest_session "$1" "$2" "$3" 2>/dev/null) || newest=''
  if [ -n "$newest" ]; then
    IFS=$SESSION_SEP read -r began phase harness session <<< "$newest"
    if log=$(session_transcript "$session"); then
      written=$(perl -e 'my @s = stat $ARGV[0]; print $s[9] if @s' "$log" 2>/dev/null) || written=''
      case $written in '' | *[!0123456789]*) ;; *) [ "$written" -le "$last" ] || last=$written ;; esac
      [ $((now - last)) -ge "$HANG_SECS" ] || return 0
    fi
  fi
  # Its command line carries the hook that marks a batch that has resolved,
  # written into the JSON of --settings= as turn_hooks writes it, looked for
  # by the end of turn-mark's path, as turn_rest looks for its Stop hook
  # (turns.sh).
  [ -n "$got" ] || got=$(hc_cmd get "$4" --json 2>/dev/null) || got=''
  [ -n "$got" ] || return 0
  hook=$(json_str "/cli/turn-mark' batch $(sh_quote "$file")")
  [ "$(printf '%s' "$got" | jq -r --arg hook "$hook" '
    any(.foreground.argv[]? | strings; startswith("--settings=") and contains($hook))' 2>/dev/null)" = true ] || return 0
  HANG_STATE=hung HANG_QUIET=$((now - last))
  [ "$HANG_QUIET" -ge 0 ] || HANG_QUIET=0
}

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
#   off            the space's retries are off (retry_on), whatever the
#                  error, or none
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
  if ! retry_on "$SPACES/$1"; then
    RETRY_STATE=off
    return 0
  fi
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

# Whether ocnus's watch retries an agent that hit an error in the space whose
# folder is given: yes, unless the first line of its retry file is off,
# with any blanks around it. No file, a file that holds anything else, or
# one that cannot be read leaves the retries on.
#   retry_on <the space's folder>
retry_on() {
  local line=''
  [ -f "$1/retry" ] || return 0
  { IFS= read -r line || [ -n "$line" ]; } < "$1/retry" 2>/dev/null || return 0
  line=${line#"${line%%[![:space:]]*}"}
  line=${line%"${line##*[![:space:]]}"}
  [ "$line" != off ]
}

# ocnus space retry <name> [on|off|--json]: say whether ocnus's watch
# retries an agent that hit an error in the space, or turn the retries off
# or back on there. --json says it as one line for programs: the space,
# whether they are on, and the file that turns them off. Every word is
# checked, and the space too, before anything is written.
space_retry() {
  local name=${1:-} dir file usage='usage: ocnus space retry <name> [on|off|--json]'
  [ "$#" -le 2 ] || die "$usage"
  case ${2:-} in
    '' | on | off | --json) ;;
    *) die "'$2' is not on, off or --json. $usage" ;;
  esac
  dir=$(space_dir "$name")
  file=$dir/retry
  case ${2:-} in
    off)
      { printf 'off\n' > "$file.new.$$" && mv -f "$file.new.$$" "$file"; } 2>/dev/null || {
        rm -f "$file.new.$$" 2>/dev/null || true
        die "could not write $file, so the retries are as they were in '$name'."
      }
      retry_say "$name" off
      ;;
    on)
      rm -f "$file" 2>/dev/null || die "could not remove $file, so the retries are still off in '$name'."
      retry_say "$name" on
      ;;
    --json)
      local on=false
      ! retry_on "$dir" || on=true
      printf '{"space":"%s","retry":%s,"file":"%s"}\n' "$(json_str "$name")" "$on" "$(json_str "$file")"
      ;;
    *)
      if retry_on "$dir"; then retry_say "$name" on; else retry_say "$name" off; fi
      ;;
  esac
}

# What the retries do in a space, on or off, and how to turn them the other
# way.
#   retry_say <space> <on|off>
retry_say() {
  if [ "$2" = on ]; then
    say "Retries are on in '$1': when a card's agent here hits an error waiting can fix, such as a server error or a rate limit, ocnus's watch types continue into its tab 1, 5 and 15 minutes after its latest error, 3 retries in all, before its card shows as Stuck."
    say "Turn them off with: ocnus space retry $1 off"
  else
    say "Retries are off in '$1': a card's agent here that hits an error is not retried, and its card shows as Stuck at once."
    say "Turn them on with: ocnus space retry $1 on"
  fi
}
