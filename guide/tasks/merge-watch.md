# Tasks: ocnus's watch on the merges

ocnus's watch on the merges is the only watch on the pull requests: one for every card that waits on its merge, in a herdr-core terminal called `ocnus-merges`.
No agent runs one of its own, so it goes on when the agent exits or its tab closes, and whatever the agent is doing:

```sh
ocnus task merges [--once | --wake]
```

Recording the agent's question with the pull requests' links, the pr step's `needs-human`, or its wait for their checks, `checking`, wakes it, and so do `task new`, `task start`, `task build` and `ocnus update`, which wakes it for the cards that were waiting before it was there.
So does the launchd agent, `~/Library/LaunchAgents/com.johngaynor.ocnus.merges.plist`, that `install` and `update` write and load (see [Setting up a machine](../setting-up/install.md)), which runs `ocnus task merges --wake` once it is loaded, as at login, and every minute after: after a restart, the watch is back within a minute of herdr-core starting, whether the Herdr app, the phone or an `ocnus` command started it, and a watch that died comes back the same way.
`--wake` only wakes it, and says nothing.
It starts only while a card waits on its merge, while a retry of an agent that hit an error is left, while a try for an agent that looks hung is left, while a write Linear refused is kept, or once its half-hourly look for ready cards is due, as in [Tasks: the chain](the-chain.md), and herdr-core is running; it never starts herdr-core, and never runs twice.
Every minute, it asks GitHub about the pull requests of every card whose latest hand-off is the pr step's question, or its wait for the checks, in any space and however long ago, in one call, with `gh api graphql`, however many cards wait and in however many spaces and repos; past 100 worktrees, it asks in calls of 100.
It names each worktree's repo by its `origin`, `https://github.com/<owner>/<name>` or `git@github.com:<owner>/<name>`, and its branch.
Only the branch's newest pull request counts, and an open one that GitHub says conflicts with its default branch is in conflict; while GitHub is still working that out, it is open.
A repo that GitHub answers with an error, or a worktree whose origin is not on GitHub, leaves only its own card as it is, and `task log` says why; the other cards are answered all the same.
With `gh` signed out, or its token refused, no card's pull requests can be seen, and the watch says to run `gh auth login`.
Once every pull request of a card has merged, it records the merge: your answer, `merged on GitHub, seen by ocnus's watch`, so `task log` shows how long the pull requests waited on you, then `done` with `merged` next, naming each pull request, which moves the card to Done in Linear.
A card that could not be moved is added to the merge's flags, so `task log` shows why.
A move or a hold that Linear refused for its rate limit, or for an error that may pass, is kept, for the watch to make once Linear can be asked, and the merge's flags say so in its place (see [Linear requests](../linear-requests.md#writes-linear-refuses)).
While Linear's rate limit holds, the watch records no merge, and says in its terminal that the merge is recorded once the limit resets (see [Linear requests](../linear-requests.md)).
Recorded then, the card's attachment in Linear would be held back until the reset, so a card started here over another machine's approval would stay that machine's there until then.
In a space with auto merge on, it merges a card's pull requests itself once every one is open and its checks have passed, and records the merge at its next pass with the answer `merged by ocnus on GitHub once its checks passed` (see [Tasks: auto merge](auto-merge.md)).
It does so when the task's tab is closed, when the agent has exited and left its shell, and when the agent is idle in the tab, its turn over, without a turn from it.
An agent whose turn has ended since it asked, as its turn file says, counts as idle, though Herdr says it is working while a background shell its session started still runs (see [Tasks: the turn hooks](turn-ends.md)).
A parked card, which waits on you with no agent running and a session that can be continued, is not resumed for its merge: the merge is recorded and the task finished all the same.
So the merge is recorded within a few minutes, with the Herdr app open or closed, while herdr-core is running.
It leaves the card for a later pass while the agent is busy or runs a program that reports no status, and records nothing while a pull request is open, closed without merging or in conflict; it pushes nothing.
The card's own Claude Code that reports no status is idle to it once the turn hooks say it is at rest, so its merge is recorded and its task finished as for an agent that reports idle (see [Tasks: the turn hooks](turn-ends.md#an-agent-that-reports-no-status)).
Once it has recorded the merge, it finishes the task, which no agent does: an agent idle in the task's tab is ended first, as `task close` ends one, with `/exit` and up to 30 seconds for its shell to come back, never killed, then `task finish` (see [Tasks: `task finish`](task-finish.md)) removes the task and closes its tab, with the Herdr app open or closed.
What the agent's session left running, such as that background shell, is stopped once the agent has exited, as `task close` stops it (see [Tasks: `task close`](task-close.md)).
When `task finish` refuses, as for work it would lose, or the agent does not exit, the task is left as it is, and `task log` shows why, as `task not finished: …` in the merge's flags; run `task finish` yourself once you have dealt with it.
Then it starts the cards the merged card was blocking that are ready, as the chain's paragraphs in [Tasks: the chain](the-chain.md) say, and adds each card it started, and each one it left with why, to the merge's flags.
It ends once no card waits, and `--once` checks once.
Once a card's merge is recorded, `task handoff` refuses any other block for it, saying the merge is recorded already, until `task new` starts the card again.
The check is part of recording the row, so the merge is recorded once, and the agent records nothing more and runs no `task finish`.
A card that waits on its merge, which Linear says another machine holds and this machine never held there, the watch leaves alone: it asks GitHub nothing about it, records nothing of it, and says why in its terminal.
It also writes why in `merges/<space>/<card>.holder`, naming that machine and the commands to go on, `task merged` among them.
It writes the file afresh each minute while the card waits, as the launchd agent wakes the watch every minute, though the watch ends at once when no other card waits.
So `task log` says `nothing watching its pull requests:` and that, in place of `ocnus's watch not running` (see [Tasks: `task log`](task-log.md)), and `ocnus status` gives the card a problem of its own that says the same, and does not count it among the cards the watch is for (see [Setting up a machine](../setting-up/install.md)).
The file goes once the card no longer waits on its merge, or once a pass watches it again, as when that machine's run of it has ended.
A merge the watch did not see, as for a card it left alone because Linear said another machine held it, is recorded with [`task merged`](task-merged.md), which records it, moves the card and finishes the task as the watch would have.

When a pull request is closed without merging, or comes into conflict with its default branch, such as when you merge other pull requests overnight, the watch wakes the card's agent, within a few minutes.
A closed one comes first.
An agent idle in the task's tab, or whose turn is done, is sent a message with `hc send`, which starts with `ocnus-merges:`, names the pull request and what was seen, and tells it to bring it up to date, or to ask you whether to stop, as `sdlc-pr` says.
A parked card, whose tab is closed or holds only its shell, with a session that can be continued as [`task resume`](task-resume.md) continues one, is resumed with that message, with the Herdr app open or closed.
Its tab opens again without Herdr showing it, or its shell is given `ocnus task resume <space> <card> --in-tab -- '<message>'`, and its session continues with the message as if typed in the tab.
While a `task close` waits to put the card's session away, as the one that parks a card once its agent asks (see [Tasks: `task resume`](task-resume.md#parking-a-card-once-it-asks)), the watch wakes nothing for it, since the close may yet end the agent or close its tab, and a later pass wakes it once the close has ended.
Another whose agent has exited, leaving the tab's shell in the foreground, is started again there with `ocnus task build <space> <card> --continue '<message>'`, which starts `claude` again on the card's build session, with its build profile, model and effort.
The agent then brings the pull request up to date, or asks you about the closed one; the watch itself records and pushes nothing for it.
It wakes the agent once for each closed or conflicting pull request, and not again while it stays so: a pull request seen again in another state, such as brought up to date, can wake it again later.
It never wakes it for one the agent saw itself and is asking you about: one it recorded the pr step's answer for, `closed on GitHub, …<url>` or `in conflict on GitHub, …<url>`, since the card's latest hand-off of another step.

After those, when a check fails on the newest commit of an open pull request of a card that waits on its merge, the watch wakes the card's agent the same way, at its next pass, on GitHub and on GitLab.
It reads the checks in the same call as the pull requests: on GitHub each check run and commit status on the pull request's head, and on GitLab the head pipeline of the merge request and the names of its jobs that failed.
Only the newest run of each check counts, by when it started, so a run cancelled by a later run on the same commit, as an edit of the pull request starts in ocnus's own repo, does not.
It waits until none of the checks still runs, so a shard that failed while another still runs wakes nothing yet.
The message names the pull request, the commit its checks ran on and the checks that failed, and tells the agent to read the failed job, then fix it or tell you, as `sdlc-pr` says (see [Tasks: the pr step](pr-step.md#a-check-that-failed)).
A pull request in conflict or closed comes first, and a pass that wakes the agent for a check does no more for the card.
It wakes it once for each failure: not again while the check stays failed on that commit, and again once a check fails on a later commit, or fails again after it was run again.
It never wakes it for a commit the agent recorded the pr step's answer for, `check failed on GitHub, seen by ocnus's watch, <url> at <commit>`, since the card's latest hand-off of another step, as while it asks you about it.
A check that fails on a later commit wakes it again, even after you said to wait.
A busy agent, a program that reports no status, or a closed tab whose card cannot be resumed, is woken at a later pass, once it is idle or has exited.
The card's own Claude Code at rest in its tab, though it reports no status, is woken as an idle one is.
A stacked slice whose pr step waits for the pull request of the slice below to open, as `pr` `waiting`, waits on no merge, but the watch runs while its stack is open, and once that pull request shows open, it wakes or resumes the slice the same way, once for that wait, to run its pr step from the top (see [Tasks: stacking slices](stacking-slices.md)).
It does the same once the merge below is recorded, which closes the slice's stack, and it runs on until each wait has woken its slice, so that a wake it puts off, while the agent is at work or could not be woken, comes at a later pass.
While the pull request below is not open, it also wakes or resumes the slice once for its wait when the slice below has failed, as its latest hand-off says, or has no task on this machine, to ask you what to do, since that pull request may never open then.
What it woke the slice for is kept in `~/.config/ocnus/merges/<space>/<card>.opened`, the wait's id, which goes once the slice no longer waits and its stack is no longer open.
What it woke each card's agent for is kept in `~/.config/ocnus/merges/<space>/<card>.woke` while the card waits, a line for each wake `hc` took or resume made, `conflict <url>`, `closed <url>`, `bare <url> <head commit>` for one on which no check runs, or `failing <url> <head commit>`, and a send `hc` refuses, or a resume that fails, is made again at the next pass.
A line is dropped once its pull request shows another state, or for a check, once its checks have not failed, or for one on which no check runs, once it has one, and the file goes once the card no longer waits, as once the agent has recorded what it was woken for.
For `task log`, each pass also leaves when it began, in `~/.config/ocnus/merges/.alive`, and what it saw of each card's pull requests, in `~/.config/ocnus/merges/<space>/<card>`.
For `task log`, that file says when the checks of an open pull request still run, as `checking <urls>`, or when one has failed, once none of them runs, as `failing <urls>`, after a pull request closed, in conflict, that the forge could not be asked about or behind its default branch.
For `task asks`, it keeps each pull request it saw, with its state, in `~/.config/ocnus/merges/<space>/<card>.pulls`.
It keeps those of the open ones whose checks still run or have failed in `~/.config/ocnus/merges/<space>/<card>.checks`, a line each, `running <url>` or `failed <url>`, and removes the file once none has.
For the merge it records, it keeps each pull request it merged itself in `~/.config/ocnus/merges/<space>/<card>.auto`.
For `ocnus status`, a pass whose call to GitHub failed leaves when, whether `gh` needs signing in, and `gh`'s words, in `~/.config/ocnus/merges/.gh`, which the next pass whose call works, or that asks GitHub nothing, removes.
All of them go once no card waits.
When the watch last looked for ready cards stays, in `~/.config/ocnus/merges/.ready`.
A look that Linear's rate limit stopped is noted there as begun half an hour before the limit resets, so that the next look is due at the reset, and the watch looks for nothing while the limit holds (see [Linear requests](../linear-requests.md)).

Where the default branch takes a pull request only once it is up to date with it, as `main` does in ocnus's own repo (see [Pull request checks](../pull-request-checks.md#what-main-requires)), each merge leaves the other open pull requests behind it, and GitHub blocks their merge until they are brought up to date.
The watch brings each one up to date itself, at its next pass: for each open pull request of a waiting card that GitHub says is behind its default branch, its `mergeStateStatus` `BEHIND`, with no conflict, it asks GitHub for its Update branch, `PUT repos/<owner>/<repo>/pulls/<number>/update-branch`, at the commit the branch is at, and GitHub merges the default branch into it.
Then the task's worktree takes GitHub's merge, by a fast-forward, or with the commits made there since rebased on top, so that the agent's next push goes through without a force.
No agent is woken, nothing asks you, and no test runs on the machine: the pull request's own checks run again on GitHub.
GitHub will not merge it until those checks pass on its merge, so when the card was waiting on its merge question, the watch withdraws the question as GitHub takes the update, and asks it again once they pass, as [The wait for the checks](#the-wait-for-the-checks) says.
It records `checking` in its place, with the question's summary, and in its flags the pull request brought up to date and the commit its checks run on, so that `task log` shows the card waiting on its checks, and the question drops out of `task asks` and Needs you.
It does so in one statement, only while the merge question is still the card's latest hand-off, so that an answer you gave first stands, and only for the merge question, so that a question about a check that failed stays.
It leaves the question too where a pull request of the card had no check on its newest commit, as in a repo whose pull requests run no checks, where the agent asked it itself and the forge merges the update at once.
A card already at `checking` gets no second wait, and the agent is told nothing.
It does so only while the agent is not at work in the task's tab, the worktree has no changes that are not committed, and its branch is at the commit GitHub has; otherwise it says why in its terminal, and tries again at a later pass.
A pull request in conflict goes to the agent as above, and GitHub never says a pull request is behind in a repo that does not require branches to be up to date, so one there is left as it is.
A stacked slice's pull request into the slice below's branch, and one in a stack on GitHub, are left to the stack pass, which brings the bottom slice of a stack on GitHub up to date by a rebase (see [Tasks: stacking slices](stacking-slices.md)).
When GitHub refuses the update, as for a token that may not push to the branch, the branch and the worktree stay as they were, `task log` shows the pull request as behind its default branch and not brought up to date, with GitHub's words, and the watch asks again only once the branch or the default branch has moved.
What it asked GitHub for, and what GitHub refused, is kept in `~/.config/ocnus/merges/<space>/<card>.update`, which goes once the card no longer waits.

## The wait for the checks

The pr step does not ask you to merge its pull requests: once they are open and pushed, it records `checking`, and the watch asks you once every check on each of them has passed, on its newest commit.
It records the question the pr step would have asked, `needs-human` with the summary of the `checking` hand-off, the question `Merge <links>. ocnus's watch sees the merge on GitHub and records it; tell me here if you want a change instead.` and the options `merged | a change you want made | stop here`.
It does so in one statement, only while the card's latest hand-off is still that `checking`, and only while the agent is not at work in the tab: with the tab closed, the agent exited or idle, its turn over.
An idle agent's session is parked on the question, as one that asks is, and your answer resumes it, as any answer does.
While a check still runs, or a pull request is behind its default branch, whose checks run again once it is brought up to date, it asks nothing.
A check that failed wakes the agent, as above, for a card at `checking` as for one at its merge question.
A pull request that shows no check on its newest commit is taken for one in a repo whose pull requests run no checks once it has shown none for 3 minutes, the time a check that a push starts takes to show up.
When each was first seen so, on which commit, is kept in `~/.config/ocnus/merges/<space>/<card>.bare`, and a new commit starts its 3 minutes again.
Once every other pull request's checks have passed, the watch wakes the agent once for it, as it wakes it for a conflict, with a message that tells it to say in the description that the whole suite was not run on its work, then to ask you to merge, as `sdlc-pr` says.
A check that shows up on it later has the watch ask you itself, once every check has passed, as for any other.
When the pull requests of a card at `checking` merge before the watch has asked, as when you merge them past their checks, the watch records the merge all the same.

## In detail

- **The watch's terminal.**
  It is one terminal in herdr-core, called `ocnus-merges`, running `ocnus task merges`; `hc attach ocnus-merges` shows it.
  It has no labels, so the app shows no tab for it and the host recorder does not count it as an agent, and no parent, so it goes on when the tab that woke it closes.
  herdr-core cannot bring it back itself: `--keep` puts a shell in place of a lost program and never runs it again, so the launchd agent does.
  It runs itself again after each minute, so each check runs the ocnus the machine has then.
  A worktree's copy of ocnus refuses `task merges`, since it records.
- **What it asks GitHub.**
  The same call that asks about the pull requests asks whether each can be merged and what its checks came to, which is how a pass knows that a card is ready to merge (see [The Step counts section](../../herdr/guide/mods/step-counts.md#the-step-counts-section)).
- **A card that was waiting before the watch woke agents** for a closed or conflicting pull request is woken the same way, once `ocnus update` wakes the watch.
- **The retries.**
  Each pass also types `continue` into each card's agent that hit an API error waiting can fix, such as a server error or a rate limit, 1, 5 and 15 minutes after its latest error, 3 retries in all, on any step, whether or not the card waits on its merge (see [Tasks: retrying an agent that hit an error](retries.md)).
  It runs on while a retry is left, and sleeps only until the next one when that comes sooner than its minute.
- **The hang pass.**
  After the retries, each pass presses Esc in each card's agent that looks hung, then types `continue`, 1, 5 and 15 minutes after it is counted as hung, on the count of 3 it shares with the retries, on any step, whether or not the card waits on its merge (see [Tasks: retrying an agent that hit an error](retries.md#a-hung-agent)).
  It runs on while a try is left, and sleeps only until the next one when that comes sooner than its minute.
  It passes over an agent it finds not working, as once you pressed Esc yourself, until that agent's turn file changes, so that it does not run on for it.
  A `continue` it held back after its own Esc, as while the agent still said working, it types at a later pass, once the agent has stopped.
- **The writes Linear refused.**
  Each pass also makes each move of a card's status, and each write of its attachment or its `Machine` label, that Linear refused for its rate limit, or for an error that may pass, and that a hand-off, `task start`, `task pickup`, `task handover` or the watch kept, once it is due, in the order they were kept (see [Linear requests](../linear-requests.md#writes-linear-refuses)).
  It asks Linear nothing while the rate limit holds, and stops at a write Linear refuses for it again.
  Before each move or label, it reads the card's history in Linear, and drops one that a newer change of the card's status, or of its `Machine` label, has overtaken, and it drops a hold that finds another machine has taken the card since.
  It runs on while a write is kept, whether or not a card waits on its merge, and sleeps only until the next one is due when that comes sooner than its minute.
- **On GitLab.**
  With the forge on GitLab (see [Setting up a machine: the forge](../setting-up/forge.md)), it asks GitLab about the merge requests instead, GitLab's word for pull requests, with `glab api graphql` at the host in each repo's `origin`, gitlab.com or a GitLab of your own, in calls of up to 10 repos on one host, as GitLab caps how much one call may ask.
  It names each worktree's repo by the full path in its `origin`, with its subgroups, and reads GitLab's states as it reads GitHub's: one GitLab says conflicts is in conflict, one GitLab can merge whose pipeline passed, or that has none, is ready, and one merged into another branch than the default branch counts as merged once its work is in the default branch, as [Tasks: stacking slices](stacking-slices.md) says.
  With `glab` signed out, or its token refused, it says to run `glab auth login`, or `glab auth login --hostname <its host>` for a GitLab of your own, and a repo GitLab cannot find, or that `glab`'s sign-in cannot see, leaves only its own card as it is, saying so.
  A GitLab of your own older than 15.6 leaves its repos' cards as they are too, naming its version and the one ocnus needs.
  In a repo that merges by fast-forward or semi-linear history on GitLab, GitLab blocks a merge request behind its target branch until it is rebased, its `detailedMergeStatus` `NEED_REBASE`, and the watch has GitLab rebase each such merge request of a waiting card into the default branch, with the rebase of GitLab's merge requests API, as GitLab's Rebase button does, at the same pass and on the same terms as GitHub's update above.
  It waits, a minute at most, until GitLab says the rebase is no longer in progress, and the task's worktree then takes GitLab's rebased branch: in its place, once it holds every change of the worktree's own commits, or with the commits made there since rebased on top, so that the agent's next push goes through without a force.
  A merge request GitLab does not block for being behind, as in a repo that merges by a merge commit, is never rebased.
  When GitLab refuses the rebase, as for a token that may not push to the branch, or its rebase fails, as for one that conflicts, the branch and the worktree stay as they were, and `task log` shows the merge request as behind its default branch and not brought up to date, with GitLab's words.
  A merge request whose head pipeline failed or was canceled has a check that failed, and the message names the pipeline's jobs that failed.
  The answers it records and knows name GitLab, as `merged on GitLab, seen by ocnus's watch`, and `task log` names a merge request by its repo's full path and number, as `acme/sub/api!12`.
