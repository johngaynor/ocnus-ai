# Tasks: research cards

A research card, one typed `research` in Linear, asks a question instead of asking for a change, such as how something works or which way to go.
`task new` starts a research agent for it, in the write-up agent's place: it runs the `sdlc-research` skill, with the `ocnus-research` phase profile on the `write-up` profile's model and effort.
The agent reads the space's repos and searches the web, and writes on the card the Question, what would count as an answer, the Findings, which open with the answer, and the Notes they rest on.
It runs no code, changes nothing in the space, commits and pushes nothing, and opens no pull request.
Then it asks you once whether to close the card or look further, and asks again after each round of looking further.
Once you close it, the card moves to Done in Linear and its tab closes, and `task log` shows its end as closed.
A research card has no branch or task, so `task start` refuses one.
`task new` tells a research card by its type in Linear, so it needs a Linear key saved and Linear in reach: without them it starts the write-up agent, which stops on the card and says to start it again with `task new`.
See [herdr/guide/research-cards.md](../../herdr/guide/research-cards.md).
