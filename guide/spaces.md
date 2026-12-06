# Spaces

A space groups the repos that belong together, with a `SPACE.md` saying what each repo is for, and opens in Herdr as one space, the word Herdr uses for it too.
A repo is cloned once and can be in several spaces.

```sh
ocnus space new my-space
ocnus space add my-space ~/Dev/api
ocnus space add my-space ~/Dev/web
ocnus space open my-space
```

`space new` also takes the repos after the name, to do the first three lines in one: `ocnus space new my-space ~/Dev/api ~/Dev/web`.

`space open` shows the space in the Herdr app, so the app has to be open: with it closed, it says so and changes nothing.
When the space's agents were started with the app closed, it shows the space the app put them in, rather than making a second one.

In Herdr, the `+` at the top of the Ocnus spaces panel does the same without a terminal: choose a repo's folder, name the space in the New space dialog, and it opens.
The panel is the `ocnus-spaces` mod, on all three of ocnus's layouts, `default`, `showcase` and `vibe`; Herdr's own list of spaces is its `spaces` mod.

Your spaces live in `~/.config/ocnus/spaces`, outside this repo, so they are never published and survive updates.
A machine set up before keeps `~/.config/ocnus/projects` and `PROJECT.md`: while it has no `spaces` folder, ocnus finds its spaces where they are, makes a new one there too and moves nothing.
See [herdr/guide/spaces.md](../herdr/guide/spaces.md) for how a space is laid out.

`space new` also marks the space's folder as trusted in Claude Code's own file, `~/.claude.json`, so an agent started there is not stopped by the "do you trust this folder?" question.
Only a space folder that ocnus made is marked: never a repo, and not a space folder you linked in from somewhere else.
This needs `jq`; without it Claude Code asks once.
