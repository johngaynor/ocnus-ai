# Tests for moving a card with `linear move`: to the status each move names,
# a slice's parent with it, and by its team's map. No case reaches Linear: a
# stand-in curl answers from canned files (stub_linear, in
# helpers/linear.sh). Sourced by test/run.sh.

# What the Linear areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/linear.sh"

# --- moving a card: linear move ---------------------------------------------

# A team with one started status, which is both its first and its last.
ONE_STARTED='[{"id":"w-todo","name":"Todo","type":"unstarted","position":1},
  {"id":"w-doing","name":"Doing","type":"started","position":2},
  {"id":"w-done","name":"Done","type":"completed","position":3}]'

# review is the team's last started status by its place, not the last that
# Linear lists: Lab's statuses list In Review first.
case_linear_move_moves_a_card_to_review() {
  saved_key; stub_linear
  linear_answers "$(move_answer ABC-122 'In Progress')" "$(moved_answer 'In Review')"
  out=$("$E" linear move abc-122 review) || fail "linear move exited non-zero: $out"
  [ "$(curl_count)" = 2 ] || fail "asked Linear $(curl_count) times, not 2: $(curl_calls)"
  case $(changes_sent) in
    *'"id":"id-ABC-122"'*'"stateId":"s-review"'*) ;;
    *) fail "did not move the card to In Review: $(changes_sent)" ;;
  esac
  [ "$out" = 'ABC-122 moved to In Review in Linear (it was In Progress)' ] || fail "did not say the card moved: $out"
}

# The same in a team of other names, whose last started status is Checking.
case_linear_move_moves_a_card_to_review_in_a_team_of_other_names() {
  saved_key; stub_linear
  linear_answers "$(move_answer ABC-122 Doing "$OTHER_STATUSES")" "$(moved_answer Checking "$OTHER_STATUSES")"
  out=$("$E" linear move ABC-122 review) || fail "linear move exited non-zero: $out"
  case $(changes_sent) in *'"stateId":"o-checking"'*) ;; *) fail "did not move the card to Checking: $(changes_sent)" ;; esac
  case $out in *"ABC-122 moved to Checking in Linear (it was Doing)"*) ;; *) fail "did not say the card moved: $out" ;; esac
}

# A team with three started statuses, listed out of their order: the last by
# place, Shipping, is neither the first nor the last that Linear lists.
THREE_STARTED='[{"id":"t-doing","name":"Doing","type":"started","position":20},
  {"id":"t-shipping","name":"Shipping","type":"started","position":40},
  {"id":"t-checking","name":"Checking","type":"started","position":30},
  {"id":"t-todo","name":"Todo","type":"unstarted","position":10},
  {"id":"t-done","name":"Done","type":"completed","position":50}]'

# review is picked by place, whatever order Linear lists the statuses in.
case_linear_move_takes_the_last_started_status_by_place() {
  saved_key; stub_linear
  linear_answers "$(move_answer ABC-122 Doing "$THREE_STARTED")" "$(moved_answer Shipping "$THREE_STARTED")"
  out=$("$E" linear move ABC-122 review) || fail "linear move exited non-zero: $out"
  case $(changes_sent) in
    *'"stateId":"t-shipping"'*) ;;
    *) fail "did not move the card to Shipping, the last started status by place: $(changes_sent)" ;;
  esac
  [ "$out" = 'ABC-122 moved to Shipping in Linear (it was Doing)' ] || fail "did not say the card moved: $out"
}

# In a team with one started status, review is that status, so a card in it
# already stays there, and the command has done all it is asked.
case_linear_move_leaves_a_card_in_a_teams_only_started_status() {
  saved_key; stub_linear
  linear_answers "$(move_answer ABC-122 Doing "$ONE_STARTED")"
  out=$("$E" linear move ABC-122 review 2>&1) || fail "linear move exited non-zero: $out"
  [ "$(curl_count)" = 1 ] || fail "asked Linear $(curl_count) times, not 1: $(curl_calls)"
  [ -z "$(changes_sent)" ] || fail "asked Linear to change the card: $(changes_sent)"
  [ "$out" = 'ABC-122 is in Doing already' ] || fail "did not say the card is there already: $out"
}

# started and done are the moves task start and the merge make.
case_linear_move_takes_started_and_done() {
  saved_key; stub_linear
  linear_answers "$(move_answer ABC-122 Todo)" "$(moved_answer 'In Progress')" \
    "$(move_answer ABC-122 'In Review')" "$(moved_answer Done)"
  out=$("$E" linear move ABC-122 started) || fail "linear move started exited non-zero: $out"
  case $out in *"moved to In Progress"*) ;; *) fail "did not move the card to In Progress: $out" ;; esac
  out=$("$E" linear move ABC-122 done) || fail "linear move done exited non-zero: $out"
  case $out in *"moved to Done"*) ;; *) fail "did not move the card to Done: $out" ;; esac
  case $(changes_sent | tr '\n' ' ') in
    *'"stateId":"s-progress"'*'"stateId":"s-done"'*) ;;
    *) fail "did not send In Progress, then Done: $(changes_sent)" ;;
  esac
  # Only the approval moves a card's sub-issues, so these never ask for the
  # card's own: only for its parent's, which the merge reads.
  ! grep -qF children <<<"$(curl_calls | grep -v issueUpdate | sed 's/parent {.*//')" ||
    fail "asked Linear for the card's own sub-issues: $(curl_calls)"
}

# --- moving a card: a slice's parent ----------------------------------------

# A slice's start moves the card it was sliced from to its team's first
# started status too, after the slice; a parent there already is left alone.
case_linear_move_moves_a_slices_parent_to_started() {
  saved_key; stub_linear
  linear_answers "$(move_answer ABC-101 Todo '' '' ABC-100 Todo '{"ABC-101":"Todo","ABC-102":"Todo"}')" \
    "$(moved_answer 'In Progress')" "$(moved_answer 'In Progress')" \
    "$(move_answer ABC-102 Todo '' '' ABC-100 'In Progress' '{"ABC-101":"In Progress","ABC-102":"Todo"}')" \
    "$(moved_answer 'In Progress')"
  out=$("$E" linear move ABC-101 started) || fail "linear move exited non-zero: $out"
  [ "$(curl_count)" = 3 ] || fail "asked Linear $(curl_count) times, not 3: $(curl_calls)"
  case $(changes_sent | tr '\n' ' ') in
    *'"id":"id-ABC-101"'*'"stateId":"s-progress"'*'"id":"id-ABC-100"'*'"stateId":"s-progress"'*) ;;
    *) fail "did not move the slice, then its parent, to In Progress: $(changes_sent)" ;;
  esac
  [ "$out" = 'ABC-101 moved to In Progress in Linear (it was Todo)
ABC-100 moved to In Progress in Linear (it was Todo)' ] || fail "did not say both moved: $out"
  out=$("$E" linear move ABC-102 started) || fail "linear move exited non-zero for the second slice: $out"
  [ "$(curl_count)" = 5 ] || fail "asked Linear $(curl_count) times, not 5: $(curl_calls)"
  [ "$(changes_sent | grep -c 'id-ABC-100')" = 1 ] || fail "moved the parent again: $(changes_sent)"
  [ "$out" = 'ABC-102 moved to In Progress in Linear (it was Todo)
ABC-100 is in In Progress already' ] || fail "did not say the parent is there already: $out"
}

# A slice's merge moves its parent to its team's first completed status once
# every one of its sub-issues is closed: done, canceled or a duplicate. The
# slice counts as closed once it is in Done, whether it moved now or was
# there already.
case_linear_move_moves_a_parent_to_done_once_its_slices_are_closed() {
  saved_key; stub_linear
  local subs='{"ABC-122":"In Review","ABC-123":"Done","ABC-124":"Canceled","ABC-125":"Duplicate"}'
  linear_answers "$(move_answer ABC-122 'In Review' '' '' ABC-100 'In Progress' "$subs")" \
    "$(moved_answer Done)" "$(moved_answer Done)" \
    "$(move_answer ABC-122 Done '' '' ABC-200 'In Progress' '{"ABC-122":"Done","ABC-123":"Done"}')" \
    "$(moved_answer Done)"
  out=$("$E" linear move ABC-122 done) || fail "linear move exited non-zero: $out"
  [ "$(curl_count)" = 3 ] || fail "asked Linear $(curl_count) times, not 3: $(curl_calls)"
  case $(changes_sent | tr '\n' ' ') in
    *'"id":"id-ABC-122"'*'"stateId":"s-done"'*'"id":"id-ABC-100"'*'"stateId":"s-done"'*) ;;
    *) fail "did not move the slice, then its parent, to Done: $(changes_sent)" ;;
  esac
  [ "$out" = 'ABC-122 moved to Done in Linear (it was In Review)
ABC-100 moved to Done in Linear (it was In Progress)' ] || fail "did not say both moved: $out"
  # The slice in Done already: its parent moves all the same.
  out=$("$E" linear move ABC-122 done) || fail "linear move exited non-zero for a slice in Done: $out"
  [ "$(changes_sent | sed -n 3p | grep -c 'id-ABC-200')" = 1 ] || fail "did not move the parent of a slice in Done: $(changes_sent)"
  [ "$out" = 'ABC-122 is in Done already
ABC-200 moved to Done in Linear (it was In Progress)' ] || fail "did not say the parent moved: $out"
}

# While any other sub-issue is open, the parent stays where it is, and the
# command says how many are open and which. That is not a failure.
case_linear_move_leaves_a_parent_with_open_slices() {
  saved_key; stub_linear
  linear_answers "$(move_answer ABC-122 'In Review' '' '' ABC-100 'In Progress' \
      '{"ABC-122":"In Review","ABC-123":"In Progress","ABC-124":"Todo"}')" "$(moved_answer Done)" \
    "$(move_answer ABC-122 'In Review' '' '' ABC-100 'In Progress' '{"ABC-122":"In Review","ABC-123":"Backlog"}')" \
    "$(moved_answer Done)"
  out=$("$E" linear move ABC-122 done 2>&1) || fail "linear move exited non-zero: $out"
  [ "$(curl_count)" = 2 ] || fail "asked Linear $(curl_count) times, not 2: $(curl_calls)"
  ! grep -qF 'id-ABC-100' <<<"$(changes_sent)" || fail "moved the parent of open slices: $(changes_sent)"
  [ "$out" = 'ABC-122 moved to Done in Linear (it was In Review)
ABC-100 stays in In Progress: 2 of its 3 slices are still open (ABC-123, ABC-124)' ] ||
    fail "did not say which slices are open: $out"
  out=$("$E" linear move ABC-122 done 2>&1) || fail "linear move exited non-zero: $out"
  case $out in
    *$'\nABC-100 stays in In Progress: 1 of its 2 slices is still open (ABC-123)') ;;
    *) fail "did not say the one slice that is open: $out" ;;
  esac
}

# A parent only moves forward: one further on is not moved back, and one that
# is done or canceled is not moved at all, whichever move its slice makes.
case_linear_move_moves_no_parent_back() {
  saved_key; stub_linear
  linear_answers "$(move_answer ABC-101 Todo '' '' ABC-100 'In Review')" "$(moved_answer 'In Progress')" \
    "$(move_answer ABC-101 Todo '' '' ABC-100 Done)" "$(moved_answer 'In Progress')" \
    "$(move_answer ABC-101 Todo '' '' ABC-100 Canceled)" "$(moved_answer 'In Progress')" \
    "$(move_answer ABC-122 'In Review' '' '' ABC-100 Canceled '{"ABC-122":"In Review"}')" "$(moved_answer Done)" \
    "$(move_answer ABC-122 'In Review' '' '' ABC-100 Done '{"ABC-122":"In Review"}')" "$(moved_answer Done)"
  out=$("$E" linear move ABC-101 started) || fail "linear move exited non-zero for a parent in review: $out"
  case $out in
    *$'\nABC-100 stays in In Review, which is past In Progress: a card only moves forward') ;;
    *) fail "did not say why the parent in review stays: $out" ;;
  esac
  out=$("$E" linear move ABC-101 started) || fail "linear move exited non-zero for a parent that is done: $out"
  case $out in *$'\nABC-100 stays in Done, which is closed'*) ;; *) fail "did not say why the parent that is done stays: $out" ;; esac
  out=$("$E" linear move ABC-101 started) || fail "linear move exited non-zero for a canceled parent: $out"
  case $out in *$'\nABC-100 stays in Canceled, which is closed'*) ;; *) fail "did not say why the canceled parent stays: $out" ;; esac
  out=$("$E" linear move ABC-122 done) || fail "linear move done exited non-zero for a canceled parent: $out"
  case $out in *$'\nABC-100 stays in Canceled, which is closed'*) ;; *) fail "did not say why the canceled parent stays: $out" ;; esac
  out=$("$E" linear move ABC-122 done) || fail "linear move done exited non-zero for a parent that is done: $out"
  case $out in *$'\nABC-100 is in Done already') ;; *) fail "did not say the parent is done already: $out" ;; esac
  [ "$(curl_count)" = 10 ] || fail "asked Linear $(curl_count) times, not 10: $(curl_calls)"
  ! grep -qF 'id-ABC-100' <<<"$(changes_sent)" || fail "asked Linear to change the parent: $(changes_sent)"
}

# The parent moves only once its slice is closed, so a slice Linear refused
# to move leaves its parent untried, and the command says so.
case_linear_move_leaves_the_parent_of_a_slice_it_could_not_move() {
  saved_key; stub_linear
  linear_answers "$(move_answer ABC-122 'In Review' '' '' ABC-100 'In Progress' '{"ABC-122":"In Review"}')" \
    "$NO_WRITE" "$(moved_answer Done)"
  linear_status_at 2 400
  out=$("$E" linear move ABC-122 done 2>"$TMP/err") && fail "exited zero when the slice was not moved"
  [ "$(curl_count)" = 2 ] || fail "asked Linear $(curl_count) times, not 2: $(curl_calls)"
  ! grep -qF 'id-ABC-100' <<<"$(changes_sent)" || fail "tried to move the parent: $(changes_sent)"
  [ "$(cat "$TMP/err")" = 'ocnus: ABC-122 was not moved in Linear: Linear answered with an error: Invalid scope: `write` required
ocnus: ABC-100 was not moved in Linear: its slice ABC-122 was not moved' ] ||
    fail "did not say why neither was moved: $(cat "$TMP/err")"
}

# ocnus reads up to 50 of a parent's sub-issues. One with more is not
# moved, since one it did not read may be open.
case_linear_move_leaves_a_parent_with_more_slices_than_it_reads() {
  saved_key; stub_linear
  linear_answers "$(move_answer ABC-122 'In Review' '' '' ABC-100 'In Progress' '{"ABC-122":"In Review","ABC-123":"Done"}' |
      jq -c '.data.issues.nodes[0].parent.children.pageInfo.hasNextPage = true')" "$(moved_answer Done)"
  out=$("$E" linear move ABC-122 done 2>"$TMP/err") && fail "exited zero when the parent was not moved"
  [ "$(curl_count)" = 2 ] || fail "asked Linear $(curl_count) times, not 2: $(curl_calls)"
  [ "$out" = 'ABC-122 moved to Done in Linear (it was In Review)' ] || fail "did not say the slice moved: $out"
  [ "$(cat "$TMP/err")" = 'ocnus: ABC-100 was not moved in Linear: it has more than 50 sub-issues, more than ocnus reads' ] ||
    fail "did not say why the parent was not moved: $(cat "$TMP/err")"
}

# approved is the move the approval makes: the card to its team's first
# not-started status (Todo in Lab), then each of its sub-issues the same way.
case_linear_move_moves_an_approved_card_and_its_slices() {
  saved_key; stub_linear
  linear_answers "$(move_answer ABC-122 Backlog '' "[$(move_card ABC-123 Backlog),$(move_card ABC-124 'In Progress')]")" \
    "$(moved_answer Todo)"
  out=$("$E" linear move ABC-122 approved) || fail "linear move approved exited non-zero: $out"
  [ "$(curl_count)" = 3 ] || fail "asked Linear $(curl_count) times, not 3: $(curl_calls)"
  case $(changes_sent | tr '\n' ' ') in
    *'"id":"id-ABC-122"'*'"stateId":"s-todo"'*'"id":"id-ABC-123"'*'"stateId":"s-todo"'*) ;;
    *) fail "did not move the card, then its sub-issue in Backlog, to Todo: $(changes_sent)" ;;
  esac
  [ "$out" = 'ABC-122 moved to Todo in Linear (it was Backlog)
ABC-123 moved to Todo in Linear (it was Backlog)
ABC-124 stays in In Progress, which is past Todo: a card only moves forward' ] || fail "did not say what happened to each card: $out"
}

# The same in a team like PHY's: from Triage to Ready for Dev.
case_linear_move_moves_an_approved_card_to_ready_for_dev() {
  saved_key; stub_linear
  linear_answers "$(move_answer ABC-122 Triage "$PHY_STATUSES")" "$(moved_answer 'Ready for Dev' "$PHY_STATUSES")"
  out=$("$E" linear move ABC-122 approved) || fail "linear move approved exited non-zero: $out"
  case $(changes_sent) in *'"stateId":"p-ready"'*) ;; *) fail "did not move the card to Ready for Dev: $(changes_sent)" ;; esac
  [ "$out" = 'ABC-122 moved to Ready for Dev in Linear (it was Triage)' ] || fail "did not say the card moved: $out"
}

# A sub-issue that cannot be moved fails the command, which still says what
# happened to each card, and still moves the ones it can.
case_linear_move_fails_when_a_slice_cannot_be_moved() {
  saved_key; stub_linear
  linear_answers "$(move_answer ABC-122 Backlog '' "[$(move_card ABC-123 Backlog)]")" "$(moved_answer Todo)" "$NO_WRITE"
  linear_status_at 3 400
  out=$("$E" linear move ABC-122 approved 2>"$TMP/err") && fail "exited zero when a sub-issue was not moved"
  [ "$out" = 'ABC-122 moved to Todo in Linear (it was Backlog)' ] || fail "did not say the card moved: $out"
  [ "$(cat "$TMP/err")" = 'ocnus: ABC-123 was not moved in Linear: Linear answered with an error: Invalid scope: `write` required' ] ||
    fail "did not say the sub-issue was not moved, and why: $(cat "$TMP/err")"
}

# The rules of a move hold for review too: a card that is done or canceled
# is never moved.
case_linear_move_never_moves_a_closed_card() {
  saved_key; stub_linear
  linear_answers "$(move_answer ABC-122 Done)"
  out=$("$E" linear move ABC-122 review 2>&1) || fail "linear move exited non-zero: $out"
  [ -z "$(changes_sent)" ] || fail "asked Linear to change the card: $(changes_sent)"
  case $out in *"ABC-122 stays in Done, which is closed"*) ;; *) fail "did not say why the card stays: $out" ;; esac
}

# The move is the command's whole work, so a move that fails exits non-zero,
# saying that the card was not moved and why.
case_linear_move_fails_when_linear_is_out_of_reach() {
  saved_key; stub_linear
  echo 6 > "$TMP/linear/exit"
  out=$("$E" linear move ABC-122 review 2>&1) && fail "exited zero when Linear was out of reach: $out"
  case $out in
    *"ABC-122 was not moved in Linear: could not reach Linear (curl: (6) Could not resolve host: api.linear.app)"*) ;;
    *) fail "did not say the card was not moved, and why: $out" ;;
  esac
}

case_linear_move_fails_when_linear_refuses_the_change() {
  saved_key; stub_linear
  linear_answers "$(move_answer ABC-122 'In Progress')" "$NO_WRITE"
  linear_status_at 2 400
  out=$("$E" linear move ABC-122 review 2>&1) && fail "exited zero when Linear refused the move: $out"
  case $out in
    *'ABC-122 was not moved in Linear: Linear answered with an error: Invalid scope: `write` required'*) ;;
    *) fail "did not say the card was not moved, and why: $out" ;;
  esac
}

case_linear_move_refuses_what_is_not_a_move() {
  saved_key; stub_linear
  out=$("$E" linear move ABC-122 todo 2>&1) && fail "accepted the move 'todo'"
  case $out in *approved*started*review*done*) ;; *) fail "did not name the moves there are: $out" ;; esac
  "$E" linear move ABC-122 >/dev/null 2>&1 && fail "accepted no move"
  "$E" linear move >/dev/null 2>&1 && fail "accepted no card"
  out=$("$E" linear move ABC review 2>&1) && fail "accepted the card 'ABC'"
  case $out in *"not a card ID"*) ;; *) fail "did not say ABC is not a card ID: $out" ;; esac
  [ "$(curl_count)" = 0 ] || fail "asked Linear about a move that is not one: $(curl_calls)"
}

# canceled is where a card stops, not a place it goes through: its team's
# first canceled status by place, Canceled in Lab and never Duplicate, from
# whatever status it is in while it is open. It moves the card alone: the
# card it was sliced from is not asked for, and stays where it is. A card
# that is there already stays, and so does one that is done or a duplicate,
# as a closed card is never moved. A team with no canceled status has nowhere
# to move it, and the command fails, saying so. A team's map is for the moves
# a card goes through, so it changes none of this: with every move the team
# can map set to leave, a card is cancelled all the same.
case_linear_move_cancels_a_card() {
  saved_key; stub_linear
  linear_answers "$(move_answer ABC-122 'In Review')" "$(moved_answer Canceled)" \
    "$(move_answer ABC-123 'In Progress')" "$(moved_answer Canceled)" \
    "$(move_answer ABC-124 Todo)" "$(moved_answer Canceled)" \
    "$(move_answer ABC-125 Canceled)" "$(move_answer ABC-126 Done)" "$(move_answer ABC-127 Duplicate)" \
    "$(move_answer ABC-128 Doing "$ONE_STARTED")"
  out=$("$E" linear move abc-122 canceled 2>&1) || fail "linear move canceled exited non-zero: $out"
  [ "$out" = 'ABC-122 moved to Canceled in Linear (it was In Review)' ] || fail "did not say the card moved to Canceled: $out"
  [ "$(curl_count)" = 2 ] || fail "asked Linear $(curl_count) times, not 2: $(curl_calls)"
  case $(changes_sent) in
    *'"id":"id-ABC-122"'*'"stateId":"s-canceled"'*) ;;
    *) fail "did not move the card to Canceled, the first canceled status by place: $(changes_sent)" ;;
  esac
  case $(curl_calls | head -n 1) in
    *parent*) fail "asked Linear for the card it was sliced from, which a cancel leaves where it is: $(curl_calls | head -n 1)" ;;
  esac
  team_map ABC built leave reviewed leave prs-open leave
  out=$("$E" linear move ABC-123 canceled 2>&1) || fail "linear move canceled exited non-zero from In Progress, with its team's map set: $out"
  [ "$out" = 'ABC-123 moved to Canceled in Linear (it was In Progress)' ] ||
    fail "did not cancel a card in In Progress, whose team's map leaves its cards where they are at every move it can map: $out"
  out=$("$E" linear move ABC-124 canceled 2>&1) || fail "linear move canceled exited non-zero from Todo: $out"
  [ "$out" = 'ABC-124 moved to Canceled in Linear (it was Todo)' ] || fail "did not cancel a card in Todo: $out"
  [ "$(changes_sent | grep -c 's-canceled')" = 3 ] || fail "did not move each open card to Canceled: $(changes_sent)"
  out=$("$E" linear move ABC-125 canceled 2>&1) || fail "exited non-zero for a card canceled already: $out"
  [ "$out" = 'ABC-125 is in Canceled already' ] || fail "did not say the card is canceled already: $out"
  out=$("$E" linear move ABC-126 canceled 2>&1) || fail "exited non-zero for a card that is done: $out"
  case $out in *"ABC-126 stays in Done, which is closed"*) ;; *) fail "did not leave a card that is done: $out" ;; esac
  out=$("$E" linear move ABC-127 canceled 2>&1) || fail "exited non-zero for a duplicate: $out"
  case $out in *"ABC-127 stays in Duplicate, which is closed"*) ;; *) fail "did not leave a duplicate: $out" ;; esac
  [ "$(changes_sent | grep -c '')" = 3 ] || fail "asked Linear to change a card that is closed: $(changes_sent)"
  out=$("$E" linear move ABC-128 canceled 2>&1) && fail "exited zero in a team with no canceled status: $out"
  case $out in
    *'ABC-128 was not moved in Linear: team ABC has no canceled status in Linear.'*) ;;
    *) fail "did not say the team has no canceled status: $out" ;;
  esac
  [ "$(changes_sent | grep -c '')" = 3 ] || fail "asked Linear to change a card with nowhere to go: $(changes_sent)"
}

# --- moving a card: its team's map ------------------------------------------

# With prs-open mapped to QA, review moves the card to QA, by its name, and
# not to the team's last started status, Ready to Deploy.
case_linear_move_follows_its_teams_map_at_prs_open() {
  saved_key; stub_linear
  team_map ABC prs-open QA
  linear_answers "$(move_answer ABC-122 'In Progress' "$LONG_STATUSES")" "$(moved_answer QA "$LONG_STATUSES")"
  out=$("$E" linear move ABC-122 review) || fail "linear move exited non-zero: $out"
  [ "$(curl_count)" = 2 ] || fail "asked Linear $(curl_count) times, not 2: $(curl_calls)"
  case $(changes_sent) in
    *'"id":"id-ABC-122"'*'"stateId":"l-qa"'*) ;;
    *) fail "did not move the card to QA: $(changes_sent)" ;;
  esac
  [ "$out" = 'ABC-122 moved to QA in Linear (it was In Progress)' ] || fail "did not say the card moved: $out"
}

# With prs-open mapped to leave, the card stays where it is, and the command
# asks Linear for no change, nor anything else.
case_linear_move_leaves_the_card_where_its_teams_map_says_leave() {
  saved_key; stub_linear
  team_map ABC prs-open leave
  linear_answers "$(move_answer ABC-122 'In Progress' "$LONG_STATUSES")" "$(moved_answer 'Ready to Deploy' "$LONG_STATUSES")"
  out=$("$E" linear move ABC-122 review 2>&1) || fail "linear move exited non-zero: $out"
  [ "$(curl_count)" = 0 ] || fail "asked Linear: $(curl_calls)"
  [ "$out" = "ABC-122 stays where it is: team ABC's map leaves it there at prs-open" ] || fail "did not say why the card stays: $out"
}

# A mapped move only goes forward: a card a person has moved further on by
# hand, to Ready to Deploy, stays there, and one that is done is never moved.
case_linear_move_moves_no_card_back_by_its_teams_map() {
  saved_key; stub_linear
  team_map ABC prs-open QA
  linear_answers "$(move_answer ABC-122 'Ready to Deploy' "$LONG_STATUSES")" "$(move_answer ABC-122 Done "$LONG_STATUSES")"
  out=$("$E" linear move ABC-122 review 2>&1) || fail "linear move exited non-zero for a card in Ready to Deploy: $out"
  [ "$out" = 'ABC-122 stays in Ready to Deploy, which is past QA: a card only moves forward' ] ||
    fail "did not say why the card in Ready to Deploy stays: $out"
  out=$("$E" linear move ABC-122 review 2>&1) || fail "linear move exited non-zero for a card that is done: $out"
  [ "$out" = 'ABC-122 stays in Done, which is closed: a card that is done or canceled is never moved' ] ||
    fail "did not say why the card that is done stays: $out"
  [ "$(curl_count)" = 2 ] || fail "asked Linear $(curl_count) times, not 2: $(curl_calls)"
  [ -z "$(changes_sent)" ] || fail "asked Linear to change the card: $(changes_sent)"
}

# Each card goes by its own team's map, from its ID: a map for another team,
# or one for another move of its own, leaves review on ocnus's own rule, the
# team's last started status.
case_linear_move_goes_by_its_own_teams_map() {
  saved_key; stub_linear
  team_map XYZ prs-open QA
  team_map ABC built QA
  linear_answers "$(move_answer ABC-122 'In Progress' "$LONG_STATUSES")" "$(moved_answer 'Ready to Deploy' "$LONG_STATUSES")"
  out=$("$E" linear move ABC-122 review) || fail "linear move exited non-zero: $out"
  case $(changes_sent) in
    *'"stateId":"l-deploy"'*) ;;
    *) fail "did not move the card to Ready to Deploy, its team's last started status: $(changes_sent)" ;;
  esac
  [ "$out" = 'ABC-122 moved to Ready to Deploy in Linear (it was In Progress)' ] || fail "did not say the card moved: $out"
}

# A name the team no longer has moves nothing: the card stays where it is,
# and the command exits non-zero, naming the name it could not find.
case_linear_move_says_which_name_its_team_lacks() {
  saved_key; stub_linear
  team_map ABC prs-open QA
  linear_answers "$(move_answer ABC-122 'In Progress')" "$(moved_answer 'In Review')"
  out=$("$E" linear move ABC-122 review 2>"$TMP/err") && fail "exited zero when the team has no QA: $out"
  [ "$(curl_count)" = 1 ] || fail "asked Linear $(curl_count) times, not 1: $(curl_calls)"
  [ -z "$(changes_sent)" ] || fail "asked Linear to change the card: $(changes_sent)"
  [ "$(cat "$TMP/err")" = 'ocnus: ABC-122 was not moved in Linear: team ABC has no status named QA, which its map names for prs-open' ] ||
    fail "did not say which name the team lacks: $(cat "$TMP/err")"
}

# A move reads its team's map alone, so a bad value elsewhere in the settings
# file, another team's map among them, stops none; a map that cannot be read
# moves nothing, saying why, and asks Linear nothing. A file that names no
# "teams" maps nothing, though it is not JSON: the card moves by ocnus's own
# rule, as before.
case_linear_move_reads_the_map_alone() {
  saved_key; stub_linear
  mkdir -p "$HOME/.config/ocnus"
  printf '{"archive":"yes","teams":{"ABC":{"moves":{"prs-open":"QA"}}}}\n' > "$HOME/.config/ocnus/settings.json"
  linear_answers "$(move_answer ABC-122 'In Progress' "$LONG_STATUSES")" "$(moved_answer QA "$LONG_STATUSES")" \
    "$(move_answer ABC-122 'In Progress' "$LONG_STATUSES")" "$(moved_answer 'Ready to Deploy' "$LONG_STATUSES")" \
    "$(move_answer ABC-122 'In Progress' "$LONG_STATUSES")" "$(moved_answer 'Ready to Deploy' "$LONG_STATUSES")"
  out=$("$E" linear move ABC-122 review) || fail "linear move exited non-zero with a bad \"archive\": $out"
  [ "$out" = 'ABC-122 moved to QA in Linear (it was In Progress)' ] || fail "did not move the card to QA: $out"
  printf '{"teams":{"ABC":{"moves":{"prs-open":5}}}}\n' > "$HOME/.config/ocnus/settings.json"
  out=$("$E" linear move ABC-122 review 2>&1) && fail "exited zero with a map it cannot read: $out"
  [ "$(curl_count)" = 2 ] || fail "asked Linear with a map it cannot read: $(curl_calls)"
  case $out in
    *"ABC-122 was not moved in Linear: $HOME/.config/ocnus/settings.json is not valid settings: its \"teams\" maps ABC's prs-open to 5"*) ;;
    *) fail "did not say why the card was not moved: $out" ;;
  esac
  printf '{"archive": \n' > "$HOME/.config/ocnus/settings.json"
  out=$("$E" linear move ABC-122 review 2>&1) || fail "linear move exited non-zero with a file that is not JSON and names no \"teams\": $out"
  case $(changes_sent) in
    *'"stateId":"l-qa"'*'"stateId":"l-deploy"'*) ;;
    *) fail "did not move the card to Ready to Deploy, its team's last started status: $(changes_sent)" ;;
  esac
  [ "$out" = 'ABC-122 moved to Ready to Deploy in Linear (it was In Progress)' ] || fail "did not say the card moved: $out"
  printf '{"teams":{"XYZ":{"moves":{"prs-open":5}},"abc":{"moves":{"prs-open":"QA"}}}}\n' > "$HOME/.config/ocnus/settings.json"
  out=$("$E" linear move ABC-122 review 2>&1) || fail "linear move exited non-zero with another team's bad map: $out"
  [ "$(changes_sent | grep -c '"stateId":"l-deploy"')" = 2 ] ||
    fail "did not move the card to Ready to Deploy with another team's bad map: $(changes_sent)"
  [ "$out" = 'ABC-122 moved to Ready to Deploy in Linear (it was In Progress)' ] ||
    fail "did not say the card moved with another team's bad map: $out"
}

# --- moving a card: its team's map at the approval and at the start ---------

# With approved mapped to Ready for Dev, the approval moves the card there, by
# its name, and not to its team's first not-started status, Needs Approval.
# Each of its sub-issues moves by its own team's map: one of the card's team
# to Ready for Dev too, one of a team that maps approved to Up Next there,
# and one of a team with no map to its team's first not-started status.
case_linear_move_moves_an_approved_card_and_its_slices_by_their_teams_maps() {
  saved_key; stub_linear
  team_map ABC approved 'Ready for Dev'
  team_map XYZ approved 'Up Next'
  linear_answers "$(move_answer ABC-122 'Needs Approval' "$GATED_STATUSES" \
      "[$(move_card ABC-123 Backlog "$GATED_STATUSES"),$(move_card XYZ-8 Backlog "$PHY_STATUSES"),$(move_card QRS-9 Backlog)]")" \
    "$(moved_answer 'Ready for Dev' "$GATED_STATUSES")" "$(moved_answer 'Ready for Dev' "$GATED_STATUSES")" \
    "$(moved_answer 'Up Next' "$PHY_STATUSES")" "$(moved_answer Todo)"
  out=$("$E" linear move ABC-122 approved) || fail "linear move approved exited non-zero: $out"
  [ "$(curl_count)" = 5 ] || fail "asked Linear $(curl_count) times, not 5: $(curl_calls)"
  case $(changes_sent | tr '\n' ' ') in
    *'"id":"id-ABC-122"'*'"stateId":"g-ready"'*'"id":"id-ABC-123"'*'"stateId":"g-ready"'*'"id":"id-XYZ-8"'*'"stateId":"p-next"'*'"id":"id-QRS-9"'*'"stateId":"s-todo"'*) ;;
    *) fail "did not move the card, then each sub-issue, by its own team's map: $(changes_sent)" ;;
  esac
  [ "$out" = 'ABC-122 moved to Ready for Dev in Linear (it was Needs Approval)
ABC-123 moved to Ready for Dev in Linear (it was Backlog)
XYZ-8 moved to Up Next in Linear (it was Backlog)
QRS-9 moved to Todo in Linear (it was Backlog)' ] || fail "did not say where each card moved: $out"
}

# With approved mapped to leave, the card stays where it is, and so does its
# sub-issue of the same team. Linear is still asked for the sub-issues, since
# one of another team goes by its own team's map: here it has none, and moves
# to its team's first not-started status.
case_linear_move_leaves_an_approved_card_where_its_teams_map_says_leave() {
  saved_key; stub_linear
  team_map ABC approved leave
  linear_answers "$(move_answer ABC-122 Backlog '' "[$(move_card ABC-123 Backlog),$(move_card PHY-8 Backlog "$PHY_STATUSES")]")" \
    "$(moved_answer 'Ready for Dev' "$PHY_STATUSES")"
  out=$("$E" linear move ABC-122 approved 2>&1) || fail "linear move approved exited non-zero: $out"
  [ "$(curl_count)" = 2 ] || fail "asked Linear $(curl_count) times, not 2: $(curl_calls)"
  [ "$(changes_sent | grep -c '')" = 1 ] || fail "asked Linear for more than one change: $(changes_sent)"
  case $(changes_sent) in
    *'"id":"id-PHY-8"'*'"stateId":"p-ready"'*) ;;
    *) fail "did not move the sub-issue of the team with no map: $(changes_sent)" ;;
  esac
  [ "$out" = "ABC-122 stays where it is: team ABC's map leaves it there at approved
ABC-123 stays where it is: team ABC's map leaves it there at approved
PHY-8 moved to Ready for Dev in Linear (it was Backlog)" ] || fail "did not say what happened to each card: $out"
}

# The rules of a move hold at a mapped approval, for each card on its own: a
# card in the status its map names stays, one a person has moved further on
# is not moved back, one that is canceled or done is never moved, and one
# whose team's map names a status the team no longer has is not moved,
# which fails the command, naming the name it could not find.
case_linear_move_keeps_the_rules_of_a_move_at_a_mapped_approval() {
  saved_key; stub_linear
  team_map ABC approved 'Ready for Dev'
  team_map XYZ approved QA
  linear_answers "$(move_answer ABC-122 'Ready for Dev' "$GATED_STATUSES" \
      "[$(move_card ABC-123 'In Progress' "$GATED_STATUSES"),$(move_card ABC-124 Canceled "$GATED_STATUSES"),$(move_card ABC-125 Done "$GATED_STATUSES"),$(move_card XYZ-8 Backlog)]")"
  out=$("$E" linear move ABC-122 approved 2>"$TMP/err") && fail "exited zero when a sub-issue's team has no QA: $out"
  [ "$(curl_count)" = 1 ] || fail "asked Linear $(curl_count) times, not 1: $(curl_calls)"
  [ -z "$(changes_sent)" ] || fail "asked Linear to change a card: $(changes_sent)"
  [ "$out" = 'ABC-122 is in Ready for Dev already
ABC-123 stays in In Progress, which is past Ready for Dev: a card only moves forward
ABC-124 stays in Canceled, which is closed: a card that is done or canceled is never moved
ABC-125 stays in Done, which is closed: a card that is done or canceled is never moved' ] ||
    fail "did not say why each card stays: $out"
  [ "$(cat "$TMP/err")" = 'ocnus: XYZ-8 was not moved in Linear: team XYZ has no status named QA, which its map names for approved' ] ||
    fail "did not say which name the sub-issue's team lacks: $(cat "$TMP/err")"
}

# A sub-issue's team whose map cannot be read stops that sub-issue alone,
# saying why: the card and the sub-issues of other teams still move.
case_linear_move_reads_each_teams_map_alone_at_an_approval() {
  saved_key; stub_linear
  mkdir -p "$HOME/.config/ocnus"
  printf '{"teams":{"XYZ":{"moves":{"approved":5}}}}\n' > "$HOME/.config/ocnus/settings.json"
  linear_answers "$(move_answer ABC-122 Backlog '' "[$(move_card XYZ-8 Backlog),$(move_card ABC-123 Backlog)]")" \
    "$(moved_answer Todo)" "$(moved_answer Todo)"
  out=$("$E" linear move ABC-122 approved 2>"$TMP/err") && fail "exited zero with a sub-issue's map it cannot read: $out"
  [ "$(curl_count)" = 3 ] || fail "asked Linear $(curl_count) times, not 3: $(curl_calls)"
  [ "$out" = 'ABC-122 moved to Todo in Linear (it was Backlog)
ABC-123 moved to Todo in Linear (it was Backlog)' ] || fail "did not move the card and the sub-issue of its own team: $out"
  case $(cat "$TMP/err") in
    "ocnus: XYZ-8 was not moved in Linear: $HOME/.config/ocnus/settings.json is not valid settings: its \"teams\" maps XYZ's approved to 5"*) ;;
    *) fail "did not say why the sub-issue was not moved: $(cat "$TMP/err")" ;;
  esac
  ! grep -qF 'id-XYZ-8' <<<"$(changes_sent)" || fail "asked Linear to change the sub-issue: $(changes_sent)"
}

# Linear's answer to a start's question about the slice $1, in the status
# named $2 of the statuses $3, and the card it was sliced from, $4, in the
# status named $5 of the statuses $6: two cards of two teams, which
# move_answer gives one team's statuses.
slice_of_another_team() {
  move_answer "$1" "$2" "$3" '' "$4" "$2" "{\"$1\":\"$2\"}" |
    jq -c --argjson parent "$(move_card "$4" "$5" "$6")" '.data.issues.nodes[0].parent |= ($parent + {children: .children})'
}

# A slice's start moves the card it was sliced from by that card's own team's
# map, and the slice by its own: a slice whose team maps started to leave
# stays, while its parent, of a team that maps started to Checking, moves
# there, and not to that team's first started status, Doing. The other way
# round, the slice moves to Checking and its parent stays. A team that maps
# another move alone still starts its cards by ocnus's own rule.
case_linear_move_moves_a_slices_parent_by_its_own_teams_map() {
  saved_key; stub_linear
  team_map ABC started leave
  team_map XYZ started Checking prs-open leave
  team_map QRS prs-open leave
  linear_answers "$(slice_of_another_team ABC-101 Todo "$LAB_STATUSES" XYZ-100 Waiting "$OTHER_STATUSES")" \
    "$(moved_answer Checking "$OTHER_STATUSES")" \
    "$(slice_of_another_team XYZ-102 Waiting "$OTHER_STATUSES" ABC-100 Todo "$LAB_STATUSES")" \
    "$(moved_answer Checking "$OTHER_STATUSES")" \
    "$(slice_of_another_team QRS-103 Todo "$LAB_STATUSES" QRS-100 Todo "$LAB_STATUSES")" \
    "$(moved_answer 'In Progress')" "$(moved_answer 'In Progress')"
  out=$("$E" linear move ABC-101 started 2>&1) || fail "linear move started exited non-zero: $out"
  [ "$(curl_count)" = 2 ] || fail "asked Linear $(curl_count) times, not 2: $(curl_calls)"
  case $(changes_sent) in
    *'"id":"id-XYZ-100"'*'"stateId":"o-checking"'*) ;;
    *) fail "did not move the parent to Checking: $(changes_sent)" ;;
  esac
  [ "$out" = "ABC-101 stays where it is: team ABC's map leaves it there at started
XYZ-100 moved to Checking in Linear (it was Waiting)" ] || fail "did not say the slice stays and its parent moved: $out"
  out=$("$E" linear move XYZ-102 started 2>&1) || fail "linear move started exited non-zero the other way round: $out"
  [ "$(curl_count)" = 4 ] || fail "asked Linear $(curl_count) times, not 4: $(curl_calls)"
  [ "$(changes_sent | grep -c '')" = 2 ] || fail "asked Linear to change the parent on leave: $(changes_sent)"
  [ "$out" = "XYZ-102 moved to Checking in Linear (it was Waiting)
ABC-100 stays where it is: team ABC's map leaves it there at started" ] || fail "did not say the slice moved and its parent stays: $out"
  out=$("$E" linear move QRS-103 started 2>&1) || fail "linear move started exited non-zero for a team that maps another move: $out"
  [ "$out" = 'QRS-103 moved to In Progress in Linear (it was Todo)
QRS-100 moved to In Progress in Linear (it was Todo)' ] || fail "did not start the cards of a team that maps another move by ocnus's own rule: $out"
}
