# Tasks: the rules hook

Three rules hold for every agent that `task new` and `task build` start, write-up and build agents alike, a researched card's among them, whatever step it is in and whatever its skills say:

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
  On GitLab, it denies `glab mr merge` and its alias `glab mr accept` with any flags, since either merges at once or turns on auto-merge, which it does by default.
  It also denies `glab api` on a merge request's merge path, `…/merge_requests/<iid>/merge`, with any method but `GET`, and `glab api` on GitLab's GraphQL endpoint, such as `glab api graphql`, with a `mergeRequestAccept` mutation.
  It reads the endpoint as GitLab routes it, so it denies a path with a format such as `.json` after it, with a character written as `%XX`, or with a `/` doubled or at its end, too.
- **Turning on auto-merge:** `gh pr merge --auto`, `gh repo edit --enable-auto-merge` but `--enable-auto-merge=false`, `gh api graphql` with an `enablePullRequestAutoMerge` mutation, and `gh api` with a field `allow_auto_merge=` that is not `false`.
  On GitLab, where a push can turn on auto-merge, it denies `git push` with the push option `merge_request.auto_merge` or `merge_request.merge_when_pipeline_succeeds`, whatever its value.
  It finds the option given with `-o` or `--push-option` in any form `git` takes, such as `-o merge_request.auto_merge`, `-omerge_request.auto_merge`, `-fo merge_request.auto_merge`, `--push-option=merge_request.auto_merge` or `--push-opt merge_request.auto_merge`.
  It reads the option as GitLab reads one, so it denies `mr.auto_merge`, with GitLab's short name `mr` for `merge_request`, and an option with spaces around its parts, too.
- **Reading the env file:** a Read, Grep, Glob, Edit or Write on it, and a command that names it by its full path, with `~`, with `$HOME` or `${HOME}`, with `$OCNUS_HOME` or `${OCNUS_HOME}`, with `.` and `..` in it, or through a link to it.

The hook reads a command the way the shell would.
It finds `gh`, `glab` and `git` behind `cd api &&`, a pipe, a `NAME=value`, a full path such as `/opt/homebrew/bin/gh`, `$(…)`, backticks, `bash -c`, `sh -c` and `eval`, and the wrappers `command`, `env`, `exec`, `nohup`, `time` and `xargs`.
It finds `git push` after `git`'s own options too, such as `git -C ../web push`.
It reads the one-letter flags of `gh` and `glab` as they read them, bundled too, as in `-iXPUT`.
It takes the quotes off each word, and skips comments and the bodies of here-documents as data.

## What still runs

Calls that only come near the rules run as they did:

- `gh pr view`, `gh pr create`, and `gh api` reads of a pull request, such as `gh api repos/<owner>/<repo>/pulls/<n>/merge`, which asks whether it has merged.
- `glab mr view`, `glab mr create`, and `glab api` reads of a merge request, such as a `GET` of `…/merge_requests/<iid>` or of its merge path.
- A plain `git push`, and a `git push` with any other push option, such as `merge_request.create`, `merge_request.target=main` or `ci.skip`.
- A search of the repo's files for the words `gh pr merge` or `glab mr merge`, and a commit or a hand-off whose here-document names them or the env file.
- ocnus's own commands that read the env file themselves, such as `ocnus linear read`.

A `~` in single quotes is not expanded, as the shell would not expand it, so `grep -rn '~/.config/ocnus/.env' cli` runs.
A search for the file's full path, or for it with `$HOME` in double quotes, names the file, and is denied.

## What it cannot see

- A query or field read from a file or a here-document, as `-F query=@file` or `--input` gives `gh api` and `glab api`.
- The aliases of `gh`, `glab` and `git`, a script that runs one of them, and any client other than `gh`, `glab` and `git`, such as `curl`.
- A push option that `git` takes from its config rather than from the push's command line, such as `push.pushOption` set in a repo's config, or with `git -c push.pushOption=merge_request.auto_merge push`.
- A read of the env file by a command that does not name it, such as `cat .env` run in ocnus's folder, or a script that reads it.
- The agents that were started before the hook was there, until they are started again, your own Claude Code sessions, the Brainstorm chats, and agents in a harness other than `claude`.

The hook needs `perl` with `JSON::PP`, which macOS ships.
On a machine without them, an agent starts without the hook, with the rest of its settings as they are.
It starts in about 10 ms, and a fault of its own, such as input that is not JSON, lets the call run.
