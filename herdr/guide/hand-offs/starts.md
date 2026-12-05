# Hand-offs: the starts

- **`task new` records the start,** so the time each step took can be read from the hand-offs alone.
- **`task start` records a start too,** as `start` in the log, with `refresh`, the build phase's first step, next, so that step is timed from it and not from your approval.
  It is the step breakdown named, so the log reads `breakdown  done, then start` and then `start  done, then refresh`.
  A start recorded before the refresh step was added names `build` instead, and reads as it always did.
  A hand-off recorded before the step was called `start` keeps the name it was recorded with, `setup`.
  Like the start of the write-up phase it shows as started, with no time, but it begins no new run: the Steps panel shows the write-up phase and the build phase of a card together.
  Its flags are the notes `task start` printed that still need you, joined by `; `, such as where the branch's type and title came from, a repo Claude Code will ask about trusting, a terminal it could not label, or a card it could not move in Linear.
  So `task log` shows them under the start row, as `flags:`, and in `--json`, whoever ran `task start`, once the tab that printed them has gone.
  A `task start` with no such notes records no flags.
