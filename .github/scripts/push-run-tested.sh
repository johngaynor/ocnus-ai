#!/usr/bin/env bash
# Succeeds once the whole suite has passed on the commit $1 in the publish
# workflow's run for the push of that commit to main, and fails when it did
# not pass there, or when no such run has ended in time. A release's tag
# names the version commit that `git push --follow-tags` pushed to main, and
# the run for that push ran the suite on it already, so a release runs no
# tests of its own: .github/workflows/publish.yml runs this before it
# publishes one, which holds the release when it fails.
#
# It asks GitHub, with gh and the repo in $GITHUB_REPOSITORY, for the newest
# push run of the commit and the tests job of that run's latest attempt, so a
# run whose failed jobs were run again counts by how they ended then. It
# looks every $WAIT_SECONDS seconds (30), $WAIT_TRIES times (240, two hours)
# at most, since the push run may wait its turn behind other pushes' runs.
set -euo pipefail

die() { echo "$*" >&2; exit 1; }

sha=${1:?usage: push-run-tested.sh <commit>}
repo=${GITHUB_REPOSITORY:?GITHUB_REPOSITORY is not set}
seconds=${WAIT_SECONDS:-30}
tries=${WAIT_TRIES:-240}

try=0
while :; do
  run=$(gh api "repos/$repo/actions/workflows/publish.yml/runs?event=push&head_sha=$sha&per_page=1" |
    jq -r '.workflow_runs[0].id // empty')
  if [ -n "$run" ]; then
    got=$(gh api "repos/$repo/actions/runs/$run/jobs" |
      jq -r '.jobs[] | select(.name == "tests") | "\(.status) \(.conclusion // "")"')
    case $got in
      'completed success')
        echo "The suite passed on $sha in the push's run $run"
        exit 0 ;;
      completed\ *)
        die "Held: the suite did not pass on $sha in the push's run $run (tests: ${got#completed }), so the release is not published" ;;
    esac
  fi
  try=$((try + 1))
  [ "$try" -lt "$tries" ] ||
    die "Held: no push run of $sha passed the suite after $tries looks, $seconds seconds apart, so the release is not published"
  sleep "$seconds"
done
