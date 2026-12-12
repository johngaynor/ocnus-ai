# ocnus

Published to npm as `@johngaynor/ocnus`.
A machine installed through npm gets what `ocnus update` installs, which its update channel decides: on `release`, the default, npm's `latest`, which only a release moves.
Every push to `main` whose test suite passes on GitHub is published too, as a merge build under the npm tag `next`, which such a machine gets once its channel is `next`, set with `ocnus channel next`, or for one run with `ocnus update --next`.
A machine running from a clone gets whatever `git pull` brings.

Run the tests with `npm test`, or one area with `npm test -- task-start` (the areas are the files in `test/` but `run.sh`, named without `.sh`).
A run shows only the cases that fail, each with all it printed, and its last line says how many cases passed and how many failed, so one run tells you everything: keep its output, in a file if it is long, rather than run it again.
The tests use the real tools `git`, `jq`, `perl`, `ps`, `script`, `shasum`, `sqlite3` and `stty`, which have to be in `/usr/bin` or `/bin`.

The `brainstorm` case that runs the brainstorm mod's `pills.js`, the `digest` cases that run the Shipped section's `days.js` and its `pullName`, the `handoff-cards` case that runs the card list's `order.js`, the `handoff-opened` case that runs the Needs you mod's `fold.js`, the `layout-switch` case that runs the Layout dropdown's `shown.js`, the `memory` tests, the `needs-you` cases that run the Needs you mod's `graph.js`, the `ocnus-banner` case that runs the Ocnus banner's `pick.js`, the `profile` case that runs the settings mod's `fit.js`, the `space` case that runs the Ocnus spaces panel's `show.js`, the `test-runs` cases that run the Test runs section's `fit.js`, and the `web` cases that run `ocnus web`'s server and its page's `view.js` and `app.js`, use the real `node`, which they find on the `PATH` the run starts with, wherever it is, and they fail, saying so, when there is none.
The `banner` and `progress` cases run ocnus in a terminal, which `in_terminal` in `test/helpers/terminal.sh` makes with `script`.
No test reaches Linear: a stand-in `curl` answers from canned files.
Cases run side by side, each in a process of its own, so a case must not depend on another case or on anything outside its own throwaway folder.
In a run, `setup` links the CLI, the skills, prompts, agents and the other read-only trees it gives each case to the run's one copy of them, rather than copying them into the case's folder.
The run makes that copy before any of its cases starts, and the copy is read-only.
When the run cannot make that copy, its cases copy the trees into their own folders, and the run says once, above its last line, why it could not.
A case that changes one of them calls `own_copy <path>` first, for a copy of its own.
A change made without it fails with Permission denied, in the case that made it, and one that gets past that, as by giving itself write permission, fails the run as it ends, naming what changed.
A case writes each program it puts in its folder, such as a stand-in in its `bin` folder, with `stand_in <path>`, which in a run links it to the run's one copy of that program, read-only, so that macOS checks it once a run rather than once a case.
A case that changes such a program for itself writes it again with `stand_in`, since writing over it the old way fails, with Permission denied.
A case that makes a file in its folder a program with `chmod`, as `chmod +x` did, fails in a run, naming the file and `stand_in`, since `chmod` in a case's shell is a function of `test/helpers/programs.sh` that checks what the real one did.
Test runs going at the same time on one machine share its processors, through `test-runs` in ocnus's folder: together they run one case per processor, and a run alone runs one per processor.
`OCNUS_TEST_JOBS` still sets how many cases a run runs at a time, however many others are going.
To run one case at a time, set `OCNUS_TEST_JOBS=1`.
`OCNUS_TEST_SHARD=<i>/<n>` has a run run only the i-th of n shards of the cases, as each job of the [pull request check](guide/pull-request-checks.md) does.
The cases are split among the shards by how long each takes, from the times in `test/case-times`, so that the shards take about as long as each other, and a case with no time there, such as a new one, weighs the median.
`scripts/refresh-case-times --run` brings `test/case-times` up to date from the newest Tests run on GitHub that passed, as that guide says, and the change is committed.
`ocnus tests queue` has the runs go one at a time instead, which `ocnus tests share` undoes: a run that starts while another is going waits its turn, saying so, then has every processor, and a run with `OCNUS_TEST_JOBS` set waits too.
The setting is `"tests"` in `settings.json`, which `test/run.sh` reads with `jq` as it starts.
`ocnus tests fast <card> on` puts a card on the fast track, `"fast"` in the same file, which only the human does: with the runs set to queue, a run started in that card's task that names areas starts at once, saying so, while a run of the whole suite still waits its turn.
`OCNUS_TEST_ON=<machine> ocnus tests run npm test` sends the run to another machine the human has set up, over SSH, and gives back its lines and its exit code, as [Setting up a machine: test runs on another machine](guide/setting-up/test-runs-on-another-machine.md) says.

To see where a run's time goes, ask it for each case's times with `OCNUS_TEST_TIMES=<file> npm test`.
The run empties the file as it starts, or refuses a file it cannot write, with exit 2, before any case runs.
Then it writes a line for each case as it counts it, area by area and each area's cases in the order of their names: `<wall> <user> <sys> <passed|failed> <area> <case>`, the times in seconds, as bash's `time` gives them for the case alone, from when it has its slot to its end, and `-` for a time its worker left none of.
It prints what it prints without the setting, and no case sees it.
[test/TIMES.md](test/TIMES.md) says where a whole run's time went, how each of its numbers was taken, so that it can be taken again after a change, and what would make a run finish sooner.

The `justfile` at the root has the `setup` recipe ocnus asks every repo for.
It installs nothing today, since the tests need nothing installed in the checkout; anything a new worktree comes to need goes there.
Its `made-by-setup` recipe lists the files `herdr-app check` writes into each mod folder it checks, `jsconfig.json` and the `.d.ts` files, so that `ocnus task finish` removes them with a task's worktree instead of counting them as work.
They are the patterns of `herdr/.gitignore`, seen from the repo's root, and a case in `test/task-finish.sh` fails when that file has a pattern the recipe does not print.

## Which test areas a change needs

The build step, the review step and the pr step run only the test areas a change needs, and leave the whole suite to the pull request's checks (see [Tasks: test areas](guide/tasks/test-areas.md)).
They find those areas with `scripts/test-areas <commit>`, where `<commit>` is the commit the change is counted from, such as the one the task started from, and run what it prints: its areas all in one command, as in `npm test -- task-close handoff`, the whole suite where it prints `all`, and nothing where it prints nothing.
The change it counts is every commit since `<commit>`, with the worktree's changes, staged or not, and its untracked files.
It traces each function a change adds, removes or changes, in `cli/ocnus`, `cli/lib/`, `test/helpers/` and `test/shared/`, to the areas whose cases reach it, through the call graph that `cli/lib-index --calls` prints.
That graph follows a name built at run time, as `"${FORGE}_cli"`, as `cli/lib-index` reads it, and a run of the CLI in a test to the arm of the command it runs.
A changed `test/<area>.sh` maps to that area.
Any other file, such as a skill, a prompt, an agent profile, a doc, a mod or a layout, maps to the areas whose files in `test/` name its path or its name, and a README or a file under `guide/` or `herdr/guide/` also to the areas that reach `docs_files`, as the Docs section says.
It prints `all`, with a line on stderr naming each file or function that made it so, for `test/run.sh`, `package.json`, `justfile` and `cli/lib-index`, for a change to what a file of `cli/lib/` or `test/helpers/` runs as it loads or to what `cli/ocnus` runs as it starts, for a function every area reaches, such as one `setup` reaches, and for any file whose areas can't be told.
Its notes at the top of `scripts/test-areas` say each rule in full.

The CLI is `cli/ocnus`, which sets the paths and finds the files in `cli/lib/` with no list, so a new file there needs no change to it.
While its index, `lib.index` in `cli/`, is fresh, which no file it is written from is newer than, `cli/ocnus` itself, `cli/lib-index` or a file of `cli/lib/`, `cli/ocnus` sources it in place of the files of `cli/lib/`, and it loads, on each function's first call, only the files that function can reach.
`cli/lib-index` writes it, `ocnus install` and `ocnus update` run it when it is not fresh, and the tests write the run's copy, so every case runs this way.
Otherwise, and for `update`, `cli/ocnus` sources every file in `cli/lib/`, as a worktree's copy does, since the index is not in git.
None of those files may run code as it loads that needs another of them loaded first: `case_each_lib_loads_alone` in `test/install.sh` fails, naming the file, until none does.
A test case is a function in its area's file whose name starts with `case_`, which `test/run.sh` finds by its name, so a new case needs no line but its own.
Cases that differ only in an input, such as a step name, a command or a bad value, are one case that loops over its inputs, as `case_task_new_refuses_a_bad_card` in `test/task-new.sh` does.
Any other function in an area's file is a helper, and a run refuses to start, naming it, while nothing in `test/` uses it.
A new test area is a new file in `test/`, which `test/run.sh` finds by itself.
The helpers every case has are in `test/helpers/`, a file for each concern, which `test/run.sh` sources for every case, so a new file there needs no change to it, and none of them is an area.
What the areas of one family share, such as the `task-*` areas, is in `test/shared/<family>.sh`, which each of those areas sources itself, and which is not an area either.
A new mod in `herdr/mods/` must be given a block of its own in `herdr/layouts/showcase.json`, the layout that places every mod ocnus links: `case_showcase_places_every_mod` in `test/install.sh` fails, naming the mod, until it is.
A new mod also gets a docs file of its own, `herdr/guide/mods/<mod>.md`, and a row in What's here in `herdr/README.md` at its sorted place: a link to that file over the mod's path, then one sentence on what the mod is.
A new layout gets `herdr/guide/layouts/<layout>.md` and its row the same way, and `case_every_mod_and_layout_has_its_file` in `test/docs.sh` fails, naming the mod or layout, until it has both.

## Words

The words the docs use are in [GLOSSARY.md](GLOSSARY.md): software factory, orchestrator, step, phase, the build step and the build phase, the review step and the Review, the phase profiles and the dev profiles, agent, harness and herdr-core.
When you write or change a doc, a skill, a prompt or a profile, use each of those words only in the sense the glossary gives it, and never build or review alone as a noun.
When a word comes to mean something new, change the glossary in the same pull request.

## Docs

Write docs one sentence per line, so that a change to a sentence changes its line alone, and two cards' changes to one paragraph merge unless they change the same sentence or two next to each other.
A line break inside a paragraph shows as a space, so a doc reads as it did.
A list item's first sentence starts the item, and each sentence after it goes on a line of its own, indented as the item's text is.
A table keeps each row on one line, with one sentence per table cell.
A list that other cards add to, such as the commands a worktree's copy may run, the rows of What's here in `herdr/README.md` or the lines of a group of either README's index, has one item per line, sorted, and a new item goes at its sorted place, never appended at the end.
Git merges two cards' items into such a list when an unchanged line sits between them, and conflicts when they sort into the same place.
A doc not yet written one sentence per line, such as `GLOSSARY.md`, keeps its lines until a card moves its text into one that is: put each sentence you add or change there on a line of its own, and leave the lines around it as they are.
A new feature's docs go in a file of their own, never in a README, and the file opens with its title as a `#` heading.
A topic about the ocnus CLI, such as its commands, its settings and its steps, goes in `guide/`, which `README.md` covers, and `herdr/guide/` holds only what the Herdr setup provides, which `herdr/README.md` covers: its mods, its layouts and how the app shows ocnus.
A topic has one file, never a copy in each tree: where the other README's index has a group for it, a line in that group links across to the file, over its title.
A line in a group of its README's index links to the file over that title, at its sorted place: the Tasks group for a feature of tasks.
In `README.md`'s index, Status is the group for what ocnus does today and what a machine needs, Setting up a machine for installing it and for a value of the settings file, and Spaces, Recording the host and Releasing each for a part of what it names.
In `herdr/README.md`'s index, Setting up is the group for how a machine is set up and kept so, Agent settings for a value of the settings file, and The Brainstorm chat and Recording the host each for a part of what it names.
The lines of the Tasks group and of the other groups sort by title, in lower case and without backticks, and What's here's rows by the path in their first code span.
`case_readme_index_links_every_guide_file` in `test/docs.sh` fails until each file under `guide/` or `herdr/guide/` has its line in its README's index, and while that README keeps a heading of one of them.
`test/docs.sh` checks the docs written one sentence per line and the lists that cards add to, and a card that writes another such doc or makes another such list adds it there.
To find the tests a docs change needs, search `test/` for the file's path and its name, as in `git grep -l CLAUDE.md test/`, and run those areas.
A change to a README or to a file under `guide/` or `herdr/guide/` needs the areas that call `docs_files` too, which lists those files for the checks that read them all, as `git grep -l docs_files test/` finds.

## Working in a worktree

A task's worktree of this repo holds a second copy of the CLI, the change being built.
Which copy to run for what:

- **Plain `ocnus` for the card's own steps**, such as recording a hand-off, `task log` and `task ls`.
  It is the copy this machine runs, the main checkout or the npm install, and it is never stopped, whatever folder it is run from.
- **`./cli/ocnus` to try the change.**
  It runs the worktree's code against the real machine, so it runs only the commands that read:

  - `approval` alone or with `--json`
  - `billing` alone or with `--json`
  - `chain` alone or with `--json`
  - `channel` alone or with `--json`
  - `forge` alone or with `--json`
  - `help`
  - `host` alone or with `--json`
  - `host report`
  - `linear archive` alone or with `--json`
  - `linear moves <team>`
  - `linear search <space> <word>...` or `linear search --all <word>...`
  - `linear usage` alone or with `--json`
  - `pr check <space> <card>`
  - `pr checks <url>` alone or with `--json`
  - `pr diff <url>`
  - `pr view <url>` alone or with `--json`
  - `profile ls`
  - `space automerge <name>` alone or with `--json`
  - `space ls`
  - `space retry <name>` alone or with `--json`
  - `space team <name>` with no teams
  - `stack` alone or with `--json`
  - `status`
  - `task asks <space>` or `task asks --all`, alone or with `--json`
  - `task digest <space>` or `task digest --all`, alone or with a day or `--json`
  - `task events`
  - `task findings <space> <repo>`
  - `task flags <space>` alone or with `--json`
  - `task handover <space> --check` or `task handover --all --check`, alone or with `--json`
  - `task handover <space> <card> --check` alone or with `--json`
  - `task log`
  - `task ls`
  - `task report <space>` or `task report --all`, alone or with a period or `--json`
  - `task screen <space> <card>` alone or with `--json`
  - `task shells <space> <card>` alone or with `--json`
  - `task stack <space> <card>` alone or with `--json`
  - `tests` alone or with `--json`
  - `tests fast` alone or with `--json`
  - `tests ls` alone or with `--json`
  - `usage` alone or with `--json`
  - `web status` alone or with `--json`

  Any other command stops before it does anything and says so, and the hand-off store is opened read-only.
- **A test case to try a command that changes the machine.**
  Each case has a throwaway home and stand-ins for Herdr and Linear.
- **`OCNUS_LIVE=1 ./cli/ocnus …` only when the human asks for it.**
  It runs the worktree's copy on the real machine, as the main checkout's would, for that one run.
  The env file cannot set it.

The guard is `cli/lib/guard.sh`.
It lists the commands a worktree's copy may run, so a new command is refused there until it is added to that list, and it is added only if it changes nothing.
The list above is the only one in the docs, and a new read command goes into it, into the guard's `is_read` and into the Usage list `ocnus help` prints, together.
`case_guard_allows_what_claude_md_lists_and_nothing_more` in `test/guard.sh` checks the list above against `is_read` both ways: it fails when the guard refuses a command line an item allows, and when the guard runs a command of that Usage list that no item names.

The repo's own skill in `.claude/skills/gotchas/` lists the traps that fix commits paid for in the shell code, each with what to do instead, and Claude Code brings it up once a file under `cli/` or `test/` is read or changed, so a commit that fixes a bug one such trap caused adds its line there.

## Reviewing a change

To review a change, or to check what the reviewer found, start the `ocnus-reviewer` or the `ocnus-verifier` subagent, not `general-purpose`.
They are the dev profiles, `reviewer` and `verifier`, and their sources are in `.claude/profiles/`.
A clone that is the live copy writes them into `~/.claude/agents` at `ocnus install`, at `ocnus update` and at each `ocnus profile set` for the reviewer or the verifier, so any session on this machine can start them by name.
Each runs on the model and effort `~/.config/ocnus/settings.json` names for it, Opus at `xhigh` unless changed with `ocnus profile set <reviewer|verifier> <model|effort> <value>`.
A change to a source in a worktree reaches them only once it has merged and the live copy has run `ocnus update`.
Each has only the tools it uses, and carries the rules every prompt to them used to repeat: which docs to read, bash 3.2, the read-only worktree and the `mktemp -d` scratch folders, the real Herdr and Linear left alone, the env file and its key never read, no subagents of its own, and how to report.
So give it only what to check: the branch, diff or files, and what to look for.
The `ocnus-reviewer` grades what it finds; the `ocnus-verifier` tries to refute each finding and judges it `fix-now`, `fix-later` or `skip`.

The phase profiles in `agents/`, `write-up` and `build`, are a different thing: the ones `task new` and `task build` start `claude` with, which `ocnus install` links into `~/.claude/agents`.
Each starts with `--model=` and `--effort=` from the same settings file, for the write-up phase and for the build phase.
A researched card, which asks a question before it is written up, runs on the write-up profile from its research step on, which can search and read the web and has no Edit or Write tool.

## Herdr's docs

Herdr's docs for mods are `AGENTS.md`, `herdr.d.ts` and `gpui-kit.d.ts` in `~/.config/herdr-app`.
They are large, so never read one whole.
Find the part you need: list the headings with `grep -n '^#' ~/.config/herdr-app/AGENTS.md`, where a section ends at the next heading of its level, or grep a `.d.ts` file for the declaration, such as `export function exec`.
Then read only that range, with `sed -n '<from>,<to>p'` or `Read` with an offset and a limit.

## Checking a mod change

On a card that changes a file under `herdr/mods/`, the build step and the review step load the `mod-check` skill, in `.claude/skills/mod-check/`, and check the change with it before anything is pushed.
On a card that changes no file under `herdr/mods/`, neither step uses it.
The running Herdr loads the live copy's mods, not the worktree's, so nothing on screen shows the change before it merges.
The skill's `spec-diff.sh` diffs the element tree that `herdr-app check <mod> --print-spec` builds for the worktree's copy of each mod the change touches against origin/main's copy.
For each Done when item about what a mod shows, the build step's hand-off and the review step's Review say whether that diff shows it met, shows it not met, or cannot show it.
The skill also says how to draw a new face under `checking()`, so that it is in the spec, and what check cannot show.
For what the diff cannot show, such as clipping, text width and position, the skill's `window.sh` starts a second Herdr window on the worktree's mods, takes a `herdr-app shot` of it, and stops it.
That window has a home and a herdr-core of its own, and the worktree's `cli/` first on its `PATH`, so its mods run the worktree's guarded `ocnus`, and the human's window, its home, the live copy's mods and the human's terminals are left as they were.
On a card that changes a file under `herdr/mods/`, and on no other, the build step and the review step may start one app: the second Herdr window that the skill's `window.sh` starts, as the human allowed on LAB-329.
On any other card, in this repo or another, they start no app.
It is for work on this repo alone, and npm does not ship `.claude/`.

## After a pull request merges

This is for working on ocnus from a clone that is the live copy: the one this machine's `ocnus` command and Herdr's links run from.
A Claude Code session that worked in a worktree under `.claude/worktrees/` cleans up in one call once its pull request has merged.
Leave the worktree first, so that the session is back in the live checkout, then run this there:

```sh
scripts/after-merge <name>
```

`<name>` is the worktree's folder under `.claude/worktrees/`.
Run it instead of doing what it does by hand.
It checks that every commit on the branch is in `main` on GitHub, and that the worktree has nothing that removing it would lose, such as uncommitted changes or ignored specs under `docs/`.
Then it removes the worktree and deletes its branch with `git branch -d`.
When the live checkout is on `main` with no changes and can fast-forward, it also runs `cli/ocnus update`, which pulls, and `cli/ocnus status`; otherwise it says why it left the checkout alone.
When a check fails, or the session still has the worktree locked, it changes nothing and says why.
It never merges and never forces anything.
It is not for the task worktrees that `ocnus task start` makes.

## Versions and releases

**Never change `"version"` in `package.json` as part of a feature or fix PR.**
Parallel PRs would conflict on that line, and a merge is not a release.

**Cut a release only when the user asks for one.**
A release reaches every machine installed through npm on the `release` channel the next time it runs `ocnus update`.

[Releasing](guide/releasing.md) says how to pick a release's level and cut it, and how each push to `main` is published as a merge build.
