# Tasks: permission prompts

A permission prompt is seen through a Claude Code hook, which `task new` and `task build` give every `claude` they start: `ocnus task hold <space> <card>`.
Claude Code runs it beside the prompt.
It writes the question to `~/.config/ocnus/asks/<space>/<card>/<id>.json`, the tool and what it would do and nothing else of the session, and waits.
`task answer` leaves the option beside that file, and the hook prints the decision that closes the prompt.
Once the prompt is answered in the tab, the hook sees that its terminal is no longer blocked and ends without deciding, and its file goes.
So the list shows a prompt only while its hook waits and Herdr says its terminal is blocked.
What it cannot see:

- A prompt only the person in the tab can answer: a question the agent asks mid-step with its own options (`AskUserQuestion`), and a plan to approve (`ExitPlanMode`).
  The hook leaves both alone.
- Any other prompt of Claude Code's, such as a sign-in, and the prompts of a harness other than `claude`.
  `task log` still says the agent is waiting in its tab.
- The prompts of an agent that was started before this hook was there, or not by `task new` or `task build`, until it is started again by one.
- A prompt on a machine without `jq` or Herdr's `hc`, or of an agent whose terminal is not one of herdr-core's.

When an agent has two prompts at once, both are listed, and each is answered by its own id.
One of them answered in the tab stays in the list until the other is answered too, since the terminal stays blocked until then, and an answer to it does nothing.
