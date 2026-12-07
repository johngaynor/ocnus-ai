# Setting up a machine

```sh
npm install -g @johngaynor/ocnus
ocnus install
```

`ocnus install` links this repo into the tools on a machine, and `ocnus update` keeps it current.
That covers the Herdr setup, the skills, and the three phase profiles in [agents/](../../agents/), which it links into `~/.claude/agents`; see [herdr/guide/set-up-a-clean-machine.md](../../herdr/guide/set-up-a-clean-machine.md) for the full walkthrough.
`install` ends by telling you to switch Herdr to the `default` layout, which holds ocnus's panels: the Ocnus spaces panel, the Cards and Steps panels, the Step counts section right above the Usage section, which is above Memory and CPU, the Test runs section right under CPU, the Layout dropdown and the settings button.
Herdr's own Agents section is not on it.
Herdr starts on its own layout, which has no Layout dropdown, so the first switch is `ctrl-shift-l`, pressed until `default` shows.
The Layout dropdown lists `showcase` and `vibe` too.
`showcase` places every mod ocnus ships, each in a block of its own, so that you can see each one working before you choose what to put in a layout of your own.
`vibe` is three columns for steering every agent without reading code, with no files, diffs or split terminals, and the dropdown again, to come back to `default`.
Its middle column starts with the card list, the cards that are running and every open card of the space that is showing, and its right column opens with the Ocnus banner and the settings button, above Needs you, every question that waits on you in the space, each answered with a click, which turns into the opened agent when you open one: its brief, its live conversation and a Trace of its steps.
The `vibe` layout's file, [herdr/guide/layouts/vibe.md](../../herdr/guide/layouts/vibe.md), says what each column holds.

`ocnus help`, which `ocnus` with no command is too, lists every command, then ends with the full path of this install's `README.md`, whose index lists the guides that say the rest.

In a terminal, `ocnus install` and `ocnus help`, which `ocnus` with no command is too, open with a banner: OCNUS in block letters beside Ocnus on his rock, plaiting a rope that his donkey eats as fast as he makes it.
A terminal at least 79 columns wide and 24 rows tall, whose `TERM` is not `dumb`, shows the whole banner.
It moves once, for about three seconds, then stays, and the command goes on below it; Ctrl-C while it moves stops `ocnus` before the command runs.
With `NO_COLOR` set, it is still and has no colour.
Any other terminal at least 44 columns wide gets the OCNUS letters alone, six lines, in colour unless `NO_COLOR` is set or `TERM` is `dumb`.
Piped or sent to a file, or in a terminal narrower than 44 columns, both print what they print without it, so `ocnus help | less` reads as it always has.
No other command shows either, nor does the usage an unknown command gets, but for the picture below.
`NO_COLOR` and `TERM` are read from the environment alone: the env file sets neither.

In a terminal one row taller, at least 79 columns wide and 25 rows tall, whose `TERM` is not `dumb`, with `NO_COLOR` unset, `ocnus install` and `ocnus status` show their work under the banner instead.
The banner moves at the top, a bar under it fills as each part of the work finishes, and under the bar one line says what is being done now, such as "Checking the Linear key", which asks Linear and takes longest.
install's parts are linking, the settings file, the dev profiles and `PATH` on a clone, the launchd agent, and refreshing Herdr once it has been opened; status's are its checks.
For install the banner moves for about three seconds, as above, and longer only while a part is still running; for status, for as long as it checks.
Then the banner rests, and below it status prints its report, as it does in any other terminal, and install the lines that are left for you to see to, such as a link skipped because a file is in the way or a folder missing from `PATH`, then its closing "Done" line.
The lines that only say what install did, such as each link it made, are not printed there.
If something fails, the picture stops where it is, and below it comes everything the command printed, the error with it, as it would have printed it without the picture.
Ctrl-C stops `ocnus` there too.
However it ends, the cursor shows again and the prompt comes back below it all.
In any other terminal, or piped, both print what they always have: install with the banner as above, and status its report alone.

Neither `install` nor `update` needs the Herdr app open, or even opened before.
The mods and layouts go in Herdr's folder, `~/.config/herdr-app`, which Herdr makes when it is first opened.
Until then, both link the skills and the profiles and make the settings file, and say that the mods and layouts wait: open Herdr once, then run `ocnus update`.
Once Herdr has been opened, they link the mods and layouts whether the app is open or not.
With it open, they refresh it, so it reads them at once; with it closed, it reads them when it starts.

Both also write a launchd agent, `~/Library/LaunchAgents/com.johngaynor.ocnus.merges.plist`, and load it, so that ocnus's watch on the merges (see [Tasks: ocnus's watch on the merges](../tasks/merge-watch.md)) comes back by itself after a restart.
launchd runs `ocnus task merges --wake` once the launchd agent is loaded, as at login, and every minute after, with the `PATH` of the `install` or `update` that wrote it, and its `OCNUS_HOME` if set.
`update` writes and loads it again when that has changed, such as after a change to your `PATH`, and loads it again if it was booted out.
Once the `ocnus` it names is gone, as after `npm uninstall`, the launchd agent removes its own file and boots itself out of launchd.
On a machine with no `launchctl`, both say so and write nothing, and the watch then comes back only when an `ocnus` command wakes it.
`ocnus uninstall` boots the launchd agent out and removes its file, with the rest of what `install` set up; see [Setting up a machine: uninstalling](uninstall.md).

`ocnus status` says whether herdr-core, which runs each agent's terminal, is running.
Not running is in order, since `task new` and `task start` start it; Herdr not installed is a problem, which makes `status` exit non-zero.
The app being closed is in order, and so is Herdr never opened: the mods and layouts are then listed as `waiting`.
See [herdr/guide/keeping-a-machine-up-to-date.md](../../herdr/guide/keeping-a-machine-up-to-date.md).

Under `Watch on the merges:`, `status` also shows ocnus's watch on the merges (see [Tasks: ocnus's watch on the merges](../tasks/merge-watch.md)), from what it leaves, and never starts it.
The first line says it is running, with how long ago its last pass began and how many cards wait on their merge, or that it is not running and no card waits.
Either one is in order.
While cards wait, it is a problem, which makes `status` exit non-zero, when the watch has not begun a pass in the last 3 minutes: run `ocnus update`, which wakes it.
With herdr-core not running, the line says to start it first, with `hc server start`, since an update never starts it.
A last pass that found `gh` signed out, or its token refused, is a problem too, naming `gh auth login`; one that could not reach GitHub for another reason is a note, since the watch asks again each minute.
The last line is the launchd agent: `written`, or a problem when it is missing or not what `update` would write, which `ocnus update` fixes.
It is compared with the `PATH` the agent has, not the one `status` runs with.
On a machine with no `launchctl`, it is a note.
