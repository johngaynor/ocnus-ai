# Tests for the guard on a worktree's copy of ocnus (cli/lib/guard.sh):
# that it runs the commands that read and stops the rest, that it acts on the
# machine when asked, and that the installed copy is never stopped. Sourced by
# test/run.sh.

BLOCK='step: build
status: done
next: review
summary: Built the export.'

# The hand-offs recorded in the case's store.
handoff_rows() { sqlite3 "$HOME/.config/ocnus/ocnus.db" 'select count(*) from handoffs' 2>/dev/null || true; }

# A repo at $1 with one commit on main and no origin.
plain_repo() {
  git init -q -b main "$1"
  git -C "$1" -c user.name=t -c user.email=t@t commit -q --allow-empty -m init
}

# A machine with something in each place ocnus changes: Herdr's links, the
# skills and the settings file, made by the usual copy's install, so that a
# refused command that changed them would show, a space with a repo and a
# team, a hand-off, a saved Linear key, Claude Code's own file, an agent, and
# stand-ins for hc and Linear. Linear has the card ABC-122, of type feat. Then
# every call to a stand-in so far is forgotten.
guard_machine() {
  claude_state
  "$E" install >/dev/null
  plain_repo "$HOME/Dev/api"
  space_made demo "$HOME/Dev/api"
  space_team_made demo ABC
  "$E" task handoff demo ABC-122 <<< "$BLOCK" >/dev/null || fail "could not record a hand-off to start from"
  saved_key
  stub claude
  stub hc
  stub_linear
  linear_answers "$(card_answer ABC-122 'Insert task here' feat)"
  rm -f "$TMP"/*-calls.log "$TMP/curl-stdin.log"
}

# Run the worktree's copy with the arguments given, and stdin as it is. It has
# to stop with the guard's message and leave the machine as it was: nothing
# changed under HOME, and nothing asked of Herdr, hc, Linear or the agent.
refused() {
  local before after out log
  as_worktree
  before=$(machine_snapshot)
  if out=$("$E" "$@" 2>&1); then fail "\`$*\` exited zero: $out"; fi
  case $out in
    "ocnus: this is the copy of ocnus in the worktree $REPO."*"OCNUS_LIVE=1"*) ;;
    *) fail "\`$*\` did not stop with the guard's message: $out" ;;
  esac
  after=$(machine_snapshot)
  [ "$after" = "$before" ] ||
    fail "\`$*\` changed the machine: $(diff <(printf '%s\n' "$before") <(printf '%s\n' "$after"))"
  for log in herdr hc curl claude; do
    [ ! -s "$TMP/$log-calls.log" ] || fail "\`$*\` called $log: $(cat "$TMP/$log-calls.log")"
  done
}

# --- what a worktree's copy refuses -----------------------------------------

# One case for each branch of is_read in cli/lib/guard.sh, each refusing
# every command of that branch that changes the machine.

# The top-level commands that change the machine: install and update link
# Herdr's mods and layouts and the skills.
case_guard_refuses_install_and_update() {
  guard_machine
  refused install
  refused update
  refused update --no-pull
}

# Making a space, adding a repo to one, opening one and setting its teams,
# and showing the Dashboard, which makes its folder and its Herdr space.
case_guard_refuses_space_changes() {
  guard_machine
  refused space new other
  plain_repo "$HOME/Dev/web"
  refused space add demo "$HOME/Dev/web"
  refused space open demo
  refused space team demo XYZ
  refused space automerge demo on
  refused space automerge demo off
  refused space automerge demo on --json
  refused space automerge --json
  refused space retry demo off
  refused space retry demo on
  refused space retry demo off --json
  refused space retry --json
  refused dashboard
}

# Serving the web page starts a server and changes what this machine serves
# to the tailnet, with any port or none, in a terminal or in the background
# with start, at login too, and stopping it ends them. Turning starting at
# login on or off writes or removes a launchd agent. Only web status, alone
# or with --json, reads.
case_guard_refuses_web() {
  guard_machine
  refused web
  refused web --port 4318
  refused web --port 0
  refused web start
  refused web start --port 4318
  refused web start --at-login
  refused web login on
  refused web login off
  refused web login
  refused web stop
  refused web stop --json
  refused web status --json extra
  refused web status extra
  refused web --json status
}

# Setting a profile changes the settings file, and the reviewer's file in
# Claude Code's agents folder. Only profile ls reads.
case_guard_refuses_profile_changes() {
  guard_machine
  refused profile set build effort high
  refused profile set reviewer model sonnet
  refused profile
  refused profile nonsense
}

# Saving a key, and the card skills' writes to Linear: a card's type, a
# section on stdin, making a card's slices and recording the cards that block
# a card, as sdlc-breakdown does once the card is approved, and moving a
# card, as sdlc-pr does once its pull requests are open. Whether archiving is
# on is read in a worktree; turning it on or off changes the settings file,
# so it is refused, and so is anything else after it.
case_guard_refuses_linear_changes() {
  guard_machine
  refused linear key <<< "lin_api_Other0123456789"
  refused linear type ABC-122 feat
  refused linear section ABC-122 Plan <<< "**Approach:** Build it."
  refused linear section ABC-122 Plan --replace <<< "**Approach:** Build it."
  refused linear section ABC-122 Review --replace <<< "Round 2, on api 3f2a91c. The tests pass."
  refused linear slices ABC-122 <<< "1. Staff can add a note
   A staff member can add a note to an order.
2. Staff can edit a note
   A staff member can change a note they wrote."
  refused linear block ABC-122 ABC-121
  refused linear comment ABC-122 <<< "The CSV export has to cover refunds too."
  refused linear relate ABC-122 ABC-140 ABC-141
  refused linear unrelate ABC-122 ABC-140
  refused linear new demo 'Export orders as CSV' <<< "Staff can download the orders they see."
  refused linear new demo --json --team ABC 'Export orders as CSV' <<< "Staff can download the orders they see."
  refused linear edit ABC-122 --title 'Export orders as CSV or Excel'
  refused linear edit ABC-122 --description <<< "Staff can download the orders they see."
  refused linear edit ABC-122 --title 'Export orders as CSV or Excel' --description <<< "Staff can download the orders they see."
  refused linear move ABC-122 review
  refused linear move ABC-122 started
  refused linear move ABC-122 done
  refused linear archive on
  refused linear archive off
  refused linear archive on --json
  refused linear archive nonsense
  # A team's map is read in a worktree too; setting a move, or clearing one,
  # changes the settings file, so it is refused, and so is the command with
  # no team.
  refused linear moves ABC prs-open 'Code Review'
  refused linear moves ABC prs-open leave
  refused linear moves ABC prs-open --clear
  refused linear moves ABC prs-open
  refused linear moves
  # A search only reads, but one with no words is no search, so it is
  # refused, with a space or --all.
  refused linear search demo
  refused linear search --all
  refused linear search
}

# Starting a card, starting its task, putting its write-up session away,
# handing it over, which pushes its work and writes Linear, in any form but
# its space and card, its space alone or --all, then --check, alone or with
# --json, which only reads,
# bringing a stacked slice's branches up to date, which rebases and pushes
# them, recording a hand-off, which leaves the store with the one it started
# with, ocnus's watch on the merges, which records them, answering a question,
# which types into an agent's terminal or merges on GitHub, the hook behind a
# permission prompt, which writes its question, the brief of a card's agent,
# which is a model call and keeps the brief it makes, recording a miss, which
# writes it to the store, replaying the misses, which fetches into the
# space's repos, makes worktrees there and makes model calls, recording a
# sweep of the space's flags, and starting the task's agent, from the
# task's folder, as its tab does.
case_guard_refuses_task_changes() {
  guard_machine
  refused task new demo ABC-122
  refused task start demo ABC-122
  refused task close demo ABC-122
  refused task handover demo ABC-122
  refused task handover demo ABC-122 --json
  refused task handover demo ABC-122 --json --check
  refused task handover --check demo ABC-122
  refused task handover demo ABC-122 --check --json extra
  refused task handover demo
  refused task handover --all
  refused task handover --all --json
  refused task handover demo --json --check
  refused task handover --all demo --check
  refused task handover --all --check --json extra
  refused task handover demo --check --json extra
  refused task restack demo ABC-122
  refused task take demo ABC-122
  refused task ready demo
  refused task handoff demo ABC-122 <<< "$BLOCK"
  refused task merges
  refused task merges --once
  refused task merges --wake
  refused task answer demo ABC-122 1 approve
  refused task answer demo ABC-122 1 merge
  refused task answer demo ABC-122 p0a1b2c3d allow
  refused task answer
  HC_TERMINAL_ID=t1 refused task hold demo ABC-122 \
    <<< '{"hook_event_name":"PermissionRequest","tool_name":"Bash","tool_input":{"command":"npm test"}}'
  refused task hold
  refused task brief demo ABC-122
  refused task brief demo ABC-122 --json
  refused task brief demo ABC-122 --refresh
  refused task brief demo ABC-122 --json --refresh
  refused task miss demo ABC-122 --at api/app/orders.py:31 --fix ABC-123
  refused task miss demo ABC-122 --at api/app/orders.py:31 --revert 1a2b3c4
  refused task miss
  refused task replay demo
  refused task replay demo ABC-122 --json
  refused task replay --all
  refused task swept demo 1
  refused task swept demo
  refused task shells demo ABC-122 --end 1
  refused task shells demo ABC-122 --end 1 --json
  refused task shells --end 1 demo ABC-122
  refused task shells demo --end 1
  refused task shells
  [ "$(handoff_rows)" = 1 ] || fail "the store has $(handoff_rows) hand-offs, not the one it started with"
  mkdir -p "$P/demo/tasks/abc-122-insert-task-here"
  cd "$P/demo/tasks/abc-122-insert-task-here" || return
  refused task build demo ABC-122
}

# Opening a pull request, updating one and closing one change it on the code
# host, so `pr open` and `pr close` are refused before gh is asked anything,
# and so is `pr` alone, or with any other word after it, such as merge, which
# ocnus has no command for. `pr check`, `pr view` and `pr diff` only read:
# case_guard_runs_the_pr_reads runs them.
case_guard_refuses_pr_open_and_close() {
  guard_machine
  stub_gh
  echo 'Builds ABC-122.' > "$TMP/body.md"
  refused pr open demo ABC-122 api --base main --title 'feat: x' --body-file "$TMP/body.md"
  refused pr close https://github.com/acme/api/pull/7
  refused pr merge https://github.com/acme/api/pull/7
  refused pr
  [ "$(gh_count)" = 0 ] || fail "a refused pr command asked gh: $(gh_calls)"
}

# Setting how the test runs use the processors changes the settings file, so
# `tests share` and `tests queue` are refused, and so is anything else after
# it. Only `tests`, `tests ls` and `tests fast`, each alone or with --json,
# read: `tests fast <card> on|off` changes the file, so it is refused. `tests
# run` records a test run in the host's readings, so it is refused too.
case_tests_is_refused_in_a_worktree() {
  guard_machine
  refused tests share
  refused tests queue
  refused tests fast LAB-548 on
  refused tests fast LAB-548 off
  refused tests fast LAB-548
  refused tests fast --json --json
  refused tests queue --json
  refused tests --json queue
  refused tests --json --json
  refused tests nonsense
  refused tests ls share
  refused tests ls --json --json
  refused tests run true
  refused tests run
}

# Turning the breakdown approval or the rebuild approval off or on changes
# the settings file, so `approval --breakdown off`, `approval --breakdown
# on`, `approval --rebuild off` and `approval --rebuild on` are refused, and
# so is anything else after it. Only `approval` alone, or with --json, reads.
case_approval_is_refused_in_a_worktree() {
  guard_machine
  refused approval --breakdown off
  refused approval --breakdown on
  refused approval --breakdown off --json
  refused approval --json --breakdown off
  refused approval --rebuild off
  refused approval --rebuild on
  refused approval --rebuild off --json
  refused approval --json --rebuild off
  refused approval nonsense
}

# Turning the chain off or on changes the settings file, so `chain off` and
# `chain on` are refused, and so is anything else after it. Only `chain`
# alone, or with --json, reads.
case_chain_is_refused_in_a_worktree() {
  guard_machine
  refused chain off
  refused chain on
  refused chain off --json
  refused chain --json off
  refused chain nonsense
}

# Turning stacking off or on changes the settings file, so `stack off` and
# `stack on` are refused, and so is anything else after it. Only `stack`
# alone, or with --json, reads.
case_stack_is_refused_in_a_worktree() {
  guard_machine
  refused stack off
  refused stack on
  refused stack on --json
  refused stack --json off
  refused stack nonsense
}

# Setting the update channel changes the settings file, so `channel release`
# and `channel next` are refused, and so is anything else after it. Only
# `channel` alone, or with --json, reads.
case_channel_is_refused_in_a_worktree() {
  guard_machine
  refused channel release
  refused channel next
  refused channel next --json
  refused channel --json release
  refused channel --json --json
  refused channel nonsense
}

# Choosing the forge changes the settings file, so `forge github` and
# `forge gitlab` are refused, and so is anything else after it. Only `forge`
# alone, or with --json, reads.
case_forge_is_refused_in_a_worktree() {
  guard_machine
  refused forge gitlab
  refused forge github
  refused forge gitlab --json
  refused forge --json github
  refused forge --json --json
  refused forge nonsense
}

# Setting the billing changes the settings file, and saving a key the env
# file, so `billing api`, `billing subscription` and `billing key` are
# refused, and so is anything else after it. `billing key --print` changes
# nothing, but it prints the saved key, so it is refused too. Only `billing`
# alone, or with --json, reads.
case_billing_is_refused_in_a_worktree() {
  guard_machine
  refused billing api
  refused billing subscription
  refused billing api --json
  refused billing --json api
  refused billing key
  printf '%s\n' sk-ant-api03-Guarded0123 > "$TMP/key"
  refused billing key < "$TMP/key"
  refused billing key --print
  refused billing nonsense
}

# Finding a space's Brainstorm chats starts one when none is running, and
# links the space's repos and trusts its folder first, and records the chats
# it finds, so `brainstorm` is refused, with --json or without, and for a
# space whose chat runs too. So are --new, which starts another chat,
# --close, which ends one, and --show, which records which one shows. So is
# each of them with --dashboard in the space's place, for the Dashboard's
# chats, which makes the Dashboard's folder and trusts it.
case_guard_refuses_brainstorm() {
  guard_machine
  refused brainstorm demo
  refused brainstorm demo --json
  refused brainstorm demo --new
  refused brainstorm demo --close chA --json
  refused brainstorm demo --show chA
  stub_core
  printf '%s\n' '{"terminals":[{"address":"t7","state":"live","labels":{"ocnus.brainstorm":"demo","ocnus.brainstorm.chat":"chA"}}]}' > "$TMP/hc-ls.json"
  rm -f "$TMP/hc-calls.log"
  refused brainstorm demo --json
  refused brainstorm demo --new --json
  refused brainstorm demo --close chA
  refused brainstorm demo --show chA --json
  refused brainstorm nope
  # The Dashboard's chats, which --dashboard starts, records and ends as
  # demo's are.
  refused brainstorm --dashboard
  refused brainstorm --dashboard --json
  refused brainstorm --dashboard --new --json
  refused brainstorm --dashboard --close chA
  refused brainstorm --dashboard --show chA --json
}

# Finding a space's Orchestrate chats starts one when none is running, as
# for its Brainstorm chats, and records the chats it finds, and may make
# the record again with a kind for each row, so `orchestrate` is refused,
# with --json or without, and for a space whose chat runs too, and so are
# --new, --close and --show. So is each of them with --dashboard in the
# space's place, for the Dashboard's Orchestrate chats, which makes the
# Dashboard's folder and trusts it. `admin` is refused the same, for the
# Admin chats, so a worktree's copy can't start one.
case_guard_refuses_orchestrate() {
  guard_machine
  local kind
  for kind in orchestrate admin; do
    rm -f "$TMP/hc-ls.json"
    refused "$kind" demo
    refused "$kind" demo --json
    refused "$kind" demo --new
    refused "$kind" demo --close chO --json
    refused "$kind" demo --show chO
    stub_core
    printf '{"terminals":[{"address":"t7","state":"live","labels":{"ocnus.brainstorm":"demo","ocnus.brainstorm.chat":"chO","ocnus.brainstorm.kind":"%s"}}]}\n' "$kind" > "$TMP/hc-ls.json"
    rm -f "$TMP/hc-calls.log"
    refused "$kind" demo --json
    refused "$kind" demo --new --json
    refused "$kind" demo --close chO
    refused "$kind" demo --show chO --json
    refused "$kind" nope
    # The Dashboard's chats of the kind, which --dashboard starts, records and
    # ends as it does a space's.
    refused "$kind" --dashboard
    refused "$kind" --dashboard --json
    refused "$kind" --dashboard --new --json
    refused "$kind" --dashboard --close chO
    refused "$kind" --dashboard --show chO --json
  done
}

# Saving a usage reading changes the usage file, and with its agent's words
# the cost file too, so `usage record`, which only an agent's statusLine
# runs, is refused, with the words or without, whatever is on stdin, and so
# is anything else after `usage`. Only `usage` alone, or with --json, reads.
case_usage_record_is_refused_in_a_worktree() {
  guard_machine
  local now
  now=$(date +%s)
  status_json 12 $((now + 3600)) 34 $((now + 86400)) > "$TMP/status.json"
  refused usage record < "$TMP/status.json"
  refused usage record < /dev/null
  refused usage record demo ABC-122 build subscription < "$TMP/status.json"
  refused usage record demo ABC-122 write-up api < "$TMP/status.json"
  refused usage --json record
  refused usage record --json
  refused usage nonsense
  [ ! -e "$(usage_file)" ] || fail "a refused usage record saved a reading: $(cat "$(usage_file)")"
  [ ! -e "$(cost_file)" ] || fail "a refused usage record made a cost file: $(cost_q 'select * from sessions;')"
}

# The guard lists what may run, so a command it does not know is refused,
# such as one added after it. `project` is no command, so its ls is not a
# read either.
case_guard_refuses_a_command_it_does_not_know() {
  guard_machine
  refused linear nonsense ABC-122
  refused task nonsense demo
  refused space nonsense
  refused project nonsense
  refused project ls
  refused nonsense
}

# A copy in a worktree git itself made is a worktree's copy.
case_guard_knows_a_worktree_git_made() {
  guard_machine
  plain_repo "$TMP/src"
  git -C "$TMP/src" worktree add -q -b wt "$TMP/wt"
  cp -R "$REPO/cli" "$REPO/herdr" "$REPO/skills" "$REPO/prompts" "$TMP/wt/"
  local before out
  before=$(machine_snapshot)
  if out=$("$TMP/wt/cli/ocnus" space new other 2>&1); then fail "space new exited zero: $out"; fi
  case $out in *"copy of ocnus in the worktree $TMP/wt."*) ;; *) fail "did not stop with the guard's message: $out" ;; esac
  [ "$(machine_snapshot)" = "$before" ] || fail "changed the machine"
}

# --- the snapshot refused takes ---------------------------------------------

# Fail, naming $1, unless the command in the rest of the arguments changes
# what machine_snapshot prints.
#   snapshot_sees <what> <command> [<arg>...]
snapshot_sees() {
  local what=$1 before
  shift
  before=$(machine_snapshot)
  "$@"
  [ "$(machine_snapshot)" != "$before" ] || fail "the snapshot did not see $what"
}

# machine_snapshot sees each change it saw when it started a cksum or a
# readlink for each file and link (LAB-565): a file's contents, at the same
# size, a link's target, and a file, a link or a folder added or removed. It
# starts the same programs for a home of 5 files as for one of 50, as
# stand-ins for the programs a snapshot could start log.
case_machine_snapshot_sees_each_change_with_a_few_programs() {
  local d=$HOME/snap p i first
  mkdir -p "$d"
  printf aaaa > "$d/file"
  printf bbbb > "$TMP/same-size"
  ln -s one "$d/link"
  [ "$(machine_snapshot)" = "$(machine_snapshot)" ] || fail "two snapshots of the same home differ"
  snapshot_sees "a file's contents changed at the same size" cp "$TMP/same-size" "$d/file"
  snapshot_sees "a link pointed elsewhere" ln -sfn two "$d/link"
  snapshot_sees "a file added" touch "$d/new-file"
  snapshot_sees "a file removed" rm "$d/new-file"
  snapshot_sees "a link added" ln -s one "$d/new-link"
  snapshot_sees "a link removed" rm "$d/new-link"
  snapshot_sees "a folder added" mkdir "$d/new-folder"
  snapshot_sees "a folder removed" rmdir "$d/new-folder"

  for p in perl find sort cksum readlink stat md5 md5sum shasum sha1sum xargs cat ls wc tr sed awk grep head tail; do
    printf '#!/usr/bin/env bash\necho %s >> "%s"\nPATH=/usr/bin:/bin exec %s "$@"\n' "$p" "$TMP/starts.log" "$p" | stand_in "$TMP/bin/$p"
  done
  rm -rf "$d" && mkdir "$d"
  for i in 1 2 3 4 5; do echo "$i" > "$d/f$i"; done
  : > "$TMP/starts.log"
  machine_snapshot > /dev/null
  first=$(< "$TMP/starts.log")
  [ -n "$first" ] || fail "a snapshot started none of the stand-ins"
  for i in $(seq 6 50); do echo "$i" > "$d/f$i"; done
  : > "$TMP/starts.log"
  machine_snapshot > /dev/null
  [ "$(< "$TMP/starts.log")" = "$first" ] ||
    fail "a home of 50 files started other programs than one of 5: $(diff <(echo "$first") "$TMP/starts.log")"
}

# --- what a worktree's copy runs --------------------------------------------

# One team's open statuses and one card in each, as Linear answers `task ls`,
# and the two cards, as it answers `linear search`.
TEAM_CARDS='{"data":{
  "teams":{"nodes":[{"key":"ABC"}]},
  "workflowStates":{"nodes":[
    {"name":"Backlog","type":"backlog","position":0,"team":{"key":"ABC"}},
    {"name":"In Progress","type":"started","position":1,"team":{"key":"ABC"}}]},
  "issues":{"nodes":[
    {"identifier":"ABC-2","title":"Second card","url":"https://linear.app/x/issue/ABC-2/second-card","createdAt":"2024-02-01T00:00:00.000Z","updatedAt":"2024-02-01T00:00:00.000Z","state":{"name":"In Progress","type":"started"}},
    {"identifier":"ABC-1","title":"First card","url":"https://linear.app/x/issue/ABC-1/first-card","createdAt":"2024-01-01T00:00:00.000Z","updatedAt":"2024-01-01T00:00:00.000Z","state":{"name":"Backlog","type":"backlog"}}],
    "pageInfo":{"hasNextPage":false,"endCursor":null}}}}'

# Every command that only reads, one to a line.
READS='help
status
space automerge demo
space automerge demo --json
space ls
space ls --json
space retry demo
space retry demo --json
space team demo
profile ls
profile ls --json
linear archive
linear archive --json
linear moves ABC
linear search demo card
linear search --all card
tests
tests --json
tests ls
tests ls --json
tests fast
tests fast --json
approval
approval --json
billing
billing --json
chain
chain --json
channel
channel --json
forge
forge --json
stack
stack --json
usage
usage --json
web status
web status --json
task ls demo
task ls demo --json
task ls --all
task ls --all --json
task log demo
task log demo --json
task log demo ABC-122
task log demo ABC-122 --json
task log --all
task log --all --json
task report demo 2026-11-01..2026-11-29
task report demo 2026-11-01..2026-11-29 --json
task report --all 2026-11-01..2026-11-29
task report --all 2026-11-01..2026-11-29 --json
task digest demo 2026-11-28
task digest demo 2026-11-28 --json
task digest --all 2026-11-28
task digest --all 2026-11-28 --json
task findings demo ocnus
task flags demo
task flags demo --json
task handover demo --check
task handover demo --check --json
task handover --all --check
task handover --all --check --json
task handover demo ABC-122 --check
task handover demo ABC-122 --check --json
task asks demo
task asks demo --json
task asks --all
task asks --all --json
task events demo ABC-122
task events demo ABC-122 --json
task stack demo ABC-122
task stack demo ABC-122 --json
task shells demo ABC-122
task shells demo ABC-122 --json'

# Run every read, and print what each printed and how it exited. How long a
# card has stood where it is, how old the usage reading is, how long ago a
# question was asked, the end of the step under way in a card's events, and
# the times of a card's Trace, whose stretch under way runs to now, count on
# from now, so they are left out. In the list of cards the card's total
# follows the time.
all_reads() {
  local r code
  while IFS= read -r r; do
    printf '$ ocnus %s\n' "$r"
    # shellcheck disable=SC2086
    "$E" $r 2>&1 && code=0 || code=$?
    printf '[exit %s]\n' "$code"
  done <<< "${1:-$READS}" |
    sed -E -e 's/ for [0-9][0-9dhms ]*(, |$)/ for (time)\1/' -e 's/"for":"[^"]*","seconds":[0-9]+/"for":(time)/g' \
      -e 's/read [0-9][0-9dhms ]* ago/read (time) ago/' -e 's/"age":"[^"]*"/"age":(time)/' \
      -e 's/(asked [0-9TZ:-]+, )[0-9][0-9dhms ]* ago/\1(time) ago/' \
      -e 's/("at":"[^"]*","seconds":)[0-9]+(,"summary")/\1(time)\2/g' \
      -e 's/"waiting":"waiting on the human for [^"]*"/"waiting":(time)/g' \
      -e 's/("end":")[^"]*(","open":true)/\1(time)\2/g' \
      -e 's/"seconds":[0-9]+,"took":"[^"]*"/"seconds":(time)/g' -e 's/"waited":[0-9]+,"waited_for":"[^"]*"/"waited":(time)/g' \
      -e 's/("end":")[^"]*(","clock")/\1(time)\2/g' -e 's/("kind":"(work|wait|both)","seconds":)[0-9]+/\1(time)/g'
}

# They print what the usual copy prints, and leave the machine exactly as it
# was, the hand-off store and the settings file included, but for the lines
# the request log gains for the requests they send Linear, which spend the
# key's requests as any other copy's do (linear-usage.sh): the log keeps
# every line it had, as it was.
case_guard_runs_the_reads_and_changes_nothing() {
  guard_machine
  # A build effort that is not the default, for `profile ls` to read.
  "$E" profile set build effort high >/dev/null || fail "could not set the build's effort to start from"
  linear_answers "$TEAM_CARDS"
  # ABC-122's tab is open, for `task log` to ask hc about.
  herdr_tabs abc-122-insert-task-here:t1
  # A usage reading, as an agent's statusLine saves one, for `usage` to read.
  local now
  now=$(date +%s)
  status_json 12 $((now + 3600)) 34 $((now + 86400)) | "$E" usage record || fail "could not save a usage reading to start from"
  # A question that waits on the human, for `task asks` to list.
  "$E" task handoff demo ABC-7 >/dev/null <<< 'step: build
status: needs-human
question: The export has two formats. Which one?
options: CSV | JSON' || fail "could not record a question to start from"
  rm -f "$TMP"/*-calls.log
  local usual worktree before log=$HOME/.config/ocnus/linear/requests logged
  usual=$(all_reads)
  as_worktree
  before=$(machine_snapshot)
  logged=$(cat "$log")
  worktree=$(all_reads)
  [ "$(machine_snapshot)" = "$before" ] ||
    fail "the reads changed the machine: $(diff <(printf '%s\n' "$before") <(machine_snapshot))"
  [ "$(head -n "$(grep -c '' <<< "$logged")" "$log")" = "$logged" ] && [ "$(wc -l < "$log")" -gt "$(grep -c '' <<< "$logged")" ] ||
    fail "the request log did not keep its lines and gain the reads' requests: $(cat "$log")"
  [ "$worktree" = "$usual" ] ||
    fail "a worktree's copy read otherwise: $(diff <(printf '%s\n' "$usual") <(printf '%s\n' "$worktree"))"
  case $usual in *'ABC-2  Second card'*'build done, then review'*'Built the export.'*) ;; *) fail "the reads did not show the cards and the hand-off: $usual" ;; esac
  case $usual in *'$ ocnus task ls --all'$'\n'"Open cards in 'demo'"*'  demo  ABC-2  Second card'*'"spaces":[{"space":"demo"'*) ;;
    *) fail "task ls --all did not list demo's cards: $usual" ;;
  esac
  case $usual in *'$ ocnus linear search demo card'$'\n''ABC-2  In Progress  Second card'*'$ ocnus linear search --all card'$'\n'"Cards in 'demo' with \"card\""$'\n''demo  ABC-2  In Progress  Second card'*) ;;
    *) fail "linear search did not list demo's cards: $usual" ;;
  esac
  case $usual in *'$ ocnus task log --all'$'\n'"Cards in 'demo' with hand-offs"*'demo  ABC-122 '*'"spaces":[{"space":"demo","cards":[{"space":"demo","card":'*) ;;
    *) fail "task log --all did not list demo's cards: $usual" ;;
  esac
  case $usual in *'$ ocnus task report demo 2026-11-01..2026-11-29'$'\n'"No card merged in 'demo' from 2026-11-01 00:00 to 2026-11-30 00:00 (2026-11-01..2026-11-29)."*'"spaces":["demo"],"period":"2026-11-01..2026-11-29"'*'"cards":[]'*) ;;
    *) fail "task report did not say no card merged in demo: $usual" ;;
  esac
  case $usual in *'$ ocnus task report --all 2026-11-01..2026-11-29'$'\n'"No card merged in any space from 2026-11-01 00:00"*) ;;
    *) fail "task report --all did not say no card merged in any space: $usual" ;;
  esac
  case $usual in *'$ ocnus task digest demo 2026-11-28'$'\n'"Nothing shipped in 'demo' on 2026-11-28."*'"spaces":["demo"],"day":"2026-11-28"'*'"cards":[]'*'$ ocnus task digest --all 2026-11-28'$'\n'"Nothing shipped in any space on 2026-11-28."*) ;;
    *) fail "task digest did not say nothing shipped in demo: $usual" ;;
  esac
  case $usual in *'$ ocnus task findings demo ocnus'$'\n'"No findings recorded on any card in the repo ocnus of 'demo'."$'\n''[exit 0]'*) ;;
    *) fail "task findings did not say no finding is recorded in demo's ocnus: $usual" ;;
  esac
  case $usual in *'$ ocnus task flags demo'$'\n'"No flags in 'demo', from every hand-off, since it has never been swept: nothing to propose."*'"space":"demo","since":null,"through":'*'"flags":[]'*) ;;
    *) fail "task flags did not say demo has no flags: $usual" ;;
  esac
  case $usual in *'$ ocnus task asks --all'$'\n'"Questions waiting on you in 'demo'"*'demo  ABC-7  choice  '*'"spaces":[{"space":"demo","questions":[{"space":"demo","id":'*) ;;
    *) fail "task asks --all did not list demo's question: $usual" ;;
  esac
  case $usual in *'$ ocnus linear archive'$'\n''Archiving is off'*'"archive":false'*) ;; *) fail "linear archive did not say archiving is off: $usual" ;; esac
  case $usual in *'$ ocnus linear moves ABC'$'\n'"Where team ABC's cards go in Linear at each move:"*'[exit 0]'*) ;;
    *) fail "linear moves did not show team ABC's moves: $usual" ;;
  esac
  case $usual in *'build     opus     high'*'"name":"build","model":"opus","effort":"high"'*) ;; *) fail "profile ls did not show the build at high: $usual" ;; esac
  case $usual in *'$ ocnus tests'$'\n''Test runs share the processors'*'"tests":"share"'*) ;; *) fail "tests did not say the test runs share: $usual" ;; esac
  case $usual in *'$ ocnus tests ls'$'\n''No test runs going. Test runs share'*'"note":"No test runs going","runs":[]'*) ;; *) fail "tests ls did not say no test run is going: $usual" ;; esac
  case $usual in *'$ ocnus approval'$'\n''The breakdown approval is on'*'The rebuild approval is on'*'"approval":{"breakdown":true,"rebuild":true}'*) ;;
    *) fail "approval did not say the breakdown approval and the rebuild approval are on: $usual" ;;
  esac
  case $usual in *'$ ocnus billing'$'\n''Billing is on the subscription'*'"billing":"subscription","key":false'*) ;; *) fail "billing did not say it is on the subscription: $usual" ;; esac
  case $usual in *'$ ocnus chain'$'\n''The chain is on'*'"chain":true'*) ;; *) fail "chain did not say the chain is on: $usual" ;; esac
  case $usual in *'$ ocnus channel'$'\n''The channel is release'*'"channel":"release"'*) ;; *) fail "channel did not say the channel is release: $usual" ;; esac
  case $usual in *'$ ocnus forge'$'\n''The forge is GitHub'*'"forge":"github"'*) ;; *) fail "forge did not say the forge is GitHub: $usual" ;; esac
  case $usual in *'$ ocnus stack'$'\n''Stacking is off'*'"stack":false'*) ;; *) fail "stack did not say stacking is off: $usual" ;; esac
  case $usual in *'$ ocnus task stack demo ABC-122'$'\n''ABC-122 is not stacked'*'"card":"ABC-122","below":null,"repos":[]'*) ;;
    *) fail "task stack did not say ABC-122 is not stacked: $usual" ;;
  esac
  case $usual in
    *'$ ocnus task handover demo ABC-122 --check'$'\n''ABC-122 cannot be handed over now:'*'has no task on this machine'*'[exit 0]'*'$ ocnus task handover demo ABC-122 --check --json'$'\n''{"card":"ABC-122","space":"demo","result":"refused"'*'[exit 0]'*) ;;
    *) fail "task handover --check did not say ABC-122, which has no task here, cannot be handed over: $usual" ;;
  esac
  case $usual in
    *'$ ocnus task handover demo --check'$'\n'"Cards in 'demo' and whether each can be handed over now"*'Refused:'*'  ABC-122  build done, then review'*'[exit 0]'*'$ ocnus task handover --all --check --json'$'\n''{"spaces":[{"space":"demo","cards":['*'{"card":"ABC-122","space":"demo","result":"refused"'*'[exit 0]'*) ;;
    *) fail "task handover --check did not list demo's cards: $usual" ;;
  esac
  case $usual in *'$ ocnus web status'$'\n''ocnus web is not serving the page.'*'$ ocnus web status --json'$'\n''{"serving":false,"url":null,"port":null,"login":false}'$'\n''[exit 0]'*) ;;
    *) fail "web status did not say the page is not serving: $usual" ;;
  esac
  case $usual in *'$ ocnus usage'$'\n''Claude usage limits, read (time) ago:'$'\n''  five-hour  12% used'*'"used":34'*) ;; *) fail "usage did not give the reading: $usual" ;; esac
  case $usual in *'ABC-7  choice  '*'asked '*', (time) ago, agent not running'*'    options: CSV | JSON'*'"kind":"choice","text":"The export has two formats. Which one?","options":["CSV","JSON"]'*) ;;
    *) fail "task asks did not list the question: $usual" ;;
  esac
  # `task log` asks Herdr whether it is running and what tabs it has open,
  # herdr-core which terminals are labelled with the space, and which run a
  # `task close` that waits, by their names, and hc what each of a card's
  # terminals is doing, and `status` asks herdr-core whether it is running.
  # Each of those only reads, and no read asks Herdr or hc for anything else.
  ! grep -Evx 'status|ls' "$TMP/herdr-calls.log" >/dev/null 2>&1 ||
    fail "a read asked Herdr for more than what it shows: $(grep -Evx 'status|ls' "$TMP/herdr-calls.log")"
  grep -qx 'get t1 --json' "$TMP/hc-calls.log" 2>/dev/null || fail "task log did not ask hc about the card's tab: $(hc_calls)"
  grep -qx 'server status --json' "$TMP/hc-calls.log" 2>/dev/null || fail "status did not ask herdr-core whether it is running: $(hc_calls)"
  ! grep -Evx 'get t1 --json|ls --json --label ocnus\.space=demo|ls --json|server status --json' "$TMP/hc-calls.log" >/dev/null 2>&1 ||
    fail "a read asked hc for more than what a terminal is doing: $(grep -Evx 'get t1 --json|ls --json --label ocnus\.space=demo|ls --json|server status --json' "$TMP/hc-calls.log")"
}

# A worktree's copy leaves the cache of Linear's answers as it is, with the
# cache on (linear-cache.sh): `task ls`, whose questions the cache serves,
# asks Linear and keeps no answer, and `status`, whose check of the key
# asks to change a card that cannot exist, empties nothing. Before, that
# check emptied the real cache, and made it when it was not there.
case_guard_leaves_the_cache_of_linears_answers_as_it_is() {
  guard_machine
  unset OCNUS_LINEAR_CACHE
  local cache=$HOME/.config/ocnus/linear/cache row before out
  mkdir -p "$cache"
  printf '%s\n{}\n' "$(date +%s)" > "$cache/kept.answer"
  as_worktree
  for row in status 'task ls demo --json'; do
    rm -f "$TMP/linear/count" "$TMP/curl-calls.log" "$TMP/linear/"*.json
    case $row in
      status) linear_answers '{"data":{"viewer":{"id":"u-1","name":"Ada Lovelace"}}}' "$NO_SUCH_CARD" ;;
      *) linear_answers "$TEAM_CARDS" ;;
    esac
    before=$(machine_snapshot)
    # shellcheck disable=SC2086
    out=$("$E" $row 2>&1) || true
    [ "$(machine_snapshot)" = "$before" ] ||
      fail "$row changed the machine: $(diff <(printf '%s\n' "$before") <(machine_snapshot))"
    case $row in
      status) grep -q 'issueUpdate' "$TMP/curl-calls.log" || fail "status did not check that the key can change cards: $out" ;;
      *) [ "$(curl_count)" = 1 ] || fail "$row did not ask Linear: $(curl_calls)" ;;
    esac
  done
}

# What the agents used is read in a worktree as the usual copy reads it: the
# figures in a card's log, in its JSON and in the space's list, and, with
# billing on api, the spend `usage` gives. The cost file is opened
# read-only, and the machine is left exactly as it was.
case_guard_reads_what_the_agents_used() {
  guard_machine
  printf '%s\n' sk-ant-api03-Guarded0123 | "$E" billing key >/dev/null || fail "could not save an Anthropic key"
  "$E" billing api >/dev/null || fail "billing api exited non-zero"
  # ABC-7's build agent, on the key, with one turn in its build step.
  sqlite3 "$HOME/.config/ocnus/ocnus.db" "insert into handoffs (at, space, card, step, status, next) values
    ('2026-01-01T10:00:00Z', 'demo', 'ABC-7', 'start', 'done', 'build');" || fail "could not put ABC-7's start in"
  reading ABC-7 build api s1 0
  first_read s1 2026-01-01T10:00:05Z
  turn_line "$(transcript s1)" msg_a 2026-01-01T10:01:00Z 10 100 1000 500
  reading ABC-7 build api s1 1.25
  sqlite3 "$HOME/.config/ocnus/ocnus.db" "insert into handoffs (at, space, card, step, status, next) values
    ('2026-01-01T10:10:00Z', 'demo', 'ABC-7', 'build', 'done', 'review');" || fail "could not put ABC-7's build in"
  local reads='task log demo
task log demo --json
task log demo ABC-7
task log demo ABC-7 --json
usage
usage --json' usual worktree before
  usual=$(all_reads "$reads")
  as_worktree
  before=$(machine_snapshot)
  worktree=$(all_reads "$reads")
  [ "$(machine_snapshot)" = "$before" ] ||
    fail "the reads changed the machine: $(diff <(printf '%s\n' "$before") <(machine_snapshot))"
  [ "$worktree" = "$usual" ] ||
    fail "a worktree's copy read otherwise: $(diff <(printf '%s\n' "$usual") <(printf '%s\n' "$worktree"))"
  case $worktree in *'ABC-7      agent not running            for (time), 2k tokens, $1.25 spent on the API key'*) ;;
    *) fail "the list does not give ABC-7's total: $worktree" ;; esac
  case $worktree in *'    tokens: 2k in (66% from cache), 100 out, $1.25 spent on the API key'*) ;;
    *) fail "ABC-7's log does not give its build step's figures: $worktree" ;; esac
  case $worktree in *'"spent":{"tokens":{"total":1610,'*) ;; *) fail "ABC-7's JSON does not give its total: $worktree" ;; esac
  case $worktree in *'Spent on the API key today: $1.25, most of it on ABC-7 in demo ($1.25)'*'"spend":{"today":{"usd":1.25,'*) ;;
    *) fail "usage does not give what was spent on the key today: $worktree" ;; esac
}

# The space commands that read run in a worktree. Making a space is refused.
case_guard_runs_the_space_reads() {
  guard_machine
  as_worktree
  local out before
  before=$(machine_snapshot)
  out=$("$E" space ls 2>"$TMP/err") || fail "space ls exited non-zero: $(cat "$TMP/err")"
  case $out in "demo"$'\n'"  $HOME/Dev/api") ;; *) fail "space ls printed: $out" ;; esac
  [ ! -s "$TMP/err" ] || fail "space ls said something on stderr: $(cat "$TMP/err")"
  out=$("$E" space team demo 2>"$TMP/err") || fail "space team exited non-zero: $(cat "$TMP/err")"
  [ "$out" = ABC ] || fail "space team printed: $out"
  out=$("$E" space automerge demo 2>"$TMP/err") || fail "space automerge exited non-zero: $(cat "$TMP/err")"
  case $out in *"Auto merge is off in 'demo'"*) ;; *) fail "space automerge printed: $out" ;; esac
  out=$("$E" space automerge demo --json 2>"$TMP/err") || fail "space automerge --json exited non-zero: $(cat "$TMP/err")"
  [ "$(jq -c .automerge <<< "$out" 2>&1)" = false ] || fail "space automerge --json printed: $out"
  out=$("$E" space retry demo 2>"$TMP/err") || fail "space retry exited non-zero: $(cat "$TMP/err")"
  case $out in *"Retries are on in 'demo'"*) ;; *) fail "space retry printed: $out" ;; esac
  out=$("$E" space retry demo --json 2>"$TMP/err") || fail "space retry --json exited non-zero: $(cat "$TMP/err")"
  [ "$(jq -c .retry <<< "$out" 2>&1)" = true ] || fail "space retry --json printed: $out"
  [ "$(machine_snapshot)" = "$before" ] || fail "the reads changed the machine"
  [ ! -s "$TMP/herdr-calls.log" ] || fail "a read called Herdr: $(cat "$TMP/herdr-calls.log")"
  refused space new other
  refused space automerge demo on
  refused space retry demo off
}

# `pr check`, `pr view` and `pr diff` only read, from GitHub and from the
# store, which a worktree's copy opens read-only, so a worktree's copy runs
# them, prints what the usual copy prints, and leaves the machine as it was.
case_guard_runs_the_pr_reads() {
  guard_machine
  stub_gh
  local url=https://github.com/acme/api/pull/7 reads usual worktree before
  git -C "$HOME/Dev/api" remote add origin https://github.com/acme/api.git
  mkdir -p "$P/demo/tasks/abc-122-insert-task-here"
  git -C "$HOME/Dev/api" worktree add -q -b feat/abc-122-insert-task-here \
    "$P/demo/tasks/abc-122-insert-task-here/api" 2>/dev/null || { fail "could not make ABC-122's task"; return; }
  gh_answers api "$(pr_on feat/abc-122-insert-task-here "$(pr_answer OPEN "$url" 60)")"
  printf '%s\n' 'diff --git a/x b/x' '+y' > "$TMP/gh/api/7.diff"
  reads="pr check demo ABC-122
pr view $url
pr view $url --json
pr diff $url"
  usual=$(all_reads "$reads")
  as_worktree
  before=$(machine_snapshot)
  worktree=$(all_reads "$reads")
  [ "$(machine_snapshot)" = "$before" ] ||
    fail "the pr reads changed the machine: $(diff <(printf '%s\n' "$before") <(machine_snapshot))"
  [ "$worktree" = "$usual" ] ||
    fail "a worktree's copy read otherwise: $(diff <(printf '%s\n' "$usual") <(printf '%s\n' "$worktree"))"
  case $usual in
    *'$ ocnus pr check demo ABC-122'$'\n''forge      GitHub, gh is signed in'$'\n''api        acme/api, default branch main'$'\n''[exit 0]'*'"state":"open","conflict":false'*'+y'$'\n''[exit 0]') ;;
    *) fail "the pr reads did not give what GitHub has: $usual" ;;
  esac
}

# A stand-in for sqlite3 that passes each call on to the real one, and notes
# whether it was asked to open the store read-only.
spy_sqlite() {
  local real
  real=$(command -v sqlite3)
  stand_in "$TMP/bin/sqlite3" <<EOF
#!/usr/bin/env bash
ro=rw
for a in "\$@"; do [ "\$a" != -readonly ] || ro=ro; done
echo "\$ro" >> "$TMP/sqlite3-calls.log"
exec "$real" "\$@"
EOF
}

case_guard_opens_the_store_read_only() {
  guard_machine
  spy_sqlite
  "$E" task log demo ABC-122 >/dev/null || fail "the usual copy's task log exited non-zero"
  [ -s "$TMP/sqlite3-calls.log" ] || fail "the usual copy did not open the store"
  ! grep -qx ro "$TMP/sqlite3-calls.log" || fail "the usual copy opened the store read-only"
  rm -f "$TMP/sqlite3-calls.log"
  as_worktree
  "$E" task log demo ABC-122 >/dev/null || fail "a worktree's task log exited non-zero"
  "$E" task log demo --json >/dev/null || fail "a worktree's task log --json exited non-zero"
  [ -s "$TMP/sqlite3-calls.log" ] || fail "a worktree's copy did not open the store"
  ! grep -qx rw "$TMP/sqlite3-calls.log" || fail "a worktree's copy opened the store to write: $(cat "$TMP/sqlite3-calls.log")"
}

# Whether the host is recorded, plain and with --json, and the report on its
# readings, are read in a worktree as the usual copy reads them, and the
# readings are left as they were.
case_guard_lets_host_report_run() {
  guard_machine
  # Now is the same for both copies, so that their reports are too.
  printf '#!/usr/bin/env bash\n[ "$*" != +%%s ] || { echo 1795953600; exit 0; }\nexec /bin/date "$@"\n' | stand_in "$TMP/bin/date"
  mkdir -p "$HOME/.config/ocnus/host"
  sqlite3 "$HOME/.config/ocnus/host/readings.db" "create table readings (at integer not null, secs integer not null,
    agents integer not null, cpu_busy real, mem_pressure integer, disk_free_pct real, cpu_self real);
    insert into readings values (1795953540, 10, 1, 95, 1, 50, 0.3);" ||
    fail "could not make readings to start from"
  local usual worktree before
  usual=$("$E" host 2>&1; "$E" host --json 2>&1; "$E" host report 2>&1; "$E" host report 1h 2>&1)
  as_worktree
  before=$(machine_snapshot)
  worktree=$("$E" host 2>&1 && "$E" host --json 2>&1 && "$E" host report 2>&1 && "$E" host report 1h 2>&1) ||
    fail "a worktree's host reads exited non-zero: $worktree"
  [ "$(machine_snapshot)" = "$before" ] || fail "the host's reads changed the machine: $(diff <(printf '%s\n' "$before") <(machine_snapshot))"
  [ "$worktree" = "$usual" ] || fail "a worktree's copy read otherwise: $(diff <(printf '%s\n' "$usual") <(printf '%s\n' "$worktree"))"
  case $usual in "Recording is on"*'{"host":"on"}'*'  recorded   10s of 7d 00h'*'  recorded   10s of 1h 00m'*) ;; *) fail "the reads did not show the reading: $usual" ;; esac
}

# A card's readings, step by step, are read in a worktree as the usual copy
# reads them: `host report --card <space> <card> --json`, with --json before
# --card too. Both copies find the same steps and readings, the worktree's
# opens the hand-off store read-only, and the machine is left as it was. A
# report with other words than those is still refused.
case_guard_lets_a_cards_host_report_run() {
  guard_machine
  local now=1795953600 usual worktree before form
  # Now is the same for both copies, so that the step under way ends at one
  # time in both.
  printf '#!/usr/bin/env bash\n[ "$*" != +%%s ] || { echo %s; exit 0; }\nexec /bin/date "$@"\n' "$now" | stand_in "$TMP/bin/date"
  # ABC-122's task started 10 minutes before now, and its build step handed
  # on 5 minutes later to the review step, which is under way.
  sqlite3 "$HOME/.config/ocnus/ocnus.db" "delete from handoffs;
    insert into handoffs (at, space, card, step, status, next) values
      (strftime('%Y-%m-%dT%H:%M:%SZ', $((now - 600)), 'unixepoch'), 'demo', 'ABC-122', 'start', 'done', 'build'),
      (strftime('%Y-%m-%dT%H:%M:%SZ', $((now - 300)), 'unixepoch'), 'demo', 'ABC-122', 'build', 'done', 'review');" ||
    fail "could not put the hand-offs to start from"
  mkdir -p "$HOME/.config/ocnus/host"
  sqlite3 "$HOME/.config/ocnus/host/readings.db" "create table readings (at integer not null, secs integer not null,
    agents integer not null, cpu_busy real, mem_pressure integer, mem_used_mb integer);
    insert into readings values ($((now - 590)), 10, 1, 95.5, 1, 3000), ($((now - 290)), 10, 1, 40.5, 2, 3100),
      ($((now - 10)), 10, 1, 12.5, 4, 3200);" ||
    fail "could not make readings to start from"
  spy_sqlite
  usual=$("$E" host report --card demo ABC-122 --json 2>&1; "$E" host report --json --card demo abc-122 2>&1)
  ! grep -qx ro "$TMP/sqlite3-calls.log" || fail "the usual copy opened the store read-only"
  rm -f "$TMP/sqlite3-calls.log"
  as_worktree
  before=$(machine_snapshot)
  worktree=$("$E" host report --card demo ABC-122 --json 2>&1 && "$E" host report --json --card demo abc-122 2>&1) ||
    fail "a worktree's host report for a card exited non-zero: $worktree"
  [ "$(machine_snapshot)" = "$before" ] ||
    fail "a card's host report changed the machine: $(diff <(printf '%s\n' "$before") <(machine_snapshot))"
  [ "$worktree" = "$usual" ] || fail "a worktree's copy read otherwise: $(diff <(printf '%s\n' "$usual") <(printf '%s\n' "$worktree"))"
  [ -s "$TMP/sqlite3-calls.log" ] || fail "a worktree's copy did not open the store"
  ! grep -qx rw "$TMP/sqlite3-calls.log" || fail "a worktree's copy opened the store to write: $(cat "$TMP/sqlite3-calls.log")"
  # Both forms gave the card's two steps, each with its own readings.
  [ "$(printf '%s\n' "$usual" | wc -l | tr -d ' ')" = 2 ] || fail "the two forms did not print a line each: $usual"
  [ "$(printf '%s\n' "$usual" | sort -u | wc -l | tr -d ' ')" = 1 ] || fail "the two forms printed otherwise: $usual"
  form=$(printf '%s\n' "$usual" | head -n 1 |
    jq -c '[.space, .card, .recording, [.steps[] | [.step, .open, .seconds, .readings, [.points[] | [.cpu_busy, .mem_used_mb, .mem_pressure]]]]]' 2>&1)
  [ "$form" = '["demo","ABC-122",true,[["build",false,300,1,[[95.5,3000,"normal"]]],["review",true,300,2,[[40.5,3100,"warning"],[12.5,3200,"critical"]]]]]' ] ||
    fail "the reads did not give the card's steps and readings: $form, from: $usual"
  for log in herdr hc curl claude; do
    [ ! -s "$TMP/$log-calls.log" ] || fail "a card's host report called $log: $(cat "$TMP/$log-calls.log")"
  done
  # A period beside the form, a word in place of --json, and a form cut short.
  refused host report --card demo ABC-122 --json 7d
  refused host report 7d --card demo ABC-122 --json
  refused host report --card demo ABC-122 7d
  refused host report --card demo ABC-122 --jsno
  refused host report --card demo ABC-122
  refused host report --card demo --json
}

# Turning recording on or off makes or deletes the readings, and the
# recorder writes them.
case_guard_refuses_host_on() {
  guard_machine
  refused host on
  refused host off
  refused host --json on
  refused host on --json
  refused host record
  refused host report 7d 1h
  refused host nonsense
}

# --- what CLAUDE.md lists is what a worktree's copy runs --------------------

# CLAUDE.md's Working in a worktree lists the commands a worktree's copy may
# run, and is_read in cli/lib/guard.sh decides which it runs. The case below
# checks each against the other, so that neither changes alone.

# The awk function name(s): the name of the command line s, its words up to
# the first that starts with <, [ or -, as `task asks` is of `task asks
# <space>` and of `task asks --all`.
COMMAND_NAME='
    function name(s,   n, w, i, out) {
      n = split(s, w, " ")
      for (i = 1; i <= n && w[i] !~ /^[<[-]/; i++) out = out (i > 1 ? " " : "") w[i]
      return out
    }'

# listed_forms: each command line an item of CLAUDE.md's list allows, a line
# each: its name, a tab, then the line. An item's forms are its code spans
# before "alone or with", each allowed alone and with each code span after
# that added, as `tests ls` and `tests ls --json` are of "`tests ls` alone or
# with `--json`". Each <word> is filled with demo.
listed_forms() {
  list_items "$ROOT/CLAUDE.md" "$COMMANDS_LIST" | LC_ALL=C awk "$COMMAND_NAME"'
    # The code spans of s, into the array out, and how many there are.
    function spans(s, out,   n) {
      n = 0
      while (match(s, /`[^`]*`/)) {
        out[++n] = substr(s, RSTART + 1, RLENGTH - 2)
        s = substr(s, RSTART + RLENGTH)
      }
      return n
    }
    function form(s,   nm) {
      nm = name(s)
      gsub(/<[^>]*>/, "demo", s)
      printf "%s\t%s\n", nm, s
    }
    BEGIN { split("", forms); split("", extras) }
    {
      i = index($0, "alone or with")
      f = spans(i ? substr($0, 1, i - 1) : $0, forms)
      x = i ? spans(substr($0, i), extras) : 0
      for (j = 1; j <= f; j++) {
        form(forms[j])
        for (k = 1; k <= x; k++) form(forms[j] " " extras[k])
      }
    }'
}

# usage_probes: each command of the Usage list `ocnus help` prints, its lines
# indented two spaces that start with ocnus, a line each: its name, a tab,
# then a command line that runs it. That is the name, then the placeholders
# and flags after it, each <word> filled with demo and the bracketed parts
# dropped, up to the first other word, as `linear archive` is of `linear
# archive [on|off|--json] say whether…`. A usage ends at a run of two spaces,
# where what it does starts.
usage_probes() {
  "$E" help | LC_ALL=C awk "$COMMAND_NAME"'
    # s without its bracketed parts, the brackets in them too.
    function unbracketed(s,   i, c, d, out) {
      for (i = 1; i <= length(s); i++) {
        c = substr(s, i, 1)
        if (c == "[") d++
        else if (c == "]") { if (d) d-- }
        else if (!d) out = out c
      }
      return out
    }
    /^  ocnus / {
      s = substr($0, 9)
      if ((i = index(s, "  ")) > 0) s = substr(s, 1, i - 1)
      nm = name(s)
      if (nm == "") next
      probe = nm
      n = split(unbracketed(substr(s, length(nm) + 1)), w, " ")
      for (i = 1; i <= n; i++) {
        if (w[i] ~ /^</) probe = probe " demo"
        else if (w[i] ~ /^-/) probe = probe " " w[i]
        else break
      }
      printf "%s\t%s\n", nm, probe
    }'
}

# guard_allows <word>...: whether is_read, in the case's copy of
# cli/lib/guard.sh, lets a worktree's copy run the command line. The file
# defines functions alone, so a subshell sources it by itself.
guard_allows() { ( . "$REPO/cli/lib/guard.sh" && is_read "$@" ); }

# Each command line an item of CLAUDE.md's list allows is one the guard runs,
# and each command of `ocnus help` that the guard runs has an item of the
# list that names it. The second way checks names alone: the cases above
# that refuse what changes the machine, one for each branch of is_read, pin
# the forms the guard refuses, such as `tests queue`.
case_guard_allows_what_claude_md_lists_and_nothing_more() {
  local listed usage name line words problems='' allowed=0
  listed=$(listed_forms)
  [ -n "$listed" ] || { fail "found no list of the commands a worktree's copy may run in CLAUDE.md"; return; }
  usage=$(usage_probes)
  [ -n "$usage" ] || { fail "found no Usage list in ocnus help"; return; }
  while IFS=$'\t' read -r name line; do
    read -ra words <<< "$line"
    guard_allows "${words[@]}" || problems="$problems
  \`$line\` is refused, though CLAUDE.md lists it"
  done <<EOF
$listed
EOF
  while IFS=$'\t' read -r name line; do
    read -ra words <<< "$line"
    guard_allows "${words[@]}" || continue
    allowed=$((allowed + 1))
    grep -qxF -- "$name" <<<"$(cut -f1 <<< "$listed")" || problems="$problems
  \`$line\` runs, though no item of CLAUDE.md's list names \`$name\`"
  done <<EOF
$usage
EOF
  [ "$allowed" -gt 0 ] || fail "the guard runs no command of the Usage list ocnus help prints: $usage"
  [ -z "$problems" ] || fail "CLAUDE.md's list of the commands a worktree's copy may run and the guard differ:$problems"
}

# --- asked, a worktree's copy acts on the machine ---------------------------

case_guard_runs_task_start_when_asked() {
  guard_machine
  as_worktree
  OCNUS_LIVE=1 "$E" task start demo ABC-122 >/dev/null 2>"$TMP/err" || fail "task start exited non-zero: $(cat "$TMP/err")"
  local wt=$P/demo/tasks/abc-122-insert-task-here/api
  [ -d "$wt" ] || fail "made no worktree"
  [ "$(git -C "$wt" rev-parse --abbrev-ref HEAD 2>/dev/null)" = feat/abc-122-insert-task-here ] || fail "the worktree is not on the card's branch"
  [ "$(last_call)" = "do tab.new {\"name\":\"abc-122-insert-task-here\",\"folder\":\"$wt\",\"argv\":[\"/bin/sh\",\"-c\",\"ocnus task build demo ABC-122\"]}" ] ||
    fail "did not ask Herdr for the tab that starts the agent: $(last_call)"
  grep -q '^label t9 ocnus.space=demo ocnus.card=ABC-122 ' "$TMP/hc-calls.log" || fail "did not label the tab's terminal: $(hc_calls)"
}

# Asked, the store is opened to write, so a hand-off is recorded.
case_guard_records_a_handoff_when_asked() {
  guard_machine
  as_worktree
  OCNUS_LIVE=1 "$E" task handoff demo ABC-122 <<< "$BLOCK" >/dev/null || fail "task handoff exited non-zero"
  [ "$(handoff_rows)" = 2 ] || fail "the store has $(handoff_rows) hand-offs, not 2"
}

# Only 1 asks.
case_guard_takes_only_1_as_asking() {
  guard_machine
  OCNUS_LIVE=yes refused space new other
  OCNUS_LIVE=0 refused space new other
}

# Asking is for one run. A line in the env file would leave it on for every
# run, so the file cannot set it.
case_guard_does_not_take_asking_from_the_env_file() {
  guard_machine
  printf 'OCNUS_LIVE=1\n' >> "$(env_file)"
  refused space new other
}

# --- the copy this machine runs is never stopped ----------------------------

# A worktree of some repo, to run commands from.
worktree_folder() {
  plain_repo "$TMP/src"
  git -C "$TMP/src" worktree add -q -b wt "$TMP/wt"
}

# The usual copy, a main checkout's, run from inside a worktree.
case_guard_never_stops_the_main_checkout() {
  worktree_folder
  cd "$TMP/wt" || return
  "$E" space new demo >/dev/null 2>"$TMP/err" || fail "space new exited non-zero: $(cat "$TMP/err")"
  "$E" task handoff demo ABC-122 <<< "$BLOCK" >/dev/null 2>"$TMP/err" || fail "task handoff exited non-zero: $(cat "$TMP/err")"
  [ "$(handoff_rows)" = 1 ] || fail "the store has $(handoff_rows) hand-offs, not 1"
}

# A copy with no .git, as npm installs it, run from inside a worktree.
case_guard_never_stops_an_npm_install() {
  rm -rf "$REPO/.git"
  worktree_folder
  cd "$TMP/wt" || return
  "$E" space new demo >/dev/null 2>"$TMP/err" || fail "space new exited non-zero: $(cat "$TMP/err")"
  "$E" task handoff demo ABC-122 <<< "$BLOCK" >/dev/null 2>"$TMP/err" || fail "task handoff exited non-zero: $(cat "$TMP/err")"
  [ "$(handoff_rows)" = 1 ] || fail "the store has $(handoff_rows) hand-offs, not 1"
}

# A .git file that is not a worktree's, such as a submodule's, or one under a
# folder that only happens to be called worktrees, is not guarded.
case_guard_leaves_other_git_files_alone() {
  rm -rf "$REPO/.git"
  printf 'gitdir: %s\n' "$TMP/super/.git/modules/repo" > "$REPO/.git"
  "$E" space new demo >/dev/null 2>"$TMP/err" || fail "with a submodule's .git: $(cat "$TMP/err")"
  printf 'gitdir: %s\n' "$TMP/worktrees/super/.git/modules/repo" > "$REPO/.git"
  "$E" space new other >/dev/null 2>"$TMP/err" || fail "under a folder called worktrees: $(cat "$TMP/err")"
}

# --- what the message says --------------------------------------------------

# It names the copy to run for the card's own steps, a test case to try a
# command that changes the machine, and the command that runs it for real,
# which does: asked, the worktree's copy makes the space and trusts its
# folder.
case_guard_says_which_copy_to_run() {
  guard_machine
  as_worktree
  local out want live
  out=$("$E" space new other 2>&1)
  for want in 'run plain `ocnus`' 'write a test case' "OCNUS_LIVE=1 $REPO/cli/ocnus space new other"; do
    case $out in *"$want"*) ;; *) fail "the message does not say '$want': $out" ;; esac
  done
  # Only that command, so that nothing else the output holds is ever run.
  live=$(printf '%s\n' "$out" | tail -n 1)
  live=${live#"${live%%[![:space:]]*}"}
  [ "$live" = "OCNUS_LIVE=1 $REPO/cli/ocnus space new other" ] || { fail "the last line is not the command to run: $out"; return; }
  eval "$live" >/dev/null 2>"$TMP/err" || fail "the command it gives exited non-zero: $live: $(cat "$TMP/err")"
  [ -f "$P/other/SPACE.md" ] || fail "the command it gives made no space: $live"
  is_trusted "$P/other" || fail "the command it gives did not trust the space's folder: $live"
}

# A word with a space in it is quoted, so the command can be pasted.
case_guard_quotes_the_command_it_gives() {
  guard_machine
  as_worktree
  local out
  out=$("$E" space add demo "$HOME/My repos/web" 2>&1)
  case $out in *"OCNUS_LIVE=1 $REPO/cli/ocnus space add demo '$HOME/My repos/web'") ;; *) fail "did not quote the path: $out" ;; esac
}

# It points to the list of the commands it runs, in CLAUDE.md's Working in a
# worktree, and lists none of them itself.
case_guard_points_to_claude_mds_list() {
  local out want
  as_worktree
  out=$("$E" space new other 2>&1) && fail "\`space new other\` exited zero: $out"
  for want in CLAUDE.md 'Working in a worktree'; do
    case $out in *"$want"*) ;; *) fail "the message does not name '$want': $out" ;; esac
  done
  grep -qxF '## Working in a worktree' "$ROOT/CLAUDE.md" || fail "CLAUDE.md has no heading '## Working in a worktree'"
  for want in 'task stack' 'space team <name>' 'host --json'; do
    case $out in *"$want"*) fail "the message still lists '$want': $out" ;; esac
  done
}
