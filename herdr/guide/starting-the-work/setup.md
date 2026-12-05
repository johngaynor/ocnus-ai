# Starting the work: setup

- **Setup is off for now**, while the local environment each task gets is worked out.
  The output says it was not run.
  Set `OCNUS_SETUP=1` (see [ocnus's variables](../../README.md#ocnuss-variables)) to turn it on.
  The next two points describe it when it is on, and groups in targets only matter then.
- **Setup runs in the tab.**
  For each repo that has a `setup` recipe (see [What a repo provides](../../README.md#what-a-repo-provides)), `just setup`, followed by the target's groups if it named any, is the first part of the tab's command, so `task start` returns within a second or two and you watch the install where you will work.
  With several repos they run one after another, and one that fails stops the rest, and the agent with them.
  A repo without the recipe is skipped and named in the output.
- **Setup never fails the task.**
  The task and its tab are there either way.
  Without `just`, the output says setup was skipped.
