# Tests for `ocnus task digest` (cli/lib/digest.sh): the cards merged on a
# day, in one space or in every space, each with its title from Linear and
# the links to its pull requests, in words or as JSON. Sourced by
# test/run.sh.

# What the task areas share, and what the Linear areas share: what a
# question to Linear costs.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/task.sh"
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/linear.sh"

# 2026-11-29 12:00 UTC: now, for the digest.
DIGEST_NOW=1795953600

# The spaces demo and web, a store, and now DIGEST_NOW in UTC: `date +%s`
# answers DIGEST_NOW, and any other date runs as it would. The store is made
# by recording a hand-off of ABC-100, which never merges.
digest_spaces() {
  export TZ=UTC
  "$E" space new demo >/dev/null || fail "could not make the space demo"
  "$E" space new web >/dev/null || fail "could not make the space web"
  printf '#!/usr/bin/env bash\n[ "$*" != +%%s ] || { echo %s; exit 0; }\nexec /bin/date "$@"\n' "$DIGEST_NOW" > "$TMP/bin/date"
  chmod +x "$TMP/bin/date"
  "$E" task handoff demo ABC-100 >/dev/null <<< 'step: define
status: done
next: plan
summary: Set the type to feat.' || fail "could not make the store"
}

# Put a hand-off straight into the store, at a set time, with the summary
# and the answer given.
#   digest_row <space> <card> <time> <step> <status> [<next>] [<summary>] [<answer>]
digest_row() {
  store_q "insert into handoffs (at, space, card, step, status, next, summary, answer)
    values ('$3', '$1', '$2', '$4', '$5', $(sql_text "${6:-}"), $(sql_text "${7:-}"), $(sql_text "${8:-}"));" >/dev/null ||
    fail "could not put $2's $4 $5 row at $3"
}

# A value as an SQL string literal, its quotes doubled, or NULL when it is
# empty.
sql_text() {
  [ -n "$1" ] || { printf 'NULL'; return; }
  printf "'%s'" "$(printf '%s' "$1" | sed "s/'/''/g")"
}

# The summary ocnus's watch writes when it records a merge of the pull
# requests given (merge_record).
merged_on() {
  local urls
  urls=$(printf '%s, ' "$@")
  printf "Merged on GitHub: %s. Recorded by ocnus's watch." "${urls%, }"
}

# The cards of the digest's cases:
#   - demo's ABC-1 merged on 2026-11-28 10:00, with two pull requests, the
#     human's answer before it, as ocnus's watch records a merge.
#   - web's XYZ-4 merged on 2026-11-28 15:30, with one.
#   - demo's ABC-7 was sliced, and counts as merged once its last slice,
#     ABC-8, merged at 15:59: ABC-7's own merge is at 16:00.
#   - demo's ABC-2 merged on 2026-11-27 22:00, the day before.
#   - demo's ABC-5 was closed at its plan on 2026-11-28, and ABC-6 passed
#     its review step that day but has not merged, so neither is in it.
merged_cards() {
  digest_row demo ABC-1 2026-11-28T09:50:00Z pr needs-human
  digest_row demo ABC-1 2026-11-28T10:00:00Z pr answered '' '' "merged on GitHub, seen by ocnus's watch"
  digest_row demo ABC-1 2026-11-28T10:00:00Z pr done merged \
    "$(merged_on https://github.com/acme/api/pull/7 https://github.com/acme/web/pull/8)"
  digest_row web XYZ-4 2026-11-28T15:30:00Z pr done merged "$(merged_on https://github.com/acme/site/pull/3)"
  digest_row demo ABC-8 2026-11-28T15:59:00Z pr done merged "$(merged_on https://github.com/acme/api/pull/9)"
  digest_row demo ABC-7 2026-11-28T16:00:00Z merged done merged \
    "ABC-8, the last of ABC-7's slices that was open, has merged, so ABC-7 counts as merged. Recorded by ocnus."
  digest_row demo ABC-2 2026-11-27T22:00:00Z pr done merged "$(merged_on https://github.com/acme/api/pull/5)"
  digest_row demo ABC-5 2026-11-28T11:00:00Z plan done merged 'Closed, as the human said.'
  digest_row demo ABC-6 2026-11-28T12:00:00Z review done pr 'Passed.'
}

# Linear's answer to the question for titles: each card named, then its
# title, in pairs.
#   titles_answer <card> <title> [<card> <title>]...
titles_answer() {
  local nodes='[]'
  while [ "$#" -ge 2 ]; do
    nodes=$(jq -c --arg id "$1" --arg title "$2" '. + [{identifier: $id, title: $title}]' <<< "$nodes")
    shift 2
  done
  jq -cn --argjson nodes "$nodes" '{data: {issues: {nodes: $nodes}}}'
}

# The titles of the digest's cards on 2026-11-28, and a key to ask for them.
titles_given() {
  saved_key
  stub_linear
  linear_answers "$(titles_answer ABC-1 'First card' XYZ-4 'Site card' ABC-7 'Digest the day' ABC-8 'Digest slice')"
}

# Run `task digest` with the arguments given, and keep what it printed in
# out; fail when it exits non-zero or says anything on stderr.
digest_run() {
  local code=0 err
  out=$("$E" task digest "$@" 2>"$TMP/digest-err") || code=$?
  err=$(cat "$TMP/digest-err")
  [ "$code" = 0 ] || fail "task digest $* exited $code: $err"
  [ -z "$err" ] || fail "task digest $* said on stderr: $err"
}

# Fail unless the JSON in out holds, by the jq test $1, saying $2.
digest_holds() { jq -e "$1" <<< "$out" >/dev/null 2>&1 || fail "$2: $out"; }

# Each card merged on the day, in every space, is a line of its own, newest
# merge first, with its space, its ID, the time of its merge and its title,
# and its pull requests' links under it. A sliced card names its last slice,
# whose line has the links. A card merged the day before, one closed before
# it was built and one not merged are left out. Linear is asked once for
# every card's title, archived or not, by team and number, each team's in an
# and of its own, since Linear joins the fields of an item of an or with or,
# and the question is within what Linear allows one to cost.
case_digest_gives_each_card_merged_on_the_day() {
  digest_spaces
  merged_cards
  titles_given
  digest_run --all 2026-11-28
  [ "$out" = "Shipped in every space on 2026-11-28, newest first:
  demo  ABC-7  merged 16:00  Digest the day
    its last slice merged: ABC-8
  demo  ABC-8  merged 15:59  Digest slice
    https://github.com/acme/api/pull/9
  web   XYZ-4  merged 15:30  Site card
    https://github.com/acme/site/pull/3
  demo  ABC-1  merged 10:00  First card
    https://github.com/acme/api/pull/7
    https://github.com/acme/web/pull/8" ] || fail "the digest is not as it should be: $out"
  [ "$(curl_count)" = 1 ] || fail "asked Linear $(curl_count) times, not once: $(curl_calls)"
  local body cost
  body=$(sent_body 1)
  [ "$(jq -c '.variables' <<< "$body")" = \
    '{"first":4,"filter":{"or":[{"and":[{"team":{"key":{"eq":"ABC"}}},{"number":{"in":[1,7,8]}}]},{"and":[{"team":{"key":{"eq":"XYZ"}}},{"number":{"in":[4]}}]}]}}' ] ||
    fail "did not ask Linear for each card by its team and number: $body"
  grep -q 'includeArchived: true' <<< "$(jq -r .query <<< "$body")" || fail "did not ask for archived cards too: $body"
  if ! cost=$(question_cost <<< "$body" 2>&1); then
    fail "could not count what the question costs: $cost"
  elif [ "$cost" -gt 10000 ]; then
    fail "the question costs $cost points, over Linear's cap of 10000"
  fi
  # One space gives its own cards, with no space on their lines.
  titles_given
  digest_run web 2026-11-28
  [ "$out" = "Shipped in 'web' on 2026-11-28, newest first:
  XYZ-4  merged 15:30  Site card
    https://github.com/acme/site/pull/3" ] || fail "web's digest is not as it should be: $out"
}

# --json gives the same cards as one line of JSON, for an agent or a mod to
# read: the spaces, the day and its bounds, and each card with its title,
# its merge, its pull requests and, for a sliced card, its last slice.
case_digest_json_gives_the_same_cards() {
  digest_spaces
  merged_cards
  titles_given
  digest_run --all 2026-11-28 --json
  [ "$(printf '%s\n' "$out" | wc -l | tr -d ' ')" = 1 ] || fail "the JSON is not one line: $out"
  digest_holds '.spaces == ["demo", "web"] and .day == "2026-11-28"
    and .from == "2026-11-28T00:00:00Z" and .to == "2026-11-29T00:00:00Z" and .titles == null' \
    'the JSON does not give the day'
  digest_holds '.cards == [
      {space: "demo", card: "ABC-7", title: "Digest the day", merged: "2026-11-28T16:00:00Z", pulls: [], last_slice: "ABC-8"},
      {space: "demo", card: "ABC-8", title: "Digest slice", merged: "2026-11-28T15:59:00Z",
        pulls: ["https://github.com/acme/api/pull/9"], last_slice: null},
      {space: "web", card: "XYZ-4", title: "Site card", merged: "2026-11-28T15:30:00Z",
        pulls: ["https://github.com/acme/site/pull/3"], last_slice: null},
      {space: "demo", card: "ABC-1", title: "First card", merged: "2026-11-28T10:00:00Z",
        pulls: ["https://github.com/acme/api/pull/7", "https://github.com/acme/web/pull/8"], last_slice: null}]' \
    'the JSON does not give each card'
}

# With no Linear key, each card's line shows its ID alone, and the digest
# says why, in words and in JSON, without asking Linear. With Linear out of
# reach, it does the same, saying so. A card Linear has no title for shows
# its ID alone too.
case_digest_without_titles_says_why() {
  digest_spaces
  merged_cards
  stub_linear
  digest_run demo 2026-11-28
  [ "$out" = "Shipped in 'demo' on 2026-11-28, newest first:
  ABC-7  merged 16:00
    its last slice merged: ABC-8
  ABC-8  merged 15:59
    https://github.com/acme/api/pull/9
  ABC-1  merged 10:00
    https://github.com/acme/api/pull/7
    https://github.com/acme/web/pull/8
Titles are not shown: no Linear key is saved, so ocnus cannot read Linear." ] ||
    fail "with no key the digest is not as it should be: $out"
  [ "$(curl_count)" = 0 ] || fail "asked Linear with no key: $(curl_calls)"
  digest_run demo 2026-11-28 --json
  digest_holds '.titles == "no Linear key is saved, so ocnus cannot read Linear"
    and ([.cards[] | .title] == [null, null, null]) and ([.cards[] | .card] == ["ABC-7", "ABC-8", "ABC-1"])' \
    'with no key the JSON does not say why the titles are missing'
  saved_key
  linear_gone_from 1
  digest_run demo 2026-11-28
  case $out in
    *$'\n'"  ABC-1  merged 10:00"$'\n'*$'\n''Titles are not shown: could not reach Linear (curl: (6) Could not resolve host: api.linear.app).') ;;
    *) fail "with Linear out of reach the digest does not say why: $out" ;;
  esac
  rm -rf "$TMP/linear" "$TMP/curl-calls.log"
  stub_linear
  linear_answers "$(titles_answer ABC-1 'First card')"
  digest_run demo 2026-11-28
  case $out in
    *$'\n''  ABC-7  merged 16:00'$'\n'*$'\n''  ABC-1  merged 10:00  First card'$'\n'*) ;;
    *) fail "a card Linear has no title for is not shown by its ID alone: $out" ;;
  esac
  case $out in *'Titles are not shown'*) fail "said titles are missing when Linear answered: $out" ;; esac
}

# A card is listed whoever merged its pull requests. ABC-1's merged on
# GitHub, and ocnus's watch recorded the merge with the human's answer
# before it, as it does for a merge the human makes there. ABC-2's merge
# has another answer before it, as a merge ocnus made itself would leave
# it. Both are listed, each with its links.
case_digest_lists_a_card_whoever_merged_it() {
  merges_demo api web
  herdr_as stopped
  gh_answers api "$(pr_answer MERGED "$API_PR" 600)"
  gh_answers web "$(pr_answer MERGED "$WEB_PR" 600)"
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "the watch exited $MERGES_CODE: $MERGES_OUT"
  [ "$(abc1_rows | tail -n 1)" = 'pr done merged' ] || { fail "the watch did not record the merge: $(abc1_rows) $MERGES_OUT"; return; }
  local day
  day=$(store_q "select date(at, 'localtime') from handoffs where card = 'ABC-1' and next = 'merged'")
  digest_row demo ABC-2 "$(store_q "select at from handoffs where card = 'ABC-1' and next = 'merged'")" pr answered '' '' \
    'merged by ocnus, as the human approved'
  digest_row demo ABC-2 "$(store_q "select at from handoffs where card = 'ABC-1' and next = 'merged'")" pr done merged \
    'Merged on GitHub: https://github.com/acme/api/pull/9. Recorded by ocnus.'
  rm -rf "$TMP/linear" "$TMP/curl-calls.log"
  stub_linear
  linear_answers "$(titles_answer ABC-1 'First card' ABC-2 'Second card')"
  digest_run demo "$day" --json
  digest_holds '[.cards[] | {card, title, pulls}] | sort_by(.card) == [
      {card: "ABC-1", title: "First card", pulls: ["https://github.com/acme/api/pull/7", "https://github.com/acme/web/pull/8"]},
      {card: "ABC-2", title: "Second card", pulls: ["https://github.com/acme/api/pull/9"]}]' \
    'the digest does not list both cards with their links'
}

# A day with no card merged on it says that nothing shipped, in words and
# in JSON, and so does a space with no hand-offs, every space, and a machine
# with no store, asking Linear nothing.
case_digest_with_nothing_merged_says_so() {
  digest_spaces
  merged_cards
  titles_given
  digest_run demo 2026-11-26
  [ "$out" = "Nothing shipped in 'demo' on 2026-11-26." ] || fail "a day with no merge did not say so: $out"
  digest_run demo 2026-11-26 --json
  digest_holds '.cards == [] and .titles == null and .spaces == ["demo"] and .day == "2026-11-26"' 'the JSON with no merge is not empty'
  digest_run --all 2026-11-26
  [ "$out" = "Nothing shipped in any space on 2026-11-26." ] || fail "every space with no merge did not say so: $out"
  "$E" space new empty >/dev/null || fail "could not make the space empty"
  digest_run empty 2026-11-28
  [ "$out" = "Nothing shipped in 'empty' on 2026-11-28." ] || fail "a space with no hand-offs did not say so: $out"
  [ "$(curl_count)" = 0 ] || fail "asked Linear with nothing merged: $(curl_calls)"
  rm -f "$HOME/.config/ocnus/ocnus.db"
  digest_run demo 2026-11-28
  [ "$out" = "Nothing shipped in 'demo' on 2026-11-28." ] || fail "with no store it did not say nothing shipped: $out"
}

# Any day can be asked for, a past one or today. With no day, it is today
# so far: a card merged seconds ago is in it, and the JSON's day ends now.
case_digest_gives_any_day_and_today_so_far() {
  digest_spaces
  merged_cards
  titles_given
  digest_run demo 2026-11-27
  [ "$out" = "Shipped in 'demo' on 2026-11-27, newest first:
  ABC-2  merged 22:00
    https://github.com/acme/api/pull/5" ] || fail "a past day's digest is not as it should be: $out"
  digest_row demo ABC-9 2026-11-29T11:59:50Z pr done merged "$(merged_on https://github.com/acme/api/pull/11)"
  digest_row demo ABC-10 2026-11-29T12:00:00Z pr done merged "$(merged_on https://github.com/acme/api/pull/12)"
  rm -rf "$TMP/linear" "$TMP/curl-calls.log"
  stub_linear
  linear_answers "$(titles_answer ABC-9 'Just now' ABC-10 'This second')"
  digest_run demo
  [ "$out" = "Shipped in 'demo' on 2026-11-29 so far, newest first:
  ABC-10  merged 12:00  This second
    https://github.com/acme/api/pull/12
  ABC-9   merged 11:59  Just now
    https://github.com/acme/api/pull/11" ] || fail "today's digest is not as it should be: $out"
  digest_run demo --json
  digest_holds '.day == "2026-11-29" and .from == "2026-11-29T00:00:00Z" and .to == "2026-11-29T12:00:00Z"
    and ([.cards[] | .card] == ["ABC-10", "ABC-9"])' 'the JSON of today does not end now'
}

# What it cannot read stops it, saying why, and it changes nothing: a day
# that is not a date, one to come, a space that is not there, and words it
# does not take.
case_digest_refuses_what_it_cannot_read() {
  digest_spaces
  local before d
  before=$(store_q 'select count(*) from handoffs')
  digest_refused 'usage: ocnus task digest <space>'
  digest_refused "there is no ocnus space called 'nope'" nope
  digest_refused 'usage: ocnus task digest' demo 2026-11-28 2026-11-27
  digest_refused 'usage: ocnus task digest' --all demo 2026-11-28
  digest_refused 'usage: ocnus task digest' demo --day 2026-11-28
  for d in yesterday 7d 2026-02-30 2026-11-01..2026-11-02 26-11-28; do
    digest_refused "'$d' is not a day: give a date like 2026-11-29" demo "$d"
  done
  digest_refused "'2026-11-30' has not started yet" demo 2026-11-30
  [ "$(store_q 'select count(*) from handoffs')" = "$before" ] || fail "a refused digest changed the store"
}

# Fail unless `task digest` with the arguments after $1 exits 1, saying $1.
#   digest_refused <what it says> [<argument>...]
digest_refused() {
  local want=$1 code=0 said
  shift
  said=$("$E" task digest "$@" 2>&1) || code=$?
  [ "$code" = 1 ] || fail "task digest $* exited $code, not 1: $said"
  case $said in *"$want"*) ;; *) fail "task digest $* did not say '$want': $said" ;; esac
}

# The help lists it, and its docs file, linked from README.md's Tasks
# group, says what it lists, in words and as JSON; the docs on every space
# at once name its --all.
case_digest_is_in_the_help_and_the_docs() {
  local help doc=guide/tasks/task-digest.md text key
  help=$("$E" help)
  case $help in *'ocnus task digest <space> [<day>] [--json]'*'ocnus task digest --all [<day>] [--json]'*) ;;
    *) fail "ocnus help does not list task digest" ;; esac
  grep -qF "[Tasks: \`task digest\`]($doc)" "$ROOT/README.md" || fail "README.md's Tasks group does not link $doc"
  text=$(cat "$ROOT/$doc" 2>/dev/null) || { fail "there is no $doc"; return; }
  for key in 'ocnus task digest my-space' '--all' '--json' 'so far' 'Nothing shipped' 'its last slice merged' \
      'Titles are not shown' '"pulls"' '"last_slice"' '"titles"' 'task-report.md'; do
    case $text in *"$key"*) ;; *) fail "$doc does not say: $key" ;; esac
  done
  grep -qF 'ocnus task digest --all' "$ROOT/guide/tasks/every-space-at-once.md" ||
    fail "guide/tasks/every-space-at-once.md does not name ocnus task digest --all"
}
