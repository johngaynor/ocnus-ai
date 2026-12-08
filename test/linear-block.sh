# Tests for a card's blockers: recording them with `linear block`, and what
# the chain reads of the cards a merged card was blocking, with the comment
# the watch leaves on a card it could not start. No case reaches Linear: a
# stand-in curl answers from canned files (stub_linear, in
# helpers/linear.sh). Sourced by test/run.sh.

# What the Linear areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/linear.sh"

# --- recording blockers: linear block ---------------------------------------

# Each card is read first, the card and then each blocker, by its team and
# number. Then each blocker the card lacks is recorded, from the blocker to
# the card, and one it has already is skipped. A blocker given twice is
# recorded once, and a relation of another kind is not a blocker. Nothing is
# ever removed. A run again with every blocker there records nothing.
case_linear_block_records_each_blocker_the_card_lacks() {
  saved_key; stub_linear
  linear_answers "$(block_read ABC-122 ABC-120)" "$(block_read ABC-120)" "$(block_read XYZ-7)" "$(block_read ABC-121)" \
    "$(block_made XYZ-7 ABC-122)" "$(block_made ABC-121 ABC-122)"
  out=$("$E" linear block abc-122 ABC-120 xyz-7 ABC-121 XYZ-7) || fail "linear block exited non-zero: $out"
  [ "$(curl_count)" = 6 ] || fail "asked Linear $(curl_count) times, not 6: $(curl_calls)"
  got=$(for n in 1 2 3 4; do sent_body "$n" | jq -c '.variables'; done)
  want='{"team":"ABC","number":122}
{"team":"ABC","number":120}
{"team":"XYZ","number":7}
{"team":"ABC","number":121}'
  [ "$got" = "$want" ] || fail "did not read each card by its team and number: $got"
  got=$(sent_inputs issueRelationCreate)
  want='{"issueId":"uuid-XYZ-7","relatedIssueId":"uuid-ABC-122","type":"blocks"}
{"issueId":"uuid-ABC-121","relatedIssueId":"uuid-ABC-122","type":"blocks"}'
  [ "$got" = "$want" ] || fail "recorded the blockers: $got"
  ! grep -q issueRelationDelete <<<"$(curl_calls)" || fail "removed a relation: $(curl_calls)"
  ! grep -q issueRelationUpdate <<<"$(curl_calls)" || fail "changed a relation: $(curl_calls)"
  [ "$out" = 'ABC-122 is blocked by ABC-120 already
ABC-122 is now blocked by XYZ-7
ABC-122 is now blocked by ABC-121' ] || fail "did not say what it recorded: $out"
  fresh_answers "$(block_read ABC-122 'ABC-120 XYZ-7 ABC-121')" "$(block_read ABC-120)" "$(block_read XYZ-7)" "$(block_read ABC-121)"
  out=$("$E" linear block ABC-122 ABC-120 XYZ-7 ABC-121) || fail "linear block exited non-zero with every blocker there: $out"
  [ "$(curl_count)" = 4 ] || fail "changed something with every blocker there: $(curl_calls)"
  [ "$out" = 'ABC-122 is blocked by ABC-120 already
ABC-122 is blocked by XYZ-7 already
ABC-122 is blocked by ABC-121 already' ] || fail "did not say every blocker is there: $out"
}

# What Linear recorded is read back: a relation of the kind blocks, from the
# blocker to the card.
case_linear_block_checks_what_linear_recorded() {
  local answer
  saved_key; stub_linear
  for answer in "$(block_made ABC-121 ABC-123)" "$(block_made ABC-122 ABC-121)" \
      "$(block_made ABC-121 ABC-122 | jq -c '.data.issueRelationCreate.issueRelation.type = "related"')" \
      '{"data":{"issueRelationCreate":{"success":true,"issueRelation":null}}}'; do
    fresh_answers "$(block_read ABC-122)" "$(block_read ABC-121)" "$answer"
    out=$("$E" linear block ABC-122 ABC-121 2>&1) && fail "exited zero when Linear's answer was: $answer"
    case $out in *"did not record ABC-121 as blocking ABC-122"*) ;; *) fail "did not say the blocker is not there: $out" ;; esac
  done
}

# A card cannot block itself, by its ID in any case or by what Linear says
# it is. The command says so before it records anything.
case_linear_block_refuses_a_card_blocking_itself() {
  saved_key; stub_linear
  out=$("$E" linear block ABC-122 abc-122 2>&1) && fail "exited zero for a card blocking itself"
  case $out in *"ABC-122 cannot block itself"*"Nothing was recorded"*) ;; *) fail "did not say a card cannot block itself: $out" ;; esac
  "$E" linear block ABC-122 ABC-121 ABC-122 >/dev/null 2>&1 && fail "exited zero for a card among its own blockers"
  [ "$(curl_count)" = 0 ] || fail "asked Linear before refusing: $(curl_calls)"
  # Two IDs that Linear finds as one card.
  linear_answers "$(block_read ABC-122)" "$(block_read ABC-122 | jq -c '.data.issues.nodes[0].identifier = "ABC-121"')"
  out=$("$E" linear block ABC-122 ABC-121 2>&1) && fail "exited zero for two IDs of one card"
  case $out in *"cannot block itself"*"Nothing was recorded"*) ;; *) fail "did not say a card cannot block itself: $out" ;; esac
  ! grep -q issueRelationCreate <<<"$(curl_calls)" || fail "recorded a card as its own blocker: $(curl_calls)"
}

# Every ID is checked before Linear is asked.
case_linear_block_refuses_what_is_not_a_block() {
  saved_key; stub_linear
  "$E" linear block >/dev/null 2>&1 && fail "accepted no card"
  out=$("$E" linear block ABC-122 2>&1) && fail "accepted a card with no blocker"
  case $out in *'usage: ocnus linear block <card> <blocker>'*) ;; *) fail "did not give the usage: $out" ;; esac
  out=$("$E" linear block ABC ABC-121 2>&1) && fail "accepted the card 'ABC'"
  case $out in *"'ABC' is not a card ID"*"Nothing was recorded"*) ;; *) fail "did not name the card that is not one: $out" ;; esac
  out=$("$E" linear block ABC-122 ABC-121 ABC- 2>&1) && fail "accepted the blocker 'ABC-'"
  case $out in *"'ABC-' is not a card ID"*"Nothing was recorded"*) ;; *) fail "did not name the blocker that is not one: $out" ;; esac
  "$E" linear block ABC-122 --replace >/dev/null 2>&1 && fail "accepted --replace"
  [ "$(curl_count)" = 0 ] || fail "asked Linear before refusing: $(curl_calls)"
}

# A card or a blocker Linear does not have stops the command before it
# records anything.
case_linear_block_refuses_a_card_linear_does_not_have() {
  saved_key; stub_linear
  linear_answers "$NO_CARD"
  out=$("$E" linear block ABC-999 ABC-121 2>&1) && fail "exited zero for a card Linear does not have"
  case $out in *"Linear has no card ABC-999"*"Nothing was recorded"*) ;; *) fail "did not say Linear has no such card: $out" ;; esac
  [ "$(curl_count)" = 1 ] || fail "asked Linear $(curl_count) times, not once: $(curl_calls)"
  fresh_answers "$(block_read ABC-122)" "$(block_read ABC-121)" "$NO_CARD"
  out=$("$E" linear block ABC-122 ABC-121 ABC-998 2>&1) && fail "exited zero for a blocker Linear does not have"
  case $out in *"Linear has no card ABC-998"*"Nothing was recorded"*) ;; *) fail "did not say Linear has no such blocker: $out" ;; esac
  ! grep -q issueRelationCreate <<<"$(curl_calls)" || fail "recorded a blocker: $(curl_calls)"
}

# Linear goes after the first blocker is recorded. The command says what it
# recorded, and why it stopped; a run again skips the blocker there now and
# records the rest.
case_linear_block_says_what_it_recorded_when_linear_goes_partway() {
  saved_key; stub_linear
  linear_answers "$(block_read ABC-122)" "$(block_read ABC-120)" "$(block_read ABC-121)" "$(block_made ABC-120 ABC-122)"
  linear_gone_from 5
  out=$("$E" linear block ABC-122 ABC-120 ABC-121 2>"$TMP/err") && fail "exited zero when Linear went partway"
  [ "$out" = 'ABC-122 is now blocked by ABC-120' ] || fail "did not say what it recorded: $out"
  case $(cat "$TMP/err") in
    *"could not record ABC-121 as blocking ABC-122: could not reach Linear"*"Run this again with the same cards"*) ;;
    *) fail "did not say where it stopped, and to run it again: $(cat "$TMP/err")" ;;
  esac
  rm -f "$TMP/linear/exit-from"
  fresh_answers "$(block_read ABC-122 ABC-120)" "$(block_read ABC-120)" "$(block_read ABC-121)" "$(block_made ABC-121 ABC-122)"
  out=$("$E" linear block ABC-122 ABC-120 ABC-121) || fail "the run again exited non-zero: $out"
  [ "$(sent_inputs issueRelationCreate)" = '{"issueId":"uuid-ABC-121","relatedIssueId":"uuid-ABC-122","type":"blocks"}' ] ||
    fail "the run again recorded: $(sent_inputs issueRelationCreate)"
  [ "$out" = 'ABC-122 is blocked by ABC-120 already
ABC-122 is now blocked by ABC-121' ] || fail "the run again said: $out"
}

# A key with Read permission alone reads the cards, and is refused the first
# blocker. The command says what Linear said, so the skill can record the
# blockers with its own tools.
case_linear_block_with_a_key_without_write_says_so() {
  saved_key; stub_linear
  linear_answers "$(block_read ABC-122)" "$(block_read ABC-121)" "$NO_WRITE"
  linear_status_at 3 400
  out=$("$E" linear block ABC-122 ABC-121 2>&1) && fail "exited zero when Linear refused the change: $out"
  case $out in
    *'Linear answered with an error: Invalid scope: `write` required'*) ;;
    *) fail "did not say Linear answered with an error: $out" ;;
  esac
  case $out in *'is now blocked'*) fail "said it recorded a blocker: $out" ;; esac
}

# --- the cards a merged card was blocking: what the chain reads -------------

# The space demo, whose team is ABC, with ABC-1's task on the repo api, which
# is on GitHub as acme/api, its pull request merged there, and its agent's
# hand-off that asks the human to merge it. So a pass of ocnus's watch
# records the merge, moves ABC-1 to Done, which Linear answers, then asks
# Linear for the cards ABC-1 was blocking, which Linear answers with $1, and
# each question after that with the answers after it, in order. The watch's
# catch-up has just run, so the pass asks Linear nothing else.
blocks_demo() {
  local api=$HOME/Dev/api
  "$E" space new demo >/dev/null
  mkdir -p "$HOME/Dev"
  git init -q -b main "$api.seed"
  git -C "$api.seed" -c user.name=t -c user.email=t@t commit -q --allow-empty -m init
  git clone -q --bare "$api.seed" "$api.origin.git"
  git clone -q "$api.origin.git" "$api"
  rm -rf "$api.seed"
  "$E" space add demo "$api" >/dev/null
  "$E" space team demo ABC >/dev/null || fail "could not set demo's team"
  saved_key; stub_linear; stub_core; stub_gh; stub_sleep
  linear_answers "$(card_answer ABC-1 X feat)"
  "$E" task start demo ABC-1 >/dev/null 2>&1 || fail "task start exited non-zero"
  git -C "$api" config "url.$api.origin.git.insteadOf" https://github.com/acme/api.git
  git -C "$api" remote set-url origin https://github.com/acme/api.git
  printf 'step: pr\nstatus: needs-human\nquestion: Merge it.\noptions: merged | stop here\n' |
    "$E" task handoff demo ABC-1 >/dev/null || fail "could not record that the pull request waits"
  gh_answers api "$(pr_answer MERGED https://github.com/acme/api/pull/7 600)"
  rm -rf "$TMP/linear" "$TMP/curl-calls.log" "$TMP/curl-stdin.log"
  stub_linear
  linear_answers "$(move_answer ABC-1 'In Review')" "$(moved_answer Done)" "$@"
  ready_ran 0
}
# One pass of the watch, which records ABC-1's merge. What it said is in
# BLOCKS_OUT, and the flags of the merge, as `task log` shows them, in
# BLOCKS_FLAGS.
blocks_pass() {
  BLOCKS_OUT=$(HC_TERMINAL_ID=t9 "$E" task merges --once 2>&1) || fail "the watch exited non-zero: $BLOCKS_OUT"
  BLOCKS_FLAGS=$("$E" task log demo ABC-1 2>&1 | sed -n '/done, then merged/,$p' | sed -n 's/^ *flags: //p')
  case $("$E" task log demo ABC-1 2>&1) in
    *'done, then merged'*) ;;
    *) fail "the watch did not record the merge: $BLOCKS_OUT" ;;
  esac
}

# Once the watch has recorded a card's merge, it asks Linear once for the
# cards that card was blocking, by the card's team and number, as a card is
# looked up: each one's status, its description, which holds its sections,
# the cards that block it and those that block the card it was sliced from,
# each with the card it was sliced from, and its sub-issues, and the same for
# the cards its own parent blocks. The card, its relations and the relations
# of the cards it blocks are asked for archived or not, since archiving a
# card archives its relations with it, and each card read says whether it is
# in Linear's trash. The key goes to curl on stdin, and the question changes
# nothing.
case_linear_blocks_asks_for_the_cards_a_card_blocks() {
  blocks_demo "$(blocks_answer ABC-1 Done)"
  blocks_pass
  local asked want
  asked=$(curl_calls | grep -F relatedIssue)
  [ "$(curl_calls | grep -c relatedIssue)" = 1 ] || fail "did not ask once for the cards ABC-1 blocks: $(curl_calls)"
  [ "$(curl_calls | grep -n relatedIssue | cut -d: -f1)" = 3 ] || fail "did not ask after the card's move: $(curl_calls)"
  case $asked in *'"variables":{"team":"ABC","number":1}'*) ;; *) fail "did not ask by ABC-1's team and number: $asked" ;; esac
  for want in 'issues(first: 1, includeArchived: true, filter: {team: {key: {eq: $team}}, number: {eq: $number}})' \
    'nodes { identifier trashed state { name type }' 'relations(first: 10, includeArchived: true) {' 'nodes { type relatedIssue {' \
    'identifier trashed description state { name type }' 'inverseRelations(first: 20, includeArchived: true) {' \
    'nodes { type issue { identifier trashed state { name type } parent { identifier } } } pageInfo { hasNextPage } }' \
    'children(first: 20) {' 'nodes { identifier createdAt description state { name type } } pageInfo { hasNextPage } }' \
    'parent { identifier trashed state { name type }'; do
    case $asked in *"$want"*) ;; *) fail "the question does not hold '$want': $asked" ;; esac
  done
  [ "$(printf '%s' "$asked" | grep -o 'relations(first: 10, includeArchived: true)' | grep -c '')" = 2 ] ||
    fail "did not ask for the cards the card it was sliced from blocks too: $asked"
  case $asked in *mutation*) fail "the question changes something: $asked" ;; esac
  [ "$(key_given_to_curl)" = "$KEY" ] || fail "curl was not given the key on stdin"
  case $(curl_calls) in *"$KEY"*) fail "passed the key to curl as an argument" ;; esac
  [ "$(curl_count)" = 3 ] || fail "asked Linear $(curl_count) times, not 3: $(curl_calls)"
  [ -z "$BLOCKS_FLAGS" ] || fail "a card that blocks nothing put something on the merge's flags: $BLOCKS_FLAGS"
}

# What it reads from the answer, shown by what the watch says of each card.
# A relation of the kind blocks names a card the merged card blocks, and one
# of another kind does not, so ABC-998 is never judged. A section counts in
# the form Linear's own tools write, with \r at the end of each line, and a
# heading inside a code block does not. A card's blockers are its own and
# those of the card it was sliced from, of the kind blocks alone, so ABC-999
# holds nothing. Its sub-issues are read in the order they were made, not
# Linear's. The cards that the card it was sliced from blocks come too, once
# that card is closed. A card twice in the answer is judged once, and what
# is not a card, or has no card's ID, is left out.
case_linear_blocks_reads_each_card_as_linear_has_it() {
  local done='{"ABC-1":"Done"}' flags
  blocks_demo "$(blocks_answer ABC-1 Done "[$(waiting_card ABC-5 Todo '{"ABC-1":"Done","ABC-2":"In Progress"}' shown),
    $(waiting_card ABC-6 Todo "$done" fenced),
    $(waiting_card ABC-7 Todo "$done" both ABC-200 '{"ABC-3":"Todo"}'),
    $(waiting_card ABC-30 Todo "$done" both '' '' \
      '[["ABC-33","Backlog","both",3],["ABC-31","Done","both",1],["ABC-32","Backlog","both",2]]')]" \
    ABC-100 Done "[$(waiting_card ABC-50 Backlog '{"ABC-100":"Done"}')]" |
    jq -c '.data.issues.nodes[0].relations.nodes as $n
      | .data.issues.nodes[0].relations.nodes += [$n[1], {type: "blocks", relatedIssue: null},
          ($n[1] | .relatedIssue.identifier = "not a card"), ($n[1] | .relatedIssue.identifier = 7),
          ($n[2] | .type = "duplicate" | .relatedIssue.identifier = "ABC-8")]')" \
    "$(comment_answer ABC-5)" "$(comment_answer ABC-7)"
  blocks_pass
  flags=$BLOCKS_FLAGS
  [ "$flags" = "ABC-5 was not started: ABC-2, in In Progress, still blocks it (a comment on it in Linear says so); ABC-6 was not started: it has no Specification and no Plan; ABC-7 was not started: ABC-3, in Todo, still blocks ABC-200, the card it was sliced from (a comment on it in Linear says so); ABC-32 was not started, a slice of ABC-30: it is in Backlog, so it is not approved yet; ABC-33 was not started, a slice of ABC-30: it is in Backlog, so it is not approved yet; ABC-50 was not started: it is in Backlog, so it is not approved yet" ] ||
    fail "did not read each card as Linear has it: $flags"
  [ "$(curl_count)" = 5 ] || fail "asked Linear $(curl_count) times, not 5: once for the cards, and a comment on each of two: $(curl_calls)"
}

# The watch's comment on a card it could not start is one question to Linear
# for each card: commentCreate, with the card's ID and the comment's text,
# and the key on curl's stdin, never in its arguments. Only that question is
# sent, so nothing else in Linear changes. It reads back that Linear made
# the comment, on that card: an answer that says it did not, shows the
# comment on another card, or shows none, is a comment not made, said on the
# merge's flags with why, and so is an error of Linear's. The merge stays
# recorded, and the next card is still told.
case_linear_comment_makes_a_comment_and_reads_it_back() {
  local open='{"ABC-1":"Done","ABC-2":"In Progress"}' want n card sent
  blocks_demo "$(blocks_answer ABC-1 Done "[$(waiting_card ABC-5 Todo "$open"), $(waiting_card ABC-6 Todo "$open"),
    $(waiting_card ABC-7 Todo "$open"), $(waiting_card ABC-8 Todo "$open"), $(waiting_card ABC-9 Todo "$open")]")" \
    "$(comment_answer ABC-5)" '{"data":{"commentCreate":{"success":false,"comment":null}}}' \
    "$(comment_answer ABC-1)" '{"data":{"commentCreate":{"success":true,"comment":null}}}' "$NO_WRITE"
  linear_status_at 8 400
  blocks_pass
  [ "$(curl_count)" = 8 ] ||
    fail "asked Linear $(curl_count) times, not 8: two for ABC-1's move, one for the cards it blocks, and a comment on each of five: $(curl_calls)"
  want='mutation($input: CommentCreateInput!) {
  commentCreate(input: $input) { success comment { id body issue { identifier } } }
}'
  n=3
  for card in ABC-5 ABC-6 ABC-7 ABC-8 ABC-9; do
    n=$((n + 1))
    sent=$(sent_body "$n")
    [ "$(printf '%s' "$sent" | jq -r .query)" = "$want" ] || fail "question $n did not ask Linear to make a comment: $sent"
    [ "$(printf '%s' "$sent" | jq -c .variables)" = "$(jq -cn --arg card "$card" \
        --arg body "ABC-1 has merged, but ocnus's watch did not start $card: ABC-2, in In Progress, still blocks it. ocnus's watch starts $card once every card that blocks it is done." \
        '{input: {issueId: $card, body: $body}}')" ] || fail "question $n did not send $card's comment: $sent"
  done
  [ "$(key_given_to_curl)" = "$KEY" ] || fail "curl was not given the key on stdin"
  case $(curl_calls) in *"$KEY"*) fail "passed the key to curl as an argument" ;; esac
  [ "$(curl_calls | grep -c commentCreate)" = 5 ] || fail "did not ask Linear for five comments: $(curl_calls)"
  [ "$(curl_calls | grep mutation | grep -Evc 'issueUpdate|commentCreate')" = 0 ] ||
    fail "asked Linear to change something besides ABC-1's move and the five comments: $(curl_calls)"
  [ "$BLOCKS_FLAGS" = "ABC-5 was not started: ABC-2, in In Progress, still blocks it (a comment on it in Linear says so); ABC-6 was not started: ABC-2, in In Progress, still blocks it (the comment on it in Linear was not made: Linear's answer did not show the comment made on ABC-6); ABC-7 was not started: ABC-2, in In Progress, still blocks it (the comment on it in Linear was not made: Linear's answer did not show the comment made on ABC-7); ABC-8 was not started: ABC-2, in In Progress, still blocks it (the comment on it in Linear was not made: Linear's answer did not show the comment made on ABC-8); ABC-9 was not started: ABC-2, in In Progress, still blocks it (the comment on it in Linear was not made: Linear answered with an error: Invalid scope: \`write\` required)" ] ||
    fail "the merge's flags do not say which comments were made: $BLOCKS_FLAGS"
}
