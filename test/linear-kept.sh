# Tests for the writes Linear refuses: a move of a card's status, or a write
# of its attachment or its Machine label, that a hand-off, `task start` or
# ocnus's watch makes, and that Linear refuses for its rate limit or an
# error that may pass, is kept on this machine, and ocnus's watch makes it
# once Linear can be asked, unless a newer change in Linear has overtaken it
# (linear-kept.sh). No case reaches Linear: a stand-in curl answers from
# canned files (stub_linear), or keeps each card's attachment and labels as
# Linear does (stub_linear_holder, both in helpers/linear.sh). Sourced by
# test/run.sh.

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
# limit to reset, and none asks Linear again once it refused for it: one
# call for the move. One refused for an error that may pass is tried twice
# more first, as case_a_short_refusal_is_tried_again has it, and is kept
# once Linear has refused all three tries. When the first try moved the card
# and Linear refused its sub-issue with a 503, then went out of reach, so
# that each retry fails at its first question, the line that says the move
# is kept names the sub-issue and its 503, the first try's refusal, and the
# card's move is said once. Each row: the path, what Linear did, the card
# moved and where to, then why the move is kept. Before this change, every
# such move was a flag and nothing more, and was never made.
KEPT_ROWS='merge|limit|ABC-122|merged|limit
approval|limit|ABC-123|approved|limit
start|limit|ABC-2|started|limit
watch|limit|ABC-1|merged|limit
approval|out of reach|ABC-124|approved|passing
approval|502|ABC-125|approved|passing
approval|empty|ABC-126|approved|passing
approval|sub-issue 503|ABC-127|approved|passing'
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
      502) linear_answers '{"errors":[{"message":"Bad gateway"}]}'; linear_status 502 ;;
      empty) printf '\n' > "$TMP/linear/1.json" ;;
      'sub-issue 503')
        linear_answers "$(move_answer "$card" Backlog '' "[$(move_card ABC-128 Backlog)]")" "$(moved_answer Todo)" "$UNAVAILABLE"
        linear_status_at 3 503
        linear_gone_from 4 ;;
    esac
    calls=1
    [ "$why" = limit ] || calls=3
    [ "$refusal" != 'sub-issue 503' ] || calls=5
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
      'sub-issue 503') said='ABC-128 was not moved: Linear answered with an error: Service unavailable' ;;
    esac
    want="$card's move ($to) is kept: $said; ocnus's watch makes it at $(kept_clock "$due")"
    case $out in *"$want"*) ;; *) fail "$path, $refusal: did not say the move is kept, '$want': $out" ;; esac
    case $out in *"was not moved in Linear"*) fail "$path, $refusal: said a card was not moved, though the move is kept: $out" ;; esac
    if [ "$refusal" = 'sub-issue 503' ]; then
      [ "$(grep -c "^$card " <<< "$out")" = 1 ] && grep -qxF "$card moved to Todo in Linear (it was Backlog)" <<< "$out" ||
        fail "$path, $refusal: did not say once that the card moved: $out"
    fi
    case $flags in *"$want"*) ;; *) fail "$path, $refusal: the row's flags do not say the move is kept: $flags" ;; esac
  done <<< "$KEPT_ROWS"
}

# The attachment the stand-in Linear keeps for the card $1, as
# [machine, released, step, status, next], or nothing.
held_by_kept() { jq -c '[.machine, .released, .step, .status, .next]' "$TMP/linear/attachment-$1.json" 2>/dev/null || true; }

# A hold of a card, the write of its attachment and then its Machine label,
# and the holds of its open sub-issues at its approval, that Linear refuses
# for its rate limit, or for an error that may pass, are kept, as a move is:
# the hold of the merge ocnus's watch records, a hand-off's hold and the
# approval's sub-issues' holds. The row's flags say each is kept, in place of
# the note that it was not written. Once Linear can be asked, `task merges
# --once`, a process of its own, as after a restart, makes each, with the
# card's attachment and its sub-issues' held by mac-a, each with mac-a's
# Machine label, or none once the card's run has ended. An approval whose
# sub-issues' attachments Linear takes, refusing their labels alone, is kept
# too, and made by putting the labels on the sub-issues mac-a holds. Each
# row: the path, what Linear refuses and at which HTTP status, then the
# card, and the kind of write kept and what it takes. Before this change,
# each was a note and nothing more, and Linear kept saying an older holder;
# before round 2, the approval's labels alone were never put on.
KEPT_HOLDS='merge|write|429|ABC-1|hold|sync
handoff|read|429|ABC-122|hold|sync
approval|write|503|ABC-122|subs|approved
approval|label|503|ABC-122|subs|approved'
case_a_hold_linear_refused_is_kept_then_made() {
  export TZ=$KEPT_ZONE
  merges_demo api
  herdr_as stopped
  machine_named mac-a
  export LINEAR_API_KEY=$KEY
  local path refused status card kind arg reset id out flags want said due sub why first
  while IFS='|' read -r path refused status card kind arg; do
    linear_forgotten
    store_q "delete from linear_writes;" >/dev/null 2>&1 || true
    reset=$(( $(date +%s) + 1500 ))
    stub_linear_holder
    holder_refuses "$refused" "$status" "$reset"
    case $path in
      merge)
        gh_answers api "$(pr_answer MERGED "$API_PR" 600)"
        merges --once
        [ "$MERGES_CODE" = 0 ] || fail "$path, $refused: the pass exited $MERGES_CODE: $MERGES_OUT"
        out=$MERGES_OUT ;;
      handoff)
        out=$(printf '%s\n' "$DONE_BLOCK" | "$E" task handoff demo "$card" 2>&1) || fail "$path, $refused: task handoff exited non-zero: $out" ;;
      approval)
        sliced_card_answer ABC-122 '{"ABC-123":"Backlog","ABC-124":"Backlog"}' > "$TMP/linear/card.json"
        rm -f "$TMP/linear/attachment-ABC-123.json" "$TMP/linear/attachment-ABC-124.json" "$TMP/linear/labels-ABC-123.json" \
          "$TMP/linear/labels-ABC-124.json"
        # Calls 1 and 2 read the sub-issues and their attachments, then the
        # approval writes each of the two, which Linear refuses, or writes it
        # and asks for its label, which Linear refuses. A refusal at 503 may
        # pass, so the approval tries the holds twice more, each try reading
        # both again, then writing both, or, once mac-a holds them, asking
        # for both labels again; then the approval's move.
        first=$(( 4 * 3 + 1 ))
        [ "$refused" != label ] || first=$(( 6 + 4 * 2 + 1 ))
        move_answer ABC-122 Backlog '' "[$(move_card ABC-123 Backlog),$(move_card ABC-124 Backlog)]" > "$TMP/linear/$first.json"
        for n in 1 2 3; do moved_answer Todo > "$TMP/linear/$((first + n)).json"; done
        out=$(printf '%s\n' "$APPROVE_BLOCK" | "$E" task handoff demo "$card" 2>&1) || fail "$path, $refused: task handoff exited non-zero: $out" ;;
    esac
    id=$(store_q "select max(id) from handoffs where card = '$card'")
    flags=$(store_q "select coalesce(flags, '') from handoffs where id = $id")
    case $status in
      429) said="Linear's rate limit was reached" due=$reset ;;
      *) said='Linear answered with an error: Service unavailable'
         due=$(kept_rows | grep -F "|$card|$id|$kind|" | cut -d '|' -f 8) ;;
    esac
    why=passing
    [ "$status" != 429 ] || why=limit
    [ "$(kept_rows | grep -F "|$card|$id|$kind|")" = "demo|$card|$id|$kind|$arg|$why|1|$due|kept" ] ||
      fail "$path, $refused: did not keep the $kind: $(kept_rows)"
    [ "$status" = 429 ] || { [ "$due" -gt "$(date +%s)" ] && [ "$due" -le $(( $(date +%s) + 60 )) ]; } ||
      fail "$path, $refused: the $kind is not due a minute on: $due"
    want="$card's $kind ($arg) is kept: $said; ocnus's watch makes it at $(kept_clock "$due")"
    case $out in *"$want"*) ;; *) fail "$path, $refused: did not say the $kind is kept, '$want': $out" ;; esac
    case $out in *'was not held for'* | *'could not ask Linear who holds'* | *"could not write $card's attachment"*)
      fail "$path, $refused: noted the write was not made, though it is kept: $out" ;; esac
    case $flags in *"$want"*) ;; *) fail "$path, $refused: the row's flags do not say the $kind is kept: $flags" ;; esac
    [ "$path" != approval ] || [ "$refused" != write ] ||
      [ -z "$(cat "$TMP/linear/attachment-ABC-123.json" "$TMP/linear/attachment-ABC-124.json" 2>/dev/null)" ] ||
      fail "$path, $refused: the stand-in kept a write it refused"
    if [ "$path" = approval ] && [ "$refused" = label ]; then
      for sub in ABC-123 ABC-124; do
        [ "$(held_by_kept "$sub")" = '["mac-a",false,"breakdown","done","start"]' ] && [ -z "$(machine_label "$sub")" ] ||
          fail "$path, $refused: $sub is not held by mac-a with no label while Linear refuses labels: $(held_by_kept "$sub") $(machine_label "$sub")"
      done
    fi

    # Linear can be asked again, and each kept write is due.
    holder_refuses "$refused" none
    rm -f "$TMP/linear/"[0-9]*.json
    linear_limited $(( $(date +%s) - 1 ))
    store_q "update linear_writes set due = strftime('%s', 'now') - 1;" >/dev/null
    merges --once
    [ "$MERGES_CODE" = 0 ] || fail "$path, $refused: the pass that makes the kept writes exited $MERGES_CODE: $MERGES_OUT"
    [ "$(kept_rows | grep -F "|$card|$id|$kind|" | cut -d '|' -f 9)" = made ] ||
      fail "$path, $refused: did not make the kept $kind: $(kept_rows) $MERGES_OUT"
    case $path in
      merge)
        [ "$(held_by_kept ABC-1)" = '["mac-a",false,"pr","done","merged"]' ] && [ -z "$(machine_label ABC-1)" ] ||
          fail "$path, $refused: Linear does not hold ABC-1 for mac-a at its merge, with no label: $(held_by_kept ABC-1) $(machine_label ABC-1) $MERGES_OUT" ;;
      handoff)
        [ "$(held_by_kept ABC-122)" = '["mac-a",false,"define","done","plan"]' ] && [ "$(machine_label ABC-122)" = mac-a ] ||
          fail "$path, $refused: Linear does not hold ABC-122 for mac-a, with its label: $(held_by_kept ABC-122) $(machine_label ABC-122) $MERGES_OUT" ;;
      approval)
        for sub in ABC-123 ABC-124; do
          [ "$(held_by_kept "$sub")" = '["mac-a",false,"breakdown","done","start"]' ] && [ "$(machine_label "$sub")" = mac-a ] ||
            fail "$path, $refused: Linear does not hold $sub for mac-a, with its label: $(held_by_kept "$sub") $(machine_label "$sub") $MERGES_OUT"
        done ;;
    esac
  done <<< "$KEPT_HOLDS"
}

# A move Linear refused for an error that passes within seconds, an answer at
# HTTP status 503 or a request that timed out, is tried again by the command
# that made it, about a second later, then about three seconds after that,
# each wait with up to a second of jitter. Once Linear makes it, nothing is
# kept, and the hand-off says only that the card moved, as when Linear made
# it at once. Each try asks for the card again, as the first did, before it
# moves it. One that Linear refuses on all three tries is kept, and one
# refused for the rate limit is not tried again in the command, as
# case_a_move_linear_refused_is_kept has it. Each row: what Linear does, how
# many of the first calls it refuses so, then the whole seconds of each
# wait. Before this change, the command kept the move at once, and never
# tried it again.
KEPT_SHORT_ROWS='503|1|1
timed out|1|1
503|2|1 3'
case_a_short_refusal_is_tried_again() {
  demo
  linear_for_moves
  stub_sleep
  export OCNUS_KEPT_WAIT=1
  local refusal refused waits n out flags slept wait
  while IFS='|' read -r refusal refused waits; do
    linear_forgotten
    rm -f "$TMP/sleep-calls.log"
    n=0
    while [ "$n" -lt "$refused" ]; do
      n=$((n + 1))
      case $refusal in
        503) printf '%s\n' "$UNAVAILABLE" > "$TMP/linear/$n.json"; linear_status_at "$n" 503 ;;
        'timed out') linear_gone_at "$n" 28 ;;
      esac
    done
    printf '%s\n' "$(move_answer ABC-122 Backlog)" > "$TMP/linear/$((refused + 1)).json"
    printf '%s\n' "$(moved_answer Todo)" > "$TMP/linear/$((refused + 2)).json"
    out=$(hand "$APPROVE_BLOCK" 2>"$TMP/err") || fail "$refusal, $refused: task handoff exited non-zero: $(cat "$TMP/err")"
    [ "$out" = "$APPROVE_BLOCK" ] || fail "$refusal, $refused: did not print the block back as it is: $out"
    [ "$(curl_count)" = $((refused + 2)) ] ||
      fail "$refusal, $refused: asked Linear $(curl_count) times, not $((refused + 2)): $(curl_calls)"
    n=1
    while [ "$n" -le "$refused" ]; do
      n=$((n + 1))
      [ "$(sent_body "$n")" = "$(sent_body 1)" ] || fail "$refusal, $refused: try $n did not ask for the card again: $(sent_body "$n")"
    done
    case "$(changes_sent | grep -c '') $(changes_sent)" in
      '1 '*'"id":"id-ABC-122"'*'"stateId":"s-todo"'*) ;;
      *) fail "$refusal, $refused: did not move the card to Todo once: $(changes_sent)" ;;
    esac
    [ "$(cat "$TMP/err")" = 'ABC-122 moved to Todo in Linear (it was Backlog)' ] ||
      fail "$refusal, $refused: did not say only that the card moved: $(cat "$TMP/err")"
    [ -z "$(kept_rows)" ] || fail "$refusal, $refused: kept a move Linear made: $(kept_rows)"
    flags=$(q "select coalesce(flags, '') from handoffs where id = (select max(id) from handoffs)")
    [ -z "$flags" ] || fail "$refusal, $refused: the row's flags name the move: $flags"
    slept=$(sleeps)
    [ "$(wc -w <<< "$slept" | tr -d ' ')" = "$(wc -w <<< "$waits" | tr -d ' ')" ] ||
      fail "$refusal, $refused: waited '$slept', not once for each of '$waits'"
    # shellcheck disable=SC2086
    set -- $slept
    for wait in $waits; do
      case ${1:-} in "$wait".[0-9][0-9][0-9]) ;; *) fail "$refusal, $refused: waited ${1:-nothing}, not $wait seconds and up to one more: '$slept'" ;; esac
      [ "$#" = 0 ] || shift
    done
  done <<< "$KEPT_SHORT_ROWS"
}

# Linear answers the card's history, with no change in it, then refuses the
# move that follows: for its rate limit, with its requests reset at $2, or at
# HTTP status 502.
#   history_then_refused <limit|502> [<reset, in seconds since the epoch>]
# Put a write of the kind $1, of the same card, before the one write kept:
# kept before it, and made 60 seconds after it was kept, as by an earlier
# pass of ocnus's watch.
#   kept_made_before <kind>
kept_made_before() {
  store_q "insert into linear_writes (at, space, card, row, kind, arg, why, tries, due, state)
      select at, space, card, row, kind, arg, why, tries, due, state from linear_writes;
    update linear_writes set kind = '$1', state = 'made', ended = strftime('%Y-%m-%dT%H:%M:%SZ', at, '+60 seconds')
      where id = (select min(id) from linear_writes);" >/dev/null
}

history_then_refused() {
  linear_answers "$(history_answer ABC-122)" '{"errors":[{"message":"Bad gateway"}]}'
  if [ "$1" = limit ]; then refused_at 2 "$2"; else linear_status_at 2 502; fi
}

# The lines `task log` printed, $1, for the card's kept writes, each as its
# text alone, after the time and the word linear, in the order printed.
logged_writes() { sed -n 's/^[^ ]*  linear     //p' <<< "$1"; }

# Fail unless `task log` ends naming ABC-122's kept move as what is still to
# be written, which ocnus's watch makes at the time $2, in seconds since the
# epoch. $1 says what the row is.
#   log_waits <row> <time>
log_waits() {
  local out
  out=$("$E" task log demo ABC-122 2>&1) || fail "$1: task log exited non-zero: $out"
  [ "$(tail -n 1 <<< "$out")" = "    waiting for Linear: ABC-122's move (merged); ocnus's watch makes it at $(kept_clock "$2")" ] ||
    fail "$1: task log does not end naming the move still to be written, made at $(kept_clock "$2"): $out"
}

# Fail unless `task log` shows ABC-122's kept move ended, as the line $2,
# after the line it was kept on, and no longer names it as still to be
# written. It reads the move's own lines, since a write of another kind of
# the card may be kept for the same row. $1 says what the row is.
#   log_ended <row> <the line>
log_ended() {
  local out moves
  out=$("$E" task log demo ABC-122 2>&1) || fail "$1: task log exited non-zero: $out"
  moves=$(logged_writes "$out" | grep -E "ABC-122's (kept )?move " || true)
  case $(sed -n 1p <<< "$moves") in
    "kept: ABC-122's move (merged), Linear's rate limit was reached; ocnus's watch makes it at "*) ;;
    *) fail "$1: task log no longer shows when the move was kept: $out" ;;
  esac
  [ "$(sed -n 2p <<< "$moves")" = "$2" ] ||
    fail "$1: task log does not show '$2' after the line the move was kept on: $out"
  case $out in *'waiting for Linear:'*) fail "$1: task log still names the move as still to be written: $out" ;; esac
}

# A kept move is made once it is due, unless a newer change in Linear has
# overtaken it, a move that fails for good is not tried again, and one that
# Linear refuses again is put off. Before each, the watch reads the card's
# history: a change of its status since the move was kept, as when the human
# moved it, drops the move, and the flags of the row it was kept for name it
# as dropped. Changes before it, or none, make it: as LAB-604 has it, a
# merge recorded while the rate limit held, which asked Linear nothing then,
# ends with the card in Done once the limit resets, as after a merge Linear
# did not refuse. A move Linear says has no card is marked failed, its flags
# name why, and the next pass asks Linear nothing. One refused again for an
# error that may pass is put off 5, 15 and 60 minutes, then hourly. One
# refused again for the rate limit is put off until its reset, and the pass
# stops there, leaving the next kept move, and asks Linear nothing more while
# the limit holds. A change of its status still drops it when a write of
# another kind of the card, such as the merge's hold, was made after that
# change: only an earlier move of the card changes its status as ocnus's own.
# `task log` shows the move after the row it was kept for, with why and when
# ocnus's watch makes it, and ends naming it as still to be written, until it
# has ended, when it shows that after it: written:, dropped: or failed:, as
# the row's flags say. Each row: the card's history, by the seconds from when
# the move was kept and the status it went to, what Linear answers the move,
# what becomes of it, then the kind of a write of the card kept before it and
# made 60 seconds after it was kept, or none. Before this change, nothing
# made such a move, no case read a card's history, and no case read a kept
# move in `task log`, and with the hold made after the change, the move was
# made over it.
KEPT_ENDS='changed after|30 s-review|moved|dropped|-
changed after, a hold made later|30 s-review|moved|dropped|hold
changed before|-30 s-review -10 -|moved|made|-
unchanged|-|moved|made|-
gone|-|no card|failed|-
refused again|-|502|kept|-
limited again|-|limit|kept|-'
case_what_becomes_of_a_kept_move_once_it_is_due() {
  export TZ=$KEPT_ZONE
  demo
  stub_gh
  local row history answer end made at id flags want reset before after due tries wait line out
  while IFS='|' read -r row history answer end made; do
    linear_forgotten
    store_q "delete from handoffs where card = 'ABC-122'; delete from linear_writes;" >/dev/null
    linear_for_moves
    linear_limited $(( $(date +%s) + 600 ))
    hand "$MERGE_BLOCK" >/dev/null 2>"$TMP/err" || fail "$row: task handoff exited non-zero: $(cat "$TMP/err")"
    [ "$(curl_count)" = 0 ] || fail "$row: asked Linear while it limits the key: $(curl_calls)"
    id=$(q "select max(id) from handoffs where card = 'ABC-122'")
    due=$(kept_rows | cut -d '|' -f 8)
    out=$("$E" task log demo ABC-122 2>&1) || fail "$row: task log exited non-zero: $out"
    want="kept: ABC-122's move (merged), Linear's rate limit was reached; ocnus's watch makes it at $(kept_clock "$due")"
    [ "$(grep -v '^ ' <<< "$out" | sed -n '/  pr  *done, then merged/{n;p;}' | sed 's/^[^ ]*  linear     //')" = "$want" ] ||
      fail "$row: task log does not show the move kept, '$want', after the merge's row: $out"
    log_waits "$row" "$due"
    # The reset has come.
    linear_limited $(( $(date +%s) - 1 ))
    store_q "update linear_writes set due = due - 700;" >/dev/null
    at=$(store_q "select strftime('%s', at) from linear_writes")
    # shellcheck disable=SC2086
    set -- $history
    local entries=()
    while [ "$#" -ge 2 ]; do entries+=("$((at + $1))" "$2"); shift 2; done
    line=1
    if [ "$made" != - ]; then
      kept_made_before "$made"
      line=2
    fi
    reset=$(( $(date +%s) + 900 ))
    case $answer in
      moved) linear_answers "$(history_answer ABC-122 ${entries[@]+"${entries[@]}"})" \
               "$(move_answer ABC-122 'In Review')" "$(moved_answer Done)" ;;
      'no card') linear_answers "$(history_answer ABC-122)" "$NO_SUCH_CARD"; linear_status_at 2 400 ;;
      *) history_then_refused "$answer" "$reset" ;;
    esac
    # A second kept move, of another card, due too, and kept after this one.
    [ "$answer" != limit ] || store_q "insert into linear_writes (at, space, card, row, kind, arg, why, tries, due, state)
      select at, space, 'ABC-123', row, kind, arg, why, tries, due, state from linear_writes;" >/dev/null
    before=$(date +%s)
    merges --once
    after=$(date +%s)
    [ "$MERGES_CODE" = 0 ] || fail "$row: the pass exited $MERGES_CODE: $MERGES_OUT"
    grep -qF 'history(first: 50)' <<< "$(sent_body 1)" || fail "$row: did not read the card's history first: $(curl_calls | head -n 1)"
    [ "$(sent_body 1 | question_cost)" -le 100 ] || fail "$row: the history's question costs $(sent_body 1 | question_cost)"
    [ "$(kept_rows | sed -n "${line}p" | cut -d '|' -f 9)" = "$end" ] || fail "$row: the move is not $end: $(kept_rows)"
    flags=$(q "select coalesce(flags, '') from handoffs where id = $id")
    case $end in
      dropped)
        [ -z "$(changes_sent)" ] || fail "$row: made a move a newer change overtook: $(changes_sent)"
        want="dropped: ABC-122's kept move (merged), since its status changed in Linear after it was kept"
        case $flags in *"$want") ;; *) fail "$row: the flags do not name the move as dropped: $flags" ;; esac
        log_ended "$row" "$want" ;;
      made)
        case $(changes_sent) in *'"id":"id-ABC-122"'*'"stateId":"s-done"'*) ;; *) fail "$row: did not move the card to Done: $(changes_sent)" ;; esac
        case $flags in *dropped* | *failed*) fail "$row: the flags say the move was not made: $flags" ;; esac
        log_ended "$row" "written: ABC-122's move (merged)" ;;
      failed)
        [ -z "$(changes_sent)" ] || fail "$row: asked Linear to change a card it has not: $(changes_sent)"
        want="failed: ABC-122's kept move (merged): ABC-122 was not moved in Linear: Linear answered with an error: Entity not found: Issue"
        case $flags in *"$want") ;; *) fail "$row: the flags do not name why the move failed: $flags" ;; esac
        log_ended "$row" "$want"
        rm -f "$TMP/curl-calls.log"
        merges --once
        [ "$(curl_count)" = 0 ] || fail "$row: tried a move that failed for good again: $(curl_calls)" ;;
      kept)
        want="ABC-122's kept move (merged) is kept still: "
        if [ "$answer" = limit ]; then
          [ "$(kept_rows | head -n 1 | cut -d '|' -f 7,8)" = "2|$reset" ] ||
            fail "$row: the move is not put off until the limit's reset, $reset: $(kept_rows)"
          { [ "$(curl_count)" = 2 ] && [ "$(kept_rows | sed -n 2p | cut -d '|' -f 2,7,9)" = 'ABC-123|1|kept' ]; } ||
            fail "$row: went on to the next kept move past the rate limit: $(curl_calls) $(kept_rows)"
          case $MERGES_OUT in *"$want"*"; ocnus's watch tries it again at $(kept_clock "$reset")"*) ;;
            *) fail "$row: did not say the move is kept still, till the reset: $MERGES_OUT" ;; esac
          log_waits "$row" "$reset"
          rm -f "$TMP/curl-calls.log"
          merges --once
          [ "$(curl_count)" = 0 ] || fail "$row: asked Linear while the limit holds: $(curl_calls)"
          continue
        fi
        tries=2
        for wait in 300 900 3600 3600; do
          due=$(kept_rows | cut -d '|' -f 8)
          [ "$(kept_rows | cut -d '|' -f 7,9)" = "$tries|kept" ] || fail "$row: try $tries did not keep the move: $(kept_rows)"
          { [ "$due" -ge $((before + wait)) ] && [ "$due" -le $((after + wait)) ]; } ||
            fail "$row: try $tries did not put the move off $wait seconds: due $due, run from $before to $after"
          case $MERGES_OUT in *"$want"*"; ocnus's watch tries it again at $(kept_clock "$due")"*) ;;
            *) fail "$row: try $tries did not say the move is kept still, and till when: $MERGES_OUT" ;; esac
          log_waits "$row, try $tries" "$due"
          [ "$tries" -lt 5 ] || break
          # The move falls due again, and Linear refuses it again.
          linear_forgotten
          store_q "update linear_writes set due = strftime('%s', 'now') - 1;" >/dev/null
          history_then_refused 502
          before=$(date +%s)
          merges --once
          after=$(date +%s)
          [ "$MERGES_CODE" = 0 ] || fail "$row: the pass exited $MERGES_CODE: $MERGES_OUT"
          tries=$((tries + 1))
        done ;;
    esac
  done <<< "$KEPT_ENDS"
}

# While a write of the card is still kept, the card's log still ends with
# what ocnus sees of its agent, the now: line, which the brief skill and the
# docs read as its last line: the line that names what is still to be
# written comes before it, after what the card has used in all. The move is
# kept for ABC-122 while its agent waits on a permission prompt in its plan
# step. Before round 2 of this change, the waiting line came after now:.
case_a_kept_write_leaves_the_now_line_last() {
  export TZ=$KEPT_ZONE
  planning
  stub_hc_status
  herdr_tabs ABC-122:t1
  hc_term t1 blocked permission
  local out reset
  linear_for_moves
  reset=$(( $(date +%s) + 600 ))
  linear_limited "$reset"
  out=$(printf '%s\n' "$MERGE_BLOCK" | "$E" task handoff demo ABC-123 2>&1) || fail "could not record ABC-123's merge: $out"
  store_q "insert into linear_writes (at, space, card, row, kind, arg, why, tries, due, state)
    select at, space, 'ABC-122', null, kind, 'approved', why, tries, due, state from linear_writes;" >/dev/null
  out=$("$E" task log demo ABC-122 2>&1) || fail "task log exited non-zero: $out"
  grep -Eq '^    now: agent waiting on a permission prompt, for ' <<< "$(tail -n 1 <<< "$out")" ||
    fail "the log does not end with what the card's agent is doing: $out"
  [ "$(tail -n 2 <<< "$out" | sed -n 1p)" = "    waiting for Linear: ABC-122's move (approved); ocnus's watch makes it at $(kept_clock "$reset")" ] ||
    fail "the line before now: does not name the move still to be written: $out"
}

# The line `ocnus status` printed, $1, for the writes kept on the machine,
# among the Linear key's lines, or nothing when there is none there.
kept_line() { sed -n '/^Linear key: /,/^[^ ]/{/^  kept /p;}' <<< "$1"; }

# ocnus status says, under the Linear key, how many writes Linear refused
# wait on this machine, in every space, and when ocnus's watch makes the
# next: the first due, or the rate limit's reset when that comes later. It
# says nothing of them with none: before any was kept, with no table for
# them, and once each has been made. Two merges recorded while the limit
# holds keep two moves, due at its reset. Before this change, status said
# nothing of them.
case_status_says_how_many_writes_wait_for_linear() {
  export TZ=$KEPT_ZONE
  demo
  stub_gh
  local out reset card
  out=$("$E" status 2>&1) || true
  [ -z "$(kept_line "$out")" ] || fail "status named kept writes before any was kept: $out"
  linear_for_moves
  reset=$(( $(date +%s) + 600 ))
  linear_limited "$reset"
  for card in ABC-122 ABC-123; do
    out=$(printf '%s\n' "$MERGE_BLOCK" | "$E" task handoff demo "$card" 2>&1) || fail "could not record $card's merge: $out"
  done
  [ "$(kept_rows | cut -d '|' -f 2,9 | tr '\n' ' ')" = 'ABC-122|kept ABC-123|kept ' ] || fail "did not keep both moves: $(kept_rows)"
  store_q "update linear_writes set due = due + 600 where card = 'ABC-123';" >/dev/null
  out=$("$E" status 2>&1) || true
  [ "$(kept_line "$out")" = "  kept       2 writes wait for Linear on this machine; ocnus's watch makes the next at $(kept_clock "$reset")" ] ||
    fail "status did not say 2 writes wait, and that the watch makes the next at the reset: $out"
  # The limit holds past the first move's time.
  linear_limited $((reset + 300))
  out=$("$E" status 2>&1) || true
  [ "$(kept_line "$out")" = "  kept       2 writes wait for Linear on this machine; ocnus's watch makes the next at $(kept_clock $((reset + 300)))" ] ||
    fail "status did not say the watch makes the next at the limit's reset: $out"
  store_q "update linear_writes set state = 'made' where card = 'ABC-122';" >/dev/null
  out=$("$E" status 2>&1) || true
  [ "$(kept_line "$out")" = "  kept       1 write waits for Linear on this machine; ocnus's watch makes it at $(kept_clock $((reset + 600)))" ] ||
    fail "status did not say 1 write waits, made at its time: $out"
  store_q "update linear_writes set state = 'made';" >/dev/null
  out=$("$E" status 2>&1) || true
  [ -z "$(kept_line "$out")" ] || fail "status named kept writes once each was made: $out"
  [ "$(curl_count)" = 0 ] || fail "asked Linear while it limits the key: $(curl_calls)"
}

# A kept hold or label is made once it is due, unless what Linear holds now
# says to leave it, and one that fails for good is not tried again. Before
# a label, the watch reads the card's history: a label of the Machine group
# added or taken off since the label was kept, as when another machine took
# the card, drops it, and the flags of the row it was kept for name it as
# dropped, while a change of another group's label does not. Such a change
# drops it still when a move of the card was made after the change, as a
# move changes no Machine label of the card, and does not when a hold of the
# card was, as a hold's own label is ocnus's change. A hold asks no
# such question: its own read of the card's attachment decides, and one that
# finds mac-b holding the card drops it, writing nothing. A label that
# Linear's Machine group cannot give, as when it has no such group, is
# marked failed, its flags name why, and the next pass asks Linear nothing.
# The kept hold is a hand-off's, kept while the rate limit held, and the
# kept label is that hold made a label on, as a pickup keeps one
# (test/task-handover.sh). Each row: the kind of write kept and what it
# takes, the card's history, by the seconds from when it was kept and what
# changed, the kind of a write of the card kept before it and made 60
# seconds after it was kept, or none, what else Linear has, then what
# becomes of the write. Before this change, nothing made a hold or label
# Linear refused, and with a move made after mac-b's label went on, a
# label off was made over it.
KEPT_HOLD_ENDS='label|on|30 +machine|-|-|dropped
label|on|30 +type|-|-|made
label|off|30 +machine|move|-|dropped
label|on|30 +machine|hold|-|made
hold|sync|-|-|held by mac-b|dropped
label|on|-|-|no group|failed'
case_what_becomes_of_a_kept_hold_or_label_once_it_is_due() {
  export TZ=$KEPT_ZONE
  local kind arg history made has end id at entries flags want
  demo
  make_store
  machine_named mac-a
  export LINEAR_API_KEY=$KEY
  stub_gh
  while IFS='|' read -r kind arg history made has end; do
    rm -rf "$TMP/linear" "$TMP/curl-calls.log" "$HOME/.config/ocnus/linear"
    store_q "delete from handoffs where card = 'ABC-122'; delete from linear_writes;" >/dev/null 2>&1 || true
    stub_linear_holder
    linear_limited $(( $(date +%s) + 600 ))
    printf '%s\n' "$DONE_BLOCK" | "$E" task handoff demo ABC-122 >/dev/null 2>"$TMP/err" ||
      fail "$kind $arg, $has: task handoff exited non-zero: $(cat "$TMP/err")"
    [ "$(curl_count)" = 0 ] || fail "$kind $arg, $has: asked Linear while it limits the key: $(curl_calls)"
    id=$(store_q "select max(id) from handoffs where card = 'ABC-122'")
    store_q "update linear_writes set kind = '$kind', arg = '$arg';" >/dev/null
    # The reset has come.
    linear_limited $(( $(date +%s) - 1 ))
    store_q "update linear_writes set due = strftime('%s', 'now') - 1;" >/dev/null
    at=$(store_q "select strftime('%s', at) from linear_writes")
    # shellcheck disable=SC2086
    set -- $history
    entries=()
    while [ "$#" -ge 2 ]; do entries+=("$((at + $1))" "$2"); shift 2; done
    [ "$made" = - ] || kept_made_before "$made"
    [ "$kind" != label ] || history_answer ABC-122 ${entries[@]+"${entries[@]}"} > "$TMP/linear/1.json"
    case $has in
      'held by mac-b') b_attachment > "$TMP/linear/attachment-ABC-122.json" ;;
      'no group') machine_group ;;
    esac
    merges --once
    [ "$MERGES_CODE" = 0 ] || fail "$kind $arg, $has: the pass exited $MERGES_CODE: $MERGES_OUT"
    [ "$(kept_rows | tail -n 1 | cut -d '|' -f 9)" = "$end" ] || fail "$kind $arg, $history, $made, $has: the $kind is not $end: $(kept_rows) $MERGES_OUT"
    if [ "$kind" = label ]; then
      grep -qF 'history(first: 50)' <<< "$(sent_body 1)" || fail "$kind $arg: did not read the card's history first: $(curl_calls | head -n 1)"
      [ "$(sent_body 1 | question_cost)" -le 100 ] || fail "$kind $arg: the history's question costs $(sent_body 1 | question_cost)"
    else
      ! grep -qF 'history(first: 50)' "$TMP/curl-calls.log" || fail "$kind $arg: read the card's history for a hold: $(curl_calls)"
    fi
    flags=$(store_q "select coalesce(flags, '') from handoffs where id = $id")
    case $end in
      dropped)
        [ -z "$(attachments_sent)$(label_changes)" ] || fail "$kind $arg, $has: wrote in Linear what it dropped: $(attachments_sent) $(label_changes)"
        case $kind in
          label) want="dropped: ABC-122's kept label ($arg), since its Machine label changed in Linear after it was kept" ;;
          hold) want="dropped: ABC-122's kept hold (sync), since its hold in Linear changed after it was kept, so it was left as it is" ;;
        esac
        case $flags in *"$want") ;; *) fail "$kind $arg, $made, $has: the flags do not name the $kind as dropped: $flags" ;; esac
        [ "$kind" != hold ] || [ "$(jq -r .machine "$TMP/linear/attachment-ABC-122.json")" = mac-b ] ||
          fail "$kind $arg: changed mac-b's attachment: $(cat "$TMP/linear/attachment-ABC-122.json")" ;;
      made)
        [ "$(machine_label ABC-122)" = mac-a ] || fail "$kind $arg, $history, $made: did not put mac-a's label on: $(label_changes) $MERGES_OUT"
        case $flags in *dropped* | *failed*) fail "$kind $arg, $history: the flags say the $kind was not made: $flags" ;; esac ;;
      failed)
        [ -z "$(label_changes)" ] || fail "$kind $arg, $has: changed the card's labels: $(label_changes)"
        want="failed: ABC-122's kept label (on): Linear has no label group called Machine in team ABC or the workspace, so ABC-122 carries no Machine label."
        case $flags in *"$want"*) ;; *) fail "$kind $arg, $has: the flags do not name why the label failed: $flags" ;; esac
        rm -f "$TMP/curl-calls.log"
        merges --once
        [ "$(curl_count)" = 0 ] || fail "$kind $arg, $has: tried a label that failed for good again: $(curl_calls)" ;;
    esac
  done <<< "$KEPT_HOLD_ENDS"
}

# Two hand-offs of one card while Linear's rate limit holds keep two holds,
# and the later one replaces the earlier, which is never made: once the
# limit resets, `task merges --once` writes the card's attachment once, at
# the later hand-off, with mac-a's Machine label. A hold that a hand-off
# makes at once replaces one kept before it the same way: a third hand-off
# under the limit keeps a hold, a fourth after the reset writes it, and the
# watch's pass writes nothing. A hold puts the card's Machine label as it
# should be too, so it replaces a label kept before it the same way, even
# when it finds the label as it wants it already, which Linear's history
# shows no change for: a label off kept, as a handover keeps it, then a
# fifth hand-off that finds mac-a's label on, leave the label on, and the
# pass takes nothing off. A hold the watch makes replaces only a label kept
# before it: one kept after a hold kept under the limit is made after it.
# Before this change, no hold was kept, and with each kept, each would be
# written, the earlier ones for nothing, and after the later one, and the
# label off kept before the fifth hand-off was made after it.
case_the_later_kept_hold_of_a_card_is_made_alone() {
  local first second
  demo
  make_store
  machine_named mac-a
  export LINEAR_API_KEY=$KEY
  stub_gh
  stub_linear_holder
  linear_limited $(( $(date +%s) + 600 ))
  printf '%s\n' "$DONE_BLOCK" | "$E" task handoff demo ABC-122 >/dev/null 2>"$TMP/err" ||
    fail "the first hand-off exited non-zero: $(cat "$TMP/err")"
  printf 'step: plan\nstatus: done\nnext: breakdown\nsummary: Wrote the Plan.\n' | "$E" task handoff demo ABC-122 >/dev/null 2>"$TMP/err" ||
    fail "the second hand-off exited non-zero: $(cat "$TMP/err")"
  first=$(store_q "select min(id) from handoffs where card = 'ABC-122'")
  second=$(store_q "select max(id) from handoffs where card = 'ABC-122'")
  [ "$(kept_rows | cut -d '|' -f 2-5,9)" = "ABC-122|$first|hold|sync|replaced
ABC-122|$second|hold|sync|kept" ] || fail "the second hold did not replace the first: $(kept_rows)"
  linear_limited $(( $(date +%s) - 1 ))
  store_q "update linear_writes set due = strftime('%s', 'now') - 1;" >/dev/null
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "the pass exited $MERGES_CODE: $MERGES_OUT"
  [ "$(attachments_sent | grep -c '')" = 1 ] || fail "did not write the attachment once: $(attachments_sent) $MERGES_OUT"
  [ "$(held_by_kept ABC-122)" = '["mac-a",false,"plan","done","breakdown"]' ] && [ "$(machine_label ABC-122)" = mac-a ] ||
    fail "Linear does not hold ABC-122 for mac-a at the later hand-off: $(held_by_kept ABC-122) $(machine_label ABC-122)"
  [ "$(kept_rows | cut -d '|' -f 9 | tr '\n' ' ')" = 'replaced made ' ] || fail "did not make the later hold alone: $(kept_rows)"

  linear_limited $(( $(date +%s) + 600 ))
  printf 'step: plan\nstatus: done\nnext: breakdown\nsummary: Wrote the Plan again.\n' | "$E" task handoff demo ABC-122 >/dev/null 2>"$TMP/err" ||
    fail "the third hand-off exited non-zero: $(cat "$TMP/err")"
  [ "$(kept_rows | cut -d '|' -f 9 | tr '\n' ' ')" = 'replaced made kept ' ] || fail "the third hand-off did not keep its hold: $(kept_rows)"
  linear_limited $(( $(date +%s) - 1 ))
  rm -f "$TMP/curl-calls.log"
  printf 'step: define\nstatus: done\nnext: plan\nsummary: Wrote it up again.\n' | "$E" task handoff demo ABC-122 >/dev/null 2>"$TMP/err" ||
    fail "the fourth hand-off exited non-zero: $(cat "$TMP/err")"
  [ "$(attachments_sent | grep -c '')" = 1 ] && [ "$(held_by_kept ABC-122)" = '["mac-a",false,"define","done","plan"]' ] ||
    fail "the fourth hand-off did not write the attachment: $(attachments_sent) $(held_by_kept ABC-122)"
  [ "$(kept_rows | cut -d '|' -f 9 | tr '\n' ' ')" = 'replaced made replaced ' ] ||
    fail "the hold the fourth hand-off made did not replace the one kept: $(kept_rows)"
  store_q "update linear_writes set due = strftime('%s', 'now') - 1;" >/dev/null
  rm -f "$TMP/curl-calls.log"
  merges --once
  [ -z "$(attachments_sent)" ] || fail "the pass wrote a hold that one made since replaced: $(attachments_sent)"

  kept_label_off
  printf 'step: plan\nstatus: done\nnext: breakdown\nsummary: Wrote the Plan once more.\n' | "$E" task handoff demo ABC-122 >/dev/null 2>"$TMP/err" ||
    fail "the fifth hand-off exited non-zero: $(cat "$TMP/err")"
  [ "$(kept_rows | tail -n 1 | cut -d '|' -f 4,5,9)" = 'label|off|replaced' ] ||
    fail "the hold the fifth hand-off made did not replace the label kept before it: $(kept_rows)"
  store_q "update linear_writes set due = strftime('%s', 'now') - 1;" >/dev/null
  rm -f "$TMP/curl-calls.log"
  merges --once
  [ -z "$(label_changes)" ] && [ "$(machine_label ABC-122)" = mac-a ] ||
    fail "the pass made a label that a hold made since replaced: $(label_changes) $(machine_label ABC-122)"

  linear_limited $(( $(date +%s) + 600 ))
  printf 'step: plan\nstatus: done\nnext: breakdown\nsummary: Wrote the Plan one last time.\n' | "$E" task handoff demo ABC-122 >/dev/null 2>"$TMP/err" ||
    fail "the sixth hand-off exited non-zero: $(cat "$TMP/err")"
  kept_label_off
  linear_limited $(( $(date +%s) - 1 ))
  store_q "update linear_writes set due = strftime('%s', 'now') - 1;" >/dev/null
  rm -f "$TMP/curl-calls.log"
  merges --once
  [ "$(kept_rows | tail -n 2 | cut -d '|' -f 4,9 | tr '\n' ' ')" = 'hold|made label|made ' ] && [ -z "$(machine_label ABC-122)" ] ||
    fail "the hold the pass made replaced the label kept after it: $(kept_rows) $(label_changes) $(machine_label ABC-122)"
}

# Keep a label off for ABC-122, as a handover keeps one Linear refused, due
# a minute on.
kept_label_off() {
  store_q "insert into linear_writes (at, space, card, row, kind, arg, why, tries, due, state)
    values (strftime('%Y-%m-%dT%H:%M:%SZ', 'now'), 'demo', 'ABC-122', null, 'label', 'off', 'passing', 1,
      strftime('%s', 'now') + 60, 'kept');" >/dev/null
}
