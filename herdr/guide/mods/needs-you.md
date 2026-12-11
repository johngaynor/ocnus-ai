# The `needs-you` mod

Needs you, under the banner strip in the right column of `vibe`: the questions that wait on you in the space that is showing, most urgent first, each answered with a click, with nothing typed in the agent's tab.
It turns into the opened agent while one is open: the card's header, a brief of its agent, its live conversation, its Trace and its Terminal, in `opened.js` and `trace.js`.
While no question waits, it shows the space's cards in lanes by machine, with an arrow from each blocker to each card it blocks, in `graph.js`.
See [Needs you](#needs-you), [When nothing needs you](#when-nothing-needs-you) and [The opened agent](#the-opened-agent).

## Needs you

On the `vibe` layout, the right column is Needs you, under the banner strip: the questions that wait on you in the space that is showing, as `task asks` lists them (see [Tasks: `task asks`](../../../guide/tasks/task-asks.md)), each answered with a click and with nothing typed in the agent's tab.
An agent with no question waiting is not in it.

- **It lists what `task asks <space> --json` lists, most urgent first:** permission prompts, approvals and the agents' own lists of options, then merges, and within each of those two groups the question that has waited longest first.
  That is ocnus's order, oldest first, with the merges moved after the rest, which is the one thing the mod orders.
  Its heading says how many there are, as `Needs you · 3`.
- **Each question shows** its card's ID and title, the step its agent is at (`step`), how long it has waited, as `<1m`, then in whole minutes, hours or days, such as `6m`, `2h` or `3d`, and its kind: Permission, Approve? or Asking in the theme's `blocked` colour, and Merge? in its `done` colour.
  Under them come the question's text and, when the agent recorded one with it, its summary.
  A merge then says what its card cost, in a line above its buttons in the summary's size and colour: `This card used`, then the card's total as `task log <space>` words it, which `task asks` gives the merge in `used`, such as `1.2M tokens, ≈$3.10 at API prices`.
  The dollars are labelled by the account each of the card's agents ran on, whatever `ocnus billing` says when the merge shows: `≈$3.10 at API prices` for work on the Claude subscription, `$3.10 spent on the API key` for work on an Anthropic API key, and `≈$3.10 at API prices, $0.40 of it spent on the API key` for a card with some of each.
  When ocnus has figures for only some of the card's steps, the total ends with `not the whole card`, as in `task log`, such as `60.0M tokens, ≈$24.75 at API prices, not the whole card`.
  A merge whose card ocnus has no figures for, or whose figures cannot be read, has no such line, so it never shows a 0.
  The cost is read with the questions, so it keeps up as they do.
  The titles come from `task ls <space> --json`, so a card `task ls` does not list, as when no Linear key is saved, shows its ID alone.
  A read of the titles that fails leaves the ones the space's last read gave.
- **A permission prompt, an approval and a merge show their options as buttons in a row**, in the order ocnus gives them, the first standing out.
  Each answers with the option ocnus gave:

  | Kind | Button | Answers with |
  |---|---|---|
  | `permission` | Yes | `allow` |
  | `permission` | No | `refuse` |
  | `permission` | Yes, and don't ask again, only where the prompt offers it | `allow from now on` |
  | `approval` | Approve, Change breakdown, Change plan, Change specification: each option with a capital | the option, such as `approve` |
  | `merge` | Merge | `merge`, which merges the card's pull requests on GitHub |
  | `merge` | Ask for changes | `a change you want made`, which goes to the agent |
  | `merge` | Open and a pull request's repo and number, such as `Open acme/api#7 ↗`, or on GitLab a merge request's repo and number, such as `Open acme/sub/api!12 ↗`, for each of the card's open pull requests (`pulls`) | nothing: it opens the pull request in your browser |

  A merge's `stop here` has no button: give it in the agent's tab.
- **An agent's own list of options is a stack of rows**, in the agent's order, each with its number and the option as the agent wrote it, on as many lines as it needs.
  The last row is `Something else / dismiss`, the `dismiss` that `task asks --json` gives the question, which turns down every option.
  A click on it answers the question with it, as a click on any other row does, and the agent records it as your answer, asks nothing more and waits for you to say what you want in its chat (see [Tasks: `task answer`](../../../guide/tasks/task-answer.md)).
  Once the agent has recorded it, the question leaves Needs you, and the card shows as Stuck until you type in the agent's chat (see [Hand-offs](../hand-offs/stuck-agents.md)).
  When the agent's own last option is Something else, in any case, it is left out, since that row takes its place.
- **Each question has `Brief me & open →`** under it, which answers nothing and runs no command: it sets Herdr's shared value `ocnus.open` to `{space, card}`, which opens the question's agent on its conversation, where you answer in your own words (see [The opened agent](#the-opened-agent)).
- **A parked card's agent is resumed first.**
  A card is parked when it waits on you with no agent running, its tab closed or holding only its own shell, and ocnus can continue its agent's Claude Code session, as `task asks --json` gives it in `parked` (see [Tasks: `task asks`](../../../guide/tasks/task-asks.md)).
  For a question of such a card, `Brief me & open →` runs `ocnus task resume <space> <card>` first, which opens the card's tab again and continues its agent's session there (see [Tasks: `task resume`](../../../guide/tasks/task-resume.md)), and opens the agent once that is done, so that you answer it in your own words in its conversation.
  One card resumes at a time.
  When ocnus cannot resume the card, as when Claude Code no longer keeps its session's transcript, the question shows what `task resume` said, with its buttons or rows under it, as a refused answer does, and nothing opens.
  An option's button or row answers a parked card as it answers any other, `Something else / dismiss` among them, and `task answer` resumes the card with the answer (see [Tasks: `task answer`](../../../guide/tasks/task-answer.md)).
- **A click on any other button or row answers its question,** with `ocnus task answer <space> <card> <question> <option>`.
  From the click, the question shows the choice beside a spinner in place of its buttons or rows, and takes no second answer.
  Once the command exits zero, which is once ocnus says the agent, the prompt's hook or GitHub took the answer, it shows `✓ Sent:` and the choice until ocnus no longer lists the question.
  Each question has its own state, so one being sent holds no other.
  The questions are read again as soon as an answer has ended.
- **The question ocnus's watch asks about a card a canceled card holds** (see [Tasks: the chain](../../../guide/tasks/the-chain.md)) shows as Asking, at `start`, with the watch's two options as rows.
  It has no agent: a click on one has `task answer` record it as your answer, which ends the card's wait, and shows `✓ Sent:` once that is recorded.
  What it says, such as removing the relation in Linear and starting the card, is yours to do.
  It has no `dismiss`, since it has no chat to wait in, so its last row is Something else, as before, which has no agent to open: give your own words with `ocnus task answer <space> <card> <question> <answer>` instead.
- **When ocnus refuses the answer or cannot deliver it,** the question shows what `task answer` said, with its buttons or rows back under it, and nothing reads as sent, so a question that still waits can be answered again.
  That is so for a question answered already in the tab, one whose agent is not running and whose card is not parked, so that it cannot be resumed with the answer, a pull request GitHub will not merge as it stands, and each of the other refusals under [Tasks: `task answer`](../../../guide/tasks/task-answer.md), and for a command that cannot start or has not ended after 2 minutes.
- **It keeps up on its own** while Herdr's window is visible.
  It looks every second, and reads the questions again every 4 seconds, at once when Herdr's tabs in the space open, close, are renamed or report another status, and once an answer has ended.
  So a question shows within 5 seconds of ocnus listing it, and goes within 5 seconds of ocnus no longer listing it, however it was answered: by a click, in the agent's tab or by a merge on GitHub, which ocnus records within a minute.
  Showing another space reads that space's questions at once.
  The spaces and the cards' titles are read when another space shows and every minute, on their own, so a slow Linear never holds the questions up.
  Nothing is read while the window is hidden, and it redraws only when what it shows has changed.
- **In place of the list, one line says why** there is none:

  | It says | When |
  |---|---|
  | `Nothing needs you.` | No question waits on you in the space, and its cards have not been read yet: once they are, the graph of its cards shows in its place (see [When nothing needs you](#when-nothing-needs-you)). |
  | `Nothing needs you.`, then what `task ls` said | No question waits on you in the space, and `task ls` could not list its cards, as when no Linear key is saved. |
  | `This space is not an ocnus space.` | The Herdr space that is showing is not one of ocnus's spaces. |
  | `This ocnus cannot list the questions. Run: ocnus update` | The `ocnus` it runs is from before `task asks`. |
  | What `task asks` or `space ls` said, such as that `sqlite3` is not installed | Either one failed, or could not run. |

- **It works nothing out itself.**
  The space comes from `space ls --json`, the questions from `task asks <space> --json`, the titles from `task ls <space> --json`, and what an answer does from `task answer`, so Needs you and the commands always agree.
  A merge's cost is the `used` that `task asks` gives it, drawn as it is: its labels, `not the whole card` and whether there is a cost at all are ocnus's to say.
  It runs the `ocnus` on your `PATH`, or the copy it is linked from when Herdr cannot start that, as the other panels do.

## When nothing needs you

While no question waits on you in a space, Needs you shows the space's cards in place of the lone `Nothing needs you.` line: the cards in flight, and the Todo cards that wait on them, in one lane for each machine.
It reads them from `task ls <space> --json`, the read that gives the cards' titles, and works out where each card goes in `graph.js`.
The Dashboard keeps its one line.

- **A card is in flight** when a machine has taken it up, whether it still holds it or has released it, or when its status in Linear has started.
  A Todo card shows too when it waits on a card in flight: a blocker of it that is not done or canceled is in flight.
  A Todo card that waits on nothing in flight does not show, and neither does a Backlog or Triage card, unless the Backlog control is on.
- **The Backlog control**, above the lanes, reads `Backlog` with `Off` and `On` side by side, the one it is set to marked, and a click on the other sets it.
  It is off until you turn it on.
  On, it adds the space's cards in Backlog and Triage that are not in flight, drawn fainter, so that the work coming in does not compete with what is running.
  A Backlog or Triage card that waits on a card a machine holds goes in that machine's lane, this machine's first, below what it waits on.
  One that waits on nothing open goes in Incoming, a lane of its own after No machine.
  One that waits only on cards no machine holds goes in No machine.
  The choice is kept for each space, and across a restart of Herdr.
- **The Scope control**, beside the Backlog control, or under it when the column is narrow, reads `Scope` with `This machine` and `All machines` side by side, the one it is set to marked, and a click on the other sets it.
  It shows all machines until you pick `This machine`.
  On `This machine`, only this machine's lane shows, and Incoming when the Backlog control has put a card there, so that you see this machine's own work and what is coming to it.
  A card that one of them waits on and that another machine holds, or that no machine holds, shows as a faint node at the top of this machine's lane, with its machine when one holds it, and its arrow.
  The choice is kept for each space beside the Backlog control's, and across a restart of Herdr.
- **Each machine that holds a card has a lane**, a band with the machine's name and how many of its cards show.
  This machine's lane comes first, marked `this machine`, even when it holds no card.
  The other machines' lanes come next, by name, then No machine, when it has a card, and last Incoming, when the Backlog control has put a card there.
- **A card goes in the lane of the machine that holds it.**
  A Todo card no machine holds goes in the lane of the machine that holds its first open blocker, this machine's first, so that it sits below what it waits on.
  Every other card goes in No machine: a card a machine has released, and a card that has started in Linear with no machine holding it.
- **In a lane, the cards that wait sit below the cards they wait on.**
  A card's layer is one more than its deepest open blocker in the same lane, and each layer starts a row of its own.
  In a layer, the cards in flight come first, then the cards that wait, each by ID, the highest number first.
  A row holds two cards side by side, and a third wraps onto the next row, so that the lanes read in the column's width with no sideways scrolling.
- **Each card shows** its ID, the step it stands at, a `started` mark when its status in Linear has started, and its title, cut short, with the whole of it on hover.
  A card in flight has a border in the theme's `working` colour, and a card that waits a plain one, with its title dimmed.
- **An arrow runs from each card to each card it blocks**, within a lane and across lanes, for each blocker that is not done or canceled.
  An arrow from the row right above, in the same column of the same lane, drops straight down onto the top of the card it blocks.
  Every other arrow, past a layer, to the other column or to another lane, leaves the blocker's right side into a gutter on the graph's right, runs along it on a track of its own, and comes into the right side of the card it blocks, so that no arrow crosses a card.
  Where a card has another beside it on its right, its arrow goes through the gap between the two and the gap between the rows.
  Each arrow along the gap between two rows has a line of its own there, and the gap widens for a second and each one after, so that no two arrows share a line.
  A second arrow into one card comes in a little lower than the first, and each one after lower again, so that each has its own head.
  In a space where no card blocks another, the cards show in their lanes with no arrows and no gutter.
- **A blocker the graph does not otherwise show is a faint node**, such as a Backlog card while the Backlog control is off, or a card of another team, so that no arrow points at nothing.
  It sits in a strip at the top of the lane of the first card it blocks, drawn faint, with its ID, and its machine when one holds it, and its arrows start from it.
  With the Backlog control on, a Backlog or Triage blocker is a card the control added, drawn fainter in its own place, and its arrows start from that card.
- **A click on a card of this machine opens its agent**, as a click on its row in the card list does.
  A running card's agent opens at once, in place of Needs you (see [The opened agent](#the-opened-agent)).
  A parked card is resumed first, with `task resume <space> <card>`, and its agent opens once ocnus says it has resumed it.
  When it cannot be resumed, a notification says what ocnus said, and nothing opens.
  Which cards are running here, and which are parked, is ocnus's to say, in `task log <space> --json`, which it reads every 6 seconds while the graph shows, and at once when Herdr's tabs change.
  Every other card has no click: another machine's, a card no machine holds, a card of this machine with no agent here, and a faint node of a blocker the graph does not otherwise show.
- **It keeps up on its own.**
  The questions are still read every 4 seconds, so it gives way to them within 5 seconds of one starting to wait, and comes back within 5 seconds of the last one going.
  While it shows, the cards are read every 40 seconds, counted from the start of the last read, so that a hand-off, a new blocker or a merged card shows within a minute, even when `task ls` waits its full 20 seconds on Linear.
- **When the cards cannot be read**, as when no Linear key is saved, it shows `Nothing needs you.`, and under it what `task ls` said.

## The opened agent

On `vibe`, opening an agent shows it in the right column in place of Needs you: where its card stands, a brief of its agent, its live conversation, a Trace of its steps and its Terminal, so that you can catch up on it and answer it without finding its tab or reading code.
It is a second view of the `needs-you` mod, so `vibe.json` holds nothing more for it.

- **Open an agent** with a click on a running card in the card list, with `Brief me & open →` under a question in Needs you, or with Something else on the question ocnus's watch asks, which has no `Something else / dismiss`.
  Each sets Herdr's shared value `ocnus.open` to `{space, card}`, and the opened agent shows the card it names while it is a card of the space that is showing.
  For a parked card, each of them resumes the card's agent with `ocnus task resume <space> <card>` first, and opens it once that is done, so that its conversation is the agent's own again.
  A click on another running card opens that one in its place.
  While another space shows, Needs you shows that space's questions.
- **The header** has `← Needs you`, the card's ID and title, its status as its row in the card list shows it, a link to each of its pull requests, named by its repo and number, such as `acme/api#7 ↗`, or on GitLab a merge request by its repo's full path and number, such as `acme/sub/api!12 ↗`, which opens it in your browser, or `No PR yet` before it has one, and the nine steps by name, in order: research, define, plan, breakdown, start, refresh, build, review and pr.
  The step the card is at, as `ocnus task log` has it, is bright, with a bar in its status's colour, the steps done are grey, and the steps to come, and any its log has nothing for, are dim.
  The title is the one the card list has from `task ls`, kept while the card is open.
- **The brief** is under the header: Task, So far and Now, as `task brief <space> <card> --json` gives them (see [Tasks: `task brief`](../../../guide/tasks/task-brief.md)), with how long ago it was made.
  It is asked for when the card is opened, which gives the brief ocnus keeps when the card has no hand-off since it was made, and makes a new one otherwise.
  Refresh makes a new one.
  A new brief is a model call on a copy of the agent's session, so an agent at work keeps going, and a question it waits on stays unanswered.
  While one is being made the brief says `Making a brief…`, and the rest of the opened agent can be used.
  When none can be made, it says why in a line, as `task brief` says it, and Conversation, Trace and Terminal work as they do with one.
  Under Task, So far and Now, a card that is a slice shows where it sits: a line with its place among its parent's slices and its parent's ID and title, such as `Slice 2 of 3 of ABC-100 Orders`, then a row for each of the parent's slices, in the order breakdown made them, with its ID, its status in Linear and its title, the open card's row bright and marked `→`.
  A card with slices of its own shows them the same way, under a line that counts them, such as `3 slices`, after its own place when it is a slice too, and a card with neither shows nothing there.
  They come from Linear, with `ocnus linear place <card> --json`, not from the model, so they are whole and name the parent's title whatever the brief's Task line says.
  They are read when the card is opened, apart from the brief, so they show while one is being made and when none can be made, and again on Refresh.
  When Linear cannot be read, as with no key saved or Linear out of reach, a dim line in their place says why, as `linear place` says it, so a slice never looks like a card with no parent.
  `Minimize`, at the end of the brief's heading, shrinks the brief to that one line: `Brief`, how long ago it was made or `Making a brief…`, Refresh, which still makes a new one, and `Expand` in place of `Minimize`.
  Task, So far, Now, why there is no brief and the slices are hidden until you click `Expand`.
- **Conversation** is the tab it opens on.
  While the agent asks, its question shows first, as its entry in Needs you shows it, with the same buttons or rows, which do what they do there and show what was sent.
  The questions show in a box as tall as they are, up to 320 px, which, when they are taller, scrolls with the wheel and shows a scrollbar.
  Each question has `Minimize` at the end of its header row, whatever its kind, which shrinks the box to one line: the card's ID, the question's kind in its colour, the start of its text, and `Expand`, which shows the whole box again, with its buttons or rows.
  When the box holds more than one question, the line shows the first, in the order Needs you lists them.
  A new question from the agent opens the box again, so a minimized box never hides a question you have not seen.
  The box and the brief are open each time an agent is opened: what you minimize is kept for the open card alone, and not once you leave it, with `← Needs you`, Esc, `Next needing you →` or a click on another card.
  Under it is the agent's own terminal, live, not a copy of it: a Herdr window with no frame, holding the terminal that `task log` gives as the card's `terminal`, laid over the rest of the column, to the window's right and bottom edges.
  It takes the room that minimizing the box or the brief frees, and gives it back when you expand them.
  What the agent prints shows as it does in its tab, and what you type there goes to the agent.
  When the card's work starts and the build phase's agent takes over from the write-up phase's, the new agent's terminal shows, with no need to open the card again.
  With no terminal a line takes its place, once the card has merged:

  `Session ended: the card merged and ocnus's watch finished its task.`

  once you have closed the card before it was built, at research or as done during its write-up, which ends it with nothing merged:

  `Session ended: the card was closed, and ocnus put its tab away.`

  and otherwise:

  `No agent is running for this card.`

  The card stays open when its agent goes.
  While a question waits and the card's agent is not running, whether the card is parked or its agent cannot be resumed, as `task asks` gives it with `running` false, the terminal has no agent in it, so neither the terminal nor `No agent is running for this card.` shows in Conversation.
  The question box takes the whole tab instead, from under the tabs to the bottom of the column, with no cap of 320 px and no `Minimize`, and scrolls only when the questions are taller than the tab.
  A box you minimized before shows whole then.
  Once the agent runs again, however it was resumed, its terminal comes back under the box, which is capped at 320 px and has `Minimize` again.
- **Trace** shows the card's latest run on one timeline, a row for each of the nine steps, with the times `ocnus task log <space> <card>` gives.
  Over the rows are the run's total time and how long it waited on you.
  Each row has a bar for each stretch of the step's time: grey while the agent worked, and amber while it waited on you, each at its place in the run and as long as its time beside the others, and never under 3px wide, so a step of seconds still shows beside a wait of hours.
  A step the card went through more than once has bars for each time.
  Each row says how long the step took and how long of it was waiting, with `now` on the step still going on, whose bar reaches now, as does a question still waiting, in amber.
  A step with flags has `⚑` on its row.
  A step the card has not reached says `not reached`, and a step it went past with nothing in its log says `not logged`, as the refresh step does on a card whose task started before there was one, and `research` on a card that was not researched.
  When the log cannot be read, Trace says why where the rows would be.
- **A click on a step** shows what it recorded, under the rows: each time the card was in it, then each of its hand-offs, with when it happened, its summary, its flags, and any question it asked, with its options and your answer.
  Before any click, the latest step shows.
- **Terminal**, the third tab, shows the card's terminal over the whole tab, from under the tabs to the bottom of the column, with no question box over it, whether or not a question waits.
  It is the same terminal Conversation shows, the card's `terminal` from `task log`, in the same window with no frame, not a shell of its own, so what you type there goes to the agent, even while a question waits, with nothing to answer, dismiss or minimize first.
  It grows and shrinks with the tab as you minimize and expand the brief.
  While the card's agent is not running and its tab is still open, holding only its own shell, as for a parked card, it shows that shell, where Conversation shows the question box alone.
  Something you start in that shell keeps ocnus from seeing the card as having no agent, as it would in the card's own tab.
  Once the card's tab is closed, it shows the line Conversation shows with no terminal: `No agent is running for this card.`, or one of the two `Session ended` lines for a card that merged or was closed.
  When the card's terminal changes while it shows, as when its agent is resumed in a new tab, the new terminal shows, with no need to open the card again.
  Each card still opens on Conversation, and leaving it from Terminal, with `← Needs you`, Esc or `Next needing you →`, closes the terminal's window, as leaving from Conversation does.
- **Esc** goes back to Needs you, as `← Needs you` does, but while the keyboard is in the agent's terminal, where Esc goes to the agent as it does in its tab.
  Right after an agent is opened the column has the keyboard, so Esc goes back until you click in the terminal; a click anywhere else in the column gives the keyboard back to it.
- **`Next needing you →`** opens the agent of the next question in Needs you, in the order it lists them, going round from the last to the first.
  With no other agent needing you it is dim, and cannot be pressed.
- **It keeps up on its own** while Herdr's window is visible.
  It reads `task log <space> <card> --json` every 6 seconds and at once when Herdr's tabs in the space change, as they do when the agent asks or goes on, so a hand-off, or a change in what the agent is doing, shows in its header and its Trace within 10 seconds.
  Nothing is read while the window is hidden.

The Trace is `trace` in what `task log <space> <card> --json` prints, worked out by ocnus from the hand-offs `task log` reads, so the opened agent draws it and holds no rules.
It is `null` for a card with no hand-off, and otherwise:

| Key | What it is |
|---|---|
| `run` | The card's latest run, as each of the card's `steps` has it: its rows since its latest `new` |
| `seconds`, `took` | The run's time, in seconds and as `task log` words a time: the sum of its stretches |
| `waited`, `waited_for` | How much of that was waiting on you, the same two ways |
| `open` | `true` while a stretch is still going on |
| `steps` | The nine steps in order, each as below |

Each of `steps`:

| Key | What it is |
|---|---|
| `step` | Its name |
| `state` | The first of these that holds: `now` for the step the card stands on (`stand`), `done` for a step with a hand-off in the run, `not logged` for a step the card went past with none, and `not reached` for one it has not come to |
| `seconds`, `took`, `waited`, `waited_for` | Its time and how much of it was waiting, the sums of its passes' |
| `flags` | `true` when one of its hand-offs has flags |
| `passes` | Each time the card was in the step, oldest first, as below |

A row of `setup`, start's old name, is start's.
A merged card stands on no step.

A pass is one time the card was in a step: its hand-offs of that step in a row, as `host report --card` counts a step.
The step under way has a pass from the hand-off before it, before it hands off itself.
`start` has a pass with no time, since its row has none, but for the wait on you when ocnus's watch asks about a card it could not start (see [Tasks: the chain](../../../guide/tasks/the-chain.md)): the question waits in `start`'s pass, and your answer ends the wait with nothing under way after it.
`new` is no step, so it has none.
Each of `passes`:

| Key | What it is |
|---|---|
| `start`, `end` | When it began, the hand-off before its first, and when it ended, its last, or now for one still going on, in UTC as `task log --json` gives times |
| `clock` | When it began, as a hand-off's `clock` is |
| `seconds`, `took`, `waited`, `waited_for` | Its time and how much of it was waiting |
| `offset` | Where it begins on the timeline: the seconds of the run's stretches before it |
| `open` | `true` while it is still going on |
| `stretches` | Its time, as below |
| `handoffs` | Its hand-offs, oldest first, each as `task log --json` gives it in the card's `steps` |

A stretch is the time of one hand-off, of one kind.
Stretches lie end to end, each at its `offset`, so a time `task log` does not count, such as the time between the approval and `task start`, takes no room.
Each of `stretches`:

| Key | What it is |
|---|---|
| `kind` | `work` for a step's own time, from the hand-off before; `wait` for an answer's, from the question to your answer; and `both` for a time `task log` says includes waiting on you, as when an answer was not recorded |
| `seconds` | Its time |
| `offset` | Where it begins: the seconds of the run's stretches before it |
| `open` | `true` for the one still going on, which runs to now: a `wait` while a question waits on you, and `work` on the step under way |

The slices under the brief are what `ocnus linear place <card> --json` prints, worked out by ocnus from one question to Linear, so the opened agent draws them and holds no rules.
Without `--json` it prints the same in words, each list's line, then a line for each slice, with `→` on the card's own:

```text
Slice 2 of 3 of ABC-100 Orders
  ABC-130  Done  Order list
→ ABC-122  In Progress  Export orders as CSV
  ABC-124  Todo  Order notes
```

For a card with neither a parent nor slices of its own, it prints one line, `ABC-122 is not a slice and has no slices of its own.`, and no lists.
It needs only Read permission, and like `linear read` it lists no slices when the card or its parent has more than 50 sub-issues, since what it read would pass for the whole.
When it cannot say, it prints nothing on stdout and exits non-zero, and the opened agent shows what it said.
Its JSON:

| Key | What it is |
|---|---|
| `card` | The card's ID |
| `parent` | The card it was sliced from, as its `id` and `title`, or `null` for a card with none |
| `lists` | What shows under the brief, each as below: a slice's place among its parent's slices, then the card's own slices, and none for a card with neither |

Each of `lists`:

| Key | What it is |
|---|---|
| `line` | Its line, such as `Slice 2 of 3 of ABC-100 Orders` for a slice, or `3 slices` for a card's own |
| `slices` | Each slice, as below, oldest first, in the order breakdown made them |

Each of `slices`:

| Key | What it is |
|---|---|
| `id`, `title` | The slice's ID and title, as Linear has them |
| `status` | Its status in Linear, as its `name` and its `type`, such as `In Progress` and `started` |
| `current` | `true` on the card's own row, and `false` on every other |

## On the Dashboard

While the Dashboard shows, Needs you has the questions that wait on you in every space, each space's under a line with its name, each drawn as that space's own Needs you draws it (see [The Dashboard](../the-dashboard.md)).

- **Its reads are every space's**: `ocnus task asks --all --json` for the questions and `ocnus task ls --all --json` for the cards' titles, as often as it reads one space's.
  A question shows within 5 seconds of ocnus listing it, and goes within 5 seconds of ocnus no longer listing it, and it reads again at once when a tab changes in any space.
- **Each space's questions come in the order its own list has them**, the merges after the rest, and a space with none is left out.
  When none waits in any space, one line says so, and a space whose questions could not be listed says why under its name.
- **A click on an option answers the question in its own space**, with `ocnus task answer <space> <card> <question> <option>`, and shows `✓ Sent:` as it does there, with the Dashboard still showing.
  `Something else / dismiss` is such an option.
- **`Brief me & open →`, and Something else on the watch's question, show the card's space**, with its agent opened, as they open it there (see [Opening an agent from it](../the-dashboard.md#opening-an-agent-from-it)).
  Each sets the card as the one whose agent is open, then shows its space as a click on that space in the Ocnus spaces panel does, with `ocnus space open` first for a space that is not open in Herdr.
  For a parked card, each runs `ocnus task resume <space> <card> --no-focus` first, which opens the card's tab without Herdr showing it, and shows its space once that is done.
  No other click leaves the Dashboard, and the opened agent never shows on the Dashboard itself.
- **The heading counts every space's questions.**
- **It tells the Dashboard by its folder**, the one `ocnus space ls --json` gives under the key `dashboard`, as it tells a space by the space's folder.
