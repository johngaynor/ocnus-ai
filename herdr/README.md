# herdr

Shared setup for the [Herdr](https://herdr.dev) desktop app: mods (panels) and layouts (whole-window arrangements of mods).

## What's here

| Path | What it is |
|---|---|
| [`layouts/default.json`](guide/layouts/default.md) | Herdr's own layout with ocnus's panels. |
| [`layouts/showcase.json`](guide/layouts/showcase.md) | For seeing each mod working before you choose what to put in a layout of your own: it places every mod ocnus ships. |
| [`layouts/vibe.json`](guide/layouts/vibe.md) | Three columns side by side, each the window's full height, for steering every agent without reading code. |
| [`mods/agent-settings/`](guide/mods/agent-settings.md) | The settings button, a cog at the right end of the tab bar, or of the banner strip on `vibe`, where the strip shows each profile's model and effort too when it has room, and the popup it opens. |
| [`mods/brainstorm/`](guide/mods/brainstorm.md) | The header of the Brainstorm place on `vibe`, which has Herdr's agent block under it show the space's Brainstorm chat. |
| [`mods/card-list/`](guide/mods/card-list.md) | The card list: the cards of the space that is showing, in two views. |
| [`mods/cards/`](guide/mods/cards.md) | The open Linear cards of the space that is showing, under their statuses. |
| [`mods/cpu/`](guide/mods/cpu.md) | Live CPU usage with a scrolling history. |
| [`mods/layout-switch/`](guide/mods/layout-switch.md) | A dropdown that shows the current layout and switches to another. |
| [`mods/memory/`](guide/mods/memory.md) | Live memory use with a scrolling history, like the CPU mod's. |
| [`mods/names/`](guide/mods/names.md) | Gives the spaces and tabs the app takes in from herdr-core, for agents started while the app was closed, the names ocnus gave them. |
| [`mods/needs-you/`](guide/mods/needs-you.md) | Needs you: the questions that wait on you in the space that is showing, most urgent first, each answered with a click; it turns into the opened agent while one is open. |
| [`mods/ocnus-banner/`](guide/mods/ocnus-banner.md) | The Ocnus banner, at the left of the banner strip at the top of `vibe`'s right column, beside the settings button: the dark banner on a dark theme and the light one on a light theme. |
| [`mods/ocnus-spaces/`](guide/mods/ocnus-spaces.md) | The Ocnus spaces panel: every space in your config, open or not. |
| [`mods/step-counts/`](guide/mods/step-counts.md) | The Step counts section: each step, with a dot for every card of the space that is showing that stands on it, coloured by how the card's agent is doing. |
| [`mods/steps/`](guide/mods/steps.md) | The steps of the card whose tab is selected: what each did, how long it took, and how long it waited on you. |
| [`mods/test-runs/`](guide/mods/test-runs.md) | The Test runs section: the runs of ocnus's own tests going on this machine, and whether `ocnus tests` has them share the processors or queue. |
| [`mods/usage/`](guide/mods/usage.md) | The Usage section: how much of your Claude subscription's five-hour and weekly usage limits is used, and when each resets. |
| [`spaces/template/`](guide/spaces.md) | The starting `SPACE.md` for every new space. |

## Setting up

- [Changing things](guide/changing-things.md)
- [How it works](guide/how-it-works.md)
- [Keeping a machine up to date](guide/keeping-a-machine-up-to-date.md)
- [ocnus's variables](guide/ocnuss-variables.md)
- [Set up a clean machine](guide/set-up-a-clean-machine.md)
- [What a repo provides](guide/what-a-repo-provides.md)

## Tasks

- [Finishing a task](guide/finishing-a-task.md)
- [Hand-offs](guide/hand-offs/overview.md)
- [Hand-offs: cards closed before they are built](guide/hand-offs/closed-cards.md)
- [Hand-offs: Claude Code sessions](guide/hand-offs/sessions.md)
- [Hand-offs: stuck and stopped agents](guide/hand-offs/stuck-agents.md)
- [Hand-offs: the setting's approvals](guide/hand-offs/setting-approvals.md)
- [Hand-offs: the starts](guide/hand-offs/starts.md)
- [Hand-offs: the store and the panels](guide/hand-offs/store-and-panels.md)
- [Hand-offs: what each step used](guide/hand-offs/usage-per-step.md)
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
- [Tasks: ocnus's watch on the merges](../guide/tasks/merge-watch.md)
- [Tasks: permission prompts](../guide/tasks/permission-prompts.md)
- [Tasks: `task answer`](../guide/tasks/task-answer.md)
- [Tasks: `task asks`](../guide/tasks/task-asks.md)
- [Tasks: `task brief`](../guide/tasks/task-brief.md)
- [Tasks: `task events`](../guide/tasks/task-events.md)
- [Tasks: `task log`](../guide/tasks/task-log.md)
- [The chain](guide/the-chain.md)
- [The Dashboard](guide/the-dashboard.md)
- [Writing the card up](guide/writing-the-card-up/overview.md)
- [Writing the card up: the approval](guide/writing-the-card-up/the-approval.md)
- [Writing the card up: the checks](guide/writing-the-card-up/the-checks.md)
- [Writing the card up: the skills and Linear](guide/writing-the-card-up/the-skills-and-linear.md)
- [Writing the card up: the tab and its terminal](guide/writing-the-card-up/the-tab-and-its-terminal.md)
- [Writing the card up: the write-up agent](guide/writing-the-card-up/the-write-up-agent.md)

## The Brainstorm chat

- [The Brainstorm chat](guide/the-brainstorm-chat.md)

## Agent settings

- [Setting up a machine: archiving](../guide/setting-up/archiving.md)
- [Setting up a machine: billing](../guide/setting-up/billing.md)
- [Setting up a machine: test runs](../guide/setting-up/test-runs.md)
- [Setting up a machine: the breakdown approval](../guide/setting-up/breakdown-approval.md)
- [Setting up a machine: the chain](../guide/setting-up/chain.md)
- [Setting up a machine: the profiles](../guide/setting-up/profiles.md)

## Recording the host

- [Recording the host](guide/recording-the-host/overview.md)
- [Recording the host: a reading every 10 seconds](guide/recording-the-host/readings.md)
- [Recording the host: each agent's share, and its work](guide/recording-the-host/agent-shares.md)
- [Recording the host: each agent's time, split in three](guide/recording-the-host/time-splits.md)
- [Recording the host: each test run](guide/recording-the-host/test-runs.md)
- [Recording the host: each test run's share](guide/recording-the-host/test-run-shares.md)
- [Recording the host: each wait on the model](guide/recording-the-host/model-waits.md)
- [Recording the host: `host report`](guide/recording-the-host/host-report.md)
- [Recording the host: `host report --card`](guide/recording-the-host/card-report.md)
- [Recording the host: in a worktree](guide/recording-the-host/in-a-worktree.md)
- [Recording the host: nothing starts with the machine](guide/recording-the-host/nothing-starts-with-the-machine.md)
- [Recording the host: ocnus's agents apart from the rest](guide/recording-the-host/agents-apart-from-the-rest.md)
- [Recording the host: on and off](guide/recording-the-host/on-and-off.md)
- [Recording the host: only while an agent is open](guide/recording-the-host/only-while-an-agent-is-open.md)
- [Recording the host: safe on a work computer](guide/recording-the-host/safe-on-a-work-computer.md)
- [Recording the host: the recorder](guide/recording-the-host/the-recorder.md)
- [Recording the host: what a reading never holds](guide/recording-the-host/what-a-reading-never-holds.md)
- [Recording the host: working or waiting](guide/recording-the-host/working-or-waiting.md)
