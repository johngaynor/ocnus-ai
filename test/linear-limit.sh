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
