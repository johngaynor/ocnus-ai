# Setting up a machine: the chain

The [settings file](profiles.md) also says whether the chain is on, as `"chain": true` or `false`: whether ocnus's watch starts each card once the cards that block it are done, so that you do not come back to start it.
It is on until you turn it off: with no `"chain"` in the file, or no file, and `install` and `update` never write one.

```sh
ocnus chain        # say whether it is on (--json for programs)
ocnus chain off    # have the watch start no card
ocnus chain on     # have it start them again
```

With it on, the watch starts a card that `task start` held once its blockers are done: at the merge of the last one, or within about half an hour when the last one was closed some other way; see [Tasks: the chain](../tasks/the-chain.md).
With it off, the watch starts no card, and a held card waits in Todo until you start it, with `task start` or with `ocnus task ready <space>`, which starts every card of the space's teams that is ready.
`--json` prints it as one line, such as `{"file":"…/settings.json","chain":true}`.
`on` and `off` leave the rest of the file as it is, and anything else is refused, with the file left as it was; a `"chain"` that is not `true` or `false` makes the file not valid settings.
In Herdr, the settings button shows it as Start blocked cards, and switches it with a click.
