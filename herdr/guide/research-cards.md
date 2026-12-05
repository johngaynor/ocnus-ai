# Research cards

A research card is one typed `research` in Linear: it asks a question instead of asking for a change, such as how something works or which way to go.
Set its type in Linear, or with `ocnus linear type <card> research`.
ocnus makes no labels, so the team or the workspace needs a `research` label in its Type group first (see [Writing the card up: the skills and Linear](writing-the-card-up/the-skills-and-linear.md)).

```sh
ocnus task new <space> <card>
```

- **`task new` starts a research agent for it**, in the tab named after the card, in the write-up agent's place, once Linear has said the card's type (see [Writing the card up: the checks](writing-the-card-up/the-checks.md)).
  Start in the Cards panel runs the same command.
  `claude` starts with the research phase profile, [../agents/ocnus-research.md](../../agents/ocnus-research.md), on the `write-up` profile's model and effort, and its first message is [prompts/task-research.md](../../prompts/task-research.md), which names the `sdlc-research` skill alone.
- **It reads and searches, and changes nothing but the card.**
  The profile has `Bash`, `Read`, `WebSearch` and `WebFetch`, and no `Edit` or `Write`.
  The agent reads the space's repos and the web, runs no code, commits and pushes nothing, and changes nothing in Linear but the card's three sections.
- **It writes three sections on the card**, below its description, which is left as it was.
  The Question says what the card asks and what would count as an answer.
  The Findings open with the answer, or say that none was found and what was tried, and are left open, since you read them to close the card.
  The Notes, folded away, are the material the Findings rest on.
- **It asks you once**, as `needs-human`, whether to close the card or look further, which `task asks` lists as a choice and `task answer` types into its tab.
  Each round of looking further puts the sections it changed in their places, with `--replace`, and asks again.
- **Closing it ends the card.**
  The agent records `research` `done` with `merged` next, the one next step a research hand-off that is `done` takes.
  Recording it moves the card to its team's first completed status (Done), as a merge does, then puts the research session away as `task start` puts a write-up session away: `task close`, started detached in herdr-core, ends the agent once its turn does and closes its tab (see [Putting the write-up away](putting-the-write-up-away.md)).
  Nothing merged, so `task log` shows that end as `research  done, then closed`, the card as closed, and its `word` as `Closed`, and `ocnus usage` does not count the card among the week's merged ones.
  A hand-off for the card after that is refused, since there is nothing more to record.
- **It has no branch or task.**
  `task start` refuses a research card, whether Linear's type or `--type research` says so, and says to start it with `task new`.
  The card list and the Step counts section keep their eight steps, so a research card lights no step box and is on no row of the counts.
- **`task new` needs Linear to tell a research card.**
  With no key saved, or with Linear out of reach, it cannot read the type, and starts the write-up agent, whose `sdlc-define` stops on a card typed `research` with `failed`, saying to start it again with `task new` once Linear can be asked.
