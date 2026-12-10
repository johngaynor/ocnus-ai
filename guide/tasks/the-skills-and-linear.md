# Tasks: the skills and Linear

- **The skills read and write the card through ocnus.**
  The agent reads the card with one ocnus command, and sets the type, writes each section, makes a sliced card's sub-issues and records the cards that block a card with four more, so the read and the writes go the same way on every run.
  A sixth, which `sdlc-pr` runs once its pull requests are open, moves the card (see [Hand-offs](../../herdr/guide/hand-offs/overview.md)).
  The agent's own Linear tools are for when ocnus cannot read or write the card, and for other reads, such as a related card:

  | Command | What it does |
  |---|---|
  | `ocnus linear read <card> [--json]` | Prints the card whole, an archived one too: its ID and title, then its status, labels, its label in the `Handover` group on a line of its own, `Handover: <label>`, when it has one, and parent, a line for each card that blocks it, `Blocked by: <ID>  <status>  <title>`, for each card it blocks, `Blocks: <ID>  <status>  <title>`, and for each card it is related to, `Related: <ID>  <status>  <title>`, done or not, then its Linear project (each when it has one) and URL, the description with its sections as written, each comment with who wrote it and when, oldest first, and each sub-issue with its ID, status and title, oldest first, in the order they were made, which is the order `linear slices` makes a card's slices in. |
  | `ocnus linear type <card> <feat\|fix\|chore>` | Sets the card's type: its one label in the `Type` label group, the team's or else the workspace's. |
  | `ocnus linear section <card> <Research\|Specification\|Plan\|Breakdown\|Review> [--replace]` | Adds the section, its body on stdin, below the description. |
  | `ocnus linear slices <card>` | Makes the card's slices, given on stdin, as its sub-issues, in order: for each slice a line `<n>. <name>`, and below it, indented, a line `needs: none` or `needs:` with the numbers of the slices before it that it needs, then its description. |
  | `ocnus linear block <card> <blocker>...` | Records in Linear that each blocker given blocks the card: a relation of the kind blocks, from the blocker to the card, as `linear slices` makes between slices. |
  | `ocnus linear move <card> <approved\|started\|review\|done\|canceled>` | Moves the card forward to its team's first not-started status (Todo in Lab, Ready for Dev in PHY), its first started status (In Progress), its last started one (In Review), or its first completed one (Done), or cancels a card that is still open, to its first canceled status (Canceled), each picked by its kind and its place in the team's order, not by its name. |

  - `ocnus linear read <card> [--json]`: A comment an app made is the app's.
    It reads a card Linear has archived as it reads any other, with its sub-issues, which were archived with it, and with `(archived)` after its status, as in `Status: Done (archived)` (see [Tasks: cards from the command line](cards-from-the-command-line.md)).
    A card in Linear's trash has been deleted, so for one it says Linear has no such card, and a sub-issue in the trash is left out.
    Control characters become spaces, as in `task ls`, but the description and the comments keep their line breaks.
    `--json` prints the same as one line for programs such as a mod, with the text as Linear gave it: `{"id", "title", "url", "status": {"name", "type"}, "archived", "type", "handover", "labels", "parent": {"id", "title"}, "blockedBy": [{"id", "title", "status": {"name", "type"}}], "blocks": [{"id", "title", "status": {"name", "type"}}], "related": [{"id", "title", "status": {"name", "type"}}], "project": {"name"}, "description", "comments": [{"author", "createdAt", "body"}], "subIssues": [{"id", "title", "status": {"name", "type"}}]}`.
    `archived` is `true` for a card Linear has archived and `false` for any other.
    `type` is the card's label in the `Type` group, `labels` the names of all its labels, and `type`, `parent` and the Linear project are `null` when the card has none.
    `handover` is its label in the `Handover` group, such as `before build`, which has the card's approval release it for another machine (see [Tasks: the Handover label](handover-label.md)), and `null` when it has none.
    `blockedBy` and `blocks` come from the card's relations of the kind blocks alone, so a card only related to another is in neither.
    `related` comes from its relations of the kind related, either way, each card once: those the card names first, then those that name it.
    A card with more than 100 comments, 50 sub-issues, 100 labels, or 50 relations to other cards or from them, is not printed, since what was read would pass for the whole: the command says so and exits non-zero.
    When it fails it prints nothing on stdout.
    It needs only Read permission.
  - `ocnus linear type <card> <feat|fix|chore>`: Any other type comes off; the card's other labels are never touched.
    A missing label is refused, never made.
    Each type starts the card's branch name, so the `Type` group needs the labels `feat`, `fix` and `chore`.
    `research` is no type: it is a label of the `Flow` group, beside `quick`, and `linear type` refuses it, saying how to put that label on instead (see [Tasks: research before the write-up](research-cards.md)).
    A card still typed `research` from before has no branch until define puts a type of its own in its place.
  - `ocnus linear section <card> <Research|Specification|Plan|Breakdown|Review> [--replace]`: Specification, Plan and Review are folded away, in the form Linear keeps them in, `+++ ## <name>` … `+++` (one written as `>>>` is read the same); the Breakdown is left open, because you read it to approve the card.
    The Review, which the review step writes, comes after the Breakdown, and each later round puts its own in the last one's place with `--replace`.
    A researched card has the Research section first, which the research step writes before define writes the Specification, and which is left open, because you read it to choose which of the things it found to do, so a `#` or `##` heading is refused in it as in the Breakdown, and its parts go under `###` headings.
    A section of that name already there is refused, unless `--replace` puts the new one in its place; `--replace` with none there is refused too.
    A body is refused when a line in it would end the section early or start a second one: a fold line, and in the Breakdown a `#` or `##` heading.
    A line inside a fenced code block is never taken for a section.
  - `ocnus linear slices <card>`: Each is made in the card's team, with the name as its title, the description, and the card's type, its one label in the `Type` group; each is marked as blocked by each slice its `needs:` line names, as `needs: 1, 2`, and by no other, so an independent slice, `needs: none`, is blocked by none.
    The `needs:` line is the first line below the slice's name, and the description is the lines after it.
    It prints a line for each slice, `Slice <n> of <total>: <ID> <name>`, saying whether it was made or was there already, and which slices block it, as `(made, blocked by ABC-123 and ABC-124)` or `(made, independent)`.
    A slice is there already when the card has a sub-issue with its name as its title, exactly: it is left as it is, and only the blockers it lacks are added, and none is removed.
    So a run that stopped partway, which says what it made and why it stopped, is finished by running it again with the same slices, and no slice is made twice.
    Any other sub-issue of the card is named, and left alone.
    It makes nothing when the slices are fewer than two, numbered out of order, of one name twice or without a description, when a slice has no `needs:` line, or needs itself, a slice after it or a number that is not one of the slices, or when the card has no type or more than one, is itself a sub-issue, has more than 50 sub-issues, or has two sub-issues of one slice's name.
  - `ocnus linear block <card> <blocker>...`: Every card is read first, so an ID Linear does not have records nothing.
    A blocker the card has already is skipped, one given twice is recorded once, and nothing is ever removed.
    It prints a line for each blocker, `<card> is now blocked by <blocker>` or `<card> is blocked by <blocker> already`.
    A run that stopped partway says what it recorded and why it stopped, and is finished by running it again with the same cards.
    It records nothing when a card ID is not one, or when a blocker is the card itself.
    `sdlc-breakdown` runs it once the card is approved, for the cards a card or its slices depend on, and for a card in Todo that needs this one first.
  - `ocnus linear move <card> <approved|started|review|done|canceled>`: `approved` moves each of the card's sub-issues after it the same way, by its own team's statuses, and is the move your approval makes.
    For a slice, `started` and `done` move the card it was sliced from after it the same way: `started` as `task start` does, and `done` as the merge does, only once the slice is closed and every other sub-issue of that card is closed too, done, canceled or a duplicate.
    For a card it was sliced from of a team with a map, a sub-issue whose merge ocnus has recorded counts as closed, wherever the map has put it, but `done` records no merge itself, as recording a merge does.
    While any is open the parent stays where it is, and the command names the open ones, as `ABC-100 stays in In Progress: 2 of its 3 slices are still open (ABC-123, ABC-124)`, and exits zero.
    A parent with more than 50 sub-issues is not moved, since one it did not read may be open, and neither is the parent of a slice that was not moved.
    In a team with one started status, `review` is that status.
    When a card's team maps the move, which is approved for `approved`, started for `started`, prs-open for `review` and merged for `done`, the card goes to the status the map names instead, or stays where it is at `leave`, and a name the team no longer has moves nothing and exits non-zero, saying which name it could not find (see [Setting up a machine: team moves](../setting-up/team-moves.md)).
    Each card goes by its own team's map, a sub-issue that `approved` moves and the parent that `started` and `done` move too.
    A card already there, further on, done or canceled stays where it is, and the command says so and exits zero.
    `canceled` is the one move that does not go forward: it takes a card that is still open, whatever status it is in, and that card alone, to its team's first canceled status, as the build agent does when you have it cancel a slice built on a pull request closed without merging (see [Tasks: stacking slices](stacking-slices.md)).
    A move that cannot be made, such as with Linear out of reach or a key without Write permission, exits non-zero, saying which card was not moved and why; the other cards still move.

  The five that write read back what Linear saved before they say they are done: one type, the one asked for; the section there once, and the text above it as it was; each slice made a sub-issue of the card, with the slice's name and the card's type, and each blocker added; each blocker `linear block` records, from the blocker to the card; the card in the status it was moved to.
  All five need your key to have Write permission.
  With no key saved, or a key Linear rejects, the skills read the card, and write the type and the sections, make the slices and record the blockers, with the agent's Linear tools instead, and say so in the hand-off's flags; the card is not moved then, and `sdlc-pr` says so.
  `sdlc-review` writes the Review with them, and `sdlc-breakdown` the Breakdown, the slices and the blockers, when Linear answers the write with an error too, as it does for a key without Write permission.
