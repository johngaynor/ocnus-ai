---
name: sdlc-quick
description: Write a small Linear card up in one short step, the quick path, in place of define, plan and breakdown, by checking it against the five quick tests, setting its type, writing a short Specification and a short Plan, and asking the human once to approve it and start its build phase. Use this when `ocnus task new <space> <card> --quick` starts a card, or `ocnus task new` starts one that has the `quick` label of the `Flow` group, and whenever asked to take the quick path on a card or to write a small card up quickly, even if the request only says "quick ABC-123". A card that fails a quick test, or that the human wants in full, goes on to the full write-up in the same session, starting with sdlc-define.
---

# Write a card up on the quick path

A one- or two-line change goes through the same write-up phase as a large card: define, plan and breakdown, each in turn, then the approval. For so small a change, that takes longer than its build phase. The quick step is the write-up phase of a small card, in one step: it checks that the card is small enough, sets its type, writes a short Specification and a short Plan, in the form define and plan write them, and asks the human once to approve the card. Approving it starts the build phase, which runs on the short sections as on those of any approved card.

The human reads the short sections to approve the card, and the build step builds from them in a fresh session with only the card. So they have to be short, and still exact: a Specification a reviewer can check, and a Plan the build step can follow from cold.

## What this step never does

- **The card gets no Breakdown.** It is one piece, so neither slice it nor look for the cards it waits on: make no sub-issue, and record no blocker in Linear.
- **No setting approves a quick card.** The human approves every one. Whatever the breakdown approval says, ask them, as section 5 shows, and wait for their answer.
- **Change nothing in Linear but this card's type and its two sections**, written with the commands below. Leave the card's description, at the top, and every other card as they are.
- **Leave the card's Flow label as it is.** Never set, change or remove its label in the `Flow` group, also when the card goes on to the full write-up: the label is the path the human chose, and a card that fails a quick test keeps it. `ocnus linear type` keeps it too, as it keeps every label but the card's type.
- **Write no code.** Make no branch, worktree or task of your own: `ocnus task start` makes the task once the card is approved.

## Before you write anything

1. Get the card. If you weren't given a card ID, ask for one.
2. Read the card with `ocnus linear read <card ID>`: title, description, labels and comments.
3. If the card is typed `research`, it asks a question instead of a change, and has no write-up: do as the row for it in If something goes wrong says.
4. If the card has a Specification, a Plan or a Breakdown already, it was written up before, and the quick path is for a card that has none: do as the row for it in If something goes wrong says.
5. Read the space's `SPACE.md` (the space's `CLAUDE.md` links to it), to know the space's repos and what each one owns. Then read the code only as far as the quick tests and the Plan need: the file the change is in, the guidance above it, such as the repo's `CLAUDE.md`, and the tests that cover it.

## 1. Apply the quick tests

A card comes to the quick step only by the path the human chose before its run started: its `quick` label in the `Flow` group, or `ocnus task new --quick`. No step hands a card on to it. A card takes the quick path only when it passes all five quick tests:

1. **One repo.** The change is in one of the space's repos.
2. **Nothing new.** It adds no command, setting or schema.
3. **Two items at most.** One or two Done when items say what is wanted.
4. **One sentence.** The change can be said in one sentence.
5. **Tested already.** The repo's existing tests cover it, or one new test case does.

When you can't tell whether a test passes, it fails: the full write-up is the safe side.

A card that passes all five goes on to section 2. A card that fails one gets the full write-up: change nothing on the card, and hand off with `next: define`, saying which test it fails and why. Name the first it fails, in the order above:

```
ocnus task handoff <space> <card ID> <<'EOF'
step: quick
status: done
next: define
summary: <card ID> fails the quick test <the test, in a few words>: <why>. It gets the full write-up.
EOF
```

Then go straight on with the full write-up in this session, as `ocnus task new` without `--quick` gives it: the `sdlc-define` skill, then `sdlc-plan` and `sdlc-breakdown`, as their hand-offs say. From there each skill's own rules hold, the breakdown approval's among them.

## 2. Set the type

Set the type by the rules of the `sdlc-define` skill's Set the type: `feat` for a change that adds behaviour a user, admin or agent can use, `fix` for one that corrects behaviour that was broken, and `chore` for anything else, such as docs, tests or tooling. If two could fit, take the first that does, in this order: `fix`, `feat`, `chore`. Work it out from the title and description even when the card carries a type label already.

```
ocnus linear type <card ID> <type>
```

It takes any other type off the card and keeps its other labels. The type is a label only: don't write it into the card's text.

## 3. Write the Specification

A short Specification: one line of Why and one or two Done when items, by the rules of the `sdlc-define` skill's Write the Specification.

- **Why** is one line, read as define's table says for the card's type: a story for `feat`, what is broken and who it affects for `fix`, what is awkward and why now for `chore`.
- **Each Done when item** is an outcome a reviewer can check alone, which can pass or fail. A fix's items include "A test fails before the fix and passes after." A change that shouldn't alter behaviour includes "Existing tests pass without being changed."
- Leave Out of scope out.

Leave the original description exactly as it is, at the top. Write the section below it with this command, its body on stdin:

```
ocnus linear section <card ID> Specification <<'EOF'
**Why:** …

**Done when:**
- [ ] …
EOF
```

The command adds the heading and the folding, puts the section below the description, and reads the card back before it says it is done.

## 4. Write the Plan

A short Plan, by the rules of the `sdlc-plan` skill's Write the Plan: the approach in one sentence, one Changes line and one Tests line.

- **The Changes line** names the one file the change is in, from the repo's root and starting with the repo's name, and says what changes there. Check that the path is real: the build step trusts it.
- **The Tests line** says how each Done when item is shown: the existing test that covers the change, or the one new test case, with the file it goes in.

```
ocnus linear section <card ID> Plan <<'EOF'
**Approach:** …

**Changes:**
- `repo/path/to/file`: what changes

**Tests:**
1. <the Done when items, in a few words>: how they are shown
EOF
```

The command puts the Plan below the Specification and reads the card back before it says it is done.

If writing the Plan shows that the card fails a quick test after all, such as a change that needs a second file, a second repo or a new setting, hand off with `next: define` as section 1 says, naming the test.

## 5. Ask the human once

Always ask, once the two sections are on the card. The breakdown approval does not count here: no setting approves a quick card. Give the human what they approve from, without opening Linear: the type, the Specification and the Plan, as they are on the card. Then record the ask, and end your message with the sections and, below them, the block the command printed:

```
ocnus task handoff <space> <card ID> <<'EOF'
step: quick
status: needs-human
summary: <the type, and the change in one sentence>
question: Approve <card ID> on the quick path, and start its build phase?
options: approve and start | take the full write-up instead | change something
EOF
```

When the card's team maps the written-up move with `ocnus linear moves`, recording this ask moves the card in Linear to the status the team's map names, where it waits for the answer, and below the block the command says what happened to the card. When it says the card was not moved, tell the human in your message, and why. The ask is recorded either way, so don't record it again.

Wait for their answer, and record it first, as the handoff block section says. Then:

| The human says | Then |
|---|---|
| Approve and start | The card is approved. Hand off with `next: start`, as section 6 shows, then start the build phase |
| Take the full write-up instead | Hand off with `next: define`, as section 6 shows, then go on with the full write-up |
| Change something | Make the change: write the section it touches again in its place, with `--replace` after the section's name, and set the type again with `ocnus linear type` when it changes. Then apply the quick tests again. When the changed card still passes all five, ask again, the same way. When it fails one, hand off with `next: define`, as section 1 says, naming the test, and go on with the full write-up |

Go by what they mean, not by the exact words: `approve`, `yes` or `go ahead` approves the card. An approval always starts the build phase. When they approve the card but want its start held back, in any words, tell them that approving starts it, and ask again: a card they want to hold stays unapproved, in Backlog, until they approve it.

## 6. Hand off

The quick step is finished when the human has approved the card, or when the card goes on to the full write-up. Then record the hand-off.

When the human approved it:

```
ocnus task handoff <space> <card ID> <<'EOF'
step: quick
status: done
next: start
summary: Approved by the human on the quick path. <the type, and the change in one sentence>
EOF
```

The command records it only right after the human's answer to the question in section 5, recorded as `quick answered`, and refuses it otherwise, recording nothing. Recording it moves the card in Linear to its team's first not-started status, Todo in Lab or Ready for Dev in PHY, as the approval at breakdown does. A card whose team maps the approved move with `ocnus linear moves` goes to the status its team's map names instead, or stays where it is when the map says `leave`. A card already further along, done or canceled stays where it is. Below the block, the command says what happened to the card. When it says the card was not moved, tell the human in your message, and why, such as no Linear key saved or a key without Write permission: they can move it in Linear, or run `ocnus linear move <card ID> approved` once what stopped it is fixed. The hand-off is recorded either way, so don't record it again.

When the human took the full write-up instead:

```
ocnus task handoff <space> <card ID> <<'EOF'
step: quick
status: done
next: define
summary: The human took the full write-up instead of the quick path.
EOF
```

Then go straight on with the full write-up in this session, as section 1 says. `sdlc-define` and `sdlc-plan` write their sections in place of the short ones this session wrote, without asking, since the full write-up replaces them.

### Start the build phase

Start is not a skill. It is the `ocnus task start` command, which makes the task's branch and worktrees, opens its tab in the space and starts an agent there for the build phase.

When the note below the hand-off says the card was not moved because no Linear key is saved, or because Linear rejected the key, `task start` can't read the card's type and title from Linear either. So the command carries them, whether you run it or give it. Take the type you set and the card's title from what this run read and wrote, and put them after the ID:

```
ocnus task start <space> <card ID> --type <type> --title '<title>'
```

Put the title between single quotes as Linear has it, and write each `'` in it as `'\''`, so the command runs as pasted whatever the title holds: `Ada's export` is `--title 'Ada'\''s export'`. With any other note, or none, the command is the plain `ocnus task start <space> <card ID>`.

Run it yourself, once, after the hand-off above is recorded, or written in your message when it could not be recorded. Then tell the human the tab it opened, and pass on every `agent` and `note` line it printed: those say what still needs them, such as an agent it could not start, a repo Claude Code will ask about trusting, or a card it did not move in Linear. Once `task start` has opened the build tab, it puts this write-up session away: once this session's turn has ended, it ends the Claude session with `/exit` and closes this tab. Its `write-up` line says so. So say everything in this turn and ask nothing after it: once the turn ends, this session is gone.

If it stops, don't run it again. Unless it held the card, this session stays open. Tell the human what it said, and what to do next:

| It stopped | Then tell the human |
|---|---|
| It held the card: it says `<card ID> is held`, and names each card that blocks it, or the card it was sliced from, and is not done yet | That the card is approved and waits for those cards in Todo, with nothing made for it, and that ocnus's watch starts it once they are done. When its last line says the chain is off, that the watch will not start it: to run `ocnus task start <space> <card ID>` once they are done, or to turn the chain on with `ocnus chain on`. Its `write-up` line says this session is put away once this turn ends, so say all of it in this turn and ask nothing after it |
| Before it made the task, for any other reason: what it said has no `made the task at` | To run `ocnus task start <space> <card ID>` once what it named is fixed |
| After it made the task: it says `made the task at <folder>` | That the task is made and a second `task start` would be refused, so to open that folder in the space, in Herdr, and run `ocnus task build <space> <card ID>` there |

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
| The Linear tools aren't available | Stop and say so. Show the finished sections in the session so the work isn't lost. Don't save them somewhere else and report the step as done |
| `ocnus linear` says no Linear key is saved or that Linear rejected the key, or the command isn't there | Read the card, set the type and write the two sections with the Linear tools instead, in the same form, below the description: the Specification between `>>> ## Specification` and a closing `>>>`, then the Plan between `>>> ## Plan` and a closing `>>>`. Say so in `flags` when you hand off |
| `ocnus linear section` says Linear answered with an error, as it does for a key with Read permission alone | Write just that section, and the one after it, with the Linear tools, in the same form. Say so in `flags` when you hand off |
| `ocnus linear` says it could not reach Linear | Run it once more. It checks the card before it writes, so it can't add a section twice. If it then says the card already has the section, the first try got through |
| `ocnus linear section` says the text above the section changed | Put it back from what you read at the start of this run, with the Linear tools, and tell the human |
| The collapsed section shows as plain `>>>` text | Leave the content as it is and tell the human. Don't keep reformatting it |
| `ocnus linear type` says the label it needs doesn't exist | Don't create it. Write the two sections, and tell the human which label is missing when you ask them: `ocnus task start` names the branch from the type |
| The card is typed `research` | Change nothing, its type included, and hand off as `failed`. A research card asks a question, which the `sdlc-research` skill answers, and has no write-up, so it takes no quick path. Say in `reason` to close this tab and start the card again with `ocnus task new <space> <card ID>`, without `--quick`: once a quick step has run, `task new` sets the card's `quick` label aside until the card's task starts, so it starts the research agent |
| The card has a Specification, a Plan or a Breakdown already | Change nothing, and hand off as `failed`. Say in `reason` to close this tab and start the card again with `ocnus task new <space> <card ID>`, without `--quick`: once a quick step has run, `task new` sets the card's `quick` label aside until the card's task starts, so it gives the full write-up, which asks before it revises a section that is there |
| `ocnus task handoff` refuses the approval, `next: start` | The human's answer was not recorded right before it. Record their answer as the handoff block section says, then the approval again. When they have not approved the card, ask them, as section 5 says |
| The human's answer isn't a clear yes | Treat it as a change request. Ask what they want changed, then ask for approval again |

If something fails that isn't on this list, stop and tell the human what happened. Don't work around it.

## Example

**The card arrives as**

> **Say "No orders yet" on the empty orders page**
> With no orders, the orders page says "No order found", which new customers take for an error.

It passes the five quick tests: one file in `web`, nothing new, two Done when items, one sentence, and one new test case.

**Type:** `fix`, set as the label with `ocnus linear type ABC-140 fix`.

**Written to the card**

```
ocnus linear section ABC-140 Specification <<'EOF'
**Why:** A customer with no orders sees "No order found" on the orders page, which reads as an error, where they expect to be told they have none yet.

**Done when:**
- [ ] With no orders, the orders page says "No orders yet".
- [ ] A test fails before the fix and passes after.
EOF
```

```
ocnus linear section ABC-140 Plan <<'EOF'
**Approach:** Change the text of the orders page's empty state.

**Changes:**
- `shop/web/src/orders/OrdersPage.tsx`: the empty state says "No orders yet"

**Tests:**
1. The empty page's text, and a test that fails before: a case in `shop/web/src/orders/OrdersPage.test.tsx` that renders the page with no orders and finds "No orders yet", which fails before the change
EOF
```

Notice what isn't there: no Out of scope, no second file, and no third section. The human approves from these two, and the build phase runs on them.
