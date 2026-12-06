# Recording the host

ocnus can keep a record of how hard the host, the machine it runs on, works while its agents are open.
Then whether the machine holds the work back can be read afterwards, without watching it happen.
It is off until you turn it on, and works on macOS only.

```sh
ocnus host                    # whether recording is on, and what it has
ocnus host on                 # turn recording on
ocnus host off                # turn it off, and delete every reading
ocnus host report [<period>]  # the host's numbers and the work summed up, and where the steps' time went
ocnus host report --card <space> <card> --json  # what the host recorded while each of a card's steps ran, as JSON for programs
ocnus tests run <command>     # run a test command, and record the test run
```
