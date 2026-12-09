# Resuming a card whose tab is closed: `task resume` opens the card's tab
# again and continues its recorded Claude Code session there, so that the
# human can answer it in their own words. Sourced by cli/ocnus.
#
# The session is the one of the phase the card is in, as its latest hand-off
# says (close_kind, in close.sh): its write-up session, or a researched
# card's, until the work starts, then its build session. Of that phase's
# sessions, it is the newest `task new` or `task build` recorded
# (sessions.sh), which is continued by its ID with claude's --resume=<ID>,
# while Claude Code keeps its transcript. A researched card's session is
# recorded as a write-up session, as `task new` starts it. The session comes
# back on its phase's
# profile, model and effort (profile_args, in task.sh), which a bare
# `claude --resume` would not give it.
#
# The tab is opened as the phase opened it first (open_agent_tab, in
# task.sh), with the Herdr app open or closed, under the same name and in the
# same folder:
#   write-up  the tab named after the card, in the space's folder, as `task
#             new` opens it
#   research  the tab named after the card, in the space's folder, as `task
#             new` opens it for a researched card, whose research step
#             works in its task by the task's path
#   build     the tab named after the task's folder, in the task, or in its
#             worktree when the task has one, as `task start` opens it
# The tab runs `ocnus task resume <space> <card> --in-tab`, and the message
# after it when one is given, which starts claude in the tab (resume_in_tab).
# A tab of the card's still open with only its shell running, as once the
# agent has exited there, gets the same command typed into it instead, as
# ocnus's watch wakes an agent that has exited (agent_wake, in merges.sh).
# Run in that shell itself, it continues the session there, in its own place,
# since its own terminal is no agent of the card's (resume_leave_here).
#
# It refuses, saying why and changing nothing: a card whose agent still runs
# in its tab, whatever it is doing; a card that has ended, merged or closed;
# a card handed over to another machine (handover.sh);
# a phase with no session recorded, or whose session runs on another harness;
# a session whose transcript Claude Code no longer keeps; a harness here
# other than claude, since --resume is Claude Code's; a build phase with no
# task to open the tab in; and a session a `task close`
# still waits to put away (session_closing, in agents.sh), whose tab may yet
# close with whatever runs in it.
#
# A parked card is one that waits on the human with no agent running: its
# latest hand-off is a needs-human question, its tab is closed or holds only
# its shell, its session can be continued, and no `task close` still waits
# to put it away (card_parked). `task handoff` parks a card once its agent
# asks, by starting that close (handoff_park, in handoff.sh). A stacked
# slice whose pr step waits for the pull request below to open, as pr
# waiting, is parked the same way, though no question waits on the human,
# and ocnus's watch resumes it once that one opens (stack_waits, in
# stack.sh). `task answer` resumes one with the answer (answer_send, in
# asks.sh), and ocnus's watch on the merges with its message (agent_wake,
# in merges.sh), the same way (resume_card): its tab opens without Herdr
# showing it, as with --no-focus, or its shell is typed into, and the
# message goes to the agent as if typed in the tab. `task asks` marks its
# question parked.
#
# `task build --continue` continues a build session with the same code
# (resume_exec), from the task's tab. `task restart` finds a card's session
# the same way (resume_find), but ends it and starts a fresh one in its
# place, in a tab that is open (restart.sh).

RESUME_USAGE='usage: ocnus task resume <space> <card> [--no-focus] [--] [<message>]'

# What resume_pick found for a card: the session's kind, write-up, research
# or build, as close_kind names it; its session ID; the folder its tab runs
# in; and the tab's name.
RESUME_KIND='' RESUME_SESSION='' RESUME_FOLDER='' RESUME_TAB=''

# Print the folder a task's tab runs in: its one worktree, where git and the
# repo's own docs work as usual, or the task's folder above several, as
# `task start` and `task new` open it (task_make, in task.sh). A worktree is
# a folder holding .git.
#   resume_folder <the task's folder>
resume_folder() {
  local tdir=$1 f one='' n=0
  for f in "$tdir"/*/; do
    [ -e "${f%/}/.git" ] || continue
    one=${f%/} n=$((n + 1))
  done
  if [ "$n" = 1 ]; then printf '%s\n' "$one"; else printf '%s\n' "$tdir"; fi
}

# Find the session a card is resumed in, and where its tab goes, in the
# RESUME_* values, or fail, saying why in RESUME_WHY, with nothing changed.
# It stops nothing, so that `task answer` and ocnus's watch can ask it of a
# card (card_parked). With fresh as $4, as `task restart` asks it
# (restart.sh), the session is one to end and start afresh, not to
# continue: whether Claude Code keeps its transcript is not asked, since a
# fresh session needs none, and why it fails is said for a restart. With
# picked-up as $5 too, as the tab `task pickup` opens asks it (restart.sh),
# the card has just come from another machine, whose sessions it did not
# bring, so no session recorded here is asked for: the fresh one is the
# card's first here. A researched card's agent is in the space's folder, as
# any write-up agent is, and a build agent in the task `task pickup` made
# again for the build card, on its branch, found as for any card. A card handed over to another machine, whose latest
# row here is its handover, is refused either way.
#   resume_find <space> <card ID, in upper case> <the space's folder> [fresh [picked-up]]
RESUME_WHY=''
resume_find() {
  local name=$1 card=$2 dir=$3 fresh=${4:-} picked=${5:-} phase=write-up newest at kind harness session tdir verb=continue
  RESUME_KIND='' RESUME_SESSION='' RESUME_FOLDER='' RESUME_TAB='' RESUME_WHY=''
  [ "$fresh" != fresh ] || verb=restart
  # done with merged next is where a card ends: it merged, or the human
  # closed it before it was built (handoff.sh).
  if have_sqlite && [ -f "$STORE" ] &&
    [ "$(store "$STORE" "select coalesce((select status = 'done' and next = 'merged'
      from handoffs where space = $(sql_str "$name") and card = $(sql_str "$card") order by id desc limit 1), 0);" 2>/dev/null)" = 1 ]; then
    RESUME_WHY="$card has ended: its work has merged, or it was closed, so there is no session to $verb (see: ocnus task log $name $card)."
    return 1
  fi
  if handed_over "$name" "$card"; then
    RESUME_WHY="$(handed_over_why "$name" "$card") There is no session here to $verb."
    return 1
  fi
  [ "${HARNESS##*/}" = claude ] || {
    if [ "$fresh" = fresh ]; then
      RESUME_WHY="task restart starts a fresh Claude Code session, with claude's --session-id=, and the harness here is '$HARNESS'."
    else
      RESUME_WHY="task resume continues a Claude Code session, with claude's --resume, and the harness here is '$HARNESS'."
    fi
    return 1
  }
  kind=$(close_kind "$name" "$card")
  [ "$kind" != build ] || phase=build
  if [ "$picked" = picked-up ]; then
    session=''
  else
    newest=$(newest_session "$name" "$card" "$phase") || {
      RESUME_WHY="could not read the sessions recorded in $STORE, so $card's session could not be found."
      return 1
    }
    [ -n "$newest" ] || {
      RESUME_WHY="$card has no $kind session recorded, so there is no session to $verb: ocnus records the session of each agent task new or task build starts."
      return 1
    }
    IFS=$SESSION_SEP read -r at phase harness session <<< "$newest"
    [ "${harness##*/}" = claude ] && [ -n "$session" ] || {
      RESUME_WHY="$card's $kind session runs on '$harness', whose sessions ocnus cannot $verb."
      return 1
    }
    [ "$fresh" = fresh ] || session_transcript "$session" >/dev/null || {
      RESUME_WHY="Claude Code no longer keeps the transcript of $card's $kind session, $session, so there is nothing to continue."
      return 1
    }
  fi
  RESUME_KIND=$kind RESUME_SESSION=$session RESUME_FOLDER=$dir RESUME_TAB=$card
  # A write-up agent works in the space's folder, a researched card's too,
  # whose research task may have gone by now.
  [ "$kind" = build ] || return 0
  # A build agent works in the task's; task_folder says why when there is
  # none, or more than one, as die does, which ends only the command
  # substitution.
  tdir=$(task_folder "$dir" "$card" 2>&1) || {
    RESUME_WHY=${tdir#ocnus: }
    RESUME_WHY=${RESUME_WHY% Nothing was changed.}
    RESUME_KIND='' RESUME_SESSION='' RESUME_FOLDER='' RESUME_TAB=''
    return 1
  }
  RESUME_FOLDER=$(resume_folder "$tdir")
  RESUME_TAB=${tdir##*/}
}

# resume_find, or stop, saying why, with nothing changed.
#   resume_pick <space> <card ID, in upper case> <the space's folder>
resume_pick() {
  resume_find "$@" || die "$RESUME_WHY Nothing was changed."
}

# Whether a card is parked: it waits on the human with no agent running, and
# can be resumed. Its latest hand-off is a needs-human question of its
# agent's, or the pr step's wait for the pull request below, pr waiting,
# and not ocnus's watch's question about a card it could not start
# (chain.sh), which has no agent. Herdr's tabs of the space were read
# (agents_read), and card_seen, run last for the card, found its tab closed,
# or holding only its own shell, as once its agent has exited there. And the
# session of the phase it is in can be continued (resume_find), with the
# harness on the PATH to continue it in. While a `task close` still waits to
# put that session away, as the one `task handoff` starts once the agent
# asks, the card is closing, not parked yet (session_closing, in agents.sh):
# its tab may close yet, with whatever was typed into it. It leaves the
# RESUME_* values as resume_find found them, and says why it is not in
# RESUME_WHY.
#   card_parked <space> <card ID, in upper case> <the space's folder>
card_parked() {
  local name=$1 card=$2 dir=$3 last='' low
  RESUME_WHY=''
  [ "$AGENTS_ON" = 1 ] || {
    RESUME_WHY="neither herdr-core nor the Herdr app could list the tabs of the space for '$name', so whether $card's agent still runs could not be told."
    return 1
  }
  case $AGENT_SEEN in
    closed | none) ;;
    *)
      RESUME_WHY="$card's agent is still in its tab $AGENT_TAB, and $(resume_doing "$AGENT_SEEN"), so there is nothing to resume."
      return 1
      ;;
  esac
  if have_sqlite && [ -f "$STORE" ]; then
    last=$(store "$STORE" "select step || ' ' || status from handoffs
      where space = $(sql_str "$name") and card = $(sql_str "$card") order by id desc limit 1;" 2>/dev/null) || last=''
  fi
  case $last in
    'start needs-human') RESUME_WHY="$card waits on the question of ocnus's watch, which no agent takes, so there is no agent to resume." ;;
    *' needs-human' | 'pr waiting') ;;
    *) RESUME_WHY="$card waits on no question of its agent's, so it is not parked." ;;
  esac
  [ -z "$RESUME_WHY" ] || return 1
  resume_find "$name" "$card" "$dir" || return 1
  command -v "$HARNESS" >/dev/null 2>&1 || {
    RESUME_WHY="'$HARNESS' is not on your PATH, so there is no harness to continue the session in. Install it, or set OCNUS_HARNESS to the one you use."
    return 1
  }
  low=$(printf '%s' "$card" | tr '[:upper:]' '[:lower:]')
  ! session_closing "$name" "$card" "$low" || {
    RESUME_WHY=$(resume_closing_why "$card" "$RESUME_KIND")
    return 1
  }
}

# Why a card's session cannot be resumed while a `task close` waits to put
# it away (session_closing, in agents.sh).
#   resume_closing_why <card ID, in upper case> <write-up|research|build>
resume_closing_why() {
  printf "%s's %s session is being put away: a task close waits in herdr-core for its agent's turn to end, and its tab may close yet. Try again once it has ended." "$1" "$2"
}

# Check, before any tab opens, the profile the session comes back on, as
# profile_args reads it for the session's kind: one that is not linked, a
# settings file that is not valid, or no key saved for the API stops it here
# rather than in the tab. It runs in a command substitution, since
# profile_args stops with die, and fails with why in RESUME_WHY.
#   resume_profile <space> <card ID, in upper case>
resume_profile() {
  local name=$1 card=$2 why profile=$CARD_PROFILE settings=$CARD_SETTINGS phase=write-up
  case $RESUME_KIND in
    build) profile=$BUILD_PROFILE settings=$BUILD_SETTINGS phase=build ;;
    research) profile=$RESEARCH_PROFILE settings=$RESEARCH_SETTINGS ;;
  esac
  why=$(profile_args "$profile" "$settings" "$name" "$card" "$phase" 2>&1 >/dev/null) && return 0
  RESUME_WHY=${why#ocnus: }
  [ -n "$RESUME_WHY" ] || RESUME_WHY="the $RESUME_KIND profile could not be read, so the session could not be continued on it."
  return 1
}

# Continue a card's session in its tab, with the message, once resume_find
# has found it, by what card_seen last found there: a tab that is closed is
# opened again as its phase opened it (open_agent_tab), running `task resume
# --in-tab`, and a tab holding only its shell gets that command typed into
# the shell. Either way the message comes after --, which ends task resume's
# options, so that one that starts with - is still the message. With
# AGENT_FOCUS 0, the tab opens without Herdr showing it. It
# leaves RESUME_TERMINAL, the terminal the session continues in, or nothing
# when it is not known, and RESUME_HOW, where it is, in a few words, or
# fails with why in RESUME_WHY, having opened and typed nothing.
#   resume_open <space> <card ID, in upper case> <the space's folder> <message>
RESUME_TERMINAL='' RESUME_HOW=''
resume_open() {
  local name=$1 card=$2 dir=$3 msg=$4 t text low='' why=''
  RESUME_TERMINAL='' RESUME_HOW='' RESUME_WHY=''
  # A session a close still waits to put away is left to it: a tab opened
  # now would be a second one, and a command typed into its shell would be
  # ended with its tab. The closes are read afresh, as one may have started
  # since they were read.
  low=$(printf '%s' "$card" | tr '[:upper:]' '[:lower:]')
  if session_closing "$name" "$card" "$low" fresh; then
    RESUME_WHY=$(resume_closing_why "$card" "$RESUME_KIND")
    return 1
  fi
  case $AGENT_SEEN in
    closed)
      if ! open_agent_tab "$name" "$dir" "$RESUME_FOLDER" "$RESUME_TAB" "$card" "$msg" \
        "$REPO/cli/ocnus" task resume "$name" "$card" --in-tab --; then
        RESUME_WHY=$AGENT_ERROR
        return 1
      fi
      RESUME_TERMINAL=$AGENT_TERMINAL
      if [ "$AGENT_IN_APP" = 1 ]; then
        RESUME_HOW="in its tab $RESUME_TAB, in the space for '$name'"
      else
        RESUME_HOW="in herdr-core${AGENT_TERMINAL:+, in terminal $AGENT_TERMINAL}, since the Herdr app is not open"
      fi
      ;;
    none)
      # The tab holds only its shell: the command is typed into it.
      t=$AGENT_TERMINAL
      [ -n "$t" ] || {
        RESUME_WHY="$card's tab $AGENT_TAB is open, but none of its terminals is live, so the session could not be continued there. Close the tab, then run this again."
        return 1
      }
      text="$(sh_quote "$REPO/cli/ocnus") task resume $(sh_quote "$name") $card --in-tab --"
      [ -z "$msg" ] || text="$text $(sh_quote "$msg")"
      # As a command, so that the shell gets it as typed whatever terminal
      # this runs in (hc_send_command).
      why=$(hc_send_command "$t" "$text" 2>&1 >/dev/null) || {
        why=$(hc_reason "$why")
        RESUME_WHY="could not type the command into $t, in $card's tab $AGENT_TAB${why:+: $why}."
        return 1
      }
      RESUME_TERMINAL=$t RESUME_HOW="in its tab $AGENT_TAB, in $t, where only its shell was running"
      ;;
    *)
      RESUME_WHY="$card's agent is still in its tab $AGENT_TAB, and $(resume_doing "$AGENT_SEEN"), so there is nothing to resume: go on in that tab."
      return 1
      ;;
  esac
}

# Resume a parked card for a command that answers it or wakes it, `task
# answer` and ocnus's watch, once card_parked has said it is parked: as
# `task resume --no-focus` with the message does, its tab opens without
# Herdr showing it, or its shell is typed into, and its session continues
# with the message, as if typed in the tab. It stops nothing: it leaves
# RESUME_TERMINAL and RESUME_HOW as resume_open does, or fails with why in
# RESUME_WHY, having opened and typed nothing. Recording and ocnus's watch
# are woken by the tab's own `task resume --in-tab`, as the session starts
# (resume_exec).
#   resume_card <space> <card ID, in upper case> <the space's folder> <message>
resume_card() {
  local name=$1 card=$2 dir=$3 msg=$4 focus=$AGENT_FOCUS rc=0
  resume_profile "$name" "$card" || return 1
  AGENT_FOCUS=0
  resume_open "$name" "$card" "$dir" "$msg" || rc=$?
  AGENT_FOCUS=$focus
  return "$rc"
}

# Continue a card's session in this terminal, in place of this command: claude
# on the profile, model and effort of the session's kind, given $4, the flag
# that names the session, then the message, when there is one. A build agent
# is named its space and card, as `task build` names it, so that `ocnus tests
# run` records its test runs as the card's. Recording, when it is on, starts,
# and so does ocnus's watch on the merges, while a card waits on one, as when
# an agent starts. `task build --continue` and `task resume --in-tab` run it.
#   resume_exec <space> <card> <write-up|research|build> <the session's flag> [<message>]
resume_exec() {
  local name=$1 card=$2 kind=$3 flag=$4 msg=${5:-} profile=$CARD_PROFILE settings=$CARD_SETTINGS phase=write-up
  case $kind in
    build) profile=$BUILD_PROFILE settings=$BUILD_SETTINGS phase=build ;;
    research) profile=$RESEARCH_PROFILE settings=$RESEARCH_SETTINGS ;;
  esac
  command -v "$HARNESS" >/dev/null 2>&1 ||
    die "'$HARNESS' is not on your PATH, so there is no harness to continue the session in. Install it, or set OCNUS_HARNESS to the one you use."
  profile_args "$profile" "$settings" "$name" "$card" "$phase"
  host_wake
  merges_wake
  [ "$phase" != build ] || export OCNUS_SPACE=$name OCNUS_CARD=$card
  # The session continues on the profile as it is now, so its row is given
  # that profile's hash, and `task log` marks it out of date no more
  # (sessions.sh). Claude's own --continue names no session, so no row is.
  case $flag in
    --resume=*) session_profile_set "$name" "$card" "${flag#--resume=}" "$(profile_hash "$profile")" ;;
  esac
  # Through env's words, without the variables that would put claude on the
  # API (profile_args). The message goes after --, so that one that starts
  # with -, such as an answer written as a list, is not read as an option.
  local tail=()
  [ -z "$msg" ] || tail=(-- "$msg")
  exec ${AGENT_ENV[@]+"${AGENT_ENV[@]}"} "$HARNESS" ${PROFILE_ARGS[@]+"${PROFILE_ARGS[@]}"} "$flag" ${tail[@]+"${tail[@]}"}
}

# `task resume --in-tab`: what the card's tab runs. It makes the same checks
# as `task resume`, but for the agent in the tab, which is this, then moves to
# the folder the session was started in, where Claude Code finds it, and
# continues it there (resume_exec).
#   resume_in_tab <space> <card ID, in upper case> <the space's folder> [<message>]
resume_in_tab() {
  local name=$1 card=$2 dir=$3 msg=${4:-}
  resume_pick "$name" "$card" "$dir"
  cd "$RESUME_FOLDER" 2>/dev/null || die "could not go to $RESUME_FOLDER, where $card's $RESUME_KIND session runs. Nothing was changed."
  resume_exec "$name" "$card" "$RESUME_KIND" "--resume=$RESUME_SESSION" "$msg"
}

# Leave this command's own terminal, HC_TERMINAL_ID, out of the card's tabs
# among those agents_read read into AGENT_TABS, and the tab it was in out
# altogether when it held no other, so that card_seen never takes this
# command, in the foreground of its own terminal, for the card's agent.
# RESUME_HERE is the name of the card's tab it was in, or empty when it is
# in none of them. The card's tabs are the ones card_seen looks in: the tab
# named after the card, or, for a build session, each named after the task's
# folder. `task close` keeps to its own terminal the same way.
#   resume_leave_here <card> <the card in lower case> <write-up|research|build>
RESUME_HERE=''
resume_leave_here() {
  local card=$1 low=$2 kind=$3 sep=$'\x1f' name terms t kept found mine tabs=''
  RESUME_HERE=''
  [ -n "${HC_TERMINAL_ID:-}" ] || return 0
  while IFS=$sep read -r name terms; do
    [ -n "$name" ] || continue
    mine=0
    if [ "$kind" = build ]; then
      case $name in "$low" | "$low"-*) mine=1 ;; esac
    elif [ "$name" = "$card" ]; then
      mine=1
    fi
    if [ "$mine" = 1 ]; then
      kept='' found=0
      for t in $terms; do
        if [ "$t" = "$HC_TERMINAL_ID" ]; then found=1; continue; fi
        kept=${kept:+$kept }$t
      done
      if [ "$found" = 1 ]; then
        RESUME_HERE=$name
        [ -n "$kept" ] || continue
        terms=$kept
      fi
    fi
    tabs=${tabs:+$tabs$'\n'}$name$sep$terms
  done <<< "$AGENT_TABS"
  AGENT_TABS=$tabs
}

# What an agent card_seen found in a card's tab is doing, in a few words.
#   resume_doing <what card_seen saw>
resume_doing() {
  case $1 in
    working) printf 'is working' ;;
    idle | done) printf 'has ended its turn and waits there' ;;
    blocked) printf 'waits on a person there' ;;
    error) printf 'has hit an error there' ;;
    *) printf 'may still run there: a program that reports no status runs in it, or hc cannot answer for it' ;;
  esac
}

# Open a card's tab again, in the phase the card is in, and continue its
# session there, or with --in-tab, continue it in this terminal, as the tab
# does. With --no-focus, the tab opens without Herdr showing it, as `task
# new --no-focus` opens one (open_agent_tab). A message after the card goes
# to the agent as if typed in the tab. -- ends the options, so that a
# message after it that starts with - is the message.
task_resume() {
  local name=${1:-} card='' msg='' given=0 intab=0 opts=1 dir low step seen
  [ "$#" -eq 0 ] || shift
  while [ "$#" -gt 0 ]; do
    if [ "$opts" = 1 ]; then
      case $1 in
        --) opts=0 ;;
        --no-focus) AGENT_FOCUS=0 ;;
        --in-tab) intab=1 ;;
        -*) die "unknown option for task resume: $1. A message that starts with - goes after --. $RESUME_USAGE" ;;
      esac
      case $1 in -*) shift; continue ;; esac
    fi
    if [ -z "$card" ]; then card=$1
    elif [ "$given" = 0 ]; then msg=$1 given=1
    else die "task resume takes one message, in quotes. $RESUME_USAGE"
    fi
    shift
  done
  dir=$(space_dir "$name")
  [ -n "$card" ] ||
    die "which card? Usage: ocnus task resume $name <card>, like: ocnus task resume $name ABC-122"
  [[ $card =~ $CARD_RE ]] || die "'$card' is not a card ID like ABC-122."
  [ "$given" = 0 ] || [ -n "$msg" ] || die "the message is empty. $RESUME_USAGE"
  card=$(printf '%s' "$card" | tr '[:lower:]' '[:upper:]')
  low=$(printf '%s' "$card" | tr '[:upper:]' '[:lower:]')
  if [ "$intab" = 1 ]; then
    resume_in_tab "$name" "$card" "$dir" "$msg"
    return
  fi

  # A card another machine has taken since is that machine's now: it is
  # recorded as handed over here, and nothing is resumed (linear-holder.sh).
  holder_check "$name" "$card" || die "$HOLDER_WHY Nothing was resumed."
  # What needs no Herdr is checked before herdr-core is asked anything.
  resume_pick "$name" "$card" "$dir"
  command -v "$HARNESS" >/dev/null 2>&1 ||
    die "'$HARNESS' is not on your PATH, so there is no harness to continue the session in. Install it, or set OCNUS_HARNESS to the one you use."
  resume_profile "$name" "$card" || die "$RESUME_WHY"
  # The tab runs in a herdr-core terminal, with the Herdr app open or not.
  core_ready
  command -v jq >/dev/null 2>&1 ||
    die "jq is not installed, so whether $card's agent still runs in its tab could not be told. Nothing was changed."
  agents_read "$name" "$dir"
  [ "$AGENTS_ON" = 1 ] ||
    die "neither herdr-core nor the Herdr app could list the tabs of the space for '$name', so whether $card's agent still runs could not be told. Nothing was changed."
  # card_seen looks in the write-up phase's tab at new, and in the task's
  # at start, as close_kind picked the session.
  step=new
  [ "$RESUME_KIND" != build ] || step=start
  resume_leave_here "$card" "$low" "$RESUME_KIND"
  card_seen "$card" "$low" "$step"
  seen=$AGENT_SEEN
  # A close that still waits to put the session away would end what is
  # continued in its tab, here as anywhere.
  ! session_closing "$name" "$card" "$low" fresh || die "$(resume_closing_why "$card" "$RESUME_KIND") Nothing was changed."
  # Run in the card's own tab, as in its shell once its agent has exited,
  # with no agent in the tab's other terminals: the session is continued
  # here, in place of this command, as the tab's own command would.
  if [ -n "$RESUME_HERE" ]; then
    case $seen in
      closed | none)
        say "Resuming $card's $RESUME_KIND session here, in its tab $RESUME_HERE"
        resume_in_tab "$name" "$card" "$dir" "$msg"
        ;;
    esac
  fi
  # A tab that could not be opened says what was made by then, as
  # open_agent_tab says it; anything else stops before anything is done.
  resume_open "$name" "$card" "$dir" "$msg" || {
    [ "$seen" = closed ] || RESUME_WHY="$RESUME_WHY Nothing was changed."
    die "$RESUME_WHY"
  }
  host_wake
  merges_wake
  if [ "$seen" = none ] || [ "$AGENT_IN_APP" = 1 ]; then
    say "Resumed $card's $RESUME_KIND session $RESUME_HOW"
  else
    say "Resumed $card's $RESUME_KIND session $RESUME_HOW. Opening Herdr shows it as its tab $RESUME_TAB."
    [ -z "$AGENT_TERMINAL" ] || say "  attach    to see it here: hc attach $AGENT_TERMINAL"
  fi
}
