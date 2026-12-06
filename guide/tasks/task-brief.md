# Tasks: `task brief`

To catch up on a card's agent without going to its tab, ask for its brief: the one the `brief` skill gives in the tab, with the original task, what has happened so far and what the agent is doing now, in no more than five lines.

```sh
ocnus task brief my-space ABC-122
```

It leaves the agent alone.
`task new` and `task build` give `claude` the ID of the session they start it in, and record it as the card's, so `claude` makes the brief in a copy of the card's newest session: its build agent's once `task build` has started one, the one started last, or else its write-up agent's.
The copy has no tools and is never saved, and nothing is sent to the agent's tab, so an agent in the middle of a turn keeps working, and a question it is waiting on, in a hand-off or on a permission prompt, stays unanswered.
The brief says what the agent was doing or asking when the copy was made.
It is given whatever the agent is doing, with its tab open or closed, and once the card has merged and its task is finished, for as long as Claude Code keeps the session's transcript.

A new brief is a model call, so it runs on `haiku` at low effort, since it reads the agent's whole conversation (`OCNUS_BRIEF_MODEL` picks another model), and it is paid for as the agents are: on your Claude subscription, or on the saved Anthropic key when `ocnus billing` is on `api`, where it stops before the call with no key saved.
So ocnus keeps the last brief of each card.
Asked again before another hand-off is recorded for the card, or another agent is started on it, it gives the kept one, saying when it was made, and makes no model call.
`--refresh` makes a new one.
`--json` gives the brief as one line for programs, with when it was made and whether it is the kept one.

A card gets no brief when no session of its agent is recorded, as when no agent was started on it, or only before ocnus recorded sessions, when its agent runs in another harness, and when Claude Code no longer keeps the session's transcript.
The command then says why and exits non-zero, as it does when Claude Code could not make the brief.
See [herdr/guide/hand-offs/task-brief.md](../../herdr/guide/hand-offs/task-brief.md).
