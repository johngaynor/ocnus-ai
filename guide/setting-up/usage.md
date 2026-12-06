# Setting up a machine: usage

On the subscription, the Usage section, above Memory and CPU in the `default` layout's sidebar, shows how much of your Claude subscription's five-hour and weekly usage limits is used, as a percentage and a bar each, and when each resets.

```sh
ocnus usage          # say the same in words (--json for programs, which the section reads every 30 seconds)
```

The reading comes from the agents ocnus starts.
On either account, `claude` starts with a `statusLine` in `--settings=` that runs `ocnus usage record` with the agent's space, card, phase and account.
It saves the limits Claude Code hands it to `~/.config/ocnus/usage.json`, adds what the agent's session has used to `~/.config/ocnus/cost.db` for `task log` (see [Tasks: `task log`](../tasks/task-log.md)), and prints nothing, so the agents' status line is blank.
An agent on `api` has no limits to hand it, so the reading is as fresh as the last turn of an agent on the subscription.
Older than ten minutes, it says how old it is, and a limit whose reset has passed since shows no number.
With no reading, or one that cannot be read, the section shows one line saying so.
Claude Code sessions you start yourself are not read.
See [herdr/guide/mods/usage.md](../../herdr/guide/mods/usage.md#the-usage-section).

With billing on `api`, `ocnus usage` also says what the agents ocnus started on an Anthropic API key have spent: today, from midnight, with the card that has spent the most today, and this week, from Monday at midnight, with how many cards that is for and how many of them have merged, both in this machine's time.
A card you closed before it was built, during its write-up or for research, counts among the cards but not among those that have merged:

```
Spent on the API key today: $4.45, most of it on ABC-1 in my-space ($3.10)
Spent on the API key this week, from Monday 2026-11-30: $6.95, on 5 cards, 1 of them merged
```

It is the cost Claude Code reports for each agent's session, added up by the day each part of it was recorded.
Work an agent did on the subscription is in none of it, and on the subscription `usage` gives no spend.
`--json` gives it as `spend`, which is `null` on the subscription.
