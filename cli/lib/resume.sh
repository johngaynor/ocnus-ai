# Resuming a card whose tab is closed: `task resume` opens the card's tab
# again and continues its recorded Claude Code session there, so that the
# human can answer it in their own words. Sourced by cli/ocnus.
#
# The session is the one of the phase the card is in, as its latest hand-off
# says (close_kind, in close.sh): its write-up session, or a research card's,
# until the work starts, then its build session. Of that phase's sessions,
# it is the newest `task new` or `task build` recorded (sessions.sh), which
# is continued by its ID with claude's --resume=<ID>, while Claude Code
# keeps its transcript. A research card's session is recorded as a write-up
# session, as `task new` starts it. The session comes back on its phase's
# profile, model and effort (profile_args, in task.sh), which a bare
# `claude --resume` would not give it.
#
# The tab is opened as the phase opened it first (open_agent_tab, in
# task.sh), with the Herdr app open or closed, under the same name and in the
# same folder:
#   write-up  the tab named after the card, in the space's folder, as `task
#             new` opens it
#   research  the tab named after the card, in the card's task, or in its
#             worktree when the task has one, as `task new` opens it for a
#             research card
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
# a phase with no session recorded, or whose session runs on another harness;
# a session whose transcript Claude Code no longer keeps; a harness here
# other than claude, since --resume is Claude Code's; and a research card or
# a build phase with no task to open the tab in.
#
# `task build --continue` continues a build session with the same code
# (resume_exec), from the task's tab.

RESUME_USAGE='usage: ocnus task resume <space> <card> [--no-focus] [<message>]'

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
# RESUME_* values, or stop, saying why, with nothing changed.
#   resume_pick <space> <card ID, in upper case> <the space's folder>
resume_pick() {
  local name=$1 card=$2 dir=$3 phase=write-up newest at kind harness session tdir
  RESUME_KIND='' RESUME_SESSION='' RESUME_FOLDER='' RESUME_TAB=''
  # done with merged next is where a card ends: it merged, or the human
  # closed it before it was built (handoff.sh).
  if have_sqlite && [ -f "$STORE" ] &&
    [ "$(store "$STORE" "select coalesce((select status = 'done' and next = 'merged'
      from handoffs where space = $(sql_str "$name") and card = $(sql_str "$card") order by id desc limit 1), 0);" 2>/dev/null)" = 1 ]; then
    die "$card has ended: its work has merged, or it was closed, so there is no session to continue (see: ocnus task log $name $card). Nothing was changed."
  fi
  [ "${HARNESS##*/}" = claude ] ||
    die "task resume continues a Claude Code session, with claude's --resume, and the harness here is '$HARNESS'. Nothing was changed."
  kind=$(close_kind "$name" "$card")
  [ "$kind" != build ] || phase=build
  newest=$(newest_session "$name" "$card" "$phase") ||
    die "could not read the sessions recorded in $STORE, so $card's session could not be found. Nothing was changed."
  [ -n "$newest" ] ||
    die "$card has no $kind session recorded, so there is no session to continue: ocnus records the session of each agent task new or task build starts. Nothing was changed."
  IFS=$SESSION_SEP read -r at phase harness session <<< "$newest"
  [ "${harness##*/}" = claude ] && [ -n "$session" ] ||
    die "$card's $kind session runs on '$harness', whose sessions ocnus cannot continue. Nothing was changed."
  session_transcript "$session" >/dev/null ||
    die "Claude Code no longer keeps the transcript of $card's $kind session, $session, so there is nothing to continue. Nothing was changed."
  RESUME_KIND=$kind RESUME_SESSION=$session RESUME_FOLDER=$dir RESUME_TAB=$card
  [ "$kind" != write-up ] || return 0
  # A research card's agent works in its task, and a build agent in the
  # task's; task_folder says why when there is none, or more than one.
  tdir=$(task_folder "$dir" "$card") || exit 1
  RESUME_FOLDER=$(resume_folder "$tdir")
  [ "$kind" != build ] || RESUME_TAB=${tdir##*/}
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
  # Through env's words, without the variables that would put claude on the
  # API (profile_args).
  exec ${AGENT_ENV[@]+"${AGENT_ENV[@]}"} "$HARNESS" ${PROFILE_ARGS[@]+"${PROFILE_ARGS[@]}"} "$flag" ${msg:+"$msg"}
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
# to the agent as if typed in the tab.
task_resume() {
  local name=${1:-} card='' msg='' given=0 intab=0 dir low step seen t text
  [ "$#" -eq 0 ] || shift
  while [ "$#" -gt 0 ]; do
    case $1 in
      --no-focus) AGENT_FOCUS=0 ;;
      --in-tab) intab=1 ;;
      -*) die "unknown option for task resume: $1. $RESUME_USAGE" ;;
      *)
        if [ -z "$card" ]; then card=$1
        elif [ "$given" = 0 ]; then msg=$1 given=1
        else die "task resume takes one message, in quotes. $RESUME_USAGE"
        fi
        ;;
    esac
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

  # What needs no Herdr is checked before herdr-core is asked anything.
  resume_pick "$name" "$card" "$dir"
  command -v "$HARNESS" >/dev/null 2>&1 ||
    die "'$HARNESS' is not on your PATH, so there is no harness to continue the session in. Install it, or set OCNUS_HARNESS to the one you use."
  # The profile is checked before any tab opens: one that is not linked, a
  # settings file that is not valid, or no key saved for the API, stops it
  # here rather than in the tab.
  case $RESUME_KIND in
    build) profile_args "$BUILD_PROFILE" "$BUILD_SETTINGS" "$name" "$card" build ;;
    research) profile_args "$RESEARCH_PROFILE" "$RESEARCH_SETTINGS" "$name" "$card" write-up ;;
    *) profile_args "$CARD_PROFILE" "$CARD_SETTINGS" "$name" "$card" write-up ;;
  esac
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
  seen=$AGENT_SEEN t=$AGENT_TERMINAL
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
  case $seen in
    closed) ;;
    none)
      # The tab holds only its shell: the command is typed into it.
      [ -n "$t" ] ||
        die "$card's tab $AGENT_TAB is open, but none of its terminals is live, so the session could not be continued there. Close the tab, then run this again. Nothing was changed."
      text="$(sh_quote "$REPO/cli/ocnus") task resume $(sh_quote "$name") $card --in-tab"
      [ -z "$msg" ] || text="$text $(sh_quote "$msg")"
      hc_cmd send "$t" "$text" >/dev/null 2>&1 ||
        die "could not type the command into $t, in $card's tab $AGENT_TAB. Nothing was changed."
      host_wake
      merges_wake
      say "Resumed $card's $RESUME_KIND session in its tab $AGENT_TAB, in $t, where only its shell was running"
      return 0
      ;;
    *)
      die "$card's agent is still in its tab $AGENT_TAB, and $(resume_doing "$seen"), so there is nothing to resume: go on in that tab. Nothing was changed."
      ;;
  esac

  open_agent_tab "$name" "$dir" "$RESUME_FOLDER" "$RESUME_TAB" "$card" "$msg" \
    "$REPO/cli/ocnus" task resume "$name" "$card" --in-tab ||
    die "$AGENT_ERROR"
  host_wake
  merges_wake
  if [ "$AGENT_IN_APP" = 1 ]; then
    say "Resumed $card's $RESUME_KIND session in its tab $RESUME_TAB, in the space for '$name'"
  else
    say "Resumed $card's $RESUME_KIND session in herdr-core${AGENT_TERMINAL:+, in terminal $AGENT_TERMINAL}, since the Herdr app is not open. Opening Herdr shows it as its tab $RESUME_TAB."
    [ -z "$AGENT_TERMINAL" ] || say "  attach    to see it here: hc attach $AGENT_TERMINAL"
  fi
}
