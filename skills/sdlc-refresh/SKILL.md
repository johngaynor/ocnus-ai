---
name: sdlc-refresh
description: Check an approved Linear card's Plan against what has merged since the Plan was written, before the build step follows it, by reading what the cards that blocked it changed and everything else merged into its repos' default branches since, or for a slice stacked on the slice below, what that slice's branch holds, then rewriting the Plan on the card when only the Plan is out of date, or asking the human when a Done when item would have to change. Use this as the first step of the build phase, in the task that `ocnus task start` made for the card, and whenever asked to refresh a card's Plan or check it against what has merged, even if the request only says "refresh ABC-123". It changes no code, pushes nothing, and changes nothing on the card but the Plan unless the human says how a Done when item should change.
---

# Refresh the Plan

The refresh step is the first step of the build phase, before the build step. The plan step wrote the card's Plan when the card was written up, and the human approved it with the rest of the card at breakdown. That can be long before the card starts: a card that other cards block waits until they have merged, and ocnus's watch starts it then. With stacking on, a slice starts sooner, once the slice below it has passed its review step, on that slice's branch, and the refresh step reads that branch, as section 2 says. By now the cards that blocked it, and others merged beside them, may have changed what the Plan describes, such as a file it names, a helper it reuses or a list it adds to. The refresh step reads what has merged since the Plan was written and brings the Plan up to date, so that the build step does not follow a Plan that is out of date.

The human is not watching while it runs. They read the hand-off afterwards, and when the Plan changed, each pull request says so and what changed, so that they never review the code against a Plan they have not seen.

The refresh step changes no code. Push nothing and open no pull request. It changes nothing on the card but the Plan, and the Plan only where what has merged makes it wrong. The Specification is the human's: when what has merged means a Done when item would have to change, ask them, change nothing on the card until they answer, and then change the item only as they say.

## Before you read anything

1. Get the card. If you weren't given a card ID, ask for one.
2. Read the card with `ocnus linear read <card ID>`: the original description, the Specification, the Plan, the Breakdown and the comments. Its head names the card it was sliced from on a `Parent:` line, and each card that blocks it on a `Blocked by:` line.
3. If the card has no Plan, it was not approved to build. Change nothing, and hand off as `failed`, saying so.
4. If the Breakdown cut the card into several slices, each slice is a sub-issue with a Plan of its own, which the refresh step checks when that slice is built. Change nothing, and hand off as `failed`, naming the sub-issue that comes first.
5. Check where you are. You read each repo's history in the task's worktrees, which `ocnus task start` made under the space's `tasks/` folder, one for each repo, all on the task's branch. Run `git branch --show-current` in each one. The branch has to name this card, as in `feat/abc-122-short-name`. If you are in a repo's own checkout, on its default branch, or on a branch for another card, change nothing and hand off as `failed`, saying where you are.

## 1. Find when the Plan was written

Anything merged since the Plan was written may have changed what it describes. Find that time in the card's log, `ocnus task log <space> <card ID>`, which gives each hand-off's time in UTC, as `2026-01-05T14:02:11Z`:

- The card's last `plan` hand-off that is `done`: the plan step wrote the Plan then, or revised it when the human asked.
- A slice has no `plan` hand-off of its own, since breakdown cut its Plan from the Plan of the card it was sliced from. For a card with a `Parent:` line, take that card's last `plan` hand-off that is `done`, from `ocnus task log <space> <parent ID>`.
- A quick card, approved in the quick step, has no `plan` hand-off: take its first `quick` hand-off, the question the quick step asked once it had written the Plan. A question asked again after a change may have left the Plan as it was, so the first is the safe side.
- When there is no `plan` hand-off, take the `breakdown` hand-off that is `done` with `next: start`, which recorded the card's approval: from the card's log, or from the parent's for a slice.

Then look in the card's log for a `refresh` hand-off that is `done` after that time, as when the build phase was started again. The Plan was checked against everything merged until then, so take the time of the last such hand-off instead.

That time is the Plan's time. When neither log has any of these hand-offs, as for a card written up outside ocnus, the Plan's time is not known: read the blockers' changes alone, as section 2 says, and say in `flags` that the rest of what has merged was not read.

## 2. Read what has merged since

In each worktree, run `git fetch origin`, so that its default branch is as it is on GitHub now. `git symbolic-ref --short refs/remotes/origin/HEAD` names that branch, as `origin/<branch>`. A worktree with no `origin`, or whose fetch fails, is read as it is: say so in `flags`.

**A stacked slice.** With stacking on, a slice starts once the slice below it, the slice it needs that itself needs every other slice it needs, has passed its review step, without waiting for its merge. In each repo, its branch was cut from the branch of the nearest slice down that has commits of its own there: the slice below's, or, in a repo the slice below has not changed, one further down's. So the Plan is checked against that branch, not against what has merged into the default branch, which has none of that slice's work yet. Run `ocnus task stack <space> <card ID>`: it says whether the card is stacked, and names each repo's base, the branch its branch was cut from, the slice whose branch that is, and the commit it sits on. In each repo whose base is not the default branch, read that branch in place of what has merged, the base `task stack` names for that repo, whichever slice's branch it is, with the commit in place of `origin/<branch>`:

1. All that the slice whose branch it is changed, and any slice under it, though its pull request has not merged: `git diff origin/<branch>...<the commit>` shows it, against the default branch. Read it as closely as a blocker's merged pull request.
2. Everything else that reached that slice's branch since the Plan's time, such as a merge of the default branch into it: `git log --first-parent --since=<the Plan's time> --format='%h %cI %s' --name-only <the commit>`, read as **Everything else merged since** says below.
3. In section 3, the code as it is at that commit, which `git show <the commit>:<path>` prints.

A repo whose base is the default branch, and every other card that blocks the slice, which has merged, are read as below. When `ocnus task stack` fails, read every repo as for a card that is not stacked, and say in `flags` that the slice below's branch was not read.

**What the blockers changed.** Read these first, and most closely: the card waited for these cards because its work builds on theirs. They are the cards on the card's `Blocked by:` lines and, for a slice, those on its parent's, which `ocnus linear read <parent ID>` gives, since they held every slice. For each one:

1. Find its pull requests. Its `pr` hand-off that is `done` with `next: merged`, in `ocnus task log <space> <blocker ID>`, names each of them in its summary: `Merged on <forge>: <each pull request>.`, where `<forge>` is GitHub or GitLab, the forge the repos are on. When its log has none, as for a card built outside ocnus, find what it merged in each worktree: `git log --first-parent -i -E --grep='<blocker ID>([^0-9]|$)' --format='%h %s' origin/<branch>` lists the commits that reached the default branch naming the card, as GitHub's merge commit does by the name of the branch it merged. The pattern leaves out a card whose ID only starts the same, as ABC-1234 does for ABC-123.
2. Read all of what each one changed, with `ocnus pr diff <pull request>`, or `git show <commit>` for a commit `git log` found. Put a long one in a file, and read it in parts.

A blocker that was canceled merged nothing: say so in `flags`.

**Everything else merged since.** Other cards merge into the same default branches, since nothing limits how many are built at once, and a change merged without ocnus counts too. In each worktree, list what has reached the default branch since the Plan's time, each change with the files it touched:

```sh
git log --first-parent --since=<the Plan's time> --format='%h %cI %s' --name-only origin/<branch>
```

The blockers' changes are among them. For each of the others, compare its files with the Plan's. The paths in the Plan's Changes start with the repo's name, which is the name of that repo's worktree in the task. Where a change touches a file the Plan names, or one the Plan relies on without naming it, such as a helper it reuses, the test file it adds a case to, or a doc that holds the repo's rules for a change like this one, read what it did there: `git diff <commit>^ <commit> -- <file>...`, or the whole of it with `git diff <commit>^ <commit>`, which for a merge commit, as one whose subject is `Merge pull request #57` is, shows all that its pull request changed.

When no blocker has a pull request to read, and nothing has reached any default branch since the Plan's time, nothing can have changed what the Plan describes: hand off as `done` straight away, as section 5 says.

## 3. Check the Plan against it

Read the Plan's Approach, Changes and Tests against what you read, and against the code as it is now on the default branch, which `git show origin/<branch>:<path>` prints. Look for:

- A path in Changes that has moved, been renamed or gone, or a new file it would make that is there already.
- A helper, command, table or list the Plan reuses or adds to that has another name, shape or place now.
- Work the Plan would do that a blocker, or another card, has done already, or done another way.
- A test a Tests line names, or a file it puts a test in, that has moved, or whose cases are set up another way now.
- A rule in the repo's docs for a change like this one that is new or has changed, such as a list a new file must be added to.

Each change you find is one of three:

- **Nothing to change.** It touches a file the Plan names, but not what the Plan does there, or nothing the Plan relies on.
- **The Plan alone.** The Plan says to build something in a way, or in a place, that is not right any more, but every Done when item still says what is wanted, and can still be met as it is written. Rewrite the Plan, as section 4 says.
- **A Done when item.** What has merged means a Done when item would have to change: it is met already, it can't be met as it is written, or what it names is gone or works another way, so that meeting the card would mean adding, dropping or rewording an item. Ask the human, as section 5 says, and change nothing on the card until they answer.

Bring the Plan up to date with what has merged, and nothing else. The human approved this Plan, not a better one you could write now: don't take the rewrite as a chance to change its approach for another reason. Something you notice outside the Plan, such as a nearby bug, goes in `flags`.

## 4. Rewrite the Plan

When only the Plan is out of date, write it again on the card, in the form the plan step writes it: the Approach, the Changes, and a Tests line for each Done when item, in the same order. Change only what has merged has made wrong, and keep the rest as it is, word for word. Check each path you write: the build step trusts them.

```
ocnus linear section <card ID> Plan --replace <<'EOF'
**Approach:** …

**Changes:**
- `repo/path/to/file`: what changes
- `repo/path/to/new-file` (new): what it holds

**Tests:**
1. <Done when item, in a few words>: how it is shown
2. …
EOF
```

The command puts the new Plan in place of the one there, and leaves everything else on the card as it is. It reads the card back before it says it is done: when it says it wrote the Plan, the write is checked, and you don't need to read the card again.

Note what changed in the Plan, and which change that merged made it change. The hand-off says so, and each pull request repeats it.

## 5. Hand off

The refresh step is not finished until its hand-off is recorded. When the Plan needed no change, because nothing has merged since the Plan's time or nothing that merged touches it:

```
ocnus task handoff <space> <card ID> <<'EOF'
step: refresh
status: done
next: build
summary: <the Plan's time, what has merged since, the blockers' pull requests first, and that none of it touches the Plan>
flags: <anything you could not read, and anything you found outside the Plan>
EOF
```

When you rewrote the Plan, say so in `flags`, starting with `Rewrote the Plan:`, then what changed in it and which change that merged made each change. The `sdlc-pr` skill finds that line in `ocnus task log` and puts it in each pull request, so that the human reviews the code against the Plan it was built from:

```
ocnus task handoff <space> <card ID> <<'EOF'
step: refresh
status: done
next: build
summary: <the Plan's time, what has merged since, the blockers' pull requests first, and which of it touched the Plan>
flags: Rewrote the Plan: <what changed in it, and the change that merged that made each change>
EOF
```

The step that follows is the `sdlc-build` skill, which builds the card from its Plan as it is now.

When a Done when item would have to change, change nothing on the card, and ask the human:

```
ocnus task handoff <space> <card ID> <<'EOF'
step: refresh
status: needs-human
summary: <what has merged, and what it means for the item: what the item says now, and what it would have to say>
question: <the Done when item, in a few words> would have to change, since <the change that merged>. <the change you recommend>?
options: <the change you recommend> | build it as the card is | stop here
EOF
```

When they answer, record the answer first, as the handoff block section says. Then:

- **They say how the item should read**, or take the change you recommended. The change is theirs, so make it as they said: write the Specification again with that item changed and the rest as it is, with `ocnus linear section <card ID> Specification --replace`. Then check the Plan against the card as it is now, from section 3, rewrite the Plan where it has to change, as section 4 says, and hand off as `done` with `next: build`. Its `flags` say how the item changed, as the human said, and when you rewrote the Plan they start with `Rewrote the Plan:` and what changed in it.
- **They say to build it as the card is.** The item stands as it is written. Rewrite the Plan where only the Plan is out of date, as section 4 says, and hand off as `done` with `next: build`. Its `flags` say that the item stands as written, as the human said, and when you rewrote the Plan they start with `Rewrote the Plan:` and what changed in it.
- **They say to stop.** Hand off as `failed`, with the item and what merged in `reason`, and leave the card as it is.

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
| The Linear tools aren't available | Hand off as `failed`. Don't check the Plan from memory of the card or from its title |
| `ocnus linear` says no Linear key is saved, that Linear rejected the key or that Linear answered with an error, or the command isn't there | Read the card, and each card that blocks it, with the Linear tools instead, and write the Plan with them in the same form, between `>>> ## Plan` and a closing `>>>`, in place of the one on the card. A key with Read permission alone reads the card and gets the error only at the write: write just the Plan with them then. Say so in `flags` when you hand off |
| `ocnus linear` says it could not reach Linear | Run it once more. Writing the same Plan again leaves the card as it was |
| `ocnus linear section` says the text above the section changed | Put it back from what you read at the start of this run, with the Linear tools, and tell the human |
| The collapsed section shows as plain `>>>` text | Leave the content as it is and tell the human. Don't keep reformatting it |
| `ocnus task stack` fails | Read every repo as for a card that is not stacked, and say in `flags` that the slice below's branch was not read |
| `ocnus task log` can't read the hand-offs | Find each blocker's merges with `git log`, as section 2 says, and read those alone. Say in `flags` that the rest of what has merged was not read |
| A blocker's pull requests can't be found, in its log or on any default branch | Say so in `flags`, naming the blocker, and go on with what you could read |
| `ocnus pr diff` fails, as when GitHub's command line tool is missing or not signed in, so it can't show a pull request's changes | Read the change with `git show` on the commit that merged it instead. Name in `flags` each pull request you could not read either way |
| A repo the Plan changes has no worktree in the task | Ask the human. The task may have been started with targets that left it out |
| A change that merged would make a Done when item change | Ask the human, as section 5 says. Don't change the Specification on your own, and don't rewrite the Plan around the item |

If something fails that isn't on this list, stop and tell the human what happened. Don't work around it.

## Example

**From the card's Plan.** ABC-135, "Notify the customer of a new note", was written up while ABC-133, "Notes the customer sees", which blocks it, was still being built:

```
**Changes:**
- `shop/api/app/notes/notify.py` (new): email the customer when a note with `visible_to_customer` set is added
- `shop/api/app/notes/routes.py`: call it when a note is added
```

**What has merged since.** ABC-133's pull request, acme/api#212, named the field `shared`, not `visible_to_customer`. Three other merges reached `main`, none of them in `shop/api/app/notes/`.

**The hand-off, once the Plan is rewritten**

```
ocnus task handoff shop ABC-135 <<'EOF'
step: refresh
status: done
next: build
summary: The Plan was written at 2026-01-05T14:02:11Z. Since then acme/api#212, from the blocker ABC-133, and three other merges have reached main. acme/api#212 named the field the Plan reads shared, so I rewrote the Plan's Changes for it. The other three touch no file the Plan names or relies on.
flags: Rewrote the Plan: notify.py emails the customer when a note with shared set is added, not visible_to_customer, the name the field had before acme/api#212.
EOF
```
