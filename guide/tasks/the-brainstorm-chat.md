# Tasks: the Brainstorm chat

Each space has a Claude chat of its own, outside the card flow, where you think out loud, ask about the space's code, and have an idea made into a card.
On the `vibe` layout it is under the card list, and you type to it there.
It starts by itself the first time the space is shown, and again once it has ended, such as when you `/exit` it: the `brainstorm` mod runs `ocnus brainstorm <space> --json`, which finds the space's chat in herdr-core, or starts it there when none is running.
It runs in a tab of the space named Brainstorm, which Herdr's tab bar shows on `default`.
It keeps running while you show another space, switch layouts or close the Herdr app, so each space keeps its one chat and its conversation.
It knows the space's repos, which it reads and never changes, and its Linear teams, and it runs on your own model and effort, on the account `billing` names.
It is no task and no agent: it has no card and records no hand-off, and `task log`, Steps, the Step counts section and `ocnus host` read the same with it running.
When you ask it for a card, it makes one with `ocnus linear new`, in the space's team, or the one you name in a space with several, and in its Backlog, and tells you the card's ID and link:

```sh
ocnus linear new my-space 'Export orders as CSV' <<'EOF'
Staff can download the orders they see as a CSV file.
EOF
```

The title is one argument and the description is on stdin; `--team <team>` names the team, and `--json` prints one line for programs.
The card is then like any card nobody has started: `task ls` lists it under Backlog, and the Cards panel shows it with Start.
See [herdr/guide/the-brainstorm-chat.md](../../herdr/guide/the-brainstorm-chat.md).
