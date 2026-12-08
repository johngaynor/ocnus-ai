# Recording the host

ocnus can record how hard the host, the machine it runs on, works while its agents are open, so that whether the machine holds the work back can be read afterwards, without watching it happen.
It is off until you turn it on, and works on macOS only.

```sh
ocnus host on                 # turn recording on
ocnus host report [<period>]  # the host's numbers and the work summed up, and where the steps' time went
ocnus host report --card <space> <card> --json  # what the host recorded while each of a card's steps ran, as JSON for programs
ocnus host off                # turn it off, and delete every reading
ocnus host                    # whether recording is on, and what it has
ocnus host --json             # whether recording is on, as {"host":"on"} or {"host":"off"} for programs
ocnus tests run <command>     # run a test command, and record the test run
```

`host on` and `host off` turn it on and off, and in Herdr so does the settings button's Host recording row (see [Recording the host: on and off](recording-the-host/on-and-off.md)).
While it is on, the recorder, a terminal in herdr-core called `ocnus-host`, starts with the first agent (see [Recording the host: the recorder](recording-the-host/the-recorder.md)).
It takes a reading every 10 seconds, of numbers only: CPU, memory, disk, network, and power and heat (see [Recording the host: a reading every 10 seconds](recording-the-host/readings.md)).
It takes them only while an agent is open, and stops once none is (see [Recording the host: only while an agent is open](recording-the-host/only-while-an-agent-is-open.md)).
Nothing starts it with the machine: after a restart it starts again with the next agent (see [Recording the host: nothing starts with the machine](recording-the-host/nothing-starts-with-the-machine.md)).
A reading keeps the CPU and memory of ocnus's agents, with everything running in their terminals, apart from the rest of the machine (see [Recording the host: ocnus's agents apart from the rest](recording-the-host/agents-apart-from-the-rest.md)).
With it goes each agent's own share of that CPU and memory, named by the card it works on, its phase and the step that card is in (see [Recording the host: each agent's share, and its work](recording-the-host/agent-shares.md)).
Each reading also counts the agents open as working or waiting, and each share says which its agent was (see [Recording the host: working or waiting](recording-the-host/working-or-waiting.md)).

While it is on, `task new` and `task build` also start `claude` with hooks that mark the agent's time, so that each reading splits each agent's time in its step into three: on the host, while its tools run; waiting on the model; and the rest, such as waiting on you (see [Recording the host: each agent's time, split in three](recording-the-host/time-splits.md)).
Each wait on the model is kept too, as its start and end and nothing more (see [Recording the host: each wait on the model](recording-the-host/model-waits.md)).

Beside the readings go the test runs: the build phase's skills run every test command through `ocnus tests run`, which records each run with its card and repo (see [Recording the host: each test run](recording-the-host/test-runs.md)).
Each reading also holds the share of each test run going then, which is in its agent's share too (see [Recording the host: each test run's share](recording-the-host/test-run-shares.md)).

The card, phase, step and repo are the only names the readings hold, and a test run's command is there only as its fingerprint (see [Recording the host: what a reading never holds](recording-the-host/what-a-reading-never-holds.md)).
Recording needs no admin rights, sends nothing off the machine, keeps what it records for 90 days, and uses well under 1% of the CPU (see [Recording the host: safe on a work computer](recording-the-host/safe-on-a-work-computer.md)).

`host report` sums up a period's readings, never card by card: how much of it was recorded, the host's numbers, the work by step, phase and repo, and where the steps' time went (see [Recording the host: `host report`](recording-the-host/host-report.md)).
`host report --card <space> <card> --json` gives a program what the host recorded while each of a card's steps ran, so that a slow step can be set beside how busy the host was then (see [Recording the host: `host report --card`](recording-the-host/card-report.md)).
In a worktree, the worktree's copy of ocnus runs the forms of `host` that read, and refuses those that change the readings (see [Recording the host: in a worktree](recording-the-host/in-a-worktree.md)).
