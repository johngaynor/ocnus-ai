# Tasks: `task handover` and `task pickup`

A card's state lives on the machine it was started on: its hand-offs are in that machine's store, and its agent runs in a tab there.
Two commands move a card in its write-up phase, a research card among them, to another machine, with its whole hand-off log, so that you can go on with it there.

```sh
ocnus task handover <space> <card>   # on the machine that has the card
ocnus task pickup <space> <card>     # on the machine that takes it
```

Each machine needs a name for this, which `ocnus install` asks for in a terminal (see [Setting up a machine](../setting-up/install.md)), and a Linear key that can change cards.
On a machine with no name, both refuse the card and say to run `ocnus install`.

## Handing a card over

- **It hands over a card in its write-up phase alone, for now**: one whose latest hand-off is at define, plan, breakdown or quick, or is the row `task new` records as it starts the card, or a [research card](research-cards.md), whose one step is research.
  It refuses, changing nothing and saying why, a card that has ended, a card approved whose build phase has not started, a card in its build phase, a card it has handed over already, and a card with no hand-offs on this machine.
- **It puts the card's agent away first**, as [`task close`](task-close.md) does: it waits for the agent's turn to end, however long that takes, ends its Claude Code session with `/exit`, and closes its tab.
  It never kills an agent: one that does not exit, such as one that takes `/exit` as a message, is left running in its tab, and the card is not handed over.
  The turn it waits on may move the card on, so once it has ended the card's latest hand-off is read again, and the card is handed over as it is then, or refused as above, with nothing written in Linear.
  A card that is parked, or whose tab is closed, has no agent to put away, and is handed over as it is.
  Run it in another terminal than the card's tab, where it would wait on its own turn.
- **Then it writes the ocnus attachment on the card in Linear**, released by this machine, and reads it back.
  The attachment says which machine released the card, when, the step its latest hand-off is at and how that step ended, and it carries the card's whole hand-off log.
  A card has one such attachment, at an address of ocnus's own that leads nowhere, so handing the card over again, from any machine, updates it.
- **Then it records the card's handover on this machine**, a row of the card's own, which `task log` shows as handed over.
  From then on this machine leaves the card alone: `task resume`, `task restart` and `task answer` refuse it, `task asks` no longer lists its question, and neither ocnus's watch on the merges nor the chain starts or wakes anything for it.
- **Last, it throws a research card's task away**, as [`task close`](task-close.md) does once a research card ends: each of its worktrees, which are on no branch, and its folder, with whatever the agent's runs left there.
  It removes nothing when a worktree in it is not as `task new` made it, such as one put on a branch, which may hold work, or one that is locked.
  Then the task is left as it is, and a note names what was left, but the card is handed over all the same.
  Until you remove that task yourself, as [research cards](research-cards.md) says, a pickup of the card on this machine stops at it.

## Picking a card up

- **It reads the attachment first**, and refuses, changing nothing, a card that has none, which was never handed over, and a card another machine holds and has not released, naming that machine and when it took the card.
- **For a research card, it makes the card's task again**, as [`task new`](task-new.md) makes it: a worktree of each of the space's repos, on no branch, from its default branch after a fetch, in a folder named after the card and its title in Linear.
  It tells a research card by the hand-offs the attachment carries, whose latest start names research next.
  It refuses, changing nothing, while anything is at one of the card's names in the space's `tasks/` folder.
  It makes the task before it holds the card in Linear, and removes it again when the pickup stops before the card's hand-offs are here.
- **It holds the card on this machine in Linear**: it writes the attachment as held by this machine, and reads it back.
  When the card reads back as held by another machine, as when two machines pick it up at once, it stops, with nothing recorded, no tab opened and no task kept.
- **It adds the card's hand-offs to this machine's**, in order and each once, so that `task log` shows every hand-off the other machine had.
  A card that comes back to a machine it was on gets only the hand-offs that machine has not seen, after its own handover, which stays in its log.
- **Then it opens the card's tab**, named after the card, as [`task new`](task-new.md) opens it: in the space's folder, or for a research card in its task, in the worktree when the space has one repo and in the task's folder otherwise.
  The tab runs a fresh Claude Code session on the write-up profile, or on the research profile for a research card, as [`task restart`](task-restart.md) starts one, recorded as the card's newest write-up session on this machine.
  Its first message is the phase's own, the write-up phase's or the research card's, then a part from `prompts/task-pickup.md` that names the machine the card came from and has the agent read the card and its hand-offs, then the part for how its latest hand-off ended.
  After `done`, the agent goes straight on to the step in `next`, and after `needs-human`, it asks you the same question again, with its options.
- **A pickup that stopped part way can be run again**: while the attachment says this machine holds the card, a pickup goes on when this machine's log lacks hand-offs the attachment has, and refuses once it has them all.

## What travels and what does not

- **The card's whole hand-off log travels**, in the attachment: every hand-off, with its time and its lines.
  A machine's own handover row does not.
- **The agent's conversation does not**: the new machine starts a new Claude Code session, which reads the card and its hand-offs.
- **A research card's task does not**: what the agent's runs left in it is thrown away on the machine it came from, as when the card closes, and the new machine's task starts from the default branches.
  The Question, the Findings and the Notes are on the card, so the new agent goes on from them.
- **What the agents used does not**: the tokens and dollars that `task log` shows come from each machine's own records, so a picked-up card's earlier steps show none on the new machine.
- **Nothing else on the card changes**: no comment is made, and the card does not move in Linear.
