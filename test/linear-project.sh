# Tests for grouping a research card and its follow-up cards in one Linear
# project with `linear project`, which makes the project when the research
# card has none, or uses the one it has. No case reaches Linear: a stand-in
# curl answers from canned files (stub_linear, in helpers/linear.sh).
# Sourced by test/run.sh.

# What the Linear areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/linear.sh"

# The research card's title, and the name of the project made for it.
RESEARCH_TITLE='Research: how the orders export copes with a year of orders'
PROJECT_NAME='How the orders export copes with a year of orders'
# What the project's description says, which marks it as ocnus's.
PROJECT_MARK='Follow-up cards of research card ABC-1, grouped by ocnus.'

# Linear's answer when asked for the card $1, titled $2, in team ABC: its id,
# uuid-<card>, and its project, none when $3 is left out, or the project
# whose id is $3 and name $4.
project_card() {
  jq -cn --arg card "$1" --arg title "${2:-A follow-up}" --arg project "${3:-}" --arg name "${4:-}" '
    {data: {issues: {nodes: [{id: ("uuid-" + $card), identifier: $card, title: $title,
      team: {id: "team-abc", key: "ABC"},
      project: (if $project == "" then null
        else {id: $project, name: $name, url: ("https://linear.app/x/project/" + $project)} end)}]}}}'
}
# Linear's answer to making the project: the id project-1, named $1, with
# the description $2, PROJECT_MARK when it is left out.
project_made() {
  jq -cn --arg name "$1" --arg mark "${2:-$PROJECT_MARK}" '
    {data: {projectCreate: {success: true, project: {id: "project-1", name: $name,
      url: "https://linear.app/x/project/project-1", description: $mark}}}}'
}
# Linear's answer to putting the card $1 in the project whose id is $2,
# project-1 when it is left out.
put_in() {
  jq -cn --arg card "$1" --arg project "${2:-project-1}" '
    {data: {issueUpdate: {success: true, issue: {identifier: $card, project: {id: $project}}}}}'
}
# Every projectCreate sent, one line each: its input.
project_inputs() {
  local n=1 count
  count=$(curl_count)
  while [ "$n" -le "$count" ]; do
    sent_body "$n" | jq -c 'select(.query | contains("projectCreate")) | .variables.input'
    n=$((n + 1))
  done
}
# Every card put in a project, one line each: the card's id, a space, then
# the project's id.
cards_put() {
  local n=1 count
  count=$(curl_count)
  while [ "$n" -le "$count" ]; do
    sent_body "$n" | jq -r 'select(.query | contains("issueUpdate")) | .variables | "\(.id) \(.project)"'
    n=$((n + 1))
  done
}
# A key saved, and Linear answering with what is given, one answer for each
# call.
project_linear() { saved_key; stub_linear; linear_answers "$@"; }

# With no project on the research card, it reads the research card and each
# card given, by team and number, then makes the project in the research
# card's team, named after its title without "Research: ", with the
# description that marks it as ocnus's. Then it puts the research card in
# it, then each card given, in the order given, each once, and the research
# card once though it is given again. It prints the project's name and link,
# then a line for each card.
case_linear_project_makes_the_project_and_puts_each_card_in_it() {
  local out
  project_linear "$(project_card ABC-1 "$RESEARCH_TITLE")" "$(project_card ABC-130)" "$(project_card ABC-131)" \
    "$(project_card ABC-132)" "$(project_made "$PROJECT_NAME")" "$(put_in ABC-1)" "$(put_in ABC-130)" \
    "$(put_in ABC-131)" "$(put_in ABC-132)"
  out=$("$E" linear project abc-1 ABC-130 abc-131 ABC-130 ABC-132 ABC-1 2>"$TMP/err") ||
    fail "linear project exited non-zero: $(cat "$TMP/err")"
  [ "$(curl_count)" = 9 ] || fail "asked Linear $(curl_count) times, not 9: $(curl_calls)"
  [ "$(sent_body 1 | jq -c '.variables')" = '{"team":"ABC","number":1}' ] ||
    fail "did not ask for the research card by its team and number: $(sent_body 1)"
  [ "$(sent_body 4 | jq -c '.variables')" = '{"team":"ABC","number":132}' ] ||
    fail "did not ask for the last card given before it made anything: $(sent_body 4)"
  [ "$(project_inputs)" = "$(jq -cn --arg name "$PROJECT_NAME" --arg mark "$PROJECT_MARK" \
    '{name: $name, teamIds: ["team-abc"], description: $mark}')" ] ||
    fail "did not make the project in the research card's team, with its name and the mark: $(project_inputs)"
  [ "$(cards_put)" = 'uuid-ABC-1 project-1
uuid-ABC-130 project-1
uuid-ABC-131 project-1
uuid-ABC-132 project-1' ] || fail "did not put the research card, then each card given once, in the project: $(cards_put)"
  [ "$out" = "Made the project $PROJECT_NAME in team ABC
https://linear.app/x/project/project-1
ABC-1 is now in the project
ABC-130 is now in the project
ABC-131 is now in the project
ABC-132 is now in the project" ] || fail "did not say what it made and each card it put in it: $out"
  [ ! -s "$TMP/err" ] || fail "said something on stderr: $(cat "$TMP/err")"
}

# The project is named after the research card's title, without "Research:"
# in any case and the spaces after it, and with its first letter in
# capitals. A title that does not start with it is the name as it is, but
# for that letter.
case_linear_project_names_the_project_after_the_title() {
  local title name
  project_linear
  while IFS='|' read -r title name; do
    fresh_answers "$(project_card ABC-1 "$title")" "$(project_made "$name")" "$(put_in ABC-1)"
    "$E" linear project ABC-1 >/dev/null 2>"$TMP/err" || fail "linear project exited non-zero for '$title': $(cat "$TMP/err")"
    [ "$(project_inputs | jq -r .name)" = "$name" ] ||
      fail "named the project of '$title' '$(project_inputs | jq -r .name)', not '$name'"
  done <<'EOF'
Research: why the export is slow|Why the export is slow
research:why the export is slow|Why the export is slow
RESEARCH:   Which queue to use|Which queue to use
why the export is slow|Why the export is slow
EOF
}

# Linear refuses a question that would cost more than 10,000 by its rule
# (question_cost), so each question linear project asks is within that.
case_linear_project_keeps_each_question_within_linears_cap() {
  local n=1 cost count
  project_linear "$(project_card ABC-1 "$RESEARCH_TITLE")" "$(project_card ABC-130)" \
    "$(project_made "$PROJECT_NAME")" "$(put_in ABC-1)" "$(put_in ABC-130)"
  "$E" linear project ABC-1 ABC-130 >/dev/null 2>"$TMP/err" || fail "linear project exited non-zero: $(cat "$TMP/err")"
  count=$(curl_count)
  [ "$count" = 5 ] || fail "asked Linear $count times, not 5: $(curl_calls)"
  while [ "$n" -le "$count" ]; do
    if ! cost=$(sent_body "$n" | question_cost 2>&1); then
      fail "could not count the cost of question $n: $cost"
    elif [ "$cost" -gt 10000 ]; then
      fail "question $n would cost $cost, over Linear's cap of 10,000: $(sent_body "$n" | jq -r .query)"
    fi
    n=$((n + 1))
  done
}

# A research card in a project already, as when the research step runs again
# on it, keeps it: no project is made, and each card given goes into that
# one. A card in it already is left as it is.
case_linear_project_uses_the_project_the_card_has() {
  local out
  project_linear "$(project_card ABC-1 "$RESEARCH_TITLE" project-9 'Orders export')" "$(project_card ABC-140)" \
    "$(project_card ABC-130 'A follow-up' project-9 'Orders export')" "$(put_in ABC-140 project-9)"
  out=$("$E" linear project ABC-1 ABC-140 ABC-130 2>"$TMP/err") || fail "linear project exited non-zero: $(cat "$TMP/err")"
  [ -z "$(project_inputs)" ] || fail "made a second project: $(project_inputs)"
  [ "$(cards_put)" = 'uuid-ABC-140 project-9' ] || fail "did not put the new card alone in the card's project: $(cards_put)"
  [ "$out" = "ABC-1 is in the project Orders export already
https://linear.app/x/project/project-9
ABC-140 is now in the project
ABC-130 is in the project already" ] || fail "did not say which project it used and what it put in it: $out"
}

# Every card is read before anything is made, so a card Linear does not have,
# or a card given that is in another project, makes nothing and puts no card
# anywhere. What is not a card ID is refused before Linear is asked.
case_linear_project_reads_every_card_before_it_makes_anything() {
  local out
  project_linear "$(project_card ABC-1 "$RESEARCH_TITLE")" "$NO_CARD"
  out=$("$E" linear project ABC-1 ABC-999 2>&1) && fail "exited zero with a card Linear does not have: $out"
  case $out in *'Linear has no card ABC-999'*'Nothing was made.'*) ;; *) fail "did not say Linear has no such card: $out" ;; esac
  [ -z "$(project_inputs)$(cards_put)" ] || fail "made something with a card Linear does not have: $(curl_calls)"
  fresh_answers "$(project_card ABC-1 "$RESEARCH_TITLE")" "$(project_card ABC-130 'A follow-up' project-7 'Billing')"
  out=$("$E" linear project ABC-1 ABC-130 2>&1) && fail "exited zero with a card in another project: $out"
  case $out in *'ABC-130 is in another project, Billing'*'Nothing was made.'*) ;; *) fail "did not say the card is in another project: $out" ;; esac
  [ -z "$(project_inputs)$(cards_put)" ] || fail "made something with a card in another project: $(curl_calls)"
  fresh_answers "$(project_card ABC-1 "$RESEARCH_TITLE" project-9 'Orders export')" \
    "$(project_card ABC-130 'A follow-up' project-7 'Billing')"
  out=$("$E" linear project ABC-1 ABC-130 2>&1) && fail "exited zero with a card in a project the research card is not in: $out"
  case $out in *'ABC-130 is in another project, Billing'*) ;; *) fail "did not say the card is in another project: $out" ;; esac
  [ -z "$(cards_put)" ] || fail "put a card in a project with a card in another: $(cards_put)"
  fresh_answers
  out=$("$E" linear project ABC-1 ABC 2>&1) && fail "took the card 'ABC': $out"
  case $out in *"'ABC' is not a card ID"*) ;; *) fail "did not say it is not a card ID: $out" ;; esac
  out=$("$E" linear project 2>&1) && fail "exited zero with no card: $out"
  case $out in *'usage: ocnus linear project <research card> [<card>...]'*) ;; *) fail "did not give the usage: $out" ;; esac
  [ "$(curl_count)" = 0 ] || fail "asked Linear about what is not a card: $(curl_calls)"
}

# A project Linear refuses to make stops the command with Linear's reason,
# and puts no card anywhere, as does an answer that does not show the
# project made, which says to look for it before running this again. A
# project made otherwise than asked has no card put in it either.
case_linear_project_puts_no_card_anywhere_when_the_project_is_not_made() {
  local out
  project_linear "$(project_card ABC-1 "$RESEARCH_TITLE")" "$(project_card ABC-130)" "$NO_WRITE"
  linear_status_at 3 400
  out=$("$E" linear project ABC-1 ABC-130 2>"$TMP/err") && fail "exited zero when Linear refused the project"
  [ -z "$out" ] || fail "printed on stdout with no project made: $out"
  case $(cat "$TMP/err") in
    *"could not make the project $PROJECT_NAME: Linear answered with an error: Invalid scope: \`write\` required. No card was put in a project."*) ;;
    *) fail "did not say Linear refused the project, with its reason: $(cat "$TMP/err")" ;;
  esac
  case $(cat "$TMP/err") in *'twice'*) fail "said a refused project may be made twice: $(cat "$TMP/err")" ;; esac
  [ -z "$(cards_put)" ] || fail "put a card in a project with none made: $(cards_put)"
  rm -f "$TMP/linear/3.status"
  fresh_answers "$(project_card ABC-1 "$RESEARCH_TITLE")" "$(project_card ABC-130)"
  linear_gone_from 3
  out=$("$E" linear project ABC-1 ABC-130 2>&1) && fail "exited zero with Linear gone as the project was made"
  case $out in *'could not make the project'*'reach'*'may have made it'*'twice'*'No card was put in a project.'*) ;;
    *) fail "did not say the project may have been made, to look for it first: $out" ;; esac
  rm -f "$TMP/linear/exit-from"
  fresh_answers "$(project_card ABC-1 "$RESEARCH_TITLE")" '{"data":{"projectCreate":{"success":false,"project":null}}}'
  out=$("$E" linear project ABC-1 2>&1) && fail "exited zero with no project in the answer"
  case $out in *"did not show the project made"*"twice"*'No card was put in a project.'*) ;;
    *) fail "did not say the answer shows no project: $out" ;; esac
  [ -z "$(cards_put)" ] || fail "put a card in a project the answer does not show: $(cards_put)"
  fresh_answers "$(project_card ABC-1 "$RESEARCH_TITLE")" "$(project_made 'Another name')"
  out=$("$E" linear project ABC-1 2>&1) && fail "exited zero with the project under another name"
  case $out in *"Linear made the project, but its answer shows it named Another name, not $PROJECT_NAME"*'https://linear.app/x/project/project-1'*'put ABC-1 in it there'*) ;;
    *) fail "did not say the project has another name, with its link: $out" ;; esac
  [ -z "$(cards_put)" ] || fail "put a card in a project made otherwise than asked: $(cards_put)"
  fresh_answers "$(project_card ABC-1 "$RESEARCH_TITLE")" "$(project_card ABC-130)" "$(project_card ABC-131)" \
    "$(project_made "$PROJECT_NAME" 'Something else.')"
  out=$("$E" linear project ABC-1 ABC-130 ABC-131 2>&1) && fail "exited zero with the project's description not the mark"
  case $out in *"Linear made the project $PROJECT_NAME, but its answer shows it with another description"*'https://linear.app/x/project/project-1'*'put ABC-1, ABC-130 and ABC-131 in it there'*) ;;
    *) fail "did not say the project has another description: $out" ;; esac
  [ -z "$(cards_put)" ] || fail "put a card in a project made otherwise than asked: $(cards_put)"
}

# Once the project is made, a card that is not put in it, as Linear refuses
# it or its answer shows it elsewhere, stops the command, saying so, with the
# project's link, which cards are in it by now and which are not. It never
# says to run it again, which would make a second project while the research
# card is not in it, and says so then.
case_linear_project_says_when_a_card_is_not_put_in_it() {
  local out
  project_linear "$(project_card ABC-1 "$RESEARCH_TITLE")" "$(project_card ABC-130)" "$(project_card ABC-131)" \
    "$(project_made "$PROJECT_NAME")" "$(put_in ABC-1)" "$NO_WRITE"
  linear_status_at 6 400
  out=$("$E" linear project ABC-1 ABC-130 ABC-131 2>"$TMP/err") && fail "exited zero with a card not put in the project"
  [ -z "$out" ] || fail "printed on stdout with a card not put in the project: $out"
  case $(cat "$TMP/err") in
    *"Made the project $PROJECT_NAME, but could not put ABC-130 in it: Linear answered with an error"*'ABC-1 is in it, but ABC-130 and ABC-131 are not.'*'https://linear.app/x/project/project-1'*) ;;
    *) fail "did not say the project was made but ABC-130 is not in it, with its link: $(cat "$TMP/err")" ;;
  esac
  case $(cat "$TMP/err") in *'run this again'*) fail "invited a second run: $(cat "$TMP/err")" ;; esac
  rm -f "$TMP/linear/6.status"
  fresh_answers "$(project_card ABC-1 "$RESEARCH_TITLE")" "$(project_card ABC-130)" \
    "$(project_made "$PROJECT_NAME")" "$(put_in ABC-1 project-2)"
  out=$("$E" linear project ABC-1 ABC-130 2>&1) && fail "exited zero with the research card put elsewhere"
  case $out in
    *"Made the project $PROJECT_NAME, but Linear did not put ABC-1 in it, as its answer shows."*'ABC-1 and ABC-130 are not in it.'*'https://linear.app/x/project/project-1'*'a second project'*) ;;
    *) fail "did not say the research card is not in the project, and that a second run would make another: $out" ;;
  esac
  fresh_answers "$(project_card ABC-1 "$RESEARCH_TITLE" project-9 'Orders export')" "$(project_card ABC-140)"
  linear_gone_from 3
  out=$("$E" linear project ABC-1 ABC-140 2>&1) && fail "exited zero with Linear gone as the card was put in"
  case $out in
    *"ABC-1's project is Orders export, but could not put ABC-140 in it: could not reach Linear"*'ABC-140 is not in it.'*'https://linear.app/x/project/project-9'*) ;;
    *) fail "did not say the card is not in the card's project, with its link: $out" ;;
  esac
  case $out in *'run this again'*|*'second project'*) fail "invited a second run: $out" ;; esac
}

# With no key saved it says how to save one, and asks Linear nothing.
case_linear_project_without_a_key_says_how_to_save_one() {
  local out
  stub_linear
  out=$("$E" linear project ABC-1 ABC-130 2>&1) && fail "exited zero with no key saved"
  case $out in *"ocnus linear key"*) ;; *) fail "did not say how to save a key: $out" ;; esac
  [ "$(curl_count)" = 0 ] || fail "asked Linear with no key: $(curl_calls)"
}
