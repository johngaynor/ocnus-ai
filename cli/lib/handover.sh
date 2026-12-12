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
# A card is handed over in its write-up phase or in its build phase, until
# it ends, while its pull requests wait on their merge too, and between the
# two, approved and not started yet, with its open sub-issues. A write-up card
# has no branch and no task. A researched card's research task, until the
# card is approved, is a worktree of each repo on no branch, which its
# research step runs code in, so that nothing in it has to travel. A card in its
# build phase has its work in its task's worktrees, on its branch, and the
# commits origin lacks go to origin under refs/ocnus/wip/<branch>, never
# under the branch's own name: the pr step, `task_bases`, `discard_task`,
# the build step's restack and the stack pass all read a branch GitHub has
# as one the pr step pushed, and a ref outside refs/heads/ is none of
# theirs. Once the pr step has pushed the branch, as once the card waits on
# its merge, origin has its commits there, and the wip ref holds only those
# made since. Each push and delete of a wip ref skips the repo's pre-push
# hook (wip_push, wip_drop): the ref is ocnus's own, and a hook that fails,
# as one that runs the tests of a build that is part-done, would keep the
# commits from origin. No wip ref outlives its task: a handover with nothing
# to push deletes one an earlier hand-off left, a pickup deletes each, and
# task finish and task close --task delete it once they remove the task
# (wip_clear). A card that has ended is refused. A card in a stack of
# slices goes with every slice of the stack that has not ended
# (stack_group, in stack.sh), all or none, and is picked up with them, as
# below.
#
# `task handover <space> <card>` checks everything before it changes
# anything: this machine's name, the Linear key, and the card's latest
# hand-off here, which says the card's phase (close_kind, in close.sh), and
# for a card in its build phase, its task (handover_build_check): each
# worktree clean and on the task's branch, at, behind or ahead of origin's
# branch where origin has it, and no rebase that task restack began and has
# not pushed but one that is settled, with origin's branch where it was when
# the rebase began, which it pushes once the card's session is put away.
# Then it puts the card's session away in the foreground, as
# `task close` does: it waits for the agent's turn to end, ends its Claude
# Code session with /exit, and closes its tab, the one named after the card
# for a write-up or research session, or the task's for a build session. It
# never kills an agent: one that does not exit is left in its tab, and the
# card is not handed over. A card that is parked, or whose tab is closed,
# has nothing to put away. The turn it waited on may have moved the card on,
# so it reads the card's latest hand-off again (handover_state), and hands
# the card over as it is now, or refuses it as it would have before, or when
# the card is in another phase than the session it put away. A build card's
# task is checked again too, as the agent may have left a change in it. Then
# it pushes each settled rebase to its branch, with lease
# (stack_push_settled, in stack.sh), checks the task again, and pushes each
# worktree's commits that origin lacks, in its default
# branch or in the card's branch where origin has it, to
# refs/ocnus/wip/<branch> on origin, or deletes the wip ref an earlier
# hand-off left for a worktree with none, writes the attachment as released
# by this machine, with each repo of the task and the card's whole log, reads
# it back, and records a row of the card's own here, its step handover, done
# with no next, which says where the card went. As the card's latest row, it
# takes the card out of everything here that goes by the latest row: ocnus's
# watch, which wakes no agent for the card's pull requests and records no
# merge of them, `task asks` and `task answer`, parking, `task resume` and `task
# restart`, and the chain all leave the card alone, and `task log` shows it
# handed over. Last, it throws the card's task away. A researched card's
# research task goes as `task close` throws it away once such a card is
# closed (throw_task_away, in finish.sh): what the agent's runs left there
# is not kept. A build
# card's goes once origin has its work (handover_throw, in finish.sh): its
# worktrees, its branch in each repo and its folder. A task it cannot throw
# away, such as one with a worktree put on another branch, is left as it is,
# and the card is handed over all the same, with a note naming what was
# left.
#
# A card approved whose build phase has not started (approved_unstarted) has
# no task and no agent at work on it, so its handover puts nothing away
# first, and checks Linear once, before it writes. It releases each open
# sub-issue of the card first, as the approval held it, with the card's ID
# in parent (holder_release, in linear-holder.sh), or stops, writing
# nothing, when one has started here or another machine has it. Then it
# releases the card, with its whole log, reads it back and records its
# handover row, as for any card, and takes the Machine label off the card
# and each sub-issue. Last, it puts the write-up session away once its
# agent's turn ends, detached, as task start does once it holds a card
# (start_close, in close.sh). This machine then leaves the card alone, by
# its handover row, and each sub-issue, by its attachment (holder_check),
# until the card is picked up here again; the pickup on any machine holds
# the card and each sub-issue released with it there (holder_hold_released),
# opens no write-up tab, and starts its build phase there (pickup_start).
#
# `task handover <space> <card> --check [--json]` says whether the card can
# be handed over now, and why not, and changes nothing (handover_check): it
# runs the checks a handover runs before it puts the agent away, but for the
# one that asks Linear, and reads what the card's agent is doing, so that an
# Orchestrate chat can tell the human before it runs the handover itself.
# Given no card, `task handover <space> --check [--json]` says the same of
# each card of the space with hand-offs here that has neither ended nor
# been handed over (handover_check_space), and `task handover --all --check
# [--json]` of each card of every space (handover_check_all), so that the
# chat can say what else the other machine could take. Without --check, a
# handover takes the one card it is given, and no form hands over more.
#
# `task handover <space> <card> --tell-agent` tells the card's agent first,
# for a card whose agent is mid-turn or whose task has changes not committed,
# which --check calls agent (handover_tell): it sends the agent the fixed
# message of prompts/task-handover.md, which says the card is moving to
# another machine, that this is no step's hand-off, so that it records
# none, and to stop its test runs, commit a build card's changes and end its
# turn. A build card's changes not committed, when they are all that is
# wrong with its task, no longer stop it then. The run goes on as without
# it: it waits for that turn to end, puts the session away, and checks the
# card and its task again, so that an agent that did not commit leaves the
# card on this machine. It refuses, having sent nothing, a card with no
# agent running, and one whose agent waits on a person, hit an error or
# cannot be read.
#
# `task pickup <space> <card>` reads the attachment, and refuses a card that
# has none, which was never handed over, one that has ended, and one another
# machine holds and has not released, naming that machine and when it last
# wrote the attachment. Of a card that comes from another machine, it
# refuses two more that the machine could not carry whole, as the
# attachment its last hand-off there wrote says (holder_sync, in
# linear-holder.sh): a slice in a stack of slices whose attachment says so in
# words alone, as an ocnus from before LAB-538 wrote it, since this machine
# could not rebuild the stack from it, and a
# card in its build phase whose attachment names none of its task's repos,
# since no hand-off there could push its commits to origin, which its task
# would be made from here. It refuses a card another machine holds and has
# not released too, but with --take, it takes such a card, as
# from a machine that is lost, saying what stays there: each hand-off on
# that machine wrote the attachment, with the card's whole log, and pushed a
# build card's commits to the wip refs (holder_sync, in linear-holder.sh), so
# the pickup goes on from that machine's last hand-off. A slice of a stack
# is taken with every slice of it, as below. A card
# the attachment says this machine holds already is picked up again only
# when this machine's log of it lacks rows the attachment has, or still ends
# with its own handover: a pickup that stopped part way. Then it writes the
# attachment as held by this machine, and reads it back: when the card reads
# back as held by another machine, which picked it up at the same time, it
# stops, with nothing recorded and no tab opened. Then it adds to the store
# each row of the log that the store does not have yet (log_import), but
# none when this machine is ahead of the log: when it has rows the log
# lacks recorded after every row of the log that it lacks
# (log_missing_sql, in linear-holder.sh). And it
# opens the card's tab, named after the card, in the space's folder, as
# `task new` opens it. The tab runs `ocnus task restart <space> <card>
# --in-tab=write-up --picked-up=<the machine it came from>`, which starts a
# fresh Claude Code session there, on the write-up profile, recorded as the
# card's newest write-up session, whose first message carries the card on
# from its newest hand-off (restart.sh).
#
# A researched card, whose log's latest new row names research next, as
# `task new` recorded it, gets its research task made again, as `task new`
# makes it: a worktree of each of the space's repos, detached at origin's
# default branch, in a folder named after the card and its title in Linear.
# All of it is checked, and the repos fetched, before Linear is written, and
# the task is made before the card is held, so that a pickup that stops
# before the card's hand-offs are here removes it again (task_make). Its tab
# opens in the space's folder, as `task new` opens it, and runs `ocnus task
# restart <space> <card> --in-tab=research --picked-up=<the machine it came
# from>`, on the write-up profile, with the research step's first message.
#
# A card approved whose build phase has not started (approved_unstarted)
# opens no write-up tab. Released by its handover, it is held here with its
# hand-offs, and each open sub-issue released with it is held here too
# (holder_hold_released, in linear-holder.sh). Then its build phase starts
# here, as `task start` starts it (pickup_start): the card itself, when it
# has no open sub-issue, or each sub-issue held, in order. A sub-issue that
# a slice it needs still blocks is held by `task start`, and ocnus's watch
# here starts it once that slice is done, with the chain on. Each start that
# stops is said, with how to start that card, and the pickup goes on. A card
# taken with --take, which was never released, takes with it each open
# sub-issue that the machine it was taken from approved and had not
# started, as a take of a stack takes them (holder_unstarted_subs, in
# linear-holder.sh), and they start here in its place, as a released card's
# do; it starts itself here only when Linear says it has no open sub-issue.
# The take names each open sub-issue it leaves, and how to take it by
# itself, by who holds it in Linear: one the machine it was taken from holds
# and has started is taken with --take, and one another machine holds is
# left there. Nor does a card start whose sub-issues Linear could not say,
# or none of which was held here: the pickup says how to start each.
#
# A card this machine is ahead of the attachment's log on is kept, as when
# it carried the card on to its pull requests while Linear still had another
# machine holding it (LAB-645): held here, with none of the log's rows
# added, so that it stays at its latest row here, and its attachment
# written again with this machine's log (holder_sync, in linear-holder.sh).
# The pickup says which row that is and how many of the log's rows it left
# out, and makes no task, opens no tab and starts nothing: ocnus's watch
# here goes on with it from that row, as before.
#
# A card in its build phase, whose attachment names the repos of its task,
# gets its task made again on its branch, as `task start` makes it, in a
# folder named after the branch: a worktree of each repo from the commit
# the handover pushed to refs/ocnus/wip/<branch>, fetched from origin, or
# from the default branch for a repo with nothing pushed. It is checked,
# and made, before Linear is written, as a researched card's is, and the wip
# refs are deleted from origin only once the card is held here and its
# hand-offs are imported, so that a pickup that stops before then leaves
# the work on origin: each one it took a commit from, and one a repo whose
# entry says it has none may have still, as one the handover could not
# delete (wip_clear). For a card taken, or picked up again here after a
# pickup stopped part way, that one goes only when the task's branch or the
# default branch here has its commit: such a card's attachment may be
# older than its wip ref, as when the last hand-off on the machine it came
# from pushed but could not write Linear. A wip ref moved or deleted by
# hand since is left alone, and the commit handed over is taken from
# wherever origin still has it, by its hash: only one origin has nowhere
# stops the pickup, saying how
# to push it back from the machine the card came from, which may have it
# still. Where the handover found no branch of the card's name
# on origin, none is pushed under that name and none gets an upstream, so
# the pr step merges the default branch in before its first push, as it
# would have on the machine the card came from. A repo whose entry says
# onOrigin, as once the card waits on its merge, starts from the card's
# branch on origin, fetched by its name, or from the commit pushed to the
# wip ref on top of it, and its branch tracks origin's, as the pr step's push
# left it. What GitHub did to that branch since never stops the pickup,
# which would leave the card where no machine could take it: one moved
# under the wip commit is tracked all the same, and one deleted, as once
# its pull request merged, leaves the branch tracking nothing, from the
# wip commit or from the commit the handover found there, fetched by its
# hash, with a note. The card's latest row, pr needs-human, comes with its
# log, so ocnus's watch here watches its pull requests from then on, and the
# one on the machine it came from no longer does. Its tab is named after the
# task's folder, as `task start` names it, and runs `ocnus task restart
# <space> <card> --in-tab=build --picked-up=<the machine it came from>`, on
# the build profile.
#
# A stack of slices goes as one. Its handover takes each step for every
# slice before the next step for any: every check, with --tell-agent every
# slice's agents judged before any is told, each session put away,
# every check again, each slice's commits pushed, each attachment written
# as released with the stack's record (stack_export), the bottom slice
# first, then each handover row recorded and each task thrown away. Its
# pickup, of any slice, reads every slice's attachment in one question,
# makes each task, holds each card, records each slice's rows of the
# stacks tables (stack_import) and imports every log, with the merge of
# each slice below that has merged (stack_merged_sql), in one transaction
# before any tab opens, so that ocnus's watch there keeps the stack lined
# up, as it was here. The slices of the same card that have not started,
# which this machine holds from their approval, go with the stack: released
# before any handover row is recorded (holder_stack_subs and
# holder_release_subs, in linear-holder.sh), and held by the pickup
# (holder_hold_released), for ocnus's watch there to start each once it is
# ready. Each hand-off of a slice writes the same record in its
# attachment (holder_sync, in linear-holder.sh), so that a take of any slice
# from a machine that is lost takes the whole stack the same way, from each
# slice's last hand-off there, with the slices of its card that that
# machine approved and had not started (pickup_take_unstarted). Once that
# machine is back, its watch asks Linear about every slice of each stack
# open there (task_merges, in merges.sh), records each slice taken as
# handed over (holder_moved), and leaves it alone from then on.
#
# The agent's conversation does not travel: the new machine starts a new
# Claude Code session, which reads the card and its hand-offs. Nor does a
# researched card's research task: what it held stays behind and is thrown
# away. A
# build card's commits travel, but nothing in its worktrees that is not
# committed: handover refuses a change or an untracked file, and an ignored
# file stays behind.

HANDOVER_USAGE='usage: ocnus task handover <space> <card> [--tell-agent], or: ocnus task handover <space> [<card>] --check [--json], or: ocnus task handover --all --check [--json]'
# A commit's full name, as git gives it, SHA-1 or SHA-256: each digit
# spelled out, since a range lets other characters through in some locales.
HANDOVER_COMMIT_RE='^[0123456789abcdef]{40}([0123456789abcdef]{24})?$'
PICKUP_USAGE='usage: ocnus task pickup <space> <card> [--take] [--no-focus]'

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
# over already, and has not ended. A card approved and waiting for its
# build phase (approved_unstarted) can be, and its phase is write-up. Its
# step, status and next are left in HANDOVER_STEP,
# HANDOVER_STATUS and HANDOVER_NEXT, and its phase in HANDOVER_KIND,
# write-up, research or build (close_kind, in close.sh); when it cannot be,
# it fails, saying why in HANDOVER_WHY. A card in its build phase is checked
# further, in its task (handover_build_check).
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
  # A card approved whose build phase has not started has no task, and its
  # session is its write-up's, though the chain's question at start names
  # no write-up step.
  if approved_unstarted "$HANDOVER_STEP" "$HANDOVER_STATUS" "$HANDOVER_NEXT"; then
    HANDOVER_KIND=write-up
    return 0
  fi
  HANDOVER_KIND=$(close_kind "$name" "$card")
}

# Whether a card whose latest hand-off is at the step $1, with the status $2
# and the next step $3, is approved and its build phase has not started: its
# approval, at breakdown or at the quick step, or the question the chain
# asks of a card it did not start (chain_ask, in chain.sh) and its answer.
# Such a card has no task to carry, so task handover releases it with its
# open sub-issues and puts no session away first (task_handover). A
# machine that picks it up holds it with its hand-offs, opens no write-up
# tab, and starts its build phase (task_pickup, with pickup_start), and so
# does one that takes it from a machine that is lost, with each of its open
# sub-issues that machine approved and had not started.
#   approved_unstarted <step> <status> <next, or empty>
approved_unstarted() {
  case "$1 $2 ${3:-}" in
    'breakdown done start' | 'quick done start' | 'start needs-human '* | 'start answered '*) return 0 ;;
  esac
  return 1
}

# The phase a kind of session is of, as a handover names it.
#   handover_phase <write-up|research|build>
handover_phase() { if [ "$1" = build ]; then printf 'build phase'; else printf 'write-up phase'; fi; }

# The slices of the stack the card is in, as stack_group lists them
# (stack.sh), the bottom first, in HANDOVER_GROUP: the card alone when it
# is in no stack, or when there is no store. A handover hands them over
# together, all or none, and --check judges them as one. HANDOVER_WHOLE is
# what a refusal of a slice adds, that the stack goes whole, so that none
# of it was handed over, and nothing for a card in no stack. It fails when
# the store cannot be read.
#   handover_group <space> <card ID, in upper case>
HANDOVER_GROUP=() HANDOVER_WHOLE=''
handover_group() {
  local out='' line others
  HANDOVER_GROUP=() HANDOVER_WHOLE=''
  if have_sqlite; then
    out=$(stack_group "$1" "$2") || return 1
  fi
  while IFS= read -r line; do [ -z "$line" ] || HANDOVER_GROUP+=("$line"); done <<< "${out:-$2}"
  [ "${#HANDOVER_GROUP[@]}" -gt 1 ] || return 0
  others=$(printf '%s\n' "${HANDOVER_GROUP[@]}" | jq -Rsc --arg c "$2" 'split("\n") | map(select(length > 0 and . != $c))')
  HANDOVER_WHOLE="$2 is in a stack of slices with $(stack_ids_said "$others"), which is handed over whole, so no slice of it was handed over. "
}

# The slices of HANDOVER_GROUP in words: "ABC-101, ABC-102 and ABC-103".
handover_group_said() {
  stack_ids_said "$(printf '%s\n' "${HANDOVER_GROUP[@]}" | jq -Rsc 'split("\n") | map(select(length > 0))')"
}

# Whether a rebase of the card's branch that task restack began onto the
# slice below's branch is not pushed yet, as the stacks table holds it while
# it is left to settle, and once it is settled until it is pushed
# (stack_hold, in stack.sh), in the task's folder $3. One onto the slice
# below's branch that is settled, whose branch GitHub had when the rebase
# began (stack_settled_below), is pushed as the card is handed over
# (stack_push_settled): its repo goes in HANDOVER_SETTLED, and the commit
# GitHub had then, its lease, in HANDOVER_LEASES. A handover does not carry
# any other, as one still under way, one onto the default branch once the
# slice below has merged, or one onto the card's own branch as GitHub
# rewrote it in a stack, for now, so it says why in HANDOVER_WHY and
# succeeds; for a card with none, or no stacks table, it fails.
#   handover_unpushed <space> <card ID, in upper case> <the task's folder>
HANDOVER_SETTLED=() HANDOVER_LEASES=()
handover_unpushed() {
  local rows='' repos='' sep=$'\x1f' repo='' below='' base='' sha='' at='' onto='' lease='' slice='' wt=''
  HANDOVER_SETTLED=() HANDOVER_LEASES=()
  rows=$(stack_rows "$1" "$2" 2>/dev/null) || rows=''
  while IFS=$sep read -r repo below base sha at onto lease slice; do
    [ -n "$repo" ] && [ -n "$onto" ] || continue
    wt=$3/$repo
    if [ -f "$wt/.git" ] && stack_settled_below "$1" "$wt" "$slice" "$base" "$onto" "$lease"; then
      HANDOVER_SETTLED+=("$repo") HANDOVER_LEASES+=("$lease")
    else
      repos=$repos${repos:+, }$repo
    fi
  done <<< "$rows"
  [ -n "$repos" ] || return 1
  HANDOVER_WHY="$2's rebase onto the slice below in $repos, which task restack began, is not pushed yet, and task handover does not carry it, for now: settle it if it is left to settle, then push it with: ocnus task restack $1 $2, and run this again."
}

# The lease of the settled rebase of the repo $1 that handover_unpushed
# found, or nothing for a repo with none.
handover_lease() {
  local i
  for ((i = 0; i < ${#HANDOVER_SETTLED[@]}; i++)); do
    [ "${HANDOVER_SETTLED[$i]}" != "$1" ] || { printf '%s' "${HANDOVER_LEASES[$i]}"; return 0; }
  done
}

# Check that a card in its build phase can be carried whole to another
# machine: it has one task here, a folder that is not a link, no rebase
# that task restack has not pushed but one that is settled
# (handover_unpushed), and each worktree in it is one git can read, not
# locked, on the task's branch, the same branch in each, with nothing changed, staged or untracked, and in a repo whose origin can
# be asked for that branch. Where origin has the branch, as once the pr step
# has pushed it and the card waits on its merge, the worktree's HEAD has to
# be at origin's commit, behind it or ahead of it, never beside it: the
# machine that picks the card up starts from origin's branch, and from the
# commits pushed here on top of it. A settled rebase, which the handover
# pushes before anything else (stack_push_settled, in stack.sh), sits beside
# origin's branch, which has to be still at its lease, the commit it was at
# when the rebase began. What it finds goes in HANDOVER_TASK, the
# task's folder, HANDOVER_BRANCH, the branch, and one place for each
# worktree in HANDOVER_WTS, HANDOVER_REPOS and HANDOVER_HEADS, its path, its
# repo and its commit, in HANDOVER_ON, 1 when origin has its branch, else 0,
# in HANDOVER_PUSH, 1 when it has commits that origin lacks, which go to
# origin, else 0: commits its default branch lacks, or where origin has its
# branch, commits that branch lacks, and in HANDOVER_WIPS, the commit
# origin's refs/ocnus/wip/<branch> is at, as an earlier hand-off pushed it
# (holder_sync, in linear-holder.sh), or nothing, and each repo with a
# settled rebase in HANDOVER_SETTLED, its lease in HANDOVER_LEASES, with
# HANDOVER_ON 1 and HANDOVER_PUSH 0 for its worktree, which is where they
# are once the rebase is pushed. A wip ref at a commit
# this branch never had (wip_ours) stops the handover. When the card cannot be
# handed over, it fails, saying why in HANDOVER_WHY, each problem of each
# worktree named. Each worktree with changes that are not committed is in
# HANDOVER_DIRTY, and HANDOVER_DIRTY_ONLY is 1 when those changes are all
# that stands in the way, which an agent that runs could commit or remove
# (handover_check), else 0. It changes nothing, and asks origin only with
# ls-remote.
#   handover_build_check <space> <the space's folder> <card ID, in upper case>
HANDOVER_TASK='' HANDOVER_BRANCH='' HANDOVER_WTS=() HANDOVER_REPOS=() HANDOVER_HEADS=() HANDOVER_ON=() HANDOVER_PUSH=() HANDOVER_WIPS=()
HANDOVER_DIRTY=() HANDOVER_DIRTY_ONLY=0
handover_build_check() {
  local name=$1 dir=$2 card=$3 tdir task f repo record branch head base out onorigin wip lease='' problems='' dirt='' said='' n=0
  HANDOVER_TASK='' HANDOVER_BRANCH='' HANDOVER_WTS=() HANDOVER_REPOS=() HANDOVER_HEADS=() HANDOVER_ON=() HANDOVER_PUSH=() HANDOVER_WIPS=() HANDOVER_WHY=''
  HANDOVER_DIRTY=() HANDOVER_DIRTY_ONLY=0
  HANDOVER_SETTLED=() HANDOVER_LEASES=()
  task_folders "$dir" "$card" folder
  case ${#TASK_FOLDERS[@]} in
    0) HANDOVER_WHY="$card is in its build phase, but has no task on this machine: there is no folder for it in $dir/tasks, so there is no work here to hand over."
       return 1 ;;
    1) tdir=${TASK_FOLDERS[0]} ;;
    *) HANDOVER_WHY="$card has more than one task folder in $dir/tasks: ${TASK_FOLDERS[*]##*/}. Remove the ones that are not its task by hand, then run this again."
       return 1 ;;
  esac
  [ ! -L "$tdir" ] || {
    HANDOVER_WHY="$card's task, ${tdir#"$dir"/}, is a link to a folder elsewhere, and a handover removes the task once its work is on origin, which it never does through a link."
    return 1
  }
  ! handover_unpushed "$name" "$card" "$tdir" || return 1
  task=${tdir##*/}
  for f in "$tdir"/* "$tdir"/.[!.]* "$tdir"/..?*; do
    [ -f "$f/.git" ] && [ ! -L "$f" ] || continue
    n=$((n + 1))
    if ! repo=$(worktree_repo "$f"); then
      problems=$problems"  ${f##*/}: git cannot read it as a worktree"$'\n'
      continue
    fi
    record=$(worktree_record "$repo" "$(cd -P "$f" && pwd)")
    if [ -z "$record" ]; then
      problems=$problems"  ${f##*/}: ${repo##*/} has no record of it as a worktree"$'\n'
      continue
    fi
    head=$(sed -n 's/^HEAD //p' <<< "$record")
    branch=$(sed -n 's|^branch refs/heads/||p' <<< "$record")
    if grep -q '^locked\( \|$\)' <<< "$record"; then
      problems=$problems"  ${f##*/}: it is locked, so something may still be working in it"$'\n'
      continue
    fi
    if [ -z "$branch" ]; then
      problems=$problems"  ${f##*/}: it is not on a branch, so it is not on the task's branch"$'\n'
      continue
    fi
    if ! valid_branch "$branch" || [ "$(task_name "$branch")" != "$task" ]; then
      problems=$problems"  ${f##*/}: it is on the branch $branch, not on the task's branch"$'\n'
      continue
    fi
    if [ -n "$HANDOVER_BRANCH" ] && [ "$branch" != "$HANDOVER_BRANCH" ]; then
      problems=$problems"  ${f##*/}: it is on the branch $branch, and another worktree of the task is on $HANDOVER_BRANCH"$'\n'
      continue
    fi
    HANDOVER_BRANCH=$branch
    # Changed, staged and untracked files, each one by name: they would not
    # travel, and the task is removed once its commits are on origin. With
    # no optional locks, git status leaves the worktree's index as it was,
    # so that --check changes nothing and a commit of the card's agent
    # meanwhile never meets its index.lock.
    if ! out=$(GIT_OPTIONAL_LOCKS=0 git -C "$f" status --porcelain --untracked-files=all 2>&1); then
      problems=$problems"  ${f##*/}: git status failed, so what is not committed is not known:"$'\n'$(listed <<< "$out")$'\n'
    elif [ -n "$out" ]; then
      said="  ${f##*/}: changes that are not committed, which do not travel: commit them or remove them first:"$'\n'$(listed <<< "$out")$'\n'
      problems=$problems$said dirt=$dirt$said
      HANDOVER_DIRTY+=("$f")
    fi
    # origin's commit of the branch, where the pr step has pushed it, and of
    # its wip ref, where an earlier hand-off pushed one.
    onorigin='' wip='' lease=$(handover_lease "${f##*/}")
    if ! has_origin "$repo"; then
      problems=$problems"  ${f##*/}: ${repo##*/} has no origin to put its work on"$'\n'
    elif ! out=$(git -C "$repo" ls-remote origin "refs/heads/$branch" "refs/ocnus/wip/$branch" 2>&1); then
      problems=$problems"  ${f##*/}: origin could not be asked whether it has the branch $branch:"$'\n'$(listed <<< "$out")$'\n'
    else
      onorigin=$(awk -v ref="refs/heads/$branch" '$2 == ref { print $1; exit }' <<< "$out")
      wip=$(awk -v ref="refs/ocnus/wip/$branch" '$2 == ref { print $1; exit }' <<< "$out")
      # A settled rebase is pushed with lease on the commit origin's branch
      # was at when it began, which it has to be at still.
      if [ -n "$lease" ] && [ "$onorigin" != "$lease" ]; then
        if [ -z "$onorigin" ]; then
          problems=$problems"  ${f##*/}: its rebase onto the slice below, which task restack began and which is settled, is to be pushed to the branch $branch, which origin no longer has, though it had it at ${lease:0:12} when the rebase began, so a push would not go where task restack would push it: settle it here with: ocnus task restack $name $card, then run this again"$'\n'
        else
          problems=$problems"  ${f##*/}: its rebase onto the slice below, which task restack began and which is settled, cannot be pushed, as origin's branch $branch has moved since the rebase began, from ${lease:0:12} to ${onorigin:0:12}, and a push would lose what was pushed there: settle it here with: ocnus task restack $name $card, then run this again"$'\n'
        fi
      # Beside origin's branch, or ahead of a commit of it that is not here,
      # its commits and origin's cannot be carried as one line of work.
      elif [ -z "$lease" ] && [ -n "$onorigin" ] && ! git -C "$repo" merge-base --is-ancestor "$onorigin" "$head" 2>/dev/null &&
          ! git -C "$repo" merge-base --is-ancestor "$head" "$onorigin" 2>/dev/null; then
        problems=$problems"  ${f##*/}: origin's branch $branch has commits it does not have, so its work and origin's do not travel as one: bring them in, with git pull, then run this again"$'\n'
      fi
      # A wip ref a take left, at a commit this branch never had, holds
      # commits nothing here does, which a push or a delete would lose.
      if ! wip_ours "$f" "$branch" "$wip" "$head"; then
        problems=$problems"  ${f##*/}: origin's refs/ocnus/wip/$branch is at $wip, a commit $branch here never had, as one a take left from the machine the card came from, so a handover would lose it. Look at it with: git -C $repo fetch origin refs/ocnus/wip/$branch, then git -C $repo log FETCH_HEAD. Once it holds nothing you need, delete it with: git -C $repo push --no-verify origin :refs/ocnus/wip/$branch, then run this again"$'\n'
      fi
    fi
    HANDOVER_WTS+=("$f") HANDOVER_REPOS+=("$repo") HANDOVER_HEADS+=("$head") HANDOVER_WIPS+=("$wip")
    # A settled rebase: origin's branch is at its HEAD once it is pushed.
    if [ -n "$lease" ]; then
      HANDOVER_ON+=(1) HANDOVER_PUSH+=(0)
      continue
    fi
    if [ -n "$onorigin" ]; then
      # The commits origin's branch lacks go to origin: none when its HEAD is
      # there already, as once the pr step has pushed it.
      HANDOVER_ON+=(1)
      if git -C "$repo" merge-base --is-ancestor "$head" "$onorigin" 2>/dev/null; then
        HANDOVER_PUSH+=(0)
      else
        HANDOVER_PUSH+=(1)
      fi
      continue
    fi
    # The commits its default branch lacks go to origin: none when its HEAD
    # is in the default branch, as for a task with nothing committed yet.
    HANDOVER_ON+=(0)
    base=$(base_ref "$repo" 2>/dev/null) || base=''
    if [ -n "$base" ] && [ "$base" != "$branch" ] && resolves "$repo" "$base" &&
        git -C "$repo" merge-base --is-ancestor "$head" "$base" 2>/dev/null; then
      HANDOVER_PUSH+=(0)
    else
      HANDOVER_PUSH+=(1)
    fi
  done
  [ "$n" != 0 ] || problems="  it has no worktree, so there is no work here to hand over"$'\n'
  if [ -n "$problems" ]; then
    # The problems were each worktree's changes not committed, and nothing
    # else, in the order they were found.
    [ "$problems" != "$dirt" ] || HANDOVER_DIRTY_ONLY=1
    HANDOVER_WHY="$card's task, ${tdir#"$dir"/}, cannot be handed over as it is:"$'\n'$problems
    HANDOVER_WHY=${HANDOVER_WHY%$'\n'}
    return 1
  fi
  HANDOVER_TASK=$tdir
}

# Whether origin's refs/ocnus/wip/<branch>, the branch $2, at the commit $3
# as ls-remote found it, holds nothing but what the worktree $1 has had of
# the branch, so that a push may go over it and a delete may drop it: there
# is none, it is at a commit the branch's reflog here has, as each one this
# machine pushed is, or the worktree's HEAD, $4, has its commit. One that a
# take left, at a commit only the machine the card came from had (the
# pickup's wip_clear), is none of these, and a push over it or a delete
# would lose that commit.
#   wip_ours <worktree> <branch> <origin's commit there, or ''> <the worktree's HEAD>
wip_ours() {
  local seen=''
  [ -n "$3" ] || return 0
  ! git -C "$1" merge-base --is-ancestor "$3" "$4" 2>/dev/null || return 0
  seen=$(git -C "$1" reflog show --format=%H "refs/heads/$2" 2>/dev/null) || seen=''
  grep -qxF "$3" <<< "$seen"
}

# Push the commit $4, the HEAD of the worktree $1 on the branch $2, to
# refs/ocnus/wip/<branch> on origin, where it was at the commit $3, or was
# not there when $3 is empty, as ls-remote found it. The wip ref is ocnus's
# own, and only the machine that holds the card writes it, so it is pushed
# with a lease on what was found, which git forces past a branch rebased
# since an earlier push and refuses when the ref has moved since: then it
# fails, git saying why on stderr. task_handover pushes with it, and
# holder_sync at each hand-off of a card in its build phase
# (linear-holder.sh). It skips the repo's pre-push hook, with --no-verify:
# the hook is there for the repo's branches, and one that fails, as one
# that runs the tests of a build that is part-done, would keep the commits
# from origin, so that a take made the task without them. What Git LFS's
# pre-push hook does it does first, as that hook would have (wip_lfs).
#   wip_push <worktree> <branch> <origin's commit there, or ''> <the commit to push>
wip_push() {
  wip_lfs "$1" "$4" || return 1
  git -C "$1" push -q --no-verify --force-with-lease="refs/ocnus/wip/$2:$3" origin "$4:refs/ocnus/wip/$2"
}

# Upload to origin's Git LFS, through the worktree $1, the objects of the
# commit $2 and of those before it that origin lacks, with git lfs push,
# when git-lfs is installed and the commit's tree has files in Git LFS.
# Git LFS's pre-push hook does it at a push, and wip_push skips that hook,
# so without it a pickup's checkout of the commit could not download them,
# and a take from a machine that is lost would lose them. A repo with no
# files in Git LFS, or a machine with no git-lfs, uploads nothing. It
# fails, git-lfs saying why on stderr, when the upload fails.
#   wip_lfs <worktree> <the commit to push>
wip_lfs() {
  local files=''
  git -C "$1" lfs version >/dev/null 2>&1 || return 0
  files=$(git -C "$1" lfs ls-files -n "$2" 2>/dev/null) || files=''
  [ -n "$files" ] || return 0
  git -C "$1" lfs push origin "$2"
}

# Delete refs/ocnus/wip/<branch>, the branch $2, from origin, through the
# worktree or repo $1, while it is still at the commit $3: a wip ref that
# origin's branches have every commit of, as once the pr step has pushed the
# card's branch, holds nothing of its own, and one whose commits the task
# here has, as once a pickup has made it, holds nothing more. It skips the
# repo's pre-push hook, as wip_push does.
#   wip_drop <worktree or repo> <branch> <origin's commit there>
wip_drop() {
  git -C "$1" push -q --no-verify --force-with-lease="refs/ocnus/wip/$2:$3" origin ":refs/ocnus/wip/$2"
}

# Delete refs/ocnus/wip/<branch>, the branch $2, from origin, through the
# repo or worktree $1, wherever origin has it, as a hand-off of the card's
# build phase may have left it: once task finish or task close --task has
# removed the card's task (finish.sh), and at a pickup, for a repo whose
# entry says it has none (task_pickup). It asks origin for it with
# ls-remote, and deletes it at the commit found there (wip_drop), so that
# one pushed again since is left. Given refs after the branch, it deletes it
# only when one of them has that commit here, and otherwise leaves it,
# saying so: one that may hold commits nothing else has is not deleted on
# the word of a record that may be older than it. WIP_CLEARED is that commit
# once the ref is deleted, and empty otherwise. It never fails its caller: a
# repo with no origin has no wip ref, and what goes wrong is a note on
# stderr (holder_note, in linear-holder.sh), which says how to delete it by
# hand.
#   wip_clear <repo or worktree> <branch> [<a ref that has to have its commit>...]
WIP_CLEARED=''
wip_clear() {
  local dir=$1 branch=$2 out='' wip='' ref='' held=1
  shift 2
  WIP_CLEARED=''
  has_origin "$dir" || return 0
  if ! out=$(git -C "$dir" ls-remote origin "refs/ocnus/wip/$branch" 2>&1); then
    holder_note "could not ask origin in ${dir##*/} whether it has refs/ocnus/wip/$branch, so it may be there still: $(first_sentence "$out"). Delete it yourself with: git -C $dir push --no-verify origin :refs/ocnus/wip/$branch"
    return 0
  fi
  wip=$(awk -v ref="refs/ocnus/wip/$branch" '$2 == ref { print $1; exit }' <<< "$out")
  [ -n "$wip" ] || return 0
  if [ "$#" -gt 0 ]; then
    held=0
    for ref in "$@"; do
      ! git -C "$dir" merge-base --is-ancestor "$wip" "$ref" 2>/dev/null || { held=1; break; }
    done
  fi
  if [ "$held" = 0 ]; then
    holder_note "origin's refs/ocnus/wip/$branch in ${dir##*/} is at $wip, which none of these has: $*, so it was left, as it may hold commits nothing else does. Look at them with: git -C $dir fetch origin refs/ocnus/wip/$branch, then git -C $dir log FETCH_HEAD. Delete it, once it holds nothing you need, with: git -C $dir push --no-verify origin :refs/ocnus/wip/$branch"
    return 0
  fi
  if wip_drop "$dir" "$branch" "$wip"; then
    WIP_CLEARED=$wip
  else
    holder_note "could not delete refs/ocnus/wip/$branch on origin in ${dir##*/} (git says why above). Delete it yourself with: git -C $dir push --no-verify origin :refs/ocnus/wip/$branch"
  fi
  return 0
}

# The files that are not committed in the worktree $1, as one line of JSON:
# a list of {file, state}, in the order git status gives them, each file by
# its path in the worktree, a renamed one by its new name. Its state is
# untracked, staged, changed (and not staged), staged and changed, or
# unmerged. git status takes no optional locks here, as in
# handover_build_check.
#   handover_uncommitted <worktree>
handover_uncommitted() {
  local entry='' xy='' state='' skip=0 items=()
  while IFS= read -r -d '' entry; do
    # A rename's or a copy's new name is followed by its old one.
    if [ "$skip" = 1 ]; then skip=0; continue; fi
    xy=${entry:0:2}
    case $xy in
      '??') state=untracked ;;
      *U* | AA | DD) state=unmerged ;;
      ' '?) state=changed ;;
      ?' ') state=staged ;;
      *) state='staged and changed' ;;
    esac
    case $xy in R? | C? | ?R | ?C) skip=1 ;; esac
    items+=("${entry:3}" "$state")
  done < <(GIT_OPTIONAL_LOCKS=0 git -C "$1" status --porcelain=v1 -z --untracked-files=all 2>/dev/null)
  jq -cn '$ARGS.positional | [range(0; length; 2) as $i | {file: .[$i], state: .[$i + 1]}]' --args ${items[@]+"${items[@]}"}
}

# Say whether the card can be handed over now, as `task handover` would find
# it, and change nothing: `task handover <space> <card> --check [--json]`.
# It runs the checks a handover runs before it puts the agent away: this
# machine's name, the Linear key and the tools that ask Linear, and for each
# slice of the stack the card is in, the card alone when it is in none
# (handover_group), what handover_check_one checks. It asks Linear nothing,
# so whether another machine has taken the card (holder_check), or one of
# its sub-issues, is for the handover alone to find. A stack is handed over
# whole, so its result is the stack's:
#   ready    nothing stands in the way of any slice, and each terminal's
#            agent is idle, done or not running, as a parked card's is
#   agent    only agents stand in the way: one is mid-turn, which a
#            handover waits on however long it takes, or one runs and its
#            task's changes not committed are all that is wrong with the
#            task (HANDOVER_DIRTY_ONLY), which it would commit or remove
#   refused  anything else, for any slice: what a handover refuses, an agent
#            that waits on a person or hit an error, which a handover would
#            wait on, a terminal whose program reports no status or that hc
#            cannot answer for, which it would leave in the tab, a slice's
#            tab as the terminal this runs in, and changes not committed
#            with no agent running
# For a card in a stack, why lists each slice's reasons under its ID.
# Unless it is refused, its words say of each slice with a rebase that task
# restack left to settle, which is settled, that the handover pushes it.
# With --json, it prints one object: card, space, result, why (null when
# ready), the card's latest hand-off's step, status and next, its phase
# (write-up, research or build), each null when there is none, agent, the
# most urgent of what the terminals of the slices are doing (blocked,
# error, unknown, working, done, idle or not running, or null when it was
# not looked for), uncommitted, each worktree of the slices with changes not
# committed, as {worktree, path, files} (handover_uncommitted), and stack,
# the IDs of the slices of its stack, the bottom first, or null for a card
# in no stack. It exits 0 whatever it finds.
#   handover_check <space> <the space's folder> <card ID, in upper case> <1 for --json, else 0>
handover_check() {
  local name=$1 dir=$2 card=$3 json=$4 tool general='' reasons='' waits='' result=ready why='' s part
  local step='' status='' next='' kind='' agent='' tab='' rank=9 uncommitted='[]' stack='null' n settled=''
  [ "$json" = 0 ] || command -v jq >/dev/null 2>&1 ||
    die "jq is not installed, and task handover --check --json needs it to write its answer. Install it, then run this again."
  machine_name >/dev/null ||
    general=$general"This machine has no name yet, and a handover names the machine it goes from: run ocnus install in a terminal to give it one."$'\n'
  for tool in curl jq; do
    command -v "$tool" >/dev/null 2>&1 ||
      general=$general"$tool is not installed, and a handover needs it to write the card's attachment in Linear."$'\n'
  done
  if [ -z "${LINEAR_API_KEY:-}" ]; then
    general=$general"No Linear key is saved, and a handover writes the card's attachment in Linear: make one in $KEY_PLACE, then save it with: ocnus linear key"$'\n'
  elif ! [[ $LINEAR_API_KEY =~ $KEY_RE ]]; then
    general=$general$NOT_A_KEY$'\n'
  fi
  if ! handover_group "$name" "$card"; then
    HANDOVER_GROUP=("$card")
    general=$general"could not read the stacks in $STORE, so the stack $card may be in is not known. It may not be ocnus's store."$'\n'
  fi
  n=${#HANDOVER_GROUP[@]}
  [ "$n" = 1 ] || stack=$(printf '%s\n' "${HANDOVER_GROUP[@]}" | jq -Rsc 'split("\n") | map(select(length > 0))')
  for s in "${HANDOVER_GROUP[@]}"; do
    handover_check_one "$name" "$dir" "$s" "$json"
    if [ "$s" = "$card" ]; then
      step=$CHECK_STEP status=$CHECK_STATUS next=$CHECK_NEXT kind=$CHECK_KIND
    fi
    [ "$CHECK_RANK" -ge "$rank" ] || { rank=$CHECK_RANK agent=$CHECK_AGENT tab=$CHECK_TAB; }
    [ "$json" = 0 ] || uncommitted=$(jq -c --argjson more "$CHECK_UNCOMMITTED" '. + $more' <<< "$uncommitted")
    [ -z "$CHECK_SETTLED" ] ||
      settled=$settled${settled:+$'\n'}"$s's rebase onto the slice below in $CHECK_SETTLED, which task restack left to settle and which is settled, is pushed to its branch on origin, with lease, as $(if [ "$n" = 1 ]; then printf 'it'; else printf 'the stack'; fi) is handed over"
    if [ "$n" = 1 ]; then
      reasons=$CHECK_REASONS waits=$CHECK_WAITS
    elif [ -n "$CHECK_REASONS$CHECK_WAITS" ]; then
      # Each slice's part under its ID, refused or waiting as its part is.
      part="$s:"$'\n'$(printf '%s\n' "$CHECK_REASONS${CHECK_REASONS:+${CHECK_WAITS:+$'\n'}}$CHECK_WAITS" | sed 's/^/  /')
      if [ -n "$CHECK_REASONS" ]; then reasons=$reasons${reasons:+$'\n'}$part; else waits=$waits${waits:+$'\n'}$part; fi
    fi
  done
  general=${general%$'\n'}
  reasons=$general${general:+${reasons:+$'\n'}}$reasons
  if [ -n "$reasons" ]; then
    result=refused why=$reasons${waits:+$'\n'$waits}
  elif [ -n "$waits" ]; then
    result=agent why=$waits
  fi
  if [ "$json" = 1 ]; then
    jq -cn --arg card "$card" --arg space "$name" --arg result "$result" --arg why "$why" --arg step "$step" \
      --arg status "$status" --arg next "$next" --arg phase "$kind" --arg agent "$agent" --argjson uncommitted "$uncommitted" \
      --argjson stack "$stack" '
      def opt: if . == "" then null else . end;
      {card: $card, space: $space, result: $result, why: ($why | opt), step: ($step | opt), status: ($status | opt),
       next: ($next | opt), phase: ($phase | opt), agent: ($agent | opt), uncommitted: $uncommitted, stack: $stack}'
    return 0
  fi
  if [ "$n" = 1 ]; then
    case $result in
      ready) say "$card can be handed over now: nothing stands in the way. Hand it over with: ocnus task handover $name $card" ;;
      agent) say "$card can be handed over once its agent has done this, and is not handed over until then:" ;;
      *) say "$card cannot be handed over now:" ;;
    esac
  else
    case $result in
      ready) say "$card can be handed over now, with the rest of its stack: nothing stands in the way. Hand them over with: ocnus task handover $name $card" ;;
      agent) say "$card can be handed over, with the rest of its stack, once their agents have done this, and is not handed over until then:" ;;
      *) say "$card cannot be handed over now, nor can the rest of its stack, which is handed over whole:" ;;
    esac
  fi
  [ -z "$why" ] || printf '%s\n' "$why" | sed 's/^/  /'
  [ -z "$step" ] || say "  latest    $step $status${next:+, then $next}"
  [ -z "$kind" ] || say "  phase     $kind"
  [ -z "$agent" ] || say "  agent     $agent${tab:+, in its tab $tab}"
  [ "$n" = 1 ] || say "  stack     $(handover_group_said)"
  [ "$result" = refused ] || [ -z "$settled" ] || printf '%s\n' "$settled" | sed 's/^/  rebase    /'
}

# What handover_check finds of one card, the card or a slice of its stack:
# its latest hand-off here (handover_state), a build card's task
# (handover_build_check), Herdr's tabs, a close that still waits to put the
# session away (session_closing), and what each terminal of the card's tab
# is doing, as the handover's task close judges each before it ends any
# agent (close_terms and close_doing, in close.sh): idle where hc says
# working once that terminal's agent has ended its turn since the card's
# latest hand-off, as the turn hooks tell it. What would refuse it goes in
# CHECK_REASONS, what waits on its agent in CHECK_WAITS, a line each; its
# latest hand-off in CHECK_STEP, CHECK_STATUS and CHECK_NEXT, and its phase
# in CHECK_KIND, each empty when there is none; the most urgent of what its
# terminals are doing in CHECK_AGENT, with its rank in CHECK_RANK, 0 for
# blocked to 7 for not running, or 8 and nothing when it was not looked
# for, and the tab in CHECK_TAB; the repos with a rebase that task restack
# left to settle, which is settled, and which the handover pushes first, in
# CHECK_SETTLED, as "api, web", or nothing; and with 1 for --json, each
# worktree with changes not committed in CHECK_UNCOMMITTED.
#   handover_check_one <space> <the space's folder> <card ID, in upper case> <1 for --json, else 0>
CHECK_REASONS='' CHECK_WAITS='' CHECK_STEP='' CHECK_STATUS='' CHECK_NEXT='' CHECK_KIND='' CHECK_AGENT='' CHECK_TAB=''
CHECK_RANK=8 CHECK_UNCOMMITTED='[]' CHECK_SETTLED=''
handover_check_one() {
  local name=$1 dir=$2 card=$3 json=$4 low kind='' seen='' phase='' i=0 t='' at='' r=0 dirty='' running=0 f files
  local reasons='' waits='' approved=0 kept=''
  CHECK_REASONS='' CHECK_WAITS='' CHECK_STEP='' CHECK_STATUS='' CHECK_NEXT='' CHECK_KIND='' CHECK_AGENT='' CHECK_TAB=''
  CHECK_RANK=8 CHECK_UNCOMMITTED='[]' CHECK_SETTLED=''
  low=$(printf '%s' "$card" | tr '[:upper:]' '[:lower:]')
  if ! have_sqlite; then
    reasons=$reasons"$SQLITE is not installed, so $card has no hand-offs on this machine to hand over."$'\n'
  elif ! handover_state "$name" "$card"; then
    reasons=$reasons$HANDOVER_WHY$'\n'
    CHECK_STEP=$HANDOVER_STEP CHECK_STATUS=$HANDOVER_STATUS CHECK_NEXT=$HANDOVER_NEXT
  else
    kind=$HANDOVER_KIND CHECK_KIND=$HANDOVER_KIND
    CHECK_STEP=$HANDOVER_STEP CHECK_STATUS=$HANDOVER_STATUS CHECK_NEXT=$HANDOVER_NEXT
    ! approved_unstarted "$CHECK_STEP" "$CHECK_STATUS" "$CHECK_NEXT" || approved=1
    # A build card's task, where changes not committed and nothing else are
    # the agent's to settle while it runs.
    if [ "$kind" = build ] && ! handover_build_check "$name" "$dir" "$card"; then
      if [ "$HANDOVER_DIRTY_ONLY" = 1 ]; then dirty=$HANDOVER_WHY; else reasons=$reasons$HANDOVER_WHY$'\n'; fi
    fi
    # A settled rebase, which the handover pushes first.
    if [ "$kind" = build ] && [ "${#HANDOVER_SETTLED[@]}" -gt 0 ]; then
      CHECK_SETTLED=$(printf '%s\n' "${HANDOVER_SETTLED[@]}" | paste -sd, - | sed 's/,/, /g')
    fi
    if [ "$json" = 1 ]; then
      for f in ${HANDOVER_DIRTY[@]+"${HANDOVER_DIRTY[@]}"}; do
        files=$(handover_uncommitted "$f") || files='[]'
        CHECK_UNCOMMITTED=$(jq -c --arg wt "${f##*/}" --arg path "$f" --argjson files "$files" \
          '. + [{worktree: $wt, path: $path, files: $files}]' <<< "$CHECK_UNCOMMITTED")
      done
    fi
    # The agent, which a handover puts away first, as task close finds it,
    # which takes jq too, said to be missing by handover_check. An approved
    # card's handover waits on no agent and needs no tab: it puts the
    # write-up session away once its turn ends, detached, so what the agent
    # is doing is read, and stands in nothing's way.
    kept=$reasons
    if ! command -v jq >/dev/null 2>&1; then
      :
    elif ! have_hc; then
      reasons=$reasons"Herdr's hc is not installed, so $card's $kind tab could not be found, and a handover puts its session away first."$'\n'
    else
      agents_read "$name" "$dir"
      if [ "$AGENTS_ON" != 1 ]; then
        reasons=$reasons"Neither herdr-core nor the Herdr app could list the tabs of the space for '$name', so $card's $kind tab could not be found, and a handover puts its session away first."$'\n'
      else
        ! session_closing "$name" "$card" "$low" fresh || reasons=$reasons$(resume_closing_why "$card" "$kind")$'\n'
        # Each terminal of the session's tabs, as task close judges it before
        # it ends any agent (close_terms, close_doing, in close.sh), and agent
        # the most urgent of them: blocked, error, unknown, working, done,
        # idle, then not running.
        close_terms "$card" "$low" "$kind"
        phase=$(close_phase "$kind") CHECK_AGENT='not running' CHECK_RANK=7
        for ((i = 0; i < ${#CLOSE_TERMS[@]}; i++)); do
          t=${CLOSE_TERMS[$i]} at=${CLOSE_INTAB[$i]}
          [ "$t" != "${HC_TERMINAL_ID:-}" ] ||
            reasons=$reasons"This runs in $card's $kind tab $at, in $t, where a handover would wait on its own turn: run it from another terminal."$'\n'
          seen=$(close_doing "$t" "$name" "$card" "$phase")
          case $seen in
            blocked)
              r=0
              reasons=$reasons"$card's agent in $t waits on a person in its tab $at, and a handover would wait for its turn to end until someone answers it: answer it there first."$'\n'
              ;;
            error)
              r=1
              reasons=$reasons"$card's agent in $t hit an error in its tab $at, and a handover would wait for its turn to end: see to it there first."$'\n'
              ;;
            working)
              r=3 running=1
              waits=$waits"$card's agent in $t is working in its tab $at, and a handover waits for its turn to end, however long that takes: it has to end its turn first."$'\n'
              ;;
            done) r=4 running=1 ;;
            idle) r=5 running=1 ;;
            none) r=6 seen='not running' ;;
            *)
              r=2 seen=unknown
              reasons=$reasons"$t, in $card's tab $at, runs a program that reports no status, or hc cannot answer for it, so a handover would leave the tab open and not hand $card over: close the tab yourself once it is done with."$'\n'
              ;;
          esac
          [ "$r" -ge "$CHECK_RANK" ] || { CHECK_RANK=$r CHECK_AGENT=$seen CHECK_TAB=$at; }
        done
      fi
    fi
    [ "$approved" = 0 ] || reasons=$kept waits=''
    if [ -n "$dirty" ] && [ "$running" = 1 ]; then
      waits=$waits$dirty$'\n'"$card's agent runs in its tab $CHECK_TAB, so it can commit them or remove them first."$'\n'
    elif [ -n "$dirty" ]; then
      reasons=$reasons$dirty$'\n'
    fi
  fi
  CHECK_REASONS=${reasons%$'\n'} CHECK_WAITS=${waits%$'\n'}
}

# The cards of the space $1 that a handover could take up, one ID per line,
# in the order of their IDs: each with hand-offs on this machine whose
# latest row has neither ended, done with merged next, nor been handed over,
# as handover_state finds them. It fails when the store cannot be read.
#   handover_cards <space>
handover_cards() {
  [ -f "$STORE" ] || return 0
  store "$STORE" "select h.card from handoffs h
      join (select card, max(id) as last from handoffs where space = $(sql_str "$1") group by card) l on h.id = l.last
    where h.step <> 'handover' and not (h.status = 'done' and coalesce(h.next, '') = 'merged')
    order by substr(h.card, 1, instr(h.card, '-') - 1), cast(substr(h.card, instr(h.card, '-') + 1) as integer);"
}

# Stop unless the two programs every card is listed with are here: the
# store's and jq, which puts each card's answer together.
handover_list_tools() {
  have_sqlite || die "$SQLITE is not installed, so no hand-offs have been recorded on this machine, and no card has any to hand over."
  command -v jq >/dev/null 2>&1 || die "jq is not installed, and task handover --check needs it to list every card. Install it, then run this again."
}

# `task handover <space> --check [--json]`: handover_check's answer for each
# card of the space that handover_cards gives, each card checked in a
# subshell of its own, so that a check that stops names its card and the
# others are still listed. It changes nothing and asks Linear nothing, as
# handover_check does for one card. With --json, one line: {space, cards},
# each card's part what `task handover <space> <card> --check --json`
# prints, which names its space, or {card, space, error} for a card whose
# check stopped, saying why. Without it, the cards by their result, ready,
# agent, refused, then any whose check stopped, each with its latest
# hand-off, its phase and its agent on its line and its reasons under it,
# and for a card that can go, the command that hands it over. With all 1,
# as `--all` lists the space, each card's line starts with the space's name,
# and a space with no card to check prints nothing.
#   handover_check_space <space> <json: 1 or 0> <all: 1 or 0>
handover_check_space() {
  local name=$1 json=$2 all=$3 dir cards card out list='' lead=''
  space_named "$name" || die "no space called '$name'. Make it with: ocnus space new $name"
  dir=$(space_dir "$name" 2>/dev/null) ||
    die "could not open the space's folder, $SPACES/$name, to check its cards: check its owner and permissions, then run this again."
  cards=$(handover_cards "$name") || die "could not read the hand-offs in $STORE. It may not be ocnus's store."
  while IFS= read -r card; do
    [ -n "$card" ] || continue
    # One line of JSON, after anything the check said on stderr. It reads
    # nothing of the list of cards, which is on this loop's stdin.
    if out=$(handover_check "$name" "$dir" "$card" 1 2>&1 < /dev/null) && out=${out##*$'\n'} &&
        jq -e 'type == "object" and has("result")' <<< "$out" >/dev/null 2>&1; then
      :
    else
      out=${out#ocnus: }
      out=$(jq -cn --arg card "$card" --arg space "$name" --arg error "${out:-it stopped and did not say why.}" \
        '{card: $card, space: $space, error: $error}')
    fi
    list=$list$out$'\n'
  done <<< "$cards"
  list=$(printf '%s' "$list" | jq -cs --arg space "$name" '{space: $space, cards: .}') ||
    die "could not put the cards together with jq."
  if [ "$json" = 1 ]; then
    printf '%s\n' "$list"
    return 0
  fi
  if [ "$(jq '.cards | length' <<< "$list")" = 0 ]; then
    [ "$all" = 1 ] ||
      say "No card in '$name' to check: none has hand-offs on this machine that have not ended or been handed over."
    return 0
  fi
  [ "$all" = 0 ] || lead="$name  "
  # Text is anyone's, such as a file name in a reason: each control
  # character becomes a space (PLAIN_DEF, in linear-read.sh).
  jq -r --arg lead "$lead" --arg space "$name" "$PLAIN_DEF"'
    def why: (.why // .error // "") | split("\n")[] | select(. != "") | "      " + plain;
    def line:
      "  " + $lead + (.card | plain) + "  "
      + ([(if .step then .step + " " + .status + (if .next then ", then " + .next else "" end) else empty end),
          (if .phase then .phase + " phase" else empty end),
          (if .agent then "agent " + .agent else empty end)] | join(", ") | plain);
    .cards as $cards
    | "Cards in '"'"'\($space)'"'"' and whether each can be handed over now",
      ((["ready", "Ready to hand over now:"],
        ["agent", "Ready once its agent has done what is said, and not handed over until then:"],
        ["refused", "Refused:"],
        ["error", "Could not be checked:"]) as [$result, $head]
       | [$cards[] | select((.result // "error") == $result)] as $group
       | select($group | length > 0)
       | $head,
         ($group[] | line, why,
           (if $result == "ready" then "      hand it over with: ocnus task handover \($space) \(.card)" else empty end)))
  ' <<< "$list" || die "could not put the cards together with jq."
}

# `task handover --all --check [--json]`: every space's cards, as
# handover_check_space lists them, each space in a subshell of its own
# (each_space), in the order `space ls` lists the spaces. The plain list
# leaves out a space with no card to check, and says so in one line when no
# space has one. With --json, one line, {"spaces":[…]}: each space's part
# what `task handover <space> --check --json` prints, or {"space","error"}
# for a space that could not be read, saying why. It exits 0 once it has
# been through every space.
#   handover_check_all <json: 1 or 0>
handover_check_all() {
  local json=$1
  handover_list_tools
  if [ -z "$(space_names)" ]; then
    if [ "$json" = 1 ]; then printf '{"spaces":[]}\n'; else say "$NO_SPACES"; fi
    return 0
  fi
  each_space handover_check_space "$json" 1
  if [ "$json" = 1 ]; then
    each_json '.'
    return 0
  fi
  each_plain 'Could not check the cards in'
  [ "$EACH_LISTED" != 0 ] || each_none 'No card to check for a handover'
}

# The message `task handover --tell-agent` sends a card's agent, from
# prompts/task-handover.md: its part before the first heading, with the
# card in place of {card}, and in place of {commit} the part under its
# build heading for a card in its build phase, whose task's changes have to
# be committed to travel, or nothing for any other. It is one line, its
# lines joined with a space, as hc sends it as typed, where a line break
# would end the message early. It fails when the file is missing.
#   handover_message <card ID, in upper case> <research | write-up | build>
HANDOVER_PROMPT=$REPO/prompts/task-handover.md
handover_message() {
  local card=$1 kind=$2 text commit=''
  [ -f "$HANDOVER_PROMPT" ] || return 1
  text=$(LC_ALL=C awk '/^## / { part = substr($0, 4); next } part == ""' "$HANDOVER_PROMPT")
  [ "$kind" != build ] ||
    commit=$(LC_ALL=C awk '/^## / { part = substr($0, 4); next } part == "build"' "$HANDOVER_PROMPT")
  text=$(restart_fill "$text" commit "$commit")
  text=$(restart_fill "$text" card "$card")
  printf '%s' "$text" | tr '\n' ' ' | tr -s ' ' | sed -e 's/^ //' -e 's/ $//'
}

# Seconds `task handover --tell-agent` waits for an agent whose turn had
# ended to start on the message it was sent.
HANDOVER_TELL_WAIT=15
HANDOVER_TELL_TURN_WAIT=300

# Tell a card's agent that its card is moving to another machine, before
# `task handover --tell-agent` puts its session away: send the message of
# handover_message to each terminal of the session's tabs whose agent runs,
# as `task close` finds them and judges each (close_terms and close_doing,
# in close.sh), with hc send as ocnus's other messages to an agent go
# (agent_wake, in merges.sh), so that it arrives as a message from the
# terminal this runs in. An agent mid-turn takes it as its turn goes on.
# One whose turn had ended is waited on until it starts on it, up to
# HANDOVER_TELL_WAIT seconds, as an answer is (answer_send, in asks.sh):
# as hc says working or blocked, or as its turn file says go or stop,
# written from its terminal since the message was sent (turn_moved, in
# turns.sh), for an agent that reports no status to Herdr and for a turn
# that starts and ends between two looks. One that reports no status is
# then waited on until its turn file says stop, since the close that
# follows reads it as at rest only once its turn has ended (close_doing),
# for as long as hc still reads it as an agent mid-turn that reports no
# status, up to HANDOVER_TELL_TURN_WAIT seconds: one whose session exited
# mid-turn, back at its shell, is left to the close, as is one that
# reports a status now, and a turn interrupted with Esc, which marks no
# end, stops the handover once the time is up. It sends nothing, and
# stops, when no agent of the card's runs, when one waits on a person, hit
# an error, or runs a program that reports no status or that hc cannot
# answer for, and when this runs in a terminal of the card's tab, where the
# handover would wait on its own turn. With 1 after the kind, as for a slice
# of a stack whose task has nothing to commit, a card with no agent running
# is no reason to stop: it sends nothing, and succeeds. A stack judges every
# slice's agents (handover_tell_judge) before it tells any of them
# (handover_tell_send), and only then waits on each (handover_tell_wait),
# so that a slice whose agent cannot take the message stops the handover
# before any agent is told.
#   handover_tell <space> <the space's folder> <card ID, in upper case> <research | write-up | build> [1]
handover_tell() {
  local name=$1 card=$3 sent before
  handover_tell_judge "$@"
  [ "${#TELL_TOLD[@]}" != 0 ] || return 0
  sent=$(date +%s) before=$(turn_line "$name" "$card" "$TELL_PHASE")
  handover_tell_send "$card" "$TELL_MSG" '' "${TELL_TOLD[@]}"
  handover_tell_wait "$name" "$card" "$TELL_PHASE" "$sent" "$before" '' "${TELL_WAITS[*]-}" "${TELL_QUIET[*]-}"
}

# Judge each terminal of a card's tabs, as handover_tell does, before
# anything is sent, and stop, with nothing sent, where it stops: set
# TELL_MSG, the message, TELL_PHASE, the phase as the turn files name it,
# TELL_TOLD, the terminals to tell, TELL_WAITS, those whose turn had ended,
# to wait on until they start on it, and TELL_QUIET, those of them that
# report no status, to wait on until their turn ends. TELL_TOLD is empty
# for a card with no agent running, given 1 after the kind.
#   handover_tell_judge <space> <the space's folder> <card ID, in upper case> <research | write-up | build> [1]
handover_tell_judge() {
  local name=$1 dir=$2 card=$3 kind=$4 none_ok=${5:-0} low i t at got doing
  TELL_MSG='' TELL_PHASE='' TELL_TOLD=() TELL_WAITS=() TELL_QUIET=()
  low=$(printf '%s' "$card" | tr '[:upper:]' '[:lower:]')
  command -v jq >/dev/null 2>&1 ||
    die "jq is not installed, so $card's agent could not be found to tell it. Nothing was sent or changed."
  have_hc || die "Herdr's hc is not installed, so $card's agent could not be found to tell it. Nothing was sent or changed."
  TELL_MSG=$(handover_message "$card" "$kind") && [ -n "$TELL_MSG" ] ||
    die "the message for $card's agent is missing from $HANDOVER_PROMPT, so it could not be told. Nothing was sent or changed."
  agents_read "$name" "$dir"
  [ "$AGENTS_ON" = 1 ] ||
    die "neither herdr-core nor the Herdr app could list the tabs of the space for '$name', so $card's agent could not be found to tell it. Nothing was sent or changed."
  close_terms "$card" "$low" "$kind"
  TELL_PHASE=$(close_phase "$kind")
  # Each terminal judged before anything is sent, so that a tab with one
  # the handover would refuse is told nothing.
  for ((i = 0; i < ${#CLOSE_TERMS[@]}; i++)); do
    t=${CLOSE_TERMS[$i]} at=${CLOSE_INTAB[$i]}
    [ "$t" != "${HC_TERMINAL_ID:-}" ] ||
      die "this runs in $card's $kind tab $at, in $t, where a handover would wait on its own turn: run it from another terminal. Nothing was sent or changed."
    got=$(hc_cmd get "$t" --json 2>/dev/null) || got=''
    doing=$(close_doing_in "$got" "$t" "$name" "$card" "$TELL_PHASE")
    case $doing in
      working) TELL_TOLD+=("$t") ;;
      idle | done)
        TELL_TOLD+=("$t") TELL_WAITS+=("$t")
        [ "$(printf '%s' "$got" | jq -r '.status == null' 2>/dev/null)" != true ] || TELL_QUIET+=("$t")
        ;;
      none) ;;
      blocked)
        die "$card's agent in $t waits on a person in its tab $at, so it cannot take the message: answer it there first. Nothing was sent or changed."
        ;;
      error)
        die "$card's agent in $t hit an error in its tab $at, so it cannot take the message: see to it there first. Nothing was sent or changed."
        ;;
      *)
        die "$t, in $card's tab $at, runs a program that reports no status, or hc cannot answer for it, so $card's agent could not be told. Nothing was sent or changed."
        ;;
    esac
  done
  if [ "${#TELL_TOLD[@]}" = 0 ]; then
    [ "$none_ok" = 0 ] || return 0
    [ "$kind" != build ] ||
      die "no agent of $card's is running in its build tab, so there is none to tell, and none to commit what its task has not committed. Nothing was sent or changed."
    die "no agent of $card's is running in its $kind tab, so there is none to tell. Nothing was sent or changed."
  fi
}

# Send a card's agent the message in each terminal given, as handover_tell
# does, and stop when hc does not send one. The words $3, for a slice of a
# stack, end each stop, as which slices' agents were told already.
#   handover_tell_send <card ID, in upper case> <the message> <words for a stop> <terminal>...
handover_tell_send() {
  local card=$1 msg=$2 note=$3 t why
  shift 3
  for t in "$@"; do
    why=$(hc_cmd send "$t" "$msg" 2>&1 >/dev/null) || {
      why=$(hc_reason "$why")
      die "hc did not send the message to $card's agent in $t${why:+ ($why)}, so $card was not handed over. Nothing was written in Linear, and $card stays on this machine.$note"
    }
    say "  agent     told $t that $card is moving to another machine"
  done
}

# Wait on a card's agents that were told, as handover_tell does: each in
# the list $7 until it starts on the message, and each in the list $8,
# which report no status, until its turn ends. The words $6, for a slice
# of a stack, end each stop, as which slices' agents were told already.
#   handover_tell_wait <space> <card ID, in upper case> <phase> <when it was sent> <the turn line before> <words for a stop> <terminals> <quiet terminals>
handover_tell_wait() {
  local name=$1 card=$2 phase=$3 sent=$4 before=$5 note=$6 t n
  for t in $7; do
    n=0
    while :; do
      case $(close_doing "$t" "$name" "$card" "$phase") in working | blocked) break ;; esac
      ! turn_moved "$name" "$card" "$phase" "$t" "$sent" "$before" go stop || break
      [ "$n" -lt "$HANDOVER_TELL_WAIT" ] ||
        die "the message was sent to $card's agent in $t, but the agent has not started on it after $HANDOVER_TELL_WAIT seconds, so $card was not handed over. Look in its tab: the message may still be in its prompt box. Nothing was written in Linear, and $card stays on this machine.$note"
      sleep 1 || die "stopped while waiting for $card's agent in $t to start on the message. Nothing was written in Linear, and $card stays on this machine.$note"
      n=$((n + 1))
    done
  done
  for t in $8; do
    say "  agent     waiting for the turn in $t to end, as its agent reports no status to Herdr"
    n=0
    until turn_moved "$name" "$card" "$phase" "$t" "$sent" "$before" stop; do
      [ "$(close_doing "$t" "$name" "$card" "$phase")" = unknown ] || break
      [ "$n" -lt "$HANDOVER_TELL_TURN_WAIT" ] ||
        die "the turn of $card's agent in $t has not ended $HANDOVER_TELL_TURN_WAIT seconds after it started on the message, as its turn hooks mark it, and the agent reports no status to Herdr, so $card was not handed over: a turn interrupted with Esc marks no end. Look in its tab. Nothing was written in Linear, and $card stays on this machine: run this again once its agent is at rest.$note"
      sleep 5 || die "stopped while waiting for the turn of $card's agent in $t to end. Nothing was written in Linear, and $card stays on this machine.$note"
      n=$((n + 5))
    done
  done
}

# The words that end a stop of a stack's handover once some of its slices'
# agents were told, naming them, one ID per line in $1, or nothing when
# none was: so that the human tells each the stack stays here.
#   handover_told_note <the slices told, one ID per line>
handover_told_note() {
  local ids
  [ -n "$1" ] || return 0
  ids=$(printf '%s\n' "$1" | jq -Rsc 'split("\n") | map(select(length > 0))')
  if [ "$(jq -r 'length' <<< "$ids")" = 1 ]; then
    printf " %s's agent was told already that it is moving, so tell it in its tab that it stays on this machine." "$(jq -r '.[0]' <<< "$ids")"
  else
    printf " The agents of %s were told already that they are moving, so tell each in its tab that its slice stays on this machine." "$(stack_ids_said "$ids")"
  fi
}

# Hand a card over to another machine: check it, and that no other machine
# has taken it in Linear, put its session away, check both again and push a
# build card's work to origin's wip refs, write the attachment as released
# by this machine, read it back, record the card's handover row, and throw a
# research or build card's task away. A card in a stack of slices goes with
# every slice of the stack that has not ended (handover_group), all or
# none, each step for every slice before the next step for any: so a check
# that fails for one slice stops the handover before any agent is touched
# or anything is pushed or written, naming that slice, and a run that stops
# before the rows are recorded leaves every slice on this machine, as
# released by this machine in Linear at most, which holder_check passes, so
# that running it again goes on. Each slice's attachment carries the
# stack's record (stack_export), the slices to pick up together and the
# slice's rows of the stacks tables, as does a card in no stack with
# another whose stack is recorded, as one whose slice below has merged. The attachment it writes keeps the
# machines the card was taken from, its from and its taken, as the last
# check that could read them found them, so that each of them still sees
# it was taken from there (holder_took, in linear-holder.sh). Over another
# machine's run that has ended, the handover takes the card over from it,
# as a hand-off would (HOLDER_TAKE_OVER). When neither check could read
# the attachment, it writes nothing over it, since it would lose them.
# A card approved whose build phase has not started is checked in Linear
# once, its open sub-issues are released before it (holder_release), and
# its write-up session is put away once its turn ends, after the release.
# With --check, it only says whether the card can be handed over now, and
# changes nothing (handover_check).
# With --tell-agent, it tells the card's agent first, once no check stands
# in the way but the agent (handover_tell), and a build card's changes not
# committed, when they are all that is wrong with its task, are for that
# agent to commit.
task_handover() {
  local name='' card='' check=0 json=0 all=0 tell=0 a dir me low step='' status='' next='' kind='' at log meta back
  local repos='[]' i=0 f='' branch='' wip='' on='' n=0 k=0 g=1 s='' whole='' who='' none='' approved=0 sub=''
  local parent='' read='' unstarted='[]' submetas=''
  local put='' put_s='' put_b='' written='' stackrec='' members='' summary='' rc=0
  local kinds=() dirties=() olds=() unreads=() steps=() statuses=() nexts=() overs=() reposs=() branches=() logs=() ats=()
  local settles=() stasks=() r='' id=''
  local told='' tmsgs=() tphases=() ttolds=() twaits=() tquiets=() tsents=() tbefores=()
  for a in "$@"; do
    case $a in
      --check) check=1 ;;
      --json) json=1 ;;
      --all) all=1 ;;
      --tell-agent) tell=1 ;;
      -*) die "unknown option for task handover: $a. $HANDOVER_USAGE" ;;
      *)
        n=$((n + 1))
        case $n in
          1) name=$a ;;
          2) card=$a ;;
          *) die "$HANDOVER_USAGE" ;;
        esac
        ;;
    esac
  done
  [ "$json" = 0 ] || [ "$check" = 1 ] || die "--json goes with --check alone. $HANDOVER_USAGE"
  [ "$tell" = 0 ] || [ "$check" = 0 ] || die "--tell-agent hands the card over, and --check changes nothing: give one of them. $HANDOVER_USAGE"
  # Every card of a space, or of every space, is only ever checked: a
  # handover takes the one card it is given.
  if [ "$all" = 1 ]; then
    [ "$check" = 1 ] && [ "$n" = 0 ] || die "$HANDOVER_USAGE"
    handover_check_all "$json"
    return 0
  fi
  if [ "$check" = 1 ] && [ "$n" = 1 ]; then
    handover_list_tools
    handover_check_space "$name" "$json" 0
    return 0
  fi
  dir=$(space_dir "$name")
  card=$(handoff_card "$name" "$card" handover) || exit 1
  if [ "$check" = 1 ]; then
    handover_check "$name" "$dir" "$card" "$json"
    return 0
  fi
  me=$(handover_machine) || exit 1
  linear_tools
  linear_saved_key >/dev/null || exit 1
  have_sqlite || die "$SQLITE is not installed, so $card has no hand-offs on this machine to hand over. Nothing was changed."
  handover_group "$name" "$card" ||
    die "could not read the stacks in $STORE, so the stack $card may be in is not known. It may not be ocnus's store. Nothing was changed."
  g=${#HANDOVER_GROUP[@]} whole=$HANDOVER_WHOLE
  none=${whole% }
  [ -n "$none" ] || none='Nothing was handed over.'
  if [ "$g" = 1 ]; then
    who=$card
  else
    members=$(handover_group_said) who="the stack of $members"
  fi

  # Every check, for every slice, before any agent is touched. A build
  # card's work is in its task, which has to be one that can travel whole,
  # but for changes not committed that the agent is to be told to commit.
  for ((k = 0; k < g; k++)); do
    s=${HANDOVER_GROUP[$k]}
    handover_state "$name" "$s" || die "$HANDOVER_WHY ${whole}Nothing was changed."
    kinds[$k]=$HANDOVER_KIND dirties[$k]=0
    steps[$k]=$HANDOVER_STEP statuses[$k]=$HANDOVER_STATUS nexts[$k]=$HANDOVER_NEXT
    if [ "${kinds[$k]}" = build ] && ! handover_build_check "$name" "$dir" "$s"; then
      [ "$tell" = 1 ] && [ "$HANDOVER_DIRTY_ONLY" = 1 ] || die "$HANDOVER_WHY"$'\n'"${whole}Nothing was changed."
      dirties[$k]=1
    fi
  done
  # A card approved whose build phase has not started has no task and no
  # agent at work on it, and so is in no stack: it is released with its
  # sub-issues, and its write-up session is put away once its turn ends,
  # after the release (holder_release, in linear-holder.sh, and start_close,
  # in close.sh).
  [ "$g" != 1 ] || ! approved_unstarted "${steps[0]}" "${statuses[0]}" "${nexts[0]}" || approved=1
  # The log the attachment carries is read from columns a store made before
  # handovers has only once store_ready has added them.
  store_ready ||
    die "could not open the hand-off store, $STORE, to read $card's hand-offs. Nothing was changed."
  # A close that still waits to put a session away would send /exit too.
  # An approved card's session is put away by such a close, which finds one
  # waiting already.
  if [ "$approved" = 0 ] && command -v jq >/dev/null 2>&1 && have_hc; then
    agents_read "$name" "$dir"
    if [ "$AGENTS_ON" = 1 ]; then
      for ((k = 0; k < g; k++)); do
        s=${HANDOVER_GROUP[$k]}
        ! session_closing "$name" "$s" "$(printf '%s' "$s" | tr '[:upper:]' '[:lower:]')" fresh ||
          die "$(resume_closing_why "$s" "${kinds[$k]}") ${whole}Nothing was changed."
      done
    fi
  fi
  # A card another machine has taken since is that machine's now: releasing
  # it would write over its hold. It is recorded as handed over here, and
  # nothing is put away, pushed or written (linear-holder.sh).
  for ((k = 0; k < g; k++)); do
    s=${HANDOVER_GROUP[$k]}
    holder_check "$name" "$s" || die "$HOLDER_WHY $none"
    olds[$k]=$HOLDER_META unreads[$k]=$HOLDER_UNREAD
  done
  # A stack's slices go with the slices of the same card that have not
  # started, which this machine holds from its approval, so that the
  # machine that picks the stack up builds them too, and this one leaves
  # them alone (holder_stack_subs, in linear-holder.sh). Linear is asked
  # now, before anything is put away, and again once each turn has ended,
  # when the watch here may have started one.
  if [ "$approved" = 0 ] && { [ "$g" != 1 ] || [ -n "$(stack_rows "$name" "$card" 2>/dev/null)" ]; }; then
    read=$(linear_read "$card" --json 2>&1) ||
      die "Linear could not be asked which card $card was sliced from, so its slices that have not started could not be handed over with it: $(first_sentence "$read"). ${whole}Nothing was changed."
    parent=$(jq -r '.parent.id // "" | if type == "string" then ascii_upcase else "" end' <<< "$read" 2>/dev/null) || parent=''
    [[ $parent =~ $CARD_RE ]] || parent=''
    if [ -n "$parent" ]; then
      holder_stack_subs "$name" "$parent" "$(printf '%s\n' "${HANDOVER_GROUP[@]}")" ||
        die "$HOLDER_WHY, so its slices that have not started could not be handed over with $who. ${whole}Nothing was changed."
    fi
  fi

  if [ "$g" = 1 ]; then
    say "Handing $card over from $me"
    put="its ${kinds[0]} session was put away" put_s='Its session was put away' put_b="Its ${kinds[0]} session was put away, as said above"
  else
    say "Handing over the stack of $members from $me, as $card is in it, and a stack is handed over whole"
    put="each slice's session was put away" put_s="Each slice's session was put away" put_b="$put_s, as said above"
  fi
  if [ "$approved" = 1 ]; then
    # Nothing is put away first, so one check of Linear is all there is,
    # and one with no answer could lose what the attachment names.
    [ "${unreads[0]}" = 0 ] ||
      die "Linear did not say who holds $card, so $card was not handed over: what is on it in Linear could be lost. Nothing was changed: run this again."
    # Its open sub-issues first, each released with it, or none: the
    # machine that picks it up takes its slices too.
    holder_release "$name" "$card" || die "$HOLDER_WHY"
    put_b="Nothing of it here was put away"
    if [ "${#HOLDER_RELEASED[@]}" != 0 ]; then
      say "  released  ${HOLDER_RELEASED[*]}, its sub-issues, with it"
      put_b="$put_b, and Linear has its sub-issues ${HOLDER_RELEASED[*]} released by $me"
    fi
    overs[0]=false
    if [ -n "${olds[0]}" ] && [ "$(jq -r '.machine // ""' <<< "${olds[0]}" 2>/dev/null)" != "$me" ] && holder_ended "${olds[0]}"; then
      overs[0]=true
    fi
  else
    # Each agent is told before its session is put away, so that the turn the
    # close waits on is the one in which it commits and stops. In a stack, a
    # slice whose task has nothing to commit may have no agent running.
    # A stack's slices are each judged before any agent is told, so that one
    # whose agent cannot take the message stops it with nothing sent; then
    # each is told, and only then waited on.
    if [ "$tell" = 1 ] && [ "$g" = 1 ]; then
      handover_tell "$name" "$dir" "$card" "${kinds[0]}"
    elif [ "$tell" = 1 ]; then
      for ((k = 0; k < g; k++)); do
        rc=1
        [ "${dirties[$k]}" != 1 ] || rc=0
        handover_tell_judge "$name" "$dir" "${HANDOVER_GROUP[$k]}" "${kinds[$k]}" "$rc"
        tmsgs[$k]=$TELL_MSG tphases[$k]=$TELL_PHASE ttolds[$k]=${TELL_TOLD[*]-}
        twaits[$k]=${TELL_WAITS[*]-} tquiets[$k]=${TELL_QUIET[*]-}
      done
      told=''
      for ((k = 0; k < g; k++)); do
        [ -n "${ttolds[$k]}" ] || continue
        s=${HANDOVER_GROUP[$k]}
        tsents[$k]=$(date +%s) tbefores[$k]=$(turn_line "$name" "$s" "${tphases[$k]}")
        # shellcheck disable=SC2086
        handover_tell_send "$s" "${tmsgs[$k]}" "$(handover_told_note "$told")" ${ttolds[$k]}
        told="$told${told:+$'\n'}$s"
      done
      for ((k = 0; k < g; k++)); do
        [ -n "${ttolds[$k]}" ] || continue
        handover_tell_wait "$name" "${HANDOVER_GROUP[$k]}" "${tphases[$k]}" "${tsents[$k]}" "${tbefores[$k]}" \
          "$(handover_told_note "$told")" "${twaits[$k]}" "${tquiets[$k]}"
      done
    fi
    # Each session goes as task close puts it away, in the foreground: it
    # waits for the agent's turn to end and never kills an agent. In a
    # subshell, since task close stops with die when it leaves the tab open.
    # With --write-up, it is the one in the tab named after the card, a
    # researched card's too (close_kind); without it, a build card's is the
    # one in the task's tab.
    for ((k = 0; k < g; k++)); do
      s=${HANDOVER_GROUP[$k]}
      if [ "${kinds[$k]}" = build ]; then
        ( task_close "$name" "$s" ) ||
          die "$who was not handed over, since $(handover_its "$s") build session was not put away, as said above. Nothing was pushed or written in Linear, and $who stays on this machine. Once $(handover_its "$s") agent has exited, run this again."
      else
        ( task_close "$name" "$s" --write-up ) ||
          die "$who was not handed over, since $(handover_its "$s") ${kinds[$k]} session was not put away, as said above. Nothing was written in Linear, and $who stays on this machine. Once $(handover_its "$s") agent has exited, run this again."
      fi
    done
    # The turn waited on may have moved each card on: its agent may have
    # recorded a hand-off, started its task, or ended it. So each is read
    # again, now that no agent can move it, and handed over as it is now, or
    # not at all. A card now in another phase than the session put away, as
    # one whose build phase started during the turn, has an agent of that
    # phase that was not put away.
    for ((k = 0; k < g; k++)); do
      s=${HANDOVER_GROUP[$k]}
      handover_state "$name" "$s" ||
        die "$HANDOVER_WHY It changed while $(handover_its "$s") agent's turn ended: $put, as said above, but nothing was written in Linear, and $who stays on this machine."
      [ "$HANDOVER_KIND" = "${kinds[$k]}" ] ||
        die "$s is in its $(handover_phase "$HANDOVER_KIND") now, not its $(handover_phase "${kinds[$k]}"), so its agent of that phase was not put away. It changed while its agent's turn ended: $put, as said above, but nothing was written in Linear, and $who stays on this machine."
      steps[$k]=$HANDOVER_STEP statuses[$k]=$HANDOVER_STATUS nexts[$k]=$HANDOVER_NEXT
      # The agent may have left a change in the task as its turn ended, or
      # pushed its branch, or, told to commit, not have committed.
      if [ "${kinds[$k]}" = build ] && ! handover_build_check "$name" "$dir" "$s"; then
        [ "$tell" = 0 ] ||
          die "$HANDOVER_WHY"$'\n'"$(handover_its "$s" Its) agent was told to commit and to end its turn, and its turn has ended with the task as said: $put, as said above, but nothing was pushed or written in Linear, and $who stays on this machine. Commit or remove what is named, then run this again."
        die "$HANDOVER_WHY"$'\n'"It changed while $(handover_its "$s") agent's turn ended: $put, as said above, but nothing was pushed or written in Linear, and $who stays on this machine."
      fi
      settles[$k]='' stasks[$k]=''
      if [ "${kinds[$k]}" = build ] && [ "${#HANDOVER_SETTLED[@]}" -gt 0 ]; then
        settles[$k]=$(printf '%s\n' "${HANDOVER_SETTLED[@]}") stasks[$k]=$HANDOVER_TASK
      fi
      # Another machine may have taken it while the turn ended.
      holder_check "$name" "$s" ||
        die "$HOLDER_WHY It was taken while $(handover_its "$s") agent's turn ended: $put, as said above, but nothing was pushed or written in Linear."
      # The first check's attachment, should Linear not answer this one. When
      # it answered neither, the attachment may name the machines the card was
      # taken from, which a write would lose.
      [ "$HOLDER_UNREAD" = 1 ] && [ "${unreads[$k]}" = 1 ] &&
        die "Linear did not say who holds $s, before $(handover_its "$s") ${kinds[$k]} session was put away or after, so $who was not handed over: what is on it in Linear could be lost. $put_s, as said above, but nothing was pushed or written in Linear, and $who stays on this machine: run this again."
      [ -z "$HOLDER_META" ] || olds[$k]=$HOLDER_META
      overs[$k]=false
      if [ -n "${olds[$k]}" ] && [ "$(jq -r '.machine // ""' <<< "${olds[$k]}" 2>/dev/null)" != "$me" ] && holder_ended "${olds[$k]}"; then
        overs[$k]=true
      fi
    done
  fi
  # The slices that have not started, as they are now, with no note again.
  if [ -n "$parent" ]; then
    holder_stack_subs "$name" "$parent" "$(printf '%s\n' "${HANDOVER_GROUP[@]}")" 2>/dev/null ||
      die "$HOLDER_WHY, so its slices that have not started could not be handed over with $who. $put_b, but nothing was written in Linear, and $who stays on this machine: run this again."
    unstarted=$HOLDER_SUBS submetas=${HOLDER_SUB_METAS:-}
  fi

  # A rebase that task restack left to settle, and that is settled, goes to
  # its branch on origin first, with lease, as task restack pushes it, so
  # that the slice travels at its rebased commits, which origin's branch has
  # then: its task is checked again below, as at origin's commit.
  for ((k = 0; k < g; k++)); do
    [ -n "${settles[$k]:-}" ] || continue
    s=${HANDOVER_GROUP[$k]}
    while IFS= read -r r; do
      [ -n "$r" ] || continue
      stack_push_settled "$name" "$s" "$r" "${stasks[$k]}/$r" ||
        die "$STACK_WHY"$'\n'"So $who was not handed over: $put, as said above, but nothing was written in Linear, and $who stays on this machine. Settle $s here with: ocnus task restack $name $s, then run this again."
      say "  $r: pushed $(handover_its "$s") rebase onto the slice below, which task restack left to settle and which is settled, to its branch on origin, with lease"
    done <<< "${settles[$k]}"
  done

  # A build card's commits go to origin, under refs/ocnus/wip/<branch>,
  # never under the branch's own name, which the pr step pushes. Each repo of
  # the task goes in the attachment, with the commit pushed, or none, and
  # onOrigin where origin has its branch, as once the card waits on its
  # merge, which the pickup starts from, with the worktree's commit, which
  # the pickup fetches by its hash should GitHub delete the branch. In a
  # stack, each slice's task is read again for it, as the checks above read
  # the slices in turn, and so is a card's whose settled rebase was pushed.
  for ((k = 0; k < g; k++)); do
    s=${HANDOVER_GROUP[$k]} repos='[]' branch=''
    if [ "${kinds[$k]}" = build ]; then
      { [ "$g" = 1 ] && [ -z "${settles[$k]:-}" ]; } || handover_build_check "$name" "$dir" "$s" ||
        die "$HANDOVER_WHY"$'\n'"It changed while $who was handed over: $put, as said above, but nothing was written in Linear, and $who stays on this machine."
      branch=$HANDOVER_BRANCH
      for ((i = 0; i < ${#HANDOVER_WTS[@]}; i++)); do
        f=${HANDOVER_WTS[$i]} on=false
        [ "${HANDOVER_ON[$i]}" != 1 ] || on=true
        if [ "${HANDOVER_PUSH[$i]}" = 1 ] && [ "${HANDOVER_WIPS[$i]}" = "${HANDOVER_HEADS[$i]}" ]; then
          say "  ${f##*/}: nothing to push, as origin's refs/ocnus/wip/$branch is at its commit already, pushed at an earlier hand-off"
          wip=true
        elif [ "${HANDOVER_PUSH[$i]}" = 1 ]; then
          wip_push "$f" "$branch" "${HANDOVER_WIPS[$i]}" "${HANDOVER_HEADS[$i]}" ||
            die "could not push ${f##*/}'s commits to refs/ocnus/wip/$branch on origin (git says why above), so $who was not handed over. $put_b, nothing was written in Linear, and $who stays on this machine: run this again."
          say "  ${f##*/}: pushed $branch to refs/ocnus/wip/$branch on origin"
          wip=true
        elif [ "$on" = true ]; then
          say "  ${f##*/}: nothing to push, as origin's $branch has every commit of it"
          wip=false
        else
          say "  ${f##*/}: nothing to push, as its default branch has every commit of $branch"
          wip=false
        fi
        # A wip ref an earlier hand-off left for a worktree with nothing to
        # push holds nothing to take the card up from, and goes, as holder_repos
        # drops it. One that cannot be deleted is left, saying so: the
        # attachment says the repo has none, so the pickup deletes it.
        if [ "$wip" = false ] && [ -n "${HANDOVER_WIPS[$i]}" ]; then
          if wip_drop "$f" "$branch" "${HANDOVER_WIPS[$i]}"; then
            say "  ${f##*/}: deleted refs/ocnus/wip/$branch on origin, which an earlier hand-off pushed, as there is nothing of it to push now"
          else
            say "  note      could not delete refs/ocnus/wip/$branch on origin in ${f##*/}, which an earlier hand-off pushed (git says why above): the pickup deletes it"
          fi
        fi
        repos=$(jq -c --arg repo "${f##*/}" --arg branch "$branch" --arg head "${HANDOVER_HEADS[$i]}" --argjson wip "$wip" \
          --argjson on "$on" '. + [{repo: $repo, branch: $branch} + (if $wip or $on then {head: $head} else {} end) + {wip: $wip}
            + (if $on then {onOrigin: true} else {} end)]' <<< "$repos") ||
          die "could not put $s's attachment together, so $who was not handed over. $put_b: run this again."
      done
    fi
    reposs[$k]=$repos branches[$k]=$branch
  done

  # Each attachment is written as released, the bottom slice first, and
  # read back. Until each slice's handover row is recorded, below, each is
  # this machine's still, so a run that stops here can be run again.
  for ((k = 0; k < g; k++)); do
    s=${HANDOVER_GROUP[$k]}
    if [ "$k" = 0 ]; then
      written='nothing was written in Linear'
    else
      written="$(stack_ids_said "$(printf '%s\n' "${HANDOVER_GROUP[@]:0:$k}" | jq -Rsc 'split("\n") | map(select(length > 0))')") released in Linear, but recorded here as this machine's still, so that running this again goes on"
    fi
    at=$(date -u +%Y-%m-%dT%H:%M:%SZ)
    log=$(log_export "$name" "$s" "$me") && [ -n "$log" ] ||
      die "could not read $s's hand-offs in $STORE, so $who was not handed over. $put_b, and $written: run this again."
    # The stack's record, for a slice of a stack, and for a card whose own
    # rows of the stacks table say it is stacked, though no other slice of
    # its stack is open here.
    stackrec=''
    if [ "${kinds[$k]}" = build ]; then
      stackrec=$(stack_export "$name" "$s" "$(printf '%s\n' "${HANDOVER_GROUP[@]}")" "$me") ||
        die "could not read $s's stack in $STORE, so $who was not handed over. $put_b, and $written: run this again."
      [ "$g" != 1 ] || [ "$(jq -c '.rows' <<< "$stackrec" 2>/dev/null)" != '[]' ] || stackrec=''
    fi
    meta=$(jq -cn --arg machine "$me" --arg at "$at" --arg step "${steps[$k]}" --arg status "${statuses[$k]}" \
      --arg next "${nexts[$k]}" --arg log "$log" --argjson repos "${reposs[$k]}" --argjson old "${olds[$k]:-null}" \
      --argjson over "${overs[$k]}" --argjson stack "${stackrec:-null}" --arg parent "$parent" \
      --argjson unstarted "$unstarted" "$HOLDER_TAKE_OVER"'
      ($old | if type != "object" then {} elif $over then take_over($machine) else . end
        | {from, taken} | with_entries(select(.value != null)))
        + {machine: $machine, released: true, at: $at, step: $step, status: $status,
        next: (if $next == "" then null else $next end), repos: $repos}
        + (if $stack == null then {} else {stack: $stack} end)
        + (if $unstarted == [] then {} else {unstarted: {parent: $parent, cards: $unstarted}} end) + {log: $log}') ||
      die "could not put $s's attachment together, so $who was not handed over. $put_b: run this again."
    holder_write "$s" "$meta"
    back=$(holder_read "$s")
    [ "$(printf '%s' "$back" | jq -r --arg m "$me" --arg at "$at" --arg log "$log" \
        '.machine == $m and .released == true and .at == $at and .log == $log' 2>/dev/null)" = true ] ||
      die "$s's attachment in Linear does not read back as released by $me with its whole log, so $who was not handed over. Look at $s in Linear, then run this again."
    logs[$k]=$log ats[$k]=$at
  done
  # Then the slices that have not started, each released as its approval
  # held it, with the card they were sliced from as their parent, and the
  # card handed over in with, which names the stack whose pickup takes them
  # (holder_release_subs, in linear-holder.sh). Each slice's attachment
  # names them in unstarted, for that pickup to find. Until each slice's
  # handover row is recorded, below, a run that stops here can be run
  # again, which writes them again.
  if [ "$unstarted" != '[]' ]; then
    # shellcheck disable=SC2046
    HOLDER_SUB_METAS=$submetas
    holder_release_subs "$parent" "$card" "$who" $(jq -r '.[]' <<< "$unstarted") ||
      die "$HOLDER_WHY $(stack_ids_said "$(printf '%s\n' "${HANDOVER_GROUP[@]}" | jq -Rsc 'split("\n") | map(select(length > 0))')") released in Linear, but recorded here as this machine's still, so that running this again goes on."
    say "  released  ${HOLDER_RELEASED[*]}, slices of $parent that had not started, with $who"
  fi

  # Only now is each slice recorded as handed over here.
  for ((k = 0; k < g; k++)); do
    s=${HANDOVER_GROUP[$k]}
    # Released, so no machine's Machine label is on it (linear-machine.sh). A
    # change Linear refused for a reason that may pass is kept for ocnus's
    # watch to make, and given the handover's row once it is recorded
    # (kept_write, kept_claim, in linear-kept.sh).
    kept_write "$name" "$s" '' label off
    if [ "$k" = 0 ] && [ "$unstarted" != '[]' ]; then
      for sub in "${HOLDER_RELEASED[@]}"; do kept_write "$name" "$sub" '' label off; done
    fi
    summary="Handed over by $me at ${ats[$k]}: released in Linear, for another machine to pick up with task pickup."
    [ "$g" = 1 ] ||
      summary="Handed over by $me at ${ats[$k]}, with the rest of its stack of slices: released in Linear, for another machine to pick up with task pickup, which picks up the stack whole."
    id=''
    { store_ready && id=$(store_handoff "$name" "$s" handover done '' "$summary" \
        '' '' '' '' '' '' '' '' ''); } ||
      die "$s is released in Linear, but its handover could not be recorded in $STORE, so this machine still has it as its own. Don't go on with it here: pick it up on the other machine, or here, with: ocnus task pickup $name $s"
    kept_claim "$name" "$s" "$id"
    say "Handed over $s: Linear has it released by $me, with its $(printf '%s' "${logs[$k]}" | jq length 2>/dev/null || echo '') hand-offs, at ${steps[$k]} ${statuses[$k]}${nexts[$k]:+, then ${nexts[$k]}}"
  done
  # An approved card's sub-issues are released too, so no machine's Machine
  # label is on them, and the card's before build label, which asked for
  # this release, comes off (handover_label_off, in linear-machine.sh). Its
  # write-up session, which nothing waited on, is put away once its agent's
  # turn ends, as task start puts it away once it holds a card (start_close,
  # in close.sh): detached in herdr-core, so that a handover run in that tab
  # ends too.
  if [ "$approved" = 1 ]; then
    for sub in ${HOLDER_RELEASED[@]+"${HOLDER_RELEASED[@]}"}; do kept_write "$name" "$sub" '' label off; done
    handover_label_off "$card"
    if command -v jq >/dev/null 2>&1 && have_hc; then
      agents_read "$name" "$dir"
      if [ "$AGENTS_ON" = 1 ]; then
        low=$(printf '%s' "$card" | tr '[:upper:]' '[:lower:]')
        close_terms "$card" "$low" write-up
        [ "${#CLOSE_TABS[@]}" = 0 ] || start_close "$name" "$card" "$dir"
      fi
    fi
  fi
  for ((k = 0; k < g; k++)); do
    s=${HANDOVER_GROUP[$k]}
    # A researched card's research task holds nothing that travels: the
    # machine that picks the card up makes it again. It is thrown away as task
    # close throws it away once such a card is closed, or left as it is,
    # saying why, when a worktree in it is not as task new made it. The card
    # is handed over by now either way.
    if [ "${kinds[$k]}" = research ] && ! throw_task_away "$dir" "$s"; then
      say "  note      $s is handed over all the same, and its research task here was left as said above. Look at what is there, then remove it yourself (see guide/tasks/research-cards.md). Until then, picking $s up on this machine again stops at it."
    fi
    # A build card's task is made again from origin on the machine that picks
    # the card up, so it goes once origin has its work, or is left as it is,
    # saying why. The card is handed over by now either way.
    if [ "${kinds[$k]}" = build ] && ! handover_throw "$dir" "$s"; then
      say "  note      $s is handed over all the same, and its task here was left as said above. Its commits are on origin, at refs/ocnus/wip/${branches[$k]}, where the pickup takes them from. Look at what is there, then remove it yourself: its worktrees with git worktree remove and its branch with git branch -D, in each repo. Until then, picking $s up on this machine again stops at it."
    fi
  done
  if [ "$g" = 1 ]; then
    say "Pick it up on the other machine with: ocnus task pickup <space> $card"
  else
    say "Pick the stack up on the other machine with: ocnus task pickup <space> $card, which picks up every slice of it"
  fi
}

# How a message of task handover names a card's agent or session: its, for
# a card in no stack, as in "its agent", or the slice's ID, as in "ABC-123's
# agent", for a slice of a stack (HANDOVER_GROUP). Given a second word, it
# is that word in place of its, as Its at the start of a sentence.
#   handover_its <card ID, in upper case> [<its>]
handover_its() {
  if [ "${#HANDOVER_GROUP[@]}" -le 1 ]; then printf '%s' "${2:-its}"; else printf "%s's" "$1"; fi
}

# Start the build phase of the card $2 of the space $1, as `task start`
# starts it, once `task pickup` holds it here (task_pickup): a card approved
# whose build phase has not started, or a sub-issue of the card $3 that was
# released with it. task start runs in a subshell of its own, so that its
# stops, with die, end it alone, and --no-focus stays in force for its tab
# (AGENT_FOCUS). It runs as a command of its own, with set -e off around it
# and on again inside it, since a subshell in a test, as in `if` or before
# `||`, or in $( ), would run with set -e off, going on past what fails, and
# one in the background would not stop at Ctrl-C. What it says is
# said, then how it ended, as the chain reads it (chain_start, in
# chain.sh): started, held, when a card that blocks it, as a slice it
# needs, is not done yet, so that ocnus's watch here starts it once that
# card is done, or stopped, with why, and how to start it. It never fails,
# since the card is picked up by then.
#   pickup_start <space> <card ID, in upper case> [<the card it was sliced from>]
pickup_start() {
  local name=$1 card=$2 of=${3:+, a slice of $3,} out rc=0 line stopped=''
  if ! out=$(mktemp 2>/dev/null); then
    say "  note      $card$of was not started, since a file for what task start says could not be made. Start it here with: ocnus task start $name $card"
    return 0
  fi
  say "Starting $card$of here"
  set +e
  ( set -e; task_start "$name" "$card" ) < /dev/null > "$out" 2>&1
  rc=$?
  set -e
  cat "$out"
  if [ "$rc" = 0 ]; then
    rm -f "$out"
    return 0
  fi
  # Why it stopped is the line die printed, the last one.
  while IFS= read -r line; do
    case $line in 'ocnus: '*) stopped=${line#ocnus: } ;; esac
  done < "$out"
  rm -f "$out"
  case $stopped in
    "$card $HELD_SAYS"*) ;;
    *)
      stopped=$(first_sentence "$stopped")
      say "  note      $card$of was not started: task start stopped${stopped:+: $stopped}. Start it here with: ocnus task start $name $card"
      ;;
  esac
  return 0
}

# Say how to take by itself each open sub-issue in $5, a JSON list of IDs,
# of the card $2 of the space $1, which this machine, named $4, took from
# $3, a machine that never released it: the sub-issues the take left, as it
# takes with the card only those that $3 approved and had not started
# (holder_unstarted_subs, in linear-holder.sh), which start in the card's
# place (task_pickup). Each is named by who holds it in Linear, as its
# attachment says (holder_read_many), as a take of a stack leaves a slice
# another machine holds (pickup_take_unstarted): one that $3 holds and never
# released has started there, and is taken with --take, as the card was;
# one that another machine holds is left there, to hand over, or to take
# should that machine be lost too; one that a machine released is picked
# up; and one that no machine holds, as one the approval could not hold, or
# one whose run has ended, is started here with task start, as is one this
# machine holds already, unless it has started. When Linear cannot say who
# holds them, a note says so. It never fails, since the card is taken by
# then.
#   pickup_name_subs <space> <card ID, in upper case> <the machine taken from> <this machine's name> <the sub-issues, as JSON>
pickup_name_subs() {
  local name=$1 card=$2 from=$3 me=$4 subs=$5 metas='' sub meta holder released lost=''
  if ! metas=$(holder_read_many "$subs" 2>&1); then
    say "  note      Linear could not be asked who holds $(jq -r 'join(", ")' <<< "$subs" 2>/dev/null): $(first_sentence "$metas"). Look at each in Linear, then take each that $from holds here with: ocnus task pickup $name <sub-issue> --take"
    return 0
  fi
  for sub in $(jq -r '.[]' <<< "$subs"); do
    [[ $sub =~ $CARD_RE ]] || continue
    meta=$(jq -c --arg c "$sub" '.[$c] // empty' <<< "$metas" 2>/dev/null) || meta=''
    holder='' released=''
    if [ -n "$meta" ] && ! holder_ended "$meta"; then
      holder=$(jq -r '.machine // "" | strings' <<< "$meta" 2>/dev/null) || holder=''
      released=$(jq -r '.released' <<< "$meta" 2>/dev/null) || released=''
      [ -z "$holder" ] || machine_valid "$holder" || holder='another machine'
      lost=$holder
      [ "$holder" != "another machine" ] || lost="that machine"
    fi
    if [ -z "$holder" ]; then
      say "  note      $sub is held by no machine in Linear: start it here with: ocnus task start $name $sub"
    elif [ "$released" = true ]; then
      say "  note      $sub was released by $holder: pick it up here with: ocnus task pickup $name $sub"
    elif [ "$holder" = "$from" ]; then
      say "  note      $sub is held by $from, which has not released it, and has started there, so it was not taken with $card: take it here by itself with: ocnus task pickup $name $sub --take"
    elif [ "$holder" = "$me" ]; then
      say "  note      $sub is held here already: start it with: ocnus task start $name $sub, unless it has started (see: ocnus task log $name $sub)"
    else
      say "  note      $sub is held by $holder, which has not released it, so it was left there: hand it over there with: ocnus task handover <space> $sub, then pick it up here with: ocnus task pickup $name $sub. Should $lost be lost too, take it here with: ocnus task pickup $name $sub --take"
    fi
  done
  return 0
}

# Pick a card up from the machine that handed it over: read the attachment,
# make a researched or build card's task again, write the attachment as held
# by this machine and read it back, add the rows of the log this machine
# does not have, delete a build card's wip refs from origin, and open the
# card's tab with a fresh agent. A card approved whose build phase has not
# started gets no write-up tab. Once its handover released it, each of its
# open sub-issues released with it is held here too (holder_hold_released,
# in linear-holder.sh), and its build phase starts here (pickup_start): the
# card, or each sub-issue held. Taken with --take, from a machine that never
# released it, each of its open sub-issues that machine approved and had not
# started is taken with it (holder_unstarted_subs, in linear-holder.sh), each
# as the card is taken, from its attachment: held in Linear and read back,
# given this machine's Machine label, and its log, empty, imported. Then
# they start here in its place (pickup_start), in order, and the card itself
# only when Linear says it has no open sub-issue. The take names each open
# sub-issue it left, and how to take it by itself, by who holds it
# (pickup_name_subs).
# A card this machine carried past its attachment's log is kept where its
# rows here put it, with no task made, no tab and no start (pickup_prepare).
#
# A slice of a stack handed over whole, whose attachment carries the
# stack's record (stack_export, in stack.sh), is picked up with every slice
# of the stack, all or none, each step for every slice before the next step
# for any, the bottom slice first: the attachments of all of them are read
# in one question (holder_read_many), and the pickup goes on only when each
# names the same stack, was released by the same machine, or is held here
# by a pickup of the stack that stopped part way, and has not ended. Then
# each slice's task is made (pickup_prepare), and a slice that stops
# removes every task made so far (task_make). Then each is held in Linear
# and read back, each slice's record of the stack is recorded here
# (stack_import), and the logs of all of them are imported in one
# transaction (log_import_sql), before any tab opens, so that ocnus's watch
# here keeps the stack lined up from then on (stack_follow). Then each
# slice's wip refs go, the slices of the same card that had not started,
# which the machine it came from released with the stack, are held here
# (holder_hold_released), each slice's tab opens, and the watch is woken
# once, which starts each slice held once it is ready.
#
# With --take, a slice of a stack that another machine holds and never
# released, as one that is lost, is taken with every slice of that stack
# that has not ended there, as each slice's last hand-off there recorded the
# stack (pickup_take_cards), each held by that machine, or picked up here by
# a take of the stack that stopped part way, and with each open slice of the
# card the stack was sliced from that that machine approved and had not
# started (pickup_take_unstarted), which gets no task and no tab. Each slice
# is taken as above, from its last hand-off there.
task_pickup() {
  local name='' card='' take=0 a dir me meta stackobj=0 cards='' metas='' m c k j n=0 src='' held back at
  local folder='' tab='' kind='' tdir='' from='' released='' sql='' failed='' trusted=' ' first='' count=0 group='' sub='' starts=''
  local parent='' taking=0 subsopen='' subsleft='[]' subswhy='' subsnamed=''
  local kstep='' kstatus='' knext='' kat='' kn='' rows=''
  PU_ENDED_SQL=''
  for a in "$@"; do
    case $a in
      --take) take=1 ;;
      # The card's tab opens without Herdr showing it, as task new
      # --no-focus opens one (open_agent_tab), as the card list runs it
      # while the Dashboard shows.
      --no-focus) AGENT_FOCUS=0 ;;
      -*) die "unknown option for task pickup: $a. $PICKUP_USAGE" ;;
      *)
        if [ -z "$name" ]; then name=$a
        elif [ -z "$card" ]; then card=$a
        else die "$PICKUP_USAGE"
        fi
        ;;
    esac
  done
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
  PU_CARDS=() PU_METAS=() PU_FROMS=() PU_RELEASED=() PU_LOGS=() PU_KINDS=() PU_TDIRS=() PU_BRANCHES=() PU_AGAIN=() PU_KEPT=()
  PU_R_OF=() PU_R_REPOS=() PU_R_NAMES=() PU_R_WIPS=() PU_R_HEADS=() PU_R_KEEP=()
  # A stack handed over whole: released, or held here by a pickup of it
  # that stopped part way, with the stack's record. With --take, a stack
  # that another machine holds and never released, as one that is lost:
  # each hand-off there wrote the stack's record in the slice's attachment
  # (holder_sync, in linear-holder.sh), so the take takes the whole stack.
  [ "$(printf '%s' "$meta" | jq -r --arg me "$me" --argjson take "$take" '(.stack | type) == "object"
      and (.released == true or (.released == false and (.machine == $me or $take == 1)))' 2>/dev/null)" != true ] ||
    stackobj=1
  if [ "$stackobj" = 1 ]; then
    cards=$(printf '%s' "$meta" | jq -c --arg c "$card" --arg re "$CARD_RE" '.stack.cards
      | if type == "array" and length > 0 and all(.[]; type == "string" and test($re) and . == ascii_upcase)
          and index($c) != null and (unique | length) == length then . else error("not the slices") end' 2>/dev/null) ||
      die "$card's attachment in Linear holds a stack of slices ocnus cannot read. Look at $card in Linear. Nothing was changed."
    metas=$(holder_read_many "$cards")
    src=$(printf '%s' "$meta" | jq -r --arg me "$me" "$PICKUP_SOURCE")
    if [ "$take" = 1 ]; then
      pickup_take_cards "$name" "$card" "$me" "$cards" "$metas"
      cards=$PU_TAKE_CARDS metas=$PU_TAKE_METAS
    fi
    group=$(stack_ids_said "$cards")
    # Each slice names the same stack, comes from the same machine, and has
    # not ended, before any task is made. A take reads the stack from every
    # slice's record instead (pickup_take_cards), and takes the slices that
    # machine still holds.
    while IFS= read -r c; do
      [ -n "$c" ] || continue
      m=$(jq -c --arg c "$c" '.[$c] // empty' <<< "$metas" 2>/dev/null) || m=''
      [ -n "$m" ] ||
        die "$c, a slice of the stack $card is in, has no ocnus attachment in Linear that ocnus can read, so the stack of $group cannot be picked up whole. Look at $c in Linear. Nothing was changed."
      [ "$take" = 1 ] || [ "$(jq -c '.stack.cards? // null' <<< "$m" 2>/dev/null)" = "$cards" ] ||
        die "$c's attachment in Linear does not name the stack of $group that $card's names, so the stack cannot be picked up whole. Look at $c in Linear. Nothing was changed."
      [ "$(jq -r '.stack | type' <<< "$m" 2>/dev/null)" = object ] ||
        die "$c, a slice of the stack of $group, has an attachment in Linear with no record of the stack, so the stack cannot be picked up whole. Look at $c in Linear. Nothing was changed."
      held=$(jq -r --arg me "$me" 'if .released then "" elif .machine == $me then "" else .machine end' <<< "$m" 2>/dev/null) || held=''
      [ -z "$held" ] || { [ "$take" = 1 ] && [ "$held" = "$src" ]; } ||
        die "$c, a slice of the stack of $group, is held by $held, which has not released it, so the stack cannot be picked up whole. Hand it over there first, with: ocnus task handover <space> $card. Nothing was changed."
      [ "$(jq -r --arg me "$me" "$PICKUP_SOURCE" <<< "$m" 2>/dev/null)" = "$src" ] ||
        die "$c, a slice of the stack of $group, does not come from $src, as $card does, as their attachments in Linear say, so the stack cannot be picked up whole. Look at each in Linear. Nothing was changed."
      ! holder_ended "$m" ||
        die "$c, a slice of the stack of $group, has ended in Linear, so the stack cannot be picked up as it was handed over. Look at $c in Linear. Nothing was changed."
      stack_merged_sql "$name" "$(jq -c '.stack' <<< "$m")" "$me" >/dev/null ||
        die "$c's attachment in Linear holds a record of the stack of $group that ocnus cannot read, so the stack cannot be picked up. Look at $c in Linear. Nothing was changed."
    done < <(jq -r '.[]' <<< "$cards")
    if [ "$take" = 1 ]; then
      say "Taking the stack of $group from $src, as $card is in it, and a stack is taken whole"
    else
      say "Picking up the stack of $group from $src, as $card is in it, and a stack is picked up whole"
    fi
    while IFS= read -r c; do
      [ -n "$c" ] || continue
      pickup_prepare "$name" "$dir" "$me" "$take" "$c" "$(jq -c --arg c "$c" '.[$c]' <<< "$metas")" 1
    done < <(jq -r '.[]' <<< "$cards")
    # A take of a stack another machine holds, or that a take here began,
    # takes the slices of the card the stack was sliced from that that
    # machine approved and has not started too, which it holds from their
    # approval, each as a take of such a card takes it: with no task and no
    # tab (pickup_take_unstarted). A stack that machine released is a
    # pickup's, with --take or without.
    [ "$take" = 0 ] || [ "$(jq -r '.released' <<< "$meta" 2>/dev/null)" = true ] ||
      pickup_take_unstarted "$name" "$dir" "$me" "$card" "$src"
  else
    pickup_prepare "$name" "$dir" "$me" "$take" "$card" "$meta" 0
    # A take of a card approved whose build phase has not started, from a
    # machine that never released it, takes each of its open sub-issues that
    # machine holds from their approval and has not started, as a take of a
    # stack takes them (pickup_take_unstarted), each as the card is taken,
    # with no task and no tab: those a take run again holds here already, from
    # that machine, too. It leaves the rest, which it names once the card is
    # held (pickup_name_subs). When Linear cannot say, it takes none of them.
    if [ "$take" = 1 ] && [ "${PU_RELEASED[0]}" != true ] && [ "${PU_KINDS[0]}" = approved ]; then
      taking=1 src=${PU_FROMS[0]}
      if holder_unstarted_subs "$card" "$src" "$me"; then
        subsopen=$HOLDER_SUBS subsleft=$HOLDER_LEFT
        for sub in $(jq -r 'keys_unsorted[]' <<< "$HOLDER_UNSTARTED"); do
          m=$(jq -c --arg c "$sub" '.[$c]' <<< "$HOLDER_UNSTARTED")
          j=0
          [ "$(jq -r '.machine' <<< "$m")" != "$me" ] || j=1
          pickup_prepare "$name" "$dir" "$me" 1 "$sub" "$m" 0 "$j"
        done
      else
        subswhy=$HOLDER_WHY
      fi
    fi
  fi
  count=${#PU_CARDS[@]}

  # Linear first, so that two machines picking the card up at once cannot
  # both go on: the one whose write reads back keeps it. The machine the
  # attachment named in from goes into taken, but this machine and the one
  # it came from now, so that a machine the card was taken from is still
  # named once the card has gone on to another (holder_took, in
  # linear-holder.sh), as a run that takes over one that ended keeps it
  # (HOLDER_TAKE_OVER): its log may hold none of that machine's rows.
  for ((k = 0; k < count; k++)); do
    c=${PU_CARDS[$k]} tdir=${PU_TDIRS[$k]}
    at=$(date -u +%Y-%m-%dT%H:%M:%SZ)
    meta=$(printf '%s' "${PU_METAS[$k]}" | jq -c --arg m "$me" --arg at "$at" --arg from "${PU_FROMS[$k]}" \
      '((.taken // [] | if type == "array" then . else [] end) + [.from]
        | map(select(type == "string" and length > 0 and . != $m and . != $from)) | unique) as $taken
      | .machine = $m | .released = false | .at = $at | .from = $from
      | if $taken == [] then del(.taken) else .taken = $taken end') ||
      die "could not put $c's attachment together. Nothing was changed."
    holder_write "$c" "$meta"
    back=$(holder_read "$c")
    held=$(printf '%s' "$back" | jq -r 'if .released == false then .machine else "" end' 2>/dev/null) || held=''
    if [ "$held" != "$me" ]; then
      if [ -n "$held" ]; then held="held by $held"; else held="not held by $me"; fi
      [ "$stackobj" = 0 ] ||
        die "$c reads back from Linear as $held, so the stack of $group was not picked up here: nothing was recorded and no tab was opened, and the tasks made for it were removed. Each slice before $c is held by $me in Linear now. See who has each in Linear."
      # A sub-issue taken with the card: the card, and each sub-issue
      # before it, are held here by now, so a take run again takes the rest.
      [ "$k" = 0 ] ||
        die "$c, a sub-issue of $card, reads back from Linear as $held, so $card was not taken here: nothing was recorded and no tab was opened. $card, and each of its sub-issues before $c, is held by $me in Linear now. See who has $c in Linear, then run this again, which takes $card with each of its sub-issues that $src still holds: ocnus task pickup $name $card --take"
      die "$c reads back from Linear as $held, so it was not picked up here: nothing was recorded and no tab was opened${tdir:+, and the task made for it was removed}. See who has it in Linear."
    fi
    PU_METAS[$k]=$meta
    # Held here, so this machine's Machine label is on it, and no other
    # machine's (linear-machine.sh). A change Linear refused for a reason
    # that may pass is kept for ocnus's watch to make, and given the card's
    # latest row once its rows are recorded below (kept_write, kept_claim,
    # in linear-kept.sh).
    kept_write "$name" "$c" '' label on
  done

  # A stack's record, then every log, before the tasks are kept: a failure
  # removes the tasks again, and running it again picks the stack up anew,
  # as its log here lacks the rows its attachment has.
  if [ "$stackobj" = 1 ]; then
    for ((k = 0; k < count; k++)); do
      c=${PU_CARDS[$k]}
      # A slice taken along that has not started is in no stack yet, and
      # one kept keeps its record here.
      [ "${PU_KINDS[$k]}" != approved ] && [ "${PU_KINDS[$k]}" != kept ] || continue
      stack_import "$name" "$c" "$(jq -c '.stack' <<< "${PU_METAS[$k]}")" ||
        die "$c is held by $me in Linear now, with the rest of the stack of $group, but its record of the stack could not be recorded in $STORE, so nothing else was recorded and no tab was opened, and the tasks made for the stack were removed. Run this again."
    done
  fi
  sql=''
  for ((k = 0; k < count; k++)); do
    # As pickup_prepare judged it: a card kept adds none of its log's rows,
    # and any other adds each it lacks.
    if [ "${PU_KINDS[$k]}" = kept ]; then
      sql=$sql$(log_import_sql "$name" "${PU_CARDS[$k]}" "${PU_LOGS[$k]}" "$me")$'\n'
    else
      sql=$sql$(log_import_sql "$name" "${PU_CARDS[$k]}" "${PU_LOGS[$k]}" "$me" --lacking)$'\n'
    fi
    # The merge of each slice below that has merged, as the machine it came
    # from recorded it, so that it is no slice below the stack waits on here.
    [ "$stackobj" = 0 ] || [ "${PU_KINDS[$k]}" = approved ] || [ "${PU_KINDS[$k]}" = kept ] ||
      sql=$sql$(stack_merged_sql "$name" "$(jq -c '.stack' <<< "${PU_METAS[$k]}")" "$me")$'\n'
  done
  # A take records the merge of each slice of the stack that has ended on
  # the machine it was taken from, as that machine recorded it, too
  # (pickup_take_cards).
  sql=$sql$PU_ENDED_SQL
  printf '%s\n' "begin immediate;"$'\n'"$sql"'commit;' | store -bail "$STORE" >/dev/null || {
    [ "$stackobj" = 0 ] ||
      die "the stack of $group is held by $me in Linear now, but the hand-offs of its slices could not be added to $STORE, and no tab was opened, and the tasks made for it were removed. Run this again."
    [ "$count" = 1 ] ||
      die "$card is held by $me in Linear now, with ${PU_CARDS[*]:1}, its sub-issues, but their hand-offs could not be added to $STORE, and no tab was opened. Run this again, with: ocnus task pickup $name $card --take"
    die "$card is held by $me in Linear now, but its hand-offs could not be added to $STORE, and no tab was opened${PU_TDIRS[0]:+, and the task made for it was removed}. Run this again."
  }
  # The cards are here now, so a researched or build card's task stays,
  # whatever comes next.
  if [ -n "$UNDO_DIR" ]; then
    UNDO_DIR='' UNDO_DONE=()
    trap - EXIT INT TERM
  fi
  # Each card's Machine label kept above is the card's latest row's now
  # (kept_claim, in linear-kept.sh).
  for ((k = 0; k < count; k++)); do
    kept_claim "$name" "${PU_CARDS[$k]}" "$(kept_last_row "$name" "${PU_CARDS[$k]}")"
  done
  for ((k = 0; k < count; k++)); do
    c=${PU_CARDS[$k]} from=${PU_FROMS[$k]} released=${PU_RELEASED[$k]} kind=${PU_KINDS[$k]}
    # A card kept, which this machine carried past its attachment, stays at
    # its latest row here, with none of the attachment's added
    # (log_import_sql). Its attachment is written again with this machine's
    # log in place of the attachment's (holder_sync, in linear-holder.sh),
    # keeping the from just written, so that the machine it came from sees
    # it taken (holder_took). Its task, where it has one, and its tab are
    # left as they are, and nothing starts it.
    if [ "$kind" = kept ]; then
      IFS=$'\x1f' read -r kstep kstatus knext kat kn <<< "${PU_KEPT[$k]}"
      kept_write "$name" "$c" "$(kept_last_row "$name" "$c")" hold sync
      if [ "$kn" = 1 ]; then rows="the 1 hand-off there that its log lacks, from $from, was"
      else rows="the $kn hand-offs there that its log lacks, from $from, were"
      fi
      say "Kept $c at its latest hand-off here, $kstep $kstatus${knext:+, then $knext}, recorded at $kat: this machine carried it past its attachment in Linear, so $rows not added. No task was made and no tab was opened: it goes on here from that hand-off (see: ocnus task log $name $c)"
      continue
    fi
    say "Picked up $c from $from: its hand-offs are in task log $name $c"
    # A build card's work is in its task here now, so the wip refs go from
    # origin: each one it took its commit from, at that commit (wip_drop), and
    # one a repo whose entry says it has none may have still, as one the
    # handover could not delete (wip_clear). A machine that released the card
    # pushes nothing after its handover, so that one goes whatever it holds.
    # But a card taken, or picked up again here after a pickup stopped part
    # way, has an attachment that may be older than its wip ref, as when the
    # last hand-off on the machine it came from pushed but could not write
    # Linear: that one goes only when the task's branch or the default branch
    # here has its commit. A wip ref moved or deleted by hand since the
    # handover holds no handover of this card's, and is left as it is (keep).
    # The card is held here, so no other machine pushes one again in the
    # meantime. One that cannot be deleted is left, saying so: the work is
    # here either way.
    [ "$kind" = build ] || continue
    for ((j = 0; j < ${#PU_R_OF[@]}; j++)); do
      [ "${PU_R_OF[$j]}" = "$k" ] && [ "${PU_R_KEEP[$j]}" = 0 ] || continue
      pickup_wip "${PU_R_REPOS[$j]}" "${PU_R_NAMES[$j]}" "${PU_BRANCHES[$k]}" "${PU_R_WIPS[$j]}" "${PU_R_HEADS[$j]}" "$released"
    done
  done

  # The slices of the same card that had not started, which the machine the
  # stack came from released with it, as each slice's attachment names that
  # card in unstarted, are held here too (holder_hold_released), at a pickup
  # run again too, and started by no one here now: ocnus's watch here starts
  # each once it is ready, as it would have there, a slice stacked on the
  # slice below it once that slice has passed its review step (stack_starts,
  # in stack.sh).
  if [ "$stackobj" = 1 ]; then
    for ((k = 0; k < count; k++)); do
      parent=$(jq -r '.unstarted.parent // "" | if type == "string" then . else "" end' <<< "${PU_METAS[$k]}" 2>/dev/null) ||
        parent=''
      [[ $parent =~ $CARD_RE ]] && break
      parent=''
    done
    if [ -n "$parent" ]; then
      holder_hold_released "$name" "$parent" "$src"
      [ "${#HOLDER_HELD[@]}" = 0 ] ||
        say "  held      ${HOLDER_HELD[*]}, slices of $parent that had not started, which $src released with the stack: ocnus's watch here starts each once it is ready"
    fi
  fi

  # An approved card in no stack opens no write-up tab. A sliced card's open
  # sub-issues that the machine it came from released with it are held here
  # too (holder_hold_released), and it is they that start: at a pickup run
  # again, too, after one that stopped once it held the card, whose
  # attachment says this machine holds it by then. Then its build phase
  # starts here (pickup_start): each sub-issue held, in order, or the card
  # itself when Linear says it has no open sub-issue. A take, of a card that
  # was never released, has taken with it each open sub-issue the machine it
  # came from approved and had not started, a take run again too
  # (holder_unstarted_subs), and starts each the same way, in order, or the
  # card itself when it has no open sub-issue. With some, the card does not
  # start, and the take names each it left, and how to take it by itself, by
  # who holds it in Linear (pickup_name_subs). When Linear cannot say,
  # task start, or the chain here, starts it, as it does a released card
  # whose sub-issues Linear could not say or none of which was held here.
  if [ "$stackobj" = 0 ] && [ "${PU_KINDS[0]}" = approved ]; then
    from=${PU_FROMS[0]}
    if [ "$taking" = 1 ]; then
      if [ -n "$subswhy" ]; then
        say "  note      $subswhy, so $card was not started here, and none of its sub-issues was taken with it: take each that $from approved and has not started here by itself with: ocnus task pickup $name <sub-issue> --take"
        say "  note      $card is approved and its build phase has not started, so no tab was opened. Start it here with: ocnus task start $name $card. With the chain on, ocnus's watch here starts it once it is ready."
      elif [ "$subsopen" = '[]' ]; then
        pickup_start "$name" "$card"
      else
        for sub in $(jq -r '.[]' <<< "$subsopen"); do
          [[ ! $sub =~ $CARD_RE ]] || subsnamed="${subsnamed:+$subsnamed, }$sub"
        done
        say "  note      $card was not started, since its open sub-issues start in its place: $subsnamed"
        [ "$subsleft" = '[]' ] || pickup_name_subs "$name" "$card" "$from" "$me" "$subsleft"
        if [ "$count" -gt 1 ]; then
          say "  held      ${PU_CARDS[*]:1}, its sub-issues, which $from approved and had not started"
          for ((k = 1; k < count; k++)); do pickup_start "$name" "${PU_CARDS[$k]}" "$card"; done
        fi
      fi
      merges_wake
      return 0
    fi
    HOLDER_HELD=() HOLDER_SUBS='' HOLDER_UNHELD=''
    [ "${PU_RELEASED[0]}" != true ] && [ "${PU_AGAIN[0]}" = 0 ] || holder_hold_released "$name" "$card" "$from"
    if [ "$take" = 0 ] && [ "${#HOLDER_HELD[@]}" != 0 ]; then
      say "  held      ${HOLDER_HELD[*]}, its sub-issues, which $from released with it"
      for sub in "${HOLDER_HELD[@]}"; do pickup_start "$name" "$sub" "$card"; done
    elif [ "$HOLDER_SUBS" = '[]' ] && [ -z "$HOLDER_UNHELD" ]; then
      pickup_start "$name" "$card"
    elif [ "${#HOLDER_HELD[@]}" = 0 ]; then
      say "  note      $card is approved and its build phase has not started, so no tab was opened. Start it here with: ocnus task start $name $card. With the chain on, ocnus's watch here starts it once it is ready."
    else
      for sub in "${HOLDER_HELD[@]}"; do starts="${starts:+$starts, then }ocnus task start $name $sub"; done
      say "  held      ${HOLDER_HELD[*]}, its sub-issues, which $from released with it"
      say "  note      $card is approved and its build phase has not started, so no tab was opened. Start each of its sub-issues here once it is ready: $starts. With the chain on, ocnus's watch here starts each once it is ready."
    fi
    merges_wake
    return 0
  fi

  # A card kept opens no tab and starts nothing: ocnus's watch here goes on
  # with it from its latest row here, as before the pickup.
  if [ "$count" = 1 ] && [ "${PU_KINDS[0]}" = kept ]; then
    merges_wake
    return 0
  fi

  # The tab, as task new opens it, with a fresh agent that carries the card
  # on from its newest hand-off: in the space's folder, a researched card's
  # too, whose research step works in its task by the task's path, or a
  # build card's in its task, in the worktree with one repo, and in the
  # task's folder above them otherwise, named after the task's folder, as
  # task start names it. A slice of a stack whose tab cannot be opened does
  # not keep the tabs of the others from opening.
  sync_links "$dir"
  trust_space "$name"
  for ((k = 0; k < count; k++)); do
    c=${PU_CARDS[$k]} from=${PU_FROMS[$k]} kind=${PU_KINDS[$k]} tdir=${PU_TDIRS[$k]}
    folder=$dir tab=$c n=0 first=''
    # A slice taken with the stack that has not started waits for its start
    # here, as it waited on the machine it came from: no tab.
    if [ "$kind" = approved ]; then
      say "  note      $c is approved and its build phase has not started, so no tab was opened. Start it here with: ocnus task start $name $c. With the chain on, ocnus's watch here starts it once it is ready."
      continue
    fi
    # A slice kept goes on here as it was, in its own tab.
    [ "$kind" != kept ] || continue
    if [ "$kind" = build ]; then
      folder=$tdir tab=${tdir##*/}
      for ((j = 0; j < ${#PU_R_OF[@]}; j++)); do
        [ "${PU_R_OF[$j]}" = "$k" ] || continue
        n=$((n + 1))
        [ -n "$first" ] || first=${PU_R_REPOS[$j]}
      done
      [ "$n" -ne 1 ] || folder=$tdir/${first##*/}
    fi
    if ! open_agent_tab "$name" "$dir" "$folder" "$tab" "$c" '' \
        "$REPO/cli/ocnus" task restart "$name" "$c" "--in-tab=$kind" "--picked-up=$from"; then
      [ "$count" != 1 ] ||
        die "$AGENT_ERROR $c is held by $me now, with its hand-offs here${tdir:+, and its task in $tdir}. To start its agent in a terminal of your own, run there: ocnus task restart $name $c --in-tab=$kind --picked-up=$from"
      say "  note      $AGENT_ERROR $c is held by $me now, with its hand-offs here, and its task in $tdir. To start its agent in a terminal of your own, run there: ocnus task restart $name $c --in-tab=$kind --picked-up=$from"
      failed=$failed${failed:+, }$c
      continue
    fi
    # A worktree takes the trust of its repo's checkout, as in task start.
    if [ "$kind" = build ] && [ "$n" = 1 ]; then
      case $trusted in *" $first "*) ;; *) repo_trust_note "$first"; trusted="$trusted$first " ;; esac
    fi
    if [ "$AGENT_IN_APP" = 1 ]; then
      say "Opened $c's tab in the space for '$name', where a fresh agent carries it on from its newest hand-off"
    else
      say "Opened $c's tab in herdr-core${AGENT_TERMINAL:+, in terminal $AGENT_TERMINAL}, since the Herdr app is not open, where a fresh agent carries it on from its newest hand-off. Opening Herdr shows it as a tab."
      [ -z "$AGENT_TERMINAL" ] || say "  attach    to see it here: hc attach $AGENT_TERMINAL"
    fi
  done
  host_wake
  merges_wake
  [ -z "$failed" ] ||
    die "the stack of $group is picked up, but the tabs of $failed could not be opened, as said above: start each agent as said there."
}

# Delete the wip ref of one repo of a build card picked up, as task_pickup
# says: the repo $1, named $2 in the attachment, on the branch $3, whose
# entry says the handover pushed its commit $5 there when $4 is 1, for a
# card released when $6 is true.
#   pickup_wip <repo> <its name> <branch> <1 when pushed, else 0> <the commit pushed, or ''> <true when released>
pickup_wip() {
  local repo=$1 rname=$2 branch=$3 base=''
  if [ "$4" = 1 ]; then
    if wip_drop "$repo" "$branch" "$5"; then
      say "  $rname: deleted refs/ocnus/wip/$branch on origin, as its commits are on $branch here"
    else
      say "  note      could not delete refs/ocnus/wip/$branch on origin in $rname (git says why above). Its commits are on $branch here, so delete it yourself with: git -C $repo push --no-verify origin :refs/ocnus/wip/$branch"
    fi
  elif [ "$6" = true ]; then
    wip_clear "$repo" "$branch"
    [ -z "$WIP_CLEARED" ] ||
      say "  $rname: deleted refs/ocnus/wip/$branch on origin, which an earlier hand-off left there, as its entry says it has none"
  else
    base=$(base_ref "$repo" 2>/dev/null) || base=''
    wip_clear "$repo" "$branch" "refs/heads/$branch" ${base:+"$base"}
    [ -z "$WIP_CLEARED" ] ||
      say "  $rname: deleted refs/ocnus/wip/$branch on origin, which an earlier hand-off left there, as its entry says it has none"
  fi
}

# The machine a card comes from, as jq on its attachment's metadata, with
# this machine's name as $me: the machine that released it, or that holds
# it, for one another machine holds, as a take takes it, and for one held
# here, by a pickup that stopped part way, the machine it was picked up
# from.
PICKUP_SOURCE='if .released then .machine elif .machine == $me then (.from // .machine) else .machine end'

# The slices of the stack a take of the card $2 takes, from the slices its
# attachment's record names, $4, a JSON list, and their attachments' metadata
# $5, as one JSON object by ID (holder_read_many), for this machine, named
# $3, in the space $1. The machine the stack is taken from wrote each
# slice's record at that slice's last hand-off (holder_sync, in
# linear-holder.sh), so a record may be older than another slice's, and
# name a slice that started after it alone, or one that has left the stack
# since, as once task restack --onto-default took it off. So the stack is
# found as stack_group finds it on that machine, by the links each slice's
# own record holds alone: its rows' slices below, and the slices a repo sits
# on, as stack_group links them too. It is the card given, and
# each slice such a link joins to a slice of it, down or up, in turn. The
# slices to read come from the records of the slices found: those their
# cards and rows name, one more question to Linear each round. A slice that
# has ended there links nothing, as in stack_group, and is not taken, but
# its merge, as that machine recorded it in its log, is recorded here with
# the slices' logs (PU_ENDED_SQL), so that no slice here waits on it as a
# slice below that is open. The card given is kept, for the checks after
# this to refuse it once it has ended. It leaves the slices in
# PU_TAKE_CARDS, as a JSON list, the bottom first, by the slices below and
# the slices sat on that each record's rows name, and slices as high as each
# other in the order of their IDs, and their metadata in PU_TAKE_METAS.
#   pickup_take_cards <space> <card ID, in upper case> <this machine's name> <the slices, as JSON> <their metadata, as JSON>
PU_TAKE_CARDS='[]' PU_TAKE_METAS='{}' PU_ENDED_SQL=''
# The slices the links in the records $m join to the card $c, in .group, as
# a JSON list, and in .named, those slices and what their records name: the
# cards, and the slices below and the slices a repo sits on (base_slice),
# but those the record says have merged, as a slice that merged may have no
# attachment. A slice not yet read is linked
# all the same, so that one with no attachment is refused, not left out.
PU_TAKE_GROUP='def ended: (.status // "") + " " + (.next // "") == "done merged";
  def below($k): .stack | objects | [.merged | arrays | .[] | objects | .card | strings] as $gone
    | .rows | arrays | .[] | objects | (.below, .base_slice) | strings
    | select(. != "" and . != $k and (. as $b | $gone | index($b) | not));
  . as $m
  | [$m | to_entries[] | select(.value | ended | not) | .key as $k | .value | below($k)
      | select(($m[.] // {}) | ended | not) | [$k, .]] as $edges
  | {group: [$c]} | until(.done;
      .group as $g
      | ([$g[], ($edges[] | select(.[0] as $a | $g | index($a)) | .[1]),
          ($edges[] | select(.[1] as $b | $g | index($b)) | .[0])] | unique) as $n
      | {group: $n, done: ($n == ($g | unique))})
  | .group as $g
  | {group: $g, named: ([$g[], ($g[] | . as $k | $m[$k] // empty | select(ended | not)
      | ((.stack | objects | .cards | arrays | .[]), below($k)))]
      | map(strings | select(test($re) and . == ascii_upcase)) | unique)}'
pickup_take_cards() {
  local name=$1 card=$2 me=$3 cards=$4 metas=$5 found='' group='' more='' got='' ended='' e='' row='' part='' sql='' i=0
  while :; do
    found=$(jq -c --arg c "$card" --arg re "$CARD_RE" "$PU_TAKE_GROUP" <<< "$metas" 2>/dev/null) ||
      die "$card's attachment in Linear holds a stack of slices ocnus cannot read. Look at $card in Linear. Nothing was changed."
    more=$(jq -c --argjson asked "$cards" '.named - $asked' <<< "$found")
    [ "$more" != '[]' ] && [ "$i" -lt 50 ] || break
    got=$(holder_read_many "$more")
    metas=$(jq -c --argjson more "$got" '. + $more' <<< "$metas")
    cards=$(jq -c --argjson more "$more" '. + $more' <<< "$cards")
    i=$((i + 1))
  done
  group=$(jq -c '.group' <<< "$found")
  ended=$(jq -c --argjson m "$metas" --arg c "$card" '[.named[] | select(. != $c and
    (($m[.] // {}) | (.status // "") + " " + (.next // "") == "done merged"))]' <<< "$found")
  sql=''
  for e in $(jq -r '.[]' <<< "$ended"); do
    row=$(jq -c --arg c "$e" '.[$c].log | fromjson? | arrays | last // empty' <<< "$metas" 2>/dev/null) || row=''
    [ -n "$row" ] || continue
    part=$(jq -cn --arg c "$e" --argjson row "$row" '{merged: [{card: $c, row: $row}]}')
    if part=$(stack_merged_sql "$name" "$part" "$me"); then sql=$sql$part$'\n'; fi
  done
  PU_ENDED_SQL=$sql
  PU_TAKE_METAS=$metas
  PU_TAKE_CARDS=$(jq -c --argjson m "$metas" '. as $cs
    | ($cs | map({key: ., value: ([$m[.].stack.rows? // [] | arrays | .[] | objects | .below, .base_slice | strings
        | select(. as $b | $cs | index($b))] | unique)}) | from_entries) as $below
    | reduce range(0; $cs | length) as $_ ({};
        . as $d | reduce $cs[] as $c ($d;
          .[$c] = (if ($below[$c] | length) == 0 then 0 else ([$below[$c][] | $d[.] // 0] | max) + 1 end)))
    | to_entries | sort_by([.value, .key]) | map(.key)' <<< "$group")
}

# Take each open slice of the card the slice $4 was sliced from that the
# machine $5 holds from its approval and has not started
# (holder_unstarted_subs, in linear-holder.sh), and that the stack taken has
# not, as task_pickup takes a card approved whose build phase has not
# started, for this machine, named $3, in the space $1, whose folder is
# $2 (pickup_prepare): held here with no task and no tab, for task start, or
# the chain here, to start. Linear is asked which card that is (linear_read),
# and for its slices. When it cannot say, the stack is taken all the same,
# with a note that says how to take each such slice alone.
#   pickup_take_unstarted <space> <the space's folder> <this machine's name> <a slice of the stack> <the machine taken from>
pickup_take_unstarted() {
  local name=$1 dir=$2 me=$3 card=$4 src=$5 read='' parent='' sub='' alone=''
  alone="that $src approved and has not started stay held by $src. Take each here with: ocnus task pickup $name <slice> --take"
  if ! read=$(linear_read "$card" --json 2>&1); then
    say "  note      could not ask Linear which card $card was sliced from: $(first_sentence "$read"). So the slices of that card $alone"
    return 0
  fi
  parent=$(jq -r '.parent.id? // "" | strings' <<< "$read" 2>/dev/null) || parent=''
  [[ $parent =~ $CARD_RE ]] || return 0
  if ! holder_unstarted_subs "$parent" "$src"; then
    say "  note      $HOLDER_WHY, so the slices of $parent $alone"
    return 0
  fi
  for sub in $(jq -r 'keys_unsorted[]' <<< "$HOLDER_UNSTARTED"); do
    case " ${PU_CARDS[*]-} " in *" $sub "*) continue ;; esac
    pickup_prepare "$name" "$dir" "$me" 1 "$sub" "$(jq -c --arg c "$sub" '.[$c]' <<< "$HOLDER_UNSTARTED")" 1
  done
}

# The part of task_pickup for one card, the card given or a slice of its
# stack: read its attachment's metadata, $6, refuse it as the pickup does,
# and make a researched or build card's task again, as below. It runs
# before Linear is written for any of them, so that a slice that stops
# stops the pickup of the stack with nothing held, and removes every task
# made for it so far (task_make). What the steps after it need of the card
# goes on the end of the PU_ lists, one place for each card, and one for
# each repo of its task in PU_R_, with the card's place in PU_R_OF. With 1
# as $7, the card is a slice of a stack handed over whole, whose record its
# attachment carries, which task_pickup has checked. With 1 as $8, it is a
# sub-issue that a take of the card it was sliced from holds here already,
# unstarted, with an empty log, as a take that stopped once it held it
# leaves it (holder_unstarted_subs, in linear-holder.sh): a take run again
# takes it still, though its log here lacks no row of its attachment's.
#   pickup_prepare <space> <the space's folder> <this machine's name> <1 for --take, else 0> <card ID, in upper case> <its attachment's metadata> <1 for a stack handed over, else 0> [<1 for a sub-issue a take holds here, else 0>]
PU_CARDS=() PU_METAS=() PU_FROMS=() PU_RELEASED=() PU_LOGS=() PU_KINDS=() PU_TDIRS=() PU_BRANCHES=() PU_AGAIN=() PU_KEPT=()
PU_R_OF=() PU_R_REPOS=() PU_R_NAMES=() PU_R_WIPS=() PU_R_HEADS=() PU_R_KEEP=()
pickup_prepare() {
  local name=$1 dir=$2 me=$3 take=$4 card=$5 meta=$6 stacked=$7 heldsub=${8:-0} from released took log n
  local kind='' task='' tdir='' repo='' repos=() sep=$'\x1f' wips='[]' branch='' i=0 got=''
  local rname='' rbranch='' rwip='' rhead='' ron='' path='' found='' names=() wipped=() heads=() ons=() gone=() keep=() onany=0 out='' rc=0
  local stack='' astep='' astatus='' anext='' again=0 ahead='' lack=''
  from=$(printf '%s' "$meta" | jq -r '.machine')
  released=$(printf '%s' "$meta" | jq -r '.released')
  took=$(printf '%s' "$meta" | jq -r '.at')
  log=$(printf '%s' "$meta" | jq -r '.log')
  machine_valid "$from" ||
    die "$card's attachment in Linear names no machine ocnus can read. Look at $card in Linear. Nothing was changed."
  [ "$(printf '%s' "$log" | jq -r 'type == "array"' 2>/dev/null)" = true ] ||
    die "$card's attachment in Linear holds no log ocnus can read. Look at $card in Linear. Nothing was changed."
  # Nor is a card that has ended, which no machine goes on with.
  [ "$(printf '%s' "$meta" | jq -r '.status + " " + (.next // "")' 2>/dev/null)" != 'done merged' ] ||
    die "$card has ended: its work has merged, or it was closed, so there is nothing to pick up (see its hand-offs on $from). Nothing was changed."
  # A card this machine carried past the log, as LAB-645 was: it has rows
  # recorded after every row of the log that it lacks (log_ahead, in
  # linear-holder.sh), so it is kept where those rows put it, below. A card
  # the attachment says was taken from here (holder_took) never is, though
  # its log holds none of this machine's rows: what this machine recorded
  # after the take is no part of the card's run.
  ! holder_took "$meta" "$me" || lack=--lacking
  ahead=$(log_ahead "$name" "$card" "$log" "$me" ${lack:+"$lack"}) ||
    die "could not read the hand-offs in $STORE. It may not be ocnus's store. Nothing was changed."
  wips=$(printf '%s' "$meta" | jq -c '.repos // [] | if type == "array" then . else error("not a list") end' 2>/dev/null) ||
    die "$card's attachment in Linear holds repos ocnus cannot read. Look at $card in Linear. Nothing was changed."
  # The card's newest hand-off, as the attachment names it.
  IFS=$sep read -r astep astatus anext <<< "$(printf '%s' "$meta" |
    jq -r '[.step, .status, .next] | map(. // "" | tostring) | join("\u001f")' 2>/dev/null)"
  # A card that comes from another machine, held there or released, is
  # refused as one that machine could not carry whole, as the attachment its
  # last hand-off there wrote says (holder_sync, in linear-holder.sh). One
  # this machine holds is left to the checks below.
  if [ "$released" = true ] || [ "$from" != "$me" ]; then
    # A slice in a stack of slices whose stack task_pickup does not take
    # whole: one the machine holds, without --take, or one whose attachment
    # says it is in a stack in words alone, as an ocnus from before LAB-538
    # wrote it at each hand-off, from which this machine could not rebuild
    # the stack, so neither its watch nor task stack here would know of it.
    if [ "$stacked" = 0 ]; then
      stack=$(printf '%s' "$meta" | jq -r '.stack // "" | if type == "string" then . else tojson end' 2>/dev/null) || stack=''
      case $stack in
        '') ;;
        '{'*)
          stack=$(stack_ids_said "$(jq -c --arg c "$card" '.stack.cards // [] | if type == "array" then . else [] end
            | map(strings | select(. != $c))' <<< "$meta" 2>/dev/null)")
          die "$card is in a stack of slices on $from${stack:+, with $stack}, as its last hand-off there wrote in Linear at $took, and a stack goes to another machine whole. Hand the stack over on $from with: ocnus task handover <space> $card, which hands over every slice of it. Or, should $from be lost, take the whole stack here with: ocnus task pickup $name $card --take. $card stays on $from. Nothing was changed."
          ;;
        *)
          die "$card is in a stack of slices on $from, as its last hand-off there wrote in Linear at $took: $stack But that hand-off carries no record of the stack, as $from's ocnus wrote none, so the stack cannot be rebuilt here from it, and neither ocnus's watch nor task stack here would know of it. Update ocnus on $from and record a hand-off there, or hand the stack over there with: ocnus task handover <space> $card, which hands over every slice of it. $card stays on $from. Nothing was changed."
          ;;
      esac
    fi
    # A card in its build phase whose attachment names none of its task's
    # repos, as when no hand-off there could push its commits, has nothing
    # its task could be made from here, and is no write-up card. A card
    # approved whose build phase has not started (approved_unstarted) has no
    # task yet, and is held here with no tab, below, as is a card kept,
    # which has its task here already.
    if [ -z "$ahead" ] && [ "$wips" = '[]' ] && [ -n "$astep" ] && ! write_up_step "$astep" &&
        ! approved_unstarted "$astep" "$astatus" "$anext"; then
      die "$card is in its build phase, at $astep $astatus${anext:+, then $anext}, but its attachment in Linear names none of its task's repos: its commits never reached origin, since no hand-off on $from could push them there (each hand-off's note on $from says why), so its task cannot be made here. $card stays on $from: once $from is back, hand it over there with: ocnus task handover <space> $card. Nothing was changed."
    fi
  fi
  if [ "$released" != true ] && [ "$from" != "$me" ]; then
    [ "$take" = 1 ] ||
      die "$card is held by $from, which has not released it: Linear has it as $from wrote it at $took. Hand it over there first, with: ocnus task handover <space> $card. Or, should $from be lost, take it from there with: ocnus task pickup $name $card --take. Nothing was changed."
    # Taken from a machine that never released it: its attachment holds the
    # log as of that machine's last hand-off, and its wip refs the commits
    # pushed then, so what came after either stays there.
    say "Taking $card from $from, which holds it and has not released it: what $from recorded of it after its last hand-off, at $took, and any commits of it that $from had not pushed by then, stay on $from"
  elif [ "$released" != true ]; then
    # This machine holds it: a pickup here stopped part way, or it is done.
    again=1
    n=$(log_missing "$name" "$card" "$log" "$me" ${lack:+"$lack"}) ||
      die "could not read the hand-offs in $STORE. It may not be ocnus's store. Nothing was changed."
    [ "$n" != 0 ] || [ -n "$ahead" ] || [ "$heldsub" = 1 ] || handed_over "$name" "$card" ||
      die "this machine holds $card already, and its log here has every hand-off its attachment has, so there is nothing to pick up. Go on with it here (see: ocnus task log $name $card). Nothing was changed."
    # The machine it came from, as the pickup that stopped wrote it.
    from=$(printf '%s' "$meta" | jq -r '.from // .machine')
    machine_valid "$from" || from=$me
  fi

  # A card this machine carried past the log is kept: it has its task here,
  # where it has one, and its agent, so no task is made and no tab opens,
  # and none of the log's rows is added, so that it stays where this
  # machine's rows put it (task_pickup). PU_KEPT says where that is.
  # Else a card approved whose build phase has not started (approved_unstarted),
  # as one taken from a machine that is lost once it approved it, has no
  # task to make and no agent to start: it is held here with its hand-offs,
  # and no tab opens. Picked up alone, or taken with the card it was sliced
  # from, task_pickup starts it with task start (pickup_start), as task start
  # starts any card this machine holds, a researched card among them, whose
  # research task went at the approval; taken with a stack, task start, or
  # the chain here, starts it.
  # Its log may be empty, as the approval leaves a sub-issue's
  # (holder_approve, in linear-holder.sh).
  # Else a card in its build phase, whose attachment names the repos of its
  # task, as its handover wrote them: a write-up or researched card's names
  # none. Else a researched card, whose latest start, the new row task new
  # recorded, names research next, until its approval, breakdown done with
  # start next, as close_kind reads it once the log is here, since a build
  # card's latest start names define or quick. A researched card approved
  # is never given a research task again, which would stop task start at
  # the name it makes the card's task under.
  if [ -n "$ahead" ]; then
    kind=kept
  elif approved_unstarted "$astep" "$astatus" "$anext"; then
    kind=approved
  elif [ "$wips" != '[]' ]; then
    kind=build
  else
    kind=$(printf '%s' "$log" | jq -r '([to_entries[] | select(.value.step == "new")] | last) as $n
      | if $n == null then ""
        elif any(.[$n.key + 1:][]; .step == "breakdown" and .status == "done" and .next == "start") then "approved"
        else $n.value.next // "" end' 2>/dev/null) || kind=''
    [ "$kind" = research ] || kind=write-up
  fi
  # A build card's task is made again on its branch, as task start makes it,
  # with each repo's worktree at the commit its handover pushed to
  # refs/ocnus/wip/<branch>, or at its default branch where it pushed none.
  # A repo whose branch origin has, onOrigin in the attachment, as once the
  # card waits on its merge, starts from origin's branch, or from the commit
  # pushed on top of it, and its branch tracks origin's. All of it is
  # checked, and the commits fetched, before anything is made, and the task
  # is made before the card is held, as a researched card's is.
  if [ "$kind" = build ]; then
    while IFS=$sep read -r rname rbranch rwip rhead ron; do
      case $rname in
        '' | . | .. | */*) die "$card's attachment in Linear names a repo ocnus cannot read, '$rname'. Look at $card in Linear. Nothing was changed." ;;
      esac
      case " ${names[*]-} " in *" $rname "*)
        die "$card's attachment in Linear names the repo $rname twice. Look at $card in Linear. Nothing was changed." ;;
      esac
      valid_branch "$rbranch" ||
        die "$card's attachment in Linear names a branch ocnus cannot read, '$rbranch', for $rname. Look at $card in Linear. Nothing was changed."
      [ -z "$branch" ] || [ "$rbranch" = "$branch" ] ||
        die "$card's attachment in Linear names two branches, $branch and $rbranch, where a task has one. Look at $card in Linear. Nothing was changed."
      branch=$rbranch
      if { [ "$rwip" = 1 ] || [ "$ron" = 1 ]; } && ! [[ $rhead =~ $HANDOVER_COMMIT_RE ]]; then
        die "$card's attachment in Linear names no commit ocnus can read for $rname. Look at $card in Linear. Nothing was changed."
      fi
      found=''
      while IFS= read -r path; do
        [ "${path##*/}" != "$rname" ] || { found=$path; break; }
      done < <(space_repos "$dir")
      [ -n "$found" ] ||
        die "$card's work is in the repo $rname, and the space '$name' here has no repo $rname. Add it to the space with: ocnus space add $name <its folder>, then run this again. Nothing was changed."
      is_repo "$found" || die "$found is missing or is not a git repo (see: ocnus status). Nothing was changed."
      names+=("$rname") repos+=("$found") wipped+=("$rwip") heads+=("$rhead") ons+=("$ron")
      [ "$ron" != 1 ] || onany=1
    done < <(printf '%s' "$wips" | jq -r '.[] | [(.repo // "" | tostring), (.branch // "" | tostring),
      (if .wip == true then "1" else "0" end), (.head // "" | tostring),
      (if .onOrigin == true then "1" else "0" end)] | join("\u001f")' 2>/dev/null)
    [ "${#repos[@]}" = "$(printf '%s' "$wips" | jq length)" ] ||
      die "$card's attachment in Linear holds repos ocnus cannot read. Look at $card in Linear. Nothing was changed."
    task_folders "$dir" "$card" any
    [ "${#TASK_FOLDERS[@]}" = 0 ] ||
      die "$card has a task here already, at ${TASK_FOLDERS[0]}, and a card picked up in its build phase gets its task made again, from its work on origin. Look at what is there, then remove it yourself, and run this again. Nothing was changed."
    task=$(task_name "$branch")
    tdir=$dir/tasks/$task
    # Fetches each repo, then stops at a branch of the card's name here,
    # which task_make's undo would delete, and on origin in a repo whose
    # entry has no onOrigin, where the card's branch was never pushed. In a
    # repo whose entry has onOrigin, origin's branch is the card's own, and
    # it is fetched by its name. What happened to it on GitHub since the
    # handover never stops the pickup, since no machine could take the card
    # then, and no watch would record its merge: only a repo whose origin
    # cannot be asked does, which a pickup run again gets past.
    task_bases '' "${repos[@]}"
    for ((i = 0; i < ${#repos[@]}; i++)); do
      gone[$i]=0 keep[$i]=0
      ! resolves "${repos[$i]}" "refs/heads/$branch" || die "branch '$branch' already exists in ${names[$i]}"
      if [ "${ons[$i]}" != 1 ]; then
        ! resolves "${repos[$i]}" "refs/remotes/origin/$branch" || die "branch '$branch' already exists in ${names[$i]}"
        continue
      fi
      out=$(git -C "${repos[$i]}" ls-remote origin "refs/heads/$branch" 2>&1) ||
        die "could not ask origin in ${names[$i]} whether it still has $card's branch $branch: $out. Nothing was changed: run this again."
      if [ -z "$(awk -v ref="refs/heads/$branch" '$2 == ref { print $1; exit }' <<< "$out")" ]; then
        gone[$i]=1
        continue
      fi
      git -C "${repos[$i]}" fetch -q origin "+refs/heads/$branch:refs/remotes/origin/$branch" ||
        die "could not fetch $card's branch $branch in ${names[$i]} from origin (git says why above). Nothing was changed: run this again."
    done
    # Each repo's base: the commit pushed to the wip ref, where there is
    # one; else, where origin has the card's branch, that branch; else, where
    # GitHub deleted it, as once its pull request merged, the commit the
    # handover found there, fetched by its hash, which origin still has in
    # its default branch once the pull request merged, or in the pull
    # request's own ref; else the default branch, which task_bases found.
    for ((i = 0; i < ${#repos[@]}; i++)); do
      if [ "${wipped[$i]}" = 1 ]; then
        got='' rc=0
        if git -C "${repos[$i]}" fetch -q origin "refs/ocnus/wip/$branch" 2>/dev/null; then
          got=$(git -C "${repos[$i]}" rev-parse -q --verify 'FETCH_HEAD^{commit}') || got=''
        else
          # A wip ref origin no longer has is one deleted by hand; any other
          # failure is origin's, which a pickup run again gets past.
          git -C "${repos[$i]}" ls-remote --exit-code origin "refs/ocnus/wip/$branch" >/dev/null || rc=$?
          [ "$rc" = 2 ] ||
            die "could not fetch $card's work in ${names[$i]} from refs/ocnus/wip/$branch on origin (git says why above). Nothing was changed: run this again."
        fi
        # A wip ref moved or deleted by hand since the handover would leave
        # the card where no machine could take it, so the commit handed over
        # is taken from wherever origin still has it, by its hash, and the
        # ref, which holds no handover of this card's now, is left alone.
        # Where origin has it nowhere, the machine it came from may have it
        # still, and the pickup stops, saying how to push it back.
        if [ "$got" != "${heads[$i]}" ]; then
          resolves "${repos[$i]}" "${heads[$i]}" ||
            { git -C "${repos[$i]}" fetch -q origin "${heads[$i]}" 2>/dev/null && resolves "${repos[$i]}" "${heads[$i]}"; } ||
            die "origin's refs/ocnus/wip/$branch in ${names[$i]} is not at the commit $from pushed, ${heads[$i]}, but at ${got:-no commit}, and origin has that commit nowhere else, so $card's work there is not on origin. On $from, its repo may have it still: push it back there with git push --no-verify origin ${heads[$i]}:refs/ocnus/wip/$branch, then run this again. Nothing was changed."
          say "  note      ${names[$i]}: origin's refs/ocnus/wip/$branch is at ${got:-no commit}, not at the commit $from pushed, ${heads[$i]}, which origin still has elsewhere: $branch here starts from it, and the wip ref is left as it is"
          got=${heads[$i]} keep[$i]=1
        fi
        TASK_BASES[$i]=$got
        # The commits pushed go on top of origin's branch. Where it has moved
        # since, as once its pull request was brought up to date on GitHub,
        # the branch here starts from them all the same and tracks origin's,
        # and git pull brings origin's in.
        if [ "${ons[$i]}" = 1 ] && [ "${gone[$i]}" = 0 ] &&
            ! git -C "${repos[$i]}" merge-base --is-ancestor "refs/remotes/origin/$branch" "$got" 2>/dev/null; then
          say "  note      ${names[$i]}: origin's $branch has commits that the commit $from pushed does not have, as once its pull request was brought up to date on GitHub: $branch here starts from $from's commit and tracks origin's, and git pull brings them in"
        fi
      elif [ "${ons[$i]}" = 1 ] && [ "${gone[$i]}" = 0 ]; then
        TASK_BASES[$i]=origin/$branch
      elif [ "${ons[$i]}" = 1 ]; then
        if resolves "${repos[$i]}" "${heads[$i]}" ||
            { git -C "${repos[$i]}" fetch -q origin "${heads[$i]}" 2>/dev/null && resolves "${repos[$i]}" "${heads[$i]}"; }; then
          TASK_BASES[$i]=${heads[$i]}
        else
          say "  note      ${names[$i]}: origin has neither $branch nor $from's commit of it, ${heads[$i]}, so its worktree starts from ${TASK_BASES[$i]}, without $card's commits: its pull request on GitHub, or $from's repo, may have them still"
        fi
      fi
      [ "${gone[$i]}" = 0 ] ||
        say "  note      ${names[$i]}: origin no longer has $branch, as once its pull request has merged and GitHub deleted the branch, so $branch here tracks nothing, and ocnus's watch here records the merge once GitHub says it has merged"
    done
    # Until the card's hand-offs are here, any failure removes the task and
    # its branch again (task_make), and the work stays on origin.
    if [ "$onany" = 1 ]; then
      say "Making task '$task' for $card on branch $branch, in $tdir, from its branch on origin and the commits $from pushed"
    else
      say "Making task '$task' for $card on branch $branch, in $tdir, with the commits $from pushed"
    fi
    task_make "$tdir" "$branch" "${repos[@]}"
    # task_make makes each branch with no upstream, as task start does. One
    # origin has tracks it, as the pr step's push would have set it.
    for ((i = 0; i < ${#repos[@]}; i++)); do
      [ "${ons[$i]}" = 1 ] && [ "${gone[$i]}" = 0 ] || continue
      git -C "${repos[$i]}" branch -q --set-upstream-to="origin/$branch" "$branch" ||
        die "could not set $branch in ${names[$i]} to track origin/$branch (git says why above); the task was not made"
      say "  upstream  ${names[$i]}: $branch tracks origin/$branch"
    done
  elif [ "$kind" = research ]; then
    # Its task is checked, and its repos fetched, before anything is made, as
    # task new does it: anything at one of the card's names in the space's
    # tasks is in its way (task_folders' any rule, in finish.sh), and the
    # task is named after the card and its title in Linear.
    task_folders "$dir" "$card" any
    [ "${#TASK_FOLDERS[@]}" = 0 ] ||
      die "$card has a task here already, at ${TASK_FOLDERS[0]}, and a researched card picked up gets a new research task, made from the default branches. Look at what is there, then remove it yourself (see guide/tasks/research-cards.md), and run this again. Nothing was changed."
    while IFS= read -r repo; do repos+=("$repo"); done < <(space_repos "$dir")
    for repo in ${repos[@]+"${repos[@]}"}; do
      is_repo "$repo" || die "$repo is missing or is not a git repo (see: ocnus status). Nothing was changed."
    done
    check_card "$card"
    [ -z "$CARD_UNREAD" ] || say "  note      could not read $card's title in Linear ($CARD_UNREAD), so its task is named after its ID alone"
    task=$(task_slug "$card" "$CARD_TITLE")
    tdir=$dir/tasks/$task
    task_bases '' ${repos[@]+"${repos[@]}"}
    # Made before the card is held, so that each check the making does comes
    # before Linear is written. Until the card's hand-offs are here, any
    # failure removes the task again (task_make), as when another machine
    # holds the card after all.
    say "Making task '$task' for $card in $tdir, on no branch, from the default branches: nothing of its task on $from comes with it"
    task_make "$tdir" '' ${repos[@]+"${repos[@]}"}
  fi

  # What the steps after this one need of the card.
  PU_CARDS+=("$card") PU_METAS+=("$meta") PU_FROMS+=("$from") PU_RELEASED+=("$released") PU_LOGS+=("$log")
  PU_KINDS+=("$kind") PU_TDIRS+=("$tdir") PU_BRANCHES+=("$branch") PU_AGAIN+=("$again") PU_KEPT+=("$ahead")
  for ((i = 0; i < ${#repos[@]}; i++)); do
    PU_R_OF+=("$((${#PU_CARDS[@]} - 1))") PU_R_REPOS+=("${repos[$i]}")
    if [ "$kind" = build ]; then
      PU_R_NAMES+=("${names[$i]}") PU_R_WIPS+=("${wipped[$i]}") PU_R_HEADS+=("${heads[$i]}") PU_R_KEEP+=("${keep[$i]}")
    else
      PU_R_NAMES+=("${repos[$i]##*/}") PU_R_WIPS+=(0) PU_R_HEADS+=('') PU_R_KEEP+=(1)
    fi
  done
}
