# Tasks: the skills and Linear

- **The skills read and write the card through ocnus.**
  The agent reads the card with one ocnus command, and sets the type, writes each section, makes a sliced card's sub-issues and records the cards that block a card with four more, so the read and the writes go the same way on every run.
  A sixth, which `sdlc-pr` runs once its pull requests are open, moves the card (see [Hand-offs](../../herdr/guide/hand-offs/overview.md)).
  A seventh, which `sdlc-research` runs once it has made the cards you approve, puts a research card and those cards in one Linear project (see [Tasks: research cards](research-cards.md)).
  The agent's own Linear tools are for when ocnus cannot read or write the card, and for other reads, such as a related card:

  | Command | What it does |
  |---|---|
  | `ocnus linear read <card> [--json]` | Prints the card whole: its ID and title, then its status, labels and parent, a line for each card that blocks it, `Blocked by: <ID>  <status>  <title>`, for each card it blocks, `Blocks: <ID>  <status>  <title>`, and for each card it is related to, `Related: <ID>  <status>  <title>`, done or not, then its Linear project (each when it has one) and URL, the description with its sections as written, each comment with who wrote it and when, oldest first, and each sub-issue with its ID, status and title, oldest first, in the order they were made, which is the order `linear slices` makes a card's slices in. |
  | `ocnus linear type <card> <feat\|fix\|chore\|research>` | Sets the card's type: its one label in the `Type` label group, the team's or else the workspace's. |
  | `ocnus linear section <card> <Specification\|Plan\|Breakdown\|Review\|Question\|Findings\|Notes> [--replace]` | Adds the section, its body on stdin, below the description. |
  | `ocnus linear slices <card>` | Makes the card's slices, given on stdin, as its sub-issues, in order: for each slice a line `<n>. <name>`, and its description indented below it. |
  | `ocnus linear block <card> <blocker>...` | Records in Linear that each blocker given blocks the card: a relation of the kind blocks, from the blocker to the card, as `linear slices` makes between slices. |
  | `ocnus linear project <research card> [<card>...]` | Puts the research card and each card after it in one Linear project: the one the research card is in, or else a new one in its team, named after its title without `Research: `. |
  | `ocnus linear move <card> <approved\|started\|review\|done\|canceled>` | Moves the card forward to its team's first not-started status (Todo in Lab, Ready for Dev in PHY), its first started status (In Progress), its last started one (In Review), or its first completed one (Done), or cancels a card that is still open, to its first canceled status (Canceled), each picked by its kind and its place in the team's order, not by its name. |

  - `ocnus linear read <card> [--json]`: A comment an app made is the app's.
    Control characters become spaces, as in `task ls`, but the description and the comments keep their line breaks.
    `--json` prints the same as one line for programs such as a mod, with the text as Linear gave it: `{"id", "title", "url", "status": {"name", "type"}, "type", "labels", "parent": {"id", "title"}, "blockedBy": [{"id", "title", "status": {"name", "type"}}], "blocks": [{"id", "title", "status": {"name", "type"}}], "related": [{"id", "title", "status": {"name", "type"}}], "project": {"name"}, "description", "comments": [{"author", "createdAt", "body"}], "subIssues": [{"id", "title", "status": {"name", "type"}}]}`.
    `type` is the card's label in the `Type` group, `labels` the names of all its labels, and `type`, `parent` and the Linear project are `null` when the card has none.
    `blockedBy` and `blocks` come from the card's relations of the kind blocks alone, so a card only related to another is in neither.
    `related` comes from its relations of the kind related, either way, each card once: those the card names first, then those that name it.
    A card with more than 100 comments, 50 sub-issues, 100 labels, or 50 relations to other cards or from them, is not printed, since what was read would pass for the whole: the command says so and exits non-zero.
    When it fails it prints nothing on stdout.
    It needs only Read permission.
  - `ocnus linear type <card> <feat|fix|chore|research>`: Any other type comes off; the card's other labels are never touched.
    A missing label is refused, never made.
    Each type but `research` starts the card's branch name: a research card asks a question, which its agent answers on the card, so it has no branch (see [Tasks: research cards](research-cards.md)).
  - `ocnus linear section <card> <Specification|Plan|Breakdown|Review|Question|Findings|Notes> [--replace]`: Specification, Plan and Review are folded away, in the form Linear keeps them in, `+++ ## <name>` … `+++` (one written as `>>>` is read the same); the Breakdown is left open, because you read it to approve the card.
    The Review, which the review step writes, comes after the Breakdown, and each later round puts its own in the last one's place with `--replace`.
    A research card has three of its own, which the research step writes in this order: the Question and the Notes folded away, and the Findings left open, because you read them to choose the cards to make and to close the card, so a `#` or `##` heading is refused in them as in the Breakdown.
    A section of that name already there is refused, unless `--replace` puts the new one in its place; `--replace` with none there is refused too.
    A body is refused when a line in it would end the section early or start a second one: a fold line, and in the Breakdown a `#` or `##` heading.
    A line inside a fenced code block is never taken for a section.
  - `ocnus linear slices <card>`: Each is made in the card's team, with the name as its title, the description, and the card's type, its one label in the `Type` group; each but the first is marked as blocked by the slice before it.
    It prints a line for each slice, `Slice <n> of <total>: <ID> <name>`, saying whether it was made or was there already.
    A slice is there already when the card has a sub-issue with its name as its title, exactly: it is left as it is, and only its blocker is added when it lacks one.
    So a run that stopped partway, which says what it made and why it stopped, is finished by running it again with the same slices, and no slice is made twice.
    Any other sub-issue of the card is named, and left alone.
    It makes nothing when the slices are fewer than two, numbered out of order, of one name twice or without a description, or when the card has no type or more than one, is itself a sub-issue, has more than 50 sub-issues, or has two sub-issues of one slice's name.
  - `ocnus linear block <card> <blocker>...`: Every card is read first, so an ID Linear does not have records nothing.
    A blocker the card has already is skipped, one given twice is recorded once, and nothing is ever removed.
    It prints a line for each blocker, `<card> is now blocked by <blocker>` or `<card> is blocked by <blocker> already`.
    A run that stopped partway says what it recorded and why it stopped, and is finished by running it again with the same cards.
    It records nothing when a card ID is not one, or when a blocker is the card itself.
    `sdlc-breakdown` runs it once the card is approved, for the cards a card or its slices depend on, and for a card in Todo that needs this one first.
  - `ocnus linear project <research card> [<card>...]`: Every card is read first, so a card Linear does not have, or a card given that is in another Linear project, makes nothing.
    A Linear project it makes has the description `Follow-up cards of research card <card>, grouped by ocnus.`, which marks it as ocnus's.
    It puts the research card in it first, then each card given, in the order given, each once, and leaves a card in it already as it is.
    It prints the name of the Linear project and its link, then a line for each card, which says whether the command put it in or found it there already.
    A Linear project that Linear does not make, or makes otherwise than asked, gets no card.
    Once it is there, a card not put in it stops the command, which names the cards in it and those not, with its link, for the rest to be put in it in Linear rather than by a run again.
    `sdlc-research` runs it when you approve three or more cards in one answer, or when the research card is in a Linear project already (see [Tasks: research cards](research-cards.md)).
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

  The six that write read back what Linear saved before they say they are done: one type, the one asked for; the section there once, and the text above it as it was; each slice made a sub-issue of the card, with the slice's name and the card's type, and each blocker added; each blocker `linear block` records, from the blocker to the card; the Linear project `linear project` makes, and each card in it; the card in the status it was moved to.
  All six need your key to have Write permission.
  With no key saved, or a key Linear rejects, the skills read the card, and write the type and the sections, make the slices and record the blockers, with the agent's Linear tools instead, and say so in the hand-off's flags; the card is not moved then, and `sdlc-pr` says so.
  `sdlc-review` writes the Review with them, and `sdlc-breakdown` the Breakdown, the slices and the blockers, when Linear answers the write with an error too, as it does for a key without Write permission.
