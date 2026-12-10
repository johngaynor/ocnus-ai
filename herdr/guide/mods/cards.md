# The `cards` mod

The open Linear cards of the space that is showing, under their statuses.
Start writes a card up with `task new`; Open shows the tab of a card already started.

## The Cards panel

On the `default` layout, the Cards panel under the Ocnus spaces panel shows the open cards of the space that is showing, each with a button that writes the card up.
Each card is under its status in Linear, which shows where its work is: your approval moves a card and its sub-issues to Todo, `task start` moves it to In Progress, opening its pull requests moves it to In Review, and recording its merge moves it to Done, which takes it off the list (see [Tasks: `task start`](../../../guide/tasks/task-start.md#moving-the-card)).
A sliced card follows its slices: to In Progress when the first starts, and to Done once the last has merged.

- **It shows what `task ls` lists**: the same statuses in the same order, each with its count, and the cards under them.
  A click on a status closes its group, and another opens it again.
  Which groups are closed is kept between starts of Herdr.
- **Start runs `ocnus task new <space> <card>`**, so the card's tab opens in the space with the agent running.
  One card starts at a time.
  The button reads Starting… until the command is done, and if the command fails, a notification shows what it said.
- **A card whose tab is open reads Open**, and a click shows that tab rather than starting the card a second time.
  A tab is the card's when it is named after the card's ID, as `task new` names it.
- **A card whose agent is stuck or has stopped has a mark**, a `!` before its button, with what `task log` says about the agent in its tooltip, such as agent waiting on a permission prompt (see [Hand-offs](../hand-offs/stuck-agents.md)).
  So does a card whose pull requests wait on you while one is closed, in conflict or has a check that failed with no agent running to wake, or while nothing is watching them, with what `task log` says, such as `acme/api#7 in conflict, no agent running`.
  A card whose checks still run, which `task log` words as `acme/api#7: checks running`, has no mark: that is no stall.
  So does a card ocnus's watch asked you about, because a canceled card holds it (see [Tasks: the chain](../../../guide/tasks/the-chain.md)), with the question in its tooltip, until the card starts or you answer it.
  The panel reads `ocnus task log <space> --json` after each read of the cards, every 6 seconds, and as soon as Herdr's tabs in the space change, so a change shows within 5 seconds while the window is visible.
  When `task log` cannot say, no card is marked.
  A card whose agent has ended its turn to wait on subagents it runs in the background, which `task log` words as `running ocnus-defects`, has no mark: it is working (see [Tasks: the subagent hooks](../../../guide/tasks/subagents.md)).
- **When the cards cannot be listed, the panel shows why**, in the words of `task ls`: no Linear key saved, a space with no team, Linear out of reach.
  A Herdr space that is not one of ocnus's spaces says so.
- **It reads the cards again** when another space is shown, about once a minute while the window is visible, and when the refresh button above the list is clicked.
- **It works nothing out itself.**
  The space comes from `ocnus space ls --json`, the cards from `ocnus task ls <space> --json` and each card's agent from `ocnus task log <space> --json`, so the panel and the commands always agree.
  It needs what `task ls` needs: the Linear key and the space's teams.
- **On the sidebar's narrow rail**, each card shows as its number, and a click does what its button would.
  The number of a card whose agent is stuck or has stopped is in the mark's colour, and its tooltip says what `task log` says.
  The number of a card whose agent waits on its subagents is not, though its tooltip names them.

## On the Dashboard

While the Dashboard shows, the panel has every space's open cards, each space's part under a line with its name, from `ocnus task ls --all --json`, drawn as one space's are (see [The Dashboard](../the-dashboard.md)).

- **Start starts a card in its own space**, with `ocnus task new <space> <card> --no-focus`, which opens the card's tab there without Herdr showing it, so the Dashboard stays, and Open shows the card's tab in its space.
- **Each card's mark comes from `ocnus task log --all --json`**, read as often as `task log` is for one space.
- **A space whose cards cannot be listed** says why in its own part, in the words of `task ls`, and every other space's part shows.
- **The panel tells the Dashboard by its folder**, the one `ocnus space ls --json` gives under the key `dashboard`, as it tells a space by the space's folder.
