# Tasks: every space at once

With agents at work in several spaces, `--all` in the space's place lists every space at once, so you run each command once rather than once for each space:

```sh
ocnus task ls --all
ocnus task log --all
ocnus task asks --all
```

Each lists, for every space `ocnus space ls` lists and in its order, what the command lists for one space:

- **`task ls --all`** lists each space's open cards under their statuses, as `task ls <space>` does (see [Tasks: `task ls`](task-ls.md)).
  With `--by-machine`, it lists every space's open cards together under the machine that holds each, as `task ls <space> --by-machine` does, each card's line starting with its space, and after them a line for each space it cannot list.
- **`task log --all`** lists each space's cards that have hand-offs, with where each stands and what it has used in all, as `task log <space>` does (see [Tasks: `task log`](task-log.md)).
  It takes no card.
- **`task asks --all`** lists the questions that wait on you in each space, as `task asks <space>` does (see [Tasks: `task asks`](task-asks.md)).
  It ends with how to answer one, with `ocnus task answer` and the space and card its line starts with.

Each space's part is under a line that names it, and each card's and each question's line starts with its space's name:

```
Questions waiting on you in 'shop', oldest first
shop  ABC-122  approval  41  asked 2026-12-04T10:41:53Z, 12m 05s ago
    Approve ABC-122 as specified, planned and broken down, and start its build phase?
    options: approve | change breakdown | change plan | change specification

Questions waiting on you in 'site', oldest first
site  WEB-7  choice  44  asked 2026-12-04T10:50:02Z, 3m 56s ago
    The export has two formats. Which one?
    options: CSV | JSON

Answer one with: ocnus task answer <space> <card> <question> <answer>, where <space> and <card> start its line, <question> is the id after its kind, and <answer> is one of its options, or your own words for any kind but a permission prompt.
```

`task log --all` and `task asks --all` leave out a space with nothing to list, and say so in one line when no space has anything, such as `No questions waiting on you in any space.` from `task asks --all` when no question waits anywhere.
With no space yet, each says so, as `space ls` does.

The spaces are read at once, so the whole takes about as long as the slowest space, not the spaces' times added up.

In Herdr, the Dashboard shows the same (see [The Dashboard](../../herdr/guide/the-dashboard.md)).

## What shipped in every space

`ocnus task digest --all` lists the cards merged on a day in every space, with their titles and the links to their pull requests (see [Tasks: `task digest`](task-digest.md)).
Unlike the three above, it is one digest, not a part for each space: each card's line starts with its space's name, newest merge first across every space.

## A space that cannot be read

A space that cannot be read does not stop the others: they are listed, and that space is named with what the command says for it alone, such as a space with no Linear team, or one whose team Linear does not have, for `task ls --all`:

```
Could not list the cards in 'notes': space 'notes' has no Linear team, so there are no cards to list. Set it with: ocnus space team notes <team key>, like: ocnus space team notes ABC
```

`task log --all` says `Could not read the hand-offs in` the space, and `task asks --all` `Could not list the questions in` it.
Each exits 0 once it has been through every space.

## With `--json`

With `--json`, each prints one line for programs, `{"spaces": [...]}`, with every space in the order `space ls` lists them, a space with nothing to list among them:

- Each space's part is what the command prints with `--json` for that space alone, with `"space"` put first in each card of `task ls` and `task log`, and in each question of `task asks`.
- A space that could not be read is `{"space": "<space>", "error": "<what the command says for it alone>"}`, without the `ocnus: ` it starts with.
- With no space yet, it prints `{"spaces":[]}`.
