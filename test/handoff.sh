# Tests for hand-offs: `task handoff`, `task log` and the store behind them.
# They run against the real sqlite3. Sourced by test/run.sh.

STORE() { printf '%s\n' "${OCNUS_HOME:-$HOME/.config/ocnus}/ocnus.db"; }
# Run one query against the store and print its answer.
q() { sqlite3 "$(STORE)" "$1" 2>/dev/null; }
rows() { q 'select count(*) from handoffs' || true; }

demo() { "$E" space new demo >/dev/null; }
# Hand the block in $1 off for ABC-122 in demo.
hand() { printf '%s\n' "$1" | "$E" task handoff demo ABC-122; }

DONE_BLOCK='step: define
status: done
next: plan
summary: Set the type to fix.
flags: Not reproduced.'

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

# The block in $1 must be refused with a message holding $2, and leave no row.
refused() {
  local out
  if out=$(hand "$1" 2>&1); then fail "accepted a block it should refuse: $1"; fi
  case $out in *"$2"*) ;; *) fail "the refusal does not mention '$2': $out" ;; esac
  [ "$(rows)" = 0 ] || [ -z "$(rows)" ] || fail "recorded a refused hand-off: $1"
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

# A machine that is set up, as in the tests of the task-* areas: skills
# linked, an agent on PATH, and herdr-core running.
started_demo() {
  "$E" install >/dev/null
  demo
  stub claude
  stub_core
  : > "$TMP/herdr-calls.log"
}

case_task_new_records_the_start() {
  started_demo
  "$E" task new demo abc-122 >/dev/null || fail "task new exited non-zero"
  [ "$(q "select card || '|' || step || '|' || status || '|' || next from handoffs")" = 'ABC-122|new|done|define' ] ||
    fail "no starting row: $(q 'select * from handoffs')"
}

# The calls that started ocnus's watch on the merges, from every `hc run`
# made, a line each.
merges_runs() { grep -F '"ocnus-merges"' "$TMP/hc-runs.jsonl" 2>/dev/null || true; }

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
  "$E" install >/dev/null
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
  "$E" space new other >/dev/null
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
    printf '%s\n' "$out" | grep -qxF -- "$want" ||
      printf '%s\n' "$out" | grep -qF -- "  $want" ||
      fail "the log has no line '$want': $out"
  done
  printf '%s\n' "$out" | grep -Eq 'plan +needs-human( |$)' || fail "the row with no next is printed wrongly: $out"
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
    printf '%s\n' "$out" | grep -qF -- "$want" || fail "the log has no line '$want': $out"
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

# research is a research card's one step, and its done hand-off ends the
# card, so it names merged next: any other step is refused, saying so.
case_handoff_refuses_research_done_but_for_merged() {
  demo
  local next
  for next in define plan breakdown start refresh build review pr research; do
    refused "step: research
status: done
next: $next
summary: Answered the question." "'next: merged'"
  done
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

# --- the card moves to done on its merge ------------------------------------

MERGE_BLOCK='step: pr
status: done
next: merged
summary: https://github.com/acme/shop/pull/7 has merged into main.'

# Recording the merge moves the card to its team's first completed status.
# It is recorded with no answer from the human before it, as a watch on the
# pull requests would record it. The block is printed as it is, on stdout,
# and what happened to the card goes to stderr.
case_handoff_moves_the_card_to_done_on_the_merge() {
  demo
  linear_for_moves "$(move_answer ABC-122 'In Review')" "$(moved_answer Done)"
  out=$(hand "$MERGE_BLOCK" 2>"$TMP/err") || fail "task handoff exited non-zero: $(cat "$TMP/err")"
  [ "$out" = "$MERGE_BLOCK" ] || fail "did not print the block back as it is: $out"
  [ "$(rows)" = 1 ] || fail "expected one row, got $(rows)"
  [ "$(curl_count)" = 2 ] || fail "asked Linear $(curl_count) times, not 2: $(curl_calls)"
  case $(changes_sent) in
    *'"id":"id-ABC-122"'*'"stateId":"s-done"'*) ;;
    *) fail "did not move the card to Done: $(changes_sent)" ;;
  esac
  grep -qxF 'ABC-122 moved to Done in Linear (it was In Review)' "$TMP/err" || fail "did not say the card moved: $(cat "$TMP/err")"
}

# A card that is closed is never moved: not to Done, and never back.
case_handoff_moves_no_closed_card_on_the_merge() {
  demo
  linear_for_moves "$(move_answer ABC-122 Canceled)"
  out=$(hand "$MERGE_BLOCK" 2>"$TMP/err") || fail "task handoff exited non-zero: $(cat "$TMP/err")"
  [ "$out" = "$MERGE_BLOCK" ] || fail "did not print the block back as it is: $out"
  [ "$(curl_count)" = 1 ] || fail "asked Linear $(curl_count) times, not 1: $(curl_calls)"
  [ -z "$(changes_sent)" ] || fail "asked Linear to change the card: $(changes_sent)"
  grep -qF 'ABC-122 stays in Canceled, which is closed' "$TMP/err" || fail "did not say why the card stays: $(cat "$TMP/err")"
}

# A research card's end, once the human has closed it, as sdlc-research
# records it.
RESEARCH_END='step: research
status: done
next: merged
summary: The export job writes the CSV, from the orders on screen.'

# Recording a research card's end moves it to Done, as a merge does, and
# starts task close for its session, detached in herdr-core, so that its
# agent ends once its turn does and its tab closes, with nothing for the
# human to run. The block is printed as it is, on stdout, and what happened
# to the card goes to stderr. Nothing more is recorded for the card after.
case_handoff_closes_a_research_card() {
  demo; stub_core
  local run want
  linear_for_moves "$(move_answer ABC-122 'In Progress')" "$(moved_answer Done)"
  out=$(hand "$RESEARCH_END" 2>"$TMP/err") || fail "task handoff exited non-zero: $(cat "$TMP/err")"
  [ "$out" = "$RESEARCH_END" ] || fail "did not print the block back as it is: $out"
  case $(changes_sent) in
    *'"id":"id-ABC-122"'*'"stateId":"s-done"'*) ;;
    *) fail "did not move the card to Done: $(changes_sent)" ;;
  esac
  grep -qxF 'ABC-122 moved to Done in Linear (it was In Progress)' "$TMP/err" || fail "did not say the card moved: $(cat "$TMP/err")"
  run=$(grep -F '"ocnus-close-abc-122"' "$TMP/hc-runs.jsonl" 2>/dev/null)
  [ -n "$run" ] || { fail "did not start task close for ABC-122: $(cat "$TMP/hc-runs.jsonl" 2>&1)"; return; }
  want=$(jq -cn --arg e "$REPO/cli/ocnus" '[$e, "task", "close", "demo", "ABC-122"]')
  [ "$(jq -c '.[(index("--") + 1):]' <<< "$run")" = "$want" ] || fail "did not start task close demo ABC-122: $run"
  jq -e --arg dir "$P/demo" '.[:index("--")] as $o
    | ($o | index("--bg")) and ($o | index("--no-parent")) and ($o | index("--rm"))
      and $o[($o | index("--cwd")) + 1] == $dir and ($o | index("--label") | not) and ($o | index("--keep") | not)' \
    <<< "$run" >/dev/null || fail "task close was not started detached, in the space's folder, with no labels: $run"
  grep -qF "research  ABC-122's research session is put away once its agent's turn ends" "$TMP/err" ||
    fail "did not say the research session is put away: $(cat "$TMP/err")"
  out=$(hand "$RESEARCH_END" 2>&1) && fail "recorded the end twice: $out"
  case $out in *'ABC-122 is closed already'*) ;; *) fail "did not say the card is closed already: $out" ;; esac
  [ "$(rows)" = 1 ] || fail "expected one row, got $(rows)"
}

# The end of a card the human has closed as done during its write-up, as
# sdlc-define, sdlc-plan and sdlc-breakdown record it: done with merged
# next, from the step $1 they were at.
closed_end() {
  printf 'step: %s\nstatus: done\nnext: merged\nsummary: The human closed the card: other cards built what it asks.\n' "$1"
}

# Recording the end of a card the human has closed as done at define, plan
# or breakdown moves it to Done, as a research card's end does, and says so
# on stderr, with the block printed as it is on stdout. It starts task close
# for the card's write-up session, detached in herdr-core, named
# ocnus-close-<the card in lower case>, in the space's folder, with no
# labels and with --write-up, so that its agent ends once its turn does and
# its tab closes, with nothing for the human to run. task log then shows the
# end as closed, not merged: on its row, as where the card stands, and as
# its word, Closed. The card stands on no step, is not running and is in no
# count of the Step counts. Nothing more is recorded for it after, whatever
# the step, and the refusal says the card is closed. Before this change such
# an end said merged, and nothing put its session away.
case_handoff_closes_a_written_up_card() {
  demo; stub_core
  local step card low run want n=0 answers=()
  for step in define plan breakdown; do
    n=$((n + 1))
    answers+=("$(move_answer "ABC-12$n" Backlog)" "$(moved_answer Done)")
  done
  linear_for_moves "${answers[@]}"
  n=0
  for step in define plan breakdown; do
    n=$((n + 1)) card=ABC-12$n low=abc-12$n
    : > "$TMP/err"
    out=$(closed_end "$step" | "$E" task handoff demo "$card" 2>"$TMP/err") ||
      { fail "task handoff exited non-zero at $step: $(cat "$TMP/err")"; continue; }
    [ "$out" = "$(closed_end "$step")" ] || fail "did not print the block back as it is at $step: $out"
    changes_sent | grep -F "\"id\":\"id-$card\"" | grep -qF '"stateId":"s-done"' ||
      fail "did not move $card to Done at $step: $(changes_sent)"
    grep -qxF "$card moved to Done in Linear (it was Backlog)" "$TMP/err" ||
      fail "did not say $card moved at $step: $(cat "$TMP/err")"
    run=$(grep -F "\"ocnus-close-$low\"" "$TMP/hc-runs.jsonl" 2>/dev/null)
    [ -n "$run" ] || { fail "did not start task close for $card at $step: $(cat "$TMP/hc-runs.jsonl" 2>&1)"; continue; }
    want=$(jq -cn --arg e "$REPO/cli/ocnus" --arg c "$card" '[$e, "task", "close", "demo", $c, "--write-up"]')
    [ "$(jq -c '.[(index("--") + 1):]' <<< "$run")" = "$want" ] ||
      fail "did not start task close demo $card --write-up at $step: $run"
    jq -e --arg dir "$P/demo" '.[:index("--")] as $o
      | ($o | index("--bg")) and ($o | index("--no-parent")) and ($o | index("--rm"))
        and $o[($o | index("--cwd")) + 1] == $dir and ($o | index("--label") | not) and ($o | index("--keep") | not)' \
      <<< "$run" >/dev/null || fail "task close was not started detached, in the space's folder, with no labels: $run"
    grep -qF "write-up  $card's write-up session is put away once its agent's turn ends" "$TMP/err" ||
      fail "did not say $card's write-up session is put away at $step: $(cat "$TMP/err")"
    out=$("$E" task log demo "$card" --json) || { fail "task log --json exited non-zero at $step"; continue; }
    j_holds '.state == "closed" and .word == "Closed" and .stand == null and .mark == null and .terminal == null' \
      "$card is not shown as closed at $step" '{state, word, stand, mark, terminal}'
    out=$("$E" task log demo "$card") || fail "task log exited non-zero at $step"
    log_has "^[0-9T:Z-]+  $step +done, then closed"
    case $out in *merged*) fail "the log says merged for $card, closed at $step: $out" ;; esac
  done
  out=$("$E" task log demo --json) || fail "task log --json with no card exited non-zero"
  j_holds '([.cards[] | [.card, .state, .stand, .running, .word]] | sort)
      == [["ABC-121", "closed", null, false, null], ["ABC-122", "closed", null, false, null], ["ABC-123", "closed", null, false, null]]' \
    "the list's JSON does not show the cards as closed and not running" '[.cards[] | {card, state, stand, running, word}]'
  j_holds '[.counts[].count] | add == 0' "a closed card is counted at a step" .counts
  # Nothing more is recorded, whatever the block, and the refusal says
  # closed.
  for step in plan define; do
    out=$(closed_end "$step" | "$E" task handoff demo ABC-122 2>&1) && fail "recorded the end twice, as $step: $out"
    case $out in *'ABC-122 is closed already'*) ;; *) fail "did not say the card is closed already, as $step: $out" ;; esac
    case $out in *merge*) fail "said the card merged, as $step: $out" ;; esac
  done
  out=$(printf 'step: plan\nstatus: done\nnext: breakdown\nsummary: Planned.\n' | "$E" task handoff demo ABC-122 2>&1) &&
    fail "recorded a plan block after the end: $out"
  case $out in *'ABC-122 is closed already'*) ;; *) fail "did not say the card is closed already, after a plan block: $out" ;; esac
  [ "$(rows)" = 3 ] || fail "expected three rows, got $(rows)"
}

# Each card a closed end could not move is kept in its row's flags, after
# any the agent gave, so task log shows it under the row once the tab that
# said so has gone, as the approval's are; the end is recorded all the same,
# the command exits zero, and the session is still put away. The same holds
# for a research card's end. Before this change, such an end kept nothing.
case_handoff_keeps_why_a_closed_card_was_not_moved() {
  demo; stub_core
  local no='was not moved in Linear: Linear answered with an error: Invalid scope: `write` required' block kept
  linear_for_moves "$(move_answer ABC-122 Backlog)" "$NO_WRITE" "$(move_answer ABC-123 'In Progress')" "$NO_WRITE"
  linear_status_at 2 400; linear_status_at 4 400
  block="$(closed_end plan)
flags: LAB-280 built what it asks."
  out=$(hand "$block" 2>"$TMP/err") || fail "task handoff exited non-zero: $(cat "$TMP/err")"
  [ "$out" = "$block" ] || fail "did not print the block back as it is: $out"
  grep -qxF "ABC-122 $no" "$TMP/err" || fail "did not say why the card was not moved: $(cat "$TMP/err")"
  grep -qF "write-up  ABC-122's write-up session is put away once its agent's turn ends" "$TMP/err" ||
    fail "did not put the session away for a card it could not move: $(cat "$TMP/err")"
  kept="LAB-280 built what it asks.; ABC-122 $no"
  [ "$(q "select flags from handoffs where card = 'ABC-122'")" = "$kept" ] ||
    fail "did not keep the card not moved: $(q "select flags from handoffs where card = 'ABC-122'")"
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero: $out"
  printf '%s\n' "$out" | sed -n 2p | grep -Eq '^[0-9T:Z-]+  plan +done, then closed$' || fail "the log does not show the end as closed: $out"
  [ "$(printf '%s\n' "$out" | sed -n 4p)" = "    flags: $kept" ] ||
    fail "the log does not show the card not moved under the end: $out"
  # A research card's end.
  out=$(printf '%s\n' "$RESEARCH_END" | "$E" task handoff demo ABC-123 2>"$TMP/err") ||
    fail "task handoff exited non-zero for a research end: $(cat "$TMP/err")"
  [ "$out" = "$RESEARCH_END" ] || fail "did not print the research end back as it is: $out"
  grep -qxF "ABC-123 $no" "$TMP/err" || fail "did not say why the research card was not moved: $(cat "$TMP/err")"
  [ "$(q "select flags from handoffs where card = 'ABC-123'")" = "ABC-123 $no" ] ||
    fail "did not keep the research card not moved: $(q "select flags from handoffs where card = 'ABC-123'")"
  out=$("$E" task log demo ABC-123) || fail "task log exited non-zero for the research card: $out"
  printf '%s\n' "$out" | grep -qxF "    flags: ABC-123 $no" || fail "the log does not show the research card not moved: $out"
  [ "$(rows)" = 2 ] || fail "expected two rows, got $(rows)"
}

# The end of a card the human has told the agent to cancel, as sdlc-define,
# sdlc-plan, sdlc-breakdown and sdlc-research record it: done with merged
# next, from the step $1 they were at, and closed: canceled, in the order
# task handoff prints a block back.
canceled_end() {
  printf 'step: %s\nstatus: done\nnext: merged\nsummary: The human canceled the card: it is not wanted any more.\nclosed: canceled\n' "$1"
}

# Recording the end of a card the human has told the agent to cancel, at
# define, plan, breakdown or research, moves it to its team's first status
# of type canceled, Canceled, from whatever status it is in, and never to
# Done, and says so on stderr, with the block printed as it is on stdout. It
# puts the session away as for a card closed as done: task close
# --write-up after a write-up step, and task close alone after research,
# detached in herdr-core. task log shows the end as closed, with closed:
# canceled under its row, and --json gives the step's closed and the word
# Closed. closed: done moves the card to Done, as no closed line does. The
# line is refused anywhere else, with nothing recorded: on pr's merge,
# without next: merged, on any other step or status, and with a value other
# than done or canceled. Before this change no block could cancel a card,
# and closed: was refused as a line a block does not have.
case_handoff_cancels_a_written_up_card() {
  demo; stub_core
  local i step card low run want pin session block
  local steps=(define plan breakdown research) cards=(ABC-121 ABC-122 ABC-123 ABC-124)
  local was=(Backlog 'In Progress' Todo 'In Progress')
  for block in "$(canceled_end pr)" \
      "$(printf 'step: plan\nstatus: done\nnext: breakdown\nsummary: Planned.\nclosed: canceled')" \
      "$(printf 'step: build\nstatus: done\nnext: review\nsummary: Built.\nclosed: canceled')" \
      "$(printf 'step: quick\nstatus: done\nnext: define\nsummary: The full write-up.\nclosed: done')" \
      "$(printf 'step: plan\nstatus: needs-human\nquestion: Cancel it?\noptions: cancel it | keep it\nclosed: canceled')" \
      "$(printf 'step: research\nstatus: failed\nreason: Stopped.\nclosed: canceled')"; do
    refused "$block" "'closed:' goes only on"
  done
  refused "$(canceled_end plan | sed 's/^closed: canceled$/closed: abandoned/')" "'closed:' can only be 'done' or 'canceled'"
  refused "$(canceled_end plan | sed 's/^closed: canceled$/closed: Canceled/')" "'closed:' can only be 'done' or 'canceled'"
  linear_for_moves "$(move_answer ABC-121 Backlog)" "$(moved_answer Canceled)" \
    "$(move_answer ABC-122 'In Progress')" "$(moved_answer Canceled)" \
    "$(move_answer ABC-123 Todo)" "$(moved_answer Canceled)" \
    "$(move_answer ABC-124 'In Progress')" "$(moved_answer Canceled)" \
    "$(move_answer ABC-125 Backlog)" "$(moved_answer Done)"
  for i in 0 1 2 3; do
    step=${steps[$i]} card=${cards[$i]}
    low=$(printf '%s' "$card" | tr '[:upper:]' '[:lower:]')
    pin=--write-up session=write-up
    [ "$step" != research ] || pin='' session=research
    : > "$TMP/err"
    out=$(canceled_end "$step" | "$E" task handoff demo "$card" 2>"$TMP/err") ||
      { fail "task handoff exited non-zero at $step: $(cat "$TMP/err")"; continue; }
    [ "$out" = "$(canceled_end "$step")" ] || fail "did not print the block back as it is at $step: $out"
    changes_sent | grep -F "\"id\":\"id-$card\"" | grep -qF '"stateId":"s-canceled"' ||
      fail "did not move $card to Canceled at $step: $(changes_sent)"
    grep -qxF "$card moved to Canceled in Linear (it was ${was[$i]})" "$TMP/err" ||
      fail "did not say $card moved to Canceled at $step: $(cat "$TMP/err")"
    [ "$(q "select closed from handoffs where card = '$card'")" = canceled ] ||
      fail "did not keep the closed line at $step: $(q "select * from handoffs where card = '$card'")"
    run=$(grep -F "\"ocnus-close-$low\"" "$TMP/hc-runs.jsonl" 2>/dev/null)
    [ -n "$run" ] || { fail "did not start task close for $card at $step: $(cat "$TMP/hc-runs.jsonl" 2>&1)"; continue; }
    want=$(jq -cn --arg e "$REPO/cli/ocnus" --arg c "$card" --arg pin "$pin" \
      '[$e, "task", "close", "demo", $c] + (if $pin == "" then [] else [$pin] end)')
    [ "$(jq -c '.[(index("--") + 1):]' <<< "$run")" = "$want" ] ||
      fail "did not start task close demo $card $pin at $step: $run"
    grep -qF "$session  $card's $session session is put away once its agent's turn ends" "$TMP/err" ||
      fail "did not say $card's $session session is put away at $step: $(cat "$TMP/err")"
    out=$("$E" task log demo "$card" --json) || { fail "task log --json exited non-zero at $step"; continue; }
    j_holds '.state == "closed" and .word == "Closed" and .stand == null
        and .steps[-1].closed == "canceled" and ([.steps[] | has("closed")] | all)' \
      "$card is not shown as closed, and canceled, at $step" '{state, word, stand, steps: [.steps[] | .closed]}'
    out=$("$E" task log demo "$card") || { fail "task log exited non-zero at $step"; continue; }
    log_has "^[0-9T:Z-]+  $step +done, then closed"
    printf '%s\n' "$out" | grep -qxF '    closed: canceled' ||
      fail "the log does not show closed: canceled under the end at $step: $out"
    case $out in *merged*) fail "the log says merged for $card, canceled at $step: $out" ;; esac
  done
  ! changes_sent | grep -qF '"stateId":"s-done"' || fail "moved a canceled card to Done: $(changes_sent)"
  # closed: done is the end slice 3 records without the line.
  block="$(closed_end plan)
closed: done"
  out=$(printf '%s\n' "$block" | "$E" task handoff demo ABC-125 2>"$TMP/err") ||
    fail "task handoff exited non-zero for closed: done: $(cat "$TMP/err")"
  [ "$out" = "$block" ] || fail "did not print the closed: done block back as it is: $out"
  changes_sent | grep -F '"id":"id-ABC-125"' | grep -qF '"stateId":"s-done"' ||
    fail "closed: done did not move ABC-125 to Done: $(changes_sent)"
  [ "$(q "select closed from handoffs where card = 'ABC-125'")" = done ] ||
    fail "did not keep closed: done: $(q "select * from handoffs where card = 'ABC-125'")"
  [ "$(rows)" = 5 ] || fail "expected five rows, got $(rows)"
}

# A cancel ocnus cannot make is recorded all the same, and the card is never
# moved to Done in its place. With a key that cannot write, the end's row
# keeps why in its flags, after any the agent gave, task log shows it under
# the row, with closed: canceled after it, the command exits zero and the
# session is still put away. A research card whose team has no status of
# type canceled is not moved either, and its row says so. Linear is never
# asked to move either card anywhere else.
case_handoff_keeps_why_a_canceled_card_was_not_moved() {
  demo; stub_core
  local no='was not moved in Linear: Linear answered with an error: Invalid scope: `write` required' block kept
  local none='was not moved in Linear: team ABC has no canceled status in Linear'
  linear_for_moves "$(move_answer ABC-122 Backlog)" "$NO_WRITE" "$(move_answer ABC-123 Waiting "$OTHER_STATUSES")"
  linear_status_at 2 400
  block='step: plan
status: done
next: merged
summary: The human canceled the card.
flags: LAB-280 does it another way.
closed: canceled'
  out=$(hand "$block" 2>"$TMP/err") || fail "task handoff exited non-zero: $(cat "$TMP/err")"
  [ "$out" = "$block" ] || fail "did not print the block back as it is: $out"
  grep -qxF "ABC-122 $no" "$TMP/err" || fail "did not say why the card was not moved: $(cat "$TMP/err")"
  grep -qF "write-up  ABC-122's write-up session is put away once its agent's turn ends" "$TMP/err" ||
    fail "did not put the session away for a card it could not cancel: $(cat "$TMP/err")"
  kept="LAB-280 does it another way.; ABC-122 $no"
  [ "$(q "select flags || '|' || closed from handoffs where card = 'ABC-122'")" = "$kept|canceled" ] ||
    fail "did not keep the card not moved, and the closed line: $(q "select * from handoffs where card = 'ABC-122'")"
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero: $out"
  printf '%s\n' "$out" | sed -n 2p | grep -Eq '^[0-9T:Z-]+  plan +done, then closed$' || fail "the log does not show the end as closed: $out"
  [ "$(printf '%s\n' "$out" | sed -n 4,5p)" = "    flags: $kept
    closed: canceled" ] || fail "the log does not show the card not moved, then closed: canceled, under the end: $out"
  # A research card's cancel, in a team with no canceled status.
  out=$(canceled_end research | "$E" task handoff demo ABC-123 2>"$TMP/err") ||
    fail "task handoff exited non-zero for a research cancel: $(cat "$TMP/err")"
  [ "$out" = "$(canceled_end research)" ] || fail "did not print the research cancel back as it is: $out"
  grep -qxF "ABC-123 $none" "$TMP/err" || fail "did not say why the research card was not moved: $(cat "$TMP/err")"
  [ "$(q "select flags from handoffs where card = 'ABC-123'")" = "ABC-123 $none" ] ||
    fail "did not keep the research card not moved: $(q "select flags from handoffs where card = 'ABC-123'")"
  [ "$(curl_count)" = 3 ] || fail "asked Linear $(curl_count) times, not 3: $(curl_calls)"
  [ "$(changes_sent | grep -c '' || true)" = 1 ] && changes_sent | grep -qF '"stateId":"s-canceled"' ||
    fail "asked Linear for a change other than ABC-122's cancel: $(changes_sent)"
  [ "$(rows)" = 2 ] || fail "expected two rows, got $(rows)"
}

# Of the pull request's hand-offs, only the merge moves the card. A pull
# request closed without merging hands off failed, or asks the human, and
# Linear is asked nothing; so does a review or a define that is done. (The
# approval moves the card too: see below.)
case_handoff_moves_the_card_only_on_the_merge() {
  demo
  linear_for_moves "$(move_answer ABC-122 'In Review')" "$(moved_answer Done)"
  local block
  for block in 'step: pr
status: failed
reason: https://github.com/acme/shop/pull/7 was closed without merging.' 'step: pr
status: needs-human
question: https://github.com/acme/shop/pull/7 was closed without merging. Reopen it, or stop here?
options: stop here | reopen it' 'step: pr
status: answered
answer: stop here' 'step: review
status: done
next: pr
summary: Every Done when item is met.' "$DONE_BLOCK"; do
    hand "$block" >/dev/null 2>"$TMP/err" || fail "task handoff refused the block: $block: $(cat "$TMP/err")"
    [ ! -s "$TMP/err" ] || fail "said something on stderr for: $block: $(cat "$TMP/err")"
  done
  [ "$(rows)" = 5 ] || fail "expected five rows, got $(rows)"
  [ "$(curl_count)" = 0 ] || fail "asked Linear: $(curl_calls)"
}

# A card that cannot be moved never costs the hand-off: it is recorded and
# printed, the command exits zero, and stderr says why the card was not moved.
case_handoff_records_the_merge_when_linear_refuses_the_move() {
  demo
  linear_for_moves "$(move_answer ABC-122 'In Review')" "$NO_WRITE"
  linear_status_at 2 400
  out=$(hand "$MERGE_BLOCK" 2>"$TMP/err") || fail "task handoff exited non-zero: $(cat "$TMP/err")"
  [ "$out" = "$MERGE_BLOCK" ] || fail "did not print the block back as it is: $out"
  [ "$(rows)" = 1 ] || fail "expected one row, got $(rows)"
  grep -qxF 'ABC-122 was not moved in Linear: Linear answered with an error: Invalid scope: `write` required' "$TMP/err" ||
    fail "did not say why the card was not moved: $(cat "$TMP/err")"
}

# With no key saved there is no Linear to ask, which is a note too.
case_handoff_records_the_merge_with_no_key_saved() {
  demo
  stub_linear
  out=$(hand "$MERGE_BLOCK" 2>"$TMP/err") || fail "task handoff exited non-zero: $(cat "$TMP/err")"
  [ "$out" = "$MERGE_BLOCK" ] || fail "did not print the block back as it is: $out"
  [ "$(rows)" = 1 ] || fail "expected one row, got $(rows)"
  [ "$(curl_count)" = 0 ] || fail "asked Linear with no key: $(curl_calls)"
  grep -qF 'ABC-122 was not moved in Linear: no Linear key is saved' "$TMP/err" ||
    fail "did not say why the card was not moved: $(cat "$TMP/err")"
}

# --- nothing is recorded after the merge ------------------------------------

PR_ANSWER='step: pr
status: answered
answer: merged on GitHub, seen by the watch'
# The rows of ABC-122 in demo that record its merge.
merges_of() { q "select count(*) from handoffs where space = 'demo' and card = 'ABC-122' and status = 'done' and next = 'merged'"; }

# Once the merge is recorded, by the agent or by ocnus's watch, the card's
# run is over: a second answer, a second merge, or any other block for it is
# refused, saying the merge is recorded already, and the store keeps one
# merge. Linear is asked nothing more.
case_handoff_refuses_a_block_once_the_merge_is_recorded() {
  demo
  stub_linear
  local block out
  for block in "$PR_ANSWER" "$MERGE_BLOCK"; do
    hand "$block" >/dev/null 2>"$TMP/err" || fail "refused a block before the merge: $(cat "$TMP/err")"
  done
  [ "$(rows)" = 2 ] || fail "expected two rows, got $(rows)"
  for block in "$PR_ANSWER" "$MERGE_BLOCK" "$DONE_BLOCK" 'step: pr
status: needs-human
question: Merge https://github.com/acme/shop/pull/7.
options: merged | stop here'; do
    out=$(hand "$block" 2>"$TMP/err") && fail "recorded a block after the merge: $block"
    [ -z "$out" ] || fail "printed the block back as if it were recorded: $out"
    grep -qF "ABC-122's merge is recorded already, so this hand-off was not recorded." "$TMP/err" ||
      fail "did not say the merge is recorded already: $(cat "$TMP/err")"
  done
  [ "$(rows)" = 2 ] || fail "the store has $(rows) rows, not the two it had"
  [ "$(merges_of)" = 1 ] || fail "the store has $(merges_of) merges of the card, not one"
  [ "$(curl_count)" = 0 ] || fail "asked Linear: $(curl_calls)"
}

# Only the card's own latest row counts: another card's merge, or the same
# card's in another space, refuses nothing, and once `task new` starts the
# card again its blocks are recorded.
case_handoff_refuses_only_the_merged_card() {
  demo
  "$E" space new other >/dev/null
  stub_linear
  printf '%s\n' "$MERGE_BLOCK" | "$E" task handoff demo ABC-1 >/dev/null 2>&1 || fail "could not record ABC-1's merge"
  printf '%s\n' "$MERGE_BLOCK" | "$E" task handoff other ABC-122 >/dev/null 2>&1 || fail "could not record other's merge"
  hand "$PR_ANSWER" >/dev/null 2>"$TMP/err" || fail "refused ABC-122 for another card's merge: $(cat "$TMP/err")"
  hand "$MERGE_BLOCK" >/dev/null 2>"$TMP/err" || fail "refused ABC-122's merge: $(cat "$TMP/err")"
  hand "$DONE_BLOCK" >/dev/null 2>&1 && fail "recorded a block after ABC-122's merge"
  # A new run, as `task new` records its start.
  put "$(date -u +%Y-%m-%dT%H:%M:%SZ)" new done define
  hand "$DONE_BLOCK" >/dev/null 2>"$TMP/err" || fail "refused a block of the card's new run: $(cat "$TMP/err")"
  [ "$(merges_of)" = 1 ] || fail "the store has $(merges_of) merges of ABC-122 in demo"
}

# --- a slice's merge moves its parent ---------------------------------------

# The merge of a slice moves the card it was sliced from to Done too, after
# the slice, once every one of its other sub-issues is closed: done, canceled
# or a duplicate.
case_handoff_moves_a_slices_parent_to_done_on_the_merge() {
  demo
  linear_for_moves "$(move_answer ABC-122 'In Review' '' '' ABC-100 'In Progress' \
      '{"ABC-123":"Done","ABC-122":"In Review","ABC-124":"Canceled","ABC-125":"Duplicate"}')" \
    "$(moved_answer Done)" "$(moved_answer Done)"
  merge_recorded
  [ "$(curl_count)" = 3 ] || fail "asked Linear $(curl_count) times, not 3: $(curl_calls)"
  case $(changes_sent | tr '\n' ' ') in
    *'"id":"id-ABC-122"'*'"stateId":"s-done"'*'"id":"id-ABC-100"'*'"stateId":"s-done"'*) ;;
    *) fail "did not move the slice, then its parent, to Done: $(changes_sent)" ;;
  esac
  [ "$(cat "$TMP/err")" = 'ABC-122 moved to Done in Linear (it was In Review)
ABC-100 moved to Done in Linear (it was In Progress)' ] || fail "did not say both moved: $(cat "$TMP/err")"
}

# While any other sub-issue is open, the parent stays where it is, and the
# note counts and names the open ones.
case_handoff_leaves_a_parent_with_open_slices_on_the_merge() {
  demo
  linear_for_moves "$(move_answer ABC-122 'In Review' '' '' ABC-100 'In Progress' \
      '{"ABC-122":"In Review","ABC-123":"In Progress","ABC-124":"Todo"}')" "$(moved_answer Done)"
  merge_recorded
  [ "$(curl_count)" = 2 ] || fail "asked Linear $(curl_count) times, not 2: $(curl_calls)"
  ! changes_sent | grep -qF 'id-ABC-100' || fail "moved the parent of open slices: $(changes_sent)"
  grep -qxF 'ABC-100 stays in In Progress: 2 of its 3 slices are still open (ABC-123, ABC-124)' "$TMP/err" ||
    fail "did not say which slices are open: $(cat "$TMP/err")"
}

# A parent that cannot be moved never costs the hand-off either: here Linear
# goes out of reach once the slice has moved.
case_handoff_records_the_merge_when_the_parent_cannot_be_moved() {
  demo
  linear_for_moves "$(move_answer ABC-122 'In Review' '' '' ABC-100 'In Progress' '{"ABC-122":"In Review"}')" \
    "$(moved_answer Done)"
  linear_gone_from 3
  merge_recorded
  [ "$(curl_count)" = 3 ] || fail "asked Linear $(curl_count) times, not 3: $(curl_calls)"
  grep -qxF 'ABC-122 moved to Done in Linear (it was In Review)' "$TMP/err" || fail "did not say the slice moved: $(cat "$TMP/err")"
  grep -qxF 'ABC-100 was not moved in Linear: could not reach Linear (curl: (6) Could not resolve host: api.linear.app)' "$TMP/err" ||
    fail "did not say why the parent was not moved: $(cat "$TMP/err")"
}

# --- the merge, by the team's map -------------------------------------------

# With merged mapped, recording the merge moves the card to the status the
# map names, by its name, though it is not a completed status: Ready to
# Deploy, on ABC's longer board. The block is printed as it is, on stdout,
# what happened to the card goes to stderr, and a card that moved adds
# nothing to the row's flags.
case_handoff_moves_the_card_on_the_merge_by_its_teams_map() {
  demo
  team_map ABC merged 'Ready to Deploy'
  linear_for_moves "$(move_answer ABC-122 'Code Review' "$LONG_STATUSES")" "$(moved_answer 'Ready to Deploy' "$LONG_STATUSES")"
  out=$(hand "$MERGE_BLOCK" 2>"$TMP/err") || fail "task handoff exited non-zero: $(cat "$TMP/err")"
  [ "$out" = "$MERGE_BLOCK" ] || fail "did not print the block back as it is: $out"
  [ "$(curl_count)" = 2 ] || fail "asked Linear $(curl_count) times, not 2: $(curl_calls)"
  case $(changes_sent) in
    *'"id":"id-ABC-122"'*'"stateId":"l-deploy"'*) ;;
    *) fail "did not move the card to Ready to Deploy: $(changes_sent)" ;;
  esac
  [ "$(cat "$TMP/err")" = 'ABC-122 moved to Ready to Deploy in Linear (it was Code Review)' ] ||
    fail "did not say the card moved to Ready to Deploy: $(cat "$TMP/err")"
  [ -z "$(q "select flags from handoffs where card = 'ABC-122'")" ] || fail "kept flags: $(q 'select flags from handoffs')"
}

# With merged on leave, the card stays where it is at its merge, and the
# hand-off says so. Linear is still asked about the card, since a slice's
# merge takes the card it was sliced from too, which goes by its own team's
# map, but nothing is changed.
case_handoff_leaves_the_card_on_the_merge_at_leave() {
  demo
  team_map ABC merged leave
  linear_for_moves "$(move_answer ABC-122 'Code Review' "$LONG_STATUSES")"
  out=$(hand "$MERGE_BLOCK" 2>"$TMP/err") || fail "task handoff exited non-zero: $(cat "$TMP/err")"
  [ "$out" = "$MERGE_BLOCK" ] || fail "did not print the block back as it is: $out"
  [ "$(curl_count)" = 1 ] || fail "asked Linear $(curl_count) times, not 1: $(curl_calls)"
  [ -z "$(changes_sent)" ] || fail "asked Linear to change the card: $(changes_sent)"
  [ "$(cat "$TMP/err")" = "ABC-122 stays where it is: team ABC's map leaves it there at merged" ] ||
    fail "did not say the card stays where it is: $(cat "$TMP/err")"
  [ -z "$(q "select flags from handoffs where card = 'ABC-122'")" ] || fail "kept flags: $(q 'select flags from handoffs')"
}

# A research card's close merged nothing, so it goes to its team's first
# completed status, Done, whatever the team maps merged to: a status's name
# or leave.
case_handoff_closes_a_research_card_to_done_whatever_the_map_says() {
  demo; stub_core
  local to
  for to in 'Ready to Deploy' leave; do
    rm -rf "$HOME/.config/ocnus/ocnus.db" "$TMP/linear" "$TMP/curl-calls.log"
    team_map ABC merged "$to"
    linear_for_moves "$(move_answer ABC-122 'In Progress' "$LONG_STATUSES")" "$(moved_answer Done "$LONG_STATUSES")"
    out=$(hand "$RESEARCH_END" 2>"$TMP/err") || fail "task handoff exited non-zero with merged on $to: $(cat "$TMP/err")"
    case $(changes_sent) in
      *'"id":"id-ABC-122"'*'"stateId":"l-done"'*) ;;
      *) fail "did not move the research card to Done with merged on $to: $(changes_sent)" ;;
    esac
    grep -qxF 'ABC-122 moved to Done in Linear (it was In Progress)' "$TMP/err" ||
      fail "did not say the research card moved to Done with merged on $to: $(cat "$TMP/err")"
  done
}

# A sliced card of a team with a map counts as merged once its last open
# slice has: with ABC mapping merged to Ready to Deploy, the merge of
# ABC-122, whose sibling ABC-123 has merged already and waits in Ready to
# Deploy, and whose sibling ABC-124 was canceled, moves ABC-122, then
# ABC-100, the card they were sliced from, to Ready to Deploy, though
# ABC-123 is not closed in Linear. ABC-100's own merge is recorded then,
# naming ABC-122, and task log shows ABC-100 as merged, its row with no
# time of its own.
case_handoff_records_a_sliced_cards_merge_once_its_last_slice_merges() {
  demo
  team_map ABC merged 'Ready to Deploy'
  merged_in_store ABC-123
  linear_for_moves "$(move_answer ABC-122 'Code Review' "$LONG_STATUSES" '' ABC-100 'In Progress' \
      '{"ABC-123":"Ready to Deploy","ABC-122":"Code Review","ABC-124":"Canceled"}')" \
    "$(moved_answer 'Ready to Deploy' "$LONG_STATUSES")" "$(moved_answer 'Ready to Deploy' "$LONG_STATUSES")"
  out=$(hand "$MERGE_BLOCK" 2>"$TMP/err") || fail "task handoff exited non-zero: $(cat "$TMP/err")"
  [ "$out" = "$MERGE_BLOCK" ] || fail "did not print the block back as it is: $out"
  [ "$(curl_count)" = 3 ] || fail "asked Linear $(curl_count) times, not 3: $(curl_calls)"
  case $(changes_sent | tr '\n' ' ') in
    *'"id":"id-ABC-122"'*'"stateId":"l-deploy"'*'"id":"id-ABC-100"'*'"stateId":"l-deploy"'*) ;;
    *) fail "did not move the slice, then its parent, to Ready to Deploy: $(changes_sent)" ;;
  esac
  [ "$(cat "$TMP/err")" = "ABC-122 moved to Ready to Deploy in Linear (it was Code Review)
ABC-100 moved to Ready to Deploy in Linear (it was In Progress)
ABC-100's merge is recorded in 'demo': none of its slices is open" ] || fail "did not say both moved and the merge is recorded: $(cat "$TMP/err")"
  [ "$(q "select step || ' ' || status || ' ' || next from handoffs where card = 'ABC-100'")" = 'merged done merged' ] ||
    fail "did not record ABC-100's merge once: $(q "select * from handoffs where card = 'ABC-100'")"
  case $(q "select summary from handoffs where card = 'ABC-100'") in
    *ABC-122*) ;;
    *) fail "ABC-100's merge does not name its last slice: $(q "select summary from handoffs where card = 'ABC-100'")" ;;
  esac
  out=$("$E" task log demo 2>&1)
  printf '%s\n' "$out" | grep -Eq '^ABC-100 +merged +for ' || fail "the log does not show ABC-100 as merged: $out"
  out=$("$E" task log demo ABC-100 2>&1)
  printf '%s\n' "$out" | grep -Eq '^[0-9TZ:-]+  merged +its last slice merged$' ||
    fail "ABC-100's log does not show its merge, with no time of its own: $out"
  [ "$(jq -r '.state' <<< "$("$E" task log demo ABC-100 --json)")" = merged ] ||
    fail "ABC-100's JSON does not stand at merged: $("$E" task log demo ABC-100 --json)"
}

# While a slice that is not closed in Linear has no merge recorded, it is
# still open: ABC-100 stays where it is, naming ABC-123, and no merge of its
# own is recorded. A parent of a team with no map goes by the statuses of
# its slices alone, as before: with XYZ mapped and ABC not, ABC-123's
# recorded merge leaves it open in Ready to Deploy.
case_handoff_records_no_merge_of_a_sliced_card_with_a_slice_open() {
  demo
  local map
  for map in ABC XYZ; do
    rm -rf "$HOME/.config/ocnus/ocnus.db" "$HOME/.config/ocnus/settings.json" "$TMP/linear" "$TMP/curl-calls.log"
    team_map "$map" merged 'Ready to Deploy'
    [ "$map" = ABC ] || merged_in_store ABC-123
    linear_for_moves "$(move_answer ABC-122 'Code Review' "$LONG_STATUSES" '' ABC-100 'In Progress' \
        '{"ABC-123":"Ready to Deploy","ABC-122":"Code Review"}')" \
      "$(moved_answer "$([ "$map" = ABC ] && echo 'Ready to Deploy' || echo Done)" "$LONG_STATUSES")"
    out=$(hand "$MERGE_BLOCK" 2>"$TMP/err") || fail "task handoff exited non-zero with $map mapped: $(cat "$TMP/err")"
    ! changes_sent | grep -qF 'id-ABC-100' || fail "moved the parent of an open slice with $map mapped: $(changes_sent)"
    grep -qxF 'ABC-100 stays in In Progress: 1 of its 2 slices is still open (ABC-123)' "$TMP/err" ||
      fail "did not say which slice is open with $map mapped: $(cat "$TMP/err")"
    [ "$(q "select count(*) from handoffs where card = 'ABC-100'")" = 0 ] ||
      fail "recorded something of ABC-100 with $map mapped: $(q "select * from handoffs where card = 'ABC-100'")"
  done
}

# --- closed cards are archived on the merge, when archiving is on -----------

# The settings file, with "archive" set to $1 (true or false).
archiving() {
  mkdir -p "$HOME/.config/ocnus"
  printf '{"archive": %s}\n' "$1" > "$HOME/.config/ocnus/settings.json"
}
# The demo space, with the Linear teams given (ABC when none is), archiving
# on, and the move to Done answered: the card goes from In Review to Done.
archive_demo() {
  demo
  "$E" space team demo "${@:-ABC}" >/dev/null || fail "could not set the space's teams"
  archiving true
}
# The Linear answers for the merge: the move to Done, then those given.
linear_for_archive() { linear_for_moves "$(move_answer ABC-122 'In Review')" "$(moved_answer Done)" "$@"; }
# Record the merge, which has to exit zero, print the block as it is and be
# recorded, whatever happens to the cards. What it said of them is in
# $TMP/err.
merge_recorded() {
  out=$(hand "$MERGE_BLOCK" 2>"$TMP/err") || fail "task handoff exited non-zero: $(cat "$TMP/err")"
  [ "$out" = "$MERGE_BLOCK" ] || fail "did not print the block back as it is: $out"
  [ "$(rows)" = 1 ] || fail "expected one row, got $(rows)"
}
# Fail unless the hand-off said the line $1, as it is.
said() { grep -qxF -- "$1" "$TMP/err" || fail "did not say '$1': $(cat "$TMP/err")"; }
# The ids of the cards Linear was asked to archive, in order, on one line.
archived_ids() { archives_sent | sed -n 's/.*"variables":{"id":"\([^"]*\)"}.*/\1/p' | tr '\n' ' ' | sed 's/ $//'; }

# With archiving off, the merge asks Linear for the move alone, as before.
case_handoff_archives_nothing_with_archiving_off() {
  archive_demo
  archiving false
  linear_for_archive
  merge_recorded
  [ "$(curl_count)" = 2 ] || fail "asked Linear $(curl_count) times, not 2: $(curl_calls)"
  [ -z "$(archives_sent)" ] || fail "asked Linear to archive a card: $(archives_sent)"
  [ "$(cat "$TMP/err")" = 'ABC-122 moved to Done in Linear (it was In Review)' ] ||
    fail "said something of archiving: $(cat "$TMP/err")"
}

# With archiving on, the merged card is archived once the move has put it in
# Done: archived, not deleted, so no trash is asked for.
case_handoff_archives_the_merged_card() {
  archive_demo
  linear_for_archive "$(archive_card_answer ABC-122 Done)" "$ARCHIVED" "$(closed_page '[]')"
  merge_recorded
  [ "$(curl_count)" = 5 ] || fail "asked Linear $(curl_count) times, not 5: $(curl_calls)"
  [ "$(archived_ids)" = id-ABC-122 ] || fail "did not archive the card alone: $(archives_sent)"
  case $(archives_sent) in *trash*) fail "asked Linear to put the card in the trash: $(archives_sent)" ;; esac
  curl_calls | sed -n 3p | grep -qF '"variables":{"team":"ABC","number":122}' ||
    fail "did not ask Linear about ABC-122: $(curl_calls | sed -n 3p)"
  [ "$(cat "$TMP/err")" = 'ABC-122 moved to Done in Linear (it was In Review)
ABC-122 archived in Linear
Archived 0 other closed cards of ABC in Linear' ] || fail "did not say what was archived: $(cat "$TMP/err")"
}

# A card the human closes as done during its write-up is archived the same
# way once the move has put it in Done, with the other closed cards of the
# space's teams. Before this change it was archived as merged.
case_handoff_archives_a_card_closed_during_its_write_up() {
  archive_demo
  stub_core
  linear_for_moves "$(move_answer ABC-122 Backlog)" "$(moved_answer Done)" "$(archive_card_answer ABC-122 Done)" \
    "$ARCHIVED" "$(closed_page "[$(closed_card ABC-1 Done)]")" "$ARCHIVED"
  out=$(hand "$(closed_end breakdown)" 2>"$TMP/err") || fail "task handoff exited non-zero: $(cat "$TMP/err")"
  [ "$(rows)" = 1 ] || fail "expected one row, got $(rows)"
  [ "$(archived_ids)" = 'id-ABC-122 id-ABC-1' ] || fail "did not archive the card, then the other closed card: $(archives_sent)"
  said 'ABC-122 moved to Done in Linear (it was Backlog)'
  said 'ABC-122 archived in Linear'
  said 'Archived 1 other closed card of ABC in Linear'
}

# Every other card of the space's teams that is done, canceled or a
# duplicate is archived too, from every page Linear has, one call each.
case_handoff_archives_the_teams_other_closed_cards() {
  archive_demo ABC XYZ
  linear_for_archive "$(archive_card_answer ABC-122 Done)" "$ARCHIVED" \
    "$(closed_page "[$(closed_card ABC-1 Done),$(closed_card ABC-2 Canceled),$(closed_card XYZ-3 Duplicate)]" cursor-1)" \
    "$(closed_page "[$(closed_card ABC-4 Done)]")" "$ARCHIVED"
  merge_recorded
  [ "$(curl_count)" = 10 ] || fail "asked Linear $(curl_count) times, not 10: $(curl_calls)"
  [ "$(archived_ids)" = 'id-ABC-122 id-ABC-1 id-ABC-2 id-XYZ-3 id-ABC-4' ] ||
    fail "did not archive each card once, in order: $(archived_ids)"
  local page
  page=$(curl_calls | sed -n 5p)
  case $page in
    *'"teams":["ABC","XYZ"]'*'"types":["completed","canceled"]'*'"after":null'*) ;;
    *) fail "the first page did not ask for the closed cards of ABC and XYZ: $page" ;;
  esac
  curl_calls | sed -n 6p | grep -qF '"after":"cursor-1"' || fail "did not ask for the second page: $(curl_calls | sed -n 6p)"
  said 'ABC-122 archived in Linear'
  said 'Archived 4 other closed cards of ABC, XYZ in Linear'
}

# A merged card the move left open is not archived, and the other closed
# cards still are.
case_handoff_archives_no_merged_card_left_open() {
  archive_demo
  linear_for_moves "$(move_answer ABC-122 'In Review')" "$NO_WRITE" "$(archive_card_answer ABC-122 'In Review')" \
    "$(closed_page "[$(closed_card ABC-1 Done)]")" "$ARCHIVED"
  linear_status_at 2 400
  merge_recorded
  [ "$(archived_ids)" = id-ABC-1 ] || fail "did not archive the closed card alone: $(archives_sent)"
  said 'ABC-122 was not archived in Linear: it is in In Review, which is not closed'
  said 'Archived 1 other closed card of ABC in Linear'
}

# With no key saved there is no Linear to ask, which is a note.
case_handoff_archives_nothing_with_no_key_saved() {
  archive_demo
  stub_linear
  merge_recorded
  [ "$(curl_count)" = 0 ] || fail "asked Linear with no key: $(curl_calls)"
  said 'ABC-122 was not archived in Linear: no Linear key is saved, so ocnus cannot read Linear'
  said 'The other closed cards were not archived in Linear: archiving stopped at ABC-122, and the next merge tries again'
}

# A key that cannot write is refused at the first archive, and archiving
# stops there: the others would be refused the same way.
case_handoff_archives_nothing_when_the_key_cannot_write() {
  archive_demo
  linear_for_archive "$(archive_card_answer ABC-122 Done)" "$NO_WRITE"
  linear_status_at 4 400
  merge_recorded
  [ "$(curl_count)" = 4 ] || fail "asked Linear $(curl_count) times, not 4: $(curl_calls)"
  said 'ABC-122 was not archived in Linear: Linear answered with an error: Invalid scope: `write` required'
  said 'The other closed cards were not archived in Linear: archiving stopped at ABC-122, and the next merge tries again'
}

# Linear going out of reach part way through stops archiving at the card it
# was on, and says how many were archived.
case_handoff_archives_until_linear_is_out_of_reach() {
  archive_demo
  linear_for_archive "$(archive_card_answer ABC-122 Done)" "$ARCHIVED" \
    "$(closed_page "[$(closed_card ABC-1 Done),$(closed_card ABC-2 Done),$(closed_card ABC-3 Done)]")" "$ARCHIVED"
  linear_gone_from 7
  merge_recorded
  [ "$(curl_count)" = 7 ] || fail "asked Linear $(curl_count) times, not 7: $(curl_calls)"
  [ "$(archived_ids)" = 'id-ABC-122 id-ABC-1 id-ABC-2' ] || fail "did not stop at ABC-2: $(archived_ids)"
  said 'ABC-2 was not archived in Linear: could not reach Linear (curl: (6) Could not resolve host: api.linear.app)'
  said 'Archived 1 other closed card of ABC in Linear, and stopped at ABC-2: the next merge tries the rest'
}

# Linear out of reach while the closed cards are listed archives none of
# them, and says so.
case_handoff_archives_none_when_the_list_cannot_be_had() {
  archive_demo
  linear_for_archive "$(archive_card_answer ABC-122 Done)" "$ARCHIVED" \
    "$(closed_page "[$(closed_card ABC-1 Done)]" cursor-1)"
  linear_gone_from 6
  merge_recorded
  [ "$(archived_ids)" = id-ABC-122 ] || fail "archived a card from a list cut short: $(archives_sent)"
  said 'The other closed cards of ABC were not archived in Linear: could not reach Linear (curl: (6) Could not resolve host: api.linear.app)'
}

# A space with no Linear team has no other cards to archive.
case_handoff_archives_only_the_card_with_no_team() {
  demo
  archiving true
  linear_for_archive "$(archive_card_answer ABC-122 Done)" "$ARCHIVED"
  merge_recorded
  [ "$(curl_count)" = 4 ] || fail "asked Linear $(curl_count) times, not 4: $(curl_calls)"
  [ "$(archived_ids)" = id-ABC-122 ] || fail "did not archive the card: $(archives_sent)"
  said "The other closed cards were not archived in Linear: space 'demo' has no Linear team"
}

# Linear lists so many closed cards a time. Past that many pages, the cards
# listed are archived, and the rest wait for the next merge.
case_handoff_archives_what_linear_lists_at_most() {
  archive_demo
  local answers=() i
  for i in $(seq 1 50); do answers+=("$(closed_page "[$(closed_card ABC-1 Done)]" "cursor-$i")"); done
  linear_for_archive "$(archive_card_answer ABC-122 Done ABC-100 'In Progress')" "${answers[@]}" "$ARCHIVED"
  merge_recorded
  [ "$(curl_count)" = 54 ] || fail "asked Linear $(curl_count) times, not 54: $(curl_calls | tail -n 3)"
  [ "$(archived_ids)" = id-ABC-1 ] || fail "did not archive the card listed once: $(archived_ids)"
  said 'Archived 1 other closed card of ABC in Linear; Linear has more, which the next merge archives'
}

# A page with a card on it that cannot be read did not come from Linear, so
# no card on it is archived. A status's name is anyone's text: a line break
# in it is a space in the note.
case_handoff_archives_nothing_from_an_unreadable_answer() {
  archive_demo
  linear_for_archive \
    '{"data":{"issues":{"nodes":[{"id":"id-ABC-122","identifier":"ABC-122","state":{"name":"In\nReview","type":"started"},"parent":null,"children":{"nodes":[]}}]}}}' \
    '{"data":{"issues":{"nodes":[{"id":"id-ABC-1","identifier":"ABC-1","state":{"name":"Done","type":"completed"},"parent":null,"children":{"nodes":[]}},{"id":"id-ABC-2","identifier":"ABC-2","state":"Done","parent":null,"children":{"nodes":[]}}],"pageInfo":{"hasNextPage":false,"endCursor":null}}}}' \
    "$ARCHIVED"
  merge_recorded
  [ -z "$(archives_sent)" ] || fail "archived a card from an answer that cannot be read: $(archives_sent)"
  said 'ABC-122 was not archived in Linear: it is in In Review, which is not closed'
  said "The other closed cards of ABC were not archived in Linear: Linear's answer was not one ocnus can read"
}

# Settings that cannot be read archive nothing, and say why.
case_handoff_archives_nothing_when_the_settings_are_broken() {
  archive_demo
  printf '{"archive": "yes"}\n' > "$HOME/.config/ocnus/settings.json"
  linear_for_archive
  merge_recorded
  [ "$(curl_count)" = 2 ] || fail "asked Linear $(curl_count) times, not 2: $(curl_calls)"
  said "ABC-122 was not archived in Linear: $HOME/.config/ocnus/settings.json is not valid settings: its \"archive\" is \"yes\", which is not true or false"
}

# --- a sliced card is archived with its slices, once all are closed ----------

# The Linear answers for the merge of ABC-122, the last open slice of ABC-100,
# whose other slices are ABC-123, done, and ABC-124, canceled: the slice moves
# to Done, and then its parent. Then those given.
linear_for_last_slice() {
  linear_for_moves "$(move_answer ABC-122 'In Review' '' '' ABC-100 'In Progress' \
      '{"ABC-122":"In Review","ABC-123":"Done","ABC-124":"Canceled"}')" \
    "$(moved_answer Done)" "$(moved_answer Done)" "$@"
}
# Linear's answer about ABC-100's family once the merge has closed it.
closed_family() { family_answer ABC-100 Done '{"ABC-122":"Done","ABC-123":"Done","ABC-124":"Canceled"}'; }
# How many times Linear was asked about a family: the only question that
# asks for each sub-issue's own sub-issues.
families_asked() { curl_calls | grep -cF 'state { name type } children(first: 1)' || true; }

# The merge that closes a slice's parent archives the whole family, once all
# of it is closed: each slice in Linear's order, and then the parent.
case_handoff_archives_a_closed_parent_with_its_slices() {
  archive_demo
  linear_for_last_slice "$(archive_card_answer ABC-122 Done ABC-100 Done)" "$(closed_family)" \
    "$ARCHIVED" "$ARCHIVED" "$ARCHIVED" "$ARCHIVED" "$(closed_page '[]')"
  merge_recorded
  [ "$(curl_count)" = 10 ] || fail "asked Linear $(curl_count) times, not 10: $(curl_calls)"
  [ "$(archived_ids)" = 'id-ABC-122 id-ABC-123 id-ABC-124 id-ABC-100' ] ||
    fail "did not archive the slices, then their parent: $(archived_ids)"
  curl_calls | sed -n 5p | grep -qF '"variables":{"team":"ABC","number":100}' ||
    fail "did not ask Linear about ABC-100's family: $(curl_calls | sed -n 5p)"
  [ "$(cat "$TMP/err")" = 'ABC-122 moved to Done in Linear (it was In Review)
ABC-100 moved to Done in Linear (it was In Progress)
ABC-122 archived in Linear
ABC-123 archived in Linear
ABC-124 archived in Linear
ABC-100 archived in Linear
Archived 0 other closed cards of ABC in Linear' ] || fail "did not say what was archived: $(cat "$TMP/err")"
}

# With archiving off, the same merge moves the slice and its parent, and
# archives none of them.
case_handoff_archives_no_family_with_archiving_off() {
  archive_demo
  archiving false
  linear_for_last_slice
  merge_recorded
  [ "$(curl_count)" = 3 ] || fail "asked Linear $(curl_count) times, not 3: $(curl_calls)"
  [ -z "$(archives_sent)" ] || fail "asked Linear to archive a card: $(archives_sent)"
}

# A merged slice whose parent is still open is not archived, and Linear is not
# asked about the family: the note says the parent is open. A closed slice of
# the same family on the page of closed cards is left out of the rest, since
# the merged card has said why already.
case_handoff_archives_no_slice_whose_parent_is_open() {
  archive_demo
  linear_for_moves "$(move_answer ABC-122 'In Review' '' '' ABC-100 'In Progress' \
      '{"ABC-122":"In Review","ABC-123":"In Progress","ABC-124":"Canceled"}')" "$(moved_answer Done)" \
    "$(archive_card_answer ABC-122 Done ABC-100 'In Progress')" \
    "$(closed_page "[$(closed_card ABC-124 Canceled ABC-100 'In Progress'),$(closed_card ABC-1 Done)]")" "$ARCHIVED"
  merge_recorded
  [ "$(curl_count)" = 5 ] || fail "asked Linear $(curl_count) times, not 5: $(curl_calls)"
  [ "$(families_asked)" = 0 ] || fail "asked Linear about a family: $(curl_calls)"
  [ "$(archived_ids)" = id-ABC-1 ] || fail "did not archive the card with no family alone: $(archived_ids)"
  [ "$(cat "$TMP/err")" = 'ABC-122 moved to Done in Linear (it was In Review)
ABC-100 stays in In Progress: 1 of its 3 slices is still open (ABC-123)
ABC-122 was not archived in Linear: its parent ABC-100 is in In Progress, which is not closed
Archived 1 other closed card of ABC in Linear' ] || fail "did not say why each card was left: $(cat "$TMP/err")"
}

# The rest of the space's closed cards are taken a family at a time: a closed
# parent whose sub-issues are all closed is archived with them, asking Linear
# about the family once, whichever of them the page lists first. A closed
# parent with a sub-issue open, and a closed slice of an open parent, are left
# as they are, each with a note saying why.
case_handoff_archives_closed_families_in_the_sweep() {
  archive_demo
  linear_for_archive "$(archive_card_answer ABC-122 Done)" "$ARCHIVED" \
    "$(closed_page "[$(closed_card ABC-8 Done ABC-7 Done),$(closed_card ABC-7 Done '' '' '["ABC-8","ABC-9"]'),$(closed_card ABC-20 Done '' '' '["ABC-21"]'),$(closed_card ABC-9 Canceled ABC-7 Done),$(closed_card ABC-31 Done ABC-30 'In Progress'),$(closed_card ABC-10 Done)]")" \
    "$(family_answer ABC-7 Done '{"ABC-8":"Done","ABC-9":"Canceled"}')" "$ARCHIVED" "$ARCHIVED" "$ARCHIVED" \
    "$(family_answer ABC-20 Done '{"ABC-21":"In Progress"}')" "$ARCHIVED"
  merge_recorded
  [ "$(curl_count)" = 11 ] || fail "asked Linear $(curl_count) times, not 11: $(curl_calls)"
  [ "$(archived_ids)" = 'id-ABC-122 id-ABC-8 id-ABC-9 id-ABC-7 id-ABC-10' ] ||
    fail "did not archive ABC-7's family, then ABC-10: $(archived_ids)"
  [ "$(families_asked)" = 2 ] || fail "did not ask about each family once: $(curl_calls)"
  curl_calls | sed -n 6p | grep -qF '"variables":{"team":"ABC","number":7}' ||
    fail "did not ask Linear about ABC-7's family: $(curl_calls | sed -n 6p)"
  curl_calls | sed -n 10p | grep -qF '"variables":{"team":"ABC","number":20}' ||
    fail "did not ask Linear about ABC-20's family: $(curl_calls | sed -n 10p)"
  [ "$(cat "$TMP/err")" = 'ABC-122 moved to Done in Linear (it was In Review)
ABC-122 archived in Linear
ABC-20 was not archived in Linear: it has 1 of its 1 slices still open (ABC-21)
ABC-31 was not archived in Linear: its parent ABC-30 is in In Progress, which is not closed
Archived 4 other closed cards of ABC in Linear' ] || fail "did not say what happened to each card: $(cat "$TMP/err")"
}

# A family is archived only when it is a parent and its slices, one level
# deep, all of which Linear has listed: a slice with sub-issues of its own, a
# parent with more sub-issues than ocnus reads, and a parent that is a
# sub-issue itself each leave the family as it is.
case_handoff_archives_a_family_only_one_level_deep() {
  archive_demo
  linear_for_archive "$(archive_card_answer ABC-122 Done)" "$ARCHIVED" \
    "$(closed_page "[$(closed_card ABC-7 Done '' '' '["ABC-8"]'),$(closed_card ABC-20 Done '' '' '["ABC-21"]'),$(closed_card ABC-41 Done ABC-40 Done)]")" \
    "$(family_answer ABC-7 Done '{"ABC-8":"Done"}' '["ABC-8"]')" \
    "$(family_answer ABC-20 Done '{"ABC-21":"Done"}' '[]' true)" \
    "$(family_answer ABC-40 Done '{"ABC-41":"Done"}' '[]' false ABC-39)"
  merge_recorded
  [ "$(curl_count)" = 8 ] || fail "asked Linear $(curl_count) times, not 8: $(curl_calls)"
  [ "$(archived_ids)" = id-ABC-122 ] || fail "archived a family it could not read whole: $(archived_ids)"
  said 'ABC-7 was not archived in Linear: it has a slice with sub-issues of its own (ABC-8)'
  said 'ABC-20 was not archived in Linear: it has more than 50 sub-issues, more than ocnus reads'
  said 'ABC-41 was not archived in Linear: its parent ABC-40 is itself a sub-issue of ABC-39'
  said 'Archived 0 other closed cards of ABC in Linear'
}

# A key that cannot write is refused at the family's first archive. The
# hand-off is recorded all the same, the note names the slice and why, and
# Linear is asked nothing more.
case_handoff_archives_no_family_when_the_key_cannot_write() {
  archive_demo
  linear_for_last_slice "$(archive_card_answer ABC-122 Done ABC-100 Done)" "$(closed_family)" "$NO_WRITE"
  linear_status_at 6 400
  merge_recorded
  [ "$(curl_count)" = 6 ] || fail "asked Linear $(curl_count) times, not 6: $(curl_calls)"
  said 'ABC-122 was not archived in Linear: Linear answered with an error: Invalid scope: `write` required'
  said 'The other closed cards were not archived in Linear: archiving stopped at ABC-122, and the next merge tries again'
}

# Linear going out of reach part way through a family stops archiving at the
# slice it was on: the slices before it are archived, and nothing after it is
# asked for.
case_handoff_archives_a_family_until_linear_is_out_of_reach() {
  archive_demo
  linear_for_last_slice "$(archive_card_answer ABC-122 Done ABC-100 Done)" "$(closed_family)" "$ARCHIVED"
  linear_gone_from 7
  merge_recorded
  [ "$(curl_count)" = 7 ] || fail "asked Linear $(curl_count) times, not 7: $(curl_calls)"
  [ "$(archived_ids)" = 'id-ABC-122 id-ABC-123' ] || fail "did not stop at ABC-123: $(archived_ids)"
  said 'ABC-122 archived in Linear'
  said 'ABC-123 was not archived in Linear: could not reach Linear (curl: (6) Could not resolve host: api.linear.app)'
  said 'The other closed cards were not archived in Linear: archiving stopped at ABC-123, and the next merge tries again'
}

# In the rest of the space's closed cards too, Linear out of reach when it is
# asked about a family stops archiving there, naming the family's parent.
case_handoff_archives_closed_families_until_linear_is_out_of_reach() {
  archive_demo
  linear_for_archive "$(archive_card_answer ABC-122 Done)" "$ARCHIVED" \
    "$(closed_page "[$(closed_card ABC-1 Done),$(closed_card ABC-8 Done ABC-7 Done),$(closed_card ABC-10 Done)]")" "$ARCHIVED"
  linear_gone_from 7
  merge_recorded
  [ "$(curl_count)" = 7 ] || fail "asked Linear $(curl_count) times, not 7: $(curl_calls)"
  [ "$(archived_ids)" = 'id-ABC-122 id-ABC-1' ] || fail "did not stop at ABC-7's family: $(archived_ids)"
  said 'ABC-7 was not archived in Linear: could not reach Linear (curl: (6) Could not resolve host: api.linear.app)'
  said 'Archived 1 other closed card of ABC in Linear, and stopped at ABC-7: the next merge tries the rest'
}

# --- the card and its slices move to not-started on approval ----------------

APPROVE_BLOCK='step: breakdown
status: done
next: start
summary: Approved as one piece.'

# Recording the approval moves the card to its team's first not-started
# status, Todo in Lab. The question asks for the card's sub-issues too. The
# block is printed as it is, on stdout, and what happened to the card goes to
# stderr.
case_handoff_moves_the_card_to_todo_on_approval() {
  demo
  linear_for_moves "$(move_answer ABC-122 Backlog)" "$(moved_answer Todo)"
  out=$(hand "$APPROVE_BLOCK" 2>"$TMP/err") || fail "task handoff exited non-zero: $(cat "$TMP/err")"
  [ "$out" = "$APPROVE_BLOCK" ] || fail "did not print the block back as it is: $out"
  [ "$(rows)" = 1 ] || fail "expected one row, got $(rows)"
  [ "$(curl_count)" = 2 ] || fail "asked Linear $(curl_count) times, not 2: $(curl_calls)"
  curl_calls | head -n 1 | grep -qF 'children' || fail "did not ask Linear for the card's sub-issues: $(curl_calls | head -n 1)"
  case $(changes_sent) in
    *'"id":"id-ABC-122"'*'"stateId":"s-todo"'*) ;;
    *) fail "did not move the card to Todo: $(changes_sent)" ;;
  esac
  [ "$(cat "$TMP/err")" = 'ABC-122 moved to Todo in Linear (it was Backlog)' ] ||
    fail "did not say the card moved: $(cat "$TMP/err")"
}

# In a team like PHY's, a card starts in Triage, and its first not-started
# status by place is Ready for Dev, whatever order Linear lists them in.
case_handoff_moves_a_triage_card_to_ready_for_dev_on_approval() {
  demo
  linear_for_moves "$(move_answer ABC-122 Triage "$PHY_STATUSES")" "$(moved_answer 'Ready for Dev' "$PHY_STATUSES")"
  out=$(hand "$APPROVE_BLOCK" 2>"$TMP/err") || fail "task handoff exited non-zero: $(cat "$TMP/err")"
  [ "$out" = "$APPROVE_BLOCK" ] || fail "did not print the block back as it is: $out"
  case $(changes_sent) in
    *'"stateId":"p-ready"'*) ;;
    *) fail "did not move the card to Ready for Dev: $(changes_sent)" ;;
  esac
  grep -qxF 'ABC-122 moved to Ready for Dev in Linear (it was Triage)' "$TMP/err" ||
    fail "did not say the card moved: $(cat "$TMP/err")"
}

# A sliced card's sub-issues move after it, each to its own team's first
# not-started status, and each change is read back.
case_handoff_moves_the_card_and_its_slices_on_approval() {
  demo
  linear_for_moves "$(move_answer ABC-122 Backlog '' "[$(move_card ABC-123 Backlog),$(move_card PHY-8 Backlog "$PHY_STATUSES")]")" \
    "$(moved_answer Todo)" "$(moved_answer Todo)" "$(moved_answer 'Ready for Dev' "$PHY_STATUSES")"
  out=$(hand "$APPROVE_BLOCK" 2>"$TMP/err") || fail "task handoff exited non-zero: $(cat "$TMP/err")"
  [ "$out" = "$APPROVE_BLOCK" ] || fail "did not print the block back as it is: $out"
  [ "$(curl_count)" = 4 ] || fail "asked Linear $(curl_count) times, not 4: $(curl_calls)"
  case $(changes_sent | tr '\n' ' ') in
    *'"id":"id-ABC-122"'*'"stateId":"s-todo"'*'"id":"id-ABC-123"'*'"stateId":"s-todo"'*'"id":"id-PHY-8"'*'"stateId":"p-ready"'*) ;;
    *) fail "did not move the card, then each sub-issue, to its team's first not-started status: $(changes_sent)" ;;
  esac
  [ "$(cat "$TMP/err")" = 'ABC-122 moved to Todo in Linear (it was Backlog)
ABC-123 moved to Todo in Linear (it was Backlog)
PHY-8 moved to Ready for Dev in Linear (it was Backlog)' ] || fail "did not say each card moved: $(cat "$TMP/err")"
}

# The rules of a move hold for each card on its own: one already there, one
# further along and one that is closed stay where they are, and the others
# still move.
case_handoff_moves_no_slice_back_on_approval() {
  demo
  linear_for_moves "$(move_answer ABC-122 Todo '' "[$(move_card ABC-123 Backlog),$(move_card ABC-124 'In Progress'),$(move_card ABC-125 Canceled)]")" \
    "$(moved_answer Todo)"
  out=$(hand "$APPROVE_BLOCK" 2>"$TMP/err") || fail "task handoff exited non-zero: $(cat "$TMP/err")"
  [ "$out" = "$APPROVE_BLOCK" ] || fail "did not print the block back as it is: $out"
  [ "$(curl_count)" = 2 ] || fail "asked Linear $(curl_count) times, not 2: $(curl_calls)"
  [ "$(changes_sent | grep -c '')" = 1 ] || fail "asked Linear for more than one change: $(changes_sent)"
  case $(changes_sent) in
    *'"id":"id-ABC-123"'*'"stateId":"s-todo"'*) ;;
    *) fail "did not move the sub-issue in Backlog to Todo: $(changes_sent)" ;;
  esac
  [ "$(cat "$TMP/err")" = 'ABC-122 is in Todo already
ABC-123 moved to Todo in Linear (it was Backlog)
ABC-124 stays in In Progress, which is past Todo: a card only moves forward
ABC-125 stays in Canceled, which is closed: a card that is done or canceled is never moved' ] ||
    fail "did not say what happened to each card: $(cat "$TMP/err")"
}

# A card that cannot be moved never costs the approval: it is recorded and
# printed, the command exits zero, and stderr says why the card was not moved.
case_handoff_records_the_approval_when_linear_is_out_of_reach() {
  demo
  linear_for_moves
  echo 6 > "$TMP/linear/exit"
  out=$(hand "$APPROVE_BLOCK" 2>"$TMP/err") || fail "task handoff exited non-zero: $(cat "$TMP/err")"
  [ "$out" = "$APPROVE_BLOCK" ] || fail "did not print the block back as it is: $out"
  [ "$(rows)" = 1 ] || fail "expected one row, got $(rows)"
  [ "$(cat "$TMP/err")" = 'ABC-122 was not moved in Linear: could not reach Linear (curl: (6) Could not resolve host: api.linear.app)' ] ||
    fail "did not say why the card was not moved: $(cat "$TMP/err")"
}

# When Linear refuses the changes, the note names each card that was not
# moved, and why.
case_handoff_records_the_approval_when_linear_refuses_the_moves() {
  demo
  linear_for_moves "$(move_answer ABC-122 Backlog '' "[$(move_card ABC-123 Backlog)]")" "$NO_WRITE" "$NO_WRITE"
  linear_status_at 2 400; linear_status_at 3 400
  out=$(hand "$APPROVE_BLOCK" 2>"$TMP/err") || fail "task handoff exited non-zero: $(cat "$TMP/err")"
  [ "$out" = "$APPROVE_BLOCK" ] || fail "did not print the block back as it is: $out"
  [ "$(rows)" = 1 ] || fail "expected one row, got $(rows)"
  [ "$(curl_count)" = 3 ] || fail "did not try each card: asked Linear $(curl_count) times, not 3: $(curl_calls)"
  [ "$(cat "$TMP/err")" = 'ABC-122 was not moved in Linear: Linear answered with an error: Invalid scope: `write` required
ABC-123 was not moved in Linear: Linear answered with an error: Invalid scope: `write` required' ] ||
    fail "did not name each card that was not moved, and why: $(cat "$TMP/err")"
}

# Each card the approval could not move is kept in its row's flags, after any
# the agent gave, so task log shows it once the tab that said so has gone. A
# card that moved is not, the block printed is still the one given, and an
# approval that moves every card keeps no flags.
case_handoff_keeps_the_cards_not_moved_in_the_log() {
  demo
  linear_for_moves "$(move_answer ABC-122 Backlog '' "[$(move_card ABC-123 Backlog),$(move_card ABC-124 Backlog)]")" \
    "$NO_WRITE" "$(moved_answer Todo)" "$NO_WRITE" "$(move_answer ABC-122 Backlog)" "$(moved_answer Todo)"
  linear_status_at 2 400; linear_status_at 4 400
  local block="$APPROVE_BLOCK
flags: The human asked for no slices."
  out=$(hand "$block" 2>"$TMP/err") || fail "task handoff exited non-zero: $(cat "$TMP/err")"
  [ "$out" = "$block" ] || fail "did not print the block back as it is: $out"
  local no='was not moved in Linear: Linear answered with an error: Invalid scope: `write` required'
  [ "$(cat "$TMP/err")" = "ABC-122 $no
ABC-123 moved to Todo in Linear (it was Backlog)
ABC-124 $no" ] || fail "did not say what happened to each card: $(cat "$TMP/err")"
  local kept="The human asked for no slices.; ABC-122 $no; ABC-124 $no"
  [ "$(q 'select flags from handoffs')" = "$kept" ] || fail "did not keep the cards not moved: $(q 'select flags from handoffs')"
  out=$(hand "$APPROVE_BLOCK" 2>"$TMP/err") || fail "task handoff exited non-zero: $(cat "$TMP/err")"
  [ "$out" = "$APPROVE_BLOCK" ] || fail "did not print the second block back as it is: $out"
  [ "$(rows)" = 2 ] || fail "expected two rows, got $(rows)"
  [ "$(q 'select count(*) from handoffs where id = 2 and flags is null')" = 1 ] ||
    fail "kept flags for an approval that moved every card: $(q 'select flags from handoffs where id = 2')"
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero: $out"
  printf '%s\n' "$out" | sed -n 2p | grep -Eq '  breakdown  done, then start$' ||
    fail "the log does not show the approval: $out"
  [ "$(printf '%s\n' "$out" | sed -n 4p)" = "    flags: $kept" ] ||
    fail "the log does not show the cards not moved under the approval: $out"
  [ "$(printf '%s\n' "$out" | grep -c 'flags:')" = 1 ] || fail "the log shows flags for the second approval: $out"
}

# Only the approval moves the card: asking for it, the human's answer and a
# breakdown that fails ask Linear nothing.
case_handoff_moves_the_card_only_on_approval() {
  demo
  linear_for_moves "$(move_answer ABC-122 Backlog)" "$(moved_answer Todo)"
  local block
  for block in 'step: breakdown
status: needs-human
question: Approve ABC-122 as specified, planned and broken down?
options: approve | change breakdown | change plan | change specification' 'step: breakdown
status: answered
answer: approve' 'step: breakdown
status: failed
reason: Could not create the sub-issues.'; do
    hand "$block" >/dev/null 2>"$TMP/err" || fail "task handoff refused the block: $block: $(cat "$TMP/err")"
    [ ! -s "$TMP/err" ] || fail "said something on stderr for: $block: $(cat "$TMP/err")"
  done
  [ "$(rows)" = 3 ] || fail "expected three rows, got $(rows)"
  [ "$(curl_count)" = 0 ] || fail "asked Linear: $(curl_calls)"
}

# Recording the approval puts no write-up session away, for a card of one
# piece or a sliced one: `task start` does, once the build tab is open. So it
# asks neither herdr-core nor the app anything.
case_handoff_approval_puts_nothing_away() {
  demo
  stub_core
  : > "$TMP/herdr-calls.log"
  local block
  for block in "$APPROVE_BLOCK" 'step: breakdown
status: done
next: start
summary: Approved, and sliced into ABC-123 and ABC-124; ABC-123 is first.'; do
    hand "$block" >/dev/null 2>"$TMP/err" || fail "task handoff refused the approval: $(cat "$TMP/err")"
  done
  [ "$(rows)" = 2 ] || fail "expected two rows, got $(rows)"
  [ ! -s "$TMP/hc-calls.log" ] || fail "asked herdr-core something: $(hc_calls)"
  [ ! -s "$TMP/herdr-calls.log" ] || fail "asked the app something: $(cat "$TMP/herdr-calls.log")"
}

# The step after breakdown is called start, as the row `ocnus task start`
# records is. Breakdown hands on to it, but only that command records it.
case_handoff_takes_start_only_as_next() {
  demo
  refused 'step: start
status: done
next: build
summary: Started.' 'ocnus task start'
  refused 'step: start
status: failed
reason: Could not start.' 'ocnus task start'
  hand 'step: breakdown
status: done
next: start
summary: Approved as one piece.' >/dev/null 2>&1 || fail "task handoff refused breakdown with next: start"
  [ "$(q "select step || '|' || status || '|' || next from handoffs")" = 'breakdown|done|start' ] ||
    fail "wrong row: $(q 'select * from handoffs')"
}

# --- the card moves when built and reviewed, by its team's map --------------

BUILT_BLOCK='step: build
status: done
next: review
summary: Built the export.'
REVIEWED_BLOCK='step: review
status: done
next: pr
summary: Every Done when item is met.'

# With built and reviewed mapped, the build step's done hand-off moves the
# card to the status the map names for built, and the review step's to the
# one for reviewed, each by its name. The block is printed as it is, on
# stdout, what happened to the card goes to stderr, and a card that moved
# adds nothing to the row's flags.
case_handoff_moves_the_card_when_built_and_reviewed_by_its_teams_map() {
  demo
  team_map ABC built 'Code Review' reviewed QA
  linear_for_moves "$(move_answer ABC-122 'In Progress' "$LONG_STATUSES")" "$(moved_answer 'Code Review' "$LONG_STATUSES")" \
    "$(move_answer ABC-122 'Code Review' "$LONG_STATUSES")" "$(moved_answer QA "$LONG_STATUSES")"
  out=$(hand "$BUILT_BLOCK" 2>"$TMP/err") || fail "task handoff exited non-zero for the build step: $(cat "$TMP/err")"
  [ "$out" = "$BUILT_BLOCK" ] || fail "did not print the build step's block back as it is: $out"
  [ "$(cat "$TMP/err")" = 'ABC-122 moved to Code Review in Linear (it was In Progress)' ] ||
    fail "did not say the card moved to Code Review: $(cat "$TMP/err")"
  out=$(hand "$REVIEWED_BLOCK" 2>"$TMP/err") || fail "task handoff exited non-zero for the review step: $(cat "$TMP/err")"
  [ "$out" = "$REVIEWED_BLOCK" ] || fail "did not print the review step's block back as it is: $out"
  [ "$(cat "$TMP/err")" = 'ABC-122 moved to QA in Linear (it was Code Review)' ] ||
    fail "did not say the card moved to QA: $(cat "$TMP/err")"
  [ "$(rows)" = 2 ] || fail "expected two rows, got $(rows)"
  [ "$(curl_count)" = 4 ] || fail "asked Linear $(curl_count) times, not 4: $(curl_calls)"
  case $(changes_sent | tr '\n' ' ') in
    *'"id":"id-ABC-122"'*'"stateId":"l-review"'*'"id":"id-ABC-122"'*'"stateId":"l-qa"'*) ;;
    *) fail "did not move the card to Code Review, then QA: $(changes_sent)" ;;
  esac
  [ "$(q 'select count(*) from handoffs where flags is null')" = 2 ] || fail "kept flags for a card that moved: $(q 'select flags from handoffs')"
}

# A name the team no longer has moves nothing: the card stays where it is,
# the hand-off is still recorded, and the note naming the name is kept on
# the row's flags, after any the agent gave, so task log shows it once the
# tab that said so has gone.
case_handoff_keeps_a_name_the_team_lacks_in_the_log() {
  demo
  team_map ABC built QA
  linear_for_moves "$(move_answer ABC-122 'In Progress')" "$(moved_answer 'In Review')"
  local block="$BUILT_BLOCK
flags: The export is slow on big orders." no='ABC-122 was not moved in Linear: team ABC has no status named QA, which its map names for built'
  out=$(hand "$block" 2>"$TMP/err") || fail "task handoff exited non-zero: $(cat "$TMP/err")"
  [ "$out" = "$block" ] || fail "did not print the block back as it is: $out"
  [ "$(rows)" = 1 ] || fail "expected one row, got $(rows)"
  [ "$(cat "$TMP/err")" = "$no" ] || fail "did not say which name the team lacks: $(cat "$TMP/err")"
  [ -z "$(changes_sent)" ] || fail "asked Linear to change the card: $(changes_sent)"
  [ "$(q 'select flags from handoffs')" = "The export is slow on big orders.; $no" ] ||
    fail "did not keep the note on the row's flags: $(q 'select flags from handoffs')"
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero: $out"
  case $out in *"    flags: The export is slow on big orders.; $no"*) ;; *) fail "the log does not show the note: $out" ;; esac
}

# A team with no map, a map for another team or for another move, a move
# mapped to leave, and a review step that sends the work back, move no card
# at the build step's or the review step's hand-off, and ask Linear nothing,
# as before. So does a settings file that names no "teams", though it is not
# JSON and the machine has no jq to read it with. Nothing is said, but that
# the card stays where it is at leave, and nothing is kept on the rows'
# flags.
case_handoff_moves_nothing_when_built_and_reviewed_are_not_mapped() {
  demo
  linear_for_moves "$(move_answer ABC-122 'In Progress')" "$(moved_answer 'In Review')"
  local block
  for block in "$BUILT_BLOCK" "$REVIEWED_BLOCK"; do
    hand "$block" >/dev/null 2>"$TMP/err" || fail "task handoff refused the block with no map: $block: $(cat "$TMP/err")"
    [ ! -s "$TMP/err" ] || fail "said something on stderr with no map, for: $block: $(cat "$TMP/err")"
  done
  mkdir -p "$HOME/.config/ocnus"
  printf '{"archive": \n' > "$HOME/.config/ocnus/settings.json"
  hide_cmd jq
  for block in "$BUILT_BLOCK" "$REVIEWED_BLOCK"; do
    hand "$block" >/dev/null 2>"$TMP/err" || fail "task handoff refused the block with no jq: $block: $(cat "$TMP/err")"
    [ ! -s "$TMP/err" ] || fail "said something on stderr with no \"teams\" and no jq, for: $block: $(cat "$TMP/err")"
  done
  export PATH=$TMP/bin:/usr/bin:/bin
  rm -f "$HOME/.config/ocnus/settings.json"
  team_map XYZ built QA reviewed QA
  team_map ABC prs-open QA
  for block in "$BUILT_BLOCK" "$REVIEWED_BLOCK"; do
    hand "$block" >/dev/null 2>"$TMP/err" || fail "task handoff refused the block with another map: $block: $(cat "$TMP/err")"
    [ ! -s "$TMP/err" ] || fail "said something on stderr with another map, for: $block: $(cat "$TMP/err")"
  done
  team_map ABC reviewed QA
  hand 'step: review
status: done
next: build
summary: The CSV has no header row.' >/dev/null 2>"$TMP/err" || fail "task handoff refused the review that sends the work back: $(cat "$TMP/err")"
  [ ! -s "$TMP/err" ] || fail "said something on stderr for the review that sends the work back: $(cat "$TMP/err")"
  team_map ABC built leave
  hand "$BUILT_BLOCK" >/dev/null 2>"$TMP/err" || fail "task handoff refused the block with built on leave: $(cat "$TMP/err")"
  [ "$(cat "$TMP/err")" = "ABC-122 stays where it is: team ABC's map leaves it there at built" ] ||
    fail "did not say the card stays where it is at leave: $(cat "$TMP/err")"
  [ "$(rows)" = 8 ] || fail "expected eight rows, got $(rows)"
  [ "$(curl_count)" = 0 ] || fail "asked Linear: $(curl_calls)"
  [ "$(q 'select count(*) from handoffs where flags is null')" = 8 ] || fail "kept flags: $(q 'select flags from handoffs')"
}

# --- the card moves when the write-up asks for approval, by its team's map --

ASK_BLOCK='step: breakdown
status: needs-human
question: Approve ABC-122 as specified, planned and broken down?
options: approve | change breakdown | change plan | change specification'
QUICK_ASK_BLOCK='step: quick
status: needs-human
question: Approve ABC-122 and start it now?
options: approve and start | take the full write-up instead | change something'

# With written-up mapped, breakdown's approval ask moves the card to the
# status the map names, by its name, and the card alone: it has no
# sub-issues yet. The block is printed as it is, on stdout, what happened to
# the card goes to stderr, and a card that moved adds nothing to the row's
# flags. The quick step's ask is an approval ask too, and moves the card the
# same way. The human's answer, a question that asks for no approval, and
# another step's question move nothing, and ask Linear nothing. An ask never
# takes a card back from a status further along, and never moves a card that
# is closed: each stays where it is, and the hand-off says so.
case_handoff_moves_the_card_when_the_write_up_asks_for_approval() {
  demo
  team_map ABC written-up 'Needs Approval'
  linear_for_moves "$(move_answer ABC-122 Backlog "$GATED_STATUSES")" "$(moved_answer 'Needs Approval' "$GATED_STATUSES")" \
    "$(move_answer ABC-122 'Needs Approval' "$GATED_STATUSES")" \
    "$(move_answer ABC-122 'In Progress' "$GATED_STATUSES")" "$(move_answer ABC-122 Done "$GATED_STATUSES")"
  out=$(hand "$ASK_BLOCK" 2>"$TMP/err") || fail "task handoff exited non-zero for the approval ask: $(cat "$TMP/err")"
  [ "$out" = "$ASK_BLOCK" ] || fail "did not print the block back as it is: $out"
  [ "$(cat "$TMP/err")" = 'ABC-122 moved to Needs Approval in Linear (it was Backlog)' ] ||
    fail "did not say the card moved to Needs Approval: $(cat "$TMP/err")"
  [ "$(curl_count)" = 2 ] || fail "asked Linear $(curl_count) times, not 2: $(curl_calls)"
  ! curl_calls | head -n 1 | grep -qF 'children' || fail "asked Linear for sub-issues the card does not have yet: $(curl_calls | head -n 1)"
  case $(changes_sent) in
    *'"id":"id-ABC-122"'*'"stateId":"g-approval"'*) ;;
    *) fail "did not move the card to Needs Approval: $(changes_sent)" ;;
  esac
  local block
  for block in 'step: breakdown
status: answered
answer: change the plan' 'step: breakdown
status: needs-human
question: Cut ABC-122 into two slices or three?
options: two slices | three slices' 'step: define
status: needs-human
question: Approve the type feat for ABC-122?
options: approve | fix | chore'; do
    hand "$block" >/dev/null 2>"$TMP/err" || fail "task handoff refused the block: $block: $(cat "$TMP/err")"
    [ ! -s "$TMP/err" ] || fail "said something on stderr for: $block: $(cat "$TMP/err")"
  done
  [ "$(curl_count)" = 2 ] || fail "asked Linear for a hand-off that asks for no approval: $(curl_calls)"
  out=$(hand "$QUICK_ASK_BLOCK" 2>"$TMP/err") || fail "task handoff exited non-zero for the quick step's ask: $(cat "$TMP/err")"
  [ "$out" = "$QUICK_ASK_BLOCK" ] || fail "did not print the quick step's block back as it is: $out"
  [ "$(cat "$TMP/err")" = 'ABC-122 is in Needs Approval already' ] ||
    fail "did not say the card is in Needs Approval already at the quick step's ask: $(cat "$TMP/err")"
  [ "$(curl_count)" = 3 ] || fail "asked Linear $(curl_count) times, not 3: $(curl_calls)"
  # An ask never takes a card back, and never moves one that is closed.
  hand "$ASK_BLOCK" >/dev/null 2>"$TMP/err" || fail "task handoff exited non-zero for a card that is further along: $(cat "$TMP/err")"
  [ "$(cat "$TMP/err")" = 'ABC-122 stays in In Progress, which is past Needs Approval: a card only moves forward' ] ||
    fail "did not say the card stays in In Progress: $(cat "$TMP/err")"
  hand "$ASK_BLOCK" >/dev/null 2>"$TMP/err" || fail "task handoff exited non-zero for a card that is done: $(cat "$TMP/err")"
  [ "$(cat "$TMP/err")" = 'ABC-122 stays in Done, which is closed: a card that is done or canceled is never moved' ] ||
    fail "did not say the card stays in Done: $(cat "$TMP/err")"
  [ "$(curl_count)" = 5 ] || fail "asked Linear $(curl_count) times, not 5: $(curl_calls)"
  [ "$(changes_sent | grep -c '')" = 1 ] || fail "asked Linear to take a card back, or to move a closed one: $(changes_sent)"
  [ "$(rows)" = 7 ] || fail "expected seven rows, got $(rows)"
  [ "$(q 'select count(*) from handoffs where flags is null')" = 7 ] || fail "kept flags for a card that moved or stays: $(q 'select flags from handoffs')"
}

# A team with no map, a map for another team or for another move, and
# written-up mapped to leave, move no card at the approval ask and ask Linear
# nothing; at leave the hand-off says the card stays where it is. A name the
# team no longer has moves nothing either: the ask is still recorded, and
# the note naming the name is kept on the row's flags, which a needs-human
# block has none of its own, so task log shows it.
case_handoff_moves_nothing_at_the_approval_ask_without_a_status_to_go_to() {
  demo
  linear_for_moves "$(move_answer ABC-122 Backlog)" "$(moved_answer Todo)"
  hand "$ASK_BLOCK" >/dev/null 2>"$TMP/err" || fail "task handoff refused the ask with no map: $(cat "$TMP/err")"
  [ ! -s "$TMP/err" ] || fail "said something on stderr with no map: $(cat "$TMP/err")"
  team_map XYZ written-up 'Needs Approval'
  team_map ABC approved leave built QA
  hand "$ASK_BLOCK" >/dev/null 2>"$TMP/err" || fail "task handoff refused the ask with another map: $(cat "$TMP/err")"
  [ ! -s "$TMP/err" ] || fail "said something on stderr with another map: $(cat "$TMP/err")"
  team_map ABC written-up leave
  hand "$ASK_BLOCK" >/dev/null 2>"$TMP/err" || fail "task handoff refused the ask with written-up on leave: $(cat "$TMP/err")"
  [ "$(cat "$TMP/err")" = "ABC-122 stays where it is: team ABC's map leaves it there at written-up" ] ||
    fail "did not say the card stays where it is at leave: $(cat "$TMP/err")"
  [ "$(curl_count)" = 0 ] || fail "asked Linear: $(curl_calls)"
  [ "$(q 'select count(*) from handoffs where flags is null')" = 3 ] || fail "kept flags: $(q 'select flags from handoffs')"
  team_map ABC written-up 'Needs Approval'
  local no='ABC-122 was not moved in Linear: team ABC has no status named Needs Approval, which its map names for written-up'
  out=$(hand "$ASK_BLOCK" 2>"$TMP/err") || fail "task handoff exited non-zero for a name the team lacks: $(cat "$TMP/err")"
  [ "$out" = "$ASK_BLOCK" ] || fail "did not print the block back as it is: $out"
  [ "$(cat "$TMP/err")" = "$no" ] || fail "did not say which name the team lacks: $(cat "$TMP/err")"
  [ "$(curl_count)" = 1 ] || fail "asked Linear $(curl_count) times, not 1: $(curl_calls)"
  [ -z "$(changes_sent)" ] || fail "asked Linear to change the card: $(changes_sent)"
  [ "$(q 'select flags from handoffs where id = 4')" = "$no" ] || fail "did not keep the note on the row's flags: $(q 'select flags from handoffs where id = 4')"
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero: $out"
  case $out in *"    flags: $no"*) ;; *) fail "the log does not show the note: $out" ;; esac
}

# --- the approval moves the card and its slices by their teams' maps --------

# With approved mapped to Ready for Dev, recording the approval moves the
# card there, by its name, and each sub-issue by its own team's map: one of a
# team with no map goes to its team's first not-started status. With approved
# mapped to leave, the card stays where it is, the hand-off says so, and
# nothing is kept on the row's flags. A name the team no longer has moves
# nothing, and is kept on the row's flags as any card not moved is.
case_handoff_moves_the_card_on_approval_by_its_teams_map() {
  demo
  team_map ABC approved 'Ready for Dev'
  linear_for_moves "$(move_answer ABC-122 'Needs Approval' "$GATED_STATUSES" "[$(move_card PHY-8 Backlog "$PHY_STATUSES")]")" \
    "$(moved_answer 'Ready for Dev' "$GATED_STATUSES")" "$(moved_answer 'Ready for Dev' "$PHY_STATUSES")" \
    "$(move_answer ABC-122 Backlog)" "$(move_answer ABC-122 Backlog)"
  out=$(hand "$APPROVE_BLOCK" 2>"$TMP/err") || fail "task handoff exited non-zero: $(cat "$TMP/err")"
  [ "$out" = "$APPROVE_BLOCK" ] || fail "did not print the block back as it is: $out"
  [ "$(cat "$TMP/err")" = 'ABC-122 moved to Ready for Dev in Linear (it was Needs Approval)
PHY-8 moved to Ready for Dev in Linear (it was Backlog)' ] || fail "did not say where each card moved: $(cat "$TMP/err")"
  case $(changes_sent | tr '\n' ' ') in
    *'"id":"id-ABC-122"'*'"stateId":"g-ready"'*'"id":"id-PHY-8"'*'"stateId":"p-ready"'*) ;;
    *) fail "did not move the card to Ready for Dev, then its sub-issue by its own team: $(changes_sent)" ;;
  esac
  [ "$(curl_count)" = 3 ] || fail "asked Linear $(curl_count) times, not 3: $(curl_calls)"
  team_map ABC approved leave
  out=$(hand "$APPROVE_BLOCK" 2>"$TMP/err") || fail "task handoff exited non-zero with approved on leave: $(cat "$TMP/err")"
  [ "$(cat "$TMP/err")" = "ABC-122 stays where it is: team ABC's map leaves it there at approved" ] ||
    fail "did not say the card stays where it is at leave: $(cat "$TMP/err")"
  [ "$(changes_sent | grep -c '')" = 2 ] || fail "asked Linear to change the card on leave: $(changes_sent)"
  [ "$(q 'select count(*) from handoffs where flags is null')" = 2 ] || fail "kept flags: $(q 'select flags from handoffs')"
  team_map ABC approved QA
  local no='ABC-122 was not moved in Linear: team ABC has no status named QA, which its map names for approved'
  out=$(hand "$APPROVE_BLOCK" 2>"$TMP/err") || fail "task handoff exited non-zero for a name the team lacks: $(cat "$TMP/err")"
  [ "$(cat "$TMP/err")" = "$no" ] || fail "did not say which name the team lacks: $(cat "$TMP/err")"
  [ "$(changes_sent | grep -c '')" = 2 ] || fail "asked Linear to change the card for a name its team lacks: $(changes_sent)"
  [ "$(q 'select flags from handoffs where id = 3')" = "$no" ] || fail "did not keep the note on the row's flags: $(q 'select flags from handoffs where id = 3')"
}

# --- an approval by the setting ---------------------------------------------

# Breakdown's approval when the setting gave it, with the breakdown approval
# off: no one was asked, so there is no needs-human or answered row, and the
# block says so in its approved line.
SETTING_BLOCK='step: breakdown
status: done
next: start
summary: Approved by the setting, with the breakdown approval off, to start now. One piece.
approved: setting'
# The line task log prints under the row it is on.
SETTING_LINE='    approved: by the setting (ocnus approval --breakdown off), not the human'

# Does the log in $out have the setting's approval line, as it is?
log_has_setting_line() {
  printf '%s\n' "$out" | grep -qxF -- "$SETTING_LINE" || fail "the log does not show the setting's approval: $out"
}

approval_off() { "$E" approval --breakdown off >/dev/null || fail "could not turn the breakdown approval off"; }
# Define's and plan's hand-offs for ABC-122, before breakdown's.
write_up_rows() {
  hand "$DONE_BLOCK" >/dev/null || fail "task handoff refused define's block"
  hand 'step: plan
status: done
next: breakdown
summary: Appended the Plan.' >/dev/null || fail "task handoff refused plan's block"
}

# With the breakdown approval off, breakdown's approval says the setting gave
# it. task log shows it as the one breakdown row, with a line under it saying
# so, and --json carries it on that step. It moves the card and its slices as
# the human's approval does.
case_handoff_records_the_settings_approval() {
  demo
  approval_off
  linear_for_moves "$(move_answer ABC-122 Backlog '' "[$(move_card ABC-123 Backlog),$(move_card PHY-8 Backlog "$PHY_STATUSES")]")" \
    "$(moved_answer Todo)" "$(moved_answer Todo)" "$(moved_answer 'Ready for Dev' "$PHY_STATUSES")"
  write_up_rows
  out=$(hand "$SETTING_BLOCK" 2>"$TMP/err") || fail "task handoff refused the setting's approval: $(cat "$TMP/err")"
  [ "$out" = "$SETTING_BLOCK" ] || fail "did not print the block back as it is: $out"
  [ "$(rows)" = 3 ] || fail "expected three rows, got $(rows)"
  [ "$(q "select step || '|' || approved from handoffs where approved is not null")" = 'breakdown|setting' ] ||
    fail "did not keep the approved line on breakdown's row alone: $(q 'select step, approved from handoffs')"
  case $(changes_sent | tr '\n' ' ') in
    *'"id":"id-ABC-122"'*'"stateId":"s-todo"'*'"id":"id-ABC-123"'*'"stateId":"s-todo"'*'"id":"id-PHY-8"'*'"stateId":"p-ready"'*) ;;
    *) fail "did not move the card, then each sub-issue, to its team's first not-started status: $(changes_sent)" ;;
  esac
  [ "$(cat "$TMP/err")" = 'ABC-122 moved to Todo in Linear (it was Backlog)
ABC-123 moved to Todo in Linear (it was Backlog)
PHY-8 moved to Ready for Dev in Linear (it was Backlog)' ] || fail "did not say each card moved: $(cat "$TMP/err")"

  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero: $out"
  [ "$(printf '%s\n' "$out" | grep -c '  breakdown  ')" = 1 ] || fail "the log does not have one breakdown row: $out"
  log_has '  breakdown  done, then start +[0-9]+s$'
  case $out in *needs-human* | *answered*) fail "the log shows a question or an answer for the approval: $out" ;; esac
  # The approved line comes under the breakdown row, after its summary, and
  # the last line says what the card's agents used.
  [ "$(printf '%s\n' "$out" | tail -n 3)" = "    summary: Approved by the setting, with the breakdown approval off, to start now. One piece.
$SETTING_LINE
    tokens: not recorded for this card" ] || fail "the log does not end with the setting's approval under the breakdown row: $out"
  [ "$(printf '%s\n' "$out" | grep -c 'approved:')" = 1 ] || fail "the log shows an approved line on another row: $out"

  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero: $out"
  j_is '.steps | length' 3
  j_is '.steps[2].step' breakdown; j_is '.steps[2].approved' setting
  j_is '.steps[0].approved' null; j_is '.steps[1].approved' null
  j_is '[.steps[] | has("approved")] | all' true
}

# The setting counts as it is when breakdown hands off, not when the card was
# started: turned off after define and plan were recorded, it approves the
# card. Before it was turned off, the same block was refused.
case_handoff_takes_the_settings_approval_once_it_is_turned_off() {
  demo
  write_up_rows
  if out=$(hand "$SETTING_BLOCK" 2>&1); then fail "took the setting's approval while the approval is on"; fi
  [ "$(rows)" = 2 ] || fail "recorded the refused approval: $(rows) rows"
  approval_off
  out=$(hand "$SETTING_BLOCK" 2>"$TMP/err") || fail "task handoff refused the setting's approval once it was off: $(cat "$TMP/err")"
  [ "$out" = "$SETTING_BLOCK" ] || fail "did not print the block back as it is: $out"
  [ "$(q "select step || '|' || status || '|' || next || '|' || approved from handoffs where id = 3")" = 'breakdown|done|start|setting' ] ||
    fail "wrong row: $(q 'select * from handoffs')"
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero: $out"
  log_has_setting_line
}

# A store made before the approved line has no column for it. task log still
# reads it, the same when it cannot write to it, as a worktree's copy opens
# it, and changes nothing. The next block recorded adds the column, and the
# log shows the rows from before and after.
case_log_reads_a_store_from_before_the_approved_line() {
  demo
  sqlite3 -init /dev/null "$(STORE)" 'create table handoffs (
    id integer primary key, at text not null, space text not null,
    card text not null, step text not null, status text not null,
    next text, summary text, flags text, question text, options text,
    answer text, reason text);' || fail "could not make a store as it was before"
  put 2026-01-01T10:00:00Z define done plan
  put 2026-01-01T10:00:50Z plan done breakdown
  chmod 444 "$(STORE)"
  local sum
  sum=$(cksum < "$(STORE)")
  out=$("$E" task log demo ABC-122) || fail "task log failed on a store from before: $out"
  log_has '^2026-01-01T10:00:00Z  define +done, then plan$'
  log_has '^2026-01-01T10:00:50Z  plan +done, then breakdown +50s$'
  case $out in *approved:*) fail "the log shows an approval nothing recorded: $out" ;; esac
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json failed on a store from before: $out"
  j_is '.steps | length' 2; j_is '.steps[1].approved' null
  # Nor has it a sessions table: the card's sessions are an empty list.
  j_is '.sessions | tojson' '[]'
  j_is '[.steps[] | has("approved")] | all' true
  out=$("$E" task log demo --json) || fail "task log --json with no card failed on a store from before: $out"
  j_is '.cards[0].step' plan
  [ "$(cksum < "$(STORE)")" = "$sum" ] || fail "task log changed a store from before"
  chmod 644 "$(STORE)"
  [ "$(q "select count(*) from pragma_table_info('handoffs') where name = 'approved'")" = 0 ] ||
    fail "task log added the column"

  approval_off
  out=$(hand "$SETTING_BLOCK" 2>"$TMP/err") || fail "task handoff refused a block for a store from before: $(cat "$TMP/err")"
  [ "$out" = "$SETTING_BLOCK" ] || fail "did not print the block back as it is: $out"
  [ "$(rows)" = 3 ] || fail "expected the two rows from before and one more, got $(rows)"
  [ "$(q "select step || '|' || approved from handoffs where id = 3")" = 'breakdown|setting' ] ||
    fail "did not record the approved line: $(q 'select * from handoffs')"
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero once the column was added: $out"
  log_has '^2026-01-01T10:00:00Z  define +done, then plan$'
  log_has '^2026-01-01T10:00:50Z  plan +done, then breakdown +50s$'
  log_has '  breakdown  done, then start '
  log_has_setting_line
  # A block with no approved line is taken as before.
  hand "$DONE_BLOCK" >/dev/null || fail "task handoff refused a block with no approved line"
  [ "$(rows)" = 4 ] || fail "expected four rows, got $(rows)"
}

# The setting approves a card only while the breakdown approval is off: with
# no settings file, with the approval on and with a file that is not valid
# settings, the block is refused, saying the human approves the card, and
# nothing is recorded.
case_handoff_refuses_the_settings_approval_while_the_approval_is_on() {
  demo
  local settings=$HOME/.config/ocnus/settings.json
  rm -f "$settings"
  refused "$SETTING_BLOCK" 'the breakdown approval is on'
  refused "$SETTING_BLOCK" 'the human approves the card'
  printf '{"approval": {"breakdown": true}}\n' > "$settings"
  refused "$SETTING_BLOCK" 'the breakdown approval is on'
  refused "$SETTING_BLOCK" 'the human approves the card'
  printf '{"approval": {"breakdown": false}\n' > "$settings"
  refused "$SETTING_BLOCK" "$settings is not valid settings"
  refused "$SETTING_BLOCK" 'the human approves the card'
  printf '{"approval": {"breakdown": "off"}}\n' > "$settings"
  refused "$SETTING_BLOCK" 'the human approves the card'
  # Once the file is valid with the approval off, it is taken.
  printf '{"approval": {"breakdown": false}}\n' > "$settings"
  hand "$SETTING_BLOCK" >/dev/null 2>&1 || fail "task handoff refused the setting's approval with the approval off"
  [ "$(rows)" = 1 ] || fail "expected one row, got $(rows)"
}

# Only breakdown's done block with start next says the setting approved the
# card, and only as `approved: setting`. Anywhere else the line is refused,
# with the approval off, saying the human approves the card, and nothing is
# recorded.
case_handoff_refuses_the_approved_line_anywhere_else() {
  demo
  approval_off
  local block
  for block in "$DONE_BLOCK
approved: setting" 'step: plan
status: done
next: breakdown
summary: Appended the Plan.
approved: setting' 'step: breakdown
status: needs-human
question: Approve ABC-122 as specified, planned and broken down, and start its build phase?
options: approve | change breakdown | change plan | change specification
approved: setting' 'step: breakdown
status: answered
answer: approve
approved: setting' 'step: breakdown
status: failed
reason: Could not create the sub-issues.
approved: setting' 'step: breakdown
status: done
next: build
summary: Approved as one piece.
approved: setting'; do
    refused "$block" "'approved:' goes only on breakdown's done block with next: start"
    refused "$block" 'the human approves the card'
  done
  for block in 'human' 'Setting' 'the setting'; do
    refused "step: breakdown
status: done
next: start
summary: Approved as one piece.
approved: $block" "'approved:' can only be 'setting'"
  done
  refused 'step: breakdown
status: done
next: start
summary: Approved as one piece.
approved: human' 'the human approves the card'
}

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

# Put a row for a card of demo straight into the store at a set time. The
# store has to exist first, so each case that uses this records one row for
# another card.
#   put_for <card> <time> <step> <status> [<next>] [<answer>]
put_for() {
  q "insert into handoffs (at, space, card, step, status, next, answer)
     values ('$2', 'demo', '$1', '$3', '$4', nullif('${5:-}', ''), nullif('${6:-}', ''));"
}
# The same, for ABC-122.
#   put <time> <step> <status> [<next>] [<answer>]
put() { put_for ABC-122 "$@"; }
# A write-up whose breakdown asked the human, who asked for a change to the
# Specification, so define and plan ran again.
seven_rows() {
  put 2026-01-01T10:00:00Z new done define
  put 2026-01-01T10:00:50Z define done plan
  put 2026-01-01T10:02:34Z plan done breakdown
  put 2026-01-01T10:02:39Z breakdown needs-human
  put 2026-01-01T10:09:43Z breakdown answered '' 'change specification'
  put 2026-01-01T10:10:03Z define done plan
  put 2026-01-01T11:12:03Z plan done breakdown
}
make_store() { printf '%s\n' "$DONE_BLOCK" | "$E" task handoff demo ABC-1 >/dev/null; }
# Does the log in $out have a line matching the extended regex in $1?
log_has() { printf '%s\n' "$out" | grep -Eq -- "$1" || fail "the log has no line like '$1': $out"; }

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
  j .waiting | grep -Eq '^waiting on the human for 2m [0-5][0-9]s$' || fail "wrong waiting line: $(j .waiting)"
  j_is '.steps[1].question' 'Approve?'
}

# --- the view as JSON, for Herdr --------------------------------------------

# Read one value out of the JSON in $out.
j() { printf '%s' "$out" | jq -r "$1"; }
# The value at jq path $1 must be $2.
j_is() { [ "$(j "$1")" = "$2" ] || fail "$1 is '$(j "$1")', not '$2'"; }

case_log_json_is_the_same_view_on_one_line() {
  demo; make_store; seven_rows
  out=$("$E" task log demo abc-122 --json) || fail "task log --json exited non-zero"
  [ "$(printf '%s\n' "$out" | wc -l | tr -d ' ')" = 1 ] || fail "not one line: $out"
  printf '%s' "$out" | jq -e . >/dev/null || fail "not JSON: $out"
  j_is .space demo; j_is .card ABC-122; j_is '.steps | length' 7
  # Every label and time is worked out already: the reader formats nothing.
  j_is '.steps[0].label' started;                      j_is '.steps[0].took' '';  j_is '.steps[0].kind' start
  j_is '.steps[1].label' 'define done';                j_is '.steps[1].took' 50s; j_is '.steps[1].seconds' 50
  # Each step names its step.
  j_is '.steps[1].step' define
  j_is '.steps[2].took' '1m 44s'
  j_is '.steps[3].label' 'breakdown asked a question'; j_is '.steps[3].took' 5s
  j_is '.steps[4].label' answered;                     j_is '.steps[4].took' 'waited 7m 04s'
  j_is '.steps[4].kind' wait;                          j_is '.steps[4].answer' 'change specification'
  j_is '.steps[0].short' '';  j_is '.steps[1].short' 50s;  j_is '.steps[4].short' '7m 04s'
  j_is '.steps[5].took' 20s;                           j_is '.steps[5].kind' step
  j_is '.steps[6].took' '1h 02m';                      j_is '.steps[6].next' breakdown
  j_is .state 'plan done, then breakdown';             j_is .waiting null
  j_is 'has("waiting")' true;                          j_is .run 1
  # And it says what the plain log says.
  text=$("$E" task log demo ABC-122)
  for i in 1 2 3 4 5 6; do
    took=$(j ".steps[$i].took")
    case $text in *"$took"*) ;; *) fail "the plain log does not show '$took': $text" ;; esac
  done
}

case_log_json_with_nothing_recorded() {
  demo
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero with no store"
  none=$out
  # An empty list, not a missing one, and every key a reader looks for.
  j_is '.steps | type' array; j_is '.steps | length' 0; j_is .card ABC-122; j_is .state null
  j_is '.sessions | tojson' '[]'
  j_is '[has("space", "card", "state", "waiting", "run", "steps", "sessions")] | all' true
  make_store
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero for a card with none"
  j_is '.steps | type' array; j_is '.steps | length' 0; j_is .space demo
  # The store has no sessions table yet, as one made before sessions were
  # recorded has none: the card's sessions are an empty list all the same.
  j_is '.sessions | tojson' '[]'
  # No store and a store with nothing for this card look the same to a reader.
  [ "$(j -S .)" = "$(printf '%s' "$none" | jq -S .)" ] || fail "no store gives $none, an empty one gives $out"
}

# The Claude Code session of each agent ocnus starts on a card is recorded,
# and task log --json lists them, oldest first: the write-up session task new
# started, then each build session task build started, each with its session
# ID, the one claude was given, its phase and when it started. A card with
# none has an empty list, in a store that has other cards' too. An agent
# started in another harness has no session ID, so it is not listed.
case_log_json_lists_the_cards_sessions() {
  started_demo
  local wt=$P/demo/tasks/abc-122-x/api writeup builds re='^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$'
  mkdir -p "$wt"
  "$E" task new demo ABC-122 >/dev/null || fail "task new exited non-zero"
  writeup=$(last_call | sed 's/^do tab\.new //' | jq -r '.argv[-1] | ltrimstr("--session-id=")')
  (cd "$wt" && "$E" task build demo ABC-122 >/dev/null) || fail "task build exited non-zero"
  (cd "$wt" && "$E" task build demo ABC-122 >/dev/null) || fail "a second task build exited non-zero"
  # The stand-in claude logs its arguments: the two build sessions, in order.
  builds=$(grep -o -- '--session-id=[0-9a-f-]*' "$TMP/claude-calls.log" | sed 's/^--session-id=//' | tr '\n' ' ')
  # Another card's session, and a start in another harness.
  "$E" task new demo ABC-9 >/dev/null || fail "task new exited non-zero for another card"
  stub codex
  OCNUS_HARNESS=codex "$E" task new demo ABC-122 >/dev/null || fail "task new exited non-zero for another harness"
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
  j_is '.sessions | length' 3
  j_is '[.sessions[].phase] | join(" ")' 'write-up build build'
  j_is '[.sessions[].session] | join(" ") + " "' "$writeup $builds"
  j_is '[.sessions[] | keys == ["at", "phase", "session"]] | all' true
  j_is '[.sessions[].session] | unique | length' 3
  local at
  for at in $(j '.sessions[].at'); do
    [[ $at =~ $re ]] || fail "a session's time is not UTC in ISO form: $at"
  done
  [[ $writeup =~ $UUID4 ]] || fail "the write-up session is not the ID claude was given: $writeup"
  out=$("$E" task log demo ABC-9 --json) || fail "task log --json exited non-zero for another card"
  j_is '.sessions | length' 1; j_is '.sessions[0].phase' write-up
  out=$("$E" task log demo ABC-7 --json) || fail "task log --json exited non-zero for a card with no session"
  j_is '.sessions | tojson' '[]'
  # The list of cards and the plain log are as they were.
  out=$("$E" task log demo --json) || fail "task log --json with no card exited non-zero"
  j_is '[.cards[] | has("sessions")] | any' false
}

case_log_json_keeps_awkward_text() {
  demo
  IFS= read -r text <<'EOF'
It's "done" \ back\\slash, a `tick`, $HOME, <b>, café 日本語 and a 100% {brace}
EOF
  hand "step: define
status: done
next: plan
summary: $text" >/dev/null || fail "task handoff exited non-zero"
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
  [ "$(j '.steps[0].summary')" = "$text" ] || fail "the summary changed: $(j '.steps[0].summary')"
}

# A card can be written up more than once. The row that starts a run has no
# step before it, so it shows no time, however long ago the run before ended.
case_a_start_row_shows_no_time() {
  demo; make_store
  put 2026-01-01T10:00:00Z new done define
  put 2026-01-01T10:00:50Z define done plan
  put 2026-01-01T10:24:02Z new done define
  put 2026-01-01T10:24:48Z define done plan
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero"
  [ "$(printf '%s\n' "$out" | grep -Ec 'new +done, then define$')" = 2 ] || fail "a start row shows a time: $out"
  log_has 'define +done, then plan +46s$'
  out=$("$E" task log demo ABC-122 --json)
  j_is '.steps[2].took' ''; j_is '.steps[2].seconds' null; j_is '.steps[3].took' 46s
  j_is '.steps[2] | has("seconds")' true
  # Each step says which run it belongs to, and the view names the latest,
  # so a reader can show that one alone.
  j_is '.steps[0].run' 1; j_is '.steps[1].run' 1; j_is '.steps[2].run' 2; j_is '.steps[3].run' 2
  j_is .run 2
}

# `task start` records a start row. It shows as started, with no time, as a
# write-up's start does, but it begins no new run: the write-up's steps stay
# in the run beside the build's, and the build is timed from it.
case_a_task_start_row_keeps_the_run() {
  demo; make_store
  put 2026-01-01T10:00:00Z new done define
  put 2026-01-01T10:00:50Z define done plan
  put 2026-01-01T10:02:34Z plan done breakdown
  put 2026-01-01T10:05:00Z breakdown done start
  put 2026-01-01T11:00:00Z start done build
  out=$("$E" task log demo ABC-122 --json)
  j_is '.steps[3].next' start
  j_is '.steps[4].kind' start; j_is '.steps[4].label' started; j_is '.steps[4].seconds' null
  j_is '.steps[4].run' 1; j_is .run 1; j_is .state started
  out=$("$E" task log demo) || fail "task log exited non-zero"
  log_has '^ABC-122 +started +for '
  put 2026-01-01T11:20:00Z build done review
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero"
  log_has 'start +done, then build$'
  log_has 'build +done, then review +20m 00s$'
  log_has 'define +done, then plan +50s$'
  out=$("$E" task log demo ABC-122 --json)
  j_is '.steps[5].run' 1; j_is .run 1
}

# A hand-off recorded before the step after breakdown was called start keeps
# the name it was recorded with, and the log still reads a store that holds one.
case_an_old_setup_row_is_kept() {
  demo; make_store
  put 2026-01-01T10:02:34Z plan done breakdown
  put 2026-01-01T10:05:00Z breakdown done setup
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero on a store with an old setup row"
  log_has 'breakdown +done, then setup +2m 26s$'
  out=$("$E" task log demo) || fail "task log with no card exited non-zero"
  log_has '^ABC-122 +breakdown done, then setup +for '
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
  j_is '.steps[1].next' setup; j_is .state 'breakdown done, then setup'
  out=$("$E" task log demo --json) || fail "task log --json with no card exited non-zero"
  j_is '[.cards[] | select(.card == "ABC-122") | .next] | join(" ")' setup
  [ "$(q "select step || '|' || status || '|' || next from handoffs where card = 'ABC-122' order by id desc limit 1")" = 'breakdown|done|setup' ] ||
    fail "the old row was changed: $(q "select * from handoffs where card = 'ABC-122'")"
}

# --- the space's cards ------------------------------------------------------

# Three cards of demo, put in so that the order their first rows came in is
# not the order their latest rows came in. ABC-3 is still waiting on a
# question asked 125 seconds ago. The store is made by a hand-off for another
# space's card, which must not be listed.
three_cards() {
  "$E" space new other >/dev/null
  printf 'step: define\nstatus: done\nnext: plan\nsummary: Another space entirely.\n' |
    "$E" task handoff other ABC-9 >/dev/null
  put_for ABC-2 2026-01-01T09:00:00Z new done define
  put_for ABC-1 2026-01-01T10:00:00Z new done define
  put_for ABC-1 2026-01-01T10:01:00Z define done plan
  put_for ABC-1 2026-01-01T10:05:00Z plan done breakdown
  put_for ABC-3 2026-01-01T10:30:00Z new done define
  put_for ABC-2 2026-01-01T11:00:00Z define failed
  q "insert into handoffs (at, space, card, step, status, question, options)
     values (strftime('%Y-%m-%dT%H:%M:%SZ', 'now', '-125 seconds'), 'demo', 'ABC-3', 'define', 'needs-human', 'Approve?', 'approve | change');"
}

case_log_lists_the_spaces_cards_newest_first() {
  demo; three_cards
  out=$("$E" task log demo) || fail "task log with no card exited non-zero"
  [ "$(printf '%s\n' "$out" | grep -Eo 'ABC-[0-9]+' | tr '\n' ' ')" = 'ABC-3 ABC-2 ABC-1 ' ] ||
    fail "not newest first by each card's latest row, or another space's card is shown: $out"
  # Where each stands, and for how long. A time of a day or more is in days.
  log_has '^ABC-3 +waiting on the human +for 2m [0-5][0-9]s, tokens not recorded$'
  log_has '^ABC-2 +define failed +for [0-9]+d [0-9]{2}h, tokens not recorded$'
  log_has '^ABC-1 +plan done, then breakdown +for [0-9]+d [0-9]{2}h, tokens not recorded$'
  text=$out

  out=$("$E" task log demo --json) || fail "task log --json with no card exited non-zero"
  [ "$(printf '%s\n' "$out" | wc -l | tr -d ' ')" = 1 ] || fail "not one line: $out"
  printf '%s' "$out" | jq -e . >/dev/null || fail "not JSON: $out"
  j_is .space demo; j_is '[.cards[].card] | join(" ")' 'ABC-3 ABC-2 ABC-1'
  j_is '.cards[0].state' 'waiting on the human'; j_is '.cards[0].status' needs-human
  j .cards[0].waiting | grep -Eq '^waiting on the human for 2m [0-5][0-9]s$' || fail "wrong waiting line: $(j .cards[0].waiting)"
  j_is '.cards[1].state' 'define failed';        j_is '.cards[1].waiting' null
  j_is '.cards[1] | has("waiting")' true
  j_is '.cards[2].state' 'plan done, then breakdown'; j_is '.cards[2].next' breakdown
  j_is '.cards[2].step' plan
  j_is '.cards[2].at' 2026-01-01T10:05:00Z
  [ "$(j '.cards[2].seconds')" -gt 86400 ] 2>/dev/null || fail "ABC-1 has stood there for $(j '.cards[2].seconds') seconds"
  # How long, as the plain list words it. Each time is still running, so one
  # read is not compared with another's.
  j '.cards[0].for' | grep -Eq '^2m [0-5][0-9]s$' || fail "ABC-3 has stood there for '$(j '.cards[0].for')'"
  j '.cards[2].for' | grep -Eq '^[0-9]+d [0-9]{2}h$' || fail "ABC-1 has stood there for '$(j '.cards[2].for')'"
  # The plain list says where each card stands as the JSON does, and that
  # is what the card's own view says.
  local i card
  for i in 0 1 2; do
    card=$(j ".cards[$i].card")
    printf '%s\n' "$text" | grep -Eq "^$card +$(j ".cards[$i].state") +for " ||
      fail "the plain list does not say $card is '$(j ".cards[$i].state")': $text"
    [ "$("$E" task log demo "$card" --json | jq -r .state)" = "$(j ".cards[$i].state")" ] ||
      fail "$card's own view does not say '$(j ".cards[$i].state")'"
  done
}

case_log_list_with_nothing_recorded() {
  demo
  out=$("$E" task log demo) || fail "task log with no card exited non-zero with no store"
  case $out in *"No hand-offs recorded in 'demo'."*) ;; *) fail "does not say there are none: $out" ;; esac
  out=$("$E" task log demo --json) || fail "task log --json with no card exited non-zero with no store"
  none=$out
  j_is .space demo; j_is '.cards | type' array; j_is '.cards | length' 0
  # A store with only another space's cards looks the same to a reader.
  "$E" space new other >/dev/null
  printf '%s\n' "$DONE_BLOCK" | "$E" task handoff other ABC-1 >/dev/null
  out=$("$E" task log demo) || fail "task log with no card exited non-zero"
  case $out in *"No hand-offs recorded in 'demo'."*) ;; *) fail "does not say there are none: $out" ;; esac
  out=$("$E" task log demo --json)
  [ "$(j -S .)" = "$(printf '%s' "$none" | jq -S .)" ] || fail "no store gives $none, an empty one gives $out"
}

# --- every space's cards at once --------------------------------------------

# A space's part of the JSON in $out, $1, with the space each card names
# left out, and with how long each card has stood where it is, which counts
# on while a case runs.
#   all_part <space>
all_part() {
  printf '%s' "$out" | jq -c --arg s "$1" '.spaces[] | select(.space == $s)
    | .cards |= map(del(.space, .for, .seconds, .waiting))'
}

# `task log --all` lists each space's cards that have hand-offs as `task log
# <space>` lists them, each card's line starting with its space, in the order
# `space ls` lists the spaces, and leaves out a space with none. With --json,
# each space's part is what `task log <space> --json` prints, with the space
# put first in each card, and a space with none is there too. With no
# hand-offs in any space it says so in one line, and with no space, as
# `space ls` does.
case_log_all_lists_every_space() {
  out=$("$E" task log --all) || fail "task log --all exited non-zero with no space"
  [ "$out" = 'No spaces yet. Make one with: ocnus space new <name>' ] || fail "with no space, it said: $out"
  out=$("$E" task log --all --json) || fail "task log --all --json exited non-zero with no space"
  [ "$out" = '{"spaces":[]}' ] || fail "with no space, the JSON is: $out"
  demo
  "$E" space new quiet >/dev/null
  out=$("$E" task log --all) || fail "task log --all exited non-zero with nothing recorded"
  [ "$out" = 'No hand-offs recorded in any space.' ] || fail "with nothing recorded, it said: $out"
  # demo's ABC-1, ABC-2 and ABC-3, and other's ABC-9.
  three_cards
  local text want space one
  text=$("$E" task log --all) || fail "task log --all exited non-zero"
  want="$("$E" task log demo | sed -E 's/^ABC-/demo  ABC-/')

$("$E" task log other | sed -E 's/^ABC-/other  ABC-/')"
  [ "$(printf '%s\n' "$text" | untimed)" = "$(printf '%s\n' "$want" | untimed)" ] ||
    fail "did not list each space with hand-offs as task log lists it: $text"
  out=$text
  log_has '^demo  ABC-3 +waiting on the human +for 2m [0-5][0-9]s, tokens not recorded$'
  log_has '^other  ABC-9 +define done, then plan +for '
  case $text in *quiet*) fail "listed quiet, which has no hand-offs: $text" ;; esac

  out=$("$E" task log --all --json) || fail "task log --all --json exited non-zero"
  [ "$(printf '%s\n' "$out" | wc -l | tr -d ' ')" = 1 ] || fail "not one line: $out"
  j_is '[.spaces[].space] | join(" ")' 'demo other quiet'
  for space in demo other quiet; do
    one=$("$E" task log "$space" --json | jq -c '.cards |= map(del(.for, .seconds, .waiting))') ||
      fail "task log $space --json exited non-zero"
    [ "$(all_part "$space")" = "$one" ] || fail "$space's part is not what task log $space --json prints: $(all_part "$space")"
  done
  j_is '[.spaces[] | .space as $s | .cards[] | [.space == $s, keys_unsorted[0]]] | unique | tojson' '[[true,"space"]]'
  j_is '[.spaces[] | .space as $s | .cards[] | "\($s) \(.card)"] | join(", ")' 'demo ABC-3, demo ABC-2, demo ABC-1, other ABC-9'

  # --all takes the space's place, with no card, and --json alone after it.
  out=$("$E" task log --all ABC-1 2>&1) && fail "task log --all took a card"
  case $out in *'usage: ocnus task log <space> [<card>] [--json], or: ocnus task log --all [--json]'*) ;; *) fail "no usage for --all with a card: $out" ;; esac
  "$E" task log --all demo >/dev/null 2>&1 && fail "task log --all took a space"
  "$E" task log --all --yaml >/dev/null 2>&1 && fail "task log --all took --yaml"
  "$E" task log demo ABC-1 --all >/dev/null 2>&1 && fail "task log took --all with a space and a card"
}

# The spaces are read at once, with what herdr-core says of each card's
# agent, so that every space's cards take about as long as one space's, as
# the Dashboard's panels need to keep their times: with three spaces, and
# herdr-core taking a second over each answer, `task log --all` ends, with
# --json or without, in less than twice the time `task log` takes for one.
case_log_all_reads_the_spaces_at_once() {
  local name start one all form
  for name in alpha beta gamma; do
    "$E" space new "$name" >/dev/null
    printf '%s\n' "$DONE_BLOCK" | "$E" task handoff "$name" ABC-1 >/dev/null || fail "could not record a hand-off in $name"
  done
  stub_core
  hc_waits 1
  start=$(now)
  "$E" task log alpha >/dev/null || fail "task log alpha exited non-zero"
  one=$(seconds_since "$start")
  grep -qx 'ls --json --label ocnus.space=alpha' "$TMP/hc-calls.log" 2>/dev/null ||
    fail "task log did not ask herdr-core about alpha's terminals: $(hc_calls)"
  for form in --all '--all --json'; do
    start=$(now)
    # shellcheck disable=SC2086
    out=$("$E" task log $form) || fail "task log $form exited non-zero"
    all=$(seconds_since "$start")
    case $form in
      --all) [ "$(printf '%s\n' "$out" | grep -c '^Cards in ')" = 3 ] || fail "did not list the three spaces: $out" ;;
      *) [ "$(printf '%s' "$out" | jq '[.spaces[] | select(.cards | length == 1)] | length')" = 3 ] || fail "did not list the three spaces: $out" ;;
    esac
    under_twice "$all" "$one" || fail "task log $form took ${all}s, and task log for one space ${one}s"
  done
}

# --- the agent on a card's step, as Herdr sees it ---------------------------

# What the label for an agent blocked with the kind $1 reads.
blocked_label() {
  case $1 in
    permission) echo 'agent waiting on a permission prompt' ;;
    question) echo 'agent asking a question in its tab' ;;
    auth) echo 'agent waiting for a sign-in' ;;
    *) echo 'agent waiting on you in its tab' ;;
  esac
}

# ABC-122 in the list's JSON in $out.
CARD='.cards[] | select(.card == "ABC-122")'

# A write-up whose define step is done, with plan under way. It is the only
# card in the store.
planning() {
  demo; make_store
  q 'delete from handoffs'
  put 2026-01-01T10:00:00Z new done define
  put 2026-01-01T10:00:50Z define done plan
}
# The log on stdin, with how long each card has stood where it is
# left out, since that counts on while a case runs. In the list the card's
# total follows the time.
untimed() { sed -E 's/ for [0-9][0-9dhms ]*(, |$)/ for (time)\1/'; }
# The JSON in $out with the agent left out, sorted, and the times of its
# Trace, which count on to now while the card's step is under way.
no_agent() { printf '%s' "$out" | jq -cS "del(.agent) | $TRACE_UNTIMED"; }

# When hc says the card's agent is blocked, the log says so in place of where
# the card stands, naming what it is waiting on, and the card's own log ends
# with it. The card's own state keeps its meaning, so a reader can tell the
# two apart.
case_log_shows_a_blocked_agent() {
  planning
  stub_hc_status
  herdr_tabs ABC-122:t1 1:t5
  local kind label
  for kind in permission question auth ''; do
    hc_term t1 blocked "$kind"
    label=$(blocked_label "$kind")
    rm -f "$TMP/hc-calls.log"
    out=$("$E" task log demo) || fail "task log exited non-zero"
    log_has "^ABC-122 +$label +for 2m [0-5][0-9]s, tokens not recorded$"
    out=$("$E" task log demo --json) || fail "task log --json exited non-zero"
    j_is "$CARD | .agent.state" blocked
    j_is "$CARD | .agent.kind" "${kind:-null}"
    j_is "$CARD | .agent.label" "$label"
    j_is "$CARD | .agent.tab" ABC-122
    j_is "$CARD | .state" 'define done, then plan'
    j "$CARD | .agent.for" | grep -Eq '^2m [0-5][0-9]s$' || fail "the agent has been blocked for '$(j "$CARD | .agent.for")'"
    [ "$(j "$CARD | .agent.seconds")" -ge 125 ] 2>/dev/null || fail "the agent has been blocked for $(j "$CARD | .agent.seconds") seconds"
    out=$("$E" task log demo ABC-122) || fail "task log for the card exited non-zero"
    printf '%s\n' "$out" | tail -n 1 | grep -Eq "^    now: $label, for 2m [0-5][0-9]s$" ||
      fail "the card's log does not end with what its agent is doing: $out"
    log_has 'define +done, then plan +50s$'
    out=$("$E" task log demo ABC-122 --json) || fail "task log --json for the card exited non-zero"
    j_is .agent.state blocked; j_is .agent.kind "${kind:-null}"; j_is .agent.label "$label"
    j_is .state 'define done, then plan'
    # Only the card's own tab, in its space, is asked about, besides
    # herdr-core's lists of the space's terminals and of every terminal, by
    # name, for a `task close` that waits.
    [ -z "$(hc_calls | grep -v '^get t1 --json$' | grep -vxF 'ls --json --label ocnus.space=demo' | grep -vxF 'ls --json')" ] ||
      fail "asked hc about another terminal: $(hc_calls)"
  done
}

# An agent that hit an error shows too, and both show for a card waiting on
# the human, whose log ends with it after the wait.
case_log_shows_an_agent_that_hit_an_error() {
  planning
  stub_hc_status
  herdr_tabs ABC-122:t1
  hc_term t1 error
  out=$("$E" task log demo) || fail "task log exited non-zero"
  log_has '^ABC-122 +agent hit an error +for 2m [0-5][0-9]s, tokens not recorded$'
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
  j_is .agent.state error; j_is .agent.kind null; j_is .agent.label 'agent hit an error'
  put 2026-01-01T10:02:00Z plan needs-human
  for state in error blocked; do
    hc_term t1 "$state" question
    out=$("$E" task log demo ABC-122) || fail "task log exited non-zero"
    log_has '^    waiting on the human for '
    label='agent hit an error'
    [ "$state" = error ] || label=$(blocked_label question)
    printf '%s\n' "$out" | tail -n 1 | grep -Eq "^    now: $label, for 2m [0-5][0-9]s$" ||
      fail "the log of a card waiting on the human does not end with its agent: $out"
    out=$("$E" task log demo --json)
    j_is "$CARD | .state" 'waiting on the human'; j_is "$CARD | .agent.state" "$state"
  done
}

# While a step is under way, an agent whose turn has ended without a hand-off
# has stopped: hc says done, or idle once someone has looked.
case_log_shows_an_agent_that_stopped() {
  planning
  stub_hc_status
  herdr_tabs ABC-122:t1
  for state in done idle; do
    hc_term t1 "$state"
    out=$("$E" task log demo) || fail "task log exited non-zero"
    log_has '^ABC-122 +agent stopped without handing off +for 2m [0-5][0-9]s, tokens not recorded$'
    out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
    j_is .agent.state stopped; j_is .agent.kind null; j_is .agent.tab ABC-122
    j_is .agent.label 'agent stopped without handing off'
  done
  # A working agent is where it should be, and the card shows as today.
  hc_term t1 working
  out=$("$E" task log demo) || fail "task log exited non-zero"
  log_has '^ABC-122 +define done, then plan +for '
  out=$("$E" task log demo ABC-122 --json); j_is .agent null; j_is 'has("agent")' true
  # So does an answer, which the agent goes on from.
  put 2026-01-01T10:02:00Z plan needs-human
  put 2026-01-01T10:04:00Z plan answered '' approve
  hc_term t1 done
  out=$("$E" task log demo ABC-122 --json); j_is .agent.state stopped
}

# Once the work has started, the card's agent is the build phase's, in the
# tab named after the task's folder. The write-up phase's tab is not looked at.
case_log_looks_at_the_tab_of_the_step_under_way() {
  demo; make_store
  put 2026-01-01T10:02:34Z plan done breakdown
  put 2026-01-01T10:05:00Z breakdown done start
  put 2026-01-01T11:00:00Z start done build
  stub_hc_status
  herdr_tabs ABC-122:t1 abc-122-fix-it:t2
  hc_term t1 done
  hc_term t2 done
  out=$("$E" task log demo) || fail "task log exited non-zero"
  log_has '^ABC-122 +agent stopped without handing off +for 2m [0-5][0-9]s, tokens not recorded$'
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
  j_is .agent.state stopped; j_is .agent.tab abc-122-fix-it
  [ -z "$(hc_calls | grep -v '^get t2 --json$' | grep -vxF 'ls --json --label ocnus.space=demo' | grep -vxF 'ls --json')" ] ||
    fail "asked hc about a terminal other than the task's: $(hc_calls)"
  # The task's tab is not taken for another card's whose ID it starts with.
  put_for ABC-12 2026-01-01T11:00:00Z start done build
  out=$("$E" task log demo --json)
  j_is '.cards[] | select(.card == "ABC-12") | .agent.state' 'not running'
  j_is '.cards[] | select(.card == "ABC-12") | .agent.tab' null
  # The review step and the pr step are the build phase's too.
  put 2026-01-01T11:20:00Z build done review
  hc_term t2 idle
  out=$("$E" task log demo ABC-122 --json); j_is .agent.state stopped; j_is .agent.tab abc-122-fix-it
  put 2026-01-01T11:25:00Z review done pr
  out=$("$E" task log demo ABC-122 --json); j_is .agent.state stopped
}

# While a step is under way, an agent whose tab is closed, has exited or never
# started is not running, for as long as the hand-off before it.
case_log_shows_an_agent_that_is_not_running() {
  planning
  stub_hc_status
  herdr_tabs 1:t5
  out=$("$E" task log demo) || fail "task log exited non-zero"
  log_has '^ABC-122 +agent not running +for [0-9]+d [0-9]{2}h, tokens not recorded$'
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
  j_is .agent.state 'not running'; j_is .agent.tab null; j_is .agent.kind null
  j_is .agent.label 'agent not running'
  j .agent.for | grep -Eq '^[0-9]+d [0-9]{2}h$' || fail "not running for '$(j .agent.for)'"
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero"
  printf '%s\n' "$out" | tail -n 1 | grep -Eq '^    now: agent not running, for [0-9]+d [0-9]{2}h$' ||
    fail "the card's log does not end with its agent: $out"
  # The tab is open, but its shell is in the foreground with no status: the
  # agent has exited, or never started.
  herdr_tabs ABC-122:t1
  hc_term t1 none '' shell
  out=$("$E" task log demo ABC-122 --json)
  j_is .agent.state 'not running'; j_is .agent.tab ABC-122
  # A tab with no terminal in it.
  herdr_tabs ABC-122:
  out=$("$E" task log demo ABC-122 --json); j_is .agent.state 'not running'
  # Something other than its shell is running there but reports no status, as
  # an agent that never reported does: what it is doing is not known, so
  # nothing is said about it.
  herdr_tabs ABC-122:t1
  hc_term t1 none
  out=$("$E" task log demo ABC-122 --json); j_is .agent null
  # A terminal hc cannot answer for says nothing either.
  herdr_tabs ABC-122:t7
  out=$("$E" task log demo ABC-122 --json); j_is .agent null
  # After `task start`, the task's tab missing is the agent not running.
  put 2026-01-01T10:05:00Z breakdown done start
  put 2026-01-01T11:00:00Z start done build
  herdr_tabs ABC-122:t1
  hc_term t1 working
  out=$("$E" task log demo ABC-122 --json); j_is .agent.state 'not running'; j_is .agent.tab null
}

# For 15 seconds after `task new` or `task start` records its start, the
# agent is still starting, so no tab or no status yet says nothing.
case_log_gives_a_starting_agent_time() {
  demo; make_store
  stub_hc_status
  herdr_tabs 1:t5
  local step next
  for step in new start; do
    next=define
    [ "$step" = new ] || next=build
    q "insert into handoffs (at, space, card, step, status, next)
       values (strftime('%Y-%m-%dT%H:%M:%SZ', 'now', '-3 seconds'), 'demo', 'ABC-122', '$step', 'done', '$next');"
    out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
    j_is .agent null; j_is .state started
    out=$("$E" task log demo) || fail "task log exited non-zero"
    log_has '^ABC-122 +started +for [0-9]s, tokens not recorded$'
    q "update handoffs set at = strftime('%Y-%m-%dT%H:%M:%SZ', 'now', '-20 seconds') where card = 'ABC-122' and step = '$step';"
    out=$("$E" task log demo ABC-122 --json); j_is .agent.state 'not running'
  done
}

# A card with no step under way (waiting on the human, failed, approved and
# not yet started, or merged) shows as it does today, whatever its tab is
# doing, unless its agent is blocked or hit an error.
case_log_shows_a_card_with_no_step_under_way_as_today() {
  demo; make_store
  q 'delete from handoffs'
  put_for ABC-1 2026-01-01T10:00:00Z define needs-human
  put_for ABC-2 2026-01-01T10:01:00Z plan failed
  put_for ABC-3 2026-01-01T10:02:00Z breakdown done start
  put_for ABC-4 2026-01-01T10:03:00Z pr done merged
  put_for ABC-5 2026-01-01T10:04:00Z breakdown done setup
  local today
  today=$("$E" task log demo) || fail "task log exited non-zero"
  stub_hc_status
  # Each tab closed.
  herdr_tabs 1:t5
  out=$("$E" task log demo) || fail "task log exited non-zero"
  [ "$out" = "$today" ] || fail "with every tab closed, the list changed: $(diff <(printf '%s\n' "$today") <(printf '%s\n' "$out"))"
  out=$("$E" task log demo --json)
  j_is '[.cards[] | .agent] | unique | tostring' '[null]'
  # Each tab open, with its agent done.
  herdr_tabs ABC-1:t1 ABC-2:t2 ABC-3:t3 abc-4-ship-it:t4 abc-5-old:t6
  for t in t1 t2 t3 t4 t6; do hc_term "$t" done; done
  out=$("$E" task log demo) || fail "task log exited non-zero"
  [ "$out" = "$today" ] || fail "with each agent done, the list changed: $(diff <(printf '%s\n' "$today") <(printf '%s\n' "$out"))"
  out=$("$E" task log demo --json)
  j_is '[.cards[] | .agent] | unique | tostring' '[null]'
  out=$("$E" task log demo ABC-1)
  case $out in *'now:'*) fail "a card waiting on the human says what its agent is doing: $out" ;; esac
  # Blocked still shows.
  hc_term t4 blocked permission
  out=$("$E" task log demo)
  log_has '^ABC-4 +agent waiting on a permission prompt +for 2m [0-5][0-9]s, tokens not recorded$'
}

# With no hc or no jq, or with neither herdr-core nor Herdr able to list the
# space's tabs, every card shows as it does today, and hc is asked about no
# terminal. With Herdr not running, or unable to list its tabs, the agent is
# read from herdr-core.
case_log_without_herdr_shows_as_today() {
  planning
  local today json
  today=$("$E" task log demo | untimed) || fail "task log exited non-zero"
  out=$("$E" task log demo ABC-122 --json); json=$(no_agent)
  herdr_tabs ABC-122:t1
  hc_term t1 blocked permission
  # No hc.
  out=$("$E" task log demo | untimed); [ "$out" = "$today" ] || fail "with no hc, the list changed: $out"
  out=$("$E" task log demo ABC-122 --json); j_is .agent null; j_is 'has("agent")' true
  [ "$(no_agent)" = "$json" ] || fail "with no hc, the card's view changed: $out"
  # With hc, the agent shows.
  stub_hc_status
  out=$("$E" task log demo --json); j_is "$CARD | .agent.state" blocked
  rm -f "$TMP/hc-calls.log" "$TMP/herdr-calls.log"
  # Herdr not running, and herdr-core unable to list its terminals, as this
  # hc is.
  herdr_as stopped
  out=$("$E" task log demo | untimed); [ "$out" = "$today" ] || fail "with Herdr not running, the list changed: $out"
  out=$("$E" task log demo ABC-122 --json); j_is .agent null
  # Herdr running, but `herdr-app ls` fails.
  herdr_as running 1
  out=$("$E" task log demo | untimed); [ "$out" = "$today" ] || fail "with herdr-app ls failing, the list changed: $out"
  out=$("$E" task log demo --json); j_is "$CARD | .agent" null
  grep -q '^ls' "$TMP/herdr-calls.log" || fail "never asked Herdr for its tabs"
  [ -z "$(hc_calls | grep -vxF 'ls --json --label ocnus.space=demo')" ] ||
    fail "asked hc about a terminal with neither herdr-core nor Herdr listing the tabs: $(hc_calls)"
  # herdr-core lists the agent's terminal, labelled with its tab, so the
  # agent shows with Herdr not running, and with Herdr unable to list its tabs.
  stub_core
  core_terminals ABC-122:t1
  hc_term t1 blocked permission
  herdr_as stopped
  out=$("$E" task log demo --json); j_is "$CARD | .agent.state" blocked; j_is "$CARD | .agent.tab" ABC-122
  out=$("$E" task log demo ABC-122 --json); j_is .agent.state blocked; j_is .agent.kind permission
  herdr_as running 1
  out=$("$E" task log demo --json); j_is "$CARD | .agent.state" blocked
  rm -f "$TMP/hc-calls.log"
  # No jq.
  herdr_as running
  hide_cmd jq
  out=$("$E" task log demo | untimed); [ "$out" = "$today" ] || fail "with no jq, the list changed: $out"
  out=$("$E" task log demo ABC-122)
  case $out in *'now:'*) fail "with no jq, the card's log says what its agent is doing: $out" ;; esac
  json=$("$E" task log demo ABC-122 --json)
  [ -z "$(hc_calls)" ] || fail "asked hc with no jq: $(hc_calls)"
  export PATH=$TMP/bin:/usr/bin:/bin
  out=$json; j_is .agent null; j_is 'has("agent")' true
}

# What the log says about ABC-122's agent, with how long left out: the agent
# in the JSON of the card's own log, the last line of that log, and the list
# of the space's cards.
agent_view() {
  "$E" task log demo ABC-122 --json | jq -c '.agent | if . == null then . else del(.for, .seconds) end'
  "$E" task log demo ABC-122 | tail -n 1 | untimed
  "$E" task log demo | untimed
}

# The view with the Herdr app open and showing the tabs $@, read from the app
# alone, in $open, then with the app closed, read from herdr-core alone, in
# $closed. core_terminals and hc_term have set the terminals, and the two
# views must be the same. $out is left with the closed one's agent, as
# {"agent": ...}.
open_then_closed() {
  mv "$TMP/hc-ls.json" "$TMP/hc-ls.saved"
  rm -f "$TMP/herdr-closed"
  herdr_tabs "$@"
  open=$(agent_view)
  mv "$TMP/hc-ls.saved" "$TMP/hc-ls.json"
  touch "$TMP/herdr-closed"
  closed=$(agent_view)
  [ "$closed" = "$open" ] ||
    fail "with the app closed, the log is not as with it open: $(diff <(printf '%s\n' "$open") <(printf '%s\n' "$closed"))"
  out="{\"agent\":$(printf '%s\n' "$closed" | head -n 1)}"
}

# Does the list in $closed have a line matching the extended regex in $1?
closed_has() { printf '%s\n' "$closed" | grep -Eq -- "$1" || fail "with the app closed, no line like '$1': $closed"; }

# With the Herdr app closed, each card's agent is read from herdr-core: its
# terminals labelled with the space, in the tab each one's label names. The
# log says what it says with the app open, in the list of the space's cards
# and for the card, and a terminal labelled for another space changes
# nothing.
case_log_reads_agents_from_herdr_core() {
  planning
  stub_core
  local kind label state open closed
  # Blocked, as in case_log_shows_a_blocked_agent.
  core_terminals ABC-122:t1 1:t5
  for kind in permission question auth ''; do
    hc_term t1 blocked "$kind"
    label=$(blocked_label "$kind")
    open_then_closed ABC-122:t1 1:t5
    j_is .agent.state blocked; j_is .agent.kind "${kind:-null}"; j_is .agent.label "$label"
    j_is .agent.tab ABC-122
    out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
    j .agent.for | grep -Eq '^2m [0-5][0-9]s$' || fail "the agent has been blocked for '$(j .agent.for)'"
    closed_has "^ABC-122 +$label +for \(time\), tokens not recorded$"
    closed_has "^    now: $label, for \(time\)$"
  done
  hc_calls | grep -qx 'ls --json --label ocnus.space=demo' ||
    fail "never asked herdr-core for the space's terminals: $(hc_calls)"
  ! hc_calls | grep -Eq '(^| )ty( |$)' || fail "asked hc about another space's terminal: $(hc_calls)"
  # Stopped, or working, as in case_log_shows_an_agent_that_stopped.
  core_terminals ABC-122:t1
  for state in done idle; do
    hc_term t1 "$state"
    open_then_closed ABC-122:t1
    j_is .agent.state stopped; j_is .agent.tab ABC-122; j_is .agent.label 'agent stopped without handing off'
    closed_has '^ABC-122 +agent stopped without handing off +for \(time\), tokens not recorded$'
  done
  hc_term t1 working
  open_then_closed ABC-122:t1
  j_is .agent null; j_is 'has("agent")' true
  closed_has '^ABC-122 +define done, then plan +for \(time\), tokens not recorded$'
  put 2026-01-01T10:02:00Z plan needs-human
  put 2026-01-01T10:04:00Z plan answered '' approve
  hc_term t1 done
  open_then_closed ABC-122:t1
  j_is .agent.state stopped
  # Not running, as in case_log_shows_an_agent_that_is_not_running: no terminal
  # in the card's tab, then its own shell in the foreground with no status.
  core_terminals 1:t5
  open_then_closed 1:t5
  j_is .agent.state 'not running'; j_is .agent.tab null
  closed_has '^ABC-122 +agent not running +for \(time\), tokens not recorded$'
  closed_has '^    now: agent not running, for \(time\)$'
  core_terminals ABC-122:t1
  hc_term t1 none '' shell
  open_then_closed ABC-122:t1
  j_is .agent.state 'not running'; j_is .agent.tab ABC-122
  # A program other than its shell that reports nothing is not known.
  hc_term t1 none
  open_then_closed ABC-122:t1
  j_is .agent null
  # Once the work has started, it is the task's tab, and the write-up
  # phase's is not looked at.
  put 2026-01-01T10:05:00Z breakdown done start
  put 2026-01-01T11:00:00Z start done build
  core_terminals ABC-122:t1 abc-122-fix-it:t2
  hc_term t1 working
  hc_term t2 done
  open_then_closed ABC-122:t1 abc-122-fix-it:t2
  j_is .agent.state stopped; j_is .agent.tab abc-122-fix-it
  core_terminals ABC-122:t1
  hc_term t1 working
  open_then_closed ABC-122:t1
  j_is .agent.state 'not running'; j_is .agent.tab null
  ! hc_calls | grep -Eq '(^| )ty( |$)' || fail "asked hc about another space's terminal: $(hc_calls)"
}

# While the Herdr app is open, its tabs in the space are read as well, so an
# agent in a tab whose terminals have no labels, as one opened before
# ocnus labelled them, is still seen. An unlabelled terminal in the same
# tab as a labelled one counts too, and a terminal both list counts once.
case_log_reads_an_unlabelled_tab_while_the_app_is_open() {
  planning
  stub_core
  herdr_tabs ABC-122:t1
  hc_term t1 blocked permission
  out=$("$E" task log demo) || fail "task log exited non-zero"
  log_has '^ABC-122 +agent waiting on a permission prompt +for 2m [0-5][0-9]s, tokens not recorded$'
  out=$("$E" task log demo ABC-122) || fail "task log for the card exited non-zero"
  printf '%s\n' "$out" | tail -n 1 | grep -Eq '^    now: agent waiting on a permission prompt, for 2m [0-5][0-9]s$' ||
    fail "the card's log does not end with what its agent is doing: $out"
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
  j_is .agent.state blocked; j_is .agent.kind permission; j_is .agent.tab ABC-122
  hc_term t1 done
  out=$("$E" task log demo ABC-122 --json); j_is .agent.state stopped; j_is .agent.tab ABC-122
  # The task's tab: the agent's terminal is labelled, and a second one,
  # opened beside it in the app, is not.
  put 2026-01-01T10:05:00Z breakdown done start
  put 2026-01-01T11:00:00Z start done build
  core_terminals abc-122-fix-it:t2
  hc_term t2 done
  herdr_tabs abc-122-fix-it:t2,t3
  hc_term t3 blocked question
  rm -f "$TMP/hc-calls.log"
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
  j_is .agent.state blocked; j_is .agent.kind question; j_is .agent.tab abc-122-fix-it
  # t2 is asked about once for its tab's name, and once for what it is doing.
  [ "$(hc_calls | grep -cx 'get t2 --json')" -le 2 ] || fail "t2 counted more than once in its tab: $(hc_calls)"
  [ "$(hc_calls | grep -cx 'get t3 --json')" = 1 ] || fail "t3 was not asked about once: $(hc_calls)"
  hc_term t3 working
  out=$("$E" task log demo ABC-122 --json); j_is .agent null
}

# What Herdr says is read for each run and never stored: the store's rows,
# and how long each step took, are the same with it as without it.
case_log_stores_none_of_the_agent_state() {
  planning
  put 2026-01-01T10:02:00Z plan needs-human
  put 2026-01-01T10:04:00Z plan answered '' approve
  local rows times sum
  rows=$(q 'select * from handoffs order by id')
  sum=$(cksum < "$(STORE)")
  times=$("$E" task log demo ABC-122 --json | jq -c '[.steps[] | {took, seconds, short}]')
  stub_hc_status
  herdr_tabs ABC-122:t1
  hc_term t1 blocked question
  "$E" task log demo >/dev/null || fail "task log exited non-zero"
  "$E" task log demo --json >/dev/null || fail "task log --json exited non-zero"
  "$E" task log demo ABC-122 >/dev/null || fail "task log for the card exited non-zero"
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json for the card exited non-zero"
  j_is .agent.state blocked
  local now
  now=$(printf '%s' "$out" | jq -c '[.steps[] | {took, seconds, short}]')
  [ "$now" = "$times" ] || fail "the steps' times changed: $times became $now"
  [ "$(q 'select * from handoffs order by id')" = "$rows" ] || fail "the store's rows changed"
  [ "$(cksum < "$(STORE)")" = "$sum" ] || fail "the store changed"
  [ -z "$(q "select name from sqlite_master where name != 'handoffs'")" ] || fail "a table was added to the store"
}

# --- a card's pull requests while they wait on the human --------------------

API7=https://github.com/acme/api/pull/7
WEB8=https://github.com/acme/web/pull/8

# ABC-122's pull requests wait on the human: its latest hand-off is the pr
# step's question. herdr-core is running, and the task's tab is closed. What
# ocnus's watch saw is for each case to write, with merges_alive and
# merges_file.
pr_waits() {
  demo; make_store
  put 2026-01-01T11:00:00Z start done build
  put 2026-01-01T11:20:00Z build done review
  put 2026-01-01T11:25:00Z review done pr
  put 2026-01-01T11:26:30Z pr needs-human
  stub_core
}
# The tab of ABC-122's task, abc-122-fix-it, with t1 in it, as hc_term takes
# it: idle, or shell for its own shell in the foreground. closed closes it.
pr_tab() {
  rm -f "$TMP/hc-ls.json" "$TMP/hc-get-t1.json"
  [ "$1" = closed ] && return 0
  core_terminals abc-122-fix-it:t1
  case $1 in
    shell) hc_term t1 none '' shell ;;
    *) hc_term t1 "$@" ;;
  esac
}
# Read one value out of $out, and fail unless it is $3. $1 says what the
# case is.
pr_is() { [ "$(j "$2")" = "$3" ] || fail "$1: $2 is '$(j "$2")', not '$3'"; }

# Fail unless the log says of ABC-122's agent the label $2, with the state
# $1: in place of where the card stands in the list, in the list's JSON and
# the card's, and on the last line of the card's own log, after now:. The
# card's own state is still that it waits on the human. $3 says what the
# case is. The card's JSON is left in $out.
says_of_pr() {
  local state=$1 label=$2 what=$3 got
  got=$("$E" task log demo | sed -n 's/^ABC-122  *//p' | sed -E 's/ +for [0-9][0-9dhms ]*(, .*)?$//')
  [ "$got" = "$label" ] || fail "$what: the list says '$got', not '$label'"
  got=$("$E" task log demo ABC-122 | tail -n 1 | sed -E 's/, for [0-9][0-9dhms ]*$//')
  [ "$got" = "    now: $label" ] || fail "$what: the card's log ends with '$got', not now: and '$label'"
  out=$("$E" task log demo --json) || fail "$what: task log --json exited non-zero"
  pr_is "$what" "$CARD | .agent.state" "$state"
  pr_is "$what" "$CARD | .agent.label" "$label"
  pr_is "$what" "$CARD | .state" 'waiting on the human'
  out=$("$E" task log demo ABC-122 --json) || fail "$what: task log --json for the card exited non-zero"
  pr_is "$what" .agent.state "$state"
  pr_is "$what" .agent.label "$label"
  pr_is "$what" .agent.kind "$([ "$state" = blocked ] && echo permission || echo null)"
}
# Fail unless ABC-122 shows as it does with no agent state: waiting on the
# human in the list, its agent null in the JSON, and no now: line. $1 says
# what the case is.
pr_as_today() {
  local got
  got=$("$E" task log demo | grep '^ABC-122 ')
  printf '%s\n' "$got" | grep -Eq '^ABC-122 +waiting on the human +for ' ||
    fail "$1: the list does not show the card as waiting on the human: $got"
  got=$("$E" task log demo ABC-122)
  case $got in *'now:'*) fail "$1: the card's log says what its agent is doing: $got" ;; esac
  out=$("$E" task log demo ABC-122 --json) || fail "$1: task log --json exited non-zero"
  pr_is "$1" .agent null
}

# A pull request in conflict with its default branch, or closed without
# merging, while the card has no agent running to wake, since its tab is
# closed or its own shell is back in the foreground: the log names the pull
# request and says that no agent is running, and the JSON gives its URL. An
# agent idle in the tab is the watch's to wake, so it shows as today. Before
# this change, each showed only that the card waits on the human.
case_log_names_a_pull_request_with_no_agent_to_wake() {
  pr_waits
  merges_alive 10
  local tab tb
  for tab in closed shell; do
    pr_tab "$tab"
    tb=null
    [ "$tab" = closed ] || tb=abc-122-fix-it
    merges_file demo ABC-122 10 "conflict $API7"
    says_of_pr conflict 'acme/api#7 in conflict, no agent running' "tab $tab, in conflict"
    pr_is "tab $tab, in conflict" '.agent.pulls | join(" ")' "$API7"
    pr_is "tab $tab, in conflict" .agent.tab "$tb"
    merges_file demo ABC-122 10 "closed $API7 $WEB8"
    says_of_pr closed 'acme/api#7, acme/web#8 closed without merging, no agent running' "tab $tab, closed"
    pr_is "tab $tab, closed" '.agent.pulls | join(" ")' "$API7 $WEB8"
    out=$("$E" task log demo --json)
    pr_is "tab $tab, closed" "$CARD | .agent.pulls | length" 2
  done
  # With the Herdr app closed too.
  touch "$TMP/herdr-closed"
  says_of_pr closed 'acme/api#7, acme/web#8 closed without merging, no agent running' 'the app closed'
  pr_tab idle
  merges_file demo ABC-122 10 "conflict $API7"
  pr_as_today 'an idle agent, in conflict'
}

# While ABC-122's pull requests wait on the human, and ocnus's watch
# cannot watch them, the log says that nothing is watching
# them, and why: ocnus's watch is not running, gh could not ask GitHub,
# herdr-core is not running, or hc is not installed. That holds with the
# task's tab closed, and with the agent idle in it. Before this change, each
# showed only that the card waits on the human.
case_log_says_when_nothing_watches_the_pull_requests() {
  pr_waits
  local tab what
  for tab in closed idle; do
    rm -rf "$HOME/.config/ocnus/merges" "$TMP/core-stopped"
    pr_tab "$tab"
    what="tab $tab"
    says_of_pr unwatched "nothing watching its pull requests: ocnus's watch not running" "$what, no watch has run"
    pr_is "$what" '.agent.pulls | length' 0
    merges_alive 600
    merges_file demo ABC-122 600 open
    says_of_pr unwatched "nothing watching its pull requests: ocnus's watch not running" "$what, the watch stopped"
    merges_alive 10
    merges_file demo ABC-122 10 'failed api: HTTP 401: Bad credentials (https://api.github.com/graphql)'
    says_of_pr unwatched 'nothing watching its pull requests: api: HTTP 401: Bad credentials (https://api.github.com/graphql)' \
      "$what, gh refused"
    merges_file demo ABC-122 10 "conflict $API7"
    : > "$TMP/core-stopped"
    says_of_pr unwatched 'nothing watching its pull requests: herdr-core not running' "$what, herdr-core stopped"
  done
  hide_cmd hc
  says_of_pr unwatched "nothing watching its pull requests: Herdr's hc not installed" 'no hc'
  pr_is 'no hc' .agent.tab null
}

# While ocnus's watch watches the card and saw no pull request closed or
# in conflict, the card shows as today, unless its agent is blocked or hit an
# error. A process that runs `ocnus task watch` for the card, as one
# started before this change may, changes nothing: what ocnus's watch
# saw is said. So does a card that waits on the human at another step, and,
# with no jq, a card nothing watches.
case_log_shows_a_watched_pull_request_as_today() {
  pr_waits
  merges_alive 10
  local what
  for what in open merged none; do
    merges_file demo ABC-122 10 "$what"
    pr_as_today "the watch saw $what"
  done
  rm -f "$HOME/.config/ocnus/merges/demo/ABC-122"
  pr_as_today 'the watch has not seen the card yet'
  merges_file demo ABC-122 600 "conflict $API7"
  pr_as_today 'the watch saw a conflict long ago'
  # A task watch in ps: what ocnus's watch saw is said all the same.
  merges_file demo ABC-122 10 "conflict $API7"
  stub_ps 'sleep 60' '/bin/bash /Users/a/.local/bin/ocnus task watch demo abc-122'
  says_of_pr conflict 'acme/api#7 in conflict, no agent running' 'a task watch in ps, in conflict'
  : > "$TMP/core-stopped"
  says_of_pr unwatched 'nothing watching its pull requests: herdr-core not running' 'a task watch in ps, herdr-core stopped'
  rm "$TMP/core-stopped"
  stub_ps 'sleep 60'
  # Blocked or hit an error shows first.
  pr_tab blocked permission
  says_of_pr blocked 'agent waiting on a permission prompt' 'blocked, in conflict'
  merges_alive 600
  says_of_pr blocked 'agent waiting on a permission prompt' 'blocked, no watch'
  pr_tab error
  says_of_pr error 'agent hit an error' 'an error, no watch'
  pr_tab closed
  # Waiting on the human at another step.
  put 2026-01-01T11:40:00Z pr answered '' 'a change'
  put 2026-01-01T11:45:00Z build needs-human
  pr_as_today 'build waiting on the human, no watch'
  merges_alive 10
  pr_as_today 'build waiting on the human, in conflict'
  # No jq: nothing is said.
  put 2026-01-01T11:50:00Z build answered '' yes
  put 2026-01-01T11:55:00Z pr needs-human
  merges_alive 600
  local list log json
  hide_cmd jq
  list=$("$E" task log demo)
  log=$("$E" task log demo ABC-122)
  json=$("$E" task log demo ABC-122 --json)
  export PATH=$TMP/bin:/usr/bin:/bin
  printf '%s\n' "$list" | grep -Eq '^ABC-122 +waiting on the human +for ' ||
    fail "with no jq, the list does not show the card as waiting on the human: $list"
  case $log in *'now:'*) fail "with no jq, the card's log says what its agent is doing: $log" ;; esac
  out=$json; pr_is 'no jq' .agent null
}

# --- what a card's agents used ----------------------------------------------

# Each agent's status line runs `usage record` with its card's words
# (reading, in helpers/agents.sh), which adds what the session's transcript
# says the model turns used to the cost file, and `task log` reads it back
# beside each row. The cases put the hand-offs in at set times on the first
# of January, write each turn into a transcript at a time between them
# (turn_line), and say when each session was first read (first_read).

# The JSON in $out must pass the jq test $1, or the case fails with $2 and
# the part of the JSON at the jq path $3.
j_holds() { jq -e "$1" <<< "$out" >/dev/null 2>&1 || fail "$2: $(jq -c "${3:-.}" <<< "$out" 2>&1)"; }

# ABC-122's write-up, begun at ten: the row `task new` records, and the
# write-up agent's session s1, on the subscription or on the account $1,
# first read five seconds later, before its first turn.
written_up() {
  demo; make_store
  put 2026-01-01T10:00:00Z new done define
  reading ABC-122 write-up "${1:-subscription}" s1 0
  first_read s1 2026-01-01T10:00:05Z
}

# What a card's agents used in all: the tokens, as one total and as input,
# output, cache read and cache write, the share of what went in that was read
# from the cache, and the cost at API prices as Claude Code reported it, in
# the card's JSON and in words. A message written as three lines is one turn,
# and the turns of a subagent the agent started are counted. One call gives
# the totals of every card of the space.
case_log_gives_what_a_cards_agents_used() {
  written_up
  local t
  t=$(transcript s1)
  turn_line "$t" msg_a 2026-01-01T10:01:00Z 10 2000 300000 20000
  turn_line "$t" msg_a 2026-01-01T10:01:01Z 10 2000 300000 20000
  turn_line "$t" msg_a 2026-01-01T10:01:02Z 10 2000 300000 20000
  turn_line "$t" msg_b 2026-01-01T10:02:00Z 20 3000 320000 10000
  turn_line "$(subagent s1 x1)" msg_c 2026-01-01T10:02:30Z 5 500 0 13000
  turn_line "$(subagent s1 x1)" msg_d 2026-01-01T10:02:40Z 5 1500 13000 2000
  reading ABC-122 write-up subscription s1 1.091234
  put 2026-01-01T10:05:00Z define done plan
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
  j_holds '.spent.tokens == {total: 685040, input: 40, output: 7000, cache_read: 633000, cache_write: 45000,
    cache_share: 0.9336, short: "685k", text: "678k in (93% from cache), 7k out"}' \
    "the card's tokens are not those of its four turns, the subagent's two among them, each counted once" .spent.tokens
  j_holds '.spent.cost == {usd: 1.091234, spent: 0, kind: "api-prices", text: "≈$1.09 at API prices"}' \
    "the card's cost is not the one Claude Code reported for the session" .spent.cost
  j_is .spent.partial false
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero"
  log_has '^    in all: 678k in \(93% from cache\), 7k out, ≈\$1\.09 at API prices$'
  # Another card, whose build agent has used a little, and both in one call.
  put_for ABC-123 2026-01-01T09:00:00Z start done build
  reading ABC-123 build subscription s2 0
  first_read s2 2026-01-01T09:00:05Z
  turn_line "$(transcript s2)" msg_e 2026-01-01T09:10:00Z 100 900 0 1000
  reading ABC-123 build subscription s2 0.05
  out=$("$E" task log demo --json) || fail "task log --json with no card exited non-zero"
  j_holds '[.cards[] | select(.card == "ABC-122") | [.tokens.total, .tokens.short, .cost.text, .partial]]
    == [[685040, "685k", "≈$1.09 at API prices", false]]' "the list's JSON does not give ABC-122's total" .cards
  j_holds '[.cards[] | select(.card == "ABC-123") | [.tokens.total, .tokens.cache_share, .cost.usd, .cost.kind, .partial]]
    == [[2000, 0, 0.05, "api-prices", false]]' "the list's JSON does not give ABC-123's total" .cards
  out=$("$E" task log demo) || fail "task log with no card exited non-zero"
  log_has '^ABC-122 +define done, then plan +for [0-9]+d [0-9]{2}h, 685k tokens, ≈\$1\.09 at API prices$'
  log_has '^ABC-123 +started +for [0-9]+d [0-9]{2}h, 2k tokens, ≈\$0\.05 at API prices$'
}

# Each step's figures are those of the turns between the row before it and
# its own, so they show on the row recorded next, and the rows' figures and
# those of the step the card is in add up to the card's, in tokens and in
# millionths of a dollar. A step with no turn in it shows 0, as the start row
# does when the write-up agent said nothing more once the card was approved.
# A turn of the write-up agent after `task start` recorded its row counts on
# that row, not on the build.
case_log_gives_each_steps_figures() {
  written_up
  local w b i
  w=$(transcript s1) b=$(transcript s2)
  turn_line "$w" msg_w1 2026-01-01T10:01:00Z 10 100 1000 500
  reading ABC-122 write-up subscription s1 0.10
  put 2026-01-01T10:05:00Z define done plan
  turn_line "$w" msg_w2 2026-01-01T10:06:00Z 20 200 2000 0
  reading ABC-122 write-up subscription s1 0.25
  put 2026-01-01T10:10:00Z plan done breakdown
  turn_line "$w" msg_w3 2026-01-01T10:11:00Z 30 300 3000 0
  reading ABC-122 write-up subscription s1 0.40
  put 2026-01-01T10:12:00Z breakdown needs-human
  put 2026-01-01T10:20:00Z breakdown answered '' approve
  turn_line "$w" msg_w4 2026-01-01T10:20:30Z 40 400 4000 0
  reading ABC-122 write-up subscription s1 0.45
  put 2026-01-01T10:21:00Z breakdown done start
  put 2026-01-01T10:21:30Z start done build
  reading ABC-122 build subscription s2 0
  first_read s2 2026-01-01T10:21:35Z
  turn_line "$b" msg_b1 2026-01-01T10:30:00Z 60 600 6000 0
  reading ABC-122 build subscription s2 0.50
  put 2026-01-01T10:40:00Z build done review
  turn_line "$b" msg_b2 2026-01-01T10:41:00Z 70 700 7000 0
  reading ABC-122 build subscription s2 0.80
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
  j_holds '[.steps[] | .step + " " + .status] == ["new done", "define done", "plan done", "breakdown needs-human",
    "breakdown answered", "breakdown done", "start done", "build done"]' "the rows are not the eight put in" '[.steps[] | .step + " " + .status]'
  j_holds '[.steps[].tokens.total] == [0, 1610, 2220, 3330, 0, 4440, 0, 6660]' \
    "each turn's tokens are not on the row recorded next" '[.steps[].tokens.total]'
  j_holds '[.steps[].cost.usd] == [0, 0.1, 0.15, 0.15, 0, 0.05, 0, 0.5]' \
    "each reading's cost is not on the row recorded next" '[.steps[].cost.usd]'
  j_holds '.steps[1].tokens == {total: 1610, input: 10, output: 100, cache_read: 1000, cache_write: 500,
    cache_share: 0.6623, short: "2k", text: "2k in (66% from cache), 100 out"}' "the define row's tokens" '.steps[1].tokens'
  # The start row, with no turn before it, shows 0, not null.
  j_holds '.steps[6].step == "start" and .steps[6].tokens.total == 0 and .steps[6].tokens.text == "0 in (0% from cache), 0 out"
    and .steps[6].cost == {usd: 0, spent: 0, kind: "api-prices", text: "≈$0.00 at API prices"}' \
    "the start row does not show 0" '.steps[6]'
  j_holds '.current.step == "review" and .current.tokens.total == 7770 and .current.cost.usd == 0.3' \
    "the step the card is in does not show the turn since the latest row" .current
  # The rows and the step the card is in add up to the card's.
  j_holds '([.steps[].tokens, .current.tokens]) as $all | .spent.tokens as $sum
    | [("total", "input", "output", "cache_read", "cache_write") as $k | ($all | map(.[$k]) | add) == $sum[$k]] | all' \
    "the steps' tokens do not add up to the card's" '[.spent.tokens, [.steps[].tokens.total], .current.tokens.total]'
  j_holds '.spent.tokens.total == 26030 and ([.steps[].cost.usd, .current.cost.usd] | map(. * 1000000 | round) | add)
    == (.spent.cost.usd * 1000000 | round) and (.spent.cost.usd * 1000000 | round) == 1250000' \
    "the steps' costs do not add up to the card's, in millionths of a dollar" '[.spent.cost, [.steps[].cost.usd], .current.cost.usd]'
  j_is .spent.partial false
  # In words: a line under each row, then the step the card is in, then the card.
  local json=$out
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero"
  [ "$(printf '%s\n' "$out" | grep -c '^    tokens: ')" = 8 ] || fail "not one tokens line under each of the eight rows: $out"
  for i in 1 5 6 7; do
    printf '%s\n' "$out" | grep -qxF "    tokens: $(jq -r ".steps[$i].tokens.text + \", \" + .steps[$i].cost.text" <<< "$json")" ||
      fail "the log does not give row $i's figures as its JSON words them: $out"
  done
  log_has '^    tokens: 2k in \(66% from cache\), 100 out, ≈\$0\.10 at API prices$'
  log_has '^    so far in review: 7k in \(99% from cache\), 700 out, ≈\$0\.30 at API prices$'
  log_has '^    in all: 24k in \(97% from cache\), 2k out, ≈\$1\.25 at API prices$'
  case $out in *'not the whole card'* | *'not recorded'*) fail "says something is not recorded, though every step is: $out" ;; esac
  # The write-up agent says one thing more, after `task start` recorded its row.
  turn_line "$w" msg_w5 2026-01-01T10:22:00Z 50 500 5000 0
  reading ABC-122 write-up subscription s1 0.47
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
  j_holds '.steps[6].tokens.total == 5550 and .steps[6].cost.usd == 0.02 and .steps[7].tokens.total == 6660
    and .current.tokens.total == 7770 and .spent.tokens.total == 31580' \
    "the write-up agent's turn after the start row is not on that row" '[.steps[6].tokens, .steps[7].tokens.total, .current.tokens.total]'
}

# The refresh step is a step of its own, the first of the build phase.
# `task handoff` takes it as a step, done, asking and answered, and as what
# comes next. `task log` shows its row between the start row, which names it
# next, and the build step's, plain and with --json, with its own time and
# what its agent used: the turns of the build session, recorded as the build
# phase's. While it is under way the card is in it, with what it has used so
# far, also for a card whose write-up was not recorded.
case_log_shows_the_refresh_step_as_its_own() {
  demo
  local block b
  for block in 'step: refresh
status: done
next: build
summary: Nothing merged since the Plan was written touches it.' 'step: refresh
status: needs-human
question: Item 2 would have to change. Drop it?
options: drop it | build it as the card is | stop here' 'step: refresh
status: answered
answer: drop it' 'step: plan
status: done
next: refresh
summary: Planned.'; do
    hand "$block" >/dev/null || fail "task handoff refused: $block"
  done
  [ "$(q "select group_concat(step || ' ' || status || ' ' || coalesce(next, '-'), '|') from handoffs")" = \
    'refresh done build|refresh needs-human -|refresh answered -|plan done refresh' ] ||
    fail "the refresh step's hand-offs were not recorded as they were given: $(q 'select * from handoffs')"
  q 'delete from handoffs'
  # A card from its write-up to its build step, put in at set times, with the
  # write-up session s1 and the build session s2.
  put 2026-01-01T10:00:00Z new done define
  reading ABC-122 write-up subscription s1 0
  first_read s1 2026-01-01T10:00:05Z
  put 2026-01-01T10:05:00Z define done plan
  put 2026-01-01T10:10:00Z plan done breakdown
  put 2026-01-01T10:20:00Z breakdown done start
  put 2026-01-01T10:21:00Z start done refresh
  reading ABC-122 build subscription s2 0
  first_read s2 2026-01-01T10:21:05Z
  b=$(transcript s2)
  turn_line "$b" msg_r1 2026-01-01T10:23:00Z 10 100 1000 0
  reading ABC-122 build subscription s2 0.10
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
  j_holds '.current.step == "refresh" and .current.tokens.total == 1110 and .current.cost.usd == 0.1' \
    "the card is not in the refresh step while it is under way, with what it has used" .current
  put 2026-01-01T10:24:00Z refresh done build
  turn_line "$b" msg_b1 2026-01-01T10:30:00Z 20 200 2000 0
  reading ABC-122 build subscription s2 0.30
  put 2026-01-01T10:40:00Z build done review
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
  j_holds '[.steps[] | .step + " " + .status + " " + (.next // "-")] == ["new done define", "define done plan",
    "plan done breakdown", "breakdown done start", "start done refresh", "refresh done build", "build done review"]' \
    "the refresh row is not between the start row and the build step's" '[.steps[] | .step + " " + .status + " " + (.next // "-")]'
  j_holds '.steps[5] | .kind == "step" and .label == "refresh done" and .seconds == 180 and .took == "3m 00s"' \
    "the refresh row is not a step of its own, with its own time" '.steps[5]'
  j_holds '.steps[5].tokens.total == 1110 and .steps[5].cost.usd == 0.1 and .steps[6].tokens.total == 2220
    and .steps[6].cost.usd == 0.2 and .spent.partial == false' \
    "the refresh row's figures are not those of the build session's turns before it" '[.steps[5], .steps[6], .spent]'
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero"
  [ "$(printf '%s\n' "$out" | grep -Eo '^[0-9TZ:-]+  [a-z]+ +done, then [a-z]+' | awk '{ print $2 }' | tr '\n' ' ')" = \
    'new define plan breakdown start refresh build ' ] ||
    fail "the log's rows are not in order, with refresh between start and build: $out"
  log_has '  start +done, then refresh$'
  log_has '  refresh +done, then build +3m 00s$'
  log_has '  build +done, then review +16m 00s$'
  case $out in *'not recorded'* | *'not the whole card'*) fail "says something is not recorded, though every step is: $out" ;; esac
  # A card whose write-up was not recorded, in its refresh step: what its
  # build agent has used so far is the build phase's, and so recorded.
  put_for ABC-123 2026-01-01T09:00:00Z start done refresh
  reading ABC-123 build subscription s3 0
  first_read s3 2026-01-01T09:00:05Z
  turn_line "$(transcript s3)" msg_c1 2026-01-01T09:10:00Z 100 900 0 1000
  reading ABC-123 build subscription s3 0.05
  out=$("$E" task log demo ABC-123 --json) || fail "task log --json for ABC-123 exited non-zero"
  j_holds '.current.step == "refresh" and .current.tokens.total == 2000 and .spent.partial == false' \
    "what the build agent of a card in its refresh step has used is not recorded" '[.current, .spent]'
}

# The figures do not wait for a step to end: a turn with no hand-off after it
# shows at once, in the step the card is in and in the card's total. They are
# still given once the merge is recorded, when no step is under way and what
# the agent said after it is on the merge's row, and once Claude Code no
# longer keeps the transcripts.
case_log_gives_the_figures_as_the_agent_works_and_keeps_them() {
  demo; make_store
  put 2026-01-01T10:00:00Z start done build
  reading ABC-122 build subscription s2 0
  first_read s2 2026-01-01T10:00:05Z
  local b before
  b=$(transcript s2)
  turn_line "$b" msg_b1 2026-01-01T10:01:00Z 10 100 1000 500
  reading ABC-122 build subscription s2 0.20
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
  j_holds '.current == {step: "build", tokens: .spent.tokens, cost: .spent.cost} and .spent.tokens.total == 1610
    and .spent.cost.usd == 0.2 and .spent.partial == false and .steps[0].tokens.total == 0' \
    "a turn with no hand-off after it does not show at once" '[.current, .spent]'
  out=$("$E" task log demo --json) || fail "task log --json with no card exited non-zero"
  j_holds '[.cards[] | select(.card == "ABC-122") | [.tokens.total, .cost.usd]] == [[1610, 0.2]]' "the list does not show it at once" .cards
  turn_line "$(subagent s2 x1)" msg_b2 2026-01-01T10:02:00Z 20 200 2000 0
  reading ABC-122 build subscription s2 0.30
  put 2026-01-01T10:10:00Z build done review
  put 2026-01-01T10:15:00Z review done pr
  put 2026-01-01T10:16:00Z pr needs-human
  put 2026-01-01T10:30:00Z pr answered '' merged
  put 2026-01-01T10:30:10Z pr done merged
  # What the agent says once its merge is recorded counts on the merge's row.
  turn_line "$b" msg_b3 2026-01-01T10:31:00Z 30 300 3000 0
  reading ABC-122 build subscription s2 0.35
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
  j_is .state merged; j_is .current null
  j_holds '[.steps[].tokens.total] == [0, 3830, 0, 0, 0, 3330] and .spent.tokens.total == 7160
    and (.spent.cost.usd * 1000000 | round) == 350000 and .spent.partial == false' \
    "a merged card does not give its figures, with what was said after the merge on the merge's row" '[[.steps[].tokens.total], .spent]'
  before=$(jq -cS '[(.steps | map([.tokens, .cost])), .current, .spent]' <<< "$out")
  # Claude Code no longer keeps the transcripts, and the agent is read once more.
  rm -rf "$TMP/claude"
  reading ABC-122 build subscription s2 0.35
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero with the transcripts gone"
  [ "$(jq -cS '[(.steps | map([.tokens, .cost])), .current, .spent]' <<< "$out")" = "$before" ] ||
    fail "the figures changed once the transcripts were gone: $before became $(jq -cS '[(.steps | map([.tokens, .cost])), .current, .spent]' <<< "$out")"
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero"
  log_has '^    in all: 7k in \(91% from cache\), 600 out, ≈\$0\.35 at API prices$'
  case $out in *'so far in'*) fail "names a step under way on a merged card: $out" ;; esac
  out=$("$E" task log demo) || fail "task log with no card exited non-zero"
  log_has '^ABC-122 +merged +for [0-9]+d [0-9]{2}h, 7k tokens, ≈\$0\.35 at API prices$'
}

# Each cost says which it is, by the account its agent ran on: what the work
# would cost at API prices, on the subscription, or spend, on an API key. A
# card whose write-up ran on the subscription and whose build ran on a key
# has both, and so has a step whose session was continued on the other
# account. A step that used nothing says what its card's other steps say,
# and at API prices when they say both. `ocnus billing` changes none of it.
case_log_says_which_cost_each_is() {
  written_up
  turn_line "$(transcript s1)" msg_w1 2026-01-01T10:01:00Z 10 100 1000 500
  reading ABC-122 write-up subscription s1 1.09
  put 2026-01-01T10:05:00Z define done plan
  put 2026-01-01T10:06:00Z breakdown done start
  put 2026-01-01T10:07:00Z start done build
  reading ABC-122 build api s2 0
  first_read s2 2026-01-01T10:07:05Z
  local b before
  b=$(transcript s2)
  turn_line "$b" msg_b1 2026-01-01T10:08:00Z 10 100 1000 0
  reading ABC-122 build api s2 0.40
  put 2026-01-01T10:10:00Z build done review
  # Its session goes on, first on the key and then on the subscription.
  turn_line "$b" msg_b2 2026-01-01T10:11:00Z 10 100 1000 0
  reading ABC-122 build api s2 0.50
  turn_line "$b" msg_b3 2026-01-01T10:12:00Z 10 100 1000 0
  reading ABC-122 build subscription s2 0.75
  put 2026-01-01T10:15:00Z review done pr
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
  j_holds '[.steps[] | .step + " " + .cost.kind] == ["new api-prices", "define api-prices", "breakdown api-prices",
    "start api-prices", "build spend", "review both"]' "each row does not say which cost it is" '[.steps[] | .step + " " + .cost.kind]'
  j_holds '.steps[1].cost == {usd: 1.09, spent: 0, kind: "api-prices", text: "≈$1.09 at API prices"}' "the define row's cost" '.steps[1].cost'
  j_holds '.steps[4].cost == {usd: 0.4, spent: 0.4, kind: "spend", text: "$0.40 spent on the API key"}' "the build row's cost" '.steps[4].cost'
  j_holds '.steps[5].cost == {usd: 0.35, spent: 0.1, kind: "both", text: "≈$0.35 at API prices, $0.10 of it spent on the API key"}' \
    "the review row's cost" '.steps[5].cost'
  j_holds '.spent.cost == {usd: 1.84, spent: 0.5, kind: "both", text: "≈$1.84 at API prices, $0.50 of it spent on the API key"}' \
    "the card's cost" .spent.cost
  # Less the times of its Trace, whose step under way counts on to now.
  before=$(printf '%s' "$out" | jq -c "$TRACE_UNTIMED")
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero"
  log_has '^    tokens: 2k in \(66% from cache\), 100 out, ≈\$1\.09 at API prices$'
  log_has '^    tokens: 1k in \(99% from cache\), 100 out, \$0\.40 spent on the API key$'
  log_has '^    in all: .*, ≈\$1\.84 at API prices, \$0\.50 of it spent on the API key$'
  "$E" billing api >/dev/null || fail "billing api exited non-zero"
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero with billing on api"
  out=$(printf '%s' "$out" | jq -c "$TRACE_UNTIMED")
  [ "$out" = "$before" ] || fail "switching billing changed what the card's log gives: $before became $out"
  # A card whose agents all ran on a key: a step that used nothing says spend too.
  put_for ABC-123 2026-01-01T09:00:00Z start done build
  reading ABC-123 build api s3 0
  first_read s3 2026-01-01T09:00:05Z
  turn_line "$(transcript s3)" msg_k1 2026-01-01T09:10:00Z 100 900 0 1000
  reading ABC-123 build api s3 0.05
  out=$("$E" task log demo ABC-123 --json) || fail "task log --json exited non-zero"
  j_holds '.steps[0].cost == {usd: 0, spent: 0, kind: "spend", text: "$0.00 spent on the API key"}
    and .spent.cost == {usd: 0.05, spent: 0.05, kind: "spend", text: "$0.05 spent on the API key"}' \
    "a card whose agents ran on a key alone does not say spend" '[.steps[0].cost, .spent.cost]'
}

# Fail unless ABC-122, with its two rows and no session recorded, shows as
# not recorded: null figures on every row, for the step it is in and for the
# card, in its JSON and the list's, and said once in words. $1 says what the
# case is.
nothing_recorded() {
  out=$("$E" task log demo ABC-122 --json) || fail "$1: task log --json exited non-zero"
  j_holds '(.steps | length) == 2 and ([.steps[] | .tokens, .cost] | all(. == null))
    and ([.steps[] | has("tokens") and has("cost")] | all)' "$1: a row has figures" '[.steps[] | [.tokens, .cost]]'
  j_holds '.current == {step: "plan", tokens: null, cost: null} and .spent == null and has("spent")' \
    "$1: the card has figures" '[.current, .spent]'
  out=$("$E" task log demo ABC-122) || fail "$1: task log exited non-zero"
  [ "$(printf '%s\n' "$out" | grep -c 'tokens')" = 1 ] || fail "$1: the log does not speak of tokens once: $out"
  log_has '^    tokens: not recorded for this card$'
  case $out in *'in all'* | *'so far in'* | *' 0 in '*) fail "$1: the log gives a total for a card with none: $out" ;; esac
  out=$("$E" task log demo --json) || fail "$1: task log --json with no card exited non-zero"
  j_holds '[.cards[] | select(.card == "ABC-122") | [.tokens, .cost, .partial]] == [[null, null, true]]' \
    "$1: the list's JSON gives the card figures" .cards
  out=$("$E" task log demo) || fail "$1: task log with no card exited non-zero"
  log_has '^ABC-122 +define done, then plan +for [0-9]+d [0-9]{2}h, tokens not recorded$'
}

# A step or a card with no figures shows as not recorded, never as 0: a card
# whose agents ran before any session was recorded, with or without a cost
# file, and the write-up rows of a card whose build agent's session alone
# was recorded, whose total says it is not the whole card's.
case_log_says_when_figures_are_not_recorded() {
  demo; make_store
  put 2026-01-01T10:00:00Z new done define
  put 2026-01-01T10:05:00Z define done plan
  nothing_recorded 'no cost file'
  [ ! -e "$(cost_file)" ] || fail "reading the log made a cost file"
  # The build agent of another card is recorded, from its start on.
  put_for ABC-123 2026-01-01T09:00:00Z new done define
  put_for ABC-123 2026-01-01T09:05:00Z define done plan
  put_for ABC-123 2026-01-01T09:10:00Z plan done breakdown
  put_for ABC-123 2026-01-01T09:15:00Z breakdown done start
  put_for ABC-123 2026-01-01T09:20:00Z start done build
  reading ABC-123 build subscription s2 0
  first_read s2 2026-01-01T09:20:05Z
  turn_line "$(transcript s2)" msg_b1 2026-01-01T09:25:00Z 10 100 1000 500
  reading ABC-123 build subscription s2 0.20
  put_for ABC-123 2026-01-01T09:30:00Z build done review
  nothing_recorded "a cost file with another card's session alone"
  out=$("$E" task log demo ABC-123 --json) || fail "task log --json exited non-zero"
  j_holds '[.steps[] | .step + " " + (.tokens.total | tostring)] == ["new null", "define null", "plan null", "breakdown null",
    "start 0", "build 1610"]' "the write-up rows are not the only ones without figures" '[.steps[] | .step + " " + (.tokens.total | tostring)]'
  j_holds '[.steps[:4][] | .cost] == [null, null, null, null] and .current.tokens.total == 0
    and .spent.partial == true and .spent.tokens.total == 1610 and .spent.cost.usd == 0.2' \
    "the card's total is not the build's alone, marked as part of the card" '[.current, .spent]'
  out=$("$E" task log demo ABC-123) || fail "task log exited non-zero"
  [ "$(printf '%s\n' "$out" | grep -cx '    tokens: not recorded')" = 4 ] || fail "not four rows shown as not recorded: $out"
  log_has '^    in all: 2k in \(66% from cache\), 100 out, ≈\$0\.20 at API prices, not the whole card: 4 steps not recorded$'
  out=$("$E" task log demo --json) || fail "task log --json with no card exited non-zero"
  j_holds '[.cards[] | select(.card == "ABC-123") | [.tokens.total, .partial]] == [[1610, true]]' "the list's JSON for ABC-123" .cards
  out=$("$E" task log demo) || fail "task log with no card exited non-zero"
  log_has '^ABC-123 +build done, then review +for [0-9]+d [0-9]{2}h, 2k tokens, ≈\$0\.20 at API prices, not the whole card$'
}

# The question ocnus's watch asks about a card it could not start, and the
# human's answer to it, come between the write-up phase and the build phase,
# with no agent of their own. What the write-up agent said after the approval shows
# on the question's row, as it would on a start row, and every row of the
# card, and the step it is in, is recorded: the card's figures are whole.
case_log_gives_the_watchs_question_the_write_ups_figures() {
  written_up
  local w
  w=$(transcript s1)
  put 2026-01-01T10:05:00Z define done plan
  put 2026-01-01T10:10:00Z plan done breakdown
  put 2026-01-01T10:12:00Z breakdown done start
  turn_line "$w" msg_w1 2026-01-01T10:13:00Z 10 100 1000 0
  reading ABC-122 write-up subscription s1 0.10
  q "insert into handoffs (at, space, card, step, status, question, options)
    values ('2026-01-01T11:00:00Z', 'demo', 'ABC-122', 'start', 'needs-human', 'What should happen to ABC-122?',
      'remove the relation in Linear, then start ABC-122 with: ocnus task start demo ABC-122 | cancel ABC-122 in Linear');"
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
  j_holds '[.steps[] | .step + " " + .status] == ["new done", "define done", "plan done", "breakdown done", "start needs-human"]' \
    "the rows are not the five put in" '[.steps[] | .step + " " + .status]'
  j_holds '[.steps[].tokens.total] == [0, 0, 0, 0, 1110]' \
    "the write-up agent's turn after the approval is not on the question's row" '[.steps[].tokens]'
  j_holds '.current.step == "start" and .current.tokens.total == 0' "the step the card is in is not recorded" .current
  j_holds '.spent.partial == false and .spent.tokens.total == 1110' "the card's figures are not whole" .spent
  put 2026-01-01T11:30:00Z start answered '' 'cancel ABC-122 in Linear'
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero once answered"
  j_holds '[.steps[].tokens.total] == [0, 0, 0, 0, 1110, 0] and .spent.partial == false' \
    "the answer to the watch's question is not recorded" '[[.steps[].tokens], .spent]'
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero"
  case $out in *'not the whole card'* | *'not recorded'*) fail "says something is not recorded, though every row is: $out" ;; esac
}

# A research card's rows go by its research agent's session, which is
# recorded as a write-up session, so each row has its figures from the cost
# file: the turns before its question on the question's row, and those after
# the human's answer on its end. What the agent says once it has recorded
# the end counts on the end too, since its turn follows the answer, as the
# write-up agent's after `task start` counts on the row before it. The log
# shows the end as closed: as the end's row says it, as where the card
# stands, in its JSON, and in the space's list, and as the card's word,
# Closed. The card stands on no step then, and its agent's turn is over.
case_log_gives_a_research_cards_figures_and_its_end_as_closed() {
  demo; make_store
  local r
  r=$(transcript s1)
  put 2026-01-01T10:00:00Z new done research
  reading ABC-122 write-up subscription s1 0
  first_read s1 2026-01-01T10:00:05Z
  turn_line "$r" msg_r1 2026-01-01T10:05:00Z 10 100 1000 0
  reading ABC-122 write-up subscription s1 0.10
  put 2026-01-01T10:10:00Z research needs-human
  put 2026-01-01T10:20:00Z research answered '' 'close it'
  turn_line "$r" msg_r2 2026-01-01T10:21:00Z 20 200 2000 0
  reading ABC-122 write-up subscription s1 0.25
  put 2026-01-01T10:22:00Z research done merged
  turn_line "$r" msg_r3 2026-01-01T10:22:30Z 30 300 3000 0
  reading ABC-122 write-up subscription s1 0.40
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
  j_holds '[.steps[] | .step + " " + .status] == ["new done", "research needs-human", "research answered", "research done"]' \
    "the rows are not the four put in" '[.steps[] | .step + " " + .status]'
  j_holds '[.steps[].tokens.total] == [0, 1110, 0, 5550] and [.steps[].cost.usd * 1000000 | round] == [0, 100000, 0, 300000]' \
    "the research rows do not have the research agent's turns" '[.steps[] | [.tokens.total, .cost.usd]]'
  j_holds '.current == null and .spent.partial == false and .spent.tokens.total == 6660
    and (.spent.cost.usd * 1000000 | round) == 400000' \
    "the card's figures are not whole" '[.current, .spent]'
  j_holds '.state == "closed" and .word == "Closed" and .stand == null and .mark == null' \
    "the card is not shown as closed" '{state, word, stand, mark}'
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero"
  log_has '^2026-01-01T10:00:00Z  new +done, then research$'
  log_has '^2026-01-01T10:22:00Z  research +done, then closed +2m 00s$'
  log_has '^    in all: 6k in \(99% from cache\), 600 out, ≈\$0\.40 at API prices$'
  case $out in *merged*) fail "the log says merged for a research card: $out" ;; esac
  out=$("$E" task log demo --json) || fail "task log --json with no card exited non-zero"
  j_holds '[.cards[] | select(.card == "ABC-122") | [.state, .stand, .word]] == [["closed", null, null]]' \
    "the list's JSON does not show the card as closed" .cards
  out=$("$E" task log demo) || fail "task log with no card exited non-zero"
  log_has '^ABC-122 +closed +for [0-9]+d [0-9]{2}h, 7k tokens, ≈\$0\.40 at API prices$'
}

# A card the human closes as done during its write-up has its figures as a
# research card's: the turns before the question on the question's row, and
# those after the human's answer on the end. What the agent says once it
# has recorded the end counts on the end too, since its turn follows the
# answer. The log shows the end as closed, and the card's figures are whole.
# Before this change that last turn followed the end and was on no row.
case_log_gives_a_closed_write_up_cards_figures() {
  demo; make_store
  local w
  w=$(transcript s1)
  put 2026-01-01T10:00:00Z new done define
  reading ABC-122 write-up subscription s1 0
  first_read s1 2026-01-01T10:00:05Z
  put 2026-01-01T10:01:00Z define done plan
  turn_line "$w" msg_w1 2026-01-01T10:05:00Z 10 100 1000 0
  reading ABC-122 write-up subscription s1 0.10
  put 2026-01-01T10:10:00Z plan needs-human
  put 2026-01-01T10:20:00Z plan answered '' 'it is done: close it'
  turn_line "$w" msg_w2 2026-01-01T10:21:00Z 20 200 2000 0
  reading ABC-122 write-up subscription s1 0.25
  put 2026-01-01T10:22:00Z plan done merged
  turn_line "$w" msg_w3 2026-01-01T10:22:30Z 30 300 3000 0
  reading ABC-122 write-up subscription s1 0.40
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
  j_holds '[.steps[] | .step + " " + .status] == ["new done", "define done", "plan needs-human", "plan answered", "plan done"]' \
    "the rows are not the five put in" '[.steps[] | .step + " " + .status]'
  j_holds '[.steps[].tokens.total] == [0, 0, 1110, 0, 5550] and [.steps[].cost.usd * 1000000 | round] == [0, 0, 100000, 0, 300000]' \
    "the plan rows do not have the write-up agent's turns" '[.steps[] | [.tokens.total, .cost.usd]]'
  j_holds '.current == null and .spent.partial == false and .spent.tokens.total == 6660
    and (.spent.cost.usd * 1000000 | round) == 400000' \
    "the card's figures are not whole" '[.current, .spent]'
  j_holds '.state == "closed" and .word == "Closed" and .stand == null and .mark == null' \
    "the card is not shown as closed" '{state, word, stand, mark}'
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero"
  log_has '^2026-01-01T10:22:00Z  plan +done, then closed +2m 00s$'
  log_has '^    in all: 6k in \(99% from cache\), 600 out, ≈\$0\.40 at API prices$'
  case $out in *merged*) fail "the log says merged for a card closed during its write-up: $out" ;; esac
}

# A quick card's rows go by its write-up agent's session, as a write-up's
# rows do, so each has its figures from the cost file: the turns before its
# question on the question's row, and those after the human's answer on the
# approval. What the agent says once the approval is recorded, as it runs
# task start, is the step the card is in, start, as after breakdown's
# approval. task log lists the quick question with its options, the human's
# answer and quick done, then start, and no line saying the setting approved
# the card: the human did, with their answer.
case_log_gives_a_quick_cards_figures_and_the_humans_approval() {
  demo; make_store
  local w
  w=$(transcript s1)
  put 2026-01-01T10:00:00Z new done quick
  reading ABC-122 write-up subscription s1 0
  first_read s1 2026-01-01T10:00:05Z
  turn_line "$w" msg_q1 2026-01-01T10:05:00Z 10 100 1000 0
  reading ABC-122 write-up subscription s1 0.10
  q "insert into handoffs (at, space, card, step, status, summary, question, options)
    values ('2026-01-01T10:10:00Z', 'demo', 'ABC-122', 'quick', 'needs-human', 'fix, one line.',
      'Approve ABC-122 on the quick path, and start its build phase?',
      'approve and start | take the full write-up instead | change something');"
  put 2026-01-01T10:20:00Z quick answered '' 'approve and start'
  turn_line "$w" msg_q2 2026-01-01T10:21:00Z 20 200 2000 0
  reading ABC-122 write-up subscription s1 0.25
  put 2026-01-01T10:22:00Z quick done start
  turn_line "$w" msg_q3 2026-01-01T10:22:30Z 30 300 3000 0
  reading ABC-122 write-up subscription s1 0.40
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
  j_holds '[.steps[] | .step + " " + .status] == ["new done", "quick needs-human", "quick answered", "quick done"]' \
    "the rows are not the four put in" '[.steps[] | .step + " " + .status]'
  j_holds '[.steps[].tokens.total] == [0, 1110, 0, 2220] and [.steps[].cost.usd * 1000000 | round] == [0, 100000, 0, 150000]' \
    "the quick rows do not have the write-up agent's turns" '[.steps[] | [.tokens.total, .cost.usd]]'
  j_holds '.current.step == "start" and .current.tokens.total == 3330' \
    "the turns after the approval are not the step the card is in" .current
  j_holds '.spent.partial == false and .spent.tokens.total == 6660 and (.spent.cost.usd * 1000000 | round) == 400000' \
    "the card's figures are not whole" .spent
  j_holds '[.steps[].approved] == [null, null, null, null]' "a row says the setting approved the card" '[.steps[].approved]'
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero"
  log_has '^2026-01-01T10:00:00Z  new +done, then quick$'
  log_has '^2026-01-01T10:10:00Z  quick +needs-human +10m 00s$'
  log_has '^    question: Approve ABC-122 on the quick path, and start its build phase\?$'
  log_has '^    options: approve and start \| take the full write-up instead \| change something$'
  log_has '^2026-01-01T10:20:00Z  quick +answered +waited 10m 00s$'
  log_has '^    answer: approve and start$'
  log_has '^2026-01-01T10:22:00Z  quick +done, then start +2m 00s$'
  log_has '^    so far in start: 3k in \(99% from cache\), 300 out'
  case $out in *'approved:'* | *'not recorded'* | *'not the whole card'*) fail "the log shows the setting's approval, or figures not recorded: $out" ;; esac
}

# --- how many cards are at each step, for the Step counts section -----------

# The counts in the list's JSON in $out, a step to a line: its name, how many
# cards are on it, their marks between brackets, with a comma between, and
# its text.
counts() { printf '%s' "$out" | jq -r '.counts[]? | "\(.step) \(.count) [\(.marks | join(","))] \(.text)"'; }
# What they are with no card on any step.
NO_COUNTS='define 0 [] 0
plan 0 [] 0
breakdown 0 [] 0
start 0 [] 0 held
refresh 0 [] 0
build 0 [] 0
review 0 [] 0
pr 0 [] 0'
# Read demo's list of cards again, into $out, and fail unless its counts have
# the steps $2 and no other with a card on it: each as `<step> <count>
# [<marks>]`, the marks with a comma between, with `; ` between two steps, in
# the order of the steps, or nothing when no step has a card. The counts must
# also name the eight steps in order, each with its count as its text, and
# start with how many are held. $1 says what the case is.
counts_are() {
  local what=$1 got
  out=$("$E" task log demo --json) || { fail "$what: task log --json exited non-zero: $out"; return; }
  got=$(printf '%s' "$out" |
    jq -r '[.counts[]? | select(.count > 0) | "\(.step) \(.count) [\(.marks | join(","))]"] | join("; ")')
  [ "$got" = "$2" ] || fail "$what: the counts are '$got', not '$2'"
  got=$(printf '%s' "$out" | jq -r '[.counts[]? | .step] | join(" ")')
  [ "$got" = 'define plan breakdown start refresh build review pr' ] || fail "$what: the counts name the steps '$got'"
  printf '%s' "$out" | jq -e '[.counts[]? | .text == (if .step == "start" then "\(.count) held" else "\(.count)" end)] | all' >/dev/null ||
    fail "$what: a step's text is not its count: $(counts)"
}

# The list's JSON counts the cards at each step, for the Step counts section:
# counts names the eight steps in order, each with how many cards are on it,
# a mark for each card and its text. With no store, with only another space's
# cards and with only merged ones, every step has 0 and no marks. A card
# stands on the step that comes next after one that is done, or on the step
# of its question, its answer or its failure, and is counted once: it moves
# from define to pr as its hand-offs are recorded, and is on no step once its
# pull requests have merged. With no Herdr to ask, a step under way is marked
# working, a question needs-human and a failure stuck, and so are pull
# requests nothing can watch. Before this change the list had no counts.
case_log_counts_the_cards_at_each_step() {
  demo
  out=$("$E" task log demo --json) || fail "task log --json exited non-zero with no store"
  [ "$(counts)" = "$NO_COUNTS" ] || fail "with no store, the counts are: $(counts)"
  j_is '.counts | length' 8; j_is '.cards | length' 0
  "$E" space new other >/dev/null
  printf '%s\n' "$DONE_BLOCK" | "$E" task handoff other ABC-1 >/dev/null
  out=$("$E" task log demo --json) || fail "task log --json exited non-zero"
  [ "$(counts)" = "$NO_COUNTS" ] || fail "with only another space's cards, the counts are: $(counts)"
  put_for ABC-7 2026-01-01T09:00:00Z pr done merged
  out=$("$E" task log demo --json) || fail "task log --json exited non-zero"
  [ "$(counts)" = "$NO_COUNTS" ] || fail "with only a merged card, the counts are: $(counts)"
  j_is '.cards | length' 1
  # One card, from its start to its merge.
  put 2026-01-01T10:00:00Z new done define;         counts_are 'started' 'define 1 [working]'
  put 2026-01-01T10:01:00Z define needs-human;      counts_are 'a question at define' 'define 1 [needs-human]'
  put 2026-01-01T10:02:00Z define answered '' yes;  counts_are 'an answer at define' 'define 1 [working]'
  put 2026-01-01T10:03:00Z define done plan;        counts_are 'define done' 'plan 1 [working]'
  put 2026-01-01T10:04:00Z plan failed;             counts_are 'plan failed' 'plan 1 [stuck]'
  put 2026-01-01T10:05:00Z plan done breakdown;     counts_are 'plan done' 'breakdown 1 [working]'
  put 2026-01-01T10:06:00Z breakdown needs-human;   counts_are 'a question at breakdown' 'breakdown 1 [needs-human]'
  put 2026-01-01T10:07:00Z breakdown answered '' approve
  put 2026-01-01T10:08:00Z breakdown done start;    counts_are 'approved' 'start 1 []'
  put 2026-01-01T10:08:30Z start done refresh;      counts_are 'the work started' 'refresh 1 [working]'
  put 2026-01-01T10:08:40Z refresh needs-human;     counts_are 'a question at refresh' 'refresh 1 [needs-human]'
  put 2026-01-01T10:08:50Z refresh answered '' yes
  put 2026-01-01T10:09:00Z refresh done build;      counts_are 'refresh done' 'build 1 [working]'
  put 2026-01-01T10:10:00Z build done review;       counts_are 'build done' 'review 1 [working]'
  put 2026-01-01T10:11:00Z review done build;       counts_are 'sent back to build' 'build 1 [working]'
  put 2026-01-01T10:12:00Z build needs-human;       counts_are 'a question at build' 'build 1 [needs-human]'
  put 2026-01-01T10:13:00Z build answered '' yes
  put 2026-01-01T10:14:00Z build done review
  put 2026-01-01T10:15:00Z review failed;           counts_are 'review failed' 'review 1 [stuck]'
  put 2026-01-01T10:16:00Z review done pr;          counts_are 'review done' 'pr 1 [working]'
  # With no hc, nothing can watch its pull requests.
  put 2026-01-01T10:17:00Z pr needs-human;          counts_are 'its pull requests open, no hc' 'pr 1 [stuck]'
  put 2026-01-01T10:18:00Z pr answered '' merged;   counts_are 'an answer at pr' 'pr 1 [working]'
  put 2026-01-01T10:19:00Z pr done merged;          counts_are 'merged' ''
  [ "$(counts)" = "$NO_COUNTS" ] || fail "once it has merged, the counts are: $(counts)"
  # The plain list is as it was: it has no counts.
  out=$("$E" task log demo) || fail "task log exited non-zero"
  [ "$(printf '%s\n' "$out" | grep -c '')" = 3 ] || fail "the plain list is not its heading and two cards: $out"
  # A space that does not exist is still refused, in words the section shows.
  out=$("$E" task log nosuch --json 2>&1) && fail "task log --json exited zero for a space that does not exist: $out"
  [ "$out" = "ocnus: there is no ocnus space called 'nosuch'. See: ocnus space ls" ] ||
    fail "did not say there is no such space: $out"
}

# Every card on a step is counted and marked, however many there are: twelve
# cards on the build step give a count of 12, the text 12 and twelve marks,
# so that the section can show the dots that fit and "+N" for the rest beside
# the whole count. A card on another step, a merged one and another space's
# are not among them.
case_log_counts_every_card_on_a_step() {
  demo; make_store
  q 'delete from handoffs'
  "$E" space new other >/dev/null
  local i twelve=''
  for i in 1 2 3 4 5 6 7 8 9 10 11 12; do
    put_for "ABC-$i" 2026-01-01T10:00:00Z start done build
    twelve=$twelve${twelve:+,}working
  done
  put_for ABC-20 2026-01-01T10:00:00Z build done review
  put_for ABC-21 2026-01-01T10:00:00Z pr done merged
  q "insert into handoffs (at, space, card, step, status, next)
     values ('2026-01-01T10:00:00Z', 'other', 'ABC-30', 'start', 'done', 'build');"
  counts_are 'twelve cards on build' "build 12 [$twelve]; review 1 [working]"
  j_is '.counts[] | select(.step == "build") | .count' 12
  j_is '.counts[] | select(.step == "build") | .text' 12
  j_is '.counts[] | select(.step == "build") | .marks | length' 12
  j_is '.cards | length' 14
}

# A card's mark says how its agent is doing, as the section colours its dot:
# needs-human while its agent is blocked on a prompt in its tab, whatever
# kind; working while its step is under way, and for a program in its tab
# that reports no status; and stuck when the log says its agent hit an
# error, stopped without handing off or is not running. A card waiting on
# the human is needs-human whatever its tab is doing, unless its agent hit
# an error. A step that failed is stuck, unless its agent waits on a prompt.
# The marks of a step come most urgent first, whatever order its cards came
# in: stuck, then needs-human, then working.
case_log_counts_mark_each_card_by_its_agent() {
  planning
  stub_hc_status
  herdr_tabs ABC-122:t1
  local kind state
  for kind in permission question auth ''; do
    hc_term t1 blocked "$kind"
    counts_are "blocked on ${kind:-a prompt of no kind}" 'plan 1 [needs-human]'
    j_is "$CARD | .agent.state" blocked
  done
  hc_term t1 working; counts_are 'working' 'plan 1 [working]'
  hc_term t1 none;    counts_are 'a program that reports no status' 'plan 1 [working]'
  hc_term t1 error;   counts_are 'hit an error' 'plan 1 [stuck]'
  for state in done idle; do
    hc_term t1 "$state"; counts_are "its turn over, $state" 'plan 1 [stuck]'
  done
  herdr_tabs 1:t5;    counts_are 'its tab closed' 'plan 1 [stuck]'
  j_is "$CARD | .agent.state" 'not running'
  # Waiting on the human.
  put 2026-01-01T10:02:00Z plan needs-human
  counts_are 'a question, its tab closed' 'plan 1 [needs-human]'
  herdr_tabs ABC-122:t1
  hc_term t1 idle;             counts_are 'a question, its agent idle' 'plan 1 [needs-human]'
  hc_term t1 blocked question; counts_are 'a question, its agent blocked' 'plan 1 [needs-human]'
  hc_term t1 error;            counts_are 'a question, its agent hit an error' 'plan 1 [stuck]'
  # A step that failed.
  put 2026-01-01T10:03:00Z plan failed
  hc_term t1 idle;               counts_are 'failed, its agent idle' 'plan 1 [stuck]'
  hc_term t1 blocked permission; counts_are 'failed, its agent blocked' 'plan 1 [needs-human]'
  herdr_tabs 1:t5;               counts_are 'failed, its tab closed' 'plan 1 [stuck]'
  # Four cards on build, the working one first: the most urgent mark is first.
  q 'delete from handoffs'
  put_for ABC-1 2026-01-01T11:00:00Z start done build
  put_for ABC-2 2026-01-01T11:01:00Z build needs-human
  put_for ABC-3 2026-01-01T11:02:00Z start done build
  put_for ABC-4 2026-01-01T11:03:00Z build answered '' yes
  herdr_tabs abc-1-x:t1 abc-4-z:t4
  hc_term t1 working
  hc_term t4 blocked permission
  counts_are 'four cards on build' 'build 4 [stuck,needs-human,needs-human,working]'
  j_is '[.cards[] | .agent.state // "none"] | join(" ")' 'blocked not running none none'
}

# A card whose pull requests wait on the human is marked by what can see
# them, as the log says it: stuck when one is closed without merging or in
# conflict with no agent running to wake, and when nothing is watching them;
# needs-human while ocnus's watch watches them and they are open.
case_log_counts_mark_a_card_by_its_pull_requests() {
  pr_waits
  q "delete from handoffs where card = 'ABC-1'"
  merges_alive 10
  pr_tab closed
  merges_file demo ABC-122 10 open;                     counts_are 'open' 'pr 1 [needs-human]'
  merges_file demo ABC-122 10 "conflict $API7";         counts_are 'in conflict' 'pr 1 [stuck]'
  j_is "$CARD | .agent.state" conflict
  merges_file demo ABC-122 10 "closed $API7 $WEB8";     counts_are 'closed' 'pr 1 [stuck]'
  merges_file demo ABC-122 10 'failed api: HTTP 401: Bad credentials (https://api.github.com/graphql)'
  counts_are 'GitHub could not be asked' 'pr 1 [stuck]'
  merges_file demo ABC-122 10 open
  merges_alive 600;                                     counts_are 'no watch running' 'pr 1 [stuck]'
  j_is "$CARD | .agent.state" unwatched
  merges_alive 10
  : > "$TMP/core-stopped";                              counts_are 'herdr-core stopped' 'pr 1 [stuck]'
  rm "$TMP/core-stopped"
  # An agent idle in the tab is the watch's to wake for a conflict.
  pr_tab idle
  merges_file demo ABC-122 10 "conflict $API7";         counts_are 'in conflict, its agent idle' 'pr 1 [needs-human]'
}

# A card at the pr step is marked ready, which the section shows green, once
# ocnus's watch says its pull requests are ready to merge: its file says
# ready, from a pass in the last three minutes. It is needs-human while the
# file says open, or is older than that, and stuck once the watch itself has
# stopped. An agent blocked or with an error counts first, and an agent idle
# in the tab changes nothing. A ready card has no agent state: the list, the
# card's own log and their JSON show it as waiting on the human, as before.
# Of several cards at pr, ready comes after needs-human and before working.
case_log_counts_mark_a_card_ready_to_merge() {
  pr_waits
  q "delete from handoffs where card = 'ABC-1'"
  merges_alive 10
  local tab
  for tab in closed idle shell; do
    pr_tab "$tab"
    merges_file demo ABC-122 10 ready; counts_are "ready, tab $tab" 'pr 1 [ready]'
    j_is "$CARD | .agent" null; j_is "$CARD | has(\"agent\")" true
    j_is "$CARD | .state" 'waiting on the human'
    pr_as_today "ready, tab $tab"
    merges_file demo ABC-122 10 open;  counts_are "open, tab $tab" 'pr 1 [needs-human]'
  done
  pr_tab closed
  merges_file demo ABC-122 600 ready;  counts_are 'ready long ago' 'pr 1 [needs-human]'
  merges_alive 600
  merges_file demo ABC-122 10 ready;   counts_are 'ready, the watch stopped' 'pr 1 [stuck]'
  merges_alive 10
  pr_tab blocked permission;           counts_are 'ready, its agent blocked' 'pr 1 [needs-human]'
  pr_tab error;                        counts_are 'ready, its agent hit an error' 'pr 1 [stuck]'
  # Only a card whose pull requests wait on the human is ready.
  pr_tab closed
  put 2026-01-01T11:40:00Z pr answered '' 'a change'
  put 2026-01-01T11:45:00Z build needs-human
  counts_are 'a question at build, its file ready' 'build 1 [needs-human]'
  put 2026-01-01T11:50:00Z build answered '' yes
  put 2026-01-01T11:55:00Z pr needs-human
  counts_are 'at pr again' 'pr 1 [ready]'
  # Four cards at pr: one in conflict, one open, one ready and one whose
  # agent is still opening its pull requests.
  put_for ABC-2 2026-01-01T12:00:00Z review done pr
  put_for ABC-3 2026-01-01T12:01:00Z pr needs-human
  put_for ABC-4 2026-01-01T12:02:00Z pr needs-human
  core_terminals abc-2-y:t2
  hc_term t2 working
  merges_file demo ABC-3 10 open
  merges_file demo ABC-4 10 "conflict $API7"
  counts_are 'four cards at pr' 'pr 4 [stuck,needs-human,ready,working]'
  # With no jq, no agent is read and no card is ready.
  local json
  hide_cmd jq
  json=$("$E" task log demo --json)
  export PATH=$TMP/bin:/usr/bin:/bin
  out=$json
  [ "$(printf '%s' "$out" | jq -r '.counts[] | select(.step == "pr") | "\(.count) [\(.marks | join(","))]"')" = \
    '4 [needs-human,needs-human,needs-human,working]' ] || fail "with no jq, pr's counts are: $(counts)"
}

# The start row has no marks: it counts the cards that are approved and
# held, their work not yet started. A card whose latest hand-off is
# breakdown done with start next, or setup, its old name, is counted there,
# with the text "1 held", whatever its write-up tab is doing: closed, open
# with its agent's turn over, or blocked on a prompt. Once `task start`
# records its start, the card is on refresh, the first step of the build
# phase.
case_log_counts_the_cards_held_at_start() {
  demo; make_store
  q 'delete from handoffs'
  put 2026-01-01T10:02:34Z plan done breakdown
  put 2026-01-01T10:05:00Z breakdown done start
  counts_are 'approved, with no Herdr' 'start 1 []'
  j_is '.counts[] | select(.step == "start") | .text' '1 held'
  stub_hc_status
  herdr_tabs 1:t5;              counts_are 'its write-up tab closed' 'start 1 []'
  herdr_tabs ABC-122:t1
  hc_term t1 done;              counts_are 'its write-up tab open' 'start 1 []'
  hc_term t1 blocked question;  counts_are 'its write-up agent blocked' 'start 1 []'
  j_is "$CARD | .agent.state" blocked
  j_is '.counts[] | select(.step == "start") | .text' '1 held'
  put_for ABC-5 2026-01-01T10:06:00Z breakdown done setup
  counts_are 'a second card, held under its old name' 'start 2 []'
  j_is '.counts[] | select(.step == "start") | .text' '2 held'
  herdr_tabs abc-122-fix-it:t2
  hc_term t2 working
  put 2026-01-01T11:00:00Z start done refresh
  counts_are 'once task start has recorded its start' 'start 1 []; refresh 1 [working]'
  j_is '.counts[] | select(.step == "start") | .text' '1 held'
}

# The question ocnus's watch asks about a card it could not start, as a
# canceled card holds it (chain.sh), put in as the watch records it: start
# needs-human at $1, with the question $2 and its options.
#   watch_question <time> <question>
watch_question() {
  q "insert into handoffs (at, space, card, step, status, summary, question, options)
    values ('$1', 'demo', 'ABC-122', 'start', 'needs-human', 'Recorded by ocnus''s watch.', '$2',
      'remove the relation in Linear, then start ABC-122 with: ocnus task start demo ABC-122 | cancel ABC-122 in Linear');"
}

# The watch's question is no step's work, so its row has no time, and reads
# as a question. The card waits on the human: the list shows the question in
# place of where it stands, as an agent state of its own, asked, which the
# Cards panel marks with the question in its tooltip, whether Herdr's tabs
# are read or not, and the card's own log ends with it. The card list words
# it Asking, as any other question, not Stuck, as it would an agent state. The card is still
# held at start, with no mark. The human's answer, start answered, is timed
# as the wait it ends, and no agent is looked for to take it, though the
# write-up tab is open, its agent's turn over: no step is under way. Once
# the card starts, it shows as started, its start timing nothing.
case_log_shows_the_watchs_question_about_a_held_card() {
  demo; make_store
  q 'delete from handoffs'
  local question='ABC-4, which blocks ABC-122, was canceled, so ABC-122 cannot start while that relation stays. What should happen to ABC-122?'
  local label tabs
  label="waiting on the human: $question"
  put 2026-01-01T10:05:00Z breakdown done start
  watch_question 2026-01-01T11:00:00Z "$question"
  for tabs in none read; do
    if [ "$tabs" = read ]; then
      stub_hc_status
      herdr_tabs ABC-122:t1
      hc_term t1 done
    fi
    out=$("$E" task log demo) || fail "task log exited non-zero, with Herdr's tabs $tabs"
    printf '%s\n' "$out" | grep -F "$label for " | grep -Eq '^ABC-122 .* for [0-9]+d [0-9]{2}h, tokens not recorded$' ||
      fail "with Herdr's tabs $tabs, the list does not show the question in place of where the card stands: $out"
    out=$("$E" task log demo --json) || fail "task log --json exited non-zero, with Herdr's tabs $tabs"
    j_is "$CARD | .state" 'waiting on the human'
    j_is "$CARD | [.step, .status] | join(\" \")" 'start needs-human'
    j_is "$CARD | .agent.state" asked
    j_is "$CARD | .agent.label" "$label"
    j_is "$CARD | [.agent.kind, .agent.tab] | map(tostring) | join(\" \")" 'null null'
    j_is "$CARD | .agent.pulls | length" 0
    j_is "$CARD | .waiting | startswith(\"waiting on the human for \")" true
    # The card list words it as any other question, with no agent running.
    shows_are "the watch's question, with Herdr's tabs $tabs" ABC-122 'start false Asking needs-human 1'
  done
  counts_are "the watch's question" 'start 1 []'
  out=$("$E" task log demo ABC-122) || fail "task log for the card exited non-zero"
  log_has '^2026-01-01T11:00:00Z  start +needs-human$'
  log_has "^    question: ABC-4, which blocks ABC-122, was canceled"
  log_has '^    waiting on the human for '
  printf '%s\n' "$out" | tail -n 1 | grep -qF "    now: $label, for " || fail "the card's log does not end with the question: $out"
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json for the card exited non-zero"
  j_is '.steps[1].kind' step; j_is '.steps[1].label' 'start asked a question'
  j_is '.steps[1].seconds' null; j_is '.steps[1].took' ''; j_is '.steps[1].question' "$question"
  j_is .state 'waiting on the human'; j_is .agent.state asked; j_is .agent.label "$label"

  # The human answers it, half an hour later.
  put 2026-01-01T11:30:00Z start answered '' 'cancel ABC-122 in Linear'
  out=$("$E" task log demo --json) || fail "task log --json exited non-zero once answered"
  j_is "$CARD | .agent" null; j_is "$CARD | .state" answered
  counts_are "the watch's question answered" 'start 1 []'
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json for the card exited non-zero once answered"
  j_is '.steps[2].kind' wait; j_is '.steps[2].label' answered
  j_is '.steps[2].seconds' 1800; j_is '.steps[2].took' 'waited 30m 00s'
  j_is .agent null; j_is .waiting null
  shows_are "the watch's question answered" ABC-122 'start false null null null'
  out=$("$E" task log demo ABC-122) || fail "task log for the card exited non-zero once answered"
  log_has '^2026-01-01T11:30:00Z  start +answered +waited 30m 00s$'
  case $out in *'now:'*) fail "the card's log says what an agent is doing, though none runs: $out" ;; esac

  # The card starts.
  herdr_tabs abc-122-fix-it:t2
  hc_term t2 working
  put 2026-01-01T12:00:00Z start done refresh
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json for the card exited non-zero once started"
  j_is '.steps[3].kind' start; j_is '.steps[3].label' started; j_is '.steps[3].seconds' null
  j_is .state started
  counts_are 'the card started' 'refresh 1 [working]'
  shows_are 'the card started' ABC-122 'refresh true Working working 3'
}

# --- what the card list shows of each card ----------------------------------

# The card list in Herdr draws, for each card, what the list's JSON gives it
# beside where it stands and its agent: stand, the step it stands on;
# running, whether a tab ocnus opened for it is open for the phase still
# going on; word, its status in the list; mark, the word's colour, as the
# counts name their marks; and need, the word's place in the order of need.

# What the card list would show of the card $1, ABC-122 when left out, from
# the list's JSON in $out: where it stands, whether it is running, its word,
# its mark and its need, a space between, and null for what it has none of.
card_shows() {
  printf '%s' "$out" | jq -r --arg c "${1:-ABC-122}" \
    '.cards[] | select(.card == $c) | "\(.stand) \(.running) \(.word) \(.mark) \(.need)"'
}
# Read demo's list again, into $out, and fail unless the card list would show
# the card $2 as $3, as card_shows gives it. $1 says what the case is.
shows_are() {
  out=$("$E" task log demo --json) || { fail "$1: task log --json exited non-zero: $out"; return; }
  local got
  got=$(card_shows "$2")
  [ "$got" = "$3" ] || fail "$1: the card list would show $2 as '$got', not '$3'"
}
# Read demo's list again, into $out, and fail unless ABC-122 stands on $2,
# null for none, and the counts have a card on that step alone: it is the
# only card on a step. $1 says what the case is.
stands_on() {
  out=$("$E" task log demo --json) || { fail "$1: task log --json exited non-zero: $out"; return; }
  [ "$(j "$CARD | .stand")" = "$2" ] || fail "$1: ABC-122 stands on '$(j "$CARD | .stand")', not '$2'"
  local counted
  counted=$(j '[.counts[] | select(.count > 0) | .step] | join(" ")')
  [ "$counted" = "${2#null}" ] || fail "$1: the counts have a card on '$counted', and ABC-122 stands on '$2'"
}
# Read demo's list again, into $out, and fail unless ABC-122's running is $2.
# $1 says what the case is.
is_running() {
  out=$("$E" task log demo --json) || { fail "$1: task log --json exited non-zero: $out"; return; }
  [ "$(j "$CARD | .running")" = "$2" ] || fail "$1: ABC-122's running is '$(j "$CARD | .running")', not $2"
}
# Read demo's list again, into $out, and fail unless ABC-122's word, mark and
# need are $2, a space between. $1 says what the case is.
word_is() {
  out=$("$E" task log demo --json) || { fail "$1: task log --json exited non-zero: $out"; return; }
  local got
  got=$(j "$CARD | \"\(.word) \(.mark) \(.need)\"")
  [ "$got" = "$2" ] || fail "$1: ABC-122's word, mark and need are '$got', not '$2'"
}
# ABC-122's step $2 asks the human a question at the time $1, with the
# options $3, as an agent records it.
#   asks_at <time> <step> <options>
asks_at() {
  q "insert into handoffs (at, space, card, step, status, question, options)
     values ('$1', 'demo', 'ABC-122', '$2', 'needs-human', 'Which one?', '$3');"
}
# The options sdlc-breakdown and sdlc-pr record when they ask for the
# approval and wait for the merge, as test/skills-breakdown.sh and
# test/skills-pr.sh pin them.
APPROVE='approve | change breakdown | change plan | change specification'
MERGE='merged | a change you want made | stop here'

# Each card of the list's JSON stands on a step, by the rule the counts
# place it by: the step that comes next after one that is done, with setup,
# start's old name, as start, and otherwise the step that asked, was answered
# or failed. Once its pull requests have merged it stands on none, and its
# stand is null. It is counted on that step, its for is as it was, and the
# plain list says nothing of it. Before this change the list had no stand.
case_log_gives_the_step_each_card_stands_on() {
  demo; make_store
  q 'delete from handoffs'
  put 2026-01-01T10:00:00Z new done define;        stands_on 'started' define
  put 2026-01-01T10:01:00Z define needs-human;     stands_on 'a question at define' define
  put 2026-01-01T10:02:00Z define answered '' yes; stands_on 'an answer at define' define
  put 2026-01-01T10:03:00Z define done plan;       stands_on 'define done' plan
  put 2026-01-01T10:04:00Z plan failed;            stands_on 'plan failed' plan
  put 2026-01-01T10:05:00Z plan done breakdown;    stands_on 'plan done' breakdown
  put 2026-01-01T10:06:00Z breakdown needs-human;  stands_on 'a question at breakdown' breakdown
  put 2026-01-01T10:07:00Z breakdown answered '' approve
  put 2026-01-01T10:08:00Z breakdown done start;   stands_on 'approved' start
  put 2026-01-01T10:08:30Z start done refresh;     stands_on 'the work started' refresh
  put 2026-01-01T10:08:40Z refresh needs-human;    stands_on 'a question at refresh' refresh
  put 2026-01-01T10:08:50Z refresh answered '' yes
  put 2026-01-01T10:09:00Z refresh done build;     stands_on 'refresh done' build
  put 2026-01-01T10:10:00Z build done review;      stands_on 'build done' review
  put 2026-01-01T10:11:00Z review done build;      stands_on 'sent back to build' build
  put 2026-01-01T10:12:00Z build done review
  put 2026-01-01T10:16:00Z review done pr;         stands_on 'review done' pr
  put 2026-01-01T10:17:00Z pr needs-human;         stands_on 'its pull requests open' pr
  j "$CARD | .for" | grep -Eq '^[0-9]+d [0-9]{2}h$' || fail "ABC-122 has stood there for '$(j "$CARD | .for")'"
  put 2026-01-01T10:19:00Z pr done merged;         stands_on 'merged' null
  j_is "$CARD | .state" merged; j_is "$CARD | has(\"stand\")" true
  q 'delete from handoffs'
  put 2026-01-01T10:08:00Z breakdown done setup;   stands_on 'approved, under the old name' start
  out=$("$E" task log demo) || fail "task log exited non-zero"
  [ "$(printf '%s\n' "$out" | grep -c '')" = 2 ] || fail "the plain list is not its heading and one card: $out"
  log_has '^ABC-122 +breakdown done, then setup +for [0-9]+d [0-9]{2}h, tokens not recorded$'
}

# A card is running while a tab ocnus opened for it is open for the phase
# that is going on, whatever its agent is doing there: its write-up tab until
# the card is approved, and at start while its write-up agent still works, is
# blocked or hit an error; then its task's tab, from the start until its pull
# requests have merged. It is not running with that tab closed, at start once
# its write-up agent's turn is over, once it has merged, and when Herdr's
# tabs cannot be read. Before this change the list had no running.
#
# The list gives each card its below too, the slice below a stacked slice
# (test/stack.sh). This store has no stacks table, which only a stacked start
# makes: the card is built on no other, so its below is null, and reading the
# log makes no table.
case_log_says_which_cards_are_running() {
  planning
  herdr_tabs ABC-122:t1
  hc_term t1 working
  is_running 'no hc' false
  stub_hc_status
  is_running 'its write-up tab open, its agent working' true
  j_is "$CARD | [has(\"below\"), .below] | tojson" '[true,null]'
  [ "$(q "select count(*) from sqlite_master where name = 'stacks'")" = 0 ] || fail "reading the log made a stacks table"
  herdr_as stopped;   is_running 'Herdr not running, and herdr-core unable to list its terminals' false
  herdr_as running 1; is_running 'herdr-app ls failing' false
  herdr_as running
  hide_cmd jq
  out=$("$E" task log demo --json)
  export PATH=$TMP/bin:/usr/bin:/bin
  [ "$(j "$CARD | .running")" = false ] || fail "with no jq, ABC-122's running is '$(j "$CARD | .running")'"
  local state
  for state in working idle done error; do
    hc_term t1 "$state"; is_running "its write-up tab open, its agent $state" true
  done
  hc_term t1 blocked question; is_running 'its write-up tab open, its agent blocked' true
  hc_term t1 none '' shell;    is_running 'its write-up tab open, its own shell in front' true
  herdr_tabs 1:t5;             is_running 'its write-up tab closed' false
  put 2026-01-01T10:02:00Z plan needs-human
  herdr_tabs ABC-122:t1
  hc_term t1 idle;             is_running 'a question, its tab open' true
  herdr_tabs 1:t5;             is_running 'a question, its tab closed' false
  put 2026-01-01T10:03:00Z plan answered '' yes
  put 2026-01-01T10:04:00Z plan done breakdown
  put 2026-01-01T10:05:00Z breakdown done start
  herdr_tabs ABC-122:t1
  for state in working blocked error; do
    hc_term t1 "$state"; is_running "at start, its write-up agent $state" true
  done
  for state in done idle; do
    hc_term t1 "$state"; is_running "at start, its write-up agent's turn over, $state" false
  done
  hc_term t1 none '' shell;    is_running 'at start, its write-up agent gone' false
  hc_term t1 none;             is_running 'at start, a program that reports nothing' false
  herdr_tabs 1:t5;             is_running 'at start, its write-up tab closed' false
  put 2026-01-01T11:00:00Z start done build
  herdr_tabs ABC-122:t1 abc-122-fix-it:t2
  hc_term t1 working
  hc_term t2 working;          is_running "the task's tab open, the write-up tab beside it" true
  herdr_tabs abc-122-fix-it:t2; is_running "the task's tab open alone" true
  herdr_tabs ABC-122:t1;       is_running 'the write-up tab open alone, once the work has started' false
  put 2026-01-01T11:20:00Z build done review
  put 2026-01-01T11:25:00Z review done pr
  put 2026-01-01T11:26:30Z pr needs-human
  herdr_tabs abc-122-fix-it:t2
  hc_term t2 idle;             is_running 'its pull requests waiting on the human, its tab open' true
  put 2026-01-01T12:00:00Z pr done merged
  is_running 'merged, its tab still open' false
}

# Each card of the list's JSON has a word, the first of these that holds,
# with its mark and its need:
#   Stuck       stuck        0  the log gives its agent a state other than
#                               blocked, or its step failed
#   Permission  needs-human  1  its agent is blocked on a permission prompt
#   Approve?    needs-human  1  breakdown asks the human to approve the card
#   Asking      needs-human  1  its agent is blocked otherwise, or it asks
#                               another question
#   Working     working      3  it is running
# Before this change the list had none of them.
case_log_gives_each_card_its_word() {
  planning
  stub_hc_status
  herdr_tabs ABC-122:t1
  hc_term t1 working;            word_is 'its step under way' 'Working working 3'
  hc_term t1 error;              word_is 'its agent hit an error' 'Stuck stuck 0'
  hc_term t1 idle;               word_is 'its agent stopped' 'Stuck stuck 0'
  hc_term t1 none '' shell;      word_is 'its agent gone, its tab open' 'Stuck stuck 0'
  herdr_tabs 1:t5;               word_is 'its tab closed' 'Stuck stuck 0'
  herdr_tabs ABC-122:t1
  hc_term t1 blocked permission; word_is 'a permission prompt' 'Permission needs-human 1'
  local kind
  for kind in question auth ''; do
    hc_term t1 blocked "$kind";  word_is "its agent blocked on ${kind:-a prompt of no kind}" 'Asking needs-human 1'
  done
  hc_term t1 none;               word_is 'a program that reports nothing' 'Working working 3'
  asks_at 2026-01-01T10:02:00Z plan 'show them | hide them'
  hc_term t1 idle;               word_is 'a question' 'Asking needs-human 1'
  herdr_tabs 1:t5;               word_is 'a question, its tab closed' 'Asking needs-human 1'
  asks_at 2026-01-01T10:03:00Z breakdown "$APPROVE"
  word_is 'the approval, its tab closed' 'Approve? needs-human 1'
  herdr_tabs ABC-122:t1
  hc_term t1 idle;               word_is 'the approval' 'Approve? needs-human 1'
  hc_term t1 blocked question;   word_is 'the approval, its agent blocked on a question' 'Approve? needs-human 1'
  hc_term t1 blocked permission; word_is 'the approval, its agent on a permission prompt' 'Permission needs-human 1'
  hc_term t1 error;              word_is 'the approval, its agent hit an error' 'Stuck stuck 0'
  hc_term t1 idle
  asks_at 2026-01-01T10:04:00Z breakdown '  approve it | change plan'
  word_is 'the approval, its first option padded' 'Approve? needs-human 1'
  for kind in 'change plan | approve' 'Approve | change plan' 'approve'; do
    asks_at 2026-01-01T10:05:00Z breakdown "$kind"
    case $kind in approve) word_is 'the approval, its one option' 'Approve? needs-human 1' ;;
      *) word_is "another question at breakdown: $kind" 'Asking needs-human 1' ;; esac
  done
  asks_at 2026-01-01T10:06:00Z plan "$MERGE"
  word_is "a question at plan whose first option is merged" 'Asking needs-human 1'
  put 2026-01-01T10:07:00Z plan failed
  word_is 'failed, its agent idle' 'Stuck stuck 0'
  hc_term t1 blocked permission; word_is 'failed, its agent on a permission prompt' 'Stuck stuck 0'
  herdr_tabs 1:t5;               word_is 'failed, its tab closed' 'Stuck stuck 0'
}

# Pull requests that wait on the human have the word Merge?, and need 2:
# marked needs-human, and ready once ocnus's watch says they are ready to
# merge, as the counts mark it. That holds with the task's tab closed or its
# agent idle, while nothing in the log says otherwise: one closed without
# merging or in conflict with no agent running, or nothing watching them,
# is Stuck, an agent blocked is Permission or Asking, and one that hit an
# error is Stuck. Another question at pr is Asking.
case_log_words_pull_requests_that_wait_on_the_human() {
  pr_waits
  q "update handoffs set options = '$MERGE' where card = 'ABC-122' and step = 'pr' and status = 'needs-human';"
  merges_alive 10
  local tab
  for tab in closed idle; do
    pr_tab "$tab"
    merges_file demo ABC-122 10 open;  word_is "open, tab $tab" 'Merge? needs-human 2'
    merges_file demo ABC-122 10 ready; word_is "ready, tab $tab" 'Merge? ready 2'
  done
  is_running 'its agent idle in its tab' true
  merges_file demo ABC-122 10 "conflict $API7"; word_is 'in conflict, its agent idle' 'Merge? needs-human 2'
  pr_tab closed
  word_is 'in conflict, no agent running' 'Stuck stuck 0'
  is_running 'its tab closed' false
  merges_file demo ABC-122 10 "closed $API7";   word_is 'closed, no agent running' 'Stuck stuck 0'
  merges_file demo ABC-122 10 ready
  merges_alive 600;                             word_is 'ready, the watch stopped' 'Stuck stuck 0'
  merges_alive 10
  pr_tab blocked question;   word_is 'ready, its agent asking in its tab' 'Asking needs-human 1'
  pr_tab blocked permission; word_is 'ready, its agent on a permission prompt' 'Permission needs-human 1'
  pr_tab error;              word_is 'ready, its agent hit an error' 'Stuck stuck 0'
  pr_tab idle
  q "update handoffs set options = 'push again | stop here' where card = 'ABC-122' and step = 'pr' and status = 'needs-human';"
  word_is 'another question at pr' 'Asking needs-human 1'
}

# A card that is not running has no word, mark or need when nothing else
# holds, and is never Working: an approved card, its write-up tab closed or
# its agent's turn over there; a card just started, its tab not open yet; a
# merged card; and a step under way with no Herdr to ask. With its tab
# closed, a card whose agent is not running is still Stuck, and one whose
# pull requests wait on the human still Merge?. Every card has the five
# keys, with no Linear key saved, as none is in a case.
case_log_gives_no_word_to_a_card_that_is_not_running() {
  demo; make_store
  q 'delete from handoffs'
  put_for ABC-1 2026-01-01T10:05:00Z breakdown done start
  put_for ABC-2 2026-01-01T10:05:00Z breakdown done start
  q "insert into handoffs (at, space, card, step, status, next)
     values (strftime('%Y-%m-%dT%H:%M:%SZ', 'now', '-3 seconds'), 'demo', 'ABC-3', 'new', 'done', 'define');"
  put_for ABC-4 2026-01-01T11:00:00Z pr done merged
  put_for ABC-5 2026-01-01T11:00:00Z start done build
  put_for ABC-6 2026-01-01T11:00:00Z review done pr
  q "insert into handoffs (at, space, card, step, status, question, options)
     values ('2026-01-01T11:30:00Z', 'demo', 'ABC-6', 'pr', 'needs-human', 'Merge them?', '$MERGE');"
  stub_core
  core_terminals ABC-2:t2
  hc_term t2 idle
  merges_alive 10
  merges_file demo ABC-6 10 open
  shows_are 'approved, its tab closed' ABC-1 'start false null null null'
  shows_are "approved, its agent's turn over" ABC-2 'start false null null null'
  shows_are 'just started, no tab yet' ABC-3 'define false null null null'
  shows_are 'merged' ABC-4 'null false null null null'
  shows_are 'its step under way, its tab closed' ABC-5 'build false Stuck stuck 0'
  shows_are 'its pull requests waiting, its tab closed' ABC-6 'pr false Merge? needs-human 2'
  j_is '[.cards[] | has("stand") and has("running") and has("word") and has("mark") and has("need")] | all' true
  j_is '[.cards[] | .running | type] | unique | join(" ")' boolean
  rm -f "$TMP/bin/hc"
  shows_are 'its step under way, no hc' ABC-5 'build false null null null'
  shows_are 'its pull requests waiting, no hc' ABC-6 'pr false Stuck stuck 0'
}

# Read demo's list again, into $out, and fail unless ABC-122's closing and
# close are $2, a space between. $1 says what the case is.
closes_are() {
  out=$("$E" task log demo --json) || { fail "$1: task log --json exited non-zero: $out"; return; }
  local got
  got=$(j "$CARD | \"\(.closing) \(.close)\"")
  [ "$got" = "$2" ] || fail "$1: ABC-122's closing and close are '$got', not '$2'"
}
# The same, for ABC-122's close alone, with no close waiting for it.
can_close() { closes_are "$1" "false $2"; }

# The card list offers Close on the row of a card while it is running, in its
# write-up phase, for research or in its build phase, when the card is Stuck,
# or its agent's turn has ended: its agent idle or done, or none running in
# its tab, as while its pull requests wait on the human to merge them. A row
# that is not Stuck has none while its agent works or is blocked on a prompt
# in its tab, or while a program there reports nothing; nor has a card that
# is not running. A card at its quick step is in its write-up phase. Before
# this change a card in its build phase had no Close, Stuck or not, and nor
# had a card at its quick step.
case_log_says_which_cards_can_be_closed() {
  planning
  stub_hc_status
  herdr_tabs ABC-122:t1
  hc_term t1 working;            can_close 'Working' false
  hc_term t1 blocked permission; can_close 'Permission' false
  hc_term t1 blocked question;   can_close 'Asking in its tab' false
  hc_term t1 none;               can_close 'a program that reports nothing' false
  hc_term t1 idle;               can_close 'Stuck, its agent stopped without handing off' true
  hc_term t1 error;              can_close 'Stuck, its agent hit an error' true
  hc_term t1 none '' shell;      can_close 'Stuck, no agent running in its tab' true
  herdr_tabs 1:t5;               can_close 'its tab closed, so not running' false
  herdr_tabs ABC-122:t1
  asks_at 2026-01-01T10:02:00Z plan 'show them | hide them'
  hc_term t1 idle;               can_close 'Asking, its agent idle' true
  hc_term t1 working;            can_close 'Asking, its agent working' false
  asks_at 2026-01-01T10:03:00Z breakdown "$APPROVE"
  hc_term t1 done;               can_close 'Approve?, its agent done' true
  hc_term t1 blocked permission; can_close 'Approve?, its agent on a permission prompt' false
  put 2026-01-01T10:04:00Z breakdown answered '' approve
  put 2026-01-01T10:05:00Z breakdown done start
  hc_term t1 error;              can_close 'approved, its write-up agent hit an error' true
  hc_term t1 idle;               can_close "approved, its write-up agent's turn over, so not running" false
  put 2026-01-01T11:00:00Z start done build
  herdr_tabs abc-122-fix-it:t2
  hc_term t2 working;            can_close 'its build phase, its agent working' false
  hc_term t2 blocked permission; can_close 'its build phase, its agent on a permission prompt' false
  hc_term t2 none;               can_close 'its build phase, a program that reports nothing' false
  hc_term t2 idle;               can_close 'its build phase, Stuck, its agent stopped without handing off' true
  j_is "$CARD | .word" Stuck
  hc_term t2 none '' shell;      can_close 'its build phase, Stuck, no agent running in its tab' true
  # Once its task's tab is closed, as Close leaves it, the card is not
  # running, so its row leaves Agents, though its write-up tab is open.
  herdr_tabs ABC-122:t1;         can_close "its build phase, its task's tab closed, so not running" false
  j_is "$CARD | .running" false
  herdr_tabs abc-122-fix-it:t2
  hc_term t2 working
  put 2026-01-01T11:20:00Z build failed
  can_close 'its build phase, its step failed' true
  j_is "$CARD | .word" Stuck
  q 'delete from handoffs'
  put 2026-01-01T10:00:00Z new done research
  herdr_tabs ABC-122:t1
  hc_term t1 working;            can_close 'research under way' false
  put 2026-01-01T10:30:00Z research failed
  hc_term t1 idle;               can_close 'research failed' true
  # A quick card's quick step is its write-up phase, in the tab named after
  # the card.
  q 'delete from handoffs'
  put 2026-01-01T10:00:00Z new done quick
  hc_term t1 working;            can_close 'its quick step under way' false
  asks_at 2026-01-01T10:10:00Z quick 'approve and start | take the full write-up instead | change something'
  hc_term t1 idle;               can_close 'its quick step, Approve?, its agent idle' true
  j_is "$CARD | .word" 'Approve?'
  hc_term t1 working;            can_close 'its quick step, Approve?, its agent working' false
  j_is '[.cards[] | (.close | type), (.closing | type)] | unique | join(" ")' boolean
  # Its pull requests wait on the human to merge them, and ocnus's watch is
  # watching them: its word is Merge?, and its build agent's turn has ended.
  q 'delete from handoffs'
  put 2026-01-01T11:00:00Z start done refresh
  put 2026-01-01T11:25:00Z review done pr
  asks_at 2026-01-01T11:26:30Z pr "$MERGE"
  stub_core
  core_terminals abc-122-fix-it:t2
  herdr_tabs abc-122-fix-it:t2
  merges_alive 10
  merges_file demo ABC-122 10 open
  hc_term t2 done;               can_close 'Merge?, its build agent done' true
  j_is "$CARD | .word" 'Merge?'
  hc_term t2 idle;               can_close 'Merge?, its build agent idle' true
  hc_term t2 working;            can_close 'Merge?, its build agent working' false
  hc_term t2 blocked question;   can_close 'its pull requests waiting, its build agent asking in its tab' false
}

# A close that waits in herdr-core for the agent's turn to end, as the card
# list's Close starts it, is a live terminal named ocnus-close-<the card in
# lower case>, for a card in its write-up phase or research, or
# ocnus-close-build-<the card in lower case>, for a card in its build phase.
# While it is live the card's closing is true, and its close too, so that its
# row keeps its button, which reads Closing…, though the agent works. Another
# card's close is not the card's, nor is the close of the phase the card is
# not in: the close of its build session while it is written up, or the close
# of its write-up session, which `task start` starts, once its build phase
# has started. Once its own has ended the card's closing is false again.
# Without hc no close is seen. Before this change the close of a card's
# write-up session marked it in its build phase too, and the close of its
# build session never did.
case_log_says_which_cards_are_closing() {
  planning
  stub_core
  core_terminals ABC-122:t1
  hc_term t1 working
  closes_are 'no close waiting, its agent working' 'false false'
  close_waits ABC-12;        closes_are "another card's close waiting" 'false false'
  close_waits ABC-122 build; closes_are 'the close of its build session waiting, in its write-up phase' 'false false'
  close_ends ABC-122 build
  close_waits ABC-122;       closes_are 'its close waiting, its agent working' 'true true'
  hc_term t1 idle;           closes_are 'its close waiting, its turn over' 'true true'
  close_ends ABC-122;        closes_are 'its close ended, its agent idle' 'false true'
  hc_term t1 working;        closes_are 'its close ended, its agent working' 'false false'
  # Its build phase has started: its agent works in its task's tab, and the
  # close `task start` started for its write-up session still waits.
  put 2026-01-01T10:04:00Z plan done breakdown
  put 2026-01-01T10:05:00Z breakdown done start
  put 2026-01-01T11:00:00Z start done refresh
  core_terminals ABC-122:t1 abc-122-fix-it:t2
  hc_term t1 working; hc_term t2 working
  close_waits ABC-12 build
  close_waits ABC-122;       closes_are 'the close of its write-up session waiting, in its build phase' 'false false'
  close_waits ABC-122 build; closes_are 'its close waiting, its build agent working' 'true true'
  hc_term t2 idle;           closes_are "its close waiting, its build agent's turn over" 'true true'
  close_ends ABC-122 build;  closes_are 'its close ended, its build agent idle' 'false true'
  hc_term t2 working;        closes_are 'its close ended, its build agent working' 'false false'
  close_waits ABC-122 build
  rm -f "$TMP/bin/hc"
  closes_are 'its close waiting, no hc' 'false false'
}

# The Step counts section draws the counts that `ocnus task log <space>
# --json` gives, for the space that is showing, and holds no rules of its
# own: it names no step, no status and no agent state outside the sample
# that `herdr-app check` draws, counts no card itself, runs ocnus, or the
# copy it is linked from, and nothing else, and reads no file. It looks every
# 2 seconds, reads again every 6, and at once when Herdr's tabs in the space
# have changed, and not while the window is hidden. Each mark has the colour
# the README gives it: red for stuck, amber for needs-human, green for ready
# and blue for working. In place of the rows it has a line for a space that
# is not an ocnus space, and one for an ocnus too old to give the counts. The
# sample holds every mark, a row with more dots than fit, and a held count.
# While the Dashboard shows, which it tells by the folder `space ls --json`
# gives under the key dashboard, it reads every space's counts from `task log
# --all --json`, and draws each space's name over its rows, in a list that
# scrolls; its sample is the Dashboard, with two spaces and one that could
# not be read.
case_step_counts_mod_asks_ocnus() {
  local f=$ROOT/herdr/mods/step-counts/main.js code sample look runner rest runs want
  [ -f "$f" ] || { fail "there is no herdr/mods/step-counts/main.js"; return; }
  for want in '["task", "log", space, "--json"]' '["space", "ls", "--json"]' \
    '["task", "log", "--all", "--json"]' 'this.dashboard = dashboardOf(r.stdout)' 'folder === this.dashboard' \
    '.overflow_y_scroll()' \
    'const LINKED_AT = "/herdr/mods/step-counts";' '${appHome()}/mods/step-counts' \
    'cx.timer.every(LOOK_MS, ' '"This space is not an ocnus space."' \
    'const OLD_CLI = "This ocnus is too old for the step counts. Run: ocnus update";' \
    'stuck: t.ansi1' '"needs-human": t.ansi3' 'ready: t.ansi2' 'working: t.ansi4' \
    '.border_t(1).border_color(t.border)' '`+${'; do
    grep -qF -- "$want" "$f" || fail "main.js does not have: $want"
  done
  grep -qE '^const LOOK_MS = 2000;' "$f" || fail "main.js does not look every 2 seconds"
  grep -qE '^const REREAD_MS = 6000;' "$f" || fail "main.js does not read again every 6 seconds"
  # Its code, without comments or the sample `herdr-app check` draws.
  code=$(awk '/^const SAMPLE = /{ skip = 1 } !skip && !/^ *\/\//{ print } skip && /^};/{ skip = 0 }' "$f")
  for want in '"define"' '"plan"' '"breakdown"' '"start"' '"build"' '"review"' '"pr"' '"merged"' '"setup"' \
    held '"done"' '"failed"' '"answered"' '"blocked"' '"error"' '"stopped"' '"not running"' '"unwatched"' \
    '"conflict"' '"closed"' '.cards' '.agent' '.next' ocnus.db readTextFile writeTextFile watchFolder; do
    case $code in *"$want"*) fail "main.js names $want outside its sample: that is ocnus's to say" ;; esac
  done
  # What it reads again for, and when it does not read.
  look=$(printf '%s\n' "$code" | awk '/^  look\(cx\) \{/{ on = 1 } on { print } on && /^  }/{ exit }')
  [ -n "$look" ] || { fail "main.js has no look(cx)"; return; }
  for want in 'herdrSees(' 'Date.now() - this.readAt >= REREAD_MS' 'seen !== this.seen' \
    'window()?.visible === false' 'narrow()'; do
    case $look in *"$want"*) ;; *) fail "look() does not have: $want" ;; esac
  done
  # It runs a command only in ocnus(): ocnus, and readlink to find the copy
  # it is linked from, and nothing else.
  runner=$(printf '%s\n' "$code" | awk '/^  async ocnus\(args\) \{/{ on = 1 } on { print } on && /^  }/{ exit }')
  [ -n "$runner" ] || { fail "main.js has no ocnus(args)"; return; }
  rest=$(printf '%s\n' "$code" | awk '/^  async ocnus\(args\) \{/{ on = 1 } !on { print } on && /^  }/{ on = 0 }')
  case $rest in *'exec('*) fail "main.js runs a command outside ocnus(): $(printf '%s\n' "$rest" | grep -F 'exec(')" ;; esac
  runs=$(printf '%s\n' "$runner" | grep -o 'exec([^,]*' | grep -vx 'exec(this\.cmd' | grep -vx 'exec("readlink"')
  [ -z "$runs" ] || fail "ocnus() runs something other than ocnus: $runs"
  # The sample: every mark, a row of twelve, and a held count.
  sample=$(awk '/^const SAMPLE = /{ on = 1 } on { print } on && /^};/{ exit }' "$f")
  for want in '"stuck"' '"needs-human"' '"ready"' '"working"' 'count: 12' 'held"' \
    'space: "demo"' 'space: "other"' 'error: "'; do
    case $sample in *"$want"*) ;; *) fail "main.js's sample does not have: $want" ;; esac
  done
  for want in define plan breakdown start build review pr; do
    case $sample in *"step: \"$want\""*) ;; *) fail "main.js's sample has no row for $want" ;; esac
  done
}

# The code of the method $2 of the mod's code in $1: from its first line,
# which starts with two spaces and $2, to the line that closes it.
mod_method() { printf '%s\n' "$1" | awk -v m="  $2" 'index($0, m) == 1 { on = 1 } on { print } on && /^  }$/ { exit }'; }

# The card list. The order of Agents' rows, and how far in each starts, is
# worked out in order.js, which imports nothing, so node runs it here. What
# main.js runs and draws is read from its source, since only Herdr can run
# it.
CARD_LIST=$ROOT/herdr/mods/card-list

# node, which runs order.js: the binary of the one on the PATH the run starts
# with, as test/ocnus-banner.sh finds it, since setup narrows the PATH to
# /usr/bin and /bin. Empty when there is no node.
NODE=$(node -p 'process.execPath' 2>/dev/null) || NODE=

# order_js <checks>: what node prints for the checks, which are JavaScript run
# after order.js as one module, so they call what it exports by name. Fails,
# saying why, when there is no node or no order.js.
order_js() {
  [ -n "$NODE" ] ||
    { echo "there is no node on the PATH the tests started with, and it takes one to run order.js"; return 1; }
  [ -f "$CARD_LIST/order.js" ] || { echo "there is no herdr/mods/card-list/order.js"; return 1; }
  { cat "$CARD_LIST/order.js"; printf '\n%s\n' "$1"; } | "$NODE" --input-type=module 2>&1
}

# Agents draws a card that is built on another running card, as a stacked
# slice is on the slice below, under that card's row, a level further in for
# each card its row is drawn under. order.js gives the running cards in the
# order of their rows, each with its depth, from the below that `task log
# --json` gives each card:
#   - A card whose below names a running card comes right after it, a level
#     deeper, whichever of the two the order of need, or of their IDs, would
#     put first, and a chain of three is at depths 0, 1 and 2 in the order
#     its cards are built. IDs match whatever their case.
#   - A stack is one group, where the first of its cards would be in the
#     order of need: before an Asking card while its top card is Stuck, and
#     after it once that card is Working, with the card the others are built
#     on first each time. Two cards built on the same card come in the order
#     of their IDs, each followed by the cards built on it. With no below, the
#     rows come as before: by need, then by ID, read as a number.
#   - A card built on one that is not running, or that the log does not have,
#     is at depth 0, with that card's ID as its on, for the note on its row.
#     A card built on none, and one drawn under the card it is built on, have
#     none.
#   - Every running card has one row, and no other card has one, also when
#     cards name each other in a ring: the one of them with the lowest ID is
#     then at depth 0, and keeps its on. The cards it is given are left as
#     they were.
case_card_list_keeps_a_stack_together() {
  local out want
  out=$(order_js '
    const card = (card, need, below = null, running = true) => ({ card, need, below, running });
    const plain = (card, need) => ({ card, need, running: true });
    const show = (cards) => agentOrder(cards)
      .map((r) => r.c.card + "@" + r.depth + (r.on === null ? "" : "(on " + r.on + ")")).join(" ");
    console.log("two:", [
      [card("ABC-2", 3, "ABC-1"), card("ABC-1", 3)],
      [card("ABC-2", 0, "ABC-1"), card("ABC-1", 3)],
      [card("ABC-1", 3, "ABC-2"), card("ABC-2", 0)],
      [card("ABC-1", 0, "ABC-2"), card("ABC-2", 3)],
      [card("ABC-2", 3, "abc-1"), card("ABC-1", 3)],
    ].map(show).join(" | "));
    console.log("three:", show([card("ABC-103", 1, "ABC-102"), card("ABC-101", 3), card("ABC-102", 0, "ABC-101")]));
    const asking = card("ABC-5", 1);
    console.log("group:", [
      [asking, card("ABC-11", 3), card("ABC-12", 0, "ABC-11")],
      [asking, card("ABC-11", 3), card("ABC-12", 3, "ABC-11")],
      [asking, card("ABC-9", 3), card("ABC-11", 2, "ABC-9"), card("ABC-10", 3, "ABC-9"), card("ABC-12", 3, "ABC-10")],
    ].map(show).join(" | "));
    console.log("as before:", show([plain("ABC-17", 3), plain("ABC-9", 3), plain("ABC-12", 0), plain("ABC-30", null),
      plain("ABC-14", 1), plain("ABD-2", 3)]));
    console.log("on:", [
      [card("ABC-2", 3, "ABC-1"), card("ABC-1", 2, null, false)],
      [card("ABC-2", 3, "ABC-1")],
      [card("ABC-103", 3, "ABC-102"), card("ABC-102", 0, "ABC-101", false), card("ABC-101", 3)],
    ].map(show).join(" | "), JSON.stringify(agentOrder([card("ABC-1", 3), card("ABC-2", 3, "ABC-1"), plain("ABC-3", 3)])
      .map((r) => r.on)));
    const ring = [card("ABC-2", 0, "ABC-1"), card("ABC-1", 3, "ABC-2"), card("ABC-3", 3, "ABC-1"),
      card("ABC-4", 1, "ABC-9", false), card("ABC-9", 3), card("ABC-13", 0, null, "yes"), { card: 5, running: true }, null];
    const kept = JSON.stringify(ring);
    const rows = agentOrder(ring).map((r) => r.c.card);
    console.log("ring:", [
      ring,
      [card("ABC-7", 3, "ABC-7")],
      [card("ABC-3", 3, "ABC-2"), card("ABC-2", 3, "ABC-1"), card("ABC-1", 3, "ABC-3"), card("ABC-4", 0, "ABC-3")],
    ].map(show).join(" | "));
    console.log("each once:", rows.length, new Set(rows).size, [...rows].sort(idOrder).join(" "), JSON.stringify(ring) === kept,
      JSON.stringify(agentOrder([])), JSON.stringify(agentOrder(undefined)));') || { fail "$out"; return; }
  want='two: ABC-1@0 ABC-2@1 | ABC-1@0 ABC-2@1 | ABC-2@0 ABC-1@1 | ABC-2@0 ABC-1@1 | ABC-1@0 ABC-2@1
three: ABC-101@0 ABC-102@1 ABC-103@2
group: ABC-11@0 ABC-12@1 ABC-5@0 | ABC-5@0 ABC-11@0 ABC-12@1 | ABC-5@0 ABC-9@0 ABC-10@1 ABC-12@2 ABC-11@1
as before: ABC-12@0 ABC-14@0 ABC-9@0 ABC-17@0 ABD-2@0 ABC-30@0
on: ABC-2@0(on ABC-1) | ABC-2@0(on ABC-1) | ABC-101@0 ABC-103@0(on ABC-102) [null,null,null]
ring: ABC-1@0(on ABC-2) ABC-2@1 ABC-3@1 ABC-9@0 | ABC-7@0(on ABC-7) | ABC-1@0(on ABC-3) ABC-2@1 ABC-3@2 ABC-4@3
each once: 4 4 ABC-1 ABC-2 ABC-3 ABC-9 true [] []'
  [ "$out" = "$want" ] || fail "order.js did not order the rows of Agents as it should. It gave:
$out
and not:
$want"
}

# The card list draws what `ocnus task ls <space> --json` and `ocnus task
# log <space> --json` give for the space that is showing, joined by card ID,
# and holds no rules of its own: outside the sample `herdr-app check` draws,
# it names no step but start, where a held card stands, no hand-off status,
# no agent state and no word, and reads no file. It runs ocnus, or the copy
# it is linked from, and nothing else. It starts on Agents, its rows in a
# scroll area; Agents lists the running cards in the order of need, then by
# ID, a card built on another running card under it, as order.js gives them
# (case_card_list_keeps_a_stack_together): main.js makes a row for each card
# order.js gives, so the toggle still counts every running card, starts a
# row further in by its depth alone, and notes the card it is built on, as
# `on ABC-9`, from the row's on alone. Only order.js reads a card's below,
# and it imports nothing; the mod runs no stack command for it. The card
# list looks every 2 seconds, reads the log again every 6 and at once when
# Herdr's tabs in the space have changed, the cards every 60 and for another
# space, and nothing while the window is hidden. Only a running card's row
# has a click, which sets the shared value ocnus.open, and the selected row
# is the one that value names. It runs task new only in start(), one card at
# a time, saying Starting… and with a notification when it fails, and offers
# Start only for a card of a status of type triage or backlog. It offers
# Close only on a row of Agents whose card the log says can be closed, runs
# task close --detach only in closeCard(), one card at a time, with a
# notification in ocnus's words when it fails, and once more when a close
# that waited in herdr-core has ended with the card still to close; the
# button reads Closing…, with no click, while the command runs or while the
# log says a close waits for the card. It has a line
# for a space that is not an ocnus space, an ocnus too old, no card running
# and no open card, and when task ls fails, Linear shows what it said and
# Agents still draws. Each mark has the colour the Step counts section gives
# it. The sample holds every word and mark, the rows the README names, a
# stack of three and a card built on one that is not running.
# While the Dashboard shows, which it tells by the folder `space ls --json`
# gives under the key dashboard, it reads `task ls --all --json` and `task
# log --all --json`, on the same timers, and at once when Herdr's tabs in
# any space have changed. It runs shape() for each space, with that space's
# own part, so that a space's error is its Linear line alone, and draws each
# space's rows under its name with the space's own name for Start, Close and
# the click, and with no row drawn selected. Start runs task new with
# --no-focus there, so that Herdr keeps showing the Dashboard. The toggle's
# counts are the sums. Its sample, which `herdr-app check` draws, has the
# Dashboard with two spaces and one whose cards could not be listed.
#
# A click on a running card's row, or on a running parent's, runs
# openAgent(), which sets ocnus.open first and then, only while the
# Dashboard shows, shows the card's space as the Ocnus spaces panel's pick()
# shows a space: the commands show.js gives for the Herdr space at the
# space's folder, or, when Herdr has none, `ocnus space open` and, once it
# has answered with no error, those opened() gives, after DRAWN_MS, with a
# notification in ocnus's words when it fails. The mod imports both from its
# own copy of show.js. It runs Herdr's commands in runAll() alone, each
# list in order with nothing awaited between two, and names no command that
# selects a space or hides a block: those are show.js's. Nothing else sets
# ocnus.open or shows a space, so Start and Close stay on the Dashboard.
case_card_list_mod_asks_ocnus() {
  local f=$CARD_LIST/main.js code sample part runner rest runs want order from
  [ -f "$f" ] || { fail "there is no herdr/mods/card-list/main.js"; return; }
  [ -f "$CARD_LIST/order.js" ] || { fail "there is no herdr/mods/card-list/order.js"; return; }
  jq -e '.place == "none" and .title == "Card list"' "$ROOT/herdr/mods/card-list/mod.json" >/dev/null 2>&1 ||
    fail "herdr/mods/card-list/mod.json is not titled Card list and placed by the layouts alone"
  for want in '["space", "ls", "--json"]' '["task", "ls", space, "--json"]' '["task", "log", space, "--json"]' \
    '["task", "ls", "--all", "--json"]' '["task", "log", "--all", "--json"]' 'got.dashboard?.folder === folder' \
    'const LINKED_AT = "/herdr/mods/card-list";' '${appHome()}/mods/card-list' 'cx.timer.every(LOOK_MS, ' \
    'const OPEN = "ocnus.open";' 'const HELD_AT = "start";' 'const NOT_STARTED = new Set(["triage", "backlog"]);' \
    'stuck: t.ansi1' '"needs-human": t.ansi3' 'ready: t.ansi2' 'working: t.ansi4' \
    'const NOT_A_SPACE = "The shown space is not an ocnus space.";' \
    'const OLD_CLI = "This ocnus is too old for the card list. Run: ocnus update";' \
    'const NONE_RUNNING = "No card is running.";' 'const NONE_OPEN = "No open card.";' \
    '"No parent card"' '"no agent"' '"no parent card"' '"Not started"' '"Held"' '`waits on ${' ' merged`' ' tok`' \
    'Number(t.total) > 0' 'c.agent?.for ?? c.for'; do
    grep -qF -- "$want" "$f" || fail "main.js does not have: $want"
  done
  grep -qE '^const LOOK_MS = 2000;' "$f" || fail "main.js does not look every 2 seconds"
  grep -qE '^const LOG_MS = 6000;' "$f" || fail "main.js does not read the log again every 6 seconds"
  grep -qE '^const CARDS_MS = 60000;' "$f" || fail "main.js does not read the cards again every 60 seconds"
  # Its code, without comments or the sample `herdr-app check` draws.
  code=$(awk '/^const (SAMPLE[A-Z_]*|sampleCard) = /{ skip = 1 } !skip && !/^ *\/\//{ print } skip && /;$/{ skip = 0 }' "$f")
  # A notification's level is "error", which is no agent's state.
  for want in '"define"' '"plan"' '"breakdown"' '"build"' '"review"' '"pr"' '"merged"' '"setup"' '"done"' \
    '"failed"' '"answered"' '"blocked"' '"stopped"' '"not running"' '"unwatched"' '"conflict"' \
    '"closed"' '"permission"' '"Stuck"' '"Permission"' '"Approve?"' '"Asking"' '"Merge?"' '"Working"' \
    '.state' '.next' '.kind' '.ready' 'ocnus.db' readTextFile writeTextFile watchFolder localStorage; do
    case $code in *"$want"*) fail "main.js names $want outside its sample: that is ocnus's to say" ;; esac
  done
  # It starts on Agents, kept in the instance, and its rows scroll.
  case $(mod_method "$code" 'init(') in *'this.view = "agents";'*) ;; *) fail "init() does not start on Agents" ;; esac
  grep -qF 'v_flex().id("card-list-rows").flex_1().min_h(0).px(10).pb(10).overflow_y_scrollbar()' "$f" ||
    fail "main.js does not put the rows in a scroll area"
  # Agents: the running cards, in the order of need, then by ID, as order.js
  # gives them, which alone reads the card each is built on, and imports
  # nothing. main.js makes a row for each card it gives, and drops none.
  order=$(grep -v '^ *//' "$CARD_LIST/order.js")
  part=$(printf '%s\n' "$order" | awk '/^export function agentOrder\(/{ on = 1 } on { print } on && /^}$/{ exit }')
  for want in 'c?.running === true' '.sort((a, b) => (a.need ?? 9) - (b.need ?? 9) || idOrder(a.card, b.card))' \
    'c.below'; do
    case $part in *"$want"*) ;; *) fail "order.js's agentOrder() does not have: $want" ;; esac
  done
  ! grep -qE '^import |require\(|process\.' <<< "$order" ||
    fail "order.js imports something, or reads the process it runs in, so node cannot run it as Herdr does"
  from=$(grep -v '^ *//' "$f" | sed -n 's/^import .* from "\(.*\)";$/\1/p' | LC_ALL=C sort | tr '\n' ' ')
  [ "$from" = './order.js ./show.js gpui-base gpui-kit herdr ' ] ||
    fail "main.js imports from something other than Herdr's modules, order.js and show.js: $from"
  case $code in *below*) fail "main.js reads a card's below itself, which is order.js's to read: $(printf '%s\n' "$code" | grep -F below)" ;; esac
  case "$code$order" in *'"stack"'*) fail "the card list runs a stack command: the card each is built on is task log's to give" ;; esac
  part=$(printf '%s\n' "$code" | awk '/^function agentRows\(/{ on = 1 } on { print } on && /^}$/{ exit }')
  for want in 'return agentOrder(log.cards).map(({ c, depth, on }) => ({' \
    '...runningRow(c, listed.get(c.card.toUpperCase()) ?? null, log.steps, true),' 'depth, on }));'; do
    case $part in *"$want"*) ;; *) fail "agentRows() does not have: $want" ;; esac
  done
  case $part in *'.filter('* | *'.slice('*) fail "agentRows() drops a card that order.js gives: $part" ;; esac
  case $(printf '%s\n' "$code" | awk '/^function shape\(/{ on = 1 } on { print } on && /^}$/{ exit }') in
    *'counts.agents = rows.length;'*) ;;
    *) fail "shape() does not count every row of Agents on the toggle" ;;
  esac
  # A row starts further in by its depth alone, and the line under its title
  # starts with the card it is built on, from its on alone.
  grep -qE '^const STACK_PX = 20;' "$f" || fail "main.js does not start a row 20px further in for each level of its depth"
  part=$(mod_method "$code" 'row(r, key, space, open, starting, wide, t)')
  for want in '.when(r.depth > 0, (el) => el.pl(10 + STACK_PX * r.depth))' \
    'const under = [r.on ? `on ${r.on}` : null, r.parent].filter(Boolean).join(" · ");' \
    '.when(under !== "", (el) => el.child(div().truncate().text_size(11).text_color(t.dim).child(under)))'; do
    case $part in *"$want"*) ;; *) fail "row() does not have: $want" ;; esac
  done
  [ "$(printf '%s\n' "$code" | grep -cF '.pl(')" = 1 ] && [ "$(printf '%s\n' "$code" | grep -cF 'STACK_PX')" = 2 ] ||
    fail "main.js starts a row further in other than by its depth: $(printf '%s\n' "$code" | grep -F -e '.pl(' -e STACK_PX)"
  [ "$(printf '%s\n' "$code" | grep -cF '`on ${')" = 1 ] ||
    fail "main.js notes the card a row's card is built on other than from the row's on: $(printf '%s\n' "$code" | grep -F '`on ${')"
  # When it reads, and that it reads nothing while the window is hidden.
  part=$(mod_method "$code" 'look(cx)')
  for want in 'window()?.visible === false' 'shownFolder() !== this.folder' 'Date.now() - this.cardsAt >= every' \
    'this.readCards(cx)' 'this.lookLog(cx)'; do
    case $part in *"$want"*) ;; *) fail "look() does not have: $want" ;; esac
  done
  part=$(mod_method "$code" 'lookLog(cx)')
  for want in 'herdrSees(found.dashboard ? found.dashboard.map((s) => s.folder) : [folder])' 'seen === this.seen' \
    'Date.now() - this.logAt < LOG_MS' 'const space = found.dashboard ? null : found.space;' \
    'if (log.parts) for (const p of log.parts) this.closeEnded(p.space, p, at, cx);'; do
    case $part in *"$want"*) ;; *) fail "lookLog() does not have: $want" ;; esac
  done
  part=$(mod_method "$code" 'readCards(cx)')
  case $part in *'found.dashboard ? await this.readList(null)'*) ;; *) fail "readCards() does not read every space's cards on the Dashboard" ;; esac
  # Only a running card's row has a click, and it opens the card's agent, on
  # the Dashboard too.
  [ "$(printf '%s\n' "$code" | grep -cxF '      .when(r.opens, (el) => el.on_click((_e, cx) => this.openAgent(space, r.id, cx)))')" = 2 ] &&
    [ "$(printf '%s\n' "$code" | grep -cF 'this.openAgent(')" = 2 ] ||
    fail "main.js does not open a card from its row and its parent's row alone: $(printf '%s\n' "$code" | grep -F 'openAgent(')"
  part=$(mod_method "$code" 'parts(v, view, starting, t)')
  case $part in *'this.items(p.rows, view, p.space, null, starting, t)'*'this.line(p, t)'*) ;;
    *) fail "parts() does not draw each space's rows with its space and none selected, or its one line: $part" ;;
  esac
  [ "$(printf '%s\n' "$code" | grep -cE 'opens: (true|running|false)')" = 3 ] ||
    fail "a row opens other than when its card is running: $(printf '%s\n' "$code" | grep -F 'opens:')"
  grep -qF 'const opened = shared(OPEN);' "$f" || fail "main.js does not draw the selected row from shared(\"ocnus.open\")"
  # openAgent() sets ocnus.open, and then shows the card's space while the
  # Dashboard shows, and nothing else sets it or shows a space.
  part=$(mod_method "$code" 'openAgent(space, id, cx)')
  [ "$(tr -d ' \n' <<<"$part")" = 'openAgent(space,id,cx){constdashboard=this.onDashboard();setShared(OPEN,{space,card:id});if(dashboard)this.showSpace(space,cx);}' ] ||
    fail "openAgent() does not set ocnus.open and then, on the Dashboard alone, show the card's space: $part"
  [ "$(printf '%s\n' "$code" | grep -cF 'setShared(')" = 1 ] ||
    fail "main.js sets ocnus.open other than in openAgent(): $(printf '%s\n' "$code" | grep -F 'setShared(')"
  [ "$(printf '%s\n' "$code" | grep -cF 'this.showSpace(')" = 1 ] ||
    fail "main.js shows a space other than from openAgent(): $(printf '%s\n' "$code" | grep -F 'showSpace(')"
  dashboard_shows_a_space card-list opened
  # The space's folder is the one `space ls --json` gave for it on the
  # Dashboard.
  case $(mod_method "$code" 'showSpace(name, cx)') in
    *'const folder = this.found?.dashboard?.find((s) => s.name === name)?.folder ?? null;'*) ;;
    *) fail "showSpace() does not take the space's folder from what space ls gave on the Dashboard" ;;
  esac
  # Start: task new in start() alone, one card at a time, and only for a
  # card of a status not approved yet.
  part=$(mod_method "$code" 'start(space, id, cx)')
  for want in 'if (this.starting) return;' 'this.starting = cardKey(space, id);' \
    'const stay = this.onDashboard() ? ["--no-focus"] : [];' '["task", "new", space, id, ...stay]' 'notify({' 'this.starting = null;'; do
    case $part in *"$want"*) ;; *) fail "start() does not have: $want" ;; esac
  done
  [ "$(printf '%s\n' "$code" | grep -cF '"new"')" = 1 ] || fail "main.js runs task new other than in start()"
  [ "$(printf '%s\n' "$code" | grep -cF 'start: true')" = 1 ] &&
    printf '%s\n' "$code" | grep -B1 -F 'start: true' | grep -qF 'if (NOT_STARTED.has(k.status?.type)) {' ||
    fail "main.js offers Start for a card other than one whose status is of type triage or backlog"
  part=$(mod_method "$code" 'startButton(')
  case $part in *'"Starting…"'*) ;; *) fail "startButton() does not say Starting…" ;; esac
  # Close: on a row of Agents alone, drawn only from the log's close, and
  # task close --detach in closeCard() alone, one card at a time, with a
  # notification in ocnus's words when it fails, and once more when a close
  # that waited in herdr-core has ended with the card still to close.
  part=$(printf '%s\n' "$code" | awk '/^function agentRows\(/{ on = 1 } on { print } on && /^}$/{ exit }')
  case $part in *'close: c.close === true, closing: c.closing === true'*) ;; *) fail "agentRows() does not take close and closing from the log" ;; esac
  [ "$(printf '%s\n' "$code" | grep -cF 'c.close === true')" = 1 ] ||
    fail "main.js offers Close other than from the log's close on a row of Agents: $(printf '%s\n' "$code" | grep -F 'c.close')"
  [ "$(printf '%s\n' "$code" | grep -cF 'this.closeButton(')" = 1 ] &&
    printf '%s\n' "$code" | grep -F 'this.closeButton(' | grep -qF '.when(r.close, ' ||
    fail "main.js draws Close other than on a row whose close is true: $(printf '%s\n' "$code" | grep -F 'closeButton(')"
  part=$(mod_method "$code" 'closeCard(space, id, cx')
  for want in 'if (this.closing) return;' '["task", "close", space, id, "--detach"]' 'notify({' 'said(r)' \
    'this.closing = null;' 'this.logAgain = true;'; do
    case $part in *"$want"*) ;; *) fail "closeCard() does not have: $want" ;; esac
  done
  [ "$(printf '%s\n' "$code" | grep -cF '"close"')" = 1 ] && [ "$(printf '%s\n' "$code" | grep -cF '"--detach"')" = 1 ] ||
    fail "main.js runs task close other than in closeCard(): $(printf '%s\n' "$code" | grep -F '"close"')"
  [ "$(printf '%s\n' "$code" | grep -cF 'this.closeCard(')" = 2 ] ||
    fail "main.js runs closeCard() other than from Close and once more after a close that waited: $(printf '%s\n' "$code" | grep -F 'closeCard(')"
  part=$(mod_method "$code" 'closeEnded(')
  for want in 'c?.closing === true' 'c?.close === true' 'this.closeCard(space, id, cx, true)'; do
    case $part in *"$want"*) ;; *) fail "closeEnded() does not have: $want" ;; esac
  done
  # Closing…, with no click, while the command runs, until a read of the
  # log after it shows how it ended, or while a close waits.
  part=$(mod_method "$code" 'closeButton(')
  for want in 'const busy = this.closing === cardKey(space, r.id) || r.closing || this.closes.has(cardKey(space, r.id));' '"Closing…"' \
    '.when(!busy && !waiting, (el) => el.cursor_pointer()' 'cx.stop_propagation();'; do
    case $part in *"$want"*) ;; *) fail "closeButton() does not have: $want" ;; esac
  done
  [ "$(printf '%s\n' "$part" | grep -cF 'on_click(')" = 1 ] &&
    printf '%s\n' "$part" | grep -F 'on_click(' | grep -qF '.when(!busy && !waiting, ' ||
    fail "closeButton() has a click other than when no close runs or waits: $(printf '%s\n' "$part" | grep -F 'on_click(')"
  # When task ls fails, Linear shows what it said, and Agents still draws.
  part=$(printf '%s\n' "$code" | awk '/^function shape\(/{ on = 1 } on { print } on && /^}$/{ exit }')
  for want in 'else if (got.error) linear = line(got.error, true);' 'const rows = agentRows(log, listed);'; do
    case $part in *"$want"*) ;; *) fail "shape() does not have: $want" ;; esac
  done
  # On the Dashboard: shape() for each space, with its own part of each
  # read, a space that task ls --all could not list keeping what it said,
  # and the counts summed.
  part=$(printf '%s\n' "$code" | awk '/^function board\(/{ on = 1 } on { print } on && /^}$/{ exit }')
  for want in 'listed.map((s) => ({ space: s.name, ...shape(s.folder, { space: s.name }, mine(got, s.name), mine(log, s.name)) }))' \
    'known.reduce((a, b) => a + b, 0)' '{ parts: each.map((s) => ({ space: s.space, ...s.linear })) }'; do
    case $part in *"$want"*) ;; *) fail "board() does not have: $want" ;; esac
  done
  grep -qF ': { space: String(p?.space ?? ""), error: p?.error || "ocnus task ls failed" }' "$f" ||
    fail "readList() does not keep what task ls --all says for a space it could not list"
  part=$(mod_method "$code" 'shown()')
  case $part in *'if (mine && this.found?.dashboard) return board(this.found.dashboard, this.got, log);'*) ;;
    *) fail "shown() does not draw the Dashboard with board()" ;;
  esac
  # It runs a command only in ocnus(): ocnus, and readlink to find the copy
  # it is linked from, and nothing else.
  runner=$(printf '%s\n' "$code" | awk '/^  async ocnus\(args/{ on = 1 } on { print } on && /^  }/{ exit }')
  [ -n "$runner" ] || { fail "main.js has no ocnus(args)"; return; }
  rest=$(printf '%s\n' "$code" | awk '/^  async ocnus\(args/{ on = 1 } !on { print } on && /^  }/{ on = 0 }')
  case $rest in *'exec('*) fail "main.js runs a command outside ocnus(): $(printf '%s\n' "$rest" | grep -F 'exec(')" ;; esac
  runs=$(printf '%s\n' "$runner" | grep -o 'exec([^,]*' | grep -vx 'exec(this\.cmd' | grep -vx 'exec("readlink"')
  [ -z "$runs" ] || fail "ocnus() runs something other than ocnus: $runs"
  # The sample: every word and mark, and the rows it is to have.
  sample=$(awk '/^const (SAMPLE[A-Z_]*|sampleCard) = /{ on = 1 } on { print } on && /;$/{ on = 0 }' "$f")
  for want in '"Working"' '"Stuck"' '"Permission"' '"Approve?"' '"Asking"' '"Merge?"' '"working"' '"stuck"' \
    '"needs-human"' '"ready"' 'running: false' 'held: true' 'tokens: null' 'tokens: { total: 0' \
    'const SAMPLE_STARTING = ' 'type: "backlog"' 'type: "unstarted"' 'SAMPLE_OTHER' 'SAMPLE_LINES' \
    'close: true, closing: false' 'close: true, closing: true' 'const SAMPLE_BOARD = ' \
    '{ space: "shop", statuses: [' '{ space: "site", statuses: [' "{ space: \"notes\", error: \"space 'notes' has no Linear team"; do
    case $sample in *"$want"*) ;; *) fail "main.js's sample does not have: $want" ;; esac
  done
  # A stack of three running cards, ABC-17 on ABC-12 on ABC-9, and ABC-15,
  # built on ABC-19, which is not running.
  for want in '{ card: "ABC-9", stand: "pr", running: true, ' \
    '{ card: "ABC-12", stand: "build", running: true, below: "ABC-9", ' \
    '{ card: "ABC-17", stand: "build", running: true, below: "ABC-12", ' \
    '{ card: "ABC-15", stand: "review", running: true, below: "ABC-19", ' \
    '{ card: "ABC-19", stand: "pr", running: false, '; do
    case $sample in *"$want"*) ;; *) fail "main.js's sample does not have: $want" ;; esac
  done
  for want in '...this.parts(b.agents, "agents", SAMPLE_STARTING, t),' '...this.parts(b.linear, "linear", SAMPLE_STARTING, t),'; do
    grep -qF -- "$want" "$f" || fail "the check does not draw the Dashboard's sample: $want"
  done
}

# The card list and Needs you show a card's space from the Dashboard with
# the commands show.js gives, as the Ocnus spaces panel shows a space. A mod
# imports only from its own folder, so each has its own copy of show.js,
# which is the same file as the panel's, so that the cases in test/space.sh
# that run the panel's with node hold for each copy too.
case_show_js_is_the_same_in_each_mod() {
  local from=$ROOT/herdr/mods/ocnus-spaces/show.js mod
  [ -f "$from" ] || { fail "there is no herdr/mods/ocnus-spaces/show.js"; return; }
  for mod in card-list needs-you; do
    [ -f "$ROOT/herdr/mods/$mod/show.js" ] || { fail "there is no herdr/mods/$mod/show.js"; continue; }
    diff "$from" "$ROOT/herdr/mods/$mod/show.js" >"$TMP/show-$mod.diff" ||
      fail "herdr/mods/$mod/show.js is not the same as herdr/mods/ocnus-spaces/show.js (< is the panel's): $(cat "$TMP/show-$mod.diff")"
  done
}

# --- the opened agent: a card's own JSON ------------------------------------
#
# The opened agent on vibe draws what `task log <space> <card> --json` gives
# of the card it shows: in its header, where the card stands, its word and
# mark, as the card list shows them, and its pull requests; in Conversation,
# its agent's terminal; and in Trace, its latest run.

# The time $1 seconds before BASE, the moment a case took with date +%s, in
# UTC as the store keeps times. sqlite3 words it, since date's options differ
# between macOS and Linux.
ago() { sqlite3 :memory: "select strftime('%Y-%m-%dT%H:%M:%SZ', $BASE - $1, 'unixepoch');"; }
# Put a row for ABC-122 of demo straight into the store, at a set time, with
# what its block says, each of its summary, flags, question, options and
# answer given as name=value. No value holds a quote.
#   put_row <time> <step> <status> <next> [<name>=<value>]...
put_row() {
  local at=$1 step=$2 status=$3 next=$4 summary='' flags='' question='' options='' answer='' kv
  shift 4
  for kv in "$@"; do
    case $kv in
      summary=*) summary=${kv#*=} ;;
      flags=*) flags=${kv#*=} ;;
      question=*) question=${kv#*=} ;;
      options=*) options=${kv#*=} ;;
      answer=*) answer=${kv#*=} ;;
      *) fail "put_row cannot set $kv" ;;
    esac
  done
  q "insert into handoffs (at, space, card, step, status, next, summary, flags, question, options, answer)
     values ('$at', 'demo', 'ABC-122', '$step', '$status', nullif('$next', ''), nullif('$summary', ''),
       nullif('$flags', ''), nullif('$question', ''), nullif('$options', ''), nullif('$answer', ''));"
}
# Fail unless ABC-122's own JSON gives the stand, word and mark that the list's
# JSON gives the card, read now from demo's store, and unless they are $2, as
# a JSON list. $1 says what the case is. The card's JSON is left in $out.
shown_as_listed() {
  local listed own
  out=$("$E" task log demo --json) || { fail "$1: task log --json exited non-zero: $out"; return; }
  listed=$(j "$CARD | [.stand, .word, .mark] | tojson")
  out=$("$E" task log demo ABC-122 --json) || { fail "$1: task log --json for the card exited non-zero: $out"; return; }
  own=$(j '[.stand, .word, .mark] | tojson')
  [ "$own" = "$listed" ] || fail "$1: the card's own JSON gives $own, and the list's $listed"
  [ "$own" = "$2" ] || fail "$1: the card's stand, word and mark are $own, not $2"
}

# The header of an opened agent shows the card as its row in the card list
# shows it: the card's own JSON gives the stand, word and mark that the list's
# gives it, from the same store and the same Herdr, with its step under way,
# a question, a failed step and an agent that stopped. Its Trace names the
# eight steps in order, which the header draws. Before this change the card's
# JSON had none of them.
case_log_gives_a_card_as_the_list_shows_it() {
  planning
  stub_hc_status
  herdr_tabs ABC-122:t1
  hc_term t1 working;  shown_as_listed 'its step under way' '["plan","Working","working"]'
  j_is '[.trace.steps[].step] | join(" ")' 'define plan breakdown start refresh build review pr'
  asks_at 2026-01-01T10:02:00Z plan 'show them | hide them'
  hc_term t1 idle;     shown_as_listed 'a question' '["plan","Asking","needs-human"]'
  put 2026-01-01T10:03:00Z plan failed
  shown_as_listed 'its step failed' '["plan","Stuck","stuck"]'
  put 2026-01-01T10:04:00Z plan done breakdown
  shown_as_listed 'its agent stopped' '["breakdown","Stuck","stuck"]'
  hc_term t1 blocked permission
  shown_as_listed 'its agent on a permission prompt' '["breakdown","Permission","needs-human"]'
  j_is '[.trace.steps[].step] | join(" ")' 'define plan breakdown start refresh build review pr'
}

# Fail unless ABC-122's pull requests, as its own JSON gives them, are $2, as
# a JSON list. $1 says what the case is.
pulls_are() {
  out=$("$E" task log demo ABC-122 --json) || { fail "$1: task log --json exited non-zero: $out"; return; }
  [ "$(j '.pulls | tojson')" = "$2" ] || fail "$1: the card's pulls are $(j '.pulls | tojson'), not $2"
}

# The header links the card's pull requests: the links in the text of the pr
# step's hand-offs in the card's latest run, each once, the first seen first.
# None before the pr step, whatever another step's text names; one, then two
# when the pr step asks again naming both, and the same once the merge is
# recorded. A run before the latest names none of its own. With no jq, the
# card's JSON gives none. Before this change it had no pulls.
case_log_gives_a_cards_pull_requests() {
  demo; make_store
  q 'delete from handoffs'
  local one="[\"$API7\"]" two="[\"$API7\",\"https://github.com/acme/web/pull/3\"]"
  put_row 2025-12-01T09:00:00Z new done define
  put_row 2025-12-01T10:00:00Z pr needs-human '' question="Merge https://github.com/acme/old/pull/1." options="$MERGE"
  put_row 2026-01-01T10:00:00Z new done define
  put_row 2026-01-01T11:00:00Z start done build
  put_row 2026-01-01T11:20:00Z build done review summary="Built it, as in https://github.com/acme/api/pull/5."
  put_row 2026-01-01T11:25:00Z review done pr summary='Every item is met.'
  pulls_are 'before the pr step' '[]'
  put_row 2026-01-01T11:26:30Z pr needs-human '' summary='Opened one pull request.' \
    question="Merge $API7. The watch records the merge." options="$MERGE"
  pulls_are 'the pr step asking to merge one' "$one"
  put_row 2026-01-01T11:30:00Z pr answered '' answer='a change you want made'
  put_row 2026-01-01T11:40:00Z pr needs-human '' summary="Pushed the change to $API7 and opened another." \
    question="Merge $API7 and https://github.com/acme/web/pull/3. The watch records the merge." options="$MERGE"
  pulls_are 'the pr step asking again, naming both' "$two"
  put_row 2026-01-01T12:00:00Z pr answered '' answer='merged on GitHub, seen by the watch'
  put_row 2026-01-01T12:00:00Z pr done merged \
    summary="Merged on GitHub: $API7, https://github.com/acme/web/pull/3. Recorded by the watch."
  pulls_are 'the merge recorded' "$two"
  hide_cmd jq
  out=$("$E" task log demo ABC-122 --json)
  export PATH=$TMP/bin:/usr/bin:/bin
  [ "$(j '.pulls | tojson')" = '[]' ] || fail "with no jq, the card's pulls are $(j '.pulls | tojson')"
  [ "$(j '.trace.steps | length')" = 8 ] || fail "with no jq, the card has no Trace: $out"
}

# Fail unless ABC-122's terminal, as its own JSON gives it, is $2, null for
# none. $1 says what the case is.
terminal_is() {
  out=$("$E" task log demo ABC-122 --json) || { fail "$1: task log --json exited non-zero: $out"; return; }
  [ "$(j .terminal)" = "$2" ] || fail "$1: the card's terminal is '$(j .terminal)', not '$2'"
}

# Conversation is the terminal of the card's agent, from the tab the log
# looks for it in: the write-up tab until `task start` records its start,
# then the task's, whether the write-up tab is still open or not, and none
# with neither open. In that tab, the terminal that reports a status, the
# most urgent of them, or else the first live one; none when hc cannot answer
# for any, or each has finished. Before this change the card's JSON had no
# terminal.
case_log_gives_the_terminal_of_a_cards_agent() {
  planning
  stub_hc_status
  herdr_tabs ABC-9:t5;            terminal_is 'no tab of its own open' null
  herdr_tabs ABC-122:t1
  hc_term t1 working;             terminal_is 'the write-up tab, its agent working' t1
  herdr_tabs ABC-122:t1,t2
  hc_term t1 none '' shell
  hc_term t2 blocked permission;  terminal_is 'a second terminal of the tab on a prompt' t2
  hc_term t1 idle;                terminal_is 'the more urgent of two that report' t2
  hc_term t2 none;                terminal_is 'one reporting, beside one that reports nothing' t1
  hc_term t1 none '' shell;       terminal_is 'none reporting: the first live one' t1
  jq -c '.state = "finished"' "$TMP/hc-get-t1.json" > "$TMP/finished.json"
  mv "$TMP/finished.json" "$TMP/hc-get-t1.json"
  terminal_is 'none reporting, the first finished: the first live one' t2
  herdr_tabs ABC-122:t7;          terminal_is 'a terminal hc cannot answer for' null
  herdr_tabs ABC-122:t1
  hc_term t1 idle
  put 2026-01-01T10:02:34Z plan done breakdown
  put 2026-01-01T10:05:00Z breakdown done start
  terminal_is 'approved, the write-up tab open' t1
  put 2026-01-01T11:00:00Z start done build
  terminal_is "the work started, the task's tab not open yet" null
  herdr_tabs ABC-122:t1 abc-122-fix-it:t3
  hc_term t3 working;             terminal_is "the task's tab, the write-up tab open beside it" t3
  herdr_tabs abc-122-fix-it:t3;   terminal_is "the task's tab alone" t3
  herdr_tabs ABC-122:t1;          terminal_is 'the write-up tab alone, once the work has started' null
  herdr_tabs ABC-9:t5;            terminal_is 'neither tab open' null
}

# The Trace of the card's latest run, as `task log` times it. In this run:
#   new, then define done                     work 60s
#   plan asks a question, and is done with no
#     answer recorded                         work 120s, then both 420s
#   no breakdown row, then task start         no time
#   refresh                                   work 120s
#   build, review sends it back, build again  work 1080s, 300s and 600s
#   review asks, is answered, is done         work 60s, wait 600s, work 60s
#   pr under way, or asking                   to now
# Each stretch is at the seconds of those before it, so the stretches lie end
# to end from 0, and the time between plan and the start takes no room. Each
# time the card was in a step is a pass of its own, and start's pass has no
# time. Before this change the card's JSON had no trace.
case_log_traces_a_cards_latest_run() {
  demo; make_store
  q 'delete from handoffs'
  BASE=$(date +%s)
  local open
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero: $out"
  j_is .trace null; j_is '.pulls | tojson' '[]'; j_is .stand null; j_is .terminal null
  put "$(ago 20000)" new done define
  put "$(ago 19940)" define done plan
  put "$(ago 10000)" new done define
  put "$(ago 9940)" define done plan
  put "$(ago 9820)" plan needs-human
  put "$(ago 9400)" plan done breakdown
  put "$(ago 6000)" start done refresh
  put "$(ago 5880)" refresh done build
  put "$(ago 4800)" build done review
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero: $out"
  [ "$(trace_lines)" = 'define done 60 0 [work:60@0]
plan done 540 0 [work:120@60,both:420@180]
breakdown not logged 0 0 -
start done 0 0 []
refresh done 120 0 [work:120@600]
build done 1080 0 [work:1080@720]
review now now 0 [work:now@1800]
pr not reached 0 0 -' ] || fail "the trace with review under way is wrong: $(trace_lines)"
  put "$(ago 4500)" review done build
  put "$(ago 3900)" build done review
  put "$(ago 3840)" review needs-human
  put "$(ago 3240)" review answered '' approve
  put "$(ago 3180)" review done pr
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero: $out"
  [ "$(trace_lines)" = 'define done 60 0 [work:60@0]
plan done 540 0 [work:120@60,both:420@180]
breakdown not logged 0 0 -
start done 0 0 []
refresh done 120 0 [work:120@600]
build done 1680 0 [work:1080@720] [work:600@2100]
review done 1020 600 [work:300@1800] [work:60@2700,wait:600@2760,work:60@3360]
pr now now 0 [work:now@3420]' ] || fail "the trace with pr under way is wrong: $(trace_lines)"
  j_is .trace.run 2; j_is .trace.waited 600; j_is .trace.waited_for '10m 00s'; j_is .trace.open true
  j_is '.trace.steps[5].took' '28m 00s'; j_is '.trace.steps[6].waited_for' '10m 00s'
  # The step under way runs to now, and the run's time is the stretches'.
  open=$(j '.trace.steps[7].passes[0].stretches[0].seconds')
  [ "$open" -ge 3180 ] && [ "$open" -le 3240 ] || fail "pr has been under way for $open seconds, not about 3180"
  j_is '.trace.seconds' $((3420 + open)); j_is '.trace.steps[7].seconds' "$open"
  j_is '[.trace.steps[].passes[].stretches[]] | sort_by(.offset) | . as $s
    | .[0].offset == 0 and ([range(1; length) | $s[.].offset == $s[. - 1].offset + $s[. - 1].seconds] | all)' true
  j_is '[.trace.steps[].passes[] | select(.open) | .open] | length' 1
  # A pass runs from the hand-off before its first to its last, and start's
  # from its row to its row, at the offset where it falls.
  j_is '.trace.steps[1].passes[0].start' "$(ago 9940)"; j_is '.trace.steps[1].passes[0].end' "$(ago 9400)"
  j_is '.trace.steps[1].passes[0].took' '9m 00s'
  j '.trace.steps[1].passes[0].clock' | grep -Eq '^[0-9]{2}:[0-9]{2}$' ||
    fail "plan's pass has the clock '$(j '.trace.steps[1].passes[0].clock')'"
  j_is '.trace.steps[3].passes[0] | [.start, .end, .seconds, .offset, .open] | tojson' \
    "[\"$(ago 6000)\",\"$(ago 6000)\",0,600,false]"
  # A question still waiting is a wait to now, open, in its step's pass.
  put "$(ago 125)" pr needs-human
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero: $out"
  [ "$(trace_lines | tail -n 1)" = 'pr now now now [work:3055@3420,wait:now@6475]' ] ||
    fail "the trace with a question waiting is wrong: $(trace_lines | tail -n 1)"
  open=$(j '.trace.steps[7].passes[0].stretches[1].seconds')
  [ "$open" -ge 125 ] && [ "$open" -le 185 ] || fail "pr's question has waited $open seconds, not about 125"
  j_is .trace.waited $((600 + open)); j_is .trace.open true; j_is '.trace.steps[7].passes[0].open' true
  # Merged: nothing is going on, and the card has gone past every step.
  put "$(ago 60)" pr answered '' 'merged on GitHub, seen by the watch'
  put "$(ago 60)" pr done merged
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero: $out"
  j_is '[.trace.steps[].state] | join(",")' 'done,done,not logged,done,done,done,done,done'
  j_is .trace.open false; j_is '[.trace.steps[].passes[].stretches[] | select(.open)] | length' 0
  j_is .trace.seconds $((3420 + 3055 + 65)); j_is .trace.waited 665; j_is .trace.waited_for '11m 05s'
}
# The Trace in $out, a line for each of the eight steps: its name, its state,
# its seconds and waits, now for a step with an open pass, and each of its
# passes in brackets, with its stretches as kind:seconds@offset, now for the
# seconds of the open one, or - for a step with none.
trace_lines() {
  j '.trace.steps[] | (any(.passes[]; .open)) as $open
    | "\(.step) \(.state) \(if $open then "now" else .seconds end) \(if $open and .waited > 0 then "now" else .waited end) "
      + (if (.passes | length) == 0 then "-" else
          [.passes[] | "[" + ([.stretches[] | "\(.kind):\(if .open then "now" else .seconds end)@\(.offset)"] | join(",")) + "]"]
          | join(" ") end)'
}

# Clicking a step of the Trace shows what each time the card was in it
# recorded: each pass holds its own hand-offs, as the card's steps give them,
# with their times, summaries, flags, questions, options and answers. A step
# is marked as flagged only when one of its hand-offs has flags.
case_log_traces_what_each_step_recorded() {
  demo; make_store
  q 'delete from handoffs'
  BASE=$(date +%s)
  put_row "$(ago 900)" new done define
  put_row "$(ago 840)" define done plan summary='Wrote the Specification.'
  put_row "$(ago 780)" plan needs-human '' summary='Two ways to store the prices.' \
    question='Store them in USD?' options='yes | no'
  put_row "$(ago 720)" plan answered '' answer=yes
  put_row "$(ago 660)" plan done breakdown summary='Planned it.' flags='The importer has no tests yet.'
  put_row "$(ago 600)" breakdown needs-human '' summary='One piece.' question='Approve ABC-122?' options="$APPROVE"
  put_row "$(ago 540)" breakdown answered '' answer='change plan'
  put_row "$(ago 480)" plan done breakdown summary='Planned it again.'
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero: $out"
  j_is '.trace.steps[1].passes | length' 2
  j_is '.trace.steps[1].passes[0].handoffs | map(.status) | join(" ")' 'needs-human answered done'
  j_is '.trace.steps[1].passes[0].handoffs[0] | [.question, .options, .summary] | join(" / ")' \
    'Store them in USD? / yes | no / Two ways to store the prices.'
  j_is '.trace.steps[1].passes[0].handoffs[1].answer' yes
  j_is '.trace.steps[1].passes[0].handoffs[2] | [.summary, .flags] | join(" / ")' \
    'Planned it. / The importer has no tests yet.'
  j_is '.trace.steps[1].passes[1].handoffs | map(.summary) | join(" ")' 'Planned it again.'
  j_is '.trace.steps[2].passes[0].handoffs | map(.answer // .question) | join(" / ")' 'Approve ABC-122? / change plan'
  j_is '.trace.steps[2].passes[0].handoffs[0].options' "$APPROVE"
  j_is '.trace.steps[0].passes[0].handoffs[0] | [.at, (.clock | length)] | tojson' "[\"$(ago 840)\",5]"
  j_is '[.trace.steps[] | .flags] | tojson' '[false,true,false,false,false,false,false,false]'
  # The hand-offs are the card's steps, as its JSON gives them, but for new.
  j_is '([.trace.steps[].passes[].handoffs[]] | sort_by(.at)) == ([.steps[] | select(.step != "new")] | sort_by(.at))' true
}

# The question ocnus's watch asks about a card a canceled card holds is a
# start question: in start's pass, a wait on the human that runs to now while
# it waits. The human's answer ends the wait, and no agent takes it, so
# nothing is under way after it: the card stands on start, with nothing
# open, until it starts. Without this, the answer opened work on start that
# ran to now.
case_log_traces_the_watchs_question_at_start() {
  demo; make_store
  q 'delete from handoffs'
  BASE=$(date +%s)
  put_row "$(ago 3000)" new done define
  put_row "$(ago 2940)" define done plan
  put_row "$(ago 2820)" plan done breakdown
  put_row "$(ago 2760)" breakdown done start
  put_row "$(ago 600)" start needs-human '' question='What should happen to ABC-122?' \
    options='remove the relation in Linear, then start ABC-122 | cancel ABC-122 in Linear'
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero: $out"
  [ "$(trace_lines | sed -n 4p)" = 'start now now now [wait:now@240]' ] ||
    fail "the watch's question waiting is not a wait on start that runs to now: $(trace_lines)"
  j_is .trace.open true
  put_row "$(ago 540)" start answered '' answer='cancel ABC-122 in Linear'
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero: $out"
  [ "$(trace_lines | sed -n '4,5p')" = 'start now 60 60 [wait:60@240]
refresh not reached 0 0 -' ] || fail "the answer to the watch's question left something under way: $(trace_lines)"
  j_is .trace.open false; j_is .trace.waited 60; j_is .trace.seconds 300
  put_row "$(ago 480)" start done refresh
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero: $out"
  [ "$(trace_lines | sed -n '4,5p')" = 'start done 60 60 [wait:60@240]
refresh now now 0 [work:now@300]' ] || fail "the card's start after the question is wrong: $(trace_lines)"
  j_is '.trace.steps[3].passes[0].handoffs | map(.status) | join(" ")' 'needs-human answered done'
}

# An opened card stays open when its agent goes. Once its merge is recorded,
# it is Merged, stands on no step and has no terminal, though its tab is still
# open, and its Trace holds every step it recorded. Its start named build,
# as before the refresh step, so refresh is not logged. With the task's tab
# closed in the middle of build, it has no terminal, and its word is the
# list's.
case_log_keeps_a_card_whose_agent_has_gone() {
  pr_waits
  q "update handoffs set options = '$MERGE' where card = 'ABC-122' and step = 'pr' and status = 'needs-human';"
  merges_alive 10
  merges_file demo ABC-122 10 open
  pr_tab idle
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero: $out"
  j_is '[.stand, .word, .terminal] | tojson' '["pr","Merge?","t1"]'
  put 2026-01-01T12:00:00Z pr answered '' 'merged on GitHub, seen by the watch'
  put 2026-01-01T12:00:00Z pr done merged
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero: $out"
  j_is '[.stand, .word, .mark, .terminal] | tojson' '[null,"Merged",null,null]'
  j_is '[.trace.steps[] | "\(.step):\(.state)"] | join(" ")' \
    'define:not logged plan:not logged breakdown:not logged start:done refresh:not logged build:done review:done pr:done'
  j_is '[.trace.steps[].passes[].handoffs[]] | length' 6
  shows_are 'merged, in the list' ABC-122 'null false null null null'
  q "delete from handoffs where card = 'ABC-122' and step in ('pr', 'review');"
  put 2026-01-01T11:21:00Z review done build
  pr_tab closed
  shown_as_listed "build under way, the task's tab closed" '["build","Stuck","stuck"]'
  j_is .terminal null; j_is '.trace.steps[5].state' now
}

# A top-level function of a mod's code in $1, from its line, which starts
# with $2, to the line that closes it.
mod_function() { printf '%s\n' "$1" | awk -v m="$2" 'index($0, m) == 1 { on = 1 } on { print } on && /^}$/ { exit }'; }

# The opened agent is drawn by the Needs you mod, from opened.js and trace.js,
# and holds no rules of its own, since no test can run a mod's code. Neither
# file runs a command, sets a shared value or reads a terminal's text: they
# draw what main.js read of the open card. Its pull requests are links that
# open the browser, with No PR yet before there are any. Its conversation is
# one window, with no frame, whose layout is the agent's terminal block
# alone, opened again when its place, its size or its terminal changes, with
# a line in its place for a merged card and for one with no agent running. A
# question shows only as its entry in the list does, drawn by the list's
# function, which answers it. Trace's bars are never under 3px wide, and it
# shows what task log said when it could not read the log. The brief comes
# from task brief, with --refresh only from Refresh, and the opened agent
# says when one is being made and why there is none. Under it, where the
# card sits among slices comes from linear place, read on its own when the
# card is opened and again on Refresh, and shows as ocnus gives it whether
# or not there is a brief, or what linear place said in its place when it
# failed. The mod may take the keyboard; Escape on its root, and "← Needs
# you", clear ocnus.open; and Next opens the card of the entry after the
# open card's in the list's order, going round from the last to the first.
case_opened_agent_asks_ocnus() {
  local dir=$ROOT/herdr/mods/needs-you main opened trace both body want
  for want in main.js opened.js trace.js mod.json; do
    [ -f "$dir/$want" ] || { fail "there is no herdr/mods/needs-you/$want"; return; }
  done
  jq -e '.focusable == true' "$dir/mod.json" >/dev/null 2>&1 ||
    fail "the Needs you mod cannot take the keyboard: $(cat "$dir/mod.json")"
  # The code of each file, without comments, and main.js's without its sample.
  main=$(awk '/^const SAMPLE = /{ skip = 1 } !skip && !/^ *\/\//{ print } skip && /^};/{ skip = 0 }' "$dir/main.js")
  opened=$(grep -v '^ *//' "$dir/opened.js")
  trace=$(grep -v '^ *//' "$dir/trace.js")
  both="$opened
$trace"
  for want in 'exec(' '.ocnus(' 'hc(' 'run(' 'setShared(' 'terminalRows(' '.answer(' '"task"' 'readTextFile' \
    '"answered"' '"done"' '"merged"' '"start"' '"blocked"' '.sort(' '.reverse('; do
    case $both in *"$want"*) fail "opened.js or trace.js has $want: they draw what ocnus gives, and run nothing" ;; esac
  done
  # needs-human is named once, as a mark's colour, as the card list names it.
  [ "$(printf '%s\n' "$both" | grep -c '"needs-human"')" = 1 ] &&
    printf '%s\n' "$opened" | grep -qF 'const marks = (t) => ({ stuck: t.ansi1, "needs-human": t.ansi3, ready: t.ansi2, working: t.ansi4 });' ||
    fail "opened.js or trace.js names needs-human other than as a mark's colour"
  grep -qF 'const colors = (t) => ({ stuck: t.ansi1, "needs-human": t.ansi3, ready: t.ansi2, working: t.ansi4 });' \
    "$ROOT/herdr/mods/card-list/main.js" || fail "the card list colours its marks other than as the opened agent does"
  case $main in *terminalRows*|*'"read"'*) fail "main.js reads a terminal's text" ;; esac

  # Its pull requests: a link each, opened in the browser.
  body=$(mod_function "$opened" 'function pullLink(')
  for want in 'pullName(url)' 'cx.open_url(url)'; do
    case $body in *"$want"*) ;; *) fail "a pull request's link does not have: $want" ;; esac
  done
  for want in 'export const NO_PR = "No PR yet";' 'pulls.map((url, i) => pullLink(' ': [div().text_size(12).text_color(t.dim).child(NO_PR)]'; do
    case $opened in *"$want"*) ;; *) fail "opened.js does not have: $want" ;; esac
  done

  # The terminal's window: the one overlay, a window with no frame, whose
  # layout is the terminal block alone, opened again on any change.
  [ "$(printf '%s\n' "$main$both" | grep -c 'openOverlay(')" = 1 ] || fail "the mod opens other than one overlay"
  body=$(mod_function "$opened" 'export function place(')
  for want in 'const key = want ? JSON.stringify(want) : null;' 'if (key === view.windowKey) return;' 'shut(view);' \
    'kind: "window",' 'frame: "none",' 'layout: { type: "block", content: { terminal: want.terminal } },'; do
    case $body in *"$want"*) ;; *) fail "place() does not have: $want" ;; esac
  done
  body=$(mod_function "$opened" 'function spot(')
  for want in 'const terminal = view.terminal();' 'window.viewport_size()' 'settings().zoom' 'terminal,'; do
    case $body in *"$want"*) ;; *) fail "spot() does not have: $want" ;; esac
  done
  case $(mod_method "$main" 'terminal(') in *'const t = this.log?.terminal;'*) ;;
    *) fail "the terminal's window does not show the terminal task log gives" ;; esac
  for want in "export const ENDED = \"Session ended: the card merged and ocnus's watch finished its task.\";" \
    'export const CLOSED_ENDED = "Session ended: the card was closed, and ocnus put its tab away.";' \
    'export const NO_AGENT = "No agent is running for this card.";' \
    'line = log.word === MERGED ? ENDED : log.word === CLOSED ? CLOSED_ENDED : NO_AGENT;'; do
    case $opened in *"$want"*) ;; *) fail "opened.js does not have: $want" ;; esac
  done

  # A question shows as the list draws it, by entry(), which answers it.
  [ "$(printf '%s\n' "$main" | grep -c 't, true)')" = 2 ] ||
    fail "the opened agent does not draw the open card's questions with entry(), as the list does"
  case $opened in *'.children(o.entries)'*) ;; *) fail "opened.js does not draw the entries main.js gives it" ;; esac

  # Trace: bars never under 3px, and what task log said in place of rows.
  for want in 'const LEAST_PX = 3;' '.min_w(LEAST_PX)' 'if (o.error) return line(o.error, t.blocked);' \
    'x.kind === "wait" ? t.ansi3 : t.muted'; do
    case $trace in *"$want"*) ;; *) fail "trace.js does not have: $want" ;; esac
  done

  # The brief, from task brief, with --refresh only from Refresh.
  body=$(mod_method "$main" 'readBrief(')
  for want in '["task", "brief", open.space, open.card, "--json", "--refresh"]' \
    '["task", "brief", open.space, open.card, "--json"]' '{ timeout: BRIEF_TIMEOUT_MS }'; do
    case $body in *"$want"*) ;; *) fail "readBrief() does not have: $want" ;; esac
  done
  [ "$(printf '%s\n' "$main" | grep -c -- '--refresh')" = 1 ] || fail "main.js asks for --refresh outside readBrief()"
  [ "$(printf '%s\n' "$main" | grep -c 'this.readBrief(open, true, cx)')" = 1 ] &&
    case $(mod_method "$main" 'refreshBrief(') in *'this.readBrief(open, true, cx)'*) true ;; *) false ;; esac ||
    fail "a new brief is asked for other than from Refresh"
  case $(mod_method "$main" 'lookOpen(') in *'this.readBrief(open, false, cx)'*) ;;
    *) fail "the brief is not asked for when a card is opened" ;; esac
  grep -qE '^const BRIEF_TIMEOUT_MS = 180000;' "$dir/main.js" || fail "task brief does not have 3 minutes"
  # Nor does the mod send anything to a terminal itself. run() is the
  # command with which a mod sends a key or a paste to one, and the mod runs
  # it only in runAll(), with the lists show.js gives, which show a space
  # from the Dashboard (dashboard_shows_a_space, which test/asks.sh runs on
  # the mod). Only task answer, from answer(), sends to a terminal.
  body=$(sed -n 's/^import { \(.*\) } from "herdr";$/\1/p' "$dir/main.js")
  [ -n "$body" ] || fail "main.js does not import from herdr on one line"
  body=$(printf '%s\n' "$main" | grep -n 'run(' | grep -vxE '[0-9]+:  for \(const \[name, args\] of list\) run\(name, args\);' || true)
  [ -z "$body" ] || fail "main.js can send keys to a terminal: it runs a Herdr command outside runAll(): $body"
  body=$(printf '%s\n' "$main" | grep -o 'runAll([A-Za-z]*(' | grep -vxF 'runAll(commands(' | grep -vxF 'runAll(spaceOpened(' || true)
  [ -z "$body" ] || fail "main.js can send keys to a terminal: it runs a list show.js did not give: $body"
  for want in 'export const MAKING = "Making a brief…";' '(_e, cx) => { if (!o.making) view.refreshBrief(cx); }' \
    '.child(o.why)'; do
    case $opened in *"$want"*) ;; *) fail "opened.js does not have: $want" ;; esac
  done

  # Where the card sits among slices, from linear place, which asks Linear,
  # not the model: read on its own when a card is opened, never from
  # readBrief(), so it never waits on a brief, and again on Refresh. What
  # linear place said when it failed is kept as slicesWhy, and what an
  # ocnus from before it says, its usage line, is put in words of the mod's.
  body=$(mod_method "$main" 'readSlices(')
  for want in 'this.ocnus(["linear", "place", open.card, "--json"], { fallback: true, timeout: LIST_TIMEOUT_MS })' \
    'Array.isArray(got.lists)' 'said(r).startsWith("usage:") ? OLD_SLICES : said(r)' \
    'if (this.openKey === key) {' 'this.slices = slices;' 'this.slicesWhy = why;'; do
    case $body in *"$want"*) ;; *) fail "readSlices() does not have: $want" ;; esac
  done
  [ "$(printf '%s\n' "$main" | grep -c '"linear", "place"')" = 1 ] || fail "main.js runs linear place outside readSlices()"
  grep -qF 'const OLD_SLICES = "This ocnus cannot list the slices. Run: ocnus update";' "$dir/main.js" ||
    fail "main.js does not say what an ocnus from before linear place cannot do"
  case $(mod_method "$main" 'lookOpen(') in *'if (!this.slicesBusy && this.slicesFor !== key) this.readSlices(open, cx);'*) ;;
    *) fail "the slices are not read on their own when a card is opened" ;; esac
  case $(mod_method "$main" 'readBrief(') in *lices*) fail "readBrief() reads the slices, so they would wait on the brief" ;; esac
  case $(mod_method "$main" 'refreshBrief(') in *'this.readSlices(open, cx);'*) ;; *) fail "Refresh does not read the slices again" ;; esac
  body=$(mod_method "$main" 'openedOf(')
  for want in 'slices: mine ? this.slices : null,' 'slicesWhy: mine ? this.slicesWhy : null,'; do
    case $body in *"$want"*) ;; *) fail "openedOf() does not have: $want" ;; esac
  done
  # opened.js draws what linear place said alone, in the lists' place, or
  # else each list's line as ocnus gives it and a row for each slice, and
  # nothing more, so nothing for a card with no lists; and a row draws the
  # slice's ID, its status and its title, the open card's bright and marked
  # →. Each function is compared whole, as nextCard() is, since a check of
  # its pieces passes on one that puts the line in a tooltip alone, leaves
  # out rows or draws more. They are the last of the brief's block, outside
  # its conditions on a brief being made and on there being one, so they
  # show either way.
  body=$(mod_function "$opened" 'function slicesOf(')
  [ "$body" = 'function slicesOf(o, t) {
  if (has(o.slicesWhy)) return [div().text_size(12).whitespace_normal().text_color(t.dim).child(o.slicesWhy)];
  const lists = Array.isArray(o.slices?.lists) ? o.slices.lists : [];
  return lists.map((list, i) => v_flex().pt(4).gap(2)
    .child(div().text_size(12.5).font_medium().whitespace_normal().text_color(t.foreground)
      .child(String(list?.line ?? "")))
    .children((Array.isArray(list?.slices) ? list.slices : [])
      .map((s, j) => sliceRow(`opened-slice-${i}-${j}`, s, t))));
}' ] || fail "slicesOf() does not draw what linear place said alone, or else each list's line as given, a row for each slice and nothing more: $body"
  body=$(mod_function "$opened" 'function sliceRow(')
  [ "$body" = 'function sliceRow(id, s, t) {
  const on = s?.current === true;
  return h_flex().gap(8).items_center().text_size(12)
    .child(div().w(12).flex_none().text_color(t.foreground).child(on ? "→" : ""))
    .child(div().flex_none().text_color(on ? t.foreground : t.dim).child(String(s?.id ?? "")))
    .child(div().flex_none().text_color(on ? t.foreground : t.muted).child(String(s?.status?.name ?? "")))
    .child(div().id(id).flex_1().min_w(0).truncate().text_color(on ? t.foreground : t.muted)
      .tooltip(String(s?.title ?? "")).child(String(s?.title ?? "")));
}' ] || fail "sliceRow() does not draw the slice's ID, status and title, the open card's bright and marked →: $body"
  case $(mod_function "$opened" 'function briefOf(') in *$'\n''    .children(slicesOf(o, t));'$'\n''}') ;;
    *) fail "briefOf() does not end with the slices, outside its conditions on the brief" ;; esac
  # The sample, which herdr-app check draws: ABC-4's slices under its brief
  # and under a brief being made, ABC-1's own slices, and for ABC-9, with no
  # brief, why its slices could not be read.
  body=$(awk '/^const SAMPLE = /{ on = 1 } on { print } on && /^};/{ exit }' "$dir/main.js")
  for want in '{ card: "ABC-4", log: "asking", tab: "conversation", brief: "made", slices: "slice" }' \
    '{ card: "ABC-4", log: "asking", tab: "trace", making: true, slices: "slice" }' \
    '{ card: "ABC-1", log: "merging", tab: "conversation", brief: "merging", slices: "own" }' 'slicesWhy: "' \
    'slices: s.slices ? SAMPLE.places[s.slices] : null,' 'slicesWhy: s.slicesWhy ?? null,'; do
    case $body$'\n'$(mod_method "$main" 'samples(') in *"$want"*) ;; *) fail "the sample does not have: $want" ;; esac
  done

  # Back, Esc and Next.
  body=$(mod_method "$main" 'root(')
  for want in '.track_focus(this.handle)' 'e.key !== "escape"' 'this.back(cx);' '.on_mouse_down("left", () => this.handle.focus())'; do
    case $body in *"$want"*) ;; *) fail "the mod's root does not have: $want" ;; esac
  done
  case $(mod_method "$main" 'back(') in *'setShared(OPEN, null);'*) ;; *) fail "back() does not clear ocnus.open" ;; esac
  case $opened in *'link("opened-back", "← Needs you", t.muted, (_e, cx) => view.back(cx))'*) ;;
    *) fail "← Needs you does not go back" ;; esac
  case $main in *'next: nextCard(listed, open.card),'*) ;; *) fail "Next does not follow the list's order" ;; esac
  body=$(mod_function "$opened" 'export function nextCard(')
  [ "$body" = 'export function nextCard(questions, card) {
  const cards = [];
  for (const q of questions) {
    const c = String(q.card ?? "");
    if (c && !cards.includes(c)) cards.push(c);
  }
  const at = cards.indexOf(card);
  if (cards.length === 0 || (cards.length === 1 && at === 0)) return null;
  return at < 0 ? cards[0] : cards[(at + 1) % cards.length];
}' ] || fail "nextCard() does not take the entry after the open card's, round to the first: $body"
}

# On Conversation, the open card's questions show in a box as tall as they
# are, up to 320 px, which scrolls the rest with the wheel, and shows a bar
# while there is more to see. overflow_y_scrollbar() wraps the element it is
# called on, so a cap there never reached the layout, and the box cut a long
# question off with nothing to scroll. So the box is drawn as Herdr's own
# mods draw a capped list: a plain overflow_y_scroll() area, capped at
# 320 px, round a column of the entries that keeps their height, in a box
# with the bar laid over it. The slot under the box still takes the rest of
# the tab, and is measured for the terminal's window, which follows it.
case_opened_questions_box_scrolls() {
  local file=$ROOT/herdr/mods/needs-you/opened.js body want
  # conversation()'s code on one line, without comments, each call of a
  # chain straight after the one before it.
  body=$(mod_function "$(grep -v '^ *//' "$file")" 'function conversation(' | sed 's/^ *//' | tr -d '\n')
  [ -n "$body" ] || { fail "opened.js has no conversation()"; return; }
  case $body in *overflow_y_scrollbar*)
    fail "conversation() calls overflow_y_scrollbar(), which wraps its element, so a cap there scrolls nothing" ;;
  esac
  for want in '.when(o.entries.length > 0, (el) => el.child(div().relative().flex_none()' \
    '.child(v_flex().id("opened-entries").max_h(320).overflow_y_scroll().child(v_flex().flex_none()' \
    '.children(o.entries))).child(Scrollbar.vertical("opened-entries").mode("always").absolute().inset_0())))' \
    '.child(v_flex().id("opened-slot").flex_1().min_h(0)' \
    '.when(o.measure, (el) => el.on_size_change((size, cx) => view.slotSized(size, cx)))'; do
    case $body in *"$want"*) ;; *) fail "conversation() does not have: $want" ;; esac
  done
  grep -qE '^import [{] ([^}]*, )?Scrollbar(, [^}]*)? [}] from "gpui-base";$' "$file" ||
    fail "opened.js does not import Scrollbar from gpui-base"
}

# The opened agent's part of the needs-you mod's docs file,
# herdr/guide/mods/needs-you.md, says how to open an agent, what its header,
# brief, Conversation and Trace show, how tall Conversation's questions get
# before they scroll, what Esc does, and what shows for a step the card has
# not reached or its log has nothing for. It names linear place, which the
# slices under the brief come from. It names every key of the Trace, as the
# card's JSON gives them, read from the JSON itself, and Hand-offs, in its
# file on stuck and stopped agents,
# herdr/guide/hand-offs/stuck-agents.md, names the keys the card's JSON
# gives beside it.
case_herdr_readme_says_what_the_opened_agent_shows() {
  local doc=herdr/guide/mods/needs-you.md part handoffs want keys
  part=$(awk '/^## The opened agent$/{ on = 1; next } on && /^##/{ exit } on' "$ROOT/$doc")
  handoffs=$(cat "$ROOT/herdr/guide/hand-offs/stuck-agents.md")
  for want in stand word mark terminal pulls trace Merged Closed; do
    case $handoffs in *"\`$want\`"*) ;; *) fail "herdr/guide/hand-offs/stuck-agents.md does not name \`$want\`" ;; esac
  done
  [ -n "$part" ] || { fail "$doc has no part called The opened agent"; return; }
  for want in 'Brief me & open →' 'ocnus.open' 'header' 'Brief' 'Refresh' 'Conversation' 'Trace' 'Esc' \
    '← Needs you' 'Next needing you →' 'not reached' 'not logged' 'No PR yet' 'Making a brief…' 'linear place' '320 px' \
    'No agent is running for this card.' "Session ended: the card merged and ocnus's watch finished its task." \
    'Session ended: the card was closed, and ocnus put its tab away.'; do
    case $part in *"$want"*) ;; *) fail "The opened agent in $doc does not say: $want" ;; esac
  done
  demo; make_store
  q 'delete from handoffs'
  put 2026-01-01T10:00:00Z new done define
  put 2026-01-01T10:00:50Z define done plan
  out=$("$E" task log demo ABC-122 --json) || { fail "task log --json exited non-zero: $out"; return; }
  keys=$(j '[.trace | keys[]] + [.trace.steps[] | keys[]] + [.trace.steps[].passes[] | keys[]]
    + [.trace.steps[].passes[].stretches[] | keys[]] | unique | .[]')
  [ -n "$keys" ] || { fail "could not read the keys of the Trace: $out"; return; }
  for want in $keys; do
    case $part in *"\`$want\`"*) ;; *) fail "The opened agent in $doc does not name the key \`$want\`" ;; esac
  done
}
