# Tasks: `task answer`

`task answer` answers one of them, named by its card and its id, with no one typing in the agent's tab:

```sh
ocnus task answer my-space ABC-122 41 approve
ocnus task answer my-space ABC-122 41 change plan: keep the old exporter
ocnus task answer my-space ABC-98 p3f9a12c4 allow
ocnus task answer my-space ABC-77 38 merge
```

- **An approval, a choice or a merge** takes one of its options, or your own words in place of one.
  Either goes to the card's agent as if you had typed it in its tab, and the agent goes on as it does when you answer there: it records your answer and carries on.
  It goes without the terminal `task answer` runs in, such as an Orchestrate chat's or a shell tab's, which `hc` would name as its sender, so that the agent gets it as yours and not as a message from that terminal.
  Words after the first are joined, so they need no quotes.
- **A permission prompt** takes only one of its options.
  `allow` and `refuse` close the prompt as the same choice in the tab does, and a refusal does not interrupt the agent.
  `allow from now on` allows it with the rules the prompt itself suggested, and is an option only of a prompt that suggested some.
  Nothing is typed into the tab for it.
- **A merge answered with `merge`** is not sent to the agent.
  It merges each of the card's open pull requests on GitHub by squash, whatever method GitHub's own merge button would use for you in that repo, and only at the commit GitHub was asked about.
  ocnus's watch then records the merge and finishes the task, as it does when you merge on GitHub.
  One in a stack on GitHub is merged with GitHub's asynchronous merge, which GitHub asks for to merge one, and which merges each open pull request below it in the stack too: the command waits for GitHub to say it merged, for up to two minutes, and the watch records the merge of each card it brought in (see [Tasks: stacking slices](stacking-slices.md)).
  When GitHub would not merge one of them as it stands, such as one in conflict, with a required check not passed, behind its base branch or a draft, none is merged: the command names that pull request and why, and exits non-zero.
  So it is for one in a repo that does not allow squash merging: the command names its repo, and says to turn on "Allow squash merging" in the repo's settings on GitHub, under Pull Requests, as ocnus never changes a repo's settings, nor merges by another method.
  So it is too for a stacked slice's pull request that goes into the slice below's branch and is in no stack on GitHub, since its commits, squashed there, would never reach the default branch, nor its task finish: the command says to merge the slice below first, after which the pull request is moved into the default branch and merges by squash.
  Nothing is forced past what protects a branch, and no auto-merge is turned on.
  It needs `gh`, signed in.
  The watch records a squashed pull request's merge and finishes the task, as when you merge that way on GitHub, since `task finish` asks the forge for the head each pull request merged (see [Tasks: `task finish`](task-finish.md)).
  With the forge on GitLab, it merges each of the card's open merge requests on the GitLab of its repo by squash, and only at the commit GitLab was asked about (see [Setting up a machine: the forge](../setting-up/forge.md)).
  The merge method the repo has there (a merge commit, semi-linear or fast-forward) still decides whether a merge commit comes beside the squash commit.
  When GitLab would not merge one of them as it stands, such as one in conflict, with a pipeline that must pass or an approval missing, needing a rebase or a draft, none is merged, as on GitHub.
  So it is for one in a repo whose "Squash commits when merging" is "Do not allow": the command names its repo, and says to set that to anything else in the repo's settings on GitLab, under Merge requests.
  So it is too for a stacked slice's merge request, which goes into the slice below's branch, as on GitHub (see [Tasks: stacking slices](stacking-slices.md)).
  GitLab from 16.5, as on gitlab.com, makes a merge in the background, so the command waits for GitLab to say each one merged, for up to a minute, before it merges the next.
  When GitLab refuses a merge, or the merge fails inside GitLab, the command gives GitLab's words, and names each one merged before it.
  It passes GitLab no strategy, so it starts no merge train and turns on no auto-merge: when a merge request is still open after that minute, as in a repo that merges through a merge train, the command says it has not merged, and to look on GitLab whether it did.
  It needs `glab`, signed in to the host of each repo.
- **The watch's question** about a card it could not start has no agent to take an answer: the card has no task yet.
  Your answer, one of its options or your own words, is recorded as the card's `start` `answered`, which ends its wait in `task log`, and nothing is sent.
  What it says, such as removing a relation in Linear and starting the card, is yours to do.

An answer is for one question, the one the list showed.
When that question no longer waits, because it was answered in the tab or by an earlier answer, or the agent has asked another since, nothing is sent or merged, and the command says why, with the newer question's id when there is one, and exits non-zero.
A card whose Claude Code agent is idle in its tab but reports no status to Herdr is answered as one whose agent reports idle, once its turn hooks say it is at rest there (see [Tasks: the turn hooks](turn-ends.md#an-agent-that-reports-no-status)).
The answer then counts as taken once hc says the agent is working, or once its turn file says `go`, written from its terminal since the answer was sent.
A question whose agent is not running, with its tab closed or its own shell in the foreground, is answered by resuming its card, when the card is parked: its session can be continued, as [`task resume`](task-resume.md) continues one, and the list marks the question `parked: an answer resumes it`.
Its tab opens again without Herdr showing it, or its shell is given the command, and the session continues with your answer as its message, so that the agent records your answer and carries on as if you had typed it in its tab.
One that cannot be resumed, such as one with no session recorded, which the list marks `agent not running`, takes no answer: nothing is sent, and the command says why.
A merge answered with `merge` needs no agent, and nor does the watch's question.
An agent still ending its turn is waited for, for half a minute, and a resumed one for a minute, since `claude` starts first.
While a `task close` waits to put the agent's session away, as the one that parks a card once its agent asks (see [Tasks: `task resume`](task-resume.md#parking-a-card-once-it-asks)), nothing is sent or resumed: the command waits up to 30 seconds for it to end, saying so, then resumes the card it parked, or gives the answer to the agent it left.
That wait and the minute a resumed agent is given after it fit in the 2 minutes the Needs you mod gives the command.
The command exits zero only once the agent has taken the answer, which is once `hc` has sent it and Herdr shows the agent working again, or at a prompt it has come to since, once a parked card's resumed agent is working, or at a prompt, once the hook of a permission prompt has taken the option, once every open pull request has merged, or, for the watch's question, once the answer is recorded.

Only you answer.
Run from inside the session of an agent ocnus started, `task answer` sends nothing and merges nothing, and says so; `task asks` lists there as anywhere.

On the `vibe` layout, Needs you does both with a click.
It lists what `task asks` lists for the space that is showing, the merges after the rest, and keeps up on its own.
A permission prompt, an approval and a merge have their options as buttons, such as Yes and No, Approve, or Merge and Ask for changes, and a merge an Open button for each pull request, which opens it in your browser.
A merge also says what its card cost, in tokens and in dollars, as `task log` gives the card's total, and says nothing of it when ocnus has no figures for the card.
An agent's own options are numbered rows.
A click runs `task answer` with that option, then shows `✓ Sent`, or what ocnus said when it refused, with the buttons back.
On a parked card's question, the click resumes the card with that option, as `task answer` does.
The last row, `Something else / dismiss`, turns down every option: a click sends it as any row does, and the agent records it as your answer, then asks nothing, records no other hand-off and runs nothing until you tell it what you want in its chat.
Its question then leaves Needs you, and the card shows as Stuck until you type there (see [Hand-offs: stuck and stopped agents](../../herdr/guide/hand-offs/stuck-agents.md)).
The question ocnus's watch asks about a card a canceled card holds has no agent to wait, so its last row is Something else, which answers nothing.
See [herdr/guide/mods/needs-you.md](../../herdr/guide/mods/needs-you.md#needs-you).

## In detail

- **The hand-off log records your answers too.**
  When you reply to a question, the agent records a hand-off with `status: answered` and what you said in a few words.
  `task log` shows how long each step took, and the time a question waited on you as a line of its own, counted in no step.
  A question with no answer yet shows how long it has been waiting.
  A step that followed a question with no recorded answer is marked as including the wait.
- **How `task answer` answers each kind.**
  An answer that goes to the agent, of an approval, a choice or a merge but `merge` itself, is sent with `hc send` to the terminal of the card's tab whose turn has ended: the write-up phase's tab until the work starts, then the task's.
  It goes after `--`, so that an answer that starts with `-`, such as one written as a list, is not taken for one of hc's options.
  A parked card's answer is its tab's message instead: its tab runs `ocnus task resume <space> <card> --in-tab -- <answer>`, as `task resume --no-focus -- <answer>` opens it, which continues the card's session with `claude --resume=<ID> -- <answer>`, so that an answer that starts with `-`, such as one written as a list, is not taken for an option.
  The agent then records the answer itself, and `task answer` records nothing.
  Any control character in your words but a line break is refused.
  A permission prompt's option is left for the prompt's hook, which closes the prompt with it (see [Tasks: permission prompts](permission-prompts.md)), and your own words for one are refused, naming its options.
- **How `merge` merges.**
  One `gh api graphql` call asks, for the branch of each of the task's worktrees, its newest pull request's state, GitHub's `mergeStateStatus` for it, its base branch, the commit at its head, and the repo's `squashMergeAllowed`, whether it allows squash merging, and its default branch.
  Only when every open one is `CLEAN`, `HAS_HOOKS` or `UNSTABLE`, in a repo whose `squashMergeAllowed` is true, is each merged, with one `mergePullRequest` each, by `SQUASH`, and then the watch is woken.
  One in a repo whose `squashMergeAllowed` is false, one into another branch than the default branch and in no stack on GitHub, or one that is `DIRTY` (in conflict), `BLOCKED` (a required check or review), `BEHIND`, a draft, closed without merging, or not worked out yet stops it with none merged.
  A repo with no pull request on the task's branch, or one already merged, is passed over.
  With the forge on GitLab, one `glab api graphql` call for each host asks, for the branch of each worktree there, its newest merge request's state, GitLab's `detailedMergeStatus` for it, its target branch, the commit at its head, its `squashOnMerge`, and its repo's `squashReadOnly` and default branch.
  A repo whose `squashReadOnly` is true while the merge request's `squashOnMerge` is false does not allow squash merging, which is how GitLab gives "Do not allow", and it stops the merge with none merged, since GitLab would merge there without a squash, saying nothing.
  So does one whose target branch is not the default branch.
  Only when every open one is `MERGEABLE` is each merged, with one `mergeRequestAccept` each, at that commit, with `squash: true`, and no `strategy`.
  When GitLab answers it still `opened`, as GitLab from 16.5 does while it merges in the background, the merge request's `state` and `mergeError` are asked once a second until it is `merged`, or its merge failed with a `mergeError`, for up to a minute.
  `CONFLICT` is in conflict, and so is `BROKEN_STATUS`, which GitLab 15.6 to 16.0 give for a conflict, `NEED_REBASE` is behind, and `DRAFT_STATUS` is a draft.
  `UNCHECKED`, `CHECKING`, `PREPARING`, `APPROVALS_SYNCING`, and a merge request locked while GitLab merges it, are not worked out yet, and any other status, such as `CI_MUST_PASS`, `NOT_APPROVED` or `BLOCKED_STATUS`, is blocked.
  Each of them stops it with none merged, as on GitHub.
- **When it sends and merges nothing.**
  Besides a question that no longer waits, an agent that is not running and cannot be resumed, and a run from inside an agent's session, it sends and merges nothing, says why and exits non-zero when:

  | When | What it says |
  |---|---|
  | The agent is at a prompt in its tab, hit an error, or is still working after 30 seconds | which |
  | The agent's tab runs a program that reports no status and is not the card's agent at rest, or a terminal `hc` cannot answer for | that what the agent is doing is not known, and what you can do instead: type the answer in that tab yourself, or end what runs there and run it again, which then resumes the card with the answer |
  | `hc` refuses the send, or the agent does not start on the answer within 15 seconds | that; in the second case the text may still be in its prompt box |
  | A parked card's tab cannot be opened, or its shell cannot be given the command | why |
  | A parked card's resumed agent does not start on the answer within a minute | that, and where its session was resumed, so that you can look in its tab |
  | A `task close` still waits to put the agent's session away after 30 seconds | that the session is being put away |
  | A permission prompt's terminal is no longer blocked, or its hook has gone | that it no longer waits |
  | A permission prompt's hook does not take the option within 15 seconds | that the option was withdrawn, so nothing is allowed or refused later |

  An agent's session is one whose `CLAUDE_CODE_AGENT` names one of the phase profiles, or that has `OCNUS_SPACE` or `OCNUS_CARD`, which `task build` sets and the env file cannot.
  A worktree's copy of ocnus refuses `task answer`, as it does `task hold`.
