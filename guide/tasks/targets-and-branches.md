# Tasks: targets and branches

Name targets after the card to take only what the task needs: a repo, or groups inside a repo.

```sh
ocnus task start my-space ABC-122 app:athlete billing
```

When `task start` cannot name the branch, it stops before it makes anything, as [Tasks: `task start`](task-start.md) says.

## Targets and worktrees

- **Targets say what the task works on.**
  Each one names a repo of the space by its folder name, and optionally groups inside it:

  | After the card | The task gets |
  |---|---|
  | nothing | every repo of the space, each with its whole setup |
  | `app:athlete` | the `app` repo, set up for its `athlete` group |
  | `app:athlete,coach` | `app`, set up for both groups |
  | `app:athlete billing` | two repos: `app` for `athlete`, and all of `billing` |

  A repo that is not named gets no worktree and no setup; read it through the space's `links/`.
  A group is the repo's own word for a part of itself (see [What a repo provides](../../herdr/guide/what-a-repo-provides.md)): lowercase letters, digits and dashes.
  ocnus passes it on and does not check that the repo knows it.
  A repo whose folder name has a colon in it cannot be named as a target.

- **Each of the task's repos gets a worktree** at `tasks/<task>/<repo>`, on the new branch, cut from the remote's default branch after a fetch.
  A repo that cannot be fetched starts from what is local, with a warning.
- **The repos' own checkouts are not touched.**
  They stay on whatever branch they were on.

## The branch name

- **Linear names the branch.**
  `task start` asks Linear for the card, with the key `linear key` saved, as `task ls` does (see [Seeing a space's cards](../../herdr/guide/seeing-a-spaces-cards.md)), and makes the branch `<type>/<card-id>-<short-name>`.
  The type is the card's label in the `Type` group, which the write-up phase sets.
  The short name is the first four words of the card's title, in lowercase with hyphens, leaving out a, an and the, and anything a branch name cannot hold.
  "Insert the task here" gives `feat/abc-122-insert-task-here`.
- **The type and title given name it when Linear cannot.**
  The write-up phase adds them to the command it runs or gives you when no key is saved or Linear rejected the key:

  ```sh
  ocnus task start my-space ABC-122 --type feat --title 'Insert the task here'
  ```

  `--type <type> --title <title>`, given anywhere after the card, before or among the targets, name the branch the way Linear's would: that one gives `feat/abc-122-insert-task-here` too.
  Give both or neither.
  They are used only when no key is saved, or when Linear cannot be asked: it rejects the key, it is out of reach, `LINEAR_API_KEY` does not hold a key, or `curl` or `jq` is missing.
  A note says why Linear was not used.
  With a key Linear accepts, Linear's type and title name the branch even when others are given, and a note names each given one that differs, with what Linear has.
  The title goes between single quotes, with each `'` in it written as `'\''`, as the write-up phase writes it, so that the shell takes it as it is.
- **The branch follows [Conventional Branch](https://conventionalbranch.org).**
  A card's type is `feat`, `fix` or `chore`.
  A type label that is not one of the spec's types (`feature`, `feat`, `bugfix`, `fix`, `hotfix`, `release`, `chore`, `ai`, `claude`, `codex`, `copilot` or `cursor`) stops it.
- **Everything after the type names the task.**
  `feat/abc-122-insert-task-here` makes the folder `tasks/abc-122-insert-task-here` and a tab of that name:

  ```
  ~/.config/ocnus/spaces/my-space/
    tasks/
      abc-122-insert-task-here/   one folder per task
        api/                      a worktree of api on feat/abc-122-insert-task-here
        web/                      a worktree of web on the same branch
  ```

## Setup

- **Setup is off for now**, while the local environment each task gets is worked out.
  The output says it was not run.
  Set `OCNUS_SETUP=1` (see [ocnus's variables](../../herdr/guide/ocnuss-variables.md)) to turn it on.
  The next two points describe it when it is on, and groups in targets only matter then.
- **Setup runs in the tab.**
  For each repo that has a `justfile` with a `setup` recipe (see [What a repo provides](../../herdr/guide/what-a-repo-provides.md)), `just setup`, followed by the target's groups if it named any, is the first part of the tab's command, so `task start` returns within a second or two and you watch the install where you will work.
  That makes the checkout ready to work in.
  With several repos they run one after another, and one that fails stops the rest, and the agent with them.
  A repo without the recipe is skipped and named in the output.
- **Setup never fails the task.**
  The task and its tab are there either way.
  Without `just`, the output says setup was skipped.
