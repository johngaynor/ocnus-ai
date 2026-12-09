ocnus-handover: {card} is moving to another machine.
The human asked for it to be handed over there, and `ocnus task handover` puts this session away once this turn ends, then hands the card over, for an agent on the other machine to carry it on from its hand-offs.
This is not a step's hand-off and not an answer to a question you asked: record no hand-off with `ocnus task handoff`, run no skill, and don't go on with the step you are in.
Stop any test run you started or wait on, such as one `ocnus tests run` runs or queues, and start no other.
{commit}
Then end your turn, asking nothing.

## build

Commit every change in the task's worktrees on the task's branch, as each repo's rules for commits say, so that `git status` shows none there: what is not committed stays on this machine, and the card is not handed over while there is any.
Push nothing.
