# Tasks: quick cards

A card with a one- or two-line change can take the quick path, which writes it up in one short step in place of define, plan and breakdown:

```sh
ocnus task new my-space ABC-122 --quick
```

A card can name the quick path in Linear too, with the `quick` label of a label group called `Flow`, which you put on it when you make the card or groom it.
For a card with that label, `task new` without `--quick` takes the quick path as `--quick` gives it, and so does Start in the card list and in the Cards panel, which runs it (see [The `quick` label](#the-quick-label)).
`ocnus linear new <space> --flow quick` makes a card with that label on it, and the Brainstorm chat makes a card so when you ask for the quick path (see [Tasks: the Brainstorm chat](the-brainstorm-chat.md)).
`task new --quick` puts that label on a card that has none, so that the card shows in Linear the path it took, as one you labelled does.

`task new --quick` opens the card's write-up tab, as `task new` does, with the `ocnus-write-up` phase profile on the `write-up` profile's model and effort, and the agent there runs the `sdlc-quick` skill, the quick step.
It takes the quick path only for a card that passes all five quick tests:

1. The change is in one repo.
2. It adds no command, setting or schema.
3. It has at most two Done when items.
4. It can be said in one sentence.
5. The existing tests cover it, or one new test case does.

Such a card gets its type label, a Specification with one line of Why and one or two Done when items, and a Plan with one Changes line and one Tests line, each folded below the card's description, as define and plan write them.
It gets no Breakdown: the agent neither slices it nor looks for the cards it waits on.

Then the agent asks you one question, which `ocnus task asks` lists as an approval, with three answers:

- `approve and start` records your approval, moves the card in Linear to its team's first not-started status (Todo in Lab), and runs `task start`, as the approval at breakdown does.
  A team's map can change where the card goes then, and move it once the agent asks you this question, as at breakdown (see [Setting up a machine: team moves](../setting-up/team-moves.md)).
  The build phase then runs refresh, build, review and pr on the short Specification and Plan, as for any approved card.
- `take the full write-up instead` has the agent write the card up in full in the same tab, with the full Specification and Plan in place of the short ones.
- `change something` has the agent write the short sections again and ask again, or go on with the full write-up when the changed card fails a quick test.

No setting approves a quick card: with the breakdown approval off too, the agent asks and waits for your answer.
`task handoff` records the quick step's hand-off to start only right after your answer to its question, and `task log` lists the quick step, with its question, your answer and its cost, and shows the approval as yours.

Only you choose the quick path, with `--quick` or the label, before the card's write-up starts.
`task new` with neither gives the card the full write-up, however small it is.
No step hands a card on to the quick step, and none sets, changes or removes a card's label in the `Flow` group.
`task handoff` refuses define's hand-off to the quick step, so that no agent can take a card there once its write-up has started.

A card that fails a quick test gets the full write-up straight away, in the same tab, as `task new` without `--quick` gives it, and the agent's hand-off says which test failed and why.
The full write-up follows its own rules from there, so with the breakdown approval off, the setting can approve such a card at breakdown (see [Tasks: the approval](approving.md)).
`--quick` on a card with the `research` label of the `Flow` group, or typed `research`, takes the quick path, whose step gives the card a type of its own, and `--quick` with `--research` is refused, since the research step comes before the full write-up, whose place the quick path takes (see [Tasks: research before the write-up](research-cards.md)).

The build step never grows a quick card's change on its own.
It tells a quick card by its log, where the card's latest `done, then start` row is the quick step's.
When it finds that the change needs more than the Plan's Changes line and Tests line say, such as a second file, a change in another repo or a new command, it stops before it makes any change they don't cover and asks you, with two answers:

- `carry on` has it build the larger change in the same task.
- `write it up fully` has the card written up in full, as `task new` without `--quick` writes one up.
  The build step records `build` `done, then define`, which `task handoff` takes only for a quick card, and runs `ocnus task new`, which opens a new write-up tab.
  There define and plan write the full Specification and Plan in place of the short ones, and the approval at the end of that write-up starts a new task.
  Once the build agent's turn has ended, `task close --task` ends its session, throws the card's task away, with its worktrees, its branch in each repo and its folder, and closes the task's tab (see [Tasks: `task close`](task-close.md)).

Nothing of a task that is thrown away may have been pushed, but to its wip ref, `refs/ocnus/wip/<branch>`, where each hand-off of the build phase pushes its commits, and which `task close --task` deletes from origin with the task.
`task new` checks that first, and stops before it opens a tab, saying why, when a worktree of the task is locked, is not on the task's branch, or is on a branch that has an upstream or is on origin.

## The `quick` label

ocnus makes no labels, so make the `Flow` group and its `quick` label by hand in Linear, as the `Type` group and its labels are made (see [Tasks: the skills and Linear](the-skills-and-linear.md)):

1. In Linear's settings, open the labels of the card's team, or the workspace's labels, to have them in every team.
2. Make a label group called `Flow`.
3. Make a label called `quick` in that group.

The same group holds the `research` label, which starts a card at the research step instead, so make it there too to research cards before they are written up (see [Tasks: research before the write-up](research-cards.md)).

Then put the `quick` label on a card to have `task new` take the quick path for it.
`ocnus linear new <space> --flow quick` puts it on a card as the card is made, and makes no card, saying how to make them, when neither the team nor the workspace has a `quick` label in a `Flow` group.
`--flow` takes `quick` or `research`, and `--flow research` puts the `research` label on in its place, the same way.
`task new` reads the label from the answer it asks Linear for anyway, which gives the card's type too, so it asks nothing more to read it.
Only the label in the `Flow` group counts: a `quick` label outside it, or in another group, decides nothing.

`task new --quick` puts the label on a card that has no label in the `Flow` group, in Linear, with your saved key, once every check that can stop it has passed and before the agent starts.
So the card shows the path it took, as one you labelled does, and no agent ever sets or changes the label.
It finds the label as `linear type` finds a type, the team's or else the workspace's, adds it alone, so that the card's other labels stay, and reads back what Linear saved.
A card that has a label in the `Flow` group already is left as it is.
The card's `new` row says so, with `Put the quick label of the Flow group on the card.` at the end of its summary.

- **A card its build step handed back for the full write-up** is written up in full by the `task new` that follows, whatever its label says.
  So is it by each `task new` run again before you approve that write-up, as when its tab was closed: only the task your approval starts ends the hand-back.
- **A card that has a Specification, a Plan or a Breakdown already** is refused by the quick step, which changes nothing and says to start it again with `task new` without `--quick`, which writes it up in full, as below.
- **A card typed `research`** with the label is refused by a plain `task new` before anything is made, since the type and the label ask for different paths: `task new` names the label, says to run it with `--research` or with `--quick`, and changes nothing.
  Once the quick path has been taken for the card, the label and the type are both set aside, and a plain `task new` writes it up in full.
- **A card that fails a quick test** gets the full write-up, as any card does, and keeps its label.
  So does one you take to the full write-up instead of approving it on the quick path.
- **Once the quick path has been taken for a card**, its label is set aside until the approval at the end of its write-up starts its task: each `task new` without `--quick`, as when its tab was closed, writes it up in full, whatever its label says.
  That holds however the quick step ended: it handed the card on to the full write-up, it asked you and its tab was closed, it refused the card, or its tab was closed before it recorded anything.
  So the quick step never refuses a card for the sections it or the full write-up has made, and only `--quick` runs it again.
  So is the label once the card's research step has handed it on to define, as for a card started with `--research`, and a plain `task new` writes it up in full (see [Tasks: research before the write-up](research-cards.md)).
- **When `task new` cannot read the card's labels**, with no Linear key saved, a key Linear rejects or Linear out of reach, the label decides nothing, so the card takes the full write-up, or the quick path with `--quick`.
- **When `task new --quick` cannot put the label on the card**, with no Linear key saved, a key Linear rejects or that can only read, Linear out of reach, or no `quick` label in a `Flow` group, the team's or the workspace's, the card takes the quick path all the same.
  A note on the terminal and the flags of the card's `new` row both say the label was not written and why, and for a team with no `Flow` group, how to make it, as above.
- **The card's `new` row in `task log` says which path it took and what decided it**, why the card's labels could not be read, when they could not, and why the quick label was not written, when `--quick` could not write it (see [Tasks: `task log`](task-log.md#the-new-row)).
