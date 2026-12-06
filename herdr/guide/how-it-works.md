# How it works

Herdr reads its whole interface from files in `~/.config/herdr-app`.
This repo holds the mods and the layouts we own, and each machine symlinks them into that folder.
The linked files are the tracked files, so a `git pull` is all it takes to update a machine.

The skills are in [../../skills/](../../skills/), outside `herdr/`.
They are linked into `~/.claude/skills` (`CLAUDE_CONFIG_DIR` picks another `~/.claude`) by the `ocnus install` and `ocnus update` that link the mods and layouts.
So are the phase profiles in [../../agents/](../../agents/), into `~/.claude/agents`: the ones `task new` and `task build` start `claude` with.

Per-machine things stay out of the repo: the Herdr account, `settings.json`, `keys.json`, and which layout is showing.
