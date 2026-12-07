# Recording the host: safe on a work computer

- **Safe on a work computer.**
  Recording needs no admin rights and runs no `sudo`, `powermetrics` or `wdutil`: the CPU time it asks for is that of your own processes alone.
  It sends nothing off the machine: the network it reads is the traffic already there.
  Readings older than 90 days are deleted, with their shares, their splits and their test runs' shares, the waits on the model that ended then, the test runs that started then, and the marks files untouched for 90 days, when the recorder starts and every hour of readings.
  A reading takes about a quarter of a second of CPU, and watching a test run about 20 ms of CPU a second while it runs, for one `ps` and the sums, and about 20 ms once, for the fingerprint of its command, so recording uses well under 1% of the CPU, all cores together, and `host report` says how much it used, watching the test runs included.
