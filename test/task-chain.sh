# Tests for the chain: ocnus's watch starting the cards a merge frees, and
# the catch-up, `task ready`, that starts the cards that are ready, which the
# watch runs each half hour. Sourced by test/run.sh.

# What the task areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/task.sh"
# What the Linear areas share, for what a question to Linear costs.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/linear.sh"

# --- tasks: ocnus's watch starts the cards a merge frees --------------------

# ABC-1's task on api, in the space demo, whose team is ABC, with its pull
# request merged on GitHub and its tab closed. The watch's catch-up has just
# run, so a pass asks Linear only what recording the merge asks: the move of
# ABC-1 to Done, which Linear answers, then the answers given, the first to
# the chain's question about the cards ABC-1 blocks. Herdr has been asked
# nothing since ABC-1's own start (herdr_afresh).
chain_demo() {
  merges_demo api
  space_team_made demo ABC
  chain_answers "$@"
  herdr_afresh
}
# Forget what Herdr was asked: ABC-1's own start, in merges_demo or
# watch_demo, showed its space, as a start the human runs does, so that what
# Herdr is asked from then on is the chain's (chain_started).
herdr_afresh() { : > "$TMP/herdr-calls.log"; }
# What a pass finds: ABC-1's pull request merged, a catch-up that has just
# run, and Linear's answers, as chain_demo gives them.
chain_answers() {
  ready_ran 0
  gh_answers api "$(pr_answer MERGED "$API_PR" 600)"
  linear_answers "$(move_answer ABC-1 'In Review')" "$(moved_answer Done)" "$@"
}
# Forget what the last pass recorded and asked, as merges_reset does, for
# another pass in the same case, with the answers given.
chain_again() {
  merges_reset
  chain_answers "$@"
}
# What Linear answers a `task start` of the card $1, titled $2, of the type
# feat, in Todo: the card, blocked by the cards $3, given with their statuses
# as blocked_card_answer takes them, with $4 the card it was sliced from,
# blocked by the cards $5; then the question and the answer of its move to In
# Progress. They are added to STARTS, an answer each.
STARTS=()
start_answers() {
  STARTS+=("$(blocked_card_answer "$1" "$2" feat Todo "${3:-}" "${4:-}" "${5:-}")"
    "$(move_answer "$1" Todo)" "$(moved_answer 'In Progress')")
}
# The flags of ABC-1's merge, which `task log` shows under it.
merged_flags() { store_q "select coalesce(flags, '') from handoffs where card = 'ABC-1' and next = 'merged'"; }
# Every row of the card $1, a line each, oldest first.
rows_of() { store_q "select step || ' ' || status || ' ' || coalesce(next, '') from handoffs where card = '$1' order by id"; }
# Fail if Linear was asked to remove or change a relation between two cards:
# nothing does, whatever the chain finds. $1 says what the case is.
no_relation_changed() {
  [ -z "$(relations_changed)" ] || fail "$1: asked Linear to remove or change a relation: $(relations_changed)"
}
# Fail unless the card $1 was started: its task, $2, has a worktree of the
# repo $5, api when left out, on its branch, in the space $4, demo when left
# out, a tab that runs its build step, and a start row. The chain's start
# opened the tab behind what Herdr shows, as `task start --no-focus` opens
# it: in the Herdr space $6, the one Herdr made, spnew, when left out, with
# focus false, and no space was selected or made with focus. A start the
# human ran, $6 shown, opened it as Herdr shows it. No relation in Linear was
# removed or changed. $3 says what the case is.
#   chain_started <card> <task> <what> [<space>] [<repo>] [<Herdr space> | shown]
chain_started() {
  local card=$1 task=$2 what=$3 space=${4:-demo} repo=${5:-api} herdr=${6:-spnew} folder behind
  folder=$P/$space/tasks/$task/$repo
  [ "$(branch_of "$folder" 2>&1)" = "feat/$task" ] ||
    fail "$what: $card has no task on feat/$task in '$space': $(ls "$P/$space/tasks" 2>&1) ${MERGES_OUT:-}"
  behind=$herdr
  [ "$herdr" != shown ] || behind=''
  grep -qxF "$(start_tab "$task" "$folder" "ocnus task build $space $card" "$behind")" "$TMP/herdr-calls.log" 2>/dev/null ||
    fail "$what: no tab was opened for $card${behind:+ behind what Herdr shows, in $behind}: $(grep '^do ' "$TMP/herdr-calls.log" 2>&1)"
  if [ "$herdr" != shown ]; then
    ! grep -q '^do space\.select' "$TMP/herdr-calls.log" 2>/dev/null ||
      fail "$what: selected a space: $(grep '^do space' "$TMP/herdr-calls.log")"
    [ -z "$(grep '^do space\.new' "$TMP/herdr-calls.log" 2>/dev/null | grep -v '"focus":false}$')" ] ||
      fail "$what: made a space with focus: $(grep '^do space' "$TMP/herdr-calls.log")"
  fi
  [ "$(start_rows "$card")" = 1 ] || fail "$what: $card has $(start_rows "$card") start rows, not one"
  no_relation_changed "$what"
}
# Fail if anything was started for the card $1: a task folder in any space, a
# branch, a tab, a terminal in herdr-core, a start row or a change in Linear;
# or if a relation in Linear was removed or changed. $2 says what the case is.
chain_left() {
  local card=$1 what=$2 low
  low=$(printf '%s' "$card" | tr '[:upper:]' '[:lower:]')
  [ -z "$(find "$P"/*/tasks -maxdepth 1 -name "$low-*" 2>/dev/null)" ] ||
    fail "$what: made a task for $card: $(ls "$P"/*/tasks 2>&1)"
  [ -z "$(git -C "$API" branch --list "*/$low-*")" ] || fail "$what: made a branch for $card: $(git -C "$API" branch --list)"
  ! grep -qi "\"$low-" <<<"$(grep "^do tab\.new " "$TMP/herdr-calls.log" 2>/dev/null)" || fail "$what: opened a tab for $card"
  ! grep -qi "task build [a-z]* $card\"" "$TMP/hc-runs.jsonl" 2>/dev/null || fail "$what: started $card in herdr-core"
  [ "$(start_rows "$card")" = 0 ] || fail "$what: recorded a start for $card"
  case $(changes_sent) in *"id-$card\""*) fail "$what: asked Linear to change $card: $(changes_sent)" ;; esac
  no_relation_changed "$what"
}
# Fail unless the flags of ABC-1's merge, and what the watch said, hold $1.
flag_says() {
  case $(merged_flags) in *"$1"*) ;; *) fail "the merge's flags do not say '$1': $(merged_flags)" ;; esac
  case $MERGES_OUT in *"$1"*) ;; *) fail "the watch did not say '$1': $MERGES_OUT" ;; esac
}
# Fail if the flags of ABC-1's merge name the card $1.
flag_leaves_out() {
  case $(merged_flags) in *"$1"*) fail "the merge's flags name $1: $(merged_flags)" ;; esac
}
# One pass of the watch, which records ABC-1's merge, and removes or changes no
# relation in Linear. $1 says what the case is.
chain_pass() {
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "$1: exited $MERGES_CODE: $MERGES_OUT"
  merge_recorded_once "$1"
  [ ! -e "$T/abc-1-x" ] || fail "$1: the merged card's task folder is still there: $(ls -A "$T/abc-1-x" 2>&1)"
  no_relation_changed "$1"
}

# Once ABC-1's merge is recorded and its task finished, the watch asks Linear
# once for the cards ABC-1 was blocking, and starts each one that is ready:
# in Todo, in a team of a space, with a Specification and a Plan, and with
# every card that blocks it, or the card it was sliced from, done. ABC-5, a
# slice of another parent, gets a task, a tab and a start row, and its
# worktree is cut from origin's default branch as it is after the merge, with
# a commit pushed since this machine last fetched. ABC-30, which was sliced,
# starts through each of its slices that is not started, done or canceled,
# in the order they were made: ABC-32 starts, and `task start` holds ABC-33,
# which ABC-32 blocks, and names the card that holds it. A card ABC-1 is
# only related to is not started, though it is ready. The merge's flags name
# each card started, so `task log` shows them. Before this change nothing
# started them.
case_task_merges_starts_the_cards_the_merge_frees() {
  local card
  STARTS=()
  start_answers ABC-5 'Next slice' '{"ABC-1":"Done","ABC-3":"Done"}' ABC-200 '{"ABC-2":"Done"}'
  start_answers ABC-32 'Second part' '{"ABC-31":"Done"}' ABC-30 '{"ABC-1":"Done"}'
  STARTS+=("$(blocked_card_answer ABC-33 'Third part' feat Todo '{"ABC-32":"Todo"}' ABC-30 '{"ABC-1":"Done"}')")
  chain_demo "$(blocks_answer ABC-1 Done "[$(waiting_card ABC-5 Todo '{"ABC-1":"Done","ABC-3":"Done"}' shown ABC-200 '{"ABC-2":"Done"}'),
    $(waiting_card ABC-30 Todo '{"ABC-1":"Done"}' both '' '' \
      '[["ABC-33","Todo","both",3],["ABC-32","Todo","both",2],["ABC-31","Done","both",1]]')]")" "${STARTS[@]}"
  git clone -q "$API.origin.git" "$TMP/other"
  git -C "$TMP/other" -c user.name=t -c user.email=t@t commit -q --allow-empty -m 'after the merge'
  git -C "$TMP/other" push -q origin main
  [ "$(head_of "$API" origin/main)" != "$(head_of "$TMP/other")" ] || fail "the commit pushed after the merge is fetched already"
  chain_pass 'a merge that frees two cards'
  ! has_branch "$API" feat/abc-1-x || fail "the merged card's branch is still there"
  chain_started ABC-5 abc-5-next-slice 'a slice of another parent'
  [ "$(head_of "$T/abc-5-next-slice/api")" = "$(head_of "$TMP/other")" ] ||
    fail "ABC-5 was not cut from origin's default branch as it is after the merge: $(git -C "$T/abc-5-next-slice/api" log --oneline -n 2 2>&1)"
  chain_started ABC-32 abc-32-second-part 'an open slice of a sliced card'
  chain_left ABC-30 'a sliced card'
  chain_left ABC-31 'a slice that is done'
  chain_left ABC-33 'a slice its sibling still blocks'
  chain_left ABC-998 'a card that is only related'
  [ "$(curl_count)" = 10 ] ||
    fail "asked Linear $(curl_count) times, not 10: two for the move, one for the cards ABC-1 blocks, three for each start, one for the slice task start holds: $(curl_calls)"
  [ "$(curl_calls | grep -c 'relatedIssue')" = 1 ] || fail "did not ask once for the cards ABC-1 blocks: $(curl_calls)"
  flag_says 'ABC-5 was started'
  flag_says 'ABC-32 was started, a slice of ABC-30'
  flag_says 'ABC-33 was not started, a slice of ABC-30: ABC-32, in Todo, blocks ABC-33'
  [ "$(merged_flags)" = 'ABC-5 was started; ABC-32 was started, a slice of ABC-30; ABC-33 was not started, a slice of ABC-30: ABC-32, in Todo, blocks ABC-33' ] ||
    fail "the merge's flags are not the two starts and the slice held, in order: $(merged_flags)"
  for card in ABC-31 ABC-998 ABC-999; do flag_leaves_out "$card"; done
  case $("$E" task log demo ABC-1 2>&1) in
    *"flags: "*"ABC-5 was started"*) ;;
    *) fail "task log does not show what was started: $("$E" task log demo ABC-1 2>&1)" ;;
  esac
}

# A merge that frees a sliced card starts every open slice of it that no card
# holds, each in a task of its own, not only the first: ABC-1 blocked ABC-40,
# which was sliced into ABC-41, ABC-42 and ABC-43. ABC-41 and ABC-43 need no
# other slice, so both start, each with a task, a tab and a start row of its
# own. ABC-42 needs ABC-41, which blocks it, so `task start` holds it, and
# the merge's flags name it with that card; the chain starts it once ABC-41
# is done, as it starts any card. The slice held in the middle stops neither
# the slice before it nor the one after it. Before this change only ABC-41
# started.
case_task_merges_starts_every_open_slice_nothing_holds() {
  local done='{"ABC-1":"Done"}'
  STARTS=()
  start_answers ABC-41 'First part' '' ABC-40 "$done"
  STARTS+=("$(blocked_card_answer ABC-42 'Second part' feat Todo '{"ABC-41":"Todo"}' ABC-40 "$done")")
  start_answers ABC-43 'Third part' '' ABC-40 "$done"
  chain_demo "$(blocks_answer ABC-1 Done "[$(waiting_card ABC-40 Todo "$done" both '' '' \
      '[["ABC-43","Todo","both",3],["ABC-41","Todo","both",1],["ABC-42","Todo","both",2]]')]")" "${STARTS[@]}"
  chain_pass 'a merge that frees a sliced card'
  chain_started ABC-41 abc-41-first-part 'a slice that needs no other'
  chain_started ABC-43 abc-43-third-part 'a later slice that needs no other'
  [ "$(find "$T" -mindepth 1 -maxdepth 1 -name 'abc-4*' | sort | sed 's|.*/||' | tr '\n' ' ')" = 'abc-41-first-part abc-43-third-part ' ] ||
    fail "the two slices nothing holds do not have a task each: $(ls "$T")"
  chain_left ABC-42 'a slice its sibling still blocks'
  chain_left ABC-40 'a sliced card'
  flag_says 'ABC-42 was not started, a slice of ABC-40: ABC-41, in Todo, blocks ABC-42'
  [ "$(merged_flags)" = 'ABC-41 was started, a slice of ABC-40; ABC-42 was not started, a slice of ABC-40: ABC-41, in Todo, blocks ABC-42; ABC-43 was started, a slice of ABC-40' ] ||
    fail "the merge's flags do not name each slice, in the order they were made: $(merged_flags)"
  [ "$(curl_count)" = 10 ] ||
    fail "asked Linear $(curl_count) times, not 10: two for the move, one for the cards ABC-1 blocks, three for each start, one for the slice task start holds: $(curl_calls)"
}

# The watch starts no card that is not ready, and the merge's flags name each
# one, with why: a card in Backlog, which is not approved; a card with no
# Plan, with no Specification, or with neither, a heading inside a code block
# being the card's text and no section; a card whose team no space lists; and
# a card that a card not done yet still blocks, itself or the card it was
# sliced from, a canceled blocker among them. A card that is started, done or
# canceled already does not wait, so it is not named. Linear is asked nothing
# more than the one question, and a comment on each card another card still
# holds, which the cases after this one look at.
case_task_merges_names_each_card_it_does_not_start() {
  local card done='{"ABC-1":"Done"}'
  chain_demo "$(blocks_answer ABC-1 Done "[$(waiting_card ABC-5 Backlog "$done"),
    $(waiting_card ABC-6 Todo "$done" spec), $(waiting_card ABC-7 Todo "$done" plan),
    $(waiting_card ABC-8 Todo "$done" none), $(waiting_card ABC-9 Todo "$done" fenced),
    $(waiting_card XYZ-10 Todo "$done"),
    $(waiting_card ABC-11 Todo '{"ABC-1":"Done","ABC-2":"In Progress","ABC-3":"Todo"}'),
    $(waiting_card ABC-12 Todo "$done" both ABC-200 '{"ABC-4":"Canceled"}'),
    $(waiting_card ABC-13 Triage "$done"),
    $(waiting_card ABC-14 'In Progress' "$done"), $(waiting_card ABC-15 Done "$done"),
    $(waiting_card ABC-16 Canceled "$done")]")" "$(comment_answer ABC-11)" "$(comment_answer ABC-12)"
  chain_pass 'cards that are not ready'
  for card in ABC-5 ABC-6 ABC-7 ABC-8 ABC-9 XYZ-10 ABC-11 ABC-12 ABC-13 ABC-14 ABC-15 ABC-16 ABC-998; do
    chain_left "$card" "a card that is not ready, $card"
  done
  flag_says 'ABC-5 was not started: it is in Backlog, so it is not approved yet'
  flag_says 'ABC-6 was not started: it has no Plan'
  flag_says 'ABC-7 was not started: it has no Specification'
  flag_says 'ABC-8 was not started: it has no Specification and no Plan'
  flag_says 'ABC-9 was not started: it has no Specification and no Plan'
  flag_says 'XYZ-10 was not started: its team, XYZ, is in the teams of no space'
  flag_says 'ABC-11 was not started: ABC-2, in In Progress, still blocks it, and ABC-3, in Todo, still blocks it (a comment on it in Linear says so)'
  flag_says 'ABC-12 was not started: ABC-4, in Canceled, still blocks ABC-200, the card it was sliced from (a comment on it in Linear asks you what to do, and task log shows it waiting on you)'
  flag_says 'ABC-13 was not started: it is in Triage, so it is not approved yet'
  for card in ABC-14 ABC-15 ABC-16 ABC-998 ABC-999; do flag_leaves_out "$card"; done
  [ "$(curl_count)" = 5 ] || fail "asked Linear $(curl_count) times, not 5: once for the cards, and a comment on each of two: $(curl_calls)"
  [ "$(comments_sent | cut -f 1 | tr '\n' ' ')" = 'ABC-11 ABC-12 ' ] ||
    fail "did not comment on the two cards another card still holds alone: $(comments_sent)"
  case $("$E" task log demo ABC-1 2>&1) in
    *'ABC-5 was not started: it is in Backlog'*) ;;
    *) fail "task log does not show the cards that were not started: $("$E" task log demo ABC-1 2>&1)" ;;
  esac
}

# A card the merge frees in part, which a card not done yet still blocks,
# itself or the card it was sliced from, gets a comment from the watch in
# Linear: it names each card that still blocks it, and says the watch starts
# it once they are done. The merge's flags say a comment was left. Nothing
# is started and nothing is recorded for the card, since the watch starts it
# by itself, and no relation is removed. A comment Linear does not make is a
# note on the flags, with why, and the merge stays recorded. Before this
# change only the merge's flags named such a card.
case_task_merges_comments_on_a_card_still_blocked() {
  chain_demo "$(blocks_answer ABC-1 Done "[$(waiting_card ABC-11 Todo '{"ABC-1":"Done","ABC-2":"In Progress"}'),
    $(waiting_card ABC-12 Todo '{"ABC-1":"Done"}' both ABC-200 '{"ABC-3":"Todo"}')]")" \
    "$(comment_answer ABC-11)" "$(comment_answer ABC-12)"
  chain_pass 'cards another card still blocks'
  chain_left ABC-11 'a card another card still blocks'
  chain_left ABC-12 'a card another card still blocks through the card it was sliced from'
  [ "$(comments_sent)" = "ABC-11	ABC-1 has merged, but ocnus's watch did not start ABC-11: ABC-2, in In Progress, still blocks it. ocnus's watch starts ABC-11 once every card that blocks it is done.
ABC-12	ABC-1 has merged, but ocnus's watch did not start ABC-12: ABC-3, in Todo, still blocks ABC-200, the card it was sliced from. ocnus's watch starts ABC-12 once every card that blocks it, or the card it was sliced from, is done." ] ||
    fail "did not comment on each card, naming what still blocks it: $(comments_sent)"
  [ "$(curl_count)" = 5 ] ||
    fail "asked Linear $(curl_count) times, not 5: two for the move, one for the cards ABC-1 blocks, one for each comment: $(curl_calls)"
  [ "$(curl_calls | sed -n 4,5p | grep -c commentCreate)" = 2 ] || fail "the comments were not the last two questions: $(curl_calls)"
  flag_says 'ABC-11 was not started: ABC-2, in In Progress, still blocks it (a comment on it in Linear says so)'
  flag_says 'ABC-12 was not started: ABC-3, in Todo, still blocks ABC-200, the card it was sliced from (a comment on it in Linear says so)'
  [ "$(store_q "select count(*) from handoffs where card in ('ABC-11', 'ABC-12')")" = 0 ] ||
    fail "recorded something for a card the watch starts by itself: $(rows_of ABC-11) $(rows_of ABC-12)"

  # Linear does not make the comment: the key cannot write.
  chain_again "$(blocks_answer ABC-1 Done "[$(waiting_card ABC-11 Todo '{"ABC-1":"Done","ABC-2":"In Progress"}')]")" "$NO_WRITE"
  linear_status_at 4 400
  chain_pass 'a comment Linear does not make'
  flag_says 'ABC-11 was not started: ABC-2, in In Progress, still blocks it (the comment on it in Linear was not made: Linear answered with an error: Invalid scope: `write` required)'
  chain_left ABC-11 'a card whose comment was not made'
  [ "$(store_q "select count(*) from handoffs where card = 'ABC-11'")" = 0 ] || fail "recorded something for ABC-11: $(rows_of ABC-11)"
}

# A card the merge frees in part, which a canceled card blocks, can never
# start by itself, since a canceled card is never done. So the watch asks the
# human what to do about it. A comment on it in Linear names each canceled
# card, says the card cannot start while that relation stays, names each
# card not done yet that blocks it too, and says what to do: remove the
# relation in Linear, then start the card, through each of its open slices
# when it was sliced, or cancel it. No relation is removed. The same
# question is recorded as a hand-off of the card's, start needs-human, so
# that `task log` shows the card waiting on the human, its JSON gives the
# question as an agent state the Cards panel marks, and `task asks` lists
# it. The merge's flags say both. A later merge that frees it in part again
# comments again, and says when Linear does not make the comment, but does
# not record the question twice. Before this change only the merge's flags
# named such a card.
case_task_merges_asks_about_a_card_whose_blocker_was_canceled() {
  local q12 q13 q14 out card ask12
  q12='ABC-4, which blocks ABC-12, was canceled, so ABC-12 cannot start while that relation stays. What should happen to ABC-12?'
  q13='ABC-5, which blocks ABC-200, the card ABC-13 was sliced from, was canceled, so ABC-13 cannot start while that relation stays. What should happen to ABC-13?'
  q14='ABC-7, which blocks ABC-14, and ABC-8, which blocks ABC-14, were canceled, so ABC-14 cannot start while those relations stay. What should happen to ABC-14?'
  ask12='remove the relation in Linear, then start ABC-12 with: ocnus task start demo ABC-12 | cancel ABC-12 in Linear'
  chain_demo "$(blocks_answer ABC-1 Done "[$(waiting_card ABC-12 Todo '{"ABC-1":"Done","ABC-4":"Canceled"}'),
    $(waiting_card ABC-13 Todo '{"ABC-1":"Done"}' both ABC-200 '{"ABC-5":"Duplicate","ABC-6":"In Progress"}'),
    $(waiting_card ABC-14 Todo '{"ABC-1":"Done","ABC-7":"Canceled","ABC-8":"Canceled"}' both '' '' \
      '[["ABC-141","Done","both",1],["ABC-142","Todo","both",2],["ABC-143","Todo","both",3]]')]")" \
    "$(comment_answer ABC-12)" "$(comment_answer ABC-13)" "$(comment_answer ABC-14)"
  chain_pass 'cards a canceled card blocks'
  for card in ABC-12 ABC-13 ABC-14 ABC-142 ABC-143; do chain_left "$card" "a card a canceled card holds, $card"; done
  [ "$(comments_sent)" = "ABC-12	ABC-1 has merged, but ocnus's watch did not start ABC-12: ${q12% What should*} What should happen to ABC-12? Remove the relation in Linear, then start ABC-12 with: \`ocnus task start demo ABC-12\`. Or cancel ABC-12.
ABC-13	ABC-1 has merged, but ocnus's watch did not start ABC-13: ${q13% What should*} ABC-6, in In Progress, still blocks ABC-200, the card it was sliced from, too. What should happen to ABC-13? Remove the relation in Linear, then start ABC-13 with: \`ocnus task start demo ABC-13\`. Or cancel ABC-13.
ABC-14	ABC-1 has merged, but ocnus's watch did not start ABC-14: ${q14% What should*} What should happen to ABC-14? Remove those relations in Linear, then start its open slices, ABC-142 and ABC-143, with: \`ocnus task start demo ABC-142\` and \`ocnus task start demo ABC-143\`. Or cancel ABC-14." ] ||
    fail "did not ask the human about each card, naming what was canceled: $(comments_sent)"
  [ "$(curl_count)" = 6 ] ||
    fail "asked Linear $(curl_count) times, not 6: two for the move, one for the cards ABC-1 blocks, one for each comment: $(curl_calls)"
  flag_says 'ABC-12 was not started: ABC-4, in Canceled, still blocks it (a comment on it in Linear asks you what to do, and task log shows it waiting on you)'
  flag_says 'ABC-13 was not started: ABC-5, in Duplicate, still blocks ABC-200, the card it was sliced from, and ABC-6, in In Progress, still blocks ABC-200, the card it was sliced from (a comment on it in Linear asks you what to do, and task log shows it waiting on you)'
  flag_says 'ABC-14 was not started: ABC-7, in Canceled, still blocks it, and ABC-8, in Canceled, still blocks it (a comment on it in Linear asks you what to do, and task log shows it waiting on you)'
  # The question, recorded once for each card, as the comment asks it.
  for card in ABC-12 ABC-13 ABC-14; do
    [ "$(rows_of "$card")" = 'start needs-human ' ] || fail "did not record one question for $card: $(rows_of "$card")"
  done
  [ "$(store_q "select question || '|' || options || '|' || summary || '|' || coalesce(next, '')
      from handoffs where card = 'ABC-12'")" = "$q12|$ask12|ABC-1 has merged, but ocnus's watch did not start ABC-12: ABC-4, in Canceled, still blocks it. Recorded by ocnus's watch. A comment on ABC-12 in Linear asks the same.|" ] ||
    fail "the question recorded for ABC-12 is not the one the comment asks: $(store_q "select * from handoffs where card = 'ABC-12'")"
  [ "$(store_q "select question from handoffs where card = 'ABC-13'")" = "$q13" ] ||
    fail "the question recorded for ABC-13 is not the one the comment asks: $(store_q "select question from handoffs where card = 'ABC-13'")"
  [ "$(store_q "select question || '|' || options from handoffs where card = 'ABC-14'")" = \
    "$q14|remove those relations in Linear, then start its open slices, ABC-142 and ABC-143, with: ocnus task start demo ABC-142 and ocnus task start demo ABC-143 | cancel ABC-14 in Linear" ] ||
    fail "the question recorded for ABC-14 is not the one the comment asks: $(store_q "select question, options from handoffs where card = 'ABC-14'")"
  # task log shows the card waiting on the human, with the question.
  out=$("$E" task log demo 2>&1) || fail "task log exited non-zero: $out"
  grep -q '^ABC-12 ' <<<"$(grep -F "waiting on the human: $q12 for " <<<"$out")" ||
    fail "task log does not show ABC-12 waiting on the human, with the question: $out"
  out=$("$E" task log demo --json 2>&1) || fail "task log --json exited non-zero: $out"
  [ "$(printf '%s' "$out" | jq -c '.cards[] | select(.card == "ABC-12")
      | [.state, .step, .status, .agent.state, .agent.label, .agent.kind, .agent.tab, .agent.pulls]')" = \
    "$(jq -cn --arg q "waiting on the human: $q12" '["waiting on the human", "start", "needs-human", "asked", $q, null, null, []]')" ] ||
    fail "task log --json does not show ABC-12 waiting on the human, with the question as its agent's label: $out"
  out=$("$E" task log demo ABC-12 2>&1) || fail "task log for ABC-12 exited non-zero: $out"
  grep -Eq '^[0-9TZ:-]+  start +needs-human$' <<<"$out" || fail "the card's log does not show the question's row: $out"
  grep -qxF "    question: $q12" <<<"$out" || fail "the card's log does not give the question: $out"
  grep -qxF "    options: $ask12" <<<"$out" || fail "the card's log does not give the options: $out"
  grep -q '^    waiting on the human for ' <<<"$out" || fail "the card's log does not say it waits on the human: $out"
  grep -qF "    now: waiting on the human: $q12, for " <<<"$(tail -n 1 <<<"$out")" ||
    fail "the card's log does not end with the question: $out"
  out=$("$E" task asks demo --json 2>&1) || fail "task asks exited non-zero: $out"
  [ "$(printf '%s' "$out" | jq -c '.questions[] | select(.card == "ABC-12") | [.kind, .text, .options, .running]')" = \
    "$(jq -cn --arg q "$q12" '["choice", $q, ["remove the relation in Linear, then start ABC-12 with: ocnus task start demo ABC-12", "cancel ABC-12 in Linear"], true]')" ] ||
    fail "task asks does not list the question about ABC-12: $out"

  # A later merge frees ABC-12 in part again, and Linear does not make the
  # comment: the question waits already, so it is not recorded again.
  chain_again "$(blocks_answer ABC-1 Done "[$(waiting_card ABC-12 Todo '{"ABC-1":"Done","ABC-4":"Canceled"}')]")" "$NO_WRITE"
  linear_status_at 4 400
  chain_pass 'a later merge that frees it in part again'
  [ "$(comments_sent | cut -f 1)" = ABC-12 ] || fail "did not comment on ABC-12 again: $(comments_sent)"
  flag_says 'ABC-12 was not started: ABC-4, in Canceled, still blocks it (the comment on it in Linear was not made: Linear answered with an error: Invalid scope: `write` required, but task log shows it waiting on you)'
  [ "$(rows_of ABC-12)" = 'start needs-human ' ] || fail "recorded the question about ABC-12 again: $(rows_of ABC-12)"
  chain_left ABC-12 'a card a canceled card holds, at a later merge'
}

# The wait on the human that the watch's question begins ends once the card
# starts: here the human removes the relation in Linear, then starts the card
# with `task start`, as the question says, which records its start. `task
# log` shows the card started, with no agent state of the question's, `task
# asks` no longer lists it, and the card's log keeps the question before the
# start.
case_task_merges_question_waits_until_the_card_starts() {
  local out
  chain_demo "$(blocks_answer ABC-1 Done "[$(waiting_card ABC-12 Todo '{"ABC-1":"Done","ABC-4":"Canceled"}')]")" \
    "$(comment_answer ABC-12)"
  chain_pass 'a card a canceled card holds'
  [ "$(rows_of ABC-12)" = 'start needs-human ' ] || fail "the watch did not ask about ABC-12: $(rows_of ABC-12) $MERGES_OUT"
  STARTS=()
  start_answers ABC-12 'Held card' '{"ABC-1":"Done"}'
  ready_answers "${STARTS[@]}"
  out=$("$E" task start demo ABC-12 2>&1) || fail "task start exited non-zero once the relation was removed: $out"
  chain_started ABC-12 abc-12-held-card 'the card the human started' demo api shown
  [ "$(rows_of ABC-12)" = 'start needs-human '$'\n''start done refresh' ] || fail "the question and the start are not ABC-12's rows: $(rows_of ABC-12)"
  out=$("$E" task log demo 2>&1) || fail "task log exited non-zero: $out"
  grep -Eq '^ABC-12 +started +for ' <<<"$out" || fail "task log does not show ABC-12 started: $out"
  out=$("$E" task log demo --json 2>&1) || fail "task log --json exited non-zero: $out"
  [ "$(printf '%s' "$out" | jq -c '.cards[] | select(.card == "ABC-12") | [.state, .waiting, (.agent.state // "none") != "asked"]')" = \
    '["started",null,true]' ] || fail "task log --json still shows ABC-12 waiting on the human: $out"
  out=$("$E" task asks demo --json 2>&1) || fail "task asks exited non-zero: $out"
  [ "$(printf '%s' "$out" | jq -c '[.questions[] | select(.card == "ABC-12")]')" = '[]' ] ||
    fail "task asks still lists the question about ABC-12: $out"
  out=$("$E" task log demo ABC-12 2>&1) || fail "task log for ABC-12 exited non-zero: $out"
  case $out in
    *'  start      needs-human'*'question: '*'  start      done, then refresh'*) ;;
    *) fail "the card's log does not keep the question before the start: $out" ;;
  esac
}

# A merge that closes the card it was sliced from frees the cards that card
# blocks too: ABC-1 is the last open slice of ABC-100, which blocks ABC-50,
# so ABC-50 starts. While the card it was sliced from is still open, as
# ABC-100 is with another slice to go, it still blocks them, so they are
# neither started nor named.
case_task_merges_frees_what_the_card_it_closed_blocks() {
  STARTS=()
  start_answers ABC-50 'Later card' '{"ABC-100":"Done"}'
  chain_demo "$(blocks_answer ABC-1 Done '[]' ABC-100 Done "[$(waiting_card ABC-50 Todo '{"ABC-100":"Done"}')]")" \
    "${STARTS[@]}"
  chain_pass 'a merge that closes its parent'
  chain_started ABC-50 abc-50-later-card 'a card the closed parent blocked'
  flag_says 'ABC-50 was started'

  chain_again "$(blocks_answer ABC-1 Done '[]' ABC-100 'In Progress' "[$(waiting_card ABC-51 Todo '{"ABC-100":"In Progress"}')]")"
  chain_pass 'a merge that leaves its parent open'
  chain_left ABC-51 'a card the open parent still blocks'
  [ -z "$(merged_flags)" ] || fail "a parent that is still open put something on the merge's flags: $(merged_flags)"
}

# A start that stops is a card not started, with why, and stops nothing
# else: the merge stays recorded, and the next ready card still starts. Here
# ABC-5's branch is in the repo already, so `task start` refuses it. A card
# that `task start` holds, because it reads a blocker the watch did not, is
# named with the cards that hold it: ABC-32, a slice of ABC-30, which ABC-31
# still blocks.
case_task_merges_says_when_a_start_stops() {
  STARTS=("$(blocked_card_answer ABC-5 'Next slice' feat Todo '{"ABC-1":"Done"}')")
  STARTS+=("$(blocked_card_answer ABC-32 'Second part' feat Todo '{"ABC-31":"In Progress"}' ABC-30 '{"ABC-1":"Done"}')")
  start_answers ABC-6 'Another slice' '{"ABC-1":"Done"}'
  chain_demo "$(blocks_answer ABC-1 Done "[$(waiting_card ABC-5 Todo '{"ABC-1":"Done"}'),
    $(waiting_card ABC-30 Todo '{"ABC-1":"Done"}' both '' '' '[["ABC-31","In Progress","both",1],["ABC-32","Todo","both",2]]'),
    $(waiting_card ABC-6 Todo '{"ABC-1":"Done"}')]")" "${STARTS[@]}"
  git -C "$API" branch feat/abc-5-next-slice main
  chain_pass 'a start that stops'
  [ ! -e "$T/abc-5-next-slice" ] || fail "made a task for a card whose start stopped"
  [ "$(start_rows ABC-5)" = 0 ] || fail "recorded a start for a card whose start stopped"
  flag_says "ABC-5 was not started: task start stopped: branch 'feat/abc-5-next-slice' already exists in"
  chain_left ABC-32 'a slice task start holds'
  flag_says 'ABC-32 was not started, a slice of ABC-30: ABC-31, in In Progress, blocks ABC-32'
  chain_started ABC-6 abc-6-another-slice 'the card after a start that stopped'
  flag_says 'ABC-6 was started'
}

# When Linear cannot say which cards the merge frees, the merge is still
# recorded and its task finished, nothing is started, and the merge's flags
# say why: Linear out of reach, an answer that is not Linear's, and a card
# Linear does not have. A card that blocks more cards than are read is said
# too, and those that were read still start.
case_task_merges_says_when_linear_cannot_say_what_the_merge_frees() {
  chain_demo "$(blocks_answer ABC-1 Done)"
  linear_gone_from 3
  chain_pass 'Linear out of reach'
  flag_says 'the cards ABC-1 was blocking were not looked for: '
  [ "$(store_q "select count(*) from handoffs where step = 'start' and card != 'ABC-1'")" = 0 ] || fail "started a card with Linear out of reach"

  chain_again '{"data":{"viewer":{"id":"u1"}}}'
  chain_pass 'an answer that is not about cards'
  flag_says "the cards ABC-1 was blocking were not looked for: Linear's answer was not one ocnus can read"

  chain_again '{"data":{"issues":{"nodes":[]}}}'
  chain_pass 'a card Linear does not have'
  flag_says 'the cards ABC-1 was blocking were not looked for: Linear has no card ABC-1 that the saved key can see'

  STARTS=()
  start_answers ABC-5 'Next slice' '{"ABC-1":"Done"}'
  chain_again "$(blocks_answer ABC-1 Done "[$(waiting_card ABC-5 Todo '{"ABC-1":"Done"}')]" '' '' '[]' cut)" "${STARTS[@]}"
  chain_pass 'more cards than are read'
  flag_says 'ABC-1 blocks more cards in Linear than ocnus reads at once, so some were not looked at'
  chain_started ABC-5 abc-5-next-slice 'a card that was read'
}

# A card whose relations were not all read may have a blocker among the
# rest, so it is not started, and neither is a sliced card whose sub-issues
# were not all read, a slice that is not approved or has no Plan, named as a
# slice of the card it was sliced from, or a card that has a task already or
# whose merge is recorded here, whatever Linear says of it. A sliced card
# with every slice started or closed does not wait, so it is not named.
case_task_merges_starts_nothing_it_cannot_be_sure_of() {
  local card done='{"ABC-1":"Done"}'
  chain_demo "$(blocks_answer ABC-1 Done "[$(waiting_card ABC-5 Todo "$done" both '' '' '[]' cut),
    $(waiting_card ABC-30 Todo "$done" both '' '' '[["ABC-31","Done","both",1],["ABC-32","Backlog","both",2]]'),
    $(waiting_card ABC-40 Todo "$done" both '' '' '[["ABC-41","Canceled","both",1],["ABC-42","Todo","spec",2]]'),
    $(waiting_card ABC-60 Todo "$done" both '' '' '[["ABC-61","Done","both",1],["ABC-62","In Progress","both",2]]'),
    $(waiting_card ABC-7 Todo "$done"), $(waiting_card ABC-8 Todo "$done")]" |
    jq -c '.data.issues.nodes[0].relations.nodes += [.data.issues.nodes[0].relations.nodes[5]
      | .relatedIssue.identifier = "ABC-70" | .relatedIssue.children.pageInfo.hasNextPage = true]')"
  mkdir -p "$T/abc-7-made-before"
  store_q "insert into handoffs (at, space, card, step, status, next)
    values ('2026-01-01T00:00:00Z', 'demo', 'ABC-8', 'pr', 'done', 'merged');" >/dev/null
  chain_pass 'cards the watch cannot be sure of'
  for card in ABC-5 ABC-30 ABC-31 ABC-32 ABC-40 ABC-41 ABC-42 ABC-60 ABC-61 ABC-62 ABC-70 ABC-8; do
    chain_left "$card" "a card the watch cannot be sure of, $card"
  done
  [ "$(start_rows ABC-7)" = 0 ] || fail "recorded a start for a card that has a task already"
  flag_says 'ABC-5 was not started: it, or the card it was sliced from, has more relations in Linear than ocnus reads, so a card that blocks it may be among the rest'
  flag_says 'ABC-32 was not started, a slice of ABC-30: it is in Backlog, so it is not approved yet'
  flag_says 'ABC-42 was not started, a slice of ABC-40: it has no Plan'
  flag_says "ABC-7 was not started: it has a task in 'demo' already, though Linear has it as a card that waits"
  flag_says "ABC-8 was not started: its merge is recorded in 'demo', though Linear has it as a card that waits"
  flag_says 'ABC-70 was not started: it has more sub-issues in Linear than ocnus reads, so some of its open slices may be among the rest'
  flag_leaves_out ABC-60
  [ "$(curl_count)" = 3 ] || fail "asked Linear $(curl_count) times, not 3: $(curl_calls)"
}

# A card handed over to another machine is that machine's now: its handover
# is the last thing recorded of it here, so the watch does not start it at a
# merge, whatever Linear says of it, and says why.
case_task_merges_leaves_a_handed_over_card_to_its_machine() {
  chain_demo "$(blocks_answer ABC-1 Done "[$(waiting_card ABC-8 Todo '{"ABC-1":"Done"}')]")"
  record_handover demo ABC-8
  chain_pass 'a handed-over card'
  chain_left ABC-8 'a handed-over card'
  flag_says "ABC-8 was not started: it was handed over from 'demo' to another machine, which has it now"
}

# A card starts in the merged card's own space when its teams hold the
# card's team, or else in the one space that lists the team: XYZ-5 starts in
# other, whose team is XYZ, and ABC-5 in demo, though both spaces list ABC. A
# team that two other spaces list is in no one space, so its card is not
# started, and the flags name the spaces.
case_task_merges_starts_each_card_in_the_space_of_its_team() {
  local done='{"ABC-1":"Done"}'
  STARTS=()
  start_answers ABC-5 'Next slice' "$done"
  start_answers XYZ-5 'Elsewhere' "$done"
  chain_demo "$(blocks_answer ABC-1 Done "[$(waiting_card ABC-5 Todo "$done"), $(waiting_card XYZ-5 Todo "$done"),
    $(waiting_card QRS-5 Todo "$done")]")" "${STARTS[@]}"
  make_git_repo "$HOME/Dev/web"
  space_made other && space_repo_made other "$HOME/Dev/web" &&
    space_team_made other XYZ ABC QRS
  space_made third && space_team_made third QRS
  chain_pass 'cards of other teams'
  chain_started ABC-5 abc-5-next-slice 'a card of a team the merged card'"'"'s space lists'
  chain_started XYZ-5 xyz-5-elsewhere 'a card of a team one other space lists' other web
  [ ! -e "$P/other/tasks/abc-5-next-slice" ] || fail "started ABC-5 in the other space that lists its team"
  chain_left QRS-5 'a card of a team two other spaces list'
  flag_says 'ABC-5 was started'
  flag_says 'XYZ-5 was started'
  flag_says 'QRS-5 was not started: its team, QRS, is in the teams of more than one space (other, third), so ocnus cannot tell which one to start it in'
}

# With the chain off, the watch starts no card after a merge, and asks
# Linear nothing about the cards the merge frees: the merge is recorded as it
# was before the chain. Turned on again, the next merge starts them.
case_task_merges_starts_no_card_with_the_chain_off() {
  STARTS=()
  start_answers ABC-5 'Next slice' '{"ABC-1":"Done"}'
  chain_demo "$(blocks_answer ABC-1 Done "[$(waiting_card ABC-5 Todo '{"ABC-1":"Done"}')]")" "${STARTS[@]}"
  "$E" chain off >/dev/null || fail "chain off exited non-zero"
  chain_pass 'the chain off'
  chain_left ABC-5 'a ready card, with the chain off'
  [ "$(curl_count)" = 2 ] || fail "asked Linear $(curl_count) times with the chain off, not 2: $(curl_calls)"
  [ -z "$(merged_flags)" ] || fail "the chain, off, put something on the merge's flags: $(merged_flags)"

  "$E" chain on >/dev/null || fail "chain on exited non-zero"
  chain_again "$(blocks_answer ABC-1 Done "[$(waiting_card ABC-5 Todo '{"ABC-1":"Done"}')]")" "${STARTS[@]}"
  chain_pass 'the chain on again'
  chain_started ABC-5 abc-5-next-slice 'a ready card, with the chain on again'
}

# The watch starts a card with nobody at the keyboard, so its build tab opens
# behind what Herdr shows, as `task start --no-focus` opens it, and Herdr goes
# on showing the space it showed. With demo's space open in Herdr as spcmine,
# a pass that frees ABC-5 selects no space, makes none, and opens ABC-5's tab
# in spcmine with focus false, its agent running. With no space open, as in
# the other cases, chain_started checks that each start makes one with focus
# false and opens its tab there. Before LAB-596 each start had Herdr show
# demo's space.
case_task_merges_opens_the_build_tab_behind_what_herdr_shows() {
  STARTS=()
  start_answers ABC-5 'Next slice' '{"ABC-1":"Done"}'
  chain_demo "$(blocks_answer ABC-1 Done "[$(waiting_card ABC-5 Todo '{"ABC-1":"Done"}')]")" "${STARTS[@]}"
  demo_open_in_herdr
  chain_pass 'a merge with demo open in Herdr'
  chain_started ABC-5 abc-5-next-slice 'a card started with demo open in Herdr' demo api spcmine
  ! grep -q '^do space\.new' "$TMP/herdr-calls.log" ||
    fail "made a second space for demo: $(grep '^do space' "$TMP/herdr-calls.log")"
}

# With no Linear key saved, Linear is not used on this machine, so the watch
# looks for no card to start and says nothing of it: the note on the card's
# move says no key is saved already.
case_task_merges_looks_for_no_card_without_a_key() {
  merges_demo api
  space_team_made demo ABC
  gh_answers api "$(pr_answer MERGED "$API_PR" 600)"
  rm -rf "$TMP/linear" "$TMP/curl-calls.log"
  unset LINEAR_API_KEY
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "exited $MERGES_CODE: $MERGES_OUT"
  [ "$(abc1_rows | grep -c '^pr done merged$')" = 1 ] || fail "the merge is not recorded once: $(abc1_rows) $MERGES_OUT"
  [ "$(curl_count)" = 0 ] || fail "asked Linear with no key saved: $(curl_calls)"
  case $(merged_flags) in *'blocking'* | *'not started'*) fail "the chain put a note on the merge with no key saved: $(merged_flags)" ;; esac
}

# --- tasks: the chain in a team with a map ----------------------------------

# A card of a team with a map is told approved, and started, from what the
# store holds of it, not from its status. With ABC mapping approved to leave,
# the watch starts none of the cards ABC-1's merge frees for its status
# alone: ABC-5, in Todo with a Specification and a Plan, has no approval
# recorded, and neither has ABC-8, in In Progress, and the merge's flags say
# so of each. ABC-6, whose approval is recorded, starts from Backlog, where
# its team's map left it. ABC-7, whose start is recorded too, is not started
# again, and is not named. ABC-40, approved and sliced, starts through
# ABC-41 and ABC-42, its slices not started, which are approved as their
# parent is: ABC-41 starts, and `task start` holds ABC-42, which ABC-41
# blocks.
# ABC-50, one of whose slices has started, has started with it, so no other
# slice starts through it. Before this change a card started for being in a
# not-started status, and one a map left in Backlog never did.
case_task_merges_goes_by_the_records_in_a_team_with_a_map() {
  local card done='{"ABC-1":"Done"}'
  local no='but no approval of it is recorded, and its team, ABC, has a map, so it is not approved yet'
  STARTS=()
  start_answers ABC-6 'Left in backlog' "$done"
  start_answers ABC-41 'First part' '' ABC-40 "$done"
  STARTS+=("$(blocked_card_answer ABC-42 'Second part' feat Backlog '{"ABC-41":"Backlog"}' ABC-40 "$done")")
  chain_demo "$(blocks_answer ABC-1 Done "[$(waiting_card ABC-5 Todo "$done"), $(waiting_card ABC-6 Backlog "$done"),
    $(waiting_card ABC-7 Backlog "$done"), $(waiting_card ABC-8 'In Progress' "$done"),
    $(waiting_card ABC-9 Done "$done"),
    $(waiting_card ABC-40 Backlog "$done" both '' '' '[["ABC-42","Backlog","both",2],["ABC-41","Backlog","both",1]]'),
    $(waiting_card ABC-50 Backlog "$done" both '' '' '[["ABC-51","Backlog","both",1],["ABC-52","Backlog","both",2]]')]")" \
    "${STARTS[@]}"
  team_map ABC approved leave
  for card in ABC-6 ABC-7 ABC-40 ABC-50; do approval_recorded "$card"; done
  start_recorded ABC-7
  start_recorded ABC-51
  chain_pass 'cards of a team with a map'
  chain_started ABC-6 abc-6-left-in-backlog 'an approved card its map left in Backlog'
  chain_started ABC-41 abc-41-first-part 'a slice of an approved card'
  for card in ABC-5 ABC-8 ABC-9 ABC-40 ABC-42 ABC-50 ABC-52; do chain_left "$card" "a card that is not ready, $card"; done
  [ -z "$(find "$T" -maxdepth 1 \( -name 'abc-7-*' -o -name 'abc-51-*' \) 2>/dev/null)" ] ||
    fail "made a task for a card whose start is recorded: $(ls "$T")"
  [ "$(start_rows ABC-7)" = 1 ] || fail "ABC-7 has $(start_rows ABC-7) start rows, not the one it had"
  [ "$(merged_flags)" = "ABC-5 was not started: it is in Todo, $no; ABC-6 was started; ABC-8 was not started: it is in In Progress, $no; ABC-41 was started, a slice of ABC-40; ABC-42 was not started, a slice of ABC-40: ABC-41, in Backlog, blocks ABC-42" ] ||
    fail "the merge's flags do not say what became of each card, by the records: $(merged_flags)"
  for card in ABC-7 ABC-9 ABC-50 ABC-51 ABC-52; do flag_leaves_out "$card"; done
  [ "$(curl_count)" = 10 ] ||
    fail "asked Linear $(curl_count) times, not 10: two for the move, one for the cards ABC-1 blocks, three for each start, one for the slice task start holds: $(curl_calls)"
}

# A team with no map goes by the status, as before, though another team has
# a map: with XYZ mapped and ABC not, ABC-5, in Todo, starts with no approval
# recorded, and ABC-6, in Backlog, is not approved, whatever the store holds
# of it.
case_task_merges_goes_by_the_status_in_a_team_with_no_map() {
  local done='{"ABC-1":"Done"}'
  STARTS=()
  start_answers ABC-5 'Next slice' "$done"
  chain_demo "$(blocks_answer ABC-1 Done "[$(waiting_card ABC-5 Todo "$done"), $(waiting_card ABC-6 Backlog "$done")]")" \
    "${STARTS[@]}"
  team_map XYZ approved leave written-up Todo
  approval_recorded ABC-6
  chain_pass 'cards of a team with no map, beside a team with one'
  chain_started ABC-5 abc-5-next-slice 'a card in Todo of a team with no map'
  chain_left ABC-6 'a card in Backlog of a team with no map'
  [ "$(merged_flags)" = 'ABC-5 was started; ABC-6 was not started: it is in Backlog, so it is not approved yet' ] ||
    fail "the merge's flags do not go by the status for a team with no map: $(merged_flags)"
}

# With ABC mapping merged to Ready to Deploy, ABC-1's merge moves it there,
# not to Done, and frees the cards it blocks all the same, since its merge
# is recorded: the watch starts ABC-5, whose approval is recorded, and task
# start holds nothing for ABC-1, in Ready to Deploy. ABC-6 is blocked by
# ABC-7 too, in Ready to Deploy with no merge recorded, which still holds it:
# the merge's flags say so, and a comment on ABC-6 in Linear.
case_task_merges_starts_the_cards_a_mapped_merge_frees() {
  local deploy='{"ABC-1":"Ready to Deploy"}'
  merges_demo api
  space_team_made demo ABC
  herdr_afresh
  team_map ABC merged 'Ready to Deploy'
  approval_recorded ABC-5
  approval_recorded ABC-6
  STARTS=()
  start_answers ABC-5 'Next slice' "$deploy"
  ready_ran 0
  gh_answers api "$(pr_answer MERGED "$API_PR" 600)"
  linear_answers "$(move_answer ABC-1 'Code Review' "$LONG_STATUSES")" "$(moved_answer 'Ready to Deploy' "$LONG_STATUSES")" \
    "$(blocks_answer ABC-1 'Ready to Deploy' "[$(waiting_card ABC-5 Todo "$deploy"),
      $(waiting_card ABC-6 Todo '{"ABC-1":"Ready to Deploy","ABC-7":"Ready to Deploy"}')]")" \
    "${STARTS[@]}" "$(comment_answer ABC-6)"
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "exited $MERGES_CODE: $MERGES_OUT"
  [ "$(abc1_rows | grep -c '^pr done merged$')" = 1 ] || fail "the merge is not recorded once: $(abc1_rows) $MERGES_OUT"
  case $(changes_sent) in
    *'"id":"id-ABC-1"'*'"stateId":"l-deploy"'*) ;;
    *) fail "did not move ABC-1 to Ready to Deploy: $(changes_sent)" ;;
  esac
  chain_started ABC-5 abc-5-next-slice 'a card whose blocker merged into Ready to Deploy'
  chain_left ABC-6 'a card a blocker with no merge recorded still holds'
  [ "$(merged_flags)" = 'ABC-5 was started; ABC-6 was not started: ABC-7, in Ready to Deploy, still blocks it (a comment on it in Linear says so)' ] ||
    fail "the merge's flags do not say what became of each card: $(merged_flags)"
  [ "$(curl_count)" = 7 ] ||
    fail "asked Linear $(curl_count) times, not 7: two for the move, one for the cards ABC-1 blocks, three for the start and one for the comment: $(curl_calls)"
}

# With ABC mapping merged to Ready to Deploy, the merge of ABC-1, the last
# open slice of ABC-40, its other slice ABC-2 merged and waiting in Ready to
# Deploy, moves ABC-1 and then ABC-40 to Ready to Deploy, and records
# ABC-40's merge, so that task log shows it as merged. That frees ABC-50,
# which ABC-40 blocks, though ABC-40 is not closed in Linear: the watch
# starts it, and task start holds nothing for ABC-40.
case_task_merges_starts_what_a_sliced_card_blocks_once_its_last_slice_merges() {
  local above='{"ABC-40":"Ready to Deploy"}'
  merges_demo api
  space_team_made demo ABC
  herdr_afresh
  team_map ABC merged 'Ready to Deploy'
  merged_in_store ABC-2
  approval_recorded ABC-50
  STARTS=()
  start_answers ABC-50 'After the parts' "$above"
  ready_ran 0
  gh_answers api "$(pr_answer MERGED "$API_PR" 600)"
  linear_answers "$(move_answer ABC-1 'Code Review' "$LONG_STATUSES" '' ABC-40 'In Progress' \
      '{"ABC-2":"Ready to Deploy","ABC-1":"Code Review"}')" \
    "$(moved_answer 'Ready to Deploy' "$LONG_STATUSES")" "$(moved_answer 'Ready to Deploy' "$LONG_STATUSES")" \
    "$(blocks_answer ABC-1 'Ready to Deploy' '[]' ABC-40 'Ready to Deploy' "[$(waiting_card ABC-50 Todo "$above")]")" \
    "${STARTS[@]}"
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "exited $MERGES_CODE: $MERGES_OUT"
  [ "$(abc1_rows | grep -c '^pr done merged$')" = 1 ] || fail "the merge is not recorded once: $(abc1_rows) $MERGES_OUT"
  case $(changes_sent | tr '\n' ' ') in
    *'"id":"id-ABC-1"'*'"stateId":"l-deploy"'*'"id":"id-ABC-40"'*'"stateId":"l-deploy"'*) ;;
    *) fail "did not move ABC-1, then ABC-40, to Ready to Deploy: $(changes_sent)" ;;
  esac
  [ "$(rows_of ABC-40)" = 'merged done merged' ] || fail "did not record ABC-40's merge once: $(rows_of ABC-40)"
  out=$("$E" task log demo 2>&1)
  grep -Eq '^ABC-40 +merged +for ' <<<"$out" || fail "the log does not show ABC-40 as merged: $out"
  chain_started ABC-50 abc-50-after-parts 'a card a sliced card blocks'
  [ "$(merged_flags)" = 'ABC-50 was started' ] || fail "the merge's flags do not say ABC-50 was started: $(merged_flags)"
  [ "$(curl_count)" = 7 ] ||
    fail "asked Linear $(curl_count) times, not 7: three for the moves, one for the cards ABC-1 blocks and three for the start: $(curl_calls)"
}

# --- tasks: the chain with archiving on -------------------------------------

# Archiving on, and a Linear that leaves out what is archived, as the real
# one does (linear_hides_archived), from the answers given already on.
archive_on() {
  "$E" linear archive on >/dev/null || fail "could not turn archiving on"
  linear_hides_archived
}
# What Linear answers a `task start` of the card $1, titled $2, of the type
# feat, in Todo, blocked by the cards $3, as start_answers has it, with the
# cards after them archived (archived_in). They are added to STARTS.
#   archived_start <card> <title> <blockers> <archived card>...
archived_start() {
  local card=$1 title=$2 by=$3
  shift 3
  STARTS+=("$(archived_in "$(blocked_card_answer "$card" "$title" feat Todo "$by")" "$@")"
    "$(move_answer "$card" Todo)" "$(moved_answer 'In Progress')")
}

# With archiving on, recording ABC-1's merge archives it before the chain
# asks for the cards it was blocking, and Linear leaves an archived card,
# and its relations at both ends, out of a list that does not ask for
# archived ones. The chain asks for them, so it finds ABC-1 and the cards it
# was blocking: ABC-5, which ABC-1 alone blocked, starts, and ABC-6, which
# ABC-3 still blocks, gets the comment it gets with archiving off. The
# merge's flags are those two lines alone, with none saying the cards ABC-1
# was blocking were not looked for, and the chain's question costs no more
# than Linear lets one cost. Before this change Linear had no card ABC-1 for
# the chain, and ABC-5 waited for the catch-up.
case_task_merges_starts_what_an_archived_card_frees() {
  local blocks cost
  STARTS=()
  archived_start ABC-5 'Next slice' '{"ABC-1":"Done"}' ABC-1
  blocks=$(archived_in "$(blocks_answer ABC-1 Done "[$(waiting_card ABC-5 Todo '{"ABC-1":"Done"}'),
    $(waiting_card ABC-6 Todo '{"ABC-1":"Done","ABC-3":"In Progress"}')]")" ABC-1)
  chain_demo "$(archive_card_answer ABC-1 Done)" "$ARCHIVED" "$(closed_page '[]')" "$blocks" "${STARTS[@]}" \
    "$(comment_answer ABC-6)"
  archive_on
  chain_pass 'a merge that archives its card'
  case $(archives_sent) in *'"id":"id-ABC-1"'*) ;; *) fail "the merge did not archive ABC-1: $(curl_calls)" ;; esac
  chain_started ABC-5 abc-5-next-slice 'a card an archived card freed'
  chain_left ABC-6 'a card another card still blocks, beside an archived one'
  [ "$(comments_sent)" = "ABC-6	ABC-1 has merged, but ocnus's watch did not start ABC-6: ABC-3, in In Progress, still blocks it. ocnus's watch starts ABC-6 once every card that blocks it is done." ] ||
    fail "did not comment on ABC-6 as with archiving off: $(comments_sent)"
  [ "$(merged_flags)" = 'ABC-5 was started; ABC-6 was not started: ABC-3, in In Progress, still blocks it (a comment on it in Linear says so)' ] ||
    fail "the merge's flags do not say what became of each card, and that alone: $(merged_flags)"
  [ "$(curl_count)" = 10 ] ||
    fail "asked Linear $(curl_count) times, not 10: two for the move, three for the archive, one for the cards ABC-1 blocks, three for the start and one for the comment: $(curl_calls)"
  case $(curl_calls | sed -n 6p) in *relatedIssue*) ;; *) fail "the sixth question is not the chain's: $(curl_calls)" ;; esac
  cost=$(sent_body 6 | question_cost) || fail "could not count what the chain's question costs: $(sent_body 6)"
  [ "${cost:-10001}" -le 10000 ] || fail "the chain's question costs $cost points, more than the 10,000 Linear lets one cost"
}

# With archiving on, the merge of ABC-1, the last open slice of ABC-40,
# closes ABC-40 and archives the whole family: ABC-1, ABC-2 and then
# ABC-40. The chain still finds ABC-1, the card it was sliced from, and the
# cards each was blocking: ABC-5, which ABC-1 blocks, and ABC-50, which
# ABC-40 blocks, both start. Before this change Linear had no card ABC-1 for
# the chain, and neither started.
case_task_merges_starts_what_an_archived_family_frees() {
  local blocks
  merges_demo api
  space_team_made demo ABC
  herdr_afresh
  STARTS=()
  archived_start ABC-5 'Next slice' '{"ABC-1":"Done"}' ABC-1
  archived_start ABC-50 'After the parts' '{"ABC-40":"Done"}' ABC-40
  blocks=$(archived_in "$(blocks_answer ABC-1 Done "[$(waiting_card ABC-5 Todo '{"ABC-1":"Done"}')]" \
    ABC-40 Done "[$(waiting_card ABC-50 Todo '{"ABC-40":"Done"}')]")" ABC-1 ABC-2 ABC-40)
  ready_ran 0
  gh_answers api "$(pr_answer MERGED "$API_PR" 600)"
  linear_answers "$(move_answer ABC-1 'In Review' '' '' ABC-40 'In Progress' '{"ABC-1":"In Review","ABC-2":"Done"}')" \
    "$(moved_answer Done)" "$(moved_answer Done)" \
    "$(archive_card_answer ABC-1 Done ABC-40 Done)" "$(family_answer ABC-40 Done '{"ABC-1":"Done","ABC-2":"Done"}')" \
    "$ARCHIVED" "$ARCHIVED" "$ARCHIVED" "$(closed_page '[]')" "$blocks" "${STARTS[@]}"
  archive_on
  chain_pass 'a merge that archives its family'
  [ "$(archives_sent | grep -c '')" = 3 ] || fail "the merge did not archive ABC-1, ABC-2 and ABC-40: $(curl_calls)"
  chain_started ABC-5 abc-5-next-slice 'a card the archived slice freed'
  chain_started ABC-50 abc-50-after-parts 'a card the archived card it was sliced from freed'
  [ "$(merged_flags)" = 'ABC-5 was started; ABC-50 was started' ] ||
    fail "the merge's flags do not say both were started, and that alone: $(merged_flags)"
  [ "$(curl_count)" = 16 ] ||
    fail "asked Linear $(curl_count) times, not 16: three for the moves, six for the archive, one for the cards ABC-1 blocks, three for each start: $(curl_calls)"
}

# A canceled card that blocks another still holds it once it is archived,
# as it does before: the merge of ABC-1, which archiving archives too, frees
# ABC-12 in part, and ABC-4, canceled and archived, still blocks it. So the
# watch asks the human about ABC-12, on the card in Linear and as a start
# needs-human hand-off, as it does for a canceled blocker that is not
# archived. Before this change Linear had no card ABC-1 for the chain, and
# had it had one, it would have left ABC-4 out of ABC-12's blockers.
case_task_merges_asks_about_a_card_whose_canceled_blocker_is_archived() {
  local q12='ABC-4, which blocks ABC-12, was canceled, so ABC-12 cannot start while that relation stays. What should happen to ABC-12?'
  chain_demo "$(archive_card_answer ABC-1 Done)" "$ARCHIVED" "$(closed_page '[]')" \
    "$(archived_in "$(blocks_answer ABC-1 Done "[$(waiting_card ABC-12 Todo '{"ABC-1":"Done","ABC-4":"Canceled"}')]")" \
      ABC-1 ABC-4)" "$(comment_answer ABC-12)"
  archive_on
  chain_pass 'a card a canceled, archived card holds'
  chain_left ABC-12 'a card a canceled, archived card holds'
  [ "$(comments_sent)" = "ABC-12	ABC-1 has merged, but ocnus's watch did not start ABC-12: ${q12% What should*} What should happen to ABC-12? Remove the relation in Linear, then start ABC-12 with: \`ocnus task start demo ABC-12\`. Or cancel ABC-12." ] ||
    fail "did not ask the human about ABC-12 on the card, naming the canceled card: $(comments_sent)"
  flag_says 'ABC-12 was not started: ABC-4, in Canceled, still blocks it (a comment on it in Linear asks you what to do, and task log shows it waiting on you)'
  [ "$(rows_of ABC-12)" = 'start needs-human ' ] || fail "did not record one question for ABC-12: $(rows_of ABC-12)"
  [ "$(store_q "select question from handoffs where card = 'ABC-12'")" = "$q12" ] ||
    fail "the question recorded for ABC-12 is not the one the comment asks: $(store_q "select question from handoffs where card = 'ABC-12'")"
}

# A card in Linear's trash has been deleted, and is archived too, so the
# chain's lists, which ask for archived cards, give it back. The chain takes
# it for no card at all: ABC-5, deleted, which ABC-1 alone blocked, is
# neither started nor named, and ABC-6, blocked by ABC-1 and by ABC-9,
# deleted while in Todo, starts, since a deleted card blocks nothing. A
# merged card in the trash is one Linear does not have, so the merge of
# ABC-1 deleted looks for no card. Before this change the chain ran `task
# start` on ABC-5, which stopped, and ABC-9 held ABC-6.
case_task_merges_leaves_out_cards_in_linears_trash() {
  STARTS=("$(trashed_in "$(archived_in "$(blocked_card_answer ABC-6 'Next slice' feat Todo '{"ABC-1":"Done","ABC-9":"Todo"}')" \
      ABC-1)" ABC-9)" "$(move_answer ABC-6 Todo)" "$(moved_answer 'In Progress')")
  chain_demo "$(archive_card_answer ABC-1 Done)" "$ARCHIVED" "$(closed_page '[]')" \
    "$(trashed_in "$(archived_in "$(blocks_answer ABC-1 Done "[$(waiting_card ABC-5 Todo '{"ABC-1":"Done"}'),
      $(waiting_card ABC-6 Todo '{"ABC-1":"Done","ABC-9":"Todo"}')]")" ABC-1)" ABC-5 ABC-9)" "${STARTS[@]}"
  archive_on
  chain_pass 'a merge that blocked a deleted card, and a card a deleted card blocks'
  chain_left ABC-5 'a deleted card'
  chain_started ABC-6 abc-6-next-slice 'a card a deleted card blocks'
  [ "$(merged_flags)" = 'ABC-6 was started' ] ||
    fail "the merge's flags do not say ABC-6 was started, and that alone: $(merged_flags)"
  [ "$(curl_count)" = 9 ] ||
    fail "asked Linear $(curl_count) times, not 9: two for the move, three for the archive, one for the cards ABC-1 blocks and three for the start: $(curl_calls)"

  chain_again "$(archive_card_answer ABC-1 Done)" "$ARCHIVED" "$(closed_page '[]')" \
    "$(trashed_in "$(blocks_answer ABC-1 Done "[$(waiting_card ABC-7 Todo '{"ABC-1":"Done"}')]")" ABC-1)"
  archive_on
  chain_pass 'the merge of a deleted card'
  flag_says 'the cards ABC-1 was blocking were not looked for: Linear has no card ABC-1 that the saved key can see'
  chain_left ABC-7 'a card a deleted card blocked'
}

# --- tasks: the catch-up, task ready ----------------------------------------

# The space demo, whose team is ABC, on the repo api, with herdr-core running
# and Linear answering what is given: the cards that wait, a page to an
# answer, then what each start asks.
ready_demo() {
  task_demo api
  space_team_made demo ABC
  ready_answers "$@"
}
# Forget what Linear was asked, and have it answer what is given from now on.
ready_answers() {
  rm -rf "$TMP/linear" "$TMP/curl-calls.log" "$TMP/curl-stdin.log"
  stub_linear
  linear_answers "$@"
}
# Run `task ready` with the arguments given, leaving what it printed on
# stdout in READY_OUT, all it said in READY_ALL and its exit code in
# READY_CODE. It fails if a relation in Linear was removed or changed, or a
# comment made: only a merge comments on a card.
ready() {
  READY_CODE=0
  READY_OUT=$("$E" task ready "$@" 2>"$TMP/ready.err") || READY_CODE=$?
  READY_ALL=$READY_OUT$'\n'$(cat "$TMP/ready.err")
  no_relation_changed "task ready $*"
  [ -z "$(comments_sent)" ] || fail "task ready $*: commented on a card: $(comments_sent)"
}
# The questions that asked Linear for the cards that wait, a line each.
waiting_asked() { curl_calls | grep -F 'query($teams' || true; }

# `task ready` asks Linear once for the cards of the space's teams that
# wait, and starts each one that is ready, whatever freed it: ABC-5's
# blocker was moved to Done by hand, with no merge recorded here, and ABC-8
# has no blocker at all. Each gets a task, a tab and a start row, as from
# `task start`. A sliced card starts through each of its open slices: ABC-32
# once, though it is on the list itself, and ABC-33 not at all, since its
# own line says ABC-32 still blocks it. It says what became of every card
# that waits, a line each, in the order Linear gave them. Before this change
# there was no `task ready`.
case_task_ready_starts_each_card_that_is_ready() {
  local card
  STARTS=()
  start_answers ABC-5 'Next slice' '{"ABC-4":"Done"}'
  start_answers ABC-32 'Second part' '{"ABC-31":"Done"}' ABC-30 '{"ABC-4":"Done"}'
  start_answers ABC-8 'Alone' ''
  ready_demo "$(waiting_page "[$(waiting_card ABC-5 Todo '{"ABC-4":"Done"}'),
    $(waiting_card ABC-6 Todo '{"ABC-4":"Done","ABC-2":"In Review"}'),
    $(waiting_card ABC-7 Todo '' spec),
    $(waiting_card ABC-30 Todo '{"ABC-4":"Done"}' both '' '' \
      '[["ABC-33","Todo","both",3],["ABC-31","Done","both",1],["ABC-32","Todo","both",2]]'),
    $(waiting_card ABC-32 Todo '{"ABC-31":"Done"}' both ABC-30 '{"ABC-4":"Done"}'),
    $(waiting_card ABC-33 Todo '{"ABC-32":"Todo"}' both ABC-30 '{"ABC-4":"Done"}'),
    $(waiting_card ABC-8 Todo)]")" "${STARTS[@]}"
  ready demo
  [ "$READY_CODE" = 0 ] || fail "exited $READY_CODE: $READY_ALL"
  [ "$READY_OUT" = "ABC-5 was started
ABC-6 was not started: ABC-2, in In Review, still blocks it
ABC-7 was not started: it has no Plan
ABC-32 was started, a slice of ABC-30
ABC-33 was not started: ABC-32, in Todo, still blocks it
ABC-8 was started" ] || fail "did not say what became of each card that waits: $READY_OUT"
  chain_started ABC-5 abc-5-next-slice 'a card whose blocker was closed by hand'
  chain_started ABC-32 abc-32-second-part 'an open slice of a sliced card'
  chain_started ABC-8 abc-8-alone 'a card nothing blocks'
  for card in ABC-6 ABC-7 ABC-30 ABC-31 ABC-33 ABC-999; do chain_left "$card" "a card that is not ready, $card"; done
  [ "$(waiting_asked | grep -c '')" = 1 ] || fail "did not ask once for the cards that wait: $(curl_calls)"
  case $(waiting_asked) in
    *'"variables":{"teams":["ABC"],"types":["unstarted"],"first":20,"after":null}'*) ;;
    *) fail "did not ask for the cards of ABC that are not started: $(waiting_asked)" ;;
  esac
  case $(curl_calls | head -n 1) in *'query($teams'*) ;; *) fail "the cards that wait were not the first question: $(curl_calls)" ;; esac
  [ "$(curl_count)" = 10 ] || fail "asked Linear $(curl_count) times, not 10: once for the cards, three for each start: $(curl_calls)"
  case $READY_ALL in *"Starting ABC-5 in 'demo'"*"Opened task 'abc-5-next-slice'"*) ;; *) fail "did not show the start as task start says it: $READY_ALL" ;; esac
}

# `task ready` leaves the cards the watch leaves at a merge, and says why
# for each: one that is not approved, one with no Specification or no Plan,
# one a card still blocks, one whose relations or sub-issues were not all
# read, one with a task already, and one whose merge is recorded here. A
# slice that is not ready is named as a slice of the card it was sliced
# from, and one that waits in its own right, and is not ready, is left to
# its own line: no `task start` is run for it. Its space is the one named, so
# a card whose team another space lists too still starts in it.
case_task_ready_leaves_what_the_watch_leaves() {
  local card done='{"ABC-4":"Done"}'
  STARTS=()
  start_answers ABC-20 'Shared team' "$done"
  ready_demo "$(waiting_page "[$(waiting_card ABC-5 Backlog "$done"), $(waiting_card ABC-6 Todo "$done" none),
    $(waiting_card ABC-7 Todo "$done" fenced), $(waiting_card ABC-9 Todo "$done" both ABC-200 '{"ABC-3":"In Progress"}'),
    $(waiting_card ABC-10 Todo "$done" both '' '' '[]' cut),
    $(waiting_card ABC-11 Todo "$done"), $(waiting_card ABC-12 Todo "$done"),
    $(waiting_card ABC-40 Todo "$done" both '' '' '[["ABC-41","Done","both",1],["ABC-42","Todo","plan",2]]'),
    $(waiting_card ABC-50 Todo "$done" both '' '' '[["ABC-51","Todo","both",1]]'),
    $(waiting_card ABC-51 Todo '{"ABC-3":"In Progress"}' both ABC-50 "$done"),
    $(waiting_card ABC-20 Todo "$done")]")" "${STARTS[@]}"
  space_made other && space_team_made other ABC
  mkdir -p "$T/abc-11-made-before"
  # A hand-off makes the store, for the merge of ABC-12 to go in as the watch
  # records one.
  printf 'step: build\nstatus: done\nnext: review\nsummary: Built it.\n' | "$E" task handoff demo ABC-12 >/dev/null ||
    fail "could not record a hand-off for ABC-12"
  store_q "insert into handoffs (at, space, card, step, status, next)
    values ('2026-01-01T00:00:00Z', 'demo', 'ABC-12', 'pr', 'done', 'merged');" >/dev/null
  [ "$(store_q "select count(*) from handoffs where card = 'ABC-12' and next = 'merged'")" = 1 ] ||
    fail "could not put ABC-12's merge in the store"
  ready demo
  [ "$READY_CODE" = 0 ] || fail "exited $READY_CODE: $READY_ALL"
  [ "$READY_OUT" = "ABC-5 was not started: it is in Backlog, so it is not approved yet
ABC-6 was not started: it has no Specification and no Plan
ABC-7 was not started: it has no Specification and no Plan
ABC-9 was not started: ABC-3, in In Progress, still blocks ABC-200, the card it was sliced from
ABC-10 was not started: it, or the card it was sliced from, has more relations in Linear than ocnus reads, so a card that blocks it may be among the rest
ABC-11 was not started: it has a task in 'demo' already, though Linear has it as a card that waits
ABC-12 was not started: its merge is recorded in 'demo', though Linear has it as a card that waits
ABC-42 was not started, a slice of ABC-40: it has no Specification
ABC-51 was not started: ABC-3, in In Progress, still blocks it
ABC-20 was started" ] || fail "did not say why each card was left: $READY_OUT"
  for card in ABC-5 ABC-6 ABC-7 ABC-9 ABC-10 ABC-12 ABC-40 ABC-41 ABC-42 ABC-50 ABC-51; do chain_left "$card" "a card that is left, $card"; done
  [ "$(curl_count)" = 4 ] || fail "asked Linear $(curl_count) times, not 4: once for the cards, three for the one start: $(curl_calls)"
  chain_started ABC-20 abc-20-shared-team 'a card of a team another space lists too'
  [ ! -e "$P/other/tasks" ] || fail "started a card in the space that was not named: $(ls "$P/other/tasks")"
}

# The catch-up reads a card's blockers that are archived too, and judges
# each by its status, as one that is not archived: ABC-12 is blocked by
# ABC-1, done, and ABC-4, canceled, both archived, so `task ready` does not
# start it, and says that ABC-4 still blocks it. Linear is asked once, for
# the cards that wait, which costs no more than Linear lets one question
# cost. Before this change Linear left both out of ABC-12's blockers, and
# `task ready` started it.
case_task_ready_holds_a_card_whose_canceled_blocker_is_archived() {
  local by='{"ABC-1":"Done","ABC-4":"Canceled"}' cost
  STARTS=()
  archived_start ABC-12 'Held card' "$by" ABC-1 ABC-4
  ready_demo "$(archived_in "$(waiting_page "[$(waiting_card ABC-12 Todo "$by")]")" ABC-1 ABC-4)" "${STARTS[@]}"
  linear_hides_archived
  # The store, so that a start would be counted.
  records_store demo
  ready demo
  [ "$READY_CODE" = 0 ] || fail "exited $READY_CODE: $READY_ALL"
  [ "$READY_OUT" = 'ABC-12 was not started: ABC-4, in Canceled, still blocks it' ] ||
    fail "did not say the canceled, archived card still blocks ABC-12: $READY_OUT"
  chain_left ABC-12 'a card a canceled, archived card holds, at the catch-up'
  [ "$(curl_count)" = 1 ] || fail "asked Linear $(curl_count) times, not once for the cards that wait: $(curl_calls)"
  cost=$(sent_body 1 | question_cost) || fail "could not count what the question for the cards that wait costs: $(sent_body 1)"
  [ "${cost:-10001}" -le 10000 ] || fail "the question for the cards that wait costs $cost points, more than the 10,000 Linear lets one cost"
}

# The questions that asked Linear for the cards of a team with a map that
# wait, by their team and numbers, a line each.
named_asked() { curl_calls | grep -F 'query($filter: IssueFilter, $first: Int, $after: String)' || true; }
# The filter of the question for the cards of a team with a map that wait:
# the open cards of the teams with a map, $1, a JSON list, that are the cards
# of the team $2 with the numbers $3, a JSON list, or their sub-issues, each
# team's key and numbers an and of their own.
#   named_filter <the teams with a map> <team> <numbers>
named_filter() {
  jq -cn --argjson mapped "$1" --arg team "$2" --argjson numbers "$3" '
    {or: [{and: [{team: {key: {eq: $team}}}, {number: {in: $numbers}}]}]} as $named
    | {and: [{team: {key: {in: $mapped}}}, {state: {type: {in: ["triage", "backlog", "unstarted", "started"]}}},
        {or: [$named, {parent: $named}]}]}'
}

# With ABC mapping approved to leave, `task ready` asks Linear for the cards
# whose approval the store has in the space and whose start it has not, by
# their numbers, in place of ABC's cards in a not-started status: ABC-6,
# still in Backlog, where its team's map left it, starts, and ABC-7 waits for
# the card that blocks it. ABC-8, whose start is recorded, is asked for no
# more. Neither is ABC-9, whose approval was of an earlier write-up, before
# `task new` began another, nor ABC-10, whose approval is recorded in another
# space. ABC-5, in Todo with a Specification and a Plan, has no approval
# recorded, so it is not asked for, and should Linear's answer hold it all
# the same, it is not started, and its line says that it is not approved. A
# second run asks for ABC-7 alone, and starts ABC-6 no second time, though
# Linear still has it where it was. Before this change it asked for the
# cards in a not-started status, so ABC-6 never started and ABC-5 did.
case_task_ready_goes_by_the_records_in_a_team_with_a_map() {
  local card done='{"ABC-4":"Done"}'
  STARTS=()
  start_answers ABC-6 'Left in backlog' "$done"
  ready_demo "$(waiting_page "[$(waiting_card ABC-5 Todo "$done"), $(waiting_card ABC-6 Backlog "$done"),
    $(waiting_card ABC-7 Backlog '{"ABC-2":"In Review"}')]")" "${STARTS[@]}"
  team_map ABC approved leave
  for card in ABC-6 ABC-7 ABC-8; do approval_recorded "$card"; done
  start_recorded ABC-8
  approval_recorded ABC-9
  run_begun ABC-9
  approval_recorded ABC-10 other
  [ "$(curl_count)" = 0 ] || fail "asked Linear before task ready ran: $(curl_calls)"
  ready demo
  [ "$READY_CODE" = 0 ] || fail "exited $READY_CODE: $READY_ALL"
  [ "$READY_OUT" = "ABC-5 was not started: it is in Todo, but no approval of it is recorded, and its team, ABC, has a map, so it is not approved yet
ABC-6 was started
ABC-7 was not started: ABC-2, in In Review, still blocks it" ] || fail "did not say what became of each card, by the records: $READY_OUT"
  chain_started ABC-6 abc-6-left-in-backlog 'an approved card its map left in Backlog'
  chain_left ABC-5 'a card in Todo with no approval recorded'
  chain_left ABC-7 'an approved card another card still blocks'
  [ -z "$(waiting_asked)" ] || fail "asked for the cards of ABC in a not-started status: $(waiting_asked)"
  [ "$(named_asked | grep -c '')" = 1 ] || fail "did not ask once for the cards of ABC that wait, by number: $(curl_calls)"
  [ "$(sent_body 1 | jq -c .variables)" = "{\"filter\":$(named_filter '["ABC"]' ABC '[6,7]'),\"first\":20,\"after\":null}" ] ||
    fail "the first question was not for ABC-6 and ABC-7 alone, in any open status: $(curl_calls | head -n 1)"
  [ "$(curl_count)" = 4 ] || fail "asked Linear $(curl_count) times, not 4: once for the cards, three for the start: $(curl_calls)"
  ready_answers "$(waiting_page "[$(waiting_card ABC-6 Backlog "$done"), $(waiting_card ABC-7 Backlog '{"ABC-2":"In Review"}')]")"
  ready demo
  [ "$READY_CODE" = 0 ] || fail "exited $READY_CODE the second time: $READY_ALL"
  [ "$READY_OUT" = 'ABC-7 was not started: ABC-2, in In Review, still blocks it' ] ||
    fail "did not leave the card that has started out, the second time: $READY_OUT"
  [ "$(sent_body 1 | jq -c .variables.filter)" = "$(named_filter '["ABC"]' ABC '[7]')" ] ||
    fail "the second run did not ask for ABC-7 alone: $(curl_calls | head -n 1)"
  [ "$(curl_count)" = 1 ] || fail "asked Linear $(curl_count) times the second time, not once: $(curl_calls)"
  [ "$(start_rows ABC-6)" = 1 ] || fail "ABC-6 has $(start_rows ABC-6) start rows, not one"
}

# A sliced card of a team with a map comes with its slices, each of which
# waits in its own right, approved as the card it was sliced from is: with
# ABC-30 approved, its slice ABC-31 starts, once, and ABC-32 waits for it.
# With no approved card waiting, Linear is asked nothing, and `task ready`
# says that none waits. In a space with a team that has a map and one that
# has none, each is asked for its own way: XYZ's cards by their status, and
# ABC's by their numbers.
case_task_ready_asks_for_each_team_its_own_way() {
  local done='{"ABC-4":"Done"}'
  ready_demo
  team_map ABC written-up Todo
  ready demo
  [ "$READY_CODE" = 0 ] || fail "exited $READY_CODE with no card approved: $READY_ALL"
  [ "$READY_OUT" = "No card of 'demo' waits to start." ] || fail "did not say that no card waits: $READY_OUT"
  [ "$(curl_count)" = 0 ] || fail "asked Linear with no approved card waiting: $(curl_calls)"
  STARTS=()
  start_answers XYZ-5 'Other team' ''
  start_answers ABC-31 'First part' '' ABC-30 "$done"
  space_team_made demo ABC XYZ
  ready_answers "$(waiting_page "[$(waiting_card XYZ-5 Todo)]")" \
    "$(waiting_page "[$(waiting_card ABC-30 Todo "$done" both '' '' '[["ABC-31","Todo","both",1],["ABC-32","Todo","both",2]]'),
      $(waiting_card ABC-31 Todo '' both ABC-30 "$done"), $(waiting_card ABC-32 Todo '{"ABC-31":"Todo"}' both ABC-30 "$done")]")" \
    "${STARTS[@]}"
  approval_recorded ABC-30
  ready demo
  [ "$READY_CODE" = 0 ] || fail "exited $READY_CODE: $READY_ALL"
  [ "$READY_OUT" = "XYZ-5 was started
ABC-31 was started, a slice of ABC-30
ABC-32 was not started: ABC-31, in Todo, still blocks it" ] || fail "did not say what became of each team's cards: $READY_OUT"
  case $(curl_calls | sed -n 1p) in
    *'"variables":{"teams":["XYZ"],"types":["unstarted"],"first":20,"after":null}'*) ;;
    *) fail "did not ask first for the cards of XYZ, which has no map, by their status: $(curl_calls | sed -n 1p)" ;;
  esac
  [ "$(sent_body 2 | jq -c .variables.filter)" = "$(named_filter '["ABC"]' ABC '[30]')" ] ||
    fail "did not ask next for ABC-30, with its slices, by its number: $(curl_calls | sed -n 2p)"
  [ "$(curl_count)" = 8 ] || fail "asked Linear $(curl_count) times, not 8: once for each team, three for each start: $(curl_calls)"
  [ "$(start_rows ABC-31)" = 1 ] || fail "ABC-31 has $(start_rows ABC-31) start rows, not one"
  [ "$(start_rows ABC-32)" = 0 ] || fail "started ABC-32, which ABC-31 still blocks"
}

# In a team with a map, the question for the cards that wait gets only the
# approved cards it names and their sub-issues, as Linear reads its filter
# (linear_reads_filters): with ABC and XYZ mapped, and ABC-6 approved,
# Linear has these open cards of the two teams: XYZ-6, which has ABC-6's
# number, ABC-5, which is not approved, ABC-6, its slice ABC-40, and ABC-41,
# a slice of ABC-9, which is not approved either. `task ready` reads ABC-6
# and ABC-40 alone: ABC-40 starts, a slice of ABC-6, and its lines name no
# other card. The question costs no more than Linear lets one cost. Before
# this change ABC's key and numbers were one item of the filter's or, which
# Linear joins with or, so it answered with every open card of ABC and every
# card of XYZ numbered 6, and `task ready` gave a line to each of XYZ-6,
# ABC-5 and ABC-41.
case_task_ready_reads_only_the_approved_cards_in_a_team_with_a_map() {
  local done='{"ABC-4":"Done"}' card cost
  STARTS=()
  start_answers ABC-40 'First part' '' ABC-6 "$done"
  ready_demo "$(waiting_page "[$(waiting_card XYZ-6 Todo), $(waiting_card ABC-5 Todo "$done"),
    $(waiting_card ABC-6 Todo "$done" both '' '' '[["ABC-40","Todo","both",1]]'),
    $(waiting_card ABC-40 Todo '' both ABC-6 "$done"), $(waiting_card ABC-41 Todo '' both ABC-9)]")" "${STARTS[@]}"
  linear_reads_filters
  space_team_made demo ABC XYZ
  team_map ABC approved leave
  team_map XYZ approved leave
  approval_recorded ABC-6
  ready demo
  [ "$READY_CODE" = 0 ] || fail "exited $READY_CODE: $READY_ALL"
  [ "$READY_OUT" = 'ABC-40 was started, a slice of ABC-6' ] || fail "did not read ABC-6 and ABC-40 alone: $READY_OUT"
  [ "$(named_asked | grep -c '')" = 1 ] || fail "did not ask once for the cards of ABC that wait: $(curl_calls)"
  [ "$(sent_body 1 | jq -c .variables.filter)" = "$(named_filter '["ABC","XYZ"]' ABC '[6]')" ] ||
    fail "did not ask for ABC-6, with its sub-issues, in the teams with a map: $(curl_calls | head -n 1)"
  [ "$(judged_cards 1)" = '["ABC-40","ABC-6"]' ] || fail "Linear did not answer with ABC-6 and ABC-40 alone: $(judged_cards 1)"
  cost=$(sent_body 1 | question_cost) || fail "could not count what the question for the cards that wait costs: $(sent_body 1)"
  [ "${cost:-10001}" -le 10000 ] || fail "the question for the cards that wait costs $cost points, more than the 10,000 Linear lets one cost"
  chain_started ABC-40 abc-40-first-part 'the slice of an approved card in a team with a map'
  for card in XYZ-6 ABC-5 ABC-41; do chain_left "$card" 'a card the question did not name'; done
}

# When a team's map cannot be read, `task ready` cannot tell which cards are
# approved: it stops before Linear is asked anything, saying what is wrong
# with the file, and starts no card, not even ABC-5, whose approval is
# recorded.
case_task_ready_stops_when_a_map_cannot_be_read() {
  ready_demo "$(waiting_page "[$(waiting_card ABC-5 Todo)]")"
  team_map ABC approved leave
  approval_recorded ABC-5
  jq '.teams.ABC.moves.approved = 5' "$HOME/.config/ocnus/settings.json" > "$TMP/settings.new" &&
    mv "$TMP/settings.new" "$HOME/.config/ocnus/settings.json" || fail "could not break the map"
  ready demo
  [ "$READY_CODE" != 0 ] || fail "exited zero with a map it cannot read: $READY_ALL"
  case $READY_ALL in
    *"settings.json is not valid settings: its \"teams\" maps ABC's approved to 5, which is not the name of a status or leave"*) ;;
    *) fail "did not say what is wrong with the map: $READY_ALL" ;;
  esac
  [ "$(curl_count)" = 0 ] || fail "asked Linear with a map it cannot read: $(curl_calls)"
  chain_left ABC-5 'a card of a team whose map cannot be read'
}

# The cards that wait come a page at a time, and every page is read before
# any card is judged: a card on the second page starts as one on the first
# does. With no card waiting, it says so and starts nothing.
case_task_ready_reads_every_page() {
  STARTS=()
  start_answers ABC-5 'Next slice' ''
  start_answers ABC-6 'Later page' ''
  ready_demo "$(waiting_page "[$(waiting_card ABC-5 Todo)]" cursor-1)" "$(waiting_page "[$(waiting_card ABC-6 Todo)]")" "${STARTS[@]}"
  ready demo
  [ "$READY_CODE" = 0 ] || fail "exited $READY_CODE: $READY_ALL"
  [ "$READY_OUT" = "ABC-5 was started"$'\n'"ABC-6 was started" ] || fail "did not start the card of each page: $READY_OUT"
  [ "$(waiting_asked | grep -c '')" = 2 ] || fail "did not ask for two pages: $(curl_calls)"
  case $(waiting_asked | sed -n 2p) in *'"after":"cursor-1"'*) ;; *) fail "the second page did not start where the first ended: $(waiting_asked)" ;; esac
  case $(curl_calls | sed -n 2p) in *'query($teams'*) ;; *) fail "started a card before every page was read: $(curl_calls)" ;; esac

  ready_answers "$(waiting_page '[]')"
  ready demo
  [ "$READY_CODE" = 0 ] || fail "exited $READY_CODE with no card waiting: $READY_ALL"
  [ "$READY_OUT" = "No card of 'demo' waits to start." ] || fail "did not say no card waits: $READY_OUT"
  [ "$(curl_count)" = 1 ] || fail "asked Linear $(curl_count) times with no card waiting"
}

# A card that is ready and cannot be started is named with why, the others
# still start, and `task ready` exits non-zero. A card `task start` holds is
# not one that failed. It starts the cards with the chain off too: the human
# ran it.
case_task_ready_says_when_a_start_stops() {
  STARTS=("$(blocked_card_answer ABC-5 'Next slice' feat Todo '')")
  start_answers ABC-6 'Another slice' ''
  ready_demo "$(waiting_page "[$(waiting_card ABC-5 Todo), $(waiting_card ABC-6 Todo)]")" "${STARTS[@]}"
  git -C "$API" branch feat/abc-5-next-slice main
  "$E" chain off >/dev/null || fail "chain off exited non-zero"
  ready demo
  [ "$READY_CODE" = 1 ] || fail "exited $READY_CODE, not 1, when a start stopped: $READY_ALL"
  case $READY_OUT in
    "ABC-5 was not started: task start stopped: branch 'feat/abc-5-next-slice' already exists in"*$'\n'"ABC-6 was started") ;;
    *) fail "did not say which start stopped and which card started: $READY_OUT" ;;
  esac
  chain_started ABC-6 abc-6-another-slice 'the card after a start that stopped, with the chain off'

  git -C "$API" branch -D feat/abc-5-next-slice >/dev/null
  ready_answers "$(waiting_page "[$(waiting_card ABC-5 Todo)]")" \
    "$(blocked_card_answer ABC-5 'Next slice' feat Todo '{"ABC-4":"In Progress"}')"
  ready demo
  [ "$READY_CODE" = 0 ] || fail "exited $READY_CODE for a card task start held: $READY_ALL"
  [ "$READY_OUT" = 'ABC-5 was not started: ABC-4, in In Progress, blocks ABC-5' ] || fail "did not name what holds the card: $READY_OUT"
  chain_left ABC-5 'a card task start holds'
}

# What it needs is checked before anything is started, and each lack is said:
# a space, and only a space, a Linear team for it, a Linear key, a Linear
# that answers, and herdr-core, which is asked for before Linear is.
case_task_ready_says_what_it_lacks() {
  local out
  ready_demo "$(waiting_page "[$(waiting_card ABC-5 Todo)]")"
  out=$("$E" task ready 2>&1) && fail "exited zero with no space: $out"
  case $out in *'which space?'*) ;; *) fail "did not ask which space: $out" ;; esac
  out=$("$E" task ready nowhere 2>&1) && fail "exited zero for a space that is not there: $out"
  case $out in *"no space called 'nowhere'"*) ;; *) fail "did not say there is no such space: $out" ;; esac
  out=$("$E" task ready demo ABC-5 2>&1) && fail "exited zero with a card after the space: $out"
  case $out in *'usage: ocnus task ready <space>'*) ;; *) fail "did not give the usage: $out" ;; esac
  [ "$(curl_count)" = 0 ] || fail "asked Linear before the arguments were checked: $(curl_calls)"

  : > "$TMP/core-stopped"
  printf '#!/usr/bin/env bash\necho "$*" >> "%s"\ncase $1 in server) echo "hc: no server" >&2; exit 1 ;; esac\n' "$TMP/hc-calls.log" | stand_in "$TMP/bin/hc"
  out=$("$E" task ready demo 2>&1) && fail "exited zero with herdr-core stopped: $out"
  case $out in *'herdr-core is not running'*) ;; *) fail "did not say herdr-core is not running: $out" ;; esac
  [ "$(curl_count)" = 0 ] || fail "asked Linear with herdr-core stopped: $(curl_calls)"
  rm -f "$TMP/core-stopped"
  stub_core

  linear_gone_from 1
  out=$("$E" task ready demo 2>&1) && fail "exited zero with Linear out of reach: $out"
  case $out in *'Linear'*) ;; *) fail "did not say Linear could not be asked: $out" ;; esac
  [ ! -e "$T" ] || fail "started a card with Linear out of reach: $(ls "$T")"

  ready_answers '{"data":{"viewer":{"id":"u1"}}}'
  out=$("$E" task ready demo 2>&1) && fail "exited zero for an answer that is not about cards: $out"
  case $out in *"Linear's answer was not one ocnus can read"*) ;; *) fail "did not say the answer could not be read: $out" ;; esac

  ready_answers "$(waiting_page "[$(waiting_card ABC-5 Todo)]")"
  out=$(LINEAR_API_KEY='' "$E" task ready demo 2>&1) && fail "exited zero with no key saved: $out"
  case $out in *'no Linear key is saved'*) ;; *) fail "did not say no key is saved: $out" ;; esac
  [ "$(curl_count)" = 0 ] || fail "asked Linear with no key saved: $(curl_calls)"

  rm -f "$P/demo/teams"
  out=$("$E" task ready demo 2>&1) && fail "exited zero for a space with no team: $out"
  case $out in *"space 'demo' has no Linear team, so there are no cards to start. Set it with: ocnus space team demo <team key>"*) ;; *) fail "did not say how to set the team: $out" ;; esac
  [ "$(curl_count)" = 0 ] || fail "asked Linear for a space with no team: $(curl_calls)"
}

# --- tasks: the watch's catch-up --------------------------------------------

# ABC-1's task waits on its pull request, which is still open, in the space
# demo, whose team is ABC, and Linear answers what is given: the cards that
# wait, then what each start asks. Herdr has been asked nothing since ABC-1's
# own start (herdr_afresh).
catch_up_demo() {
  merges_demo api
  space_team_made demo ABC
  catch_up_answers "$@"
  herdr_afresh
}
catch_up_answers() {
  gh_reset
  gh_answers api "$(pr_answer OPEN "$API_PR" 60)"
  ready_answers "$@"
}
# When the watch's last catch-up began, as it noted it, or nothing.
ready_noted() { cat "$HOME/.config/ocnus/merges/.ready" 2>/dev/null || true; }

# Each pass of the watch looks for ready cards once its last look is half an
# hour old, and not before, so Linear is asked once for each space each half
# hour and not each minute. It starts a card whose blocker was closed with no
# merge to see, and notes when it looked, so the next pass does not look
# again. With no note, as on a machine that has never looked, it looks. A
# card it leaves is said in the watch's terminal, and nothing is recorded for
# it, or said on it in Linear, whatever holds it: only a merge tells the
# human about a card, so that a card that waits is not told the same every
# half hour.
case_task_merges_looks_for_ready_cards_each_half_hour() {
  STARTS=()
  start_answers ABC-5 'Next slice' '{"ABC-4":"Done"}'
  catch_up_demo "$(waiting_page "[$(waiting_card ABC-5 Todo '{"ABC-4":"Done"}'),
    $(waiting_card ABC-6 Todo '{"ABC-2":"In Progress"}'), $(waiting_card ABC-7 Todo '{"ABC-3":"Canceled"}')]")" "${STARTS[@]}"
  local before
  before=$(abc1_rows)
  ready_ran 1740
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "exited $MERGES_CODE: $MERGES_OUT"
  [ "$(curl_count)" = 0 ] || fail "asked Linear 29 minutes after the last look: $(curl_calls)"
  chain_left ABC-5 'a ready card, 29 minutes after the last look'

  ready_ran 1800
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "exited $MERGES_CODE: $MERGES_OUT"
  [ "$(waiting_asked | grep -c '')" = 1 ] || fail "did not ask once for the cards that wait, half an hour after the last look: $(curl_calls)"
  chain_started ABC-5 abc-5-next-slice 'a ready card, half an hour after the last look'
  chain_left ABC-6 'a card that is still blocked'
  chain_left ABC-7 'a card a canceled card holds'
  case $MERGES_OUT in
    *"Looking for the cards of 'demo' that are ready to start"*'ABC-5 was started'*'ABC-6 was not started: ABC-2, in In Progress, still blocks it'*'ABC-7 was not started: ABC-3, in Canceled, still blocks it'*) ;;
    *) fail "the watch did not say what it found: $MERGES_OUT" ;;
  esac
  [ $(($(date +%s) - $(ready_noted))) -lt 60 ] || fail "did not note when it looked: '$(ready_noted)'"
  [ "$(store_q "select count(*) from handoffs where card in ('ABC-6', 'ABC-7')")" = 0 ] || fail "recorded something for a card it left"
  [ -z "$(comments_sent)" ] || fail "the watch's look commented on a card it left: $(comments_sent)"
  [ "$(abc1_rows)" = "$before" ] || fail "a pass that looked for ready cards recorded something for the card that waits: $(abc1_rows)"

  catch_up_answers "$(waiting_page '[]')"
  merges --once
  [ "$(curl_count)" = 0 ] || fail "asked Linear again in the pass after it looked: $(curl_calls)"

  rm -f "$HOME/.config/ocnus/merges/.ready"
  merges --once
  [ "$(waiting_asked | grep -c '')" = 1 ] || fail "did not look with no note of a last look: $(curl_calls)"
  [ -n "$(ready_noted)" ] || fail "did not note its first look"
  printf 'soon\n' > "$HOME/.config/ocnus/merges/.ready"
  catch_up_answers "$(waiting_page '[]')"
  merges --once
  [ "$(waiting_asked | grep -c '')" = 1 ] || fail "did not look with a note it cannot read: $(curl_calls)"
}

# A look that Linear's rate limit stops is due again at the limit's reset,
# not half an hour after it began: the watch notes it as begun half an hour
# before the reset. Until the reset it asks Linear nothing, though that note
# is in the future, as it is for a reset more than half an hour away. Once
# the reset has passed, the next pass looks and starts the ready card it
# missed, with no restart.
case_task_merges_looks_again_once_linears_rate_limit_resets() {
  STARTS=()
  start_answers ABC-5 'Next slice' '{"ABC-4":"Done"}'
  local reset
  reset=$(( $(date +%s) + 2400 ))
  catch_up_demo '{"errors":[{"message":"Rate limit exceeded. Only 2500 requests are allowed per 1 hour.","extensions":{"code":"RATELIMITED"}}]}'
  linear_status_at 1 400
  linear_headers_at 1 'x-ratelimit-requests-remaining: 0' "x-ratelimit-requests-reset: ${reset}000"
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "exited $MERGES_CODE: $MERGES_OUT"
  case $MERGES_OUT in *"Linear's rate limit was reached, and it resets at"*) ;; *) fail "the watch did not say the limit: $MERGES_OUT" ;; esac
  [ "$(ready_noted)" = $((reset - 1800)) ] || fail "did not note the look as due at the reset, $((reset - 1800)): '$(ready_noted)'"

  catch_up_answers "$(waiting_page "[$(waiting_card ABC-5 Todo '{"ABC-4":"Done"}')]")" "${STARTS[@]}"
  merges --once
  [ "$(curl_count)" = 0 ] || fail "asked Linear before the limit reset: $(curl_calls)"
  chain_left ABC-5 'a ready card, before the limit reset'

  # The reset has passed, and the note is as the pass left it, half an hour
  # before the reset.
  reset=$(( $(date +%s) - 1 ))
  linear_limited "$reset"
  printf '%s\n' $((reset - 1800)) > "$HOME/.config/ocnus/merges/.ready"
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "exited $MERGES_CODE after the reset: $MERGES_OUT"
  [ "$(waiting_asked | grep -c '')" = 1 ] || fail "did not look for the cards that wait once the limit reset: $(curl_calls)"
  chain_started ABC-5 abc-5-next-slice 'a ready card, once the limit reset'
}

# The watch looks for ready cards with no card waiting on its merge too:
# then nothing else needs it, so `task merges --wake`, which launchd runs
# every minute, starts it once a look is due, and it ends when it has
# looked. A wake starts nothing for it while the last look is under half an
# hour old, with the chain off, with no Linear key saved, or with no space
# that has a team. Before this change a wake started the watch only while a
# card waited on its merge.
case_task_merges_wake_starts_the_watch_for_a_look_that_is_due() {
  STARTS=()
  start_answers ABC-5 'Next slice' '{"ABC-4":"Done"}'
  watch_demo api
  space_team_made demo ABC
  herdr_afresh
  ready_answers "$(waiting_page "[$(waiting_card ABC-5 Todo '{"ABC-4":"Done"}')]")" "${STARTS[@]}"
  local out
  wake() {
    hc_forget
    out=$("$E" task merges --wake 2>&1) || fail "$1: exited non-zero: $out"
    [ -z "$out" ] || fail "$1: said something: $out"
  }
  wake 'a look that is due'
  [ "$(merges_runs | grep -c '')" = 1 ] || fail "did not start the watch for a look that is due: $(hc_calls)"
  [ "$(hc_run_argv)" = "$(merges_run_want | jq -c '.[(index("--") + 1):]')" ] || fail "the watch does not run task merges: $(hc_run_argv)"
  [ "$(curl_count)" = 0 ] || fail "a wake asked Linear itself: $(curl_calls)"

  merges
  [ "$MERGES_CODE" = 0 ] || fail "exited $MERGES_CODE: $MERGES_OUT"
  chain_started ABC-5 abc-5-next-slice 'a ready card, with no card waiting on its merge'
  [ -z "$(sleeps)" ] || fail "the watch went on after its look with no card waiting: slept '$(sleeps)'"
  [ "$(gh_count)" = 0 ] || fail "asked GitHub with no card waiting: $(gh_calls)"
  [ ! -e "$HOME/.config/ocnus/merges/.alive" ] || fail "noted a pass with no card waiting, so status would show a watch"
  [ -n "$(ready_noted)" ] || fail "did not note when it looked"

  wake 'a look made just now'
  [ -z "$(merges_runs)" ] || fail "started the watch again right after its look: $(merges_runs)"
  ready_ran 1740
  wake 'a look 29 minutes old'
  [ -z "$(merges_runs)" ] || fail "started the watch 29 minutes after its look: $(merges_runs)"
  ready_ran 1800
  wake 'a look half an hour old'
  [ "$(merges_runs | grep -c '')" = 1 ] || fail "did not start the watch half an hour after its look: $(hc_calls)"

  "$E" chain off >/dev/null || fail "chain off exited non-zero"
  wake 'the chain off'
  [ -z "$(merges_runs)" ] || fail "started the watch for a look with the chain off: $(merges_runs)"
  ready_answers "$(waiting_page "[$(waiting_card ABC-6 Todo)]")"
  merges --once
  [ "$(curl_count)" = 0 ] || fail "the watch looked for ready cards with the chain off: $(curl_calls)"
  "$E" chain on >/dev/null || fail "chain on exited non-zero"

  out=$(LINEAR_API_KEY='' "$E" task merges --wake 2>&1) || fail "exited non-zero with no key saved: $out"
  hc_forget
  LINEAR_API_KEY='' "$E" task merges --wake >/dev/null 2>&1
  [ -z "$(merges_runs)" ] || fail "started the watch for a look with no Linear key saved: $(merges_runs)"
  LINEAR_API_KEY='' "$E" task merges --once >/dev/null 2>&1 || fail "the watch exited non-zero with no key saved"
  [ "$(curl_count)" = 0 ] || fail "the watch looked for ready cards with no key saved: $(curl_calls)"

  rm -f "$P/demo/teams"
  wake 'no space with a team'
  [ -z "$(merges_runs)" ] || fail "started the watch for a look with no team in any space: $(merges_runs)"
  merges --once
  [ "$(curl_count)" = 0 ] || fail "the watch looked for ready cards with no team in any space: $(curl_calls)"
}

# The watch looks in every space that has a team, and asks Linear once for
# each. It names no space of its own, so it starts no card whose team more
# than one space lists, and says so. Linear out of reach for one space does
# not stop the look in the next, or the pass.
case_task_merges_looks_in_every_space() {
  STARTS=()
  start_answers XYZ-5 'Elsewhere' ''
  catch_up_demo "$(waiting_page "[$(waiting_card ABC-5 Todo), $(waiting_card QRS-5 Todo)]")" \
    "$(waiting_page "[$(waiting_card XYZ-5 Todo), $(waiting_card QRS-6 Todo)]")" "${STARTS[@]}"
  make_git_repo "$HOME/Dev/web"
  space_made other && space_repo_made other "$HOME/Dev/web" &&
    space_team_made other XYZ QRS
  space_team_made demo ABC QRS
  space_made empty
  linear_status_at 1 500
  ready_ran 3600
  local before
  before=$(abc1_rows)
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "exited $MERGES_CODE: $MERGES_OUT"
  [ "$(waiting_asked | grep -c '')" = 2 ] || fail "did not ask once for each space that has a team: $(curl_calls)"
  case $(waiting_asked | sed -n 1p) in *'"teams":["ABC","QRS"]'*) ;; *) fail "did not ask for demo's teams first: $(waiting_asked)" ;; esac
  case $(waiting_asked | sed -n 2p) in *'"teams":["XYZ","QRS"]'*) ;; *) fail "did not ask for other's teams: $(waiting_asked)" ;; esac
  chain_left ABC-5 'a card of a space Linear did not answer for'
  chain_started XYZ-5 xyz-5-elsewhere 'a card of the next space' other web
  chain_left QRS-6 'a card of a team two spaces list'
  case $MERGES_OUT in
    *"QRS-6 was not started: its team, QRS, is in the teams of more than one space (demo, other), so ocnus cannot tell which one to start it in"*) ;;
    *) fail "did not say why a card of a team two spaces list was left: $MERGES_OUT" ;;
  esac
  case $MERGES_OUT in *"Looking for the cards of 'empty'"*) fail "looked in a space with no team: $MERGES_OUT" ;; esac
  [ "$(abc1_rows)" = "$before" ] || fail "a pass that looked in every space recorded something for the card that waits: $(abc1_rows)"
}

# --- tasks: the chain and a card held from its approval ---------------------

# `task ready` on mac-a, with a key and a store, for the space demo, whose
# team is ABC, with ABC-32 waiting to start, a slice of ABC-30 that is
# ready: the stand-in Linear keeps attachments (stub_linear_holder), and
# answers the list of cards that wait, then, for a start of ABC-32, what
# start_answers put in STARTS, each at the call it comes at, between the
# questions about its attachment. Leaves ABC-32's attachment for the case.
held_ready() {
  ready_demo "$(waiting_page "[$(waiting_card ABC-32 Todo '{"ABC-31":"Done"}' both ABC-30 '{"ABC-4":"Done"}')]")"
  # The store, before the machine has a name, so that making it asks nothing.
  records_store demo
  machine_named mac-a
  stub_linear_holder
  # Call 2 asks who holds ABC-32, and 4, task start's own check, again.
  [ "${#STARTS[@]}" = 0 ] || {
    printf '%s\n' "${STARTS[0]}" > "$TMP/linear/3.json"
    printf '%s\n' "${STARTS[1]}" > "$TMP/linear/5.json"
    printf '%s\n' "${STARTS[2]}" > "$TMP/linear/6.json"
  }
}

# A slice that mac-b approved, which mac-b holds from its approval with an
# empty log (b_approval), is mac-b's to start: `task ready` on mac-a leaves
# it, saying that mac-b approved it, with no task, no tab and no change in
# Linear, after asking only for the cards that wait and who holds it. Before
# this card, its approval wrote no attachment on a slice, so any machine's
# catch-up started it.
case_task_ready_leaves_a_slice_another_machine_approved() {
  STARTS=()
  held_ready
  b_approval > "$TMP/linear/attachment-ABC-32.json"
  ready demo
  [ "$READY_CODE" = 0 ] || fail "exited $READY_CODE: $READY_ALL"
  [ "$READY_OUT" = "ABC-32 was not started: $(approved_says ABC-32)" ] ||
    fail "did not say mac-b approved ABC-32: $READY_OUT"
  chain_left ABC-32 'a slice mac-b approved'
  [ "$(curl_count)" = 2 ] || fail "asked Linear more than for the cards and who holds ABC-32: $(curl_calls)"
  [ -z "$(attachments_sent)" ] || fail "wrote in Linear: $(attachments_sent)"
  [ "$(cat "$TMP/linear/attachment-ABC-32.json")" = "$(b_approval)" ] || fail "changed mac-b's attachment"
}

# A slice mac-a released with the card it was sliced from, ABC-30, as a
# handover of ABC-30 releases each (holder_release), is left alone on
# mac-a: `task ready` there leaves it, saying it was released and how to
# pick ABC-30 up, with no task, no tab and no change in Linear, after asking
# only for the cards that wait and who holds it.
case_task_ready_leaves_a_slice_this_machine_released() {
  STARTS=()
  held_ready
  b_approval | jq -c '.machine = "mac-a" | .released = true | .parent = "ABC-30"' > "$TMP/linear/attachment-ABC-32.json"
  ready demo
  [ "$READY_CODE" = 0 ] || fail "exited $READY_CODE: $READY_ALL"
  [ "$READY_OUT" = 'ABC-32 was not started: ABC-32 is released by mac-a in Linear, with ABC-30, the card it was sliced from, for another machine to pick up, so this machine leaves it alone until ABC-30 is picked up here again, with: ocnus task pickup demo ABC-30.' ] ||
    fail "did not say mac-a released ABC-32: $READY_OUT"
  chain_left ABC-32 'a slice mac-a released'
  [ "$(curl_count)" = 2 ] || fail "asked Linear more than for the cards and who holds ABC-32: $(curl_calls)"
  [ -z "$(attachments_sent)" ] || fail "wrote in Linear: $(attachments_sent)"
}

# A slice that mac-a holds from its approval, with an empty log, as its
# approval here holds it (holder_approve), is mac-a's to start: `task ready`
# on mac-a starts it, and its start row holds it in Linear with mac-a's log.
case_task_ready_starts_a_slice_it_holds_from_its_approval() {
  STARTS=()
  start_answers ABC-32 'Second part' '{"ABC-31":"Done"}' ABC-30 '{"ABC-4":"Done"}'
  held_ready
  b_approval | jq -c '.machine = "mac-a"' > "$TMP/linear/attachment-ABC-32.json"
  ready demo
  [ "$READY_CODE" = 0 ] || fail "exited $READY_CODE: $READY_ALL"
  [ "$READY_OUT" = 'ABC-32 was started' ] || fail "did not start the slice mac-a holds: $READY_OUT"
  chain_started ABC-32 abc-32-second-part 'a slice mac-a holds from its approval'
  [ "$(jq -c '[.machine, .step, .next, (.log | fromjson | map(.step))]' "$TMP/linear/attachment-ABC-32.json")" = \
    '["mac-a","start","refresh",["start"]]' ] ||
    fail "Linear does not have ABC-32 held by mac-a at its start: $(cat "$TMP/linear/attachment-ABC-32.json")"
}

# A slice with no attachment, as one approved by hand in Linear, or one
# whose approval could not hold it, starts on any machine, as before this
# card: `task ready` on mac-a, with a name and a key, starts it, and its
# start row holds it for mac-a.
case_task_ready_starts_a_slice_no_machine_holds() {
  STARTS=()
  start_answers ABC-32 'Second part' '{"ABC-31":"Done"}' ABC-30 '{"ABC-4":"Done"}'
  held_ready
  ready demo
  [ "$READY_CODE" = 0 ] || fail "exited $READY_CODE: $READY_ALL"
  [ "$READY_OUT" = 'ABC-32 was started' ] || fail "did not start the slice no machine holds: $READY_OUT"
  chain_started ABC-32 abc-32-second-part 'a slice no machine holds'
  [ "$(jq -c '[.machine, .step]' "$TMP/linear/attachment-ABC-32.json")" = '["mac-a","start"]' ] ||
    fail "the start did not hold ABC-32 for mac-a: $(cat "$TMP/linear/attachment-ABC-32.json" 2>&1)"
}

# A merge on mac-a that frees a slice mac-b approved leaves the slice to
# mac-b, and the merge's flags say so, as the watch does. The pass asks who
# holds the card that waits on its merge first, then the merge brings ABC-1's
# attachment up to date, then the move and the chain's question, as
# chain_demo answers them, then who holds ABC-32.
case_task_merges_leaves_a_slice_another_machine_approved() {
  chain_demo "$(blocks_answer ABC-1 Done "[$(waiting_card ABC-30 Todo '{"ABC-1":"Done"}' both '' '' \
    '[["ABC-32","Todo","both",2],["ABC-31","Done","both",1]]')]")"
  machine_named mac-a
  stub_linear_holder
  # chain_demo's answers, four calls later: call 1 asks who holds ABC-1,
  # and the merge's read and write of its attachment, and its look for a
  # Machine label to take off, take three more (holder_sync).
  mv "$TMP/linear/3.json" "$TMP/linear/7.json"
  mv "$TMP/linear/2.json" "$TMP/linear/6.json"
  mv "$TMP/linear/1.json" "$TMP/linear/5.json"
  b_approval > "$TMP/linear/attachment-ABC-32.json"
  chain_pass 'a merge that frees a slice mac-b approved'
  chain_left ABC-30 'a sliced card'
  chain_left ABC-32 'a slice mac-b approved'
  flag_says "ABC-32 was not started: $(approved_says ABC-32)"
  [ "$(merged_flags)" = "ABC-32 was not started: $(approved_says ABC-32)" ] ||
    fail "the merge's flags say more than that mac-b approved ABC-32: $(merged_flags)"
  case $MERGES_OUT in *'could not ask Linear'*) fail "Linear was not asked as the case says: $MERGES_OUT" ;; esac
  [ "$(cat "$TMP/linear/attachment-ABC-32.json")" = "$(b_approval)" ] || fail "changed mac-b's attachment"
}
