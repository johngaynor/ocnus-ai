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
  Words after the first are joined, so they need no quotes.
- **A permission prompt** takes only one of its options.
  `allow` and `refuse` close the prompt as the same choice in the tab does, and a refusal does not interrupt the agent.
  `allow from now on` allows it with the rules the prompt itself suggested, and is an option only of a prompt that suggested some.
  Nothing is typed into the tab for it.
- **A merge answered with `merge`** is not sent to the agent.
  It merges each of the card's open pull requests on GitHub, by the method GitHub's own merge button would use for you in that repo (a merge commit, a squash or a rebase), and only at the commit GitHub was asked about.
  ocnus's watch then records the merge and finishes the task, as it does when you merge on GitHub.
  One in a stack on GitHub is merged with GitHub's asynchronous merge, which GitHub asks for to merge one, and which merges each open pull request below it in the stack too: the command waits for GitHub to say it merged, for up to two minutes, and the watch records the merge of each card it brought in (see [Tasks: stacking slices](stacking-slices.md)).
  When GitHub would not merge one of them as it stands, such as one in conflict, with a required check not passed, behind its base branch or a draft, none is merged: the command names that pull request and why, and exits non-zero.
  Nothing is forced, and no auto-merge is turned on.
  It needs `gh`, signed in.
  In a repo whose method is a squash or a rebase, the watch records the merge and leaves the task for you to finish, as when you merge that way on GitHub (see [Tasks: `task finish`](task-finish.md)).
- **The watch's question** about a card it could not start has no agent to take an answer: the card has no task yet.
  Your answer, one of its options or your own words, is recorded as the card's `start` `answered`, which ends its wait in `task log`, and nothing is sent.
  What it says, such as removing a relation in Linear and starting the card, is yours to do.

An answer is for one question, the one the list showed.
When that question no longer waits, because it was answered in the tab or by an earlier answer, or the agent has asked another since, nothing is sent or merged, and the command says why and exits non-zero.
The same goes for a question whose agent is not running, with its tab closed or its own shell in the foreground, which the list marks with `agent not running`: an answer goes to a running agent, so start it again in its tab first.
A merge answered with `merge` needs no agent, and nor does the watch's question.
An agent still ending its turn is waited for, for half a minute.
The command exits zero only once the agent has taken the answer, which is once Herdr shows it working again, once the hook of a permission prompt has taken the option, once the pull requests have merged, or, for the watch's question, once the answer is recorded.

Only you answer.
Run from inside the session of an agent ocnus started, `task answer` sends nothing and merges nothing, and says so; `task asks` lists there as anywhere.

On the `vibe` layout, Needs you does both with a click.
It lists what `task asks` lists for the space that is showing, the merges after the rest, and keeps up on its own.
A permission prompt, an approval and a merge have their options as buttons, such as Yes and No, Approve, or Merge and Ask for changes, and a merge an Open button for each pull request, which opens it in your browser.
A merge also says what its card cost, in tokens and in dollars, as `task log` gives the card's total, and says nothing of it when ocnus has no figures for the card.
An agent's own options are numbered rows.
A click runs `task answer` with that option, then shows `✓ Sent`, or what ocnus said when it refused, with the buttons back.
The last row, Something else, answers nothing: it opens the agent, for you to answer in your own words.
See [herdr/guide/mods/needs-you.md](../../herdr/guide/mods/needs-you.md#needs-you).
