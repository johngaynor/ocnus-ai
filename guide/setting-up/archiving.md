# Setting up a machine: archiving

The [settings file](profiles.md) also says whether a merged card is archived in Linear, as `"archive": true` or `false` beside `"profiles"`.
Linear's free plan makes no new card once 250 are not archived, and a done card stays in its team's lists until Linear's own auto-archive takes it, months later.

```sh
ocnus linear archive         # say whether archiving is on (--json for programs)
ocnus linear archive on      # turn it on
ocnus linear archive off     # turn it off
```

- **It is off until you turn it on.**
  With no `"archive"` in the file, or no file, archiving is off, and `install` and `update` never write one.
  With it off, a merged card stays in Done, and the merge asks Linear nothing more.
- **`linear archive` says whether it is on.**
  `--json` prints the same as one line for programs, with the file it is kept in: `{"file":"…/settings.json","archive":false}`, so a mod can read it.
- **`linear archive on` and `linear archive off` set it**, and leave the rest of the file as it is.
  Anything else is refused, saying what it takes, and the file is left as it was.
  With no file yet, `on` or `off` makes one that names every profile on the defaults.
  An `"archive"` that is not `true` or `false` makes the file not valid settings, which each command that shows or sets a setting says, and so do `task new`, `task build` and `ocnus status`.
- **With it on, recording a merge archives closed cards.**
  Once the merge's hand-off has moved the card to Done, the card is archived, and then every other card of the space's teams that is in a completed or canceled status, such as Done, Canceled or Duplicate.
  On Linear's free plan, closed cards then stop counting against its 250.
  Each is one `issueArchive` call, without `trash`: archiving is not deleting, so an archived card still opens by its ID, and can be restored from its team's archive.
  Every page of closed cards is listed before one is archived, up to 50 pages of 100; past that, the next merge archives the rest.
- **A sliced card is archived with its slices, once all are closed.**
  A card with a parent or sub-issues belongs to a family: the parent and its sub-issues.
  Since archiving a card archives its sub-issues with it, a family is archived only when the parent is closed and is no one's sub-issue, every one of its sub-issues is closed and has none of its own, and it has at most 50 of them.
  Then each slice is archived, and then the parent.
  The merged card's family is asked about after the merge's moves, so the merge of a parent's last open slice, which closes the parent, archives the whole family.
  The other closed cards are taken a family at a time: Linear is asked about each family once, in one more question, however many of its cards are listed, and a slice whose parent is open is left without asking.
  A family that stays has a note for each of its cards listed, saying why, such as `ABC-20 was not archived in Linear: it has 1 of its 2 slices still open (ABC-21)`.
- **Archiving never stops the merge.**
  The hand-off is recorded first, and a card that is not archived is a note on stderr naming it and why: no Linear key saved, a key without Write permission, Linear out of reach, a card that is not in a closed status, or a family with a card still open.
  The first call Linear refuses or cannot answer ends the archiving for that merge, naming the card it was on, even part way through a family, since every card after it would fail the same way, and the next merge goes on with it.
  A last line says how many other closed cards were archived, counting each card of a family.
- **In Herdr, the settings button shows it and turns it on or off** with a click, through these commands (see [The settings button](../../herdr/guide/mods/agent-settings.md#the-settings-button)).
- **In a worktree**, `./cli/ocnus linear archive`, alone or with `--json`, reads as the installed copy does; `on` and `off` are refused.
