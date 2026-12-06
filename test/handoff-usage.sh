# Tests for what a card's agents used, as `task log` gives it beside each
# step. Sourced by test/run.sh.

# What the hand-off areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/handoff.sh"

# --- what a card's agents used ----------------------------------------------

# Each agent's status line runs `usage record` with its card's words
# (reading, in helpers/agents.sh), which adds what the session's transcript
# says the model turns used to the cost file, and `task log` reads it back
# beside each row. The cases put the hand-offs in at set times on the first
# of January, write each turn into a transcript at a time between them
# (turn_line), and say when each session was first read (first_read).

# ABC-122's write-up, begun at ten: the row `task new` records, and the
# write-up agent's session s1, on the subscription or on the account $1,
# first read five seconds later, before its first turn.
written_up() {
  demo; make_store
  put 2026-01-01T10:00:00Z new done define
  reading ABC-122 write-up "${1:-subscription}" s1 0
  first_read s1 2026-01-01T10:00:05Z
}

# What a card's agents used in all: the tokens, as one total and as input,
# output, cache read and cache write, the share of what went in that was read
# from the cache, and the cost at API prices as Claude Code reported it, in
# the card's JSON and in words. A message written as three lines is one turn,
# and the turns of a subagent the agent started are counted. One call gives
# the totals of every card of the space.
case_log_gives_what_a_cards_agents_used() {
  written_up
  local t
  t=$(transcript s1)
  turn_line "$t" msg_a 2026-01-01T10:01:00Z 10 2000 300000 20000
  turn_line "$t" msg_a 2026-01-01T10:01:01Z 10 2000 300000 20000
  turn_line "$t" msg_a 2026-01-01T10:01:02Z 10 2000 300000 20000
  turn_line "$t" msg_b 2026-01-01T10:02:00Z 20 3000 320000 10000
  turn_line "$(subagent s1 x1)" msg_c 2026-01-01T10:02:30Z 5 500 0 13000
  turn_line "$(subagent s1 x1)" msg_d 2026-01-01T10:02:40Z 5 1500 13000 2000
  reading ABC-122 write-up subscription s1 1.091234
  put 2026-01-01T10:05:00Z define done plan
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
  j_holds '.spent.tokens == {total: 685040, input: 40, output: 7000, cache_read: 633000, cache_write: 45000,
    cache_share: 0.9336, short: "685k", text: "678k in (93% from cache), 7k out"}' \
    "the card's tokens are not those of its four turns, the subagent's two among them, each counted once" .spent.tokens
  j_holds '.spent.cost == {usd: 1.091234, spent: 0, kind: "api-prices", text: "≈$1.09 at API prices"}' \
    "the card's cost is not the one Claude Code reported for the session" .spent.cost
  j_is .spent.partial false
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero"
  log_has '^    in all: 678k in \(93% from cache\), 7k out, ≈\$1\.09 at API prices$'
  # Another card, whose build agent has used a little, and both in one call.
  put_for ABC-123 2026-01-01T09:00:00Z start done build
  reading ABC-123 build subscription s2 0
  first_read s2 2026-01-01T09:00:05Z
  turn_line "$(transcript s2)" msg_e 2026-01-01T09:10:00Z 100 900 0 1000
  reading ABC-123 build subscription s2 0.05
  out=$("$E" task log demo --json) || fail "task log --json with no card exited non-zero"
  j_holds '[.cards[] | select(.card == "ABC-122") | [.tokens.total, .tokens.short, .cost.text, .partial]]
    == [[685040, "685k", "≈$1.09 at API prices", false]]' "the list's JSON does not give ABC-122's total" .cards
  j_holds '[.cards[] | select(.card == "ABC-123") | [.tokens.total, .tokens.cache_share, .cost.usd, .cost.kind, .partial]]
    == [[2000, 0, 0.05, "api-prices", false]]' "the list's JSON does not give ABC-123's total" .cards
  out=$("$E" task log demo) || fail "task log with no card exited non-zero"
  log_has '^ABC-122 +define done, then plan +for [0-9]+d [0-9]{2}h, 685k tokens, ≈\$1\.09 at API prices$'
  log_has '^ABC-123 +started +for [0-9]+d [0-9]{2}h, 2k tokens, ≈\$0\.05 at API prices$'
}

# Each step's figures are those of the turns between the row before it and
# its own, so they show on the row recorded next, and the rows' figures and
# those of the step the card is in add up to the card's, in tokens and in
# millionths of a dollar. A step with no turn in it shows 0, as the start row
# does when the write-up agent said nothing more once the card was approved.
# A turn of the write-up agent after `task start` recorded its row counts on
# that row, not on the build.
case_log_gives_each_steps_figures() {
  written_up
  local w b i
  w=$(transcript s1) b=$(transcript s2)
  turn_line "$w" msg_w1 2026-01-01T10:01:00Z 10 100 1000 500
  reading ABC-122 write-up subscription s1 0.10
  put 2026-01-01T10:05:00Z define done plan
  turn_line "$w" msg_w2 2026-01-01T10:06:00Z 20 200 2000 0
  reading ABC-122 write-up subscription s1 0.25
  put 2026-01-01T10:10:00Z plan done breakdown
  turn_line "$w" msg_w3 2026-01-01T10:11:00Z 30 300 3000 0
  reading ABC-122 write-up subscription s1 0.40
  put 2026-01-01T10:12:00Z breakdown needs-human
  put 2026-01-01T10:20:00Z breakdown answered '' approve
  turn_line "$w" msg_w4 2026-01-01T10:20:30Z 40 400 4000 0
  reading ABC-122 write-up subscription s1 0.45
  put 2026-01-01T10:21:00Z breakdown done start
  put 2026-01-01T10:21:30Z start done build
  reading ABC-122 build subscription s2 0
  first_read s2 2026-01-01T10:21:35Z
  turn_line "$b" msg_b1 2026-01-01T10:30:00Z 60 600 6000 0
  reading ABC-122 build subscription s2 0.50
  put 2026-01-01T10:40:00Z build done review
  turn_line "$b" msg_b2 2026-01-01T10:41:00Z 70 700 7000 0
  reading ABC-122 build subscription s2 0.80
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
  j_holds '[.steps[] | .step + " " + .status] == ["new done", "define done", "plan done", "breakdown needs-human",
    "breakdown answered", "breakdown done", "start done", "build done"]' "the rows are not the eight put in" '[.steps[] | .step + " " + .status]'
  j_holds '[.steps[].tokens.total] == [0, 1610, 2220, 3330, 0, 4440, 0, 6660]' \
    "each turn's tokens are not on the row recorded next" '[.steps[].tokens.total]'
  j_holds '[.steps[].cost.usd] == [0, 0.1, 0.15, 0.15, 0, 0.05, 0, 0.5]' \
    "each reading's cost is not on the row recorded next" '[.steps[].cost.usd]'
  j_holds '.steps[1].tokens == {total: 1610, input: 10, output: 100, cache_read: 1000, cache_write: 500,
    cache_share: 0.6623, short: "2k", text: "2k in (66% from cache), 100 out"}' "the define row's tokens" '.steps[1].tokens'
  # The start row, with no turn before it, shows 0, not null.
  j_holds '.steps[6].step == "start" and .steps[6].tokens.total == 0 and .steps[6].tokens.text == "0 in (0% from cache), 0 out"
    and .steps[6].cost == {usd: 0, spent: 0, kind: "api-prices", text: "≈$0.00 at API prices"}' \
    "the start row does not show 0" '.steps[6]'
  j_holds '.current.step == "review" and .current.tokens.total == 7770 and .current.cost.usd == 0.3' \
    "the step the card is in does not show the turn since the latest row" .current
  # The rows and the step the card is in add up to the card's.
  j_holds '([.steps[].tokens, .current.tokens]) as $all | .spent.tokens as $sum
    | [("total", "input", "output", "cache_read", "cache_write") as $k | ($all | map(.[$k]) | add) == $sum[$k]] | all' \
    "the steps' tokens do not add up to the card's" '[.spent.tokens, [.steps[].tokens.total], .current.tokens.total]'
  j_holds '.spent.tokens.total == 26030 and ([.steps[].cost.usd, .current.cost.usd] | map(. * 1000000 | round) | add)
    == (.spent.cost.usd * 1000000 | round) and (.spent.cost.usd * 1000000 | round) == 1250000' \
    "the steps' costs do not add up to the card's, in millionths of a dollar" '[.spent.cost, [.steps[].cost.usd], .current.cost.usd]'
  j_is .spent.partial false
  # In words: a line under each row, then the step the card is in, then the card.
  local json=$out
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero"
  [ "$(printf '%s\n' "$out" | grep -c '^    tokens: ')" = 8 ] || fail "not one tokens line under each of the eight rows: $out"
  for i in 1 5 6 7; do
    printf '%s\n' "$out" | grep -qxF "    tokens: $(jq -r ".steps[$i].tokens.text + \", \" + .steps[$i].cost.text" <<< "$json")" ||
      fail "the log does not give row $i's figures as its JSON words them: $out"
  done
  log_has '^    tokens: 2k in \(66% from cache\), 100 out, ≈\$0\.10 at API prices$'
  log_has '^    so far in review: 7k in \(99% from cache\), 700 out, ≈\$0\.30 at API prices$'
  log_has '^    in all: 24k in \(97% from cache\), 2k out, ≈\$1\.25 at API prices$'
  case $out in *'not the whole card'* | *'not recorded'*) fail "says something is not recorded, though every step is: $out" ;; esac
  # The write-up agent says one thing more, after `task start` recorded its row.
  turn_line "$w" msg_w5 2026-01-01T10:22:00Z 50 500 5000 0
  reading ABC-122 write-up subscription s1 0.47
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
  j_holds '.steps[6].tokens.total == 5550 and .steps[6].cost.usd == 0.02 and .steps[7].tokens.total == 6660
    and .current.tokens.total == 7770 and .spent.tokens.total == 31580' \
    "the write-up agent's turn after the start row is not on that row" '[.steps[6].tokens, .steps[7].tokens.total, .current.tokens.total]'
}

# The refresh step is a step of its own, the first of the build phase.
# `task handoff` takes it as a step, done, asking and answered, and as what
# comes next. `task log` shows its row between the start row, which names it
# next, and the build step's, plain and with --json, with its own time and
# what its agent used: the turns of the build session, recorded as the build
# phase's. While it is under way the card is in it, with what it has used so
# far, also for a card whose write-up was not recorded.
case_log_shows_the_refresh_step_as_its_own() {
  demo
  local block b
  for block in 'step: refresh
status: done
next: build
summary: Nothing merged since the Plan was written touches it.' 'step: refresh
status: needs-human
question: Item 2 would have to change. Drop it?
options: drop it | build it as the card is | stop here' 'step: refresh
status: answered
answer: drop it' 'step: plan
status: done
next: refresh
summary: Planned.'; do
    hand "$block" >/dev/null || fail "task handoff refused: $block"
  done
  [ "$(q "select group_concat(step || ' ' || status || ' ' || coalesce(next, '-'), '|') from handoffs")" = \
    'refresh done build|refresh needs-human -|refresh answered -|plan done refresh' ] ||
    fail "the refresh step's hand-offs were not recorded as they were given: $(q 'select * from handoffs')"
  q 'delete from handoffs'
  # A card from its write-up to its build step, put in at set times, with the
  # write-up session s1 and the build session s2.
  put 2026-01-01T10:00:00Z new done define
  reading ABC-122 write-up subscription s1 0
  first_read s1 2026-01-01T10:00:05Z
  put 2026-01-01T10:05:00Z define done plan
  put 2026-01-01T10:10:00Z plan done breakdown
  put 2026-01-01T10:20:00Z breakdown done start
  put 2026-01-01T10:21:00Z start done refresh
  reading ABC-122 build subscription s2 0
  first_read s2 2026-01-01T10:21:05Z
  b=$(transcript s2)
  turn_line "$b" msg_r1 2026-01-01T10:23:00Z 10 100 1000 0
  reading ABC-122 build subscription s2 0.10
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
  j_holds '.current.step == "refresh" and .current.tokens.total == 1110 and .current.cost.usd == 0.1' \
    "the card is not in the refresh step while it is under way, with what it has used" .current
  put 2026-01-01T10:24:00Z refresh done build
  turn_line "$b" msg_b1 2026-01-01T10:30:00Z 20 200 2000 0
  reading ABC-122 build subscription s2 0.30
  put 2026-01-01T10:40:00Z build done review
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
  j_holds '[.steps[] | .step + " " + .status + " " + (.next // "-")] == ["new done define", "define done plan",
    "plan done breakdown", "breakdown done start", "start done refresh", "refresh done build", "build done review"]' \
    "the refresh row is not between the start row and the build step's" '[.steps[] | .step + " " + .status + " " + (.next // "-")]'
  j_holds '.steps[5] | .kind == "step" and .label == "refresh done" and .seconds == 180 and .took == "3m 00s"' \
    "the refresh row is not a step of its own, with its own time" '.steps[5]'
  j_holds '.steps[5].tokens.total == 1110 and .steps[5].cost.usd == 0.1 and .steps[6].tokens.total == 2220
    and .steps[6].cost.usd == 0.2 and .spent.partial == false' \
    "the refresh row's figures are not those of the build session's turns before it" '[.steps[5], .steps[6], .spent]'
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero"
  [ "$(printf '%s\n' "$out" | grep -Eo '^[0-9TZ:-]+  [a-z]+ +done, then [a-z]+' | awk '{ print $2 }' | tr '\n' ' ')" = \
    'new define plan breakdown start refresh build ' ] ||
    fail "the log's rows are not in order, with refresh between start and build: $out"
  log_has '  start +done, then refresh$'
  log_has '  refresh +done, then build +3m 00s$'
  log_has '  build +done, then review +16m 00s$'
  case $out in *'not recorded'* | *'not the whole card'*) fail "says something is not recorded, though every step is: $out" ;; esac
  # A card whose write-up was not recorded, in its refresh step: what its
  # build agent has used so far is the build phase's, and so recorded.
  put_for ABC-123 2026-01-01T09:00:00Z start done refresh
  reading ABC-123 build subscription s3 0
  first_read s3 2026-01-01T09:00:05Z
  turn_line "$(transcript s3)" msg_c1 2026-01-01T09:10:00Z 100 900 0 1000
  reading ABC-123 build subscription s3 0.05
  out=$("$E" task log demo ABC-123 --json) || fail "task log --json for ABC-123 exited non-zero"
  j_holds '.current.step == "refresh" and .current.tokens.total == 2000 and .spent.partial == false' \
    "what the build agent of a card in its refresh step has used is not recorded" '[.current, .spent]'
}

# The figures do not wait for a step to end: a turn with no hand-off after it
# shows at once, in the step the card is in and in the card's total. They are
# still given once the merge is recorded, when no step is under way and what
# the agent said after it is on the merge's row, and once Claude Code no
# longer keeps the transcripts.
case_log_gives_the_figures_as_the_agent_works_and_keeps_them() {
  demo; make_store
  put 2026-01-01T10:00:00Z start done build
  reading ABC-122 build subscription s2 0
  first_read s2 2026-01-01T10:00:05Z
  local b before
  b=$(transcript s2)
  turn_line "$b" msg_b1 2026-01-01T10:01:00Z 10 100 1000 500
  reading ABC-122 build subscription s2 0.20
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
  j_holds '.current == {step: "build", tokens: .spent.tokens, cost: .spent.cost} and .spent.tokens.total == 1610
    and .spent.cost.usd == 0.2 and .spent.partial == false and .steps[0].tokens.total == 0' \
    "a turn with no hand-off after it does not show at once" '[.current, .spent]'
  out=$("$E" task log demo --json) || fail "task log --json with no card exited non-zero"
  j_holds '[.cards[] | select(.card == "ABC-122") | [.tokens.total, .cost.usd]] == [[1610, 0.2]]' "the list does not show it at once" .cards
  turn_line "$(subagent s2 x1)" msg_b2 2026-01-01T10:02:00Z 20 200 2000 0
  reading ABC-122 build subscription s2 0.30
  put 2026-01-01T10:10:00Z build done review
  put 2026-01-01T10:15:00Z review done pr
  put 2026-01-01T10:16:00Z pr needs-human
  put 2026-01-01T10:30:00Z pr answered '' merged
  put 2026-01-01T10:30:10Z pr done merged
  # What the agent says once its merge is recorded counts on the merge's row.
  turn_line "$b" msg_b3 2026-01-01T10:31:00Z 30 300 3000 0
  reading ABC-122 build subscription s2 0.35
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
  j_is .state merged; j_is .current null
  j_holds '[.steps[].tokens.total] == [0, 3830, 0, 0, 0, 3330] and .spent.tokens.total == 7160
    and (.spent.cost.usd * 1000000 | round) == 350000 and .spent.partial == false' \
    "a merged card does not give its figures, with what was said after the merge on the merge's row" '[[.steps[].tokens.total], .spent]'
  before=$(jq -cS '[(.steps | map([.tokens, .cost])), .current, .spent]' <<< "$out")
  # Claude Code no longer keeps the transcripts, and the agent is read once more.
  rm -rf "$TMP/claude"
  reading ABC-122 build subscription s2 0.35
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero with the transcripts gone"
  [ "$(jq -cS '[(.steps | map([.tokens, .cost])), .current, .spent]' <<< "$out")" = "$before" ] ||
    fail "the figures changed once the transcripts were gone: $before became $(jq -cS '[(.steps | map([.tokens, .cost])), .current, .spent]' <<< "$out")"
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero"
  log_has '^    in all: 7k in \(91% from cache\), 600 out, ≈\$0\.35 at API prices$'
  case $out in *'so far in'*) fail "names a step under way on a merged card: $out" ;; esac
  out=$("$E" task log demo) || fail "task log with no card exited non-zero"
  log_has '^ABC-122 +merged +for [0-9]+d [0-9]{2}h, 7k tokens, ≈\$0\.35 at API prices$'
}

# Each cost says which it is, by the account its agent ran on: what the work
# would cost at API prices, on the subscription, or spend, on an API key. A
# card whose write-up ran on the subscription and whose build ran on a key
# has both, and so has a step whose session was continued on the other
# account. A step that used nothing says what its card's other steps say,
# and at API prices when they say both. `ocnus billing` changes none of it.
case_log_says_which_cost_each_is() {
  written_up
  turn_line "$(transcript s1)" msg_w1 2026-01-01T10:01:00Z 10 100 1000 500
  reading ABC-122 write-up subscription s1 1.09
  put 2026-01-01T10:05:00Z define done plan
  put 2026-01-01T10:06:00Z breakdown done start
  put 2026-01-01T10:07:00Z start done build
  reading ABC-122 build api s2 0
  first_read s2 2026-01-01T10:07:05Z
  local b before
  b=$(transcript s2)
  turn_line "$b" msg_b1 2026-01-01T10:08:00Z 10 100 1000 0
  reading ABC-122 build api s2 0.40
  put 2026-01-01T10:10:00Z build done review
  # Its session goes on, first on the key and then on the subscription.
  turn_line "$b" msg_b2 2026-01-01T10:11:00Z 10 100 1000 0
  reading ABC-122 build api s2 0.50
  turn_line "$b" msg_b3 2026-01-01T10:12:00Z 10 100 1000 0
  reading ABC-122 build subscription s2 0.75
  put 2026-01-01T10:15:00Z review done pr
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
  j_holds '[.steps[] | .step + " " + .cost.kind] == ["new api-prices", "define api-prices", "breakdown api-prices",
    "start api-prices", "build spend", "review both"]' "each row does not say which cost it is" '[.steps[] | .step + " " + .cost.kind]'
  j_holds '.steps[1].cost == {usd: 1.09, spent: 0, kind: "api-prices", text: "≈$1.09 at API prices"}' "the define row's cost" '.steps[1].cost'
  j_holds '.steps[4].cost == {usd: 0.4, spent: 0.4, kind: "spend", text: "$0.40 spent on the API key"}' "the build row's cost" '.steps[4].cost'
  j_holds '.steps[5].cost == {usd: 0.35, spent: 0.1, kind: "both", text: "≈$0.35 at API prices, $0.10 of it spent on the API key"}' \
    "the review row's cost" '.steps[5].cost'
  j_holds '.spent.cost == {usd: 1.84, spent: 0.5, kind: "both", text: "≈$1.84 at API prices, $0.50 of it spent on the API key"}' \
    "the card's cost" .spent.cost
  # Less the times of its Trace, whose step under way counts on to now.
  before=$(printf '%s' "$out" | jq -c "$TRACE_UNTIMED")
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero"
  log_has '^    tokens: 2k in \(66% from cache\), 100 out, ≈\$1\.09 at API prices$'
  log_has '^    tokens: 1k in \(99% from cache\), 100 out, \$0\.40 spent on the API key$'
  log_has '^    in all: .*, ≈\$1\.84 at API prices, \$0\.50 of it spent on the API key$'
  "$E" billing api >/dev/null || fail "billing api exited non-zero"
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero with billing on api"
  out=$(printf '%s' "$out" | jq -c "$TRACE_UNTIMED")
  [ "$out" = "$before" ] || fail "switching billing changed what the card's log gives: $before became $out"
  # A card whose agents all ran on a key: a step that used nothing says spend too.
  put_for ABC-123 2026-01-01T09:00:00Z start done build
  reading ABC-123 build api s3 0
  first_read s3 2026-01-01T09:00:05Z
  turn_line "$(transcript s3)" msg_k1 2026-01-01T09:10:00Z 100 900 0 1000
  reading ABC-123 build api s3 0.05
  out=$("$E" task log demo ABC-123 --json) || fail "task log --json exited non-zero"
  j_holds '.steps[0].cost == {usd: 0, spent: 0, kind: "spend", text: "$0.00 spent on the API key"}
    and .spent.cost == {usd: 0.05, spent: 0.05, kind: "spend", text: "$0.05 spent on the API key"}' \
    "a card whose agents ran on a key alone does not say spend" '[.steps[0].cost, .spent.cost]'
}

# Fail unless ABC-122, with its two rows and no session recorded, shows as
# not recorded: null figures on every row, for the step it is in and for the
# card, in its JSON and the list's, and said once in words. $1 says what the
# case is.
nothing_recorded() {
  out=$("$E" task log demo ABC-122 --json) || fail "$1: task log --json exited non-zero"
  j_holds '(.steps | length) == 2 and ([.steps[] | .tokens, .cost] | all(. == null))
    and ([.steps[] | has("tokens") and has("cost")] | all)' "$1: a row has figures" '[.steps[] | [.tokens, .cost]]'
  j_holds '.current == {step: "plan", tokens: null, cost: null} and .spent == null and has("spent")' \
    "$1: the card has figures" '[.current, .spent]'
  out=$("$E" task log demo ABC-122) || fail "$1: task log exited non-zero"
  [ "$(printf '%s\n' "$out" | grep -c 'tokens')" = 1 ] || fail "$1: the log does not speak of tokens once: $out"
  log_has '^    tokens: not recorded for this card$'
  case $out in *'in all'* | *'so far in'* | *' 0 in '*) fail "$1: the log gives a total for a card with none: $out" ;; esac
  out=$("$E" task log demo --json) || fail "$1: task log --json with no card exited non-zero"
  j_holds '[.cards[] | select(.card == "ABC-122") | [.tokens, .cost, .partial]] == [[null, null, true]]' \
    "$1: the list's JSON gives the card figures" .cards
  out=$("$E" task log demo) || fail "$1: task log with no card exited non-zero"
  log_has '^ABC-122 +define done, then plan +for [0-9]+d [0-9]{2}h, tokens not recorded$'
}

# A step or a card with no figures shows as not recorded, never as 0: a card
# whose agents ran before any session was recorded, with or without a cost
# file, and the write-up rows of a card whose build agent's session alone
# was recorded, whose total says it is not the whole card's.
case_log_says_when_figures_are_not_recorded() {
  demo; make_store
  put 2026-01-01T10:00:00Z new done define
  put 2026-01-01T10:05:00Z define done plan
  nothing_recorded 'no cost file'
  [ ! -e "$(cost_file)" ] || fail "reading the log made a cost file"
  # The build agent of another card is recorded, from its start on.
  put_for ABC-123 2026-01-01T09:00:00Z new done define
  put_for ABC-123 2026-01-01T09:05:00Z define done plan
  put_for ABC-123 2026-01-01T09:10:00Z plan done breakdown
  put_for ABC-123 2026-01-01T09:15:00Z breakdown done start
  put_for ABC-123 2026-01-01T09:20:00Z start done build
  reading ABC-123 build subscription s2 0
  first_read s2 2026-01-01T09:20:05Z
  turn_line "$(transcript s2)" msg_b1 2026-01-01T09:25:00Z 10 100 1000 500
  reading ABC-123 build subscription s2 0.20
  put_for ABC-123 2026-01-01T09:30:00Z build done review
  nothing_recorded "a cost file with another card's session alone"
  out=$("$E" task log demo ABC-123 --json) || fail "task log --json exited non-zero"
  j_holds '[.steps[] | .step + " " + (.tokens.total | tostring)] == ["new null", "define null", "plan null", "breakdown null",
    "start 0", "build 1610"]' "the write-up rows are not the only ones without figures" '[.steps[] | .step + " " + (.tokens.total | tostring)]'
  j_holds '[.steps[:4][] | .cost] == [null, null, null, null] and .current.tokens.total == 0
    and .spent.partial == true and .spent.tokens.total == 1610 and .spent.cost.usd == 0.2' \
    "the card's total is not the build's alone, marked as part of the card" '[.current, .spent]'
  out=$("$E" task log demo ABC-123) || fail "task log exited non-zero"
  [ "$(printf '%s\n' "$out" | grep -cx '    tokens: not recorded')" = 4 ] || fail "not four rows shown as not recorded: $out"
  log_has '^    in all: 2k in \(66% from cache\), 100 out, ≈\$0\.20 at API prices, not the whole card: 4 steps not recorded$'
  out=$("$E" task log demo --json) || fail "task log --json with no card exited non-zero"
  j_holds '[.cards[] | select(.card == "ABC-123") | [.tokens.total, .partial]] == [[1610, true]]' "the list's JSON for ABC-123" .cards
  out=$("$E" task log demo) || fail "task log with no card exited non-zero"
  log_has '^ABC-123 +build done, then review +for [0-9]+d [0-9]{2}h, 2k tokens, ≈\$0\.20 at API prices, not the whole card$'
}

# The question ocnus's watch asks about a card it could not start, and the
# human's answer to it, come between the write-up phase and the build phase,
# with no agent of their own. What the write-up agent said after the approval shows
# on the question's row, as it would on a start row, and every row of the
# card, and the step it is in, is recorded: the card's figures are whole.
case_log_gives_the_watchs_question_the_write_ups_figures() {
  written_up
  local w
  w=$(transcript s1)
  put 2026-01-01T10:05:00Z define done plan
  put 2026-01-01T10:10:00Z plan done breakdown
  put 2026-01-01T10:12:00Z breakdown done start
  turn_line "$w" msg_w1 2026-01-01T10:13:00Z 10 100 1000 0
  reading ABC-122 write-up subscription s1 0.10
  q "insert into handoffs (at, space, card, step, status, question, options)
    values ('2026-01-01T11:00:00Z', 'demo', 'ABC-122', 'start', 'needs-human', 'What should happen to ABC-122?',
      'remove the relation in Linear, then start ABC-122 with: ocnus task start demo ABC-122 | cancel ABC-122 in Linear');"
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
  j_holds '[.steps[] | .step + " " + .status] == ["new done", "define done", "plan done", "breakdown done", "start needs-human"]' \
    "the rows are not the five put in" '[.steps[] | .step + " " + .status]'
  j_holds '[.steps[].tokens.total] == [0, 0, 0, 0, 1110]' \
    "the write-up agent's turn after the approval is not on the question's row" '[.steps[].tokens]'
  j_holds '.current.step == "start" and .current.tokens.total == 0' "the step the card is in is not recorded" .current
  j_holds '.spent.partial == false and .spent.tokens.total == 1110' "the card's figures are not whole" .spent
  put 2026-01-01T11:30:00Z start answered '' 'cancel ABC-122 in Linear'
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero once answered"
  j_holds '[.steps[].tokens.total] == [0, 0, 0, 0, 1110, 0] and .spent.partial == false' \
    "the answer to the watch's question is not recorded" '[[.steps[].tokens], .spent]'
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero"
  case $out in *'not the whole card'* | *'not recorded'*) fail "says something is not recorded, though every row is: $out" ;; esac
}

# A research card's rows go by its research agent's session, which is
# recorded as a write-up session, so each row has its figures from the cost
# file: the turns before its question on the question's row, and those after
# the human's answer on its end. What the agent says once it has recorded
# the end counts on the end too, since its turn follows the answer, as the
# write-up agent's after `task start` counts on the row before it. The log
# shows the end as closed: as the end's row says it, as where the card
# stands, in its JSON, and in the space's list, and as the card's word,
# Closed. The card stands on no step then, and its agent's turn is over.
case_log_gives_a_research_cards_figures_and_its_end_as_closed() {
  demo; make_store
  local r
  r=$(transcript s1)
  put 2026-01-01T10:00:00Z new done research
  reading ABC-122 write-up subscription s1 0
  first_read s1 2026-01-01T10:00:05Z
  turn_line "$r" msg_r1 2026-01-01T10:05:00Z 10 100 1000 0
  reading ABC-122 write-up subscription s1 0.10
  put 2026-01-01T10:10:00Z research needs-human
  put 2026-01-01T10:20:00Z research answered '' 'close it'
  turn_line "$r" msg_r2 2026-01-01T10:21:00Z 20 200 2000 0
  reading ABC-122 write-up subscription s1 0.25
  put 2026-01-01T10:22:00Z research done merged
  turn_line "$r" msg_r3 2026-01-01T10:22:30Z 30 300 3000 0
  reading ABC-122 write-up subscription s1 0.40
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
  j_holds '[.steps[] | .step + " " + .status] == ["new done", "research needs-human", "research answered", "research done"]' \
    "the rows are not the four put in" '[.steps[] | .step + " " + .status]'
  j_holds '[.steps[].tokens.total] == [0, 1110, 0, 5550] and [.steps[].cost.usd * 1000000 | round] == [0, 100000, 0, 300000]' \
    "the research rows do not have the research agent's turns" '[.steps[] | [.tokens.total, .cost.usd]]'
  j_holds '.current == null and .spent.partial == false and .spent.tokens.total == 6660
    and (.spent.cost.usd * 1000000 | round) == 400000' \
    "the card's figures are not whole" '[.current, .spent]'
  j_holds '.state == "closed" and .word == "Closed" and .stand == null and .mark == null' \
    "the card is not shown as closed" '{state, word, stand, mark}'
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero"
  log_has '^2026-01-01T10:00:00Z  new +done, then research$'
  log_has '^2026-01-01T10:22:00Z  research +done, then closed +2m 00s$'
  log_has '^    in all: 6k in \(99% from cache\), 600 out, ≈\$0\.40 at API prices$'
  case $out in *merged*) fail "the log says merged for a research card: $out" ;; esac
  out=$("$E" task log demo --json) || fail "task log --json with no card exited non-zero"
  j_holds '[.cards[] | select(.card == "ABC-122") | [.state, .stand, .word]] == [["closed", null, null]]' \
    "the list's JSON does not show the card as closed" .cards
  out=$("$E" task log demo) || fail "task log with no card exited non-zero"
  log_has '^ABC-122 +closed +for [0-9]+d [0-9]{2}h, 7k tokens, ≈\$0\.40 at API prices$'
}

# A card the human closes as done during its write-up has its figures as a
# research card's: the turns before the question on the question's row, and
# those after the human's answer on the end. What the agent says once it
# has recorded the end counts on the end too, since its turn follows the
# answer. The log shows the end as closed, and the card's figures are whole.
# Before this change that last turn followed the end and was on no row.
case_log_gives_a_closed_write_up_cards_figures() {
  demo; make_store
  local w
  w=$(transcript s1)
  put 2026-01-01T10:00:00Z new done define
  reading ABC-122 write-up subscription s1 0
  first_read s1 2026-01-01T10:00:05Z
  put 2026-01-01T10:01:00Z define done plan
  turn_line "$w" msg_w1 2026-01-01T10:05:00Z 10 100 1000 0
  reading ABC-122 write-up subscription s1 0.10
  put 2026-01-01T10:10:00Z plan needs-human
  put 2026-01-01T10:20:00Z plan answered '' 'it is done: close it'
  turn_line "$w" msg_w2 2026-01-01T10:21:00Z 20 200 2000 0
  reading ABC-122 write-up subscription s1 0.25
  put 2026-01-01T10:22:00Z plan done merged
  turn_line "$w" msg_w3 2026-01-01T10:22:30Z 30 300 3000 0
  reading ABC-122 write-up subscription s1 0.40
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
  j_holds '[.steps[] | .step + " " + .status] == ["new done", "define done", "plan needs-human", "plan answered", "plan done"]' \
    "the rows are not the five put in" '[.steps[] | .step + " " + .status]'
  j_holds '[.steps[].tokens.total] == [0, 0, 1110, 0, 5550] and [.steps[].cost.usd * 1000000 | round] == [0, 0, 100000, 0, 300000]' \
    "the plan rows do not have the write-up agent's turns" '[.steps[] | [.tokens.total, .cost.usd]]'
  j_holds '.current == null and .spent.partial == false and .spent.tokens.total == 6660
    and (.spent.cost.usd * 1000000 | round) == 400000' \
    "the card's figures are not whole" '[.current, .spent]'
  j_holds '.state == "closed" and .word == "Closed" and .stand == null and .mark == null' \
    "the card is not shown as closed" '{state, word, stand, mark}'
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero"
  log_has '^2026-01-01T10:22:00Z  plan +done, then closed +2m 00s$'
  log_has '^    in all: 6k in \(99% from cache\), 600 out, ≈\$0\.40 at API prices$'
  case $out in *merged*) fail "the log says merged for a card closed during its write-up: $out" ;; esac
}

# A quick card's rows go by its write-up agent's session, as a write-up's
# rows do, so each has its figures from the cost file: the turns before its
# question on the question's row, and those after the human's answer on the
# approval. What the agent says once the approval is recorded, as it runs
# task start, is the step the card is in, start, as after breakdown's
# approval. task log lists the quick question with its options, the human's
# answer and quick done, then start, and no line saying the setting approved
# the card: the human did, with their answer.
case_log_gives_a_quick_cards_figures_and_the_humans_approval() {
  demo; make_store
  local w
  w=$(transcript s1)
  put 2026-01-01T10:00:00Z new done quick
  reading ABC-122 write-up subscription s1 0
  first_read s1 2026-01-01T10:00:05Z
  turn_line "$w" msg_q1 2026-01-01T10:05:00Z 10 100 1000 0
  reading ABC-122 write-up subscription s1 0.10
  q "insert into handoffs (at, space, card, step, status, summary, question, options)
    values ('2026-01-01T10:10:00Z', 'demo', 'ABC-122', 'quick', 'needs-human', 'fix, one line.',
      'Approve ABC-122 on the quick path, and start its build phase?',
      'approve and start | take the full write-up instead | change something');"
  put 2026-01-01T10:20:00Z quick answered '' 'approve and start'
  turn_line "$w" msg_q2 2026-01-01T10:21:00Z 20 200 2000 0
  reading ABC-122 write-up subscription s1 0.25
  put 2026-01-01T10:22:00Z quick done start
  turn_line "$w" msg_q3 2026-01-01T10:22:30Z 30 300 3000 0
  reading ABC-122 write-up subscription s1 0.40
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
  j_holds '[.steps[] | .step + " " + .status] == ["new done", "quick needs-human", "quick answered", "quick done"]' \
    "the rows are not the four put in" '[.steps[] | .step + " " + .status]'
  j_holds '[.steps[].tokens.total] == [0, 1110, 0, 2220] and [.steps[].cost.usd * 1000000 | round] == [0, 100000, 0, 150000]' \
    "the quick rows do not have the write-up agent's turns" '[.steps[] | [.tokens.total, .cost.usd]]'
  j_holds '.current.step == "start" and .current.tokens.total == 3330' \
    "the turns after the approval are not the step the card is in" .current
  j_holds '.spent.partial == false and .spent.tokens.total == 6660 and (.spent.cost.usd * 1000000 | round) == 400000' \
    "the card's figures are not whole" .spent
  j_holds '[.steps[].approved] == [null, null, null, null]' "a row says the setting approved the card" '[.steps[].approved]'
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero"
  log_has '^2026-01-01T10:00:00Z  new +done, then quick$'
  log_has '^2026-01-01T10:10:00Z  quick +needs-human +10m 00s$'
  log_has '^    question: Approve ABC-122 on the quick path, and start its build phase\?$'
  log_has '^    options: approve and start \| take the full write-up instead \| change something$'
  log_has '^2026-01-01T10:20:00Z  quick +answered +waited 10m 00s$'
  log_has '^    answer: approve and start$'
  log_has '^2026-01-01T10:22:00Z  quick +done, then start +2m 00s$'
  log_has '^    so far in start: 3k in \(99% from cache\), 300 out'
  case $out in *'approved:'* | *'not recorded'* | *'not the whole card'*) fail "the log shows the setting's approval, or figures not recorded: $out" ;; esac
}
