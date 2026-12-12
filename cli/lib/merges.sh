# ocnus's watch on the merges: the one watch on the pull requests of
# every card that waits on its merge. Sourced by cli/ocnus.
#
# Once a card's pull requests are open, its agent hands off pr needs-human
# and runs no watch of its own (sdlc-pr). ocnus's watch sees what happens
# to them instead, whatever the agent is doing: one terminal in herdr-core,
# named ocnus-merges, running `ocnus task merges`. Like the host
# recorder (host.sh) and `task close` (close.sh), its terminal has no labels,
# so the Herdr app does not show it and the recorder does not count it as an
# agent; no parent, so it outlives the tab that woke it; and --rm, so it is
# gone once it ends. A launchd agent brings it back after a restart (see
# merges_launchd, below), since herdr-core cannot: --keep puts a shell in
# place of a lost program and never runs the command again, and herdr-core
# runs nothing as it starts.
#
# Each pass reads the store for every card, in every space, whose latest
# hand-off is pr needs-human, however long ago: its pull requests wait on the
# human; or pr checking, which the pr step records once its pull requests are
# open, in place of the merge question: they wait on their checks. It asks GitHub about the pull requests of all of them at once, in
# one call (forge_pulls, in forge.sh), however many cards wait, in however
# many spaces and repos, rather than once for each worktree of each card.
# Then it takes each card in turn, with what that call saw of its own. It
# leaves a card alone while:
#   - a pull request is open, or GitHub could not be asked about one: the
#     next pass looks again, and this watch records nothing and pushes
#     nothing;
#   - every pull request has merged, but its agent is busy, working, blocked
#     or with an error, or runs a program that reports no status, so what it
#     does is not known (card_seen). The next pass looks again. An agent hc
#     says is working whose turn has ended since its question, as its turn
#     file says (turn_over, in turns.sh), is idle, not working: a background
#     shell its session started keeps Claude Code saying working after its
#     turn, and would leave the card for as long as it runs. The card's own
#     Claude Code that reports no status is idle once its turn hooks say it
#     is at rest (turn_rest, in turns.sh), as card_seen and close_doing read
#     it, so its merge is recorded and its task finished.
# A pull request closed without merging, or in conflict with its default
# branch, wakes the card's agent (merge_wake_agent). An agent idle in the
# task's tab is told what was seen, and to bring it up to date or to ask the
# human whether to stop. A parked card, whose tab is closed or holds only its
# shell, with a session that can be continued (card_parked, in resume.sh),
# is resumed with that message, with the Herdr app open or closed, its tab
# opened again without Herdr showing it. Another whose agent has exited, with
# the tab's own shell in the foreground, is started again with `task build
# --continue` and that message. The agent then brings the pull request up to
# date, or asks the human about the closed one, as sdlc-pr says; this watch
# records and pushes nothing for it. A busy agent, or a closed tab with no
# session to resume, is not woken: the next pass looks again. When every pull
# request has merged, a parked card is not resumed: its merge is recorded and
# its task finished, as below. It wakes the agent once for each closed or
# conflicting pull request, which it notes in the card's .woke file, and never
# for one the agent has recorded itself and is asking the human about.
# After them, an open pull request whose checks failed, once none of them
# runs (forge_pulls's checks file), wakes the agent the same way, told to
# read the failed job, then fix it or tell the human, as sdlc-pr says. It
# wakes it once for each failure, noted with the commit at the pull
# request's head, so that a check that fails on a later commit wakes it
# again, and never once the agent has recorded that it saw it. A pass that
# wakes it so does no more for the card.
# A card at pr checking is asked about once every check on each of its open
# pull requests has passed, on its newest commit, and none is behind its
# default branch: the watch records the merge question sdlc-pr's section 5
# gives, pr needs-human, with the summary of the pr checking, while the agent
# is not at work in the tab (merges_ask), and an answer to it resumes the
# parked session. While a check runs, nothing is asked; a check that failed
# wakes the agent as above. An open one that shows no check on its newest
# commit for MERGES_NO_CHECKS seconds, 3 minutes, is taken for one in a repo
# whose pull requests run no checks: once every other has passed, the agent
# is woken once, to say in its description that the whole suite was not run
# on its work, then to ask the human to merge (merges_bare_wake). When each
# was first seen with no check is kept in merges/<space>/<card>.bare. For a
# slice on the open branch of the slice below, the question or the wake is
# held till the end of the pass, in merges/<space>/<card>.held, and taken up
# only if the stack pass's follow has left each of its branches at the
# commit its checks passed on (merges_held).
# Else, a pull request that GitHub says is behind its default branch, as
# where the default branch takes one only once it is up to date with it, is
# brought up to date by a merge GitHub makes, and the task's worktree takes
# that merge (behind_pass, in behind.sh): no human acts, no agent is woken
# and no test runs here. A merge question the card waits on is withdrawn
# then, as pr checking with its summary, and asked again once the checks
# have passed on the update (behind_recheck). That waits while the agent is at work, or the
# worktree has changes not committed, and is left to the stack pass for a
# stacked slice's pull request into the slice below's branch and one in a
# stack on GitHub. One GitHub refuses to update is left as it is, and `task
# log` says why.
# When every pull request has merged and the agent is not running, with its
# tab closed or its own shell in the foreground, or idle, its turn over, the
# watch records the merge (merge_record): the human's answer, then pr done
# with merged next, and the card moves to Done in Linear. Then it finishes the
# task (merge_finish): an idle agent is ended with /exit, as `task close` ends
# one, never killed, and what its session left running is stopped once it has
# exited, then `task finish` removes the task and closes its tab. A task that
# `task finish` refuses, as one that would lose work, or whose agent does not
# exit, is left as it is, with what is in the way on the merged row's flags,
# so that `task log` shows it. There is no later try: the card no longer
# waits, so the human finishes that task. No agent records the merge or runs
# `task finish` (sdlc-pr). A merge the watch never sees, as of a card it
# leaves alone since Linear says another machine holds it, the human records
# with `task merged` (task_merged, below), made of the same pieces.
#
# Then it runs the chain (merge_chain, in chain.sh): it starts each card the
# merged card was blocking that is ready, and adds each card started, and
# each one left with why, to the merged row's flags.
#
# In a space with auto merge on (automerge.sh), a card whose pull requests
# are every one open and ready to merge is merged by the watch itself
# (automerge_card), once each has at least one check on its newest commit,
# every one passed, goes into its repo's default branch, and the forge would
# merge it as it stands, while the question the card waits on is the merge,
# its agent is not at work in its tab and, for a stacked slice, once the
# merge below is recorded. It names each pull request it merged in
# merges/<space>/<card>.auto, and the next pass records the merge as merged
# by ocnus. A card half merged, as when its next merge failed, the forge
# took a merge but had not finished it, as in a merge queue, or the human
# merged one, is merged the rest of the way once the rest are ready
# (automerge_rest).
#
# With stacking on (stack.sh), a pass also runs the stack pass. Before the
# cards that wait, it starts the slice above each card past its review step
# that it has not asked Linear about yet (stack_starts), and the watch runs
# while one is due (stack_due). In each card's turn, a stacked card whose
# slice below has merged is the stack pass's (stack_move): it moves its pull
# requests onto the default branch, or wakes its agent to, and they are
# looked at again at the next pass; one in a stack on GitHub, GitHub moves,
# and the stack pass takes its branch as GitHub rebased it. A conflict GitHub
# shows for a stacked card still on the slice below's branch is the stack
# pass's too, so its turn wakes no agent for it, and the stack pass links its
# open pull requests into a stack on GitHub with the ones below them, where
# the repo lets it (stack_link). So is the bottom slice of a stack on GitHub
# once the default branch has moved ahead of it: the stack pass brings it up
# to date with the default branch by a rebase. After the cards' turns, the stack pass brings each stacked
# slice onto a change pushed to the slice below's branch (stack_follow), and
# the watch runs while a stack is open (stack_open), whether or not a card
# waits on its merge.
# The pass's one call to GitHub also asks about the branch below each card
# whose stack is open, and the branches below that one (stack_asks), so that
# after the cards' turns the stack pass wakes the agent of each slice above a
# pull request closed without merging, whose branch stays as it is: it stops
# and asks the human whether to rebuild its slice or to cancel it
# (stack_closed). Then it wakes, or resumes, the agent of each slice whose
# pr step waits for the pull request of the slice below to open, as pr
# waiting, once that one is open, or once the merge below is recorded, to run
# its pr step from the top, or once the slice below has failed or has no
# task on this machine, so that it may never open, to ask the human what to
# do (stack_waits). The watch runs on until each such
# wait has woken its agent (stack_waits_left), though no stack is open any
# more once the merge below is recorded.
# A pull request merged into another branch
# than its default branch counts as merged only once its head is in the
# default branch (forge_pulls, in forge.sh). A pass also runs the chain's
# catch-up, `task ready` for every space that has a Linear team, once the
# last one is READY_EVERY seconds old, half an hour, whether or not a card
# waits on its merge (ready_due, ready_pass): it starts the ready cards that
# no merge started.
#
# A merge is recorded once. The watch's two rows go in one transaction, and
# only while the card's latest row is still pr needs-human or pr checking, so an answer the
# agent recorded first keeps the card from being recorded until it asks
# again. Once the merge is recorded, `task handoff` refuses any block for the
# card (handoff.sh), so an agent that tries to record one after it records
# nothing.
#
# A pass also retries each card's agent that hit an API error waiting can
# fix, such as a server error or a rate limit, typing continue into its tab
# 1, 5 and 15 minutes after its latest error, 3 retries in all, with the
# Herdr app open or closed (retry_pass, in retry.sh), and the watch runs on
# while a retry is left (retry_left). Then it recovers each card's agent
# that looks hung, pressing Esc in its tab, then typing continue, 1, 5 and
# 15 minutes after it is counted as hung, on the same count of 3
# (hang_pass), and the watch runs on while a try is left (hang_left). Then
# it makes each write Linear refused that is kept and due, in the order they
# were kept (kept_pass, in linear-kept.sh), and the watch runs on while one
# is kept (kept_left).
#
# After a pass it sleeps MERGES_PAUSE, a minute, or only until the next
# retry, try or kept write when that comes sooner (merges_pause), then runs
# itself again with exec, so that each pass runs the code the machine has
# then, even after `ocnus update`. It exits once no card waits, no stack is
# open, no wait for the pull request below is left to wake, no retry or try
# is left and no write is kept, having run a catch-up that was due. --once
# makes one pass.
#
# `task handoff` wakes it once it has recorded a pr needs-human, a pr
# checking or a pr waiting, or with stacking on a review done with next: pr, and `task
# new`, `task start` and `task build` wake it next to the host recorder, as
# `ocnus update` does, for the cards that were waiting before (merges_wake).
# The launchd agent that install and update write wakes it every minute too,
# with `task merges --wake`, so it is back within a minute of herdr-core
# starting after a restart, however herdr-core was started, and one that died
# comes back the same way. With no card waiting, a wake starts it only for a
# catch-up that is due, a stacked start that is due, a stack that is open,
# a retry that is left, a try for a hung agent that is or a write that is
# kept, and it ends once none is left. A wake never starts
# herdr-core, and hc lets one live terminal hold a name, so there is never
# more than one watch.
#
# What it saw is left for `task log`, which says when nothing can see a
# card's pull requests, and counts the card as ready to merge once every one
# of them is open and ready (merges_seen, read by card_agent in agents.sh),
# and for `ocnus status`, which says whether the watch runs (merges_status).
# As a pass begins it writes the time to merges/.alive, and after each card's
# turn it writes merges/<space>/<card>: on one line, the time, then what it
# saw (merges_saw). What it asked of GitHub to bring a pull request up to
# date it keeps in merges/<space>/<card>.update (behind.sh). A card's turn also keeps the pull requests it saw in
# merges/<space>/<card>.pulls, a line each, its state then its URL, for `task
# asks`, which lists the open ones with the card's question (asks.sh), and
# in merges/<space>/<card>.checks, those of the open ones whose checks still
# run or have failed, a line each, running or failed then its URL, which
# `task asks` marks them with; with none, the file goes. A card the watch
# merged itself has merges/<space>/<card>.auto, naming each pull request it
# merged, a line each, for merge_record. A card a pass left out since
# another machine holds it in Linear has merges/<space>/<card>.holder: on one
# line, the time, then why, naming that machine and the commands to go on,
# task merged among them (holder_watch, in linear-holder.sh), which `task
# log` and `status` say in place of a watch not running; it stays while the
# card waits on its merge, and goes once a pass watches it again. A pass
# that could ask GitHub about none of them leaves the .pulls and .checks
# files as the last pass that could wrote them. A pass whose call to GitHub failed as a whole writes
# merges/.gh: the time, sign-in when gh needs signing in or else failed, then
# gh's words, and, on a second line, the command that signs the forge's tool
# in, when it is not FORGE_LOGIN, as for a GitLab of your own (forge_pulls).
# A pass whose call worked, or that asked GitHub nothing, removes it. All of them go once no card waits, as the watch ends then. They are
# files, not rows in the store, and `task log` and `status` read them afresh
# each time. merges/.ready holds when the last catch-up began, and stays
# whatever waits. .alive, .gh and .ready start with a dot, so that none is
# ever a space's folder.

MERGES_TERMINAL=ocnus-merges
MERGES_USAGE='usage: ocnus task merges [--once | --wake]'
# The human's answer that the watch records once every pull request of a
# card has merged: the merge is theirs. It names the forge (forge.sh), as
# the sdlc-pr skill names it, merged on <forge>, by the name `ocnus pr check`
# prints on its forge line: merged on GitHub, or merged on GitLab.
#   merges_answer
merges_answer() { printf "merged on %s, seen by ocnus's watch" "$FORGE_NAME"; }
# How long to sleep after a pass before the next, in seconds: a minute,
# however long the pull requests have been open, so that a merge is seen
# within a minute of it. The launchd agent wakes the watch as often. That is
# 60 calls to GitHub an hour, however many cards wait, far under the 5,000
# it allows.
MERGES_PAUSE=60

# Every card, in every space, whose latest hand-off is pr needs-human, or pr
# checking, whose pull requests wait on their checks: its space, the unit
# separator, then the card, a line each, by space. Nothing when there is no
# store.
merges_waiting() {
  [ -e "$STORE" ] || return 0
  store -separator $'\x1f' "$STORE" "select space, card from (
      select id, space, card, step, status,
        row_number() over (partition by space, card order by id desc) as nth
      from handoffs)
    where nth = 1 and step = 'pr' and status in ('needs-human', 'checking') order by space, id;"
}

# The worktrees of a card's task, as `task finish` finds them, each on its
# branch, as TASK_WTS and TASK_BRANCHES, in the same order, for the one call
# to GitHub. It fails with the reason in TASK_WHY, rather than exiting, so
# that a pass passes over a task it cannot watch and goes on.
#   task_worktrees <the space's folder> <the task's folder> <card>
TASK_WTS=() TASK_BRANCHES=() TASK_WHY=''
task_worktrees() {
  local dir=$1 tdir=$2 card=$3 f branch
  TASK_WTS=() TASK_BRANCHES=() TASK_WHY=''
  for f in "$tdir"/*; do
    [ -f "$f/.git" ] && [ ! -L "$f" ] || continue
    if ! branch=$(git -C "$f" symbolic-ref -q --short HEAD 2>/dev/null); then
      TASK_WHY="the worktree ${f#"$dir"/} is not on a branch, so it has no $FORGE_PULL to watch."
      return 1
    fi
    TASK_WTS+=("$f") TASK_BRANCHES+=("$branch")
  done
  [ "${#TASK_WTS[@]}" -gt 0 ] || {
    TASK_WHY="$card's task, ${tdir#"$dir"/}, has no worktrees, so it has no $FORGE_PULL to watch."
    return 1
  }
}

# Start ocnus's watch on the merges while a card waits on its merge, once
# its catch-up is due (ready_due), while a stacked start is due
# (stack_due, in stack.sh), while a stack is open (stack_open), while a
# retry of an agent that hit an error is left (retry_left, in retry.sh), or
# while a try for an agent that looks hung is left (hang_left), or while a
# write Linear refused is kept (kept_left, in linear-kept.sh), unless it runs
# already. Nothing waits
# on it: it starts in the background,
# and a wake that fails, as a second one does since the name is taken, is
# ignored. It never starts herdr-core: with herdr-core not running, nothing is
# woken. The watch gets the PATH of what woke it, which found gh, since
# herdr-core may start it with a PATH that has none, and the same
# OCNUS_HOME, so that it reads the same store.
merges_wake() {
  have_hc && have_sqlite || return 0
  [ -n "$(merges_waiting 2>/dev/null)" ] || ready_due || stack_due || stack_open || stack_waits_left || retry_left || hang_left ||
    kept_left || return 0
  hc_cmd server status --json >/dev/null 2>&1 || return 0
  local env=(PATH="$PATH")
  [ -z "${OCNUS_HOME:-}" ] || env+=(OCNUS_HOME="$OCNUS_HOME")
  hc_cmd run --bg --no-parent --rm --name "$MERGES_TERMINAL" --cwd "$ENT_HOME" \
    -- /usr/bin/env "${env[@]}" "$REPO/cli/ocnus" task merges </dev/null >/dev/null 2>&1 || true
}

# --- the launchd agent that wakes the watch ---------------------------------
#
# After a restart nothing in Herdr starts the watch again, and herdr-core may
# be started by the Herdr app, from the phone or by an ocnus command, with
# or without the app open. So launchd, macOS's own, wakes it: install and
# update write a launchd agent into the user's LaunchAgents folder and load
# it into the user's own domain, gui/<uid>. launchd runs it once it is
# loaded, as at login, and every MERGES_PAUSE, a minute, after that. It runs
# `ocnus task merges --wake` (merges_wake), which starts the watch only
# while a card waits on its merge, a stack is open, a slice's wait for the
# pull request below is left to wake, a retry of an agent that hit an
# error is left or a try for an agent that looks hung is, or once its
# catch-up or a stacked start is due, and
# herdr-core runs, so the watch is back within a minute of herdr-core
# starting. It never starts herdr-core.
MERGES_LABEL=com.johngaynor.ocnus.merges
MERGES_PLIST=$HOME/Library/LaunchAgents/$MERGES_LABEL.plist
# What launchd runs, with /bin/sh: the ocnus that wrote it is $0, the
# plist $1 and its service $2. Once that ocnus is gone, as after `npm
# uninstall` alone, the launchd agent removes its plist and boots itself out
# of launchd, at its next run. `ocnus uninstall` boots it out and removes its
# plist itself (merges_unload). They are arguments, never part of the line,
# so that nothing in a path is read by sh.
MERGES_SH='if [ -e "$0" ]; then exec "$0" task merges --wake; else rm -f "$1"; exec launchctl bootout "$2"; fi'

# A string as the text of a plist's <string>: &, < and > escaped. Most have
# none, and are printed as they are, with no program started.
#   plist_str <string>
plist_str() {
  case $1 in
    *[\&\<\>]*) printf '%s' "$1" | sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g' ;;
    *) printf '%s' "$1" ;;
  esac
}

# The PATH that a plist merges_plist wrote gives the launchd agent, as it was
# before plist_str escaped it: the line after <key>PATH</key>, without its
# tags. Nothing when it has none.
#   plist_path <plist>
plist_path() {
  sed -n '/<key>PATH<\/key>/{n;s/^[[:space:]]*<string>\(.*\)<\/string>$/\1/p;q;}' "$1" 2>/dev/null |
    sed -e 's/&lt;/</g' -e 's/&gt;/>/g' -e 's/&amp;/\&/g'
}

# The launchd agent's plist, for its service: gui/<uid>/<label>. It gives
# the launchd agent the PATH of the run that writes it, since launchd's own
# has no gh or hc, or the PATH given, and OCNUS_HOME when it is set, so
# that a wake reads the same store; merges_wake hands that PATH to the watch.
# A tag a line, indented with tabs.
#   merges_plist <service> [<PATH>]
merges_plist() {
  local a
  printf '%s\n' '<?xml version="1.0" encoding="UTF-8"?>' \
    '<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">' \
    '<plist version="1.0">' '<dict>'
  printf '\t<key>Label</key>\n\t<string>%s</string>\n' "$MERGES_LABEL"
  printf '\t<key>ProgramArguments</key>\n\t<array>\n'
  for a in /bin/sh -c "$MERGES_SH" "$REPO/cli/ocnus" "$MERGES_PLIST" "$1"; do
    printf '\t\t<string>%s</string>\n' "$(plist_str "$a")"
  done
  printf '\t</array>\n\t<key>EnvironmentVariables</key>\n\t<dict>\n'
  printf '\t\t<key>PATH</key>\n\t\t<string>%s</string>\n' "$(plist_str "${2-$PATH}")"
  [ -z "${OCNUS_HOME:-}" ] ||
    printf '\t\t<key>OCNUS_HOME</key>\n\t\t<string>%s</string>\n' "$(plist_str "$OCNUS_HOME")"
  printf '\t</dict>\n\t<key>RunAtLoad</key>\n\t<true/>\n'
  printf '\t<key>StartInterval</key>\n\t<integer>%s</integer>\n' "$MERGES_PAUSE"
  printf '%s\n' '</dict>' '</plist>'
}

# Write the launchd agent and load it, for install and update, saying what
# it did, as link_all says its lines. One loaded already, whose plist is as
# it would be written now, is left as it is. One whose plist has changed,
# such as with another PATH, is written again, then booted out, since launchd
# keeps what it loaded, and loaded again. One booted out by hand is loaded
# again. A machine with no launchctl has no launchd, so nothing is written,
# and the watch comes back only with the next command that wakes it. Nothing
# here stops install or update: what could not be done is said.
#
# With state, for status, it writes, loads and asks launchd nothing, and
# prints one word: written, when the plist is what install and update would
# write now; missing; stale, when it is not; or none, with no launchctl. It is
# compared with the PATH the plist has, not this run's: status may be run
# with another PATH than update was, and a PATH with no gh or hc in it shows
# as a watch that does not run.
#   merges_launchd [state]
merges_launchd() {
  local uid service text changed=0 loaded=0 tmp why
  if [ "${1:-}" = state ]; then
    command -v launchctl >/dev/null 2>&1 || { say none; return 0; }
    [ -e "$MERGES_PLIST" ] || [ -L "$MERGES_PLIST" ] || { say missing; return 0; }
    uid=$(id -u) && service=gui/$uid/$MERGES_LABEL
    if [ "$(cat "$MERGES_PLIST" 2>/dev/null)" = "$(merges_plist "$service" "$(plist_path "$MERGES_PLIST")")" ]; then
      say written
    else
      say stale
    fi
    return 0
  fi
  say "Loading the launchd agent that wakes ocnus's watch on the merges after a restart"
  command -v launchctl >/dev/null 2>&1 || {
    note "  skipped  launchctl is not on this machine, so ocnus's watch on the merges does not come back after a restart on its own"
    return 0
  }
  uid=$(id -u) && service=gui/$uid/$MERGES_LABEL
  text=$(merges_plist "$service")
  [ "$(cat "$MERGES_PLIST" 2>/dev/null)" = "$text" ] || changed=1
  ! launchctl print "$service" >/dev/null 2>&1 || loaded=1
  if [ "$changed" = 0 ] && [ "$loaded" = 1 ]; then
    say "  already loaded $MERGES_PLIST"
    return 0
  fi
  if [ "$changed" = 1 ]; then
    # Written beside itself and moved into place whole, so that launchd
    # never reads half of one.
    tmp=$MERGES_PLIST.ocnus.$$
    if ! { mkdir -p "${MERGES_PLIST%/*}" && printf '%s\n' "$text" > "$tmp" && mv -f "$tmp" "$MERGES_PLIST"; } 2>/dev/null; then
      rm -f "$tmp" 2>/dev/null || true
      note "  problem  could not write $MERGES_PLIST, so ocnus's watch on the merges does not come back after a restart on its own"
      return 0
    fi
    [ "$loaded" = 0 ] || launchctl bootout "$service" >/dev/null 2>&1 || true
  fi
  if why=$(launchctl bootstrap "gui/$uid" "$MERGES_PLIST" 2>&1); then
    if [ "$loaded" = 1 ]; then say "  reloaded $MERGES_PLIST (it had changed)"
    else say "  loaded   $MERGES_PLIST"
    fi
  else
    why=$(printf '%s' "$why" | tr -s '\n' ' ')
    why=${why% }
    note "  problem  launchctl could not load $MERGES_PLIST${why:+ ($why)}, so ocnus's watch on the merges does not come back after a restart on its own. Run: ocnus update"
  fi
}

# Undo merges_launchd, for uninstall: boot the launchd agent out of launchd,
# so that it wakes the watch no more, then remove its plist. A bootout that
# fails because nothing is loaded still removes the plist, and one that
# leaves the agent loaded is said. A machine with no launchctl has no
# launchd, and only its plist, if any, is removed. Nothing here stops
# uninstall: what could not be done is said.
merges_unload() {
  local service why
  if command -v launchctl >/dev/null 2>&1; then
    service=gui/$(id -u)/$MERGES_LABEL
    if why=$(launchctl bootout "$service" 2>&1); then
      say "  booted out $service"
    elif launchctl print "$service" >/dev/null 2>&1; then
      why=$(printf '%s' "$why" | tr -s '\n' ' ')
      why=${why% }
      note "  problem  launchctl could not boot out $service${why:+ ($why)}, so it still wakes ocnus's watch on the merges. Run: launchctl bootout $service"
    fi
  fi
  if [ -e "$MERGES_PLIST" ] || [ -L "$MERGES_PLIST" ]; then
    if rm -f "$MERGES_PLIST" 2>/dev/null; then
      say "  removed  $MERGES_PLIST"
    else
      note "  problem  could not remove $MERGES_PLIST. Remove it yourself."
    fi
  else
    say "  no launchd agent at $MERGES_PLIST"
  fi
}

# Whether ocnus's watch on the merges is live in herdr-core.
merges_live() {
  local state
  state=$(hc_cmd get "$MERGES_TERMINAL" --json 2>/dev/null) || return 1
  case $state in *'"state":"live"'* | *'"state": "live"'*) return 0 ;; *) return 1 ;; esac
}

# Stop ocnus's watch on the merges, for uninstall, and wait until its
# terminal is no longer live, as host_stop waits for the recorder: hc kill
# hangs it up, and --rm removes its terminal once it has exited. It fails
# when the watch is still live after ten seconds. Call it only while
# herdr-core runs, since an hc command starts herdr-core when it does not.
merges_stop() {
  local tries=0
  have_hc || return 0
  hc_cmd kill "$MERGES_TERMINAL" >/dev/null 2>&1 || true
  while merges_live; do
    tries=$((tries + 1))
    [ "$tries" -le 50 ] || return 1
    sleep 0.2
  done
}

# Finish a card's task once its merge is recorded, which no agent does. The
# tab is the one merges_check found with card_seen. An agent idle in it is
# ended first, as `task close` ends one: /exit, then up to CLOSE_EXIT_WAIT
# seconds for its shell, and never killed (end_agent, with nowait, so that a
# turn started since the pass looked is not waited on). end_agent is given the
# card's turn, its space, card and the build phase, so that an agent hc says
# is working whose turn has ended counts as idle there too, as card_seen read
# it (turn_over, in turns.sh), and so does the card's own Claude Code at rest
# there, though it reports no status (turn_rest), and what its session left
# running, such as a background shell, is stopped once it has exited
# (close_stop, in close.sh). The merge rows the watch has just recorded are
# not counted as the card's latest hand-off there (turn_handed).
# Once no agent runs there, a worktree whose pull request is in a stack on
# GitHub is brought in line with its head as GitHub merged it (stack_finish,
# in stack.sh), and task_finish removes the task's worktrees, branch and
# folder, then closes the tab, or with the app closed ends its terminals in
# herdr-core. It runs in a subshell, since it changes folder and stops with
# exit, and with -e, as when it is run as a command; what it says is printed.
# When the task is left as it is, FINISH_LEFT says what is in the way, and it
# is empty once the task is finished.
#   merge_finish <space> <card ID, in upper case>
FINISH_LEFT=''
merge_finish() {
  local space=$1 card=$2 low sep=$'\x1f' name terms all='' t rc=0 out line
  FINISH_LEFT=''
  case $AGENT_SEEN in
    idle | done)
      # Every terminal of the tabs card_seen looked in.
      low=$(printf '%s' "$card" | tr '[:upper:]' '[:lower:]')
      while IFS=$sep read -r name terms; do
        case $name in "$low" | "$low"-*) all="$all $terms" ;; esac
      done <<< "$AGENT_TABS"
      # Before any agent is ended: a program in the tab that reports no
      # status, but for the card's own agent at rest there, keeps the tab
      # open, so the task is left whole.
      for t in $all; do
        [ "$(close_doing "$t" "$space" "$card" build)" != unknown ] || {
          FINISH_LEFT="$t, in its tab, runs a program that reports no status, so it is left running"
          say "  agent     $FINISH_LEFT"
          return 0
        }
      done
      for t in $all; do
        end_agent "$t" nowait "$space" "$card" build || { FINISH_LEFT='its agent did not exit'; return 0; }
      done
      ;;
  esac
  stack_finish "$space" "$card"
  out=$(set -e; task_finish "$space" "$card" 2>&1) || rc=$?
  [ -z "$out" ] || printf '%s\n' "$out"
  [ "$rc" != 0 ] || return 0
  # What task_finish named, a line each, joined, without the indents or the
  # name die puts before its last line.
  while IFS= read -r line; do
    line=${line#"${line%%[![:space:]]*}"}
    line=${line#ocnus: }
    [ -z "$line" ] || FINISH_LEFT=${FINISH_LEFT:+$FINISH_LEFT; }$line
  done <<< "$out"
  [ -n "$FINISH_LEFT" ] || FINISH_LEFT="task finish stopped (exit $rc) without saying why"
}

# Record a card's merge: the human's answer, then pr done with merged next,
# naming each pull request. When the card's .auto file names every one of
# them, the watch merged them itself, in a space with auto merge on
# (automerge.sh): the answer is then automerge_answer's, merged by ocnus on
# <forge> once its checks passed, and the summary says Merged by ocnus on
# <forge>, and the file goes. Both go in one transaction,
# and only while the card's latest row is still pr needs-human, or pr
# checking, as when the human merged before every check had passed. Then the
# card moves to Done in Linear, or where its team's map puts it at merged,
# and with archiving on what is closed is archived (merge_linear), and what
# that said is printed, after the card's attachment in Linear is brought
# up to date (holder_sync), first of what it asks Linear, or kept for the
# watch to make when Linear refused it for a reason that may pass
# (kept_write). Then the task is finished (merge_finish). No one reads this
# watch's output, so what still needs the human goes on the merged row's
# flags, which `task log` shows under it: a card that was not moved, or a
# write kept for the watch to make once Linear can be asked (kept_try, in
# linear-kept.sh), then
# what kept the task from being finished, as `task not finished: …`. They are
# cut to fit HANDOFF_LINE_MAX, the most a line of a block may hold. It fails
# when it recorded nothing. With hand, as `task merged` records a merge the
# watch did not see (task_merged), the answer is merged on <forge>, recorded
# with ocnus task merged, and the summary ends Recorded with ocnus task
# merged.; it still opens Merged on <forge>: <urls>., as review.sh and
# digest.sh read it.
#   merge_record <space> <card ID, in upper case> <each pull request's URL, a space between> [hand]
merge_record() {
  local space=$1 card=$2 urls=$3 at s c answer summary id notes line kept='' chain by="Recorded by ocnus's watch."
  at=$(date -u +%Y-%m-%dT%H:%M:%SZ)
  s=$(sql_str "$space") c=$(sql_str "$card")
  answer=$(merges_answer)
  if [ "${4:-}" = hand ]; then
    answer="merged on $FORGE_NAME, recorded with ocnus task merged"
    by='Recorded with ocnus task merged.'
  fi
  summary="Merged on $FORGE_NAME: ${urls// /, }. $by"
  # A card the watch merged itself, every pull request of it, in a space with
  # auto merge on, is merged by ocnus.
  if automerge_merged "$space" "$card" "$urls"; then
    answer=$(automerge_answer)
    summary="Merged by ocnus on $FORGE_NAME: ${urls// /, }. $by"
  fi
  # -bail: a statement that fails ends the run, so that the transaction is
  # rolled back rather than going on without it.
  id=$(store -bail "$STORE" "begin immediate;
    insert into handoffs (at, space, card, step, status, answer)
      select $(sql_str "$at"), $s, $c, 'pr', 'answered', $(sql_str "$answer")
      where (select step || ' ' || status from handoffs where space = $s and card = $c
        order by id desc limit 1) in ('pr needs-human', 'pr checking');
    insert into handoffs (at, space, card, step, status, next, summary)
      select $(sql_str "$at"), $s, $c, 'pr', 'done', 'merged', $(sql_str "$summary")
      where changes() = 1;
    select case when changes() = 1 then last_insert_rowid() else '' end;
    commit;") || return 1
  case $id in '' | *[!0-9]*) return 1 ;; esac
  rm -f "$(auto_file "$space" "$card")"
  say "$card in '$space': every $FORGE_PULL has merged, so the merge is recorded"
  # The card's attachment in Linear, with its merge in its log, as at any
  # hand-off (holder_sync, in linear-holder.sh), first of what the merge asks
  # Linear, so that a limit the move, the archive or the chain's questions
  # reach does not hold back a card started here over another machine's
  # approval, which stays that machine's until it is written (LAB-666). A
  # write Linear refused for a reason that may pass is kept for the watch to
  # make, which the merge's flags say (kept_write, in linear-kept.sh).
  kept_write "$space" "$card" "$id" hold sync
  notes=$(merge_linear "$space" "$card" "$id" 2>&1)
  [ -z "$notes" ] || printf '%s\n' "$notes"
  kept=$(kept_notes "$notes")
  merge_finish "$space" "$card"
  [ -z "$FINISH_LEFT" ] || {
    say "$card's task is left as it is, and task log says why"
    kept=${kept:+$kept; }$(plain_note "task not finished: $FINISH_LEFT")
  }
  # The task is finished first, so that each card the merge frees starts
  # from what is merged, with the merged card's own worktree out of the way.
  chain=$(merge_chain "$space" "$card") || true
  [ -z "$chain" ] || printf '%s\n' "$chain"
  while IFS= read -r line; do
    [ -z "$line" ] || kept=${kept:+$kept; }$(plain_note "$line")
  done <<< "$chain"
  [ "${#kept}" -le "$HANDOFF_LINE_MAX" ] || kept="${kept:0:$((HANDOFF_LINE_MAX - 3))}..."
  [ -z "$kept" ] ||
    store "$STORE" "update handoffs set flags = coalesce(flags || '; ', '') || $(sql_str "$kept") where id = $id;" ||
    say "could not add to the merge what still needs the human, so task log does not show it: $kept"
}

# What ocnus's watch woke a card's agent for, a line each: closed or
# conflict, then the pull request's URL, or failing, its URL and the commit
# at its head, for its checks that failed, or bare, its URL and the commit at
# its head, for one on which no check has run (merges_bare_wake). A line
# already there wakes nothing. A failing line is dropped once that pull
# request's checks have not failed, a bare line once its pull request is not
# open or has a check, and any other once its pull request shows another
# state, so
# that a check that fails again, or a new
# conflict after it was brought up to date wakes the agent again. The file
# goes once the card no longer waits on its merge, as when its agent has
# recorded what it was woken for: the agent has taken it up by then.
#   woke_file <space> <card ID, in upper case>
woke_file() { printf '%s/merges/%s/%s.woke' "$ENT_HOME" "$1" "$2"; }

# Remove a card's .woke file, and its space's folder and the merges folder
# once they hold nothing.
#   woke_forget <the card's .woke file>
woke_forget() {
  [ -e "$1" ] || return 0
  rm -f "$1"
  rmdir "${1%/*}" "${1%/*/*}" 2>/dev/null || true
}

# Drop each line of a card's .woke file whose pull request the check saw in
# another state, and each failing line whose pull request's checks, in the
# checks file of forge_pulls, have not failed. One that GitHub could not be
# asked about is kept.
#   woke_keep <the card's .woke file> <the check's lines> [<the checks file>]
woke_keep() {
  local woke=$1 check=$2 checks=${3:-} state url rest s u now sum kept=''
  [ -f "$woke" ] || return 0
  while read -r state url rest; do
    [ -n "$url" ] || continue
    now=''
    while read -r s u; do [ "$u" != "$url" ] || now=$s; done < "$check"
    if [ "$state" = failing ] || [ "$state" = bare ]; then
      if [ -n "$now" ]; then
        sum=''
        if [ -f "$checks" ]; then
          while read -r u s _; do [ "$u" != "$url" ] || sum=$s; done < "$checks"
        fi
        if [ "$state" = failing ]; then
          [ "$sum" = failed ] || continue
        else
          [ "$now" = open ] && { [ -z "$sum" ] || [ "$sum" = none ]; } || continue
        fi
      fi
    else
      [ -z "$now" ] || [ "$now" = "$state" ] || continue
    fi
    kept="$kept$state $url${rest:+ $rest}"$'\n'
  done < "$woke"
  if [ -n "$kept" ]; then printf '%s' "$kept" > "$woke"; else woke_forget "$woke"; fi
}

# Remove the .woke file, the .pulls file, the .checks file, the .bare file,
# the .held file, the .update file, the .auto file, and the file of what the
# watch saw, of each card that no longer waits on its merge. With none waiting,
# .alive and .gh go too, as the watch ends then, but while a stack is open,
# when its pass writes .alive again and asks GitHub only about the branches
# below the open stacks; then each folder left with nothing in it goes.
# .ready stays, since it says when the last catch-up ran, whatever waits.
# The .holder file of a card another machine holds (holder_watch, in
# linear-holder.sh) is kept while the card waits on its merge, though the
# pass left it out, as $2 lists it, and goes once the pass watches it again,
# so that `task log` and `status` no longer say another machine holds it.
#   merges_tidy <the cards that wait, as merges_waiting prints them, but those another machine holds> <every card that waits, those among them>
merges_tidy() {
  local waiting=$1 all=${2:-$1} f space card sep=$'\x1f'
  for f in "$ENT_HOME"/merges/*/*; do
    [ -f "$f" ] || continue
    card=${f##*/}
    space=${f%/*} space=${space##*/}
    case $card in
      *.woke) card=${card%.woke} ;;
      *.pulls) card=${card%.pulls} ;;
      *.checks) card=${card%.checks} ;;
      *.bare) card=${card%.bare} ;;
      *.held) card=${card%.held} ;;
      *.update) card=${card%.update} ;;
      *.auto) card=${card%.auto} ;;
      *.holder)
        card=${card%.holder}
        case $'\n'$all$'\n' in *$'\n'"$space$sep$card"$'\n'*) ;; *) rm -f "$f"; continue ;; esac
        case $'\n'$waiting$'\n' in *$'\n'"$space$sep$card"$'\n'*) rm -f "$f" ;; esac
        continue
        ;;
      *.*) continue ;;
    esac
    case $'\n'$waiting$'\n' in *$'\n'"$space$sep$card"$'\n'*) ;; *) rm -f "$f" ;; esac
  done
  [ -n "$waiting" ] || rm -f "$ENT_HOME/merges/.alive" "$ENT_HOME/merges/.gh"
  rmdir "$ENT_HOME"/merges/*/ "$ENT_HOME/merges" 2>/dev/null || true
}

# --- the catch-up -----------------------------------------------------------

# How old the watch's last catch-up is, in seconds, when it runs the next.
READY_EVERY=1800

# Whether the watch's catch-up is due: its last one began READY_EVERY seconds
# ago or more, or none has, as merges/.ready says, and there is something for
# it to do. There is nothing to do with the chain off, with no Linear key
# saved, or with no space that has a Linear team. Nor without gh or jq: the
# watch stops before its catch-up without either, so a wake would start it
# every minute for nothing. Nor while Linear's rate limit holds, since
# Linear would be asked nothing (linear_limited_until, in linear-limit.sh).
# A note that cannot be read, or that is from the future, as after the
# clock was set back, is no note.
ready_due() {
  local at='' now d
  { read -r at < "$ENT_HOME/merges/.ready"; } 2>/dev/null || at=''
  case $at in
    '' | *[!0-9]* | 0?* | ????????????*) ;;
    *)
      now=$(date +%s)
      [ "$at" -gt "$now" ] || [ $((now - at)) -ge "$READY_EVERY" ] || return 1
      ;;
  esac
  [ -z "$(linear_limited_until)" ] || return 1
  [ -n "${LINEAR_API_KEY:-}" ] || return 1
  forge_cli && command -v jq >/dev/null 2>&1 || return 1
  settings_load 2>/dev/null && [ "$SET_CHAIN" = true ] || return 1
  for d in "$SPACES"/*/; do
    [ -d "$d" ] || continue
    [ -z "$(space_teams "${d%/}" 2>/dev/null)" ] || return 0
  done
  return 1
}

# The watch's catch-up: for every space that has a Linear team, start each
# card that waits and is ready, as `task ready <space>` does (ready_cards in
# chain.sh), but for a card whose team more than one space lists. It notes
# when it began in merges/.ready first, so that a catch-up Linear cannot
# answer is tried again in READY_EVERY seconds and not at every pass. One
# that Linear's rate limit stopped is noted as begun READY_EVERY seconds
# before the limit resets instead, so that the next is due at the reset, and
# the cards it could not start are started then. What
# each space's cards came to is said, a line each, and nothing is recorded:
# a card that starts records its own start.
ready_pass() {
  local d name dir reset
  merges_write .ready "$(date +%s)"
  for d in "$SPACES"/*/; do
    [ -d "$d" ] || continue
    d=${d%/}
    name=${d##*/}
    [ -n "$(space_teams "$d" 2>/dev/null)" ] || continue
    dir=$(space_dir "$name" 2>/dev/null) || continue
    say "Looking for the cards of '$name' that are ready to start"
    # In a shell of its own: it stops, as die does, when Linear cannot be asked.
    (ready_cards "$name" "$dir" watch) || true
  done
  reset=$(linear_limited_until)
  [ -z "$reset" ] || merges_write .ready "$((reset - READY_EVERY))"
  return 0
}

# What a check of a card's pull requests saw, as MERGES_SAW, for the card's
# file: closed and the URL of each closed without merging, as a closed one
# comes first; else conflict and each in conflict; else failed and why
# GitHub could not be asked about one; else behind, the URL and why, for one
# still behind its default branch that the forge would not bring up to date, as
# the card's .update file says (behind.sh); else failing and the URL of each
# open one whose checks failed, once none of them runs, as the checks file of
# forge_pulls says; else checking and each open one whose checks still run;
# else ready when every pull request of
# the card is open and ready to merge, as GitHub said of each (forge_pulls),
# or open while one is open and that does not hold, as when another has
# merged, or one is merged into another branch whose head is not in the
# default branch yet; else merged once all have, or none when the card has
# none. It is
# none too for a card the pass did not check, as one whose task is not on
# this machine.
#   merges_saw <the check's lines> [<the card's lines of the behind file> <the card's .update file> [<the checks file>]]
MERGES_SAW=none
merges_saw() {
  local state url closed='' conflict='' refused='' failing='' checking='' kind u head tip why
  while read -r state url; do
    case $state in
      closed) closed=${closed:+$closed }$url ;;
      conflict) conflict=${conflict:+$conflict }$url ;;
    esac
  done < "$1"
  merges_checks "$1" "${4:-}"
  while read -r state url; do
    case $state in
      failed) failing=${failing:+$failing }$url ;;
      running) checking=${checking:+$checking }$url ;;
    esac
  done <<< "$MERGES_CHECKS"
  if [ -n "${3:-}" ] && [ -f "$3" ]; then
    while read -r kind u head tip why; do
      [ "$kind" = refused ] && [ -z "$refused" ] || continue
      awk -v u="$u" '$2 == u { found = 1 } END { exit !found }' "$2" 2>/dev/null || continue
      refused="$u $(plain_note "$why")"
    done < "$3"
  fi
  if [ -n "$closed" ]; then MERGES_SAW="closed $closed"
  elif [ -n "$conflict" ]; then MERGES_SAW="conflict $conflict"
  elif [ "$CHECK_FAILED" -gt 0 ]; then MERGES_SAW="failed $(plain_note "$CHECK_WHY")"
  elif [ -n "$refused" ]; then MERGES_SAW="behind $refused"
  elif [ -n "$failing" ]; then MERGES_SAW="failing $failing"
  elif [ -n "$checking" ]; then MERGES_SAW="checking $checking"
  elif [ "$CHECK_OPEN" -gt 0 ] && [ "$CHECK_READY" = "$CHECK_OPEN" ] && [ "$CHECK_MERGED" = 0 ] &&
    [ "$CHECK_BELOW" = 0 ]; then MERGES_SAW=ready
  elif [ "$CHECK_OPEN" -gt 0 ] || [ "$CHECK_BELOW" -gt 0 ]; then MERGES_SAW=open
  elif [ "$CHECK_MERGED" -gt 0 ]; then MERGES_SAW=merged
  else MERGES_SAW=none
  fi
}

# The card's open pull requests whose checks still run or have failed, from
# the check's lines and the checks file of forge_pulls, as MERGES_CHECKS, a
# line each: running or failed, then the URL, in the order of the check's
# lines, for the card's .checks file and its file (merges_saw). One whose
# checks passed or that has none is not among them, nor one the forge did not
# give the checks of. It is empty with no checks file.
#   merges_checks <the check's lines> [<the checks file>]
MERGES_CHECKS=''
merges_checks() {
  local state url u sum
  MERGES_CHECKS=''
  [ -n "${2:-}" ] && [ -f "$2" ] || return 0
  while read -r state url; do
    [ "$state" = open ] && [ -n "$url" ] || continue
    sum=''
    while read -r u sum _; do [ "$u" != "$url" ] || break; sum=''; done < "$2"
    case $sum in
      failed | running) MERGES_CHECKS="$MERGES_CHECKS$sum $url"$'\n' ;;
    esac
  done < "$1"
  MERGES_CHECKS=${MERGES_CHECKS%$'\n'}
}

# Write a file for `task log` and `status` in the merges folder: the line
# given, written whole, so that neither ever reads half of it.
#   merges_write <the file, under merges/> <line>
merges_write() {
  local f=$ENT_HOME/merges/$1
  mkdir -p "${f%/*}" && printf '%s\n' "$2" > "$f.new" && mv -f "$f.new" "$f" ||
    say "could not write $f, so task log and status may not say what ocnus's watch saw"
}

# A pull request's URL as its repo and number, with the forge's mark between
# them: acme/api#7 on GitHub, group/sub/project!12 on GitLab (forge_pull and
# FORGE_PULL_MARK, in forge.sh). Anything else is left as it is.
#   pull_name <URL>
PULL_NAME=''
pull_name() {
  if forge_pull "$1"; then
    PULL_NAME="$FORGE_PULL_REPO$FORGE_PULL_MARK$FORGE_PULL_NUMBER"
  else
    PULL_NAME=$1
  fi
}

# What `task log` reads once a run: the time now, and whether herdr-core
# answers, each read only once some card needs it.
MERGES_NOW='' MERGES_CORE=''

# What can see the pull requests of a card whose latest hand-off is pr
# needs-human, for `task log` (card_agent), from what ocnus's watch left
# (merges_tidy) and what runs. It reads and changes nothing else. MERGES_SEEN
# is:
#   ''                 ocnus's watch is watching them, or nothing is
#                      known: it ran a pass within MERGES_FRESH seconds and
#                      saw them ready, open, merged or none, or has not seen
#                      the card in that time
#   closed, conflict   ocnus's watch is running and, within MERGES_FRESH
#                      seconds, saw one closed without merging or in
#                      conflict: MERGES_PULLS are their URLs, a space between
#   failing, checking  ocnus's watch is running and, within MERGES_FRESH
#                      seconds, saw the checks of an open one failed, once
#                      none of them runs, or still running: MERGES_PULLS are
#                      their URLs
#   behind             ocnus's watch is running and, within MERGES_FRESH
#                      seconds, saw one behind its default branch that
#                      the forge would not bring up to date: MERGES_PULLS is
#                      its URL, and MERGES_WHY GitHub's words
#   unwatched          nothing can watch them: MERGES_WHY says why. Herdr's
#                      hc is not installed, herdr-core is not running,
#                      ocnus's watch left the card within MERGES_FRESH
#                      seconds since another machine holds it in Linear,
#                      as its .holder file says (holder_watch, in
#                      linear-holder.sh), and MERGES_WHY is its note, which
#                      names that machine and the commands to go on, ocnus's
#                      watch has not begun a pass within MERGES_FRESH
#                      seconds, or GitHub could not be asked, as its last
#                      pass saw
# MERGES_READY is 1 when ocnus's watch is running and, within MERGES_FRESH
# seconds, saw every pull request of the card open and ready to merge, and 0
# otherwise. Whether an agent runs to be woken is card_agent's to say.
#   merges_seen <space> <card ID, in upper case>
MERGES_FRESH=$((3 * MERGES_PAUSE))
MERGES_SEEN='' MERGES_PULLS='' MERGES_WHY='' MERGES_READY=0
merges_seen() {
  local space=$1 card=$2 at what rest
  MERGES_SEEN='' MERGES_PULLS='' MERGES_WHY='' MERGES_READY=0
  MERGES_SEEN=unwatched
  have_hc || { MERGES_WHY="Herdr's hc not installed"; return 0; }
  if [ -z "$MERGES_CORE" ]; then
    if hc_cmd server status --json >/dev/null 2>&1; then MERGES_CORE=up; else MERGES_CORE=down; fi
  fi
  [ "$MERGES_CORE" = up ] || { MERGES_WHY='herdr-core not running'; return 0; }
  [ -n "$MERGES_NOW" ] || MERGES_NOW=$(date +%s)
  # A file that is not there leaves the time empty, which is not fresh.
  # Left since another machine holds it, the watch may still run for the
  # other cards, or have ended for want of any.
  at='' rest=''
  { read -r at rest < "$ENT_HOME/merges/$space/$card.holder"; } 2>/dev/null || true
  rest=${rest//[[:cntrl:]]/ }
  if merges_fresh "$at" && [ -n "$rest" ]; then
    MERGES_WHY=$rest
    return 0
  fi
  at=''
  { read -r at < "$ENT_HOME/merges/.alive"; } 2>/dev/null || true
  merges_fresh "$at" || { MERGES_WHY="ocnus's watch not running"; return 0; }
  MERGES_SEEN=''
  at='' what='' rest=''
  { read -r at what rest < "$ENT_HOME/merges/$space/$card"; } 2>/dev/null || true
  merges_fresh "$at" || return 0
  rest=${rest//[[:cntrl:]]/ }
  case $what in
    closed | conflict | failing | checking) [ -z "$rest" ] || MERGES_SEEN=$what MERGES_PULLS=$rest ;;
    failed) MERGES_SEEN=unwatched MERGES_WHY=${rest:-gh failed} ;;
    behind)
      [ -z "$rest" ] || MERGES_SEEN=behind MERGES_PULLS=${rest%% *}
      case $rest in *' '*) MERGES_WHY=${rest#* } ;; esac
      ;;
    ready) MERGES_READY=1 ;;
  esac
}

# Whether a time in seconds, as the watch writes it, is less than
# MERGES_FRESH seconds before MERGES_NOW.
#   merges_fresh <time>
merges_fresh() {
  case $1 in '' | *[!0-9]*) return 1 ;; esac
  [ $((MERGES_NOW - $1)) -lt "$MERGES_FRESH" ]
}

# What `ocnus status` says of ocnus's watch on the merges, under a
# heading of its own, as status prints its lines: one for the watch, one for
# what its last pass found of gh when that needs saying, and last one for the
# launchd agent that brings the watch back after a restart (merges_launchd
# state). It reads what the watch leaves, as merges_seen does for `task log`,
# and the store, and starts nothing: no terminal, no herdr-core, no launchd
# agent and no wake, so that a worktree's copy may run it. Its exit code is
# the number of problems it printed. A card that waits, which the watch left
# within MERGES_FRESH seconds since another machine holds it in Linear, as
# its .holder file says (holder_watch, in linear-holder.sh), is a problem of
# its own, after the watch's line: its note, which names that machine and
# the commands to go on. The watch is for the other cards, which its line
# counts, saying how many it left so. The watch is:
#   running      it began a pass within MERGES_FRESH seconds, and herdr-core
#                runs: how long ago, and how many cards wait on their merge
#   not running  with no card waiting on its merge, or none but those
#                another machine holds, which is in order
#   a problem    with cards waiting, and neither: ocnus update wakes it,
#                once herdr-core runs, which an update never starts
# While cards wait, a last pass within MERGES_FRESH seconds that found gh
# needing a sign-in is a problem, and one that could not ask GitHub for
# another reason is a note: it asks again each minute.
#   merges_status <herdr-core, as status found it: up, down, or none when Herdr is not installed>
merges_status() {
  local core=$1 waiting='' line n=0 cards at='' ago how words with='' problems=0
  local space='' card='' note='' held=0 heldnotes=() needs='nothing needs it'
  say "Watch on the merges: $MERGES_TERMINAL, in herdr-core"
  if have_sqlite && ! waiting=$(merges_waiting); then
    printf '  %-10s %s\n' note "the hand-offs in $STORE could not be read, so which cards wait on their merge is not known"
    waiting=''
  fi
  MERGES_NOW=$(date +%s)
  while IFS=$'\x1f' read -r space card; do
    [ -n "$card" ] || continue
    at='' note=''
    { read -r at note < "$ENT_HOME/merges/$space/$card.holder"; } 2>/dev/null || true
    note=${note//[[:cntrl:]]/ }
    if merges_fresh "$at" && [ -n "$note" ]; then
      held=$((held + 1))
      heldnotes+=("$card in '$space': $note")
    else
      n=$((n + 1))
    fi
  done <<< "$waiting"
  case $n in
    0) cards='no card waits on its merge' ;;
    1) cards='1 card waits on its merge' ;;
    *) cards="$n cards wait on their merge" ;;
  esac
  case $held in
    0) ;;
    1) cards="$cards, besides 1 that another machine holds" needs='nothing here needs it' ;;
    *) cards="$cards, besides $held that other machines hold" needs='nothing here needs it' ;;
  esac
  at=''
  { read -r at < "$ENT_HOME/merges/.alive"; } 2>/dev/null || at=''
  if [ "$core" = up ] && merges_fresh "$at"; then
    ago=$((MERGES_NOW - at))
    [ "$ago" -ge 0 ] || ago=0
    took_text "$ago"
    printf '  %-10s %s\n' watch "running: its last pass began $TOOK ago, and $cards"
  elif [ "$n" = 0 ]; then
    printf '  %-10s %s\n' watch "not running; $cards, so $needs"
  else
    problems=$((problems + 1))
    case $core in
      down) line="the watch is not running, and $cards. It runs in herdr-core, which is not running, and an update never starts it. Start it with: hc server start, then run: ocnus update" ;;
      none) line="the watch is not running, and $cards. It runs in herdr-core, and Herdr is not installed. Install it, then run: ocnus update" ;;
      *)
        case $at in
          '' | *[!0-9]*) line="the watch is not running, and $cards. Run: ocnus update" ;;
          *)
            took_text $((MERGES_NOW - at))
            line="the watch has not begun a pass for $TOOK, and $cards. Run: ocnus update"
            ;;
        esac
        ;;
    esac
    printf '  %-10s %s\n' problem "$line"
  fi
  for note in ${heldnotes[@]+"${heldnotes[@]}"}; do
    problems=$((problems + 1))
    printf '  %-10s %s\n' problem "$note"
  done
  if [ "$n" -gt 0 ]; then
    at='' how='' words='' with=''
    # The second line, the command that signs the tool in, is there only when
    # it is not FORGE_LOGIN.
    { { read -r at how words; read -r with || with=''; } < "$ENT_HOME/merges/.gh"; } 2>/dev/null || at=''
    if merges_fresh "$at"; then
      words=${words//[[:cntrl:]]/ } with=${with//[[:cntrl:]]/ }
      if [ "$how" = sign-in ]; then
        problems=$((problems + 1))
        printf '  %-10s %s\n' problem "$FORGE_CLI needs signing in to $FORGE_NAME, so the watch cannot see the ${FORGE_PULL}s of the cards that wait on their merge${words:+ ($words)}. Sign in with: ${with:-$FORGE_LOGIN}"
      else
        printf '  %-10s %s\n' note "the watch's last pass could not ask $FORGE_NAME${words:+ ($words)}, and it asks again each minute"
      fi
    fi
  fi
  case $(merges_launchd state) in
    written) printf '  %-10s %s\n' launchd "written: $MERGES_PLIST" ;;
    none) printf '  %-10s %s\n' note "launchctl is not on this machine, so the watch does not come back after a restart on its own" ;;
    missing)
      problems=$((problems + 1))
      printf '  %-10s %s\n' problem "the launchd agent that brings the watch back after a restart is missing: $MERGES_PLIST. Run: ocnus update"
      ;;
    *)
      problems=$((problems + 1))
      printf '  %-10s %s\n' problem "the launchd agent that brings the watch back after a restart is out of date: $MERGES_PLIST. Run: ocnus update"
      ;;
  esac
  return "$problems"
}

# Whether the card's agent has seen the pull request so itself: since the
# card's latest hand-off of another step, it recorded the pr step's answer
# naming that state and that pull request, as sdlc-pr does when this watch
# has woken it, and as it did before when its own watch ended with 3 or 4.
# It is bringing it up to date then, fixing what failed, or asking the human
# about it. For a check that failed, the answer counts only for the commit
# it names after the URL, `<url> at <commit>`, the whole commit or 7 of its
# characters at least, so that a check that fails on a later commit wakes
# the agent again; with no commit given, as where the forge gave none, any
# answer naming the URL counts.
#   agent_saw <space> <card ID, in upper case> <closed|conflict|failing> <the pull request's URL> [<its commit>]
agent_saw() {
  local s c said answers answer head=${5:-} h
  [ "$head" != - ] || head=''
  s=$(sql_str "$1") c=$(sql_str "$2")
  # The answers naming the forge, as sdlc-pr names them, as merges_answer does.
  case $3 in
    closed) said="closed on $FORGE_NAME" ;;
    failing) said="check failed on $FORGE_NAME" ;;
    *) said="in conflict on $FORGE_NAME" ;;
  esac
  answers=$(store "$STORE" "select coalesce(answer, '') from handoffs
    where space = $s and card = $c and step = 'pr' and status = 'answered'
      and id > coalesce((select max(id) from handoffs where space = $s and card = $c and step <> 'pr'), 0);") ||
    return 1
  while IFS= read -r answer; do
    if [ "$3" = failing ] && [ -n "$head" ]; then
      case $answer in "$said, "*"$4 at "?*) ;; *) continue ;; esac
      h=${answer##* at }
      [ "$h" = "$head" ] && return 0
      [ "${#h}" -ge 7 ] && [ "${head#"$h"}" != "$head" ] && return 0
      continue
    fi
    case $answer in "$said, "*"$4") return 0 ;; esac
  done <<< "$answers"
  return 1
}

# The first terminal of the card's task tab, as card_seen found them, that
# close_doing says is one of the words given: what hc says it is doing, but
# idle where hc says working once the turn file of the card's build phase
# says its agent's turn has ended, and where hc reports no status while the
# card's own agent is at rest there, as its turn hooks say (close.sh), as
# card_seen read the tab.
#   wake_terminal <space> <card ID, in upper case> <the card in lower case> <word>...
wake_terminal() {
  local space=$1 card=$2 low=$3 sep=$'\x1f' name terms t doing
  shift 3
  while IFS=$sep read -r name terms; do
    case $name in "$low" | "$low"-*) ;; *) continue ;; esac
    for t in $terms; do
      doing=$(close_doing "$t" "$space" "$card" build)
      case " $* " in *" $doing "*) printf '%s\n' "$t"; return 0 ;; esac
    done
  done <<< "$AGENT_TABS"
  return 1
}

# Wake a card's agent for a pull request closed without merging, in
# conflict with its default branch, or whose checks failed: it is told what
# was seen, and to bring it up to date, to ask the human whether to stop, or
# to read the failed job, then fix it or tell the human, as sdlc-pr says. A
# closed one comes first: while one is closed, the human is asked about it
# before any conflict, and a conflict comes before a check that failed. With
# neither closed nor in conflict, it takes the failed checks' lines given,
# failing, the URL, the commit at its head and the names of the checks that
# failed, by a comma (merges_failing). It wakes the agent for the first one
# it has not woken it for already (.woke), at that commit for a check, and
# that the agent has not seen itself (agent_saw),
# by what card_seen finds in the task's tab (agent_wake): an agent busy or
# not known, or a closed tab whose card is not parked, is not woken this
# pass, and a parked card is resumed with the message. A wake is noted in
# the .woke file only once hc has taken it, or the card was resumed, so that
# a send hc refuses, or a resume that fails, is made again at the next pass.
# It records and pushes nothing, and fails when it woke no agent.
#   merge_wake_agent <space> <card ID, in upper case> <the check's lines> <the card's .woke file> [<the failed checks' lines>]
merge_wake_agent() {
  local space=$1 card=$2 woke=$4 lines=$3 want=closed state url head names target='' at='' failed='' low msg
  if [ "$CHECK_CLOSED" -gt 0 ]; then
    :
  elif [ "$CHECK_CONFLICT" -gt 0 ]; then
    want=conflict
  else
    want=failing lines=${5:-}
  fi
  [ -n "$lines" ] && [ -f "$lines" ] || return 1
  while read -r state url head names; do
    [ "$state" = "$want" ] && [ -n "$url" ] || continue
    [ "$want" = failing ] || head=''
    ! grep -qxF "$state $url${head:+ $head}" "$woke" 2>/dev/null || continue
    ! agent_saw "$space" "$card" "$state" "$url" "$head" || continue
    target=$url at=$head failed=$names
    break
  done < "$lines"
  [ -n "$target" ] && [ "$AGENTS_ON" = 1 ] || return 1
  low=$(printf '%s' "$card" | tr '[:upper:]' '[:lower:]')
  card_seen "$card" "$low" pr
  case $want in
    closed) msg="ocnus-merges: $target was closed without merging. Ask the human whether to stop, as sdlc-pr says." ;;
    conflict) msg="ocnus-merges: $target is in conflict with its default branch. Bring it up to date, as sdlc-pr says." ;;
    *)
      [ "$at" != - ] || at=''
      msg="ocnus-merges: $target has a check that failed${at:+ on its commit $at}${failed:+: ${failed//,/, }}. Read the failed job, then fix it or tell the human, as sdlc-pr says."
      ;;
  esac
  agent_wake "$space" "$card" "$low" "$msg" || return 1
  mkdir -p "${woke%/*}" && printf '%s %s%s\n' "$want" "$target" "${head:+ $head}" >> "$woke" ||
    say "could not note in $woke that $card's agent was woken for $target"
  case $want in
    closed) say "$card in '$space': $target was closed without merging, so its agent is $WAKE_HOW" ;;
    conflict) say "$card in '$space': $target is in conflict, so its agent is $WAKE_HOW" ;;
    *) say "$card in '$space': $target has a check that failed, so its agent is $WAKE_HOW" ;;
  esac
}

# The card's open pull requests whose checks failed, from the check's lines
# and the checks file of forge_pulls, a line each: failing, the URL, the
# commit at its head, and the names of the checks that failed, by a comma,
# as merge_wake_agent takes them. One whose checks still run is not among
# them, nor one the forge did not give the checks of.
#   merges_failing <the check's lines> <the checks file>
merges_failing() {
  local url sum head names
  [ -f "$2" ] || return 0
  while read -r url sum head names; do
    [ "$sum" = failed ] && [ -n "$url" ] || continue
    grep -qxF "open $url" "$1" || continue
    printf 'failing %s %s %s\n' "$url" "${head:--}" "$names"
  done < "$2"
}

# --- the wait for the checks ------------------------------------------------

# How long, in seconds, an open pull request of a card at pr checking may
# show no check on its newest commit before the watch takes it for one in a
# repo whose pull requests run no checks: 3 minutes, time enough for a check
# that a push starts to show up.
MERGES_NO_CHECKS=180
# The options of the merge question the watch records, as sdlc-pr's section
# 5 gives them.
MERGES_ASK_OPTIONS='merged | a change you want made | stop here'

# A card's latest hand-off, as MERGES_LATEST: its id, its step and its
# status, a space between, or empty when the store cannot be read.
#   merges_latest <space> <card ID, in upper case>
MERGES_LATEST=''
merges_latest() {
  MERGES_LATEST=$(store "$STORE" "select id || ' ' || step || ' ' || status from handoffs
    where space = $(sql_str "$1") and card = $(sql_str "$2") order by id desc limit 1;" 2>/dev/null) ||
    MERGES_LATEST=''
}

# The links given, as one line of text: a, a and b, or a, b and c.
#   merges_links <URL>...
merges_links() {
  local out='' i=0 u=''
  for u in "$@"; do
    i=$((i + 1))
    if [ "$i" = 1 ]; then
      out=$u
    elif [ "$i" = "$#" ]; then
      out="$out and $u"
    else
      out="$out, $u"
    fi
  done
  printf '%s' "$out"
}

# Where a card at pr checking stands on the checks of its open pull requests,
# from the check's lines and the checks file of forge_pulls, as MERGES_GATE:
#   ask   every check on each of them has passed, on its newest commit
#   bare  none has a check that runs or failed, and each that has no check,
#         or none the forge gave, has shown none for MERGES_NO_CHECKS
#         seconds on the same commit, as in a repo whose pull requests run
#         no checks: MERGES_BARE holds each such one, its URL and the commit
#         at its head, or - , a line each
#   wait  anything else: a check still runs or failed, one with no check is
#         newer than that, or no pull request is open
# MERGES_OPEN is the URLs of the open ones, a space between. When each with
# no check was first seen so, on the commit at its head then, is kept in
# merges/<space>/<card>.bare, a line each, its URL, its commit and the time,
# which goes once none is.
#   merges_gate <space> <card ID, in upper case> <the check's lines> <the checks file>
MERGES_GATE=wait MERGES_OPEN='' MERGES_BARE=''
merges_gate() {
  local space=$1 card=$2 check=$3 checks=$4 file now state='' url='' u='' sum='' head='' h='' t='' first kept='' wait=0
  MERGES_GATE=wait MERGES_OPEN='' MERGES_BARE=''
  file=$ENT_HOME/merges/$space/$card.bare
  now=$(date +%s)
  while read -r state url; do
    [ "$state" = open ] && [ -n "$url" ] || continue
    MERGES_OPEN=${MERGES_OPEN:+$MERGES_OPEN }$url
    sum='' head=''
    if [ -f "$checks" ]; then
      while read -r u sum head _; do [ "$u" != "$url" ] || break; sum='' head=''; done < "$checks"
    fi
    case $sum in
      passed) continue ;;
      running | failed) wait=1; continue ;;
    esac
    # No check on its newest commit, or none the forge gave: timed from when
    # it was first seen so on that commit.
    head=${head:--} first=$now
    if [ -f "$file" ]; then
      while read -r u h t; do
        [ "$u" = "$url" ] && [ "$h" = "$head" ] || continue
        case $t in '' | *[!0123456789]*) ;; *) [ "$t" -gt "$now" ] || first=$t ;; esac
      done < "$file"
    fi
    kept="$kept$url $head $first"$'\n'
    if [ $((now - first)) -ge "$MERGES_NO_CHECKS" ]; then
      MERGES_BARE="$MERGES_BARE$url $head"$'\n'
    else
      wait=1
    fi
  done < "$check"
  if [ -n "$kept" ]; then merges_write "$space/$card.bare" "${kept%$'\n'}"; else rm -f "$file"; fi
  MERGES_BARE=${MERGES_BARE%$'\n'}
  [ -n "$MERGES_OPEN" ] && [ "$wait" = 0 ] || return 0
  if [ -n "$MERGES_BARE" ]; then MERGES_GATE=bare; else MERGES_GATE=ask; fi
}

# Ask the human to merge a card's pull requests, once every check on them has
# passed: record pr needs-human with the summary of the card's pr checking,
# and the question and options sdlc-pr's section 5 gives, naming the open
# pull requests. It does so in one statement, and only while the card's
# latest row is still that pr checking, so that an agent that recorded
# something since, as for a check that failed, keeps the card from being
# asked about. An agent idle in the task's tab is parked on the question, as
# `task handoff` parks one that asks (handoff_park), since the close that its
# pr checking started finds the card waiting on another row; one already
# parked stays so, and an answer to the question resumes it, as for any merge
# question. Then the card's attachment in Linear is brought up to date
# (holder_sync), kept for the watch to make when Linear refused it for a
# reason that may pass (kept_write, in linear-kept.sh). It fails when it
# recorded nothing.
#   merges_ask <space> <card ID, in upper case> <the id of its pr checking> <the open pull requests' URLs, a space between>
merges_ask() {
  local space=$1 card=$2 asked=$3 urls=$4 s c at question id
  case $asked in '' | *[!0123456789]*) return 1 ;; esac
  s=$(sql_str "$space") c=$(sql_str "$card")
  at=$(date -u +%Y-%m-%dT%H:%M:%SZ)
  # shellcheck disable=SC2086
  question="Merge $(merges_links $urls). ocnus's watch sees the merge on $FORGE_NAME and records it; tell me here if you want a change instead."
  id=$(store -bail "$STORE" "begin immediate;
    insert into handoffs (at, space, card, step, status, summary, question, options)
      select $(sql_str "$at"), $s, $c, 'pr', 'needs-human', summary, $(sql_str "$question"), $(sql_str "$MERGES_ASK_OPTIONS")
      from handoffs where id = $asked and space = $s and card = $c and step = 'pr' and status = 'checking'
        and id = (select max(id) from handoffs where space = $s and card = $c);
    select case when changes() = 1 then last_insert_rowid() else '' end;
    commit;") || return 1
  case $id in '' | *[!0123456789]*) return 1 ;; esac
  say "$card in '$space': every check on its ${FORGE_PULL}s has passed, so the human is asked to merge them"
  case $AGENT_SEEN in idle | done) handoff_park "$space" "$card" "$id" ;; esac
  kept_write "$space" "$card" "$id" hold sync
}

# Wake a card's agent once no check has run on an open pull request of its
# for MERGES_NO_CHECKS seconds, as in a repo whose pull requests run no
# checks, while every other one has passed (merges_gate's bare): it is told
# to say in the description of each that the whole suite was not run on its
# work, then to ask the human to merge, as sdlc-pr says. It wakes it once for
# each pull request at each commit, noted in the card's .woke file as bare,
# its URL and its commit, as merge_wake_agent wakes it (agent_wake), and
# records and pushes nothing.
#   merges_bare_wake <space> <card ID, in upper case> <the card's .woke file>
merges_bare_wake() {
  local space=$1 card=$2 woke=$3 url='' head='' urls=() new='' low msg minutes
  while read -r url head; do
    [ -n "$url" ] || continue
    urls+=("$url")
    grep -qxF "bare $url $head" "$woke" 2>/dev/null || new="$new$url $head"$'\n'
  done <<< "$MERGES_BARE"
  [ -n "$new" ] && [ "$AGENTS_ON" = 1 ] || return 0
  low=$(printf '%s' "$card" | tr '[:upper:]' '[:lower:]')
  card_seen "$card" "$low" pr
  minutes=$((MERGES_NO_CHECKS / 60))
  if [ "${#urls[@]}" = 1 ]; then
    msg="ocnus-merges: no check has run on ${urls[0]} in $minutes minutes. Say in its description that the whole suite was not run on its work, then ask the human to merge, as sdlc-pr says."
  else
    msg="ocnus-merges: no check has run on $(merges_links "${urls[@]}") in $minutes minutes. Say in the description of each that the whole suite was not run on its work, then ask the human to merge, as sdlc-pr says."
  fi
  agent_wake "$space" "$card" "$low" "$msg" || return 0
  { mkdir -p "${woke%/*}" && while read -r url head; do
      [ -z "$url" ] || printf 'bare %s %s\n' "$url" "$head"
    done <<< "$new" >> "$woke"; } ||
    say "could not note in $woke that $card's agent was woken for $(merges_links "${urls[@]}")"
  say "$card in '$space': no check has run on $(merges_links "${urls[@]}") in $minutes minutes, so its agent is $WAKE_HOW"
}

# Wake a card's agent with a message, by what card_seen last found in the
# task's tab:
#   idle or done  its turn has ended: the message is sent to it, as if typed
#   closed or none
#                 no agent runs there: a parked card, which waits on the
#                 human with a session that can be continued (card_parked,
#                 in resume.sh), is resumed with the message, as `task
#                 resume --no-focus` resumes one (resume_card), with the
#                 Herdr app open or closed: its tab opens again without
#                 Herdr showing it, or with only its own shell in the
#                 foreground, the shell is given `task resume --in-tab`.
#                 Another card whose agent has exited there, with the tab's
#                 own shell in the foreground, is started again with `task
#                 build --continue` and the message. The shell is in the
#                 task's folder, where `task build` runs. Another card whose
#                 tab is closed is not woken.
#   anything else busy or not known: it is not woken
# While a `task close` waits to put the card's session away, as the one that
# parks a card once its agent asks (session_closing, in agents.sh), it is
# not woken either, whatever card_seen found: the close may yet end the
# agent it would tell, or close the tab it would type into. A later pass
# resumes the card it parked, or wakes the agent it left. The closes are
# read afresh for it, since one may have started since the pass read them,
# as once the card's agent has asked the human.
# It fails when the agent was not woken, saying so, with hc's reason, when hc
# refused the send, or when the card could not be resumed or its session is
# being put away, and says how it was in WAKE_HOW when it was.
#   agent_wake <space> <card ID, in upper case> <the card in lower case> <message>
WAKE_HOW=''
agent_wake() {
  local space=$1 card=$2 low=$3 msg=$4 t text dir='' why=''
  WAKE_HOW=''
  if session_closing "$space" "$card" "$low" fresh; then
    say "$card in '$space': its session is being put away; trying again at the next pass"
    return 1
  fi
  case $AGENT_SEEN in
    idle | done) t=$(wake_terminal "$space" "$card" "$low" idle done) || return 1 ;;
    closed | none)
      [ ! -d "$SPACES/$space" ] || dir=$(cd -P "$SPACES/$space" && pwd) || dir=''
      if [ -n "$dir" ] && card_parked "$space" "$card" "$dir"; then
        if resume_card "$space" "$card" "$dir" "$msg"; then
          WAKE_HOW="resumed $RESUME_HOW"
          return 0
        fi
        say "$card in '$space': could not resume its agent: $RESUME_WHY Trying again at the next pass."
        return 1
      fi
      [ "$AGENT_SEEN" = none ] || return 1
      t=$(wake_terminal "$space" "$card" "$low" none) || return 1
      ;;
    *) return 1 ;;
  esac
  text=$msg WAKE_HOW="told in $t"
  if [ "$AGENT_SEEN" != none ]; then
    why=$(hc_cmd send "$t" "$text" 2>&1 >/dev/null) && return 0
  else
    # A command typed into the tab's shell is sent as one, so that the shell
    # gets it as typed, though the watch runs in a terminal of its own
    # (hc_send_command).
    text="ocnus task build $space $card --continue $(sh_quote "$msg")"
    WAKE_HOW="started again in $t with claude --continue"
    why=$(hc_send_command "$t" "$text" 2>&1 >/dev/null) && return 0
  fi
  why=$(hc_reason "$why")
  say "$card in '$space': could not wake its agent in $t${why:+ ($why)}; trying again at the next pass"
  WAKE_HOW=''
  return 1
}

# What GitHub said of a card's pull requests, from the card's lines of
# forge_pulls: a line for each pull request, merged, open, closed or
# conflict, then its URL, and the CHECK_* counts. An open one that GitHub
# called ready is open here too, and is counted in CHECK_READY as well. One
# merged into another branch whose work has not reached the default branch
# yet, as its head has not, nor has the pull request below taken it there
# (forge_pulls), is below, counted in CHECK_BELOW, and waits as an open one
# does. A
# branch with no pull request is skipped, since the work
# did not change that repo. One that GitHub could not be asked about is
# counted in CHECK_FAILED, with the first why in CHECK_WHY, and said on
# stderr; CHECK_SIGN_IN is 1 for it when gh needs signing in. An open one
# that the card's lines of the behind file name, as behind its default
# branch, is counted in CHECK_BEHIND as well.
#   merges_pulls <the card's lines of forge_pulls> [<the card's lines of the behind file>]
merges_pulls() {
  local key state rest
  CHECK_OPEN=0 CHECK_CLOSED=0 CHECK_MERGED=0 CHECK_CONFLICT=0 CHECK_FAILED=0
  CHECK_READY=0 CHECK_BELOW=0 CHECK_SIGN_IN=0 CHECK_WHY='' CHECK_BEHIND=0
  while read -r key state rest; do
    case $state in
      merged) CHECK_MERGED=$((CHECK_MERGED + 1)); say "merged $rest" ;;
      below) CHECK_BELOW=$((CHECK_BELOW + 1)); say "below $rest" ;;
      closed) CHECK_CLOSED=$((CHECK_CLOSED + 1)); say "closed $rest" ;;
      conflict) CHECK_CONFLICT=$((CHECK_CONFLICT + 1)); say "conflict $rest" ;;
      open)
        CHECK_OPEN=$((CHECK_OPEN + 1))
        if [ -n "${2:-}" ] && awk -v u="$rest" '$2 == u { found = 1 } END { exit !found }' "$2" 2>/dev/null; then
          CHECK_BEHIND=$((CHECK_BEHIND + 1))
        fi
        say "open $rest"
        ;;
      ready) CHECK_OPEN=$((CHECK_OPEN + 1)); CHECK_READY=$((CHECK_READY + 1)); say "open $rest" ;;
      none) ;;
      *)
        CHECK_FAILED=$((CHECK_FAILED + 1))
        [ -n "$CHECK_WHY" ] || CHECK_WHY=$rest
        [ "$FORGE_SIGN_IN" = 0 ] || CHECK_SIGN_IN=1
        printf 'ocnus: could not ask %s for the %s of %s. Trying again at the next pass.\n' "$FORGE_NAME" "$FORGE_PULL" "$rest" >&2
        ;;
    esac
  done < "$1"
}

# Hold the question or the wake merges_gate gave a stacked slice at pr
# checking, ask or bare, till the end of the pass, when merges_held takes it
# up, in merges/<space>/<card>.held: the kind and the id of the pr checking
# hand-off, the URLs of the open pull requests, then a line for each, head,
# its URL and the commit its checks were on, or - , and, for bare, a line
# for each of MERGES_BARE's, bare, its URL and its commit.
#   merges_hold <space> <card ID, in upper case> <the pr checking hand-off's id> <the checks file>
merges_hold() {
  local space=$1 card=$2 id=$3 checks=$4 url='' u='' sum='' head='' lines=''
  for url in $MERGES_OPEN; do
    head=-
    if [ -f "$checks" ]; then
      while read -r u sum head _; do [ "$u" != "$url" ] || break; head=-; done < "$checks"
    fi
    lines="${lines}head $url ${head:--}"$'\n'
  done
  if [ "$MERGES_GATE" = bare ]; then
    while read -r url head; do
      [ -z "$url" ] || lines="${lines}bare $url $head"$'\n'
    done <<< "$MERGES_BARE"
  fi
  merges_write "$space/$card.held" "$MERGES_GATE $id"$'\n'"$MERGES_OPEN"$'\n'"${lines%$'\n'}"
}

# Take up each question or wake held this pass (merges_hold), once the stack
# pass's follow has run: it is asked, or the agent woken, as merges_checking
# would have, only while the card's latest hand-off is still the pr checking
# it was held for, the forge still has each open pull request's branch at the
# commit its checks were on, the task's worktrees of those branches are at
# those commits, and
# each branch the slice sits on is one it holds the newest commit of
# (stack_current), so that a slice the follow moved, one a turn of the pass
# moved after it was held, and one whose base the follow moved without it,
# as when its rebase conflicts, waits for the checks on its new head at a
# later pass. Each held file goes, whatever becomes of it.
#   merges_held
merges_held() {
  local f space card dir='' tdir kind id urls wants bare url head heads sha i ok last='' low
  for f in "$ENT_HOME"/merges/*/*.held; do
    [ -f "$f" ] || continue
    card=${f##*/} card=${card%.held} space=${f%/*} space=${space##*/}
    kind='' id='' urls=''
    { read -r kind id; read -r urls; } < "$f" || true
    wants=$(awk 'NR > 2 && $1 == "head" { print $2, $3 }' "$f")
    bare=$(awk 'NR > 2 && $1 == "bare" { print $2, $3 }' "$f")
    rm -f "$f"
    merges_latest "$space" "$card"
    [ -n "$id" ] && [ "$MERGES_LATEST" = "$id pr checking" ] || continue
    dir=''
    [ ! -d "$SPACES/$space" ] || dir=$(cd -P "$SPACES/$space" && pwd) || dir=''
    [ -n "$dir" ] || continue
    tdir=$(task_folder "$dir" "$card" 2>/dev/null) || continue
    task_worktrees "$dir" "$tdir" "$card" || continue
    # The head of each of the task's branches on the forge, now, which its
    # worktree has to be at too, as a follow whose push was refused leaves it
    # otherwise. A branch the forge does not have is a repo the work did not
    # change, which has no pull request, as the pr step pushes no other.
    heads=' ' ok=1 i=0
    while [ "$i" -lt "${#TASK_WTS[@]}" ]; do
      sha=$(git -C "${TASK_WTS[i]}" ls-remote origin "refs/heads/${TASK_BRANCHES[i]}" </dev/null 2>/dev/null) || { ok=0; break; }
      sha=${sha%%[[:space:]]*}
      if [ -n "$sha" ]; then
        [ "$(git -C "${TASK_WTS[i]}" rev-parse HEAD 2>/dev/null)" = "$sha" ] || { ok=0; break; }
        heads="$heads$sha "
      fi
      i=$((i + 1))
    done
    while read -r url head; do
      [ -n "$url" ] && [ "$head" != - ] || continue
      case $heads in *" $head "*) ;; *) ok=0 ;; esac
    done <<< "$wants"
    # And each branch it sits on, as the follow has left it: one the follow
    # moved without moving the slice, as when its rebase conflicts, is a
    # change the slice does not hold yet (stack_current).
    [ "$ok" = 0 ] || stack_current "$space" "$dir" "$card" || ok=0
    if [ "$ok" = 0 ]; then
      say "$card in '$space': a branch of its pull requests, or one it sits on, moved in this pass, so the checks on its new head are waited for"
      continue
    fi
    [ "$space" = "$last" ] || { last=$space; agents_read "$space" "$dir"; }
    case $kind in
      ask)
        [ "$AGENTS_ON" = 1 ] || continue
        low=$(printf '%s' "$card" | tr '[:upper:]' '[:lower:]')
        card_seen "$card" "$low" pr
        case $AGENT_SEEN in
          closed | none | idle | done) merges_ask "$space" "$card" "$id" "$urls" || true ;;
        esac
        ;;
      bare) MERGES_BARE=$bare; merges_bare_wake "$space" "$card" "$(woke_file "$space" "$card")" ;;
    esac
  done
  return 0
}

# A card whose pull requests wait on their checks, pr checking: once every
# check on its open ones has passed, and none is behind its default branch,
# whose checks run again once it is brought up to date, the human is asked to
# merge them (merges_ask), while its agent is not at work. Once one has shown
# no check for MERGES_NO_CHECKS seconds, and every other has passed, its agent
# is woken to say that the whole suite was not run on it, then ask the human
# itself (merges_bare_wake). It fails, doing nothing more, for a card whose
# latest hand-off is not pr checking, or whose open pull requests are not all
# waiting on their checks alone, and forgets the note of a pull request with
# no check for one that is no longer pr checking. Given the space's folder,
# for a slice on the open branch of the slice below, it asks and wakes only
# once each of its branches holds the newest commit of the branch it sits on
# (stack_current), and then not at once: the question or the wake is held
# till the end of the pass (merges_hold), after the stack pass's follow,
# which may yet move the slice onto a change carried up the stack from
# further down, so that none is asked about on the checks of the head the
# follow replaces.
#   merges_checking <space> <card> <the pass's scratch folder> <woke file> <update file> [<space's folder>]
merges_checking() {
  local space=$1 card=$2 scratch=$3 woke=$4 update=$5 dir=${6:-} low
  merges_latest "$space" "$card"
  if [ "${MERGES_LATEST#* }" != 'pr checking' ]; then
    rm -f "$ENT_HOME/merges/$space/$card.bare"
    return 1
  fi
  [ "$CHECK_OPEN" -gt 0 ] && [ "$CHECK_FAILED" = 0 ] && [ "$CHECK_BEHIND" = 0 ] && [ ! -s "$update" ] || return 1
  merges_gate "$space" "$card" "$scratch/check" "$scratch/checks"
  [ "$MERGES_GATE" = wait ] || [ -z "$dir" ] || stack_current "$space" "$dir" "$card" || return 0
  if [ "$MERGES_GATE" != wait ] && [ -n "$dir" ]; then
    merges_hold "$space" "$card" "${MERGES_LATEST%% *}" "$scratch/checks"
    return 0
  fi
  case $MERGES_GATE in
    ask)
      [ "$AGENTS_ON" = 1 ] || return 0
      low=$(printf '%s' "$card" | tr '[:upper:]' '[:lower:]')
      card_seen "$card" "$low" pr
      case $AGENT_SEEN in
        closed | none | idle | done) merges_ask "$space" "$card" "${MERGES_LATEST%% *}" "$MERGES_OPEN" || true ;;
      esac
      ;;
    bare) merges_bare_wake "$space" "$card" "$woke" ;;
  esac
  return 0
}

# One card's turn in a pass, once GitHub has been asked about every card:
# record its merge when every pull request has merged and its agent is not
# busy, wake its agent when one is closed or in conflict, or when the checks
# of an open one failed, ask the human to merge a card at pr checking once
# every check has passed, or wake its agent once one has shown no check for
# 3 minutes, merge them when every one is ready, or the rest of a card half
# merged are, its space has auto merge on and the card waits on its merge
# question (automerge_card, in automerge.sh), which a card at pr checking
# does from the pass after the one that asked it, or leave it for a later
# pass. A stacked card whose slice below has merged is the stack
# pass's (stack_move, in stack.sh): it moves its pull requests onto the
# default branch, or wakes its agent to, and the card is left for the next
# pass, but for a pull request closed. So is a conflict of a stacked card
# still on the slice below's branch: it comes of a change pushed below, which
# the stack pass brings in, or wakes its agent for (stack_follow). So is the
# bottom slice of a stack on GitHub behind its default branch, which the
# stack pass brings up to date with it, or wakes its agent to. Else each
# pull request GitHub says is behind its default branch is brought up to
# date, and the merge GitHub made taken into the worktree (behind_pass, in
# behind.sh). A card
# with no lines of forge_pulls is one that GitHub was not asked about, as
# one with no task on this machine. MERGES_SAW is what it saw, for the
# card's file.
#   merges_check <space> <card> <the card's lines of forge_pulls> <a folder for its check> <the space's folder> <the card's lines of the behind file>
merges_check() {
  local space=$1 card=$2 pulls=$3 scratch=$4 dir=$5 behind=$6 low state url urls='' woke update reset said
  MERGES_SAW=none
  woke=$(woke_file "$space" "$card")
  update=$(behind_file "$space" "$card")
  [ -s "$pulls" ] || return 0
  merges_pulls "$pulls" "$behind" > "$scratch/check"
  merges_saw "$scratch/check" "$behind" "$update" "$scratch/checks"
  # The pull requests seen, and those whose checks run or failed, for `task
  # asks`.
  if [ -s "$scratch/check" ]; then
    merges_write "$space/$card.pulls" "$(cat "$scratch/check")"
    if [ -n "$MERGES_CHECKS" ]; then
      merges_write "$space/$card.checks" "$MERGES_CHECKS"
    else
      rm -f "$ENT_HOME/merges/$space/$card.checks"
    fi
  fi
  woke_keep "$woke" "$scratch/check" "$scratch/checks"
  # A stacked card whose slice below has merged is the stack pass's: it moves
  # its pull requests into the default branch, or wakes its agent to, so a
  # conflict that comes of the old base wakes it no more than once. One still
  # on the slice below's branch is the stack pass's too, for a conflict that
  # comes of a change below. Yet the wait for the checks of one the stack
  # pass only linked, still on the open branch of the slice below, is this
  # pass's, while none of its pull requests is in conflict: a check that
  # failed wakes its agent, and once every check has passed the human is
  # asked (merges_checking). One the stack pass moved, pushed or woke in
  # this pass is left to the next, which reads the checks of its new head.
  if [ "$CHECK_OPEN" -gt 0 ] || [ "$CHECK_CONFLICT" -gt 0 ]; then
    stack_move "$space" "$dir" "$card" "$pulls"
    if [ "$STACK_TOOK" = 1 ] && [ "$CHECK_CLOSED" = 0 ]; then
      [ "$STACK_LINKED" = 1 ] && [ "$CHECK_CONFLICT" = 0 ] || return 0
      merges_latest "$space" "$card"
      [ "${MERGES_LATEST#* }" = 'pr checking' ] || return 0
      merges_failing "$scratch/check" "$scratch/checks" > "$scratch/failing"
      ! merge_wake_agent "$space" "$card" "$scratch/check" "$woke" "$scratch/failing" || return 0
      merges_checking "$space" "$card" "$scratch" "$woke" "$update" "$dir" || true
      return 0
    fi
  fi
  if [ "$CHECK_CLOSED" -gt 0 ] || [ "$CHECK_CONFLICT" -gt 0 ]; then
    merge_wake_agent "$space" "$card" "$scratch/check" "$woke" || true
    return 0
  fi
  # An open pull request whose checks failed, once none of them runs: a pass
  # that wakes the agent for it does no more for the card.
  if [ "$CHECK_OPEN" -gt 0 ]; then
    merges_failing "$scratch/check" "$scratch/checks" > "$scratch/failing"
    ! merge_wake_agent "$space" "$card" "$scratch/check" "$woke" "$scratch/failing" || return 0
  fi
  # Each pull request behind its default branch, and each merge GitHub made
  # for one that the worktree has not taken yet.
  if [ "$CHECK_BEHIND" -gt 0 ] || [ -s "$update" ]; then
    behind_pass "$space" "$dir" "$card" "$pulls" "$behind" "$scratch/check" "$scratch/checks"
    merges_saw "$scratch/check" "$behind" "$update" "$scratch/checks"
  fi
  # A card whose pull requests wait on their checks is done with here.
  ! merges_checking "$space" "$card" "$scratch" "$woke" "$update" || return 0
  # Every pull request open and ready, or the rest of a card half merged,
  # ready: in a space with auto merge on, the watch merges them itself, and
  # the next pass records the merge.
  if [ "$MERGES_SAW" = ready ] || automerge_rest; then
    automerge_card "$space" "$dir" "$card" "$scratch"
    return 0
  fi
  [ "$CHECK_OPEN" = 0 ] && [ "$CHECK_CLOSED" = 0 ] && [ "$CHECK_CONFLICT" = 0 ] &&
    [ "$CHECK_FAILED" = 0 ] && [ "$CHECK_BELOW" = 0 ] && [ "$CHECK_MERGED" -gt 0 ] || return 0
  # Who is in the task's tab, read once the pull requests have merged.
  [ "$AGENTS_ON" = 1 ] || return 0
  low=$(printf '%s' "$card" | tr '[:upper:]' '[:lower:]')
  card_seen "$card" "$low" pr
  case $AGENT_SEEN in
    closed | none | idle | done) ;;
    *) return 0 ;;
  esac
  while read -r state url; do
    [ "$state" != merged ] || urls=${urls:+$urls }$url
  done < "$scratch/check"
  # While Linear's rate limit holds, the merge waits for it to reset, and
  # the card waits on its merge until then: recorded now, its attachment
  # and its move to Done would only be kept, for this watch to make once the
  # limit resets (kept_write and kept_try, in linear-kept.sh), so a card
  # started here over another machine's approval would stay that machine's
  # until then (LAB-666).
  reset=$(linear_limited_until)
  if [ -n "$reset" ]; then
    said=$(linear_limit_said "$reset")
    say "$card in '$space': every $FORGE_PULL has merged, but ${said%.}, so the merge is recorded once it resets"
    return 0
  fi
  merge_record "$space" "$card" "$urls"
}

# The lines of $1 that are lines of $2 too, in $1's order, but for an empty
# one: the cards of a pass that holder_watch kept, as it prints them.
#   merges_kept <the cards> <the cards kept>
merges_kept() {
  local line=''
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    case $'\n'$2$'\n' in *$'\n'"$line"$'\n'*) printf '%s\n' "$line" ;; esac
  done <<< "$1"
}

# ocnus's watch on the merges: `task merges`, which merges_wake starts in
# its terminal. A pass asks GitHub about the pull requests of every card that
# waits on its merge, and about the branches below each open stack
# (stack_asks, in stack.sh), in one call (forge_pulls), then checks each
# card in turn, then wakes the agent of each slice above a pull request
# closed without merging (stack_closed), then the agent of each slice that
# waits for the pull request below to open, once it is, or once it may
# never open (stack_waits), then
# brings each stacked slice onto a change pushed below it (stack_follow);
# then it sleeps a minute and runs
# itself again, until no card waits, no stack is open (stack_open) and no
# slice's wait for the pull request below is left to wake (stack_waits_left).
# Before that, a pass leaves out each card another machine holds now, of
# those that wait on their merge, the slices that wait for the pull request
# below and the slices of each open stack, as once another machine took
# the stack from this one (holder_watch, in linear-holder.sh), then runs the chain's
# catch-up when one is due (ready_pass), then the stack pass's starts
# (stack_starts, in stack.sh), then the retries of each agent that hit an
# error waiting can fix (retry_pass, in retry.sh), then the tries for each
# agent that looks hung (hang_pass), then the writes Linear refused that are
# kept and due (kept_pass, in linear-kept.sh), and it runs on while a retry
# is left (retry_left), a try is (hang_left) or a write is kept (kept_left),
# sleeping only until the next when that comes sooner than a minute
# (merges_pause).
# With --wake it only wakes the watch, as the launchd agent has it do every
# minute (merges_wake), and says nothing.
task_merges() {
  local once=0
  [ "$#" -le 1 ] || die "$MERGES_USAGE"
  case ${1:-} in
    --once) once=1 ;;
    --wake) merges_wake; return 0 ;;
    '') ;;
    *) die "$MERGES_USAGE" ;;
  esac
  # Each Linear request the watch sends, and the commands it runs send, is
  # counted as the watch's (linear-usage.sh). An agent it starts names
  # itself, as profile_args has it.
  export OCNUS_CALLER=watch
  have_sqlite || die "$SQLITE is not installed, so no hand-offs are recorded on this machine."
  forge_cli ||
    die "$FORGE_CLI is not installed, so $FORGE_NAME cannot be asked about the ${FORGE_PULL}s. Install it ($FORGE_CLI_URL), sign in with: $FORGE_LOGIN"
  command -v jq >/dev/null 2>&1 || die "jq is not installed, so ${FORGE_NAME}'s answers cannot be read. Install it."
  trap 'exit 0' HUP TERM

  local waiting waits='' kept='' stacked='' all=''
  waiting=$(merges_waiting) || die "could not read the hand-offs in $STORE. It may not be ocnus's store."
  # Every card that waits on its merge, those another machine holds among
  # them, whose .holder files merges_tidy keeps.
  all=$waiting
  # The slices whose pr step waits for the pull request below, as
  # merges_waiting prints a card (stack_waits_rows, in stack.sh).
  waits=$(stack_waits_rows | cut -d $'\x1f' -f 1,2) || waits=''
  # The slices whose stack is open here (stack_cards, in stack.sh), at
  # whatever step, which another machine may have taken whole, as from a
  # machine that is lost (task_pickup --take, in handover.sh).
  stacked=$(stack_cards 2>/dev/null) || stacked=''
  # A card another machine has taken since is that machine's to watch: one
  # question to Linear for every card that waits, on its merge or for the
  # pull request below, and every slice of an open stack, and each another
  # machine holds is recorded as handed over here and left out
  # (linear-holder.sh). The stack pass follows, wakes and keeps the watch
  # running for the slices left in alone (stack_closed, stack_waits,
  # stack_follow and stack_waits_left), as stack_cards no longer lists one
  # recorded as handed over. Each card is asked about once, though it is in
  # more than one of them: holder_watch keeps a card it has just recorded
  # as handed over, should it come again.
  if [ -n "$waiting$waits$stacked" ]; then
    kept=$(holder_watch "$(awk 'length && !seen[$0]++' <<< "$waiting"$'\n'"$waits"$'\n'"$stacked")")
    waiting=$(merges_kept "$waiting" "$kept")
    waits=$(merges_kept "$waits" "$kept")
  fi
  merges_tidy "$waiting" "$all"
  stack_tidy "$waiting"
  # The catch-up, when one is due, whether or not a card waits on its merge.
  ! ready_due || ready_pass
  # The slices that start on a slice past its review step, with stacking on.
  ! stack_due || stack_starts
  # Each agent that hit an error waiting can fix, once its retry is due.
  retry_pass
  # Each agent that looks hung, once its try is due.
  hang_pass
  # Each write Linear refused that is kept, once it is due (linear-kept.sh).
  kept_pass
  # With no card waiting on its merge, it runs on while a stack is open, a
  # slice's wait for the pull request below has not woken its agent yet, a
  # retry is left, a try for a hung agent is or a write is kept.
  [ -n "$waiting" ] || stack_open || stack_waits_left "$waits" || retry_left || hang_left || kept_left || return 0
  merges_write .alive "$(date +%s)"

  local scratch sep=$'\x1f' space card last='' dir='' tdir i j how note spaces=() cards=() dirs=()
  scratch=$(mktemp -d) || die "could not make a folder for ${FORGE_NAME}'s answers."
  # shellcheck disable=SC2064
  trap "rm -rf $(sh_quote "$scratch")" EXIT
  # The branch of each worktree of each card's task, a line each, keyed by
  # the card's place in the pass, for the one call to GitHub. A card with no
  # task here is passed over.
  : > "$scratch/branches"
  while IFS=$sep read -r space card; do
    [ -n "$card" ] || continue
    if [ "$space" != "$last" ]; then
      last=$space dir=''
      [ ! -d "$SPACES/$space" ] || dir=$(cd -P "$SPACES/$space" && pwd) || dir=''
    fi
    i=${#cards[@]}
    spaces+=("$space") cards+=("$card") dirs+=("$dir")
    [ -n "$dir" ] || continue
    tdir=$(task_folder "$dir" "$card" 2>/dev/null) || continue
    task_worktrees "$dir" "$tdir" "$card" || continue
    for ((j = 0; j < ${#TASK_WTS[@]}; j++)); do
      printf '%s\n' "$i$sep${TASK_WTS[j]}$sep${TASK_BRANCHES[j]}" >> "$scratch/branches"
    done
  done <<< "$waiting"
  # The stack pass's part of the call: the branches below each open stack.
  stack_asks "$scratch/below" >> "$scratch/branches"
  : > "$scratch/pulls"
  FORGE_SIGN_IN=0 FORGE_CALL_WHY='' FORGE_SIGN_IN_WITH=''
  if [ -s "$scratch/branches" ]; then
    forge_pulls "$scratch" < "$scratch/branches" > "$scratch/pulls"
    if [ "$FORGE_SIGN_IN" = 0 ]; then
      :
    elif [ -n "$FORGE_SIGN_IN_WITH" ]; then
      # One host of the forge's refused its sign-in, as a GitLab of your own:
      # only the pull requests there cannot be seen.
      say "ocnus: $FORGE_CLI needs signing in: $FORGE_CALL_WHY, so the ${FORGE_PULL}s there cannot be seen. Sign in with: $FORGE_SIGN_IN_WITH" >&2
    else
      say "ocnus: $FORGE_CLI needs signing in to $FORGE_NAME: it is signed out, or $FORGE_NAME refused its token, so no card's ${FORGE_PULL}s can be seen. Sign in with: $FORGE_LOGIN" >&2
    fi
  fi
  # What the call found of the forge's tool, for status: left while a call
  # fails as a whole, and gone once one works or none is made.
  if [ -n "$FORGE_CALL_WHY" ]; then
    how=failed
    [ "$FORGE_SIGN_IN" = 0 ] || how=sign-in
    note="$(date +%s) $how $(plain_note "$FORGE_CALL_WHY")"
    [ "$how" != sign-in ] || [ -z "$FORGE_SIGN_IN_WITH" ] || note="$note"$'\n'"$(plain_note "$FORGE_SIGN_IN_WITH")"
    merges_write .gh "$note"
  else
    rm -f "$ENT_HOME/merges/.gh"
  fi
  last=''
  for ((i = 0; i < ${#cards[@]}; i++)); do
    space=${spaces[i]} card=${cards[i]} dir=${dirs[i]}
    [ -n "$dir" ] || continue
    # The space's tabs, read once for its cards.
    [ "$space" = "$last" ] || { last=$space; agents_read "$space" "$dir"; }
    grep "^$i " "$scratch/pulls" > "$scratch/card" || true
    # The card's pull requests that the forge saw behind its default branch.
    grep "^$i " "$scratch/behind" > "$scratch/card.behind" 2>/dev/null || true
    merges_check "$space" "$card" "$scratch/card" "$scratch" "$dir" "$scratch/card.behind" || true
    merges_write "$space/$card" "$(date +%s) $MERGES_SAW"
  done
  # The agent of each slice above a pull request closed without merging.
  stack_closed "$scratch/below" "$scratch/pulls" "$waits"
  # The agent of each slice that waits for the pull request below to open.
  stack_waits "$scratch/below" "$scratch/pulls" "$scratch/branches" "$waits"
  rm -rf "$scratch"
  trap - EXIT
  # Each stacked slice onto a change pushed below it, the slice below first,
  # once the cards' turns have moved any onto the default branch.
  stack_follow "$waits"
  # Each question or wake held for a stacked slice, once the follow is done.
  merges_held
  [ "$once" = 0 ] || return 0
  sleep "$(merges_pause)" || exit 0
  exec "$REPO/cli/ocnus" task merges
}

# `task merged`: record a card's merge that ocnus's watch did not see, as one
# it left alone since Linear said another machine held the card, and finish
# its task, as the watch would have. It is made of the watch's own pieces: it
# finds the task's branches (task_worktrees), asks the forge about their pull
# requests in one call (forge_pulls, read by merges_pulls), reads the task's
# tab (agents_read, card_seen), then merge_record does the rest, with hand:
# the human's answer, pr done with merged next naming each pull request, the
# card's attachment in Linear (holder_sync), the move to Done (merge_linear),
# the task finished (merge_finish) and the chain (merge_chain). It does
# not ask Linear who holds the card. It refuses, naming why, and records and
# removes nothing, when the card's latest hand-off is not pr needs-human or
# pr checking, it has no task here or a worktree is not on a branch, a pull
# request is open, merged only into the branch below, closed without merging
# or in conflict, naming each, the forge could not be asked, no pull request
# is found on any of its branches, it runs in a terminal of the card's tab,
# or its agent is at work in its tab, or while Linear's rate limit holds
# (linear_limited_until), saying when it resets, as the watch waits it out
# before it records a merge. With
# no tab to read, as with herdr-core and the app both down, no agent can be
# at work in one, so the tab is taken for closed.
#   task_merged <space> <card>
task_merged() {
  local name=${1:-} card=${2:-} dir tdir low scratch sep=$'\x1f' j state url urls='' bad='' nothing latest='' tab='' terms='' t=''
  local reset said
  local usage='usage: ocnus task merged <space> <card>'
  nothing='Nothing was recorded or removed.'
  [ -n "$name" ] || die "$usage"
  dir=$(space_dir "$name")
  [ -n "$card" ] ||
    die "which card? Usage: ocnus task merged $name <card>, like: ocnus task merged $name ABC-122"
  [[ $card =~ $CARD_RE ]] || die "'$card' is not a card ID like ABC-122."
  [ "$#" -le 2 ] || die "$usage"
  card=$(printf '%s' "$card" | tr '[:lower:]' '[:upper:]')
  have_sqlite || die "$SQLITE is not installed, so no hand-offs are recorded on this machine. $nothing"
  forge_cli ||
    die "$FORGE_CLI is not installed, so $FORGE_NAME cannot be asked about the ${FORGE_PULL}s. Install it ($FORGE_CLI_URL), sign in with: $FORGE_LOGIN. $nothing"
  command -v jq >/dev/null 2>&1 || die "jq is not installed, so ${FORGE_NAME}'s answers cannot be read. Install it. $nothing"

  # Only a card that waits on its merge, as the watch reads one. With no
  # store, nothing is asked of sqlite3, which would make an empty file in its
  # place that task log could not read, as merges_waiting leaves it.
  [ -e "$STORE" ] || die "$card has no hand-offs in '$name', so it does not wait on its merge. $nothing"
  latest=$(store "$STORE" "select step || ' ' || status from handoffs
    where space = $(sql_str "$name") and card = $(sql_str "$card") order by id desc limit 1;" 2>/dev/null) ||
    die "could not read the hand-offs in $STORE. It may not be ocnus's store. $nothing"
  case $latest in
    'pr needs-human' | 'pr checking') ;;
    '') die "$card has no hand-offs in '$name', so it does not wait on its merge. $nothing" ;;
    'pr done') die "$card's latest hand-off is pr done: its merge is recorded already. $nothing" ;;
    *) die "$card's latest hand-off is $latest, not the pr step's wait on its merge, pr needs-human or pr checking, so there is no merge to record. $nothing" ;;
  esac
  # Not while Linear's rate limit holds, as the watch waits it out too.
  reset=$(linear_limited_until)
  if [ -n "$reset" ]; then
    said=$(linear_limit_said "$reset")
    die "${said%.}, so the card's attachment there would be held back until it resets. Run this again once it resets. $nothing"
  fi
  tdir=$(task_folder "$dir" "$card") || exit 1
  task_worktrees "$dir" "$tdir" "$card" || die "$TASK_WHY $nothing"

  # Its pull requests, in one call, as a pass asks about them.
  scratch=$(mktemp -d) || die "could not make a folder for ${FORGE_NAME}'s answers. $nothing"
  # shellcheck disable=SC2064
  trap "rm -rf $(sh_quote "$scratch")" EXIT
  : > "$scratch/branches"
  for ((j = 0; j < ${#TASK_WTS[@]}; j++)); do
    printf '%s\n' "0$sep${TASK_WTS[j]}$sep${TASK_BRANCHES[j]}" >> "$scratch/branches"
  done
  FORGE_SIGN_IN=0 FORGE_CALL_WHY='' FORGE_SIGN_IN_WITH=''
  forge_pulls "$scratch" < "$scratch/branches" > "$scratch/pulls" || true
  merges_pulls "$scratch/pulls" > "$scratch/check" 2>/dev/null
  if [ "$CHECK_FAILED" -gt 0 ]; then
    if [ "$CHECK_SIGN_IN" = 1 ]; then
      die "could not ask $FORGE_NAME about $card's ${FORGE_PULL}s: $CHECK_WHY. Sign in with: ${FORGE_SIGN_IN_WITH:-$FORGE_LOGIN}. $nothing"
    fi
    die "could not ask $FORGE_NAME about $card's ${FORGE_PULL}s: $CHECK_WHY. $nothing"
  fi
  while read -r state url; do
    case $state in
      merged) urls=${urls:+$urls }$url ;;
      open) bad=${bad:+$bad; }"$url is open" ;;
      closed) bad=${bad:+$bad; }"$url was closed without merging" ;;
      conflict) bad=${bad:+$bad; }"$url is in conflict with its default branch" ;;
      below) bad=${bad:+$bad; }"$url has merged into the branch below, not into its default branch yet" ;;
    esac
  done < "$scratch/check"
  rm -rf "$scratch"
  trap - EXIT
  [ -z "$bad" ] || die "$card's ${FORGE_PULL}s have not all merged: $bad. $nothing"
  [ -n "$urls" ] ||
    die "$FORGE_NAME has no $FORGE_PULL on any of $card's branches, so there is no merge to record. $nothing"

  # Who is in the task's tab, as the watch reads it once the pull requests
  # have merged.
  agents_read "$name" "$dir"
  if [ "$AGENTS_ON" = 1 ]; then
    low=$(printf '%s' "$card" | tr '[:upper:]' '[:lower:]')
    # Not from a terminal of the card's tabs, as card_seen and merge_finish
    # find them: it would read itself as the card's agent, and finishing the
    # task would end it, as `task close` refuses to.
    while IFS=$sep read -r tab terms; do
      case $tab in "$low" | "$low"-*) ;; *) continue ;; esac
      for t in $terms; do
        [ "$t" != "${HC_TERMINAL_ID:-}" ] ||
          die "this runs in the tab of $card's task, $tab, in $t, so it would read itself as the card's agent and end itself with the task. Run it in another terminal. $nothing"
      done
    done <<< "$AGENT_TABS"
    card_seen "$card" "$low" pr
  else
    AGENT_SEEN=closed
  fi
  case $AGENT_SEEN in
    closed | none | idle | done) ;;
    *) die "$card's agent is $AGENT_SEEN in its tab, $AGENT_TAB, so it may be at work. Once its turn is over, or it has exited, run this again. $nothing" ;;
  esac
  merge_record "$name" "$card" "$urls" hand ||
    die "$card's latest hand-off changed while this ran, so it no longer waits on its merge. $nothing"
}

# How long to sleep after a pass, in seconds: MERGES_PAUSE, or less when a
# retry falls due sooner (retry_next, in retry.sh), a try for a hung agent
# does (hang_next), or a write Linear refused that is kept does (kept_next,
# in linear-kept.sh), so that it goes within a minute of its time, and at
# least a second.
merges_pause() {
  local next='' at='' pause=$MERGES_PAUSE
  for at in "$(retry_next || true)" "$(hang_next || true)" "$(kept_next || true)"; do
    [ -n "$at" ] || continue
    next=$((at - $(date +%s)))
    [ "$next" -ge "$pause" ] || pause=$next
  done
  [ "$pause" -ge 1 ] || pause=1
  printf '%s\n' "$pause"
}
