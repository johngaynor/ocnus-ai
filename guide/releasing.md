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
`ocnus update` does not install those.
To try one on a machine installed through npm:

```sh
OCNUS_NPM_SPEC=@johngaynor/ocnus@next ocnus update
```

A plain `ocnus update` goes back to the latest release.
