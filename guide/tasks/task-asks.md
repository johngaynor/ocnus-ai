# Tasks: `task asks`

`task asks` lists every question that waits on you in a space, oldest first, so that you, or a board, can see what each agent is asking without opening its tab:

```sh
ocnus task asks my-space
```

```
Questions waiting on you in 'my-space', oldest first
ABC-122  approval  41  asked 2026-12-04T10:41:53Z, 12m 05s ago
    Approve ABC-122 as specified, planned and broken down, and start its build phase?
    options: approve | change breakdown | change plan | change specification
ABC-98  permission  p3f9a12c4  asked 2026-12-04T10:52:10Z, 1m 48s ago
    Allow Bash to run: npm test -- orders
    options: allow | refuse | allow from now on
ABC-77  merge  38  asked 2026-12-04T10:53:40Z, 18s ago, agent not running
    Merge https://github.com/acme/api/pull/7. ocnus's watch sees the merge on GitHub and records it; tell me here if you want a change instead.
    pull requests: https://github.com/acme/api/pull/7
    options: merge | a change you want made | stop here
```

Each line names the card, the question's kind, its id, and when it was asked.
Under it come the question's text, any summary the agent recorded, and its options.
With none waiting it says so.
With `--all` in the space's place, `ocnus task asks --all` lists the questions that wait on you in every space at once, each with its space, and leaves out a space where none waits (see [Tasks: every space at once](every-space-at-once.md)).
A question has one of four kinds:

| Kind | What is asking | Its options |
|---|---|---|
| `approval` | sdlc-breakdown, for your approval of the card | the skill's own: `approve`, or the section to change |
| `merge` | sdlc-pr, waiting for you to merge the card's pull requests | `merge`, a change you want made, or to stop |
| `choice` | any other question an agent handed off as `needs-human`, such as which way to settle a conflict, or the one ocnus's watch asks about a card a canceled card holds (see [Tasks: the chain](the-chain.md)) | the agent's own list, or the watch's |
| `permission` | Claude Code, before it runs a tool | `allow`, `refuse` and, where the prompt offers it, `allow from now on` |

- `merge`: It comes with the links of those still open, as ocnus's watch last saw them, or as the question names them before its first pass.
- `permission`: The text names the tool and what it would do: the command, the file or the address.

The first three are a card's latest hand-off, while that is `needs-human`, and the id is its number in the store.
A permission prompt's id starts with `p`.
`--json` prints the same as one line, for a program: `{"space": …, "questions": […]}`, the list empty when none waits.
Each question has its `id`, `card`, `kind`, `step` (the step its agent is at: its hand-off's, or for a permission prompt the step its card stands on, or `null` for a card with no hand-off), `text`, `options` (a list), `at` (when it was asked, in UTC), `seconds` (how long ago), `summary` (or `null`), `words` (whether it can be answered in your own words) and `running` (whether its agent is running, to take an answer; always `true` for the watch's question, which needs none).
A merge also has `pulls`, the links of its open pull requests, and a permission prompt `tool`, the tool's name.
