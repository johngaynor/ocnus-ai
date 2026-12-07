# Keeping a machine up to date

```sh
ocnus update
```

This reinstalls ocnus through npm, from the update channel: the latest release on `release`, the default, or the latest merge build on `next`, which `ocnus update --next` installs for one run too (see [Setting up a machine: the update channel](../../guide/setting-up/channel.md)).
A clone pulls with git instead, whatever the channel.
Then it links any mod, layout, skill or phase profile that is new, removes links to ones that were deleted or renamed, makes the settings file if it is missing, writes the dev profiles' subagents again on a clone (see [Setting up a machine: the profiles](../../guide/setting-up/profiles.md)), writes and loads again the launchd agent that wakes ocnus's watch on the merges when it has changed (see [Tasks: ocnus's watch on the merges](../../guide/tasks/merge-watch.md)), and refreshes Herdr so it re-reads everything, when the app is open.
As `install` does, it leaves the mods and layouts waiting before Herdr has been opened, and links them with the app open or closed once it has.

- **Check a machine:** `ocnus status` first says whether herdr-core, which runs each agent's terminal, is running.
  It asks herdr-core alone, never the app, so the app being closed is in order:

  | It says | When | Its exit code |
  |---|---|---|
  | `herdr-core running` | herdr-core answers. | not changed |
  | `herdr-core not running; ocnus starts it when a task needs it` | herdr-core does not answer. | not changed |
  | `problem`, that Herdr is not installed, with the line that installs it | `herdr-app` or `hc` is neither on your `PATH` nor in `~/.local/bin`. | non-zero |

  - `herdr-core not running; ocnus starts it when a task needs it`: `task new` and `task start` start it.

  Then it lists each mod, layout, skill and phase profile and whether it is linked, and on a clone each dev profile's subagent and whether it is written.
  Before Herdr has been opened, each mod and layout is `waiting`, which is in order too, and a line says to open Herdr once, then run `ocnus update`.
  A settings file that is not valid settings is a problem it names.
  After the spaces, under `Watch on the merges: ocnus-merges, in herdr-core`, it shows ocnus's watch on the merges (see [Tasks: ocnus's watch on the merges](../../guide/tasks/merge-watch.md)), from the files it leaves and the hand-offs, and the launchd agent that brings it back after a restart.
  It never starts either one: it runs no terminal, starts no herdr-core and loads nothing into launchd.
  A card waits when its latest hand-off is the `pr` step's question.

  | It says | When | Its exit code |
  |---|---|---|
  | `watch`, `running`, how long ago its last pass began, and how many cards wait on their merge | herdr-core runs, and the watch began a pass in the last 3 minutes (`merges/.alive`). | not changed |
  | `watch`, `not running`, and that no card waits on its merge | No card waits, so nothing needs it but the half-hourly catch-up, which the launchd agent starts it for. | not changed |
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
  - `note`, that the last pass could not ask GitHub, with `gh`'s words: It asks again each minute.

  Then it checks your Linear key (see [Seeing a space's cards](seeing-a-spaces-cards.md)), by asking Linear whose it is, and says where the key is set and one of these:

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

  - `problem`, that the key can read cards but not change them: `task ls`, the Cards panel and `linear read` work, but `linear type`, `linear section`, `linear slices`, `linear block`, `linear move`, `linear new` and `linear edit` fail, and the card skills fall back to the agent's own Linear tools.
    Make a key with Write permission in Linear and save it with `ocnus linear key`.
  - `note`, that this was not checked, and why: It does not say the key cannot change cards.

  The key itself is never shown.

  Last, it says which account the agents `task new` and `task build` start run on, and whether an Anthropic API key is saved (see [Setting up a machine: billing](../../guide/setting-up/billing.md)), under `Billing:` and the settings file's path:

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
- **Remove one from a machine:** delete its link in `~/.config/herdr-app/mods` or `layouts`.
  The next `ocnus update` will link it again, so remove it from the repo to drop it everywhere.
- **A folder left behind on a clone:** a mod is linked only while its folder has a `mod.json`, and a skill only while its folder has a `SKILL.md`; a folder without one is not linked, and `ocnus status` does not list it.
  When a mod is renamed or removed upstream, `git pull` can leave its folder behind, holding only the `jsconfig.json` and `gpui-kit.d.ts` that `herdr-app check` writes and git ignores.
  `ocnus update` removes that mod's link and says so, and leaves the folder, which you can delete by hand.
  A machine installed through npm never has one, since npm replaces the whole package.
- **Herdr updates itself:** it replaces its own shipped mods and layouts on every start and leaves ours alone, because ours have different names.
  That is why the Ocnus spaces panel is the `ocnus-spaces` mod: `spaces` is Herdr's own, a real folder in `~/.config/herdr-app/mods`, which `ocnus update` leaves as it is.
- **Something broke the window:** `ctrl-alt-shift-escape` always returns Herdr to its own `main` layout.
