# Tests for a quick card's hand-offs: where the quick step hands on, the
# human's approval and the card's move on it, and define handing a card on to
# the quick step. Sourced by test/run.sh.

# What the hand-off areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/handoff.sh"

# --- a quick card's hand-offs -----------------------------------------------

# The quick step's question, as sdlc-quick asks it, the human's answer, and
# the approval sdlc-quick records once it has their answer.
QUICK_ASK='step: quick
status: needs-human
summary: fix, the empty orders page says No orders yet.
question: Approve ABC-122 on the quick path, and start its build phase?
options: approve and start | take the full write-up instead | change something'
QUICK_ANSWER='step: quick
status: answered
answer: approve and start'
QUICK_APPROVE='step: quick
status: done
next: start
summary: Approved by the human on the quick path. fix, the empty orders page says No orders yet.'
# A quick card that goes on to the full write-up.
QUICK_FULL='step: quick
status: done
next: define
summary: ABC-122 fails the quick test one repo: it changes api and web. It gets the full write-up.'

# quick hands on to start, once the human has approved the card, or to define,
# for the full write-up: both are recorded. Any other step that can come next
# is refused, saying what to write, and nothing is recorded.
case_handoff_takes_quick_on_to_start_or_define() {
  demo
  local next
  for next in plan breakdown research quick refresh build review pr merged; do
    refused "step: quick
status: done
next: $next
summary: Wrote the card up." "write 'next: start' or 'next: define', not 'next: $next'"
  done
  out=$(hand "$QUICK_FULL" 2>&1) || fail "task handoff refused quick done with next: define: $out"
  [ "$out" = "$QUICK_FULL" ] || fail "did not print the block back as it is: $out"
  hand "$QUICK_ASK" >/dev/null && hand "$QUICK_ANSWER" >/dev/null || fail "task handoff refused the quick question or its answer"
  out=$(hand "$QUICK_APPROVE" 2>"$TMP/err") || fail "task handoff refused quick done with next: start after the human's answer: $(cat "$TMP/err")"
  [ "$out" = "$QUICK_APPROVE" ] || fail "did not print the block back as it is: $out"
  [ "$(q "select step || ' ' || status || ' ' || coalesce(next, '-') from handoffs order by id")" = 'quick done define
quick needs-human -
quick answered -
quick done start' ] || fail "wrong rows: $(q 'select step, status, next from handoffs order by id')"
}

# Recording the human's approval of a quick card moves it to its team's first
# not-started status, Todo in Lab, as breakdown's approval does: the block is
# printed as it is, on stdout, and what happened to the card goes to stderr.
# The question and the answer before it ask Linear nothing.
case_handoff_moves_a_quick_card_to_todo_on_its_approval() {
  demo
  linear_for_moves "$(move_answer ABC-122 Backlog)" "$(moved_answer Todo)"
  hand "$QUICK_ASK" >/dev/null 2>"$TMP/err" && hand "$QUICK_ANSWER" >/dev/null 2>>"$TMP/err" ||
    fail "task handoff refused the quick question or its answer: $(cat "$TMP/err")"
  [ ! -s "$TMP/err" ] && [ "$(curl_count)" = 0 ] || fail "the question or the answer asked Linear something: $(curl_calls) $(cat "$TMP/err")"
  out=$(hand "$QUICK_APPROVE" 2>"$TMP/err") || fail "task handoff exited non-zero: $(cat "$TMP/err")"
  [ "$out" = "$QUICK_APPROVE" ] || fail "did not print the block back as it is: $out"
  [ "$(rows)" = 3 ] || fail "expected three rows, got $(rows)"
  [ "$(curl_count)" = 2 ] || fail "asked Linear $(curl_count) times, not 2: $(curl_calls)"
  case $(changes_sent) in
    *'"id":"id-ABC-122"'*'"stateId":"s-todo"'*) ;;
    *) fail "did not move the card to Todo: $(changes_sent)" ;;
  esac
  [ "$(cat "$TMP/err")" = 'ABC-122 moved to Todo in Linear (it was Backlog)' ] ||
    fail "did not say the card moved: $(cat "$TMP/err")"
}

# No setting approves a quick card. With the breakdown approval off, quick
# hands on to start only right after the human's answer to its question: with
# no row before it, after the question alone, and after a question asked again
# once the human asked for a change, the approval is refused, saying the human
# approves a quick card, with nothing recorded and Linear asked nothing. An
# approved: setting line on a quick block is refused too.
case_handoff_refuses_a_quick_approval_without_the_humans_answer() {
  demo
  approval_off
  linear_for_moves "$(move_answer ABC-122 Backlog)" "$(moved_answer Todo)"
  local block n
  refused "$QUICK_APPROVE" 'only the human approves a quick card'
  for block in "$QUICK_APPROVE
approved: setting" "$QUICK_FULL
approved: setting"; do
    refused "$block" "'approved:' goes only on breakdown's done block with next: start"
  done
  hand "$QUICK_ASK" >/dev/null || fail "task handoff refused the quick question"
  out=$(hand "$QUICK_APPROVE" 2>&1) && fail "took a quick approval with its question unanswered: $out"
  case $out in *'only the human approves a quick card'*'No setting approves a quick card'*) ;; *) fail "did not say the human approves a quick card: $out" ;; esac
  hand 'step: quick
status: answered
answer: change the Done when item' >/dev/null && hand "$QUICK_ASK" >/dev/null || fail "task handoff refused the change or the question asked again"
  n=$(rows)
  out=$(hand "$QUICK_APPROVE" 2>&1) && fail "took a quick approval after a question asked again and not answered: $out"
  [ "$(rows)" = "$n" ] || fail "recorded a refused approval: $(rows) rows, not $n"
  [ "$(curl_count)" = 0 ] || fail "asked Linear: $(curl_calls)"
  hand "$QUICK_ANSWER" >/dev/null && hand "$QUICK_APPROVE" >/dev/null 2>&1 ||
    fail "task handoff refused the approval right after the human's answer"
  [ "$(q "select count(*) from handoffs where approved is not null")" = 0 ] || fail "recorded an approved line"
}

# sdlc-define hands a card that looks quick on to the quick step, before it
# sets the card's type: define done with quick next is recorded as any done
# block is, and the card then stands on quick, in its own JSON and in the
# list's, counted on none of the eight steps, and its log says define is
# done, then quick. Handing on approves nothing: with the breakdown approval
# off too, quick hands on to start only after the quick step's question and
# the human's answer, as for a card started with --quick, and the card stands
# on quick until then, waiting on an approval once the quick step has asked.
case_handoff_takes_define_on_to_quick() {
  demo
  approval_off
  local block='step: define
status: done
next: quick
summary: ABC-122 looks quick: one line in web, nothing new, one Done when item, one new test case. It goes on to the quick path.'
  out=$(hand "$block" 2>&1) || fail "task handoff refused define done with next: quick: $out"
  [ "$out" = "$block" ] || fail "did not print the block back as it is: $out"
  [ "$(q "select step || ' ' || status || ' ' || next from handoffs")" = 'define done quick' ] ||
    fail "wrong row: $(q 'select step, status, next from handoffs')"
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero: $out"
  j_is .stand quick
  out=$("$E" task log demo --json) || fail "task log --json exited non-zero: $out"
  j_is "$CARD | .stand" quick
  j_is '[.counts[] | select(.count > 0) | .step] | join(" ")' ''
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero: $out"
  log_has '^[0-9T:Z-]+  define +done, then quick'
  out=$("$E" task log demo) || fail "task log exited non-zero: $out"
  log_has '^ABC-122 +define done, then quick +for '
  out=$(hand "$QUICK_APPROVE" 2>&1) && fail "took a quick approval right after define handed the card on: $out"
  case $out in *'only the human approves a quick card'*) ;; *) fail "did not say the human approves a quick card: $out" ;; esac
  [ "$(rows)" = 1 ] || fail "recorded a refused approval: $(rows) rows, not 1"
  hand "$QUICK_ASK" >/dev/null || fail "task handoff refused the quick question after define's hand-off"
  out=$("$E" task log demo --json) || fail "task log --json exited non-zero: $out"
  j_is "$CARD | .stand" quick
  j_is "$CARD | .word" 'Approve?'
  hand "$QUICK_ANSWER" >/dev/null && hand "$QUICK_APPROVE" >/dev/null 2>&1 ||
    fail "task handoff refused the approval right after the human's answer"
  out=$("$E" task log demo --json) || fail "task log --json exited non-zero: $out"
  j_is "$CARD | .stand" start
  [ "$(q "select count(*) from handoffs where approved is not null")" = 0 ] || fail "recorded an approved line"
}

# The hand-off sdlc-build records on a quick card whose change outgrew its
# Plan, once the human has answered that the card is to be written up fully.
BUILD_BACK='step: build
status: done
next: define
summary: ABC-122 needs more than its quick Plan says: a second file and a test of its own. The human chose the full write-up, so nothing was built past the Plan.'
# Breakdown's approval of a card, by the human.
BREAKDOWN_APPROVE='step: breakdown
status: done
next: start
summary: Approved as one piece.'

# Build hands on to define only for a quick card: one whose latest done row
# with start next, its approval, is the quick step's. For a card with no row,
# and for one breakdown approved, build done with define next is refused,
# saying so, and nothing is recorded. For a quick card it is recorded as any
# done block is, and the card then stands on define, as its log says. Once
# the full write-up that follows has had breakdown approve the card, it is no
# quick card any more, so its build step cannot hand it back again.
case_handoff_takes_build_on_to_define_for_a_quick_card_alone() {
  demo
  local n
  refused "$BUILD_BACK" 'build hands on to define only for a quick card'
  hand "$BREAKDOWN_APPROVE" >/dev/null 2>&1 || fail "task handoff refused breakdown's approval"
  put 2026-01-01T10:00:00Z start done refresh
  n=$(rows)
  out=$(hand "$BUILD_BACK" 2>&1) && fail "took build done with define next for a card breakdown approved: $out"
  case $out in
    *'build hands on to define only for a quick card'*'Nothing was recorded'*) ;;
    *) fail "did not say build hands on to define only for a quick card: $out" ;;
  esac
  [ "$(rows)" = "$n" ] || fail "recorded a refused hand-off: $(rows) rows, not $n"
  hand "$QUICK_ASK" >/dev/null && hand "$QUICK_ANSWER" >/dev/null && hand "$QUICK_APPROVE" >/dev/null 2>&1 ||
    fail "task handoff refused the quick question, its answer or the approval"
  put 2026-01-01T11:00:00Z start done refresh
  hand 'step: refresh
status: done
next: build
summary: Nothing has merged since the Plan was written.' >/dev/null || fail "task handoff refused refresh done"
  out=$(hand "$BUILD_BACK" 2>"$TMP/err") || fail "task handoff refused build done with define next for a quick card: $(cat "$TMP/err")"
  [ "$out" = "$BUILD_BACK" ] || fail "did not print the block back as it is: $out"
  [ "$(q "select step || ' ' || status || ' ' || next from handoffs order by id desc limit 1")" = 'build done define' ] ||
    fail "wrong last row: $(q 'select step, status, next from handoffs order by id desc limit 1')"
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero: $out"
  j_is .stand define
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero: $out"
  log_has '^[0-9T:Z-]+  build +done, then define'
  hand "$BREAKDOWN_APPROVE" >/dev/null 2>&1 || fail "task handoff refused breakdown's approval of the full write-up"
  put 2026-01-01T12:00:00Z start done refresh
  n=$(rows)
  out=$(hand "$BUILD_BACK" 2>&1) && fail "took build done with define next for a card breakdown approved since: $out"
  [ "$(rows)" = "$n" ] || fail "recorded a refused hand-off: $(rows) rows, not $n"
}
