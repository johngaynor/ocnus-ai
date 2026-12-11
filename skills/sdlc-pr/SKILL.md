---
name: sdlc-pr
description: Put a reviewed Linear card up as pull requests, by merging the default branch into the task's branch before its first push and settling any conflict, so that each pull request opens clean, running only the test areas the card's files map to and never the whole suite, which the pull request's checks run, pushing the task's branch in each repo the work changed, opening a pull request into that repo's default branch, or a stacked slice's into the slice below's branch, that names the card, opens with a Try it walkthrough of the whole card, which says how to try it by hand and what to expect, and says how the review step showed each Done when item, moving the card to In Review once they are all open, waiting for the checks on them, after which ocnus's watch asks the human to merge them, or, where no check runs, saying so in each description and asking itself, waiting for the human to merge them, which ocnus's watch sees on GitHub and records before it finishes the task, making in the same pull requests any change they ask for in the tab, bringing one that comes to conflict with its default branch up to date when ocnus's watch wakes it, and, when ocnus's watch wakes it for a check that failed on one, reading the failed job, then fixing a failure the card's change caused in the same pull request, or telling the human about one it did not cause. Use this once sdlc-review has handed off done with pr next, whenever asked to push, open the pull request for, or put up a reviewed card in its task, even if the request only says "pr ABC-123". It never merges a pull request.
---

# Open the pull request

Pull request is the step after the review step. The build step made the change the Plan describes and committed it on the task's branch, and the review step checked that work against the card's Done when and wrote what it found on the card as its Review. Before it first pushes the branch, this step merges the default branch into it, so that each pull request opens with no conflict, runs on a merge only the test areas the card's files map to, never the whole suite, which the pull request's checks run on GitHub, and has the review step check a merge that had conflicts, or a fix its run needed. Then it pushes the branch, opens a pull request in each repo the work changed, moves the card to In Review once they are all open, waits for the checks on them, which ocnus's watch waits on too before it asks the human to merge them, waits while the human merges them, makes in the same pull requests any change they ask for in the tab while they wait, and brings a pull request up to date when it comes to conflict with its default branch. A slice stacked on the slice below's branch opens its pull requests into that branch instead, which ocnus's watch puts in a stack on GitHub with the slice below's where the repo lets it, and is brought up to date by a rebase, as section 9 says. It runs no watch of its own. ocnus's watch on the merges sees what happens to the pull requests on GitHub: it asks the human to merge them once every check on them has passed, wakes this session for a conflict, a pull request closed without merging, a check that failed or a pull request on which no check runs, and once they have all merged it records the merge, without the human having to say so, and finishes the task, which removes its worktrees and closes its tab.

The human reads the pull request, not this session. So each pull request has to name the card, open with a Try it walkthrough that says how to try the whole card by hand, end to end, and what to expect once it merges, and say, for each Done when item, how the review step showed that it is met and what is left to the human to check.

The human merges. Never merge a pull request yourself, by any command, and never turn on auto-merge, by any command or in the repo's settings on GitHub. Never run a failed check again to get past it, by any command, by an edit made for it, by an empty commit, or by closing and reopening its pull request: a failure the card's change caused is fixed in the pull request, and a flaky test is fixed on a card of its own, so tell the human which check failed and why. Push the task's branch and nothing else, and never forced. The one forced push is `ocnus task restack`'s, of a stacked slice's own branch once it is rebased, with lease, as section 9 says: never force a push yourself.

## Before you push anything

1. Get the card. If you weren't given a card ID, ask for one.
2. Read the card with `ocnus linear read <card ID>`: the original description, the Specification, the Plan, the Breakdown, the Review and the comments.
3. If the card has no Plan, it was not approved to build. Push nothing, and hand off as `failed`, saying so.
4. If the Breakdown cut the card into several slices, each slice is a sub-issue that is built, reviewed and put up as a pull request on its own. Push nothing, and hand off as `failed`, naming the sub-issue that comes first.
5. Open nothing unless the Review passed the work. The `sdlc-review` skill writes the Review on the card, as a collapsed section after the Breakdown, and marks each Done when item **Met.**, **Not met.** or **For the human.** If the card has no Review, an item in it is **Not met.**, or it says a test fails that the human did not let stand, the work has not passed: push nothing, and hand off as `failed`, saying which. An item **For the human.** does not hold the pull request back, and nor does a test the human let stand. Each goes in the description, as what is left to the human.
6. Check where you are, as the build step did. The work is in the task's worktrees, which `ocnus task start` made under the space's `tasks/` folder, one for each repo, all on the task's branch. Run `git branch --show-current` in each one. The branch has to name this card, as in `feat/abc-122-short-name`. If you are in a repo's own checkout, on its default branch, or on a branch for another card, push nothing and hand off as `failed`, saying where you are.
7. Run `git status` in each worktree. The review step leaves nothing uncommitted, and nothing uncommitted goes into a pull request. If a worktree has changes, push nothing, and hand off as `failed`, naming the worktree and its changed files.
8. Run `ocnus task stack <space> <card ID>`. When it says the card is stacked, its task's branch in each repo was cut from the branch of the nearest slice down that changed that repo, the slice below's or one further down's: run `ocnus task restack <space> <card ID>` now, and follow section 9 for each repo whose base it names is not the default branch. When it says instead that the card's pull request is at the bottom of a stack on GitHub, run `ocnus task restack <space> <card ID>` now too, as section 9 says for the bottom slice. If `task restack` stops, push nothing, and do as section 9 says. Then, still before section 1, check the pull request of the slice below, as section 9's **Wait for the pull request below** says: while one is not open, push nothing, in any repo, and record the wait it gives.

## 1. Find what the work changed

The task started from each repo's default branch, so the work is the commits that branch doesn't have. In each worktree, run `git fetch origin`, then `git log --oneline origin/main..HEAD`, with the repo's own default branch in place of `main`. `git symbolic-ref --short refs/remotes/origin/HEAD` names it, as `origin/<branch>`. In a stacked repo, the work is the commits its base lacks instead, as section 9 says.

The worktrees with commits ahead of the default branch are the repos the work changed. Each of them gets a pull request, and no other. A worktree with no `origin`, or one whose fetch fails, is held to its local default branch instead (`git log --oneline main..HEAD`): with no commits there it needs no pull request, and with commits the checks in section 2 stop the push.

If no worktree has commits ahead of its default branch, there is nothing to open. Hand off as `failed`, saying so.

## 2. Check that you can push

Check everything that could stop the push or the pull request before you push anything, so that nothing goes up by half. When a check fails, push nothing, not even in a worktree that passed it, and hand off as `failed`, with the reason and what the human can run to put it right.

1. Run `ocnus pr check <space> <card ID>`. It says whether the forge can be asked, with its command line tool signed in, then gives a line for each worktree of the task: its repo on the forge and its default branch there, and for a stacked repo the pull request of the slice below. The forge is where the repos are, GitHub or GitLab, and its first line names it, as `forge      GitHub, …`: that name is `<forge>` where this skill says what ocnus's watch saw. When it exits non-zero, the reason is what it said, and what to run is what it names, such as the command that signs the tool in, or how to give a worktree an `origin`.
2. In each worktree with commits, run `git remote get-url origin`. A repo with no `origin` can't be pushed: what to run is `git remote add origin <the repo's URL>`.
3. For each of those worktrees, the default branch `ocnus pr check` gave on its line is the one the pull request goes into, but for a stacked repo's, which goes into its base, as section 9 says. If it gives another branch than section 1 used, find the commits again against this one.

## 3. Read how the repo takes a pull request

Read the guidance in each worktree with commits: its `CLAUDE.md`, `AGENTS.md`, `README` and any `CONTRIBUTING` file, and its pull request template, `.github/pull_request_template.md`. GitHub also takes the template at the repo's root, in `docs/`, or as a file in `.github/PULL_REQUEST_TEMPLATE/`. Look for four things:

- **How a pull request is written.** The form of its title, the sections its description must have, and a line or a checklist it must hold.
- **How commits are written.** The review step checked the commits, and its Review says so in its **Commits:** line. If that line names a commit that breaks one of the repo's rules, push nothing and ask the human whether to open the pull request anyway, in a handoff block with `status: needs-human`. Rewriting commits is not for this step.
- **Rules for a change like this one.** A version that only a release changes, or a file that must not be in a commit. Check the commits against a rule the Review does not mention, and ask the human the same way if one breaks it.
- **How a person gets a merged change and runs it.** Such as pulling the default branch, an update command or a release, and how to run what the card changed, for the start state of the description's Try it, as section 4 says.

## 4. Push the branch and open the pull request

**Before the first push, bring the branch up to date.** The task's branch was cut from the default branch when the task started, and other cards may have merged into the default branch since. Take in what they changed before GitHub has the branch, so that each pull request opens with no conflict with its default branch. Do it in each worktree with commits whose branch GitHub does not have yet: `git ls-remote origin refs/heads/<branch>` prints nothing for it. That is every one of them before the first push, and each one still not pushed when this step runs again, until it is. A branch GitHub has already is left as it is here, even when its pull request is in conflict: ocnus's watch sees that, and section 8 brings it up to date. A stacked repo is left out too, from the merge: `ocnus task restack` has put it on its base already, and its branch, as that left it, is taken as a branch that shows nothing, as section 9 says.

Take the default branch by a merge, never a rebase, as section 8 does. In each of those worktrees, on the task's branch, run `git fetch origin`, then `git log --oneline HEAD..origin/<default branch>`, with the default branch section 2 found:

- **It shows nothing.** The task's branch holds everything on the default branch already. Make no merge commit, and run no tests: the review step's run on this tree stands, and the pull request's checks run the whole suite. Go on to the push.
- **It lists commits.** Merge them in with `git merge origin/<default branch>`, as section 8's items 1 to 4 say: they resolve each file in conflict, keeping both what the card's work does and what the default branch has done since, run the areas on the merge through `ocnus tests run`, as **Which areas to run** says below, noting the tree it tests, and commit the merge. Push nothing while a test fails, other than one the human let stand. A test that fails here may have been broken before this card, which is checked first, as **A test that fails that the card did not cause** says below. When the card's work or the merge explains it, find out why and fix it, as section 8's item 3 says, then note the tree again and run the areas again. Commit the fix on the task's branch with `git commit`, by the repo's rules for commits, without skipping its commit hooks. When the tests cannot be made to pass, commit and push nothing, in any repo, leave the merge in the worktree as it is, and ask the human, as below for a conflict you cannot settle; when they say to stop, hand off as `failed`, with the repo, the tests that fail and what you tried in `reason`. Note, for the hand-offs and the pull request, the merge commit, the files that conflicted and what the fix changed, any test that failed and the commit that fixed it, and what ran and the tree the tests passed on.

**Which areas to run.** The pr step never runs the whole suite itself: the pull request's checks run it on GitHub. Each run it makes, on a merge here, on a merge or a rebase that brings a pull request up to date in sections 8 and 9, and on a change asked for in the tab in section 6, runs only the test areas the build step's section 3 picks, by its **Which areas to run.** rule, for the files that run covers. On a merge or a rebase, those are the card's files: list them with `git add -A && git diff --cached --name-only <the base>`, where `<the base>` is `origin/<default branch>`, the commit the merge took in, or for a stacked repo the commit `ocnus task stack` names for its base, so that the list leaves out what the default branch did. Map each to its areas as the repo's docs say, and run their union in one command through `ocnus tests run`, as in `ocnus tests run npm test -- task-close handoff`, noting the tree it tests with `git add -A && git write-tree` just before. Where the repo's docs name a command that prints the areas the changes since a commit need, as ocnus's names `scripts/test-areas <commit>`, run it with the commit the list would be taken against in place of listing and mapping the files, `<the base>` on a merge or a rebase, and run the areas it prints the same way: where it prints `all`, that rule picks the whole suite, as below, and where it prints nothing, no area is needed, which the hand-off says, as in `No tests ran on tree <t>: scripts/test-areas found no area the change needs.` Where that rule would run the whole suite, as for a file the docs say needs it, a file that maps to no area that can be told, or a repo whose docs map no file to its areas, run nothing, in every repo, one with no checks on its pull requests too: the pull request's checks run the suite where the repo has them, and after a merge with conflicts, the review step that follows runs what its section 2 says. Say in each hand-off what ran and the tree, as `The areas <areas> passed on tree <t>.`, or `No tests ran on tree <t>: the build step's rule picks the whole suite, which the pull request's checks run.`

**A test that fails that the card did not cause.** In any run of the areas, a test that fails, other than one the human let stand, may be one that neither the card's work nor what the merge brought in explains, as a case that fails the same way on the default branch, in an area the card's files map to. Fix nothing for it until you have found out whether it fails on the default branch too, as the build step's section 3 says, in a throwaway worktree made with `git worktree add --detach`, never in the task's worktree. Make it of the default branch's commit the work sits on: after a merge, `origin/<default branch>`, the commit the merge took in; on a branch with no merge, the one `git merge-base HEAD origin/<default branch>` prints; and for a stacked repo, the commit `ocnus task stack` names for its base. When it fails there the same way, with the same error, it was broken before this card: fix nothing for it, commit and push nothing in any repo, leave a merge in the worktree as it is, and ask the human whether to let it stand:

```
ocnus task handoff <space> <card ID> <<'EOF'
step: pr
status: needs-human
summary: <the test, what it said, and the commit it fails on the same way>
question: <the test> fails in <the repo> on <the task's branch>, and the same way on <the default branch>, so it was broken before this card. Let it stand and go on, or stop here?
options: let it stand | stop here
EOF
```

When they answer, record the answer first, as the handoff block section says. When they let it stand, it is a test the human let stand from then on, in this step and in the review step after it: go on as the tests passed, and name it in each pull request's description as what is left to the human, as item 5 of Before you push anything says. When they say to stop, hand off as `failed`, with the repo and the test in `reason`, and leave the worktree as it is, for them. When the test passes on the default branch, the card's work or the merge broke it: fix it, as above.

Ask the human only when you cannot settle a conflict, for the reasons section 8 gives: when the tests cannot be made to pass, or when a resolution would change what a Done when item says. Then leave the merge in the worktree as it is, and hand off as `needs-human`, naming the repo, the task's branch and the files in conflict:

```
ocnus task handoff <space> <card ID> <<'EOF'
step: pr
status: needs-human
summary: <why it cannot be settled: the tests that fail and what you tried, or the Done when item a resolution would change, and how>
question: <the task's branch> in <the repo> is in conflict with <the default branch> in <the files in conflict>. <the resolution you recommend>?
options: <your recommendation> | <another resolution> | stop here
EOF
```

Until they answer, commit and push nothing, in any repo. When they answer, record the answer first, as the handoff block section says, then settle the conflict the way they say, from section 8's item 2, and go on with the merges as above. If they say to stop, hand off as `failed`, with the repo, the branch and the files in conflict in `reason`, and leave the merge in the worktree as it is, for them.

Once each of those worktrees is up to date:

- **No merge had conflicts, and no merge's run needed a fix.** Each merge was one git made itself, with no file in conflict, and its run of the areas passed as it was, or ran nothing where the build step's rule picks the whole suite, or no merge was needed. Go on to the list below without the review step: the review step does not run again.
- **A merge had conflicts.** Push nothing yet, in any repo: the review step checks the merge before anything is pushed, as it checks a merge section 8 makes.
- **A merge's run needed a fix.** Push nothing yet, in any repo, either: no step has checked the fix, so the review step checks it before anything is pushed.

For either, record the hand-off:

```
ocnus task handoff <space> <card ID> <<'EOF'
step: pr
status: done
next: review
summary: <each merge made before the first push: its repo, the merge commit, the files that conflicted and what the fix changed; each fix a merge's run needed: its repo, the test that failed, the commit that fixed it and what the fix changed; and in each repo what ran and the tree the tests passed on, as `The areas <areas> passed on tree <t>.`, or `No tests ran on tree <t>: the build step's rule picks the whole suite, which the pull request's checks run.`>
EOF
```

The step that follows is the `sdlc-review` skill. It checks each Done when item again, now with the merge commit or the fix, revises the card's Review, and hands back to this step with `pr` next. This step then runs again from the top, as **Back from the review step** says below.

**Back from the review step.** This step runs again once the review step has passed the work again after a change this step made: a merge with conflicts, or a fix a merge's run needed, before the first push, as above, a merge that brought a pull request up to date, as section 8 says, or a fix for a check that failed, as section 10 says. `ocnus task log <space> <card ID>` then shows the last `pr` hand-off as `done`, with `review` next. Take each worktree with commits by whether GitHub has its branch:

- **A branch GitHub does not have yet** has no pull request. The part above, **Before the first push**, has run for it again: it merged the default branch in once more if that moved on during the review step, and otherwise found that it shows nothing, and ran no tests, since the review step's run on that tree stands. Then the branch goes through the list below as on a first pass, and its pull request opens with a **Brought up to date:** line for each merge with conflicts, as item 3 says.
- **A branch GitHub has** is section 8's, and its pull request is open already. Push only a branch that moved. Run `git fetch origin`, then `git log --oneline origin/<branch>..HEAD`: when it shows nothing, GitHub has every commit already, so push nothing in that worktree and leave its pull request as it is, open or merged. A branch that moved goes through the list below, but its pull request keeps the title and the description it has, **Changes asked for:** lines and all. Read it with `ocnus pr view <url> --json`, whose `body` is the description and `title` the title, add a line at the description's end under **Brought up to date:**, putting that heading in the first time, and give it, with that title, to `ocnus pr open` in item 5. The line says what the hand-off of section 8 said in its summary: the merge commit, the files that conflicted and what the fix changed. For a fix for a check that failed, the line goes under **Fixed after a failed check:** instead, putting that heading in the first time, and says what the hand-off of section 10 said in its summary: the check, the case that failed, the commit that fixed it and what the fix changed. Then section 5 waits for the checks again, on the new commit, before the merge is asked for again.

**Try it, back from the review step.** Whatever the review step checked, a merge or a fix this step made, a rebase `task restack` settled, as section 9 says, or work built again, and whether or not any branch moved now, as after a rebase that `task restack` pushed already, look at what changed since the pull requests' descriptions were last written. When it alters what a step of Try it tells the human to do or see, rewrite that step in the Try it of every open pull request of the card, marked by item 3's rule below, so that every one keeps the same walkthrough and section 5's summary carries it as it is now. Make it one write for each pull request, so that no body read before the rewrite is written back over it: where this step writes a pull request's description anyway, as for a branch that moved, whose body **A branch GitHub has** reads for item 5, or for the **Brought up to date:** line of section 9's rebase that conflicts, put the rewritten step into that same body before it is given. Read each other open pull request with `ocnus pr view <url> --json`, rewrite the step in its `body`, and give it with `ocnus pr open` with the title and the base it read back.

For each worktree with commits, and no other:

1. Push the task's branch: `git push -u origin <branch>`. It is never forced: no `--force` and no `--force-with-lease`. If the push is refused, for example because the branch on GitHub has commits this one doesn't, don't force it, pull or rebase: run `ocnus task take <space> <card ID>` once, as ocnus's watch may have had GitHub bring the pull request up to date, and push again only when it took a commit. Otherwise hand off as `failed`, with what git said, and name any repo already pushed.
2. Write the title by the repo's rules. Where it has none, write it as the build step's commits are written, such as `feat: export orders as CSV`.
3. Write the description, by the repo's template where it has one. It links the card, with its ID and its Linear URL. Straight after the card link, and above the Done when items, it has a **Try it:** section, which walks the human through the whole card, end to end in one pass, so that they know what to expect once it merges and can try it by hand. Where the repo has a template, it goes inside the template's description, straight after the card link. Write it from the diff and the Review, and give every repo's pull request the same whole walkthrough, not only the part in its own repo. It opens with a start state, on a line that starts `Start:`: how to get onto the change after the merge, as section 3 found, such as pulling the default branch or running an update command, and on the task's branch before it, then anything to set up first. Then come numbered steps, each with the exact command or click and what the human should see after it. Each step starts with its mark: **Ran.** when this session, in its build step or its review step, ran that exact command or click on the card's work and saw that result, or the Review records that it was run and seen, and **From the code.** otherwise. A test that covers the step never makes it **Ran.**, and this step runs nothing new for the walkthrough, so a step no one ran never reads as checked. A change with nothing to see, such as a refactor or a chore, has one line in place of the start state and the steps, `**Try it:** nothing to see; <what should behave the same as before>.`, and no invented steps. It lists each Done when item, in the card's words, with how the review step showed it, taken from the Review. An item for the human says what is left to the human: what to run, and what they should see. Every description has two lines more, after the Done when items, so that the human sees how much care the change calls for and how to undo it. **Risk:** gives the tier and the paths that set it, from the Review's **Risk:** line. On a high-tier change, it names each sensitive file and asks the human to read their diff in full, not only the rest of the description. **How to revert:** gives the revert, reverting the pull request's merge, and anything a revert alone does not undo, worked out from the diff, such as a release published, a file written on machines, a column added to a store or a change made in Linear, and what undoes each; or that the revert undoes it all. When the card has pull requests in several repos, each one links the others. When the refresh step rewrote the Plan before the build step, the description says so, and what changed in it, so that the human does not review the code against a Plan they never saw: `ocnus task log <space> <card ID>` shows it as a `refresh` hand-off that is `done`, whose `flags` start with `Rewrote the Plan:`. Put what those flags say after that under **Plan refreshed:**, a line for each such hand-off. When this step merged the default branch into the branch with conflicts before the first push, the description ends with a line under **Brought up to date:** for each such merge in that repo. The line says what this step's `done` hand-off for the merge said in its summary, which `ocnus task log <space> <card ID>` shows: the merge commit, the files that conflicted and what the fix changed.
4. Write the description to a file, and give it with `--body-file`. On the command line, the shell would run what is between backticks in it.
5. Open the pull request into the default branch with `ocnus pr open <space> <card ID> <repo> --base <default branch> --title <title> --body-file <file>`, where `<repo>` is the worktree's folder in the task. It opens one from the worktree's branch, never as a draft, and prints its link. If the branch already has an open pull request, it updates that one's title, description and base instead of opening another. A stacked repo's goes into its base instead, never as a draft, as section 9 says. If it fails, hand off as `failed`, with what it said and which branches are already pushed.
6. With several repos, open them all first, then edit each description to link the others.
7. Read each pull request back with `ocnus pr view <url> --json`, and check from its `head` and `base` that it goes from the task's branch into the default branch, or into its base for a stacked repo, and from its `body` that its description says what you wrote.

Then, once every pull request is open and read back, move the card in Linear to its team's last started status, In Review, or where its team's map puts it:

```sh
ocnus linear move <card ID> review
```

Run it once, after the last pull request is read back, never in the list above: with pull requests in several repos, the card does not move before the last one is open. The status is picked by its kind and its place in the team's order, so in a team with only one started status the card stays in it. When the card's team has mapped this move, prs-open, with `ocnus linear moves`, the command follows the map instead: it moves the card to the status the map names, or leaves it where it is at `leave`, and says which. Either is the move, so don't move the card some other way. A card that is there already, further on, done or canceled stays where it is, and the command says so. Change nothing else on the card.

If the command exits non-zero, the card was not moved, and what it printed says why, such as Linear out of reach, a key without Write permission, or a status the team's map names that the team no longer has. Don't stop for it, don't run it again, and don't move the card some other way: go on to wait for the merge. Say in the summary of the hand-off that waits that the card was not moved, and why: `ocnus task log` shows it there, since the hand-off that ends the card is ocnus's watch's, not yours.

## 5. Wait for the merge

The human is asked to merge only once every check on each pull request has passed, so that they are never asked to merge work whose check may yet fail. With every pull request open, hand off as `checking`, with a summary alone, and ask nothing yourself:

```
ocnus task handoff <space> <card ID> <<'EOF'
step: pr
status: checking
summary: <the pull requests opened, one for each repo the work changed, each merge of the default branch made before the push and the areas and the tree its tests passed on, or that no tests ran on it, and in each repo with no merge that the review step's run on its tree stands, what is left to the human in them, and why the card was not moved to In Review, if it was not, then Try it in short form, as `Try it: <start state>. 1. <command or click>: <what you see> (ran). 2. <command or click>: <what you see> (from the code).`>
EOF
```

Only the pr step records `checking`, with a `summary` and no other line but its step and its status, each time it has pushed: here, after a change asked for in the tab, as section 6 says, after `ocnus task restack` has brought a stacked slice up to date with no conflict, as section 9 says, and when the human says to wait for a check that failed to pass, as section 10 says. Then end your turn, asking nothing. Your session is put away as a parked card's is, and the task stays as it is. Write the summary for the human: ocnus's watch puts it on the merge question.

Every `checking` summary, here and in sections 6, 9 and 10, ends with Try it in short form, on one line, as the description has it now: the start state, then each step's command or click, what the human should see, and `(ran)` or `(from the code)` for its mark, or `Try it: nothing to see; <what behaves the same>.` for a change with nothing to see. ocnus's watch puts the summary on the merge question, and keeps it when it withdraws the question and asks again, so the human sees the walkthrough where they approve the merge, and not only on GitHub. Each merge question you ask yourself, as below, has that summary too, Try it and all.

Once every check on each open pull request has passed, on its newest commit, ocnus's watch asks the human to merge them itself. It records the merge question, with your summary, while you are not at work in the tab:

```
step: pr
status: needs-human
summary: <the summary of your checking hand-off>
question: Merge <the link of each pull request>. ocnus's watch sees the merge on <forge> and records it; tell me here if you want a change instead.
options: merged | a change you want made | stop here
```

While a check still runs, nothing is asked. A check that failed wakes you, as below. The human's answer to the question resumes this session, as any answer does, and from then on the question is yours, as if you had asked it: when this skill says to hand off as `needs-human` again, with the same question, write that block, with its links.

**A pull request on which no check runs.** In a repo whose pull requests run no checks, no check ever passes, so the whole suite never runs on the work: this step runs only the areas the card's files map to. When no check has run on the newest commit of a pull request for 3 minutes, and every check on the others has passed, ocnus's watch wakes this session, as below, with a message that names it. Record what it saw first, as the answer, `no check ran on <forge>, seen by ocnus's watch, <its link>`. Then, for each pull request it names, read it with `ocnus pr view <url> --json`, add a line at the end of its `body` under **No whole run:**, putting that heading in the first time, saying that no check ran on its pull request, so the whole suite was not run on its work, and naming the test areas that did run and the tree they passed on, or that none ran, and give it with `ocnus pr open <space> <card ID> <repo> --base <its base> --title <its title> --body-file <file>`, with the `base` and the `title` it read back, so that only the description changes. Then ask the human to merge them yourself, with the question the watch would have asked:

```
ocnus task handoff <space> <card ID> <<'EOF'
step: pr
status: needs-human
summary: <that no check ran on <the pull requests it named>, so each description says that the whole suite was not run on its work, then the summary of your checking hand-off, ending with Try it in short form>
question: Merge <the link of each pull request>. ocnus's watch sees the merge on <forge> and records it; tell me here if you want a change instead.
options: merged | a change you want made | stop here
EOF
```

Then wait, and run nothing in the background: no watch of your own, and nothing else that asks GitHub. ocnus has one watch on the pull requests of every card that waits on its merge, `ocnus task merges`, in a herdr-core terminal of its own, and recording this hand-off wakes it. It asks GitHub about them every minute, however long they have been open, and whatever this session is doing. Once every pull request for the card has merged, it records the merge and finishes the task, as section 7 says. When one comes into conflict with its default branch, is closed without merging, has a check that failed, or shows no check for 3 minutes, it wakes you, as below. When one is only behind its default branch, which the repo blocks until it is up to date, as GitHub's Update branch button would bring it, the watch has GitHub merge the default branch into it, and takes that merge into the task's worktree, while you are not at work in the tab and the worktree has no changes, and wakes nobody: there is nothing for you to do for it. GitHub runs the checks again on its merge, so when it was waiting on the merge question and each pull request had a check, the watch withdraws the question, recording `checking` in its place with the question's summary, and asks it again once every check has passed, which needs nothing from you either. Never merge the default branch in for it yourself, nor push for it, and a later push of yours, as for a change asked for in the tab, goes through without a force. For a stacked slice, it also puts each pull request in a stack on GitHub with the one below it, where the repo lets it, as section 9 says. Once the slice below has merged, GitHub moves a pull request in a stack on GitHub into the default branch itself, and the watch takes its branch as GitHub rebased it; any other it moves there, and wakes you when it cannot. Until then, it brings each change pushed to the slice below's branch into the task's branch, and wakes you only for one that conflicts with the card's work. For the bottom slice of a stack on GitHub, it brings the branch up to date with the default branch by a rebase each time that moves ahead, and wakes you when it cannot. When it cannot ask GitHub, as with GitHub's command line tool signed out, `ocnus status` and `ocnus task log` say so to the human, and it asks again each minute: that needs nothing from you.

When the human answers in the tab, record the answer first, as the handoff block section says. Then:

- **They say it has merged.** Hand off as `needs-human` again, with the same question, saying in the summary that ocnus's watch records the merge within a minute, and ending it with Try it in short form, as before. Then do nothing more: check nothing on GitHub, record no merge and run no `task finish`. The hand-off keeps the card waiting on its merge, and wakes ocnus's watch if it is not running. A pull request that has not merged yet is still waited on.
- **They ask for a change.** Make it as section 6 says, then wait for the checks on it again.
- **They say to stop.** Hand off as `failed`, with the pull requests that are still open in `reason`. Leave them open, as they are.

Whatever happens, the human merges. Never merge a pull request yourself, by any command, never turn on auto-merge, and never close a pull request. Never run a failed check again to get past it, by any command, by an edit made for it, by an empty commit, or by closing and reopening its pull request: a failure the card's change caused is fixed in the pull request, and a flaky test is fixed on a card of its own, so tell the human which check failed and why.

ocnus's watch wakes you when a pull request for the card comes into conflict with its default branch, is closed without merging, has a check that failed on its newest commit, or has shown no check on it for 3 minutes, and, for a stacked slice, when it could not move one into the default branch once the slice below merged, or when a change pushed to the slice below's branch conflicts with the card's work, and, for the bottom slice of a stack on GitHub, when it could not bring the branch up to date with its default branch. Its message comes in the tab, as if typed, and starts with `ocnus-merges:`, naming the pull request and what was seen. When this session had exited, ocnus starts it again with that message, by running `ocnus task build <space> <card ID> --continue` in the tab. When this session was parked, waiting on the human with its tab closed or with only its shell left in it, ocnus resumes it with that message instead, as `ocnus task resume` does: it opens the tab again, or runs `ocnus task resume <space> <card ID> --in-tab -- '<message>'` in it, and this session goes on where it stopped. The message is not the human's answer, but record what it saw first, as the answer:

```
ocnus task handoff <space> <card ID> <<'EOF'
step: pr
status: answered
answer: in conflict on <forge>, seen by ocnus's watch, <its link>
EOF
```

For one that was closed, the answer is `closed on <forge>, seen by ocnus's watch, <its link>`, for a check that failed, `check failed on <forge>, seen by ocnus's watch, <its link> at <its commit>`, for one on which no check has run, `no check ran on <forge>, seen by ocnus's watch, <its link>`, for one that could not be moved, `could not be moved into its default branch, seen by ocnus's watch, <its link>`, for a change below that conflicts, `a change below conflicts, seen by ocnus's watch, <the slice below>`, and for the bottom of a stack on GitHub that could not be brought up to date, `behind its default branch in a stack on GitHub, seen by ocnus's watch, <its link>`. Then take it up, starting no watch:

- **A pull request in conflict.** Bring it up to date as section 8, "Bring a pull request up to date", says, without asking the human first.
- **A stacked pull request that could not be moved into its default branch.** Bring it up to date with `ocnus task restack`, as section 9 says, without asking the human first.
- **A change below that conflicts.** Bring it up to date with `ocnus task restack`, as section 9 says for a rebase that conflicts, without asking the human first. Ask the human only when section 8 would: when the tests cannot be made to pass, or when a resolution would change what a Done when item says.
- **The bottom of a stack on GitHub that could not be brought up to date.** Bring it up to date with `ocnus task restack`, as section 9 says for the bottom slice, without asking the human first. Ask the human only when section 8 would.
- **A check that failed.** Read the failed job, then fix it or tell the human, as section 10, "A check that failed", says.
- **A pull request on which no check runs.** Say in its description that the whole suite was not run on its work, then ask the human to merge, as **A pull request on which no check runs.** above says.
- **A pull request closed without merging.** Ask the human whether to stop here, as `needs-human`, naming it. If they want it stopped, hand off as `failed`, with the pull request that was closed in `reason`. Run no `task finish`, whatever they answer. A card whose pull request was closed never reaches section 7, so its task stays as it is, with its work. If they reopen it, hand off as `needs-human` again, with the links, and wait as above.

ocnus wakes you once for each conflict or closed pull request, not again while it stays so, and never for one you recorded and are asking the human about. A pull request that leaves conflict and comes back to it wakes you again. A check that failed wakes you once for each commit it failed on, and only once none of the pull request's checks still runs. A pull request on which no check runs wakes you once for each commit it shows none on. A change below that conflicts wakes you once too, and a later one wakes you again once you have settled it.

## 6. Make a change asked for in the tab

Before you change anything, run `ocnus task take <space> <card ID>`. ocnus's watch may have had GitHub bring a pull request up to date just before you were woken, by a merge GitHub makes on the branch, and the task's worktree may not hold that merge yet: `task take` takes it, waiting for one GitHub has not made yet, so that your push goes through without a force. It says when there is nothing to take. When it stops, as for a worktree with changes not committed, or with commits of yours that conflict with GitHub's merge, settle what it says and run it again, before you change anything.

The human reads the pull requests, and may want something changed before they merge. They say so in the tab, as their answer to the wait. The change goes into the same pull requests: on the task's branch, in the worktree of the repo it belongs in. Only what the human says in the tab is a change to make here. Comments from a GitHub review are not read in this step, and neither are CI results, but for a check ocnus's watch wakes you for, as section 10 says.

Ask first, as `needs-human`, before you make a change that would alter what the human approved on the card: one that adds, drops or changes a Done when item, takes another approach than the Plan's, or brings in a new dependency. Ask first too when the change belongs in a repo that has no open pull request for the card, because the pull request there has merged or there never was one; the `state` that `ocnus pr view <url> --json` gives says which. Say what the change would alter, and make it only once they say yes. A repo that has no open pull request gets one once the change is pushed, opened as section 4 says.

Then, for each change asked for:

1. Make it in the worktree, on the task's branch, as the build step does: by the repo's rules for a change like this one, which section 3 found, and with a test where it changes what the code does, written first and seen to fail.
2. Run the test areas the files it changed map to, once, through `ocnus tests run` as the build step does, keeping what it prints, in a file if it is long: list them with `git add -A && git diff --cached --name-only HEAD`, and map them as section 4's **Which areas to run** says, which runs nothing where the build step's rule picks the whole suite, since the pull request's checks run it once the change is pushed. If a test fails, other than one the human let stand, find out why and fix it. Change a test only when the change asked for changes what that test checks. A test that fails that neither the change asked for nor the card's work explains, as one that a rebase ocnus's watch made below brought in, since that rebase runs no tests, is checked on the default branch first, or on a stacked repo's base, and the human asked whether to let it stand, as section 4's **A test that fails that the card did not cause** says. If the tests can't be made to pass, commit and push nothing, leave the change in the worktree as it is, and hand off as `failed`, with the failing tests and what you tried in `reason`. The pull requests stay open as they are.
3. Commit on the task's branch with `git commit`, by the repo's rules for commits. Don't skip its commit hooks. `git status` shows no changes after.
4. Push it with `git push`, never forced. If the push is refused, don't force it, pull or rebase: run `ocnus task take <space> <card ID>` once, and push again only when it took a commit. Otherwise hand off as `failed`, with what git said.
5. Add what changed to the pull request's description, so whoever reads it sees what was asked for and which commit made it. When the change alters what a step of Try it tells the human to do or see, rewrite that step in the description's Try it too, add a step the change needs and drop one it makes wrong, each marked by the same rule as section 4's item 3, so that Try it walks through the work as it is after the change, and rewrite it the same way in every other open pull request of the card, though its branch has no new commit, reading each with `ocnus pr view <url> --json` and giving it with `ocnus pr open` as this item says, so that every one keeps the same walkthrough. Read the pull request with `ocnus pr view <url> --json`, add a line for the change under **Changes asked for:** at the end of its `body`, putting that heading in the first time, and write it to a file. Give it with `ocnus pr open <space> <card ID> <repo> --base <its base> --title <its title> --body-file <file>`, with the `base` and the `title` it read back, so that only the description changes.
6. Read the pull request back with `ocnus pr view <url> --json`, and check that its `body` says what you wrote and that the new commit is in its `commits`.

Then hand off as `checking` again, and wait as section 5 says: the change is a new commit, so ocnus's watch asks the human to merge only once every check on it has passed. It asks GitHub about a pull request just opened for the change at its next pass:

```
ocnus task handoff <space> <card ID> <<'EOF'
step: pr
status: checking
summary: <the change made, the commit in each pull request that makes it, and that the tests pass, then Try it in short form, as the description has it now>
EOF
```

## 7. When the pull requests have merged

Record no merge, and run no `task finish`: ocnus's watch does both, whatever this session is doing. Once <forge> shows every pull request for the card merged, its next pass, within a minute or so, records the human's answer, `merged on <forge>, seen by ocnus's watch`, then the hand-off that ends the card:

```
step: pr
status: done
next: merged
summary: Merged on <forge>: <each pull request>. Recorded by ocnus's watch.
```

`merged` is where the card ends. No step comes after it, and nothing hands off as it. Recording it moves the card to Done in Linear.

Then the watch finishes the task, with `ocnus task finish <space> <card ID>`, the run's last command. It removes the task's worktrees, deletes the task's branch in each repo, removes the task's folder and then closes the task's tab: the tab this session runs in when `ocnus task build` started it. While you are idle in the tab, your turn over, the watch first ends this session with `/exit`, as `ocnus task close` ends one. While you are busy, it leaves the card for a later pass, so end your turn once you have handed off. The branch on GitHub is left alone: the repo's own settings delete it or keep it.

`task finish` checks every repo before it removes anything. If removing the task would lose work, it removes nothing, and names each thing that would be lost under the repo it is in: changes that are not committed, commits that are not in the default branch, such as a fix pushed after the merge, and ignored files that the repo's setup does not make again, such as a design doc or an `.env`. The watch then leaves the task as it is, with everything it named on the merge's flags, as `task not finished: …`, which `ocnus task log <space> <card ID>` shows. It does the same when this session does not exit after `/exit`, with `task not finished: its agent did not exit`. What to keep is the human's call. Record no other hand-off for it, and change nothing more. Don't commit, push or remove anything to get `task finish` through, and don't remove the task by hand.

When `ocnus task handoff` refuses a block, saying that the card's merge is recorded already, ocnus's watch has recorded the merge. Record nothing more for the card, and run no `task finish`. Tell the human that ocnus's watch recorded the merge, and that `ocnus task log <space> <card ID>` shows under the merge anything that kept it from finishing the task. Then change nothing more.

## 8. Bring a pull request up to date

Before you change anything, run `ocnus task take <space> <card ID>`, as section 6 says, so that the worktree holds any merge ocnus's watch had GitHub make on a pull request that was only behind its default branch.

ocnus's watch wakes you when a pull request is in conflict with its default branch: the default branch has moved on since the task started, and GitHub cannot merge the two as they are. Bring it up to date without asking the human, so that it is ready to merge when they come to it. Bring up to date only each pull request ocnus's watch named in conflict: a pull request with no conflict gets no push.

Take the default branch by a merge, never a rebase. A rebase rewrites the branch, and only a forced push would put it on GitHub, which this step never makes itself. A stacked repo, whose base `ocnus task stack` names as another branch than the default branch, is an exception, and so is the bottom slice of a stack on GitHub, which `task stack` names so: bring its pull request up to date as section 9 says, by `ocnus task restack`, and never by a merge.

In the worktree of each repo whose pull request is in conflict, on the task's branch:

1. Run `git fetch origin`, then `git merge origin/<default branch>`, with the default branch section 2 found. git stops with the files in conflict, and `git status` lists them. Note them: the hand-off and the pull request name them. When git merges it with no conflict, as it does when the default branch has moved again since GitHub looked, it commits the merge itself: go on to item 3.
2. Resolve each one, keeping both what the card's work does and what the default branch has done since. `git log HEAD..origin/<default branch> -- <file>` lists the commits that changed it there.
3. Run the test areas the card's files map to on the merge, through `ocnus tests run`, as section 4's **Which areas to run** says, which runs nothing where the build step's rule picks the whole suite. Just before the run, note the tree it tests with `git add -A && git write-tree`, as the build step does. If a test fails, other than one the human let stand, find out why and fix it, then note the tree again and run the areas again. Change a test only when the default branch changed what that test checks. A test that fails that neither the card's work nor the default branch's explains is checked on the default branch first, and the human asked whether to let it stand, as section 4's **A test that fails that the card did not cause** says. The review step that follows relies on this run, so the areas run once on the merge: it uses the run when the merge commit holds the tree it passed on, and runs the tests itself, as its section 2 says, where this step ran none.
4. Commit the merge with `git commit`, by the repo's rules for commits. Where they say nothing of a merge, keep the message git wrote for it, with `git commit --no-edit`. Don't skip its commit hooks. A fix the tests needed goes in the merge, or in a commit after it. `git status` shows no changes after.
5. Push nothing yet. The review step checks the merge first, and section 4 pushes it once the review step has passed the work again.

Ask the human only when you cannot settle the conflict: when the tests cannot be made to pass, or when a resolution would change what a Done when item says, such as when the default branch now does what an item asks for in another way, or has taken away something the work builds on. Then leave the merge in the worktree as it is, and hand off as `needs-human`, naming the pull request and the files in conflict:

```
ocnus task handoff <space> <card ID> <<'EOF'
step: pr
status: needs-human
summary: <why it cannot be settled: the tests that fail and what you tried, or the Done when item a resolution would change, and how>
question: <the pull request> is in conflict with <the default branch> in <the files in conflict>. <the resolution you recommend>?
options: <your recommendation> | <another resolution> | stop here
EOF
```

Until they answer, commit and push nothing. When they answer, record the answer first, as the handoff block section says, then settle the conflict the way they say, from item 2 above. If they say to stop, hand off as `failed`, with the pull request and the files in conflict in `reason`, and leave the merge in the worktree as it is, for them.

Once the merge is committed and the tests pass, record the hand-off:

```
ocnus task handoff <space> <card ID> <<'EOF'
step: pr
status: done
next: review
summary: <the pull request brought up to date, the merge commit, the files that conflicted and what the fix changed, and what ran and the tree the tests passed on, as `The areas <areas> passed on tree <t>.`, or that no tests ran>
EOF
```

The step that follows is the `sdlc-review` skill. It checks each Done when item again, now with the merge commit, revises the card's Review, and hands back to this step with `pr` next. This step then runs again from the top. Section 4 finds the pull requests open, pushes only the branch that moved, never forced, adds the **Brought up to date:** line to its description, and rewrites a step of Try it the merge altered in every open pull request of the card. Section 5 waits for the checks on the merge, then for the merge, again.

## 9. A stacked slice

With stacking on, a slice starts once the slice below it, the slice it needs that itself needs every other slice it needs, has passed its review step, without waiting for its merge. In each repo, its task's branch was cut from the branch of the nearest slice down that has commits of its own there, so it holds that slice's commits, with its own on top: the slice below's, or, in a repo that the slice below has not changed, the branch of one further down that has. A slice opens a pull request only in a repo it changed, so GitHub gets the branch of each slice a repo sits on, and never that of a slice that did not change the repo. In a repo that no slice below has changed, the task's branch was cut from the default branch, and the repo is not stacked. `ocnus task stack <space> <card ID>` says whether the card is stacked, and names its slice below, and each repo's base, the branch its branch sits on, the slice whose branch that is, and the commit. A repo whose base is the default branch is not stacked, or not yet, or not any more, since it moves there once the slice it sits on has merged: the rest of this skill applies to it as written, but at the bottom of a stack on GitHub, as **The bottom slice of a stack on GitHub** says below. For each repo whose base is another branch:

- **Bring it up to date first.** Run `ocnus task restack <space> <card ID>` before section 1, as **Before you push anything** says. It fetches, then rebases the task's branch onto the newest commit of its base: the branch of the slice the repo sits on, or the default branch once that slice has merged, when it also moves the pull request there, but for one in a stack on GitHub, which GitHub moves there itself, rebased, as below. It pushes a branch GitHub has already, with lease, and changes nothing in a repo whose base is the default branch, but at the bottom of a stack on GitHub.
- **Wait for the pull request below.** The slice below may not have opened its pull request yet: this slice started once that one passed its review step, not once it opened a pull request. So once `task restack` has run, and before section 1, run `ocnus pr check <space> <card ID>`. For each stacked repo, its line ends with `stacked on <the base task stack names>:` and the link of the newest pull request from that branch, that of the slice the repo sits on, the slice below or one further down, in any state, or `no pull request yet`, or `no pull request to wait for` where that slice has no commits of its own on that branch, and so opens no pull request from it: such a repo counts for nothing here. Read the state of each link it gives with `ocnus pr view <its link> --json`: its `state` is `open`, `merged` or `closed`. When each is `open` or `merged`, go straight on to section 1, and record nothing for it. When a repo's line says `no pull request yet`, or its pull request's state is `closed`, push nothing, in any repo, open no pull request, and record the wait. It is no question to the human, so `ocnus task asks` does not list it:

  ```
  ocnus task handoff <space> <card ID> <<'EOF'
  step: pr
  status: waiting
  summary: <the slice below, and in each stacked repo its pull request that is not open, or that it has none yet; and that nothing was pushed>
  EOF
  ```

  Only a stacked slice's pr step records `waiting`, with a `summary` and no other line but its step and its status. Then end your turn, asking nothing. Your session is put away as a parked card's is, and the task stays as it is. ocnus's watch resumes this session once the pull request below is open, or once the slice below has merged, with a message in the tab that starts `ocnus-merges:`, as **If something goes wrong** says: run this step again from the top then, from **Before you push anything**, where `task restack` takes any change pushed below meanwhile. When the pull request below was closed without merging, ocnus's watch tells you so instead, and you ask the human whether to rebuild the slice or to cancel it, as the build phase's first message says. When the slice below can no longer open its pull request, because its latest hand-off is `failed` or it has no task on this machine, there is nothing to wait for: `task handoff` refuses the wait, or ocnus's watch tells you once you wait, and you ask the human what to do instead, as the two rows for it in **If something goes wrong** say.
- **A change below reaches it by itself.** A change pushed to the branch a repo sits on after this slice started, such as one the human asked for in the tab of the slice whose branch it is, is brought into the task's branch by ocnus's watch at its next pass, whatever step the card is in: it rebases the branch onto the newest commit of its base, as `task restack` does, and pushes it with lease where GitHub has it, but only while you are not at work in the tab and the worktree has no changes. It wakes you only for one that conflicts with the card's work, as section 5 says. While you are at work, it leaves the branch as it is, and the `task restack` that the build step, the review step and this step begin with takes the change. A change below can stack a repo that is not stacked yet, as one the human asked for in the tab of a slice below, in a repo that no slice below had changed when this slice started: ocnus's watch, or `task restack`, stacks the repo on the branch of the nearest slice down that has changed it, the slice below or one further down, never on the branch of a slice that has not, by the same rebase of its own commits, pushes it with lease once GitHub has that branch, and moves its open pull request into it, and `task stack` names that branch as its base from then on. A repo on the branch of a slice further down than the slice below moves the same way onto the branch of a nearer slice once that slice changes it. Where its pull request is in a stack on GitHub, the move takes it off that stack, and ocnus's watch puts it in a stack with the nearer slice's pull request once that one is open. A repo whose pull request has merged is left as it is.
- **A stack on GitHub.** Where the repo lets GitHub stack pull requests, ocnus's watch puts this slice's pull request in a stack on GitHub with the slice below's, once both are open, and `task stack` says so. Once the slice below has merged, GitHub rebases this slice's branch onto the default branch, pushes it, and moves its pull request there, and ocnus's watch and `task restack` take the branch as GitHub rebased it, with nothing of the card's work lost. Where GitHub would not stack it, the pull request stays into the slice below's branch, and ocnus's watch moves it once that has merged, as with no stack on GitHub. GitHub stacks one slice on each slice below, so it would not stack this one where another slice on the same slice below is in that stack already. A merge of a pull request higher in a stack on GitHub merges each one below it too, and ocnus's watch records the merge of each card it brought in.
- **The bottom slice of a stack on GitHub.** `task stack` says when the card's pull request is at the bottom of a stack on GitHub. Its base is the default branch, but GitHub merges a stack only while each branch in it sits on the newest commit of the one below, so its branch is brought up to date with the default branch by a rebase, never a merge. ocnus's watch does that by itself each time the default branch moves ahead, while you are not at work in the tab and the worktree has no changes, and pushes it with lease, then brings each slice above onto it in the same pass. It wakes you when it cannot, and `ocnus task restack <space> <card ID>` brings it up to date then, as for any stacked repo below.
- **The work is what its base lacks.** In section 1, find the commits with `git log --oneline <the commit task stack names>..HEAD`: the default branch lacks the slice below's commits too, and they are not this card's. A repo with none gets no pull request.
- **No merge before the first push, and no tests.** Section 4's **Before the first push** makes no merge in it: `task restack` has put it on its base already. Its branch, as `task restack` left it, is taken as section 4's item for a branch that shows nothing: no tests run, since the review step's run on that tree stands. When `task restack` has brought in a change below since that run, so that `git rev-parse --short HEAD^{tree}` prints another tree than the Review's round line names, run the areas the card's files map to instead, as section 4's **Which areas to run** says, with nothing pushed while a test fails, other than one the human let stand, and the fix a test that failed needed committed and sent to the review step before anything is pushed.
- **Open it into its base, never as a draft.** In section 4's item 5, open it with `ocnus pr open <space> <card ID> <repo> --base <the base task stack names> --title <title> --body-file <file>`, which never opens a draft, so that it shows this slice's commits alone. Its description says first that it is stacked on the pull request of the slice the repo sits on, the slice below's or one further down's, with its link, which `ocnus pr check` gives on the repo's line, after `stacked on <the base task stack names>:`, and that it moves into the default branch once that one has merged. In item 7, check that it goes into its base.
- **Bring it up to date with `task restack`, never a merge.** When ocnus's watch wakes you for a pull request in conflict, for one it could not move into the default branch once the slice below merged, for a change below that conflicts, or for the bottom of a stack on GitHub it could not bring up to date, run `ocnus task restack <space> <card ID>` in place of section 8's merge. When it says each repo is up to date, it has pushed each branch GitHub has, with lease, and moved each pull request whose base moved: no file was in conflict, so hand off as `checking` again, as section 5 says, without the review step: the rebase made new commits, whose checks run again before the merge is asked for.
- **A rebase that conflicts.** `task restack` stops with the rebase under way, naming the files in conflict, and pushes nothing. Resolve each one, keeping both what the card's work does and what the base has done since, `git add` it, and run `GIT_EDITOR=true git rebase --continue` until git says it is done. Then run the test areas the card's files map to through `ocnus tests run`, noting the tree, as section 8's item 3 does, which runs nothing where the build step's rule picks the whole suite. Ask the human only when section 8 would, leaving the rebase as it is until they answer. Once the tests pass, hand off as `done` with `review` next, as section 8 does, with the base it was rebased onto, the files that conflicted, what the fix changed and what ran and the tree the tests passed on in `summary`, as `The areas <areas> passed on tree <t>.` The review step checks the rebased work, then this step runs again from the top, where `task restack` pushes the branch, with lease, moves its pull request if its base moved, and records where it sits. Its description then gets a line under **Brought up to date:**, as section 4 adds one for a merge, though `task restack` pushed the branch already: the base, the files that conflicted and what the fix changed. When what the fix changed alters a step of Try it, its Try it is rewritten in every open pull request of the card, as **Try it, back from the review step** in section 4 says.
- **The one forced push.** `task restack` pushes a rebased branch with `--force-with-lease`, against the commit this machine last saw on GitHub, so GitHub refuses it when the branch has moved there since. It is the only push ever forced. Never force a push yourself, with `--force`, `--force-with-lease` or a `+` before the branch, and push every other branch never forced, as sections 4 and 6 say.

When `task restack` stops for anything but a conflict, such as a worktree with changes not committed, a branch on GitHub with a commit the worktree does not have, or a push GitHub refused, push nothing and hand off as `failed`, with what it said.

## 10. A check that failed

ocnus's watch wakes you when a check fails on the newest commit of one of the card's pull requests, on GitHub, or on GitLab, where each job of the merge request's pipeline is a check, once none of its checks still runs. Its message names the pull request, the commit the checks ran on and the checks that failed. A pull request in conflict or closed without merging comes first: the watch wakes you for a check only while none is.

1. Record what it saw first, as the answer, as section 5 says:

   ```
   ocnus task handoff <space> <card ID> <<'EOF'
   step: pr
   status: answered
   answer: check failed on <forge>, seen by ocnus's watch, <its link> at <its commit>
   EOF
   ```

2. Run `ocnus task take <space> <card ID>`, as section 6 says, before you change anything.
3. Read the failure with `ocnus pr checks <its link>`. It lists each check on the pull request's newest commit, its `head`, with its state and its link, and after them the end of the log of each check that failed, or what the forge says of one that keeps no log there. Find in the log the cases that failed, and the test area each is in.
4. Run those areas through `ocnus tests run` twice, keeping what each run prints: once in the task's worktree, on the task's branch, and once on the default branch, in a throwaway worktree made with `git worktree add --detach` of the default branch's commit the work sits on, as section 4's **A test that fails that the card did not cause** says, never in the task's worktree. Remove the throwaway worktree once its run has ended, as the build step's section 3 says.

Then judge which of these the failure is:

- **The change explains the failure.** The case fails on the task's branch and not on the default branch, or the job's log points at what the card changed. Fix it in the same pull request, as section 8's item 3 fixes a test that fails: find out why, fix what the card's change broke, change a test only when the card's change changed what that test checks, note the tree with `git add -A && git write-tree`, and run the areas the card's files map to again, as section 4's **Which areas to run** says. Commit the fix on the task's branch, by the repo's rules for commits, without skipping its commit hooks, so that `git status` shows no changes. Push nothing yet: the review step checks the fix first, and section 4 pushes it, never forced, once the review step has passed the work again, adding a line under **Fixed after a failed check:** to the description, as **Back from the review step** says. Then section 5 waits for the checks on the fix, and the merge is asked for only once they have passed. Record the hand-off:

  ```
  ocnus task handoff <space> <card ID> <<'EOF'
  step: pr
  status: done
  next: review
  summary: <the pull request, the check that failed, the job it failed in and the case, why the card's change caused it, the commit that fixes it and what the fix changed, and what ran and the tree the tests passed on, as `The areas <areas> passed on tree <t>.`>
  EOF
  ```

- **It does not.** The case passes on the task's branch, and the card's files map to none of its areas, or it fails the same way on the default branch. It is a flaky case, or one broken before the card, so change nothing and push nothing for it, in any repo, and ask the human, naming the case, the job it failed in and why the change does not explain it:

  ```
  ocnus task handoff <space> <card ID> <<'EOF'
  step: pr
  status: needs-human
  summary: <the check and the job it failed in, the case and its error from the job's log, how the case went on the task's branch and on the default branch, and the areas the card's files map to>
  question: <the case> failed in <the job> on <its link>, and the card's change does not explain it: <why>. Wait for the check to pass, or stop here?
  options: wait for the check to pass | stop here
  EOF
  ```

  A flaky case is fixed on a card of its own, never in this card's pull request. When they answer, record the answer first, as the handoff block section says. On `wait for the check to pass`, hand off as `checking` again, as section 5 does, and end your turn: ocnus's watch asks for the merge once every check has passed, as once the human has run the failed one again. On `stop here`, hand off as `failed`, with the pull request and the check in `reason`, and leave the pull requests open, as they are.
- **It cannot tell.** Ask the human the same way, changing and pushing nothing, saying in the question why you cannot tell, as when the job's log names no case, or the case passes on both branches though one of the card's areas holds it.

ocnus wakes you once for each failure: not again while the check stays failed on that commit, nor for a commit you recorded the answer for, as while you ask the human about it, and again once a check fails on a later commit, as on the one your fix pushes or a merge of the default branch makes, even after the human said to wait. So the answer names the commit the message names, the whole of it.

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
| The Linear tools aren't available | Hand off as `failed`. Don't open a pull request from memory of the card or from its title |
| `ocnus linear read` says no Linear key is saved or that Linear rejected the key, or the command isn't there | Read the card with the Linear tools instead, and say so in `flags` when you hand off |
| `ocnus pr check` says the forge's command line tool is missing or not signed in | Hand off as `failed`, with what it says to run. Push nothing |
| A repo with commits has no `origin`, or `ocnus pr check` says the forge doesn't know it | Hand off as `failed`, naming the repo and what to run. Push nothing, in any repo |
| The push is refused | Run `ocnus task take <space> <card ID>` once, as ocnus's watch may have had GitHub bring the pull request up to date since you last pushed, and push again only when it took a commit. Otherwise hand off as `failed`, with what git said. Never force it, and don't pull or rebase to get it through |
| `ocnus pr open` fails | Hand off as `failed`, with what it said and which branches are already pushed |
| The branch already has an open pull request | `ocnus pr open` updates it. Don't open a second one |
| `ocnus linear move` exits non-zero | The card was not moved. Say so, and why, in the summary of the hand-off that waits, and go on to wait for the merge. Don't move it with the Linear tools |
| The human says it has merged | Record their answer, then hand off `needs-human` again, saying that ocnus's watch records the merge within a minute. Check nothing on GitHub, record no merge and run no `task finish` |
| A pull request was closed without merging | Ask the human whether to stop. Don't reopen it or open another, and run no `task finish`: the task stays |
| The task's branch is in conflict with its default branch before the first push, and the tests cannot be made to pass or a resolution would change what a Done when item says | Hand off as `needs-human`, naming the repo, the task's branch and the files in conflict, as section 4 says. Commit and push nothing, in any repo, until the human answers. Never rebase, and never force a push to get past it |
| A pull request is in conflict, and the tests cannot be made to pass or a resolution would change what a Done when item says | Hand off as `needs-human`, naming the pull request and the files in conflict, as section 8 says. Commit and push nothing until the human answers. Never rebase, and never force a push to get past it |
| `ocnus task restack` stops at a rebase that conflicts | Settle it as section 9 says, run the test areas the card's files map to, and hand off as `done` with `review` next. Push nothing yourself |
| `ocnus task restack` stops for anything else, such as GitHub refusing its push | Hand off as `failed`, with what it said. Never force a push to get past it |
| A message from `ocnus-merges` says a stacked pull request could not be moved into its default branch | Record it first, as the answer: `could not be moved into its default branch, seen by ocnus's watch, <its link>`. Then bring it up to date with `ocnus task restack`, as section 9 says. Start no watch |
| A message from `ocnus-merges` says the bottom of a stack on GitHub could not be brought up to date | Record it first, as the answer: `behind its default branch in a stack on GitHub, seen by ocnus's watch, <its link>`. Then bring it up to date with `ocnus task restack`, as section 9 says for the bottom slice. Start no watch |
| A message from `ocnus-merges` says the pull request of the slice below is open or has merged, or that the slice below has merged, while this step waits for it | Record it first, as the answer: `open below, seen by ocnus's watch, <its link, or the slice below>`. Then run this step again from the top, from **Before you push anything**, as section 9 says. Start no watch |
| A message from `ocnus-merges` says the slice below has failed or has no task on this machine, so its pull request may never open, while this step waits for it | Record it first, as the answer: `failed below, seen by ocnus's watch, <the slice below>`, or `no task below, seen by ocnus's watch, <the slice below>`. Then ask the human what to do, as for a wait `ocnus task handoff` refuses. Start no watch |
| A message from `ocnus-merges` says a change below conflicts with the card's work | Record it first, as the answer: `a change below conflicts, seen by ocnus's watch, <the slice below>`. Then bring it up to date with `ocnus task restack`, as section 9 says for a rebase that conflicts. Start no watch |
| A message from `ocnus-merges` in the tab says a pull request has a check that failed | Record it first, as the answer: `check failed on <forge>, seen by ocnus's watch, <its link> at <its commit>`. Then read the failed job with `ocnus pr checks <its link>`, and fix a failure the card's change caused, or ask the human about one it did not cause, as section 10 says. Never fix a flaky case in the card's pull request. Start no watch |
| A message from `ocnus-merges` in the tab says no check has run on a pull request | Record it first, as the answer: `no check ran on <forge>, seen by ocnus's watch, <its link>`. Then add the **No whole run:** line to its description, and ask the human to merge as `needs-human`, as section 5 says. Start no watch |
| No check runs on a pull request, and ocnus's watch has not woken you | Wait, as `checking`: the watch wakes you once none has run on its newest commit for 3 minutes. Never ask for the merge while a check still runs |
| A message from `ocnus-merges` in the tab says a pull request is in conflict or was closed | Record it first, as the answer: `in conflict on <forge>, seen by ocnus's watch, <its link>`, or `closed on <forge>, seen by ocnus's watch, <its link>`. Then bring it up to date as section 8 says, or ask the human whether to stop. Start no watch |
| `ocnus task handoff` refuses the wait, saying that the slice below has failed or has no task on this machine, so its pull request may never open | Push nothing, in any repo, and record no wait. When a pull request below is `closed`, ask the human instead whether to rebuild the slice or to cancel it, as the build phase's first message says. Otherwise ask the human what to do, as `needs-human`, naming the slice below and which of the two it is: `question: <the slice below>, the slice below, <has failed, or has no task on this machine>, so its pull request may never open. What should I do?`, with the options `run this step again once <the slice below> can open its pull request` and `stop here`. Record their answer, then run this step again from the top, from **Before you push anything**, or hand off as `failed`, as they said |
| `ocnus task handoff` refuses a block, saying that the card's merge is recorded already | ocnus's watch recorded the merge. Record nothing more for the card, and run no `task finish`: tell the human so, and that `ocnus task log` shows under the merge anything that kept it from finishing the task |
| `task finish` refuses, as `task not finished: …` under the merge in `ocnus task log` shows | ocnus's watch left the task as it is. When the human asks, tell them everything it named. Record no other hand-off, and change nothing to get it through |
| The human asks for a change | Make it as section 6 says, push it and wait again. Ask first if it would alter what they approved on the card |
| The tests fail after a change asked for, and can't be made to pass | Hand off as `failed`, with the failing tests. Commit and push nothing, and leave the pull requests open |

If something fails that isn't on this list, stop and tell the human what happened. Don't work around it, and never merge a pull request to get past it.

## Example

**From the card's Review**

```
>>> ## Review
Round 1, on api 3f2a91c and web 8d04e17. The tests pass in both.

**Risk:** normal, from api/app/orders/export.py, api/app/orders/routes.py, api/tests/test_orders_export.py, web/src/orders/OrdersPage.tsx and web/src/orders/OrdersPage.test.tsx; neither main has a REVIEW.md

- **Met.** Button shows for a manager: `OrdersPage.test.tsx` renders the page as a manager and as a clerk, and finds the button only for the manager.
- **Met.** Columns, and one row per order: `test_orders_export.py` checks the columns, and that a file of three orders has three rows.
- **For the human.** Opens in a spreadsheet: download the file from the orders page, and open it in a spreadsheet app.

**Commits:** both follow the repo's rules.
>>>
```

**The description of the pull request in api**

```
Builds [ABC-122](https://linear.app/acme/issue/ABC-122/export-orders-as-csv): Export orders as CSV. The web side is in acme/web#88.

**Try it:**

Start: after the merge, pull `main` in api and web and restart both; before it, check out `feat/abc-122-export-orders-as-csv` in each. Have a manager's login and a clerk's.

1. **From the code.** Sign in as the manager and open Orders: a Download CSV button shows above the list.
2. **Ran.** In api, run `python -m app.orders.export --out orders.csv`: it writes `orders.csv`, with a header row of the order's columns and one row for each order.
3. **From the code.** On the Orders page, set a date range, then click Download CSV: the browser saves a file of the orders the page shows.
4. **From the code.** Sign in as the clerk and open Orders: there is no Download CSV button.

**Done when:**

- **Met.** A manager sees a Download CSV button: `OrdersPage.test.tsx` renders the page as a manager and as a clerk, and finds the button only for the manager.
- **Met.** The file has the order's columns, and one row per order: `test_orders_export.py` checks the columns, and that a file of three orders has three rows.
- **Left to you.** The file opens in a spreadsheet: download it from the orders page, and open it in a spreadsheet app.

**Risk:** normal, from api/app/orders/export.py, api/app/orders/routes.py and api/tests/test_orders_export.py here, and two files in acme/web#88; neither repo has a REVIEW.md on main.

**How to revert:** revert this pull request's merge, and acme/web#88's, which leaves the button with nothing to call. The change writes nothing outside the repos, so the revert undoes it all.
```

**The hand-offs**

```
ocnus task handoff shop ABC-122 <<'EOF'
step: pr
status: checking
summary: Opened acme/api#141 and acme/web#88 into main, each linking the card and the other, and moved ABC-122 to In Review. One item is left to you: open the file in a spreadsheet. Try it: pull main in api and web and restart both, or check out feat/abc-122-export-orders-as-csv in each. 1. Open Orders as a manager: a Download CSV button (from the code). 2. python -m app.orders.export --out orders.csv in api: a header row and one row for each order (ran). 3. Click Download CSV: a file of the orders the page shows (from the code). 4. Open Orders as a clerk: no button (from the code).
EOF
```

Once every check on both has passed, ocnus's watch records the merge question, with that summary:

```
step: pr
status: needs-human
summary: Opened acme/api#141 and acme/web#88 into main, each linking the card and the other, and moved ABC-122 to In Review. One item is left to you: open the file in a spreadsheet. Try it: pull main in api and web and restart both, or check out feat/abc-122-export-orders-as-csv in each. 1. Open Orders as a manager: a Download CSV button (from the code). 2. python -m app.orders.export --out orders.csv in api: a header row and one row for each order (ran). 3. Click Download CSV: a file of the orders the page shows (from the code). 4. Open Orders as a clerk: no button (from the code).
question: Merge https://github.com/acme/api/pull/141 and https://github.com/acme/web/pull/88. ocnus's watch sees the merge on GitHub and records it; tell me here if you want a change instead.
options: merged | a change you want made | stop here
```

The human's answer resumes this session:

```
ocnus task handoff shop ABC-122 <<'EOF'
step: pr
status: answered
answer: name the file by the day it was made
EOF
```

```
ocnus task handoff shop ABC-122 <<'EOF'
step: pr
status: checking
summary: The file is named orders-YYYY-MM-DD.csv now, with its test, in commit 5c1e0d2 on acme/api#141, and its description lists the change. acme/api#141 and acme/web#88 both have step 3 of Try it as it is now. Both test suites pass. Try it: pull main in api and web and restart both, or check out feat/abc-122-export-orders-as-csv in each. 1. Open Orders as a manager: a Download CSV button (from the code). 2. python -m app.orders.export --out orders.csv in api: a header row and one row for each order (ran). 3. Click Download CSV: orders-YYYY-MM-DD.csv, of the orders the page shows (from the code). 4. Open Orders as a clerk: no button (from the code).
EOF
```

Once the checks on 5c1e0d2 have passed, ocnus's watch asks the same question again, with that summary, and the human answers:

```
ocnus task handoff shop ABC-122 <<'EOF'
step: pr
status: answered
answer: merged
EOF
```

```
ocnus task handoff shop ABC-122 <<'EOF'
step: pr
status: needs-human
summary: You say both have merged. ocnus's watch records the merge within a minute, then finishes the task and closes this tab. Try it: pull main in api and web and restart both, or check out feat/abc-122-export-orders-as-csv in each. 1. Open Orders as a manager: a Download CSV button (from the code). 2. python -m app.orders.export --out orders.csv in api: a header row and one row for each order (ran). 3. Click Download CSV: orders-YYYY-MM-DD.csv, of the orders the page shows (from the code). 4. Open Orders as a clerk: no button (from the code).
question: Merge https://github.com/acme/api/pull/141 and https://github.com/acme/web/pull/88. ocnus's watch sees the merge on GitHub and records it; tell me here if you want a change instead.
options: merged | a change you want made | stop here
EOF
```

**What ocnus's watch then records**

The human's answer, `merged on GitHub, seen by ocnus's watch`, then `pr` `done` with `merged` next, naming both pull requests. Then it ends this session with `/exit`, and runs `ocnus task finish shop ABC-122`.
