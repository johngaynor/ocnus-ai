---
name: sdlc-review
description: Review a built Linear card in its task before anything is pushed, by running the tests, checking each Done when item against the Plan's tests, setting a high, normal or low risk tier from the files the diff touches and the repo's REVIEW.md, running a defect pass in which the ocnus-defects subagent reads the change with none of the build session's context and grades each defect it finds by the repo's REVIEW.md rules, with a second pass on the sensitive files of a high-tier change, flagging a finding that recurs from an earlier card with the REVIEW.md line, lint rule or test that would catch it, writing what was found on the card as its Review, and sending what is not met, and each Critical or Important finding, back to the build step. Use this once sdlc-build has handed off done, whenever asked to review, check or verify a built card in its task, even if the request only says "review ABC-123". It changes no code, pushes nothing and opens no pull request.
---

# Review a card

The review step comes after the build step. The build step made the change the Plan describes and committed it on the task's branch. The review step checks that work against the card's Done when before anyone else sees it, sets the change's risk tier from the files it touches, has a subagent look for defects the Done when list does not cover, by the repo's own rules, a second time on the sensitive files of a high-tier change, flags a finding of a kind an earlier card had too, and sends what falls short back to the build step. It also comes after the `sdlc-pr` skill when that step has changed the task's branch: after a merge with conflicts before the first push, after a fix to a test that failed in its run of the areas on a merge before the first push, or after a merge that brought a pull request in conflict up to date. Either way, the change is checked before it is pushed.

The human is not watching while it runs. They read the card's Review and the hand-off afterwards, so the Review has to say of each Done when item whether it is met and how that was shown, and list each defect found with its grade, and the hand-off has to say plainly how the review step ended.

The review step changes no code. Push nothing and open no pull request. What falls short goes back to the build step, and pushing and the pull request come after this step.

## Before you check anything

**First, check that this session can start `ocnus-defects`.** Every round's defect pass, in section 4, runs in the `ocnus-defects` subagent, which a session can start only when its tools give it that subagent. A session's tools are fixed when it starts, from its profile as it was then, while it reads this skill afresh each time, so a session that started before its profile, `ocnus-build`, gave it `Agent(ocnus-defects)` cannot start the subagent, though the machine has it. Check that before anything else in the round, once you have the card's ID, before item 1 reads the card: look at your own tools. When you have the Agent tool and it lists `ocnus-defects` among the agent types it can start, go on to item 1. When it does not, change nothing on the card, run neither the tests nor the Done when list, and hand off as `failed`, once two files in `${CLAUDE_CONFIG_DIR:-$HOME/.claude}/agents`, the folder ocnus links its agent profiles into, have told you why:

```sh
agents=${CLAUDE_CONFIG_DIR:-$HOME/.claude}/agents
ls -l "$agents/ocnus-defects.md" "$agents/ocnus-build.md"
grep '^tools:' "$agents/ocnus-build.md"
```

When both files are there and the `tools:` line of `ocnus-build.md` names `Agent(ocnus-defects)`, the machine has the subagent and the profile gives it, so it is this session that is out of date. A fresh session on the profile as it is now can start it, and `ocnus task restart` ends the card's session and starts one. It refuses to run in this session's own terminal, since it would wait for this turn to end, so the human runs it from another. Hand off with the card's own space and ID in the command, and the rest of the reason word for word, which the row for the Agent tool in If something goes wrong gives too:

```
ocnus task handoff <space> <card ID> <<'EOF'
step: review
status: failed
reason: This session is out of date: its tools were fixed when it started, before its profile, ocnus-build, gave it Agent(ocnus-defects), so it cannot start the ocnus-defects subagent that runs the defect pass. Run `ocnus task restart <space> <card ID>` from another terminal: it ends this session and starts a fresh one on the profile as it is now, which runs the review step again from its start.
EOF
```

When either file is missing, or the `tools:` line of `ocnus-build.md` does not name `Agent(ocnus-defects)`, this machine has not linked the subagent for the build phase, and a fresh session could not start it either. Hand off saying which:

```
ocnus task handoff <space> <card ID> <<'EOF'
step: review
status: failed
reason: This session cannot start the ocnus-defects subagent that runs the defect pass, and a fresh one could not either: <ocnus-defects.md is not in the agents folder, ocnus-build.md is not, or its tools: line does not give Agent(ocnus-defects)>. `ocnus status` shows whether `agents/ocnus-defects.md` is linked, and `ocnus update` links it.
EOF
```

1. Get the card. If you weren't given a card ID, ask for one.
2. Read the card with `ocnus linear read <card ID>`: the original description, the Specification, the Plan, the Breakdown, the Review if an earlier round wrote one, and the comments.
3. If the card has no Plan, it was not approved to build, so there is nothing to review. Change nothing, and hand off as `failed`, saying so.
4. If the Breakdown cut the card into several slices, each slice is a sub-issue with a Plan of its own, built on its own. Review the sub-issue, not this card. Change nothing, and hand off as `failed`, naming the sub-issue that comes first.
5. Check where you are. The work is in the task's worktrees, which `ocnus task start` made under the space's `tasks/` folder, one for each repo, all on the task's branch. Run `git branch --show-current` in each one. The branch has to name this card, as in `feat/abc-122-short-name`. If you are in a repo's own checkout, on its default branch, or on a branch for another card, change nothing and hand off as `failed`, saying where you are.
6. Run `git status` in each worktree. The build step leaves nothing uncommitted. If a worktree has changes, the build step did not finish: change nothing, and hand off as `failed`, naming the worktree and its changed files.
7. Find what was built. The task started from each repo's default branch, so the build step's commits are the ones the default branch doesn't have: `git log --oneline origin/main..HEAD`, with the repo's own default branch in place of `main`. If no worktree has a commit there, nothing was built. Hand off as `failed`, saying so.
8. Run `ocnus task stack <space> <card ID>`. When it says the card is stacked, its task's branch was cut from the slice below's branch, and a change pushed there since may not be in it yet: run `ocnus task restack <space> <card ID>`, so that you check the work on the newest commit of the slice below, unless GitHub has the task's branch already, as `git ls-remote --heads origin <the task's branch>` shows by printing a line. The pr step brings that one up to date and pushes it once you have passed the work, and this step pushes nothing. When `task restack` stops at a rebase that conflicts, naming the files, settle it as section 9 of the `sdlc-pr` skill says: resolve each file, keeping both what the card's work does and what the slice below has done since, `git add` it, and run `GIT_EDITOR=true git rebase --continue` until git says it is done. It is the one change the review step makes, and it brings in the slice below's work, not this card's: section 2 then runs the suite on it, since the tree is not the one the build step's run passed on. Ask the human, as `needs-human`, only when you cannot settle it: when a resolution would change what a Done when item says. Leave the rebase as it is until they answer. When `task restack` stops for anything else, it has changed nothing: go on with the branch as it is, and say what it said in `flags`.

ocnus's watch brings each change pushed to the slice below's branch into a stacked task's branch by itself, at its next pass, while you are not at work in the tab, and wakes you only for one that conflicts with the card's work, as while you wait for the human's answer. Its message comes in the tab, as if typed, and starts with `ocnus-merges:`. It is not the human's answer, but record what it saw first, as the answer, as the handoff block section says: `a change below conflicts, seen by ocnus's watch, <the slice below>`. Then run `ocnus task restack <space> <card ID>`, settle the conflict it stops at as item 8 says, and go on where you were: if you were waiting for the human's answer, ask the same question again, as `needs-human`.

## 1. Read how the repo works

Read the guidance in each worktree with commits: its `CLAUDE.md`, `AGENTS.md`, `README` and any `CONTRIBUTING` file. Look for three things:

- **How it is tested.** The command that runs the tests, and how to run only some of them.
- **How commits are written.** The form of a commit message, and anything a commit must never contain.
- **Rules for a change like this one.** A list that a new file must be added to, docs that change when the behaviour does, a version that only a release changes.

## 2. Run the tests

Run the tests each worktree with commits needs, unless a step has already seen them pass on exactly what that worktree holds now: the test areas the build step's section 3 picks, or the repo's whole test suite where it says to. Find out with `ocnus task log <space> <card ID>`: take the last `done` hand-off from the build step, or from the pr step after a merge or a rebase it sent here. Its `summary` names what ran and the tree it passed on, as in `The whole suite passed on tree 4b825dc.` or `The areas task-close and handoff passed on tree 4b825dc.` The run counts for this worktree only when all of these hold:

- That hand-off names a tree for this worktree, and `git rev-parse --short HEAD^{tree}` prints the same tree. The same tree is the same files, whichever session ran the tests, so a file changed after that run, by a fix or by a commit hook, gives another tree and means the run no longer counts.
- `git status` shows no changes.

Then don't run it again, and say so on the Review's round line, as in `The tests pass, in the build step's run on tree 4b825dc.` When no hand-off names a tree, when the trees differ, or when you can't tell, run it yourself: the review step is what shows it. A pr step's hand-off that says no tests ran, where the build step's rule picks the whole suite, names no run, so run them yourself.

When that hand-off names areas, its run was those areas, not the whole suite, and it counts in the same way, as does a run of the tests that read a change to docs alone. When you run the tests yourself, find what to run as the build step's section 3 says: list every file the task changed since the commit it started from, map each to its areas by the repo's docs, and run their union in one command, or the whole suite only where that section says to, as when the docs give no way or a file maps to no area that can be told. Where the repo's docs name a command that prints the areas the changes since a commit need, as ocnus's names `scripts/test-areas <commit>`, run it with the commit the task started from in place of listing and mapping the files, and run what it prints: its areas in one command, the whole suite where it prints `all`, and nothing where it prints nothing, which the round line says, as in `No tests ran on tree 4b825dc: scripts/test-areas found no area the change needs.` When every file the task's commits change is documentation and the repo's docs give no way to map files to areas, run only the tests that read them, as it says there. Say on the round line what ran, as in `The tests pass: the areas task-close and handoff, on tree 4b825dc.`

**A round after a send-back.** When that hand-off says its run was on top of the tests at a commit, as in `Round 2: the areas handoff and task-close passed on tree 4b825dc, on top of the tests at a1b2c3d.`, it ran only the areas its round's changes map to, as the build step's section 3 says, and it counts together with the run it builds on only when all of these hold too:

- The commit it names is the one the last Review's round line names for this worktree.
- The last Review's round line says the tests passed on that commit, but for the tests it found failing, and for any the human let stand.
- The build step's section 3 rule, applied to `git diff --name-only <that commit> HEAD` with the areas of each test the last Review found failing, gives no area the run left out, and no file that needs the whole suite or maps to no area that can be told, in a repo whose docs map a changed file to its areas and that can run less than the whole suite. Where the repo's docs name a command that prints the areas, that rule is the command run with that commit, as `scripts/test-areas <that commit>` in ocnus's repo: it prints no area the run left out, and not `all`.

Then don't run the tests again, and say so on the round line, as in `The tests pass, in the build step's run of the areas handoff and task-close on tree 4b825dc, on top of round 1's at a1b2c3d.` When any of them does not hold, run the tests yourself as on a first round, as the paragraph above says, so that the whole run does not move here: the pull request's checks run the whole suite on the card's final work, not a step.

When you run it, run it once, and keep what it prints, in a file if it is long, rather than running it again to read another part of it. Run it through `ocnus tests run`, as the build step does, as in `ocnus tests run npm test`, so that the test run is recorded as this card's.

If a test fails, note which one and what it said. Don't fix it, because the review step changes no code. A failing test is work that goes back to the build step, but for a test the human let stand. The build step's done hand-off names such a test in `flags`, and `ocnus task log <space> <card ID>` shows the human's answer. Name it on the round line as let stand: it sends nothing back.

If the tests can't run at all, because something they need is missing from the worktree, don't install anything. Ask the human, saying what is missing.

## 3. Check each Done when item

Work through the Done when items in order, one at a time. For each one:

1. Take its test from the Plan's Tests line for that item, and find it in the worktree. Read it, and check that it checks what the item says, not something nearby or something weaker. A test that only checks a page loads doesn't show that the page lists the right rows.
2. Run that test, on its own where the repo can run some tests alone, and see it pass.
3. Where the Plan shows a part of the item by a real run, such as a command used on a real card or a page opened in a browser, do it when it can be done from the worktree and the repo's guidance allows it. A run that reaches outside the task, such as one that pushes, deploys, sends a message or changes a real account, is for the human: say what to run and what they should see.

Each item is one of three:

- **Met.** Its test is there, checks what the item says, and passes, and any real run the Plan names for it was done and showed it.
- **Not met.** Its test is missing, checks less than the item says, or fails, or a real run showed the item isn't true. Say which, in words the build step can act on.
- **For the human.** Everything you could do shows it, but part of it can only be shown by a run you may not do. An item for the human doesn't send the work back.

On a round after the work was sent back to the build step, check only the items the last Review found not met, and keep the others as the last Review has them: the tests, in section 2, and the defect pass on what changed, in section 4, show whether the new commits broke one. On a round after the default branch was merged in, or the branch was rebased onto its base, check each item again, since what came in may have changed any of them.

## 4. Look for defects

**First, set the risk tier.** Each change gets the care its risk calls for, judged from the files its diff touches, never from the card or from what the build step says of it. Set it every round, from the whole change, not from this round's range below, which narrows on a later round and holds the default branch's work after a merge: in each worktree with commits, list the files with `git diff --name-only <start>...HEAD`, where `<start>` is where the first round's range below starts, `origin/<branch>` or, for a stacked slice, the commit `ocnus task stack <space> <card ID>` names for the worktree's base. The three dots leave out what the default branch did after the task started, which a merge of it brings in. The tier is one of three:

- **High** when a file matches a path the repo's `REVIEW.md` lists under its `## Sensitive paths` heading. Read the list from the default branch, with `git show origin/<branch>:REVIEW.md`, never from the worktree, so that a change cannot lower its own tier by changing the list. Each item is one path in a code span, from the repo's root, and matches as a prefix: `.github/` matches every file under that folder, and `cli/lib/guard.sh` that file. When the default branch has no `REVIEW.md`, or one with no such list, no file is sensitive.
- **Low** when every file is documentation, as the build step's section 3 says: a file nothing runs or loads, such as a README, a `docs/` page or a changelog. A skill, a prompt or a template is not documentation.
- **Normal** otherwise.

A card with several repos takes the highest tier of its repos. The tier and the paths that set it go on the Review's **Risk:** line, as section 6 says, and the tier on the done hand-off's `risk:` line, as section 7 says.

Every round runs a defect pass: a look for what the Done when list does not cover, such as a change that meets every item but breaks something in the code it touches or in the code that calls it. The `ocnus-defects` subagent runs it, and starts with none of the build session's context, so that it reads the change as someone who did not write it. ocnus links it on every machine, so it runs in any space, on the repos of whatever space the card is in. Start it with the Agent tool, with `subagent_type` `ocnus-defects`, once a round, for every worktree with commits, and wait for its report. Besides defects, the pass looks for a new test case that repeats another case, new or already there: one that takes the same path as another and differs only in an input, rather than being a row of one table-driven case, or one that checks only what another case already checks. It reports such a case as a finding that names the case it repeats, graded as its profile says: Minor, or at least Important where the repo's `REVIEW.md` lists it under `## Failures`.

Give it only these, and nothing of what the build step did or of what you found in sections 2 and 3: that is the context it starts without.

- **The worktrees.** The path of each worktree with commits, and its repo's name.
- **The range.** The commits it reads in each worktree:
  - On the first round, the build step's commits, `origin/<branch>..HEAD`, with the repo's own default branch, as item 7 of Before you check anything finds them. But for a stacked slice, start the range at the commit `ocnus task stack <space> <card ID>` names for the worktree's base, since the slice below had a defect pass of its own.
  - On a later round, only what changed since the last round: `<last round's commit>..HEAD`, with the commit each worktree was at, which you take from the last Review's round line. When the branch was rebased since, as `task restack` does, that commit is no longer on it, as `git merge-base --is-ancestor <that commit> HEAD` shows by failing: give the first round's range instead.
  - On a round after the default branch was merged in, the same range, and the merge commit, saying that it is one. The default branch's own work came in with it, which is not the card's: `git show --remerge-diff <the merge commit>` shows how the merge's resolution differs from what git merged by itself, so that the subagent checks how the card's change works with what came in.
- **The repo's rules.** The parts of each repo's `REVIEW.md` that say how to judge a finding, read from the default branch with `git show origin/<branch>:REVIEW.md`, never from the worktree, as the tier's list is, so that a change cannot loosen them: `## Failures`, what counts as a failure there, `## Ignore`, the paths to report nothing in, and `## Don't nitpick`, what to leave out. Give each part as it is written there, under its heading, with its repo's name, and say when a repo has none. They are the repo's, not the build step's, so they are no part of the context it starts without.
- **The earlier findings.** On a later round, each finding the last Review lists, as it is written there, those it sent back among them. Ask the subagent to say of each one sent back whether it is now fixed, at every place its class of bug occurs, not only the line named, and to report none of them again as a new finding.

Its report opens each finding with one line in this form, then says whether it was confirmed by a run or by reading:

```
- **<Grade>** `<path>:<line>` <class of bug>: <scenario>
```

The class of bug names the kind of mistake, such as an unquoted variable, so that the build step can fix every place it occurs. The scenario is concrete: the input or state, and the wrong output or crash it gives. The grade is one of three:

- **Critical**: it breaks a machine, loses data, leaks a secret, or fails the tests.
- **Important**: a real bug, or a broken rule from the repo's docs.
- **Minor**: worth fixing, but it harms nothing yet.

Write each finding in the Review as the report gives it, with its grade. This session ran the build step, and its view of the change is what the defect pass is kept from, so it drops no finding and changes no grade. A Critical or Important finding of this round, and one sent back that the report says is not fixed, go back to the build step, as section 7 says. A Minor finding is listed in the Review and sends nothing back.

**A second pass on a high-tier change.** When the tier is high, start `ocnus-defects` a second time, once the first pass has reported, to read the sensitive files closer than a pass over the whole change can. Give it the same worktrees, range and repo's rules as the first pass, and the files of that range that match a sensitive path, and ask it to read the change on the sensitive files alone, `git diff <range> -- <the sensitive files>`, in full, with the code that calls them. On a later round, give it the earlier findings the last Review lists under **Findings on sensitive files:**, as the first pass gets those under **Findings:**. A later round's range may touch no sensitive file, as when it fixed something else, and leave the second pass nothing to read: when it touches none, start no second pass this round, and say so under **Findings on sensitive files:**, keeping the findings of earlier rounds there as they were. Write its findings under **Findings on sensitive files:**, apart from the first pass's, in the same form, and grade and send them back the same way: a Critical or Important one goes back to the build step. A normal or low tier gets no second pass. A low-tier change still gets the usual defect pass, as every round does: the tier adds a pass on high, and takes none away.

**Findings seen before.** Once the passes have reported, look for a finding that recurs: a kind of defect that keeps coming back is better caught by a rule, a lint or a test than found again by hand. For each worktree with a finding of this round, from either pass, run `ocnus task findings <space> <repo>`, with the repo's name, which lists the findings the review step recorded on the space's cards in that repo, newest first, each with its card, the time of its round, its grade and its class of bug. Leave out this card's own lines. For each finding of this round, judge whether it is the same kind of mistake as one listed, by its class of bug and by what goes wrong, not by its wording alone. When it is, the Review gives it a line under **Seen before:**, as section 6 says, and the done hand-off's flags repeat it, as section 7 says: the finding, the earlier card that had one of its kind, and the one thing that would catch its kind from now on, whichever would catch it soonest, as a line for the repo's `REVIEW.md` under `## Failures`, a lint rule or a test. The review step suggests it and adds none of them itself, since it changes no code: the human adds it, on a card of its own. A finding carried over from an earlier round keeps its **Seen before:** line as it was, and is not looked up again.

## 5. Check the commits

Check each of the build step's commits against the repo's rules for commits: the form of its message, and anything a commit must never contain. Check the change against the repo's rules for a change like this one. A commit or a change that breaks one goes in the Review, and in `flags` when you hand off. It doesn't send the work back on its own: a rule that a Done when item needs, such as a new test that must be added to a list before it runs, is already an item not met.

## 6. Write the Review on the card

Write what you found on the card as a collapsed section after the Breakdown. Change nothing else on the card. If an earlier round wrote a Review, revise it in place, so the card has one Review, the latest.

Write it with this command, the section's body on stdin:

```
ocnus linear section <card ID> Review <<'EOF'
Round <n>, on <the commit each worktree was at>. The tests <pass, or which fail>.

**Risk:** <high, normal or low>, from <the paths that set it>

- **Met.** <Done when item, in a few words>: <how it was shown>
- **Not met.** <Done when item>: <what is missing or fails>
- **For the human.** <Done when item>: <what to run, and what they should see>

**Findings:**
- **<Grade>** `<path>:<line>` <class of bug>: <scenario> Confirmed by <a run, or reading>. Round <n>, sent back.
- **<Grade>** `<path>:<line>` <class of bug>: <scenario> Confirmed by <a run, or reading>. Round <n>.

**Findings on sensitive files:**
- **<Grade>** `<path>:<line>` <class of bug>: <scenario> Confirmed by <a run, or reading>. Round <n>.

**Seen before:**
- <the finding, in a few words>, as on <the earlier card>: <the `REVIEW.md` line, lint rule or test that would catch it>

**Commits:** <that they follow the repo's rules, or which rule a commit breaks>
EOF
```

The **Risk:** line gives the tier section 4 set and the paths that set it: on high, each file that matches a sensitive path; on low, the documentation files; on normal, the files that are not documentation, naming up to five and saying how many more. With several repos, put the repo's name before each path. When the default branch has no `REVIEW.md`, say so after the paths, as in `**Risk:** normal, from cli/lib/task.sh; main has no REVIEW.md`, so that the human can tell a normal tier from one no list could raise.

The **Findings on sensitive files:** list holds the second pass's findings, in the same form as **Findings:** and carried over the same way. It is on a high-tier change alone: write `**Findings on sensitive files:** none.` in its place when the second pass found nothing, and leave it out on normal and low.

The **Seen before:** list holds a line for each finding section 4 judged to be of the same kind as one on an earlier card, from either pass, with the repo's name before the finding when there are several repos. It names the earlier card and what would catch the finding's kind from now on, which the review step suggests and does not add. Carry its lines over on a later round, as the findings are, and leave the list out when no finding was seen before.

List the findings most severe first, each ending with the round that found it, and with `sent back` for a Critical or Important one. When no round has found any, write `**Findings:** none.` in the list's place. Carry the findings of earlier rounds over as they were, with their round, never as a new finding. Change only the end of one sent back: `Round <n>, sent back, fixed in round <n>.` once the defect pass says it is fixed, or `Round <n>, sent back, not fixed in round <n>.` while it is not, which sends it back again.

The command adds the heading and the folding, puts the Review after the Breakdown, and leaves everything above it as it is. On a later round the card has a Review already, and the command refuses a second one. Run it with `--replace` after the section name, which puts the new Review in the last one's place:

```
ocnus linear section <card ID> Review --replace <<'EOF'
<the Review, in the same form>
EOF
```

The round is 1 the first time, and one more each time the work has been sent back to the build step before. When `sdlc-pr` sent the work here after the default branch was merged in, with conflicts or with a fix its run of the areas needed, the round is one more than the last as well, and its round line says why: `Round <n>, on <the commit each worktree was at>, after the default branch was merged in.` Check each Done when item again with the merge commit and any fix, as section 3 says. The command reads the card back before it says it is done: when it says it added or wrote the Review, the write is checked, and you don't need to read the card again.

## 7. Hand off

When the Review is on the card and you have read it back, record the hand-off. The review step is not finished until it is recorded.

Every `done` hand-off of this step gives the tier section 4 set on its `risk:` line, `high`, `normal` or `low`, whatever comes next. `ocnus task handoff` takes the line only there, and `ocnus task report` gives each merged card's last one. The paths that set it are on the Review's **Risk:** line, not in the hand-off.

Every `done` hand-off of this step also gives each finding of this round, from either pass, on its `findings:` line, so that the review step of a later card can tell a finding of the same kind. Each is its grade, Critical, Important or Minor, its repo's name, a colon and its class of bug as the report names it, with no file or line, and the items are separated by ` | `, as in `findings: Important ocnus: unquoted variable | Minor ocnus: comment names the wrong file`. A finding carried over from an earlier round is not given again. Leave the line out when this round found nothing. `ocnus task handoff` takes the line only there, and `ocnus task findings` lists it for the cards after this one. Each finding seen before goes in the hand-off's flags too, as its **Seen before:** line says it.

When every Done when item is met or for the human, the tests pass, no finding of this round is Critical or Important, and no finding sent back is still not fixed, the work is ready for its pull request:

```
ocnus task handoff <space> <card ID> <<'EOF'
step: review
status: done
next: pr
summary: <how many Done when items are met and how each was shown, in which repos, that the tests pass, and how many findings the defect pass listed of each grade>
flags: <each item for the human, with how to check it; any commit that breaks the repo's rules; each finding seen before, as its Seen before line says>
risk: <high, normal or low: the tier section 4 set>
findings: <Grade> <repo>: <class of bug> | <Grade> <repo>: <class of bug>
EOF
```

The step that follows is the `sdlc-pr` skill, which pushes the reviewed commits and opens the pull request.

When the card's team has mapped the review step's move, reviewed, with `ocnus linear moves`, recording this hand-off moves the card in Linear to the status the map names, or leaves it where it is at `leave`, and says so after the block. ocnus does that itself, so there is nothing for you to do: don't move the card some other way. A card it could not move is added to the hand-off's flags, which `ocnus task log` shows.

When a Done when item is not met, the tests fail, a finding of this round is Critical or Important, or one an earlier round sent back is not fixed, the work goes back to the build step. A Minor finding is listed in the Review and sends nothing back. First run `ocnus task log <space> <card ID>`, and count the hand-offs it already shows from the review step with `next: build` for this card: each is a time the work was sent back to the build step before, whether the human or the setting approved it.

- **None.** Send the work back, without asking, with the block below.
- **One or two.** Read the rebuild approval, as **The rebuild approval** below says. It says whether the setting sends the work back, without asking, or you ask the human.
- **Three or more.** Ask the human, as below, whatever the rebuild approval says. The setting sends the work back only the second and the third time, so that a card whose work never comes right still stops.

```
ocnus task handoff <space> <card ID> <<'EOF'
step: review
status: done
next: build
summary: <each Done when item that is not met and why, each test that fails, and each finding sent back, with its grade, file and line, and class of bug>
flags: <each finding seen before, as its Seen before line says>
risk: <high, normal or low: the tier section 4 set>
findings: <Grade> <repo>: <class of bug> | <Grade> <repo>: <class of bug>
EOF
```

The step that follows is the `sdlc-build` skill, which reads the Review and builds only what it says is not met, and fixes each finding sent back at every place its class of bug occurs.

**The rebuild approval.** After one or two send-backs, read the rebuild approval, with `ocnus approval --json`. Read it when you get here, not before: the human may turn it on or off while the card is built, and the setting as it is now is the one that counts. It prints one line, such as `{"file":"…/settings.json","approval":{"breakdown":true,"rebuild":true}}`.

- **`"rebuild": true`**: ask the human, as below. With nothing set, no setting in the file or no file, it is `true`.
- **`"rebuild": false`**: don't ask. The setting sends the work back to the build step, as the human's `build again` would. Start the summary with `Sent back by the setting, with the rebuild approval off, the second time of 3.` after one send-back, or `the third time of 3.` after two, and end the block with the line `approved: setting`, so that `ocnus task log` shows that the setting sent the work back, not the human:

  ```
  ocnus task handoff <space> <card ID> <<'EOF'
  step: review
  status: done
  next: build
  summary: Sent back by the setting, with the rebuild approval off, the <second|third> time of 3. <each Done when item that is not met and why, each test that fails, and each finding sent back, with its grade, file and line, and class of bug>
  flags: <each finding seen before, as its Seen before line says>
  risk: <high, normal or low: the tier section 4 set>
  findings: <Grade> <repo>: <class of bug> | <Grade> <repo>: <class of bug>
  approved: setting
  EOF
  ```

  `ocnus task handoff` checks the line against the settings file and the log as they are when you record it. When it refuses the line, saying the human is asked then, ask the human, as below, with the line out.
- **The command fails, or prints anything else**, such as when the settings file is not valid settings: ask the human, as below, and say in the summary that the rebuild approval could not be read, and why.

When the work has been sent back to the build step before, and the setting does not send it back, ask the human whether it should go round again, so the build step and the review step don't go back and forth with no one watching:

```
ocnus task handoff <space> <card ID> <<'EOF'
step: review
status: needs-human
summary: <each Done when item that is still not met and why, each finding still sent back, and what the last round changed>
question: <the items and findings still open, in a few words>. Build again, or stop here?
options: build again | stop here
EOF
```

When they answer, record it, then hand off as `done` with `next: build` if they want it built again. If they want it stopped, hand off as `failed`, with the items and findings still open in `reason`.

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
| The Linear tools aren't available | Hand off as `failed`. Don't review from memory of the card or from its title |
| `ocnus linear` says no Linear key is saved, that Linear rejected the key or that Linear answered with an error, or the command isn't there | Read the card and write the Review with the Linear tools instead, in the same form, between `>>> ## Review` and a closing `>>>`, and on a later round revise the one there in place. A key with Read permission alone reads the card and gets the error only at the write: write just the Review with them then. Say so in `flags` when you hand off |
| A repo the Plan changes has no worktree in the task | Ask the human. The task may have been started with targets that left it out |
| The Plan's Tests line names a test that isn't there | The item is not met. Say which test is missing. Don't write it: that is the build step's work |
| A test fails only now and then | Run it again. If it fails again, the item is not met. If it passes, say in `flags` that it failed once |
| `ocnus linear` says it could not reach Linear | Run it once more. It checks the card before it writes, so it can't add the Review twice. If it then says the card already has a Review, the first try got through |
| `ocnus linear section` says the text above the section changed | Put it back from what you read at the start of this run, with the Linear tools, and tell the human |
| The collapsed section shows as plain `>>>` text | Leave the content as it is and tell the human. Don't keep reformatting it |
| The Agent tool cannot start `ocnus-defects` | Find out why from `ocnus-defects.md` and `ocnus-build.md`, as **First, check that this session can start `ocnus-defects`** at the top of Before you check anything says. When the session is out of date, hand off as `failed` with that check's reason, with the card's own space and ID: This session is out of date: its tools were fixed when it started, before its profile, ocnus-build, gave it Agent(ocnus-defects), so it cannot start the ocnus-defects subagent that runs the defect pass. Run `ocnus task restart <space> <card ID>` from another terminal: it ends this session and starts a fresh one on the profile as it is now, which runs the review step again from its start. Otherwise hand off as `failed`, with what the Agent tool said in `reason`: `ocnus status` shows whether `agents/ocnus-defects.md` is linked, and `ocnus update` links it. Don't run the defect pass yourself: this session ran the build step |
| `ocnus-defects` ends without a report | Hand off as `failed`, with what the Agent tool said in `reason`. Don't run the defect pass yourself: this session ran the build step |

If something fails that isn't on this list, stop and tell the human what happened. Don't work around it.

## Example

**From the card's Plan**

```
**Tests:**
1. Button shows for a manager: component test in `OrdersPage.test.tsx`
2. Columns, and one row per order: API test in `test_orders_export.py`
3. Same filters and range as on screen: API test with a filtered request, and a component test that the filters are passed
```

**The Review it writes**

```
ocnus linear section ABC-122 Review <<'EOF'
Round 1, on api 3f2a91c and web 8d04e17. The tests pass in both.

**Risk:** normal, from api/app/orders/export.py, api/app/orders/routes.py, api/tests/test_orders_export.py, web/src/orders/OrdersPage.tsx and web/src/orders/OrdersPage.test.tsx; neither main has a REVIEW.md

- **Met.** Button shows for a manager: `OrdersPage.test.tsx` renders the page as a manager and as a clerk, and finds the button only for the manager.
- **Not met.** Columns, and one row per order: `test_orders_export.py` checks the columns, but no test checks that there is one row per order.
- **Met.** Same filters and range as on screen: the API test sends a filtered request, and the component test checks the filters are passed.

**Findings:**
- **Important** `api/app/orders/export.py:31` unescaped CSV field: an order whose note is `Gift, wrapped` splits into two columns, so every column after it moves one to the right. Confirmed by a run. Round 1, sent back.
- **Minor** `web/src/orders/OrdersPage.tsx:88` button not disabled while busy: a second click during a long export starts a second download of the same file. Confirmed by reading. Round 1.

**Seen before:**
- api: unescaped CSV field, as on ABC-97: a test in `api/tests/` that exports a note holding a comma, a quote and a line break would catch it.

**Commits:** both follow the repo's rules.
EOF
```

**The hand-off at the end**

```
ocnus task handoff shop ABC-122 <<'EOF'
step: review
status: done
next: build
summary: Item 2 is not met: test_orders_export.py checks the CSV's columns but not that it has one row per order. The defect pass sent back one Important finding, an unescaped CSV field at api/app/orders/export.py:31. Items 1 and 3 are met, and the tests pass in api and web.
flags: Seen before: the unescaped CSV field in api, as on ABC-97. A test in api/tests/ that exports a note holding a comma, a quote and a line break would catch it.
risk: normal
findings: Important api: unescaped CSV field | Minor web: button not disabled while busy
EOF
```
