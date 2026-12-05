# Starting the work

One branch for an approved card, checked out as a git worktree of the repos the task needs, and shown as a tab in its space.

```sh
ocnus task start <space> <card> [--type <type> --title <title>] [<repo>[:<group>[,<group>...]] ...]
```

- **The card is its ID**, like `ABC-122`, as for `task new`.
  The write-up phase runs this command as soon as you approve the card.
  For a card that was sliced, it uses the first sub-issue that is not already started, done or canceled.
  When no Linear key is saved, or Linear rejected the key, the command has that card's type and title too.
- **It stops before it makes anything** when Linear has no such card or the card has no type yet (write it up first with `task new`), and, with no type and title given, when no key is saved or Linear cannot be asked.
  It says what to do: with no key, that the card can be started with `--type` and `--title`.
  A given type that is not a branch type, only one of the two, a flag with no value, or an option it does not know stops it too, before Herdr or Linear is asked.
  A branch in place of the card is refused too, with a note that `task start` takes the card now.
- **Nothing is made unless everything can be.**
  A task or branch of that name that already exists, a missing repo, Herdr not installed, or herdr-core not running and not starting stops it first, and a worktree that fails partway is undone.
