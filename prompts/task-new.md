Write up Linear card {card} so that it is ready to build. This session is in the ocnus space `{space}`.

Start with the sdlc-define skill. Each skill ends by recording a hand-off with `ocnus task handoff {space} {card}`, as the skill describes. Record each one before you start the next skill, even though you carry straight on: the hand-offs are how I see how each step ended. You are driving this run, so act on the `status` you recorded:

- `done`: go straight on to the step in `next`, without waiting for me. `plan` is the sdlc-plan skill, `breakdown` is the sdlc-breakdown skill and `quick` is the sdlc-quick skill, which always asks me to approve the card itself. `merged` means I have closed the card, which ends it there: ocnus moves the card to Done, or to Canceled when I said to cancel it, and puts this session away once your turn ends, so say what you have to say in that turn, and ask nothing and run nothing after it.
- `needs-human`: wait for my answer. When it comes, record my answer as the skill describes, then carry on with the same skill. If I say "brief" or `/brief` while you wait, it is not my answer: give the brief, as the brief skill describes, record nothing, then ask the same question again.
- `failed`: stop there. Don't start the next skill.

If I ask for a change when I'm approving, sdlc-breakdown tells you which skill makes it. When that skill hands off, go back to sdlc-breakdown, not on to `next`.

Do every step yourself, in this session. Don't hand a step to a subagent.

sdlc-breakdown asks me to approve the card, and approving it starts its build phase. With the breakdown approval off (`ocnus approval --breakdown off`), sdlc-breakdown approves a card it has no doubt about by itself, without asking me, and asks me only about one it has a doubt about. When it hands off with `next: start`, the card is approved, and the work starts with:

    ocnus task start {space} {card}

It names the branch from the type you set on the card and from its title. If the card was sliced, it takes a sub-issue's ID in place of {card}. sdlc-breakdown's Start the build phase says which, and what to do when it stops. Run it yourself as soon as the card is approved, by me or by the setting. When a card that blocks it, or the card it was sliced from, is not done yet, it holds the card and makes nothing: tell me which cards it named, and that ocnus's watch starts the card once they are done. When sdlc-breakdown says to give the card's type and title, add `--type` and `--title` to the command, as the skill shows, whether you run it or give it to me.

sdlc-define hands a card that looks small enough on to the quick path, with `next: quick`, in place of defining it. sdlc-quick then writes the card up in one short step and asks me once to approve it. No setting approves a quick card: sdlc-quick always asks me, and waits for my answer, whatever the breakdown approval says. When sdlc-quick hands off with `next: start`, I have approved the card: run `ocnus task start {space} {card}` yourself, once, as soon as that hand-off is recorded. sdlc-quick's Start the build phase says when to add `--type` and `--title` to the command, and what to do when it stops. When sdlc-quick hands off with `next: define`, the card gets the full write-up instead: go on with sdlc-define, which writes the card up in full without offering the quick path again, then sdlc-plan and sdlc-breakdown.
