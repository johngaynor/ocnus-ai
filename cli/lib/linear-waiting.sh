# Linear: the cards that wait to start. Sourced by cli/ocnus.
#
# The chain (chain.sh) starts a card once every card that blocks it is done.
# Two questions tell it which cards wait: linear_blocks, for the cards that a
# card whose merge was just recorded blocks, and linear_waiting, for every
# card of some teams that is in a not-started status, whatever blocks it,
# and for the cards of the teams among them that have a map, which wait by
# what the store holds of them, whatever status they are in (moves.sh).
# Neither changes anything in Linear.
#
# Linear leaves an archived card out of a list unless that list asks for
# archived ones, with includeArchived: true, and archiving a card archives
# its relations with it, which each list of relations leaves out the same
# way, at both ends. With archiving on, a merge archives its card, and the
# last open slice's its whole family, before the chain asks what it frees
# (archive.sh), and canceled cards are archived too. So each list the chain
# reads a card or a blocker through asks for archived ones: the card that
# has merged (BLOCKS_QUERY), the cards it blocks (CHAIN_BLOCKS_READ), and the
# cards that block a card that waits (CHAIN_BLOCKERS_READ). A blocker is
# judged by its status, archived or not, so a canceled one still holds the
# card (CHAIN_VERDICTS, in chain.sh). The lists of the cards that wait
# (WAITING_QUERY, WAITING_NAMED_QUERY) do not ask: a card that waits is open.
# A card in Linear's trash has been deleted, and is archived too, so a list
# that asks for archived cards gives it back: each card these lists read
# says whether it is there, and one that is counts as no card at all, as
# linear read has it (READ_SHAPE, in linear-read.sh). A deleted card blocks
# nothing and waits for nothing, and the merge of a deleted card frees
# nothing (CHAIN_DEFS).

# How much of each list the two questions read. Linear caps what one question
# may cost, and counts a list inside a list again for every card of the outer
# one (SLICE_RELATIONS), so each is kept small: of a card that has merged, and
# of the card it was sliced from, the relations that name the cards it blocks;
# of a card that waits, and of the card it was sliced from, the relations that
# name the cards that block it; a card's sub-issues; and how many cards that
# wait are asked for at a time. A card with more than was read says so
# (CHAIN_DEFS), and a card that was not read is found by the next question
# that asks about every card that waits.
CHAIN_RELATIONS=10
CHAIN_BLOCKERS=20
CHAIN_SUBS=20
WAITING_PAGE=20
# The kinds of status a card that waits to start is in: approved, and not
# started. A card in Backlog is not approved, and is never asked for. That
# is so in a team with no map: a card of a team with a map waits in whatever
# open status its map has put it in, and is asked for by its number
# (WAITING_NAMED_QUERY).
WAITING_TYPES='["unstarted"]'

# A card's relations of every kind that name it as the related card, each
# with the card its blocker was sliced from (CARD_BLOCKERS_READ), archived
# or not: an archived blocker is judged by its status. Each blocker says
# whether it is in Linear's trash.
CHAIN_BLOCKERS_READ='inverseRelations(first: '$CHAIN_BLOCKERS', includeArchived: true) {
            nodes { type issue { identifier trashed state { name type } parent { identifier } } } pageInfo { hasNextPage } }'
# A card that waits, as both questions read it: whether it is in Linear's
# trash, its status, its description, which holds its sections, the cards
# that block it and those that block the card it was sliced from, and its
# sub-issues, each with its status, its description and when it was made.
CHAIN_CARD='identifier trashed description state { name type }
          '$CHAIN_BLOCKERS_READ'
          parent { identifier
            '$CHAIN_BLOCKERS_READ' }
          children(first: '$CHAIN_SUBS') {
            nodes { identifier createdAt description state { name type } } pageInfo { hasNextPage } }'
# A card's relations of every kind that it is the first card of, archived or
# not, since those of a card that was archived at its merge are archived
# with it. Those of the kind "blocks" name a card it blocks, as their
# relatedIssue.
CHAIN_BLOCKS_READ='relations(first: '$CHAIN_RELATIONS', includeArchived: true) {
        nodes { type relatedIssue {
          '$CHAIN_CARD' } }
        pageInfo { hasNextPage } }'
# The question for linear_blocks: a card, the card it was sliced from, and
# the cards each of the two blocks. The card is asked for archived or not,
# since a merge with archiving on has archived it by then. Linear gives an
# archived card's parent as it gives any card's, with no argument. Each of
# the two says whether it is in Linear's trash.
BLOCKS_QUERY='query($team: String!, $number: Float!) {
  issues(first: 1, includeArchived: true, filter: {team: {key: {eq: $team}}, number: {eq: $number}}) {
    nodes { identifier trashed state { name type }
      '$CHAIN_BLOCKS_READ'
      parent { identifier trashed state { name type }
        '$CHAIN_BLOCKS_READ' } }
  }
}'
# The question for linear_waiting: one page of the cards of some teams that
# are in a status of the kinds given, in the order they were made, which
# nothing changes while the pages are fetched (LIST_QUERY).
WAITING_QUERY='query($teams: [String!], $types: [String!], $first: Int, $after: String) {
  issues(first: $first, after: $after, orderBy: createdAt,
      filter: {team: {key: {in: $teams}}, state: {type: {in: $types}}}) {
    nodes { '$CHAIN_CARD' }
    pageInfo { hasNextPage endCursor }
  }
}'
# The question for the cards of the teams with a map that wait, which their
# status does not tell: one page of the cards $filter picks, in the order
# they were made. linear_waiting builds the filter for each team that has
# such cards: the cards of the teams with a map in an open status that are
# either the cards of that team whose approval the store has and whose start
# it has not (WAITING_NAMED), or sub-issues of one of those. A sub-issue
# comes with the card it was sliced from, whose approval is its own, so that
# it waits in its own right, and one that has started is told by its own
# start. The filter names the cards by their IDs (CARDS_NAMED_DEF, in
# linear.sh), and joins its three parts in an and, so that no object in it
# has an or beside another field: Linear joins the fields of an item of an
# or with or too, and would answer with every open card of the team.
WAITING_NAMED_QUERY='query($filter: IssueFilter, $first: Int, $after: String) {
  issues(first: $first, after: $after, orderBy: createdAt, filter: $filter) {
    nodes { '$CHAIN_CARD' }
    pageInfo { hasNextPage endCursor }
  }
}'
# What linear_waiting asks for, from what moves_records prints ($records),
# the space ($space) and its teams ($teams): plain, the teams with no map,
# whose waiting cards their status tells; mapped, the teams with a map; and
# named, a list for each team that has them of the IDs of the cards whose
# approval the store has in the space and whose start it has not, when the
# space has a team with a map. A card of any team is among them, since a
# sub-issue of a team with a map may have been sliced from it.
WAITING_NAMED='
  ($records.spaces[$space] // {}) as $rec
  | [$teams[] | select(. as $team | any($records.teams[]; . == $team))] as $mapped
  | {plain: ($teams - $mapped), mapped: $mapped,
     named: (if ($mapped | length) == 0 then []
       else [($rec.approved // [])[] | strings | select(. as $card | any(($rec.started // [])[]; . == $card) | not)
             | select(test("^[A-Z][A-Z0-9]*-[0-9]+$"))]
         | unique | group_by(sub("-[0-9]+$"; ""))
       end)}'

# Set CHAIN_DEFS, BLOCKS_SHAPE and WAITING_SHAPE. They are built from
# PLAIN_DEF, which linear-read.sh sets, and SECTION_FORMS, which
# linear-write.sh sets, so they are set here when the cards that wait are
# read, not as this file loads, which lets this file load alone.
# linear_blocks and linear_waiting call it first.
#   waiting_values
waiting_values() {
  # What both shapes below are made of. waiting turns a card, as CHAIN_CARD
  # reads it, into
  #   {id, status, type, spec, plan, parent, blockers, cut, subs, subsCut}
  # status and type are the name and the kind of its status, made plain, as
  # every text of Linear's here is. spec and plan say whether its description
  # has a Specification and a Plan: the heading `linear section` writes for
  # each (SECTION_FORMS), which a line inside a fenced code block never is.
  # parent is the ID of the card it was sliced from, or null. blockers are the
  # cards that block it, and those that block its parent, each as CARD_SHAPE
  # has it: {id, status, type, of, parent}, done or not. cut is true when it or its
  # parent has more relations than were read. subs are its sub-issues, in the
  # order they were made, which is the order `linear slices` makes a card's
  # slices in, each as {id, status, type, spec, plan}, and subsCut is true when
  # it has more than were read. A card, a blocker or a sub-issue whose ID is
  # not a card ID is left out: an ID is handed to `task start`. So is a card
  # or a blocker in Linear's trash, which has been deleted (live).
  CHAIN_DEFS=$PLAIN_DEF'
  def has_section($name; $open): '$SECTION_FORMS'
    (split("\n") | map(rtrimstr("\r"))) as $lines
    | ($lines | in_code) as $code
    | any(range(0; $lines | length); ($code[.] | not) and ($lines[.] | is_heading));
  def is_id: type == "string" and test("^[A-Za-z][A-Za-z0-9]*-[0-9]+$");
  def live: (if type == "object" then .trashed else null end) != true;
  def status: {status: ((.state.name? | strings | plain) // ""), type: ((.state.type? | strings) // "")};
  def sections: ((.description? | strings) // "") as $text
    | {spec: ($text | has_section("Specification"; "false")), plan: ($text | has_section("Plan"; "false"))};
  def blockers: .identifier as $of
    | [.inverseRelations.nodes[]? | select(.type? == "blocks") | .issue | select((.identifier? | is_id) and live)
       | {id: .identifier} + status
         + {of: $of, parent: (if (.parent.identifier? | is_id) then .parent.identifier else null end)}];
  def cut: .inverseRelations.pageInfo.hasNextPage? == true;
  def above: if (.parent | type) == "object" and (.parent.identifier? | is_id) then .parent else null end;
  def waiting: above as $above
    | {id: .identifier} + status + sections
      + {parent: (if $above == null then null else $above.identifier end),
         blockers: (blockers + (if $above == null then [] else ($above | blockers) end)),
         cut: (cut or ($above != null and ($above | cut))),
         subs: ([.children.nodes[]? | select(.identifier? | is_id)] | sort_by(.createdAt? // "")
           | map({id: .identifier} + status + sections)),
         subsCut: (.children.pageInfo.hasNextPage? == true)};
  def once: reduce .[] as $c ([]; if any(.[]; .id == $c.id) then . else . + [$c] end);'

  # Turn Linear's answer to BLOCKS_QUERY into {card, cards, cut}, or "none"
  # when Linear has no such card, or has it in its trash. cards are the cards
  # the card blocks, but for those in the trash, each as waiting has it, in
  # Linear's order, each once. When the card it was sliced from is done, as
  # once the merge of its last open slice has closed it, the cards that card
  # blocks come after them: the merge has freed them too. While it is open,
  # or in the trash, it frees none of them, so they are left out. Done is in
  # a completed status, or for a card of a team with a map, its merge
  # recorded too, wherever its map has put it (CHAIN_VERDICTS, in chain.sh):
  # $records is what moves_records prints. A card that is only related is
  # never one of them. cut is true when Linear has more of the relations than were read, so
  # that a card it blocks may be missing. An answer with no list of cards in it
  # is not Linear saying it has none, so it is an error (CARD_SHAPE).
  BLOCKS_SHAPE=$CHAIN_DEFS'
  def blocked: [.relations.nodes[]? | select(.type? == "blocks") | .relatedIssue
    | select((type == "object") and (.identifier? | is_id) and live) | waiting];
  def more: .relations.pageInfo.hasNextPage? == true;
  def landed: (.identifier | ascii_upcase) as $id | ($id | sub("-[0-9]+$"; "")) as $team
    | any($records.teams[]; . == $team) and any($records.spaces[]?.merged[]?; . == $id);
  if (.issues.nodes | type) != "array" then error("no list of cards")
  elif (.issues.nodes | length) == 0 or (.issues.nodes[0] | live | not) then "none"
  else .issues.nodes[0]
    | (if (.parent | type) == "object" and (.parent | live) and (.parent.state.type? == "completed"
         or ((.parent.identifier? | is_id) and (.parent | landed))) then .parent else null end) as $closed
    | {card: .identifier,
       cards: ((blocked + (if $closed == null then [] else ($closed | blocked) end)) | once),
       cut: (more or ($closed != null and ($closed | more)))}
  end'

  # Turn the pages Linear answered WAITING_QUERY with, one line of JSON each,
  # into {cards}: every card that waits, as waiting has it, in the order they
  # were made, each once. A page with no list of cards in it is an error.
  WAITING_SHAPE=$CHAIN_DEFS'
  if any(.[]; (.issues.nodes | type) != "array") then error("no list of cards")
  else {cards: ([.[].issues.nodes[] | select((type == "object") and (.identifier? | is_id)) | waiting] | once)}
  end'
}

# Print the cards a card blocks, as one line of JSON (BLOCKS_SHAPE), or stop
# and say why:
#   {"card":"ABC-122","cut":false,"cards":[{"id":"ABC-123","status":"Todo","type":"unstarted",
#     "spec":true,"plan":true,"parent":"ABC-100",
#     "blockers":[{"id":"ABC-122","status":"Done","type":"completed","of":"ABC-123","parent":"ABC-100"}],"cut":false,
#     "subs":[],"subsCut":false}]}
# It asks Linear once. What the store holds of the merges tells whether the
# card it was sliced from is done, for a team with a map (moves_records):
# when a map or the store cannot be read, that card goes by its status.
#   linear_blocks <card ID, in upper case>
linear_blocks() {
  local card=$1 key vars data found records
  waiting_values
  linear_tools
  key=$(linear_saved_key) || exit 1
  vars=$(jq -cn --arg team "${card%-*}" --arg number "${card##*-}" \
    '{team: $team, number: ($number | tonumber)}' 2>/dev/null) ||
    die "'$card' is not a card ID like ABC-122."
  data=$(linear_ask "$key" "$BLOCKS_QUERY" "$vars") || exit 1
  records=$(moves_records 2>/dev/null) || records='{"teams":[],"spaces":{}}'
  # Judged by what jq prints: some versions exit zero on an empty answer.
  found=$(printf '%s' "$data" | jq -c --argjson records "$records" "$BLOCKS_SHAPE" 2>/dev/null) || found=
  case $found in
    '{'*) printf '%s\n' "$found" ;;
    '"none"') die "Linear has no card $card that the saved key can see." ;;
    *) die "Linear's answer was not one ocnus can read. Something between this machine and Linear may be answering for it." ;;
  esac
}

# Ask Linear a question that pages through the cards that wait, up to the
# last page, and print each page's answer on a line, or stop and say why:
# what came so far would pass a part of the cards for all of them.
#   waiting_pages <key> <query> <its variables but first and after, as JSON>
waiting_pages() {
  local key=$1 query=$2 base=$3 vars data after='' more asked=0
  while :; do
    asked=$((asked + 1))
    [ "$asked" -le "$LINEAR_PAGES" ] ||
      die "Linear still had more cards that wait to start after $LINEAR_PAGES pages of $WAITING_PAGE, which is more than ocnus reads."
    vars=$(jq -cn --argjson base "$base" --argjson first "$WAITING_PAGE" --arg after "$after" \
      '$base + {first: $first, after: (if $after == "" then null else $after end)}') ||
      die "could not put a question to Linear together."
    data=$(linear_ask "$key" "$query" "$vars") || exit 1
    printf '%s\n' "$data"
    more=$(printf '%s' "$data" | jq -r '.issues.pageInfo.hasNextPage == true' 2>/dev/null) ||
      die "Linear's answer was not one ocnus can read."
    [ "$more" = true ] || break
    # Judging what came so far would pass a part of the cards for all of them.
    after=$(printf '%s' "$data" | jq -r '.issues.pageInfo.endCursor | strings' 2>/dev/null) || after=
    [ -n "$after" ] ||
      die "Linear said it had more cards that wait to start but not where the next ones start, so some would be missed."
  done
}

# Print every card of a space's Linear teams that waits to start, as one
# line of JSON (WAITING_SHAPE), or stop and say why:
#   {"cards":[{"id":"ABC-123","status":"Todo","type":"unstarted","spec":true,"plan":true,...}]}
# The cards of the teams with no map are those in a not-started status. It
# asks Linear once for every WAITING_PAGE of them, so once while there are no
# more than that, and not at all when every team has a map. The cards of the
# teams with a map are told from the store (moves_records, in moves.sh):
# those whose approval it has in the space and whose start it has not, with
# their sub-issues, which it asks Linear for by their numbers, once more for
# each team that has such cards, and not at all when none has. It stops when
# a team's map or the store cannot be read.
#   linear_waiting <space> <team key>...
linear_waiting() {
  local space=$1 key teams records ask each data pages='' found
  waiting_values
  shift
  linear_tools
  key=$(linear_saved_key) || exit 1
  teams=$(printf '%s\n' "$@" | jq -Rcn '[inputs]')
  records=$(moves_records) || exit 1
  ask=$(jq -cn --argjson records "$records" --arg space "$space" --argjson teams "$teams" "$WAITING_NAMED" 2>/dev/null) ||
    die "could not tell which cards of '$space' wait to start from what ocnus recorded of them."
  if [ "$(printf '%s' "$ask" | jq -r '.plain | length')" != 0 ]; then
    data=$(waiting_pages "$key" "$WAITING_QUERY" \
      "$(printf '%s' "$ask" | jq -c --argjson types "$WAITING_TYPES" '{teams: .plain, types: $types}')") || exit 1
    pages+=$data$'\n'
  fi
  while IFS= read -r each; do
    [ -n "$each" ] || continue
    data=$(waiting_pages "$key" "$WAITING_NAMED_QUERY" \
      "$(printf '%s' "$ask" | jq -c --argjson each "$each" --argjson types "$OPEN_TYPES" "$CARDS_NAMED_DEF"'
        ($each | cards_named) as $named
        | {filter: {and: [{team: {key: {in: .mapped}}}, {state: {type: {in: $types}}},
            {or: [$named, {parent: $named}]}]}}')") || exit 1
    pages+=$data$'\n'
  done <<< "$(printf '%s' "$ask" | jq -c '.named[]')"
  found=$(printf '%s' "$pages" | jq -cs "$WAITING_SHAPE" 2>/dev/null) || found=
  case $found in
    '{'*) printf '%s\n' "$found" ;;
    *) die "Linear's answer was not one ocnus can read. Something between this machine and Linear may be answering for it." ;;
  esac
}
