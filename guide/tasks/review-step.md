# Tasks: the review step

Then the review step runs the tests itself, unless its own session has just seen them pass on exactly what it reviews, checks each Done when item against the test the Plan names for it, and writes what it found on the card as a Review.
It changes no code, pushes nothing and opens no pull request.
When every item is met, it hands off `done` with `pr` next, and the pull request comes next.
When an item is not met or a test fails, it hands off with `build` next, and `sdlc-build` builds only what the Review names.
After one send-back, it asks you whether to build again or stop.
