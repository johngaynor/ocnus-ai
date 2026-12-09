# Setting up a machine: the profiles

A phase profile is a Claude Code agent definition: the tools a session has.
When the harness is `claude`, `task new` starts the agent with `ocnus-write-up`, for the write-up phase, and `task build` with `ocnus-build`, for the build phase, so each agent has only the tools its steps use, whatever your own sessions have.
Each also gets Linear's MCP server alone, from [agents/linear-mcp.json](../../agents/linear-mcp.json), not the servers of your own sessions.
Claude Code asks once to sign in to Linear as `linear-server` on a machine where it is not signed in under that name.
Both start `claude` without `ANTHROPIC_API_KEY` and `ANTHROPIC_AUTH_TOKEN`, even when your shell profile or the terminal you run them from exports them, so the agent runs on the Claude subscription you signed in to with `/login`, not on the API, unless you switch every agent to an Anthropic API key you save for ocnus, with `ocnus billing api` (see [Setting up a machine: billing](billing.md)).
See [herdr/guide/ocnuss-variables.md](../../herdr/guide/ocnuss-variables.md).
A card researched before its write-up runs on `ocnus-write-up` too, from its research step on, which can search and read the web and has no `Edit` or `Write` tool (see [Tasks: research before the write-up](../tasks/research-cards.md)).
`agents/` also holds the `ocnus-defects` subagent, which the review step starts each round for its defect pass (see [Tasks: the review step](../tasks/review-step.md)).
`ocnus install` and `ocnus update` link it into Claude Code's agents folder on every machine, as they link the phase profiles, and `ocnus-build` may start it and no other subagent.
It runs on Opus, as its source says, and is not one of the profiles you can set.

Each of the four profiles you can set, `write-up`, `build` and the two dev profiles, runs on the model and effort you pick for it, kept in `~/.config/ocnus/settings.json` (`OCNUS_HOME` picks another `~/.config/ocnus`).
It is not Herdr's `settings.json`, nor Claude Code's.

```sh
ocnus profile ls                         # each profile's model and effort, and what starts on it (--json for programs)
ocnus profile set build effort high      # change one value
ocnus profile set write-up model sonnet  # change another
```

| Profile | Kind | What starts on it | How the values reach it |
|---|---|---|---|
| `write-up` | phase profile | the agent `task new` starts, for the write-up phase | `--model=` and `--effort=` on its `claude` command |
| `build` | phase profile | the agent `task build` starts, for the build phase | the same |
| `reviewer` | dev profile | the `ocnus-reviewer` subagent, for work on ocnus itself | written into its file in `~/.claude/agents` |
| `verifier` | dev profile | the `ocnus-verifier` subagent, the same | the same |

- **`install` makes the file**, with every profile on Opus at `xhigh` effort, and `update` makes it again when it is missing.
  Neither changes a file that is there, even one that is not valid settings.
  A file made before the research profile went still names `research`, which is read past and left in the file, so every agent starts as it did.
- **`profile ls` shows each profile's model and effort**, and what starts on it.
  `--json` prints them as one line for programs, with the models and efforts there are to choose from; the settings button reads it.
- **`profile set` changes one value**, and the file then holds it.
  It takes a model that is one of claude's aliases (`fable`, `opus`, `sonnet`, `haiku`) or a full model name like `claude-opus-5-5` or `claude-opus-5-5[1m]`, an effort of `low`, `medium`, `high`, `xhigh` or `max`, and one of the four profiles.
  Anything else is refused, saying what it takes, and the file is left as it was.
  `research` is refused too, saying that a researched card runs on `write-up`, which is the one to set for it.
  With no file yet, it makes one that names every profile.
- **The next agent starts with it.**
  A change reaches the next `task new` or `task build`, not an agent that is already running.
  `--model=` and `--effort=` beat the phase profile's own `model:` and your own Claude Code settings; only `CLAUDE_CODE_EFFORT_LEVEL` beats the effort.
- **A profile or a value the file leaves out is Opus at `xhigh`**, and so is every profile when there is no file.
- **A file that is not valid settings stops `task new` and `task build`** before an agent starts, and says what in it is wrong, such as that it is not JSON, that it names a profile that is not one of the five, or that a model, an effort or another setting has a value ocnus does not take.
  `profile ls` and `profile set` stop the same way, and `ocnus status` reports it as a problem.
  Fix the file, or move it aside to go back to the defaults.
- **The dev profiles, the reviewer and the verifier, are written, not linked.**
  A subagent runs on the model and effort in its own file, and the Agent tool cannot give it an effort.
  So a clone of ocnus writes [.claude/profiles/](../../.claude/profiles/)`ocnus-reviewer.md` and `ocnus-verifier.md` into `~/.claude/agents`, with `model:` and `effort:` from the settings file and a comment naming the source, at `install`, at `update`, and at each `profile set` for one of them.
  It replaces or removes only a file with that comment: one of your own of the same name is left alone, and named.
  `ocnus status` lists each as `written`, `stale`, `missing` or `skipped`.
  Their names start with `ocnus-`, so they do not take the place of a `reviewer` of your own.
  An npm install writes neither, since only a clone works on ocnus.
- **It needs `jq`.**
  The file is read with it: without it `profile` stops and says so, and `task new` and `task build` stop only when there is a file to read.
- **Another harness**, named by `OCNUS_HARNESS`, starts with no model or effort, as before, and the file is not read.
- **In Herdr, the settings button shows and changes the same values**, with a click: a cog at the right end of the tab bar, or of the banner strip on `vibe`, where the strip shows them too when it has room (see [The settings button](../../herdr/guide/mods/agent-settings.md#the-settings-button)).
  Below them it shows and changes [archiving](archiving.md), [the tests setting](test-runs.md), [the breakdown approval](breakdown-approval.md), [billing](billing.md), [the chain](chain.md), [stacking](stacking.md), [host recording](../recording-the-host.md) and [the update channel](channel.md), each with a click.
