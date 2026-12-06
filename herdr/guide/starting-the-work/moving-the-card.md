# Starting the work: moving the card

- **The card moves to In Progress.**
  Once the tab is open, `task start` moves the card in Linear to its team's first started status: picked by its kind and its place in the team's order, not by its name, so it is In Progress in a team that calls it that and Doing in one that calls it Doing.
  A card only moves forward: one already further along, such as In Review, stays there, and one that is done or canceled is never moved; the output says why.
  The move needs your key to have Write permission.
  When no key is saved, Linear cannot be reached, or it refuses the move, the task is still made and open, and the output says that the card was not moved, and why.
  The note is kept in `task log` too, under the start row (see [Hand-offs](../hand-offs/starts.md)).
  Move it by hand then.
  For a slice, the card it was sliced from moves the same way, after it, on a `card` line of its own, and one that cannot be moved is a note too.
  Once every pull request is open, `sdlc-pr` moves it to In Review, and once every one has merged, recording the merge moves it to Done (see [Hand-offs](../hand-offs/overview.md)).
  A team can choose where its cards go instead, with its map: once `task start` has opened the tab, when the card and, for a slice, the card it was sliced from each go by its own team's map, once every pull request is open, once the build step or the review step hands off done, where ocnus's own rule leaves them, and once the merge is recorded, when a team that counts a card done once it ships can send it to a status such as Ready to Deploy (see [Setting up a machine: team moves](../../../guide/setting-up/team-moves.md)).
