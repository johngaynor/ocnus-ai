# Tasks: permission prompts

A permission prompt is seen through a Claude Code hook, which `task new` and `task build` give every `claude` they start: `ocnus task hold <space> <card>`.
Claude Code runs it beside the prompt.
It writes the question to `~/.config/ocnus/asks/<space>/<card>/<id>.json`, the tool and what it would do and nothing else of the session, and waits.
`task answer` leaves the option beside that file, and the hook prints the decision that closes the prompt.
Once the prompt is answered in the tab, or the agent has gone, the hook sees that its terminal is no longer blocked and ends without deciding, and its file goes.
So the list shows a prompt only while its file is there, its hook is alive and Herdr says its terminal is blocked.
What it cannot see:

- A prompt only the person in the tab can answer: a question the agent asks mid-step with its own options (`AskUserQuestion`), and a plan to approve (`ExitPlanMode`).
  Claude Code takes no answer to them from a hook, so the hook leaves both alone.
- Any other prompt of Claude Code's, such as a sign-in, for which it runs no such hook, and the prompts of a harness other than `claude`, which has no such hook.
- The prompts of an agent that was started before this hook was there, or not by `task new` or `task build`, which has no hook until one of them starts it again.
- A prompt on a machine without `jq` or Herdr's `hc`, or of an agent whose terminal is not one of herdr-core's, where the hook cannot ask about its terminal, so it ends at once.

`task log` still says that an agent at any of these prompts waits in its tab.

When an agent has two prompts at once, each has a hook and a question of its own, so both are listed, and each is answered by its own id.
One of them answered in the tab stays in the list until the other is answered too, since the terminal stays blocked until then, and an answer to it does nothing, since Claude Code has closed that prompt already.

## In detail

- **The hook.**
  `task new` and `task build` give it as a `PermissionRequest` hook for every tool, in the one `--settings=` they give `claude`, with a week to wait.
  Claude Code runs it with the tool and its input on stdin, and takes the decision it prints as the prompt's answer.
  The question's file holds its id, the card, when it was asked, the tool, the text, whether the prompt came with suggestions for allowing it from now on, the rules those would add, as text, as [`task asks`](task-asks.md) gives them, the hook's own process and its terminal, from `HC_TERMINAL_ID`.
  The file is readable by you alone, since the text copies a command.
  Then the hook looks every second: at `hc`, for whether its terminal is still blocked, and for an answer.
  `task answer` leaves the option as `<id>.answer`.
  The hook takes it, by renaming it, and prints `allow`, `allow` with the prompt's own suggestions as `updatedPermissions`, or `deny` with a message that you refused it, and no `interrupt`, so the agent goes on with its turn.
  A hook that was killed leaves its file, which is not listed, and the card's next hook removes it.
  Whatever goes wrong, the hook prints nothing and exits zero, which leaves the prompt in the tab as it was.
  It presses no keys in the tab: a key would answer whatever prompt is there by then.
