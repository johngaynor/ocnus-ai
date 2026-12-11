# The Dashboard

The Dashboard is a Herdr space of its own, where ocnus's panels show every space at once.
With agents at work in several spaces, you watch where each space's cards stand from one place, rather than switching into each space to see.

## Showing it

On every layout, `default`, `vibe`, `hive` and `showcase`, a button that says Dashboard sits above the Ocnus spaces panel's heading, as wide as the sidebar.
A click on it shows the Dashboard.
While the Dashboard shows, the button is marked and no space's row is, and a click on a space in the panel shows that space again, with its own cards, questions and chats.
On the sidebar's narrow rail, the button is a `D` above the panel's `+`.
On `vibe`, the click hides the Brainstorm chat's block before it shows the Dashboard, as a click on a space does, so that the Dashboard stays shown (see [The `ocnus-spaces` mod](mods/ocnus-spaces.md)).

From a terminal, `ocnus dashboard` does the same:

```sh
ocnus dashboard
```

It shows the Herdr space at the Dashboard's folder, whatever that space is called now, or makes one named Dashboard there when Herdr has none open.
As with `ocnus space open`, the Herdr app has to be open: with it closed, the command says so and changes nothing.

## Its folder

The Dashboard's folder is `~/.config/ocnus/dashboard`, beside the spaces folder rather than in it, so it is no space: `ocnus space ls` does not list it, and no `--all` reads it.
`ocnus dashboard` makes the folder and marks it as trusted in Claude Code's own file, as `ocnus space new` does a space's folder.
`ocnus space ls --json` gives the folder under a key of its own, `dashboard`, as its real path, the same before the folder is made as after:

```
{"spaces":[…],"dashboard":{"folder":"/Users/you/.config/ocnus/dashboard"}}
```

Each panel tells that the Dashboard shows the way it tells which space shows: by the folder of the space Herdr shows.
A Herdr space has to have a tab, so the Dashboard's main area shows a shell in its folder.

## What the panels show on it

Every space `ocnus space ls` lists has its part, open in Herdr or not, in the order it lists them, each under a line with the space's name.
The panels read what `--all` gives for every space at once (see [Tasks: every space at once](../../guide/tasks/every-space-at-once.md)), as often as they read one space.
A card started from the Dashboard opens its tab in its own space without Herdr showing it, with `ocnus task new <space> <card> --no-focus`, so the Dashboard stays, and so does an answer or a Close.
In the card list and Needs you, only a click that opens a card's agent leaves the Dashboard for the card's own space (see [Opening an agent from it](#opening-an-agent-from-it)).

- **The Cards panel** has each space's open cards under their statuses, from `ocnus task ls --all --json`, as it has one space's (see [The `cards` mod](mods/cards.md)).
  Start starts a card in its own space, and Open shows the card's tab in its space.
  A card whose agent is stuck or has stopped has its mark, from `ocnus task log --all --json`.
- **The Steps panel** has each space's cards that have hand-offs and where each stands, from `ocnus task log --all --json`, and leaves out a space that has none (see [The `steps` mod](mods/steps.md)).
  A click on a card shows its steps, read from its own space, and `‹ All cards` goes back to the list.
- **The Step counts section** has each space's name over its nine steps, with their dots and counts (see [The `step-counts` mod](mods/step-counts.md)).
  The layouts give the section room for one space, so on the Dashboard it scrolls.
- **The card list**, on `vibe` and `showcase`, has each space's cards under its name, as that space's own card list has them (see [The `card-list` mod](mods/card-list.md)).
  Agents has the cards running or parked in each space, and leaves out a space with none; Linear has each space's open cards, or why they could not be listed, in the words of `task ls`.
  Machines has every space's open cards in one list, under the machine that holds each, each row with its space before its ID.
  The toggle's counts are every space's added up.
  Start starts a card in its own space, Pick up and Take pick it up there, and Close puts its session away there.
  A click on a running card's row shows the card's space with its agent opened, and a click on a parked card's row resumes its agent first.
- **Needs you**, on `vibe` and `showcase`, has the questions that wait on you in every space, from `ocnus task asks --all --json`, each space's under its name, as that space's own Needs you has them, and leaves out a space with none (see [The `needs-you` mod](mods/needs-you.md)).
  A click on an option answers the question in its own space and shows `✓ Sent:` as it does there.
  `Brief me & open →`, and Something else on the question ocnus's watch asks, show the card's space with its agent opened, a parked card's resumed first.
  The heading counts every space's questions.
- **Brainstorm**, on `vibe`, has the Dashboard's own Brainstorm chats in its row of tabs, which are no space's, with `+` and × as in a space, from `ocnus brainstorm --dashboard --json` (see [The Dashboard's chats](../../guide/tasks/the-brainstorm-chat.md#the-dashboards-chats)).
  It has the same three pills as in a space, `Brainstorm`, `Orchestrate` and `Admin`, and the `Orchestrate` pill has the Dashboard's own Orchestrate chats, from `ocnus orchestrate --dashboard --json`, which say what is stuck in every space (see [The Dashboard's Orchestrate chats](../../guide/tasks/the-orchestrate-chat.md#the-dashboards-orchestrate-chats)).
  The `Admin` pill has the Dashboard's own Admin chats, from `ocnus admin --dashboard --json`, which may work in every space's repos (see [The Dashboard's Admin chats](../../guide/tasks/the-admin-chat.md#the-dashboards-admin-chats)).
  Each knows every space's repos and teams, and asks which space a card belongs to before it makes one.
  A click on a space shows that space's own chats again, as you left them.

## Opening an agent from it

In the card list and Needs you, three clicks leave the Dashboard for a card's own space, with the card's agent opened there, as the same click opens it in that space:

- **A click on a running or parked card's row in the card list**, on `vibe` and `showcase`, or on the row of a parent card that is running or parked.
- **`Brief me & open →`** on a question in Needs you.
- **Something else** on the question ocnus's watch asks about a card a canceled card holds, in Needs you, which has no `Something else / dismiss`.

Each sets the card as the one whose agent is open, then shows its space the way a click on that space in the Ocnus spaces panel does, so on `vibe` the Brainstorm chat's block is hidden first and the space stays (see [The `ocnus-spaces` mod](mods/ocnus-spaces.md)).
For a parked card, which waits on you with no agent running, each first runs `ocnus task resume <space> <card> --no-focus`, which opens the card's tab without Herdr showing it, and leaves the Dashboard only once that is done; when ocnus cannot resume it, the Dashboard stays, with what ocnus said.
There, Needs you shows the opened agent, and `← Needs you` or Esc goes back to that space's own list.
A space that is not open in Herdr is opened first, with `ocnus space open`, and shown a moment after the command has answered.
When it cannot be opened, a notification says what ocnus said, and the Dashboard stays.

Every other click in the card list and Needs you stays on the Dashboard: an option that answers a question, Start, Close, Open PR and the toggle between Agents, Linear and Machines.
`Something else / dismiss` answers its question as any option does, so it stays on the Dashboard too.
To come back to the Dashboard, click the Dashboard button.

## A space that cannot be read

When one space's cards cannot be listed, the rest of the Dashboard is as it is without that.
That space's part of the Cards panel says why, in the words of `ocnus task ls`, such as a space with no Linear team, and every other part shows.
The Steps panel and the Step counts section likewise say, under a space's name, what `ocnus task log` said when it could not read that space.
So does the card list, in Linear for a space whose cards could not be listed, and Needs you for a space whose questions could not be.
