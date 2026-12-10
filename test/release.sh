# Tests for how a merge build is numbered and published: the script the
# publish workflow runs, and the workflow's own text. Sourced by test/run.sh.

NEXT_VERSION=$ROOT/.github/scripts/merge-build-version.sh
WORKFLOW=$ROOT/.github/workflows/publish.yml

# git in the throwaway package, as someone with a name: HOME is empty here.
pkg_git() { git -C "$TMP/pkg" -c user.name=t -c user.email=t@t "$@"; }

# Commit package.json at version $1 and tag it v$1, the way `npm version`
# does. `untagged` as $2 leaves the tag out.
bump_to() {
  printf '{ "name": "x", "version": "%s" }\n' "$1" > "$TMP/pkg/package.json"
  pkg_git add package.json
  pkg_git commit -q -m "$1"
  [ "${2:-}" = untagged ] || pkg_git tag -m "$1" "v$1"
}

# A repo at $TMP/pkg released at version $1.
release_repo() { git init -q -b main "$TMP/pkg"; bump_to "$@"; }

more_commits() {
  local i
  for i in $(seq "$1"); do pkg_git commit -q --allow-empty -m "change $i"; done
}

# Fail unless the script refuses the package and names $1 on stderr.
refuses_naming() {
  local out
  out=$("$NEXT_VERSION" "$TMP/pkg" 2>"$TMP/err") && fail "exited zero ($1)"
  [ -z "$out" ] || fail "printed a version anyway: $out"
  grep -qF -- "$1" "$TMP/err" || fail "did not name $1: $(cat "$TMP/err")"
}

case_merge_build_at_the_release_commit_is_next_0() {
  release_repo 0.4.0
  # No argument, from the repo's root: how the workflow runs it.
  local got; got=$(cd "$TMP/pkg" && "$NEXT_VERSION")
  [ "$got" = 0.4.1-next.0 ] || fail "got '$got'"
}

case_merge_build_counts_commits_since_the_tag() {
  release_repo 0.4.0
  more_commits 3
  local got; got=$("$NEXT_VERSION" "$TMP/pkg")
  [ "$got" = 0.4.1-next.3 ] || fail "got '$got'"
}

case_merge_build_counts_a_merged_branch_as_git_describe_does() {
  release_repo 0.4.0
  pkg_git checkout -q -b feat/x
  more_commits 2
  pkg_git checkout -q main
  pkg_git merge -q --no-ff -m "Merge pull request #1" feat/x
  # v0.4.0-3-g<hash>: the branch's two commits and the merge.
  local described got
  described=$(pkg_git describe --tags --long | cut -d- -f2)
  [ "$described" = 3 ] || fail "git describe counts $described, expected 3"
  got=$("$NEXT_VERSION" "$TMP/pkg")
  [ "$got" = "0.4.1-next.$described" ] || fail "got '$got'"
}

case_merge_build_counts_from_the_tag_package_json_names() {
  release_repo 0.3.0
  more_commits 2
  bump_to 0.4.0
  more_commits 1
  local got; got=$("$NEXT_VERSION" "$TMP/pkg")
  [ "$got" = 0.4.1-next.1 ] || fail "got '$got'"
}

case_merge_build_adds_one_as_a_number() {
  release_repo 1.9.9
  more_commits 10
  local got; got=$("$NEXT_VERSION" "$TMP/pkg")
  [ "$got" = 1.9.10-next.10 ] || fail "got '$got'"
}

# A release commit with no tag is refused, in a repo with no tags at all and
# in one with an older tag only. The second is how it really happens: a
# release commit pushed without --follow-tags. The older tags are there, and
# counting from one of them would number the build as if the release had not
# happened.
case_merge_build_fails_without_the_release_tag() {
  local older
  for older in '' 0.3.0; do
    rm -rf "$TMP/pkg"
    if [ -n "$older" ]; then
      release_repo "$older"
      more_commits 2
    else
      git init -q -b main "$TMP/pkg"
    fi
    bump_to 0.4.0 untagged
    refuses_naming v0.4.0
  done
}

# With the history cut short, the count stops where the clone does.
case_merge_build_fails_on_a_shallow_clone() {
  release_repo 0.4.0
  more_commits 3
  mv "$TMP/pkg" "$TMP/full"
  git clone -q --depth 1 "file://$TMP/full" "$TMP/pkg"
  pkg_git fetch -q --depth 1 origin 'refs/tags/v0.4.0:refs/tags/v0.4.0'
  refuses_naming shallow
}

case_merge_build_refuses_a_version_that_is_not_a_release() {
  release_repo 0.4.1-next.2
  refuses_naming 0.4.1-next.2
  bump_to 0.4
  refuses_naming 0.4
  echo '{ "name": "x" }' > "$TMP/pkg/package.json"
  refuses_naming 'has no version'
}

# npm never writes one, and bash would read 010 as eight.
case_merge_build_refuses_a_number_with_a_leading_zero() {
  release_repo 1.2.010
  refuses_naming 1.2.010
  bump_to 1.2.08
  refuses_naming 1.2.08
  bump_to 01.2.3
  refuses_naming 01.2.3
}

# --- next never moves backwards ---------------------------------------------

FORWARD=$ROOT/.github/scripts/next-moves-forward.sh

# A stand-in for npm that answers the two questions the script asks the
# registry, the way the registry answers them. `npm view <name>
# dist-tags.next` prints the version next is on ($1), or nothing when there is
# no such tag. `npm view <name>@<version> gitHead` prints the commit that
# version was built from ($2). Every call is logged.
stub_registry() {
  cat > "$TMP/bin/npm" <<EOF
#!/usr/bin/env bash
echo "\$*" >> "$TMP/npm-calls.log"
[ "\$1" = view ] || exit 2
case \$3 in
  dist-tags.next) [ -z "$1" ] || echo "$1" ;;
  gitHead) echo "$2" ;;
  *) exit 2 ;;
esac
EOF
  chmod +x "$TMP/bin/npm"
}
pkg_head() { pkg_git rev-parse HEAD; }

case_next_moves_forward_when_nothing_is_on_next() {
  release_repo 0.4.0
  stub_registry '' ''
  # No argument, from the repo's root: how the workflow runs it.
  (cd "$TMP/pkg" && "$FORWARD") 2>"$TMP/err" ||
    fail "refused the first merge build: $(cat "$TMP/err")"
  grep -qx 'view x dist-tags.next' "$TMP/npm-calls.log" ||
    fail "did not ask the registry which version next is on"
}

case_next_moves_forward_from_an_older_commit() {
  release_repo 0.4.0
  more_commits 1
  stub_registry 0.4.1-next.1 "$(pkg_head)"
  more_commits 2
  "$FORWARD" "$TMP/pkg" 2>"$TMP/err" || fail "refused a newer build: $(cat "$TMP/err")"
  grep -qx 'view x@0.4.1-next.1 gitHead' "$TMP/npm-calls.log" ||
    fail "did not ask which commit next was built from"
}

# What a re-run of an old run would do: its commit is behind the one next is on.
case_next_does_not_move_back_to_an_older_commit() {
  release_repo 0.4.0
  more_commits 3
  stub_registry 0.4.1-next.3 "$(pkg_head)"
  pkg_git checkout -q --detach HEAD~2
  "$FORWARD" "$TMP/pkg" >/dev/null 2>"$TMP/err" &&
    fail "let an older build replace 0.4.1-next.3"
  grep -qF '0.4.1-next.3' "$TMP/err" ||
    fail "did not name the build next is on: $(cat "$TMP/err")"
}

case_next_does_not_take_the_same_commit_twice() {
  release_repo 0.4.0
  more_commits 1
  stub_registry 0.4.1-next.1 "$(pkg_head)"
  "$FORWARD" "$TMP/pkg" >/dev/null 2>"$TMP/err" &&
    fail "published the commit next is already on"
  grep -qF '0.4.1-next.1' "$TMP/err" ||
    fail "did not name the build next is on: $(cat "$TMP/err")"
}

# A commit this repo does not have cannot be ahead of it. Refusing here would
# stop every merge build for good if main's history were ever rewritten.
case_next_moves_forward_past_a_commit_it_does_not_know() {
  release_repo 0.4.0
  stub_registry 0.4.1-next.9 0123456789abcdef0123456789abcdef01234567
  "$FORWARD" "$TMP/pkg" 2>"$TMP/err" || fail "refused: $(cat "$TMP/err")"
}

case_next_is_not_moved_when_the_registry_cannot_be_asked() {
  release_repo 0.4.0
  stub npm 1
  "$FORWARD" "$TMP/pkg" >/dev/null 2>&1 &&
    fail "went on without knowing where next is"
  [ -s "$TMP/npm-calls.log" ] || fail "never asked the registry"
}

# --- a release waits for its commit's push run -----------------------------

TESTED=$ROOT/.github/scripts/push-run-tested.sh
SHA=0123456789abcdef0123456789abcdef01234567

# A stand-in for gh that answers the two questions the script asks GitHub,
# as the API answers them, before jq reads them. The answers to the push
# runs of the commit are the lines of $TMP/gh-runs, and to the jobs of a run
# the lines of $TMP/gh-jobs, one line a call, the last line again once they
# run out. Every call is logged.
stub_actions() {
  cat > "$TMP/bin/gh" <<EOF
#!/usr/bin/env bash
echo "\$*" >> "$TMP/gh-calls.log"
[ "\$1" = api ] || exit 2
case \$2 in
  *'/actions/workflows/publish.yml/runs?'*) kind=runs ;;
  */jobs) kind=jobs ;;
  *) exit 2 ;;
esac
n=\$(( \$(cat "$TMP/gh-\$kind.n" 2>/dev/null || echo 0) + 1 ))
echo "\$n" > "$TMP/gh-\$kind.n"
line=\$(sed -n "\${n}p" "$TMP/gh-\$kind")
[ -n "\$line" ] || line=\$(tail -n 1 "$TMP/gh-\$kind")
echo "\$line"
EOF
  chmod +x "$TMP/bin/gh"
}

# The jobs of a push run whose tests job is at status $1, with conclusion $2.
tests_job() {
  local conclusion=null
  [ -z "${2:-}" ] || conclusion="\"$2\""
  printf '{"jobs":[{"name":"shard 1","status":"completed","conclusion":"success"},{"name":"tests","status":"%s","conclusion":%s}]}\n' "$1" "$conclusion"
}

# The push of the version commit runs the suite on the commit the release's
# tag names, so the release waits for that run, through its start and its
# tests, and publishes once tests has passed there.
case_release_waits_for_the_suite_to_pass_in_its_commits_push_run() {
  stub_actions
  stub_sleep
  printf '%s\n' '{"workflow_runs":[]}' '{"workflow_runs":[{"id":42}]}' > "$TMP/gh-runs"
  { tests_job queued; tests_job in_progress; tests_job completed success; } > "$TMP/gh-jobs"
  GITHUB_REPOSITORY=o/r "$TESTED" "$SHA" >"$TMP/out" 2>"$TMP/err" ||
    fail "held a release whose suite passed: $(cat "$TMP/err")"
  grep -qxF "api repos/o/r/actions/workflows/publish.yml/runs?event=push&head_sha=$SHA&per_page=1" "$TMP/gh-calls.log" ||
    fail "did not ask for the push runs of the commit: $(cat "$TMP/gh-calls.log")"
  grep -qxF 'api repos/o/r/actions/runs/42/jobs' "$TMP/gh-calls.log" ||
    fail "did not ask for the jobs of run 42: $(cat "$TMP/gh-calls.log")"
  [ "$(sleeps)" = '30 30 30' ] || fail "did not wait 30 seconds between each look: $(sleeps)"
}

# A tests job that ended in anything but success holds the release, and says
# why, naming the commit, in the run on GitHub.
case_release_is_held_when_the_suite_did_not_pass_in_its_push_run() {
  local conclusion
  stub_actions
  stub_sleep
  echo '{"workflow_runs":[{"id":42}]}' > "$TMP/gh-runs"
  for conclusion in failure cancelled skipped timed_out; do
    rm -f "$TMP/gh-jobs.n" "$TMP/gh-runs.n"
    tests_job completed "$conclusion" > "$TMP/gh-jobs"
    GITHUB_REPOSITORY=o/r "$TESTED" "$SHA" >/dev/null 2>"$TMP/err" &&
      fail "published a release whose tests job was $conclusion"
    grep -q "^Held: .*$SHA.*$conclusion" "$TMP/err" ||
      fail "did not say it held the release on $SHA for $conclusion: $(cat "$TMP/err")"
  done
  [ -z "$(sleeps)" ] || fail "waited for a run that had ended: $(sleeps)"
}

# A commit no push run tests, as when the tag is on a commit that was never
# the head of a push to main, or one whose run never ends, holds the release
# once the script has waited its tries.
case_release_is_held_when_no_push_run_ends_in_time() {
  stub_actions
  stub_sleep
  echo '{"workflow_runs":[]}' > "$TMP/gh-runs"
  WAIT_TRIES=3 GITHUB_REPOSITORY=o/r "$TESTED" "$SHA" >/dev/null 2>"$TMP/err" &&
    fail "published a release that no push run tested"
  grep -q "^Held: .*$SHA" "$TMP/err" || fail "did not say it held the release on $SHA: $(cat "$TMP/err")"
  [ "$(grep -c 'runs?' "$TMP/gh-calls.log")" = 3 ] ||
    fail "did not look 3 times: $(cat "$TMP/gh-calls.log")"
  [ "$(sleeps)" = '30 30' ] || fail "did not wait between the looks alone: $(sleeps)"
}

# --- the workflow's own text ------------------------------------------------

# The workflow cannot be run before it is merged, so its text is pinned: the
# lines that decide what is published, when, and under which npm tag. `latest`
# is what every machine installs on its next update, so a merge build must
# never be published under it. A case here that fails after an edit to
# publish.yml is asking whether the edit was meant.

# The helpers that read the workflow's text, workflow_code and the rest,
# are in test/helpers/workflow.sh, and read $WORKFLOW, set above.

case_publish_workflow_publishes_in_two_places_only() {
  local want='npm publish --access public --tag next
run: npm publish --access public'
  [ "$(workflow_code | grep 'npm publish' | sed 's/^[[:space:]]*//')" = "$want" ] ||
    fail "the workflow's npm publish lines are not exactly these two: $want"
}

case_publish_workflow_runs_for_releases_and_pushes_to_main() {
  local want='on:
  release:
    types: [published]
  push:
    branches: [main]'
  [ "$(workflow_block on:)" = "$want" ] ||
    fail "the workflow's triggers are not exactly: $want"
}

# Waiting runs are kept, not dropped, so every push gets a build; and the two
# ways in wait separately, so a push never holds up or displaces a release.
case_publish_workflow_queues_runs_for_each_way_in() {
  local want='concurrency:
  group: publish-${{ github.event_name }}
  queue: max'
  [ "$(workflow_block concurrency:)" = "$want" ] ||
    fail "the workflow's concurrency block is not exactly: $want"
  # A job's own group would let a later push cancel or drop it.
  ! grep -qE '^    concurrency:' <<<"$(workflow_block jobs:)" ||
    fail "a job sets a concurrency group of its own"
}

# Without the whole history and the tags, there is no release tag to count from.
case_publish_workflow_fetches_history_and_tags() {
  grep -Eq '^[[:space:]]+fetch-depth: 0([[:space:]]|$)' <<<"$(workflow_job publish)" ||
    fail "the publish job's checkout does not set fetch-depth: 0"
}

# Each push to main runs the whole suite, as a pull request's check does, so
# the publish workflow's test jobs are those of the pull request check
# (.github/workflows/tests.yml), line for line but for their own if, which
# runs them on a push alone: a release's tag names the version commit, which
# its push to main has tested already. A commit the admin pushes straight to
# main goes past the pull request's check. Blank lines aside, as the job's
# own comments are.
case_publish_workflow_runs_the_pr_checks_suite() {
  local job ours theirs
  for job in shard tests; do
    ours=$(workflow_job "$job" | grep -v '^[[:space:]]*$' | grep -v '^    if:')
    theirs=$(WORKFLOW=$ROOT/.github/workflows/tests.yml workflow_job "$job" | grep -v '^[[:space:]]*$' | grep -v '^    if:')
    [ -n "$theirs" ] || fail "tests.yml has no job $job"
    [ "$ours" = "$theirs" ] ||
      fail "the publish workflow's $job job is not the pull request check's: $(diff <(printf '%s\n' "$theirs") <(printf '%s\n' "$ours"))"
  done
  [ "$(workflow_job shard | grep -E '^    if:')" = "    if: \${{ github.event_name == 'push' }}" ] ||
    fail "the shard job does not run on a push alone: $(workflow_job shard | grep -E '^    if:')"
  [ "$(workflow_job tests | grep -E '^    if:')" = "    if: \${{ always() && github.event_name == 'push' }}" ] ||
    fail "the tests job does not run on every push alone: $(workflow_job tests | grep -E '^    if:')"
}

# Nothing is published from a commit whose suite failed. The publish job,
# which publishes a push's merge build, needs the tests job and has no if of
# its own, so GitHub skips it unless tests passed, and the run shows it
# skipped under a failing tests. The release job runs on a release alone,
# and waits for the push run of its commit before anything else it does, so
# a release whose suite failed there is held, saying so. Only those two jobs
# can sign in to npm: the test jobs, which run the repo's code, get the
# workflow's read-only token.
case_publish_workflow_publishes_only_after_the_suite_passed() {
  local jobs want_jobs='  shard:
  tests:
  publish:
  release:'
  jobs=$(workflow_block jobs: | grep -E '^  [^[:space:]]')
  [ "$jobs" = "$want_jobs" ] || fail "the workflow's jobs are not exactly shard, tests, publish and release: $jobs"
  [ "$(workflow_job publish | grep -E '^    needs:')" = '    needs: tests' ] ||
    fail "the publish job does not need exactly tests: $(workflow_job publish | grep -E '^    needs:')"
  ! grep -qE '^    if:' <<<"$(workflow_job publish)" ||
    fail "the publish job has an if of its own: $(workflow_job publish | grep -E '^    if:')"
  [ "$(release_job | grep -E '^    if:')" = "    if: github.event_name == 'release'" ] ||
    fail "the release job does not run on a release alone: $(release_job | grep -E '^    if:')"
  [ "$(release_job | grep -E '^      - (uses|name|run):' | head -n 2 | sed 's/^[[:space:]]*//')" = '- uses: actions/checkout@v7
- name: Wait for the suite to pass in the push run of the release'"'"'s commit' ] ||
    fail "the release job does not wait for its commit's push run before anything else"
  step_has "Wait for the suite to pass in the push run of the release's commit" \
    'GH_TOKEN: ${{ github.token }}' \
    'run: .github/scripts/push-run-tested.sh "$GITHUB_SHA"'
  step_runs_before_step "Wait for the suite to pass in the push run of the release's commit" 'Publish the release'
  grep -qE '^      actions: read' <<<"$(release_job)" ||
    fail "the release job cannot read the push run's jobs: it has no actions: read"
  local want_permissions='permissions:
  contents: read'
  [ "$(workflow_block permissions:)" = "$want_permissions" ] ||
    fail "the workflow's own permissions are not exactly: $want_permissions"
  [ "$(workflow_code | grep -c 'id-token: write')" = 2 ] &&
    grep -q 'id-token: write' <<<"$(workflow_job publish)" &&
    grep -q 'id-token: write' <<<"$(release_job)" ||
    fail "id-token: write is not given to the publish and release jobs alone"
}

# The lines of the release job, from the jobs block: workflow_job would find
# the release trigger under on:, which has the same name and indentation.
release_job() {
  workflow_block jobs: | awk '
    $0 == "  release:" { on = 1; print; next }
    on && /^  [^[:space:]]/ { exit }
    on'
}

# Fail unless, in the workflow, the step named $1 comes before the step named $2.
step_runs_before_step() {
  local first second
  first=$(workflow_code | grep -nxF -- "      - name: $1" | head -n 1 | cut -d: -f1)
  second=$(workflow_code | grep -nxF -- "      - name: $2" | head -n 1 | cut -d: -f1)
  [ -n "$first" ] && [ -n "$second" ] && [ "$first" -lt "$second" ] ||
    fail "the step '$1' does not come before the step '$2'"
}

case_publish_workflow_releases_only_a_stable_tagged_version() {
  step_has 'Check the release tag matches package.json' \
    "if: github.event_name == 'release'" \
    'if [ "v$version" != "$GITHUB_REF_NAME" ]; then' \
    '*-*) echo "$version is not a stable version; a release publishes to latest" >&2; exit 1 ;;'
  step_has 'Publish the release' \
    "if: github.event_name == 'release'" \
    'run: npm publish --access public'
}

case_publish_workflow_publishes_a_merge_build_only_as_next() {
  step_has 'Number the merge build' \
    "if: github.event_name == 'push'" \
    'version=$(.github/scripts/merge-build-version.sh)' \
    'npm version "$version" --no-git-tag-version'
  # The whole number has to be X.Y.Z-next.N, not just contain -next.
  local is_merge_build='[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+-next\.[0-9]+$ ]] || {'
  step_has 'Publish the merge build' \
    "if: github.event_name == 'push'" \
    '.github/scripts/next-moves-forward.sh' \
    'npm publish --access public --tag next'
  local refusal="$is_merge_build"'
echo "Refusing to publish $version as a merge build" >&2
exit 1
}'
  [ "$(workflow_step 'Publish the merge build' | grep -A3 -xF -- "$is_merge_build")" = "$refusal" ] ||
    fail "the step 'Publish the merge build' does not refuse with: $refusal"
  # Both checks come before the publish, not after it.
  step_runs_before 'Publish the merge build' "$is_merge_build" \
    'npm publish --access public --tag next'
  step_runs_before 'Publish the merge build' '.github/scripts/next-moves-forward.sh' \
    'npm publish --access public --tag next'
}
