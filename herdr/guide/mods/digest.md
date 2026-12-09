# The `digest` mod

The Shipped section, right under Test runs: one line that says how many cards shipped today in every space, and a popup, a click away, that shows a day's digest of what shipped and steps between the days.
See [The Shipped section](#the-shipped-section).

## The Shipped section

On the `default` and `vibe` layouts, the Shipped section sits in the sidebar right under Test runs, one line tall, with the same line above it as the sections over it.
So you can keep up with what the agents built and merged, day by day, without leaving Herdr or opening each card.

- **Its line says `Shipped today · 3`**: how many cards shipped today, so far, in every space.
  A card shipped when ocnus's watch recorded the merge of its pull requests, whoever merged them, as [Tasks: `task digest`](../../../guide/tasks/task-digest.md) says.
- **A click on it opens the popup**, on today.
  At its top are the day, as `Today`, `Yesterday` or its date, and how many cards shipped on it.
  `‹` steps back a day and `›` forward a day, and `›` stops at today.
- **Each card that shipped on the day** has a line of its own, newest merge first: its ID, its title and its space, with a link to each of its pull requests under it, named by its repo and number, as `acme/api#212 ↗`.
  A click on a link opens that pull request in the browser.
  A card that was sliced shows `its last slice merged:` and that slice, since each slice has a line of its own with its links.
- **A day with nothing shipped** says so: `Nothing shipped on 2026-12-05.`
- **When Linear does not give the titles**, such as with no Linear key saved, each card shows its ID alone, and the popup ends with why, as `Titles are not shown: no Linear key is saved, so ocnus cannot read Linear.`
- **It reads once a minute** while the window can be seen, with `ocnus task digest --all --json`, and the popup reads as it opens and at each step, with the day after `--all`.
  It works nothing out itself: which cards shipped, their order, their titles and their pull requests come from the command.
  When `ocnus` is not on Herdr's `PATH`, it runs the copy the mod is linked from.
- **When it cannot read the digest**, its line and the popup say why, as `ocnus task digest` does, and an `ocnus` from before `task digest` says to run `ocnus update`.
- **On the sidebar's rail** it shows only how many cards shipped today, and a click opens the popup.
- **It only shows.**
  Nothing is kept: each day's digest is worked out from the hand-offs when it is read.
