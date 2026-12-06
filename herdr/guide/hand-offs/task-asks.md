# Hand-offs: `task asks`

- **`task asks` lists the questions that wait on you,** oldest first, for a space: what a board needs to show each one as buttons.
  A question has one of four kinds:

  | Kind | What it is | Its options |
  |---|---|---|
  | `approval` | A `needs-human` hand-off of the breakdown step whose first option starts with `approve`: `sdlc-breakdown` asking you to approve the card | The skill's: `approve`, `change breakdown`, `change plan`, `change specification` |
  | `merge` | A `needs-human` hand-off of the pr step whose first option is `merged`: `sdlc-pr` waiting for you to merge the card's pull requests | `merge`, in that option's place, then the skill's: `a change you want made`, `stop here` |
  | `choice` | Any other `needs-human` hand-off: the agent's own list | The ones the agent recorded |
  | `permission` | Claude Code asking to allow a tool, in the tab of an agent `task new` or `task build` started | `allow`, `refuse` and, when the prompt came with suggestions for it, `allow from now on` |

  The first three are a card's latest hand-off, for as long as that is `needs-human`, read from the store as `task log` reads it, and the question's id is that row's number.
  So an answer the agent records, or a newer question, makes the id stale.
  A permission prompt's id is `p` and eight hex digits.
  Each line of the list has the card, the kind, the id and when it was asked, then, indented, the text, a `summary:` when the agent recorded one, `pull requests:` for a merge, and `options:`, separated by ` | `.
  A question whose agent is not running ends its line with `agent not running`.
  With none waiting it says so.
  `--json` prints one line, `{"space": "<space>", "questions": [...]}`, the list empty when none waits, each question with:

  | Field | What it holds |
  |---|---|
  | `id` | The question's id, a string: what `task answer` takes |
  | `card`, `kind`, `text` | The card, one of the four kinds, and what is asked |
  | `step` | The step the question's agent is at |
  | `options` | The options, a list of strings |
  | `at`, `seconds` | When it was asked, in UTC, and how many seconds ago |
  | `summary` | The summary the agent recorded with the question, or null |
  | `words` | Whether it can be answered in your own words: false for a permission prompt |
  | `running` | Whether the card's agent is running, in its tab: false with the tab closed, or its own shell alone in it |
  | `pulls` | For a merge only: the links of its open pull requests, one in conflict among them, as ocnus's watch last saw them (`~/.config/ocnus/merges/<space>/<card>.pulls`), or before its first pass the links in the question's own text |
  | `used` | For a merge only: what its card's agents have used in all, from `~/.config/ocnus/cost.db`, as `{"tokens", "cost", "partial", "text"}`, where `tokens`, `cost` and `partial` are the card's total as `task log <space> --json` gives it and `text` is that total in words as `task log <space>` gives it, such as `1.2M tokens, ≈$3.10 at API prices` or `60.0M tokens, ≈$24.75 at API prices, not the whole card`, or null when ocnus has no figures for the card, when they add up to no tokens, or when they cannot be read |
  | `tool` | For a permission prompt only: the tool's name |

  - `card`, `kind`, `text`: A permission prompt's text names the tool and what it would do, such as `Allow Bash to run: npm test` or `Allow Edit on the file: /repo/app.ts`.
  - `step`: For an approval, a choice or a merge, the step of its hand-off.
    For a permission prompt, the step its card stands on, as the Step counts section places a card: the step that comes next when the card's latest hand-off is `done`, and that hand-off's own step otherwise, as after an answer.
    null for a card with no hand-off.

  `task asks --all` lists the questions that wait in every space at once, each question's line starting with its space's name, and leaves out a space where none waits.
  With `--json` it prints one line, `{"spaces": [...]}`: each space's part is what `task asks <space> --json` prints, with `"space"` put first in each question, or `{"space", "error"}` for a space whose questions could not be listed (see [Tasks: every space at once](../../../guide/tasks/every-space-at-once.md)).

  It reads the store, those files and Herdr, and changes nothing, so a worktree's copy of ocnus runs it.
  It needs `sqlite3` and `jq`.
