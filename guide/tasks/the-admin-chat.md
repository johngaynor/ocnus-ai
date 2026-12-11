# Tasks: the Admin chat

Each space has one or more Admin chats beside its Brainstorm and Orchestrate chats: Claude chats of its own, each its own conversation, outside the card flow, which have every tool and no permission prompts.
They are for the work that does not fit a card, such as fixing ocnus itself, setting a machine or a space up, and one-off changes, which you would otherwise do by hand in a terminal of your own.
On the `vibe` layout they are in the chat place, under the card list, under the `Admin` pill, beside the `Brainstorm` and `Orchestrate` pills (see [Tasks: the Brainstorm chat](the-brainstorm-chat.md) and [Tasks: the Orchestrate chat](the-orchestrate-chat.md)).
A click on a pill shows that kind's row of tabs, at the chat of that kind that showed last, and you type to the chat that shows and read its answers there.
The Dashboard has Admin chats of its own, which are no space's and may work in every space's repos (see [The Dashboard's Admin chats](#the-dashboards-admin-chats)).

```sh
ocnus admin <space> [--new | --close <chat> | --show <chat>] [--json]
ocnus admin --dashboard [--new | --close <chat> | --show <chat>] [--json]
```

- **It is a third kind of the chats `ocnus brainstorm` runs.**
  `ocnus admin` is `ocnus brainstorm` for the space's Admin chats: it finds them in herdr-core, or starts one there when none is running, and with `--new`, `--close <chat>` and `--show <chat>` starts another, ends one for good, or records which one shows, as [Tasks: the Brainstorm chat](the-brainstorm-chat.md) says of a Brainstorm chat.
  So everything that page says of a space's chats holds for its Admin chats too, with `admin` where it says `brainstorm`, but for what this page says.
  Each kind lists only its own chats, and refuses one of another kind with `--close` and `--show`.
  Its answer has `"kind":"admin"`, as `{"space":"demo","kind":"admin","picked":"admin","showing":"ch…","chats":[{"id":"ch…","terminal":"t9","name":"admin: new"}]}`, and `picked` is the kind whose pill is picked, the same in every kind's answer.
- **It starts by itself.**
  The `brainstorm` mod runs `ocnus admin <space> --json` for the space that is showing, after `ocnus brainstorm <space> --json` and `ocnus orchestrate <space> --json`, each time it asks for the chats, so an Admin chat starts the first time the space shows, with no command or click, and again within seconds once the last one has ended.
  A chat that starts by itself picks no pill, so the pill picked stays as it was.
- **Its names and labels.**
  Each chat is named `admin: new` until you have written to it, then `admin:` and what it is about, in its tab in the row, in Herdr's tab bar and on Herdr mobile.
  Its terminal is named `admin-<space>` in herdr-core for chat 1 and `admin-<space>-<n>` for chat n after it, so `hc attach admin-<space>` shows it in a terminal too.
  Its numbers are its kind's own, so a space's first Admin chat is chat 1 beside its Brainstorm chat 1 and its Orchestrate chat 1.
  Its terminal has the labels a Brainstorm chat's has, `ocnus.brainstorm=<space>` and `ocnus.brainstorm.chat=<ID>`, so everything that leaves the Brainstorm chats out of the agents and the recorder leaves it out too, and `ocnus.brainstorm.kind=admin`, which tells the kinds apart.
  The label `ocnus.tab=admin: new` has the `names` mod name a new chat's tab `admin: new`.
- **It comes back as it was.**
  `ocnus admin` keeps its chats in the record `ocnus brainstorm` keeps, each with its kind, so the pill picked and the chat that showed are the same after Herdr is opened again, after a switch to another layout and back, and after a restart of the machine.
  After a restart, each chat that ran starts again with `--resume=` and the Claude session it ran, so its conversation carries on.
- **What it is told.**
  It starts with no first message, and with `prompts/admin.md` added to its system prompt (`--append-system-prompt=`), with the space's name, its repos and their paths, and its teams filled in.
  It may work in each of the space's repos that is on this machine (`--add-dir=`).
  Unlike the other kinds, it is denied no tool, and it starts with `--permission-mode=bypassPermissions`, so that no permission prompt shows.
  It starts with none of `CLAUDE_CODE_AGENT`, `OCNUS_CARD` and `OCNUS_SPACE` in its environment, as an Orchestrate chat does, so that `ocnus task answer` run from it is not taken for an agent's.
  It runs on your own model and effort, and follows the billing setting, as a Brainstorm chat does.
- **It does what you ask, with every tool.**
  It reads and edits files, commits in the space's repos, makes and pushes a branch, opens a pull request and runs any command, the `ocnus task` commands that manage a card's session included, such as `ocnus task close`, `ocnus task resume`, `ocnus task restart` and `ocnus task answer`.
  For those commands it is pointed to `ocnus help` and to this guide, rather than given the Orchestrate chat's rules for them, so it reads the guide for a command before it runs it.
- **It asks you first before what can't be undone.**
  Before it merges a pull request, with `ocnus task answer` and `merge` or any other way, throws a card's task away with `ocnus task close --task`, deletes files, pushes to a repo's default branch or force-pushes, it asks you in the chat, every time, even when you have just told it to.
  It asks in a message that asks nothing else, naming what it would do, and does it only once you say yes to that question.
  Anything else runs nothing, and a yes to another question, or to a message of several offers, is not a yes to it.
  It asks the same way before anything else it cannot undo, such as throwing away changes nobody has committed.
  The rule is its prompt's, not Claude Code's: a rule of Claude Code's would show a permission prompt where the chat should ask you in its own words, and a rule on a Bash command line misses `ocnus task answer … merge`, whose merge is in its answer.
- **It knows the space's repos are where every task starts.**
  The space's repos are the copies every task's worktree is made from, so a change the chat leaves on a repo's default branch reaches the next task's worktree, and every card's agent builds on it.
  Its prompt tells it so, and has it work on a branch of its own and leave each repo on its default branch, with nothing uncommitted, once it is done, unless you tell it otherwise.
- **A message sent to it from Herdr mobile runs with full permissions.**
  Herdr mobile shows each chat's tab under the space's name, and a message you send it there reaches the chat as one typed in its tab, with every tool and no permission prompt, as any other message to it.
  It still asks you first before what can't be undone, and that question shows on Herdr mobile too.
- **Claude Code asks once whether to allow bypass mode.**
  Claude Code shows a warning the first time a session on the machine starts with `--permission-mode=bypassPermissions`, and the first Admin chat waits on it in its tab until you answer.
  Accept it there, in the chat's tab: ocnus does not accept it on your behalf.
  Claude Code then sets `skipDangerousModePermissionPrompt` in its settings, and no Admin chat asks again.
  Declining it ends that chat, and another starts in its place, which asks again.
  When Claude Code's settings set `permissions.disableBypassPermissionsMode`, as a managed setting may, it keeps the chat from starting in bypass mode.
- **It is no task and no agent**, as a Brainstorm chat is: it has no card, records no hand-off and runs no `sdlc-` skill, and its terminal has neither `ocnus.space` nor `ocnus.card`.
- **A worktree's copy of ocnus refuses `admin`**, with each of its options and with `--dashboard`, as it refuses `brainstorm` and `orchestrate`, since it starts a chat and records the chats it finds.

## The Dashboard's Admin chats

While the Dashboard shows on `vibe`, the chat place has the same three pills as in a space, `Brainstorm`, `Orchestrate` and `Admin`, over the Dashboard's own chats of each kind, which are no space's (see [The Dashboard](../../herdr/guide/the-dashboard.md)).
They work as a space's do: one starts by itself when none is running, a click on a pill or a tab shows its chat, `+` starts another, and × ends one for good.

- **The mod runs `ocnus admin --dashboard`.**
  It runs `ocnus admin --dashboard --json` after the other two kinds' commands, where it runs each of them for a space, and `--new`, `--close <chat>` and `--show <chat>` after `--dashboard` as after a space.
  The answer has `"dashboard":true` in place of the space, and `picked` is the Dashboard's own pill, apart from every space's.
- **They are kept apart**, as the Dashboard's other chats are (see [The Dashboard's chats](the-brainstorm-chat.md#the-dashboards-chats)).
  `ocnus admin` keeps them under the key `_dashboard`: in its record, with the kind `admin`, in their labels `ocnus.brainstorm=_dashboard` and `ocnus.brainstorm.kind=admin`, and in their names in herdr-core, `admin-_dashboard` for chat 1 and `admin-_dashboard-<n>` after it.
- **Each runs in a tab of the Dashboard's Herdr space**, in the Dashboard's folder, `~/.config/ocnus/dashboard`, as the Dashboard's other chats do.
- **What each is told.**
  It starts with `prompts/admin-dashboard.md` added to its system prompt, with every space filled in, in the order `ocnus space ls` lists them: its name, its repos with their paths, and its Linear teams.
  It may work in each repo of every space that is on this machine (`--add-dir=`), once, though two spaces share it, with every tool and no permission prompts, as a space's Admin chat does.
- **It works in any space.**
  It asks you which space or repo a change is for when you have not said, and names a card's space in each `ocnus task` command it runs.
  It asks you first before what can't be undone, as a space's Admin chat does.
