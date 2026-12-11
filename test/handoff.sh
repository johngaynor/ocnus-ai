# Tests for recording a hand-off: `task handoff`, the store behind it, and
# `task log`'s lines for a card's hand-offs, with their answers and how long
# each step took. They run against the real sqlite3. What follows from a
# hand-off, and the rest of what `task log` shows, are in the other
# hand-off areas, test/handoff-*.sh. Sourced by test/run.sh.

# What the hand-off areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/handoff.sh"

case_handoff_records_a_done_step() {
  demo
  out=$(hand "$DONE_BLOCK") || fail "task handoff exited non-zero"
  [ "$out" = "$DONE_BLOCK" ] || fail "did not print the block back: $out"
  [ "$(rows)" = 1 ] || fail "expected one row, got $(rows)"
  got=$(q "select space || '|' || card || '|' || step || '|' || status || '|' || next || '|' || summary || '|' || flags from handoffs")
  [ "$got" = 'demo|ABC-122|define|done|plan|Set the type to fix.|Not reproduced.' ] || fail "wrong row: $got"
  at=$(q 'select at from handoffs')
  re='^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$'
  [[ $at =~ $re ]] || fail "the time is not UTC in ISO form: $at"
  [ -z "$(q 'select question || options || reason from handoffs')" ] || fail "fields that were not given are not empty"
}

case_handoff_prints_the_block_in_the_usual_order() {
  demo
  out=$(hand 'flags: Not reproduced.
summary: Set the type to fix.

next: plan
status: done
step: define') || fail "task handoff exited non-zero"
  [ "$out" = "$DONE_BLOCK" ] || fail "did not put the lines in the usual order: $out"
}

case_handoff_records_a_question() {
  demo
  block='step: breakdown
status: needs-human
summary: fix, one piece.
question: Approve ABC-122 as specified, planned and broken down?
options: approve | change breakdown | change plan | change specification'
  out=$(hand "$block") || fail "task handoff exited non-zero"
  [ "$out" = "$block" ] || fail "did not print the block back: $out"
  got=$(q "select status || '|' || question || '|' || options from handoffs")
  [ "$got" = 'needs-human|Approve ABC-122 as specified, planned and broken down?|approve | change breakdown | change plan | change specification' ] ||
    fail "wrong row: $got"
}

case_handoff_records_a_failure() {
  demo
  hand 'step: plan
status: failed
reason: The card has no Specification.' >/dev/null || fail "task handoff exited non-zero"
  [ "$(q "select step || '|' || status || '|' || reason from handoffs")" = 'plan|failed|The card has no Specification.' ] ||
    fail "wrong row: $(q 'select * from handoffs')"
}

case_handoff_refuses_a_missing_line() {
  demo
  refused 'step: define
status: done
summary: Done.' 'next'
  refused 'step: define
status: done
next: plan' 'summary'
  refused 'step: define
status: needs-human
question: Which users?' 'options'
  refused 'step: define
status: failed' 'reason'
  refused 'step: define
next: plan
summary: Done.' 'status'
  refused 'status: done
next: plan
summary: Done.' "'step:'"
}

# A step it does not know, as its step or as what comes next, is refused
# with the list of the eleven steps there are.
case_handoff_refuses_what_it_does_not_know() {
  demo
  local steps='The steps are: define plan breakdown research quick start refresh build review pr merged.'
  refused 'step: define
status: finished
next: plan
summary: Done.' 'finished'
  refused 'step: deploy
status: done
next: plan
summary: Done.' "'deploy' is not a step. $steps"
  refused 'step: define
status: done
next: ship
summary: Done.' "'ship' is not a step that can come next. $steps"
  refused 'step: define
status: done
next: plan
summary: Done.
note: Something else.' 'note'
}

case_handoff_refuses_a_line_that_does_not_belong() {
  demo
  refused 'step: define
status: done
next: plan
summary: Done.
reason: None.' 'reason'
  refused 'step: define
status: failed
reason: Linear is down.
next: plan' 'next'
  refused 'step: define
status: needs-human
question: Which users?
options: all | admins
flags: None.' 'flags'
}

case_handoff_refuses_a_value_on_two_lines() {
  demo
  refused 'step: define
status: done
next: plan
summary: Set the type to fix
and wrote the Specification.' 'one line'
}

case_handoff_refuses_a_repeated_or_empty_line() {
  demo
  refused 'step: define
status: done
next: plan
summary: Done.
summary: Really done.' 'twice'
  refused 'step: define
status: done
next: plan
summary: Done.
flags:' 'flags'
}

case_handoff_refuses_an_empty_block() {
  demo
  if out=$("$E" task handoff demo ABC-122 </dev/null 2>&1); then fail "accepted no block at all"; fi
  case $out in *'step:'*) ;; *) fail "does not show what a block looks like: $out" ;; esac
  case $out in *'phase'*) fail "the usage still names a phase: $out" ;; esac
}

case_handoff_refuses_unknown_space_and_bad_card() {
  demo
  if out=$(printf '%s\n' "$DONE_BLOCK" | "$E" task handoff nope ABC-122 2>&1); then fail "accepted an unknown space"; fi
  case $out in *"no ocnus space called 'nope'"*'not recorded'*) ;; *) fail "unhelpful message: $out" ;; esac
  case $out in *"space new"*) fail "invites the agent to make a space: $out" ;; esac
  if out=$(printf '%s\n' "$DONE_BLOCK" | "$E" task handoff demo not-a-card 2>&1); then fail "accepted a bad card"; fi
  case $out in *'not a card ID'*) ;; *) fail "unhelpful message: $out" ;; esac
  if out=$(printf '%s\n' "$DONE_BLOCK" | "$E" task handoff demo 2>&1); then fail "accepted no card"; fi
  [ ! -e "$(STORE)" ] || [ "$(rows)" = 0 ] || fail "recorded something"
}

# An agent's text is full of quotes, backticks and dollars. None of it may be
# run by a shell or read as SQL: it comes back exactly as it went in.
case_handoff_keeps_awkward_text() {
  demo
  IFS= read -r text <<'EOF'
It's "done"; ran `ls` and $HOME, then '); drop table handoffs; -- 100% \n .shell true
EOF
  block="step: define
status: done
next: plan
summary: $text"
  out=$(hand "$block") || fail "task handoff exited non-zero"
  [ "$out" = "$block" ] || fail "printed it back changed: $out"
  [ "$(q 'select summary from handoffs')" = "$text" ] || fail "stored it changed: $(q 'select summary from handoffs')"
  [ "$(rows)" = 1 ] || fail "the table is gone or has extra rows: $(rows)"
}

case_handoff_takes_a_lowercase_card() {
  demo
  printf '%s\n' "$DONE_BLOCK" | "$E" task handoff demo abc-122 >/dev/null || fail "task handoff exited non-zero"
  [ "$(q 'select card from handoffs')" = ABC-122 ] || fail "did not record the card's usual form"
}

case_handoff_honors_ocnus_home() {
  export OCNUS_HOME=$TMP/elsewhere
  demo
  hand "$DONE_BLOCK" >/dev/null || fail "task handoff exited non-zero"
  [ -f "$TMP/elsewhere/ocnus.db" ] || fail "the store is not in OCNUS_HOME"
  [ ! -e "$HOME/.config/ocnus/ocnus.db" ] || fail "made a store in the default folder too"
}

case_handoff_without_sqlite_says_so() {
  demo
  export OCNUS_SQLITE=no-such-sqlite3
  if out=$(hand "$DONE_BLOCK" 2>&1); then fail "claimed to record without sqlite3"; fi
  case $out in *'not recorded'*) ;; *) fail "does not say the hand-off was not recorded: $out" ;; esac
  # A block that breaks the rules is still refused for that, so the agent hears it.
  if out=$(hand 'step: define
status: done' 2>&1); then fail "accepted a broken block"; fi
  case $out in *'next'*) ;; *) fail "did not check the block first: $out" ;; esac
}

case_task_new_records_the_start() {
  started_demo
  "$E" task new demo abc-122 >/dev/null || fail "task new exited non-zero"
  [ "$(q "select card || '|' || step || '|' || status || '|' || next from handoffs")" = 'ABC-122|new|done|define' ] ||
    fail "no starting row: $(q 'select * from handoffs')"
}

# With stacking on, a review step that hands on to the pull request wakes
# ocnus's watch, so that its pass starts the slice above on this slice. With
# stacking off it wakes nothing, nor does a review step that sends the work
# back to the build step, and the hand-off is recorded either way. The watch
# runs only while a stacked start is due, so it needs a Linear key, and gh,
# as it does for the merges.
case_handoff_wakes_the_watch_at_review_only_with_stacking_on() {
  local back='step: review
status: done
next: build
summary: One item is not met.' onward='step: review
status: done
next: pr
summary: Every Done when item is met.'
  started_demo
  stub_gh
  export LINEAR_API_KEY=$KEY
  hand "$onward" >/dev/null || fail "could not record the review step with stacking off"
  [ -z "$(merges_runs)" ] || fail "with stacking off, the review step woke the watch: $(merges_runs)"
  "$E" stack on >/dev/null || fail "could not turn stacking on"
  hand "$back" >/dev/null || fail "could not record the review step that sends the work back"
  [ -z "$(merges_runs)" ] || fail "a review step that sends the work back woke the watch: $(merges_runs)"
  hand "$onward" >/dev/null || fail "could not record the review step with stacking on"
  [ "$(merges_runs | grep -c '')" = 1 ] || fail "with stacking on, the review step did not wake the watch once: $(merges_runs)"
  [ "$(q "select count(*) from handoffs where step = 'review'")" = 3 ] || fail "did not record the three review steps: $(rows)"
}

case_task_new_starts_without_sqlite() {
  started_demo
  export OCNUS_SQLITE=no-such-sqlite3
  out=$("$E" task new demo ABC-122) || fail "task new exited non-zero without sqlite3"
  grep -q '^do tab\.new ' "$TMP/herdr-calls.log" || fail "did not open the tab"
  case $out in *sqlite3*) ;; *) fail "did not say hand-offs are not recorded: $out" ;; esac
}

case_status_notes_missing_sqlite() {
  demo
  # Fill the doc in, so the space itself is not a problem.
  printf '# demo\n' > "$P/demo/SPACE.md"
  out=$("$E" status) || true
  case $out in *sqlite3*) fail "noted sqlite3 though it is installed: $out" ;; esac
  export OCNUS_SQLITE=no-such-sqlite3
  out=$("$E" status) || true
  case $out in *'sqlite3 is not installed'*) ;; *) fail "no note about sqlite3: $out" ;; esac
}

case_log_lists_a_cards_handoffs_in_order() {
  demo
  hand "$DONE_BLOCK" >/dev/null
  hand 'step: plan
status: needs-human
question: Reuse the invoice export?
options: yes | write a new one' >/dev/null
  printf 'step: define\nstatus: done\nnext: plan\nsummary: Another card entirely.\n' |
    "$E" task handoff demo ABC-9 >/dev/null
  space_made other
  printf 'step: define\nstatus: done\nnext: plan\nsummary: Another space entirely.\n' |
    "$E" task handoff other ABC-122 >/dev/null
  out=$("$E" task log demo abc-122) || fail "task log exited non-zero"
  first=$(printf '%s\n' "$out" | grep -n 'define' | head -1 | cut -d: -f1)
  second=$(printf '%s\n' "$out" | grep -n 'needs-human' | head -1 | cut -d: -f1)
  [ -n "$first" ] && [ -n "$second" ] && [ "$first" -lt "$second" ] || fail "not in the order they happened: $out"
  # Each field under its own name. The second row has no next, summary or
  # flags: fields that are empty in the middle must not shift the ones after.
  for want in 'define     done, then plan' '    summary: Set the type to fix.' '    flags: Not reproduced.' \
    '    question: Reuse the invoice export?' '    options: yes | write a new one'; do
    grep -qxF -- "$want" <<<"$out" ||
      grep -qF -- "  $want" <<<"$out" ||
      fail "the log has no line '$want': $out"
  done
  grep -Eq 'plan +needs-human( |$)' <<<"$out" || fail "the row with no next is printed wrongly: $out"
  case $out in *'Another card entirely.'*) fail "showed another card's hand-off: $out" ;; esac
  case $out in *'Another space entirely.'*) fail "showed another space's hand-off: $out" ;; esac
}

# A store that cannot be read is an error, not an empty history: for a
# card's log and the space's list, plain or as JSON. And `task log` says what
# it takes when given what it does not.
case_log_fails_when_the_store_cannot_be_read() {
  demo
  mkdir -p "$HOME/.config/ocnus"
  echo 'not a database' > "$HOME/.config/ocnus/ocnus.db"
  local card json
  for card in ABC-122 ''; do
    for json in '' --json; do
      # shellcheck disable=SC2086
      if out=$("$E" task log demo $card $json 2>&1); then fail "task log $card $json read a file that is not a database: $out"; fi
      case $out in *'could not read'*) ;; *) fail "task log $card $json does not say it could not read the store: $out" ;; esac
      case $out in *'No hand-offs'* | *'"cards":[]'* | *'"steps":[]'*) fail "task log $card $json claimed there are no hand-offs: $out" ;; esac
    done
  done
  if out=$("$E" task log demo --yaml ABC-122 2>&1); then fail "took an option it does not have"; fi
  case $out in *'--json'*) ;; *) fail "does not say which options there are: $out" ;; esac
  if out=$("$E" task log demo ABC-1 ABC-2 2>&1); then fail "took two cards"; fi
  case $out in *'[<card>]'*) ;; *) fail "the usage does not say the card can be left out: $out" ;; esac
}

case_handoff_says_when_it_cannot_write() {
  demo
  mkdir -p "$HOME/.config/ocnus/ocnus.db"
  if out=$(hand "$DONE_BLOCK" 2>&1); then fail "claimed to record into a folder"; fi
  case $out in *'not recorded'*) ;; *) fail "does not say the hand-off was not recorded: $out" ;; esac
}

case_task_new_starts_when_the_store_cannot_be_written() {
  started_demo
  mkdir -p "$HOME/.config/ocnus/ocnus.db"
  out=$("$E" task new demo ABC-122) || fail "task new exited non-zero with a store it cannot write"
  grep -q '^do tab\.new ' "$TMP/herdr-calls.log" || fail "did not open the tab"
  case $out in *'could not record'*) ;; *) fail "did not say the start was not recorded: $out" ;; esac
}

case_handoff_refuses_two_steps_in_one_value() {
  demo
  refused 'step: define plan
status: done
next: plan
summary: Done.' 'define plan'
  refused 'step: define
status: done
next: plan breakdown
summary: Done.' 'plan breakdown'
}

case_handoff_refuses_a_control_character() {
  demo
  refused "step: define
status: done
next: plan
summary: A tab$(printf '\t')in the middle." 'control character'
}

case_handoff_takes_crlf_lines() {
  demo
  printf 'step: define\r\nstatus: done\r\nnext: plan\r\nsummary: From a Windows editor.\r\n' |
    "$E" task handoff demo ABC-122 >/dev/null || fail "refused a block with CRLF line ends"
  [ "$(q "select step || '|' || summary from handoffs")" = 'define|From a Windows editor.' ] ||
    fail "kept the carriage returns: $(q 'select hex(summary) from handoffs')"
}

case_handoff_takes_indented_lines() {
  demo
  out=$(hand '  step: define
  status: done
  next: plan
  summary: Set the type to fix.
  flags: Not reproduced.') || fail "refused an indented block"
  [ "$out" = "$DONE_BLOCK" ] || fail "did not print it back without the indent: $out"
}

# The skills show each line with a hint in angle brackets. One left in is not
# a hand-off.
case_handoff_refuses_a_placeholder_left_in() {
  demo
  refused 'step: define
status: done
next: plan
summary: <one to three sentences on what you did>' 'placeholder'
}

case_handoff_refuses_a_very_long_line() {
  demo
  long=$(printf 'x%.0s' $(seq 1 5000))
  refused "step: define
status: done
next: plan
summary: $long" 'characters'
}

# On a Mac the folder demo also answers to Demo. A hand-off under the wrong
# name would never show in the log.
case_handoff_refuses_a_space_in_the_wrong_case() {
  demo
  if out=$(printf '%s\n' "$DONE_BLOCK" | "$E" task handoff Demo ABC-122 2>&1); then fail "accepted Demo for demo"; fi
  case $out in *'not recorded'*) ;; *) fail "unhelpful message: $out" ;; esac
  [ ! -e "$(STORE)" ] || [ "$(rows)" = 0 ] || fail "recorded a hand-off under the wrong name"
}

case_log_says_when_nothing_is_recorded() {
  demo
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero with nothing recorded"
  case $out in *'No hand-offs'*) ;; *) fail "does not say there are none: $out" ;; esac
  hand "$DONE_BLOCK" >/dev/null
  out=$("$E" task log demo ABC-7) || fail "task log exited non-zero for a card with none"
  case $out in *'No hand-offs'*) ;; *) fail "does not say there are none for that card: $out" ;; esac
}

# --- answers and times ------------------------------------------------------

case_handoff_records_an_answer() {
  demo
  block='step: breakdown
status: answered
answer: change specification: the athlete app only'
  out=$(hand "$block") || fail "task handoff exited non-zero"
  [ "$out" = "$block" ] || fail "did not print the block back: $out"
  [ "$(q "select step || '|' || status || '|' || answer from handoffs")" = 'breakdown|answered|change specification: the athlete app only' ] ||
    fail "wrong row: $(q 'select * from handoffs')"
}

case_handoff_checks_an_answer() {
  demo
  refused 'step: breakdown
status: answered' "'answer:'"
  refused 'step: breakdown
status: answered
answer: approve
summary: They approved.' 'summary'
  refused 'step: define
status: done
next: plan
summary: Done.
answer: approve' "'answer:'"
}

# The block in $2 must be recorded for the card $1 and printed back, and
# `task log` must then show each of the lines after it for that card.
step_logged() {
  local card=$1 block=$2 out want
  shift 2
  out=$(printf '%s\n' "$block" | "$E" task handoff demo "$card" 2>"$TMP/err") ||
    fail "task handoff refused the block: $(cat "$TMP/err")"
  [ "$out" = "$block" ] || fail "did not print the block back: $out"
  out=$("$E" task log demo "$card") || fail "task log exited non-zero"
  for want in "$@"; do
    grep -qF -- "$want" <<<"$out" || fail "the log has no line '$want': $out"
  done
}

# Each step of the build phase hands off as itself, each row for a card of
# its own. The build step hands off as build, with review next when it is
# done. The review hands off as review: when every Done when item is met,
# the pull request is next; when one is not, the build is. The pull request
# hands off as pr, and waits on the human to merge it. Its merge, with merged
# next, is in case_handoff_moves_the_card_to_done_on_the_merge and
# case_log_shows_a_pull_request_through_to_its_merge.
case_handoff_records_the_build_review_and_pr_steps() {
  demo
  step_logged ABC-1 'step: build
status: done
next: review
summary: Built the CSV export and its tests. The tests pass.' \
    'build      done, then review' '    summary: Built the CSV export and its tests. The tests pass.'
  step_logged ABC-2 'step: build
status: needs-human
question: The Plan names a helper that does not exist. Write it, or reuse the invoice export?
options: reuse the invoice export | write the helper' \
    'build      needs-human' \
    '    question: The Plan names a helper that does not exist. Write it, or reuse the invoice export?'
  step_logged ABC-3 'step: build
status: failed
reason: The card has no Plan, so nothing was built.' \
    'build      failed' '    reason: The card has no Plan, so nothing was built.'
  step_logged ABC-4 'step: review
status: done
next: pr
summary: All three Done when items are met, each by its test. The tests pass.' \
    'review     done, then pr' '    summary: All three Done when items are met, each by its test. The tests pass.'
  step_logged ABC-5 'step: review
status: done
next: build
summary: Item 2 is not met: no test checks that the file has one row per order.' \
    'review     done, then build' \
    '    summary: Item 2 is not met: no test checks that the file has one row per order.'
  step_logged ABC-6 'step: review
status: needs-human
question: Item 2 is still not met after one send-back. Build again, or stop?
options: build again | stop' \
    'review     needs-human' \
    '    question: Item 2 is still not met after one send-back. Build again, or stop?'
  step_logged ABC-7 'step: review
status: failed
reason: No worktree has commits ahead of main, so nothing was built.' \
    'review     failed' '    reason: No worktree has commits ahead of main, so nothing was built.'
  step_logged ABC-8 'step: pr
status: needs-human
question: Merge https://github.com/acme/shop/pull/7, then tell me when it has merged.
options: merged | stop here' \
    'pr         needs-human' \
    '    question: Merge https://github.com/acme/shop/pull/7, then tell me when it has merged.'
  step_logged ABC-9 'step: pr
status: failed
reason: gh is not signed in, so nothing was pushed. Run: gh auth login' \
    'pr         failed' '    reason: gh is not signed in, so nothing was pushed. Run: gh auth login'
}

# The pr step records a wait, with a summary alone, which is no question,
# printed back and kept as it is: pr checking for the checks of its pull
# requests, once they are open, in place of the merge question, for a card
# that is not stacked too, and pr waiting for a slice stacked on a slice
# below whose merge is not recorded, whose pull request below is not open
# yet. Either wait is refused, saying why and recording nothing, for another
# step, without its summary, or with a question or a next; a wait for the
# pull request below, for a card that is not stacked, and for one whose
# slice below has merged. The slice below has its task on this machine, as
# one that can still open its pull request has. Before LAB-553 the pr step
# asked for the merge at once, while the checks still ran.
case_handoff_records_a_wait_of_the_pr_step() {
  demo
  local out status wait checks='step: pr
status: checking
summary: Opened acme/api#7 into main, and moved ABC-122 to In Review.' below='step: pr
status: waiting
summary: The pull request of ABC-121, the slice below, is not open yet, so nothing was pushed.'
  out=$(hand "$checks") || fail "task handoff refused the wait for the checks of a card that is not stacked: $out"
  [ "$out" = "$checks" ] || fail "did not print the wait for the checks back: $out"
  [ "$(q "select step || '|' || status || '|' || coalesce(next, '') || '|' || summary || '|' || coalesce(question, '') from handoffs")" = \
    'pr|checking||Opened acme/api#7 into main, and moved ABC-122 to In Review.|' ] ||
    fail "wrong row: $(q 'select * from handoffs')"
  # A refusal is checked against an empty store.
  q 'delete from handoffs' >/dev/null
  refused "$below" "ABC-122 is not stacked on a slice below whose merge is not recorded, so its pr step has no pull request below to wait for"
  stack_recorded demo ABC-121 ABC-120 api feat/abc-120-first
  refused "$below" "ABC-122 is not stacked on a slice below whose merge is not recorded, so its pr step has no pull request below to wait for"
  stack_recorded demo ABC-122 ABC-121 api feat/abc-121-first
  mkdir -p "$P/demo/tasks/abc-121-first"
  for status in waiting checking; do
    wait=$below
    [ "$status" = waiting ] || wait=$checks
    refused "step: build
status: $status
summary: Waits." "$status is for the pr step alone"
    refused "step: pr
status: $status" "a hand-off with status $status needs a 'summary:' line"
    refused "$wait
question: Open it?" "a hand-off with status $status has no 'question:' line"
    refused "$wait
next: merged" "a hand-off with status $status has no 'next:' line"
  done
  refused 'step: pr
status: paused
summary: Waits.' 'Use done, needs-human, waiting, checking, answered or failed.'
  out=$(hand "$below") || fail "task handoff refused the wait: $out"
  [ "$out" = "$below" ] || fail "did not print the wait back: $out"
  [ "$(q "select step || '|' || status || '|' || coalesce(next, '') || '|' || summary || '|' || coalesce(question, '') from handoffs")" = \
    'pr|waiting||The pull request of ABC-121, the slice below, is not open yet, so nothing was pushed.|' ] ||
    fail "wrong row: $(q 'select * from handoffs')"
  put_for ABC-121 2026-01-01T12:00:00Z pr done merged
  out=$(hand "$below" 2>&1) && fail "recorded a wait once the slice below had merged: $out"
  case $out in *'ABC-122 is not stacked on a slice below whose merge is not recorded'*) ;;
    *) fail "did not say the slice below has merged: $out" ;; esac
  [ "$(q "select count(*) from handoffs where card = 'ABC-122'")" = 1 ] || fail "recorded a refused wait: $(q 'select * from handoffs')"
}

# A wait is refused, recording nothing, when the slice below can no longer
# open its pull request, so that the pr step asks the human instead of
# waiting for ever: when the slice below has no task on this machine, and
# when its latest hand-off is failed, which is named first when both are so.
# The refusal names the slice below and which of the two it is, and says to
# ask the human. The slice below with its task again, and its latest
# hand-off no longer failed, the wait is recorded. Once the slice below has
# merged, its task gone as `task finish` removes it, the wait is refused as
# for a slice below that has merged, not for its task.
case_handoff_refuses_a_wait_on_a_slice_below_that_cannot_open_its_pull_request() {
  demo
  local out ask='Ask the human what to do instead, as sdlc-pr says. Nothing was recorded.' wait='step: pr
status: waiting
summary: The pull request of ABC-121, the slice below, is not open yet, so nothing was pushed.'
  stack_recorded demo ABC-122 ABC-121 api feat/abc-121-first
  refused "$wait" "ABC-122 does not wait for the pull request below: ABC-121, the slice below it, has no task on this machine, so its pull request may never open. $ask"
  # A plain file in the task's place is no task.
  mkdir -p "$P/demo/tasks"
  : > "$P/demo/tasks/abc-121-first"
  refused "$wait" 'ABC-121, the slice below it, has no task on this machine'
  rm -f "$P/demo/tasks/abc-121-first"
  mkdir -p "$P/demo/tasks/abc-121-first"
  out=$(hand "$wait") || fail "task handoff refused the wait once the slice below had its task: $out"
  put_for ABC-121 2026-01-01T12:00:00Z review failed
  out=$(hand "$wait" 2>&1) && fail "recorded a wait on a slice below whose latest hand-off is failed: $out"
  case $out in
    *"ABC-122 does not wait for the pull request below: ABC-121, the slice below it, has failed (see: ocnus task log demo ABC-121), so its pull request may never open. $ask"*) ;;
    *) fail "did not say the slice below has failed and to ask the human: $out" ;;
  esac
  rm -rf "$P/demo/tasks/abc-121-first"
  out=$(hand "$wait" 2>&1) && fail "recorded a wait on a slice below that failed and has no task: $out"
  case $out in *'ABC-121, the slice below it, has failed'*) ;;
    *) fail "did not name the failed hand-off first: $out" ;; esac
  [ "$(q "select count(*) from handoffs where card = 'ABC-122'")" = 1 ] || fail "recorded a refused wait: $(q 'select * from handoffs')"
  mkdir -p "$P/demo/tasks/abc-121-first"
  put_for ABC-121 2026-01-01T12:05:00Z review answered '' 'build again'
  out=$(hand "$wait") || fail "task handoff refused the wait once the slice below's latest hand-off was not failed: $out"
  [ "$(q "select count(*) from handoffs where card = 'ABC-122'")" = 2 ] || fail "did not record the wait: $(q 'select * from handoffs')"
  rm -rf "$P/demo/tasks/abc-121-first"
  put_for ABC-121 2026-01-01T13:00:00Z pr done merged
  out=$(hand "$wait" 2>&1) && fail "recorded a wait once the slice below had merged: $out"
  case $out in *'ABC-122 is not stacked on a slice below whose merge is not recorded'*) ;;
    *) fail "did not refuse the wait as for a slice below that has merged: $out" ;; esac
}

# The review step's done block carries the risk tier it set from the files
# the change touches, high, normal or low, with pr next or build next. It is
# recorded in its own column, printed back after the summary and the flags,
# and shown under the review row in the log, in words and in JSON.
case_handoff_records_the_review_steps_risk_tier() {
  demo
  step_logged ABC-1 'step: review
status: done
next: pr
summary: All three Done when items are met, each by its test. The tests pass.
flags: Item 3 is for the human: run ocnus update.
risk: high' \
    'review     done, then pr' '    flags: Item 3 is for the human: run ocnus update.' '    risk: high'
  step_logged ABC-2 'step: review
status: done
next: build
summary: Item 2 is not met: no test checks that the file has one row per order.
risk: low' \
    'review     done, then build' '    risk: low'
  step_logged ABC-3 'step: review
status: done
next: pr
summary: Both Done when items are met. The tests pass.
risk: normal' '    risk: normal'
  [ "$(q "select card || '|' || risk from handoffs order by id")" = 'ABC-1|high
ABC-2|low
ABC-3|normal' ] || fail "the tiers are not in the store's risk column: $(q 'select card, risk from handoffs')"
  # Printed in the usual order whatever order it is given in.
  out=$(printf 'risk: normal\nsummary: Done.\nnext: pr\nstatus: done\nstep: review\n' | "$E" task handoff demo ABC-4) ||
    fail "task handoff refused a block with risk first"
  [ "$out" = 'step: review
status: done
next: pr
summary: Done.
risk: normal' ] || fail "did not put risk in its place: $out"
  out=$("$E" task log demo ABC-1) || fail "task log exited non-zero"
  [ "$(printf '%s\n' "$out" | grep -c 'risk:')" = 1 ] || fail "the log shows a risk line on another row: $out"
  out=$("$E" task log demo ABC-1 --json) || fail "task log --json exited non-zero: $out"
  j_is '.steps[0].risk' high
  out=$("$E" task log demo ABC-4 --json) || fail "task log --json exited non-zero: $out"
  j_is '.steps[0].risk' normal
}

# risk: goes on the review step's done block alone, and only as high, normal
# or low. Anywhere else, or with another value, the block is refused, saying
# so, and nothing is recorded.
case_handoff_refuses_a_risk_tier_that_does_not_belong() {
  demo
  local block
  for block in 'step: build
status: done
next: review
summary: Built it.
risk: high' 'step: pr
status: done
next: merged
summary: Merged.
risk: low' 'step: define
status: done
next: plan
summary: Done.
risk: normal' 'step: review
status: needs-human
question: Item 2 is still not met after one send-back. Build again, or stop?
options: build again | stop
risk: high' 'step: review
status: failed
reason: Nothing was built.
risk: normal'; do
    refused "$block" "'risk:' goes only on the review step's done block"
  done
  for block in medium High none 'high, from .github/'; do
    refused "step: review
status: done
next: pr
summary: Done.
risk: $block" "'risk:' can only be high, normal or low"
  done
}

# A store made before the risk line has no column for it. task log reads it
# as it is, and the next block recorded adds the column.
case_log_reads_a_store_from_before_the_risk_line() {
  demo
  sqlite3 -init /dev/null "$(STORE)" 'create table handoffs (
    id integer primary key, at text not null, space text not null,
    card text not null, step text not null, status text not null,
    next text, summary text, flags text, question text, options text,
    answer text, reason text, approved text, closed text);' || fail "could not make a store as it was before"
  put 2026-01-01T10:00:00Z review done pr
  out=$("$E" task log demo ABC-122) || fail "task log failed on a store from before: $out"
  case $out in *risk:*) fail "the log shows a tier nothing recorded: $out" ;; esac
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json failed on a store from before: $out"
  j_is '.steps[0].risk' null
  [ "$(q "select count(*) from pragma_table_info('handoffs') where name = 'risk'")" = 0 ] ||
    fail "task log added the column"
  printf 'step: review\nstatus: done\nnext: pr\nsummary: Done.\nrisk: low\n' | "$E" task handoff demo ABC-123 >/dev/null ||
    fail "task handoff could not record a tier in a store from before"
  [ "$(q "select risk from handoffs where card = 'ABC-123'")" = low ] || fail "the tier was not recorded: $(q 'select * from handoffs')"
}

# The review step's done block carries the findings of its round, each as
# its grade, its repo and its class of bug, separated by |, which `task
# findings` lists for the cards after it. It is recorded in its own column,
# as given, printed back after the tier, and shown under the review row in
# the log, in words and in JSON.
case_handoff_records_the_review_steps_findings() {
  demo
  step_logged ABC-1 'step: review
status: done
next: build
summary: The defect pass sent back one Important finding.
flags: Seen before: the unquoted variable, as on ABC-0. A REVIEW.md line under Failures would catch it.
risk: normal
findings: Important ocnus: unquoted variable | Minor ocnus: comment says the wrong file' \
    'review     done, then build' '    risk: normal' \
    '    findings: Important ocnus: unquoted variable | Minor ocnus: comment says the wrong file'
  step_logged ABC-2 'step: review
status: done
next: pr
summary: All items are met. The tests pass.
findings: Critical shop-api: SQL built from user input: it runs any query' \
    '    findings: Critical shop-api: SQL built from user input: it runs any query'
  [ "$(q "select card || '|' || findings from handoffs order by id")" = 'ABC-1|Important ocnus: unquoted variable | Minor ocnus: comment says the wrong file
ABC-2|Critical shop-api: SQL built from user input: it runs any query' ] ||
    fail "the findings are not in the store's findings column: $(q 'select card, findings from handoffs')"
  # Printed in the usual order whatever order it is given in.
  out=$(printf 'findings: Minor web: typo\nrisk: low\nsummary: Done.\nnext: pr\nstatus: done\nstep: review\n' |
    "$E" task handoff demo ABC-3) || fail "task handoff refused a block with findings first"
  [ "$out" = 'step: review
status: done
next: pr
summary: Done.
risk: low
findings: Minor web: typo' ] || fail "did not put findings in its place: $out"
  out=$("$E" task log demo ABC-1) || fail "task log exited non-zero"
  [ "$(printf '%s\n' "$out" | grep -c 'findings:')" = 1 ] || fail "the log shows a findings line on another row: $out"
  out=$("$E" task log demo ABC-1 --json) || fail "task log --json exited non-zero: $out"
  j_is '.steps[0].findings' 'Important ocnus: unquoted variable | Minor ocnus: comment says the wrong file'
  out=$("$E" task log demo ABC-3 --json) || fail "task log --json exited non-zero: $out"
  j_is '.steps[0].findings' 'Minor web: typo'
}

# findings: goes on the review step's done block alone, and each of its
# items is a grade, Critical, Important or Minor, a repo, a colon and a
# class of bug. Anywhere else, or with an item that is not one, the block is
# refused, saying so, and nothing is recorded.
case_handoff_refuses_findings_that_do_not_belong() {
  demo
  local block
  for block in 'step: build
status: done
next: review
summary: Built it.
findings: Minor ocnus: typo' 'step: pr
status: done
next: merged
summary: Merged.
findings: Minor ocnus: typo' 'step: review
status: needs-human
question: Item 2 is still not met after one send-back. Build again, or stop?
options: build again | stop
findings: Minor ocnus: typo' 'step: review
status: failed
reason: Nothing was built.
findings: Minor ocnus: typo'; do
    refused "$block" "'findings:' goes only on the review step's done block"
  done
  for block in 'unquoted variable' 'Major ocnus: unquoted variable' 'important ocnus: unquoted variable' \
      'Important: unquoted variable' 'Important ocnus unquoted variable' 'Important ocnus:' \
      'Important ocnus: ' 'Important two words: unquoted variable' \
      'Minor ocnus: typo |' '| Minor ocnus: typo' 'Minor ocnus: typo || Minor web: typo' \
      'Minor ocnus: typo | Major web: typo' 'Important `cli/lib/task.sh:12` unquoted variable'; do
    refused "step: review
status: done
next: pr
summary: Done.
findings: $block" "'findings:' has an item that is not a finding"
  done
}

# A store made before the findings line has no column for it. task log
# reads it as it is, and the next block recorded adds the column.
case_log_reads_a_store_from_before_the_findings_line() {
  demo
  sqlite3 -init /dev/null "$(STORE)" 'create table handoffs (
    id integer primary key, at text not null, space text not null,
    card text not null, step text not null, status text not null,
    next text, summary text, flags text, question text, options text,
    answer text, reason text, approved text, closed text, risk text);' || fail "could not make a store as it was before"
  put 2026-01-01T10:00:00Z review done pr
  out=$("$E" task log demo ABC-122) || fail "task log failed on a store from before: $out"
  case $out in *findings:*) fail "the log shows findings nothing recorded: $out" ;; esac
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json failed on a store from before: $out"
  j_is '.steps[0].findings' null
  [ "$(q "select count(*) from pragma_table_info('handoffs') where name = 'findings'")" = 0 ] ||
    fail "task log added the column"
  printf 'step: review\nstatus: done\nnext: pr\nsummary: Done.\nfindings: Minor ocnus: typo\n' |
    "$E" task handoff demo ABC-123 >/dev/null || fail "task handoff could not record findings in a store from before"
  [ "$(q "select findings from handoffs where card = 'ABC-123'")" = 'Minor ocnus: typo' ] ||
    fail "the findings were not recorded: $(q 'select * from handoffs')"
}

# merged is where a card ends. A step can hand on to it, but nothing hands
# off as it.
case_handoff_refuses_merged_as_a_step() {
  demo
  refused 'step: merged
status: done
next: pr
summary: Merged.' 'merged'
  refused 'step: merged
status: failed
reason: Not merged.' 'merged'
}

# No step hands a card on to research: a card is researched only when task
# new starts it so, before its run starts. A block that names research next
# is refused from every step, saying so, with nothing recorded.
case_handoff_refuses_research_as_next() {
  demo
  local step
  for step in define plan breakdown research quick refresh build review pr; do
    refused "step: $step
status: done
next: research
summary: Look into it first." 'no step hands a card on to research'
  done
}

# Only a card task new started at research has a research step: a research
# block of any status is refused, saying how a card is researched, with no
# store, for a card with no new row, and for one task new started at define.
# Once task new starts it again at research, the block is taken.
case_handoff_refuses_research_for_a_card_not_started_there() {
  demo
  local block='step: research
status: needs-human
question: Which of the things should the card do?
options: all of them | some of them, by number | none of them | look further'
  refused "$block" 'ABC-122 was not started at the research step'
  researched ABC-121
  out=$(hand "$block" 2>&1) && fail "took a research block for a card with no new row: $out"
  case $out in *'ABC-122 was not started at the research step'*'--research'*) ;; *) fail "did not say how a card is researched: $out" ;; esac
  q "insert into handoffs (at, space, card, step, status, next)
    values ('$(date -u +%Y-%m-%dT%H:%M:%SZ)', 'demo', 'ABC-122', 'new', 'done', 'define');"
  out=$(hand 'step: research
status: failed
reason: Stopped.' 2>&1) && fail "took a research block for a card started at define: $out"
  case $out in *'ABC-122 was not started at the research step'*) ;; *) fail "did not say the card was not started at research: $out" ;; esac
  [ "$(q "select count(*) from handoffs where card = 'ABC-122'")" = 1 ] || fail "recorded a research block: $(q "select step, status from handoffs")"
  researched
  out=$(hand "$block" 2>&1) || fail "task handoff refused a research block for a card started there: $out"
}

# research hands on to define once the human has chosen which things to do,
# or to merged when they chose none: any other step that can come next is
# refused, saying what to write, with nothing recorded.
case_handoff_takes_research_on_to_define_or_merged() {
  demo
  local next
  for next in plan breakdown start refresh build review pr quick; do
    refused "step: research
status: done
next: $next
summary: Answered the question." "write 'next: define' or 'next: merged', not 'next: $next'"
  done
  research_answered
  out=$(hand 'step: research
status: done
next: define
summary: Answered the question. The human approved 1 and 3.' 2>&1) ||
    fail "task handoff refused research done with next: define after the human's answer: $out"
  [ "$(q "select step || ' ' || status || ' ' || coalesce(next, '-') from handoffs where card = 'ABC-122' order by id")" = 'new done research
research answered -
research done define' ] || fail "wrong rows: $(q 'select step, status, next from handoffs order by id')"
}

# The research step always asks the human which of the things it found to
# do, whatever the breakdown approval says, so research done is recorded only
# right after their answer, with define next or merged next: before any
# question, and after a question not yet answered, it is refused, saying
# so, with the approval off too.
case_handoff_takes_research_done_only_after_the_humans_answer() {
  demo
  approval_off
  local n block next
  researched
  for next in merged define; do
    block="step: research
status: done
next: $next
summary: Answered the question."
    out=$(hand "$block" 2>&1) && fail "took research done with next: $next and no question asked: $out"
    case $out in *'always asks the human'*'research answered'*) ;; *) fail "did not say the human is asked first: $out" ;; esac
  done
  hand 'step: research
status: needs-human
question: Which of the things should the card do?
options: all of them | some of them, by number | none of them | look further' >/dev/null 2>&1 ||
    fail "task handoff refused the research question"
  n=$(rows)
  out=$(hand "$block" 2>&1) && fail "took research done with its question unanswered: $out"
  [ "$(rows)" = "$n" ] || fail "recorded a refused research done: $(rows) rows, not $n"
  hand 'step: research
status: answered
answer: none of them' >/dev/null && hand "$block" >/dev/null 2>&1 ||
    fail "task handoff refused research done right after the human's answer"
}

# At the breakdown approval of a researched card, the human can send it back
# to research: once breakdown has asked and recorded their answer, the
# research step asks again, records their new answer and hands on to define,
# and define, plan and breakdown follow as before, asking for approval again.
case_handoff_takes_research_again_after_the_breakdown_approval() {
  demo
  local block out
  research_answered
  for block in 'step: research
status: done
next: define
summary: Answered the question. The human approved 1.' 'step: define
status: done
next: plan
summary: Wrote the Specification.' 'step: plan
status: done
next: breakdown
summary: Wrote the Plan.' 'step: breakdown
status: needs-human
question: Approve ABC-122 as specified, planned and broken down, and start its build phase?
options: approve | change breakdown | change plan | change specification | change research' 'step: breakdown
status: answered
answer: change research: look at the cache too' 'step: research
status: needs-human
question: Which of the things worth doing on ABC-122 should the card do?
options: all of them | some of them, by number | none of them | look further' 'step: research
status: answered
answer: 1 and 2' 'step: research
status: done
next: define
summary: Looked at the cache too. The human approved 1 and 2.' 'step: define
status: done
next: plan
summary: Rewrote the Specification.' 'step: plan
status: done
next: breakdown
summary: Rewrote the Plan.'; do
    out=$(hand "$block" 2>&1) || { fail "task handoff refused a step of the card sent back to research: $out"$'\n'"$block"; return; }
  done
  [ "$(q "select group_concat(step || ' ' || status, ', ') from (select step, status from handoffs where card = 'ABC-122' order by id)")" = \
    'new done, research answered, research done, define done, plan done, breakdown needs-human, breakdown answered, research needs-human, research answered, research done, define done, plan done' ] ||
    fail "wrong rows: $(q "select step, status from handoffs where card = 'ABC-122' order by id")"
}

# A card task new started at define has no research to go back to: after its
# breakdown approval's answer, a research block is refused, saying how a card
# is researched, with nothing recorded.
case_handoff_refuses_research_after_the_approval_of_a_card_not_researched() {
  demo
  local n step next status at
  researched ABC-121
  at=$(date -u +%Y-%m-%dT%H:%M:%SZ)
  q "insert into handoffs (at, space, card, step, status, next) values ('$at', 'demo', 'ABC-122', 'new', 'done', 'define');"
  for step in 'define done plan' 'plan done breakdown' 'breakdown needs-human -' 'breakdown answered -'; do
    read -r step status next <<<"$step"
    [ "$next" != - ] || next=''
    q "insert into handoffs (at, space, card, step, status, next) values ('$at', 'demo', 'ABC-122', '$step', '$status', nullif('$next', ''));"
  done
  n=$(rows)
  out=$(hand 'step: research
status: needs-human
question: Which of the things worth doing on ABC-122 should the card do?
options: all of them | some of them, by number | none of them | look further' 2>&1) &&
    fail "took a research block after the approval of a card started at define: $out"
  case $out in *'ABC-122 was not started at the research step'*'--research'*) ;; *) fail "did not say how a card is researched: $out" ;; esac
  [ "$(rows)" = "$n" ] || fail "recorded a research block: $(rows) rows, not $n"
}

# The line that names the step was called phase. A block that still has one,
# from an agent that started before the rename, is refused with what to write
# instead, even when it has a step: line too.
case_handoff_refuses_a_phase_line() {
  demo
  refused 'phase: define
status: done
next: plan
summary: Done.' "write 'step:'"
  refused 'step: define
phase: define
status: done
next: plan
summary: Done.' "write 'step:'"
}

# Two tasks can hand off at the same moment. Each hand-off must be recorded,
# and what the store held before them kept.
case_hand_offs_at_once_are_all_recorded() {
  demo; make_store
  local i
  for i in 1 2 3 4 5 6; do
    printf 'step: plan\nstatus: done\nnext: breakdown\nsummary: Writer %s.\n' "$i" |
      "$E" task handoff demo "ABC-$i" >/dev/null 2>&1 &
  done
  wait
  [ "$(q "select count(*) from handoffs where step = 'plan'")" = 6 ] ||
    fail "expected six hand-offs at once, got $(q "select count(*) from handoffs where step = 'plan'")"
  [ "$(rows)" = 7 ] || fail "expected the store's first row and six more, got $(rows)"
  [ "$(q "select card || '|' || step || '|' || summary from handoffs order by id limit 1")" = 'ABC-1|define|Set the type to fix.' ] ||
    fail "lost the store's first row: $(q 'select * from handoffs')"
}

# Reading never changes the store, and one that cannot be written is still
# read: the card's log, its JSON and the space's JSON all show what it holds,
# and the file is the same afterwards.
case_log_reads_a_store_it_cannot_write() {
  demo; make_store
  put 2026-01-01T10:00:00Z define done plan
  chmod 444 "$(STORE)"
  local sum
  sum=$(cksum < "$(STORE)")
  out=$("$E" task log demo ABC-122) || fail "task log failed on a store it cannot write: $out"
  log_has '^2026-01-01T10:00:00Z  define +done, then plan$'
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json failed on a store it cannot write: $out"
  j_is '.steps | length' 1; j_is '.steps[0].step' define; j_is '.steps[0].next' plan
  # The store has no sessions table, and reading it makes none.
  j_is '.sessions | tojson' '[]'
  out=$("$E" task log demo --json) || fail "task log --json with no card failed on a store it cannot write: $out"
  j_is '[.cards[] | select(.card == "ABC-122") | .step] | join(" ")' define
  [ "$(cksum < "$(STORE)")" = "$sum" ] || fail "task log changed a store it cannot write"
  chmod 644 "$(STORE)"
}

case_log_shows_how_long_each_step_took() {
  demo; make_store; seven_rows
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero"
  log_has 'new +done, then define$'
  log_has 'define +done, then plan +50s$'
  log_has 'plan +done, then breakdown +1m 44s$'
  log_has 'breakdown +needs-human +5s$'
  # The wait is a line of its own, and the step after it counts only its own time.
  log_has 'breakdown +answered +waited 7m 04s$'
  log_has '^    answer: change specification$'
  log_has 'define +done, then plan +20s$'
  log_has 'plan +done, then breakdown +1h 02m$'
  case $out in *'waiting on the human for'*) fail "says it is waiting, though the last row is not a question: $out" ;; esac
}

# Each review has its own time, after the build before it, and so does the
# wait on the human once the work has been sent back.
case_log_shows_how_long_each_review_took() {
  demo; make_store
  put 2026-01-01T10:00:00Z build done review
  put 2026-01-01T10:03:20Z review failed
  put 2026-01-01T10:10:00Z build done review
  put 2026-01-01T10:12:30Z review done build
  put 2026-01-01T10:30:30Z build done review
  put 2026-01-01T10:32:15Z review needs-human
  put 2026-01-01T10:39:15Z review answered '' 'build again'
  put 2026-01-01T10:39:25Z review done build
  put 2026-01-01T10:54:25Z build done review
  put 2026-01-01T10:56:25Z review done pr
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero"
  log_has 'review +failed +3m 20s$'
  log_has 'review +done, then build +2m 30s$'
  log_has 'review +needs-human +1m 45s$'
  log_has 'review +answered +waited 7m 00s$'
  log_has 'review +done, then build +10s$'
  log_has 'review +done, then pr +2m 00s$'
}

# The pull request is a step with a time of its own, after the review. The
# time it waits for the human to merge it is a wait, counted in no step, and
# so is the wait after a "merged" that came too soon. Once it has merged, the
# card stands at merged, in its own view, in the list and in their JSON.
case_log_shows_a_pull_request_through_to_its_merge() {
  demo; make_store
  put 2026-01-01T10:00:00Z start done build
  put 2026-01-01T10:20:00Z build done review
  put 2026-01-01T10:25:00Z review done pr
  put 2026-01-01T10:26:30Z pr needs-human
  put 2026-01-01T10:46:30Z pr answered '' merged
  put 2026-01-01T10:46:45Z pr needs-human
  put 2026-01-01T11:16:45Z pr answered '' merged
  put 2026-01-01T11:17:00Z pr done merged
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero"
  log_has 'review +done, then pr +5m 00s$'
  log_has 'pr +needs-human +1m 30s$'
  log_has 'pr +answered +waited 20m 00s$'
  log_has 'pr +needs-human +15s$'
  log_has 'pr +answered +waited 30m 00s$'
  log_has 'pr +done, then merged +15s$'
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
  j_is .state merged; j_is .waiting null
  j_is '.steps[4].kind' wait; j_is '.steps[4].took' 'waited 20m 00s'
  j_is '.steps[7].label' 'pr done'; j_is '.steps[7].next' merged; j_is '.steps[7].took' 15s
  out=$("$E" task log demo) || fail "task log with no card exited non-zero"
  log_has '^ABC-122 +merged +for '
  out=$("$E" task log demo --json) || fail "task log --json with no card exited non-zero"
  j_is '[.cards[] | select(.card == "ABC-122") | .state] | join(" ")' merged
  j_is '[.cards[] | select(.card == "ABC-122") | .next] | join(" ")' merged
}

# Rows from before answers were recorded: the step after a question cannot be
# told from the wait before it, and the log says so.
case_log_marks_a_step_that_includes_waiting() {
  demo; make_store
  put 2026-01-01T10:02:39Z breakdown needs-human
  put 2026-01-01T10:10:03Z define done plan
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero"
  log_has 'define +done, then plan +7m 24s, includes waiting on the human$'
  # The view also gives the time alone, for a reader with room for little.
  out=$("$E" task log demo ABC-122 --json)
  j_is '.steps[1].took' '7m 24s, includes waiting on the human'; j_is '.steps[1].short' '7m 24s'
}

# A question asked 125 seconds ago is still waiting, in the log and in its
# JSON.
case_log_shows_a_question_still_waiting() {
  demo; make_store
  put 2026-01-01T10:00:00Z plan done breakdown
  q "insert into handoffs (at, space, card, step, status, question, options)
     values (strftime('%Y-%m-%dT%H:%M:%SZ', 'now', '-125 seconds'), 'demo', 'ABC-122', 'breakdown', 'needs-human', 'Approve?', 'approve | change plan');"
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero"
  log_has '^    waiting on the human for 2m [0-5][0-9]s$'
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
  j_is .state 'waiting on the human'
  grep -Eq '^waiting on the human for 2m [0-5][0-9]s$' <<<"$(j .waiting)" || fail "wrong waiting line: $(j .waiting)"
  j_is '.steps[1].question' 'Approve?'
}

# --- the card's attachment in Linear, at every hand-off ---------------------

# demo with a store, then a name for the machine, mac-a, a key, and the
# stand-in Linear that keeps each card's attachment (stub_linear_holder).
holder_demo() {
  demo
  make_store
  machine_named mac-a
  export LINEAR_API_KEY=$KEY
  stub_linear_holder
}
# The metadata of the attachment the stand-in Linear keeps for ABC-122, as
# JSON, or nothing.
held() { cat "$TMP/linear/attachment-ABC-122.json" 2>/dev/null; }

PLAN_BLOCK='step: plan
status: done
next: breakdown
summary: Wrote the Plan.'

# Every hand-off on a machine with a name and a key reads the card's
# attachment in Linear, then writes it held by this machine, at the
# hand-off just recorded, with the card's whole log, and the block printed
# is still the block alone. Before this card, only task handover wrote it.
case_handoff_holds_the_card_in_linear_with_its_whole_log() {
  holder_demo
  local out
  out=$(hand "$DONE_BLOCK" 2>/dev/null) || fail "the first hand-off exited non-zero"
  [ "$out" = "$DONE_BLOCK" ] || fail "did not print the block alone: $out"
  out=$(hand "$PLAN_BLOCK" 2>&1) || fail "the second hand-off exited non-zero: $out"
  [ "$out" = "$PLAN_BLOCK" ] || fail "said more than the block: $out"
  [ "$(attachments_sent | grep -c '')" = 2 ] || fail "did not write the attachment once at each hand-off: $(attachments_sent)"
  [ "$(grep -c 'attachments(' "$TMP/curl-calls.log")" = 2 ] || fail "did not read the attachment before each write: $(curl_calls)"
  [ "$(jq -r .title <<< "$(attachments_sent | tail -n 1)")" = 'ocnus: held by mac-a' ] ||
    fail "the attachment's title does not say mac-a holds it: $(attachments_sent | tail -n 1)"
  [ "$(jq -c '[.machine, .released, .step, .status, .next, .repos]' <<< "$(held)")" = '["mac-a",false,"plan","done","breakdown",[]]' ] ||
    fail "Linear does not have the card held by mac-a at its plan: $(held)"
  [ "$(jq -r '.log | fromjson | map(.origin + " " + .step + " " + .status + " " + .summary) | join("|")' <<< "$(held)")" = \
    'mac-a define done Set the type to fix.|mac-a plan done Wrote the Plan.' ] ||
    fail "the attachment does not carry the card's whole log: $(held)"
}

# A machine with no name, or no key, asks Linear nothing at a hand-off. With
# both, a Linear that cannot be asked, or that refuses the write, is a note
# on stderr: the hand-off is recorded, and the block printed, all the same.
case_handoff_asks_linear_nothing_without_a_name_and_notes_a_failure() {
  holder_demo
  local out err
  rm -f "$HOME/.config/ocnus/machine"
  hand "$DONE_BLOCK" >/dev/null 2>&1 || fail "the hand-off on a machine with no name exited non-zero"
  machine_named mac-a
  ( unset LINEAR_API_KEY; hand "$PLAN_BLOCK" >/dev/null 2>&1 ) || fail "the hand-off with no key exited non-zero"
  [ "$(curl_count)" = 0 ] || fail "asked Linear with no name or no key: $(curl_calls)"
  echo '{"errors":[{"message":"Linear is down for maintenance"}]}' > "$TMP/linear/1.json"
  out=$(hand "$DONE_BLOCK" 2>"$TMP/err") || fail "the hand-off exited non-zero when Linear could not be read: $out"
  err=$(cat "$TMP/err")
  [ "$out" = "$DONE_BLOCK" ] || fail "did not print the block when Linear could not be read: $out"
  case $err in
    *'note      could not ask Linear who holds ABC-122, so its attachment there was not brought up to date: Linear answered with an error: Linear is down for maintenance.'*) ;;
    *) fail "did not note that Linear could not be asked: $err" ;;
  esac
  [ -z "$(attachments_sent)" ] || fail "wrote the attachment when it could not read it: $(attachments_sent)"
  rm -f "$TMP/linear/1.json"; linear_afresh
  echo '{"errors":[{"message":"Linear refused the write"}]}' > "$TMP/linear/2.json"
  out=$(hand "$PLAN_BLOCK" 2>"$TMP/err") || fail "the hand-off exited non-zero when Linear refused the write: $out"
  case $(cat "$TMP/err") in
    *"note      could not write ABC-122's attachment in Linear, so it holds the card as an earlier hand-off left it: Linear answered with an error: Linear refused the write."*) ;;
    *) fail "did not note that the write was refused: $(cat "$TMP/err")" ;;
  esac
  [ "$(q "select count(*) from handoffs where card = 'ABC-122'")" = 4 ] || fail "did not record each hand-off: $(q 'select * from handoffs')"
}

# A hand-off of a card that mac-b holds in Linear, as once mac-b wrote it up,
# and that this machine never held there: it is recorded here, but nothing
# is written in Linear, nor is the card recorded as handed over, since mac-b
# took nothing from here. A note says how to go on with it here.
case_handoff_leaves_a_card_held_elsewhere_alone() {
  holder_demo
  local out
  held_by_b ABC-122
  out=$(hand "$DONE_BLOCK" 2>"$TMP/err") || fail "the hand-off exited non-zero: $out"
  [ "$out" = "$DONE_BLOCK" ] || fail "did not print the block alone: $out"
  case $(cat "$TMP/err") in
    *"note      $(held_says ABC-122)"*) ;;
    *) fail "did not note that mac-b holds the card: $(cat "$TMP/err")" ;;
  esac
  [ -z "$(attachments_sent)" ] || fail "wrote the attachment of a card mac-b holds: $(attachments_sent)"
  [ "$(held)" = "$(b_attachment)" ] || fail "changed the attachment mac-b wrote: $(held)"
  [ "$(q "select group_concat(step, ' ') from handoffs where card = 'ABC-122'")" = define ] ||
    fail "did not record the hand-off alone: $(q "select step, summary from handoffs where card = 'ABC-122'")"
}

# A run of a card that ended on mac-b, its merge recorded there, holds the
# card for no machine: a hand-off of it here, which mac-b took nothing from,
# holds it in Linear on mac-a, from no machine, with mac-a's log alone, and
# nothing here is recorded as handed over. The hand-off after it brings the
# attachment up to date as any does, with no note.
case_handoff_holds_a_card_whose_run_ended_elsewhere() {
  holder_demo
  local out
  held_by_b ABC-122
  b_attachment ended > "$TMP/linear/attachment-ABC-122.json"
  out=$(hand "$DONE_BLOCK" 2>&1) || fail "the hand-off exited non-zero: $out"
  [ "$out" = "$DONE_BLOCK" ] || fail "said more than the block: $out"
  [ "$(jq -c '[.machine, .released, .step, .status, .next, has("from")]' <<< "$(held)")" = '["mac-a",false,"define","done","plan",false]' ] ||
    fail "Linear does not have the card held by mac-a at its define step: $(held)"
  [ "$(jq -r '.log | fromjson | map(.origin + " " + .summary) | join("|")' <<< "$(held)")" = 'mac-a Set the type to fix.' ] ||
    fail "the attachment does not carry mac-a's log alone: $(held)"
  out=$(hand "$PLAN_BLOCK" 2>&1) || fail "the hand-off after it exited non-zero: $out"
  [ "$out" = "$PLAN_BLOCK" ] || fail "the hand-off after it said more than the block: $out"
  [ "$(jq -c '[.machine, .step, (.log | fromjson | map(.step))]' <<< "$(held)")" = '["mac-a","plan",["define","plan"]]' ] ||
    fail "the hand-off after it did not bring the attachment up to date: $(held)"
  [ "$(q "select group_concat(step, ' ') from handoffs where card = 'ABC-122'")" = 'define plan' ] ||
    fail "recorded more than the hand-offs: $(q "select step, summary from handoffs where card = 'ABC-122'")"
}

# ABC-122 in its build phase, on holder_demo's machine: the repo api, cloned
# from a bare origin at $HOME/Dev/api.origin.git and added to demo, and the
# task ABC-122's start made, a worktree of api, $WT, on feat/abc-122-x from
# main, with the start recorded as task start records it.
holder_build_demo() {
  holder_demo
  git init -q -b main "$HOME/Dev/api.seed"
  git -C "$HOME/Dev/api.seed" -c user.name=t -c user.email=t@t commit -q --allow-empty -m init
  git clone -q --bare "$HOME/Dev/api.seed" "$HOME/Dev/api.origin.git"
  git clone -q "$HOME/Dev/api.origin.git" "$HOME/Dev/api"
  space_repo_made demo "$HOME/Dev/api"
  WT=$P/demo/tasks/abc-122-x/api
  git -C "$HOME/Dev/api" worktree add -q -b feat/abc-122-x "$WT" main || fail "could not make the task"
  put 2026-01-01T10:00:00Z new done define
  put 2026-01-01T10:10:00Z breakdown done start
  put 2026-01-01T10:20:00Z start done refresh
}
# Commit a file in $WT, or with --amend, make the last commit again with
# another file, so that it is no fast-forward of the one before.
wt_commit() {
  echo "$1" > "$WT/$1"
  git -C "$WT" add "$1"
  git -C "$WT" -c user.name=t -c user.email=t@t commit -q ${2:+"$2"} -m "add $1"
}
# The commit origin's refs/ocnus/wip/feat/abc-122-x is at, or nothing.
wip_at() { git --git-dir="$HOME/Dev/api.origin.git" rev-parse -q --verify refs/ocnus/wip/feat/abc-122-x 2>/dev/null || true; }

BUILD_BLOCK='step: build
status: done
next: review
summary: Built it.'

# A card mac-b approved and never started, which this machine started while
# Linear could not be asked who held it, as LAB-645 was: mac-b's attachment
# is still the approval's, breakdown or quick done with start next, or the
# chain's question to start it, and the start is recorded here. A hand-off
# here holds it in Linear on mac-a, with mac-a's log alone and mac-b in
# taken, since mac-b gave nothing up, and puts mac-a's Machine label on it.
# Before LAB-666, it noted that mac-b held the card and wrote nothing, at
# this hand-off and every one after it.
case_handoff_holds_a_card_it_started_that_another_machine_approved() {
  holder_build_demo
  local held_at out
  for held_at in 'breakdown done start' 'quick done start' 'start needs-human'; do
    rm -f "$TMP/linear/labels-ABC-122.json"
    b_approval | jq -c --arg at "$held_at" '($at | split(" ")) as [$step, $status, $next]
      | .step = $step | .status = $status | .next = $next' > "$TMP/linear/attachment-ABC-122.json"
    out=$(hand "$BUILD_BLOCK" 2>&1) || fail "the hand-off over mac-b's $held_at exited non-zero: $out"
    [ "$out" = "$BUILD_BLOCK" ] || fail "the hand-off over mac-b's $held_at said more than the block: $out"
    [ "$(jq -c '[.machine, .released, .step, .status, .next, .taken, has("from")]' <<< "$(held)")" = \
      '["mac-a",false,"build","done","review",["mac-b"],false]' ] ||
      fail "Linear does not have the card held by mac-a, taken from mac-b, over mac-b's $held_at: $(held)"
    [ "$(jq -r '.log | fromjson | map(.origin) | unique | join(",")' <<< "$(held)")" = mac-a ] ||
      fail "the attachment does not carry mac-a's log alone, over mac-b's $held_at: $(held)"
    [ "$(machine_label ABC-122)" = mac-a ] ||
      fail "did not put mac-a's Machine label on, over mac-b's $held_at: $(label_changes)"
  done
}

# A card mac-b has started stays mac-b's, though this machine has a start
# of it too: a hand-off here writes nothing in Linear, and notes that mac-b
# holds the card.
case_handoff_leaves_a_card_another_machine_started() {
  holder_build_demo
  local out
  b_approval | jq -c '.step = "start" | .next = "refresh"' > "$TMP/linear/attachment-ABC-122.json"
  out=$(hand "$BUILD_BLOCK" 2>"$TMP/err") || fail "the hand-off exited non-zero: $out"
  [ "$out" = "$BUILD_BLOCK" ] || fail "did not print the block alone: $out"
  case $(cat "$TMP/err") in
    *"note      $(held_says ABC-122)"*) ;;
    *) fail "did not note that mac-b holds the card: $(cat "$TMP/err")" ;;
  esac
  [ -z "$(attachments_sent)" ] || fail "wrote the attachment of a card mac-b started: $(attachments_sent)"
  [ "$(jq -c '[.machine, .step]' <<< "$(held)")" = '["mac-b","start"]' ] || fail "changed the attachment mac-b wrote: $(held)"
}

# In the build phase, each hand-off pushes the task's commits that origin
# lacks to refs/ocnus/wip/<branch> on origin, never to the branch itself,
# and names each repo in the attachment, with the commit pushed, as task
# handover does, so that a machine that takes the card makes its task from
# them. The wip ref follows HEAD, though the branch was rebased since, and
# goes once the pr step has pushed the branch, which has every commit then.
# With no name, nothing is pushed.
case_handoff_pushes_the_build_phases_work_to_its_wip_ref() {
  holder_build_demo
  local head out
  wt_commit one
  rm -f "$HOME/.config/ocnus/machine"
  hand "$BUILD_BLOCK" >/dev/null 2>&1 || fail "the hand-off with no name exited non-zero"
  [ -z "$(wip_at)" ] || fail "pushed the wip ref on a machine with no name"
  machine_named mac-a
  out=$(hand "$BUILD_BLOCK" 2>&1) || fail "the hand-off exited non-zero: $out"
  [ "$out" = "$BUILD_BLOCK" ] || fail "said more than the block: $out"
  head=$(git -C "$WT" rev-parse HEAD)
  [ "$(wip_at)" = "$head" ] || fail "origin's wip ref is not at the task's commit: '$(wip_at)', not $head"
  git --git-dir="$HOME/Dev/api.origin.git" rev-parse -q --verify refs/heads/feat/abc-122-x >/dev/null &&
    fail "pushed the card's branch to origin under its own name"
  [ "$(jq -c '.repos' <<< "$(held)")" = "[{\"repo\":\"api\",\"branch\":\"feat/abc-122-x\",\"head\":\"$head\",\"wip\":true}]" ] ||
    fail "the attachment does not name api with the commit pushed: $(held)"
  # Made again, as a rebase does: no fast-forward of what was pushed.
  wt_commit two --amend
  out=$(hand "$BUILD_BLOCK" 2>&1) || fail "the hand-off after the amend exited non-zero: $out"
  head=$(git -C "$WT" rev-parse HEAD)
  [ "$(wip_at)" = "$head" ] || fail "origin's wip ref did not move to the amended commit: '$(wip_at)', not $head: $out"
  # The pr step pushes the branch: origin has it all there, so the wip ref goes.
  git -C "$WT" push -q origin feat/abc-122-x || fail "could not push the branch"
  out=$(hand 'step: pr
status: needs-human
question: Merge them?
options: merged | stop here' 2>&1) || fail "the pr hand-off exited non-zero: $out"
  [ -z "$(wip_at)" ] || fail "left the wip ref on origin once the branch had every commit: $(wip_at)"
  [ "$(jq -c '.repos' <<< "$(held)")" = "[{\"repo\":\"api\",\"branch\":\"feat/abc-122-x\",\"head\":\"$head\",\"wip\":false,\"onOrigin\":true}]" ] ||
    fail "the attachment does not name api on origin's branch: $(held)"
}

# The wip ref is ocnus's own, not a branch the repo's pre-push hook is there
# for, so a hook that fails, as one that runs the tests of a build that is
# part-done, stops neither its push nor its delete: the build hand-off still
# pushes the task's commit there, and once the pr step has pushed the
# branch, the pr hand-off still deletes it.
case_handoff_pushes_and_drops_the_wip_ref_past_a_failing_pre_push_hook() {
  holder_build_demo
  local head out
  failing_pre_push "$HOME/Dev/api"
  wt_commit one
  out=$(hand "$BUILD_BLOCK" 2>&1) || fail "the hand-off exited non-zero: $out"
  head=$(git -C "$WT" rev-parse HEAD)
  [ "$(wip_at)" = "$head" ] || fail "the failing pre-push hook stopped the push to the wip ref: '$(wip_at)', not $head: $out"
  [ "$out" = "$BUILD_BLOCK" ] || fail "said more than the block: $out"
  git -C "$WT" push -q --no-verify origin feat/abc-122-x || fail "could not push the branch"
  out=$(hand 'step: pr
status: needs-human
question: Merge them?
options: merged | stop here' 2>&1) || fail "the pr hand-off exited non-zero: $out"
  [ -z "$(wip_at)" ] || fail "the failing pre-push hook stopped the delete of the wip ref: $(wip_at): $out"
}

# A stand-in for git-lfs, which git runs for `git lfs`: it logs each call
# in $TMP/git-lfs-calls.log, says its version, lists as the commit's files
# in Git LFS what $TMP/lfs-files holds, or none, and at a push logs too the
# commit origin's wip ref of feat/abc-122-x is at then, or none.
stub_git_lfs() {
  { printf '#!/usr/bin/env bash\nT=%q\nO=%q\n' "$TMP" "$HOME/Dev/api.origin.git"; cat <<'STUB'; } | stand_in "$TMP/bin/git-lfs"
printf '%s\n' "$*" >> "$T/git-lfs-calls.log"
case ${1:-} in
  version) echo 'git-lfs/3.4.0 (stand-in)' ;;
  ls-files) cat "$T/lfs-files" 2>/dev/null || true ;;
  push) printf 'wip ref then: %s\n' "$(git --git-dir="$O" rev-parse -q --verify refs/ocnus/wip/feat/abc-122-x || echo none)" >> "$T/git-lfs-calls.log" ;;
esac
STUB
}

# The repo's pre-push hook is how Git LFS uploads the objects of the
# commits pushed, and the wip ref skips it, so ocnus uploads them itself,
# with git lfs push, before it pushes a commit whose tree has files in Git
# LFS: a pickup's checkout of that commit downloads them. A commit with
# none uploads nothing.
case_handoff_uploads_git_lfs_objects_before_the_wip_ref() {
  holder_build_demo
  local head out
  failing_pre_push "$HOME/Dev/api"
  stub_git_lfs
  wt_commit one
  out=$(hand "$BUILD_BLOCK" 2>&1) || fail "the hand-off exited non-zero: $out"
  [ "$(wip_at)" = "$(git -C "$WT" rev-parse HEAD)" ] || fail "did not push the wip ref: $out"
  ! grep -q '^push' "$TMP/git-lfs-calls.log" 2>/dev/null || fail "uploaded to Git LFS for a commit with no files there: $(cat "$TMP/git-lfs-calls.log")"
  echo big.bin > "$TMP/lfs-files"
  wt_commit two
  head=$(git -C "$WT" rev-parse HEAD)
  out=$(hand "$BUILD_BLOCK" 2>&1) || fail "the hand-off with a file in Git LFS exited non-zero: $out"
  [ "$(wip_at)" = "$head" ] || fail "did not push the wip ref to the commit with a file in Git LFS: '$(wip_at)', not $head: $out"
  grep -qx "push origin $head" "$TMP/git-lfs-calls.log" ||
    fail "did not upload the commit's Git LFS objects with git lfs push: $(cat "$TMP/git-lfs-calls.log" 2>&1)"
  grep -qx "wip ref then: $(git -C "$WT" rev-parse HEAD~1)" "$TMP/git-lfs-calls.log" ||
    fail "did not upload the Git LFS objects before it moved the wip ref: $(cat "$TMP/git-lfs-calls.log" 2>&1)"
}

# --- the approval holds the card's sub-issues --------------------------------

# The sub-issues of ABC-122 that the stand-in Linear of holder_demo has:
# ABC-123 and ABC-124, open with no attachment, ABC-125, canceled, and
# ABC-126, which mac-b holds as b_approval has it.
four_slices() {
  sliced_card_answer ABC-122 '{"ABC-123":"Backlog","ABC-124":"Backlog","ABC-125":"Canceled","ABC-126":"Backlog"}' \
    > "$TMP/linear/card.json"
  b_approval > "$TMP/linear/attachment-ABC-126.json"
}
# Have the stand-in Linear answer the approval's move from its $1th call on:
# its question, for ABC-122 in Backlog with the sub-issues $2, a JSON list
# of move_card's, then a change to Todo for each of the $3 cards that move.
#   approval_moves <its first call> <the sub-issues> <how many move>
approval_moves() {
  local n=$1 i=0
  move_answer ABC-122 Backlog '' "$2" > "$TMP/linear/$n.json"
  while [ "$i" -lt "$3" ]; do
    i=$((i + 1))
    moved_answer Todo > "$TMP/linear/$((n + i)).json"
  done
}
# The metadata of the attachment the stand-in Linear keeps for the card $1,
# as JSON, or nothing.
held_of() { cat "$TMP/linear/attachment-$1.json" 2>/dev/null; }
# The flags of ABC-122's approval, as task log shows them under it.
approval_flags() { q "select coalesce(flags, '') from handoffs where card = 'ABC-122' and step = 'breakdown'"; }

# Breakdown's approval on mac-a holds each open sub-issue of ABC-122 for
# mac-a in Linear, at the approval, with no repos and an empty log, before
# any of them moves to Todo, so that none is in Todo with no machine holding
# it. The canceled one is not written, nor is one that another machine holds
# already, which a note names, as the approval's flags do. ABC-122 itself is
# held by mac-a at the approval, as at any hand-off. Before this card, a
# sub-issue had no attachment until it started.
case_handoff_holds_each_open_sub_issue_at_the_approval() {
  holder_demo
  local out card last_write first_change
  four_slices
  # Calls 1 to 8 read the sub-issues and their attachments, and write two,
  # each followed by the question for its Machine label and the change that
  # puts mac-a's on.
  approval_moves 9 "[$(move_card ABC-123 Backlog),$(move_card ABC-124 Backlog),$(move_card ABC-125 Canceled),$(move_card ABC-126 Backlog)]" 4
  out=$(hand "$APPROVE_BLOCK" 2>"$TMP/err") || fail "the approval exited non-zero: $(cat "$TMP/err")"
  [ "$out" = "$APPROVE_BLOCK" ] || fail "did not print the block alone: $out"
  for card in ABC-123 ABC-124; do
    [ "$(jq -c '[.machine, .released, .step, .status, .next, .repos, .log]' <<< "$(held_of "$card")")" = \
      '["mac-a",false,"breakdown","done","start",[],"[]"]' ] ||
      fail "Linear does not have $card held by mac-a at the approval: $(held_of "$card")"
  done
  [ "$(attachments_sent | jq -r '.issueId + " " + .title + " " + .subtitle' | sed -n 1,2p)" = \
    'ABC-123 ocnus: held by mac-a breakdown done, then start
ABC-124 ocnus: held by mac-a breakdown done, then start' ] ||
    fail "did not write each open sub-issue's attachment as held by mac-a at the approval: $(attachments_sent)"
  [ -z "$(held_of ABC-125)" ] || fail "wrote the canceled sub-issue's attachment: $(held_of ABC-125)"
  [ "$(held_of ABC-126)" = "$(b_approval)" ] || fail "changed the attachment mac-b wrote: $(held_of ABC-126)"
  [ "$(attachments_sent | jq -r .issueId | paste -sd ' ' -)" = 'ABC-123 ABC-124 ABC-122' ] ||
    fail "did not write the open sub-issues', then the card's, alone: $(attachments_sent)"
  last_write=$(grep -n attachmentCreate "$TMP/curl-calls.log" | sed -n 2p | cut -d: -f1)
  first_change=$(grep -n issueUpdate "$TMP/curl-calls.log" | grep -F stateId | head -n 1 | cut -d: -f1)
  [ -n "$first_change" ] && [ "${last_write:-999}" -lt "$first_change" ] ||
    fail "did not hold the sub-issues before the move: $(curl_calls)"
  [ "$(changes_sent | grep -c stateId)" = 4 ] || fail "did not move the card and its three open sub-issues: $(changes_sent)"
  [ "$(machine_label ABC-123),$(machine_label ABC-124),$(machine_label ABC-122)" = mac-a,mac-a,mac-a ] ||
    fail "did not put mac-a's Machine label on each sub-issue held and on the card: $(label_changes)"
  [ -z "$(machine_label ABC-125)$(machine_label ABC-126)" ] ||
    fail "put the Machine label on a sub-issue it did not hold: $(label_changes)"
  [ "$(jq -c '[.machine, .released, .step, .status, .next]' <<< "$(held)")" = '["mac-a",false,"breakdown","done","start"]' ] ||
    fail "Linear does not have ABC-122 held by mac-a at the approval: $(held)"
  case $(cat "$TMP/err") in
    *'note      ABC-126 was not held for mac-a in Linear: mac-b holds it there, so its attachment was left as it is'*) ;;
    *) fail "did not note that mac-b holds ABC-126: $(cat "$TMP/err")" ;;
  esac
  [ "$(approval_flags)" = 'ABC-126 was not held for mac-a in Linear: mac-b holds it there, so its attachment was left as it is' ] ||
    fail "the approval's flags do not name the sub-issue mac-b holds: $(approval_flags)"
}

# A quick card's approval, quick done with start next, holds the card for
# mac-a in Linear, as any hand-off does, and asks Linear nothing of
# sub-issues: a quick card has none.
case_handoff_holds_a_quick_card_at_its_approval() {
  holder_demo
  local out
  put 2026-01-01T10:00:00Z quick needs-human
  put 2026-01-01T10:05:00Z quick answered '' 'approve'
  out=$(hand 'step: quick
status: done
next: start
summary: Approved on the quick path.' 2>"$TMP/err") || fail "the approval exited non-zero: $(cat "$TMP/err")"
  [ "$(jq -c '[.machine, .released, .step, .status, .next]' <<< "$(held)")" = '["mac-a",false,"quick","done","start"]' ] ||
    fail "Linear does not have ABC-122 held by mac-a at its approval: $(held)"
  [ "$(attachments_sent | jq -r .issueId | paste -sd ' ' -)" = ABC-122 ] ||
    fail "wrote an attachment but the card's: $(attachments_sent)"
  ! grep -qF 'comments(' "$TMP/curl-calls.log" || fail "asked Linear for the card's sub-issues: $(curl_calls)"
}

# On a machine with no name, or no key, the approval asks Linear only what
# its move asks, and writes no attachment, so the approval's own cases, in
# test/handoff-approval.sh, which count every question, hold as they were.
case_handoff_approval_holds_nothing_without_a_name_or_a_key() {
  holder_demo
  four_slices
  rm -f "$HOME/.config/ocnus/machine"
  approval_moves 1 "[$(move_card ABC-123 Backlog)]" 2
  hand "$APPROVE_BLOCK" >/dev/null 2>"$TMP/err" || fail "the approval with no name exited non-zero: $(cat "$TMP/err")"
  [ "$(curl_count)" = 3 ] || fail "asked Linear more than the move's questions with no name: $(curl_calls)"
  [ -z "$(attachments_sent)" ] || fail "wrote an attachment with no name: $(attachments_sent)"
  ! grep -qF 'comments(' "$TMP/curl-calls.log" || fail "asked Linear for the card's sub-issues with no name: $(curl_calls)"
  machine_named mac-a
  rm -f "$TMP/curl-calls.log"; linear_afresh
  ( unset LINEAR_API_KEY; hand "$APPROVE_BLOCK" >/dev/null 2>&1 ) || fail "the approval with no key exited non-zero"
  [ "$(curl_count)" = 0 ] || fail "asked Linear with no key: $(curl_calls)"
  [ "$(q "select count(*) from handoffs where card = 'ABC-122' and step = 'breakdown'")" = 2 ] ||
    fail "did not record each approval: $(q 'select step, status from handoffs')"
}

# When Linear cannot be asked for the card's sub-issues, the approval is
# recorded and the cards are moved all the same, and a note says that
# ABC-122's sub-issues were not held, as the approval's flags do. When
# Linear refuses one sub-issue's write, the others are written, and the note
# names that one alone. A sub-issue left so starts on any machine, as one
# with no attachment does (test/task-chain.sh).
case_handoff_approval_notes_each_sub_issue_it_could_not_hold() {
  holder_demo
  local subs
  subs="[$(move_card ABC-123 Backlog),$(move_card ABC-124 Backlog)]"
  sliced_card_answer ABC-122 '{"ABC-123":"Backlog","ABC-124":"Backlog"}' > "$TMP/linear/card.json"
  echo '{"errors":[{"message":"Linear is down for maintenance"}]}' > "$TMP/linear/1.json"
  approval_moves 2 "$subs" 3
  hand "$APPROVE_BLOCK" >/dev/null 2>"$TMP/err" || fail "the approval exited non-zero when Linear could not be read: $(cat "$TMP/err")"
  case $(cat "$TMP/err") in
    *"note      ABC-122's sub-issues, if it has any, were not held for mac-a in Linear: Linear could not be asked for them: Linear answered with an error: Linear is down for maintenance"*) ;;
    *) fail "did not note that ABC-122's sub-issues were not held: $(cat "$TMP/err")" ;;
  esac
  [ "$(approval_flags)" = "ABC-122's sub-issues, if it has any, were not held for mac-a in Linear: Linear could not be asked for them: Linear answered with an error: Linear is down for maintenance" ] ||
    fail "the approval's flags do not say the sub-issues were not held: $(approval_flags)"
  [ "$(changes_sent | grep -c stateId)" = 3 ] || fail "did not move the card and its sub-issues: $(changes_sent)"
  [ -z "$(held_of ABC-123)$(held_of ABC-124)" ] || fail "held a sub-issue it could not read: $(attachments_sent)"
  # Again, with the write of ABC-123 refused.
  q "delete from handoffs where card = 'ABC-122'"
  rm -f "$TMP/linear/"[0-9]*.json "$TMP/curl-calls.log"; linear_afresh
  echo '{"errors":[{"message":"Linear refused the write"}]}' > "$TMP/linear/3.json"
  # ABC-124's write is followed by the question for its Machine label and
  # the change that puts mac-a's on.
  approval_moves 7 "$subs" 3
  hand "$APPROVE_BLOCK" >/dev/null 2>"$TMP/err" || fail "the approval exited non-zero when a write was refused: $(cat "$TMP/err")"
  case $(cat "$TMP/err") in
    *'note      ABC-123 was not held for mac-a in Linear: its attachment could not be written: Linear answered with an error: Linear refused the write'*) ;;
    *) fail "did not note that ABC-123 was not held: $(cat "$TMP/err")" ;;
  esac
  [ "$(approval_flags)" = 'ABC-123 was not held for mac-a in Linear: its attachment could not be written: Linear answered with an error: Linear refused the write' ] ||
    fail "the approval's flags do not name ABC-123 alone: $(approval_flags)"
  [ -z "$(held_of ABC-123)" ] || fail "the stand-in kept a write it refused: $(held_of ABC-123)"
  [ "$(jq -c '[.machine, .step, .next]' <<< "$(held_of ABC-124)")" = '["mac-a","breakdown","start"]' ] ||
    fail "did not hold ABC-124 once ABC-123's write was refused: $(held_of ABC-124)"
  [ "$(changes_sent | grep -c stateId)" = 3 ] || fail "did not move the card and its sub-issues: $(changes_sent)"
  "$E" task log demo ABC-122 > "$TMP/log" 2>&1 || fail "task log exited non-zero: $(cat "$TMP/log")"
  grep -qF 'ABC-123 was not held for mac-a in Linear' "$TMP/log" || fail "task log does not show ABC-123 was not held: $(cat "$TMP/log")"
}

# --- the Machine label ------------------------------------------------------

# A hand-off on mac-a puts mac-a's label of the Machine group on the card,
# and takes mac-b's off, in one change that sends nothing of the card's
# other labels, and says nothing but the block. A second hand-off finds the
# label there, and changes nothing. Before this card, ocnus changed no label
# at a hand-off.
case_handoff_puts_this_machines_label_on_the_card() {
  holder_demo
  local out
  card_labels ABC-122 '[{"id":"type-fix","name":"fix","parent":{"name":"Type"}},{"id":"machine-mac-b","name":"mac-b","parent":{"name":"Machine"}}]'
  out=$(hand "$DONE_BLOCK" 2>&1) || fail "the hand-off exited non-zero: $out"
  [ "$out" = "$DONE_BLOCK" ] || fail "said more than the block: $out"
  [ "$(label_changes)" = '{"id":"uuid-ABC-122","input":{"addedLabelIds":["machine-mac-a"],"removedLabelIds":["machine-mac-b"]}}' ] ||
    fail "did not put mac-a's label on and take mac-b's off, alone, in one change: $(label_changes)"
  [ "$(machine_label ABC-122)" = mac-a ] || fail "the card's Machine label is not mac-a's alone: $(machine_label ABC-122)"
  [ "$(jq -r '[.[].name] | join(",")' "$TMP/linear/labels-ABC-122.json")" = fix,mac-a ] ||
    fail "the card's other labels did not stay: $(cat "$TMP/linear/labels-ABC-122.json")"
  out=$(hand "$PLAN_BLOCK" 2>&1) || fail "the second hand-off exited non-zero: $out"
  [ "$out" = "$PLAN_BLOCK" ] || fail "the second hand-off said more than the block: $out"
  [ "$(grep -c 'mine: issueLabels(' "$TMP/curl-calls.log")" = 2 ] || fail "did not ask for the label at each hand-off: $(curl_calls)"
  [ "$(label_changes | grep -c '')" = 1 ] || fail "changed the label of a card that had it: $(label_changes)"
}

# A card closed during its write-up, as done or canceled, ends its run, so
# the hand-off that records the end takes its Machine label off, and sends
# nothing of its other labels.
case_handoff_takes_the_label_off_a_closed_card() {
  holder_demo
  stub_core
  local closed out
  for closed in done canceled; do
    q "delete from handoffs"
    rm -f "$TMP/linear/attachment-ABC-122.json" "$TMP/curl-calls.log"
    card_labels ABC-122 '[{"id":"type-fix","name":"fix","parent":{"name":"Type"}}]'
    hand "$DONE_BLOCK" >/dev/null 2>&1 || fail "the hand-off before the $closed end exited non-zero"
    [ "$(machine_label ABC-122)" = mac-a ] || fail "did not put mac-a's label on before the $closed end: $(label_changes)"
    out=$(hand "$(printf 'step: plan\nstatus: done\nnext: merged\nsummary: The human closed it.\nclosed: %s' "$closed")" 2>&1) ||
      fail "the $closed end exited non-zero: $out"
    [ -z "$(machine_label ABC-122)" ] || fail "did not take the label off at the $closed end: $(label_changes)"
    [ "$(label_changes | tail -n 1)" = '{"id":"uuid-ABC-122","input":{"removedLabelIds":["machine-mac-a"]}}' ] ||
      fail "did not take mac-a's label off alone at the $closed end: $(label_changes)"
  done
}

# When Linear has no Machine group, or the group has no label named as this
# machine, the hand-off is recorded and its block printed as usual, the card
# is not changed, and a note says which is missing and how to make it.
case_handoff_notes_a_missing_machine_group_or_label() {
  holder_demo
  local out err
  card_labels ABC-122 '[{"id":"type-fix","name":"fix","parent":{"name":"Type"}}]'
  machine_group
  out=$(hand "$DONE_BLOCK" 2>"$TMP/err") || fail "the hand-off with no group exited non-zero: $(cat "$TMP/err")"
  [ "$out" = "$DONE_BLOCK" ] || fail "did not print the block with no group: $out"
  err=$(cat "$TMP/err")
  case $err in
    *"note      Linear has no label group called Machine in team ABC or the workspace, so ABC-122 carries no Machine label. ocnus makes no label and no group: make a label group called Machine in Linear, with a label in it named mac-a, as this machine names itself in ocnus."*) ;;
    *) fail "did not note the missing group: $err" ;;
  esac
  machine_group mac-b
  out=$(hand "$PLAN_BLOCK" 2>"$TMP/err") || fail "the hand-off with no label exited non-zero: $(cat "$TMP/err")"
  [ "$out" = "$PLAN_BLOCK" ] || fail "did not print the block with no label: $out"
  err=$(cat "$TMP/err")
  case $err in
    *"note      Linear's Machine label group has no label named mac-a, as this machine names itself in ocnus, in team ABC or the workspace, so ABC-122 carries no Machine label. ocnus makes no label: add a label named mac-a to the Machine group in Linear."*) ;;
    *) fail "did not note the missing label: $err" ;;
  esac
  [ -z "$(changes_sent)" ] || fail "changed the card: $(changes_sent)"
  ! grep -qF 'issueLabelCreate' "$TMP/curl-calls.log" || fail "made a label: $(curl_calls)"
  [ "$(jq -c '[.[].name]' "$TMP/linear/labels-ABC-122.json")" = '["fix"]' ] ||
    fail "the card's labels changed: $(cat "$TMP/linear/labels-ABC-122.json")"
  [ "$(q "select count(*) from handoffs where card = 'ABC-122'")" = 2 ] ||
    fail "did not record each hand-off: $(q "select step, status from handoffs where card = 'ABC-122'")"
}
