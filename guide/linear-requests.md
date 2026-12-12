# Linear requests

ocnus asks Linear with the one API key saved on the machine, which `ocnus linear key` saves.
Every command that reads or changes a card asks with it, and so does each view that runs those commands on a timer, such as the Herdr card list, the Dashboard and the web page, and ocnus's watch.
Linear allows a key 2500 requests an hour, and all of one Linear user's personal keys share them.
The agents' own Linear tools sign in to Linear apart from the key, and have a limit of their own.

## When Linear limits the key

Once the key has used up its requests, Linear refuses each request until its hour resets.
ocnus then says so, with the time the limit resets on this machine's clock, in place of Linear's own error:

```
ocnus: Linear's rate limit was reached, and it resets at 14:05.
```

The time comes from Linear's headers on the request it refused: when its requests reset, when no request remains, or when its complexity resets, when no complexity remains, or the seconds its `Retry-After` gives.
With none of them, ocnus waits a minute.
ocnus notes that time in `~/.config/ocnus/linear/limited`, and until then sends Linear nothing with the key, so that it does not spend its own refusals.
Each command that needs Linear says the same thing at once, before it asks, and the card list, the Dashboard and the web page show it for each space they could not list.
A command that needs nothing of Linear, such as `task log`, works as before.

## Once the limit resets

The first command after the reset asks Linear again, with no restart.
The card list, the Dashboard and the web page read the cards again on their next refresh.
ocnus's watch records the merges it sees on GitHub once the limit has reset, since the card's move to Done and its attachment in Linear would be held back during it.
Its look for ready cards, which a limit stopped, is due again at the reset, so it starts then the cards it could not start before (see [Tasks: ocnus's watch on the merges](tasks/merge-watch.md)).
It also makes then the writes that Linear refused while the limit held, as [Writes Linear refuses](#writes-linear-refuses) says.

## Writes Linear refuses

ocnus moves a card's status at a hand-off, at `task start` and when its watch records a merge, and goes on whatever Linear says, since the work they record is done by then.
It writes the card's attachment, which says which machine holds the card, and then the card's `Machine` label, at a hand-off, at `task start`, at `task pickup` and in its watch, and goes on whatever Linear says too.
So it does for the holds of a card's open sub-issues at its approval, and for the `Machine` label at `task pickup` and at `task handover`.
When Linear refuses such a write for its rate limit, or for an error that may pass, as when it is out of reach, answers with HTTP status 5xx or answers nothing, ocnus keeps the write on this machine, in the `linear_writes` table of its store, rather than only noting it.
No command waits for the limit to reset: the write is kept at once, and the command goes on.
Another error that may pass, such as one answer with HTTP status 503 or a request that timed out, often passes within seconds, so the command first tries the write again twice, about 1 and then about 3 seconds later, each wait with up to a second more at random.
When Linear makes the write then, nothing is kept, and the command says only what it says when Linear makes it at once.
When Linear refuses a retry too, for whatever reason, the write is kept, so that a retry never loses a write the first refusal would have kept.
The flags of the hand-off's row, or the start's, say so in place of the card that was not moved, or of the note that the attachment or the label was not written, with why and when ocnus's watch makes it:

```
ABC-122's move (merged) is kept: Linear's rate limit was reached; ocnus's watch makes it at 14:05
ABC-122's hold (sync) is kept: Linear answered with an error: Service unavailable; ocnus's watch makes it at 14:01
```

A kept write is one of four kinds.
A move is of the card's status, to where the brackets say.
A hold is of the card's attachment and then its `Machine` label, `new` for one that begins a run of the card, as `task start` writes it, and `sync` for any other.
`subs` is the holds of the card's open sub-issues at its approval.
A label is the card's `Machine` label, `on` to put this machine's on and `off` to take every one off.

ocnus's watch makes each kept write once it is due, in the order they were kept, with no one running anything, and runs on while one is kept, even when no card waits on its merge.
A write refused for the rate limit is due at the limit's reset.
One refused for another error that may pass is due a minute on, and each time Linear refuses it again, it is due again after 5, 15 and 60 minutes, then every hour.
The kept writes outlive the command that kept them and a restart of the watch.
A hold or a label kept for a card replaces any of the same kind kept for it before, which is never made, since the later one says what Linear should hold now.
So does a hold or a label that Linear takes at once.
Any write that leaves a card's `Machine` label as it should be, a hold's, the approval's for a sub-issue, a pickup's for a sub-issue it released or a label's, made at once or by the watch, also replaces a label kept for that card before it, even when it found the label as it wanted it, which the card's history shows no change for.
Before the watch makes a move, it reads the card's history in Linear: when the card's status has changed there since the move was kept, as when you moved the card, the move is dropped, not made, and the row's flags name it after `dropped:`.
Before it makes a label, it reads the history the same way, and a label of the `Machine` group added to the card or taken off it since then drops the label.
A hold, or `subs`, is made by the step that would have written it, which reads the attachments first: when another machine has taken the card's hold since, or holds or released each open sub-issue by then, it writes nothing, and the row's flags name it after `dropped:`.
A change that a kept move of the same card made before a move is ocnus's own, and drops nothing, and so is one that a kept label or hold made before a label.
A write of another kind made before it, such as the merge's hold before its move, or `subs` before the approval's move, changes nothing that it reads, so a change you made before that write still drops it.
A write that Linear refuses for good, such as for a card it does not have, is never kept, and one kept is not tried again once Linear refuses it so, or once Linear lacks the `Machine` group or this machine's label in it: the row's flags name it, and why, after `failed:`.
`ocnus linear move`, which you or an agent run, keeps nothing: it fails in front of whoever ran it.

`ocnus task log <space> <card>` shows each of the card's kept writes among its rows, on lines of its own, as `linear` (see [Tasks: `task log`](tasks/task-log.md)).
The first, at when the write was kept, follows the row it was kept for, and says why Linear last refused it and when ocnus's watch makes it: when it is next due, or was last due once it has ended.
Once the write has ended, a second line, at that time, says it was `written:`, or why it was `dropped:` or `failed:`, as the row's flags do:

```
2026-12-11T13:58:02Z  linear     kept: ABC-122's move (merged), Linear's rate limit was reached; ocnus's watch makes it at 14:05
2026-12-11T14:05:31Z  linear     written: ABC-122's move (merged)
```

While a write of the card is still kept, a line after what the card has used in all names each one still to be written, and when ocnus's watch makes the next, which is the rate limit's reset when that comes later, before the `now:` line on what the card's agent is doing, which still ends the log when there is one:

```
    waiting for Linear: ABC-122's move (merged); ocnus's watch makes it at 14:05
```

`ocnus status` says under the Linear key how many writes wait on this machine, in every space, and when ocnus's watch makes the next, the same way, which is in order (see [Setting up a machine](setting-up/install.md#checking-a-machine)):

```
  kept       2 writes wait for Linear on this machine; ocnus's watch makes the next at 14:05
```

With none waiting, it says nothing of them.

## Sharing the answers

The card list, the Dashboard, Needs you, the Shipped section and the web page each ask Linear the same questions on their own timers.
So ocnus keeps Linear's answers to the questions they repeat on the machine for a short time, in `~/.config/ocnus/linear/cache`, and every command that asks the same question meanwhile gets the same answer, with no request of its own.
Those questions are `task ls`'s, for the open cards, their sub-issues and their blockers, and the Shipped section's, for the titles of the day's cards.
An answer is served for 40 seconds after its question was sent, or for as many seconds as `OCNUS_LINEAR_CACHE` says, and `0` asks Linear every time (see [ocnus's variables](../herdr/guide/ocnuss-variables.md)).
While one command asks a question, another that asks the same waits for its answer, up to the 20 seconds ocnus waits for Linear, so `task ls --all` asks once for a team that two spaces share.

A change made in Linear itself shows in the views within two minutes: the 40 seconds an answer is served, the views' longest refresh, which is a minute, and the 20 seconds a command may wait on another's answer.
A change ocnus makes shows on the views' next refresh, since every change ocnus sends Linear empties the cache, before it is sent and once Linear has answered, and an answer to a question sent before the change is not kept.
`linear read`, and the read-back `linear section` checks a write with, never use the cache, so they always show the card as Linear has it now.
A worktree's copy of ocnus asks Linear every time, and leaves the cache as it is.

## Counting the requests

ocnus notes each request it sends Linear with the key in `~/.config/ocnus/linear/requests`: when, who sent it, the command, Linear's HTTP status, and how many requests Linear's headers said were left and when they reset.
A request ocnus does not send, since Linear's rate limit holds it, or since the cache has its answer, is not noted.
A worktree's copy of ocnus notes the requests of the commands it may run too, since they spend the same key's requests.
`ocnus linear usage` adds up the last hour of it, by caller and by command, each with the most first:

```
42 Linear requests in the last hour, with the saved key.

By caller:
      20  agent:ABC-122
      12  watch
      10  other

By command:
      30  linear read
      12  task merges

Linear said 2458 were left at the last request, until 15:05.
```

It ends by saying when Linear's rate limit holds ocnus until, while it does.
`ocnus linear usage --json` gives the same for programs: `total`, `callers` and `commands`, `remaining` and `resets`, and `limited_until`, each time in seconds since the epoch, or `null` when it is not known.
It reads the file alone, asks Linear nothing and changes nothing, so a worktree's copy of ocnus may run it.

The caller is `OCNUS_CALLER`, which ocnus sets for each one it starts, and the Herdr mods and the web page set as they run ocnus, so that every command it runs is counted under it:

- `agent:` and its card, for a card's agent, which `task new`, `task build`, `task resume` and `task restart` start.
- `chat:` and its kind, `brainstorm`, `orchestrate` or `admin`, for a chat.
- `watch`, for ocnus's watch on the merges and the commands it runs; an agent the watch starts is counted under its own card.
- `cards`, `card-list`, `needs-you` and `digest`, for the Herdr mod of that name, which names itself as it runs ocnus.
- `dashboard`, for a Herdr mod's read of every space's cards, `task ls --all`, which the Dashboard shows.
- `web`, for the web page: each command its server runs on this machine, which for a page that shows another machine's work is that machine's server's to count.
- `other`, for anything else, such as a command you run yourself.

The command is the first two words of the ocnus command line, such as `linear read` or `task ls`, or the first alone when the second is a flag.
Once the file passes 5000 lines, ocnus trims it to the last day, and to its newest 3000 lines, which always hold the last hour, since Linear allows the key 2500 requests an hour.
