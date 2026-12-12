# Linear: the Machine label on a card, which says in Linear's own board and
# list which machine holds the card. Sourced by cli/ocnus.
#
# The card's ocnus attachment says who holds it (linear-holder.sh), but only
# on an opened card. So the label follows the attachment: each write of it
# that names this machine as the holder puts this machine's label of the
# Machine group on the card (holder_sync at each hand-off, holder_approve for
# each sub-issue at the approval, and task pickup once its hold reads back,
# in handover.sh), and takes off any other label of that group. A write that
# ends the card's run, done with merged next (holder_sync), a handover's
# release (task_handover, in handover.sh), and the move of a sliced card
# none of whose slices is open any more, whose run ends with its last
# slice's (linear_move, in linear-move.sh), take every label of the group
# off.
#
# The label is named as this machine names itself in ocnus (machine_name, in
# machine.sh), and is the card's team's, or the workspace's when the team
# has none, as `linear type` finds a type (label_plan, in linear-write.sh).
# ocnus makes no label and no group: when the group or this machine's label
# is missing, a note says which and how to make it, and nothing is written.
# Nothing on the card but its labels of the Machine group is ever sent, so
# its other labels stay as they are.
#
# The release of an approved card takes its before build label of the
# Handover group off too (handover_label_off), which asked for that release,
# in the same way: that label alone is sent, and ocnus makes none.

# The label group whose labels name the machines.
MACHINE_GROUP=Machine

# The card's own question for its Machine label: the card, by its ID, which
# Linear finds archived too, as once its merge archived it; its labels; the
# labels named as this machine in the Machine group, the card's team's and
# the workspace's alone; and one label of that group at all, which tells a
# group that is missing from one that lacks this machine's label.
MACHINE_QUERY='query($card: String!, $team: String!, $machine: String!, $group: String!) {
  issue(id: $card) { id identifier labels(first: 100) { nodes { id name parent { name } } } }
  mine: issueLabels(first: 10, filter: {name: {eq: $machine}, parent: {name: {eq: $group}},
      or: [{team: {key: {eq: $team}}}, {team: {null: true}}]}) {
    nodes { id name team { key } }
  }
  group: issueLabels(first: 1, filter: {parent: {name: {eq: $group}},
      or: [{team: {key: {eq: $team}}}, {team: {null: true}}]}) {
    nodes { id }
  }
}'

# Put this machine's Machine label on the card, with on, or take every
# Machine label off it, with off: one question, and one change only when the
# card's labels of the group are not as they should be already, whose answer
# is read back. With on, any other machine's label comes off in the same
# change. It never fails what called it: each thing that goes wrong is a
# note on stderr (holder_note, in linear-holder.sh), and a machine with no
# name or no key (holder_on) asks Linear nothing. It says how it ended in
# HOLDER_LABELLED, for a write Linear refused that is kept for ocnus's watch
# to make (kept_run, in linear-kept.sh): done, when the labels are as they
# should be, or nothing was to be asked; missing, when the group or this
# machine's label is missing in Linear; or failed, when Linear could not be
# asked, refused the change or answered with what ocnus cannot read. Once
# Linear has the card's labels as they should be, a label kept for it before
# is replaced, never to be made (kept_label_done, in linear-kept.sh).
#   holder_label <card ID, in upper case> <on|off>
HOLDER_LABELLED=''
holder_label() {
  local card=$1 how=$2 me vars data plan add remove saved lost want=''
  HOLDER_LABELLED=failed
  me=$(holder_on) || { HOLDER_LABELLED=done; return 0; }
  [ "$how" = off ] || want=$me
  vars=$(jq -cn --arg card "$card" --arg team "${card%-*}" --arg machine "$me" --arg group "$MACHINE_GROUP" \
    '{card: $card, team: $team, machine: $machine, group: $group}' 2>/dev/null) || {
    holder_note "could not put the question about $card's $MACHINE_GROUP label together, so it was left as it is in Linear."
    return 0
  }
  if ! data=$(linear_ask "$LINEAR_API_KEY" "$MACHINE_QUERY" "$vars" 2>&1); then
    holder_note "could not ask Linear for $card's $MACHINE_GROUP label, so it was left as it is: $(first_sentence "$data")."
    return 0
  fi
  # What to add and take off: state ok, nogroup when neither the card's team
  # nor the workspace has a label in the group, or nolabel when this
  # machine's is not among them. Off needs neither.
  plan=$(printf '%s' "$data" | jq -c --arg team "${card%-*}" --arg card "$card" --arg group "$MACHINE_GROUP" \
    --arg how "$how" '
    if (.issue | type) != "object" or .issue.identifier != $card or (.issue.labels.nodes | type) != "array"
      then error("not the card")
    else .issue as $c
      | ([$c.labels.nodes[] | select(.parent.name? == $group)]) as $same
      | ([.mine.nodes[]? | select(type == "object")]) as $named
      | (if $how == "off" then {}
         else (([$named[] | select(.team.key? == $team)] + [$named[] | select(.team == null)]) | .[0]) end) as $found
      | if $found == null then
          (if ([.group.nodes[]?] | length) == 0 then {state: "nogroup"} else {state: "nolabel"} end)
        else
          {state: "ok", id: $c.id,
           add: (if $found.id == null or any($same[]; .id == $found.id) then [] else [$found.id] end),
           remove: [$same[] | select(.id != $found.id) | .id],
           keep: [$c.labels.nodes[] | select(.parent.name? != $group) | .name]}
        end
    end' 2>/dev/null) || plan=''
  case $(printf '%s' "$plan" | jq -r '.state' 2>/dev/null) in
    ok) ;;
    nogroup)
      HOLDER_LABELLED=missing
      holder_note "Linear has no label group called $MACHINE_GROUP in team ${card%-*} or the workspace, so $card carries no $MACHINE_GROUP label. ocnus makes no label and no group: make a label group called $MACHINE_GROUP in Linear, with a label in it named $me, as this machine names itself in ocnus."
      return 0 ;;
    nolabel)
      HOLDER_LABELLED=missing
      holder_note "Linear's $MACHINE_GROUP label group has no label named $me, as this machine names itself in ocnus, in team ${card%-*} or the workspace, so $card carries no $MACHINE_GROUP label. ocnus makes no label: add a label named $me to the $MACHINE_GROUP group in Linear."
      return 0 ;;
    *)
      holder_note "Linear's answer about $card's $MACHINE_GROUP label was not one ocnus can read, so it was left as it is."
      return 0 ;;
  esac
  add=$(jq -c '.add' <<< "$plan")
  remove=$(jq -c '.remove' <<< "$plan")
  [ "$add" != '[]' ] || [ "$remove" != '[]' ] || { HOLDER_LABELLED=done; kept_label_done "$card"; return 0; }
  if ! data=$(linear_update "$LINEAR_API_KEY" "$(jq -r '.id' <<< "$plan")" \
      "$(jq -cn --argjson add "$add" --argjson remove "$remove" \
        '{} + (if $add == [] then {} else {addedLabelIds: $add} end) + (if $remove == [] then {} else {removedLabelIds: $remove} end)')" \
      'labels(first: 100) { nodes { name parent { name } } }' 2>&1); then
    holder_note "could not change $card's $MACHINE_GROUP label in Linear, so it was left as it is: $(first_sentence "$data")."
    return 0
  fi
  HOLDER_LABELLED=done
  kept_label_done "$card"
  # What Linear says the card now has: this machine's label alone, or none.
  saved=$(printf '%s' "$data" | jq -r --arg group "$MACHINE_GROUP" \
    '[.issueUpdate.issue.labels.nodes[]? | select(.parent.name? == $group) | .name] | join(", ")' 2>/dev/null) || saved='?'
  [ "$saved" = "$want" ] ||
    holder_note "Linear did not save $card's $MACHINE_GROUP label as ${want:-none}: its $MACHINE_GROUP labels are now '${saved:-none}'. Look at $card in Linear."
  # And the card's other labels are all still there.
  lost=$(printf '%s' "$data" | jq -r --argjson keep "$(jq -c '.keep' <<< "$plan")" \
    '$keep - [.issueUpdate.issue.labels.nodes[]?.name] | join(", ")' 2>/dev/null) || lost='its other labels'
  [ -z "$lost" ] ||
    holder_note "Linear changed $card's $MACHINE_GROUP label, but its answer shows the card without $lost. Look at $card in Linear."
  return 0
}

# The card's question for its labels, by its ID, which Linear finds
# archived too, each with the group it is in.
HANDOVER_LABEL_QUERY='query HandoverLabel($card: String!) {
  issue(id: $card) { id identifier labels(first: 100) { nodes { id name parent { name } } } }
}'

# Take the before build label of the Handover group
# (HANDOVER_LABEL_GROUP, in linear.sh) off the card, once task handover has
# released it at its approval (task_handover, in handover.sh), since the
# label asked for that release and it is done: one question, and one change
# only when the card has the label, which sends removedLabelIds alone, so
# that its other labels stay as they are, and whose answer is read back.
# Like holder_label, it never fails what called it: each thing that goes
# wrong is a note on stderr, and a machine with no name or no key
# (holder_on) asks Linear nothing.
#   handover_label_off <card ID, in upper case>
handover_label_off() {
  local card=$1 vars data plan remove saved lost what="the $HANDOVER_BEFORE_BUILD label of the $HANDOVER_LABEL_GROUP group"
  holder_on >/dev/null || return 0
  vars=$(jq -cn --arg card "$card" '{card: $card}' 2>/dev/null) || {
    holder_note "could not put the question about $card's labels together, so $what was left on it in Linear: take it off there."
    return 0
  }
  if ! data=$(linear_ask "$LINEAR_API_KEY" "$HANDOVER_LABEL_QUERY" "$vars" 2>&1); then
    holder_note "could not ask Linear for $card's labels, so $what was left on it, if it has it: $(first_sentence "$data"). Take it off in Linear."
    return 0
  fi
  plan=$(printf '%s' "$data" | jq -c --arg card "$card" --arg group "$HANDOVER_LABEL_GROUP" --arg label "$HANDOVER_BEFORE_BUILD" '
    if (.issue | type) != "object" or .issue.identifier != $card or (.issue.labels.nodes | type) != "array"
      then error("not the card")
    else .issue as $c
      | {id: $c.id,
         remove: [$c.labels.nodes[] | select(.parent.name? == $group and .name == $label) | .id],
         keep: [$c.labels.nodes[] | select((.parent.name? == $group and .name == $label) | not) | .name]}
    end' 2>/dev/null) || plan=''
  remove=$(jq -c '.remove | if type == "array" then . else error("no list") end' <<< "$plan" 2>/dev/null) || {
    holder_note "Linear's answer about $card's labels was not one ocnus can read, so $what was left on it, if it has it. Take it off in Linear."
    return 0
  }
  [ "$remove" != '[]' ] || return 0
  if ! data=$(linear_update "$LINEAR_API_KEY" "$(jq -r '.id' <<< "$plan")" \
      "$(jq -cn --argjson remove "$remove" '{removedLabelIds: $remove}')" \
      'labels(first: 100) { nodes { name parent { name } } }' 2>&1); then
    holder_note "could not take $what off $card in Linear: $(first_sentence "$data"). Take it off there."
    return 0
  fi
  # What Linear says the card now has: no such label.
  saved=$(printf '%s' "$data" | jq -r --arg group "$HANDOVER_LABEL_GROUP" --arg label "$HANDOVER_BEFORE_BUILD" '
    if (.issueUpdate.issue.labels.nodes | type) != "array" then "?"
    else [.issueUpdate.issue.labels.nodes[] | select(.parent.name? == $group and .name == $label)] | length end' 2>/dev/null) || saved='?'
  [ "$saved" = 0 ] ||
    holder_note "Linear did not save $card without $what. Look at $card in Linear, and take it off there."
  # And the card's other labels are all still there.
  lost=$(printf '%s' "$data" | jq -r --argjson keep "$(jq -c '.keep' <<< "$plan")" \
    '$keep - [.issueUpdate.issue.labels.nodes[]?.name] | join(", ")' 2>/dev/null) || lost='its other labels'
  [ -z "$lost" ] ||
    holder_note "Linear took $what off $card, but its answer shows the card without $lost. Look at $card in Linear."
  return 0
}
