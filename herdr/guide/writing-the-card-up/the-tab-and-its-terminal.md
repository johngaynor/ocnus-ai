# Writing the card up: the tab and its terminal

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
    It runs while a layout places it, and all three of ocnus's layouts do: `default` in the tab bar and `vibe` beside the brand at the top of the sidebar, each in a block 1px wide, and `showcase` in its bottom row, where it draws a note saying what it does.
    The Cards panel finds a card's tab in the Herdr space whose folder is the space's, as it always has.
  - **Closing or quitting the app stops no agent.**
    herdr-core keeps the terminal running, and opening the app again shows the tab again, in the same space.
- **Each agent's terminal is labelled**, however it was opened: `ocnus.space=<space>`, `ocnus.card=<card>` and `ocnus.tab=<card>`, the tab's name.
  `hc ls --label ocnus.space=<space>` lists a space's agents.
  When the app opens the tab and its terminal cannot be labelled, a note says so, and the agent runs as it is.
- **herdr-core is started when it is not running**, with `hc server start`, and `task new` says so and goes on.
  It starts without the variables of a Claude Code session that `task new` was run from (see [ocnus's variables](../../README.md#ocnuss-variables)).
  When Herdr is not installed, which is `herdr-app` or `hc` not found, it stops with Herdr's install line.
  When herdr-core does not start, it stops with what `hc` said, and says to run `hc server start`.
  Either way it stops before anything is opened.
