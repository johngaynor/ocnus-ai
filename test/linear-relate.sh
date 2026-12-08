# Tests for relating cards that exist already with `linear relate`, and
# removing a "related" link with `linear unrelate`, an archived card's too.
# No case reaches Linear: a stand-in curl answers from canned files
# (stub_linear, in helpers/linear.sh). Sourced by test/run.sh.

# What the Linear areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/linear.sh"

# Linear's answer to the question linear relate and linear unrelate ask
# about the card $1, like ABC-122: its id, uuid-<card>, out of the trash, and
# its relations, $2, each as <kind>:<way>:<other card>, apart by spaces. The
# way is to for a relation from the card to the other, and from for one from
# the other to the card. Each relation's id is rel-<from>-<to>.
relate_answer() {
  jq -cn --arg card "$1" --arg links "${2:-}" '
    [$links | split(" ")[] | select(. != "") | split(":") | {type: .[0], way: .[1], other: .[2]}] as $links
    | {data: {issues: {nodes: [{id: ("uuid-" + $card), identifier: $card, trashed: false,
        relations: {nodes: [$links[] | select(.way == "to")
          | {id: ("rel-" + $card + "-" + .other), type, relatedIssue: {id: ("uuid-" + .other)}}],
          pageInfo: {hasNextPage: false}},
        inverseRelations: {nodes: [$links[] | select(.way == "from")
          | {id: ("rel-" + .other + "-" + $card), type, issue: {id: ("uuid-" + .other)}}],
          pageInfo: {hasNextPage: false}}}]}}}'
}
# Linear's answer to relating the card $1 to the card $2.
related_made() { block_made "$1" "$2" | jq -c '.data.issueRelationCreate.issueRelation.type = "related"'; }
# Linear's answer to removing the relation whose id is $1.
link_removed() { jq -cn --arg id "$1" '{data: {issueRelationDelete: {success: true, entityId: $id}}}'; }
# The relations Linear was asked to remove, by their ids, one line each.
links_removed() {
  local n=1 count
  count=$(curl_count)
  while [ "$n" -le "$count" ]; do
    sent_body "$n" | jq -r 'select(.query | contains("issueRelationDelete")) | .variables.id'
    n=$((n + 1))
  done
}
# The number of the first question that changes something, or nothing when
# none does. awk is given the calls whole, since one that exits early cuts
# the pipe that feeds it.
first_change() { awk '/mutation/ { print NR; exit }' <<< "$(curl_calls)"; }
# Fail when the Nth question would cost more than Linear's cap
# (question_cost).
within_cap() {
  local cost
  if ! cost=$(sent_body "$1" | question_cost 2>&1); then
    fail "could not count the cost of question $1: $cost"
  elif [ "$cost" -gt 10000 ]; then
    fail "question $1 would cost $cost, over Linear's cap of 10,000: $(sent_body "$1" | jq -r .query)"
  fi
}

# --- relating cards: linear relate -----------------------------------------

# Every card is read first, the card and then each other card, by its team
# and number, before anything is made. Then the card is related to each
# card it is not related to yet, from the card to the other, and a card it
# is related to already, whichever card made the link, is skipped. A card
# given twice is related once, and a blocker is not a related card. Nothing
# is removed or changed. A run again with every card related makes nothing.
case_linear_relate_relates_each_card_it_is_not_related_to() {
  saved_key; stub_linear
  linear_answers "$(relate_answer ABC-122 'related:to:ABC-140 related:from:ABC-141 blocks:from:ABC-121')" \
    "$(relate_answer ABC-140)" "$(relate_answer XYZ-7)" "$(relate_answer ABC-141)" "$(relate_answer ABC-121)" \
    "$(related_made ABC-122 XYZ-7)" "$(related_made ABC-122 ABC-121)"
  out=$("$E" linear relate abc-122 ABC-140 xyz-7 ABC-141 ABC-121 XYZ-07 2>"$TMP/err") ||
    fail "linear relate exited non-zero: $(cat "$TMP/err")"
  [ "$(curl_count)" = 7 ] || fail "asked Linear $(curl_count) times, not 7: $(curl_calls)"
  got=$(for n in 1 2 3 4 5; do sent_body "$n" | jq -c '.variables'; done)
  want='{"team":"ABC","number":122}
{"team":"ABC","number":140}
{"team":"XYZ","number":7}
{"team":"ABC","number":141}
{"team":"ABC","number":121}'
  [ "$got" = "$want" ] || fail "did not read each card by its team and number: $got"
  [ "$(first_change)" = 6 ] || fail "changed something before every card was read: $(curl_calls)"
  got=$(sent_inputs issueRelationCreate)
  want='{"issueId":"uuid-ABC-122","relatedIssueId":"uuid-XYZ-7","type":"related"}
{"issueId":"uuid-ABC-122","relatedIssueId":"uuid-ABC-121","type":"related"}'
  [ "$got" = "$want" ] || fail "related the cards: $got"
  [ -z "$(relations_changed)" ] || fail "removed or changed a relation: $(relations_changed)"
  [ "$out" = 'ABC-122 is related to ABC-140 already
ABC-122 is now related to XYZ-7
ABC-122 is related to ABC-141 already
ABC-122 is now related to ABC-121' ] || fail "did not say what it related: $out"
  [ ! -s "$TMP/err" ] || fail "said something on stderr: $(cat "$TMP/err")"
  fresh_answers "$(relate_answer ABC-122 'related:to:ABC-140 related:to:XYZ-7 related:from:ABC-141')" \
    "$(relate_answer ABC-140)" "$(relate_answer XYZ-7)" "$(relate_answer ABC-141)"
  out=$("$E" linear relate ABC-122 ABC-140 XYZ-7 ABC-141) || fail "linear relate exited non-zero with every card related: $out"
  [ "$(curl_count)" = 4 ] || fail "changed something with every card related: $(curl_calls)"
  [ "$out" = 'ABC-122 is related to ABC-140 already
ABC-122 is related to XYZ-7 already
ABC-122 is related to ABC-141 already' ] || fail "did not say every card is related: $out"
}

# Linear leaves an archived card out of its lists unless asked for it, so
# each card is asked for with the archived ones, and whether it is in the
# trash, and an archived card is related and unrelated as any other. Each
# question is within Linear's cap (question_cost).
case_linear_relate_works_on_an_archived_card() {
  local n
  saved_key; stub_linear
  linear_answers "$(relate_answer LAB-419)" "$(relate_answer LAB-328)" "$(related_made LAB-419 LAB-328)"
  out=$("$E" linear relate LAB-419 LAB-328) || fail "linear relate exited non-zero: $out"
  for n in 1 2; do
    case $(sent_body "$n" | jq -r .query) in
      *'issues(first: 1, includeArchived: true, filter: {team: {key: {eq: $team}}, number: {eq: $number}})'*'trashed'*) ;;
      *) fail "question $n did not ask for the card among the archived ones, and whether it is in the trash: $(sent_body "$n" | jq -r .query)" ;;
    esac
  done
  for n in 1 2 3; do within_cap "$n"; done
  [ "$out" = 'LAB-419 is now related to LAB-328' ] || fail "did not relate LAB-419 to archived LAB-328: $out"
  fresh_answers "$(relate_answer LAB-328 'related:from:LAB-419')" "$(relate_answer LAB-419)" "$(link_removed rel-LAB-419-LAB-328)"
  out=$("$E" linear unrelate LAB-328 LAB-419) || fail "linear unrelate exited non-zero: $out"
  case $(sent_body 1 | jq -r .query) in
    *'includeArchived: true'*'trashed'*) ;;
    *) fail "linear unrelate did not ask for the card among the archived ones: $(sent_body 1 | jq -r .query)" ;;
  esac
  within_cap 3
  [ "$(links_removed)" = rel-LAB-419-LAB-328 ] || fail "did not remove the link: $(links_removed)"
  [ "$out" = 'LAB-328 is no longer related to LAB-419' ] || fail "did not say archived LAB-328 is unrelated: $out"
}

# A card Linear does not have, and one in its trash, which has been deleted,
# stop the command before anything is changed, naming the card, as linear
# read names it, whichever of the cards it is. Nothing is printed on stdout.
case_linear_relate_changes_nothing_when_linear_lacks_a_card() {
  local verb answer trashed
  saved_key; stub_linear
  trashed=$(relate_answer ABC-998 | jq -c '.data.issues.nodes[0].trashed = true')
  for verb in relate unrelate; do
    for answer in "$NO_CARD" "$trashed"; do
      fresh_answers "$(relate_answer ABC-122 'related:to:ABC-140')" "$(relate_answer ABC-140)" "$answer" "$(relate_answer ABC-141)"
      out=$("$E" linear "$verb" ABC-122 ABC-140 ABC-998 ABC-141 2>"$TMP/err") &&
        fail "linear $verb exited zero when Linear answered: $answer"
      [ -z "$out" ] || fail "linear $verb printed on stdout when Linear answered $answer: $out"
      case $(cat "$TMP/err") in
        *'Linear has no card ABC-998 that the saved key can see.'*'Nothing was '*) ;;
        *) fail "linear $verb did not say Linear has no card ABC-998 when it answered $answer: $(cat "$TMP/err")" ;;
      esac
      [ "$(curl_count)" = 3 ] || fail "linear $verb asked Linear $(curl_count) times, not 3: $(curl_calls)"
      [ -z "$(first_change)" ] || fail "linear $verb changed something: $(curl_calls)"
    done
    fresh_answers "$trashed"
    out=$("$E" linear "$verb" ABC-998 ABC-140 2>&1) && fail "linear $verb exited zero for a card in the trash"
    case $out in *'Linear has no card ABC-998'*) ;; *) fail "linear $verb did not name the card in the trash: $out" ;; esac
    [ "$(curl_count)" = 1 ] || fail "linear $verb asked Linear more than for the card in the trash: $(curl_calls)"
  done
}

# A card is never related to itself, by its ID in any case or with a 0
# before its number, which is refused before Linear is asked anything, or by
# what Linear says it is, which is refused before anything is changed.
case_linear_relate_refuses_a_card_related_to_itself() {
  local verb given
  saved_key; stub_linear
  for verb in relate unrelate; do
    fresh_answers
    for given in abc-122 ABC-0122; do
      out=$("$E" linear "$verb" ABC-122 ABC-140 "$given" 2>&1) && fail "linear $verb exited zero for ABC-122 and $given"
      case $out in *'ABC-122 cannot be related to itself. Nothing was '*) ;; *) fail "linear $verb did not refuse $given: $out" ;; esac
    done
    [ "$(curl_count)" = 0 ] || fail "linear $verb asked Linear before refusing: $(curl_calls)"
    # Two IDs that Linear finds as one card.
    fresh_answers "$(relate_answer ABC-122)" "$(relate_answer ABC-122 | jq -c '.data.issues.nodes[0].identifier = "ABC-121"')"
    out=$("$E" linear "$verb" ABC-122 ABC-121 2>&1) && fail "linear $verb exited zero for two IDs of one card"
    case $out in *'ABC-121 is ABC-122 in Linear, and ABC-122 cannot be related to itself'*) ;;
      *) fail "linear $verb did not say ABC-121 is ABC-122: $out" ;; esac
    [ -z "$(first_change)" ] || fail "linear $verb changed something: $(curl_calls)"
  done
}

# A card and at least one other are wanted, each a card ID, before Linear is
# asked anything.
case_linear_relate_refuses_what_is_not_a_card() {
  local verb
  saved_key; stub_linear
  for verb in relate unrelate; do
    out=$("$E" linear "$verb" 2>&1) && fail "linear $verb accepted no card"
    case $out in *"usage: ocnus linear $verb <card> <other>..."*) ;; *) fail "linear $verb did not give the usage: $out" ;; esac
    out=$("$E" linear "$verb" ABC-122 2>&1) && fail "linear $verb accepted a card with no other"
    case $out in *"usage: ocnus linear $verb <card> <other>..."*) ;; *) fail "linear $verb did not give the usage for one card: $out" ;; esac
    out=$("$E" linear "$verb" ABC ABC-140 2>&1) && fail "linear $verb accepted the card 'ABC'"
    case $out in *"'ABC' is not a card ID like ABC-122. Nothing was "*) ;; *) fail "linear $verb did not name the card that is not one: $out" ;; esac
    out=$("$E" linear "$verb" ABC-122 ABC-140 ABC- 2>&1) && fail "linear $verb accepted the card 'ABC-'"
    case $out in *"'ABC-' is not a card ID like ABC-140. Nothing was "*) ;; *) fail "linear $verb did not name the other that is not one: $out" ;; esac
    "$E" linear "$verb" ABC-122 --json >/dev/null 2>&1 && fail "linear $verb accepted --json"
  done
  [ "$(curl_count)" = 0 ] || fail "asked Linear before refusing: $(curl_calls)"
}

# What Linear answered is checked. An answer about another card than the one
# asked for, or one not in the form of Linear's, changes nothing, and an
# answer to the relation made that does not show it made, of the kind
# related, from the card to the other, is said.
case_linear_relate_checks_what_linear_answered() {
  local answer
  saved_key; stub_linear
  for answer in "$(relate_answer ABC-123)" "$(relate_answer ABC-122 | jq -c '.data.issues.nodes[0].relations.nodes = null')" \
      "$(relate_answer ABC-122 'related:to:ABC-140' | jq -c '.data.issues.nodes[0].relations.nodes[0].relatedIssue = null')"; do
    fresh_answers "$answer" "$(relate_answer ABC-140)"
    out=$("$E" linear relate ABC-122 ABC-140 2>"$TMP/err") && fail "exited zero when Linear answered: $answer"
    [ -z "$out" ] || fail "printed on stdout when Linear answered $answer: $out"
    case $(cat "$TMP/err") in
      *"Linear's answer was not one ocnus can read."*'Nothing was related.') ;;
      *) fail "did not say Linear's answer $answer could not be read: $(cat "$TMP/err")" ;;
    esac
    [ -z "$(first_change)" ] || fail "changed something when Linear answered $answer: $(curl_calls)"
  done
  for answer in "$(related_made ABC-122 ABC-141)" "$(related_made ABC-140 ABC-122)" "$(block_made ABC-122 ABC-140)" \
      '{"data":{"issueRelationCreate":{"success":true,"issueRelation":null}}}'; do
    fresh_answers "$(relate_answer ABC-122)" "$(relate_answer ABC-140)" "$answer"
    out=$("$E" linear relate ABC-122 ABC-140 2>"$TMP/err") && fail "exited zero when Linear's answer was: $answer"
    case $(cat "$TMP/err") in
      *'Linear did not relate ABC-122 to ABC-140, as its answer shows.'*'to relate it to ABC-140.') ;;
      *) fail "did not say the cards are not related when Linear's answer was $answer: $(cat "$TMP/err")" ;;
    esac
    [ -z "$out" ] || fail "said it related the cards when Linear's answer was $answer: $out"
  done
}

# Linear goes after the first card is related. The command says what it
# related, and why it stopped, naming the cards still to relate; a run again
# skips the card related now and relates the rest.
case_linear_relate_says_what_it_did_when_linear_goes_partway() {
  saved_key; stub_linear
  linear_answers "$(relate_answer ABC-122 'related:from:ABC-142')" "$(relate_answer ABC-140)" "$(relate_answer ABC-141)" \
    "$(relate_answer ABC-142)" "$(relate_answer ABC-143)" "$(related_made ABC-122 ABC-140)"
  linear_gone_from 7
  out=$("$E" linear relate ABC-122 ABC-140 ABC-141 ABC-142 ABC-143 2>"$TMP/err") && fail "exited zero when Linear went partway"
  [ "$out" = 'ABC-122 is now related to ABC-140' ] || fail "did not say what it related: $out"
  case $(cat "$TMP/err") in
    *'could not relate ABC-122 to ABC-141: could not reach Linear'*'It is not related to ABC-141 or ABC-143 yet: run this again with the same cards'*) ;;
    *) fail "did not say where it stopped, and to run it again: $(cat "$TMP/err")" ;;
  esac
  rm -f "$TMP/linear/exit-from"
  fresh_answers "$(relate_answer ABC-122 'related:to:ABC-140 related:from:ABC-142')" "$(relate_answer ABC-140)" \
    "$(relate_answer ABC-141)" "$(relate_answer ABC-142)" "$(relate_answer ABC-143)" \
    "$(related_made ABC-122 ABC-141)" "$(related_made ABC-122 ABC-143)"
  out=$("$E" linear relate ABC-122 ABC-140 ABC-141 ABC-142 ABC-143) || fail "the run again exited non-zero: $out"
  [ "$(sent_inputs issueRelationCreate | jq -r .relatedIssueId)" = 'uuid-ABC-141
uuid-ABC-143' ] || fail "the run again related: $(sent_inputs issueRelationCreate)"
  [ "$out" = 'ABC-122 is related to ABC-140 already
ABC-122 is now related to ABC-141
ABC-122 is related to ABC-142 already
ABC-122 is now related to ABC-143' ] || fail "the run again said: $out"
}

# A card with more relations than were read, either way, could be related to
# a card among the rest, so it is refused before anything is changed. Another
# card's relations are not what is judged, so one with more is related.
case_linear_relate_refuses_a_card_with_more_relations_than_it_reads() {
  local verb more
  saved_key; stub_linear
  for verb in relate unrelate; do
    for more in relations inverseRelations; do
      fresh_answers "$(relate_answer ABC-122 | jq -c ".data.issues.nodes[0].$more.pageInfo.hasNextPage = true")" "$(relate_answer ABC-140)"
      out=$("$E" linear "$verb" ABC-122 ABC-140 2>"$TMP/err") && fail "linear $verb exited zero with more $more in Linear"
      [ -z "$out" ] || fail "linear $verb printed with more $more in Linear: $out"
      case $(cat "$TMP/err") in
        *'ABC-122 has more than 50 relations'*'Nothing was '*'Change its links in Linear.') ;;
        *) fail "linear $verb did not say ABC-122 has more relations: $(cat "$TMP/err")" ;;
      esac
      [ "$(curl_count)" = 1 ] || fail "linear $verb asked Linear more than for the card: $(curl_calls)"
    done
  done
  fresh_answers "$(relate_answer ABC-122)" "$(relate_answer ABC-140 | jq -c '.data.issues.nodes[0].relations.pageInfo.hasNextPage = true')" \
    "$(related_made ABC-122 ABC-140)"
  out=$("$E" linear relate ABC-122 ABC-140 2>&1) || fail "linear relate refused another card with more relations: $out"
  [ "$out" = 'ABC-122 is now related to ABC-140' ] || fail "did not relate the card: $out"
}

# A key with Read permission alone reads the cards, and is refused the first
# change. The command says what Linear said.
case_linear_relate_with_a_key_without_write_says_so() {
  local verb links
  saved_key; stub_linear
  linear_status_at 3 400
  for verb in relate unrelate; do
    links=''
    [ "$verb" = relate ] || links='related:to:ABC-140'
    fresh_answers "$(relate_answer ABC-122 "$links")" "$(relate_answer ABC-140)" "$NO_WRITE"
    out=$("$E" linear "$verb" ABC-122 ABC-140 2>"$TMP/err") && fail "linear $verb exited zero when Linear refused the change: $out"
    case $(cat "$TMP/err") in
      *'Linear answered with an error: Invalid scope: `write` required'*) ;;
      *) fail "linear $verb did not say Linear answered with an error: $(cat "$TMP/err")" ;;
    esac
    [ -z "$out" ] || fail "linear $verb said it changed a link: $out"
  done
}

# --- removing a "related" link: linear unrelate ----------------------------

# Every card is read first, then each link of the kind related between the
# card and each other card is removed, by its id, whichever card made it,
# both when there are two. A blocker between them, and every other relation,
# is left: no question removes or changes it. A card it is not related to
# changes nothing, and the command says so and exits zero.
case_linear_unrelate_removes_only_the_related_links() {
  saved_key; stub_linear
  linear_answers \
    "$(relate_answer ABC-122 'related:to:ABC-140 related:from:ABC-141 blocks:from:ABC-121 blocks:to:ABC-130 related:from:ABC-130 related:to:ABC-150 duplicate:to:ABC-151 related:from:ABC-140')" \
    "$(relate_answer ABC-140)" "$(relate_answer ABC-141)" "$(relate_answer ABC-121)" "$(relate_answer ABC-130)" "$(relate_answer ABC-151)" \
    "$(link_removed rel-ABC-122-ABC-140)" "$(link_removed rel-ABC-140-ABC-122)" "$(link_removed rel-ABC-141-ABC-122)" \
    "$(link_removed rel-ABC-130-ABC-122)"
  out=$("$E" linear unrelate abc-122 ABC-140 ABC-141 ABC-121 ABC-130 ABC-151 ABC-141 2>"$TMP/err") ||
    fail "linear unrelate exited non-zero: $(cat "$TMP/err")"
  [ "$(curl_count)" = 10 ] || fail "asked Linear $(curl_count) times, not 10: $(curl_calls)"
  [ "$(first_change)" = 7 ] || fail "changed something before every card was read: $(curl_calls)"
  [ "$(links_removed)" = 'rel-ABC-122-ABC-140
rel-ABC-140-ABC-122
rel-ABC-141-ABC-122
rel-ABC-130-ABC-122' ] || fail "did not remove the related links alone: $(links_removed)"
  case $(sent_body 7 | jq -r .query) in
    *'issueRelationDelete(id: $id)'*) ;;
    *) fail "did not remove a link by its id: $(sent_body 7)" ;;
  esac
  [ "$(curl_calls | grep -c issueRelationDelete)" = 4 ] || fail "removed more than the related links: $(curl_calls)"
  ! grep -qE 'issueRelation(Create|Update)' <<< "$(curl_calls)" || fail "made or changed a relation: $(curl_calls)"
  [ "$out" = 'ABC-122 is no longer related to ABC-140
ABC-122 is no longer related to ABC-141
ABC-122 is not related to ABC-121
ABC-122 is no longer related to ABC-130
ABC-122 is not related to ABC-151' ] || fail "did not say what it removed: $out"
  [ ! -s "$TMP/err" ] || fail "said something on stderr: $(cat "$TMP/err")"
  fresh_answers "$(relate_answer ABC-122 'blocks:from:ABC-121')" "$(relate_answer ABC-121)" "$(relate_answer ABC-140)"
  out=$("$E" linear unrelate ABC-122 ABC-121 ABC-140) || fail "linear unrelate exited non-zero with no link to remove: $out"
  [ "$(curl_count)" = 3 ] || fail "changed something with no link to remove: $(curl_calls)"
  [ "$out" = 'ABC-122 is not related to ABC-121
ABC-122 is not related to ABC-140' ] || fail "did not say there is no link: $out"
}

# What Linear answered to a removal is checked: an answer that does not show
# that relation removed is said, with the cards still to unrelate, and stops
# the command before the next.
case_linear_unrelate_checks_what_linear_removed() {
  local answer
  saved_key; stub_linear
  for answer in "$(link_removed rel-ABC-122-ABC-141)" '{"data":{"issueRelationDelete":{"success":false,"entityId":"rel-ABC-122-ABC-140"}}}' \
      '{"data":{"issueRelationDelete":null}}'; do
    fresh_answers "$(relate_answer ABC-122 'related:to:ABC-140 related:to:ABC-141')" "$(relate_answer ABC-140)" \
      "$(relate_answer ABC-141)" "$answer" "$(link_removed rel-ABC-122-ABC-141)"
    out=$("$E" linear unrelate ABC-122 ABC-140 ABC-141 2>"$TMP/err") && fail "exited zero when Linear's answer was: $answer"
    case $(cat "$TMP/err") in
      *'Linear did not remove the link between ABC-122 and ABC-140, as its answer shows.'*'to remove its links to ABC-140 and ABC-141.') ;;
      *) fail "did not say the link is still there when Linear's answer was $answer: $(cat "$TMP/err")" ;;
    esac
    [ -z "$out" ] || fail "said it removed a link when Linear's answer was $answer: $out"
    [ "$(curl_count)" = 4 ] || fail "went on to the next card when Linear's answer was $answer: $(curl_calls)"
  done
}

# ocnus help lists both commands, and what they take.
case_linear_relate_and_unrelate_are_in_help() {
  local help
  help=$("$E" help) || fail "ocnus help exited non-zero"
  case $help in *'  ocnus linear relate <card> <other>...'*'relate a card to each other card'*) ;;
    *) fail "ocnus help does not list linear relate: $help" ;; esac
  case $help in *'  ocnus linear unrelate <card> <other>...'*'remove the "related" link'*) ;;
    *) fail "ocnus help does not list linear unrelate: $help" ;; esac
}
