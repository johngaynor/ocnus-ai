# Releasing

This is how a release of ocnus is cut, and how each push to `main` is published as a merge build.

## Picking the level

Look at the commits since the last release tag (`git describe --tags --abbrev=0`; if there is no tag, since the commit that set the current version):

- **major**: a change that breaks a machine already set up, such as renaming or removing a layout, mod or CLI command.
- **minor**: at least one `feat:` commit.
- **patch**: only `fix:`, `docs:`, `chore:`, `refactor:` or `test:` commits.

If the level is unclear, ask the user.

## Cutting the release

On an up-to-date `main` with a clean working tree:

```sh
npm test
npm version <patch|minor|major>   # edits package.json, commits, tags vX.Y.Z
git push --follow-tags
gh release create vX.Y.Z --generate-notes
```

The version commit has no pull request, so the `npm test` above is the first test run of what it releases.
Its push to `main` runs the whole suite on it again on GitHub, in the `Publish to npm` workflow's run for that push, which gives the commit its `tests` check.
`git push --follow-tags` pushes the version commit straight to `main`, which the ruleset on `main` refuses to anyone but the admin.
The admin's push gets past it as a bypass, and git prints "Bypassed rule violations" for it (see [Pull request checks](pull-request-checks.md)).
Publishing the GitHub release starts the `Publish to npm` workflow, which runs no tests of its own: its `release` job waits for the suite to pass in the push run of the commit the tag names, then checks the tag against `package.json` and publishes.
The push starts a run of its own, for a merge build, so name the release's run when you watch it:

```sh
gh run watch --exit-status "$(gh run list --workflow publish.yml --event release --limit 1 --json databaseId --jq '.[0].databaseId')"
```

Then `npm view @johngaynor/ocnus version`.
npm can take a few minutes to show a new version, so right after the run it may still print the old one.

A published version can never be published again.
If a release is wrong, fix it and release the next patch version.
Do not delete or move tags.

Never run `npm publish` by hand.
The workflow signs in to npm by [trusted publishing](https://docs.npmjs.com/trusted-publishers), so there is no npm token; do not add one.

## Merge builds

Every push to `main` starts the same workflow, which runs the whole suite on the push's commit and, once it has passed, publishes a merge build under the npm tag `next`.
Its number is `X.Y.(Z+1)-next.N`, as in `0.4.1-next.3`: `X.Y.Z` is the version in `package.json`, and `N` is the number of commits since the tag `vX.Y.Z`.
`.github/scripts/merge-build-version.sh` works it out in the workflow, and nothing is committed.
The commit `npm version` makes is a push too, so a release also publishes `X.Y.(Z+1)-next.0`.

`ocnus update` installs a merge build only on a machine whose update channel is `next`, or when asked for one run (see [Setting up a machine: the update channel](setting-up/channel.md)).
To stay on merge builds on a machine that was installed through npm:

```sh
ocnus channel next
ocnus update
```

To try one once, without changing the channel, run `ocnus update --next`.
`ocnus channel release`, then `ocnus update`, puts that machine back on the latest release, even from a newer merge build.
`OCNUS_NPM_SPEC`, when set, still decides what `update` installs, whatever the channel, for trying a package such as a version or a tarball.
`npm view @johngaynor/ocnus dist-tags` shows where `latest` and `next` point, and `npm view @johngaynor/ocnus@<version> gitHead` names the commit a version was made from.

In `publish.yml`, the merge build's `npm publish` must keep `--tag next`.
Without a tag npm refuses it, since a prerelease needs one; under `latest` it would reach every machine installed through npm on the `release` channel.
`test/release.sh` pins the workflow's lines that decide what is published, when and under which tag, so an edit to them fails the tests until the tests change too.
A push's run first runs the whole suite on its commit, in the same `shard` jobs and `tests` job as a pull request's check (see [Pull request checks](pull-request-checks.md)), since a commit the admin pushes straight to `main`, past the ruleset, such as a release's version commit, has passed no pull request's check.
The `publish` job needs `tests`, so when the suite fails GitHub skips `publish`, and the run shows it skipped under a failing `tests`: no merge build is published from that commit.
A release's run runs no tests, since its tag names the version commit, which the run for its push has tested already.
Its `release` job first waits, up to two hours, for that push run's `tests` job to end, with `.github/scripts/push-run-tested.sh`, and fails without publishing, saying the release is held, unless `tests` passed there.
A release held this way is published once its run passes: re-run the push run's failed jobs when a case failed by chance, then the release's run, or fix `main` and release the next patch version.

Runs wait their turn, tests and all, so a later push never cancels the run of an earlier one, and every push whose suite passes gets a merge build of its own.
A merge build is never published over a newer one: when `next` is already on a merge build that contains the run's commit, the run fails without publishing (`.github/scripts/next-moves-forward.sh`).
That is what re-running an old run does, so re-run a failed merge build only when it is for the newest commit on `main`; otherwise the next push publishes.
A push whose `package.json` version has no tag also fails without publishing; that is what happens when a release commit is pushed without `--follow-tags`.

npm takes a few minutes to show a new merge build, and the check on `next` sees the same delay.
So it stops a re-run of an old run, but cannot tell apart two runs that publish within minutes of each other.
GitHub starts waiting runs in the order they were queued, though it does not promise to.
