# Tasks: the web page

To see the questions that wait on you from your phone, or any other device on your tailnet, away from the Mac that runs Herdr, serve the web page from the Mac:

```sh
ocnus web
```

```
Serving the questions that wait on you at https://mac.example.ts.net/, for the devices on your tailnet, from 127.0.0.1:4317. Ctrl-C stops it.
```

Open that address on the phone.
The page lists the questions that wait on you in every space, the ones `ocnus task asks --all` lists (see [Tasks: `task asks`](task-asks.md)), in one list, most urgent first, as [the Needs you mod](../../herdr/guide/mods/needs-you.md) orders them: every question but the merges, oldest first, then the merges, oldest first.
Each shows its space, its card's ID and title, its kind, the step its agent is at, how long it has waited, its text, the summary its agent recorded with it, when there is one, and its options.
A space whose questions could not be listed shows what ocnus said for it.
The page reads the questions again every 5 seconds, and at once when it shows again, as when the phone is woken, so a question asked or answered anywhere shows within 10 seconds, with no reload.
It reads the cards' titles every minute.
For now it only shows them: answer a question in Herdr, or with [`task answer`](task-answer.md).

The address serves the page only while `ocnus web` runs, until you stop it with Ctrl-C.
It is not a service that starts with the Mac, so run it in a terminal you leave open, such as a tab of its own in Herdr.

## What it needs

- [Tailscale](https://tailscale.com/download) on the Mac, running and signed in, with MagicDNS and HTTPS turned on for the tailnet, and on each device that opens the page.
- Node 16 or later, which runs the page's server, as it runs ocnus's install.

When Tailscale is not installed, not running or not signed in, `ocnus web` says which, serves nothing and exits non-zero.
It finds Tailscale as `tailscale` on your `PATH`, or else as the macOS app's own command, `/Applications/Tailscale.app/Contents/MacOS/Tailscale`, or where `OCNUS_TAILSCALE_APP` says it is.
No other command needs Tailscale.

## Who can open it

The tailnet is the only gate: the page has no login of its own, so any device your tailnet lets reach the Mac can open it.

- **The Mac's local network cannot.**
  The page's server listens on 127.0.0.1 alone, so another machine on the Mac's network cannot open the page at the Mac's own address.
- **The tailnet can, through `tailscale serve`.**
  It puts the server at `https://<the Mac's name on the tailnet>/`, which only devices on the tailnet reach.
- **Another site cannot have the server run anything.**
  A site open in a browser on a device of the tailnet can send it requests, but each request the page makes for what it shows carries a header of its own, which another site's page cannot send, and the server answers no request without it and runs nothing for one.
  A request has to name the server, by the Mac's name on the tailnet or as 127.0.0.1 or localhost at its port, so a site whose own name is made to lead to 127.0.0.1 is refused too.

## In detail

- **`ocnus web [--port <port>]`** serves the page until Ctrl-C.

  ```sh
  ocnus web [--port <port>]
  ```

  - It checks first that Tailscale is running and signed in, with a name for the Mac on the tailnet, as `tailscale status --json` says, and that `node` is on your `PATH`, and serves nothing when one is not.
  - It starts the page's server, `web/server.mjs`, on 127.0.0.1 at the port: 4317 when none is given, and any free one for 0.
  - Once the server listens, it runs `tailscale serve --https=443 http://127.0.0.1:<port>` in the foreground, as its child, and prints the address.
    Tailscale keeps what a serve in the foreground serves for as long as it runs, and drops it once it ends.
  - Ctrl-C ends the serve, then the server, and says that the address serves the page no more, and so does the end of either of them, with what it said above.
    A serve already on port 443 of the Mac, or HTTPS not turned on for the tailnet, ends the serve with what Tailscale says of it.
  - A worktree's copy of ocnus refuses it, as it does every command that changes the machine (see [Tasks: working on ocnus itself](working-on-ocnus.md)).
- **The page's server, `web/server.mjs`, runs the ocnus that started it.**
  It uses Node's own modules alone, so it needs nothing installed.
  It is an `.mjs` file, so that every Node from 16 on loads it as a module, from a clone as from npm.

  | Path | What it answers |
  |---|---|
  | `/` | The page, from `web/page/`, which is all it serves of the files on the Mac |
  | `/api/asks` | What `ocnus task asks --all --json` prints, as it is |
  | `/api/cards` | What `ocnus task ls --all --json` prints, as it is, for the cards' titles |

  - `/api/`: Each request has to carry the header `X-Ocnus-Web: 1`, and the server sends no CORS headers, so a page of another site cannot send it.
    A request without it gets 403, and so does one whose `Host` names another server, and neither runs anything.
    When ocnus fails, the answer is 502, with what it said as `{"error": "<what it said>"}`.
    Requests that come while ocnus runs for a path share that run.
- **The page, in `web/page/`, is one column, for a phone first.**
  It reads at 390 pixels wide without zooming or scrolling sideways, and follows the device's light or dark mode.
  It has no build step and no framework: `view.js` makes the list's HTML from what ocnus prints, and `app.js` reads it from the server and draws it.
