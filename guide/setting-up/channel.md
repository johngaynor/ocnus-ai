# Setting up a machine: the update channel

The [settings file](profiles.md) also says what `ocnus update` installs on a machine installed through npm, as `"channel": "release"` or `"next"`: the latest release, or the latest merge build.
It is `release` until you choose otherwise: with no `"channel"` in the file, or no file, and `install` and `update` never write one.

```sh
ocnus channel            # say which is set (--json for programs)
ocnus channel next       # have ocnus update install the latest merge build
ocnus channel release    # have it install the latest release again
ocnus update --next      # install the latest merge build once, without changing the channel
```

On `release`, `ocnus update` installs `@johngaynor/ocnus@latest`, which only a release moves (see [Releasing](../releasing.md)).
It names the tag, so it goes back to the latest release from a newer merge build too.
On `next`, it installs `@johngaynor/ocnus@next`, the merge build each push to `main` publishes once the whole test suite has passed on it.
`update` says which it installs, and why, as in `Updating ocnus with npm (@johngaynor/ocnus@next, since the channel is next)`.
`update --next` installs the latest merge build for that one run: the file is left as it is, and the next plain `update` follows the channel again.
`--json` prints it as one line, such as `{"file":"…/settings.json","channel":"release"}`.
`release` and `next` leave the rest of the file as it is, and anything else is refused, with the file left as it was; a `"channel"` that is not `"release"` or `"next"` makes the file not valid settings.
A file that is not valid settings stops an npm `update` before npm runs, saying what in it is wrong, since going on to the latest release would quietly undo `next`.
`update --next` and `OCNUS_NPM_SPEC` each name what to install, so with either it goes on.

`OCNUS_NPM_SPEC`, when set, is what `update` installs, whatever the channel, with `--next` too: it is for trying a package, such as a version or a tarball, and `ocnus channel` says when it is set.
Set in your shell or in ocnus's env file, it decides every `update` until you remove it, so stay on merge builds with the channel, not with it.

A clone of ocnus updates with `git pull`, so the channel has no effect there.
`ocnus channel` still shows and sets it, and says so, and `update --next` pulls as `update` does, saying that `--next` has no effect on a clone.
A release from before the channel has no `ocnus channel`, and its `update` installs the latest release whatever the file says.
In Herdr, the settings button shows it as Update channel, and switches it with a click.
