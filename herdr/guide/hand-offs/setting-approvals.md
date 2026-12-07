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
  `task handoff` takes the line only on breakdown's `done` block with `next: start`, only as `setting`, and only while the settings file is valid settings with the breakdown approval off, as it is when the block is recorded.
  Anything else it refuses, saying that you approve the card then, and records nothing.
  A store made before the line has no column for it: `task log` reads it as it is, changing nothing, and the next hand-off recorded in it adds the column.
