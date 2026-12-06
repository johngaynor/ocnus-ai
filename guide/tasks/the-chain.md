# Tasks: the chain

A card that `task start` held starts by itself once the cards that block it are done: the watch starts it, with `task start`, as you would.
Once the watch has recorded a card's merge and finished its task, it asks Linear once for the cards that card was blocking, and, when the merge closed the card it was sliced from, for the cards that card was blocking too.
In a team that maps a move, a card it was sliced from whose own merge is recorded counts as closed, wherever its team's map has put it.
It starts each one that is ready:

- it is in a not-started status, which is where your approval puts it: Todo in Lab, so a card still in Backlog is never started;
- its team is in a space's teams (`ocnus space team`);
- its description has a Specification and a Plan;
- every card that blocks it, or the card it was sliced from, is done.
  A blocker that was canceled is not done, so it still holds the card.
  A blocker in a team that maps a move is done once ocnus has recorded its merge too, wherever its team's map has put it, such as Ready to Deploy (see [Setting up a machine: team moves](../setting-up/team-moves.md)).

In a team that maps a move, the first of those goes by what ocnus recorded, in place of the card's status: your approval of the card, or of the card it was sliced from, is recorded, and the card's start is not, whatever status its team's map has put it in (see [Setting up a machine: team moves](../setting-up/team-moves.md)).
So the watch never starts such a card for being in a not-started status, and starts an approved one that its map left in Backlog.
A ready card that was sliced starts through its first sub-issue that is not started, done or canceled, as breakdown picks one.
Each card starts in the merged card's own space when its teams hold the card's team, or else in the one space that lists the team, and from its repos' default branches as they are after the merge, since `task start` fetches first.
A card under another parent card starts the same way: only its blockers count.
There is no limit on how many cards start at once.

The watch never starts a card that is not ready.
It names each one it leaves, with why, and each one it starts, in the merge's flags, so `task log` shows them under the merge:

```
2026-03-02T10:14:09Z  pr         done, then merged      0s
    summary: Merged on GitHub: https://github.com/acme/api/pull/7. Recorded by ocnus's watch.
    flags: ABC-123 was started; ABC-124 was not started: ABC-121, in In Review, still blocks it (a comment on it in Linear says so); ABC-125 was not started: it has no Plan
```

A card it leaves because it cannot be sure of it is named too: one whose team more than one other space lists, one with more relations or sub-issues in Linear than it reads, one that has a task on this machine already, and one `task start` stopped on, with what `task start` said.
When Linear cannot be asked, the flags say that the cards were not looked for.
With no Linear key saved, it looks for none and says nothing.

At a merge, it also tells you, on the card in Linear, about each card the merge freed in part that another card still holds:

- **A card that a card not done yet still blocks**, itself or the card it was sliced from, gets a comment that names each of them, and says the watch starts it once they are done.
  Nothing is needed from you.
- **A card that a canceled card blocks** can never start by itself, since a canceled card is never done.
  The comment names the canceled card, and asks you what should happen: remove the relation in Linear, then start the card with `ocnus task start`, through its first open slice when it was sliced, or cancel it.
  Nothing removes a relation for you.
  The watch also records the question as the card's hand-off, `start` `needs-human`, so that `task log`, `task asks` and the Steps and Cards panels show the card waiting on you, with the question.
  It waits until the card starts, which records its start, or until you answer it with `task answer`.
  A later merge that frees it in part again comments again, and does not record the question twice.

The merge's flags say which, as for ABC-124 above, and say so when Linear did not make a comment, with why.
The merge stays recorded either way.
The catch-up below comments on nothing and records nothing, so that a card that waits is not told the same every half hour.

A start can be missed at the merge: `task start` stopped, Linear could not be asked, the chain was off, or the last blocker was closed some other way, such as by hand in Linear, with no merge for the watch to see.
The catch-up starts those:

```sh
ocnus task ready my-space
```

It asks Linear for the cards of the space's teams that wait in a not-started status, 20 to a question, with their blockers, and starts each one that is ready, by the same rules, in that space.
For a team that maps a move, it asks for the cards whose approval is recorded and whose start is not, by their numbers, with their sub-issues, in place of the team's cards in a not-started status, which is a question more for each team that has such cards.
It says what became of each card that waits, a line each, and exits non-zero when a card that was ready could not be started.
The watch runs it too, for every space that has a team, once its last look is half an hour old, with a card waiting on its merge or not: so a ready card starts within about half an hour whatever freed it, at the cost of one question to Linear for each space each half hour, while no more than 20 of its cards wait.
The watch names no space of its own, so it leaves a card whose team more than one space lists: start that one yourself.
What its look found is in its terminal, `hc attach ocnus-merges`, and is recorded nowhere, since a card that starts records its own start.

`ocnus chain off` turns the chain off: the watch then starts no card, at a merge or at its half-hourly look.
`task ready` still starts the ready cards when you run it.
See [Setting up a machine: the chain](../setting-up/chain.md) for the setting.
