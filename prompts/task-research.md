Research Linear card {card}, then write it up so that it is ready to build. This session is in the ocnus space `{space}`.

Start with the sdlc-research skill, which answers the question on the card and asks me which of the things it finds to do. Each skill ends by recording a hand-off with `ocnus task handoff {space} {card}`, as the skill describes. Record each one before you start the next skill, even though you carry straight on: the hand-offs are how I see how each step ended. You are driving this run, so act on the `status` you recorded:

- `done`: go straight on to the step in `next`, without waiting for me. `define` is the sdlc-define skill, which writes the card up from the things I approved, `plan` is the sdlc-plan skill and `breakdown` is the sdlc-breakdown skill. `merged` means I have closed the card, as when I approved none of the things the research found, which ends it there: ocnus moves the card to Done, or to Canceled when I said to cancel it, and puts this session away once your turn ends, so say what you have to say in that turn, and ask nothing and run nothing after it.
- `needs-human`: wait for my answer. When it comes, record my answer as the skill describes, then carry on with the same skill. If I say "brief" or `/brief` while you wait, it is not my answer: give the brief, as the brief skill describes, record nothing, then ask the same question again.
- `failed`: stop there. Don't start the next skill.

If I ask for a change when I'm approving, sdlc-breakdown tells you which skill makes it. When that skill hands off, go back to sdlc-breakdown, not on to `next`. When I send the card back to research, sdlc-breakdown has you run sdlc-research again, then sdlc-define and sdlc-plan, which rewrite their sections from what I approve then: go back to sdlc-breakdown once sdlc-plan hands off, or stop when sdlc-research hands off with `next: merged`, which ends the card.

Do every step yourself, in this session. Don't hand a step to a subagent.

The research step runs code only in the card's task, which ocnus made under the space's `tasks/` folder: a worktree of each of the space's repos, on no branch. This session starts in the space's folder, so reach the task by its path. ocnus throws the task away once the card is approved or closed.

sdlc-breakdown asks me to approve the card, and approving it starts its build phase. With the breakdown approval off (`ocnus approval --breakdown off`), sdlc-breakdown approves a card it has no doubt about by itself, without asking me, and asks me only about one it has a doubt about. The research step asks me which things to do whether the approval is on or off. When sdlc-breakdown hands off with `next: start`, the card is approved, and the work starts with:

    ocnus task start {space} {card}

It names the branch from the type you set on the card and from its title. If the card was sliced, run it once for each slice that needs no other, with that sub-issue's ID in place of {card}. sdlc-breakdown's Start the build phase says which, and what to do when one stops. Run it yourself as soon as the card is approved, by me or by the setting. When a card that blocks it, or the card it was sliced from, is not done yet, it holds the card and makes nothing: tell me which cards it named, and that ocnus's watch starts the card once they are done. When sdlc-breakdown says to give the card's type and title, add `--type` and `--title` to the command, as the skill shows, whether you run it or give it to me.
