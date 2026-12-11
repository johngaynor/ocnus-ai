# Tests for listing a space's open cards with `task ls`, every space's at
# once with --all, and what `task ls --json` says of each card: its parent,
# its place among its parent's slices, the cards that block it, and whether
# it waits to start and is held. No case reaches Linear: a stand-in curl
# answers from canned files (stub_linear, in helpers/linear.sh). Sourced by
# test/run.sh.

# What the Linear areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/linear.sh"

# --- listing a space's open cards -------------------------------------------

case_task_ls_lists_cards_under_their_status() {
  listed_demo; linear_answers "$ONE_TEAM"
  out=$("$E" task ls demo) || fail "task ls exited non-zero"
  want='Triage (0)
Backlog (1)
  ABC-1  First card
Ready for Dev (0)
In Progress (1)
  ABC-2  Second "quoted" card
In Review (1)
  ABC-3  Third card'
  [ "$out" = "$want" ] || fail "listed: $out"
}

case_task_ls_json_is_one_line_a_program_can_read() {
  listed_demo; linear_answers "$ONE_TEAM"
  out=$("$E" task ls demo --json) || fail "task ls --json exited non-zero"
  [ "$(printf '%s\n' "$out" | grep -c '')" = 1 ] || fail "the JSON is not one line: $out"
  # The whole document, keys in order: a program reads it, and a key the
  # contract does not have must not slip in. Each card's ID, title and URL
  # come first, as they always have. What --json says of a card comes after
  # them, which for these cards, with no parent, no sub-issues and no card
  # related to them, is that they have none of them, and no machine holds
  # them in Linear, on a machine with no name. SLICED_WANT pins cards that
  # have them, and a holder.
  local none='"parent":null,"place":null,"children":null,"blockedBy":[],"blockersCut":false,"waits":false,"held":false,"waitsOn":[],"holder":null,"stack":null'
  want='{"space":"demo","teams":["ABC"],"machine":null,"statuses":[{"name":"Triage","type":"triage","cards":[]},{"name":"Backlog","type":"backlog","cards":[{"id":"ABC-1","title":"First card","url":"https://linear.app/x/issue/ABC-1/first-card",'"$none"'}]},{"name":"Ready for Dev","type":"unstarted","cards":[]},{"name":"In Progress","type":"started","cards":[{"id":"ABC-2","title":"Second \"quoted\" card","url":"https://linear.app/x/issue/ABC-2/second-card",'"$none"'}]},{"name":"In Review","type":"started","cards":[{"id":"ABC-3","title":"Third card","url":"https://linear.app/x/issue/ABC-3/third-card",'"$none"'}]}]}'
  [ "$out" = "$want" ] || fail "the JSON is: $out"
  # With no parent to count under and no relation to read, the list is all
  # Linear is asked for.
  [ "$(curl_count)" = 1 ] || fail "asked Linear $(curl_count) times, not once: $(curl_calls)"
}

# Done, cancelled and duplicate cards are never asked for.
case_task_ls_asks_only_for_open_cards() {
  listed_demo; linear_answers "$ONE_TEAM"
  "$E" task ls demo >/dev/null || fail "task ls exited non-zero"
  case $(curl_calls) in
    *'"types":["triage","backlog","unstarted","started"]'*) ;;
    *) fail "did not ask for the four open kinds of status: $(curl_calls)" ;;
  esac
}

case_task_ls_asks_for_every_team_of_the_space() {
  listed_demo ABC XYZ
  linear_answers '{"data":{"teams":{"nodes":[{"key":"XYZ"},{"key":"ABC"}]},"workflowStates":{"nodes":[]},"issues":{"nodes":[],"pageInfo":{"hasNextPage":false,"endCursor":null}}}}'
  "$E" task ls demo >/dev/null || fail "task ls exited non-zero"
  case $(curl_calls) in
    *'"teams":["ABC","XYZ"]'*) ;;
    *) fail "did not ask for both teams: $(curl_calls)" ;;
  esac
}

# Two teams that both have a Backlog show one Backlog, holding both teams' cards.
case_task_ls_puts_a_status_two_teams_share_in_one_group() {
  listed_demo ABC XYZ
  linear_answers '{"data":{
    "teams":{"nodes":[{"key":"ABC"},{"key":"XYZ"}]},
    "workflowStates":{"nodes":[
      {"name":"Backlog","type":"backlog","position":0,"team":{"key":"ABC"}},
      {"name":"Todo","type":"unstarted","position":1,"team":{"key":"XYZ"}},
      {"name":"Backlog","type":"backlog","position":0,"team":{"key":"XYZ"}}]},
    "issues":{"nodes":[
      {"identifier":"ABC-1","title":"First card","url":"https://linear.app/x/issue/ABC-1","state":{"name":"Backlog","type":"backlog"}},
      {"identifier":"XYZ-8","title":"Eighth card","url":"https://linear.app/x/issue/XYZ-8","state":{"name":"Todo","type":"unstarted"}},
      {"identifier":"XYZ-7","title":"Seventh card","url":"https://linear.app/x/issue/XYZ-7","state":{"name":"Backlog","type":"backlog"}}],
      "pageInfo":{"hasNextPage":false,"endCursor":null}}}}'
  out=$("$E" task ls demo) || fail "task ls exited non-zero"
  want='Backlog (2)
  ABC-1  First card
  XYZ-7  Seventh card
Todo (1)
  XYZ-8  Eighth card'
  [ "$out" = "$want" ] || fail "listed: $out"
}

# A status is one group across teams only when its name and its type are both
# the same. A Todo that is unstarted in one team and backlog in another is two.
case_task_ls_keeps_statuses_of_one_name_and_two_types_apart() {
  listed_demo ABC XYZ
  linear_answers '{"data":{
    "teams":{"nodes":[{"key":"ABC"},{"key":"XYZ"}]},
    "workflowStates":{"nodes":[
      {"name":"Todo","type":"unstarted","position":1,"team":{"key":"ABC"}},
      {"name":"Todo","type":"backlog","position":0,"team":{"key":"XYZ"}}]},
    "issues":{"nodes":[
      {"identifier":"ABC-1","title":"First card","url":"u1","state":{"name":"Todo","type":"unstarted"}},
      {"identifier":"XYZ-7","title":"Seventh card","url":"u7","state":{"name":"Todo","type":"backlog"}}],
      "pageInfo":{"hasNextPage":false,"endCursor":null}}}}'
  out=$("$E" task ls demo) || fail "task ls exited non-zero"
  want='Todo (1)
  XYZ-7  Seventh card
Todo (1)
  ABC-1  First card'
  [ "$out" = "$want" ] || fail "listed: $out"
}

# Linear hands cards over a page at a time.
case_task_ls_fetches_every_page() {
  listed_demo
  states='"teams":{"nodes":[{"key":"ABC"}]},"workflowStates":{"nodes":[{"name":"Backlog","type":"backlog","position":0,"team":{"key":"ABC"}}]}'
  linear_answers \
    "{\"data\":{$states,\"issues\":{\"nodes\":[{\"identifier\":\"ABC-1\",\"title\":\"First card\",\"url\":\"u1\",\"state\":{\"name\":\"Backlog\",\"type\":\"backlog\"}}],\"pageInfo\":{\"hasNextPage\":true,\"endCursor\":\"cursor-1\"}}}}" \
    "{\"data\":{$states,\"issues\":{\"nodes\":[{\"identifier\":\"ABC-2\",\"title\":\"Second card\",\"url\":\"u2\",\"state\":{\"name\":\"Backlog\",\"type\":\"backlog\"}}],\"pageInfo\":{\"hasNextPage\":false,\"endCursor\":null}}}}"
  out=$("$E" task ls demo) || fail "task ls exited non-zero"
  want='Backlog (2)
  ABC-1  First card
  ABC-2  Second card'
  [ "$out" = "$want" ] || fail "listed: $out"
  [ "$(curl_count)" = 2 ] || fail "asked Linear $(curl_count) times, not twice"
  case $(curl_calls | tail -n 1) in
    *'"after":"cursor-1"'*) ;;
    *) fail "the second question did not start where the first page ended: $(curl_calls | tail -n 1)" ;;
  esac
}

# Linear also answers 400 to a key it does not know, and marks the error.
case_task_ls_knows_a_rejected_key_by_its_error() {
  listed_demo; linear_answers "$REJECTED"; linear_status 400
  out=$("$E" task ls demo 2>&1) && fail "exited zero with a rejected key"
  case $out in *rejected*) ;; *) fail "did not say Linear rejected the key: $out" ;; esac
}

case_task_ls_when_linear_is_out_of_reach_says_so() {
  listed_demo; echo 6 > "$TMP/linear/exit"
  out=$("$E" task ls demo 2>&1) && fail "exited zero with Linear out of reach"
  case $out in *reach*) ;; *) fail "did not say Linear could not be reached: $out" ;; esac
  case $out in *"$KEY"*) fail "printed the key: $out" ;; esac
}

case_task_ls_without_a_team_says_how_to_set_it() {
  listed_demo; rm "$P/demo/teams"
  out=$("$E" task ls demo 2>&1) && fail "exited zero for a space with no team"
  case $out in *"ocnus space team demo "*) ;; *) fail "did not say how to set the team: $out" ;; esac
  [ "$(curl_count)" = 0 ] || fail "asked Linear with no team to ask about: $(curl_calls)"
}

case_task_ls_names_a_team_linear_does_not_have() {
  listed_demo ABC XYZ
  linear_answers '{"data":{"teams":{"nodes":[{"key":"ABC"}]},"workflowStates":{"nodes":[]},"issues":{"nodes":[],"pageInfo":{"hasNextPage":false,"endCursor":null}}}}'
  out=$("$E" task ls demo 2>&1) && fail "exited zero for a team Linear does not have"
  case $out in *XYZ*) ;; *) fail "did not name the missing team: $out" ;; esac
}

case_task_ls_says_what_linear_said_was_wrong() {
  listed_demo; linear_answers '{"errors":[{"message":"Query too complex","extensions":{"type":"invalid input"}}]}'
  out=$("$E" task ls demo 2>&1) && fail "exited zero for an error from Linear"
  case $out in *"Query too complex"*) ;; *) fail "did not pass on what Linear said: $out" ;; esac
}

case_task_ls_unknown_space() {
  stub_linear; saved_key
  "$E" task ls nope >/dev/null 2>&1 && fail "listed a space that does not exist"
  [ "$(curl_count)" = 0 ] || fail "asked Linear about a space that does not exist: $(curl_calls)"
}

case_task_ls_refuses_an_unknown_option() {
  listed_demo; linear_answers "$ONE_TEAM"
  "$E" task ls demo --yaml >/dev/null 2>&1 && fail "accepted --yaml"
  [ "$(curl_count)" = 0 ] || fail "asked Linear before refusing the option: $(curl_calls)"
}

# What Linear says is passed on, but never the key inside it.
case_task_ls_never_shows_the_key_in_what_linear_said() {
  listed_demo
  linear_answers "{\"errors\":[{\"message\":\"Bad header: Authorization: $KEY\",\"extensions\":{\"type\":\"invalid input\"}}]}"
  out=$("$E" task ls demo 2>&1) && fail "exited zero for an error from Linear"
  case $out in *"$KEY"*) fail "printed the key: $out" ;; esac
  case $out in *"Bad header: Authorization: <the key>"*) ;; *) fail "did not pass on what Linear said: $out" ;; esac
}

# A 401 is about the key, whatever comes with it: Linear's own answer for a
# key it does not know, or a word that says nothing more, which only the
# status can tell from any other failure. The key is never shown, and never
# given to curl as an argument.
case_task_ls_takes_a_401_as_a_rejected_key() {
  local answer
  listed_demo; linear_status 401
  for answer in 'Unauthorized' "$REJECTED"; do
    linear_answers "$answer"
    out=$("$E" task ls demo 2>&1) && fail "exited zero for HTTP 401 with the answer: $answer"
    case $out in *rejected*) ;; *) fail "did not say Linear rejected the key for the answer '$answer': $out" ;; esac
    case $out in *"$KEY"*) fail "printed the key: $out" ;; esac
  done
  case $(curl_calls) in *"$KEY"*) fail "passed the key to curl as an argument: $(curl_calls)" ;; esac
}

# A 403 that is Linear's own answer is about the key, even when its error
# names no authentication: Linear says Forbidden and nothing more.
case_task_ls_takes_linears_own_403_as_a_rejected_key() {
  listed_demo; linear_answers '{"errors":[{"message":"Forbidden"}]}'; linear_status 403
  out=$("$E" task ls demo 2>&1) && fail "exited zero for HTTP 403"
  case $out in *rejected*) ;; *) fail "did not say Linear rejected the key: $out" ;; esac
}

# A 403 page from a proxy or a firewall is not, and a new key would not help.
case_task_ls_does_not_blame_the_key_for_a_page_from_the_network() {
  listed_demo
  linear_answers '<html><head><title>403 Forbidden</title></head><body>Blocked</body></html>'
  linear_status 403
  out=$("$E" task ls demo 2>&1) && fail "exited zero for a page from the network"
  case $out in *rejected* | *"new one"*) fail "blamed the key: $out" ;; esac
  case $out in *403*) ;; *) fail "did not give the HTTP status: $out" ;; esac
}

# jq 1.6 takes an empty 403 for one of Linear's own answers, which would
# blame the key for what a proxy or a firewall sent.
case_task_ls_does_not_blame_the_key_for_an_empty_403_with_an_old_jq() {
  listed_demo; old_jq
  linear_answers ''; linear_status 403
  out=$("$E" task ls demo 2>&1) && fail "exited zero for an empty 403"
  case $out in *rejected* | *"new one"*) fail "blamed the key: $out" ;; esac
  case $out in *403*) ;; *) fail "did not give the HTTP status: $out" ;; esac
}

# curl reads ~/.curlrc unless its first argument says not to, and a line there
# such as --fail or --include changes what ocnus reads back. The stand-in
# cannot show curl's own behaviour, so this checks the argument it needs.
case_task_ls_keeps_curl_from_reading_the_humans_curlrc() {
  listed_demo; linear_answers "$ONE_TEAM"
  "$E" task ls demo >/dev/null || fail "task ls exited non-zero"
  case $(curl_calls | head -n 1) in
    '--disable '*) ;;
    *) fail "curl's first argument is not --disable: $(curl_calls | head -n 1)" ;;
  esac
}

# Should Linear send a closed status and its card anyway, neither is listed.
case_task_ls_never_lists_a_closed_status() {
  listed_demo
  linear_answers '{"data":{"teams":{"nodes":[{"key":"ABC"}]},"workflowStates":{"nodes":[
    {"name":"Done","type":"completed","position":0,"team":{"key":"ABC"}},
    {"name":"Backlog","type":"backlog","position":0,"team":{"key":"ABC"}}]},
    "issues":{"nodes":[
      {"identifier":"ABC-9","title":"Done card","url":"u9","state":{"name":"Done","type":"completed","position":0}},
      {"identifier":"ABC-1","title":"First card","url":"u1","state":{"name":"Backlog","type":"backlog","position":0}}],
    "pageInfo":{"hasNextPage":false,"endCursor":null}}}}'
  out=$("$E" task ls demo) || fail "task ls exited non-zero"
  want='Backlog (1)
  ABC-1  First card'
  [ "$out" = "$want" ] || fail "listed: $out"
}

# --- every space's open cards at once ---------------------------------------

# `task ls --all` lists each space's open cards as `task ls <space>` lists
# them, under a line that names the space, each card's line starting with
# its space, in the order `space ls` lists the spaces. With --json, each
# space's part is what `task ls <space> --json` prints, with the space put
# first in each card. With no space yet it says so, as `space ls` does.
case_task_ls_all_lists_every_space() {
  spaces_with_teams
  out=$("$E" task ls --all) || fail "task ls --all exited non-zero with no space"
  [ "$out" = 'No spaces yet. Make one with: ocnus space new <name>' ] || fail "with no space, it said: $out"
  out=$("$E" task ls --all --json) || fail "task ls --all --json exited non-zero with no space"
  [ "$out" = '{"spaces":[]}' ] || fail "with no space, the JSON is: $out"
  spaces_with_teams other:XYZ demo:ABC
  linear_team_answers ABC "$ONE_TEAM"
  linear_team_answers XYZ "${ONE_TEAM//ABC/XYZ}"
  local space one want
  out=$("$E" task ls --all) || fail "task ls --all exited non-zero"
  want="Open cards in 'demo'
$("$E" task ls demo | sed 's/^  /  demo  /')

Open cards in 'other'
$("$E" task ls other | sed 's/^  /  other  /')"
  [ "$out" = "$want" ] || fail "did not list each space as task ls lists it: $out"
  grep -qxF '  demo  ABC-2  Second "quoted" card' <<<"$out" || fail "ABC-2's line does not start with its space: $out"
  grep -qxF '  other  XYZ-3  Third card' <<<"$out" || fail "XYZ-3's line does not start with its space: $out"

  out=$("$E" task ls --all --json) || fail "task ls --all --json exited non-zero"
  [ "$(printf '%s\n' "$out" | grep -c '')" = 1 ] || fail "the JSON is not one line: $out"
  [ "$(printf '%s' "$out" | jq -c '[.spaces[].space]')" = '["demo","other"]' ] ||
    fail "the spaces are not in the order space ls lists them: $out"
  for space in demo other; do
    one=$("$E" task ls "$space" --json) || fail "task ls $space --json exited non-zero"
    [ "$(printf '%s' "$out" | jq -c --arg s "$space" '.spaces[] | select(.space == $s) | .statuses[].cards |= map(del(.space))')" = "$one" ] ||
      fail "$space's part is not what task ls $space --json prints, with its space in each card: $out"
  done
  [ "$(printf '%s' "$out" | jq -c '[.spaces[] | .space as $s | .statuses[].cards[] | [.space == $s, keys_unsorted[0]]] | unique')" = '[[true,"space"]]' ] ||
    fail "a card does not name its space first: $out"
  [ "$(printf '%s' "$out" | jq '[.spaces[].statuses[].cards[]] | length')" = 6 ] || fail "not every card is listed: $out"

  # --all takes the space's place, and --json alone after it.
  rm -f "$TMP/curl-calls.log"
  out=$("$E" task ls --all demo 2>&1) && fail "task ls --all took a space too"
  case $out in *'usage: ocnus task ls <space> [--json | --by-machine], or: ocnus task ls --all [--json | --by-machine]'*) ;; *) fail "no usage for --all with a space: $out" ;; esac
  "$E" task ls --all --yaml >/dev/null 2>&1 && fail "task ls --all took --yaml"
  [ "$(curl_count)" = 0 ] || fail "asked Linear before refusing what it was given: $(curl_calls)"
}

# A space whose cards cannot be listed, as one with no team or one whose team
# Linear does not have, is named with what `task ls <space>` says for it
# alone, and the other spaces are listed. It exits 0.
case_task_ls_all_names_a_space_it_cannot_list() {
  spaces_with_teams good:ABC lost:XYZ teamless
  linear_team_answers ABC "$ONE_TEAM"
  local lost teamless
  lost=$("$E" task ls lost 2>&1) && fail "task ls lost exited zero for a team Linear does not have"
  teamless=$("$E" task ls teamless 2>&1) && fail "task ls teamless exited zero for a space with no team"
  lost=${lost#ocnus: } teamless=${teamless#ocnus: }
  case $lost in *XYZ*) ;; *) fail "task ls lost does not name the team Linear lacks: $lost" ;; esac
  case $teamless in *'no Linear team'*) ;; *) fail "task ls teamless does not say it has no team: $teamless" ;; esac

  out=$("$E" task ls --all) || fail "task ls --all exited non-zero with a space it cannot list"
  grep -qxF "Could not list the cards in 'lost': $lost" <<<"$out" ||
    fail "did not name lost with what task ls lost says: $out"
  grep -qxF "Could not list the cards in 'teamless': $teamless" <<<"$out" ||
    fail "did not name teamless with what task ls teamless says: $out"
  [ "$(printf '%s\n' "$out" | sed -n '/^Open cards in .good.$/,/^$/p' | grep -c '^  good  ')" = 3 ] ||
    fail "good's three cards are not listed: $out"

  out=$("$E" task ls --all --json) || fail "task ls --all --json exited non-zero with a space it cannot list"
  [ "$(printf '%s' "$out" | jq -c '[.spaces[] | [.space, (.error != null)]]')" = '[["good",false],["lost",true],["teamless",true]]' ] ||
    fail "the spaces, and which could not be listed, are not as they should be: $out"
  [ "$(printf '%s' "$out" | jq -r '.spaces[1].error')" = "$lost" ] || fail "lost's error is not what task ls lost says: $out"
  [ "$(printf '%s' "$out" | jq -r '.spaces[2].error')" = "$teamless" ] || fail "teamless's error is not what task ls teamless says: $out"
  [ "$(printf '%s' "$out" | jq -c '.spaces[1:] | map(keys_unsorted)')" = '[["space","error"],["space","error"]]' ] ||
    fail "a space that could not be listed has more than its name and its error: $out"
  [ "$(printf '%s' "$out" | jq -c '[.spaces[0].statuses[].cards[].id]')" = '["ABC-1","ABC-2","ABC-3"]' ] ||
    fail "good's cards are not listed: $out"
}

# The spaces are read at once, so that every space's cards take about as
# long as one space's: with three spaces, and Linear taking two seconds over
# each answer, `task ls --all` ends, with --json or without, in less than
# twice the time `task ls` takes for one of them.
case_task_ls_all_reads_the_spaces_at_once() {
  spaces_with_teams alpha:ABC beta:ABC gamma:ABC
  linear_team_answers ABC "$ONE_TEAM"
  linear_waits 2
  local start one all form
  start=$(now)
  "$E" task ls alpha >/dev/null || fail "task ls alpha exited non-zero"
  one=$(seconds_since "$start")
  for form in --all '--all --json'; do
    start=$(now)
    # shellcheck disable=SC2086
    out=$("$E" task ls $form) || fail "task ls $form exited non-zero"
    all=$(seconds_since "$start")
    case $form in
      --all) [ "$(printf '%s\n' "$out" | grep -c '^Open cards in ')" = 3 ] || fail "did not list the three spaces: $out" ;;
      *) [ "$(printf '%s' "$out" | jq '[.spaces[] | select(.statuses)] | length')" = 3 ] || fail "did not list the three spaces: $out" ;;
    esac
    under_twice "$all" "$one" || fail "task ls $form took ${all}s, and task ls for one space ${one}s"
  done
}

# One team's Backlog, as the first page of an answer names it.
BACKLOG_ONLY='"teams":{"nodes":[{"key":"ABC"}]},"workflowStates":{"nodes":[{"name":"Backlog","type":"backlog","position":0,"team":{"key":"ABC"}}]}'
# One page of cards: the cards, then whether there are more and where they start.
cards_page() {
  printf '{"data":{%s,"issues":{"nodes":[%s],"pageInfo":{"hasNextPage":%s,"endCursor":%s}}}}' \
    "$BACKLOG_ONLY" "$1" "$2" "$3"
}
backlog_card() {
  printf '{"identifier":"%s","title":"%s","url":"u","state":{"name":"Backlog","type":"backlog","position":0}}' "$1" "$2"
}
# A card in the Backlog that was last changed at $3.
changed_card() {
  printf '{"identifier":"%s","title":"%s","url":"u","updatedAt":"%s","state":{"name":"Backlog","type":"backlog","position":0}}' "$1" "$2" "$3"
}

# With --json, task ls asks Linear up to two more questions once it has the
# list, which the stand-in answers in the order they are asked: the
# sub-issues of the parents the cards name, then the blockers of the cards
# that have a relation and of the parents of not-started cards. These build
# the three answers. Every card in them is titled "Card <ID>", and Linear's
# own id for it is "id-<ID>".

# One page of the list's answer for team ABC, with Lab's open statuses: the
# cards $1, a JSON list of listed_card's, then whether there are more and
# where they start, as for cards_page.
detail_page() {
  jq -cn --argjson cards "$1" --argjson more "${2:-false}" --argjson cursor "${3:-null}" \
    --argjson states "$LAB_STATUSES" '
    {data: {teams: {nodes: [{key: "ABC"}]},
      workflowStates: {nodes: [$states[] | select(.type != "completed" and .type != "canceled")
        | {name, type, position, team: {key: "ABC"}}]},
      issues: {nodes: $cards, pageInfo: {hasNextPage: $more, endCursor: $cursor}}}}'
}
# A card as the list's question names it: the card $1, in Lab's status named
# $2, and a sub-issue of the card $3, or of none when $3 is empty. $4, when
# it is related, says Linear has a card related to it, which may block it.
listed_card() {
  jq -cn --arg card "$1" --arg now "$2" --arg parent "${3:-}" --arg related "${4:-}" \
    --argjson states "$LAB_STATUSES" '
    {id: ("id-" + $card), identifier: $card, title: ("Card " + $card),
     url: ("https://linear.app/x/issue/" + $card), updatedAt: "2024-01-01T00:00:00.000Z",
     state: ($states[] | select(.name == $now) | {name, type, position}),
     parent: (if $parent == "" then null
       else {id: ("id-" + $parent), identifier: $parent, title: ("Card " + $parent)} end),
     inverseRelations: {nodes: (if $related == "related" then [{id: "relation-1"}] else [] end)}}'
}
# The card $1, as listed_card gives it, with an ocnus attachment at the URL
# of the card $2, titled $3 and subtitled $4, as linear-holder.sh writes
# them, and last written at $5, or at 2026-12-08T14:02:11.000Z.
attached() {
  jq -c --arg card "$2" --arg title "$3" --arg subtitle "$4" --arg at "${5:-2026-12-08T14:02:11.000Z}" \
    '. + {attachments: {nodes: [{url: ("https://ocnus.invalid/card/" + $card), title: $title, subtitle: $subtitle,
      updatedAt: $at}]}}' <<< "$1"
}
# The card $1, as listed_card gives it, with the first of its sub-issues, the
# card $2, as the list's question asks for it, which says that it has some.
with_sub_issue() {
  jq -c --arg sub "$2" '. + {children: {nodes: [{id: ("id-" + $sub)}]}}' <<< "$1"
}
# A sub-issue as the sub-issues' question names it: the card $1, a sub-issue
# of the card $2, in Lab's status named $3, and made at $4.
sub_issue() {
  jq -cn --arg card "$1" --arg parent "$2" --arg now "$3" --arg at "$4" --argjson states "$LAB_STATUSES" \
    '{identifier: $card, createdAt: $at, state: ($states[] | select(.name == $now) | {type}),
      parent: {id: ("id-" + $parent)}}'
}
# One page of the answer to the sub-issues' question: the sub-issues $1, a
# JSON list of sub_issue's, then whether there are more and where they start.
subs_page() {
  jq -cn --argjson subs "$1" --argjson more "${2:-false}" --argjson cursor "${3:-null}" \
    '{data: {issues: {nodes: $subs, pageInfo: {hasNextPage: $more, endCursor: $cursor}}}}'
}
# A card as the blockers' question answers for it: the card $1, blocked by
# the cards $2, given with their statuses as for blocked_card_answer, in
# Lab's statuses or Ready to Deploy (CARD_STATUSES), like
# {"ABC-121":"In Progress","ABC-120":"Done"}. $3, when it is cut, says Linear
# has more of the card's relations than it sent. Each card is also related to
# ABC-999, which is not done, as a card that does not block it.
blocked_node() {
  local none='{}'
  jq -cn --arg card "$1" --argjson by "${2:-$none}" --arg cut "${3:-}" --argjson states "$CARD_STATUSES" '
    def other($id; $now): {identifier: $id, title: ("Card " + $id),
      state: ($states[] | select(.name == $now) | {name, type})};
    {id: ("id-" + $card),
     inverseRelations: {nodes: ([{type: "related", issue: other("ABC-999"; "Todo")}]
         + [$by | to_entries[] | {type: "blocks", issue: other(.key; .value)}]),
       pageInfo: {hasNextPage: ($cut == "cut")}}}'
}
# The answer to the blockers' question: the cards $1, a JSON list of
# blocked_node's.
blockers_answer() { jq -cn --argjson cards "$1" '{data: {issues: {nodes: $cards}}}'; }

# A blocker as task ls --json gives it: the card $1, in Lab's status named $2.
blocker_json() {
  jq -cn --arg id "$1" --arg now "$2" --argjson states "$LAB_STATUSES" \
    '{id: $id, title: ("Card " + $id), status: ($states[] | select(.name == $now) | {name, type})}'
}
# What task ls --json, whose output is $1, says of the card $2, as one line
# of JSON: the whole of it, or what the jq filter $3 gives of it.
card_in() {
  printf '%s' "$1" | jq -c --arg id "$2" "[.statuses[].cards[] | select(.id == \$id)] | first | ${3:-.}" 2>&1
}
# Whether it says the card $2 is held, and the IDs of the cards it waits on.
held_in() { card_in "$1" "$2" '{held, waitsOn: [.waitsOn[].id]}'; }
# The variables of the Nth question to Linear, as one line of JSON.
sent_vars() { sent_body "$1" | jq -c '.variables' 2>&1; }

# Linear pages through cards in the order it is asked for, each page starting
# from a cursor. An edit changes a card's updatedAt, which would move it onto a
# page already fetched and out of the list. When a card was made never changes.
case_task_ls_asks_for_cards_in_an_order_an_edit_cannot_change() {
  listed_demo; linear_answers "$ONE_TEAM"
  "$E" task ls demo >/dev/null || fail "task ls exited non-zero"
  case $(curl_calls) in
    *'orderBy: createdAt'*) ;;
    *) fail "did not ask for the cards in the order they were made: $(curl_calls)" ;;
  esac
}

# Within a status the card changed last comes first, whichever page it is on.
case_task_ls_lists_the_most_recently_changed_card_first() {
  listed_demo
  linear_answers \
    "$(cards_page "$(changed_card ABC-3 'Third card' 2024-01-01T00:00:00.000Z),$(changed_card ABC-2 'Second card' 2024-03-01T00:00:00.000Z)" true '"cursor-1"')" \
    "$(cards_page "$(changed_card ABC-1 'First card' 2024-04-01T00:00:00.000Z)" false null)"
  out=$("$E" task ls demo) || fail "task ls exited non-zero"
  want='Backlog (3)
  ABC-1  First card
  ABC-2  Second card
  ABC-3  Third card'
  [ "$out" = "$want" ] || fail "listed: $out"
}

# A card may be in a status the first page did not name, such as one made
# while the list was being fetched. It is listed, under that status.
case_task_ls_lists_a_card_in_a_status_the_first_page_did_not_name() {
  listed_demo
  linear_answers \
    "$(cards_page "$(backlog_card ABC-1 'First card')" true '"cursor-1"')" \
    "$(cards_page '{"identifier":"ABC-2","title":"Second card","url":"u","state":{"name":"Doing","type":"started","position":1}}' false null)"
  out=$("$E" task ls demo) || fail "task ls exited non-zero"
  want='Backlog (1)
  ABC-1  First card
Doing (1)
  ABC-2  Second card'
  [ "$out" = "$want" ] || fail "listed: $out"
}

# Linear saying there are more cards but not where they start is not the end
# of the list. Listing what came would pass a part for the whole.
case_task_ls_fails_when_linear_has_more_cards_and_no_cursor() {
  listed_demo
  linear_answers \
    "$(cards_page "$(backlog_card ABC-1 'First card')" true null)" \
    "$(cards_page "$(backlog_card ABC-2 'Second card')" false null)"
  out=$("$E" task ls demo --json 2>/dev/null) && fail "exited zero with the rest of the cards missing"
  [ -z "$out" ] || fail "printed on stdout: $out"
  [ "$(curl_count)" = 1 ] || fail "asked Linear $(curl_count) times, not once"
}

# A card that moves while the pages are fetched can come on two of them.
case_task_ls_lists_a_card_on_two_pages_once() {
  listed_demo
  linear_answers \
    "$(cards_page "$(backlog_card ABC-1 'First card')" true '"cursor-1"')" \
    "$(cards_page "$(backlog_card ABC-1 'First card'),$(backlog_card ABC-2 'Second card')" false null)"
  out=$("$E" task ls demo) || fail "task ls exited non-zero"
  want='Backlog (2)
  ABC-1  First card
  ABC-2  Second card'
  [ "$out" = "$want" ] || fail "listed: $out"
}

# Card titles are anyone's text. A newline in one must not forge a row, and an
# escape sequence must not reach the terminal. The JSON keeps them as they are.
case_task_ls_keeps_control_characters_out_of_the_list() {
  listed_demo
  linear_answers "$(cards_page '{"identifier":"ABC-1","title":"Real\n  ABC-9  Forged","url":"u","state":{"name":"Backlog","type":"backlog","position":0}},{"identifier":"ABC-2","title":"Red \u001b[31mtext\u0007 and\u009b","url":"u","state":{"name":"Backlog","type":"backlog","position":0}}' false null)"
  out=$("$E" task ls demo) || fail "task ls exited non-zero"
  want='Backlog (2)
  ABC-1  Real   ABC-9  Forged
  ABC-2  Red  [31mtext  and '
  [ "$out" = "$want" ] || fail "listed: $(printf '%s' "$out" | od -c | head -n 20)"
  title=$("$E" task ls demo --json | jq -r '.statuses[0].cards[0].title')
  [ "$title" = "$(printf 'Real\n  ABC-9  Forged')" ] || fail "the JSON changed the title: $title"
}

# A line that is not a team key is named, not sent to Linear.
case_task_ls_names_the_line_of_a_bad_team_key() {
  listed_demo
  printf '%s\n' ABC 'A B' > "$P/demo/teams"
  out=$("$E" task ls demo --json 2>"$TMP/err") && fail "exited zero for a bad team key"
  [ -z "$out" ] || fail "printed on stdout: $out"
  case $(cat "$TMP/err") in *"line 2 of $P/demo/teams"*) ;; *) fail "did not name the line: $(cat "$TMP/err")" ;; esac
  case $(cat "$TMP/err") in *"no Linear team"*) fail "also said there is no team: $(cat "$TMP/err")" ;; esac
  [ "$(curl_count)" = 0 ] || fail "asked Linear: $(curl_calls)"
}

# --- what task ls --json says of each card ----------------------------------

# Each card names its parent by ID and title, whatever the parent's status
# and team: one that is open, and so listed itself, one that is done, and one
# in a team the space does not list. Linear names the parent on the card, so
# the parent need not be in the list. A card with no parent says so.
case_task_ls_json_names_each_cards_parent() {
  listed_demo
  linear_answers \
    "$(detail_page "[$(listed_card ABC-10 'In Progress'),$(listed_card ABC-11 'In Progress' ABC-10),$(listed_card ABC-21 Backlog ABC-20),$(listed_card ABC-31 Backlog XYZ-5)]")" \
    "$(subs_page "[$(sub_issue ABC-11 ABC-10 'In Progress' 2024-01-01T00:00:00.000Z),$(sub_issue ABC-21 ABC-20 Backlog 2024-01-02T00:00:00.000Z),$(sub_issue ABC-31 XYZ-5 Backlog 2024-01-03T00:00:00.000Z)]")" \
    "$(blockers_answer "[$(blocked_node ABC-20),$(blocked_node XYZ-5)]")"
  out=$("$E" task ls demo --json) || fail "task ls --json exited non-zero"
  [ "$(card_in "$out" ABC-10 .parent)" = null ] ||
    fail "a card with no parent has the parent: $(card_in "$out" ABC-10 .parent)"
  [ "$(card_in "$out" ABC-11 '.parent | {id, title}')" = '{"id":"ABC-10","title":"Card ABC-10"}' ] ||
    fail "the parent that is open is: $(card_in "$out" ABC-11 .parent)"
  [ "$(card_in "$out" ABC-21 '.parent | {id, title}')" = '{"id":"ABC-20","title":"Card ABC-20"}' ] ||
    fail "the parent that is done, and so not listed, is: $(card_in "$out" ABC-21 .parent)"
  [ "$(card_in "$out" ABC-31 '.parent | {id, title}')" = '{"id":"XYZ-5","title":"Card XYZ-5"}' ] ||
    fail "the parent in a team the space does not list is: $(card_in "$out" ABC-31 .parent)"
  case $(sent_body 1) in
    *'parent { id identifier title }'*) ;;
    *) fail "the list's question did not ask for each card's parent: $(sent_body 1)" ;;
  esac
}

# A card's place is where it comes among its parent's sub-issues in the order
# they were made, whatever order Linear answers in, and the parent's counts
# take in every sub-issue, whatever its status: ABC-10 has four, of which one
# is done, one canceled and two open. Only a done one counts as done. The
# numbers are there under a parent that is not in the list too, ABC-20. Every
# parent's sub-issues are asked for in one question, and it is paged to the
# end, so that no count stops short. The blockers of ABC-10, the parent of a
# card that has not started, are asked for after them.
case_task_ls_json_gives_each_cards_place_and_its_parents_counts() {
  local ten='{"id":"ABC-10","title":"Card ABC-10","subIssues":4,"done":1}'
  listed_demo
  linear_answers \
    "$(detail_page "[$(listed_card ABC-10 'In Progress'),$(listed_card ABC-12 'In Progress' ABC-10),$(listed_card ABC-14 Backlog ABC-10),$(listed_card ABC-22 'In Review' ABC-20)]")" \
    "$(subs_page "[$(sub_issue ABC-14 ABC-10 Backlog 2024-01-04T00:00:00.000Z),$(sub_issue ABC-22 ABC-20 'In Review' 2024-02-02T00:00:00.000Z),$(sub_issue ABC-11 ABC-10 Done 2024-01-01T00:00:00.000Z)]" true '"subs-1"')" \
    "$(subs_page "[$(sub_issue ABC-13 ABC-10 Canceled 2024-01-03T00:00:00.000Z),$(sub_issue ABC-21 ABC-20 Done 2024-02-01T00:00:00.000Z),$(sub_issue ABC-12 ABC-10 'In Progress' 2024-01-02T00:00:00.000Z)]")" \
    "$(blockers_answer "[$(blocked_node ABC-10)]")"
  out=$("$E" task ls demo --json) || fail "task ls --json exited non-zero"
  [ "$(card_in "$out" ABC-12 '{place, parent}')" = "{\"place\":2,\"parent\":$ten}" ] ||
    fail "the second of ABC-10's four sub-issues says: $(card_in "$out" ABC-12 '{place, parent}')"
  [ "$(card_in "$out" ABC-14 '{place, parent}')" = "{\"place\":4,\"parent\":$ten}" ] ||
    fail "the fourth of ABC-10's four sub-issues says: $(card_in "$out" ABC-14 '{place, parent}')"
  [ "$(card_in "$out" ABC-22 '{place, parent}')" = '{"place":2,"parent":{"id":"ABC-20","title":"Card ABC-20","subIssues":2,"done":1}}' ] ||
    fail "the second sub-issue of a parent that is not listed says: $(card_in "$out" ABC-22 '{place, parent}')"
  [ "$(card_in "$out" ABC-10 '{place, parent}')" = '{"place":null,"parent":null}' ] ||
    fail "a card with no parent says: $(card_in "$out" ABC-10 '{place, parent}')"
  [ "$(curl_count)" = 4 ] ||
    fail "asked Linear $(curl_count) times, not four: the list, two pages of sub-issues and the blockers: $(curl_calls)"
  [ "$(sent_vars 2 | jq -c '.parents')" = '["id-ABC-10","id-ABC-20"]' ] ||
    fail "did not ask for both parents' sub-issues in one question: $(sent_vars 2)"
  case $(sent_vars 3) in
    *'"parents":["id-ABC-10","id-ABC-20"]'*'"after":"subs-1"'*) ;;
    *) fail "the second page of sub-issues did not start where the first ended: $(sent_vars 3)" ;;
  esac
}

# A card whose parent changes while the list is read is not among the
# sub-issues Linear then answers with for the parent the list named. It gets
# no place among them, rather than a wrong one, and the parent's counts are
# the ones Linear gave.
case_task_ls_json_gives_no_place_among_sub_issues_that_lack_the_card() {
  local ten='{"id":"ABC-10","title":"Card ABC-10","subIssues":2,"done":1}'
  listed_demo
  linear_answers \
    "$(detail_page "[$(listed_card ABC-11 Backlog ABC-10),$(listed_card ABC-12 Backlog ABC-10)]")" \
    "$(subs_page "[$(sub_issue ABC-13 ABC-10 Done 2024-01-03T00:00:00.000Z),$(sub_issue ABC-12 ABC-10 Backlog 2024-01-02T00:00:00.000Z)]")" \
    "$(blockers_answer "[$(blocked_node ABC-10)]")"
  out=$("$E" task ls demo --json) || fail "task ls --json exited non-zero"
  [ "$(card_in "$out" ABC-11 '{place, parent}')" = "{\"place\":null,\"parent\":$ten}" ] ||
    fail "the card its parent's sub-issues no longer hold says: $(card_in "$out" ABC-11 '{place, parent}')"
  [ "$(card_in "$out" ABC-12 '{place, parent}')" = "{\"place\":1,\"parent\":$ten}" ] ||
    fail "the card they do hold says: $(card_in "$out" ABC-12 '{place, parent}')"
}

# A card with sub-issues gives how many it has and how many of them are done,
# as children, whether a card of the list names it as its parent or not, so
# that an open card whose sub-issues have all merged can be told from one with
# none: ABC-10, in progress, whose two sub-issues are done, and so not listed,
# has {"subIssues":2,"done":2}, and ABC-2, which has none, null. The list's
# question asks for the first of each card's sub-issues, and the cards that
# have one are asked about with the parents the cards name, in the one
# question about sub-issues. Those sub-issues start no card that no card of
# the list names as its parent: ABC-20, in Backlog, whose two sub-issues are
# done and which ABC-121, in progress, blocks, is still held, as it was
# before a card's own sub-issues were read.
case_task_ls_json_gives_a_cards_own_sub_issue_counts() {
  listed_demo
  linear_answers \
    "$(detail_page "[$(with_sub_issue "$(listed_card ABC-10 'In Progress')" ABC-11),$(listed_card ABC-2 'In Progress'),$(with_sub_issue "$(listed_card ABC-20 Backlog '' related)" ABC-21)]")" \
    "$(subs_page "[$(sub_issue ABC-11 ABC-10 Done 2024-01-01T00:00:00.000Z),$(sub_issue ABC-12 ABC-10 Done 2024-01-02T00:00:00.000Z),$(sub_issue ABC-21 ABC-20 Done 2024-01-03T00:00:00.000Z),$(sub_issue ABC-22 ABC-20 Done 2024-01-04T00:00:00.000Z)]")" \
    "$(blockers_answer "[$(blocked_node ABC-20 '{"ABC-121":"In Progress"}')]")"
  out=$("$E" task ls demo --json) || fail "task ls --json exited non-zero: $out"
  [ "$(card_in "$out" ABC-10 .children)" = '{"subIssues":2,"done":2}' ] ||
    fail "the open card whose sub-issues are all done gives: $(card_in "$out" ABC-10 .children)"
  [ "$(card_in "$out" ABC-2 .children)" = null ] ||
    fail "the card with no sub-issues gives: $(card_in "$out" ABC-2 .children)"
  [ "$(card_in "$out" ABC-20 '{children, held, waitsOn: [.waitsOn[].id]}')" = \
    '{"children":{"subIssues":2,"done":2},"held":true,"waitsOn":["ABC-121"]}' ] ||
    fail "the Backlog card whose sub-issues are all done, which a card in progress blocks, says: $(card_in "$out" ABC-20 '{children, held, waitsOn}')"
  [ "$(curl_count)" = 3 ] ||
    fail "asked Linear $(curl_count) times, not three: the list, the sub-issues and the blockers: $(curl_calls)"
  [ "$(sent_vars 2 | jq -c '.parents')" = '["id-ABC-10","id-ABC-20"]' ] ||
    fail "did not ask for the sub-issues of each card that has one: $(sent_vars 2)"
  case $(sent_body 1) in
    *'children(first: 1) { nodes { id } }'*) ;;
    *) fail "the list's question did not ask for the first of each card's sub-issues: $(sent_body 1)" ;;
  esac
}

# Each card gives the cards that block it, done or not and whatever team
# they are in, each with its ID, title and status. A card that is only
# related to it does not block it. A card no card is related to gives none,
# and Linear is not asked about its blockers.
case_task_ls_json_lists_the_cards_that_block_each_card() {
  listed_demo
  linear_answers \
    "$(detail_page "[$(listed_card ABC-1 Backlog '' related),$(listed_card ABC-2 Backlog),$(listed_card ABC-3 'In Progress' '' related)]")" \
    "$(blockers_answer "[$(blocked_node ABC-3),$(blocked_node ABC-1 '{"ABC-120":"Done","XYZ-7":"In Progress"}')]")"
  out=$("$E" task ls demo --json) || fail "task ls --json exited non-zero"
  [ "$(card_in "$out" ABC-1 .blockedBy)" = "[$(blocker_json ABC-120 Done),$(blocker_json XYZ-7 'In Progress')]" ] ||
    fail "the card a done card and another team's card block is blocked by: $(card_in "$out" ABC-1 .blockedBy)"
  [ "$(card_in "$out" ABC-2 .blockedBy)" = '[]' ] ||
    fail "the card no card is related to is blocked by: $(card_in "$out" ABC-2 .blockedBy)"
  [ "$(card_in "$out" ABC-3 .blockedBy)" = '[]' ] ||
    fail "the card another is only related to is blocked by: $(card_in "$out" ABC-3 .blockedBy)"
  [ "$(curl_count)" = 2 ] ||
    fail "asked Linear $(curl_count) times, not twice: the list, and the blockers: $(curl_calls)"
  [ "$(sent_vars 2 | jq -c '.ids')" = '["id-ABC-1","id-ABC-3"]' ] ||
    fail "asked for the blockers of: $(sent_vars 2)"
  case $(sent_body 2) in
    *'inverseRelations(first: 20, includeArchived: true) { nodes { type issue { identifier title trashed state { name type } } } pageInfo { hasNextPage } }'*) ;;
    *) fail "did not ask for 20 of each card's relations, archived or not, with each blocker's title and status and whether it is in the trash: $(sent_body 2)" ;;
  esac
}

# A card is held when it has not started, in Triage, Backlog or Todo, and a
# card that blocks it, or its parent, is not done: a blocker in progress
# holds it, and so does a canceled one, and a done one does not. It waits on
# the blockers that are not done, its own and then its parent's. A card that
# has started, as one in progress, is never held, whatever blocks it. The
# parent of a card that has not started is asked about once, however many of
# its sub-issues are listed, and the parent of any other card is not.
case_task_ls_json_says_which_cards_are_held() {
  local open='{"ABC-121":"In Progress"}'
  listed_demo
  linear_answers \
    "$(detail_page "[$(listed_card ABC-1 Todo '' related),$(listed_card ABC-2 Todo '' related),$(listed_card ABC-3 Todo ABC-100),$(listed_card ABC-4 Todo '' related),$(listed_card ABC-5 Backlog '' related),$(listed_card ABC-6 'In Progress' '' related),$(listed_card ABC-7 Todo ABC-100 related),$(listed_card ABC-8 'In Progress' ABC-200),$(listed_card ABC-9 Triage '' related),$(listed_card ABC-10 Backlog ABC-300),$(listed_card ABC-11 Backlog '' related)]")" \
    "$(subs_page "[$(sub_issue ABC-3 ABC-100 Todo 2024-01-01T00:00:00.000Z),$(sub_issue ABC-7 ABC-100 Todo 2024-01-02T00:00:00.000Z),$(sub_issue ABC-8 ABC-200 'In Progress' 2024-01-03T00:00:00.000Z),$(sub_issue ABC-10 ABC-300 Backlog 2024-01-04T00:00:00.000Z)]")" \
    "$(blockers_answer "[$(blocked_node ABC-1 '{"ABC-121":"In Progress","ABC-120":"Done"}'),$(blocked_node ABC-2 '{"ABC-130":"Canceled"}'),$(blocked_node ABC-4 '{"ABC-120":"Done"}'),$(blocked_node ABC-5 "$open"),$(blocked_node ABC-6 "$open"),$(blocked_node ABC-7 "$open"),$(blocked_node ABC-9 '{"ABC-130":"Canceled","ABC-120":"Done"}'),$(blocked_node ABC-11 '{"ABC-120":"Done"}'),$(blocked_node ABC-100 '{"ABC-90":"In Review","ABC-91":"Done"}'),$(blocked_node ABC-300 '{"ABC-92":"In Progress"}')]")"
  out=$("$E" task ls demo --json) || fail "task ls --json exited non-zero"
  [ "$(held_in "$out" ABC-1)" = '{"held":true,"waitsOn":["ABC-121"]}' ] ||
    fail "a Todo card with a blocker in progress and a done one says: $(held_in "$out" ABC-1)"
  [ "$(card_in "$out" ABC-1 .waitsOn)" = "[$(blocker_json ABC-121 'In Progress')]" ] ||
    fail "the card it waits on is not given as a blocker is: $(card_in "$out" ABC-1 .waitsOn)"
  [ "$(held_in "$out" ABC-2)" = '{"held":true,"waitsOn":["ABC-130"]}' ] ||
    fail "a Todo card with a canceled blocker says: $(held_in "$out" ABC-2)"
  [ "$(held_in "$out" ABC-3)" = '{"held":true,"waitsOn":["ABC-90"]}' ] ||
    fail "a Todo card whose parent has a blocker in review says: $(held_in "$out" ABC-3)"
  [ "$(card_in "$out" ABC-3 .blockedBy)" = '[]' ] ||
    fail "its parent's blockers are given as its own: $(card_in "$out" ABC-3 .blockedBy)"
  [ "$(held_in "$out" ABC-4)" = '{"held":false,"waitsOn":[]}' ] ||
    fail "a Todo card whose blockers are all done says: $(held_in "$out" ABC-4)"
  [ "$(held_in "$out" ABC-5)" = '{"held":true,"waitsOn":["ABC-121"]}' ] ||
    fail "a Backlog card with a blocker in progress says: $(held_in "$out" ABC-5)"
  [ "$(held_in "$out" ABC-9)" = '{"held":true,"waitsOn":["ABC-130"]}' ] ||
    fail "a Triage card with a canceled blocker and a done one says: $(held_in "$out" ABC-9)"
  [ "$(held_in "$out" ABC-10)" = '{"held":true,"waitsOn":["ABC-92"]}' ] ||
    fail "a Backlog card whose parent has a blocker in progress says: $(held_in "$out" ABC-10)"
  [ "$(card_in "$out" ABC-10 .blockedBy)" = '[]' ] ||
    fail "the Backlog card's parent's blockers are given as its own: $(card_in "$out" ABC-10 .blockedBy)"
  [ "$(held_in "$out" ABC-11)" = '{"held":false,"waitsOn":[]}' ] ||
    fail "a Backlog card whose blockers are all done says: $(held_in "$out" ABC-11)"
  [ "$(held_in "$out" ABC-6)" = '{"held":false,"waitsOn":[]}' ] ||
    fail "a card in progress with a blocker in progress says: $(held_in "$out" ABC-6)"
  [ "$(card_in "$out" ABC-6 .blockedBy)" = "[$(blocker_json ABC-121 'In Progress')]" ] ||
    fail "a card in progress does not give the card that blocks it: $(card_in "$out" ABC-6 .blockedBy)"
  [ "$(held_in "$out" ABC-7)" = '{"held":true,"waitsOn":["ABC-121","ABC-90"]}' ] ||
    fail "a Todo card with a blocker of its own and one of its parent's says: $(held_in "$out" ABC-7)"
  [ "$(held_in "$out" ABC-8)" = '{"held":false,"waitsOn":[]}' ] ||
    fail "a card in progress under a parent says: $(held_in "$out" ABC-8)"
  [ "$(sent_vars 3 | jq -c '.ids')" = '["id-ABC-1","id-ABC-100","id-ABC-11","id-ABC-2","id-ABC-300","id-ABC-4","id-ABC-5","id-ABC-6","id-ABC-7","id-ABC-9"]' ] ||
    fail "asked for the blockers of: $(sent_vars 3)"
}

# Archiving a card archives its relations with it, and Linear leaves an
# archived relation out of a list that does not ask for archived ones
# (linear_hides_archived). `task ls --json` asks for them, where it looks
# whether any card is related to a card and where it reads the cards that
# block it, so that it holds a card as `task start` does: ABC-2, whose one
# relation the list sees is archived, is held by ABC-130, canceled and
# archived, and ABC-1 gives ABC-120, done and archived, among the cards that
# block it. A card in Linear's trash has been deleted, and blocks nothing:
# ABC-1 does not give ABC-140, and ABC-4, which ABC-140 alone blocks, is not
# held. Each question costs no more than Linear lets one cost. Before this
# change Linear left the archived relations out, and ABC-2 was not held,
# though `task start` held it.
case_task_ls_json_holds_a_card_on_an_archived_blocker_as_task_start_does() {
  local list cost n
  listed_demo
  list=$(detail_page "[$(listed_card ABC-1 Todo '' related),$(listed_card ABC-2 Todo '' related),$(listed_card ABC-4 Todo '' related)]" |
    jq -c '.data.issues.nodes[1].inverseRelations.nodes[0].archivedAt = "2026-12-08T13:42:00.000Z"')
  linear_answers "$list" \
    "$(trashed_in "$(archived_in "$(blockers_answer "[$(blocked_node ABC-1 '{"ABC-120":"Done","ABC-140":"Todo"}'),$(blocked_node ABC-2 '{"ABC-130":"Canceled"}'),$(blocked_node ABC-4 '{"ABC-140":"Todo"}')]")" \
      ABC-120 ABC-130)" ABC-140)"
  linear_hides_archived
  out=$("$E" task ls demo --json) || fail "task ls --json exited non-zero"
  [ "$(held_in "$out" ABC-2)" = '{"held":true,"waitsOn":["ABC-130"]}' ] ||
    fail "a Todo card a canceled, archived card blocks says: $(held_in "$out" ABC-2)"
  [ "$(card_in "$out" ABC-1 .blockedBy)" = "[$(blocker_json ABC-120 Done)]" ] ||
    fail "the card a done, archived card and a deleted one block is blocked by: $(card_in "$out" ABC-1 .blockedBy)"
  [ "$(held_in "$out" ABC-4)" = '{"held":false,"waitsOn":[]}' ] ||
    fail "a Todo card a deleted card alone blocks says: $(held_in "$out" ABC-4)"
  [ "$(sent_vars 2 | jq -c '.ids')" = '["id-ABC-1","id-ABC-2","id-ABC-4"]' ] ||
    fail "did not ask for the blockers of each card, the one whose relation is archived among them: $(sent_vars 2)"
  for n in 1 2; do
    cost=$(sent_body "$n" | question_cost) || fail "could not count what question $n costs: $(sent_body "$n")"
    [ "${cost:-10001}" -le 10000 ] || fail "question $n costs $cost points, more than the 10,000 Linear lets one cost"
  done
}

# A slice that needs two slices before it, as `linear slices` records, is
# blocked by both: ABC-13, the third of ABC-10's slices, by ABC-11, in
# progress, and ABC-12, in Todo. It keeps its place among its parent's
# slices, is held, and waits on both, in the order Linear gives them. ABC-12,
# an independent slice that no card blocks, has its place and is not held.
case_task_ls_json_holds_a_slice_by_each_sibling_slice_it_needs() {
  local ten='{"id":"ABC-10","title":"Card ABC-10","subIssues":3,"done":0}'
  listed_demo
  linear_answers \
    "$(detail_page "[$(listed_card ABC-11 'In Progress' ABC-10),$(listed_card ABC-12 Todo ABC-10),$(listed_card ABC-13 Todo ABC-10 related)]")" \
    "$(subs_page "[$(sub_issue ABC-13 ABC-10 Todo 2024-01-03T00:00:00.000Z),$(sub_issue ABC-11 ABC-10 'In Progress' 2024-01-01T00:00:00.000Z),$(sub_issue ABC-12 ABC-10 Todo 2024-01-02T00:00:00.000Z)]")" \
    "$(blockers_answer "[$(blocked_node ABC-13 '{"ABC-11":"In Progress","ABC-12":"Todo"}'),$(blocked_node ABC-10)]")"
  out=$("$E" task ls demo --json) || fail "task ls --json exited non-zero: $out"
  [ "$(card_in "$out" ABC-13 '{place, parent, held, waitsOn: [.waitsOn[].id]}')" = \
    "{\"place\":3,\"parent\":$ten,\"held\":true,\"waitsOn\":[\"ABC-11\",\"ABC-12\"]}" ] ||
    fail "the slice two sibling slices block says: $(card_in "$out" ABC-13 '{place, parent, held, waitsOn}')"
  [ "$(card_in "$out" ABC-13 .waitsOn)" = "[$(blocker_json ABC-11 'In Progress'),$(blocker_json ABC-12 Todo)]" ] ||
    fail "the slices it waits on are not given as blockers are: $(card_in "$out" ABC-13 .waitsOn)"
  [ "$(card_in "$out" ABC-12 '{place, held, waitsOn}')" = '{"place":2,"held":false,"waitsOn":[]}' ] ||
    fail "the independent slice says: $(card_in "$out" ABC-12 '{place, held, waitsOn}')"
}

# What task ls --json, whose output is $1, says of whether the card $2 waits
# to start, and of what holds it.
waits_in() { card_in "$1" "$2" '{waits, held, waitsOn: [.waitsOn[].id]}'; }

# A card waits to start when it is approved and not started. In a team with
# no map that is a card in a not-started status, so ABC-1, in Todo, waits,
# and the cards in Backlog do not, whatever the store holds of them and
# though another team has a map. A card that has not started is held all the
# same while a card that blocks it, or its parent, is not done: ABC-2, ABC-4,
# ABC-5 and ABC-100, in Backlog, are held, and do not wait, and the parent of
# ABC-201 and ABC-202, in Backlog, is asked about. In a team with a map, the
# status does not tell: with ABC mapping written-up to Todo and approved to
# leave, ABC-1, written up and not approved, does not wait, and is held by
# the card that blocks it, as it has not started, while the cards in Backlog
# wait by what the store holds of them. ABC-2 and ABC-3, whose approval is
# recorded, wait, and ABC-2 is held by the card that blocks it. ABC-4, whose
# start is recorded too, waits no more, and is not held. A slice waits as
# the card it was sliced from is approved: ABC-5 waits, held by the card that
# blocks its parent, whose blockers are asked for, and ABC-202 waits, while
# ABC-201, whose start is recorded, does not. A sliced card waits until one
# of its slices has started: ABC-100 waits, and ABC-200 does not, and is not
# held.
case_task_ls_json_says_which_cards_wait_to_start() {
  local card open='{"ABC-121":"In Progress"}' cards subs blockers
  listed_demo
  cards="[$(listed_card ABC-1 Todo '' related),$(listed_card ABC-2 Backlog '' related),$(listed_card ABC-3 Backlog),$(listed_card ABC-4 Backlog '' related),$(listed_card ABC-5 Backlog ABC-100),$(listed_card ABC-100 Backlog '' related),$(listed_card ABC-200 Backlog),$(listed_card ABC-201 Backlog ABC-200),$(listed_card ABC-202 Backlog ABC-200)]"
  subs="[$(sub_issue ABC-5 ABC-100 Backlog 2024-01-01T00:00:00.000Z),$(sub_issue ABC-201 ABC-200 Backlog 2024-01-02T00:00:00.000Z),$(sub_issue ABC-202 ABC-200 Backlog 2024-01-03T00:00:00.000Z)]"
  blockers="[$(blocked_node ABC-1 "$open"),$(blocked_node ABC-2 "$open"),$(blocked_node ABC-4 "$open"),$(blocked_node ABC-100 '{"ABC-90":"In Review"}'),$(blocked_node ABC-200)]"
  for card in ABC-2 ABC-3 ABC-4 ABC-100 ABC-200; do approval_recorded "$card"; done
  start_recorded ABC-4
  start_recorded ABC-201
  team_map XYZ written-up Todo approved leave
  rm -f "$TMP/linear/count" "$TMP/curl-calls.log" "$TMP/curl-stdin.log"
  linear_answers "$(detail_page "$cards")" "$(subs_page "$subs")" "$(blockers_answer "$blockers")"
  out=$("$E" task ls demo --json) || fail "task ls --json exited non-zero with another team's map"
  [ "$(waits_in "$out" ABC-1)" = '{"waits":true,"held":true,"waitsOn":["ABC-121"]}' ] ||
    fail "a Todo card of a team with no map says: $(waits_in "$out" ABC-1)"
  for card in ABC-2 ABC-4; do
    [ "$(waits_in "$out" "$card")" = '{"waits":false,"held":true,"waitsOn":["ABC-121"]}' ] ||
      fail "the Backlog card $card of a team with no map, with a blocker in progress, says: $(waits_in "$out" "$card")"
  done
  for card in ABC-5 ABC-100; do
    [ "$(waits_in "$out" "$card")" = '{"waits":false,"held":true,"waitsOn":["ABC-90"]}' ] ||
      fail "the Backlog card $card of a team with no map, held by ABC-100's blocker, says: $(waits_in "$out" "$card")"
  done
  for card in ABC-3 ABC-200 ABC-201 ABC-202; do
    [ "$(waits_in "$out" "$card")" = '{"waits":false,"held":false,"waitsOn":[]}' ] ||
      fail "the Backlog card $card of a team with no map, which no open card blocks, says: $(waits_in "$out" "$card")"
  done
  [ "$(sent_vars 3 | jq -c '.ids')" = '["id-ABC-1","id-ABC-100","id-ABC-2","id-ABC-200","id-ABC-4"]' ] ||
    fail "with no map for the team, asked for the blockers of: $(sent_vars 3)"
  team_map ABC written-up Todo approved leave
  rm -f "$TMP/linear/count" "$TMP/curl-calls.log" "$TMP/curl-stdin.log"
  linear_answers "$(detail_page "$cards")" "$(subs_page "$subs")" "$(blockers_answer "$blockers")"
  out=$("$E" task ls demo --json) || fail "task ls --json exited non-zero with the team's map"
  [ "$(waits_in "$out" ABC-1)" = '{"waits":false,"held":true,"waitsOn":["ABC-121"]}' ] ||
    fail "a Todo card with no approval recorded says: $(waits_in "$out" ABC-1)"
  [ "$(card_in "$out" ABC-1 .blockedBy)" = "[$(blocker_json ABC-121 'In Progress')]" ] ||
    fail "a card that does not wait does not give the card that blocks it: $(card_in "$out" ABC-1 .blockedBy)"
  [ "$(waits_in "$out" ABC-2)" = '{"waits":true,"held":true,"waitsOn":["ABC-121"]}' ] ||
    fail "an approved Backlog card with a blocker in progress says: $(waits_in "$out" ABC-2)"
  [ "$(waits_in "$out" ABC-3)" = '{"waits":true,"held":false,"waitsOn":[]}' ] ||
    fail "an approved Backlog card nothing blocks says: $(waits_in "$out" ABC-3)"
  [ "$(waits_in "$out" ABC-4)" = '{"waits":false,"held":false,"waitsOn":[]}' ] ||
    fail "a card whose start is recorded says: $(waits_in "$out" ABC-4)"
  [ "$(waits_in "$out" ABC-5)" = '{"waits":true,"held":true,"waitsOn":["ABC-90"]}' ] ||
    fail "a slice of an approved card whose parent a card blocks says: $(waits_in "$out" ABC-5)"
  [ "$(waits_in "$out" ABC-100)" = '{"waits":true,"held":true,"waitsOn":["ABC-90"]}' ] ||
    fail "an approved sliced card none of whose slices has started says: $(waits_in "$out" ABC-100)"
  [ "$(waits_in "$out" ABC-200)" = '{"waits":false,"held":false,"waitsOn":[]}' ] ||
    fail "an approved sliced card one of whose slices has started says: $(waits_in "$out" ABC-200)"
  [ "$(waits_in "$out" ABC-201)" = '{"waits":false,"held":false,"waitsOn":[]}' ] ||
    fail "a slice whose start is recorded says: $(waits_in "$out" ABC-201)"
  [ "$(waits_in "$out" ABC-202)" = '{"waits":true,"held":false,"waitsOn":[]}' ] ||
    fail "a slice of an approved card that has not started says: $(waits_in "$out" ABC-202)"
  [ "$(sent_vars 3 | jq -c '.ids')" = '["id-ABC-1","id-ABC-100","id-ABC-2","id-ABC-200","id-ABC-4"]' ] ||
    fail "with the team's map, asked for the blockers of: $(sent_vars 3)"
  [ "$(curl_count)" = 3 ] || fail "asked Linear $(curl_count) times, not three: the list, the sub-issues and the blockers: $(curl_calls)"
}

# With ABC mapping merged to Ready to Deploy, a card of ABC's that blocks
# another is done once its merge is recorded, wherever the map has put it:
# ABC-1, blocked by ABC-121 in Ready to Deploy with its merge recorded, waits
# and is not held, while ABC-2 is held by ABC-122, in Ready to Deploy with no
# merge recorded. A recorded merge of a card of a team with no map frees
# nothing: ABC-3 is held by XYZ-7, in In Review, whatever the store holds of
# it.
case_task_ls_json_holds_no_card_for_a_mapped_blockers_recorded_merge() {
  local card cards blockers
  listed_demo
  cards="[$(listed_card ABC-1 Backlog '' related),$(listed_card ABC-2 Backlog '' related),$(listed_card ABC-3 Backlog '' related)]"
  blockers="[$(blocked_node ABC-1 '{"ABC-121":"Ready to Deploy"}'),$(blocked_node ABC-2 '{"ABC-122":"Ready to Deploy"}'),$(blocked_node ABC-3 '{"XYZ-7":"In Review"}')]"
  team_map ABC merged 'Ready to Deploy'
  for card in ABC-1 ABC-2 ABC-3; do approval_recorded "$card"; done
  merged_in_store ABC-121
  merged_in_store XYZ-7
  rm -f "$TMP/linear/count" "$TMP/curl-calls.log" "$TMP/curl-stdin.log"
  linear_answers "$(detail_page "$cards")" "$(blockers_answer "$blockers")"
  out=$("$E" task ls demo --json) || fail "task ls --json exited non-zero: $out"
  [ "$(waits_in "$out" ABC-1)" = '{"waits":true,"held":false,"waitsOn":[]}' ] ||
    fail "a card whose blocker's merge is recorded says: $(waits_in "$out" ABC-1)"
  [ "$(waits_in "$out" ABC-2)" = '{"waits":true,"held":true,"waitsOn":["ABC-122"]}' ] ||
    fail "a card whose blocker has no merge recorded says: $(waits_in "$out" ABC-2)"
  [ "$(waits_in "$out" ABC-3)" = '{"waits":true,"held":true,"waitsOn":["XYZ-7"]}' ] ||
    fail "a card whose blocker is of a team with no map says: $(waits_in "$out" ABC-3)"
  [ "$(curl_count)" = 2 ] || fail "asked Linear $(curl_count) times, not two: the list and the blockers: $(curl_calls)"
}

# The answers to the three questions of task ls --json that hold the very
# relations an answer to task start's question holds ($1, from
# blocked_card_answer, for ABC-122 in Todo under ABC-100), so that both
# commands are given the same blockers. Each blocker gets a title, which the
# blockers' question reads and task start's does not.
same_blockers_listed() {
  linear_answers \
    "$(detail_page "[$(listed_card ABC-122 Todo ABC-100 related)]")" \
    "$(subs_page "[$(sub_issue ABC-122 ABC-100 Todo 2024-01-01T00:00:00.000Z)]")" \
    "$(printf '%s' "$1" | jq -c 'def titled: .nodes |= map(.issue.title = "A card");
        .data.issues.nodes[0] as $card
        | {data: {issues: {nodes: [
            {id: "id-ABC-122", inverseRelations: ($card.inverseRelations | titled)},
            {id: "id-ABC-100", inverseRelations: ($card.parent.inverseRelations | titled)}]}}}')"
}

# task start and task ls --json hold a card by one rule. Given the same
# blockers, of the card and of its parent, the card task start holds is the
# one task ls marks held, waiting on the cards task start names. And the card
# task start starts, with every blocker done, is not marked held.
case_task_ls_json_holds_the_card_task_start_holds() {
  local answer named
  answer=$(blocked_card_answer ABC-122 'Insert task here' feat Todo '{"ABC-121":"In Progress","ABC-120":"Done"}' \
    ABC-100 '{"ABC-90":"Canceled","ABC-91":"Done"}')
  card_asked "$answer"
  space_team_made demo ABC
  "$E" task start demo ABC-122 >/dev/null 2>"$TMP/err" && fail "task start started a card that is blocked"
  grep -q 'ABC-122 is held' "$TMP/err" || fail "task start did not hold the card: $(cat "$TMP/err")"
  named=$(sed -n 's/^  blocker   \([A-Z]*-[0-9]*\),.*/\1/p' "$TMP/err" | tr '\n' ' ')
  [ "$named" = 'ABC-121 ABC-90 ' ] || fail "task start named the blockers: $named"
  rm -f "$TMP/linear/count"
  same_blockers_listed "$answer"
  out=$("$E" task ls demo --json) || fail "task ls --json exited non-zero"
  [ "$(held_in "$out" ABC-122)" = '{"held":true,"waitsOn":["ABC-121","ABC-90"]}' ] ||
    fail "task ls --json says of the card task start holds: $(held_in "$out" ABC-122)"
  # The same cards block it and its parent, and now every one is done.
  answer=$(blocked_card_answer ABC-122 'Insert task here' feat Todo '{"ABC-121":"Done","ABC-120":"Done"}' \
    ABC-100 '{"ABC-90":"Done","ABC-91":"Done"}')
  rm -f "$TMP/linear/count"
  linear_answers "$answer" "$(move_answer ABC-122 Todo)" "$(moved_answer 'In Progress')"
  "$E" task start demo ABC-122 >/dev/null 2>"$TMP/err" ||
    fail "task start held a card whose blockers are all done: $(cat "$TMP/err")"
  rm -f "$TMP/linear/count"
  same_blockers_listed "$answer"
  out=$("$E" task ls demo --json) || fail "task ls --json exited non-zero"
  [ "$(held_in "$out" ABC-122)" = '{"held":false,"waitsOn":[]}' ] ||
    fail "task ls --json says of the card task start starts: $(held_in "$out" ABC-122)"
}

# A sliced card and two of its slices, as the three questions answer: ABC-10,
# in progress, was cut into ABC-11, which is done, ABC-12, in progress and
# blocked by ABC-11, and ABC-13, in Todo and blocked by ABC-12, which mac-b
# released in Linear once it was approved.
sliced_card_answers() {
  linear_answers \
    "$(detail_page "[$(listed_card ABC-10 'In Progress'),$(listed_card ABC-12 'In Progress' ABC-10 related),$(attached "$(listed_card ABC-13 Todo ABC-10 related)" ABC-13 'ocnus: released by mac-b' 'breakdown done, then start')]")" \
    "$(subs_page "[$(sub_issue ABC-13 ABC-10 Todo 2024-01-03T00:00:00.000Z),$(sub_issue ABC-12 ABC-10 'In Progress' 2024-01-02T00:00:00.000Z),$(sub_issue ABC-11 ABC-10 Done 2024-01-01T00:00:00.000Z)]")" \
    "$(blockers_answer "[$(blocked_node ABC-10),$(blocked_node ABC-12 '{"ABC-11":"Done"}'),$(blocked_node ABC-13 '{"ABC-12":"In Progress"}')]")"
}
# What task ls --json prints for them, the whole document. Every key it gives
# for a card is in it, so the README is checked against it below.
SLICED_WANT='{"space":"demo","teams":["ABC"],"machine":null,"statuses":[{"name":"Triage","type":"triage","cards":[]},{"name":"Backlog","type":"backlog","cards":[]},{"name":"Todo","type":"unstarted","cards":[{"id":"ABC-13","title":"Card ABC-13","url":"https://linear.app/x/issue/ABC-13","parent":{"id":"ABC-10","title":"Card ABC-10","subIssues":3,"done":1},"place":3,"children":null,"blockedBy":[{"id":"ABC-12","title":"Card ABC-12","status":{"name":"In Progress","type":"started"}}],"blockersCut":false,"waits":true,"held":true,"waitsOn":[{"id":"ABC-12","title":"Card ABC-12","status":{"name":"In Progress","type":"started"}}],"holder":{"machine":"mac-b","released":true,"at":"2026-12-08T14:02:11.000Z","step":"breakdown"},"stack":null}]},{"name":"In Progress","type":"started","cards":[{"id":"ABC-10","title":"Card ABC-10","url":"https://linear.app/x/issue/ABC-10","parent":null,"place":null,"children":{"subIssues":3,"done":1},"blockedBy":[],"blockersCut":false,"waits":false,"held":false,"waitsOn":[],"holder":null,"stack":null},{"id":"ABC-12","title":"Card ABC-12","url":"https://linear.app/x/issue/ABC-12","parent":{"id":"ABC-10","title":"Card ABC-10","subIssues":3,"done":1},"place":2,"children":null,"blockedBy":[{"id":"ABC-11","title":"Card ABC-11","status":{"name":"Done","type":"completed"}}],"blockersCut":false,"waits":false,"held":false,"waitsOn":[],"holder":null,"stack":null}]},{"name":"In Review","type":"started","cards":[]}]}'

# The whole document for a card with a parent and a blocker, keys in order,
# on one line: the ID, title and URL first, then the rest.
case_task_ls_json_gives_a_sliced_card_whole() {
  listed_demo; sliced_card_answers
  out=$("$E" task ls demo --json) || fail "task ls --json exited non-zero"
  [ "$out" = "$SLICED_WANT" ] || fail "the JSON is: $out"
  [ "$(curl_count)" = 3 ] ||
    fail "asked Linear $(curl_count) times, not three: the list, the sub-issues and the blockers: $(curl_calls)"
}

# With stacking on, a slice whose slice below has handed off from its
# review step to its pull request in the space is not held, as task start
# would start it, though the slice below still blocks it in Linear: blockedBy
# names the slice below, and waitsOn does not. That hand-off in another
# space, or stacking off, leaves it held.
case_task_ls_json_frees_a_slice_that_would_start_stacked() {
  local reviewed='step: review
status: done
next: pr
summary: Every Done when item is met.'
  listed_demo
  space_made other
  "$E" stack on >/dev/null || fail "could not turn stacking on"
  printf '%s\n' "$reviewed" | "$E" task handoff other ABC-12 >/dev/null || fail "could not record the hand-off in other"
  sliced_card_answers
  out=$("$E" task ls demo --json) || fail "task ls --json exited non-zero"
  [ "$(held_in "$out" ABC-13)" = '{"held":true,"waitsOn":["ABC-12"]}' ] ||
    fail "with the slice below past its review step in another space, it says: $(held_in "$out" ABC-13)"
  printf '%s\n' "$reviewed" | "$E" task handoff demo ABC-12 >/dev/null || fail "could not record the hand-off in demo"
  rm -f "$TMP/linear/count"
  sliced_card_answers
  out=$("$E" task ls demo --json) || fail "task ls --json exited non-zero"
  [ "$(held_in "$out" ABC-13)" = '{"held":false,"waitsOn":[]}' ] ||
    fail "with stacking on, the slice above says: $(held_in "$out" ABC-13)"
  [ "$(card_in "$out" ABC-13 '[.blockedBy[].id]')" = '["ABC-12"]' ] ||
    fail "the slice below is no longer named among its blockers: $(card_in "$out" ABC-13)"
  "$E" stack off >/dev/null || fail "could not turn stacking off"
  rm -f "$TMP/linear/count"
  sliced_card_answers
  out=$("$E" task ls demo --json) || fail "task ls --json exited non-zero"
  [ "$(held_in "$out" ABC-13)" = '{"held":true,"waitsOn":["ABC-12"]}' ] ||
    fail "with stacking off, the slice above says: $(held_in "$out" ABC-13)"
}

# With stacking on, the slice below a slice needs every other slice of its
# parent that blocks the slice, so that its branch holds their work: ABC-13,
# blocked by ABC-11, which is done, and by ABC-12, past its review step, is
# not held while ABC-12 needs ABC-11 too, as task start would start it on
# ABC-12, and nothing more is asked of Linear. While ABC-12 does not need
# ABC-11, ABC-13 has no slice below and is held, waiting on ABC-12. And while
# ABC-11 is open and past its review step too, ABC-12, which needs it, is
# still its slice below, and neither holds it.
case_task_ls_json_frees_a_slice_whose_slice_below_needs_its_other_slices() {
  local reviewed='step: review
status: done
next: pr
summary: Every Done when item is met.'
  listed_demo
  "$E" stack on >/dev/null || fail "could not turn stacking on"
  printf '%s\n' "$reviewed" | "$E" task handoff demo ABC-12 >/dev/null || fail "could not record the hand-off in demo"
  two_slices_answers Done '{"ABC-11":"Done"}'
  out=$("$E" task ls demo --json) || fail "task ls --json exited non-zero: $out"
  [ "$(held_in "$out" ABC-13)" = '{"held":false,"waitsOn":[]}' ] ||
    fail "the slice whose slice below needs its other slice says: $(held_in "$out" ABC-13)"
  [ "$(curl_count)" = 3 ] ||
    fail "asked Linear $(curl_count) times, not three: the list, the sub-issues and the blockers: $(curl_calls)"
  rm -f "$TMP/linear/count"
  two_slices_answers Done '{}'
  out=$("$E" task ls demo --json) || fail "task ls --json exited non-zero: $out"
  [ "$(held_in "$out" ABC-13)" = '{"held":true,"waitsOn":["ABC-12"]}' ] ||
    fail "the slice two slices block, neither needing the other, says: $(held_in "$out" ABC-13)"
  printf '%s\n' "$reviewed" | "$E" task handoff demo ABC-11 >/dev/null || fail "could not record ABC-11's hand-off in demo"
  rm -f "$TMP/linear/count"
  two_slices_answers 'In Progress' '{"ABC-11":"In Progress"}'
  out=$("$E" task ls demo --json) || fail "task ls --json exited non-zero: $out"
  [ "$(held_in "$out" ABC-13)" = '{"held":false,"waitsOn":[]}' ] ||
    fail "the slice whose slice below needs its other open slice says: $(held_in "$out" ABC-13)"
}
# The three answers for ABC-10's slices: ABC-11, in the status $1, ABC-12, in
# progress and blocked by the cards $2, as blocked_node takes them, and
# ABC-13, in Todo and blocked by ABC-11 and ABC-12.
two_slices_answers() {
  local open='' by
  [ "$1" = Done ] || open="$(listed_card ABC-11 "$1" ABC-10),"
  by=$(jq -cn --arg now "$1" '{"ABC-11": $now, "ABC-12": "In Progress"}')
  linear_answers \
    "$(detail_page "[$(listed_card ABC-10 'In Progress'),$open$(listed_card ABC-12 'In Progress' ABC-10 related),$(listed_card ABC-13 Todo ABC-10 related)]")" \
    "$(subs_page "[$(sub_issue ABC-13 ABC-10 Todo 2024-01-03T00:00:00.000Z),$(sub_issue ABC-12 ABC-10 'In Progress' 2024-01-02T00:00:00.000Z),$(sub_issue ABC-11 ABC-10 "$1" 2024-01-01T00:00:00.000Z)]")" \
    "$(blockers_answer "[$(blocked_node ABC-10),$(blocked_node ABC-12 "$2"),$(blocked_node ABC-13 "$by")]")"
}

# The plain list is as it was, for cards with parents and blockers too: it
# says nothing of them, and asks Linear for the list alone.
case_task_ls_plain_asks_for_the_list_alone() {
  listed_demo; sliced_card_answers
  out=$("$E" task ls demo) || fail "task ls exited non-zero"
  want='Triage (0)
Backlog (0)
Todo (1)
  ABC-13  Card ABC-13
In Progress (2)
  ABC-10  Card ABC-10
  ABC-12  Card ABC-12
In Review (0)'
  [ "$out" = "$want" ] || fail "listed: $out"
  [ "$(curl_count)" = 1 ] || fail "asked Linear $(curl_count) times, not once: $(curl_calls)"
}

# A card with more relations than were read may have a blocker among the
# rest, so it says its blockers may not be all of them, and gives the ones
# that were read. So does a not-started card whose parent has more, since a
# blocker of the parent's holds it, and a card Linear's answer left out, whose
# blockers were not read at all. No other card says so: not a card in
# progress under that parent, which the parent's blockers do not hold.
case_task_ls_json_says_when_a_cards_blockers_may_not_be_all() {
  listed_demo
  linear_answers \
    "$(detail_page "[$(listed_card ABC-1 Backlog '' related),$(listed_card ABC-2 Todo ABC-100),$(listed_card ABC-3 'In Progress' ABC-100),$(listed_card ABC-4 Todo '' related),$(listed_card ABC-5 Backlog '' related)]")" \
    "$(subs_page "[$(sub_issue ABC-2 ABC-100 Todo 2024-01-01T00:00:00.000Z),$(sub_issue ABC-3 ABC-100 'In Progress' 2024-01-02T00:00:00.000Z)]")" \
    "$(blockers_answer "[$(blocked_node ABC-1 '{"ABC-120":"Done"}' cut),$(blocked_node ABC-100 '{"ABC-90":"Done"}' cut),$(blocked_node ABC-4 '{"ABC-120":"Done"}')]")"
  out=$("$E" task ls demo --json) || fail "task ls --json exited non-zero"
  [ "$(card_in "$out" ABC-1 '{blockersCut, blockedBy: [.blockedBy[].id]}')" = '{"blockersCut":true,"blockedBy":["ABC-120"]}' ] ||
    fail "a card with more relations than were read says: $(card_in "$out" ABC-1 '{blockersCut, blockedBy}')"
  [ "$(card_in "$out" ABC-2 '{blockersCut, held}')" = '{"blockersCut":true,"held":false}' ] ||
    fail "a Todo card whose parent has more relations than were read says: $(card_in "$out" ABC-2 '{blockersCut, held}')"
  [ "$(card_in "$out" ABC-3 .blockersCut)" = false ] ||
    fail "a card in progress under that parent says its blockers may not be all: $(card_in "$out" ABC-3)"
  [ "$(card_in "$out" ABC-4 .blockersCut)" = false ] ||
    fail "a card whose relations were all read says its blockers may not be all: $(card_in "$out" ABC-4)"
  [ "$(card_in "$out" ABC-5 '{blockersCut, blockedBy}')" = '{"blockersCut":true,"blockedBy":[]}' ] ||
    fail "a card Linear's answer left out says: $(card_in "$out" ABC-5 '{blockersCut, blockedBy}')"
}

# Linear saying it has more sub-issues but not where they start is not the
# end of them. A place or a count from what came would pass a part for the
# whole, so nothing is printed.
case_task_ls_json_fails_when_linear_has_more_sub_issues_and_no_cursor() {
  listed_demo
  linear_answers \
    "$(detail_page "[$(listed_card ABC-11 Backlog ABC-10)]")" \
    "$(subs_page "[$(sub_issue ABC-11 ABC-10 Backlog 2024-01-01T00:00:00.000Z)]" true null)" \
    "$(subs_page "[$(sub_issue ABC-12 ABC-10 Backlog 2024-01-02T00:00:00.000Z)]")"
  out=$("$E" task ls demo --json 2>"$TMP/err") && fail "exited zero with the rest of the sub-issues missing"
  [ -z "$out" ] || fail "printed on stdout: $out"
  case $(cat "$TMP/err") in
    *'more sub-issues but not where the next ones start'*) ;;
    *) fail "did not say the sub-issues would be cut short: $(cat "$TMP/err")" ;;
  esac
  [ "$(curl_count)" = 2 ] || fail "asked Linear $(curl_count) times, not twice: $(curl_calls)"
}

# A program reading --json gets the whole of it or nothing. When a question
# after the list fails, or its answer is not in the form Linear gives, the
# command fails and prints nothing, rather than a list without what was not
# read.
case_task_ls_json_prints_nothing_when_a_later_question_fails() {
  local list subs
  listed_demo
  list=$(detail_page "[$(listed_card ABC-11 Todo ABC-10 related)]")
  subs=$(subs_page "[$(sub_issue ABC-11 ABC-10 Todo 2024-01-01T00:00:00.000Z)]")
  # Linear answers the sub-issues' question with an error.
  linear_answers "$list" '{"errors":[{"message":"Query too complex","extensions":{"type":"invalid input"}}]}'
  out=$("$E" task ls demo --json 2>"$TMP/err") && fail "exited zero when Linear refused the sub-issues' question"
  [ -z "$out" ] || fail "printed on stdout, with the sub-issues' question refused: $out"
  grep -q 'Query too complex' "$TMP/err" || fail "did not pass on what Linear said: $(cat "$TMP/err")"
  # A sub-issue that does not say when it was made has no place.
  rm -f "$TMP/linear/count"
  linear_answers "$list" '{"data":{"issues":{"nodes":[{"identifier":"ABC-11","state":{"type":"unstarted"},"parent":{"id":"id-ABC-10"}}],"pageInfo":{"hasNextPage":false,"endCursor":null}}}}'
  out=$("$E" task ls demo --json 2>"$TMP/err") && fail "exited zero for a sub-issue it cannot read"
  [ -z "$out" ] || fail "printed on stdout, with a sub-issue it cannot read: $out"
  grep -q 'not one ocnus can read' "$TMP/err" || fail "did not say the answer cannot be read: $(cat "$TMP/err")"
  # Linear goes out of reach before the blockers' question.
  rm -f "$TMP/linear/count"
  linear_answers "$list" "$subs"; linear_gone_from 3
  out=$("$E" task ls demo --json 2>"$TMP/err") && fail "exited zero with Linear out of reach for the blockers"
  [ -z "$out" ] || fail "printed on stdout, with Linear out of reach for the blockers: $out"
  grep -q 'could not reach Linear' "$TMP/err" || fail "did not say Linear could not be reached: $(cat "$TMP/err")"
  # A blocker with no status cannot be told done from not done.
  rm -f "$TMP/linear/count" "$TMP/linear/exit-from"
  linear_answers "$list" "$subs" '{"data":{"issues":{"nodes":[{"id":"id-ABC-11","inverseRelations":{"nodes":[{"type":"blocks","issue":{"identifier":"ABC-9","title":"Ninth card"}}],"pageInfo":{"hasNextPage":false}}}]}}}'
  out=$("$E" task ls demo --json 2>"$TMP/err") && fail "exited zero for a blocker it cannot read"
  [ -z "$out" ] || fail "printed on stdout, with a blocker it cannot read: $out"
  grep -q 'not one ocnus can read' "$TMP/err" || fail "did not say the answer cannot be read: $(cat "$TMP/err")"
  # With every question answered in its form, the same list is printed.
  rm -f "$TMP/linear/count"
  linear_answers "$list" "$subs" "$(blockers_answer "[$(blocked_node ABC-11),$(blocked_node ABC-10)]")"
  out=$("$E" task ls demo --json) || fail "task ls --json exited non-zero with every question answered"
  [ "$(card_in "$out" ABC-11 '{place, held}')" = '{"place":1,"held":false}' ] ||
    fail "with every question answered, the card says: $(card_in "$out" ABC-11)"
}

# The blockers are asked for 50 cards at a time, since Linear caps what one
# question may cost: 120 cards with a relation take three questions, each
# asking for as many cards as it names, and every card's blockers are in the
# list.
case_task_ls_json_asks_for_blockers_50_cards_at_a_time() {
  local cards nodes n
  listed_demo
  cards=$(jq -cn --argjson card "$(listed_card ABC-0 Backlog '' related)" \
    '[range(1; 121) | . as $n | $card | .id = "id-ABC-\($n)" | .identifier = "ABC-\($n)" | .title = "Card ABC-\($n)"]')
  # Each of the three answers holds every card, which is more than a real
  # one would, so that whichever cards a question asks about, they are there.
  nodes=$(jq -cn --argjson node "$(blocked_node ABC-0 '{"ABC-900":"In Progress"}')" \
    '[range(1; 121) | . as $n | $node | .id = "id-ABC-\($n)"]')
  linear_answers "$(detail_page "$cards")" "$(blockers_answer "$nodes")"
  out=$("$E" task ls demo --json) || fail "task ls --json exited non-zero"
  [ "$(curl_count)" = 4 ] ||
    fail "asked Linear $(curl_count) times, not four: the list, and the blockers of 50, 50 and 20 cards"
  for n in 2 3 4; do
    case $(sent_vars "$n" | jq -c '[(.ids | length), .first]') in
      '[50,50]') [ "$n" != 4 ] || fail "the last question asked about 50 cards, not the 20 that were left" ;;
      '[20,20]') [ "$n" = 4 ] || fail "question $n asked about 20 cards, not 50" ;;
      *) fail "question $n named and asked for this many cards: $(sent_vars "$n" | jq -c '[(.ids | length), .first]')" ;;
    esac
  done
  [ "$(for n in 2 3 4; do sent_vars "$n" | jq -r '.ids[]'; done | sort -u | grep -c '')" = 120 ] ||
    fail "the three questions did not ask about each of the 120 cards once"
  [ "$(printf '%s' "$out" | jq -c '[.statuses[].cards[] | select(.blockedBy == [] or .blockersCut)] | length')" = 0 ] ||
    fail "a card is without the blocker that was read for it"
}

# Seeing a space's cards, in its file herdr/guide/seeing-a-spaces-cards.md,
# says what --json gives for each card: its bullet names every key a card
# has in the document pinned above, the keys of its parent and of a blocker
# too. The case's copy of the repo has no docs, so it is read where the
# tests are.
case_task_ls_readme_names_every_key_of_a_card() {
  local bullet key
  bullet=$(awk '/^- \*\*/ { on = ($0 ~ /^- \*\*`--json` prints the list/) } on' "$ROOT/herdr/guide/seeing-a-spaces-cards.md")
  [ -n "$bullet" ] || { fail "herdr/guide/seeing-a-spaces-cards.md has no --json bullet"; return; }
  for key in $(printf '%s' "$SLICED_WANT" | jq -r '[.statuses[].cards[] | paths | .[] | strings] | unique | .[]'); do
    case $bullet in
      *"\`$key\`"*) ;;
      *) fail "the --json bullet in herdr/guide/seeing-a-spaces-cards.md does not name the key \`$key\` that a card has" ;;
    esac
  done
  # The keys this checks for are the ones a card has: all twenty-two of them.
  [ "$(printf '%s' "$SLICED_WANT" | jq -c '[.statuses[].cards[] | paths | .[] | strings] | unique')" = '["at","blockedBy","blockersCut","children","done","held","holder","id","machine","name","parent","place","released","stack","status","step","subIssues","title","type","url","waits","waitsOn"]' ] ||
    fail "the pinned document's cards have the keys: $(printf '%s' "$SLICED_WANT" | jq -c '[.statuses[].cards[] | paths | .[] | strings] | unique')"
}

# --- which machine holds each card ------------------------------------------

# Each card says which machine holds it in Linear, from its ocnus attachment
# (linear-holder.sh), and the list names this machine, so that the card list
# can tell the cards another machine holds or has released. On mac-a: ABC-1,
# which mac-b released at its plan; ABC-2, which mac-c holds at its build;
# ABC-3, which mac-a holds itself; ABC-4, with no attachment; ABC-5, whose
# run has ended on mac-b, which holds it for no machine; ABC-6, whose
# attachment is at another card's URL, as once the card moved to another
# team; and ABC-7, whose attachment's title is not one ocnus writes. Only the
# attachment's URL, title, subtitle and time are asked for, never its
# metadata, which carries the card's whole log. `task ls --all --json` gives
# the same in the space's part.
case_task_ls_json_gives_the_machine_that_holds_each_card() {
  local page card cost query
  listed_demo
  machine_named mac-a
  page=$(detail_page "[$(attached "$(listed_card ABC-1 Backlog)" ABC-1 'ocnus: released by mac-b' 'plan done, then breakdown' 2026-12-08T09:30:00.000Z),
    $(attached "$(listed_card ABC-2 'In Progress')" ABC-2 'ocnus: held by mac-c' 'build needs-human'),
    $(attached "$(listed_card ABC-3 'In Progress')" ABC-3 'ocnus: held by mac-a' 'review done, then pr'),
    $(listed_card ABC-4 'In Progress'),
    $(attached "$(listed_card ABC-5 'In Review')" ABC-5 'ocnus: held by mac-b' 'pr done, then merged'),
    $(attached "$(listed_card ABC-6 'In Progress')" ABC-99 'ocnus: held by mac-b' 'build done, then review'),
    $(attached "$(listed_card ABC-7 'In Progress')" ABC-7 'ocnus: lent to mac-b' 'build done, then review')]")
  linear_answers "$page" "$page"
  out=$("$E" task ls demo --json) || fail "task ls --json exited non-zero"
  [ "$(printf '%s' "$out" | jq -c '.machine' 2>&1)" = '"mac-a"' ] || fail "the list does not name this machine mac-a: $out"
  [ "$(card_in "$out" ABC-1 .holder)" = '{"machine":"mac-b","released":true,"at":"2026-12-08T09:30:00.000Z","step":"plan"}' ] ||
    fail "the card mac-b released has the holder: $(card_in "$out" ABC-1 .holder)"
  [ "$(card_in "$out" ABC-2 .holder)" = '{"machine":"mac-c","released":false,"at":"2026-12-08T14:02:11.000Z","step":"build"}' ] ||
    fail "the card mac-c holds has the holder: $(card_in "$out" ABC-2 .holder)"
  [ "$(card_in "$out" ABC-3 .holder)" = '{"machine":"mac-a","released":false,"at":"2026-12-08T14:02:11.000Z","step":"review"}' ] ||
    fail "the card this machine holds has the holder: $(card_in "$out" ABC-3 .holder)"
  for card in ABC-4 ABC-5 ABC-6 ABC-7; do
    [ "$(card_in "$out" "$card" .holder)" = null ] || fail "$card has the holder: $(card_in "$out" "$card" .holder)"
  done
  query=$(sent_body 1 | jq -r '.query' 2>&1)
  case $query in
    *'attachments(first: 1, filter: {url: {startsWith: $holder}}) { nodes { url title subtitle updatedAt } }'*) ;;
    *) fail "the list does not ask for each card's ocnus attachment: $query" ;;
  esac
  case $query in *metadata*) fail "the list asks for the attachments' metadata: $query" ;; esac
  [ "$(sent_vars 1 | jq -r '.holder')" = 'https://ocnus.invalid/card/' ] ||
    fail "the list does not ask for the attachments at ocnus's URL: $(sent_vars 1)"
  cost=$(sent_body 1 | question_cost) || fail "could not count what the list's question costs: $(sent_body 1)"
  [ "${cost:-10001}" -le 10000 ] || fail "the list's question costs $cost points, more than the 10,000 Linear lets one cost"
  [ "$(curl_count)" = 1 ] || fail "asked Linear $(curl_count) times, not once: $(curl_calls)"

  out=$("$E" task ls --all --json) || fail "task ls --all --json exited non-zero"
  [ "$(printf '%s' "$out" | jq -c '.spaces[0] | [.machine, ([.statuses[].cards[] | select(.id == "ABC-2")] | first | .holder.machine)]' 2>&1)" = \
    '["mac-a","mac-c"]' ] || fail "task ls --all --json does not give the space's part the machine and each card's holder: $out"
}

# `task ls <space> --by-machine` lists the open cards under the machine that
# holds each: this machine first, marked as this machine, then the other
# machines by name, then the cards held by no machine, a released card's line
# saying which machine released it. Each held card's line says the step of
# its latest hand-off, and the cards keep the plain list's order. On mac-a:
# ABC-1, which mac-b released at its plan; ABC-2, which mac-c holds at its
# build; ABC-3, which mac-a holds at its review; ABC-4, with no attachment;
# and ABC-5, which mac-b holds at its pr. This machine is listed even when it
# holds no card. With --json it is refused, since --json gives each holder.
case_task_ls_by_machine_lists_the_cards_under_the_machine_that_holds_each() {
  local page want
  listed_demo
  machine_named mac-a
  page=$(detail_page "[$(attached "$(listed_card ABC-1 Backlog)" ABC-1 'ocnus: released by mac-b' 'plan done, then breakdown'),
    $(attached "$(listed_card ABC-2 'In Progress')" ABC-2 'ocnus: held by mac-c' 'build needs-human'),
    $(attached "$(listed_card ABC-3 'In Progress')" ABC-3 'ocnus: held by mac-a' 'review done, then pr'),
    $(listed_card ABC-4 'In Progress'),
    $(attached "$(listed_card ABC-5 'In Review')" ABC-5 'ocnus: held by mac-b' 'pr needs-human')]")
  linear_answers "$page" "$page"
  out=$("$E" task ls demo --by-machine) || fail "task ls --by-machine exited non-zero: $out"
  want='mac-a, this machine (1)
  ABC-3  Card ABC-3  (at review)
mac-b (1)
  ABC-5  Card ABC-5  (at pr)
mac-c (1)
  ABC-2  Card ABC-2  (at build)
Held by no machine (2)
  ABC-1  Card ABC-1  (released by mac-b at plan)
  ABC-4  Card ABC-4'
  [ "$out" = "$want" ] || fail "listed by machine: $out"

  machine_named mac-z
  out=$("$E" task ls demo --by-machine) || fail "task ls --by-machine exited non-zero on mac-z: $out"
  [ "$(printf '%s\n' "$out" | head -n 1)" = 'mac-z, this machine (0)' ] ||
    fail "a machine that holds no card is not listed first: $out"

  rm -f "$TMP/curl-calls.log"
  out=$("$E" task ls demo --by-machine --json 2>&1) && fail "task ls took --by-machine with --json"
  case $out in *'usage: ocnus task ls <space> [--json | --by-machine]'*) ;; *) fail "no usage for --by-machine with --json: $out" ;; esac
  "$E" task ls demo --json --by-machine >/dev/null 2>&1 && fail "task ls took --json with --by-machine"
  [ "$(curl_count)" = 0 ] || fail "asked Linear before refusing --by-machine with --json: $(curl_calls)"
}

# `task ls --all --by-machine` lists every space's open cards together under
# the machine that holds each, each card's line starting with its space, and
# names a space it cannot list with what `task ls` says for it, after the
# cards. It exits 0.
case_task_ls_all_by_machine_lists_every_spaces_cards_under_each_machine() {
  local abc xyz teamless want
  spaces_with_teams demo:ABC other:XYZ teamless
  machine_named mac-a
  abc=$(detail_page "[$(attached "$(listed_card ABC-1 'In Progress')" ABC-1 'ocnus: held by mac-a' 'build done, then review'),
    $(attached "$(listed_card ABC-2 'In Review')" ABC-2 'ocnus: held by mac-b' 'review needs-human')]")
  xyz=$(detail_page "[$(attached "$(listed_card XYZ-1 Backlog)" XYZ-1 'ocnus: held by mac-b' 'plan done, then breakdown'),
    $(listed_card XYZ-2 'In Progress')]")
  linear_team_answers ABC "$abc"
  linear_team_answers XYZ "${xyz//\"ABC\"/\"XYZ\"}"
  teamless=$("$E" task ls teamless 2>&1) && fail "task ls teamless exited zero for a space with no team"
  out=$("$E" task ls --all --by-machine) || fail "task ls --all --by-machine exited non-zero: $out"
  want="mac-a, this machine (1)
  demo  ABC-1  Card ABC-1  (at build)
mac-b (2)
  demo  ABC-2  Card ABC-2  (at review)
  other  XYZ-1  Card XYZ-1  (at plan)
Held by no machine (1)
  other  XYZ-2  Card XYZ-2

Could not list the cards in 'teamless': ${teamless#ocnus: }"
  [ "$out" = "$want" ] || fail "listed every space by machine: $out"
  "$E" task ls --all --by-machine --json >/dev/null 2>&1 && fail "task ls --all took --by-machine with --json"
  return 0
}
