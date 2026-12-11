# Seeing a space's cards

```sh
ocnus task ls <space> [--json]
```

- **It lists the open cards of the space's Linear teams**, under their statuses, in the order Linear shows the statuses.
  Open means not done, not cancelled and not a duplicate, so a card In Progress or In Review is listed.
  Each card is its ID and its title, and under each status the card changed last comes first.
  A status with no cards is listed with a count of 0.
- **It asks Linear itself, with no agent running.**
  That needs two things, each set once:

  | Set once | With | What it is |
  |---|---|---|
  | Your Linear API key | `ocnus linear key` | Make the key in Linear, under Settings, Account, Security & access, Personal API keys. |
  | The space's teams | `ocnus space team <space> <team>...` | A team's key is what its cards' IDs start with: `ABC` for `ABC-122`. |

  - Your Linear API key: Read permission is enough to list cards and to read one with `ocnus linear read`; the card skills' writes need Write too (see [Tasks: the skills and Linear](../../guide/tasks/the-skills-and-linear.md)), and so do the card's moves (see [Tasks: `task start`](../../guide/tasks/task-start.md#moving-the-card)).
    The command asks for it without showing it, checks it with Linear, and saves it.
    It also checks whether the key can change cards, as `ocnus status` does: a key that cannot is still saved, and a note after it says so, and that a key with Write permission fixes it.
    A note says too when that could not be checked.
  - The space's teams: A space can name several teams, and several spaces can name the same team.
    With no team given, the command prints the ones that are set.

- **The key is one of ocnus's variables, `LINEAR_API_KEY`.**
  `linear key` writes it as a line of ocnus's env file, `~/.config/ocnus/.env`, which only you can read.
  A key you export in your shell works too, and wins over the file.
  See [ocnus's variables](ocnuss-variables.md).
- **The key is never shown.**
  It is handed to `curl` on its stdin, never as an argument, and no message prints it.
  To take it off the machine, delete its line from the env file.
- **`ocnus status` checks the key** each time it runs, by asking Linear whose it is.
  It says when the key works, when none is saved, when Linear rejects it, and when it could not be checked.
  For a key that works, it also checks whether the key can change cards, with a change that changes nothing.
  A rejected key and a key that cannot change cards make it exit non-zero.
  See [Setting up a machine: checking a machine](../../guide/setting-up/install.md#checking-a-machine).
- **When it cannot list, it says which thing is wrong:** no key saved, a key Linear rejects, Linear out of reach, something between this machine and Linear answering for it (a proxy's or a firewall's page), a space with no team, a `teams` file it cannot read, a line of that file that is not a team key, or a team key Linear does not have.
- **The `teams` file can be edited by hand.**
  Keys may be in lower case, a `#` starts a comment, and blank lines and white space are skipped.
  A line that is still not a team key is named in the message.
- **A list it cannot fetch whole is not printed.**
  If Linear says it has more cards but not where they start, the command fails rather than list part of them.
  A card that comes on two pages is listed once, and a card in a status Linear did not name up front is listed under that status.
- **In the plain list, control characters in titles become spaces**, so a title cannot start what looks like another card or send escape sequences to your terminal.
  `--json` keeps the text as Linear gave it.
- **Your `~/.curlrc` is not read**, so a line there such as `--fail` cannot change what ocnus reads back.
  A proxy set in the environment, such as `HTTPS_PROXY`, is still used.
- **`--json` prints the list as one line for programs**: the space, under the key `space`, its teams, this machine's name, under the key `machine`, or `null` on a machine with none, and each status with its `name`, its `type` (`triage`, `backlog`, `unstarted` or `started`) and its `cards`.
  Each card has an `id`, a `title` and a `url`, and then where it stands, which the plain list does not show:

  | Key | What it is |
  |---|---|
  | `parent` | The card it is a sub-issue of, as `{"id", "title", "subIssues", "done"}`, or `null` for a card with none. |
  | `place` | Where the card comes among its parent's sub-issues, from 1, in the order they were made. |
  | `children` | The card's own sub-issues, as `{"subIssues", "done"}`, or `null` for a card with none. |
  | `blockedBy` | The cards that block it, each with its `id`, its `title` and its `status`, which is the `name` and the `type` of the status it is in: `[{"id", "title", "status": {"name", "type"}}]`, the form `linear read --json` gives them in. |
  | `waits` | `true` when the card waits to start: it is approved, and has not started. |
  | `held` | `true` when the card has not started, and a card that blocks it, or that blocks its parent, is not done. |
  | `waitsOn` | For a card that is held, the blockers that are not done, its own and then its parent's, each once, in the form of `blockedBy`. |
  | `blockersCut` | `true` when the card may have blockers that were not read, so that `blockedBy` and `waitsOn` may not be all of them and `held` goes by the ones that were read. |
  | `holder` | The machine that holds the card in Linear, or has released it there, as `{"machine", "released", "at", "step"}`, or `null` for a card no machine holds. |
  | `stack` | Where the card stands in a stack of slices, as `{"below", "inGitHubStack", "changeComing", "canMerge"}`, or `null` for a card in none. |

  - `parent`: The parent is named whatever its status and its team: one that is done or canceled, or in a team the space does not list, is not in the list itself, and is still named here.
    `subIssues` is how many sub-issues the parent has, and `done` is how many of them are done.
    Every sub-issue counts towards `subIssues`, whatever its status and its team, a canceled one too.
    Only one in a completed status counts towards `done`, which is where a card is once its pull requests have merged.
  - `place`: That is the order `ocnus linear read` lists a card's sub-issues in, so the place agrees with the `slice N of M` a brief gives.
    It is `null` for a card with no parent, and for one that Linear's answer about the sub-issues no longer has, as when its parent changed while the list was read.
    With the parent's counts, a card can be shown as `place`/`subIssues`, and its parent as `done`/`subIssues` merged.
  - `children`: `subIssues` is how many sub-issues the card has, and `done` is how many of them are done, counted as for a parent.
    It is there whether a listed card names the card as its parent or not, so that an open card whose sub-issues have all merged, which no open card names, can be told from a card with none, as the card list's Machines does with `5/5 merged`.
    Its sub-issues start the card, as `waits` and `held` say, only when a listed card names it as its parent: a card whose sub-issues are all done, with none of them open, waits and is held by its own status, as a card with none does.
  - `blockedBy`: A blocker is listed done or not, and whatever team it is in.
    A card that is only related to it is not a blocker.
    A card nothing blocks has an empty list.
  - `waits`: In a team that maps no move, that is a card in a not-started status, such as Todo, which is where your approval puts it.
    In a team that maps a move, the status does not tell, so it goes by what ocnus recorded in the space, on this machine: your approval of the card, or of its parent, is recorded, and the card's start is not, whatever status the team's map has put it in (see [Setting up a machine: team moves](../../guide/setting-up/team-moves.md)).
    A sliced card of such a team waits no more once one of its sub-issues has started or is done.
  - `held`: A card has not started while it waits to start, and while it is in Triage, Backlog or Todo, or another status of type `triage`, `backlog` or `unstarted`, whether it is approved or not.
    In a team that maps a move, a card whose start ocnus has recorded has started, whatever status the team's map has put it in.
    A sliced card that does not wait to start has started once one of its sub-issues has started or is done.
    A card that has started, such as one In Progress or In Review, is never held, whatever blocks it.
    A blocker that is canceled holds a card, and one that is done does not, as when `task start` holds a card (see [Tasks: `task start`](../../guide/tasks/task-start.md#holding-a-blocked-card)).
  - `waitsOn`: Empty for a card that is not held.
  - `blockersCut`: That is so when Linear has more than 20 relations from other cards to the card, or to the parent of a card that has not started, or when Linear's answer left the card or that parent out.
  - `holder`: It comes from the ocnus attachment on the card in Linear, which each hand-off on a machine with a name and a Linear key writes, as does a handover (see [Tasks: `task handover` and `task pickup`](../../guide/tasks/task-handover.md)), and only its title, subtitle and time are read, never the hand-off log it carries.
    `machine` is the machine's name, `released` is `true` once that machine has released the card and `false` while it holds it, `at` is when it last wrote the attachment, and `step` is the step of the card's newest hand-off there.
    A card whose `machine` is not the list's `machine` is another machine's, which `task pickup` picks up, with `--take` for one it has not released.
    It is `null` for a card with no attachment, for one whose attachment is not as ocnus writes it, and for one whose run has ended, as once its work has merged, which no machine holds.
  - `stack`: It comes from what this machine has recorded of its stacks (see [Tasks: stacking slices](../../guide/tasks/stacking-slices.md)), with no question to Linear or GitHub.
    A card is in a stack once it has started on the slice below's branch, and so is the slice below it, until its merge is recorded.
    `below` is the slice the card is built on, and `null` for the slice at the bottom of a stack, or once the slice below has merged.
    `inGitHubStack` is `true` while its pull request is in a stack on GitHub, `false` once GitHub would not stack it, and `null` while neither is known, as before it has a pull request.
    `changeComing` is `true` while a change pushed to the branch of a slice a repo of the card sits on, that slice's merge, or the first change of a slice below in a repo the card started on the default branch, has not reached the card's branch yet, which ocnus's watch brings there once the card's agent is not at work.
    That slice is the slice below or one further down: in each repo, the card sits on the nearest slice down that changed it.
    `canMerge` is `true` for the one pull request of a stack that can be merged now: the lowest that is open, as ocnus's watch last saw it, once its card waits on its merge and it goes into the default branch.
    A card with no pull request yet, as when its pr step asks you something before its first push, has none that can be.
    A pull request closed without merging is not one, nor is any above it until it is rebuilt.

  To say this, `--json` asks Linear up to two more questions after the list, each only when the list has something to ask about.
  The first is for the sub-issues of every parent the cards name, and of every card that has sub-issues, which the list's question tells by asking for each card's first one, all in one question.
  It is read page by page to the last sub-issue, so a place or a count never stops short.
  The second is for the blockers of the cards that another card is related to, and of the parents of the cards that have not started, 50 cards at a time.
  When either fails, or cannot be read to its end, the command fails rather than print a list without it.
  When it fails it prints nothing on stdout.
- **Two teams' cards share a group when their statuses have the same name and the same type**, such as a Backlog of type `backlog` in each.
  A status only one team has is a group of its own, and so is one whose name another team gives to a status of another type.
- **It needs `curl` and `jq`**, and says which is missing.
