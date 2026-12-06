# Setting up a machine: test runs

The [settings file](profiles.md) also says how the runs of ocnus's own tests on this machine (`npm test`, in a clone of ocnus or a worktree of one) use its processors, as `"tests": "share"` or `"queue"`.
They share until you choose otherwise: with no `"tests"` in the file, or no file, and `install` and `update` never write one.

```sh
ocnus tests          # say which is set (--json for programs)
ocnus tests queue    # have test runs go one at a time
ocnus tests share    # have them share the processors again
ocnus tests ls       # list the test runs going, and how each uses the processors (--json for programs)
```

Sharing, runs going at the same time run one case per processor between them.
With `queue`, a run that starts while another is going says that it is waiting, and how many runs are ahead of it, and starts no case until none that started before it is going, whether those ended or were stopped with Ctrl-C or `kill -9`.
Then it has every processor, though a case that a run stopped with Ctrl-C still had going keeps its processor until it ends.
Runs that wait go in the order they started, and a run with `OCNUS_TEST_JOBS` set waits its turn too.
Each run reads the setting as it starts, so a run already going or waiting keeps to the one it started with.
`share` and `queue` leave the profiles and `"archive"` as they are, and anything else is refused, naming both, with the file left as it was; a `"tests"` that is not `"share"` or `"queue"` makes the file not valid settings.
A test run reads the file with `jq` alone, and shares when it does not find `"queue"` there.

`ocnus tests ls` lists the runs going, in the order they started, under a line that says which is set.
Each line names its run's card, such as `LAB-241`, when the run was started in a task's folder, and its folder's name otherwise, then says whether it is sharing the processors, waiting its turn, having its turn or running with `OCNUS_TEST_JOBS`, how long ago it started, and how many processors it holds, such as `5/10`.
A run that started before a switch and still goes the way it started, sharing though the runs now queue, or waiting though they now share, is marked `old mode`.
With no run going it says so in one line.
In Herdr, the Test runs section, right under CPU in the `default` layout's sidebar, shows the same, reading `ocnus tests ls --json` every 2 seconds: one line with no run going, and a row taller for each run going, as far as the window has room.
