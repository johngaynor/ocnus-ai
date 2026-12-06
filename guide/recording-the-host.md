# Recording the host

ocnus can record how hard the host, the machine it runs on, works while its agents are open, so that whether the machine holds the work back can be read afterwards.
It is off until you turn it on, and works on macOS only.
In Herdr, the settings button's Host recording row turns it on and off too, and its hint says that turning it off deletes every reading.

```sh
ocnus host on                 # turn recording on
ocnus host report [<period>]  # the host's numbers and the work summed up, and where the steps' time went
ocnus host report --card <space> <card> --json  # what the host recorded while each of a card's steps ran, as JSON for programs
ocnus host off                # turn it off, and delete every reading
ocnus host                    # whether recording is on, and what it has
ocnus host --json             # whether recording is on, as {"host":"on"} or {"host":"off"} for programs
ocnus tests run <command>     # run a test command, and record the test run
```

While it is on, `task new`, `task start` and `task build` start the recorder, a terminal in herdr-core called `ocnus-host`.
It takes a reading every 10 seconds while an agent is open, and stops once none is.
Nothing starts it with the machine: after a restart it starts again with the next agent.
A reading is numbers: CPU (busy, system, and by core type), memory (pressure, used, swap and compressed), disk (read, written and the home folder's disk free), network (bytes in and out, Wi-Fi or wired, the share of TCP bytes sent again, and the Wi-Fi's signal and noise), and power and heat (on battery, Low Power Mode and the thermal state).
It keeps the CPU and memory of ocnus's agents, with everything running in their terminals, apart from the rest of the machine, which is one number each.
With it goes each agent's own share of that CPU and memory, the commands it started included, named by the card it works on, its phase and the step that card is in, as ocnus's hand-offs say.
Each reading also counts the agents open as working or waiting, and each share says which its agent was.
An agent is working while it takes its turn, and waiting while it is open but its turn has ended, it waits on you in its tab, it hit an error, or it has reported no status, as herdr-core says.
A tab that holds its shell alone is neither.

While it is on, `task new` and `task build` also start `claude` with hooks that mark the agent's time: when it starts and stops, when it is given a prompt, when each of its tools starts and ends, and when one asks for permission.
Each mark is a word and a time, to the millisecond, in a file for its card and phase in `~/.config/ocnus/host/marks`.
With them each reading splits each agent's time in its step into three: time on the host, while its tools run, such as its commands and test runs; waiting on the model; and the rest, such as waiting on you.
The three add up to the time the agent was open.
An agent started in another harness, or while recording was off, has no split.
Each wait on the model is kept too, as its start and end and nothing more: from a prompt, or the end of the last tool running, to the next tool's start, a permission asked, or the end of the turn.

Beside the readings go the test runs.
The build phase's skills run every test command through `ocnus tests run`, whole suite or part, as in `ocnus tests run npm test`, in ocnus and in every other repo.
It runs the command as it is, with its output, its input and its exit code, and while recording is on it records the test run: its card and repo, when it started, how long it took, the CPU it used and the most memory it held at once, so a run that starts and ends between two readings is there too.
It keeps a fingerprint of the command, never its text: a number that is the same for the same command, from which the command cannot be read back.
`task build` names the card to its agent, and a test run is recorded only in one of the space's repos, or a worktree of one; anywhere else it runs the command alone.
Each reading also holds the share of each test run going then, the CPU and memory of everything the run started, which is in its agent's share too.
A run that ended since the reading before gets the rest of its CPU in the next one.

The card, phase, step and repo are the only names the readings hold: no app's name, command line, file, window title, prompt or reply, and no address, host or site reached, or the network's name.
A test run's command is there only as its fingerprint.
The marks hold only their words and times, never what a tool was called with or gave back.
It needs no admin rights, and is never sent off the machine.
Readings, test runs, marks and waits on the model are kept for 90 days, in `~/.config/ocnus/host`, and recording uses well under 1% of the CPU.

`host report` takes the last 7 days, `<n>d` or `<n>h` back from now, a day such as `2026-11-29`, or `2026-11-01..2026-11-29`.
It says how much of the period was recorded, in all and on each day.
Time with no reading, such as when no agent was open, is shown as missing, never as idle.
Then it sums up each number the readings hold of the host, under CPU, memory, disk, network, and power and heat, and judges none of them: a total for an amount, such as the bytes read from the disk; an average and the most in one reading for a level, such as how busy the CPU was, or the least for the disk's free space and the Wi-Fi's signal; and how long each state lasted, such as each level of memory pressure.
An average weighs each reading by its seconds in the period.
One of the levels is how much of the CPU recording used, its average with watching the test runs included.
A number that no reading in the period holds, as on a Mac without it or in readings from before it was recorded, is shown as not read, never as 0.
Then it sums up the work in the period by kind, never card by card, and ranks none of it.
For each step, in their order from `define` to `pr`, and each phase, `write-up` then `build`: how many cards were in it, how long their agents were open in all, on average and at the longest, the CPU time they used, and the most memory one card held at once.
A tab that holds its shell alone counts for none of it.
For each repo's test runs that started in the period, the repos in the order of their names: how many there were, how long those that ended took in all, on average and at the longest, the CPU time they used, the most memory one held, and how many were cut short or are still going.
A figure that was not read, such as the CPU time in readings from before the cores were counted, is shown as not read, and a list with none says `none recorded`.
Then it says where the steps' time went: the agents' time in all on the host, waiting on the model and the rest, then the same for each step, every card's in it together, and how many steps had no split.

`ocnus host report --card <space> <card> --json` gives a program what the host recorded while each of a card's steps ran, as one line of JSON, so that a slow step can be set beside how busy the host was then.
Its `steps` are each time the card was in a step, oldest first, with the start and end `task log` gives it, the time it waited on you included.
The step the card is in now runs to now and is marked `open`.
Each step has its `points`, one for each reading, with the time it covers, how busy the CPU was across all cores, the memory used, and the memory pressure as `normal`, `warning` or `critical`.
They are the whole host's figures, not the card's own share.

A step with 60 readings or fewer comes back reading by reading.
One with more comes back as 60 points at most: its time is cut into 60 equal parts, and each part with a reading in it gives one point, with the average of its readings' CPU and memory and the worst of their memory pressure, so every reading counts and none is dropped.
Time with no reading has no point, so it is never given as idle or as 0.
Each step says how many readings it has and how many of its seconds they cover, and with recording off the JSON says `"recording": false` and still lists the steps, so a program can show "not recorded" in place of an empty chart.
It can be asked at any point in a card's life, and after its task is finished, for as long as the readings are kept.
A request it cannot make sense of, such as a period beside `--card` or a card that is not a card ID, is refused with a message on stderr, exit 1 and nothing on stdout, so a program never reads words as JSON.

See [herdr/guide/recording-the-host/readings.md](../herdr/guide/recording-the-host/readings.md) for what a reading holds, and [herdr/guide/recording-the-host/card-report.md](../herdr/guide/recording-the-host/card-report.md) for every key of a card's JSON.
