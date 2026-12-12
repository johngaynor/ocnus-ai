# Recording the host: `host report`

`host report` takes the period it reports on:

| Period | Covers |
|---|---|
| none | The last 7 days, as `7d` does |
| `<n>d`, `<n>h` | That many days or hours back from now, like `7d` or `12h` |
| `2026-11-29` | That day, from midnight in your time zone; today ends now |
| `2026-11-01..2026-11-29` | Those two days and every day between them |

Anything else, such as a day that does not exist like `2026-02-30`, is refused.
It says how much of the period was recorded and how much was missing, then the same for each day.

- **Time with no reading is shown as missing, never as idle.**
  That is the time no agent was open, as well as when the machine slept or recording was off.
  A period with no readings at all says so.

Then come the host's numbers, under five headings: CPU, memory, disk, network, and power and heat.
Each is what the readings in the period hold of it, summed up as what it is, and none is judged:

- **A level**, such as how busy the CPU was or the memory used, has its average and the most it was in one reading, or the least for the disk's free space and the Wi-Fi's signal.
  The average weighs each reading by its seconds in the period, over the readings that hold the number.
  The CPU's levels are shares of all cores' time, but for the performance and the efficiency cores, each a share of its own cores' time.
- **An amount**, such as the bytes read from the disk or received, or the pages swapped in, has its total.
  A reading on the period's edge counts in proportion to its seconds in the period.
- **A state**, such as memory pressure, the interface the traffic went by, being on battery, Low Power Mode or the thermal state, has how long each value lasted, and how long it was not read when it was not, offline included for the interface.
  They add up to the recorded time.
- **Recording** is how much of the CPU recording used.
  Its average adds what watching the test runs that started in the period used, which no reading holds, so its most in one reading is the recorder's own.
- **Not read** stands in place of a number's figures when no reading in the period holds it, as on a Mac whose cores have no type, a wired host, which has no Wi-Fi signal, or readings from before the network and the power and heat were recorded.
  It is never shown as 0.

Then comes the work, summed up by kind, never card by card.
None of it is ranked, and no card is named:

- **Each step and each phase** in the period, under `Steps:` and `Phases:`, the steps in their order from `define` to `pr` and the phases `write-up` then `build`, each with how many cards were in it, how long their agents were open in all, on average and at the longest, the CPU time they used, and the most memory one card held at once.
  A card counts for its shares while its agent was open, for the part of each reading in the period, once a reading however many of its tabs were in the step, and a tab that holds its shell alone counts for nothing.
  Its CPU time is its shares' CPU, as a share of all cores, over that part, on that reading's cores, and its memory is the most its shares held in one reading.
  So a step's time in all is how long its agents were open, as where the steps' time went counts it.
- **Each repo's test runs**, under `Test runs:`, of those that started in the period, the repos in the order of their names: how many there were, how long those that ended took in all, on average and at the longest, the CPU time they used, and the most memory one held.
  When any were cut short by the recorder, as their process had gone, or are still going, the line ends with how many of each.
  Runs sent to another machine, with `OCNUS_TEST_ON`, are not this machine's, so they are summed up on a line of their own for each machine, after the repo's own, as `ocnus on mac-b`, with no CPU time or memory, since those were the other machine's.
- **Not read** stands in place of a figure nothing in the period holds, such as the CPU time in readings from before the cores were counted, or the time of a repo whose runs are all still going.
- **With no step, phase or test run in the period**, as when no agent was tied to a card, the report says so in place of the lists.
  With some, a list that has none says `none recorded`.

Then comes where the steps' time went:

- **All agents**: their time on the host, waiting on the model and the rest, from the splits in the period, each reading's split counted for the part of the reading in the period, as the report counts a reading.
  With it is how long they were open, which the three add up to.
- **Each step**, in their order from `define` to `pr`, with the same, every card's splits in it added up: how long its agents were open with a split, and its three parts, each to the second.
- **How many steps had no split**: each card's step open in the period with no split, as of an agent started in another harness or while recording was off.
  With no split in the period, or a store made before the splits, the report says no step was split.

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
