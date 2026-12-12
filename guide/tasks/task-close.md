# Tasks: `task close`

Once a card's build phase has started, its write-up session has nothing left to do.
Nor has it once `task start` has held the card for a card that blocks it: all there is to know of a held card is in Linear, its status and its blockers, and the watch opens a new build tab once it starts the card.
One command ends the session and closes its tab.
`task start` runs it itself, so that finished write-up sessions do not pile up, and you run it only for a write-up session it left open, with `--write-up` once the card's build phase has started.
The card list's Close runs it too, with `--detach`, for a card that is Stuck or whose agent's turn has ended, so that you can put its session away from its row in Agents (see [The card list](../../herdr/guide/mods/card-list.md#the-card-list)).
For a card in its build phase, that is its build session, in its task's tab: the command ends it and closes that tab the same way, and leaves the task as it is.
A researched card's session, in a tab of the same name, has nothing left to do once you have closed the card before its approval, at research or at a write-up step after it, so `task handoff` runs the same command the same way once it has recorded the card's end, and the command calls it the research session (see [Tasks: research before the write-up](research-cards.md)).
Nor has a write-up session once you have told its agent at define, plan or breakdown that the card is done, or to cancel it, so `task handoff` runs the command with `--write-up`, the same way, once it has recorded that end (see [Hand-offs: cards closed before they are built](../../herdr/guide/hand-offs/closed-cards.md)).
Nor has any agent once it has asked you something, in any phase, until you answer, so `task handoff` runs the command the same way once it has recorded the agent's `needs-human` hand-off, for the session of the phase the card is in, and the card is parked until your answer brings the session back (see [Tasks: `task resume`](task-resume.md#parking-a-card-once-it-asks)).
For a researched card that has been closed, the command also throws away the research task `task new` made for it, once the agent has exited and before it closes the tab, or at once when no tab of the card's is open.

```sh
ocnus task close <space> <card> [--write-up] [--detach]
ocnus task close <space> <card> --task
ocnus task close <space> <card> [--write-up] --asked <question>
```

- **`task start` runs it detached**, as `hc run --bg --no-parent --rm --name ocnus-close-<card> -- ocnus task close <space> <card> --write-up`, with the card in lower case in the name, as `ocnus-close-abc-122`, in the space's folder, once the build tab is open, or once it has held the card and said so.
  A `task start` that stops for any other reason, before it has made the task or without opening its tab, starts none, and the write-up session stays open.
  For a sub-issue, it starts one for the card it was sliced from too, whose tab the sub-issue was written up in.
  When Linear cannot be asked, as with no key saved, `task start` cannot know a sub-issue's parent, so the parent's write-up session stays open then.
  `--write-up` keeps it to the card's write-up session, since `task start` has recorded the start by the time it runs, and the card is in its build phase.
  It waits for the write-up agent's turn to end, which is the turn in which it ran `task start`.
  Its terminal has none of ocnus's or Herdr's labels, so the Herdr app shows no tab for it and `host` counts no agent for it, and `--rm` removes it once it has ended.
  It is not a child of the tab it was started from, so it goes on when that tab closes.
  When an `ocnus-close-<card>` terminal is already waiting, hc refuses the name, and `task start` says one is already waiting.
  When it cannot be started, a note says so: close the tab yourself then.
- **It picks the session by the card's latest hand-off**, as `task log` picks the tab it looks for a card's agent in (see [Hand-offs](../../herdr/guide/hand-offs/stuck-agents.md)).
  Until the work starts, it is the write-up session, in the tab named after the card: at the steps `new`, `define`, `plan` and `breakdown`, at `research` and `quick`, and with no hand-off recorded.
  From `start` on, it is the build session, in the task's tab, which `task start` named after the task's folder: the card in lower case, alone or before a dash, as `abc-122-fix-it`.
  With `--write-up`, it is the session in the tab named after the card, whatever the card's latest hand-off.
  It looks for the tab among the terminals in herdr-core labelled `ocnus.space=<space>` and `ocnus.tab=<tab>`, and among the app's tabs in the space's folder while the app is open.
  With no such tab open, it says there is nothing to put away.
  Another space's tab of the same name is not the card's.
- **It waits for the agent's turn to end.**
  For each terminal in the tab, it reads what hc says the program is doing.
  While the agent is working, it waits with `hc wait`.
  An agent that hc says is working counts as idle once its turn has ended since the card's latest hand-off, as the turn hooks of its own terminal tell it, since Claude Code says working for as long as a background shell its session started still runs (see [Tasks: the turn hooks](turn-ends.md)).
  So does one whose own turn has ended while the first subagent it started has run for 30 minutes, as one that has hung, as the subagent hooks of its own terminal tell it (see [Tasks: the subagent hooks](subagents.md#past-30-minutes)).
  The card's own Claude Code that reports no status counts as idle too once its turn hooks say it is at rest there (see [Tasks: the turn hooks](turn-ends.md#an-agent-that-reports-no-status)).
  An agent that looks hung, working with nothing of the card's to wait on and no sign of work for 10 minutes, would never end its turn (see [Tasks: `task log`](task-log.md)).
  So it presses Esc in that terminal, once, with `hc keys`, and says so, to end the turn, and reads the agent again.
  Once hc says it is idle or done, or it is still working 5 seconds after Esc, the agent gets `/exit`, as one whose turn has ended does.
  Working after Esc is that turn still ending, though the agent no longer looks hung, since Claude Code writes Esc into its transcript, a sign of work.
  The card list's Close puts it away at once, without leaving a wait to herdr-core.
  While it is blocked on a person or hit an error, it checks every 5 seconds.
  It waits however long that takes.
- **Then it ends the session with `/exit`**, sent with `hc send`, and checks every second, for up to 30 seconds, until the tab's own shell is back in the foreground with no status.
  It sends `/exit` without `$HC_TERMINAL_ID`, the terminal it runs in, so that Claude Code reads it as the command whatever terminal runs `task close`, such as a Brainstorm chat's.
  hc marks text sent from an agent's terminal as a message from that terminal, as `<hc from="t6">/exit</hc>`, which Claude Code answers in words instead of exiting.
  When the agent begins a turn on `/exit` all the same, as one that took it as a message does, it says so at once, without the 30 seconds.
  It tells such a turn from the file that marks the agent's prompts, by a `go` written there from that terminal since `/exit` was sent, in place of the line it held just before, and not from hc, which says the agent started on `/exit` while a background shell or subagent its session started still runs, though it read `/exit` as the command (see [Tasks: the turn hooks](turn-ends.md)).
  That file is the subagent hooks' turn file where the session has one, since a background subagent's tool calls write `go` into the turn hooks' file too, and the turn hooks' file otherwise.
  A session with neither, as one started before the hooks were given, is told by hc saying it started on `/exit`.
  When hc refuses `/exit`, it says hc's reason.
  While a background shell of the session still runs, Claude Code answers `/exit` with its `Background work is running` dialog, which asks to confirm the exit, and waits there.
  So while the agent has not exited, it reads the tab's screen with `hc read`, and when the screen ends with that dialog, it presses `1`, `Exit and stop tasks`, once, with `hc keys`, says so, and gives the agent its 30 seconds again from then.
  At any other screen, such as another prompt or dialog, or one hc cannot read, it presses nothing, since a key pressed there could answer something else.
  The tab's command is the login-shell wrapper that `task new` gives it, so a shell is left there once the agent exits.
- **Then it stops what the session left running.**
  Claude Code may leave background shells its session started running as it exits, such as a `tail -f /dev/null` an agent left going, so they would run on with no session left to end them.
  Just before it sends `/exit`, it notes every process under the agent, the program in the terminal's foreground, and when each one started.
  Once the agent has exited, each of them that still runs with the same start, and anything under it, gets TERM, and what still runs 3 seconds later gets KILL, and it says which it stopped.
  A process given one of their pids since, and every process that was not under the agent, is left as it is.
- **Then it closes the tab**, as `task finish` closes a task's: with the app open, the tab of that name, with `tab.close`; then, with the app open or closed, each terminal still labelled for it in herdr-core, with `hc kill`, which covers a tab the app shows under another name.
  Opening the app after that shows no tab for it.
- **A build session's task stays as it was.**
  Its folder, its worktrees and its branch are left for `task finish`, or for you, and nothing is recorded, so the card stays where it is in Linear and in `task log`.
  With its task's tab closed the card is no longer running, so its row leaves Agents, unless the card is then parked.
- **The clean exit archives the session in the Claude app.**
  With Remote Control on, Claude Code archives its session in the Claude app's list as it exits.
  `hc kill` hangs up and then escalates, which can skip that, so it never ends a live agent: when the agent has not exited 30 seconds after `/exit`, has begun a turn on it or was not sent it, or a terminal in the tab runs a program that reports no status, but for the card's agent at rest, or that hc cannot answer for, it ends nothing and leaves the tab open, saying so, and exits non-zero.
  For a program that reports no status, it says to close the tab yourself once it is done with, and for one that shows only while it waits for the agent's turn to end, it says to look in the tab.
  The session's transcript is not touched, so `claude --resume` still opens it.
- **A card that waits on you is parked once its tab has closed**, as one waiting on your answer, your approval or your merge, since ocnus can continue the session put away (see [Tasks: `task resume`](task-resume.md)).
  `task handoff` puts the session away at every such stop, once the agent has recorded its `needs-human` hand-off and its turn has ended, when ocnus can continue the session.
  Its row stays in Agents in the card list, with its word and without Close, and `task answer`, `task resume`, ocnus's watch or a click on its row brings the session back.
- **Only the session's own tab** is put away.
  For a write-up session, the build tab, other cards' write-up tabs and the terminal `task start` was run in stay open, and a card with no write-up tab open starts as before.
  For a build session, the card's write-up tab, when it is still open, and every other card's tabs stay open.
- **With `--detach`, it waits for nothing**, as the card list's Close runs it, since Herdr gives a mod's command 10 minutes at most and a turn can last longer.
  The web page's Close runs it so too (see [Tasks: the web page](the-web-page.md)).
  Before anything else, it asks Linear which machine holds the card, as `task resume` does, and stops, putting nothing away and saying which machine holds it, when another machine holds it or has taken it since (see [Tasks: `task handover` and `task pickup`](task-handover.md#the-machine-a-card-was-taken-from)).
  It makes the same checks first, and stops where they stop.
  When no agent in the tab is working, but for one that looks hung, blocked or has hit an error, it puts the session away at once, in the same run, as above, but fails, leaving the tab open, when an agent has begun a turn since it checked.
  Otherwise it starts `task close` detached, as `task start` does, says so and exits 0, and herdr-core waits for the turn to end, however long that takes.
  For a build session, that terminal is named `ocnus-close-build-<card>`, as `ocnus-close-build-abc-122`, and runs `ocnus task close <space> <card>`, so it is never taken for the `ocnus-close-<card>` that `task start` started for the card's write-up session, which may still wait.
  While it waits, the card's `closing` is `true` in `task log <space> --json`, and Close reads Closing… (see [Hand-offs](../../herdr/guide/hand-offs/stuck-agents.md)).
  When a terminal of that name is already waiting, it says so and starts nothing more.
  When herdr-core cannot start it, it says why and exits non-zero.
  Whatever stops it, it says on its error output, in its own words, which the card list shows in a notification.
- **With `--task`, it throws away the task of a quick card whose build step handed it back for the full write-up**, and puts its build session away (see [Tasks: quick cards](quick-cards.md)).
  `task new` starts it so, detached, once it has opened the write-up tab of a card whose latest hand-off is `build` `done, then define`.
  It waits for the build agent's turn to end, which is the turn in which it ran `task new`, and ends the agent's Claude session with `/exit`.
  Then it removes each of the task's worktrees, deletes the task's branch in each repo and removes the task's folder, and closes the task's tab, the one named after that folder.
  It deletes from origin too the wip ref that the build step's hand-offs pushed the task's commits to, `refs/ocnus/wip/<branch>` (see [Tasks: `task handover` and `task pickup`](task-handover.md#the-card-in-linear-at-every-hand-off)), but not one at a commit that neither the task's branch nor the default branch has, as one a take left, which it leaves, saying so.
  It throws away work that is not committed and commits that are not merged, since you chose the full write-up, whose approval starts a new task.
  It checks first, before it ends the agent, and changes nothing when a worktree of the task is locked, is not on the task's branch, or is on a branch that has an upstream or is on origin, which may be a pull request's: it says why and exits non-zero, and the task and its tab stay.
  It is refused for a card whose build step has not handed it back, since such a card's task holds the work its pull requests come from.
  It is refused while a terminal in the task's tab runs a program that reports no status, or that hc cannot answer for, and says to close the tab yourself once it is done with, then run it again.
  It is refused with `--detach` too, since it waits for the build agent's turn.
  It is refused with `--write-up` as well, which keeps `task close` to the tab named after the card.
- **With `--asked` and a question's id, it is the close that parks a card**, as `task handoff` starts it once the agent has recorded that question (see [Tasks: `task resume`](task-resume.md#parking-a-card-once-it-asks)).
  It puts the session away only while the card still waits on that question once the turn has ended, or the card has been closed, and no `task close` of the same session without `--asked` waits in herdr-core, which it gives way to.
  While `hc` holds its `/exit` back, as it does while someone writes in the tab, it looks at the agent every second, and stops the send once the agent starts a turn, the card moves on, or 10 seconds have passed.
  Otherwise it leaves the session as it is, its tab open, says why and exits 0.
  herdr-core runs it under a name of its own, after the question alone, `ocnus-close-asked-<id>`, or `ocnus-close-build-asked-<id>` for a build session, so that a close started while it waits, such as the card list's Close, never finds its name taken.
  It is never given with `--detach` or `--task`.
- **It refuses to run in the tab it would close** (`$HC_TERMINAL_ID` is one of its terminals), where it would wait on its own turn.
  It changes nothing then.
- **It needs `jq` and `hc`**, and stops before it changes anything without either, or when neither herdr-core nor the app can list the space's tabs.
  It changes no file on the machine, but for the task it throws away: the research task of a researched card that has been closed, or with `--task` that of a quick card handed back for the full write-up.
