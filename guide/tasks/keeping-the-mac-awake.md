# Tasks: keeping the Mac awake through a test run

The build phase's skills run every test command through `ocnus tests run`, whole suite or part (see [Recording the host: each test run](../../herdr/guide/recording-the-host/test-runs.md)).
On macOS, `ocnus tests run` keeps the Mac awake while the command runs, from the moment it starts to the moment it ends.
A run that waits its turn in the test queue waits inside the command, so the hold covers that wait too.
Without it, a Mac set to sleep after a minute idle could go to idle sleep partway through a long run, while the agents all wait on their test runs, and a run would then take hours more than its tests do.

## How it holds

Before anything else, `tests run` starts `caffeinate -i -w <its own process>`, which holds off idle system sleep for as long as that process is there.
When the run is not recorded, that process becomes the command, so the hold lasts exactly as long as the command.
When it is recorded, that process is the one that waits for the command and writes its row, so the hold ends once the row is written.
The hold is kept by the process, not run around the command, so the command's output, its stdin, its exit code and how Ctrl-C and other signals reach it are as they are without the hold.
`caffeinate` is started apart from the command, not as its child, so a command that waits for all its children does not wait for it, and its CPU is not counted in the test run's own.
Once the command has ended, whether it passed, failed or was stopped, the hold ends with it, and nothing is left behind.

## Which runs get it

- **Every run on macOS** gets the hold, recorded or not: with recording off, outside the space's repos and with no card, as with a recorded run.
- **On Linux, and on a Mac with no `caffeinate` on the `PATH`,** the command runs as it does without the hold, and nothing more is printed.

The hold keeps off idle sleep alone.
Sleep you ask for, a closed lid and the display going to sleep are as they were, and the machine's sleep settings are left as they are.

## Seeing it

While a run goes, `pmset -g assertions` shows the hold as a `PreventUserIdleSystemSleep` named "caffeinate command-line tool", with "caffeinate asserting on behalf of Process ID" and the process of `tests run`.
Once the run has ended, it is gone.
