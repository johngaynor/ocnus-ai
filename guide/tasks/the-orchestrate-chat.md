# Tasks: the Orchestrate chat

Each space has one or more Orchestrate chats beside its Brainstorm chats: Claude chats of its own, each its own conversation, outside the card flow, which tell you what is stuck in the space and why, make and change cards when you ask, start a card, close, resume or restart its session and answer its agent when you tell them to or say yes to what they offer, and hand a card over to your other machine, or list what it could take, when you ask.
On the `vibe` layout they are in the chat place, under the card list, under the `Orchestrate` pill, beside the `Brainstorm` pill of the space's Brainstorm chats and the `Admin` pill of its Admin chats (see [Tasks: the Brainstorm chat](the-brainstorm-chat.md) and [Tasks: the Admin chat](the-admin-chat.md)).
A click on a pill shows that kind's row of tabs, at the chat of that kind that showed last, and you type to the chat that shows and read its answers there.
The Dashboard has Orchestrate chats of its own, which are no space's: each tells you what is stuck in every space, makes a card in the space you say, and does the rest for a card of any space (see [The Dashboard's Orchestrate chats](#the-dashboards-orchestrate-chats)).

```sh
ocnus orchestrate <space> [--new | --close <chat> | --show <chat>] [--json]
ocnus orchestrate --dashboard [--new | --close <chat> | --show <chat>] [--json]
```

- **It is a second kind of the chats `ocnus brainstorm` runs.**
  `ocnus orchestrate` is `ocnus brainstorm` for the space's Orchestrate chats: it finds them in herdr-core, or starts one there when none is running, and with `--new`, `--close <chat>` and `--show <chat>` starts another, ends one for good, or records which one shows, as [Tasks: the Brainstorm chat](the-brainstorm-chat.md) says of a Brainstorm chat.
  So everything that page says of a space's chats holds for its Orchestrate chats too, with `orchestrate` where it says `brainstorm`, but for what this page says.
  Each lists only its own kind's chats, and refuses one of another kind with `--close` and `--show`.
  Its answer has `"kind":"orchestrate"`, as `{"space":"demo","kind":"orchestrate","picked":"orchestrate","showing":"ch…","chats":[{"id":"ch…","terminal":"t9","name":"orchestrate: new"}]}`, and `picked` is the kind whose pill is picked, the same in every kind's answer.
- **It starts by itself.**
  The `brainstorm` mod runs `ocnus orchestrate <space> --json` for the space that is showing, after `ocnus brainstorm <space> --json`, each time it asks for the chats, so an Orchestrate chat starts the first time the space shows, beside its Brainstorm chat, with no command or click, and again within seconds once the last one has ended.
  A chat that starts by itself picks no pill, so the pill picked stays as it was.
- **Its names and labels.**
  Each chat is named `orchestrate: new` until you have written to it, then `orchestrate:` and what it is about, in its tab in the row, in Herdr's tab bar and on Herdr mobile.
  Its terminal is named `orchestrate-<space>` in herdr-core for chat 1 and `orchestrate-<space>-<n>` for chat n after it, so `hc attach orchestrate-<space>` shows it in a terminal too.
  Its numbers are its kind's own, so a space's first Orchestrate chat is chat 1 beside its Brainstorm chat 1.
  Its terminal has the labels a Brainstorm chat's has, `ocnus.brainstorm=<space>` and `ocnus.brainstorm.chat=<ID>`, so everything that leaves the Brainstorm chats out of the agents and the recorder leaves it out too, and `ocnus.brainstorm.kind=orchestrate`, which tells the kinds apart.
  The label `ocnus.tab=orchestrate: new` has the `names` mod name a new chat's tab `orchestrate: new`.
- **It comes back as it was.**
  `ocnus orchestrate` keeps its chats in the record `ocnus brainstorm` keeps, each with its kind, so the pill picked and the chat that showed are the same after Herdr is opened again, after a switch to another layout and back, and after a restart of the machine.
  After a restart, each chat that ran starts again with `--resume=` and the Claude session it ran, so its conversation carries on.
- **What it is told.**
  It starts with no first message, and with `prompts/orchestrate.md` added to its system prompt (`--append-system-prompt=`), with the space's name, its repos and their paths, and its teams filled in.
  It may read each of the space's repos that is on this machine (`--add-dir=`), and has none of Claude Code's tools that change files (`--disallowedTools=Edit,Write,NotebookEdit`).
  Unlike a Brainstorm chat, it may run `ocnus task close`, `ocnus task resume`, `ocnus task restart`, `ocnus task answer` and `ocnus task shells`.
  It may run `ocnus task handover` too, when you ask it to hand a card over, as below.
  It starts with none of `CLAUDE_CODE_AGENT`, `OCNUS_CARD` and `OCNUS_SPACE` in its environment, however it was started, since `task answer` answers nothing from an agent ocnus started, which those name.
  It runs on your own model and effort, and follows the billing setting, as a Brainstorm chat does.
- **It says what is stuck when you ask, and offers what would unblock it.**
  It reads the space as it is now, every time, with `ocnus task log <space>` and `ocnus task asks <space>`, and asks GitHub with `ocnus pr view <link> --json` whether each open pull request a merge question lists is in conflict (see [Tasks: `task log`](task-log.md), [Tasks: `task asks`](task-asks.md) and [Tasks: `ocnus pr`](pr-commands.md)).
  Then it names each card that waits on you, has failed, has no agent running or whose agent is stuck, or has a pull request in conflict, with its ID and why, the most urgent first, and says when nothing is stuck.
  It tells you what each card needs from you.
  For each card it names, it says too what it would do to unblock it, with the command it would run, and asks you whether to do it, so that you need not name the action yourself.
  It offers to resume a parked card with `ocnus task resume <space> <card>`, to answer a waiting agent with `ocnus task answer <space> <card> <question> <answer>` and the answer it names, the agent's own first option unless what it has read says another fits better, to restart a session that is out of date or stopped without handing off with `ocnus task restart <space> <card>`, or to put a session away with `ocnus task close <space> <card> --detach`.
  For a card whose agent is still working 10 minutes after it asked, it first runs `ocnus task shells <space> <card>`, which lists the Bash shells the agent has running and says whether its turn has ended, and when that lists one while the turn has ended, or while that is not known, it says that a leftover background shell holds the card, with the shell's command, and offers to end it with `ocnus task shells <space> <card> --end <pid>` (see [Tasks: `task shells`](task-shells.md)).
  When none of these would clear what holds a card, it says so, and what the card needs from you.
  A plain yes runs every offer of the message it answers, and a yes that names cards, such as `yes to ABC-122`, runs only theirs, each with the command below, and it tells you what each command printed.
  Anything else runs nothing.
  It never offers `merge` or `allow from now on`, or to throw a card's task away, among other offers, since each is hard to take back.
  It asks `allow from now on` in a message that asks nothing else, naming the card and the rules it would allow from now on, from the prompt's `from now on:` line, as it asks before a merge or a thrown-away task, below.
- **It makes and changes cards as a Brainstorm chat does, and changes cards in flight too.**
  It makes a card only when you ask for one, with `ocnus linear new <space>`, and changes a card's type, title or description only when you ask, and only a card you name, with `ocnus linear type <card> <type>` and `ocnus linear edit <card>`, which keeps the card's sections as they are.
  Changes to a card in flight, one that has been started and is not yet done or canceled, are its own: the Brainstorm chat makes none, and sends you here for them (see [Tasks: the Brainstorm chat](the-brainstorm-chat.md)).
  It comments on a card and relates it to other cards only when you ask, and only a card you name, with `ocnus linear comment <card>` and `ocnus linear relate <card> <other>...`, and never puts a comment in a card's description (see [Tasks: cards from the command line](cards-from-the-command-line.md)).
  It searches every card of the space, done ones too, with `ocnus linear search <space> <word>...`, when you ask, and may search before it makes a card, to tell you of one that may be the same.
  When a command fails, it tells you what it said, and tries no other way.
- **It starts a card, closes, resumes or restarts its session, and answers its agent, when you tell it to or say yes to what it offers.**
  It does so only then, never by itself, and with the command a click of yours runs, or for a restart the one the card list names, so that the card goes on as it would then.
  It starts a card with `ocnus task new <space> <card>`, as Start in the card list does, with `--quick` only when you ask for the quick path (see [Tasks: `task new`](task-new.md)).
  It closes a card's session with `ocnus task close <space> <card> --detach`, as Close in the card list does, which puts the session away once its agent's turn has ended and parks a card that waits on you (see [Tasks: `task close`](task-close.md)).
  It resumes a parked card with `ocnus task resume <space> <card>` (see [Tasks: `task resume`](task-resume.md)).
  It restarts a card's session fresh with `ocnus task restart <space> <card>`, the command the card list names for a card whose agent is out of date, which waits for the agent's turn to end, however long that takes, but for an agent that looks hung, whose turn it ends with Esc, then starts a fresh session in the card's tab, on the profile its phase has now, that carries the card on from its latest hand-off (see [Tasks: `task restart`](task-restart.md)).
  Since that wait can be long, it runs the command in the background, so that the chat is not held while it waits, tells you it waits for the agent's turn, and tells you what it printed once it has ended.
  It answers a waiting agent with `ocnus task answer <space> <card> <question> <answer>`, the question's id read from `ocnus task asks <space>` there and then, and the answer one of its options or your own words (see [Tasks: `task answer`](task-answer.md)).
  It ends a shell a card's agent left running with `ocnus task shells <space> <card> --end <pid>`, the pid read from `ocnus task shells <space> <card>` there and then, which ends that shell and what runs under it, and no other process, and never ends a process another way.
  Once it has ended, the card goes on as for any agent whose turn has ended: a card that waits on you is parked, and its merge is recorded once its pull requests have merged.
  It tells you what the command printed, and when one fails, what it said, and tries no other way.
- **It asks you first before what can't be undone.**
  Before `ocnus task answer` with `merge`, which merges the card's open pull requests, and before `ocnus task close` with `--task`, which throws away the card's task with the work in it, it asks you in the chat, every time, even when you have just told it to, naming the card and what it merges or throws away.
  It runs the command only once you say yes, and nothing when you say anything else.
  When it offers either, as for a card whose agent asks whether to merge, it asks in a message that asks nothing else, naming the card and the pull requests it merges or the task it throws away, and a yes to another question, or to a message of several offers, is not a yes to it.
  The rule is its prompt's, as the rest of what it may do is, since a rule of Claude Code's on `ocnus task answer` would ask before every answer, not only a merge.
- **It hands a card over to your other machine when you ask.**
  It does so only when you ask, and only a card you name, never by itself, and offers no handover you have not asked for.
  A hand-off is the record a card's agent makes as each step ends, and a handover moves the card to another machine, so when you say "hand off" or "hand over" a card and it is not plain which you mean, it asks you once, and does nothing until you answer.
  It checks the card first with `ocnus task handover <space> <card> --check --json`, read there and then, which changes nothing, and tells you whether the card can go and why not, naming each file that is not committed, staged or untracked (see [Checking a card before a handover](task-handover.md#checking-a-card-before-a-handover)).
  When the card cannot go, it runs nothing more, and says why.
  When only its agent stands in the way, it says what the agent must do first: end its turn, stop a test run that `ocnus tests ls --json` shows for the card, and commit what is not committed.
  Then it asks you, in a message that asks nothing else, whether to tell the agent so and hand the card over once it has, and tells the agent nothing and hands nothing over unless you say yes.
  After a yes, it runs `ocnus task handover <space> <card> --tell-agent` in the background, which sends the agent a fixed message that the card is moving to another machine and that this is not a step's hand-off, so that the agent records none, then hands the card over once the agent's turn has ended with its work committed (see [Telling the agent first](task-handover.md#telling-the-agent-first)).
  An agent that does not commit leaves the card on this machine, and the chat tells you what the handover printed.
  When the card can go, it says what the agent on the other machine will still owe, such as the step in `next`, the same question again, the rest of a step or a test run that `ocnus tests ls --json` shows for the card.
  Then it runs `ocnus task handover <space> <card>` in the background, since it waits for the agent's turn to end, reads the card's log back with `ocnus task log <space> <card>`, tells you the card is released, and gives you `ocnus task pickup <space> <card>` to run on the other machine, which it never runs itself (see [Tasks: `task handover` and `task pickup`](task-handover.md)).
  When the handover refuses the card or stops part way, it tells you what it printed, and tries no other way: no `hc send`, nothing typed into the card's tab, and no git.
- **It lists what else your other machine could take when you ask.**
  It checks every card of the space at once with `ocnus task handover <space> --check --json`, which changes nothing, and reads the space's open cards with `ocnus task ls <space> --json`, both read there and then (see [Listing what can be handed over](task-handover.md#listing-what-can-be-handed-over)).
  It gives you four lists, each card with its reason: the cards it can hand over now, those it could hand over once their agent commits or ends its turn, those that are refused, and the Backlog cards that can be started there, which no machine holds and nothing blocks.
  It hands nothing over until you name a card, and then hands it over as above, checking it again first.
- **It changes nothing in the space's repos.**
  It reads their code as much as helps, and never edits, commits, branches or pushes: they are the copies every task's worktree is made from.
  A handover you ask for is the one exception: it pushes the card's commits to `refs/ocnus/wip/<branch>` on origin, and removes the card's task, as `ocnus task handover` does.
- **It is no task and no agent**, as a Brainstorm chat is: it has no card, records no hand-off and runs no `sdlc-` skill, and its terminal has neither `ocnus.space` nor `ocnus.card`.
- **A worktree's copy of ocnus refuses `orchestrate`**, with each of its options and with `--dashboard`, as it refuses `brainstorm`, since it starts a chat and records the chats it finds.

## The Dashboard's Orchestrate chats

While the Dashboard shows on `vibe`, the chat place has the same three pills as in a space, `Brainstorm`, `Orchestrate` and `Admin`, over the Dashboard's own chats of each kind, which are no space's (see [The Dashboard](../../herdr/guide/the-dashboard.md)).
The header says `Dashboard` where it says a space's name, then `Claude · not in the card flow`, whichever pill is picked.
They work as a space's do: one starts by itself when none is running, a click on a pill or a tab shows its chat, `+` starts another, and × ends one for good.

- **The mod runs `ocnus orchestrate --dashboard`.**
  It runs `ocnus orchestrate --dashboard --json` after `ocnus brainstorm --dashboard --json`, where it runs both commands for a space, and `--new`, `--close <chat>` and `--show <chat>` after `--dashboard` as after a space.
  The answer has `"dashboard":true` in place of the space, as `{"dashboard":true,"kind":"orchestrate","picked":"orchestrate","showing":"ch…","chats":[{"id":"ch…","terminal":"t9","name":"orchestrate: new"}]}`, and `picked` is the Dashboard's own pill, apart from every space's.
- **They are kept apart**, as the Dashboard's Brainstorm chats are (see [The Dashboard's chats](the-brainstorm-chat.md#the-dashboards-chats)).
  `ocnus orchestrate` keeps them under the key `_dashboard`: in its record, with the kind `orchestrate`, in their labels `ocnus.brainstorm=_dashboard` and `ocnus.brainstorm.kind=orchestrate`, and in their names in herdr-core, `orchestrate-_dashboard` for chat 1 and `orchestrate-_dashboard-<n>` after it.
  So no space's command lists them, `ocnus orchestrate --dashboard` lists none of a space's chats and none of the Dashboard's Brainstorm chats, and `--close` and `--show` refuse a chat that is not one of them.
- **Each runs in a tab of the Dashboard's Herdr space**, in the Dashboard's folder, `~/.config/ocnus/dashboard`, as the Dashboard's Brainstorm chats do.
  Like a space's chats, they keep running while another space shows, and come back after a restart of the machine with their conversations.
- **What each is told.**
  It starts with `prompts/orchestrate-dashboard.md` added to its system prompt, with every space filled in, in the order `ocnus space ls` lists them: its name, its repos with their paths, and its Linear teams, as the Dashboard's Brainstorm chat is told them.
  It may read each repo of every space that is on this machine (`--add-dir=`), once, though two spaces share it, and has none of Claude Code's tools that change files (`--disallowedTools=Edit,Write,NotebookEdit`).
- **It says what is stuck in every space when you ask.**
  It reads every space as it is now, every time, with `ocnus task log --all` and `ocnus task asks --all`, whose lines each start with their space's name (see [Tasks: every space at once](every-space-at-once.md)), and asks GitHub about each open pull request a merge question lists, as a space's Orchestrate chat does.
  Then it names each card that is stuck, with its space, its ID and why, the most urgent first, whatever its space, and says when nothing is stuck in any space.
  It offers what would unblock each card it names, and acts on your yes, as a space's Orchestrate chat does, with the card's space in each command.
- **It makes and changes cards in the space they belong to.**
  It makes a card only when you ask for one, in the space you name, and asks you which space when you have not said, before it runs `ocnus linear new <space>`, as the Dashboard's Brainstorm chat does.
  It changes a card's type, title or description only when you ask, and only a card you name, with `ocnus linear type <card> <type>` and `ocnus linear edit <card>`, which need no space.
  It comments on a card and relates it to other cards only when you ask, with `ocnus linear comment <card>` and `ocnus linear relate <card> <other>...`, which need no space.
  It searches every space at once, with `ocnus linear search --all <word>...`, which names each card's space.
- **It starts a card, closes, resumes or restarts its session, and answers its agent, in the card's space**, as a space's Orchestrate chat does, when you tell it to or say yes to what it offers, and asks you first before a merge or a thrown-away task.
  Each command names the card's space: the one whose line names the card in `ocnus task log --all` or `ocnus task asks --all`, or for a card not started yet, the one whose Linear teams have the card's team, and it asks you when it can't tell.
  It starts a card with `ocnus task new <space> <card> --no-focus`, and resumes one with `ocnus task resume <space> <card> --no-focus`, so that the Dashboard keeps showing, as it does when the card list's Start starts a card there.
  It restarts one with `ocnus task restart <space> <card>`, which needs no `--no-focus`, since it starts the fresh session in the card's open tab and opens none.
  The Dashboard's Brainstorm chat starts, closes, resumes, restarts and answers nothing (see [The Dashboard's chats](the-brainstorm-chat.md#the-dashboards-chats)).
- **It hands a card of any space over to your other machine when you ask**, as a space's Orchestrate chat does, with the card's space in each command: `ocnus task handover <space> <card> --check --json` first, then `ocnus task handover <space> <card>` once the card can go, or `ocnus task handover <space> <card> --tell-agent` once you say yes to telling its agent, and `ocnus task pickup <space> <card>` for you to run on the other machine.
  It asks you which space when it can't tell.
- **It lists what else your other machine could take in every space when you ask**, as a space's Orchestrate chat does for its space, with `ocnus task handover --all --check --json` and `ocnus task ls --all --json`, naming each card's space, and a space it could not read, with why.
