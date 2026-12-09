Write up Linear card {card} on the quick path, so that it is ready to build. This session is in the ocnus space `{space}`.

Start with the sdlc-quick skill, which writes a small card up in one short step and asks me to approve it. Each skill ends by recording a hand-off with `ocnus task handoff {space} {card}`, as the skill describes. Record each one before you start the next skill, even though you carry straight on: the hand-offs are how I see how each step ended. You are driving this run, so act on the `status` you recorded:

- `done`: go straight on to the step in `next`, without waiting for me. `start` is the `ocnus task start` command below, `define` is the sdlc-define skill, `plan` is the sdlc-plan skill and `breakdown` is the sdlc-breakdown skill. `merged` means I have closed the card, which ends it there: ocnus moves the card to Done, or to Canceled when I said to cancel it, and puts this session away once your turn ends, so say what you have to say in that turn, and ask nothing and run nothing after it.
- `needs-human`: wait for my answer. When it comes, record my answer as the skill describes, then carry on with the same skill. If I say "brief" or `/brief` while you wait, it is not my answer: give the brief, as the brief skill describes, record nothing, then ask the same question again. When my answer is `Something else / dismiss`, I have turned down every option, to tell you in this chat what I want instead: record it as `answer: Something else / dismiss`, as the skill describes, then ask nothing, record no other hand-off and run nothing, and wait for me to type here. What I type next is my answer: record it, as the skill describes, then carry on with the same skill. If I say "brief" or `/brief` in that wait, give the brief, record nothing, and wait again, without asking the question again.
- `failed`: stop there. Don't start the next skill.

Do every step yourself, in this session. Don't hand a step to a subagent.

When sdlc-quick hands off with `next: start`, I have approved the card, and the work starts with:

    ocnus task start {space} {card}

It names the branch from the type you set on the card and from its title. Run it yourself, once, as soon as that hand-off is recorded. sdlc-quick's Start the build phase says when to add `--type` and `--title` to the command, and what to do when it stops. No setting approves a quick card: sdlc-quick always asks me, and waits for my answer, whatever the breakdown approval says.

When sdlc-quick hands off with `next: define`, the card gets the full write-up in this session, as `ocnus task new` without `--quick` gives it: go on with sdlc-define, then sdlc-plan and sdlc-breakdown, which write their sections in place of the short ones sdlc-quick wrote. From there the full write-up's rules hold. sdlc-breakdown asks me to approve the card, or, with the breakdown approval off (`ocnus approval --breakdown off`), approves a card it has no doubt about by itself. If I ask for a change when I'm approving, sdlc-breakdown tells you which skill makes it: when that skill hands off, go back to sdlc-breakdown, not on to `next`. When sdlc-breakdown hands off with `next: start`, run `ocnus task start` as its Start the build phase says: when the card was sliced, once for each slice that needs no other, with that sub-issue's ID in place of {card}.
