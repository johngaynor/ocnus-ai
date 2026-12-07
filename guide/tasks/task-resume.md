# Tasks: `task resume`

A card whose tab is closed, such as one you closed with the card list's Close while it waited on your answer, can be brought back where its session stopped.
One command opens the card's tab again, in the phase the card is in, and continues its agent's Claude Code session there, with its whole conversation, so that you can answer it in your own words.

```sh
ocnus task resume <space> <card> [--no-focus] [--] [<message>]
```

- **It continues the session of the phase the card is in**, as its latest hand-off says, the way [`task close`](task-close.md) picks the session it puts away.
  Until the work starts, that is the write-up session, or a research card's session, and from `start` on it is the build session.
  Of that phase's sessions, it is the newest one `task new` or `task build` recorded (see [Hand-offs: Claude Code sessions](../../herdr/guide/hand-offs/sessions.md)), continued by its ID with `claude --resume=<ID>`.
  A research card's session is recorded as a write-up session, as `task new` starts it.
- **It opens the tab as the phase opened it first**, under the same name and in the same folder.
  A write-up card's tab is named after the card, in the space's folder, as `task new` opens it.
  A research card's tab is named after the card too, in its task, or in its worktree when the task has one.
  A card in its build phase gets its task's tab, named after the task's folder, in the task, or in its worktree when the task has one, as `task start` opens it.
  With the Herdr app closed, herdr-core starts the tab's terminal itself, with the labels that make the app show it as a tab of the space once it is opened, as `task new` does.
- **The tab runs `ocnus task resume <space> <card> --in-tab --`**, followed by the message when you give one.
  That starts `claude` on the phase's profile, model and effort, `ocnus-write-up`, `ocnus-research` or `ocnus-build`, which a bare `claude --resume` would not give it, and continues the session in the folder it was started in.
  A message goes to the agent as if you had typed it in the tab; with none, the session opens and waits for you.
  `--` ends the options, so that a message that starts with `-`, such as one written as a list, is still the message: give your own after `--` too, as in `ocnus task resume <space> <card> -- '- one'`, since without it the command takes it for an option and stops.
  The message reaches `claude` after `--` too, for the same reason.
  A build agent is named its space and card, as `task build` names it, so that `ocnus tests run` records its test runs as the card's.
  No session is recorded for it, since it is the same conversation.
- **A tab of the card's still open with only its shell running**, as once its agent has exited there, gets the same command typed into its shell instead, as [ocnus's watch on the merges](merge-watch.md) wakes an agent that has exited, and no second tab is opened.
- **Run in the card's own tab**, in its shell once its agent has exited there, it continues the session in that terminal, in its own place, and opens and types nothing.
  Its own terminal is never taken for the card's agent, but another terminal of that tab whose agent still runs is refused, as from anywhere else.
- **With `--no-focus`**, the tab opens without Herdr showing it, or the space it is in, as `task new --no-focus` opens one.
- **It refuses a card whose agent is still in its tab**, whatever the agent is doing there: working, waiting on you, done with its turn, hit an error, or running a program that reports no status.
  Go on in that tab instead.
- **It refuses a card with no session to continue**: one that has ended, merged or closed; one with no session recorded for its phase; one whose session ran on a harness other than Claude Code, whose sessions ocnus cannot continue; and one whose transcript Claude Code no longer keeps.
  It refuses too when the harness ocnus starts agents in is not `claude`, since `--resume` is Claude Code's, and for a research card or a card in its build phase with no task on this machine to open the tab in.
- **Whatever stops it, it says why**, opens no tab, starts no terminal, types nothing, and exits non-zero.
- **`task build --continue` continues a build session with the same code**, from the task's tab (see [Tasks: `task build`](task-build.md)).
