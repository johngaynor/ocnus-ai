# Writing the card up: the approval

- **Breakdown records the cards a card waits on.**
  `sdlc-breakdown` looks for every other card that the card, or one of its slices, needs merged first: in the card's description, Specification and Plan, and among the open cards of the space's teams (`task ls`), a slice of another card too.
  The Breakdown names them under the slice they block, or below a card of one piece; one the whole card needs goes on its first slice.
  It also looks for cards already approved and not started, in Todo, that need this card's work first, and the summary you approve from names both kinds.
  A card of a team that maps a move may be approved and wait in another status than Todo, so breakdown takes each card `task ls --json` gives `"waits": true`, which for such a team says that ocnus recorded the card's approval and not its start (see [Setting up a machine: team moves](../../../guide/setting-up/team-moves.md)).
  Nothing is recorded before you approve.
  Once you do, before the approval is recorded and `task start` runs, it records each with `ocnus linear block` (see the table in [Writing the card up: the skills and Linear](the-skills-and-linear.md)): the card's own blockers on the card, or on the slice they block, and this card, or its first slice that the other card needs, as a blocker of each card in Todo that needs it.
  Since `task start` holds a card while a card that blocks it is not done, that keeps the work in the order it needs.
  `ocnus linear read` shows a card's blockers, and the cards it blocks.
- **Your approval moves the card.**
  Once you approve it, and its sub-issues exist when it was sliced, the agent records the approval, and recording it moves the card in Linear to its team's first not-started status (Todo in Lab, Ready for Dev in PHY), and each of its sub-issues with it, by its own team's statuses (see [Hand-offs](../hand-offs/overview.md)).
  A card already further along, done or canceled stays where it is.
  A team's map can name another status for its cards to go to once approved, or leave them where they are, each card by its own team's map, and can name a status for a card to wait for your approval in, which it moves to once the agent asks you to approve it (see [Setting up a machine: team moves](../../../guide/setting-up/team-moves.md)).
  When a card cannot be moved, the approval is still recorded, and the agent tells you which card, and why.
  With the breakdown approval off, an approval the setting gave, on a card the agent has no doubt about, moves the card the same way, and its summary says that the setting gave it.
- **Your approval starts the build phase.**
  The approval asks `approve`, `change breakdown`, `change plan` or `change specification`.
  Once you approve, the agent records the approval and runs `ocnus task start` itself (see [Tasks: `task start`](../../../guide/tasks/task-start.md)), and the task's new tab opens, in the Herdr app, or in herdr-core while the app is closed, as when you run it yourself.
  For a card that was sliced, it starts the first sub-issue that is not already started, done or canceled.
  No approval holds the build phase back: a card you want to hold, leave unapproved, and it stays in Backlog.
  A card that another card blocks needs no holding back, since `task start` holds it by itself, making nothing and leaving it in Todo, until every card that blocks it, or the card it was sliced from, is done; the agent tells you which cards it named, and ocnus's watch starts the card once they are (see [The chain](../the-chain.md)).
  The agent passes on what `task start` says still needs you, such as a repo Claude Code will ask about trusting.
  When `task start` stops, the agent does not run it again: it tells you what it said and what to run once that is fixed.
  A started task adds a `start` row under the card it started, which for a sliced card is the sub-issue, so it is in that sub-issue's log.
  With the breakdown approval off, the agent asks you nothing on a card it has no doubt about: the setting's approval starts the card as yours does, so it runs `task start` itself.
  A card it has a doubt about still waits for your answer.
- **The write-up session is put away once the build phase starts.**
  The approval itself closes nothing.
  Once `task start` has opened the build tab, the write-up agent's session ends when its turn does, and its tab closes (see [Tasks: `task close`](../../../guide/tasks/task-close.md)).
  So the agent passes on what `task start` said in the turn that ran it, and asks nothing after.
  When `task start` holds the card, the session is put away the same way, since the watch opens a new build tab once it starts the card.
  When `task start` stops, it stays open, and the agent says what to run next.
