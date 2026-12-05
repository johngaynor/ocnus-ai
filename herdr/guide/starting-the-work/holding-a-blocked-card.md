# Starting the work: holding a blocked card

- **`task start` holds a card that a card not done yet blocks.**
  Linear's answer about the card names the cards that block it, and those that block the card it was sliced from.
  While any of them is not in a completed status, such as Done, `task start` makes no branch, worktree or tab, sends Linear no change, so the card stays in Todo, and exits non-zero.
  It names each such card, with its status and the card it blocks:

  ```
  ocnus: ABC-122 is held: a card that blocks it is not done yet, so no task was made for it.
    blocker   ABC-121, in In Progress, blocks ABC-122
    blocker   ABC-90, in Todo, blocks ABC-100, the card ABC-122 was sliced from
  ABC-122 stays in Todo. ocnus's watch starts it once the cards that block it are done.
  ```

  ocnus's watch starts the card once they are done (see [The chain](../the-chain.md)); with the chain off, the last line says so, and to run `task start` again then.
  It puts the card's write-up session away too (see [Putting the write-up away](../putting-the-write-up-away.md)).
  A card that is only related to another, or a blocker that is done, holds nothing.
  When Linear is not asked, because the type and title are given and no key is saved or Linear cannot be asked, the card starts with a note that its blockers were not checked.
  A card, or the card it was sliced from, with more than 50 relations in Linear starts with a note that a card that blocks it may not have been checked.
