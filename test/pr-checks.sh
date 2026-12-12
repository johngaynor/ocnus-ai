# Tests for the check each pull request runs, whatever branch it goes into:
# the workflow's own text, which cannot be run before it is merged, so its
# lines that decide when it runs, what it waits behind, what it runs and what
# the pull request is shown are pinned. A case here that fails after an edit
# to tests.yml is asking whether the edit was meant. The traced run of the
# whole suite, trace.yml, which is dispatched by hand, is pinned the same
# way, and the step that judges its log is run on logs written here. How a
# run is cut into shards is in test/runner.sh. And the ruleset that makes
# main require that check, kept in the repo for the admin to apply
# (guide/pull-request-checks.md), which is pinned the same way. Sourced by
# test/run.sh.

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

# --- the traced run, dispatched by hand -------------------------------------

TRACE_WORKFLOW=$ROOT/.github/workflows/trace.yml
# The steps trace.yml adds to tests.yml's shard job, in their order: those
# before npm test start the tracer and check it sees the canary, and those
# after it stop it, judge its log and upload it.
TRACE_STEPS_BEFORE='Install bpftrace
Start the tracer
Check the tracer sees a removal'
TRACE_STEPS_AFTER='Stop the tracer
Check the trace
Upload the trace'

# The lines of job $1 of the workflow $WORKFLOW names, without the steps
# named in $2, one name a line, and without blank lines.
job_without_steps() {
  workflow_job "$1" | DROP_STEPS=$2 awk '
    BEGIN { n = split(ENVIRON["DROP_STEPS"], list, "\n"); for (i = 1; i <= n; i++) drop["      - name: " list[i]] = 1 }
    /^      - / { skip = ($0 in drop) }
    !skip && NF'
}

# The trace is run by hand alone, can only read the repo, and its shard and
# tests jobs are tests.yml's, line for line, but for the trace's own steps,
# so that a traced run runs every case, in the same shards, as the Tests
# check does. Nothing in it is retried or let fail, and nothing it adds sets
# what npm test runs with.
case_trace_runs_the_pr_check_s_suite_when_dispatched_by_hand() {
  local WORKFLOW=$TRACE_WORKFLOW job ours theirs name at tests_at
  [ -f "$WORKFLOW" ] || { fail "there is no $WORKFLOW"; return; }
  [ "$(workflow_block on:)" = 'on:
  workflow_dispatch:' ] || fail "the trace does not run when dispatched by hand alone: $(workflow_block on:)"
  [ "$(workflow_block permissions:)" = 'permissions:
  contents: read' ] || fail "the trace's permissions are not exactly contents: read: $(workflow_block permissions:)"
  ! grep -qE '^[[:space:]]+(permissions|id-token|contents):' <<<"$(workflow_block jobs:)" ||
    fail "a job of the trace sets permissions of its own"
  [ "$(workflow_block jobs: | grep -E '^  [^[:space:]]')" = '  shard:
  tests:' ] || fail "the trace's jobs are not shard and tests alone: $(workflow_block jobs: | grep -E '^  [^[:space:]]')"
  [ -z "$(workflow_block env:)" ] || fail "the trace sets env for every job: $(workflow_block env:)"
  ! grep -q GITHUB_ENV <<<"$(workflow_code)" || fail "a step of the trace sets env for the steps after it"
  ! grep -qiE 'continue-on-error|retry|retries|max-attempts' <<<"$(workflow_code)" ||
    fail "the trace lets a step fail or retries one: $(grep -iE 'continue-on-error|retry|retries|max-attempts' <<<"$(workflow_code)")"
  for job in shard tests; do
    ours=$(job_without_steps "$job" "$TRACE_STEPS_BEFORE
$TRACE_STEPS_AFTER")
    theirs=$(WORKFLOW=$ROOT/.github/workflows/tests.yml job_without_steps "$job" '')
    [ -n "$theirs" ] || { fail "tests.yml has no job $job"; continue; }
    [ "$ours" = "$theirs" ] ||
      fail "the trace's $job job is not tests.yml's, but for the trace's steps: $(diff <(printf '%s\n' "$theirs") <(printf '%s\n' "$ours"))"
  done
  # The tracer starts, and is seen to work, before npm test, and is stopped,
  # judged and uploaded after it, however npm test ended.
  job=$(workflow_job shard)
  tests_at=$(grep -nx '      - run: npm test' <<<"$job" | head -n 1 | cut -d: -f1)
  while IFS= read -r name; do
    at=$(grep -nxF "      - name: $name" <<<"$job" | head -n 1 | cut -d: -f1)
    [ -n "$at" ] && [ -n "$tests_at" ] && [ "$at" -lt "$tests_at" ] ||
      fail "the shard job does not have the step '$name' before npm test"
  done <<<"$TRACE_STEPS_BEFORE"
  while IFS= read -r name; do
    at=$(grep -nxF "      - name: $name" <<<"$job" | head -n 1 | cut -d: -f1)
    [ -n "$at" ] && [ -n "$tests_at" ] && [ "$at" -gt "$tests_at" ] ||
      fail "the shard job does not have the step '$name' after npm test"
    step_has "$name" 'if: ${{ always() }}'
  done <<<"$TRACE_STEPS_AFTER"
  grep -qF '.github/scripts/trace-shared.bt' <<<"$(workflow_step 'Start the tracer')" ||
    fail "the step 'Start the tracer' does not run .github/scripts/trace-shared.bt"
  [ -f "$ROOT/.github/scripts/trace-shared.bt" ] || fail "there is no .github/scripts/trace-shared.bt"
  step_has 'Upload the trace' \
    'uses: actions/upload-artifact@v7' \
    'name: trace-${{ matrix.shard }}-of-${{ strategy.job-total }}' \
    '${{ runner.temp }}/trace.log' \
    '${{ runner.temp }}/trace-judged.log'
}

# The step that judges the trace, run here as the runner runs it, on logs
# written as trace-shared.bt writes them. A shard passes only when the log
# shows the canary removed, and no removal from the shared copy of a run
# that is still going, made by anything but that run's own run.sh, attempts
# that failed included, and one whose who line, naming its parents, is
# missing. A run's own removal of its folder, a removal once its run has
# ended and one inside shared.tmp are marked expected. An attempt from a
# going run's copy that the read-only copy refused, with Permission denied
# (-13), removed nothing, so it is marked refused, counted apart, and fails
# nothing. Each removal is printed with its verdict, its parents and the
# case it came from.
case_trace_fails_a_shard_only_on_a_removal_from_a_going_run_s_copy() {
  local WORKFLOW=$TRACE_WORKFLOW script row want log code out part
  script=$(workflow_step 'Check the trace' | sed -n '/^run: |$/,$p' | sed 1d)
  [ -n "$script" ] || { fail "the step 'Check the trace' runs no script"; return; }
  local start='10:00:00 tracing
10:00:01 try id=50 op=unlink run=ocnus-test-run.trace-check copy=shared path=a/b/c/ocnus-test-run.trace-check/shared/canary pid=50 comm=rm
10:00:01 who id=50 parents=40:bash,30:Runner.Worker,20:Runner.Listener,1:systemd
10:00:01 done id=50 ret=0
10:00:02 run pid=100 ppid=90
10:00:03 case pid=200 ppid=101 area=setup case=case_setup_links_the_read_only_trees
10:00:03 try id=210 op=rename-from run=ocnus-test-run.100.Ab12Cd copy=shared.tmp path=ocnus-test-run.100.Ab12Cd/shared.tmp/cli/lib.index.x/index pid=210 comm=mv
10:00:03 who id=210 parents=205:bash,200:bash,101:bash,100:bash
10:00:03 done id=210 ret=0'
  local own='10:00:09 try id=300 op=unlink run=ocnus-test-run.100.Ab12Cd copy=shared path=x/ocnus-test-run.100.Ab12Cd/shared/cli/lib/a.sh pid=300 comm=rm
10:00:09 who id=300 parents=100:bash,90:sh,80:npm,30:Runner.Worker
10:00:09 done id=300 ret=0
10:00:10 exit pid=100'
  local by_case='10:00:05 try id=220 op=unlink run=ocnus-test-run.100.Ab12Cd copy=shared path=x/ocnus-test-run.100.Ab12Cd/shared/skills/sdlc-plan/SKILL.md pid=220 comm=rm
10:00:05 who id=220 parents=215:bash,200:bash,101:bash,100:bash
10:00:05 done id=220 ret=0'
  local failed_by_case='10:00:05 try id=220 op=rmdir run=ocnus-test-run.100.Ab12Cd copy=shared path=x/ocnus-test-run.100.Ab12Cd/shared/skills/sdlc-plan pid=220 comm=rm
10:00:05 who id=220 parents=215:bash,200:bash,101:bash,100:bash
10:00:05 done id=220 ret=-39'
  local refused_by_case='10:00:05 try id=220 op=unlink run=ocnus-test-run.100.Ab12Cd copy=shared path=x/ocnus-test-run.100.Ab12Cd/shared/skills/sdlc-plan/SKILL.md pid=220 comm=rm
10:00:05 who id=220 parents=215:bash,200:bash,101:bash,100:bash
10:00:05 done id=220 ret=-13'
  local after_end='10:00:11 run pid=400 ppid=90
10:00:11 try id=410 op=unlink run=ocnus-test-run.100.Ab12Cd copy=shared path=x/ocnus-test-run.100.Ab12Cd/shared/cli/ocnus pid=410 comm=rm
10:00:11 who id=410 parents=400:bash,90:sh,80:npm,30:Runner.Worker
10:00:11 done id=410 ret=0'
  local unknown='10:00:05 try id=230 op=unlink run=ocnus-test-run.777.Zz99Yy copy=shared path=x/ocnus-test-run.777.Zz99Yy/shared/cli/ocnus pid=230 comm=rm
10:00:05 who id=230 parents=200:bash,101:bash,100:bash,90:sh
10:00:05 done id=230 ret=0'
  local no_who='10:00:05 try id=240 op=unlink run=ocnus-test-run.100.Ab12Cd copy=shared path=x/ocnus-test-run.100.Ab12Cd/shared/cli/ocnus pid=240 comm=rm
10:00:05 done id=240 ret=0'
  local no_canary failed_canary
  no_canary=$(grep -v -e trace-check -e 'id=50 ' <<<"$start")
  failed_canary=${start/done id=50 ret=0/done id=50 ret=-2}
  # <exit code wanted>|<what the log holds, by the names above>|<a line the verdicts hold>
  for row in \
    "0|start own after_end|expected, its run's own run.sh" \
    "0|start own after_end|expected, the copy being built" \
    "0|start own after_end|expected, its run had ended" \
    "0|start own|3 removals: 1 canary, 2 expected, 0 unexpected." \
    "1|no_canary own|FAIL: the trace does not show the canary removed." \
    "1|failed_canary own|FAIL: the trace does not show the canary removed." \
    "1|start by_case own|UNEXPECTED, its run was going and this was not its run.sh" \
    "1|start by_case own|case=setup case_setup_links_the_read_only_trees ret=0" \
    "1|start failed_by_case own|case=setup case_setup_links_the_read_only_trees ret=-39" \
    "0|start refused_by_case own|refused, the copy is read-only: " \
    "0|start refused_by_case own|4 removals: 1 canary, 2 expected, 0 unexpected. 1 refused, with Permission denied, which fails nothing." \
    "1|start unknown own|UNEXPECTED, its run never started under the tracer" \
    "1|start no_who own|UNEXPECTED, its run was going and the log does not say who made it" \
    "1|missing|There is no trace"; do
    want=${row%%|*}
    log=${row#*|}
    log=${log%%|*}
    rm -f "$TMP/trace.log" "$TMP/trace-judged.log"
    if [ "$log" != missing ]; then
      for part in $log; do printf '%s\n' "${!part}"; done > "$TMP/trace.log"
    fi
    code=0
    out=$(TRACE_LOG=$TMP/trace.log TRACE_JUDGED=$TMP/trace-judged.log bash -e -c "$script" 2>&1) || code=$?
    [ "$code" = "$want" ] || fail "$log: exited $code, not $want: $out"
    grep -qF -- "${row##*|}" <<<"$out" || fail "$log: did not print '${row##*|}': $out"
    [ "$log" = missing ] || grep -qF -- "${row##*|}" "$TMP/trace-judged.log" ||
      fail "$log: did not write '${row##*|}' beside the log: $(cat "$TMP/trace-judged.log" 2>&1)"
  done
}

# The step that starts the tracer, run here as the runner runs it, with
# stand-ins for sudo, which takes a moment before it starts bpftrace, as
# the real one does while it reads sudoers, and for bpftrace, which writes
# its first line or refuses its program. The step waits for the tracer while
# sudo is still starting it, and fails, with what bpftrace said, only once
# the tracer has gone without writing its first line.
case_trace_waits_for_the_tracer_while_sudo_starts_it() {
  local WORKFLOW=$TRACE_WORKFLOW script row want said code out
  script=$(workflow_step 'Start the tracer' | sed -n '/^run: |$/,$p' | sed 1d)
  [ -n "$script" ] || { fail "the step 'Start the tracer' runs no script"; return; }
  printf '#!/usr/bin/env bash\nsleep 0.3\nexec "$@"\n' | stand_in "$TMP/bin/sudo"
  # <exit code wanted>|<what the stand-in for bpftrace does>|<a line the step prints>
  for row in \
    '0|traces|' \
    '1|refuses|ERROR: Type mismatch' \
    '1|refuses|The tracer stopped before it started tracing:'; do
    want=${row%%|*}
    said=${row##*|}
    case $row in
      *'|traces|'*)
        printf '#!/usr/bin/env bash\nwhile [ $# -gt 0 ]; do [ "$1" != -o ] || out=$2; shift; done\necho "00:00:00 tracing" > "$out"\n' |
          stand_in "$TMP/bin/bpftrace" ;;
      *)
        printf '#!/usr/bin/env bash\necho "ERROR: Type mismatch" >&2\nexit 1\n' | stand_in "$TMP/bin/bpftrace" ;;
    esac
    rm -f "$TMP/trace.log" "$TMP/bpftrace.out"
    code=0
    out=$(TRACE_LOG=$TMP/trace.log TRACE_OUT=$TMP/bpftrace.out bash -e -o pipefail -c "$script" 2>&1) || code=$?
    [ "$code" = "$want" ] || fail "$row: exited $code, not $want: $out"
    [ -z "$said" ] || grep -qF -- "$said" <<<"$out" || fail "$row: did not print '$said': $out"
  done
}
