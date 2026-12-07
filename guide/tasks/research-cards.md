# Tasks: research cards

A research card is one typed `research` in Linear: it asks a question instead of asking for a change, such as how something works or which way to go.
Set its type in Linear, or with `ocnus linear type <card> research`.
ocnus makes no labels, so the team or the workspace needs a `research` label in its Type group first (see [Tasks: the skills and Linear](the-skills-and-linear.md)).

```sh
ocnus task new <space> <card>
```

- **`task new` starts a research agent for it**, in the tab named after the card, in the write-up agent's place, once Linear has said the card's type (see [Tasks: `task new`](task-new.md#the-checks)).
  Start in the Cards panel runs the same command.
  `claude` starts with the research phase profile, `ocnus-research`, [../agents/ocnus-research.md](../../agents/ocnus-research.md), on the `research` profile's model and effort (see [Setting up a machine: the profiles](../setting-up/profiles.md)), and its first message is [prompts/task-research.md](../../prompts/task-research.md), which names the `sdlc-research` skill alone.
- **It works in a task of its own**, which `task new` makes before it opens the tab, as `task start` makes one (see [Tasks: targets and branches](targets-and-branches.md#targets-and-worktrees)): a folder in the space's `tasks/` folder, `tasks/<card>-<short name>`, holding a worktree of each of the space's repos, from its default branch after a fetch.
  Each worktree is detached there, on no branch, so no branch is made, here or on the remote, and each repo's own checkout is left as it was.
  The tab starts in the worktree when the space has one repo, where Claude Code may ask once to trust the repo, and otherwise in the task's folder, where the space's doc is linked.
  A card has one task, so while a research card has one, where its agent works or was left, `task new` refuses the card before it makes anything, and says where the task is.
  When no tab can be opened for it, the task is removed at once.
- **It reads, searches and runs code, and changes nothing but the card, its task and the cards you approve.**
  The profile has `Bash`, `Read`, `WebSearch` and `WebFetch`, and no `Edit` or `Write`.
  The agent reads the space's repos and the web, and runs code, such as tests that fail, only in the task's worktrees, installing what it needs there the way each repo's docs say, never in a repo's own checkout.
  It commits and pushes nothing, opens no pull request, changes nothing in Linear but the card's three sections, makes no card but those you approve, and makes no Linear project but the one that groups them with the card.
- **It writes three sections on the card**, below its description, which is left as it was.
  The Question says what the card asks and what would count as an answer.
  The Findings open with the answer, or say that none was found and what was tried, and are left open, since you read them to choose the cards to make.
  They end with the cards the agent proposes to build from what it found, under `### Proposed cards`, numbered, each with a title, what to change and why, or with `No cards proposed` and why.
  The Notes, folded away, are the material the Findings rest on.
- **It asks you once**, as `needs-human`, which of the cards to make, with the options `make all of them`, `make some of them, by number` and `make none of them`, or whether to `look further`, which `task asks` lists as a choice and `task answer` types into its tab.
  To make some of them, answer in your own words with their numbers, such as `make 1 and 3`.
  When the Findings propose no card, it asks instead whether to `close it` or `look further`.
  Each round of looking further puts the sections it changed in their places, with `--replace`, and asks again.
- **It makes the cards you approve**, and no others, each with `ocnus linear new <space> --team <the card's team> --related <card>`, in the Backlog of the card's team, related to the card.
  `linear new --related` reads the card first, so that it makes nothing when Linear does not have it, then makes the new card and records the relation, reading each back.
  `linear read` shows each card related to a card on a `Related:` line, so a session that starts again on the card never makes one twice.
  Then the agent writes the Findings again, naming each card made by its ID, and each one you did not approve as not made.
  A card made but not related is never made again: the agent relates the two with the Linear tools, or names both in its hand-off's `flags`, for you to relate in Linear.
  Each card made waits in Backlog for the normal write-up, which `task new` starts: the agent writes none up and starts none.
- **It groups the cards in a Linear project when you approve three or more.**
  Once every card you approve is made, when you approved three or more in one answer, or when the card is in a Linear project already, the agent runs `ocnus linear project <card> <each card made>`, without asking you anything more.
  It puts the card and each card made in one Linear project, which shows how far the follow-up work has got.
  When the card is in a Linear project already, as when the step runs again on it, the cards go into that one, and no second one is made.
  Otherwise the Linear project is made in the card's team, named after the card's title without `Research: ` and with its first letter in capitals, and its description, `Follow-up cards of research card <card>, grouped by ocnus.`, marks it as ocnus's.
  With one or two cards approved, and the card in no Linear project, none is made, and the cards are related to the card alone.
  The cards are made and related before `linear project` runs, so when the Linear project cannot be made they stay made and related, and the agent's hand-off says in `flags` that it is missing.
  The Findings name the Linear project, with its link.
- **The card ends once the cards you approve are made, or when you approve none, or when you tell the agent to cancel it.**
  For a cancel the agent makes no card.
  The agent records `research` `done` with `merged` next, the one next step a research hand-off that is `done` takes.
  Recording it moves the card to its team's first completed status (Done), as a merge does, or for a cancel, whose block carries `closed: canceled`, to its team's first canceled status, never to Done (see [Hand-offs: cards closed before they are built](../../herdr/guide/hand-offs/closed-cards.md)).
  Then it puts the research session away as `task start` puts a write-up session away: `task close`, started detached in herdr-core, ends the agent once its turn does, throws the card's task away and closes its tab (see [Tasks: `task close`](task-close.md)).
  Nothing merged, so `task log` shows that end as `research  done, then closed`, the card as closed, and its `word` as `Closed`, and `ocnus usage` does not count the card among the week's merged ones.
  A hand-off for the card after that is refused, since there is nothing more to record.
- **`task close` throws the task away whole**, once no agent runs in the card's tab, before it closes the tab, or at once when no tab of the card's is open.
  It removes each worktree with `git worktree remove --force`, though the agent's runs left changed, untracked or ignored files in it, then the task's folder, with the links and whatever else the runs left there.
  The worktrees are on no branch, so there is no branch to delete.
  It checks each worktree first, and throws nothing away when one is not as `task new` made it: on a branch, which may hold work, locked, or one git cannot read.
  Then it says why, still closes the tab, and exits non-zero, and the task stays for you to look at.
  It throws away only the task of a card whose latest hand-off is `research` `done`, so a research card that has not ended keeps its task, and so does a card of any other type.
- **To throw a research card's task away yourself**, as one its agent left when it stopped before you closed the card, so that `task new` can start the card again: in each repo run `git worktree remove --force <space folder>/tasks/<task>/<repo>`, then delete the task's folder and close the card's tab.
- **It has no branch.**
  `task start` refuses a research card, whether Linear's type or `--type research` says so, and says to start it with `task new`.
  The card list and the Step counts section keep their eight steps, so a research card lights no step box and is on no row of the counts.
- **`task new` needs Linear to tell a research card.**
  With no key saved, or with Linear out of reach, it cannot read the type, and starts the write-up agent, whose `sdlc-define` stops on a card typed `research` with `failed`, saying to start it again with `task new` once Linear can be asked.
