# Tasks: the approval

Before it asks you to approve, breakdown looks for the cards this one waits on: every other card that the card, or one of its slices, needs merged first, a slice of another card too, and any card already approved and in Todo that needs this one first.
The Breakdown and the summary you approve from name them.
Nothing is recorded before you approve.
Once you do, the agent records them in Linear with `ocnus linear block`, before `task start` runs: each blocker on the card, or on the slice it blocks, and this card as a blocker of each card in Todo that needs it, so that one is not started first.
A card of a team that maps a move may be approved and waiting in another status than Todo, wherever its team's map has put it, and breakdown finds it all the same, by the approval ocnus recorded of it (see [Setting up a machine: team moves](../setting-up/team-moves.md)).
`ocnus linear read <card>` shows the cards that block a card and the cards it blocks, each with its status.

Recording your approval moves the card in Linear to its team's first not-started status (Todo in Lab), and each of its sub-issues with it.
A team can choose another status for its cards to go to then, or have them stay where they are, and each card goes by its own team's map; it can also choose a status for a card to wait for your approval in, which the card moves to once the agent asks you to approve it (see [Setting up a machine: team moves](../setting-up/team-moves.md)).
When a card cannot be moved, the approval is still recorded, and the agent tells you which card, and why.
`task log` shows that too, under the approval's row.
Then the agent starts the build phase with `task start`.
The approval itself closes nothing: the write-up session stays open until `task start` has opened the build tab, which then puts it away (see [Tasks: `task close`](task-close.md)).

With the breakdown approval off (`ocnus approval --breakdown off`, see [Setting up a machine: the breakdown approval](../setting-up/breakdown-approval.md)), the agent does not ask you to approve a card it has no doubt about: the setting approves it.
It writes the Breakdown, makes the sub-issues when the card is sliced, records the approval, which moves the card as yours does and says the setting gave it, and runs `task start` itself, as for your approval.
A card it has a doubt about still waits for you, with the doubt in the summary: one it thinks too big, one that looks like several cards, or a sub-issue that looks too big to stay one piece.
So do the questions define and plan ask earlier in the write-up.
The agent reads the setting when it gets to the approval, so turning it off or on reaches a card already being written up.

A quick card, one started with `task new --quick` or one define hands on to the quick step because it looks small enough, is approved by you alone: no setting approves a quick card, so with the breakdown approval off too, the quick step asks you and waits for your answer (see [Tasks: quick cards](quick-cards.md)).
Your `approve and start` moves the card in Linear and runs `task start`, as an approval at breakdown does.
