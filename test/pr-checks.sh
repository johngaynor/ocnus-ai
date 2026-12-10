# Tests for the check each pull request runs, whatever branch it goes into:
# the workflow's own text, which cannot be run before it is merged, so its
# lines that decide when it runs, what it waits behind, what it runs and what
# the pull request is shown are pinned. A case here that fails after an edit
# to tests.yml is asking whether the edit was meant. How a run is cut into
# shards is in test/runner.sh. And the ruleset that makes main require that
# check, kept in the repo for the admin to apply (guide/pull-request-checks.md),
# which is pinned the same way. Sourced by test/run.sh.

WORKFLOW=$ROOT/.github/workflows/tests.yml
RULESET=$ROOT/.github/rulesets/main.json

# Each push to a pull request, and each edit of it, whatever branch it goes
# into: a pull request opened, pushed to, reopened or edited. GitHub filters
# a pull request's events by the branch it goes into when each one comes, and
# runs no workflow for a push while the pull request has a merge conflict. A
# stacked slice's pull request goes into the slice below's branch until it is
# moved into main, and once the slice below is squash-merged, the push of its
# rebased branch can conflict with that old branch, so it runs nothing. The
# move into main that follows is an edit, which then runs the whole check.
# Every job runs on every event, an edit of the title too, and the tests job
# runs in every run, a cancelled one too, so that no run leaves the tests job
# skipped, which a required check takes for passed.
case_pr_check_runs_on_each_push_to_and_edit_of_a_pull_request() {
  local want='on:
  pull_request:
    types: [opened, synchronize, reopened, edited]'
  [ "$(workflow_block on:)" = "$want" ] ||
    fail "the workflow's triggers are not exactly: $want"
  [ "$(workflow_block jobs: | grep -E '^[[:space:]]+if:')" = '    if: ${{ always() }}
        if: ${{ always() }}' ] ||
    fail "a job or a step can be skipped for some events: its only ifs are not the tests job's always() and its step's"
}

# The check only reads the repo: nothing it runs can push or publish.
case_pr_check_can_only_read_the_repo() {
  local want='permissions:
  contents: read'
  [ "$(workflow_block permissions:)" = "$want" ] ||
    fail "the workflow's permissions are not exactly: $want"
  ! grep -qE '^[[:space:]]+(permissions|id-token|contents):' <<<"$(workflow_block jobs:)" ||
    fail "a job sets permissions of its own"
}

# A group of its own for each pull request, which a newer push cancels, and
# never one of the publish workflow's groups, so it never waits behind a
# merge build.
case_pr_check_waits_behind_nothing_but_its_own_newer_push() {
  local want='concurrency:
  group: tests-${{ github.event.pull_request.number }}
  cancel-in-progress: true' group
  [ "$(workflow_block concurrency:)" = "$want" ] ||
    fail "the workflow's concurrency block is not exactly: $want"
  group=$(workflow_block concurrency: | sed -n 's/^  group: //p')
  case $group in publish-*) fail "its group is one of the publish workflow's: $group" ;; esac
  ! grep -qE '^[[:space:]]+concurrency:' <<<"$(workflow_block jobs:)" ||
    fail "a job sets a concurrency group of its own"
}

# Each shard job runs npm test, with no area named, as the i-th of n shards,
# where the list of shards is 1 to n and n is the number of jobs the matrix
# makes, so that the shards together run every case once (test/runner.sh).
# One failing shard does not cancel the others.
case_pr_check_runs_the_whole_suite_across_its_shards() {
  local job matrix list n=0 k
  job=$(workflow_job shard)
  [ -n "$job" ] || { fail "the workflow has no job named shard"; return; }
  grep -qx '      - run: npm test' <<<"$job" ||
    fail "the shard job does not run npm test, with no area named"
  [ "$(grep -c 'npm test' <<<"$job")" = 1 ] || fail "the shard job runs npm test more than once"
  grep -qx '          OCNUS_TEST_SHARD: ${{ matrix.shard }}/${{ strategy.job-total }}' <<<"$job" ||
    fail "the shard job does not give npm test OCNUS_TEST_SHARD as its shard of the matrix's jobs"
  grep -qx '      fail-fast: false' <<<"$job" || fail "one shard that fails cancels the others"
  # Each shard writes its cases' times and, once it has passed, uploads them
  # under a name that says which shard of how many it was, for
  # scripts/refresh-case-times to bring test/case-times up to date from.
  grep -qx '          OCNUS_TEST_TIMES: ${{ runner.temp }}/case-times' <<<"$job" ||
    fail "the shard job does not have npm test write its cases' times"
  step_has 'Upload the case times' \
    'uses: actions/upload-artifact@v7' \
    'name: case-times-${{ matrix.shard }}-of-${{ strategy.job-total }}' \
    'path: ${{ runner.temp }}/case-times'
  local tests_at upload_at
  tests_at=$(grep -nx '      - run: npm test' <<<"$job" | head -n 1 | cut -d: -f1)
  upload_at=$(grep -nx '      - name: Upload the case times' <<<"$job" | head -n 1 | cut -d: -f1)
  [ -n "$tests_at" ] && [ -n "$upload_at" ] && [ "$tests_at" -lt "$upload_at" ] ||
    fail "the shard job does not upload the case times after npm test has run"
  # The matrix is the list of shards alone, so the matrix makes one job for
  # each, and strategy.job-total is how many shards there are.
  matrix=$(awk '/^      matrix:$/ { on = 1; next } on && /^      [^ ]/ { exit } on && /^    [^ ]/ { exit } on' <<<"$job")
  [ "$(wc -l <<<"$matrix" | tr -d ' ')" = 1 ] || fail "the matrix has more than the list of shards: $matrix"
  list=$(sed -n 's/^        shard: \[\(.*\)\]$/\1/p' <<<"$matrix")
  [ -n "$list" ] || { fail "the matrix has no list of shards: $matrix"; return; }
  for k in $(tr ',' ' ' <<<"$list"); do
    n=$((n + 1))
    [ "$k" = "$n" ] || fail "the shards are not numbered 1 to n: $list"
  done
  [ "$n" -ge 2 ] || fail "the suite runs in $n shard, not split: $list"
  # Every job but the shards' and the check's runs nothing.
  [ "$(workflow_block jobs: | grep -cE '^  [^[:space:]]')" = 2 ] ||
    fail "the workflow has other jobs than shard and tests"
}

# The check the pull request shows is the job named tests, which waits for
# every shard, runs in every run, and passes only when every shard passed:
# its step is run here as the runner runs it, with each result the shards
# can have. A run that is cancelled, as when an edit right after a push
# cancels the push's run of the same commit, still runs it, and it fails, so
# that the commit shows a failing tests job until the newer run's ends, never
# a skipped one, which a required check takes for passed.
case_pr_check_passes_only_when_every_shard_passed() {
  local job script result
  job=$(workflow_job tests)
  [ -n "$job" ] || { fail "the workflow has no job named tests"; return; }
  grep -qx '    needs: shard' <<<"$job" || fail "the tests job does not wait for the shards"
  grep -qx '    if: ${{ always() }}' <<<"$job" ||
    fail "the tests job does not run in every run, a cancelled one too"
  # A step's own if is success() unless it says otherwise, which is false in
  # a run that was cancelled, and a job whose steps all were skipped passes.
  step_has 'Check every shard passed' 'if: ${{ always() }}'
  ! grep -qE '^    name:' <<<"$job" || fail "the tests job has a name of its own, which the check would show instead of tests"
  step_has 'Check every shard passed' 'SHARDS: ${{ needs.shard.result }}'
  script=$(workflow_step 'Check every shard passed' | sed -n '/^run: |$/,$p' | sed 1d)
  [ -n "$script" ] || { fail "the step 'Check every shard passed' runs no script"; return; }
  for result in success failure cancelled skipped ''; do
    if SHARDS=$result bash -e -c "$script" >/dev/null 2>&1; then
      [ "$result" = success ] || fail "the tests job passed when the shards' result was '$result'"
    else
      [ "$result" != success ] || fail "the tests job failed when every shard passed"
    fi
  done
}

# main takes only a branch whose tests check passed on GitHub Actions while it
# was up to date with main: the ruleset's one rule requires exactly the check
# the job named tests gives, strictly, on the default branch alone, and it is
# enforced, not only evaluated.
case_main_requires_the_tests_check_on_an_up_to_date_branch() {
  local got want
  [ -n "$(workflow_job tests)" ] || fail "the workflow has no job named tests for the ruleset to require"
  got=$(jq -c '{target, enforcement, conditions}' "$RULESET" 2>&1)
  want='{"target":"branch","enforcement":"active","conditions":{"ref_name":{"include":["~DEFAULT_BRANCH"],"exclude":[]}}}'
  [ "$got" = "$want" ] || fail "the ruleset does not enforce itself on the default branch alone: $got"
  got=$(jq -c '[.rules[].type]' "$RULESET" 2>&1)
  [ "$got" = '["required_status_checks"]' ] || fail "the ruleset's rules are not the required check alone: $got"
  got=$(jq -c '.rules[0].parameters.required_status_checks' "$RULESET" 2>&1)
  # 15368 is GitHub Actions, so that no other app can post a check named tests.
  [ "$got" = '[{"context":"tests","integration_id":15368}]' ] ||
    fail "the ruleset does not require exactly the tests check from GitHub Actions: $got"
  got=$(jq -c '.rules[0].parameters.strict_required_status_checks_policy' "$RULESET" 2>&1)
  [ "$got" = true ] || fail "the ruleset does not require the branch to be up to date with main: $got"
}

# The admin, and only the admin, may get past the rule: on a pull request by
# choosing to merge without waiting for it, and with a push straight to main,
# as a release's version commit is pushed (guide/releasing.md), which goes
# through unasked, git only printing that it bypassed the rule.
case_main_lets_the_admin_alone_bypass_the_check() {
  local got
  # 5 is the repository role admin.
  got=$(jq -c '.bypass_actors' "$RULESET" 2>&1)
  [ "$got" = '[{"actor_id":5,"actor_type":"RepositoryRole","bypass_mode":"always"}]' ] ||
    fail "the ruleset's bypass is not the admin role's, always: $got"
}
