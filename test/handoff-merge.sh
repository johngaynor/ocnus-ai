# Tests for what recording a card's end, with merged next, does: the card
# moves to done on its merge, or is closed or canceled during its write-up,
# nothing is recorded after it, a slice's merge moves its parent, and the
# closed cards are archived, alone or with their slices, when archiving is on.
# Sourced by test/run.sh.

# What the hand-off areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/handoff.sh"

# --- the card moves to done on its merge ------------------------------------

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

# Recording a researched card's end at its research step, once the human
# approved none of what it found, moves it to Done, as a merge does, and
# starts task close for its research session, detached in herdr-core, so
# that its agent ends once its turn does and its tab closes, with nothing for
# the human to run. The block is printed as it is, on stdout, and what
# happened to the card goes to stderr. Nothing more is recorded for the card
# after.
case_handoff_closes_a_research_card() {
  demo; stub_core
  local run want
  research_answered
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
  [ "$(rows)" = 3 ] || fail "expected three rows, its new row, the answer and its end, got $(rows)"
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
    grep -qF '"stateId":"s-done"' <<<"$(changes_sent | grep -F "\"id\":\"id-$card\"")" ||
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
  grep -Eq '^[0-9T:Z-]+  plan +done, then closed$' <<<"$(sed -n 2p <<<"$out")" || fail "the log does not show the end as closed: $out"
  [ "$(printf '%s\n' "$out" | sed -n 4p)" = "    flags: $kept" ] ||
    fail "the log does not show the card not moved under the end: $out"
  # A researched card's end at research.
  research_answered ABC-123
  out=$(printf '%s\n' "$RESEARCH_END" | "$E" task handoff demo ABC-123 2>"$TMP/err") ||
    fail "task handoff exited non-zero for a research end: $(cat "$TMP/err")"
  [ "$out" = "$RESEARCH_END" ] || fail "did not print the research end back as it is: $out"
  grep -qxF "ABC-123 $no" "$TMP/err" || fail "did not say why the research card was not moved: $(cat "$TMP/err")"
  [ "$(q "select flags from handoffs where card = 'ABC-123' order by id desc limit 1")" = "ABC-123 $no" ] ||
    fail "did not keep the research card not moved: $(q "select flags from handoffs where card = 'ABC-123' order by id desc limit 1")"
  out=$("$E" task log demo ABC-123) || fail "task log exited non-zero for the research card: $out"
  grep -qxF "    flags: ABC-123 $no" <<<"$out" || fail "the log does not show the research card not moved: $out"
  [ "$(rows)" = 4 ] || fail "expected four rows, got $(rows)"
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
  research_answered ABC-124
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
    grep -qF '"stateId":"s-canceled"' <<<"$(changes_sent | grep -F "\"id\":\"id-$card\"")" ||
      fail "did not move $card to Canceled at $step: $(changes_sent)"
    grep -qxF "$card moved to Canceled in Linear (it was ${was[$i]})" "$TMP/err" ||
      fail "did not say $card moved to Canceled at $step: $(cat "$TMP/err")"
    [ "$(q "select closed from handoffs where card = '$card' order by id desc limit 1")" = canceled ] ||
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
    grep -qxF '    closed: canceled' <<<"$out" ||
      fail "the log does not show closed: canceled under the end at $step: $out"
    case $out in *merged*) fail "the log says merged for $card, canceled at $step: $out" ;; esac
  done
  ! grep -qF '"stateId":"s-done"' <<<"$(changes_sent)" || fail "moved a canceled card to Done: $(changes_sent)"
  # closed: done is the end slice 3 records without the line.
  block="$(closed_end plan)
closed: done"
  out=$(printf '%s\n' "$block" | "$E" task handoff demo ABC-125 2>"$TMP/err") ||
    fail "task handoff exited non-zero for closed: done: $(cat "$TMP/err")"
  [ "$out" = "$block" ] || fail "did not print the closed: done block back as it is: $out"
  grep -qF '"stateId":"s-done"' <<<"$(changes_sent | grep -F '"id":"id-ABC-125"')" ||
    fail "closed: done did not move ABC-125 to Done: $(changes_sent)"
  [ "$(q "select closed from handoffs where card = 'ABC-125'")" = done ] ||
    fail "did not keep closed: done: $(q "select * from handoffs where card = 'ABC-125'")"
  [ "$(rows)" = 7 ] || fail "expected seven rows, got $(rows)"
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
  grep -Eq '^[0-9T:Z-]+  plan +done, then closed$' <<<"$(sed -n 2p <<<"$out")" || fail "the log does not show the end as closed: $out"
  [ "$(printf '%s\n' "$out" | sed -n 4,5p)" = "    flags: $kept
    closed: canceled" ] || fail "the log does not show the card not moved, then closed: canceled, under the end: $out"
  # A researched card's cancel at research, in a team with no canceled status.
  research_answered ABC-123
  out=$(canceled_end research | "$E" task handoff demo ABC-123 2>"$TMP/err") ||
    fail "task handoff exited non-zero for a research cancel: $(cat "$TMP/err")"
  [ "$out" = "$(canceled_end research)" ] || fail "did not print the research cancel back as it is: $out"
  grep -qxF "ABC-123 $none" "$TMP/err" || fail "did not say why the research card was not moved: $(cat "$TMP/err")"
  [ "$(q "select flags from handoffs where card = 'ABC-123' order by id desc limit 1")" = "ABC-123 $none" ] ||
    fail "did not keep the research card not moved: $(q "select flags from handoffs where card = 'ABC-123' order by id desc limit 1")"
  [ "$(curl_count)" = 3 ] || fail "asked Linear $(curl_count) times, not 3: $(curl_calls)"
  [ "$(changes_sent | grep -c '' || true)" = 1 ] && grep -qF '"stateId":"s-canceled"' <<<"$(changes_sent)" ||
    fail "asked Linear for a change other than ABC-122's cancel: $(changes_sent)"
  [ "$(rows)" = 4 ] || fail "expected four rows, got $(rows)"
}

# Of the pull request's hand-offs, only the merge moves the card. A pull
# request closed without merging hands off failed, or asks the human, and
# Linear is asked nothing; so does a review or a define that is done. (The
# approval moves the card too: see test/handoff-approval.sh.)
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
  space_made other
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

# The merge of a slice that leaves none of its parent's slices open ends
# the parent's run too, so the parent moved to Done loses mac-a's Machine
# label, which its approval put on, alone: no hand-off of its own does. A
# parent with a slice still open keeps it.
case_handoff_takes_the_machine_label_off_a_parent_moved_to_done() {
  demo
  local parent
  machine_named mac-a
  export LINEAR_API_KEY=$KEY
  stub_linear_holder
  for parent in closed open; do
    rm -f "$TMP/linear/"*.json "$TMP/curl-calls.log"; linear_afresh
    [ "$parent" = closed ] || q "delete from handoffs"
    card_labels ABC-100 '[{"id":"type-feat","name":"feat","parent":{"name":"Type"}},{"id":"machine-mac-a","name":"mac-a","parent":{"name":"Machine"}}]'
    if [ "$parent" = closed ]; then
      linear_answers "$(move_answer ABC-122 'In Review' '' '' ABC-100 'In Progress' '{"ABC-123":"Done","ABC-122":"In Review"}')" \
        "$(moved_answer Done)" "$(moved_answer Done)"
    else
      linear_answers "$(move_answer ABC-122 'In Review' '' '' ABC-100 'In Progress' '{"ABC-123":"Todo","ABC-122":"In Review"}')" \
        "$(moved_answer Done)"
    fi
    hand "$MERGE_BLOCK" >/dev/null 2>"$TMP/err" || fail "task handoff exited non-zero with the parent's slices $parent: $(cat "$TMP/err")"
    if [ "$parent" = closed ]; then
      grep -qxF 'ABC-100 moved to Done in Linear (it was In Progress)' "$TMP/err" || fail "did not move the parent to Done: $(cat "$TMP/err")"
      [ -z "$(machine_label ABC-100)" ] || fail "did not take the Machine label off the parent moved to Done: $(label_changes)"
      grep -qxF '{"id":"uuid-ABC-100","input":{"removedLabelIds":["machine-mac-a"]}}' <<< "$(label_changes)" ||
        fail "did not take mac-a's label off the parent alone: $(label_changes)"
    else
      [ "$(machine_label ABC-100)" = mac-a ] || fail "took the Machine label off a parent with a slice open: $(label_changes)"
    fi
  done
}

# While any other sub-issue is open, the parent stays where it is, and the
# note counts and names the open ones.
case_handoff_leaves_a_parent_with_open_slices_on_the_merge() {
  demo
  linear_for_moves "$(move_answer ABC-122 'In Review' '' '' ABC-100 'In Progress' \
      '{"ABC-122":"In Review","ABC-123":"In Progress","ABC-124":"Todo"}')" "$(moved_answer Done)"
  merge_recorded
  [ "$(curl_count)" = 2 ] || fail "asked Linear $(curl_count) times, not 2: $(curl_calls)"
  ! grep -qF 'id-ABC-100' <<<"$(changes_sent)" || fail "moved the parent of open slices: $(changes_sent)"
  grep -qxF 'ABC-100 stays in In Progress: 2 of its 3 slices are still open (ABC-123, ABC-124)' "$TMP/err" ||
    fail "did not say which slices are open: $(cat "$TMP/err")"
}

# A parent that cannot be moved never costs the hand-off either. The merge's
# move is tried again twice, since what kept the parent from moving may
# pass, then kept, for ocnus's watch to make again, which moves the parent
# then. The line that says so names the parent and the first try's reason,
# in place of the parent that was not moved, as the merge's flags do, and
# the slice's move is said once, as the first try made it, with no line
# after it that says the slice is in Done or was not moved: when Linear goes
# out of reach once the slice has moved, so that each retry fails at its
# first question; when it is out of reach for each move of the parent, each
# retry finding the slice in Done already; and when it refuses the parent
# with a 503, a retry's first question with a 503, then the next retry's
# with its own error, which may not pass, so that a retry never loses the
# move the first try's refusal kept. Each row: what Linear does, how many
# times it is asked, then why the parent was not moved.
PARENT_ROWS="out of reach after the slice|5|could not reach Linear (curl: (6) Could not resolve host: api.linear.app)
out of reach for each move of the parent|7|could not reach Linear (curl: (6) Could not resolve host: api.linear.app)
503, then an error for good|5|Linear answered with an error: Service unavailable"
case_handoff_records_the_merge_when_the_parent_cannot_be_moved() {
  demo
  local refusal calls said first retried kept
  first=$(move_answer ABC-122 'In Review' '' '' ABC-100 'In Progress' '{"ABC-122":"In Review"}')
  retried=$(move_answer ABC-122 Done '' '' ABC-100 'In Progress' '{"ABC-122":"Done"}')
  while IFS='|' read -r refusal calls said; do
    rm -rf "$TMP/linear" "$TMP/curl-calls.log" "$TMP/curl-stdin.log"
    q 'delete from handoffs; delete from linear_writes;' || true
    case $refusal in
      'out of reach after the slice')
        linear_for_moves "$first" "$(moved_answer Done)"
        linear_gone_from 3 ;;
      'out of reach for each move of the parent')
        linear_for_moves "$first" "$(moved_answer Done)" '' "$retried" '' "$retried"
        linear_gone_at 3
        linear_gone_at 5
        linear_gone_at 7 ;;
      '503, then an error for good')
        linear_for_moves "$first" "$(moved_answer Done)" "$UNAVAILABLE" "$UNAVAILABLE" '{"errors":[{"message":"Internal server error"}]}'
        linear_status_at 3 503
        linear_status_at 4 503 ;;
    esac
    merge_recorded
    [ "$(curl_count)" = "$calls" ] || fail "$refusal: asked Linear $(curl_count) times, not $calls: $(curl_calls)"
    [ "$(changes_sent | grep -c '"id":"id-ABC-122"')" = 1 ] || fail "$refusal: did not move the slice once: $(changes_sent)"
    [ "$(grep -c '^ABC-122 ' "$TMP/err")" = 1 ] && grep -qxF 'ABC-122 moved to Done in Linear (it was In Review)' "$TMP/err" ||
      fail "$refusal: did not say once, and only, that the slice moved: $(cat "$TMP/err")"
    kept="ABC-122's move (merged) is kept: ABC-100 was not moved: $said; ocnus's watch makes it at "
    [ "$(grep -cF "$kept" "$TMP/err")" = 1 ] && ! grep -qF 'was not moved in Linear' "$TMP/err" ||
      fail "$refusal: did not say the move is kept, naming the parent and why: $(cat "$TMP/err")"
    case $(q 'select flags from handoffs') in "$kept"[0-9][0-9]:[0-9][0-9]) ;; *) fail "$refusal: the merge's flags do not say the move is kept: $(q 'select flags from handoffs')" ;; esac
    [ "$(kept_rows | cut -d '|' -f 2,4,5,6,9)" = 'ABC-122|move|merged|passing|kept' ] || fail "$refusal: did not keep the merge's move: $(kept_rows)"
  done <<< "$PARENT_ROWS"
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
  space_team_made demo "${@:-ABC}"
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
  grep -qF '"variables":{"team":"ABC","number":122}' <<<"$(curl_calls | sed -n 3p)" ||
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
  grep -qF '"after":"cursor-1"' <<<"$(curl_calls | sed -n 6p)" || fail "did not ask for the second page: $(curl_calls | sed -n 6p)"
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
  grep -qF '"variables":{"team":"ABC","number":100}' <<<"$(curl_calls | sed -n 5p)" ||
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
  grep -qF '"variables":{"team":"ABC","number":7}' <<<"$(curl_calls | sed -n 6p)" ||
    fail "did not ask Linear about ABC-7's family: $(curl_calls | sed -n 6p)"
  grep -qF '"variables":{"team":"ABC","number":20}' <<<"$(curl_calls | sed -n 10p)" ||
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
