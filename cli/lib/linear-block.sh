# Linear: recording blockers. Sourced by cli/ocnus.
#
# sdlc-breakdown records every other card a card or a slice depends on, in
# another parent card too, as one that blocks it, so that the cards start in
# the order the work needs: `task start` holds a card while a card that
# blocks it is not done, and the chain starts it once they all are
# (chain.sh). A blocker is a relation of the kind "blocks", from
# the blocker to the card, as linear slices makes between slices. Nothing
# here ever removes one.

# Set BLOCK_QUERY. It is built from CARD_RELATIONS, which linear.sh sets, so
# it is set here when a card is read for its blockers, not as this file
# loads, which lets this file load alone. block_card calls it first.
#   block_values
block_values() {
  # The question for linear block: a card's id, and the cards that block it
  # now, by their ids. It finds each blocker's id too. A card with more
  # relations than are read may have a blocker among the rest; asking for it
  # again costs nothing, since Linear keeps one relation of a kind between two
  # cards (SLICE_RELATIONS).
  BLOCK_QUERY='query($team: String!, $number: Float!) {
  issues(first: 1, filter: {team: {key: {eq: $team}}, number: {eq: $number}}) {
    nodes { id identifier
      inverseRelations(first: '$CARD_RELATIONS') { nodes { type issue { id } } } }
  }
}'
}

# From the answer to BLOCK_QUERY, on stdin, the card as {"state": "ok", id,
# blockers}, blockers being the ids of the cards that block it, or
# {"state": "none"} when Linear has no such card. An answer with a card in it
# that is not in this form did not come from Linear.
BLOCK_SHAPE='
  def text: if type == "string" then . else error("unreadable") end;
  if (.issues.nodes | type) != "array" then error("no list of cards")
  elif (.issues.nodes | length) == 0 then {state: "none"}
  else .issues.nodes[0]
    | {state: "ok", id: (.id | text),
       blockers: [.inverseRelations.nodes[]? | select(.type? == "blocks") | .issue.id? | strings]}
  end'

# Print a card as BLOCK_SHAPE has it, one line of JSON, or stop and say why,
# ending with what the command left undone: "Nothing was recorded." when it
# is not given.
#   block_card <key> <card ID, in upper case> [<what was left undone>]
block_card() {
  local key=$1 card=$2 undone=${3:-Nothing was recorded.} vars data found
  block_values
  vars=$(jq -cn --arg team "${card%-*}" --arg number "${card##*-}" '{team: $team, number: ($number | tonumber)}') ||
    die "'$card' is not a card ID like ABC-122. $undone"
  data=$(linear_ask "$key" "$BLOCK_QUERY" "$vars") || exit 1
  # Judged by what jq prints: some versions exit zero on an empty answer.
  found=$(printf '%s' "$data" | jq -c "$BLOCK_SHAPE" 2>/dev/null) || found=
  case $(printf '%s' "$found" | jq -r '.state' 2>/dev/null) in
    ok) printf '%s\n' "$found" ;;
    none) die "Linear has no card $card that the saved key can see. Check the ID, then run this again. $undone" ;;
    *) die "Linear's answer was not one ocnus can read. Something between this machine and Linear may be answering for it. $undone" ;;
  esac
}

# Record in Linear that each blocker given blocks the card: a relation of the
# kind blocks, from the blocker to the card. Every card is read before
# anything is recorded, so an ID Linear does not have records nothing. A
# blocker the card has already is skipped, one given twice is recorded once,
# and each one recorded is read back before the next. A card never blocks
# itself. Nothing is removed. It prints one line for each blocker:
#   <card> is now blocked by <blocker>
#   <card> is blocked by <blocker> already
# A run that stopped partway is finished by running it again with the same
# cards.
#   ocnus linear block <card> <blocker>...
linear_block() {
  local card=${1:-} given blocker blockers='' key found card_id had ids='' id vars made
  [ "$#" -ge 2 ] ||
    die "usage: ocnus linear block <card> <blocker>..., like: ocnus linear block ABC-122 ABC-121, which records that ABC-121 blocks ABC-122"
  [[ $card =~ $CARD_RE ]] || die "'$card' is not a card ID like ABC-122. Nothing was recorded."
  card=$(printf '%s' "$card" | tr '[:lower:]' '[:upper:]')
  shift
  for given in "$@"; do
    [[ $given =~ $CARD_RE ]] || die "'$given' is not a card ID like ABC-121. Nothing was recorded."
    blocker=$(printf '%s' "$given" | tr '[:lower:]' '[:upper:]')
    [ "$blocker" != "$card" ] || die "$card cannot block itself. Nothing was recorded."
    in_list "$blocker" "$blockers" || blockers="$blockers $blocker"
  done
  linear_tools
  key=$(linear_saved_key) || exit 1
  found=$(block_card "$key" "$card") || exit 1
  card_id=$(printf '%s' "$found" | jq -r '.id')
  had=$(printf '%s' "$found" | jq -r '.blockers[]')
  # Each blocker's id, in the order given, before anything is recorded.
  for blocker in $blockers; do
    found=$(block_card "$key" "$blocker") || exit 1
    id=$(printf '%s' "$found" | jq -r '.id')
    [ "$id" != "$card_id" ] || die "$blocker is $card in Linear, and $card cannot block itself. Nothing was recorded."
    ids="$ids $id"
  done
  # The ids are Linear's, with no spaces in them, one for each blocker, in
  # the same order.
  # shellcheck disable=SC2086
  set -- $ids
  for blocker in $blockers; do
    id=$1
    shift
    if printf '%s\n' "$had" | grep -qxF -- "$id"; then
      say "$card is blocked by $blocker already"
      continue
    fi
    vars=$(jq -cn --arg from "$id" --arg to "$card_id" '{input: {issueId: $from, relatedIssueId: $to, type: "blocks"}}')
    made=$(linear_ask "$key" "$SLICE_BLOCK" "$vars" 2>&1) ||
      die "could not record $blocker as blocking $card: $(first_sentence "$made"). Run this again with the same cards to record the rest: it skips the blockers already there."
    [ "$(printf '%s' "$made" | jq -r --arg from "$id" --arg to "$card_id" '
        .issueRelationCreate.issueRelation | type == "object" and .type? == "blocks"
          and .issue.id? == $from and .relatedIssue.id? == $to' 2>/dev/null)" = true ] ||
      die "Linear did not record $blocker as blocking $card, as its answer shows. Look at $card in Linear, then run this again with the same cards to add it."
    say "$card is now blocked by $blocker"
  done
}
