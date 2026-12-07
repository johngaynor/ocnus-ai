---
name: sweep-flags
description: Sweep a space's hand-off flags into proposed Linear cards, by reading the flags its hand-offs recorded since its last sweep with `ocnus task flags`, keeping only those that name work outside their own card, dropping each one that no longer holds on its repo's default branch or that an open card covers, merging flags about the same work into one proposal, asking the human once which cards to make, making only those, each related to every card that flagged it, and recording the sweep with `ocnus task swept`. Only the human starts it, by its name, as in `/sweep-flags my-space`; never start it on your own. It changes no repo's checkout, commits and pushes nothing, records no hand-off, and makes no card the human has not approved.
disable-model-invocation: true
---

# Sweep a space's flags

Each step of a card ends with a hand-off, and a hand-off's `flags` line says what the human should know but was not asked. Some flags name work outside the card the step was for: a test that fails as the hour turns, a stale picture, a message that names a command that is gone. The card's work leaves that work alone, as it should, and once the card closes nothing reads its flags again, so the work is lost.

A sweep reads the flags a space's hand-offs recorded since its last sweep, or all of them on its first, and proposes a card for each piece of work they name outside their own card that still needs doing. It asks the human once which of those cards to make, makes the ones they approve, each related to every card that flagged it, and records the sweep, so that the next sweep reads only later hand-offs.

Only the human starts a sweep, by the skill's name, as in `/sweep-flags my-space`. Never start it on your own, and never from another skill.

## What this skill never does

- **Change no repo's checkout.** Read each repo the space links on origin's default branch, as section 4 says, with `git fetch origin`, `git show` and `git grep`. Never check out, switch, pull, merge, stash, edit or commit in it: it is the human's checkout, and it may hold work of theirs. Run nothing in it, such as its tests.
- **Record no hand-off.** A sweep is for a space, not a card, so it has no step and no card to record one for: never run `ocnus task handoff`. The sweep's own record is `ocnus task swept`, as section 8 says.
- **Make no card the human has not approved**, and change nothing else in Linear: leave every card the flags name, and every open card, as it is.
- **Commit nothing. Push nothing and open no pull request.**
- **Record the sweep only once the human has answered**, as section 8 says, never before. A sweep stopped before their answer records nothing, so the next sweep reads the same flags again.

## 1. Find the space

The space is the one the human named, as in `/sweep-flags my-space`. When they named none, it is the space whose folder the session is in: `ocnus space ls --json` gives each space's `folder`, and the session's folder is that folder or one inside it, such as a task's. When it is neither, ask the human which space to sweep, naming the spaces `ocnus space ls` lists, and wait for their answer.

From the same `ocnus space ls --json`, note the space's `repos`: the checkouts its `links/` folder links to, one for each repo, each named after its folder. Read the space's `SPACE.md`, which its `CLAUDE.md` links to, to know what each repo owns.

## 2. Read the flags

```
ocnus task flags <space> --json
```

It prints one line of JSON:

- `since`: the space's last sweep, with `through`, the last hand-off it read, and `at`, when it was recorded, or `null` on the space's first sweep.
- `through`: the id of the space's newest hand-off. Keep it: the sweep is recorded through it in section 8, so that a hand-off recorded while the human reads the proposals is read by the next sweep.
- `flags`: each hand-off of the space after the last sweep that has flags, oldest first, with its `id`, `at`, `card`, `step`, `status`, `next`, `summary` and `flags`.

When `flags` is empty, there is nothing to propose. Say so, in a line that names the space and since when, ask nothing, make no card, and go straight to section 8 to record the sweep.

## 3. Keep only the flags about work outside their own card

One hand-off's `flags` line can hold several points: take each point on its own. Keep a point only when it names work outside its own card, the card the hand-off was recorded for: something that card did not do and was not asked to do, such as a bug nearby, a stale doc, a test that fails for another reason, or a refactor that would help. Read the hand-off's `summary`, and the card itself with `ocnus linear read <card>` when the point is not clear without it.

A point about the card's own work is not proposed: a Done when item the step could not show, a detail where the build step followed the code rather than the Plan, how the Plan was rewritten, a test the human let stand, a card ocnus could not move, or the cards a merge started. Leave it out, and count how many you left out, for the question in section 7.

## 4. Drop the flags that no longer hold

Work a flag named may have been done since, by the card that flagged it or by another. Check each point you kept against its repo's default branch, as it is on GitHub now:

1. Find the repo the point is about among the space's repos, by the paths, commands or names it gives.
2. In that repo's checkout, run `git fetch origin` once per sweep, which changes only what the checkout knows of origin. `git symbolic-ref --short refs/remotes/origin/HEAD` names the default branch, as `origin/<branch>`.
3. Read what the point names there, never in the checkout's own files, which may be on another branch: `git show origin/<branch>:<path>` prints a file, `git grep -n '<text>' origin/<branch>` finds text, and `git log --oneline origin/<branch> -- <path>` shows what changed a file since the hand-off's `at`.

A point no longer holds when the default branch shows it done: the file it names is fixed, the message it names says the right thing, or the thing it names is gone. Drop it, with the reason, as `no longer holds: <what the default branch shows now>`. A point you cannot check by reading, such as a test that fails only at some times, stays, and its proposal says it was not checked.

## 5. Drop the flags an open card covers

```
ocnus task ls <space> --json
```

It lists the space's open cards, by status, each with its ID and title. A point whose work an open card already asks for is covered: drop it, with the reason, as `covered by <card ID> <title>`. When a title is not clear enough to tell, read the card with `ocnus linear read <card ID>`. A card an earlier sweep made from the same flag is open until it is done, so it covers the flag the same way.

## 6. Merge the flags about the same work

The same work is often flagged more than once: by two steps of one card, or by several cards that each ran into it. Make it one proposal, naming every card that flagged it.

Each proposal is a card to make, one piece of work each:

- **A title**, short, saying what is wanted, as a card's title does.
- **What it would do**, in a sentence or two: enough to write the card up from.
- **Why**, in a sentence: what goes wrong while it is not done.
- **The cards that flagged it**, by ID, each with the step of its hand-off, oldest first.

## 7. Ask the human once

Ask once, in one message, and wait for the answer. It is not a hand-off: ask it in the session. The message has three parts:

1. **The proposed cards**, numbered, so that the human can approve some by number: each with its title, what it would do and why, and the cards that flagged it.
2. **The dropped flags**, each with its card, the step of its hand-off and the reason it was dropped: `no longer holds: …` or `covered by <card ID> <title>`. Then how many points were left out as about their own card's work.
3. **The question**: Which of these cards should I make: all of them, some of them, by number, or none?

When they approve some without saying which, ask which before you make any. When they say to stop, or to sweep later, make no card and record nothing: the next sweep reads the same flags again.

## 8. Make the approved cards, then record the sweep

Make each card the human approved, and only those, in the order you numbered them. Each goes in the Backlog of the team of the first card that flagged it, oldest first, the team whose key starts that card's ID, such as ABC for ABC-122, and is related to every card that flagged it, so that the human sees from it each card that ran into the work.

```
ocnus linear new <space> --team <team> --related <first card that flagged it> --related <next card that flagged it> '<title>' <<'EOF'
<what it would do, and why>

Flagged by <each card that flagged it, with the step of its hand-off>, as swept from the space's hand-offs.
EOF
```

Give `--related` once for each card that flagged the work, oldest first: once for work one card flagged, and once for each of them for work several cards flagged. A card that flagged it in two hand-offs is given once. The title is one argument, in quotes, and the description is on stdin. The command reads each related card first, so that it makes nothing when Linear does not have one of them, then makes the new card in the team's Backlog and records in Linear that it is related to each of them, reading each back before it says it is done. It prints the new card's ID, as in `Made ABC-130 in Backlog: …`, its link, then `ABC-130 is now related to <card>` for each card it is related to. A card you made waits in Backlog for the normal write-up: don't write it up or start it.

Once the human has answered, whether they approved all of the cards, some or none, and each card they approved is made, record the sweep, through the `through` that section 2 kept:

```
ocnus task swept <space> <through>
```

With nothing to propose, record it the same way, right after you have said so. It says `Recorded the sweep of '<space>' through hand-off <through>`, and the next sweep reads only the hand-offs after it.

Then tell the human what the sweep did: each card made, by its ID, with its title and link, and that the sweep was recorded.

## If something goes wrong

| When this happens | Do this |
|---|---|
| The space the human named is not one `ocnus space ls` lists | Ask which space they meant, naming the ones it lists. Don't sweep a space because its name looks similar |
| `ocnus task flags` says the store cannot be read, or sqlite3 is not installed | Stop, and tell the human what it said. Record nothing |
| `git fetch origin` fails in a repo, or the repo has no `origin` | Read its default branch as the checkout knows it, `origin/<branch>` or its own default branch, and say in the question that it may be behind GitHub |
| `ocnus task ls` fails, as for a space with no Linear team | Say so in the question, and drop no flag as covered: the human judges what an open card covers |
| `ocnus linear` says no Linear key is saved or that Linear rejected the key, or the command isn't there | Read cards, and make each approved card, with the Linear tools instead: in the Backlog of the team, with the title and the description section 8 gives the command, and a relation of the kind related to each card that flagged it |
| `ocnus linear new` stops without saying whether it made the card, as when it could not reach Linear, or when Linear's answer did not show the card made | A card can be made twice, and the try that stopped may have made it. Look for it before you run the command again: on the related card's `Related:` lines, which `ocnus linear read <card>` shows, and in the team's Backlog, by its title, with the Linear tools. Run it again only when the card is in neither |
| `ocnus linear new` says it made the card, but not that it is related to every card that flagged it | Don't make it again: it would be made twice. It names the cards the new card is related to by then and those it is not: relate it to each of those it is not with the Linear tools, as a relation of the kind related. If you can't, name the new card and each of those to the human, so that they relate them in Linear |
| An approved card cannot be made, by the command or the Linear tools | Tell the human which, and ask whether to record the sweep without it: a recorded sweep leaves its flag out of the next one. Record it only when they say to |
| `ocnus task swept` says the space was swept through a later hand-off already | Another sweep of the space was recorded since you read the flags. Tell the human, and don't record it again with another number |
| `ocnus task swept` says the newest hand-off is below `through` | Don't change the number. Run `ocnus task flags <space> --json` again, and tell the human what it gives |

If something fails that isn't on this list, stop and tell the human what happened. Don't work around it.
