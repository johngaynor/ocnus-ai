# Tasks: `task ls`

To see which cards there are first, `task ls` lists the open cards of the space's Linear teams, under their statuses:

```sh
ocnus linear key                  # once: save your Linear API key
ocnus space team my-space ABC     # once: the team whose cards are ABC-122
ocnus task ls my-space
```

With `--json`, for programs, the list also says which cards are held and which cards each of them waits on: a card is held while it has not started, in Triage, Backlog or Todo, whether it is approved or not, and a card that blocks it, or its parent, is not done, which is when `task start` holds a card, and a card that has started is never held.
It says with `waits` which cards wait to start too: a card in a not-started status, or, in a team that maps a move, a card whose approval ocnus has recorded and whose start it has not, whatever status the team's map has put it in, and such a team's card is held only while it has not started, until ocnus has recorded its start (see [Setting up a machine: team moves](../setting-up/team-moves.md)).
Each card names its parent there too, with its place among the parent's sub-issues and how many of them are done.
A card with sub-issues gives with `children` how many it has and how many of them are done, so that a card whose sub-issues have all merged can be told from one with none.
A slice in a stack says there too which slice it is built on, whether its pull request is in a stack on GitHub, whether a change below is on its way up, and whether it can be merged now, from what this machine has recorded (see [Tasks: stacking slices](stacking-slices.md)).
Each card says there too which machine holds it in Linear, or has released it there, with `holder`, and the list names this machine with `machine`, so that a card another machine has can be told from this machine's (see [Tasks: `task handover` and `task pickup`](task-handover.md)).

With `--by-machine`, `ocnus task ls <space> --by-machine` lists the open cards under the machine that holds each in Linear instead of under their statuses, to show what each machine is doing now:

```
mac-a, this machine (1)
  ABC-122  Export orders as CSV  (at review)
mac-b (2)
  ABC-125  Notify the customer of a new note  (at build)
  ABC-127  Notes the customer sees  (at pr)
Held by no machine (2)
  ABC-119  Orders page filters  (released by mac-b at plan)
  ABC-130  Search the orders
```

This machine comes first, marked as this machine, even when it holds no card, then the other machines that hold a card, by name, then the cards no machine holds.
A card a machine has released is among those, and its line says which machine released it.
A held card's line gives the step of its latest hand-off there, so it is only as fresh as that hand-off, and says nothing of whether the machine's agent is running now.
Each group's heading gives how many cards it has, and the cards keep the order the list by status gives them.
It reads each card's holder as `--json` does, so it asks Linear what `--json` asks, and it is refused with `--json`, which already gives each card's `holder`.

With `--all` in the space's place, `ocnus task ls --all` lists every space's open cards at once, each card with its space, and names a space it cannot list, such as one with no team, with what `task ls` says for it alone, and `ocnus task ls --all --by-machine` lists every space's open cards together under the machine that holds each (see [Tasks: every space at once](every-space-at-once.md)).

It asks Linear itself, with no agent running.
`ocnus status` checks the saved key with Linear each time it runs: it says whose the key is when it works, notes when no key is saved or when the key could not be checked, and lists a key Linear rejects as a problem, which makes `status` exit non-zero.
For a key that works, it also checks whether the key can change cards, by asking Linear to change a card that cannot exist, which changes nothing.
A key with Read permission alone lists cards, so `task ls` and the Cards panel work with it, but `linear type`, `linear section`, `linear slices`, `linear block`, `linear move`, `linear new`, `linear edit`, `linear comment`, `linear relate` and `linear unrelate` fail with it, and the card skills fall back to the agent's own Linear tools.
`status` lists such a key as a problem too, and exits non-zero.
`linear key` checks the same before it saves a key: it saves one that cannot change cards, then says so.
Either way, the fix is a key with Write permission, saved with `ocnus linear key`.
See [herdr/guide/seeing-a-spaces-cards.md](../../herdr/guide/seeing-a-spaces-cards.md) for the details.
