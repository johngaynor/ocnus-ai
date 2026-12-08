# How it works

Herdr reads its whole interface from files in `~/.config/herdr-app`.
This repo holds the mods and the layouts we own, and each machine symlinks them into that folder.
A machine installed through npm updates with `ocnus update`, which installs ocnus again from its update channel (see [Setting up a machine: keeping it up to date](../../guide/setting-up/install.md#keeping-it-up-to-date)).
On a clone, the linked files are the tracked files, so a `git pull` updates them, which `ocnus update` runs there instead.

The skills are in [../../skills/](../../skills/), outside `herdr/`.
They are linked into `~/.claude/skills` (`CLAUDE_CONFIG_DIR` picks another `~/.claude`) by the `ocnus install` and `ocnus update` that link the mods and layouts.
So are the phase profiles in [../../agents/](../../agents/), into `~/.claude/agents`: the ones `task new` and `task build` start `claude` with.

- **Remove one from a machine:** delete its link in `~/.config/herdr-app/mods` or `layouts`.
  The next `ocnus update` will link it again, so remove it from the repo to drop it everywhere.
- **A folder left behind on a clone:** a mod is linked only while its folder has a `mod.json`, and a skill only while its folder has a `SKILL.md`; a folder without one is not linked, and `ocnus status` does not list it.
  When a mod is renamed or removed upstream, `git pull` can leave its folder behind, holding only the `jsconfig.json` and `gpui-kit.d.ts` that `herdr-app check` writes and git ignores.
  `ocnus update` removes that mod's link and says so, and leaves the folder, which you can delete by hand.
  A machine installed through npm never has one, since npm replaces the whole package.
- **Herdr updates itself:** it replaces its own shipped mods and layouts on every start and leaves ours alone, because ours have different names.
  That is why the Ocnus spaces panel is the `ocnus-spaces` mod: `spaces` is Herdr's own, a real folder in `~/.config/herdr-app/mods`, which `ocnus update` leaves as it is.
- **Something broke the window:** `ctrl-alt-shift-escape` always returns Herdr to its own `main` layout.

Per-machine things stay out of the repo: the Herdr account, `settings.json`, `keys.json`, and which layout is showing.
