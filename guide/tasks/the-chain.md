# Tasks: the chain

A card that `task start` held starts by itself once the cards that block it are done: ocnus's watch starts it, with `task start`, as you would, so you do not come back for it.
That is the chain.
Each start it makes, the watch's and `task ready`'s, opens the card's build tab behind what Herdr shows, with `task start --no-focus`, so that Herdr goes on showing the space you are in (see [Tasks: `task start`](task-start.md#the-tab-and-the-agent)).
A setting turns it off and on (see [Setting up a machine: the chain](../setting-up/chain.md)).

```sh
ocnus task ready <space>
```

- **At a merge, the watch starts the cards the merge frees.**
  Once it has recorded a card's merge and finished its task (see [Tasks: ocnus's watch on the merges](merge-watch.md)), it asks Linear once for the cards that card was blocking: the ones its relations of the kind blocks name.
  When the merge closed the card it was sliced from, as the merge of a card's last open slice does, the cards that card was blocking come with them.
  In a team that maps a move, that card counts as closed once its own merge is recorded, wherever its team's map has put it.
  It runs `ocnus task start <space> <card>` for each one that is ready.
- **A card is ready when four things hold.**
  It is in a not-started status, where your approval puts it (Todo in Lab, Ready for Dev in PHY), so a card in Backlog is never started.
  Its team is in a space's teams (`ocnus space team`).
  Its description has a Specification and a Plan, as `ocnus linear section` writes them; a heading inside a code block does not count.
  And every card that blocks it, or the card it was sliced from, is in a completed status: a canceled blocker still holds it.
  A blocker is judged by its status whether or not it is archived, so a merge that archives its card still starts what it frees, and a canceled blocker still holds the card once archiving has archived it (see [Setting up a machine: archiving](../setting-up/archiving.md)).
  A card in Linear's trash has been deleted, so it blocks nothing and is never started.
  A card under another parent card is ready by the same four.
  In a team that maps a move, the first goes by what ocnus recorded on this machine, not by the card's status: your approval of the card, or of the card it was sliced from, is recorded, and the card's start is not, whatever status the team's map has put it in (see [Setting up a machine: team moves](../setting-up/team-moves.md)).
  So a card of such a team in Todo with no approval recorded is never started, and its line says that no approval of it is recorded, while an approved one that its map left in Backlog is.
  A card of such a team that blocks another is done once ocnus has recorded its merge, too, wherever its map has put it, such as Ready to Deploy, and a sliced card once the merge of its last open slice is recorded.
- **A sliced card starts through its slices.**
  A ready card that has sub-issues starts through each one that is not started, done or canceled, in the order they were made, each in a task of its own, as breakdown starts them.
  Each slice has to be approved, with a Specification and a Plan of its own, and `task start` still holds it while a card that blocks it is not done, such as a slice of the same card that it needs.
  A slice that is not approved, or lacks a section, is named as a slice of the card, and the others still start.
  A slice that waits in its own right is judged as a card of its own, so the watch runs no `task start` for one it can see is not ready.
- **It starts in the space of its team**: the merged card's own space when that space's teams hold the card's team, or else the one space that lists the team.
  A card whose team more than one other space lists is left, since the watch cannot tell which one you mean.
- **It starts from what is merged.**
  `task start` fetches each repo and cuts the branch from its default branch on `origin`, so the card starts from the default branches as they are after the merge.
  There is no limit on how many cards start at once.
- **`task log` shows what it started and what it left.**
  The watch never starts a card that is not ready.
  Each card started, and each card left, with why, goes on the merge's flags, in Linear's order, so `task log` shows them under the merge:

  ```
  2026-03-02T10:14:09Z  pr         done, then merged      0s
      summary: Merged on GitHub: https://github.com/acme/api/pull/7. Recorded by ocnus's watch.
      flags: ABC-123 was started; ABC-131 was started, a slice of ABC-130; ABC-132 was not started, a slice of ABC-130: ABC-131, in Todo, blocks ABC-132; ABC-124 was not started: ABC-121, in In Review, still blocks it (a comment on it in Linear says so); ABC-125 was not started: it has no Plan
  ```

  A card that is started, done or canceled already does not wait, so it is not named.
  The flags hold 2,000 characters, and end with `...` when there was more to say.
- **What it cannot be sure of, it leaves, and says so.**
  A card with more than 20 relations in Linear, or whose parent has, may have a blocker that was not read, and a card with more than 20 sub-issues a slice that was not read.
  A card that has a task in the space already, or whose merge is recorded there, is not started again, whatever Linear says of it.
  A `task start` that stops is named with what it said.
  When the merged card has more than 10 relations of its own, the flags say that some cards were not looked at, and when Linear cannot be asked, that none were looked for.
  None of this stops the merge from being recorded.
- **At a merge, it tells you about a card another card still holds**, on the card in Linear, with one comment each.
  A card that a card not done yet blocks, itself or the card it was sliced from, gets a comment naming each such card, which says the watch starts it once they are done:

  ```
  ABC-1 has merged, but ocnus's watch did not start ABC-124: ABC-121, in In Review, still blocks it. ocnus's watch starts ABC-124 once every card that blocks it is done.
  ```

  Nothing is needed from you.
  A card that a canceled card blocks can never start by itself, since a canceled card is never done, so the comment asks you what to do.
  It names the canceled card and how to go on: remove the relation in Linear, then start the card, through each of its open slices when it was sliced, or cancel it.
  Each card not done yet that blocks it too is named.

  ```
  ABC-1 has merged, but ocnus's watch did not start ABC-126: ABC-122, which blocks ABC-126, was canceled, so ABC-126 cannot start while that relation stays. What should happen to ABC-126? Remove the relation in Linear, then start ABC-126 with: `ocnus task start my-space ABC-126`. Or cancel ABC-126.
  ```

  The watch also records that question as a hand-off of the card's, `start` `needs-human`, with the comment's question and two options, so that it is not only a comment: `task log` and `task asks` show the card waiting on you, and so do the Steps and Cards panels, which mark it, with the question in the tooltip (see [Hand-offs](../../herdr/guide/hand-offs/stuck-agents.md)).
  Only the watch records a `start` that is not `done`; `task handoff` refuses one.
  The wait ends when the card starts, since `task start` records its start, or when you answer it with `ocnus task answer <space> <card> <question> <answer>`, which records your answer as `start` `answered`, sends it to no agent, and leaves what it says for you to do.
  A later merge that frees the card in part again comments again, and does not record the question twice.
  Nothing removes a blocker: ocnus has no way to, and `ocnus linear unrelate` removes only a link of the kind related (see [Tasks: cards from the command line](cards-from-the-command-line.md)).
  The merge's flags end each such card's line with what came of it: `(a comment on it in Linear says so)`, `(a comment on it in Linear asks you what to do, and task log shows it waiting on you)`, or why the comment was not made, as when the key cannot write.
  The merge stays recorded either way.
  Each comment is one question to Linear more.
- **The catch-up starts what a merge missed.**
  A start is missed when `task start` stopped, Linear could not be asked, the chain was off, or the last blocker was closed with no merge to see, such as by hand in Linear.
  `ocnus task ready <space>` asks Linear for the cards of the space's teams that are in a not-started status, 20 to a question, with their blockers, and starts each one that is ready, by the same rules, in that space.
  For a team that maps a move, it asks instead for the cards whose approval is recorded in the space and whose start is not, by their numbers, with their sub-issues, in one more question for each team that has such cards, and in none when no such card waits.
  It prints a line for each card started and each card left, with why, and exits non-zero when a card that was ready could not be started.
  It needs herdr-core, a team for the space and a Linear key, and says which is missing.
- **The watch runs the catch-up every half hour.**
  Each pass runs it for every space that has a team once its last one began 30 minutes ago or more, which `~/.config/ocnus/merges/.ready` says.
  So Linear is asked once for each space each half hour, while no more than 20 of its cards wait, not each minute, and a ready card starts within about half an hour, whatever freed it.
  With no card waiting on its merge, the launchd agent's wake starts the watch for a catch-up that is due, and the watch ends once it has run it.
  The watch names no space, so it leaves a card whose team more than one space lists: start that one yourself.
  What it found is in its terminal, which `hc attach ocnus-merges` shows while it runs, and is recorded nowhere: a card that starts records its own start.
  The catch-up comments on no card and asks you nothing, so that a card that waits is not told the same every half hour: only a merge does.
- **With no Linear key saved, the watch looks for no card**, at a merge or at the catch-up, and says nothing of it.
- **A worktree's copy of ocnus refuses `task ready`**, since it starts cards.
