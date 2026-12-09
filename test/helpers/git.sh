# A case's real git repos and worktrees: the branch one is on, the commit a
# name stands for there, and a pre-push hook that fails. Sourced by
# test/run.sh.

# The branch the worktree $1 is on.
branch_of() { git -C "$1" rev-parse --abbrev-ref HEAD; }
# The commit $2 names in the repo $1, its HEAD when left out.
head_of() { git -C "$1" rev-parse "${2:-HEAD}"; }

# Give the repo $1 a pre-push hook that refuses every push, as a repo's hook
# that runs its tests refuses one while a build is part-done. A push from the
# repo, or from a worktree of it, runs it, unless it is given --no-verify.
failing_pre_push() {
  mkdir -p "$1/.git/hooks"
  printf '#!/bin/sh\necho "pre-push: the tests fail" >&2\nexit 1\n' > "$1/.git/hooks/pre-push"
  chmod +x "$1/.git/hooks/pre-push"
}
