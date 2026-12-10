# Hand-offs: the store and the panels

- **The hand-offs are kept in `~/.config/ocnus/ocnus.db`,** a SQLite file beside your spaces, on this machine only, each one with its space.
  It needs `sqlite3`, which macOS ships; `OCNUS_SQLITE` picks another command.
  Without it `task new` still starts the agent, the hand-offs are not recorded, and `ocnus status` says so.
- **The card stays in Linear.**
  The store records how a step ended, not what was written.
- **The Steps panel shows it in Herdr.**
  Select a card's tab, the one `task new` opened, and the panel lists that card's steps: the time of day, what the step did, how long it took, and its summary.
  A wait on you stands out, and so does a question still waiting.
  It shows the latest run of a card written up more than once.
  With no card's tab selected, it lists the space's cards instead, and a card waiting on you stands out.
  A card whose pull requests have merged shows as merged.
  Click a card to see its steps, even when its tab is closed, and "All cards" to go back; selecting another tab goes back too.
  The panel draws what `ocnus task log <space> [<card>] --json` prints, which names the space under the key `space`, and works nothing out itself, so the two always agree.
  When `task log` says a card's agent is stuck or has stopped, or that a pull request of the card's is closed, in conflict or has a check that failed with no agent running, or that nothing is watching its pull requests, the list shows that in place of where the card stands, with how long it has been so, and the card's steps end with a line that starts `now` and says the same, both in the colour of a wait on you.
  A card with no agent state shows as before.
- **The panels show a change in an agent's state within 5 seconds.**
  While Herdr's window is visible, the Steps and Cards panels look at Herdr's tabs in the space every second or two, and read `task log` again as soon as a tab opens, closes or is renamed, or one of its terminals reports another status.
  They also read it again every 6 seconds.
