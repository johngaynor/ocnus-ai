# Tasks: research cards

A research card, one typed `research` in Linear, asks a question instead of asking for a change, such as how something works or which way to go.
`task new` starts a research agent for it, in the write-up agent's place: it runs the `sdlc-research` skill, with the `ocnus-research` phase profile on the `write-up` profile's model and effort.
The agent reads the space's repos and searches the web, and writes on the card the Question, what would count as an answer, the Findings, which open with the answer, and the Notes they rest on.
It works in a task of its own, which `task new` makes first, as `task start` makes one, but with each repo's worktree at its default branch and on no branch, and its tab starts there.
It runs code, such as tests that fail, only in that task, never in a repo's own checkout, commits and pushes nothing, and opens no pull request.
Then it asks you once whether to close the card or look further, and asks again after each round of looking further.
Once you close it, the card moves to Done in Linear, its task is thrown away, with whatever the agent's runs left in it, and its tab closes, and `task log` shows its end as closed.
A research card has no branch, so `task start` refuses one, and `task new` refuses one that has a task already.
`task new` tells a research card by its type in Linear, so it needs a Linear key saved and Linear in reach: without them it starts the write-up agent, which stops on the card and says to start it again with `task new`.
See [herdr/guide/research-cards.md](../../herdr/guide/research-cards.md).
