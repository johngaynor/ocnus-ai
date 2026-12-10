# Tests for asking Linear for one card: `task start`'s question about the
# card it starts, and `linear read`, which prints a card laid out as it is in
# Linear. No case reaches Linear: a stand-in curl answers from canned files
# (stub_linear, in helpers/linear.sh). Sourced by test/run.sh.

# What the Linear areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/linear.sh"

# --- asking for one card ----------------------------------------------------

# The repo's branches other than main, one per line.
task_branches() { git -C "$HOME/Dev/api" branch --format='%(refname:short)' | grep -v '^main$' || true; }

# Linear keeps a card as its team's key and a number, so that is how it is
# asked: once, with the key on stdin as for every question. The question
# after it is the card's move, once the task is made.
case_task_start_asks_linear_for_the_card_by_team_and_number() {
  card_asked "$(card_answer ABC-122 'Export orders' feat)"
  "$E" task start demo abc-122 >/dev/null || fail "task start exited non-zero"
  case $(curl_calls) in *'"team":"ABC"'*) ;; *) fail "did not ask for team ABC: $(curl_calls)" ;; esac
  case $(curl_calls) in *'"number":122'*) ;; *) fail "did not ask for number 122: $(curl_calls)" ;; esac
  [ "$(key_given_to_curl)" = "$KEY" ] || fail "curl was not given the key on stdin"
  case $(curl_calls) in *"$KEY"*) fail "passed the key to curl as an argument" ;; esac
  [ "$(curl_calls | grep -c 'labels')" = 1 ] || fail "asked Linear for the card $(curl_calls | grep -c 'labels') times"
  case $(curl_calls | head -n 1) in *labels*) ;; *) fail "the card was not the first question: $(curl_calls)" ;; esac
}

# The type is the card's label in the Type group. A label in another group,
# or in none, is not a type.
case_task_start_takes_the_type_from_the_type_group() {
  card_asked '{"data":{"issues":{"nodes":[{"identifier":"ABC-122","title":"Export orders","labels":{"nodes":[
    {"name":"urgent","parent":{"name":"Priority"}},{"name":"feat","parent":null},{"name":"fix","parent":{"name":"Type"}}]}}]}}}'
  "$E" task start demo ABC-122 >/dev/null || fail "task start exited non-zero"
  [ "$(task_branches)" = fix/abc-122-export-orders ] || fail "the task's branch is: $(task_branches)"
}

case_task_start_finds_no_type_outside_the_type_group() {
  card_asked '{"data":{"issues":{"nodes":[{"identifier":"ABC-122","title":"Export orders","labels":{"nodes":[
    {"name":"feat","parent":{"name":"Kind"}},{"name":"fix"}]}}]}}}'
  "$E" task start demo ABC-122 >/dev/null 2>"$TMP/err" && fail "started a card with no type"
  grep -q 'has no type' "$TMP/err" || fail "did not say the card has no type: $(cat "$TMP/err")"
  [ -z "$(task_branches)" ] || fail "made a branch: $(task_branches)"
}

# An answer with no list of cards in it is not Linear saying it has none.
case_task_start_says_when_linears_answer_cannot_be_read() {
  card_asked '{"data":{"issues":null}}'
  "$E" task start demo ABC-122 >/dev/null 2>"$TMP/err" && fail "exited zero on an answer it cannot read"
  grep -q 'not one ocnus can read' "$TMP/err" || fail "did not say the answer cannot be read: $(cat "$TMP/err")"
  if grep -q 'has no card' "$TMP/err"; then fail "said Linear has no such card: $(cat "$TMP/err")"; fi
}

case_task_start_says_when_linear_rejects_the_key() {
  card_asked "$REJECTED"; linear_status 401
  "$E" task start demo ABC-122 >/dev/null 2>"$TMP/err" && fail "exited zero with a rejected key"
  grep -q 'Linear rejected the key' "$TMP/err" || fail "did not say the key was rejected: $(cat "$TMP/err")"
  [ ! -e "$P/demo/tasks" ] || fail "made a tasks folder"
}

# --- reading a card: linear read --------------------------------------------

# Linear's answer when card ABC-122 is read whole, for linear read: its type
# and another label, a parent, a Linear project, a description with a
# folded section and an open one, two comments, the newer first and the older
# made by an app, two sub-issues, oldest first, each with when it was made,
# and no relations to other cards. $1, a jq filter, changes the card before
# it is sent.
READ_DESCRIPTION='Managers keep asking for the order list.

+++ ## Specification
**Why:** A manager can download the order list.
+++

## Breakdown
One piece.'
read_answer() {
  jq -cn --arg description "$READ_DESCRIPTION" '
    {identifier: "ABC-122", title: "Export orders as CSV",
     url: "https://linear.app/x/issue/ABC-122/export-orders-as-csv",
     description: $description,
     state: {name: "In Progress", type: "started"},
     labels: {nodes: [{name: "feat", parent: {name: "Type"}}, {name: "urgent", parent: null}],
              pageInfo: {hasNextPage: false}},
     parent: {identifier: "ABC-100", title: "Orders"},
     project: {name: "Shop"},
     comments: {nodes: [
       {body: "Approved.", createdAt: "2024-03-02T10:00:00.000Z", user: {name: "Ada Lovelace"}, botActor: null},
       {body: "Opened a pull request.\n\nhttps://github.com/x/y/pull/1", createdAt: "2024-03-01T09:30:00.000Z",
        user: null, botActor: {name: "GitHub"}}],
       pageInfo: {hasNextPage: false}},
     children: {nodes: [
       {identifier: "ABC-123", title: "Slice one", createdAt: "2024-02-20T08:00:00.000Z", state: {name: "Todo", type: "unstarted"}},
       {identifier: "ABC-124", title: "Slice two", createdAt: "2024-02-20T08:00:01.000Z", state: {name: "Backlog", type: "backlog"}}],
       pageInfo: {hasNextPage: false}},
     relations: {nodes: [], pageInfo: {hasNextPage: false}},
     inverseRelations: {nodes: [], pageInfo: {hasNextPage: false}}}
    | '"${1:-.}"'
    | {data: {issues: {nodes: [.]}}}'
}

# The card laid out as it is in Linear: its head, the description as written,
# its comments oldest first, and its sub-issues. Linear is asked once, for
# the card by its team and number, with the key on stdin.
case_linear_read_prints_the_card_laid_out() {
  saved_key; stub_linear; linear_answers "$(read_answer)"
  out=$("$E" linear read abc-122) || fail "linear read exited non-zero: $out"
  want="ABC-122  Export orders as CSV
Status: In Progress
Labels: feat, urgent
Parent: ABC-100  Orders
Project: Shop
URL:    https://linear.app/x/issue/ABC-122/export-orders-as-csv

$READ_DESCRIPTION

Comments (2)
  GitHub, 2024-03-01T09:30:00Z
    Opened a pull request.

    https://github.com/x/y/pull/1
  Ada Lovelace, 2024-03-02T10:00:00Z
    Approved.

Sub-issues (2)
  ABC-123  Todo  Slice one
  ABC-124  Backlog  Slice two"
  [ "$out" = "$want" ] || fail "printed: $out"
  [ "$(curl_count)" = 1 ] || fail "asked Linear $(curl_count) times, not once: $(curl_calls)"
  [ "$(sent_body 1 | jq -c '.variables')" = '{"team":"ABC","number":122}' ] || fail "asked for: $(sent_body 1)"
  [ "$(key_given_to_curl)" = "$KEY" ] || fail "curl was not given the key on stdin"
}

# A card with no labels, parent, description, comments or sub-issues still
# shows each part, so a reader can tell it has none. A card with no Linear
# project has no line for one, as with no parent.
case_linear_read_says_what_a_card_has_none_of() {
  saved_key; stub_linear
  linear_answers "$(read_answer '.labels.nodes = [] | .parent = null | .project = null | .description = null | .comments.nodes = [] | .children.nodes = []')"
  out=$("$E" linear read ABC-122) || fail "linear read exited non-zero: $out"
  want='ABC-122  Export orders as CSV
Status: In Progress
Labels: none
URL:    https://linear.app/x/issue/ABC-122/export-orders-as-csv

No description.

Comments (0)

Sub-issues (0)'
  [ "$out" = "$want" ] || fail "printed: $out"
}

# The card is anyone's text. A newline in a title must not forge a line, and
# an escape sequence must not reach the terminal, so a control character
# becomes a space, as in task ls. The description's and the comments' own line
# breaks are kept, without the \r Linear may end a line with.
case_linear_read_keeps_control_characters_out_of_the_text() {
  saved_key; stub_linear
  linear_answers "$(read_answer '.title = "Real\nStatus: Done"
    | .project.name = "Sh\u001b[2Jop"
    | .description = "One \u001b[31mred\u0007 line\r\nTwo\r\n"
    | .comments.nodes = [{body: "Bell\u0007rings\nSecond line", createdAt: "2024-03-01T09:30:00.000Z", user: {name: "Ada\nLovelace"}, botActor: null}]
    | .children.nodes = [{identifier: "ABC-123", title: "Slice\u009bone", createdAt: "2024-02-20T08:00:00.000Z",
                          state: {name: "To\tdo", type: "unstarted"}}]')"
  out=$("$E" linear read ABC-122) || fail "linear read exited non-zero: $out"
  want='ABC-122  Real Status: Done
Status: In Progress
Labels: feat, urgent
Parent: ABC-100  Orders
Project: Sh [2Jop
URL:    https://linear.app/x/issue/ABC-122/export-orders-as-csv

One  [31mred  line
Two

Comments (1)
  Ada Lovelace, 2024-03-01T09:30:00Z
    Bell rings
    Second line

Sub-issues (1)
  ABC-123  To do  Slice one'
  [ "$out" = "$want" ] || fail "printed: $(printf '%s' "$out" | od -c | head -n 30)"
}

# Linear gives so many comments, sub-issues or labels at a time. When it says
# there are more, printing what came would pass part of the card for the
# whole, so nothing is printed, and it says what there was more of.
case_linear_read_says_when_linear_has_more_than_it_read() {
  local more
  saved_key; stub_linear
  for more in comments children labels; do
    rm -f "$TMP/linear/"*.json
    linear_answers "$(read_answer ".$more.pageInfo.hasNextPage = true")"
    out=$("$E" linear read ABC-122 --json 2>"$TMP/err") && fail "exited zero with more $more in Linear"
    [ -z "$out" ] || fail "printed part of the card with more $more in Linear: $out"
    case $more in children) more=sub-issues ;; esac
    case $(cat "$TMP/err") in *"more than"*"$more"*) ;; *) fail "did not say Linear has more $more: $(cat "$TMP/err")" ;; esac
  done
  case $(sent_body 1 | jq -r '.query') in
    *'comments(first: 100)'*'children(first: 50, includeArchived: true)'*) ;;
    *) fail "did not ask for 100 comments and 50 sub-issues: $(sent_body 1 | jq -r '.query')" ;;
  esac
}

case_linear_read_refuses_a_card_linear_does_not_have() {
  saved_key; stub_linear; linear_answers "$NO_CARD"
  out=$("$E" linear read ABC-999 2>&1) && fail "exited zero for a card Linear does not have"
  case $out in *"Linear has no card ABC-999"*) ;; *) fail "did not say Linear has no such card: $out" ;; esac
}

# An answer with no card in a form ocnus knows is not one it prints.
case_linear_read_refuses_an_answer_it_cannot_read() {
  saved_key; stub_linear
  for answer in '{"data":{"issues":null}}' "$(read_answer '.comments.nodes = null')" "$(read_answer '.state = null')" \
      "$(read_answer '.project.name = 7')" "$(read_answer 'del(.children.nodes[0].createdAt)')"; do
    rm -f "$TMP/linear/"*.json
    linear_answers "$answer"
    out=$("$E" linear read ABC-122 2>"$TMP/err") && fail "exited zero on the answer: $answer"
    [ -z "$out" ] || fail "printed on the answer $answer: $out"
    grep -q 'not one ocnus can read' "$TMP/err" || fail "did not say the answer cannot be read: $(cat "$TMP/err")"
  done
}

case_linear_read_refuses_what_is_not_a_read() {
  saved_key; stub_linear; linear_answers "$(read_answer)"
  "$E" linear read >/dev/null 2>&1 && fail "accepted no card"
  "$E" linear read ABC >/dev/null 2>&1 && fail "accepted 'ABC'"
  "$E" linear read ABC-122 --yaml >/dev/null 2>&1 && fail "accepted --yaml"
  "$E" linear read ABC-122 --json extra >/dev/null 2>&1 && fail "accepted a third word"
  [ "$(curl_count)" = 0 ] || fail "asked Linear before refusing: $(curl_calls)"
}

# --json is one line, for a mod. The whole document is compared, keys in
# order: a program reads it, and a key the contract does not have must not
# slip in. The text comes as Linear gave it.
case_linear_read_json_is_one_line_a_program_can_read() {
  local card
  saved_key; stub_linear
  linear_answers "$(read_answer '.title = "Export orders\nas CSV"')"
  out=$("$E" linear read ABC-122 --json) || fail "linear read --json exited non-zero: $out"
  [ "$(printf '%s\n' "$out" | grep -c '')" = 1 ] || fail "the JSON is not one line: $out"
  card=$(jq -cn --arg description "$READ_DESCRIPTION" '{
    id: "ABC-122", title: "Export orders\nas CSV",
    url: "https://linear.app/x/issue/ABC-122/export-orders-as-csv",
    status: {name: "In Progress", type: "started"}, archived: false, type: "feat", handover: null, labels: ["feat", "urgent"],
    parent: {id: "ABC-100", title: "Orders"}, blockedBy: [], blocks: [], related: [], project: {name: "Shop"},
    description: $description,
    comments: [
      {author: "GitHub", createdAt: "2024-03-01T09:30:00.000Z", body: "Opened a pull request.\n\nhttps://github.com/x/y/pull/1"},
      {author: "Ada Lovelace", createdAt: "2024-03-02T10:00:00.000Z", body: "Approved."}],
    subIssues: [
      {id: "ABC-123", title: "Slice one", status: {name: "Todo", type: "unstarted"}},
      {id: "ABC-124", title: "Slice two", status: {name: "Backlog", type: "backlog"}}]}')
  [ "$out" = "$card" ] || fail "the JSON is: $out"
  [ "$(printf '%s' "$out" | jq -r '.description')" = "$READ_DESCRIPTION" ] ||
    fail "the description changed: $(printf '%s' "$out" | jq -r '.description')"
  [ "$(printf '%s' "$out" | jq -r '.title')" = "$(printf 'Export orders\nas CSV')" ] ||
    fail "the title changed: $(printf '%s' "$out" | jq -r '.title')"
}

# A card's label in the Handover group, such as before build, which has its
# approval release it for another machine (sdlc-breakdown), shows on a line
# of its own under its labels, and as handover in --json. A label of that
# name in another group is no Handover label, so a card with none shows no
# such line, and handover is null.
case_linear_read_shows_the_cards_handover_label() {
  local with='.labels.nodes += [{name: "before build", parent: {name: "Handover"}}]' out
  local other='.labels.nodes += [{name: "before build", parent: {name: "Other"}}]'
  saved_key; stub_linear
  linear_answers "$(read_answer "$with")" "$(read_answer "$with")" "$(read_answer "$other")" "$(read_answer "$other")"
  out=$("$E" linear read ABC-122) || fail "linear read exited non-zero: $out"
  [ "$(sed -n 3,4p <<< "$out")" = "Labels: feat, urgent, before build
Handover: before build" ] || fail "did not show the Handover label under the labels: $out"
  out=$("$E" linear read ABC-122 --json) || fail "linear read --json exited non-zero: $out"
  [ "$(jq -c '[.type, .handover, .labels]' <<< "$out")" = '["feat","before build",["feat","urgent","before build"]]' ] ||
    fail "the JSON does not give handover: $out"
  out=$("$E" linear read ABC-122) || fail "linear read exited non-zero: $out"
  case $out in *Handover*) fail "showed a Handover line for a card with no Handover label: $out" ;; esac
  out=$("$E" linear read ABC-122 --json) || fail "linear read --json exited non-zero: $out"
  [ "$(jq -c '[has("handover"), .handover]' <<< "$out")" = '[true,null]' ] ||
    fail "handover is not null for a card with no Handover label: $out"
}

# A card with no parent, no Linear project and no type gives null for each,
# and no description gives an empty one.
case_linear_read_json_gives_null_for_what_a_card_has_none_of() {
  saved_key; stub_linear
  linear_answers "$(read_answer '.labels.nodes = [{name: "urgent", parent: null}] | .parent = null | .project = null | .description = null')"
  out=$("$E" linear read ABC-122 --json) || fail "linear read --json exited non-zero: $out"
  [ "$(printf '%s' "$out" | jq -c '[.type, .parent, .project, .description, .labels, has("project")]')" = '[null,null,null,"",["urgent"],true]' ] ||
    fail "the JSON is: $out"
}

# A card's sub-issues come oldest first, in the order they were made, which
# is the order linear slices makes a card's slices in, so that the brief can
# count a slice's place among them. Linear may list them in another order, and
# here gives them in none of the orders their IDs, titles or its own give.
case_linear_read_lists_sub_issues_in_the_order_they_were_made() {
  local subs
  saved_key; stub_linear
  subs='.children.nodes = [
    {identifier: "ABC-124", title: "Slice three", createdAt: "2024-03-01T08:00:00.000Z", state: {name: "Todo", type: "unstarted"}},
    {identifier: "ABC-130", title: "Slice one", createdAt: "2024-02-29T23:59:59.000Z", state: {name: "Done", type: "completed"}},
    {identifier: "ABC-127", title: "Slice two", createdAt: "2024-03-01T07:59:59.500Z", state: {name: "In Progress", type: "started"}}]'
  linear_answers "$(read_answer "$subs")" "$(read_answer "$subs")"
  out=$("$E" linear read ABC-122) || fail "linear read exited non-zero: $out"
  want='Sub-issues (3)
  ABC-130  Done  Slice one
  ABC-127  In Progress  Slice two
  ABC-124  Todo  Slice three'
  [ "$(printf '%s\n' "$out" | sed -n '/^Sub-issues/,$p')" = "$want" ] || fail "printed: $out"
  out=$("$E" linear read ABC-122 --json) || fail "linear read --json exited non-zero: $out"
  [ "$(printf '%s' "$out" | jq -c '[.subIssues[] | .id]')" = '["ABC-130","ABC-127","ABC-124"]' ] ||
    fail "the JSON's sub-issues are not oldest first: $out"
  [ "$(printf '%s' "$out" | jq -c '[.subIssues[] | keys_unsorted] | unique')" = '[["id","title","status"]]' ] ||
    fail "the JSON's sub-issues have other keys than id, title and status: $out"
  case $(sent_body 1 | jq -r '.query') in
    *'children(first: 50, includeArchived: true) { nodes { '*createdAt*'} pageInfo'*) ;;
    *) fail "did not ask when each sub-issue was made: $(sent_body 1 | jq -r '.query')" ;;
  esac
}

# Card ABC-122's relations to other cards: blocked by ABC-121, in progress,
# and XYZ-7, of another team and done, and blocking ABC-130, in Todo. A
# relation of another kind each way, related and duplicate, blocks nothing:
# ABC-999 is related to it, and ABC-131 a duplicate. XYZ-7's title has a
# newline in it.
READ_BLOCKS='.inverseRelations.nodes = [
    {type: "blocks", issue: {identifier: "ABC-121", title: "Ship the order list", state: {name: "In Progress", type: "started"}}},
    {type: "related", issue: {identifier: "ABC-999", title: "Something near", state: {name: "Todo", type: "unstarted"}}},
    {type: "blocks", issue: {identifier: "XYZ-7", title: "Sign\nin", state: {name: "Done", type: "completed"}}}]
  | .relations.nodes = [
    {type: "duplicate", relatedIssue: {identifier: "ABC-131", title: "Order notes", state: {name: "Backlog", type: "backlog"}}},
    {type: "blocks", relatedIssue: {identifier: "ABC-130", title: "Notes on orders", state: {name: "Todo", type: "unstarted"}}}]'

# The cards that block the card, and those it blocks, each with its status,
# in the card's head below its parent: one line for each card, done or not,
# with its ID, status and title, as a sub-issue's line has them. Only a
# relation of the kind blocks counts: the card related to it has a line of
# its own after them. --json has them as blockedBy and blocks, each card as
# a sub-issue is there. Linear is asked for both kinds of relation, archived
# or not, with each card's status and whether it is in Linear's trash.
case_linear_read_shows_the_cards_that_block_it_and_that_it_blocks() {
  saved_key; stub_linear
  linear_answers "$(read_answer "$READ_BLOCKS")" "$(read_answer "$READ_BLOCKS")"
  out=$("$E" linear read ABC-122) || fail "linear read exited non-zero: $out"
  want='ABC-122  Export orders as CSV
Status: In Progress
Labels: feat, urgent
Parent: ABC-100  Orders
Blocked by: ABC-121  In Progress  Ship the order list
Blocked by: XYZ-7  Done  Sign in
Blocks: ABC-130  Todo  Notes on orders
Related: ABC-999  Todo  Something near
Project: Shop
URL:    https://linear.app/x/issue/ABC-122/export-orders-as-csv'
  [ "$(printf '%s\n' "$out" | sed -n '1,/^URL:/p')" = "$want" ] || fail "printed: $out"
  out=$("$E" linear read ABC-122 --json) || fail "linear read --json exited non-zero: $out"
  [ "$(printf '%s' "$out" | jq -c '{blockedBy, blocks}')" = '{"blockedBy":[{"id":"ABC-121","title":"Ship the order list","status":{"name":"In Progress","type":"started"}},{"id":"XYZ-7","title":"Sign\nin","status":{"name":"Done","type":"completed"}}],"blocks":[{"id":"ABC-130","title":"Notes on orders","status":{"name":"Todo","type":"unstarted"}}]}' ] ||
    fail "the JSON's blockers are: $(printf '%s' "$out" | jq -c '{blockedBy, blocks}')"
  case $(sent_body 1 | jq -r '.query' | tr -s ' \n' ' ') in
    *'relations(first: 50, includeArchived: true) { nodes { type relatedIssue { identifier title trashed state { name type } } } pageInfo { hasNextPage } }'*) ;;
    *) fail "did not ask for the cards it blocks, with their statuses: $(sent_body 1 | jq -r '.query')" ;;
  esac
  case $(sent_body 1 | jq -r '.query' | tr -s ' \n' ' ') in
    *'inverseRelations(first: 50, includeArchived: true) { nodes { type issue { identifier title trashed state { name type } } } pageInfo { hasNextPage } }'*) ;;
    *) fail "did not ask for the cards that block it, with their statuses: $(sent_body 1 | jq -r '.query')" ;;
  esac
}

# A card with relations of other kinds alone, and none of the kind blocks,
# has no line for either, and empty lists in --json. The card related to it
# is on a Related line alone, and a duplicate is on none.
case_linear_read_shows_no_blockers_for_a_card_with_none() {
  local none
  saved_key; stub_linear
  none='.inverseRelations.nodes = [{type: "related", issue: {identifier: "ABC-999", title: "Something near", state: {name: "Todo", type: "unstarted"}}}]
    | .relations.nodes = [{type: "duplicate", relatedIssue: {identifier: "ABC-131", title: "Order notes", state: {name: "Backlog", type: "backlog"}}}]'
  linear_answers "$(read_answer "$none")" "$(read_answer "$none")"
  out=$("$E" linear read ABC-122) || fail "linear read exited non-zero: $out"
  case $out in *'Blocked by'* | *'Blocks:'* | *ABC-131*) fail "printed a relation that blocks nothing as a blocker: $out" ;; esac
  [ "$(printf '%s\n' "$out" | grep -F ABC-999)" = 'Related: ABC-999  Todo  Something near' ] ||
    fail "the related card is not on a Related line alone: $out"
  out=$("$E" linear read ABC-122 --json) || fail "linear read --json exited non-zero: $out"
  [ "$(printf '%s' "$out" | jq -c '[.blockedBy, .blocks]')" = '[[],[]]' ] ||
    fail "the JSON's blockers are: $(printf '%s' "$out" | jq -c '{blockedBy, blocks}')"
}

# Card ABC-122's relations of the kind related, either way: to ABC-140, in
# Backlog, and from ABC-141, done, whose title has a newline in it, and from
# ABC-140 again, as Linear may keep one each way. Beside them it blocks
# ABC-130, ABC-121 blocks it, and ABC-131 is a duplicate of it.
READ_RELATED='.relations.nodes = [
    {type: "related", relatedIssue: {identifier: "ABC-140", title: "Export orders as PDF", state: {name: "Backlog", type: "backlog"}}},
    {type: "blocks", relatedIssue: {identifier: "ABC-130", title: "Notes on orders", state: {name: "Todo", type: "unstarted"}}},
    {type: "duplicate", relatedIssue: {identifier: "ABC-131", title: "Order notes", state: {name: "Backlog", type: "backlog"}}}]
  | .inverseRelations.nodes = [
    {type: "related", issue: {identifier: "ABC-141", title: "Find\nslow orders", state: {name: "Done", type: "completed"}}},
    {type: "related", issue: {identifier: "ABC-140", title: "Export orders as PDF", state: {name: "Backlog", type: "backlog"}}},
    {type: "blocks", issue: {identifier: "ABC-121", title: "Ship the order list", state: {name: "In Progress", type: "started"}}}]'

# The cards related to the card, either way, done or not, are in its head
# below the cards it blocks, one line each, once, with its ID, status and
# title, as a blocker's line has them: those it names first, then those
# that name it, in the order Linear lists them. --json has them as related,
# each card as a blocker is there, and none of them among the blockers. A
# related card that is not in that form is not one ocnus prints.
case_linear_read_shows_the_cards_it_is_related_to() {
  saved_key; stub_linear
  linear_answers "$(read_answer "$READ_RELATED")" "$(read_answer "$READ_RELATED")"
  out=$("$E" linear read ABC-122) || fail "linear read exited non-zero: $out"
  want='ABC-122  Export orders as CSV
Status: In Progress
Labels: feat, urgent
Parent: ABC-100  Orders
Blocked by: ABC-121  In Progress  Ship the order list
Blocks: ABC-130  Todo  Notes on orders
Related: ABC-140  Backlog  Export orders as PDF
Related: ABC-141  Done  Find slow orders
Project: Shop
URL:    https://linear.app/x/issue/ABC-122/export-orders-as-csv'
  [ "$(printf '%s\n' "$out" | sed -n '1,/^URL:/p')" = "$want" ] || fail "printed: $out"
  out=$("$E" linear read ABC-122 --json) || fail "linear read --json exited non-zero: $out"
  [ "$(printf '%s' "$out" | jq -c '.related')" = '[{"id":"ABC-140","title":"Export orders as PDF","status":{"name":"Backlog","type":"backlog"}},{"id":"ABC-141","title":"Find\nslow orders","status":{"name":"Done","type":"completed"}}]' ] ||
    fail "the JSON's related cards are: $(printf '%s' "$out" | jq -c '.related')"
  [ "$(printf '%s' "$out" | jq -c '[.blockedBy[].id, .blocks[].id]')" = '["ABC-121","ABC-130"]' ] ||
    fail "a related card is among the blockers: $(printf '%s' "$out" | jq -c '{blockedBy, blocks}')"
  fresh_answers "$(read_answer "$READ_RELATED | .inverseRelations.nodes[0].issue.state = null")"
  out=$("$E" linear read ABC-122 2>"$TMP/err") && fail "exited zero with a related card it cannot read"
  [ -z "$out" ] || fail "printed with a related card it cannot read: $out"
  grep -q 'not one ocnus can read' "$TMP/err" || fail "did not say the answer cannot be read: $(cat "$TMP/err")"
}

# A card with more relations than were read could have a blocker among the
# rest, so it is not printed, as with more comments.
case_linear_read_says_when_linear_has_more_relations_than_it_read() {
  local more
  saved_key; stub_linear
  for more in relations inverseRelations; do
    fresh_answers "$(read_answer ".$more.pageInfo.hasNextPage = true")"
    out=$("$E" linear read ABC-122 --json 2>"$TMP/err") && fail "exited zero with more $more in Linear"
    [ -z "$out" ] || fail "printed part of the card with more $more in Linear: $out"
    case $(cat "$TMP/err") in *"more than 50 relations"*) ;; *) fail "did not say Linear has more relations: $(cat "$TMP/err")" ;; esac
  done
}

# A blocker with no status, or no ID, is not one ocnus prints.
case_linear_read_refuses_a_blocker_it_cannot_read() {
  local answer
  saved_key; stub_linear
  for answer in "$(read_answer "$READ_BLOCKS | .inverseRelations.nodes[0].issue.state = null")" \
      "$(read_answer "$READ_BLOCKS | del(.relations.nodes[1].relatedIssue.identifier)")" \
      "$(read_answer '.relations.nodes = null')"; do
    fresh_answers "$answer"
    out=$("$E" linear read ABC-122 2>"$TMP/err") && fail "exited zero on the answer: $answer"
    [ -z "$out" ] || fail "printed on the answer $answer: $out"
    grep -q 'not one ocnus can read' "$TMP/err" || fail "did not say the answer cannot be read: $(cat "$TMP/err")"
  done
}

# Linear leaves an archived card out of its lists unless asked for it, so the
# read asks for archived cards, and for archived sub-issues, since archiving
# a card archives its sub-issues with it. An archived card is printed as any
# other, with (archived) after its status, and archived true in --json. A
# card in Linear's trash has been deleted, so the read says Linear has no such
# card, as it did before it asked for archived cards, and a sub-issue in the
# trash is left out.
case_linear_read_shows_an_archived_card() {
  local archived query
  saved_key; stub_linear
  archived='.archivedAt = "2024-04-01T00:00:00.000Z" | .state = {name: "Done", type: "completed"}
    | .children.nodes[0].trashed = true | .children.nodes[1].trashed = null'
  linear_answers "$(read_answer "$archived")" "$(read_answer "$archived")"
  out=$("$E" linear read ABC-122) || fail "linear read exited non-zero: $out"
  [ "$(printf '%s\n' "$out" | sed -n 2p)" = 'Status: Done (archived)' ] || fail "did not show the card is archived: $out"
  [ "$(printf '%s\n' "$out" | sed -n '/^Sub-issues/,$p')" = 'Sub-issues (1)
  ABC-124  Backlog  Slice two' ] || fail "did not leave out the sub-issue in the trash alone: $out"
  out=$("$E" linear read ABC-122 --json) || fail "linear read --json exited non-zero: $out"
  [ "$(printf '%s' "$out" | jq -c '[.archived, .status.name, [.subIssues[].id]]')" = '[true,"Done",["ABC-124"]]' ] ||
    fail "the JSON does not say the card is archived: $out"
  query=$(sent_body 1 | jq -r '.query' | tr -s ' \n' ' ')
  case $query in
    *'issues(first: 1, includeArchived: true, filter: {team: {key: {eq: $team}}, number: {eq: $number}})'*) ;;
    *) fail "did not ask for archived cards: $query" ;;
  esac
  case $query in *'archivedAt trashed'*) ;; *) fail "did not ask whether the card is archived or in the trash: $query" ;; esac
  case $query in
    *'children(first: 50, includeArchived: true) { nodes { identifier title createdAt trashed '*) ;;
    *) fail "did not ask for archived sub-issues: $query" ;;
  esac
  fresh_answers "$(read_answer '.archivedAt = "2024-04-01T00:00:00.000Z" | .trashed = true')"
  out=$("$E" linear read ABC-122 2>"$TMP/err") && fail "exited zero for a card in Linear's trash"
  [ -z "$out" ] || fail "printed a card in Linear's trash: $out"
  grep -q 'Linear has no card ABC-122' "$TMP/err" || fail "did not say Linear has no such card: $(cat "$TMP/err")"
  fresh_answers "$(read_answer '.archivedAt = 7')"
  out=$("$E" linear read ABC-122 2>"$TMP/err") && fail "exited zero when archivedAt is not a time"
  grep -q 'not one ocnus can read' "$TMP/err" || fail "did not say the answer cannot be read: $(cat "$TMP/err")"
}

# Archiving a card archives its relations with it, at both ends, and Linear
# leaves an archived relation out of a list that does not ask for archived
# ones (linear_hides_archived). The read asks for them, each way, so that it
# gives the cards that block a card as `task start` reads them: ABC-121,
# canceled and archived, blocks ABC-122, and ABC-122 blocks ABC-130, done and
# archived. A card in Linear's trash has been deleted, so the read leaves out
# XYZ-7, which blocked it, ABC-131, which it blocked, and ABC-999, which it
# was related to. Before this change it gave neither archived card.
case_linear_read_shows_archived_relations_and_leaves_out_deleted_cards() {
  local relations answer want
  relations='.inverseRelations.nodes = [
      {type: "blocks", issue: {identifier: "ABC-121", title: "Ship the order list", state: {name: "Canceled", type: "canceled"}}},
      {type: "related", issue: {identifier: "ABC-999", title: "Something near", state: {name: "Todo", type: "unstarted"}}},
      {type: "blocks", issue: {identifier: "XYZ-7", title: "Sign in", state: {name: "Todo", type: "unstarted"}}}]
    | .relations.nodes = [
      {type: "blocks", relatedIssue: {identifier: "ABC-130", title: "Notes on orders", state: {name: "Done", type: "completed"}}},
      {type: "blocks", relatedIssue: {identifier: "ABC-131", title: "Order notes", state: {name: "Todo", type: "unstarted"}}}]'
  answer=$(trashed_in "$(archived_in "$(read_answer "$relations")" ABC-121 ABC-130)" XYZ-7 ABC-131 ABC-999)
  saved_key; stub_linear
  linear_answers "$answer" "$answer"
  linear_hides_archived
  out=$("$E" linear read ABC-122) || fail "linear read exited non-zero: $out"
  want='ABC-122  Export orders as CSV
Status: In Progress
Labels: feat, urgent
Parent: ABC-100  Orders
Blocked by: ABC-121  Canceled  Ship the order list
Blocks: ABC-130  Done  Notes on orders
Project: Shop
URL:    https://linear.app/x/issue/ABC-122/export-orders-as-csv'
  [ "$(printf '%s\n' "$out" | sed -n '1,/^URL:/p')" = "$want" ] ||
    fail "did not give the archived cards and leave out the deleted ones: $out"
  out=$("$E" linear read ABC-122 --json) || fail "linear read --json exited non-zero: $out"
  [ "$(printf '%s' "$out" | jq -c '[[.blockedBy[].id], [.blocks[].id], [.related[].id]]')" = '[["ABC-121"],["ABC-130"],[]]' ] ||
    fail "the JSON's relations are: $(printf '%s' "$out" | jq -c '{blockedBy, blocks, related}')"
}

# Linear refuses a question that would cost more than 10,000 by its rule
# (question_cost), so the read's question is within that.
case_linear_read_keeps_its_question_within_linears_cap() {
  local cost
  saved_key; stub_linear; linear_answers "$(read_answer)"
  "$E" linear read ABC-122 >/dev/null 2>"$TMP/err" || fail "linear read exited non-zero: $(cat "$TMP/err")"
  cost=$(sent_body 1 | question_cost 2>&1) || fail "could not count the cost of the question: $cost"
  [ "$cost" -le 10000 ] || fail "the question would cost $cost, over Linear's cap of 10,000: $(sent_body 1 | jq -r .query)"
}

# The skills fall back to the Linear tools on the words these two say.
case_linear_read_without_a_key_says_how_to_save_one() {
  stub_linear; linear_answers "$(read_answer)"
  out=$("$E" linear read ABC-122 --json 2>"$TMP/err") && fail "exited zero with no key saved"
  [ -z "$out" ] || fail "printed on stdout: $out"
  case $(cat "$TMP/err") in *"no Linear key is saved"*"ocnus linear key"*) ;; *) fail "did not say how to save a key: $(cat "$TMP/err")" ;; esac
  [ "$(curl_count)" = 0 ] || fail "asked Linear with no key: $(curl_calls)"
}

case_linear_read_with_a_rejected_key_says_so() {
  saved_key; stub_linear; linear_answers "$REJECTED"; linear_status 401
  out=$("$E" linear read ABC-122 2>&1) && fail "exited zero with a rejected key"
  case $out in *"Linear rejected the key"*) ;; *) fail "did not say Linear rejected the key: $out" ;; esac
  case $out in *"$KEY"*) fail "printed the key: $out" ;; esac
}
