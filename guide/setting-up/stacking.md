# Setting up a machine: stacking

The [settings file](profiles.md) also says whether stacking is on, as `"stack": true` or `false`: whether a slice starts on the slice below it before that slice has merged.
It is off until you turn it on: with no `"stack"` in the file, or no file, and `install` and `update` never write one.

```sh
ocnus stack        # say whether it is on (--json for programs)
ocnus stack on     # start a slice once the slice below has passed its review step
ocnus stack off    # have a slice wait for the slice below to merge again
```

With it off, a slice waits for the slice below it to merge, as a card waits for every card that blocks it.
With it on, ocnus's watch starts a slice once the slice below has passed its review step, on that slice's branch, puts its pull request in a stack on GitHub with the one below where the repo lets it, and has it moved into the default branch once the one below has merged; see [Tasks: stacking slices](../tasks/stacking-slices.md).
With the forge on GitLab, which makes no stacks of merge requests that ocnus can link, its merge request goes into the slice below's branch, and ocnus's watch moves it into the default branch once the one below has merged.
`--json` prints it as one line, such as `{"file":"…/settings.json","stack":false}`.
`on` and `off` leave the rest of the file as it is, and anything else is refused, with the file left as it was; a `"stack"` that is not `true` or `false` makes the file not valid settings.
In Herdr, the settings button shows it as Stack slices, and switches it with a click.
