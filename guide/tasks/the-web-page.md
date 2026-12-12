# Tasks: the web page

To see and answer the questions that wait on you, and follow, start, resume and close every space's cards, from your phone, or any other device on your tailnet, away from the Mac that runs Herdr, serve the web page from the Mac:

```sh
ocnus web
```

```
Serving the questions that wait on you at https://mac.example.ts.net/, for the devices on your tailnet, from 127.0.0.1:4317. Ctrl-C stops it.
```

Open that address on the phone.
To open it from the phone's home screen, as an app of its own, add it there, as [Tasks: the web page on the home screen](the-web-page-on-the-home-screen.md) says.
The page names the machine that serves it, by the name `ocnus install` gave it, such as `john-mm-m4`, in the bar at its top, above every view alike.
Its title starts with that name too, as in `john-mm-m4 · ocnus`, so pages from two machines open in one browser show different names in their tabs.
The page opens on a main pane that shows the questions that wait on you, and nothing else: the cards, the board, the machine's CPU and memory and its test runs are each a tap away in the sidebar (see [The sidebar](#the-sidebar)).
It lists the questions that wait on you in every space, the ones `ocnus task asks --all` lists (see [Tasks: `task asks`](task-asks.md)), in one list, most urgent first, as [the Needs you mod](../../herdr/guide/mods/needs-you.md) orders them: every question but the merges, oldest first, then the merges, oldest first.
With other machines on your tailnet serving their own page, the list holds their questions too, each named by its machine (see [More than one machine](#more-than-one-machine)).
Each shows its space, its card's ID and title, its kind, the step its agent is at, how long it has waited, its text, the summary its agent recorded with it, when there is one, and what answers it.
After how long it has waited, each says where its card's agent is, as `task asks` says it: `parked: an answer resumes it` when the card is parked, with no agent until you answer, `agent in its tab` when its agent waits there for the answer, and `agent not running` when neither holds.
The question ocnus's watch asks, which no agent takes, says none of them.
A space whose questions could not be listed shows what ocnus said for it.
The page reads the questions again every 5 seconds, and at once when it shows again, as when the phone is woken, so a question asked or answered anywhere, or its card's being parked or resumed, shows within 10 seconds, with no reload.
It reads the cards' titles every minute.

## The sidebar

The sidebar has an entry for each view the main pane shows, the one it shows marked:

- **Needs you:** the questions that wait on you, with how many there are, which the page opens on.
- **The sessions:** every card with an agent running or parked, on every machine the page reads, under a heading for each machine (see [The sessions](#the-sessions)).
- **Cards:** every space's open cards, as a list or a board (see [The cards](#the-cards) and [The board](#the-board)).
- **The machine's name:** the machine's CPU and memory and its test runs (see [The machine's CPU and memory](#the-machines-cpu-and-memory) and [The test runs](#the-test-runs)).

A tap on an entry shows its view in the main pane alone, at an address of its own, `#cards` or `#machine`, so the browser's back goes back to the view that showed before, and the address opens the view again.
Needs you goes back to the questions, past each view opened since.
A tap on a card, in the cards or on the board, opens its view in the main pane too (see [A card's view](#a-cards-view)).
Each view keeps up while another shows, so it shows as it is as soon as you open it.

In a window 1024 pixels wide or wider, as on a laptop, the sidebar always shows on the left, beside the main pane.
Each scrolls on its own, so scrolling a long list of cards leaves the sidebar where it is.
Below that, as on a phone, the sidebar is a drawer, hidden until you open it with the menu button, ☰, at the left of the bar at the top.
It slides in from the left over the page, which dims behind it, and a tap outside it, or on one of its entries, closes it.
A swipe right that starts just in from the left edge of the screen opens it too, and a swipe left closes it, as a chat app's drawer does.
The swipe from the very edge is still the browser's own, which goes back, as in Safari on an iPhone, and a swipe that starts on the board or in an agent's terminal still scrolls them sideways.
Resizing the window across 1024 pixels switches between the two layouts with no reload, closes the drawer, and keeps the view that shows, at its address.

### The sessions

The sessions are every card with an agent running or parked, on every machine the page reads, under a heading for each machine, this machine's first and the others by name.
Before this machine's name is read, its heading says This machine.
Each machine's sessions come in the card list's order of need, the most urgent first, then by ID, whatever their space.
Each shows the card's ID, its title and, in small type, its space, after an icon for where it stands:

| Icon | State | When |
|---|---|---|
| `!`, red | Stuck | Its agent is stuck, or its step failed. |
| `?`, amber | Waiting on you | It asks you something, or its pull requests wait on you to merge them, with its agent in its tab. |
| `‖`, grey | Parked | It waits on your answer with no agent running, until the answer resumes it. |
| `●`, blue | Working | Its agent is working, or it waits on something that is not you, such as its checks. |

Hovering over the icon names the state and the card's word in the card list, as in "Waiting on you: Merge?", and a screen reader reads the same.
With no session on any machine, the sidebar says so.
The sessions keep up as the cards do, at each read of where they stand, every 5 seconds, with no reload.
A tap on a session opens its card's view in the main pane, as a tap on a card does, at the card's own address, and on a phone it closes the drawer.
The session of the card whose view is open is marked.

## The machine's CPU and memory

In the machine's view, above its test runs, the page shows how that machine's CPU and memory are doing, in the figures [the CPU section](../../herdr/guide/mods/cpu.md) and [the Memory section](../../herdr/guide/mods/memory.md) show in Herdr, such as `CPU 23%  MEM 9.4 / 16 GB  claude 3.3  swap 0`.
`CPU` is the share of the CPU in use, and `MEM` the memory in use out of the Mac's total, in GB, coloured by macOS's memory pressure as Herdr colours it: green for normal, yellow for warning and red for critical.
`claude` is what the `claude` processes hold, and `swap` the swap in use, both in GB.
They are worked out as Herdr's CPU and Memory sections work them out, with the same code: the page's server runs the macOS tools the two mods run, works the readings out with the mods' own `reading.js`, and the page writes them with the same two files.
They are figures alone, with no history, and the page does not show the warning the Memory section gives while `fseventsd` holds too much memory.
On a phone held upright they wrap onto another line between figures, never inside one, so each shows whole without scrolling sideways.
The page reads them again every 5 seconds, with the test runs, and at once when it shows again.
When the CPU or the memory cannot be read, its place says so, and why, and the other figures, the test runs and the rest of the page show as before.
A server that `ocnus web start` began before the `ocnus update` that brought these figures serves the new page but not the code that writes them, so the strip says the CPU and the memory could not be read, and to restart `ocnus web`, and the rest of the page works as before.
They are the readings of the machine that serves the page alone, and they need macOS: on another machine, each says it could not be read.

## The test runs

In the machine's view, under its CPU and memory, one line gives the test runs of ocnus's own tests going on that machine, as [`ocnus tests ls`](../setting-up/test-runs.md) lists them, and whether `ocnus tests` is set to share or queue, such as `Tests: 1 going, 2 waiting · queue`.
A run that waits for its turn counts as waiting, and any other run as going, whether it has its turn, shares the processors, runs on `OCNUS_TEST_JOBS` or is on the fast track.
With no run going, the line says so, as in `No test runs going · share`.
A tap on the line opens a row for each run, in the order the runs started, as [the Test runs section](../../herdr/guide/mods/test-runs.md) shows them in Herdr: its card or folder, what it is doing, such as `its turn`, `waiting` or `sharing`, with its mark, such as `old mode`, how long ago it started, its wait for a turn included, and the processors it holds.
A second tap folds the rows away.
The page reads the line again every 5 seconds, as it reads the questions, and at once when it shows again, so a run that starts or ends shows or goes at the next read, and rows that were opened stay open.
When the test runs cannot be read, the line says so, and why, and the rest of the page works as before.
It shows the test runs of the machine that serves the page alone, whose name is in the bar at the top and on its entry in the sidebar, and names no machine of its own.

## Answering a question

A tap answers a question as [`task answer`](task-answer.md) does, and as the Needs you mod does with a click, with nothing typed in the agent's tab.

- **An approval's options are buttons,** each with a capital, such as Approve and Change plan, the first standing out.
- **A permission prompt's allow and refuse are buttons,** Yes and No.
- **An agent's own options are numbered rows,** in its order.
  An own last option that reads Something else has no row: the box below takes its place.
- **A question that takes your own words has a box for them,** with Send under it, as every question but a permission prompt does.
  What you type goes to the agent as one answer, line breaks and all, in place of an option.
  It is kept while the page reads the questions again, until it is sent.
- **A merge has a Merge button, and a permission prompt that offers allow from now on an Allow from now on button, after Yes and No.**
  Both are hard to take back, so neither sends anything: each opens a confirm in place of the question's buttons, rows and box, which names what it covers.
  A merge's confirm lists each of its open pull requests by its repo and number, such as `acme/api#7`, each a link to the pull request.
  Allow from now on's lists each rule it would add, as [`task asks`](task-asks.md) gives them, such as `Bash(npm test:*)`.
  Confirm sends the answer, and Cancel puts the buttons back and sends nothing.
  The confirm stays open while the page reads the questions again, and shows what they cover as ocnus last listed it.
  A merge has its other options as text and its box, so you can still ask for a change in your own words.
- **A merge or an allow from now on that ocnus names nothing for has no button.**
  With no pull request to name, or no rule, as for a prompt asked before ocnus kept them, there is nothing to confirm, so the question says to answer it at the Mac, in Herdr or with `task answer`.

From the tap, the question shows the choice as sending, in place of its buttons, rows and box, and takes no second answer.
Once `task answer` exits zero, which is once ocnus says the agent, the prompt's hook or ocnus's own record took the answer, it shows `✓ Sent:` and the choice until ocnus no longer lists the question.
When ocnus refuses the answer or cannot deliver it, as for a question answered already in the tab or with Herdr not running, the question shows what ocnus said, with its buttons, rows and box back, so you can answer it again.
So does a server out of reach, and a `task answer` that has not ended after 2 minutes, which may have answered all the same.
Each question has its own state, so one being sent holds no other, and the page reads the questions again as soon as an answer has ended.

The address serves the page only while `ocnus web` runs, until you stop it with Ctrl-C.

## Serving it in the background

`ocnus web start` serves the page as `ocnus web` does, but in the background, so you need no terminal left open:

```
Serving the questions that wait on you at https://mac.example.ts.net/, for the devices on your tailnet, from 127.0.0.1:4317, in the background, with its output in /Users/you/.config/ocnus/web.log. ocnus web stop stops it.
```

It returns once the page serves, and prints its address.
The page then keeps serving with no terminal held, after you close the terminal or quit Herdr too, until `ocnus web stop` or the Mac restarts.
It does not start again by itself when the Mac starts: run `ocnus web start` again then, or have it start at each login with `ocnus web login on`, as [Tasks: the web page at login](the-web-page-at-login.md) says.
What it would have printed in a terminal goes to `~/.config/ocnus/web.log`, which each `ocnus web start` begins anew.

When the page cannot serve, as with no name for the machine, Tailscale not running or a serve already on port 443, it says why, with what Tailscale said, and exits non-zero.
While a page is serving, however it was started, it starts no second page: it says that the page is serving and at what address, and exits 0.

In Herdr, [the Web section](../../herdr/guide/mods/web.md), right above Step counts in the sidebar, shows whether the page is serving, and at what address, and starts it, stops it, opens it and copies its link, with `ocnus web start`, `ocnus web status` and `ocnus web stop`.

## Seeing whether it serves, and stopping it

From any terminal on the Mac, `ocnus web status` says whether `ocnus web` is serving the page, and at what address and port, and on a second line whether the page starts at login:

```
ocnus web is serving the page at https://mac.example.ts.net/, from 127.0.0.1:4317. To stop it, run: ocnus web stop
The page does not start at login. To have it start at each login, run: ocnus web login on
```

With `--json`, it says the same as `{"serving":true,"url":"https://mac.example.ts.net/","port":4317,"login":false}`, or `{"serving":false,"url":null,"port":null,"login":false}` when the page is not serving.
It exits 0 either way.

`ocnus web stop` stops the page from any terminal, as Ctrl-C in the terminal it runs in would, so you need not find that terminal.
It waits for the page to stop, up to 10 seconds, then says `Stopped:` and the address, as `ocnus web` says in its own terminal.
With no page serving, it says so and changes nothing.

Only one page serves at a time on a Mac.
While one is serving, a second `ocnus web` starts no second page: it says that the page is serving, at what address, and to run `ocnus web stop` first, and exits non-zero.

## More than one machine

Two machines on one tailnet can each run `ocnus web` at once.
Each prints its own address, at its own name on the tailnet, and both pages open at once, each naming its own machine.
Each machine's server answers to that machine's name alone, so neither takes over the other's address, and stopping `ocnus web` on one leaves the other's page served.

Whichever machine's page you open, its list of questions holds every machine's: its own, and those of each other machine whose ocnus page serves on your tailnet.
They come in one list, most urgent first, on a phone and in the wide layout alike, and once there is more than one machine, each question names its machine before its space.
The page reads each machine's questions every 5 seconds, as it reads its own, so a question asked or answered on another machine shows within 10 seconds, with no reload.
Another machine's question is answered as the page's own are, with its buttons, rows and box, and the answer runs on that machine, which holds the card (see [Answering, starting, resuming and closing another machine's card](#answering-starting-resuming-and-closing-another-machines-card)).
A space on another machine whose questions could not be listed shows what that machine's ocnus said, with the machine's name.

Each machine's questions are the ones its own hand-offs hold, and each machine leaves out the questions of a card that another machine holds, by its own read of Linear, so a card's question shows once, from the machine that holds the card.

A machine found on the tailnet whose questions and cards the page cannot read has a line at the top of the list and at the top of the cards, by name, in place of its questions and its cards:

- **A machine out of reach,** whose page is not serving, or whose page could not be reached when it was read, says it is out of reach, and why.
  Its questions and its cards show again within a minute of its page serving again, with no reload.
- **A machine whose ocnus is too old to share its questions and cards** says to update ocnus on that machine and restart its `ocnus web`, since `ocnus update` leaves a server that is running as it was.
  A machine whose ocnus shares its questions but not where its cards stand, as one from before the cards were shared, is one of these.
  So does this machine's page when the other machine's ocnus shares them in a newer way, saying to update ocnus on this machine and restart its `ocnus web`.
- **Every machine serving, while this page's own server was started before `ocnus update`,** says to restart `ocnus web` on this machine.
  That server serves the new page from disk, but passes on no read to another machine, or not every read the page makes, so the page reads no other machine's questions or cards until it is restarted.
  While it does, the page asks its server again how it shares each time it reads the other machines, every 30 seconds and as it shows again, so once `ocnus web` is restarted, their questions and cards show within 30 seconds, with no reload.
  It asks so too while another machine's line says to update ocnus on this machine, so once that is done and `ocnus web` restarted, the page finds it within 30 seconds.
  The page takes another machine's questions and cards only from an answer its server marks as passed on to that machine, so a server that stops passing them on while the page is open, as when `ocnus web` restarts onto an older ocnus, gives this line at once, never this machine's questions twice.
  The mark gives how the server shares too, so a server that `ocnus web` restarts onto under the open page that shares in a newer way gives the line below at its next answer.
  When the page is the older one, each says to reload the page, as one left open while its server was updated and restarted needs, or to restart `ocnus web` on this machine if that does not do, as when ocnus was updated to an older one under a server still running.
- **A machine whose questions or cards could not be read for another reason** says what was said, and keeps the questions and cards read last.
  A read that failed with no mark, as one the tailnet's proxy answers while `ocnus web` restarts, is one of these.

The rest of the page works as before while any of them is so.
The strip under the machine's name, with its CPU, memory and test runs, shows the page's own machine alone.

The cards hold every machine's too, from the same machines: under each space's name, the open cards of the page's own machine and of each other machine it reads, in one list, and once there is more than one machine, each row names the machine that holds its card before its ID.
The page reads where each machine's cards stand every 5 seconds, as it reads its own, so a card that moves to another step on another machine shows within 10 seconds, with no reload.
Each machine's running and parked cards are the ones its own hand-offs hold.
Each machine leaves out each card that another machine holds in Linear, or has released there and it has not picked up, as `task ls` gives each card's `holder` (see [Tasks: `task handover` and `task pickup`](task-handover.md)), so a card shows once, from the machine that holds it, with where it stands there.
A card that a machine the page does not read holds, such as one out of reach, has no row, not even among the open cards that wait to start, and its question, if it has one on this machine, is not listed or counted.
An open card that no machine holds, such as one in Backlog that no machine has written up, shows once, named by no machine.
It has a Start whichever machines list it, which asks which of them to start it on (see [Starting, resuming and closing a card](#starting-resuming-and-closing-a-card)).
Another machine's row has the Start, Resume or Close the card list would give it there, and each runs on that machine.
A tap on another machine's row opens the card's full view as that machine has it, read from that machine, as [A card's view](#a-cards-view) says.
A tap on a card no machine holds that only other machines list opens a view that says which machines list it, and nothing more.
That view reads nothing of the card on the page's own machine, so a tap on it runs no ocnus for it there.
A space on another machine whose hand-offs or cards could not be read shows what that machine's ocnus said, with the machine's name.
Until the page has read which machine holds each card, which takes a read of Linear, it leaves nothing out.
On a machine with no name, no card is another machine's, as ocnus there asks Linear nothing of who holds a card.

Beside the machine's name, at the top of the page, there is a button for each other machine whose ocnus page has been found on your tailnet, named as `ocnus install` named that machine, in order of name.
A tap on one opens that machine's page, at its address on the tailnet, in the same browser tab, so you go from one machine's page to another's without typing a link.
The machine that serves the page has no button of its own.

Nothing is set up for it.
The page's server runs `ocnus web machines`, which asks each device that Tailscale gives as online for an ocnus page, and finds every machine on the tailnet that runs `ocnus web`.
A device that serves no ocnus page, such as a phone or a Mac without ocnus, gets no button.
The page reads the machines again every 30 seconds, and at once when it shows again, so a page that starts or stops serving on another machine shows within a minute, with no reload.

A machine found before keeps its button while its page is not serving, or while it is offline, with its name dimmed and `not serving` under it, and a tap on it opens nothing.
Its button turns back to normal once its page serves again.
The machines found are remembered in `~/.config/ocnus/web-machines.json`, so a machine found before still has its button after `ocnus web` restarts.
A machine that is gone for good keeps its dimmed button, since nothing forgets it yet.

With no other machine ever found, or when Tailscale cannot be read, the top of the page shows the machine's name alone, with no buttons, and the rest of the page works as before.

## The cards

Cards, in the sidebar, lists every space's open cards in the main pane, under each space's name, as [the card list](../../herdr/guide/mods/card-list.md) shows them in Herdr.
With other machines on your tailnet serving their own page, it lists their cards too, each named by the machine that holds it (see [More than one machine](#more-than-one-machine)).
The cards that are running or parked come first, in the order of the card list's Agents: the ones that need you first, and a card built on another such card under it, a little further in.
Then come the space's other open cards, the ones `ocnus task ls --all` lists (see [Tasks: `task ls`](task-ls.md)), the highest ID first.
Each shows its ID and title, the step it stands on, its status in its colour, and how long it has been so, as `ocnus task log --all` gives them (see [Tasks: `task log`](task-log.md)).
A card the log has no status for shows its status in Linear instead, such as Todo.
A card that waits on you, on a question or on its pull requests, says after its status where its agent is: `parked`, with no agent until you answer, `agent in its tab`, to take the answer there, or `no agent`, when its agent is not running and the card is not parked.
It takes that from its question, as the list of questions says it, since the log says only whether its tab is open, which it is when the tab holds its own shell alone.
Until the questions are read, it says only what the log can tell: `parked`, `no agent` while its tab is closed, and `agent in its tab` while its agent is blocked there, as on a permission prompt.
A card that waits on the question ocnus's watch asks, which no agent takes, says none of them.
A parent card, one sliced into sub-issues, says that it is a parent and how many of its slices are done, such as `parent · 3 of 6 done`, as `task ls` counts them for each of its open slices.
With no status from the log, that takes the place of its status in Linear, such as In Progress, and with its own agent running or parked, it comes after its step, status and time.
A parent with no open slice left, as when every one is done, shows no count, since `task ls` lists only open cards.
A space whose hand-offs or cards could not be read shows what ocnus said for it, with the rest of what was read.
The page reads where the cards stand every 5 seconds, and at once when it shows again, so a card's move to another step, or its being parked or resumed, shows within 10 seconds, with no reload.
It reads the open cards, with their titles and each parent's count, every minute, so a slice's move to Done shows in its parent's count within 2 minutes.

## The board

Above the cards, List and Board show them as the list above or as a board, with a column for each part of ocnus's flow, and back, with no reload.
In a window 1024 pixels wide or wider, as on a laptop, the page opens on the board.
Below that, as on a phone, it opens on the list.
Until you tap List or Board, the cards follow the window's width as it is resized across 1024 pixels.
Once you tap one, the cards stay that way while the page is open, and a reload forgets it.

The board has six columns, in this order, each with how many cards it holds, and a column with no card still shows:

- **Not started:** a card on no step yet, such as one in Backlog.
- **Write-up:** a card on the research, define, plan, breakdown or quick step.
- **Approved, waiting:** a card on the start step, approved and not started yet, as while another card blocks it.
- **Build:** a card on the refresh step or the build step.
- **Review:** a card on the review step.
- **Pull request:** a card on the pr step.

The step a card stands on is the one its row in the list shows, from `ocnus task log --all`.
Each card on the board shows its ID and title, its space, and its status in its colour, with how long it has been so, as its row does, so the cards that wait on you stand out.
A card in Write-up or Build also shows its own step, such as plan, since each of those columns holds more than one step.
Where its agent is, for a card that waits on you, and how many of its slices are done, for a parent, show as on its row.
The board holds the same cards as the list: with other machines on your tailnet serving their own page, every machine's open cards, each named by the machine that holds it as its row is, and a card no machine holds once (see [More than one machine](#more-than-one-machine)).
A space whose hand-offs or cards could not be read shows what ocnus said for it above the board, under the space's name, and each machine the page does not read has its line there, as above the list.

Above the board there is a pill for each space.
Tap one or more to show only those spaces' cards, and tap a pill again to drop its space.
With no pill picked, the board shows every space's cards.
A space you picked that leaves the page, as when the only machine that has it goes out of reach, counts for nothing until it is back, so with none of the spaces you picked on the page, the board shows every space's cards.
The pills picked last while the page is open, as List and Board do.

The board moves no card: no card can be dragged to another column, since ocnus's flow moves a card from step to step.
Start, Resume and Close show under a card wherever the list offers them, and do what they do from the list, and a tap on a card opens its view, as from the list.
The board keeps up as the list does, so a card whose step changes moves to its new column within 10 seconds, with no reload.

In a window 1440 pixels wide, the board takes the main pane beside the sidebar, with its six columns side by side.
Where its columns do not fit, as on a phone, the board scrolls sideways within itself, and the page does not, so its cards read without zooming.
The board stays where you scrolled it as its cards keep up.

## A card's view

A tap on a card opens its view in the main pane, in place of the cards, on a laptop as on a phone, as a chat app opens a conversation.
It has an address of its own, so the browser's back goes back to the cards, and the address opens the card again.
← Needs you, at its top, goes to the questions, past each view opened since, so they are one tap away.
The questions and the cards keep up while the view shows, and Needs you, in the sidebar, counts a question asked meanwhile.

- **Where it stands:** its space, ID and title, with its step, its status and how long it has been so, which keep up with the list.
  Where its agent is, for a card that waits on you, and how many of its slices are done, for a parent, show as on its row.
- **What its agent's terminal shows:** the screen of the terminal its agent runs in, as text, as [`task screen`](task-screen.md) gives it, with what the agent is doing and how long ago the screen was read.
  The page reads it as the card opens, every 5 seconds while the view is open, and at once when it shows again, so a change in the agent's tab shows within 10 seconds, with no reload.
  A terminal wider than the phone, such as one about 110 columns wide, scrolls sideways within itself, and the page does not.
  The terminal stays where you scrolled it while the view is open, since a read of it, or of anything else, puts in the page again only the part of the view that changed, never the terminal's box.
  So a tap or a selection in a part that did not change is not lost to a read either.
  A card with no agent running in its tab, such as a parked card, shows no terminal, and says its agent is not running.
  Only the Mac's own Tailscale login, or the Mac itself, sees it: on any other device the view shows no terminal, and says why (see [Who can open it](#who-can-open-it)).
- **A box to send its agent a message:** under the terminal, while the view shows one, a box with Send, like a question's box for your own words.
  Send types what is in it into the agent's tab, as if you typed it there, line breaks and all, and presses Enter, as [`task tell`](task-tell.md) does, and the terminal is read again once it has ended.
  The agent takes it as it takes what you type in its tab: as a message from you, queued until its turn ends when it is working.
  The box says it is sending it, then that it was sent, with its text, and empties.
  An agent that hit an error, such as a lost connection, takes it too, since Claude Code leaves its session at its prompt after an API error, so the message starts a new turn.
  When it cannot be typed, as while the agent waits on a prompt or a dialog in its tab, or is not running, nothing is typed, the box says why, and the message stays in it to send again.
  What you type in it is kept for its card until it is sent, and a read of the terminal leaves the box as it is.
  It shows only where the terminal does: not for a card with no agent running in its tab, nor on a device signed in with another login, or a tagged device, which the server refuses a message too.
- **Retry, for an agent that hit an error:** while the terminal says its agent stopped on an error, a Retry button shows by Send.
  A tap on it types `continue` into the agent's tab, as Send would, and leaves what you typed in the box as it is.
  It says it is sending, with Retry and Send taking no tap, then that `continue` was sent, and the terminal read again shows the agent working, when Retry goes.
  When nothing could be typed, as when the agent is no longer running, it says why, and Retry comes back.
  It is offered for every error, though one such as being logged out of Claude needs you at the Mac, and shows only where the terminal does.
- **Its brief:** the task, what has happened so far and what its agent is doing now, as [`task brief`](task-brief.md) gives it, with how long ago it was made.
  The page asks for it as the card opens, which gives the brief ocnus kept, when there is one.
  Refresh makes a new one, a model call that can take a minute, and reads the rest of the view again.
  A card with no brief, such as one no agent has worked on, says why.
- **What its agent did:** each step the card was in, oldest first, with what its agent did there, as [`task events`](task-events.md) lists it, and each hand-off recorded in it, in the order they came.
  A step whose events were not recorded says so.
- **Its text from Linear:** its status, type and parent, its description and its comments, as `ocnus linear read` gives them, with Open, which opens the card in Linear.

A part that could not be read shows what ocnus said, and the rest of the view still shows.

A tap on another machine's row opens the card's view as that machine has it, with that machine's name before its space and ID: where it stands, its brief, what its agent did and its text from Linear, each read from that machine's own server, which the page's server passes the read on to.
Refresh makes a new brief on that machine.
Its address names the machine, as `#card/<machine>/<space>/<card>`, so the address opens the card again, read from that machine, and the browser's back goes back to the cards.
Its terminal, the box that messages its agent and Retry show on that machine's own page alone, which its button at the top of the page goes to, and the view says so in the terminal's place.
The page never reads its terminal, since only the Mac's own login sees it, and a read passed on through this machine would carry this machine's login in place of the device's.
An address that names a machine the page does not read, such as one out of reach, shows ← Needs you, the card's space and ID, and that its view shows on that machine's own page, and reads nothing of the card.
While this machine's `ocnus web` still runs a server started before `ocnus update`, which passes on the questions, the cards and where they stand but not a card's view, each part of the view says to restart `ocnus web` on this machine.

The view of a card another machine holds, opened at an address that names no machine, as from before, shows ← Needs you, its space and ID, and which machine holds it, or has released it, and nothing more.
It reads nothing of the card: not its text, its brief or its agent's terminal.
The view is read as it opens and on Refresh, so Refresh shows what the agent has done since.
A view opened before the page has first read which machine holds each card, as at its address as the page loads, waits to be read until it has: at once when this machine's own cards say this machine holds it, and otherwise once each other machine's cards and where they stand have been read once, or could not be.
A view whose address names another machine waits instead until the page reads that machine, as soon as it has found it on the tailnet.
From then on a view waits for no read, as for a machine that has come to be out of reach, or one the page has come to read anew.
The terminal keeps up by itself.

## Starting, resuming and closing a card

Under a card's row, the page offers what [the card list](../../herdr/guide/mods/card-list.md) offers the card in Herdr, by the same rules:

- **Start, for a card not started yet:** one neither running nor parked, in a status of the type Triage or Backlog in Linear, that no card holds and that `task ls` does not say is approved.
  It runs [`task new`](task-new.md), as the card list's Start does, which opens the card's tab on the Mac with its write-up agent.
  With other machines read, Start for a card no machine holds asks which machine to start it on first, and starts nothing yet: `Start <ID> on:`, with a button for each machine in reach that lists the card, the page's own first, then the others by name, and Cancel, which starts nothing.
  A machine's button starts the card on that machine, in the space that machine lists it under, and from then on the card shows as that machine's.
  With no other machine read, Start starts the card at once on this machine.
- **Resume, for a parked card:** one that waits on you with no agent running.
  It runs [`task resume`](task-resume.md), as a click on a parked card's row does in the card list, which opens the card's tab with its agent's session continued.
- **Close, where the card list's Agents has Close:** a running card whose agent the log says can be put away, such as one stuck or done with its turn.
  It runs [`task close --detach`](task-close.md), as the card list's Close does, which puts the agent's session away at once, or once its turn ends.
  It reads Closing…, and takes no tap, while the log says a close waits for the card.

A start and a resume open the card's tab without Herdr showing it, with `--no-focus`, so the Mac goes on showing what it showed.
Herdr has to be installed on the Mac for any of them, since the card's tab is Herdr's, but its app need not be open.
A start and a resume start herdr-core, which runs the card's tab, when it is not running, as [`task new`](task-new.md) and [`task resume`](task-resume.md) do, and a page started at login has started herdr-core with it (see [Tasks: the web page at login](the-web-page-at-login.md)).

One runs at a time on the page.
From the tap, its button says what it is doing, such as Starting…, and no button takes a tap.
Once it has ended, the page reads where the cards stand again at once, and the button stays so until that read has ended, so it does not come back before the card shows what it did.

The page's server runs one at a time for a card too, for every page that asks, such as the phone's and the Mac's browser: while one runs for the card, another for it is refused.
An answer to the card's question counts as one of them, since answering a parked card resumes its session: while a start, a resume or a close of the card runs, an answer to its question is refused, and while an answer runs, they are.
Just before it runs one, it reads where the card stands, and refuses it where the card list would not offer it, such as a start of a card another page has started since this one last read where the cards stand.
So a second tap, on this page or another, never starts or resumes a card twice.
The server sees only what its pages ask, so a start or a resume from the card list in Herdr, or by ocnus's watch, at the same moment as one from the page is not refused.

When the server or ocnus refuses it or cannot do it, as with Herdr not installed, the row shows what was said, with its button back, so you can try again.
So does a server out of reach.
A command that has not ended in time, 1 minute for a start or a resume and 2 for a close, may still be going: the row says so, and the server refuses another start, resume or close of that card until it has ended.

Each of them runs on the machine that holds the card: on this machine for its own cards, and on another machine for that machine's (see [Answering, starting, resuming and closing another machine's card](#answering-starting-resuming-and-closing-another-machines-card)).
`task new`, `task resume`, `task close --detach` and `task answer` ask Linear which machine holds the card before they do anything, and refuse a card another machine holds, or has taken since, naming that machine, and change nothing on either machine.
So when another machine has taken the card since the page last read it, the page shows what ocnus said, which names that machine.
Once the page has read again that the card is that machine's, the card has no row or question left, and what ocnus said shows in its place: under the space's name for a start, a resume or a close, and above the questions, with the card's space and ID, for an answer.

## Answering, starting, resuming and closing another machine's card

Whichever machine's page you open, an answer to another machine's question, and a start, a resume or a close of another machine's card, runs on that machine, as it would from that machine's own page.
The page sends it to its own server with the machine's name, and that server passes it on to the other machine's server, over the tailnet, which runs `task answer`, `task new`, `task resume` or `task close --detach` there, by the same rules as for its own page.
A start runs on the machine that holds the card, and a resume or a close on the machine whose log has the card's session.
A start of a card no machine holds runs on the machine you pick, in the space that machine lists it under.
What that machine's server answered comes back as it is, so the question or the row shows what was done, or what was said, as for the page's own machine.
Once it has ended, the page reads every machine's questions, or every machine's cards and where they stand, again at once, and a start, a resume or a close keeps its button saying what it is doing until that machine's cards have been read again.

- **A card another machine has taken since the page last read it is refused.**
  The machine that runs it asks Linear first, as it does for its own page, so `task answer`, `task new`, `task resume` or `task close --detach` refuses the card, naming the machine that holds it now, and changes nothing on either machine.
  The question or the row shows what it said.
- **A machine that has gone out of reach since is told nothing.**
  When the page's server cannot connect to it within 3 seconds, the question or the row says that the machine is out of reach and that nothing was sent, with its buttons back.
  A machine that connected but has not answered in time, 10 seconds after its own limit, may have done it all the same, and the question or the row says so.
  Once the page reads that machine again and finds it out of reach, its questions and cards give way to its line at the top, as for any machine out of reach.
- **A message to another machine's agent, Retry included, and its terminal, stay on that machine's own page,** since they answer that Mac's own login alone (see [Who can open it](#who-can-open-it)).

## What it needs

- [Tailscale](https://tailscale.com/download) on the Mac, running and signed in, with MagicDNS and HTTPS turned on for the tailnet, and on each device that opens the page.
- Node 16 or later, which runs the page's server, as it runs ocnus's install.
- A name for the machine, which `ocnus install` gives it in a terminal (see [Setting up a machine](../setting-up/install.md)).

On a machine `ocnus install` gave no name, `ocnus web` says to run `ocnus install` in a terminal to name it, serves nothing and exits non-zero, before it asks Tailscale anything.
When Tailscale is not installed, not running or not signed in, `ocnus web` says which, serves nothing and exits non-zero.
It finds Tailscale as `tailscale` on your `PATH`, or else as the macOS app's own command, `/Applications/Tailscale.app/Contents/MacOS/Tailscale`, or where `OCNUS_TAILSCALE_APP` says it is.
No other command needs Tailscale.

## Who can open it

The tailnet is the gate: the page has no login of its own, so any device your tailnet lets reach the Mac can open it.
Only an agent's terminal, and a message to its agent, have a gate of their own: the Mac's own login.

- **The Mac's local network cannot.**
  The page's server listens on 127.0.0.1 alone, so another machine on the Mac's network cannot open the page at the Mac's own address.
- **The tailnet can, through `tailscale serve`.**
  It puts the server at `https://<the Mac's name on the tailnet>/`, which only devices on the tailnet reach.
- **Another site cannot have the server run anything.**
  A site open in a browser on a device of the tailnet can send it requests, but each request the page makes carries a header of its own, which another site's page cannot send, and the server answers no request without it and runs nothing for one.
  A request has to name the server, by the Mac's name on the tailnet or as 127.0.0.1 or localhost at its port, so a site whose own name is made to lead to 127.0.0.1 is refused too.
  An answer, a message, a start, a resume or a close has to come as JSON, which no form of another site can send, and from the page's own address, as the `Origin` a browser sends with it says, so no other site can answer a question, send an agent a message, or start, resume or close a card, through the address.
- **Only the Mac's own login, or the Mac itself, sees an agent's terminal.**
  A terminal can show what the rest of the page does not, such as a file's contents or a command's output.
  So the server gives `/api/screen` only to a request that `tailscale serve` passed on from a device signed in to the tailnet with the login the Mac is signed in to Tailscale with, which serve names in the `Tailscale-User-Login` header, or to one made on the Mac itself, to 127.0.0.1 or localhost at its port.
  Serve drops any copy of that header a device sends, sends none for a tagged device, and sets `X-Forwarded-For` on every request it passes on, so a request that came through it is never taken for one made on the Mac, whatever `Host` it names.
  A device signed in with another login, or a tagged device, sees the card's view with no terminal, and the view says why, and so does every device but the Mac when Tailscale gave `ocnus web` no login for the Mac.
- **Only the Mac's own login, or the Mac itself, sends an agent a message.**
  A message can make an agent do anything it is allowed to.
  So the server takes `/api/tell` only from the requests it gives `/api/screen` to, and refuses any other with 403 and why, having typed nothing.
  A device signed in with another login, or a tagged device, sees no box to send one.
  Answers, starts, resumes and closes keep the tailnet's gate alone.
- **Another machine's questions and cards come through the page's own server.**
  The page asks its own server for another machine's questions, its cards and where they stand, and that server asks the other machine's server for them, over the tailnet, with the page's header, and passes on what it answered.
  It asks only a machine that `ocnus web machines` has found, at the address it was found at, and never an address a request names, so the page cannot be made to send a request anywhere else.
  It passes on a read of the questions, of the cards and of the log, and an answer, a start, a resume or a close.
  It passes on an answer, a start, a resume or a close only once it has checked it as it checks its own: the page's header, the page's own `Origin`, JSON, no more than 64 KB, and its fields.
  So another site cannot answer a question, or start, resume or close a card, on any machine.
  A machine that `ocnus web machines` has not found is sent nothing, and the request is refused with why.
  A request passed on carries the name of the machine that passed it on, and a server that gets one naming yet another machine refuses it, so a request is passed on once at most.
  It never passes on a read of an agent's terminal, nor a message to an agent: those answer the Mac's own login alone, and a request passed on would come from the Mac that passes it, in place of the device you hold.
  It refuses a message that names another machine, so nothing is typed on either machine.

## In detail

- **`ocnus web [--port <port>]`** serves the page until Ctrl-C.

  ```sh
  ocnus web [--port <port>]
  ```

  - It checks first that the machine has the name `ocnus install` gives it, then that Tailscale is running and signed in, with a name for the Mac on the tailnet, as `tailscale status --json` says, and that `node` is on your `PATH`, and serves nothing when one is not.
  - It gives the server the machine's name, which the page shows.
  - It gives the server the login the Mac is signed in to Tailscale with, as `--login`, from the same `tailscale status --json`: the `LoginName` of the user that `Self`'s `UserID` names.
    It is empty when Tailscale gives none, and then only the Mac itself sees an agent's terminal.
  - It starts the page's server, `web/server.mjs`, on 127.0.0.1 at the port: 4317 when none is given, and any free one for 0.
  - Once the server listens, it runs `tailscale serve --https=443 http://127.0.0.1:<port>` in the foreground, as its child, and prints the address.
    Tailscale keeps what a serve in the foreground serves for as long as it runs, and drops it once it ends.
  - Ctrl-C ends the serve, then the server, and says that the address serves the page no more, and so does the end of either of them, with what it said above.
    A serve already on port 443 of the Mac, or HTTPS not turned on for the tailnet, ends the serve with what Tailscale says of it.
  - While it serves, it keeps a record of itself in `~/.config/ocnus/web.json`: its own process, when that process started, the port and the address.
    It writes the record as it prints the address, and removes it as it ends, unless it is killed with `kill -9`, which nothing can catch.
    `ocnus web status` then finds the record off, though the serve and the server, which that run can no longer end, may go on until you end them.
  - It refuses to start while the record says a page is serving, before it asks Tailscale anything.
  - A worktree's copy of ocnus refuses it, as it does every command that changes the machine (see [Tasks: working on ocnus itself](working-on-ocnus.md)).
- **`ocnus web start [--port <port>]`** serves the page as `ocnus web` does, in the background.

  ```sh
  ocnus web start [--port <port>]
  ```

  - With a page serving already, as the record says, it says so, with the address and the port, and exits 0, starting nothing.
  - It runs the checks `ocnus web` runs, and stops as `ocnus web` does when one fails, before it starts anything.
  - Then it starts `ocnus web --port <port>` in a session and a process group of its own, with its input from `/dev/null` and its output in `~/.config/ocnus/web.log`, so that it holds no terminal, and no pipe of whatever started it, such as a Herdr mod.
  - It waits, up to 20 seconds, until that run's record names it, then 2 seconds more to see that the serve holds, as one refused for a serve already on port 443 does not.
  - It then prints the address and exits 0, or, when the run has ended, or has not served after 20 seconds and is told to stop, prints what `web.log` holds and exits 1.
  - It writes no launchd agent: `ocnus web login on` writes one, which starts the page at each login, as [Tasks: the web page at login](the-web-page-at-login.md) says.
  - A worktree's copy refuses it, as it does `ocnus web`.
- **`ocnus web status [--json]`** says whether the page is serving, from the record.

  ```sh
  ocnus web status [--json]
  ```

  - The page is serving while the process the record names is running and started when the record says it did.
  - A record whose process has ended, or whose process started at another time, as when `ocnus web` was killed with `kill -9` and its process number was given to another, is off, and is removed.
  - It says that the page starts at login while the launchd agent `ocnus web login on` writes is there, `~/Library/LaunchAgents/com.johngaynor.ocnus.web.plist`, and gives `"login": true` with `--json`.
  - A worktree's copy runs it, since it only reads, and leaves a record that is off as it is.
- **`ocnus web login on|off`** turns starting the page at each login on or off, with a launchd agent, as [Tasks: the web page at login](the-web-page-at-login.md) says.

  ```sh
  ocnus web login on|off
  ```
- **`ocnus web machines [--json]`** lists the other machines whose ocnus page has been found on the tailnet, now or before, and whether each one's page serves.

  ```sh
  ocnus web machines [--json]
  ```

  ```
  mac-b  https://mac-b.example.ts.net/  serving
  mac-c  https://mac-c.example.ts.net/  not serving
  ```

  - It takes the peers that `tailscale status --json` gives as online, and asks each one's `https://<its name on the tailnet>/api/machine` with `curl`, all at once, with the page's header and a limit of 3 seconds each.
    A peer that answers with a name a machine may have serves an ocnus page, and is listed by that name, at its address on the tailnet.
  - It remembers each machine it finds in `~/.config/ocnus/web-machines.json`, by its name with its address, and lists a machine found before that does not answer now as not serving.
    It writes the file only when what it remembers changes, in one rename, so that no reader sees half of it.
  - It never lists the machine it runs on, by its name.
  - With `--json`, it prints `{"machines": [{"machine", "url", "serving", "shares"}]}`, ordered by name, which the page's server gives as `/api/machines`.
    `shares` is the number the machine's `/api/machine` gave, which says how its page's server shares its work with another machine's page, or 0 when it gave none, as an ocnus from before does, and for a machine not serving.
    It is not remembered.
  - When Tailscale is not installed, not running or not signed in, it exits 1, saying why, and remembers nothing new.
  - A worktree's copy refuses it, since it writes what it remembers.
- **`ocnus web stop`** ends the page the record names.

  ```sh
  ocnus web stop
  ```

  - It sends TERM to the `ocnus web` the record names, which ends the serve, then the server, as Ctrl-C does, and exits 143.
  - It waits up to 10 seconds for it to end, and exits 1, saying so, when it is still running then.
  - A worktree's copy refuses it, as it does `ocnus web`.
- **The page's server, `web/server.mjs`, runs the ocnus that started it.**
  It uses Node's own modules alone, so it needs nothing installed.
  It is an `.mjs` file, so that every Node from 16 on loads it as a module, from a clone as from npm.

  | Path | What it answers |
  |---|---|
  | `/` | The page, from `web/page/`, with its service worker `/sw.js`, its manifest `/manifest.webmanifest` and its icons `/icon-180.png`, `/icon-192.png` and `/icon-512.png`, which with `/order.js`, `/cpu.js` and `/memory.js` is all it serves of the files on the Mac |
  | `/order.js` | The card list's `herdr/mods/card-list/order.js`, which the page orders the running and parked cards with, as the card list does |
  | `/cpu.js` | The CPU mod's `herdr/mods/cpu/reading.js`, which the page writes the CPU figure with, as the CPU section does |
  | `/memory.js` | The Memory mod's `herdr/mods/memory/reading.js`, which the page writes the memory figures with, as the Memory section does |
  | `/api/machine` | `{"machine": "<name>", "shares": 2}`, the name `ocnus install` gave the machine, which the page shows at its top and in its title, and how its server shares the machine's work with another machine's page, with no ocnus run for it |
  | `/api/host` | `{"machine", "cpu", "memory", "tests"}`, the machine's name, its CPU and its memory, as Herdr's CPU and Memory sections read them, and what `ocnus tests ls --json` prints, for the machine's strip, in its view |
  | `/api/asks` | What `ocnus task asks --all --json` prints, as it is, or with `?machine=<name>`, what another machine's server answers for it |
  | `/api/cards` | What `ocnus task ls --all --json` prints, as it is, for the cards' titles and the open cards, or with `?machine=<name>`, what another machine's server answers for it |
  | `/api/log` | What `ocnus task log --all --json` prints, as it is, for where each card stands, or with `?machine=<name>`, what another machine's server answers for it |
  | `/api/machines` | What `ocnus web machines --json` prints, as it is, for the buttons to the other machines' pages beside the machine's name |
  | `/api/card?space=<space>&card=<card>` | `{"log", "events", "linear"}`, what `ocnus task log <space> <card> --json`, `ocnus task events <space> <card> --json` and `ocnus linear read <card> --json` print, or with `&machine=<name>`, what another machine's server answers for it |
  | `/api/brief?space=<space>&card=<card>` | What `ocnus task brief <space> <card> --json` prints, with `--refresh` only for `refresh=1`, or with `&machine=<name>`, what another machine's server answers for it |
  | `/api/screen?space=<space>&card=<card>` | What `ocnus task screen <space> <card> --json` prints, what the card's agent's terminal shows, for the Mac's own login or the Mac itself alone |
  | `/api/answer` | A `POST` of `{"space", "card", "question", "answer"}`, with `"confirmed": true` for `merge` and `allow from now on`, which runs `ocnus task answer <space> <card> <question> <answer>` and answers `{"said": "<what ocnus said>"}`, or with `"machine": "<name>"`, what another machine's server answers for it |
  | `/api/tell` | A `POST` of `{"space", "card", "text"}`, which runs `ocnus task tell <space> <card> <text>` and answers `{"said": "<what ocnus said>"}`, for the Mac's own login or the Mac itself alone |
  | `/api/start` | A `POST` of `{"space", "card"}`, which runs `ocnus task new <space> <card> --no-focus` and answers `{"said": "<what ocnus said>"}`, or with `"machine": "<name>"`, what another machine's server answers for it |
  | `/api/resume` | A `POST` of `{"space", "card"}`, which runs `ocnus task resume <space> <card> --no-focus` and answers `{"said": "<what ocnus said>"}`, or with `"machine": "<name>"`, what another machine's server answers for it |
  | `/api/close` | A `POST` of `{"space", "card"}`, which runs `ocnus task close <space> <card> --detach` and answers `{"said": "<what ocnus said>"}`, or with `"machine": "<name>"`, what another machine's server answers for it |

  - `/api/`: Each request has to carry the header `X-Ocnus-Web: 1`, and the server sends no CORS headers, so a page of another site cannot send it.
    A request without it gets 403, and so does one whose `Host` names another server, and neither runs anything.
    A request whose query names another machine on any route but `GET /api/asks`, `/api/cards`, `/api/log`, `/api/card` and `/api/brief`, and a `POST` to `/api/tell` whose body names another machine in `"machine"`, gets 400 and why, and runs nothing.
    When ocnus fails, the answer is 502, with what it said as `{"error": "<what it said>"}`.
    A command that exits non-zero with its answer on stdout as JSON all the same, as `task brief --json` does with why there is no brief, gave that answer, which the server passes through as it is.
    Requests that come while ocnus runs for a path, or for a card, share that run.
  - `/api/asks`, `/api/cards`, `/api/log`, `/api/card` and `/api/brief` with `machine=<name>`: For the machine's own name, or none, it answers as above.
    For another machine, it looks the machine up in what `ocnus web machines --json` gave last, or runs it again when that does not name the machine, and refuses one it does not list with 400 and why.
    It asks the same route of the address `web machines` gives the machine, with the page's header, and answers what that machine answered, its status and its body, as they are.
    It asks with no query, but for `/api/card` and `/api/brief`, whose space and card it passes on, and `refresh=1` for a new brief, so that the machine's own server checks them as it checks its own page's.
    Each answer it gives for another machine, its refusals among them, carries the header `X-Ocnus-Relay: <machine>`, which a server from before the relay never sends, so that the page can tell the two apart, and `X-Ocnus-Shares` with the shares `/api/machine` gives.
    When it cannot connect within 3 seconds, the answer is 504 with `{"error": "<machine> is out of reach: <why>.", "reach": false}`, and when the machine has not answered 40 seconds after it connected, or 190 seconds for `/api/brief`, which may make a new brief, 504 and that it did not answer in time.
    Requests that come while it asks a machine for a route, with the same query, share that request.
  - `/api/answer`, `/api/start`, `/api/resume` and `/api/close` with `"machine": "<name>"` in the body: For the machine's own name, or none, it answers as below.
    For another machine, it first checks the request as below, its `Origin`, its JSON, its size and its fields, then looks the machine up as for a read, and refuses a name no machine may have, or one `web machines` does not list, with 400 and why, sending nothing.
    It `POST`s the body, as it came, to the same route at the address `web machines` gives the machine, with the page's header and `X-Ocnus-Relayed-By: <this machine>`, and answers what that machine answered, its status and its body, as they are, with `X-Ocnus-Relay` and `X-Ocnus-Shares`.
    That machine's server takes its own name as its own, so it runs the request there, and refuses a request that came with `X-Ocnus-Relayed-By` naming yet another machine, with 400 and why, so that a request is passed on once at most.
    When it cannot connect within 3 seconds, the answer is 504 with `{"error": "<machine> is out of reach: <why>. Nothing was sent.", "reach": false}`.
    It waits for the answer as long as that machine's server waits for its command, and 10 seconds more: 130 seconds for an answer or a close, and 70 for a start or a resume, then answers 504, saying that what was sent may have been done all the same.
    Each request is passed on by itself, never shared with another.
  - `/api/card`, `/api/brief` and `/api/screen`: Each takes a space only when `ocnus space ls --json` lists it, and a card only when it is a card's ID, and refuses anything else with 400 and why, having run nothing more.
    `/api/card` runs its three commands side by side, and gives `{"error": "<what it said>"}` in place of what one printed when it failed, so that the page shows the rest.
    `/api/brief` waits up to 3 minutes for a brief, as Needs you does, since a new one is a model call.
  - `/api/screen`: It answers only a request whose `Tailscale-User-Login` header is the login `--login` gave, when that is not empty, or one to 127.0.0.1 or localhost at its port with neither that header nor `X-Forwarded-For`.
    Any other gets 403 and why, before it checks the space or the card, and runs nothing.
  - `/api/host`: It reads the CPU and the memory with `web/host.mjs`, side by side with `tests ls`.
    `host.mjs` runs `top`, `sysctl`, `vm_stat`, `ps` and `perl` as the two mods run them, by their full paths and with the same arguments, with no shell, each for up to 10 seconds, and works the readings out with the mods' own `reading.js`.
    It imports the two files through a `data:` URL, so that every Node from 16 on loads them as modules, from a clone as from npm.
    A part that cannot be read, as on a machine that is not a Mac, is `{"error": "<why>"}`, and when `tests ls` fails, `tests` is `{"error": "<what it said>"}`: it still answers 200, so that the page says so in the strip and shows the rest.
  - `/api/answer`: The answer goes to `task answer` as one argument, with no shell, and the server waits for it up to 2 minutes, as Needs you does.
    It takes a space only when `ocnus space ls --json` lists it, a card only when it is a card's ID, such as `ABC-122`, and a question only when it is an id of letters and digits.
    It refuses, with 4xx and why, and runs no `task answer` for: an answer that is empty or has a control character in it, `merge` or `allow from now on` without `"confirmed": true`, which the page sends only once you confirm, a body that is not JSON or over 64 KB, and an `Origin` that is not the page's own.
    It sends `merge` and `allow from now on` to `task answer` in those words, however they were spaced or capitalized.
    When `task answer` refuses the answer or cannot deliver it, the answer is 502, with what it said.
    It runs one at a time for a card with a start, a resume and a close, since an answer to a parked card resumes its session: while one of them or another answer runs for the card, from any page, it gets 409, and runs no `task answer`.
  - `/api/tell`: It answers only the requests `/api/screen` answers, and any other gets 403 and why, before it reads the message, and runs nothing.
    The text goes to `task tell` as one argument, without the spaces and line breaks around it, with no shell, and the server waits for it up to 2 minutes, as for an answer, since hc holds a message back for up to a minute while someone has a draft in the agent's tab.
    It takes a space only when `ocnus space ls --json` lists it, and a card only when it is a card's ID.
    It refuses, with 4xx and why, and runs no `task tell` for: a text that is empty or has a control character in it, a body that is not JSON, not `{"space", "card", "text"}` as text or over 64 KB, and an `Origin` that is not the page's own.
    When `task tell` types nothing, as while the agent waits on a prompt in its tab, the answer is 502, with what it said.
    It takes its card as an answer does: while a start, a resume, a close, an answer or another message runs for the card, from any page, it gets 409, and while it runs, they do.
  - `/api/start`, `/api/resume` and `/api/close`: Each runs its command with no shell.
    It takes a space only when `ocnus space ls --json` lists it, and a card only when it is a card's ID.
    It refuses, with 4xx and why, and runs none of them for: a body that is not JSON, not `{"space", "card"}` as text or over 64 KB, and an `Origin` that is not the page's own.
    It runs one at a time for a card, since ocnus would run `task new` or `task resume` twice for it, opening a second tab: while one runs for the card, from any page, another for it, or an answer to its question, gets 409.
    It reads `ocnus task log <space> --json` just before, and runs a start only of a card the log has neither running nor parked, a resume only of a parked card, and a close only of a card the log gives Close with no close waiting, as the card list offers them, and answers 409 and why for any other.
    When the command refuses or fails, the answer is 502, with what it said.
    It waits for the command as the card list does, up to 1 minute for `task new` and `task resume`, which open a tab, and up to 2 minutes for `task close`, then answers 504, saying that it may still be going.
    The command runs on for up to 10 minutes, and the card stays taken until it has ended.
- **The page, in `web/page/`, is a top bar, a sidebar and a main pane that shows one view at a time: the sidebar is a drawer below 1024 pixels wide, for a phone first, and shows beside the main pane from 1024 pixels.**
  It reads at 390 pixels wide without zooming or scrolling sideways, and follows the device's light or dark mode.
  `view.js`'s `WIDE` is the media query for the sidebar beside the main pane, which `style.css`'s `@media` block lays out and `app.js` reads with `matchMedia`, to close the drawer as the window crosses it, and a window with no `matchMedia` counts as narrow.
  `view.js`'s `swipeOf` tells from where a touch started and where it is now whether it opens the drawer, from 24 to 80 pixels in from the left edge and at least 60 right, or closes it, at least 60 left, with those numbers in `SWIPE`, and `app.js` reads each touch below `WIDE` with passive listeners that never call `preventDefault`, so the browser keeps its swipe from the very edge.
  `view.js`'s `sideHtml` makes the sidebar's entries, and `targetOf` and `hashOf` the views' addresses, `#cards`, `#machine` and a card's, which `app.js` pushes onto the browser's history as it opens each view.
  It needs nothing built and no framework: `view.js` makes the page's title and the HTML of the machine's strip, the questions, the cards and a card's view from what ocnus prints, with what answers each question and each confirm, and what starts, resumes or closes each card, and `app.js` reads it, and the machine's name, from the server, draws it, opens and closes the confirms and a card's view and sends the answers, the starts, the resumes and the closes.
  `view.js`'s `machineLinks` makes the buttons to the other machines' pages, and makes a link only of an address of the form `https://<name on the tailnet>/`.
  `view.js`'s `awayOf` takes the cards another machine holds from `/api/cards`, each card whose `holder` names a machine other than the page's, as `/api/machine` gives it, and the questions, rows and view it makes leave them out.
  `view.js`'s `readable` takes the other machines whose questions and cards the page reads from `/api/machines`, those serving whose `shares` is the page's own, while the page's own server's `/api/machine` gives the same, and `merged` puts every machine's questions into the one list, and every machine's cards into the shapes `task log` and `task ls` give, without each machine's questions and cards of a card another machine holds by that machine's own cards, each named by its machine.
  `merged` lists a card no machine holds once, with the machines that list it, the page's own first, and marks another machine's card, whose row's buttons, and each question, carry the machine they are sent with.
  `view.js`'s `pickOf` makes the pick of the machine to start a card no machine holds on, a button for each machine that lists it, which `app.js` shows in place of the row's buttons at a tap on its Start.
  It gives too each card another machine it reads holds, and each card no machine holds that only other machines list, whose view says which machine holds or lists it, and which `app.js` reads nothing of from the page's own server.
  The buttons, rows and cards are at least 44 pixels high, and the box's text is 16 pixels, so that the phone does not zoom in on it.
