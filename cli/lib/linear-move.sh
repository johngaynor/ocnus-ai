# Linear: moving a card, and cmd_linear, which runs each `ocnus linear`
# command. Sourced by cli/ocnus.
#
# ocnus moves a card at four points: the hand-off that records the
# human's approval moves it, and each of its sub-issues, to its team's first
# not-started status; `task start` moves it to its team's first started
# status; `sdlc-pr` runs `linear move <card> review` once every pull request
# for it is open, which moves it to the last started status; and the hand-off
# that records its merge moves it to the first completed one. A slice's
# start and its merge move the card it was sliced from too: its start to the
# first started status, and its merge to the first completed one once every
# one of that card's sub-issues is closed. The status is picked by its kind
# and its place in the team's order, never by its name, which each team
# chooses. A card only moves forward, so a person who has moved it further on
# by hand is never undone, and a card that is done, canceled or a duplicate
# is never moved at all.
#
# A team can choose another status at each of those moves, and at three more
# that move no card by ocnus's own rule, by its name, or to leave its cards
# where they are (moves.sh): written-up, when the write-up phase asks the
# human to approve the card, approved, started, built, when the build step
# hands off done, reviewed, when the review step does, prs-open, the move
# sdlc-pr makes with review, and merged, the merge's. Each card goes by its
# own team's map, so a sub-issue the approval moves, and the card a slice was
# sliced from at the slice's start and its merge, go by theirs. The rules
# above hold for the status a team names too. A card that ends with nothing
# merged, such as a researched card once it is closed, goes to its team's
# first completed status whatever its map says (completed, in linear_move).
#
# `linear move <card> canceled` is the one move that does not go forward, and
# no team's map changes it: it takes a card that is still open to its team's
# first canceled status, as the build phase's agent does once the human has
# it cancel a slice built on a pull request closed without merging
# (prompts/task-build.md), and as the end of a card the human said to cancel
# before it was built does, with closed: canceled (task_handoff, in
# handoff.sh).

# The kinds of status a card moves through, in order. A card in a completed
# status, or one of any other kind, is closed.
MOVE_ORDER='{"triage":0,"backlog":1,"unstarted":2,"started":3,"completed":4}'

# A card in a move's question: its ids and its status.
MOVE_FIELDS='id identifier state { id name type position }'
# The question for a move: the card, its status, and its team's statuses.
MOVE_QUERY='query($team: String!, $number: Float!) {
  issues(first: 1, filter: {team: {key: {eq: $team}}, number: {eq: $number}}) {
    nodes { '$MOVE_FIELDS'
      team { states(first: 250) { nodes { id name type position } } } }
  }
}'
# Set PARENT_QUERY. It is built from READ_SUBS, which linear-read.sh sets,
# so it is set here when a card is moved, not as this file loads, which lets
# this file load alone. move_plans calls it first.
#   move_values
move_values() {
  # The question for a start's move and a merge's, which move a slice's parent
  # too: the same, and the card's parent with its status, its team's statuses
  # and its sub-issues with the kind of status each is in, so that the merge can
  # tell whether they are all closed. A card with no parent has null there.
  PARENT_QUERY='query($team: String!, $number: Float!) {
  issues(first: 1, filter: {team: {key: {eq: $team}}, number: {eq: $number}}) {
    nodes { '$MOVE_FIELDS'
      team { states(first: 250) { nodes { id name type position } } }
      parent { '$MOVE_FIELDS'
        team { states(first: 250) { nodes { id name type position } } }
        children(first: '$READ_SUBS') { nodes { identifier state { type } } pageInfo { hasNextPage } } } }
  }
}'
}
# The question for the approval's move, which moves the card's sub-issues
# too: the same, and each sub-issue with its status and its own team's
# statuses. Linear caps what one question may cost, and each sub-issue's
# statuses count again, so fewer are asked for than for the card itself.
APPROVED_QUERY='query($team: String!, $number: Float!) {
  issues(first: 1, filter: {team: {key: {eq: $team}}, number: {eq: $number}}) {
    nodes { '$MOVE_FIELDS'
      team { states(first: 250) { nodes { id name type position } } }
      children(first: 50) { nodes { '$MOVE_FIELDS'
        team { states(first: 50) { nodes { id name type position } } } } } }
  }
}'

# From the answer to MOVE_QUERY, PARENT_QUERY or APPROVED_QUERY, on stdin,
# what to do with each card: a list of {card, plan}, the card first and then,
# for approved, each of its sub-issues, or for started, merged and completed,
# its parent, if it has one, marked parent: true; or "none" when Linear has no
# such card. $card is the card's ID, $to is where to move to, written-up,
# approved, started, built, reviewed, review, merged, completed or canceled,
# $order is MOVE_ORDER, and $map holds what each team's map says for this
# move, by the team's key, like {"ACME": "QA", "XYZ": "leave"}: a status's
# name, leave, or, for a team whose map cannot be read, {"why": <why>}
# (move_map). A card goes by its own team's entry, the team its ID starts
# with. One whose team names a status moves to that team's status of that
# name, or else to its one status of that name in any case; one whose team has
# neither is "missing". One whose team says leave has the plan "leave", and
# one whose team's map cannot be read "badmap", with why: neither is moved.
# Any other card's target is the status of the move's kind that comes first in
# the card's team's order (approved is the first unstarted one, and merged, a
# pull request's merge, the first completed one, as completed is, where a card
# that merged nothing goes); for review it is the started status that comes
# last, which in a team with one started status is that one. written-up, built
# and reviewed have no kind: a card moves at them only by its team's map, and
# linear_move asks for no plan without one. A card moves only when the target
# is further along: a later kind, or a later place within the same kind; but
# to canceled, which is no place in that order and which no team maps, a card
# moves from any status it is open in, and only the card itself. For merged
# and completed, a parent that would move stays instead while any of its
# sub-issues other than the card is open, with a plan of "open" naming them
# and how many it has in all; and one with more sub-issues than were read is
# "unread", since one of the rest may be open. An answer with a card in it
# that cannot be read did not come from Linear, so none is moved.
#
# At merged, $landed is what the store holds of the merges, for a parent of
# a team with a map: {teams, merged}, the teams with a map and every card
# whose merge is recorded (move_landed). Such a parent's slice whose merge
# is recorded counts as closed, wherever its team's map has put it, and
# once none is open the parent's entry has whole: true, whatever its plan,
# so that linear_move records the parent's own merge.
MOVE_PLAN='
  def place: (.position | numbers) // 1000000;
  def card_id: if (.identifier | type) != "string" or (.identifier | test("^[A-Za-z][A-Za-z0-9]*-[0-9]+$") | not)
    then error("unreadable") else .identifier | ascii_upcase end;
  (if $to == "review" then "started" elif $to == "approved" then "unstarted"
   elif $to == "merged" then "completed" else $to end) as $kind
  | def plan($id):
      .state as $now
      | if (.id | type) != "string" or ($now.id? | type) != "string"
          or ($now.type? | type) != "string" or (.team.states.nodes? | type) != "array"
        then error("unreadable") else . end
      | ($map[$id | split("-") | .[0]] // null) as $named
      | (if $named == null then
           [.team.states.nodes[] | select(.type == $kind and (.id | type) == "string")]
           | sort_by(place) | if $to == "review" then last else first end
         elif ($named | type) != "string" or $named == "leave" then null
         else
           [.team.states.nodes[] | select((.id | type) == "string" and (.name | type) == "string")] as $all
           | [$all[] | select(.name == $named)] as $same
           | [$all[] | select((.name | ascii_downcase) == ($named | ascii_downcase))] as $alike
           | if ($same | length) > 0 then $same[0] elif ($alike | length) == 1 then $alike[0] else null end
         end) as $target
      | if ($named | type) == "object" then {state: "badmap", why: ($named.why | tostring)}
        elif $named == "leave" then {state: "leave"}
        elif $target == null and $named != null then {state: "missing", name: $named}
        elif $target == null then {state: "notarget"}
        elif $now.id == $target.id then {state: "there", now: $now.name}
        elif $order[$now.type] == null or $now.type == "completed" then {state: "closed", now: $now.name}
        elif $to == "canceled" or $order[$target.type] > $order[$now.type]
          or ($target.type == $now.type and ($target | place) > ($now | place))
          then {state: "move", id: .id, to: $target.id, name: $target.name, was: $now.name}
        else {state: "past", now: $now.name, name: $target.name}
        end;
  if (.issues.nodes | type) != "array" then error("no list of cards")
  elif (.issues.nodes | length) == 0 then "none"
  else .issues.nodes[0]
    | [{card: $card, plan: plan($card)}]
      + if $to != "approved" then []
        elif (.children.nodes | type) != "array" then error("no list of sub-issues")
        else [.children.nodes[] | card_id as $id | {card: $id, plan: plan($id)}]
        end
      + if ($to != "started" and $to != "merged" and $to != "completed") or .parent == null then []
        else .parent | card_id as $parent | plan($parent) as $plan
          | (($parent | split("-") | .[0]) as $team | $to == "merged" and any($landed.teams[]; . == $team)) as $whole
          | if $to == "started" or ($plan.state != "move" and ($whole | not))
              then [{card: $parent, plan: $plan, parent: true}]
            elif (.children.nodes | type) != "array" or (.children.pageInfo.hasNextPage | type) != "boolean"
              then error("no list of sub-issues")
            else [.children.nodes[]
                | if (.state.type? | type) != "string" then error("unreadable") else . end
                | {id: card_id, type: .state.type}] as $subs
              | [$subs[] | select(.id != $card and $order[.type] != null and .type != "completed")
                  | select(($whole and (.id as $id | any($landed.merged[]; . == $id))) | not) | .id] as $open
              | if .children.pageInfo.hasNextPage
                  then [{card: $parent, plan: (if $plan.state == "move" then {state: "unread"} else $plan end), parent: true}]
                elif ($open | length) > 0
                  then [{card: $parent, parent: true,
                         plan: (if $plan.state == "move" then {state: "open", now: $plan.was, open: $open, total: ($subs | length)}
                           else $plan end)}]
                else [{card: $parent, plan: $plan, parent: true} + (if $whole then {whole: true} else {} end)]
                end
            end
        end
  end'

# What each team's map says for a move, for MOVE_PLAN, as one line of JSON:
# the map given, which holds the entry of the card's own team, $4, when it
# has one, with that of each other team that has a card in Linear's answer
# to the move's question, a sub-issue's at the approval and the parent's at
# a slice's start and its merge. A team that maps nothing for the move has no entry, and
# one whose map cannot be read has why, so that its cards alone are not
# moved (moves_entry).
#   move_map <Linear's answer> <move> <the map so far, as JSON> <the card's team>
move_map() {
  local data=$1 move=$2 map=$3 own=$4 teams team entry why more
  teams=$(printf '%s' "$data" | jq -r '.issues.nodes[0]? | objects
    | [(.children.nodes[]?.identifier?), .parent.identifier?]
    | map(strings | ascii_upcase | select(test("^[A-Z][A-Z0-9]*-[0-9]+$")) | sub("-[0-9]+$"; ""))
    | unique | .[]' 2>/dev/null) || teams=''
  for team in $teams; do
    [ "$team" != "$own" ] || continue
    if entry=$(moves_entry "$team" "$move" 2>&1); then
      [ "$entry" != null ] || continue
      more=$(jq -cn --argjson map "$map" --arg team "$team" --argjson entry "$entry" '$map + {($team): $entry}' 2>/dev/null) &&
        map=$more
    else
      why=${entry#ocnus: }
      more=$(jq -cn --argjson map "$map" --arg team "$team" --arg why "${why//$'\n'/ }" '$map + {($team): {why: $why}}' 2>/dev/null) &&
        map=$more
    fi
  done
  printf '%s\n' "$map"
}

# Ask Linear what to do with a card and, for approved, its sub-issues, or for
# started, merged and completed, its parent, and print the list MOVE_PLAN
# makes, as one line of JSON; or stop and say why. The map is MOVE_PLAN's
# $map: what the card's own team's map says for this move, by the team's
# key, or none. At a move a team can map that takes other cards with the
# card, what each of their teams' maps says is added once Linear has named
# them (move_map), unless the settings file holds no map at all. At merged,
# so is what the store holds of the merges, MOVE_PLAN's $landed
# (moves_landed, in moves.sh).
#   move_plans <card ID, in upper case> <written-up|approved|started|built|reviewed|review|merged|completed|canceled> [<the map, as JSON>]
move_plans() {
  local card=$1 to=$2 map=${3:-'{}'} query=$MOVE_QUERY key vars data plans move landed='{"teams":[],"merged":[]}'
  move_values
  case $to in
    approved) query=$APPROVED_QUERY ;;
    started | merged | completed) query=$PARENT_QUERY ;;
  esac
  linear_tools
  key=$(linear_saved_key) || exit 1
  vars=$(jq -cn --arg team "${card%-*}" --arg number "${card##*-}" \
    '{team: $team, number: ($number | tonumber)}' 2>/dev/null) ||
    die "'$card' is not a card ID like ABC-122."
  data=$(linear_ask "$key" "$query" "$vars") || exit 1
  move=$(move_of "$to")
  if is_mapped_move "$move" && move_takes_others "$move" && moves_any; then
    map=$(move_map "$data" "$move" "$map" "${card%-*}")
  fi
  [ "$to" != merged ] || ! moves_any || landed=$(moves_landed)
  plans=$(printf '%s' "$data" |
    jq -c --arg card "$card" --arg to "$to" --argjson order "$MOVE_ORDER" --argjson map "$map" \
      --argjson landed "$landed" "$MOVE_PLAN" 2>/dev/null) || plans=
  case $plans in
    '['*) printf '%s\n' "$plans" ;;
    '"none"') die "Linear has no card $card that the saved key can see." ;;
    *) die "Linear's answer was not one ocnus can read. Something between this machine and Linear may be answering for it." ;;
  esac
}

# Move one card by its plan from MOVE_PLAN, and read the change back: the
# card has to be in the status asked for. It says where the card is now, or
# stops and says why it was not moved. A parent whose other slices are open
# stays where it is, which is not a failure, and neither is a card whose
# team's map leaves it where it is. A card whose team's map names a status
# the team does not have is not moved, and that is one, as is a card whose
# team's map cannot be read.
#   move_by_plan <card ID> <its plan, as JSON> <written-up|approved|started|built|reviewed|review|completed|canceled>
move_by_plan() {
  local card=$1 plan=$2 kind key data saved
  case $3 in
    approved) kind=unstarted ;;
    review) kind=started ;;
    *) kind=$3 ;;
  esac
  case $(printf '%s' "$plan" | jq -r '.state' 2>/dev/null) in
    move) ;;
    leave) say "$card stays where it is: team ${card%-*}'s map leaves it there at $(move_of "$3")"; return ;;
    badmap) die "$(printf '%s' "$plan" | jq -r '.why')" ;;
    there) say "$card is in $(printf '%s' "$plan" | jq -r '.now') already"; return ;;
    past) say "$card stays in $(printf '%s' "$plan" | jq -r '.now'), which is past $(printf '%s' "$plan" | jq -r '.name'): a card only moves forward"; return ;;
    closed) say "$card stays in $(printf '%s' "$plan" | jq -r '.now'), which is closed: a card that is done or canceled is never moved"; return ;;
    open) say "$card stays in $(printf '%s' "$plan" | jq -r '
        (.open | length) as $n
        | "\(.now): \($n) of its \(.total) slices \(if $n == 1 then "is" else "are" end) still open (\(.open | join(", ")))"')"
      return ;;
    unread) die "it has more than $READ_SUBS sub-issues, more than ocnus reads" ;;
    missing) die "team ${card%-*} has no status named $(printf '%s' "$plan" | jq -r '.name'), which its map names for $(move_of "$3")" ;;
    notarget) die "team ${card%-*} has no $kind status in Linear." ;;
    *) die "Linear's answer was not one ocnus can read. Something between this machine and Linear may be answering for it." ;;
  esac
  key=$(linear_saved_key) || exit 1
  data=$(linear_update "$key" "$(printf '%s' "$plan" | jq -r '.id')" \
    "$(printf '%s' "$plan" | jq -c '{stateId: .to}')" 'state { id name }') || exit 1
  # What Linear says the card is in now: the status asked for.
  saved=$(printf '%s' "$data" | jq -r '.issueUpdate.issue.state.id // empty' 2>/dev/null) || saved=
  [ "$saved" = "$(printf '%s' "$plan" | jq -r '.to')" ] ||
    die "Linear did not save $card in $(printf '%s' "$plan" | jq -r '.name'): its answer shows it in $(printf '%s' "$data" | jq -r '.issueUpdate.issue.state.name // "no status"' 2>/dev/null || printf 'no status'). Look at the card in Linear."
  say "$card moved to $(printf '%s' "$plan" | jq -r '.name') in Linear (it was $(printf '%s' "$plan" | jq -r '.was'))"
}

# What linear_move says of a card it could not move: the card's ID, then this,
# then why. A line it says of a card that moved, or stays, never matches.
NOT_MOVED_RE='^([A-Z][A-Z0-9]*-[0-9]+) was not moved in Linear(: (.*))?$'

# Move a card forward to its team's first status of a kind, or for review its
# last started one, or leave it where it is and say why. For approved, each of
# the card's sub-issues is moved after it the same way, by its own team's
# statuses: each card on its own, so one that stays or cannot be moved never
# keeps another from moving. For started, merged and completed, the card's
# parent, if it has one, is moved after it the same way, by its own team's
# statuses; for merged and completed only once the card itself is closed, so
# a card that was not moved leaves its parent untried, and only once every
# other sub-issue of the parent is closed too. It says one line for each
# card: where it is now, or "<card> was not moved in Linear: <why>". It
# returns 1 when a card was not moved; when Linear cannot be asked, that is
# the card itself. For canceled the card alone is moved, to its team's first
# canceled status, from any status it is open in, and no team's map changes
# it.
#
# merged is a pull request's merge, and completed the end of a card that
# merged nothing, such as a researched card's close: both go to the team's
# first completed status by ocnus's own rule, and completed whatever the map
# says. At a move a team can map, every one but completed, the card goes by
# its own team's map first (moves.sh): written-up, approved, started, built,
# reviewed, review, which is prs-open, and merged. No map at written-up,
# built and reviewed, which move no card by ocnus's own rule, keeps the card
# where it is, and says so, asking Linear nothing. So does leave at a move
# that moves the card alone. At approved, started and merged, which take
# other cards with the card, Linear is asked all the same, for those cards go
# by their own teams' maps (move_plans), and a card whose team's map says
# leave stays where it is, with a line that says so. A status's name is the
# card's target, which MOVE_PLAN finds by that name. A map that cannot be
# read moves no card of its team, and says why.
#
# A sliced card of a team with a map counts as merged once none of its
# slices is open, a slice whose merge is recorded counting as closed
# (MOVE_PLAN): at merged, given the space the merge was recorded in, the
# sliced card's own merge is recorded there too, whatever became of the
# moves (merge_whole, in handoff.sh), with a line that says so. Such a card,
# and one moved to its completed status at merged or completed with none of
# its slices open, has ended its run with its last slice's, so its Machine
# label comes off (holder_label, in linear-machine.sh).
#   linear_move <card ID, in upper case> <written-up|approved|started|built|reviewed|review|merged|completed|canceled> [<space>]
linear_move() {
  local card=$1 to=$2 space=${3:-} plans each out id role plan failed=0 card_failed=0 move entry map='{}' moved=0
  move=$(move_of "$to")
  if is_mapped_move "$move"; then
    if ! entry=$(moves_entry "${card%-*}" "$move" 2>&1); then
      out=${entry#ocnus: }
      say "$card was not moved in Linear${out:+: ${out//$'\n'/ }}"
      return 1
    fi
    case $entry in
      null)
        if ! move_has_rule "$move"; then
          say "$card stays where it is: team ${card%-*}'s map names no status for $move"
          return 0
        fi ;;
      *)
        if [ "$entry" = '"leave"' ] && ! move_takes_others "$move"; then
          say "$card stays where it is: team ${card%-*}'s map leaves it there at $move"
          return 0
        fi
        map=$(jq -cn --arg team "${card%-*}" --argjson to "$entry" '{($team): $to}') ;;
    esac
  fi
  if ! plans=$(move_plans "$card" "$to" "$map" 2>&1); then
    out=${plans#ocnus: }
    say "$card was not moved in Linear${out:+: ${out//$'\n'/ }}"
    return 1
  fi
  # One line for each card: its ID, whether it is the card's parent, and a
  # parent none of whose slices is open at merged is whole, then its plan.
  each=$(printf '%s' "$plans" |
    jq -r '.[] | .card + " "
      + (if .parent != true then "card" elif .whole == true then "whole" else "parent" end)
      + " " + (.plan | tojson)' 2>/dev/null) || each=
  if [ -z "$each" ]; then
    say "$card was not moved in Linear: Linear's answer was not one ocnus can read"
    return 1
  fi
  while read -r id role plan; do
    [ -n "$id" ] || continue
    moved=0
    if [ "$role" != card ] && { [ "$to" = merged ] || [ "$to" = completed ]; } && [ "$card_failed" = 1 ]; then
      say "$id was not moved in Linear: its slice $card was not moved"
      failed=1
    elif out=$(move_by_plan "$id" "$plan" "$to" 2>&1); then
      say "$out"
      moved=1
    else
      out=${out#ocnus: }
      say "$id was not moved in Linear${out:+: ${out//$'\n'/ }}"
      failed=1
      [ "$role" != card ] || [ "$id" != "$card" ] || card_failed=1
    fi
    [ "$role" != whole ] || [ -z "$space" ] || merge_whole "$space" "$id" "$card"
    # A parent's run ends with its last open slice's, which no hand-off of
    # its own records: once it counts as merged (whole), or has moved to its
    # completed status, none of its slices being open, no machine holds it,
    # so its Machine label comes off (holder_label, in linear-machine.sh).
    if [ "$role" = whole ] ||
        { [ "$role" = parent ] && [ "$moved" = 1 ] && { [ "$to" = merged ] || [ "$to" = completed ]; } &&
          [ "$(jq -r '.state' <<< "$plan" 2>/dev/null)" = move ]; }; then
      holder_label "$id" off
    fi
  done <<< "$each"
  return "$failed"
}

# The first sentence of a message from die, on one line, with no "ocnus: "
# before it. The rest of such a message is often advice for a command that
# stops, such as to run it again, which is wrong for a step that goes on.
first_sentence() {
  local why=$1
  why=${why#ocnus: }; why=${why%%$'\n'*}; why=${why%%. *}; why=${why%.}
  printf '%s' "$why"
}

# Move a card as linear_move does, for a command whose own work is done by
# then and must not be undone by Linear: it never stops. It prints what
# linear_move said, one line for each card, with only the first sentence of
# why a card was not moved, and returns 1 when a card was not moved. The
# space, at merged, is the one the merge was recorded in (linear_move).
#   linear_move_note <card ID, in upper case> <written-up|approved|started|built|reviewed|merged|completed|canceled> [<space>]
linear_move_note() {
  local out line rc=0
  out=$(linear_move "$1" "$2" "${3:-}" 2>&1) || rc=1
  while IFS= read -r line; do
    if [[ $line =~ $NOT_MOVED_RE ]] && [ -n "${BASH_REMATCH[3]}" ]; then
      say "${BASH_REMATCH[1]} was not moved in Linear: $(first_sentence "${BASH_REMATCH[3]}")"
    else
      say "$line"
    fi
  done <<< "$out"
  return "$rc"
}

# The places `linear move` takes a card to, in the order a card goes through
# them, then canceled, where one stops instead. done is the first completed
# status, where the merge of a pull request takes a card, which linear_move
# calls merged.
MOVE_WORDS='approved started review done canceled'

# Move a card forward in Linear, by the rules of linear_move: approved is its
# team's first not-started status (Todo in Lab, Ready for Dev in PHY), and
# each of its sub-issues' too; started is its team's first started status,
# review its last started one (In Review in Lab and PHY), and done its first
# completed one. For a slice, started and done move the card it was sliced
# from too, done only once every one of that card's sub-issues is closed.
# Moving the card is the whole of this command, unlike in `task start` and
# `task handoff`, so a move that cannot be made stops it, saying which card
# was not moved, and why. A card that is there already, further on or closed
# stays where it is, and so does a parent with slices still open, and that is
# not a failure. approved, started, review, the move sdlc-pr makes once
# every pull request is open, which is prs-open, and done, which is merged,
# go by each card's own team's map for that move, when it has one
# (moves.sh): a name its team no longer has stops it too, and leave is not a
# failure. No space is named, so the merge of a sliced card's last open
# slice is not recorded here (linear_move).
# failure. canceled is its team's first canceled status (Canceled in Lab),
# which no map changes: the card alone moves there, from any status it is
# open in, and one that is done, canceled or a duplicate already stays where
# it is.
#   ocnus linear move <card> <approved|started|review|done|canceled>
linear_move_cmd() {
  local card=${1:-} word=${2:-} to out line
  [ "$#" -eq 2 ] ||
    die "usage: ocnus linear move <card> <$(printf '%s' "$MOVE_WORDS" | tr ' ' '|')>, like: ocnus linear move ABC-122 review"
  [[ $card =~ $CARD_RE ]] || die "'$card' is not a card ID like ABC-122."
  card=$(printf '%s' "$card" | tr '[:lower:]' '[:upper:]')
  in_list "$word" "$MOVE_WORDS" ||
    die "'$word' is not a place a card moves to. A card moves to one of: $MOVE_WORDS."
  to=$word
  [ "$word" != done ] || to=merged
  if out=$(linear_move "$card" "$to" 2>&1); then
    say "$out"
    return
  fi
  # What happened to each card is said, a card that was not moved as an
  # error, and then the command stops.
  while IFS= read -r line; do
    if [[ $line =~ $NOT_MOVED_RE ]]; then printf 'ocnus: %s\n' "$line" >&2
    else say "$line"
    fi
  done <<< "$out"
  exit 1
}

cmd_linear() {
  case ${1:-} in
    key) shift; linear_key "$@" ;;
    type) shift; linear_type "$@" ;;
    section) shift; linear_section "$@" ;;
    slices) shift; linear_slices "$@" ;;
    block) shift; linear_block "$@" ;;
    comment) shift; linear_comment_cmd "$@" ;;
    relate) shift; linear_relate "$@" ;;
    unrelate) shift; linear_unrelate "$@" ;;
    new) shift; linear_new "$@" ;;
    edit) shift; linear_edit "$@" ;;
    move) shift; linear_move_cmd "$@" ;;
    read) shift; linear_read "$@" ;;
    search) shift; linear_search "$@" ;;
    place) shift; linear_place "$@" ;;
    archive) shift; linear_archive_cmd "$@" ;;
    moves) shift; linear_moves_cmd "$@" ;;
    usage) shift; linear_usage "$@" ;;
    *) die "usage: ocnus linear key, or: ocnus linear read <card> [--json], or: ocnus linear search <space> <word>..., or: ocnus linear search --all <word>..., or: ocnus linear place <card> [--json], or: ocnus linear type <card> <feat|fix|chore>, or: ocnus linear section <card> <Research|Specification|Plan|Breakdown|Review> [--replace], or: ocnus linear slices <card>, or: ocnus linear block <card> <blocker>..., or: ocnus linear comment <card>, or: ocnus linear relate <card> <other>..., or: ocnus linear unrelate <card> <other>..., or: ocnus linear new <space> [--team <team>] [--related <card>]... [--flow quick|research] [--json] <title>, or: ocnus linear edit <card> [--title <title>] [--description], or: ocnus linear move <card> <approved|started|review|done|canceled>, or: ocnus linear archive [on|off|--json], or: ocnus linear moves <team> [<move> <status|leave|--clear>], or: ocnus linear usage [--json] (see: ocnus help)" ;;
  esac
}
