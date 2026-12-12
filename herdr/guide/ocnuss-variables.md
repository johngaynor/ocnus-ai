# ocnus's variables

ocnus reads a few environment variables.
Each can be exported in your shell, or written as a `NAME=value` line in ocnus's env file, `~/.config/ocnus/.env`.

| Variable | What it sets |
|---|---|
| `LINEAR_API_KEY` | Your Linear API key. |
| `ANTHROPIC_API_KEY` | The Anthropic API key every agent runs on with billing on `api` (see [Setting up a machine: billing](../../guide/setting-up/billing.md)). |
| `OCNUS_HARNESS` | The harness: the command `task new` and `task build` start the agent with. |
| `OCNUS_SQLITE` | The command that records hand-offs. |
| `OCNUS_BRIEF_MODEL` | The model `task brief` has `claude` make a new brief on, at low effort. |
| `OCNUS_SETUP` | `1` makes `task start` run each repo's `setup` recipe. |
| `OCNUS_NPM_SPEC` | What `ocnus update` installs on a machine installed through npm, whatever the channel, such as a version or a tarball (see [Setting up a machine: the update channel](../../guide/setting-up/channel.md)). |
| `HERDR_APP_HOME` | Herdr's folder. |
| `CLAUDE_CONFIG_DIR` | Claude Code's folder, where skills and phase profiles are linked and the dev profiles written, and where `task brief` finds the transcript of an agent's session. |
| `OCNUS_HOME` | ocnus's own folder. |
| `OCNUS_LIVE` | `1` lets the copy of ocnus in a git worktree of its repo change the machine, for that run (see [Changing things](changing-things.md)). |
| `OCNUS_LINEAR_CACHE` | How many seconds the views share one answer from Linear to a question they repeat, such as `task ls`'s, or `0` to ask Linear every time (see [Linear requests](../../guide/linear-requests.md#sharing-the-answers)). |
| `OCNUS_CALLER` | Who sends the Linear requests of every command run with it, which `ocnus linear usage` counts them under (see [Linear requests](../../guide/linear-requests.md#counting-the-requests)). |
| `OCNUS_SPACE`, `OCNUS_CARD` | The space and the card `task build` names to its agent, so that every command the agent runs has them, and `ocnus tests run` records its test runs as that card's (see [Recording the host](../../guide/recording-the-host/test-runs.md)). |

- `LINEAR_API_KEY`: `ocnus linear key` writes this line for you.
- `ANTHROPIC_API_KEY`: `ocnus billing key` writes this line for you.
  Read from the file alone: an `ANTHROPIC_API_KEY` you export is never taken for it.
- `OCNUS_HARNESS`: `claude` when it is not set, which starts with a phase profile.
  Another harness starts as it is, with no profile.
- `OCNUS_SQLITE`: `sqlite3` when it is not set.
- `OCNUS_BRIEF_MODEL`: `haiku` when it is not set.
  A value that is not a model stops `task brief` before any model call.
- `OCNUS_SETUP`: Off when it is not set, for now.
- `OCNUS_NPM_SPEC`: Not set by default, so the update channel decides what `ocnus update` installs.
  When it is set, it wins over the channel and over `--next`, on every `update` until you remove it, so it is for trying a package, and `ocnus channel` says when it is set.
- `HERDR_APP_HOME`: `~/.config/herdr-app` when it is not set.
- `CLAUDE_CONFIG_DIR`: `~/.claude` when it is not set.
- `OCNUS_HOME`: `~/.config/ocnus` when it is not set.
  Export only: it says where the env file is, so the file cannot set it.
- `OCNUS_LIVE`: Export only, best on the command line: the file cannot set it, so it is never left on.
- `OCNUS_LINEAR_CACHE`: `40` when it is not set, or is not a number.
- `OCNUS_CALLER`: `other` when it is not set.
  Set by ocnus for each agent, as `agent:` and its card, for each chat, as `chat:` and its kind, and for ocnus's watch, as `watch`: the file cannot set it, so it never names every command one caller.
  The `card-list`, `cards`, `digest` and `needs-you` mods set it as they run ocnus, each to its own name, or to `dashboard` for a read of every space's cards, and the web page's server sets it to `web` (see [Linear requests](../../guide/linear-requests.md#counting-the-requests)).
- `OCNUS_SPACE`, `OCNUS_CARD`: Set by `task build`: the file cannot set them, so a test run outside an agent's tab is never named a card.

- **Use the file for anything a Herdr mod's run of ocnus needs.**
  Herdr starts a command without your shell's exports, so a variable set only in your shell profile is missing there.
  The file is read every time, wherever ocnus is started from.
- **A variable you export wins** over its line in the file, unless it is empty: an empty one counts as not set.
- **Of two lines for a name, the last is used**, so a line added at the end takes over.
- **The file is read, never run.**
  A line that is not `NAME=value` is skipped, and nothing in a value is expanded.
  These are allowed: `export` before the name, spaces around the `=`, one pair of quotes around the value, and a `#` comment after a value that has no quotes.
  Only ocnus's own variables are taken from it: the ones in the table, and any other whose name starts with `OCNUS_`.
  A line for anything else, such as `PATH`, is ignored.
- **The keys stay with ocnus.**
  The other variables are passed on to the programs ocnus starts, so they find the same folders it does.
  The Linear key from the file is not: it reaches only `curl`, on its stdin.
  Nor is the Anthropic key: it reaches only Claude Code, from `ocnus billing key --print`, which an agent's `apiKeyHelper` runs.
- **An agent's `claude` runs on your Claude subscription**, unless billing is on `api` (see [Setting up a machine: billing](../../guide/setting-up/billing.md)).
  `task new` and `task build` start `claude` through `env -u ANTHROPIC_API_KEY -u ANTHROPIC_AUTH_TOKEN`.
  Either variable, exported in your shell, would put the agent on the API instead of the subscription you signed in to with `/login`, since Claude Code takes them before that sign-in.
  They are taken out as `claude` starts, not by ocnus: `task new`'s agent starts in a login shell that reads your shell profile again, and that profile may export them.
  `CLAUDE_CODE_OAUTH_TOKEN`, a subscription token, reaches it as it is.
  Another harness starts with every variable, as it always has.
- **A Claude Code session's variables stay out of Herdr.**
  Run from inside Claude Code, as an agent runs it, ocnus has that session's variables, such as `CLAUDECODE` and `CLAUDE_CODE_CHILD_SESSION`.
  It runs `hc` and `herdr-app` without any variable whose name starts with `CLAUDE`, apart from `CLAUDE_CONFIG_DIR`, which reaches them as it is.
  Every other variable reaches them unchanged.
  This is because any `hc` command starts herdr-core when it is not running, and herdr-core keeps the environment it was started with until it is stopped.
  A `claude` in one of its terminals that sees `CLAUDE_CODE_CHILD_SESSION` says transcript saving is off and saves none, so a later `claude --continue` in that tab has nothing to resume.
  - An `hc` command that you or an agent run inside Claude Code, not through ocnus, can still start herdr-core with them.
    That is Herdr's to fix.
  - herdr-core started that way keeps them until it starts again.
    To give it a clean environment, run `hc server restart --fresh` from a terminal outside Herdr.
    Its terminals keep running.
- **Keep the file to yourself.**
  It holds your keys.
  `linear key` and `billing key` make it readable only by you; if you make it by hand, run `chmod 600 ~/.config/ocnus/.env`.
  A file ocnus cannot read stops every command, with a message saying so, rather than being skipped, and so does anything at `.env` that is not a file, such as a folder.
- **A linked env file, or one in a git repo, is left alone.**
  If `.env` is a link, for example into a dotfiles repo, or ocnus's folder is inside a git repo, as it is when GNU Stow links the whole folder into one, `linear key` and `billing key` save nothing and say so, so that the key does not land in that repo.
  Add the `LINEAR_API_KEY` or `ANTHROPIC_API_KEY` line yourself, once the repo ignores the file.
