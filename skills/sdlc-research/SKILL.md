---
name: sdlc-research
description: Answer the question a Linear card typed research asks, by reading the space's repos, running code such as tests in the worktrees of the card's task, and searching the web, then writing on the card the Question, what would count as an answer, the Findings and the Notes they rest on, and asking the human once whether to close the card or look further. Use this when `ocnus task new` starts a research card, and whenever asked to research, investigate or answer a research card, even if the request only says "research ABC-123". It runs code only in the card's task, which is thrown away once the card is closed, changes none of the space's own checkouts, commits and pushes nothing, and opens no pull request.
---

# Research a card

A research card asks a question instead of asking for a change: how something works, why something happens, or which way to go. The research step is its one step, and it takes the write-up phase's place. There is no define, plan or breakdown, no build phase and no pull request. The step reads the space's repos and the web, runs code where reading would not settle it, in a task `ocnus task new` made for the card, writes what it found on the card, and asks the human once whether that answers their question. Once they close the card, it is Done in Linear, its task is thrown away and its tab closes.

The human reads the card, not the session. So everything they need goes on the card: the question as you took it, what would count as an answer, the answer, and the material it rests on. Write it so that someone who never saw this session can check each claim from the card alone.

## What this step never does

- **Run code only in the card's task.** `ocnus task new` made it for this card, from each repo's latest default branch: a worktree of each of the space's repos, detached there, so that it is on no branch. Run tests, scripts and builds in those worktrees, and install what they need into the worktree, the way the repo's docs say, such as its dependencies. Never run code in a repo's own checkout, the folder the space's links lead to, and install nothing on the machine itself, such as with `brew` or a global `npm install`.
- **Change nothing in the space but the task.** Your profile has no Edit or Write tool: edit no file yourself, and change no repo's own checkout. What your runs write, such as a test's output or a build, stays in the task's worktrees, and goes with them when the task is thrown away. Run no git command that changes a repo rather than the worktree it runs in, such as `git fetch`, `git pull` or `git stash`, and leave each worktree on no branch, so that the task is thrown away whole.
- **Commit nothing. Push nothing and open no pull request.** Make no branch, worktree or task of your own, and don't run `ocnus task start`.
- **Change nothing in Linear but this card's three sections**, written with the commands below. Make no card, and leave the card's description and type, and every other card, as they are.

## Before you start

1. Get the card. If you weren't given a card ID, ask for one.
2. Read the card with `ocnus linear read <card ID>`: its title, description, labels and comments, and any Question, Findings and Notes already on it.
3. If the card is not typed `research`, this skill is not for it. Change nothing, and hand off as `failed`, saying so: `ocnus task new` writes up a card of any other type.
4. If the card has a Question already, an earlier session began on it. Read its Findings and Notes too: go on from them, and write each section again in its place, with `--replace`, as section 5 shows.
5. Read the space's `SPACE.md`, or its `PROJECT.md` on a machine set up before (the space's `CLAUDE.md` links to whichever it has), to know the space's repos and what each one owns. Read and run each repo in its worktree in the card's task, the folder you start in: with one repo it is that repo's worktree, and with several, it holds a worktree of each, named after the repo.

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
- **Running code.** When reading would not settle it, run what would, in the task's worktrees: a test, a script or a build, such as a test that fails to show a bug. Install what it needs first, as the first rule says, and keep each command and what it printed for the Notes.
- **The web.** Search with WebSearch, and read what it finds with WebFetch. Prefer the primary source, such as a library's or a tool's own docs, its source code, a standard or a changelog, to a post about it, and note when each was written, since what it says may have changed since.
- **Linear.** A related card, read with `ocnus linear read <card ID>`.

For each thing you rely on, keep where it is, as a path and line, a command and what it printed, or a link, and what it says there. That is the Notes.

Stop when you can answer, or when what is left to try would not change the answer. A question that reading, searching and running code in the task can't answer gets no answer: the Findings say so, with what you tried, and what would answer it.

## 3. Write the Findings

The Findings open with the answer, in a sentence or two, so that the human can stop reading there. Then say what it rests on, briefly, each point pointing at its material in the Notes, and anything that would change it, such as the other reading of the question. When no answer was found, say so first, then what you tried and what would answer it.

The Findings are left open on the card, because the human reads them to decide whether to close it. So no line in them can start a heading of their own level: make a heading in them a `###` one.

```
ocnus linear section <card ID> Findings <<'EOF'
**Answer:** …

…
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

Always stop once, with a `needs-human` hand-off, once the Findings and the Notes are on the card, even when the answer looks complete: only the human can say whether it answers their question. Put the answer, in a sentence, in `summary`:

```
ocnus task handoff <space> <card ID> <<'EOF'
step: research
status: needs-human
summary: <the answer in a sentence, or that none was found>
question: Do the Findings on <card ID> answer your question, so that I close the card, or should I look further?
options: close it | look further
EOF
```

When they answer, record their answer first, as the handoff block section says. Then:

- **They close it.** Hand off as `done`, as section 6 shows.
- **They ask you to look further**, at something they name or in general. Look into it as section 2 says, then write each section that changed again in its place, with `--replace` after the section's name, as in:

  ```
  ocnus linear section <card ID> Findings --replace <<'EOF'
  **Answer:** …
  EOF
  ```

  Then ask again, the same way. There can be any number of rounds, and each one ends with the question.
- **They say to stop without closing it.** Hand off as `failed`, with what they said in `reason`, and leave the card as it is.

## 6. Close the card

Once the human has closed it, record the hand-off. The step is not finished until it is recorded:

```
ocnus task handoff <space> <card ID> <<'EOF'
step: research
status: done
next: merged
summary: <the answer in a sentence, and how many rounds it took>
EOF
```

`merged` is where a card ends. A research card merged nothing, so `ocnus task log` shows its end as closed. Recording it moves the card to Done in Linear, its team's first completed status, and puts this session away once your turn ends: the agent ends, the card's task is thrown away, with whatever your runs left in it, and its tab closes. So say what you have to say in the same turn, ask nothing after it, and run nothing more. When ocnus says the card could not be moved, tell the human, with why: the card stays where it is until they move it.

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
| `ocnus linear` says no Linear key is saved or that Linear rejected the key, or the command isn't there | Read the card, and write each section with the Linear tools instead, in the same form, below the description: the Question and the Notes each between `>>> ## Question` or `>>> ## Notes` and a closing `>>>`, and the Findings open, under `## Findings`. Say so in `flags`. ocnus cannot move the card to Done then, so tell the human to move it |
| `ocnus linear section` says Linear answered with an error, as it does for a key with Read permission alone | Write just that section, and the ones after it, with the Linear tools, in the same form. Say so in `flags` |
| `ocnus linear` says it could not reach Linear | Run it once more. It reads the card before it writes, so it can't add a section twice. If it then says the card already has the section, the first try got through |
| `ocnus linear section` says the text above the section changed | Put it back from what you read at the start of this run, with the Linear tools, and tell the human |
| `ocnus linear section` refuses the Findings for a line that starts a heading | Make it a `###` heading, and write the Findings again |
| The collapsed section shows as plain `>>>` text | Leave the content as it is and tell the human. Don't keep reformatting it |
| A page can't be fetched, or a search finds nothing | Try another source, and put what failed in the Notes |
| A run needs what its repo's docs don't say how to install, or what you may not install or start, such as a tool on the machine itself or a database | Don't install or start it. Say in the Findings what you would run, what it needs and why, and ask the human as section 5 says |
| `ocnus task handoff` refuses the `done` block | A research card's `done` block takes `next: merged` alone: fix what it names and run it again |

If something fails that isn't on this list, stop and tell the human what happened. Don't work around it.
