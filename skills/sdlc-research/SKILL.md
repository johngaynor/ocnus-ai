---
name: sdlc-research
description: Answer the question a Linear card typed research asks, by reading the space's repos, running code such as tests in the worktrees of the card's task, and searching the web, then writing on the card the Question, what would count as an answer, the Findings, with the cards they propose to build, and the Notes they rest on, asking the human once which of those cards to make or whether to look further, and making the ones they approve, each related to the card, and grouped with it in one Linear project when they approve three or more. Use this when `ocnus task new` starts a research card, and whenever asked to research, investigate or answer a research card, even if the request only says "research ABC-123". It runs code only in the card's task, which is thrown away once the card is closed, changes none of the space's own checkouts, makes no card the human has not approved, commits and pushes nothing, and opens no pull request.
---

# Research a card

A research card asks a question instead of asking for a change: how something works, why something happens, or which way to go. The research step is its one step, and it takes the write-up phase's place. There is no define, plan or breakdown, no build phase and no pull request. The step reads the space's repos and the web, runs code where reading would not settle it, in a task `ocnus task new` made for the card, writes what it found on the card, with the cards it proposes to build from it, and asks the human once which of those cards to make, or whether to look further. It makes the ones they approve, each related to the card, in the Backlog of the card's team, where they wait for the normal write-up, and when they approve three or more, it groups them with the card in one Linear project, which shows how far the follow-up work has got. Once it has, or once they approve none, the card is Done in Linear, its task is thrown away and its tab closes.

The human reads the card, not the session. So everything they need goes on the card: the question as you took it, what would count as an answer, the answer, and the material it rests on. Write it so that someone who never saw this session can check each claim from the card alone.

## What this step never does

- **Run code only in the card's task.** `ocnus task new` made it for this card, from each repo's latest default branch: a worktree of each of the space's repos, detached there, so that it is on no branch. Run tests and scripts in those worktrees, and install what they need into the worktree, the way the repo's docs say, such as its dependencies. Never run code in a repo's own checkout, the folder the space's links lead to, and install nothing on the machine itself, such as with `brew` or a global `npm install`.
- **Change nothing in the space but the task.** Your profile has no Edit or Write tool: edit no file yourself, and change no repo's own checkout. What your runs write, such as a test's output or compiled files, stays in the task's worktrees, and goes with them when the task is thrown away. Run no git command that changes a repo rather than the worktree it runs in, such as `git fetch`, `git pull` or `git stash`, and leave each worktree on no branch, so that the task is thrown away whole.
- **Commit nothing. Push nothing and open no pull request.** Make no branch, worktree or task of your own, and don't run `ocnus task start`.
- **Change nothing in Linear but this card's three sections, make no card but those the human approves, and make no Linear project but the one that groups them with this card**, each with the commands below. Leave the card's description and type, and every card there was before, as they are, but for putting this card in that Linear project.

## Before you start

1. Get the card. If you weren't given a card ID, ask for one.
2. Read the card with `ocnus linear read <card ID>`: its title, description, labels and comments, and any Question, Findings and Notes already on it.
3. If the card is not typed `research`, this skill is not for it. Change nothing, and hand off as `failed`, saying so: `ocnus task new` writes up a card of any other type.
4. If the card has a Question already, an earlier session began on it. Read its Findings and Notes too: go on from them, and write each section again in its place, with `--replace`, as section 5 shows. The cards an earlier session made are related to the card, on its `Related:` lines: never make one of those again.
5. Read the space's `SPACE.md` (the space's `CLAUDE.md` links to it), to know the space's repos and what each one owns. Read and run each repo in its worktree in the card's task, the folder you start in: with one repo it is that repo's worktree, and with several, it holds a worktree of each, named after the repo.

## 1. Write the Question

Say what the card asks, as one question, and what would count as an answer: what the human could do or decide once they have it. Write it before you look into anything, so that the human can see on the card what you are answering while you work.

When the card can be read two ways that would lead to different answers, take the reading that fits its title and description best, write that one, and name the other in the Findings, so that the human can send you back to it. Don't stop to ask what the card means: the step stops for the human once, at the end.

```
ocnus linear section <card ID> Question <<'EOF'
**Question:** …

**An answer would:** …
EOF
```

The card's original description is left as it is, at the top. The command puts each section below it, adds the section's heading and folding, and reads the card back before it says it is done, so you don't need to read the card again.

## 2. Look into it

Look for the answer where it is most likely to be, and keep the material as you go:

- **The space's repos.** Their code, docs, tests and history: find files with `ls` and `git grep`, read them with Read, and see how they came to be with `git log` and `git show`.
- **Running code.** When reading would not settle it, run what would, in the task's worktrees: a test or a script, such as a test that fails to show a bug. Install what it needs first, as the first rule says, and keep each command and what it printed for the Notes.
- **The web.** Search with WebSearch, and read what it finds with WebFetch. Prefer the primary source, such as a library's or a tool's own docs, its source code, a standard or a changelog, to a post about it, and note when each was written, since what it says may have changed since.
- **Linear.** A related card, read with `ocnus linear read <card ID>`.

For each thing you rely on, keep where it is, as a path and line, a command and what it printed, or a link, and what it says there. That is the Notes.

Stop when you can answer, or when what is left to try would not change the answer. A question that reading, searching and running code in the task can't answer gets no answer: the Findings say so, with what you tried, and what would answer it.

## 3. Write the Findings

The Findings open with the answer, in a sentence or two, so that the human can stop reading there. Then say what it rests on, briefly, each point pointing at its material in the Notes, and anything that would change it, such as the other reading of the question. When no answer was found, say so first, then what you tried and what would answer it.

Then propose the cards to build from what you found, under `### Proposed cards`, at the end of the Findings. A card is work that what you found calls for, such as a change, a fix, or a look into something else that is worth a card of its own: one thing each, and only what the Findings show is needed. List them numbered, so that the human can approve some of them by number. Give each a title, short and saying what is wanted, as a card's title does, then what to change and why, in a sentence or two each: enough to write the card up from, since each card the human approves is made from them and goes through the normal write-up from there. When what you found calls for no work, as when it explains how something works, write `No cards proposed` under the heading, and why.

The Findings are left open on the card, because the human reads them to decide which of the cards to make, or whether to look further. So no line in them can start a heading of their own level: make a heading in them a `###` one.

```
ocnus linear section <card ID> Findings <<'EOF'
**Answer:** …

…

### Proposed cards

1. **<title>**: <what to change>. <why>.
2. **<title>**: …
EOF
```

## 4. Write the Notes

The Notes are the raw material the Findings rest on, folded away: each file and line, command and output, link and quote you used, and each dead end, so that the answer can be checked without doing the work again.

```
ocnus linear section <card ID> Notes <<'EOF'
- `repo/path/to/file:12`: …
- https://…, written …: …
- Tried …: …
EOF
```

## 5. Ask the human once

Always stop once, with a `needs-human` hand-off, once the Findings and the Notes are on the card, even when the answer looks complete, and even when the Findings propose no card: only the human can say whether it answers their question, and which of the cards to make. Put the answer, in a sentence, in `summary`, with how many cards the Findings propose:

```
ocnus task handoff <space> <card ID> <<'EOF'
step: research
status: needs-human
summary: <the answer in a sentence, or that none was found, and how many cards the Findings propose>
question: Which of the cards the Findings on <card ID> propose should I make before I close the card: all of them, some of them, by number, or none? Or should I look further?
options: make all of them | make some of them, by number | make none of them | look further
EOF
```

When the Findings propose no card, ask instead whether they answer the question, the same way, with this question and these options:

```
question: Do the Findings on <card ID> answer your question, so that I close the card, or should I look further?
options: close it | look further
```

When they answer, record their answer first, as the handoff block section says. Then:

- **They approve all of the cards, or some of them, by number.** Make those cards, and no others, as section 6 shows. When they approve some without saying which, ask which, in a `needs-human` hand-off of its own, before you make any.
- **They approve none, or close the card when the Findings propose none.** Make no card, and hand off as `done`, as section 7 shows.
- **They ask you to look further**, at something they name or in general. Look into it as section 2 says, then write each section that changed again in its place, with `--replace` after the section's name, as in:

  ```
  ocnus linear section <card ID> Findings --replace <<'EOF'
  **Answer:** …
  EOF
  ```

  Then ask again, the same way. There can be any number of rounds, and each one ends with the question.
- **They say to cancel the card**, as when the question is not wanted any more. Make no card, and hand off as `done` with the line `closed: canceled`, as section 7 shows: the card moves to Canceled in Linear, never to Done.
- **They say to stop without closing it.** Hand off as `failed`, with what they said in `reason`, and leave the card as it is.

## 6. Make the approved cards

Make each card the human approved, and only those, in the order the Findings list them. Each goes in the Backlog of this card's team, the team whose key starts the card's ID, such as ABC for ABC-122, related to this card:

```
ocnus linear new <space> --team <the card's team> --related <card ID> '<title>' <<'EOF'
<what to change, and why, as the Findings propose it>
EOF
```

The title is one argument, in quotes, and the description is on stdin. The command reads this card first, so that it makes nothing when Linear does not have it, then makes the new card in the team's Backlog and records in Linear that it is related to this card, reading each back before it says it is done. It prints the new card's ID, as in `Made ABC-130 in Backlog: …`, its link, then `ABC-130 is now related to <card ID>`. A card you made waits in Backlog for the normal write-up: don't write it up or start it.

**Group them in a Linear project.** Once every approved card is made, put this card and the cards you made in one Linear project, without a question of its own, when the human approved three or more cards in this answer, or when `ocnus linear read <card ID>` names a Linear project this card is in already, such as the one an earlier round made:

```
ocnus linear project <card ID> <each card made, by its ID, in the order made>
```

With one or two cards approved, and this card in no Linear project, run no `linear project`: the cards are related to this card, and that is all. The command reads this card and each card given first. When this card is in a Linear project, it uses that one and makes none, and otherwise it makes one in this card's team, named after this card's title without "Research: ", whose description marks it as ocnus's. Then it puts this card and each card given in it, reading each back, and prints the name of the Linear project, its link and a line for each card. The cards are made and related before it runs, so they stay made and related when it fails: If something goes wrong says what to do then.

Then write the Findings again, with `--replace`, naming each card made by its ID before its title, and saying of each card the human did not approve that it was not made. When the cards are in a Linear project, a line above the list names it, with its link:

```
ocnus linear section <card ID> Findings --replace <<'EOF'
**Answer:** …

…

### Proposed cards

The cards made are in the Linear project <name>: <link>

1. **ABC-130 <title>**: <what to change>. <why>.
2. **<title>**, not made: …
EOF
```

## 7. Close the card

Once the cards the human approved are made and the Findings name each one by its ID, or once they approved none, or once they said to cancel the card, record the hand-off. The step is not finished until it is recorded:

```
ocnus task handoff <space> <card ID> <<'EOF'
step: research
status: done
next: merged
summary: <the answer in a sentence, the cards made, by their IDs, the Linear project they are in, by its name, if any, and how many rounds it took, or that the human canceled the card, and why>
closed: <done, or canceled when the human said to cancel the card>
EOF
```

`merged` is where a card ends. A research card merged nothing, so `ocnus task log` shows its end as closed. Recording it moves the card to Done in Linear, its team's first completed status, or with `closed: canceled` to its team's first canceled status, never to Done, and puts this session away once your turn ends: the agent ends, the card's task is thrown away, with whatever your runs left in it, and its tab closes. So say what you have to say in the same turn, ask nothing after it, and run nothing more. When ocnus says the card could not be moved, tell the human, with why: the card stays where it is until they move it.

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
| The card is not typed `research` | Change nothing, and hand off as `failed`: `ocnus task new` writes up a card of any other type |
| `ocnus linear` says no Linear key is saved or that Linear rejected the key, or the command isn't there | Read the card, and write each section with the Linear tools instead, in the same form, below the description: the Question and the Notes each between `>>> ## Question` or `>>> ## Notes` and a closing `>>>`, and the Findings open, under `## Findings`. Make each approved card with them too, in the Backlog of this card's team, with the title and the description section 6 gives the command, and a relation of the kind related to this card. None of your Linear tools makes a Linear project, so when section 6 would group the cards in a new one, make none: say in `flags` that the Linear project is missing, naming the cards made, so that the human can group them in Linear. When this card is in a Linear project already, put each card made in it with them, as the row for a card not put in it says. Say so in `flags`. ocnus cannot move the card to Done then, so tell the human to move it |
| `ocnus linear section` says Linear answered with an error, as it does for a key with Read permission alone, or `ocnus linear new` does without saying it made the card | Write just that section, or make just that card, and the ones after it, with the Linear tools, in the same form. Say so in `flags` |
| `ocnus linear` says it could not reach Linear as it reads the card or writes a section | Run it once more. It reads the card before it writes, so it can't add a section twice. If it then says the card already has the section, the first try got through |
| `ocnus linear new` stops without saying whether it made the card, as when it could not reach Linear, or when Linear's answer did not show the card made | Unlike a section, a card can be made twice, and the try that stopped may have made it. Look for it before you run the command again: on this card's `Related:` lines, which `ocnus linear read <card ID>` shows, and in the team's Backlog, by its title, with the Linear tools. Run it again only when the card is in neither, and relate one in the Backlog alone as the next row says |
| `ocnus linear new` says it made the card, but not that it is related to this card | Don't make it again: it would be made twice. Relate the two with the Linear tools, as a relation of the kind related. If you can't, name both cards in `flags`, so that the human relates them in Linear. When it says the card is not as asked, such as in another status, say that in `flags` too. Either way, the Findings name the card made by its ID |
| `ocnus linear project` says it could not make the Linear project, or that Linear's answer did not show it made | Leave the cards as they are: they are made and related to this card, so make none of them again. Don't run the command again either, even when it says Linear may have made the Linear project all the same: none of your Linear tools lists or reads Linear projects, so you can't tell whether it did, and a run again could make a second one. Hand off without it, and say in `flags` that the Linear project is missing, with what the command said, the name it gave and the cards made, so that the human can look for it and group them in Linear |
| `ocnus linear project` says it made the Linear project, or found this card's, but did not put a card in it | Don't run it again. Put each card it names as not in it there with the Linear tools. If you can't, name the Linear project and those cards in `flags`, so that the human puts them in it in Linear. Either way, the Findings name the Linear project |
| `ocnus linear section` says the text above the section changed | Put it back from what you read at the start of this run, with the Linear tools, and tell the human |
| `ocnus linear section` refuses the Findings for a line that starts a heading | Make it a `###` heading, and write the Findings again |
| The collapsed section shows as plain `>>>` text | Leave the content as it is and tell the human. Don't keep reformatting it |
| A page can't be fetched, or a search finds nothing | Try another source, and put what failed in the Notes |
| A run needs what its repo's docs don't say how to install, or what you may not install or start, such as a tool on the machine itself or a database | Don't install or start it. Say in the Findings what you would run, what it needs and why, and ask the human as section 5 says |
| `ocnus task handoff` refuses the `done` block | A research card's `done` block takes `next: merged` alone: fix what it names and run it again |

If something fails that isn't on this list, stop and tell the human what happened. Don't work around it.
