---
name: sdlc-research
description: Answer the question a Linear card asks before it is written up, as the first step of a card started with `ocnus task new --research`, by reading the space's repos, running code such as tests in the worktrees of the card's research task, and searching the web, then writing one Research section on the card, with the question as it was taken, what was found, the material it rests on and a numbered list of things worth doing, and asking the human once which of those things to do or whether to look further, then ending the section with the approved list and handing on to define, which writes the card up from it, and again when the human sends the card back to research at the breakdown approval. Use this when `ocnus task new` starts a card at the research step, and whenever asked to research or investigate such a card before it is written up, even if the request only says "research ABC-123". It runs code only in the card's research task, which is thrown away once the card is approved or closed, changes none of the space's own checkouts, makes no card, commits and pushes nothing, and opens no pull request.
---

# Research a card

The research step is the first step of a card's write-up when the human started the card with `ocnus task new <space> <card> --research`, or gave it the `research` label of the `Flow` group, or the card is still typed `research`: they want the change worked out before it is written up. It answers the question the card asks, such as how something works, why something happens or which way to go, by reading the space's repos and the web, and by running code where reading would not settle it. It writes what it found on the card, in one Research section that ends with a numbered list of things worth doing, and asks the human once which of those things to do, or whether to look further. Once they have chosen, the same session goes on to define, plan and breakdown, which write the card up from the things they approved, and only those. When they approve none, the card is closed with only its Research section.

The human reads the card, not the session. So everything they need goes in the Research section: the question as you took it, what you found, the material it rests on, and the things worth doing. Write it so that someone who never saw this session can check each claim from the card alone, since define and plan write the card up from it.

## What this step never does

- **Run code only in the card's research task.** `ocnus task new` made it for this card, from each repo's latest default branch, under the space's `tasks/` folder: `tasks/<the card's ID in lower case>-<short name>`, holding a worktree of each of the space's repos, detached there, so that it is on no branch. This session starts in the space's folder, not in the task, so reach the task by its path, and run each command in a subshell that moves there, as in `( cd tasks/abc-122-export-orders/api && npm test )`, so that the session itself stays in the space's folder. Install what a run needs into the worktree, the way the repo's docs say, such as its dependencies. Never run code in a repo's own checkout, the folder the space's links lead to, and install nothing on the machine itself, such as with `brew` or a global `npm install`.
- **Change nothing in the space but the task.** Your profile has no Edit or Write tool: edit no file yourself, and change no repo's own checkout. What your runs write, such as a test's output or compiled files, stays in the task's worktrees, and goes with them when the task is thrown away. Run no git command that changes a repo rather than the worktree it runs in, such as `git fetch`, `git pull` or `git stash`, and leave each worktree on no branch, so that the task is thrown away whole.
- **Commit nothing. Push nothing and open no pull request.** Make no branch, worktree or task of your own, and don't run `ocnus task start` in this step.
- **Change nothing in Linear but this card's Research section, and make no card.** Leave the card's description and type, and every other card, as they are. The things worth doing are not cards: the ones the human approves become this card's own work, which define and plan write up.

## Before you start

1. Get the card. If you weren't given a card ID, ask for one.
2. Read the card with `ocnus linear read <card ID>`: its title, description, labels and comments, and any Research section already on it.
3. Check that the card was started at research: in `ocnus task log <space> <card ID>`, its latest `new` row says `new done, then research`. If it does not, this skill is not for it: change nothing, and tell the human that a card is researched only when `ocnus task new <space> <card ID> --research` starts it. ocnus records no research hand-off for such a card, so record none.
4. If the card has a Research section already, an earlier session began on it. Read it: go on from it, and write it again in its place, with `--replace`, as section 3 shows. When it ends with an Approved list already, the human has chosen, and `ocnus task log` shows how the step ended: go on from that hand-off. But when the card's latest hand-off is `breakdown` `answered`, with `change research`, the human sent the card back from the breakdown approval: do as section 6 says.
5. Read the space's `SPACE.md` (the space's `CLAUDE.md` links to it), to know the space's repos and what each one owns. Find the card's research task with `ls -d tasks/<the card's ID in lower case>*` in the space's folder. With one repo, the task holds that repo's worktree, and with several, a worktree of each, named after the repo.

## 1. Look into it

Take the question the card asks as one question, with what would count as an answer: what the human could do or decide once they have it. When the card can be read two ways that would lead to different answers, take the reading that fits its title and description best, and name the other in the Findings, so that the human can send you back to it. Don't stop to ask what the card means: the step stops for the human once, at the end.

Look for the answer where it is most likely to be, and keep the material as you go:

- **The space's repos.** Their code, docs, tests and history: find files with `ls` and `git grep`, read them with Read, and see how they came to be with `git log` and `git show`.
- **Running code.** When reading would not settle it, run what would, in the task's worktrees, by their path, as the first rule says: a test or a script, such as a test that fails to show a bug. Install what it needs first, and keep each command and what it printed for the Material.
- **The web.** Search with WebSearch, and read what it finds with WebFetch. Prefer the primary source, such as a library's or a tool's own docs, its source code, a standard or a changelog, to a post about it, and note when each was written, since what it says may have changed since.
- **Linear.** A related card, read with `ocnus linear read <card ID>`.

For each thing you rely on, keep where it is, as a path and line, a command and what it printed, or a link, and what it says there. That is the Material.

Stop when you can answer, or when what is left to try would not change the answer. A question that reading, searching and running code in the task can't answer gets no answer: the Findings say so, with what you tried, and what would answer it.

## 2. Write the Research section

The Research section is one section, left open on the card, since the human reads it to choose which things to do. It has four parts, each under a `###` heading, in this order, so that no line in it starts a heading of its own level:

- **Question:** what the card asks, as you took it, and what would count as an answer.
- **Findings:** open with the answer, in a sentence or two, so that the human can stop reading there. Then say what it rests on, briefly, each point pointing at its material, and anything that would change it, such as the other reading of the question. When no answer was found, say so first, then what you tried and what would answer it.
- **Material:** the raw material the Findings rest on: each file and line, command and output, link and quote you used, and each dead end, so that the answer can be checked without doing the work again.
- **Worth doing:** a numbered list of the things what you found calls for, such as a change, a fix, or a look into something else, so that the human can approve some of them by number. One thing each, and only what the Findings show is needed. Give each a title, short and saying what is wanted, then what to do and why, in a sentence or two each: enough for define and plan to write the card up from, since the ones the human approves become this card's work. When what you found calls for nothing, as when it explains how something works, write `Nothing worth doing` under the heading, and why.

```
ocnus linear section <card ID> Research <<'EOF'
### Question

**The card asks:** …

**An answer would:** …

### Findings

**Answer:** …

…

### Material

- `repo/path/to/file:12`: …
- `( cd tasks/abc-122-export-orders/api && npm test -- orders )` printed: …
- https://…, written …: …
- Tried …: …

### Worth doing

1. **<title>**: <what to do>. <why>.
2. **<title>**: …
EOF
```

The card's original description is left as it is, at the top. The command puts the section below it, adds the section's heading, and reads the card back before it says it is done, so you don't need to read the card again. Define writes the Specification below it.

## 3. Ask the human once

Always stop once, with a `needs-human` hand-off, once the Research section is on the card, even when the answer looks complete, and whether the breakdown approval is on or off: only the human can say whether it answers their question, and which of the things to do. Put the answer, in a sentence, in `summary`, with how many things the list holds:

```
ocnus task handoff <space> <card ID> <<'EOF'
step: research
status: needs-human
summary: <the answer in a sentence, or that none was found, and how many things Worth doing lists>
question: Which of the things worth doing on <card ID> should the card do: all of them, some of them, by number, or none? Or should I look further?
options: all of them | some of them, by number | none of them | look further
EOF
```

When the list holds nothing worth doing, ask instead whether the Findings answer the question, so that the card is closed, or whether to look further, with this question and these options:

```
question: Do the Findings on <card ID> answer your question, so that I close the card, or should I look further?
options: close it | look further
```

When they answer, record their answer first, as the handoff block section says. Then:

- **They approve all of the things, or some of them, by number.** End the Research section with what they approved, as section 4 shows, then hand off as `done` with `next: define`. When they approve some without saying which, ask which, in a `needs-human` hand-off of its own, before you write anything.
- **They approve none, or close the card when the list holds nothing.** End the Research section the same way, with `None` approved, then hand off as `done` with `next: merged` and `closed: done`, as section 5 shows.
- **They ask you to look further**, at something they name or in general. Look into it as section 1 says, then write the whole section again in its place, with `--replace` after the section's name, as in:

  ```
  ocnus linear section <card ID> Research --replace <<'EOF'
  ### Question
  …
  EOF
  ```

  Then ask again, the same way. There can be any number of rounds, and each one ends with the question.
- **They say to cancel the card**, as when the question is not wanted any more. Leave the section as it is, and hand off as `done` with `next: merged` and the line `closed: canceled`, as section 5 shows: the card moves to Canceled in Linear, never to Done.
- **They say to stop without closing it.** Hand off as `failed`, with what they said in `reason`, and leave the card as it is.

## 4. End the section with the approved list

Write the Research section again, with `--replace`, as it is, with two more parts at its end: `### Approved`, the things the human approved, each with its number and title from Worth doing, or `None`; then `### Turned down`, each thing they did not approve, by its number and title, or `None`. Define and plan write the card up from the Approved list alone, so it says each thing as Worth doing says it:

```
ocnus linear section <card ID> Research --replace <<'EOF'
### Question
…

### Worth doing

1. **<title>**: <what to do>. <why>.
2. **<title>**: …
3. **<title>**: …

### Approved

1. **<title>**: <what to do>. <why>.
3. **<title>**: <what to do>. <why>.

### Turned down

2. **<title>**
EOF
```

Then record the hand-off. The step is not finished until it is recorded:

```
ocnus task handoff <space> <card ID> <<'EOF'
step: research
status: done
next: define
summary: <the answer in a sentence, the things approved and turned down, by number, and how many rounds it took>
EOF
```

ocnus takes this block only right after the human's answer, recorded as `research answered`. The step that follows is the `sdlc-define` skill, in this session: it sets the card's type and writes its Specification from the Approved list.

## 5. Close the card

When the human approved none of the things, or closed the card when the list held nothing, or said to cancel it, record the hand-off. The step is not finished until it is recorded:

```
ocnus task handoff <space> <card ID> <<'EOF'
step: research
status: done
next: merged
summary: <the answer in a sentence, and that the human approved none of the things, or canceled the card, and why>
closed: <done, or canceled when the human said to cancel the card>
EOF
```

`merged` is where a card ends. A researched card closed here merged nothing, so `ocnus task log` shows its end as closed. Recording it moves the card to Done in Linear, its team's first completed status, with only its Research section, or with `closed: canceled` to its team's first canceled status, never to Done, and puts this session away once your turn ends: the agent ends, the card's research task is thrown away, with whatever your runs left in it, and its tab closes. So say what you have to say in the same turn, ask nothing after it, and run nothing more. When ocnus says the card could not be moved, tell the human, with why: the card stays where it is until they move it.

## 6. Sent back from the approval

At the breakdown approval, once they have read the card's Specification, Plan and Breakdown, the human can send a researched card back to research, with `change research`: they may see that the research missed something, or that they chose the wrong things to do. The `sdlc-breakdown` skill then runs this skill again, in the same session. The card's latest hand-off in `ocnus task log <space> <card ID>` is `breakdown` `answered`, and its answer says what they want looked into.

1. Read the whole Research section, its Approved and Turned down lists too, and the Specification and Plan written from them, to see what the human is pointing at.
2. Look into what they asked, as section 1 says. The research task is still there, since ocnus throws it away only once the card is approved or closed, so run code in it by its path, as before.
3. Write the Research section again in its place, with `--replace`, as section 2 shows: the Question, the Findings, the Material and Worth doing, with what you found now, and without the Approved and Turned down lists, which the human's new answer replaces.
4. Ask again, as section 3 says, and record their answer. They can ask you to look further again, any number of rounds.
5. When they approve some of the things or all of them, end the section with the new approved list, as section 4 says, and hand off `done` with `next: define`. When they approve none, or say to cancel the card, hand off as section 5 says, which ends the card.

After a `done` hand-off with `next: define`, `sdlc-breakdown` has `sdlc-define` and `sdlc-plan` rewrite their sections in place from the new Approved list, without asking whether to revise, then the session goes back to `sdlc-breakdown`, which re-checks the Breakdown and asks for approval again. So follow `next` here, though another step sent you: define and plan come before breakdown.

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
| The card was not started at research | Change nothing, and tell the human that a card is researched only when `ocnus task new <space> <card ID> --research` starts it. ocnus refuses a research hand-off for it, so record none |
| The card has no research task under the space's `tasks/` folder | Read the space's repos and the web as section 1 says, but run no code. Say in the Material what you would have run and why, and in `flags` that the task was missing |
| `ocnus linear` says no Linear key is saved or that Linear rejected the key, or the command isn't there | Read the card, and write the Research section with the Linear tools instead, in the same form, below the description, open, under `## Research`. Say so in `flags`. ocnus cannot move the card to Done then, so when you close it, tell the human to move it |
| `ocnus linear section` says Linear answered with an error, as it does for a key with Read permission alone | Write just the section with the Linear tools, in the same form. Say so in `flags` |
| `ocnus linear` says it could not reach Linear as it reads the card or writes the section | Run it once more. It reads the card before it writes, so it can't add the section twice. If it then says the card already has the section, the first try got through |
| `ocnus linear section` says the text above the section changed | Put it back from what you read at the start of this run, with the Linear tools, and tell the human |
| `ocnus linear section` refuses the Research section for a line that starts a heading | Make it a `###` heading, and write the section again |
| A page can't be fetched, or a search finds nothing | Try another source, and put what failed in the Material |
| A run needs what its repo's docs don't say how to install, or what you may not install or start, such as a tool on the machine itself or a database | Don't install or start it. Say in the Findings what you would run, what it needs and why, and ask the human as section 3 says |
| `ocnus task handoff` refuses the `done` block, saying the step hands on only right after the human's answer | Ask the human, as section 3 says, record their answer as `research answered`, then record the block again |
| `ocnus task handoff` refuses the `done` block for its `next:` | A research `done` block takes `next: define`, once the human approved some of the things, or `next: merged`, when they approved none or canceled the card: fix what it names and run it again |

If something fails that isn't on this list, stop and tell the human what happened. Don't work around it.
