# The `usage` mod

The Usage section, above Memory and CPU, and as small: how much of your Claude subscription's five-hour and weekly usage limits is used, as a percentage and a bar each, and when each resets, as the agents ocnus starts last read them.
See [The Usage section](#the-usage-section).

## The Usage section

On the `default` layout, the Usage section sits in the sidebar above Memory and CPU, and is as small: how much of your Claude subscription's usage limits is used, and when each resets, so you can pace the agents without leaving Herdr.

```sh
ocnus usage [--json]
```

- **Two rows, one for each limit**: `5-hour` and `Weekly`, each with how much of it is used, as a percentage and a bar, and when it resets, in this machine's time: the clock alone on the same day, as `3:40pm`, the weekday too within six days, as `Tue 9am`, and the date further away.
  A bar changes colour from 75% used, and again from 90%.
- **The reading comes from the agents ocnus starts.**
  Claude Code hands a status line command the subscription's limits each time it updates the status line, which it does as the agent works.
  On either account, `task new` and `task build` start `claude` with a `statusLine` in `--settings=` that runs `ocnus usage record <space> <card> <phase> <account>`, which saves the two limits, and when it read them, to `~/.config/ocnus/usage.json`, and adds what the session has used to `~/.config/ocnus/cost.db`, as that card's, for `task log` (see [Hand-offs](../hand-offs/usage-per-step.md)).
  The account is what billing is on as the agent starts.
  It prints nothing, so the agents' status line is blank, and it takes the place of a status line of your own in those agents alone.
  A status line with no limits in it, as before an agent's first answer or on an API key, leaves the last reading as it was.
  It sets no `refreshInterval`: a timer would save an idle agent's old limits as a new reading.
  The Brainstorm chat's status line runs `ocnus usage record` with nothing after it, which saves the limits alone, since the chat has no card (see [Tasks: the Brainstorm chat](../../../guide/tasks/the-brainstorm-chat.md)).
- **What a session used is counted from its transcript.**
  Each time, `usage record` reads the whole lines Claude Code has added to the session's transcript since the last time, and to its subagents' transcripts, and counts each model turn's input, output, cache read and cache write tokens once, whatever number of lines its message was written on.
  The cost is the rise in `cost.total_cost_usd`, which Claude Code hands it with the limits.
  A session's first reading counts nothing it did before, as when it was continued or copied.
  A reading is saved whole, in one transaction, and only when no other reading of the session was saved since it began.
  Without `jq` or `sqlite3`, or when the file cannot be written, nothing is recorded and the agent works as before.
- **So it is as fresh as the last turn of an agent ocnus started**, and matches Claude Code's own `/usage` then.
  While no agent works it ages: a reading older than ten minutes says how old it is, as `read 12m ago`, and a limit whose reset has passed since shows no number, and when it reset.
  Claude Code sessions you start yourself are not read, since their settings are your own.
- **With no reading, one line says so** in place of the numbers: no reading yet, as before the first agent on the subscription has answered, a file that cannot be read, or both limits reset since the last reading.
  The rest of the sidebar works as before.
- **On `api` there is none**: an agent on an Anthropic API key has no usage limits to hand its `statusLine`, so the section keeps the last reading, ageing.
  `ocnus usage` says billing is on the API, and what the agents ocnus started on an API key have spent: today, from midnight, with the card that has spent the most today and how much, and this week, from Monday at midnight, both in this machine's time, with how many cards the week's spend is for and how many of them have merged, their latest hand-off `done` with `merged` next.
  It goes by the day each reading was saved on.
  Work an agent did on the subscription is in none of it.
  The section does not show it.
- **It reads every 30 seconds** while the window can be seen, with `ocnus usage --json`, and works nothing out itself: each reset time, the reading's age and the line to show with no numbers come from the command.
  When `ocnus` is not on Herdr's `PATH`, it runs the copy the mod is linked from.
  `--json` prints one line for programs: `{"file":"…/usage.json","read_at":…,"age":"3m","stale":false,"five_hour":{"used":42,"resets_at":…,"reset":false,"resets":"3:40pm"},"seven_day":{…},"note":null,"spend":null}`.
  `spend` is null on the subscription, and on `api` `{"today":{"usd","text","top":{"space","card","usd","text"}},"week":{"usd","text","from","cards","merged"}}`, where `top` is null with nothing spent today and `from` is Monday's date.
- **It needs `jq`.**
  Without it `ocnus usage` stops and says so, and an agent's `usage record` saves nothing.
- **In a worktree**, `./cli/ocnus usage`, alone or with `--json`, reads as the installed copy does, the cost file attached read-only; `usage record` is refused, with an agent's words or without.
