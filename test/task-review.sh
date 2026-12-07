# Tests for `ocnus task report` and `ocnus task findings` (cli/lib/review.sh).
# The report gives, for the cards merged in a period, the review rounds each
# took to pass, the questions it asked the human and the time it spent
# waiting on them, with totals for the period. The findings are those the
# review step recorded on the cards of a space in one repo, newest first.
# Sourced by test/run.sh.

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
report_has() { printf '%s\n' "$out" | grep -qxF -- "$1" || fail "no line '$1' in: $out"; }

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
  waiting on the human   17m 00s, 8m 30s per card" ] || fail "the report is not as it should be: $out"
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
  waiting on the human   17m 00s, 5m 40s per card" ] || fail "the report on every space is not as it should be: $out"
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
        waited_seconds: 120, waited: "2m 00s"},
      {space: "demo", card: "ABC-1", merged: "2026-11-20T16:00:00Z", rounds: 2, risk: null, questions: 2,
        waited_seconds: 900, waited: "15m 00s"}]' 'the JSON does not give each card'
  report_holds '.totals == {cards: 2, reviewed: 1, rounds: 2, rounds_per_reviewed: 2, questions: 3,
      questions_per_card: 1.5, waited_seconds: 1020, waited: "17m 00s",
      waited_per_card_seconds: 510, waited_per_card: "8m 30s"}' 'the JSON does not give the totals'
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
      waited_per_card_seconds: null, waited_per_card: null}' 'the JSON with no merge is not empty'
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
      'questions' 'waiting on the human' 'No card merged' 'high risk' 'no risk tier' 'review-md.md'; do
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
