# Tasks: cards from the command line

ocnus has commands for what you, or a chat you ask, may want to do to a Linear card beside what the skills do to it (see [Tasks: the skills and Linear](the-skills-and-linear.md)).
Each asks Linear itself, with the key saved with `ocnus linear key`, and with no agent running.

## Searching every card

To check whether an idea or a bug has a card already, search the cards of a space's Linear teams by words:

```sh
ocnus linear search my-space export "order list"
```

It lists every card that has each word in its title or its description, in upper or lower case, whatever its status: open, done, canceled, or archived in Linear.
Each argument is one word, so a phrase in quotes is one word, and a card has to have every word to be listed.
A card is never listed without the words, as Linear's own search, which ranks what it finds and matches loosely, could list one.

Each card is a line with its ID, its status and its title, newest first, and its link indented below it:

```
ABC-131  Todo  Export the order list as PDF
    https://linear.app/shop/issue/ABC-131/export-the-order-list-as-pdf
ABC-122  Done (archived)  Export the order list as CSV
    https://linear.app/shop/issue/ABC-122/export-the-order-list-as-csv
```

`(archived)` after a card's status says Linear has archived it, as it does every closed card when archiving is on (see `ocnus linear archive`).
A card in Linear's trash has been deleted, so it is left out.
A search that finds nothing says so, and exits zero.

With `--all` in the space's place, `ocnus linear search --all export` searches every space at once, as `task ls --all` lists every space (see [Tasks: every space at once](every-space-at-once.md)).
Each space that has such a card is under a line that names it and the words, and each card's line starts with its space.
A space with no such card is left out, and when no space has one, it says so in one line.

It refuses a search with no words, an empty word, which every card has, and a word that starts with `--`, since it takes no option but `--all`, before it asks Linear anything.
It stops, naming it, at a team of the space that Linear does not have, and at a space with no team, as `task ls` does; with `--all` such a space is named with what the search says for it alone, and the others are searched.
It only reads, so it needs only Read permission, and a worktree's copy of ocnus may run it (see [Tasks: working on ocnus itself](working-on-ocnus.md)).

## Reading an archived card

`ocnus linear read <card>` reads an archived card as it reads any other, with `(archived)` after its status, as in `Status: Done (archived)`, and `"archived": true` in `--json`.
So a card the search lists can be opened, whatever its status.

## Commenting on a card

To say something on a card, give the comment on stdin, in Markdown:

```sh
ocnus linear comment ABC-122 <<'EOF'
The CSV export has to cover refunds too.
EOF
```

It adds the comment to the card, whatever its status, an archived card too, and leaves the rest of the card as it is, its description included.
`ocnus linear read` then lists it under the card's comments.
It prints the card and its link:

```
Commented on ABC-122
https://linear.app/shop/issue/ABC-122/export-the-order-list-as-csv
```

Blank lines at either end of the comment are dropped.
It refuses a comment with nothing in it, and a stdin that is a terminal, where it would wait for you to type, before it asks Linear anything.
It finds the card first, so a card Linear does not have, or has in its trash, gets no comment, and it says so, naming the card.
It changes a card, so it needs a key with Write permission, and a worktree's copy of ocnus refuses it (see [Tasks: working on ocnus itself](working-on-ocnus.md)).
