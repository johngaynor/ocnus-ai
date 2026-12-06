# Tasks: research cards

A research card, one typed `research` in Linear, asks a question instead of asking for a change, such as how something works or which way to go.
`task new` starts a research agent for it, in the write-up agent's place: it runs the `sdlc-research` skill, with the `ocnus-research` phase profile on the `research` profile's model and effort (see [Setting up a machine: the profiles](../setting-up/profiles.md)).
The agent reads the space's repos and searches the web, and writes on the card the Question, what would count as an answer, the Findings, which open with the answer, and the Notes they rest on.
The Findings end with the cards it proposes to build from what it found, numbered, each with a title, what to change and why.
It works in a task of its own, which `task new` makes first, as `task start` makes one, but with each repo's worktree at its default branch and on no branch, and its tab starts there.
It runs code, such as tests that fail, only in that task, never in a repo's own checkout, commits and pushes nothing, and opens no pull request.
Then it asks you once which of those cards to make, all, some, by number, or none, or whether to look further, and asks again after each round of looking further.
When the Findings propose no card, it asks instead whether to close the card or look further.
It makes the cards you approve, and no others, in the Backlog of the card's team, each related to the card, and the Findings then name each one by its ID: they wait there for the normal write-up.
Once the cards you approve are made, or when you approve none, the card moves to Done in Linear, its task is thrown away, with whatever the agent's runs left in it, and its tab closes, and `task log` shows its end as closed.
When you tell the agent to cancel the card instead, it makes no card, and the card ends the same way but moves to Canceled, never to Done.
A research card has no branch, so `task start` refuses one, and `task new` refuses one that has a task already.
`task new` tells a research card by its type in Linear, so it needs a Linear key saved and Linear in reach: without them it starts the write-up agent, which stops on the card and says to start it again with `task new`.
See [herdr/guide/research-cards.md](../../herdr/guide/research-cards.md).
