# Changing things

- Work from a git clone, not the npm install: clone the repo and run `cli/ocnus install` from it.
  A clone links Herdr to the working files and updates with `git pull`.
  If the machine was set up through npm first, remove the old links in `~/.config/herdr-app/mods` and `layouts` before installing from the clone, because existing links are never replaced.
- Edit files in the clone, not in `~/.config/herdr-app`: the links mean they are the same files.
- Herdr does not notice edits made through a link straight away.
  Run `ocnus update --no-pull` to refresh it without pulling.
- Run `herdr-app check herdr/mods/<name>` after editing a mod.
  The `jsconfig.json` and `.d.ts` files it writes into the mod's folder are git-ignored, and go with a task's worktree when the task finishes.
- In a task's worktree, the build step and the review step check a mod change with the `mod-check` skill in `.claude/skills/mod-check/`.
  Its `spec-diff.sh` diffs what `herdr-app check --print-spec` prints for the worktree's copy of each changed mod against origin/main's copy, since Herdr itself loads the live copy's mods.
- A worktree's copy of the CLI, `./cli/ocnus` in a git worktree of this repo, runs only the commands that read:

  - `billing` alone or with `--json`
  - `channel` alone or with `--json`
  - `help`
  - `host` alone or with `--json`
  - `host report`
  - `linear archive` alone or with `--json`
  - `linear moves <team>`
  - `profile ls`
  - `space ls`
  - `space team <name>`
  - `status`
  - `task asks`
  - `task events`
  - `task findings`
  - `task log`
  - `task ls`
  - `task report`
  - `tests` alone or with `--json`
  - `usage` alone or with `--json`

  Any other command stops before it changes anything, and says to run plain `ocnus` for a card's own steps, to write a test case to try the command, or to run it for real with `OCNUS_LIVE=1 ./cli/ocnus …`.
  Plain `ocnus` is never stopped.
- Herdr's shipped layouts and mods are read-only.
  To build on one, clone it (`herdr-app do layout.clone '{"name":"main","as":"<name>"}'`) and move the clone here.
