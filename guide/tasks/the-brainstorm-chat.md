# Tasks: the Brainstorm chat

Each space has one or more Claude chats of its own, outside the card flow, each its own conversation, where you think out loud, ask about the space's code, have an idea made into a card, have a card not yet written up changed, and have a card started.
On the `vibe` layout they are under the card list, as a row of tabs, and you type to the one that shows: a click on a tab shows its chat, `+` starts another, and × ends one for good.
Each tab is named `brainstorm: new` until you have written to its chat, then `brainstorm:` and what the chat is about, such as `brainstorm: card naming`.
A chat starts by itself the first time the space is shown, and again once the last one has ended, such as when you `/exit` it: the `brainstorm` mod runs `ocnus brainstorm <space> --json`, which finds the space's chats in herdr-core, or starts one there when none is running.
Each runs in a tab of the space named as the chat is, which Herdr's tab bar shows on `default`, and Herdr mobile under the space's name, so you can tell the chats from the cards' agents there.
The chats keep running while you show another space, switch layouts or close the Herdr app, so each space keeps its chats and their conversations.
After a restart of the machine they come back, each in its own tab, with its name and its conversation, and the chat that showed shows again; a chat you ended with × or `/exit` does not.
Each knows the space's repos, which it reads and never changes, and its Linear teams, and runs on your own model and effort, on the account `billing` names.
A chat is no task and no agent: it has no card and records no hand-off, and `task log`, Steps, the Step counts section and `ocnus host` read the same with chats running.
When you ask it for a card, it makes one with `ocnus linear new`, in the space's team, or the one you name in a space with several, and in its Backlog, and tells you the card's ID and link:

```sh
ocnus linear new my-space 'Export orders as CSV' <<'EOF'
Staff can download the orders they see as a CSV file.
EOF
```

The title is one argument and the description is on stdin; `--team <team>` names the team, and `--json` prints one line for programs.
When you asked only for a card, the chat starts nothing, and the card is like any card nobody has started: `task ls` lists it under Backlog, and the Cards panel shows it with Start.
The chat starts a card only when you tell it to, the one it has just made, as in "make it and start it", or one you name by its ID, as in "start ABC-122".
It runs `ocnus task new <space> <card>` for that, as Start in the card list does, with `--quick` when you ask for the quick path (see [Tasks: `task new`](task-new.md) and [Tasks: quick cards](quick-cards.md)).
It tells you what the command printed, never starts a card by itself, and tries no other way when the command fails.
The chat changes a card only when you ask it to, and only a card you name, never one on its own: its title, its description or both, with `ocnus linear edit <card>`, `--title` with the new title as one argument and `--description` with the new description on stdin.
It changes nothing on a card that has left Backlog or has a Specification, since such a card belongs to its own agent and the write-up steps, and suggests you tell that card's agent instead.
It tells you the card's ID, its link and what changed, and tries no other way when the command fails.
Run by hand, `ocnus linear edit` changes any card it is given, whatever its status, and leaves the rest of the card as it was.

The Dashboard has Brainstorm chats of its own, which are no space's: while it shows on `vibe`, the Brainstorm place has them in its row of tabs, with `+` and × as in a space, and the mod runs `ocnus brainstorm --dashboard --json` for them:

```sh
ocnus brainstorm --dashboard [--new | --close <chat> | --show <chat>] [--json]
```

They run in the Dashboard's folder, `~/.config/ocnus/dashboard`, in a tab of its Herdr space, and `ocnus brainstorm <space>` lists none of them, nor `ocnus brainstorm --dashboard` any space's, so each space keeps its own chats as you left them.
Each knows every space's repos, with their paths, which it reads and never changes, and every space's Linear teams.
When you ask it for a card, it asks you which space the card belongs to, unless you have said, then makes it there with `ocnus linear new <space>`, with `--team` in a space with several teams, and tells you the card's ID and link.
When you ask it to change a card, it does as a space's chat does, with `ocnus linear edit <card>`, which needs no space.
It starts no card: what this page says of a chat starting one is a space's chat's alone, and you start a card from the card list.
Like a space's chats, they are in no list of cards, agents or questions: `task log --all` and `task asks --all` read the same with them running.
See [herdr/guide/the-brainstorm-chat.md](../../herdr/guide/the-brainstorm-chat.md).
