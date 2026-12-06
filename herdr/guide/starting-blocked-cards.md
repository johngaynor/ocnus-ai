# Starting blocked cards

The [settings file](agent-settings.md) also says whether the chain is on, as `"chain": true` or `false` beside `"profiles"`: whether ocnus's watch starts each card once the cards that block it are done (see [The chain](the-chain.md)).

```sh
ocnus chain [on|off|--json]
```

- **It is on until you turn it off.**
  With no `"chain"` in the file, or no file, it is on, and `install` and `update` never write one.
- **`chain` says whether it is on.**
  `--json` prints the same as one line for programs, with the file it is kept in: `{"file":"…/settings.json","chain":true}`.
- **`chain off` and `chain on` set it**, and leave the rest of the file as it is.
  Anything else is refused, saying what it takes, and the file is left as it was.
  With no file yet, either makes one that names every profile on the defaults.
  A `"chain"` that is not `true` or `false` makes the file not valid settings, which every command that reads the file says, and `ocnus status` too.
- **With it off, the watch starts no card.**
  After a merge, it asks Linear nothing about the cards the merge frees, and it runs no half-hourly catch-up.
  A card `task start` held waits in Todo until you start it, and `task start` says so as it holds one.
  `ocnus task ready <space>` still starts every ready card when you run it.
  Turned on again, the watch's next catch-up, once its last one is half an hour old, starts what became ready meanwhile.
- **The watch reads the setting at each merge and at each pass**, so a change holds from the next one.
- **In Herdr, the settings button shows it as Start blocked cards**, and turns it on or off with a click, through these commands (see [The settings button](mods/agent-settings.md#the-settings-button)).
- **In a worktree**, `./cli/ocnus chain`, alone or with `--json`, reads as the installed copy does; `on` and `off` are refused.
