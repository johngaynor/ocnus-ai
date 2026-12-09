# Linear: making a card, with linear new. Sourced by cli/ocnus.
#
# The Brainstorm chat (brainstorm.sh) makes each card the human asks it for
# with `linear new`, so that a card is made the same way on every run, with
# the saved key: in the space's team, in its Backlog, where `task ls` lists
# it, and the card list shows it with Start, like any card nobody has started.
# A sweep of a space's flags (sweep-flags) makes each card the human
# approves with it too, with --related once for each card that flagged the
# work, which relates the new card to it. When the human asks the Brainstorm chat
# for the quick path for a card, it makes the card with --flow quick, which
# puts the quick label of the Flow group on it, so that `task new` takes the
# quick path for it with no --quick (task_new, in task.sh), and when they ask
# for the card to be researched first, with --flow research, which puts the
# research label on it, so that `task new` starts it at the research step
# with no --research.

# The question for linear new: the team, by its key, with Linear's own id for
# it and its statuses. A key names one team, so it asks for one: Linear
# costs a question before it answers it, and without first it counts a page
# of 50 teams, each with its 250 statuses, and refuses it as too complex.
NEW_TEAM_QUERY='query($team: String!) {
  teams(first: 1, filter: {key: {eq: $team}}) { nodes { id key states(first: 250) { nodes { id name type position } } } }
}'
# The question for linear new --flow: the labels of the name asked for in a
# group of the name asked for, the team's and the workspace's only, so that
# other teams' never crowd them out. It is LABEL_QUERY's filter
# (linear-write.sh), which asks it beside a card, and linear new has none
# yet.
NEW_FLOW_QUERY='query($team: String!, $label: String!, $group: String!) {
  issueLabels(first: 50, filter: {name: {eq: $label}, parent: {name: {eq: $group}},
      or: [{team: {key: {eq: $team}}}, {team: {null: true}}]}) {
    nodes { id name team { key } }
  }
}'
# From the answer to NEW_FLOW_QUERY, on stdin, the label to put on the card,
# as {"state": "ok", id}: the team's, or the workspace's when the team has
# none, as label_plan (linear-write.sh) finds it. Or {"state": "nolabel"}
# when neither has it. $team is the team's key, and $label the label's name.
NEW_FLOW_LABEL='
  if (.issueLabels.nodes | type) != "array" then error("no list of labels")
  else ([.issueLabels.nodes[] | select(.name? == $label)]) as $named
    | (([$named[] | select(.team.key? == $team)] + [$named[] | select(.team == null)]) | .[0]) as $found
    | if $found == null then {state: "nolabel"}
      elif ($found.id | type) != "string" or $found.id == "" then error("unreadable")
      else {state: "ok", id: $found.id} end
  end'
# The change that makes the card. Its answer gives back what Linear made, to
# be read back, with the ids of the card's labels, so that a label asked for
# with --flow is read back too.
NEW_CARD='mutation($input: IssueCreateInput!) {
  issueCreate(input: $input) { success issue { id identifier title url state { id name } labels(first: 100) { nodes { id } } } }
}'
# From the answer to NEW_TEAM_QUERY, on stdin, where the card goes, as
# {"state": "ok", team, status, name}: the team's id, and the id and name of
# its status of the backlog kind that comes first in the team's order. Or
# {"state": <why not>}: Linear has no such team, or it has no status of that
# kind. An answer with a team in it that is not in this form did not come
# from Linear.
NEW_PLACE='
  def text: if type == "string" then . else error("unreadable") end;
  if (.teams.nodes | type) != "array" then error("no list of teams")
  elif (.teams.nodes | length) == 0 then {state: "noteam"}
  else .teams.nodes[0]
    | (.id | text) as $team
    | (if (.states.nodes | type) == "array" then .states.nodes else error("unreadable") end
       | map(select(.type? == "backlog")) | sort_by((.position | numbers) // 1000000) | first) as $status
    | if $status == null then {state: "nobacklog"}
      else {state: "ok", team: $team, status: ($status.id | text), name: ($status.name | text)} end
  end'
LINEAR_NEW_USAGE='usage: ocnus linear new <space> [--team <team>] [--related <card>]... [--flow quick|research] [--json] <title>, with the card'"'"'s description on stdin'

# The cards given, as words for a message: ABC-1, ABC-1 and ABC-2, or ABC-1,
# ABC-2 and ABC-3, with "or" in place of "and" when the first argument is or.
#   card_words <and|or> <card>...
card_words() {
  local word=$1 out=''
  shift
  while [ "$#" -gt 0 ]; do
    case $# in
      1) out=$out$1 ;;
      2) out="$out$1 $word " ;;
      *) out="$out$1, " ;;
    esac
    shift
  done
  printf '%s' "$out"
}

# Stop linear new once the card is made but a relation is not recorded,
# saying why, which of the cards given it is related to by then and which
# not, and where the card is, since running it again would make it twice.
# The lists of cards are as linear_new keeps them, space-separated.
#   new_unrelated <"Made ABC-130 in Backlog, but"> <why> <link> <cards related> <cards not>
new_unrelated() {
  local so_far=''
  # The lists are card IDs, with no spaces in them, so they split into one
  # word each.
  # shellcheck disable=SC2086
  [ -z "$4" ] || so_far=" It is related to $(card_words and $4), but not to $(card_words or $5)."
  # shellcheck disable=SC2086
  die "$1 $2.$so_far The card is at $3: relate it to $(card_words and $5) there rather than run this again, which would make the card twice."
}

# Make a card in a space's Linear team, in its Backlog: the status of the
# backlog kind that comes first in the team's order. The team is the space's
# one team, or the one --team names, which has to be one of the space's. The
# title is the one argument after the space that is not an option, and the
# description is on stdin. What Linear made is read back: the card, with the
# title asked for, in that status. It prints the card's ID, title, status and
# link, or with --json one line for programs:
#   {"id":"ABC-130","title":"…","status":"Backlog","url":"https://linear.app/…"}
# --related may be given more than once, and a card given twice is related
# once. Each card it names is read first, in the order given, so that a
# card Linear does not have makes nothing. Once the card is made, it records
# in Linear that the card is related to each of them, in the same order: a
# relation of the kind related, from the card made to it, read back as
# linear block reads a blocker back. It prints "<ID> is now related to
# <card>" for each after the link, and --json gives "related" after the
# rest: the card's ID when one card is given, and a list of them when more
# are.
# --flow quick, in any case, makes the card with the quick label of the Flow
# group ($FLOW_GROUP) on it, which has `task new` take the quick path for it,
# and --flow research with the research label, which has `task new` start it
# at the research step.
# Once the cards given with --related are read, and before anything is
# made, it asks for the label (NEW_FLOW_QUERY): the team's, or the
# workspace's when the team has none, as linear type finds a type. The card
# is made with it, in labelIds, and Linear's answer has to show the card
# with it. It prints "<ID> has the quick label of the Flow group", or the
# research label, after the link, before any relation, and --json gives
# "flow":"quick" or "flow":"research" before "related". --flow takes quick
# or research alone: any other value is refused before Linear is asked.
# It makes nothing, and says why, for a space with no team, one with several
# when none is named, a team that is not the space's, no title or no
# description, a team with no status of the backlog kind, a card given with
# --related that Linear does not have, and with --flow, neither the team
# nor the workspace with the label in a Flow group, which ocnus does not
# make, besides what linear_saved_key and linear_ask stop for. A card
# made but not related says so, with its link, since running this again
# would make it twice, and names the cards it is related to by then and
# those it is not. So does a card made without the label asked for, which
# is related to nothing. When it fails it prints nothing on stdout.
#   ocnus linear new <space> [--team <team>] [--related <card>]... [--flow quick|research] [--json] <title>
linear_new() {
  local name=${1:-} team='' related='' related_ids='' json=0 title='' titled=0 dir keys key list body vars data place made check
  local unrelated='' id='' url='' uuid='' made_so='' rel='' card found to recorded='' left='' relate='relate the two' related_or=''
  local flow='' flow_id='' label=''
  local -a teams=()
  [ "$#" -ge 1 ] || die "$LINEAR_NEW_USAGE"
  shift
  while [ "$#" -gt 0 ]; do
    case $1 in
      --team)
        [ "$#" -ge 2 ] || die "$LINEAR_NEW_USAGE"
        team=$2
        shift
        ;;
      --related)
        [ "$#" -ge 2 ] || die "$LINEAR_NEW_USAGE"
        [[ $2 =~ $CARD_RE ]] || die "'$2' is not a card ID like ABC-122. Nothing was made."
        card=$(printf '%s' "$2" | tr '[:lower:]' '[:upper:]')
        # The cards to relate the new one to, in the order given, each once.
        in_list "$card" "$related" || related=${related:+$related }$card
        shift
        ;;
      --flow)
        [ "$#" -ge 2 ] || die "$LINEAR_NEW_USAGE"
        flow=$(printf '%s' "$2" | tr '[:upper:]' '[:lower:]')
        case $flow in
          quick | research) ;;
          *) die "'$2' is not a label of the $FLOW_GROUP group that ocnus puts on a card: --flow takes quick or research. Nothing was made." ;;
        esac
        shift
        ;;
      --json) json=1 ;;
      # A title that starts with a dash comes after --.
      --)
        [ "$#" -le 2 ] && [ "$titled" = 0 ] || die "give the title as one argument, in quotes. $LINEAR_NEW_USAGE"
        title=${2:-} titled=1
        shift "$#"
        continue
        ;;
      -*) die "unknown option for linear new: $1. $LINEAR_NEW_USAGE" ;;
      *)
        [ "$titled" = 0 ] || die "give the title as one argument, in quotes. $LINEAR_NEW_USAGE"
        title=$1 titled=1
        ;;
    esac
    shift
  done
  dir=$(space_dir "$name")
  # The title is one line: spaces at either end, and any line break in it, go.
  title=$(printf '%s' "$title" | tr '\r\n\t' '   ')
  title=${title#"${title%%[![:space:]]*}"}
  title=${title%"${title##*[![:space:]]}"}
  [ -n "$title" ] ||
    die "the card has no title. Give it as one argument, in quotes, like: ocnus linear new $name 'Export orders as CSV' <<'EOF'. Nothing was made."
  [ ! -t 0 ] ||
    die "give the card's description on stdin, like: ocnus linear new $name '$title' <<'EOF'. Nothing was made."
  # jq reads the description, so it is checked for before it is.
  linear_tools
  # Blank lines at either end are dropped.
  body=$(jq -Rs 'sub("\\A\\s+"; "") | sub("\\s+\\z"; "")') || die "could not read the card's description. Nothing was made."
  [ "$body" != '""' ] ||
    die "the card has no description. Give one on stdin: what is wanted, and why. Nothing was made."
  # Read first, so that a bad line in the teams file stops it with its own
  # message, not one saying there is no team.
  keys=$(space_teams "$dir") || exit 1
  while IFS= read -r key; do [ -z "$key" ] || teams+=("$key"); done <<< "$keys"
  [ "${#teams[@]}" -gt 0 ] ||
    die "space '$name' has no Linear team, so the card has nowhere to go and was not made. Set it with: ocnus space team $name <team key>, like: ocnus space team $name ABC"
  list=$(printf '%s, ' "${teams[@]}")
  list=${list%, }
  if [ -n "$team" ]; then
    [[ $team =~ $TEAM_RE ]] ||
      die "'$team' is not a Linear team key. A team's key is what its cards' IDs start with: ABC for ABC-122. Nothing was made."
    team=$(printf '%s' "$team" | tr '[:lower:]' '[:upper:]')
    in_list "$team" "${teams[*]}" ||
      die "$team is not one of the teams of space '$name' ($list), so the card was not made. Name one of them with --team, or see the space's teams with: ocnus space team $name"
  elif [ "${#teams[@]}" -gt 1 ]; then
    die "space '$name' has several Linear teams ($list), so say which one the card goes in, with --team <team>. Nothing was made."
  else
    team=${teams[0]}
  fi
  key=$(linear_saved_key) || exit 1
  # Each card to relate the new one to, read before anything is made, and
  # Linear's own id for each, in the same order.
  if [ -n "$related" ]; then
    for card in $related; do
      found=$(block_card "$key" "$card" 'Nothing was made.') || exit 1
      related_ids="$related_ids $(printf '%s' "$found" | jq -r '.id')"
    done
    case $related in *' '*) relate='relate it to each of them' ;; esac
    # The cards are card IDs, with no spaces in them.
    # shellcheck disable=SC2086
    related_or=$(card_words or $related)
    unrelated=" It is not related to $related_or: $relate in Linear rather than run this again, which would make the card twice."
  fi
  # The label --flow asks for, found before anything is made.
  if [ -n "$flow" ]; then
    data=$(linear_ask "$key" "$NEW_FLOW_QUERY" \
      "$(jq -cn --arg team "$team" --arg label "$flow" --arg group "$FLOW_GROUP" '{team: $team, label: $label, group: $group}')") || exit 1
    # Judged by what jq prints: some versions exit zero on an empty answer.
    label=$(printf '%s' "$data" | jq -c --arg team "$team" --arg label "$flow" "$NEW_FLOW_LABEL" 2>/dev/null) || label=
    case $(printf '%s' "$label" | jq -r '.state' 2>/dev/null) in
      ok) flow_id=$(printf '%s' "$label" | jq -r '.id') ;;
      nolabel) die "neither team $team nor the workspace has a $flow label in a label group called $FLOW_GROUP, so the card was not made. ocnus makes no labels: make a label group called $FLOW_GROUP with a label called $flow in it, among team $team's labels or the workspace's in Linear's settings, then run this again." ;;
      *) die "Linear's answer was not one ocnus can read. Something between this machine and Linear may be answering for it. Nothing was made." ;;
    esac
  fi
  data=$(linear_ask "$key" "$NEW_TEAM_QUERY" "$(jq -cn --arg team "$team" '{team: $team}')") || exit 1
  # Judged by what jq prints: some versions exit zero on an empty answer.
  place=$(printf '%s' "$data" | jq -c "$NEW_PLACE" 2>/dev/null) || place=
  case $(printf '%s' "$place" | jq -r '.state' 2>/dev/null) in
    ok) ;;
    noteam) die "Linear has no team with the key $team that the saved key can see, so the card was not made. See the space's teams with: ocnus space team $name" ;;
    nobacklog) die "team $team has no Backlog in Linear, no status of the backlog kind, so the card was not made. Turn its Backlog on in Linear, under the team's settings, then run this again." ;;
    *) die "Linear's answer was not one ocnus can read. Something between this machine and Linear may be answering for it. Nothing was made." ;;
  esac
  # The label --flow found goes on the card as it is made.
  vars=$(printf '%s' "$place" | jq -c --arg title "$title" --argjson body "$body" --arg flow "$flow_id" \
    '{input: ({teamId: .team, stateId: .status, title: $title, description: $body}
      + (if $flow == "" then {} else {labelIds: [$flow]} end))}')
  made=$(linear_ask "$key" "$NEW_CARD" "$vars") || exit 1
  # What Linear made: a card with the title asked for, in that status, and
  # with the label --flow asked for. uuid is Linear's own id for it, which a
  # relation names it by.
  check=$(printf '%s' "$made" | jq -c --arg title "$title" --arg status "$(printf '%s' "$place" | jq -r '.status')" \
    --arg name "$(printf '%s' "$place" | jq -r '.name')" --arg flow "$flow_id" '
    .issueCreate.issue as $made
    | if ($made | type) != "object" or ($made.id | type) != "string" or ($made.identifier | type) != "string"
        or ($made.url | type) != "string"
      then {state: "unreadable"}
      elif $made.title != $title then {state: "title", id: $made.identifier}
      elif $made.state.id? != $status then {state: "status", id: $made.identifier, now: ($made.state.name? // "no status" | tostring)}
      elif $flow != "" and (any($made.labels.nodes[]?; .id? == $flow) | not) then {state: "flow", id: $made.identifier, url: $made.url}
      else {state: "ok", id: $made.identifier, uuid: $made.id, title: $made.title, status: $name, url: $made.url} end' 2>/dev/null) || check=
  # A card made otherwise than asked is related to nothing.
  case $(printf '%s' "$check" | jq -r '.state' 2>/dev/null) in
    ok) ;;
    title) die "Linear made $(printf '%s' "$check" | jq -r "$PLAIN_DEF"' .id | plain'), but its answer shows it with another title than '$title'. Look at it in Linear.$unrelated" ;;
    status) die "Linear made $(printf '%s' "$check" | jq -r "$PLAIN_DEF"' .id | plain'), but its answer shows it in $(printf '%s' "$check" | jq -r "$PLAIN_DEF"' .now | plain'), not in $(printf '%s' "$place" | jq -r "$PLAIN_DEF"' .name | plain'). Look at it in Linear.$unrelated" ;;
    flow) die "Linear made $(printf '%s' "$check" | jq -r "$PLAIN_DEF"' .id | plain'), but its answer shows it without the $flow label of the $FLOW_GROUP group. The card is at $(printf '%s' "$check" | jq -r "$PLAIN_DEF"' .url | plain'): put the label on it there rather than run this again, which would make the card twice.${related:+ It is not related to $related_or either: $relate in Linear.}" ;;
    *) die "Linear's answer did not show the card made. Look in team $team's Backlog in Linear before you run this again, or the card may be made twice.${related:+ If it is there, it is not related to $related_or: $relate in Linear.}" ;;
  esac
  if [ -n "$related" ]; then
    id=$(printf '%s' "$check" | jq -r "$PLAIN_DEF"' .id | plain')
    url=$(printf '%s' "$check" | jq -r "$PLAIN_DEF"' .url | plain')
    # The card is made by now, so a failure from here on says so, with where
    # it is: running this again would make it twice.
    made_so="Made $id in $(printf '%s' "$check" | jq -r "$PLAIN_DEF"' .status | plain'), but"
    uuid=$(printf '%s' "$check" | jq -r '.uuid')
    # Each relation, in the order the cards were given, read back before the
    # next. recorded holds the cards related by now, and left the rest, from
    # the one being recorded on.
    left=$related
    # The ids are Linear's, with no spaces in them, one for each card, in the
    # same order.
    # shellcheck disable=SC2086
    set -- $related_ids
    for card in $related; do
      to=$1
      shift
      # SLICE_BLOCK records a relation of the kind its input names.
      vars=$(jq -cn --arg from "$uuid" --arg to "$to" '{input: {issueId: $from, relatedIssueId: $to, type: "related"}}')
      rel=$(linear_ask "$key" "$SLICE_BLOCK" "$vars" 2>&1) ||
        new_unrelated "$made_so" "could not record it as related to $card: $(first_sentence "$rel")" "$url" "$recorded" "$left"
      [ "$(printf '%s' "$rel" | jq -r --arg from "$uuid" --arg to "$to" '
          .issueRelationCreate.issueRelation | type == "object" and .type? == "related"
            and .issue.id? == $from and .relatedIssue.id? == $to' 2>/dev/null)" = true ] ||
        new_unrelated "$made_so" "Linear did not record it as related to $card, as its answer shows" "$url" "$recorded" "$left"
      recorded=${recorded:+$recorded }$card
      left=${left#"$card"}
      left=${left# }
    done
  fi
  if [ "$json" = 1 ]; then
    # flow is the label --flow put on, when it was given. related is the one
    # card's ID when one card was given, and a list when more were.
    printf '%s\n' "$check" | jq -c --arg flow "$flow" --arg related "$related" '
      ($related | split(" ") | map(select(. != ""))) as $cards
      | {id, title, status, url}
        + (if $flow == "" then {} else {flow: $flow} end)
        + (if ($cards | length) == 0 then {} elif ($cards | length) == 1 then {related: $cards[0]} else {related: $cards} end)'
  else
    printf '%s' "$check" | jq -r "$PLAIN_DEF"' "Made \(.id | plain) in \(.status | plain): \(.title | plain)", (.url | plain)'
    [ -z "$flow" ] ||
      say "$(printf '%s' "$check" | jq -r "$PLAIN_DEF"' .id | plain') has the $flow label of the $FLOW_GROUP group"
    for card in $related; do say "$id is now related to $card"; done
  fi
}
