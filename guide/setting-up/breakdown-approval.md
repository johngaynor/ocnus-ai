# Setting up a machine: the breakdown approval

The [settings file](profiles.md) also says whether breakdown, the last step of the write-up phase, asks you to approve each card, as `"approval": {"breakdown": true}` or `false` beside `"profiles"`.
It is an object, so that each approval has a key of its own: `rebuild`, beside `breakdown`, is the [rebuild approval](rebuild-approval.md).

```sh
ocnus approval                   # say whether it is on (--json for programs)
ocnus approval --breakdown off   # have breakdown approve a card it has no doubt about
ocnus approval --breakdown on    # have it ask you again
```

- **It is on until you turn it off.**
  With no `"approval"` in the file, or no file, or an `"approval"` that leaves `breakdown` out, it is on, and `install` and `update` never write one.
  With it on, breakdown asks you to approve the card and waits for your answer (see [Tasks: the approval](../tasks/approving.md)).
- **`approval` says whether it is on.**
  `--json` prints the same as one line for programs, with the file it is kept in and the rebuild approval after it: `{"file":"…/settings.json","approval":{"breakdown":true,"rebuild":true}}`.
- **`approval --breakdown off` and `approval --breakdown on` set it**, and leave the rest of the file as it is.
  Anything else is refused, saying what it takes, and the file is left as it was.
  With no file yet, either makes one that names every profile on the defaults.
  An `"approval"` that is not an object, that names an approval other than `breakdown` and `rebuild` (see [Setting up a machine: the rebuild approval](rebuild-approval.md)), or whose `breakdown` is not `true` or `false`, makes the file not valid settings, which each command that shows or sets a setting says, and so do `task new`, `task build` and `ocnus status`.
- **With it off, breakdown approves a card it has no doubt about.**
  `sdlc-breakdown` runs `ocnus approval --json` when it gets to the approval, so the setting as it is then is the one it goes by, not the one when the card was started, and a change reaches every card whose breakdown has not got there yet.
  With it off, it writes the Breakdown, makes the sub-issues when the card is sliced, records its `done` hand-off as an approval, whose summary and `approved: setting` line say the setting gave it (see [Hand-offs: the setting's approvals](../../herdr/guide/hand-offs/setting-approvals.md)), and runs `ocnus task start` itself, starting the card's build phase without asking.
  Recording it moves the card as your approval does.
  `task handoff` refuses that line while the approval is on, so a card the setting did not approve cannot be logged as one.
- **It is for breakdown alone.**
  The quick step, of a card started with `task new --quick` or of one with the `quick` label of the `Flow` group, asks you to approve the card whether it is on or off, since no setting approves a quick card (see [Tasks: quick cards](../tasks/quick-cards.md)).
- **A doubt still waits for you.**
  With it off, breakdown still asks, and waits, when it has a doubt to raise: a card it cannot cut that is large, one with more than six slices, which looks like several cards, a sub-issue that looks too big to stay one piece, or a card it cannot tell whether to record as a blocker of this one or as blocked by it.
  The questions define and plan ask earlier in the write-up wait for you too.
  When breakdown cannot read the setting, such as when the file is not valid settings, it asks you, and says why.
- **In Herdr, the settings button shows it and turns it on or off** with a click, through these commands (see [The settings button](../../herdr/guide/mods/agent-settings.md#the-settings-button)).
- **In a worktree**, `./cli/ocnus approval`, alone or with `--json`, reads as the installed copy does; `--breakdown on` and `--breakdown off` are refused.
