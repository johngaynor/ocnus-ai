# herdr

Shared setup for the [Herdr](https://herdr.dev) desktop app: mods (panels) and
layouts (whole-window arrangements of mods).

## What's here

| Path | What it is |
|---|---|
| [`layouts/default.json`](guide/layouts/default.md) | Herdr's own layout with ocnus's panels. |
| [`layouts/showcase.json`](guide/layouts/showcase.md) | For seeing each mod working before you choose what to put in a layout of your own: it places every mod ocnus ships. |
| [`layouts/vibe.json`](guide/layouts/vibe.md) | Three columns side by side, each the window's full height, for steering every agent without reading code. |
| [`mods/agent-settings/`](guide/mods/agent-settings.md) | The settings button, a cog at the right end of the tab bar, and the popup it opens. |
| [`mods/brainstorm/`](guide/mods/brainstorm.md) | The header of the Brainstorm place on `vibe`, which has Herdr's agent block under it show the space's Brainstorm chat. |
| [`mods/card-list/`](guide/mods/card-list.md) | The card list: the cards of the space that is showing, in two views. |
| [`mods/cards/`](guide/mods/cards.md) | The open Linear cards of the space that is showing, under their statuses. |
| [`mods/cpu/`](guide/mods/cpu.md) | Live CPU usage with a scrolling history. |
| [`mods/layout-switch/`](guide/mods/layout-switch.md) | A dropdown that shows the current layout and switches to another. |
| [`mods/memory/`](guide/mods/memory.md) | Live memory use with a scrolling history, like the CPU mod's. |
| [`mods/names/`](guide/mods/names.md) | Gives the spaces and tabs the app takes in from herdr-core, for agents started while the app was closed, the names ocnus gave them. |
| [`mods/needs-you/`](guide/mods/needs-you.md) | Needs you: the questions that wait on you in the space that is showing, most urgent first, each answered with a click; it turns into the opened agent while one is open. |
| [`mods/ocnus-spaces/`](guide/mods/ocnus-spaces.md) | The Ocnus spaces panel: every space in your config, open or not. |
| [`mods/step-counts/`](guide/mods/step-counts.md) | The Step counts section: each step, with a dot for every card of the space that is showing that stands on it, coloured by how the card's agent is doing. |
| [`mods/steps/`](guide/mods/steps.md) | The steps of the card whose tab is selected: what each did, how long it took, and how long it waited on you. |
| [`mods/test-runs/`](guide/mods/test-runs.md) | The Test runs section: the runs of ocnus's own tests going on this machine, and whether `ocnus tests` has them share the processors or queue. |
| [`mods/usage/`](guide/mods/usage.md) | The Usage section: how much of your Claude subscription's five-hour and weekly usage limits is used, and when each resets. |
| [`spaces/template/`](#spaces) | The starting `SPACE.md` for every new space. |

The skills are in [../skills/](../skills/), outside this folder. They are
linked into `~/.claude/skills` (`CLAUDE_CONFIG_DIR` picks another `~/.claude`)
by the same `ocnus install` and `ocnus update`. So are the phase
profiles in [../agents/](../agents/), into `~/.claude/agents`: the ones
`task new` and `task build` start `claude` with.

## How it works

Herdr reads its whole interface from files in `~/.config/herdr-app`. This repo
holds the mods and the layouts we own, and each machine symlinks them into that
folder. The linked files are the tracked files, so a `git pull` is all it
takes to update a machine.

Per-machine things stay out of the repo: the Herdr account, `settings.json`,
`keys.json`, and which layout is showing.

## Set up a clean machine

1. Install Herdr:

   ```sh
   curl -fsSL https://releases.herdr.dev/app/install.sh | sh
   ```

   This installs the Herdr app, herdr-core (which runs the terminals, and so
   is the host of the agent in each tab), and the `herdr-app` and `hc`
   commands in `~/.local/bin`.

   Put that folder on your `PATH` if it is not there yet; the installer says
   when it is not. ocnus finds both commands in it either way, but these
   docs have you run `hc` yourself, such as `hc server start`. With zsh, the
   shell macOS starts:

   ```sh
   echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.zshrc
   ```

   With bash, add the same line to `~/.bashrc` instead. Then open a new
   terminal, where `which hc herdr-app` prints both.

2. Open Herdr once and sign in, now or after the next two steps. The first
   start creates `~/.config/herdr-app` and fills it with Herdr's own mods
   and layouts. ocnus links its own mods and layouts into that folder, so
   they wait until it is there.

3. Install ocnus (needs Node):

   ```sh
   npm install -g @johngaynor/ocnus
   ```

4. Run the installer:

   ```sh
   ocnus install
   ```

   It links every mod and layout into Herdr, every skill into
   `~/.claude/skills` and the three phase profiles into `~/.claude/agents`, and
   refreshes Herdr if the app is open. It also makes
   `~/.config/ocnus/settings.json`, the model and effort each of the four
   profiles runs on, with every profile on Opus at `xhigh` effort (see
   [Agent settings](#agent-settings)). It is safe to re-run, and it never
   replaces a real file or someone else's link that is already there, or a
   settings file that is there.

   The app does not have to be open. With it closed, Herdr reads the links
   when it starts. Before Herdr has been opened, `install` does all of this
   but the mods and layouts, makes nothing in `~/.config/herdr-app`, and says
   so on a line of its own:

   ```
     waiting  mods and layouts: Herdr has not been opened yet. Open it once, then run: ocnus update
   ```

   Once Herdr has been opened, `ocnus update` links them.

5. Switch Herdr to the `default` layout, which holds ocnus's panels:
   press `ctrl-shift-l` until it shows. Herdr starts on its own layout, which
   has no Layout dropdown; on `default` the dropdown is at the top of the
   sidebar. It lists ocnus's other two layouts too, `vibe` and `showcase`.
   `vibe` shows no files, diffs or split terminals (see [The `vibe` layout](guide/layouts/vibe.md)), and has the dropdown in the same place: pick `default` there to come back.
   `showcase` places every mod ocnus ships,
   each in a block of its own, so that you can see each one working before
   you choose what to put in a layout of your own. It has the dropdown as
   well, where picking `default` goes back.

## Keeping a machine up to date

```sh
ocnus update
```

This reinstalls the latest ocnus through npm, links any mod, layout, skill or phase profile that is new, removes links to ones that were deleted or renamed, makes the settings file if it is missing, writes the dev profiles' subagents again on a clone (see [Agent settings](#agent-settings)), writes and loads again the launchd agent that wakes ocnus's watch on the merges when it has changed (see [Hand-offs](guide/hand-offs/merge-watch.md)), and refreshes Herdr so it re-reads everything, when the app is open.
As
`install` does, it leaves the mods and layouts waiting before Herdr has been
opened, and links them with the app open or closed once it has.

- **Check a machine:** `ocnus status` first says whether herdr-core,
  which runs each agent's terminal, is running. It asks herdr-core alone,
  never the app, so the app being closed is in order:

  | It says | When | Its exit code |
  |---|---|---|
  | `herdr-core running` | herdr-core answers. | not changed |
  | `herdr-core not running; ocnus starts it when a task needs it` | herdr-core does not answer. `task new` and `task start` start it. | not changed |
  | `problem`, that Herdr is not installed, with the line that installs it | `herdr-app` or `hc` is neither on your `PATH` nor in `~/.local/bin`. | non-zero |

  Then it lists each mod, layout, skill and phase profile and whether it is
  linked, and on a clone each dev profile's subagent and whether it is
  written. Before Herdr has been opened, each mod and layout is `waiting`,
  which is in order too, and a line says to open Herdr once, then run
  `ocnus update`. A settings file that is not valid settings is a
  problem it names.
  After the spaces, under `Watch on the merges: ocnus-merges, in herdr-core`, it shows ocnus's watch on the merges (see [Hand-offs](guide/hand-offs/merge-watch.md)), from the files it leaves and the hand-offs, and the launchd agent that brings it back after a restart.
  It never starts either one: it runs no terminal,
  starts no herdr-core and loads nothing into launchd. A card waits when its
  latest hand-off is the `pr` step's question.

  | It says | When | Its exit code |
  |---|---|---|
  | `watch`, `running`, how long ago its last pass began, and how many cards wait on their merge | herdr-core runs, and the watch began a pass in the last 3 minutes (`merges/.alive`). | not changed |
  | `watch`, `not running`, and that no card waits on its merge | No card waits, so nothing needs it but the half-hourly catch-up, which the launchd agent starts it for. | not changed |
  | `problem`, that the watch is not running, or has not begun a pass for how long, with how many cards wait, and to run `ocnus update` | Cards wait, herdr-core runs, and the watch has not begun a pass in the last 3 minutes. `update` wakes it. | non-zero |
  | `problem`, as above, saying that herdr-core is not running and to start it with `hc server start`, then run `ocnus update` | Cards wait, and herdr-core is not running. An update never starts it. With Herdr not installed, it says to install it instead. | non-zero |
  | `problem`, that `gh` needs signing in, with `gh`'s words, and to run `gh auth login` | Cards wait, and the watch's last pass, in the last 3 minutes, found `gh` signed out or its token refused (`merges/.gh`). | non-zero |
  | `note`, that the last pass could not ask GitHub, with `gh`'s words | Cards wait, and the watch's last pass, in the last 3 minutes, could not ask GitHub for another reason, such as the network. It asks again each minute. | not changed |
  | `launchd`, `written`, and the launchd agent's file | `~/Library/LaunchAgents/com.johngaynor.ocnus.merges.plist` is what `install` and `update` would write, given the `PATH` it has: `status` may run with another `PATH` than `update` did. | not changed |
  | `problem`, that the launchd agent is missing or out of date, and to run `ocnus update` | The file is not there, or differs in anything but its `PATH`, such as naming another `ocnus`. | non-zero |
  | `note`, that `launchctl` is not on this machine | The machine has no launchd, so the watch comes back after a restart only when a command wakes it. | not changed |

  Then it checks your Linear key (see [Seeing a space's cards](guide/seeing-a-spaces-cards.md)), by asking Linear whose it is, and says where the key is set and one of these:

  | It says | When | Its exit code |
  |---|---|---|
  | `works`, and whose the key is | Linear knows the key. | not changed |
  | `note`, that no Linear key is saved | Neither the env file nor your environment holds one. `task ls` and the Cards panel need one, and so does `task start` unless it is given the card's type and title; save one with `ocnus linear key`. Nothing is asked of Linear. | not changed |
  | `problem`, that Linear rejected the key | Linear does not know the key, or `LINEAR_API_KEY` does not hold a key at all. Make a new key in Linear and save it with `ocnus linear key`. | non-zero |
  | `note`, that the key was not checked, and why | Linear is out of reach, something between this machine and Linear answered for it, or `curl` or `jq` is not installed. It says nothing of the key, which may still work. Linear gets the 20 seconds every Linear command waits for it. | not changed |

  When the key works, a second line under it says whether the key can change
  cards. It is asked by a change to a card that cannot exist, which changes
  nothing: Linear refuses it to a key without Write permission, and tells a
  key with it that there is no such card. Nothing is asked about writing for
  any other key.

  | It says | When | Its exit code |
  |---|---|---|
  | `writes`, that the key can change cards | Linear said there is no such card. | not changed |
  | `problem`, that the key can read cards but not change them | Linear refused the change for want of Write permission. `task ls`, the Cards panel and `linear read` work, but `linear type`, `linear section`, `linear slices`, `linear block`, `linear move` and `linear new` fail, and the card skills fall back to the agent's own Linear tools. Make a key with Write permission in Linear and save it with `ocnus linear key`. | non-zero |
  | `note`, that this was not checked, and why | Linear went out of reach, something between this machine and Linear answered for it, or Linear's answer said neither. It does not say the key cannot change cards. | not changed |

  The key itself is never shown.

  Last, it says which account the agents `task new` and `task build` start
  run on, and whether an Anthropic API key is saved (see [Billing](#billing)),
  under `Billing:` and the settings file's path:

  | It says | When | Its exit code |
  |---|---|---|
  | `mode`, `subscription` or `api`, and what the agents run on | The settings file can be read. From one that cannot, a problem of its own, nothing is said of billing. | not changed |
  | `key`, that an Anthropic API key is saved, and in which file | One is saved in the env file. | not changed |
  | `key`, that none is saved, and the subscription needs none | None is saved, and billing is on the subscription. | not changed |
  | `problem`, that none is saved, so `task new` and `task build` stop before an agent starts | None is saved, and billing is on `api`. Save one with `ocnus billing key`, or go back with `ocnus billing subscription`. An `ANTHROPIC_API_KEY` you export is not a saved key. | non-zero |

  The Anthropic key is never shown either, and is not checked with Anthropic.
- **Remove one from a machine:** delete its link in `~/.config/herdr-app/mods`
  or `layouts`. The next `ocnus update` will link it again, so remove it
  from the repo to drop it everywhere.
- **A folder left behind on a clone:** a mod is linked only while its folder
  has a `mod.json`, and a skill only while its folder has a `SKILL.md`; a
  folder without one is not linked, and `ocnus status` does not list it.
  When a mod is renamed or removed upstream, `git pull` can leave its folder
  behind, holding only the `jsconfig.json` and `gpui-kit.d.ts` that
  `herdr-app check` writes and git ignores. `ocnus update` removes that
  mod's link and says so, and leaves the folder, which you can delete by
  hand. A machine installed through npm never has one, since npm replaces
  the whole package.
- **Herdr updates itself:** it replaces its own shipped mods and layouts on
  every start and leaves ours alone, because ours have different names. That
  is why the Ocnus spaces panel is the `ocnus-spaces` mod: `spaces` is
  Herdr's own, a real folder in `~/.config/herdr-app/mods`, which
  `ocnus update` leaves as it is.
- **Something broke the window:** `ctrl-alt-shift-escape` always returns Herdr
  to its own `main` layout.

## Spaces

A space is a group of repos that opens in Herdr as one space, the word Herdr
uses for it too. Only the template is in this repo. Your own spaces are in
`~/.config/ocnus/spaces` (`OCNUS_HOME` picks another
`~/.config/ocnus`), one folder each:

| In a space's folder | What it is |
|---|---|
| `SPACE.md` | What the space is and what belongs in each repo. You write this. |
| `repos` | One repo path per line. `ocnus space add` writes it; you can edit it. |
| `teams` | The keys of the space's Linear teams, one per line, `#` for comments. `ocnus space team` writes it; you can edit it. See [Seeing a space's cards](guide/seeing-a-spaces-cards.md). |
| `links/` | Generated: a link to each repo, named after its folder. |
| `tasks/` | One folder per task, holding a worktree of each repo. See [Tasks](#tasks). |
| `CLAUDE.md`, `AGENTS.md` | Generated: links to `SPACE.md`, so an agent started in the space reads it. |

A machine set up before keeps `~/.config/ocnus/projects` and `PROJECT.md`.
While it has no `spaces` folder, ocnus finds its spaces there, makes a
new one there too and moves nothing. Each of those spaces has its doc under
that name, and its `CLAUDE.md` and `AGENTS.md` link to it.

- **Make one:** `ocnus space new <name>`, then
  `ocnus space add <name> <path>` for each repo. The repo must already
  be cloned on this machine. Paths after the name add those repos as the
  space is made: `ocnus space new <name> <path>...`. Every one is
  checked first, and a path that is not a repo stops it with nothing made.
- **Make one in Herdr:** click the `+` at the top of the Ocnus spaces
  panel (on the `default`, `showcase` and `vibe` layouts) and choose a
  repo's folder. The New space dialog suggests a name from the folder,
  lists the repo, and can add more. Create makes the space with `ocnus space new` and shows it;
  whatever the command refuses (a name in use, a folder that is not a repo)
  is shown in the dialog.
- **Open it:** `ocnus space open <name>` rebuilds the links and shows
  the space in Herdr, making Herdr's space for it if it is not open. Herdr's
  space has the space's folder as its folder.
  A Herdr space with that folder is the space's; failing that, so is the one holding a terminal that herdr-core labels `ocnus.space=<name>`, as the app's space for agents started while it was closed does (see [Writing the card up](guide/writing-the-card-up/the-tab-and-its-terminal.md)), so the space does not get a second one.
  That second look needs `jq`. The app has to be open: with it
  closed, `space open` says to open Herdr and run it again, and changes
  nothing, not even the links.
- **List them:** `ocnus space ls`. `--json` prints the same list as
  JSON, under the key `spaces`, with each space's folder; the Ocnus
  spaces, Cards and Steps panels read it.
- **Check them:** `ocnus status` reports a repo that has moved or gone,
  and a `SPACE.md` that is still the template. Delete the template's first
  line once you have filled it in.
- **Remove a repo:** delete its line from `repos`; the next `open` drops its
  link. To remove a space, close it in Herdr and delete its folder.
- **The linked repos are shared.** A repo in two spaces is the same clone
  in both, so switching branches in one changes it in the other.

## Tasks

- [Finishing a task](guide/finishing-a-task.md)
- [Hand-offs](guide/hand-offs/overview.md)
- [Hand-offs: Claude Code sessions](guide/hand-offs/sessions.md)
- [Hand-offs: ocnus's watch on the merges](guide/hand-offs/merge-watch.md)
- [Hand-offs: permission prompts](guide/hand-offs/permission-prompts.md)
- [Hand-offs: stuck and stopped agents](guide/hand-offs/stuck-agents.md)
- [Hand-offs: `task asks`](guide/hand-offs/task-asks.md)
- [Hand-offs: `task brief`](guide/hand-offs/task-brief.md)
- [Hand-offs: `task events`](guide/hand-offs/task-events.md)
- [Hand-offs: `task log`](guide/hand-offs/task-log.md)
- [Hand-offs: the setting's approvals](guide/hand-offs/setting-approvals.md)
- [Hand-offs: the starts](guide/hand-offs/starts.md)
- [Hand-offs: the store and the panels](guide/hand-offs/store-and-panels.md)
- [Hand-offs: what each step used](guide/hand-offs/usage-per-step.md)
- [Hand-offs: your answers and `task answer`](guide/hand-offs/task-answer.md)
- [Putting the write-up away](guide/putting-the-write-up-away.md)
- [Research cards](guide/research-cards.md)
- [Seeing a space's cards](guide/seeing-a-spaces-cards.md)
- [Starting the work](guide/starting-the-work/overview.md)
- [Starting the work: holding a blocked card](guide/starting-the-work/holding-a-blocked-card.md)
- [Starting the work: moving the card](guide/starting-the-work/moving-the-card.md)
- [Starting the work: setup](guide/starting-the-work/setup.md)
- [Starting the work: targets and worktrees](guide/starting-the-work/targets-and-worktrees.md)
- [Starting the work: the branch name](guide/starting-the-work/the-branch-name.md)
- [Starting the work: the tab and the agent](guide/starting-the-work/the-tab-and-agent.md)
- [Tasks](guide/tasks.md)
- [The chain](guide/the-chain.md)
- [Writing the card up](guide/writing-the-card-up/overview.md)
- [Writing the card up: the approval](guide/writing-the-card-up/the-approval.md)
- [Writing the card up: the checks](guide/writing-the-card-up/the-checks.md)
- [Writing the card up: the skills and Linear](guide/writing-the-card-up/the-skills-and-linear.md)
- [Writing the card up: the tab and its terminal](guide/writing-the-card-up/the-tab-and-its-terminal.md)
- [Writing the card up: the write-up agent](guide/writing-the-card-up/the-write-up-agent.md)

## The Brainstorm chat

Each space has one or more Brainstorm chats: Claude chats of its own, each its own conversation, outside the card flow, where you think out loud, ask about the space's code, and have an idea made into a Linear card.
On the `vibe` layout they are in the Brainstorm place, under the card list, as a row of tabs, and you type to the one that shows and read its answers there.

```sh
ocnus brainstorm <space> [--new | --close <chat>] [--json]
ocnus linear new <space> [--team <team>] [--json] <title>   # the description on stdin
```

- **It starts by itself.**
  The `brainstorm` mod draws the place's header, `Brainstorm`, then, while the chat shows under it, the space and `Claude · not in the card flow`.
  For the space that is showing, it runs `ocnus brainstorm <space> --json`, which finds the space's chats in herdr-core, or starts one there when none is running, and lists each, in the order of their tabs, with its ID, its terminal and its name, as `{"space":"demo","chats":[{"id":"ch…","terminal":"t9","name":"Chat 1"}]}`.
  The mod asks again when another space is shown, every 6 seconds after, and at once when Herdr no longer lists one of the chats' terminals live.
  So a chat starts the first time the space is shown, with no command or click, and again within seconds once the last one has ended, such as when you `/exit` it or the machine restarts.
- **Several chats, in tabs.**
  Under the header line, the mod draws the space's chats as a row of tabs, in the order they started, each with its name and an ×, the one that shows marked, and `+` after them.
  The tabs are in a strip that scrolls across, so `+` stays in view however many there are, and on `vibe` the header is 80px: its line over the row of tabs.
  Each chat is named `Chat` and the lowest number no other open chat of the space has, so the chat started beside `Chat 1` and `Chat 3` is `Chat 2`.
  A click on a tab shows its chat at once, with its conversation as you left it, and what you type goes to the chat that shows.
  `+` runs `ocnus brainstorm <space> --new`, which starts another chat beside the ones running and lists them all, the new one last, and the new chat shows.
  × runs `ocnus brainstorm <space> --close <chat>`, with the chat's ID, which ends that chat at once and for good: one that waits for you is sent `/exit`, and killed only when it still runs 5 seconds later, and one that is busy is killed.
  A draft you have not sent does not hold × up: hc holds `/exit` back while the chat's input has one, as long as a minute after your last key, and the chat is killed once its 5 seconds are up, draft and all.
  Its tab goes at once, and when it was the chat that showed, the tab beside it shows, to its right or else to its left, as it does for a chat that has ended another way, by `/exit` or with its Herdr tab closed.
  Closing the last chat starts a new `Chat 1` in its place within seconds.
  The mod keeps which chat shows in each space while Herdr runs, so coming back to a space shows the chat that showed there.
  `--close` refuses a chat that is not the space's, and one that will not end, which is listed again, and says why.
- **Each chat stays.**
  Each chat is the harness, run in herdr-core, in the space's folder, named `brainstorm-<space>` for `Chat 1` and `brainstorm-<space>-<n>` for `Chat <n>` after it, so that `hc attach <name>` shows it in a terminal too, and labelled `ocnus.brainstorm=<space>` and `ocnus.brainstorm.chat=<ID>`, with its own ID.
  herdr-core lets
  one live terminal hold a name, so two runs at once start one chat between
  them, and the second says which one it is.
  The chats keep running while you show another space, switch to another layout or close the Herdr app, so coming back shows each conversation as you left it.
  It runs in your login
  shell, which hands over to it, and without `--keep`, so its terminal ends
  when it does, and a live terminal with its label is always the chat.
  Herdr turns core keep on for a terminal it takes into a tab, which would bring a bare shell back under the chat's label after a restart, so `ocnus brainstorm` turns it off again each time it finds the chat.
  A
  chat that has ended is gone with its conversation, and the one started in
  its place is new.
  `ocnus brainstorm` keeps a record of each space's open chats in its hand-off store, in the order they started, with each one's number and the Claude session it started with, so that each answer lists the same chats, in the same order and with the same names.
  A chat is started before it is recorded, so a record whose chat no longer runs is of one that has ended, and is dropped.
- **Each runs in a tab of the space, named Brainstorm.**
  Herdr's agent block shows only a terminal the app shows in a tab, so each chat's terminal has Herdr's own labels, `herdr.space` and `herdr.tab`, which make the app show a terminal it did not start as a tab of that space, as it shows an agent started while the app was closed.
  Each chat's tab is new, in the open Herdr space whose folder is the space's, or, with none open, in the one the space's terminals are in already, or else in a new one.
  The label `ocnus.tab=Brainstorm` has the `names` mod name the tab Brainstorm.
  A chat that runs in no tab, as one started before the chat had a tab, is moved into one with its conversation: each time `ocnus brainstorm` finds it so, it gives it the labels of a new Brainstorm tab.
  A chat that runs with no chat label, as one started before a space had several, is given one with a new ID, and recorded with the lowest number free.
  On `default` and `showcase`, Herdr's tab bar shows a tab named Brainstorm for each chat, and closing one ends that chat; once none is left, `vibe` starts one again the next time it shows the space.
- **Herdr's agent block shows it.** Under the header, `vibe` has the block
  `brainstorm-chat`, `{ "agent": "focused" }`, the one kind of block that
  shows a terminal picked while the app runs.
  The mod has it show the chat whose tab is marked, with `agent.focus`, shows the block once it shows that chat, and hides it whenever it would show anything else, such as while another space's chats are being found, so the place never shows a card's agent.
  The block
  starts hidden, in `vibe.json`. On a layout with no `brainstorm-chat`
  block, such as `showcase`, the mod draws its header alone, with a line
  saying the chat shows on the `vibe` layout, and runs neither
  `ocnus brainstorm` nor any Herdr command.
- **What it is told.** It starts with no first message, and with
  `prompts/brainstorm.md` added to its system prompt
  (`--append-system-prompt=`), with the space's name, its repos and their
  paths, and its teams filled in. That says it is the space's Brainstorm
  chat, where you think out loud; that it reads the repos and never changes
  them, since they are the copies every task's worktree is made from; that
  it is not a card's agent, so it has no card, records no hand-off and runs
  no `sdlc-` skill; how it makes a card; and that `ocnus space ls` and
  `ocnus space team <space>` give the repos and teams as they are now. It
  may read each of the space's repos that is on this machine (`--add-dir=`),
  and has none of Claude Code's tools that change files
  (`--disallowedTools=Edit,Write,NotebookEdit`).
- **It makes a card only when you ask for one**, with `ocnus linear new`:
  the title is one argument, and the description, of what is wanted and why,
  is on stdin. The card goes in the space's team, or, in a space with
  several, in the one you name, which the chat passes with `--team`, and in
  its Backlog: the status of the backlog kind that comes first in the team's
  order. The command needs a Linear key with Write permission, saved with
  `ocnus linear key`. It reads back what Linear made, then prints the card's
  ID, status, title and link, or with `--json` one line,
  `{"id":"ABC-130","title":"…","status":"Backlog","url":"…"}`, and the chat
  gives you the ID and the link. It makes nothing, and says why, for a space
  with no team, one with several and none named, a team that is not the
  space's, no title or no description, a team with no status of the backlog
  kind, no key, or Linear out of reach. The chat then tells you what it said,
  and tries no other way. A card it made is like any card nobody has
  started: `task ls` lists it under Backlog, and the Cards panel shows it
  with Start the next time it reads the cards.
- **It is no task and no agent.**
  It has no card, records no hand-off and no start, and its terminal has neither of the labels that make an agent's: `ocnus.space` and `ocnus.card`.
  Everything that lists or counts agents asks herdr-core for a space's terminals by `ocnus.space`, or finds a card's tab among the space's tabs by the card's ID, which Brainstorm never is, so `task log`, the card list, Needs you, Steps, the Step counts section, the Cards panel and `ocnus host` read the same with it running, and the recorder does not count it.
  Starting it
  wakes neither the recorder nor ocnus's watch on the merges.
- **It runs on your own model and effort**, with no phase profile: the
  model, effort, tools and MCP servers Claude Code has for you. It follows
  the billing setting, as the agents do (see [Billing](#billing)), and its
  status line saves the usage limits for the Usage section, as an agent's
  does, but adds nothing to the cost file, since it has no card. Another
  harness, set with `OCNUS_HARNESS`, is started as it is, with none of these
  flags.
- **When there is no chat, the header says why**, in place of the space's
  line: `This space is not an ocnus space.`, or what `ocnus brainstorm`
  said, such as that herdr-core is not running or that the harness is not on
  your PATH.
  The header shows the space's line only while the block shows the chat.
  Until then it says `Opening the chat…`, and once 6 seconds have passed without the chat, why, naming the chat's terminal and `hc attach <terminal>`, which shows it: that Herdr has not put the chat in a tab of this space, or that Herdr's agent block does not show it.
  The rest of the layout works as before.
- **A worktree's copy of ocnus refuses both commands**: `brainstorm` starts a chat and records the chats it finds, and with `--new` or `--close` starts or ends one, and `linear new` makes a card.

## Agent settings

Each of the four profiles you can set, `write-up`, `build` and the two dev profiles, runs on a model and an effort of its own, kept in `~/.config/ocnus/settings.json` (`OCNUS_HOME` picks another `~/.config/ocnus`).
It is not Herdr's `settings.json`, nor Claude Code's.
The research phase profile, `ocnus-research`, has none of its own: it runs on the `write-up` profile's.

```sh
ocnus profile ls [--json]
ocnus profile set <profile> <model|effort> <value>
```

| Profile | Kind | What starts on it | How the values reach it |
|---|---|---|---|
| `write-up` | phase profile | the agent `task new` starts, for the write-up phase, or with `ocnus-research` for a research card | `--model=` and `--effort=` on its `claude` command |
| `build` | phase profile | the agent `task build` starts, for the build phase | the same |
| `reviewer` | dev profile | the `ocnus-reviewer` subagent, for work on ocnus itself | written into its file in `~/.claude/agents` |
| `verifier` | dev profile | the `ocnus-verifier` subagent, the same | the same |

- **`install` makes the file**, with every profile on Opus at `xhigh` effort,
  and `update` makes it again when it is missing. Neither changes a file that
  is there, even one that is not valid settings.
- **`profile ls` shows each profile's model and effort**, and what starts on
  it. `--json` prints them as one line for programs, with the models and
  efforts there are to choose from; the settings button reads it.
- **`profile set` changes one value**, and the file then holds it. It takes a
  model that is one of claude's aliases (`fable`, `opus`, `sonnet`, `haiku`)
  or a full model name like `claude-opus-5-5` or `claude-opus-5-5[1m]`, an
  effort of `low`, `medium`, `high`, `xhigh` or `max`, and one of the four
  profiles. Anything else is refused, saying what it takes, and the file is
  left as it was. With no file yet, it makes one that names every profile.
- **The next agent starts with it.** A change reaches the next `task new` or
  `task build`, not an agent that is already running. `--model=` and
  `--effort=` beat the phase profile's own `model:` and your own Claude Code
  settings; only `CLAUDE_CODE_EFFORT_LEVEL` beats the effort.
- **A profile or a value the file leaves out is Opus at `xhigh`**, and so is
  every profile when there is no file.
- **A file that is not valid settings stops `task new` and `task build`**
  before an agent starts, and says what in it is wrong: not JSON, a profile
  that is not one of the four, or a model or effort it does not take.
  `profile ls` and `profile set` stop the same way, and `ocnus status`
  reports it as a problem. Fix the file, or move it aside to go back to the
  defaults.
- **The dev profiles, the reviewer and the verifier, are written, not
  linked.** A subagent runs on the model and effort in its own file, and the
  Agent tool cannot give it an effort. So a clone of ocnus writes
  [../.claude/profiles/](../.claude/profiles/)`ocnus-reviewer.md` and
  `ocnus-verifier.md` into `~/.claude/agents`, with `model:` and
  `effort:` from the settings file and a comment naming the source, at
  `install`, at `update`, and at each `profile set` for one of them. It
  replaces or removes only a file with that comment: one of your own of the
  same name is left alone, and named. `ocnus status` lists each as
  `written`, `stale`, `missing` or `skipped`. Their names start with
  `ocnus-`, so they do not take the place of a `reviewer` of your own. An
  npm install writes neither, since only a clone works on ocnus.
- **It needs `jq`.** Without it `profile` stops and says so, and `task new`
  and `task build` stop only when there is a file to read.
- **Another harness**, named by `OCNUS_HARNESS`, starts with no model or
  effort, as before, and the file is not read.

### Archiving merged cards

The settings file also says whether a merged card is archived in Linear, as
`"archive": true` or `false` beside `"profiles"`. Linear's free plan makes no
new card once 250 are not archived, and a done card stays in its team's lists
until Linear's own auto-archive takes it, months later.

```sh
ocnus linear archive [on|off|--json]
```

- **It is off until you turn it on.** With no `"archive"` in the file, or no
  file, archiving is off, and `install` and `update` never write one. With it
  off, a merged card stays in Done, and the merge asks Linear nothing more.
- **`linear archive` says whether it is on.** `--json` prints the same as one
  line for programs, with the file it is kept in:
  `{"file":"…/settings.json","archive":false}`, so a mod can read it.
- **`linear archive on` and `linear archive off` set it**, and leave the
  profiles as they are. Anything else is refused, saying what it takes, and
  the file is left as it was. With no file yet, `on` or `off` makes one that
  names every profile on the defaults. An `"archive"` that is not `true` or
  `false` makes the file not valid settings, which `linear archive`,
  `profile`, `task new`, `task build` and `ocnus status` all say.
- **With it on, recording a merge archives closed cards.** Once the merge's
  hand-off has moved the card to Done, the card is archived, and then every
  other card of the space's teams that is in a completed or canceled status,
  such as Done, Canceled or Duplicate. Each is one `issueArchive` call, without
  `trash`: an archived card still opens by its ID, and can be restored from its
  team's archive. Every page of closed cards is listed before one is archived,
  up to 50 pages of 100; past that, the next merge archives the rest.
- **A sliced card is archived with its slices, once all are closed.** A card
  with a parent or sub-issues belongs to a family: the parent and its
  sub-issues. Since archiving a card archives its sub-issues with it, a family
  is archived only when the parent is closed and is no one's sub-issue, every
  one of its sub-issues is closed and has none of its own, and it has at most
  50 of them. Then each slice is archived, and then the parent. The merged
  card's family is asked about after the merge's moves, so the merge of a
  parent's last open slice, which closes the parent, archives the whole
  family. The other closed cards are taken a family at a time: Linear is
  asked about each family once, in one more question, however many of its
  cards are listed, and a slice whose parent is open is left without asking.
  A family that stays has a note for each of its cards listed, saying why,
  such as `ABC-20 was not archived in Linear: it has 1 of its 2 slices still
  open (ABC-21)`.
- **Archiving never stops the merge.** The hand-off is recorded first, and a
  card that is not archived is a note on stderr naming it and why: no Linear
  key saved, a key without Write permission, Linear out of reach, a card
  that is not in a closed status, or a family with a card still open. The
  first call Linear refuses or cannot answer ends the archiving for that
  merge, naming the card it was on, even part way through a family, since
  every card after it would fail the same way, and the next merge goes on
  with it. A last line says how many other closed cards were archived,
  counting each card of a family.
- **In Herdr, the settings button shows it and turns it on or off** with a click, through these commands (see [The settings button](guide/mods/agent-settings.md#the-settings-button)).
- **In a worktree**, `./cli/ocnus linear archive`, alone or with `--json`,
  reads as the installed copy does; `on` and `off` are refused.

### Test runs one at a time

The settings file also says how the runs of ocnus's own tests on this
machine, `npm test` in a clone of ocnus or a worktree of one, use its
processors, as `"tests": "share"` or `"queue"` beside `"profiles"`.

```sh
ocnus tests [share|queue|--json]
ocnus tests ls [--json]
```

- **They share until you choose otherwise.** With no `"tests"` in the file,
  or no file, the runs share, and `install` and `update` never write one.
  Sharing, runs going at the same time run one case per processor between
  them, through `test-runs` in `~/.config/ocnus`.
- **`tests` says which is set.** `--json` prints the same as one line for
  programs, with the file it is kept in:
  `{"file":"…/settings.json","tests":"share"}`, so a mod can read it.
- **`tests share` and `tests queue` set it**, leaving the profiles and
  `"archive"` as they are. Anything else is refused,
  naming both, and the file is left as it was. With no file yet, either makes
  one that names every profile on the defaults. A `"tests"` that is not
  `"share"` or `"queue"` makes the file not valid settings, which `tests`,
  `profile`, `linear archive`, `task new`, `task build` and `ocnus status`
  all say.
- **With `queue`, a run waits its turn.** A run that starts while another is
  going prints that it is waiting, and how many runs are ahead of it, again
  each time that number changes, and starts no case until none that started
  before it is going. Then it takes the processors as a run that shares does,
  so that alone it has them all. Runs that wait start in the order they
  started, and a run with `OCNUS_TEST_JOBS` set waits its turn too, then
  runs that many cases at a time.
- **A run stopped part-way lets the next one start.** After Ctrl-C, the run
  waiting behind it starts at once, though a case the stopped run had going
  runs to its end and keeps its processor until then. After `kill -9`, the
  run waiting finds that the one ahead has gone, and starts.
- **Each run reads the setting as it starts**, with `jq` alone, so a run that
  is already going, or waiting, keeps to what it started with. A run that
  does not find `"queue"` there, with no file, no `jq` or a file that is not
  valid settings, shares.
- **`tests ls` lists the runs going**, from `test-runs` in
  `~/.config/ocnus`, in the order they started, which is the order the
  waiting ones get their turns, under the setting's sentence as `tests` says
  it. A line names its run's card, such as `LAB-241`, when the run was
  started in a task's folder, in a worktree there or in the folder itself,
  and its folder's name otherwise, such as `ocnus` for a clone. Then it says
  how the run is going, in one of four words: `sharing` the processors,
  `waiting` its turn, `its turn`, for the first run going with `queue`,
  which has the processors, or `OCNUS_TEST_JOBS`, for a run with that set.
  Last come how long ago the run started, its wait for a turn included, such
  as `13m 02s ago`, and how many processors it holds now out of the
  machine's, such as `5/10 processors`: one for each case it has going, so a
  run with `OCNUS_TEST_JOBS` set can hold more than there are.
- **`old mode` marks a run started before the switch** that still goes the
  way it started, since a run reads the setting only as it starts. With
  `queue`, it is a run sharing the processors, or running with
  `OCNUS_TEST_JOBS`, beside a run that started before it; with `share`, a run
  still waiting its turn. A run that waited its turn under `queue` and now
  has the processors reads `its turn`, and is not marked. The mark changes
  nothing: it says why a run still shares, or waits, after the switch.
- **With no run going, `tests ls` says so in one line**, with the setting's
  sentence. A run whose process has gone, as after `kill -9`, has no line,
  and its entry stays in the pool until a test run removes it: `tests ls`
  only reads. When it cannot read the settings or the pool, or has no `jq`,
  it says why in one line, as `tests` does, and exits non-zero.
- **`tests ls --json` prints the same as one line** for programs:
  `{"file":"…/settings.json","tests":"queue","cpus":10,"note":null,"runs":[…]}`,
  with `note` `"No test runs going"` when there are none. Each run is
  `{"number","pid","name","card","folder","state","doing","mark","tip","age","slots","holds"}`:
  `card` is null outside a task, `state` is `share`, `wait`, `jobs` or
  `turn`, and `doing` gives its words, `mark` is `"old mode"` or null, and
  `tip` says what the mark means, `age` is how long ago the run started, as
  text, and `holds` is its `slots` out of `cpus`, such as `"5/10"`.
  The Test runs section draws it (see [The Test runs section](guide/mods/test-runs.md#the-test-runs-section)).
- **In Herdr, the settings button shows it and switches it** between share and queue with a click, through these commands (see [The settings button](guide/mods/agent-settings.md#the-settings-button)).
- **In a worktree**, `./cli/ocnus tests` and `./cli/ocnus tests ls`, each
  alone or with `--json`, read as the installed copy does; `share`, `queue`
  and `run` are refused.
- **`tests run <command>` is something else**: it runs a test command,
  whole suite or part, in any repo, and records the test run in the host's
  readings while recording is on (see [Recording the host](#recording-the-host)).
  The build phase's skills run every test command through it. A run of
  `npm test` through it shares the processors, or waits its turn, as it
  does run alone.

### The breakdown approval

The settings file also says whether breakdown, the last step of the write-up
phase, asks you to approve each card, as `"approval": {"breakdown": true}` or
`false` beside `"profiles"`. It is an object so that a later approval gets a
key beside `breakdown`.

```sh
ocnus approval [--json | --breakdown on|off]
```

- **It is on until you turn it off.** With no `"approval"` in the file, or no
  file, or an `"approval"` that leaves `breakdown` out, it is on, and
  `install` and `update` never write one.
  With it on, breakdown asks you to approve the card and waits for your answer, as in [Writing the card up](guide/writing-the-card-up/the-approval.md).
- **`approval` says whether it is on.** `--json` prints the same as one line
  for programs, with the file it is kept in:
  `{"file":"…/settings.json","approval":{"breakdown":true}}`.
- **`approval --breakdown off` and `approval --breakdown on` set it**, and
  leave the profiles, `"archive"` and `"tests"` as they are. Anything else is
  refused, saying what it takes, and the file is left as it was. With no file
  yet, either makes one that names every profile on the defaults. An
  `"approval"` that is not an object, that names an approval other than
  `breakdown`, or whose `breakdown` is not `true` or `false`, makes the file
  not valid settings, which `approval`, `profile`, `linear archive`, `tests`,
  `task new`, `task build` and `ocnus status` all say.
- **With it off, breakdown approves a card it has no doubt about.**
  `sdlc-breakdown` runs `ocnus approval --json` when it gets to the
  approval, so the setting as it is then is the one it goes by, not the one
  when the card was started.
  With it off, it writes the Breakdown, makes the sub-issues when the card is sliced, records its `done` hand-off as an approval, whose summary and `approved: setting` line say the setting gave it (see [Hand-offs](guide/hand-offs/setting-approvals.md)), and runs `ocnus task start` itself, without asking.
  Recording it moves the card
  as your approval does. `task handoff` refuses that line while the approval
  is on, so a card the setting did not approve cannot be logged as one.
- **A doubt still waits for you.** With it off, breakdown still asks, and
  waits, when it has a doubt to raise: a card it cannot cut that is large, one
  with more than six slices, which looks like several cards, or a sub-issue
  that looks too big to stay one piece. The questions define and plan ask
  earlier in the write-up wait for you too. When breakdown cannot read the
  setting, such as when the file is not valid settings, it asks you, and
  says why.
- **In Herdr, the settings button shows it and turns it on or off** with a click, through these commands (see [The settings button](guide/mods/agent-settings.md#the-settings-button)).
- **In a worktree**, `./cli/ocnus approval`, alone or with `--json`,
  reads as the installed copy does; `--breakdown on` and `--breakdown off`
  are refused.

### Billing

The settings file also says which account every agent `task new` and
`task build` start runs on, as `"billing": "subscription"` or `"api"` beside
`"profiles"`: your Claude subscription, or an Anthropic API key you save for
ocnus. Claude Code sessions you start yourself keep their own login
either way.

```sh
ocnus billing [--json | api | subscription]
ocnus billing key
```

- **It is the subscription until you choose otherwise.** With no
  `"billing"` in the file, or no file, it is the subscription, and `install`
  and `update` never write one. On the subscription, `claude` starts through
  `env -u ANTHROPIC_API_KEY -u ANTHROPIC_AUTH_TOKEN`, so it runs on the
  subscription you signed in to with `/login` (see
  [ocnus's variables](#ocnuss-variables)).
- **`billing key` saves an Anthropic API key**, as the line
  `ANTHROPIC_API_KEY=…` in ocnus's env file, as `linear key` saves the
  Linear key: it asks for the key without showing it, or reads it from stdin,
  and never takes it as an argument. Every other line of the file is kept,
  and the file is left readable by you alone. A linked env file, or one in a
  git repo, is left alone, and it says which line to add yourself. It takes
  only a key that starts `sk-ant-`, followed by letters, digits, `-` and `_`,
  and does not check it with Anthropic.
- **`billing` says which is set**, and whether a key is saved, never the key
  itself. `--json` prints the same as one line for programs, with the file it
  is kept in: `{"file":"…/settings.json","billing":"subscription","key":true}`.
- **`billing api` and `billing subscription` set it**, and leave the
  profiles, `"archive"`, `"tests"` and `"approval"` as they are. Anything else
  is refused, saying what it takes, and the file is left as it was. With no
  file yet, either makes one that names every profile on the defaults.
  `billing api` with no key saved says that `task new` and `task build` stop
  until one is. A `"billing"` that is not `"subscription"` or `"api"` makes
  the file not valid settings, which `billing`, `profile`, `linear archive`,
  `tests`, `approval`, `task new`, `task build` and `ocnus status` all
  say.
- **On `api`, the agent runs on the saved key.**
  `claude` starts with `--settings={"hooks":{…},"apiKeyHelper":"OCNUS_HOME='…' '<repo>/cli/ocnus' billing key --print","statusLine":{…}}` after its profile's flags: one `--settings=` holds the helper, the `statusLine` (see [The Usage section](guide/mods/usage.md#the-usage-section)) and the hooks: the one behind the agent's permission prompts and, while the host is recorded, those that mark its time.
  Claude Code runs the helper to get the key, and
  takes a key from it ahead of the `/login` sign-in, so its `/status` shows
  the API key, and it starts without asking whether to use it. The key is in no argument given to `claude`, `hc` or
  `herdr-app`, and in no agent's environment: `billing key --print` prints it
  to Claude Code alone, read from the env file. `env` still keeps an exported
  `ANTHROPIC_API_KEY` or `ANTHROPIC_AUTH_TOKEN` out, since either would come
  before the helper.
- **On `api` with no key saved, `task new` and `task build` stop** before an
  agent starts, and say to run `ocnus billing key`.
- **A change reaches the next agent started.** One already running keeps the
  account it started on: the helper prints the saved key whatever is set when
  Claude Code asks, and an agent started on the subscription has no helper.
  What its session uses is recorded as on the account it started on, so
  `task log` says which each cost is: at API prices, or spent on the key.
- **The profiles' model and effort hold either way.** The
  `ocnus-reviewer` and `ocnus-verifier` subagents bill as the session
  they run in. Another harness, named by `OCNUS_HARNESS`, starts as it
  always has.
- **A Claude Code signed in to a Console API key** with `/login` uses that key
  whatever billing says, since Claude Code takes it ahead of anything
  ocnus sets.
- **`ocnus status` shows it**, below the Linear key: which is set, and
  whether a key is saved. On `api` with no key saved, it lists that as a
  problem, saying to run `ocnus billing key`, and exits non-zero (see
  [Keeping a machine up to date](#keeping-a-machine-up-to-date)).
- **In Herdr, the settings button shows it and switches it** between subscription and API key with a click, through `billing subscription` and `billing api` (see [The settings button](guide/mods/agent-settings.md#the-settings-button)).
  The key is
  saved in a terminal, with `ocnus billing key`: the button never asks
  for it. Switched to API key with no key saved, the next `task new` or
  `task build` stops until one is, and `ocnus status` says so.
- **In a worktree**, `./cli/ocnus billing`, alone or with `--json`, reads
  as the installed copy does; `api`, `subscription`, `key` and `key --print`
  are refused.

### Starting blocked cards

The settings file also says whether the chain is on, as `"chain": true` or `false` beside `"profiles"`: whether ocnus's watch starts each card once the cards that block it are done (see [The chain](guide/the-chain.md)).

```sh
ocnus chain [on|off|--json]
```

- **It is on until you turn it off.** With no `"chain"` in the file, or no
  file, it is on, and `install` and `update` never write one.
- **`chain` says whether it is on.** `--json` prints the same as one line for
  programs, with the file it is kept in:
  `{"file":"…/settings.json","chain":true}`.
- **`chain off` and `chain on` set it**, and leave the rest of the file as it
  is. Anything else is refused, saying what it takes, and the file is left as
  it was. With no file yet, either makes one that names every profile on the
  defaults. A `"chain"` that is not `true` or `false` makes the file not
  valid settings, which every command that reads the file says, and
  `ocnus status` too.
- **With it off, the watch starts no card.** After a merge, it asks Linear
  nothing about the cards the merge frees, and it runs no half-hourly
  catch-up. A card `task start` held waits in Todo until you start it, and
  `task start` says so as it holds one. `ocnus task ready <space>` still
  starts every ready card when you run it. Turned on again, the watch's next
  catch-up, once its last one is half an hour old, starts what became ready
  meanwhile.
- **The watch reads the setting at each merge and at each pass**, so a change
  holds from the next one.
- **In Herdr, the settings button shows it as Start blocked cards**, and turns it on or off with a click, through these commands (see [The settings button](guide/mods/agent-settings.md#the-settings-button)).
- **In a worktree**, `./cli/ocnus chain`, alone or with `--json`, reads
  as the installed copy does; `on` and `off` are refused.

## Recording the host

ocnus can keep a record of how hard the host, the machine it runs on,
works while its agents are open. Then whether the machine holds the work
back can be read afterwards, without watching it happen. It is off until you
turn it on, and works on macOS only.

```sh
ocnus host                    # whether recording is on, and what it has
ocnus host on                 # turn recording on
ocnus host off                # turn it off, and delete every reading
ocnus host report [<period>]  # the host's numbers and the work summed up, and where the steps' time went
ocnus host report --card <space> <card> --json  # what the host recorded while each of a card's steps ran, as JSON for programs
ocnus tests run <command>     # run a test command, and record the test run
```

- **On and off.** `host on` makes `~/.config/ocnus/host/`, with the
  readings in `readings.db` there, and recording is on while that folder is
  there. It checks first that the machine is a Mac, and that `sqlite3`, `jq`
  and Herdr's `hc` are installed. `host off` stops the recorder and deletes
  the folder, every reading with it, each agent's share and the work it
  names, the test runs and their shares, and the marks of the agents' time,
  their splits and the waits on the model, included. The hand-offs are kept elsewhere, in `ocnus.db`, so
  `host off` never touches one. Each says so when recording is already on
  or off.
- **The recorder** is one terminal in herdr-core, called `ocnus-host`,
  running `ocnus host record`. `hc attach ocnus-host` shows it.
  `host on`, `task new`, `task start` and `task build` start it while
  recording is on, so it starts with the first agent. hc lets one live
  terminal hold a name, so there is never a second one. An agent never waits
  on it: when it cannot start, the agent starts anyway, and nothing is said.
  Its terminal has no `herdr.space` label, so the Herdr app never shows it as
  a tab, and no parent, so it goes on when the tab that started it closes.
- **Only while an agent is open.** Before each reading it asks herdr-core for
  the terminals labelled with one of your spaces, and counts an agent open
  while its terminal's shell has a child: once the agent ends, its tab holds
  a login shell alone. With none open, it exits without a reading. It also
  exits when the host folder has gone, and when `hc kill` hangs it up.
- **Ocnus's agents apart from the rest.** Every process under a
  terminal labelled with one of your spaces is ocnus's: its shell,
  whether an agent is running there or its tab holds its shell alone, the
  agent, and everything the agent runs, such as a test run. A reading keeps
  their CPU and memory apart from everything else on the host, which is one
  number each, and the recorder's own CPU apart from both. A process that
  leaves its terminal, such as one launchd takes over when its parent exits,
  counts in the rest from then on, as a task's containers do.
- **Each agent's share, and its work.** With each reading go the shares of
  the terminals labelled with one of your spaces, one each: the CPU and
  memory of every process under that terminal, the agent and every command
  it started, such as a test run, included. A process is under the first
  terminal that reaches it, so none counts toward two, and the shares add up
  to the reading's `cpu_agents` and `mem_agents_mb`. A tab that holds its
  shell alone has a share too, marked as not open. Each share names its
  terminal's work, from what herdr-core and the hand-offs say:
  - **its card**, the terminal's `ocnus.card` label, which `task new`
    and `task start` give it, when that is a card ID;
  - **its phase**, the write-up phase when its tab, its `ocnus.tab`
    label, is named after the card, as `task new` names it, and the build
    phase otherwise, as `task start` names the tab after the task;
  - **the step that card is in**, from its latest hand-off in its space: the
    step it names as next when it is done, and its own step otherwise. It is
    left empty when it is not one of the phase's steps, as for a write-up tab
    still open once `task start` has started the build phase.

  hc is asked for a terminal's labels once, with its process. The step is
  read once a reading, with one `sqlite3` that opens `ocnus.db`
  read-only, so the recorder never changes a hand-off, and never makes the
  store when there is none.
- **Working or waiting.** Each reading counts the agents open as working
  or as waiting, and each share says whether its agent was working. An
  agent is working while it takes its turn, and waiting while it is open
  but its turn has ended, it waits on you in its tab, it hit an error, or
  it has reported no status. That is the status herdr-core gives its
  terminal, `working` or else `idle`, `done`, `blocked`, `error` or none,
  read from the same list of each space's terminals the recorder asks hc
  for before every reading, so it asks hc for nothing more. A tab that
  holds its shell alone is not open, so it is neither, whatever its status.
- **Each agent's time, split in three.** While recording is on, `task new`
  and `task build` start `claude` with Claude Code hooks in `--settings=`,
  which mark the agent's time, for the first start and for
  `task build --continue`.
  They are in the one `--settings=` that holds the agent's `statusLine` (see [The Usage section](guide/mods/usage.md#the-usage-section)), and on `api` its `apiKeyHelper` too.
  Each hook runs
  `cli/host-mark <mark> <file>`, which appends one line, `<mark> <time>`, to
  the file, with the time in seconds since 1970, to the millisecond, from
  `perl`'s `Time::HiRes`. The file is
  `~/.config/ocnus/host/marks/<space>/<card>.<phase>`, one for each
  card's phase, which every session of that phase appends to; the space's
  folder is made with the flag. Another harness gets no hooks, and neither
  does an agent while recording is off or with no `perl`.

  | Mark | Claude Code's hooks | What follows it |
  |---|---|---|
  | `start` | `SessionStart`, as the session starts or is continued | The rest, with no tool running |
  | `prompt` | `UserPromptSubmit` | Waiting on the model, with no tool running |
  | `pre` | `PreToolUse` | On the host, while one tool or more runs |
  | `post` | `PostToolUse`, `PostToolUseFailure` | Waiting on the model, once no tool runs |
  | `ask` | `PermissionRequest` | The rest, until the next tool's end: the human is asked |
  | `stop` | `Stop`, `StopFailure`, `SessionEnd` | The rest, with no tool running |

  - **`host-mark` holds nothing of the work.** It never reads its stdin,
    where Claude Code gives a hook the prompt, the reply, or what a tool was
    called with and gave back, so none of it can reach the file. It prints
    nothing, since what a `SessionStart` or `UserPromptSubmit` hook prints
    goes into the agent's context, and it always exits 0, since a
    `PreToolUse` hook that exits 2 stops the tool. It writes only while the
    file's folder is there, so after `host off` it writes nothing, and only
    the six marks above. One run takes about 10 ms.
  - **The split.** With each reading, for each terminal whose agent is open
    and has a card and a phase, one `awk` replays that phase's marks file
    from its start, so the recorder keeps nothing between readings, and
    splits the seconds the reading covers. Each `pre` raises a count of
    tools running, and each `post` lowers it, never below 0: while it is
    above 0, the agent is on the host. At 0, from a `post` or a `prompt`, it
    waits on the model. An `ask` is the rest until the next tool's end, and
    `start` and `stop` are the rest. A `prompt`, `start` or `stop` puts the
    count at 0, so a session ended in the middle of a tool leaves none
    running. The step is the share's, and the rest is the reading's seconds
    less the other two, so the three add up to the time the agent was open.
    An agent with no marks file, as one started in another harness or while
    recording was off, has no split, nor does a tab that holds its shell
    alone.
  - **Known limits.** No hook marks a permission being given, so a tool
    that asked for one is the rest from the ask to its end. Auto mode's
    check on a tool call counts as time on the host, and so does all the
    time a subagent works, which is one tool call of its agent's. A tool
    whose end is never marked counts as on the host until the next
    `prompt`, `start` or `stop`.

  Each split is a row of the table `splits`:

  | Column | What it holds |
  |---|---|
  | `at` | The `at` of its reading |
  | `card`, `phase`, `step` | The agent's work, as its share names it |
  | `host_secs` | The seconds of the reading the agent was on the host, to the millisecond |
  | `model_secs` | The seconds of the reading it waited on the model, to the millisecond |

  - **Each wait on the model.** The same `awk` gives each wait on the model
    that ended in the reading's seconds, after the reading before and by
    this one. A wait starts as the agent comes to wait on the model, with a
    `prompt`, or a `post` that leaves no tool running, and ends as it stops
    waiting, with a `pre`, an `ask`, a `start` or a `stop`. As the file is
    replayed from its start, a wait that began before the reading keeps its
    real start, and one that spans readings is written once, by the reading
    it ends in. One that ends where no reading is taken, as while the
    machine sleeps, or has not ended by the last reading, as when the
    agent's tab is closed while it waits, is not written. Its work is the
    split's.

  Each wait is a row of the table `model_waits`, in the same transaction as
  its reading:

  | Column | What it holds |
  |---|---|
  | `card`, `phase`, `step` | The agent's work, as its split names it |
  | `started`, `ended` | When the wait started and ended, in seconds since 1970, to the millisecond |
- **Nothing starts with the machine.** No launchd agent, login item or cron
  job starts the recorder, and its terminal has no `--keep`, so nothing
  brings it back after a restart. It starts again with the next agent. (The
  launchd agent that `install` writes wakes only ocnus's watch on the
  merges.)
- **A reading every 10 seconds** holds numbers only, each worked out from
  the change since the reading before:

  | Column | What it holds |
  |---|---|
  | `at`, `secs` | When it was taken, in seconds since 1970, and the seconds before it that it covers |
  | `agents` | How many agents were open |
  | `working`, `waiting` | How many of those were working, taking their turn, and how many were waiting: their turn had ended, they waited on you, they hit an error, or they had reported no status; empty in a reading from before they were counted |
  | `cpu_busy`, `cpu_system` | The share of all cores' time that was busy, and the share spent in the system |
  | `cpu_p`, `cpu_e` | How busy the performance and the efficiency cores were, on a Mac that has both; empty on one that has not |
  | `cpu_self` | The CPU recording itself used, every tool it ran included, as a share of all cores |
  | `cpu_agents`, `cpu_rest` | The share of all cores' time that ocnus's agents used, everything in their terminals included, and the share everything else used; the recorder's own is in neither |
  | `mem_pressure` | macOS's memory pressure: 1 normal, 2 warning, 4 critical |
  | `mem_used_mb`, `compressed_mb` | Memory used, as Activity Monitor's Memory Used counts it, and the memory the compressor holds |
  | `mem_agents_mb`, `mem_rest_mb` | The memory ocnus's agents hold, as the sum of their processes' resident memory, and the rest of the memory used |
  | `swap_used_mb`, `swap_ins`, `swap_outs` | Swap in use, and the pages swapped in and out |
  | `disk_read_kb`, `disk_write_kb` | What every disk read and wrote |
  | `disk_free_pct` | The share of the disk holding your home folder that is free |
  | `net_in_kb`, `net_out_kb` | What the network interface in use took in and sent; empty when it is not the one in use the reading before |
  | `net_wifi` | 1 when the interface in use is the Wi-Fi, 0 when it is another, such as a wired one; empty when the host is offline |
  | `net_resent_pct` | The share of the TCP bytes sent that had to be sent again |
  | `wifi_rssi`, `wifi_noise` | The Wi-Fi's signal and noise, in dBm; empty when the host is not on Wi-Fi |
  | `on_battery`, `low_power` | 1 when the host runs on its battery, and when Low Power Mode is on, 0 when not |
  | `thermal` | macOS's thermal state: 0 nominal, 1 fair, 2 serious, 3 critical, when the host slows itself down to cool |
  | `cores` | How many cores the reading counted, so that a share of all cores' time can be made CPU time again |

  Offline, every network column is empty, and power and heat are still
  read. A value that cannot be read is empty, and the rest of the reading is
  kept.

  Each share is a row of the table `shares`:

  | Column | What it holds |
  |---|---|
  | `at` | The `at` of its reading |
  | `card` | The card the agent works on, as `LAB-150`; empty when its terminal's label is not a card ID |
  | `phase` | `write-up` or `build`; empty with no card |
  | `step` | `define`, `plan` or `breakdown` in the write-up phase, `refresh`, `build`, `review` or `pr` in the build phase; empty when the card is in none of its phase's steps |
  | `open` | 1 when its agent was open, 0 when its tab held its shell alone |
  | `working` | 1 when its agent was working, 0 when it was waiting or not open; empty in a share from before they were told apart |
  | `cpu` | The share of all cores' time its processes used, as `cpu_agents` counts it |
  | `mem_mb` | The memory its processes held, as `mem_agents_mb` counts it |

  It comes from macOS's own tools, run as you: `ps` for the agents'
  processes and their memory, one `osascript` that asks the kernel for each
  core's ticks and for the CPU time of each of the agents' processes, with
  that of the children it has waited for, so that a test run's short-lived
  processes count, and asks macOS for the Wi-Fi interface's signal and noise,
  the thermal state and Low Power Mode, `vm_stat`, `sysctl`, `ioreg` and
  `df`, `scutil --nwi` for the interface in use, `netstat` for its bytes,
  `nettop` for each process's TCP bytes sent and sent again, `pmset` for the
  power source, and bash's own count of the CPU the recorder has used. A gap
  of over 30 seconds, such as the machine sleeping, gives no reading: the
  next one starts from the new sample.
- **Each test run.** The build phase's skills run every test command
  through `ocnus tests run`, whole suite or part, as in
  `ocnus tests run npm test`, in ocnus and in every other repo of a
  space. It runs the command as it is: its output goes straight through, it
  gets the stdin, and it exits as the command did. While recording is on,
  with a card named and in one of the space's repos, it records the test
  run. Otherwise, or without `sqlite3`, `perl` or macOS's `time`, it runs the
  command and records nothing.
  - **Its card and repo.** `task build` names the card and the space to its
    agent, as `OCNUS_CARD` and `OCNUS_SPACE`, so that every command
    the agent runs has them; the env file cannot set them. The repo is the
    one whose git common dir the folder it runs in has, so a run in the
    task's worktree, in the repo's own checkout or in a worktree made to
    check a test on the default branch is that repo's, named by its folder.
  - **What it measures.** It runs the command under macOS's `time -l`, as a
    job, which says how long it took, to 0.01 s, the CPU it and everything
    it waited for used, and the largest process's peak memory, whatever the
    run's length, so a run between two readings is there too. While the job
    runs, `ps` every second adds up the memory of all its processes, and the
    most it held at once is the larger of that and time's peak. bash leaves
    Ctrl-C ignored in a job it starts, so `perl` puts it back, and the job
    stops as the command run alone would.
  - **The fingerprint of its command.** Before the job starts,
    `/usr/bin/shasum -a 256` hashes the command's arguments, each ended by a
    NUL, and the first 15 hex digits of the hash, as a number, are the run's
    `cmd`. The same arguments give the same number, and the
    command's text cannot be read back from it. It is all that is kept of
    the command line. `shasum` runs as part of watching the run, so its CPU
    is in the run's `watch_secs`; without it, `cmd` is empty and the run is
    still recorded.
  - **Its row** goes in the table `test_runs` as it starts, and gets its end
    and its figures when the job ends, or on Ctrl-C, `TERM` or a hangup,
    which go on to the command first. A run whose process has gone with no
    end, as after `kill -9`, is ended by the recorder at its next reading, as
    cut short, with the CPU the recorder counted of it as its CPU, or none
    when it counted none.

  | Column | What it holds |
  |---|---|
  | `card`, `repo` | The card, as `LAB-150`, and the repo, by its folder's name |
  | `started`, `ended` | When it started and ended, in seconds since 1970; no end while it runs |
  | `secs` | How long it took, to 0.01 s |
  | `cpu_secs` | The CPU its command, and everything that command waited for, used; for a run cut short, what the recorder counted of it, and empty when it counted none |
  | `mem_mb` | The most memory its processes held at once |
  | `watch_secs` | The CPU watching it used, which counts as recording's own |
  | `pid` | Its job's process, by which the recorder tells a run that has gone |
  | `cut` | 1 when the recorder ended it, 0 otherwise |
  | `cmd` | The fingerprint of its command; empty in a run from before they were kept |
- **Each test run's share.** With each reading go the shares of the test
  runs going then, one each. The recorder reads the test runs with no end
  from `test_runs` before it walks the processes, and a run's share is the
  CPU and memory of its job and every process under it, worked out as a
  terminal's share is. A process is under the first run that reaches it,
  and only a process under a terminal counts, so a run's share is part of
  its agent's share, never beside it, and a run with no process under a
  terminal has no share. A process that exited counts once: its time is
  taken away again from the run only when the process that waited for it
  is in that run.
  - **The rest of a run that ended.** A run that ends between two readings
    used CPU after the first of them, and by the second none of its
    processes is left to show it. So the reading after its end gives it the
    rest: the CPU its row says it used,
    less what the readings counted of it, never below 0, with the most
    memory it held at once as its memory. It gets the rest once, and a run
    that starts and ends between two readings gets all its CPU that way. A
    run that was going at the reading before with nothing counted of it,
    as one under no terminal, gets no rest.
  - **What was counted** of each run going is kept in the recorder's
    sample file until the next reading, as numbers: what the readings gave
    it, on top of what its processes had used by the first sample that saw
    them, when that gave no reading, as the first of the recorder's run
    does. A run that was going before the recorder started does not count
    that time in the reading after its end. A run the recorder cuts short
    gets what was counted of it as its CPU.

  Each run's share is a row of the table `run_shares`:

  | Column | What it holds |
  |---|---|
  | `at` | The `at` of its reading |
  | `run` | The `id` of its run in `test_runs` |
  | `cpu` | The share of all cores' time its processes used, as `cpu_agents` counts it; in the reading after its end, the rest of its CPU |
  | `mem_mb` | The memory its processes held; in the reading after its end, the most it held at once |
- **What a reading never holds**: another app's name, a command line, a
  file's contents, a window title, a prompt or a reply, and no address, host
  or site reached, or the network's name: the Wi-Fi is never asked which
  network it has joined. The agents' processes are known by number alone,
  and a process outside their terminals counts only in the rest: not even
  its number is written down, and the recorder never asks for its time.
  `nettop` lists every process with its bytes; their names are dropped as
  they are read, and their numbers and bytes are kept in the recorder's
  memory until the next reading, never in a file. Whatever else a tool
  prints is never kept. Every column is a number but the card, phase and
  step of a share, a split and a wait on the model, and a test run's card
  and repo, and those hold only the values
  ocnus gives them: a card ID, `write-up` or `build`, one of that
  phase's steps, and the name of one of the space's repos. Any other value,
  such as a label that is not a card ID, is left empty. The space's name and
  the tab's are never kept, and nothing of a test run's command line but its
  fingerprint, nor its folder or its branch: time's file holds numbers, and
  goes with the run. A marks file holds a mark and a time a line, and
  nothing of what the agent was given or did; its space and card are only
  in its path.
- **Safe on a work computer.** It needs no admin rights and runs no `sudo`,
  `powermetrics` or `wdutil`: the CPU time it asks for is that of your own
  processes alone. It sends nothing off the machine: the network it reads
  is the traffic already there. Readings older than 90 days are deleted,
  with their shares, their splits and their test runs' shares, the waits on
  the model that ended then, the test runs that started then, and the marks
  files untouched for 90 days, when
  the recorder starts and every hour of readings. A reading takes about a quarter of a
  second of CPU, and watching a test run about 20 ms of CPU a second while
  it runs, for one `ps` and the sums, and about 20 ms once, for the
  fingerprint of its command, so recording uses well under 1% of the CPU,
  all cores together, and `host report` says how much it used, watching
  the test runs included.

`host report` takes the period it reports on:

| Period | Covers |
|---|---|
| none | The last 7 days, as `7d` does |
| `<n>d`, `<n>h` | That many days or hours back from now, like `7d` or `12h` |
| `2026-11-29` | That day, from midnight in your time zone; today ends now |
| `2026-11-01..2026-11-29` | Those two days and every day between them |

Anything else, such as a day that does not exist like `2026-02-30`, is
refused. It says how much of the period was recorded and how much was
missing, then the same for each day.

- **Time with no reading is shown as missing, never as idle.** That is the
  time no agent was open, as well as when the machine slept or recording was
  off. A period with no readings at all says so.

Then come the host's numbers, under five headings: CPU, memory, disk,
network, and power and heat. Each is what the readings in the period hold
of it, summed up as what it is, and none is judged:

- **A level**, such as how busy the CPU was or the memory used, has its
  average and the most it was in one reading, or the least for the disk's
  free space and the Wi-Fi's signal. The average weighs each reading by its
  seconds in the period, over the readings that hold the number. The CPU's
  levels are shares of all cores' time, but for the performance and the
  efficiency cores, each a share of its own cores' time.
- **An amount**, such as the bytes read from the disk or received, or the
  pages swapped in, has its total. A reading on the period's edge counts in
  proportion to its seconds in the period.
- **A state**, such as memory pressure, the interface the traffic went by,
  being on battery, Low Power Mode or the thermal state, has how long each
  value lasted, and how long it was not read when it was not, offline
  included for the interface. They add up to the recorded time.
- **Recording** is how much of the CPU recording used. Its average adds
  what watching the test runs that started in the period used, which no
  reading holds, so its most in one reading is the recorder's own.
- **Not read** stands in place of a number's figures when no reading in the
  period holds it, as on a Mac whose cores have no type, a wired host, which
  has no Wi-Fi signal, or readings from before the network and the power and
  heat were recorded. It is never shown as 0.

Then comes the work, summed up by kind, never card by card. None of it is
ranked, and no card is named:

- **Each step and each phase** in the period, under `Steps:` and
  `Phases:`, the steps in their order from `define` to `pr` and the phases
  `write-up` then `build`, each with how many cards were in it, how long
  their agents were open in all, on average and at the longest, the CPU time
  they used, and the most memory one card held at once. A card counts for
  its shares while its agent was open, for the part of each reading in the
  period, once a reading however many of its tabs were in the step, and a
  tab that holds its shell alone counts for nothing. Its CPU time is its
  shares' CPU, as a share of all cores, over that part, on that reading's
  cores, and its memory is the most its shares held in one reading. So a
  step's time in all is how long its agents were open, as where the steps'
  time went counts it.
- **Each repo's test runs**, under `Test runs:`, of those that started in
  the period, the repos in the order of their names: how many there were,
  how long those that ended took in all, on average and at the longest, the
  CPU time they used, and the most memory one held. When any were cut short
  by the recorder, as their process had gone, or are still going, the line
  ends with how many of each.
- **Not read** stands in place of a figure nothing in the period holds,
  such as the CPU time in readings from before the cores were counted, or
  the time of a repo whose runs are all still going.
- **With no step, phase or test run in the period**, as when no agent was
  tied to a card, the report says so in place of the lists. With some, a
  list that has none says `none recorded`.

Then comes where the steps' time went:

- **All agents**: their time on the host, waiting on the model and the
  rest, from the splits in the period, each reading's split counted for the
  part of the reading in the period, as the report counts a reading. With
  it is how long they were open, which the three add up to.
- **Each step**, in their order from `define` to `pr`, with the same, every
  card's splits in it added up: how long its agents were open with a split,
  and its three parts, each to the second.
- **How many steps had no split**: each card's step open in the period with
  no split, as of an agent started in another harness or while recording was
  off. With no split in the period, or a store made before the splits, the
  report says no step was split.

```
The host from 2026-11-22 17:20 to 2026-11-29 17:20 (7d)
  recorded   9h 41m of 7d 00h
  missing    6d 14h, shown as missing, not idle: no reading was taken then

By day:
  ...
  2026-11-29  recorded 7h 41m, missing 9h 39m

CPU, as a share of all cores' time:
  busy               31.2% on average, 98.7% at most
  system             6.1% on average, 22.4% at most
  the agents         12.4% on average, 81.0% at most
  the rest           18.5% on average, 64.2% at most
  recording          0.22% on average, 0.91% at most
  performance cores  44.0% busy on average, 100.0% at most
  efficiency cores   18.3% busy on average, 97.1% at most

Memory:
  pressure           normal 9h 20m, warning 20m 10s, critical 50s
  used               11204 MB on average, 15872 MB at most
  the agents         2210 MB on average, 6034 MB at most
  the rest           8994 MB on average, 12001 MB at most
  compressed         1320 MB on average, 4096 MB at most
  swap used          512 MB on average, 2048 MB at most
  swapped in         1204 pages
  swapped out        88210 pages

Disk:
  read               12408.3 MB
  written            3120.0 MB
  free               41.2% on average, 38.9% at the lowest

Network:
  received           820.4 MB
  sent               96.1 MB
  interface          Wi-Fi 9h 30m, another 0s, offline or not read 11m 00s
  sent again         0.4% of TCP bytes on average, 12.0% at most
  Wi-Fi signal       -58 dBm on average, -71 dBm at the lowest
  Wi-Fi noise        -92 dBm on average, -84 dBm at most

Power and heat:
  power              on battery 1h 02m, on power 8h 39m
  Low Power Mode     on 0s, off 9h 41m
  thermal state      nominal 9h 12m, fair 25m 00s, serious 4m 00s, critical 0s

Steps:
  plan               2 cards, 1h 05m in all, 32m 30s on average, 41m 10s at the longest; CPU time 9m 40s; memory 1204 MB at most
  build              3 cards, 5h 12m in all, 1h 44m on average, 2h 40m at the longest; CPU time 2h 03m; memory 3412 MB at most
  review             2 cards, 1h 22m in all, 41m 00s on average, 51m 10s at the longest; CPU time 31m 20s; memory 1890 MB at most
Phases:
  write-up           2 cards, 1h 05m in all, 32m 30s on average, 41m 10s at the longest; CPU time 9m 40s; memory 1204 MB at most
  build              3 cards, 6h 34m in all, 2h 11m on average, 3h 31m at the longest; CPU time 2h 34m; memory 3412 MB at most
Test runs:
  ocnus              14 runs, 28m 10s in all, 2m 01s on average, 2m 05s at the longest; CPU time 1h 24m; memory 1830 MB at most

Where the steps' time went:
  all agents         open 6h 34m: on the host 1h 31m, waiting on the model 3h 58m, the rest 1h 05m
  build              open 5h 12m: on the host 1h 20m, waiting on the model 3h 02m, the rest 50m 00s
  review             open 1h 22m: on the host 11m 00s, waiting on the model 56m 00s, the rest 15m 00s
  2 steps had no split, as an agent's time is split only when it starts in Claude Code while recording is on
```

`ocnus host report --card <space> <card> --json` gives what the host
recorded while each of a card's steps ran, as one line of JSON for a
program, such as one that draws the CPU under a card's timeline, so that a
slow step can be set beside how busy the host was then. The report in words
takes no card, and this form takes no period. At the top of the JSON:

| Key | What it holds |
|---|---|
| `space`, `card` | The space and the card asked for, the card ID in upper case |
| `recording` | `true` while recording is on, `false` while it is off |
| `steps` | Each time the card was in a step, oldest first; `[]` for a card with no hand-offs |

Each of the `steps`:

| Key | What it holds |
|---|---|
| `run` | Which run of the card it is in, as `task log --json` numbers them: each `task new` starts one |
| `step` | The step's name, such as `plan` |
| `start`, `end` | When the card came into the step and when it left it, in UTC, in the form of `at` in `task log --json`, as `2026-11-29T09:10:00Z`; for the step the card is in now, `end` is now |
| `seconds` | The seconds from `start` to `end`, the time the step waited on you included |
| `open` | `true` for the step the card is in now, `false` for one that has ended |
| `readings` | How many readings have seconds inside the step; `0` when none was taken in it |
| `recorded` | How many of the step's seconds those readings cover; the rest of `seconds` has no reading |
| `points` | The readings, oldest first, 60 at most; `[]` when there are none |

Each of a step's `points`:

| Key | What it holds |
|---|---|
| `start`, `end` | The time the point stands for, in UTC: a reading's own, as far as it is inside the step, or, in a step that is thinned, one of the step's 60 equal parts |
| `seconds` | The recorded seconds the point stands for: the reading's seconds inside the step, or, in a step that is thinned, those of every reading in the part |
| `cpu_busy` | The share of all cores' time that was busy, as a percentage to one decimal, from the readings' `cpu_busy` |
| `mem_used_mb` | The memory used, in MB, from the readings' `mem_used_mb` |
| `mem_pressure` | `normal`, `warning` or `critical`, from the readings' `mem_pressure` |

- **A step** is each time the card was in it: hand-offs of one step in a
  row, from the hand-off before the first of them to the last. They are the
  times `task log` gives, from the same view of the hand-offs, so the two
  cannot disagree, and the time the step waited on you is inside it. A card
  that went from its build step to its review step and back has two entries
  for its build step. `task new` and `task start` take no time in
  `task log`, so they have no entry, and the time between your approval and
  `task start` is in no step.
- **The step the card is in now** runs to now and is `open`, with its
  readings so far. It is the step whose question waits on you or was just
  answered, or the step the latest hand-off names as next, when an agent
  runs it: `task new` names define, and `task start` the refresh step. A card
  that is approved and not yet started, one whose step failed, and one
  whose pull requests have merged are in no step, so none of their steps is
  open.
- **The figures are the whole host's**, as each reading holds them, and
  not the card's own share: another card's test run that kept the CPU busy
  shows in this card's step too. A reading that starts before the step or
  ends after it counts only for its seconds inside the step, as the report
  counts a reading in a period, so a reading that two steps share is in
  both.
- **A step with 60 readings or fewer** comes back reading by reading, a
  point each.
- **A step with more is thinned** to 60 points at most. Its time is cut
  into 60 equal parts, to the second, and each part with a reading in it
  gives one point, with the part as its `start` and `end`. Its `cpu_busy`
  and `mem_used_mb` are the average over the part's recorded seconds, each
  reading counted for its seconds in the part, and its `mem_pressure` is
  the worst in it. Every reading counts toward a point and none is dropped:
  the points' `seconds` add up to the step's `recorded`. A reading that two
  parts share counts toward each, for its seconds in it.
- **Time with no reading has no point**, so it is never given as idle or as
  0. In a step given reading by reading, the time between two readings that
  do not meet has no point. In a thinned step, a part with no reading gives
  no point, and one recorded for some of its seconds says how many in its
  `seconds`. A step with no reading at all, such as one from before
  recording was turned on, has `readings` 0, `recorded` 0 and no points. A
  figure that no reading in a point had is `null`, never 0.
- **With recording off**, `recording` is `false`, and the steps are still
  listed, each with no readings, since `host off` deleted them. Either way
  it is JSON a program can read, so it can show "not recorded" in place of
  an empty chart: for a card when `recording` is `false`, for a step with
  `readings` 0, and for the time between two points.
- **At any point in a card's life.** The steps come from the hand-offs and
  the readings alone, so the form answers while a step is under way, and
  after the card's pull requests have merged and its task is finished, for
  as long as the readings are kept: 90 days. A card with no hand-offs is
  not refused: it has no steps, as in `task log --json`.
- **A request it cannot make sense of is refused**, with a message on
  stderr that says what was wrong, exit 1 and nothing on stdout, so that a
  program never reads words as JSON: `--card` without a space and a card,
  `--card` without `--json`, `--json` without `--card`, a period or any
  other word beside them, a space that does not exist, a card that is not a
  card ID, and hand-offs or readings that cannot be read.

Its one line, cut short and set out over several: a define step given
reading by reading, a build step of an hour thinned to parts of a minute,
with 3 minutes of it not recorded, and a review step under way with no
reading yet.

```
{"space":"my-space","card":"LAB-150","recording":true,"steps":[
 {"run":1,"step":"define","start":"2026-11-29T09:00:00Z","end":"2026-11-29T09:00:40Z","seconds":40,"open":false,"readings":4,"recorded":40,"points":[
  {"start":"2026-11-29T09:00:00Z","end":"2026-11-29T09:00:10Z","seconds":10,"cpu_busy":35.5,"mem_used_mb":11803,"mem_pressure":"normal"},
  {"start":"2026-11-29T09:00:10Z","end":"2026-11-29T09:00:20Z","seconds":10,"cpu_busy":39.8,"mem_used_mb":11806,"mem_pressure":"normal"},
  ...]},
 ...
 {"run":1,"step":"build","start":"2026-11-29T09:10:00Z","end":"2026-11-29T10:10:00Z","seconds":3600,"open":false,"readings":341,"recorded":3410,"points":[
  ...
  {"start":"2026-11-29T09:34:00Z","end":"2026-11-29T09:35:00Z","seconds":60,"cpu_busy":75.0,"mem_used_mb":12748,"mem_pressure":"normal"},
  {"start":"2026-11-29T09:38:00Z","end":"2026-11-29T09:39:00Z","seconds":60,"cpu_busy":91.8,"mem_used_mb":13904,"mem_pressure":"warning"},
  ...
  {"start":"2026-11-29T10:09:00Z","end":"2026-11-29T10:10:00Z","seconds":50,"cpu_busy":92.2,"mem_used_mb":14089,"mem_pressure":"warning"}]},
 {"run":1,"step":"review","start":"2026-11-29T10:10:00Z","end":"2026-11-29T12:00:00Z","seconds":6600,"open":true,"readings":0,"recorded":0,"points":[]}]}
```

- **In a worktree**, `./cli/ocnus host`, `./cli/ocnus host report` and
  `./cli/ocnus host report --card <space> <card> --json` read as the
  installed copy does; `on`, `off` and `record` are refused.

## What a repo provides

ocnus knows nothing about how a repo is built or run. A repo says so
itself, in a [justfile](https://just.systems) at its root, with recipes that
have the same names in every repo. ocnus only knows the names.

| Recipe | What it must do | Used by |
|---|---|---|
| `setup` | Make a fresh checkout ready to work in: install dependencies and anything else a new worktree lacks. Safe to run twice. Called with group names (`just setup athlete coach`), make ready only what those groups need, and fail with a clear message for a group the repo does not have. | `ocnus task start`, when `OCNUS_SETUP=1` |
| `made-by-setup` | Print what `setup` makes again, as patterns like `.gitignore`'s, one per line, such as `node_modules/`. Print nothing else, and change nothing. | `ocnus task finish`, which removes the git-ignored files these match with the worktree, and stops for any other ignored file |

```just
setup:
    npm install

# What setup makes again, so a task can throw it away.
made-by-setup:
    @echo node_modules/
    @echo dist/
```

- **`made-by-setup` says which ignored files are not work.** A task's
  worktree is checked out from the branch, so the recipe is the branch's own.
  It runs in the worktree, and its `@` keeps `just` from printing each line
  before it runs. A pattern that matches a folder matches everything in it;
  a folder it matches only part of is checked file by file. A repo without
  the recipe can still finish a task with no ignored files in it.

- **Only a justfile at the repo's own root counts**: `justfile`, `Justfile` or
  `.justfile`. One in a folder above is never used.
- **A repo with several codebases names its own groups**, such as `athlete`
  for a web app with the API and database it needs. A target like
  `app:athlete` reaches the recipe as `just setup athlete`. A repo with one
  codebase needs none: its `setup` takes no arguments.
- **`ocnus status` notes** each repo with no justfile or no `setup`
  recipe. A note is not a problem: tasks in that space still start, without
  setup.
- **`just` has to be installed** on the machine. Without it, tasks start
  without setup and `ocnus status` says so.
- **Say in the repo's docs how a fresh checkout is made ready.** While setup
  is off, the `sdlc-build` skill reads the repo's `CLAUDE.md`, `AGENTS.md` or
  `README` to learn what to install before it runs the tests, and installs
  that into the task's worktree. It installs only: it starts no app, server
  or database, and asks you when the tests need one running or a tool
  installed on the machine.

## ocnus's variables

ocnus reads a few environment variables. Each can be exported in your
shell, or written as a `NAME=value` line in ocnus's env file,
`~/.config/ocnus/.env`.

| Variable | What it sets |
|---|---|
| `LINEAR_API_KEY` | Your Linear API key. `ocnus linear key` writes this line for you. |
| `ANTHROPIC_API_KEY` | The Anthropic API key every agent runs on with billing on `api` (see [Billing](#billing)). `ocnus billing key` writes this line for you. Read from the file alone: an `ANTHROPIC_API_KEY` you export is never taken for it. |
| `OCNUS_HARNESS` | The harness: the command `task new` and `task build` start the agent with. `claude` when it is not set, which starts with a phase profile. Another harness starts as it is, with no profile. |
| `OCNUS_SQLITE` | The command that records hand-offs. `sqlite3` when it is not set. |
| `OCNUS_BRIEF_MODEL` | The model `task brief` has `claude` make a new brief on, at low effort. `haiku` when it is not set. A value that is not a model stops `task brief` before any model call. |
| `OCNUS_SETUP` | `1` makes `task start` run each repo's `setup` recipe. Off when it is not set, for now. |
| `HERDR_APP_HOME` | Herdr's folder. `~/.config/herdr-app` when it is not set. |
| `CLAUDE_CONFIG_DIR` | Claude Code's folder, where skills and phase profiles are linked and the dev profiles written, and where `task brief` finds the transcript of an agent's session. `~/.claude` when it is not set. |
| `OCNUS_HOME` | ocnus's own folder. `~/.config/ocnus` when it is not set. Export only: it says where the env file is, so the file cannot set it. |
| `OCNUS_LIVE` | `1` lets the copy of ocnus in a git worktree of its repo change the machine, for that run (see [Changing things](#changing-things)). Export only, best on the command line: the file cannot set it, so it is never left on. |
| `OCNUS_SPACE`, `OCNUS_CARD` | The space and the card `task build` names to its agent, so that every command the agent runs has them, and `ocnus tests run` records its test runs as that card's (see [Recording the host](#recording-the-host)). Set by `task build`: the file cannot set them, so a test run outside an agent's tab is never named a card. |

- **Use the file for anything a Herdr mod's run of ocnus needs.** Herdr
  starts a command without your shell's exports, so a variable set only in your
  shell profile is missing there. The file is read every time, wherever
  ocnus is started from.
- **A variable you export wins** over its line in the file, unless it is
  empty: an empty one counts as not set.
- **Of two lines for a name, the last is used**, so a line added at the end
  takes over.
- **The file is read, never run.** A line that is not `NAME=value` is skipped,
  and nothing in a value is expanded. These are allowed: `export` before the
  name, spaces around the `=`, one pair of quotes around the value, and a `#`
  comment after a value that has no quotes. Only ocnus's own variables are
  taken from it: the ones in the table, and any other whose name starts with
  `OCNUS_`. A line for anything else, such as `PATH`, is ignored.
- **The keys stay with ocnus.** The other variables are passed on to
  the programs ocnus starts, so they find the same folders it does. The
  Linear key from the file is not: it reaches only `curl`, on its stdin. Nor
  is the Anthropic key: it reaches only Claude Code, from
  `ocnus billing key --print`, which an agent's `apiKeyHelper` runs.
- **An agent's `claude` runs on your Claude subscription**, unless billing is
  on `api` (see [Billing](#billing)). `task new` and
  `task build` start `claude` through `env -u ANTHROPIC_API_KEY -u
  ANTHROPIC_AUTH_TOKEN`. Either variable, exported in your shell, would put
  the agent on the API instead of the subscription you signed in to with
  `/login`, since Claude Code takes them before that sign-in. They are taken
  out as `claude` starts, not by ocnus: `task new`'s agent starts in a
  login shell that reads your shell profile again, and that profile may
  export them. `CLAUDE_CODE_OAUTH_TOKEN`, a subscription token, reaches it as
  it is. Another harness starts with every variable, as it always has.
- **A Claude Code session's variables stay out of Herdr.** Run from inside
  Claude Code, as an agent runs it, ocnus has that session's variables,
  such as `CLAUDECODE` and `CLAUDE_CODE_CHILD_SESSION`. It runs `hc` and
  `herdr-app` without any variable whose name starts with `CLAUDE`, apart from
  `CLAUDE_CONFIG_DIR`, which reaches them as it is. Every other variable
  reaches them unchanged. This is because any `hc` command starts herdr-core
  when it is not running, and herdr-core keeps the environment it was started
  with until it is stopped. A `claude` in one of its terminals that sees
  `CLAUDE_CODE_CHILD_SESSION` says transcript saving is off and saves none, so
  a later `claude --continue` in that tab has nothing to resume.
  - An `hc` command that you or an agent run inside Claude Code, not through
    ocnus, can still start herdr-core with them. That is Herdr's to fix.
  - herdr-core started that way keeps them until it starts again. To give it
    a clean environment, run `hc server restart --fresh` from a terminal
    outside Herdr. Its terminals keep running.
- **Keep the file to yourself.** It holds your keys. `linear key` and
  `billing key` make it readable only by you; if you make it by hand, run
  `chmod 600 ~/.config/ocnus/.env`. A file ocnus cannot read stops every
  command, with a message saying so, rather than being skipped, and so does
  anything at `.env` that is not a file, such as a folder.
- **A linked env file, or one in a git repo, is left alone.** If `.env` is a
  link, for example into a dotfiles repo, or ocnus's folder is inside a git
  repo, as it is when GNU Stow links the whole folder into one, `linear key`
  and `billing key` save nothing and say so, so that the key does not land in
  that repo. Add the `LINEAR_API_KEY` or `ANTHROPIC_API_KEY` line yourself,
  once the repo ignores the file.

## Changing things

- Work from a git clone, not the npm install: clone the repo and run
  `cli/ocnus install` from it. A clone links Herdr to the working files and
  updates with `git pull`. If the machine was set up through npm first, remove
  the old links in `~/.config/herdr-app/mods` and `layouts` before installing
  from the clone, because existing links are never replaced.
- Edit files in the clone, not in `~/.config/herdr-app`: the links mean they
  are the same files.
- Herdr does not notice edits made through a link straight away. Run
  `ocnus update --no-pull` to refresh it without pulling.
- Run `herdr-app check herdr/mods/<name>` after editing a mod. The
  `jsconfig.json` and `.d.ts` files it writes into the mod's folder are
  git-ignored, and go with a task's worktree when the task finishes.
- A worktree's copy of the CLI, `./cli/ocnus` in a git worktree of this
  repo, runs only the commands that read: `help`, `status`, `space ls`,
  `space team <name>`, `profile ls`, `linear archive` (alone or with
  `--json`), `tests` (alone or with `--json`), `billing` (alone or with
  `--json`), `usage` (alone or with `--json`), `task ls`, `task log`,
  `task asks`, `task events`, `host` and `host report`. Any other command
  stops before it changes anything, and says to run plain `ocnus` for a card's
  own steps, to write a test case to try the command, or to run it for real
  with `OCNUS_LIVE=1 ./cli/ocnus …`. Plain `ocnus` is never
  stopped.
- Herdr's shipped layouts and mods are read-only. To build on one, clone it
  (`herdr-app do layout.clone '{"name":"main","as":"<name>"}'`) and move the
  clone here.
