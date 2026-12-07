# Recording the host: `host report --card`

`ocnus host report --card <space> <card> --json` gives what the host recorded while each of a card's steps ran, as one line of JSON for a program, such as one that draws the CPU under a card's timeline, so that a slow step can be set beside how busy the host was then.
The report in words takes no card, and this form takes no period.
At the top of the JSON:

| Key | What it holds |
|---|---|
| `space`, `card` | The space and the card asked for, the card ID in upper case |
| `recording` | `true` while recording is on, `false` while it is off |
| `steps` | Each time the card was in a step, oldest first; `[]` for a card with no hand-offs |

Each of the `steps`:

| Key | What it holds |
|---|---|
| `run` | Which run of the card it is in, as `task log --json` numbers them: each `task new` starts one |
| `step` | The step's name, such as `plan` |
| `start`, `end` | When the card came into the step and when it left it, in UTC, in the form of `at` in `task log --json`, as `2026-11-29T09:10:00Z`; for the step the card is in now, `end` is now |
| `seconds` | The seconds from `start` to `end`, the time the step waited on you included |
| `open` | `true` for the step the card is in now, `false` for one that has ended |
| `readings` | How many readings have seconds inside the step; `0` when none was taken in it |
| `recorded` | How many of the step's seconds those readings cover; the rest of `seconds` has no reading |
| `points` | The readings, oldest first, 60 at most; `[]` when there are none |

Each of a step's `points`:

| Key | What it holds |
|---|---|
| `start`, `end` | The time the point stands for, in UTC: a reading's own, as far as it is inside the step, or, in a step that is thinned, one of the step's 60 equal parts |
| `seconds` | The recorded seconds the point stands for: the reading's seconds inside the step, or, in a step that is thinned, those of every reading in the part |
| `cpu_busy` | The share of all cores' time that was busy, as a percentage to one decimal, from the readings' `cpu_busy` |
| `mem_used_mb` | The memory used, in MB, from the readings' `mem_used_mb` |
| `mem_pressure` | `normal`, `warning` or `critical`, from the readings' `mem_pressure` |

- **A step** is each time the card was in it: hand-offs of one step in a row, from the hand-off before the first of them to the last.
  They are the times `task log` gives, from the same view of the hand-offs, so the two cannot disagree, and the time the step waited on you is inside it.
  A card that went from its build step to its review step and back has two entries for its build step.
  `task new` and `task start` take no time in `task log`, so they have no entry, and the time between your approval and `task start` is in no step.
- **The step the card is in now** runs to now and is `open`, with its readings so far.
  It is the step whose question waits on you or was just answered, or the step the latest hand-off names as next, when an agent runs it: `task new` names define, and `task start` the refresh step.
  A card that is approved and not yet started, one whose step failed, and one whose pull requests have merged are in no step, so none of their steps is open.
- **The figures are the whole host's**, as each reading holds them, and not the card's own share: another card's test run that kept the CPU busy shows in this card's step too.
  A reading that starts before the step or ends after it counts only for its seconds inside the step, as the report counts a reading in a period, so a reading that two steps share is in both.
- **A step with 60 readings or fewer** comes back reading by reading, a point each.
- **A step with more is thinned** to 60 points at most.
  Its time is cut into 60 equal parts, to the second, and each part with a reading in it gives one point, with the part as its `start` and `end`.
  Its `cpu_busy` and `mem_used_mb` are the average over the part's recorded seconds, each reading counted for its seconds in the part, and its `mem_pressure` is the worst in it.
  Every reading counts toward a point and none is dropped: the points' `seconds` add up to the step's `recorded`.
  A reading that two parts share counts toward each, for its seconds in it.
- **Time with no reading has no point**, so it is never given as idle or as 0.
  In a step given reading by reading, the time between two readings that do not meet has no point.
  In a thinned step, a part with no reading gives no point, and one recorded for some of its seconds says how many in its `seconds`.
  A step with no reading at all, such as one from before recording was turned on, has `readings` 0, `recorded` 0 and no points.
  A figure that no reading in a point had is `null`, never 0.
- **With recording off**, `recording` is `false`, and the steps are still listed, each with no readings, since `host off` deleted them.
  Either way it is JSON a program can read, so it can show "not recorded" in place of an empty chart: for a card when `recording` is `false`, for a step with `readings` 0, and for the time between two points.
- **At any point in a card's life.**
  The steps come from the hand-offs and the readings alone, so the form answers while a step is under way, and after the card's pull requests have merged and its task is finished, for as long as the readings are kept: 90 days.
  A card with no hand-offs is not refused: it has no steps, as in `task log --json`.
- **A request it cannot make sense of is refused**, with a message on stderr that says what was wrong, exit 1 and nothing on stdout, so that a program never reads words as JSON: `--card` without a space and a card, `--card` without `--json`, `--json` without `--card`, a period or any other word beside them, a space that does not exist, a card that is not a card ID, and hand-offs or readings that cannot be read.

Its one line, cut short and set out over several: a define step given reading by reading, a build step of an hour thinned to parts of a minute, with 3 minutes of it not recorded, and a review step under way with no reading yet.

```
{"space":"my-space","card":"LAB-150","recording":true,"steps":[
 {"run":1,"step":"define","start":"2026-11-29T09:00:00Z","end":"2026-11-29T09:00:40Z","seconds":40,"open":false,"readings":4,"recorded":40,"points":[
  {"start":"2026-11-29T09:00:00Z","end":"2026-11-29T09:00:10Z","seconds":10,"cpu_busy":35.5,"mem_used_mb":11803,"mem_pressure":"normal"},
  {"start":"2026-11-29T09:00:10Z","end":"2026-11-29T09:00:20Z","seconds":10,"cpu_busy":39.8,"mem_used_mb":11806,"mem_pressure":"normal"},
  ...]},
 ...
 {"run":1,"step":"build","start":"2026-11-29T09:10:00Z","end":"2026-11-29T10:10:00Z","seconds":3600,"open":false,"readings":341,"recorded":3410,"points":[
  ...
  {"start":"2026-11-29T09:34:00Z","end":"2026-11-29T09:35:00Z","seconds":60,"cpu_busy":75.0,"mem_used_mb":12748,"mem_pressure":"normal"},
  {"start":"2026-11-29T09:38:00Z","end":"2026-11-29T09:39:00Z","seconds":60,"cpu_busy":91.8,"mem_used_mb":13904,"mem_pressure":"warning"},
  ...
  {"start":"2026-11-29T10:09:00Z","end":"2026-11-29T10:10:00Z","seconds":50,"cpu_busy":92.2,"mem_used_mb":14089,"mem_pressure":"warning"}]},
 {"run":1,"step":"review","start":"2026-11-29T10:10:00Z","end":"2026-11-29T12:00:00Z","seconds":6600,"open":true,"readings":0,"recorded":0,"points":[]}]}
```
