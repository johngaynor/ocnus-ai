# Tasks: the Orchestrate chat

Each space has one or more Orchestrate chats beside its Brainstorm chats: Claude chats of its own, each its own conversation, outside the card flow, which tell you what is stuck in the space and why, and make and change cards when you ask.
On the `vibe` layout they are in the chat place, under the card list, under the `Orchestrate` pill, beside the `Brainstorm` pill of the space's Brainstorm chats (see [Tasks: the Brainstorm chat](the-brainstorm-chat.md)).
A click on a pill shows that kind's row of tabs, at the chat of that kind that showed last, and you type to the chat that shows and read its answers there.

```sh
ocnus orchestrate <space> [--new | --close <chat> | --show <chat>] [--json]
```

- **It is a second kind of the chats `ocnus brainstorm` runs.**
  `ocnus orchestrate` is `ocnus brainstorm` for the space's Orchestrate chats: it finds them in herdr-core, or starts one there when none is running, and with `--new`, `--close <chat>` and `--show <chat>` starts another, ends one for good, or records which one shows, as [Tasks: the Brainstorm chat](the-brainstorm-chat.md) says of a Brainstorm chat.
  So everything that page says of a space's chats holds for its Orchestrate chats too, with `orchestrate` where it says `brainstorm`, but for what this page says.
  Each lists only its own kind's chats, and refuses one of the other kind with `--close` and `--show`.
  Its answer has `"kind":"orchestrate"`, as `{"space":"demo","kind":"orchestrate","picked":"orchestrate","showing":"ch…","chats":[{"id":"ch…","terminal":"t9","name":"orchestrate: new"}]}`, and `picked` is the kind whose pill is picked, the same in both commands' answers.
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
  It runs on your own model and effort, and follows the billing setting, as a Brainstorm chat does.
- **It says what is stuck when you ask.**
  It reads the space as it is now, every time, with `ocnus task log <space>` and `ocnus task asks <space>`, and asks GitHub with `gh pr view <link> --json state,mergeable` whether each open pull request a merge question lists is in conflict (see [Tasks: `task log`](task-log.md) and [Tasks: `task asks`](task-asks.md)).
  Then it names each card that waits on you, has failed, has no agent running or whose agent is stuck, or has a pull request in conflict, with its ID and why, the most urgent first, and says when nothing is stuck.
  It tells you what each card needs from you, but answers no agent's question itself, and starts, closes, restarts and resumes no session: you answer in Needs you or in the card's tab, and Start and Close are in the card list.
- **It makes and changes cards as a Brainstorm chat does.**
  It makes a card only when you ask for one, with `ocnus linear new <space>`, and changes a card's type, title or description only when you ask, and only a card you name, with `ocnus linear type <card> <type>` and `ocnus linear edit <card>`, which keeps the card's sections as they are.
  When a command fails, it tells you what it said, and tries no other way.
- **It starts no card.**
  It never runs `ocnus task new`: when you ask it to start a card, it tells you that the Brainstorm chat beside it starts one, as does Start in the card list.
- **It changes nothing in the space's repos.**
  It reads their code as much as helps, and never edits, commits, branches or pushes: they are the copies every task's worktree is made from.
- **It is no task and no agent**, as a Brainstorm chat is: it has no card, records no hand-off and runs no `sdlc-` skill, and its terminal has neither `ocnus.space` nor `ocnus.card`.
- **The Dashboard has none yet.**
  While the Dashboard shows, the chat place has the Dashboard's Brainstorm chats alone, under its title, `Brainstorm`, with no pills, and `ocnus orchestrate --dashboard` says that the Dashboard has no Orchestrate chat yet, and starts nothing.
- **A worktree's copy of ocnus refuses `orchestrate`**, with each of its options, as it refuses `brainstorm`, since it starts a chat and records the chats it finds.
