# herdr

Shared setup for the [Herdr](https://herdr.dev) desktop app: mods (panels) and layouts (whole-window arrangements of mods).

## What's here

| Path | What it is |
|---|---|
| [`layouts/default.json`](guide/layouts/default.md) | Herdr's own layout with ocnus's panels. |
| [`layouts/gym.json`](guide/layouts/gym.md) | agent-gym's 3D gym floor alone, with every agent running in Herdr as a lifter on it, to keep up on screen. |
| [`layouts/hive.json`](guide/layouts/hive.md) | A copy of `vibe` that later cards will change while `vibe` stays as it is. |
| [`layouts/showcase.json`](guide/layouts/showcase.md) | For seeing each mod working before you choose what to put in a layout of your own: it places every mod ocnus ships. |
| [`layouts/vibe.json`](guide/layouts/vibe.md) | Three columns side by side, each the window's full height, for steering every agent without reading code. |
| [`mods/agent-settings/`](guide/mods/agent-settings.md) | The settings button, a cog at the right end of the tab bar, or of the banner strip on `vibe`, where the strip shows each profile's model and effort too when it has room, and the popup it opens. |
| [`mods/brainstorm/`](guide/mods/brainstorm.md) | The header of the chat place on `vibe`, whose pills pick the space's Brainstorm, Orchestrate or Admin chats, which Herdr's agent block under it shows. |
| [`mods/card-list/`](guide/mods/card-list.md) | The card list: the cards of the space that is showing, in three views. |
| [`mods/cards/`](guide/mods/cards.md) | The open Linear cards of the space that is showing, under their statuses. |
| [`mods/cpu/`](guide/mods/cpu.md) | Live CPU usage with a scrolling history. |
| [`mods/digest/`](guide/mods/digest.md) | The Shipped section: how many cards shipped today in every space, and a popup that shows a day's digest of what shipped, with a link to each pull request, and steps between the days. |
| [`mods/gym/`](guide/mods/gym.md) | The gym floor, ported from agent-gym: every agent running in Herdr, in any space, as a pixel-art lifter that lifts while its agent is working, shows a bubble while it waits on you and a check once it is done, and carries its card ID. |
| [`mods/layout-switch/`](guide/mods/layout-switch.md) | A dropdown that shows the current layout and switches to another. |
| [`mods/memory/`](guide/mods/memory.md) | Live memory use with a scrolling history, like the CPU mod's. |
| [`mods/names/`](guide/mods/names.md) | Gives the spaces and tabs the app takes in from herdr-core, for agents started while the app was closed, the names ocnus gave them. |
| [`mods/needs-you/`](guide/mods/needs-you.md) | Needs you: the questions that wait on you in the space that is showing, most urgent first, each answered with a click, or the space's cards in lanes by machine while none waits; it turns into the opened agent while one is open. |
| [`mods/ocnus-banner/`](guide/mods/ocnus-banner.md) | The Ocnus banner, at the left of the banner strip at the top of `vibe`'s right column, beside the settings button: the dark banner on a dark theme and the light one on a light theme. |
| [`mods/ocnus-spaces/`](guide/mods/ocnus-spaces.md) | The Ocnus spaces panel: every space in your config, open or not. |
| [`mods/step-counts/`](guide/mods/step-counts.md) | The Step counts section: each step, with a dot for every card of the space that is showing that stands on it, coloured by how the card's agent is doing. |
| [`mods/steps/`](guide/mods/steps.md) | The steps of the card whose tab is selected: what each did, how long it took, and how long it waited on you. |
| [`mods/test-runs/`](guide/mods/test-runs.md) | The Test runs section: the runs of ocnus's own tests going on this machine, and whether `ocnus tests` has them share the processors or queue. |
| [`mods/usage/`](guide/mods/usage.md) | The Usage section: how much of your Claude subscription's five-hour and weekly usage limits is used, and when each resets. |
| [`mods/web/`](guide/mods/web.md) | The Web section: whether `ocnus web` is serving its page on this machine, with Start, Stop, Open and Copy link. |
| [`spaces/template/`](../guide/spaces.md) | The starting `SPACE.md` for every new space. |

## Setting up

- [Changing things](guide/changing-things.md)
- [How it works](guide/how-it-works.md)
- [ocnus's variables](guide/ocnuss-variables.md)
- [Setting up a machine](../guide/setting-up/install.md)
- [Setting up a machine: the layouts](../guide/setting-up/layouts.md)
- [What a repo provides](guide/what-a-repo-provides.md)

## Tasks

- [Hand-offs](guide/hand-offs/overview.md)
- [Hand-offs: cards closed before they are built](guide/hand-offs/closed-cards.md)
- [Hand-offs: Claude Code sessions](guide/hand-offs/sessions.md)
- [Hand-offs: stuck and stopped agents](guide/hand-offs/stuck-agents.md)
- [Hand-offs: the setting's approvals](guide/hand-offs/setting-approvals.md)
- [Hand-offs: the starts](guide/hand-offs/starts.md)
- [Hand-offs: the store and the panels](guide/hand-offs/store-and-panels.md)
- [Hand-offs: what each step used](guide/hand-offs/usage-per-step.md)
- [Seeing a space's cards](guide/seeing-a-spaces-cards.md)
- [Tasks](../guide/tasks/overview.md)
- [Tasks: ocnus's watch on the merges](../guide/tasks/merge-watch.md)
- [Tasks: permission prompts](../guide/tasks/permission-prompts.md)
- [Tasks: research before the write-up](../guide/tasks/research-cards.md)
- [Tasks: targets and branches](../guide/tasks/targets-and-branches.md)
- [Tasks: `task answer`](../guide/tasks/task-answer.md)
- [Tasks: `task asks`](../guide/tasks/task-asks.md)
- [Tasks: `task brief`](../guide/tasks/task-brief.md)
- [Tasks: `task close`](../guide/tasks/task-close.md)
- [Tasks: `task digest`](../guide/tasks/task-digest.md)
- [Tasks: `task events`](../guide/tasks/task-events.md)
- [Tasks: `task finish`](../guide/tasks/task-finish.md)
- [Tasks: `task log`](../guide/tasks/task-log.md)
- [Tasks: `task new`](../guide/tasks/task-new.md)
- [Tasks: `task start`](../guide/tasks/task-start.md)
- [Tasks: the approval](../guide/tasks/approving.md)
- [Tasks: the chain](../guide/tasks/the-chain.md)
- [Tasks: the skills and Linear](../guide/tasks/the-skills-and-linear.md)
- [The Dashboard](guide/the-dashboard.md)

## The Brainstorm chat

- [Tasks: the Admin chat](../guide/tasks/the-admin-chat.md)
- [Tasks: the Brainstorm chat](../guide/tasks/the-brainstorm-chat.md)
- [Tasks: the Orchestrate chat](../guide/tasks/the-orchestrate-chat.md)

## Agent settings

- [Setting up a machine: archiving](../guide/setting-up/archiving.md)
- [Setting up a machine: billing](../guide/setting-up/billing.md)
- [Setting up a machine: test runs](../guide/setting-up/test-runs.md)
- [Setting up a machine: test runs on another machine](../guide/setting-up/test-runs-on-another-machine.md)
- [Setting up a machine: the breakdown approval](../guide/setting-up/breakdown-approval.md)
- [Setting up a machine: the chain](../guide/setting-up/chain.md)
- [Setting up a machine: the profiles](../guide/setting-up/profiles.md)
- [Setting up a machine: the rebuild approval](../guide/setting-up/rebuild-approval.md)

## Recording the host

- [Recording the host](../guide/recording-the-host.md)
- [Recording the host: a reading every 10 seconds](../guide/recording-the-host/readings.md)
- [Recording the host: each agent's share, and its work](../guide/recording-the-host/agent-shares.md)
- [Recording the host: each agent's time, split in three](../guide/recording-the-host/time-splits.md)
- [Recording the host: each test run](../guide/recording-the-host/test-runs.md)
- [Recording the host: each test run's share](../guide/recording-the-host/test-run-shares.md)
- [Recording the host: each wait on the model](../guide/recording-the-host/model-waits.md)
- [Recording the host: `host report`](../guide/recording-the-host/host-report.md)
- [Recording the host: `host report --card`](../guide/recording-the-host/card-report.md)
- [Recording the host: in a worktree](../guide/recording-the-host/in-a-worktree.md)
- [Recording the host: nothing starts with the machine](../guide/recording-the-host/nothing-starts-with-the-machine.md)
- [Recording the host: ocnus's agents apart from the rest](../guide/recording-the-host/agents-apart-from-the-rest.md)
- [Recording the host: on and off](../guide/recording-the-host/on-and-off.md)
- [Recording the host: only while an agent is open](../guide/recording-the-host/only-while-an-agent-is-open.md)
- [Recording the host: safe on a work computer](../guide/recording-the-host/safe-on-a-work-computer.md)
- [Recording the host: the recorder](../guide/recording-the-host/the-recorder.md)
- [Recording the host: what a reading never holds](../guide/recording-the-host/what-a-reading-never-holds.md)
- [Recording the host: working or waiting](../guide/recording-the-host/working-or-waiting.md)
