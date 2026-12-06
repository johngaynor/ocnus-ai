# Tasks: targets and branches

Name targets after the card to take only what the task needs: a repo, or groups inside a repo (`app:athlete`, or `app:athlete,coach` for several).

```sh
ocnus task start my-space ABC-122 app:athlete billing
```

It asks Linear for the card and names the branch from it: `<type>/<card-id>-<short-name>`, following [Conventional Branch](https://conventionalbranch.org).
The type is the one the write-up phase set on the card, and the short name is the first four words of its title, leaving out a, an and the.
"Insert the task here" gives `feat/abc-122-insert-task-here`.
Everything after the type names the task:

```
~/.config/ocnus/spaces/my-space/
  tasks/
    abc-122-insert-task-here/   one folder per task
      api/                      a worktree of api on feat/abc-122-insert-task-here
      web/                      a worktree of web on the same branch
```

It asks Linear with your Linear key, as `task ls` does.
When Linear can't be asked, give the card's type and title after it instead.
The write-up phase adds them to the command it runs or gives you when no key is saved or Linear rejected the key:

```sh
ocnus task start my-space ABC-122 --type feat --title 'Insert the task here'
```

That names the same branch, `feat/abc-122-insert-task-here`.
The type and title given are used only when no key is saved, or Linear can't be asked: it rejects the key, it is out of reach, or `curl` or `jq` is missing.
A note says why.
With a key Linear accepts, Linear's type and title name the branch whatever is given, and a note names each given one that differs.
Give both or neither, anywhere after the card, before or among the targets.
The title goes between single quotes, with each `'` in it written as `'\''`, so that the shell takes it as it is.

It stops before anything is made when Linear doesn't have the card, or the card has no type yet.
With no type and title given, it also stops when no key is saved or Linear can't be asked; with no key, it says that the card can be started with `--type` and `--title`.
A given type that is not a branch type, or only one of the two, stops it as well.

Setup is off for now, while the local environment each task gets is worked out.
With `OCNUS_SETUP=1`, a repo that has a `justfile` with a `setup` recipe gets `just setup` run in the task's tab, so the checkout is ready to work in.
See [what a repo provides](../../herdr/guide/what-a-repo-provides.md).
