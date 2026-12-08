# Tests for a card's slices: where a card sits among its parent's slices,
# with `linear place`, and making a card's slices with `linear slices`. No
# case reaches Linear: a stand-in curl answers from canned files
# (stub_linear, in helpers/linear.sh). Sourced by test/run.sh.

# What the Linear areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/linear.sh"

# --- where a card sits among slices: linear place ---------------------------

# Linear's answer when asked where card ABC-122 sits, for linear place: the
# card, with no sub-issues of its own, and the card it was sliced from,
# ABC-100 Orders, with its three sub-issues, each with its title, its status
# and when it was made. Linear lists them in none of the orders their IDs,
# their titles or when each was made give, and ABC-122 was made second. $1,
# a jq filter, changes the card before it is sent.
place_answer() {
  jq -cn '
    {identifier: "ABC-122",
     parent: {identifier: "ABC-100", title: "Orders",
       children: {nodes: [
         {identifier: "ABC-124", title: "Order notes", createdAt: "2024-03-01T08:00:00.000Z",
          state: {name: "Todo", type: "unstarted"}},
         {identifier: "ABC-130", title: "Order list", createdAt: "2024-02-29T23:59:59.000Z",
          state: {name: "Done", type: "completed"}},
         {identifier: "ABC-122", title: "Export orders as CSV", createdAt: "2024-03-01T07:59:59.500Z",
          state: {name: "In Progress", type: "started"}}],
         pageInfo: {hasNextPage: false}}},
     children: {nodes: [], pageInfo: {hasNextPage: false}}}
    | '"${1:-.}"'
    | {data: {issues: {nodes: [.]}}}'
}
# ABC-122's own sub-issues, for a slice that has slices of its own: two,
# which Linear lists newest first.
PLACE_OWN='.children.nodes = [
    {identifier: "ABC-142", title: "Export the totals", createdAt: "2024-03-05T09:00:00.000Z",
     state: {name: "Backlog", type: "backlog"}},
    {identifier: "ABC-141", title: "Export the rows", createdAt: "2024-03-05T08:00:00.000Z",
     state: {name: "Todo", type: "unstarted"}}]'
# The list linear place prints for ABC-122 as a slice of ABC-100.
PLACE_WORDS='Slice 2 of 3 of ABC-100 Orders
  ABC-130  Done  Order list
→ ABC-122  In Progress  Export orders as CSV
  ABC-124  Todo  Order notes'

# A slice's line names its place among its parent's slices, in the order they
# were made, and its parent by ID and title, starting with a capital, as a
# line does: Slice 2 of 3 of ABC-100 Orders, in words and in --json. That
# comes from one question to Linear, for the card by its team and number,
# with the key on stdin, which costs less than Linear lets a question cost
# (question_cost).
case_linear_place_names_a_slices_place_and_parent() {
  local cost
  saved_key; stub_linear; linear_answers "$(place_answer)" "$(place_answer)"
  out=$("$E" linear place abc-122) || fail "linear place exited non-zero: $out"
  [ "$(printf '%s\n' "$out" | sed -n 1p)" = 'Slice 2 of 3 of ABC-100 Orders' ] || fail "printed: $out"
  [ "$(curl_count)" = 1 ] || fail "asked Linear $(curl_count) times, not once: $(curl_calls)"
  [ "$(sent_body 1 | jq -c '.variables')" = '{"team":"ABC","number":122}' ] || fail "asked for: $(sent_body 1)"
  [ "$(key_given_to_curl)" = "$KEY" ] || fail "curl was not given the key on stdin"
  if ! cost=$(sent_body 1 | question_cost 2>&1); then
    fail "could not count the cost of the question: $cost"
  elif [ "$cost" -gt 10000 ]; then
    fail "the question would cost $cost, over Linear's cap of 10,000: $(sent_body 1 | jq -r .query)"
  fi
  out=$("$E" linear place ABC-122 --json) || fail "linear place --json exited non-zero: $out"
  [ "$(printf '%s' "$out" | jq -c '[.card, .parent, [.lists[].line]]')" = \
    '["ABC-122",{"id":"ABC-100","title":"Orders"},["Slice 2 of 3 of ABC-100 Orders"]]' ] || fail "the JSON is: $out"
}

# Under that line, every slice of the parent, oldest first, in the order they
# were made, which is the order linear slices makes a card's slices in,
# whatever order Linear lists them in, each with its ID, its status and its
# title, and the card's own row marked: with → in place of the two spaces in
# words, and with current, on it alone, in --json. --json is one line, for a
# mod, compared whole, keys in order. Linear is asked for the parent's
# sub-issues with when each was made and its status.
case_linear_place_lists_every_slice_in_the_order_made() {
  saved_key; stub_linear; linear_answers "$(place_answer)" "$(place_answer)"
  out=$("$E" linear place ABC-122) || fail "linear place exited non-zero: $out"
  [ "$out" = "$PLACE_WORDS" ] || fail "printed: $out"
  out=$("$E" linear place ABC-122 --json) || fail "linear place --json exited non-zero: $out"
  [ "$(printf '%s\n' "$out" | grep -c '')" = 1 ] || fail "the JSON is not one line: $out"
  [ "$out" = "$(jq -cn '{card: "ABC-122", parent: {id: "ABC-100", title: "Orders"},
      lists: [{line: "Slice 2 of 3 of ABC-100 Orders", slices: [
        {id: "ABC-130", title: "Order list", status: {name: "Done", type: "completed"}, current: false},
        {id: "ABC-122", title: "Export orders as CSV", status: {name: "In Progress", type: "started"}, current: true},
        {id: "ABC-124", title: "Order notes", status: {name: "Todo", type: "unstarted"}, current: false}]}]}')" ] ||
    fail "the JSON is: $out"
  case $(sent_body 1 | jq -r '.query' | tr -s ' \n' ' ') in
    *'parent { identifier title children(first: 50) { nodes { identifier title createdAt state { name type } } pageInfo { hasNextPage } } }'*) ;;
    *) fail "did not ask for the parent's sub-issues, each with when it was made and its status: $(sent_body 1 | jq -r '.query')" ;;
  esac
}

# A card with slices of its own lists them the same way, under a line that
# counts them, with no row marked, since none of them is the card. A slice
# that has slices of its own lists them after its place among its parent's.
# One slice is 1 slice.
case_linear_place_lists_a_cards_own_slices() {
  local parent='.identifier = "ABC-100" | .children = .parent.children | .parent = null'
  saved_key; stub_linear
  linear_answers "$(place_answer "$parent")" "$(place_answer "$parent")"
  out=$("$E" linear place ABC-100) || fail "linear place exited non-zero: $out"
  [ "$out" = '3 slices
  ABC-130  Done  Order list
  ABC-122  In Progress  Export orders as CSV
  ABC-124  Todo  Order notes' ] || fail "printed: $out"
  out=$("$E" linear place ABC-100 --json) || fail "linear place --json exited non-zero: $out"
  [ "$(printf '%s' "$out" | jq -c '[.card, .parent, [.lists[] | .line, [.slices[] | .id, .current]]]')" = \
    '["ABC-100",null,["3 slices",["ABC-130",false,"ABC-122",false,"ABC-124",false]]]' ] || fail "the JSON is: $out"
  fresh_answers "$(place_answer "$PLACE_OWN")" "$(place_answer "$PLACE_OWN")"
  out=$("$E" linear place ABC-122) || fail "linear place exited non-zero for a slice with slices: $out"
  [ "$out" = "$PLACE_WORDS
2 slices
  ABC-141  Todo  Export the rows
  ABC-142  Backlog  Export the totals" ] || fail "printed for a slice with slices: $out"
  out=$("$E" linear place ABC-122 --json) || fail "linear place --json exited non-zero for a slice with slices: $out"
  [ "$(printf '%s' "$out" | jq -c '[.lists[] | .line, [.slices[] | select(.current) | .id]]')" = \
    '["Slice 2 of 3 of ABC-100 Orders",["ABC-122"],"2 slices",[]]' ] || fail "the JSON for a slice with slices is: $out"
  fresh_answers "$(place_answer "$PLACE_OWN | .children.nodes |= .[:1] | .parent = null")"
  out=$("$E" linear place ABC-122) || fail "linear place exited non-zero for a card with one slice: $out"
  [ "$out" = '1 slice
  ABC-142  Backlog  Export the totals' ] || fail "printed for a card with one slice: $out"
}

# A card with neither a parent nor slices of its own has no list, and says
# so in words, so that a reader can tell it has none.
case_linear_place_gives_no_list_for_a_card_with_neither() {
  saved_key; stub_linear; linear_answers "$(place_answer '.parent = null')" "$(place_answer '.parent = null')"
  out=$("$E" linear place ABC-122) || fail "linear place exited non-zero: $out"
  [ "$out" = 'ABC-122 is not a slice and has no slices of its own.' ] || fail "printed: $out"
  out=$("$E" linear place ABC-122 --json) || fail "linear place --json exited non-zero: $out"
  [ "$out" = '{"card":"ABC-122","parent":null,"lists":[]}' ] || fail "the JSON is: $out"
}

# The card and its parent are anyone's text. In words, a control character
# becomes a space, as in linear read, and so it does on a list's line, which
# is one line in --json too; the titles and statuses in --json come as
# Linear gave them.
case_linear_place_keeps_control_characters_out_of_the_text() {
  local odd='.parent.title = "Ord\ners\u001b[2J" | .parent.children.nodes[0].title = "Order\u0007notes"
    | .parent.children.nodes[1].state.name = "Do\tne"'
  saved_key; stub_linear; linear_answers "$(place_answer "$odd")" "$(place_answer "$odd")"
  out=$("$E" linear place ABC-122) || fail "linear place exited non-zero: $out"
  [ "$out" = 'Slice 2 of 3 of ABC-100 Ord ers [2J
  ABC-130  Do ne  Order list
→ ABC-122  In Progress  Export orders as CSV
  ABC-124  Todo  Order notes' ] || fail "printed: $(printf '%s' "$out" | od -c | head -n 20)"
  out=$("$E" linear place ABC-122 --json) || fail "linear place --json exited non-zero: $out"
  [ "$(printf '%s' "$out" | jq -c '[.lists[0].line, .parent.title, .lists[0].slices[2].title, .lists[0].slices[0].status.name]')" = \
    '["Slice 2 of 3 of ABC-100 Ord ers [2J","Ord\ners\u001b[2J","Order\u0007notes","Do\tne"]' ] || fail "the JSON is: $out"
}

# Linear gives so many sub-issues at a time. When it says the card, or its
# parent, has more, a list of what came would pass for the whole, so nothing
# is printed, and it says which card has more, as linear read does. Each
# card's sub-issues are asked for 50 at a time.
case_linear_place_says_when_linear_has_more_than_it_read() {
  local more
  saved_key; stub_linear
  for more in '.parent.children ABC-100' '.children ABC-122'; do
    fresh_answers "$(place_answer "${more% *}.pageInfo.hasNextPage = true")"
    out=$("$E" linear place ABC-122 --json 2>"$TMP/err") && fail "exited zero with more of ${more#* }'s sub-issues in Linear"
    [ -z "$out" ] || fail "printed part of ${more#* }'s slices: $out"
    case $(cat "$TMP/err") in *"${more#* } has more than 50 sub-issues"*) ;; *) fail "did not say ${more#* } has more: $(cat "$TMP/err")" ;; esac
  done
  [ "$(sent_body 1 | jq -r '.query' | grep -o 'children(first: 50)' | grep -c '')" = 2 ] ||
    fail "did not ask for 50 sub-issues of the card and of its parent: $(sent_body 1 | jq -r '.query')"
}

case_linear_place_refuses_a_card_linear_does_not_have() {
  saved_key; stub_linear; linear_answers "$NO_CARD"
  out=$("$E" linear place ABC-999 2>&1) && fail "exited zero for a card Linear does not have"
  case $out in *"Linear has no card ABC-999"*) ;; *) fail "did not say Linear has no such card: $out" ;; esac
}

# An answer that is not in a form ocnus knows is not one it lists, and nor is
# one whose parent's sub-issues do not hold the card, which no answer from
# Linear is.
case_linear_place_refuses_an_answer_it_cannot_read() {
  local answer
  saved_key; stub_linear
  for answer in '{"data":{"issues":null}}' "$(place_answer '.parent.children.nodes = null')" \
      "$(place_answer '.parent.children.nodes[0].state = null')" "$(place_answer 'del(.parent.children.nodes[1].createdAt)')" \
      "$(place_answer '.parent.title = 7')" "$(place_answer '.children = null')" \
      "$(place_answer '.parent.children.nodes |= map(select(.identifier != "ABC-122"))')"; do
    fresh_answers "$answer"
    out=$("$E" linear place ABC-122 2>"$TMP/err") && fail "exited zero on the answer: $answer"
    [ -z "$out" ] || fail "printed on the answer $answer: $out"
    grep -q 'not one ocnus can read' "$TMP/err" || fail "did not say the answer cannot be read: $(cat "$TMP/err")"
  done
}

case_linear_place_refuses_what_is_not_a_place() {
  saved_key; stub_linear; linear_answers "$(place_answer)"
  "$E" linear place >/dev/null 2>&1 && fail "accepted no card"
  "$E" linear place ABC >/dev/null 2>&1 && fail "accepted 'ABC'"
  "$E" linear place ABC-122 --yaml >/dev/null 2>&1 && fail "accepted --yaml"
  "$E" linear place ABC-122 --json extra >/dev/null 2>&1 && fail "accepted a third word"
  [ "$(curl_count)" = 0 ] || fail "asked Linear before refusing: $(curl_calls)"
}

# The opened agent shows what these say in the list's place, so that a slice
# never looks like a card with no parent: each exits non-zero, with nothing
# on stdout and why on stderr.
case_linear_place_without_a_key_says_how_to_save_one() {
  stub_linear; linear_answers "$(place_answer)"
  out=$("$E" linear place ABC-122 --json 2>"$TMP/err") && fail "exited zero with no key saved"
  [ -z "$out" ] || fail "printed on stdout: $out"
  case $(cat "$TMP/err") in *"no Linear key is saved"*"ocnus linear key"*) ;; *) fail "did not say how to save a key: $(cat "$TMP/err")" ;; esac
  [ "$(curl_count)" = 0 ] || fail "asked Linear with no key: $(curl_calls)"
}

case_linear_place_with_a_rejected_key_says_so() {
  saved_key; stub_linear; linear_answers "$REJECTED"; linear_status 401
  out=$("$E" linear place ABC-122 --json 2>"$TMP/err") && fail "exited zero with a rejected key"
  [ -z "$out" ] || fail "printed on stdout: $out"
  case $(cat "$TMP/err") in *"Linear rejected the key"*) ;; *) fail "did not say Linear rejected the key: $(cat "$TMP/err")" ;; esac
  case $(cat "$TMP/err") in *"$KEY"*) fail "printed the key: $(cat "$TMP/err")" ;; esac
}

case_linear_place_says_when_linear_is_out_of_reach() {
  saved_key; stub_linear; echo 6 > "$TMP/linear/exit"
  out=$("$E" linear place ABC-122 --json 2>"$TMP/err") && fail "exited zero with Linear out of reach"
  [ -z "$out" ] || fail "printed on stdout: $out"
  case $(cat "$TMP/err") in *"could not reach Linear"*) ;; *) fail "did not say Linear could not be reached: $(cat "$TMP/err")" ;; esac
}

# ocnus help lists the command, and the opened agent's part of the needs-you
# mod's docs file, herdr/guide/mods/needs-you.md, names it, says what it
# prints for a card with neither a parent nor slices, and names each key of
# its JSON, read from the JSON itself, for a slice that has slices of its
# own, which has every key. The case's copy of the repo has no docs, so they
# are read where the tests are.
case_linear_place_is_in_the_docs() {
  local help part key keys doc=herdr/guide/mods/needs-you.md
  help=$("$E" help) || fail "help exited non-zero"
  case $help in *'ocnus linear place <card> [--json]'*) ;; *) fail "ocnus help does not list linear place" ;; esac
  part=$(awk '/^## The opened agent$/{ on = 1; next } on && /^##/{ exit } on' "$ROOT/$doc")
  [ -n "$part" ] || { fail "$doc has no part called The opened agent"; return; }
  for key in '`ocnus linear place <card> --json`' 'is not a slice and has no slices of its own.'; do
    case $part in *"$key"*) ;; *) fail "The opened agent in $doc does not say: $key" ;; esac
  done
  saved_key; stub_linear; linear_answers "$(place_answer "$PLACE_OWN")"
  out=$("$E" linear place ABC-122 --json) || { fail "linear place --json exited non-zero: $out"; return; }
  keys=$(printf '%s' "$out" | jq -r '[paths | .[-1] | strings] | unique | .[]')
  [ -n "$keys" ] || { fail "could not read the keys of the JSON: $out"; return; }
  for key in $keys; do
    case $part in *"\`$key\`"*) ;; *) fail "The opened agent in $doc does not name the key \`$key\`" ;; esac
  done
}

# --- making a card's slices: linear slices ----------------------------------

# The slices sdlc-breakdown gives for card ABC-122: a line "<n>. <name>" for
# each, and below it, indented, a needs: line, with none or the numbers of
# the slices before it that it needs, then its description, here with a
# blank line between two slices and a description of two lines. Slice 1
# needs none, slice 2 needs slice 1, and slice 3 needs both.
SLICES='1. Staff can add a note to an order
   needs: none
   A staff member can add a note to an order and see the notes on it.
2. Staff can edit and delete their own notes
   needs: 1
   A staff member can change or remove a note they wrote.

3. A note can be shown to the customer
   needs: 1, 2
   A staff member can mark a note as one the customer sees,
   and the customer sees it on their order page.'
SLICE_1='Staff can add a note to an order'
SLICE_2='Staff can edit and delete their own notes'
SLICE_3='A note can be shown to the customer'

# Linear's answer to the slices' question: card ABC-122, in team ABC, with
# a Bug label and the type $1 (a label in the Type group, none when it is
# empty, feat when it is not given), and its sub-issues ($2, a JSON list of
# slice_child's, or none). $3, a jq filter, changes the card before it is
# sent.
slices_answer() {
  jq -cn --arg type "${1-feat}" --argjson subs "${2:-[]}" '
    {id: "uuid-122", identifier: "ABC-122", parent: null, team: {id: "team-abc", key: "ABC"},
     labels: {nodes: ([{id: "abc-bug", name: "Bug", parent: null}]
       + (if $type == "" then [] else [{id: ("abc-" + $type), name: $type, parent: {name: "Type"}}] end))},
     children: {nodes: $subs, pageInfo: {hasNextPage: false}}}
    | '"${3:-.}"'
    | {data: {issues: {nodes: [.]}}}'
}
# A sub-issue of ABC-122 as the slices' question lists it: ABC-$1, titled
# $2, and blocked by the cards whose numbers are in $3, apart by spaces. Each
# also has a relation of another kind, which is no blocker.
slice_child() {
  jq -cn --arg n "$1" --arg title "$2" --arg blockers "${3:-}" '
    {id: ("uuid-" + $n), identifier: ("ABC-" + $n), title: $title,
     inverseRelations: {nodes: ([{type: "related", issue: {id: "uuid-999"}}]
       + [$blockers | split(" ")[] | select(. != "") | {type: "blocks", issue: {id: ("uuid-" + .)}}])}}'
}
# Linear's answer to making a slice: ABC-$1, titled $2, a sub-issue of
# ABC-122 of the type $3 (feat when it is not given).
slice_made() {
  jq -cn --arg n "$1" --arg title "$2" --arg type "${3:-feat}" '
    {data: {issueCreate: {success: true, issue: {id: ("uuid-" + $n), identifier: ("ABC-" + $n), title: $title,
      parent: {id: "uuid-122"}, labels: {nodes: [{id: "abc-bug"}, {id: ("abc-" + $type)}]}}}}}'
}
# Linear's answer to marking ABC-$2 as blocked by ABC-$1.
slice_blocked() {
  jq -cn --arg from "$1" --arg to "$2" '
    {data: {issueRelationCreate: {success: true, issueRelation: {type: "blocks",
      issue: {id: ("uuid-" + $from)}, relatedIssue: {id: ("uuid-" + $to)}}}}}'
}

# Each slice is made under the card, in order: the card's team, its type
# alone of its labels, the slice's name and description, without its needs:
# line. Each is then marked as blocked by each slice it needs, and by no
# other: an independent slice by none.
case_linear_slices_makes_each_slice_under_the_card() {
  local four
  saved_key; stub_linear
  linear_answers "$(slices_answer)" \
    "$(slice_made 123 "$SLICE_1")" \
    "$(slice_made 124 "$SLICE_2")" "$(slice_blocked 123 124)" \
    "$(slice_made 125 "$SLICE_3")" "$(slice_blocked 123 125)" "$(slice_blocked 124 125)"
  out=$(printf '%s\n' "$SLICES" | "$E" linear slices abc-122) || fail "linear slices exited non-zero: $out"
  [ "$(curl_count)" = 7 ] || fail "asked Linear $(curl_count) times, not 7: $(curl_calls)"
  [ "$(sent_body 1 | jq -c '.variables')" = '{"team":"ABC","number":122}' ] ||
    fail "did not ask for the card by its team and number: $(sent_body 1)"
  got=$(sent_inputs issueCreate)
  want="{\"teamId\":\"team-abc\",\"parentId\":\"uuid-122\",\"labelIds\":[\"abc-feat\"],\"title\":\"$SLICE_1\",\"description\":\"A staff member can add a note to an order and see the notes on it.\"}
{\"teamId\":\"team-abc\",\"parentId\":\"uuid-122\",\"labelIds\":[\"abc-feat\"],\"title\":\"$SLICE_2\",\"description\":\"A staff member can change or remove a note they wrote.\"}
{\"teamId\":\"team-abc\",\"parentId\":\"uuid-122\",\"labelIds\":[\"abc-feat\"],\"title\":\"$SLICE_3\",\"description\":\"A staff member can mark a note as one the customer sees,\\nand the customer sees it on their order page.\"}"
  [ "$got" = "$want" ] || fail "made the slices with: $got"
  # Slice 1 needs none, so nothing blocks it; slice 2 is blocked by slice 1,
  # and slice 3 by slices 1 and 2.
  got=$(sent_inputs issueRelationCreate)
  want='{"issueId":"uuid-123","relatedIssueId":"uuid-124","type":"blocks"}
{"issueId":"uuid-123","relatedIssueId":"uuid-125","type":"blocks"}
{"issueId":"uuid-124","relatedIssueId":"uuid-125","type":"blocks"}'
  [ "$got" = "$want" ] || fail "set the blockers: $got"
  # A slice is blocked only once it is made, right after.
  case $(curl_calls | sed -n '4p') in *issueRelationCreate*) ;; *) fail "did not block slice 2 right after making it: $(curl_calls)" ;; esac
  [ "$out" = "Slice 1 of 3: ABC-123 $SLICE_1 (made, independent)
Slice 2 of 3: ABC-124 $SLICE_2 (made, blocked by ABC-123)
Slice 3 of 3: ABC-125 $SLICE_3 (made, blocked by ABC-123 and ABC-124)" ] || fail "did not say what it made: $out"
  # A later slice can be independent too, and a slice can need slices other
  # than the one before it, given in any order: slice 2 needs none, slice 3
  # needs slice 2, and slice 4 needs all three before it.
  four="1. $SLICE_1
   needs: none
   First.
2. $SLICE_2
   needs: none
   Second.
3. $SLICE_3
   needs: 2
   Third.
4. Staff are told of a note on their order
   needs: 3, 1, 2
   Fourth."
  fresh_answers "$(slices_answer)" "$(slice_made 123 "$SLICE_1")" "$(slice_made 124 "$SLICE_2")" \
    "$(slice_made 125 "$SLICE_3")" "$(slice_blocked 124 125)" \
    "$(slice_made 126 'Staff are told of a note on their order')" \
    "$(slice_blocked 123 126)" "$(slice_blocked 124 126)" "$(slice_blocked 125 126)"
  out=$(printf '%s\n' "$four" | "$E" linear slices ABC-122) || fail "linear slices exited non-zero for four slices: $out"
  [ "$(curl_count)" = 9 ] || fail "asked Linear $(curl_count) times for four slices, not 9: $(curl_calls)"
  got=$(sent_inputs issueRelationCreate)
  want='{"issueId":"uuid-124","relatedIssueId":"uuid-125","type":"blocks"}
{"issueId":"uuid-123","relatedIssueId":"uuid-126","type":"blocks"}
{"issueId":"uuid-124","relatedIssueId":"uuid-126","type":"blocks"}
{"issueId":"uuid-125","relatedIssueId":"uuid-126","type":"blocks"}'
  [ "$got" = "$want" ] || fail "set the blockers of four slices: $got"
  [ "$out" = "Slice 1 of 4: ABC-123 $SLICE_1 (made, independent)
Slice 2 of 4: ABC-124 $SLICE_2 (made, independent)
Slice 3 of 4: ABC-125 $SLICE_3 (made, blocked by ABC-124)
Slice 4 of 4: ABC-126 Staff are told of a note on their order (made, blocked by ABC-123, ABC-124 and ABC-125)" ] ||
    fail "did not say what it made of four slices: $out"
}

# A run that stopped partway left slices 1 and 2, but not 2's blocker, and
# someone has made a sub-issue by hand. A run again makes slice 3 alone, adds
# the blockers, and names the other sub-issue, which it leaves alone. A run
# with every slice there, and slice 3 blocked by slice 2 and not yet by slice
# 1, adds that blocker alone. A run when all are there makes nothing.
case_linear_slices_makes_only_the_missing_slices() {
  saved_key; stub_linear
  linear_answers "$(slices_answer feat "[$(slice_child 123 "$SLICE_1"),$(slice_child 130 'Fix the notes font'),$(slice_child 124 "$SLICE_2")]")" \
    "$(slice_blocked 123 124)" "$(slice_made 125 "$SLICE_3")" "$(slice_blocked 123 125)" "$(slice_blocked 124 125)"
  out=$(printf '%s\n' "$SLICES" | "$E" linear slices ABC-122) || fail "linear slices exited non-zero: $out"
  [ "$(curl_count)" = 5 ] || fail "asked Linear $(curl_count) times, not 5: $(curl_calls)"
  got=$(sent_inputs issueCreate | jq -r '.title')
  [ "$got" = "$SLICE_3" ] || fail "made slices other than slice 3: $got"
  got=$(sent_inputs issueRelationCreate)
  want='{"issueId":"uuid-123","relatedIssueId":"uuid-124","type":"blocks"}
{"issueId":"uuid-123","relatedIssueId":"uuid-125","type":"blocks"}
{"issueId":"uuid-124","relatedIssueId":"uuid-125","type":"blocks"}'
  [ "$got" = "$want" ] || fail "set the blockers: $got"
  ! grep -q 'uuid-130' <<<"$(curl_calls)" || fail "changed the sub-issue made by hand: $(curl_calls)"
  [ "$out" = "Slice 1 of 3: ABC-123 $SLICE_1 (there already)
Slice 2 of 3: ABC-124 $SLICE_2 (there already, now blocked by ABC-123)
Slice 3 of 3: ABC-125 $SLICE_3 (made, blocked by ABC-123 and ABC-124)
Left alone: ABC-130 Fix the notes font, a sub-issue of ABC-122 that is not one of its slices" ] ||
    fail "did not say what it made and what it left: $out"
  fresh_answers "$(slices_answer feat "[$(slice_child 123 "$SLICE_1"),$(slice_child 124 "$SLICE_2" 123),$(slice_child 125 "$SLICE_3" 124)]")" \
    "$(slice_blocked 123 125)"
  out=$(printf '%s\n' "$SLICES" | "$E" linear slices ABC-122) || fail "linear slices exited non-zero with a blocker missing: $out"
  [ "$(curl_count)" = 2 ] || fail "asked Linear $(curl_count) times with a blocker missing, not twice: $(curl_calls)"
  got=$(sent_inputs issueRelationCreate)
  [ "$got" = '{"issueId":"uuid-123","relatedIssueId":"uuid-125","type":"blocks"}' ] ||
    fail "with a blocker missing, set the blockers: $got"
  [ "$out" = "Slice 1 of 3: ABC-123 $SLICE_1 (there already)
Slice 2 of 3: ABC-124 $SLICE_2 (there already)
Slice 3 of 3: ABC-125 $SLICE_3 (there already, now blocked by ABC-123)" ] ||
    fail "did not say which blocker it added: $out"
  fresh_answers "$(slices_answer feat "[$(slice_child 123 "$SLICE_1"),$(slice_child 124 "$SLICE_2" 123),$(slice_child 125 "$SLICE_3" '124 123')]")"
  out=$(printf '%s\n' "$SLICES" | "$E" linear slices ABC-122) || fail "linear slices exited non-zero with every slice there: $out"
  [ "$(curl_count)" = 1 ] || fail "changed something with every slice there: $(curl_calls)"
  [ "$out" = "Slice 1 of 3: ABC-123 $SLICE_1 (there already)
Slice 2 of 3: ABC-124 $SLICE_2 (there already)
Slice 3 of 3: ABC-125 $SLICE_3 (there already)" ] || fail "did not say every slice is there: $out"
}

# Linear goes after slice 2 is made and before it is blocked. The command
# says what it made, and why it stopped; a run again finds slices 1 and 2 by
# their names and makes the rest.
case_linear_slices_says_what_it_made_when_linear_goes_partway() {
  saved_key; stub_linear
  linear_answers "$(slices_answer)" "$(slice_made 123 "$SLICE_1")" "$(slice_made 124 "$SLICE_2")"
  linear_gone_from 4
  out=$(printf '%s\n' "$SLICES" | "$E" linear slices ABC-122 2>"$TMP/err") && fail "exited zero when Linear went partway"
  [ "$out" = "Slice 1 of 3: ABC-123 $SLICE_1 (made, independent)" ] || fail "did not say what it made: $out"
  case $(cat "$TMP/err") in
    *"made slice 2 of 3, $SLICE_2, as ABC-124, but could not mark it as blocked by ABC-123: could not reach Linear (curl: (6) Could not resolve host: api.linear.app)"*"Run this again with the same slices"*) ;;
    *) fail "did not say where it stopped, and to run it again: $(cat "$TMP/err")" ;;
  esac
  # Linear is back.
  rm -f "$TMP/linear/exit-from"
  fresh_answers "$(slices_answer feat "[$(slice_child 123 "$SLICE_1"),$(slice_child 124 "$SLICE_2")]")" \
    "$(slice_blocked 123 124)" "$(slice_made 125 "$SLICE_3")" "$(slice_blocked 123 125)" "$(slice_blocked 124 125)"
  out=$(printf '%s\n' "$SLICES" | "$E" linear slices ABC-122) || fail "the run again exited non-zero: $out"
  [ "$(sent_inputs issueCreate | jq -r '.title')" = "$SLICE_3" ] || fail "the run again made: $(sent_inputs issueCreate)"
  case $out in *"Slice 3 of 3: ABC-125 $SLICE_3 (made, blocked by ABC-123 and ABC-124)") ;; *) fail "the run again did not make slice 3: $out" ;; esac
}

# A key with Read permission alone reads the card, and is refused the first
# slice. The command says what Linear said, so the skill can make the slices
# with its own tools, and it makes nothing more.
case_linear_slices_with_a_key_without_write_says_so() {
  saved_key; stub_linear
  linear_answers "$(slices_answer)" "$NO_WRITE"
  linear_status_at 2 400
  out=$(printf '%s\n' "$SLICES" | "$E" linear slices ABC-122 2>&1) && fail "exited zero when Linear refused the change: $out"
  case $out in
    *'Linear answered with an error: Invalid scope: `write` required'*) ;;
    *) fail "did not say Linear answered with an error: $out" ;;
  esac
  case $out in *'Slice 1 of 3:'*) fail "said it made a slice: $out" ;; esac
  [ "$(curl_count)" = 2 ] || fail "went on after Linear refused the first slice: $(curl_calls)"
}

# Every slice's name, needs: line and description are checked before Linear
# is asked.
case_linear_slices_refuses_what_is_not_a_list_of_slices() {
  saved_key; stub_linear
  local bad
  for bad in "1. $SLICE_1
   needs: none
   One slice alone." \
    "1. $SLICE_1
   needs: none
   First.
3. $SLICE_3
   needs: 1
   Third." \
    "1. $SLICE_1
   needs: none
   First.
2. $SLICE_1
   needs: 1
   The same name." \
    "1. $SLICE_1
   needs: none
   First.
2. $SLICE_2
   needs: 1" \
    "1. $SLICE_1
   needs: none
   First.
This line is in no slice.
2. $SLICE_2
   needs: 1
   Second." \
    "Slices:
1. $SLICE_1
   needs: none
   First.
2. $SLICE_2
   needs: 1
   Second." \
    "1.
   needs: none
   First.
2. $SLICE_2
   needs: 1
   Second." \
    "1. $SLICE_1
   First.
2. $SLICE_2
   Second." \
    "1. $SLICE_1
   needs: none
   First.
needs: 1
2. $SLICE_2
   Second." \
    "1. $SLICE_1
   needs: none
   First.
2. $SLICE_2
   Second.
   needs: 1" \
    "1. $SLICE_1
   needs: none
   First.
2. $SLICE_2
   needs: 2
   Second." \
    "1. $SLICE_1
   needs: 2
   First.
2. $SLICE_2
   needs: none
   Second." \
    "1. $SLICE_1
   needs: none
   First.
2. $SLICE_2
   needs: 1, 3
   Second." \
    "1. $SLICE_1
   needs: none
   First.
2. $SLICE_2
   needs: 0
   Second." \
    "1. $SLICE_1
   needs: none
   First.
2. $SLICE_2
   needs: 1 and none
   Second." \
    "1. $SLICE_1
   needs:
   First.
2. $SLICE_2
   needs: 1
   Second." \
    ''; do
    out=$(printf '%s\n' "$bad" | "$E" linear slices ABC-122 2>&1) && fail "accepted the slices: $bad"
    case $out in *"Nothing was made"*) ;; *) fail "did not say nothing was made: $out" ;; esac
  done
  printf '%s\n' "$SLICES" | "$E" linear slices ABC >/dev/null 2>&1 && fail "accepted the card 'ABC'"
  printf '%s\n' "$SLICES" | "$E" linear slices >/dev/null 2>&1 && fail "accepted no card"
  printf '%s\n' "$SLICES" | "$E" linear slices ABC-122 --replace >/dev/null 2>&1 && fail "accepted --replace"
  [ "$(curl_count)" = 0 ] || fail "asked Linear before refusing: $(curl_calls)"
}

# Each refusal names what is wrong: for a needs: line, the slice, and the
# slice it names that it cannot need.
case_linear_slices_says_what_is_wrong_with_the_slices() {
  local none='   needs: none' one='   needs: 1'
  saved_key; stub_linear
  out=$(printf '%s\n' "1. $SLICE_1" "$none" '   First.' | "$E" linear slices ABC-122 2>&1)
  case $out in *"two slices or more"*) ;; *) fail "did not ask for two slices or more: $out" ;; esac
  out=$(printf '%s\n' "1. $SLICE_1" "$none" '   First.' "3. $SLICE_3" "$one" '   Third.' | "$E" linear slices ABC-122 2>&1)
  case $out in *"numbered 1, 3"*) ;; *) fail "did not give the numbers out of order: $out" ;; esac
  out=$(printf '%s\n' "1. $SLICE_1" "$none" '   First.' "2. $SLICE_1" "$one" '   Again.' | "$E" linear slices ABC-122 2>&1)
  case $out in *"'$SLICE_1' is given twice"*) ;; *) fail "did not name the slice given twice: $out" ;; esac
  out=$(printf '%s\n' "1. $SLICE_1" "$none" '   First.' "2. $SLICE_2" "$one" | "$E" linear slices ABC-122 2>&1)
  case $out in *"slice 2, $SLICE_2, has no description"*) ;; *) fail "did not name the slice with no description: $out" ;; esac
  out=$(printf '%s\n' "1. $SLICE_1" "$none" '   First.' 'Stray.' "2. $SLICE_2" "$one" '   Second.' | "$E" linear slices ABC-122 2>&1)
  case $out in *"line 4 "*) ;; *) fail "did not name the line in no slice: $out" ;; esac
  out=$(printf '%s\n' "1. $SLICE_1" "$none" '   First.' "2. $SLICE_2" '   Second.' | "$E" linear slices ABC-122 2>&1)
  case $out in
    *"slice 2, $SLICE_2, has no needs: line"*"needs: none"*"needs: 1, 2"*"Nothing was made"*) ;;
    *) fail "did not name the slice with no needs: line, and say how to write one: $out" ;;
  esac
  out=$(printf '%s\n' "1. $SLICE_1" "$none" '   First.' "2. $SLICE_2" '   needs: the first one' '   Second.' | "$E" linear slices ABC-122 2>&1)
  case $out in
    *"slice 2, $SLICE_2, needs 'the first one'"*"neither none nor"*"Nothing was made"*) ;;
    *) fail "did not name the needs: line it could not read: $out" ;;
  esac
  out=$(printf '%s\n' "1. $SLICE_1" "$none" '   First.' "2. $SLICE_2" '   needs: 1, 2' '   Second.' | "$E" linear slices ABC-122 2>&1)
  case $out in *"slice 2, $SLICE_2, needs itself"*"Nothing was made"*) ;; *) fail "did not say slice 2 needs itself: $out" ;; esac
  out=$(printf '%s\n' "1. $SLICE_1" '   needs: 3' '   First.' "2. $SLICE_2" "$none" '   Second.' "3. $SLICE_3" "$one" '   Third.' |
    "$E" linear slices ABC-122 2>&1)
  case $out in
    *"slice 1, $SLICE_1, needs slice 3, which comes after it"*"Nothing was made"*) ;;
    *) fail "did not say slice 1 needs a later slice: $out" ;;
  esac
  out=$(printf '%s\n' "1. $SLICE_1" "$none" '   First.' "2. $SLICE_2" '   needs: 1, 7' '   Second.' | "$E" linear slices ABC-122 2>&1)
  case $out in
    *"slice 2, $SLICE_2, needs slice 7, which is not one of the 2 slices"*"Nothing was made"*) ;;
    *) fail "did not say slice 2 needs a slice the card does not have: $out" ;;
  esac
  [ "$(curl_count)" = 0 ] || fail "asked Linear before refusing: $(curl_calls)"
}

# The card has to have one type, since each slice gets it.
case_linear_slices_refuses_a_card_with_no_type() {
  saved_key; stub_linear
  linear_answers "$(slices_answer '')"
  out=$(printf '%s\n' "$SLICES" | "$E" linear slices ABC-122 2>&1) && fail "exited zero for a card with no type"
  case $out in *"ABC-122 has no type"*"ocnus linear type ABC-122"*"Nothing was made"*) ;; *) fail "did not say the card has no type: $out" ;; esac
  [ "$(curl_count)" = 1 ] || fail "made something: $(curl_calls)"
  fresh_answers "$(slices_answer feat '' '.labels.nodes += [{id: "abc-fix", name: "fix", parent: {name: "Type"}}]')"
  out=$(printf '%s\n' "$SLICES" | "$E" linear slices ABC-122 2>&1) && fail "exited zero for a card with two types"
  case $out in *"more than one type"*feat*fix*) ;; *) fail "did not say the card has two types: $out" ;; esac
  [ "$(curl_count)" = 1 ] || fail "made something: $(curl_calls)"
}

# Slices go one level deep.
case_linear_slices_refuses_a_card_that_is_a_sub_issue() {
  saved_key; stub_linear
  linear_answers "$(slices_answer feat '' '.parent = {identifier: "ABC-100"}')"
  out=$(printf '%s\n' "$SLICES" | "$E" linear slices ABC-122 2>&1) && fail "exited zero for a sub-issue"
  case $out in *"ABC-122 is itself a sub-issue, of ABC-100"*"Nothing was made"*) ;; *) fail "did not say the card is a sub-issue: $out" ;; esac
  [ "$(curl_count)" = 1 ] || fail "made something: $(curl_calls)"
}

# Two sub-issues of one slice's name: neither can be told for the slice.
case_linear_slices_refuses_two_sub_issues_of_a_slices_name() {
  saved_key; stub_linear
  linear_answers "$(slices_answer feat "[$(slice_child 123 "$SLICE_1"),$(slice_child 126 "$SLICE_1")]")"
  out=$(printf '%s\n' "$SLICES" | "$E" linear slices ABC-122 2>&1) && fail "exited zero with two sub-issues of one name"
  case $out in *"two sub-issues titled '$SLICE_1'"*ABC-123*ABC-126*"Nothing was made"*) ;; *) fail "did not name the two sub-issues: $out" ;; esac
  [ "$(curl_count)" = 1 ] || fail "made something: $(curl_calls)"
}

case_linear_slices_refuses_a_card_linear_does_not_have() {
  saved_key; stub_linear
  linear_answers "$NO_CARD"
  out=$(printf '%s\n' "$SLICES" | "$E" linear slices ABC-999 2>&1) && fail "exited zero for a card Linear does not have"
  case $out in *"Linear has no card ABC-999"*) ;; *) fail "did not say Linear has no such card: $out" ;; esac
  [ "$(curl_count)" = 1 ] || fail "made something: $(curl_calls)"
  # A card with more sub-issues than are read: which slices are there is not known.
  fresh_answers "$(slices_answer feat '' '.children.pageInfo.hasNextPage = true')"
  out=$(printf '%s\n' "$SLICES" | "$E" linear slices ABC-122 2>&1) && fail "exited zero with more sub-issues than it read"
  case $out in *"more than 50 sub-issues"*"Nothing was made"*) ;; *) fail "did not say the card has more sub-issues than it reads: $out" ;; esac
  [ "$(curl_count)" = 1 ] || fail "made something: $(curl_calls)"
}

# What Linear made is read back: a sub-issue of the card, with the slice's
# name and the card's type, and the blocker asked for.
case_linear_slices_checks_what_linear_made() {
  saved_key; stub_linear
  linear_answers "$(slices_answer)" "$(slice_made 123 "$SLICE_1" fix)"
  out=$(printf '%s\n' "$SLICES" | "$E" linear slices ABC-122 2>&1) && fail "exited zero when Linear made the slice of another type"
  case $out in *"ABC-123"*"without the type feat"*) ;; *) fail "did not say the slice lacks the type: $out" ;; esac
  [ "$(curl_count)" = 2 ] || fail "went on after a slice made wrong: $(curl_calls)"
  fresh_answers "$(slices_answer)" "$(slice_made 123 "$SLICE_1" | jq -c '.data.issueCreate.issue.parent = null')"
  out=$(printf '%s\n' "$SLICES" | "$E" linear slices ABC-122 2>&1) && fail "exited zero when Linear made the slice under no card"
  case $out in *"ABC-123"*"not as a sub-issue of ABC-122"*) ;; *) fail "did not say the slice is not under the card: $out" ;; esac
  fresh_answers "$(slices_answer)" "$(slice_made 123 'Another title')"
  out=$(printf '%s\n' "$SLICES" | "$E" linear slices ABC-122 2>&1) && fail "exited zero when Linear made the slice with another title"
  case $out in *"ABC-123"*"Another title"*) ;; *) fail "did not say the slice has another title: $out" ;; esac
  fresh_answers "$(slices_answer)" "$(slice_made 123 "$SLICE_1")" "$(slice_made 124 "$SLICE_2")" "$(slice_blocked 123 125)"
  out=$(printf '%s\n' "$SLICES" | "$E" linear slices ABC-122 2>&1) && fail "exited zero when Linear set another blocker"
  case $out in *"did not mark ABC-124 as blocked by ABC-123"*) ;; *) fail "did not say the blocker is not there: $out" ;; esac
}
