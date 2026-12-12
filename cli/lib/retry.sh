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
# nothing else sees it: `task log` shows such an agent as retrying while the
# watch has a try of it to come, and its card as Retrying, then as hung once
# the tries are spent or with the space's retries off, and its card as Stuck
# (card_agent, in agents.sh), and `task close` presses Esc to end its turn
# before /exit (end_agent, in close.sh).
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
#
# ocnus's watch recovers a hung agent as it retries one that hit an error,
# on the same waits, RETRY_WAITS, the same count, <turn file>.retries, and
# the same setting of the space's, retry_on: it presses Esc in the agent's
# terminal, which ends the turn as Esc typed there does, then types
# continue, so that the agent starts a new turn. The agent is hung from its
# last sign of work plus HANG_SECS, and each try is due RETRY_WAITS[count]
# after that, or after the last retry when that came later (hang_due).
# Hangs and errors draw on the one count (retry_count), which starts afresh
# as it does for the errors: a hand-off newer than the last retry, or a turn
# that ends without an error, whose stop removes it (cli/turn-mark). Esc
# writes no mark, so the count outlives the interrupt.
#
# hang_pass runs on every pass of the watch, after retry_pass. For each
# agent that may be hung by its files alone (hang_files), it reads the agent
# afresh: Herdr has to say it is working in the terminal its turn file
# names (tell_check, in tell.sh), and hang_state has to say its try is due.
# Then it presses Esc and waits for the turn to stop (tell_interrupt), and
# types continue (tell_send) only while hc says the agent is idle or done
# in that terminal and the turn file still holds the line it held before
# Esc, so that a prompt the human typed meanwhile, which writes a newer go,
# or an agent still working, holds continue back. The try counts once Esc
# is pressed, and is recorded as a message from ocnus's watch, "retry 1 of 3
# after a hang", as continue, or as Esc alone when continue was held back.
# A continue held back is kept in .retries, as the word esc after the count
# and the time, and typed at a later pass, once hc says the agent is idle
# or done there and the turn file still holds that line, as when a
# background shell kept hc saying working through the wait, or Esc took
# effect late: the watch's own Esc is never taken for the human's. Nor is
# the human's Esc taken for the watch's: no continue is held back for an
# agent that took a prompt since Esc, and the try's time is taken before
# Esc, so that a prompt typed while the watch waits is newer than the try.
#
# hang_left and hang_next read the files alone, as retry_left and
# retry_next do, so that the watch runs on, is woken (merges_wake) and
# sleeps no longer than till the next try. An agent hang_pass finds not
# working, as once the human pressed Esc, which leaves the turn file at go,
# or whose tab has closed, or whose card another machine holds now, would
# keep the watch running for good: hang_pass writes the turn file's line to
# <turn file>.calm, and hang_files passes over the agent until the turn file
# holds another line. An agent whose continue the watch holds back is never
# passed over so while it is idle or still working in its terminal. With the space's retries off, hang_files passes over
# every agent of the space, so nothing is pressed or typed into a hung agent
# there, and its card shows as Stuck (card_agent, in agents.sh).

# The seconds with no sign of work after which an agent that waits on
# nothing is hung.
HANG_SECS=600

# Whether the agent in the terminal $4 of the card $2 of the space $1, in the
# phase $3, is hung, as the notes above say, as HANG_STATE: none, or, for a
# hung agent, where the watch's tries of it stand, as hang_due gives them:
# off, waiting, due or spent. $5
# is when hc says the terminal's status last changed, in milliseconds since
# 1970, which card_seen and close_doing_in read while hc says it is working,
# and $6 what `hc get --json` said of the terminal, which it asks hc for when
# it is not given. HANG_QUIET is then the seconds since the agent last
# showed a sign of work, and 0 for none. It asks nothing more once one of
# the checks fails, the cheap ones first, so that a working agent costs no
# more than reading its turn file until it has been quiet for HANG_SECS.
#   hang_state <space> <card ID, in upper case> <write-up | build> <terminal> <status ms> [<hc get's answer>]
HANG_STATE=none HANG_QUIET=0 HANG_NTH=0 HANG_DUE=''
hang_state() {
  local file now last mark='' at='' term='' out='' n='' tools='' newest='' began='' phase='' harness='' session='' log='' written='' got=${6:-} hook
  HANG_STATE=none HANG_QUIET=0 HANG_NTH=0 HANG_DUE=''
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
    out=$(hang_tools "$file" "$4") || return 0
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
  HANG_QUIET=$((now - last))
  [ "$HANG_QUIET" -ge 0 ] || HANG_QUIET=0
  hang_due "$1" "$2" "$3" "$last"
}

# How many of the tools of the terminal $2 run, as the .tools file beside the
# turn file $1 counts them (turns.sh): its pre lines that outnumber its post
# lines since its latest batch line, never below none, then the time of the
# file's newest line, of any terminal, or 0, on one line. It prints "0 0"
# when there is no such file, and fails when it cannot read it.
#   hang_tools <turn file> <terminal>
hang_tools() {
  if [ ! -f "$1.tools" ]; then
    printf '0 0\n'
    return 0
  fi
  LC_ALL=C awk -v t="$2" '
    ($1 == "pre" || $1 == "post" || $1 == "batch") && $2 ~ /^[0-9]+$/ {
      if ($2 + 0 > newest) newest = $2 + 0
      if ($3 == t && NF == 3) { if ($1 == "pre") n++; else if ($1 == "batch") n = 0; else if (n > 0) n-- }
    }
    END { printf "%d %d\n", n, newest }' "$1.tools" 2>/dev/null
}

# Where the watch's tries of a hung agent stand, the agent of the card $2 of
# the space $1 in the phase $3, whose last sign of work was at $4, in
# seconds since 1970, as HANG_STATE:
#   off      the space's retries are off (retry_on)
#   spent    the 3 tries it shares with the error retries have been made
#   waiting  a try is to come, at HANG_DUE
#   due      a try is due, since HANG_DUE
# HANG_NTH is which try is next, 1 to 3, for waiting and due. The agent is
# hung from $4 plus HANG_SECS, and the try is due RETRY_WAITS[count] after
# that, or after the last retry when that came later, so that a try whose
# Esc the agent never took is not followed by the next at once.
#   hang_due <space> <card ID, in upper case> <write-up | build> <seconds>
hang_due() {
  local base=$(($4 + HANG_SECS))
  HANG_NTH=0 HANG_DUE=''
  if ! retry_on "$SPACES/$1"; then
    HANG_STATE=off
    return 0
  fi
  retry_count "$1" "$2" "$3"
  if [ "$RETRY_COUNT" -ge "${#RETRY_WAITS[@]}" ]; then
    HANG_STATE=spent
    return 0
  fi
  [ "$RETRY_LAST" -le "$base" ] || base=$RETRY_LAST
  HANG_NTH=$((RETRY_COUNT + 1)) HANG_DUE=$((base + RETRY_WAITS[RETRY_COUNT]))
  if [ "$(date +%s)" -ge "$HANG_DUE" ]; then HANG_STATE=due; else HANG_STATE=waiting; fi
}

# Whether the turn file $1, turns/<space>/<card>.<phase>, is of an agent that
# may be hung with a try to come, by the files alone, for the watch to run
# on (hang_left), to sleep till (hang_next) and to read afresh (hang_pass):
# its .calm file, which hang_pass writes, does not hold the line the turn
# file holds; the turn file says go, from a terminal; that terminal has no
# tool open, as hang_state counts them (hang_tools); there has been no turn
# mark and no line of .tools for HANG_SECS; the space's retries are on
# (retry_on); it is the turn file of the phase the card is in (close_kind,
# in close.sh); and either the count it shares with the error retries has a
# try left (hang_due), or the watch's last try pressed Esc and held continue
# back, with no mark since (retry_count's RETRY_HELD), so that continue is
# yet to be typed, whatever the count. It sets HANG_SPACE, HANG_CARD,
# HANG_PHASE, HANG_TERMINAL and HANG_LINE, the turn file's line, HANG_HELD,
# 1 for a continue held back and 0 otherwise, and HANG_STATE, with HANG_NTH
# and HANG_DUE, as hang_due gives them from the last of those marks, waiting
# or due unless a continue is held back. hc's status and the session's
# transcript may tell of work since, which hang_state reads, so hang_pass
# reads the agent afresh before a try.
#   hang_files <turn file>
HANG_SPACE='' HANG_CARD='' HANG_PHASE='' HANG_TERMINAL='' HANG_LINE='' HANG_HELD=0
hang_files() {
  local f=$1 base=${1##*/} space=${1%/*} line='' mark='' at='' term='' calm='' out='' n='' tools='' phase=write-up
  HANG_SPACE=${space##*/} HANG_CARD=${base%.*} HANG_PHASE=${base##*.} HANG_TERMINAL='' HANG_LINE='' HANG_HELD=0
  HANG_STATE=none HANG_NTH=0 HANG_DUE=''
  valid_name "$HANG_SPACE" && [[ $HANG_CARD =~ $CARD_RE ]] || return 1
  case $HANG_PHASE in write-up | build) ;; *) return 1 ;; esac
  [ -f "$f" ] || return 1
  read -r line 2>/dev/null < "$f" || [ -n "$line" ] || return 1
  read -r mark at term <<< "$line"
  [ "$mark" = go ] && [ -n "$term" ] || return 1
  case $at in '' | *[!0123456789]*) return 1 ;; esac
  if [ -f "$f.calm" ]; then
    read -r calm 2>/dev/null < "$f.calm" || true
    [ "$calm" != "$line" ] || return 1
  fi
  out=$(hang_tools "$f" "$term") || return 1
  read -r n tools <<< "$out"
  case $n$tools in '' | *[!0123456789]*) return 1 ;; esac
  [ "$n" = 0 ] || return 1
  [ "$tools" -le "$at" ] || at=$tools
  [ $(($(date +%s) - at)) -ge "$HANG_SECS" ] || return 1
  retry_on "$SPACES/$HANG_SPACE" || return 1
  [ "$(close_kind "$HANG_SPACE" "$HANG_CARD")" != build ] || phase=build
  [ "$HANG_PHASE" = "$phase" ] || return 1
  hang_due "$HANG_SPACE" "$HANG_CARD" "$HANG_PHASE" "$at"
  # The watch's own Esc is the last the files tell of, its continue held
  # back: the try came after every mark.
  [ "$RETRY_HELD" = 1 ] && [ "$RETRY_LAST" -gt "$at" ] && HANG_HELD=1
  if [ "$HANG_HELD" = 0 ]; then
    case $HANG_STATE in waiting | due) ;; *) return 1 ;; esac
  fi
  HANG_TERMINAL=$term HANG_LINE=$line
}

# Whether a try is left, due or waiting, for an agent of any card in any
# space that may be hung, by its files alone (hang_files), for the watch to
# run on, and for merges_wake to start it. It reads each turn file,
# turns/<space>/<card>.<phase>, which the globs of its loop match and none
# of the files beside it, and asks hc nothing.
hang_left() {
  local f=''
  for f in "$TURNS_DIR"/*/*.write-up "$TURNS_DIR"/*/*.build; do
    [ -f "$f" ] || continue
    ! hang_files "$f" || return 0
  done
  return 1
}

# The time the next try that waits for an agent that may be hung falls due,
# by its files alone (hang_files), in seconds since 1970, for the watch to
# sleep no longer than till then. It fails when none waits. A try already
# due is not counted, as retry_next counts none: the pass has read it, and
# the next pass, a minute on, reads it again.
hang_next() {
  local f='' next=''
  for f in "$TURNS_DIR"/*/*.write-up "$TURNS_DIR"/*/*.build; do
    [ -f "$f" ] && hang_files "$f" || continue
    [ "$HANG_STATE" = waiting ] || continue
    [ -n "$next" ] && [ "$next" -le "$HANG_DUE" ] || next=$HANG_DUE
  done
  [ -n "$next" ] || return 1
  printf '%s\n' "$next"
}

# Pass over the agent of the turn file $1 until that file holds another line
# than $2: write $2 to <turn file>.calm (hang_files).
#   hang_calm <turn file> <its line>
hang_calm() {
  { printf '%s\n' "$2" > "$1.calm.new" && mv -f "$1.calm.new" "$1.calm"; } 2>/dev/null ||
    rm -f "$1.calm.new" 2>/dev/null || true
}

# ocnus's watch's pass on the hung agents: press Esc in each card's agent
# whose try is due, then type continue into it, as the notes above say,
# count the try in the .retries file and record it as a message from
# ocnus's watch. A try whose continue was held back is kept in .retries
# with the word esc, and a later pass types that continue once hc says the
# agent is idle or done in its terminal, its turn file holding the line it
# held before Esc, then keeps the try without the word: the watch's own Esc
# is never taken for the human's. An agent Herdr says is not working in
# the terminal its turn file names, as once the human pressed Esc or its
# tab closed, or whose card is another machine's now or whose space has
# gone, is passed over until its turn file changes (hang_calm). One whose
# agent cannot be read now, as while hc cannot answer for it or a close
# waits for it, is left for the next pass.
hang_pass() {
  local f='' dir='' n=${#RETRY_WAITS[@]} space='' card='' phase='' term='' line='' nth=0 held=0 made=0 last=0 at='' why=''
  have_hc || return 0
  for f in "$TURNS_DIR"/*/*.write-up "$TURNS_DIR"/*/*.build; do
    [ -f "$f" ] && hang_files "$f" || continue
    space=$HANG_SPACE card=$HANG_CARD phase=$HANG_PHASE term=$HANG_TERMINAL line=$HANG_LINE
    held=$HANG_HELD made=$RETRY_COUNT last=$RETRY_LAST
    dir=''
    [ ! -d "$SPACES/$space" ] || dir=$(cd -P "$SPACES/$space" && pwd) || dir=''
    if [ -z "$dir" ]; then
      hang_calm "$f" "$line"
      continue
    fi
    # The continue of the watch's last try, held back after its Esc, once
    # the agent has stopped there.
    if [ "$held" = 1 ]; then
      AGENT_SEEN='' AGENT_TERMINAL=''
      if tell_send "$space" "$dir" "$card" continue "$term" idle; then
        hang_count "$f" "$made" "$last"
        say "ocnus: typed continue into $card's agent, $term in the tab $TELL_TAB, now that it has stopped after the Esc of retry $made of $n after a hang."
        tell_record "$space" "$card" continue "ocnus's watch, retry $made of $n after a hang" ||
          say "  note      the continue was sent, but could not be recorded in $STORE, so task log does not show it"
        continue
      fi
      # Not to be read now, or moved on, but for an agent still working in
      # that terminal, whose next try may be due.
      [ "$TELL_GONE" = 1 ] || continue
      if [ "$AGENT_SEEN" != working ] || [ "$AGENT_TERMINAL" != "$term" ]; then
        hang_calm "$f" "$line"
        continue
      fi
    fi
    # Afresh: working in that terminal, as Herdr says, and hung, with its
    # try due, as hang_state reads it. An agent with a continue held back
    # that stops meanwhile gets it at the next pass.
    if ! tell_check "$space" "$dir" "$card" "$term" working; then
      [ "$TELL_GONE" = 0 ] || [ "$held" = 1 ] || hang_calm "$f" "$line"
      continue
    fi
    hang_state "$space" "$card" "$phase" "$term" "$AGENT_MS"
    [ "$HANG_STATE" = due ] || continue
    nth=$HANG_NTH
    [ "$(turn_line "$space" "$card" "$phase")" = "$line" ] || continue
    # The try's time is taken before Esc, so that a prompt the human types
    # while tell_interrupt waits is newer than the try, as hang_files reads
    # them, and is never taken for the watch's own Esc.
    at=$(date +%s)
    if ! tell_interrupt "$space" "$dir" "$card" "$term"; then
      [ "$TELL_GONE" = 0 ] || [ "$held" = 1 ] || hang_calm "$f" "$line"
      continue
    fi
    # The try counts once Esc is pressed. Its continue is held back until
    # it is typed, but for an agent whose turn file says it took a prompt
    # since Esc, which needs none, so that no later pass types it.
    why=''
    if [ "$(turn_line "$space" "$card" "$phase")" != "$line" ]; then
      hang_count "$f" "$nth" "$at"
      why="types no continue, since its turn file says it took a prompt since Esc"
    else
      hang_count "$f" "$nth" "$at" esc
      if tell_send "$space" "$dir" "$card" continue "$term" idle; then
        hang_count "$f" "$nth" "$at"
        say "ocnus: pressed Esc in $card's agent, $term in the tab $TELL_TAB, which looked hung, then typed continue: retry $nth of $n after a hang."
        tell_record "$space" "$card" continue "ocnus's watch, retry $nth of $n after a hang" ||
          say "  note      the try was made, but could not be recorded in $STORE, so task log does not show it"
        continue
      fi
      why=${TELL_WHY% Nothing was typed.} why="holds continue back, since ${why%.}"
    fi
    say "ocnus: pressed Esc in $card's agent, $term, which looked hung, and $why: retry $nth of $n after a hang."
    tell_record "$space" "$card" Esc "ocnus's watch, retry $nth of $n after a hang" ||
      say "  note      the try was made, but could not be recorded in $STORE, so task log does not show it"
  done
}

# Write the .retries file beside the turn file $1: the count $2, the time of
# the last retry $3, and the word $4 when it is given, esc for a hang's try
# whose continue is held back (retry_count).
#   hang_count <turn file> <count> <seconds> [esc]
hang_count() {
  { printf '%s %s%s\n' "$2" "$3" "${4:+ $4}" > "$1.retries.new" && mv -f "$1.retries.new" "$1.retries"; } 2>/dev/null ||
    rm -f "$1.retries.new" 2>/dev/null || true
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
  local file=$TURNS_DIR/$1/$2.$3 type='' at='' term='' line='' phase=write-up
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
  retry_count "$1" "$2" "$3"
  if [ "$RETRY_COUNT" -ge "${#RETRY_WAITS[@]}" ]; then
    RETRY_STATE=spent
    return 0
  fi
  RETRY_NTH=$((RETRY_COUNT + 1)) RETRY_DUE=$((at + RETRY_WAITS[RETRY_COUNT]))
  if [ "$(date +%s)" -ge "$RETRY_DUE" ]; then RETRY_STATE=due; else RETRY_STATE=waiting; fi
}

# The retries ocnus's watch has made of the agent of the card $2 of the
# space $1, in the phase $3, for an error or a hang alike, which share the
# count, as RETRY_COUNT, and when it made the last of them, as RETRY_LAST,
# in seconds since 1970, as <turn file>.retries keeps them, "<count> <time>",
# with a third word, esc, while the last was a hang's try whose continue was
# held back after Esc (hang_pass): RETRY_HELD is 1 then, and 0 otherwise. A
# hand-off newer than the last retry starts the count afresh: none, with
# RETRY_LAST and RETRY_HELD 0. With no file, or one that cannot be read,
# there are none.
#   retry_count <space> <card ID, in upper case> <write-up | build>
RETRY_COUNT=0 RETRY_LAST=0 RETRY_HELD=0
retry_count() {
  local file=$TURNS_DIR/$1/$2.$3.retries count=0 last=0 word='' handed=''
  RETRY_COUNT=0 RETRY_LAST=0 RETRY_HELD=0
  if [ -f "$file" ]; then
    read -r count last word 2>/dev/null < "$file" || true
    case $count in '' | *[!0123456789]*) count=0 ;; esac
    case $last in '' | *[!0123456789]*) last=0 ;; esac
  fi
  # A hand-off newer than the last retry starts the count afresh.
  if [ "$count" -gt 0 ] && have_sqlite && [ -f "$STORE" ]; then
    handed=$(store "$STORE" "select cast(strftime('%s', at) as integer) from handoffs
      where space = $(sql_str "$1") and card = $(sql_str "$2") order by id desc limit 1;" 2>/dev/null) || handed=''
    case $handed in '' | *[!0123456789]*) ;; *) [ "$handed" -le "$last" ] || count=0 last=0 word='' ;; esac
  fi
  RETRY_COUNT=$count RETRY_LAST=$last
  [ "$count" = 0 ] || [ "$word" != esc ] || RETRY_HELD=1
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

# What the retries do in a space, on or off, for an agent that hits an error
# and for one that hangs, and how to turn them the other way.
#   retry_say <space> <on|off>
retry_say() {
  if [ "$2" = on ]; then
    say "Retries are on in '$1': when a card's agent here hits an error waiting can fix, such as a server error or a rate limit, ocnus's watch types continue into its tab 1, 5 and 15 minutes after its latest error, and when one hangs, it presses Esc there, then types continue, 1, 5 and 15 minutes after it is counted as hung, 3 retries in all for both, before its card shows as Stuck."
    say "Turn them off with: ocnus space retry $1 off"
  else
    say "Retries are off in '$1': a card's agent here that hits an error or hangs is not retried, and its card shows as Stuck at once."
    say "Turn them on with: ocnus space retry $1 on"
  fi
}
