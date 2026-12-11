# Tasks: the Brainstorm chat

Each space has one or more Brainstorm chats: Claude chats of its own, each its own conversation, outside the card flow, where you think out loud, ask about the space's code, have every card searched for one that exists already, have an idea made into a Linear card, have any card not in flight changed, commented on or related to others, and have a card started.
On the `vibe` layout they are in the chat place, under the card list, as a row of tabs, and you type to the one that shows and read its answers there.
Beside them, each space has one or more Orchestrate chats, which say what is stuck in the space and why, and close, resume or restart a card's session and answer its agent when you tell them to or say yes to what they offer, and one or more Admin chats, which have every tool and no permission prompts, for work that does not fit a card, and three pills over the row, Brainstorm, Orchestrate and Admin, pick which kind's row shows (see [Tasks: the Orchestrate chat](the-orchestrate-chat.md) and [Tasks: the Admin chat](the-admin-chat.md)).
The Dashboard has Brainstorm chats of its own, which are no space's: each knows every space, and makes a card in the space you say (see [The Dashboard's chats](#the-dashboards-chats)).
It has Orchestrate chats of its own beside them, under the same three pills, which say what is stuck in every space (see [The Dashboard's Orchestrate chats](the-orchestrate-chat.md#the-dashboards-orchestrate-chats)), and Admin chats of its own, which may work in every space's repos (see [The Dashboard's Admin chats](the-admin-chat.md#the-dashboards-admin-chats)).

```sh
ocnus brainstorm <space> [--new | --close <chat> | --show <chat>] [--json]
ocnus brainstorm --dashboard [--new | --close <chat> | --show <chat>] [--json]
ocnus linear new <space> [--team <team>] [--flow quick|research] [--json] <title>   # the description on stdin
ocnus linear edit <card> [--title <title>] [--description]  # the new text above the card's sections on stdin
ocnus linear type <card> <feat|fix|chore>
ocnus linear comment <card>   # the comment on stdin
ocnus linear relate <card> <other>...
ocnus linear search <space> <word>...
ocnus linear search --all <word>...
```

- **It starts by itself.**
  The `brainstorm` mod draws the place's header: its three pills, `Brainstorm`, `Orchestrate` and `Admin`, then, while the chat shows under them, the space and what the picked kind may do, for Brainstorm `Claude · thinks out loud, makes, changes and starts cards`.
  For the space that is showing, it runs `ocnus brainstorm <space> --json`, which finds the space's chats in herdr-core, or starts one there when none is running, and lists each, in the order of their tabs, with its ID, its terminal and its name, and which one shows, as `{"space":"demo","kind":"brainstorm","picked":"brainstorm","showing":"ch…","chats":[{"id":"ch…","terminal":"t9","name":"brainstorm: new"}]}`.
  `kind` is the kind of chat it lists, and `picked` the kind whose pill is picked, or `null` before any of the space's chats has shown.
  Then it runs `ocnus orchestrate <space> --json`, which does the same for the space's Orchestrate chats, and `ocnus admin <space> --json`, which does the same for its Admin chats.
  The mod asks again when another space is shown, every 6 seconds after, and at once when Herdr no longer lists one of the chats' terminals live.
  So a chat starts the first time the space is shown, with no command or click, and again within seconds once the last one has ended, such as when you `/exit` it.
- **Several chats, in tabs.**
  Under the header line, the mod draws the picked kind's chats as a row of tabs, in the order they started, each with its name and an ×, the one that shows marked, and `+` after them.
  The tabs are in a strip that scrolls across, so `+` stays in view however many there are, and on `vibe` the header is 80px: its line over the row of tabs.
  Each chat is named `brainstorm: new` until you have written to it, and a chat's name always starts with `brainstorm:`, which sets it apart from the cards' agents, whose tabs are named after their cards.
  Then it is named `brainstorm:` and what it is about: Claude Code titles the chat's terminal `Claude Code`, then after its topic, such as `Linear research bots`, and `ocnus brainstorm` gives `brainstorm: Linear research bots` as the chat's name, which its tab shows, cut short, from the mod's next ask for the chats.
  Each control character in a title becomes a space, since a title is the program's text.
  `ocnus brainstorm` records the topic's title, so a chat keeps that name while its terminal's title gives it none, as when Claude Code titles a chat it has just started again `Claude Code`, or hc cannot say more of its terminal.
  A chat another harness runs, set with `OCNUS_HARNESS`, stays `brainstorm: new`, since its title may be anything.
  Each chat also has the lowest number no other open chat of the space and its kind has, so the chat started beside chats 1 and 3 is chat 2, but no name you see holds the number: only its terminal's name in herdr-core does, as below.
  A click on a tab shows its chat at once, with its conversation as you left it, and what you type goes to the chat that shows.
  The mod then runs `ocnus brainstorm <space> --show <chat>`, with the chat's ID, which records it as the chat that shows.
  `+` runs `ocnus brainstorm <space> --new`, which starts another chat beside the ones running and lists them all, the new one last, and the new chat shows.
  × runs `ocnus brainstorm <space> --close <chat>`, with the chat's ID, which ends that chat at once and for good: one that waits for you is sent `/exit`, and killed only when it still runs 5 seconds later, and one that is busy is killed.
  A draft you have not sent does not hold × up: hc holds `/exit` back while the chat's input has one, as long as a minute after your last key, and the chat is killed once its 5 seconds are up, draft and all.
  Its tab goes at once, and when it was the chat that showed, the tab beside it shows, to its right or else to its left, as it does for a chat that has ended another way, by `/exit` or with its Herdr tab closed.
  Closing the last chat starts a new one, `brainstorm: new`, in its place within seconds.
  Which chat shows is the one of its kind shown last in the space: the one you clicked, or the one `+` started; once it has ended, the one beside it, to its right or else to its left; and the first, in a space where none has shown yet.
  `ocnus brainstorm` records it, and each answer says which, as `showing`, so coming back to a space, opening Herdr again, switching back to `vibe` or restarting the machine shows the chat that showed there.
  An answer the mod asked for before a click does not undo it, and the mod runs `--show`, `--new` and `--close` in the order they were clicked.
  `--close` refuses a chat that is not the space's, and one that will not end, which is listed again, and says why.
- **Two pills, one for each kind.**
  The pills take the place of the header's title, each with how many of its kind's chats are open, and the one picked is filled.
  A click on a pill shows its kind's row at once, at the chat of that kind that showed last, and the mod runs `--show` with that chat, of `ocnus brainstorm` or `ocnus orchestrate`, so that the pill stays picked.
  `+`, × and a click on a tab run the picked kind's command, so `+` starts a chat of that kind, and closing its last chat starts a new one of that kind.
  The pill picked is the kind of the chat shown last in the space, of either kind, which both commands' answers say as `picked`, so opening Herdr again, switching back to `vibe` or restarting the machine shows the same pill, at the same chat.
  A chat that starts by itself, as one does where its kind has none running, picks no pill, and a chat that ends leaves the pill as it was, so the pill never moves without a click: until you have clicked in a space, Brainstorm is picked.
  `--show` refuses a chat that is not the space's, and says why.
- **Each chat stays.**
  Each chat is the harness, run in herdr-core, in the space's folder, named `brainstorm-<space>` for chat 1 and `brainstorm-<space>-<n>` for chat n after it, so that `hc attach <name>` shows it in a terminal too, and labelled `ocnus.brainstorm=<space>` and `ocnus.brainstorm.chat=<ID>`, with its own ID.
  herdr-core lets one live terminal hold a name, so two runs at once start one chat between them, and the second says which one it is.
  The chats keep running while you show another space, switch to another layout or close the Herdr app, so coming back shows each conversation as you left it.
  It runs in your login shell, which hands over to it, and without `--keep`, so its terminal ends when it does, and a live terminal with its label is always the chat.
  Herdr turns core keep on for a terminal it takes into a tab, which would bring a bare shell back under the chat's label after a restart, so `ocnus brainstorm` turns it off again each time it finds the chat.
  A chat that has ended, with ×, with `/exit` or with its Herdr tab closed, is gone with its conversation, and the one started in its place is new.
  `ocnus brainstorm` keeps a record of each space's open chats in its hand-off store, in the order they started, with each one's kind, its number, the Claude session it started with, the boot of the machine it last ran under and its topic's title, and which chat was shown last, so that each answer lists the same chats, in the same order, with the same numbers and names and the same one showing.
  `ocnus orchestrate` and `ocnus admin` keep their chats in the same record, each with its kind, and their chats' terminals have the same labels, with `ocnus.brainstorm.kind=orchestrate` or `ocnus.brainstorm.kind=admin` beside them, which tells the kinds apart: a chat whose terminal has no kind label is a Brainstorm chat, as each was before there were kinds.
  A record made before there were kinds is made again the first time either command reads it, with each of its rows as a Brainstorm chat's, in its place.
  A chat is started before it is recorded, so a record whose chat no longer runs is of one that has ended, and is dropped, unless a restart of the machine ended it.
- **It comes back after a restart.**
  A restart of the machine ends every chat's terminal, and the first `ocnus brainstorm` after it, as the mod runs when it shows the space, starts again each chat that ran when the machine restarted.
  Each starts with `--resume=` and the Claude session it ran, so its conversation carries on, in a new tab of the space, named as the chat is, with its ID, its number, its name and its place in the row, and the chat that showed shows again.
  `ocnus brainstorm` tells a restart from an end by the machine's boot, which `sysctl` gives on macOS and `/proc/sys/kernel/random/boot_id` on Linux: a chat that ran under an earlier boot was ended by the restart, and one that ran under this boot has ended.
  So a chat ended with × does not come back, nor does one ended with `/exit` or with its Herdr tab closed once `ocnus brainstorm` has found it ended, which the mod has it do within seconds while it shows the space.
  A chat whose conversation Claude Code no longer keeps, whose session `ocnus brainstorm` never recorded, as one started before it recorded them, or that another harness runs, does not come back either, and a space left with none starts a new one.
- **Each runs in a tab of the space, named as the chat is.**
  Herdr's agent block shows only a terminal the app shows in a tab, so each chat's terminal has Herdr's own labels, `herdr.space` and `herdr.tab`, which make the app show a terminal it did not start as a tab of that space, as it shows an agent started while the app was closed.
  Each chat's tab is new, in the open Herdr space whose folder is the space's, or, with none open, in the one the space's terminals are in already, or else in a new one.
  The label `ocnus.tab=brainstorm: new` has the `names` mod name a new chat's tab `brainstorm: new`.
  While `vibe` shows the space, the `brainstorm` mod keeps each chat's tab named as the chat is: whenever a tab's name is not its chat's, as when the chat has just taken its topic, it renames the tab with `tab.rename`.
  So Herdr's tab bar shows each chat's name, and so does Herdr mobile, which shows under the space's name the name of the tab each terminal is in: a card's agent's tab is named after its card, and a chat's starts with `brainstorm:`, an Orchestrate chat's with `orchestrate:` and an Admin chat's with `admin:`.
  The app keeps that line on each terminal as the label `where`, `<space> / <tab>`, which `hc get <terminal> --json` shows.
  A name you give a chat's tab by hand is put back the same way, and so is `Brainstorm`, the name of the tab of a chat started before chats were named `brainstorm:`, which keeps running with its conversation.
  A chat that runs in no tab, as one started before the chat had a tab, is moved into one with its conversation: each time `ocnus brainstorm` finds it so, it gives it the labels of a new tab.
  A chat that runs with no chat label, as one started before a space had several, is given one with a new ID, and recorded with the lowest number free.
  On `default` and `showcase`, Herdr's tab bar shows a tab for each chat, with the name the mod last gave it on `vibe`, and closing one ends that chat; once none is left, `vibe` starts one again the next time it shows the space.
- **Herdr's agent block shows it.**
  Under the header, `vibe` has the block `brainstorm-chat`, `{ "agent": "focused" }`, the one kind of block that shows a terminal picked while the app runs.
  The mod has it show the chat whose tab is marked, with `agent.focus`, shows the block once it shows that chat, and hides it whenever it would show anything else, such as while another space's chats are being found, so the place never shows a card's agent.
  The block starts hidden, in `vibe.json`.
  The Ocnus spaces panel hides the block before it shows another space, since Herdr keeps showing the space of the terminal that has the keyboard, which is the chat's while the block shows it.
  The mod then shows the block again, with that space's chat.
  On a layout with no `brainstorm-chat` block, such as `showcase`, the mod draws its header alone, with a line naming each of the `vibe` and `hive` layouts the machine has, as in "The chat shows on the vibe and hive layouts.", or, on a machine whose `ocnus install` left both out, saying that the layout has no place for the chat, and runs neither `ocnus brainstorm` nor any Herdr command.
- **What it is told.**
  It starts with no first message, and with `prompts/brainstorm.md` added to its system prompt (`--append-system-prompt=`), with the space's name, its repos and their paths, and its teams filled in.
  That says it is the space's Brainstorm chat, where you think out loud; that it reads the repos and never changes them, since they are the copies every task's worktree is made from; that it is not a card's agent, so it has no card, records no hand-off, runs no `sdlc-` skill, and never runs `ocnus task start` or any step of the build phase; how it searches every card; how it makes a card; how it changes one, comments on it or relates it to other cards, and that it does so only when you ask; how it starts one, and that it does so only when you tell it to; that it closes, resumes, restarts and answers nothing, which the Orchestrate chat does; that it sends no card's agent a message, which you send from the card's view on the web page; and that `ocnus space ls` and `ocnus space team <space>` give the repos and teams as they are now.
  It may read each of the space's repos that is on this machine (`--add-dir=`), and has none of Claude Code's tools that change files, nor the commands that close, resume or restart a card's session, answer its agent, send it a message or end a shell it left running (`--disallowedTools=Edit,Write,NotebookEdit,Bash(ocnus task close:*),Bash(ocnus task resume:*),Bash(ocnus task restart:*),Bash(ocnus task answer:*),Bash(ocnus task shells:*),Bash(ocnus task tell:*)`).
- **It searches every card when you ask**, to find whether an idea or a bug has a card already, with `ocnus linear search <space> <word>...`, which lists each card of the space's teams that has every word in its title or description, whatever its status, done, canceled and archived ones too, with its ID, its status, its title and its link (see [Tasks: cards from the command line](cards-from-the-command-line.md#searching-every-card)).
  Each word is one argument, and a phrase in quotes is one word.
  It may search before it makes a card you asked for, too, and when a card it finds may be the same, it tells you, and asks whether to make the new card all the same.
  When the search fails, it tells you what it said, and tries no other way: no Linear tools and no other command.
- **It makes a card only when you ask for one**, with `ocnus linear new`: the title is one argument, and the description, of what is wanted and why, is on stdin.

  ```sh
  ocnus linear new my-space 'Export orders as CSV' <<'EOF'
  Staff can download the orders they see as a CSV file.
  EOF
  ```

  The card goes in the space's team, or, in a space with several, in the one you name, which the chat passes with `--team`, and in its Backlog: the status of the backlog kind that comes first in the team's order.
  The command needs a Linear key with Write permission, saved with `ocnus linear key`.
  It reads back what Linear made, then prints the card's ID, status, title and link, or with `--json` one line, `{"id":"ABC-130","title":"…","status":"Backlog","url":"…"}`, and the chat gives you the ID and the link.
  It adds `--flow quick` when you ask for the quick path for the card, and only then: the card is made with the `quick` label of the `Flow` group on it, so that it takes the quick path when it is started, Start in the card list among them (see [Tasks: quick cards](quick-cards.md#the-quick-label)).
  It adds `--flow research` in its place when you ask for the card to be researched before it is written up, and only then: the card is made with the `research` label of the `Flow` group on it, so that it starts at the research step when it is started (see [Tasks: research before the write-up](research-cards.md)).
  The command reads the label back from what Linear made, prints a line after the link saying the card has it, and with `--json` adds `"flow":"quick"` or `"flow":"research"`.
  It makes nothing, and says why, for a space with no team, one with several and none named, a team that is not the space's, no title or no description, a team with no status of the backlog kind, no key, or Linear out of reach.
  With `--flow quick`, it makes nothing either when neither the team nor the workspace has a `quick` label in a label group called `Flow`, which ocnus does not make, and says how to make them.
  The chat then tells you what it said, and tries no other way.
  For a team with no such label, it asks you whether to make the card without the label, and makes it so only when you say yes: such a card takes the quick path when the chat starts it with `--quick`.
  So it does with `--flow research` for a team with no `research` label in a `Flow` group: such a card starts at the research step when the chat starts it with `--research`.
  When you asked only for a card, the card it made is like any card nobody has started: `task ls` lists it under Backlog, and the Cards panel shows it with Start the next time it reads the cards.
- **It changes a card only when you ask it to**, and only a card you name, never one on its own, not even one it has just made, but any card that is not in flight, whether or not it has been written up.
  It sets the card's type with `ocnus linear type <card> <feat|fix|chore>`, and changes its title or its description with `ocnus linear edit <card>`: `--title` with the new title as one argument, `--description` with the new description on stdin, or both.
  It changes only what you asked it to change, and the rest of the card, its status, its labels and the fields you did not name, stay as they were.
  First it reads the card with `ocnus linear read`, so that it changes the card you mean.
  A card that has been written up has sections in its description, such as its Specification, its Plan and its Breakdown, below the text the card started with.
  The new description takes the place of that text alone, so the chat writes all of it, with your change, and `ocnus linear edit` keeps the sections as they are, below it.
  A card with no sections has its whole description replaced.
  The sections are the card's agent's to write, so when you ask the chat to change one, it changes nothing, and suggests you tell that card's agent instead.
  Both commands need a Linear key with Write permission, and change any card they are given, whatever its status.
  `ocnus linear edit` reads the card first, so that a card Linear does not have changes nothing, and sends only the fields asked for.
  A section is one the card skills write, as `linear section` finds it: folded as `+++ ## <name>` or `>>> ## <name>`, or, for the Research and the Breakdown, open as `## <name>`, outside a code block, and the first one starts them all: the description from it on is sent back as it was.
  A card researched before a researched card had one Research section keeps its Question and Notes, folded, and its Findings, open, the same way, though `linear section` writes none of them now.
  A code block ends only at a fence of the character it opened with, at least as long, as Markdown has it, so a block that shows a fence of another kind hides no section below it.
  It changes nothing, and says why, for a new description that has a section's heading in it, written in any way Markdown reads as that heading, such as with a closing run of `#` or as the name underlined with dashes, or that opens a code block it does not close, which would hide the sections below it.
  It changes nothing either on a card whose description has a code block that is never closed, with a section's heading in it, since the card's sections may be there.
  Then it reads back what Linear saved: the title as it was asked for, a description, whose text above the sections is not compared word for word, since Linear keeps a description in its own form, and the sections as they were, naming any Linear's copy has lost.
  Then it prints what changed, with the title the card had when the title changed, and that the sections were kept, then the card's link, and the chat tells you the card's ID, the link and what changed.
  When a command fails, the chat tells you what it said, and tries no other way: no Linear tools and no other command.
- **It comments on a card and relates it to other cards only when you ask**, and only a card you name that is not in flight, a done, canceled or archived one too (see [Tasks: cards from the command line](cards-from-the-command-line.md)).
  It comments with `ocnus linear comment <card>`, with the comment on stdin, in Markdown, which adds it to the card as a comment, so that `ocnus linear read` lists it under the card's comments, and leaves the rest of the card as it is.
  A comment goes on a card so, and never in its description.
  It relates a card to the other cards you name with `ocnus linear relate <card> <other>...`, which says that they are about the same thing, and skips a card it is related to already.
  It tells you what the command printed, and when one fails, what it said, and tries no other way: no Linear tools and no other command.
- **It leaves changes to a card in flight to the Orchestrate chat**, even when you ask it for one.
  A card is in flight from when it is started until it is done or canceled: `ocnus task log <space>` lists it as neither merged nor closed, or `ocnus linear read` shows it in a started status, such as In Progress or In Review, and not in a done or canceled one.
  Before it sets a card's type, edits it, comments on it or relates it, the chat reads `ocnus task log <space>` as well as the card, and for a card in flight it changes nothing and tells you that the Orchestrate chat beside it, under the Orchestrate pill, makes that change (see [Tasks: the Orchestrate chat](the-orchestrate-chat.md)).
  It still changes a card that has not been started, such as one in Triage, Backlog or Todo, and still comments on a card that is done or canceled and relates it to others.
  It relates a card it has made to a card in flight when you ask, with `ocnus linear relate <the card it made> <the card in flight>`, since the change is to the card it made, and relates no other card to one in flight.
  The rule is its prompt's, as the rest of what it may change is, since no rule of Claude Code's can tell a card in flight from any other.
- **It starts a card only when you tell it to**, as in "start ABC-122", and never by itself, with `ocnus task new <space> <card> --no-focus`, the command Start in the card list runs, with `--no-focus` added (see [Tasks: `task new`](task-new.md)).
  The card's tab opens in its space, and Herdr keeps showing the chat, so that you are not pulled out of it.
  Should the chat leave `--no-focus` out, ocnus keeps Herdr on the chat all the same, since `task new` run in a chat's terminal opens the tab as `--no-focus` does.
  You open the card's tab yourself when you want it.
  The card is one you name by its ID, or the one the chat has just made: when you asked for a card to be made and started, as in "make it and start it", it runs `ocnus task new` straight after `ocnus linear new`, with the ID that command printed, and when you asked only for a card, it starts nothing.
  It adds `--quick` beside `--no-focus` when you ask for the quick path, and only then (see [Tasks: quick cards](quick-cards.md)).
  It adds `--quick` for a card it made with `--flow quick` too, so that the card takes the quick path even when `task new` cannot read its labels in Linear.
  It adds `--research` in its place when you ask for the card to be researched before it is written up, which puts the `research` label of the `Flow` group on a card that has no label of that group, and for a card it made with `--flow research` too.
  It tells you what the command printed, and when the command fails, what it said, and tries no other way to start the card.
  It runs neither `ocnus task start` nor any step of the build phase: a card is written up and built by its own agents.
- **It closes, resumes, restarts and answers nothing**, even when you tell it to: closing, resuming or restarting a card's session, answering a waiting agent and ending a shell an agent left running are the Orchestrate chat's, under the pill beside it (see [Tasks: the Orchestrate chat](the-orchestrate-chat.md)).
  It tells you so, and Claude Code refuses it `ocnus task close`, `ocnus task resume`, `ocnus task restart`, `ocnus task answer` and `ocnus task shells` all the same, so that the chat where you think out loud never ends or moves work that is running by mistake.
  Nor does it send a card's agent a message, which you send from the card's view on the web page (see [Tasks: `task tell`](task-tell.md)), and Claude Code refuses it `ocnus task tell` too.
- **It is no task and no agent.**
  It has no card, records no hand-off and no start, and its terminal has neither of the labels that make an agent's: `ocnus.space` and `ocnus.card`.
  Everything that lists or counts agents asks herdr-core for a space's terminals by `ocnus.space`, or finds a card's tab among the space's tabs by the card's ID, which Brainstorm never is, so `task log`, the card list, Needs you, Steps, the Step counts section, the Cards panel and `ocnus host` read the same with it running, and the recorder does not count it.
  Starting it wakes neither the recorder nor ocnus's watch on the merges.
- **It runs on your own model and effort**, with no phase profile: the model, effort, tools and MCP servers Claude Code has for you.
  It follows the billing setting, as the agents do (see [Setting up a machine: billing](../setting-up/billing.md)), and its status line saves the usage limits for the Usage section, as an agent's does, but adds nothing to the cost file, since it has no card.
  Another harness, set with `OCNUS_HARNESS`, is started as it is, with none of these flags.
- **When there is no chat, the header says why**, in place of the space's line: `This space is not an ocnus space.`, or what `ocnus brainstorm` said, such as that herdr-core is not running or that the harness is not on your PATH.
  The header shows the space's line only while the block shows the chat.
  Until then it says `Opening the chat…`, and once 6 seconds have passed without the chat, why, naming the chat's terminal and `hc attach <terminal>`, which shows it: that Herdr has not put the chat in a tab of this space, or that Herdr's agent block does not show it.
  The rest of the layout works as before.
- **A worktree's copy of ocnus refuses each of these commands**: `brainstorm` starts a chat and records the chats it finds, with `--new` or `--close` starts or ends one, and with `--show` records which one shows, `linear new` makes a card, `linear edit` changes one, `linear type` sets one's type, `linear comment` comments on one, and `linear relate` relates one to others.
  It runs `linear search`, which only reads.
  It refuses `brainstorm --dashboard` too, with each of those, and `orchestrate` and `admin`, as it refuses `brainstorm`.

## The Dashboard's chats

While the Dashboard shows on `vibe`, the chat place has the Dashboard's own chats in its row of tabs, and the header says `Dashboard` where it says a space's name (see [The Dashboard](../../herdr/guide/the-dashboard.md)).
Its header has the same three pills as a space's, `Brainstorm` over the Dashboard's Brainstorm chats, which this section is about, `Orchestrate` over its Orchestrate chats (see [The Dashboard's Orchestrate chats](the-orchestrate-chat.md#the-dashboards-orchestrate-chats)), and `Admin` over its Admin chats (see [The Dashboard's Admin chats](the-admin-chat.md#the-dashboards-admin-chats)).
They work as a space's do: one starts by itself when none is running, a click on a tab shows its chat, `+` starts another, and × ends one for good.

- **The mod runs `ocnus brainstorm --dashboard`.**
  It tells that the Dashboard shows as the other panels do, by the folder of the space Herdr shows, which `ocnus space ls --json` gives under `dashboard`.
  Then it runs `ocnus brainstorm --dashboard --json` where it runs `ocnus brainstorm <space> --json`, and `--new`, `--close <chat>` and `--show <chat>` after `--dashboard` as after a space.
  The answer has `"dashboard":true` in place of the space, as `{"dashboard":true,"kind":"brainstorm","picked":"brainstorm","showing":"ch…","chats":[{"id":"ch…","terminal":"t9","name":"brainstorm: new"}]}`.
- **They are no space's.**
  `ocnus brainstorm` keeps them under the key `_dashboard`, which no space can have, since a space's name has no underscore: in its record, in their label `ocnus.brainstorm=_dashboard`, and in their names in herdr-core, `brainstorm-_dashboard` for chat 1 and `brainstorm-_dashboard-<n>` after it.
  So `ocnus brainstorm <space>` lists none of them, no space's row of tabs shows one, and `ocnus brainstorm --dashboard` lists none of a space's.
  Each space keeps its own chats, with the one that showed there, so a click on a space shows its chats as you left them.
  `--close` and `--show` refuse a chat that is not the Dashboard's, as they refuse one that is not the space's.
- **Each runs in a tab of the Dashboard's Herdr space**, in the Dashboard's folder, `~/.config/ocnus/dashboard`, which `ocnus brainstorm --dashboard` makes when it is not there yet and marks as trusted in Claude Code's own file, as `ocnus dashboard` does.
  On `vibe` Herdr keeps showing the space of the terminal its agent block shows, so a chat in any other space's tab would leave the Dashboard.
  Like a space's chats, they keep running while another space shows, and come back after a restart of the machine.
- **What each is told.**
  It starts with `prompts/brainstorm-dashboard.md` added to its system prompt, with every space filled in, in the order `ocnus space ls` lists them: its name, its repos with their paths, naming one that is not on this machine, and its Linear teams, or that it has none yet.
  A space whose teams file cannot be read is named all the same, with why, so it keeps no other space from the chat.
  That says it is the Dashboard's Brainstorm chat, no one space's; that it reads the repos and never changes them; that it is not a card's agent; how it searches every space's cards; how it makes a card; how it changes one, comments on it or relates it to other cards, and that it leaves changes to a card in flight to the Dashboard's Orchestrate chat; that it starts, closes, resumes, restarts and answers nothing, which the Dashboard's Orchestrate chat does; that it sends no card's agent a message, which you send from the card's view on the web page; and that `ocnus space ls` and `ocnus space team <space>` give the spaces as they are now.
  It may read each repo of every space that is on this machine (`--add-dir=`), once, though two spaces share it, and has none of Claude Code's tools that change files, nor the commands that close, resume or restart a card's session, answer its agent, send it a message or end a shell it left running (`--disallowedTools=Edit,Write,NotebookEdit,Bash(ocnus task close:*),Bash(ocnus task resume:*),Bash(ocnus task restart:*),Bash(ocnus task answer:*),Bash(ocnus task shells:*),Bash(ocnus task tell:*)`).
- **It searches every space at once when you ask**, with `ocnus linear search --all <word>...`, which names each card's space, as a space's chat searches its own.
- **It makes a card only when you ask for one**, in the space it belongs to.
  When you have not said which space, it asks you, naming the one it thinks fits, and never picks one itself.
  Then it runs `ocnus linear new <space>` for that space, with `--team` in a space with several teams, and tells you the card's ID and link.
  It adds `--flow quick` when you ask for the quick path, as a space's chat does, so that the card takes the quick path when you start it from the card list, and `--flow research` when you ask for the card to be researched first, so that it starts at the research step.
  For a team with no `quick` label in a `Flow` group, it asks you whether to make the card without the label, and makes it so only when you say yes: Start in the card list then writes it up in full, and a space's chat starts it on the quick path when you ask it to.
  When the command fails, it tells you what it said, and tries no other way: no Linear tools, no other space and no other command.
- **It changes a card only when you ask it to**, as a space's chat does, any card that is not in flight, with `ocnus linear type <card> <type>` and `ocnus linear edit <card>`, which need no space.
  A new description takes the place of the text above the card's sections, which stay as they are.
  It comments on a card and relates it to other cards only when you ask, as a space's chat does, with `ocnus linear comment <card>` and `ocnus linear relate <card> <other>...`, which need no space.
  It leaves changes to a card in flight to the Dashboard's Orchestrate chat beside it, as a space's chat leaves them to the space's, and tells a card in flight from `ocnus task log --all`, whose lines each start with their space's name, and `ocnus linear read`.
- **It starts no card.**
  What this page says of a chat starting a card is a space's chat's alone: the Dashboard's chat never runs `ocnus task new`, and you start a card from the card list, which the Dashboard shows for every space, or have the Dashboard's Orchestrate chat start it.
- **It closes, resumes, restarts and answers nothing either**, as a space's Brainstorm chat: the Dashboard's Orchestrate chat does (see [The Dashboard's Orchestrate chats](the-orchestrate-chat.md#the-dashboards-orchestrate-chats)).
  Nor does it send a card's agent a message, any more than a space's chat does.
- **It is no task and no agent**, as a space's chat is: its terminal has neither `ocnus.space` nor `ocnus.card`, so `ocnus task log --all` and `ocnus task asks --all`, which the Dashboard's panels read, read the same with it running, and it is in no list of cards, agents or questions.
