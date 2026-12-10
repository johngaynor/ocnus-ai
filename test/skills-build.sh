# Tests for what sdlc-build says: that it pushes nothing, installs what the
# tests need first, runs the test areas the repo's docs map its change to, or
# the whole suite, once its change is done, through ocnus tests run, names
# the areas and the tree they passed on, checks a test that fails on the
# default branch, and takes a later round from the review step.
# No agent runs here: these only read the text. Sourced by test/run.sh.

# What the skills areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/skills.sh"

# The build commits on the task's branch and stops there. Review, pushing and
# the pull request come after it, so the human sees the work before anyone
# else does.
case_build_pushes_nothing() {
  local skill=$REPO/skills/sdlc-build/SKILL.md
  grep -qF 'Push nothing and open no pull request' "$skill" ||
    fail "sdlc-build does not say to push nothing and open no pull request"
}

# The build step pushes nothing itself, but each hand-off it records has
# ocnus push the task's commits to the wip ref on origin, before the review
# step, and the skill says so beside the line that says to push nothing,
# with what it means: a commit the review step catches stays fetchable by
# its hash, by anyone in a public repo.
case_build_says_its_hand_offs_push_to_the_wip_ref() {
  local skill=$REPO/skills/sdlc-build/SKILL.md line='' want
  line=$(grep -F 'Push nothing and open no pull request. The review step' "$skill") ||
    { fail "sdlc-build has no paragraph that says to push nothing"; return; }
  for want in "each hand-off you record has ocnus push the task's commits to \`refs/ocnus/wip/<branch>\` on origin, before the review step" \
      'a commit the review step catches stays fetchable on origin by its hash, even after you amend it away' \
      'in a public repo anyone can fetch it'; do
    [[ $line == *"$want"* ]] || fail "sdlc-build does not say, beside the line that says to push nothing: $want"
  done
}

# A build is done only when the tests pass, and review comes after it.
case_build_is_done_only_when_the_tests_pass() {
  local skill=$REPO/skills/sdlc-build/SKILL.md
  grep -qx 'next: review' <<<"$(grep -A3 -F "ocnus task handoff <space> <card ID> <<'EOF'" "$skill")" ||
    fail "sdlc-build does not show its done hand-off with next: review"
  grep -qF 'only when the tests pass' "$skill" ||
    fail "sdlc-build does not say it is done only when the tests pass"
}

# A new task's worktree may have nothing installed, so the build installs what
# the tests need, the way the repo's own docs say, before it first runs them,
# which is in section 2, for the Plan's first test. It installs only, and
# starts nothing that would outlive the build.
case_build_installs_what_the_tests_need_first() {
  local skill=$REPO/skills/sdlc-build/SKILL.md install first_run
  install=$(grep -niF "install what the tests need the way the repo's docs say" "$skill" | head -n1 | cut -d: -f1)
  first_run=$(grep -n '^## 2\. ' "$skill" | head -n1 | cut -d: -f1)
  grep -qF 'Install only: start no app, dev server or database' "$skill" ||
    fail "sdlc-build does not say to install only, starting no app, dev server or database"
  if [ -z "$install" ]; then
    fail "sdlc-build does not say to install what the tests need the way the repo's docs say"
  elif [ -z "$first_run" ]; then
    fail "sdlc-build has no section 2, where it first runs a test"
  elif [ "$install" -ge "$first_run" ]; then
    fail "sdlc-build runs the tests before it installs what they need"
  fi
}

# The tests first run once the change is done, not before anything has
# changed: a run then shows nothing a run at the end does not. The build step
# runs them once and keeps what it prints, rather than running them again.
case_build_runs_the_whole_suite_once_its_change_is_done() {
  local skill=$REPO/skills/sdlc-build/SKILL.md first third before
  first=$(build_section 1)
  third=$(build_section 3)
  [ -n "$first" ] && [ -n "$third" ] || { fail "sdlc-build has no section 1 or no section 3"; return; }
  case $first in
    *"Don't run the whole test suite yet, nor the areas section 3 picks. Section 3 runs the tests once your change is done"*) ;;
    *) fail "sdlc-build's section 1 does not leave the whole suite to section 3" ;;
  esac
  # Nothing before section 3 says to run the suite, but the line that says not yet.
  before=$(awk '/^## 3\. / { exit } { print }' "$skill" | grep -iE "run (the )?(repo's )?(whole )?(test suite|tests)" |
    grep -vF "Don't run the whole test suite yet")
  [ -z "$before" ] || fail "sdlc-build says to run the tests before section 3: $before"
  case $third in
    *"When every Done when item has its change, run the tests the change needs, in every worktree you changed"*"It is the build step's first run of them."*) ;;
    *) fail "sdlc-build's section 3 does not run the tests the change needs as its first run of them" ;;
  esac
  case $third in
    *'Run it once, and keep what it prints'*) ;;
    *) fail "sdlc-build's section 3 does not say to run it once and keep what it prints" ;;
  esac
}

# Every test command the build phase runs, whole suite or part, goes through
# `ocnus tests run`, so that the host's history has each test run as
# the card's: the build step's runs as it builds, its whole run and the check
# on the default branch, the review step's run, and the pr step's runs of
# the areas on a merge, after a change asked for in the tab and after a
# conflict merge.
case_build_phase_runs_its_tests_through_ocnus() {
  local section want
  section=$(build_section 2)
  for want in 'Run every test command through `ocnus tests run`, whole suite or part, as in `ocnus tests run npm test -- orders`.' \
      'It runs the command as it is' 'not a line for a shell'; do
    case $section in *"$want"*) ;; *) fail "sdlc-build's section 2 does not say: $want" ;; esac
  done
  section=$(build_section 3)
  for want in 'Run it through `ocnus tests run`, as section 2 says, as in `ocnus tests run npm test`.' \
      'run only the part of the suite that holds the test, or the whole suite where the repo can'"'"'t run less, through `ocnus tests run` there too'; do
    case $section in *"$want"*) ;; *) fail "sdlc-build's section 3 does not say: $want" ;; esac
  done
  section=$(awk '/^## / { if (on) exit } /^## 2\. Run the tests/ { on = 1 } on' "$REPO/skills/sdlc-review/SKILL.md")
  want='Run it through `ocnus tests run`, as the build step does, as in `ocnus tests run npm test`'
  case $section in *"$want"*) ;; *) fail "sdlc-review's section 2 does not say: $want" ;; esac
  section=$(awk '/^## / { if (on) exit } /^## 4\. / { on = 1 } on' "$REPO/skills/sdlc-pr/SKILL.md")
  want='run their union in one command through `ocnus tests run`'
  case $section in *"$want"*) ;; *) fail "sdlc-pr's section 4 does not say: $want" ;; esac
  section=$(awk '/^## / { if (on) exit } /^## 6\. / { on = 1 } on' "$REPO/skills/sdlc-pr/SKILL.md")
  want='Run the test areas the files it changed map to, once, through `ocnus tests run` as the build step does'
  case $section in *"$want"*) ;; *) fail "sdlc-pr's section 6 does not say: $want" ;; esac
  section=$(awk '/^## / { if (on) exit } /^## 8\. / { on = 1 } on' "$REPO/skills/sdlc-pr/SKILL.md")
  want='Run the test areas the card'"'"'s files map to on the merge, through `ocnus tests run`, as section 4'"'"'s **Which areas to run** says'
  case $section in *"$want"*) ;; *) fail "sdlc-pr's section 8 does not say: $want" ;; esac
}

# A test that fails at the end, that the change does not explain, is run on
# the commit the task started from, in a worktree of its own, so the task's
# work is never put at risk. One that fails there too is not the card's to
# fix: the human says whether to build on top of it.
case_build_checks_a_failing_test_on_the_default_branch() {
  local skill=$REPO/skills/sdlc-build/SKILL.md third want
  third=$(build_section 3)
  for want in 'Make a folder for it with `mktemp -d`, and note the folder it prints.' \
      'git merge-base HEAD origin/<default branch>' 'git symbolic-ref --short refs/remotes/origin/HEAD' \
      'A repo with no `origin` uses its own default branch' 'git worktree add --detach <the folder> <that commit>' \
      'git submodule update --init' 'Copy into it any file the human put in the task' \
      'Remove it with `git worktree remove <the folder>`, naming the folder `mktemp -d` printed, never the task' \
      'If it fails there the same way, with the same error, it was broken before this card. Ask the human whether to build on top of it, in a handoff block with `status: needs-human`' \
      'If it passes there, your change broke it: fix it.' \
      'If it fails there for another reason' 'giving both errors'; do
    case $third in
      *"$want"*) ;;
      *) fail "sdlc-build's section 3 does not say: $want" ;;
    esac
  done
  case $third in *'git stash'*) fail "sdlc-build's section 3 stashes the task's work" ;; esac
  case $third in *'git worktree remove --force'* | *'remove -f '*) fail "sdlc-build's section 3 forces the removal" ;; esac
  # The folder is made, and printed, before the worktree goes in it.
  case $third in
    *'mktemp -d'*'git worktree add --detach'*'git worktree remove'*) ;;
    *) fail "sdlc-build's section 3 does not make the folder, then the worktree, then remove it, in that order" ;;
  esac
  grep -qF '| A test that fails at the end fails on the default branch too |' "$skill" ||
    fail "sdlc-build's table has no row for a test that fails on the default branch too"
  if grep -qF 'A test fails before you have changed anything' "$skill"; then
    fail "sdlc-build's table still has a row for a test that fails before anything changed"
  fi
}

# Once the human says to build on top of a test that was broken before the
# card, the steps after can still finish: it is a test the human let stand.
# The build step commits and hands off naming it, the review step sends
# nothing back for it, and the pr step opens the pull request with it in the
# description.
case_a_test_the_human_let_stand_does_not_stop_the_work() {
  local build review pr want
  build=$(build_section 3)
  review=$(awk '/^## / { if (on) exit } /^## 2\. Run the tests/ { on = 1 } on' "$REPO/skills/sdlc-review/SKILL.md")
  pr=$(cat "$REPO/skills/sdlc-pr/SKILL.md")
  for want in 'When the human says to build on top of it, it is a test the human let stand.' \
      'the tests pass when every other test passes, in this step and in the review step and the pr step after it' \
      'Name each test the human let stand in `flags` when you hand off.' \
      'When they say not to, hand off as `failed`' \
      'the tests the Review found failing are what you are here to fix, but for any the human let stand'; do
    case $build in *"$want"*) ;; *) fail "sdlc-build's section 3 does not say: $want" ;; esac
  done
  grep -qF '| Tests the human did not let stand still fail after you have tried what you can |' \
    "$REPO/skills/sdlc-build/SKILL.md" || fail "sdlc-build's table still fails the work for a test the human let stand"
  for want in 'A failing test is work that goes back to the build step, but for a test the human let stand.' \
      'ocnus task log <space> <card ID>' 'it sends nothing back'; do
    case $review in *"$want"*) ;; *) fail "sdlc-review's section 2 does not say: $want" ;; esac
  done
  for want in 'or it says a test fails that the human did not let stand, the work has not passed' \
      'nor does a test the human let stand. Each goes in the description'; do
    case $pr in *"$want"*) ;; *) fail "sdlc-pr does not say: $want" ;; esac
  done
}

# A card with no Plan is not built. The skill says so in its first section,
# before any step that changes a file.
case_build_stops_on_a_card_with_no_plan() {
  local first
  first=$(awk '/^## / { if (on) exit; on = 1 } on' "$REPO/skills/sdlc-build/SKILL.md")
  case $first in
    '## Before you change anything'*) ;;
    *) fail "sdlc-build's first section is not 'Before you change anything'" ;;
  esac
  case $first in
    *'no Plan'*'`failed`'*) ;;
    *) fail "sdlc-build's first section does not hand a card with no Plan off as failed" ;;
  esac
}

# When the review sends the work back, build takes it as a later round: only
# what the Review names, on top of the commits already there.
case_build_takes_a_later_round_from_the_review() {
  local skill=$REPO/skills/sdlc-build/SKILL.md
  grep -qF 'later round' "$skill" || fail "sdlc-build does not say how it takes a later round"
  grep -qF 'on top of the commits already there' "$skill" ||
    fail "sdlc-build does not build a later round on top of the commits already there"
  grep -qF 'is the work, not a reason to ask' "$skill" ||
    fail "sdlc-build would ask about a test the Review names as failing"
}

# The build step names what its last run ran, the areas or the whole suite,
# and the tree it passed on, so the review step can use that run, and a
# change to docs alone, in a repo whose docs map no file to its areas, runs
# only the tests that read the files it changes. A skill or a prompt is not
# docs.
case_build_names_the_tree_and_runs_less_for_docs_alone() {
  local third want
  third=$(build_section 3)
  for want in '`git add -A && git write-tree`' "say in the hand-off's \`summary\` what ran and which tree it passed on" \
      '`The whole suite passed on tree 4b825dc.`' '`The areas task-close and handoff passed on tree 4b825dc.`' \
      '`Docs alone: the install tests passed on tree 4b825dc.`' \
      'gives another tree, and the review step runs the tests again' \
      '**A change to docs alone.**' 'Documentation is a file nothing runs or loads' \
      'A Markdown file a program loads or an agent follows, such as a skill, a prompt or a template, is not documentation.' \
      'search the repo'"'"'s tests for its path and its name with `git grep -l`' \
      'or the whole suite when the repo can'"'"'t run less'; do
    case $third in
      *"$want"*) ;;
      *) fail "sdlc-build's section 3 does not say: $want" ;;
    esac
  done
  grep -qF 'which test areas ran, or the whole suite, and the tree the tests passed on' "$REPO/skills/sdlc-build/SKILL.md" ||
    fail "sdlc-build's done hand-off does not name the areas that ran and the tree the tests passed on"
  grep -qF 'the tree the tests passed on' "$REPO/skills/sdlc-pr/SKILL.md" ||
    fail "sdlc-pr's done hand-off for a merge does not name the tree the tests passed on"
}

# Once its change is done, the build step runs only the test areas the
# repo's docs map the task's files to: on the first round, every file changed
# since the commit the task started from, mapped as the docs say, and the
# union of their areas run in one command through ocnus tests run. It
# runs the whole suite instead when the docs give no way, when a file maps to
# no area that can be told, and when the docs say a file needs it, and a
# commit hook's fix runs those tests again. Only where the repo's docs name a
# command that prints the areas, as ocnus's names scripts/test-areas, it runs
# that command with the commit instead, and what it prints: the areas, the
# whole suite for all, and nothing for nothing.
case_build_runs_the_areas_the_repos_docs_map_to() {
  local third fourth want
  third=$(build_section 3)
  for want in '**Which areas to run.**' \
      "The pull request's checks run the whole suite, not the pr step, so the build step runs only the parts of it the change can affect." \
      'List every file the task has changed since the commit it started from' \
      '`git add -A && git diff --cached --name-only <that commit>`' \
      'That is every file the task has changed, on the first round: a round after a send-back builds on the run the review step checked, and lists only the files changed since, as **A round after a send-back.** below says.' \
      'find each file'"'"'s test areas as the repo'"'"'s docs say, in its `CLAUDE.md`, `AGENTS.md` or `README`' \
      'Run the union of those areas in one command.' \
      'Give it the areas after `--`, all in one command, as in `ocnus tests run npm test -- task-close handoff`.' \
      'Run the whole suite instead in any of these cases:' \
      '- The repo'"'"'s docs give no way to map a changed file to its areas, or the repo can'"'"'t run less than the whole suite.' \
      '- A file maps to no area that can be told' \
      '- The docs say a file needs the whole suite.' \
      'Where the repo'"'"'s docs name a command that prints the areas the changes since a commit need, as ocnus'"'"'s names `scripts/test-areas <commit>`, run it with that commit in place of listing and mapping the files' \
      'run the areas it prints, in one command, the whole suite where it prints `all`, and nothing where it prints nothing, which your hand-off says' \
      '- The command the docs name prints `all`.'; do
    case $third in *"$want"*) ;; *) fail "sdlc-build's section 3 does not say: $want" ;; esac
  done
  case $third in
    *'**Which areas to run.**'*'**A change to docs alone.**'*'Just before the run, note the tree'*) ;;
    *) fail "sdlc-build's section 3 does not pick the areas, then the docs-alone rule, then note the tree" ;;
  esac
  fourth=$(build_section 4)
  want='run the tests section 3 ran again, the same areas, with any a file the fix changed maps to, or the whole suite'
  case $fourth in *"$want"*) ;; *) fail "sdlc-build's section 4 does not say: $want" ;; esac
  case $fourth in *'run the whole suite again, since'*) fail "sdlc-build's section 4 still runs the whole suite after every hook fix" ;; esac
}

# A round after a send-back builds on the run the review step checked: it
# lists only the files changed since the commit the last Review's round line
# names, or runs the command the repo's docs name with it, adds the areas of each test the Review found failing, and runs their
# union through ocnus tests run. It runs what a first round runs when the
# repo's docs give no way to map files to areas or can't run less, when a file
# maps to no area that can be told or needs the whole suite, when the round
# line names no commit, and when that commit is off the branch. Its hand-off
# names the areas, the tree and the commit, and never says the whole suite
# passed, since it ran only those areas.
case_a_later_round_runs_only_the_areas_its_changes_touch() {
  local third part='' example='' fifth want
  third=$(build_section 3)
  part=$(awk '/^\*\*A round after a send-back\.\*\*/ { on = 1 } /^\*\*A change to docs alone\.\*\*/ { exit } on' <<<"$third")
  [ -n "$part" ] || { fail "sdlc-build's section 3 has no paragraph for a round after a send-back"; return; }
  for want in 'Take that commit, in each worktree, from the last Review'"'"'s round line' \
      'List only the files changed since it, with `git add -A && git diff --cached --name-only <that commit>`' \
      'Add the areas of each test the Review found failing, and run the union in one command through `ocnus tests run`' \
      'Run what a first round runs instead, every file since the commit the task started from, as above, in any of these cases:' \
      '- The repo'"'"'s docs give no way to map a changed file to its areas, or the repo can'"'"'t run less than the whole suite, which a first round'"'"'s list starts with: so in such a repo a change to docs alone is judged on every file since the commit the task started from, as **A change to docs alone.** below says.' \
      '- A file changed since that commit maps to no area that can be told, or the docs say it needs the whole suite.' \
      'or, where the repo'"'"'s docs name a command that prints the areas, run it with that commit in place of listing and mapping them' \
      '- The command the docs name prints `all` for the changes since that commit.' \
      '- The last Review'"'"'s round line names no commit for this worktree.' \
      '`git merge-base --is-ancestor <that commit> HEAD` fails' \
      'say in `summary` the round, the areas, the tree and the commit the run built on' \
      '`Round 2: the areas handoff and task-close passed on tree 4b825dc, on top of the tests at a1b2c3d.`' \
      'Never say `The whole suite passed on tree` for it: it ran only those areas'; do
    case $part in *"$want"*) ;; *) fail "sdlc-build's paragraph for a round after a send-back does not say: $want" ;; esac
  done
  example=${part#*\`Round 2: }
  example=${example%%\`*}
  case $example in
    *'The whole suite passed on tree'*) fail "a later round's summary says the whole suite passed, which the pr step would take for its whole run: $example" ;;
  esac
  case $third in
    *'**Which areas to run.**'*'**A round after a send-back.**'*'**A change to docs alone.**'*) ;;
    *) fail "sdlc-build's section 3 does not give a round after a send-back its paragraph after the area rule" ;;
  esac
  want='Run their areas with this round'"'"'s, as **A round after a send-back.** above says.'
  case $third in *"$want"*) ;; *) fail "sdlc-build's section 3 does not say: $want" ;; esac
  fifth=$(build_section 5)
  want='what ran: the areas, the tree they passed on and the commit the run built on, as **A round after a send-back.** in section 3 says'
  case $fifth in *"$want"*) ;; *) fail "sdlc-build's section 5 does not say: $want" ;; esac
}

# A finding the Review sent back names its class of bug, and the later round
# fixes every instance of that class, not only the line the finding names.
case_a_later_round_fixes_every_instance_of_a_findings_class() {
  local skill=$REPO/skills/sdlc-build/SKILL.md before second want
  before=$(awk '/^## / { if (on) exit } /^## Before you change anything$/ { on = 1 } on' "$skill")
  second=$(build_section 2)
  want='at every place its class of bug occurs, not only the line named'
  case $before in
    *'If the card has a Review with items not met, or with Critical or Important findings it sent back and has not marked fixed, this is a later round'*) ;;
    *) fail "sdlc-build does not take a later round for the findings the Review sent back" ;;
  esac
  case $before in *"$want"*) ;; *) fail "sdlc-build's item 7 does not say: $want" ;; esac
  case $second in
    *'and each finding it sent back'*"$want"*) ;;
    *) fail "sdlc-build's section 2 does not fix each finding sent back $want" ;;
  esac
  grep -qF 'say in `summary` what was done for each item the Review found not met and each finding it sent back' "$skill" ||
    fail "sdlc-build's later-round hand-off does not say what was done for each finding"
}
