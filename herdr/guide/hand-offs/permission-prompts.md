# Hand-offs: permission prompts

- **A permission prompt is seen through a Claude Code hook.**
  `task new` and `task build` start `claude` with a `PermissionRequest` hook for every tool, in the one `--settings=` they give it: the command `ocnus task hold <space> <card>`, with a week to wait.
  Claude Code runs it beside the prompt, with the tool and its input on stdin, and takes the decision it prints as the prompt's answer.
  The hook writes the question to `~/.config/ocnus/asks/<space>/<card>/<id>.json`: its id, the card, when it was asked, the tool, the text, whether the prompt came with suggestions for allowing it from now on, its own process and its terminal, from `HC_TERMINAL_ID`.
  Nothing else of what it was handed is kept, and the file is readable by you alone, since the text copies a command.
  Then it looks every second: at `hc`, for whether its terminal is still blocked, and for an answer.
  `task answer` leaves the option beside the question, as `<id>.answer`.
  The hook takes it, by renaming it, and prints `allow`, `allow` with the prompt's own suggestions as `updatedPermissions`, or `deny` with a message that you refused it, and no `interrupt`, so the agent goes on with its turn.
  Once its terminal is no longer blocked, the prompt was answered in the tab or the agent has gone: the hook ends with no decision and removes its file.
  So the list shows a prompt only while its file is there, its hook is alive and `hc` says its terminal is blocked.
  A hook that was killed leaves its file, which is not listed, and the card's next hook removes it.
  Whatever goes wrong, the hook prints nothing and exits zero, which leaves the prompt in the tab as it was.
  It presses no keys in the tab: a key would answer whatever prompt is there by then.
  What the hook cannot see:

  | Prompt | Why |
  |---|---|
  | `AskUserQuestion`, a question the agent asks mid-step, and `ExitPlanMode`, a plan to approve | Claude Code takes no answer to them from a hook, so the hook leaves them alone |
  | Any other prompt of Claude Code's, such as a sign-in | It runs no such hook for them |
  | A prompt of a harness other than `claude` | It has no such hook |
  | A prompt of an agent started before the hook was given, or not by `task new` or `task build` | It has no hook until one of them starts it again |
  | A prompt in a terminal that is not herdr-core's, or on a machine without `jq` or `hc` | The hook cannot ask about its terminal, so it ends at once |

  `task log` still says that such an agent waits in its tab.
  When an agent has two permission prompts at once, each has a hook and a question of its own.
  One of them answered in the tab stays listed until the terminal is no longer blocked, and an answer to it does nothing, since Claude Code has closed that prompt already.
