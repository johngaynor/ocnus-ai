# Tasks: `task take`

Where the default branch takes a pull request only once it is up to date with it, ocnus's watch has GitHub bring a pull request that is only behind it up to date, by a merge GitHub makes on the branch, and takes that merge into the task's worktree (see [Tasks: ocnus's watch on the merges](merge-watch.md)).
It takes it only while the agent is not at work in the task's tab, so an agent woken in between, by your asking for a change in the tab or by a conflict, would find a commit on GitHub that its worktree lacks, and its push would be refused.
`task take` takes it from the agent's side: the pr step runs it before it changes anything, so that its push goes through without a force (see [Tasks: the pr step](pr-step.md)).

```sh
ocnus task take <space> <card>
```

- **It takes each merge the watch had GitHub make that the card's worktrees do not hold yet**, as the card's note in `merges/<space>/<card>.update` in ocnus's folder lists them.
  A worktree at the head the pull request had before the update moves to GitHub's merge, and one where the agent has committed on top since gets those commits rebased onto it.
- **It waits for a merge GitHub has not made yet**, 30 seconds at most, as GitHub makes it a moment after the watch asks.
  One GitHub has still not made is left for a later take, since a push from a worktree without it goes through.
- **It says when there is nothing to take**: no merge is noted, or the worktrees hold each one already.
- **It stops, saying why, when a worktree is left without GitHub's merge**, and exits non-zero: for changes that are not committed, or for commits of the agent's that conflict with the merge, whose rebase it aborts.
  The worktree is left as it was, and a push from it may be refused until a take goes through.
  It keeps the merge in the card's note, so that running it again, once what it said is settled, takes it up, or finds the worktree holds it, as after the agent merged it in itself.
- **It counts the agent as not at work**, since the agent is the one that runs it.
- **A worktree's copy of ocnus refuses it**, as it changes the worktrees (see [Tasks: working on ocnus itself](working-on-ocnus.md)).
