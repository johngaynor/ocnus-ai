# Restarting a card's session fresh: `task restart` ends the Claude Code
# session of the card's agent in its tab, once the agent's turn has ended,
# and starts a fresh session there, on the profile, model and effort the
# card's phase has now, whose first message carries the card on from its
# latest hand-off. Sourced by cli/ocnus.
#
# A session gets its tools from its phase profile as claude starts, and
# keeps them while that claude runs, while it reads each skill's text
# afresh every time. So once `ocnus update` installs skills that need a
# tool the old profile did not give, the session cannot do what they say
# until claude starts again. Continuing it, as `task resume` and `task
# build --continue` do once its agent has exited, starts claude on the
# profile as it is now, and so does a fresh session, which this starts in
# place of an agent still at work in the card's tab.
#
# The session is the one of the phase the card is in, as `task resume` finds
# it (resume_find, in resume.sh, with fresh): its write-up session, or a
# researched card's, until the work starts, then its build session. Its
# transcript is not needed, since nothing of it is continued, and is left as
# it is, so that the old session can still be opened with `claude --resume`.
#
# Its tab is the one card_seen finds for the card (agents.sh): the tab named
# after the card, or, in its build phase, the task's tab. By what it holds:
#   - an agent: end_agent (close.sh) waits while its turn goes on, or while
#     it waits on a person, then ends its session with /exit and waits for
#     the tab's own shell. The card is read again then, as it may have moved
#     on during the turn (restart_still). Then the shell is given `ocnus
#     task restart <space> <card> --in-tab=<the phase>` as a command
#     (hc_send_command, in common.sh), which starts the fresh session of
#     that phase there (restart_in_tab);
#   - only its shell, as once its agent has exited there: the shell is given
#     the same command, with nothing to end;
#   - a program that reports no status, or a terminal hc cannot answer for:
#     it is refused, since what runs there is not known, saying to end what
#     runs there and run it again. But the card's own
#     Claude Code that reports no status is an agent whose turn has ended
#     once its turn hooks say it is at rest, as card_seen and end_agent read
#     it (turn_rest, in turns.sh): its command line carries the card's turn
#     hooks for the phase, and its turn file says stop or start, written
#     from that terminal since the card's latest hand-off, whatever the
#     step (AGENT_REST_ANY_STEP).
# Run in the card's own tab, in its shell once its agent has exited there,
# it starts the fresh session in that terminal, in its own place, as `task
# resume` does (resume_leave_here). Run by the card's agent, in the agent's
# own terminal, it is refused, since it would wait on its own turn.
#
# It refuses, saying why and changing nothing: a card whose tab is closed,
# which `task resume` brings back; a card that has ended, merged or closed;
# a phase with no session recorded, or whose session runs on another
# harness; a harness here other than claude, since the fresh session is
# given its ID with claude's --session-id=; a build phase with no task; a
# session a `task close` still waits to put away, as the
# one that parks the card once its agent asks (session_closing, in
# agents.sh), since its tab may yet close with the fresh session in it; and
# a phase whose skills or first message are missing, or whose profile
# cannot be read, so that a session is never ended that could not be
# started again.
#
# The fresh session's first message is in two parts. First the phase's own,
# filled in for the card, as `task new` and `task build` start the phase
# with it: the build phase's, or the write-up phase's, which is the quick
# path's for a card whose latest new row names quick next, or the research
# step's for a researched card, whose latest new row names research next
# (restart_phase). Then the carry-on part, from task-restart.md,
# filled in from the card's latest hand-off (restart_carry_on). The fresh
# session is recorded as the card's newest of its phase (sessions.sh), so
# `task resume`, `task build --continue` and ocnus's watch continue it from
# then on.
#
# The tab `task pickup` opens for a card picked up from another machine
# runs `task restart --in-tab=write-up --picked-up=<that machine>`, or
# --in-tab=research for a researched card, both in the space's folder, or
# --in-tab=build for a card in its build phase, in the task the pickup made
# for it (handover.sh). Its fresh session is the card's first on this
# machine, so
# no session recorded here is asked for (resume_find, with picked-up), and
# its carry-on part opens with task-pickup.md, which names the machine the
# card came from, in place of task-restart.md's shared part.

RESTART_USAGE='usage: ocnus task restart <space> <card>'
# What the carry-on part opens with for a card picked up from another
# machine, in place of the shared part of RESTART_PROMPT.
PICKUP_PROMPT=$REPO/prompts/task-pickup.md
# The carry-on part of the fresh session's first message: what every status
# shares, then, under a heading `## <status>` for each, what to do after a
# hand-off of that status. The headings are not given to the agent.
RESTART_PROMPT=$REPO/prompts/task-restart.md

# What a card's fresh session starts with, by the kind of its session as
# resume_find left it in RESUME_KIND, as `task new` and `task build` pick
# it: the prompt its first message starts with, in RESTART_FIRST, its
# profile and the profile's name in the settings file, in RESTART_PROFILE
# and RESTART_SETTINGS, and the phase its session is recorded in, in
# RESTART_PHASE. A researched card's session is recorded as a write-up
# session on the write-up profile, as `task new` records it, with the
# research step's first message and skills, from research until its approval (close_kind, in close.sh). It fails, saying why in RESTART_WHY,
# when a skill the prompt names is not linked or a prompt is missing,
# task-pickup.md among them for a card picked up from the machine $3.
#   restart_phase <space> <card ID, in upper case> [<the machine it was picked up from>]
RESTART_FIRST='' RESTART_PROFILE='' RESTART_SETTINGS='' RESTART_PHASE='' RESTART_WHY=''
restart_phase() {
  local next='' skills=$CARD_SKILLS skill
  RESTART_FIRST=$CARD_PROMPT RESTART_PROFILE=$CARD_PROFILE RESTART_SETTINGS=$CARD_SETTINGS RESTART_PHASE=write-up
  RESTART_WHY=''
  case $RESUME_KIND in
    build)
      RESTART_FIRST=$BUILD_PROMPT RESTART_PROFILE=$BUILD_PROFILE RESTART_SETTINGS=$BUILD_SETTINGS RESTART_PHASE=build
      skills=$BUILD_SKILLS
      ;;
    research)
      RESTART_FIRST=$RESEARCH_PROMPT
      skills=$RESEARCH_SKILLS
      ;;
    *)
      # A card started on the quick path, as its latest new row says
      # (record_start, in handoff.sh).
      if have_sqlite && [ -f "$STORE" ]; then
        next=$(store "$STORE" "select next from handoffs where space = $(sql_str "$1") and card = $(sql_str "$2")
          and step = 'new' order by id desc limit 1;") || next=''
      fi
      if [ "$next" = quick ]; then RESTART_FIRST=$QUICK_PROMPT skills=$QUICK_SKILLS; fi
      ;;
  esac
  for skill in $skills; do
    [ -f "$SKILLS_HOME/$skill/SKILL.md" ] || {
      RESTART_WHY="the $skill skill is not in $SKILLS_HOME, so a fresh session could not use it. Run: ocnus update."
      return 1
    }
  done
  [ -f "$RESTART_FIRST" ] || { RESTART_WHY="the agent's first message is missing from $RESTART_FIRST."; return 1; }
  [ -f "$RESTART_PROMPT" ] || { RESTART_WHY="the fresh session's message is missing from $RESTART_PROMPT."; return 1; }
  [ -z "${3:-}" ] || [ -f "$PICKUP_PROMPT" ] ||
    { RESTART_WHY="the picked-up session's message is missing from $PICKUP_PROMPT."; return 1; }
}

# Whether `task restart` would start a card's session afresh, as far as the
# store, the space's folder and this machine can tell, without Herdr: the
# checks it makes on the card before it asks herdr-core anything
# (task_restart), so that `task log` never marks a card out of date with a
# command that would refuse it (agents_table, in agents.sh). It is false for
# a card that has ended, merged or closed, one with no session of its phase
# recorded, or one on another harness, a build phase with no task on this
# machine (resume_find, with fresh), with no harness on the
# PATH, with the phase's skills or first message missing (restart_phase),
# and while a `task close` waits to put its session away, as the card list's
# Close or the one that parks the card (session_closing, in agents.sh, read
# with the space's tabs). The profile is left to profile_hash, which hashes
# nothing when it is not there, and what profile_args reads beside it, the
# settings file and the API key, to the command, which says what to do.
#   restart_ready <space> <card ID, in upper case> <the space's folder>
restart_ready() {
  local low=''
  resume_find "$1" "$2" "$3" fresh || return 1
  command -v "$HARNESS" >/dev/null 2>&1 || return 1
  restart_phase "$1" "$2" || return 1
  low=$(printf '%s' "$2" | tr '[:upper:]' '[:lower:]')
  ! session_closing "$1" "$2" "$low"
}

# Print the text $1 with the value $3 in place of each {$2} in it. It goes
# by the text's parts, not by ${text//…}, so that the value goes in as it
# is: bash 5.2 reads a & in such a replacement as the text it replaces.
#   restart_fill <text> <name> <value>
restart_fill() {
  local text=$1 key="{$2}" out=''
  while [[ $text == *"$key"* ]]; do
    out=$out${text%%"$key"*}$3
    text=${text#*"$key"}
  done
  printf '%s' "$out$text"
}

# Make the carry-on part of a card's fresh first message, in RESTART_CARRY:
# task-restart.md's shared part and the part for the status of the card's
# latest hand-off, filled in from that hand-off: its step, its status and
# the step next, the skill of a step that has one, and its reason, question,
# options or answer, each on one line. For a card picked up from the machine
# $3, task-pickup.md takes the shared part's place, filled in the same way
# and with that machine. It is empty when the card has no hand-off, or the
# store cannot be read, so that the phase's own message starts the card
# from its first step.
#   restart_carry_on <space> <card ID, in upper case> [<the machine it was picked up from>]
RESTART_CARRY=''
restart_carry_on() {
  local name=$1 card=$2 from=${3:-} sep=$'\x1f' row='' step='' status='' next='' question='' options='' answer='' reason='' skill='' text=''
  RESTART_CARRY=''
  have_sqlite && [ -f "$STORE" ] || return 0
  row=$(store -separator "$sep" "$STORE" "select step, status, coalesce(next, ''),
      replace(coalesce(question, ''), char(10), ' '), replace(coalesce(options, ''), char(10), ' '),
      replace(coalesce(answer, ''), char(10), ' '), replace(coalesce(reason, ''), char(10), ' ')
    from handoffs where space = $(sql_str "$name") and card = $(sql_str "$card") order by id desc limit 1;") || row=''
  [ -n "$row" ] || return 0
  IFS=$sep read -r step status next question options answer reason <<< "$row"
  ! in_list "sdlc-$step" "$QUICK_SKILLS $BUILD_SKILLS $RESEARCH_SKILLS" || skill=" with the sdlc-$step skill"
  # The shared part, before the first heading, or task-pickup.md in its
  # place, then the status's part, without its heading, with the blank lines
  # around it made one.
  if [ -n "$from" ]; then
    text=$({ cat "$PICKUP_PROMPT"; printf '\n'
      LC_ALL=C awk -v s="$status" '/^## / { part = substr($0, 4); next } part == s' "$RESTART_PROMPT"; } | cat -s)
    text=$(restart_fill "$text" machine "$from")
  else
    text=$(LC_ALL=C awk -v s="$status" '/^## / { part = substr($0, 4); next } part == "" || part == s' "$RESTART_PROMPT" | cat -s)
  fi
  text=$(restart_fill "$text" card "$card")
  text=$(restart_fill "$text" space "$name")
  text=$(restart_fill "$text" step "$step")
  text=$(restart_fill "$text" status "$status")
  text=$(restart_fill "$text" next "$next")
  text=$(restart_fill "$text" skill "$skill")
  text=$(restart_fill "$text" reason "$reason")
  text=$(restart_fill "$text" question "$question")
  text=$(restart_fill "$text" options "$options")
  RESTART_CARRY=$(restart_fill "$text" answer "$answer")
}

# Whether the card can still be restarted as it was found to be, in
# RESUME_* as resume_find leaves them, and if not, why, in RESTART_WHY: the
# session of the phase it is in can be started afresh (resume_find), it is
# still the one of the phase $4, when given, and no `task close` waits to
# put it away (session_closing, in agents.sh). A restart waits as long as
# the agent's turn goes on, and the card may move on meanwhile: its agent
# may ask, which starts the close that parks the card, the card list's Close
# may be clicked, or its agent may start its task, which takes the card to
# its build session. So all of it is asked again once the turn has ended,
# before anything is typed into the tab, and again in the tab, before the
# fresh session starts. The closes are read afresh, after the space's tabs
# when they have not been read, since they are read only then. With
# picked-up as $5, as for a card `task pickup` brought from another
# machine, no session recorded here is asked for (resume_find).
#   restart_still <space> <card ID, in upper case> <the space's folder> [<write-up|research|build>] [picked-up]
RESTART_WHY=''
restart_still() {
  local name=$1 card=$2 dir=$3 kind=${4:-} picked=${5:-} low=''
  RESTART_WHY=''
  resume_find "$name" "$card" "$dir" fresh "$picked" || { RESTART_WHY=$RESUME_WHY; return 1; }
  [ -z "$kind" ] || [ "$RESUME_KIND" = "$kind" ] || {
    RESTART_WHY="$card's session to restart is its $RESUME_KIND session now, not its $kind session, as the card moved on while its agent's turn went on, so no fresh $kind session was started."
    return 1
  }
  [ "$AGENTS_ON" = 1 ] || agents_read "$name" "$dir"
  low=$(printf '%s' "$card" | tr '[:upper:]' '[:lower:]')
  ! session_closing "$name" "$card" "$low" fresh || {
    RESTART_WHY=$(resume_closing_why "$card" "$RESUME_KIND")
    return 1
  }
}

# `task restart --in-tab`: what the card's tab is given once its agent has
# exited, with the phase whose session was ended there, as
# --in-tab=<write-up|research|build>. It makes the same checks as `task
# restart`, but for the session it starts itself, and refuses a card whose
# session to restart is no longer of that phase (restart_still), then
# moves to the folder the phase's agent works in, and
# starts claude there, in place of this command, as `task new` and `task
# build` start it: on the phase's profile, model and effort as they are now,
# with a new session ID, recorded as the card's newest session of the phase
# with the hash of the profile it starts on, so that `task log` marks it out
# of date no more (sessions.sh), and the first message made from the phase's
# prompt and the card's latest hand-off. A build agent is named its space
# and card, as `task build` names it, so that `ocnus tests run` records its
# test runs as the card's.
# Recording, when it is on, starts, and so does ocnus's watch on the
# merges, while a card waits on one, as when an agent starts. With the
# machine a card was picked up from as $5, as the tab `task pickup` opens
# gives it (--picked-up=<machine>), no session recorded here is asked for,
# and the carry-on part opens with task-pickup.md (restart_carry_on).
#   restart_in_tab <space> <card ID, in upper case> <the space's folder> [<write-up|research|build>] [<the machine it was picked up from>]
restart_in_tab() {
  local name=$1 card=$2 dir=$3 kind=${4:-} from=${5:-} prompt
  restart_still "$name" "$card" "$dir" "$kind" ${from:+picked-up} || die "$RESTART_WHY Nothing was changed."
  command -v "$HARNESS" >/dev/null 2>&1 ||
    die "'$HARNESS' is not on your PATH, so there is no harness to start the agent in. Install it, or set OCNUS_HARNESS to the one you use. Nothing was changed."
  restart_phase "$name" "$card" "$from" || die "$RESTART_WHY Nothing was changed."
  cd "$RESUME_FOLDER" 2>/dev/null ||
    die "could not go to $RESUME_FOLDER, where $card's $RESUME_KIND session starts. Nothing was changed."
  profile_args "$RESTART_PROFILE" "$RESTART_SETTINGS" "$name" "$card" "$RESTART_PHASE"
  prompt=$(sed -e "s/{card}/$card/g" -e "s/{space}/$name/g" "$RESTART_FIRST")
  restart_carry_on "$name" "$card" "$from"
  [ -z "$RESTART_CARRY" ] || prompt=$prompt$'\n\n'$RESTART_CARRY
  # claude is told the ID of its session, so that ocnus knows the fresh
  # session is the card's (sessions.sh).
  session_new
  host_wake
  merges_wake
  [ "$RESTART_PHASE" != build ] || export OCNUS_SPACE=$name OCNUS_CARD=$card
  # Recorded before the agent takes this command's place, since nothing runs
  # after it. The first message goes last, after the profile's flags and the
  # session's, and claude starts through env's words, without the variables
  # that would put it on the API (profile_args).
  session_record "$name" "$card" "$RESTART_PHASE" "$HARNESS" "$SESSION" "$(profile_hash "$RESTART_PROFILE")"
  exec ${AGENT_ENV[@]+"${AGENT_ENV[@]}"} "$HARNESS" ${PROFILE_ARGS[@]+"${PROFILE_ARGS[@]}"} \
    ${SESSION_ARGS[@]+"${SESSION_ARGS[@]}"} "$prompt"
}

# End a card's session in its tab once its agent's turn has ended, and start
# a fresh one there, or with --in-tab, start the fresh one in this terminal,
# as the tab does (restart_in_tab): of the phase it names, as
# --in-tab=<write-up|research|build>, or of the phase the card is in. With
# --picked-up=<machine> too, as the tab `task pickup` opens runs it, the card
# came from that machine (handover.sh).
task_restart() {
  local name=${1:-} card='' intab=0 kind='' from='' dir low step seen t rc text why=''
  [ "$#" -eq 0 ] || shift
  while [ "$#" -gt 0 ]; do
    case $1 in
      --in-tab) intab=1 ;;
      --in-tab=*)
        intab=1 kind=${1#--in-tab=}
        case $kind in
          write-up | research | build) ;;
          *) die "unknown phase for task restart --in-tab: '$kind'. $RESTART_USAGE" ;;
        esac
        ;;
      --picked-up=*)
        from=${1#--picked-up=}
        machine_valid "$from" || die "'$from' is not the name of a machine, for task restart --picked-up. $RESTART_USAGE"
        ;;
      -*) die "unknown option for task restart: $1. $RESTART_USAGE" ;;
      *) [ -z "$card" ] || die "task restart takes one card. $RESTART_USAGE"
         card=$1 ;;
    esac
    shift
  done
  dir=$(space_dir "$name")
  [ -n "$card" ] ||
    die "which card? Usage: ocnus task restart $name <card>, like: ocnus task restart $name ABC-122"
  [[ $card =~ $CARD_RE ]] || die "'$card' is not a card ID like ABC-122."
  card=$(printf '%s' "$card" | tr '[:lower:]' '[:upper:]')
  low=$(printf '%s' "$card" | tr '[:upper:]' '[:lower:]')
  if [ "$intab" = 1 ]; then
    [ -z "$from" ] || [ -n "$kind" ] ||
      die "task restart --picked-up starts the session of the phase the pickup found the card in, so it goes with --in-tab=write-up, --in-tab=research or --in-tab=build. $RESTART_USAGE"
    restart_in_tab "$name" "$card" "$dir" "$kind" "$from"
    return
  fi
  [ -z "$from" ] || die "task restart --picked-up is for the tab task pickup opens, so it goes with --in-tab=write-up, --in-tab=research or --in-tab=build. $RESTART_USAGE"
  # A card another machine has taken since is that machine's now: it is
  # recorded as handed over here, and no session is ended or started
  # (linear-holder.sh).
  holder_check "$name" "$card" || die "$HOLDER_WHY Nothing was restarted."

  # What needs no Herdr is checked before herdr-core is asked anything, and
  # all of it before a session is ended.
  resume_find "$name" "$card" "$dir" fresh || die "$RESUME_WHY Nothing was changed."
  command -v "$HARNESS" >/dev/null 2>&1 ||
    die "'$HARNESS' is not on your PATH, so there is no harness to start the agent in. Install it, or set OCNUS_HARNESS to the one you use. Nothing was changed."
  restart_phase "$name" "$card" || die "$RESTART_WHY Nothing was changed."
  resume_profile "$name" "$card" || die "$RESUME_WHY Nothing was changed."
  # The tab is a herdr-core terminal, with the Herdr app open or not.
  core_ready
  command -v jq >/dev/null 2>&1 ||
    die "jq is not installed, so whether $card's agent is in its tab could not be told. Nothing was changed."
  agents_read "$name" "$dir"
  [ "$AGENTS_ON" = 1 ] ||
    die "neither herdr-core nor the Herdr app could list the tabs of the space for '$name', so $card's tab could not be found. Nothing was changed."
  # card_seen looks in the write-up phase's tab at new, and in the task's
  # at start, as close_kind picked the session.
  step=new
  [ "$RESUME_KIND" != build ] || step=start
  resume_leave_here "$card" "$low" "$RESUME_KIND"
  # Run by the card's agent, in its own terminal, which hc says it is in.
  if [ -n "$RESUME_HERE" ]; then
    case $(terminal_doing "$HC_TERMINAL_ID") in
      working | blocked | error | idle | done)
        die "this runs in $card's tab $RESUME_HERE, in $HC_TERMINAL_ID, where its agent runs, so it would wait on its own turn. Run it in another terminal. Nothing was changed."
        ;;
    esac
  fi
  # The card's own agent at rest though it reports no status counts as one
  # whose turn has ended whatever the step, as `task close` reads it
  # (close_doing), since a restart ends its session anyway (card_seen).
  AGENT_REST_ANY_STEP=1
  card_seen "$card" "$low" "$step"
  seen=$AGENT_SEEN
  # A close that still waits to put the session away, as the one that parks
  # the card once its agent asks, would end the fresh session with its tab,
  # here as anywhere.
  ! session_closing "$name" "$card" "$low" fresh ||
    die "$(resume_closing_why "$card" "$RESUME_KIND") Nothing was changed."
  # Run in the card's own tab, in its shell once its agent has exited, with
  # no agent in the tab's other terminals: the fresh session starts here, in
  # place of this command, as the command typed into the tab would start it.
  if [ -n "$RESUME_HERE" ]; then
    case $seen in
      closed | none)
        say "Restarting $card's $RESUME_KIND session here, in its tab $RESUME_HERE: a fresh session, on the $RESUME_KIND profile as it is now"
        restart_in_tab "$name" "$card" "$dir" "$RESUME_KIND"
        ;;
    esac
  fi
  case $seen in
    closed)
      die "$card's tab is closed, so there is no session in it to restart. To open it again and continue its session, run: ocnus task resume $name $card. Nothing was changed."
      ;;
    unknown)
      die "$card's tab $AGENT_TAB runs a program that reports no status, or hc cannot answer for it, so its session was not restarted. End what runs there, so that the tab holds its own shell, then run this again. Nothing was changed."
      ;;
  esac
  t=$AGENT_TERMINAL
  [ -n "$t" ] ||
    die "$card's tab $AGENT_TAB is open, but none of its terminals is live, so its session could not be restarted there. Close the tab, then run: ocnus task resume $name $card. Nothing was changed."

  kind=$RESUME_KIND
  say "Restarting $card's $kind session in its tab $AGENT_TAB, in $t"
  if [ "$seen" != none ]; then
    rc=0
    # Its turn has ended once hc says so, or once the turn hooks do, as for
    # `task close` (end_agent, in close.sh).
    end_agent "$t" '' "$name" "$card" "$(close_phase "$kind")" || rc=$?
    [ "$rc" = 0 ] ||
      die "left $card's $kind session running in $t, as said above, so no fresh session was started. Once its agent has exited, run this again."
    # The card may have moved on while the turn went on, as by a close that
    # started to put its session away: it is asked again before anything is
    # typed into the tab.
    restart_still "$name" "$card" "$dir" "$kind" ||
      die "$RESTART_WHY Its old $kind session in $t has ended, as said above, and nothing was typed there."
  fi
  # As a command, so that the shell gets it as typed whatever terminal this
  # runs in (hc_send_command). It names the phase whose session it starts,
  # since the card may yet move on before the tab runs it.
  text="$(sh_quote "$REPO/cli/ocnus") task restart $(sh_quote "$name") $card --in-tab=$kind"
  why=$(hc_send_command "$t" "$text" 2>&1 >/dev/null) || {
    why=$(hc_reason "$why")
    [ "$seen" != none ] ||
      die "could not type the command into $t, in $card's tab $AGENT_TAB${why:+: $why}. Nothing was changed."
    die "could not type the command into $t, in $card's tab $AGENT_TAB${why:+: $why}. Its old session has ended, and the tab holds only its shell: run this again to start the fresh session there."
  }
  say "Restarted $card's $RESUME_KIND session in its tab $AGENT_TAB, in $t: a fresh session on the $RESUME_KIND profile as it is now, which carries on from the card's latest hand-off. The old session's transcript is kept."
}
