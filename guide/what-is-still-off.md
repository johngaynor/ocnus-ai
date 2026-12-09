# What is still off

`task start` runs no repo's `setup` recipe unless `OCNUS_SETUP=1` is set, while the local environment each task gets is worked out.
Until then the build step itself installs into each worktree what the tests need, and [`just`](https://just.systems) matters only once setup is on; see [what a repo provides](../herdr/guide/what-a-repo-provides.md).
On Linux, the CPU mod in the `default` layout shows an error where its reading would be, since it reads macOS's `/usr/bin/top`, and so does the Memory mod above it, which reads macOS's `sysctl`, `vm_stat`, `ps`, `perl` and `top`.
