# The breakdown approval

The [settings file](agent-settings.md) also says whether breakdown, the last step of the write-up phase, asks you to approve each card, as `"approval": {"breakdown": true}` or `false` beside `"profiles"`.
It is an object so that a later approval gets a key beside `breakdown`.

```sh
ocnus approval [--json | --breakdown on|off]
```

- **It is on until you turn it off.**
  With no `"approval"` in the file, or no file, or an `"approval"` that leaves `breakdown` out, it is on, and `install` and `update` never write one.
  With it on, breakdown asks you to approve the card and waits for your answer, as in [Writing the card up](writing-the-card-up/the-approval.md).
- **`approval` says whether it is on.**
  `--json` prints the same as one line for programs, with the file it is kept in: `{"file":"…/settings.json","approval":{"breakdown":true}}`.
- **`approval --breakdown off` and `approval --breakdown on` set it**, and leave the profiles, `"archive"` and `"tests"` as they are.
  Anything else is refused, saying what it takes, and the file is left as it was.
  With no file yet, either makes one that names every profile on the defaults.
  An `"approval"` that is not an object, that names an approval other than `breakdown`, or whose `breakdown` is not `true` or `false`, makes the file not valid settings, which `approval`, `profile`, `linear archive`, `tests`, `task new`, `task build` and `ocnus status` all say.
- **With it off, breakdown approves a card it has no doubt about.**
  `sdlc-breakdown` runs `ocnus approval --json` when it gets to the approval, so the setting as it is then is the one it goes by, not the one when the card was started.
  With it off, it writes the Breakdown, makes the sub-issues when the card is sliced, records its `done` hand-off as an approval, whose summary and `approved: setting` line say the setting gave it (see [Hand-offs](hand-offs/setting-approvals.md)), and runs `ocnus task start` itself, without asking.
  Recording it moves the card as your approval does.
  `task handoff` refuses that line while the approval is on, so a card the setting did not approve cannot be logged as one.
- **A doubt still waits for you.**
  With it off, breakdown still asks, and waits, when it has a doubt to raise: a card it cannot cut that is large, one with more than six slices, which looks like several cards, or a sub-issue that looks too big to stay one piece.
  The questions define and plan ask earlier in the write-up wait for you too.
  When breakdown cannot read the setting, such as when the file is not valid settings, it asks you, and says why.
- **In Herdr, the settings button shows it and turns it on or off** with a click, through these commands (see [The settings button](mods/agent-settings.md#the-settings-button)).
- **In a worktree**, `./cli/ocnus approval`, alone or with `--json`, reads as the installed copy does; `--breakdown on` and `--breakdown off` are refused.
