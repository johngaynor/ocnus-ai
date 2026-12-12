# Setting up a machine

1. Install Herdr:

   ```sh
   curl -fsSL https://releases.herdr.dev/app/install.sh | sh
   ```

   This installs the Herdr app, herdr-core (which runs the terminals, and so is the host of the agent in each tab), and the `herdr-app` and `hc` commands in `~/.local/bin`.

   Put that folder on your `PATH` if it is not there yet; the installer says when it is not.
   ocnus finds both commands in it either way, but these docs have you run `hc` yourself, such as `hc server start`.
   With zsh, the shell macOS starts:

   ```sh
   echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.zshrc
   ```

   With bash, add the same line to `~/.bashrc` instead.
   Then open a new terminal, where `which hc herdr-app` prints both.

2. Open Herdr once and sign in, now or after the next two steps.
   The first start creates `~/.config/herdr-app` and fills it with Herdr's own mods and layouts.
   ocnus links its own mods and layouts into that folder, so they wait until it is there.

3. Install ocnus (needs Node):

   ```sh
   npm install -g @johngaynor/ocnus
   ```

4. Run the installer:

   ```sh
   ocnus install
   ```

   It links every mod and layout into Herdr, every skill into `~/.claude/skills` and the three phase profiles in [agents/](../../agents/) into `~/.claude/agents`, and refreshes Herdr if the app is open.
   You can leave out the layouts you do not use, from the checklist it shows in a terminal or with `--leave-out`, as in `ocnus install --leave-out vibe`, and it keeps that choice for `update` and `status` (see [Setting up a machine: the layouts](layouts.md)).
   It also makes `~/.config/ocnus/settings.json`, the model and effort each of the four profiles runs on, with every profile on Opus at `xhigh` effort (see [Setting up a machine: the profiles](profiles.md)).
   It is safe to re-run, and it never replaces a real file or someone else's link that is already there, or a settings file that is there.

   The first time, in a terminal, it asks you to name this machine, before anything else, and offers the Mac's own name, which Enter takes.
   A card handed over to another machine names the machine it came from and the one that holds it by these names (see [Tasks: `task handover` and `task pickup`](../tasks/task-handover.md)).
   `ocnus web`'s page names the machine that serves it by its name too, and `ocnus web` serves nothing on a machine with none (see [Tasks: the web page](../tasks/the-web-page.md)).
   The name is kept in `~/.config/ocnus/machine`, and holds letters, digits, `.`, `_` and `-` alone, at most 40 of them: each run of other characters in what you type becomes one `-`.
   Run again, `install` keeps the name the machine has, and does not ask for one.
   Piped, or with no terminal, it sets no name, and says that running it in a terminal sets one.

   Then, in a terminal, it shows a checklist of ocnus's layouts, each ticked unless you left it out, and once you press Enter it links the ones ticked.
   It shows the checklist each time it runs in a terminal, with the choice kept ticked, so running `install` again is how you change which layouts it links (see [Setting up a machine: the layouts](layouts.md)).

   The app does not have to be open.
   With it closed, Herdr reads the links when it starts.
   Before Herdr has been opened, `install` does all of this but the mods and layouts, makes nothing in `~/.config/herdr-app`, and says so on a line of its own:

   ```
     waiting  mods and layouts: Herdr has not been opened yet. Open it once, then run: ocnus update
   ```

   Once Herdr has been opened, `ocnus update` links them.

5. Switch Herdr to the `default` layout, which holds ocnus's panels: the Ocnus spaces panel, the Cards and Steps panels, the Step counts section right above the Usage section, which is above Memory and CPU, the Test runs section right under CPU, the Shipped section right under Test runs, the Layout dropdown and the settings button.
   Herdr's own Agents section is not on it.
   `install` ends by telling you to switch.
   Herdr starts on its own layout, which has no Layout dropdown, so the first switch is `ctrl-shift-l`, pressed until `default` shows; on `default` the dropdown is at the top of the sidebar.
   It lists ocnus's other layouts too, `vibe`, `hive` and `showcase`, unless you left them out.
   `vibe` is three columns for steering every agent without reading code, with no files, diffs or split terminals, and has the dropdown in the same place: pick `default` there to come back.
   Its middle column starts with the card list, the cards that are running and every open card of the space that is showing, and its right column opens with the Ocnus banner and the settings button, above Needs you, every question that waits on you in the space, each answered with a click, which turns into the opened agent when you open one: its brief, its live conversation, a Trace of its steps and a Terminal tab with the agent's terminal alone.
   The `vibe` layout's file, [herdr/guide/layouts/vibe.md](../../herdr/guide/layouts/vibe.md), says what each column holds.
   `showcase` places every mod ocnus ships, each in a block of its own, so that you can see each one working before you choose what to put in a layout of your own.
   It has the dropdown as well, where picking `default` goes back.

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

`install` and `update` also write a launchd agent, `~/Library/LaunchAgents/com.johngaynor.ocnus.merges.plist`, and load it, so that ocnus's watch on the merges (see [Tasks: ocnus's watch on the merges](../tasks/merge-watch.md)) comes back by itself after a restart.
launchd runs `ocnus task merges --wake` once the launchd agent is loaded, as at login, and every minute after, with the `PATH` of the `install` or `update` that wrote it, and its `OCNUS_HOME` if set.
Once the `ocnus` it names is gone, as after `npm uninstall`, the launchd agent removes its own file and boots itself out of launchd.
On a machine with no `launchctl`, both say so and write nothing, and the watch then comes back only when an `ocnus` command wakes it.
`ocnus uninstall` boots the launchd agent out and removes its file, with the rest of what `install` set up; see [Setting up a machine: uninstalling](uninstall.md).

## Keeping it up to date

```sh
ocnus update
```

This reinstalls ocnus through npm, from the update channel: the latest release on `release`, the default, or the latest merge build on `next`, which `ocnus update --next` installs for one run too (see [Setting up a machine: the update channel](channel.md)).
A clone pulls with git instead, whatever the channel.
Then it links any mod, layout, skill or phase profile that is new, removes links to ones that were deleted or renamed, makes the settings file if it is missing, and writes the dev profiles' subagents again on a clone (see [Setting up a machine: the profiles](profiles.md)).
It links no layout you left out with `install`, and shows no checklist of them (see [Setting up a machine: the layouts](layouts.md)).
It writes the launchd agent again when what it would write has changed, such as after a change to your `PATH`, and loads it again, as it loads one that was booted out.
Then it refreshes Herdr so it re-reads everything, when the app is open.
As `install` does, it leaves the mods and layouts waiting before Herdr has been opened, and links them with the app open or closed once it has.

## Checking a machine

`ocnus status` first says whether herdr-core, which runs each agent's terminal, is running.
It asks herdr-core alone, never the app, so the app being closed is in order:

| It says | When | Its exit code |
|---|---|---|
| `herdr-core running` | herdr-core answers. | not changed |
| `herdr-core not running; ocnus starts it when a task needs it` | herdr-core does not answer. | not changed |
| `problem`, that Herdr is not installed, with the line that installs it | `herdr-app` or `hc` is neither on your `PATH` nor in `~/.local/bin`. | non-zero |

- `herdr-core not running; ocnus starts it when a task needs it`: `task new` and `task start` start it.

Before herdr-core, under the paths it starts with, it gives this machine's name, or says that it has none yet and that running `ocnus install` in a terminal gives it one, which is in order until a card is handed over or `ocnus web` is run.
Then it lists each mod, layout, skill and phase profile and whether it is linked, and on a clone each dev profile's subagent and whether it is written.
Each layout you left out, and its picture, is `left out` instead, before Herdr has been opened too, which is in order.
Before Herdr has been opened, each mod and layout is `waiting`, which is in order too, and a line says to open Herdr once, then run `ocnus update`.
A settings file that is not valid settings is a problem it names.
After the spaces, under `Watch on the merges: ocnus-merges, in herdr-core`, it shows ocnus's watch on the merges (see [Tasks: ocnus's watch on the merges](../tasks/merge-watch.md)), from the files it leaves and the hand-offs, and the launchd agent that brings it back after a restart.
It never starts either one: it runs no terminal, starts no herdr-core and loads nothing into launchd.
A card waits when its latest hand-off is the `pr` step's question.

| It says | When | Its exit code |
|---|---|---|
| `watch`, `running`, how long ago its last pass began, and how many cards wait on their merge | herdr-core runs, and the watch began a pass in the last 3 minutes (`merges/.alive`). | not changed |
| `watch`, `not running`, and that no card waits on its merge | No card waits, so nothing needs it but the half-hourly catch-up, which the launchd agent starts it for. | not changed |
| `watch`, `not running`, and that no card waits on its merge besides those another machine holds, so nothing here needs it | Each card that waits is one another machine holds, as below. | not changed |
| `problem`, the card and its space, that another machine holds it in Linear, naming that machine, and the commands to go on, `ocnus task merged` among them | A card waits, and the watch left it alone in the last 3 minutes since another machine holds it in Linear and this machine never held it there (`merges/<space>/<card>.holder`). | non-zero |
| `problem`, that the watch is not running, or has not begun a pass for how long, with how many cards wait, and to run `ocnus update` | Cards wait, herdr-core runs, and the watch has not begun a pass in the last 3 minutes. | non-zero |
| `problem`, as above, saying that herdr-core is not running and to start it with `hc server start`, then run `ocnus update` | Cards wait, and herdr-core is not running. | non-zero |
| `problem`, that `gh` needs signing in, with `gh`'s words, and to run `gh auth login` | Cards wait, and the watch's last pass, in the last 3 minutes, found `gh` signed out or its token refused (`merges/.gh`). | non-zero |
| `note`, that the last pass could not ask GitHub, with `gh`'s words | Cards wait, and the watch's last pass, in the last 3 minutes, could not ask GitHub for another reason, such as the network. | not changed |
| `launchd`, `written`, and the launchd agent's file | `~/Library/LaunchAgents/com.johngaynor.ocnus.merges.plist` is what `install` and `update` would write, given the `PATH` it has: `status` may run with another `PATH` than `update` did. | not changed |
| `problem`, that the launchd agent is missing or out of date, and to run `ocnus update` | The file is not there, or differs in anything but its `PATH`, such as naming another `ocnus`. | non-zero |
| `note`, that `launchctl` is not on this machine | The machine has no launchd, so the watch comes back after a restart only when a command wakes it. | not changed |

- `problem`, that the watch is not running, or has not begun a pass for how long, with how many cards wait, and to run `ocnus update`: `update` wakes it.
- `problem`, as above, saying that herdr-core is not running and to start it with `hc server start`, then run `ocnus update`: An update never starts it.
  With Herdr not installed, it says to install it instead.
- `problem`, that another machine holds the card in Linear: Go on with the card as the line says, as by handing it over on that machine and picking it up here, or, once its pull requests have merged, record the merge here with `ocnus task merged <space> <card>`.
  The watch here leaves such a card alone on purpose (see [Tasks: ocnus's watch on the merges](../tasks/merge-watch.md)), so the lines for the watch count only the other cards, and say how many another machine holds besides, and `ocnus update` is no help for it.
- `note`, that the last pass could not ask GitHub, with `gh`'s words: It asks again each minute.

Then it checks your Linear key (see [Seeing a space's cards](../../herdr/guide/seeing-a-spaces-cards.md)), by asking Linear whose it is, and says where the key is set and one of these:

| It says | When | Its exit code |
|---|---|---|
| `works`, and whose the key is | Linear knows the key. | not changed |
| `note`, that no Linear key is saved | Neither the env file nor your environment holds one. | not changed |
| `problem`, that Linear rejected the key | Linear does not know the key, or `LINEAR_API_KEY` does not hold a key at all. | non-zero |
| `note`, that the key was not checked, and why | Linear is out of reach, something between this machine and Linear answered for it, or `curl` or `jq` is not installed. | not changed |

- `note`, that no Linear key is saved: `task ls` and the Cards panel need one, and so does `task start` unless it is given the card's type and title; save one with `ocnus linear key`.
  Nothing is asked of Linear.
- `problem`, that Linear rejected the key: Make a new key in Linear and save it with `ocnus linear key`.
- `note`, that the key was not checked, and why: It says nothing of the key, which may still work.
  Linear gets the 20 seconds every Linear command waits for it.

When the key works, a second line under it says whether the key can change cards.
It is asked by a change to a card that cannot exist, which changes nothing: Linear refuses it to a key without Write permission, and tells a key with it that there is no such card.
Nothing is asked about writing for any other key.

| It says | When | Its exit code |
|---|---|---|
| `writes`, that the key can change cards | Linear said there is no such card. | not changed |
| `problem`, that the key can read cards but not change them | Linear refused the change for want of Write permission. | non-zero |
| `note`, that this was not checked, and why | Linear went out of reach, something between this machine and Linear answered for it, or Linear's answer said neither. | not changed |

- `problem`, that the key can read cards but not change them: `task ls`, the Cards panel and `linear read` work, but `linear type`, `linear section`, `linear slices`, `linear block`, `linear move`, `linear new`, `linear edit`, `linear comment`, `linear relate` and `linear unrelate` fail, and the card skills fall back to the agent's own Linear tools.
  Make a key with Write permission in Linear and save it with `ocnus linear key`.
- `note`, that this was not checked, and why: It does not say the key cannot change cards.

The key itself is never shown.

Under the key, while ocnus keeps writes that Linear refused for its watch to make, a `kept` line says how many wait on this machine and when the watch makes the next, which is in order (see [Linear requests: writes Linear refuses](../linear-requests.md#writes-linear-refuses)).
With none waiting, it says nothing of them.

Last, it says which account the agents `task new` and `task build` start run on, and whether an Anthropic API key is saved (see [Setting up a machine: billing](billing.md)), under `Billing:` and the settings file's path:

| It says | When | Its exit code |
|---|---|---|
| `mode`, `subscription` or `api`, and what the agents run on | The settings file can be read. | not changed |
| `key`, that an Anthropic API key is saved, and in which file | One is saved in the env file. | not changed |
| `key`, that none is saved, and the subscription needs none | None is saved, and billing is on the subscription. | not changed |
| `problem`, that none is saved, so `task new` and `task build` stop before an agent starts | None is saved, and billing is on `api`. | non-zero |

- `mode`, `subscription` or `api`, and what the agents run on: From one that cannot, a problem of its own, nothing is said of billing.
- `problem`, that none is saved, so `task new` and `task build` stop before an agent starts: Save one with `ocnus billing key`, or go back with `ocnus billing subscription`.
  An `ANTHROPIC_API_KEY` you export is not a saved key.

The Anthropic key is never shown either, and is not checked with Anthropic.
