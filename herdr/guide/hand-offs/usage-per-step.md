# Hand-offs: what each step used

- **`task log` says what each step's agents used,** in tokens and in dollars, from `~/.config/ocnus/cost.db`, which each agent's status line adds to as it works (see [The Usage section](../mods/usage.md#the-usage-section)).
  Under each row of a card's log is a `tokens:` line: what its agents used in the step that row ended, the turns after the row before it, as `378k in (88% from cache), 42k out, ≈$1.09 at API prices`, or `not recorded`.
  Then come `so far in <step>:`, what the step the card is in has used since its latest row, and `in all:`, the card's total, which says `not the whole card` and how many steps are not recorded when it leaves one out.
  A card with nothing recorded says `tokens: not recorded for this card` once.
  The list gives each card's total after its time, as `685k tokens, ≈$1.09 at API prices`, or `tokens not recorded`.
  - **`--json` gives each of `steps` a `tokens` and a `cost`**, each null when not recorded.
    `tokens` is `{"total", "input", "output", "cache_read", "cache_write", "cache_share", "short", "text"}`: `total` is the four added, `cache_share` the cache read over the input, cache read and cache write together, from 0 to 1, `short` as `420k` or `1.2M`, and `text` as `378k in (88% from cache), 42k out`.
    `cost` is `{"usd", "spent", "kind", "text"}`: `usd` is the cost Claude Code reported, at API prices, `spent` the part of it from sessions on an Anthropic API key, `kind` `api-prices`, `spend` or `both`, and `text` `≈$1.09 at API prices`, `$1.09 spent on the API key`, or `≈$1.09 at API prices, $0.40 of it spent on the API key`.
    Which it is goes by the account each agent ran on, not by what `ocnus billing` says now.
    A step that used nothing says what the card's other steps say.
  - **The card's view adds `current` and `spent`.**
    `current` is `{"step", "tokens", "cost"}`: what the step the card is in has used since the latest row, null once the card has merged.
    `spent` is `{"tokens", "cost", "partial"}`: the rows' and `current`'s figures added, null when none is recorded, with `partial` true when a row or `current` is not recorded.
    The rows and `current` add up to `spent`, in tokens and in millionths of a dollar.
    Each of the list's `cards` has `tokens`, `cost` and `partial`, that same total, from one query for the space.
  - **Which rows are recorded.**
    A row's figures are recorded when a session of its phase had its first reading in the row's run and no later than the row: the build phase's for `refresh`, `build`, `review` and `pr` rows, the write-up phase's for `define`, `plan`, `breakdown` and `research` rows.
    A `new` or `start` row goes by the row after it.
    So a step whose agent ran before this version shows as not recorded, never as 0.
    The write-up agent's turns after `task start` has recorded its row count on that row, and the build phase's agent's turns after its merge is recorded count on the merge's row.
    A research card's agent's turns after its end is recorded count on the end's row the same way, and so do the write-up agent's after the end of a card you closed at define, plan or breakdown (see [Hand-offs: cards closed before they are built](closed-cards.md)).
  - **The figures stay.**
    They are sums, by session, by the hand-off each turn came after, by day and by account, so they are still given once the card has merged, its task is finished and Claude Code no longer keeps the session's transcript.
    `task log` attaches the file read-only, in a worktree's copy too, and without it every row is not recorded.
