# Tests for searching every card of a space's teams by words with `linear
# search`, and every space's at once with --all: the cards that have every
# word in their title or description, whatever their status, archived ones
# too. No case reaches Linear: a stand-in curl answers from canned files
# (stub_linear and stub_linear_by_team, in helpers/linear.sh). Sourced by
# test/run.sh.

# What the Linear areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/linear.sh"

# A card as the search's question lists it: the card $1, titled $2, in Lab's
# status named $3, made on the day $4 of January 2024, and archived when $5
# is archived, or in Linear's trash, and so archived too, when it is
# trashed. The title goes into the JSON as it is given.
found_card() {
  jq -cn --arg card "$1" --arg title "$2" --arg now "$3" --arg day "$4" --arg how "${5:-}" \
    --argjson states "$LAB_STATUSES" '
    {identifier: $card, title: $title, url: ("https://linear.app/x/issue/" + $card),
     createdAt: ("2024-01-" + $day + "T00:00:00.000Z"),
     archivedAt: (if $how == "" then null else "2024-02-01T00:00:00.000Z" end),
     trashed: (if $how == "trashed" then true else null end),
     state: ($states[] | select(.name == $now) | {name, type})}'
}

# Linear's answer with one page of what the search found for the teams $3, a
# JSON list, or ABC alone: the cards $1, a JSON list of found_card's, and $2,
# where the next page starts, or nothing when this page is the last.
found_page() {
  jq -cn --argjson cards "$1" --arg next "${2:-}" --argjson teams "${3:-[\"ABC\"]}" '
    {data: {teams: {nodes: [$teams[] | {key: .}]},
      issues: {nodes: $cards,
        pageInfo: {hasNextPage: ($next != ""), endCursor: (if $next == "" then null else $next end)}}}}'
}

# Five cards that have "export" and "order list": one open, one done, one
# canceled, one archived, and one in Linear's trash, which has been deleted.
# Linear lists them in none of the orders the search prints them in.
FOUND_CARDS="[$(found_card ABC-3 'Orders export: the order list' Todo 03),
  $(found_card ABC-1 'Export the order list as CSV' Done 01 archived),
  $(found_card ABC-5 'Export the order list as PDF' Done 05),
  $(found_card ABC-4 'Export the order list, deleted' Todo 04 trashed),
  $(found_card ABC-2 'Export the order list by mail' Canceled 02)]"

# What linear search prints for FOUND_CARDS: every card but the deleted one,
# newest first, each with its ID, status and title, (archived) after the
# status of the archived one, and its link indented below it.
FOUND_TEXT='ABC-5  Done  Export the order list as PDF
    https://linear.app/x/issue/ABC-5
ABC-3  Todo  Orders export: the order list
    https://linear.app/x/issue/ABC-3
ABC-2  Canceled  Export the order list by mail
    https://linear.app/x/issue/ABC-2
ABC-1  Done (archived)  Export the order list as CSV
    https://linear.app/x/issue/ABC-1'

# The search lists every card of the space's teams with the words, whatever
# its status: open, done, canceled or archived in Linear. A card in Linear's
# trash has been deleted, so it is left out. Linear is asked once, with the
# key on stdin, for archived cards too, with no status in the filter, the
# space's teams in it, and a clause for each word, which wants it in the
# title or the description: a phrase in quotes is one word.
case_linear_search_lists_every_card_with_the_words() {
  listed_demo; linear_answers "$(found_page "$FOUND_CARDS")"
  out=$("$E" linear search demo export 'order list') || fail "linear search exited non-zero: $out"
  [ "$out" = "$FOUND_TEXT" ] || fail "printed: $out"
  [ "$(curl_count)" = 1 ] || fail "asked Linear $(curl_count) times, not once: $(curl_calls)"
  [ "$(key_given_to_curl)" = "$KEY" ] || fail "curl was not given the key on stdin"
  local query
  query=$(sent_body 1 | jq -r '.query' | tr -s ' \n' ' ')
  case $query in
    *'issues(first: $first, after: $after, includeArchived: true, orderBy: createdAt, filter: {team: {key: {in: $teams}}, and: $words})'*) ;;
    *) fail "did not ask for the space's cards, archived ones too, with a clause for each word: $query" ;;
  esac
  case $query in *'state: {'* | *'$types'*) fail "asked for cards in some statuses alone: $query" ;; esac
  case $query in *'archivedAt'*'trashed'*) ;; *) fail "did not ask whether each card is archived or in the trash: $query" ;; esac
  [ "$(sent_body 1 | jq -c '.variables | {teams, words}')" = '{"teams":["ABC"],"words":[{"or":[{"title":{"containsIgnoreCase":"export"}},{"description":{"containsIgnoreCase":"export"}}]},{"or":[{"title":{"containsIgnoreCase":"order list"}},{"description":{"containsIgnoreCase":"order list"}}]}]}' ] ||
    fail "did not ask for the space's teams with a clause for each word: $(sent_body 1 | jq -c '.variables')"
}

# A space of two teams is searched in one question, for both.
case_linear_search_asks_for_every_team_of_the_space() {
  listed_demo ABC XYZ
  linear_answers "$(found_page "[$(found_card XYZ-7 'Export from the other team' Todo 07)]" '' '["ABC","XYZ"]')"
  out=$("$E" linear search demo export) || fail "linear search exited non-zero: $out"
  [ "$out" = 'XYZ-7  Todo  Export from the other team
    https://linear.app/x/issue/XYZ-7' ] || fail "printed: $out"
  [ "$(sent_body 1 | jq -c '.variables.teams')" = '["ABC","XYZ"]' ] || fail "did not ask for both teams: $(sent_body 1)"
}

# Linear pages through what it finds, each page starting where the last
# ended, and the search reads every page, in one list, newest first, with a
# card that comes on two pages once.
case_linear_search_reads_every_page() {
  listed_demo
  linear_answers "$(found_page "[$(found_card ABC-1 'Export one' Todo 01), $(found_card ABC-2 'Export two' Todo 02)]" cursor-1)" \
    "$(found_page "[$(found_card ABC-2 'Export two' Todo 02), $(found_card ABC-3 'Export three' Done 03 archived)]")"
  out=$("$E" linear search demo export) || fail "linear search exited non-zero: $out"
  [ "$(printf '%s\n' "$out" | grep -v '^    ')" = 'ABC-3  Done (archived)  Export three
ABC-2  Todo  Export two
ABC-1  Todo  Export one' ] || fail "printed: $out"
  [ "$(curl_count)" = 2 ] || fail "asked Linear $(curl_count) times, not twice: $(curl_calls)"
  [ "$(sent_body 2 | jq -r '.variables.after')" = cursor-1 ] || fail "did not ask for the next page where the first ended: $(sent_body 2)"
  [ "$(sent_body 1 | jq -r '.variables.first')" = 100 ] || fail "did not ask for 100 cards a page: $(sent_body 1)"
}

# A search that finds nothing says so, and exits zero.
case_linear_search_says_when_it_finds_nothing() {
  listed_demo; linear_answers "$(found_page '[]')"
  out=$("$E" linear search demo export 'order list') || fail "linear search exited non-zero: $out"
  [ "$out" = "No card in 'demo' has \"export\" and \"order list\" in its title or description." ] || fail "printed: $out"
  fresh_answers "$(found_page '[]')"
  out=$("$E" linear search demo export) || fail "linear search exited non-zero: $out"
  [ "$out" = "No card in 'demo' has \"export\" in its title or description." ] || fail "printed: $out"
  fresh_answers "$(found_page "[$(found_card ABC-4 'Export, deleted' Todo 04 trashed)]")"
  out=$("$E" linear search demo export) || fail "linear search exited non-zero: $out"
  [ "$out" = "No card in 'demo' has \"export\" in its title or description." ] ||
    fail "a card in Linear's trash was taken for one found: $out"
}

# A team the space names that Linear does not have is named, as task ls names
# it, and nothing is listed: the rest would pass for the whole. A space with
# no team says how to set one, before Linear is asked anything.
case_linear_search_names_a_team_linear_lacks() {
  listed_demo ABC XYZ
  linear_answers "$(found_page "$FOUND_CARDS")"
  out=$("$E" linear search demo export 2>"$TMP/err") && fail "exited zero with a team Linear lacks"
  [ -z "$out" ] || fail "listed cards with a team Linear lacks: $out"
  grep -q 'Linear has no team with the key XYZ' "$TMP/err" || fail "did not name the team Linear lacks: $(cat "$TMP/err")"
  "$E" space new bare >/dev/null
  rm -f "$TMP/curl-calls.log"
  out=$("$E" linear search bare export 2>&1) && fail "exited zero for a space with no team"
  case $out in *"space 'bare' has no Linear team"*"ocnus space team bare"*) ;; *) fail "did not say the space has no team: $out" ;; esac
  [ "$(curl_count)" = 0 ] || fail "asked Linear for a space with no team: $(curl_calls)"
}

# Titles and status names are anyone's text. A newline must not forge a
# line, and an escape sequence must not reach the terminal, so a control
# character becomes a space, as in task ls. An answer not in the form Linear
# gives prints nothing.
case_linear_search_keeps_control_characters_out_and_refuses_what_it_cannot_read() {
  local answer
  listed_demo
  linear_answers "$(found_page "[$(found_card ABC-1 $'Export\nABC-9  Done  forged \033[2J' Todo 01)]")"
  out=$("$E" linear search demo export) || fail "linear search exited non-zero: $out"
  [ "$out" = 'ABC-1  Todo  Export ABC-9  Done  forged  [2J
    https://linear.app/x/issue/ABC-1' ] || fail "printed: $(printf '%s' "$out" | od -c | head -n 20)"
  for answer in '{"data":{"teams":{"nodes":[{"key":"ABC"}]},"issues":null}}' \
      "$(found_page "[$(found_card ABC-1 Export Todo 01 | jq -c '.state = null')]")" \
      "$(found_page "[$(found_card ABC-1 Export Todo 01 | jq -c 'del(.createdAt)')]")" \
      "$(found_page "[$(found_card ABC-1 Export Todo 01 | jq -c '.archivedAt = 7')]")"; do
    fresh_answers "$answer"
    out=$("$E" linear search demo export 2>"$TMP/err") && fail "exited zero on the answer: $answer"
    [ -z "$out" ] || fail "printed on the answer $answer: $out"
    grep -q 'not one ocnus can read' "$TMP/err" || fail "did not say the answer cannot be read: $(cat "$TMP/err")"
  done
}

# What is not a search is refused before Linear is asked anything: no space,
# no words, an empty word, which every card has, a word that is an option,
# which the search takes none of but --all, and a space there is not.
case_linear_search_refuses_what_is_not_a_search() {
  local args
  listed_demo; linear_answers "$(found_page "$FOUND_CARDS")"
  for args in '' 'demo' '--all' "demo|" "demo|  " 'demo|--json' 'demo|export|--json' 'nowhere|export'; do
    local -a words=()
    [ -z "$args" ] || IFS='|' read -ra words <<< "$args|"
    out=$("$E" linear search ${words[@]+"${words[@]}"} 2>&1) && fail "accepted linear search $args: $out"
    case $args in
      nowhere*) case $out in *"no space called 'nowhere'"*) ;; *) fail "did not say there is no space nowhere: $out" ;; esac ;;
      *) case $out in *'usage: ocnus linear search <space> <word>..., or: ocnus linear search --all <word>...'*) ;;
           *) fail "did not give the usage for linear search $args: $out" ;; esac ;;
    esac
  done
  [ "$(curl_count)" = 0 ] || fail "asked Linear before refusing: $(curl_calls)"
}

# Linear refuses a question that would cost more than 10,000 by its rule
# (question_cost), so the search's question is within that.
case_linear_search_keeps_its_question_within_linears_cap() {
  local cost
  listed_demo; linear_answers "$(found_page "$FOUND_CARDS")"
  "$E" linear search demo export 'order list' >/dev/null 2>"$TMP/err" || fail "linear search exited non-zero: $(cat "$TMP/err")"
  cost=$(sent_body 1 | question_cost 2>&1) || fail "could not count the cost of the question: $cost"
  [ "$cost" -le 10000 ] || fail "the question would cost $cost, over Linear's cap of 10,000: $(sent_body 1 | jq -r .query)"
}

# --- every space at once ----------------------------------------------------

# `linear search --all` lists each space's cards as `linear search <space>`
# lists them, under a line that names the space and the words, each card's
# line starting with its space, in the order `space ls` lists the spaces. A
# space with no such card is left out. A space that cannot be searched, such
# as one with no team, is named with what `linear search <space>` says for
# it, and the rest are listed. It exits 0.
case_linear_search_all_lists_every_space() {
  local teamless
  spaces_with_teams
  out=$("$E" linear search --all export) || fail "linear search --all exited non-zero with no space"
  [ "$out" = 'No spaces yet. Make one with: ocnus space new <name>' ] || fail "with no space, it said: $out"
  spaces_with_teams other:XYZ demo:ABC quiet:QQQ teamless
  linear_team_answers ABC "$(found_page "$FOUND_CARDS")"
  linear_team_answers XYZ "$(found_page "[$(found_card XYZ-7 'Export from the other team' Todo 07)]" '' '["XYZ"]')"
  linear_team_answers QQQ "$(found_page '[]' '' '["QQQ"]')"
  teamless=$("$E" linear search teamless export 2>&1) && fail "linear search teamless exited zero for a space with no team"
  teamless=${teamless#ocnus: }
  out=$("$E" linear search --all export 'order list') || fail "linear search --all exited non-zero"
  want="Cards in 'demo' with \"export\" and \"order list\"
$("$E" linear search demo export 'order list' | sed -E 's/^([A-Z])/demo  \1/')

Cards in 'other' with \"export\" and \"order list\"
other  XYZ-7  Todo  Export from the other team
    https://linear.app/x/issue/XYZ-7

Could not search the cards in 'teamless': $teamless"
  [ "$out" = "$want" ] || fail "did not list each space as linear search lists it: $out"
  printf '%s\n' "$out" | grep -qxF 'demo  ABC-1  Done (archived)  Export the order list as CSV' ||
    fail "ABC-1's line does not start with its space: $out"
  [ "$(curl_calls | grep -c '"teams":\["QQQ"\]')" = 1 ] || fail "did not search quiet: $(curl_calls)"

  # When no space has such a card, it says so in one line, and that a space
  # could not be searched.
  linear_team_answers ABC "$(found_page '[]')"
  linear_team_answers XYZ "$(found_page '[]' '' '["XYZ"]')"
  out=$("$E" linear search --all export) || fail "linear search --all exited non-zero finding nothing"
  [ "$out" = "Could not search the cards in 'teamless': $teamless
No card has \"export\" in its title or description in any other space." ] || fail "finding nothing, it said: $out"
  rm -rf "$P/teamless"
  out=$("$E" linear search --all export) || fail "linear search --all exited non-zero finding nothing"
  [ "$out" = 'No card has "export" in its title or description in any space.' ] || fail "finding nothing, it said: $out"
}
