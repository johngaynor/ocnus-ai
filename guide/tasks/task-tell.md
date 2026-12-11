# Tasks: `task tell`

`task tell` types your message into a card's agent's tab, as if you typed it there, and presses Enter.
The web page's view of a card sends it, so that you can tell a running agent something away from the Mac (see [Tasks: the web page](the-web-page.md)).

```sh
ocnus task tell <space> <card> <text>
```

- **It finds the card's agent as [`task screen`](task-screen.md) does**, in the tab of the phase the card is in: the tab named after the card until the work starts, then its task's tab.
- **It types the message as [`task answer`](task-answer.md) types your own words**, with `hc send`, line breaks and all, and without the terminal it runs in, so that the agent takes it as typed in its tab and not as a message from another terminal.
  It goes after `--`, so that a message that starts with `-`, such as one written as a list, is not taken for one of hc's options.
  Words after the card are joined into one message, and the spaces and line breaks around it are left out.
- **It types into an agent that is idle, done with its turn, working or stopped on an error.**
  Claude Code queues a message to a working agent, as it does one you type in its tab while it works.
  After an API error, such as a lost connection, Claude Code leaves the session at its prompt, so a message to an agent that hit an error starts a new turn, which is how the web page's Retry sends it `continue`.
  hc holds a message back for up to a minute while someone has a draft in the agent's prompt box, as it does an answer.
- **It types nothing, and exits non-zero saying why**, when:
  - the agent waits on a prompt or a dialog in its tab, which you answer first;
  - the agent is not running: no tab of the card's is open, as for a parked card, or its terminal holds its own shell alone;
  - Herdr is not running, so neither herdr-core nor the Herdr app lists the space's tabs, or hc is not installed;
  - its tab runs a program that reports no status, so what it is doing is not known;
  - a `task close` waits to put the card's session away;
  - another machine holds the card;
  - hc refuses the message, as it says;
  - the message is empty, or holds a control character other than a tab or a line break;
  - it runs inside an agent's session, since a message is yours alone to send.
- **It exits 0 once the agent's terminal took the message**, saying so.
  It does not wait for the agent to start on it.
- **It records each message the agent's terminal took**, with its text and when it was sent, and [`task log`](task-log.md) shows it at its time among the card's hand-offs.
  A message it typed nothing for is not recorded.
  When the store cannot be written, it says so in a note, and still exits 0, since the message was typed all the same.

ocnus's watch sends its retries to an agent that hit an API error waiting can fix the same way, and records each as a message from ocnus's watch, which `task log` shows as `sent to the agent by ocnus's watch, retry 1 of 3`, and `--json` gives as the message's `sender`, which is `null` for yours (see [Tasks: retrying an agent that hit an error](retries.md)).

A message can make the agent do anything it is allowed to, so the web page's server sends one only from the Mac's own Tailscale login, or from the Mac itself (see [Tasks: the web page](the-web-page.md)).

## In a worktree

A worktree's copy of ocnus refuses `task tell`, since it types into a tab on the real machine (see [Tasks: working on ocnus itself](working-on-ocnus.md)).
