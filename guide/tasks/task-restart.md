# Tasks: `task restart`

A card's session gets its tools from its phase profile as `claude` starts, and keeps them while that `claude` runs, while it reads each skill's text afresh every time.
So after an `ocnus update` that changed what a phase's skills need, such as a tool the old profile did not give, a session that started before it cannot do what its skills now say until `claude` starts again.
Continuing it, as [`task resume`](task-resume.md) and `task build --continue` do once its agent has exited, starts `claude` again on the profile as it is now.
For an agent still at work in its tab, one command ends the card's session there and starts a fresh one, on the profile, model and effort the card's phase has now, with a first message made from the card's hand-offs, so that the card carries on where it stopped without you writing anything.
[`task log`](task-log.md) and the card list mark each card whose session started before its phase's profile last changed, naming this command, and mark it no more once the fresh session has started, or once `task resume` or `task build --continue` has continued the session on the profile as it is now.

```sh
ocnus task restart <space> <card>
```

The review step names this command when its session cannot start the `ocnus-defects` subagent because its tools were fixed before its profile gave it one: each round checks that first, and stops there with a `failed` hand-off (see [Tasks: the review step](review-step.md)).

- **It restarts the session of the phase the card is in**, as its latest hand-off says, the way [`task resume`](task-resume.md) picks the session it continues.
  Until the work starts, that is the write-up session, a researched card's too, in the tab named after the card, and from `start` on it is the build session, in the task's tab.
- **It waits for the agent's turn to end**, however long that takes, as [`task close`](task-close.md) does, then ends its Claude Code session with `/exit` and waits for the tab's own shell.
  An agent that looks hung, working with nothing of the card's to wait on and no sign of work for 10 minutes, is not waited for: it presses Esc in its terminal to end the turn, as `task close` does, and sends `/exit` once the agent is idle, or 5 seconds after Esc.
  The old session's transcript is kept, so it can still be opened with `claude --resume`.
  An agent that does not exit, such as one that takes `/exit` as a message, is left running, and no fresh session is started.
- **Once the turn has ended, it reads the card again before it types anything**, since the card may have moved on while the turn went on, as when its agent asked you something, which starts the close that parks the card, or started its task, which takes the card to its build session.
  Then the old session has ended, nothing is typed into the tab, and it says why and exits non-zero.
- **Then the tab's shell is given `ocnus task restart <space> <card> --in-tab=<phase>`**, which starts `claude` there, in the folder the phase's agent works in, as `task new` and `task build` start it.
  It names the phase whose session was ended, and starts no session of another phase, nor one a `task close` waits to put away.
  It runs on the phase's profile, `ocnus-write-up` or `ocnus-build`, with the model and effort the settings file names for it now, and with a new session ID.
  A build agent is named its space and card, as `task build` names it, so that `ocnus tests run` records its test runs as the card's.
- **A tab that holds only its shell**, as once its agent has exited there, has nothing to end, and gets the command typed into its shell straight away.
- **Run in the card's own tab**, in its shell once its agent has exited there, it starts the fresh session in that terminal, in its own place, and types nothing.
  Run by the card's agent, in its own terminal, it is refused, since it would wait on its own turn.
- **The first message is the phase's own**, as `task new` or `task build` starts the phase with it: the write-up phase's, the quick path's for a card started with `--quick`, the research step's for a researched card, at research or after it until the card is approved, or the build phase's.
- **Then it carries on from the card's latest hand-off**, from `prompts/task-restart.md`: it names the step, how it ended and what comes next, and has the agent read the card and its hand-offs first, since the old conversation is not there.
  After `done`, the agent goes straight on to the step in `next`.
  After `failed`, it runs that step again, given the reason it failed.
  After `needs-human`, it asks you the same question again, with its options, and waits for your answer, without recording the question again.
  After `answered`, it carries on with the step from your answer.
- **The fresh session is the card's newest session of its phase**, recorded as `task new` and `task build` record one (see [Hand-offs: Claude Code sessions](../../herdr/guide/hand-offs/sessions.md)).
  So from then on [`task resume`](task-resume.md), `task build --continue` and [ocnus's watch on the merges](merge-watch.md) continue it, not the old one.
- **It refuses a card whose tab is closed**, and says to bring it back with `task resume`, which continues its session.
- **It refuses a card whose session a `task close` still waits to put away**, as the one that parks a card once its agent asks (see [Tasks: `task resume`](task-resume.md#parking-a-card-once-it-asks)), since that close may yet close its tab with the fresh session in it.
  Run it again once the close has ended.
- **It refuses a card with no session to restart**: one that has ended, merged or closed; one with no session recorded for its phase; and one whose session ran on a harness other than Claude Code.
  It refuses too when the harness ocnus starts agents in is not `claude`, for a card in its build phase with no task on this machine, and for a tab whose terminal runs a program that reports no status.
  For that tab it says to end what runs there, so that the tab holds its own shell, then run it again, which then starts the fresh session in that shell.
  The card's own Claude Code that reports no status is not refused once its turn hooks say it is at rest there: it is restarted as an agent whose turn has ended (see [Tasks: the turn hooks](turn-ends.md#an-agent-that-reports-no-status)).
- **It checks what the fresh session needs before it ends anything**: the phase's skills, its first message and its profile.
- **Whatever stops it before the session ends, it says why**, types nothing, starts nothing, records no session, and exits non-zero.
