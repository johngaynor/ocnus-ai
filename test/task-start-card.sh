# Tests for the card `task start` starts from: the branch it names from the
# card, the card moved to its team's first started status, a type and title
# given instead of Linear's, and a card held for the cards that block it.
# Sourced by test/run.sh.

# What the task areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/task.sh"
# What the Linear areas share, for what a question to Linear costs.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/linear.sh"

# --- tasks: the card a task is started from ---------------------------------

# The branch is named from the card in Linear: the type its label gives, its
# ID, and the first four words of its title, in lowercase with hyphens. a, an
# and the are left out, and so is anything a branch name cannot hold.
case_task_start_names_the_branch_from_the_card() {
  task_demo api
  linear_answers "$(card_answer ABC-122 "The project's \`task start\` takes a Card, at last!" feat)"
  out=$("$E" task start demo ABC-122) || fail "task start exited non-zero: $out"
  local task=abc-122-projects-task-start-takes
  [ "$(branch_of "$T/$task/api")" = "feat/$task" ] || fail "the worktree is not on feat/$task: $(ls "$T" 2>&1)"
  [ "$(last_call)" = "$(start_tab "$task" "$T/$task/api" 'ocnus task build demo ABC-122')" ] || fail "wrong last call: $(last_call)"
  case $out in *"feat/$task"*) ;; *) fail "did not say which branch: $out" ;; esac
}

# The branch's type is the card's, whichever of them it is. After each card
# comes the move's question, about a card in progress already.
case_task_start_takes_the_cards_type() {
  task_demo api
  linear_answers "$(card_answer ABC-1 X feat)" "$(move_answer ABC-1 'In Progress')" \
    "$(card_answer ABC-2 X fix)" "$(move_answer ABC-2 'In Progress')" "$(card_answer ABC-3 X chore)"
  local n=0 type
  for type in feat fix chore; do
    n=$((n + 1))
    "$E" task start demo "ABC-$n" >/dev/null 2>&1 || fail "task start exited non-zero for a $type card"
    [ "$(branch_of "$T/abc-$n-x/api")" = "$type/abc-$n-x" ] || fail "the $type card's task is not on $type/abc-$n-x"
  done
}

# A title with nothing a branch name can hold leaves the card's ID alone.
case_task_start_with_a_title_of_no_plain_words() {
  task_demo api
  linear_answers "$(card_answer ABC-1 '✨ — a ✨' feat)"
  "$E" task start demo ABC-1 >/dev/null || fail "task start exited non-zero"
  [ "$(branch_of "$T/abc-1/api")" = feat/abc-1 ] || fail "the task is not abc-1 on feat/abc-1: $(ls "$T" 2>&1)"
}

case_task_start_takes_a_lowercase_card() {
  task_demo api
  "$E" task start demo abc-1 >/dev/null || fail "task start exited non-zero"
  [ "$(branch_of "$T/abc-1-x/api")" = feat/abc-1-x ] || fail "no task for the card"
}

# A branch was what task start took before. Say what it takes now.
case_task_start_refuses_a_branch() {
  task_demo api
  start_refused 'ocnus task start demo ABC-122' feat/abc-122-short-title
  start_refused 'takes the card' fix/x
  [ "$(curl_count)" = 0 ] || fail "asked Linear about a branch"
}

case_task_start_refuses_a_bad_card() {
  task_demo api
  start_refused 'which card' ''
  local c
  for c in abc ABC- -1 'ABC 1' ABC-1x '1-ABC'; do
    start_refused 'not a card ID like ABC-122' "$c"
  done
  [ "$(curl_count)" = 0 ] || fail "asked Linear about something that is not a card"
}

# Everything Linear is asked comes before anything is made, so a card it
# cannot find leaves no branch behind either.
case_task_start_refuses_a_card_linear_does_not_have() {
  task_demo api
  linear_answers "$NO_CARD"
  start_refused 'Linear has no card ABC-1' ABC-1
  [ -z "$(git -C "$API" branch --list 'feat/*')" ] || fail "made a branch: $(git -C "$API" branch --list)"
}

case_task_start_refuses_a_card_with_no_type() {
  task_demo api
  linear_answers "$(card_answer ABC-1 X)"
  start_refused 'ocnus task new demo ABC-1' ABC-1
  start_refused 'has no type' ABC-1
}

case_task_start_refuses_a_type_that_is_not_a_branch_type() {
  task_demo api
  linear_answers "$(card_answer ABC-1 X docs)"
  start_refused "'docs'" ABC-1
}

case_task_start_needs_a_saved_key() {
  task_demo api
  unset LINEAR_API_KEY
  start_refused 'ocnus linear key' ABC-1
  # It also says the card can be started with its type and title given.
  start_refused "ocnus task start demo ABC-1 --type <type> --title '<title>'" ABC-1
  [ "$(curl_count)" = 0 ] || fail "asked Linear with no key"
}

case_task_start_stops_when_linear_is_out_of_reach() {
  task_demo api
  echo 6 > "$TMP/linear/exit"
  start_refused 'could not reach Linear' ABC-1
}

# --- tasks: the card moves to its team's first started status ---------------

# Make each call to Linear note, in tabs-at-call.log, how many tabs Herdr had
# been asked for by then.
tabs_at_each_call() {
  mv "$TMP/bin/curl" "$TMP/bin/curl-stub"
  stand_in "$TMP/bin/curl" <<EOF
#!/usr/bin/env bash
n=\$(grep -c '^do tab\.new ' "$TMP/herdr-calls.log" 2>/dev/null) || true
echo "\${n:-0}" >> "$TMP/tabs-at-call.log"
exec "$TMP/bin/curl-stub" "\$@"
EOF
}

# Once the task is made and its tab open, the card moves to the started
# status that comes first in its team's order, not the first Linear lists.
case_task_start_moves_the_card_to_started() {
  task_demo api
  tabs_at_each_call
  linear_answers "$(card_answer ABC-1 X feat)" "$(move_answer ABC-1 Todo)" "$(moved_answer 'In Progress')"
  out=$("$E" task start demo ABC-1) || fail "task start exited non-zero: $out"
  [ -d "$T/abc-1-x/api" ] || fail "no worktree"
  [ "$(curl_count)" = 3 ] || fail "asked Linear $(curl_count) times, not 3: $(curl_calls)"
  case $(changes_sent) in
    *'"id":"id-ABC-1"'*'"stateId":"s-progress"'*) ;;
    *) fail "did not move the card to In Progress: $(changes_sent)" ;;
  esac
  [ "$(tr '\n' ' ' < "$TMP/tabs-at-call.log")" = '0 1 1 ' ] ||
    fail "the card was not moved after its tab was opened: $(tr '\n' ' ' < "$TMP/tabs-at-call.log")"
  case $out in *"card      ABC-1 moved to In Progress in Linear (it was Todo)"*) ;; *) fail "did not say the card moved: $out" ;; esac
}

# The status is picked by its kind and its place, whatever the team calls it.
case_task_start_moves_the_card_in_a_team_of_other_names() {
  task_demo api
  linear_answers "$(card_answer ABC-1 X feat)" "$(move_answer ABC-1 Waiting "$OTHER_STATUSES")" \
    "$(moved_answer Doing "$OTHER_STATUSES")"
  out=$("$E" task start demo ABC-1) || fail "task start exited non-zero: $out"
  case $(changes_sent) in *'"stateId":"o-doing"'*) ;; *) fail "did not move the card to Doing: $(changes_sent)" ;; esac
  case $out in *"ABC-1 moved to Doing in Linear (it was Waiting)"*) ;; *) fail "did not say the card moved: $out" ;; esac
}

# A card further along, in review or done, is never moved back.
case_task_start_moves_no_card_back() {
  task_demo api
  linear_answers "$(card_answer ABC-1 X feat)" "$(move_answer ABC-1 'In Review')" \
    "$(card_answer ABC-2 Y feat)" "$(move_answer ABC-2 Done)"
  out=$("$E" task start demo ABC-1) || fail "task start exited non-zero for a card in review: $out"
  case $out in *"ABC-1 stays in In Review, which is past In Progress"*) ;; *) fail "did not say why the card in review stays: $out" ;; esac
  out=$("$E" task start demo ABC-2) || fail "task start exited non-zero for a card that is done: $out"
  case $out in *"ABC-2 stays in Done, which is closed"*) ;; *) fail "did not say why the card that is done stays: $out" ;; esac
  [ "$(curl_count)" = 4 ] || fail "asked Linear $(curl_count) times, not 4: $(curl_calls)"
  [ -z "$(changes_sent)" ] || fail "asked Linear to change a card: $(changes_sent)"
}

# The task is made before the card moves, so a move that fails is a note.
# Linear out of reach may pass, so the move is kept, for ocnus's watch to
# make, and the note says so, and why.
case_task_start_goes_on_when_the_card_cannot_be_moved() {
  task_demo api
  linear_gone_from 2
  out=$("$E" task start demo ABC-1 2>&1) || fail "task start exited non-zero when the move could not be made: $out"
  [ -d "$T/abc-1-x/api" ] || fail "no worktree"
  [ "$(last_call)" = "$(start_tab abc-1-x "$T/abc-1-x/api")" ] || fail "did not open the tab: $(last_call)"
  case $out in
    *"note      ABC-1's move (started) is kept: could not reach Linear (curl: (6) Could not resolve host: api.linear.app); ocnus's watch makes it at "[0-9][0-9]:[0-9][0-9]$'\n'*) ;;
    *) fail "did not say the move is kept, and why: $out" ;;
  esac
  case $out in *"run this again"*) fail "said to run task start again: $out" ;; esac
  case $out in *"Opened task 'abc-1-x'"*) ;; *) fail "did not say the task was opened: $out" ;; esac
}

# Each note task start prints that still needs the human is kept as its start
# row's flags, so task log shows it once the tab that printed it has gone: here
# a repo Claude Code has not trusted, and a card a key that cannot write could
# not move. The case runs task start from no Herdr terminal, so the notes are
# kept whoever ran it: the write-up agent in its tab, or the human.
case_task_start_keeps_its_notes_in_the_log() {
  claude_state; task_demo api
  linear_answers "$(card_answer ABC-1 X feat)" "$(move_answer ABC-1 Todo)" "$NO_WRITE"
  linear_status_at 3 400
  out=$("$E" task start demo ABC-1) || fail "task start exited non-zero: $out"
  local trust='Claude Code will ask once in the tab whether to trust api. It asks once for each repo.'
  local moved='ABC-1 was not moved in Linear: Linear answered with an error: Invalid scope: `write` required'
  for want in "$trust" "$moved"; do
    case $out in *"note      $want"$'\n'*) ;; *) fail "task start did not say: $want: $out" ;; esac
  done
  out=$("$E" task log demo ABC-1) || fail "task log exited non-zero: $out"
  grep -Eq '  start      done, then refresh$' <<<"$(sed -n 2p <<<"$out")" ||
    fail "the log does not show the start: $out"
  [ "$(printf '%s\n' "$out" | sed -n 3p)" = "    flags: $trust; $moved" ] ||
    fail "the log does not show task start's notes under its row: $out"
  out=$("$E" task log demo ABC-1 --json) || fail "task log --json exited non-zero: $out"
  [ "$(printf '%s' "$out" | jq -r '.steps[0].flags')" = "$trust; $moved" ] ||
    fail "the JSON does not show task start's notes: $out"
  # With the repo trusted and the card moved, there is nothing to keep.
  claude_state "{\"projects\":{\"$HOME/Dev/api\":{\"hasTrustDialogAccepted\":true}}}"
  linear_answers "$(card_answer ABC-1 X feat)" "$(move_answer ABC-1 Todo)" "$NO_WRITE" \
    "$(card_answer ABC-2 Y feat)" "$(move_answer ABC-2 Todo)" "$(moved_answer 'In Progress')"
  out=$("$E" task start demo ABC-2) || fail "task start exited non-zero for a card with no notes: $out"
  case $out in *"note "*) fail "task start printed a note: $out" ;; esac
  out=$("$E" task log demo ABC-2 --json) || fail "task log --json exited non-zero: $out"
  [ "$(printf '%s' "$out" | jq -r '.steps[0].flags')" = null ] ||
    fail "kept flags for a task start with no notes: $out"
}

# A slice's start moves the card it was sliced from to In Progress too, after
# the slice. A second slice, with the parent there already, leaves it alone.
case_task_start_moves_a_slices_parent_to_started() {
  task_demo api
  linear_answers "$(card_answer ABC-101 X feat ABC-100)" \
    "$(move_answer ABC-101 Todo '' '' ABC-100 Todo '{"ABC-101":"Todo","ABC-102":"Todo"}')" \
    "$(moved_answer 'In Progress')" "$(moved_answer 'In Progress')" \
    "$(card_answer ABC-102 Y feat ABC-100)" \
    "$(move_answer ABC-102 Todo '' '' ABC-100 'In Progress' '{"ABC-101":"In Progress","ABC-102":"Todo"}')" \
    "$(moved_answer 'In Progress')"
  out=$("$E" task start demo ABC-101) || fail "task start exited non-zero: $out"
  [ "$(curl_count)" = 4 ] || fail "asked Linear $(curl_count) times, not 4: $(curl_calls)"
  case $(changes_sent | tr '\n' ' ') in
    *'"id":"id-ABC-101"'*'"stateId":"s-progress"'*'"id":"id-ABC-100"'*'"stateId":"s-progress"'*) ;;
    *) fail "did not move the slice, then its parent, to In Progress: $(changes_sent)" ;;
  esac
  case $out in
    *"card      ABC-101 moved to In Progress in Linear (it was Todo)"$'\n'"  card      ABC-100 moved to In Progress in Linear (it was Todo)"$'\n'*) ;;
    *) fail "did not say the slice and its parent moved: $out" ;;
  esac
  case $out in *"note      ABC-"*) fail "task start printed a note on a card: $out" ;; esac
  out=$("$E" task start demo ABC-102) || fail "task start exited non-zero for the second slice: $out"
  [ "$(curl_count)" = 7 ] || fail "asked Linear $(curl_count) times, not 7: $(curl_calls)"
  [ "$(changes_sent | grep -c 'id-ABC-100')" = 1 ] || fail "moved the parent again: $(changes_sent)"
  case $out in *"card      ABC-100 is in In Progress already"$'\n'*) ;; *) fail "did not say the parent is there already: $out" ;; esac
}

# A parent that cannot be moved is a note like the card's own, kept in the
# start row's flags, and the task is still made and its tab opened.
case_task_start_keeps_a_parent_it_could_not_move_in_the_log() {
  task_demo api
  claude_state "{\"projects\":{\"$HOME/Dev/api\":{\"hasTrustDialogAccepted\":true}}}"
  linear_answers "$(card_answer ABC-101 X feat ABC-100)" \
    "$(move_answer ABC-101 Todo '' '' ABC-100 Todo '{"ABC-101":"Todo"}')" "$(moved_answer 'In Progress')" "$NO_WRITE"
  linear_status_at 4 400
  out=$("$E" task start demo ABC-101) || fail "task start exited non-zero: $out"
  [ -d "$T/abc-101-x/api" ] || fail "no worktree"
  [ "$(last_call)" = "$(start_tab abc-101-x "$T/abc-101-x/api" 'ocnus task build demo ABC-101')" ] || fail "did not open the tab: $(last_call)"
  local moved='ABC-100 was not moved in Linear: Linear answered with an error: Invalid scope: `write` required'
  case $out in
    *"card      ABC-101 moved to In Progress in Linear (it was Todo)"$'\n'"  note      $moved"$'\n'*) ;;
    *) fail "did not say the slice moved and its parent was not moved, and why: $out" ;;
  esac
  case $out in *"Opened task 'abc-101-x'"*) ;; *) fail "did not say the task was opened: $out" ;; esac
  out=$("$E" task log demo ABC-101) || fail "task log exited non-zero: $out"
  [ "$(printf '%s\n' "$out" | sed -n 3p)" = "    flags: $moved" ] ||
    fail "the log does not show the parent that was not moved under the start's row: $out"
}

# A team whose cards wait in Dev Queue, its first started status, before In
# Dev, listed out of their order.
DEV_STATUSES='[{"id":"d-dev","name":"In Dev","type":"started","position":3},
  {"id":"d-queue","name":"Dev Queue","type":"started","position":2},
  {"id":"d-todo","name":"Todo","type":"unstarted","position":1},
  {"id":"d-done","name":"Done","type":"completed","position":4}]'

# With started mapped to In Dev, task start moves the card there, by its
# name, and not to its team's first started status, Dev Queue. With started
# mapped to leave, it says the card stays where it is, which is no note. A
# name the team no longer has is a note, kept in the start row's flags, and
# the task is still made and its tab opened.
case_task_start_moves_the_card_by_its_teams_map() {
  task_demo api
  claude_state "{\"projects\":{\"$HOME/Dev/api\":{\"hasTrustDialogAccepted\":true}}}"
  team_map ABC started 'In Dev'
  linear_answers "$(card_answer ABC-1 X feat)" "$(move_answer ABC-1 Todo "$DEV_STATUSES")" "$(moved_answer 'In Dev' "$DEV_STATUSES")" \
    "$(card_answer ABC-2 Y feat)" "$(move_answer ABC-2 Todo "$DEV_STATUSES")" \
    "$(card_answer ABC-3 Z feat)" "$(move_answer ABC-3 Todo)"
  out=$("$E" task start demo ABC-1) || fail "task start exited non-zero: $out"
  case $(changes_sent) in
    *'"id":"id-ABC-1"'*'"stateId":"d-dev"'*) ;;
    *) fail "did not move the card to In Dev: $(changes_sent)" ;;
  esac
  case $out in *"card      ABC-1 moved to In Dev in Linear (it was Todo)"$'\n'*) ;; *) fail "did not say the card moved to In Dev: $out" ;; esac
  team_map ABC started leave
  out=$("$E" task start demo ABC-2) || fail "task start exited non-zero with started on leave: $out"
  case $out in
    *"card      ABC-2 stays where it is: team ABC's map leaves it there at started"$'\n'*) ;;
    *) fail "did not say the card stays where it is at leave: $out" ;;
  esac
  case $out in *"note "*) fail "task start printed a note for a card its team's map leaves: $out" ;; esac
  [ "$(changes_sent | grep -c '')" = 1 ] || fail "asked Linear to change the card on leave: $(changes_sent)"
  [ "$(store_q "select count(*) from handoffs where card = 'ABC-2' and step = 'start' and flags is null")" = 1 ] ||
    fail "kept flags for a card its team's map leaves: $(store_q "select flags from handoffs where card = 'ABC-2'")"
  team_map ABC started 'In Dev'
  local moved='ABC-3 was not moved in Linear: team ABC has no status named In Dev, which its map names for started'
  out=$("$E" task start demo ABC-3) || fail "task start exited non-zero for a name the team lacks: $out"
  case $out in *"note      $moved"$'\n'*) ;; *) fail "did not say which name the team lacks: $out" ;; esac
  [ -d "$T/abc-3-z/api" ] || fail "no worktree for the card that was not moved"
  [ "$(changes_sent | grep -c '')" = 1 ] || fail "asked Linear to change the card for a name its team lacks: $(changes_sent)"
  out=$("$E" task log demo ABC-3) || fail "task log exited non-zero: $out"
  [ "$(printf '%s\n' "$out" | sed -n 3p)" = "    flags: $moved" ] ||
    fail "the log does not show the name the team lacks under the start's row: $out"
}

# --- tasks: a card started with its type and title given --------------------

# With no key saved, the type and title given name the branch as Linear's
# would, and Linear is asked nothing. The card is not moved, which the note
# says as it does for any card that cannot be moved, and the task stays open.
case_task_start_names_the_branch_from_the_given_type_and_title() {
  task_demo api
  unset LINEAR_API_KEY
  out=$("$E" task start demo ABC-122 --type fix --title "The project's \`task start\` takes a Card, at last!" 2>&1) ||
    fail "task start exited non-zero: $out"
  local task=abc-122-projects-task-start-takes
  [ "$(branch_of "$T/$task/api" 2>&1)" = "fix/$task" ] || fail "the worktree is not on fix/$task: $(ls "$T" 2>&1)"
  [ "$(last_call)" = "$(start_tab "$task" "$T/$task/api" 'ocnus task build demo ABC-122')" ] || fail "did not open the tab: $(last_call)"
  [ "$(curl_count)" = 0 ] || fail "asked Linear with no key: $(curl_calls)"
  case $out in
    *"note      the branch is named from the type and title given, since no Linear key is saved"*) ;;
    *) fail "did not say why the given ones name the branch: $out" ;;
  esac
  case $out in
    *"note      ABC-122 was not moved in Linear: no Linear key is saved"*) ;;
    *) fail "did not say the card was not moved, and why: $out" ;;
  esac
  case $out in *"Opened task '$task' on branch fix/$task"*) ;; *) fail "did not say the task was opened: $out" ;; esac
}

# The title is given as sdlc-breakdown gives it: between single quotes, with
# each ' in it written as '\''. Pasted into a shell, that runs as it is, and
# nothing in the title is run or expanded.
case_task_start_takes_a_title_quoted_for_the_shell() {
  task_demo api
  unset LINEAR_API_KEY
  # Should the backticks run, this is what they would start.
  printf '#!/usr/bin/env bash\n: > "%s"\n' "$TMP/title-ran" | stand_in "$TMP/bin/task"
  cat > "$TMP/start.sh" <<'EOF'
"$E" task start demo ABC-1 --type feat --title 'Ada'\''s `task start` $HOME'
EOF
  out=$(E=$E bash -c "$(cat "$TMP/start.sh")" 2>&1) || fail "the command did not run as pasted: $out"
  local task=abc-1-adas-task-start-home
  [ "$(branch_of "$T/$task/api" 2>&1)" = "feat/$task" ] || fail "the worktree is not on feat/$task: $(ls "$T" 2>&1)"
  [ ! -e "$TMP/title-ran" ] || fail "ran the backticks in the title"
}

# Targets work as they do without the type and title, wherever the two flags
# are among them.
case_task_start_takes_targets_with_the_given_type_and_title() {
  task_demo api web db
  unset LINEAR_API_KEY
  "$E" task start demo ABC-1 --type feat --title X web >/dev/null 2>&1 || fail "exited non-zero with the flags before a target"
  [ "$(ls "$T/abc-1-x" 2>&1)" = web ] || fail "the flags before a target: $(ls "$T/abc-1-x" 2>&1)"
  "$E" task start demo ABC-2 api --type feat db --title Y >/dev/null 2>&1 || fail "exited non-zero with the flags between targets"
  [ -d "$T/abc-2-y/api" ] && [ -d "$T/abc-2-y/db" ] && [ ! -e "$T/abc-2-y/web" ] ||
    fail "the flags between targets: $(ls "$T/abc-2-y" 2>&1)"
  "$E" task start demo ABC-3 web --type feat --title Z >/dev/null 2>&1 || fail "exited non-zero with the flags after a target"
  [ "$(ls "$T/abc-3-z" 2>&1)" = web ] || fail "the flags after a target: $(ls "$T/abc-3-z" 2>&1)"
  [ "$(branch_of "$T/abc-2-y/db" 2>&1)" = feat/abc-2-y ] || fail "a worktree is not on the branch the flags name"
}

# With a key Linear accepts, Linear's type and title name the branch, and a
# note says which given one differs. Linear's title is made plain in it, as
# task ls makes it.
case_task_start_prefers_linears_type_and_title() {
  task_demo api
  local esc=$'\033'
  linear_answers "$(card_answer ABC-1 X feat)" "$(move_answer ABC-1 'In Progress')" \
    "$(card_answer ABC-2 'Z\u001b[2J' feat)" "$(move_answer ABC-2 'In Progress')"
  out=$("$E" task start demo ABC-1 --type fix --title Y 2>&1) || fail "task start exited non-zero: $out"
  [ "$(branch_of "$T/abc-1-x/api" 2>&1)" = feat/abc-1-x ] || fail "the branch is not Linear's feat/abc-1-x: $(ls "$T" 2>&1)"
  case $out in
    *"note      the type given is fix, but ABC-1's in Linear is feat: the branch is named from Linear's"*) ;;
    *) fail "did not say the type differs: $out" ;;
  esac
  case $out in
    *"note      the title given is not ABC-1's in Linear, which is 'X': the branch is named from Linear's"*) ;;
    *) fail "did not say the title differs: $out" ;;
  esac
  out=$("$E" task start demo ABC-2 --type feat --title Z 2>&1) || fail "task start exited non-zero: $out"
  case $out in *"$esc"*) fail "printed Linear's title with its escape sequence: $out" ;; esac
  case $out in
    *"which is 'Z [2J'"*) ;;
    *) fail "did not name Linear's title, made plain: $out" ;;
  esac
  case $out in *"type given"*) fail "said a type differs that does not: $out" ;; esac
}

case_task_start_says_nothing_when_the_given_ones_match() {
  task_demo api
  out=$("$E" task start demo ABC-1 --type feat --title X 2>&1) || fail "task start exited non-zero: $out"
  [ "$(branch_of "$T/abc-1-x/api" 2>&1)" = feat/abc-1-x ] || fail "no task on feat/abc-1-x: $(ls "$T" 2>&1)"
  [ "$(curl_count)" -ge 1 ] || fail "did not ask Linear"
  case $out in *"given"*) fail "gave a note when the given ones match Linear's: $out" ;; esac
}

# With a key Linear accepts, Linear's own checks still stop it: a card it does
# not have, and a card with no type, whatever type and title are given.
case_task_start_keeps_linears_checks_with_the_given_ones() {
  task_demo api
  linear_answers "$NO_CARD"
  start_refused 'Linear has no card ABC-1' ABC-1 --type feat --title X
  linear_answers "$(card_answer ABC-1 X)"
  start_refused 'has no type' ABC-1 --type feat --title X
}

# A saved key that fails is no reason to stop when the type and title are
# given: they name the branch, with a note on why Linear was not used, and the
# key is never shown.
case_task_start_goes_on_when_linear_cannot_be_asked() {
  task_demo api
  local n=0 why
  while IFS= read -r why; do
    n=$((n + 1))
    case $n in
      1) linear_answers '{"errors":[{"message":"Authentication required, not authenticated","extensions":{"type":"authentication error"}}]}'
         linear_status 401 ;;
      2) rm "$TMP/linear/status"; echo 6 > "$TMP/linear/exit" ;;
      3) rm "$TMP/linear/exit"; export LINEAR_API_KEY='two words' ;;
      4) export LINEAR_API_KEY=$KEY; hide_cmd curl ;;
    esac
    out=$("$E" task start demo "ABC-$n" --type fix --title Y 2>&1 </dev/null) || fail "exited non-zero when $why: $out"
    [ "$(branch_of "$T/abc-$n-y/api" 2>&1)" = "fix/abc-$n-y" ] || fail "no task on fix/abc-$n-y when $why: $(ls "$T" 2>&1)"
    case $out in
      *"note      the branch is named from the type and title given, since Linear could not be asked: $why"*) ;;
      *) fail "did not say why Linear was not used when $why: $out" ;;
    esac
    case $out in *"$KEY"* | *"two words"*) fail "printed the key when $why: $out" ;; esac
    case $out in *"run this again"*) fail "said to run task start again when $why: $out" ;; esac
  done <<'EOF'
Linear rejected the key
could not reach Linear (curl: (6) Could not resolve host: api.linear.app)
LINEAR_API_KEY does not hold a Linear API key
curl is not installed
EOF
}

# A type Linear's would be refused for, only one of the two, a flag with no
# value or one task start does not know stops it before Herdr or Linear is
# asked anything.
case_task_start_refuses_bad_given_ones() {
  task_demo api
  : > "$TMP/herdr-calls.log"
  start_refused "'docs' is not a branch type" ABC-1 --type docs --title X
  start_refused 'give --type and --title together' ABC-1 --type feat
  start_refused 'give --type and --title together' ABC-1 --title X
  start_refused '--type needs a value' ABC-1 --type
  start_refused '--title needs a value' ABC-1 --type feat --title
  start_refused "unknown option for task start: --colour" ABC-1 --colour red
  start_refused '--type is given twice' ABC-1 --type feat --type fix --title X
  start_refused '[--type <type> --title <title>]' ABC-1 --colour red
  [ "$(curl_count)" = 0 ] || fail "asked Linear: $(curl_calls)"
  [ ! -s "$TMP/herdr-calls.log" ] || fail "asked Herdr: $(cat "$TMP/herdr-calls.log")"
}

# --- tasks: a card held for the cards that block it -------------------------

# Fail if task start made anything for ABC-122's task or moved a card: no
# tasks folder, branch, worktree, tab or start row, and Linear asked once,
# for the card, and asked to change nothing.
made_nothing() {
  [ ! -e "$T" ] || fail "made a tasks folder: $(ls -R "$T" 2>&1)"
  [ -z "$(git -C "$API" branch --list 'feat/*')" ] || fail "made a branch: $(git -C "$API" branch --list)"
  [ "$(git -C "$API" worktree list | grep -c '')" = 1 ] || fail "made a worktree: $(git -C "$API" worktree list)"
  ! grep -q '^do tab\.new ' "$TMP/herdr-calls.log" 2>/dev/null || fail "asked Herdr for a tab: $(cat "$TMP/herdr-calls.log")"
  [ "$(hc_runs)" = 0 ] || fail "started a terminal in herdr-core: $(hc_calls)"
  [ "$(curl_count)" = 1 ] || fail "asked Linear $(curl_count) times, not once for the card: $(curl_calls)"
  [ -z "$(changes_sent)" ] || fail "asked Linear to change a card: $(changes_sent)"
  ! grep -q '  start ' <<< "$("$E" task log demo "$1" 2>/dev/null)" || fail "recorded a start: $("$E" task log demo "$1" 2>&1)"
}

# A card that a card not done yet blocks is held: task start makes nothing,
# exits non-zero, names each blocker that is not done, with its status, and
# says the card stays in its status. A blocker that is done, and a card that
# is only related, hold nothing and are not named.
case_task_start_holds_a_card_a_card_blocks() {
  task_demo api
  linear_answers "$(blocked_card_answer ABC-122 'Insert task here' feat Todo \
    '{"ABC-121":"In Progress","ABC-120":"Done","ABC-119":"Backlog"}')"
  out=$("$E" task start demo ABC-122 2>&1) && fail "task start exited zero for a held card: $out"
  case $out in
    *"ABC-122 is held: a card that blocks it is not done yet, so no task was made for it."*) ;;
    *) fail "did not say the card is held: $out" ;;
  esac
  case $out in
    *"  blocker   ABC-121, in In Progress, blocks ABC-122"$'\n'"  blocker   ABC-119, in Backlog, blocks ABC-122"$'\n'*) ;;
    *) fail "did not name each blocker that is not done, with its status: $out" ;;
  esac
  case $out in *"ABC-122 stays in Todo."*) ;; *) fail "did not say the card stays in Todo: $out" ;; esac
  case $out in *ABC-120* | *ABC-999*) fail "named a card that holds nothing: $out" ;; esac
  case $out in *"Making task"* | *"Opened task"*) fail "spoke of making the task: $out" ;; esac
  made_nothing ABC-122
}

# A card whose parent, the card it was sliced from, is blocked by a card not
# done yet is held too, even when its own blockers are done.
case_task_start_holds_a_card_whose_parent_is_blocked() {
  task_demo api
  linear_answers "$(blocked_card_answer ABC-122 'Insert task here' feat Todo '{"ABC-121":"Done"}' \
    ABC-100 '{"ABC-90":"In Review","ABC-91":"Done"}')"
  out=$("$E" task start demo ABC-122 2>&1) && fail "task start exited zero for a card whose parent is blocked: $out"
  case $out in
    *"ABC-122 is held"*"  blocker   ABC-90, in In Review, blocks ABC-100, the card ABC-122 was sliced from"$'\n'*"ABC-122 stays in Todo."*) ;;
    *) fail "did not name the parent's open blocker: $out" ;;
  esac
  case $out in *ABC-121* | *ABC-91*) fail "named a blocker that is done: $out" ;; esac
  made_nothing ABC-122
}

# A blocker that is archived is judged by its status, as one that is not:
# ABC-121, canceled and archived, holds ABC-122, and so does ABC-90,
# canceled and archived, which blocks ABC-100, the card it was sliced from.
# ABC-120, done and archived, holds nothing. Linear leaves an archived card's
# relations out of a list that does not ask for archived ones
# (linear_hides_archived), and the chain starts every card through `task
# start`, which alone reads a slice's own blockers. The question costs no
# more than Linear lets one cost. Before this change it read none of them,
# and started ABC-122.
case_task_start_holds_a_card_whose_canceled_blocker_is_archived() {
  local cost
  task_demo api
  linear_answers "$(archived_in "$(blocked_card_answer ABC-122 'Insert task here' feat Todo \
      '{"ABC-121":"Canceled","ABC-120":"Done"}' ABC-100 '{"ABC-90":"Canceled"}')" ABC-121 ABC-120 ABC-90)" \
    "$(move_answer ABC-122 Todo)" "$(moved_answer 'In Progress')"
  linear_hides_archived
  out=$("$E" task start demo ABC-122 2>&1) && fail "task start exited zero for a card a canceled, archived card holds: $out"
  case $out in
    *"ABC-122 is held"*"  blocker   ABC-121, in Canceled, blocks ABC-122"$'\n'*"  blocker   ABC-90, in Canceled, blocks ABC-100, the card ABC-122 was sliced from"$'\n'*"ABC-122 stays in Todo."*) ;;
    *) fail "did not hold ABC-122, naming each canceled, archived blocker: $out" ;;
  esac
  case $out in *ABC-120*) fail "named a blocker that is done: $out" ;; esac
  made_nothing ABC-122
  cost=$(sent_body 1 | question_cost) || fail "could not count what the question for the card costs: $(sent_body 1)"
  [ "${cost:-10001}" -le 10000 ] || fail "the question for the card costs $cost points, more than the 10,000 Linear lets one cost"
}

# A blocker in Linear's trash has been deleted, and blocks nothing, though a
# list that asks for archived cards gives it back: ABC-121, deleted while in
# Todo, and ABC-90, deleted while In Progress, which blocked ABC-100, the card
# ABC-122 was sliced from, hold nothing, so ABC-122 starts, and neither is
# named. Before this change both held it.
case_task_start_leaves_out_a_blocker_in_linears_trash() {
  task_demo api
  linear_answers "$(trashed_in "$(blocked_card_answer ABC-122 'Insert task here' feat Todo '{"ABC-121":"Todo"}' \
      ABC-100 '{"ABC-90":"In Progress"}')" ABC-121 ABC-90)" "$(move_answer ABC-122 Todo)" "$(moved_answer 'In Progress')"
  linear_hides_archived
  out=$("$E" task start demo ABC-122 2>&1) || fail "task start exited non-zero for a card only deleted cards block: $out"
  [ "$(branch_of "$T/abc-122-insert-task-here/api" 2>&1)" = feat/abc-122-insert-task-here ] ||
    fail "no task on feat/abc-122-insert-task-here: $(ls "$T" 2>&1)"
  case $out in *held* | *blocker* | *ABC-121* | *ABC-90*) fail "spoke of a deleted blocker: $out" ;; esac
}

# A card whose blockers, and whose parent's, are all done starts as before,
# with no note about them, and moves to In Progress. After it, a second
# card's answers.
case_task_start_starts_a_card_whose_blockers_are_done() {
  task_demo api
  linear_answers "$(blocked_card_answer ABC-122 'Insert task here' feat Todo '{"ABC-121":"Done"}' \
    ABC-100 '{"ABC-90":"Done"}')" "$(move_answer ABC-122 Todo)" "$(moved_answer 'In Progress')" \
    "$(blocked_card_answer ABC-123 Y feat Todo '{"ABC-121":"Done"}' '' '' cut)" "$(move_answer ABC-123 Todo)" \
    "$(moved_answer 'In Progress')"
  out=$("$E" task start demo ABC-122 2>&1) || fail "task start exited non-zero: $out"
  [ "$(branch_of "$T/abc-122-insert-task-here/api" 2>&1)" = feat/abc-122-insert-task-here ] ||
    fail "no task on feat/abc-122-insert-task-here: $(ls "$T" 2>&1)"
  [ "$(last_call)" = "$(start_tab abc-122-insert-task-here "$T/abc-122-insert-task-here/api" 'ocnus task build demo ABC-122')" ] ||
    fail "did not open the tab: $(last_call)"
  case $out in *held* | *blocker* | *"not checked"*) fail "spoke of blockers: $out" ;; esac
  case $(changes_sent) in *'"stateId":"s-progress"'*) ;; *) fail "did not move the card to In Progress: $(changes_sent)" ;; esac
  # A card with more relations than were read starts too, saying its
  # blockers may not all have been checked.
  out=$("$E" task start demo ABC-123 2>&1) || fail "task start exited non-zero for a card with more relations: $out"
  [ -d "$T/abc-123-y/api" ] || fail "no worktree for a card with more relations: $(ls "$T" 2>&1)"
  case $out in
    *"note      ABC-123 or the card it was sliced from has more relations in Linear than ocnus reads, so a card that blocks it may not have been checked"*) ;;
    *) fail "did not say its blockers may not all have been checked: $out" ;;
  esac
}

# When Linear is not asked, the card starts from the type and title given,
# with a note that its blockers were not checked, kept in the start's row.
case_task_start_says_the_blockers_were_not_checked() {
  task_demo api
  unset LINEAR_API_KEY
  local note="ABC-1's blockers were not checked, since Linear was not asked: it starts whether or not a card that blocks it is done"
  out=$("$E" task start demo ABC-1 --type feat --title X 2>&1) || fail "task start exited non-zero with no key: $out"
  [ -d "$T/abc-1-x/api" ] || fail "no worktree with no key: $(ls "$T" 2>&1)"
  case $out in *"note      $note"$'\n'*) ;; *) fail "did not say the blockers were not checked with no key: $out" ;; esac
  case $("$E" task log demo ABC-1 2>&1) in *"$note"*) ;; *) fail "the log does not keep the note: $("$E" task log demo ABC-1 2>&1)" ;; esac
  # The same when a key is saved but Linear cannot be reached.
  export LINEAR_API_KEY=$KEY
  echo 6 > "$TMP/linear/exit"
  out=$("$E" task start demo ABC-2 --type feat --title Y 2>&1) || fail "task start exited non-zero with Linear out of reach: $out"
  [ -d "$T/abc-2-y/api" ] || fail "no worktree with Linear out of reach: $(ls "$T" 2>&1)"
  case $out in
    *"note      ABC-2's blockers were not checked, since Linear was not asked"*) ;;
    *) fail "did not say the blockers were not checked with Linear out of reach: $out" ;;
  esac
}

# A card of a team with a map that blocks another is done once its merge is
# recorded, wherever the map has put it: with ABC mapping merged to Ready to
# Deploy, task start holds ABC-122 while ABC-121, in Ready to Deploy, has no
# merge recorded, and holds it no more once it has. A merge recorded of a
# card of a team with no map frees nothing on its own: XYZ-7, in In Review,
# holds ABC-122 whatever the store holds of it.
case_task_start_holds_a_card_until_its_mapped_blockers_merge_is_recorded() {
  task_demo api
  team_map ABC merged 'Ready to Deploy'
  local both='{"ABC-121":"Ready to Deploy","XYZ-7":"In Review"}'
  linear_answers "$(blocked_card_answer ABC-122 'Insert task here' feat Todo "$both")" \
    "$(blocked_card_answer ABC-122 'Insert task here' feat Todo "$both")" \
    "$(blocked_card_answer ABC-122 'Insert task here' feat Todo '{"ABC-121":"Ready to Deploy"}')" \
    "$(move_answer ABC-122 Todo)" "$(moved_answer 'In Progress')"
  out=$("$E" task start demo ABC-122 2>&1) && fail "task start exited zero with no merge recorded: $out"
  case $out in
    *"  blocker   ABC-121, in Ready to Deploy, blocks ABC-122"$'\n'"  blocker   XYZ-7, in In Review, blocks ABC-122"$'\n'*) ;;
    *) fail "did not hold ABC-122 for both of its blockers: $out" ;;
  esac
  made_nothing ABC-122
  merged_in_store ABC-121
  merged_in_store XYZ-7
  : > "$TMP/curl-calls.log"
  out=$("$E" task start demo ABC-122 2>&1) && fail "task start exited zero while XYZ-7 holds the card: $out"
  case $out in *"  blocker   XYZ-7, in In Review, blocks ABC-122"*) ;; *) fail "did not hold ABC-122 for XYZ-7: $out" ;; esac
  case $out in *"ABC-121, in"*) fail "held ABC-122 for ABC-121, whose merge is recorded: $out" ;; esac
  made_nothing ABC-122
  out=$("$E" task start demo ABC-122 2>&1) || fail "task start exited non-zero once ABC-121's merge is recorded: $out"
  [ "$(branch_of "$T/abc-122-insert-task-here/api" 2>&1)" = feat/abc-122-insert-task-here ] ||
    fail "no task on feat/abc-122-insert-task-here: $(ls "$T" 2>&1)"
  case $out in *held* | *blocker*) fail "spoke of blockers: $out" ;; esac
}
