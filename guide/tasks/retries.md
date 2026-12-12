# Tasks: retrying an agent that hit an error

When a card's agent hits an API error that clears up by itself, such as an overloaded API or a rate limit, ocnus's watch gets it going again by typing `continue` into its tab, so that you don't have to go there.
Claude Code reports `error` to Herdr when a turn ends on an API error, after its own retries have run out, and leaves the session at its prompt, so `continue` typed there starts a new turn.

## Which errors

Herdr says only that the agent hit an error, so the [turn hooks](turn-ends.md) keep which one it was: Claude Code's `StopFailure` hook writes the error's type beside the card's turn file, in `<card>.<phase>.error`.
The watch retries the errors that waiting can fix:

- **`server_error`**, a server error, and **`overloaded`**, an overloaded API, which Claude Code may report as a server error too.
- **`rate_limit`**, a rate limit.
- **`max_output_tokens`**, the output limit.
- **`unknown`**, an error Claude Code does not name, and one whose type the hook could not read.

It never retries any other, such as a failed sign-in, `authentication_failed`, billing, `billing_error`, an account on hold, `account_on_hold`, or a bad request, `invalid_request`, nor a type Claude Code adds later.

## What the card shows

- **While a retry is to come**, the card is not Stuck: [`task log`](task-log.md) says the agent hit an error, which error, which retry is next out of 3 and when it is due, as `agent hit an error: a server error, retry 2 of 3 in 4m 00s`, or `due now` once it is due, and its `--json` agent has the state `retrying`.
  The card list shows it as Retrying, in Working's colour, with that line under its title, and keeps its Close, since its agent's turn has ended.
- **Once the 3 retries have been made** and the agent hits such an error again, the card is Stuck, and `task log` says `agent hit an error: a server error, retried 3 times`.
- **An error that is never retried** makes the card Stuck at once, and `task log` names it, as `agent hit an error: billing`.

## When

- **The first retry goes about a minute after the error**, the second about 5 minutes after the next error, and the third about 15 minutes after the one after that: 3 retries in all.
- **Each wait is counted from the agent's latest error**, and each retry goes within a minute of its time.
- **The count starts afresh** once the agent ends a turn without an error, which removes the `.error` file and the count, or records a hand-off after the last retry.
- **It holds on any step, in the write-up phase or the build phase**, with the Herdr app open or closed, while herdr-core runs.
- **The watch runs while a retry is left**, though no card waits on its merge: the launchd agent's wake, every minute, starts it for one, and it sleeps only until the next retry when that comes sooner than its minute (see [Tasks: ocnus's watch on the merges](merge-watch.md)).

The count is kept beside the turn file too, in `<card>.<phase>.retries`, as the number of retries made and the time of the last.

## Turning them off

The retries are on in every space until you turn them off there:

```sh
ocnus space retry my-space off
ocnus space retry my-space on
ocnus space retry my-space
```

- **`off` writes the space's `retry` file**, holding `off`, and `on` removes it.
  With no word after the name, it says whether they are on, and how to turn them the other way, and `--json` says it as one line for programs.
- **With them off, the watch retries no agent of the space's cards**, whatever the error, and does not run on for one.
  An agent that hits an error there stays at its prompt, and its card shows as Stuck with "agent hit an error" at once, as it did before the retries.
- **The file is yours to edit too:** `off` on its first line, with any blanks around it, turns them off, and anything else, or no file, leaves them on.

## What it types, and when it types nothing

The retry goes as [`task tell`](task-tell.md) sends your message, as if typed in the agent's tab, and `task log` shows it at its time among the card's hand-offs, as `sent to the agent by ocnus's watch, retry 1 of 3`.
It types nothing when:

- the card's space has its retries off;
- the agent has left the error since, as once you typed in its tab, or its turn file says anything but the turn that ended on the error;
- hc says the agent in the card's tab is doing anything else, or stopped on an error in another terminal than the one the error was written from;
- the error was written in the other phase's turn file than the phase the card is in;
- a `task close` waits to put the card's session away;
- another machine holds the card.

An error whose agent has left it, whose tab has closed, whose card another machine holds or whose space has gone is dropped, so that the watch does not run on for it.
One whose agent cannot be told about now, as while hc cannot answer for it or a close waits for it, is tried again at the next pass.
hc holds a retry back for up to a minute while someone has a draft in the agent's prompt box, as it does your message.
