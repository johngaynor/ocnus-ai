# Releasing

A machine installed through npm gets changes only from a release:

```sh
npm version patch        # or minor / major; commits and tags vX.Y.Z
git push --follow-tags
```

Then publish a GitHub release for that tag.
The `Publish to npm` workflow runs the tests and publishes the package.
It signs in to npm by [trusted publishing](https://docs.npmjs.com/trusted-publishers), so there is no token to keep.

Every push to `main` is published too, as a merge build under the npm tag `next` (`0.4.1-next.3`, for example).
`ocnus update` installs those only on a machine whose update channel is `next` (see [Setting up a machine: the update channel](setting-up/channel.md)).
To stay on them on a machine installed through npm:

```sh
ocnus channel next
ocnus update
```

To try one once, without changing the channel, run `ocnus update --next`.
To go back to the latest release, even from a newer merge build:

```sh
ocnus channel release
ocnus update
```
