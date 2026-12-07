# Recording the host: a reading every 10 seconds

- **A reading every 10 seconds** holds numbers only, each worked out from the change since the reading before:

  | Column | What it holds |
  |---|---|
  | `at`, `secs` | When it was taken, in seconds since 1970, and the seconds before it that it covers |
  | `agents` | How many agents were open |
  | `working`, `waiting` | How many of those were working, taking their turn, and how many were waiting: their turn had ended, they waited on you, they hit an error, or they had reported no status; empty in a reading from before they were counted |
  | `cpu_busy`, `cpu_system` | The share of all cores' time that was busy, and the share spent in the system |
  | `cpu_p`, `cpu_e` | How busy the performance and the efficiency cores were, on a Mac that has both; empty on one that has not |
  | `cpu_self` | The CPU recording itself used, every tool it ran included, as a share of all cores |
  | `cpu_agents`, `cpu_rest` | The share of all cores' time that ocnus's agents used, everything in their terminals included, and the share everything else used; the recorder's own is in neither |
  | `mem_pressure` | macOS's memory pressure: 1 normal, 2 warning, 4 critical |
  | `mem_used_mb`, `compressed_mb` | Memory used, as Activity Monitor's Memory Used counts it, and the memory the compressor holds |
  | `mem_agents_mb`, `mem_rest_mb` | The memory ocnus's agents hold, as the sum of their processes' resident memory, and the rest of the memory used |
  | `swap_used_mb`, `swap_ins`, `swap_outs` | Swap in use, and the pages swapped in and out |
  | `disk_read_kb`, `disk_write_kb` | What every disk read and wrote |
  | `disk_free_pct` | The share of the disk holding your home folder that is free |
  | `net_in_kb`, `net_out_kb` | What the network interface in use took in and sent; empty when it is not the one in use the reading before |
  | `net_wifi` | 1 when the interface in use is the Wi-Fi, 0 when it is another, such as a wired one; empty when the host is offline |
  | `net_resent_pct` | The share of the TCP bytes sent that had to be sent again |
  | `wifi_rssi`, `wifi_noise` | The Wi-Fi's signal and noise, in dBm; empty when the host is not on Wi-Fi |
  | `on_battery`, `low_power` | 1 when the host runs on its battery, and when Low Power Mode is on, 0 when not |
  | `thermal` | macOS's thermal state: 0 nominal, 1 fair, 2 serious, 3 critical, when the host slows itself down to cool |
  | `cores` | How many cores the reading counted, so that a share of all cores' time can be made CPU time again |

  Offline, every network column is empty, and power and heat are still read.
  A value that cannot be read is empty, and the rest of the reading is kept.

  Each share is a row of the table `shares`:

  | Column | What it holds |
  |---|---|
  | `at` | The `at` of its reading |
  | `card` | The card the agent works on, as `LAB-150`; empty when its terminal's label is not a card ID |
  | `phase` | `write-up` or `build`; empty with no card |
  | `step` | `define`, `plan` or `breakdown` in the write-up phase, `refresh`, `build`, `review` or `pr` in the build phase; empty when the card is in none of its phase's steps |
  | `open` | 1 when its agent was open, 0 when its tab held its shell alone |
  | `working` | 1 when its agent was working, 0 when it was waiting or not open; empty in a share from before they were told apart |
  | `cpu` | The share of all cores' time its processes used, as `cpu_agents` counts it |
  | `mem_mb` | The memory its processes held, as `mem_agents_mb` counts it |

  It comes from macOS's own tools, run as you: `ps` for the agents' processes and their memory, one `osascript` that asks the kernel for each core's ticks and for the CPU time of each of the agents' processes, with that of the children it has waited for, so that a test run's short-lived processes count, and asks macOS for the Wi-Fi interface's signal and noise, the thermal state and Low Power Mode, `vm_stat`, `sysctl`, `ioreg` and `df`, `scutil --nwi` for the interface in use, `netstat` for its bytes, `nettop` for each process's TCP bytes sent and sent again, `pmset` for the power source, and bash's own count of the CPU the recorder has used.
  A gap of over 30 seconds, such as the machine sleeping, gives no reading: the next one starts from the new sample.
