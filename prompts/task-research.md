Answer the question that Linear card {card} asks: it is a research card. This session is in the ocnus space `{space}`.

Use the sdlc-research skill. It records a hand-off with `ocnus task handoff {space} {card}` each time the step ends or pauses, as the skill describes. Record each one before you go on: the hand-offs are how I see how the step went. You are driving this run, so act on the `status` you recorded:

- `needs-human`: wait for my answer. When it comes, record my answer as the skill describes, then carry on with the same skill. If I say "brief" or `/brief` while you wait, it is not my answer: give the brief, as the brief skill describes, record nothing, then ask the same question again. When my answer is `Something else / dismiss`, I have turned down every option, to tell you in this chat what I want instead: record it as `answer: Something else / dismiss`, as the skill describes, then ask nothing, record no other hand-off and run nothing, and wait for me to type here. What I type next is my answer: record it, as the skill describes, then carry on with the same skill. If I say "brief" or `/brief` in that wait, give the brief, record nothing, and wait again, without asking the question again.
- `done`: it is recorded with `next: merged` once I close the card, which is where the card ends. ocnus moves the card to Done, or to Canceled when I said to cancel it, and puts this session away once your turn ends, so say what you have to say in that turn, and ask nothing after it.
- `failed`: stop there.

A research card has no write-up, no build phase and no pull request: run no other sdlc skill, and don't start a task for it.

Do every step yourself, in this session. Don't hand a step to a subagent.
