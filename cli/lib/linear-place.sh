# Linear: where a card sits among slices. Sourced by cli/ocnus.
#
# The opened agent shows, under a card's brief, the card it was sliced from
# and every slice of that card, or the card's own slices. They are read here
# from Linear, not written by the model, so that they are always right and
# whole, whatever the brief says.

# Set PLACE_SUBS, PLACE_QUERY and PLACE_TEXT. They are built from READ_SUBS
# and PLAIN_DEF, which linear-read.sh sets, so they are set here when
# linear place runs, not as this file loads, which lets this file load
# alone. linear_place calls it first.
#   place_values
place_values() {
  # A card's sub-issues, as linear place asks for them: each with its title, its
  # status and when it was made, so that they can be put in the order they were
  # made, and whether there are more than were read.
  PLACE_SUBS='children(first: '$READ_SUBS') { nodes { identifier title createdAt state { name type } } pageInfo { hasNextPage } }'
  # The question for linear place: the card, the card it was sliced from with
  # that card's sub-issues, and the card's own sub-issues. A card with no
  # parent has null there.
  PLACE_QUERY='query($team: String!, $number: Float!) {
  issues(first: 1, filter: {team: {key: {eq: $team}}, number: {eq: $number}}) {
    nodes { identifier
      parent { identifier title
        '$PLACE_SUBS' }
      '$PLACE_SUBS' }
  }
}'

  # The place from PLACE_SHAPE, on stdin, in words: each list's line, then a
  # line for each slice, its ID, its status and its title, with → in place of
  # the two spaces it starts with on the card's own; or, for a card with no
  # lists, that it has none. Every field is made plain.
  PLACE_TEXT=$PLAIN_DEF'
  if .lists == [] then "\(.card | plain) is not a slice and has no slices of its own."
  else .lists[]
    | (.line | plain),
      (.slices[] | "\(if .current then "→ " else "  " end)\(.id | plain)  \(.status.name | plain)  \(.title | plain)")
  end'
}

# From the answer to PLACE_QUERY, on stdin, print "none" when Linear has no
# such card, {"more": <ID>} when the card or its parent, the card the ID
# names, has more sub-issues than were asked for, or {"place": <where the
# card sits>}, as linear place --json prints it. Sub-issues come oldest
# first, in the order they were made, which is the order linear slices makes
# a card's slices in, as READ_SHAPE puts them; when each was made is left
# out. A slice's list is every sub-issue of its parent, its own marked
# current, under the line that gives its place among them, from 1, and its
# parent's ID and title; a card's own list is its sub-issues, none of them
# current, under the line that counts them, after the slice's for a slice
# that has slices of its own. A line is made plain, since it is one line;
# the rest of the text comes as Linear gave it. An answer with a card in it
# that is not in this form, or whose parent's sub-issues do not hold the
# card, did not come from Linear. It needs PLAIN_DEF before it.
PLACE_SHAPE='
  def text: if type == "string" then . else error("unreadable") end;
  def list: if (.nodes | type) == "array" then .nodes[] else error("unreadable") end;
  def status: if type == "object" then {name: (.name | text), type: (.type | text)} else error("unreadable") end;
  def subs($card): [.children | list
    | {id: (.identifier | text), title: (.title | text), status: (.state | status),
       current: (.identifier == $card), at: (.createdAt | text)}]
    | sort_by(.at) | map(del(.at));
  if (.issues.nodes | type) != "array" then error("no list of cards")
  elif (.issues.nodes | length) == 0 then "none"
  else .issues.nodes[0]
    | (.identifier | text) as $card
    | if .parent != null and .parent.children.pageInfo.hasNextPage? == true then {more: (.parent.identifier | text | plain)}
      elif .children.pageInfo.hasNextPage? == true then {more: ($card | plain)}
      else
        (if .parent == null then null else {id: (.parent.identifier | text), title: (.parent.title | text)} end) as $parent
        | (if $parent == null then [] else .parent | subs($card) end) as $among
        | ($among | map(.id) | index($card)) as $at
        | if $parent != null and $at == null then error("unreadable") else . end
        | subs(null) as $own
        | {place: {
            card: $card,
            parent: $parent,
            lists: ((if $parent == null then []
                     else [{line: ("Slice \($at + 1) of \($among | length) of \($parent.id) \($parent.title)" | plain),
                            slices: $among}] end)
                    + (if $own == [] then []
                       else [{line: "\($own | length) slice\(if ($own | length) == 1 then "" else "s" end)",
                              slices: $own}] end))}}
      end
  end'

# Print where a card sits among slices, in words, or with --json as one line
# of JSON, for a mod:
#   {"card":"ABC-122","parent":{"id":"ABC-100","title":"Orders"},
#    "lists":[{"line":"Slice 2 of 3 of ABC-100 Orders","slices":[
#      {"id":"ABC-130","title":"…","status":{"name":"Done","type":"completed"},"current":false},
#      {"id":"ABC-122","title":"…","status":{"name":"In Progress","type":"started"},"current":true},
#      {"id":"ABC-124","title":"…","status":{"name":"Todo","type":"unstarted"},"current":false}]}]}
# parent is null for a card with none, and lists has a list for a slice,
# another for a card with slices of its own, and none for a card with
# neither (PLACE_SHAPE). It asks Linear once, and needs only Read
# permission. When it fails it prints nothing on stdout.
#   ocnus linear place <card> [--json]
linear_place() {
  local card=${1:-} json=0 key vars data shape more
  place_values
  [ "$#" -ge 1 ] && [ "$#" -le 2 ] ||
    die "usage: ocnus linear place <card> [--json], like: ocnus linear place ABC-122"
  case ${2:-} in
    --json) json=1 ;;
    '') ;;
    *) die "unknown option for linear place: $2" ;;
  esac
  [[ $card =~ $CARD_RE ]] || die "'$card' is not a card ID like ABC-122."
  card=$(printf '%s' "$card" | tr '[:lower:]' '[:upper:]')
  linear_tools
  key=$(linear_saved_key) || exit 1
  vars=$(jq -cn --arg team "${card%-*}" --arg number "${card##*-}" '{team: $team, number: ($number | tonumber)}') ||
    die "'$card' is not a card ID like ABC-122."
  data=$(linear_ask "$key" "$PLACE_QUERY" "$vars") || exit 1
  # Judged by what jq prints: some versions exit zero on an empty answer.
  shape=$(printf '%s' "$data" | jq -c "$PLAIN_DEF$PLACE_SHAPE" 2>/dev/null) || shape=
  case $shape in
    '{"place":'*) ;;
    '"none"') die "Linear has no card $card that the saved key can see. Check the ID, then run this again." ;;
    '{"more":'*)
      more=$(printf '%s' "$shape" | jq -r '.more')
      die "$more has more than $READ_SUBS sub-issues, more than ocnus reads, so it listed no slices: what it read would pass for the whole. See them in Linear." ;;
    *) die "Linear's answer was not one ocnus can read. Something between this machine and Linear may be answering for it." ;;
  esac
  if [ "$json" = 1 ]; then
    printf '%s' "$shape" | jq -c '.place'
  else
    printf '%s' "$shape" | jq -r '.place | '"$PLACE_TEXT"
  fi
}
