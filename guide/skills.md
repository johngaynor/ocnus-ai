# Skills

ocnus takes a Linear card from its title to a merged pull request today.
Nine skills do the work, one for each step an agent runs, a tenth, `brief`, catches you up on a session, and `sweep-flags`, which only you start, sweeps a space's flags into cards:

| Skill | What it does |
|---|---|
| `sdlc-define` | The define step: sets a card's type and writes its Specification |
| `sdlc-plan` | The plan step: reads the card and the code, and writes the Plan |
| `sdlc-breakdown` | The breakdown step: decides whether the card is one piece or several slices, then asks you to approve it, unless you have turned that approval off, and once it is approved records in Linear the other cards it waits on, and the cards in Todo that wait on it |
| `sdlc-quick` | The quick step, in place of define, plan and breakdown for a small card: checks it against the five quick tests, writes a short Specification and Plan, and asks you to approve it, which no setting does for you |
| `sdlc-refresh` | The refresh step, the first of the build phase: checks an approved card's Plan against what has merged since it was written, first what the cards that blocked it changed, then everything else merged into its repos' default branches |
| `sdlc-build` | The build step: builds an approved card in its task, making the change the Plan describes, running the tests and committing, pushing nothing |
| `sdlc-review` | The review step: checks the build step's work against the card's Done when, writes what it found on the card as its Review, and sends what is not met back to the build step |
| `sdlc-pr` | The pr step: pushes a reviewed card's branch, opens its pull requests, moves the card to In Review and waits while you merge them, running no watch of its own: ocnus's watch records the merge and finishes the task |
| `sdlc-research` | The research step, before define on a card started with `task new --research`, with the `research` label of the `Flow` group, or still typed research: answers its question on the card in one Research section, which ends with the things worth doing, asks you which of them to do, and ends the section with the ones you approve, which define writes the card up from, making no card and committing and pushing nothing |
| `brief` | Not a step: a catch-up on the session, in no more than five lines and three parts: the original task, what has happened so far, and what the agent is working on right now |
| `sweep-flags` | Not a step: reads the flags of a space's hand-offs since its last sweep, proposes a card for each piece of work they name outside their own card that still needs doing, asks you once which to make, makes those, each related to every card that flagged it, and records the sweep |

- `sdlc-refresh`: It rewrites the Plan when only the Plan is out of date, and asks you when a Done when item would have to change.
  It changes no code.
- `sdlc-pr`: It never merges.
- `brief`: In a session ocnus started for a card, it reads the card, with its parent card and Linear project, `task log` and the branch's commits.
  For a slice it reads the parent card too, and gives the card's place among its slices, as slice 2 of 4, and which of them have shipped; for a card with slices of its own, which of those have.
  Say "brief" or `/brief` in any Claude Code session for one, or run `ocnus task brief <space> <card>` for the brief of a card's agent without going to its tab.
  It records nothing, is never an answer to a question, and never stops a run.
- `sweep-flags`: Only you start it, by its name, as in `/sweep-flags my-space`, and Claude never starts it on its own.
  It reads the flags with `ocnus task flags` and records the sweep with `ocnus task swept`, so that the next sweep reads only later hand-offs (see [Tasks: `task flags`](tasks/task-flags.md)).

They live in [skills/](../skills/).
`ocnus install` links them into `~/.claude/skills`, so any Claude Code session on the machine can run one by name, such as `/sdlc-define ABC-122`.

Whenever a skill ends or pauses, it hands off with a block: which step it was, on the block's `step:` line, and whether it is `done`, `needs-human` or `failed`.
A `done` block also names the step that comes next.
The agent records each block with `ocnus task handoff`, and your answer when you reply to a question.
`ocnus task log` shows them for a card, with how long each step took, and the Steps panel in Herdr shows the same for the card whose tab is selected.
With no card, both list the space's cards and where each stands.
A `needs-human` stop opens with a brief, above its block, with the question as what is happening now, and "brief" or `/brief` gets one at any time.
A brief is never a hand-off: it is never recorded, so the log and the Steps panel read after it as they did before.
`ocnus task brief <space> <card>` gives you the brief of a card's agent from outside its tab, and leaves the agent alone (see [Tasks: `task brief`](tasks/task-brief.md)).
