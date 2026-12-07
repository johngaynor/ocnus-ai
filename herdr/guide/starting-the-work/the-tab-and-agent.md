# Starting the work: the tab and the agent

- **Where the tab starts:** in the worktree when the task has one repo; in the task folder when it has several.
  That folder has `CLAUDE.md` and `AGENTS.md` links to the space's `SPACE.md`.
- **The Herdr app does not have to be open**, as for `task new` (see [Writing the card up](../writing-the-card-up/the-tab-and-its-terminal.md)).
  The tab is a terminal in herdr-core either way:
  - **With the app open**, the app opens the tab, named after the task, as it always has.
  - **With the app closed**, `task start` starts the terminal in herdr-core itself, as `task new` does: with `hc run --bg --keep --no-parent`, in the folder the tab would start in, in the same login-shell wrapper, and with Herdr's own `herdr.space` and `herdr.tab` labels, so that opening the app shows it as a tab of the space, which the `names` mod names after the task, as for `task new`.
    It prints the terminal's address and `hc attach <address>`.
  - **Its terminal is labelled** `ocnus.space=<space>`, `ocnus.card=<card>` and `ocnus.tab=<task>`, the tab's name, however it was opened.
    That is how `task finish` finds it with the app closed.
  - **herdr-core is started when it is not running**, and `task start` says so and goes on.
    When Herdr is not installed, or herdr-core does not start, it stops before it makes anything, as `task new` does.
  - **When no tab can be opened** once the task is made, because the app could not open one or herdr-core could not start the terminal, the task is kept: `task start` exits non-zero, saying where the task is, why, and the line to run in a terminal there to start its agent.
- **The agent starts in the tab.**
  The tab's command is `/bin/sh -c '<setup> && ocnus task build <space> <card>'`, with the setup part only when setup runs, so the agent starts on the card with no one typing there, nothing is typed into a shell, and the agent does not start before setup has finished.
  The tab is left with your shell once the agent ends.
  `task build` starts the agent for the build phase in its harness (`OCNUS_HARNESS`, or `claude`) in the folder it is run in, with the first message in [prompts/task-build.md](../../../prompts/task-build.md).
  `claude` starts with the build phase profile, [../agents/ocnus-build.md](../../../agents/ocnus-build.md), and Linear's server alone, on the account billing sets, as `task new` starts the write-up phase's: the tools the build phase uses, on the model and effort the settings file names for the `build` profile.
  The first message has it build the card with `sdlc-build`, then check that work with `sdlc-review`, and go back to the build step when the review step sends it back.
  When the review step finds every item met, `sdlc-pr` pushes the branch and opens the pull requests, and waits for you to merge them, running no watch of its own.
  ocnus's watch on the merges asks GitHub every minute, however long the pull requests have been open, and wakes the agent when one is in conflict with its default branch, which the agent then brings up to date, or closed without merging, which it asks you about.
  Telling the agent in the tab that they have merged has it say that ocnus's watch records the merge within a minute, and do nothing more.
  Once every one has merged, ocnus's watch records the merge with `merged` next and finishes the task with `task finish`, which ends the agent and closes the tab, and the run is over.
  No agent merges a pull request.
  `task build` refuses to run outside the card's own task folder, with no harness on your `PATH`, with the skills not linked, or, for `claude`, with the build phase profile not linked or a settings file that is not valid settings.
  If the agent stops, run the same command again in the tab.
  `task build <space> <card> --continue <message>` continues the card's build session instead, with the message, after the build profile's flags.
  That is the session of the build agent it started last, by the ID it gave `claude`, with `--resume=<ID>`, or `claude`'s last session in the task, with `--continue`, when none is recorded or Claude Code no longer keeps its transcript (see [Hand-offs](../hand-offs/sessions.md)).
  ocnus's watch types it into the tab's shell to wake an agent that has exited, so that it comes back with its profile, model and effort, which a bare `claude --continue` would lose.
  Another harness refuses `--continue`, starting nothing.
- **Claude Code asks once to trust a repo it does not know.**
  With one repo, the tab starts in its worktree, and a worktree takes the trust of its repo's own checkout, not of the space's folder above it.
  When Claude Code's file (`~/.claude.json`) has not trusted the repo yet, `task start` says that Claude Code will ask once in the tab.
  ocnus never answers that question for a repo.
  With several repos the tab is in the task folder, inside the space's folder that `space new` trusted, so there is nothing to ask.
- **The write-up session is put away.**
  Once the build tab is open, and the start is recorded, `task start` starts `task close` for the card's write-up tab, the one `task new` named after the card, and, for a sub-issue, for the tab of the card it was sliced from, its parent in Linear (see [Tasks: `task close`](../../../guide/tasks/task-close.md)).
  It does so only for a tab of that name open in the space, in the app or in herdr-core, and says so in a `write-up` line.
  A card with no write-up tab open starts as before.
  When Linear cannot be asked, as with no key saved, `task start` cannot know the parent, so the parent's write-up tab stays open.
  When `task start` stops before this, whether before it made the task or because no tab could be opened for it, the write-up session stays open.
- **When the work has merged**, the agent runs `task finish` itself, which removes the task and closes its tab, or ends its terminal with the app closed (see [Tasks: `task finish`](../../../guide/tasks/task-finish.md)).
