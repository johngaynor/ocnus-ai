# The `step-counts` mod

The Step counts section, right above Usage and about as small: the nine steps, each with a dot for every card of the space that is showing that stands on it, coloured by how the card's agent is doing, and how many there are.
See [The Step counts section](#the-step-counts-section).

## The Step counts section

On the `default` layout, the Step counts section sits in the sidebar right above Usage, under a line like the one above Usage, and is about as small: how many cards are at each step in the space that is showing, and how each card's agent is doing, so you can see where the work stands, and what needs you, without opening a tab.

- **Nine rows, one for each step**, in two columns of five and four: `research`, `define`, `plan`, `breakdown` and `start`, then `refresh`, `build`, `review` and `pr`.
  A row has a dot for each card that stands on its step, and how many there are: `0`, with no dots, when there are none.
- **A card stands where `ocnus task log <space>` has it**: on the step that comes next after one that is done, or on the step that is asking while it waits on you; and so on the step that was answered, or that failed.
  Each card is counted once.
  A card whose pull requests have merged is on no row, and neither is a card with no hand-offs.
  A card at its research step stands on `research`, the first row, in front of `define`.
- **A dot's colour says how its card is doing:**

  | Colour | The card |
  |---|---|
  | Amber | Needs you: it is waiting on you, or its agent is blocked on a prompt in its tab |
  | Blue | Its agent is working: its step is under way |
  | Green | Is ready to merge, at `pr`: its pull requests are all open, none is in conflict, and every check on them has passed |
  | Red | `task log` says its agent is stuck or has stopped: it hit an error, stopped without handing off, had its question dismissed, is not running or is still working 10 minutes after it asked, or a pull request of the card's is closed, in conflict, has a check that failed or is unwatched |

  A card whose step failed is red too.

  The first of these that holds gives the colour: an agent blocked on a prompt is amber, whatever else holds; any other state `task log` gives the agent (see [Hand-offs](../hand-offs/stuck-agents.md)), or a step that failed, is red; a card waiting on you is green when it is ready to merge and amber otherwise; and anything else is blue.
  A row's dots come most urgent first: red, amber, green, then blue.
- **Green takes the place of amber at `pr`.**
  A card whose pull requests wait on you to merge them is amber until they are ready, and green once they are.
  ocnus's watch on the merges asks GitHub about them once a minute, so a card turns green within about a minute of its last check passing, and amber again within a minute of a new commit whose checks are running.
  A pull request with no checks, as in a repo that has none, has nothing to wait for and counts as passed.
  A review that the repo's rules ask for is not a check, so green does not say that GitHub will let you merge.
  The card is amber while a check is running or has failed, while GitHub has not yet said whether a pull request can be merged, once one of several has merged, and when the watch has not seen the card in the last 3 minutes.
  It stays amber, too, when GitHub will not say what a pull request's checks came to, as when `gh`'s token may not read them.
- **`start` has no dots**, since no agent runs that step.
  Its row says how many cards are held there, as `2 held`: approved, with their work not yet started.
  `task start` has recorded no start for them, as while a card that blocks one is not done yet (see [Tasks: `task start`](../../../guide/tasks/task-start.md#holding-a-blocked-card)).
  Once it records the start, the card is on `build`.
- **A row with more dots than fit** shows the ones that fit and `+N` for the rest.
  Its count still says how many there are in all.
- **It updates on its own** while Herdr's window is visible, with no click or restart.
  It looks at Herdr's tabs in the space every 2 seconds, and reads the counts again as soon as a tab opens, closes or is renamed, or one of its terminals reports another status: a change in an agent's state shows within 5 seconds, as in the Cards and Steps panels.
  It also reads them again every 6 seconds, so a card's move to another step shows within 10.
- **One line stands in place of the rows** when the space that is showing is not an ocnus space, when the counts cannot be read, in which case it is what `ocnus` said, and when the `ocnus` on the machine is too old to give them.
  A read that failed is tried again.
  The rest of the sidebar works as before.
  On the sidebar's rail, the section draws only its line.
- **It works nothing out itself.**
  It draws the `counts` that `ocnus task log <space> --json` prints, so the section and `task log` always agree.
  When `ocnus` is not on Herdr's `PATH`, it runs the copy the mod is linked from.
  Each entry of `counts` is a step: its name, how many cards stand on it, a mark for each of them, and the text to show:

  ```
  "counts":[{"step":"research","count":1,"marks":["needs-human"],"text":"1"},{"step":"define","count":0,"marks":[],"text":"0"},…,{"step":"start","count":2,"marks":[],"text":"2 held"},{"step":"build","count":3,"marks":["stuck","needs-human","working"],"text":"3"},…]
  ```

  A mark is `stuck`, which shows red, `needs-human`, amber, `ready`, green, or `working`, blue.
- **It needs `jq` to say how an agent is doing.**
  Without it, `task log` reads no agent and no pull request, so a card is amber when it waits on you, red when its step failed, and blue otherwise.
- **On the Dashboard, it has every space**, from `ocnus task log --all --json`: each space's name over its nine steps, with their dots and counts, or over what `task log` said for a space it could not read (see [The Dashboard](../the-dashboard.md)).
  The layouts give the section room for one space, so there it scrolls.
