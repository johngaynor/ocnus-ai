# Tasks: the review step

Then the review step runs the tests itself, unless its own session has just seen them pass on exactly what it reviews, checks each Done when item against the test the Plan names for it, and writes what it found on the card as a Review.
It changes no code, pushes nothing and opens no pull request.
Each round, it sets the change's risk tier from the files its whole diff touches, never from the card: high when one matches a path the default branch's `REVIEW.md` lists as sensitive, low when every file is documentation, and normal otherwise (see [Tasks: a repo's `REVIEW.md`](review-md.md)).
The Review names the tier and the paths that set it on its **Risk:** line, and the review step's `done` hand-off records the tier as `risk:`.
Each round also runs a defect pass: the `ocnus-defects` subagent, which starts with none of the build session's context, reads the round's change against the codebase, in any space's repos, and reports each defect it finds.
The Review lists each finding under **Findings:**, with its grade, its file and line, its class of bug and a concrete failure scenario.
A finding is Critical when it breaks a machine, loses data, leaks a secret or fails the tests, Important when it is a real bug or breaks a rule from the repo's docs, and Minor when it harms nothing yet.
A high-tier change gets a second defect pass, on its sensitive files alone, whose findings the Review lists under **Findings on sensitive files:**, graded and sent back the same way.
A normal or a low one gets the usual defect pass alone.
When every item is met, the tests pass and no finding is Critical or Important, it hands off `done` with `pr` next, and the pull request comes next.
When an item is not met, a test fails or a finding is Critical or Important, it hands off with `build` next, and `sdlc-build` builds only what the Review names, fixing each finding sent back wherever its class of bug occurs.
A Minor finding is listed in the Review and sends nothing back.
A later round checks only the items not yet met, the findings it sent back and what changed since the last round, and lists no earlier finding again, but to say whether one it sent back is now fixed.
After one send-back, it asks you whether to build again or stop.
