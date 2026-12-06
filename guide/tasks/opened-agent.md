# Tasks: the opened agent

Opening an agent, with a click on a running card in the card list, or with `Brief me & open →` on its question in Needs you, shows it in the right column in place of Needs you.
Its header has the card, its status, the eight steps and its pull requests.
Under it are a brief of the agent, from `task brief`, which leaves the agent at work, and two tabs.
Under the brief, a card that is a slice shows its place and its parent, with the parent's title, then every slice of the parent with its status, and a card with slices of its own shows those, all read from Linear with `linear place`, not written by the model.
Conversation is the agent's own terminal, live, where what you type goes to the agent, with its question's buttons above it while it asks.
Trace shows the card's latest run on one timeline, a row for each step, grey while the agent worked and amber while it waited on you, from what `task log <space> <card> --json` gives, and a click on a step shows its summary, its flags and each question with your answer.
Esc, out of the terminal, goes back to Needs you.
See [herdr/guide/mods/needs-you.md](../../herdr/guide/mods/needs-you.md#the-opened-agent).
