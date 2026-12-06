# Setting up a machine: team moves

ocnus moves a card in Linear at points of its life it sees itself, its moves, and picks each status by its kind and its place in the team's order, never by its name.
A team whose board is longer, with statuses such as Code Review, QA and Ready to Deploy, can choose where its cards go at some of those moves instead.
The [settings file](profiles.md) also holds each team's choices, its map, under `"teams"`, by the team's key: for each move it maps, a status of the team's, by its name, or `leave`, which keeps the team's cards where they are.
No team maps a move until you map one: with no `"teams"` in the file, or no file, and `install` and `update` never write one.

```sh
ocnus linear moves ABC                          # say where team ABC's cards go at each move
ocnus linear moves ABC prs-open 'Code Review'   # move them to Code Review once every pull request is open
ocnus linear moves ABC built leave              # keep them where they are once the build step hands off done
ocnus linear moves ABC prs-open --clear         # put prs-open back to ocnus's own rule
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

A team can map `built`, `reviewed` and `prs-open` so far.
`linear moves` refuses the others, and anything that is not a move, saying which, and a file that maps one of them is not valid settings.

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
    "ABC": {"moves": {"built": "Code Review", "prs-open": "leave"}}
  }
}
```

## When a mapped move is made

Each card goes by its own team's map: the team its ID starts with, such as `ABC` for `ABC-122`.
At `built` and `reviewed`, `task handoff` moves the card as it records the hand-off, but only when the card's team maps that move, and otherwise asks Linear nothing.
At `prs-open`, the `ocnus linear move <card> review` that sdlc-pr runs follows the team's map, and ocnus's own rule when the team maps nothing for it.
A mapped move is made as ocnus's own are: a card only moves forward, so a card moved further on by hand stays there, and a card that is done or canceled is never moved.

When a status the map names is no longer one of the team's, as when it is renamed in Linear, the card stays where it is, and ocnus says which name it could not find.
At `built` and `reviewed`, the hand-off is still recorded, with that in its flags, which `task log` shows under the row; at `prs-open`, `linear move` exits non-zero, and sdlc-pr says so in its hand-off.
Map the move again, to a name the team has, or clear it.

## A map that is not valid

A `"teams"` that is not each team's map makes the file not valid settings, as any other value does, and `status` says what is wrong with it.
That is a key that is not a team's key in upper case, a team with anything but `"moves"`, a move a team cannot map, or a status that is not a name.
A move reads its own team's map alone, so a bad value elsewhere in the file, another team's map among them, never stops it, and a file that never names `"teams"` moves every card by ocnus's own rule.
When the team's own map cannot be read, its cards are not moved at the moves a team can map, and ocnus says why, as it does for a name the team does not have.
