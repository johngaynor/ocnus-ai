# What a machine needs

ocnus runs on macOS or Linux.
It needs:

- [Herdr](https://herdr.dev), with the `herdr-app` and `hc` commands its install brings, and `~/.local/bin`, where it puts them, on your `PATH`.
  Its app has to be opened once, and signed in, before ocnus's panels can be linked into it, but not before `ocnus install`; see [Setting up a machine](setting-up/install.md).
- [Claude Code](https://claude.com/claude-code), as the `claude` command: the harness each agent runs in, unless `OCNUS_HARNESS` names another.
- Node, with npm, to install ocnus and to update it; see [Setting up a machine](setting-up/install.md).
- A Linear API key with Write permission, saved with `ocnus linear key`; see [herdr/guide/seeing-a-spaces-cards.md](../herdr/guide/seeing-a-spaces-cards.md).
- `git`, `jq`, `curl`, `sqlite3`, which macOS ships, and `gh`, signed in with `gh auth login`, or with the forge on GitLab, `glab` in its place, signed in with `glab auth login` (see [Setting up a machine: the forge](setting-up/forge.md)).
  `curl` and `jq` reach Linear, `jq` also reads the settings file, `sqlite3` records the hand-offs (see [herdr/guide/hand-offs/store-and-panels.md](../herdr/guide/hand-offs/store-and-panels.md)), and `gh`, or `glab`, opens and watches the pull requests (see [Tasks: the pr step](tasks/pr-step.md) and [Tasks: ocnus's watch on the merges](tasks/merge-watch.md)).
- For `ocnus web` alone, [Tailscale](https://tailscale.com/download), running and signed in, with MagicDNS and HTTPS turned on for the tailnet; see [Tasks: the web page](tasks/the-web-page.md).
  No other command needs it.
- `perl` with its `JSON::PP`, which macOS ships, for the hook that keeps every agent from merging, turning on auto-merge, running a pull request's check again and reading ocnus's env file (see [Tasks: the rules hook](tasks/rules-hook.md)).
  On a machine without them, an agent starts without that hook.
