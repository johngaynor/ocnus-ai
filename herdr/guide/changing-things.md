# Changing things

Work from a git clone of ocnus, set up as [Tasks: working on ocnus itself](../../guide/tasks/working-on-ocnus.md) says.

- A clone links Herdr to the working files and updates with `git pull`.
  If the machine was set up through npm first, remove the old links in `~/.config/herdr-app/mods` and `layouts` before installing from the clone, because existing links are never replaced.
- Edit files in the clone, not in `~/.config/herdr-app`: the links mean they are the same files.
- Herdr does not notice edits made through a link straight away.
  Run `ocnus update --no-pull` to refresh it without pulling.
- Run `herdr-app check herdr/mods/<name>` after editing a mod.
  The `jsconfig.json` and `.d.ts` files it writes into the mod's folder are git-ignored, and go with a task's worktree when the task finishes.
- In a task's worktree, the build step and the review step check a mod change with the `mod-check` skill in `.claude/skills/mod-check/`.
  Its `spec-diff.sh` diffs what `herdr-app check --print-spec` prints for the worktree's copy of each changed mod against origin/main's copy, since Herdr itself loads the live copy's mods.
- Herdr's shipped layouts and mods are read-only.
  To build on one, clone it (`herdr-app do layout.clone '{"name":"main","as":"<name>"}'`) and move the clone here.
