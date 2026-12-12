# Hand-offs: stuck and stopped agents

- **`task log` says when a card's agent is stuck or has stopped,** with the Herdr app open or closed.
  A card's agent is the one running its current phase.
  That is the write-up phase, in the tab named after the card, until the work starts, then the build phase, in the task's tab, named after its folder.
  The card's latest hand-off says which, and the tab is found by its name in the space.
  The space's tabs are read from herdr-core, which runs each tab's terminal whether or not the app is open: each terminal that `task new` or `task start` opened is labelled with the space and its tab.
  While the app is open, its tabs in the space are read too, so a tab opened before ocnus labelled its terminals is still found.
  For each terminal in the tab, `hc` says what the agent last reported.
  When the tab has several, the most urgent counts.
  While the card waits on its agent's question, or on the pull request below, an agent whose turn has ended since, as its turn file says, counts as idle, though `hc` says it is working while a background shell its session started runs (see [Tasks: the turn hooks](../../../guide/tasks/turn-ends.md)).
  What `task log` says:

  | When | It shows |
  |---|---|
  | The agent is blocked, on any card | agent waiting on a permission prompt, agent asking a question in its tab, agent waiting for a sign-in, or agent waiting on you in its tab when hc does not say which |
  | The agent hit an error, on any card, of a type ocnus's watch never retries, such as a failed sign-in, billing or a bad request (see [Tasks: retrying an agent that hit an error](../../../guide/tasks/retries.md)) | `agent hit an error:` and the error, as `agent hit an error: billing` |
  | The agent hit an error that ocnus's watch retries, such as a server error or a rate limit, and a retry is still to come: the card is not stuck, and its state is `retrying` | `agent hit an error:`, the error, which retry is next out of 3 and when it is due, as `agent hit an error: a server error, retry 2 of 3 in 4m 00s`, or `due now` |
  | The same, once the 3 retries have been made and the agent hits such an error again | `agent hit an error:`, the error and the retries made, as `agent hit an error: a server error, retried 3 times` |
  | The agent hit an error, and no error was kept beside its turn file, as for an agent started before the turn hooks kept it, or in a space whose retries are off, whatever the error (see [Tasks: retrying an agent that hit an error](../../../guide/tasks/retries.md#turning-them-off)) | agent hit an error |
  | A step is under way, and the agent's turn has ended without a hand-off | agent stopped without handing off |
  | You dismissed the agent's question with `Something else / dismiss` in Needs you, the latest hand-off is that answer, and the agent's turn has ended, as it waits for you to type in its chat | question dismissed: waiting on you in its chat |
  | A step is under way, hc says the agent is working, and its own turn has ended, since the card's latest hand-off, while subagents it started from that terminal run on in the background (see [Tasks: the subagent hooks](../../../guide/tasks/subagents.md)) | `running` and the subagents' types, each once in the order they started, with `×2` after a type that runs twice, as `running ocnus-defects` |
  | The same, once the first of those subagents has run for 30 minutes or more, by when it started, as when one has hung | `subagent running for over 30 minutes:` and the subagents' types, as for `running`, as `subagent running for over 30 minutes: ocnus-defects` |
  | A step is under way, hc says the agent is working, its turn goes on, as its turn file says, with no tool call or subagent of its running, and for 10 minutes or more there has been no turn mark, no tool call started or ended, no change of hc's status and no write to its session's transcript, as when its call to the model has stopped (see [Tasks: `task log`](../../../guide/tasks/task-log.md)), and ocnus's watch has a try of it still to come, Esc then `continue`: the card is not stuck, and its state is `retrying` (see [Tasks: retrying an agent that hit an error](../../../guide/tasks/retries.md#a-hung-agent)) | `agent looks hung,` which try is next out of 3 and when it is due, as `agent looks hung, retry 1 of 3 in 45s`, or `due now` |
  | The same, once the 3 tries have been made and the agent is counted as hung again | `agent looks hung,` and the tries made, as `agent looks hung, retried 3 times` |
  | The same, in a space whose retries are off (see [Tasks: retrying an agent that hit an error](../../../guide/tasks/retries.md#turning-them-off)) | agent looks hung |
  | A step is under way, and the tab is closed, or its shell is back in the foreground: the agent has exited or never started | agent not running |
  | A step is under way, and a program in the tab reports no status, or hc cannot answer for a terminal there, so that ocnus cannot tell what the agent is doing | `agent can't be read: look in its tab, or end what runs there, then run: ocnus task resume <space> <card>` |
  | The card waits on its agent's question, but for the `pr` step's wait for the merge, and the same holds | `agent can't be read: answer it in its tab, or end what runs there so ocnus can resume it with your answer` |
  | The card waits on its agent's question, and its tab has read as working for 10 minutes or more since the agent asked, by when hc says its status last changed, whatever keeps it so, such as a shell left running by a session with no turn file to say its turn has ended | agent still working since it asked |
  | The pull requests wait on you, ocnus's watch saw one closed without merging, and no agent is running to wake: the tab is closed, or its shell is back in the foreground, and the watch has not resumed the card, as it resumes a parked one | `acme/api#7 closed without merging, no agent running`, naming each one closed |
  | The same, with one in conflict with its default branch | `acme/api#7 in conflict, no agent running`, naming each one in conflict |
  | The same, with a check that failed on one, once none of its checks still runs | `acme/api#7: a check failed, no agent running`, naming each one whose check failed |
  | The pull requests wait on you, and ocnus's watch saw one behind its default branch that the forge would not bring up to date | `acme/api#7 behind its default branch, not brought up to date:` and the forge's words |
  | The pull requests wait on you, and ocnus's watch saw the checks of one still running, whatever the agent is doing, when there is nothing else to say of it | `acme/api#7: checks running`, naming each one whose checks run |
  | The pull requests wait on you, and nothing can watch them: ocnus's watch is not running, it leaves the card alone since another machine holds it in Linear, or it cannot ask GitHub | `nothing watching its pull requests:` and why: `herdr-core not running`, `Herdr's hc not installed`, the machine that holds the card with the commands to go on, `ocnus task merged` among them, `ocnus's watch not running`, or what `gh` said, such as that it needs signing in |
  | ocnus's watch asked you what to do about a card a canceled card holds, so that it cannot start (see [Tasks: the chain](../../../guide/tasks/the-chain.md)): the latest hand-off is `start` `needs-human`, which only the watch records | `waiting on the human:` and the question, whatever the tab shows, and with Herdr's tabs read or not |

  A step is under way when the latest hand-off is an answer, but for an answer to the watch's question, which no agent takes, or `done` with a step an agent runs next.
  An answer of `Something else / dismiss` counts in any case and with spaces around it, and once you type in the agent's chat, the agent shows as for any other step under way: nothing while it works, and stopped without handing off if its turn ends after it records your words as another answer.
  A stacked slice whose pr step waits for the pull request of the slice below to open, its latest hand-off `pr` `waiting`, is not taken for a step under way, since it waits on that slice alone, so it is never called stopped or not running, whether its tab is open or the wait has parked it, and it shows as waiting on that slice's pull request, as `waiting on ABC-101's pull request`, or on each repo's where its repos sit on different slices, as `waiting on ABC-102's pull request in api and ABC-101's in web` (see [Tasks: `task log`](../../../guide/tasks/task-log.md)).
  A card waiting on you, failed, approved and not yet started, or merged has none, so it shows as before unless its agent is blocked or hit an error.
  One exception is a card waiting on its agent's question whose tab has read as working for 10 minutes since its agent asked, which shows so, even when its pull requests wait on you.
  The Orchestrate chat names what holds such a card with [`task shells`](../../../guide/tasks/task-shells.md), and ends a shell its session left running once you say yes (see [Tasks: the Orchestrate chat](../../../guide/tasks/the-orchestrate-chat.md)).
  The other is a card whose pull requests wait on you, its latest hand-off the `pr` step's question: then it shows what can see them, as the closed, conflict, failed check, checks running, behind and nothing watching rows say.
  That holds with the agent idle in its tab too, except for a pull request closed, in conflict or with a check that failed, which ocnus's watch wakes an idle agent for.
  Checks still running are no stall: the card keeps its mark of a wait on you, and its word in the card list.
  A parked card, which waits on you with no agent running, its tab closed or holding only its shell, and a session ocnus can continue, shows those rows as any card with no agent running does: for one closed, in conflict or with a check that failed, until ocnus's watch has resumed it with what it saw, once its agent runs (see [Tasks: ocnus's watch on the merges](../../../guide/tasks/merge-watch.md)), and for as long as the watch has not.
  While ocnus's watch is watching and no pull request is closed, in conflict or has checks running or failed, it shows as before.
  `task log` learns what ocnus's watch saw from the files each pass leaves: `~/.config/ocnus/merges/.alive`, the time its latest pass began, and `~/.config/ocnus/merges/<space>/<card>`, the time and what it saw of the card's pull requests: `closed` or `conflict` with each such pull request's URL, `failed` and why GitHub could not be asked, `behind`, the URL and the forge's words for one GitHub or GitLab would not bring up to date, `failing` or `checking` with the URL of each open one whose check failed, once none of its checks runs, or whose checks still run, `ready` once every one of them is open and ready to merge, `open` while one is open and that does not hold, `merged`, or `none`.
  For `task asks`, a pass also keeps each pull request it saw, a line each, its state then its link, in `~/.config/ocnus/merges/<space>/<card>.pulls`, which goes with the others once the card no longer waits.
  It keeps those of the open ones whose checks still run or failed in `~/.config/ocnus/merges/<space>/<card>.checks`, a line each, `running` or `failed` then the link, which goes once none has, and with the others.
  Beside them, a pass whose call to GitHub failed leaves `~/.config/ocnus/merges/.gh`, for `ocnus status`: the time, `sign-in` when `gh` needs signing in or else `failed`, and `gh`'s words.
  The next pass whose call works, or that asks GitHub nothing, removes it, and it goes with the others once no card waits.
  `~/.config/ocnus/merges/.ready`, the time the watch's last catch-up began, stays.
  A watch that has not begun a pass in the last 3 minutes is not running, and what it saw longer ago than that is not counted.
  For 15 seconds after `task new` or `task start` records its start the agent is still starting, so it is not yet called stopped, not running or can't be read.
  On a card that is failed, approved and not yet started, or merged, or whose pull requests wait on you, a program in the tab that reports nothing, or a terminal hc cannot answer for, says nothing either way.
  The plain list shows it in place of where the card stands, with how long it has been so, counted from when the agent's status last changed, or else from the latest hand-off, and for the pull requests and an agent still working since it asked always from the latest hand-off.
  For an agent that waits on its subagents, it is how long they have run, counted from when the first of them started.
  For an agent that looks hung, whether a try of it is still to come or not, it is how long since its last sign of work.
  A card's own log ends with `now:` and the same.
  `--json` gives each card an `agent`: null, or its `state` (`blocked`, `error`, `stopped`, `dismissed`, `not running`, `unread`, its agent can't be read, `busy`, still working since it asked, `closed`, `conflict`, `failing`, one with a check that failed, `checking`, one whose checks still run, `unwatched`, `behind`, one behind its default branch that the forge would not bring up to date, `asked`, the watch's question, `delegating`, an agent that waits on its subagents, `overdue`, one whose first subagent has run for 30 minutes or more, `hung`, one that looks hung with no try of ocnus's watch's to come, or `retrying`, one that hit an error, or looks hung, that ocnus's watch has a retry of to come), its `kind` (`permission`, `question`, `auth` or null), its `tab` (null when closed, and for `asked`, which has no agent), its `label`, `for`, `seconds` and `pulls`: the URLs of the pull requests its label names, an empty list for any state but `closed`, `conflict`, `failing`, `checking` and `behind`.
  The card's own `state`, `for` and `seconds` keep their meaning.
  With no card, `--json` gives `counts` too, beside `cards`: the nine steps in order, from `research` to `pr`, each with its `step`, its `count`, how many cards stand on it, its `marks`, one for each of those cards (`stuck`, `needs-human`, `ready` or `working`, most urgent first, `working` for an agent that is `delegating` or `retrying`, unless its step failed or it waits on you, as its `word` says, the mark with no agent state for one that is `checking`, and none at `start`), and its `text`, the count as the Step counts section shows it, such as `2 held` at `start` (see [The Step counts section](../mods/step-counts.md#the-step-counts-section)).
  Each of its `cards` has what the card list shows of it too (see [The card list](../mods/card-list.md#the-card-list)):

  | Key | What it is |
  |---|---|
  | `stand` | The step the card stands on, as the counts place it, so the card's row and its dot are on the same step: the step that comes next after one that is done, or the step that asked, was answered or failed |
  | `running` | `true` while a tab ocnus opened for the card is open for the phase going on: the tab its agent is looked for in, until the card has merged |
  | `parked` | `true` while the card waits on you with no agent running and a session ocnus can continue, as `ocnus task resume` continues one: its latest hand-off is a question of its agent's, or the pr step's wait for the pull request of the slice below, and the tab its agent is looked for in is closed or holds only its own shell |
  | `word` | Its status in the card list, the first of these that holds: `Stuck` (any agent state but `blocked`, `asked`, `delegating`, `retrying` and `checking`, or a step that failed), `Permission` (`blocked` on a permission prompt), `Approve?` (breakdown's question for the approval), `Asking` (`blocked` otherwise, or any other question but the wait for the merge, the watch's among them), `Merge?` (the pr step's wait for the merge), `Waiting` (the pr step's wait for the pull request of the slice below to open), `Delegating` (the card is running, its agent `delegating`), `Retrying` (the card is running, its agent `retrying`) and `Working` (the card is running) |
  | `label` | What the card list shows first under the card's title: its agent's `label` while its `word` is `Delegating`, naming the subagents it waits on, as `running ocnus-defects`, or `Retrying`, naming the error and the retry to come, as `agent hit an error: a server error, retry 2 of 3 in 4m 00s`; `null` for any other word |
  | `mark` | The word's colour, as the marks of `counts` name them: `stuck` for Stuck, `ready` for a Merge? that is ready to merge, `working` for Waiting, Delegating, Retrying and Working, and `needs-human` for the rest; `null` with no word |
  | `need` | The word's place in the order of need: 0 for Stuck, 1 for Permission, Approve? and Asking, 2 for Merge? and 3 for Waiting, Delegating, Retrying and Working; `null` with no word |
  | `below` | The ID of the card it is built on, the slice below a stacked slice, as `ocnus task stack` names it, which Agents draws the card's row under while both are running (see [Stacking slices](../../../guide/tasks/stacking-slices.md)); `null` for a card built on no other |
  | `waits` | The pull requests a Waiting card waits on, as `ABC-101's pull request`, or `ABC-102's pull request in api and ABC-101's in web` where its repos sit on different slices, as the card's stack names them, which its row in the card list names under its title; `null` for any other card |
  | `close` | `true` when the card's row in Agents has Close: the card is running, in its write-up phase, at research or in its build phase, and it is Stuck, but for an agent that can't be read, or its agent's turn has ended in the tab it is looked for in (`idle` or `done`, or no agent running in the tab), or `closing` is `true` |
  | `closing` | `true` while a `task close` that ocnus started in herdr-core waits for the card's agent's turn to end: a live terminal named `ocnus-close-<card>` for a card in its write-up phase or for research, or `ocnus-close-build-<card>` for a card in its build phase, with the card in lower case, or `ocnus-close-asked-<id>` or `ocnus-close-build-asked-<id>` for the one that parks the card once its agent asks the question with that id (see [Tasks: `task close`](../../../guide/tasks/task-close.md)) |
  | `outdated` | `true` while an agent is in the tab the card's agent is looked for in, `working`, `blocked`, `idle`, `done` or with an `error`, and the session of the card's phase started before its phase's profile last changed, so that its row in the card list names `ocnus task restart` (see [Tasks: `task log`](../../../guide/tasks/task-log.md)) |
  | `unread` | The agent's `label` while its `state` is `unread`, which says what you can do, for the card list to show under the card's title; `null` for any other card |

  - `stand`: `null` once its pull requests have merged, or once you have closed the card before it was built, at research or during its write-up (see [Hand-offs: cards closed before they are built](closed-cards.md)).
    A card at its research step stands on `research`, the first of the steps, and is counted there.
  - `running`: At `start`, the card is approved, and it is running only while its write-up agent is working, blocked or has hit an error.
    `false` with no tab to look in.
    A researched card is running while its write-up tab is open, as any card in its write-up phase is.
    `false` for a parked card, though its tab may hold its own shell.
  - `parked`: A parked card has no agent state but for its pull requests, as for any card with no agent running, `unwatched`, `closed`, `conflict`, `failing` or `checking`, so its `word` is otherwise its question's, Asking, Approve? or Merge?, or Waiting for the pr step's wait for the pull request below, and it has no Close.
    Agents in the card list keeps its row, and a click on it resumes the card with `ocnus task resume` (see [The card list](../mods/card-list.md#the-card-list)).
    `false` with no tab to look in, for the watch's question, which no agent takes, and when Claude Code no longer keeps the session's transcript, or `claude` is not on the `PATH`.
  - `word`: `null` when none holds.
    The approval and the merge are told as `task asks` tells them.
  - `below`: `null` for a card that is not stacked, and for the bottom slice of a stack on GitHub.
    It stays once the slice below has merged, as `task stack` goes on naming that slice.
  - `close`: The rule is the same in every phase, so a card in its build phase has it when it is Stuck, and while its pull requests wait on you to merge them, once its agent's turn has ended.
    A Delegating card has none, as a Working card has none, since hc says its agent is working.
    A Retrying card has it, as a Stuck card has, since its agent's turn has ended on the error.
    `false` for a card that is not running, as once its tab has closed.
  - `closing`: Read with one `hc ls --json` each time, since that terminal has no labels; `false` with no tab to look in.
    The close `task start` starts for a card's write-up session is not the card's once its build phase has started, so it does not make `closing` `true` then.
  - `outdated`: Read from the hash of the profile each session is recorded with (see [Hand-offs: Claude Code sessions](sessions.md)), so a profile written again as it was, and a session recorded with no hash, give `false`.
    `false` with no tab to look in, or with no agent in it.
    `false` too for a card that `ocnus task restart` would refuse, such as one that has merged with its agent still in its tab, or one in its build phase with no task on this machine.

  A card's own view, `task log <space> <card> --json`, gives its `stand`, `word` and `mark` too, from the same reading as the list's, so that the opened agent's header and the card's row in the card list agree, but for the `word` of a card whose merge is recorded, which is `Merged`, with no `mark`.
  A card you closed before it was built, at research or during its write-up, has `Closed` for its `word` in the same way once its end is recorded, since nothing merged.
  Beside them it gives the card's `terminal`, the address of the terminal Herdr shows its agent in: of the tab its agent is looked for in, the terminal its state was read from, or the first live one when none reports a state, and `null` with no such tab open, or once the card has merged.
  It gives its `pulls`, the links of the pull requests named in the text of its latest run's pr hand-offs, each once, the first named first: `[]` before the pr step, and with no `jq`.
  And it gives its `trace`, the Trace of its latest run, for the opened agent (see [The opened agent](../mods/needs-you.md#the-opened-agent)), `null` for a card with no hand-off.
  With no store, `pulls` is `[]` and the rest are `null`.

  None of it is stored: it is read from Herdr and those files each time, and no row or step's time changes with it.
  With `jq` missing, every card shows as before.
  With `hc` missing, or with neither herdr-core able to list its terminals nor the app open and able to list its tabs, every card shows as before but one whose pull requests wait on you, for which no agent is running then, and one the watch asked you about, which shows its question as ever.
