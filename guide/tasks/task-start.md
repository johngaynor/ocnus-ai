# Tasks: `task start`

`task start` starts the work, once you have approved the card.
It makes one branch for the card, checked out as a git worktree of the repos the task needs, opens a tab for it in its space, and starts the agent there that runs the build phase.
The write-up phase runs it as soon as you approve the card:

```sh
ocnus task start my-space ABC-122
```

Its whole form, with the type and title and the targets that [Tasks: targets and branches](targets-and-branches.md) describes, is:

```sh
ocnus task start <space> <card> [--type <type> --title <title>] [--no-focus] [<repo>[:<group>[,<group>...]] ...]
```

- **The card is its ID**, like `ABC-122`, as for `task new`.
  For a card that was sliced, it takes a sub-issue's ID, and the agent that records the approval runs it once for each sub-issue that needs no other slice of the card and is not already started, done or canceled.
- **It stops before it makes anything** when Linear has no such card or the card has no type yet (write it up first with `task new`), and, with no type and title given, when no key is saved or Linear cannot be asked.
  It says what to do: with no key, that the card can be started with `--type` and `--title`.
  A given type that is not a branch type, only one of the two, a flag with no value, or an option it does not know stops it too, before Herdr or Linear is asked.
  A branch in place of the card is refused too, with a note that `task start` takes the card now.
- **Nothing is made unless everything can be.**
  A task or branch of that name that already exists, a missing repo, Herdr not installed, or herdr-core not running and not starting stops it first, and a worktree that fails partway is undone.

## Holding a blocked card

- **`task start` holds a card that a card not done yet blocks.**
  Linear's answer about the card names the cards that block it, and those that block the card it was sliced from.
  While any of them is not in a completed status, such as Done, `task start` makes no branch, worktree or tab, sends Linear no change, so the card stays in Todo, and exits non-zero.
  It names each such card, with its status and the card it blocks:

  ```
  ocnus: ABC-122 is held: a card that blocks it is not done yet, so no task was made for it.
    blocker   ABC-121, in In Progress, blocks ABC-122
    blocker   ABC-90, in Todo, blocks ABC-100, the card ABC-122 was sliced from
  ABC-122 stays in Todo. ocnus's watch starts it once the cards that block it are done.
  ```

  ocnus's watch starts the card once they are done, unless the chain is off, as the watch's paragraphs in [Tasks: the chain](the-chain.md) say; with the chain off, the last line says so, and to run `task start` again then.
  It puts the card's write-up session away too (see [Tasks: `task close`](task-close.md)).
  A card that is only related to another, or a blocker that is done, holds nothing.
  When Linear is not asked, because the type and title are given and no key is saved or Linear cannot be asked, the card starts with a note that its blockers were not checked.
  A card, or the card it was sliced from, with more than 50 relations in Linear starts with a note that a card that blocks it may not have been checked.

## Moving the card

- **The card moves to In Progress.**
  Once the tab is open, `task start` moves the card in Linear to its team's first started status: picked by its kind and its place in the team's order, not by its name, so it is In Progress in a team that calls it that and Doing in one that calls it Doing.
  A card only moves forward: one already further along, such as In Review, stays there, and one that is done or canceled is never moved; the output says why.
  The move needs your key to have Write permission.
  When no key is saved, Linear cannot be reached, or it refuses the move, the task is still made and open, and the output says that the card was not moved, and why.
  The note is kept in `task log` too, under the start row (see [Hand-offs](../../herdr/guide/hand-offs/starts.md)).
  Move it by hand then.
  For a slice, the card it was sliced from moves the same way, after it, on a `card` line of its own, and one that cannot be moved is a note too.
  Once every pull request is open, `sdlc-pr` moves it to In Review, and once every one has merged, recording the merge moves it to Done (see [Hand-offs](../../herdr/guide/hand-offs/overview.md)).
  A team can choose where its cards go instead, with its map: once `task start` has opened the tab, when the card and, for a slice, the card it was sliced from each go by its own team's map, once every pull request is open, once the build step or the review step hands off done, where ocnus's own rule leaves them, and once the merge is recorded, when a team that counts a card done once it ships can send it to a status such as Ready to Deploy (see [Setting up a machine: team moves](../setting-up/team-moves.md)).

## The tab and the agent

- **Where the tab starts:** in the worktree when the task has one repo; in the task folder when it has several.
  That folder has `CLAUDE.md` and `AGENTS.md` links to the space's `SPACE.md`.
- **The Herdr app does not have to be open**, as for `task new` (see [Tasks: `task new`](task-new.md#the-tab-and-its-terminal)).
  The tab is a terminal in herdr-core either way:
  - **With the app open**, the app opens the tab, named after the task, as it always has.
  - **With the app closed**, `task start` starts the terminal in herdr-core itself, as `task new` does: with `hc run --bg --keep --no-parent`, in the folder the tab would start in, in the same login-shell wrapper, and with Herdr's own `herdr.space` and `herdr.tab` labels, so that opening the app shows it as a tab of the space, which the `names` mod names after the task, as for `task new`.
    It prints the terminal's address and `hc attach <address>`.
  - **Its terminal is labelled** `ocnus.space=<space>`, `ocnus.card=<card>` and `ocnus.tab=<task>`, the tab's name, however it was opened.
    That is how `task finish` finds it with the app closed.
  - **herdr-core is started when it is not running**, and `task start` says so and goes on.
    When Herdr is not installed, or herdr-core does not start, it stops before it makes anything, as `task new` does.
  - **When no tab can be opened** once the task is made, because the app could not open one or herdr-core could not start the terminal, the task is kept: `task start` exits non-zero, saying where the task is, why, and the line to run in a terminal there to start its agent.
- **A start nobody asked for at that moment opens the tab behind what Herdr shows.**
  With `--no-focus`, the build tab opens in the space's Herdr space without Herdr showing it, nor the space, so Herdr keeps showing what it shows, as `task new --no-focus` opens a card's tab (see [Tasks: `task new`](task-new.md)).
  When Herdr has no space open for the space, it makes one without showing it either.
  ocnus's watch gives `--no-focus` to every start it runs, at a merge, at the catch-up and for a slice whose slice below has passed its review step, and so does `task ready` (see [Tasks: the chain](the-chain.md)).
  Run in a card's agent's terminal, as the write-up agent runs it once you approve the card, from its tab, the Dashboard, Needs you or the web page, or by itself with the breakdown approval off, `task start` opens the tab behind what Herdr shows with the option or without it.
  It knows an agent's terminal by its `ocnus.card` label, which herdr-core shows it for the terminal `HC_TERMINAL_ID` names.
  Run anywhere else, as in a terminal of your own, `task start` without `--no-focus` has Herdr show the space and the build tab, as it always has.
- **The agent starts in the tab.**
  The tab's command is `/bin/sh -c '<setup> && ocnus task build <space> <card>'`, with the setup part only when setup runs, so the agent starts on the card with no one typing there, nothing is typed into a shell, and the agent does not start before setup has finished.
  The tab is left with your shell once the agent ends.
  `task build` starts the agent for the build phase in its harness (`OCNUS_HARNESS`, or `claude`) in the folder it is run in, with the first message in [prompts/task-build.md](../../prompts/task-build.md).
  `claude` starts with the build phase profile, [../agents/ocnus-build.md](../../agents/ocnus-build.md), and Linear's server alone, on the account billing sets, as `task new` starts the write-up phase's: the tools the build phase uses, on the model and effort the settings file names for the `build` profile.
  The first message has it build the card with `sdlc-build`, then check that work with `sdlc-review`, and go back to the build step when the review step sends it back.
  When the review step finds every item met, `sdlc-pr` pushes the branch and opens the pull requests, and waits for you to merge them, running no watch of its own.
  ocnus's watch on the merges asks GitHub every minute, however long the pull requests have been open, and wakes the agent when one is in conflict with its default branch, which the agent then brings up to date, or closed without merging, which it asks you about.
  Telling the agent in the tab that they have merged has it say that ocnus's watch records the merge within a minute, and do nothing more.
  Once every one has merged, ocnus's watch records the merge with `merged` next and finishes the task with `task finish` (see [Tasks: `task finish`](task-finish.md)), which ends the agent, removes the task and closes its tab, or ends its terminal with the app closed, and the run is over.
  No agent merges a pull request.
  `task build` refuses to run outside the card's own task folder, with no harness on your `PATH`, with the skills not linked, or, for `claude`, with the build phase profile not linked or a settings file that is not valid settings.
  If the agent stops, run the same command again in the tab.
  `task build <space> <card> --continue <message>` continues the card's build session instead, with the message, after the build profile's flags.
  That is the session of the build agent it started last, by the ID it gave `claude`, with `--resume=<ID>`, or `claude`'s last session in the task, with `--continue`, when none is recorded or Claude Code no longer keeps its transcript (see [Hand-offs](../../herdr/guide/hand-offs/sessions.md)).
  ocnus's watch types it into the tab's shell to wake an agent that has exited, so that it comes back with its profile, model and effort, which a bare `claude --continue` would lose.
  Another harness refuses `--continue`, starting nothing.
- **Claude Code asks once to trust a repo it does not know.**
  With one repo, the tab starts in its worktree, and a worktree takes the trust of its repo's own checkout, not of the space's folder above it.
  When Claude Code's file (`~/.claude.json`) has not trusted the repo yet, `task start` says that Claude Code will ask once in the tab.
  ocnus never answers that question for a repo.
  With several repos the tab is in the task folder, inside the space's folder that `space new` trusted, so there is nothing to ask.
- **The write-up session is put away.**
  Once the build tab is open, and the start is recorded, `task start` starts `task close` for the card's write-up tab, the one `task new` named after the card, and, for a sub-issue, for the tab of the card it was sliced from, its parent in Linear (see [Tasks: `task close`](task-close.md)).
  It does so only for a tab of that name open in the space, in the app or in herdr-core, and says so in a `write-up` line.
  A card with no write-up tab open starts as before.
  When Linear cannot be asked, as with no key saved, `task start` cannot know the parent, so the parent's write-up tab stays open.
  When `task start` stops before this, whether before it made the task or because no tab could be opened for it, the write-up session stays open.
