# Tasks: `task log`

As it goes, the agent records how each step ended.
`task log` lists that for a card, oldest first, with how long each step took and how long a question waited for your answer.
It also shows what still needs you from `task start` and from your approval, such as a repo Claude Code will ask about trusting or a card that was not moved in Linear, as `flags:` under that row, so it is there once the tab that printed it has gone:

```sh
ocnus task log my-space ABC-122
```

Under the `new` row, which `task new` records, it says which path the card's write-up took and what decided it (see [The `new` row](#the-new-row)).

A card the setting approved, with the breakdown approval off, has no question or answer for the approval, since no one was asked.
Its breakdown row has a line under it that says the setting approved it:

```
2026-11-30T10:41:53Z  breakdown  done, then start       2m 10s
    summary: Approved by the setting, with the breakdown approval off, to start now. One piece.
    approved: by the setting (ocnus approval --breakdown off), not the human
```

A send-back to the build step that the setting made, with the rebuild approval off, has a line under its review row the same way, which names the rebuild approval: `approved: by the setting (ocnus approval --rebuild off), not the human` (see [Setting up a machine: the rebuild approval](../setting-up/rebuild-approval.md)).

Under each row, `task log` also says what the card's agents used in the step that row ended.
At the end it says what the step the card is in has used so far, and what the card has used in all:

```
2026-11-30T10:30:11Z  plan       done, then breakdown   12m 04s
    tokens: 410k in (93% from cache), 21k out, ≈$1.42 at API prices
...
2026-11-30T11:52:40Z  build      done, then review      38m 15s
    tokens: 2.1M in (95% from cache), 64k out, ≈$4.80 at API prices
    so far in review: 320k in (97% from cache), 9k out, ≈$0.41 at API prices
    in all: 3.2M in (94% from cache), 120k out, ≈$7.95 at API prices
```

- **What is counted.**
  Each model turn of the Claude Code sessions the card's agents ran in, the turns of the subagents they started included, each counted once.
  A step's figures are those of the turns after the row before it, up to its own row.
  The write-up agent's last words, after `task start` has recorded its row, count on that row, and the build phase's agent's words after its merge is recorded count on the merge's row.
  The words of the agent of a card you closed before it was built, after it has recorded the card's end, count on the end's row the same way.
- **The tokens.**
  `in` is all that went into the model: new input, and what was read from the prompt cache and written to it.
  The share in brackets is the cache share: how much of what went in was read from the cache.
  `out` is what the model wrote.
  `--json` gives each of the four, input, output, cache read and cache write, and their total.
- **The cost.**
  It is the cost Claude Code reports for each agent's session, which it works out at API prices.
  On the Claude subscription that is not money paid, and it says so: `≈$1.42 at API prices`.
  On an Anthropic API key, with billing on `api`, it is money spent: `$1.42 spent on the API key`.
  A step or a card with some of each says both: `≈$1.42 at API prices, $0.40 of it spent on the API key`.
  Which it is goes by the account the agent ran on, whatever `ocnus billing` says when you read it.
- **Not recorded.**
  The figures come from the agents' status line, so a step whose agent ran before this version, or whose figures could not be recorded, such as with no `sqlite3`, says `not recorded`, never 0.
  A card with none says `tokens: not recorded for this card` once.
  A total that leaves a step out says `not the whole card` and how many steps are not recorded.
  A step that used nothing, such as a `start` row after which the write-up agent said nothing more, says 0.
- **When they move.**
  Each time an agent's status line updates, which Claude Code does as the agent works, so the step under way shows what it has used so far.
  They are kept in `~/.config/ocnus/cost.db`, which `task log` only reads, so they stay once the card has merged, its task is finished and Claude Code no longer keeps the session's transcript.
- **What is not in it.**
  Claude Code sessions you start yourself, and, for a card that was sliced, its slices' figures: each slice has its own.

Each message you sent the card's agent, from its view on the web page or with [`task tell`](task-tell.md), shows at its time among the rows, with its text under it.
A line break or a tab in the text shows as a space:

```
2026-11-30T11:20:05Z  message    sent to the agent
    text: Stop after this test run, and say what failed.
```

A message is no step: it has no time or tokens of its own, and it does not change where the card stands.
A message sent in the same second as a hand-off shows after it.
`--json` gives the card's messages as `messages`, oldest first, each with its `at`, its `clock` as a row has it, and its `text` as it was sent, line breaks and all, or `[]` for a card with none.
The list of the space's cards and `task log --all` do not show them.

Each move of the card's status, and each write of its attachment or its `Machine` label, that Linear refused, and that ocnus keeps for its watch to make, shows at its time among the rows too, as a `linear` line when it was kept and another once it has been written, dropped or failed.
Such a line is no hand-off, as a message is not, so a card's last hand-off row may have `linear` and `message` rows after it.
While one is still kept, a line after what the card has used in all names what is still to be written, after `waiting for Linear:`, and the line on what its agent is doing, when there is one, still comes last (see [Linear requests: writes Linear refuses](../linear-requests.md#writes-linear-refuses)).
`--json`, the list of the space's cards and `task log --all` do not show them.

Leave the card out to see every card in the space that has hand-offs, newest first by its latest one, with where each stands and for how long, and what it has used in all, or `tokens not recorded`.
`--json` gives every card's total in one call:

```sh
ocnus task log my-space
```

Where a card stands is waiting on you, failed, the step it finished and the one that comes next, merged once its pull requests have, or closed once you closed it before it was built, as [Hand-offs: cards closed before they are built](../../herdr/guide/hand-offs/closed-cards.md) says, and what it has used is as [Hand-offs: what each step used](../../herdr/guide/hand-offs/usage-per-step.md) says.
A card with no hand-offs is not listed: `task ls` lists the cards in Linear.

With `--all` in the space's place, `ocnus task log --all` lists every space's cards that have hand-offs at once, each card's line starting with its space's name, and leaves out a space with none (see [Tasks: every space at once](every-space-at-once.md)).
With `--json` it prints one line, `{"spaces": [...]}`: each space's part is what `task log <space> --json` prints, with `"space"` put first in each card, or `{"space", "error"}` for a space that could not be read.

With `--json`, each card also has what the card list shows of it, among them `close`, whether its row in Agents has Close, and `closing`, whether a close waits for the card in herdr-core (see [The card list](../../herdr/guide/mods/card-list.md#the-card-list) and [Hand-offs: stuck and stopped agents](../../herdr/guide/hand-offs/stuck-agents.md)).
Among them too is its `below`, the card it is built on, which is the slice below a stacked slice (see [Tasks: stacking slices](stacking-slices.md)) and `null` for any other card, so that the card list can draw it under that card.
And among them is its `waits`, the pull requests the card's pr step waits on, named as below, as `ABC-101's pull request`, and `null` for any other card, so that the card list can name them on the card's row.
And among them is its `parked`, `true` while the card waits on you with no agent running and a session ocnus can continue, as [`task resume`](task-resume.md) continues one, so that the card list keeps its row in Agents, and a click on it resumes the card.
A parked card is not running, and shows as waiting on you, with the word of its question, Asking, Approve? or Merge?, never as an agent not running, but for its pull requests, as below.
And among them is its `outdated`, `true` while its agent is out of date, as below, so that the card list can say so on its row.
So is its `unread`, the label of its agent while the agent can't be read, as below, and `null` otherwise, which the card list shows on its row.

It also asks Herdr what each card's agent is doing, and says so when the agent needs you or is not getting on with its step: waiting in its tab on a permission prompt, a question or a sign-in, hit an error, stopped without handing off, waiting on you in its chat since you dismissed its question, not running, still working 10 minutes after it asked you a question, or hung, as below.
When a program in the card's tab reports no status, so that ocnus cannot tell what its agent is doing, while its step is under way or it waits on your answer to its agent's question, it says that its agent can't be read, and what you can do: answer the question in its tab, or look there, or end what runs there so that the card can be resumed.
That shows in place of where the card stands, and as the last line of the card's own log.
It is read from herdr-core each time and never stored, so it shows with the Herdr app closed too.
See [herdr/guide/hand-offs/stuck-agents.md](../../herdr/guide/hand-offs/stuck-agents.md).

It also says when a card's agent has ended its turn to wait on subagents it runs in the background, such as the review step's defect pass, with their types and how long they have run, as `running ocnus-defects  for 3m 05s`.
Such a card is not stuck: it only waits, and its `--json` agent has the state `delegating`.
The card list shows it as Delegating, with that label under its title.
Once the first of them has run for 30 minutes, the card is stuck instead, as `subagent running for over 30 minutes: ocnus-defects  for 31m 05s`, its `--json` agent has the state `overdue`, and the card list shows it as Stuck.
See [Tasks: the subagent hooks](subagents.md).

It says when a card's agent looks hung, as `agent looks hung, retry 1 of 3 due now  for 11m 05s`, timed from the agent's last sign of work, as when its call to the model has stopped without the turn ending on an error.
Herdr says such an agent is working, so it showed as nothing to worry about until someone looked in its tab.
An agent is hung when hc says it is working on a step under way, its turn goes on, as the [turn hooks](turn-ends.md) say, and it waits on nothing of the card's: no tool call of its runs, such as a command or test run in the foreground, and no subagent of its runs, in the foreground or the background.
And for 10 minutes there has been no sign of work: no turn mark, no tool call started or ended, no change of the status hc gives, and no write to its session's transcript.
While ocnus's watch still has a try of it to come, Esc then `continue`, the card is not stuck: its `--json` agent has the state `retrying`, and the label says which try is next out of 3 and when it is due, as `agent looks hung, retry 1 of 3 in 45s`, or `due now`.
The card list shows it as Retrying, with that label under its title.
Once the 3 tries, which it shares with the retries of an error, have been made and the agent is counted as hung again, the card is stuck: its `--json` agent has the state `hung`, the label says how many tries were made, as `agent looks hung, retried 3 times`, and the card list shows it as Stuck.
With the space's retries off, the card is stuck as soon as the agent is counted as hung, its agent `hung` and its label plain `agent looks hung`.
An agent that ended its turn to wait for a command or test run it started in the background is never hung, however long that runs, since its turn has ended.
A command it left running in the background while its turn goes on does not hold the hang off: only what it waits on does.
Nor is an agent hung whose session was started before the turn hooks marked a batch of tool calls that has resolved, as such a session marks none, until it is started again.
See [Tasks: retrying an agent that hit an error](retries.md#a-hung-agent).

It names the error an agent hit, as `agent hit an error: billing`, once the [turn hooks](turn-ends.md) have kept which error it was.
While ocnus's watch still has a retry of the error to come, the card is not stuck: its `--json` agent has the state `retrying`, and the label says which retry is next out of 3 and when it is due, as `agent hit an error: a server error, retry 2 of 3 in 4m 00s`, or `due now`.
The card list shows it as Retrying, with that label under its title.
Once the 3 retries have been made and the agent hits such an error again, the card is stuck, its `--json` agent has the state `error`, and the label says how many retries were made, as `agent hit an error: a server error, retried 3 times`.
An error that is never retried, such as a failed sign-in, billing or a bad request, makes the card stuck at once, named, as `agent hit an error: a failed sign-in`.
With no error kept, as for an agent started before the turn hooks kept it, the label is plain `agent hit an error`.
See [Tasks: retrying an agent that hit an error](retries.md).

It also marks a card whose agent is out of date: an agent in its tab, working, waiting on you, idle, done or with an error, whose session started before its phase's profile last changed, as after an `ocnus update` that changed what the profile gives an agent.
Such an agent keeps the tools its profile gave it as it started, so it may not be able to do what its skills say now.
The list says `, out of date` after where the card stands, and the card's own log ends with a line that names the profile and the command that starts the card's session afresh on the profile as it is now:

```
    out of date: its agent started before the ocnus-build profile last changed. For a fresh session on it, run: ocnus task restart my-space ABC-122
```

The profile is the one of the phase the card is in: `ocnus-write-up` until the work starts, a researched card's too, then `ocnus-build`.
Each session is recorded with the hash of its profile's text, not its time, so an `ocnus update` that leaves a profile as it was marks none of its phase's cards.
A session that [`task restart`](task-restart.md) starts, or that `task resume` or `task build --continue` continues, starts on the profile as it is then, and is not marked.
A session recorded before ocnus recorded the hash is never marked (see [Hand-offs: Claude Code sessions](../../herdr/guide/hand-offs/sessions.md)).
Nor is a card that `task restart` would refuse, since the mark names it: one that has merged or that you closed, though its agent is still in its tab, one in its build phase with no task on this machine, one whose session a `task close` still waits to put away, as the card list's Close or the close that parks the card, and any card while `claude` is not on the `PATH` or the skills of its phase are not linked.

A card that ocnus's watch asked you about, because a canceled card holds it (see [Tasks: the chain](the-chain.md)), has no agent: its question shows in place of where it stands, as `waiting on the human:` and the question, in the list, in the card's own log and in the Steps and Cards panels, until the card starts or you answer it.

A stacked slice whose pr step waits for the pull request of the slice below to open, `pr` `waiting` (see [Tasks: stacking slices](stacking-slices.md)), waits on that slice, not on you.
Its row reads `pr  waiting`, and while the card still waits, the line under it says how long it has waited, naming the slice each repo sits on as the card's stack does: `waiting on ABC-101's pull request for 12m 20s`.
Where its repos sit on different slices, each a repo's nearest slice down that changed it, it names each repo's in the order of their names, as `waiting on ABC-102's pull request in api and ABC-101's in web for 12m 20s`.
A repo on its default branch, or on a slice whose merge is recorded, is not named, and repos that all sit on one slice name it once, with no repo.
With no repo left, as once the slices below have merged and its repos have moved to the default branch, it names the slice below, so that a wait that has ended keeps the name it had.
In `--json` that line is `waiting_below`, of the card, of its row and of its line in the list, and `waiting` stays `null`, since `waiting` is only ever a wait on you, which the Steps panel draws in the colour of a card that needs you.
The list says where the card stands the same way, `waiting on ABC-101's pull request`, and never shows it as stuck or as an agent not running, whether its tab is open or the wait has parked it.
The row after the wait, once ocnus's watch has resumed the card, is timed as that wait, `waited 30m 00s for ABC-101's pull request`, never as a wait on you or as a time that includes one, and in `--json` its `kind` is `below`.
The pr step stays open while the card waits, as `task events` and `host report --card` count a step's time, and the Trace in the opened agent gives the wait no room, as it gives none to the time before `task start`.
Once the card's stack no longer names the slice below, the wait is for `the pull request below`.

The pr step's wait for the checks of its pull requests, `pr` `checking` (see [Tasks: the pr step](pr-step.md)), is no wait on you either.
Its row reads `pr  checking`, and while the card still waits, the line under it says how long it has waited: `waiting on its checks for 4m 10s`.
In `--json` that line is `waiting_below` too, and the row's label is `pr waits for its checks`.
The list says where the card stands as `waiting on its checks`, and the card list shows it as Waiting, with `its checks` as its `waits`, marked as working, but while nothing watches its pull requests or a check of theirs failed with no agent running, when it is stuck.
The row after the wait, the merge question ocnus's watch records once every check has passed, or the agent's answer to what the watch woke it for, is timed as that wait, `waited 4m 10s for its checks`, and in `--json` its `kind` is `checks`.

While a card's pull requests wait on you to merge them, `task log` also says when what should happen for them cannot.
When one is closed without merging, or in conflict with its default branch, and the card has no agent running to wake, since its tab is closed or its shell is back in the foreground, it names the pull request and says so: `acme/api#7 in conflict, no agent running`.
A parked card says so too, until ocnus's watch has resumed it with what it saw.
When nothing can watch them, because herdr-core is not running, Herdr's `hc` is not installed, another machine holds the card in Linear, ocnus's watch is not running, or `gh` cannot ask GitHub, such as when it is signed out, it says `nothing watching its pull requests:` and why.
For a card another machine holds, which ocnus's watch here leaves alone on purpose (see [Tasks: ocnus's watch on the merges](merge-watch.md)), why names that machine and the commands to go on with the card here, as `task handover` there and `task pickup` here.
It also gives the command that records the card's merge here once its pull requests have merged, `ocnus task merged <space> <card>` (see [Tasks: `task merged`](task-merged.md)).
It does not say `ocnus's watch not running` for such a card, though the watch ends when no other card waits.
When a check has failed on one, with none of its checks still running, and the card has no agent running to wake, it names the pull request and says so, as for one in conflict: `acme/api#7: a check failed, no agent running`.
While the checks of one still run, it names the pull request and says so, whatever the agent is doing, when there is nothing else to say of it: `acme/api#7: checks running`.
That is no stall: the card keeps its mark of a wait on you in the Step counts and its word in the card list, where a check that failed marks it stuck, as a conflict does.
When one is behind its default branch and the forge refused to bring it up to date, GitHub its update or GitLab its rebase, it names the pull request and says so, with the forge's words, whatever the agent is doing: `acme/api#7 behind its default branch, not brought up to date: Resource not accessible by integration`.
That shows in the list, in the card's own log and in the Steps and Cards panels, which draw what `task log` says.
While ocnus's watch (see [Tasks: ocnus's watch on the merges](merge-watch.md)) is watching and no pull request is closed, in conflict or has checks running or failed, the card shows as waiting on you, as before.

## The `new` row

`task new` records a `new` row when it starts the card's write-up, with the step it starts next: `define` for the full write-up, `quick` for the quick path, or `research` for a card researched before its write-up.
Its `summary:` says which path it took and what decided it:

| It says | When |
|---|---|
| `Took the quick path, since task new was given --quick.` | `task new` was run with `--quick`. |
| `Took the quick path, since task new was given --quick. Put the quick label of the Flow group on the card.` | `task new` was run with `--quick` on a card with no label in the `Flow` group, and put the `quick` label on it in Linear (see [Tasks: quick cards](quick-cards.md#the-quick-label)). |
| `Took the quick path, since task new was given --quick and the card's Flow label is quick.` | `task new` was run with `--quick` on a card with the `quick` label of the `Flow` group. |
| `Took the quick path, since task new was given --quick, which wins over the card's Flow label, research.` | `task new` was run with `--quick` on a card with the `research` label of the `Flow` group. |
| `Took the quick path, since the card's Flow label is quick.` | The card has the `quick` label of the `Flow` group, and `task new` was run without `--quick`, as Start runs it (see [Tasks: quick cards](quick-cards.md#the-quick-label)). |
| `Took the full write-up, since its build step handed it back for one.` | The card's build step handed it back for the full write-up, whatever its label says. |
| `Took the full write-up, since the quick path was taken for it already, and only --quick takes it again.` | The card has a label of the `Flow` group, or is typed `research`, and the quick path was taken for it since its last start, which sets the label and the type aside (see [Tasks: quick cards](quick-cards.md#the-quick-label)). |
| `Took the full write-up, since its research step was taken already, and only --research takes it again.` | The card has a label of the `Flow` group, or is typed `research`, its research step handed it on to define since its last start, which sets the label and the type aside, and its research task is gone (see [Tasks: research before the write-up](research-cards.md)). |
| `Took the full write-up, since neither the card's Flow label nor --quick asked for the quick path.` | Neither did. |
| `Took the research step first, since task new was given --research.` | `task new` was run with `--research` (see [Tasks: research before the write-up](research-cards.md)). |
| `Took the research step first, since task new was given --research. Put the research label of the Flow group on the card.` | `task new` was run with `--research` on a card with no label in the `Flow` group, and put the `research` label on it in Linear. |
| `Took the research step first, since task new was given --research and the card's Flow label is research.` | `task new` was run with `--research` on a card with the `research` label of the `Flow` group. |
| `Took the research step first, since task new was given --research, which wins over the card's Flow label, quick.` | `task new` was run with `--research` on a card with the `quick` label of the `Flow` group. |
| `Took the research step first, since the card's Flow label is research.` | The card has the `research` label of the `Flow` group, and `task new` was run without `--quick` or `--research`, as Start runs it. |
| `Took the research step first, since the card is typed research.` | The card is typed `research` in Linear, with no `research` label, and `task new` was run without `--quick` or `--research`. |

When `task new` could not read the card's labels, the row's `flags:` say why, and its label decided nothing:

```
2026-12-08T09:12:40Z  new        done, then define
    summary: Took the full write-up, since neither the card's Flow label nor --quick asked for the quick path.
    flags: Could not read the card's labels in Linear: no Linear key is saved.
```

The reasons are that no Linear key is saved, that Linear rejected the key, or why Linear could not be asked, such as `could not reach Linear` and what `curl` said.
With no key saved, `task new` without `--quick` prints nothing about it, as before: only the row says so.

When `task new --quick` could not put the `quick` label on a card that has no label in the `Flow` group, the row's `flags:` say so and why, after why the card's labels could not be read, when they could not:

```
2026-12-08T09:14:02Z  new        done, then quick
    summary: Took the quick path, since task new was given --quick.
    flags: Could not read the card's labels in Linear: no Linear key is saved. Did not put the quick label of the Flow group on the card: no Linear key is saved.
```

The reasons are those above, or that Linear refused the change, as for a key that can only read, or that neither the card's team nor the workspace has a `quick` label in a label group called `Flow`, with how to make it.
The terminal says the same in a note, as `task new` starts the card.
`--json` gives the same as the entry's `summary` and `flags`.
