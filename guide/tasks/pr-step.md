# Tasks: the pr step

Then the pr step.
`sdlc-pr` reads the Review on the card and opens nothing unless every item in it is met or left to you.
Before it pushes anything, it checks with `ocnus pr check` that GitHub's command line tool is signed in and that each repo the work changed has an `origin` GitHub knows; when one is not, it hands off `failed` with the reason and what to run, and pushes nothing.
For a stacked slice whose slice below has no pull request open yet, it pushes nothing and records a wait, `waiting`, which asks you nothing, and ocnus's watch resumes it once that pull request is open, or the slice below has merged, when the step runs from the top (see [Tasks: stacking slices](stacking-slices.md)).
When the slice below has failed, or has no task on this machine, so that its pull request may never open, it asks you what to do instead, at that check or once the watch resumes it for it.
Then, in each repo whose branch has commits ahead of its default branch, and no other, it brings the task's branch up to date before GitHub has it, so that each pull request opens with no conflict.
When the default branch has commits the task's branch lacks, it merges them in, never by a rebase, settles each conflict, keeping both what the card's work does and what the default branch has done since, and runs on the merge only the test areas the card's files map to, pushing nothing while a test fails; a branch that holds everything already gets no merge and no tests, since the review step's run on that tree stands.
A stacked slice's branch is taken the same way, as `task restack` left it, and runs the areas only when `task restack` brought in a change below since the review step's run (see [Tasks: stacking slices](stacking-slices.md)).
After a merge with conflicts, it pushes nothing yet: it hands off `done` with `review` next, and the review step checks each Done when item again with the merge before it hands back to `pr`.
When the run on a merge finds a test failing, it fixes it and commits the fix, then hands off the same way, so that the review step checks the fix before anything is pushed.
A test that fails the same way on the default branch was broken before the card: it fixes nothing for it, and asks you, as `needs-human`, whether to let it stand, pushing nothing in any repo until you answer.
After a merge with none, it goes straight on.
The pr step never runs the whole suite: where the build step's rule would pick it, as for a file that needs it, it runs no tests, and leaves the suite to the pull request's checks, and after a merge with conflicts to the review step (see [Tasks: test areas](test-areas.md)).
It asks you, as `needs-human` naming the repo, the branch and the files in conflict, only when it cannot get the tests to pass or when a resolution would change what a Done when item says, and pushes nothing in any repo until you answer.
Then it pushes the task's branch, never forced, and opens a pull request into the default branch with `ocnus pr open`, by the repo's own rules and pull request template, and reads it back with `ocnus pr view` (see [Tasks: `ocnus pr`](pr-commands.md)).
Each one links the card and says, for each Done when item, how the review step showed it and what is left to you, and, after a merge with conflicts, which files conflicted and what the fix changed.
Each one opens, straight after the card link and above the Done when items, with a **Try it:** walkthrough of the whole card, end to end in one pass, the same in every repo's pull request, which the agent writes from the diff and the Review.
It gives a start state first, saying how to get onto the change after the merge and on the task's branch before it, and anything to set up, then numbered steps, each with the exact command or click and what you should see after it.
Each step is marked **Ran.**, when the agent ran that step in its build step or its review step and saw that result, or **From the code.**, so that a step no one ran never reads as checked: a test that covers the step does not make it **Ran.**
A change with nothing to see, such as a refactor or a chore, has one line in its place, which says so and names what should behave the same.
Each one has a **Risk:** line, with the tier the review step set and the paths that set it, which on a high-tier change names the sensitive files and asks you to read their diff in full (see [Tasks: a repo's `REVIEW.md`](review-md.md)).
Each one has a **How to revert:** line too, with the revert of its merge and anything a revert alone does not undo, such as a release published, a file written on machines or a change made in Linear, or that the revert undoes it all.
When the refresh step rewrote the Plan, each one says so, and what changed in it, under **Plan refreshed:**, so that you never review the code against a Plan you have not seen.
Once every one is open, it moves the card in Linear to In Review, the team's last started status, with `ocnus linear move <card> review`; in a team with one started status the card stays in it.
When the card's team maps this move, prs-open, the card goes to the status the map names instead, or stays where it is at `leave` (see [Setting up a machine: team moves](../setting-up/team-moves.md)).
When the card cannot be moved, it says so, and why, and goes on.

Then it waits for the checks on them, as `checking`, with a summary alone, which asks you nothing, and runs no watch of its own.
ocnus's watch asks you to merge them only once every check on each of them has passed, on its newest commit, so you are never asked to merge work whose check may yet fail.
It records the question itself, `needs-human` with their links and the agent's summary, while the agent is not at work in the tab, and your answer resumes the agent, as any answer does.
The agent ends each such summary with Try it in short form, on one line, so you see the walkthrough where you approve the merge, and not only on GitHub, and each merge question the agent asks itself carries it too.
While a check still runs, you are not asked.
The pr step waits for the checks the same way after each push it makes: after a change you asked for, after a stacked slice is brought up to date with no conflict, and after the fix for a check that failed, so the merge is asked for again only once the checks on the new commit have passed.
In a repo whose pull requests run no checks, the whole suite never runs on the work, since the pr step runs only the test areas the card's files map to.
Once no check has run on a pull request's newest commit for 3 minutes, while every check on the others has passed, ocnus's watch wakes the agent, which adds a line under **No whole run:** to its description, saying that the whole suite was not run on its work and naming the areas that did run, then asks you to merge itself.
Merge each one on GitHub yourself, or have `ocnus task answer <space> <card> <question> merge` merge them (see [Tasks: `task answer`](task-answer.md)); you don't have to tell the agent.
ocnus's watch on the merges (see [Tasks: ocnus's watch on the merges](merge-watch.md)) asks GitHub every minute, however long the pull requests have been open, whatever the agent is doing, so a merge is seen within a minute or so.
Once every one has merged, it records the merge, as your answer, so `task log` shows how long the pull requests waited on you, then `done` with `merged` next, which ends the card, and finishes the task: `task log` shows the card as merged, and recording it moves the card to Done in Linear, as your approval moved it to Todo, `task start` moved it to In Progress and opening the pull requests moved it to In Review.
A sliced card follows its slices: the first slice's `task start` moves it to In Progress, and a slice's merge moves it to Done once every one of its sub-issues is closed (done, canceled or a duplicate).
While any is still open it stays where it is, and the note says so, such as `ABC-100 stays in In Progress: 2 of its 3 slices are still open (ABC-123, ABC-124)`.
It is checked only when a slice's merge is recorded, so one whose last open slice is canceled or closed by hand stays for you to move.
When the card's team maps this move, merged, recording the merge moves the card to the status the map names instead, such as Ready to Deploy, or leaves it where it is at `leave`, and a sliced card of a team with a map counts a slice whose merge is recorded as closed, and has its own merge recorded once none is open (see [Setting up a machine: team moves](../setting-up/team-moves.md)).
Each move picks the team's own status of that kind, or the one its team's map names, goes only forward, never touches a card that is done or canceled, and needs your Linear key to have Write permission.
A move that cannot be made is a note saying why, and the step goes on.
With archiving on (`ocnus linear archive on`, see [Setting up a machine: archiving](../setting-up/archiving.md)), recording the merge then archives the card in Linear, and every other done, canceled or duplicate card of the space's teams.
A slice or a sliced card is archived with its family once all of it is closed, so the merge that closes a parent archives it with all its slices, and a family with a card still open stays as it is.
A card that is not archived never stops the merge either: the note names it and says why, such as no key saved, a key that cannot write, Linear out of reach, a card that is not closed, or a parent with slices still open.
The first call Linear refuses or cannot answer ends the archiving, and the next merge goes on with it.
Telling the agent in the tab that they have merged has it record your answer and ask again, saying that ocnus's watch records the merge within a minute; it checks nothing itself, records no merge and runs no `task finish`.
When one is closed without merging, ocnus's watch wakes the agent, which asks you whether to stop.
No agent merges a pull request.

When the default branch moves on after a pull request has opened, and the pull request comes to conflict with it, ocnus's watch wakes the agent, which brings it up to date without asking you.
It merges the default branch into the task's branch, never by a rebase, runs the test areas the card's files map to, fixes what they then find, but for a test that fails the same way on the default branch, which it asks you about first, and commits the merge, and the review step checks each Done when item again and revises the card's Review.
Then it pushes, never forced, adds a line under **Brought up to date:** to the pull request's description, saying which files conflicted and what the fix changed, and waits for you again.
When the fix alters what a step of Try it tells you to do or see, it rewrites that step in every open pull request of the card.
A pull request with no conflict gets no push.
One that is only behind its default branch, which the default branch blocks until it is up to date, as `main` does in ocnus's own repo, needs nothing of the agent: ocnus's watch has GitHub merge the default branch into it, and takes that merge into the task's worktree, without waking the agent (see [Tasks: ocnus's watch on the merges](merge-watch.md)).
Woken to make a change you asked for, or to settle a conflict, before the watch has taken such a merge, the agent takes it first, with [`task take`](task-take.md), so that its push goes through without a force.
It asks you, as `needs-human` naming the pull request and the files in conflict, only when it cannot get the tests to pass or when the fix would change what a Done when item says, and pushes nothing until you answer.

To have something changed instead of merging, say what in the tab, or with `task answer` in your own words.
The agent makes the change on the task's branch, with its test, runs the test areas the files it changed map to, then commits and pushes it, never forced, so the pull request shows it, and adds it to the pull request's description.
When the change alters what a step of Try it tells you to do or see, it rewrites that step in every open pull request of the card too, not only the one the change went into, so that each description and the next merge question walk through the work as it is after the change.
Then it waits for the checks on the change, and once they have passed ocnus's watch asks you again, so `task log` shows `pr` `checking`, then another `pr` `needs-human`, after your answer.
A change that would alter what you approved on the card, such as a Done when item or a new dependency, it asks you about before it makes it.
It takes changes only from what you say in the tab, not from GitHub review comments or CI.

## A check that failed

When a check fails on the newest commit of one of the card's pull requests, once none of its checks still runs, ocnus's watch wakes the agent, on GitHub and on GitLab (see [Tasks: ocnus's watch on the merges](merge-watch.md)).
The agent records what the watch saw as your answer, `check failed on GitHub, seen by ocnus's watch, <url> at <commit>`, takes any merge the watch had GitHub make with [`task take`](task-take.md), and reads the failed job with [`ocnus pr checks`](pr-commands.md#pr-checks).
It runs the failed cases' test areas on the task's branch, and on the default branch in a throwaway worktree, never in the task's worktree.
When the card's change caused the failure, as when the case fails on the task's branch and not on the default branch, or the job's log points at what the card changed, it fixes it in the same pull request and commits the fix, then hands off `done` with `review` next, so that the review step checks the fix before anything is pushed.
Back from the review step, it pushes, never forced, adds a line under **Fixed after a failed check:** to the pull request's description, and waits for the checks again, so that you are asked to merge only once the checks on the fix have passed.
When the fix alters what a step of Try it tells you to do or see, it rewrites that step in every open pull request of the card.
When the change does not explain the failure, as for a flaky case, or one that fails the same way on the default branch, it changes and pushes nothing for it, and asks you, as `needs-human`, naming the case, the job it failed in and why the change does not explain it, with the options to wait for the check to pass or to stop.
A flaky case found this way is fixed on a card of its own, never in this card's pull request.
When it cannot tell, it asks you the same way, saying why.
When you say to wait for the check to pass, it waits for the checks again, as `checking`, and ocnus's watch asks you to merge once every check has passed, as after you have run the failed one again.
