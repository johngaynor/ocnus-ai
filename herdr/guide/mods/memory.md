# The `memory` mod

Live memory use with a scrolling history, like the CPU mod's: memory used out of the Mac's total, in GB, as Activity Monitor's Memory Used counts it.
Each reading is a bar as high as the share of the Mac's memory in use, coloured by macOS's memory pressure: green for normal, yellow for warning, red for critical.
Under the figure, `claude` is the physical footprint of every process whose command is `claude`: ocnus's agents, while their harness is `claude`, and any Claude Code session you opened yourself, but not what they run, such as a test run, which counts in memory used alone.
So it is not the recorder's `mem_agents_mb`, which counts every process under a terminal labelled with one of your spaces (see [Recording the host: ocnus's agents apart from the rest](../../../guide/recording-the-host/agents-apart-from-the-rest.md)).
A process's footprint is what Activity Monitor's Memory column shows for it, and holds the memory macOS has compressed or swapped out of it as well as what is in RAM, so the figure does not shrink as memory pressure rises and macOS compresses idle agents.
`swap` is the swap in use.
It reads macOS itself, so it shows the same whether recording is on or off.
macOS only (reads `sysctl`, `vm_stat` and `ps`, and each claude process's footprint through `perl`).
