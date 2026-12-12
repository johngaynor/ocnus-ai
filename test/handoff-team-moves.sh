# Tests for the card's moves by its team's map: at the merge, at the build
# step's and the review step's hand-offs, when the write-up asks for approval,
# and at the approval. Sourced by test/run.sh.

# What the hand-off areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/handoff.sh"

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

# A researched card closed at research merged nothing, so it goes to its
# team's first completed status, Done, whatever the team maps merged to: a
# status's name or leave.
case_handoff_closes_a_research_card_to_done_whatever_the_map_says() {
  demo; stub_core
  local to
  for to in 'Ready to Deploy' leave; do
    rm -rf "$HOME/.config/ocnus/ocnus.db" "$TMP/linear" "$TMP/curl-calls.log"
    research_answered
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

# A sliced card of a team with a map that counts as merged once its last
# open slice has, as below, has ended its run with that slice's, so it
# loses mac-a's Machine label, which its approval put on, though its team's
# map leaves it open in Ready to Deploy. When Linear refuses the question
# for its label, at HTTP status 503, the label stays, and the hand-off says
# so, though the moves were made. When Linear answers nothing to each try
# of ABC-100's move, so that it is kept, and to the first try's question
# for its label, the retry that takes the label off leaves no line that
# says it was left on. Each row: what Linear refuses, then whether ABC-100
# keeps its label. Before round 3, the note was never said once the moves
# were made, and said after a retry took the label off.
LABEL_OFF_ROWS='nothing|no
label|yes
move, then the label once|no'
case_handoff_takes_the_machine_label_off_a_sliced_card_that_counts_as_merged() {
  demo
  team_map ABC merged 'Ready to Deploy'
  merged_in_store ABC-123
  machine_named mac-a
  export LINEAR_API_KEY=$KEY
  stub_linear_holder
  local refused keeps plans note
  note="  note      could not ask Linear for ABC-100's Machine label, so it was left as it is"
  while IFS='|' read -r refused keeps; do
    rm -f "$TMP/linear/"[0-9]*.json "$TMP/curl-calls.log"; linear_afresh
    holder_refuses label none
    q "delete from handoffs where card <> 'ABC-123'"
    store_q "delete from linear_writes;" >/dev/null 2>&1 || true
    card_labels ABC-100 '[{"id":"machine-mac-a","name":"mac-a","parent":{"name":"Machine"}}]'
    plans=$(move_answer ABC-122 'Code Review' "$LONG_STATUSES" '' ABC-100 'In Progress' \
      '{"ABC-123":"Ready to Deploy","ABC-122":"Code Review","ABC-124":"Canceled"}')
    case $refused in
      'move, then the label once')
        # Try 1: the plans, ABC-122's move, ABC-100's move, refused, then
        # the question for its label, refused. Tries 2 and 3: the plans, with
        # ABC-122 in Ready to Deploy, and ABC-100's move, refused; the first
        # of them takes the label off, by the stand-in's own answers.
        linear_answers "$plans" "$(moved_answer 'Ready to Deploy' "$LONG_STATUSES")"
        : > "$TMP/linear/3.json"
        : > "$TMP/linear/4.json"
        plans=$(move_answer ABC-122 'Ready to Deploy' "$LONG_STATUSES" '' ABC-100 'In Progress' \
          '{"ABC-123":"Ready to Deploy","ABC-122":"Ready to Deploy","ABC-124":"Canceled"}')
        printf '%s\n' "$plans" > "$TMP/linear/5.json"
        : > "$TMP/linear/6.json"
        printf '%s\n' "$plans" > "$TMP/linear/9.json"
        : > "$TMP/linear/10.json" ;;
      *)
        linear_answers "$plans" \
          "$(moved_answer 'Ready to Deploy' "$LONG_STATUSES")" "$(moved_answer 'Ready to Deploy' "$LONG_STATUSES")"
        [ "$refused" != label ] || holder_refuses label 503 ;;
    esac
    hand "$MERGE_BLOCK" >/dev/null 2>"$TMP/err" || fail "$refused: task handoff exited non-zero: $(cat "$TMP/err")"
    grep -qxF "ABC-100's merge is recorded in 'demo': none of its slices is open" "$TMP/err" ||
      fail "$refused: did not record ABC-100's merge: $(cat "$TMP/err")"
    if [ "$keeps" = yes ]; then
      [ "$(machine_label ABC-100)" = mac-a ] || fail "$refused: ABC-100 lost its label though Linear refused the question: $(label_changes)"
      grep -qxF "$note: Linear answered with an error: Service unavailable." "$TMP/err" ||
        fail "$refused: did not say ABC-100's label was left on: $(cat "$TMP/err")"
    else
      [ -z "$(machine_label ABC-100)" ] || fail "$refused: did not take the Machine label off ABC-100: $(label_changes)"
      grep -qxF '{"id":"uuid-ABC-100","input":{"removedLabelIds":["machine-mac-a"]}}' <<< "$(label_changes)" ||
        fail "$refused: did not take mac-a's label off ABC-100 alone: $(label_changes)"
      ! grep -qF "$note" "$TMP/err" || fail "$refused: said ABC-100's label was left on, though it came off: $(cat "$TMP/err")"
    fi
    [ "$refused" != 'move, then the label once' ] ||
      grep -qF "ABC-122's move (merged) is kept: ABC-100 was not moved: Linear's answer was empty" "$TMP/err" ||
      fail "$refused: did not keep the move for ABC-100: $(cat "$TMP/err") $(kept_rows)"
  done <<< "$LABEL_OFF_ROWS"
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
  grep -Eq '^ABC-100 +merged +for ' <<<"$out" || fail "the log does not show ABC-100 as merged: $out"
  out=$("$E" task log demo ABC-100 2>&1)
  grep -Eq '^[0-9TZ:-]+  merged +its last slice merged$' <<<"$out" ||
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
    ! grep -qF 'id-ABC-100' <<<"$(changes_sent)" || fail "moved the parent of an open slice with $map mapped: $(changes_sent)"
    grep -qxF 'ABC-100 stays in In Progress: 1 of its 2 slices is still open (ABC-123)' "$TMP/err" ||
      fail "did not say which slice is open with $map mapped: $(cat "$TMP/err")"
    [ "$(q "select count(*) from handoffs where card = 'ABC-100'")" = 0 ] ||
      fail "recorded something of ABC-100 with $map mapped: $(q "select * from handoffs where card = 'ABC-100'")"
  done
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
  ! grep -qF 'children' <<<"$(curl_calls | head -n 1)" || fail "asked Linear for sub-issues the card does not have yet: $(curl_calls | head -n 1)"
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
