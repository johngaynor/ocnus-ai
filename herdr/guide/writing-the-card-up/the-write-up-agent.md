# Writing the card up: the write-up agent

- **`claude` starts with the write-up phase profile**, [../agents/ocnus-write-up.md](../../../agents/ocnus-write-up.md), linked into `~/.claude/agents`, on the `write-up` profile's model and effort: `env -u ANTHROPIC_API_KEY -u ANTHROPIC_AUTH_TOKEN claude --agent=ocnus-write-up --strict-mcp-config --mcp-config=<repo>/agents/linear-mcp.json --model=opus --effort=xhigh`.
  `env` keeps the two variables out, so the agent runs on your Claude subscription (see [ocnus's variables](../ocnuss-variables.md)), and `--settings=` with a `statusLine` comes after `--effort=`, which saves the subscription's usage limits for the Usage section and records what the agent's session uses as the card's (see [The Usage section](../mods/usage.md#the-usage-section)).
  With billing on `api`, that `--settings=` holds an `apiKeyHelper` too, and the agent runs on the Anthropic API key you saved (see [Setting up a machine: billing](../../../guide/setting-up/billing.md)).
  The profile gives the session only the tools the write-up phase uses, the MCP config gives it Linear's server alone, whatever your own sessions have, and the model and effort are the ones `~/.config/ocnus/settings.json` names for the `write-up` profile, which beat your own Claude Code settings (see [Setting up a machine: the profiles](../../../guide/setting-up/profiles.md)).
  Claude Code asks once to sign in to Linear as `linear-server` on a machine where it is not signed in under that name.
  Another harness starts as it is, with no profile, model or effort.
- **The space's folder is trusted first.**
  Claude Code asks "do you trust this folder?" the first time it starts somewhere, which would leave the agent waiting.
  So `space new`, and `task new` before it opens the tab, mark the space's folder as trusted in Claude Code's own file (`~/.claude.json`).
  Only a space folder ocnus made is marked: never a repo, and not a space folder you linked in from somewhere else.
  Where it cannot be done (no `jq`, or Claude Code has never run on the machine), ocnus says so and Claude Code asks once.
- **The agent's first message** is [prompts/task-new.md](../../../prompts/task-new.md) with the card and space filled in.
  It tells the agent to start with `sdlc-define` and follow each skill's handoff block to the next (`sdlc-plan`, then `sdlc-breakdown`), in that one session, and to wait for your approval at the end, then start the build phase.
  With the breakdown approval off, it tells the agent that `sdlc-breakdown` approves a card it has no doubt about by itself, and that the agent then runs `task start` as for your approval (see [Setting up a machine: the breakdown approval](../../../guide/setting-up/breakdown-approval.md)).
  Edit that file to change what the agent is told.
