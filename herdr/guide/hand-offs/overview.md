# Hand-offs

Each step of the write-up phase ends by handing off: which step it was, how it ended (`done`, `needs-human` or `failed`) and what comes next.
Breakdown, the last of them, hands off `done` with `start` next once you approve the card, or once the setting does, with the breakdown approval off (see [Hand-offs: the setting's approvals](setting-approvals.md)): the next step is `ocnus task start`, which the agent runs as soon as the card is approved.
Recording that hand-off moves the card in Linear to its team's first not-started status (Todo in Lab, Ready for Dev in PHY), and each of its sub-issues with it, by its own team's statuses.
What happened to each card is said on stderr; when one cannot be moved, the hand-off is still recorded, the note names each card that was not moved and why, and the agent tells you.
Each card that was not moved is added to the hand-off's flags too, after any the agent gave, so `task log` shows it under the breakdown row, as `flags:`; an approval that moves every card adds nothing.
The build phase hands off too.
Its first step is the refresh step, which the `sdlc-refresh` skill runs in a started task: it hands off as `refresh`, `done` with `build` next, once the Plan is checked against what has merged since it was written.
When it rewrote the Plan, its flags start with `Rewrote the Plan:` and say what changed, and each pull request repeats them.
When a Done when item would have to change, it asks you instead, as `needs-human`, and changes nothing on the card until you answer.
The build step after it, which the `sdlc-build` skill runs, hands off as `build`, `done` only when the tests pass, with `review` next.
So does the review step after it, which the `sdlc-review` skill runs: it hands off as `review`, `done` with `pr` next when every Done when item is met, or with `build` next, naming each item that is not.
Each of its `done` hand-offs has a `risk:` line, `high`, `normal` or `low`: the tier it set from the files the change touches and the sensitive paths of the repo's `REVIEW.md` (see [Tasks: a repo's `REVIEW.md`](../../../guide/tasks/review-md.md)), which `task log` shows under its row and `task report` gives for each merged card.
`task handoff` refuses the line on any other block, and with any other value.
Each of its `done` hand-offs gives the round's findings on a `findings:` line too, each as `<Grade> <repo>: <class of bug>`, separated by ` | `, as in `findings: Important ocnus: unquoted variable`, which `task log` shows under its row and `task findings` lists for the cards after it (see [Tasks: `task findings`](../../../guide/tasks/task-findings.md)).
`task handoff` refuses that line on any other block too, and an item that is not a grade, a repo and a class of bug.
Once it has sent the work back, it asks you instead, as `needs-human`, whether to build again.
With the rebuild approval off, the setting sends the work back the second and the third time without asking, on a `done` block with an `approved: setting` line (see [Hand-offs: the setting's approvals](setting-approvals.md)).
When the card's team maps the move of either, built for the build step's `done` and reviewed for the review step's `done` with `pr` next, recording that hand-off moves the card to the status the map names, or leaves it where it is at `leave`, and says so on stderr; with no map, it moves no card and asks Linear nothing (see [Setting up a machine: team moves](../../../guide/setting-up/team-moves.md)).
The same goes for written-up, the move of the hand-off that asks you to approve the card, breakdown's `needs-human` or the quick step's, which moves the card alone; and at approved, the approval's hand-off moves the card and each of its sub-issues by its own team's map, and by ocnus's own rule, as above, when its team maps nothing for it.
A card that was not moved, such as for a name its team no longer has, is added to the hand-off's flags, as at the approval.
So does the pr step after that, which the `sdlc-pr` skill runs: it hands off as `pr`.
Before it first pushes the task's branch, it merges the default branch in, never by a rebase, when that has moved on since the task started, settles any conflict and runs on the merge the test areas the card's files map to, so that each pull request opens with no conflict.
When the default branch has not moved, it runs no tests on the branch as it is, since the review step's run on that tree stands.
It never runs the whole suite, which the pull request's checks run on GitHub.
After a merge with conflicts it pushes nothing yet, and hands off `done` with `review` next: the review step checks the merge and hands back to `pr`, and the pull request's description names the files that conflicted and what the fix changed.
A fix that the run on a merge needed goes to the review step the same way.
A test that fails the same way on the default branch was broken before the card: it fixes nothing for it, and asks you, as `needs-human`, whether to let it stand.
It asks you, as `needs-human` naming the repo, the branch and the files in conflict, only when the tests cannot be made to pass or a resolution would change what a Done when item says, and pushes nothing in any repo until you answer.
Once every pull request for the card is open, it moves the card in Linear to its team's last started status (In Review) with `ocnus linear move <card> review`; in a team with one started status the card stays in it.
When the card's team maps that move, prs-open, the card goes to the status the map names instead, or stays where it is at `leave`.
When the card cannot be moved, it still goes on, and says so, and why, in its hand-offs.
With the pull requests open it waits for their checks, as `checking`, with a summary alone, which asks you nothing, and runs no watch of its own.
Once every check on each of them has passed, ocnus's watch asks you to merge them itself, as `needs-human` with their links and the agent's summary, and your answer resumes the agent; while a check still runs, you are not asked (see [Tasks: ocnus's watch on the merges](../../../guide/tasks/merge-watch.md)).
In a repo whose pull requests run no checks, the watch wakes the agent once none has run for 3 minutes, and the agent says in each description that the whole suite was not run on its work, then asks you itself.
You don't have to tell it they have merged.
A change you ask for in the tab instead goes on the task's branch and into the same pull requests, and it waits for their checks as `checking` again.
Telling it they have merged has it record your answer and wait as `needs-human` again, saying that ocnus's watch records the merge within a minute; it records no merge itself.
Once GitHub says every pull request for the card has merged, ocnus's watch on the merges (see [Tasks: ocnus's watch on the merges](../../../guide/tasks/merge-watch.md)) records that as your answer, `answered`, so the log shows how long the pull requests waited on you, and then `done` with `merged` next.
Recording that hand-off moves the card in Linear to its team's first completed status (Done), whatever recorded it.
A card that is done or canceled already stays as it is.
For a slice, it then moves the card it was sliced from to Done too, once every one of that card's sub-issues is closed; while any is open, that card stays where it is and the note names the open ones.
When the card's team maps that move, merged, each card goes to the status its own team's map names instead, such as Ready to Deploy, or stays where it is at `leave`; for a card it was sliced from, of a team with a map, a slice whose merge is recorded counts as closed, and once none is open that card's own merge is recorded too, a row of its own, whose step is merged, that the log shows as merged with no time of its own (see [Setting up a machine: team moves](../../../guide/setting-up/team-moves.md)).
With archiving on (see [Setting up a machine: archiving](../../../guide/setting-up/archiving.md)), it then archives the card in Linear, and every other done, canceled or duplicate card of the space's teams, a sliced card with its slices once all of them are closed; a card that is not archived is a note naming it and why, and the hand-off is recorded either way.
When a pull request is closed without merging, ocnus's watch wakes the agent, which records that as the answer and asks you whether to stop, and the card is not moved.
When one is in conflict with its default branch, ocnus's watch wakes the agent, which records that the same way and brings it up to date without asking you: it merges the default branch in, never by a rebase, fixes what the tests find, but for a test that fails the same way on the default branch, which it asks you about first, then commits the merge and hands off `done` with `review` next.
The review step checks each Done when item again, with the merge, and hands back to `pr`, which pushes only the branch that moved, never forced, adds a **Brought up to date:** line to its pull request's description, with the files that conflicted and what the fix changed, rewrites a step of Try it the merge altered in every open pull request of the card, and waits for the checks on the merge as `checking` again, before ocnus's watch asks you to merge.
It asks you about a conflict, as `needs-human` naming the pull request and the files in conflict, only when the tests cannot be made to pass or the fix would change what a Done when item says, and pushes nothing until you answer.
What happened to the card is said on stderr, so the block printed is the one recorded; when the card cannot be moved, the hand-off is still recorded, and the note says why.
Right after the merge, ocnus's watch finishes the task with `ocnus task finish` (see [Tasks: `task finish`](../../../guide/tasks/task-finish.md)): its worktrees, its branch in each repo and its folder go, and then its tab closes.
When that would lose work, it removes nothing, and the watch leaves the task as it is, with everything it named on the merge's flags.
Then the watch starts the cards the merged card was blocking that are ready (see [Tasks: the chain](../../../guide/tasks/the-chain.md)).
A pull request closed without merging finishes nothing either: the agent asks you whether to stop.
When it cannot push or open a pull request, such as when `gh` is not signed in or a repo has no remote, it hands off `failed` with the reason.
`merged` is where a card ends: it is only ever next, and `task handoff` refuses it in the `step:` line, which names the step a hand-off is for.
It does the same with `start`, since only `task start` records that step.
A card researched before its write-up starts with a step of its own, `research`, which hands on to `define` once you have chosen which of the things it found to do, or to `merged` once you close the card, and `task log` tells that end as closed (see [Tasks: research before the write-up](../../../guide/tasks/research-cards.md)).
So do define, plan and breakdown once you tell the write-up agent that the card is done, as when other cards have built what it asks: the card moves to Done, `task log` tells that end as closed too, and its session is put away by itself (see [Hand-offs: cards closed before they are built](closed-cards.md)).
When you tell the write-up agent to cancel the card instead, at research or at a write-up step after it, the end carries `closed: canceled`, and the card moves to Canceled, never to Done.
The agent records each hand-off itself, with the block on stdin:

```sh
ocnus task handoff <space> <card> <<'EOF'
step: define
status: done
next: plan
summary: Set the type to fix. The Specification has six Done when items.
EOF
```

```sh
ocnus task log <space> [<card>]
```

You see what waits on you, and answer it, with two more:

```sh
ocnus task asks <space> [--json]
ocnus task answer <space> <card> <question> <answer>
```

- **The command holds the rules.**
  It refuses a block with a missing line, an unknown status or step, a line that doesn't belong to that status, or a value that runs onto a second line, and says what to fix.
  A block from an agent that started before the step's line was called `step:` is refused once, with `step:` to write in its place.
  Run it with no block to see the rules.
- **It is a command because wording wasn't enough.**
  An agent going from one skill straight into the next writes nothing in between, but it does run commands.
