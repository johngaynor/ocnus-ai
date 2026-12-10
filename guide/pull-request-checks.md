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

The suite is split into shards, 4 today, which run side by side on GitHub's runners, one job each, named `shard 1` to `shard 4`.
Each runs `npm test` with `OCNUS_TEST_SHARD=<i>/<n>`, which has `test/run.sh` run only the i-th of n shards: of the cases a whole run would run, numbered in its order, those whose number is i, i+n, i+2n and so on.
So the shards together run each case once, the large areas, such as the `task-*` areas and `web`, are spread across every shard, and a new area or case needs no change to the workflow.
A shard that fails does not stop the others, so one run shows every case that fails.

The job `tests` waits for every shard, and passes only when each of them passed.
It is the check to wait for, and its name stays `tests` however many shards there are, so that a ruleset can require it by that name.
The publish workflow runs the same two jobs on each push to `main`, line for line but for an `if` that runs them on a push alone, and `test/release.sh` fails until the two stay the same.

The check is meant to take 10 minutes at most, from its first job's start to the end of `tests`.
A shard that has not ended after 20 minutes is stopped, and fails.

## What it waits behind

Each pull request's runs are in a concurrency group of their own, `tests-<the pull request's number>`.
So a check never waits behind a run of the publish workflow on `main`, whose groups are `publish-*` and which cancels nothing, nor behind another pull request's check.
A newer push to the same pull request cancels the run of the older push, which then shows as cancelled, and only the newest push's run counts.
An edit cancels the run before it too, and runs the whole check again on the same commit.
The `tests` job runs in a cancelled run too, and fails there, so that the commit shows a failing `tests` until the newer run's ends, never a skipped one, which a ruleset that requires it would take for passed.

## Changing the number of shards

Change the list of shards in the `shard` job's matrix, as `shard: [1, 2, 3, 4, 5, 6]` for 6, and nothing else.
Each shard is given the number of jobs the matrix makes as its n, so the shards always cover the whole suite.
`test/pr-checks.sh` checks that the list runs from 1 to n with nothing else in the matrix.

To see how the cases would fall into shards, and how long each shard would take, run the whole suite once with each case's times, as `OCNUS_TEST_TIMES=<file> npm test`.
The file's lines are the cases in the order of their numbers, so shard i of n is lines i, i+n, i+2n and so on.
On a machine, one shard runs on its own with `OCNUS_TEST_SHARD=<i>/<n> npm test`.

## Running a check again

Running a check again is yours to do, never an agent's.
A failed check is not run again to get past it: a failure the card's change caused is fixed in the pull request, and a flaky test is fixed on a card of its own.
So the `sdlc-pr` skill tells an agent never to run a failed check again, and the [rules hook](tasks/rules-hook.md) denies an agent's command that does, such as `gh run rerun`.

To run a pull request's check again without a new push, open its run from the pull request's Checks tab and choose Re-run all jobs, or Re-run failed jobs to run only the shards that failed, then `tests` after them.
From the command line, `gh run list --workflow tests.yml --branch <the pull request's branch>` lists its runs, and `gh run rerun <run id>`, or `gh run rerun <run id> --failed`, runs one again.
`gh run view <run id> --json jobs` gives each job's start and end, which show how long the check took.
