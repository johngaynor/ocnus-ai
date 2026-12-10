---
name: sdlc-breakdown
description: Decide whether a planned Linear card is one piece or several, by cutting it into thin end-to-end slices (elephant carpaccio) where it can be cut, then, once the card is approved, creating each slice as a sub-issue. Use this after plan on every card, and whenever asked to break down, slice or split a card, or to judge whether a card is too big for one pull request.
---

# Break down a card

Breakdown is the third step of the lifecycle. Define said what is wanted and plan said how. Breakdown decides whether the card is built as one piece or as several, and if several, what each piece is.

The method is elephant carpaccio: cut the work into slices so thin that each one is small, yet each still works end to end. The aim is the earliest usable slice, followed by slices that extend it. Useful comes before done.

Thin slices matter more when an agent is building. Each slice can be checked end to end as soon as it merges, a mistake stays inside one small pull request, and if the third slice never ships, the first two still work.

This skill has three parts. Proposing, and the approval, happen on every card: the human approves it, unless they have turned the breakdown approval off and you have no doubt to raise. Creating sub-issues happens only once a card that was sliced is approved. Recording the blockers, the other cards the card waits on and the cards that wait on it, happens once any card is approved.

## Before you write anything

1. Read the card with `ocnus linear read <card ID>`: the Specification and the Plan.
2. If either is missing, the earlier step hasn't run. Say so and stop.
3. If the card is itself a sub-issue, don't slice it again. Slices go one level deep. If it looks too big, say so when you ask the human to approve.
4. If the card already has a Breakdown section, don't write a second one. If the human has asked for it to be revised, revise it in place. Otherwise tell the human and ask whether they want it revised, and if they don't, go on to ask them to approve the card.

## Part 1: Propose

### First, is it already small?

Look at the plan's Changes. If the whole card is one agent, one sitting and one quick pull request, it stands as one piece, even if you could cut it further. Every slice costs the human a pull request to read and merge, so don't slice for its own sake.

### If it is too big, try to cut it

Cut along behaviour, using Done when as the map. Use the plan only to judge size and order.

A piece is a slice only if it passes all four checks:

1. **Vertical.** It carries one narrow piece of behaviour through every layer it needs. "The database part" and "the API part" are layers, not slices.
2. **Testable end to end.** Once it merges, there is something to click, read or call, and its own Done when can be checked without the later slices.
3. **Mergeable alone.** It is safe on main if nothing after it ever ships. Feature flags aren't available, so a slice has to be acceptable for users to see as it is.
4. **Small.** One agent, one sitting, one quick pull request.

Ways to make a slice thinner while keeping it end to end:

- One case before many.
- A fixed choice before a configurable one.
- Reading before writing.
- The main path before the rare ones.
- One kind of user before the others.

Permission and safety checks are not something to thin out. They go in the first slice that exposes the thing they protect, because a slice that ships an unprotected endpoint isn't mergeable alone.

Then check the set:

- **The first slice is the thinnest path that works.** Each later slice extends a slice it needs, or is independent.
- **Nothing is lost.** Every Done when item on the card is covered by a slice, whole or narrowed across more than one.
- **Nothing is added.** Slices divide the Specification. They don't grow it.
- **Each slice has its own Done when**, one to four outcomes written by the same rules as the card's.
- **Each slice needs only what it builds on.** It needs each slice before it whose work it can't be built or merged without, and no other: a slice that needs one it doesn't build on waits for it for nothing.

Two to five slices is usual. If you need more than six, the card is probably several cards. Propose what you have and say so when you ask the human to approve.

### If it can't be cut

Some work has no cut that passes the checks. A refactor may have nothing to click halfway through. A migration may have to land together. A first slice may not be acceptable for users to see without the rest.

Then the card stands as one piece, however large it is. Don't force a cut that fails a check. A horizontal slice is worse than a large card, because it merges something nobody can test. Say in one line why it can't be cut, and if it is large, say so when you ask the human to approve.

### Find the cards it depends on

A card often needs another card's work merged first, such as a command, a table or a screen that the other card makes. Linear records that as a blocker: a relation of the kind blocks, from the card that has to land first to the card that waits for it. `task start` goes by the blockers, and holds a card while a card that blocks it is not done; ocnus's watch starts the card once they all are. So find every such card now, for the card and for each slice. You record them once the card is approved, in part 3.

Look in two places:

- **This card.** Its description, Specification and Plan name the work it builds on, by card ID or by what that work makes. The `Blocked by:` lines of `ocnus linear read <card ID>` show the blockers it has already.
- **The open cards of the space's teams**, which `ocnus task ls <space> --json` lists under their statuses. Read each one whose title touches what this card changes or uses, with `ocnus linear read <ID>`.

A card is a dependency only when this card, or one of its slices, can't be built or merged until that card's work has merged. A card that is done already, one that is only related, and one that could land in either order are not. A dependency can be a slice of another card, a sub-issue of a card that was sliced: name that slice, by its own ID, not the card it was sliced from, since a card's slices merge one at a time and this card may need only the first.

Then look the other way, for cards already approved and not started that need this card first. They are the cards `ocnus task ls <space> --json` gives `"waits": true`. In a team with no map, those are the cards in a not-started status, Todo in Lab or Ready for Dev in PHY, which `task ls` lists under a status with `"type": "unstarted"`. In a team that maps a move with `ocnus linear moves`, a card's status does not tell: the team's map may keep an approved card in Backlog, and may put a card that is not approved yet in a not-started status. There `"waits": true` says that ocnus recorded the card's approval and not its start, so take every card that has it, in whatever status it is listed, and no card that lacks it. Each was written up without this card, which may not have existed then, so nothing holds it while this card is built. For each one whose work needs this card's, note what it waits on: this card when it is one piece, or the first of its slices whose work the other card needs. A card in Backlog is not approved yet, unless it has `"waits": true`: its own breakdown finds this card when it is written up. Where this skill says a card in Todo below, it means one of these cards, whatever its status is called.

### Write it to the card

Append a Breakdown section below the Plan. Leave it open, not collapsible, because it is what the human reads to approve the card. Change nothing above it.

Write it with this command, the section's body on stdin. The command adds the `## Breakdown` heading, leaves the section open, and reads the card back before it says it is done.

For one piece:

```
ocnus linear section <card ID> Breakdown <<'EOF'
One piece. <one line on why: already small, or why it can't be cut>

Blocked by: <ID and title of each other card it depends on>
EOF
```

For slices:

```
ocnus linear section <card ID> Breakdown <<'EOF'
1. **<slice name: a short phrase for the behaviour>**
   - [ ] <its Done when>
   - [ ] …
   - Needs: none, independent
   - Blocked by: <ID and title of each other card this slice depends on>
2. **<slice name>**
   - [ ] …
   - Needs: <the number of each slice before it that it needs, like 1, or 1, 2>
EOF
```

The `Needs:` line names the slices of this card that the slice needs merged first, by their numbers, as `Needs: 1, 2`, or says `none, independent` for a slice that needs no other slice of the card. A slice can need only slices before it. A slice that extends the one before it names that slice. A slice that only changes the same files as another, with none of its work to build on, doesn't need it: the two are built side by side, and the later pull request settles any conflict. Every slice has the line, the first slice too, which is always independent. Once the card is approved, `ocnus linear slices` records each slice as blocked by the slices it needs, and an independent slice by none.

The `Blocked by:` line names the other cards it depends on, from Find the cards it depends on above. Leave it out where there are none. A dependency of the whole card goes on each independent slice, whose `Needs:` line says `none, independent`, since each of them starts once the card is approved: a slice that needs another waits for it already. The slices on its `Needs:` line block it already, so don't name them there.

To change a Breakdown that is already on the card, run the same command with `--replace` after the section name.

Create nothing else in Linear yet. A proposal the human turns down should leave nothing behind to clean up.

### Ask the human to approve

Breakdown is the last step of the write-up phase, so it ends with the whole card approved: the Specification, the Plan and the Breakdown together. This happens on every card, sliced or not. The human approves it, unless they have turned the breakdown approval off.

First read the breakdown approval, with `ocnus approval --json`. Read it when you get to the approval, not before: the human may turn it on or off while the card is written up, and the setting as it is now is the one that counts. It prints one line, such as `{"file":"…/settings.json","approval":{"breakdown":true,"rebuild":true}}`.

- **`"breakdown": true`**: ask the human, as below. With nothing set, no setting in the file or no file, it is `true`.
- **`"breakdown": false`, and you have no doubt to raise**: don't ask. The setting approves the card, which starts it as the human's approval does. When the card is sliced, go on to part 2 and part 3, then hand off. When it is one piece, go on to part 3, then hand off. All are described below.
- **`"breakdown": false`, and you have a doubt to raise**: ask the human, as below, and put the doubt in the summary. A doubt is what this skill says to raise when you ask the human to approve: a sub-issue that looks too big to stay one piece, more than six slices, which makes the card look like several cards, a card that can't be cut and is large, or a card you can't tell whether to record as a blocker of this card, or as blocked by it.
- **The command fails, or prints anything else**, such as when the settings file is not valid settings or this machine's `ocnus` has no `approval` command: ask the human, as below, and say in the summary that the breakdown approval could not be read, and why, in the command's words.

The setting is for this approval alone. A question define or plan asked earlier in the write-up waited for the human's answer, and so does one this skill asks before it gets here, such as whether to revise a Breakdown the card already has.

When you ask, give them a summary they can answer from without opening Linear:

- The type.
- The Done when list.
- The approach, in a sentence or two.
- Whether it is one piece or several, and why. If several, the slice names in order, each with the slices it needs, by their numbers, or independent.
- The other cards it depends on, by ID and title, for the card or for each slice, and the cards in Todo that need it first, which it will be recorded as blocking. Say so when there are none.
- When the card has the `before build` label of the `Handover` group, as the read at the start showed, that approving it releases it for another machine to build, as Release the card for another machine says below, rather than starting it here.

Then ask them to approve or say what to change. Approving the card starts its build phase: once the approval is recorded, you run `task start` on it. Record the ask as a hand-off with this block, then end your message with the summary and, below it, the block the command printed:

```
ocnus task handoff <space> <card ID> <<'EOF'
step: breakdown
status: needs-human
question: Approve <card ID> as specified, planned and broken down, and start its build phase?
options: approve | change breakdown | change plan | change specification
EOF
```

A researched card can be sent back to research as well. Tell one by its log: in `ocnus task log <space> <card ID>`, its latest `new` row, the one this run started with, says `done, then research`, since its research step came before define. Ask it the same question with one more option:

```
ocnus task handoff <space> <card ID> <<'EOF'
step: breakdown
status: needs-human
question: Approve <card ID> as specified, planned and broken down, and start its build phase?
options: approve | change breakdown | change plan | change specification | change research
EOF
```

Ask any other card with the plain options above: research is chosen before a card's run starts, with `ocnus task new <space> <card ID> --research`, so a card that was not researched has no research to go back to.

When the card's team maps the written-up move with `ocnus linear moves`, recording this ask moves the card in Linear to the status the team's map names, where it waits for the answer, and below the block the command says what happened to the card. When it says the card was not moved, tell the human in your message, and why. The ask is recorded either way, so don't record it again.

Wait for their answer.

| The human says | Then |
|---|---|
| Change the breakdown | Revise the Breakdown section, with `--replace`, and ask again |
| Change the Specification or the Plan | Make the change by that section's own skill, `sdlc-define` or `sdlc-plan`, as a revision the human asked for. That skill ends with its own `done` block, whose `next` does not apply here: come back to this step and re-check every section below the one that changed, because a new Done when item can make the Plan and the Breakdown wrong. Ask again |
| Change the research, on a researched card | Send the card back to research, as they asked: run the `sdlc-research` skill again, as its Sent back from the approval section says. It looks into what they asked, writes the Research section again, asks them again which things to do, and hands off. The research task is still there, since ocnus throws it away only once the card is approved or closed. When it hands off `done` with `next: define`, run `sdlc-define`, then `sdlc-plan`, each rewriting its section in place, with `--replace`, from the new Approved list, without asking whether to revise. Then come back to this step: re-check the Breakdown against the new Plan, revise it with `--replace` where it has to change, and ask again. When it hands off `done` with `next: merged`, as when they approved none of the things, the card ends there, and this step with it |
| Change the research, on a card that was not researched | Tell them that research is chosen before a card's run starts, with `ocnus task new <space> <card ID> --research`, so this card has none to go back to, and ask again |
| Approve, and the card is one piece | The card is ready to build. Go on to part 3, then hand off, as described below |
| Approve, and the card is sliced | Go on to part 2, then part 3 |

Go by what they mean, not by the exact words: `approve`, `yes` or `go ahead` approves the card. An approval always starts the build phase: none holds it back. When they approve the card but want its start held back, in any words, such as not yet or I'll start it, tell them that approving starts it, and ask again: a card they want to hold stays unapproved, in Backlog, until they approve it. A card that another card blocks needs no holding back: `task start` holds it by itself until every card that blocks it, or the card it was sliced from, is done, and ocnus's watch starts it then. An approval by the setting, with the breakdown approval off, starts the card in the same way, and since no one was asked, there is no answer to record.

## Part 2: Create the sub-issues

Do this only when the card has been approved in this session, by the human or by the setting, and only when the breakdown has more than one slice.

1. **Make the slices**, all of them with one command. Give it the slices in order on stdin: for each, a line with its number and its name, as the Breakdown has it but without the `**`, and below it, indented, first a line `needs:` with what its `Needs:` line says, `none` for an independent slice or the numbers of the slices it needs, as `needs: 1, 2`, then one or two sentences saying what the slice delivers, and nothing else: its sections come next.

   ```
   ocnus linear slices <card ID> <<'EOF'
   1. <slice name>
      needs: none
      <what this slice delivers, in one or two sentences>
   2. <slice name>
      needs: <the numbers on its Needs: line, like 1, or 1, 2, or none>
      <…>
   EOF
   ```

   It makes each slice a sub-issue of the card, with the slice name as its title and the card's type, since slices don't get a type of their own, and marks it as blocked by each slice it needs, and an independent slice by none. The other cards a slice depends on are recorded in part 3. It refuses a slice with no `needs:` line, or one that needs itself, a later slice or a slice the list does not have, and makes nothing then. It reads back each one it makes, then prints a line for each slice, `Slice <n> of <total>: <sub-issue ID> <slice name>`, which gives you each sub-issue's ID, and says which slices block it, as `(made, blocked by <ID> and <ID>)`, or `(made, independent)`. A slice that a run before has made already, a sub-issue of the card with the slice's name as its title, is left as it is, and only the blockers it lacks are added. It names any other sub-issue the card has, and leaves it alone.
2. **Write each sub-issue's sections**, in order, in the same form as any card, each with its own command and the sub-issue's ID, in this order:
   - A Specification, with the parent's Why narrowed to this slice, and the slice's Done when: `ocnus linear section <sub-issue ID> Specification <<'EOF'`.
   - A Plan, with the approach in a sentence or two, only the files this slice touches, and the Tests lines for its Done when items: `ocnus linear section <sub-issue ID> Plan <<'EOF'`.
   - A Breakdown that reads `One piece. Slice <n> of <total>.`: `ocnus linear section <sub-issue ID> Breakdown <<'EOF'`.

A sub-issue has to stand alone. The build step will open it in a fresh session and see only that card, so anything it needs from the parent goes into it.

Then update the parent's Breakdown list so each slice name carries its sub-issue's ID, with `ocnus linear section <card ID> Breakdown --replace`. Keep each slice's `Needs:` and `Blocked by:` lines as they are. The parent is not built. It stays as the record of the whole.

Read the parent and each sub-issue back, then go on to part 3.

## Part 3: Record the blockers

Do this once the card is approved in this session, by the human or by the setting, whether it is one piece or sliced, and before you hand off: `task start` reads the blockers when it starts the card, so they have to be in Linear first. Record nothing before the approval: a proposal the human turns down should leave nothing behind to clean up.

1. **The cards this card depends on.** For the card, or each slice, that the Breakdown says other cards block, record them with one command: the card that waits first, then each card that blocks it.

   ```
   ocnus linear block <card ID> <blocker ID>...
   ```

   When the card is sliced, the card that waits is the slice, by the sub-issue ID `ocnus linear slices` printed for it. A dependency of the whole card goes on each independent slice, with a command for each, since each of them starts once the card is approved. A blocker that is a slice of another card is given by that slice's own ID, not by the card it was sliced from.
2. **The cards in Todo that need this one first.** For each, record this card as its blocker: the other card first, then this card, or the first of its slices that the other card needs.

   ```
   ocnus linear block <other card ID> <card ID or slice ID>
   ```

The command reads every card it is given before it records anything, then records each blocker the card does not have yet, as a relation of the kind blocks from the blocker to the card, and reads each one back. It skips a blocker the card has already, and removes none, so running it again with the same cards is safe. It prints a line for each blocker, `<card> is now blocked by <blocker>` or `<card> is blocked by <blocker> already`. It refuses a card given as its own blocker, and records nothing then.

When no other card blocks the card or any of its slices, and no card in Todo needs it first, there is nothing to record. Either way, hand off next.

## Hand off

Breakdown is finished when the card is approved, by the human or by the setting, its sub-issues exist if it was sliced, and its blockers are recorded.

Before you record the hand-off, read the card once more, with `ocnus linear read <card ID> --json`, for its label in the `Handover` group: its `handover` field, which `ocnus linear read <card ID>` shows as a `Handover:` line under `Labels:`. Read it now, not from an earlier read, since the human may have labelled the card while it was written up. Read the card itself, even when it is sliced: the label is on the card, not on its sub-issues.

- **`"handover": "before build"`**: the card is to be built on another machine. Record the hand-off below, then release the card, as Release the card for another machine says, in place of Start the build phase.
- **Any other value, or `null`**: record the hand-off below, then start the card, as Start the build phase says.
- **The read fails, or prints anything but the card**: you can't tell whether the card is to be released or started, so do neither until the human says which. Ask them, whoever approved the card:

```
ocnus task handoff <space> <card ID> <<'EOF'
step: breakdown
status: needs-human
summary: <card ID> is approved, but its labels could not be read from Linear: <why, in the command's words>. So I can't tell whether it has the before build label of the Handover group, which releases it for another machine in place of starting it here.
question: Release <card ID> for another machine to build, or start its build phase here?
options: release it for another machine | start it here
EOF
```

The question is breakdown's, asked before its hand-off, since only ocnus records a hand-off under `start`. When they answer, record the answer, as the handoff block section says, then record the hand-off below, and release the card or start it, as they said.

Then record the hand-off:

```
ocnus task handoff <space> <card ID> <<'EOF'
step: breakdown
status: done
next: start
summary: <that the card is approved, by the human or by the setting; whether it is one piece or sliced; if sliced, the sub-issues in order with their IDs, and which one is first; and each blocker you recorded, naming the card that waits and the card that blocks it, or that there was none to record>
flags: <anything that didn't go to plan, such as a blocking relation that couldn't be set>
EOF
```

Put your own words in place of each hint in angle brackets, and leave the `flags` line out when there is nothing to flag. When the card is to be released, end the summary with `It is released for another machine, as its before build label asks.`, or with `as the human said.` in place of `as its before build label asks.` when they said to release it.

When the setting approved the card, start the summary with `Approved by the setting, with the breakdown approval off, to start now.`, and end the block with the line `approved: setting`, so that `ocnus task log` shows that the setting approved the card, not the human:

```
ocnus task handoff <space> <card ID> <<'EOF'
step: breakdown
status: done
next: start
summary: Approved by the setting, with the breakdown approval off, to start now. <whether it is one piece or sliced; if sliced, the sub-issues in order with their IDs, and which one is first; and each blocker you recorded, naming the card that waits and the card that blocks it, or that there was none to record>
flags: <anything that didn't go to plan>
approved: setting
EOF
```

The human's approval never has that line: their answer is the approval. The command refuses the line while the breakdown approval is on, or while the settings file can't be read, and records nothing, since the human approves the card then. That can happen when the human turns the approval on after you read it. Then ask the human, as in Ask the human to approve above, and say in the summary that the command refused the setting's approval, and why, in its words.

Recording this hand-off moves the card in Linear to its team's first not-started status, Todo in Lab or Ready for Dev in PHY, and, when the card was sliced, each of its sub-issues too. A card whose team maps the approved move with `ocnus linear moves` goes to the status its team's map names instead, or stays where it is when the map says `leave`: each card goes by its own team's map. A card already further along, done or canceled stays where it is. Below the block, the command says what happened to each card. When it says a card was not moved, tell the human in your message which card was not moved, and why, such as no Linear key saved or a key without Write permission. They can move it in Linear, or run `ocnus linear move <card ID> approved` with the parent's ID once what stopped it is fixed. The hand-off is recorded either way, so don't record it again.

### Start the build phase

A card with the `before build` label of the `Handover` group is not started here: release it instead, as Release the card for another machine says below. Start is not a skill. It is the `ocnus task start` command, which makes the task's branch and worktrees, opens its tab in the space and starts an agent there for the build phase. It takes one card at a time: the card itself when it is one piece, or, when the card was sliced, each sub-issue whose `Needs:` line says `none, independent` and that is not already started, done or canceled, one at a time, in order, so that the slices that need no other slice of the card are built side by side, each in a task and a tab of its own. Don't start a slice whose `Needs:` line names other slices: ocnus's watch starts it once the slices it needs are done, as it starts any card that waits, or, with stacking on, once its slice below has passed its review step. If every independent sub-issue is started, done or canceled already, start nothing and tell the human so.

When the note below the hand-off says the card was not moved because no Linear key is saved, or because Linear rejected the key, `task start` can't read the card's type and title from Linear either. So the command carries them, whether you run it or give it. Take the type and title of each card it takes, the card itself or each sub-issue as above, from what this run read and made, and put them after its ID. A slice has the card's type, and its name as its title:

```
ocnus task start <space> <ID> --type <type> --title '<title>'
```

Put the title between single quotes as Linear has it, and write each `'` in it as `'\''`, so the command runs as pasted whatever the title holds: `Ada's export` is `--title 'Ada'\''s export'`. With any other note, or none, the command is the plain `ocnus task start <space> <ID>`.

Once `task start` has opened the build tab, it puts this write-up session away: once this session's turn has ended, it ends the Claude session with `/exit` and closes this tab, which archives the session in the Claude app's list. For a sliced card it does the same once a sub-issue is started, since this tab is named after the card the sub-issue was sliced from, and the start of each slice after it finds this session already waiting to be put away, and says so. It puts this session away in the same way when it holds the card: the card waits in Linear, and ocnus's watch opens its build tab once it starts it.

Whoever approved the card, the human or the setting, run that command yourself, once, after the hand-off above is recorded, or written in your message when it could not be recorded. For a sliced card, run it once for each sub-issue it takes, one after the other, with that sub-issue's ID, and go on to the next one whatever came of the one before. Then tell the human the tab it opened, or for a sliced card the tab each sub-issue's start opened, and pass on every `agent` and `note` line it printed: those say what still needs them, such as an agent it could not start, a repo Claude Code will ask about trusting, or a card it did not move in Linear. Its `write-up` line says this session is put away once this turn ends. So say everything in this turn and ask nothing after it: once the turn ends, this session is gone.

If it stops, don't run it again. Unless it held the card, this session stays open, since `task start` puts it away only once it has opened the build tab or held the card. For a sliced card, that is once it has opened the build tab of any sub-issue, or held one. Tell the human what it said, and what to do next. For a sliced card, tell them what came of each sub-issue you started: the tab of each one that started, and for each one that stopped, what the row below for how it stopped says, with that sub-issue's ID. A sub-issue it held, such as one that a card on its `Blocked by:` line blocks, waits in Todo for the cards it named while the others are built, and ocnus's watch starts it once they are done:

| It stopped | Then tell the human |
|---|---|
| It held the card: it says `<ID> is held`, and names each card that blocks it, or the card it was sliced from, and is not done yet | That the card is approved and waits for those cards in Todo, with nothing made for it, and that ocnus's watch starts it once they are done: its build tab opens then, with no one running anything. When its last line says the chain is off, that the watch will not start it: to run `ocnus task start <space> <ID>` once they are done, from any terminal, or to turn the chain on with `ocnus chain on`. Its `write-up` line says this session is put away once this turn ends, so say all of it in this turn and ask nothing after it |
| Before it made the task, for any other reason: what it said has no `made the task at` | To run `ocnus task start <space> <ID>` once what it named is fixed |
| After it made the task: it says `made the task at <folder>` | That the task is made and a second `task start` would be refused, so to open that folder in the space, in Herdr, and run `ocnus task build <space> <ID>` there |

### Release the card for another machine

A card with the `before build` label of the `Handover` group is written up here and built on another machine, and so is a card the human said to release when its labels could not be read. Its approval releases it with the `ocnus task handover` command, in place of `task start`, whoever approved it, the human or the setting:

```
ocnus task handover <space> <card ID>
```

Run it yourself, once, after the hand-off above is recorded, with the card's own ID even when the card was sliced, and run no `task start` for the card or for any of its sub-issues. It releases the card with each of its open sub-issues, so that the machine that picks it up builds the whole card: it writes in Linear that this machine released them, with the card's whole hand-off log, and takes the `Machine` label off each. Once the release reads back, it takes the `before build` label off the card, since the label asked for this release, and leaves every other label on it. It then puts this write-up session away, once this session's turn has ended, as `task start` does: say everything in this turn and ask nothing after it.

Then tell the human that the card is released for another machine, and how to pick it up there, which its last line says: `ocnus task pickup <space> <card ID>`. Pass on every `note` line it printed too, such as a label it could not take off, which they take off in Linear.

If it stops, don't run it again, and this session stays open. Tell the human what it said, such as a sub-issue that stands in the way, and that once what it named is settled, they can run `ocnus task handover <space> <card ID>` to release the card, or `ocnus task start <space> <card ID>` to build it here instead, as Start the build phase says.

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
| `ocnus linear` says no Linear key is saved, that Linear rejected the key or that Linear answered with an error, or the command isn't there | Read the card, write the Breakdown, make the slices, write their sections and record the blockers with the Linear tools instead, in the same form: the Breakdown under the heading `## Breakdown`; each slice a sub-issue of the card, with the slice name as its title and the card's type, blocked by each slice its `Needs:` line names, and an independent slice by none; a sub-issue's Specification and Plan each between `>>> ## <name>` and a closing `>>>`; and each blocker a relation of the kind blocks, from the card that blocks to the card that waits. Make only the slices the card has no sub-issue for yet. A key with Read permission alone reads the card and gets the error only at a write: make that write and the rest with them then. Say so in `flags` |
| `ocnus linear` says it could not reach Linear | Run it once more. It checks the card before it writes, so it can't add the section twice. If it then says the card already has a Breakdown, the first try got through |
| `ocnus linear section` says the text above the section changed | Put it back from what you read at the start of this run, with the Linear tools, and tell the human |
| Making the slices stops partway | Don't start over. Run `ocnus linear slices` again with the same list: it finds the slices already made by their names, makes only the missing ones, and adds any blocker that is missing. Then write any section a sub-issue lacks: `ocnus linear section` refuses one that is there |
| `ocnus linear block` stops, or a blocking relation can't be set | When it says it could not reach Linear, run it again with the same cards: it skips the blockers already there. When it says no Linear key is saved, that Linear rejected the key or that Linear answered with an error, record the rest with the Linear tools, as in the row above. A blocker you still can't record goes in `flags`, naming the card that waits and the card that blocks it, and in your message too: `task start` does not hold a card for a blocker Linear doesn't have. The Breakdown still names it, so it isn't lost |
| The human's answer isn't a clear yes | Treat it as a change request. Ask what they want changed, then ask for approval again |
| The human says the card is done, as when other cards have built what it asks, or says to cancel it | Write nothing more on the card. When it is their answer to your question, record it first, as the handoff block section says. Then hand off as `done` with `next: merged`, with the line `closed: done` when they said the card is done, or `closed: canceled` when they said to cancel it, and a `summary` that says the human closed the card and why. Recording it ends the card there: ocnus moves it to Done in Linear, its team's first completed status, or for `closed: canceled` to its team's first canceled status, never to Done, shows it in `ocnus task log` as closed and puts this session away once your turn ends, so say everything in that turn and run nothing after it. When ocnus says the card was not moved, tell the human, with why: the card stays where it is until they move it |

If something fails that isn't on this list, stop and tell the human what happened. Don't work around it.

## Examples

**One piece.** The card "Export orders as CSV" has a plan that touches four files and delivers one behaviour.

```
ocnus linear section ABC-122 Breakdown <<'EOF'
One piece. Four files and one behaviour, small enough for a single pull request.
EOF
```

**Sliced.** The card "Order notes" asks that staff can add notes to an order, edit and delete them, and mark some as visible to the customer. The plan touches the database, the API, the staff app and the customer app. It checks who is staff by the roles that ABC-127, "Staff roles", adds: the first slice of another card, "Staff accounts", not merged yet. And ABC-135, "Notify the customer of a new note", is in Todo and needs the notes the customer sees, which slice 3 makes.

```
ocnus linear section ABC-130 Breakdown <<'EOF'
1. **Staff can add a note to an order**
   - [ ] On an order, a staff member can type a note and save it.
   - [ ] Saved notes show on the order, newest first, with the author and time.
   - [ ] Someone who is not staff can neither add nor see notes.
   - Needs: none, independent
   - Blocked by: ABC-127 Staff roles
2. **Staff can edit and delete their own notes**
   - [ ] A staff member can edit a note they wrote, and the note shows it was edited.
   - [ ] A staff member can delete a note they wrote, after confirming.
   - [ ] A staff member cannot edit or delete someone else's note.
   - Needs: 1
3. **A note can be shown to the customer**
   - [ ] A staff member can mark a note as visible to the customer.
   - [ ] The customer sees those notes, and only those, on their order page.
   - Needs: 1
EOF
```

Slices 2 and 3 each build on the notes slice 1 adds, and neither builds on the other, so each needs slice 1 alone. The summary the human approves from says so, names ABC-127 as slice 1's blocker, and ABC-135 as a card in Todo that slice 3 will block. Once the card is approved, part 2 makes the slices:

```
ocnus linear slices ABC-130 <<'EOF'
1. Staff can add a note to an order
   needs: none
   Staff can add notes to an order and see them on it.
2. Staff can edit and delete their own notes
   needs: 1
   Staff can change or remove the notes they wrote.
3. A note can be shown to the customer
   needs: 1
   Staff can mark a note as one the customer sees on their order page.
EOF
```

It makes them as ABC-131, ABC-132 and ABC-133, ABC-132 and ABC-133 each blocked by ABC-131. Then part 3 records both of the other cards:

```
ocnus linear block ABC-131 ABC-127
ocnus linear block ABC-135 ABC-133
```

**The wrong cut** for the same card:

```
1. Notes table and migration
2. Notes API
3. Notes in the staff app
```

Nothing can be clicked until the third piece merges, so the first two can't be tested by anyone, and a mistake in the first surfaces two pull requests later.
