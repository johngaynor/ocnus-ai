# Reviewing a change to ocnus

This file tells the review step how much care a change to this repo calls for.
The review step reads it from `main`, never from the branch under review, so a change cannot lower its own tier by changing it.
[Tasks: a repo's `REVIEW.md`](guide/tasks/review-md.md) says how the review step uses it.

## Sensitive paths

- `.github/`
- `cli/lib/channel.sh`
- `cli/lib/guard.sh`
- `cli/lib/linear.sh`
- `cli/lib/moves.sh`
- `cli/lib/trust.sh`
- `package.json`

A change that touches one of these paths is high-tier: the review step gives it a second defect pass on these files alone, and its pull request asks you to read their diff in full.
Each item is one path from the repo's root, and matches as a prefix: a folder, ending in `/`, matches every file under it.
A bug in any of them reaches past this repo: it lets a worktree's copy change the machine, changes Claude Code's trust file, writes to Linear, or changes what is published and what every machine installs.
A new path goes at its sorted place in the list, one a line.
