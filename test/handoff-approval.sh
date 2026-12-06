# Tests for what recording the approval does: the card and its slices move
# to not-started, and an approval by the setting, with the breakdown approval
# off. Sourced by test/run.sh.

# What the hand-off areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/handoff.sh"

# --- the card and its slices move to not-started on approval ----------------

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
