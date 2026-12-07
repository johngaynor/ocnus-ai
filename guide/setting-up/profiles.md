# Setting up a machine: the profiles

A phase profile is a Claude Code agent definition: the tools a session has.
When the harness is `claude`, `task new` starts the agent with `ocnus-write-up`, for the write-up phase, and `task build` with `ocnus-build`, for the build phase, so each agent has only the tools its steps use, whatever your own sessions have.
Each also gets Linear's MCP server alone, from [agents/linear-mcp.json](../../agents/linear-mcp.json), not the servers of your own sessions.
Claude Code asks once to sign in to Linear as `linear-server` on a machine where it is not signed in under that name.
Both start `claude` without `ANTHROPIC_API_KEY` and `ANTHROPIC_AUTH_TOKEN`, even when your shell profile or the terminal you run them from exports them, so the agent runs on the Claude subscription you signed in to with `/login`, not on the API, unless you switch every agent to an Anthropic API key you save for ocnus, with `ocnus billing api` (see [Setting up a machine: billing](billing.md)).
See [herdr/guide/ocnuss-variables.md](../../herdr/guide/ocnuss-variables.md).
For a research card, `task new` starts the agent with a third phase profile, `ocnus-research`, which has no `Edit` or `Write` tool and can search and read the web (see [Tasks: research cards](../tasks/research-cards.md)).
`agents/` also holds the `ocnus-defects` subagent, which the review step starts each round for its defect pass (see [Tasks: the review step](../tasks/review-step.md)).
`ocnus install` and `ocnus update` link it into Claude Code's agents folder on every machine, as they link the phase profiles, and `ocnus-build` may start it and no other subagent.
It runs on Opus, as its source says, and is not one of the profiles you can set.

Each of the five profiles you can set, `write-up`, `build`, `research` and the two dev profiles, runs on the model and effort you pick for it, kept in `~/.config/ocnus/settings.json`.
`ocnus install` makes the file, with every profile on Opus at `xhigh` effort, and neither `install` nor `update` changes it once it is there:

```sh
ocnus profile ls                     # each profile's model and effort
ocnus profile set build effort high  # change one
ocnus profile set write-up model sonnet
```

| Profile | Kind | Runs |
|---|---|---|
| `write-up` | phase profile | the agent `task new` starts, for the write-up phase |
| `build` | phase profile | the agent `task build` starts, for the build phase |
| `research` | phase profile | the agent `task new` starts with `ocnus-research`, for a research card |
| `reviewer`, `verifier` | dev profiles | the `ocnus-reviewer` and `ocnus-verifier` subagents, for work on ocnus itself |

A model is one of claude's aliases (`fable`, `opus`, `sonnet`, `haiku`) or a full model name like `claude-opus-5-5`, and an effort is `low`, `medium`, `high`, `xhigh` or `max`.
`profile set` refuses anything else and leaves the file as it was.
`task new` and `task build` start `claude` with `--model=` and `--effort=`, which beat the phase profile's own model and your own Claude Code settings; only `CLAUDE_CODE_EFFORT_LEVEL` beats the effort.
A profile or value the file leaves out is Opus at `xhigh`.
A file that is not valid settings stops `task new` and `task build` before an agent starts, saying what in it is wrong, and `ocnus status` says so too.
The file is read with `jq`.
In Herdr, the settings button, a cog at the right end of the tab bar, or of the banner strip on `vibe`, where the strip shows them too when it has room, shows and changes the same values, and below them [archiving](archiving.md), [the tests setting](test-runs.md), [the breakdown approval](breakdown-approval.md), [billing](billing.md), [the chain](chain.md) and [stacking](stacking.md), each with a click; see [herdr/guide/mods/agent-settings.md](../../herdr/guide/mods/agent-settings.md#the-settings-button).
