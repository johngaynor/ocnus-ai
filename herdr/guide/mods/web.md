# The `web` mod

The Web section, right above Step counts, and as small as Usage: whether `ocnus web` is serving its page on this machine, at what address, and buttons to start it, stop it, open it and copy its link.
See [The Web section](#the-web-section).

## The Web section

On the `default` and `vibe` layouts, the Web section sits in the sidebar right above the Step counts section, in a block of 64px, as Usage has.
It shows whether the page that [`ocnus web`](../../../guide/tasks/the-web-page.md) serves to the devices on your tailnet is serving, so you can start it, stop it, open it and copy its address from Herdr, with no terminal kept open for it.

```sh
ocnus web status --json
ocnus web start
ocnus web stop
```

- **Its first line** says Web, then a dot and a word: a green dot and Serving while the page serves, and a dim dot and Off while it does not.
  While a start or a stop runs, the dot is yellow, and the word Starting… or Stopping….
- **While the page serves**, the line under it is the page's address on the tailnet, as `https://mac.example.ts.net/`, cut short when the sidebar is narrow, with the whole address in its tooltip.
  Under it are three buttons:
  - **Stop** runs `ocnus web stop`, which ends the page however it was started, in a terminal too.
  - **Open** opens the address in the Mac's default browser.
  - **Copy link** puts the address on the clipboard, and reads Copied for a moment.
- **While the page is off**, it shows Start, which runs `ocnus web start`: that serves the page in the background, with no terminal held, until `ocnus web stop` or the Mac restarts, and returns once it serves.
  With starting at login on, the page starts again by itself at the next login after a restart, as [Tasks: the web page at login](../../../guide/tasks/the-web-page-at-login.md) says, and the section shows it as it shows any page.
- **When a start or a stop fails**, as with Tailscale not running, a machine with no name or a serve already on port 443, the section shows what ocnus said, in red, with the button back to try again.
  The line shows the last line of it, which says why, and its tooltip the whole of it.
  It stays until the next click, or until the page serves or is off, as the failed command left it no more.
- **It is the machine's page, not a space's**, so the section reads no space, and is the same in every space and on the Dashboard.
- **It reads every 5 seconds** while the window can be seen, with `ocnus web status --json`, and at once after a click, so a page started or stopped anywhere, in a terminal too, shows within 5 seconds.
  It works nothing out itself: whether the page serves, and at what address, comes from the command, which prints `{"serving":true,"url":"https://…/","port":4317,"login":false}` or `{"serving":false,"url":null,"port":null,"login":false}`.
  When `ocnus` is not on Herdr's `PATH`, it runs the copy the mod is linked from.
- **An ocnus too old for it**, from before `ocnus web status`, gives a line saying to run `ocnus update`.
- **On the sidebar's rail**, when the sidebar is too narrow for the words, it shows the dot alone, with the words and the address in its tooltip.
