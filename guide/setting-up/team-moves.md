# Setting up a machine: team moves

ocnus moves a card in Linear at points of its life it sees itself, its moves, and picks each status by its kind and its place in the team's order, never by its name.
A team whose board is longer, with statuses such as Code Review, QA and Ready to Deploy, can choose where its cards go at some of those moves instead.
The [settings file](profiles.md) also holds each team's choices, its map, under `"teams"`, by the team's key: for each move it maps, a status of the team's, by its name, or `leave`, which keeps the team's cards where they are.
No team maps a move until you map one: with no `"teams"` in the file, or no file, and `install` and `update` never write one.

```sh
ocnus linear moves ABC                              # say where team ABC's cards go at each move
ocnus linear moves ABC written-up 'Needs Approval'  # move them to Needs Approval once the write-up phase asks you to approve the card
ocnus linear moves ABC approved 'Ready for Dev'     # move them to Ready for Dev once your approval is recorded
ocnus linear moves ABC prs-open 'Code Review'       # move them to Code Review once every pull request is open
ocnus linear moves ABC built leave                  # keep them where they are once the build step hands off done
ocnus linear moves ABC merged 'Ready to Deploy'     # move them to Ready to Deploy once their merge is recorded
ocnus linear moves ABC prs-open --clear             # put prs-open back to ocnus's own rule
```

The moves, in the order a card goes through them:

| Move | When ocnus makes it | Where ocnus's own rule puts the card |
|---|---|---|
| `written-up` | The write-up phase asks you to approve the card. | Where it is. |
| `approved` | Your approval is recorded. | The team's first not-started status, such as Todo. |
| `started` | `task start` has opened the card's tab. | The team's first started status, such as In Progress. |
| `built` | The build step hands off done. | Where it is. |
| `reviewed` | The review step hands off done, on to pr. | Where it is. |
| `prs-open` | sdlc-pr has opened every pull request. | The team's last started status, such as In Review. |
| `merged` | The merge is recorded. | The team's first completed status, such as Done. |

A team can map each of them.
`linear moves` refuses anything that is not a move, saying which, and a file that maps one is not valid settings.

## Setting a move

`ocnus linear moves <team> <move> <status>` asks Linear for the team's statuses, and saves the one of that name as Linear spells it, such as `Code Review` for `'code review'`.
A name the team does not have in Linear is refused, with the team's statuses, and so is a team Linear does not have, and the file is left as it was.
`leave` and `--clear` ask Linear nothing.
`--clear` puts the move back to ocnus's own rule, and takes the team out of the file once it maps nothing else.
Each leaves the rest of the file as it is, and a move set when there is no file makes one, from the defaults.

`ocnus linear moves <team>` alone says where the team's cards go at each move, and whether that is the team's map or ocnus's own rule.
It reads the file and asks Linear nothing, so a worktree's copy of ocnus runs it too.
The settings button in Herdr does not show the map.

The file then holds the map like this:

```json
{
  "teams": {
    "ABC": {"moves": {"written-up": "Needs Approval", "approved": "Ready for Dev", "built": "Code Review", "prs-open": "leave"}}
  }
}
```

## When a mapped move is made

Each card goes by its own team's map: the team its ID starts with, such as `ABC` for `ABC-122`.
At `written-up`, `built` and `reviewed`, `task handoff` moves the card as it records the hand-off, but only when the card's team maps that move, and otherwise asks Linear nothing.
The hand-off at `written-up` is the one that asks you to approve the card, sdlc-breakdown's or, for a quick card, sdlc-quick's, and it moves the card alone, since its sub-issues are made once you have approved it.
At `approved`, the hand-off that records your approval moves the card and each of its sub-issues, each by its own team's map, and by ocnus's own rule when its team maps nothing for it.
At `started`, `task start` moves the card and, for a slice, the card it was sliced from, each by its own team's map too.
At `merged`, recording the merge, by ocnus's watch or by a hand-off, moves the card and, for a slice, the card it was sliced from once none of its other slices is open, each by its own team's map too.
So a team that maps `approved`, `started` or `merged` to `leave` keeps its own cards where they are, while a sub-issue or a parent card of another team still moves as that team's map, or ocnus's own rule, says.
At `prs-open`, the `ocnus linear move <card> review` that sdlc-pr runs follows the team's map, and ocnus's own rule when the team maps nothing for it.
`ocnus linear move <card> approved`, `ocnus linear move <card> started` and `ocnus linear move <card> done` follow the maps as the approval, `task start` and the merge do.
A card that ends with nothing merged, such as a researched card once you close it, goes to its team's first completed status, such as Done, whatever its team maps `merged` to.
A mapped move is made as ocnus's own are: a card only moves forward, so a card moved further on by hand stays there, and a card that is done or canceled is never moved.

When a status the map names is no longer one of the team's, as when it is renamed in Linear, the card stays where it is, and ocnus says which name it could not find.
At `written-up`, `approved`, `built` and `reviewed`, the hand-off is still recorded, with that in its flags, which `task log` shows under the row; at `started`, `task start` goes on, with that as a note, in the flags of the start it records; at `prs-open`, `linear move` exits non-zero, and sdlc-pr says so in its hand-off; at `merged`, the merge is still recorded, and ocnus's watch keeps that in the merge's flags.
Map the move again, to a name the team has, or clear it.

## How ocnus tells an approved card in a team with a map

With no map, ocnus tells that a card is approved from its status: a card in a not-started status, such as Todo, is approved and waits to start, since only your approval puts a card there.
A map can break that both ways.
`written-up` can put a card that is not approved yet in a not-started status, such as Needs Approval, and `approved` on `leave` keeps an approved card in Backlog.
So for a card of a team with a map, which is a team that maps any move, ocnus goes by the hand-offs it recorded, whatever status the card is in.
The card is approved once ocnus has recorded your approval, of the card or of the card it was sliced from, and it waits to start until `task start` has recorded its start.
A card's latest write-up alone counts: one written up again with `task new` is not approved until you approve it again.
The records are this machine's, so an approval recorded on another machine is not known here, and neither is one given by hand in Linear.

That changes three things for such a team's cards, and nothing for the cards of a team with no map, which go by their status as before:

- **The chain starts a card only once its approval is recorded.**
  The watch and `task ready` never start a card because of its status, and start an approved one wherever the map has put it, once the cards that block it are done (see [Tasks: the chain](../tasks/the-chain.md)).
  `task ready` asks Linear for the team's waiting cards by their numbers, from the records, in place of its cards in a not-started status.
- **`task ls --json` says which cards wait to start.**
  Each card has `"waits"`, which is true for a card that is approved and not started, and such a team's card is held only while it has not started, until `task start` has recorded its start (see [Tasks: `task ls`](../tasks/task-ls.md)).
- **sdlc-breakdown finds the approved cards by `"waits"`.**
  Its search for the approved cards that need a card first takes each card with `"waits": true`, in whatever status it is.

## When a card that blocks another is done in a team with a map

With no map, a card that blocks another is done once it is in a completed status, such as Done, where its merge puts it.
`merged` can leave a merged card open, such as in Ready to Deploy, so a card of a team with a map that blocks another is done once ocnus has recorded its merge, by its watch or by a hand-off, wherever the map has put it, or once it is closed in Linear.
The watch starts the cards it frees at that merge, as it would at a merge into Done, `task start` holds no card for it after that, and `task ls --json` holds none for it either.
A card whose merge ocnus has not recorded, such as one built without ocnus, still holds the cards it blocks until it is closed in Linear.
The merges are this machine's records too, so a merge recorded on another machine is not known here.

A sliced card has no pull request of its own: it counts as merged once none of its slices is open.
In a team with a map, a slice whose merge is recorded is not open, wherever the map has put it.
So the merge of the last open slice moves the card it was sliced from at `merged`, by that card's own team's map, even into a status that is not closed, and records that card's own merge, which frees the cards it blocks.
`task log` shows that row as merged, with no time of its own, and its summary names the slice.
In a team with no map, a slice is open until it is closed in Linear, as before.

## A map that is not valid

A `"teams"` that is not each team's map makes the file not valid settings, as any other value does, and `status` says what is wrong with it.
That is a key that is not a team's key in upper case, a team with anything but `"moves"`, anything that is not a move, or a status that is not a name.
A move reads its own team's map alone, so a bad value elsewhere in the file, another team's map among them, never stops it, and a file that never names `"teams"` moves every card by ocnus's own rule.
When the team's own map cannot be read, its cards are not moved at the moves a team can map, and ocnus says why, as it does for a name the team does not have.
