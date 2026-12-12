# The `test-runs` mod

The Test runs section, right under CPU: the runs of ocnus's own tests going on this machine, a row each with its card or folder, how it is going, how long ago it started and the processors it holds, and whether `ocnus tests` has them share the processors or queue.
It is one line with no run going, a row taller for each run going, and never takes room another section of the sidebar needs.
See [The Test runs section](#the-test-runs-section).

## The Test runs section

On the `default` layout, the Test runs section sits in the sidebar right under CPU, with the same line above it as the Usage and CPU sections: the runs of ocnus's own tests going on this machine, and whether `ocnus tests` has them share the processors or queue.
So you can see why the CPU looks as it does, and why a run still shares after a switch to queue, without leaving Herdr.

- **Its first line is `Test runs`, with `share` or `queue` at its right**: which way `ocnus tests` is set (see [Setting up a machine: test runs](../../../guide/setting-up/test-runs.md)).
  With no run going, that one line is all it is, and says `No test runs going`.
- **A row for each run going**, in the order the runs started, which is the order the waiting ones get their turns.
  A row shows the run's card, such as `LAB-241`, when it was started in a task's folder, and its folder's name otherwise; how it is going, `sharing`, `waiting`, `its turn`, `fast track` or `OCNUS_TEST_JOBS`, with `old mode` after it in yellow for a run started before a switch that still goes the way it started; how long ago it started, its wait for a turn included, such as `13m 02s`; and the processors it holds out of the machine's, such as `5/10`.
  Over a marked row, the tooltip says what the mark means.
- **A run that goes between machines has a row too** (see [Setting up a machine: test runs on another machine](../../../guide/setting-up/test-runs-on-another-machine.md)).
  A run sent from here to another machine shows as the card's run on it, such as `LAB-695 on mac-b`, doing `on mac-b`, with none of this machine's processors.
  On the machine it went to, it shows as the card's run from this one, such as `LAB-695 from mac-a`.
  A longer name such as these takes more of the row, and how it is going takes less.
- **It is as tall as what it shows**, with no click: one line with no run going, a row taller for each run going, and smaller again as runs end.
  It resizes its own block, and Herdr keeps that size as a click of the layout's, in `~/.config/herdr-app/layouts/.state/`, never in `default.json`.
- **It never takes room another section needs.**
  It grows only into what the window has left once every other section of the sidebar has its size and each list its least height.
  When that is short of a row for every run, the rows that fit show, the first ones in that order, and a last line, `+N more`, says how many more runs there are; with room for one line alone, that line says it.
  A window made taller or shorter shows more rows or fewer from the next read.
- **It reads every 2 seconds** while the window can be seen, with `ocnus tests ls --json`, and works nothing out itself: each run's name, how it is going, its mark and what the mark means, how long ago it started and the processors it holds come from the command.
  So a run that starts, ends or gets its turn, and a switch of the setting, show within a few seconds.
  When `ocnus` is not on Herdr's `PATH`, it runs the copy the mod is linked from.
- **When it cannot read the runs or the setting**, its one line says why, as `ocnus tests ls` does, and an `ocnus` from before `tests ls` says to run `ocnus update`.
  The rest of the sidebar works as before.
- **On the sidebar's rail** it shows only how many runs are going.
- **It only shows.**
  The settings button, `ocnus tests share` and `ocnus tests queue` switch the setting.
