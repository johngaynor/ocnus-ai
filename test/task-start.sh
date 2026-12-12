# Tests for starting the work with `task start`: the task's worktrees and
# branches, its tab, with the Herdr app open or closed, what must survive a
# run that fails or is stopped, and the targets that choose its repos. The
# cases task new shares with task start, of Herdr and herdr-core, are here
# too, with a row for each. Sourced by test/run.sh.

# What the task areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/task.sh"

# --- tasks: what task new and task start share ------------------------------

# The space "demo" set up for both task new and task start: card_demo's
# machine, with task_demo's repo api and its Linear.
new_and_start_demo() {
  claude_links_made
  task_demo api
  stub claude
  : > "$TMP/herdr-calls.log"
}
# Run `task $1`, new or start, in the space demo on the card $2, with no
# input. Task new runs with no Linear key, as on card_demo's machine, so
# that it reads none of the answers task_demo's Linear keeps for task start.
task_row() {
  case $1 in
    new) env -u LINEAR_API_KEY "$E" task new demo "$2" </dev/null ;;
    start) "$E" task start demo "$2" </dev/null ;;
  esac
}
# The card a row of `task $1` runs on: ABC-122 for task new, as card_demo's
# cases took, and ABC-1, task_demo's card, for task start.
row_card() { case $1 in new) echo ABC-122 ;; start) echo ABC-1 ;; esac; }

# --- tasks: starting the work -----------------------------------------------

case_task_start_refuses_unknown_space() {
  "$E" task start nope ABC-1 >/dev/null 2>&1 && fail "accepted a space that does not exist"
  [ ! -e "$P/nope" ] || fail "made a space folder"
}

case_task_usage_on_unknown_subcommand() {
  "$E" task >/dev/null 2>&1 && fail "bare 'task' exited zero"
  "$E" task frob >/dev/null 2>&1 && fail "'task frob' exited zero"
}

# The usage of `ocnus task` gives task close and task restack as the help
# does: task close with --write-up and --detach, with --task, or with
# --asked, and task restack with --onto-default. Neither names task watch,
# gone since 2026-11-30, which is refused as any unknown subcommand is.
case_task_usage_gives_close_and_restack_as_help_does() {
  local out help form
  out=$("$E" task frob 2>&1) && fail "'task frob' exited zero"
  help=$("$E" help 2>&1) || fail "help exited non-zero"
  case $out in *'task watch'*) fail "the usage of task still names task watch: $out" ;; esac
  case $help in *'task watch'*) fail "the help still names task watch: $(grep -F 'task watch' <<< "$help")" ;; esac
  for form in 'ocnus task close <space> <card> [--write-up] [--detach]' \
    'ocnus task close <space> <card> --task' \
    'ocnus task close <space> <card> [--write-up] --asked <question>' \
    'ocnus task restack <space> <card> [--onto-default]'; do
    case $out in *"$form"*) ;; *) fail "the usage of task does not give: $form" ;; esac
    case $help in *"$form"*) ;; *) fail "the help does not give: $form" ;; esac
  done
}

# --- tasks: starting the work, continued ------------------------------------

case_task_start_starts_from_the_latest_default_branch() {
  task_demo api
  git clone -q "$API.origin.git" "$TMP/other"
  git -C "$TMP/other" -c user.name=t -c user.email=t@t commit -q --allow-empty -m newer
  git -C "$TMP/other" push -q origin main
  "$E" task start demo ABC-1 >/dev/null || fail "task start exited non-zero"
  [ "$(head_of "$T/abc-1-x/api")" = "$(head_of "$TMP/other")" ] || fail "did not start from the fetched commit"
}

case_task_start_works_offline() {
  task_demo api
  git -C "$API" remote set-url origin "$TMP/gone.git"
  local out
  out=$("$E" task start demo ABC-1 2>/dev/null) || fail "task start exited non-zero offline"
  case $out in *warning*) ;; *) fail "no warning about the failed fetch: $out" ;; esac
  [ -d "$T/abc-1-x/api" ] || fail "no worktree made offline"
}

case_task_start_without_origin_uses_local_default() {
  task_demo api
  git -C "$API" remote remove origin
  "$E" task start demo ABC-1 >/dev/null || fail "task start exited non-zero with no origin"
  [ "$(head_of "$T/abc-1-x/api")" = "$(head_of "$API" main)" ] || fail "not cut from local main"
}

case_task_start_refuses_no_repos() {
  task_demo
  "$E" task start demo ABC-1 >/dev/null 2>&1 && fail "accepted a space with no repos"
  [ ! -e "$T" ] || fail "made a tasks folder"
}

case_task_start_refuses_missing_repo() {
  task_demo api
  echo "$HOME/Dev/gone" >> "$P/demo/repos"
  "$E" task start demo ABC-1 >/dev/null 2>&1 && fail "accepted a missing repo"
  [ ! -e "$T" ] || fail "made a tasks folder"
  has_branch "$API" feat/abc-1-x && fail "made a branch in the repo that exists"
}

# The second time, the card's type has changed: the task's name is the same,
# and its branch is not. The first task, and the work in it, are kept.
case_task_start_refuses_existing_task() {
  task_demo api
  linear_answers "$(card_answer ABC-1 X feat)" "$(card_answer ABC-1 X fix)"
  "$E" task start demo ABC-1 >/dev/null || fail "first task start exited non-zero"
  echo work > "$T/abc-1-x/api/work.txt"
  "$E" task start demo ABC-1 >/dev/null 2>&1 && fail "made a second task with the same name"
  has_branch "$API" fix/abc-1-x && fail "made the second task's branch"
  [ "$(cat "$T/abc-1-x/api/work.txt" 2>/dev/null)" = work ] || fail "the first task's work is gone"
  [ "$(branch_of "$T/abc-1-x/api")" = feat/abc-1-x ] || fail "the first task's worktree is gone"
}

# The branch that was already there is kept, where it was.
case_task_start_refuses_existing_branch() {
  task_demo api
  git -C "$API" branch feat/abc-1-x
  local before
  before=$(head_of "$API" feat/abc-1-x)
  "$E" task start demo ABC-1 >/dev/null 2>&1 && fail "reused an existing branch"
  [ ! -e "$T/abc-1-x" ] || fail "made a task folder"
  has_branch "$API" feat/abc-1-x || fail "deleted the branch that was already there"
  [ "$(head_of "$API" feat/abc-1-x)" = "$before" ] || fail "moved the branch that was already there"
}

case_task_start_refuses_branch_on_origin() {
  task_demo api
  git -C "$API.origin.git" branch feat/abc-1-x
  "$E" task start demo ABC-1 >/dev/null 2>&1 && fail "reused a branch that is on origin"
  [ ! -e "$T/abc-1-x" ] || fail "made a task folder"
  has_branch "$API" feat/abc-1-x && fail "made a local branch"
}

# task start asks Linear who holds the card before it puts anything away,
# fetches or makes anything. A card mac-b holds, which it took nothing from
# here, is left alone, with nothing recorded of it; one mac-b took from here
# is recorded as handed over first, and then, handed over from here, is
# refused as such, with nothing more recorded. None gets a task, a tab or a
# write in Linear.
case_task_start_stops_at_a_card_another_machine_holds() {
  task_demo api
  local out
  printf 'step: define\nstatus: done\nnext: plan\nsummary: Done.\n' | LINEAR_API_KEY='' "$E" task handoff demo ABC-9 >/dev/null ||
    fail "could not make the hand-off store"
  held_by_b ABC-1
  out=$("$E" task start demo ABC-1 2>&1) && fail "task start exited zero for a card mac-b holds: $out"
  case $out in *"ABC-1 was not started: $(held_says ABC-1) Nothing was made.") ;; *) fail "did not say mac-b holds the card: $out" ;; esac
  [ ! -e "$T/abc-1-x" ] && ! has_branch "$API" feat/abc-1-x || fail "made the task or its branch"
  [ "$(tab_calls)" = 0 ] || fail "asked Herdr for a tab: $(cat "$TMP/herdr-calls.log")"
  [ "$(abc1_rows)" = '' ] || fail "recorded a row of ABC-1's: $(abc1_rows)"
  [ -z "$(attachments_sent)" ] || fail "wrote in Linear: $(attachments_sent)"
  linear_afresh
  taken_by_b ABC-1
  out=$("$E" task start demo ABC-1 2>&1) && fail "task start exited zero for a card mac-b took: $out"
  case $out in *"ABC-1 was not started: $(taken_says ABC-1) Nothing was made.") ;; *) fail "did not say mac-b took the card: $out" ;; esac
  taken_recorded ABC-1
  [ ! -e "$T/abc-1-x" ] && [ "$(tab_calls)" = 0 ] || fail "made the task or opened its tab"
  linear_afresh
  out=$("$E" task start demo ABC-1 2>&1) && fail "task start exited zero for a card handed over from here: $out"
  case $out in
    *'ABC-1 was not started: ABC-1 was handed over to another machine, so this machine leaves it alone until it is picked up here again with task pickup (see: ocnus task log demo ABC-1). Nothing was made.') ;;
    *) fail "did not say the card was handed over: $out" ;;
  esac
  [ "$(abc1_rows)" = 'handover done ' ] || fail "recorded more of ABC-1: $(abc1_rows)"
  [ ! -e "$T/abc-1-x" ] && [ "$(tab_calls)" = 0 ] || fail "made the task or opened its tab"
  [ -z "$(attachments_sent)" ] || fail "wrote in Linear: $(attachments_sent)"
}

# A run of the card that ended on mac-b holds it for no machine, even one
# that took it from here, so that this machine recorded it as handed over:
# task start starts the card, and its start row holds it in Linear on
# mac-a, from no machine, with mac-a's log alone. The hand-off after it
# brings the attachment up to date as any does.
case_task_start_starts_a_card_whose_run_ended_elsewhere() {
  task_demo api
  local out
  printf 'step: define\nstatus: done\nnext: plan\nsummary: Done.\n' | LINEAR_API_KEY='' "$E" task handoff demo ABC-9 >/dev/null ||
    fail "could not make the hand-off store"
  held_by_b ABC-1
  b_attachment ended | jq -c '. + {from: "mac-a"}' > "$TMP/linear/attachment-ABC-1.json"
  store_q "insert into handoffs (at, space, card, step, status, summary)
    values ('2026-12-08T09:00:00Z', 'demo', 'ABC-1', 'handover', 'done', 'Taken by mac-b.')" >/dev/null
  out=$("$E" task start demo ABC-1 2>&1) || fail "task start exited non-zero: $out"
  [ "$(branch_of "$T/abc-1-x/api")" = feat/abc-1-x ] || fail "did not make the task: $out"
  [ "$(abc1_rows | tail -n 1)" = 'start done refresh' ] || fail "did not record the start: $(abc1_rows)"
  [ "$(jq -c '[.machine, .released, .step, .next, has("from")]' "$TMP/linear/attachment-ABC-1.json")" = '["mac-a",false,"start","refresh",false]' ] ||
    fail "Linear does not have the card held by mac-a at its start: $(cat "$TMP/linear/attachment-ABC-1.json")"
  [ "$(jq -r '.log | fromjson | map(.origin + " " + .step) | join("|")' "$TMP/linear/attachment-ABC-1.json")" = 'mac-a start' ] ||
    fail "the attachment does not carry mac-a's log alone: $(cat "$TMP/linear/attachment-ABC-1.json")"
  out=$(printf 'step: refresh\nstatus: done\nnext: build\nsummary: The Plan stands.\n' | "$E" task handoff demo ABC-1 2>&1) ||
    fail "the hand-off after the start exited non-zero: $out"
  [ "$(jq -c '[.machine, .step, (.log | fromjson | map(.step))]' "$TMP/linear/attachment-ABC-1.json")" = '["mac-a","refresh",["start","refresh"]]' ] ||
    fail "the hand-off after the start did not bring the attachment up to date: $(cat "$TMP/linear/attachment-ABC-1.json") $out"
}

# A card or slice mac-b approved, which mac-b holds from its approval with an
# empty log (b_approval), is mac-b's to start: task start here stops before
# it makes anything, says that mac-b approved it, and makes no task, branch
# or tab, records no row and writes nothing in Linear. Before this card,
# task start told you to hand the card over on mac-b, which task handover
# refuses for a card approved and not started.
case_task_start_stops_at_a_card_another_machine_approved() {
  task_demo api
  local out
  printf 'step: define\nstatus: done\nnext: plan\nsummary: Done.\n' | LINEAR_API_KEY='' "$E" task handoff demo ABC-9 >/dev/null ||
    fail "could not make the hand-off store"
  held_by_b ABC-1
  b_approval > "$TMP/linear/attachment-ABC-1.json"
  out=$("$E" task start demo ABC-1 2>&1) && fail "task start exited zero for a card mac-b approved: $out"
  case $out in *"ABC-1 was not started: $(approved_says ABC-1) Nothing was made.") ;; *) fail "did not say mac-b approved the card: $out" ;; esac
  [ ! -e "$T/abc-1-x" ] && ! has_branch "$API" feat/abc-1-x || fail "made the task or its branch"
  [ "$(tab_calls)" = 0 ] || fail "asked Herdr for a tab: $(cat "$TMP/herdr-calls.log")"
  [ "$(abc1_rows)" = '' ] || fail "recorded a row of ABC-1's: $(abc1_rows)"
  [ -z "$(attachments_sent)" ] || fail "wrote in Linear: $(attachments_sent)"
  [ "$(cat "$TMP/linear/attachment-ABC-1.json")" = "$(b_approval)" ] || fail "changed mac-b's attachment: $(cat "$TMP/linear/attachment-ABC-1.json")"
}

# LAB-645's start: task start here asks Linear who holds a card mac-b
# approved, in its second question, after the card's own, and Linear
# answers with an error, so the card is taken to be this machine's still
# and is started. LAB-645's error was Linear's rate limit, which since
# LAB-657 holds back every question until it resets, so the start's write
# would wait for a later hand-off: an error that is not the limit lets the
# start's own write go. Linear answers by the start row, whose write holds
# the card on mac-a, taken from mac-b, which approved it and gave nothing
# up, with mac-a's log alone and mac-a's Machine label.
# Before LAB-666, mac-b held it at that write and at every one after it.
case_task_start_holds_a_card_it_started_over_another_machines_approval() {
  task_demo api
  local out
  printf 'step: define\nstatus: done\nnext: plan\nsummary: Done.\n' | LINEAR_API_KEY='' "$E" task handoff demo ABC-9 >/dev/null ||
    fail "could not make the hand-off store"
  held_by_b ABC-1
  b_approval > "$TMP/linear/attachment-ABC-1.json"
  echo '{"errors":[{"message":"Internal server error","extensions":{"code":"INTERNAL_SERVER_ERROR"}}]}' > "$TMP/linear/2.json"
  out=$("$E" task start demo ABC-1 2>&1) || fail "task start exited non-zero when Linear could not say who held the card: $out"
  case $out in
    *'could not ask Linear who holds ABC-1, so it is taken to be this machine'"'"'s still: Linear answered with an error: Internal server error.'*) ;;
    *) fail "did not say Linear could not be asked who held the card: $out $(curl_calls)" ;;
  esac
  [ "$(branch_of "$T/abc-1-x/api")" = feat/abc-1-x ] || fail "did not make the task: $out"
  [ "$(abc1_rows)" = 'start done refresh' ] || fail "did not record the start alone: $(abc1_rows)"
  [ "$(jq -c '[.machine, .released, .step, .next, .taken, has("from"), (.log | fromjson | map(.origin + " " + .step))]' \
      "$TMP/linear/attachment-ABC-1.json")" = '["mac-a",false,"start","refresh",["mac-b"],false,["mac-a start"]]' ] ||
    fail "the start's write did not hold the card on mac-a, taken from mac-b: $(cat "$TMP/linear/attachment-ABC-1.json") $out"
  [ "$(machine_label ABC-1)" = mac-a ] || fail "did not put mac-a's Machine label on: $(label_changes)"
}

# LAB-645's start, with Linear answering every request at HTTP status 503 as
# the card mac-b approved is started here, and at the hand-off after it: the
# start's move and its hold are kept, and the hand-off's hold replaces the
# start's and takes new with it, since it is of the same run. Once Linear
# can be asked, a pass of ocnus's watch, with no card waiting on its merge,
# holds the card on mac-a, taken from mac-b, which approved it and gave
# nothing up, with mac-a's Machine label, as the start's own write would
# have (case_task_start_holds_a_card_it_started_over_another_machines_approval).
# The start's move is kept too, and fails at that pass, as the stand-in has
# no card to move: the case is about the hold. Before LAB-678, each refused
# write was a note, and mac-b held the card until a later write here that
# Linear took.
case_task_start_holds_a_card_once_linear_can_be_asked() {
  task_demo api
  local out
  printf 'step: define\nstatus: done\nnext: plan\nsummary: Done.\n' | LINEAR_API_KEY='' "$E" task handoff demo ABC-9 >/dev/null ||
    fail "could not make the hand-off store"
  held_by_b ABC-1
  b_approval > "$TMP/linear/attachment-ABC-1.json"
  stub_gh
  holder_refuses all 503
  out=$("$E" task start demo ABC-1 2>&1) || fail "task start exited non-zero when Linear answered 503: $out"
  [ "$(branch_of "$T/abc-1-x/api")" = feat/abc-1-x ] || fail "did not make the task: $out"
  case $out in *"ABC-1's hold (new) is kept: Linear answered with an error: Service unavailable; ocnus's watch makes it at "*) ;;
    *) fail "did not say the start's hold is kept: $out" ;; esac
  out=$(printf 'step: refresh\nstatus: done\nnext: build\nsummary: The Plan stands.\n' | "$E" task handoff demo ABC-1 2>&1) ||
    fail "the hand-off after the start exited non-zero: $out"
  [ "$(kept_rows | cut -d '|' -f 4,5,9)" = 'move|started|kept
hold|new|replaced
hold|new|kept' ] || fail "did not keep the start's move and hold, then the hand-off's hold in its place: $(kept_rows)"
  [ "$(cat "$TMP/linear/attachment-ABC-1.json")" = "$(b_approval)" ] || fail "wrote the attachment while Linear refused: $(cat "$TMP/linear/attachment-ABC-1.json")"
  holder_refuses all none
  store_q "update linear_writes set due = strftime('%s', 'now') - 1;" >/dev/null
  out=$(HC_TERMINAL_ID=t9 "$E" task merges --once 2>&1) || fail "the watch's pass exited non-zero: $out"
  [ "$(jq -c '[.machine, .released, .step, .next, .taken]' "$TMP/linear/attachment-ABC-1.json")" = '["mac-a",false,"refresh","build",["mac-b"]]' ] ||
    fail "the watch did not hold the card on mac-a, taken from mac-b: $(cat "$TMP/linear/attachment-ABC-1.json") $out"
  [ "$(machine_label ABC-1)" = mac-a ] || fail "the watch did not put mac-a's Machine label on: $(label_changes) $out"
  [ "$(kept_rows | grep -F '|hold|new|' | tail -n 1 | cut -d '|' -f 9)" = made ] || fail "did not mark the hold made: $(kept_rows)"
}

# A sub-issue mac-a released with the card it was sliced from, ABC-30, as
# a handover of that card releases each (holder_release), is left alone on
# mac-a until ABC-30 is picked up here again: task start stops before it
# makes anything, says it was released and how to pick it up, and makes no
# task, branch or tab, records no row and writes nothing in Linear. It has
# no row here, so nothing but its attachment says it went.
case_task_start_stops_at_a_slice_this_machine_released() {
  task_demo api
  local out meta
  printf 'step: define\nstatus: done\nnext: plan\nsummary: Done.\n' | LINEAR_API_KEY='' "$E" task handoff demo ABC-9 >/dev/null ||
    fail "could not make the hand-off store"
  held_by_b ABC-1
  meta=$(b_approval | jq -c '.machine = "mac-a" | .released = true | .parent = "ABC-30"')
  printf '%s\n' "$meta" > "$TMP/linear/attachment-ABC-1.json"
  out=$("$E" task start demo ABC-1 2>&1) && fail "task start exited zero for a slice mac-a released: $out"
  case $out in
    *'ABC-1 was not started: ABC-1 is released by mac-a in Linear, with ABC-30, the card it was sliced from, for another machine to pick up, so this machine leaves it alone until ABC-30 is picked up here again, with: ocnus task pickup demo ABC-30. Nothing was made.') ;;
    *) fail "did not say the slice was released and how to pick it up: $out" ;;
  esac
  [ ! -e "$T/abc-1-x" ] && ! has_branch "$API" feat/abc-1-x || fail "made the task or its branch"
  [ "$(tab_calls)" = 0 ] || fail "asked Herdr for a tab: $(cat "$TMP/herdr-calls.log")"
  [ "$(abc1_rows)" = '' ] || fail "recorded a row of ABC-1's: $(abc1_rows)"
  [ -z "$(attachments_sent)" ] || fail "wrote in Linear: $(attachments_sent)"
  [ "$(cat "$TMP/linear/attachment-ABC-1.json")" = "$meta" ] || fail "changed the attachment: $(cat "$TMP/linear/attachment-ABC-1.json")"
}

# A card mac-a holds from its approval, with an empty log, as its approval
# holds a sub-issue (holder_approve), is mac-a's to start: task start on
# mac-a makes its task, and its start row brings the attachment up to date,
# held by mac-a at the start with mac-a's log, the start row alone.
case_task_start_starts_a_card_it_holds_from_its_approval() {
  task_demo api
  local out
  printf 'step: define\nstatus: done\nnext: plan\nsummary: Done.\n' | LINEAR_API_KEY='' "$E" task handoff demo ABC-9 >/dev/null ||
    fail "could not make the hand-off store"
  held_by_b ABC-1
  b_approval | jq -c '.machine = "mac-a"' > "$TMP/linear/attachment-ABC-1.json"
  out=$("$E" task start demo ABC-1 2>&1) || fail "task start exited non-zero for a card mac-a holds: $out"
  [ "$(branch_of "$T/abc-1-x/api")" = feat/abc-1-x ] || fail "did not make the task: $out"
  [ "$(abc1_rows)" = 'start done refresh' ] || fail "did not record the start alone: $(abc1_rows)"
  [ "$(jq -c '[.machine, .released, .step, .next, (.log | fromjson | map(.origin + " " + .step))]' "$TMP/linear/attachment-ABC-1.json")" = \
    '["mac-a",false,"start","refresh",["mac-a start"]]' ] ||
    fail "Linear does not have the card held by mac-a at its start, with its log: $(cat "$TMP/linear/attachment-ABC-1.json") $out"
}

case_task_start_leaves_the_main_checkout_alone() {
  task_demo api
  git -C "$API" checkout -q -b wip
  echo mine > "$API/untracked.txt"
  local before
  before=$(branch_of "$API"):$(git -C "$API" status --porcelain)
  "$E" task start demo ABC-1 >/dev/null || fail "task start exited non-zero"
  [ "$(branch_of "$API"):$(git -C "$API" status --porcelain)" = "$before" ] || fail "the main checkout changed"
}

case_task_start_several_repos() {
  task_demo api web
  "$E" task start demo ABC-1 >/dev/null || fail "task start exited non-zero"
  [ "$(branch_of "$T/abc-1-x/api")" = feat/abc-1-x ] || fail "api worktree not on feat/abc-1-x"
  [ "$(branch_of "$T/abc-1-x/web")" = feat/abc-1-x ] || fail "web worktree not on feat/abc-1-x"
  is_link_to "$T/abc-1-x/CLAUDE.md" ../../SPACE.md || fail "CLAUDE.md not linked to the space doc"
  is_link_to "$T/abc-1-x/AGENTS.md" ../../SPACE.md || fail "AGENTS.md not linked to the space doc"
  [ -f "$T/abc-1-x/CLAUDE.md" ] || fail "the CLAUDE.md link does not resolve"
}

case_task_start_one_repo_has_no_links() {
  task_demo api
  "$E" task start demo ABC-1 >/dev/null || fail "task start exited non-zero"
  [ ! -e "$T/abc-1-x/CLAUDE.md" ] && [ ! -L "$T/abc-1-x/CLAUDE.md" ] || fail "linked CLAUDE.md beside a single repo"
}

case_task_start_undoes_a_failed_run() {
  task_demo api web
  # A file where git keeps its worktrees makes `git worktree add` fail in web.
  : > "$HOME/Dev/web/.git/worktrees"
  "$E" task start demo ABC-1 >/dev/null 2>&1 && fail "exited zero when a worktree could not be made"
  rm -f "$HOME/Dev/web/.git/worktrees"
  [ ! -e "$T/abc-1-x" ] || fail "left the task folder behind"
  has_branch "$API" feat/abc-1-x && fail "left the branch behind in api"
  has_branch "$HOME/Dev/web" feat/abc-1-x && fail "left the branch behind in web"
  [ "$(git -C "$API" worktree list | wc -l | tr -d ' ')" = 1 ] || fail "left the worktree behind in api"
}

# With the app open, the app opens the task's tab, as it always has. Its
# command is /bin/sh running the line that starts the agent, so nothing is
# typed into a shell, and hc labels the terminal that tab.new names.
case_task_start_opens_a_tab_one_repo() {
  task_demo api
  "$E" task start demo ABC-1 >/dev/null || fail "task start exited non-zero"
  [ "$(last_call)" = "$(start_tab abc-1-x "$T/abc-1-x/api")" ] || fail "wrong last call: $(last_call)"
  grep -qF "do space.new {\"name\":\"demo\",\"folder\":\"$P/demo\"}" <<<"$(sed '$d' "$TMP/herdr-calls.log")" ||
    fail "did not make the space before the tab: $(cat "$TMP/herdr-calls.log")"
  opened_by_the_app
}

case_task_start_opens_a_tab_several_repos() {
  task_demo api web
  "$E" task start demo ABC-1 >/dev/null || fail "task start exited non-zero"
  [ "$(last_call)" = "$(start_tab abc-1-x "$T/abc-1-x")" ] || fail "wrong last call: $(last_call)"
  opened_by_the_app
}

# What hc was asked once the app opened the task's tab: to label its
# terminal, once, and nothing typed into it or started beside it.
opened_by_the_app() {
  [ "$(tab_calls)" = 1 ] || fail "expected one tab.new, got $(tab_calls)"
  [ "$(hc_calls | grep '^label ')" = "label t9 $TASK_LABELS" ] || fail "did not label the tab's terminal once: $(hc_calls)"
  ! grep -q '^send ' <<<"$(hc_calls)" || fail "typed into the tab: $(hc_calls)"
  [ "$(hc_runs)" = 0 ] || fail "started a terminal in herdr-core too: $(hc_calls)"
}

# Herdr has the space open already: task new and task start each select it,
# make no second one, and open the tab last.
case_task_new_and_start_select_an_open_space() {
  new_and_start_demo
  cat > "$TMP/herdr-ls.json" <<JSON
{
  "spaces": [
    {
      "id": "spcmine",
      "name": "demo",
      "folder": "$P/demo",
      "tabs": []
    }
  ],
  "recent": []
}
JSON
  local cmd
  for cmd in new start; do
    : > "$TMP/herdr-calls.log"
    task_row "$cmd" "$(row_card "$cmd")" >/dev/null || fail "task $cmd exited non-zero"
    grep -qF 'do space.select {"id":"spcmine"}' "$TMP/herdr-calls.log" || fail "task $cmd: did not select the open space"
    ! grep -q 'space.new' "$TMP/herdr-calls.log" || fail "task $cmd: made a second space"
    case $(last_call) in "do tab.new "*) ;; *) fail "task $cmd: the tab was not opened last: $(last_call)" ;; esac
  done
}

# Run in a card's agent's terminal, labelled with its space and card, as a
# write-up agent runs it once the card is approved, `task start` opens the
# build tab behind what Herdr shows, as --no-focus does, though the agent left
# the option out: nothing is selected, and the tab opens in the space's own
# Herdr space with focus false, its agent running. So does --no-focus, as the
# chain gives it, from a terminal hc does not know. When Herdr has no space
# open for the space, each makes one with focus false, and the tab goes in
# the one made. Before LAB-596 both had Herdr show the card's space.
case_task_start_from_an_agent_keeps_the_shown_space() {
  task_demo api
  local card from flag open want labels row out task
  while read -r card from flag open want; do
    [ "$flag" != - ] || flag=''
    row="$card from $from${flag:+ with $flag}, the space $open"
    labels=''
    [ "$from" != agent ] || labels="{\"ocnus.space\":\"demo\",\"ocnus.card\":\"$card\",\"ocnus.tab\":\"$card\"}"
    from_terminal "$labels"
    [ "$open" = open ] || rm "$TMP/herdr-ls.json"
    linear_answers "$(card_answer "$card" X feat)"
    linear_afresh
    out=$(HC_TERMINAL_ID=tc "$E" task start demo "$card" $flag </dev/null 2>&1) || { fail "$row: exited non-zero: $out"; continue; }
    ! grep -q '^do space\.select' "$TMP/herdr-calls.log" || fail "$row: selected a space: $(cat "$TMP/herdr-calls.log")"
    if [ "$open" = open ]; then
      ! grep -q '^do space\.new' "$TMP/herdr-calls.log" || fail "$row: made a second space: $(cat "$TMP/herdr-calls.log")"
    else
      [ "$(grep '^do space\.new' "$TMP/herdr-calls.log")" = "do space.new {\"name\":\"demo\",\"folder\":\"$P/demo\",\"focus\":false}" ] ||
        fail "$row: did not make the space's Herdr space once, with focus false: $(cat "$TMP/herdr-calls.log")"
    fi
    task=$(printf '%s' "$card" | tr '[:upper:]' '[:lower:]')-x
    [ "$(last_call)" = "$(start_tab "$task" "$T/$task/api" "ocnus task build demo $card" "$want")" ] ||
      fail "$row: did not open the build tab last, in $want with focus false: $(last_call)"
  done <<'ROWS'
ABC-1 agent - open spcmine
ABC-2 a-terminal-hc-does-not-know --no-focus open spcmine
ABC-3 agent - not-open spnew
ABC-4 a-terminal-hc-does-not-know --no-focus not-open spnew
ROWS
}

# Run in a terminal of your own, `task start` has Herdr show the card's space
# and its build tab, as it always has: from a Herdr terminal that is no
# card's agent's, as a shell tab is, and from a terminal hc does not know,
# it selects the space's Herdr space and opens the tab with no focus false.
case_task_start_from_a_terminal_of_your_own_shows_the_tab() {
  task_demo api
  local card labels row out
  for card in ABC-1 ABC-2; do
    labels=''
    [ "$card" != ABC-1 ] || labels='{"herdr.space":"spcmine","herdr.tab":"tb1"}'
    row="$card from '$labels'"
    from_terminal "$labels"
    linear_answers "$(card_answer "$card" X feat)"
    linear_afresh
    out=$(HC_TERMINAL_ID=tc "$E" task start demo "$card" </dev/null 2>&1) || { fail "$row: exited non-zero: $out"; continue; }
    grep -qxF 'do space.select {"id":"spcmine"}' "$TMP/herdr-calls.log" ||
      fail "$row: did not select the space: $(cat "$TMP/herdr-calls.log")"
    case $(last_call) in
      *'"focus":false'*) fail "$row: opened the tab with focus false: $(last_call)" ;;
      "do tab.new "*) ;;
      *) fail "$row: the tab was not opened last: $(last_call)" ;;
    esac
  done
}

# An app that answers with no layout, as with its window closed, is no reason
# to stop: herdr-core runs the agent.
case_task_start_runs_with_the_app_closed() {
  task_demo api
  printf '#!/usr/bin/env bash\necho "$*" >> "%s"\nexit 0\n' "$TMP/herdr-calls.log" | stand_in "$TMP/bin/herdr-app"
  "$E" task start demo ABC-1 >"$TMP/out" 2>"$TMP/err" || fail "exited non-zero with the app closed: $(cat "$TMP/err")"
  ! grep -q 'not running' "$TMP/out" "$TMP/err" || fail "said something is not running: $(cat "$TMP/out" "$TMP/err")"
  [ -d "$T/abc-1-x/api" ] || fail "made no task"
  [ "$(tab_calls)" = 0 ] || fail "opened a tab"
  [ "$(hc_runs)" = 1 ] || fail "did not start the agent in herdr-core: $(hc_calls)"
}

case_task_start_repo_path_with_a_space() {
  space_made demo
  make_git_repo "$HOME/Dev/my api"
  space_repo_made demo "$HOME/Dev/my api"
  linear_has_card ABC-1 X feat
  stub_core
  "$E" task start demo ABC-1 >/dev/null || fail "task start exited non-zero"
  [ "$(branch_of "$P/demo/tasks/abc-1-x/my api")" = feat/abc-1-x ] || fail "no worktree at a path with a space"
  [ "$(last_call)" = "$(start_tab abc-1-x "$P/demo/tasks/abc-1-x/my api")" ] || fail "wrong last call: $(last_call)"
}

# The tab could not be opened: the task is kept, and the message says where it is.
case_task_start_keeps_the_task_when_the_tab_fails() {
  task_demo api
  stand_in "$TMP/bin/herdr-app" <<'EOF'
#!/usr/bin/env bash
[ "$1" = status ] && echo '  "layout": "test",'
[ "$2" = tab.new ] && exit 1
exit 0
EOF
  "$E" task start demo ABC-1 >/dev/null 2>"$TMP/err" && fail "exited zero when the tab could not be opened"
  [ -d "$T/abc-1-x/api" ] || fail "removed the task"
  grep -qF "$T/abc-1-x/api" "$TMP/err" || fail "did not say where the task is: $(cat "$TMP/err")"
}

# With the app closed, herdr-core could not start the task's terminal: the
# task is kept in the same way, and hc's own words are passed on.
case_task_start_keeps_the_task_when_herdr_core_fails() {
  task_demo api; app_closed
  core_run_fails
  "$E" task start demo ABC-1 >/dev/null 2>"$TMP/err" && fail "exited zero when herdr-core could not start the terminal"
  [ -d "$T/abc-1-x/api" ] || fail "removed the task"
  has_branch "$API" feat/abc-1-x || fail "deleted the branch"
  grep -qF "$T/abc-1-x/api" "$TMP/err" || fail "did not say where the task is: $(cat "$TMP/err")"
  grep -q 'no room for another terminal' "$TMP/err" || fail "did not say what hc said: $(cat "$TMP/err")"
}

# --- tasks: starting the work with the Herdr app closed ---------------------

# With the app closed, the task is made as it is with the app open, and
# herdr-core starts its terminal itself: in the worktree, labelled for the
# task, in the wrapper the app's tabs have, running the line that the app's
# tab would run.
case_task_start_starts_in_herdr_core() {
  task_demo api; app_closed
  linear_answers "$(card_answer ABC-122 'Insert task here' feat)"
  out=$(SHELL=/bin/zsh "$E" task start demo ABC-122 2>"$TMP/err") || fail "task start exited non-zero: $(cat "$TMP/err")"
  local task=abc-122-insert-task-here wt opts flag want
  wt=$T/$task/api
  [ "$(branch_of "$wt" 2>&1)" = "feat/$task" ] || fail "no worktree on feat/$task: $(ls "$T" 2>&1)"
  [ "$(head_of "$wt")" = "$(head_of "$API" origin/main)" ] || fail "not cut from origin/main"
  [ "$(hc_runs)" = 1 ] || fail "expected one hc run, got $(hc_runs): $(hc_calls)"
  [ "$(tab_calls)" = 0 ] || fail "asked the closed app for a tab: $(cat "$TMP/herdr-calls.log")"
  ! grep -q '^do ' "$TMP/herdr-calls.log" || fail "asked the closed app to do something: $(cat "$TMP/herdr-calls.log")"
  opts=$(hc_run_opts)
  for flag in --bg --keep --no-parent --json; do
    jq -e --arg f "$flag" 'index($f) != null' <<< "$opts" >/dev/null || fail "hc run has no $flag: $opts"
  done
  jq -e --arg d "$wt" '.[index("--cwd") + 1] == $d' <<< "$opts" >/dev/null || fail "hc run is not in the worktree: $opts"
  for want in ocnus.space=demo ocnus.card=ABC-122 "ocnus.tab=$task"; do
    [ "$(hc_run_label "${want%%=*}")" = "${want#*=}" ] || fail "no label $want: $opts"
  done
  grep -Eqx "sp$HEX32" <<<"$(hc_run_label herdr.space)" || fail "herdr.space is not an id of Herdr's form: $opts"
  grep -Eqx "tb$HEX32" <<<"$(hc_run_label herdr.tab)" || fail "herdr.tab is not an id of Herdr's form: $opts"
  want=$(jq -cn '["/bin/zsh", "-lic", "\"$@\"; exec \"$0\" -li", "/bin/zsh", "/bin/sh", "-c", "ocnus task build demo ABC-122"]')
  [ "$(hc_run_argv)" = "$want" ] || fail "wrong command: $(hc_run_argv)"
  case $out in *"agent     starting in the tab: ocnus task build demo ABC-122"*) ;; *) fail "did not say the agent is starting: $out" ;; esac
  case $out in *herdr-core*'hc attach t9'*) ;; *) fail "did not say where the agent is, and how to see it: $out" ;; esac
  case $out in *"Opened task '$task' on branch feat/$task"*) ;; *) fail "did not say the task was opened: $out" ;; esac
  ! grep -q 'not running' "$TMP/err" || fail "said something is not running: $(cat "$TMP/err")"
  # The log is read whole before grep: grep -q stops at the start row, and the
  # notes under it would then find the pipe closed.
  out=$("$E" task log demo ABC-122 2>&1) || fail "task log exited non-zero: $out"
  grep -q 'start      done, then refresh' <<<"$out" || fail "the start was not recorded: $out"
}

# With several repos the terminal is in the task folder, as the app's tab is,
# and setup runs in it first when it is on.
case_task_start_starts_in_herdr_core_several_repos() {
  setup_on
  stub_just; task_demo api web; give_setup api; app_closed
  out=$("$E" task start demo ABC-1 2>"$TMP/err") || fail "task start exited non-zero: $(cat "$TMP/err")"
  [ -d "$T/abc-1-x/api" ] && [ -d "$T/abc-1-x/web" ] || fail "missing a worktree: $(ls "$T/abc-1-x" 2>&1)"
  [ "$(hc_runs)" = 1 ] || fail "expected one hc run, got $(hc_runs): $(hc_calls)"
  jq -e --arg d "$T/abc-1-x" '.[index("--cwd") + 1] == $d' <<< "$(hc_run_opts)" >/dev/null ||
    fail "hc run is not in the task folder: $(hc_run_opts)"
  [ "$(hc_run_label ocnus.tab)" = abc-1-x ] || fail "the terminal is not labelled for the task: $(hc_run_opts)"
  jq -e --arg l "(cd ./'api' && just setup) && ocnus task build demo ABC-1" '.[4:] == ["/bin/sh", "-c", $l]' \
    <<< "$(hc_run_argv)" >/dev/null || fail "the terminal does not run setup, then the agent: $(hc_run_argv)"
  case $out in *"setup     api (running in the tab)"*) ;; *) fail "did not report setup: $out" ;; esac
  case $out in *"setup     web skipped: no justfile"*) ;; *) fail "did not report the skipped repo: $out" ;; esac
}

# herdr-core stopped: task start starts it before it makes the task, with the
# app open or closed.
case_task_start_starts_herdr_core() {
  task_demo api; : > "$TMP/core-stopped"
  linear_answers "$(card_answer ABC-1 X feat)" "$(card_answer ABC-2 Y feat)"
  out=$("$E" task start demo ABC-1 2>"$TMP/err") || fail "task start exited non-zero: $(cat "$TMP/err")"
  grep -qx 'server start' <<<"$(hc_calls)" || fail "did not start herdr-core: $(hc_calls)"
  [ ! -e "$TMP/core-stopped" ] || fail "herdr-core is still stopped"
  [ -d "$T/abc-1-x/api" ] || fail "made no task once herdr-core was started"
  [ "$(tab_calls)" = 1 ] || fail "opened no tab once herdr-core was started"
  case $out in *"Started herdr-core"*"Making task 'abc-1-x'"*) ;; *) fail "did not start herdr-core, then make the task: $out" ;; esac
  : > "$TMP/core-stopped"; app_closed; : > "$TMP/hc-calls.log"
  "$E" task start demo ABC-2 >/dev/null 2>"$TMP/err" || fail "task start exited non-zero with the app closed: $(cat "$TMP/err")"
  [ -d "$T/abc-2-y/api" ] || fail "made no task with the app closed"
  [ "$(hc_calls | grep -E '^(server start|run )' | cut -d' ' -f1 | tr '\n' ' ')" = 'server run ' ] ||
    fail "did not start herdr-core, then the agent: $(hc_calls)"
}

# Run from inside a Claude Code session, as an agent runs task new and a
# write-up agent runs task start, each hands hc and herdr-app none of the
# session's variables. herdr-core, which it starts here, would keep them for
# every terminal it runs, and a claude that sees
# CLAUDE_CODE_CHILD_SESSION saves no transcript. With herdr-core stopped
# before each row, with the app open, then closed.
case_task_new_and_start_leave_claude_variables_out_of_herdr() {
  in_claude_session
  new_and_start_demo
  linear_answers "$(card_answer ABC-1 X feat)" "$(card_answer ABC-2 Y feat)"
  local state cmd card dir row calls want
  while read -r state cmd card dir; do
    row="task $cmd, app $state"
    [ "$state" = open ] || app_closed
    : > "$TMP/core-stopped"; env_logs_afresh
    task_row "$cmd" "$card" >/dev/null 2>"$TMP/err" || fail "$row: exited non-zero: $(cat "$TMP/err")"
    [ "$dir" = - ] || [ -d "$T/$dir/api" ] || fail "$row: made no task"
    calls=$(env_calls hc | tr '\n' ',')
    if [ "$state" = open ]; then
      for want in 'server status' 'server start' 'label t9'; do
        case ",$calls" in *",$want,"*) ;; *) fail "$row: hc was not asked for $want: $calls" ;; esac
      done
      calls=$(env_calls herdr | tr '\n' ',')
      for want in status 'do space.new' 'do tab.new'; do
        case ",$calls" in *",$want,"*) ;; *) fail "$row: herdr-app was not asked for $want: $calls" ;; esac
      done
    else
      for want in 'server status' 'server start' 'run --bg'; do
        case ",$calls" in *",$want,"*) ;; *) fail "$row: hc was not asked for $want: $calls" ;; esac
      done
    fi
    saw_no_session hc "$row"
    saw_no_session herdr "$row"
  done <<'ROWS'
open new ABC-122 -
open start ABC-1 abc-1-x
closed new ABC-123 -
closed start ABC-2 abc-2-y
ROWS
}

# herdr-core does not start: task new stops before anything is started, and
# task start before anything is made, saying what hc said and how to start
# it. Never that Herdr is not running.
case_task_new_and_start_say_when_herdr_core_will_not_start() {
  new_and_start_demo; : > "$TMP/core-stopped"; : > "$TMP/core-wont-start"
  local closed cmd card row
  for closed in no yes; do
    [ "$closed" = no ] || app_closed
    for cmd in new start; do
      card=$(row_card "$cmd") row="task $cmd, app closed: $closed"
      : > "$TMP/herdr-calls.log"; : > "$TMP/hc-calls.log"
      task_row "$cmd" "$card" >"$TMP/out" 2>"$TMP/err"
      [ "$?" = 1 ] || fail "$row: did not exit 1 when herdr-core would not start"
      grep -q 'herdr-core' "$TMP/err" && grep -q 'hc server start' "$TMP/err" ||
        fail "$row: did not name herdr-core and hc server start: $(cat "$TMP/err")"
      grep -q 'address already in use' "$TMP/err" || fail "$row: did not say what hc said: $(cat "$TMP/err")"
      ! grep -q 'Herdr is not running' "$TMP/out" "$TMP/err" || fail "$row: said Herdr is not running: $(cat "$TMP/err")"
      if [ "$cmd" = new ]; then
        [ "$(hc_runs)" = 0 ] || fail "$row: started an agent in herdr-core: $(hc_calls)"
        [ "$(tab_calls)" = 0 ] || fail "$row: opened a tab"
        ! grep -q '^do ' "$TMP/herdr-calls.log" || fail "$row: asked the app to do something: $(cat "$TMP/herdr-calls.log")"
        ! start_logged "$card" || fail "$row: recorded a start"
      else
        nothing_started "$row"
      fi
    done
  done
}

# herdr-app and hc both come with Herdr, so either one missing is Herdr not
# installed: task new and task start say how to install it, and start or
# make nothing.
case_task_new_and_start_without_herdr() {
  new_and_start_demo
  mkdir "$TMP/away"
  local gone c cmd card row
  for gone in "herdr-app hc" hc herdr-app; do
    for c in $gone; do mv "$TMP/bin/$c" "$TMP/away/$c"; done
    for cmd in new start; do
      card=$(row_card "$cmd") row="task $cmd, no $gone"
      : > "$TMP/herdr-calls.log"; : > "$TMP/hc-calls.log"
      task_row "$cmd" "$card" >"$TMP/out" 2>"$TMP/err"
      [ "$?" = 1 ] || fail "$row: did not exit 1"
      grep -qF 'curl -fsSL https://releases.herdr.dev/app/install.sh | sh' "$TMP/err" ||
        fail "$row: did not give the install line: $(cat "$TMP/err")"
      ! grep -q 'not running' "$TMP/out" "$TMP/err" || fail "$row: said something is not running: $(cat "$TMP/err")"
      [ ! -s "$TMP/herdr-calls.log" ] && [ ! -s "$TMP/hc-calls.log" ] ||
        fail "$row: asked Herdr something: $(cat "$TMP/herdr-calls.log" "$TMP/hc-calls.log")"
      if [ "$cmd" = new ]; then
        ! start_logged "$card" || fail "$row: recorded a start"
      else
        nothing_started "$row"
      fi
    done
    for c in $gone; do mv "$TMP/away/$c" "$TMP/bin/$c"; done
  done
}

# --- tasks: what must survive, and what must not be left half-made ----------

case_task_start_refuses_a_repo_with_no_commits() {
  task_demo api
  git init -q -b main "$HOME/Dev/web"
  space_repo_made demo "$HOME/Dev/web"
  "$E" task start demo ABC-1 >/dev/null 2>&1 && fail "accepted a repo with no commits"
  [ ! -e "$T" ] || fail "left a tasks folder behind"
  has_branch "$API" feat/abc-1-x && fail "left the branch behind in api"
}

# web's post-checkout hook interrupts ocnus while it is making worktrees.
case_task_start_undoes_an_interrupted_run() {
  task_demo api web
  mkdir -p "$HOME/Dev/web/.git/hooks"
  printf '#!/bin/sh\nkill -TERM "$(ps -o ppid= -p $PPID | tr -d " ")"\n' | stand_in "$HOME/Dev/web/.git/hooks/post-checkout"
  "$E" task start demo ABC-1 >/dev/null 2>&1 && fail "exited zero after being interrupted"
  [ ! -e "$T" ] || fail "left a tasks folder behind: $(ls "$T" "$T"/* 2>/dev/null | tr '\n' ' ')"
  has_branch "$API" feat/abc-1-x && fail "left the branch behind in api"
  has_branch "$HOME/Dev/web" feat/abc-1-x && fail "left the branch behind in web"
}

# The space could not be shown: the task is kept, and the message says where it is.
case_task_start_keeps_the_task_when_the_space_fails() {
  task_demo api
  stand_in "$TMP/bin/herdr-app" <<'STUB'
#!/usr/bin/env bash
[ "$1" = status ] && echo '  "layout": "test",'
[ "$2" = space.new ] && exit 1
exit 0
STUB
  "$E" task start demo ABC-1 >/dev/null 2>"$TMP/err" && fail "exited zero when the space could not be shown"
  [ -d "$T/abc-1-x/api" ] || fail "removed the task"
  grep -qF "$T/abc-1-x/api" "$TMP/err" || fail "did not say where the task is: $(cat "$TMP/err")"
}

case_task_start_branch_has_no_upstream() {
  task_demo api
  "$E" task start demo ABC-1 >/dev/null || fail "task start exited non-zero"
  git -C "$T/abc-1-x/api" rev-parse -q --verify '@{u}' >/dev/null 2>&1 && fail "the new branch tracks $(git -C "$T/abc-1-x/api" rev-parse --abbrev-ref '@{u}')"
}

# A task folder deleted by hand leaves git thinking its worktree is still there.
case_task_start_over_a_folder_deleted_by_hand() {
  task_demo api
  linear_answers "$(card_answer ABC-1 X feat)" "$(card_answer ABC-1 X fix)"
  "$E" task start demo ABC-1 >/dev/null || fail "first task start exited non-zero"
  rm -rf "$T/abc-1-x"
  "$E" task start demo ABC-1 >/dev/null 2>&1 || fail "could not make a task where one was deleted by hand"
  [ "$(branch_of "$T/abc-1-x/api")" = fix/abc-1-x ] || fail "no worktree on fix/abc-1-x"
}

# A worktree whose folder is away for a while (an unmounted drive) must still work when it is back.
case_task_start_leaves_other_worktrees_alone() {
  task_demo api
  mkdir -p "$TMP/drive"
  git -C "$API" worktree add -q -b other "$TMP/drive/other" main
  echo staged > "$TMP/drive/other/f.txt"; git -C "$TMP/drive/other" add f.txt
  mv "$TMP/drive" "$TMP/drive.away"
  "$E" task start demo ABC-1 >/dev/null || fail "task start exited non-zero"
  mv "$TMP/drive.away" "$TMP/drive"
  [ "$(git -C "$TMP/drive/other" status --porcelain 2>/dev/null)" = "A  f.txt" ] || fail "another worktree was broken: $(git -C "$TMP/drive/other" status --porcelain 2>&1)"
}

# --- tasks: targets ---------------------------------------------------------

case_task_start_one_target_with_a_group() {
  setup_on
  stub_just; task_demo api web; give_setup api
  out=$("$E" task start demo ABC-1 api:athlete) || fail "task start exited non-zero"
  [ "$(branch_of "$T/abc-1-x/api")" = feat/abc-1-x ] || fail "no worktree for the named repo"
  [ ! -e "$T/abc-1-x/web" ] || fail "made a worktree for a repo that was not named"
  has_branch "$HOME/Dev/web" feat/abc-1-x && fail "made a branch in a repo that was not named"
  [ ! -e "$T/abc-1-x/CLAUDE.md" ] && [ ! -L "$T/abc-1-x/CLAUDE.md" ] || fail "linked the space doc beside one repo"
  [ "$(last_call)" = "$(start_tab abc-1-x "$T/abc-1-x/api" 'just setup athlete && ocnus task build demo ABC-1')" ] ||
    fail "the tab is not in the worktree, running setup for the group: $(last_call)"
  case $out in *"setup     api athlete (running in the tab)"*) ;; *) fail "did not report the group: $out" ;; esac
}

case_task_start_several_groups() {
  setup_on
  stub_just; task_demo api; give_setup api
  "$E" task start demo ABC-1 api:athlete,coach >/dev/null || fail "task start exited non-zero"
  [ "$(tab_line)" = "just setup athlete coach && ocnus task build demo ABC-1" ] || fail "wrong line for the tab: $(tab_line)"
}

case_task_start_several_targets() {
  setup_on
  stub_just; task_demo api web docs; give_setup api; give_setup web
  "$E" task start demo ABC-1 web:coach api >/dev/null || fail "task start exited non-zero"
  [ "$(tab_line)" = "(cd ./'api' && just setup) && (cd ./'web' && just setup coach) && ocnus task build demo ABC-1" ] || fail "wrong line for the tab: $(tab_line)"
  [ -d "$T/abc-1-x/api" ] && [ -d "$T/abc-1-x/web" ] || fail "missing a named repo's worktree"
  [ ! -e "$T/abc-1-x/docs" ] || fail "made a worktree for a repo that was not named"
  is_link_to "$T/abc-1-x/CLAUDE.md" ../../SPACE.md || fail "no space doc link for a task of several repos"
  [ "$(tab_calls)" = 1 ] && grep '^do tab\.new ' "$TMP/herdr-calls.log" | sed 's/^do tab\.new //' |
    jq -e --arg d "$T/abc-1-x" '.name == "abc-1-x" and .folder == $d' >/dev/null ||
    fail "the tab is not in the task folder: $(last_call)"
}

case_task_start_a_target_without_a_group() {
  setup_on
  stub_just; task_demo api web; give_setup web
  "$E" task start demo ABC-1 web >/dev/null || fail "task start exited non-zero"
  [ "$(tab_line)" = "just setup && ocnus task build demo ABC-1" ] || fail "wrong line for the tab: $(tab_line)"
  [ "$(branch_of "$T/abc-1-x/web")" = feat/abc-1-x ] || fail "no worktree for the named repo"
  [ ! -e "$T/abc-1-x/api" ] || fail "made a worktree for a repo that was not named"
}

# A repo the task did not name can be broken without stopping it.
case_task_start_ignores_an_unnamed_broken_repo() {
  task_demo api web
  rm -rf "$HOME/Dev/web"
  "$E" task start demo ABC-1 api >/dev/null 2>&1 || fail "a missing repo that was not named stopped the task"
  [ -d "$T/abc-1-x/api" ] || fail "no worktree"
}

case_task_start_refuses_bad_targets() {
  task_demo api web
  local t
  for t in nope api:athlete,nope/x "api:" "api:a,,b" "api:Athlete" "api:a b" "api:a;b" 'api:$x' "api:a'b" "api:-a" ":athlete" \
           "api:a:b" "api:a
b" "api:a
"; do
    "$E" task start demo ABC-1 "$t" >/dev/null 2>&1 && fail "accepted the target '$t'"
    [ ! -e "$T" ] || { fail "made a tasks folder for the target '$t'"; rm -rf "$T"; }
    has_branch "$API" feat/abc-1-x && fail "made a branch for the target '$t'"
  done
}

# What counts as a letter must not depend on the caller's locale: in some, a
# range like a-z takes in uppercase letters and even shell punctuation.
case_task_start_refuses_bad_groups_in_any_locale() {
  task_demo api
  local loc t
  for loc in en_US.ISO8859-1 en_US.US-ASCII kk_KZ.PT154; do
    for t in "api:Athlete" 'api:a$(id)' "api:a|b" "api:a&&b"; do
      LC_ALL=$loc "$E" task start demo ABC-1 "$t" >/dev/null 2>&1 && fail "accepted '$t' under $loc"
      [ ! -e "$T" ] || { fail "made a tasks folder for '$t' under $loc"; rm -rf "$T"; git -C "$API" worktree prune; git -C "$API" branch -q -D feat/abc-1-x; }
    done
  done
}

# A repo the task did not name is not fetched either.
case_task_start_does_not_fetch_an_unnamed_repo() {
  task_demo api web
  git clone -q "$HOME/Dev/web.origin.git" "$TMP/other"
  git -C "$TMP/other" -c user.name=t -c user.email=t@t commit -q --allow-empty -m newer
  git -C "$TMP/other" push -q origin main
  local before
  before=$(head_of "$HOME/Dev/web" origin/main)
  "$E" task start demo ABC-1 api >/dev/null || fail "task start exited non-zero"
  [ "$(head_of "$HOME/Dev/web" origin/main)" = "$before" ] || fail "fetched a repo that was not named"
}

case_task_start_refuses_a_repo_named_twice() {
  task_demo api web
  "$E" task start demo ABC-1 api:athlete api:coach >/dev/null 2>"$TMP/err" && fail "accepted a repo named twice"
  grep -q comma "$TMP/err" || fail "did not say to use a comma: $(cat "$TMP/err")"
  [ ! -e "$T" ] || fail "made a tasks folder"
}

case_task_start_lists_repos_for_an_unknown_target() {
  task_demo api web
  "$E" task start demo ABC-1 nope >/dev/null 2>"$TMP/err" && fail "accepted an unknown repo"
  grep -q api "$TMP/err" && grep -q web "$TMP/err" || fail "did not list the space's repos: $(cat "$TMP/err")"
}
