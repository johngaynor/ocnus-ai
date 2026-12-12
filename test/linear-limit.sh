# Tests for Linear's rate limit: once Linear refuses a request because the
# saved key has used up its requests, ocnus says so and when the limit
# resets, in local time, and asks Linear nothing more until then, so that
# every command, and the views that run them, says the same at once, and
# carries on by itself once the time has passed. No case reaches Linear: a
# stand-in curl answers from canned files (stub_linear, in
# helpers/linear.sh). Sourced by test/run.sh.

# What the Linear areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/linear.sh"

# The zone the cases read the reset time in: three hours ahead of UTC, so
# that a time said in UTC is wrong in it.
LIMIT_ZONE=ZZZ-3
LIMIT_OFFSET=10800
# What Linear says as it refuses a request for its rate limit, with its own
# code for it, as it answers with HTTP status 400, and without the code, as
# with HTTP status 429.
RATELIMITED='{"errors":[{"message":"Rate limit exceeded. Only 2500 requests are allowed per 1 hour.","extensions":{"code":"RATELIMITED","type":"ratelimited","userError":true}}]}'
TOO_MANY='{"errors":[{"message":"Rate limit exceeded. Only 2500 requests are allowed per 1 hour."}]}'

# What ocnus says while Linear limits it until the time $1, in seconds since
# the epoch: the time in LIMIT_ZONE, rounded up to the minute.
limit_said() {
  local t=$(( ($1 + 59) / 60 * 60 + LIMIT_OFFSET ))
  printf "Linear's rate limit was reached, and it resets at %02d:%02d." $(( t % 86400 / 3600 )) $(( t % 3600 / 60 ))
}

# When Linear refuses a request for its rate limit, the command says that
# the rate limit was reached and the local time it resets, in place of
# "Linear answered with an error: Rate limit exceeded…", which said no time
# and had the next command ask again. The time comes from Linear's headers:
# the requests' reset when no request remains, the complexity's when no
# complexity remains, Retry-After's seconds, or a minute with none of them.
# A 400 that carries Linear's RATELIMITED code is the limit too. Until that
# time, every command that needs Linear says the same at once, and Linear is
# sent nothing more.
case_linear_names_the_rate_limit_and_when_it_resets() {
  export TZ=$LIMIT_ZONE
  listed_demo
  local now reset row status body before after want out cmd
  now=$(date +%s)
  reset=$((now + 1500))
  for row in requests complexity retry-after none ratelimited; do
    rm -rf "$TMP/linear" "$TMP/curl-calls.log" "$HOME/.config/ocnus/linear"
    mkdir -p "$TMP/linear"
    status=429 body=$TOO_MANY
    [ "$row" != ratelimited ] || status=400 body=$RATELIMITED
    linear_answers "$body"
    linear_status "$status"
    case $row in
      requests | ratelimited)
        linear_headers_at 1 'x-ratelimit-requests-remaining: 0' "x-ratelimit-requests-reset: ${reset}000" \
          'x-ratelimit-complexity-remaining: 90000' "x-ratelimit-complexity-reset: $((reset + 600))000" ;;
      complexity)
        linear_headers_at 1 'X-RateLimit-Requests-Remaining: 12' "X-RateLimit-Requests-Reset: $((reset + 600))000" \
          'X-RateLimit-Complexity-Remaining: 0' "X-RateLimit-Complexity-Reset: ${reset}000" ;;
      retry-after) linear_headers_at 1 'retry-after: 300' ;;
    esac
    before=$(date +%s)
    out=$("$E" linear read abc-122 2>&1) && fail "$row: linear read exited zero when Linear limited it: $out"
    after=$(date +%s)
    case $row in
      retry-after) want=$(limit_said $((before + 300))); [ "$out" = "ocnus: $want" ] || want=$(limit_said $((after + 300))) ;;
      none) want=$(limit_said $((before + 60))); [ "$out" = "ocnus: $want" ] || want=$(limit_said $((after + 60))) ;;
      *) want=$(limit_said "$reset") ;;
    esac
    [ "$out" = "ocnus: $want" ] || fail "$row: did not say the limit and its reset, '$want': $out"
    [ "$(curl_count)" = 1 ] || fail "$row: asked Linear $(curl_count) times: $(curl_calls)"
    for cmd in 'linear read ABC-122' 'task ls demo' 'task ls demo --json' 'linear section ABC-122 Plan'; do
      # shellcheck disable=SC2086
      out=$(printf 'The plan.\n' | "$E" $cmd 2>&1) && fail "$row: $cmd exited zero while Linear limits ocnus: $out"
      [ "$out" = "ocnus: $want" ] || fail "$row: $cmd did not say the limit and its reset at once, '$want': $out"
    done
    [ "$(curl_count)" = 1 ] || fail "$row: asked Linear again while it limits ocnus: $(curl_calls)"
  done
}

# The views read every space's cards with `task ls --all`, the card list
# one space's with `task ls <space> --json`, and show each space's error as
# it is given. While Linear limits ocnus, each space's error is the limit
# with its reset time, and Linear is asked nothing. Once that time has
# passed, the same command lists the cards again, with no restart.
case_task_ls_all_says_the_limit_for_each_space_and_lists_again_after_it() {
  export TZ=$LIMIT_ZONE
  spaces_with_teams demo:ABC other:XYZ
  linear_team_answers ABC "$ONE_TEAM"
  linear_team_answers XYZ "${ONE_TEAM//ABC/XYZ}"
  local reset want out
  reset=$(( $(date +%s) + 1200 ))
  linear_limited "$reset"
  want=$(limit_said "$reset")
  out=$("$E" task ls --all --json) || fail "task ls --all --json exited non-zero while limited: $out"
  [ "$(printf '%s' "$out" | jq -r '.spaces[] | "\(.space): \(.error)"')" = "demo: $want
other: $want" ] || fail "each space's error is not the limit with its reset, '$want': $out"
  out=$("$E" task ls --all) || fail "task ls --all exited non-zero while limited: $out"
  [ "$out" = "Could not list the cards in 'demo': $want

Could not list the cards in 'other': $want" ] || fail "the list does not name the limit for each space: $out"
  [ "$(curl_count)" = 0 ] || fail "asked Linear while it limits ocnus: $(curl_calls)"

  linear_limited $(( $(date +%s) - 1 ))
  out=$("$E" task ls --all --json) || fail "task ls --all --json exited non-zero after the reset: $out"
  [ "$(printf '%s' "$out" | jq -c '[.spaces[] | .error // empty]')" = '[]' ] || fail "a space still has an error after the reset: $out"
  [ "$(printf '%s' "$out" | jq '[.spaces[].statuses[].cards[]] | length')" = 6 ] || fail "did not list the cards again after the reset: $out"
  [ "$(curl_count)" -gt 0 ] || fail "did not ask Linear again after the reset"
}

# Each request ocnus sends Linear is noted in the request log, under its
# caller, OCNUS_CALLER, as an agent, a chat and ocnus's watch name
# themselves, or other when it is not set, and its command, the first two
# words of the command line. `linear usage` adds up the last hour of it, by
# caller and by command, with the requests Linear's headers said were left
# and when they reset, and leaves out a request from 61 minutes ago. While
# Linear's rate limit holds ocnus, it says until when. Before this change
# nothing noted who sent a request, so nothing showed what used the key's
# requests up.
case_linear_usage_counts_each_request_by_caller_and_command() {
  export TZ=$LIMIT_ZONE
  listed_demo
  local log=$HOME/.config/ocnus/linear/requests row want out reset clock said
  reset=$(( $(date +%s) + 1200 ))
  said=$(limit_said "$reset")
  clock=${said##* }
  clock=${clock%.}
  for row in agent:ABC-1 chat:brainstorm watch ''; do
    want=${row:-other}
    rm -rf "$TMP/linear" "$TMP/curl-calls.log" "${log%/*}"
    mkdir -p "$TMP/linear" "${log%/*}"
    linear_answers "$(read_answer)"
    linear_headers_at 1 'X-RateLimit-Requests-Remaining: 2417' "X-RateLimit-Requests-Reset: ${reset}000"
    printf '%s\tolder\tlinear read\t200\t9\t\n' $(( $(date +%s) - 3660 )) > "$log"
    if [ -n "$row" ]; then export OCNUS_CALLER=$row; else unset OCNUS_CALLER; fi
    out=$("$E" linear read ABC-122 2>&1) || fail "$want: linear read exited non-zero: $out"
    [ "$(curl_count)" = 1 ] || fail "$want: asked Linear $(curl_count) times: $(curl_calls)"
    out=$("$E" linear usage --json 2>&1) || fail "$want: linear usage --json exited non-zero: $out"
    jq -e --arg c "$want" --argjson reset "$reset" '.total == 1
      and .callers == [{caller: $c, requests: 1}] and .commands == [{command: "linear read", requests: 1}]
      and .remaining == 2417 and .resets == $reset and .limited_until == null' <<< "$out" >/dev/null ||
      fail "$want: linear usage --json does not count the one request under its caller and command: $out"
    out=$("$E" linear usage 2>&1) || fail "$want: linear usage exited non-zero: $out"
    [ "$out" = "1 Linear request in the last hour, with the saved key.

By caller:
       1  $want

By command:
       1  linear read

Linear said 2417 were left at the last request, until $clock." ] || fail "$want: linear usage does not say the count: $out"
  done
  linear_limited "$reset"
  out=$("$E" linear usage --json 2>&1) || fail "linear usage --json exited non-zero while limited: $out"
  [ "$(jq -r '.limited_until' <<< "$out")" = "$reset" ] || fail "linear usage --json does not say until when the limit holds: $out"
  out=$("$E" linear usage 2>&1) || fail "linear usage exited non-zero while limited: $out"
  case $out in *$'\n\n'"$said") ;; *) fail "linear usage does not end with the limit, '$said': $out" ;; esac
}

# --- the cache of Linear's answers ------------------------------------------

# ONE_TEAM, with card ABC-1 moved to the started status named $1.
one_team_moved() {
  jq -c --arg now "$1" '(.data.issues.nodes[] | select(.identifier == "ABC-1") | .state) = {name: $now, type: "started"}' <<< "$ONE_TEAM"
}
# The status card ABC-1 is in, in the list `task ls --json` printed, $1.
abc1_status() { jq -r '.statuses[] | select(any(.cards[]; .id == "ABC-1")) | .name' <<< "$1"; }
# How many answers the cache of Linear's answers holds.
cache_answers() { find "$HOME/.config/ocnus/linear/cache" -name '*.answer' 2>/dev/null | grep -c '' || true; }

# The views each run `task ls` on their own timers, and `task ls --all`
# lists two spaces of one team side by side. While the cache's answer is
# served, 40 seconds by default, they share one request: `task ls --all
# --json` over two spaces of team ABC, with Linear slow enough that both
# spaces ask at once, then five `task ls --json`, ask Linear the list
# question once between them. Before the cache, each asked on its own.
case_task_ls_shares_one_answer_while_it_is_served() {
  spaces_with_teams demo:ABC other:ABC
  linear_team_answers ABC "$ONE_TEAM"
  unset OCNUS_LINEAR_CACHE
  linear_waits 1
  local out n
  out=$("$E" task ls --all --json) || fail "task ls --all --json exited non-zero: $out"
  [ "$(jq -c '[.spaces[] | [.space, ([.statuses[]?.cards[]] | length)]]' <<< "$out")" = '[["demo",3],["other",3]]' ] ||
    fail "did not list both spaces' cards: $out"
  rm -f "$TMP/linear/wait"
  for n in 1 2 3 4 5; do
    out=$("$E" task ls demo --json) || fail "task ls demo --json exited non-zero, run $n: $out"
    [ "$(jq '[.statuses[].cards[]] | length' <<< "$out")" = 3 ] || fail "run $n did not list the cards: $out"
  done
  [ "$(curl_count)" = 1 ] || fail "asked Linear $(curl_count) times, not once: $(curl_calls)"
}

# A change made in Linear itself shows once the answer is older than the
# cache's life: with OCNUS_LINEAR_CACHE=1, `task ls` a second later asks
# again, and shows the card in its new status.
case_task_ls_asks_again_once_its_answer_is_older_than_its_life() {
  listed_demo
  export OCNUS_LINEAR_CACHE=1
  linear_answers "$ONE_TEAM" "$(one_team_moved 'In Review')"
  local out
  out=$("$E" task ls demo --json) || fail "task ls exited non-zero: $out"
  [ "$(abc1_status "$out")" = Backlog ] || fail "did not list ABC-1 in the Backlog: $out"
  /bin/sleep 1.1
  out=$("$E" task ls demo --json) || fail "task ls exited non-zero a second later: $out"
  [ "$(abc1_status "$out")" = 'In Review' ] || fail "did not show the change once the answer was a second old: $out"
  [ "$(curl_count)" = 2 ] || fail "asked Linear $(curl_count) times, not twice: $(curl_calls)"
}

# A change ocnus makes empties the cache, so `task ls` after `linear move`
# asks again and shows the move, though the answer before it is still
# within the cache's life.
case_task_ls_asks_again_after_ocnus_changes_a_card() {
  listed_demo
  unset OCNUS_LINEAR_CACHE
  linear_answers "$ONE_TEAM" "$(move_answer ABC-1 Backlog)" "$(moved_answer 'In Review')" "$(one_team_moved 'In Review')"
  local out
  out=$("$E" task ls demo --json) || fail "task ls exited non-zero: $out"
  [ "$(abc1_status "$out")" = Backlog ] || fail "did not list ABC-1 in the Backlog: $out"
  out=$("$E" linear move ABC-1 review 2>&1) || fail "linear move exited non-zero: $out"
  out=$("$E" task ls demo --json) || fail "task ls exited non-zero after the move: $out"
  [ "$(abc1_status "$out")" = 'In Review' ] || fail "did not show the move: $out"
  [ "$(curl_count)" = 4 ] || fail "asked Linear $(curl_count) times, not 4: $(curl_calls)"
}

# A change made in Linear itself shows in the views within two minutes: the
# cache's life by default, the longest of the views' refreshes, and
# LINEAR_WAIT, which a process waits on another's answer at most, add up to
# no more than 120 seconds. The views are the cards on the Dashboard, the
# card list, the web page, Needs you and the Shipped section.
case_a_change_in_linear_shows_in_the_views_within_two_minutes() {
  local life wait most=0 spec file name ms
  life=$(sed -n 's/^LINEAR_CACHE_LIFE=\([0-9][0-9]*\)$/\1/p' "$ROOT/cli/lib/linear-cache.sh")
  wait=$(sed -n 's/^LINEAR_WAIT=\([0-9][0-9]*\)$/\1/p' "$ROOT/cli/lib/linear.sh")
  [ -n "$life" ] || fail "found no LINEAR_CACHE_LIFE in cli/lib/linear-cache.sh"
  [ -n "$wait" ] || fail "found no LINEAR_WAIT in cli/lib/linear.sh"
  for spec in herdr/mods/cards/main.js:REFRESH_MS herdr/mods/card-list/main.js:CARDS_MS web/page/view.js:CARDS_MS \
    herdr/mods/needs-you/main.js:TITLES_MS herdr/mods/digest/main.js:READ_MS; do
    file=${spec%%:*} name=${spec#*:}
    ms=$(sed -n -E "s/^(export )?const $name = ([0-9]+);.*/\\2/p" "$ROOT/$file")
    [ -n "$ms" ] || fail "found no $name in $file"
    ms=$(( (ms + 999) / 1000 ))
    [ "$ms" -le "$most" ] || most=$ms
  done
  [ $((life + most + wait)) -le 120 ] ||
    fail "a change could take $((life + most + wait))s to show: the cache's ${life}s, the views' ${most}s and LINEAR_WAIT's ${wait}s"
}

# Reading a card just after ocnus has changed it never gets an older copy:
# `linear section`, after `task ls` has filled the cache, asks Linear for
# the card and for its change, which Linear answers with the card as it is
# now, its read-back, and `linear read` asks Linear each time.
case_a_read_after_a_change_is_never_served_from_the_cache() {
  listed_demo
  unset OCNUS_LINEAR_CACHE
  local read saved out
  read='{"data":{"issues":{"nodes":[{"id":"uuid-122","identifier":"ABC-122","description":"Managers keep asking."}]}}}'
  saved=$(jq -cn --arg d $'Managers keep asking.\n\n+++ ## Plan\nThe plan.\n+++' \
    '{data: {issueUpdate: {success: true, issue: {description: $d}}}}')
  linear_answers "$ONE_TEAM" "$read" "$saved" "$(read_answer)"
  out=$("$E" task ls demo --json) || fail "task ls exited non-zero: $out"
  out=$(printf 'The plan.\n' | "$E" linear section ABC-122 Plan 2>&1) || fail "linear section exited non-zero: $out"
  [ "$(curl_count)" = 3 ] || fail "linear section did not ask Linear for the card and its change: $(curl_calls)"
  out=$("$E" linear read ABC-122) || fail "linear read exited non-zero: $out"
  out=$("$E" linear read ABC-122) || fail "linear read exited non-zero the second time: $out"
  [ "$(curl_count)" = 5 ] || fail "linear read did not ask Linear each time: $(curl_calls)"
}

# An answer whose question was sent before ocnus changed a card is not kept:
# `task ls` asks, Linear holds its answer back while `linear move` changes
# a card, and once the answer comes, it is shown, but the cache holds
# nothing, so the next `task ls` asks again and shows the move.
case_an_answer_asked_before_a_change_is_not_kept() {
  listed_demo
  unset OCNUS_LINEAR_CACHE
  linear_answers "$ONE_TEAM" "$(move_answer ABC-1 Backlog)" "$(moved_answer 'In Review')" "$(one_team_moved 'In Review')"
  linear_waits_at 1 3
  local out pid n=0
  "$E" task ls demo --json > "$TMP/listed" 2>&1 &
  pid=$!
  # Once the stand-in has counted task ls's call, so that the move's calls
  # are the second and the third: it logs a call before it counts it.
  until [ "$(cat "$TMP/linear/count" 2>/dev/null)" = 1 ]; do
    n=$((n + 1))
    [ "$n" -lt 200 ] || fail "task ls never asked Linear"
    /bin/sleep 0.05
  done
  out=$("$E" linear move ABC-1 review 2>&1) || fail "linear move exited non-zero: $out"
  wait "$pid" || fail "task ls exited non-zero: $(cat "$TMP/listed")"
  [ "$(abc1_status "$(cat "$TMP/listed")")" = Backlog ] || fail "task ls did not show what Linear answered: $(cat "$TMP/listed")"
  [ "$(cache_answers)" = 0 ] || fail "kept an answer asked before the change: $(ls "$HOME/.config/ocnus/linear/cache")"
  out=$("$E" task ls demo --json) || fail "task ls exited non-zero after the move: $out"
  [ "$(abc1_status "$out")" = 'In Review' ] || fail "did not show the move: $out"
  [ "$(curl_count)" = 4 ] || fail "asked Linear $(curl_count) times, not 4: $(curl_calls)"
}

# A cache folder that cannot be written stops nothing: `task ls` asks Linear
# and lists the cards, as with no cache, rather than wait on a lock it can
# never take. Before, it went round its loop with no end, at full CPU.
case_task_ls_asks_linear_when_the_cache_cannot_be_written() {
  listed_demo
  unset OCNUS_LINEAR_CACHE
  linear_answers "$ONE_TEAM"
  local cache=$HOME/.config/ocnus/linear/cache pid n=0
  mkdir -p "$cache"
  chmod 555 "$cache"
  "$E" task ls demo --json > "$TMP/listed" 2>&1 &
  pid=$!
  while kill -0 "$pid" 2>/dev/null; do
    n=$((n + 1))
    if [ "$n" -ge 100 ]; then
      kill "$pid" 2>/dev/null || true
      chmod 755 "$cache"
      fail "task ls had not ended after 10 seconds with a cache it cannot write"
    fi
    /bin/sleep 0.1
  done
  chmod 755 "$cache"
  wait "$pid" || fail "task ls exited non-zero with a cache it cannot write: $(cat "$TMP/listed")"
  [ "$(abc1_status "$(cat "$TMP/listed")")" = Backlog ] || fail "did not list the cards: $(cat "$TMP/listed")"
  [ "$(curl_count)" = 1 ] || fail "asked Linear $(curl_count) times, not once: $(curl_calls)"
}

# `status` checks that the key can change cards by asking to change a card
# that cannot exist, which changes nothing, so the cache keeps its answers:
# `task ls` after it is served what `task ls` before it asked. Before, the
# check emptied the cache, and each view asked again.
case_status_leaves_the_cache_as_it_is() {
  listed_demo
  stub_core
  unset OCNUS_LINEAR_CACHE
  linear_answers "$ONE_TEAM" '{"data":{"viewer":{"id":"u-1","name":"Ada Lovelace"}}}' "$NO_SUCH_CARD"
  local out
  out=$("$E" task ls demo --json) || fail "task ls exited non-zero: $out"
  out=$("$E" status 2>&1) || true
  case $(sent_body 3) in *issueUpdate*) ;; *) fail "status did not check that the key can change cards: $(curl_calls)" ;; esac
  out=$("$E" task ls demo --json) || fail "task ls exited non-zero after status: $out"
  [ "$(abc1_status "$out")" = Backlog ] || fail "did not list the cards after status: $out"
  [ "$(curl_count)" = 3 ] || fail "asked Linear $(curl_count) times, not 3: $(curl_calls)"
}

# A `task ls` killed while it waits on Linear, as by a Ctrl-C or a caller's
# time limit, which end its whole process group, lets go of its question's
# lock, so the next `task ls` asks Linear at once rather than wait on it.
# Before, the lock was left behind, and every view's read of that question
# waited 20 seconds on it.
case_a_question_killed_as_it_waits_leaves_no_lock() {
  listed_demo
  unset OCNUS_LINEAR_CACHE
  linear_answers "$ONE_TEAM"
  linear_waits_at 1 30
  local cache=$HOME/.config/ocnus/linear/cache pid n=0 out start
  # A process group of its own, as a command typed in a terminal has.
  perl -e 'setpgrp(0, 0); exec @ARGV' "$E" task ls demo --json > "$TMP/listed" 2>&1 &
  pid=$!
  # Killed once the stand-in has counted the call, so that the next call is
  # the second, which Linear does not hold back: it logs the call before it
  # counts it, so a kill as soon as the call is logged could leave the next
  # call counted as the first, held back as the first is.
  until [ "$(cat "$TMP/linear/count" 2>/dev/null)" = 1 ]; do
    n=$((n + 1))
    [ "$n" -lt 200 ] || fail "task ls never asked Linear"
    /bin/sleep 0.05
  done
  kill -TERM -- "-$pid" 2>/dev/null || fail "could not stop task ls's process group"
  wait "$pid" 2>/dev/null && fail "task ls exited zero once killed: $(cat "$TMP/listed")"
  # The subshell that holds the lock ends a moment after the command does,
  # as it runs its EXIT trap: two seconds is far more than it takes.
  n=0
  while [ -n "$(find "$cache" -name '*.lock' 2>/dev/null)" ]; do
    n=$((n + 1))
    [ "$n" -lt 40 ] || fail "left a lock behind: $(ls -l "$cache")"
    /bin/sleep 0.05
  done
  start=$(date +%s)
  out=$("$E" task ls demo --json) || fail "task ls exited non-zero after the one killed: $out"
  [ $(( $(date +%s) - start )) -lt 10 ] || fail "task ls waited on the killed one's lock"
  [ "$(abc1_status "$out")" = Backlog ] || fail "did not list the cards: $out"
  [ "$(curl_count)" = 2 ] || fail "asked Linear $(curl_count) times, not twice: $(curl_calls)"
}
