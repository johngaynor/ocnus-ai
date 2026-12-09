---
name: sdlc-plan
description: Write the technical plan for a Linear card that already has a Specification by reading the card and the code, then appending a Plan (Approach, Changes, Tests) to the card. Use this after define and before breakdown, and whenever asked to plan a card, scope it technically or work out how to build it, even if the request only says "plan ABC-123" or "how would we build this one".
---

# Plan a card

Plan is the second step of the lifecycle. Define said what is wanted. Plan reads the code and says how it will be built: the approach, the files that change, and how each Done when item will be shown to be true.

Two readers depend on it. The human reads it to approve the card, so it has to be short and honest. The build step starts later in a fresh session with only the card, so the plan has to be exact enough to build from cold. A plan that says "update the orders module" helps neither of them.

Plan only reads. It writes no code and makes no branch or worktree. Whether the card is one piece or several is breakdown's job, which comes next.

## Before you write anything

1. Read the card with `ocnus linear read <card ID>`: the original description and the Specification.
2. If there is no Specification, define hasn't run. Say so and stop.
3. If the card already has a Plan section, don't write a second one. If the human has asked for it to be revised, revise it in place. A short Plan this session wrote with the `sdlc-quick` skill, before the card went on to the full write-up, is replaced the same way, with `--replace`, without asking. So is the short Plan of a quick card that its build step sent back for the full write-up: run `ocnus task log <space> <card ID>`, and when the row just before this run's start, the last `new` row, is `build` `done, then define`, the change outgrew the short Plan and the human had the card written up fully. That row's summary says what more the change needs, so plan for all of it. So is the Plan of a researched card that the human sent back to research at its approval, without asking: when this run's rows in `ocnus task log <space> <card ID>`, the rows after its last `new` row, show a `breakdown` row before the research step's last `done, then define`, rewrite it from the new Approved list, and `sdlc-breakdown` asks for approval again once the write-up is done. Otherwise tell the human and ask whether they want it revised, and if they don't, hand off as `done` without changing it.
4. If the card has a Research section, it was researched before it was written up: read the whole section, its Findings and Material too, since they often say where the change goes and what was tried. Plan the things under `### Approved` alone, as the Specification says them: a thing under `### Turned down` gets no line in Changes or Tests. Leave the Research section as it is.

## 1. Read the code

Start from the space's `SPACE.md` (the space's `CLAUDE.md` links to it). Its sections on what each repo owns tell you where this work belongs.

Then read until you could explain the change to someone who knows the codebase:

- **The guidance above the code you expect to touch.** Read the `CLAUDE.md`, `AGENTS.md` or `.ai/` files on the path down to those files. They hold conventions you can't infer from one file.
- **Where similar work already lives.** Find the closest existing feature and read it end to end. The best plan is usually "built like that one".
- **What you can reuse.** Look for shared helpers, components and test utilities before planning a new one.
- **How it is tested.** Find the tests for the closest feature, and note the level they work at and how they are set up. Read the cases in the file a new case would go in, so that you know what they check already.

The repo clones linked into the space are shared reference copies. Don't switch branches or edit anything in them. Fetch first, and if a clone isn't on an up-to-date base branch, read from the remote base branch with git instead of from the working files.

## 2. Write the Plan

It has three parts.

### Approach

A few sentences on how it will be built. Name the existing pattern it follows and where that pattern lives.

- If you chose between two real options, add one line on the one you rejected and why. It saves the human asking.
- If the work needs a new dependency, say so here. That is a decision the human should see.
- If the work needs more than one repo, say which and why.

### Changes

The files you expect to touch, grouped by app or package. Give each one a few words on what changes.

- Write each path from the repo root, starting with the repo's name, so the repo never needs stating separately.
- Mark new files as new.
- Include the unglamorous ones: migrations, config, seed data, docs.
- Name the helpers you will reuse.
- Check that every existing path you write is real. A path you guessed reads exactly like one you checked, and the build step will trust it.

This is a list of where and what, not code. Don't write the implementation.

### Tests

One line for each Done when item, in the same order, saying how it will be shown to be true.

- Prefer a test, and say what level it works at and which file it goes in.
- Where a test can't prove the item, say what will: a screenshot, or the output of a command.
- Every Done when item gets a line. An item with no line is an item nobody will check.
- For a fix, the first test reproduces the bug and fails before the change.
- For a change that shouldn't alter behaviour, name the existing tests that cover it. No new ones are needed.
- Cases that take the same path and differ only in an input, such as a step name, a command or a bad value, are one table-driven case with a row for each input, not a case for each. Where a case already takes that path, they are new rows of that case.
- Each new case says, after its file, what it checks that no case already in the repo checks. A case that would check nothing new is left out.

## 3. Stay inside the Specification

Plan never edits the Specification or the original description. They are what the human asked for, and the plan answers to them.

- **A Done when item can't be met as written.** The code may show that an item is impossible, contradicts how the product works, or costs far more than the card suggests. Ask the human before going any further, in a handoff block with `status: needs-human`. They may change the Specification. You may not.
- **A technical question.** Settle it from the code where you can. Ask the human only what the code can't answer, such as an upcoming change that affects the approach, or a choice between two workable options with different costs. Ask one question at a time, in a handoff block with `status: needs-human` and your recommendation first in `options`.
- **Something outside the Specification.** While reading you may find a nearby bug, a missing test or a refactor that would help. Leave it out of the plan and put it in `flags` when you hand off. Folding it in makes the card bigger than what they approved.

## 4. Write it to the card

- Append the Plan below the Specification as a collapsible section.
- Change nothing above it.
- Add nothing else: no repo line, no risk, no open questions.

Write it with this command, the section's body on stdin:

```
ocnus linear section <card ID> Plan <<'EOF'
**Approach:** …

**Changes:**
- `repo/path/to/file`: what changes
- `repo/path/to/new-file` (new): what it holds

**Tests:**
1. <Done when item, in a few words>: how it is shown
2. …
EOF
```

The command adds the heading and the folding, puts the Plan below what is on the card, and leaves everything above it as it is. To revise a Plan the human asked you to change, run it with `--replace` after the section name. It reads the card back before it says it is done: when it says it added the Plan, the write is checked, and you don't need to read the card again.

## 5. Hand off

When the Plan is on the card and you have read it back, record the hand-off. Plan is not finished until it is recorded:

```
ocnus task handoff <space> <card ID> <<'EOF'
step: plan
status: done
next: breakdown
summary: <the approach in one sentence, roughly how many files it touches and in which apps or repos, and whether it looks like one pull request's worth or more>
flags: <anything you found that sits outside the Specification>
EOF
```

Put your own words in place of each hint in angle brackets, and leave the `flags` line out when there is nothing to flag. Breakdown decides whether it is one pull request or more, but your read is useful.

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
| The Linear tools aren't available | Stop and say so. Show the finished section in the session so the work isn't lost. Don't save it somewhere else and report the step as done |
| `ocnus linear` says no Linear key is saved or that Linear rejected the key, or the command isn't there | Read the card and write the section with the Linear tools instead, in the same form, with the heading `>>> ## Plan` and a closing `>>>`. Say so in `flags` |
| `ocnus linear` says it could not reach Linear | Run it once more. It checks the card before it writes, so it can't add the section twice. If it then says the card already has a Plan, the first try got through |
| `ocnus linear section` says the text above the section changed | Put it back from what you read at the start of this run, with the Linear tools, and tell the human |
| The collapsed section shows as plain `>>>` text | Leave the content as it is and tell the human. Don't keep reformatting it |
| A repo named in the space's doc is missing, or the fetch fails | Tell the human, and ask whether to plan from what is on disk |
| You can't tell which repo the work belongs in | Ask the human. Don't guess paths |
| A path you were about to write doesn't exist | Find the real one, or mark the file as new. Never leave a path you haven't checked |
| The human says the card is done, as when other cards have built what it asks, or says to cancel it | Write nothing more on the card. When it is their answer to your question, record it first, as the handoff block section says. Then hand off as `done` with `next: merged`, with the line `closed: done` when they said the card is done, or `closed: canceled` when they said to cancel it, and a `summary` that says the human closed the card and why. Recording it ends the card there: ocnus moves it to Done in Linear, its team's first completed status, or for `closed: canceled` to its team's first canceled status, never to Done, shows it in `ocnus task log` as closed and puts this session away once your turn ends, so say everything in that turn and run nothing after it. When ocnus says the card was not moved, tell the human, with why: the card stays where it is until they move it |

If something fails that isn't on this list, stop and tell the human what happened. Don't work around it.

## Example

**The card's Specification**

```
**Why:** A manager can download the order list as a CSV, so they can analyse it in their own spreadsheet.

**Done when:**
- [ ] On the orders page, a manager sees a Download CSV button.
- [ ] The file has one row per order, with the order number, date, customer, status and total.
- [ ] The file covers the same filters and date range that are showing on screen.
- [ ] With no orders in range, the file has the header row and no others.
- [ ] Someone who is not a manager does not see the button and cannot fetch the file.
```

**Written to the card**

```
ocnus linear section ABC-122 Plan <<'EOF'
**Approach:** Add a CSV response to the existing orders list endpoint, and a button on the orders page that calls it with the filters currently applied. This follows the invoice export, which already streams a CSV the same way. A separate export endpoint was rejected because it would duplicate the list endpoint's filtering.

**Changes:**
- `shop/api/app/orders/routes.py`: accept `format=csv` on the list route, managers only
- `shop/api/app/orders/export.py` (new): turn the filtered query into CSV rows, reusing `csv_stream` from `shop/api/app/common/export.py`
- `shop/web/src/pages/orders/OrdersPage.tsx`: Download CSV button, shown to managers, passing the current filters
- `shop/web/src/api/orders.ts`: `downloadOrdersCsv(filters)`

**Tests:**
1. Button shows for a manager: component test in `OrdersPage.test.tsx`, the first there that renders the page as a manager
2. Columns, and one row per order: API test in `test_orders_export.py` (new), the first that reads a CSV body
3. Same filters and range as on screen: API test with a filtered request, which no case sends with `format=csv`, and a component test that the filters are passed, which no case checks of a download
4. Empty range gives the header only: API test in `test_orders_export.py`, the only one with no orders in range
5. A non-manager can't see or fetch it: component test that the button is hidden, and one table-driven API case in `test_orders_export.py` with a row for each role that is not manager, each fetching the file and getting a 403
EOF
```
