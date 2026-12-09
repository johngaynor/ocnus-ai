# Tasks: the review step

Then the review step runs the tests itself, the test areas the change affects or the whole suite where the build step would run it (see [Tasks: test areas](test-areas.md)), unless a step has seen them pass on exactly what it reviews, checks each Done when item against the test the Plan names for it, and writes what it found on the card as a Review.
It changes no code, pushes nothing and opens no pull request.
Each round, it sets the change's risk tier from the files its whole diff touches, never from the card: high when one matches a path the default branch's `REVIEW.md` lists as sensitive, low when every file is documentation, and normal otherwise (see [Tasks: a repo's `REVIEW.md`](review-md.md)).
The Review names the tier and the paths that set it on its **Risk:** line, and the review step's `done` hand-off records the tier as `risk:`.
Each round also runs a defect pass: the `ocnus-defects` subagent, which starts with none of the build session's context, reads the round's change against the codebase, in any space's repos, and reports each defect it finds.
Before anything else in a round, the review step checks that its session can start `ocnus-defects`, and a session whose tools were fixed before an `ocnus update` gave its profile `Agent(ocnus-defects)` stops there, changing nothing, and hands off `failed`, naming [`task restart`](task-restart.md) with the card's space and ID.
The Review lists each finding under **Findings:**, with its grade, its file and line, its class of bug and a concrete failure scenario.
A finding is Critical when it breaks a machine, loses data, leaks a secret or fails the tests, Important when it is a real bug or breaks a rule from the repo's docs, and Minor when it harms nothing yet.
The defect pass also reports a new test case that repeats another, new or already there, and names the case it repeats.
That finding is Minor unless the repo's `REVIEW.md` lists it under `## Failures`, as ocnus's does.
A high-tier change gets a second defect pass, on its sensitive files alone, whose findings the Review lists under **Findings on sensitive files:**, graded and sent back the same way.
A normal or a low one gets the usual defect pass alone.
Both passes follow the rules the default branch's `REVIEW.md` gives for judging a finding: a kind of failure it lists is graded at least Important, a path it says to ignore gets no finding, and what it says not to nitpick is not reported (see [Tasks: a repo's `REVIEW.md`](review-md.md)).
Then the review step looks up the findings earlier cards had in each repo, with [`task findings`](task-findings.md), and gives a finding of a kind one of them had a line under **Seen before:**, in the Review and in the hand-off's flags, naming the earlier card and the `REVIEW.md` line, lint rule or test that would catch its kind from now on.
It suggests that line, rule or test and adds none of them itself.
Each of its `done` hand-offs gives the round's findings on a `findings:` line, each as its grade, its repo and its class of bug, which `task findings` lists for the cards after it.
When every item is met, the tests pass and no finding is Critical or Important, it hands off `done` with `pr` next, and the pull request comes next.
When an item is not met, a test fails or a finding is Critical or Important, it hands off with `build` next, and `sdlc-build` builds only what the Review names, fixing each finding sent back wherever its class of bug occurs.
A Minor finding is listed in the Review and sends nothing back.
A later round checks only the items not yet met, the findings it sent back and what changed since the last round, and lists no earlier finding again, but to say whether one it sent back is now fixed.
On such a round it counts the build step's narrower run of the areas that round's changes touch, on top of the run it checked, rather than running the tests again (see [Tasks: test areas](test-areas.md)).
After one send-back, it asks you whether to build again or stop.
With the rebuild approval off, it sends the work back the second and the third time without asking, and asks you before a fourth (see [Setting up a machine: the rebuild approval](../setting-up/rebuild-approval.md)).
