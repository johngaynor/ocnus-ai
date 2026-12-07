# A case's real git repos and worktrees: the branch one is on, and the
# commit a name stands for there. Sourced by test/run.sh.

# The branch the worktree $1 is on.
branch_of() { git -C "$1" rev-parse --abbrev-ref HEAD; }
# The commit $2 names in the repo $1, its HEAD when left out.
head_of() { git -C "$1" rev-parse "${2:-HEAD}"; }
