# Tasks: `task resume`

A card whose tab is closed, such as one ocnus parked once its agent asked you something (see [Parking a card once it asks](#parking-a-card-once-it-asks)), or one you closed with the card list's Close while it waited on your answer, can be brought back where its session stopped.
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
- **It refuses a card whose session a `task close` still waits to put away**, as the one that parks a card (see [Parking a card once it asks](#parking-a-card-once-it-asks)), since that close may yet close its tab with whatever runs in it.
  Run it again once the close has ended.
- **Whatever stops it, it says why**, opens no tab, starts no terminal, types nothing, and exits non-zero.
- **`task build --continue` continues a build session with the same code**, from the task's tab (see [Tasks: `task build`](task-build.md)).
- **The session it continues starts on the profile its phase has now**, as `claude` starts on it again, so after an `ocnus update` that changed what its skills need, the agent has the tools that profile gives.
  For an agent still at work in the card's open tab, which this refuses, run [`task restart`](task-restart.md) instead: it ends the session there and starts a fresh one, on that profile too, that carries on from the card's hand-offs.

## Parking a card once it asks

An agent that has asked you something has nothing to do until you answer, so ocnus puts its session away and parks the card until then, and your answer brings the session back.

- **`task handoff` parks the card once it has recorded the agent's `needs-human` hand-off**, in the write-up phase, on a research card and in the build phase.
  It parks a stacked slice the same way once its pr step records a wait for the pull request of the slice below to open, `waiting`, though that asks you nothing, and [ocnus's watch on the merges](merge-watch.md) brings it back once that pull request is open, or the slice below has merged, or to ask you what to do once the slice below has failed or has no task on this machine (see [Tasks: stacking slices](stacking-slices.md)).
  It starts [`task close`](task-close.md) for the session of the phase the card is in, detached in herdr-core, as `task start` starts it for a write-up session, and says so on its error output.
  That waits for the turn in which the agent asked to end, ends the session with `/exit`, waits for the tab's own shell, and closes the tab, or ends its terminal in herdr-core with the Herdr app closed.
- **It puts the session away only while the card still waits on that question**, checked once the turn has ended, just before `/exit`.
  An answer you type in the tab before then is taken by the agent, which records it, so the session is left as it is, its tab open.
  So is a session whose agent has asked again since, which that question's close puts away, while a card you close meanwhile has its session put away all the same.
- **Each question's close has a name of its own**, `ocnus-close-asked-<id>`, or `ocnus-close-build-asked-<id>` in the build phase, after the question alone, so that it never stops another close from starting, and fits in the 32 characters herdr-core takes for a name whatever the card's ID.
  The close of a question asked again, `task start`'s, the card list's Close and a research card's end each start beside it, and it gives way to any of the last three, which puts the session away instead.
- **`/exit` never comes after what you write in the tab.**
  `hc` holds a send back while you have a draft in the tab's input, and types it after what you send, so while it holds `/exit` back, the close looks at the agent every second.
  Once what you send starts the agent's turn, or the card no longer waits on the question, it stops the send and leaves the session as it is, and it stops one still held back after 10 seconds the same way.
- **Until that close has ended, the card is not parked yet**, so that nothing types into a tab it may still close.
  [`task answer`](task-answer.md) waits for it to end, then resumes the card it parked, or gives the answer to the agent it left, and this command and ocnus's watch on the merges leave the card alone until then.
- **The card stays where it is.**
  Its task, its worktrees and its branch are left as they are, a research card's task among them, nothing more is recorded, and the card stays where it is in Linear.
- **An agent that does not exit is never killed.**
  When it has not exited 30 seconds after `/exit`, its tab stays open, as `task close` leaves it.
- **Only a session this command can continue is put away**, so that your answer can bring it back: a Claude Code session recorded for the phase, whose transcript Claude Code still keeps, with `claude` as the harness here and on the `PATH`.
  Any other agent stays open in its tab, as before, and so does every agent while Herdr's `hc` is not installed.
  An agent waiting on a permission prompt or a sign-in records no hand-off, so it is not parked either.
- **Your answer brings the session back**: [`task answer`](task-answer.md), an option or `Brief me & open →` in Needs you, a click on the card's row in the card list, or this command.
  [ocnus's watch on the merges](merge-watch.md) brings it back too, for a pull request of the card's closed without merging or in conflict.
- **A session brought back stays open until it asks again**, however long you take to answer.
  Its `answered` and `done` hand-offs put nothing away, and only its next `needs-human` hand-off, or a wait for the pull request below, parks the card again.
