# Starting the work: the branch name

- **Linear names the branch.**
  `task start` asks Linear for the card, with the key `linear key` saved (see [Seeing a space's cards](../seeing-a-spaces-cards.md)), and makes the branch `<type>/<card-id>-<short-name>`.
  The type is the card's label in the `Type` group, which the write-up phase sets.
  The short name is the first four words of the card's title, in lowercase with hyphens, leaving out a, an and the, and anything a branch name cannot hold.
  "Insert the task here" gives `feat/abc-122-insert-task-here`.
- **The type and title given name it when Linear cannot.**
  `--type <type> --title <title>`, given anywhere after the card, before or among the targets, name the branch the way Linear's would: `--type feat --title 'Insert the task here'` gives `feat/abc-122-insert-task-here`.
  They are used only when no key is saved, or when Linear cannot be asked: it rejects the key, it is out of reach, `LINEAR_API_KEY` does not hold a key, or `curl` or `jq` is missing.
  A note says why Linear was not used.
  With a key Linear accepts, Linear's type and title name the branch even when others are given, and a note names each given one that differs, with what Linear has.
  The title goes between single quotes, with each `'` in it written as `'\''`, as the write-up phase writes it, so that the shell takes it as it is.
- **The branch follows [Conventional Branch](https://conventionalbranch.org).**
  A card's type is `feat`, `fix` or `chore`.
  A type label that is not one of the spec's types (`feature`, `feat`, `bugfix`, `fix`, `hotfix`, `release`, `chore`, `ai`, `claude`, `codex`, `copilot` or `cursor`) stops it.
- **Everything after the type names the task.**
  `feat/abc-122-insert-task-here` makes the folder `tasks/abc-122-insert-task-here` and a tab of that name.
