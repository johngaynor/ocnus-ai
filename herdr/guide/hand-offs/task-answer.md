# Hand-offs: your answers and `task answer`

- **The hand-off log records your answers too.**
  When you reply to a question, the agent records a hand-off with `status: answered` and what you said in a few words.
  `task log` shows how long each step took, and the time a question waited on you as a line of its own, counted in no step.
  A question with no answer yet shows how long it has been waiting.
  A step that followed a question with no recorded answer is marked as including the wait.
- **`task answer` answers one question,** the one the list showed under that id, with no one typing in the agent's tab.
  How depends on the kind:

  | Kind | An option | Your own words |
  |---|---|---|
  | `approval`, `choice` | Sent to the card's agent with `hc send`, as if typed in its tab | Sent the same way |
  | `merge` | `merge` merges each open pull request on GitHub; any other option is sent to the agent | Sent to the agent |
  | `permission` | Left for the prompt's hook, which closes the prompt with it | Refused, naming the options |

  An answer sent to the agent goes to the terminal of the card's tab whose turn has ended, the write-up phase's tab until the work starts, then the task's.
  An agent still ending its turn is waited for, for 30 seconds.
  The agent then records the answer itself, as when you answer in the tab, and `task answer` records nothing.
  Words after the first are joined, and any control character but a line break is refused.
  For `merge`, one `gh api graphql` call asks, for the branch of each of the task's worktrees, its newest pull request's state, GitHub's `mergeStateStatus` for it, the commit at its head, and the repo's `viewerDefaultMergeMethod`, the method GitHub's merge button would use for you there.
  Only when every open one is `CLEAN`, `HAS_HOOKS` or `UNSTABLE` is each merged, with one `mergePullRequest` each, by that method and only at that commit; then the watch is woken, which records the merge and finishes the task as it does when you merge on GitHub.
  One that is `DIRTY` (in conflict), `BLOCKED` (a required check or review), `BEHIND`, a draft, closed without merging, or not worked out yet stops it with none merged, and it names each and why.
  It never forces a merge past what protects a branch and never turns on auto-merge.
  A repo with no pull request on the task's branch, or one already merged, is passed over.
  It exits zero only once the agent has taken the answer (`hc` has sent it and the terminal shows the agent working, or at a prompt it has come to since), the hook has taken the option, or every open pull request has merged.
  It sends and merges nothing, says why and exits non-zero when:

  | When | What it says |
  |---|---|
  | The question was answered already, in the tab or by an earlier answer | that it no longer waits |
  | The agent has asked another question since | the same, with the newer question's id |
  | The agent is not running: its tab is closed, or holds its own shell alone | that an answer goes to a running agent |
  | The agent is at a prompt in its tab, hit an error, runs a program that reports no status, or is still working after 30 seconds | which |
  | `hc` refuses the send, or the agent does not start on the answer within 15 seconds | that; in the second case the text may still be in its prompt box |
  | A permission prompt's terminal is no longer blocked, or its hook has gone | that it no longer waits |
  | A permission prompt's hook does not take the option within 15 seconds | that the option was withdrawn, so nothing is allowed or refused later |
  | It is run from inside the session of an agent ocnus started | that only you answer |

  - The agent is not running: `merge` still merges.

  An agent's session is one whose `CLAUDE_CODE_AGENT` names one of the phase profiles, or that has `OCNUS_SPACE` or `OCNUS_CARD`, which `task build` sets and the env file cannot.
  A worktree's copy of ocnus refuses it, as it does `task hold`.
