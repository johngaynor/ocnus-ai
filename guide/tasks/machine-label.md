# Tasks: the Machine label

With more than one machine at work, a card's label from the `Machine` label group in Linear says which machine holds it, so that Linear's board and list can show, group and filter the cards by it, without opening a card.
It follows the holder that the ocnus attachment on the card names (see [`task handover` and `task pickup`](task-handover.md)), which shows only on an opened card.

## What it says

- **A card carries the label of the machine that holds it, and no other label of the group.**
  The label is named as the machine names itself in ocnus, the name `ocnus install` gives it, such as `john-mm-m4`.
- **A card no machine holds carries none**: one handed over and not picked up yet, and one whose run has ended.
- **It is only as fresh as the card's last hand-off**: it says which machine holds the card, not whether that machine's agent is running now.

## When it goes on, changes and comes off

- **It goes on at each hand-off on the machine that holds the card**, as that hand-off writes the attachment: each `task handoff` and the start rows `task new` and `task start` record.
  A hand-off that writes no attachment, as on a card another machine holds, changes no label.
- **It goes on each sub-issue the approval at breakdown holds for this machine**, as the approval writes each one's attachment, and on each one this machine held already.
- **It changes when another machine picks the card up or takes it**: once the hold reads back from Linear, the card gets that machine's label, and the label of the machine it came from comes off.
  A pickup that reads back as held by another machine changes no label.
  The pickup of a card approved and not started puts that machine's label on each sub-issue released with the card too.
  The pickup of a stack of slices puts it on each slice of the same card that had not started, released with the stack, too.
- **It comes off when the card is handed over**, once the release reads back from Linear.
  A card handed over before its build phase starts loses it from each sub-issue released with it too.
  A stack of slices handed over loses it from each slice of the same card that had not started, released with the stack, too.
- **It comes off when the card's run ends**: at its merge, which a hand-off or ocnus's watch records, and when the human closes it as done or canceled.
  A sliced card's run ends with its last open slice's: once that slice's merge, or its close as done, leaves none of its slices open, the card it was sliced from loses its label too.
- **A card that has the right label already is left as it is**: one question to Linear, and no change.

Only the card's labels in the `Machine` group are ever sent, so its other labels stay as they were.
What goes wrong, such as a Linear that cannot be asked, is a note, and never fails the hand-off, the pickup or the handover.
A machine with no name, or no Linear key, asks Linear nothing.

## Making the group and its labels

ocnus makes no label and no group.
Make them in Linear, under the team's settings or the workspace's:

1. A label group called `Machine`, in the card's team or in the workspace.
2. In it, one label for each machine, named exactly as the machine names itself in ocnus, which `ocnus status` shows.

A team's label is used before the workspace's of the same name.
When the group is missing, or has no label named as this machine, the hand-off is recorded as usual, the card's labels stay as they were, and a note says which is missing and how to make it.
