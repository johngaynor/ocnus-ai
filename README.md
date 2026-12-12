<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="herdr/mods/ocnus-banner/banner-dark.gif">
    <source media="(prefers-color-scheme: light)" srcset="herdr/mods/ocnus-banner/banner-light.gif">
    <img src="https://raw.githubusercontent.com/johngaynor/ocnus-ai/main/herdr/mods/ocnus-banner/banner-light.gif" width="822" alt="OCNUS in block letters, beside Ocnus on his rock plaiting a rope that his donkey eats as fast as he makes it">
  </picture>
</p>

# ocnus

A software factory: agent skills, and the Herdr setup to run them, that take a Linear card from its title to a merged pull request.
The `ocnus` CLI is the orchestrator in it: it opens a tab for each agent, starts it, records how each step ended and moves the card in Linear.
The words these docs use, such as step, phase and harness, are in [GLOSSARY.md](GLOSSARY.md).

## Status

- [Linear requests](guide/linear-requests.md)
- [Skills](guide/skills.md)
- [What a machine needs](guide/what-a-machine-needs.md)
- [What is still off](guide/what-is-still-off.md)
- [When macOS's file-event daemon holds too much memory](guide/file-events.md)

## Setting up a machine

- [Setting up a machine](guide/setting-up/install.md)
- [Setting up a machine: archiving](guide/setting-up/archiving.md)
- [Setting up a machine: billing](guide/setting-up/billing.md)
- [Setting up a machine: stacking](guide/setting-up/stacking.md)
- [Setting up a machine: team moves](guide/setting-up/team-moves.md)
- [Setting up a machine: test runs](guide/setting-up/test-runs.md)
- [Setting up a machine: test runs on another machine](guide/setting-up/test-runs-on-another-machine.md)
- [Setting up a machine: the breakdown approval](guide/setting-up/breakdown-approval.md)
- [Setting up a machine: the chain](guide/setting-up/chain.md)
- [Setting up a machine: the forge](guide/setting-up/forge.md)
- [Setting up a machine: the layouts](guide/setting-up/layouts.md)
- [Setting up a machine: the profiles](guide/setting-up/profiles.md)
- [Setting up a machine: the rebuild approval](guide/setting-up/rebuild-approval.md)
- [Setting up a machine: the update channel](guide/setting-up/channel.md)
- [Setting up a machine: uninstalling](guide/setting-up/uninstall.md)
- [Setting up a machine: usage](guide/setting-up/usage.md)

## Spaces

- [Spaces](guide/spaces.md)

## Tasks

- [Tasks](guide/tasks/overview.md)
- [Tasks: a repo's `REVIEW.md`](guide/tasks/review-md.md)
- [Tasks: auto merge](guide/tasks/auto-merge.md)
- [Tasks: cards from the command line](guide/tasks/cards-from-the-command-line.md)
- [Tasks: every space at once](guide/tasks/every-space-at-once.md)
- [Tasks: keeping the Mac awake through a test run](guide/tasks/keeping-the-mac-awake.md)
- [Tasks: `ocnus pr`](guide/tasks/pr-commands.md)
- [Tasks: ocnus's watch on the merges](guide/tasks/merge-watch.md)
- [Tasks: permission prompts](guide/tasks/permission-prompts.md)
- [Tasks: quick cards](guide/tasks/quick-cards.md)
- [Tasks: research before the write-up](guide/tasks/research-cards.md)
- [Tasks: retrying an agent that hit an error](guide/tasks/retries.md)
- [Tasks: stacking slices](guide/tasks/stacking-slices.md)
- [Tasks: targets and branches](guide/tasks/targets-and-branches.md)
- [Tasks: `task answer`](guide/tasks/task-answer.md)
- [Tasks: `task asks`](guide/tasks/task-asks.md)
- [Tasks: `task brief`](guide/tasks/task-brief.md)
- [Tasks: `task build`](guide/tasks/task-build.md)
- [Tasks: `task close`](guide/tasks/task-close.md)
- [Tasks: `task digest`](guide/tasks/task-digest.md)
- [Tasks: `task events`](guide/tasks/task-events.md)
- [Tasks: `task findings`](guide/tasks/task-findings.md)
- [Tasks: `task finish`](guide/tasks/task-finish.md)
- [Tasks: `task flags`](guide/tasks/task-flags.md)
- [Tasks: `task handover` and `task pickup`](guide/tasks/task-handover.md)
- [Tasks: `task log`](guide/tasks/task-log.md)
- [Tasks: `task ls`](guide/tasks/task-ls.md)
- [Tasks: `task merged`](guide/tasks/task-merged.md)
- [Tasks: `task miss`](guide/tasks/task-miss.md)
- [Tasks: `task new`](guide/tasks/task-new.md)
- [Tasks: `task replay`](guide/tasks/task-replay.md)
- [Tasks: `task report`](guide/tasks/task-report.md)
- [Tasks: `task restart`](guide/tasks/task-restart.md)
- [Tasks: `task resume`](guide/tasks/task-resume.md)
- [Tasks: `task screen`](guide/tasks/task-screen.md)
- [Tasks: `task shells`](guide/tasks/task-shells.md)
- [Tasks: `task start`](guide/tasks/task-start.md)
- [Tasks: `task take`](guide/tasks/task-take.md)
- [Tasks: `task tell`](guide/tasks/task-tell.md)
- [Tasks: test areas](guide/tasks/test-areas.md)
- [Tasks: the Admin chat](guide/tasks/the-admin-chat.md)
- [Tasks: the approval](guide/tasks/approving.md)
- [Tasks: the Brainstorm chat](guide/tasks/the-brainstorm-chat.md)
- [Tasks: the chain](guide/tasks/the-chain.md)
- [Tasks: the Handover label](guide/tasks/handover-label.md)
- [Tasks: the Machine label](guide/tasks/machine-label.md)
- [Tasks: the Orchestrate chat](guide/tasks/the-orchestrate-chat.md)
- [Tasks: the pr step](guide/tasks/pr-step.md)
- [Tasks: the refresh step](guide/tasks/refresh-step.md)
- [Tasks: the review step](guide/tasks/review-step.md)
- [Tasks: the rules hook](guide/tasks/rules-hook.md)
- [Tasks: the skills and Linear](guide/tasks/the-skills-and-linear.md)
- [Tasks: the subagent hooks](guide/tasks/subagents.md)
- [Tasks: the turn hooks](guide/tasks/turn-ends.md)
- [Tasks: the web page](guide/tasks/the-web-page.md)
- [Tasks: the web page at login](guide/tasks/the-web-page-at-login.md)
- [Tasks: the web page on the home screen](guide/tasks/the-web-page-on-the-home-screen.md)
- [Tasks: working on ocnus itself](guide/tasks/working-on-ocnus.md)
- [The `card-list` mod](herdr/guide/mods/card-list.md)
- [The `needs-you` mod](herdr/guide/mods/needs-you.md)
- [The `step-counts` mod](herdr/guide/mods/step-counts.md)

## Recording the host

- [Recording the host](guide/recording-the-host.md)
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

## Releasing

- [Pull request checks](guide/pull-request-checks.md)
- [Releasing](guide/releasing.md)
