# How it works

Herdr reads its whole interface from files in `~/.config/herdr-app`.
This repo holds the mods and the layouts we own, and each machine symlinks them into that folder.
A machine installed through npm updates with `ocnus update`, which installs ocnus again from its update channel (see [Keeping a machine up to date](keeping-a-machine-up-to-date.md)).
On a clone, the linked files are the tracked files, so a `git pull` updates them, which `ocnus update` runs there instead.

The skills are in [../../skills/](../../skills/), outside `herdr/`.
They are linked into `~/.claude/skills` (`CLAUDE_CONFIG_DIR` picks another `~/.claude`) by the `ocnus install` and `ocnus update` that link the mods and layouts.
So are the phase profiles in [../../agents/](../../agents/), into `~/.claude/agents`: the ones `task new` and `task build` start `claude` with.

Per-machine things stay out of the repo: the Herdr account, `settings.json`, `keys.json`, and which layout is showing.
