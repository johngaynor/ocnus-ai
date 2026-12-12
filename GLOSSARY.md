# Glossary

The words ocnus's docs, skills, prompts and profiles use, and what each
one means. Use each in this sense only, so that a word names one thing and a
thing has one name. A name stays as it is wherever it appears: a command such
as `task build`, a skill such as `sdlc-review`, a profile such as `build`, a
hand-off value such as `next: review`, a variable such as `OCNUS_HARNESS`,
and a button or a heading.

## Software factory

ocnus as a whole: the CLI, the Herdr mods and layouts it links in, the
skills, the prompts and the profiles. It takes a Linear card from a title to a
merged pull request. Not a collection of agent skills: the skills are one part
of it.

## Orchestrator

The `ocnus` CLI, the part of the software factory that runs the rest. It
makes the tabs, starts an agent in each, records how each step ended, and
moves the card in Linear.

## Forge

The code host the repos are on, where ocnus opens each card's pull requests and its watch sees them merge: GitHub, or GitLab, on gitlab.com or a GitLab of your own.
`ocnus forge` chooses it for the whole install, never both at once, and it is GitHub until chosen otherwise.
**A pull request** on GitLab is a merge request, GitLab's word for it, which is what ocnus prints there, naming one by its repo's full path and number, as `acme/sub/api!12`.
The docs, the skills and the prompts say pull request for either.

## Space

A group of repos that belong together, with a `SPACE.md` saying what each
repo is for.
Its folder is in `~/.config/ocnus/spaces`.
It opens in Herdr as one
space, the word Herdr uses for it too, and each of its cards' tabs is there.
The `ocnus space` commands make, open and list them, and the first argument of every `task` command names one, but for `task ls`, `task log` and `task asks`, where `--all` can stand in its place for every space at once.
Project means only a Linear project.

## Dashboard

A Herdr space of its own where ocnus's panels show every space at once, each space's part under its name.
Its folder is `~/.config/ocnus/dashboard`, beside the spaces folder, so it is no space, and no `task` command names it.
`ocnus dashboard` shows it, and so does the Dashboard button above the Ocnus spaces panel's heading.
It has Brainstorm chats of its own, which `ocnus brainstorm --dashboard` names in a space's place.
It has Orchestrate chats of its own too, which `ocnus orchestrate --dashboard` names in a space's place.
It has Admin chats of its own too, which `ocnus admin --dashboard` names in a space's place.

## Step

One of the stages a card goes through: define, plan, breakdown, start, refresh, build, review, pr and merged, in this order, with research before define for a researched card.
Each step but start
and merged is the skill of its name, such as `sdlc-define`. Start is the
`ocnus task start` command, which the write-up agent runs once the card is
approved, and the chain for a card that was held. A held card that a
canceled card blocks has two more start rows: the question ocnus's watch
asks the human about it, `start` `needs-human`, and the human's answer,
`start` `answered`, which `task answer` records. Merged is where a card
ends: it is only ever named as the next step.
A researched card, one started with `task new --research`, one with the `research` label of the `Flow` group, or one still typed `research`, asks a question first, which its research step answers on the card, before it lists the things worth doing that it found.
Its research step names define next once the human has approved some of those things, which the card is written up from, or names merged next once the human approves none of them, which moves the card to Done in Linear, and `task log` shows that end as closed, since nothing merged.
No step names research next: the human chooses the research step before the card's run starts.
Define, plan and breakdown name merged next the same way when the human says the card is done before it is built, as when other cards have built what it asks, and `task log` shows that end as closed too.
When the human says at one of those steps, or at research, to cancel the card instead, the end says so in its `closed:` line, and the card moves to Canceled in Linear, never to Done.
A quick card, one started with `task new --quick` or one with the `quick` label of the `Flow` group, goes through quick in the place of define, plan and breakdown, then start and the steps after it.
Its quick step writes a short Specification and Plan and names start next once the human approves the card, or names define next when the card gets the full write-up instead.
Define never names quick next: the human chooses the quick path before the card's run starts, so a card started with neither `--quick` nor the label is defined in full.
A quick card's build step names define next when the change outgrows the card's short Plan and the human has the card written up in full: its task is thrown away, and the card goes through define, plan and breakdown in a new write-up session, whose approval starts a new task.

A hand-off names its step on its `step:` line, as in `step: define`.

## Phase

The steps one agent runs. There are two:

- **The write-up phase**: define, plan and breakdown, run by the agent
  `task new` starts. It ends when the card is approved: by the human, or,
  with the breakdown approval off, by the setting, on a card breakdown has
  no doubt about.
  It also ends when the human closes the card as done, or cancels it, at define, plan or breakdown, which ends the card there.
  For a researched card, it starts with the research step, run by the write-up agent, and goes on with define, plan and breakdown in the same session once the human has chosen which of the things it found to do.
  For a quick card, it is the quick step, run by the write-up agent, and it ends when the human approves the card, which no setting does, unless the card gets the full write-up, which goes on with define, plan and breakdown in the same session.
- **The build phase**: refresh, build, review and pr, run by the agent
  `task build` starts. It ends when the pull requests have merged.

Start and merged are in no phase.

## Build step and build phase

Build is never a noun on its own. **The build step** is the one the
`sdlc-build` skill runs: it makes the change the Plan describes and commits it.
**The build phase** is the refresh step, the build step, the review step and
the pr step together.
A **merge build** is something else: the npm prerelease published under the tag `next` for each push to `main` whose test suite passed.

## Refresh step

**The refresh step** is the first step of the build phase, the one the
`sdlc-refresh` skill runs, before the build step: it checks the card's Plan
against what has merged into its repos' default branches since the Plan was
written, first what the cards that blocked it changed.
For a stacked slice, it checks the Plan against the slice below's branch instead.
It rewrites the Plan
on the card when only the Plan is out of date, and asks the human when a
Done when item would have to change. It changes no code. Refresh is never a
noun on its own: refreshing Herdr, which `ocnus update` does, a new brief,
which `task brief --refresh` makes, and a panel's refresh button are other
things.

## Review step, the Review and a GitHub review

Review is never a noun on its own either:

- **The review step** is the one the `sdlc-review` skill runs: it checks the
  build step's work against the card's Done when.
- **The Review**, with a capital R, is the section the review step writes on
  the card.
- **A GitHub review** is a review of a pull request on GitHub, by a person or
  a bot.

What the `ocnus-reviewer` subagent finds is called by its name: what the
reviewer found.

**The defect pass** is the part of the review step that the `ocnus-defects` subagent runs, each round, with none of the build session's context: it reads the round's change against the codebase and reports each defect it finds.
**A finding**, in lower case, is one defect it reports, graded Critical, Important or Minor, which the Review lists under **Findings:**.
A Critical or Important finding sends the work back to the build step, as a Done when item not met does, and a Minor one sends nothing back.
The Findings, with a capital F, are something else: a part of the Research section the research step writes on a researched card.

**The risk tier** is high, normal or low: how much care a change calls for, which the review step sets each round from the files the change touches, never from the card.
It is high when a file matches a path the repo's `REVIEW.md` lists as sensitive, low when every file is documentation, and normal otherwise.
A high-tier change gets a second defect pass on its sensitive files alone, and its pull request asks the human to read their diff in full.

**A miss** is a card whose merged work turned out to need a fix or a revert: a bug the review step let through.
The human records it with `ocnus task miss`, with the card that fixed it or the commit that reverted it, and the file and line of the bug.
`task report` gives each merged card's misses, as the guardrail beside the time the review step saves.

## Chain

What starts a card once the cards that block it are done, so that the human
does not come back to start it. ocnus's watch on the merges runs it: at a
merge, for the cards the merged card was blocking, and at the catch-up. It
starts only a **ready** card: one in a not-started status such as Todo, in a
team of a space, with a Specification and a Plan, whose blockers, and those
of the card it was sliced from, are all done. The `"chain"` setting turns it
off, `ocnus chain` says which it is, and the settings button calls it
Start blocked cards.
In a team with a map, which is a team that maps a move with `ocnus linear moves`, a card's status does not tell whether it is approved, so a ready card there is one whose approval ocnus has recorded, or that of the card it was sliced from, and whose start it has not, wherever the team's map has put it.
A card of such a team that blocks another is done once it is closed, or once ocnus has recorded its merge, wherever the team's map has put it at the merge, such as Ready to Deploy; a card that was sliced has its merge recorded once the merge of its last open slice is.

**The catch-up** is the same check for every card of a space's teams that
waits, whatever freed it: `ocnus task ready <space>`, which the watch runs
for every space each half hour. A **held** card is one `task start` made
nothing for, because a card that blocks it is not done yet.
So a blocker of a team with a map whose merge ocnus has recorded holds no card, though its map has left it open.
`ocnus task ls --json` marks held, by the same blockers, any card that has not started, in Triage, Backlog or Todo, so that the card list shows a card not approved yet as held too, and gives it no Start button.

At a merge, the watch tells the human about each card the merge freed in
part that it did not start, with a comment on the card in Linear. A card
held by a card not done yet is told that it starts once that card is done.
A card held by a canceled card can never start by itself, since a canceled
card is never done, so the comment asks the human what to do, and the watch
records the same question as the card's hand-off, so that the card shows as
waiting on the human until it starts or the human answers. Nothing removes
a relation. The catch-up comments on nothing and asks nothing.

## Slice

One of the sub-issues a card was cut into at breakdown, each small enough for one pull request and working end to end.
**The slices it needs** are the other slices of its card whose work it builds on, all before it, which its `Needs:` line in the Breakdown names by their numbers, and which `ocnus linear slices` records as the cards that block it.
**An independent slice** needs no other slice of its card, so its `Needs:` line says `none, independent`, and no slice blocks it.

## Stack

Slices of one card built one on another, each started before the slice under it has merged.
**The slice below** a slice is the slice it needs that itself needs every other slice it needs, as `ocnus linear slices` has each slice blocked by the slices it needs, so that its branch holds all their work; a slice with no such slice has none, and waits for them all to merge.
With **stacking** on, the `"stack"` setting, the slice below stops holding a slice once its review step has handed off with `next: pr`, and ocnus's watch starts the slice then, so the chain and the catch-up count it as ready once every other card that blocks it is done.
A slice the slice below needs, which the slice needs too, holds it no more either once it has passed its review step, since the slice below's branch holds its work.
A **stacked slice** is one that started so: in each repo, its task's branch was cut from the branch of the nearest slice down that has commits of its own there, and its pull request goes into that branch, which moves into the default branch once the one below has merged.
That slice is the slice below where the slice below has changed the repo, and else one further down, since a slice opens no pull request in a repo it did not change, so GitHub never gets its branch there.
In a repo no slice below has changed, the slice starts from the default branch, until a slice below changes that repo and ocnus stacks it on the nearest such slice's branch, unless its pull request has merged by then.
Where the repo lets GitHub stack pull requests, ocnus's watch puts that pull request in a **stack on GitHub** with the slice below's, and GitHub moves it into the default branch; elsewhere ocnus's watch moves it.
On GitLab, which makes no stacks of merge requests that ocnus can link, ocnus's watch moves each stacked slice's merge request.
A stack on GitHub is one line of pull requests, so of two slices on one slice below, only one is in its stack, and ocnus's watch moves the other.
The **bottom slice** of a stack on GitHub is the slice whose pull request there goes into the default branch: it is not stacked, but its branch is brought up to date with the default branch by a rebase, as a stack on GitHub merges only while each branch in it sits on the newest commit of the one below.
Its **base**, in each repo, is the branch its branch sits on, which `ocnus task stack` names with the slice whose branch it is: the branch of the slice below or of one further down, or the default branch once the slice has moved there.
`ocnus task restack` brings a stacked slice, or the bottom slice of a stack on GitHub, up to date by a rebase onto its base, and pushes it with lease, the only push ocnus ever forces.
A stacked slice's pr step may come before the slice below has opened its pull request: it then pushes nothing and **waits** for it, as a `waiting` hand-off, which is no question to the human, and ocnus's watch resumes the slice once that pull request is open, or the slice below has merged, so that the step runs from the top.
A slice below that has failed, or has no task on this machine, may never open its pull request, so the slice records no wait on it, and ocnus's watch resumes a slice that waits on one to ask the human what to do.
`ocnus task restack --onto-default` **rebuilds** a stacked slice on its default branch, without the work of the slice below it, once that slice's pull request was closed without merging and the human answered rebuild: a slice rebuilt so is stacked no more, and its pull request goes into the default branch, in no stack on GitHub.
It rebuilds only each repo that sits on a slice whose pull request was closed, and a repo on a slice whose pull request is open keeps that slice's work, so the slice stays stacked there.
`ocnus stack` says whether stacking is on, and the settings button calls it Stack slices.
A card under another parent never stacks, with stacking on or off.
A stack is handed over to another machine as one: `ocnus task handover` of any slice of it hands over every slice that has not ended, and `ocnus task pickup` of any slice picks them all up there.

## Running

Said of a card, not of an agent: a tab ocnus opened for the card is open,
and the phase that tab is for is still going on. That is its write-up tab
until the card is approved and its agent's turn there has ended, then its
task's tab, from when `task start` records the start until the card's pull
requests have merged. So a held card whose write-up tab is still open is not
running once its agent's turn there has ended, and neither is a merged card
whose tab has not closed yet, nor a card whose tab was closed with its step
under way. A running card's agent
may still be stuck, as when it has exited in a tab that is open.
The card list's Agents view lists the running cards, and the parked ones, and `task log <space> --json` says which they are.
A parked card is not running, though its tab may still hold its own shell.
A researched card's tab is its write-up tab, from its research step to its approval.
A card the human closes as done during its write-up is not running once that end is recorded, though its write-up tab is still open until its agent's turn ends.

## Parked

Said of a card, not of an agent: it waits on the human with no agent running, and ocnus can bring its agent back.
Its latest hand-off is a `needs-human` question of its agent's, its tab is closed or holds only its own shell, and the Claude Code session of the phase it is in can be continued, as `ocnus task resume` continues one.
A card is parked at every such question: once its agent records a `needs-human` hand-off, `task handoff` starts `ocnus task close` for that session when it can be continued, which ends it with `/exit` once the turn that asked has ended and closes its tab, so that no agent waits in a tab on the human.
Until that close has ended the card is not parked yet, and the close leaves the session as it is when the card no longer waits on that question by then, as when the human answered in the tab.
A stacked slice whose pr step waits for the pull request of the slice below to open, as a `pr` `waiting` hand-off, is parked the same way, though it asks the human nothing: ocnus's watch resumes it once that pull request is open, or the slice below has merged, or with its question when that one was closed without merging, or when the slice below has failed or has no task on this machine.
An answer given with `ocnus task answer`, or with an option in Needs you, resumes a parked card with that answer, and ocnus's watch on the merges resumes one with its message when a pull request of the card is closed without merging or comes into conflict, so that its agent carries on as if the answer or the message had been typed in its tab.
`task asks` marks a parked card's question `parked: an answer resumes it`, where it marks the question of any other card whose agent is not running `agent not running`.
In Herdr, `Brief me & open →` in Needs you, and a click on the card's row in the card list, resume a parked card with no message and then open its agent, so that the human answers it in their own words.
`task log` shows a parked card as waiting on the human, gives it `parked: true` in its JSON, and the card list keeps its row in Agents with the word of its question, Asking, Approve? or Merge?, not as stuck for having no agent running.
Its pull requests show as stuck all the same, as any card's with no agent running do, while one is closed, in conflict or has a check that failed, until ocnus's watch has resumed it, and while nothing can watch them.

## Handover, pickup and holder

Moving a card from the machine it is on to another, so that its work goes on there.
`ocnus task handover` hands a card over: it puts the session of the card's agent away, and releases the card in the ocnus attachment on the card in Linear, which carries the card's whole hand-off log.
`ocnus task pickup` picks it up on another machine: it holds the card there in the same attachment, adds the log to that machine's hand-offs, and opens the card's tab with a fresh agent, which carries on from the card's latest hand-off.
The holder is the machine the attachment names, by the name `ocnus install` gives each machine: the one that holds the card, or the one that released it last.
Every hand-off on a machine with a name and a Linear key writes the attachment too, held by that machine, with the card's whole log, and in the build phase first pushes the card's commits that origin lacks to `refs/ocnus/wip/<branch>`, so that a card has its holder from its first hand-off on.
The card's label from the `Machine` label group in Linear names the machine that holds it, so that Linear's board and list show it: it goes on with each write that holds the card, and comes off at a handover and when the card's run ends.
Taking a card is a pickup with `--take`, of a card whose holder never released it, as one on a machine that is lost: it goes on from what the holder's last hand-off left in Linear and on origin.
A machine a card was taken from records the card as handed over once it sees the new holder in Linear, and leaves it alone from then on, with its task left as it was.
A machine named in the attachment took the card from this one only when the attachment says the card came from here, or its log holds a hand-off this machine recorded: any other holder is left alone with nothing recorded, and a holder whose run of the card has ended holds it for no machine.
A machine that approved a card and never started it no longer holds it once another machine has started it: the machine that started it holds it from its first write to Linear after the start, and the machine that approved it sees the card taken from it.
A machine that has handed a card over keeps a row of the card's own, its handover, and leaves the card alone from then on, until it picks the card up again.
A card is handed over in its write-up phase, a researched card among them, whose research task is thrown away on the machine that hands it over and made again, from the default branches, on the one that picks it up.
A card is handed over in its build phase too, while its pull requests wait on their merge as well: the commits origin lacks go to origin under `refs/ocnus/wip/<branch>`, never under the branch's own name, its task is thrown away on the machine that hands it over, and the one that picks it up makes its task again on its branch from those commits, on top of the branch the pr step pushed where there is one.
A card waiting on its merge is watched by the machine that holds it alone: only that machine's watch wakes its agent for a pull request in conflict or closed without merging, records its merge and finishes its task.

## Brief

The short catch-up the `brief` skill gives in a Claude Code session, in no
more than five lines and three parts: the original task, what has happened so
far, and what the agent is working on right now. The human gets one by saying
"brief" or `/brief`, and every `needs-human` stop opens with one, with the
question as what is happening now. `ocnus task brief <space> <card>` gets
the human the brief of a card's agent from outside its tab: `claude` gives
it in a copy of the agent's session that is never saved, so the agent is
left alone and its conversation gains no message. That brief is the agent's
too, as it would give it in its tab, and ocnus keeps the last one of each
card until the card's next hand-off. A brief is never a hand-off and never
an answer to a question, and it never stops a run. The `brief` skill is not
a step, so it is the one skill not named `sdlc-…`.

## Opened agent

One card's agent shown in the right column of the `vibe` layout, in place of Needs you, while Herdr's shared value `ocnus.open` names the card: the card list's click on a running card sets it, and so do Brief me & open on a question and Something else on the question ocnus's watch asks.
It has a header with where the card stands, a
brief of the card's agent, Conversation, which is the agent's own terminal,
live, and the card's Trace. It is a view of the `needs-you` mod, not a mod of
its own, and an agent, not a card, is what is opened: the card names which
one.
While a question of the card waits and its agent is not running, Conversation is the question alone, in place of the terminal.

## Trace

A card's latest run on one timeline, step by step, as `task log <space> <card> --json` gives it in `trace`, and as the opened agent draws it, a row for each of the nine steps, from research to pr.
Its time is laid out in stretches, and each step
has its passes:

- **A pass** is one time the card was in a step: its hand-offs of that step
  in a row, as `host report --card` and `task events` count a step. A step
  the card went through more than once, as the build step is when the review
  step sends the card back to it, has a pass for each time. `start` has a
  pass with no time, but for the wait on the human when ocnus's watch asks
  about a card it could not start, and `new` is no step, so it has none.
- **A stretch** is the time of one hand-off of a pass, of one kind: `work`,
  the agent's own time, `wait`, the time from a question to the human's
  answer, or `both`, a time `task log` says includes waiting on the human.
  The one still going on runs to now. Stretches lie end to end, so a time the
  log does not count, as between the approval and `task start`, takes no
  room on the timeline.

A Trace is not the Review, nor the trace of an error or a program: it is only
this timeline.

## Question

Something an agent, or ocnus's watch, waits on the human for, which
`ocnus task asks` lists and `ocnus task answer` answers. A question has an id, a text, options,
and one of four kinds:

- **An approval**: `sdlc-breakdown` asking the human to approve the card, or `sdlc-quick` asking them to approve a quick card, which no setting approves.
- **A merge**: `sdlc-pr` waiting for the human to merge the card's pull
  requests.
- **A choice**: any other question an agent asks with a `needs-human`
  hand-off, with a list of options of its own. The question the watch asks
  about a card a canceled card holds is a choice too. No agent takes its
  answer, since the card has no task yet: `task answer` records it, and
  what it says is the human's to do.
- **A permission prompt**: Claude Code asking to allow a tool before it runs
  it, in the tab of an agent ocnus started. Its kind is written
  `permission`.

The first three are a card's latest hand-off, for as long as that is
`needs-human`.
A stacked slice's wait for the pull request below to open, a `waiting` hand-off, is no question: `task asks` does not list it, Needs you does not show it, and `task answer` refuses an answer to it, since ocnus's watch, not the human, ends it.
What an agent asks in its tab alone is not one of the four,
and `task asks` does not list it: a question it asks mid-step with Claude
Code's own list of options, a plan to approve, or a sign-in. `task log`
says that such an agent is waiting in its tab.

**The Question**, with a capital Q, is something else: the first part of the Research section the research step writes on a researched card, saying what the card asks and what would count as an answer.
The section goes on with the Findings, which open with the answer, the Material, which the Findings rest on, and Worth doing, a numbered list of the things worth doing that the step found.
The research step's own question, which of those things the card should do, or whether to look further, is a choice, and so is the one it asks when Worth doing lists nothing, whether the Findings answer the card so that it can be closed.

## Phase profile and dev profile

A profile is a Claude Code agent definition: a file that gives a session its
tools. There are two kinds:

- **The phase profiles**, `write-up` and `build`, in `agents/`. `claude` starts
  with `ocnus-write-up` for the write-up phase and with `ocnus-build`
  for the build phase.
  A researched card's research step runs on `ocnus-write-up` too, since it is a step of the write-up phase.
- **The dev profiles**, `reviewer` and `verifier`, in `.claude/profiles/`. They
  are the `ocnus-reviewer` and `ocnus-verifier` subagents, for work on
  ocnus itself.

`agents/` also holds `ocnus-defects`, the subagent the review step starts for its defect pass.
It is no phase profile, since no phase starts with it, and `ocnus profile set` does not name it.

`ocnus profile set` gives each of the four it names, `write-up`, `build`, `reviewer` and `verifier`, the model and effort it runs on.

## Agent

The worker in a tab: a harness that ocnus starts there with a first
message, and, when the harness is `claude`, a phase profile. The agent runs
one phase of a card. Not the program it runs in, which is the harness.
A launchd agent, macOS's name for a program launchd runs for the user, is not one either: the one `ocnus install` writes only wakes ocnus's watch on the merges, the one `ocnus web login on` writes only starts the web page at login, and the docs always call each a launchd agent.
Nor is the Brainstorm chat, which has no card and no first message.

## Brainstorm chat

A Claude chat of a space's own, or of the Dashboard's, outside the card flow, where the human thinks out loud, asks about the code and has ideas made into cards.
It is the harness, run in herdr-core in the space's folder and in a tab of the space named as the chat is, with no first message, told by `prompts/brainstorm.md` what it is.
Each space has one or more, each its own conversation, named `brainstorm: new` until it has been written to, then `brainstorm:` and what it is about: `ocnus brainstorm` finds them, or starts one when none is running, and the `vibe` layout shows them under the card list, as a row of tabs.
It is neither an agent nor a
task: it runs no phase, records no hand-off, and makes a card only when the
human asks for one, with `ocnus linear new`.
A space's chat starts a card only when the human tells it to, with `ocnus task new`, and never by itself, and a Dashboard chat starts none.
A card a chat starts opens in its space without Herdr showing it, so that Herdr keeps showing the chat.
Either chat changes a card's type, title or description only when the human asks, and only a card they name that is not in flight, one started and not yet done or canceled, whose changes are the Orchestrate chat's, with `ocnus linear type` and `ocnus linear edit`, which keeps a written-up card's sections as they are.
Either chat comments on a card and relates it to other cards only when the human asks, with `ocnus linear comment` and `ocnus linear relate`, and searches every card, done ones too, with `ocnus linear search`, to find whether one exists already.
Neither closes, resumes or restarts a card's session, nor answers an agent: the Orchestrate chat beside it does.
The Dashboard's chats are no space's: `ocnus brainstorm --dashboard` finds or starts them, in the Dashboard's folder and in a tab of its Herdr space, and the `vibe` layout shows them while the Dashboard shows.
Each knows every space's repos and teams, and asks which space a card belongs to before it makes one.

## Orchestrate chat

A Claude chat of a space's own, or of the Dashboard's, beside its Brainstorm chats, which tells the human what is stuck in the space and why: each card that waits on the human, has failed, has no agent running or has a pull request in conflict, read from `ocnus task log` and `ocnus task asks`.
It is a second kind of the chats `ocnus brainstorm` runs, which `ocnus orchestrate` finds or starts, and the `vibe` layout shows in the same place, under a pill of its own beside the Brainstorm pill.
Each space has one or more, named `orchestrate: new` until it has been written to, then `orchestrate:` and what it is about, and told by `prompts/orchestrate.md` what it is.
It makes and changes cards as a Brainstorm chat does, only when the human asks, and changes cards in flight too, which a Brainstorm chat leaves to it.
It starts a card, closes, resumes or restarts its session, and answers its agent only when the human tells it to, or says yes to what it offers to unblock a stuck card, with the command the human would run themselves, and asks the human in the chat first, every time, before it merges a card's pull requests or throws a task away.
The Dashboard has Orchestrate chats of its own, which are no space's: `ocnus orchestrate --dashboard` finds or starts them, each told by `prompts/orchestrate-dashboard.md` what it is, and each says what is stuck in every space, read from `ocnus task log --all` and `ocnus task asks --all`, naming each card's space.
Like a Brainstorm chat it is neither an agent nor a task.
It is not the orchestrator, which is the `ocnus` CLI: the chat reads what the orchestrator records, and runs its commands only as the human tells it to, or on a yes to what it offered, as the human would.

## Admin chat

A Claude chat of a space's own, or of the Dashboard's, beside its Brainstorm and Orchestrate chats, for the work that does not fit the card flow, such as fixing ocnus itself, setting a machine up and one-off changes.
It is a third kind of the chats `ocnus brainstorm` runs, which `ocnus admin` finds or starts, and the `vibe` layout shows in the same place, under a pill of its own.
Each space has one or more, named `admin: new` until it has been written to, then `admin:` and what it is about, and told by `prompts/admin.md` what it is.
It has every tool and no permission prompts: it edits files, commits in the space's repos, pushes a branch, opens a pull request and runs any command, the `ocnus task` session commands included.
It asks the human in the chat first, every time, before it merges a pull request, throws a task away, deletes files, pushes to a repo's default branch or force-pushes, and does it only on a yes to that question.
The Dashboard has Admin chats of its own, which are no space's: `ocnus admin --dashboard` finds or starts them, each told by `prompts/admin-dashboard.md` what it is, and each may work in every space's repos.
Like a Brainstorm chat it is neither an agent nor a task, and it records no hand-off.

## Harness

The program an agent runs in: `claude` unless `OCNUS_HARNESS` names
another command.

## herdr-core

The agent's host: the part of Herdr that runs each tab's terminal, and so the
harness in it.

## Host

The machine ocnus runs on, whose CPU, memory and disk `ocnus host`
records while agents are open. Alone, host means this machine. The agent's
host is herdr-core, and is always called herdr-core.

## Time on the host

An agent's time while its tools run on the host: its commands, its test
runs and every other tool it calls, from the mark of a tool's start to the
mark of its end. It is one of the three parts `host report` splits a step's
time into, with the wait on the model and the rest, such as waiting on the
human.

## Wait on the model

An agent's time from a prompt, or from the end of its tools, to the model's
next tool call or its stop: the model working out what to do next. It is
one of the three parts `host report` splits a step's time into, with the
time on the host and the rest.

## Test run

One run of a repo's tests, whole suite or part, such as `npm test` or `npm test -- task-start`.
The ones an agent starts through `ocnus tests run`
go in the host's readings, named by their card and repo. A test run is not
a test case, one of the cases a run runs, and not an entry in the
`test-runs` pool, through which the runs of ocnus's own tests share the
processors.

## Event

One thing a card's agent did, as `ocnus task events` lists it under the
step it did it in, from the transcript Claude Code keeps of the agent's
session: its time, its kind and one line of text, never a file's contents
or a diff. Its kind is one of six:

- **edit**: the agent edited files, with Claude Code's `Edit` or `Write`.
  Edits made one after another are one event, which names each file once.
- **test run**: the agent ran a test run through `ocnus tests run`, with
  how many cases passed and how many failed when they can be read.
- **commit**: the agent made a commit, with its short hash and its subject.
- **command**: any other command the agent ran, with what it was for.
- **question**: what the agent asked the human in a `needs-human`
  hand-off.
- **answer**: what the human said to the agent in its tab.

A step whose agent's session ocnus did not record, or whose transcript
Claude Code no longer keeps, is not recorded: it has no events, which is
not the same as a step in which the agent did nothing.

## Cost at API prices and spend

What a card's agents cost, as Claude Code reports it for each session,
which `task log` gives for each step and for the card. It is always worked
out at API prices. An agent that ran on the Claude subscription paid no
such money: its cost is what the work would cost at API prices, written
with `≈`, as `≈$1.09 at API prices`. An agent that ran on an Anthropic API
key, with billing on `api`, spent it: its cost is spend, as `$1.09 spent on
the API key`. Which one a cost is goes by the account the agent ran on, not
by what `ocnus billing` says when the figures are read. Spend alone is what
`ocnus usage` adds up for today and this week.

## Cache share

How much of the tokens that went into the model was read from the prompt
cache: the cache read tokens over the input, cache read and cache write
tokens together, from 0 to 1. `task log` gives it beside each step's tokens,
as `378k in (88% from cache)`. The rest of what went in was new input, or
written to the cache.
