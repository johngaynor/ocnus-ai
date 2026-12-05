# Starting the work: targets and worktrees

- **Targets say what the task works on.**
  Each one names a repo of the space by its folder name, and optionally groups inside it:

  | After the card | The task gets |
  |---|---|
  | nothing | every repo of the space, each with its whole setup |
  | `app:athlete` | the `app` repo, set up for its `athlete` group |
  | `app:athlete,coach` | `app`, set up for both groups |
  | `app:athlete billing` | two repos: `app` for `athlete`, and all of `billing` |

  A repo that is not named gets no worktree and no setup; read it through the space's `links/`.
  A group is the repo's own word for a part of itself (see [What a repo provides](../../README.md#what-a-repo-provides)): lowercase letters, digits and dashes.
  ocnus passes it on and does not check that the repo knows it.
  A repo whose folder name has a colon in it cannot be named as a target.

- **Each of the task's repos gets a worktree** at `tasks/<task>/<repo>`, on the new branch, cut from the remote's default branch after a fetch.
  A repo that cannot be fetched starts from what is local, with a warning.
- **The repos' own checkouts are not touched.**
  They stay on whatever branch they were on.
