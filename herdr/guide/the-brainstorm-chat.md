# The Brainstorm chat

Each space has a Brainstorm chat: a Claude chat of its own, outside the card flow, where you think out loud, ask about the space's code, and have an idea made into a Linear card.
On the `vibe` layout it is in the Brainstorm place, under the card list, and you type to it and read its answers there.

```sh
ocnus brainstorm <space> [--json]
ocnus linear new <space> [--team <team>] [--json] <title>   # the description on stdin
```

- **It starts by itself.**
  The `brainstorm` mod draws the place's header, `Brainstorm`, then, while the chat shows under it, the space and `Claude · not in the card flow`.
  For the space that is showing, it runs `ocnus brainstorm <space> --json`, which finds the space's chat in herdr-core, or starts it there when none is running, and says which terminal it is, as `{"space":"demo","terminal":"t9","started":true}`.
  The mod asks again when another space is shown, every 6 seconds after, and at once when Herdr no longer lists the chat's terminal live.
  So the chat starts the first time the space is shown, with no command or click, and again within seconds once it has ended, such as when you `/exit` it or the machine restarts.
- **One chat for each space, and it stays.**
  The chat is the harness, run in herdr-core, in the space's folder, named `brainstorm-<space>`, so that `hc attach brainstorm-<space>` shows it in a terminal too, and labelled `ocnus.brainstorm=<space>`.
  herdr-core lets one live terminal hold a name, so two runs at once start one chat between them, and the second says which one it is.
  The chat keeps running while you show another space, switch to another layout or close the Herdr app, so coming back shows its conversation as you left it.
  It runs in your login shell, which hands over to it, and without `--keep`, so its terminal ends when it does, and a live terminal with its label is always the chat.
  Herdr turns core keep on for a terminal it takes into a tab, which would bring a bare shell back under the chat's label after a restart, so `ocnus brainstorm` turns it off again each time it finds the chat.
  A chat that has ended is gone with its conversation, and the one started in its place is new.
- **It runs in a tab of the space, named Brainstorm.**
  Herdr's agent block shows only a terminal the app shows in a tab, so the chat's terminal has Herdr's own labels, `herdr.space` and `herdr.tab`, which make the app show a terminal it did not start as a tab of that space, as it shows an agent started while the app was closed.
  The tab is new, in the open Herdr space whose folder is the space's, or, with none open, in the one the space's terminals are in already, or else in a new one.
  The label `ocnus.tab=Brainstorm` has the `names` mod name the tab Brainstorm.
  A chat that runs in no tab, as one started before the chat had a tab, is moved into one with its conversation: each time `ocnus brainstorm` finds it so, it gives it the labels of a new Brainstorm tab.
  On `default` and `showcase`, Herdr's tab bar shows it as one tab, Brainstorm, and closing that tab ends the chat, which `vibe` starts again the next time it shows the space.
- **Herdr's agent block shows it.**
  Under the header, `vibe` has the block `brainstorm-chat`, `{ "agent": "focused" }`, the one kind of block that shows a terminal picked while the app runs.
  The mod has it show the chat with `agent.focus`, shows the block once it shows the chat, and hides it whenever it would show anything else, such as while another space's chat is being found, so the place never shows a card's agent.
  The block starts hidden, in `vibe.json`.
  On a layout with no `brainstorm-chat` block, such as `showcase`, the mod draws its header alone, with a line saying the chat shows on the `vibe` layout, and runs neither `ocnus brainstorm` nor any Herdr command.
- **What it is told.**
  It starts with no first message, and with `prompts/brainstorm.md` added to its system prompt (`--append-system-prompt=`), with the space's name, its repos and their paths, and its teams filled in.
  That says it is the space's Brainstorm chat, where you think out loud; that it reads the repos and never changes them, since they are the copies every task's worktree is made from; that it is not a card's agent, so it has no card, records no hand-off and runs no `sdlc-` skill; how it makes a card; and that `ocnus space ls` and `ocnus space team <space>` give the repos and teams as they are now.
  It may read each of the space's repos that is on this machine (`--add-dir=`), and has none of Claude Code's tools that change files (`--disallowedTools=Edit,Write,NotebookEdit`).
- **It makes a card only when you ask for one**, with `ocnus linear new`: the title is one argument, and the description, of what is wanted and why, is on stdin.
  The card goes in the space's team, or, in a space with several, in the one you name, which the chat passes with `--team`, and in its Backlog: the status of the backlog kind that comes first in the team's order.
  The command needs a Linear key with Write permission, saved with `ocnus linear key`.
  It reads back what Linear made, then prints the card's ID, status, title and link, or with `--json` one line, `{"id":"ABC-130","title":"…","status":"Backlog","url":"…"}`, and the chat gives you the ID and the link.
  It makes nothing, and says why, for a space with no team, one with several and none named, a team that is not the space's, no title or no description, a team with no status of the backlog kind, no key, or Linear out of reach.
  The chat then tells you what it said, and tries no other way.
  A card it made is like any card nobody has started: `task ls` lists it under Backlog, and the Cards panel shows it with Start the next time it reads the cards.
- **It is no task and no agent.**
  It has no card, records no hand-off and no start, and its terminal has neither of the labels that make an agent's: `ocnus.space` and `ocnus.card`.
  Everything that lists or counts agents asks herdr-core for a space's terminals by `ocnus.space`, or finds a card's tab among the space's tabs by the card's ID, which Brainstorm never is, so `task log`, the card list, Needs you, Steps, the Step counts section, the Cards panel and `ocnus host` read the same with it running, and the recorder does not count it.
  Starting it wakes neither the recorder nor ocnus's watch on the merges.
- **It runs on your own model and effort**, with no phase profile: the model, effort, tools and MCP servers Claude Code has for you.
  It follows the billing setting, as the agents do (see [Billing](billing.md)), and its status line saves the usage limits for the Usage section, as an agent's does, but adds nothing to the cost file, since it has no card.
  Another harness, set with `OCNUS_HARNESS`, is started as it is, with none of these flags.
- **When there is no chat, the header says why**, in place of the space's line: `This space is not an ocnus space.`, or what `ocnus brainstorm` said, such as that herdr-core is not running or that the harness is not on your PATH.
  The header shows the space's line only while the block shows the chat.
  Until then it says `Opening the chat…`, and once 6 seconds have passed without the chat, why, naming the chat's terminal and `hc attach <terminal>`, which shows it: that Herdr has not put the chat in a tab of this space, or that Herdr's agent block does not show it.
  The rest of the layout works as before.
- **A worktree's copy of ocnus refuses both commands**: `brainstorm` starts a chat, and `linear new` makes a card.
