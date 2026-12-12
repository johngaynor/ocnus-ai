# Tasks: `task new`

`task new` writes the card up:

```sh
ocnus task new my-space ABC-122
```

- **The card is its ID**, like `ABC-122`.
  Upper or lower case both work.
- **It opens a tab named after the card** in the space, in the space's folder, and starts an agent in it for the write-up phase.
  The harness is `claude`; `OCNUS_HARNESS` picks another command.
  The agent runs the phase's three skills on the card and then asks you to approve it, unless the breakdown approval is off (see [Tasks: the approval](approving.md)).
- **It makes no branch, worktree or task folder.**
  The card has no type until the agent has defined it, and the type is the start of the branch name.

With `--quick`, the agent writes a small card up in one short step, the quick step, in place of the three skills, and then always asks you to approve it, whatever the breakdown approval says (see [Tasks: quick cards](quick-cards.md)).
A card that fails a quick test, or that you want in full, gets the full write-up in the same tab.
A card with the `quick` label of the `Flow` group in Linear takes the quick path without `--quick`, as `--quick` gives it, but for a card its build step handed back for the full write-up, or one the quick path was taken for already, which is written up in full (see [Tasks: quick cards](quick-cards.md#the-quick-label)).
`--quick` puts that label on a card that has no label in the `Flow` group, in Linear, before the agent starts, and when it cannot, as with no Linear key saved, the card takes the quick path all the same, with a note saying why the label was not written.
`task log` says under the card's `new` row which path it took and what decided it (see [Tasks: `task log`](task-log.md#the-new-row)).
Without `--quick` or the label, the card gets the full write-up, however small it is: `sdlc-define`, the first of the three skills, hands no card on to the quick step.

With `--research`, the agent researches the card's question first, at the research step, and asks you which of the things it found to do, then writes the card up from the ones you approve with the three skills, in the same tab (see [Tasks: research before the write-up](research-cards.md)).
A card with the `research` label of the `Flow` group in Linear starts there without `--research`, and so does a card still typed `research`.
`--research` puts that label on a card that has no label in the `Flow` group, as `--quick` puts the `quick` label on, and when it cannot, the card starts at the research step all the same, with a note saying why.
`task new` takes `--quick` or `--research`, not both, and a flag wins over the `Flow` label that asks for the other path: `--quick` takes the quick path on a card with the `research` label or typed `research`, and `--research` the research step on a card with the `quick` label.

With `--no-focus`, the card's tab opens in the space's Herdr space without Herdr showing it, so Herdr keeps showing what it shows:

```sh
ocnus task new my-space ABC-122 --no-focus
```

Without it, Herdr shows the space and the new tab, as it always has.
When Herdr has no space open for the space, it makes one without showing it either.
The card list and the Cards panel start a card this way while the Dashboard shows, so that the Dashboard stays (see [The Dashboard](../../herdr/guide/the-dashboard.md)).

Run in a chat's terminal, as a Brainstorm chat runs it, `task new` opens the tab as `--no-focus` does, with the option or without it, so that Herdr keeps showing the chat (see [Tasks: the Brainstorm chat](the-brainstorm-chat.md)).
It knows a chat's terminal by its `ocnus.brainstorm` label, which herdr-core shows it for the terminal `HC_TERMINAL_ID` names, so any chat ocnus runs, a space's or the Dashboard's, keeps Herdr where it is.
Run anywhere else, as in a terminal of your own, in a card's agent's tab or by Start in a space's card list, it is as above: without `--no-focus`, Herdr shows the new tab.

## The checks

- **`task new` checks first.**
  An unknown space, something that is not a card ID, Herdr not installed, herdr-core not running and not starting (see [The tab and its terminal](#the-tab-and-its-terminal)), no harness on your `PATH`, the skills not linked into `~/.claude/skills`, or, for `claude`, the write-up phase profile not linked into `~/.claude/agents` stops it before anything is opened.
  Run `ocnus update` to link them.
  So does a settings file that is not valid settings, for `claude`, saying what in it is wrong.
  For a card started at the research step, it checks `sdlc-research` too, with the three skills, once Linear has said the card's label and its type (see [Tasks: research before the write-up](research-cards.md)).
- **With a Linear key saved, it checks that Linear has the card**, so a mistyped ID stops it before an agent starts.
  It looks the card up by its team's key and number, so it does not check that the card is one of the space's teams.
  Only a definite no stops it: with no key saved, Linear is not asked, and when Linear cannot be asked (the network, a rejected key, no `curl` or `jq`), the card starts as before, with a note saying why.
  The same answer gives the card's type, which picks the first step: a card typed `research` starts at the research step (see [Tasks: research before the write-up](research-cards.md)), and any other card, or one whose type Linear did not give, starts at define.
  It gives the card's label in the `Flow` group too, which, as `quick`, picks the quick path, and which stops a plain `task new` on a card typed `research`, naming the label, before anything is made, but for a card the quick path was taken for already, whose label is set aside.
  As `research`, the label picks the research step, but for a card its build step handed back for the full write-up, and for one whose write-up has gone past where its label starts it, whose label is set aside (see [Tasks: research before the write-up](research-cards.md)).
  A researched card whose research task is still there, before its approval, is refused whatever its label or options, since its write-up keeps the task: go on in its tab or with `ocnus task resume`.
  With `--quick` or `--research` and no label there, `task new` puts the `quick` or the `research` label on the card once every check has passed, just before it opens the tab, and a label it cannot write stops nothing.
- **A card whose write-up has been approved is not written up again.**
  `task new` refuses it, whatever its options or its `Flow` label, and starts no agent and changes nothing.
  When its build phase has not started, the refusal names `ocnus task start <space> <card>`, which starts it, unless the card was sliced.
  That is a card whose latest hand-off here is its approval, at breakdown or at the quick step, or the question the chain asks you about its start, or your answer to it (see [Tasks: the chain](the-chain.md)).
  It is also a slice with no hand-off here yet, which this machine holds in Linear from the approval of the card it was sliced from.
  A card that was sliced keeps its approval as its latest hand-off while its slices are built, but it is built in its slices, each in a task of its own, never as itself.
  So `task new` asks Linear for the card's sub-issues, and when it has some that are open, the refusal names them, and `ocnus task start <space> <slice>` for one that has not started.
  When it has sub-issues but none is open, the refusal says that each is done or canceled, so the card has nothing left to start: in a team with no map of its moves (see [Setting up a machine: team moves](../setting-up/team-moves.md)), a sliced card keeps its approval as its latest hand-off even once all its slices have merged.
  When Linear cannot be asked, as with no key saved, the refusal says so, and names `task start` for the card unless it was sliced, and for each of its slices if it was.
  When its build phase has started, the refusal says to go on in its task's tab or with `ocnus task resume <space> <card>`.
  A quick card that its build step handed back for the full write-up is still written up in full, and so is a card whose latest hand-off here records that its run has ended, merged or closed.

## The tab and its terminal

- **The Herdr app does not have to be open.**
  The tab is a terminal in herdr-core, which runs it whether or not the app's window is open:
  - **With the app open**, the app opens the tab, as it always has.
  - **With the app closed**, `task new` starts the terminal in herdr-core itself, with `hc run --bg --keep --no-parent`, in the space's folder, and prints its address and `hc attach <address>`, which shows it in the terminal you run that in.
    Its command is the one a tab the app opens has: your login shell (`$SHELL`, else `/bin/sh`) runs the agent, then takes its place, so the terminal is left with a shell when the agent ends.
    `--no-parent` keeps the agent running when the terminal you ran `task new` in is closed.
  - **Opening the app shows it as a tab**, since the terminal carries Herdr's own labels, `herdr.space=<id>` and `herdr.tab=<id>`.
    The space's id is the one a terminal of the space already has: first one labelled `ocnus.space=<space>`, then one whose folder is in the space's folder, as the app's own tabs there are.
    A space with neither gets a new id, which the app shows as a new space.
    The tab's id is always new.
    Finding the space's id needs `jq`; without it, the id is new.
  - **The `names` mod names them**, once the app has taken them in.
    The app calls a space or tab it makes of an id it does not know by its own names: a space after where its first terminal is, a tab after its place.
    The mod renames such a tab to its terminal's `ocnus.tab` label, the card, and such a space to its `ocnus.space` label, the space's name.
    It renames only a space or tab nobody has named, so a name you give stays, and asks for each name once while it runs, so one you give Herdr's own name again keeps it.
    It runs while a layout places it, and all five of ocnus's layouts do: `default` in the tab bar, `gym` beside the floor and `vibe` and `hive` beside the brand at the top of the sidebar, each in a block 1px wide, and `showcase` in its bottom row, where it draws a note saying what it does.
    The Cards panel finds a card's tab in the Herdr space whose folder is the space's, as it always has.
  - **Closing or quitting the app stops no agent.**
    herdr-core keeps the terminal running, and opening the app again shows the tab again, in the same space.
- **Each agent's terminal is labelled**, however it was opened: `ocnus.space=<space>`, `ocnus.card=<card>` and `ocnus.tab=<card>`, the tab's name.
  `hc ls --label ocnus.space=<space>` lists a space's agents.
  When the app opens the tab and its terminal cannot be labelled, a note says so, and the agent runs as it is.
- **herdr-core is started when it is not running**, with `hc server start`, and `task new` says so and goes on.
  It starts without the variables of a Claude Code session that `task new` was run from, so that a `claude` in its terminals still saves its transcript (see [ocnus's variables](../../herdr/guide/ocnuss-variables.md)).
  When Herdr is not installed, which is `herdr-app` or `hc` not found, it stops with Herdr's install line.
  When herdr-core does not start, it stops with what `hc` said, and says to run `hc server start`.
  Either way it stops before anything is opened.

## The write-up agent

- **`claude` starts with the write-up phase profile**, [../agents/ocnus-write-up.md](../../agents/ocnus-write-up.md), linked into `~/.claude/agents`, on the `write-up` profile's model and effort: `env -u ANTHROPIC_API_KEY -u ANTHROPIC_AUTH_TOKEN claude --agent=ocnus-write-up --strict-mcp-config --mcp-config=<repo>/agents/linear-mcp.json --model=opus --effort=xhigh`.
  `env` keeps the two variables out, so the agent runs on your Claude subscription (see [ocnus's variables](../../herdr/guide/ocnuss-variables.md)), and `--settings=` with a `statusLine` comes after `--effort=`, which saves the subscription's usage limits for the Usage section and records what the agent's session uses as the card's (see [The Usage section](../../herdr/guide/mods/usage.md#the-usage-section)).
  With billing on `api`, that `--settings=` holds an `apiKeyHelper` too, and the agent runs on the Anthropic API key you saved (see [Setting up a machine: billing](../setting-up/billing.md)).
  The profile gives the session only the tools the write-up phase uses, the MCP config gives it Linear's server alone, whatever your own sessions have, and the model and effort are the ones `~/.config/ocnus/settings.json` names for the `write-up` profile, which beat your own Claude Code settings (see [Setting up a machine: the profiles](../setting-up/profiles.md)).
  Claude Code asks once to sign in to Linear as `linear-server` on a machine where it is not signed in under that name.
  Another harness starts as it is, with no profile, model or effort.
- **The space's folder is trusted first.**
  Claude Code asks "do you trust this folder?" the first time it starts somewhere, which would leave the agent waiting.
  So `space new`, and `task new` before it opens the tab, mark the space's folder as trusted in Claude Code's own file (`~/.claude.json`).
  Only a space folder ocnus made is marked: never a repo, and not a space folder you linked in from somewhere else.
  Where it cannot be done (no `jq`, or Claude Code has never run on the machine), ocnus says so and Claude Code asks once.
- **The agent's first message** is [prompts/task-new.md](../../prompts/task-new.md) with the card and space filled in.
  It tells the agent to start with `sdlc-define` and follow each skill's handoff block to the next (`sdlc-plan`, then `sdlc-breakdown`), in that one session, and to wait for your approval at the end, then start the build phase.
  With the breakdown approval off, it tells the agent that `sdlc-breakdown` approves a card it has no doubt about by itself, and that the agent then runs `task start` as for your approval (see [Setting up a machine: the breakdown approval](../setting-up/breakdown-approval.md)).
  Edit that file to change what the agent is told.
