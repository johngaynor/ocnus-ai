# Tasks: the rules hook

Three rules hold for every agent that `task new` and `task build` start, write-up, research and build agents alike, whatever step it is in and whatever its skills say:

- An agent never merges a pull request.
  You merge each one.
- An agent never turns on auto-merge, for a pull request or for a repo.
- An agent never reads ocnus's env file, `~/.config/ocnus/.env`, or the `.env` in the folder `OCNUS_HOME` names, which holds your keys.

The skills say so too, but a rule that has to hold every time is a hook's to hold.
So each of those agents is given a Claude Code `PreToolUse` hook on every tool, in the same `--settings=` as the hook behind its [permission prompts](permission-prompts.md), whether the host is recorded or not.
It is not a hook in a skill's frontmatter, since a skill's hooks stay on for the rest of its session, and would hold the steps after it to that skill's rules too.
Claude Code runs the hook, `cli/agent-rules`, before each tool call, with the call on stdin.
When the call breaks a rule, the hook denies it, so the call never runs, and the agent is told which rule it broke: that you merge, or that ocnus's `.env` is not for agents to read.
Any other call gets nothing from it, and runs as it would have.

## What it denies

- **Merging:** `gh pr merge` with any flags, `gh api` on a pull request's merge path, `repos/<owner>/<repo>/pulls/<n>/merge`, with any method but `GET`, and `gh api graphql` with a `mergePullRequest` mutation.
- **Turning on auto-merge:** `gh pr merge --auto`, `gh repo edit --enable-auto-merge` but `--enable-auto-merge=false`, `gh api graphql` with an `enablePullRequestAutoMerge` mutation, and `gh api` with a field `allow_auto_merge=` that is not `false`.
- **Reading the env file:** a Read, Grep, Glob, Edit or Write on it, and a command that names it by its full path, with `~`, with `$HOME` or `${HOME}`, with `$OCNUS_HOME` or `${OCNUS_HOME}`, with `.` and `..` in it, or through a link to it.

The hook reads a command the way the shell would.
It finds `gh` behind `cd api &&`, a pipe, a `NAME=value`, a full path such as `/opt/homebrew/bin/gh`, `$(…)`, backticks, `bash -c`, `sh -c` and `eval`, and the wrappers `command`, `env`, `exec`, `nohup`, `time` and `xargs`.
It takes the quotes off each word, and skips comments and the bodies of here-documents as data.

## What still runs

Calls that only come near the rules run as they did:

- `gh pr view`, `gh pr create`, and `gh api` reads of a pull request, such as `gh api repos/<owner>/<repo>/pulls/<n>/merge`, which asks whether it has merged.
- A search of the repo's files for the words `gh pr merge`, and a commit or a hand-off whose here-document names them or the env file.
- ocnus's own commands that read the env file themselves, such as `ocnus linear read`.

A `~` in single quotes is not expanded, as the shell would not expand it, so `grep -rn '~/.config/ocnus/.env' cli` runs.
A search for the file's full path, or for it with `$HOME` in double quotes, names the file, and is denied.

## What it cannot see

- A query or field read from a file or a here-document, as `-F query=@file` or `--input` gives `gh api`.
- `gh`'s aliases, a script that runs `gh`, and any client other than `gh`, such as `curl`.
- A read of the env file by a command that does not name it, such as `cat .env` run in ocnus's folder, or a script that reads it.
- The agents that were started before the hook was there, until they are started again, your own Claude Code sessions, the Brainstorm chats, and agents in a harness other than `claude`.

The hook needs `perl` with `JSON::PP`, which macOS ships.
On a machine without them, an agent starts without the hook, with the rest of its settings as they are.
It starts in about 10 ms, and a fault of its own, such as input that is not JSON, lets the call run.
