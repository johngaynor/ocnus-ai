# The `agent-settings` mod

The settings button, a cog at the right end of the tab bar, or of the banner strip on `vibe`, and the popup it opens: the model and effort of each phase profile and dev profile, then the breakdown approval, the chain, archiving, the tests setting, billing and stacking, each of which a click changes.
See [The settings button](#the-settings-button).

## The settings button

On the `default` layout, the tab bar is a row: Herdr's tabs, which take the room and drag the window as before, then the settings button at the right end.
On `vibe`, which has no tab bar, the same button is at the right end of the banner strip, at the top of the right column, beside the Ocnus banner (see [The `ocnus-banner` mod](ocnus-banner.md)), and opens the same popup.

- **The button is a cog.**
  Hover it to see that it opens ocnus's settings; a screen reader says the same.
- **A click opens a popup** with a row for each of the five profiles: its name, its model and its effort.
  Hover a name to see what starts on it.
- **A click on a model or an effort lists the choices**: claude's aliases, and the profile's own model when it is a full name, or the five efforts.
  Picking one runs `ocnus profile set`, then reads the profiles again, so the popup shows what the file now holds and `ocnus profile ls` agrees.
  The next `task new` or `task build` starts with it.
- **Below the profiles, a row for each of six settings**, each with its two values and the one it is set to marked: the breakdown approval, on or off ([The breakdown approval](../the-breakdown-approval.md)), Start blocked cards, which is the chain, on or off ([Starting blocked cards](../starting-blocked-cards.md)), archiving, on or off ([Archiving merged cards](../archiving-merged-cards.md)), test runs, share or queue ([Test runs one at a time](../test-runs-one-at-a-time.md)), billing, subscription or API key ([Billing](../billing.md)), and Stack slices, which is stacking, on or off ([Stacking slices](../../../guide/tasks/stacking-slices.md)).
  With nothing in the settings file, they show the defaults: the approval on, the chain on, archiving off, the test runs sharing, billing on the subscription and stacking off.
  Hover a name to see what it does.
- **A click on the value a setting is not set to sets it**, with `ocnus approval --breakdown on|off`, `ocnus chain on|off`, `ocnus linear archive on|off`, `ocnus tests share|queue`, `ocnus billing subscription|api` or `ocnus stack on|off`.
  Then the popup reads the profiles and the settings again, all at once, so it shows what the file now holds, and the command says the same.
  The rest of the file stays as it was.
- **What ocnus refuses shows in the popup**, in its words, such as a settings file that is not valid settings, and the file is left as it was.
  A message that several reads gave shows once.
  A setting ocnus could not read shows neither value, and cannot be clicked.
- **It works nothing out itself.**
  The profiles, their values and the choices come from `ocnus profile ls --json`, and a change is made with `ocnus profile set`.
  The six settings come from `ocnus approval --json`, `ocnus chain --json`, `ocnus linear archive --json`, `ocnus tests --json`, `ocnus billing --json` and `ocnus stack --json`, and are set with those commands.
  The mod reads no file, so the button and the command always agree.
  When `ocnus` is not on Herdr's `PATH`, it runs the copy the mod is linked from.
