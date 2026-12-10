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
    from now on: Bash(npm test:*)
ABC-77  merge  38  asked 2026-12-04T10:53:40Z, 18s ago, agent not running
    Merge https://github.com/acme/api/pull/7. ocnus's watch sees the merge on GitHub and records it; tell me here if you want a change instead.
    pull requests: https://github.com/acme/api/pull/7
    options: merge | a change you want made | stop here
```

Each line names the card, the question's kind, its id, and when it was asked.
A question whose agent is not running ends its line with `agent not running`.
One whose card is parked, waiting on you with no agent running and a session that can be continued, ends it with `parked: an answer resumes it` instead, since [`task answer`](task-answer.md) resumes the card with your answer.
Under it come, indented, the question's text, a `summary:` line when the agent recorded one, a `pull requests:` line for a merge, and its `options:`, separated by ` | `.
A permission prompt that came with suggestions for allowing it from now on then has a `from now on:` line, with the rules that answer would add, separated by `, `.
With none waiting it says so.
With `--all` in the space's place, `ocnus task asks --all` lists the questions that wait on you in every space at once, each question's line starting with its space's name, and leaves out a space where none waits (see [Tasks: every space at once](every-space-at-once.md)).
A question has one of four kinds:

| Kind | What is asking | Its options |
|---|---|---|
| `approval` | sdlc-breakdown, for your approval of the card: a `needs-human` hand-off of the breakdown step whose first option starts with `approve` | the skill's own: `approve`, `change breakdown`, `change plan` or `change specification` |
| `merge` | sdlc-pr, waiting for you to merge the card's pull requests: a `needs-human` hand-off of the pr step whose first option is `merged` | `merge`, in that option's place, then the skill's own: `a change you want made` or `stop here` |
| `choice` | any other question an agent handed off as `needs-human`, such as which way to settle a conflict, or the one ocnus's watch asks about a card a canceled card holds (see [Tasks: the chain](the-chain.md)) | the agent's own list, or the watch's |
| `permission` | Claude Code, before it runs a tool, in the tab of an agent `task new` or `task build` started | `allow`, `refuse` and, where the prompt came with suggestions for it, `allow from now on` |

- `merge`: It comes with the links of its open pull requests, one in conflict among them, as ocnus's watch last saw them, in `~/.config/ocnus/merges/<space>/<card>.pulls`, or as the question names them in its own text before the watch's first pass.
  On its `pull requests:` line, a link whose checks the watch last saw still running is followed by `(checks running)`, and one with a check that failed, once none of them runs, by `(a check failed)`, as the watch keeps them in `~/.config/ocnus/merges/<space>/<card>.checks`.
- `permission`: The text names the tool and what it would do: the command, the file or the address, such as `Allow Bash to run: npm test` or `Allow Edit on the file: /repo/app.ts`.
  Its rules are what `allow from now on` would add, as text, from the suggestions Claude Code made with the prompt, which ocnus does not keep as they came.
  A rule is its tool and what it covers, such as `Bash(npm test:*)`, or its tool alone, such as `WebFetch`, with `deny` or `ask` first when the suggestion is not to allow.
  A mode reads `mode <mode>`, such as `mode acceptEdits`, and a folder `folder <path>`.
  A suggestion of any other kind reads as its kind, then each rule or folder it names, so that none is left out.

The first three are a card's latest hand-off, for as long as that is `needs-human`, read from the store as `task log` reads it, and the id is that row's number in the store.
So an answer the agent records, or a newer question, makes the id stale.
A permission prompt's id is `p` and eight hex digits.
`--json` prints the same as one line, for a program: `{"space": "<space>", "questions": […]}`, the list empty when none waits, each question with the fields under [In detail](#in-detail).

## In detail

- **Each question's fields in `--json`.**

  | Field | What it holds |
  |---|---|
  | `id` | The question's id, a string: what `task answer` takes |
  | `card`, `kind`, `text` | The card, one of the four kinds, and what is asked |
  | `step` | The step the question's agent is at |
  | `options` | The options, a list of strings |
  | `dismiss` | For an agent's own list of options, `Something else / dismiss`, the row the Needs you mod draws last under them, which turns down every option, so that the agent waits for you in its chat (see [Tasks: `task answer`](task-answer.md)); null for an approval, a merge, a permission prompt and the watch's question, which has no agent |
  | `at`, `seconds` | When it was asked, in UTC, and how many seconds ago |
  | `summary` | The summary the agent recorded with the question, or null |
  | `words` | Whether it can be answered in your own words: false for a permission prompt |
  | `running` | Whether the card's agent is running, in its tab, to take an answer: false with the tab closed, or its own shell alone in it, and always true for the watch's question, which needs none |
  | `parked` | Whether the card is parked, with its agent not running and a session that `task answer` resumes with the answer, and false for a permission prompt and for the watch's question |
  | `pulls` | For a merge only: the links of its open pull requests, as above |
  | `checks` | For a merge only: an object from the link of each of those pull requests whose checks still run or have failed to `running` or `failed`, as above, and `{}` when there is none |
  | `used` | For a merge only: what its card's agents have used in all, from `~/.config/ocnus/cost.db`, as `{"tokens", "cost", "partial", "text"}`, where `tokens`, `cost` and `partial` are the card's total as `task log <space> --json` gives it and `text` is that total in words as `task log <space>` gives it, such as `1.2M tokens, ≈$3.10 at API prices` or `60.0M tokens, ≈$24.75 at API prices, not the whole card`, or null when ocnus has no figures for the card, when they add up to no tokens, or when they cannot be read |
  | `tool` | For a permission prompt only: the tool's name |
  | `rules` | For a permission prompt only: the rules `allow from now on` would add, a list of strings, as above, and empty when the prompt came with no suggestions |

  - `step`: For an approval, a choice or a merge, the step of its hand-off.
    For a permission prompt, the step its card stands on, as the Step counts section places a card: the step that comes next when the card's latest hand-off is `done`, and that hand-off's own step otherwise, as after an answer.
    null for a card with no hand-off.

- **`task asks --all` with `--json`** prints one line, `{"spaces": [...]}`: each space's part is what `task asks <space> --json` prints, with `"space"` put first in each question, or `{"space", "error"}` for a space whose questions could not be listed.
- **It changes nothing.**
  It reads the store, the watch's files, `cost.db` and Herdr, so a worktree's copy of ocnus runs it.
  It needs `sqlite3` and `jq`.
