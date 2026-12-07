# Setting up a machine: uninstalling

`ocnus uninstall` takes ocnus out of the tools on a machine and keeps its data, so that `ocnus install` brings everything back.

```sh
ocnus uninstall          # say what goes and what stays, then ask
ocnus uninstall --yes    # the same, without the question
```

## What it removes

- Every link into this ocnus that `install` made: the mods and layouts in Herdr's folder, `~/.config/herdr-app`, the skills in `~/.claude/skills` and the phase profiles in `~/.claude/agents`.
  On a clone, the `~/.local/bin/ocnus` link goes too, while it points at the clone.
- The dev profiles a clone writes into `~/.claude/agents`, `ocnus-reviewer.md` and `ocnus-verifier.md`: each file whose `# Written by ocnus from` mark names a source in this ocnus.
- The launchd agent, `~/Library/LaunchAgents/com.johngaynor.ocnus.merges.plist`, which it boots out of launchd before it removes the file.
- ocnus's watch on the merges and the host recorder, the terminals `ocnus-merges` and `ocnus-host` in herdr-core, which it stops while herdr-core runs.

With `HERDR_APP_HOME` or `CLAUDE_CONFIG_DIR` set, in your shell or in ocnus's env file, it removes them from the folders those name, as `install` linked them there, and the default places are left as they are.
A real file, a link that points somewhere else, and a profile without the mark, or with the mark of another clone, are left as they are.
So are the folders, even when nothing is left in them.

Once the links are gone, it refreshes Herdr while the app is open, so that ocnus's panels go without a restart.
When the layout showing is one of ocnus's, such as `default` or `vibe`, it switches Herdr to its own `main` layout and leaves it there.
Any other layout is switched away from and back, as `install` refreshes it.
With the app closed, it switches nothing, and the app starts without ocnus's mods and layouts.

## What it keeps

It leaves `~/.config/ocnus`, or the folder `OCNUS_HOME` names, as it is: the spaces and their tasks, with their worktrees, the settings, the keys in `.env`, the hand-offs and what the host recorder recorded.
Recording stays on, so the recorder starts again with the first agent after an install.
It never removes Herdr itself, the npm package, Linear cards, pull requests on GitHub, the branches in your repos, or the trust entries in Claude Code's own file, `~/.claude.json`.

## Before it removes anything

It refuses while agents still run in ocnus's tabs: a card's agent, in any of its steps, or a Brainstorm chat.
It names each one by its space and its tab, says to close those tabs first, and removes nothing, with `--yes` too.
An agent that has exited, leaving its shell in the tab, does not count.
With herdr-core not running, no agent can run, so there is nothing to check.

Then it prints what it will remove and what it keeps, and asks `Remove them? [y/N]`.
It reads the answer from its input, so `echo y | ocnus uninstall` answers it too.
`y` or `yes` goes on.
Any other answer, or none, removes nothing, says to run it again with `--yes`, and exits 1.
`--yes` skips the question, and any other option is refused.

## Installing again

`ocnus install` brings back everything `uninstall` removed: the links, the dev profiles, the launchd agent and Herdr's panels.
On a machine installed through npm, `ocnus` is still on your `PATH`, so run `ocnus install`.
On a clone, the `PATH` link is gone, so run the clone's own copy, `<clone>/cli/ocnus install`, which puts the link back.
`uninstall` ends by naming the command to run.
