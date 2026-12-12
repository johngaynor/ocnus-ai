# Tests for the moves Linear refuses: a move of a card's status that a
# hand-off, `task start` or ocnus's watch makes, and that Linear refuses for
# its rate limit or an error that may pass, is kept on this machine, and
# ocnus's watch makes it once Linear can be asked, unless a newer change in
# Linear has overtaken it (linear-kept.sh). No case reaches Linear: a
# stand-in curl answers from canned files (stub_linear, in
# helpers/linear.sh). Sourced by test/run.sh.

# What the Linear areas share, for what a question to Linear costs.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/linear.sh"
# What the hand-off areas share, for the blocks a case records.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/handoff.sh"
# What the task areas share, for a task started and ocnus's watch.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/task.sh"

# The zone the cases read a time in: three hours ahead of UTC, so that a
# time said in UTC is wrong in it.
KEPT_ZONE=ZZZ-3
KEPT_OFFSET=10800
# What Linear says as it refuses a request for its rate limit, at HTTP
# status 429.
TOO_MANY='{"errors":[{"message":"Rate limit exceeded. Only 2500 requests are allowed per 1 hour."}]}'

# Linear refuses its call $1 for its rate limit, at HTTP status 429, with
# headers that say its requests reset at $2, in seconds since the epoch.
refused_at() {
  printf '%s\n' "$TOO_MANY" > "$TMP/linear/$1.json"
  linear_status_at "$1" 429
  linear_headers_at "$1" 'x-ratelimit-requests-remaining: 0' "x-ratelimit-requests-reset: ${2}000"
}

# The time $1, in seconds since the epoch, as ocnus says it in KEPT_ZONE:
# HH:MM, rounded up to the minute.
kept_clock() {
  local t=$(( ($1 + 59) / 60 * 60 + KEPT_OFFSET ))
  printf '%02d:%02d' $(( t % 86400 / 3600 )) $(( t % 3600 / 60 ))
}

# Forget what Linear was asked and answered, and its rate limit, for the next
# row of a case.
linear_forgotten() {
  rm -rf "$TMP/linear" "$TMP/curl-calls.log" "$TMP/curl-stdin.log" "$HOME/.config/ocnus/linear"
  mkdir -p "$TMP/linear"
}

# A move refused for Linear's rate limit, or for an error that may pass, is
# kept, wherever it is made: at a hand-off's merge, at the approval, at
# `task start` and at the merge ocnus's watch records. The kept move is a
# row of the store, so it outlives the command and a restart of ocnus's
# watch, due at the limit's reset, or a minute on after an error that may
# pass: Linear out of reach, an answer at HTTP status 5xx, or an empty one.
# The flags of the row it was kept for say it is kept, why, and when the
# watch makes it, in place of "was not moved". No command waits for the
# limit to reset, and none asks Linear again once it refused: one call for
# the move. A refusal for good keeps nothing, and the flags name why, as
# before. Each row: the path, what Linear did, the card moved and where to,
# then why the move is kept, or none. Before this change, every such move
# was a flag and nothing more, and was never made.
KEPT_ROWS='merge|limit|ABC-122|merged|limit
approval|limit|ABC-123|approved|limit
start|limit|ABC-2|started|limit
watch|limit|ABC-1|merged|limit
approval|out of reach|ABC-124|approved|passing
approval|502|ABC-125|approved|passing
approval|empty|ABC-126|approved|passing
approval|not found|ABC-127|approved|none'
case_a_move_linear_refused_is_kept() {
  export TZ=$KEPT_ZONE
  merges_demo api
  herdr_as stopped
  local path refusal card to why reset id flags calls out want said before after due
  while IFS='|' read -r path refusal card to why; do
    linear_forgotten
    reset=$(( $(date +%s) + 1500 ))
    case $refusal in
      limit) if [ "$path" = start ]; then refused_at 2 "$reset"; else refused_at 1 "$reset"; fi ;;
      'out of reach') echo 6 > "$TMP/linear/exit" ;;
      502) linear_answers '{"errors":[{"message":"Bad gateway"}]}'; linear_status_at 1 502 ;;
      empty) printf '\n' > "$TMP/linear/1.json" ;;
      'not found') linear_answers "$NO_SUCH_CARD"; linear_status_at 1 400 ;;
    esac
    calls=1
    before=$(date +%s)
    case $path in
      merge | approval)
        local block=$MERGE_BLOCK
        [ "$path" = merge ] || block=$APPROVE_BLOCK
        out=$(printf '%s\n' "$block" | "$E" task handoff demo "$card" 2>&1) || fail "$path, $refusal: task handoff exited non-zero: $out" ;;
      start)
        printf '%s\n' "$(card_answer "$card" Y feat)" > "$TMP/linear/1.json"
        out=$("$E" task start demo "$card" 2>&1) || fail "$path, $refusal: task start exited non-zero: $out"
        calls=2 ;;
      watch)
        gh_answers api "$(pr_answer MERGED "$API_PR" 600)"
        merges --once
        [ "$MERGES_CODE" = 0 ] || fail "$path, $refusal: the pass exited $MERGES_CODE: $MERGES_OUT"
        out=$MERGES_OUT ;;
    esac
    after=$(date +%s)
    id=$(store_q "select max(id) from handoffs where card = '$card'")
    flags=$(store_q "select coalesce(flags, '') from handoffs where id = $id")
    [ "$(curl_count)" = "$calls" ] || fail "$path, $refusal: asked Linear $(curl_count) times, not $calls: $(curl_calls)"
    if [ "$why" = none ]; then
      [ -z "$(kept_rows | grep -F "|$card|")" ] || fail "$path, $refusal: kept a move refused for good: $(kept_rows)"
      [ "$flags" = "$card was not moved in Linear: Linear answered with an error: Entity not found: Issue" ] ||
        fail "$path, $refusal: the flags do not name why the card was not moved: $flags"
      continue
    fi
    due=$reset
    [ "$why" = limit ] || due=$(kept_rows | grep -F "|$card|" | cut -d '|' -f 8)
    [ "$(kept_rows | grep -F "|$card|")" = "demo|$card|$id|move|$to|$why|1|$due|kept" ] ||
      fail "$path, $refusal: did not keep the move: $(kept_rows)"
    [ "$why" = limit ] || { [ "$due" -ge $((before + 60)) ] && [ "$due" -le $((after + 60)) ]; } ||
      fail "$path, $refusal: the move is not due a minute on: $due"
    case $refusal in
      limit) said="Linear's rate limit was reached" ;;
      'out of reach') said='could not reach Linear (curl: (6) Could not resolve host: api.linear.app)' ;;
      502) said='Linear answered with an error: Bad gateway' ;;
      empty) said="Linear's answer was empty, with HTTP status 200" ;;
    esac
    want="$card's move ($to) is kept: $said; ocnus's watch makes it at $(kept_clock "$due")"
    case $out in *"$want"*) ;; *) fail "$path, $refusal: did not say the move is kept, '$want': $out" ;; esac
    case $out in *"was not moved"*) fail "$path, $refusal: said the card was not moved, though its move is kept: $out" ;; esac
    case $flags in *"$want"*) ;; *) fail "$path, $refusal: the row's flags do not say the move is kept: $flags" ;; esac
  done <<< "$KEPT_ROWS"
}

# A kept move is made once it is due, unless a newer change in Linear has
# overtaken it, and a move that fails for good is not tried again. Before
# each, the watch reads the card's history: a change of its status since the
# move was kept, as when the human moved it, drops the move, and the flags of
# the row it was kept for name it as dropped. Changes before it, or of
# something else, make it. A move Linear says has no card is marked failed,
# its flags name why, and the next pass asks Linear nothing. Each row: the
# card's history, by the seconds from when the move was kept and the status
# it went to, then what becomes of the move. No case read a card's history
# before this change.
KEPT_ENDS='changed after|30 s-review|dropped
changed before|-30 s-review -10 -|made
gone|-|failed'
case_a_kept_move_is_dropped_when_overtaken_or_failed_for_good() {
  export TZ=$KEPT_ZONE
  demo
  stub_gh
  local row history end at id flags want
  while IFS='|' read -r row history end; do
    linear_forgotten
    store_q "delete from handoffs where card = 'ABC-122'; delete from linear_writes;" >/dev/null
    linear_for_moves
    linear_limited $(( $(date +%s) + 600 ))
    hand "$MERGE_BLOCK" >/dev/null 2>"$TMP/err" || fail "$row: task handoff exited non-zero: $(cat "$TMP/err")"
    id=$(q "select max(id) from handoffs where card = 'ABC-122'")
    # The reset has come.
    linear_limited $(( $(date +%s) - 1 ))
    store_q "update linear_writes set due = due - 700;" >/dev/null
    at=$(store_q "select strftime('%s', at) from linear_writes")
    # shellcheck disable=SC2086
    set -- $history
    local entries=()
    while [ "$#" -ge 2 ]; do entries+=("$((at + $1))" "$2"); shift 2; done
    case $end in
      failed) linear_answers "$(history_answer ABC-122)" "$NO_SUCH_CARD"; linear_status_at 2 400 ;;
      *) linear_answers "$(history_answer ABC-122 ${entries[@]+"${entries[@]}"})" \
           "$(move_answer ABC-122 'In Review')" "$(moved_answer Done)" ;;
    esac
    merges --once
    [ "$MERGES_CODE" = 0 ] || fail "$row: the pass exited $MERGES_CODE: $MERGES_OUT"
    grep -qF 'history(first: 50)' <<< "$(sent_body 1)" || fail "$row: did not read the card's history first: $(curl_calls | head -n 1)"
    [ "$(sent_body 1 | question_cost)" -le 100 ] || fail "$row: the history's question costs $(sent_body 1 | question_cost)"
    [ "$(kept_rows | cut -d '|' -f 9)" = "$end" ] || fail "$row: the move is not $end: $(kept_rows)"
    flags=$(q "select coalesce(flags, '') from handoffs where id = $id")
    case $end in
      dropped)
        [ -z "$(changes_sent)" ] || fail "$row: made a move a newer change overtook: $(changes_sent)"
        want="dropped: ABC-122's kept move (merged), since its status changed in Linear after it was kept"
        case $flags in *"$want") ;; *) fail "$row: the flags do not name the move as dropped: $flags" ;; esac ;;
      made)
        case $(changes_sent) in *'"id":"id-ABC-122"'*'"stateId":"s-done"'*) ;; *) fail "$row: did not move the card to Done: $(changes_sent)" ;; esac
        case $flags in *dropped* | *failed*) fail "$row: the flags say the move was not made: $flags" ;; esac ;;
      failed)
        [ -z "$(changes_sent)" ] || fail "$row: asked Linear to change a card it has not: $(changes_sent)"
        want="failed: ABC-122's kept move (merged): ABC-122 was not moved in Linear: Linear answered with an error: Entity not found: Issue"
        case $flags in *"$want") ;; *) fail "$row: the flags do not name why the move failed: $flags" ;; esac
        rm -f "$TMP/curl-calls.log"
        merges --once
        [ "$(curl_count)" = 0 ] || fail "$row: tried a move that failed for good again: $(curl_calls)" ;;
    esac
  done <<< "$KEPT_ENDS"
}
