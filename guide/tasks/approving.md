# Tasks: the approval

- **Breakdown records the cards a card waits on.**
  `sdlc-breakdown` looks for every other card that the card, or one of its slices, needs merged first: in the card's description, Specification and Plan, and among the open cards of the space's teams (`task ls`), a slice of another card too.
  The Breakdown names them under the slice they block, or below a card of one piece; one the whole card needs goes on each slice that needs no other slice of the card, since those start at once.
  It also looks for cards already approved and not started, in Todo, that need this card's work first, and the summary you approve from names both kinds.
  A card of a team that maps a move may be approved and wait in another status than Todo, so breakdown takes each card `task ls --json` gives `"waits": true`, which for such a team says that ocnus recorded the card's approval and not its start (see [Setting up a machine: team moves](../setting-up/team-moves.md)).
  Nothing is recorded before you approve.
  Once you do, before the approval is recorded and `task start` runs, it records each with `ocnus linear block` (see the table in [Tasks: the skills and Linear](the-skills-and-linear.md)): the card's own blockers on the card, or on the slice they block, and this card, or its first slice that the other card needs, as a blocker of each card in Todo that needs it.
  Since `task start` holds a card while a card that blocks it is not done, that keeps the work in the order it needs.
  `ocnus linear read` shows a card's blockers, and the cards it blocks, each with its status.
- **Your approval moves the card.**
  Once you approve it, and its sub-issues exist when it was sliced, the agent records the approval, and recording it moves the card in Linear to its team's first not-started status (Todo in Lab, Ready for Dev in PHY), and each of its sub-issues with it, by its own team's statuses (see [Hand-offs](../../herdr/guide/hand-offs/overview.md)).
  A card already further along, done or canceled stays where it is.
  A team's map can name another status for its cards to go to once approved, or leave them where they are, each card by its own team's map, and can name a status for a card to wait for your approval in, which it moves to once the agent asks you to approve it (see [Setting up a machine: team moves](../setting-up/team-moves.md)).
  When a card cannot be moved, the approval is still recorded, and the agent tells you which card, and why.
  `task log` shows that too, under the approval's row.
- **Your approval starts the build phase.**
  The approval asks `approve`, `change breakdown`, `change plan` or `change specification`.
  A researched card's approval also asks `change research`, which sends the card back to its research step, and no other card's does (see [Tasks: research before the write-up](research-cards.md)).
  Once you approve, the agent records the approval and runs `ocnus task start` itself (see [Tasks: `task start`](task-start.md)), and the task's new tab opens, in the Herdr app, or in herdr-core while the app is closed, as when you run it yourself.
  For a card that was sliced, it starts each sub-issue that needs no other slice of the card and is not already started, done or canceled, each in a task and a tab of its own, so that they are built side by side.
  A slice that needs another waits for it, and ocnus's watch starts it once the slices it needs are done (see [Tasks: the chain](the-chain.md)).
  No approval holds the build phase back: a card you want to hold, leave unapproved, and it stays in Backlog.
  A card that another card blocks needs no holding back, since `task start` holds it by itself, making nothing and leaving it in Todo, until every card that blocks it, or the card it was sliced from, is done; the agent tells you which cards it named, and ocnus's watch starts the card once they are (see [Tasks: the chain](the-chain.md)).
  The agent passes on what `task start` says still needs you, such as a repo Claude Code will ask about trusting.
  When `task start` stops, the agent does not run it again: it tells you what it said and what to run once that is fixed.
  A started task adds a `start` row under the card it started, which for a sliced card is the sub-issue, so it is in that sub-issue's log.
- **A card with the `before build` label of the `Handover` group is released for another machine instead.**
  At the approval, the agent reads the card's labels again, and for such a card runs `ocnus task handover` in place of `task start`, with the card's own ID, which releases the card with its open sub-issues and takes the label off it, so that another machine picks it up and builds it (see [Tasks: the Handover label](handover-label.md)).
  When the labels cannot be read then, the agent asks you whether to release the card or to start it here, and starts nothing until you say.
- **The write-up session is put away once the build phase starts.**
  The approval itself closes nothing.
  Once `task start` has opened the build tab, the write-up agent's session ends when its turn does, and its tab closes (see [Tasks: `task close`](task-close.md)).
  So the agent passes on what `task start` said in the turn that ran it, and asks nothing after.
  When `task start` holds the card, the session is put away the same way, since the watch opens a new build tab once it starts the card.
  When `task start` stops, it stays open, and the agent says what to run next.
- **With the breakdown approval off, the setting can approve in your place.**
  On a card the agent has no doubt about, it gives the approval this page describes: the blockers are recorded, the card moves, and the build phase starts, with no question asked.
  [Setting up a machine: the breakdown approval](../setting-up/breakdown-approval.md) says what the setting is, when it is read, how its approval is told from yours, and which cards still wait for you.
  The summary you approve such a card from names the doubt that kept it waiting.
- **A quick card is approved by you alone**, at the quick step: one started with `task new --quick`, or one with the `quick` label of the `Flow` group (see [Tasks: quick cards](quick-cards.md)).
  Your `approve and start` moves the card in Linear and runs `task start`, as an approval at breakdown does.
