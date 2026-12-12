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
# the move. Each row: the path, what Linear did, the card moved and where
# to, then why the move is kept. Before this change, every such move was a
# flag and nothing more, and was never made.
KEPT_ROWS='merge|limit|ABC-122|merged|limit
approval|limit|ABC-123|approved|limit
start|limit|ABC-2|started|limit
watch|limit|ABC-1|merged|limit
approval|out of reach|ABC-124|approved|passing
approval|502|ABC-125|approved|passing
approval|empty|ABC-126|approved|passing'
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

# Linear answers the card's history, with no change in it, then refuses the
# move that follows: for its rate limit, with its requests reset at $2, or at
# HTTP status 502.
#   history_then_refused <limit|502> [<reset, in seconds since the epoch>]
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
# written. $1 says what the row is.
#   log_ended <row> <the line>
log_ended() {
  local out
  out=$("$E" task log demo ABC-122 2>&1) || fail "$1: task log exited non-zero: $out"
  case $(logged_writes "$out" | sed -n 1p) in
    "kept: ABC-122's move (merged), Linear's rate limit was reached; ocnus's watch makes it at "*) ;;
    *) fail "$1: task log no longer shows when the move was kept: $out" ;;
  esac
  [ "$(logged_writes "$out" | sed -n 2p)" = "$2" ] ||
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
# the limit holds. `task log` shows the move after the row it was kept for,
# with why and when ocnus's watch makes it, and ends naming it as still to be
# written, until it has ended, when it shows that after it: written:,
# dropped: or failed:, as the row's flags say. Each row: the card's history,
# by the seconds from when the move was kept and the status it went to, what
# Linear answers the move, then what becomes of it. Before this change,
# nothing made such a move, no case read a card's history, and no case read
# a kept move in `task log`.
KEPT_ENDS='changed after|30 s-review|moved|dropped
changed before|-30 s-review -10 -|moved|made
unchanged|-|moved|made
gone|-|no card|failed
refused again|-|502|kept
limited again|-|limit|kept'
case_what_becomes_of_a_kept_move_once_it_is_due() {
  export TZ=$KEPT_ZONE
  demo
  stub_gh
  local row history answer end at id flags want reset before after due tries wait out
  while IFS='|' read -r row history answer end; do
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
    [ "$(kept_rows | head -n 1 | cut -d '|' -f 9)" = "$end" ] || fail "$row: the move is not $end: $(kept_rows)"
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
