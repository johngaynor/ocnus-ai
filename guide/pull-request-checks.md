# Pull request checks

Each push to a pull request, and each edit of it, runs the whole test suite on GitHub, so that a change is tested before it merges.
The workflow is `.github/workflows/tests.yml`, named Tests, and the pull request shows its result as the check `tests`.
`main` requires that check of a pull request before it merges, and each push to `main` runs the same suite again in the publish workflow, which publishes nothing from that commit when it fails (see [Releasing](releasing.md)).

## What main requires

`main` takes a pull request only once its `tests` check has passed on a branch that is up to date with `main`.
So what a pull request lands on `main` has passed on the same tree, and a pull request that is behind `main` shows its merge blocked until it is brought up to date, as with GitHub's Update branch button, and its check passes again.
While its card waits on its merge, ocnus's watch brings such a pull request up to date itself, by GitHub's Update branch, so that nobody has to click it (see [Tasks: ocnus's watch on the merges](tasks/merge-watch.md)).
A push straight to `main` is refused the same way, since its commit has no check that passed, to anyone but the admin.

The rule is a ruleset kept in the repo, `.github/rulesets/main.json`, in the form GitHub's rulesets API takes.
It targets the default branch alone, and requires the check `tests` from GitHub Actions, with the branch up to date.
The admin role may bypass it, always, and nobody else may.
On a pull request, the admin gets past it only by choosing to merge without waiting for the requirements.
A push straight to `main` by the admin is never refused and asks nothing: it goes through, and git only prints "Bypassed rule violations" after it, as for a release's version commit (see [Releasing](releasing.md)).
Such a commit has passed no `tests` check, but the publish workflow runs the whole suite on it, and publishes nothing from it unless the suite passes.
Every push made with the admin's sign-in can do this, an agent's on this machine too, so push straight to `main` only to cut a release, after `npm test` has passed on that tree.
`test/pr-checks.sh` pins what the file requires and who may bypass it.

Editing the file changes nothing on GitHub until the admin applies it.
Run these from a checkout of `main` with the file as it should be, signed in to `gh` as the admin.
The first time, create the ruleset:

```sh
gh api --method POST 'repos/{owner}/{repo}/rulesets' --input .github/rulesets/main.json
```

After a change to the file, update the ruleset in place, by its id:

```sh
id=$(gh api 'repos/{owner}/{repo}/rulesets' --jq '.[] | select(.name == "main requires the tests check") | .id')
gh api --method PUT "repos/{owner}/{repo}/rulesets/$id" --input .github/rulesets/main.json
```

`gh api 'repos/{owner}/{repo}/rules/branches/main'` shows the rules `main` has on GitHub now.

## Which pull requests it runs on

It runs whatever branch the pull request goes into, `main` or the slice below's branch of a stacked slice.
GitHub runs no workflow for a push while the pull request has a merge conflict.
Once the slice below is squash-merged, ocnus rebases the slice above onto `main` and pushes it while its pull request still goes into the slice below's branch, which that push can conflict with, so the push runs nothing.
Moving the pull request into `main` is an edit, which runs the whole check on its last commit.
So the check runs on every edit, of the title or the body too, which runs it again on the same commit.
No job is skipped for an edit, since a `tests` job left skipped is taken for passed by a ruleset that requires it.

## What runs

The suite is split into shards, 8 today, which run side by side on GitHub's runners, one job each, named `shard 1` to `shard 8`.
Each runs `npm test` with `OCNUS_TEST_SHARD=<i>/<n>`, which has `test/run.sh` run only the i-th of n shards of the cases a whole run would run.
The cases are split among the shards by how long each takes, from the times in `test/case-times`, a line for each case, `<wall seconds> <area> <case>`.
The run takes the cases slowest first, and gives each to the shard with the least time so far, the lowest of those that tie, so that no two shards' totals differ by more than the longest case.
Every shard works this split out for itself from the same commit, so the shards together run each case once.
A case with no time in the list, such as a new case or a new area's, weighs the median of the times there until the list is brought up to date, so a new area or case needs no change to the workflow.
Each shard writes its cases' times with `OCNUS_TEST_TIMES`, and a shard that passed uploads them as the artifact `case-times-<i>-of-<n>`, which [Bringing the case times up to date](#bringing-the-case-times-up-to-date) reads.
A shard that fails does not stop the others, so one run shows every case that fails.

The job `tests` waits for every shard, and passes only when each of them passed.
It is the check to wait for, and its name stays `tests` however many shards there are, so that a ruleset can require it by that name.
The publish workflow runs the same two jobs on each push to `main`, line for line but for an `if` that runs them on a push alone, and `test/release.sh` fails until the two stay the same.

The check is meant to take 3.5 minutes at most, from its first job's start to the end of `tests`, when no other check or run of the publish workflow is going at the same time.
A shard that has not ended after 20 minutes is stopped, and fails.

## What it waits behind

Each pull request's runs are in a concurrency group of their own, `tests-<the pull request's number>`.
So a check never waits behind a run of the publish workflow on `main`, whose groups are `publish-*` and which cancels nothing, nor behind another pull request's check.
A newer push to the same pull request cancels the run of the older push, which then shows as cancelled, and only the newest push's run counts.
An edit cancels the run before it too, and runs the whole check again on the same commit.
The `tests` job runs in a cancelled run too, and fails there, so that the commit shows a failing `tests` until the newer run's ends, never a skipped one, which a ruleset that requires it would take for passed.

## Changing the number of shards

Change the list of shards in the `shard` job's matrix, as `shard: [1, 2, 3, 4, 5, 6]` for 6, and nothing else, in `tests.yml` and in `publish.yml` alike.
Each shard is given the number of jobs the matrix makes as its n, so the shards always cover the whole suite, and the split by case time is worked out again for the new n.
`test/pr-checks.sh` checks that the list runs from 1 to n with nothing else in the matrix.

On a machine, one shard runs on its own with `OCNUS_TEST_SHARD=<i>/<n> npm test`, split by the same times as on GitHub.
Add `OCNUS_TEST_TIMES=<file>` to see each of its cases' times, and how long the shard's cases take together.

## Bringing the case times up to date

The split is only as even as the times in `test/case-times`, so bring them up to date when cases come to take more or less time than their line says, or when many new cases have the median time.
Run `scripts/refresh-case-times --run` from a clone, signed in to `gh`, then commit `test/case-times` in a pull request of its own.
It fetches the case times every shard of the newest Tests run that passed uploaded, keeps the wall time of each case that passed, and writes the whole list again, sorted by area and then case, so a case that has gone loses its line.
`scripts/refresh-case-times --run <run id>` reads a run named by its id instead, and `scripts/refresh-case-times <file>...` reads times files that `OCNUS_TEST_TIMES` wrote on a machine.
It refuses, writing nothing, a run that lacks any shard's case times, as when a shard failed, since every case in that shard would lose its time.
Take the times from GitHub's runners where you can: the cases run there at another pace than on a Mac, and the split weighs each case against the others.

## Running a check again

Running a check again is yours to do, never an agent's.
A failed check is not run again to get past it: a failure the card's change caused is fixed in the pull request, and a flaky test is fixed on a card of its own.
So the `sdlc-pr` skill tells an agent never to run a failed check again, and the [rules hook](tasks/rules-hook.md) denies an agent's command that does, such as `gh run rerun`.

To run a pull request's check again without a new push, open its run from the pull request's Checks tab and choose Re-run all jobs, or Re-run failed jobs to run only the shards that failed, then `tests` after them.
From the command line, `gh run list --workflow tests.yml --branch <the pull request's branch>` lists its runs, and `gh run rerun <run id>`, or `gh run rerun <run id> --failed`, runs one again.
`gh run view <run id> --json jobs` gives each job's start and end, which show how long the check took.

## Tracing removals from the shared copy

The workflow `.github/workflows/trace.yml`, named Trace, runs the whole suite as the Tests check does, with a tracer that logs every removal from a test run's shared copy of the read-only trees.
That copy is the folder `shared`, or `shared.tmp` while it is being built, in the run's own folder, `ocnus-test-run.<the run's pid>.XXXXXX` in TMPDIR.
It is for finding what removes files from that copy partway through a run, which happens only on GitHub's Linux runners.
It runs only when dispatched by hand, never on a pull request or a push, and it can only read the repo.

Dispatch it with `gh workflow run trace.yml --ref <branch>`, or with Run workflow on its page in the Actions tab.
GitHub dispatches a workflow only once its file is on the default branch, so it can run only since it reached `main`, on `main` or on another branch named with `--ref`.
`gh run list --workflow trace.yml` lists its runs, and `gh run watch <run id>` follows one.

Its `shard` and `tests` jobs are those of `tests.yml`, line for line, but for the tracer's own steps, so that it runs every case in the same 8 shards, and `test/pr-checks.sh` fails until they are.
It retries no shard and skips no case, and its `tests` job passes only when every shard passed.
Each shard installs bpftrace on the runner, then starts `.github/scripts/trace-shared.bt`, which traces `vfs_unlink`, `vfs_rmdir` and `vfs_rename` in the kernel.
Before `npm test`, it removes a file from a folder named as a run's shared copy is, `ocnus-test-run.trace-check/shared`, and waits until the log shows that test removal, the canary.
After `npm test`, however it ended, it stops the tracer, judges the log and uploads it.

Each line of the log starts with the time it was written, then says what happened:

- `tracing`: the tracer has every probe in place.
- `run pid=<pid> ppid=<ppid>`: a test run started, the one whose folder is named for that pid.
- `case pid=<pid> ppid=<ppid> area=<area> case=<case>`: a case started, as `run.sh --case`.
- `exit pid=<pid>`: a test run's process ended.
- `try id=<id> op=<op> run=<run's folder> copy=<shared|shared.tmp> path=<path> pid=<pid> comm=<command>`: something tried to remove a file or folder from a shared copy.
  `op` is `unlink` for a file, `rmdir` for a folder, `rename-from` for one moved away from its place, and `rename-over` for one a rename wrote over.
  `path` is the last six names of its path.
- `who id=<id> parents=<pid>:<command>,...`: the parent processes of what made the `try` with that id, the nearest first, four levels up.
- `done id=<id> ret=<ret>`: what the `try` with that id came to, 0 when it was removed, or the error it failed with, as -2 for no such file.

The step Check the trace prints each removal with how it was judged, the case it came from, read from the pids of its process and its parents, and its result, then how many were judged each way.
A removal from the shared copy of a run that is going, from its `run` line to its `exit` line, made by anything but that run's own `run.sh`, is unexpected, and fails the shard, an attempt that failed too.
So is a removal from a copy whose run the log never saw start, and one from a going run's copy with no `who` line.
But the copy is read-only, so such an attempt that came to -13, Permission denied, removed nothing: it is marked refused, counted apart, and fails nothing.
The rest are marked expected: the run's own removal of its folder as it ends, a removal once its run has ended, as the run after a run killed with `kill -9` makes, and the removals inside `shared.tmp` while the copy is built.
The shard fails too when the log does not show the canary removed.

Each shard uploads its log and what was judged of it as the artifact `trace-<i>-of-<n>`, which holds `trace.log` and `trace-judged.log`, even when its tests failed.
Download them from the run's page, or with `gh run download <run id> --pattern 'trace-*'`.
