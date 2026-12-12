# The `card-list` mod

The card list, at the top of the `vibe` layout's middle column, and in a column of its own beside the terminals on `showcase`: the cards of the space that is showing, in three views.
Agents lists the cards running now, and the parked ones, which wait on you with no agent running, the ones that need you first; Linear lists every open card under its parent card, with Start for a card not approved yet.
Machines lists every open card under the machine that holds it, with the cards no machine holds apart.
There a parent card shows how many of its sub-issues have merged, with its open sub-issues the same machine holds under it, as in Linear, and a sub-issue whose parent is elsewhere names its parent.
In Linear, a card another machine has released has Pick up, and one another machine holds has Take, which asks before it takes the card.
In Agents, a card built on another running card, as a stacked slice is on the slice below, is drawn under it.
In Linear, a slice in a stack says how its stack stands, and the one that can be merged now says so.
A row in Agents has Close once the card's session has nothing left to do, in its write-up phase, at research or in its build phase.
A running card whose agent can't be read says so under its title, with what you can do.
A running card whose agent is out of date says so under its title, naming `ocnus task restart`.
A card on this machine's test fast track has a `fast track` mark after its title, in every view.
A click on a running card opens its agent on the right, and a click on a parked card resumes its agent first.
A search box at its top narrows the view to the cards whose ID, title or row has what you type.
See [The card list](#the-card-list).

## The card list

On the `vibe` layout, the card list fills the top of the middle column, above the place for Brainstorm, and `showcase` has it in a column of its own beside the terminals.
It shows the cards of the space that is showing in three views, so that you can tell where each card stands, start one and open its agent with a click, without looking for a tab or opening Linear.

- **A toggle at its top picks the view**: Agents, Linear or Machines, each with a number: how many cards are running in Agents, how many are open in Linear, and how many machines hold an open card in Machines.
  Machines counts as many machines as it has machine rows, so `No machine` is not counted, and it shows 0 when no machine holds a card.
  The list shows Agents until you click another side, and a click on a side shows that view.
  Herdr starts it on Agents again.
  A list too long for its place scrolls there, and Brainstorm's place below it stays as it is.
- **A search box beside the toggle narrows the view to the cards you look for**, as you type.
  While it is empty, it shows what the view lists: `running now · needs you first` in Agents, `every open card · by parent` in Linear and `every open card · by machine` in Machines.
  A card shows when what you type is anywhere in its ID, its title or the rest of what its row shows: its parent and its place under it, the card it is built on, its stack's line, the machine that holds it and its step there, its status, what it waits on and its `fast track` mark, and on a parent's row how many of its sub-issues have merged.
  Casing does not count: `lab-297`, `LAB-297` and `Lab-297` find the same card.
  Spaces before or after what you type are left out.
  A card's time and tokens are not searched, since they change every few seconds.
  In Linear, a card that matches shows with its parent's row and that parent's other sub-issues, and one with no parent under `No parent card`, without the cards there that do not match.
  In Agents, a card that matches shows with the rest of its stack, the cards it is built on and the ones built on it.
  In Machines, a card that matches shows under its machine's row, and one no machine holds under `No machine`, without the cards there that do not match.
  A sub-issue that matches where it is drawn under its parent's row shows with that row and the parent's other sub-issues there, under `No machine` too, as in Linear.
  `No machine` shows under a search only when one of its cards matches, and its count stays the number of every open card no machine holds, so `No machine (5)` can stand over the 2 cards that match.
  A machine's row matches its name, and this machine's matches `this machine` too, so a search for a machine shows all the cards it holds.
  Each card that matches has a border round its row, which the rows shown with it have not, and every row keeps its click, Start and Close.
  When no card in the view matches, `No card matches the search.` stands in place of the rows.
  The search holds as the list updates, so a card that starts running, changes status or is added shows or stays hidden by it.
  Both views share the search, which stays when you switch views or another space shows, and Herdr starts with it empty.
  Escape in the box, or the `×` at its end, empties it, and the view shows as it does with no search.
  A search leaves the toggle's numbers as they are.
- **Agents lists the cards that are running, and the parked ones**, and no others, one row each however many tabs a card has.
  A card is running while a tab ocnus opened for it is open and the phase that tab is for is still going on: its write-up tab until the card is approved and its agent's turn there has ended, then its task's tab, from when `task start` records the start until its pull requests have merged.
  So when the build phase starts, the card's row goes on with the newer agent.
  A held card whose write-up tab is still open is not running once its agent's turn there has ended, and neither is a merged card whose tab has not closed yet, nor a card whose tab you closed while its step was under way.
  A card you start with `task new` is running as soon as its write-up tab is open.
  A parked card is not running, but keeps its row: it waits on your answer, your approval or your merge with no agent running, its tab closed or holding only its own shell, and ocnus can continue its agent's Claude Code session, as [`task resume`](../../../guide/tasks/task-resume.md) does.
  A stacked slice whose pr step waits for the pull request of the slice below to open is parked the same way, though it waits on that slice and not on you, and keeps its row too.
- **Its rows come in order of need**: Stuck first, then Permission, Approve? and Asking together, then Merge?, then Waiting, Delegating, Retrying and Working together.
  Rows of the same need come in the order of their IDs, by number, so a row moves only when its status changes.
- **A card built on another is drawn under it.**
  With stacking on, a slice starts on the slice below's branch before that slice has merged (see [Stacking slices](../../../guide/tasks/stacking-slices.md)), so what happens to the slice below, such as a conflict, a change you ask for or its merge, reaches the slice built on it.
  A running card that is built on another running card has its row directly under that card's row, with its ID and title starting further right, as the Linear view draws a sub-issue under its parent card.
  The card it is built on is the slice below that `ocnus task stack` names for it.
  A longer stack nests a level further for each card: with LAB-297, LAB-298 and LAB-299 all running, each built on the one before, LAB-298 is under LAB-297, and LAB-299 is under LAB-298 and further right than it.
  A stack is placed as one group, where its most urgent card would be placed alone in the order of need.
  In the group, the card the others are built on comes first and each card built on it follows, whatever their statuses, so a change of status never moves a card away from the card it is built on.
  When the card it is built on is not in Agents, because it has merged or is not running, the card on top is a row of its own, not further right, and the line under its title starts with a note naming that card, as `on LAB-297`.
  The note stays once that card has merged, for as long as the card on top is running, since `task stack` goes on naming the slice below it.
  A card built on no other has no note, and a card in no stack is placed by its own need and ID.
  A row under another shows all that any row of Agents shows, opens its card's agent with a click and keeps its Close, and the toggle still counts every running card.
- **A row shows** the card's ID, its title and, under it, which sub-issue of which parent card it is, as `2/4 of LAB-30` and that card's title, or `no parent card`.
  A Waiting card's line starts with whose pull request it waits on, as `waiting on LAB-297's pull request`, or each repo's where its repos sit on different slices, as `waiting on LAB-297's pull request in api and LAB-290's in web`.
  A Delegating card's line under its title starts with the subagents its agent waits on, as `running ocnus-defects`, and the row's time is how long they have run.
  A Retrying card's line under its title starts with the error its agent hit and the retry to come, as `agent hit an error: a server error, retry 2 of 3 in 4m 00s`.
  Then a bar of nine boxes, one for each step, research, define, plan, breakdown, start, refresh, build, review and pr: the box of the step the card stands on, as `task log` has it, is in the colour of its status, the boxes before it are done, and the bar's tooltip names the step.
  A card at its research step stands on `research`, so its first box is in the colour of its status, the other eight are still to come, and its tooltip says `research`.
  A card that was not researched has gone past `research` all the same, so its first box shows as done.
  Then its status, and how long it has been so, as `ocnus task log <space>` gives it, over the tokens the card's agents have used so far over all its steps, as `640k tok` or `1.2M tok` (see [Tasks: `task log`](../../../guide/tasks/task-log.md)).
  A card with no figures shows the time alone, never 0.
- **A status is the first of these that holds**, in its colour:

  | Status | Colour | The card |
  |---|---|---|
  | Stuck | Red | `task log` says its agent is stuck or has stopped: it hit an error, stopped without handing off, had its question dismissed, is not running, can't be read, is still working 10 minutes after it asked, waits on a subagent of its own that has run in the background for 30 minutes or looks hung with no try of ocnus's watch's to come, or a pull request of the card's is closed, in conflict, has a check that failed or is unwatched |
  | Permission | Amber | Its agent waits on a permission prompt in its tab |
  | Approve? | Amber | `sdlc-breakdown` asks you to approve the card |
  | Asking | Amber | It waits on you for anything else: a question its step asked, its agent asking in its tab or waiting for a sign-in, or the question ocnus's watch asks about a card a canceled card holds (see [Tasks: the chain](../../../guide/tasks/the-chain.md)) |
  | Merge? | Green or amber | Its pull requests wait on you to merge them: green once the card is ready to merge, as its dot in the Step counts section is, and amber until then |
  | Waiting | Blue | Its pr step waits for the pull request of the slice below to open, which asks you nothing, and the line under its title names the slice each of its repos sits on (see [Stacking slices](../../../guide/tasks/stacking-slices.md)) |
  | Delegating | Blue | It is running, and its agent has ended its turn to wait on subagents it runs in the background, such as the review step's defect pass (see [Tasks: the subagent hooks](../../../guide/tasks/subagents.md)) |
  | Retrying | Blue | It is running, and its agent hit an error, or looks hung, that ocnus's watch has a retry of to come (see [Tasks: retrying an agent that hit an error](../../../guide/tasks/retries.md)) |
  | Working | Blue | It is running, and none of those holds: its step is under way |

  A card whose step failed is Stuck too.
  A card whose pr step waits for the pull request below is Waiting whether it is running or parked, and is not Stuck for having no agent running.
  A Delegating card is not Stuck, and has no Close, as a Working card has none: it only waits on its subagents.
  Once the first of them has run for 30 minutes, as when one has hung, it is Stuck, and has Close.
  A Working card whose agent looks hung, its turn going on with nothing of the card's to wait on and no sign of work for 10 minutes, is Retrying while ocnus's watch has a try of it to come, Esc then `continue`, with the try that is next under its title, as `agent looks hung, retry 1 of 3 in 45s` (see [Tasks: retrying an agent that hit an error](../../../guide/tasks/retries.md#a-hung-agent)).
  Once its 3 tries have been made and its agent is counted as hung again, or at once in a space whose retries are off, it is Stuck (see [Tasks: `task log`](../../../guide/tasks/task-log.md)).
  Either way it has Close, which presses Esc in its tab to end that turn before it puts the session away.
  A Retrying card is not Stuck, since ocnus's watch is seeing to its agent's error or hang, but keeps Close, as a Stuck card has it, since its agent's turn has ended on the error, or, for a hang, would never end.
  Once its 3 retries have been made and its agent hits such an error again, or its agent hits an error that is never retried, it is Stuck, and `task log` names the error.
  A parked card has the status of what it asks, Asking, Approve? or Merge?, and is not Stuck for having no agent running, but is Stuck for its pull requests as any card with no agent running is: while one is closed, in conflict or has a check that failed, until ocnus's watch has resumed it, and while nothing can watch them (see [Hand-offs](../hand-offs/stuck-agents.md)).

  Answering is Needs you's: a row only shows that a card is asking.
- **Linear lists every open card of the space's teams**, the cards `ocnus task ls <space>` lists, each under the row of its parent card, parents in the order of their IDs, the highest number first, and each sub-issue in its place, which its row starts with, as `2/4`.
  A parent has a row even when it is not running, when it is not open itself and when it is in another team.
  Its row shows only its ID, its title, its status when it is running or parked, or `no agent`, and how many of its sub-issues have merged, as `1/4 merged`: no steps and no button.
  A sub-issue that is a parent too shows only as the head of its own sub-issues.
  Cards with no parent come last, under `No parent card`, the highest number first.
  A running or parked card's row shows what its row in Agents shows, but for the line about its parent.
  Any other row is the first of these that fits:
  - **Released**, with a Pick up button, for a card another machine has released in Linear, or **the name of the machine**, with a Take button, for one another machine holds there, whatever its status, as `task ls` gives its holder (see [Seeing a space's cards](../seeing-a-spaces-cards.md) and [Tasks: `task handover` and `task pickup`](../../../guide/tasks/task-handover.md#picking-a-card-up-from-herdr)).
    Its bar is on the step of the card's newest hand-off on that machine, and the button's tooltip names the machine and when it last wrote the card in Linear.
    The row of a card another machine holds also says so under its title, as `held by mac-b at build`, with the step of the card's newest hand-off there, so that a name its word's cell cuts short can be read whole, and a search for the machine's name finds the cards it holds.
    A card this machine holds or released is not one of them, and neither is a card whose run has ended, which no machine holds.
  - **Held**, with each card it waits on, as `waits on LAB-9`, and no Start button, for a card `task ls` says is held, whatever its status (see [Seeing a space's cards](../seeing-a-spaces-cards.md) and [Tasks: `task start`](../../../guide/tasks/task-start.md#holding-a-blocked-card)).
    Its bar is on start once you have approved it, which `task ls` says with `waits` whatever status a team's map has put it in, and empty before, as for a card in Triage or Backlog.
    Once every card that holds it is done, its row is the one it would have had without them, such as Not started, with Start, for a card in Triage or Backlog that you have not approved, and ocnus's watch starts it then only if you have approved it.
  - **Not started**, with an empty bar and a Start button, for a card not approved yet that no card holds: in Backlog, or another status before its team's first not-started one (a status of type `triage` or `backlog`).
    A card that a team's map keeps in Backlog once you have approved it, which `task ls` says with `waits`, has no Start, since Start would write it up again, and shows its bar and status as the next line says.
  - **Its bar and status as `task log` has them**, such as Stuck when its agent has stopped or Merge? when its pull requests wait on you, or, when no status holds, its status in Linear, such as Todo, in grey.
    A card that is not running is never Working.
- **Machines lists the same open cards as Linear, under the machine that holds each**, to show what each machine is doing now.
  A machine holds a card while `task ls` gives the card a holder that has not released it (see [Seeing a space's cards](../seeing-a-spaces-cards.md)).
  Each machine that holds a card has a row of its own, with its name, how many cards it holds in brackets right after it, as `mac-a (3)`, and `this machine` at the row's end for the machine Herdr runs on.
  The number on the Machines side of the toggle is how many machines hold an open card, one for each such row.
  This machine's row comes first, then the other machines by name.
  Under each machine's row come the cards it holds, the highest number first.
  `No machine` comes last, a row like a machine's, in the same size and colour, with how many open cards no machine holds in brackets, as `No machine (2)`.
  Under it come those cards, the highest number first: those a machine has released, and those no machine has held, or whose run has ended.
  It shows whenever Machines lists an open card, as `No machine (0)` with no card under it when a machine holds every one, so that an empty `No machine` can be told from a view that has not read the cards.
  Where one line stands in place of the rows, as when the cards cannot be read from Linear or no card is open, `No machine` does not show either.
  Each card's row is the one Linear gives it: a running card has its status, a card another machine holds has Take, one it has released has Pick up, and one not approved yet has Start.
  A card that an open card names as its parent has the row Linear gives a parent instead, in its place under the machine that holds it or under `No machine`: its ID, its title, its status when it is running or parked, or `no agent`, and how many of its sub-issues have merged, as `1/4 merged`, whichever machines hold them.
  So a parent's row has no steps and no button, and Machines offers no Take, Pick up or Start on a parent card, as Linear does not.
  Directly under it come its open sub-issues held under the same row, in the order of their places, each row starting with its place, as `2/4`, so that it is drawn further right.
  A card whose sub-issues have all merged, so that no open card names it as its parent, has a parent's row too, from the sub-issues that `task ls --json` counts in its `children`, with its count, as `5/5 merged`, and nothing under it, so that a card that only waits to be closed stands out.
  A sub-issue whose parent another machine holds, no machine holds, or that is not open stays under the row that holds it, in its place by number, and the line under its title names its place and its parent, as `2/4 of LAB-30` and that card's title.
  A card that has sub-issues of its own is never drawn under its parent: it shows only as the head of its own sub-issues, as in Linear.
  A machine's row and `No machine` have no click and no button.
  A machine holds a card only as of the card's last hand-off, so a card stays under a machine whose agent has stopped until it is released, picked up or taken.
- **A slice in a stack says how its stack stands**, under its title in Linear, whether it is running or not, from the `stack` that `task ls --json` gives it (see [Seeing a space's cards](../seeing-a-spaces-cards.md) and [Tasks: stacking slices](../../../guide/tasks/stacking-slices.md)).
  The line is made of what holds of these, with `·` between them:

  | It says | When |
  |---|---|
  | `built on LAB-9` | The slice was started on LAB-9's branch, and LAB-9 has not merged. |
  | `in a stack on GitHub` | Its pull request is in a stack on GitHub with the one below it. |
  | `not in a stack on GitHub` | GitHub would not stack its pull request, as where stacks are not turned on for the repo, so it goes into the slice below's branch as it is. |
  | `a change on its way up` | A change pushed to the branch of a slice a repo of the slice sits on, the slice below's or one further down's, that slice's merge, or the first change of a slice below in a repo the slice started on the default branch, has not reached the slice's branch yet, which ocnus's watch brings there once its agent is not at work. |
  | `can be merged now` | Its pull request is the lowest open one of its stack, as ocnus's watch last saw it, waits on you to merge it and goes into the default branch, and the line is green. |

  So a stack shows from its parent's rows: the slice at the bottom, which is built on no slice, says it can be merged now once its pull request is open and waits on you, and each slice above it says which slice it is built on.
  A card in no stack has no such line, nor has a slice of which none of these holds, such as the slice at the bottom before its pull request opens.
- **Start runs `ocnus task new <space> <card>`**, as Start does in the Cards panel: one card starts at a time, the button reads Starting… until the command is done, and if it fails, a notification shows what it said.
  Once the card's tab is open, its row is a running one.
  A card with the `quick` label of the `Flow` group in Linear takes the quick path then, as `task new --quick` gives it, so the label you put on the card when you make it or groom it picks its path (see [Tasks: quick cards](../../../guide/tasks/quick-cards.md#the-quick-label)).
- **Pick up runs `ocnus task pickup <space> <card>`**, which holds the card on this machine, adds its hand-offs to this machine's and opens its tab with a fresh agent (see [Tasks: `task handover` and `task pickup`](../../../guide/tasks/task-handover.md)).
  One card is picked up at a time: the button reads Picking up… until the command is done, and the other rows' Pick up and Take wait.
  If it fails, a notification shows what it said.
  Once the card's tab is open, its row is a running one.
- **Take asks before it takes a card from the machine that holds it**, as from a machine that is lost: a click turns it into `Take from <machine>?`, with an amber border, and only a second click within 5 seconds runs `ocnus task pickup <space> <card> --take`, and reads Taking… until it is done.
  Without the second click, it reads Take again.
  A long machine name is cut short in the button, and its tooltip has it whole.
- **A row says when its card's agent can't be read**, in either view: a program in its tab reports no status, so that ocnus cannot tell what the agent is doing, while its step is under way or it waits on your answer.
  The line under its title then starts with the agent's label from `task log`, which says what you can do, such as `agent can't be read: answer it in its tab, or end what runs there so ocnus can resume it with your answer` (see [Hand-offs: stuck and stopped agents](../hand-offs/stuck-agents.md)), before the out of date mark, the note naming the card it is built on and the line about its parent.
  The row is Stuck, but has no Close, since ocnus cannot tell whether what runs there is safe to end.
- **A row says when its card's agent is out of date**, in either view: its agent is in its tab and started before its phase's profile last changed, as after an `ocnus update` that changed what the profile gives an agent.
  The line under its title then starts with `out of date: ocnus task restart <space> <card>`, the command that starts the card's session afresh on the profile as it is now (see [Tasks: `task restart`](../../../guide/tasks/task-restart.md)), before the note naming the card it is built on and the line about its parent.
  An update that leaves the profile as it was marks no row, and the mark goes once a fresh session starts, or the session is continued, on the profile as it is now, as `task log` tells it (see [Tasks: `task log`](../../../guide/tasks/task-log.md)).
  A card that `task restart` would refuse, such as one that has merged with its agent still in its tab, is not marked.
- **A card on the fast track has a `fast track` mark after its title**, in Agents, Linear and Machines, a parent's row too.
  The fast track is this machine's list of cards whose test runs skip the queue, which `ocnus tests fast <card> on` puts a card on (see [Setting up a machine: test runs](../../../guide/setting-up/test-runs.md)).
  The mark's tooltip says what it does for the card, that a test run in its task that names areas skips the queue, and names the command that takes the card off it, as `ocnus tests fast LAB-548 off`.
  The list is this machine's, so a card another machine holds has the mark when it is on this machine's list, and its tooltip says the mark does not tell whether that machine has the card on its own fast track.
  While test runs share the processors, the fast track changes nothing, so the mark is dimmed, and its tooltip says so until `ocnus tests queue`.
  A card not on the fast track has no mark, and no row has one when the list can't be read, as from an `ocnus` too old to give it.
  The mark comes or goes within 5 seconds of `ocnus tests fast <card> on` or `off`.
- **A row with no button is not one to start here**: a card that is approved or further on never has Start, and a parent's row has none.
  Starting again a card whose agent has stopped is for its tab, or for `task build --continue` (see [Tasks: `task start`](../../../guide/tasks/task-start.md#the-tab-and-the-agent)).
- **Close puts away a session with nothing left to do**, from the card's row in Agents.
  A card has Close while it is running and is Stuck, or while its agent's turn has ended, as when it waits on your answer or your approval, or on you to merge its pull requests.
  A parked card has no Close, since no agent runs to put away.
  That holds in its write-up phase, at research and in its build phase alike.
  A row that is not Stuck has no Close while its agent is working or blocked on a prompt in its tab, nor has any row in Linear.
  Close runs `ocnus task close <space> <card> --detach` (see [Tasks: `task close`](../../../guide/tasks/task-close.md)): it ends the agent's Claude session with `/exit`, so that the Claude app archives it, then closes the tab of the phase the card is in, its write-up tab or, once the work has started, its task's tab, and the row leaves Agents, unless the card is then parked.
  A card that waits on your answer, your approval or your merge is parked once its tab has closed, while ocnus can continue the session Close put away, so its row stays in Agents with its word, and without Close, and a click on it resumes that session.
  Nothing else changes: the card stays where it is in Linear and in `task log`, a researched card's research task stays as it was, and so does the task of a card in its build phase, with its folder, its worktrees and its branch, for `task finish` or for you.
  It never ends an agent whose turn goes on: when its turn goes on as you press Close, herdr-core waits for the turn to end, and the button reads Closing…, with no click, until the tab has closed.
  One card closes at a time, and the other rows' Close waits until it is done.
  When ocnus cannot put the session away, as when a program in the tab reports no status, a notification shows what ocnus said, and the row and its tab stay.
  When a close that herdr-core waited on ends with the session still open, Close runs once more, so that what stopped it shows in a notification.
  A click on Close is the button's alone, so it does not open the card's agent too.
- **A click on a running card's row opens its agent**, in either view, a parent's row too: it sets Herdr's shared value `ocnus.open` to `{"space": "<space>", "card": "<card>"}`, which every mod can read.
  The opened agent shows that card on the right side of `vibe` (see [The opened agent](needs-you.md#the-opened-agent)), and the row is marked for as long as the value names it.
  A row of a card that is neither running nor parked has no click.
- **A click on a parked card's row resumes it, then opens its agent**, in either view, a parent's row too.
  It runs `ocnus task resume <space> <card>`, which opens the card's tab again and continues its agent's Claude Code session there (see [Tasks: `task resume`](../../../guide/tasks/task-resume.md)), and once that is done, sets `ocnus.open` as a click on a running card's row does.
  One card resumes at a time.
  When ocnus cannot resume the card, as when Claude Code no longer keeps its session's transcript, a notification shows what ocnus said, and nothing opens.
  Once its tab is open, the card is running again.
- **It updates on its own** while Herdr's window is visible, with no click or restart.
  It looks at Herdr's tabs in the space every 2 seconds, and reads `task log` again as soon as a tab opens, closes or is renamed, or one of its terminals reports another status, and every 6 seconds: an agent's change of state shows within 5 seconds, and a card's move to another step within 10, as in the Step counts section.
  It reads `ocnus tests fast --json` every 2 seconds too, as the Test runs section reads `tests ls`, so a card's `fast track` mark comes or goes within 5 seconds.
  It reads the cards of `task ls` again about once a minute, so a change in Linear, such as a new card, a merge or a blocker that is done, shows within about a minute, and at once when another space is shown.
- **One line stands in place of the rows** when the space that is showing is not an ocnus space, when the `ocnus` on the machine is too old to say which cards are running, when `task log` fails, in which case it is what `ocnus` said, with no card running, in Agents, and with no open card, in Linear and in Machines.
  When the cards cannot be read from Linear, Linear and Machines say why in the words of `task ls`, such as no Linear key saved or Linear out of reach, and Agents still lists the running cards, each with its ID, its bar, its status and its time.
  Linear and Machines then show no number on the toggle.
- **It works nothing out itself.**
  The space comes from `ocnus space ls --json`, the cards, with their parents, places, blockers, stacks and holders, and this machine's name, from `ocnus task ls <space> --json`, and where each card stands, whether it is running or parked, its status, its colour and its place in the order of need, with its time and its tokens, from `ocnus task log <space> --json` (see [Hand-offs](../hand-offs/stuck-agents.md)), joined by card ID.
  The cards on the fast track, and whether test runs share, come from `ocnus tests fast --json`.
  The card each card is built on comes from `task log` too, as its `below`: the card list draws a stack in Agents, and the note on a card whose slice below is not in Agents, from that alone, and runs no other command for it.
  Whether a row has Close, and whether a close waits for its card, come from `task log` too, which reads them from herdr-core each time, as it reads the tabs.
  When `ocnus` is not on Herdr's `PATH`, it runs the copy the mod is linked from.

## On the Dashboard

While the Dashboard shows, the card list has every space's cards, each space's under a line with its name, drawn as that space's own list draws them (see [The Dashboard](../the-dashboard.md)).

- **Its reads are every space's**: `ocnus task ls --all --json` for the cards and `ocnus task log --all --json` for where each stands, as often as it reads one space's.
  It reads `task log` again as soon as a tab opens, closes or changes in any space, so an agent's change of state shows within 5 seconds, and a card's move to another step within 10.
- **Agents has the cards running or parked in each space**, in order of need within the space, and leaves out a space with none.
  When no card runs or is parked in any space, one line says so.
- **Linear has every space's open cards**, each space's under its parents as in its own list, or, for a space whose cards could not be listed, why, in the words of `task ls`, such as a space with no Linear team, and every other space's part shows.
- **Machines has every space's open cards in one list**, under the machine that holds each, so that a machine's cards from every space come together under its one row.
  Each card's row starts with its space's name, before its ID, and its Start, Pick up and Take act in that space.
  A parent's row starts with its space's name too, and a click on it acts in that space.
  Parents and their sub-issues show as in one space's Machines, and a sub-issue is drawn under its parent only when that parent is the card of that ID in the sub-issue's own space.
  `No machine`'s count is of the cards no machine holds in every space whose cards were listed.
  The cards of one machine come the highest number first, a team's after those of a team whose key sorts after it, and two cards of one ID in the order of their spaces.
  A space whose cards could not be listed has a line above the machines' rows, with its name and why, in the words of `task ls`, which a search leaves out.
- **A card on the fast track has its mark in every space**, since the list is this machine's, whatever space a card is in.
- **The search narrows every space's cards**, as it narrows one space's, and leaves out a space with no card that matches, as it does a space whose cards could not be listed.
- **The toggle's numbers for Agents and Linear are every space's added up**.
  Machines counts the machines that hold an open card in any space, each machine once, however many spaces it holds cards in.
- **Start, Pick up, Take and Close act in the card's own space**, and the Dashboard stays.
  Start runs `ocnus task new <space> <card> --no-focus`, which opens the card's tab in its space without Herdr showing it.
  Pick up and Take run `ocnus task pickup <space> <card> --no-focus` the same way, Take with `--take` too.
  A click on a parked card's row runs `ocnus task resume <space> <card> --no-focus` the same way, before its space shows.
- **A click on a running or parked card's row shows the card's space**, with its agent opened, as the same click opens it there (see [Opening an agent from it](../the-dashboard.md#opening-an-agent-from-it)).
  It sets the card as the one whose agent is open, then shows its space as a click on that space in the Ocnus spaces panel does, with `ocnus space open` first for a space that is not open in Herdr.
  So does a click on the row of a parent card that is running or parked.
  No row is marked as the open one on the Dashboard, and no other click leaves it.
- **It tells the Dashboard by its folder**, the one `ocnus space ls --json` gives under the key `dashboard`, as it tells a space by the space's folder.
