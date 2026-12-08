# Handing a card over from one machine to another: `task handover` releases
# a card on this machine, and `task pickup` takes it on another. Sourced by
# cli/ocnus.
#
# A card's state lives on the machine it was started on: its hand-off log is
# in that machine's store, and its agent runs in a tab there. A handover
# carries the log to Linear, in the ocnus attachment on the card
# (linear-holder.sh), which says which machine holds the card or released
# it, and a pickup brings it into the other machine's store and starts a new
# agent there, which carries on from the card's newest hand-off. Each
# machine has a name for this (machine.sh), which `ocnus install` sets.
#
# For now only a write-up card is handed over: a card in its write-up phase,
# which has no branch and no task. A research card, which has a task, and a
# card in its build phase, whose work is in its worktrees, are refused, as
# are a card that has ended and one approved but not started yet.
#
# `task handover <space> <card>` checks everything before it changes
# anything: this machine's name, the Linear key, and the card's latest
# hand-off here, which says the card's phase (close_kind, in close.sh). Then
# it puts the card's write-up session away in the foreground, as `task
# close` does: it waits for the agent's turn to end, ends its Claude Code
# session with /exit, and closes its tab. It never kills an agent: one that
# does not exit is left in its tab, and the card is not handed over. A card
# that is parked, or whose tab is closed, has nothing to put away. The turn
# it waited on may have moved the card on, so it reads the card's latest
# hand-off again (handover_state), and hands the card over as it is now, or
# refuses it as it would have before. Then it writes the attachment as
# released by this machine, with the card's whole log, reads it back, and records a row of the card's own here, its step
# handover, done with no next, which says where the card went. As the card's
# latest row, it takes the card out of everything here that goes by the
# latest row: ocnus's watch, `task asks` and `task answer`, parking, `task
# resume` and `task restart`, and the chain all leave the card alone, and
# `task log` shows it handed over.
#
# `task pickup <space> <card>` reads the attachment, and refuses a card that
# has none, which was never handed over, and one another machine holds and
# has not released, naming that machine and when it took the card. A card
# the attachment says this machine holds already is picked up again only
# when this machine's log of it lacks rows the attachment has, or still ends
# with its own handover: a pickup that stopped part way. Then it writes the
# attachment as held by this machine, and reads it back: when the card reads
# back as held by another machine, which picked it up at the same time, it
# stops, with nothing recorded and no tab opened. Then it adds to the store
# each row of the log that the store does not have yet (log_import), and
# opens the card's tab, named after the card, in the space's folder, as
# `task new` opens it. The tab runs `ocnus task restart <space> <card>
# --in-tab=write-up --picked-up=<the machine it came from>`, which starts a
# fresh Claude Code session there, on the write-up profile, recorded as the
# card's newest write-up session, whose first message carries the card on
# from its newest hand-off (restart.sh).
#
# The agent's conversation does not travel: the new machine starts a new
# Claude Code session, which reads the card and its hand-offs.

HANDOVER_USAGE='usage: ocnus task handover <space> <card>'
PICKUP_USAGE='usage: ocnus task pickup <space> <card>'

# Whether the card's latest row here is the one a handover recorded: the
# card was handed over, and this machine leaves it alone until it is picked
# up here again. Without the store, it was not.
#   handed_over <space> <card ID, in upper case>
handed_over() {
  have_sqlite && [ -f "$STORE" ] || return 1
  [ "$(store "$STORE" "select coalesce((select step = 'handover' from handoffs
    where space = $(sql_str "$1") and card = $(sql_str "$2") order by id desc limit 1), 0);" 2>/dev/null)" = 1 ]
}

# What a command that leaves a card handed over alone says of it.
#   handed_over_why <space> <card ID, in upper case>
handed_over_why() {
  printf '%s was handed over to another machine, so this machine leaves it alone until it is picked up here again with task pickup (see: ocnus task log %s %s).' \
    "$2" "$1" "$2"
}

# Print this machine's name, or stop, saying how to give it one.
handover_machine() {
  machine_name ||
    die "this machine has no name yet, and a card handed over names the machine it goes from and the one it goes to. Run ocnus install in a terminal to give it one, then run this again. Nothing was changed."
}

# Read the card's latest hand-off here, and say whether the card can be
# handed over as it stands: it has hand-offs on this machine, was not handed
# over already, has not ended, is not approved and waiting for its build
# phase, and is in its write-up phase, not a research card or one in its
# build phase (close_kind, in close.sh). Its step, status and next are left
# in HANDOVER_STEP, HANDOVER_STATUS and HANDOVER_NEXT, and its phase in
# HANDOVER_KIND; when it cannot be, it fails, saying why in HANDOVER_WHY.
# task_handover asks it before it puts the agent away, and again after, as
# the turn it waited on may have moved the card on.
#   handover_state <space> <card ID, in upper case>
HANDOVER_STEP='' HANDOVER_STATUS='' HANDOVER_NEXT='' HANDOVER_KIND='' HANDOVER_WHY=''
handover_state() {
  local name=$1 card=$2 sep=$'\x1f' row=''
  HANDOVER_STEP='' HANDOVER_STATUS='' HANDOVER_NEXT='' HANDOVER_KIND='' HANDOVER_WHY=''
  if [ -f "$STORE" ]; then
    if ! row=$(store -separator "$sep" "$STORE" "select step, status, coalesce(next, '') from handoffs
        where space = $(sql_str "$name") and card = $(sql_str "$card") order by id desc limit 1;"); then
      HANDOVER_WHY="could not read the hand-offs in $STORE. It may not be ocnus's store."
      return 1
    fi
  fi
  if [ -z "$row" ]; then
    HANDOVER_WHY="$card has no hand-offs recorded in '$name' on this machine, so there is nothing to hand over."
    return 1
  fi
  IFS=$sep read -r HANDOVER_STEP HANDOVER_STATUS HANDOVER_NEXT <<< "$row"
  if [ "$HANDOVER_STEP" = handover ]; then
    HANDOVER_WHY="$card was handed over already (see: ocnus task log $name $card). To hand it over again, pick it up here first, with: ocnus task pickup $name $card."
    return 1
  fi
  if [ "$HANDOVER_STATUS $HANDOVER_NEXT" = 'done merged' ]; then
    HANDOVER_WHY="$card has ended: its work has merged, or it was closed, so there is nothing to hand over (see: ocnus task log $name $card)."
    return 1
  fi
  case "$HANDOVER_STEP $HANDOVER_STATUS $HANDOVER_NEXT" in
    'breakdown done start' | 'quick done start' | 'start needs-human '* | 'start answered '*)
      HANDOVER_WHY="$card is approved and its build phase has not started, so it is not handed over: task handover hands over a card in its write-up phase alone, for now. Hand it over once its build phase can be, or start it here with: ocnus task start $name $card."
      return 1
      ;;
  esac
  HANDOVER_KIND=$(close_kind "$name" "$card")
  case $HANDOVER_KIND in
    research)
      HANDOVER_WHY="$card is a research card, whose agent works in a task of its own, and task handover hands over a card in its write-up phase alone, for now."
      return 1
      ;;
    build)
      HANDOVER_WHY="$card is in its build phase, with its work in its task's worktrees, and task handover hands over a card in its write-up phase alone, for now."
      return 1
      ;;
  esac
}

# Hand a write-up card over to another machine: check it, put its write-up
# session away, write the attachment as released by this machine, read it
# back, and record the card's handover row.
task_handover() {
  local name=${1:-} card=${2:-} dir me low step='' status='' next='' kind='' at log meta back
  [ "$#" -le 2 ] || die "$HANDOVER_USAGE"
  dir=$(space_dir "$name")
  card=$(handoff_card "$name" "$card" handover) || exit 1
  low=$(printf '%s' "$card" | tr '[:upper:]' '[:lower:]')
  me=$(handover_machine) || exit 1
  linear_tools
  linear_saved_key >/dev/null || exit 1
  have_sqlite || die "$SQLITE is not installed, so $card has no hand-offs on this machine to hand over. Nothing was changed."
  handover_state "$name" "$card" || die "$HANDOVER_WHY Nothing was changed."
  kind=$HANDOVER_KIND
  # The log the attachment carries is read from columns a store made before
  # handovers has only once store_ready has added them.
  store_ready ||
    die "could not open the hand-off store, $STORE, to read $card's hand-offs. Nothing was changed."
  # A close that still waits to put the session away would send /exit too.
  if command -v jq >/dev/null 2>&1 && have_hc; then
    agents_read "$name" "$dir"
    [ "$AGENTS_ON" != 1 ] || ! session_closing "$name" "$card" "$low" fresh ||
      die "$(resume_closing_why "$card" "$kind") Nothing was changed."
  fi

  say "Handing $card over from $me"
  # The write-up session goes as task close puts it away, in the foreground:
  # it waits for the agent's turn to end and never kills an agent. In a
  # subshell, since task close stops with die when it leaves the tab open.
  ( task_close "$name" "$card" --write-up ) ||
    die "$card was not handed over, since its write-up session was not put away, as said above. Nothing was written in Linear, and $card stays on this machine. Once its agent has exited, run this again."
  # The turn waited on may have moved the card on: its agent may have
  # recorded a hand-off, started its task, or ended it. So the card is read
  # again, now that no agent can move it, and handed over as it is now, or
  # not at all.
  handover_state "$name" "$card" ||
    die "$HANDOVER_WHY It changed while its agent's turn ended: its write-up session was put away, as said above, but nothing was written in Linear, and $card stays on this machine."
  step=$HANDOVER_STEP status=$HANDOVER_STATUS next=$HANDOVER_NEXT

  at=$(date -u +%Y-%m-%dT%H:%M:%SZ)
  log=$(log_export "$name" "$card" "$me") && [ -n "$log" ] ||
    die "could not read $card's hand-offs in $STORE, so $card was not handed over. Its write-up session was put away, as said above, and nothing was written in Linear: run this again."
  meta=$(jq -cn --arg machine "$me" --arg at "$at" --arg step "$step" --arg status "$status" --arg next "$next" \
    --arg log "$log" '{machine: $machine, released: true, at: $at, step: $step, status: $status,
      next: (if $next == "" then null else $next end), repos: [], log: $log}') ||
    die "could not put $card's attachment together, so $card was not handed over. Its write-up session was put away, as said above: run this again."
  holder_write "$card" "$meta"
  back=$(holder_read "$card")
  [ "$(printf '%s' "$back" | jq -r --arg m "$me" --arg at "$at" --arg log "$log" \
      '.machine == $m and .released == true and .at == $at and .log == $log' 2>/dev/null)" = true ] ||
    die "$card's attachment in Linear does not read back as released by $me with its whole log, so $card was not handed over. Look at $card in Linear, then run this again."
  { store_ready && store_handoff "$name" "$card" handover done '' \
      "Handed over by $me at $at: released in Linear, for another machine to pick up with task pickup." \
      '' '' '' '' '' '' '' '' '' >/dev/null; } ||
    die "$card is released in Linear, but its handover could not be recorded in $STORE, so this machine still has it as its own. Don't go on with it here: pick it up on the other machine, or here, with: ocnus task pickup $name $card"
  say "Handed over $card: Linear has it released by $me, with its $(printf '%s' "$log" | jq length 2>/dev/null || echo '') hand-offs, at $step $status${next:+, then $next}"
  say "Pick it up on the other machine with: ocnus task pickup <space> $card"
}

# Pick a card up from the machine that handed it over: read the attachment,
# write it as held by this machine and read it back, add the rows of the log
# this machine does not have, and open the card's tab with a fresh agent.
task_pickup() {
  local name=${1:-} card=${2:-} dir me meta from released took at log back n=0 held
  [ "$#" -le 2 ] || die "$PICKUP_USAGE"
  dir=$(space_dir "$name")
  card=$(handoff_card "$name" "$card" pickup) || exit 1
  me=$(handover_machine) || exit 1
  linear_tools
  linear_saved_key >/dev/null || exit 1
  have_sqlite || die "$SQLITE is not installed, so $card's hand-offs could not be recorded here. Nothing was changed."
  # A machine that has recorded no hand-off yet has no store to add them to.
  store_ready || die "could not open the hand-off store, $STORE, so $card's hand-offs could not be recorded here. Nothing was changed."
  [ "${HARNESS##*/}" = claude ] ||
    die "the agent a pickup starts is a fresh Claude Code session, with claude's --session-id=, and the harness here is '$HARNESS'. Nothing was changed."
  command -v "$HARNESS" >/dev/null 2>&1 ||
    die "'$HARNESS' is not on your PATH, so there is no harness to start the agent in. Install it, or set OCNUS_HARNESS to the one you use. Nothing was changed."
  # The tab is a herdr-core terminal, with the Herdr app open or not, so
  # herdr-core has to run before anything is written.
  core_ready

  meta=$(holder_read "$card")
  [ -n "$meta" ] ||
    die "$card was never handed over: it has no ocnus attachment in Linear, so there is nothing to pick up. Hand it over first, on the machine that has it, with: ocnus task handover <space> $card. Nothing was changed."
  from=$(printf '%s' "$meta" | jq -r '.machine')
  released=$(printf '%s' "$meta" | jq -r '.released')
  took=$(printf '%s' "$meta" | jq -r '.at')
  log=$(printf '%s' "$meta" | jq -r '.log')
  machine_valid "$from" ||
    die "$card's attachment in Linear names no machine ocnus can read. Look at $card in Linear. Nothing was changed."
  [ "$(printf '%s' "$log" | jq -r 'type == "array"' 2>/dev/null)" = true ] ||
    die "$card's attachment in Linear holds no log ocnus can read. Look at $card in Linear. Nothing was changed."
  if [ "$released" != true ]; then
    [ "$from" = "$me" ] ||
      die "$card is held by $from, which took it at $took and has not released it. Hand it over there first, with: ocnus task handover <space> $card. Nothing was changed."
    # This machine holds it: a pickup here stopped part way, or it is done.
    n=$(log_missing "$name" "$card" "$log" "$me") ||
      die "could not read the hand-offs in $STORE. It may not be ocnus's store. Nothing was changed."
    [ "$n" != 0 ] || handed_over "$name" "$card" ||
      die "this machine holds $card already, and its log here has every hand-off its attachment has, so there is nothing to pick up. Go on with it here (see: ocnus task log $name $card). Nothing was changed."
    # The machine it came from, as the pickup that stopped wrote it.
    from=$(printf '%s' "$meta" | jq -r '.from // .machine')
    machine_valid "$from" || from=$me
  fi

  # Linear first, so that two machines picking the card up at once cannot
  # both go on: the one whose write reads back keeps it.
  at=$(date -u +%Y-%m-%dT%H:%M:%SZ)
  meta=$(printf '%s' "$meta" | jq -c --arg m "$me" --arg at "$at" --arg from "$from" \
    '.machine = $m | .released = false | .at = $at | .from = $from') ||
    die "could not put $card's attachment together. Nothing was changed."
  holder_write "$card" "$meta"
  back=$(holder_read "$card")
  held=$(printf '%s' "$back" | jq -r 'if .released == false then .machine else "" end' 2>/dev/null) || held=''
  if [ "$held" != "$me" ]; then
    if [ -n "$held" ]; then held="held by $held"; else held="not held by $me"; fi
    die "$card reads back from Linear as $held, so it was not picked up here: nothing was recorded and no tab was opened. See who has it in Linear."
  fi

  log_import "$name" "$card" "$log" "$me" >/dev/null ||
    die "$card is held by $me in Linear now, but its hand-offs could not be added to $STORE, and no tab was opened. Run this again."
  say "Picked up $card from $from: its hand-offs are in task log $name $card"

  # The tab, as task new opens it, in the space's folder, with a fresh agent
  # that carries the card on from its newest hand-off.
  sync_links "$dir"
  trust_space "$name"
  open_agent_tab "$name" "$dir" "$dir" "$card" "$card" '' \
    "$REPO/cli/ocnus" task restart "$name" "$card" --in-tab=write-up "--picked-up=$from" ||
    die "$AGENT_ERROR $card is held by $me now, with its hand-offs here. To start its agent in a terminal of your own, run there: ocnus task restart $name $card --in-tab=write-up --picked-up=$from"
  host_wake
  merges_wake
  if [ "$AGENT_IN_APP" = 1 ]; then
    say "Opened $card's tab in the space for '$name', where a fresh agent carries it on from its newest hand-off"
  else
    say "Opened $card's tab in herdr-core${AGENT_TERMINAL:+, in terminal $AGENT_TERMINAL}, since the Herdr app is not open, where a fresh agent carries it on from its newest hand-off. Opening Herdr shows it as a tab."
    [ -z "$AGENT_TERMINAL" ] || say "  attach    to see it here: hc attach $AGENT_TERMINAL"
  fi
}
