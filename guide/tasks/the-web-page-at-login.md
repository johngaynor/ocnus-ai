# Tasks: the web page at login

Away from home, [the web page](the-web-page.md) is the way in to the Mac's agents, from a phone or a laptop that does not run ocnus.
A restart of the Mac, as after a power cut, ends the page, and `ocnus web start` alone does not bring it back.
To have the page start by itself at each login, turn starting at login on, once, on the Mac:

```sh
ocnus web login on
```

```
Serving the questions that wait on you at https://mac.example.ts.net/, for the devices on your tailnet, from 127.0.0.1:4317, in the background, with its output in /Users/you/.config/ocnus/web.log. ocnus web stop stops it.
The page starts at each login, with the output of each start in /Users/you/.config/ocnus/web-login.log. To turn that off, run: ocnus web login off
```

It starts the page now too, and prints its address, as `ocnus web start` does.
From then on, each time you log in to the Mac, the page starts by itself, and herdr-core with it, with no terminal and no Herdr app opened.

To turn it off again:

```sh
ocnus web login off
```

That leaves a page that serves now as it is, until `ocnus web stop`, and the page no longer starts at the next login.
`ocnus uninstall` turns it off too, as [Setting up a machine: uninstalling](../setting-up/uninstall.md) says.

## herdr-core at login

The start at login starts herdr-core first, when it is not running, with `hc server start`, as [`task new`](task-new.md) does.
herdr-core runs every card's tab, with the Herdr app's window open or not, and the start at login never opens the app.
So once the Mac is back after a restart, with no one at it:

- **Start and Resume on the page** open the card's tab in herdr-core.
- **ocnus's watch on the merges** is back within a minute for a card that waits on its merge, since its launchd agent starts the watch once herdr-core runs, and never starts herdr-core itself (see [Tasks: ocnus's watch on the merges](merge-watch.md)).

herdr-core needs no network, so it starts before anything else the start at login does.
When Herdr is not installed, or herdr-core does not start, the start says why in `web-login.log`, and starts the page all the same.
Start and Resume on the page then try to start herdr-core themselves, and the watch waits until it runs.

## What the Mac itself needs

ocnus starts the page at login, so the Mac has to start up and log you in by itself for the page to come back after a power cut.
ocnus changes neither of these macOS settings:

- **Starting up after a power failure.**
  On a Mac mini or another desktop Mac, turn on Start up automatically after a power failure, under Energy in System Settings.
- **Logging in by itself.**
  Turn on automatic login for your user, under Users & Groups in System Settings.
  FileVault prevents it: with FileVault on, the Mac waits at the login window after a restart until someone types the password, and the page does not start until then.

## When Tailscale has not connected yet

After a power cut, the router often comes back after the Mac, so Tailscale may not have connected by the time the Mac logs you in.
The start at login then waits for Tailscale, rather than giving up, and starts the page once Tailscale has connected, with no one at the Mac.
It reads Tailscale's state every 5 seconds, and waits whatever the state, for as long as it takes: with Tailscale's daemon not answering yet, `Starting`, `Stopped`, or signed out, until you sign in.
A page started meanwhile, as with `ocnus web start`, ends the wait, and the start at login starts no second page.
`ocnus web login off` ends the wait too, as it boots the launchd agent out.
`web-login.log` says when the wait began, each state Tailscale was in while it waited, and when it connected:

```
2026-12-11 07:02:14 -0500  ocnus web start --at-login: starting the page at login
Started herdr-core
2026-12-11 07:02:15 -0500  ocnus web start --at-login: waiting for Tailscale to connect, as /Applications/Tailscale.app/Contents/MacOS/Tailscale status --json gave no state
2026-12-11 07:02:44 -0500  ocnus web start --at-login: waiting for Tailscale to connect, as its state is Starting
2026-12-11 07:02:49 -0500  ocnus web start --at-login: Tailscale is connected, so starting the page
Serving the questions that wait on you at https://mac.example.ts.net/, for the devices on your tailnet, from 127.0.0.1:4317, in the background, with its output in /Users/you/.config/ocnus/web.log. ocnus web stop stops it.
2026-12-11 07:02:52 -0500  ocnus web start --at-login: ended, exit 0
```

What no wait fixes, such as no `node` on the `PATH` the launchd agent gives it, ends the start at once, saying why in `web-login.log`.

## Seeing it, and stopping the page

A page started at login is an ordinary page in the background, the one `ocnus web start` starts, so everything that handles that page handles it:

- **`ocnus web status`** says whether it is serving, and at what address, and on a second line whether the page starts at login:

  ```
  ocnus web is serving the page at https://mac.example.ts.net/, from 127.0.0.1:4317. To stop it, run: ocnus web stop
  The page starts at each login. To turn that off, run: ocnus web login off
  ```

  With `--json`, `"login"` says the same, as `true` or `false`.
- **The Web section in Herdr** shows it serving, with its address, as it shows any page (see [the Web section](../../herdr/guide/mods/web.md)).
- **`ocnus web stop`**, or Stop in the Web section, ends it.
  It stays off until the next login or the next `ocnus web start`: nothing starts it again in between.
  Starting at login stays on.

## What runs at login

- **`ocnus web login on`** runs the checks a wait cannot fix, then writes a launchd agent and loads it.

  ```sh
  ocnus web login on
  ```

  - It checks what `ocnus web start` checks but Tailscale's state: the name `ocnus install` gave the machine, `jq`, Tailscale installed, `node`, and `web/server.mjs`.
    When one is missing, it says what, turns nothing on and exits 1.
  - It refuses on a machine with no `launchctl`, which has no launchd to start the page.
  - It writes the launchd agent, `~/Library/LaunchAgents/com.johngaynor.ocnus.web.plist`, in one rename, so that launchd never reads half of it.
  - It boots out a copy loaded already, then loads the plist into your own domain, `gui/<uid>`, with `launchctl bootstrap`.
    When launchctl refuses it, it removes the plist, since launchd would load it at the next login all the same, says what launchctl said and exits 1.
  - launchd runs the agent at once, as it does at each login, and `web login on` waits for that run to end, up to 27 seconds, as `ocnus web start` waits for the page.
    It prints what the run said, and that the page starts at each login, and exits 0.
  - When the run waits for Tailscale to connect, `web login on` waits no longer: it says that the page waits for Tailscale, in which state Tailscale is, and that the page starts at each login, and exits 0, with the run left waiting.
  - When the run did not serve the page now, as with Tailscale's serve failing, the agent stays, so the page still starts at the next login: it prints what the run said, and exits 1.
  - Run again, it writes the agent anew and starts the page, or says that the page is serving already.
  - A worktree's copy of ocnus refuses it, as it does every command that changes the machine (see [Tasks: working on ocnus itself](working-on-ocnus.md)).
- **The launchd agent** runs `ocnus web start --at-login` once at each login.
  - launchd loads every plist in `~/Library/LaunchAgents` at login, and runs this one once it is loaded (`RunAtLoad`).
    It has no `KeepAlive` and no `StartInterval`, so launchd never runs it again until the next login, however the page ends.
  - It runs with the `PATH` of the shell that ran `ocnus web login on`, and with its `OCNUS_HOME` when that was set, since launchd's own `PATH` has no `node` or `tailscale`.
    Run `ocnus web login on` again after either changes.
  - Its output goes to `~/.config/ocnus/web-login.log`, which each start adds to.
  - With `AbandonProcessGroup`, launchd ends nothing the run started once the run exits.
  - It runs through `/bin/sh`, which checks that the `ocnus` it names is still there: once it is gone, as after `npm uninstall` alone, the agent removes its plist and boots itself out of launchd.
- **`ocnus web start --at-login`** is what launchd runs.
  It writes a dated line in `web-login.log`, such as `2026-12-11 07:02:14 -0500  ocnus web start --at-login: starting the page at login`, then starts herdr-core when it is not running, as [herdr-core at login](#herdr-core-at-login) says, then does what `ocnus web start` does, then writes a dated line with its exit code, such as `ocnus web start --at-login: ended, exit 0`, which `web login on` waits for.
  Before it starts the page, it waits for Tailscale to connect, as [When Tailscale has not connected yet](#when-tailscale-has-not-connected-yet) says, with a dated line as it begins to wait, which `web login on` reads too.
- **`ocnus web login off`** boots the agent out with `launchctl bootout` and removes its plist.

  ```sh
  ocnus web login off
  ```

  - It leaves a page that serves as it is, however it was started: the page leads a session of its own, apart from the run that started it.
  - It ends a run that waits for Tailscale, since booting the agent out ends the agent's run.
  - With nothing to turn off, it says so and exits 0.
  - When launchctl cannot boot the agent out, it says so: the agent has run already, and runs no more, and with its plist gone launchd does not load it at the next login.
  - A worktree's copy refuses it, as it does `ocnus web login on`.
