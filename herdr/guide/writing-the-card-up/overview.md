# Writing the card up

```sh
ocnus task new <space> <card>
```

- **The card is its ID**, like `ABC-122`.
  Upper or lower case both work.
- **It opens a tab named after the card** in the space, in the space's folder, and starts an agent in it for the write-up phase.
  The harness is `claude`; `OCNUS_HARNESS` picks another command.
- **It makes no branch, worktree or task folder.**
  The card has no type until the agent has defined it, and the type is the start of the branch name.
