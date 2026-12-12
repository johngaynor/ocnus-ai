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
