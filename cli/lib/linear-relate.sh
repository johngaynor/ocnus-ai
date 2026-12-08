# Linear: relating cards that exist already, and removing a "related" link.
# Sourced by cli/ocnus.
#
# `linear relate` relates a card to other cards at any time, as `linear new
# --related` relates a card as it is made, and `linear unrelate` removes such
# a link made by mistake, so that a person, or a chat they ask, does neither
# by hand in Linear. Each works on a card in any status, an archived one too.
# Each makes or removes relations of the kind "related" alone: a blocker, a
# relation of the kind "blocks" (linear-block.sh), and a relation of any
# other kind, are never made or removed here.

# How many of a card's relations each way the question reads. A card with
# more is refused, since a link among the rest would pass for one not there.
RELATE_RELATIONS=50

# The question for linear relate and linear unrelate: a card, by its team and
# number, with Linear's own id for it and its relations of every kind, both
# ways, each with its own id, its kind and the other card's id: those from
# the card to another card, which name that card as their relatedIssue, and
# those from another card to it, which name that card as their issue. Linear
# leaves an archived card out of its lists unless asked for it, so it is
# asked for archived cards. A card in Linear's trash has been deleted, and is
# archived too, so each says whether it is there.
RELATE_QUERY='query($team: String!, $number: Float!) {
  issues(first: 1, includeArchived: true, filter: {team: {key: {eq: $team}}, number: {eq: $number}}) {
    nodes { id identifier trashed
      relations(first: '$RELATE_RELATIONS') { nodes { id type relatedIssue { id } } pageInfo { hasNextPage } }
      inverseRelations(first: '$RELATE_RELATIONS') { nodes { id type issue { id } } pageInfo { hasNextPage } } }
  }
}'

# From the answer to RELATE_QUERY, on stdin, the card as {"state": "ok", id,
# more, relations}, or {"state": "none"} when Linear has no such card, or has
# it in its trash, as linear read takes one there. more says whether it has
# more relations than were read, either way, and relations are those read,
# both ways, each as {id, type, other}, other being the other card's id. An
# answer with a card in it that is not in this form, or that is not the card
# asked for, $card, did not come from Linear.
RELATE_SHAPE='
  def text: if type == "string" then . else error("unreadable") end;
  def list: if (.nodes | type) == "array" then .nodes[] else error("unreadable") end;
  if (.issues.nodes | type) != "array" then error("no list of cards")
  elif (.issues.nodes | length) == 0 or .issues.nodes[0].trashed? == true then {state: "none"}
  else .issues.nodes[0]
    | if (.identifier | text) != $card then error("another card")
      else {state: "ok", id: (.id | text),
        more: (.relations.pageInfo.hasNextPage? == true or .inverseRelations.pageInfo.hasNextPage? == true),
        relations: ([.relations | list | {id: (.id | text), type: (.type | text), other: (.relatedIssue.id | text)}]
          + [.inverseRelations | list | {id: (.id | text), type: (.type | text), other: (.issue.id | text)}])}
      end
  end'

# The change that removes a relation, by its id. Its answer says whether it
# did, and which relation it removed, to be read back.
RELATION_DELETE='mutation($id: String!) {
  issueRelationDelete(id: $id) { success entityId }
}'

LINEAR_RELATE_USAGE='usage: ocnus linear relate <card> <other>..., like: ocnus linear relate ABC-122 ABC-140, which relates ABC-122 to ABC-140'
LINEAR_UNRELATE_USAGE='usage: ocnus linear unrelate <card> <other>..., like: ocnus linear unrelate ABC-122 ABC-140, which removes the "related" link between ABC-122 and ABC-140'

# A card ID as Linear writes it: in upper case, with no 0 before its number,
# so that abc-0122 is ABC-122. The ID given matches CARD_RE.
#   relate_id <card>
relate_id() {
  local team=${1%-*} number=${1##*-}
  number=${number#"${number%%[!0]*}"}
  printf '%s-%s' "$(printf '%s' "$team" | tr '[:lower:]' '[:upper:]')" "${number:-0}"
}

# Print a card as RELATE_SHAPE has it, one line of JSON, or stop and say why,
# ending with what the command left undone.
#   relate_card <key> <card ID, as relate_id gives it> <what was left undone>
relate_card() {
  local key=$1 card=$2 undone=$3 vars data found
  vars=$(jq -cn --arg team "${card%-*}" --arg number "${card##*-}" '{team: $team, number: ($number | tonumber)}') ||
    die "'$card' is not a card ID like ABC-122. $undone"
  data=$(linear_ask "$key" "$RELATE_QUERY" "$vars") || exit 1
  # Judged by what jq prints: some versions exit zero on an empty answer.
  found=$(printf '%s' "$data" | jq -c --arg card "$card" "$RELATE_SHAPE" 2>/dev/null) || found=
  case $(printf '%s' "$found" | jq -r '.state' 2>/dev/null) in
    ok) printf '%s\n' "$found" ;;
    none) die "Linear has no card $card that the saved key can see. Check the ID, then run this again. $undone" ;;
    *) die "Linear's answer was not one ocnus can read. Something between this machine and Linear may be answering for it. $undone" ;;
  esac
}

# Relate a card to each other card given: a relation of the kind related,
# from the card to the other, as linear new --related makes, read back from
# Linear's answer before the next. A card it is related to already, either
# way, is skipped, and one given twice is related once.
#   ocnus linear relate <card> <other>...
linear_relate() { relate_links relate "$@"; }

# Remove the "related" link between a card and each other card given: every
# relation of the kind related between the two, whichever card made it, by
# its id, read back from Linear's answer before the next. A card it is not
# related to is said, and changes nothing. A relation of the kind blocks, or
# of any other kind, is never removed.
#   ocnus linear unrelate <card> <other>...
linear_unrelate() { relate_links unrelate "$@"; }

# What linear relate and linear unrelate share. Every card is read before
# anything is changed, by its team and number, so an ID Linear does not have,
# or has in its trash, changes nothing, and the command says which. A card is
# never related to itself, by its ID in any case or by what Linear says it
# is. A card with more relations than are read is refused, since a link
# among the rest would pass for one not there. It prints one line for each
# other card:
#   <card> is now related to <other>        <card> is no longer related to <other>
#   <card> is related to <other> already    <card> is not related to <other>
# and exits zero when it has been through them all, whatever each said. A run
# that stopped partway has printed the lines for the cards it did, and is
# finished by running it again with the same cards.
#   relate_links <relate|unrelate> <card> <other>...
relate_links() {
  local verb=$1 usage undone card given other key found card_id had ids='' id todo='' others='' links link vars made
  shift
  case $verb in
    relate) usage=$LINEAR_RELATE_USAGE undone='Nothing was related.' ;;
    *) usage=$LINEAR_UNRELATE_USAGE undone='Nothing was removed.' ;;
  esac
  [ "$#" -ge 2 ] || die "$usage"
  [[ $1 =~ $CARD_RE ]] || die "'$1' is not a card ID like ABC-122. $undone"
  card=$(relate_id "$1")
  shift
  for given in "$@"; do
    [[ $given =~ $CARD_RE ]] || die "'$given' is not a card ID like ABC-140. $undone"
    other=$(relate_id "$given")
    [ "$other" != "$card" ] || die "$card cannot be related to itself. $undone"
    in_list "$other" "$others" || others=${others:+$others }$other
  done
  linear_tools
  key=$(linear_saved_key) || exit 1
  found=$(relate_card "$key" "$card" "$undone") || exit 1
  [ "$(jq -r '.more' <<< "$found")" = false ] ||
    die "$card has more than $RELATE_RELATIONS relations to or from other cards, more than ocnus reads, so it cannot tell which cards $card is related to. $undone Change its links in Linear."
  card_id=$(jq -r '.id' <<< "$found")
  # The card's links of the kind related, either way: the other card's id, a
  # tab, then the link's own id, one line each.
  had=$(jq -r '.relations[] | select(.type == "related") | "\(.other)\t\(.id)"' <<< "$found")
  # Each other card's id, in the order given, before anything is changed, and
  # those there is something to do for: for relate, the cards it is not
  # related to, and for unrelate, the ones it is.
  for other in $others; do
    found=$(relate_card "$key" "$other" "$undone") || exit 1
    id=$(jq -r '.id' <<< "$found")
    [ "$id" != "$card_id" ] || die "$other is $card in Linear, and $card cannot be related to itself. $undone"
    ids="$ids $id"
    links=$(awk -F '\t' -v id="$id" '$1 == id { print $2 }' <<< "$had")
    if { [ "$verb" = relate ] && [ -z "$links" ]; } || { [ "$verb" = unrelate ] && [ -n "$links" ]; }; then
      todo=${todo:+$todo }$other
    fi
  done
  # The ids are Linear's, with no spaces in them, one for each other card, in
  # the same order.
  # shellcheck disable=SC2086
  set -- $ids
  for other in $others; do
    id=$1
    shift
    links=$(awk -F '\t' -v id="$id" '$1 == id { print $2 }' <<< "$had")
    if [ "$verb" = relate ]; then
      if [ -n "$links" ]; then
        say "$card is related to $other already"
        continue
      fi
      # SLICE_BLOCK records a relation of the kind its input names.
      vars=$(jq -cn --arg from "$card_id" --arg to "$id" '{input: {issueId: $from, relatedIssueId: $to, type: "related"}}')
      # The cards left are card IDs, with no spaces in them.
      # shellcheck disable=SC2086
      made=$(linear_ask "$key" "$SLICE_BLOCK" "$vars" 2>&1) ||
        die "could not relate $card to $other: $(first_sentence "$made"). It is not related to $(card_words or $todo) yet: run this again with the same cards, which skips the cards it is related to already."
      # shellcheck disable=SC2086
      [ "$(printf '%s' "$made" | jq -r --arg from "$card_id" --arg to "$id" '
          .issueRelationCreate.issueRelation | type == "object" and .type? == "related"
            and .issue.id? == $from and .relatedIssue.id? == $to' 2>/dev/null)" = true ] ||
        die "Linear did not relate $card to $other, as its answer shows. Look at $card in Linear, then run this again with the same cards to relate it to $(card_words and $todo)."
      say "$card is now related to $other"
    else
      if [ -z "$links" ]; then
        say "$card is not related to $other"
        continue
      fi
      # Linear's ids, with no spaces in them, one to a line: two cards can be
      # related both ways, each by a link of its own.
      for link in $links; do
        vars=$(jq -cn --arg id "$link" '{id: $id}')
        # shellcheck disable=SC2086
        made=$(linear_ask "$key" "$RELATION_DELETE" "$vars" 2>&1) ||
          die "could not remove the link between $card and $other: $(first_sentence "$made"). It is still related to $(card_words and $todo): run this again with the same cards, which skips the cards it is not related to."
        # shellcheck disable=SC2086
        [ "$(printf '%s' "$made" | jq -r --arg id "$link" '
            .issueRelationDelete | type == "object" and .success? == true and .entityId? == $id' 2>/dev/null)" = true ] ||
          die "Linear did not remove the link between $card and $other, as its answer shows. Look at $card in Linear, then run this again with the same cards to remove its links to $(card_words and $todo)."
      done
      say "$card is no longer related to $other"
    fi
    # The card just done is the first of those left.
    todo=${todo#"$other"}
    todo=${todo# }
  done
}
