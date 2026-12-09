# Tests for making a card with `linear new`, in its team's Backlog, and
# related to each card given. No case reaches Linear: a stand-in curl answers
# from canned files (stub_linear, in helpers/linear.sh). Sourced by
# test/run.sh.

# What the Linear areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/linear.sh"

# --- making a card: linear new ----------------------------------------------

# A card the Brainstorm chat makes, its title and its description.
NEW_TITLE='Export orders as CSV'
NEW_BODY='Staff can download the orders they see as a CSV file.

They work on them in a spreadsheet.'

# A team's statuses, out of order as Linear may give them: two of the backlog
# kind, Icebox after Backlog in the team's order, and others.
NEW_STATES='[
  {"id":"s-todo","name":"Todo","type":"unstarted","position":2},
  {"id":"s-icebox","name":"Icebox","type":"backlog","position":1},
  {"id":"s-backlog","name":"Backlog","type":"backlog","position":0},
  {"id":"s-triage","name":"Triage","type":"triage","position":-1},
  {"id":"s-done","name":"Done","type":"completed","position":5}]'
# Linear's answer to the team question: team $1, with the id team-<key in
# lower case>, and its statuses, as a JSON list, NEW_STATES when $2 is left
# out.
new_team() {
  jq -cn --arg key "$1" --argjson states "${2:-$NEW_STATES}" '
    {data: {teams: {nodes: [{id: ("team-" + ($key | ascii_downcase)), key: $key, states: {nodes: $states}}]}}}'
}
# Linear's answer to making the card: ABC-$1, titled $2, in the status
# whose id is $3 and name $4 (Backlog when they are left out or empty), with
# the labels $5, a JSON list, or none when it is left out.
new_made() {
  jq -cn --arg n "$1" --arg title "$2" --arg sid "${3:-s-backlog}" --arg sname "${4:-Backlog}" --argjson labels "${5:-[]}" '
    {data: {issueCreate: {success: true, issue: {id: ("uuid-" + $n), identifier: ("ABC-" + $n), title: $title,
      url: ("https://linear.app/x/issue/ABC-" + $n + "/export-orders-as-csv"), state: {id: $sid, name: $sname},
      labels: {nodes: $labels}}}}}'
}
# Team ABC's quick label in the Flow group, as Linear lists it when asked
# for the label, and as a card that has it lists it among its labels.
NEW_QUICK='[{"id":"abc-quick","name":"quick","team":{"key":"ABC"}}]'
QUICK_ON='[{"id":"abc-quick","name":"quick","parent":{"name":"Flow"}}]'
# Linear's answer when linear new --flow quick asks for the quick label of
# the Flow group: the labels $1, a JSON list, NEW_QUICK when it is left out.
new_flow() { jq -cn --argjson labels "${1:-$NEW_QUICK}" '{data: {issueLabels: {nodes: $labels}}}'; }
# Every issueCreate sent, one line each: the card's input.
new_inputs() {
  local n=1 count
  count=$(curl_count)
  while [ "$n" -le "$count" ]; do
    sent_body "$n" | jq -c 'select(.query | contains("issueCreate")) | .variables.input'
    n=$((n + 1))
  done
}
# Fail unless the last run sent no issueCreate. $1 says which run it was.
made_nothing() { [ -z "$(new_inputs)" ] || fail "made a card ($1): $(new_inputs)"; }

# The card is made in the team's Backlog, the status of the backlog kind
# that comes first in the team's order: the team's id, that status's id, the
# title and the description, as given, with the blank lines at either end
# dropped. Its ID, title, status and link are printed.
case_linear_new_makes_a_card_in_the_teams_backlog() {
  listed_demo
  linear_answers "$(new_team ABC)" "$(new_made 130 "$NEW_TITLE")"
  out=$(printf '\n%s\n\n' "$NEW_BODY" | "$E" linear new demo "$NEW_TITLE" 2>"$TMP/err") ||
    fail "linear new exited non-zero: $(cat "$TMP/err")"
  [ "$(curl_count)" = 2 ] || fail "asked Linear $(curl_count) times, not twice: $(curl_calls)"
  [ "$(sent_body 1 | jq -c '.variables')" = '{"team":"ABC"}' ] || fail "did not ask for the team by its key: $(sent_body 1)"
  # Linear refuses the question as too complex unless it asks for one team.
  grep -q 'teams(first: 1,' <<<"$(sent_body 1 | jq -r .query)" ||
    fail "did not ask for one team, which Linear refuses as too complex: $(sent_body 1 | jq -r .query)"
  [ "$(new_inputs)" = "$(jq -cn --arg title "$NEW_TITLE" --arg body "$NEW_BODY" \
    '{teamId: "team-abc", stateId: "s-backlog", title: $title, description: $body}')" ] ||
    fail "did not make the card in the team's Backlog with its title and description: $(new_inputs)"
  [ "$out" = "Made ABC-130 in Backlog: $NEW_TITLE
https://linear.app/x/issue/ABC-130/export-orders-as-csv" ] || fail "did not say what it made: $out"
}

# With --json it prints one line a program can read, with the card's ID,
# title, status and link, and nothing else.
case_linear_new_json_is_one_line_a_program_can_read() {
  listed_demo
  linear_answers "$(new_team ABC)" "$(new_made 130 "$NEW_TITLE")"
  out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new demo --json "$NEW_TITLE" 2>"$TMP/err") ||
    fail "linear new --json exited non-zero: $(cat "$TMP/err")"
  [ "$out" = "{\"id\":\"ABC-130\",\"title\":\"$NEW_TITLE\",\"status\":\"Backlog\",\"url\":\"https://linear.app/x/issue/ABC-130/export-orders-as-csv\"}" ] ||
    fail "the JSON is: $out"
  [ ! -s "$TMP/err" ] || fail "said something on stderr: $(cat "$TMP/err")"
  # The title may come before --json, and one that starts with a dash after --.
  fresh_answers "$(new_team ABC)" "$(new_made 131 '-v is gone')"
  out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new demo --json -- '-v is gone') || fail "a title after -- was refused: $out"
  [ "$(jq -r .id <<< "$out")" = ABC-131 ] || fail "did not make the card titled after --: $out"
}

# Linear refuses a question that would cost more than 10,000 by its rule
# (question_cost), saying "Query too complex", however little it would have
# answered with, so each question linear new asks is within that. The team,
# asked for with no page size, counted as 50 teams, each with 250 statuses.
# The rule is checked first on a question whose cost is worked out here: 50
# teams, each with 3 statuses of two fields, cost 1 + 50 * (1 + 0.1 + (1 +
# 3 * (1 + 0.2))), which is 286. Each question is checked without --flow,
# then with --flow quick, which asks for the label and the card's labels too.
case_linear_new_keeps_each_question_within_linears_cap() {
  local rule='{ teams { nodes { id states(first: 3) { nodes { id name } } } } }' n=1 cost count flow=''
  cost=$(jq -cn --arg q "$rule" '{query: $q}' | question_cost 2>&1)
  [ "$cost" = 286 ] || fail "question_cost counts $cost for 50 teams of 3 statuses, not 286: $rule"
  listed_demo
  for flow in '' quick; do
    if [ -z "$flow" ]; then
      fresh_answers "$(new_team ABC)" "$(new_made 130 "$NEW_TITLE")"
      printf '%s\n' "$NEW_BODY" | "$E" linear new demo "$NEW_TITLE" >/dev/null 2>"$TMP/err" ||
        fail "linear new exited non-zero: $(cat "$TMP/err")"
    else
      fresh_answers "$(new_flow)" "$(new_team ABC)" "$(new_made 130 "$NEW_TITLE" '' '' "$QUICK_ON")"
      printf '%s\n' "$NEW_BODY" | "$E" linear new demo --flow quick "$NEW_TITLE" >/dev/null 2>"$TMP/err" ||
        fail "linear new --flow quick exited non-zero: $(cat "$TMP/err")"
    fi
    count=$(curl_count)
    [ "$count" -gt 0 ] || fail "asked Linear nothing${flow:+ with --flow $flow}"
    n=1
    while [ "$n" -le "$count" ]; do
      if ! cost=$(sent_body "$n" | question_cost 2>&1); then
        fail "could not count the cost of question $n${flow:+ with --flow $flow}: $cost"
      elif [ "$cost" -gt 10000 ]; then
        fail "question $n${flow:+ with --flow $flow} would cost $cost, over Linear's cap of 10,000: $(sent_body "$n" | jq -r .query)"
      fi
      n=$((n + 1))
    done
  done
}

# In a space with several teams, the card goes in the one --team names, in
# any case, and with none named it makes nothing and names the teams.
case_linear_new_wants_the_team_named_in_a_space_with_several() {
  listed_demo ABC XYZ
  out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new demo "$NEW_TITLE" 2>&1) && fail "made a card with no team named: $out"
  case $out in *'several Linear teams (ABC, XYZ)'*'--team'*) ;; *) fail "did not say to name one of the teams: $out" ;; esac
  [ "$(curl_count)" = 0 ] || fail "asked Linear with no team named: $(curl_calls)"
  linear_answers "$(new_team XYZ)" "$(new_made 7 "$NEW_TITLE")"
  out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new demo --team xyz "$NEW_TITLE" 2>&1) || fail "linear new --team xyz exited non-zero: $out"
  [ "$(sent_body 1 | jq -c '.variables')" = '{"team":"XYZ"}' ] || fail "did not ask for team XYZ: $(sent_body 1)"
  [ "$(new_inputs | jq -r .teamId)" = team-xyz ] || fail "did not make the card in team XYZ: $(new_inputs)"
}

# A team that is not one of the space's is refused, before Linear is asked.
case_linear_new_refuses_a_team_that_is_not_the_spaces() {
  listed_demo ABC XYZ
  out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new demo --team QQQ "$NEW_TITLE" 2>&1) && fail "made a card in another team: $out"
  case $out in *'QQQ is not one of the teams of space '"'demo'"' (ABC, XYZ)'*) ;; *) fail "did not say the team is not the space's: $out" ;; esac
  out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new demo --team 'A B' "$NEW_TITLE" 2>&1) && fail "took a team key with a space: $out"
  case $out in *'is not a Linear team key'*) ;; *) fail "did not say it is not a team key: $out" ;; esac
  [ "$(curl_count)" = 0 ] || fail "asked Linear: $(curl_calls)"
}

# A space with no team says how to set one, and asks Linear nothing. So does
# a team Linear does not have, or one with no status of the backlog kind,
# once Linear says so, and nothing is made.
case_linear_new_without_a_team_says_how_to_set_it() {
  listed_demo; rm "$P/demo/teams"
  out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new demo "$NEW_TITLE" 2>&1) && fail "made a card in a space with no team: $out"
  case $out in *"ocnus space team demo "*) ;; *) fail "did not say how to set the team: $out" ;; esac
  [ "$(curl_count)" = 0 ] || fail "asked Linear with no team: $(curl_calls)"
  "$E" space team demo ABC >/dev/null
  linear_answers '{"data":{"teams":{"nodes":[]}}}'
  out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new demo "$NEW_TITLE" 2>&1) && fail "made a card in a team Linear does not have: $out"
  case $out in *'Linear has no team with the key ABC'*) ;; *) fail "did not say Linear has no such team: $out" ;; esac
  made_nothing "no such team"
  fresh_answers "$(new_team ABC '[{"id":"s-todo","name":"Todo","type":"unstarted","position":0}]')"
  out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new demo "$NEW_TITLE" 2>&1) && fail "made a card in a team with no Backlog: $out"
  case $out in *'team ABC has no Backlog'*) ;; *) fail "did not say the team has no Backlog: $out" ;; esac
  made_nothing "no Backlog"
}

# Linear out of reach, at the first question or at the second, says so, and
# never prints the key. What Linear made is read back: a card it says is in
# another status, or with another title, or an answer with no card, is said,
# with what to look at.
case_linear_new_when_linear_is_out_of_reach_says_so() {
  listed_demo; echo 6 > "$TMP/linear/exit"
  out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new demo --json "$NEW_TITLE" 2>"$TMP/err") && fail "exited zero with Linear out of reach"
  [ -z "$out" ] || fail "printed on stdout: $out"
  case $(cat "$TMP/err") in *reach*) ;; *) fail "did not say Linear could not be reached: $(cat "$TMP/err")" ;; esac
  case $(cat "$TMP/err") in *"$KEY"*) fail "printed the key: $(cat "$TMP/err")" ;; esac
  rm "$TMP/linear/exit"
  fresh_answers "$(new_team ABC)"
  linear_gone_from 2
  out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new demo "$NEW_TITLE" 2>&1) && fail "exited zero with Linear gone before the card was made"
  case $out in *reach*) ;; *) fail "did not say Linear could not be reached: $out" ;; esac
  rm "$TMP/linear/exit-from"
  fresh_answers "$(new_team ABC)" "$(new_made 130 "$NEW_TITLE" s-todo Todo)"
  out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new demo "$NEW_TITLE" 2>&1) && fail "exited zero with the card in another status"
  case $out in *'Linear made ABC-130, but its answer shows it in Todo, not in Backlog'*) ;; *) fail "did not say the card is in another status: $out" ;; esac
  fresh_answers "$(new_team ABC)" "$(new_made 130 'Another title')"
  out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new demo "$NEW_TITLE" 2>&1) && fail "exited zero with the card under another title"
  case $out in *'Linear made ABC-130, but its answer shows it with another title'*) ;; *) fail "did not say the title is another: $out" ;; esac
  fresh_answers "$(new_team ABC)" '{"data":{"issueCreate":{"success":false,"issue":null}}}'
  out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new demo "$NEW_TITLE" 2>&1) && fail "exited zero with no card in the answer"
  case $out in *"did not show the card made"*"Backlog"*) ;; *) fail "did not say the answer shows no card: $out" ;; esac
  fresh_answers "$(new_team ABC)" "$NO_WRITE"
  linear_status_at 2 400
  out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new demo "$NEW_TITLE" 2>&1) && fail "exited zero when Linear refused the card"
  case $out in *'Linear answered with an error: Invalid scope: `write` required'*) ;; *) fail "did not say what Linear said: $out" ;; esac
}

# With no key saved it says how to save one, and asks Linear nothing.
case_linear_new_without_a_key_says_how_to_save_one() {
  listed_demo; rm "$(env_file)"
  out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new demo "$NEW_TITLE" 2>&1) && fail "exited zero with no key saved"
  case $out in *"ocnus linear key"*) ;; *) fail "did not say how to save a key: $out" ;; esac
  [ "$(curl_count)" = 0 ] || fail "asked Linear with no key: $(curl_calls)"
}

# A title, as one argument with something in it, and a description on
# stdin, with something in it, are wanted before Linear is asked, and so is
# a space that is there.
case_linear_new_wants_a_title_and_a_description() {
  listed_demo
  out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new demo 2>&1) && fail "made a card with no title: $out"
  case $out in *'the card has no title'*) ;; *) fail "did not say the card has no title: $out" ;; esac
  out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new demo '  ' 2>&1) && fail "made a card with a blank title: $out"
  case $out in *'the card has no title'*) ;; *) fail "did not say the card has no title: $out" ;; esac
  out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new demo Export orders 2>&1) && fail "took a title of two arguments: $out"
  case $out in *'as one argument'*) ;; *) fail "did not say to give the title as one argument: $out" ;; esac
  out=$(printf '\n  \n' | "$E" linear new demo "$NEW_TITLE" 2>&1) && fail "made a card with no description: $out"
  case $out in *'the card has no description'*) ;; *) fail "did not say the card has no description: $out" ;; esac
  out=$("$E" linear new demo "$NEW_TITLE" < /dev/null 2>&1) && fail "made a card with an empty stdin: $out"
  case $out in *'the card has no description'*) ;; *) fail "did not say the card has no description: $out" ;; esac
  out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new nope "$NEW_TITLE" 2>&1) && fail "made a card for a space that is not there: $out"
  case $out in *"no space called 'nope'"*) ;; *) fail "did not say there is no such space: $out" ;; esac
  out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new demo --nope "$NEW_TITLE" 2>&1) && fail "took an unknown option: $out"
  case $out in *'unknown option for linear new: --nope'*) ;; *) fail "did not say the option is unknown: $out" ;; esac
  out=$("$E" linear new 2>&1) && fail "linear new with nothing after it exited zero: $out"
  case $out in *'usage: ocnus linear new'*) ;; *) fail "did not give the usage: $out" ;; esac
  [ "$(curl_count)" = 0 ] || fail "asked Linear: $(curl_calls)"
}

# Linear's answer to recording the card made, ABC-$1, as related to the card
# $2, like ABC-1: a relation of the kind related, from the one to the other,
# each by the id block_read and new_made give it.
related_made() {
  jq -cn --arg from "uuid-$1" --arg to "uuid-$2" '
    {data: {issueRelationCreate: {success: true, issueRelation: {type: "related",
      issue: {id: $from}, relatedIssue: {id: $to}}}}}'
}

# With --related, the card given is read first, by its team and number.
# Then the card is made as it is without --related, then recorded as related
# to the card given: a relation of the kind related, from the new card to
# it, read back from Linear's answer. The card's ID, title, status and link
# are printed, then the relation, and --json gives the card it is related
# to after the rest. Each question is within Linear's cap (question_cost).
case_linear_new_relates_the_card_to_the_card_given() {
  local n=1 cost
  listed_demo
  linear_answers "$(block_read ABC-1)" "$(new_team ABC)" "$(new_made 130 "$NEW_TITLE")" "$(related_made 130 ABC-1)"
  out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new demo --related abc-1 "$NEW_TITLE" 2>"$TMP/err") ||
    fail "linear new --related exited non-zero: $(cat "$TMP/err")"
  [ "$(curl_count)" = 4 ] || fail "asked Linear $(curl_count) times, not 4: $(curl_calls)"
  [ "$(sent_body 1 | jq -c '.variables')" = '{"team":"ABC","number":1}' ] ||
    fail "did not read the card given first, by its team and number: $(sent_body 1)"
  [ "$(sent_body 2 | jq -c '.variables')" = '{"team":"ABC"}' ] || fail "did not ask for the team next: $(sent_body 2)"
  [ "$(new_inputs)" = "$(jq -cn --arg title "$NEW_TITLE" --arg body "$NEW_BODY" \
    '{teamId: "team-abc", stateId: "s-backlog", title: $title, description: $body}')" ] ||
    fail "did not make the card in the team's Backlog as it does without --related: $(new_inputs)"
  [ "$(sent_inputs issueRelationCreate)" = '{"issueId":"uuid-130","relatedIssueId":"uuid-ABC-1","type":"related"}' ] ||
    fail "did not record the card as related to ABC-1: $(sent_inputs issueRelationCreate)"
  [ "$out" = "Made ABC-130 in Backlog: $NEW_TITLE
https://linear.app/x/issue/ABC-130/export-orders-as-csv
ABC-130 is now related to ABC-1" ] || fail "did not say what it made and what it is related to: $out"
  while [ "$n" -le 4 ]; do
    if ! cost=$(sent_body "$n" | question_cost 2>&1); then
      fail "could not count the cost of question $n: $cost"
    elif [ "$cost" -gt 10000 ]; then
      fail "question $n would cost $cost, over Linear's cap of 10,000: $(sent_body "$n" | jq -r .query)"
    fi
    n=$((n + 1))
  done
  fresh_answers "$(block_read ABC-1)" "$(new_team ABC)" "$(new_made 130 "$NEW_TITLE")" "$(related_made 130 ABC-1)"
  out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new demo --json --related ABC-1 "$NEW_TITLE" 2>"$TMP/err") ||
    fail "linear new --json --related exited non-zero: $(cat "$TMP/err")"
  [ "$out" = "{\"id\":\"ABC-130\",\"title\":\"$NEW_TITLE\",\"status\":\"Backlog\",\"url\":\"https://linear.app/x/issue/ABC-130/export-orders-as-csv\",\"related\":\"ABC-1\"}" ] ||
    fail "the JSON is: $out"
  [ ! -s "$TMP/err" ] || fail "said something on stderr: $(cat "$TMP/err")"
}

# --related may be given more than once. Each card given is read first, in
# the order given, then the card is made, then recorded as related to each
# of them, in the same order, each relation read back. A line for each
# relation is printed after the link, and --json gives them as a list. A
# card given twice, in any case, is read and related once.
case_linear_new_relates_the_card_to_every_card_given() {
  listed_demo
  linear_answers "$(block_read ABC-1)" "$(block_read ABC-2)" "$(new_team ABC)" "$(new_made 130 "$NEW_TITLE")" \
    "$(related_made 130 ABC-1)" "$(related_made 130 ABC-2)"
  out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new demo --related ABC-1 --related abc-2 "$NEW_TITLE" 2>"$TMP/err") ||
    fail "linear new with --related twice exited non-zero: $(cat "$TMP/err")"
  [ "$(curl_count)" = 6 ] || fail "asked Linear $(curl_count) times, not 6: $(curl_calls)"
  [ "$(sent_body 1 | jq -c '.variables')" = '{"team":"ABC","number":1}' ] || fail "did not read ABC-1 first: $(sent_body 1)"
  [ "$(sent_body 2 | jq -c '.variables')" = '{"team":"ABC","number":2}' ] || fail "did not read ABC-2 next: $(sent_body 2)"
  [ "$(sent_body 3 | jq -c '.variables')" = '{"team":"ABC"}' ] || fail "did not ask for the team once both were read: $(sent_body 3)"
  [ "$(new_inputs | wc -l | tr -d ' ')" = 1 ] || fail "did not make one card: $(new_inputs)"
  [ "$(sent_inputs issueRelationCreate)" = '{"issueId":"uuid-130","relatedIssueId":"uuid-ABC-1","type":"related"}
{"issueId":"uuid-130","relatedIssueId":"uuid-ABC-2","type":"related"}' ] ||
    fail "did not record the card as related to ABC-1, then ABC-2: $(sent_inputs issueRelationCreate)"
  [ "$out" = "Made ABC-130 in Backlog: $NEW_TITLE
https://linear.app/x/issue/ABC-130/export-orders-as-csv
ABC-130 is now related to ABC-1
ABC-130 is now related to ABC-2" ] || fail "did not say what it made and each card it is related to: $out"
  fresh_answers "$(block_read ABC-1)" "$(block_read ABC-2)" "$(new_team ABC)" "$(new_made 130 "$NEW_TITLE")" \
    "$(related_made 130 ABC-1)" "$(related_made 130 ABC-2)"
  out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new demo --json --related ABC-1 --related ABC-2 --related abc-1 "$NEW_TITLE" 2>"$TMP/err") ||
    fail "linear new --json with --related three times exited non-zero: $(cat "$TMP/err")"
  [ "$(curl_count)" = 6 ] || fail "did not read and relate ABC-1, given twice, once: $(curl_calls)"
  [ "$(sent_inputs issueRelationCreate | jq -r .relatedIssueId | tr '\n' ' ')" = 'uuid-ABC-1 uuid-ABC-2 ' ] ||
    fail "did not relate the card once to each card given: $(sent_inputs issueRelationCreate)"
  [ "$out" = "{\"id\":\"ABC-130\",\"title\":\"$NEW_TITLE\",\"status\":\"Backlog\",\"url\":\"https://linear.app/x/issue/ABC-130/export-orders-as-csv\",\"related\":[\"ABC-1\",\"ABC-2\"]}" ] ||
    fail "the JSON is: $out"
  [ ! -s "$TMP/err" ] || fail "said something on stderr: $(cat "$TMP/err")"
}

# A card given with --related that Linear does not have stops the command
# after that one question, so nothing is made. One that is not a card ID, or
# none after --related, is refused before Linear is asked.
case_linear_new_refuses_a_related_card_it_cannot_find() {
  listed_demo
  linear_answers "$NO_CARD"
  out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new demo --related ABC-999 "$NEW_TITLE" 2>&1) &&
    fail "made a card related to one Linear does not have: $out"
  case $out in
    *'Linear has no card ABC-999'*'Nothing was made'*) ;;
    *) fail "did not say Linear has no such card, and that nothing was made: $out" ;;
  esac
  [ "$(curl_count)" = 1 ] || fail "asked Linear $(curl_count) times, not once: $(curl_calls)"
  made_nothing "a related card Linear does not have"
  fresh_answers
  out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new demo --related ABC "$NEW_TITLE" 2>&1) && fail "took the related card 'ABC': $out"
  case $out in *"'ABC' is not a card ID"*'Nothing was made'*) ;; *) fail "did not say 'ABC' is not a card ID: $out" ;; esac
  out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new demo "$NEW_TITLE" --related 2>&1) && fail "took --related with no card after it: $out"
  case $out in *'usage: ocnus linear new'*'--related <card>'*) ;; *) fail "did not give the usage: $out" ;; esac
  [ "$(curl_count)" = 0 ] || fail "asked Linear before refusing: $(curl_calls)"
}

# With --related given more than once, a card Linear does not have stops the
# command once it is read, though the one before it was found, so nothing is
# made and nothing is related. One that is not a card ID is refused before
# Linear is asked, wherever it comes.
case_linear_new_makes_nothing_when_one_related_card_is_not_found() {
  listed_demo
  linear_answers "$(block_read ABC-1)" "$NO_CARD"
  out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new demo --related ABC-1 --related ABC-999 "$NEW_TITLE" 2>&1) &&
    fail "made a card related to one Linear does not have: $out"
  case $out in
    *'Linear has no card ABC-999'*'Nothing was made'*) ;;
    *) fail "did not say Linear has no ABC-999, and that nothing was made: $out" ;;
  esac
  [ "$(curl_count)" = 2 ] || fail "asked Linear $(curl_count) times, not twice: $(curl_calls)"
  made_nothing "a second related card Linear does not have"
  [ -z "$(sent_inputs issueRelationCreate)" ] || fail "recorded a relation: $(sent_inputs issueRelationCreate)"
  fresh_answers
  out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new demo --related ABC-1 --related ABC "$NEW_TITLE" 2>&1) &&
    fail "took the related card 'ABC': $out"
  case $out in *"'ABC' is not a card ID"*'Nothing was made'*) ;; *) fail "did not say 'ABC' is not a card ID: $out" ;; esac
  [ "$(curl_count)" = 0 ] || fail "asked Linear before refusing: $(curl_calls)"
}

# Once the card is made, a relation Linear's answer does not show, as one of
# another kind, from another card or none at all, or Linear gone before it,
# leaves the card made but not related. The command says so, with the
# card's ID and link and that running it again would make the card twice,
# prints nothing on stdout and exits non-zero. So it does when Linear made
# the card otherwise than asked, which it relates to nothing.
case_linear_new_says_when_the_card_is_made_but_not_related() {
  local answer
  listed_demo
  for answer in "$(block_made 130 ABC-1)" "$(related_made 131 ABC-1)" \
      '{"data":{"issueRelationCreate":{"success":true,"issueRelation":null}}}'; do
    fresh_answers "$(block_read ABC-1)" "$(new_team ABC)" "$(new_made 130 "$NEW_TITLE")" "$answer"
    out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new demo --json --related ABC-1 "$NEW_TITLE" 2>"$TMP/err") &&
      fail "exited zero when Linear's answer was: $answer"
    [ -z "$out" ] || fail "printed on stdout with the card not related: $out"
    case $(cat "$TMP/err") in
      *'Made ABC-130 in Backlog'*'not'*'related to ABC-1'*'https://linear.app/x/issue/ABC-130/export-orders-as-csv'*'twice'*) ;;
      *) fail "did not say the card was made but not related, with its link: $(cat "$TMP/err")" ;;
    esac
  done
  fresh_answers "$(block_read ABC-1)" "$(new_team ABC)" "$(new_made 130 "$NEW_TITLE")"
  linear_gone_from 4
  out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new demo --related ABC-1 "$NEW_TITLE" 2>&1) &&
    fail "exited zero with Linear gone before the relation"
  case $out in
    *'Made ABC-130 in Backlog, but could not record it as related to ABC-1: could not reach Linear'*'twice'*) ;;
    *) fail "did not say the card was made, and why it is not related: $out" ;;
  esac
  rm "$TMP/linear/exit-from"
  fresh_answers "$(block_read ABC-1)" "$(new_team ABC)" "$(new_made 130 "$NEW_TITLE" s-todo Todo)"
  out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new demo --related ABC-1 "$NEW_TITLE" 2>&1) &&
    fail "exited zero with the card in another status"
  case $out in
    *'Linear made ABC-130, but its answer shows it in Todo'*'not related to ABC-1'*'twice'*) ;;
    *) fail "did not say the card is in another status, and not related: $out" ;;
  esac
  [ -z "$(sent_inputs issueRelationCreate)" ] || fail "related a card Linear made otherwise than asked: $(sent_inputs issueRelationCreate)"
}

# With --related given more than once, a relation that is not recorded once
# another is leaves the card made and related to some of the cards alone.
# The command says the card is made, with its link, which relations are
# recorded and which are not, and that running it again would make the card
# twice. It prints nothing on stdout, exits non-zero, and records none of
# the relations after the one that failed. A card Linear made otherwise
# than asked is related to none of them, which it says.
case_linear_new_says_which_relations_are_recorded_when_one_fails() {
  local answer
  listed_demo
  for answer in "$(block_made 130 ABC-2)" '{"data":{"issueRelationCreate":{"success":true,"issueRelation":null}}}'; do
    fresh_answers "$(block_read ABC-1)" "$(block_read ABC-2)" "$(new_team ABC)" "$(new_made 130 "$NEW_TITLE")" \
      "$(related_made 130 ABC-1)" "$answer"
    out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new demo --json --related ABC-1 --related ABC-2 "$NEW_TITLE" 2>"$TMP/err") &&
      fail "exited zero when Linear's answer for ABC-2 was: $answer"
    [ -z "$out" ] || fail "printed on stdout with the card not related to ABC-2: $out"
    case $(cat "$TMP/err") in
      *'Made ABC-130 in Backlog, but Linear did not record it as related to ABC-2'*'It is related to ABC-1, but not to ABC-2.'*'https://linear.app/x/issue/ABC-130/export-orders-as-csv: relate it to ABC-2 there'*'twice'*) ;;
      *) fail "did not say the card is made, related to ABC-1 and not to ABC-2, with its link: $(cat "$TMP/err")" ;;
    esac
  done
  fresh_answers "$(block_read ABC-1)" "$(block_read ABC-2)" "$(block_read ABC-3)" "$(new_team ABC)" \
    "$(new_made 130 "$NEW_TITLE")" "$(related_made 130 ABC-1)"
  linear_gone_from 7
  out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new demo --related ABC-1 --related ABC-2 --related ABC-3 "$NEW_TITLE" 2>"$TMP/err") &&
    fail "exited zero with Linear gone before the second relation"
  [ -z "$out" ] || fail "printed on stdout with the card not related to ABC-2 or ABC-3: $out"
  case $(cat "$TMP/err") in
    *'Made ABC-130 in Backlog, but could not record it as related to ABC-2: could not reach Linear'*'It is related to ABC-1, but not to ABC-2 or ABC-3.'*'relate it to ABC-2 and ABC-3 there rather than run this again, which would make the card twice'*) ;;
    *) fail "did not say the card is made, related to ABC-1 and not to ABC-2 or ABC-3: $(cat "$TMP/err")" ;;
  esac
  [ "$(curl_count)" = 7 ] || fail "asked Linear $(curl_count) times, not 7, going on after the relation that failed: $(curl_calls)"
  rm "$TMP/linear/exit-from"
  fresh_answers "$(block_read ABC-1)" "$(block_read ABC-2)" "$(new_team ABC)" "$(new_made 130 "$NEW_TITLE" s-todo Todo)"
  out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new demo --related ABC-1 --related ABC-2 "$NEW_TITLE" 2>&1) &&
    fail "exited zero with the card in another status"
  case $out in
    *'Linear made ABC-130, but its answer shows it in Todo'*'not related to ABC-1 or ABC-2: relate it to each of them in Linear'*'twice'*) ;;
    *) fail "did not say the card is in another status, and related to neither card: $out" ;;
  esac
  [ -z "$(sent_inputs issueRelationCreate)" ] || fail "related a card Linear made otherwise than asked: $(sent_inputs issueRelationCreate)"
}

# --- the quick label: linear new --flow quick -------------------------------

# With --flow quick, the quick label of the Flow group is asked for before
# anything is made, once the cards given with --related are read: by its
# name and its group, the team's or the workspace's, with the filter linear
# type finds a type with. The card is made with it, in labelIds, and the
# label is read back from Linear's answer. A line after the link says the
# card has it, and --json gives "flow":"quick", before "related". The value
# may be in any case. The team's label is taken before the workspace's,
# another team's never, and the workspace's when the team has none.
case_linear_new_flow_quick_puts_the_quick_label_on() {
  local query
  listed_demo
  linear_answers "$(new_flow)" "$(new_team ABC)" "$(new_made 130 "$NEW_TITLE" '' '' "$QUICK_ON")"
  out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new demo --flow quick "$NEW_TITLE" 2>"$TMP/err") ||
    fail "linear new --flow quick exited non-zero: $(cat "$TMP/err")"
  [ "$(curl_count)" = 3 ] || fail "asked Linear $(curl_count) times, not 3: $(curl_calls)"
  [ "$(sent_body 1 | jq -c '.variables')" = '{"team":"ABC","label":"quick","group":"Flow"}' ] ||
    fail "did not ask for the quick label of the Flow group first: $(sent_body 1)"
  query=$(sent_body 1 | jq -r .query | tr -s ' \n' '  ')
  case $query in
    *'issueLabels(first: 50, filter: {name: {eq: $label}, parent: {name: {eq: $group}}, or: [{team: {key: {eq: $team}}}, {team: {null: true}}]})'*) ;;
    *) fail "did not ask for the label in the group, the team's or the workspace's alone: $query" ;;
  esac
  [ "$(sent_body 2 | jq -c '.variables')" = '{"team":"ABC"}' ] || fail "did not ask for the team next: $(sent_body 2)"
  [ "$(new_inputs)" = "$(jq -cn --arg title "$NEW_TITLE" --arg body "$NEW_BODY" \
    '{teamId: "team-abc", stateId: "s-backlog", title: $title, description: $body, labelIds: ["abc-quick"]}')" ] ||
    fail "did not make the card with the quick label: $(new_inputs)"
  [ "$out" = "Made ABC-130 in Backlog: $NEW_TITLE
https://linear.app/x/issue/ABC-130/export-orders-as-csv
ABC-130 has the quick label of the Flow group" ] || fail "did not say what it made and that it has the label: $out"
  fresh_answers "$(block_read ABC-1)" "$(new_flow)" "$(new_team ABC)" "$(new_made 130 "$NEW_TITLE" '' '' "$QUICK_ON")" \
    "$(related_made 130 ABC-1)"
  out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new demo --json --flow Quick --related ABC-1 "$NEW_TITLE" 2>"$TMP/err") ||
    fail "linear new --json --flow Quick --related exited non-zero: $(cat "$TMP/err")"
  [ "$(sent_body 1 | jq -c '.variables')" = '{"team":"ABC","number":1}' ] || fail "did not read the related card first: $(sent_body 1)"
  [ "$(sent_body 2 | jq -c '.variables')" = '{"team":"ABC","label":"quick","group":"Flow"}' ] ||
    fail "did not ask for the label once the related card was read: $(sent_body 2)"
  [ "$out" = "{\"id\":\"ABC-130\",\"title\":\"$NEW_TITLE\",\"status\":\"Backlog\",\"url\":\"https://linear.app/x/issue/ABC-130/export-orders-as-csv\",\"flow\":\"quick\",\"related\":\"ABC-1\"}" ] ||
    fail "the JSON is: $out"
  [ ! -s "$TMP/err" ] || fail "said something on stderr: $(cat "$TMP/err")"
  fresh_answers "$(new_flow '[{"id":"xyz-quick","name":"quick","team":{"key":"XYZ"}},{"id":"ws-quick","name":"quick","team":null},{"id":"abc-quick","name":"quick","team":{"key":"ABC"}}]')" \
    "$(new_team ABC)" "$(new_made 130 "$NEW_TITLE" '' '' "$QUICK_ON")"
  out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new demo --flow quick "$NEW_TITLE" 2>&1) ||
    fail "linear new --flow quick exited non-zero with the team's and the workspace's label: $out"
  [ "$(new_inputs | jq -c .labelIds)" = '["abc-quick"]' ] || fail "did not take the team's label first: $(new_inputs)"
  fresh_answers "$(new_flow '[{"id":"xyz-quick","name":"quick","team":{"key":"XYZ"}},{"id":"ws-quick","name":"quick","team":null}]')" \
    "$(new_team ABC)" "$(new_made 130 "$NEW_TITLE" '' '' '[{"id":"ws-quick","name":"quick","parent":{"name":"Flow"}}]')"
  out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new demo --flow quick "$NEW_TITLE" 2>&1) ||
    fail "linear new --flow quick exited non-zero with the workspace's label alone: $out"
  [ "$(new_inputs | jq -c .labelIds)" = '["ws-quick"]' ] || fail "did not take the workspace's label: $(new_inputs)"
}

# With no quick label in a Flow group, neither the team's nor the
# workspace's, as when only another team has one, --flow quick makes
# nothing: it stops once Linear says so, before it asks for the team, and
# says how to make the group and its label in Linear. An answer it cannot
# read makes nothing either.
case_linear_new_flow_quick_without_a_flow_group_makes_nothing() {
  local labels
  listed_demo
  for labels in '[]' '[{"id":"xyz-quick","name":"quick","team":{"key":"XYZ"}}]'; do
    fresh_answers "$(new_flow "$labels")"
    out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new demo --flow quick "$NEW_TITLE" 2>&1) &&
      fail "made a card with no quick label to put on it, when Linear listed: $labels"
    case $out in
      *'neither team ABC nor the workspace has a quick label in a label group called Flow, so the card was not made'*'make a label group called Flow with a label called quick in it'*) ;;
      *) fail "did not say how to make the Flow group, when Linear listed $labels: $out" ;;
    esac
    [ "$(curl_count)" = 1 ] || fail "went on to ask Linear $(curl_count) times with no label: $(curl_calls)"
    made_nothing "no Flow group, when Linear listed $labels"
  done
  fresh_answers '{"data":{"issueLabels":null}}'
  out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new demo --flow quick "$NEW_TITLE" 2>&1) &&
    fail "made a card when Linear's answer for the label could not be read: $out"
  case $out in *"Linear's answer was not one ocnus can read"*'Nothing was made'*) ;; *) fail "did not say the answer could not be read: $out" ;; esac
  made_nothing "an answer for the label it cannot read"
}

# --flow takes quick or research alone, and anything else is refused before
# Linear is asked: a value it does not know, and none at all.
case_linear_new_refuses_a_flow_it_does_not_know() {
  listed_demo
  out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new demo --flow slow "$NEW_TITLE" 2>&1) && fail "took --flow slow: $out"
  case $out in
    *"'slow' is not a label of the Flow group"*'--flow takes quick or research'*'Nothing was made'*) ;;
    *) fail "did not say --flow takes quick or research: $out" ;;
  esac
  out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new demo "$NEW_TITLE" --flow 2>&1) && fail "took --flow with nothing after it: $out"
  case $out in *'usage: ocnus linear new'*'[--flow quick|research]'*) ;; *) fail "did not give the usage: $out" ;; esac
  [ "$(curl_count)" = 0 ] || fail "asked Linear before refusing: $(curl_calls)"
}

# With --flow research, in any case, the research label of the Flow group is
# asked for before anything is made, as --flow quick asks for the quick
# label, and the card is made with it, so that a plain task new starts it at
# the research step. A line after the link says the card has it, and --json
# gives "flow":"research". With no research label in a Flow group, it makes
# nothing, and says how to make the label.
case_linear_new_flow_research_puts_the_research_label_on() {
  listed_demo
  local on='[{"id":"abc-research","name":"research","parent":{"name":"Flow"}}]'
  linear_answers "$(new_flow '[{"id":"abc-research","name":"research","team":{"key":"ABC"}}]')" "$(new_team ABC)" \
    "$(new_made 130 "$NEW_TITLE" '' '' "$on")"
  out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new demo --flow Research "$NEW_TITLE" 2>"$TMP/err") ||
    fail "linear new --flow Research exited non-zero: $(cat "$TMP/err")"
  [ "$(sent_body 1 | jq -c '.variables')" = '{"team":"ABC","label":"research","group":"Flow"}' ] ||
    fail "did not ask for the research label of the Flow group first: $(sent_body 1)"
  [ "$(new_inputs | jq -c .labelIds)" = '["abc-research"]' ] || fail "did not make the card with the research label: $(new_inputs)"
  [ "$out" = "Made ABC-130 in Backlog: $NEW_TITLE
https://linear.app/x/issue/ABC-130/export-orders-as-csv
ABC-130 has the research label of the Flow group" ] || fail "did not say what it made and that it has the label: $out"
  fresh_answers "$(new_flow '[{"id":"abc-research","name":"research","team":{"key":"ABC"}}]')" "$(new_team ABC)" \
    "$(new_made 130 "$NEW_TITLE" '' '' "$on")"
  out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new demo --json --flow research "$NEW_TITLE" 2>"$TMP/err") ||
    fail "linear new --json --flow research exited non-zero: $(cat "$TMP/err")"
  [ "$(jq -r .flow <<< "$out" 2>&1)" = research ] || fail "the JSON does not give the flow: $out"
  fresh_answers "$(new_flow '[]')"
  out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new demo --flow research "$NEW_TITLE" 2>&1) &&
    fail "made a card with no research label to put on it: $out"
  case $out in
    *'neither team ABC nor the workspace has a research label in a label group called Flow, so the card was not made'*'make a label group called Flow with a label called research in it'*) ;;
    *) fail "did not say how to make the research label: $out" ;;
  esac
  made_nothing "no research label"
}

# Once the card is made, an answer that shows it without the quick label of
# the Flow group, with no labels, another label of the group, or a label
# called quick that is not the one asked for, says so, with the card's ID
# and link and that running it again would make it twice, prints nothing on
# stdout and exits non-zero. A card made so is related to nothing, which it
# says.
case_linear_new_says_when_the_card_is_made_without_the_quick_label() {
  local labels
  listed_demo
  for labels in '[]' '[{"id":"abc-slow","name":"slow","parent":{"name":"Flow"}}]' \
      '[{"id":"other-quick","name":"quick","parent":{"name":"Other"}}]'; do
    fresh_answers "$(new_flow)" "$(new_team ABC)" "$(new_made 130 "$NEW_TITLE" '' '' "$labels")"
    out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new demo --json --flow quick "$NEW_TITLE" 2>"$TMP/err") &&
      fail "exited zero when the card was made with the labels: $labels"
    [ -z "$out" ] || fail "printed on stdout with the card made without the label: $out"
    case $(cat "$TMP/err") in
      *'Linear made ABC-130, but its answer shows it without the quick label of the Flow group'*'https://linear.app/x/issue/ABC-130/export-orders-as-csv'*'twice'*) ;;
      *) fail "did not say the card was made without the label, with its link, when it had $labels: $(cat "$TMP/err")" ;;
    esac
  done
  fresh_answers "$(block_read ABC-1)" "$(new_flow)" "$(new_team ABC)" "$(new_made 130 "$NEW_TITLE")"
  out=$(printf '%s\n' "$NEW_BODY" | "$E" linear new demo --flow quick --related ABC-1 "$NEW_TITLE" 2>&1) &&
    fail "exited zero with the card made without the label: $out"
  case $out in
    *'without the quick label of the Flow group'*'twice'*'not related to ABC-1'*) ;;
    *) fail "did not say the card was made without the label, and not related: $out" ;;
  esac
  [ -z "$(sent_inputs issueRelationCreate)" ] || fail "related a card made without the label: $(sent_inputs issueRelationCreate)"
}
