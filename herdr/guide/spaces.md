# Spaces

A space is a group of repos that opens in Herdr as one space, the word Herdr uses for it too.
Only the template is in this repo.
Your own spaces are in `~/.config/ocnus/spaces` (`OCNUS_HOME` picks another `~/.config/ocnus`), one folder each:

| In a space's folder | What it is |
|---|---|
| `SPACE.md` | What the space is and what belongs in each repo. |
| `repos` | One repo path per line. |
| `teams` | The keys of the space's Linear teams, one per line, `#` for comments. |
| `links/` | Generated: a link to each repo, named after its folder. |
| `tasks/` | One folder per task, holding a worktree of each repo. |
| `CLAUDE.md`, `AGENTS.md` | Generated: links to `SPACE.md`, so an agent started in the space reads it. |

- `SPACE.md`: You write this.
- `repos`: `ocnus space add` writes it; you can edit it.
- `teams`: `ocnus space team` writes it; you can edit it.
  See [Seeing a space's cards](seeing-a-spaces-cards.md).
- `tasks/`: See [Tasks](../README.md#tasks).

A machine set up before keeps `~/.config/ocnus/projects` and `PROJECT.md`.
While it has no `spaces` folder, ocnus finds its spaces there, makes a new one there too and moves nothing.
Each of those spaces has its doc under that name, and its `CLAUDE.md` and `AGENTS.md` link to it.

- **Make one:** `ocnus space new <name>`, then `ocnus space add <name> <path>` for each repo.
  The repo must already be cloned on this machine.
  Paths after the name add those repos as the space is made: `ocnus space new <name> <path>...`.
  Every one is checked first, and a path that is not a repo stops it with nothing made.
- **Make one in Herdr:** click the `+` at the top of the Ocnus spaces panel (on the `default`, `showcase` and `vibe` layouts) and choose a repo's folder.
  The New space dialog suggests a name from the folder, lists the repo, and can add more.
  Create makes the space with `ocnus space new` and shows it; whatever the command refuses (a name in use, a folder that is not a repo) is shown in the dialog.
- **Open it:** `ocnus space open <name>` rebuilds the links and shows the space in Herdr, making Herdr's space for it if it is not open.
  Herdr's space has the space's folder as its folder.
  A Herdr space with that folder is the space's; failing that, so is the one holding a terminal that herdr-core labels `ocnus.space=<name>`, as the app's space for agents started while it was closed does (see [Writing the card up](writing-the-card-up/the-tab-and-its-terminal.md)), so the space does not get a second one.
  That second look needs `jq`.
  The app has to be open: with it closed, `space open` says to open Herdr and run it again, and changes nothing, not even the links.
- **List them:** `ocnus space ls`.
  `--json` prints the same list as JSON, under the key `spaces`, with each space's folder; the Ocnus spaces, Cards and Steps panels read it.
- **Check them:** `ocnus status` reports a repo that has moved or gone, and a `SPACE.md` that is still the template.
  Delete the template's first line once you have filled it in.
- **Remove a repo:** delete its line from `repos`; the next `open` drops its link.
  To remove a space, close it in Herdr and delete its folder.
- **The linked repos are shared.**
  A repo in two spaces is the same clone in both, so switching branches in one changes it in the other.
