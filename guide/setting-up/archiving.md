# Setting up a machine: archiving

The [settings file](profiles.md) also says whether a merged card is archived in Linear, as `"archive": true` or `false`.
It is off until you turn it on: with no `"archive"` in the file, or no file, and `install` and `update` never write one.

```sh
ocnus linear archive         # say whether archiving is on (--json for programs)
ocnus linear archive on      # turn it on
ocnus linear archive off     # turn it off
```

`on` and `off` leave the profiles as they are, and anything else is refused, with the file left as it was; an `"archive"` that is not `true` or `false` makes the file not valid settings.
With archiving on, recording a card's merge archives the card, once its move has put it in Done, and every other card of the space's teams that is done, canceled or a duplicate.
On Linear's free plan, which makes no new card once 250 are not archived, closed cards then stop counting against that.
Archiving is not deleting: an archived card still opens by its ID, and can be restored from its team's archive.
A sliced card is archived with its slices, whether it is the merged card's family or another one, once the card and every one of its slices are closed: each slice, and then the card.
Since archiving a card archives its sub-issues with it, a family that is open anywhere stays as it is, and so does one that goes deeper than a card and its slices.
