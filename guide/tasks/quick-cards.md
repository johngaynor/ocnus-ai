# Tasks: quick cards

A card with a one- or two-line change can take the quick path, which writes it up in one short step in place of define, plan and breakdown:

```sh
ocnus task new my-space ABC-122 --quick
```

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

`task new` without `--quick` takes the quick path too, for a card that looks small enough.
Its first step, define, judges the five quick tests from the card's text and the space's doc, before it sets the card's type, and hands a card that looks quick on to the quick step in place of defining it, which `task log` shows as define `done, then quick`.
The quick step then goes as above: it applies the tests again, with the code read, writes the short sections and asks you the one question, so your `approve and start` both takes the quick path and approves the card.
With the breakdown approval off too, such a card waits for your answer, where the setting could have approved it at breakdown.
Define offers the quick path once: a card the quick step then refuses, or that you take to the full write-up, is written up in full, and is not offered it again.

A card that fails a quick test gets the full write-up straight away, in the same tab, as `task new` without `--quick` gives it, and the agent's hand-off says which test failed and why.
The full write-up follows its own rules from there, so with the breakdown approval off, the setting can approve such a card at breakdown (see [Tasks: the approval](approving.md)).
`--quick` is refused on a card typed `research`, which asks a question and has no write-up (see [Tasks: research cards](research-cards.md)).

The build step never grows a quick card's change on its own.
It tells a quick card by its log, where the card's latest `done, then start` row is the quick step's.
When it finds that the change needs more than the Plan's Changes line and Tests line say, such as a second file, a change in another repo or a new command, it stops before it makes any change they don't cover and asks you, with two answers:

- `carry on` has it build the larger change in the same task.
- `write it up fully` has the card written up in full, as `task new` without `--quick` writes one up.
  The build step records `build` `done, then define`, which `task handoff` takes only for a quick card, and runs `ocnus task new`, which opens a new write-up tab.
  There define and plan write the full Specification and Plan in place of the short ones, without offering the quick path again, and the approval at the end of that write-up starts a new task.
  Once the build agent's turn has ended, `task close --task` ends its session, throws the card's task away, with its worktrees, its branch in each repo and its folder, and closes the task's tab (see [Tasks: `task close`](task-close.md)).

Nothing of a task that is thrown away may have been pushed.
`task new` checks that first, and stops before it opens a tab, saying why, when a worktree of the task is locked, is not on the task's branch, or is on a branch that has an upstream or is on origin.
