# Hand-offs: the setting's approvals

- **The hand-off log records when the setting approved a card, not you.**
  With the breakdown approval off (see [Setting up a machine: the breakdown approval](../../../guide/setting-up/breakdown-approval.md)), breakdown's `done` block with `start` next ends with `approved: setting` when the setting approved the card, and `task log` shows it as a line under the breakdown row:

  ```
  2026-11-30T10:41:53Z  breakdown  done, then start       2m 10s
      summary: Approved by the setting, with the breakdown approval off, to start now. One piece.
      approved: by the setting (ocnus approval --breakdown off), not the human
  ```

  No one was asked, so there is no `needs-human` or `answered` row for that approval.
  Your approval is your `answered` row, and its block has no `approved:` line.
  `--json` gives each step an `approved`, `"setting"` or null.
  `task handoff` takes the line on breakdown's `done` block with `next: start` only as `setting`, and only while the settings file is valid settings with the breakdown approval off, as it is when the block is recorded.
  Anything else there it refuses, saying that you approve the card then, and records nothing.
  It refuses the line on every other block too, but for the review step's send-back below.
  A store made before the line has no column for it: `task log` reads it as it is, changing nothing, and the next hand-off recorded in it adds the column.
- **It records when the setting sent the work back to the build step too.**
  With the rebuild approval off (see [Setting up a machine: the rebuild approval](../../../guide/setting-up/rebuild-approval.md)), the review step's `done` block with `build` next ends with `approved: setting` when the setting sent the work back the second or the third time, and `task log` shows it as a line under that review row, which names the rebuild approval:

  ```
  2026-12-09T05:12:40Z  review     done, then build       6m 02s
      summary: Sent back by the setting, with the rebuild approval off, the second time of 3. Item 2 is not met.
      approved: by the setting (ocnus approval --rebuild off), not the human
      risk: normal
  ```

  No one was asked, so there is no `needs-human` or `answered` row before it.
  A send-back you approved has your `answered` row before it, and its block has no `approved:` line, nor has the first send-back, which goes without asking.
  `task handoff` takes the line there only as `setting`, only while the settings file is valid settings with the rebuild approval off, as it is when the block is recorded, and only when the card's hand-offs hold one or two earlier send-backs from the review step, whoever approved them.
  Anything else there it refuses, saying that you are asked then, or that a first send-back goes without asking, and records nothing.
