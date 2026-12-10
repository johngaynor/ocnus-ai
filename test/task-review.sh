# Tests for `ocnus task report`, `ocnus task findings` and `ocnus task miss`
# (cli/lib/review.sh). The report gives, for the cards merged in a period,
# the review rounds each took to pass, the questions it asked the human, the
# time it spent waiting on them and its misses, with totals for the period.
# The findings are those the review step recorded on the cards of a space in
# one repo, newest first. A miss is a merged card whose work needed a fix or
# a revert, with where the bug was. Sourced by test/run.sh.

# What the task areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/task.sh"

# --- tasks: the report on review rounds -------------------------------------

# 2026-11-29 12:00 UTC: now, for the report.
REPORT_NOW=1795953600

# The spaces demo and web, a store, and now REPORT_NOW in UTC: `date +%s`
# answers REPORT_NOW, and any other date runs as it would. The store is made
# by recording a hand-off of ABC-100, which never merges.
report_spaces() {
  export TZ=UTC
  "$E" space new demo >/dev/null || fail "could not make the space demo"
  "$E" space new web >/dev/null || fail "could not make the space web"
  printf '#!/usr/bin/env bash\n[ "$*" != +%%s ] || { echo %s; exit 0; }\nexec /bin/date "$@"\n' "$REPORT_NOW" > "$TMP/bin/date"
  chmod +x "$TMP/bin/date"
  "$E" task handoff demo ABC-100 >/dev/null <<< 'step: define
status: done
next: plan
summary: Set the type to feat.' || fail "could not make the store"
}

# Put a hand-off straight into the store, at a set time, with the risk tier
# the review step set when one is given.
#   hand_row <space> <card> <time> <step> <status> [<next>] [<risk>]
hand_row() {
  sqlite3 "$HOME/.config/ocnus/ocnus.db" "insert into handoffs (at, space, card, step, status, next, answer${7:+, risk})
    values ('$3', '$1', '$2', '$4', '$5', nullif('${6:-}', ''),
      case when '$5' = 'answered' then 'yes' end${7:+, '$7'});" || fail "could not put $2's $4 $5 row at $3"
}

# The cards of the report's cases, each a line of its rows: the time, then
# the step, its status and its next.
#   - ABC-1 merged 2026-11-20 16:00 after two review rounds, and two more
#     that came after it had passed, once the default branch was merged in,
#     which count for nothing. It asked two questions, waited on for 10m and 5m.
#   - ABC-2, a sliced card, merged on 2026-11-25 10:00 when its last slice
#     did, with no review of its own, and one question, waited on for 2m.
#   - ABC-3 merged on 2026-10-01 12:00, before the 30 days back from now,
#     after one review round and with one question, waited on for 1h.
#   - ABC-4 was closed at its plan, and ABC-5 passed its review step but has
#     not merged, so neither is in any report.
#   - web's ABC-9 merged on 2026-11-27 09:00, after one review round, with
#     no question.
report_cards() {
  local space=demo card='' line
  while IFS= read -r line; do
    case $line in
      '') continue ;;
      demo* | web*) set -- $line; space=$1 card=$2; continue ;;
    esac
    # shellcheck disable=SC2086
    hand_row "$space" "$card" $line
  done <<'EOF'
demo ABC-1
2026-11-18T09:00:00Z new done define
2026-11-18T09:01:00Z define needs-human
2026-11-18T09:11:00Z define answered
2026-11-18T09:12:00Z define done plan
2026-11-18T09:20:00Z plan done breakdown
2026-11-18T09:21:00Z breakdown needs-human
2026-11-18T09:26:00Z breakdown answered
2026-11-18T09:27:00Z breakdown done start
2026-11-20T10:00:00Z start done refresh
2026-11-20T10:05:00Z refresh done build
2026-11-20T11:00:00Z build done review
2026-11-20T11:20:00Z review done build
2026-11-20T12:00:00Z build done review
2026-11-20T12:20:00Z review done pr
2026-11-20T13:00:00Z pr done review
2026-11-20T13:20:00Z review done pr
2026-11-20T14:00:00Z pr done review
2026-11-20T14:20:00Z review done pr
2026-11-20T16:00:00Z pr done merged
demo ABC-2
2026-11-21T09:00:00Z new done define
2026-11-21T09:05:00Z define done plan
2026-11-21T09:10:00Z plan done breakdown
2026-11-21T09:11:00Z breakdown needs-human
2026-11-21T09:13:00Z breakdown answered
2026-11-21T09:14:00Z breakdown done start
2026-11-25T10:00:00Z merged done merged
demo ABC-3
2026-09-30T09:00:00Z start done refresh
2026-09-30T09:10:00Z refresh needs-human
2026-09-30T10:10:00Z refresh answered
2026-09-30T10:20:00Z refresh done build
2026-09-30T11:00:00Z build done review
2026-09-30T11:30:00Z review done pr
2026-10-01T12:00:00Z pr done merged
demo ABC-4
2026-11-22T09:00:00Z new done define
2026-11-22T09:05:00Z define done plan
2026-11-22T09:10:00Z plan done merged
demo ABC-5
2026-11-22T10:00:00Z start done refresh
2026-11-22T10:05:00Z refresh done build
2026-11-22T11:00:00Z build done review
2026-11-22T11:30:00Z review done pr
web ABC-9
2026-11-27T07:00:00Z start done refresh
2026-11-27T07:05:00Z refresh done build
2026-11-27T08:00:00Z build done review
2026-11-27T08:30:00Z review done pr
2026-11-27T09:00:00Z pr done merged
EOF
}

# Run `task report` with the arguments given, and keep what it printed in
# out; fail when it exits non-zero or says anything on stderr.
report_run() {
  local code=0 err
  out=$("$E" task report "$@" 2>"$TMP/report-err") || code=$?
  err=$(cat "$TMP/report-err")
  [ "$code" = 0 ] || fail "task report $* exited $code: $err"
  [ -z "$err" ] || fail "task report $* said on stderr: $err"
}

# Fail unless the report in out has the line $1, as it is.
report_has() { grep -qxF -- "$1" <<<"$out" || fail "no line '$1' in: $out"; }

# Fail unless the JSON in out holds, by the jq test $1, saying $2.
report_holds() { jq -e "$1" <<< "$out" >/dev/null 2>&1 || fail "$2: $out"; }

# Each card merged in the period is a line of its own, newest first, with
# the review rounds it took to pass, the questions it asked and how long it
# waited on the human; the totals follow. A round once the card has passed
# its review step counts for nothing, a sliced card that had no review shows
# none, and a card merged outside the period, one closed before it was built
# and one not merged are left out, as is another space's card.
case_report_gives_each_cards_rounds_questions_and_waits() {
  report_spaces
  report_cards
  report_run demo
  [ "$out" = "Cards merged in 'demo' from 2026-10-30 12:00 to 2026-11-29 12:00 (30d), newest first:
  ABC-2  merged 2026-11-25 10:00  not reviewed      no risk tier  1 question    waited 2m 00s
  ABC-1  merged 2026-11-20 16:00  2 review rounds   no risk tier  2 questions   waited 15m 00s
In all, 2 cards:
  review rounds to pass  2 over 1 reviewed card, 2.0 per reviewed card
  questions              3, 1.5 per card
  waiting on the human   17m 00s, 8m 30s per card
  misses                 0, 0.0 per card" ] || fail "the report is not as it should be: $out"
}

# The period takes the words `host report` takes: <n>d or <n>h back from
# now, a day, or two days and every day between. 30 days is the default.
case_report_takes_each_kind_of_period() {
  report_spaces
  report_cards
  report_run demo 7d
  report_has "Cards merged in 'demo' from 2026-11-22 12:00 to 2026-11-29 12:00 (7d), newest first:"
  report_has '  ABC-2  merged 2026-11-25 10:00  not reviewed      no risk tier  1 question    waited 2m 00s'
  case $out in *ABC-1*) fail "7d holds ABC-1, which merged before it: $out" ;; esac
  report_run demo 2026-11-20
  report_has "Cards merged in 'demo' from 2026-11-20 00:00 to 2026-11-21 00:00 (2026-11-20), newest first:"
  report_has '  ABC-1  merged 2026-11-20 16:00  2 review rounds   no risk tier  2 questions   waited 15m 00s'
  case $out in *ABC-2*) fail "2026-11-20 holds ABC-2, which merged after it: $out" ;; esac
  report_run demo 2026-09-01..2026-11-20
  report_has '  ABC-1  merged 2026-11-20 16:00  2 review rounds   no risk tier  2 questions   waited 15m 00s'
  report_has '  ABC-3  merged 2026-10-01 12:00  1 review round    no risk tier  1 question    waited 1h 00m'
  report_has 'In all, 2 cards:'
  report_has '  review rounds to pass  3 over 2 reviewed cards, 1.5 per reviewed card'
  report_has '  waiting on the human   1h 15m, 37m 30s per card'
  # Today ends now, and holds what merged up to now.
  hand_row demo ABC-6 2026-11-29T11:00:00Z pr done merged
  hand_row demo ABC-7 2026-11-29T12:00:00Z pr done merged
  report_run demo 2026-11-29
  report_has "Cards merged in 'demo' from 2026-11-29 00:00 to 2026-11-29 12:00 (2026-11-29), newest first:"
  report_has '  ABC-7  merged 2026-11-29 12:00  not reviewed      no risk tier  no question   no wait'
  report_has '  ABC-6  merged 2026-11-29 11:00  not reviewed      no risk tier  no question   no wait'
  report_has '  review rounds to pass  no card was reviewed'
  report_has '  questions              0, 0.0 per card'
  report_has '  waiting on the human   0s, 0s per card'
}

# With --all, the report covers every space, each card with its space, and
# its totals are those of every space.
case_report_all_covers_every_space() {
  report_spaces
  report_cards
  report_run --all
  [ "$out" = "Cards merged in every space from 2026-10-30 12:00 to 2026-11-29 12:00 (30d), newest first:
  web   ABC-9  merged 2026-11-27 09:00  1 review round    no risk tier  no question   no wait
  demo  ABC-2  merged 2026-11-25 10:00  not reviewed      no risk tier  1 question    waited 2m 00s
  demo  ABC-1  merged 2026-11-20 16:00  2 review rounds   no risk tier  2 questions   waited 15m 00s
In all, 3 cards:
  review rounds to pass  3 over 2 reviewed cards, 1.5 per reviewed card
  questions              3, 1.0 per card
  waiting on the human   17m 00s, 5m 40s per card
  misses                 0, 0.0 per card" ] || fail "the report on every space is not as it should be: $out"
  report_run web 30d
  report_has '  ABC-9  merged 2026-11-27 09:00  1 review round    no risk tier  no question   no wait'
  case $out in *ABC-1* | *ABC-2*) fail "web's report holds demo's cards: $out" ;; esac
}

# --json gives the same cards and totals as one JSON value, for a program
# to compare two periods by.
case_report_json_gives_the_same_cards_and_totals() {
  report_spaces
  report_cards
  report_run demo --json
  [ "$(printf '%s\n' "$out" | wc -l | tr -d ' ')" = 1 ] || fail "the JSON is not one line: $out"
  report_holds '.spaces == ["demo"] and .period == "30d"
    and .from == "2026-10-30T12:00:00Z" and .to == "2026-11-29T12:00:00Z"' 'the JSON does not give the period'
  report_holds '.cards == [
      {space: "demo", card: "ABC-2", merged: "2026-11-25T10:00:00Z", rounds: null, risk: null, questions: 1,
        waited_seconds: 120, waited: "2m 00s", misses: []},
      {space: "demo", card: "ABC-1", merged: "2026-11-20T16:00:00Z", rounds: 2, risk: null, questions: 2,
        waited_seconds: 900, waited: "15m 00s", misses: []}]' 'the JSON does not give each card'
  report_holds '.totals == {cards: 2, reviewed: 1, rounds: 2, rounds_per_reviewed: 2, questions: 3,
      questions_per_card: 1.5, waited_seconds: 1020, waited: "17m 00s",
      waited_per_card_seconds: 510, waited_per_card: "8m 30s", misses: 0, misses_per_card: 0}' 'the JSON does not give the totals'
  report_run --all 30d --json
  report_holds '.spaces == ["demo", "web"] and ([.cards[] | .space + " " + .card] == ["web ABC-9", "demo ABC-2", "demo ABC-1"])
    and .totals.cards == 3 and .totals.rounds_per_reviewed == 1.5 and .totals.questions_per_card == 1
    and .totals.waited_per_card_seconds == 340' 'the JSON on every space does not give every card'
}

# Each card's risk tier is the one its last review done row with a tier
# gives, high, normal or low, and none for a card with no such row, in words
# and in JSON. ABC-11's tier went from normal to high between its two rounds,
# and ABC-15's last round has no tier, so it keeps the one before.
case_report_gives_each_cards_risk_tier() {
  report_spaces
  hand_row demo ABC-11 2026-11-26T08:00:00Z review done build normal
  hand_row demo ABC-11 2026-11-26T09:00:00Z review done pr high
  hand_row demo ABC-11 2026-11-26T10:00:00Z pr done merged
  hand_row demo ABC-12 2026-11-27T09:00:00Z review done pr low
  hand_row demo ABC-12 2026-11-27T10:00:00Z pr done merged
  hand_row demo ABC-13 2026-11-28T09:00:00Z review done pr normal
  hand_row demo ABC-13 2026-11-28T10:00:00Z pr done merged
  hand_row demo ABC-14 2026-11-28T11:00:00Z review done pr
  hand_row demo ABC-14 2026-11-28T12:00:00Z pr done merged
  hand_row demo ABC-15 2026-11-25T08:00:00Z review done pr low
  hand_row demo ABC-15 2026-11-25T09:00:00Z pr done review
  hand_row demo ABC-15 2026-11-25T09:30:00Z review done pr
  hand_row demo ABC-15 2026-11-25T10:00:00Z pr done merged
  # A tier recorded after the merge is not the card's.
  hand_row demo ABC-14 2026-11-28T13:00:00Z review done pr high
  report_run demo
  report_has '  ABC-14  merged 2026-11-28 12:00  1 review round    no risk tier  no question   no wait'
  report_has '  ABC-13  merged 2026-11-28 10:00  1 review round    normal risk   no question   no wait'
  report_has '  ABC-12  merged 2026-11-27 10:00  1 review round    low risk      no question   no wait'
  report_has '  ABC-11  merged 2026-11-26 10:00  2 review rounds   high risk     no question   no wait'
  report_has '  ABC-15  merged 2026-11-25 10:00  1 review round    low risk      no question   no wait'
  report_run demo --json
  report_holds '[.cards[] | {card, risk}] == [{card: "ABC-14", risk: null}, {card: "ABC-13", risk: "normal"},
      {card: "ABC-12", risk: "low"}, {card: "ABC-11", risk: "high"}, {card: "ABC-15", risk: "low"}]' \
    'the JSON does not give each card its tier'
}

# A store made before the risk line has no column for it: the report reads
# it as it is, every card with no tier, and changes nothing.
case_report_reads_a_store_from_before_the_risk_line() {
  report_spaces
  local db=$HOME/.config/ocnus/ocnus.db sum
  rm -f "$db"
  sqlite3 -init /dev/null "$db" 'create table handoffs (
    id integer primary key, at text not null, space text not null,
    card text not null, step text not null, status text not null,
    next text, summary text, flags text, question text, options text,
    answer text, reason text, approved text, closed text);' || fail "could not make a store as it was before"
  hand_row demo ABC-11 2026-11-26T09:00:00Z review done pr
  hand_row demo ABC-11 2026-11-26T10:00:00Z pr done merged
  sum=$(cksum < "$db")
  report_run demo
  report_has '  ABC-11  merged 2026-11-26 10:00  1 review round    no risk tier  no question   no wait'
  report_run demo --json
  report_holds '.cards[0].risk == null' 'the JSON gives a tier from a store with none'
  [ "$(cksum < "$db")" = "$sum" ] || fail "the report changed a store from before"
}

# A period with no card merged in it says so, in words and in JSON, and so
# does a space with no hand-offs at all.
case_report_with_no_card_merged_says_so() {
  report_spaces
  report_cards
  report_run demo 2026-11-26..2026-11-28
  [ "$out" = "No card merged in 'demo' from 2026-11-26 00:00 to 2026-11-29 00:00 (2026-11-26..2026-11-28)." ] ||
    fail "a period with no merge did not say so: $out"
  report_run demo 2026-11-26..2026-11-28 --json
  report_holds '.cards == [] and .totals == {cards: 0, reviewed: 0, rounds: 0, rounds_per_reviewed: null,
      questions: 0, questions_per_card: null, waited_seconds: 0, waited: "0s",
      waited_per_card_seconds: null, waited_per_card: null, misses: 0, misses_per_card: null}' 'the JSON with no merge is not empty'
  report_run --all 1h
  [ "$out" = "No card merged in any space from 2026-11-29 11:00 to 2026-11-29 12:00 (1h)." ] ||
    fail "every space with no merge did not say so: $out"
  "$E" space new empty >/dev/null || fail "could not make the space empty"
  report_run empty
  [ "$out" = "No card merged in 'empty' from 2026-10-30 12:00 to 2026-11-29 12:00 (30d)." ] ||
    fail "a space with no hand-offs did not say so: $out"
}

# With no hand-offs recorded on the machine at all, there is no store, and
# the report says no card merged.
case_report_with_no_store_says_so() {
  export TZ=UTC
  "$E" space new demo >/dev/null || fail "could not make the space demo"
  report_run demo 7d
  case $out in "No card merged in 'demo' from "*' (7d).') ;; *) fail "with no store it did not say no card merged: $out" ;; esac
  report_run demo --json
  report_holds '.cards == [] and .totals.cards == 0' 'with no store the JSON is not empty'
}

# What it cannot report on stops it, saying why, and it changes nothing.
case_report_refuses_what_it_cannot_read() {
  report_spaces
  local before p
  before=$(sqlite3 "$HOME/.config/ocnus/ocnus.db" 'select count(*) from handoffs')
  report_refused 'usage: ocnus task report <space>'
  report_refused "there is no ocnus space called 'nope'" nope
  report_refused 'usage: ocnus task report' demo 7d 1h
  report_refused 'usage: ocnus task report' --all demo 7d
  report_refused 'usage: ocnus task report' demo --since 7d
  for p in 0d 7w yesterday 2026-02-30; do
    report_refused "a period is <n>d or <n>h back from now" demo "$p"
  done
  report_refused "'2026-11-29..2026-11-01' ends before it starts" demo 2026-11-29..2026-11-01
  report_refused "'2026-12-01' has not started yet" demo 2026-12-01
  [ "$(sqlite3 "$HOME/.config/ocnus/ocnus.db" 'select count(*) from handoffs')" = "$before" ] ||
    fail "a refused report changed the store"
}

# Fail unless `task report` with the arguments after $1 exits 1, saying $1.
#   report_refused <what it says> [<argument>...]
report_refused() {
  local want=$1 code=0 said
  shift
  said=$("$E" task report "$@" 2>&1) || code=$?
  [ "$code" = 1 ] || fail "task report $* exited $code, not 1: $said"
  case $said in *"$want"*) ;; *) fail "task report $* did not say '$want': $said" ;; esac
}

# The help lists it, and its docs file, linked from README.md's Tasks
# group, says what each of its numbers counts.
case_report_is_in_the_help_and_the_docs() {
  local help doc=guide/tasks/task-report.md text key
  help=$("$E" help)
  case $help in *'ocnus task report <space> [<period>] [--json]'*'ocnus task report --all [<period>] [--json]'*) ;;
    *) fail "ocnus help does not list task report" ;; esac
  grep -qF "[Tasks: \`task report\`]($doc)" "$ROOT/README.md" || fail "README.md's Tasks group does not link $doc"
  text=$(cat "$ROOT/$doc" 2>/dev/null) || { fail "there is no $doc"; return; }
  for key in 'ocnus task report my-space' '--all' '--json' '30d' 'review rounds to pass' 'not reviewed' \
      'questions' 'waiting on the human' 'No card merged' 'high risk' 'no risk tier' 'review-md.md' \
      'misses' 'miss:' 'task-miss.md'; do
    case $text in *"$key"*) ;; *) fail "$doc does not say: $key" ;; esac
  done
}

# --- tasks: the findings of earlier cards -----------------------------------

# Put a review done row straight into the store, at a set time, with the
# findings of its round as the findings: line gives them.
#   finding_row <space> <card> <time> <next> <findings>
finding_row() {
  sqlite3 "$HOME/.config/ocnus/ocnus.db" "insert into handoffs (at, space, card, step, status, next, findings)
    values ('$3', '$1', '$2', 'review', 'done', '$4', '$5');" || fail "could not put $2's review row at $3"
}

# The findings of the findings cases, in demo and web:
#   - demo's ABC-11 had two rounds: the first found an unquoted variable in
#     ocnus and a typo in web, and the second the unquoted variable again.
#   - demo's ABC-12 found a Critical and a Minor finding in ocnus, a day
#     later, and ABC-13 found nothing.
#   - demo's ABC-15 found one in ocnus-site, whose name only starts as
#     ocnus's does, and web's ABC-9 one in ocnus, in another space.
findings_cards() {
  finding_row demo ABC-11 2026-11-26T09:00:00Z build 'Important ocnus: unquoted variable | Minor web: typo in a label'
  finding_row demo ABC-11 2026-11-26T10:00:00Z pr 'Important ocnus:  unquoted variable'
  finding_row demo ABC-12 2026-11-27T09:00:00Z pr 'Minor ocnus: comment says the wrong file|Critical ocnus: rm on an empty path'
  hand_row demo ABC-13 2026-11-28T09:00:00Z review done pr
  finding_row demo ABC-15 2026-11-25T09:00:00Z pr 'Important ocnus-site: unquoted variable'
  finding_row web ABC-9 2026-11-27T10:00:00Z pr 'Important ocnus: missing error check'
}

# Run `task findings` with the arguments given, and keep what it printed in
# out; fail when it exits non-zero or says anything on stderr.
findings_run() {
  local code=0 err
  out=$("$E" task findings "$@" 2>"$TMP/findings-err") || code=$?
  err=$(cat "$TMP/findings-err")
  [ "$code" = 0 ] || fail "task findings $* exited $code: $err"
  [ -z "$err" ] || fail "task findings $* said on stderr: $err"
}

# Each finding the review step recorded on a card of the space in the repo
# is a line of its own, newest first, with its card, the time of its round,
# its grade and its class of bug, most severe first within a round. A class
# a card found in two rounds is listed once, at the later. A finding in
# another repo, or in another space, is not listed.
case_findings_lists_earlier_cards_findings_in_a_repo() {
  report_spaces
  findings_cards
  findings_run demo ocnus
  [ "$out" = "Findings recorded on cards in the repo ocnus of 'demo', newest first:
  ABC-12  2026-11-27 09:00  Critical   rm on an empty path
  ABC-12  2026-11-27 09:00  Minor      comment says the wrong file
  ABC-11  2026-11-26 10:00  Important  unquoted variable" ] || fail "the findings in ocnus are not as they should be: $out"
  findings_run demo web
  [ "$out" = "Findings recorded on cards in the repo web of 'demo', newest first:
  ABC-11  2026-11-26 09:00  Minor      typo in a label" ] || fail "the findings in web are not as they should be: $out"
  findings_run web ocnus
  [ "$out" = "Findings recorded on cards in the repo ocnus of 'web', newest first:
  ABC-9  2026-11-27 10:00  Important  missing error check" ] || fail "web's findings in ocnus are not as they should be: $out"
}

# With no finding recorded in the repo, it says so: for a repo no card
# found anything in, for a space with no hand-offs, with no store at all,
# and for a store made before the findings line, which it reads as it is,
# changing nothing.
case_findings_says_when_there_are_none() {
  export TZ=UTC
  "$E" space new solo >/dev/null || fail "could not make the space solo"
  findings_run solo ocnus
  [ "$out" = "No findings recorded on any card in the repo ocnus of 'solo'." ] || fail "with no store it did not say so: $out"
  report_spaces
  findings_cards
  findings_run demo api
  [ "$out" = "No findings recorded on any card in the repo api of 'demo'." ] || fail "a repo with none did not say so: $out"
  "$E" space new empty >/dev/null || fail "could not make the space empty"
  findings_run empty ocnus
  [ "$out" = "No findings recorded on any card in the repo ocnus of 'empty'." ] || fail "a space with none did not say so: $out"
  local db=$HOME/.config/ocnus/ocnus.db sum
  rm -f "$db"
  sqlite3 -init /dev/null "$db" 'create table handoffs (
    id integer primary key, at text not null, space text not null,
    card text not null, step text not null, status text not null,
    next text, summary text, flags text, question text, options text,
    answer text, reason text, approved text, closed text, risk text);' || fail "could not make a store as it was before"
  hand_row demo ABC-11 2026-11-26T09:00:00Z review done pr
  sum=$(cksum < "$db")
  findings_run demo ocnus
  [ "$out" = "No findings recorded on any card in the repo ocnus of 'demo'." ] || fail "a store from before did not say so: $out"
  [ "$(cksum < "$db")" = "$sum" ] || fail "task findings changed a store from before"
}

# What it cannot read stops it, saying why, and it changes nothing.
case_findings_refuses_what_it_cannot_read() {
  report_spaces
  local before
  before=$(sqlite3 "$HOME/.config/ocnus/ocnus.db" 'select count(*) from handoffs')
  findings_refused 'usage: ocnus task findings <space> <repo>'
  findings_refused 'usage: ocnus task findings <space> <repo>' demo
  findings_refused 'usage: ocnus task findings <space> <repo>' demo ocnus web
  findings_refused 'usage: ocnus task findings <space> <repo>' demo --json
  findings_refused 'usage: ocnus task findings <space> <repo>' demo 'two words'
  findings_refused 'usage: ocnus task findings <space> <repo>' demo 'ocnus:'
  findings_refused "there is no ocnus space called 'nope'" nope ocnus
  [ "$(sqlite3 "$HOME/.config/ocnus/ocnus.db" 'select count(*) from handoffs')" = "$before" ] ||
    fail "a refused task findings changed the store"
}

# Fail unless `task findings` with the arguments after $1 exits 1, saying $1.
#   findings_refused <what it says> [<argument>...]
findings_refused() {
  local want=$1 code=0 said
  shift
  said=$("$E" task findings "$@" 2>&1) || code=$?
  [ "$code" = 1 ] || fail "task findings $* exited $code, not 1: $said"
  case $said in *"$want"*) ;; *) fail "task findings $* did not say '$want': $said" ;; esac
}

# The help lists it, and its docs file, linked from README.md's Tasks
# group, says what it lists and what the review step does with it.
case_findings_is_in_the_help_and_the_docs() {
  local help doc=guide/tasks/task-findings.md text key
  help=$("$E" help)
  case $help in *'ocnus task findings <space> <repo>'*) ;; *) fail "ocnus help does not list task findings" ;; esac
  grep -qF "[Tasks: \`task findings\`]($doc)" "$ROOT/README.md" || fail "README.md's Tasks group does not link $doc"
  text=$(cat "$ROOT/$doc" 2>/dev/null) || { fail "there is no $doc"; return; }
  for key in 'ocnus task findings my-space' 'newest first' 'findings:' 'No findings recorded' \
      '**Seen before:**' 'review-step.md' 'review-md.md'; do
    case $text in *"$key"*) ;; *) fail "$doc does not say: $key" ;; esac
  done
}

# --- tasks: the misses ------------------------------------------------------

# The spaces of the report's cases, with the repos api and web in demo, each
# with its origin on GitHub, as acme/api and acme/web (on_github).
miss_spaces() {
  local r
  report_spaces
  for r in api web; do
    make_git_repo "$HOME/Dev/$r"
    on_github "$HOME/Dev/$r"
    "$E" space add demo "$HOME/Dev/$r" >/dev/null || fail "could not add $r to demo"
  done
}

# Put a card's merge straight into the store, at a set time, with the
# summary given, as ocnus's watch writes it (merge_record): a row of pr done
# with merged next, or of the step given, as merged for a sliced card's.
#   merge_row <space> <card> <time> <summary> [<step>]
merge_row() {
  local summary
  summary=$(printf '%s' "$4" | sed "s/'/''/g")
  sqlite3 "$HOME/.config/ocnus/ocnus.db" "insert into handoffs (at, space, card, step, status, next, summary)
    values ('$3', '$1', '$2', '${5:-pr}', 'done', 'merged', '$summary');" || fail "could not put $2's merge at $3"
}

# The summary ocnus's watch writes for a merge of the pull requests given.
#   watch_summary <URL>...
watch_summary() { local IFS=,; printf "Merged on GitHub: %s. Recorded by ocnus's watch." "$(printf '%s' "$*" | sed 's/,/, /g')"; }

# How many misses the store holds: 0 with no store, or no misses table.
miss_count() {
  local db=$HOME/.config/ocnus/ocnus.db
  if [ ! -e "$db" ] || [ "$(sqlite3 "$db" "select count(*) from sqlite_master where name = 'misses'")" != 1 ]; then
    echo 0
    return
  fi
  sqlite3 "$db" 'select count(*) from misses'
}

# Each miss in the store, a line each, oldest first: its space, card, repo,
# path, line, fix, revert and pull request, - for none.
miss_rows() {
  sqlite3 -separator ' ' "$HOME/.config/ocnus/ocnus.db" "select space, card, repo, path, line,
    coalesce(fix, '-'), coalesce(revert, '-'), coalesce(pull, '-') from misses order by id"
}

# Run `task miss` with the arguments given, and keep what it printed in out;
# fail when it exits non-zero or says anything on stderr.
miss_run() {
  local code=0 err
  out=$("$E" task miss "$@" 2>"$TMP/miss-err") || code=$?
  err=$(cat "$TMP/miss-err")
  [ "$code" = 0 ] || fail "task miss $* exited $code: $err"
  [ -z "$err" ] || fail "task miss $* said on stderr: $err"
}

# Fail unless `task miss` with the arguments after $1 exits 1, saying $1,
# and records nothing.
#   miss_refused <what it says> [<argument>...]
miss_refused() {
  local want=$1 code=0 said before
  shift
  before=$(miss_count)
  said=$("$E" task miss "$@" 2>&1) || code=$?
  [ "$code" = 1 ] || fail "task miss $* exited $code, not 1: $said"
  case $said in *"$want"*) ;; *) fail "task miss $* did not say '$want': $said" ;; esac
  [ "$(miss_count)" = "$before" ] || fail "a refused task miss $* recorded a miss"
}

# A miss on a merged card is recorded with the card that fixed it or the
# commit that reverted it, the file and line of the bug, and the card's pull
# request in that repo, from the summary of its merge. The card and the fix
# are taken in any case, and the commit is kept in lower case.
case_miss_records_a_fix_and_a_revert_with_the_pull_request() {
  local at=''
  miss_spaces
  merge_row demo ABC-1 2026-11-20T16:00:00Z "$(watch_summary "$API_PR" "$WEB_PR")"
  miss_run demo ABC-1 --at api/app/orders.py:31 --fix ABC-9
  [ "$out" = "Recorded a miss on ABC-1 in 'demo': api/app/orders.py:31, fixed by ABC-9, in $API_PR." ] ||
    fail "the fix was not recorded as it should be: $out"
  miss_run demo abc-1 --revert 1A2B3C4 --at 'web/src/orders/Orders Page.tsx:88'
  [ "$out" = "Recorded a miss on ABC-1 in 'demo': web/src/orders/Orders Page.tsx:88, reverted by 1a2b3c4, in $WEB_PR." ] ||
    fail "the revert was not recorded as it should be: $out"
  miss_run demo ABC-1 --fix abc-10 --at api/app/orders.py:40
  [ "$(miss_rows)" = "demo ABC-1 api app/orders.py 31 ABC-9 - $API_PR
demo ABC-1 web src/orders/Orders Page.tsx 88 - 1a2b3c4 $WEB_PR
demo ABC-1 api app/orders.py 40 ABC-10 - $API_PR" ] || fail "the store does not hold the misses as recorded: $(miss_rows)"
  # sqlite3 failing fails the case, as it did under pipefail. No miss at all
  # gives the here-string one empty line, which is not a miss.
  if ! at=$(sqlite3 "$HOME/.config/ocnus/ocnus.db" 'select at from misses') ||
    { [ -n "$at" ] && grep -qvE '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$' <<<"$at"; }; then
    fail "a miss has no time it was recorded: $at"
  fi
  # A merge recorded by the agent's own hand-off, or with the owner's name in
  # another case, names the pull request as well.
  merge_row demo ABC-2 2026-11-21T10:00:00Z 'Merged https://github.com/ACME/Api/pull/12 (and web).'
  miss_run demo ABC-2 --at api/x.sh:1 --fix ABC-11
  [ "$out" = "Recorded a miss on ABC-2 in 'demo': api/x.sh:1, fixed by ABC-11, in https://github.com/ACME/Api/pull/12." ] ||
    fail "the pull request was not found in the agent's words: $out"
}

# A card with no merge recorded in the space is refused, saying so, and
# nothing is recorded: one still being built, one closed before it was
# built, one merged in another space, one with no hand-offs, and any card on
# a machine with no store. A merge another machine recorded, as a pickup
# of a stack carries the merge of its slice below, is refused, naming that
# machine, since its misses go in that machine's report.
case_miss_refuses_a_card_with_no_merge() {
  miss_spaces
  report_cards
  local card
  for card in ABC-5 ABC-4 ABC-9 ABC-77; do
    miss_refused "$card has no merge recorded in 'demo'" demo "$card" --at api/app/orders.py:31 --fix ABC-90
  done
  merge_row demo ABC-60 2026-11-20T16:00:00Z "$(watch_summary "$API_PR")"
  sqlite3 "$HOME/.config/ocnus/ocnus.db" "update handoffs set origin = 'mac-a', origin_id = '7' where card = 'ABC-60'" ||
    fail "could not mark ABC-60's merge as mac-a's"
  miss_refused "ABC-60's merge was recorded on mac-a, which shipped it" demo ABC-60 --at api/app/orders.py:31 --fix ABC-90
  [ "$(sqlite3 "$HOME/.config/ocnus/ocnus.db" "select count(*) from sqlite_master where name = 'misses'")" = 0 ] ||
    fail "a refused task miss made the misses table"
  rm -f "$HOME/.config/ocnus/ocnus.db"
  miss_refused "ABC-1 has no merge recorded in 'demo'" demo ABC-1 --at api/app/orders.py:31 --fix ABC-90
  [ ! -e "$HOME/.config/ocnus/ocnus.db" ] || fail "a refused task miss made the store"
}

# What is not a miss is refused, saying why, and nothing is recorded: where
# the bug was not in the form <repo>/<path>:<line>, a repo not in the space,
# both or neither of --fix and --revert, a fix that is not a card, a revert
# that is not a commit, and arguments it does not take.
case_miss_refuses_what_is_not_a_miss() {
  miss_spaces
  merge_row demo ABC-1 2026-11-20T16:00:00Z "$(watch_summary "$API_PR")"
  local at
  for at in api api/app/orders.py api/app/orders.py:0 api/app/orders.py:x api/app/orders.py:3x \
      /app/orders.py:3 api/:3 api//etc/hosts:3 'api/app/orders.py: 3' 'two words/x.py:3'; do
    miss_refused "'--at $at' is not where a bug was" demo ABC-1 --at "$at" --fix ABC-9
  done
  miss_refused "'shop' is not one of the repos of 'demo' (api, web)" demo ABC-1 --at shop/app.py:3 --fix ABC-9
  miss_refused 'not both' demo ABC-1 --at api/app.py:3 --fix ABC-9 --revert 1a2b3c4
  miss_refused 'give what put the miss right' demo ABC-1 --at api/app.py:3
  local bad
  for bad in ABC 9-ABC ABC-9x 'ABC 9'; do
    miss_refused "'--fix $bad' is not a card ID" demo ABC-1 --at api/app.py:3 --fix "$bad"
  done
  for bad in 1a2b3c 1a2b3cg 'HEAD~1' 1a2b3c4d5e6f7a8b9c0d1a2b3c4d5e6f7a8b9c0d1; do
    miss_refused "'--revert $bad' is not a commit" demo ABC-1 --at api/app.py:3 --revert "$bad"
  done
  miss_refused "'nope' is not a card ID" demo nope --at api/app.py:3 --fix ABC-9
  miss_refused "there is no ocnus space called 'nope'" nope ABC-1 --at api/app.py:3 --fix ABC-9
  local usage='usage: ocnus task miss <space> <card> --at <repo>/<path>:<line> (--fix <card> | --revert <commit>)'
  miss_refused "$usage"
  miss_refused "$usage" demo ABC-1 --fix ABC-9
  miss_refused "$usage" demo --at api/app.py:3 --fix ABC-9
  miss_refused "$usage" demo ABC-1 extra --at api/app.py:3 --fix ABC-9
  miss_refused "$usage" demo ABC-1 --at api/app.py:3 --at api/app.py:4 --fix ABC-9
  miss_refused "$usage" demo ABC-1 --at api/app.py:3 --fix ABC-9 --fix ABC-10
  miss_refused "$usage" demo ABC-1 --at api/app.py:3 --fix
  miss_refused "$usage" demo ABC-1 --at api/app.py:3 --fix ABC-9 --json
  [ "$(miss_count)" = 0 ] || fail "a refused task miss recorded a miss: $(miss_rows)"
}

# When the card's merge names no pull request in the repo, the miss is
# recorded without one, and it says so, with why: a merge whose pull
# requests are all in another repo, a sliced card's merge, which names none,
# and a repo whose origin is not on GitHub.
case_miss_without_the_pull_request_says_so() {
  miss_spaces
  merge_row demo ABC-1 2026-11-20T16:00:00Z "$(watch_summary "$WEB_PR")"
  miss_run demo ABC-1 --at api/app/orders.py:31 --fix ABC-9
  [ "$out" = "Recorded a miss on ABC-1 in 'demo': api/app/orders.py:31, fixed by ABC-9.
  note      recorded without the pull request the bug came in by, since none was found in api: its merge names no pull request of acme/api." ] ||
    fail "a merge with no pull request in api did not say so: $out"
  merge_row demo ABC-2 2026-11-25T10:00:00Z \
    "ABC-21, the last of ABC-2's slices that was open, has merged, so ABC-2 counts as merged. Recorded by ocnus." merged
  miss_run demo ABC-2 --at web/src/a.ts:2 --revert 1a2b3c4
  case $out in *"recorded without the pull request the bug came in by, since none was found in web: its merge names no pull request of acme/web."*) ;;
    *) fail "a sliced card's merge did not say it names no pull request: $out" ;; esac
  make_git_repo "$HOME/Dev/shop"
  "$E" space add demo "$HOME/Dev/shop" >/dev/null || fail "could not add shop to demo"
  miss_run demo ABC-1 --at shop/app.py:3 --fix ABC-9
  case $out in *"since none was found in shop: its origin, "*", is not on GitHub."*) ;;
    *) fail "a repo whose origin is not on GitHub did not say so: $out" ;; esac
  [ "$(miss_rows)" = "demo ABC-1 api app/orders.py 31 ABC-9 - -
demo ABC-2 web src/a.ts 2 - 1a2b3c4 -
demo ABC-1 shop app.py 3 ABC-9 - -" ] || fail "the misses without a pull request are not in the store as they should be: $(miss_rows)"
}

# With the forge on GitLab, a miss is recorded with the merge request of its
# repo that the card's merge names, Merged on GitLab, from an SSH origin as
# from an https one, and with the project's path in any case, as GitLab
# takes it. A merge that names only other projects' merge requests, as one
# whose path only starts the same or the group's project above, records the
# miss without one, saying why. GitLab is asked nothing.
case_miss_records_a_gitlab_merge_request() {
  miss_spaces
  on_gitlab "$HOME/Dev/api" git@gitlab.com:team/sub/api.git
  on_gitlab "$HOME/Dev/web"
  stub_glab
  glab_forge
  local api=https://gitlab.com/team/sub/api/-/merge_requests/12 web=https://gitlab.com/acme/sub/web/-/merge_requests/14
  local upper=https://gitlab.com/Team/Sub/API/-/merge_requests/13
  merge_row demo ABC-1 2026-11-20T16:00:00Z "Merged on GitLab: $api. Recorded by ocnus's watch."
  miss_run demo ABC-1 --at api/app/orders.py:31 --fix ABC-9
  [ "$out" = "Recorded a miss on ABC-1 in 'demo': api/app/orders.py:31, fixed by ABC-9, in $api." ] ||
    fail "the miss was not recorded with the merge request of api: $out"
  merge_row demo ABC-2 2026-11-21T10:00:00Z "Merged on GitLab: $upper, $web. Recorded by ocnus's watch."
  miss_run demo ABC-2 --at api/x.sh:1 --fix ABC-11
  [ "$out" = "Recorded a miss on ABC-2 in 'demo': api/x.sh:1, fixed by ABC-11, in $upper." ] ||
    fail "the merge request of api, its path in another case, was not taken: $out"
  miss_run demo ABC-2 --at web/src/a.ts:2 --revert 1a2b3c4
  [ "$out" = "Recorded a miss on ABC-2 in 'demo': web/src/a.ts:2, reverted by 1a2b3c4, in $web." ] ||
    fail "the miss was not recorded with the merge request of web: $out"
  merge_row demo ABC-3 2026-11-22T10:00:00Z \
    "Merged on GitLab: https://gitlab.com/team/sub/api-docs/-/merge_requests/5, https://gitlab.com/team/api/-/merge_requests/6. Recorded by ocnus's watch."
  miss_run demo ABC-3 --at api/app/orders.py:31 --fix ABC-9
  [ "$out" = "Recorded a miss on ABC-3 in 'demo': api/app/orders.py:31, fixed by ABC-9.
  note      recorded without the merge request the bug came in by, since none was found in api: its merge names no merge request of team/sub/api." ] ||
    fail "a merge that names only other projects' merge requests did not say so: $out"
  [ "$(miss_rows)" = "demo ABC-1 api app/orders.py 31 ABC-9 - $api
demo ABC-2 api x.sh 1 ABC-11 - $upper
demo ABC-2 web src/a.ts 2 - 1a2b3c4 $web
demo ABC-3 api app/orders.py 31 ABC-9 - -" ] || fail "the store does not hold the misses as recorded: $(miss_rows)"
  [ "$(glab_count)" = 0 ] || fail "task miss asked GitLab: $(glab_calls)"
}

# The report gives each card's misses under its line, oldest first, whenever
# they were recorded, and their total; a card merged outside the period,
# with misses of its own, is in neither, nor is a card of another space.
# The JSON gives the same.
case_report_gives_each_cards_misses() {
  miss_spaces
  report_cards
  local db=$HOME/.config/ocnus/ocnus.db
  sqlite3 "$db" "update handoffs set summary = '$(watch_summary "$API_PR" "$WEB_PR" | sed "s/'/''/g")'
    where step = 'pr' and next = 'merged' and card in ('ABC-1', 'ABC-3')" || fail "could not name the pull requests"
  miss_run demo ABC-1 --at api/app/orders.py:31 --fix ABC-9
  miss_run demo ABC-1 --at web/src/Orders.tsx:88 --revert 1a2b3c4
  miss_run demo ABC-3 --at api/app/old.py:7 --fix ABC-8
  # web's own ABC-1, whose miss is not demo's ABC-1's, and web's ABC-9.
  sqlite3 "$db" "insert into misses (at, space, card, repo, path, line, fix) values
    ('2026-11-28T00:00:00Z', 'web', 'ABC-1', 'api', 'y.py', 2, 'ABC-98'),
    ('2026-11-28T00:00:00Z', 'web', 'ABC-9', 'api', 'x.py', 1, 'ABC-99')" || fail "could not put web's misses"
  report_run demo
  [ "$out" = "Cards merged in 'demo' from 2026-10-30 12:00 to 2026-11-29 12:00 (30d), newest first:
  ABC-2  merged 2026-11-25 10:00  not reviewed      no risk tier  1 question    waited 2m 00s
  ABC-1  merged 2026-11-20 16:00  2 review rounds   no risk tier  2 questions   waited 15m 00s
    miss: api/app/orders.py:31, fixed by ABC-9, in $API_PR
    miss: web/src/Orders.tsx:88, reverted by 1a2b3c4, in $WEB_PR
In all, 2 cards:
  review rounds to pass  2 over 1 reviewed card, 2.0 per reviewed card
  questions              3, 1.5 per card
  waiting on the human   17m 00s, 8m 30s per card
  misses                 2, 1.0 per card" ] || fail "the report does not give the misses as it should: $out"
  report_run demo 2026-09-01..2026-11-20
  report_has '    miss: api/app/old.py:7, fixed by ABC-8, in '"$API_PR"
  report_has '  misses                 3, 1.5 per card'
  report_run demo --json
  report_holds '[.cards[] | {card, misses: [.misses[] | del(.at)]}] == [{card: "ABC-2", misses: []},
      {card: "ABC-1", misses: [
        {repo: "api", path: "app/orders.py", line: 31, fix: "ABC-9", revert: null, pull: "'"$API_PR"'"},
        {repo: "web", path: "src/Orders.tsx", line: 88, fix: null, revert: "1a2b3c4", pull: "'"$WEB_PR"'"}]}]' \
    'the JSON does not give each card its misses'
  report_holds 'all(.cards[].misses[]; .at | test("^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]{8}Z$"))' \
    'the JSON does not give when each miss was recorded'
  report_holds '.totals.misses == 2 and .totals.misses_per_card == 1' 'the JSON does not give the misses in all'
  report_run --all
  report_has '  web   ABC-9  merged 2026-11-27 09:00  1 review round    no risk tier  no question   no wait'
  report_has '    miss: api/x.py:1, fixed by ABC-99'
  report_has '  misses                 3, 1.0 per card'
  case $out in *y.py*) fail "the report gives a miss of a card that has not merged: $out" ;; esac
}

# The help lists it, and its docs file, linked from README.md's Tasks
# group, says how to record a miss and what the report gives of it.
case_miss_is_in_the_help_and_the_docs() {
  local help doc=guide/tasks/task-miss.md text key
  help=$("$E" help)
  case $help in *'ocnus task miss <space> <card> --at <repo>/<path>:<line> (--fix <card> | --revert <commit>)'*) ;;
    *) fail "ocnus help does not list task miss" ;; esac
  grep -qF "[Tasks: \`task miss\`]($doc)" "$ROOT/README.md" || fail "README.md's Tasks group does not link $doc"
  text=$(cat "$ROOT/$doc" 2>/dev/null) || { fail "there is no $doc"; return; }
  for key in 'ocnus task miss my-space' '--fix' '--revert' '--at' 'no merge recorded' 'pull request' \
      'task-report.md'; do
    case $text in *"$key"*) ;; *) fail "$doc does not say: $key" ;; esac
  done
  grep -qF '**A miss**' "$ROOT/GLOSSARY.md" || fail "GLOSSARY.md does not say what a miss is"
}

# --- tasks: the misses replayed ---------------------------------------------

# The spaces of the misses' cases, with the stand-ins for gh and claude, the
# defect pass's profile where Claude Code finds it, and a folder of the
# case's own for what mktemp makes, so that what a replay leaves there shows.
replay_demo() {
  local agents=${CLAUDE_CONFIG_DIR:-$HOME/.claude}/agents
  miss_spaces
  stub_gh
  stub_brief_claude
  mkdir -p "$agents" "$TMP/scratch"
  cp "$REPO/agents/ocnus-defects.md" "$agents/"
  export TMPDIR=$TMP/scratch
}

# Merge a change into main at the origin of the repo $1, as GitHub merges a
# pull request, from a clone of its own, so that the space's repo has the
# merge only once it fetches it: a branch that writes the file $2, with
# REVIEW.md holding $3 when it is given. It prints the merge commit.
#   replay_merge <repo> <file> [<REVIEW.md>]
replay_merge() {
  local clone=$TMP/merge-$1
  rm -rf "$clone"
  git clone -q "$HOME/Dev/$1.origin.git" "$clone" &&
    git -C "$clone" checkout -q -b change &&
    mkdir -p "$(dirname "$clone/$2")" &&
    awk 'BEGIN { for (i = 1; i <= 100; i++) print i }' > "$clone/$2" || { fail "could not make a change in $1"; return; }
  [ -z "${3:-}" ] || printf '%s\n' "$3" > "$clone/REVIEW.md"
  git -C "$clone" add -A &&
    git -C "$clone" -c user.name=t -c user.email=t@t commit -q -m change &&
    git -C "$clone" checkout -q main &&
    git -C "$clone" -c user.name=t -c user.email=t@t merge -q --no-ff change -m 'Merge pull request' &&
    git -C "$clone" push -q origin main || { fail "could not merge the change in $1"; return; }
  git -C "$clone" rev-parse HEAD
}

# Run `task replay` with the arguments given, and keep what it printed in
# out; fail when it exits non-zero or says anything on stderr.
replay_run() {
  local code=0 err
  out=$("$E" task replay "$@" 2>"$TMP/replay-err") || code=$?
  err=$(cat "$TMP/replay-err")
  [ "$code" = 0 ] || fail "task replay $* exited $code: $err"
  [ -z "$err" ] || fail "task replay $* said on stderr: $err"
}

# The defect pass's report, as the stand-in claude gives it for every miss:
# a finding with the repo's name before its path, 5 lines from the first
# miss, one 6 lines from the second, and one on the second's line in another
# file.
REPLAY_REPORT='- **Critical** `web/src/Orders.tsx:94` missing error check: an order with no lines throws.
  Confirmed by reading.
- **Important** `api/app/orders.py:36` off-by-one in a loop bound: an export of 10 orders writes 9 rows.
  Confirmed by a run of the export.
- **Minor** `src/Routes.tsx:88` unquoted variable: a path with a space breaks.

1 Critical, 1 Important, 1 Minor.'

# Each miss is replayed against the work its pull request merged, and found
# when the defect pass reports a finding in its file within 5 lines of its
# line; the last line counts those found of those replayed. The JSON gives
# the same, with the merge commit and the finding.
case_replay_says_which_misses_the_defect_pass_found() {
  replay_demo
  local api web
  api=$(replay_merge api app/orders.py) web=$(replay_merge web src/Orders.tsx)
  merge_row demo ABC-1 2026-11-20T16:00:00Z "$(watch_summary "$API_PR" "$WEB_PR")"
  miss_run demo ABC-1 --at api/app/orders.py:31 --fix ABC-9
  miss_run demo ABC-1 --at web/src/Orders.tsx:88 --revert 1a2b3c4
  gh_answer_at api 1 "$(pr_merge_commit "$(pr_answer MERGED "$API_PR" 600)" "$api")"
  gh_answer_at web 1 "$(pr_merge_commit "$(pr_answer MERGED "$WEB_PR" 600)" "$web")"
  printf '%s\n' "$REPLAY_REPORT" > "$TMP/defects-answer"
  replay_run demo
  [ "$out" = "Replaying the review step's defect pass on each miss recorded in 'demo', oldest first:
  ABC-1  api/app/orders.py:31   found: Important at api/app/orders.py:36
  ABC-1  web/src/Orders.tsx:88  missed
Found 1 of 2 misses." ] || fail "the replay is not as it should be: $out"
  [ "$(defects_runs)" = 2 ] || fail "the defect pass ran $(defects_runs) times, not once for each miss"
  replay_run demo ABC-1 --json
  report_holds '.spaces == ["demo"] and .card == "ABC-1" and .found == 1 and .replayed == 2 and .not_replayed == 0' \
    'the JSON does not count the misses found'
  report_holds '[.misses[] | del(.at)] == [
      {space: "demo", card: "ABC-1", repo: "api", path: "app/orders.py", line: 31, fix: "ABC-9", revert: null,
        pull: "'"$API_PR"'", merge: "'"$api"'", outcome: "found",
        finding: {grade: "Important", path: "api/app/orders.py", line: 36,
          text: "- **Important** `api/app/orders.py:36` off-by-one in a loop bound: an export of 10 orders writes 9 rows."},
        why: null},
      {space: "demo", card: "ABC-1", repo: "web", path: "src/Orders.tsx", line: 88, fix: null, revert: "1a2b3c4",
        pull: "'"$WEB_PR"'", merge: "'"$web"'", outcome: "missed", finding: null, why: null}]' \
    'the JSON does not give each miss its replay'
  replay_run --all
  case $out in *"
  demo  ABC-1  api/app/orders.py:31   found: Important at api/app/orders.py:36
"*) ;; *) fail "the replay of every space does not give each miss's space: $out" ;; esac
}

# The defect pass runs in a worktree of the repo at the merge commit, which
# the space's repo fetches from its origin, on the range from its first
# parent, with the parts of REVIEW.md the review step gives it and nothing
# of the miss. claude starts without a Claude Code session's variables or an
# Anthropic key. No worktree or folder is left behind.
case_replay_runs_the_defect_pass_on_the_merge() {
  in_claude_session
  replay_demo
  local api web rules
  rules='# Reviewing a change

## Sensitive paths

- `app/secrets.py`

## Failures

- A loop bound off by one.

## Ignore

- `vendor/`'
  api=$(replay_merge api app/orders.py "$rules") web=$(replay_merge web src/Orders.tsx)
  git -C "$HOME/Dev/api" cat-file -e "$api^{commit}" 2>/dev/null && fail "the space's repo had the merge before the replay"
  merge_row demo ABC-1 2026-11-20T16:00:00Z "$(watch_summary "$API_PR" "$WEB_PR")"
  miss_run demo ABC-1 --at api/app/orders.py:31 --fix ABC-9
  miss_run demo ABC-1 --at web/src/Orders.tsx:88 --fix ABC-9
  gh_answer_at api 1 "$(pr_merge_commit "$(pr_answer MERGED "$API_PR" 600)" "$api")"
  gh_answer_at web 1 "$(pr_merge_commit "$(pr_answer MERGED "$WEB_PR" 600)" "$web")"
  printf '%s\n' 'No findings.' > "$TMP/defects-answer"
  export ANTHROPIC_API_KEY=made-up-key ANTHROPIC_AUTH_TOKEN=made-up-token
  replay_run demo
  [ "$(defects_runs)" = 2 ] || { fail "the defect pass ran $(defects_runs) times, not twice: $out"; return; }
  local d=$TMP/defects/1 prompt folder leaked
  prompt=$(cat "$d/prompt") folder=$(cat "$d/folder")
  [ "$(cat "$d/head")" = "$api" ] || fail "the defect pass did not run at the merge commit: $(cat "$d/head")"
  [ "${folder##*/}" = api ] || fail "the defect pass's worktree is not named after its repo: $folder"
  case $folder in "$(cd -P "$TMP/scratch" && pwd)"/*) ;; *) fail "the worktree was not made in a folder of its own: $folder" ;; esac
  case $prompt in *"$api^1..$api"*) ;; *) fail "the prompt does not name the range $api^1..$api: $prompt" ;; esac
  case $prompt in *"$folder"*) ;; *) fail "the prompt does not name the worktree: $prompt" ;; esac
  case $prompt in *'## Failures'*'- A loop bound off by one.'*'## Ignore'*'- `vendor/`'*) ;;
    *) fail "the prompt does not give REVIEW.md's rules: $prompt" ;; esac
  case $prompt in *'Sensitive paths'* | *orders.py:31* | *ABC-9*) fail "the prompt gives more than the review step does: $prompt" ;; esac
  case $(cat "$TMP/defects/2/prompt") in *'web has no REVIEW.md'*) ;;
    *) fail "the prompt does not say web has no REVIEW.md: $(cat "$TMP/defects/2/prompt")" ;; esac
  jq -e 'index("-p") != null and (index("--agent=ocnus-defects") != null) and index("--no-session-persistence") != null
      and index("--strict-mcp-config") != null and index("--output-format=json") != null
      and ([.[] | select(startswith("--settings"))] == [])' "$d/argv.json" >/dev/null ||
    fail "claude was not started as the defect pass: $(cat "$d/argv.json")"
  leaked=$(grep -h '^CLAUDE' "$TMP"/defects/*/environ | grep -v '^CLAUDE_CONFIG_DIR=') || true
  [ -z "$leaked" ] || fail "claude started with the session's variables: $(printf '%s' "$leaked" | tr '\n' ' ')"
  ! grep -Eq '^ANTHROPIC_(API_KEY|AUTH_TOKEN)=' "$TMP"/defects/*/environ || fail "claude started with an Anthropic variable"
  local r
  for r in api web; do
    [ "$(git -C "$HOME/Dev/$r" worktree list --porcelain | grep -c '^worktree ')" = 1 ] ||
      fail "the replay left a worktree of $r: $(git -C "$HOME/Dev/$r" worktree list)"
  done
  [ ! -e "$folder" ] || fail "the replay left its worktree's folder: $folder"
  [ -z "$(ls -A "$TMP/scratch")" ] || fail "the replay left folders behind: $(ls -A "$TMP/scratch")"
}

# A miss whose replay cannot run is not replayed, and says why, and the
# last line counts it apart: no pull request recorded, as for a sliced
# card's merge, a pull request GitHub says has not merged, one GitHub gives
# no merge commit for, and a defect pass that fails. Nothing is left behind.
case_replay_says_why_a_miss_was_not_replayed() {
  replay_demo
  local api pr9=https://github.com/acme/api/pull/9
  api=$(replay_merge api app/orders.py)
  merge_row demo ABC-1 2026-11-20T16:00:00Z "$(watch_summary "$API_PR" "$WEB_PR")"
  merge_row demo ABC-2 2026-11-25T10:00:00Z "ABC-21, the last of ABC-2's slices, has merged. Recorded by ocnus." merged
  merge_row demo ABC-3 2026-11-26T10:00:00Z "$(watch_summary "$pr9")"
  miss_run demo ABC-2 --at api/app/a.py:2 --fix ABC-9
  miss_run demo ABC-1 --at api/app/orders.py:31 --fix ABC-9
  miss_run demo ABC-1 --at web/src/Orders.tsx:88 --fix ABC-9
  miss_run demo ABC-3 --at api/app/orders.py:5 --fix ABC-9
  gh_answer_at api 1 "$(pr_all "$(pr_answer OPEN "$API_PR" 600)" \
    "$(pr_merge_commit "$(pr_answer MERGED "$pr9" 600)" "$api")")"
  gh_answer_at web 1 "$(pr_answer MERGED "$WEB_PR" 600)"
  echo 1 > "$TMP/defects-exit"
  echo 'API Error: overloaded' > "$TMP/defects-stderr"
  replay_run demo
  [ "$out" = "Replaying the review step's defect pass on each miss recorded in 'demo', oldest first:
  ABC-2  api/app/a.py:2         not replayed: no pull request was recorded with it, so there is no merged diff to replay
  ABC-1  api/app/orders.py:31   not replayed: GitHub says $API_PR has not merged, so it gives no merge commit
  ABC-1  web/src/Orders.tsx:88  not replayed: GitHub gives no merge commit for $WEB_PR
  ABC-3  api/app/orders.py:5    not replayed: claude exited 1, saying: API Error: overloaded
Found 0 of 0 misses. 4 were not replayed." ] || fail "the misses not replayed do not say why: $out"
  [ "$(git -C "$HOME/Dev/api" worktree list --porcelain | grep -c '^worktree ')" = 1 ] ||
    fail "a failed replay left a worktree: $(git -C "$HOME/Dev/api" worktree list)"
  [ -z "$(ls -A "$TMP/scratch")" ] || fail "a failed replay left folders behind: $(ls -A "$TMP/scratch")"
  replay_run demo ABC-2 --json
  report_holds '.found == 0 and .replayed == 0 and .not_replayed == 1 and (.misses | length) == 1
    and .misses[0].outcome == "not_replayed" and .misses[0].merge == null and .misses[0].finding == null
    and (.misses[0].why | startswith("no pull request was recorded"))' 'the JSON does not say why a miss was not replayed'
}

# Squash a change into main at the origin of the repo $1, as GitLab does in
# a project that merges by fast-forward: one commit on main, with no merge
# commit, that writes the file $2. It prints the commit.
#   replay_squash <repo> <file>
replay_squash() {
  local clone=$TMP/squash-$1
  rm -rf "$clone"
  git clone -q "$HOME/Dev/$1.origin.git" "$clone" &&
    mkdir -p "$(dirname "$clone/$2")" &&
    awk 'BEGIN { for (i = 1; i <= 100; i++) print i }' > "$clone/$2" &&
    git -C "$clone" add -A &&
    git -C "$clone" -c user.name=t -c user.email=t@t commit -q -m 'change (squashed)' &&
    git -C "$clone" push -q origin main || { fail "could not squash a change into $1"; return; }
  git -C "$clone" rev-parse HEAD
}

# With the forge on GitLab, task replay asks the GitLab at the host of each
# miss's merge request, by REST, for the commit that merged it, and replays
# that commit as on GitHub: its merge_commit_sha, even when it was squashed
# too, or else its squash_commit_sha, as for a squash in a project that
# merges by fast-forward. One GitLab gives neither for, as a fast-forward
# merge without a squash, and one still opened, are not replayed, saying
# why, and so is one on a host that refuses glab's sign-in, saying how to
# sign glab in to it.
case_replay_reads_a_gitlab_merge_commit() {
  replay_demo
  gitlab_repos api
  on_gitlab "$HOME/Dev/web" https://gitlab.example.com/acme/sub/web.git
  local merge side squash
  local api=https://gitlab.com/acme/sub/api/-/merge_requests/7 ff=https://gitlab.com/acme/sub/api/-/merge_requests/9
  local web=https://gitlab.example.com/acme/sub/web/-/merge_requests/8 open=https://gitlab.example.com/acme/sub/web/-/merge_requests/10
  merge=$(replay_merge api app/orders.py) squash=$(replay_squash web src/Orders.tsx)
  side=$(git -C "$HOME/Dev/api.origin.git" rev-parse "$merge^2") || fail "the merge in api has no second parent"
  merge_row demo ABC-1 2026-11-20T16:00:00Z "Merged on GitLab: $api, $web. Recorded by ocnus's watch."
  merge_row demo ABC-2 2026-11-21T16:00:00Z "Merged on GitLab: $ff, $open. Recorded by ocnus's watch."
  miss_run demo ABC-1 --at api/app/orders.py:31 --fix ABC-9
  miss_run demo ABC-1 --at web/src/Orders.tsx:88 --revert 1a2b3c4
  miss_run demo ABC-2 --at api/app/a.py:2 --fix ABC-9
  miss_run demo ABC-2 --at web/src/b.ts:3 --fix ABC-9
  glab_answers acme_sub_api "$(jq -cn --argjson a "$(mr_squash_commit "$(mr_merge_commit "$(mr_answer merged "$api" 600)" "$merge")" "$side")" \
    --argjson b "$(mr_answer merged "$ff" 600)" '$a + $b')"
  glab_answers gitlab.example.com_acme_sub_web "$(jq -cn --argjson a "$(mr_squash_commit "$(mr_answer merged "$web" 600)" "$squash")" \
    --argjson b "$(mr_answer opened "$open" 600)" '$a + $b')"
  printf '%s\n' "$REPLAY_REPORT" > "$TMP/defects-answer"
  replay_run demo
  [ "$out" = "Replaying the review step's defect pass on each miss recorded in 'demo', oldest first:
  ABC-1  api/app/orders.py:31   found: Important at api/app/orders.py:36
  ABC-1  web/src/Orders.tsx:88  missed
  ABC-2  api/app/a.py:2         not replayed: GitLab gives no merge commit for $ff
  ABC-2  web/src/b.ts:3         not replayed: GitLab says $open has not merged, so it gives no merge commit
Found 1 of 2 misses. 2 were not replayed." ] || fail "the replay on GitLab is not as it should be: $out"
  [ "$(glab_calls)" = "api projects/acme%2Fsub%2Fapi/merge_requests/7
--hostname gitlab.example.com api projects/acme%2Fsub%2Fweb/merge_requests/8
api projects/acme%2Fsub%2Fapi/merge_requests/9
--hostname gitlab.example.com api projects/acme%2Fsub%2Fweb/merge_requests/10" ] ||
    fail "GitLab was not asked for each merge request at its host: $(glab_calls)"
  [ "$(defects_runs)" = 2 ] || { fail "the defect pass ran $(defects_runs) times, not twice: $out"; return; }
  [ "$(cat "$TMP/defects/1/head")" = "$merge" ] || fail "the defect pass did not run at the merge commit: $(cat "$TMP/defects/1/head")"
  [ "$(cat "$TMP/defects/2/head")" = "$squash" ] || fail "the defect pass did not run at the squash commit: $(cat "$TMP/defects/2/head")"
  case $(cat "$TMP/defects/1/prompt") in *"$merge^1..$merge"*) ;; *) fail "the prompt does not name the range $merge^1..$merge" ;; esac
  case $(cat "$TMP/defects/2/prompt") in *"$squash^1..$squash"*) ;; *) fail "the prompt does not name the range $squash^1..$squash" ;; esac
  [ -z "$(ls -A "$TMP/scratch")" ] || fail "the replay left folders behind: $(ls -A "$TMP/scratch")"
  replay_run demo ABC-1 --json
  report_holds '.found == 1 and .replayed == 2 and .not_replayed == 0
    and [.misses[] | {pull, merge, outcome}] == [{pull: "'"$api"'", merge: "'"$merge"'", outcome: "found"},
      {pull: "'"$web"'", merge: "'"$squash"'", outcome: "missed"}]' 'the JSON does not give each miss the commit it replayed'
  glab_signed_out gitlab.example.com
  replay_run demo ABC-1
  [ "$out" = "Replaying the review step's defect pass on each miss recorded on ABC-1 in 'demo', oldest first:
  ABC-1  api/app/orders.py:31   found: Important at api/app/orders.py:36
  ABC-1  web/src/Orders.tsx:88  not replayed: GitLab did not give $web: 401 Unauthorized (HTTP 401): GitLab at gitlab.example.com refused glab's sign-in. Sign glab in with: glab auth login --hostname gitlab.example.com
Found 1 of 1 miss. 1 was not replayed." ] || fail "a host that refuses glab's sign-in does not say how to sign glab in to it: $out"
}

# With no miss recorded, in the space or on the card, it says there is
# nothing to replay, and runs nothing. What it refuses, it says why, before
# any replay: a space or a card that is not one, arguments it does not take,
# and a machine without the defect pass's profile.
case_replay_with_nothing_to_replay_says_so() {
  replay_demo
  replay_run demo
  [ "$out" = "No miss is recorded in 'demo', so there is nothing to replay." ] || fail "no misses did not say so: $out"
  replay_run --all --json
  report_holds '. == {spaces: ["demo", "web"], card: null, misses: [], found: 0, replayed: 0, not_replayed: 0}' \
    'the JSON with no misses is not empty'
  merge_row demo ABC-1 2026-11-20T16:00:00Z "$(watch_summary "$API_PR")"
  miss_run demo ABC-1 --at api/app/orders.py:31 --fix ABC-9
  replay_run demo abc-7
  [ "$out" = "No miss is recorded on ABC-7 in 'demo', so there is nothing to replay." ] ||
    fail "a card with no misses did not say so: $out"
  [ "$(defects_runs)" = 0 ] || fail "the defect pass ran with nothing to replay"
  local said code usage='usage: ocnus task replay <space> [<card>] [--json], or: ocnus task replay --all [<card>] [--json]'
  local args want
  for args in '' 'demo ABC-1 extra' '--all demo ABC-1' 'demo --since' 'nope' 'demo ABC'; do
    code=0
    # shellcheck disable=SC2086
    said=$("$E" task replay $args 2>&1) || code=$?
    [ "$code" = 1 ] || fail "task replay $args exited $code, not 1: $said"
    case $args in
      nope) want="there is no ocnus space called 'nope'" ;;
      'demo ABC') want="'ABC' is not a card ID" ;;
      *) want=$usage ;;
    esac
    case $said in *"$want"*) ;; *) fail "task replay $args did not say '$want': $said" ;; esac
  done
  rm -f "$HOME/.claude/agents/ocnus-defects.md"
  code=0
  said=$("$E" task replay demo 2>&1) || code=$?
  [ "$code" = 1 ] || fail "task replay exited $code without the defect pass's profile: $said"
  case $said in *'ocnus-defects agent profile is not in'*'Run: ocnus update'*) ;;
    *) fail "it did not say the defect pass's profile is missing: $said" ;; esac
  [ "$(defects_runs)" = 0 ] || fail "the defect pass ran without its profile"
}

# The help lists it, and its docs file, linked from README.md's Tasks
# group, says how to replay the misses and what it says of each, and the
# docs of task miss point to it.
case_replay_is_in_the_help_and_the_docs() {
  local help doc=guide/tasks/task-replay.md text key
  help=$("$E" help)
  case $help in *'ocnus task replay <space> [<card>] [--json]'*'ocnus task replay --all [<card>] [--json]'*) ;;
    *) fail "ocnus help does not list task replay" ;; esac
  grep -qF "[Tasks: \`task replay\`]($doc)" "$ROOT/README.md" || fail "README.md's Tasks group does not link $doc"
  text=$(cat "$ROOT/$doc" 2>/dev/null) || { fail "there is no $doc"; return; }
  for key in 'ocnus task replay my-space' '--all' '--json' 'found' 'missed' 'not replayed' 'Found 1 of 2 misses.' \
      'within 5 lines' 'REVIEW.md' 'ocnus-defects' 'task-miss.md'; do
    case $text in *"$key"*) ;; *) fail "$doc does not say: $key" ;; esac
  done
  grep -qF '(task-replay.md)' "$ROOT/guide/tasks/task-miss.md" || fail "guide/tasks/task-miss.md does not point to $doc"
}
