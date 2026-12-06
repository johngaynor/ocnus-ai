# Setting up a machine: the breakdown approval

The [settings file](profiles.md) also says whether breakdown, the last step of the write-up phase, asks you to approve each card, as `"approval": {"breakdown": true}` or `false`.
It is on until you turn it off: with no `"approval"` in the file, or no file, and `install` and `update` never write one.

```sh
ocnus approval                   # say whether it is on (--json for programs)
ocnus approval --breakdown off   # have breakdown approve a card it has no doubt about
ocnus approval --breakdown on    # have it ask you again
```

With it on, breakdown asks you to approve the card and waits for your answer.
With it off, it approves a card it has no doubt about by itself and starts its build phase, without asking; see [Tasks: the approval](../tasks/approving.md).
It is for breakdown alone: the quick step, of a card started with `task new --quick` or of one define hands on to it because it looks small enough, asks you to approve the card whether it is on or off, since no setting approves a quick card (see [Tasks: quick cards](../tasks/quick-cards.md)).
It reads the setting when it gets to the approval, so a change reaches every card whose breakdown has not got there yet.
`--json` prints it as one line, such as `{"file":"…/settings.json","approval":{"breakdown":true}}`.
`--breakdown on` and `--breakdown off` leave the rest of the file as it is, and anything else is refused, saying what it takes, with the file left as it was.
An `"approval"` that is not an object, that names an approval other than `breakdown`, or whose `breakdown` is not `true` or `false`, makes the file not valid settings.
When breakdown cannot read the setting, it asks you, and says why.
