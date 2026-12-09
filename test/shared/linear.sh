# The helpers and fixtures that more than one Linear area uses: the areas
# test/linear-*.sh, the tests for what ocnus asks of Linear. Each of them
# sources this file as it loads, after the helpers every case has, in
# test/helpers/, which test/run.sh sources first. This file is not an area:
# test/run.sh takes no file in a folder for one. A helper that only one
# Linear area uses is in that area's file.

# What Linear answers to a key it does not know.
REJECTED='{"errors":[{"message":"Authentication required, not authenticated","extensions":{"type":"authentication error","userError":true,"userPresentableMessage":"You need to authenticate to access this operation."}}]}'

# --- listing a space's open cards -------------------------------------------

# The space "demo" on a machine with a key saved. Its Linear teams are the
# ones named, or ABC.
listed_demo() {
  "$E" space new demo >/dev/null
  "$E" space team demo "${@:-ABC}" >/dev/null
  saved_key
  stub_linear
}

# One team's open statuses, out of order as Linear may give them, and three
# cards, newest change first.
ONE_TEAM='{"data":{
  "teams":{"nodes":[{"key":"ABC"}]},
  "workflowStates":{"nodes":[
    {"name":"In Progress","type":"started","position":2,"team":{"key":"ABC"}},
    {"name":"Backlog","type":"backlog","position":0,"team":{"key":"ABC"}},
    {"name":"In Review","type":"started","position":3,"team":{"key":"ABC"}},
    {"name":"Ready for Dev","type":"unstarted","position":1,"team":{"key":"ABC"}},
    {"name":"Triage","type":"triage","position":0,"team":{"key":"ABC"}}]},
  "issues":{"nodes":[
    {"identifier":"ABC-3","title":"Third card","url":"https://linear.app/x/issue/ABC-3/third-card","updatedAt":"2024-03-01T00:00:00.000Z","state":{"name":"In Review","type":"started"}},
    {"identifier":"ABC-1","title":"First card","url":"https://linear.app/x/issue/ABC-1/first-card","updatedAt":"2024-02-01T00:00:00.000Z","state":{"name":"Backlog","type":"backlog"}},
    {"identifier":"ABC-2","title":"Second \"quoted\" card","url":"https://linear.app/x/issue/ABC-2/second-card","updatedAt":"2024-01-01T00:00:00.000Z","state":{"name":"In Progress","type":"started"}}],
    "pageInfo":{"hasNextPage":false,"endCursor":null}}}}'

# A machine with a key saved, Linear's stand-in that answers by team, and a
# space for each name given with the team after its colon, as demo:ABC, or
# with no team for a name alone.
spaces_with_teams() {
  local spec
  saved_key
  stub_linear_by_team
  for spec in "$@"; do
    "$E" space new "${spec%%:*}" >/dev/null || fail "could not make the space ${spec%%:*}"
    case $spec in *:*) "$E" space team "${spec%%:*}" "${spec#*:}" >/dev/null || fail "could not set ${spec%%:*}'s team" ;; esac
  done
}

# --- asking for one card ----------------------------------------------------

# The space "demo" with one repo of one commit, the key saved, and Linear
# answering with $1, for `task start` to ask it about a card.
card_asked() {
  "$E" space new demo >/dev/null
  git init -q -b main "$HOME/Dev/api"
  git -C "$HOME/Dev/api" -c user.name=t -c user.email=t@t commit -q --allow-empty -m init
  "$E" space add demo "$HOME/Dev/api" >/dev/null
  saved_key; stub_linear; linear_answers "$1"
  stub_core
}

# --- reading a card: linear read and linear place --------------------------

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

# --- making a card: linear new ----------------------------------------------

# A card the Brainstorm chat makes, its title and its description.
NEW_TITLE='Export orders as CSV'
NEW_BODY='Staff can download the orders they see as a CSV file.

They work on them in a spreadsheet.'

# --- changing a card: linear edit -------------------------------------------

# The new title and description the Brainstorm chat gives card ABC-122, with
# a fold written as >>>.
EDIT_NEW_TITLE='Export orders as CSV or Excel'
EDIT_BODY='Staff can download the orders they see as a CSV or Excel file.

>>> Agent notes
The export is in api/app/orders.
>>>'

# --- the card skills' writes: linear type and linear section ----------------

# What a question to Linear held: the JSON body of the Nth call to curl.
sent_body() {
  curl_calls | sed -n "${1}p" | sed 's/.*--data-binary \(.*\) --write-out .*/\1/'
}

# What a question costs, by the rule Linear caps one question by: 0.1 for
# each field, 1 for each object, and a list's contents once for each item its
# first: asks for, or 50 times when it gives none, however few it holds, the
# sum rounded up. The question is a body as sent_body prints it, on stdin. A
# list is a field whose selection holds nodes or edges, as each of Linear's
# lists does, and a first: that names a variable takes its value from the
# body's variables. It counts in tenths, and fails, saying why, on what it
# cannot read, rather than guess.
#   sent_body 1 | question_cost
question_cost() {
  jq -r '([(.variables // {}) | to_entries[] | select(.value | type == "number") | "\(.key)=\(.value)"] | join(" ")), .query' |
    awk '
      # The name that starts at p, which ends where "at" says.
      function name_from(p,   q) {
        q = p
        while (q <= len && substr(text, q, 1) ~ /[_0-9A-Za-z]/) q++
        at = q
        return substr(text, p, q - p)
      }
      # Where the next thing after p starts: GraphQL reads commas as spaces.
      function skip_space(p) {
        while (p <= len && substr(text, p, 1) ~ /[ \t\r\n,]/) p++
        return p
      }
      function bad(why) { printf "question_cost: %s\n", why > "/dev/stderr"; exit 1 }
      # The arguments of a field, from just after its ( to just after its ),
      # which it returns. A first: among them, not inside one of their
      # values, gives the page size, or names a variable that does. One that
      # names a variable the body has no number for gives none, as Linear
      # takes it.
      function arguments(p,   level, c, q, v) {
        level = 0
        while (p <= len) {
          c = substr(text, p, 1)
          if (c == "\"") {
            p++
            while (p <= len && (c = substr(text, p, 1)) != "\"") p += (c == "\\" ? 2 : 1)
            p++
          } else if (c == "(" || c == "[" || c == "{") { level++; p++ }
          else if (c == ")" && level == 0) return p + 1
          else if (c == ")" || c == "]" || c == "}") { level--; p++ }
          else if (c == "$") { name_from(p + 1); p = at }
          else if (c ~ /[_A-Za-z]/) {
            v = name_from(p)
            p = skip_space(at)
            if (level == 0 && v == "first" && substr(text, p, 1) == ":") {
              p = skip_space(p + 1)
              c = substr(text, p, 1)
              if (c ~ /[0-9]/) {
                q = p
                while (q <= len && substr(text, q, 1) ~ /[0-9]/) q++
                first = substr(text, p, q - p) + 0
                p = q
              } else if (c == "$") {
                v = name_from(p + 1)
                p = at
                first = (v in given) ? given[v] : -1
              } else bad("a first: that gives no number: " substr(text, p))
            }
          } else p++
        }
        bad("arguments with no ) after them")
      }
      NR == 1 {
        n = split($0, pairs, " ")
        for (k = 1; k <= n; k++) { e = index(pairs[k], "="); given[substr(pairs[k], 1, e - 1)] = substr(pairs[k], e + 1) + 0 }
        next
      }
      { text = text $0 "\n" }
      # depth is that of the selection being read: -1 before the selection of
      # the question itself, which the operation, its name and its variables
      # come before, and -2 after it. field is the last field read, until it
      # is known whether a selection of its own comes after it.
      END {
        len = length(text); depth = -1; field = ""; i = 1
        while (i <= len) {
          c = substr(text, i, 1)
          if (c ~ /[ \t\r\n,]/) { i++; continue }
          if (c == "#") { while (i <= len && substr(text, i, 1) != "\n") i++; continue }
          if (depth == -2) bad("more after the question: " substr(text, i))
          if (c ~ /[_A-Za-z]/) {
            name = name_from(i)
            i = skip_space(at)
            if (depth == -1) continue
            # An alias, which names the field after it.
            if (substr(text, i, 1) == ":") { i++; continue }
            if (field != "") sum[depth] += 1
            field = name; first = -1
            if (name == "nodes" || name == "edges") list[depth] = 1
          } else if (c == "(") i = arguments(i + 1)
          else if (c == "{") {
            if (depth == -1) depth = 0
            else if (field == "") bad("a selection with no field before it: " substr(text, i))
            else { depth++; pages[depth] = first; field = "" }
            sum[depth] = 0; list[depth] = 0
            i++
          } else if (c == "}") {
            if (depth == -1) bad("a } before any {")
            if (field != "") { sum[depth] += 1; field = "" }
            if (depth == 0) { total = sum[0]; depth = -2 }
            else {
              times = 1
              if (list[depth]) times = (pages[depth] < 0) ? 50 : pages[depth]
              depth--
              sum[depth] += 10 + times * sum[depth + 1]
            }
            i++
          } else bad("what it cannot read: " substr(text, i))
        }
        if (depth != -2) bad("a question that does not end")
        print int((total + 9) / 10)
      }'
}

ORIGINAL='Managers keep asking for the order list.

Let them download it.'

# --- what the review of LAB-69 found ----------------------------------------

# Start Linear's answers again, for a case that runs a command more than once.
fresh_answers() {
  rm -f "$TMP/linear/count" "$TMP/curl-calls.log" "$TMP/curl-stdin.log" "$TMP/linear/"*.json
  linear_answers "$@"
}

# --- making a card's slices: linear slices ----------------------------------

# What each question of one kind sent, one line each, in order: the input of
# each slice made (issueCreate), or of each blocker (issueRelationCreate).
sent_inputs() {
  local n=1 count
  count=$(curl_count)
  while [ "$n" -le "$count" ]; do
    sent_body "$n" | jq -c --arg m "$1" 'select(.query | contains($m)) | .variables.input
      | if $m == "issueCreate" then {teamId, parentId, labelIds, title, description}
        else {issueId, relatedIssueId, type} end'
    n=$((n + 1))
  done
}

# --- recording blockers: linear block ---------------------------------------

# Linear's answer to linear block's question about the card $1, like
# ABC-122: its id, uuid-<card>, and the cards that block it, $2, their IDs
# apart by spaces. It is also related to ABC-999, which blocks nothing.
block_read() {
  jq -cn --arg card "$1" --arg blockers "${2:-}" '
    {data: {issues: {nodes: [{id: ("uuid-" + $card), identifier: $card,
      inverseRelations: {nodes: ([{type: "related", issue: {id: "uuid-ABC-999"}}]
          + [$blockers | split(" ")[] | select(. != "") | {type: "blocks", issue: {id: ("uuid-" + .)}}]),
        pageInfo: {hasNextPage: false}}}]}}}'
}
# Linear's answer to recording the card $1 as blocking the card $2.
block_made() {
  jq -cn --arg from "$1" --arg to "$2" '
    {data: {issueRelationCreate: {success: true, issueRelation: {type: "blocks",
      issue: {id: ("uuid-" + $from)}, relatedIssue: {id: ("uuid-" + $to)}}}}}'
}
