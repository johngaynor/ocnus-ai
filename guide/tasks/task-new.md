# Tasks: `task new`

`task new` writes the card up.
It opens a tab in the space, in Herdr, and starts an agent there for the write-up phase, with the `ocnus-write-up` phase profile on the `write-up` profile's model and effort.
The agent runs the phase's three skills on the card and then asks you to approve it, unless the breakdown approval is off (see [Tasks: the approval](approving.md)):

```sh
ocnus task new my-space ABC-122
```

With `--quick`, the agent writes a small card up in one short step, the quick step, in place of the three skills, and then always asks you to approve it, whatever the breakdown approval says (see [Tasks: quick cards](quick-cards.md)).
A card that fails a quick test, or that you want in full, gets the full write-up in the same tab.
Without `--quick`, `sdlc-define`, the first of the three skills, offers the quick path itself: it hands a card that looks small enough on to the quick step, which writes it up and asks you to approve it the same way, whatever the breakdown approval says.

The Herdr app does not have to be open.
The agent runs in a herdr-core terminal either way: with the app open, the app opens its tab, as it always has; with the app closed, `task new` starts the terminal in herdr-core itself and says how to attach to it, and opening Herdr later shows it as a tab named after the card, in a space named after the space.
Closing or quitting the app stops no agent, and opening it again shows them again.
When herdr-core is not running, `task new` starts it, without the variables of a Claude Code session it was run from, so that a `claude` in its terminals still saves its transcript.
See [herdr/guide/writing-the-card-up/the-tab-and-its-terminal.md](../../herdr/guide/writing-the-card-up/the-tab-and-its-terminal.md).
