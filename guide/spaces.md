# Spaces

A space groups the repos that belong together, with a `SPACE.md` saying what each repo is for, and opens in Herdr as one space, the word Herdr uses for it too.

```sh
ocnus space new my-space
ocnus space add my-space ~/Dev/api
ocnus space add my-space ~/Dev/web
ocnus space open my-space
```

Your spaces live in `~/.config/ocnus/spaces` (`OCNUS_HOME` picks another `~/.config/ocnus`), outside this repo, so they are never published and survive updates.
Only the template is in this repo.
Each space is a folder there:

| In a space's folder | What it is |
|---|---|
| `SPACE.md` | What the space is and what belongs in each repo. |
| `repos` | One repo path per line. |
| `teams` | The keys of the space's Linear teams, one per line, `#` for comments. |
| `automerge` | `on` while ocnus merges the space's cards' pull requests once their checks pass. |
| `retry` | `off` while ocnus's watch retries no agent of the space's cards that hit an error. |
| `links/` | Generated: a link to each repo, named after its folder. |
| `tasks/` | One folder per task, holding a worktree of each repo the task works on. |
| `CLAUDE.md`, `AGENTS.md` | Generated: links to `SPACE.md`, so an agent started in the space reads it. |

- `SPACE.md`: You write this.
- `repos`: `ocnus space add` writes it; you can edit it.
- `teams`: `ocnus space team` writes it; you can edit it.
  See [Seeing a space's cards](../herdr/guide/seeing-a-spaces-cards.md).
- `automerge`: `ocnus space automerge` writes it and removes it.
  See [Tasks: auto merge](tasks/auto-merge.md).
- `retry`: `ocnus space retry` writes it and removes it.
  See [Tasks: retrying an agent that hit an error](tasks/retries.md#turning-them-off).
- `tasks/`: See [Tasks](tasks/overview.md), and [Tasks: targets and branches](tasks/targets-and-branches.md) for which repos a task works on.

- **Make one:** `ocnus space new <name>`, then `ocnus space add <name> <path>` for each repo.
  The repo must already be cloned on this machine.
  Paths after the name add those repos as the space is made, as `ocnus space new my-space ~/Dev/api ~/Dev/web` does the first three lines above in one.
  Every one is checked first, and a path that is not a repo stops it with nothing made.
- **Make one in Herdr:** click the `+` at the top of the Ocnus spaces panel and choose a repo's folder.
  The panel is the `ocnus-spaces` mod, on `default`, `hive`, `showcase` and `vibe`, four of ocnus's five layouts, but not on `gym`, which shows the gym floor alone; Herdr's own list of spaces is its `spaces` mod.
  The New space dialog suggests a name from the folder, lists the repo, and can add more.
  Create makes the space with `ocnus space new` and shows it; whatever the command refuses (a name in use, a folder that is not a repo) is shown in the dialog.
- **Open it:** `ocnus space open <name>` rebuilds the links and shows the space in Herdr, making Herdr's space for it if it is not open.
  Herdr's space has the space's folder as its folder.
  A Herdr space with that folder is the space's; failing that, so is the one holding a terminal that herdr-core labels `ocnus.space=<name>`, as the app's space for agents started while it was closed does (see [Tasks: `task new`](tasks/task-new.md#the-tab-and-its-terminal)), so the space does not get a second one.
  That second look needs `jq`.
  The app has to be open: with it closed, `space open` says to open Herdr and run it again, and changes nothing, not even the links.
- **List them:** `ocnus space ls`.
  `--json` prints the same list as JSON, under the key `spaces`, with each space's folder; the Ocnus spaces, Cards and Steps panels read it.
- **Check them:** `ocnus status` reports a repo that has moved or gone, and a `SPACE.md` that is still the template.
  Delete the template's first line once you have filled it in.
- **Remove a repo:** delete its line from `repos`; the next `open` drops its link.
  To remove a space, close it in Herdr and delete its folder.
- **The linked repos are shared.**
  A repo is cloned once and can be in several spaces: a repo in two spaces is the same clone in both, so switching branches in one changes it in the other.

`space new` also marks the space's folder as trusted in Claude Code's own file, `~/.claude.json`, so an agent started there is not stopped by the "do you trust this folder?" question.
Only a space folder that ocnus made is marked: never a repo, and not a space folder you linked in from somewhere else.
This needs `jq`; without it Claude Code asks once.
