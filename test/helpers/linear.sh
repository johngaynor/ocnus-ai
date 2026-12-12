# Linear: the key, a stand-in curl that answers as Linear does, from canned
# files, and the answers a case gives it. No case reaches Linear. Sourced by
# test/run.sh.

# A Linear API key for tests. No test reaches Linear, so it opens nothing.
KEY=lin_api_Test0123456789

# ocnus's own environment file in the throwaway HOME.
env_file() { printf '%s' "$HOME/.config/ocnus/.env"; }

# A machine where the key is already saved, as `linear key` leaves it.
saved_key() {
  mkdir -p "$HOME/.config/ocnus"
  printf 'LINEAR_API_KEY=%s\n' "${1:-$KEY}" > "$(env_file)"
  chmod 600 "$(env_file)"
}

# The key the environment file holds, or nothing.
key_in_file() { sed -n 's/^LINEAR_API_KEY=//p' "$(env_file)" 2>/dev/null; }

# The key curl was last handed on stdin, or nothing.
key_given_to_curl() { sed -n 's/^header = "Authorization: \(.*\)"$/\1/p' "$TMP/curl-stdin.log" 2>/dev/null | tail -n 1; }

# A stand-in for `curl`, for tests that ask Linear something. Each call's
# arguments go on one line of curl-calls.log, and what it was given on stdin
# goes in curl-stdin.log. It answers its Nth call with $TMP/linear/N.json, or
# with the last answer there is, and then a line holding the HTTP status
# ($TMP/linear/N.status, else $TMP/linear/status, else 200), as the real one
# does for --write-out '\n%{http_code}'. With $TMP/linear/exit it answers
# nothing and exits with that code, as curl does when it cannot reach the
# server; with $TMP/linear/exit-from, it does that from the call it names on;
# with $TMP/linear/N.exit, it does that at its Nth call alone, with the code
# that file holds, saying it timed out for 28 (linear_gone_at).
# With $TMP/linear/hide-archived.jq, it leaves out of each answer what Linear
# leaves out of it for the question in --data-binary's body
# (linear_hides_archived). With $TMP/linear/reads-filters.jq, it then keeps
# in each answer's list of cards only those the question's $filter picks, as
# Linear reads the filter, and keeps what it answered the Nth call in
# $TMP/linear/judged-N.json (linear_reads_filters). With $TMP/linear/N.headers,
# it writes those headers to the file --dump-header names, as the real one
# writes Linear's (linear_headers_at). With $TMP/linear/N.wait, it waits
# that many seconds before its Nth answer, with the real sleep
# (linear_waits_at).
stub_linear() {
  mkdir -p "$TMP/linear"
  stand_in "$TMP/bin/curl" <<EOF
#!/usr/bin/env bash
d="$TMP/linear"
printf '%s\n' "\$*" >> "$TMP/curl-calls.log"
cat >> "$TMP/curl-stdin.log"
body='' headers=''
while [ "\$#" -gt 0 ]; do
  [ "\$1" != --data-binary ] || body=\${2:-}
  [ "\$1" != --dump-header ] || headers=\${2:-}
  shift
done
n=\$(( \$(cat "\$d/count" 2>/dev/null || echo 0) + 1 ))
echo "\$n" > "\$d/count"
[ -z "\$headers" ] || [ ! -f "\$d/\$n.headers" ] || cp "\$d/\$n.headers" "\$headers"
[ ! -f "\$d/\$n.wait" ] || /bin/sleep "\$(cat "\$d/\$n.wait")"
if [ -f "\$d/\$n.exit" ]; then
  code=\$(cat "\$d/\$n.exit")
  case \$code in
    28) echo "curl: (28) Operation timed out after 30002 milliseconds with 0 bytes received" >&2 ;;
    *) echo "curl: (\$code) Could not resolve host: api.linear.app" >&2 ;;
  esac
  exit "\$code"
fi
if [ -f "\$d/exit" ] || { [ -f "\$d/exit-from" ] && [ "\$n" -ge "\$(cat "\$d/exit-from")" ]; }; then
  echo "curl: (6) Could not resolve host: api.linear.app" >&2
  exit "\$(cat "\$d/exit" 2>/dev/null || echo 6)"
fi
status=\$(cat "\$d/\$n.status" 2>/dev/null || cat "\$d/status" 2>/dev/null || echo 200)
call=\$n
while [ ! -f "\$d/\$n.json" ] && [ "\$n" -gt 1 ]; do n=\$((n - 1)); done
if [ -f "\$d/\$n.json" ] && { [ -f "\$d/hide-archived.jq" ] || [ -f "\$d/reads-filters.jq" ]; }; then
  shown=\$(cat "\$d/\$n.json")
  for f in hide-archived reads-filters; do
    if [ -f "\$d/\$f.jq" ] && next=\$(jq -c --arg body "\$body" -f "\$d/\$f.jq" <<< "\$shown" 2>/dev/null); then
      shown=\$next
    fi
  done
  [ ! -f "\$d/reads-filters.jq" ] || printf '%s\n' "\$shown" > "\$d/judged-\$call.json"
  printf '%s\n' "\$shown"
else
  [ ! -f "\$d/\$n.json" ] || cat "\$d/\$n.json"
fi
printf '\n%s' "\$status"
EOF
}

# A stand-in for `curl` that answers by the Linear teams a question asks
# about, for reads made at once, such as `task ls --all`'s, which
# stub_linear's answers by the number of the call cannot serve. It logs each
# call as stub_linear does, reads the teams from the request it is given,
# the variables' teams of --data-binary's body, and answers with
# $TMP/linear/team-<the teams, a comma between>.json (linear_team_answers),
# or for teams it has no answer for, with none of them in Linear's teams,
# then a line holding the HTTP status, 200. While $TMP/linear/wait holds a
# number of seconds, it waits that long before it answers, with the real
# sleep (linear_waits).
stub_linear_by_team() {
  mkdir -p "$TMP/linear"
  { printf '#!/usr/bin/env bash\nT=%q\n' "$TMP"; cat <<'EOF'; } | stand_in "$TMP/bin/curl"
printf '%s\n' "$*" >> "$T/curl-calls.log"
cat >> "$T/curl-stdin.log"
body=''
while [ "$#" -gt 0 ]; do
  [ "$1" != --data-binary ] || body=${2:-}
  shift
done
teams=$(printf '%s' "$body" | jq -r '.variables.teams // [] | join(",")' 2>/dev/null)
[ ! -f "$T/linear/wait" ] || /bin/sleep "$(cat "$T/linear/wait")"
cat "$T/linear/team-$teams.json" 2>/dev/null ||
  printf '%s' '{"data":{"teams":{"nodes":[]},"workflowStates":{"nodes":[]},"issues":{"nodes":[],"pageInfo":{"hasNextPage":false,"endCursor":null}}}}'
printf '\n200'
EOF
}

# What the stand-in that answers by team answers a question about the teams
# $1, a comma between, such as ABC or ABC,XYZ: $2.
linear_team_answers() { printf '%s\n' "$2" > "$TMP/linear/team-$1.json"; }

# Linear slow to answer: $1 seconds before each of the stand-in's answers.
linear_waits() { echo "$1" > "$TMP/linear/wait"; }
# Linear slow to give its Nth answer alone, to the stand-in that answers by
# the number of the call: linear_waits_at <N> <seconds>.
linear_waits_at() { echo "$2" > "$TMP/linear/$1.wait"; }

# What Linear answers next: one argument for each call, in order.
linear_answers() {
  local n=0 answer
  for answer in "$@"; do n=$((n + 1)); printf '%s\n' "$answer" > "$TMP/linear/$n.json"; done
}

# A Linear that answers with what is given, one answer for each call, and a
# key to ask it with.
linear_for_moves() { export LINEAR_API_KEY=$KEY; stub_linear; linear_answers "$@"; }

# The HTTP status of every answer from now on.
linear_status() { echo "$1" > "$TMP/linear/status"; }
# The HTTP status of the Nth answer alone: linear_status_at <N> <status>.
linear_status_at() { echo "$2" > "$TMP/linear/$1.status"; }
# Linear out of reach from the Nth call on, as when the network goes.
linear_gone_from() { echo "$1" > "$TMP/linear/exit-from"; }
# Linear out of reach at the Nth call alone, with curl exiting $2: 6, as for
# a host it cannot resolve, when not given, or 28, as for a time-out.
#   linear_gone_at <N> [<curl's exit code>]
linear_gone_at() { echo "${2:-6}" > "$TMP/linear/$1.exit"; }
# The headers of the Nth answer, one argument for each line, as in
#   linear_headers_at 1 'x-ratelimit-requests-remaining: 0'
# which the stand-in writes with an HTTP status line before them and a CR at
# the end of each line, as curl's --dump-header does.
linear_headers_at() {
  local n=$1 line
  shift
  { printf 'HTTP/2 %s\r\n' "$(cat "$TMP/linear/$n.status" 2>/dev/null || cat "$TMP/linear/status" 2>/dev/null || echo 200)"
    for line in "$@"; do printf '%s\r\n' "$line"; done
    printf '\r\n'; } > "$TMP/linear/$n.headers"
}
# Linear's rate limit holding ocnus until the time $1, in seconds since the
# epoch, as ocnus notes it once Linear has limited it.
linear_limited() {
  mkdir -p "$HOME/.config/ocnus/linear"
  printf '%s\n' "$1" > "$HOME/.config/ocnus/linear/limited"
}

# Linear's answer when asked for one card: the card $1, titled $2, with $3 as
# its label in the Type group, or none there when $3 is empty, $4 as the card
# it was sliced from, or no parent when $4 is empty or left out, and $5 as its
# label in the Flow group, or none there when $5 is left out. The title goes
# into the JSON as it is, so keep quotes and backslashes out of it.
card_answer() {
  local labels='' parent=null
  [ -z "${3:-}" ] || labels="{\"name\":\"$3\",\"parent\":{\"name\":\"Type\"}}"
  [ -z "${5:-}" ] || labels="${labels:+$labels,}{\"name\":\"$5\",\"parent\":{\"name\":\"Flow\"}}"
  [ -z "${4:-}" ] || parent="{\"identifier\":\"$4\"}"
  printf '{"data":{"issues":{"nodes":[{"identifier":"%s","title":"%s","labels":{"nodes":[%s]},"parent":%s}]}}}' \
    "$1" "$2" "$labels" "$parent"
}
# Linear's answer when it has no such card.
NO_CARD='{"data":{"issues":{"nodes":[]}}}'
# What Linear says as it refuses a request for a while, at HTTP status 503.
UNAVAILABLE='{"errors":[{"message":"Service unavailable"}]}'
# Linear's answer when asked for a card's history, as ocnus asks before it
# makes a move or a label it kept (linear-kept.sh): the card $1, and after it
# each change of its history, newest first, as two arguments: when, in
# seconds since the epoch, and the status it went to, +machine or -machine
# for mac-b's label of the Machine group added or taken off, +type for a
# label of the Type group added, or - for a change of something else. The
# Machine group has mac-a's and mac-b's labels, as stub_linear_holder's has.
#   history_answer <card> [<time> <status|+machine|-machine|+type|->]...
history_answer() {
  local card=$1 nodes='[]'
  shift
  while [ "$#" -ge 2 ]; do
    nodes=$(jq -cn --argjson nodes "$nodes" --argjson at "$1" --arg to "$2" '
      {"+machine": "machine-mac-b", "-machine": "machine-mac-b", "+type": "type-fix"}[$to] as $label
      | $nodes + [{createdAt: ($at | todate | sub("Z$"; ".250Z")),
          toStateId: (if $to == "-" or $label != null then null else $to end),
          addedLabelIds: (if $label != null and ($to | startswith("+")) then [$label] else [] end),
          removedLabelIds: (if $label != null and ($to | startswith("-")) then [$label] else [] end)}]')
    shift 2
  done
  jq -cn --arg card "$card" --argjson nodes "$nodes" \
    '{data: {issues: {nodes: [{identifier: $card, history: {nodes: $nodes}}]},
      machineLabels: {nodes: [{id: "machine-mac-a"}, {id: "machine-mac-b"}]}}}'
}
# The writes Linear refused that the case's store keeps, oldest first, a line
# each: space|card|row|kind|arg|why|tries|due|state, with the row empty when
# none is named. Nothing when the store has none.
kept_rows() {
  sqlite3 -init /dev/null -batch "$HOME/.config/ocnus/ocnus.db" "select space, card, coalesce(row, ''), kind, arg,
    coalesce(why, ''), tries, due, state from linear_writes order by id;" 2>/dev/null || true
}
# Linear's answer when asked for the whole card, as `linear read` asks for it:
# the card $1, titled Sliced, in Backlog, with no labels, relations or
# comments, and the sub-issues $2, given with their statuses in Lab's, as
# JSON in the order they were made, like {"ABC-123":"Backlog",
# "ABC-125":"Canceled"}. It is what stub_linear_holder answers a question
# for a card with, in $TMP/linear/card.json, for a card that was sliced.
sliced_card_answer() {
  jq -cn --arg card "$1" --argjson subs "$2" --argjson states "$CARD_STATUSES" '
    def status($name): $states[] | select(.name == $name) | {name, type};
    def none: {nodes: [], pageInfo: {hasNextPage: false}};
    {data: {issues: {nodes: [{identifier: $card, title: "Sliced", url: "", description: "", archivedAt: null,
      trashed: false, state: status("Backlog"), labels: none, parent: null, project: null, comments: none,
      relations: none, inverseRelations: none,
      children: {nodes: [$subs | to_entries | to_entries[]
          | {identifier: .value.key, title: "Slice", trashed: false, state: status(.value.value),
             createdAt: "2026-01-0\(.key + 1)T00:00:00.000Z"}],
        pageInfo: {hasNextPage: false}}}]}}}'
}

# Linear's answer when asked for the card $1's labels and its team's quick
# label in the Flow group, as `task new --quick` asks before it puts that
# label on the card: the card, whose id is uuid-<card>, with $2 as its
# labels, as JSON objects, or none when $2 is empty or left out, and team
# ABC's quick label of the Flow group, abc-quick, or no such label anywhere
# when $3 is none. $4 names another label of the group in quick's place, as
# research for `task new --research`, whose id is abc-<the label>.
flow_read() {
  local label=${4:-quick} found
  found="{\"id\":\"abc-$label\",\"name\":\"$label\",\"team\":{\"key\":\"ABC\"}}"
  [ "${3:-}" != none ] || found=''
  printf '{"data":{"issues":{"nodes":[{"id":"uuid-%s","identifier":"%s","labels":{"nodes":[%s]}}]},"issueLabels":{"nodes":[%s]}}}' \
    "$1" "$1" "${2:-}" "$found"
}
# Linear's answer to the change that puts the label on: the card's labels as
# they are now, $1, as JSON objects.
flow_saved() { printf '{"data":{"issueUpdate":{"success":true,"issue":{"labels":{"nodes":[%s]}}}}}' "$1"; }

# Linear's answer when asked for one card, with the cards that block it: the
# card $1, titled $2, of the type $3, in Lab's status named $4, and blocked
# by the cards $5, given with their statuses, as JSON in Linear's order, like
# {"ABC-121":"In Progress","ABC-120":"Done"}, or each with the card it was
# sliced from too, like {"ABC-121":{"status":"In Progress","parent":"ABC-100"}}:
# a blocker given its status alone has no parent. $6 is the card it was sliced
# from, or none when empty, blocked by the cards $7, given the same way. $8,
# when it is cut, says Linear has more of the card's relations than it sent.
# Each card is also related to ABC-999, which is not done, as a card that
# does not block it.
blocked_card_answer() {
  local none='{}'
  jq -cn --arg card "$1" --arg title "$2" --arg type "$3" --arg now "$4" --argjson blockers "${5:-$none}" \
    --arg parent "${6:-}" --argjson above "${7:-$none}" --arg cut "${8:-}" --argjson states "$CARD_STATUSES" '
    def status($name): $states[] | select(.name == $name) | {name, type};
    def relations($by; $more): {nodes: ([{type: "related", issue: {identifier: "ABC-999", state: status("Todo")}}]
        + [$by | to_entries[] | (.value | if type == "object" then . else {status: .} end) as $v
           | {type: "blocks", issue: ({identifier: .key, state: status($v.status)}
               + (if $v.parent == null then {} else {parent: {identifier: $v.parent}} end))}]),
      pageInfo: {hasNextPage: $more}};
    {data: {issues: {nodes: [{identifier: $card, title: $title, state: {name: $now},
      labels: {nodes: [{name: $type, parent: {name: "Type"}}]},
      inverseRelations: relations($blockers; $cut == "cut"),
      parent: (if $parent == "" then null
        else {identifier: $parent, inverseRelations: relations($above; false)} end)}]}}}'
}

# A Linear that has the card $1, titled $2, of the type $3, and a key to ask
# it with. The key is exported, so it is found wherever ocnus's home is
# and whatever a case writes in the env file.
linear_has_card() {
  export LINEAR_API_KEY=$KEY
  stub_linear
  linear_answers "$(card_answer "$@")"
}

# A team's statuses as Linear keeps them, each with its kind and its place in
# the team's order, listed out of that order as Linear may send them. Lab's
# and PHY's, with two started statuses:
LAB_STATUSES='[{"id":"s-review","name":"In Review","type":"started","position":4},
  {"id":"s-done","name":"Done","type":"completed","position":5},
  {"id":"s-progress","name":"In Progress","type":"started","position":3},
  {"id":"s-todo","name":"Todo","type":"unstarted","position":2},
  {"id":"s-backlog","name":"Backlog","type":"backlog","position":1},
  {"id":"s-triage","name":"Triage","type":"triage","position":0},
  {"id":"s-canceled","name":"Canceled","type":"canceled","position":6},
  {"id":"s-duplicate","name":"Duplicate","type":"canceled","position":7}]'
# Lab's statuses and Ready to Deploy, a started status after In Review, where
# a team's map can put a card at its merge. The cards the chain's questions
# list (waiting_card, blocks_answer) and the cards that block a card
# (blocked_card_answer) may be in any of them.
CARD_STATUSES=${LAB_STATUSES%]}',
  {"id":"s-deploy","name":"Ready to Deploy","type":"started","position":4.5}]'
# And a team that calls them something else.
OTHER_STATUSES='[{"id":"o-shipped","name":"Shipped","type":"completed","position":40},
  {"id":"o-checking","name":"Checking","type":"started","position":30},
  {"id":"o-doing","name":"Doing","type":"started","position":20},
  {"id":"o-waiting","name":"Waiting","type":"unstarted","position":10}]'
# A team like PHY's, whose cards start in Triage and whose first not-started
# status is Ready for Dev. It has two, listed out of their order.
PHY_STATUSES='[{"id":"p-triage","name":"Triage","type":"triage","position":0},
  {"id":"p-backlog","name":"Backlog","type":"backlog","position":1},
  {"id":"p-next","name":"Up Next","type":"unstarted","position":3},
  {"id":"p-ready","name":"Ready for Dev","type":"unstarted","position":2},
  {"id":"p-progress","name":"In Progress","type":"started","position":4},
  {"id":"p-done","name":"Done","type":"completed","position":5}]'
# A team with a longer board, whose cards go through Code Review, QA and
# Ready to Deploy after In Progress, listed out of their order. Its last
# started status by place is Ready to Deploy.
LONG_STATUSES='[{"id":"l-review","name":"Code Review","type":"started","position":4},
  {"id":"l-deploy","name":"Ready to Deploy","type":"started","position":6},
  {"id":"l-qa","name":"QA","type":"started","position":5},
  {"id":"l-progress","name":"In Progress","type":"started","position":3},
  {"id":"l-todo","name":"Todo","type":"unstarted","position":2},
  {"id":"l-backlog","name":"Backlog","type":"backlog","position":1},
  {"id":"l-done","name":"Done","type":"completed","position":7},
  {"id":"l-canceled","name":"Canceled","type":"canceled","position":8}]'
# A team whose cards wait for the human's approval in a status of their own,
# Needs Approval, which is its first not-started status by place, before
# Ready for Dev, its second, listed out of their order. So ocnus's own rule
# would put an approved card in Needs Approval, and a card written up and not
# approved yet is in a not-started status.
GATED_STATUSES='[{"id":"g-ready","name":"Ready for Dev","type":"unstarted","position":3},
  {"id":"g-approval","name":"Needs Approval","type":"unstarted","position":2},
  {"id":"g-backlog","name":"Backlog","type":"backlog","position":1},
  {"id":"g-review","name":"In Review","type":"started","position":5},
  {"id":"g-progress","name":"In Progress","type":"started","position":4},
  {"id":"g-done","name":"Done","type":"completed","position":6},
  {"id":"g-canceled","name":"Canceled","type":"canceled","position":7}]'

# A card as a move's answer lists it: the card $1, in its team's status
# named $2, with the team's statuses ($3 as JSON, or Lab's).
move_card() {
  jq -cn --arg card "$1" --arg now "$2" --argjson states "${3:-$LAB_STATUSES}" \
    '{id: ("id-" + $card), identifier: $card,
      state: ($states[] | select(.name == $now)), team: {states: {nodes: $states}}}'
}
# Linear's answer to a move's question: the card $1, in its team's status
# named $2, with the team's statuses ($3 as JSON, or Lab's), and its
# sub-issues ($4, a JSON list of move_card's, or none). For a slice, the card
# it was sliced from: $5 its ID, $6 its status, by name, in the same team's
# statuses, and $7 its sub-issues with their statuses, as JSON in Linear's
# order, like {"ABC-122":"Done","ABC-123":"In Progress"}. With no $5 the card
# has no parent.
move_answer() {
  local parent=null none='{}'
  [ -z "${5:-}" ] || parent=$(jq -cn --argjson card "$(move_card "$5" "$6" "${3:-}")" \
    --argjson subs "${7:-$none}" --argjson states "${3:-$LAB_STATUSES}" \
    '$card + {children: {nodes: [$subs | to_entries[]
       | {identifier: .key, state: (.value as $now | $states[] | select(.name == $now) | {type})}],
     pageInfo: {hasNextPage: false}}}')
  jq -cn --argjson card "$(move_card "$1" "$2" "${3:-}")" --argjson subs "${4:-[]}" --argjson parent "$parent" \
    '{data: {issues: {nodes: [$card + {children: {nodes: $subs}, parent: $parent}]}}}'
}
# Linear's answer to the move itself: the card now in the status named $1
# ($2 the team's statuses as JSON, or Lab's).
moved_answer() {
  jq -cn --arg now "$1" --argjson states "${2:-$LAB_STATUSES}" \
    '{data: {issueUpdate: {success: true, issue: {state: ($states[] | select(.name == $now))}}}}'
}
# Linear's answer when asked for a team's statuses, as `linear moves` asks
# before it saves a status's name: the team $1 with the statuses $2 (JSON, or
# the long board's), or no such team when $1 is empty.
team_states_answer() {
  jq -cn --arg team "$1" --argjson states "${2:-$LONG_STATUSES}" '
    {data: {teams: {nodes: (if $team == "" then [] else [{key: $team}] end)},
      workflowStates: {nodes: (if $team == "" then [] else [$states[] | {name, type, position}] end)}}}'
}
# Map team $1's moves in the settings file, as `linear moves` writes them:
# each pair after it a move and where the team's cards go then, a status's
# name or leave. The rest of the file is left as it is, and the file is made
# when there is none.
#   team_map <team> <move> <status|leave> [<move> <status|leave>]...
team_map() {
  local team=$1 file=$HOME/.config/ocnus/settings.json moves='{}'
  shift
  while [ "$#" -ge 2 ]; do
    moves=$(jq -cn --argjson m "$moves" --arg k "$1" --arg v "$2" '$m + {($k): $v}')
    shift 2
  done
  mkdir -p "${file%/*}"
  [ -f "$file" ] || printf '{}\n' > "$file"
  jq --arg t "$team" --argjson m "$moves" '.teams[$t].moves = ((.teams[$t].moves // {}) + $m)' "$file" > "$file.new" &&
    mv "$file.new" "$file"
}
# Linear's answer to a change that a key with Read permission alone may not
# make, at HTTP 400.
NO_WRITE='{"errors":[{"message":"Invalid scope: `write` required","extensions":{"type":"forbidden","code":"FORBIDDEN","statusCode":403,"userError":true,"userPresentableMessage":"You need the write scope to make this change."}}]}'
# Linear's answer to a change of a card it does not have, which `status` and
# `linear key` ask for to learn whether a key may change cards.
NO_SUCH_CARD='{"errors":[{"message":"Entity not found: Issue","path":["issueUpdate"],"locations":[{"line":1,"column":12}],"extensions":{"type":"invalid input","code":"INPUT_ERROR","statusCode":400,"userError":true,"userPresentableMessage":"Could not find referenced Issue."}}],"data":null}'

# The calls that asked Linear to change a card, one line each.
changes_sent() { curl_calls | grep issueUpdate || true; }

# Linear's answer to a comment made on the card $1: the comment, on that card.
comment_answer() {
  jq -cn --arg card "$1" '{data: {commentCreate: {success: true,
    comment: {id: "comment-1", body: "What the comment says.", issue: {identifier: $card}}}}}'
}
# The comments Linear was asked to make, one line each: the card the comment
# is on, a tab, then its text.
comments_sent() {
  curl_calls | grep -F commentCreate | sed 's/.*--data-binary \(.*\) --write-out .*/\1/' |
    jq -r '.variables.input | "\(.issueId)\t\(.body)"' 2>/dev/null || true
}
# A stand-in for `curl` that keeps the ocnus attachment of each card, as
# Linear keeps it, for the cases that hand a card over: it logs each call as
# stub_linear does, and answers attachmentCreate by keeping the metadata it
# was given in $TMP/linear/attachment-<card>.json, in place of any kept
# before, and a question about a card's
# attachments with the metadata kept for that card, as attachment_answer
# gives it, or with none, and one about several cards' attachments, as
# ocnus's watch asks it, with each card that has one kept and that the
# question's $filter picks, as Linear reads it (LINEAR_FILTER_DEF), newest
# first, which is the highest number, up to the question's first. It keeps
# what it answered such a question, the Nth call, in
# $TMP/linear/judged-N.json. A question for a card, as `task pickup` asks it
# for a research card's title, is answered with $TMP/linear/card-<card>.json
# for the card it names by its team and number, as `task start` asks for a
# sub-issue a pickup starts, when the case gave one, or else with
# $TMP/linear/card.json, as linear_holder_card leaves it, or with no such
# card. The question for a
# card's Machine label (holder_label) is answered with the labels kept for
# that card in $TMP/linear/labels-<card>.json, as card_labels and each
# change leave them, and the group machine_group leaves, or mac-a and mac-b;
# the question for a card's labels alone (handover_label_off) is answered
# with the labels kept for it the same way;
# a change of its labels (issueUpdate) changes the labels kept for it, and
# is answered with them, as Linear answers it. The question for a card's
# history, which ocnus asks before it makes a move or a label it kept
# (kept_overtaken), is answered with no change at all, and with the IDs of
# the Machine group's labels. Both homes of a case
# ask the same stand-in, so what one writes is what the other reads. A
# canned answer for the Nth call,
# $TMP/linear/N.json, is given in its place, as stub_linear gives one,
# counting from the case's first call, or from the last linear_afresh. A
# kind of request that holder_refuses names is refused instead, as Linear
# refuses it for its rate limit or a server's error.
stub_linear_holder() {
  mkdir -p "$TMP/linear"
  { printf '#!/usr/bin/env bash\nT=%q\nPICKS=%q\n' "$TMP" "$LINEAR_FILTER_DEF"; cat <<'STUB'; } | stand_in "$TMP/bin/curl"
printf '%s\n' "$*" >> "$T/curl-calls.log"
cat >> "$T/curl-stdin.log"
body='' headers=''
while [ "$#" -gt 0 ]; do
  [ "$1" != --data-binary ] || body=${2:-}
  [ "$1" != --dump-header ] || headers=${2:-}
  shift
done
n=$(( $(cat "$T/linear/count" 2>/dev/null || echo 0) + 1 ))
echo "$n" > "$T/linear/count"
if [ -f "$T/linear/$n.json" ]; then
  cat "$T/linear/$n.json"
  printf '\n200'
  exit 0
fi
# A kind of request refused, as holder_refuses leaves it: at its HTTP
# status, and for 429, with the headers of Linear's rate limit.
case $body in
  *attachmentCreate*) kind=write ;;
  *'mine: issueLabels('*) kind=label ;;
  *issueUpdate*) kind=change ;;
  *attachments*) kind=read ;;
  *) kind=other ;;
esac
for f in "$T/linear/refuse-all" "$T/linear/refuse-$kind"; do
  [ -f "$f" ] || continue
  read -r status reset < "$f"
  if [ "$status" = 429 ]; then
    [ -z "$headers" ] ||
      printf 'HTTP/2 429\r\nx-ratelimit-requests-remaining: 0\r\nx-ratelimit-requests-reset: %s000\r\n\r\n' "$reset" > "$headers"
    printf '%s' '{"errors":[{"message":"Rate limit exceeded. Only 2500 requests are allowed per 1 hour."}]}'
  else
    printf '%s' '{"errors":[{"message":"Service unavailable"}]}'
  fi
  printf '\n%s' "$status"
  exit 0
done
card=$(printf '%s' "$body" | jq -r '.variables.input.issueId // .variables.card // ""')
# The Machine group's labels, as machine_group leaves them, or mac-a's and
# mac-b's, the workspace's.
group=$(cat "$T/linear/machine-group.json" 2>/dev/null ||
  printf '%s' '[{"id":"machine-mac-a","name":"mac-a","team":null},{"id":"machine-mac-b","name":"mac-b","team":null}]')
case $body in
  *'mine: issueLabels('*)
    # A card's Machine label: the card with the labels kept for it, this
    # machine's label in the group, and one label of the group at all.
    jq -cn --arg card "$card" --argjson body "$body" --argjson group "$group" \
      --slurpfile kept <(cat "$T/linear/labels-$card.json" 2>/dev/null) '
      {data: {issue: {id: ("uuid-" + $card), identifier: $card, labels: {nodes: ($kept[0] // [])}},
        mine: {nodes: [$group[] | select(.name == $body.variables.machine)]},
        group: {nodes: [$group[] | {id}] | .[:1]}}}'
    ;;
  *'query HandoverLabel('*)
    # A card's labels, for its before build label (handover_label_off): the
    # labels kept for it.
    jq -cn --arg card "$card" --slurpfile kept <(cat "$T/linear/labels-$card.json" 2>/dev/null) '
      {data: {issue: {id: ("uuid-" + $card), identifier: $card, labels: {nodes: ($kept[0] // [])}}}}'
    ;;
  *issueUpdate*)
    # A change of a card's labels: those taken off go, and those added come
    # from the Machine group, kept for the card until the next change.
    card=$(printf '%s' "$body" | jq -r '.variables.id | sub("^uuid-"; "")')
    jq -c --argjson body "$body" --argjson group "$group" '
      [.[] | select(.id as $i | ($body.variables.input.removedLabelIds // []) | index($i) | not)]
      + [$group[] | select(.id as $i | ($body.variables.input.addedLabelIds // []) | index($i))
         | {id, name, parent: {name: "Machine"}}]' \
      <(cat "$T/linear/labels-$card.json" 2>/dev/null || echo '[]') > "$T/linear/labels-$card.new" &&
      mv "$T/linear/labels-$card.new" "$T/linear/labels-$card.json"
    jq -c '{data: {issueUpdate: {success: true, issue: {labels: {nodes: [.[] | {name, parent}]}}}}}' \
      "$T/linear/labels-$card.json"
    ;;
  *'issues('*'attachments('*)
    # The attachments of several cards at once, as ocnus's watch asks for
    # them: of the cards kept, those the question's $filter picks, as Linear
    # reads it, newest first, which is the highest number, up to its first.
    pool=$(cd "$T/linear" && for f in attachment-*.json; do
      [ -f "$f" ] || continue
      f=${f#attachment-}
      printf '%s\n' "${f%.json}"
    done)
    if ! kept=$(jq -Rrn --argjson body "$body" "$PICKS"'
        [inputs | select(length > 0) | {identifier: .}]
        | sort_by(.identifier | sub("^.*-"; "") | tonumber) | reverse
        | [.[] | select(picks($body.variables.filter; false))]
        | .[:($body.variables.first // length)] | .[].identifier' <<< "$pool" 2>&1); then
      jq -cn --arg why "$kept" '{errors: [{message: $why}]}'
      printf '\n200'
      exit 0
    fi
    for c in $kept; do
      jq -c --arg card "$c" '{identifier: $card,
        attachments: {nodes: [{url: ("https://ocnus.invalid/card/" + $card), metadata: .}]}}' "$T/linear/attachment-$c.json"
    done | jq -sc '{data: {issues: {nodes: .}}}' > "$T/linear/judged-$n.json"
    cat "$T/linear/judged-$n.json"
    ;;
  *attachmentCreate*)
    printf '%s' "$body" | jq -c '.variables.input.metadata' > "$T/linear/attachment-$card.json"
    jq -cn --arg card "$card" '{data: {attachmentCreate: {success: true,
      attachment: {url: ("https://ocnus.invalid/card/" + $card), issue: {identifier: $card}}}}}'
    ;;
  *attachments*)
    jq -cn --arg card "$card" --slurpfile kept <(cat "$T/linear/attachment-$card.json" 2>/dev/null) '
      {data: {issue: {identifier: $card, attachments: {nodes:
        [$kept[] | {url: ("https://ocnus.invalid/card/" + $card), metadata: .}]}}}}'
    ;;
  *'history(first:'*)
    # A card's history, as ocnus asks before it makes a move or a label it
    # kept (kept_overtaken): no change at all, with the Machine group's
    # labels. A case that needs changes cans history_answer's.
    one=$(printf '%s' "$body" | jq -r '"\(.variables.team // "")-\(.variables.number // "")"' 2>/dev/null) || one=''
    jq -cn --arg card "$one" --argjson group "$group" \
      '{data: {issues: {nodes: [{identifier: $card, history: {nodes: []}}]}, machineLabels: {nodes: [$group[] | {id}]}}}'
    ;;
  *'issues('*)
    one=$(printf '%s' "$body" | jq -r '"\(.variables.team // "")-\(.variables.number // "")"' 2>/dev/null) || one=''
    if [ -f "$T/linear/card-$one.json" ]; then cat "$T/linear/card-$one.json"
    elif [ -f "$T/linear/card.json" ]; then cat "$T/linear/card.json"
    else printf '{"data":{"issues":{"nodes":[]}}}'
    fi
    ;;
  *) printf '{"errors":[{"message":"the stand-in knows no such question"}]}' ;;
esac
printf '\n200'
STUB
}
# stub_linear_holder refusing each request of the kind $1 from now on: write,
# a card's attachment written; read, the attachments of a card, or of
# several; label, the question for a card's Machine label; change, a change
# of a card's labels; or all, every request. It answers at the HTTP status
# $2: 503, with Linear's error for it, or 429, its rate limit, with headers
# that say its requests reset at $3, in seconds since the epoch. With none
# as $2, it answers that kind again.
#   holder_refuses <write|read|label|change|all> <503|429|none> [<reset>]
holder_refuses() {
  mkdir -p "$TMP/linear"
  if [ "$2" = none ]; then rm -f "$TMP/linear/refuse-$1"; else printf '%s %s\n' "$2" "${3:-0}" > "$TMP/linear/refuse-$1"; fi
}
# The labels of the Machine group that stub_linear_holder has: one for each
# name given, the workspace's, or none at all, as when Linear has no such
# group, when no name is. Without it, the group has mac-a and mac-b.
#   machine_group [<name>]...
machine_group() {
  local n out='[]'
  mkdir -p "$TMP/linear"
  for n in "$@"; do
    out=$(jq -c --arg n "$n" '. + [{id: ("machine-" + $n), name: $n, team: null}]' <<< "$out")
  done
  printf '%s\n' "$out" > "$TMP/linear/machine-group.json"
}
# The card $1's labels as stub_linear_holder keeps them, $2 a JSON list of
# {id, name, parent}, as Linear lists a card's labels.
card_labels() { mkdir -p "$TMP/linear"; printf '%s\n' "$2" > "$TMP/linear/labels-$1.json"; }
# The names of the card $1's labels of the Machine group, as
# stub_linear_holder keeps them, a comma between, or nothing.
machine_label() {
  jq -r '[.[] | select(.parent.name? == "Machine") | .name] | join(",")' "$TMP/linear/labels-$1.json" 2>/dev/null || true
}
# The changes of a card's labels that holder_label asked for, one line each:
# the change's variables, as JSON, with the card's id and what was added and
# taken off.
label_changes() {
  curl_calls | grep -F issueUpdate | grep -F 'labels(first: 100)' | sed 's/.*--data-binary \(.*\) --write-out .*/\1/' |
    jq -c '.variables' 2>/dev/null || true
}
# The card stub_linear_holder answers a question for a card with, as
# card_answer gives it, with the same words.
linear_holder_card() { card_answer "$@" > "$TMP/linear/card.json"; }
# Count the stand-in's calls afresh, from its first answer again: the
# next call is its first, for stub_linear and stub_linear_holder alike.
linear_afresh() { rm -f "$TMP/linear/count"; }

# Linear's answer when asked for the ocnus attachment on the card $1: the
# card, with the attachment at ocnus's URL holding the metadata $2, as
# JSON, or with no such attachment when $2 is left out.
attachment_answer() {
  jq -cn --arg card "$1" --argjson meta "${2:-null}" '{data: {issue: {identifier: $card, attachments: {nodes:
    (if $meta == null then [] else [{url: ("https://ocnus.invalid/card/" + $card), metadata: $meta}] end)}}}}'
}
# The attachments Linear was asked to write, one line each: what was asked,
# as JSON, with the card, its URL, title, subtitle and metadata.
attachments_sent() {
  curl_calls | grep -F attachmentCreate | sed 's/.*--data-binary \(.*\) --write-out .*/\1/' |
    jq -c '.variables.input' 2>/dev/null || true
}
# The calls that asked Linear to remove or change a relation between two
# cards, one line each. Only linear unrelate removes one, of the kind related
# alone, and nothing in ocnus changes one.
relations_changed() { curl_calls | grep -E 'issueRelation(Delete|Update)' || true; }

# --- the chain --------------------------------------------------------------

# A card that waits to start, as the chain's questions list it: the card $1,
# in Lab's status named $2, blocked by the cards $3, given with their
# statuses, as JSON in Linear's order, like {"ABC-1":"Done"}, or each with the
# card it was sliced from too, as blocked_card_answer takes them, or by none
# when empty. $4 says which sections its description has: both, when left out,
# spec or plan for that one alone, none, shown for both in the form Linear's
# own tools write, with \r at the end of each line, or fenced for both inside
# a code block alone, which are the card's text and no sections. $5 is the
# card it was sliced from, or none when empty, blocked by the cards $6, given
# as $3 is. $7 is its sub-issues, a JSON list in the order Linear sends them,
# each [<ID>, <status>, <sections>, <n>]: n is its place in the order they
# were made, 1 when left out, and its sections both when left out. $8, when
# it is cut, says Linear has more of the card's relations than it sent. Each
# card is also related to ABC-999, which is not done, as a card that does not
# block it.
waiting_card() {
  local none='{}'
  jq -cn --arg card "$1" --arg now "$2" --argjson blockers "${3:-$none}" --arg sections "${4:-both}" \
    --arg parent "${5:-}" --argjson above "${6:-$none}" --argjson subs "${7:-[]}" --arg cut "${8:-}" \
    --argjson states "$CARD_STATUSES" '
    def status($name): $states[] | select(.name == $name) | {name, type};
    def text($s): "What is wanted.\n\n" + (
      if $s == "both" then "+++ ## Specification\n\n**Why:** x\n\n+++\n\n+++ ## Plan\n\n**Approach:** y\n\n+++"
      elif $s == "spec" then "+++ ## Specification\n\n**Why:** x\n\n+++"
      elif $s == "plan" then "+++ ## Plan\n\n**Approach:** y\n\n+++"
      elif $s == "shown" then ">>> ## Specification\r\n\r\n**Why:** x\r\n\r\n>>>\r\n\r\n>>> ## Plan\r\n\r\n**Approach:** y\r\n\r\n>>>\r"
      elif $s == "fenced" then "```\n+++ ## Specification\n+++\n+++ ## Plan\n+++\n```"
      else "" end) + "\n\n## Breakdown\n\nOne piece.";
    def relations($by; $more): {nodes: ([{type: "related", issue: {identifier: "ABC-999", state: status("Todo")}}]
        + [$by | to_entries[] | (.value | if type == "object" then . else {status: .} end) as $v
           | {type: "blocks", issue: ({identifier: .key, state: status($v.status)}
               + (if $v.parent == null then {} else {parent: {identifier: $v.parent}} end))}]),
      pageInfo: {hasNextPage: $more}};
    {identifier: $card, description: text($sections), state: status($now),
     inverseRelations: relations($blockers; $cut == "cut"),
     parent: (if $parent == "" then null else {identifier: $parent, inverseRelations: relations($above; false)} end),
     children: {nodes: [$subs[] | {identifier: .[0], state: status(.[1]), description: text(.[2] // "both"),
         createdAt: ("2026-01-0\(.[3] // 1)T00:00:00.000Z")}],
       pageInfo: {hasNextPage: false}}}'
}
# Linear's answer to the chain's question about a merged card: the card $1, in
# Lab's status named $2, which blocks the cards $3, a JSON list of
# waiting_card's, or none when left out. $4 is the card it was sliced from,
# or none when empty, in the status named $5, which blocks the cards $6,
# given as $3 is. $7, when it is cut, says Linear has more of the card's
# relations than it sent. Each of the two is also related to ABC-998, a card
# that is ready but that it does not block.
blocks_answer() {
  jq -cn --arg card "$1" --arg now "$2" --argjson waits "${3:-[]}" --arg parent "${4:-}" --arg then "${5:-}" \
    --argjson above "${6:-[]}" --arg cut "${7:-}" --argjson related "$(waiting_card ABC-998 Todo)" \
    --argjson states "$CARD_STATUSES" '
    def status($name): $states[] | select(.name == $name) | {name, type};
    def relations($cards; $more): {nodes: ([{type: "related", relatedIssue: $related}]
        + [$cards[] | {type: "blocks", relatedIssue: .}]), pageInfo: {hasNextPage: $more}};
    {data: {issues: {nodes: [{identifier: $card, state: status($now), relations: relations($waits; $cut == "cut"),
      parent: (if $parent == "" then null
        else {identifier: $parent, state: status($then), relations: relations($above; false)} end)}]}}}'
}
# Linear's answer with one page of the cards that wait to start: $1, a JSON
# list of waiting_card's, and $2, where the next page starts, or nothing when
# this page is the last.
waiting_page() {
  jq -cn --argjson cards "$1" --arg next "${2:-}" \
    '{data: {issues: {nodes: $cards,
       pageInfo: {hasNextPage: ($next != ""), endCursor: (if $next == "" then null else $next end)}}}}'
}
# The watch's catch-up last ran $1 seconds ago, as a pass notes it.
#   ready_ran <age>
ready_ran() {
  mkdir -p "$HOME/.config/ocnus/merges"
  printf '%s\n' "$(($(date +%s) - $1))" > "$HOME/.config/ocnus/merges/.ready"
}

# --- what the store holds of a card -----------------------------------------
#
# For a card of a team with a map, ocnus tells that it is approved, and that
# it has started, from the hand-offs it recorded (moves_records in moves.sh).
# These put such a hand-off straight into the store, so that Linear is asked
# nothing and no card is moved, as recording one with `task handoff` or
# starting the card with `task start` would.

# One statement against the hand-off store of the case, and its answer.
records_q() { sqlite3 -init /dev/null -batch "$HOME/.config/ocnus/ocnus.db" "$1" 2>&1; }
# Make the store, as ocnus makes it, when the case has none yet: a hand-off
# of a card of no team, in the space $1, is recorded and taken out again, so
# that the store has the table and no row of it.
records_store() {
  local out
  [ ! -f "$HOME/.config/ocnus/ocnus.db" ] || return 0
  out=$(printf 'step: define\nstatus: done\nnext: plan\nsummary: Made the store.\n' |
    "$E" task handoff "$1" ZZZ-0 2>&1) || fail "could not make the hand-off store in '$1': $out"
  records_q "delete from handoffs where card = 'ZZZ-0';" >/dev/null
}
# Put the row given into the store: the card $1, in the space $2, with its
# step, its status and what comes next.
records_row() {
  local out
  records_store "$2"
  out=$(records_q "insert into handoffs (at, space, card, step, status, next)
    values (strftime('%Y-%m-%dT%H:%M:%SZ', 'now'), '$2', '$1', '$3', '$4', '$5');") && [ -z "$out" ] ||
    fail "could not put the $3 row of $1 in the store of '$2': $out"
}
# The card $1's approval is recorded in the space $2, demo when left out, as
# breakdown's done hand-off with start next records it.
#   approval_recorded <card> [<space>]
approval_recorded() { records_row "$1" "${2:-demo}" breakdown done start; }
# `task start` has recorded the card $1's start in the space $2, demo when
# left out.
#   start_recorded <card> [<space>]
start_recorded() { records_row "$1" "${2:-demo}" start done refresh; }
# `task new` has begun another run of the card $1 in the space $2, demo when
# left out: what was recorded of it before belongs to the run before.
#   run_begun <card> [<space>]
run_begun() { records_row "$1" "${2:-demo}" new done define; }
# The card $1's merge is recorded in the space $2, demo when left out, as
# ocnus's watch or a hand-off records it: pr done with merged next.
#   merged_in_store <card> [<space>]
merged_in_store() { records_row "$1" "${2:-demo}" pr done merged; }

# --- archiving --------------------------------------------------------------

# A card as the archive's questions list it: the card $1, in Lab's status
# named $2, with the parent card $3 (an ID, or none when empty) in Lab's
# status named $4, and the sub-issues $5 (a JSON list of IDs, or none).
archive_node() {
  jq -cn --arg card "$1" --arg now "$2" --arg parent "${3:-}" --arg then "${4:-}" --argjson kids "${5:-[]}" \
    --argjson states "$LAB_STATUSES" \
    '{id: ("id-" + $card), identifier: $card,
      state: ($states[] | select(.name == $now) | {name, type}),
      parent: (if $parent == "" then null
        else {identifier: $parent, state: ($states[] | select(.name == $then) | {name, type})} end),
      children: {nodes: [$kids[] | {identifier: .}]}}'
}
# Linear's answer to the archive's question about the merged card: the card
# $1, in Lab's status named $2, with the parent card $3 (an ID, or none when
# empty) in Lab's status named $4, and the sub-issues $5 (a JSON list of IDs,
# or none).
archive_card_answer() {
  jq -cn --argjson card "$(archive_node "$@")" '{data: {issues: {nodes: [$card]}}}'
}
# A card as a page of closed cards lists it, with the same arguments.
closed_card() { archive_node "$@"; }
# Linear's answer to the archive's question about a family: the parent card
# $1, in Lab's status named $2, and its sub-issues $3 with their statuses, as
# JSON in Linear's order, like {"ABC-122":"Done","ABC-123":"Canceled"}. $4 is
# a JSON list of the sub-issues that have sub-issues of their own, or none;
# $5 is true when Linear has more sub-issues than it was asked for; and $6 is
# the parent's own parent, or none.
family_answer() {
  local none='{}'
  jq -cn --arg card "$1" --arg now "$2" --argjson subs "${3:-$none}" --argjson deep "${4:-[]}" \
    --argjson more "${5:-false}" --arg parent "${6:-}" --argjson states "$LAB_STATUSES" \
    'def status($name): $states[] | select(.name == $name) | {name, type};
     {data: {issues: {nodes: [{id: ("id-" + $card), identifier: $card, state: status($now),
       parent: (if $parent == "" then null else {identifier: $parent} end),
       children: {nodes: [$subs | to_entries[]
           | .key as $sub
           | {id: ("id-" + $sub), identifier: $sub, state: status(.value),
              children: {nodes: (if any($deep[]; . == $sub) then [{identifier: ($sub + "0")}] else [] end)}}],
         pageInfo: {hasNextPage: $more}}}]}}}'
}
# Linear's answer with one page of closed cards: $1, a JSON list of
# closed_card's, and $2, where the next page starts, or nothing when this
# page is the last.
closed_page() {
  jq -cn --argjson cards "$1" --arg next "${2:-}" \
    '{data: {issues: {nodes: $cards,
       pageInfo: {hasNextPage: ($next != ""), endCursor: (if $next == "" then null else $next end)}}}}'
}
# Linear's answer to archiving a card.
ARCHIVED='{"data":{"issueArchive":{"success":true}}}'

# From now on, Linear leaves out what is archived, as the real one does: the
# stand-in curl (stub_linear) leaves out of an answer's list of cards each
# card marked archived, unless the question's issues(...) asks for archived
# cards with includeArchived: true, and out of each card's relations and
# inverseRelations each relation marked archived, unless that list asks for
# archived ones. Archiving a card archives its relations with it, so a list
# of an archived card's relations that does not ask for them is empty, and so
# is the relation to it in another card's list. archived_in marks them. Call
# it after whatever starts Linear's answers again, which removes it.
linear_hides_archived() {
  mkdir -p "$TMP/linear"
  cat > "$TMP/linear/hide-archived.jq" <<'EOF'
def asks($q; $list): $q | test("(^|[^A-Za-z])" + $list + "\\([^)]*includeArchived: *true");
def archived: type == "object" and .archivedAt != null;
def hide($list; $keep):
  if $keep or type != "object" or (.[$list].nodes | type) != "array" then .
  else .[$list].nodes |= map(select(archived | not)) end;
def sweep($rel; $inv):
  if type == "object" then map_values(sweep($rel; $inv)) | hide("relations"; $rel) | hide("inverseRelations"; $inv)
  elif type == "array" then map(sweep($rel; $inv))
  else . end;
(($body | fromjson? | .query? | strings) // "") as $q
| sweep(asks($q; "relations"); asks($q; "inverseRelations"))
| if (.data.issues.nodes | type) == "array" and (asks($q; "issues") | not)
  then .data.issues.nodes |= map(select(archived | not)) else . end
EOF
}
# Linear's answer $1, with the cards $2 and after archived: each of them,
# wherever the answer has it, is marked archived, and so is each relation
# that names one of them, at either end: every relation in such a card's own
# lists, and in another card's, each one whose other card is one of them.
#   archived_in <answer> <card>...
archived_in() {
  local answer=$1
  shift
  jq -c --argjson ids "$(printf '%s\n' "$@" | jq -Rcn '[inputs]')" '
    def marked: . + {archivedAt: "2026-12-08T13:42:00.000Z"};
    def named: type == "object" and ((.identifier? // null) as $id | any($ids[]; . == $id));
    def ends($all): .nodes |= map(if type == "object" and ($all or ((.issue // .relatedIssue) | named))
      then marked else . end);
    def mark:
      if type == "array" then map(mark)
      elif type == "object" then
        named as $self
        | map_values(mark)
        | (if $self then marked else . end)
        | (if (.relations.nodes | type) == "array" then .relations |= ends($self) else . end)
        | (if (.inverseRelations.nodes | type) == "array" then .inverseRelations |= ends($self) else . end)
      else . end;
    mark' <<< "$answer"
}
# Linear's answer $1, with the cards $2 and after in Linear's trash: deleted,
# which archives them too, as archived_in marks them, and each of them,
# wherever the answer has it, says it is trashed.
#   trashed_in <answer> <card>...
trashed_in() {
  local answer=$1
  shift
  archived_in "$(jq -c --argjson ids "$(printf '%s\n' "$@" | jq -Rcn '[inputs]')" '
    def mark:
      if type == "array" then map(mark)
      elif type == "object" then map_values(mark)
        | (if (.identifier? // null) as $id | any($ids[]; . == $id) then . + {trashed: true} else . end)
      else . end;
    mark' <<< "$answer")" "$@"
}

# Whether a card is one an IssueFilter picks, as Linear reads the filter: a
# jq def, picks(<the filter>; <joined by or>), of the card, for the
# stand-ins that judge a question's $filter (linear_reads_filters,
# stub_linear_holder). Linear joins the fields of one object of a filter
# with and, but those of an item of an or with or too, so
# {or: [{team, number}]} picks every card of the team and every card with
# one of the numbers, as LAB-473's build found on the real Linear: <joined
# by or> says which join the object's fields get. The items of an and get
# and again, and a parent's filter gets the join of the object it is in.
# The def reads a card's team and number from its identifier, the kind of
# its status from state.type and its parent from parent.identifier. It
# knows the fields and, or, team.key, number, state.type and parent, each
# compared with eq or in, and stops, naming it, on any other.
LINEAR_FILTER_DEF='
def filter_team: (.identifier? // "") | sub("-[0-9]+$"; "");
def filter_number: (.identifier? // "") | sub("^.*-"; "") | tonumber? // null;
def compared($c; $v):
  if ($c | type) != "object" or ($c | length) == 0
  then error("the stand-in for Linear cannot read the comparison \($c | tojson)")
  else all($c | to_entries[];
    if .key == "eq" then .value == $v
    elif .key == "in" and (.value | type) == "array" then any(.value[]; . == $v)
    else error("the stand-in for Linear knows no comparison \(.key) of \(.value | tojson)") end) end;
def picks($f; $joined_by_or):
  . as $card
  | if ($f | type) != "object" then error("the stand-in for Linear cannot read the filter \($f | tojson)")
    else [$f | to_entries[] | .key as $k | .value as $v
      | if ($k == "and" or $k == "or") and ($v | type) != "array"
        then error("the stand-in for Linear cannot read the \($k) \($v | tojson)")
        elif $k == "and" then all($v[]; . as $g | $card | picks($g; false))
        elif $k == "or" then any($v[]; . as $g | $card | picks($g; true))
        elif $k == "team" and ($v | type) == "object" and ($v | keys) == ["key"] then compared($v.key; $card | filter_team)
        elif $k == "number" then compared($v; $card | filter_number)
        elif $k == "state" and ($v | type) == "object" and ($v | keys) == ["type"] then compared($v.type; $card.state.type?)
        elif $k == "parent" then ($card.parent? | type) == "object" and ($card.parent | picks($v; $joined_by_or))
        else error("the stand-in for Linear knows no filter field \($k) of \($v | tojson)") end]
      | if length == 0 then true elif $joined_by_or then any else all end
    end;'

# From now on, Linear reads a question's $filter as it does: the stand-in
# curl (stub_linear) keeps in an answer's list of cards only the cards the
# question's $filter variable picks (LINEAR_FILTER_DEF), in the answer's
# order, which is Linear's, newest first unless the question orders them,
# and no more of them than the question's first asks for, as Linear answers
# with the first cards that match. A filter with a field the stand-in does
# not know is answered with an error. A question with no $filter is answered
# as it was given. What it answered the Nth call is kept for judged_answer.
# Call it after whatever starts Linear's answers again, which removes it,
# and after linear_hides_archived, as Linear leaves archived cards out first.
linear_reads_filters() {
  mkdir -p "$TMP/linear"
  { printf '%s\n' "$LINEAR_FILTER_DEF"; cat <<'EOF'; } > "$TMP/linear/reads-filters.jq"
(($body | fromjson?) // null) as $q
| if ($q.variables.filter? | type) == "object" and (.data.issues.nodes? | type) == "array" then
    (try {kept: ([.data.issues.nodes[] | select(picks($q.variables.filter; false))]
           | if ($q.variables.first | type) == "number" then .[:$q.variables.first] else . end)}
     catch {why: .}) as $judged
    | if $judged.why != null then {errors: [{message: $judged.why}]}
      else .data.issues.nodes = $judged.kept end
  else . end
EOF
}
# What the stand-in for Linear answered its Nth call, once it judged the
# question's $filter (linear_reads_filters, stub_linear_holder), or nothing.
#   judged_answer <N>
judged_answer() { cat "$TMP/linear/judged-$1.json" 2>/dev/null || true; }
# The cards of what the stand-in answered its Nth call, once it judged the
# question's $filter, sorted, as one line of JSON: ["ABC-101","ABC-102"].
#   judged_cards <N>
judged_cards() { judged_answer "$1" | jq -c '[.data.issues.nodes[]?.identifier] | sort' 2>/dev/null || true; }

# The calls that asked Linear to archive a card, one line each.
archives_sent() { curl_calls | grep issueArchive || true; }

# Every call made to curl, one line each, and how many there were.
curl_calls() { cat "$TMP/curl-calls.log" 2>/dev/null; }
curl_count() { curl_calls | grep -c '' || true; }
