# Setting up a machine: uninstalling

`ocnus uninstall` takes ocnus out of the tools on a machine and keeps its data, so that `ocnus install` brings everything back but starting the web page at login, which `ocnus web login on` turns on again.
`ocnus uninstall --purge` goes on to remove the data and the task worktrees too, as [Removing the data too](#removing-the-data-too) says.
`ocnus uninstall --purge --transcripts` also removes Claude Code's transcripts of ocnus's tasks and Brainstorm chats, as [Removing the transcripts too](#removing-the-transcripts-too) says.

```sh
ocnus uninstall                        # say what goes and what stays, then ask
ocnus uninstall --yes                  # the same, without the question
ocnus uninstall --purge                # the same, then the task worktrees and ~/.config/ocnus
ocnus uninstall --purge --force        # the same, even where a task's worktree has changes
ocnus uninstall --purge --transcripts  # the same, then Claude Code's transcripts of ocnus's sessions
```

## What it removes

- Every link into this ocnus that `install` made: the mods and layouts in Herdr's folder, `~/.config/herdr-app`, the skills in `~/.claude/skills` and the phase profiles in `~/.claude/agents`.
  On a clone, the `~/.local/bin/ocnus` link goes too, while it points at the clone.
- The dev profiles a clone writes into `~/.claude/agents`, `ocnus-reviewer.md` and `ocnus-verifier.md`: each file whose `# Written by ocnus from` mark names a source in this ocnus.
- The launchd agent, `~/Library/LaunchAgents/com.johngaynor.ocnus.merges.plist`, which it boots out of launchd before it removes the file.
- The launchd agent that starts the web page at login, `~/Library/LaunchAgents/com.johngaynor.ocnus.web.plist`, when `ocnus web login on` wrote it, which it boots out the same way, as `ocnus web login off` does (see [Tasks: the web page at login](../tasks/the-web-page-at-login.md)).
  A page that serves is left as it is, until `ocnus web stop`.
- ocnus's watch on the merges and the host recorder, the terminals `ocnus-merges` and `ocnus-host` in herdr-core, which it stops while herdr-core runs.

With `HERDR_APP_HOME` or `CLAUDE_CONFIG_DIR` set, in your shell or in ocnus's env file, it removes them from the folders those name, as `install` linked them there, and the default places are left as they are.
A real file, a link that points somewhere else, and a profile without the mark, or with the mark of another clone, are left as they are.
So are the folders, even when nothing is left in them.

Once the links are gone, it refreshes Herdr while the app is open, so that ocnus's panels go without a restart.
When the layout showing is one of ocnus's, such as `default` or `vibe`, it switches Herdr to its own `main` layout and leaves it there.
Any other layout is switched away from and back, as `install` refreshes it.
With the app closed, it switches nothing, and the app starts without ocnus's mods and layouts.

## What it keeps

Without `--purge`, it leaves `~/.config/ocnus`, or the folder `OCNUS_HOME` names, as it is: the spaces and their tasks, with their worktrees, the settings, the keys in `.env`, the hand-offs and what the host recorder recorded.
Recording stays on, so the recorder starts again with the first agent after an install.
Without `--purge`, it never removes the npm package either.
With `--purge` too, it never removes Herdr itself, Linear cards, pull requests on GitHub, the branches in your repos, or the trust entries in Claude Code's own file, `~/.claude.json`.

## Before it removes anything

It refuses while agents still run in ocnus's tabs: a card's agent, in any of its steps, or a Brainstorm chat.
It names each one by its space and its tab, says to close those tabs first, and removes nothing, with `--yes` too.
An agent that has exited, leaving its shell in the tab, does not count.
With herdr-core not running, no agent can run, so there is nothing to check.

Then it prints what it will remove and what it keeps, and asks `Remove them? [y/N]`.
It reads the answer from its input, so `echo y | ocnus uninstall` answers it too.
`y` or `yes` goes on.
Any other answer, or none, removes nothing, says to run it again with `--yes`, and exits 1.
`--yes` skips the question.
`--purge` and `--force` are as [Removing the data too](#removing-the-data-too) says, `--transcripts` is as [Removing the transcripts too](#removing-the-transcripts-too) says, and any other option is refused.

## Removing the data too

`ocnus uninstall --purge` does all of the above, then removes what a plain `ocnus uninstall` keeps.

- Each task's worktree, which it removes with `git worktree remove`, as `ocnus task finish` does, so that no repo still lists a worktree that is gone.
  A worktree git cannot read goes with the folder.
- `~/.config/ocnus`, or the folder `OCNUS_HOME` names, whole: the spaces and their tasks, the settings, the keys in `.env`, the hand-offs and what the host recorder recorded.
  A space's links to its repos go with it, and the repos they lead to are left as they are.
- On a machine installed through npm, the package, last, with `npm uninstall -g @johngaynor/ocnus`.
  With npm not on your `PATH`, it says to run that command yourself.

Each task's branch stays in its repo, with its commits, and it lists each one under what it keeps, as `<repo>: <branch>`.
On a clone, the clone is left as it is, and its own copy, `<clone>/cli/ocnus install`, sets ocnus up again, with no data.

Before it removes anything, it checks each task's worktree for changes that are not committed: staged, unstaged or untracked.
While any has some, it refuses, lists each such worktree with its files, and removes nothing.
Ignored files do not count.
`--force` skips that check, and the changes go with the worktrees, so commit or move what you want to keep first.
`--force` never goes past agents that still run in ocnus's tabs: close those tabs first, as for a plain `ocnus uninstall`.
`--force` without `--purge` is refused.

It refuses, too, when the folder it would delete is `/`, your home folder or a folder that holds it, or holds this ocnus or a repo that a space links to or a task's worktree is of.
When git refuses to remove a worktree, it stops there, with git's reason, before the folder is touched, and running it again goes on from there.

## Removing the transcripts too

Claude Code keeps a transcript of each session in its own folder, `~/.claude`, or the one `CLAUDE_CONFIG_DIR` names, filed under the folder the session started in.
`--purge` leaves them all, those of ocnus's tasks and Brainstorm chats among them, since they are Claude Code's and you may want them.
`ocnus uninstall --purge --transcripts` removes those of ocnus's tasks and Brainstorm chats too, once the task worktrees are removed and before it deletes `~/.config/ocnus`.
They are the sessions started in `~/.config/ocnus`, or the folder `OCNUS_HOME` names, or in a folder under it, as every task's agent and every Brainstorm chat is.
The folder each transcript records that its session started in decides, so the transcripts of every other folder stay, even those of a folder whose name starts as ocnus's does, such as `~/.config/ocnus-x`.
A folder of transcripts goes whole, with its subagents' transcripts, unless it holds another folder's too, as when Claude Code names two folders alike, and then only ocnus's go.
A transcript that records no folder stays.
It counts what it removes under what it removes, and says it keeps the rest.
`--transcripts` without `--purge` is refused, and nothing is removed.
It never removes Claude Code's other files, such as the trust entries in `~/.claude.json`.

## Installing again

After a plain `ocnus uninstall`, `ocnus install` brings back everything `uninstall` removed but starting the web page at login: the links, the dev profiles, the launchd agent that wakes ocnus's watch on the merges and Herdr's panels.
When `uninstall` turned starting the web page at login off, it says as it ends to run `ocnus web login on` after `ocnus install`, which turns it on again.
On a machine installed through npm, `ocnus` is still on your `PATH`, so run `ocnus install`.
On a clone, the `PATH` link is gone, so run the clone's own copy, `<clone>/cli/ocnus install`, which puts the link back.
`uninstall` ends by naming the command to run.
