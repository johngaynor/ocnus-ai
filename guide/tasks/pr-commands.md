# Tasks: `ocnus pr`

The skills and the prompts open, read and close a card's pull requests with `ocnus pr`, never with the code host's own command line tool.
`sdlc-pr` checks and opens them and reads a failed check's log, `sdlc-refresh` reads a merged one's diff, the build prompt's cancel closes them, and the Orchestrate chat asks whether each is in conflict.
Each command asks the code host through ocnus's forge layer, `cli/lib/forge.sh`, whose back end for GitHub, `cli/lib/github.sh`, runs `gh`, so another code host needs a back end of its own and no change to any skill or prompt.
There is no `ocnus pr merge`: the human merges.

`pr check`, `pr view`, `pr checks` and `pr diff` only read, so a worktree's copy of the CLI runs them, as it runs the other reads, and it refuses `pr open` and `pr close`, which change a pull request (see [Tasks: working on ocnus itself](working-on-ocnus.md)).
A usage error, a repo the task has no worktree of, or a description that cannot be read is refused before the code host is asked anything.

## `pr check`

```sh
ocnus pr check my-space ABC-122
```

```
forge      GitHub, gh is signed in
api        acme/api, default branch main
web        acme/web, default branch main, stacked on feat/abc-121-orders: https://github.com/acme/web/pull/41
```

It says whether the code host can be asked, with its tool signed in, then gives a line for each worktree of the card's task, by its folder: its repo on the code host and that repo's default branch there.
A repo whose branch was cut from a slice's branch, as `ocnus task stack` says, also gets the newest pull request from that branch, or `no pull request yet`.
That is the branch of the slice the repo sits on, the nearest slice down that has commits of its own there, which is the slice below or one further down.
Where that slice has no commits of its own on that branch, and so opens no pull request from it, the line says `no pull request to wait for` instead, without asking the code host.
It stops at the first thing that fails and exits 1, saying what to run: `gh auth login` when `gh` is signed out, where to get `gh` when it is not installed, and for a worktree, how to give it an `origin`, or what `gh` said when GitHub does not know its repo.
`sdlc-pr` runs it before it pushes anything.

## `pr open`

```sh
ocnus pr open my-space ABC-122 api --base main --title 'feat: export orders as CSV' --body-file /tmp/description.md
```

It opens a pull request from the branch of the task's worktree given by its folder in the task, such as `api`, into the base branch given, with the title given and the description in the file, and prints its link.
It never opens a draft.
When that branch has an open pull request already, it gives that one the title, the description and the base instead, so that a branch never has two.
A closed one does not count.
The description comes from a file, so that the shell runs nothing between backticks in it.

## `pr view`

```sh
ocnus pr view https://github.com/acme/api/pull/57 --json
```

```
{"url":"https://github.com/acme/api/pull/57","title":"feat: export orders as CSV","body":"Builds ABC-122 …","base":"main","head":"feat/abc-122-export-orders","state":"open","conflict":false,"commits":["3f2a91c…"]}
```

With `--json`, it prints the pull request as one line in the same shape on every code host: its link, title, description, base and head branches, its state, `open`, `merged` or `closed`, whether it is in conflict with its base, and the commit of each of its commits.
Without it, it prints the link and the title, then a line each for its state, its branches as `base <- head`, whether it is in conflict and how many commits it has, then its description.

## `pr checks`

```sh
ocnus pr checks https://github.com/acme/api/pull/57
```

```
https://github.com/acme/api/pull/57
head      3f2a91c…

passed   lint  https://github.com/acme/api/actions/runs/901/job/11
failed   shard 2  https://github.com/acme/api/actions/runs/901/job/12

shard 2 failed:
…
```

It lists the checks on the pull request's newest commit, the newest of each name, sorted by name, each with its state, `passed`, `running`, `failed` or `skipped`, and its link.
Then, for each one that failed, it prints the last 200 lines of its log.
On GitHub, a check of a GitHub Actions job gives the log of its steps that failed, from `gh run view --log-failed`, and any other gives what GitHub says of it, a check run's title and summary or a status's description.
On GitLab, each job of the merge request's head pipeline is a check, and one that failed gives the end of its trace.
A log the code host cannot give is a line saying why.
With `--json`, it prints `{"url","head","checks":[{"name","state","link","log"}]}` as one line, in the same shape on every code host.
`sdlc-pr` runs it once ocnus's watch has woken its agent for a check that failed (see [Tasks: the pr step](pr-step.md#a-check-that-failed)).

## `pr diff`

```sh
ocnus pr diff https://github.com/acme/api/pull/57
```

It prints the pull request's diff, as the code host gives it.

## `pr close`

```sh
ocnus pr close https://github.com/acme/api/pull/57
```

It closes the pull request without merging it, and never deletes its branch.
Only the build prompt's cancel runs it, when you answer cancel for a slice whose slice below was closed without merging (see [Tasks: stacking slices](stacking-slices.md)).
