# Tasks: the refresh step

The refresh step comes first.
The Plan was written when the card was written up, which can be long before its task starts: a card that other cards block waits until they have merged, and ocnus's watch starts it then.
By then they, and other cards merged beside them, may have changed what the Plan describes, such as a file it names or a helper it reuses.
`sdlc-refresh` finds when the Plan was written, in `task log`, or in the log of the card a slice was cut from, and reads what has merged into each repo's default branch since: all of what each card that blocked it changed first, then everything else, by the files it touched.
When nothing that merged touches the Plan, it hands off `done` with `build` next straight away.
When only the Plan is out of date, it rewrites the Plan on the card, in the same form, changing only what the merges made wrong, and hands off `done`, with `flags` that start `Rewrote the Plan:` and say what changed and which merge made it change.
When a Done when item would have to change, it changes nothing on the card and asks you, since the Specification is yours.
It changes no code, pushes nothing and opens no pull request.
