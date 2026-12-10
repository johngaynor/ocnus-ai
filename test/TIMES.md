# Where a test run's time goes

A whole run of ocnus's tests takes a slot for each processor and keeps every processor busy.
This report measures where a run's time goes and what would make it finish sooner (LAB-572).
It changes nothing a run does: each change it recommends goes on a card of its own.

Every number here was taken on one Mac between 23:50 EST on 9 December 2026 and 00:53 EST on 10 December 2026, from commit `d82faeb`.
Each run has a name, such as M1, and [How the numbers were taken](#how-the-numbers-were-taken) gives each run's command, when it went, what else was going and what the probe printed, with the scripts that took the numbers.

## The short answer

- **A whole run alone took 525 s, 558 s and 585 s (M1, M2 and M3), with all 2,233 cases passing each time.**
  That is 0.24 to 0.26 s of the run for each case.
- **The processors are what a run waits for.**
  They were 99% busy through each run.
  The run's cases used 63 to 68% of the processors' time, and everything else on the machine, the other cards' agents and Herdr among it, used 31 to 36%.
  The more the rest of the machine used, the longer the run took: 525 s while it used 1,597 processor-seconds, 585 s while it used 2,082.
- **macOS's check of new programs takes none of a run's time on this Mac.**
  It checked 0 to 5 programs on the whole machine during each run, and the probe ran 20 new scripts as fast the first time as the second.
- **A quarter of the cases' processor time is starting programs.**
  Worked out from the counting run, C1, the cases' 528,000 starts of the programs they find on their `PATH` cost about 910 of their 3,557 processor-seconds: `jq`, `git`, `bash` scripts, `sqlite3` and `sed` most of all.
- **The `stack` area is 23% of the cases' time, and the `task-*` areas 33%.**
  Each of the `stack` area's slow cases runs several passes of the watch, and most build a demo of their own before they start.
- **Building each of the `stack` area's demos once a run, and calling the real `git` rather than `/usr/bin/git`, would each take about 17 to 19 s off a run.**
  Both are worked out, not measured.

The [recommendation](#recommendation), below, gives the changes in order of the time each would take off a whole run, and what is not worth doing.

## A whole run alone

M1, M2 and M3 are whole runs, `npm test`, each with no other test run going: from its turn in the pool to its last line, M1 took 525 s, M2 558 s and M3 585 s.
All 2,233 cases passed in each.
They ran back to back, M3 because M1's and M2's walls differ by more than 5%.

The processors were busy all through each run (`cpu.sh`, from `iostat`, the whole machine, each second of the run):

| Run | Wall | User, sys, idle | Processor-seconds | The cases' | macOS's check's | Everything else's | The cases' per second of the run |
|---|--:|---|--:|--:|--:|--:|--:|
| M1 | 525 s | 37.6%, 61.1%, 1.2% | 5,230 | 3,557 (68.0%) | 6 | 1,597 (30.5%) | 6.8 |
| M2 | 558 s | 38.9%, 60.0%, 1.0% | 5,560 | 3,603 (64.8%) | 6 | 1,890 (34.0%) | 6.5 |
| M3 | 585 s | 39.5%, 59.4%, 1.0% | 5,820 | 3,667 (63.0%) | 6 | 2,082 (35.8%) | 6.3 |

The cases' processor time is their user and sys time, added up from the times file.
macOS's check's is what `XprotectService` and `syspolicyd` used meanwhile, from the samples: 0 s and 6 s in each run.
Everything else's is the busy share of the processor-seconds, less the cases' and the check's (`summary.sh`).
With no test run going, in the quiet half minute of `quiet.sh`'s turn, the processors were 76.3% idle, so the rest of the machine kept about 2.4 of the 10 busy.
During the runs it took 3.1 to 3.6 of them.

The cases needed about the same processor time in each run, 3,557 to 3,667 s, and each run took longer the more of the processors the rest of the machine took.
So the last column is the rule this report uses to turn processor time into a run's time: each 6.5 processor-seconds the cases save takes about 1 s off a run.

The cases' wall times add up to 5,140 s in M1, ten cases' worth of its 525 s: ten cases were going all through it.
Their processor time is 69% of their wall time, 1,558 s user and 1,999 s sys.
The 87 cases over 10 s take 27% of their wall time, the 249 over 5 s take 49%, and the 997 under 1 s take 8%.

## Where the time goes

While M1 went, `sample.sh` listed every process under the run once a second: 498 samples, one every 1.05 s, each with 10.0 of the run's workers going.
`classify.awk` puts each worker, in each sample, in the first of these that applies to it: no case going; a program of its case waiting on macOS's check; a `sleep` going; a process running; waiting on something else.
A class's samples, times the time between them, are its worker-seconds.

| What a worker was doing | M1 | M2 | M3 |
|---|--:|--:|--:|
| A process of its case running on a processor | 3,926 (75.1%) | 4,132 (74.3%) | 4,403 (75.5%) |
| Waiting on something else, such as the disk, a pipe or a child | 917 (17.5%) | 1,004 (18.1%) | 1,019 (17.5%) |
| A `sleep` of its case going | 225 (4.3%) | 245 (4.4%) | 238 (4.1%) |
| No case going: waiting for a slot, or starting or ending | 156 (3.0%) | 180 (3.2%) | 172 (2.9%) |
| A program of its case waiting on macOS's check | 1 (0.0%) | 0 (0.0%) | 1 (0.0%) |

The numbers are worker-seconds, and the share of the run's.
With every processor busy, a case whose process is ready to run often waits for a processor, and it counts as running then too: so the first row is how much of the run the cases wanted a processor, not how much they had one.

### What runs on the processors

`running.awk` counts the program of each process under a case that was running in a sample, in M1's samples:

| Program | Running, in M1's samples | Share |
|---|--:|--:|
| A process being started or ended, shown as `(bash)` | 1,328 | 32.5% |
| `bash cli/ocnus`, the CLI | 1,019 | 25.0% |
| `git`, and `(git)` being started or ended | 497 | 12.2% |
| `sqlite3`, and `(sqlite3)` | 265 | 6.5% |
| `(jq)` | 209 | 5.1% |
| `(env)` | 88 | 2.2% |
| `bash test/run.sh`, the run's workers | 83 | 2.0% |
| `(sed)` | 77 | 1.9% |
| `(ln)` | 76 | 1.9% |
| `(cat)` | 52 | 1.3% |
| `node` | 46 | 1.1% |
| Others | 344 | 8.4% |
| **All** | **4,084** | **100%** |

A name in brackets is what `ps` shows for a process whose arguments it cannot read, as one that is starting or ending.
`(bash)` is most often a subshell or a command substitution of a script, or a script starting.
M2 and M3 give the same shares to within about a point.
The machine started 781,244 programs in M1's 524 s, 1,491 a second, against 166 a second in the quiet half minute (`checks.sh`).

### Starting programs

C1, the counting run, is a whole run in which a wrapper in front of each common program notes the program, then runs it (`count-starts.sh`).
Its cases started 527,866 programs they found on their `PATH`, 236 a case.
Each start costs the processor time that `starts.sh` measured in `quiet.sh`'s turn, with no test run going: 1.0 ms for a program such as `mkdir`, 1.1 ms for `sed`, `awk`, `grep` or `cat`, 1.6 ms for `sqlite3`, 2.3 ms for `jq` and for a `bash` script started through `#!/usr/bin/env bash`, and 5.3 ms for `git`.
Worked out that way, the cases spent 913 processor-seconds starting programs, a quarter of M1's 3,557 (`startcost.sh`):

| Program | Starts | A case | CPU each (ms) | CPU (s) |
|---|--:|--:|--:|--:|
| `jq` | 95,925 | 43.0 | 2.25 | 215.8 |
| `git` | 36,220 | 16.2 | 5.29 | 191.6 |
| `bash`, a script | 45,796 | 20.5 | 2.32 | 106.2 |
| `sqlite3` | 54,082 | 24.2 | 1.62 | 87.6 |
| `sed` | 75,675 | 33.9 | 1.10 | 83.4 |
| `cat` | 51,079 | 22.9 | 1.10 | 56.3 |
| `env` | 22,187 | 9.9 | 0.98 | 21.7 |
| `mkdir` | 20,368 | 9.1 | 0.98 | 20.0 |
| `grep` | 17,243 | 7.7 | 1.10 | 19.0 |
| 34 others | 109,291 | 48.9 | 0.98 to 2.07 | 111.2 |
| **All** | **527,866** | **236.4** | | **912.8** |

It is a floor: a start costs more with every processor busy than on a quiet machine, and programs started by their full path, such as `/usr/bin/git`, are not in the count.

`git` starts cost more than they need to.
`/usr/bin/git` is a shim that finds the real `git` in the Command Line Tools and starts it: 200 starts through it took 1.35 s and 1.28 s, and 200 of the real one 0.58 s and 0.60 s (`gitshim.sh`), so the shim adds 3.6 ms to each start.

### The CLI's starts

C1's cases started `cli/ocnus` 9,268 times, 4.2 a case (`clicount.sh`).
The commands they started most were `task log` 1,367 times, `task handoff` 1,353, `task merges` 532, `task start` 520, `task new` 222, `install` 198, `status` 181, `task handover` 166 and `usage record` 159.

A start loads `cli/ocnus` itself, 44,833 bytes, and its index of `cli/lib`, `cli/lib.index`, 80,310 bytes, which loads each function's file on its first call.
In `quiet.sh`'s turn, 20 starts of each took this much processor time each (`clistart.sh`):

| Start | CPU each (ms) |
|---|--:|
| A `bash` script that does nothing | 2.4 |
| `cli/ocnus task ls`, with an empty home | 20.4 |
| `cli/ocnus help` | 32.7 |
| `cli/ocnus task log`, with an empty home | 43.4 |
| `cli/ocnus status`, with an empty home | 68.0 |

So even a start that does next to nothing, such as `task ls` with no spaces, spends 18 ms of processor time more than a script that does nothing.

### The `stack` area's demos

Most of the `stack` area's cases build a demo before they start: a space, repos with a bare origin each, and one or more slices started, pushed and reviewed, with passes of the watch.
`stacked_demo` is built once a run and copied into each case that needs it, and the others are built in each case.
`democost.sh` timed each demo built in a case of its own, one case at a time, with no other test run going:

| Demo | Wall (s) | CPU (s) | Cases that start from it |
|---|--:|--:|--:|
| `stacked_demo`, the run's one build of it | 3.04 | 2.68 | |
| `stacked_demo`, a copy of that build | 0.27 | 0.23 | 13 |
| `stack_demo` | 0.19 | 0.16 | 11 |
| `two_waiting_demo` | 0.67 | 0.58 | 13 |
| `github_stack_demo` | 2.11 | 1.85 | 11 |
| `web_demo` | 3.28 | 2.89 | 7 |
| `waiting_demo` | 2.67 | 2.36 | 7 |
| `three_slices_demo` | 3.31 | 2.92 | 7 |
| `further_down_demo` | 6.58 | 5.73 | 6 |
| `below_merges_demo` | 0.90 | 0.80 | 5 |
| `gitlab_below_merges_demo` | 3.06 | 2.73 | 5 |
| `nearer_demo` | 6.57 | 5.74 | 3 |
| `web_open_demo` | 3.35 | 2.96 | 2 |
| `fork_demo` | 3.69 | 3.24 | 2 |
| `gitlab_stacked_demo` | 2.75 | 2.47 | 1 |

The cases that start from each are those whose first demo it is, as `test/stack.sh` calls them.
A pass of the watch on `stacked_demo` took 0.71 s, with 0.62 s of CPU, and the slowest cases run several of them after their demo: `stack_moves_a_repo_up_into_the_nearer_slice_s_stack_on_github`, M1's slowest case at 47 s, runs five after its demo.

### Sleeping, polling and timeouts

In 4.1 to 4.4% of the samples a case had a `sleep` going, and `classify.awk` counts the worker as sleeping then whatever else its case is doing.
C1's wrapper for `sleep` noted each one's length (`sleeps.sh`):

- **Polls**, which end as soon as what they wait for happens: 1,533 of 0.05 s, 1,226 of 0.1 s, 145 of 0.2 s and 1 of 0.5 s, 229 s asked for in all.
- **Stand-ins that wait to be stopped**, such as a process for `ocnus web` or a test run, which the case starts in the background and stops once it is done: 26 of 600 s and 5 of 60 s, which run beside the case's own work.
- **Fixed waits**, which run their full length in a run that passes: 42 of 1 s and 4 of 2 s, 50 s in all.

With every processor busy, a case that sleeps leaves its processor to another case, so these add little or nothing to a run.

### macOS's check of new programs

macOS checks a program file the first time it is run, and the process that runs it waits until the check is done.
On this Mac the check took nothing during these runs.
On the whole machine it checked 5, 1 and 0 programs during M1, M2 and M3, while 781,244 to 810,808 programs started, and no program was waiting on it in any second of them (`checks.sh`, from `asp.sh`'s counters).
The probe, before and after each run, ran 20 new scripts in 0.05 to 0.19 s the first time and about as long the second, and in `quiet.sh`'s turn in 0.050 s the first time and 0.049 s the second.

On 2026-12-05 the same probe took 3.5 s the first time on a quiet machine and 0.05 s the second, and the check was where most of a run's time went: its cases spent 83% of their time waiting on it.
So the check was on then and is off now, likely because herdr-core, which runs each tab's terminal, now holds the Developer Tools permission, which has macOS skip the check for what it starts.
The permission store cannot be read to show it.

**On another Mac**, run `probe.sh` with no test run going.
If the first run of the 20 new scripts takes far longer than the second, as it did on 2026-12-05, the check is on, and the numbers in this report do not hold there: the stand-ins each case writes are new programs, which the check makes each case wait for.
If both take about as long, as here, the check is off.
`summary.sh`'s line for macOS's check says the same of a measured run: thousands of programs checked in a run while it is on, and none or a few while it is off.

## The slowest areas and cases

M1's cases, added up by area, slowest first (`areas.sh M1.times`), in seconds, with each area's share of all the cases' wall time:

| Area | Cases | Wall | User | Sys | CPU | CPU share of wall | Share of the cases' wall |
|---|--:|--:|--:|--:|--:|--:|--:|
| `stack` | 103 | 1,201.4 | 335.9 | 495.9 | 831.8 | 69% | 23.4% |
| `task-handover` | 98 | 464.8 | 133.0 | 192.8 | 325.8 | 70% | 9.0% |
| `task-merges` | 49 | 280.5 | 84.6 | 113.0 | 197.6 | 70% | 5.5% |
| `handoff-view` | 36 | 208.5 | 84.0 | 65.9 | 149.9 | 72% | 4.1% |
| `asks` | 54 | 184.1 | 54.7 | 70.8 | 125.6 | 68% | 3.6% |
| `task-chain` | 40 | 178.0 | 53.5 | 72.4 | 125.9 | 71% | 3.5% |
| `handoff-cards` | 42 | 168.6 | 59.3 | 62.4 | 121.7 | 72% | 3.3% |
| `runner` | 52 | 147.6 | 38.4 | 64.9 | 103.3 | 70% | 2.9% |
| `profile` | 91 | 144.3 | 48.8 | 56.8 | 105.6 | 73% | 2.8% |
| `install` | 100 | 142.6 | 42.8 | 55.0 | 97.7 | 69% | 2.8% |
| `task-new` | 51 | 128.1 | 40.8 | 46.3 | 87.1 | 68% | 2.5% |
| `guard` | 39 | 92.8 | 32.0 | 35.8 | 67.9 | 73% | 1.8% |
| `task-research` | 19 | 89.8 | 29.6 | 32.4 | 62.0 | 69% | 1.7% |
| `task-close` | 38 | 88.6 | 26.5 | 36.0 | 62.4 | 70% | 1.7% |
| `brainstorm` | 44 | 87.9 | 26.8 | 29.5 | 56.3 | 64% | 1.7% |
| `handoff` | 71 | 76.7 | 30.7 | 27.4 | 58.1 | 76% | 1.5% |
| `web` | 62 | 68.6 | 27.4 | 17.7 | 45.1 | 66% | 1.3% |
| `task-start` | 49 | 64.3 | 18.6 | 27.2 | 45.8 | 71% | 1.3% |
| `brief` | 14 | 60.8 | 16.3 | 20.6 | 37.0 | 61% | 1.2% |
| `task-wake` | 9 | 60.7 | 18.1 | 24.2 | 42.3 | 70% | 1.2% |
| `task-start-card` | 34 | 51.5 | 15.2 | 21.3 | 36.5 | 71% | 1.0% |
| `handoff-merge` | 37 | 50.1 | 16.8 | 19.7 | 36.5 | 73% | 1.0% |
| `task-restart` | 16 | 49.4 | 11.8 | 14.5 | 26.3 | 53% | 1.0% |
| `after-merge` | 13 | 46.6 | 6.0 | 12.7 | 18.7 | 40% | 0.9% |
| `pr` | 16 | 40.0 | 12.2 | 13.8 | 26.1 | 65% | 0.8% |
| `uninstall` | 26 | 38.9 | 10.7 | 17.9 | 28.5 | 73% | 0.8% |
| `task-review` | 27 | 38.2 | 12.6 | 14.7 | 27.2 | 71% | 0.7% |
| `orchestrate` | 27 | 38.2 | 13.1 | 13.0 | 26.0 | 68% | 0.7% |
| `linear-cards` | 53 | 37.9 | 11.8 | 14.7 | 26.5 | 70% | 0.7% |
| `task-finish` | 20 | 37.9 | 11.4 | 16.3 | 27.7 | 73% | 0.7% |
| `task-agent` | 30 | 34.8 | 8.8 | 12.3 | 21.1 | 61% | 0.7% |
| `linear-key` | 48 | 34.6 | 8.8 | 14.9 | 23.7 | 69% | 0.7% |
| `handoff-opened` | 18 | 33.9 | 16.1 | 9.6 | 25.7 | 76% | 0.7% |
| `space` | 70 | 32.7 | 11.5 | 13.7 | 25.2 | 77% | 0.6% |
| `host-agents` | 20 | 32.0 | 8.1 | 13.2 | 21.3 | 67% | 0.6% |
| `handoff-approval` | 19 | 31.1 | 12.0 | 9.9 | 21.9 | 70% | 0.6% |
| `progress` | 11 | 28.5 | 6.5 | 11.2 | 17.7 | 62% | 0.6% |
| `handoff-usage` | 10 | 28.2 | 12.4 | 9.3 | 21.7 | 77% | 0.5% |
| `task-resume` | 12 | 26.5 | 7.5 | 9.3 | 16.8 | 63% | 0.5% |
| `host-recorder` | 28 | 24.7 | 6.8 | 10.5 | 17.3 | 70% | 0.5% |
| `mod-check` | 19 | 22.6 | 3.2 | 7.9 | 11.1 | 49% | 0.4% |
| `task-setup` | 14 | 21.4 | 5.9 | 8.9 | 14.8 | 69% | 0.4% |
| `events` | 15 | 20.9 | 6.5 | 7.1 | 13.6 | 65% | 0.4% |
| `usage` | 18 | 20.3 | 5.8 | 7.5 | 13.3 | 65% | 0.4% |
| `linear-new` | 19 | 18.5 | 5.4 | 7.9 | 13.4 | 72% | 0.4% |
| `task-billing` | 9 | 18.4 | 4.5 | 6.6 | 11.1 | 60% | 0.4% |
| `task-take` | 6 | 18.2 | 5.3 | 7.7 | 13.0 | 71% | 0.4% |
| `handoff-team-moves` | 12 | 18.0 | 5.7 | 6.5 | 12.3 | 68% | 0.4% |
| `linear-move` | 30 | 17.9 | 5.5 | 7.5 | 13.0 | 72% | 0.3% |
| `host-tests` | 14 | 17.4 | 4.5 | 6.3 | 10.8 | 62% | 0.3% |
| `linear-block` | 10 | 17.0 | 5.0 | 6.7 | 11.7 | 69% | 0.3% |
| `host-card-report` | 12 | 16.9 | 5.3 | 5.2 | 10.5 | 62% | 0.3% |
| `host-report` | 17 | 16.0 | 4.2 | 5.9 | 10.1 | 63% | 0.3% |
| `linear-relate` | 12 | 15.8 | 4.1 | 5.9 | 10.0 | 63% | 0.3% |
| `linear-write` | 40 | 15.3 | 4.6 | 6.3 | 10.9 | 71% | 0.3% |
| `linear-slices` | 20 | 14.8 | 4.6 | 6.0 | 10.6 | 72% | 0.3% |
| `linear-read` | 23 | 12.5 | 3.6 | 4.7 | 8.3 | 66% | 0.2% |
| `task-recording` | 9 | 12.1 | 3.0 | 4.3 | 7.3 | 61% | 0.2% |
| `linear-edit` | 16 | 11.8 | 4.0 | 5.2 | 9.2 | 78% | 0.2% |
| `task-digest` | 8 | 11.4 | 3.6 | 4.4 | 8.0 | 70% | 0.2% |
| `banner` | 8 | 10.5 | 2.9 | 4.5 | 7.4 | 71% | 0.2% |
| `task-shells` | 6 | 9.1 | 2.8 | 3.5 | 6.3 | 69% | 0.2% |
| `handoff-quick` | 5 | 9.1 | 3.7 | 2.8 | 6.5 | 71% | 0.2% |
| `test-runs` | 11 | 8.7 | 3.3 | 3.5 | 6.8 | 78% | 0.2% |
| `task-folders` | 8 | 7.4 | 3.5 | 2.2 | 5.7 | 78% | 0.1% |
| `docs` | 18 | 7.1 | 2.1 | 3.1 | 5.2 | 74% | 0.1% |
| `rules` | 9 | 7.1 | 3.5 | 2.5 | 5.9 | 84% | 0.1% |
| `task-turns` | 3 | 6.6 | 1.8 | 2.4 | 4.2 | 64% | 0.1% |
| `release` | 22 | 6.5 | 1.8 | 3.0 | 4.8 | 73% | 0.1% |
| `linear-search` | 9 | 5.8 | 1.8 | 2.5 | 4.3 | 75% | 0.1% |
| `memory` | 11 | 5.2 | 2.5 | 1.7 | 4.2 | 81% | 0.1% |
| `task-flags` | 8 | 4.7 | 1.7 | 1.7 | 3.5 | 74% | 0.1% |
| `task-subagents` | 4 | 4.0 | 1.3 | 1.5 | 2.8 | 71% | 0.1% |
| `skills-breakdown` | 17 | 3.9 | 0.9 | 1.5 | 2.4 | 62% | 0.1% |
| `skills-review` | 24 | 3.7 | 0.9 | 1.7 | 2.6 | 71% | 0.1% |
| `skills-pr` | 23 | 3.3 | 0.9 | 1.7 | 2.7 | 80% | 0.1% |
| `skills-stack` | 14 | 3.1 | 0.6 | 1.1 | 1.7 | 53% | 0.1% |
| `linear-comment` | 8 | 3.1 | 0.9 | 1.3 | 2.2 | 71% | 0.1% |
| `skills-quick` | 12 | 2.3 | 0.5 | 0.9 | 1.4 | 63% | 0.0% |
| `skills-handoff` | 13 | 1.9 | 0.5 | 1.0 | 1.4 | 77% | 0.0% |
| `skills-build` | 14 | 1.9 | 0.5 | 0.9 | 1.4 | 77% | 0.0% |
| `skills-profiles` | 11 | 1.8 | 0.5 | 1.0 | 1.4 | 77% | 0.0% |
| `digest` | 6 | 1.7 | 0.6 | 0.6 | 1.3 | 74% | 0.0% |
| `ocnus-banner` | 4 | 1.7 | 0.4 | 0.5 | 0.9 | 52% | 0.0% |
| `skills-sections` | 6 | 1.4 | 0.3 | 0.5 | 0.8 | 58% | 0.0% |
| `skills-brief` | 10 | 1.4 | 0.3 | 0.7 | 1.1 | 78% | 0.0% |
| `skills-research` | 8 | 1.3 | 0.3 | 0.6 | 0.9 | 68% | 0.0% |
| `pr-checks` | 7 | 1.2 | 0.3 | 0.5 | 0.8 | 64% | 0.0% |
| `layout-switch` | 4 | 1.0 | 0.4 | 0.4 | 0.8 | 79% | 0.0% |
| `skills-sweep` | 5 | 0.7 | 0.2 | 0.3 | 0.5 | 72% | 0.0% |
| `skills-refresh` | 4 | 0.7 | 0.1 | 0.3 | 0.4 | 63% | 0.0% |
| `gotchas` | 2 | 0.6 | 0.3 | 0.2 | 0.5 | 76% | 0.0% |
| **All** | **2,233** | **5,140.0** | **1,558.3** | **1,998.7** | **3,557.0** | **69%** | **100.0%** |

M2 and M3 give the same five slowest areas, in the same order, each with its share within half a point of M1's.
By family, the areas whose names start with the same word up to their first `-`, added up the same way:

| Family | Cases | Wall | CPU | CPU share of wall | Share of the cases' wall |
|---|--:|--:|--:|--:|--:|
| `task` | 567 | 1,706.5 | 1,181.2 | 69% | 33.2% |
| `stack` | 103 | 1,201.4 | 831.8 | 69% | 23.4% |
| `handoff` | 250 | 624.3 | 454.3 | 73% | 12.1% |
| `linear` | 288 | 204.9 | 143.7 | 70% | 4.0% |
| `asks` | 54 | 184.1 | 125.6 | 68% | 3.6% |
| `runner` | 52 | 147.6 | 103.3 | 70% | 2.9% |
| `profile` | 91 | 144.3 | 105.6 | 73% | 2.8% |
| `install` | 100 | 142.6 | 97.7 | 69% | 2.8% |
| `host` | 91 | 106.9 | 70.1 | 66% | 2.1% |
| `guard` | 39 | 92.8 | 67.9 | 73% | 1.8% |
| `brainstorm` | 44 | 87.9 | 56.3 | 64% | 1.7% |
| `web` | 62 | 68.6 | 45.1 | 66% | 1.3% |
| `brief` | 14 | 60.8 | 37.0 | 61% | 1.2% |
| `after` | 13 | 46.6 | 18.7 | 40% | 0.9% |
| `pr` | 23 | 41.3 | 26.9 | 65% | 0.8% |
| `uninstall` | 26 | 38.9 | 28.5 | 73% | 0.8% |
| `orchestrate` | 27 | 38.2 | 26.0 | 68% | 0.7% |
| `space` | 70 | 32.7 | 25.2 | 77% | 0.6% |
| `progress` | 11 | 28.5 | 17.7 | 62% | 0.6% |
| `skills` | 161 | 27.3 | 18.7 | 69% | 0.5% |
| `mod` | 19 | 22.6 | 11.1 | 49% | 0.4% |
| `events` | 15 | 20.9 | 13.6 | 65% | 0.4% |
| `usage` | 18 | 20.3 | 13.3 | 65% | 0.4% |
| `banner` | 8 | 10.5 | 7.4 | 71% | 0.2% |
| `test` | 11 | 8.7 | 6.8 | 78% | 0.2% |
| `docs` | 18 | 7.1 | 5.2 | 74% | 0.1% |
| `rules` | 9 | 7.1 | 5.9 | 84% | 0.1% |
| `release` | 22 | 6.5 | 4.8 | 73% | 0.1% |
| `memory` | 11 | 5.2 | 4.2 | 81% | 0.1% |
| `digest` | 6 | 1.7 | 1.3 | 74% | 0.0% |
| `ocnus` | 4 | 1.7 | 0.9 | 52% | 0.0% |
| `layout` | 4 | 1.0 | 0.8 | 79% | 0.0% |
| `gotchas` | 2 | 0.6 | 0.5 | 76% | 0.0% |

Every area spends 40 to 84% of its cases' wall time on a processor, and most of them about 70%: a slow area is slow because its cases do a lot, not because they wait.
15 of the 20 slowest cases are the `stack` area's:

| Case | Area | Wall (s) | User (s) | Sys (s) |
|---|---|--:|--:|--:|
| `stack_moves_a_repo_up_into_the_nearer_slice_s_stack_on_github` | `stack` | 46.92 | 13.21 | 19.77 |
| `log_reads_agents_from_herdr_core` | `handoff-view` | 39.38 | 16.22 | 12.25 |
| `stack_keeps_a_repo_moved_up_on_the_nearer_slice_till_it_merges` | `stack` | 33.99 | 9.82 | 14.38 |
| `stack_leaves_a_repo_github_rewrote_in_its_stack` | `stack` | 33.37 | 9.55 | 14.05 |
| `guard_runs_the_reads_and_changes_nothing` | `guard` | 30.80 | 10.34 | 11.98 |
| `stack_stacks_a_repo_on_the_nearest_slice_down_once_it_changes_it` | `stack` | 29.13 | 8.42 | 12.01 |
| `stack_wakes_an_agent_once_for_a_move_up_that_conflicts` | `stack` | 27.25 | 7.84 | 11.23 |
| `stack_moves_a_repo_onto_a_nearer_slice_once_it_changes_it` | `stack` | 24.91 | 7.20 | 10.39 |
| `stack_stacks_a_repo_on_no_slice_whose_work_git_cannot_tell` | `stack` | 22.94 | 6.67 | 9.43 |
| `stack_starts_a_repo_on_the_nearest_slice_down_that_changed_it` | `stack` | 22.36 | 6.42 | 9.20 |
| `stack_keeps_the_slice_above_a_rebuilt_slice_on_it` | `stack` | 22.35 | 6.13 | 9.57 |
| `stack_asks_again_above_a_slice_that_is_cancelled` | `stack` | 22.26 | 5.04 | 7.87 |
| `log_shows_a_watched_pull_request_as_today` | `handoff-view` | 21.39 | 8.40 | 7.10 |
| `task_new_sets_the_flow_label_aside_once_the_write_up_is_past_it` | `task-research` | 20.95 | 8.20 | 6.66 |
| `stack_puts_one_slice_on_a_slice_below_in_its_stack_on_github` | `stack` | 20.89 | 5.75 | 8.66 |
| `stack_stacks_a_repo_on_a_slice_below_whose_work_git_cannot_tell_but_github_has` | `stack` | 20.53 | 5.95 | 8.54 |
| `stack_restack_moves_a_repo_onto_a_nearer_slice` | `stack` | 20.47 | 6.06 | 8.63 |
| `pickup_of_a_slice_picks_up_the_whole_stack` | `task-handover` | 19.90 | 5.53 | 8.32 |
| `stack_rebuilds_only_a_repo_on_a_closed_slice` | `stack` | 19.87 | 5.78 | 8.30 |
| `stack_shows_each_stack_in_task_ls` | `stack` | 19.54 | 5.51 | 8.40 |

## Compared with 2026-12-05 and 2026-12-09

| Runs | Date | Commit | Cases | Wall | Wall per case | The cases' CPU | Workers waiting on macOS's check |
|---|---|---|--:|--:|--:|--:|--:|
| M1, J10a and J10b of 2026-12-05 | 2026-12-05 | `ba02dba` | 931 | 340 to 355 s | 0.37 to 0.38 s | 451 s, in that day's M1 | 83%, in that day's M1 |
| R1 and R2 of LAB-542 | 2026-12-09 | `51cb246` | 2,174 | 624 s | 0.29 s | 3,984 s, in R1 | 0% |
| M1, M2 and M3 | 2026-12-10 | `d82faeb` | 2,233 | 525 to 585 s | 0.24 to 0.26 s | 3,557 to 3,667 s | 0% |

The 2026-12-05 numbers are from this report as that day's runs left it, at `5a857f3`, and the 2026-12-09 numbers from LAB-542's research, measured with the same `measure.sh` and `summary.sh`.
Between 2026-12-05 and 2026-12-09 the check went off and the cases came to need nearly nine times the processor time, so the processors became the limit.
Since 2026-12-09 a run has 59 more cases and finishes 39 to 99 s sooner, 0.03 to 0.05 s sooner for each case, as LAB-562 to LAB-566 cut what the cases need: the CLI loads only what its command needs, cases set up their space without starting it, the `stack` area builds its stacked demo once a run, `machine_snapshot` reads a case's home in one pass, and redundant cases were dropped.
The cases' processor time fell by 317 to 427 s, 8 to 11%, while the cases grew by 3%.

## Recommendation

The changes worth making, in order of the wall time each would take off a whole run alone, which takes 525 to 585 s today (M1, M2 and M3).
Each turns the processor time it saves into a run's time at 6.5 processor-seconds for each second of the run, as M1 to M3 had it.

1. **Build each of the `stack` area's demos once a run, as `stacked_demo` is: about 19 s off.**
   Worked out, not measured.
   - *What would change:* `test/stack.sh`.
     Each demo that more than one case starts from is built once a run and copied into each case, as `stacked_once` and `stacked_copy` do for `stacked_demo`, with the case's folder written into its copies in place of the build's.
   - *The number:* each case after the first that starts from a demo would spend a copy's 0.23 s of CPU in place of the demo's own, 0.58 s for `two_waiting_demo` to 5.74 s for `nearer_demo` (`democost.sh`).
     For the demos `democost.sh` timed, that is 122 processor-seconds a run, on a quiet machine.
2. **Have the cases start the real `git`, not `/usr/bin/git`: about 17 s off.**
   Worked out.
   - *What would change:* the cases find the real `git`, the one `xcrun -f git` names, ahead of `/usr/bin/git`, as through a link to it in a folder of the run's at the front of their `PATH`.
   - *The number:* C1's cases started `git` 36,220 times, and the shim adds 3.6 ms to each start (`gitshim.sh`), of which about 3.0 ms is processor time, as 82% of a start of `git` is in `starts.sh`: 108 processor-seconds a run.

And three looks, each at what the cases start most, which may turn into such a change.
Each is given with the most it could take off a run: the time it would take off if those starts cost nothing.

3. **Find where the cases' 95,925 starts of `jq` come from, and whether fewer would do: at most 33 s off.**
   Worked out from C1's count and `starts.sh`: 216 processor-seconds a run.
   The count does not say which of them the CLI starts and which the tests' own helpers do.
4. **Find what a start of the CLI spends 18 ms of processor time on before its command does anything: at most 26 s off.**
   Worked out: C1's cases started `cli/ocnus` 9,268 times, and `task ls` on an empty home took 18 ms of processor time more than a script that does nothing (`clistart.sh`): 167 processor-seconds a run.
   Loading `cli/ocnus` and its index is part of it.
   The commands the cases start most are `task log` and `task handoff`.
5. **Find where the cases' 75,675 starts of `sed` come from: at most 13 s off.**
   Worked out the same way: 83 processor-seconds a run.

These would take little or nothing off on this Mac, so they are not worth making now:

- **Writing each stand-in once a run, so that macOS checks it once a run, not once a case.**
  Measured: macOS checked 0 to 5 programs in each run, and no case waited on it, so there is nothing for this to take off here.
  On a Mac whose check is on, as the probe shows, it would pay again: on 2026-12-05 a throwaway patch that did it took two thirds off a run.
- **More cases at a time than processors.**
  Worked out: the processors were 99% busy through each run, so more cases would only wait for them.
- **Fewer sleeps, polls or timeouts.**
  Worked out: the fixed waits come to 50 s of the cases' wall time, the polls end as soon as what they wait for happens, and a case that sleeps leaves its processor to another case.

The rest of the machine sets a run's pace too: the other work on it took 31 to 36% of the processors during each run, and the run that went beside the most of it took the longest.
Worked out, a run with all 10 processors to itself would take about 360 s, the cases' 3,557 processor-seconds of M1 over the 9.9 processors that were busy.
No change to the tests gives a run those processors back.

## How the numbers were taken

**The machine:** an Apple M4 with 10 processors, 4 performance and 6 efficiency, and 16 GB of memory, on macOS 26.5.2 (25F84), with bash 3.2.57, jq 1.8.2, sqlite3 3.51.0, git 2.50.1 (Apple Git-155, from the Command Line Tools), perl 5.34.1 and node 26.13.1.
Every number was taken between 23:50 EST on 9 December 2026 and 00:53 EST on 10 December 2026.

**The commit:** every run is of commit `d82faeb`, `main` as LAB-566 merged it, which has every change LAB-542 approved merged: LAB-562 (`21d0cb3`, `5f6c766`), LAB-563 (`c9442ff`, `4cd2c00`), LAB-564 (`39bf455`), LAB-565 (`bf40274`) and LAB-566 (`d82faeb`).
Each run is of a checkout of it, made with `git worktree add --detach <folder> d82faeb`; C1 and `democost.sh` add a throwaway change to theirs, given below and never committed.

**What else was running:** test runs on this machine go one at a time (`ocnus tests queue`), so each run waited its turn behind other cards' runs, then had the pool to itself: in every sample taken after its turn came, no other run was going and no other run held a slot (`alone.sh`).
No probe of another run went while one of them did (`inside.sh`).
The other cards' agents went on working meanwhile, in Herdr, as did Herdr and its mods, and two to six test runs, the other cards' and this report's own, were going or waiting in the queue as each run was queued (the `.meta` files' `runs:` lines).
In the quiet half minute of `quiet.sh`'s turn, with no test run going, the machine started 166 programs a second and its processors were 23.7% busy.
`top` listed the busiest processes in each run's `.meta` file, as the run was queued and as it ended: `kernel_task` and Herdr were among the four busiest in 7 of the 8 lists, and `WindowServer` in 6 (`busiest.sh`).

**The probe:** `probe.sh` times the first and the second run of 20 new scripts: when the first takes far longer than the second, macOS's check is on.
It was off for every run here.

**The runs:** each whole run is `measure.sh <checkout> <name> [<setting>]`, run in the folder its files go in.
It runs `ocnus tests run npm test` in the checkout, with `OCNUS_TEST_TIMES` set and the setting when there is one, and writes the probe, the load and the pool's runs into `<name>.meta` before and after.
A run's wall time is from its turn in the pool, in its samples, to its end, which `measure.sh` notes (`turn.sh`).
`summary.sh <name>` gives a run's numbers, `areas.sh <name>.times` its areas, families and 20 slowest cases, `running.awk <name>.ps` the programs running under its cases, `alone.sh <name>` whether another run went beside it, and `inside.sh <name>` the probes in it.
Each run was queued once the one before it had ended.

| Run | Queued | Turn to end | Setting, or change to the checkout | Wall | Cases | Other runs going, of the samples after its turn | Probe when queued; at its end (first run, second run) | Programs checked on the machine |
|---|---|---|---|--:|---|---|---|--:|
| M1 | 23:50:45 | 23:57:55 to 00:06:40 | none | 525 s | 2233 passed | 0 of 499 | 0.143 s, 0.129 s; 0.053 s, 0.053 s | 5 |
| M2 | 00:06:41 | 00:08:20 to 00:17:38 | none | 558 s | 2233 passed | 0 of 528 | 0.120 s, 0.112 s; 0.071 s, 0.070 s | 1 |
| M3 | 00:17:51 | 00:18:58 to 00:28:43 | none | 585 s | 2233 passed | 0 of 552 | 0.127 s, 0.143 s; 0.078 s, 0.081 s | 0 |
| C1 | 00:28:45 | 00:39:00 to 00:53:05 | `count-starts.sh` with `OCNUS_COUNT_WRAP`, and `clicount.sh` | 845 s | 2233 passed | 0 of 797 | 0.192 s, 0.145 s; 0.054 s, 0.055 s | 4 |

C1's wall time is not used: its wrappers start a second program for each program they count, which makes it slower.
Its counts are what this report takes from it, with `startcost.sh`, `sleeps.sh` and, for the CLI's starts, `sort C1.cli | uniq -c | sort -rn`.

**The other instruments:** `quiet.sh` held a turn in the queue from 00:30:07 to 00:30:54, with no test run going, and ran the probe, `starts.sh`, `gitshim.sh` and `clistart.sh` on M1's checkout, with `task ls`, `task log` and `status`, in it.
`democost.sh` ran its throwaway area from 00:30:55 to 00:31:41, one case at a time, on a third checkout: 16 of its 17 cases passed, and the one that failed, `web_third_demo`, which cannot be built alone, is left out of the script below.
The demos' counts of cases are those whose first demo each is, in `test/stack.sh` at `d82faeb`.

### The instruments

Put these in one folder, make them executable, and run them from the folder the results should go in.
Only `count-starts.sh`, `clicount.sh` and `democost.sh` change anything, and only in the checkout they are given, which should be a throwaway one.
They are the scripts that took the numbers, and each gives the same numbers from the files the runs here left, which this repo does not keep.

<details>
<summary><code>probe.sh</code>: whether macOS checks new programs, from the first and second runs of 20 new scripts</summary>

```sh
#!/bin/bash
# Times the first and second runs of 20 newly written scripts, then the first
# runs of 20 copies of a script already run, and of 20 hard links to it.
d=$(mktemp -d)
n=20
TIMEFORMAT=%R
for i in $(seq $n); do
  printf '#!/bin/sh\n# %s %s\n' "$d" "$i" > "$d/new$i"
  chmod +x "$d/new$i"
done
first=$( { time for i in $(seq $n); do "$d/new$i"; done; } 2>&1 )
second=$( { time for i in $(seq $n); do "$d/new$i"; done; } 2>&1 )
for i in $(seq $n); do cp "$d/new1" "$d/copy$i"; ln "$d/new1" "$d/link$i"; done
copies=$( { time for i in $(seq $n); do "$d/copy$i"; done; } 2>&1 )
links=$( { time for i in $(seq $n); do "$d/link$i"; done; } 2>&1 )
echo "$n new scripts, first run: ${first} s, second run: ${second} s; $n copies of one already run: ${copies} s; $n hard links to it: ${links} s"
rm -rf "$d"
```

</details>

<details>
<summary><code>measure.sh</code>: one whole run, measured, with the probe before and after</summary>

```sh
#!/bin/bash
# measure.sh <checkout> <name> [<VAR=value>...]: one test run of the checkout,
# `ocnus tests run npm test`, with each VAR=value in its environment, its
# cases' times in <name>.times in the current folder and its output in
# <name>.out. Beside it go sample.sh into <name>.ps, cpu.sh into <name>.cpu
# and asp.sh into <name>.asp. Before it and after it, <name>.meta gets the
# time, the load, the pool's runs, the busiest processes and what probe.sh
# prints.
K=$(cd "$(dirname "$0")" && pwd)
here=$PWD dir=$1 name=$2
shift 2
meta() {
  {
    echo "== $1 $(date '+%Y-%m-%d %H:%M:%S %Z') $(date +%s)"
    uptime
    echo "runs: $(ls "$HOME/.config/ocnus/test-runs/runs" 2>/dev/null | tr '\n' ' ')"
    top -l 2 -s 1 -n 12 -o cpu -stats pid,cpu,time,command | awk '/^PID/ { n++ } n == 2'
    "$K/probe.sh"
  } >> "$here/$name.meta" 2>&1
}
meta before
(cd "$dir" && exec env "$@" OCNUS_TEST_TIMES="$here/$name.times" ocnus tests run npm test) > "$name.out" 2>&1 &
job=$!
"$K/sample.sh" "$job" "$name.ps" &
"$K/cpu.sh" "$job" "$name.cpu" &
"$K/asp.sh" "$job" "$name.asp" &
wait "$job"
echo "exit $?" >> "$name.meta"
meta after
```

</details>

<details>
<summary><code>sample.sh</code>: every process under a run, once a second, with the pool's entries</summary>

```sh
#!/bin/bash
# sample.sh <pid> <file>: once a second while the process <pid> goes, add to
# <file> a line "@ <seconds since 1970> <CPU seconds of XprotectService and
# syspolicyd so far> <the pool's entries>", then a line for each process
# under <pid>: its pid, ppid, state and command.
root=$1 out=$2 pool=$HOME/.config/ocnus/test-runs
while kill -0 "$root" 2>/dev/null; do
  ps -axo pid=,ppid=,stat=,time=,command= | awk -v root="$root" -v now="$(date +%s)" -v pool="$(cd "$pool" 2>/dev/null && ls -d runs/* slots/* 2>/dev/null | tr '\n' ' ')" '
    function secs(t,  a, n) { n = split(t, a, ":"); return n == 2 ? a[1] * 60 + a[2] : a[1] * 3600 + a[2] * 60 + a[3] }
    /XprotectService$/ { xp += secs($4) } / \/usr\/libexec\/syspolicyd$/ { sp += secs($4) }
    { t = $4; $4 = ""; line[$1] = substr($0, 1, 400); kids[$2] = kids[$2] " " $1 }
    END { printf "@ %s %.2f %.2f %s\n", now, xp, sp, pool
          q[1] = root; t = 1
          for (h = 1; h <= t; h++) { n = split(kids[q[h]], c, " "); for (i = 1; i <= n; i++) q[++t] = c[i] }
          for (h = 2; h <= t; h++) print line[q[h]] }' >> "$out"
  sleep 1
done
```

</details>

<details>
<summary><code>cpu.sh</code>: the CPU's split between user, sys and idle, once a second</summary>

```sh
#!/bin/bash
# cpu.sh <pid> <file>: once a second while the process <pid> goes, add a line
# "<seconds since 1970> <user> <sys> <idle>" to <file>: the CPU's split over
# that second, in percent, from iostat. iostat's first line covers the time
# since the machine started, so it is left out.
iostat -n 0 -w 1 | while read -r us sy id rest; do
  kill -0 "$1" 2>/dev/null || exit 0
  case $us in '' | *[!0-9]*) continue ;; esac
  [ -n "${seen:-}" ] || { seen=1; continue; }
  echo "$(date +%s) $us $sy $id"
done >> "$2"
```

</details>

<details>
<summary><code>asp.sh</code>: macOS's counters for its check of new programs, once a second</summary>

```sh
#!/bin/bash
# asp.sh <pid> <file>: once a second while the process <pid> goes, add a line
# to <file>: seconds since 1970, then these counters of macOS's Apple System
# Policy, which checks each program as it starts: the execs it has seen, the
# microseconds execs have spent asleep in it, waiting on the check, and
# working in it, the programs it has added to its cache of those checked,
# and the execs waiting on it right now.
while kill -0 "$1" 2>/dev/null; do
  printf '%s %s\n' "$(date +%s)" "$(sysctl -n security.mac.asp.stats.exec_hook_count \
    security.mac.asp.stats.exec_hook_sleep_time security.mac.asp.stats.exec_hook_work_time \
    security.mac.asp.stats.cache_allocation_count security.mac.asp.stats.pending_evaluation_count | tr '\n' ' ')" >> "$2"
  sleep 1
done
```

</details>

<details>
<summary><code>turn.sh</code>: when a measured run had its turn and when it ended</summary>

```sh
#!/bin/bash
# turn.sh <name>: the run measure.sh ran as <name>, in the folder it wrote
# the run's files in: the pid of its runner, when it had its turn in the pool
# and when it ended, in seconds since 1970. Its turn is the first of its
# samples to show its own entry in the pool, not waiting; its end is the time
# measure.sh noted after it, or else its last sample.
n=$1
pid=$(awk '$(NF - 1) == "bash" && $NF == "test/run.sh" { print $1; exit }' "$n.ps")
[ -n "$pid" ] || pid=$(awk '$(NF - 2) == "bash" && $(NF - 1) == "test/run.sh" { print $1; exit }' "$n.ps")
t0=$(awk -v p="$pid" '/^@ / { for (i = 5; i <= NF; i++) if ($i ~ "^runs/[0-9]+\\." p "\\.(share|jobs)$") { print $2; exit } }' "$n.ps")
t1=$(awk '/^== after / { print $NF }' "$n.meta" 2>/dev/null)
[ -n "$t1" ] || t1=$(awk '/^@ / { t = $2 } END { print t }' "$n.ps")
echo "$pid $t0 $t1"
```

</details>

<details>
<summary><code>checks.sh</code>: what macOS's check did on the whole machine between two times</summary>

```sh
#!/bin/bash
# checks.sh <asp file> <from> <to>: what macOS's check of new programs did on
# the whole machine between two times, in seconds since 1970, from the lines
# asp.sh wrote then: the programs started, and the programs checked, which
# are those added to the check's cache of programs already checked, each in
# all and a second; the seconds programs spent asleep, waiting on the check,
# in all and for each program checked; and how many programs were waiting on
# it, on average.
awk -v a="$2" -v b="$3" '
  $1 >= a && $1 <= b {
    if (t0 == "") { t0 = $1; e0 = $2; s0 = $3; c0 = $5 }
    t1 = $1; e1 = $2; s1 = $3; c1 = $5; p += $6; k++
  }
  END {
    if (k < 2) { print "checks.sh: the file has fewer than two lines between those times" > "/dev/stderr"; exit 1 }
    d = t1 - t0; c = c1 - c0; z = (s1 - s0) / 1e6
    printf "%d s: %d programs started, %.0f a second; %d checked, %.1f a second; %.1f s asleep in the check, %.2f s for each checked; %.1f waiting on it on average\n", d, e1 - e0, (e1 - e0) / d, c, c / d, z, c ? z / c : 0, p / k
  }' "$1"
```

</details>

<details>
<summary><code>summary.sh</code>: a measured run's numbers</summary>

```sh
#!/bin/bash
# summary.sh <name>: in the folder measure.sh wrote the run's files in, the
# run's numbers: when it had its turn and when it ended (turn.sh), its wall
# time, the CPU's split meanwhile and what used the processors' time, what
# macOS's check of new programs did meanwhile (checks.sh), its cases' times
# added up (areas.sh), and what its workers were doing (classify.awk). Run it
# on the machine the run went on, whose processors it counts.
K=$(cd "$(dirname "$0")" && pwd)
n=$1
read -r pid t0 t1 <<< "$("$K/turn.sh" "$n")"
echo "run $n: pid $pid, turn at $t0 ($(date -r "$t0" '+%H:%M:%S')), ended at $t1 ($(date -r "$t1" '+%H:%M:%S')), wall $((t1 - t0)) s"
echo "result: $(tail -n 1 "$n.out")"
# The CPU time XprotectService and syspolicyd used while the run went, and
# its cases', in seconds.
read -r xp sp <<< "$(awk -v a="$t0" -v b="$t1" '/^@ / && $2 >= a && $2 <= b { if (x0 == "") { x0 = $3; y0 = $4 }; x1 = $3; y1 = $4 } END { printf "%.0f %.0f\n", x1 - x0, y1 - y0 }' "$n.ps")"
cases=$(awk '$1 != "-" { s += $2 + $3 } END { printf "%.0f\n", s }' "$n.times")
awk -v a="$t0" -v b="$t1" -v cpus="$(sysctl -n hw.ncpu)" -v cases="$cases" -v xp="$xp" -v sp="$sp" '
  $1 >= a && $1 < b { n++; u += $2; s += $3; i += $4 }
  END {
    if (!n) exit
    printf "CPU while it ran (%d s of iostat): user %.1f%%, sys %.1f%%, idle %.1f%%\n", n, u / n, s / n, i / n
    busy = (u + s) / 100 * cpus
    printf "processor-seconds meanwhile: %d, %d s on %d processors, %.0f of them busy: the cases %d, XprotectService %d and syspolicyd %d, everything else %.0f\n", n * cpus, n, cpus, busy, cases, xp, sp, busy - cases - xp - sp
  }' "$n.cpu"
checks=$("$K/checks.sh" "$n.asp" "$t0" "$t1")
echo "macOS's check, the whole machine: $checks"
awk -v xp="$xp" -v c="$(echo "$checks" | sed -E 's/.*; ([0-9]+) checked,.*/\1/')" 'BEGIN { if (c) printf "XprotectService used %d s of CPU, %.3f s for each program checked\n", xp, xp / c }'
"$K/areas.sh" "$n.times" | sed -n '/^all /p'
awk '{ c[$4]++ } END { printf "cases: %d passed, %d failed\n", c["passed"], c["failed"] }' "$n.times"
awk -f "$K/classify.awk" "$n.ps"
```

</details>

<details>
<summary><code>areas.sh</code>: each area's and each family's cases added up, and the 20 slowest cases, from a times file</summary>

```sh
#!/bin/bash
# areas.sh <times file>: each area's cases added up, the areas in the times
# file, slowest first, then all of them: cases, failed, wall, user, sys and
# CPU (user + sys), in seconds, CPU as a share of wall, and wall as a share of
# all the cases' wall; then each family of areas added up the same way, a
# family being an area's name up to its first -, as task for task-new; then
# the 20 slowest cases.
row() { awk '{ printf "%-16s %5d %6d %9.1f %9.1f %9.1f %9.1f %7.0f%% %6.1f%%\n", $1, $2, $3, $4, $5, $6, $5 + $6, $4 ? 100 * ($5 + $6) / $4 : 0, 100 * $4 / $7 }'; }
sums() {
  awk -v fam="$2" '{ k = $5; if (fam) sub(/-.*/, "", k); n[k]++; if ($4 == "failed") f[k]++; w[k] += $1; u[k] += $2; s[k] += $3; W += $1 }
    END { for (k in n) print k, n[k], f[k] + 0, w[k], u[k], s[k], W }' "$1" | sort -k4 -rn
}
head="%-16s %5s %6s %9s %9s %9s %9s %8s %7s\n"
printf "$head" area cases failed wall user sys cpu cpu/wall share
sums "$1" 0 | row
awk '{ n++; if ($4 == "failed") f++; W += $1; U += $2; S += $3 } END { print "all", n, f + 0, W, U, S, W }' "$1" | row
nt=$(awk '$1 == "-"' "$1" | wc -l | tr -d ' ')
[ "$nt" = 0 ] || echo "cases with no times: $nt"
echo
printf "$head" family cases failed wall user sys cpu cpu/wall share
sums "$1" 1 | row
echo
echo "the 20 slowest: wall user sys cpu area case"
sort -rn -k1,1 "$1" | head -20 | awk '{ printf "%8.2f %7.2f %7.2f %7.2f  %s %s\n", $1, $2, $3, $2 + $3, $5, $6 }'
```

</details>

<details>
<summary><code>classify.awk</code>: what each worker was doing in each sample</summary>

```awk
# awk -f classify.awk <run>.ps: sort each worker of the run, in each sample
# sample.sh took, by what it is doing then, first that applies:
#   slot   no case yet: waiting for a slot, or starting or ending
#   check  a process of its case is /usr/bin/env <interpreter> <program>:
#          the program is new, and macOS is checking it before it runs
#   sleep  a process of its case is sleep
#   cpu    a process of its case is running (state R)
#   wait   its case waits on something else: a pipe, a file, a child
# Then prints the worker-seconds in each, and which programs waited on the
# check and which sleeps slept, by what started them.
function flush(   p, q, h, t, n, i, c, w, cls, nk, prog, k, a, parent) {
  if (!have) return
  run = ""; xa = ""
  for (p in cmd) if (cmd[p] ~ /^bash test\/run\.sh( |$)/) run = p
  if (run != "") for (p in cmd) if (pp[p] == run && cmd[p] ~ /^xargs /) xa = p
  if (xa != "") {
    samples++; if (first == "") first = now; last = now
    for (w in cmd) {
      if (pp[w] != xa) continue
      workers++
      # the worker's processes, the worker itself left out
      delete sub_; q[1] = w; t = 1
      for (h = 1; h <= t; h++) { n = split(kids[q[h]], c, " "); for (i = 1; i <= n; i++) { q[++t] = c[i]; sub_[c[i]] = 1 } }
      cls = "slot"
      for (p in sub_) if (cmd[p] ~ /run\.sh --case /) cls = "case"
      if (cls == "case") {
        cls = "wait"
        for (p in sub_) if (cmd[p] ~ /^\/usr\/bin\/env /) { cls = "check"; prog = cmd[p]; sub(/^\/usr\/bin\/env [^ ]+ /, "", prog); sub(/ .*/, "", prog)
          n = split(prog, a, "/"); prog = (n >= 2 && a[n - 1] == "cli") ? "cli/" a[n] : (n >= 2 && a[n - 1] == "test") ? "test/" a[n] : a[n] }
        if (cls == "check") { checkprog[prog]++ }
        else {
          for (p in sub_) if (cmd[p] ~ /^(\/bin\/)?sleep / || cmd[p] == "(sleep)") { cls = "sleep"; parent = cmd[pp[p]]; k = cmd[p] " <- " substr(parent, 1, 90); sleepby[k]++ }
          if (cls != "sleep") for (p in sub_) if (st[p] ~ /^R/) cls = "cpu"
        }
      }
      count[cls]++
    }
  }
  delete cmd; delete pp; delete st; delete kids; have = 0
}
/^@ / { flush(); have = 1; now = $2; next }
{ p = $1; pp[p] = $2; st[p] = $3; c = $0; sub(/^ *[0-9]+ +[0-9]+ +[^ ]+ +/, "", c); cmd[p] = c; kids[$2] = kids[$2] " " p }
END {
  flush()
  if (!samples) { print "no samples of the run's workers"; exit }
  span = last - first; every = span / (samples > 1 ? samples - 1 : 1)
  printf "samples of the run's workers: %d over %d s (one every %.2f s); %.1f workers on average\n", samples, span, every, workers / samples
  printf "%-6s %9s %7s\n", "class", "worker-s", "share"
  split("slot check sleep cpu wait", order, " ")
  for (i = 1; i <= 5; i++) printf "%-6s %9.0f %6.1f%%\n", order[i], count[order[i]] * every, 100 * count[order[i]] / workers
  print "\nprograms waiting on the check, worker-seconds:"
  for (k in checkprog) printf "%9.0f  %s\n", checkprog[k] * every, k | "sort -rn | head -25"
  close("sort -rn | head -25")
  print "\nsleeps, by what started them, worker-seconds:"
  for (k in sleepby) printf "%9.0f  %s\n", sleepby[k] * every, k | "sort -rn | head -25"
}
```

</details>

<details>
<summary><code>running.awk</code>: the programs running under the cases, from a run's samples</summary>

```awk
# awk -f running.awk <run>.ps: in each sample sample.sh took, the program of
# each running process (state R) under a case, counted, most first, with its
# share of them all. A program is its command's name, and for an interpreter
# (bash, sh, env, node, perl) the script it runs too, by its last two parts,
# as bash cli/ocnus. A name in brackets is what ps shows for a process whose
# arguments it cannot read, as one that is starting or ending.
/^@ / { flush(); next }
{ p = $1; pp[p] = $2; st[p] = $3; c = $0; sub(/^ *[0-9]+ +[0-9]+ +[^ ]+ +/, "", c); cmd[p] = c }
function base(s,   n, a) { n = split(s, a, "/"); return a[n] }
function flush(   p, q, prog, n, a, m, b, incase) {
  for (p in cmd) {
    if (st[p] !~ /^R/) continue
    incase = 0
    for (q = pp[p]; q in pp; q = pp[q]) if (cmd[q] ~ /run\.sh --case /) { incase = 1; break }
    if (!incase) continue
    n = split(cmd[p], a, " ")
    if (a[1] ~ /^\(/) prog = a[1]
    else {
      prog = base(a[1])
      if (prog ~ /^-?(bash|sh|env|node|perl)$/ && n >= 2 && a[2] !~ /^-/) {
        m = split(a[2], b, "/"); prog = prog " " (m >= 2 ? b[m - 1] "/" b[m] : b[m])
      }
    }
    seen[prog]++; all++
  }
  delete cmd; delete pp; delete st
}
END {
  flush()
  printf "running processes under a case, in all the samples: %d\n", all
  for (k in seen) printf "%7d %5.1f%%  %s\n", seen[k], 100 * seen[k] / all, k | "sort -rn | head -25"
}
```

</details>

<details>
<summary><code>alone.sh</code>: whether a run had the pool to itself</summary>

```sh
#!/bin/bash
# alone.sh <name>: whether the run measure.sh ran as <name> had the pool to
# itself: of the samples in <name>.ps taken after its turn came, how many
# show another run's entry that is not waiting, or a slot another run holds.
awk '
  /^@ / {
    if (!pid) next
    mine = 0; other = 0
    for (i = 5; i <= NF; i++) {
      split($i, a, "/"); split(a[2], b, ".")
      if (a[1] == "runs" && b[2] == pid && b[3] != "wait") mine = 1
      if (a[1] == "runs" && b[2] != pid && b[3] != "wait") other = 1
      if (a[1] == "slots" && b[3] != pid) other = 1
    }
    if (mine) { n++; if (other) o++ }
    next
  }
  !pid && $(NF - 1) == "bash" && $NF == "test/run.sh" { pid = $1 }
  END { printf "%d samples after its turn, %d with another run going\n", n, o }' "$1.ps"
```

</details>

<details>
<summary><code>inside.sh</code>: the other runs' probes that went while a run did</summary>

```sh
#!/bin/bash
# inside.sh <name>: in the folder measure.sh wrote its runs' files in, the
# probes it ran for the other runs while the run <name> went, from its turn
# to its end (turn.sh). Each probe runs 40 new programs, 20 new scripts and
# 20 copies, which macOS checks beside the run's own. A probe goes from the
# time its block in a .meta file starts to that time plus the times it
# printed, and 5 s more for what measure.sh runs before it.
K=$(cd "$(dirname "$0")" && pwd)
read -r _ a b <<< "$("$K/turn.sh" "$1")"
for f in *.meta; do
  [ "$f" = "$1.meta" ] && continue
  awk -v r="${f%.meta}" -v a="$a" -v b="$b" '
    function took(after,   s, x) { s = $0; sub(".*" after, "", s); split(s, x, /[^0-9.]+/); return x[1] }
    /^== / { at = $NF; w = $2 }
    /new scripts, first run/ {
      e = at + 5 + took("first run: ") + took("second run: ") + took("already run: ") + took("hard links to it: ")
      if (at < b && e > a) printf "%+5d s to %+4d s of its turn: the probe %s %s\n", at - a, e - a, w, r
    }' "$f"
done | sort -n | awk -v r="$1" '{ print } END { printf "%d probes went while %s did\n", NR, r }'
```

</details>

<details>
<summary><code>busiest.sh</code>: the busiest processes as each run was queued and as it ended</summary>

```sh
#!/bin/bash
# busiest.sh: in the folder measure.sh wrote its runs' files in, the
# processes top named among the four busiest each time measure.sh noted
# them, before each run and after it, with how many of those lists each is in.
for f in *.meta; do
  awk '/^== / { on = 0 } /^PID/ { on = 1; k = 0; next }
    on && NF >= 4 && k < 4 { k++; c = $4; for (i = 5; i <= NF; i++) c = c " " $i; print c }' "$f"
done | sort | uniq -c | sort -rn
```

</details>

<details>
<summary><code>quiet.sh</code>: a turn held with no test run going: the quiet half minute, the probe, starts.sh, gitshim.sh and clistart.sh</summary>

```sh
#!/bin/bash
# quiet.sh <checkout> [<command>...]: take a turn in the machine's queue of
# test runs with a run whose one case holds it, so that no other test run goes,
# then: half a minute of nothing, with asp.sh and cpu.sh, then probe.sh,
# starts.sh, gitshim.sh and clistart.sh on the checkout with each command
# given; then give the turn back. Everything goes in the current folder:
# quiet.log, with when each part began and ended and what each printed, and
# quiet.asp and quiet.cpu, for checks.sh and the CPU's split in the half
# minute.
K=$(cd "$(dirname "$0")" && pwd)
M=$PWD C=$1 H=$PWD/holder
shift
log() { echo "$(date +%s) $(date '+%H:%M:%S') $*" >> "$M/quiet.log"; }
# The holder: the checkout's runner with one area of one case, which holds
# the turn until $HOLD/release is there, for at most an hour.
rm -rf "$H"
mkdir -p "$H/test"
cp -R "$C/test/run.sh" "$C/test/helpers" "$C/test/shared" "$H/test/"
for d in "$C"/*; do [ "${d##*/}" = test ] || ln -sfn "$d" "$H/${d##*/}"; done
ln -sfn "$C/.claude" "$H/.claude"
cat > "$H/test/hold.sh" <<'CASE'
case_hold() {
  local n=0
  : > "$HOLD/held"
  until [ -e "$HOLD/release" ] || [ "$n" -ge 3600 ]; do sleep 1; n=$((n + 1)); done
}
CASE
(cd "$H" && HOLD=$H OCNUS_TEST_JOBS=1 exec bash test/run.sh hold) > "$M/holder.out" 2>&1 &
holder=$!
log "holder started"
until [ -e "$H/held" ]; do kill -0 "$holder" 2>/dev/null || { log "holder ended first"; exit 1; }; sleep 2; done
log "held; runs: $(ls "$HOME/.config/ocnus/test-runs/runs" | tr '\n' ' ')"
"$K/asp.sh" "$holder" "$M/quiet.asp" &
"$K/cpu.sh" "$holder" "$M/quiet.cpu" &
sleep 30
log "quiet half minute over"
{ "$K/probe.sh"; } >> "$M/quiet.log" 2>&1
log "probe done"
"$K/starts.sh" >> "$M/quiet.log" 2>&1
log "starts done"
"$K/gitshim.sh" >> "$M/quiet.log" 2>&1
log "gitshim done"
"$K/clistart.sh" "$C" "$@" >> "$M/quiet.log" 2>&1
log "clistart done"
: > "$H/release"
wait "$holder"
log "released: $(tail -n 1 "$M/holder.out")"
```

</details>

<details>
<summary><code>starts.sh</code>: what starting a process costs</summary>

```sh
#!/bin/bash
# starts.sh [<n>]: what starting a process costs. Each line below is run <n>
# times (200 unless given), and the wall, user and sys time each took are
# printed in milliseconds, with how many execs macOS counted for each.
n=${1:-200}
d=$(mktemp -d)
printf '#!/usr/bin/env bash\nexit 0\n' > "$d/script"
chmod +x "$d/script"
"$d/script"                      # its check, once, before any timing
sqlite3 -init /dev/null -batch "$d/db" 'create table t (a); insert into t values (1);'
printf '{"a":1}\n' > "$d/j.json"
TIMEFORMAT='%R %U %S'
execs() { sysctl -n security.mac.asp.stats.exec_hook_count; }
one() {
  local label=$1 t e0 e1 i
  shift
  e0=$(execs)
  t=$( { time for ((i = 0; i < n; i++)); do eval "$*"; done >/dev/null 2>&1; } 2>&1 )
  e1=$(execs)
  set -- $t
  awk -v l="$label" -v n="$n" -v r="$1" -v u="$2" -v s="$3" -v e="$((e1 - e0 - 2))" \
    'BEGIN { printf "%-40s %7.2f %7.2f %7.2f %6.1f\n", l, r * 1000 / n, u * 1000 / n, s * 1000 / n, e / n }'
}
printf '%-40s %7s %7s %7s %6s\n' "per start" "wall ms" "user ms" "sys ms" "execs"
one 'a subshell: ( : )' '( : )'
one 'a command substitution: $(:)' 'x=$(:)'
one 'true (fork and exec)' '/usr/bin/true'
one 'bash -c :' '/bin/bash -c :'
one '/usr/bin/env bash -c :' '/usr/bin/env bash -c :'
one 'a bash script, already checked' '"$d/script"'
one 'jq -n 1' 'jq -n 1'
one 'jq . on a small file' 'jq . "$d/j.json"'
one 'sqlite3 select on a file' 'sqlite3 -init /dev/null -batch "$d/db" "select a from t;"'
one 'perl -e 1' 'perl -e 1'
one 'git --version' 'git --version'
one 'sed, awk, grep and cat, all four' 'sed -n 1p /dev/null; awk "BEGIN{}"; grep -q x /dev/null; cat /dev/null'
one 'mktemp -d and rm -rf' 'rm -rf "$(mktemp -d)"'
rm -rf "$d"
```

</details>

<details>
<summary><code>gitshim.sh</code>: git through /usr/bin/git, and the git it finds</summary>

```sh
#!/bin/bash
# gitshim.sh: 200 starts of git through /usr/bin/git, a shim that finds the
# real one, then 200 of the real one, twice: wall seconds for the 200.
real=$(xcrun -f git)
echo "the git /usr/bin/git finds: $real"
TIMEFORMAT=%R
for k in 1 2; do
  echo "200 through /usr/bin/git:"
  time for i in $(seq 200); do /usr/bin/git --version > /dev/null; done
  echo "200 of $real:"
  time for i in $(seq 200); do "$real" --version > /dev/null; done
done
```

</details>

<details>
<summary><code>clistart.sh</code>: what one start of the CLI costs</summary>

```sh
#!/bin/bash
# clistart.sh <checkout> [<command>...]: what one start of the checkout's CLI
# costs, as a case's start is, from its index of cli/lib, which it writes
# first with cli/lib-index: `help`, 20 times, then each command given, such
# as "task log", 20 times, against a bash script that does nothing, 20 times:
# wall, user and sys, in seconds, for the 20. A command is run with HOME set
# to an empty folder, so that it reads no machine's settings.
TIMEFORMAT='%R %U %S'
d=$(mktemp -d)
"$1/cli/lib-index" || exit 1
printf '#!/usr/bin/env bash\nexit 0\n' > "$d/script"
chmod +x "$d/script"
mkdir "$d/home"
"$d/script"                          # their checks, once, before any timing
"$1/cli/ocnus" help > /dev/null
echo "20 starts of cli/ocnus help:"
time for i in $(seq 20); do "$1/cli/ocnus" help > /dev/null; done
for c in "${@:2}"; do
  echo "20 starts of cli/ocnus $c:"
  # shellcheck disable=SC2086
  time for i in $(seq 20); do HOME=$d/home "$1/cli/ocnus" $c > /dev/null 2>&1; done
done
echo "20 starts of a bash script that does nothing:"
time for i in $(seq 20); do "$d/script"; done
rm -rf "$d"
```

</details>

<details>
<summary><code>democost.sh</code>: a throwaway area: what building each demo of the stack area costs</summary>

```sh
#!/bin/bash
# democost.sh <checkout> <file>: a throwaway area, never to be committed:
# test/demos.sh in the checkout, a case for each demo of the stack area,
# which builds it and adds to <file> how long that took, "<wall> <user> <sys>
# <demo>" in seconds, and one that times a pass of the watch on stacked_demo.
# stacked_demo is timed twice, first as the run's one build of it, then as a
# copy of that. Then the area alone, one case at a time, so that each demo is
# timed with no other case going. web_third_demo is left out: it builds on
# what a case makes after web_demo, so it cannot be built alone.
f=$1/test/demos.sh
echo "# Throwaway: what building each demo of test/stack.sh costs." > "$f"
n=0
for d in stacked_demo stacked_demo stack_demo two_waiting_demo github_stack_demo web_demo waiting_demo \
  three_slices_demo further_down_demo below_merges_demo gitlab_below_merges_demo nearer_demo \
  web_open_demo fork_demo gitlab_stacked_demo; do
  n=$((n + 1))
  printf 'case_%02d_%s() {\n  . "$ROOT/test/stack.sh"\n  TIMEFORMAT="%%R %%U %%S %s"\n  { time %s > /dev/null 2>&1; } 2>> %q\n}\n' "$n" "$d" "$d" "$d" "$2" >> "$f"
done
printf 'case_99_merges_pass() {\n  . "$ROOT/test/stack.sh"\n  stacked_demo\n  TIMEFORMAT="%%R %%U %%S merges_pass, on stacked_demo"\n  { time merges_pass > /dev/null 2>&1; } 2>> %q\n}\n' "$2" >> "$f"
: > "$2"
cd "$1" && OCNUS_TEST_JOBS=1 ocnus tests run npm test -- demos
```

</details>

<details>
<summary><code>count-starts.sh</code>: a throwaway patch: wrappers that count the programs the cases start</summary>

```sh
#!/bin/bash
# count-starts.sh <checkout> <folder> <log>: a throwaway patch, never to be
# committed. With OCNUS_COUNT_WRAP=<folder> set, each case finds in <folder>,
# after its own stand-ins, a wrapper for each program below, which adds the
# program's name to <log>, with its arguments for sleep, and runs it. The
# patch is to setup, in test/helpers/case.sh, where it sets the case's PATH.
perl -0pi -e 's{(  stub_launchctl\n  export PATH=\$TMP/bin):/usr/bin:/bin\n}{$1\${OCNUS_COUNT_WRAP:+:\$OCNUS_COUNT_WRAP}:/usr/bin:/bin\n}' "$1/test/helpers/case.sh"
grep -q OCNUS_COUNT_WRAP "$1/test/helpers/case.sh" || { echo "count-starts.sh: setup's PATH line was not found" >&2; exit 1; }
mkdir -p "$2"
for p in bash jq sqlite3 git perl sed awk grep cat date mktemp rm cp mv ln mkdir chmod sort tr cut \
  head tail wc find ls touch sleep basename dirname readlink uname tee shasum cksum stat ps xargs comm \
  paste diff cmp env printf true node; do
  for d in /usr/bin /bin /opt/homebrew/bin /usr/local/bin; do
    [ -x "$d/$p" ] || continue
    if [ "$p" = sleep ]; then
      printf '#!/bin/sh\necho "sleep $*" >> %s\nexec %s "$@"\n' "$3" "$d/$p" > "$2/$p"
    else
      printf '#!/bin/sh\necho %s >> %s\nexec %s "$@"\n' "$p" "$3" "$d/$p" > "$2/$p"
    fi
    chmod +x "$2/$p"
    "$2/$p" --version > /dev/null 2>&1 < /dev/null   # its own check, now
    break
  done
done
: > "$3"
```

</details>

<details>
<summary><code>clicount.sh</code>: a throwaway patch: the CLI's starts, by command</summary>

```sh
#!/bin/bash
# clicount.sh <checkout> <log>: a throwaway patch, never to be committed. Has
# the checkout's cli/ocnus add its first two words to <log> at each start,
# with printf, a builtin, which starts no process. Each case links to the
# run's one copy of the checkout's cli/, so it counts every case's starts.
perl -pi -e 'if ($. == 1) { $_ .= "printf \x27%s %s\\n\x27 \"\${1-}\" \"\${2-}\" >> \x27'"$2"'\x27 2>/dev/null || :\n" }' "$1/cli/ocnus"
sed -n 2p "$1/cli/ocnus" | grep -q printf || { echo "clicount.sh: cli/ocnus was not patched" >&2; exit 1; }
: > "$2"
```

</details>

<details>
<summary><code>startcost.sh</code>: the time a counting run's cases spent starting programs</summary>

```sh
#!/bin/bash
# startcost.sh <starts.log> <cases>: the processor time the cases of a
# counting run (count-starts.sh) spent starting the programs they started,
# worked out as the number of each program's starts times the CPU, user and
# sys, that one start of it took on a quiet machine (starts.sh, in
# milliseconds, in quiet.sh's turn). A bash is a script that starts with
# `#!/usr/bin/env bash`, env and bash both; jq is the mean of starts.sh's two
# lines for it; sed, awk, grep and cat are a quarter of the four together;
# any other program is /usr/bin/true's.
awk -v cases="$2" '
  BEGIN { ms["jq"] = (2.28 + 2.22) / 2; ms["bash"] = 2.32; ms["git"] = 5.29; ms["sqlite3"] = 1.62; ms["perl"] = 2.07
          ms["sed"] = ms["awk"] = ms["grep"] = ms["cat"] = 4.41 / 4; other = 0.98 }
  { n[$1]++ }
  END {
    printf "%-10s %8s %9s %8s %10s\n", "program", "starts", "a case", "CPU ms", "CPU s"
    for (p in n) { m = (p in ms) ? ms[p] : other; s = n[p] * m / 1000; t += s; N += n[p]
      printf "%-10s %8d %9.1f %8.2f %10.1f\n", p, n[p], n[p] / cases, m, s | "sort -k5 -rn"}
    close("sort -k5 -rn")
    printf "%-10s %8d %9.1f %8s %10.1f\n", "all", N, N / cases, "", t
  }' "$1"
```

</details>

<details>
<summary><code>sleeps.sh</code>: the sleeps a counting run's cases started, and their lengths</summary>

```sh
#!/bin/bash
# sleeps.sh <starts.log>: the sleeps the cases of a counting run started,
# which count-starts.sh notes with their lengths: how many of each length,
# and the seconds they asked for, then all of them.
awk '$1 == "sleep" { n[$2]++; s[$2] += $2; N++; T += $2 }
  END {
    for (k in n) printf "sleep %-6s %6d %8.1f s\n", k, n[k], s[k] | "sort -k3 -rn"
    close("sort -k3 -rn")
    printf "all          %6d %8.1f s asked for\n", N, T
  }' "$1"
```

</details>
