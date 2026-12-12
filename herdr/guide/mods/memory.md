# The `memory` mod

Live memory use with a scrolling history, like the CPU mod's: memory used out of the Mac's total, in GB, as Activity Monitor's Memory Used counts it.
Each reading is a bar as high as the share of the Mac's memory in use, coloured by macOS's memory pressure: green for normal, yellow for warning, red for critical.
Under the figure, `claude` is the physical footprint of every process whose command is `claude`: ocnus's agents, while their harness is `claude`, and any Claude Code session you opened yourself, but not what they run, such as a test run, which counts in memory used alone.
So it is not the recorder's `mem_agents_mb`, which counts every process under a terminal labelled with one of your spaces (see [Recording the host: ocnus's agents apart from the rest](../../../guide/recording-the-host/agents-apart-from-the-rest.md)).
A process's footprint is what Activity Monitor's Memory column shows for it, and holds the memory macOS has compressed or swapped out of it as well as what is in RAM, so the figure does not shrink as memory pressure rises and macOS compresses idle agents.
`swap` is the swap in use.
While macOS's file-event daemon, `fseventsd`, holds more than 1 GB, compressed memory included, a warning in yellow takes the place of the figures and the history, in two lines: `fseventsd holds 20.1 GB`, with what it holds in GB, and `free it: sudo killall fseventsd`.
The mod reads what `fseventsd` holds with `top` every 30 seconds, while the window is visible, since `perl` may not read the footprint of a process that root runs, so the warning shows within a minute of it passing 1 GB.
At 1 GB or less, as after a restart, or when what it holds cannot be read, there is no warning and the figures show as they do without it.
[When macOS's file-event daemon holds too much memory](../../../guide/file-events.md) says why it grows and how to recover.
It reads macOS itself, so it shows the same whether recording is on or off.
macOS only (reads `sysctl`, `vm_stat`, `ps` and `top`, and each claude process's footprint through `perl`).
[The web page](../../../guide/tasks/the-web-page.md) shows the same figures, worked out by the same `reading.js`, in its view of the machine, which its sidebar opens, without the history or the `fseventsd` warning.
