# Tasks: the rules hook

Five rules hold for every agent that `task new` and `task build` start, write-up and build agents alike, a researched card's among them, whatever step it is in and whatever its skills say:

- An agent never merges a pull request.
  You merge each one.
- An agent never turns on auto-merge, for a pull request or for a repo.
- An agent never runs a pull request's check again, or a merge request's pipeline, to get past a failure, nor starts a workflow or a pipeline by hand.
  A failure its change caused is fixed in the pull request, and a flaky test is fixed on a card of its own.
- An agent never reads ocnus's env file, `~/.config/ocnus/.env`, or the `.env` in the folder `OCNUS_HOME` names, which holds your keys.
- An agent never runs the whole test suite in a card's task in ocnus's repo, unless `scripts/test-areas` says its change needs every area.
  It runs the areas its change needs, and leaves the whole suite to the pull request's checks.

The skills say so too, but a rule that has to hold every time is a hook's to hold.
So each of those agents is given a Claude Code `PreToolUse` hook on every tool, in the same `--settings=` as the hook behind its [permission prompts](permission-prompts.md), whether the host is recorded or not.
It is not a hook in a skill's frontmatter, since a skill's hooks stay on for the rest of its session, and would hold the steps after it to that skill's rules too.
Claude Code runs the hook, `cli/agent-rules`, before each tool call, with the call on stdin.
When the call breaks a rule, the hook denies it, so the call never runs, and the agent is told which rule it broke: that you merge, that it never runs a check again, that ocnus's `.env` is not for agents to read, or that it runs only the test areas its change needs.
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
- **Running a check again:** `gh run rerun` and `gh workflow run` with any flags, since a workflow started by hand may be a check, and the hook cannot tell which.
  It denies `gh api` on a path of `repos/<owner>/<repo>/` that starts a run, with any method but `GET`: a run's `actions/runs/<id>/rerun`, `…/rerun-failed-jobs` or `…/approve`, a job's `actions/jobs/<id>/rerun`, a workflow's `actions/workflows/<id>/dispatches`, the repo's `dispatches`, and a check suite's or a check run's `…/rerequest`.
  It also denies `gh api graphql` with a `rerequestCheckSuite` mutation.
  On GitLab, it denies `glab ci retry`, `glab ci run` and its aliases `glab ci create` and `glab ci push`, `glab ci run-trig` and `glab ci trigger` with any flags, with `pipe` or `pipeline` in place of `ci` too, since each starts a pipeline or a job.
  It denies `glab schedule run` too, with `sched` or `skd` in place of `schedule`, which plays a pipeline schedule now.
  It also denies `glab api` on a path that starts a pipeline or a job, with any method but `GET`: a job's `…/jobs/<id>/retry` or `…/jobs/<id>/play`, a pipeline's `…/pipelines/<id>/retry`, a merge request's `…/merge_requests/<iid>/pipelines`, a schedule's `…/pipeline_schedules/<id>/play`, and `…/pipeline` and `…/trigger/pipeline`, its endpoint read as the merge path's is.
  It denies `glab api` on GitLab's GraphQL endpoint with a `pipelineRetry`, `jobRetry`, `jobPlay` or `pipelineSchedulePlay` mutation too.
- **Reading the env file:** a Read, Grep, Glob, Edit or Write on it, and a command that names it by its full path, with `~`, with `$HOME` or `${HOME}`, with `$OCNUS_HOME` or `${OCNUS_HOME}`, with `.` and `..` in it, or through a link to it.
- **Running the whole suite:** `npm test`, `npm t`, `npm run test` or `npm run-script test` with nothing after `test` but flags and a bare `--`, a path that ends in `test/run.sh`, alone or after `bash` or `sh`, with no argument, and `just test` with no argument, each of them after `ocnus tests run` too.
  It denies such a run only in a card's task, a folder under `spaces/<space>/tasks/<task>/` in ocnus's folder, and only where the repo there has a `scripts/test-areas` it can run, as ocnus's repo has and another space's repo has not.
  The run's folder is the folder the agent's call is made in, or the folder of the last `cd` before the run in the same command.
  The hook then runs `scripts/test-areas` there, which reads the task's whole change, and denies the run unless it prints `all`.
  It tells the agent what the script printed, to run `ocnus tests run npm test -- <the areas it prints>` instead, and that the whole suite runs only when the script prints `all`.
  A fault, such as no `git`, or a script that fails or runs for more than 30 seconds, lets the run go.

The hook reads a command the way the shell would.
It finds `gh`, `glab` and `git` behind `cd api &&`, a pipe, a `NAME=value`, a full path such as `/opt/homebrew/bin/gh`, `$(…)`, backticks, `bash -c`, `sh -c` and `eval`, and the wrappers `command`, `env`, `exec`, `nohup`, `time` and `xargs`.
It finds `git push` after `git`'s own options too, such as `git -C ../web push`.
It reads the one-letter flags of `gh` and `glab` as they read them, bundled too, as in `-iXPUT`.
It takes the quotes off each word, and skips comments and the bodies of here-documents as data.

## What still runs

Calls that only come near the rules run as they did:

- `gh pr view`, `gh pr create`, and `gh api` reads of a pull request, such as `gh api repos/<owner>/<repo>/pulls/<n>/merge`, which asks whether it has merged.
- `glab mr view`, `glab mr create`, and `glab api` reads of a merge request, such as a `GET` of `…/merge_requests/<iid>` or of its merge path.
- `gh run view`, `gh run list`, `gh run watch`, `gh workflow list` and `gh workflow view`, `glab ci view`, `glab ci trace`, `glab ci status`, `glab ci list` and `glab schedule list`, and `gh api` and `glab api` reads of a run, a job, a workflow or a pipeline, a `GET` of a rerun or retry path among them.
- A plain `git push`, and a `git push` with any other push option, such as `merge_request.create`, `merge_request.target=main` or `ci.skip`.
- A search of the repo's files for the words `gh pr merge`, `glab mr merge`, `gh run rerun` or `glab ci retry`, and a commit or a hand-off whose here-document names them or the env file.
- ocnus's own commands that read the env file themselves, such as `ocnus linear read`.
- A test run that names its areas, such as `npm test -- task-close handoff` or `ocnus tests run npm test -- rules`, and any test run outside a card's task, or in a task's repo that has no `scripts/test-areas`.
- Your own test runs, since the hook is given only to the agents `task new` and `task build` start.

A `~` in single quotes is not expanded, as the shell would not expand it, so `grep -rn '~/.config/ocnus/.env' cli` runs.
A search for the file's full path, or for it with `$HOME` in double quotes, names the file, and is denied.

## What it cannot see

- A query or field read from a file or a here-document, as `-F query=@file` or `--input` gives `gh api` and `glab api`.
- The aliases of `gh`, `glab` and `git`, a script that runs one of them, and any client other than `gh`, `glab` and `git`, such as `curl`.
- A push option that `git` takes from its config rather than from the push's command line, such as `push.pushOption` set in a repo's config, or with `git -c push.pushOption=merge_request.auto_merge push`.
- A command of `gh` or `glab` that starts a run and is not named above, such as one a newer release of either adds.
- What runs a check again without asking for it: an edit of the pull request, such as of its title or its body, an empty commit pushed to it, and closing and reopening it.
  The `sdlc-pr` skill forbids, in words, each of them made to run a check again.
- A read of the env file by a command that does not name it, such as `cat .env` run in ocnus's folder, or a script that reads it.
- A run of the whole suite started some other way, such as a `just` recipe of another name, a script that runs it, or `npm` given a flag that takes a value before `test`, as `npm --prefix . test`.
  It cannot see a run after a `cd` that names its folder with a variable, or after `cd -`, either, since it cannot tell which folder that is.
- The agents that were started before the hook was there, until they are started again, your own Claude Code sessions, the Brainstorm chats, and agents in a harness other than `claude`.

The hook needs `perl` with `JSON::PP`, which macOS ships.
On a machine without them, an agent starts without the hook, with the rest of its settings as they are.
It starts in about 10 ms, and a fault of its own, such as input that is not JSON, lets the call run.
It runs no other program, but for a run of the whole suite in a card's task, where it runs `git` and `scripts/test-areas`, which take longer.
