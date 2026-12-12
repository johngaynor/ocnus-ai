# Setting up a machine: test runs on another machine

A whole run of ocnus's own tests keeps every processor of a machine busy for about nine minutes, and with the runs set to queue, the next run waits its turn behind it (see [test runs](test-runs.md)).
When another of your machines sits idle, another Mac or a plain Linux machine, a run can go there instead, over SSH, and come back as if it had run here.

```sh
OCNUS_TEST_ON=mac-b ocnus tests run npm test -- task-start handoff
```

- **It sends the worktree as it stands.**
  `ocnus tests run` makes an archive of the worktree, its uncommitted and untracked changes included, and the files `.gitignore` leaves out left out.
  It makes it without touching the worktree, its index or the repo: nothing is committed, staged or pushed, and nothing goes to GitHub.
- **It gives back what the run printed, and how it ended.**
  The run's stdout comes back on stdout and its stderr on stderr, as a run here prints them, and `ocnus tests run` exits as the run did.
  The card and its agent stay where they are.
- **It runs there as a run of that machine's own.**
  The other machine takes a run only while no test run of its own is going, and the run goes into its test runs, as a run started there does, so that a run started there after it shares the processors with it, or waits its turn.
  That holds with the machine set up under its owner, as below: under a user of its own, the run is that user's alone (see [A user of its own](#a-user-of-its-own)).
  It is never on that machine's fast track.
  `tests ls` on that machine, and its Test runs section and web page where it has ocnus, list it as the card's run from this machine, as `LAB-695 from mac-a`.
- **It shows here while it goes there.**
  `tests ls` here, the Test runs section and the web page list it as the card's run on that machine, as `LAB-695 on mac-b`, doing `on mac-b` and holding none of this machine's processors.
  A run here never waits behind it, since it is not in the test runs that `test/run.sh` counts.
  While the host is recorded, its row in the host's readings names the machine it ran on (see [Recording the host: each test run](../recording-the-host/test-runs.md)).
- **Only ocnus's own tests go.**
  It sends `npm test`, `npm test -- <area>...`, `test/run.sh [<area>...]` or `./test/run.sh [<area>...]`, run at the top of a clone or worktree of ocnus.
  Any other command, a run with `OCNUS_TEST_SHARD`, `OCNUS_TEST_JOBS` or `OCNUS_TEST_TIMES` set, or a run with no `OCNUS_TEST_ON`, runs here, as it does without it, unless sending is on (see [Sending a run by itself](#sending-a-run-by-itself)).
  When `OCNUS_TEST_ON` names a machine your settings do not, it says so in one line, and the run goes here.
- **A run the machine does not take runs here.**
  When the machine cannot take the run, or the connection is lost partway, the run goes here instead, with one line saying why (see [When the run goes here instead](#when-the-run-goes-here-instead)).
- **Stopping it stops it there.**
  Ctrl-C or TERM to `ocnus tests run` stops the run on the other machine within a few seconds, and a run that ends or is stopped leaves nothing behind there, nor here.

## Setting a machine up with one command

On this machine, the one the runs go from, name the other machine and give its SSH destination:

```sh
ocnus tests host add mac-b me@mac-b
```

- **It makes ocnus's key for test runs**, `~/.config/ocnus/tests-send/id_ed25519`, with no passphrase, when there is none, and keeps the one that is there.
- **It records the other machine's host keys** in ocnus's own known hosts, `~/.config/ocnus/tests-send/known_hosts`, from `ssh-keyscan`, each line once.
  Over Tailscale, the tailnet's own keys vouch for the machine that answers.
  Over any other network, check what it added against the keys on the other machine, in `/etc/ssh/ssh_host_*.pub`, since `ssh-keyscan` takes whatever answers.
- **It copies the receiving command there** over your own SSH login, plain `ssh me@mac-b`, not ocnus's key, which only runs the receiving command.
  It asks the other machine for its home and for `node`, as its login shell finds it, and writes `~/.local/share/ocnus/take-run` there, with `take-run.env` beside it naming node's folder, as the steps by hand below do.
  It refuses, having changed nothing, when the other machine has no `node`.
- **It names the machine in your settings**, as `"tests_hosts": {"mac-b": "me@mac-b"}`, beside what the file holds already.
  `ocnus tests` lists the machines named there.
- **It prints the `authorized_keys` line** for you to add on the other machine, as the last of the steps by hand there says.
  The line takes the key from this machine's Tailscale addresses alone, from `tailscale status`.
  Without Tailscale, give the addresses or patterns yourself, joined with commas, as `ocnus tests host add mac-b me@mac-b --from 192.168.1.0/24`.

It checks the name, the destination, the addresses and the other machine's answers before it changes anything.
Run again, it keeps the key and prints the same line.
Only you set a machine up: run from the session of an agent ocnus started, it is refused, and changes nothing.

Then add the line on the other machine, as its owner, to `~/.ssh/authorized_keys`, and a run sent with `OCNUS_TEST_ON=mac-b` goes there.

## Setting a machine up by hand

These are the steps the command takes, and the one it leaves to you.
The other machine needs no clone of ocnus, no ocnus and no page server: only the receiving command, a copy of `cli/take-run`, and an SSH key that runs it and nothing else.
On this machine, the one the runs go from:

1. Make the key, with no passphrase, since no one is there to type it:

   ```sh
   mkdir -p ~/.config/ocnus/tests-send
   ssh-keygen -t ed25519 -N '' -f ~/.config/ocnus/tests-send/id_ed25519
   ```

2. Add the other machine's host keys to a known hosts file of ocnus's own, which ssh checks it against, refusing a machine whose key has changed:

   ```sh
   ssh-keyscan mac-b >> ~/.config/ocnus/tests-send/known_hosts
   ```

   Check what it added against the keys on the other machine, in `/etc/ssh/ssh_host_*.pub`, since `ssh-keyscan` takes whatever answers.
3. Name the machine in `~/.config/ocnus/settings.json`, beside what the file holds already, with its SSH destination:

   ```json
   "tests_hosts": {"mac-b": "me@mac-b"}
   ```

   The name is what `OCNUS_TEST_ON` takes, made of letters, digits, `.`, `_` and `-`, as a machine's name is.
   The destination is what you would give ssh, as `me@mac-b`, `mac-b.local` or a Tailscale name, made of letters, digits, `.`, `_`, `@` and `-`, and not starting with `-`.
   A `"tests_hosts"` of another shape makes the file not valid settings.

On the other machine, as its owner, the user you run ocnus's own tests as there, so that a run sent there goes into the same test runs as yours (see [A user of its own](#a-user-of-its-own) for the other choice and its cost):

1. Copy the receiving command from a clone of ocnus, or from the npm package, which ships it, as `$(npm root -g)/@johngaynor/ocnus/cli/take-run`:

   ```sh
   mkdir -p ~/.local/share/ocnus
   cp take-run ~/.local/share/ocnus/take-run
   chmod 755 ~/.local/share/ocnus/take-run
   ```

2. Name node's folder in `~/.local/share/ocnus/take-run.env`, since a forced command's `PATH` is only the system's, and some of ocnus's tests run the real `node`:

   ```sh
   echo "NODE_DIR=$(dirname "$(command -v node)")" > ~/.local/share/ocnus/take-run.env
   ```

   A machine with `node` in `/usr/bin` or `/bin` needs no such file.
3. Add one line to `~/.ssh/authorized_keys`, with this machine's Tailscale addresses, which `tailscale ip` prints there, the other machine's home, and the public key, `~/.config/ocnus/tests-send/id_ed25519.pub` here:

   ```
   restrict,from="100.101.102.103,fd7a:115c:a1e0::1",command="/Users/me/.local/share/ocnus/take-run" ssh-ed25519 AAAA… ocnus test runs from mac-a
   ```

Then a run sent with `OCNUS_TEST_ON=mac-b` goes there.

## Sending a run by itself

With sending on, a run that would wait its turn here goes by itself to one of the machines `"tests_hosts"` names that is free, with no `OCNUS_TEST_ON`, so that an idle machine is put to work without anyone choosing it.
Turn it on, or off again, with:

```sh
ocnus tests send on
ocnus tests send off
```

It is `"tests_send"` in `~/.config/ocnus/settings.json`, off when the file leaves it out.
Only you turn it on or off: run in the session of an agent ocnus started, the command is refused, and the file is left as it was.
`ocnus tests` says whether it is on, and `ocnus tests --json` gives it as `"send"`.

- **It looks only when the run would wait.**
  The runs have to be set to queue, with `ocnus tests queue`, and a run of ocnus's own tests has to be going here, so that this one would wait its turn behind it.
  A run that would start at once here runs here.
- **It asks every machine at once.**
  It asks each machine for its status over the same key, as `status`, which the receiving command answers with one line, and waits up to 10 seconds for the answers.
- **It picks a free machine.**
  A machine is free when it has no test run going or waiting, has every tool a run needs, and is less than half loaded: its load over the last minute is under half its processors.
  Of the machines that are free, it picks the one with the most processors, and the first by name when several have as many.
- **It stays here** when no machine is free or answers, when the run goes on this machine's fast track, and when the run is a shard or sets `OCNUS_TEST_JOBS` or `OCNUS_TEST_TIMES`.
  A run goes on the fast track as it does without sending: it names areas, in the task of a card on it (see [test runs](test-runs.md)).
  A run of the whole suite in that task would still wait its turn, so it may go.
  It says nothing then.
- **A machine it picked that does not take the run** runs it here, as for a machine `OCNUS_TEST_ON` names, with one line that says the machine was picked, as:

  ```
  ocnus: running here: mac-b, which was picked as free, did not take the run: it refused a run, since this machine is busy with a test run of its own.
  ```

## What the `authorized_keys` line does

- **`command=`** has sshd run the receiving command whatever the caller asks for, a shell, `scp` and `sftp` included, with what was asked in `SSH_ORIGINAL_COMMAND` (man sshd, AUTHORIZED_KEYS FILE FORMAT).
  The receiving command takes only `run`, with a header line it checks, then the archive, and `status`, and refuses anything else, having run nothing.
- **`restrict`** turns off port, agent and X11 forwarding, a terminal and `~/.ssh/rc` for the key.
- **`from=`** takes the key only from the addresses it lists, so the key alone, copied elsewhere, opens nothing.
- **The comment at the end**, `ocnus test runs from mac-a`, says which machine's key it is, so that you can find it and take it out.

## What the receiving command does

- **It says what the machine is doing, when asked.**
  For `status` it reads nothing and runs nothing, and prints one line, `ocnus-take-run 1 cpus=<processors> load=<load> runs=<runs> missing=<tools>`: its processors, its load average over the last minute, the test runs going or waiting there, and the tools missing, as below, separated by commas.
- **It checks before it runs anything.**
  The header has to be `ocnus-run 1 <bytes> <machine> <card> [<area>...]`, with the bytes a whole number up to 256 MB, the machine and the card named as ocnus names them, and each area a test area's name.
  It refuses, naming what is missing, when the machine lacks a tool ocnus's tests need: `git`, `jq`, `perl`, `ps`, `script`, `shasum`, `sqlite3` or `stty` in `/usr/bin` or `/bin`, `gzip`, `head` or `tar` there, which it runs itself, or `node`.
  It refuses as busy while a run of that machine's own tests is going.
- **It runs only the archive's test runner.**
  It extracts the archive into a throwaway folder, `~/.config/ocnus/test-runs/from/<machine>/<card>-<pid>/ocnus`, refusing one with no `test/run.sh`, and runs its `test/run.sh` with the areas, in a process group of its own.
  The run gets a clean environment: `PATH`, with node's folder first, `HOME`, `TMPDIR`, and `OCNUS_HOME` and `LANG` when they are set.
- **It stops the run when the caller goes away.**
  sshd sends a command run without a terminal no signal when the caller goes away, but closes its stdin, so it stops the run's group when its stdin ends, when its parent has gone, or after 30 minutes.
- **It leaves nothing behind.**
  It removes the folder however the run ends, and exits as the run did.
  On macOS it keeps the machine awake while the run goes.
- **When it does not take the run**, it says why on stderr and exits 64 before the run starts, and the run goes here instead (see [When the run goes here instead](#when-the-run-goes-here-instead)).

## When the run goes here instead

Sending a run away never costs its result: when the machine named does not take it, `ocnus tests run` runs it here, as it does without `OCNUS_TEST_ON`, and exits as the run here did.
It says why first, in one line on stderr:

```
ocnus: running here: mac-b did not take the run: it refused a run, since this machine is busy with a test run of its own.
```

- **ssh cannot reach the machine**, or the machine refuses the key, which ssh ends with 255 before the run starts: the line says it could not be reached, with what ssh said.
- **The receiving command refuses the run**, with 64 before the run starts: the line gives its why, such as busy, a tool missing there, or a header of a version it does not take, from a receiving command older or newer than this machine's ocnus.
- **The receiving command ends any other way before the run starts**, as with 127 when it is gone from where the key's `command=` names it, or 126 when it cannot be run: the line gives how it ended, with the last thing said.
- **This machine cannot send the run**, since it cannot make its scratch folder, the archive of the worktree or the FIFOs ssh reads and writes: the line says the machine was not sent the run, and why.
- **The connection is lost after the run started there**, which ssh ends with 255: the lines the run printed there have been passed on already, and the line says the run starts again here, as `ocnus: running here: mac-b lost the connection to me@mac-b after the run started there, so it starts again here.`

Everything sending the run made here, its FIFOs, its scratch objects and its archive, is removed before the run here starts.
Once the run has started there, any other exit is the run's own, and `ocnus tests run` exits with it, as the run there ended.
A run stopped with Ctrl-C or TERM is not run here.

## A user of its own

The archive's code runs as the user whose `authorized_keys` holds the line, with all that user can reach: anything the archive's tests do, they do as that user.
Set up under the machine's owner, as above, a run sent there can reach all the owner can, but it is one of the owner's own test runs: the receiving command sees the owner's runs and refuses as busy while one is going, and a run the owner starts after it shares the processors with it, or waits its turn.
For a real wall between the two machines, you can make a user of its own on the other machine instead, such as `tests`, with nothing in its home but what the runs need, and put the line in its `authorized_keys`, with the destination `tests@mac-b`.
That wall has a cost: the test runs are kept per user, in each user's `~/.config/ocnus/test-runs`, so a run sent there neither sees the owner's runs nor is seen by them.
It is taken while the owner has a run going, and the two each take every processor, as runs on two machines would.

## A Linux machine

A plain Linux machine takes runs as a Mac does.
It needs `bash`, `tar`, `gzip` and `perl`, and the tools above, in `/usr/bin` or `/bin`, which on Debian or Ubuntu are:

```sh
sudo apt install git jq sqlite3 bsdutils procps perl
```

`node` comes from wherever you install it, named in `take-run.env` as above.
