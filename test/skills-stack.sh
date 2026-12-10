# Tests for what the skills and the task-build prompt say of a stacked slice:
# the refresh step's read of the slice below, its pull request into its base,
# task restack and the one forced push, a change below that conflicts, a
# stack on GitHub, and a pull request below closed without merging.
# No agent runs here: these only read the text. Sourced by test/run.sh.

# What the skills areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/skills.sh"

# --- a stacked slice --------------------------------------------------------

# With stacking on, a slice starts on the slice below's branch before that
# slice has merged, so the refresh step checks the Plan against that branch,
# in place of what has merged: `task stack` names each repo's base and the
# commit it sits on, and the refresh step reads all the slice below changed,
# against the default branch, what else reached its branch since the Plan's
# time, and the code at that commit.
case_refresh_reads_the_slice_below_for_a_stacked_slice() {
  local skill=$REPO/skills/sdlc-refresh/SKILL.md section want
  section=$(awk '/^## / { if (on) exit } /^## 2\. / { on = 1 } on' "$skill")
  [ -n "$section" ] || { fail "sdlc-refresh has no section 2"; return; }
  for want in '**A stacked slice.**' 'ocnus task stack <space> <card ID>' 'whose base is not the default branch' \
      'read that branch in place of what has merged' 'git diff origin/<branch>...<the commit>' \
      "git log --first-parent --since=<the Plan's time> --format='%h %cI %s' --name-only <the commit>" \
      'git show <the commit>:<path>' 'When `ocnus task stack` fails'; do
    case $section in *"$want"*) ;; *) fail "sdlc-refresh's section 2 does not say, for a stacked slice: $want" ;; esac
  done
  case $(profile_field "$skill" description) in
    *"for a slice stacked on the slice below, what that slice's branch holds"*) ;;
    *) fail "sdlc-refresh's description does not say it reads the slice below's branch for a stacked slice" ;;
  esac
}

# A stacked slice's slice below is the slice it needs that itself needs every
# other slice it needs, whatever its number, which need not be the slice
# before it: the refresh step's read of a stacked slice, in sdlc-refresh's
# section 2, and sdlc-pr's section 9 each say so, and neither skill calls it
# the slice before it under the same parent.
case_skills_name_the_slice_below_by_what_the_slice_needs() {
  local name section want='once the slice below it, the slice it needs that itself needs every other slice it needs, has passed its review step'
  for name in sdlc-refresh sdlc-pr; do
    if [ "$name" = sdlc-pr ]; then
      section=$(pr_section 9)
    else
      section=$(awk '/^## / { if (on) exit } /^## 2\. / { on = 1 } on' "$REPO/skills/$name/SKILL.md")
    fi
    case $section in
      *"**A stacked slice.**"*"$want"* | *"## 9. A stacked slice"*"$want"*) ;;
      *) fail "$name does not say, of a stacked slice, that it starts $want" ;;
    esac
    ! grep -qF 'the slice before it under the same parent' "$REPO/skills/$name/SKILL.md" ||
      fail "$name still says the slice below is the slice before it under the same parent"
  done
}

# A stacked slice's pull request goes into the slice below's branch, as `task
# stack` names it, and is never a draft. sdlc-pr runs `task stack`, then `task
# restack`, before anything else; it finds the work against the commit `task
# stack` names, opens each pull request with ocnus pr open --base <that base>,
# and brings it up to date with `task restack`, never a merge, also when
# woken for a conflict, or for a pull request ocnus's watch could not move
# into the default branch, which it records first as the answer. The message
# it takes up is the one stack.sh sends.
case_pr_opens_a_stacked_slice_into_its_base() {
  local skill=$REPO/skills/sdlc-pr/SKILL.md section first want
  section=$(pr_section 9)
  [ -n "$section" ] || { fail "sdlc-pr has no section 9 for a stacked slice"; return; }
  case $section in '## 9. A stacked slice'*) ;; *) fail "sdlc-pr's section 9 is not A stacked slice" ;; esac
  first=$(awk '/^## / { if (on) exit; on = 1 } on' "$skill")
  case $first in
    *'8. Run `ocnus task stack <space> <card ID>`.'*'run `ocnus task restack <space> <card ID>` now'*) ;;
    *) fail "sdlc-pr does not run task stack, then task restack, before it pushes anything" ;;
  esac
  for want in 'ocnus pr open <space> <card ID> <repo> --base <the base task stack names> --title <title> --body-file <file>' \
      'never as a draft' 'which never opens a draft' 'which `ocnus pr check` gives on the repo'"'"'s line' \
      'git log --oneline <the commit task stack names>..HEAD' \
      "in place of section 8's merge" 'never a merge' 'GIT_EDITOR=true git rebase --continue' '`ocnus tests run`' \
      'hand off as `done` with `review` next' '**Brought up to date:**'; do
    case $section in *"$want"*) ;; *) fail "sdlc-pr's section 9 does not say: $want" ;; esac
  done
  ! grep -qF -- '--draft' "$skill" || fail "sdlc-pr opens a pull request as a draft: $(grep -nF -- '--draft' "$skill")"
  case $(pr_section 4) in
    *"A stacked repo's goes into its base instead, never as a draft, as section 9 says."*'or into its base for a stacked repo'*) ;;
    *) fail "sdlc-pr's section 4 does not open a stacked repo's pull request into its base and check it there" ;;
  esac
  case $(pr_before_the_first_push_part) in
    *'A stacked repo is left out too'*) ;;
    *) fail "sdlc-pr merges the default branch into a stacked repo before its first push" ;;
  esac
  case $(pr_up_to_date_section) in
    *'bring its pull request up to date as section 9 says, by `ocnus task restack`, and never by a merge'*) ;;
    *) fail "sdlc-pr's section 8 does not send a stacked repo to section 9" ;;
  esac
  case $(pr_wait_section) in
    *"\`could not be moved into its default branch, seen by ocnus's watch, <its link>\`"*'- **A stacked pull request that could not be moved into its default branch.** Bring it up to date with `ocnus task restack`'*) ;;
    *) fail "sdlc-pr's wait does not record and take up a pull request ocnus's watch could not move" ;;
  esac
  grep -qE '^\| A message from `ocnus-merges` says a stacked pull request could not be moved' "$skill" ||
    fail "sdlc-pr's 'If something goes wrong' has no row for a pull request ocnus's watch could not move"
  grep -qF 'msg="ocnus-merges: $url could not be moved into its default branch once the $FORGE_PULL below it merged: ' "$REPO/cli/lib/stack.sh" ||
    fail "ocnus's watch does not send the message sdlc-pr takes up for a pull request it could not move"
}

# The one forced push is `task restack`'s, of a stacked slice's own branch,
# with lease. sdlc-pr shows no forced git push, says never to force one
# yourself, and each of its lines that names --force names `task restack`,
# or says never. Every push it has the agent make is never forced: the
# first, in section 4, and a change asked for, in section 6.
case_pr_keeps_every_other_push_never_forced() {
  local skill=$REPO/skills/sdlc-pr/SKILL.md line
  ! grep -qE -- 'git push[^`]*(--force|-f( |`)|[+])' "$skill" || fail "sdlc-pr shows a forced push: $(grep -E -- 'git push[^`]*(--force|-f( |`)|[+])' "$skill")"
  while IFS= read -r line; do
    case $line in
      *'task restack'* | *[Nn]ever*) ;;
      *) fail "sdlc-pr names a forced push without task restack or never: $line" ;;
    esac
  done < <(grep -F -- '--force' "$skill")
  grep -qF "Push the task's branch and nothing else, and never forced. The one forced push is \`ocnus task restack\`'s, of a stacked slice's own branch once it is rebased, with lease, as section 9 says: never force a push yourself." "$skill" ||
    fail "sdlc-pr does not say the one forced push is task restack's, and never to force one yourself"
  case $(pr_section 9) in
    *'It is the only push ever forced. Never force a push yourself'*'push every other branch never forced'*) ;;
    *) fail "sdlc-pr's section 9 does not keep every other push never forced" ;;
  esac
  grep -qF 'never forced' <<<"$(pr_section 4 | grep -E "^1\. Push the task's branch")" ||
    fail "sdlc-pr's first push is not never forced"
  grep -qF 'never forced' <<<"$(pr_section 6 | grep -E '^4\. ' | grep -F 'git push')" ||
    fail "sdlc-pr's push of a change asked for is not never forced"
}

# A stacked task's build step and review step begin with `task restack`, as
# the pr step does, so that an agent at work when a change below reached the
# slice below's branch takes it in its own turn, where ocnus's watch left it.
# Neither pushes: once GitHub has the task's branch, the pr step brings it up
# to date. Each settles a rebase that conflicts as sdlc-pr's section 9 says,
# asking the human when a resolution would change a Done when item, and takes
# up ocnus's watch's wake for a change below that conflicts, recording what
# it saw first, as the answer.
case_build_and_review_begin_with_task_restack() {
  local s first want
  for s in sdlc-build sdlc-review; do
    first=$(awk '/^## / { if (on) exit; on = 1 } on' "$REPO/skills/$s/SKILL.md")
    for want in '8. Run `ocnus task stack <space> <card ID>`.' 'run `ocnus task restack <space> <card ID>`' \
        "unless GitHub has the task's branch already" 'as section 9 of the `sdlc-pr` skill says' \
        'when a resolution would change what a Done when item says' 'starts with `ocnus-merges:`' \
        "\`a change below conflicts, seen by ocnus's watch, <the slice below>\`"; do
      case $first in *"$want"*) ;; *) fail "$s's first section does not say: $want" ;; esac
    done
  done
}

# ocnus's watch brings a change below into a stacked slice by itself, and
# wakes its agent only for one that conflicts with the card's work. sdlc-pr
# records that wake first, as the answer, then brings the slice up to date
# with `task restack`, as section 9 says, asking the human only when section
# 8 would, as when a resolution would change what a Done when item says. Its
# 'If something goes wrong' has the row, and the watch sends the message the
# skills take up.
case_pr_takes_a_change_below_that_conflicts() {
  local wait want
  wait=$(pr_wait_section)
  for want in "\`a change below conflicts, seen by ocnus's watch, <the slice below>\`" \
      '- **A change below that conflicts.** Bring it up to date with `ocnus task restack`, as section 9 says' \
      'Ask the human only when section 8 would' 'when a resolution would change what a Done when item says'; do
    case $wait in *"$want"*) ;; *) fail "sdlc-pr's wait does not say: $want" ;; esac
  done
  case $(pr_section 9) in
    *'**A change below reaches it by itself.**'*'wakes you only for one that conflicts with the card'"'"'s work'*) ;;
    *) fail "sdlc-pr's section 9 does not say a change below reaches the slice by itself" ;;
  esac
  grep -qE '^\| A message from `ocnus-merges` says a change below conflicts' "$REPO/skills/sdlc-pr/SKILL.md" ||
    fail "sdlc-pr's 'If something goes wrong' has no row for a change below that conflicts"
  grep -qF 'as the sdlc skills say for a change below that conflicts."' "$REPO/cli/lib/stack.sh" ||
    fail "ocnus's watch does not send the message the skills take up for a change below that conflicts"
}

# In each repo, a stacked slice sits on the nearest slice down that has
# commits of its own there, the slice below or one further down, never on a
# slice that did not change the repo, whose branch GitHub never gets: sdlc-pr's
# section 9 says so, that a repo no slice below has changed starts from the
# default branch and is not stacked, and that a change below can stack it
# later on the nearest slice down that has changed it, as ocnus's watch or
# `task restack` does, which moves its open pull request, but not once its
# pull request has merged; and its pull request's description links the
# pull request of the slice the repo sits on. The stacking guide says the
# same of `task start`, and the refresh step reads each repo against the base
# `task stack` names for it.
case_pr_stacks_a_repo_on_the_nearest_slice_down_that_changed_it() {
  local section want
  section=$(pr_section 9)
  for want in 'In each repo, its task'"'"'s branch was cut from the branch of the nearest slice down that has commits of its own there' \
      "A slice opens a pull request only in a repo it changed, so GitHub gets the branch of each slice a repo sits on, and never that of a slice that did not change the repo." \
      "In a repo that no slice below has changed, the task's branch was cut from the default branch, and the repo is not stacked." \
      'A change below can stack a repo that is not stacked yet' \
      "stacks the repo on the branch of the nearest slice down that has changed it, the slice below or one further down, never on the branch of a slice that has not" \
      'A repo whose pull request has merged is left as it is.' \
      "stacked on the pull request of the slice the repo sits on, the slice below's or one further down's, with its link"; do
    case $section in *"$want"*) ;; *) fail "sdlc-pr's section 9 does not say: $want" ;; esac
  done
  grep -qF "cuts the slice's branch in each repo from the branch of the nearest slice down that has commits of its own there" "$ROOT/guide/tasks/stacking-slices.md" ||
    fail "the stacking guide does not say task start stacks each repo on the nearest slice down that changed it"
  grep -qF 'read that branch in place of what has merged, the base `task stack` names for that repo, whichever slice'"'"'s branch it is' "$REPO/skills/sdlc-refresh/SKILL.md" ||
    fail "sdlc-refresh does not read each repo against the base task stack names for it"
}

# A repo on the branch of a slice further down moves onto the branch of a
# nearer slice once that slice changes it, and one whose pull request is in a
# stack on GitHub moves too, off that stack: sdlc-pr's section 9 says so, and
# that ocnus's watch puts it in a stack with the nearer slice's pull request,
# and so does the stacking guide, which says the nearer slice's pull request
# is held back from the old stack until the move has taken it apart.
case_pr_moves_a_repo_in_a_stack_on_github_onto_a_nearer_slice() {
  local section want
  section=$(pr_section 9)
  for want in 'A repo on the branch of a slice further down than the slice below moves the same way onto the branch of a nearer slice once that slice changes it.' \
      "Where its pull request is in a stack on GitHub, the move takes it off that stack, and ocnus's watch puts it in a stack with the nearer slice's pull request once that one is open."; do
    case $section in *"$want"*) ;; *) fail "sdlc-pr's section 9 does not say: $want" ;; esac
  done
  case $section in *'unless its pull request is in a stack on GitHub'*) fail "sdlc-pr's section 9 still leaves a repo in a stack on GitHub where it is" ;; esac
  grep -qF "holding the nearer slice's pull request back from the old stack until the move has taken it apart" "$ROOT/guide/tasks/stacking-slices.md" ||
    fail "the stacking guide does not say a repo in a stack on GitHub moves off it onto a nearer slice"
  ! grep -qF 'which stays in it' "$ROOT/guide/tasks/stacking-slices.md" ||
    fail "the stacking guide still says a repo in a stack on GitHub stays in it"
}

# A stacked slice may reach its pr step before the slice below has opened
# its pull request. Before it pushes anything, and before section 1, sdlc-pr
# reads the pull request below from `ocnus pr check`'s line for each stacked
# repo and its state from `ocnus pr view`: open or merged, it goes straight
# on, recording nothing; not there yet, or closed, it pushes nothing, opens
# nothing and records the wait, pr waiting with a summary, which is no
# question, then ends its turn asking nothing. Once ocnus's watch says the
# pull request below is open, it records that first, as the answer, and
# runs the step from the top. The build prompt says what the status is, and
# the message it takes up is the one stack.sh sends.
case_pr_waits_for_the_pull_request_below() {
  local skill=$REPO/skills/sdlc-pr/SKILL.md first section bullet want
  first=$(awk '/^## / { if (on) exit; on = 1 } on' "$skill")
  case $first in
    *'8. Run `ocnus task stack <space> <card ID>`.'*'Then, still before section 1, check the pull request of the slice below'*'push nothing, in any repo, and record the wait it gives'*) ;;
    *) fail "sdlc-pr does not check the pull request below before it pushes anything" ;;
  esac
  section=$(pr_section 9)
  bullet=$(awk '/^- \*\*/ { on = 0 } /^- \*\*Wait for the pull request below\.\*\*/ { on = 1 } on' <<< "$section")
  [ -n "$bullet" ] || { fail "sdlc-pr's section 9 does not say to wait for the pull request below"; return; }
  for want in 'once `task restack` has run, and before section 1, run `ocnus pr check <space> <card ID>`' \
      '`stacked on <the base task stack names>:`' '`no pull request yet`' \
      '`no pull request to wait for` where that slice has no commits of its own on that branch, and so opens no pull request from it: such a repo counts for nothing here.' \
      '`ocnus pr view <its link> --json`' 'once the pull request below is open, or once the slice below has merged' \
      'When each is `open` or `merged`, go straight on to section 1, and record nothing for it.' \
      "or its pull request's state is \`closed\`, push nothing, in any repo, open no pull request, and record the wait" \
      'It is no question to the human' 'step: pr' 'status: waiting' 'summary: <' \
      'Then end your turn, asking nothing.' 'run this step again from the top then'; do
    case $bullet in *"$want"*) ;; *) fail "sdlc-pr's wait for the pull request below does not say: $want" ;; esac
  done
  case $bullet in *'question:'* | *'options:'*) fail "sdlc-pr's wait asks the human something: $bullet" ;; esac
  grep -qF -- "| A message from \`ocnus-merges\` says the pull request of the slice below is open or has merged, or that the slice below has merged, while this step waits for it | Record it first, as the answer: \`open below, seen by ocnus's watch, <its link, or the slice below>\`. Then run this step again from the top" "$skill" ||
    fail "sdlc-pr's 'If something goes wrong' has no row for the pull request below once it is open"
  grep -qF -- '- `waiting`: only the sdlc-pr skill records it' "$REPO/prompts/task-build.md" ||
    fail "the task-build prompt does not say what a waiting hand-off is"
  grep -qF 'msg="$msg Run the pr step from the top, as sdlc-pr says."' "$REPO/cli/lib/stack.sh" ||
    fail "ocnus's watch does not send the message sdlc-pr takes up once the pull request below is open"
}

# A slice below that has failed, or has no task on this machine, may never
# open its pull request, so a stacked slice's pr step asks the human what to
# do instead of waiting. sdlc-pr's section 9 says so where it waits, and
# points at two rows of If something goes wrong: one for the wait `task
# handoff` refuses, which pushes nothing and asks as needs-human, naming the
# slice below and which of the two it is, but asks whether to rebuild or to
# cancel where a pull request below is closed; and one for ocnus's watch's
# message once the slice waits, which it records first as the answer, then
# asks the same. The build prompt's waiting bullet sends the agent to it,
# and the refusal and the message are the ones handoff.sh and stack.sh give.
case_pr_asks_when_the_slice_below_cannot_open_its_pull_request() {
  local skill=$REPO/skills/sdlc-pr/SKILL.md bullet want row
  bullet=$(awk '/^- \*\*/ { on = 0 } /^- \*\*Wait for the pull request below\.\*\*/ { on = 1 } on' <<< "$(pr_section 9)")
  for want in 'When the slice below can no longer open its pull request, because its latest hand-off is `failed` or it has no task on this machine, there is nothing to wait for' \
      '`task handoff` refuses the wait, or ocnus'"'"'s watch tells you once you wait' \
      'ask the human what to do instead, as the two rows for it in **If something goes wrong** say.'; do
    case $bullet in *"$want"*) ;; *) fail "sdlc-pr's wait for the pull request below does not say: $want" ;; esac
  done
  row=$(grep -F -- '| `ocnus task handoff` refuses the wait, saying that the slice below has failed or has no task on this machine, so its pull request may never open | ' "$skill" || true)
  [ -n "$row" ] || { fail "sdlc-pr's 'If something goes wrong' has no row for the wait task handoff refuses"; return; }
  for want in 'Push nothing, in any repo, and record no wait.' \
      'When a pull request below is `closed`, ask the human instead whether to rebuild the slice or to cancel it, as the build phase'"'"'s first message says.' \
      'ask the human what to do, as `needs-human`, naming the slice below and which of the two it is' \
      '`question: <the slice below>, the slice below, <has failed, or has no task on this machine>, so its pull request may never open. What should I do?`' \
      'with the options `run this step again once <the slice below> can open its pull request` and `stop here`.' \
      'run this step again from the top, from **Before you push anything**, or hand off as `failed`, as they said'; do
    case $row in *"$want"*) ;; *) fail "sdlc-pr's row for the refused wait does not say: $want" ;; esac
  done
  grep -qF -- "| A message from \`ocnus-merges\` says the slice below has failed or has no task on this machine, so its pull request may never open, while this step waits for it | Record it first, as the answer: \`failed below, seen by ocnus's watch, <the slice below>\`, or \`no task below, seen by ocnus's watch, <the slice below>\`. Then ask the human what to do, as for a wait \`ocnus task handoff\` refuses. Start no watch |" "$skill" ||
    fail "sdlc-pr's 'If something goes wrong' has no row for the watch's message that the slice below cannot open its pull request"
  grep -qF -- 'When the message says instead that the slice below has failed or has no task on this machine, so that its pull request may never open, record it the same way, then ask me what to do, as that skill says.' "$REPO/prompts/task-build.md" ||
    fail "the task-build prompt's waiting bullet does not send the agent to ask the human when the slice below cannot open its pull request"
  grep -qF 'so its pull request may never open. Ask the human what to do instead, as sdlc-pr says.' "$REPO/cli/lib/handoff.sh" ||
    fail "task handoff's refusal of the wait does not say to ask the human as sdlc-pr says"
  grep -qF 'so its $FORGE_PULL may never open. Ask the human what to do, as sdlc-pr says."' "$REPO/cli/lib/stack.sh" ||
    fail "ocnus's watch does not send the message sdlc-pr takes up when the slice below cannot open its pull request"
}

# Where the repo lets GitHub stack pull requests, ocnus's watch puts a
# stacked slice's pull request in a stack on GitHub with the slice below's,
# and GitHub moves it into the default branch once that has merged. The
# bottom slice of a stack on GitHub is brought up to date with its default
# branch by a rebase, never a merge, by ocnus's watch, or else by `task
# restack`: sdlc-pr runs it before it pushes anything, as it does for a
# stacked slice, and when the watch wakes it for one it could not bring up
# to date, which it records first, as the answer. The message it takes up is
# the one stack.sh sends.
case_pr_brings_the_bottom_of_a_stack_on_github_up_to_date() {
  local skill=$REPO/skills/sdlc-pr/SKILL.md first section want
  first=$(awk '/^## / { if (on) exit; on = 1 } on' "$skill")
  case $first in
    *"When it says instead that the card's pull request is at the bottom of a stack on GitHub, run \`ocnus task restack <space> <card ID>\` now too"*) ;;
    *) fail "sdlc-pr does not run task restack for the bottom of a stack on GitHub before it pushes anything" ;;
  esac
  section=$(pr_section 9)
  for want in '- **A stack on GitHub.**' 'GitHub rebases this slice'"'"'s branch onto the default branch' \
      'Where GitHub would not stack it, the pull request stays into the slice below'"'"'s branch' \
      'ocnus'"'"'s watch records the merge of each card it brought in' '- **The bottom slice of a stack on GitHub.**' \
      'by a rebase, never a merge' 'each time the default branch moves ahead' 'pushes it with lease' \
      '`ocnus task restack <space> <card ID>` brings it up to date then'; do
    case $section in *"$want"*) ;; *) fail "sdlc-pr's section 9 does not say: $want" ;; esac
  done
  case $(pr_up_to_date_section) in
    *'and so is the bottom slice of a stack on GitHub'*'by `ocnus task restack`, and never by a merge'*) ;;
    *) fail "sdlc-pr's section 8 does not bring the bottom of a stack on GitHub up to date with task restack" ;;
  esac
  case $(pr_wait_section) in
    *"\`behind its default branch in a stack on GitHub, seen by ocnus's watch, <its link>\`"*'- **The bottom of a stack on GitHub that could not be brought up to date.** Bring it up to date with `ocnus task restack`'*) ;;
    *) fail "sdlc-pr's wait does not record and take up the bottom of a stack on GitHub that could not be brought up to date" ;;
  esac
  grep -qE '^\| A message from `ocnus-merges` says the bottom of a stack on GitHub could not be brought up to date' "$skill" ||
    fail "sdlc-pr's 'If something goes wrong' has no row for the bottom of a stack on GitHub"
  grep -qF 'msg="ocnus-merges: $url is at the bottom of a stack on $FORGE_NAME, which merges only once it is up to date with its default branch' "$REPO/cli/lib/stack.sh" ||
    fail "ocnus's watch does not send the message sdlc-pr takes up for the bottom of a stack on GitHub"
}

# --- a pull request below closed without merging ----------------------------

# What the task-build prompt says of a pull request below closed without
# merging: its paragraph, and the list of what to do for each answer.
closed_below_part() {
  awk '/^Do every step yourself/ { on = 0 }
    /the pull request of a slice below it was closed without merging/ { on = 1 } on' "$REPO/prompts/task-build.md"
}

# One item of that list, by the words in bold it starts with.
closed_below_item() { closed_below_part | grep -F -- "- **$1:**" || true; }

# ocnus's watch tells the agent of a stacked slice when the pull request of
# a slice below it was closed without merging, in whatever step the agent
# is. The task-build prompt says what that message is, that it is not the
# human's answer, and what to do then: record what the watch saw, stop, and
# ask the human whether to rebuild the slice or to cancel it. The message is
# the one the stack pass sends, for the slice right above the closed one and
# for one further up, and it points at the prompt.
case_build_prompt_asks_when_a_slice_below_was_closed() {
  local part want sent stack=$REPO/cli/lib/stack.sh
  part=$(closed_below_part)
  [ -n "$part" ] || { fail "the task-build prompt says nothing of a pull request below closed without merging"; return; }
  for want in 'When {card} is stacked on a slice below it' 'in whatever step you are' '`ocnus-merges:`' \
      'It is not my answer' 'as a hand-off of the step you are in' '`status: answered`' \
      "\`answer: closed below, seen by ocnus's watch, <its link>\`" 'Then stop where you are, changing nothing more' \
      'ask me, as `needs-human` in that step' "whether to rebuild {card} without the closed slice's work or to cancel it" \
      'When I answer, record my answer, then do as I said'; do
    case $part in *"$want"*) ;; *) fail "the task-build prompt does not say: $want" ;; esac
  done
  [ "$(printf '%s\n' "$part" | grep -c -- '^- \*\*')" = 3 ] ||
    fail "the task-build prompt does not say what to do for each of three answers: $(printf '%s\n' "$part" | grep -- '^- \*\*' | cut -c1-80)"
  sent=$(grep -F 'msg="ocnus-merges: $target, the $FORGE_PULL of $nearunder, ' "$stack") || sent=''
  [ "$(printf '%s\n' "$sent" | grep -c 'was closed without merging\. Stop where you are and ask the human whether to rebuild \$card')" = 3 ] ||
    fail "the stack pass does not send a stop-and-ask message for the slice right above, for one with a repo right above and for one further up: $sent"
  [ "$(printf '%s\n' "$sent" | grep -c "or to cancel it, as this session's first message says\\.\"\$")" = 3 ] ||
    fail "the stack pass's message does not point at the session's first message, the task-build prompt: $sent"
  grep -qF 'the slice below $card' <<<"$sent" || fail "no message is for the slice right above the closed one: $sent"
  grep -qF 'a slice further below $card' <<<"$sent" || fail "no message is for a slice further up: $sent"
  grep -qF 'the slice $card sits on in $nearrepo, further down than the slice below it' <<<"$sent" ||
    fail "no message is for a slice with a repo right above the closed one, further down than its slice below: $sent"
}

# When the human answers rebuild, the agent of the slice right above the
# closed one runs task restack --onto-default, and no rebase or push of its
# own. A rebase that conflicts is settled as sdlc-pr's section 9 says, then
# task restack takes it up. Then the agent goes back to the refresh step,
# since its Plan was written for work built on the closed slice's, and on
# through the build step and the review step to the pr step. The agent of a
# slice further up runs nothing: its slice stays on the slice below it.
case_build_prompt_rebuilds_then_goes_back_to_the_refresh_step() {
  local right further want
  right=$(closed_below_item 'Rebuild, when the closed slice is the one right below {card}')
  [ -n "$right" ] || { fail "the task-build prompt does not say how the slice right above a closed one is rebuilt"; return; }
  for want in 'run `ocnus task restack {space} {card} --onto-default`' "off its stack on GitHub" \
      "onto the default branch, without the closed slice's" 'with lease' 'moves its pull request into the default branch' \
      'stacked no more' 'Never rebase or push the branch yourself' 'section 9 of the sdlc-pr skill' \
      'then run `ocnus task restack {space} {card}`' 'hand off as `failed`' \
      'Then go back to the refresh step: start again with the sdlc-refresh skill' \
      'through the build step and the review step to the pr step' \
      'the closed slice is that too when a repo of {card} sits on it, though it is further down than the slice below' \
      'In each repo that sits on a slice whose pull request was closed without merging' \
      "A repo on a slice whose pull request is open stays there, with that slice's work." \
      'Once no repo is left on a slice, it drops its stack record'; do
    case $right in *"$want"*) ;; *) fail "the task-build prompt's rebuild does not say: $want" ;; esac
  done
  case $(pr_section 9) in
    *'GIT_EDITOR=true git rebase --continue'*) ;;
    *) fail "sdlc-pr's section 9 does not say how a rebase that conflicts is settled, as the task-build prompt has it" ;;
  esac
  grep -qF -- '--onto-default) mode=rebuild ;;' "$REPO/cli/lib/stack.sh" ||
    fail "task restack does not take --onto-default, which the task-build prompt runs"
  further=$(closed_below_item 'Rebuild, when the closed slice is further below')
  [ -n "$further" ] || { fail "the task-build prompt does not say what a slice further up does on rebuild"; return; }
  for want in 'run nothing' '{card} stays on the slice below it' 'once that slice is rebuilt' \
      "holds the closed slice's work no more" 'Go on where you were' 'ask the same question again'; do
    case $further in *"$want"*) ;; *) fail "the task-build prompt's rebuild of a slice further up does not say: $want" ;; esac
  done
  case $further in *'ocnus task restack'*) fail "the task-build prompt has a slice further up run task restack: $further" ;; esac
}

# When the human answers cancel, the agent closes each pull request the card
# has open with ocnus pr close, which never deletes its branch, so that it
# is kept, moves the card to Canceled with linear move, keeps the task, and
# ends the run as failed, with why. No other prompt and no skill has an agent
# close a pull request, and wherever --delete-branch is named, it is to say
# never.
case_build_prompt_cancels_keeping_the_branch() {
  local cancel want f line
  cancel=$(closed_below_item Cancel)
  [ -n "$cancel" ] || { fail "the task-build prompt does not say how a slice is cancelled"; return; }
  for want in 'close each pull request {card} has open with `ocnus pr close <its link>`' 'which never deletes its branch' \
      'so that its branch is kept' 'only because I said to cancel' 'run `ocnus linear move {card} canceled`' \
      'moves the card to Canceled in Linear' 'Keep the task as it is, and run no `ocnus task finish`' \
      'hand off as `failed`' 'reason: cancelled, as the human said'; do
    case $cancel in *"$want"*) ;; *) fail "the task-build prompt's cancel does not say: $want" ;; esac
  done
  for f in "$REPO"/skills/*/SKILL.md "$REPO"/prompts/*.md; do
    while IFS= read -r line; do
      case $line in *[Nn]ever*) ;; *) fail "${f#"$REPO"/} names --delete-branch without saying never: $line" ;; esac
    done < <(grep -F -- '--delete-branch' "$f")
    [ "$f" = "$REPO/prompts/task-build.md" ] || ! grep -qF 'ocnus pr close' "$f" ||
      fail "${f#"$REPO"/} has an agent close a pull request: $(grep -nF 'ocnus pr close' "$f")"
  done
  [ "$(grep -cF 'ocnus pr close' "$REPO/prompts/task-build.md")" = 1 ] ||
    fail "the task-build prompt closes a pull request in more places than its cancel"
  # linear move takes the word the prompt gives it.
  grep -qxF "MOVE_WORDS='approved started review done canceled'" "$REPO/cli/lib/linear-move.sh" ||
    fail "linear move does not take canceled, which the task-build prompt runs"
}
