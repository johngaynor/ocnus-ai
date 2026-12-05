# Agent settings

Each of the four profiles you can set, `write-up`, `build` and the two dev profiles, runs on a model and an effort of its own, kept in `~/.config/ocnus/settings.json` (`OCNUS_HOME` picks another `~/.config/ocnus`).
It is not Herdr's `settings.json`, nor Claude Code's.
The research phase profile, `ocnus-research`, has none of its own: it runs on the `write-up` profile's.

```sh
ocnus profile ls [--json]
ocnus profile set <profile> <model|effort> <value>
```

| Profile | Kind | What starts on it | How the values reach it |
|---|---|---|---|
| `write-up` | phase profile | the agent `task new` starts, for the write-up phase, or with `ocnus-research` for a research card | `--model=` and `--effort=` on its `claude` command |
| `build` | phase profile | the agent `task build` starts, for the build phase | the same |
| `reviewer` | dev profile | the `ocnus-reviewer` subagent, for work on ocnus itself | written into its file in `~/.claude/agents` |
| `verifier` | dev profile | the `ocnus-verifier` subagent, the same | the same |

- **`install` makes the file**, with every profile on Opus at `xhigh` effort, and `update` makes it again when it is missing.
  Neither changes a file that is there, even one that is not valid settings.
- **`profile ls` shows each profile's model and effort**, and what starts on it.
  `--json` prints them as one line for programs, with the models and efforts there are to choose from; the settings button reads it.
- **`profile set` changes one value**, and the file then holds it.
  It takes a model that is one of claude's aliases (`fable`, `opus`, `sonnet`, `haiku`) or a full model name like `claude-opus-5-5` or `claude-opus-5-5[1m]`, an effort of `low`, `medium`, `high`, `xhigh` or `max`, and one of the four profiles.
  Anything else is refused, saying what it takes, and the file is left as it was.
  With no file yet, it makes one that names every profile.
- **The next agent starts with it.**
  A change reaches the next `task new` or `task build`, not an agent that is already running.
  `--model=` and `--effort=` beat the phase profile's own `model:` and your own Claude Code settings; only `CLAUDE_CODE_EFFORT_LEVEL` beats the effort.
- **A profile or a value the file leaves out is Opus at `xhigh`**, and so is every profile when there is no file.
- **A file that is not valid settings stops `task new` and `task build`** before an agent starts, and says what in it is wrong: not JSON, a profile that is not one of the four, or a model or effort it does not take.
  `profile ls` and `profile set` stop the same way, and `ocnus status` reports it as a problem.
  Fix the file, or move it aside to go back to the defaults.
- **The dev profiles, the reviewer and the verifier, are written, not linked.**
  A subagent runs on the model and effort in its own file, and the Agent tool cannot give it an effort.
  So a clone of ocnus writes [../../.claude/profiles/](../../.claude/profiles/)`ocnus-reviewer.md` and `ocnus-verifier.md` into `~/.claude/agents`, with `model:` and `effort:` from the settings file and a comment naming the source, at `install`, at `update`, and at each `profile set` for one of them.
  It replaces or removes only a file with that comment: one of your own of the same name is left alone, and named.
  `ocnus status` lists each as `written`, `stale`, `missing` or `skipped`.
  Their names start with `ocnus-`, so they do not take the place of a `reviewer` of your own.
  An npm install writes neither, since only a clone works on ocnus.
- **It needs `jq`.**
  Without it `profile` stops and says so, and `task new` and `task build` stop only when there is a file to read.
- **Another harness**, named by `OCNUS_HARNESS`, starts with no model or effort, as before, and the file is not read.
