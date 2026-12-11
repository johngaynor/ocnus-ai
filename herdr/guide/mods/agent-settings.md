# The `agent-settings` mod

The settings button, a cog at the right end of the tab bar, or of the banner strip on `vibe`, and the popup it opens: the model and effort of each phase profile and dev profile, then the breakdown approval, the rebuild approval, the chain, archiving, the tests setting, billing, stacking, host recording and the update channel, then auto merge in each space, each of which a click changes.
On `vibe`, where it has room, the banner strip shows the profiles too, and where it has more, a chip for each setting and one for auto merge, each a click from a change.
See [The settings button](#the-settings-button) and [The strip on `vibe`](#the-strip-on-vibe).

## The settings button

On the `default` layout, the tab bar is a row: Herdr's tabs, which take the room and drag the window as before, then the settings button at the right end.
On `vibe`, which has no tab bar, the same button is at the right end of the banner strip, at the top of the right column, right of the Ocnus banner (see [The `ocnus-banner` mod](ocnus-banner.md)).
Where the strip has room for the profiles, it opens the popup with the nine settings and the Auto merge rows alone, and otherwise the same popup (see [The strip on `vibe`](#the-strip-on-vibe)).
Where it has room for the chips too, the strip has no cog, since every setting is in it.

- **The button is a cog.**
  Hover it to see that it opens ocnus's settings; a screen reader says the same.
- **A click opens a popup** with a row for each of the four profiles: its name, its model and its effort.
  Hover a name to see what starts on it.
  A researched card runs on `write-up` from its research step on, so research has no row of its own.
- **A click on a model or an effort lists the choices**: claude's aliases, and the profile's own model when it is a full name, or the five efforts.
  Picking one runs `ocnus profile set`, then reads the profiles again, so the popup shows what the file now holds and `ocnus profile ls` agrees.
  The next `task new` or `task build` starts with it.
- **Below the profiles, a row for each of nine settings**, each with its two values and the one it is set to marked: the breakdown approval, on or off ([Setting up a machine: the breakdown approval](../../../guide/setting-up/breakdown-approval.md)), the rebuild approval, on or off ([Setting up a machine: the rebuild approval](../../../guide/setting-up/rebuild-approval.md)), Start blocked cards, which is the chain, on or off ([Setting up a machine: the chain](../../../guide/setting-up/chain.md)), archiving, on or off ([Setting up a machine: archiving](../../../guide/setting-up/archiving.md)), test runs, share or queue ([Setting up a machine: test runs](../../../guide/setting-up/test-runs.md)), billing, subscription or API key ([Setting up a machine: billing](../../../guide/setting-up/billing.md)), Stack slices, which is stacking, on or off ([Stacking slices](../../../guide/tasks/stacking-slices.md)), Host recording, on or off ([Recording the host: on and off](../../../guide/recording-the-host/on-and-off.md)), and Update channel, which is what `ocnus update` installs on a machine installed through npm, release or next ([Setting up a machine: the update channel](../../../guide/setting-up/channel.md)).
  With nothing in the settings file, they show the defaults: both approvals on, the chain on, archiving off, the test runs sharing, billing on the subscription, stacking off and the channel on release.
  Host recording is not in the settings file: it is off until it is turned on, and on while `~/.config/ocnus/host` is there.
  Hover a name to see what it does.
  The Rebuild approval's hint says that the review step asks you before it sends the work back to the build step a second and a third time, and that with it off, the step sends the work back without asking, but still asks you before a fourth time.
  Host recording's hint says that turning it off deletes every reading, since `ocnus host off` does: one click on off turns it off, with nothing to confirm.
- **A click on the value a setting is not set to sets it**, with `ocnus approval --breakdown on|off`, `ocnus approval --rebuild on|off`, `ocnus chain on|off`, `ocnus linear archive on|off`, `ocnus tests share|queue`, `ocnus billing subscription|api`, `ocnus stack on|off`, `ocnus host on|off` or `ocnus channel release|next`.
  Then the popup reads the profiles and the settings again, all at once, so it shows what the file now holds, and the command says the same.
  The rest of the file stays as it was.
  The popup waits up to 30 seconds for `ocnus host on|off`, and 10 for every other command, since `host off` may wait up to 10 seconds for a running recorder to stop.
- **After them, an Auto merge row for each space that `ocnus space ls` lists**, named by its space, as `Auto merge · my-space`, with on and off and the one it is set to marked ([Tasks: auto merge](../../../guide/tasks/auto-merge.md)).
  Auto merge is set for each space, where the nine settings are for the whole machine.
  Hover a row's name to see what auto merge does in that space.
  A click on the value it is not set to runs `ocnus space automerge <space> on|off`, then the popup reads everything again, so the row and `ocnus space automerge <space>` agree, and the other spaces are left as they were.
  With no space, there is no Auto merge row, and the popup is as it was before the spaces.
- **The popup is tall enough for every row**, with room for the rows of as many spaces as the last read listed, up to six.
  With more than six spaces, its rows scroll, so each space's row can be reached, and the line of error scrolls with them.
  A popup's height is set as it opens, so it is sized from the last read of any copy of the mod, and has room for one space's row before any copy has listed the spaces, as the first time it opens on `default`.
- **What ocnus refuses shows in the popup**, in its words, such as a settings file that is not valid settings, or `host on` on a machine that is not a Mac, and the setting is left as it was.
  A message that several reads gave shows once.
  A setting ocnus could not read shows neither value, and cannot be clicked, and so does a space whose auto merge ocnus could not read.
  When ocnus cannot list the spaces, what it said shows there too, and there is no Auto merge row.
- **It works nothing out itself.**
  The profiles, their values and the choices come from `ocnus profile ls --json`, and a change is made with `ocnus profile set`.
  The nine settings come from `ocnus approval --json`, which gives both approvals, `ocnus chain --json`, `ocnus linear archive --json`, `ocnus tests --json`, `ocnus billing --json`, `ocnus stack --json`, `ocnus host --json` and `ocnus channel --json`, and are set with those commands.
  The spaces come from `ocnus space ls --json`, and each one's auto merge from `ocnus space automerge <space> --json`, which is set with `ocnus space automerge <space> on|off`.
  The mod reads no file, so the button and the command always agree.
  When `ocnus` is not on Herdr's `PATH`, it runs the copy the mod is linked from.

## The strip on `vibe`

On `vibe`, the mod is the banner strip right of the Ocnus banner: the layout gives it `"props": { "strip": true }`, and it takes the room the banner's 190px leave.
`default` and `showcase` give it no prop, so there it is the settings button alone.

- **Where the right column is 517px wide or more, the strip shows a row for each of the four profiles**, beside the banner and before the cog.
  That is the banner's 190px and the strip's 327px: the line after the banner, the rows, and the cog at the right end.
  A row is 20px tall, with 2px between two rows: the profile's name, then its model and its effort, each in a box with a ▾.
  Hover a name to see what starts on it, as in the popup.
- **A click on a model or an effort lists its choices**, in a popup at the pointer: the same choices as in the popup, with the one it is set to marked.
  Picking one runs `ocnus profile set` and closes the popup, and the strip reads the profiles again, so the row and `ocnus profile ls` agree.
  What ocnus refuses shows in that popup, in its words, with the choices still there to pick another.
- **There, the cog opens the popup with the nine settings and the Auto merge rows alone**, since the profiles are in the strip.
- **Where the right column is 754px wide or more, the strip shows a chip for each of the nine settings after the rows, then the Auto merge chip, named Merge, and no cog**, since every value the popup holds is in the strip.
  That is the banner's 190px and the strip's 564px: the rows as above, a second line, the chips, and 10px at the right end.
  The chips are 88px wide and 24px tall, with 4px between two of them, in 3 columns and 4 rows: Breakdown, which is the breakdown approval, Rebuild, which is the rebuild approval, and Chain, then Archiving, Tests and Billing, then Stacking, Host, which is host recording, and Channel, which is the update channel, then Merge, which is auto merge.
  The grid is 108px tall, so it fits the strip's 121px, and each chip's name shows whole beside its value.
  Each shows its setting's short name and the value it is set to, with `sub` and `API` for billing's and `rel` for the channel's release, and hover shows what the setting does, as in the popup.
- **A click on a chip sets its setting to its other value**, with the same command as the popup, then reads every setting again, so the chip and the command agree.
  Host's hover says that turning it off deletes every reading, and, as in the popup, one click on it while it is on turns it off, with nothing to confirm.
  What ocnus refuses shows in a notification, in its words, since the strip has no room for the popup's line of error.
  A setting ocnus could not read shows "—", dimmed, and cannot be clicked.
- **The Auto merge chip shows auto merge in the spaces that `ocnus space ls` lists.**
  It is named Merge, since "Auto merge" does not fit beside its value, and hover shows what it is.
  With one space, it shows on or off, and a click sets it to the other, as the Stacking chip does, with `ocnus space automerge <space> on|off`.
  With several, it shows how many spaces have it on, of how many, as `1/3`, and a click opens a popup at the pointer with an Auto merge row for each space, as in the popup the cog opens, which sets it in that space.
  Once a change is made there, the chip shows the new count within a second.
  With no space, there is no Auto merge chip, and its place is empty.
  When ocnus cannot list the spaces, or read a space's auto merge, the chip shows "—", dimmed.
  With one space, or no list, it then cannot be clicked, and with several it still opens the popup, where the other spaces can be set and what ocnus said shows.
  What ocnus refuses from the chip shows in a notification, as for the other chips.
- **Where the right column is narrower than 517px, the strip shows the banner and the cog**, and the cog opens the whole popup.
  Resizing the window or dragging the columns switches between the three as it goes, and nothing in the strip clips or overlaps.
  Which one shows is worked out in `fit.js`, from the strip's width and the widths it draws, which the tests run with node.
- **The strip shows what ocnus says now.**
  It reads the profiles with `ocnus profile ls --json`, the settings with their commands, and the spaces and each one's auto merge, when it starts, again within a second of a change made from any of the mod's popups, and every 30 seconds while the window can be seen, so a change made with `ocnus profile set`, a setting's command or `ocnus space automerge` shows within that.
  When ocnus cannot read them, what it said shows on one line in place of the rows, and whole on hover.
- **Its colours are the theme's**, so it reads in a light theme and a dark one.
