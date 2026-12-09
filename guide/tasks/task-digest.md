# Tasks: `task digest`

`task digest` lists what shipped on a day: each card whose merge ocnus's watch recorded that day, with its title and the links to its pull requests.
So you, and the agents, can keep up with what was built and merged without opening each card or pull request:

```sh
ocnus task digest my-space
```

```
Shipped in 'my-space' on 2026-12-08 so far, newest first:
  ABC-131  merged 16:20  Notify the customer of a new note
    https://github.com/acme/api/pull/214
  ABC-122  merged 10:41  Export orders as CSV
    https://github.com/acme/api/pull/212
    https://github.com/acme/web/pull/88
```

The day comes after the space, as a date like `2026-12-07`.
With none, it is today so far, up to now.
A day is a local one, and a card falls on the day its merge was recorded, in local time.

## What it lists

A card is in a day's digest when ocnus's watch recorded the merge of its pull requests that day, whoever merged them: you on GitHub, or ocnus itself.
Under each card's line come the links to its pull requests, as the watch recorded them when it saw them merged.
A card you closed before it was built did not merge, and is not in it, nor is a pull request merged outside an ocnus card.
Nor is a merge another machine recorded, as one that came with a [stack handed over](task-handover.md#handing-a-stack-over) for the slice below it: that machine's digest lists it.

A card that was sliced counts as merged once its last slice has merged.
Its line names that slice, as `its last slice merged: ABC-124`, and gives no links of its own, since each slice has a line of its own with its links.

The titles come from Linear, asked once for the day's cards.
With no Linear key saved, or Linear out of reach, each card's line shows its ID alone, and the digest ends with why, such as `Titles are not shown: no Linear key is saved, so ocnus cannot read Linear.`

A day with no card merged on it says so: `Nothing shipped in 'my-space' on 2026-12-07.`

Nothing is kept: each digest is worked out from the hand-offs when you ask for it, so any day's digest is there, and a merge the watch records late is in it all the same.
[`task report`](task-report.md) gives the same cards over a period, with the time each took of yours.

## Every space at once

With `--all` in the space's place, `ocnus task digest --all` lists the cards merged on the day in every space `ocnus space ls` lists, as one digest: each card's line starts with its space's name.
With no card merged in any space that day, it says `Nothing shipped in any space`, and the day.

## With `--json`

With `--json`, it prints the digest as one line of JSON, so that an agent, or a mod, reads the same digest you do:

```json
{"spaces":["my-space"],"day":"2026-12-08","from":"2026-12-08T05:00:00Z","to":"2026-12-08T21:30:00Z","titles":null,"cards":[{"space":"my-space","card":"ABC-131","title":"Notify the customer of a new note","merged":"2026-12-08T21:20:00Z","pulls":["https://github.com/acme/api/pull/214"],"last_slice":null}]}
```

- `"spaces"`, the spaces it covers, `"day"`, the day, and `"from"` and `"to"`, its first second and the second it ends at, in UTC, which is now for today.
- `"titles"`, why the titles could not be read from Linear, or `null` when they were.
- `"cards"`, newest merge first, each with its `"space"`, `"card"`, `"title"`, `null` when Linear did not give it, `"merged"`, the time its merge was recorded, `"pulls"`, the links to its pull requests, and `"last_slice"`.
  For a card that was sliced, `"pulls"` is `[]` and `"last_slice"` names its last slice; for any other card, `"last_slice"` is `null`.

With no card merged, `"cards"` is `[]`.

`task digest` only reads the hand-off store and asks Linear for titles, so it changes nothing, and a worktree's copy of ocnus runs it too.
