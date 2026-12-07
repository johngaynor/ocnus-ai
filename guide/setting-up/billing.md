# Setting up a machine: billing

The [settings file](profiles.md) also says which account every agent `task new` and `task build` start runs on, as `"billing": "subscription"` or `"api"` beside `"profiles"`: your Claude subscription, or an Anthropic API key you save for ocnus.
Claude Code sessions you start yourself keep their own login either way.

```sh
ocnus billing                  # say which is set, and whether a key is saved (--json for programs)
ocnus billing key              # save an Anthropic API key: it asks for it, or reads it from stdin
ocnus billing api              # run every agent on that key
ocnus billing subscription     # run them on the subscription again
```

- **It is the subscription until you choose otherwise.**
  With no `"billing"` in the file, or no file, it is the subscription, and `install` and `update` never write one.
  On the subscription, `claude` starts through `env -u ANTHROPIC_API_KEY -u ANTHROPIC_AUTH_TOKEN`, so it runs on the subscription you signed in to with `/login` (see [ocnus's variables](../../herdr/guide/ocnuss-variables.md)).
- **`billing key` saves an Anthropic API key**, as the line `ANTHROPIC_API_KEY=…` in ocnus's env file, as `linear key` saves the Linear key: it asks for the key without showing it, or reads it from stdin, and never takes it as an argument.
  Every other line of the file is kept, and the file is left readable by you alone.
  A linked env file, or one in a git repo, is left alone, and it says which line to add yourself.
  It takes only a key that starts `sk-ant-`, followed by letters, digits, `-` and `_`, and does not check it with Anthropic.
- **`billing` says which is set**, and whether a key is saved, never the key itself.
  `--json` prints the same as one line for programs, with the file it is kept in: `{"file":"…/settings.json","billing":"subscription","key":true}`.
- **`billing api` and `billing subscription` set it**, and leave the rest of the file as it is.
  Anything else is refused, saying what it takes, and the file is left as it was.
  With no file yet, either makes one that names every profile on the defaults.
  `billing api` with no key saved says that `task new` and `task build` stop until one is.
  A `"billing"` that is not `"subscription"` or `"api"` makes the file not valid settings, which each command that shows or sets a setting says, and so do `task new`, `task build` and `ocnus status`.
- **On `api`, the agent runs on the saved key.**
  `claude` starts with `--settings={"hooks":{…},"apiKeyHelper":"OCNUS_HOME='…' '<repo>/cli/ocnus' billing key --print","statusLine":{…}}` after its profile's flags: one `--settings=` holds the helper, the `statusLine` (see [The Usage section](../../herdr/guide/mods/usage.md#the-usage-section)) and the hooks: the one behind the agent's permission prompts and, while the host is recorded, those that mark its time.
  Claude Code runs the helper to get the key, and takes a key from it ahead of the `/login` sign-in, so its `/status` shows the API key, and it starts without asking whether to use it.
  The key is in no argument given to `claude`, `hc` or `herdr-app`, and in no agent's environment: `billing key --print` prints it to Claude Code alone, read from the env file.
  `env` still keeps an exported `ANTHROPIC_API_KEY` or `ANTHROPIC_AUTH_TOKEN` out, since either would come before the helper, and neither is ever taken for the saved key.
- **On `api` with no key saved, `task new` and `task build` stop** before an agent starts, and say to run `ocnus billing key`.
- **A change reaches the next agent started.**
  One already running keeps the account it started on: the helper prints the saved key whatever is set when Claude Code asks, and an agent started on the subscription has no helper.
  What its session uses is recorded as on the account it started on, so `task log` says which each cost is: at API prices, or spent on the key.
- **The profiles' model and effort hold either way.**
  The `ocnus-reviewer` and `ocnus-verifier` subagents bill as the session they run in.
  Another harness, named by `OCNUS_HARNESS`, starts as it always has.
- **A Claude Code signed in to a Console API key** with `/login` uses that key whatever billing says, since Claude Code takes it ahead of anything ocnus sets.
- **`ocnus status` shows it**, below the Linear key: a `mode` line saying which is set, and a `key` line saying whether a key is saved, never the key itself.
  On `api` with no key saved, a `problem` line takes the `key` line's place, saying to run `ocnus billing key`, and `status` exits non-zero (see [Keeping a machine up to date](../../herdr/guide/keeping-a-machine-up-to-date.md)).
- **In Herdr, the settings button shows it and switches it** between subscription and API key with a click, through `billing subscription` and `billing api` (see [The settings button](../../herdr/guide/mods/agent-settings.md#the-settings-button)).
  The key is saved in a terminal, with `ocnus billing key`: the button never asks for it.
  Switched to API key with no key saved, the next `task new` or `task build` stops until one is, and `ocnus status` says so.
- **In a worktree**, `./cli/ocnus billing`, alone or with `--json`, reads as the installed copy does; `api`, `subscription`, `key` and `key --print` are refused.
