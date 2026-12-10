---
name: sdlc-build
description: Build an approved Linear card in the task that `ocnus task start` made for it, by reading the card's Plan, making the change in the task's worktree, installing what its tests need and running them, and committing on the task's branch, then recording how the build step ended. Use this once a card is approved and its task started, after sdlc-refresh has checked its Plan against what has merged, whenever asked to build, implement or code a card in that task, even if the request only says "build ABC-123". It pushes nothing and opens no pull request.
---

# Build a card

The build step comes after the human has approved the card, and after the refresh step, the first step of the build phase. Define said what is wanted, plan said how it will be built, and breakdown cut it into pieces the human approved. The refresh step then checked the Plan against what has merged since it was written, and brought it up to date. The build step makes the change that the Plan describes, as it is on the card now, in the task's worktree, and shows that each Done when item is true.

The human is not watching while it runs. They read the commits and the hand-off afterwards, so the commits have to match the Plan, and the hand-off has to say plainly how the build step ended and what it could not show.

The build step ends with commits on the task's branch. Push nothing and open no pull request. The review step, pushing and the pull request come after this step. But each hand-off you record has ocnus push the task's commits to `refs/ocnus/wip/<branch>` on origin, before the review step, so that another machine can take the card up from them. So a commit the review step catches stays fetchable on origin by its hash, even after you amend it away, and in a public repo anyone can fetch it.

## Before you change anything

1. Get the card. If you weren't given a card ID, ask for one.
2. Read the card with `ocnus linear read <card ID>`: the original description, the Specification, the Plan, the Breakdown, the Review if there is one, and the comments.
3. If the card has no Plan, plan hasn't run, and the card was not approved to build. Change nothing, and hand off as `failed`, saying so.
4. If the Breakdown cut the card into several slices, each slice is a sub-issue with a Plan of its own. Build the sub-issue, not this card. Change nothing, and hand off as `failed`, naming the sub-issue that comes first.
5. Check where you are. The work goes in the task's worktrees, which `ocnus task start` made under the space's `tasks/` folder, one for each repo, all on the task's branch. Run `git branch --show-current` in each one. The branch has to name this card, as in `feat/abc-122-short-name`. If you are in a repo's own checkout, on its default branch, or on a branch for another card, change nothing and hand off as `failed`, saying where you are.
6. Run `git status` in each worktree. A new task's worktree has no changes. If one has changes that aren't yours, don't touch them: ask the human what to do with them.
7. If the card has a Review with items not met, or with Critical or Important findings it sent back and has not marked fixed, this is a later round: the `sdlc-review` skill checked an earlier round and sent it back. Build only what those items and findings need, on top of the commits already there, and leave the items it found met as they are. A finding sent back names its class of bug: fix it at every place its class of bug occurs, not only the line named, in the change and in the code it touches. A test that fails for one of those items is the work, not a reason to ask.
8. Run `ocnus task stack <space> <card ID>`. When it says the card is stacked, its task's branch was cut from the slice below's branch, and a change pushed there since may not be in it yet: run `ocnus task restack <space> <card ID>`, so that you build on the newest commit of the slice below, unless GitHub has the task's branch already, as `git ls-remote --heads origin <the task's branch>` shows by printing a line. The pr step brings that one up to date and pushes it once the review step has passed the work, and this step pushes nothing. When `task restack` stops at a rebase that conflicts, naming the files, settle it as section 9 of the `sdlc-pr` skill says: resolve each file, keeping both what the card's work does and what the slice below has done since, `git add` it, and run `GIT_EDITOR=true git rebase --continue` until git says it is done. Section 3's whole run of the suite then checks it with the rest of the work. Ask the human, as `needs-human`, only when you cannot settle it: when a resolution would change what a Done when item says. Leave the rebase as it is until they answer. When `task restack` stops for anything else, it has changed nothing: go on with the branch as it is, and say what it said in `flags`.

ocnus's watch brings each change pushed to the slice below's branch into a stacked task's branch by itself, at its next pass, while you are not at work in the tab, and wakes you only for one that conflicts with the card's work, as while you wait for the human's answer. Its message comes in the tab, as if typed, and starts with `ocnus-merges:`. It is not the human's answer, but record what it saw first, as the answer, as the handoff block section says: `a change below conflicts, seen by ocnus's watch, <the slice below>`. Then run `ocnus task restack <space> <card ID>`, settle the conflict it stops at as item 8 says, and go on where you were: if you were waiting for the human's answer, ask the same question again, as `needs-human`.

## 1. Read how the repo works

Read the guidance in each worktree you will change: its `CLAUDE.md`, `AGENTS.md`, `README` and any `CONTRIBUTING` file. Look for four things:

- **How a fresh checkout is made ready.** What a new clone has to install before its tests can run, such as its dependencies.
- **How it is tested.** The command that runs the tests, and how to run only some of them.
- **How commits are written.** The form of a commit message, and anything a commit must never contain.
- **Rules for a change like this one.** A file that must not be edited by hand, a list that a new file must be added to, a version that only a release changes.

`ocnus task start` installs nothing for now, so a new worktree may have none of what its tests need. If it lacks something, install what the tests need the way the repo's docs say. Install only: start no app, dev server or database. Install into the worktree, as its dependencies are: a tool installed on the machine itself, such as with `brew` or a global `npm install`, is for the human, so ask. Read a command before you run it: if the docs' way of making a checkout ready also starts something, run only the part that installs. If the docs don't say how to install what is missing, ask the human rather than guess. If the tests need something you may not start yourself, such as a database or Docker, ask the human, saying what.

Don't run the whole test suite yet, nor the areas section 3 picks. Section 3 runs the tests once your change is done, and a test that fails then is checked on the default branch there, which tells one you broke from one that was broken already.

## 2. Build what the Plan says

Work through the Done when items in order, one at a time. In a later round, work through only the items the Review found not met, and each finding it sent back and has not marked fixed, and start each from what the Review says is missing or fails. Fix a finding at every place its class of bug occurs, not only the line named: search the change and the code it touches for the same mistake. For each item:

1. Take its test from the Plan's Tests line for that item. Write the test first where the Plan names one, and run it to see it fail for the reason you expect.
2. Make the change the Plan's Changes list gives for it, in the files it names. Reuse the helpers it names.
3. Run the test again and see it pass.

**Before you add a test case, read the cases in its file.** When one takes the same path as the new case and differs only in an input, such as a step name, a command or a bad value, add the new input as a row of that case, making the case table-driven if it is not yet, rather than a case of its own. When one already checks all that the new case would, add no case. Where the Plan named a case of its own, say so in the summary when you hand off, as a detail where you followed the code rather than the Plan.

Run every test command through `ocnus tests run`, whole suite or part, as in `ocnus tests run npm test -- orders`. It runs the command as it is, with its output, its input and its exit code, and while the host is recorded it records the test run as this card's, so that `ocnus host report` can sum up each repo's test runs. Give it the command and its arguments, not a line for a shell: what saves or pipes the output goes after them, as in `ocnus tests run npm test > <file> 2>&1`, and a `cd` goes before it.

Each path in Changes starts with the repo's name, and that repo's worktree is the folder of the same name in the task. A task with one repo is its worktree.

Stay inside the Plan. The human approved this Plan, not a better one you could write now:

- **The code differs from the Plan in a detail** that changes nothing they approved, such as a helper with another name or a file that moved. Follow the code, and say so in the summary when you hand off.
- **The Plan can't be built as written.** Following it would change what they approved: a Done when item that can't be met, a different approach, a new dependency, or a repo the task has no worktree of. Ask the human before going any further, in a handoff block with `status: needs-human` and your recommendation first in `options`.
- **Something outside the Plan.** You may find a nearby bug, a missing test or a refactor that would help. Leave it alone and put it in `flags` when you hand off.
- **A quick card's change outgrows its Plan.** On a quick card, never grow the change on your own: stop and ask the human, as A quick card that outgrows its Plan says below.

The build step changes nothing on the card. The hand-off records how it ended.

### A quick card that outgrows its Plan

A quick card is one the human approved on the quick path, where the `sdlc-quick` skill wrote a short Specification and a short Plan in one step, in place of define, plan and breakdown. Tell one by its log: in `ocnus task log <space> <card ID>`, the card's latest row that is `done, then start` is the `quick` step's. A card whose latest such row is `breakdown`'s is not a quick card, and this part is not for it.

The human approved a change small enough for one Changes line and one Tests line. Once you are in the code, the change may turn out to need more than those lines say: a second file, a second test case, a change in another repo, or a new command, setting or schema. Never grow the change on your own. Stop as soon as you see it, before you make any change the Plan's lines don't cover, and ask the human:

```
ocnus task handoff <space> <card ID> <<'EOF'
step: build
status: needs-human
summary: <what the Plan's Changes and Tests lines cover, and what more the change needs>
question: <card ID> needs more than its quick Plan says: <what more, in a few words>. Carry on in this task, or write the card up fully?
options: carry on | write it up fully
EOF
```

Put the answer you recommend first in `options`: `carry on` when the change is still small and the Done when items stand as they are written, and `write it up fully` when it has grown into more than a quick card, such as a change that needs a Done when item of its own. Wait for their answer, and record it first, as the handoff block section says.

**They say to carry on.** Build the larger change in this task, as this section says, with what you asked about now part of what they approved. When you hand off, say in `summary` what the change grew by.

**They say to write it up fully.** The card gets the full write-up, in a new write-up tab, and this task is thrown away with everything in it. So commit nothing more and push nothing, and record the hand-off, with define next:

```
ocnus task handoff <space> <card ID> <<'EOF'
step: build
status: done
next: define
summary: <card ID> needs more than its quick Plan says: <what more>. The human chose the full write-up, so this task is thrown away with what was built in it.
EOF
```

The command records it only for a quick card. Then run `ocnus task new <space> <card ID>` yourself, once, with no `--quick`. It opens the card's write-up tab, where a new agent writes the card up in full, starting with the `sdlc-define` skill: the full Specification and Plan take the place of the short ones, and the approval at the end of that write-up starts a new task. It also starts what throws this task away: once this session's turn has ended, it ends this Claude session with `/exit`, removes the task's worktrees, its branch in each repo and its folder, and closes this tab. Its `task` line says so. Pass on what it printed, and tell the human that this task is thrown away once this turn ends. Say everything in this turn and ask nothing after it: once the turn ends, this session is gone. Run no other skill after this hand-off: the review step and the pr step do not follow it.

When `ocnus task new` stops instead, it has opened no tab, and this task stays as it is. It checks first that the task can be thrown away, and says why when it can't, such as a branch that was pushed. Tell the human what it said. The hand-off is recorded, so don't record it again: once what it named is settled, they run `ocnus task new <space> <card ID>` themselves.

## 3. Run the tests

When every Done when item has its change, run the tests the change needs, in every worktree you changed: the test areas its files map to, as **Which areas to run** below says, or the repo's whole test suite where that says to. It is the build step's first run of them. Run it through `ocnus tests run`, as section 2 says, as in `ocnus tests run npm test`. Give it the areas after `--`, all in one command, as in `ocnus tests run npm test -- task-close handoff`. The build step is done only when the tests pass, but for any test the human let stand, as below. Run it once, and keep what it prints, in a file if it is long, rather than running it again to read another part of it.

**Which areas to run.** The pull request's checks run the whole suite, not the pr step, so the build step runs only the parts of it the change can affect. List every file the task has changed since the commit it started from, which the check on the default branch below says how to find, with `git add -A && git diff --cached --name-only <that commit>`. That is every file the task has changed, on the first round: a round after a send-back builds on the run the review step checked, and lists only the files changed since, as **A round after a send-back.** below says. Then find each file's test areas as the repo's docs say, in its `CLAUDE.md`, `AGENTS.md` or `README`: the part that maps a changed file to the tests it needs, such as ocnus's Which test areas a change needs. Run the union of those areas in one command. Where the repo's docs name a command that prints the areas the changes since a commit need, as ocnus's names `scripts/test-areas <commit>`, run it with that commit in place of listing and mapping the files: run the areas it prints, in one command, the whole suite where it prints `all`, and nothing where it prints nothing, which your hand-off says, as in `No tests ran on tree 4b825dc: scripts/test-areas found no area the change needs.` Run the whole suite instead in any of these cases:

- The repo's docs give no way to map a changed file to its areas, or the repo can't run less than the whole suite.
- A file maps to no area that can be told: the docs' rules don't cover it, or leave it unclear.
- The docs say a file needs the whole suite.
- The command the docs name prints `all`.

**A round after a send-back.** In a later round, the review step has seen the tests pass on the commit it checked, but for the tests it found failing, so run only what this round's changes can affect, on top of that run. Take that commit, in each worktree, from the last Review's round line, `Round <n>, on <the commit each worktree was at>.` List only the files changed since it, with `git add -A && git diff --cached --name-only <that commit>`, and find each file's areas as above, or, where the repo's docs name a command that prints the areas, run it with that commit in place of listing and mapping them. Add the areas of each test the Review found failing, and run the union in one command through `ocnus tests run`, as in `ocnus tests run npm test -- handoff task-close`. Run what a first round runs instead, every file since the commit the task started from, as above, in any of these cases:

- The repo's docs give no way to map a changed file to its areas, or the repo can't run less than the whole suite, which a first round's list starts with: so in such a repo a change to docs alone is judged on every file since the commit the task started from, as **A change to docs alone.** below says.
- A file changed since that commit maps to no area that can be told, or the docs say it needs the whole suite.
- The command the docs name prints `all` for the changes since that commit.
- The last Review's round line names no commit for this worktree.
- That commit is no longer on the branch, as after a rebase: `git merge-base --is-ancestor <that commit> HEAD` fails.

When the run passes, say in `summary` the round, the areas, the tree and the commit the run built on, as in `Round 2: the areas handoff and task-close passed on tree 4b825dc, on top of the tests at a1b2c3d.` The review step counts it together with the run it checked, as its section 2 says. Never say `The whole suite passed on tree` for it: it ran only those areas, and counts only together with the run it builds on.

**A change to docs alone.** When every file the change touches is documentation and the repo's docs give no way to map files to areas, the whole suite shows nothing about it, so run only the tests that read those files. Documentation is a file nothing runs or loads, such as a README, a `docs/` page or a changelog. A Markdown file a program loads or an agent follows, such as a skill, a prompt or a template, is not documentation. To find the tests that read a file, search the repo's tests for its path and its name with `git grep -l`. Run the part of the suite that holds them through `ocnus tests run`, as in `ocnus tests run npm test -- install`, or the whole suite when the repo can't run less. When no test reads them, run nothing, and say so in `summary`.

Just before the run, note the tree it tests, in each worktree: `git add -A && git write-tree` prints it. When the run passes, say in the hand-off's `summary` what ran and which tree it passed on, with the repo's name before each when there are several: the whole suite, as in `The whole suite passed on tree 4b825dc.`, the areas, naming each, as in `The areas task-close and handoff passed on tree 4b825dc.`, or the tests that read a change to docs alone, as in `Docs alone: the install tests passed on tree 4b825dc.` The review step finds that tree in the hand-off, and when the commit it checks holds the same tree, it uses this run rather than running the tests again. Make every change before your last run: a file changed after it, even by a commit hook, gives another tree, and the review step runs the tests again.

If a test fails, find out why and fix it. Change a test only when the Plan changes what that test checks, or to add a row for a new input to a case, as section 2 says. A test made to pass by weakening it is a failure you have hidden from the human.

When a test fails that your change doesn't explain, find out whether it fails on the default branch too, without touching the task's worktree:

1. Make a folder for it with `mktemp -d`, and note the folder it prints.
2. Find the default branch's commit that the task's branch holds, with `git merge-base HEAD origin/<default branch>`. `git symbolic-ref --short refs/remotes/origin/HEAD` names the default branch, as `origin/<branch>`. A repo with no `origin` uses its own default branch, such as `main`. The commit is the one the task started from, or, after a conflict merge, the one the merge took in.
3. Make the throwaway worktree with `git worktree add --detach <the folder> <that commit>`. Where the repo has submodules, run `git submodule update --init` in it. Copy into it any file the human put in the task's worktree for the tests, such as an ignored `.env.test`.
4. Install there what the tests need, as section 1 says, and run only the part of the suite that holds the test, or the whole suite where the repo can't run less, through `ocnus tests run` there too.
5. Remove it with `git worktree remove <the folder>`, naming the folder `mktemp -d` printed, never the task's worktree. Don't add `--force`: if git refuses, leave the folder, and say so in `flags`.

If it fails there the same way, with the same error, it was broken before this card. Ask the human whether to build on top of it, in a handoff block with `status: needs-human`, and don't fix it as part of this card. If it passes there, your change broke it: fix it. If it fails there for another reason, such as a missing module or setting, the throwaway is not set up as the task's worktree is: set it up and run it again, and if you can't, ask the human, giving both errors.

When the human says to build on top of it, it is a test the human let stand. From then on, the tests pass when every other test passes, in this step and in the review step and the pr step after it. Name each test the human let stand in `flags` when you hand off. When they say not to, hand off as `failed`, with the test in `reason`.

In a later round, the tests the Review found failing are what you are here to fix, but for any the human let stand. Run their areas with this round's, as **A round after a send-back.** above says. Check on the default branch only a test that fails for some other reason.

If the tests can't run at all because something they need is missing, install it as section 1 says, then run them again. If it is something you may not start yourself, ask the human, saying what.

## 4. Commit

Commit on the task's branch, in each worktree you changed, by the repo's own rules for commits. Where the repo has none, write a Conventional Commits message whose type is the card's type, such as `feat: export orders as CSV`.

- Commit only when the tests pass.
- Leave nothing behind: `git status` shows no changes when you are done.
- Don't skip the repo's commit hooks. If a hook refuses the commit, fix what it names, run the tests section 3 ran again, the same areas, with any a file the fix changed maps to, or the whole suite where section 3 says to, since the fix changed what was tested, and commit again.
- Push nothing and open no pull request.

## 5. Hand off

When the commits are made and the tests pass, record the hand-off. The build step is not finished until it is recorded:

```
ocnus task handoff <space> <card ID> <<'EOF'
step: build
status: done
next: review
summary: <what was built, in which repos, how many commits, which test areas ran, or the whole suite, and the tree the tests passed on; any detail where you followed the code rather than the Plan>
flags: <any Done when item you could not show to be true, and why; anything you found outside the Plan>
EOF
```

Put your own words in place of each hint in angle brackets, and leave the `flags` line out when there is nothing to flag. Hand off as `done` only when the tests pass. When they can't be made to pass, or something is missing, hand off as `failed`, with what is wrong and what you tried in `reason`, and leave the work as it is for the human.

When the card's team has mapped the build step's move, built, with `ocnus linear moves`, recording the `done` hand-off moves the card in Linear to the status the map names, or leaves it where it is at `leave`, and says so after the block. ocnus does that itself, so there is nothing for you to do: don't move the card some other way. A card it could not move is added to the hand-off's flags, which `ocnus task log` shows.

In a later round, say in `summary` what was done for each item the Review found not met and each finding it sent back, with the places each finding's class of bug was fixed, and what ran: the areas, the tree they passed on and the commit the run built on, as **A round after a send-back.** in section 3 says, or a first round's run where it says to run that instead. The step that follows is the review step, which the `sdlc-review` skill runs: it checks the work against the card's Done when, and sends what is not met back here as a later round.

## The handoff block

Every step of the lifecycle ends the same way, so whoever is driving it, a person or a script, can tell how the step ended without reading the whole session.

Record a hand-off every time this step ends or pauses: when the step is finished, when you need an answer, and when something has gone wrong. Record it even when you go straight on to another step, because the record is what shows this one ended. Run `ocnus task handoff` with the block on stdin, one value per line:

```
ocnus task handoff <space> <card ID> <<'EOF'
step: <this step>
status: <done, needs-human or failed>
next: <the step that follows>
summary: <one to three sentences on what you did>
flags: <what the human should know but wasn't asked>
question: <one question>
options: <the answers you expect, your recommendation first, separated by " | ">
answer: <what the human said, in a few words>
reason: <what went wrong, and what you already tried>
EOF
```

`<space>` is the ocnus space this session is in. The `step:` line names this step. The words in angle brackets are hints: put your own in their place. The command checks the block, records it and prints it back. Which lines you write depends on the status:

| Status | Use it when | Lines |
|---|---|---|
| `done` | This step's work is on the card and you have read it back | `step`, `status`, `next`, `summary`, and `flags` if there are any |
| `needs-human` | You can't go on without an answer or an approval | `step`, `status`, `question`, `options`, and `summary` if it helps them answer |
| `answered` | The human has replied to a `needs-human` hand-off | `step`, `status`, `answer` |
| `failed` | Something is missing or went wrong, and this skill tells you to stop or doesn't cover it | `step`, `status`, `reason` |

- **If the command refuses the block, fix what it names and run it again.** If it can't record at all, because the command is missing, you are not in an ocnus space, or it says the hand-off was not recorded, write the block in your message instead and carry on. Don't make a space or install anything to get it to run.
- **When you stop for the human, end your message with the block the command printed.** At a `needs-human` stop, open your message with a brief: the one the `brief` skill gives, with the question as what is happening now. The brief goes above the block. Between them, or above the block at any other stop, goes only what the human needs and can't read on the card: a section you could not write there, or the summary they approve from.
- **Wherever this skill says to ask, tell or stop, use the block.** An ask is `needs-human`. Something to tell goes in `flags`. A stop because something is missing or went wrong is `failed`.
- **`needs-human` is a pause, not an ending.** Wait for the answer. When it comes, record it before anything else, as a hand-off with `status: answered` and what they said in a few words. That is how the time spent waiting on them is told from your own work. Then carry on with this step. The step is over only at `done` or `failed`.
- **Ask one question per block.** If you have two, ask first the one whose answer could change the other. The human can always answer in their own words, so `options` are suggestions.
- **After `done`, this step is over.** Record the hand-off before anything else. If another step sent you here to revise this section, go back to that step and ignore `next`. Otherwise go on to the step in `next` only if you were asked to run more than this one step, and if you weren't, stop there.
- **After `failed`, change nothing more.** Leave the card as it is for the human.

## If something goes wrong

| When this happens | Do this |
|---|---|
| The card ID doesn't resolve | Ask the human for the ID. Don't pick a card because its title looks similar |
| The Linear tools aren't available | Hand off as `failed`. Don't build from memory of the card or from its title |
| `ocnus linear read` says no Linear key is saved or that Linear rejected the key, or the command isn't there | Read the card with the Linear tools instead, and say so in `flags` when you hand off |
| A repo the Plan changes has no worktree in the task | Ask the human. The task may have been started with targets that left it out |
| A path in the Plan doesn't exist | Find the real one. If there isn't one, and the file isn't marked as new, ask the human |
| The worktree lacks what the tests need, and the repo's docs don't say how to install it | Ask the human what to install. Don't guess |
| An install fails | Ask the human, with the command and its error. Don't change the repo's files to make it install |
| The tests need an app, server, database or Docker running | Ask the human, saying what. Don't start it yourself |
| A test that fails at the end fails on the default branch too | Ask the human whether to build on top of it. Don't fix it as part of this card |
| A commit hook refuses the commit | Fix what it names and commit again. Never skip the hook |
| Tests the human did not let stand still fail after you have tried what you can | Hand off as `failed`, with the failing tests and what you tried. Leave the work uncommitted in the worktree |
| `ocnus task handoff` refuses the hand-off with `next: define`, saying build hands on to define only for a quick card | The card is not a quick card, so its task is not thrown away. Ask the human what to do, as The Plan can't be built as written says, and run no `ocnus task new` |
| `ocnus task new` stops after the hand-off with `next: define` | Tell the human what it said, and that they run `ocnus task new <space> <card ID>` themselves once it is settled. Don't record the hand-off again, and don't remove the task yourself |

If something fails that isn't on this list, stop and tell the human what happened. Don't work around it.

## Example

**From the card's Plan**

```
**Tests:**
1. Button shows for a manager: component test in `OrdersPage.test.tsx`
2. Columns, and one row per order: API test in `test_orders_export.py`
3. Same filters and range as on screen: API test with a filtered request, and a component test that the filters are passed
```

**The hand-off at the end**

```
ocnus task handoff shop ABC-122 <<'EOF'
step: build
status: done
next: review
summary: Installed each worktree's dependencies as its README says, then built the CSV export in api and the Download CSV button in web, in two commits. Both test suites pass: on tree 9c1e4a2 in api and 5f03b7d in web. The CSV helper is csv_rows in shop/api/app/common/export.py, not csv_stream as the Plan said.
flags: The orders page's tests can't set its filters yet, so item 3 is shown by the API test alone. The orders list also ignores the date range on page 2, which is outside this card.
EOF
```
