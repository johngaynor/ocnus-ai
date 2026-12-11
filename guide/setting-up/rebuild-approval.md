# Setting up a machine: the rebuild approval

The [settings file](profiles.md) also says whether the review step asks you before it sends the work back to the build step again, as `"rebuild": true` or `false` in its `"approval"` object, beside the [breakdown approval](breakdown-approval.md)'s `"breakdown"`.

```sh
ocnus approval                 # say whether each approval is on (--json for programs)
ocnus approval --rebuild off   # have the review step send the work back a second and a third time without asking
ocnus approval --rebuild on    # have it ask you again
```

- **It is on until you turn it off.**
  With no `"approval"` in the file, or no file, or an `"approval"` that leaves `rebuild` out, it is on, and `install` and `update` never write one.
  With it on, the review step sends work that falls short back to the build step once without asking, then asks you before each send-back after that whether to build again or stop, and waits for your answer (see [Tasks: the review step](../tasks/review-step.md)).
- **`approval` says whether it is on**, after the breakdown approval.
  `--json` prints both as one line for programs, with the file they are kept in: `{"file":"…/settings.json","approval":{"breakdown":true,"rebuild":true}}`.
- **`approval --rebuild off` and `approval --rebuild on` set it**, and leave the rest of the file as it is, the breakdown approval included.
  Anything else is refused, saying what it takes, and the file is left as it was.
  With no file yet, either makes one that names every profile on the defaults.
  A `rebuild` that is not `true` or `false` makes the file not valid settings, which each command that shows or sets a setting says, and so do `task new`, `task build` and `ocnus status`.
- **With it off, the review step sends the work back the second and the third time without asking.**
  It stops after 3 send-backs in all, the first included: it asks you before a fourth, and before each one after, whatever the setting says, so that a card whose work never comes right still stops.
  It counts the send-backs in the card's hand-offs, whether you or the setting approved them.
  `sdlc-review` runs `ocnus approval --json` when it gets to the ask, so the setting as it is then is the one it goes by, not the one when the card was started.
  When it cannot read the setting, such as when the file is not valid settings, it asks you, and says why.
- **The log says when the setting sent the work back, not you.**
  Such a send-back's `done` block, with `build` next, says so in its summary and ends with `approved: setting`, and `task log` shows that as a line under the review row:

  ```
  2026-12-09T05:12:40Z  review     done, then build       6m 02s
      summary: Sent back by the setting, with the rebuild approval off, the second time of 3. Item 2 is not met.
      approved: by the setting (ocnus approval --rebuild off), not the human
      risk: normal
  ```

  `task handoff` refuses that line while the rebuild approval is on, on a first send-back and on one after the third, so a send-back the setting did not approve cannot be logged as one (see [Hand-offs: the setting's approvals](../../herdr/guide/hand-offs/setting-approvals.md)).
- **In Herdr, the settings button shows it**, as the Rebuild approval row of its popup, right after the Breakdown approval row, and on `vibe`'s strip as the Rebuild chip, right after the Breakdown chip (see [The `agent-settings` mod](../../herdr/guide/mods/agent-settings.md)).
  A click turns it on or off, with `ocnus approval --rebuild on|off`.
- **In a worktree**, `./cli/ocnus approval`, alone or with `--json`, reads as the installed copy does; `--rebuild on` and `--rebuild off` are refused.
