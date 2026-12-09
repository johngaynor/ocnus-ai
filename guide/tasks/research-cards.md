# Tasks: research before the write-up

A card can be researched before it is written up: the research step answers the question the card asks, such as how something works or which way to go, then asks you which of the things it found to do, and the same session writes the card up from your choice.
Start it so with `--research`, or give the card the `research` label of the `Flow` group in Linear, by hand, or with `ocnus linear new <space> --flow research` as the card is made.
`--research` puts that label on a card that has no label in the `Flow` group.
ocnus makes no labels, so the team or the workspace needs a `research` label in its `Flow` label group first, the group the `quick` label is in (see [Tasks: quick cards](quick-cards.md)).

```sh
ocnus task new <space> <card> --research
```

- **`task new` starts the card's write-up at the research step**, for `--research`, for a card with the `research` label of the `Flow` group, or for a card Linear says is still typed `research` (see [Tasks: `task new`](task-new.md#the-checks)).
  Start in the Cards panel runs a plain `task new`, so it researches a card with the label, or one still typed `research`.
  Once the card's write-up has gone past where its label starts it, the label is set aside until the approval's `task start`, as the `quick` label is: once its research step has handed it on to define, or once the quick path has been taken for it.
  So is a `research` type the card still has, and the `quick` label of a card started with `--research`.
  Then a plain `task new` writes the card up in full, with no research task, and only `--research` takes the research step again.
  A research round that has not handed on yet, as a second one the breakdown approval sent the card back to, is taken again by the label, and goes on from the Research section it wrote.
- **A researched card keeps its research task until its approval**, and `task new` starts no second agent for it while the task is there, as when its tab was closed during define.
  A plain `task new`, `--quick` and `--research` each refuse the card before anything is made, saying where the task is, since a new start would leave the task in the way of `task start`.
  Go on in the card's tab, or bring its session back with `ocnus task resume <space> <card>`, which reopens its tab with its research task and its place in the write-up (see [Tasks: `task resume`](task-resume.md)).
  It is the write-up agent, in the tab named after the card, in the space's folder, as for any write-up.
  `claude` starts with the write-up phase profile, `ocnus-write-up`, [../agents/ocnus-write-up.md](../../agents/ocnus-write-up.md), on the `write-up` profile's model and effort (see [Setting up a machine: the profiles](../setting-up/profiles.md)).
  Its first message is [prompts/task-research.md](../../prompts/task-research.md), which names the `sdlc-research` skill, then `sdlc-define`, `sdlc-plan` and `sdlc-breakdown`, in that order.
  Its log starts with `new  done, then research`, and its summary says what decided it: `--research`, the card's `Flow` label, or the card's type.
  The session is a write-up session from the research step to the approval, so `task resume`, `task restart`, `task handover` and `task close` treat it as one, with its tab in the space's folder.
- **`--research` puts the `research` label on a card that has no `Flow` label**, as `--quick` puts the `quick` label on, so that the card shows in Linear the path it took.
  It writes the label with the saved key, once the card's research task is made and before the tab is opened, and the new row's summary says so, with `Put the research label of the Flow group on the card.` at its end.
  When it cannot write the label, as with no key saved, a key that can only read, or no `research` label in a `Flow` group, a note says why, the new row's flags say so too, and the card starts at the research step anyway.
  A card that has a `Flow` label keeps it, and no agent ever sets or changes the label.
- **`--research` and `--quick` are not taken together**, since the research step comes before the full write-up, whose place the quick path takes.
  `task new` refuses the two before it asks Linear anything, and changes nothing.
  A flag wins over the `Flow` label that asks for the other path: `--quick` takes the quick path on a card with the `research` label, or still typed `research`, whose step gives the card a type of its own, and `--research` takes the research step on a card with the `quick` label.
  A card typed `research` that has the `quick` label of the `Flow` group is refused without either option, since the type and the label ask for different paths: run it with `--research` or with `--quick`.
  Once the card's quick step has run, its label is set aside, as for any card (see [Tasks: quick cards](quick-cards.md)).
- **The research step runs code in a research task**, which `task new` makes before it opens the tab, as `task start` makes a task (see [Tasks: targets and branches](targets-and-branches.md#targets-and-worktrees)): a folder in the space's `tasks/` folder, `tasks/<card>-<short name>`, holding a worktree of each of the space's repos, from its default branch after a fetch.
  Each worktree is detached there, on no branch, so no branch is made, here or on the remote, and each repo's own checkout is left as it was.
  With several repos, the space's doc is linked in the task's folder.
  The tab does not start there: the agent runs code in the task by its path, in a subshell, as in `( cd tasks/<task>/<repo> && npm test )`, so the task can be thrown away under a live session.
  A card has one task, so while a researched card has one, where its research step works or which was left, `task new` refuses the card before it makes anything, and says where the task is.
  When no tab can be opened for it, the task is removed at once.
- **It reads, searches and runs code, and changes nothing but the card and its research task.**
  The write-up profile has `Bash`, `Read`, `WebSearch` and `WebFetch`, and no `Edit` or `Write`.
  The agent reads the space's repos and the web, and runs code, such as tests that fail, only in the research task's worktrees, installing what it needs there the way each repo's docs say, never in a repo's own checkout.
  It commits and pushes nothing, opens no pull request, and makes no card.
- **It writes one open section on the card, Research**, below its description, which is left as it was, and above the Specification that define writes.
  `### Question` says what the card asks and what would count as an answer.
  `### Findings` opens with the answer, or says that none was found and what was tried.
  `### Material` is what the Findings rest on: the files read, the commands run and what they printed, and the pages found.
  `### Worth doing` is a numbered list of the things worth doing from what it found, each with a title, what to do and why.
- **It asks you once**, as `needs-human`, which of the things the card should do: `all of them`, `some of them, by number`, `none of them`, or `look further`, which `task asks` lists as a choice and `task answer` types into its tab.
  It asks whether the breakdown approval is on or off, since only you can say whether the Findings answer your question.
  To choose some of them, answer in your own words with their numbers, such as `1 and 3`.
  When Worth doing lists nothing, it asks instead whether to `close it` or `look further`.
  Each round of looking further writes the whole section again in its place, with `--replace`, and asks again.
- **The things you approve are what the card is written up from.**
  The agent ends the Research section with `### Approved`, the things you approved, each as Worth doing says it, then `### Turned down`, the others, and records `research` `done` with `define` next.
  `task handoff` takes that block only right after your answer, recorded as `research answered`.
  The same session goes straight on to define, which writes the Specification from the Approved list alone, names a thing turned down in Out of scope when a reader would expect it, and sets the card's type, `feat`, `fix` or `chore`, in place of a `research` type the card still has.
  Plan reads the whole Research section and plans the Approved list alone, and breakdown and the approval are as for any card (see [Tasks: the approval](approving.md)).
  No step hands a card on to research, so a card is researched only when `task new` starts it so.
- **At the approval, you can send the card back to research**, with `change research`, which only a researched card's approval offers.
  It is for when the Specification, the Plan or the Breakdown shows that the research missed something, or that you chose the wrong things to do.
  The same session runs the research step again: it looks into what your answer asks, writes the Research section again in its place, with `--replace`, and asks you again which things to do.
  The research task is still there for it, since it is thrown away only at the approval.
  Once you have chosen, define and plan rewrite their sections in place from the new Approved list, without asking, and breakdown asks you to approve the card again.
  When you approve none of the things then, the card ends at research, as below.
  Your answer sends the card back, not a step's `next`, so `task handoff` takes the research step's hand-offs again only for a card `task new` started at research.
  A card that was not researched offers no way back, since research is chosen before a card's run starts.
- **The card ends at research when you approve none of the things, or close it, or tell the agent to cancel it.**
  The agent records `research` `done` with `merged` next, and `closed: done`, or `closed: canceled` for a cancel.
  Recording it moves the card to its team's first completed status (Done), as a merge does, or for a cancel to its team's first canceled status, never to Done (see [Hand-offs: cards closed before they are built](../../herdr/guide/hand-offs/closed-cards.md)).
  Then it puts the session away as `task start` puts a write-up session away: `task close`, started detached in herdr-core, ends the agent once its turn does, throws the research task away and closes the tab (see [Tasks: `task close`](task-close.md)).
  Nothing merged, so `task log` shows that end as `research  done, then closed`, the card as closed, and its `word` as `Closed`, and `ocnus usage` does not count the card among the week's merged ones.
  A card you close or cancel at define, plan or breakdown ends the same way, with its research task thrown away.
  A hand-off for the card after that is refused, since there is nothing more to record.
- **The research task is thrown away at the approval**, as `task handoff` records `breakdown` `done` with `start` next, before the agent runs `task start`.
  `task start` makes the card's task under the same name, on its branch, so the research task has to be gone first.
  `task handoff` prints its block alone on stdout, and what it threw away on stderr.
  When it cannot throw the task away, it says why, and records the approval all the same.
  `task start` then stops at the research task, says that it was left and how to remove it, and makes nothing.
- **Throwing the task away removes it whole**, though the agent's runs left changed, untracked or ignored files in it.
  Each worktree goes with `git worktree remove --force`, then the task's folder, with the links and whatever else the runs left there.
  The worktrees are on no branch, so there is no branch to delete.
  Each worktree is checked first, and nothing is thrown away when one is not as `task new` made it: on a branch, which may hold work, locked, or one git cannot read.
  Then the command says why, and the task stays for you to look at.
  `task close` throws away only the research task of a researched card that has been closed, once no agent runs in the card's tab, before it closes the tab, or at once when no tab of the card's is open.
  A researched card that has not been closed keeps its research task until the approval, and the task of a card of any other type is never thrown away here.
- **To throw a research task away yourself**, as one left behind, so that `task new` or `task start` can go on: in each repo run `git worktree remove --force <space folder>/tasks/<task>/<repo>`, then delete the task's folder.
- **`research` is a label of the `Flow` group, not a type.**
  `ocnus linear type` takes `feat`, `fix` and `chore`, and refuses `research`, saying how to put the label on instead.
  A card still typed `research` in Linear, from before, still starts at the research step, and has no branch: `task start` refuses it, whether Linear's type or `--type research` says so, and says to set a type of its own, which define does for a researched card.
  The card list and the Step counts section have `research` as the first of their nine steps, so a researched card at its research step lights the first step box and is on the `research` row of the counts.
- **`task new` needs Linear to tell a card with the `research` label, or typed `research`.**
  With no key saved, or with Linear out of reach, it cannot read the label or the type, and starts the card at define; start it with `--research` to research it anyway.
