# Setting up a machine: test runs

The [settings file](profiles.md) also says how the runs of ocnus's own tests on this machine (`npm test`, in a clone of ocnus or a worktree of one) use its processors, as `"tests": "share"` or `"queue"` beside `"profiles"`.

```sh
ocnus tests          # say which is set (--json for programs)
ocnus tests queue    # have test runs go one at a time
ocnus tests share    # have them share the processors again
ocnus tests ls       # list the test runs going, and how each uses the processors (--json for programs)
ocnus tests fast     # list the cards on the fast track (--json for programs)
ocnus tests fast <card> on    # put a card on the fast track; off takes it off
ocnus tests send on  # have a run that would wait its turn go by itself to a free machine; off stops it
```

- **They share until you choose otherwise.**
  With no `"tests"` in the file, or no file, the runs share, and `install` and `update` never write one.
  Sharing, runs going at the same time run one case per processor between them, through `test-runs` in `~/.config/ocnus`.
- **`tests` says which is set.**
  `--json` prints the same as one line for programs, with the file it is kept in and whether sending is on: `{"file":"…/settings.json","tests":"share","send":false}`, so a mod can read it.
- **`tests share` and `tests queue` set it**, leaving the rest of the file as it is.
  Anything else is refused, naming both, and the file is left as it was.
  With no file yet, either makes one that names every profile on the defaults.
  A `"tests"` that is not `"share"` or `"queue"` makes the file not valid settings, which each command that shows or sets a setting says, and so do `task new`, `task build` and `ocnus status`.
- **With `queue`, a run waits its turn.**
  A run that starts while another is going prints that it is waiting, and how many runs are ahead of it, again each time that number changes, and starts no case until none that started before it is going.
  Then it takes the processors as a run that shares does, so that alone it has them all.
  Runs that wait start in the order they started, and a run with `OCNUS_TEST_JOBS` set waits its turn too, then runs that many cases at a time.
- **The fast track lets a small fix skip the queue.**
  When one fix unblocks other cards, such as a fix to a flaky test, put its card on the fast track with `ocnus tests fast <card> on`, and take it off with `off`.
  With `queue`, a run started in that card's task, in a worktree there or in the folder itself, that names areas, as `npm test -- runner` does, says it is on the fast track and starts at once, however many runs are ahead of it.
  It takes the processors as a run that shares does, beside the run that has its turn, which carries on without stopping and takes no new processor past its share, so the fast run's first case starts as soon as one of that run's cases ends.
  The runs waiting keep their order, and a run that starts after it waits for it, as for any run ahead.
  A run of the whole suite, which names no area, still waits its turn, even for a card on the fast track, and so does every run of a card that is not on it.
  With `share` there is no queue to skip, so a card on the fast track changes nothing.
- **Only you put a card on the fast track.**
  `tests fast <card> on` and `off` are refused in the session of an agent ocnus started, so an agent cannot put its own runs on it.
  The list is `"fast"` in the settings file, as `["LAB-548"]`, and a card stays on it until you take it off.
  In Herdr, the card list marks each card on it with `fast track`, so you can see which are on it (see [The card list](../../herdr/guide/mods/card-list.md#the-card-list)).
  A `"fast"` that is not a list of card IDs makes the file not valid settings.
  `tests fast` lists the cards on it, and `--json` prints them as one line for programs: `{"file":"…/settings.json","tests":"queue","fast":["LAB-548"]}`.
- **A run stopped part-way lets the next one start.**
  After Ctrl-C, the run waiting behind it starts at once, though a case the stopped run had going runs to its end and keeps its processor until then.
  After `kill -9`, the run waiting finds that the one ahead has gone, and starts.
- **A run keeps its folders in one folder of its own**, `ocnus-test-run.<its pid>.<…>` in `$TMPDIR`, or in `/tmp` where that is not set, with the folder of each of its cases inside it.
  It removes that folder however it ends: as it exits, once its cases are over or it is stopped with Ctrl-C or TERM, or, when a case it had going runs on after Ctrl-C, as the last such case ends.
  So a case that is killed, or a process a case leaves going that writes into the case's folder after the case has ended, leaves nothing behind.
  A run killed with `kill -9` removes nothing, so the next test run removes its folder as it starts, once none of its cases is still going, and touches no other folder in `$TMPDIR`.
- **Each run reads the setting as it starts**, with `jq` alone, so a run that is already going, or waiting, keeps to what it started with.
  A run that does not find `"queue"` there, with no file, no `jq` or a file that is not valid settings, shares.
- **`tests ls` lists the runs going**, from `test-runs` in `~/.config/ocnus`, in the order they started, which is the order the waiting ones get their turns, under the setting's sentence as `tests` says it.
  A line names its run's card, such as `LAB-241`, when the run was started in a task's folder, in a worktree there or in the folder itself, and its folder's name otherwise, such as `ocnus` for a clone.
  Then it says how the run is going, in one of five words: `sharing` the processors, `waiting` its turn, `its turn`, for the first run going with `queue`, which has the processors, `fast track`, for a run on the fast track, which is never marked, or `OCNUS_TEST_JOBS`, for a run with that set.
  Last come how long ago the run started, its wait for a turn included, such as `13m 02s ago`, and how many processors it holds now out of the machine's, such as `5/10 processors`: one for each case it has going, so a run with `OCNUS_TEST_JOBS` set can hold more than there are.
- **`old mode` marks a run started before the switch** that still goes the way it started, since a run reads the setting only as it starts.
  With `queue`, it is a run sharing the processors, or running with `OCNUS_TEST_JOBS`, beside a run that started before it; with `share`, a run still waiting its turn.
  A run that waited its turn under `queue` and now has the processors reads `its turn`, and is not marked.
  The mark changes nothing: it says why a run still shares, or waits, after the switch.
- **With no run going, `tests ls` says so in one line**, with the setting's sentence.
  A run whose process has gone, as after `kill -9`, has no line, and its entry stays in the pool until a test run removes it: `tests ls` only reads.
  When it cannot read the settings or the pool, or has no `jq`, it says why in one line, as `tests` does, and exits non-zero.
- **`tests ls --json` prints the same as one line** for programs: `{"file":"…/settings.json","tests":"queue","cpus":10,"note":null,"runs":[…]}`, with `note` `"No test runs going"` when there are none.
  Each run is `{"number","pid","name","card","folder","state","doing","mark","tip","age","slots","holds"}`: `card` is null outside a task, `state` is `share`, `wait`, `jobs`, `turn` or `fast`, and `doing` gives its words, `mark` is `"old mode"` or null, and `tip` says what the mark means, `age` is how long ago the run started, as text, and `holds` is its `slots` out of `cpus`, such as `"5/10"`.
- **In Herdr, the Test runs section shows the same**, right under CPU in the `default` layout's sidebar, reading `ocnus tests ls --json` every 2 seconds: one line with no run going, and a row taller for each run going, as far as the window has room (see [The Test runs section](../../herdr/guide/mods/test-runs.md#the-test-runs-section)).
- **In Herdr, the settings button shows it and switches it** between share and queue with a click, through these commands (see [The settings button](../../herdr/guide/mods/agent-settings.md#the-settings-button)).
- **In a worktree**, `./cli/ocnus tests`, `./cli/ocnus tests ls` and `./cli/ocnus tests fast`, each alone or with `--json`, read as the installed copy does; `share`, `queue`, `fast <card> on|off`, `send on|off` and `run` are refused.
- **`tests run <command>` is something else**: it runs a test command, whole suite or part, in any repo, and records the test run in the host's readings while recording is on (see [Recording the host: each test run](../recording-the-host/test-runs.md)).
  The build phase's skills run every test command through it.
  A run of `npm test` through it shares the processors, or waits its turn, as it does run alone.
- **A run can go to another machine of yours instead**, over SSH, with `OCNUS_TEST_ON` naming it, when that machine is idle and this one is busy (see [Setting up a machine: test runs on another machine](test-runs-on-another-machine.md)).
  With `ocnus tests send on`, a run that would wait its turn goes by itself to one that is free.
