# Setting up a machine: billing

The [settings file](profiles.md) also says which account every agent `task new` and `task build` start runs on, as `"billing": "subscription"` or `"api"`: your Claude subscription, or an Anthropic API key you save for ocnus.
It is the subscription until you choose otherwise: with no `"billing"` in the file, or no file, and `install` and `update` never write one.
Claude Code sessions you start yourself keep their own login either way.

```sh
ocnus billing                  # say which is set, and whether a key is saved (--json for programs)
ocnus billing key              # save an Anthropic API key: it asks for it, or reads it from stdin
ocnus billing api              # run every agent on that key
ocnus billing subscription     # run them on the subscription again
```

`billing key` saves the key in ocnus's env file, as `linear key` saves the Linear key: it is never an argument, the file is left readable by you alone, and a linked env file, or one in a git repo, is left alone.
Only a key that starts `sk-ant-` is taken, and it is not checked with Anthropic.
On `api`, `claude` starts with an `apiKeyHelper` in `--settings=`, beside its `statusLine`, a command it runs to ask ocnus for the key, so the key is in no argument and in no agent's environment, and the agent starts without asking whether to use it.
An `ANTHROPIC_API_KEY` or `ANTHROPIC_AUTH_TOKEN` you export is still kept from it, and is never taken for the saved key.
On `api` with no key saved, `task new` and `task build` stop before an agent starts, and say how to save one.
A change reaches the next agent started; one already running keeps the account it started on.
The profiles' model and effort hold either way, and the `ocnus-reviewer` and `ocnus-verifier` subagents bill as the session they run in.
`--json` prints it as one line, such as `{"file":"…/settings.json","billing":"subscription","key":true}`.
`api` and `subscription` leave the rest of the file as it is, and anything else is refused, with the file left as it was; a `"billing"` that is not `"subscription"` or `"api"` makes the file not valid settings.
A Claude Code whose own `/login` is a Console API key uses that key whatever is set here.

`ocnus status` shows billing below the Linear key: a `mode` line saying which is set, and a `key` line saying whether a key is saved, never the key itself.
On `api` with no key saved, a `problem` line takes the `key` line's place, saying to run `ocnus billing key`, and `status` exits non-zero.
In Herdr, the settings button shows which is set and switches it with a click, through `billing subscription` and `billing api`; the key is saved in a terminal, with `billing key`.
