# Tasks: `task handover` and `task pickup`

A card's state lives on the machine it was started on: its hand-offs are in that machine's store, and its agent runs in a tab there.
Two commands move a card to another machine, with its whole hand-off log, so that you can go on with it there: a card in its write-up phase, a researched card among them, a card approved whose build phase has not started, with its open sub-issues, or a card in its build phase, with its commits, while its pull requests wait on their merge too.

```sh
ocnus task handover <space> <card>       # on the machine that has the card
ocnus task pickup <space> <card>         # on the machine that takes it
ocnus task pickup <space> <card> --take  # on another machine, once the one that has it is lost
```

Each machine needs a name for this, which `ocnus install` asks for in a terminal (see [Setting up a machine](../setting-up/install.md)), and a Linear key that can change cards.
On a machine with no name, both refuse the card and say to run `ocnus install`.

## The card in Linear at every hand-off

- **Each hand-off writes the ocnus attachment on the card in Linear**, held by the machine that recorded it, with the card's whole hand-off log: each `task handoff`, the start rows `task new` and `task start` record, and the merge ocnus's watch records.
  It reads the attachment first, and writes nothing when another machine is named there, held or released.
  When that machine took the card from this one, it records the card as moved, as [the machine a card was taken from](#the-machine-a-card-was-taken-from) says, and when it took nothing from here, it records nothing and says how to pick the card up here.
  But a run of the card that has ended on another machine holds it for no machine: a run that `task new` or `task start` begins here holds the card from then on, as does any hand-off here of a card that machine took nothing from, and the attachment carries this machine's log alone, as at any hand-off here.
  Nor does it write when this machine released the card, or when the attachment has hand-offs this machine's log lacks, as once a pickup here stopped part way.
- **The approval at breakdown holds each of the card's open sub-issues for this machine too**, before it moves them to Todo, since a sub-issue has no hand-off of its own until it starts.
  Each sub-issue that is neither done nor canceled, and has no attachment yet, gets one held by this machine, at the approval, with no repos and an empty log, which its start here fills in.
  A sub-issue that has one already, this machine's or another's, keeps it as it is, and one this machine holds gets this machine's `Machine` label, as after a write.
  Each sub-issue left without this machine's hold, as when Linear cannot be asked or refuses the write, or when another machine holds it, is a note, and the approval's flags name it, so that `task log` shows it.
  A quick card has no sub-issues, so its approval holds the card alone, as any hand-off does.
- **A card another machine approved is that machine's to start**: ocnus's watch here, at a merge and at its catch-up, and `task start` here leave the card and each of its sub-issues alone, and say that the machine named in Linear approved it and starts it once it is ready.
  That machine starts them as it starts any card it holds: at once when nothing blocks them, or from its watch once their blockers are done.
  To build the card here instead, hand it over there, with its sub-issues, as [handing over an approved card](#handing-over-an-approved-card) says, then pick it up here.
  Should that machine be lost, the message says to take the card here with `task pickup <space> <card> --take`, as [taking a card from a machine that is lost](#taking-a-card-from-a-machine-that-is-lost) says.
  A card or sub-issue with no attachment, such as one approved by hand in Linear or one the approval could not hold, starts on any machine.
- **A card started here while another machine held it approved and unstarted is held here**, from the first hand-off here, or the first pass of ocnus's watch here, that can write Linear.
  That happens when `task start` here cannot ask Linear who holds the card, as when Linear refuses it with its rate limit, and goes on as if the card were this machine's.
  The write holds the card here with this machine's log alone, as a run that takes over one that has ended does, and keeps the machine that approved it in the attachment's `taken`, since that machine gave nothing up.
  So ocnus's watch here sees the card to its merge, recording the merge, moving the card to Done and finishing its task.
  The machine that approved it sees the card was taken from it, records it as handed over, as [the machine a card was taken from](#the-machine-a-card-was-taken-from) says, and from then on neither its watch nor `task start` there starts it.
  A card the other machine has started since, whose attachment is past its approval, stays there: no hand-off or watch pass here takes it.
- **In the build phase, each hand-off pushes the task's commits that origin lacks** to `refs/ocnus/wip/<branch>` on origin first, as a handover pushes them, and names each repo of the task in the attachment, with the commit pushed.
  A worktree whose commits are all in origin's branch of its name, or in its default branch for a branch origin does not have, has nothing to push, and a wip ref an earlier hand-off left for it is deleted from origin.
  A wip ref is pushed in place of the one an earlier hand-off pushed, though the branch was rebased since, but not of one that has moved since that machine last saw it.
  Nor is a wip ref pushed over or deleted when it is at a commit the branch here never had, as one a take left: the hand-off leaves it, says so, pushes none of the worktree's commits, and when the worktree has commits that origin lacks, names none of the task's repos in the attachment, so that a take refuses the card rather than make its task without them, and a handover refuses the card, naming it, until it is deleted by hand.
  So the build step's commits reach origin at its hand-off, before the review step has looked at them.
  A commit the review step catches stays fetchable on origin by its hash, even once the build step amends it away and the wip ref moves on, and in a public repo anyone can fetch it.
  No push or delete of a wip ref runs the repo's pre-push hook, at a hand-off, a handover or a pickup: the wip ref is ocnus's own, so a hook that fails, as one that runs the tests while the build step's work is part-done, never stops it.
  What Git LFS's pre-push hook does is done all the same: before it pushes a commit whose tree has files in Git LFS, ocnus uploads their objects with `git lfs push`, so that the pickup's checkout can download them.
  No wip ref outlives its task: [`task finish`](task-finish.md) deletes it from origin once the card's work has merged, and `task close --task` when it throws a quick card's task away.
  But neither deletes one at a commit that neither the task's branch nor the default branch has, as one a take left, which holds work nothing else does: each leaves it, saying how to look at it and delete it.
- **While a card in its build phase is in a [stack of slices](stacking-slices.md), each hand-off writes the stack's record in its attachment**, as a handover writes it: the slices of the stack, the slice's own rows of the stacks tables, and the merge of each slice below that has merged.
  So should this machine be lost, a take of any slice on another machine takes the whole stack, as [taking a stack from a machine that is lost](#taking-a-stack-from-a-machine-that-is-lost) says.
  A stacked start writes the slice below's attachment too, though the slice below's last hand-off came before it.
  The record goes once the card is in no stack.
- **It never fails the hand-off**: what goes wrong, such as a Linear that cannot be asked or a push origin refuses, is a note on stderr, and the attachment keeps what an earlier hand-off left there.
- **Each write that holds the card puts this machine's label from the `Machine` label group on it**, and takes any other machine's off, and a write at the end of the card's run takes it off, as [the Machine label](machine-label.md) says.
- **A machine with no name, or no Linear key, writes nothing**, and asks Linear nothing.

## Handing a card over

- **It hands over a card in its write-up phase or in its build phase**: one whose latest hand-off is at define, plan, breakdown or quick, or is the row `task new` records as it starts the card, a [researched card](research-cards.md) at research or after it, or a card whose task [`task start`](task-start.md) has made.
  It hands over a card approved whose build phase has not started too, with its open sub-issues, as [handing over an approved card](#handing-over-an-approved-card) says.
  It refuses, changing nothing and saying why, a card that has ended, a card it has handed over already, and a card with no hand-offs on this machine.
  It refuses a card another machine holds in Linear too, before its agent is touched and again before anything is pushed or written, as [the machine a card was taken from](#the-machine-a-card-was-taken-from) says, so that its release never writes over another machine's hold.
- **A card in its build phase is checked in its task first**, before its agent is touched.
  Each worktree has to be on the task's branch and not locked, with no change that is not committed and no untracked file: commit them or remove them first, since only commits travel.
  Where origin has the card's branch, as once the pr step has pushed it and its pull requests are open, each worktree has to be at origin's commit, behind it or ahead of it: it refuses one whose branch on origin has commits it does not have, as once another machine pushed to it, which `git pull` brings in.
  A card in a [stack of slices](stacking-slices.md) goes with every slice of its stack, all or none, as [handing a stack over](#handing-a-stack-over) says.
  A rebase onto the slice below that `task restack` stopped at a conflict, and that has been settled but not pushed, travels: the handover pushes it to the card's branch on origin, with lease, as `task restack` would push it, and `--check` says so.
  It refuses such a rebase when origin's branch has moved since the rebase began, naming the slice, since the push would lose what was pushed there: settle it with `task restack` on this machine first.
  It refuses a rebase that `task restack` began and that is still under way, one onto the default branch, as once the slice below has merged, one onto the card's own branch as GitHub rewrote it in a stack, and one of a branch origin did not have when it began: settle it, and push it with `task restack`, first.
  It refuses a card with no task on this machine, or with more than one.
  It names each problem it finds, in each worktree, and changes nothing.
- **It puts the card's agent away first**, as [`task close`](task-close.md) does: it waits for the agent's turn to end, however long that takes, but for an agent that looks hung, whose turn it ends with Esc, ends its Claude Code session with `/exit`, and closes its tab, the one named after the card, or the task's for a card in its build phase.
  It never kills an agent: one that does not exit, such as one that takes `/exit` as a message, is left running in its tab, and the card is not handed over.
  The turn it waits on may move the card on, so once it has ended the card's latest hand-off is read again, and the card is handed over as it is then, or refused as above, with nothing written in Linear.
  A card that has moved into another phase during the turn, such as one whose build phase started, is refused too, since the agent of its new phase was not put away.
  A build card's task is checked again then, since its agent may have left a change in it.
  A card that is parked, or whose tab is closed, has no agent to put away, and is handed over as it is.
  Run it in another terminal than the card's tab, where it would wait on its own turn.
- **Then it pushes a build card's commits to origin**, under `refs/ocnus/wip/<branch>`, never under the branch's own name.
  A settled rebase, as above, goes to the branch's own name first, with lease, and the task is checked again once it has.
  A worktree whose commits are all in its default branch has nothing to push.
  For a card waiting on its merge, the pr step has pushed the card's branch already, so only the commits made since go to the wip ref, and a worktree with none has nothing to push: origin's branch is left as it is.
  A wip ref an earlier hand-off left for a worktree with nothing to push is deleted from origin, and when it cannot be, the pickup deletes it.
  Before its pull requests open, no branch of the card's name reaches origin, and none gets an upstream, so the pr step on the machine that picks the card up still merges the default branch in before its first push, as it would have here.
  Nothing in ocnus that looks for a pushed branch takes the wip ref for one: `task start`, the build step's restack and the stack pass all leave it alone, and `task close --task` throws a quick card's task away all the same, deleting its wip ref from origin with it.
- **Then it writes the ocnus attachment on the card in Linear**, released by this machine, and reads it back.
  The attachment says which machine released the card, when, the step its latest hand-off is at and how that step ended, and it carries the card's whole hand-off log.
  Once it reads back, the card's label from the `Machine` label group comes off, as [the Machine label](machine-label.md) says.
  For a build card, it also names each repo of the card's task, with its branch and the commit pushed, or that it had none to push, and whether origin has the branch, with the worktree's commit, which the pickup fetches by its hash should GitHub delete the branch.
  A card has one such attachment, at an address of ocnus's own that leads nowhere, so handing the card over again, from any machine, updates it.
- **Then it records the card's handover on this machine**, a row of the card's own, which `task log` shows as handed over.
  From then on this machine leaves the card alone: `task resume`, `task restart` and `task answer` refuse it, `task asks` no longer lists its question, and neither ocnus's watch on the merges nor the chain starts or wakes anything for it.
  For a card waiting on its merge, this machine's watch no longer asks GitHub about its pull requests, wakes no agent for them and records no merge of them.
- **Last, it throws a researched card's research task away**, as [`task close`](task-close.md) does once such a card is closed: each of its worktrees, which are on no branch, and its folder, with whatever the agent's runs left there.
  It removes nothing when a worktree in it is not as `task new` made it, such as one put on a branch, which may hold work, or one that is locked.
  Then the task is left as it is, and a note names what was left, but the card is handed over all the same.
  Until you remove that task yourself, as [research before the write-up](research-cards.md) says, a pickup of the card on this machine stops at it.
- **A build card's task goes too, once origin has its work**: each worktree, the task's branch in each repo, and the folder.
  It removes nothing when a worktree is not clean and on the task's branch, or when origin does not have its commits, at the wip ref or on the card's branch.
  Anything in the folder beside the worktrees and the links to the space's doc is kept, with the folder.
  Then the task is left as it is, and a note names what was left, but the card is handed over all the same: its commits are on origin.

## Handing over an approved card

- **A card approved whose build phase has not started is handed over with its open sub-issues**, so that the machine that picks it up builds the whole card.
  It is a card whose latest hand-off is its approval, at breakdown or at the quick step, the question the chain asks of a card it did not start, or the answer to that question.
  It has no task and no agent at work on it, so nothing is put away first, nothing is pushed and no task is made.
- **It releases each open sub-issue first**, each one neither done nor canceled, as the approval held it: released by this machine, with no repos and an empty log, and with the card's ID as the card it was released with.
  Before it writes anything, it refuses, writing nothing and naming each sub-issue that stands in the way, when Linear cannot be asked for the sub-issues or who holds them, when another machine holds a sub-issue or released it, or when a sub-issue has started, as its hand-offs on this machine, a handover aside, or its attachment's log or repos show, though it was handed over since.
  A sub-issue with no attachment, as one the approval could not hold, is released all the same.
  It reads them all back, released by this machine with the card.
- **Then it releases the card**, as any handover does: with its whole hand-off log, read back, and its handover row recorded here.
  It asks Linear who holds the card once, before it writes, and refuses when Linear does not say, since the write could lose what the attachment names.
- **The `Machine` label comes off the card and each sub-issue it released**, as [the Machine label](machine-label.md) says.
- **The `before build` label of the `Handover` group comes off the card**, when it has it, since that label asked for this release, as [the Handover label](handover-label.md) says.
  Only that label is sent, so the card keeps every other label it had.
- **Last, the card's write-up session is put away once its agent's turn ends**, by a `task close` started in herdr-core, as [`task start`](task-start.md) puts it away once it holds a card.
  So the handover waits on no turn, and can run in the card's own tab.
  A card whose tab is closed has nothing to put away.
- **This machine then leaves the card and each sub-issue alone until the card is picked up here again**: the card by its handover row, and each sub-issue, which has no hand-off here, by its attachment.
  `task start` here, and the chain at a merge and at its catch-up, refuse such a sub-issue, saying it was released and how to pick its card up.
  A machine that never held a sub-issue says the same, naming the card to pick up.
- **The pickup of the card holds the card and each sub-issue released with it**, on whichever machine runs it, the one that released them too, with that machine's `Machine` label on each, and starts its build phase there, as [picking a card up](#picking-a-card-up) says.

## Checking a card before a handover

```sh
ocnus task handover <space> <card> --check         # say whether the card can be handed over now
ocnus task handover <space> <card> --check --json  # the same, as one line of JSON
```

- **`--check` says whether the card can be handed over now, and why not, and changes nothing.**
  It runs the checks a handover runs before it puts the card's agent away: this machine's name, the Linear key, the card's latest hand-off here, a build card's task, and a close that still waits to put the card's session away.
  It asks Linear nothing, so a card another machine has taken, or a sub-issue that cannot go with its card, is for the handover itself to find.
  A card approved whose build phase has not started is checked as its handover takes it: nothing about its agent, its tab or a close stands in its way, since that handover waits on no turn.
  It reads what each terminal of the card's tab is doing too, as the handover judges each before it ends any agent, as [`task close`](task-close.md) does, and takes an agent whose turn has ended for idle, though hc says it is working.
- **Its result is `ready`, `agent` or `refused`.**
  `ready` says nothing stands in the way, and each agent in the card's tab is idle, done or not running.
  `agent` says only the agent stands in the way: it is mid-turn, which a handover waits on however long that takes, unless the agent looks hung, when it ends the turn with Esc, or it runs while changes not committed are all that is wrong with its task, which it can commit or remove.
  `refused` says anything else: what a handover refuses, an agent that waits on a person or hit an error, which a handover would wait on, a terminal in the card's tab whose program reports no status or that hc cannot answer for, and changes not committed with no agent running.
- **Its words say the result and why**, then the card's latest hand-off, its phase and what its agent is doing, and for a card that can go, the command that hands it over.
- **For a card in a stack of slices, it checks every slice of the stack, and its result is the stack's**, since a stack is handed over whole: `refused` when any slice is refused, `agent` when any slice waits on its agent, and `ready` otherwise.
  Its words list each slice's reasons under the slice's ID, and its last line names the slices of the stack.
- **With `--json`, it prints one object** for a program, as the Orchestrate chat reads it, such as `{"card":"ABC-122","space":"demo","result":"agent","why":"…","step":"build","status":"done","next":"review","phase":"build","agent":"idle","uncommitted":[{"worktree":"api","path":"…/api","files":[{"file":"notes.txt","state":"untracked"}]}],"stack":null}`.
  `why` is null for a card that can go, and `step`, `status`, `next`, `phase` and `agent` are null where there is none, as for a card with no hand-offs here.
  `agent` is the most urgent of what the tab's terminals are doing: `blocked`, `error`, `unknown`, `working`, `done`, `idle` or `not running`.
  `uncommitted` names each worktree with changes not committed, and each of its files as `untracked`, `staged`, `changed`, `staged and changed` or `unmerged`.
  `stack` is null for a card in no stack, and for a card in one, the IDs of the slices of its stack, the bottom first; then `agent` and `uncommitted` cover every slice.
- **It exits 0 whatever it finds**, and non-zero only when it cannot check, as for a space or a card ID it does not know.
- **The Orchestrate chat runs it before it hands a card over**, and runs the handover for `ready`, and for `agent` only once you say yes to telling the agent, as below (see [Tasks: the Orchestrate chat](the-orchestrate-chat.md)).
- **In a worktree**, `./cli/ocnus task handover <space> <card> --check`, alone or with `--json`, reads as the installed copy does; `task handover` without `--check` is refused.

## Listing what can be handed over

```sh
ocnus task handover <space> --check         # check each card of the space
ocnus task handover <space> --check --json  # the same, as one line of JSON
ocnus task handover --all --check           # check each card of every space
ocnus task handover --all --check --json    # the same, as one line of JSON
```

- **Given no card, `--check` checks each card of the space** that has hand-offs on this machine and has neither ended nor been handed over, as [`--check`](#checking-a-card-before-a-handover) checks one card, and changes nothing.
  A card that has merged or was closed, and one handed over already, are left out, and a card approved whose build phase has not started is there, as `--check` judges it.
- **Its words list the cards by their result**: those ready to hand over now, those ready once their agent has done what is said, those refused, and any whose check stopped, each card in the order of its ID.
  Each card's line gives its latest hand-off, its phase and what its agent is doing, its reasons follow under it, and a card ready now has the command that hands it over.
  With no card to check, it says so.
- **With `--json`, it prints one object**, such as `{"space":"demo","cards":[…]}`, in which each card's part is what `task handover <space> <card> --check --json` prints for it, with the card's space.
  A card whose check stopped is `{"card","space","error"}`, with what it said.
- **With `--all` in the space's place, it checks every space**, in the order `ocnus space ls` lists them, each under a line that names it, each card's line starting with its space.
  It leaves out a space with no card to check, says so when no space has one, and names a space it could not read, with why, as `ocnus task asks --all` does (see [Tasks: every space at once](every-space-at-once.md)).
  With `--json`, it prints `{"spaces":[…]}`, each space's part what `--check` prints for that space, or `{"space","error"}` for a space it could not read.
- **It exits 0 whatever it finds.**
- **It never hands anything over**: `task handover` without `--check` takes the one card it is given, and with no card, or with `--all`, it is a usage error.
- **The Orchestrate chat runs it when you ask what else your other machine could take**, and adds the Backlog cards that can be started there, from `ocnus task ls --json` (see [Tasks: the Orchestrate chat](the-orchestrate-chat.md)).
- **In a worktree**, `./cli/ocnus task handover <space> --check` and `./cli/ocnus task handover --all --check`, alone or with `--json`, read as the installed copy does.

## Telling the agent first

```sh
ocnus task handover <space> <card> --tell-agent  # tell the card's agent to stop cleanly, then hand the card over
```

- **`--tell-agent` is for a card that `--check` calls `agent`**: its agent is mid-turn, or its task has changes not committed and its agent runs.
  It runs every check a handover runs first, and changes nothing when one of them refuses the card, but for a build card's changes not committed, when they are all that is wrong with its task: those no longer stop it, since the agent is to commit them.
- **It sends the card's agent a fixed message, and no other words.**
  The message, from `prompts/task-handover.md`, says the card is moving to another machine with `ocnus task handover`, and that this is not a step's hand-off and not an answer to a question, so that the agent records no hand-off, runs no skill and does not go on with its step.
  It says to stop any test run the agent started or waits on, to commit every change in the task's worktrees on the task's branch, for a card in its build phase alone, and pushing nothing, then to end its turn.
  It goes to each terminal of the card's tab whose agent runs, with `hc send`, as ocnus's other messages to an agent go, so that it arrives as a message from the terminal the handover runs in.
  An agent whose turn had ended is waited on until it starts on the message, for up to 15 seconds, and the card is not handed over when it does not.
  It has started once Herdr says it is working or waits on a person, or once its turn hooks have marked a turn begun or ended since the message was sent, which shows a turn too quick to be seen working and the turn of an agent that reports no status to Herdr.
  An agent that reports no status to Herdr is then waited on until its turn hooks mark its turn ended, since the handover can only put its session away once it is at rest.
  That wait ends sooner when the agent's session exits, or it reports a status to Herdr, and the handover goes on as without `--tell-agent`.
  It stops the handover after 5 minutes, with nothing written in Linear, since a turn interrupted with Esc marks no end.
- **It sends nothing, and changes nothing, when no agent can take the message**: a card whose agent is not running, as a parked card's is, one whose agent waits on a person or hit an error, and one whose tab has a terminal whose program reports no status or that hc cannot answer for.
  It is never given with `--check`.
- **Then the handover goes on as without it**: it waits for the agent's turn to end, ends its session with `/exit`, and checks the card and its task again.
  An agent that ends its turn with changes still not committed leaves the card on this machine: its session is put away, but nothing is pushed or written in Linear, and the handover names each file and says to commit or remove them, then run it again.
- **In a worktree**, `./cli/ocnus task handover <space> <card> --tell-agent` is refused, as any handover is.

## Picking a card up

- **It reads the attachment first**, and refuses, changing nothing, a card that has none, which was never handed over, a card that has ended, and a card another machine holds and has not released, naming that machine and when it last wrote the attachment, and saying how to take it with `--take`.
- **For a researched card, it makes the card's research task again**, as [`task new`](task-new.md) makes it: a worktree of each of the space's repos, on no branch, from its default branch after a fetch, in a folder named after the card and its title in Linear.
  It tells a researched card by the hand-offs the attachment carries, whose latest start names research next, until the card is approved.
  It refuses, changing nothing, while anything is at one of the card's names in the space's `tasks/` folder.
  It makes the task before it holds the card in Linear, and removes it again when the pickup stops before the card's hand-offs are here.
- **For a card in its build phase, it makes the card's task again on its branch**, as [`task start`](task-start.md) makes it, in a folder named after the branch.
  It tells such a card by the repos the attachment names.
  Each repo's worktree starts at the commit the handover pushed to `refs/ocnus/wip/<branch>`, fetched from origin, or at its default branch for a repo with nothing pushed.
  A repo whose branch origin has, as once the card waits on its merge, starts from that branch, fetched by its name, or from the commit pushed to the wip ref on top of it, and its branch tracks origin's, as the pr step's push left it.
  It refuses, changing nothing, a repo the space here does not have, a branch of the card's name here, or on origin where the handover found none there, and anything at one of the card's names in the space's `tasks/` folder.
  A wip ref moved or deleted by hand since the handover is left as it is, and the worktree starts from the commit the handover pushed, fetched by its hash from wherever origin still has it.
  When origin has that commit nowhere, it refuses, changing nothing, and says how to push it back from the machine the card came from, whose repo may have it still.
  What GitHub did to the card's branch since the handover never stops the pickup, since no machine could take the card then.
  A branch that has moved under the commit pushed to the wip ref, as once its pull request was brought up to date on GitHub, is tracked all the same, and `git pull` brings its commits in.
  A branch that origin no longer has, as once its pull request has merged and GitHub deleted the branch, leaves the card's branch here tracking nothing, from the commit pushed to the wip ref, or from the commit the handover found on origin's branch, fetched by its hash, which origin keeps in its default branch once the pull request has merged, or in the pull request's own ref.
  When origin has that commit nowhere, the worktree starts from the default branch, without the card's commits.
  It says what it found either way, and this machine's watch records the merge once GitHub says it has merged.
  It makes the task before it holds the card in Linear, and removes it, with its branch, when the pickup stops before the card's hand-offs are here.
  Once the card is held here and its hand-offs are added, it deletes from origin each wip ref it took its commit from, so that a pickup that stops before then leaves the commits there.
  It deletes then, too, a wip ref of a repo whose entry in the attachment says it has none, as one the handover could not delete.
  For a card taken with `--take`, whose attachment may be older than that wip ref, as when the last hand-off on the lost machine pushed but could not write Linear, it deletes such a wip ref only when the task's branch here or the default branch has its commit, and otherwise leaves it, saying so.
- **It holds the card on this machine in Linear**: it writes the attachment as held by this machine, and reads it back.
  When the card reads back as held by another machine, as when two machines pick it up at once, it stops, with nothing recorded, no tab opened and no task kept.
  Once it reads back as held here, the card gets this machine's label from the `Machine` label group, and the label of the machine it came from comes off, as [the Machine label](machine-label.md) says, after a take too.
- **It adds the card's hand-offs to this machine's**, in order and each once, so that `task log` shows every hand-off the other machine had.
  A card that comes back to a machine it was on gets only the hand-offs that machine has not seen, after its own handover, which stays in its log.
  It adds none when this machine is ahead of the attachment: when this machine has hand-offs of the card that the attachment lacks, recorded after every hand-off of the attachment's that this machine lacks, and the attachment says the card was never taken from this machine.
  The attachment says the card was taken from this machine when it names this machine as the one it came from or among those it was taken from, or holds a hand-off of this machine's, as a take carries the whole log of the machine it took the card from.
  Each pickup keeps the machine the attachment named as the one the card came from among those it was taken from, so such a machine stays named however many machines the card goes on to.
  A handover that releases a sub-issue that has not started with its card keeps them too, as does the pickup that holds it, so the same holds for a sub-issue that goes on with its card.
  So a hand-off this machine recorded before it saw the card taken never makes it ahead, whether or not it could reach Linear then, and neither does one it recorded before its own handover row of the card.
  Those would put the card back where the other machine left it, though it has gone on here since, so the card is kept where this machine's own hand-offs put it, as the next bullet says.
  Times are compared only where the two logs have split, so a machine whose hand-offs are all in the attachment is never ahead, whatever its clock says.
- **A card this machine is ahead on is kept where it is**, with no task made, no tab opened and nothing started, as [taking a card from a machine that is lost](#taking-a-card-from-a-machine-that-is-lost) says.
  The pickup holds it here, then writes the attachment again with this machine's log, and says which of its hand-offs here it kept the card at and how many of the attachment's it did not add.
- **A card approved whose build phase has not started gets no write-up tab**: the pickup holds it here and adds its hand-offs, then starts its build phase here, as [`task start`](task-start.md) starts it, so that you run nothing more.
  Each open sub-issue that the machine it came from released with it is held here too, with this machine's `Machine` label, and it is they that start, each in order, and not the card.
  A card with no open sub-issue starts itself.
  A sub-issue that a slice it needs still blocks is held, as `task start` holds it, with no task, and ocnus's watch here starts it once that slice is done, while the chain is on.
  A start that stops, as in a space with no repos, is a note that says why and how to start that card with `task start`, and the pickup goes on with the next.
  With `--no-focus`, each build tab opens without Herdr showing it.
  A card taken with `--take`, which was never released, takes with it each of its open sub-issues that the lost machine approved and had not started, which start in its place, and starts itself only when Linear says it has no open sub-issue, as [taking a card from a machine that is lost](#taking-a-card-from-a-machine-that-is-lost) says.
  A card whose sub-issues Linear could not say, or none of whose sub-issues was held here, starts nothing: the pickup says to start it with `task start`, as ocnus's watch here does once it is ready while the chain is on.
  A sub-issue is held with no machine it came from, so the machine that released it never counts it as taken from there, and a handover row this machine recorded of it goes, so that `task start` here starts it.
  A handover row that ends an earlier run of the sub-issue here stays, with that run's hand-offs, and a note says that `task start` here refuses the sub-issue for it.
  A pickup run again, after one that stopped once it held the card, holds them too.
  A sub-issue it could not hold is a note that says how to pick it up alone.
- **Then it opens the card's tab**, named after the card, as [`task new`](task-new.md) opens it: in the space's folder, a researched card's too, whose research step works in its task by the task's path.
  A build card's tab is named after its task's folder, as `task start` names it, and opens in its task, in the worktree when the space has one repo and in the task's folder otherwise.
  The tab runs a fresh Claude Code session on the write-up profile, a researched card's too, or on the build profile for a build card, as [`task restart`](task-restart.md) starts one, recorded as the card's newest write-up session on this machine, or build session for a build card.
  Its first message is the phase's own, the write-up phase's, the researched card's or the build phase's, then a part from `prompts/task-pickup.md` that names the machine the card came from and has the agent read the card and its hand-offs, then the part for how its latest hand-off ended.
  After `done`, the agent goes straight on to the step in `next`, and after `needs-human`, it asks you the same question again, with its options.
  With `--no-focus`, the tab opens without Herdr showing it, as [`task new --no-focus`](task-new.md) opens one, so that Herdr goes on showing what it shows, as the card list does on the Dashboard.
- **A card waiting on its merge is watched on this machine from then on**: its latest hand-off, the question to merge its pull requests, comes with its log, so ocnus's watch on the merges here wakes its agent when one comes into conflict with its default branch or is closed without merging, and records the merge and finishes the task once they have all merged.
  The fresh agent asks you to merge them again, and runs no watch of its own.
- **A pickup that stopped part way can be run again**: while the attachment says this machine holds the card, a pickup goes on when this machine's log lacks hand-offs the attachment has, and refuses once it has them all.
  It goes on too while this machine is ahead of the attachment, and keeps the card where it is, so that the attachment carries this machine's log.

## Handing a stack over

- **Handing over any slice of a [stack of slices](stacking-slices.md) hands over every slice of the stack that has not ended**, whether it is the bottom slice, one in the middle or the top.
  The stack is each slice linked to the one given through a slice below, or a slice one of its repos sits on, down and up, as the stacks table has them, whose latest hand-off is neither done with `merged` next nor its handover, the bottom slice first.
  A slice that has merged links nothing, so two stacks that once met at it are two.
- **It hands over all of them or none**: every check runs for every slice before any agent is touched, and a slice that cannot go, such as one with changes not committed, stops the handover, naming that slice and why, with nothing put away, pushed or written.
  An agent that does not exit stops it too, before anything is pushed or written, though the sessions put away before it stay put away.
- **It takes each step for every slice before the next step for any**: it puts each slice's session away, checks each slice again, pushes each slice's commits to its wip ref, writes each slice's attachment as released, the bottom slice first, and only then records each slice's handover and throws each task away.
  With `--tell-agent`, it judges every slice's agents before it tells any, so that a slice whose agent cannot take the message stops the handover with nothing sent, then tells each slice's agent, and a slice whose task has nothing to commit may have no agent running.
  A stop once some agents were told, as one that does not start on the message, names each slice whose agent was told, for you to tell it that its slice stays on this machine.
  A run that stops before the handovers are recorded leaves every slice on this machine, with some released in Linear at most, and running it again goes on.
- **Each slice's attachment carries the stack's record**: the slices of the stack, which the pickup picks up together, and the slice's own rows of the stacks tables, its slice below, its base, the slice the repo sits on and its commit in each repo, and its pull request in a stack on GitHub.
  A card in no stack with another slice here, whose own rows say it is stacked, as one whose slice below has merged, carries its rows too.
  A slice whose slice below, or a slice one of its repos sits on, has merged carries that merge too, as this machine recorded it, since its rows still name that slice.
  The machine that picks the stack up counts that merge in neither [`task digest`](task-digest.md) nor [`task report`](task-report.md), and [`task miss`](task-miss.md) there refuses it, since this machine shipped it.
- **The slices of the same card that have not started go with the stack**, so that the machine that picks it up builds the rest of the card too.
  They are the card's open sub-issues, neither done nor canceled, with no hand-off here but a handover, that this machine holds as their approval held it.
  A sub-issue that an earlier run of the handover released before it stopped goes too, and so does one with no attachment, as one the approval could not hold.
  It asks Linear for them before any agent is touched, and stops with nothing changed when Linear cannot be asked, and again once each slice's session is put away, since this machine's watch may have started one meanwhile.
  A sub-issue that another machine holds or released, or that has started, here or as its attachment shows, stays as it is, with a note that says why, and so does one that has merged here, with no note.
  Once every slice's attachment reads back, and before any handover is recorded, it releases each of them as the approval held it, with the card they were sliced from as the card they were released with and the slice given as the stack they went with, reads them all back, and takes the `Machine` label off each.
  Each slice's attachment names them, for the pickup to find.
- **From then on this machine's watch leaves the stack alone**: it brings no change into any slice, pushes, moves and wakes nothing for any, and keeps no stack open for a task the handover left behind.
- **Picking up any slice of a stack handed over picks up every slice of it**, the bottom slice first, all or none.
  It reads the attachments of all of them in one question to Linear, and goes on only when each names the same stack, was released by the same machine and has not ended.
  It makes each slice's task as a pickup makes one, and a slice that stops removes every task made for the stack so far.
  It holds each slice in Linear, records each slice's rows of the stacks tables and adds every slice's hand-offs in one go, with the merge of each slice below that has merged, before any tab opens, deletes each wip ref, opens each slice's tab and wakes ocnus's watch once.
  So no slice there waits on a slice below that has merged, as none did on the machine it came from.
- **The pickup holds each slice that had not started, released with the stack**, with this machine's `Machine` label on each, and starts none of them itself.
  Its watch there starts each once it is ready, as it would have on the machine it came from: a slice stacked on the slice below it once that slice has passed its review step.
  Until the stack is picked up, the machine it came from leaves each of them alone: `task start` there, and the chain and the stack pass, refuse such a slice, saying it was released with the stack and how to pick the stack up.
- **There, `task stack` shows each slice on the same slice below, with the same base and the same slice in each repo**, as on the machine it came from, and ocnus's watch there keeps the stack lined up: a commit pushed to a slice's branch reaches each slice above it at its next pass.
- **Some of a stack stays as it is, for now**: a rebase that `task restack` has not pushed yet is refused, but for one that is settled, which is pushed as [handing a card over](#handing-a-card-over) says.

## Taking a card from a machine that is lost

- **`task pickup <space> <card> --take` takes a card another machine holds and never released**, as one that is lost, or left at home with the card on it.
  It says what may be lost first: what that machine recorded of the card after its last hand-off, and any commits of the card that it had not pushed by then, stay on that machine.
  Then it goes on as a pickup does, from the attachment that machine's last hand-off wrote: the card's whole log up to that hand-off, and for a card in its build phase, its task made again from the commits that hand-off pushed to the wip refs.
  It writes the attachment as held by this machine, and reads it back, so that two machines that take the card at once do not both go on.
  For a card another machine released, `--take` changes nothing: the pickup is a pickup.
- **A card approved whose build phase has not started is taken, then starts its build phase here**, such as a sub-issue held from its approval: it has no task to make again and no agent to carry on, so the take starts it, as [`task start`](task-start.md) starts it.
  The take holds it here and adds its hand-offs, of which a sub-issue held from its approval has none, then asks Linear for its open sub-issues, and starts it when it has none, whether the chain is on or off.
  A card that a card it needs still blocks is held, as `task start` holds it, with no task, and ocnus's watch here starts it once that card is done, while the chain is on.
  A start that stops, as in a space with no repos, is a note that says why and how to start the card with `task start`.
  A card with open sub-issues does not start, since they start in its place: the take takes with it each one that the lost machine approved and had not started, then starts each, in order, whether the chain is on or off.
  Each is held here, from the lost machine, with this machine's `Machine` label, and its hand-offs added, of which it has none, as the card is.
  The take names each open sub-issue it leaves, with how to take it by itself, by who holds it in Linear.
  One that the lost machine holds has started there, and is taken with `task pickup <space> <sub-issue> --take`, as the card was.
  One that another machine holds is left there, to hand over there, or to take with `--take` should that machine be lost too.
  One that a machine released is picked up with `task pickup <space> <sub-issue>`, and one that no machine holds is started here with `task start`.
  A take run again, after one that stopped once it held the card, takes the sub-issues that one held here too.
  When Linear cannot say whether it has any, or who holds them, the take takes none of them and says so, with how to take each by itself, and to start the card with `task start`, as ocnus's watch here does once it is ready while the chain is on.
- **A slice in a [stack of slices](stacking-slices.md) is taken with every slice of its stack**, as [taking a stack from a machine that is lost](#taking-a-stack-from-a-machine-that-is-lost) says.
- **It refuses a card in its build phase whose attachment names none of its task's repos**, and changes nothing, rather than open a session of the write-up phase for it.
  That happens when no hand-off on the machine it came from could push the card's commits to origin, as from a repo with no origin or a worktree on no branch, so there is nothing here to make its task from.
  It says so, and that the card stays on that machine, to be handed over there once that machine is back.
  A card approved whose build phase has not started has no task to name either, and is taken all the same, then starts its build phase here, as above.
- **A card this machine carried past the attachment stays where this machine's hand-offs put it**, as when it started the card, built it and opened its pull requests while Linear still had another machine holding it, as with LAB-645.
  The take adds none of the attachment's hand-offs, which were recorded before this machine's latest and would put the card back where the other machine left it.
  It holds the card here, writes the attachment again with this machine's log, and says which hand-off here it kept the card at and how many of the attachment's hand-offs it did not add.
  It makes no task, opens no tab and starts nothing, since this machine has the card's task and session already, and the chain does not start it.
  ocnus's watch here goes on with the card from its latest hand-off here, as before the take: a card at its question to merge is watched until its pull requests merge, and its merge is recorded.
  A plain pickup of such a card, once the other machine has released it, does the same.

## Taking a stack from a machine that is lost

- **`task pickup <space> <card> --take` of any slice of a [stack of slices](stacking-slices.md) takes every slice of the stack that has not ended**, from the machine that holds it and never released it, as one that is lost.
  The stack is read from the record each slice's last hand-off on that machine wrote in its attachment: every slice it names, and every slice the records of those name, in turn, so a slice that started after another slice's last hand-off is found all the same.
  A slice that has ended there is not taken, but its merge, as that machine recorded it, is recorded here, so that no slice here waits on it.
  It goes on only when each slice is held by that machine, or was picked up here by a take that stopped part way, and the slice given has not ended.
- **Each slice is taken from its last hand-off on that machine**, as a take of one card takes it, the bottom slice first, all or none, as [picking up a stack](#handing-a-stack-over) does.
  It makes each slice's task from the commits its last hand-off pushed, holds each slice here in Linear, records each slice's rows of the stacks tables and adds every slice's hand-offs in one go, before any tab opens.
  So `task stack` here shows each slice on the same slice below, with the same base in each repo, as on the machine it came from, and ocnus's watch here keeps the stack lined up.
  A rebase that `task restack` had left to settle there comes with its slice's rows, as that machine recorded it.
- **It takes the slices that machine approved and had not started too**: each open slice of the card the stack was sliced from that the machine holds from its approval, with no repos and an empty log.
  Each is taken as [a card approved whose build phase has not started](#taking-a-card-from-a-machine-that-is-lost) is: with no task and no tab, to start with `task start`, as ocnus's watch here does once it is ready while the chain is on.
  A slice another machine holds is left as it is.
  When Linear cannot say which card the stack was sliced from, or its slices, the stack is taken all the same, with a note that says how to take each such slice alone.
- **Without `--take`, the pickup refuses a slice of a stack that another machine holds**, saying to hand the stack over there, or to take the whole stack here with `--take`.
- **It refuses a slice whose attachment says it is in a stack in words alone**, as an ocnus from before stacks could be taken wrote at each hand-off, and changes nothing.
  No stack can be rebuilt here from those words, so neither ocnus's watch nor `task stack` here would know of it: update ocnus on that machine and record a hand-off there, or hand the stack over there.
- **Once the machine it was taken from is back, its watch leaves the stack alone**: at each pass it asks Linear about every slice of each stack open there, in the one question it asks about the cards that wait on their merge, and records each slice another machine took as handed over.
  So it brings no change into any slice, and pushes, moves and wakes nothing for any.
  Its `task start`, and its chain, at a merge and at its catch-up, see that a slice it approved and had not started was taken, record it as handed over, and start nothing.

## Picking a card up from Herdr

- **The card list shows the cards another machine has released or holds**, in its Linear view, so that you can pick one up with a click, without its ID (see [The card list](../../herdr/guide/mods/card-list.md)).
  It tells them by the holder that `ocnus task ls <space> --json` gives each card from its ocnus attachment, and by this machine's name, which the list gives too (see [Seeing a space's cards](../../herdr/guide/seeing-a-spaces-cards.md)).
  A card whose run has ended is held by no machine, so it has neither, and neither has a card this machine holds or released.
- **A card another machine released has Pick up**, in Start's place, which runs `ocnus task pickup <space> <card>`.
- **A card another machine holds has Take**, which asks first: a click turns it into `Take from <machine>?`, and only a second click within 5 seconds runs `ocnus task pickup <space> <card> --take`.
- **On the Dashboard, both run it with `--no-focus`**, so that the Dashboard stays while the card's tab opens in its space.
- **When the pickup fails, a notification shows what ocnus said**, and the card stays where it was.

## The machine a card was taken from

- **The machine a card was taken from sees the new holder in Linear the next time it acts on the card**: when `task resume`, `task answer`, `task restart`, `task handover`, `task new`, `task start` or `task close --detach`, as the card list's Close and the web page's run it, is run for it, when it records a hand-off of it, when the chain would start it, and at each pass of ocnus's watch, which asks Linear once for every card that waits on its merge, for every stacked slice whose pr step waits for the pull request below to open, and for every slice of a stack open on that machine.
  Each command asks Linear before it does anything, and a hand-off asks once it is recorded.
  It records the card as moved, a row of the card's own, its handover, whose summary names the machine that took it and when, and whose flags name what of it is left here: the task's folder, and in each worktree the commits origin lacks and the changes not committed.
  Then the command stops, saying where the card is now, and from then on this machine leaves the card alone, as it leaves a card it handed over, until it is picked up here again.
- **A machine named in the attachment took the card from here only when the attachment shows it**: it says the card came from this machine, or its log holds a hand-off this machine recorded, which a take carries.
  When a new run takes over a run that has ended, the attachment keeps the machines the card was taken from, so that each of them still sees that the card was taken from it, though the new run's log holds none of its hand-offs.
  A handover keeps them too, with the machine the card came from, and a handover over another machine's run that has ended takes the card over from it as a hand-off would.
  A handover that Linear does not tell who holds the card, before the card's session is put away or after, stops without writing the attachment, so that it loses none of them.
  A card another machine holds that it took nothing from here, as one that machine wrote up while this one never held it in Linear, is left alone with nothing recorded: the command stops, saying how to go on with the card here, by a handover there and a pickup here, or, for a card that machine approved and has not started, that it starts the card once it is ready, and how to take it should that machine be lost.
  Ocnus's watch leaves such a card out of its pass, with a note, and asks again at the next.
- **A run of the card that has ended on another machine holds it for no machine**: its attachment says its work has merged there, or that it was closed.
  `task new`, `task start` and the chain start such a card here, even one taken from here, and the start holds it here in Linear.
  `task new` and `task start` refuse a card this machine handed over, or recorded as taken, until it is picked up here again, unless Linear says its run there has ended.
  Any other command treats a card whose ended run took nothing from here as this machine's, and one taken from here as moved.
- **It never throws away what is left**: the task, its worktrees and its branch stay as they are, with any commit that was not pushed, for you to look at and remove yourself.
- **When Linear cannot be asked, the command goes on as it would have**, with a note, and a machine with no name, or no Linear key, asks Linear nothing.

## What travels and what does not

- **The card's whole hand-off log travels**, in the attachment: every hand-off, with its time and its lines.
  A machine's own handover row does not.
- **The agent's conversation does not**: the new machine starts a new Claude Code session, which reads the card and its hand-offs.
- **A researched card's research task does not**: what the agent's runs left in it is thrown away on the machine it came from, as when the card is closed, and the new machine's task starts from the default branches.
  The Question, the Findings and the Notes are on the card, so the new agent goes on from them.
- **A build card's commits travel**, through the wip refs on origin, and for a card waiting on its merge, through its branch there too.
  Nothing in its worktrees that is not committed does: handover refuses a change or an untracked file, and an ignored file, such as a `.env` file the tests read, stays behind and is removed with the task.
- **What the agents used does not**: the tokens and dollars that `task log` shows come from each machine's own records, so a picked-up card's earlier steps show none on the new machine.
- **A taken card travels as its last hand-off left it**: what the machine it was taken from did after that hand-off stays there, and its flags name it once that machine sees the card was taken.
- **Nothing else on the card changes**: no comment is made, and the card does not move in Linear.
