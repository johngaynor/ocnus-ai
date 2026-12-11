# Tasks: auto merge

With auto merge on in a space, ocnus's watch on the merges merges a card's pull requests itself once their checks have passed, in place of waiting for you to merge them.
It is off until you turn it on, space by space, since whether a repo's CI can be trusted belongs to the repos:

```sh
ocnus space automerge my-space on
ocnus space automerge my-space off
ocnus space automerge my-space [--json]
```

- **`on`** writes the file `automerge`, holding `on`, in the space's folder (see [Spaces](../spaces.md)).
- **`off`** removes it.
- **With neither,** it says whether auto merge is on in the space, and `--json` says so as one line for programs: `{"space":"my-space","automerge":true,"file":"<the space's folder>/automerge"}`.
- A space that has never set it has it off, and so does one whose file holds anything but `on`.
- A space that does not exist, or a word other than `on`, `off` or `--json`, is refused, and nothing is written.
- A worktree's copy of ocnus runs `space automerge <name>`, alone or with `--json`, and refuses `on` and `off`, since they change the space.
- **In Herdr, the settings popup shows auto merge in each space and turns it on or off** with a click, through these commands, and so does the Auto merge chip on `vibe`'s wide strip (see [The `agent-settings` mod](../../herdr/guide/mods/agent-settings.md)).

## When ocnus merges

Each pass of the watch, every minute, looks at the pull requests of every card that waits on its merge (see [Tasks: ocnus's watch on the merges](merge-watch.md)).
In a space with auto merge on, a card whose pull requests are every one open, mergeable and with their checks passed, as that look sees them, is merged in the same pass.
A card whose pr step waits for the checks of its pull requests, as `checking`, waits on no merge question yet, so the pass that sees every check passed asks it, as with auto merge off, and the next pass merges the card.
It merges the way `task answer` merges for you (see [Tasks: `task answer`](task-answer.md)): one more call asks GitHub what the merge of each needs, then each is merged by squash, whatever method GitHub's merge button would use for you in its repo, and only at the commit whose checks it saw.
On GitLab it is the same, with each merge request squashed at the commit GitLab gave for its head, and the repo's own merge method deciding whether a merge commit comes beside the squash commit.
It merges a card only when, for every one of its open pull requests:

- there is at least one check on its newest commit, and every one has passed;
- GitHub, or GitLab, would merge it as it stands, with no required review missing, no conflict, and nothing else that protects the branch in the way;
- its repo allows squash merging, the one way ocnus merges;
- it goes into its repo's default branch.

The next pass records the merge, as it does when you merge, moves the card to Done in Linear and finishes the task.

## When it waits for you

While any of those is not so, the card waits for you as it does with auto merge off, and you merge it, or answer it, as before.
So it waits while a pull request has no check on its newest commit, as in a repo with no CI on its pull requests, or in the seconds before a new pull request's checks are there, and while a check is pending or has failed.
A failed check wakes no one: the card waits for you.
It waits while GitHub would not merge one as it stands, as for a required review missing or a conflict, and while GitLab would not, as for an approval missing.
It waits while the card's agent is at work in its tab, as when it makes a change you asked for, and is merged at a later pass once the agent's turn is over.
It waits while the card's agent asks you something other than the merge, as before a change that would alter a Done when item, and is merged at a later pass once the agent asks for the merge again.
When the commit at a pull request's head has moved since the watch asked, GitHub refuses the merge, and the watch tries again at the next pass, with what it sees then.
When that happens after another of the card's pull requests has merged, the card is half merged, and a later pass merges the rest once each is ready again, as the watch's own terminal says.
So is a card one of whose merges GitHub or GitLab took but had not finished, as in a merge queue or a merge train, once that one has merged, and a card one of whose pull requests you merged yourself.
The watch tells a half-merged card by what GitHub or GitLab says of each pull request, so it merges the rest even when the card stopped waiting for a while, as when its agent made a change you asked for, and on whichever machine takes the card up.
Nothing is forced past what protects a branch.

## Stacked slices

A stacked slice's pull request goes into the slice below's branch until the slice below has merged, so it is not merged while it does.
A stacked slice also waits until the merge of the slice below is recorded, even in a repo whose pull request goes straight into the default branch, as one the slice below did not change.
Once the slice below has merged and its pull request goes into the default branch, it is merged as any other, so a stack merges from the bottom up (see [Tasks: stacking slices](stacking-slices.md)).

## What `task log` shows

A card that ocnus merged shows your answer as `merged by ocnus on GitHub once its checks passed`, and its merge as `Merged by ocnus on GitHub: <each pull request>.`, or on GitLab with GitLab's name.
A card you merged shows `merged on GitHub, seen by ocnus's watch`, as it always has.
Until the merge is recorded, the watch names each pull request it merged in `~/.config/ocnus/merges/<space>/<card>.auto`, which goes once the card no longer waits.

## What it never does

ocnus merges, never an agent: the rules hook still denies an agent's merge, and its turning on auto-merge, in a space with auto merge on or off (see [Tasks: the rules hook](rules-hook.md)).
ocnus never turns on GitHub's or GitLab's own auto-merge, and never starts a merge train.
