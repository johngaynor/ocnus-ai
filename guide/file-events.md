# When macOS's file-event daemon holds too much memory

This is for anyone running ocnus on a Mac.
macOS's file-event daemon, `fseventsd`, tells apps such as Spotlight and Time Machine which files have changed, and it has a known fault on macOS 26 and 27 that heavy file churn sets off.
ocnus's test runs are such churn: each case makes and removes a folder of its own with a new name, so nearly every path a run touches is one `fseventsd` has not seen before.

## What the fault does

`fseventsd` keeps a table of the paths that changed, and a sweeper frees its old records as new events come in.
After enough churn the sweeper stops for good, and from then on each new path that changes leaks about 350 bytes.
None of it comes back when the churn stops: only a restart of `fseventsd` frees it.
On 8 December 2026, on the machine ocnus is built on, it went from 194 MB to about 20 GB in under five hours, most of it compressed, and pushed 15.7 GB into swap.
A healthy `fseventsd` holds a few MB.

## How to see it

- The Memory mod shows a warning in place of its figures once `fseventsd` holds more than 1 GB, compressed memory included, which it checks every 30 seconds (see [the `memory` mod](../herdr/guide/mods/memory.md)).
- `top -l 1 -pid $(pgrep -x fseventsd) -stats mem` prints what it holds, compressed memory included, without root, where `ps` leaves compressed memory out.
- `fseventsd` logs `event table has grown too large` when the fault starts, which `log stream --predicate 'process == "fseventsd"'` shows as it happens.

## How to recover

`sudo killall fseventsd` frees the memory.
It asks `fseventsd` to quit, and launchd starts a fresh one at once, so nothing has to be started again by hand.
Swap and compressed memory fall back within minutes.

It needs root, and ocnus runs as you, so ocnus never restarts `fseventsd` itself.
A watchdog running as root can do the restart unattended, such as Hixie's [`fseventsd-watchdog`](https://github.com/Hixie/contraptions/tree/main/fseventsd-watchdog), which restarts it when the log line appears.
