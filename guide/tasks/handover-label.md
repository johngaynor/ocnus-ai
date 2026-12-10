# Tasks: the Handover label

When you know a card should be written up on one machine and built on another, say so on the card with the `before build` label of the `Handover` label group in Linear.
The card is written up here as any other, through its approval, and its approval then releases it for the other machine, in place of starting its build phase here.
So the approval stays with the session that has the card's whole conversation.

## What it does

- **The write-up runs as usual, through the approval.**
  `sdlc-breakdown` asks you to approve the card, or the setting approves it with the breakdown approval off, as [the approval](approving.md) says.
  The summary you approve from says that approving releases the card for another machine.
- **At the approval, the agent reads the card's labels again**, with `ocnus linear read`, whose `Handover:` line, or `handover` field with `--json`, gives the card's label in the `Handover` group.
  It reads them then, not from an earlier read, so a label put on the card while it was written up counts.
  The label is on the card itself, even when it is sliced, never on its sub-issues.
- **With the `before build` label, the agent runs `ocnus task handover <space> <card>` in place of `task start`**, whoever approved the card, once, with the card's own ID, even when it was sliced.
  It releases the card with each of its open sub-issues, as [handing over an approved card](task-handover.md#handing-over-an-approved-card) says, and starts none of them here.
  The agent tells you to pick the card up on the other machine with `ocnus task pickup <space> <card>`.
- **Once the release reads back from Linear, the `before build` label comes off the card**, since it asked for this release, which is done.
  Only that label is sent, so the card keeps every other label it had, and the label is read back.
  The card's label from the `Machine` group comes off too, as [the Machine label](machine-label.md) says.
  What goes wrong, such as a Linear that cannot be asked, is a note, which the agent passes on, and never fails the handover: take the label off in Linear then.
- **When the card's labels cannot be read at the approval, the card is neither started nor released.**
  The agent asks you whether to release it for another machine or to start its build phase here, and does as you say.
- **A card with no label in the `Handover` group, or another label in it, starts here as usual.**

The label is read only at the approval at breakdown.
A quick card approved at the quick step is started as usual, and the label names no machine: any machine can pick the card up.

## Making the group and its label

ocnus makes no label and no group.
Make them in Linear, under the team's settings or the workspace's:

1. A label group called `Handover`, in the card's team or in the workspace.
2. In it, a label named `before build`, written exactly so, in lower case.

Then put the `before build` label on each card to be built on another machine, before its approval.
