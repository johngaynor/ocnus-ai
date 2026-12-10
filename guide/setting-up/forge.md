# Setting up a machine: the forge

The forge is the code host your repos are on, where ocnus opens each card's pull requests and its watch sees them merge: GitHub, or GitLab, on gitlab.com or a GitLab of your own.
The [settings file](profiles.md) holds it as `"forge": "github"` or `"gitlab"`, and it is the forge for the whole install, every space and every repo, never both at once.
It is `github` until you choose otherwise: with no `"forge"` in the file, or no file, and `install` and `update` never write one.

```sh
ocnus forge           # say which is set (--json for programs)
ocnus forge gitlab    # work on GitLab, with glab
ocnus forge github    # work on GitHub, with gh, again
```

`--json` prints it as one line, such as `{"file":"…/settings.json","forge":"github"}`.
`gitlab` and `github` leave the rest of the file as it is, and anything else is refused, with the file left as it was; a `"forge"` that is not `"github"` or `"gitlab"` makes the file not valid settings.
Choosing the forge that is set already changes nothing.

## When a switch is refused

A switch is refused, saying why, naming each card that holds it, and leaving the file as it was, while a card waits on its merge or a stack is open.
ocnus's watch would ask the new forge about pull requests that are on the old one, and a stacked slice's branch sits on the slice below's pull request there.
Switch once each of those cards has merged or been closed, and no stack is open.

## What GitLab needs

On GitLab, ocnus asks with `glab`, GitLab's command line tool, from [gitlab.com/gitlab-org/cli](https://gitlab.com/gitlab-org/cli), in place of `gh`.
Sign it in to gitlab.com with `glab auth login`: ocnus keeps no token of its own.
Each repo's `origin` has to be on GitLab, as `https://gitlab.com/acme/api.git`, `git@gitlab.com:acme/api.git` or `ssh://git@gitlab.com/acme/api.git`, and a repo in a subgroup, as `acme/sub/api`, is asked about by its full path.
A repo whose origin is on github.com, or in none of those forms, fails its own line, saying that its origin is not on GitLab.

When `glab` is not installed, `ocnus pr check` and ocnus's watch say so, with where to get it.
When it is not signed in, or GitLab refuses its token, they say to run `glab auth login`, and `ocnus status` shows it as a problem while a card waits on its merge.
When GitLab cannot find a repo, or `glab`'s sign-in cannot see it, that repo's line says so, with how to fix it, and the rest are asked about as usual.
Whatever GitLab could not answer, the watch marks no merge request as merged or closed, and asks again at its next pass.

## A GitLab of your own

A self-managed GitLab, at a host of its own, works as gitlab.com does.
ocnus takes each repo's GitLab from the host in its `origin`, as `https://gitlab.example.com/team/api.git`, `git@gitlab.example.com:team/api.git` or `ssh://git@gitlab.example.com:2222/team/api.git`, so one install can hold repos on gitlab.com and on GitLabs of your own.
An `https` or `http` origin's port is kept, since GitLab's API is there, and an SSH origin's is not, since it is the port of GitLab's SSH alone.
A GitLab served over plain `http` works too, with an `http://` origin or one over SSH, and its merge requests' `http://` links are taken as GitLab gives them.
ocnus's watch asks each host in calls of its own, and `ocnus pr` asks the host of the repo or the link it is given.

Sign `glab` in to each host with `glab auth login --hostname <its host>`, as `glab auth login --hostname gitlab.example.com`, adding `--api-protocol http` for a GitLab served over `http`.
`glab` keeps a sign-in for each host, so with one host signed out, only its repos' lines fail, and the rest are asked about as usual.
`ocnus pr check`, the watch and `ocnus status` name that host and that command then.

ocnus needs GitLab 15.6 or later, since an older one lacks GraphQL fields that ocnus asks for, such as `detailedMergeStatus`, which `task answer`'s merge and the watch read.
`ocnus pr check` asks each host but gitlab.com its version, and stops at an older one, naming its version and the one ocnus needs, as `GitLab at gitlab.example.com is 13.12.0; ocnus needs 15.6 or later`.
When the watch's call to an older host fails for a field it lacks, the watch asks the host its version, says the same on the line of each of its repos, and marks none of their merge requests as merged or closed.

The host has to be the one in `origin`: an install behind an SSH alias, whose `origin` names a host of `~/.ssh/config`, is not covered yet.

## A card on GitLab

A card goes from `ocnus task start` to merged on GitLab as it does on GitHub.
The pr step opens a merge request, GitLab's word for a pull request, into each repo's default branch with `ocnus pr open`, and the watch shows each as ready, open, in conflict, closed or merged, as GitLab has it.
One is ready once GitLab says it can be merged and its pipeline passed, or it has none, and open while its pipeline runs or failed.
In a repo that merges by fast-forward or semi-linear history, where GitLab blocks a merge request behind its target branch until it is rebased, the watch has GitLab rebase it at its next pass, and the task's worktree takes the rebased branch, so that you never press Rebase yourself (see [Tasks: ocnus's watch on the merges](../tasks/merge-watch.md)).
You merge each merge request on GitLab's own page, or with `task answer`'s `merge`, as the Needs you mod's Merge button runs it, and the watch's next pass records the merge, as `merged on GitLab, seen by ocnus's watch`, and finishes the task.
`task answer`'s `merge` merges each at the commit GitLab was asked about, by squash, with the merge method its repo has there deciding whether a merge commit comes beside the squash commit, and starts no merge train (see [Tasks: `task answer`](../tasks/task-answer.md)).
In a repo whose "Squash commits when merging" is "Do not allow", it merges none of the card's merge requests, and says which repo, and what to set.
With stacking on, slices stack on GitLab too: a stacked slice's merge request goes into the slice below's branch, in no stack, as GitLab makes none that ocnus can link, and ocnus's watch moves it into the default branch once the one below has merged (see [Tasks: stacking slices](../tasks/stacking-slices.md)).
`task miss` records a miss with the merge request the card's merge names, and `task replay` replays the commit that merged it, its merge commit, or its squash commit in a repo that merges by fast-forward (see [Tasks: `task replay`](../tasks/task-replay.md)).
What ocnus prints, and the Needs you mod, say GitLab and merge request, and name a merge request by its repo's full path and number, as `acme/sub/api!12`.
