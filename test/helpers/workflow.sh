# Helpers that read a GitHub Actions workflow's text, for the areas that pin
# it, since a workflow cannot be run before it is merged: test/release.sh for
# the publish workflow, and test/pr-checks.sh for the pull request check.
# Each reads the workflow $WORKFLOW names, which each of those areas sets.
# Sourced by test/run.sh, as every file in test/helpers/ is, for every case.

# The workflow without its comment lines.
workflow_code() { grep -v '^[[:space:]]*#' "$WORKFLOW"; }

# The top-level block that starts with the line $1, up to the next one.
workflow_block() {
  workflow_code | awk -v key="$1" '
    $0 == key { on = 1; print; next }
    on && /^[^[:space:]]/ { exit }
    on && NF'
}

# The lines of the step named $1, without their indentation.
workflow_step() {
  workflow_code | awk -v name="      - name: $1" '
    $0 == name { on = 1; print; next }
    on && /^      - / { exit }
    on' | sed 's/^[[:space:]]*//'
}

# The lines of the job named $1, from `  $1:` to the next job.
workflow_job() {
  workflow_code | awk -v name="  $1:" '
    $0 == name { on = 1; print; next }
    on && /^  [^[:space:]]/ { exit }
    on && /^[^[:space:]]/ { exit }
    on'
}

# Fail unless the step named $1 has each of the other arguments as a whole line.
step_has() {
  local step=$1 line
  shift
  for line in "$@"; do
    grep -qxF -- "$line" <<<"$(workflow_step "$step")" ||
      fail "the step '$step' has no line: $line"
  done
}

# Fail unless, in the step named $1, the line $2 comes before the line $3.
step_runs_before() {
  local first second
  first=$(workflow_step "$1" | grep -nxF -- "$2" | head -n 1 | cut -d: -f1)
  second=$(workflow_step "$1" | grep -nxF -- "$3" | head -n 1 | cut -d: -f1)
  [ -n "$first" ] && [ -n "$second" ] && [ "$first" -lt "$second" ] ||
    fail "in the step '$1', '$2' does not come before '$3'"
}
