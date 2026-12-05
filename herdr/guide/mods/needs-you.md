# The `needs-you` mod

Needs you, the right column of `vibe`: the questions that wait on you in the space that is showing, most urgent first, each answered with a click, with nothing typed in the agent's tab.
See [Needs you](#needs-you).

## Needs you

On the `vibe` layout, the right column is Needs you: the questions that wait on you in the space that is showing, as `task asks` lists them (see [Hand-offs](../../README.md#hand-offs)), each answered with a click and with nothing typed in the agent's tab.
An agent with no question waiting is not in it.

- **It lists what `task asks <space> --json` lists, most urgent first:** permission prompts, approvals and the agents' own lists of options, then merges, and within each of those two groups the question that has waited longest first.
  That is ocnus's order, oldest first, with the merges moved after the rest, which is the one thing the mod orders.
  Its heading says how many there are, as `Needs you · 3`.
- **Each question shows** its card's ID and title, the step its agent is at (`step`), how long it has waited, as `<1m`, then in whole minutes, hours or days, such as `6m`, `2h` or `3d`, and its kind: Permission, Approve? or Asking in the theme's `blocked` colour, and Merge? in its `done` colour.
  Under them come the question's text and, when the agent recorded one with it, its summary.
  The titles come from `task ls <space> --json`, so a card `task ls` does not list, as when no Linear key is saved, shows its ID alone.
  A read of the titles that fails leaves the ones the space's last read gave.
- **A permission prompt, an approval and a merge show their options as buttons in a row**, in the order ocnus gives them, the first standing out.
  Each answers with the option ocnus gave:

  | Kind | Button | Answers with |
  |---|---|---|
  | `permission` | Yes | `allow` |
  | `permission` | No | `refuse` |
  | `permission` | Yes, and don't ask again, only where the prompt offers it | `allow from now on` |
  | `approval` | Approve, Change breakdown, Change plan, Change specification: each option with a capital | the option, such as `approve` |
  | `merge` | Merge | `merge`, which merges the card's pull requests on GitHub |
  | `merge` | Ask for changes | `a change you want made`, which goes to the agent |
  | `merge` | Open and a pull request's repo and number, such as `Open acme/api#7 ↗`, for each of the card's open pull requests (`pulls`) | nothing: it opens the pull request in your browser |

  A merge's `stop here` has no button: give it in the agent's tab.
- **An agent's own list of options is a stack of rows**, in the agent's order, each with its number and the option as the agent wrote it, on as many lines as it needs.
  The last row is Something else.
  A click on it answers nothing and runs no command: it sets Herdr's shared value `ocnus.open` to `{space, card}`, which the opened agent (LAB-239) reads to open that agent on its conversation, where you answer in your own words.
  Until the opened agent is installed, nothing reads it.
  When the agent's own last option is Something else, in any case, it shows once, as that row.
- **A click on any other button or row answers its question,** with `ocnus task answer <space> <card> <question> <option>`.
  From the click, the question shows the choice beside a spinner in place of its buttons or rows, and takes no second answer.
  Once the command exits zero, which is once ocnus says the agent, the prompt's hook or GitHub took the answer, it shows `✓ Sent:` and the choice until ocnus no longer lists the question.
  Each question has its own state, so one being sent holds no other.
  The questions are read again as soon as an answer has ended.
- **The question ocnus's watch asks about a card a canceled card holds** (see [The chain](../../README.md#the-chain)) shows as Asking, at `start`, with the watch's two options as rows.
  It has no agent: a click on one has `task answer` record it as your answer, which ends the card's wait, and shows `✓ Sent:` once that is recorded.
  What it says, such as removing the relation in Linear and starting the card, is yours to do.
  Its Something else has no agent to open: give your own words with `ocnus task answer <space> <card> <question> <answer>` instead.
- **When ocnus refuses the answer or cannot deliver it,** the question shows what `task answer` said, with its buttons or rows back under it, and nothing reads as sent, so a question that still waits can be answered again.
  That is so for a question answered already in the tab, one whose agent is not running, a pull request GitHub will not merge as it stands, and each of the other refusals under [Hand-offs](../../README.md#hand-offs), and for a command that cannot start or has not ended after 2 minutes.
- **It keeps up on its own** while Herdr's window is visible.
  It looks every second, and reads the questions again every 4 seconds, at once when Herdr's tabs in the space open, close, are renamed or report another status, and once an answer has ended.
  So a question shows within 5 seconds of ocnus listing it, and goes within 5 seconds of ocnus no longer listing it, however it was answered: by a click, in the agent's tab or by a merge on GitHub, which ocnus records within a minute.
  Showing another space reads that space's questions at once.
  The spaces and the cards' titles are read when another space shows and every minute, on their own, so a slow Linear never holds the questions up.
  Nothing is read while the window is hidden, and it redraws only when what it shows has changed.
- **In place of the list, one line says why** there is none:

  | It says | When |
  |---|---|
  | `Nothing needs you.` | No question waits on you in the space. |
  | `This space is not an ocnus space.` | The Herdr space that is showing is not one of ocnus's spaces. |
  | `This ocnus cannot list the questions. Run: ocnus update` | The `ocnus` it runs is from before `task asks`. |
  | What `task asks` or `space ls` said, such as that `sqlite3` is not installed | Either one failed, or could not run. |

- **It works nothing out itself.**
  The space comes from `space ls --json`, the questions from `task asks <space> --json`, the titles from `task ls <space> --json`, and what an answer does from `task answer`, so Needs you and the commands always agree.
  It runs the `ocnus` on your `PATH`, or the copy it is linked from when Herdr cannot start that, as the other panels do.
