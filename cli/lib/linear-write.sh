# Linear: the card skills' writes. Sourced by cli/ocnus.
#
# The card skills write four things: a card's type label, a section of its
# description, its slices, the sub-issues sdlc-breakdown makes of it, and the
# cards that block a card. Each is one command here, so that it goes the same
# way on every run, and each reads back what Linear saved before it says it
# is done. The slices and the blockers are the only things created; nothing
# else in Linear is changed, and nothing is removed.
#
# One more write is here that no skill makes: `task new --quick` puts the
# quick label of the Flow group on a card that has no Flow label, and `task
# new --research` its research label (linear_flow_mark), so that no agent
# ever sets or changes that label. It
# finds the label as `linear type` finds a type (label_plan), and reads back
# what Linear saved too, but it never stops.

# The types a card can have, each the start of the card's branch name.
# research was a type too, which named no branch, and is the research label
# of the Flow group now (FLOW_GROUP, in linear.sh): linear type refuses it.
# A card still typed research in Linear still starts its write-up at the
# research step (task_new, in task.sh), and `task start` refuses it.
BRANCH_TYPES='feat fix chore'

# Change a card: its fields as Linear's IssueUpdateInput names them, in $2 as
# JSON. Linear's answer gives back what is asked for in $3.
#   linear_update <key> <the card's id> <input, as JSON> <fields to read back>
linear_update() {
  local key=$1 id=$2 input=$3 fields=$4 vars
  vars=$(jq -cn --arg id "$id" --argjson input "$input" '{id: $id, input: $input}') ||
    die "could not put the change to Linear together."
  linear_ask "$key" "mutation(\$id: String!, \$input: IssueUpdateInput!) {
  issueUpdate(id: \$id, input: \$input) { success issue { $fields } }
}" "$vars"
}

# The card's own question for a label: the card, its labels, and the labels
# of the name asked for in a group of the name asked for, the card's team's
# and the workspace's only, so that other teams' never crowd them out. The
# name is $type, as linear type, which asked it first, has always sent it,
# whatever group the label is in.
LABEL_QUERY='query($team: String!, $number: Float!, $type: String!, $group: String!) {
  issues(first: 1, filter: {team: {key: {eq: $team}}, number: {eq: $number}}) {
    nodes { id identifier labels(first: 100) { nodes { id name parent { name } } } }
  }
  issueLabels(first: 50, filter: {name: {eq: $type}, parent: {name: {eq: $group}},
      or: [{team: {key: {eq: $team}}}, {team: {null: true}}]}) {
    nodes { id name team { key } }
  }
}'

# Where a card stands with a label of a group, for linear type and
# linear_flow_mark: it asks LABEL_QUERY and prints one line of JSON, whose
# state is none when Linear has no such card, nolabel when neither the card's
# team nor the workspace has the label in the group, and ok otherwise, with
#   id      the card's own id, for the change
#   add     the label's id, or nothing when the card has it already
#   remove  the ids of the group's other labels on the card
#   was     their names
#   keep    the names of the card's labels outside the group
# The label is the card's team's, or the workspace's when the team has none.
# It prints nothing when it cannot read Linear's answer. Run it in $( ): it
# stops, as linear_ask does, saying why on stderr, when it cannot ask.
#   label_plan <key> <card ID, in upper case> <label> <group>
label_plan() {
  local key=$1 card=$2 label=$3 group=$4 vars data
  vars=$(jq -cn --arg team "${card%-*}" --arg number "${card##*-}" --arg label "$label" --arg group "$group" \
    '{team: $team, number: ($number | tonumber), type: $label, group: $group}') ||
    die "'$card' is not a card ID like ABC-122."
  data=$(linear_ask "$key" "$LABEL_QUERY" "$vars") || exit 1
  printf '%s' "$data" | jq -c --arg team "${card%-*}" --arg label "$label" --arg group "$group" '
    if (.issues.nodes | type) != "array" then error("no list of cards")
    elif (.issues.nodes | length) == 0 then {state: "none"}
    else .issues.nodes[0] as $card
      | ([.issueLabels.nodes[]? | select(.name == $label)]) as $named
      | (([$named[] | select(.team.key? == $team)] + [$named[] | select(.team == null)]) | .[0]) as $found
      | if $found == null then {state: "nolabel"}
        else ([$card.labels.nodes[]? | select(.parent.name? == $group)]) as $same
          | {state: "ok", id: $card.id,
             add: (if any($same[]; .id == $found.id) then [] else [$found.id] end),
             remove: [$same[] | select(.id != $found.id) | .id],
             was: [$same[] | select(.id != $found.id) | .name],
             keep: [$card.labels.nodes[]? | select(.parent.name? != $group) | .name]}
        end
    end' 2>/dev/null || true
}

# Set a card's type: its one label in the Type group. The label is the card's
# team's, or the workspace's when the team has none. Any other label of the
# group comes off; the card's other labels are never sent, so they stay.
# research, which was a type, is refused, saying how to put the research
# label of the Flow group on a card in its place.
#   ocnus linear type <card> <feat|fix|chore>
linear_type() {
  local card=${1:-} type=${2:-} key data plan add remove was saved lost
  [ "$#" -eq 2 ] || die "usage: ocnus linear type <card> <$(printf '%s' "$BRANCH_TYPES" | tr ' ' '|')>, like: ocnus linear type ABC-122 feat"
  [[ $card =~ $CARD_RE ]] || die "'$card' is not a card ID like ABC-122."
  card=$(printf '%s' "$card" | tr '[:lower:]' '[:upper:]')
  [ "$type" != research ] ||
    die "research is not a card type but the research label of the $FLOW_GROUP group, which starts a card at the research step. Make a card with it with: ocnus linear new <space> --flow research <title>, or start a card at the research step with: ocnus task new <space> $card --research, which puts it on a card with no $FLOW_GROUP label. Nothing was changed."
  in_list "$type" "$BRANCH_TYPES" ||
    die "'$type' is not a card type. A card's type is one of: $BRANCH_TYPES, each the start of the card's branch name (see https://conventionalbranch.org)."
  linear_tools
  key=$(linear_saved_key) || exit 1
  # What to add and take off, or why there is nothing to do.
  plan=$(label_plan "$key" "$card" "$type" "$TYPE_GROUP") || exit 1
  case $(printf '%s' "$plan" | jq -r '.state' 2>/dev/null) in
    ok) ;;
    none) die "Linear has no card $card that the saved key can see. Check the ID, then run this again." ;;
    nolabel) die "team ${card%-*} has no label '$type' in a label group called $TYPE_GROUP, and nor does the workspace, so the type was not set. ocnus makes no labels: make the $TYPE_GROUP group and its labels ($BRANCH_TYPES) in Linear, then run this again." ;;
    *) die "Linear's answer was not one ocnus can read. Something between this machine and Linear may be answering for it." ;;
  esac
  add=$(printf '%s' "$plan" | jq -c '.add')
  remove=$(printf '%s' "$plan" | jq -c '.remove')
  was=$(printf '%s' "$plan" | jq -r '.was | join(", ")')
  if [ "$add" = '[]' ] && [ "$remove" = '[]' ]; then
    say "$card's type is already $type"
    return
  fi
  data=$(linear_update "$key" "$(printf '%s' "$plan" | jq -r '.id')" \
    "$(jq -cn --argjson add "$add" --argjson remove "$remove" \
      '{} + (if $add == [] then {} else {addedLabelIds: $add} end) + (if $remove == [] then {} else {removedLabelIds: $remove} end)')" \
    'labels(first: 100) { nodes { name parent { name } } }') || exit 1
  # What Linear says the card now has: one type, the one asked for.
  saved=$(printf '%s' "$data" | jq -r --arg group "$TYPE_GROUP" \
    '[.issueUpdate.issue.labels.nodes[]? | select(.parent.name? == $group) | .name] | join(", ")' 2>/dev/null) || saved=
  [ "$saved" = "$type" ] ||
    die "Linear did not save $card's type as $type alone: its $TYPE_GROUP labels are now '${saved:-none}'. Look at the card in Linear."
  # And the card's other labels are all still there.
  lost=$(printf '%s' "$data" | jq -r --argjson keep "$(printf '%s' "$plan" | jq -c '.keep')" \
    '$keep - [.issueUpdate.issue.labels.nodes[]?.name] | join(", ")' 2>/dev/null) || lost='its other labels'
  [ -z "$lost" ] ||
    die "Linear set $card's type to $type, but its answer shows the card without $lost. Look at the card in Linear."
  say "Set $card's type to $type${was:+ (it was $was)}"
}

# Put the quick or the research label of the Flow group on a card that has
# no Flow label, for `task new --quick` or `task new --research` (task_new,
# in task.sh), so that Linear shows the path the human gave the card. The label is found as linear type finds a type
# (label_plan) and added alone: nothing comes off, a card that has it
# already is left as it is, and so is one that has another Flow label by
# then. What Linear saved is read back: the card's Flow label, and its other
# labels. It never stops, as linear_card_known does not:
# what it did is in how it returns, and why on stderr, its first line in one
# sentence. It prints nothing on stdout.
#   linear_flow_mark <card ID, in upper case> <quick|research>
# It returns:
#   0  the card has the label: it was put on, or was there already
#   2  no key is saved, so nothing was asked
#   3  Linear could not be asked, or refused the change, as for a key that
#      can only read, or did not save it
#   4  neither the card's team nor the workspace has the label in a label
#      group called Flow ($FLOW_GROUP), which ocnus does not make
linear_flow_mark() {
  local card=$1 label=$2 key=${LINEAR_API_KEY:-} tool plan add was data saved lost
  [ -n "$key" ] || return 2
  for tool in curl jq; do
    command -v "$tool" >/dev/null 2>&1 || { printf '%s is not installed\n' "$tool" >&2; return 3; }
  done
  [[ $key =~ $KEY_RE ]] || { printf 'LINEAR_API_KEY does not hold a Linear API key\n' >&2; return 3; }
  # label_plan and linear_update stop with their own message, on stderr, when
  # they cannot ask, or Linear refuses.
  plan=$(label_plan "$key" "$card" "$label" "$FLOW_GROUP") || return 3
  case $(printf '%s' "$plan" | jq -r '.state' 2>/dev/null) in
    ok) ;;
    nolabel)
      printf 'neither team %s nor the workspace has a %s label in a label group called %s\n' "${card%-*}" "$label" "$FLOW_GROUP" >&2
      return 4 ;;
    none) printf 'Linear has no card %s that the saved key can see\n' "$card" >&2; return 3 ;;
    *) printf "Linear's answer was not one ocnus can read\n" >&2; return 3 ;;
  esac
  add=$(printf '%s' "$plan" | jq -c '.add')
  [ "$add" != '[]' ] || return 0
  # Another label of the group, put on since the card was read, is the
  # human's: Linear keeps one label of a group on a card, so adding this one
  # would take it off.
  was=$(printf '%s' "$plan" | jq -r '.was | join(", ")')
  [ -z "$was" ] || {
    printf 'the card has the %s label %s, which ocnus leaves as it is\n' "$FLOW_GROUP" "$was" >&2
    return 3
  }
  data=$(linear_update "$key" "$(printf '%s' "$plan" | jq -r '.id')" \
    "$(jq -cn --argjson add "$add" '{addedLabelIds: $add}')" \
    'labels(first: 100) { nodes { name parent { name } } }') || return 3
  # What Linear says the card now has: the label in the Flow group.
  saved=$(printf '%s' "$data" | jq -r --arg group "$FLOW_GROUP" \
    '[.issueUpdate.issue.labels.nodes[]? | select(.parent.name? == $group) | .name] | join(", ")' 2>/dev/null) || saved=
  [ "$saved" = "$label" ] || {
    printf "Linear did not save the %s label on %s: its %s labels are now '%s'\n" "$label" "$card" "$FLOW_GROUP" "${saved:-none}" >&2
    return 3
  }
  # And the card's other labels are all still there.
  lost=$(printf '%s' "$data" | jq -r --argjson keep "$(printf '%s' "$plan" | jq -c '.keep')" \
    '$keep - [.issueUpdate.issue.labels.nodes[]?.name] | join(", ")' 2>/dev/null) || lost='its other labels'
  [ -z "$lost" ] || {
    printf "Linear put the %s label on %s, but its answer shows the card without %s\n" "$label" "$card" "$lost" >&2
    return 3
  }
}

# The sections the card skills write, in the order they come on a card.
# The Research, which sdlc-research writes on a researched card before define
# writes the Specification, comes first and is left open, since the human
# reads it to choose which of the things it found to do: an open section
# ends at the next fold, which is the Specification's heading, so its own
# parts are ### headings. Specification, Plan and Review are folded away;
# the human reads the Breakdown to approve the card, so it is left open. The
# Review, which sdlc-review writes, comes last: an open Breakdown ends at the
# next fold, which is the Review's heading.
CARD_SECTIONS='Research Specification Plan Breakdown Review'
# The sections left open, headed "## <name>"; the rest are folded.
OPEN_SECTIONS='Research Breakdown'
# The sections linear edit keeps below a new description (linear-edit.sh):
# those above, and the three a research card's research step wrote before a
# researched card had one Research section, the Question and the Notes
# folded and the Findings open, which the cards it answered still carry.
# linear section writes none of the three now, so they are not in the lists
# above, but a card that has them keeps them as it keeps any section.
KEPT_SECTIONS="$CARD_SECTIONS Question Findings Notes"
KEPT_OPEN_SECTIONS="$OPEN_SECTIONS Findings"

# The question for linear section: the card and its description.
SECTION_QUERY='query($team: String!, $number: Float!) {
  issues(first: 1, filter: {team: {key: {eq: $team}}, number: {eq: $number}}) {
    nodes { id identifier description }
  }
}'

# Place a section in a description, on stdin, and print
#   {"before": <the text above it>, "new": <the description with it>}
# A folded section is "+++ ## <name>", its body, then a line "+++": the form
# Linear's API keeps it in, whatever it was written with. One written as
# ">>>", the form Linear's own tools show, is read the same. An open section
# is "## <name>" and its body, up to the next section or the end. $open,
# $replace: "true" or "false". Linear's own copy of a description can end its
# lines with \r and its sections with blank lines, so both are allowed for.
#   - A line inside a fenced code block is the card's text, never a section:
#     a card about ocnus itself may show these forms as examples. A fence is
#     up to three spaces, then three or more backticks, with no backtick
#     after them, or three or more tildes. Only a fence of the same
#     character, at least as long, with nothing after it but blank space,
#     closes the block, as CommonMark has it, so a block may show a fence of
#     another kind or a shorter one; a block never closed runs to the end.
#     fences gives each line's {out: in code, or a fence, open: the line the
#     block still open there started at, or null}.
#   - An open section ends at the next heading of level 1 or 2, or the next
#     fold. A folded one ends at its closing line, and only there: a folded
#     section that meets another fold before it is closed cannot be told
#     apart from the next one, so it is not replaced.
SECTION_FORMS='
  def trim_end: sub("\\s+\\z"; "");
  def trim_start: sub("\\A\\s+"; "");
  def is_heading: if $open == "true" then . == "## " + $name
    else . == "+++ ## " + $name or . == ">>> ## " + $name end;
  def is_close: . == "+++" or . == ">>>";
  def is_fold: test("^(\\+\\+\\+|>>>)( |$)");
  def ends_open: is_fold or test("^##? ");
  def fence_open: [capture("^ {0,3}(?<f>`{3,}|~{3,})(?<rest>.*)$")
    | select((.f | startswith("~")) or (.rest | contains("`") | not))
    | {c: .f[0:1], n: (.f | length)}] | .[0];
  def fence_closes($f): test("^ {0,3}" + (if $f.c == "`" then "`" else "~" end) + "{" + ($f.n | tostring) + ",}[ \\t]*$");
  def fences: . as $l
    | [foreach range(0; $l | length) as $i ({fence: null, at: null, out: false};
        if .fence == null then ($l[$i] | fence_open) as $o | {fence: $o, at: $i, out: ($o != null)}
        else .fence as $f | if ($l[$i] | fence_closes($f)) then {fence: null, at: null, out: true} else . + {out: true} end
        end;
        {out, open: (if .fence != null then .at else null end)})];
  def in_code: fences | map(.out);'
SECTION_PLACE=$SECTION_FORMS'
  def section: if $open == "true" then "## " + $name + "\n" + $body
    else "+++ ## " + $name + "\n" + $body + "\n+++" end;
  def join_parts: map(select(. != "")) | join("\n\n");
  (. // "") as $d
  | ($d | split("\n")) as $raw
  | ($raw | map(rtrimstr("\r"))) as $lines
  | ($lines | in_code) as $code
  | [range(0; $lines | length) | select(($code[.] | not) and ($lines[.] | is_heading))] as $at
  | if ($at | length) > 1 then error("twice")
    elif ($at | length) == 1 and $replace != "true" then error("there")
    elif ($at | length) == 0 and $replace == "true" then error("missing")
    elif ($at | length) == 0 then
      ($d | trim_end) as $before
      | {before: $before, new: ([$before, section] | join_parts)}
    else $at[0] as $start
      | [range($start + 1; $lines | length) | select($code[.] | not)] as $later
      | (if $open == "true"
           then {at: ([$later[] | select($lines[.] | ends_open)] | .[0] // ($lines | length)), skip: 0}
           else ([$later[] | select($lines[.] | is_fold)] | .[0]) as $fold
             | {at: (if $fold != null and ($lines[$fold] | is_close) then $fold else null end), skip: 1}
         end) as $end
      | if $end.at == null then error("open") else . end
      | ($raw[0:$start] | join("\n") | trim_end) as $before
      | ($raw[($end.at + $end.skip):] | join("\n") | trim_start | trim_end) as $after
      | {before: $before, new: ([$before, section, $after] | join_parts)}
    end'

# Check a description Linear saved, on stdin: it has the section once, and
# the text above it is $before. Prints ok, or what is wrong. Line ends are
# compared without their \r, which Linear may keep or drop.
SECTION_CHECK=$SECTION_FORMS'
  ((.issueUpdate.issue.description // "") | split("\n") | map(rtrimstr("\r"))) as $lines
  | ($lines | in_code) as $code
  | [range(0; $lines | length) | select(($code[.] | not) and ($lines[.] | is_heading))] as $at
  | if ($at | length) != 1 then "count"
    elif ($lines[0:$at[0]] | join("\n") | trim_end)
      != ($before | split("\n") | map(rtrimstr("\r")) | join("\n") | trim_end) then "above"
    else "ok" end'

# Whether a section body, on stdin, has a line that would end the section
# early or start a second one: a fold line in a folded section, and a heading
# of level 1 or 2 or a fold line in an open one. Prints true or false.
SECTION_BODY_CHECK=$SECTION_FORMS'
  split("\n") | map(rtrimstr("\r")) | . as $l | ($l | in_code) as $code
  | any(range(0; $l | length);
      ($code[.] | not) and ($l[.] | if $open == "true" then ends_open else is_fold end))'

# Add a section to a card's description, below what is there, or with
# --replace put it in place of the one of that name. The body is on stdin;
# the heading and the folding are added here. The whole description is sent
# back, then what Linear saved is read: the text above the section must be as
# it was, and the section there once.
#   ocnus linear section <card> <Research|Specification|Plan|Breakdown|Review> [--replace]
linear_section() {
  local card=${1:-} name=${2:-} replace=false open=false body key vars data id placed new before check
  [ "$#" -ge 2 ] && [ "$#" -le 3 ] ||
    die "usage: ocnus linear section <card> <$(printf '%s' "$CARD_SECTIONS" | tr ' ' '|')> [--replace], with the section's body on stdin"
  case ${3:-} in
    --replace) replace=true ;;
    '') ;;
    *) die "unknown option for linear section: $3" ;;
  esac
  [[ $card =~ $CARD_RE ]] || die "'$card' is not a card ID like ABC-122."
  card=$(printf '%s' "$card" | tr '[:lower:]' '[:upper:]')
  in_list "$name" "$CARD_SECTIONS" ||
    die "'$name' is not a section ocnus writes. The sections are: $CARD_SECTIONS."
  ! in_list "$name" "$OPEN_SECTIONS" || open=true
  [ ! -t 0 ] || die "give the section's body on stdin, like: ocnus linear section $card $name <<'EOF'"
  # jq reads the body, so it is checked for before the body is.
  linear_tools
  body=$(cat)
  # Blank lines at either end are dropped: the heading and the folding come
  # with their own.
  body=$(printf '%s' "$body" | jq -Rs 'sub("\\A\\s+"; "") | sub("\\s+\\z"; "")') ||
    die "could not read the section's body."
  [ "$body" != '""' ] || die "the $name has no body. Give it on stdin."
  # Judged by what jq prints: some versions exit zero on an empty answer.
  case $(printf '%s' "$body" | jq -r --arg open "$open" --arg name "$name" "$SECTION_BODY_CHECK" 2>/dev/null) in
    false) ;;
    true)
      if [ "$open" = true ]; then
        die "the $name's body has a line that starts a heading (# or ##) or a folded section (+++ or >>>), which would end the $name early. Make it a ### heading, or take it out. The command adds the $name's own heading."
      else
        die "the $name's body has a line that starts or ends a folded section (+++ or >>>), which would end the $name early. Take that line out. The command adds the $name's own heading and closing line."
      fi ;;
    *) die "could not read the section's body." ;;
  esac
  key=$(linear_saved_key) || exit 1
  vars=$(jq -cn --arg team "${card%-*}" --arg number "${card##*-}" '{team: $team, number: ($number | tonumber)}') ||
    die "'$card' is not a card ID like ABC-122."
  data=$(linear_ask "$key" "$SECTION_QUERY" "$vars") || exit 1
  case $(printf '%s' "$data" | jq -r 'if (.issues.nodes | type) != "array" then "unreadable" elif (.issues.nodes | length) == 0 then "none" else "ok" end' 2>/dev/null) in
    ok) ;;
    none) die "Linear has no card $card that the saved key can see. Check the ID, then run this again." ;;
    *) die "Linear's answer was not one ocnus can read. Something between this machine and Linear may be answering for it." ;;
  esac
  id=$(printf '%s' "$data" | jq -r '.issues.nodes[0].id')
  placed=$(printf '%s' "$data" | jq -c --arg name "$name" --arg open "$open" --arg replace "$replace" \
    --argjson body "$body" '.issues.nodes[0].description | '"$SECTION_PLACE" 2>&1) || {
    case $placed in
      *there*) die "$card already has a $name. To put this one in its place, run it again with --replace." ;;
      *twice*) die "$card has two sections called $name, so ocnus cannot tell which to change. Make it one in Linear, then run this again." ;;
      *missing*) die "$card has no $name that ocnus can read, so there is none to replace. Look at the card in Linear: a $name written in another form needs putting right by hand." ;;
      *open*) die "$card's $name is not closed before the next folded section, so ocnus cannot tell where it ends. Close it in Linear, then run this again." ;;
      *) die "could not place the $name in $card's description." ;;
    esac
  }
  new=$(printf '%s' "$placed" | jq -c '.new')
  before=$(printf '%s' "$placed" | jq -r '.before')
  data=$(linear_update "$key" "$id" "$(jq -cn --argjson d "$new" '{description: $d}')" 'description') || exit 1
  check=$(printf '%s' "$data" | jq -r --arg name "$name" --arg open "$open" --arg before "$before" "$SECTION_CHECK" 2>/dev/null) || check=
  case $check in
    ok) ;;
    above) die "the $name was written to $card, but the text above it changed on the way: Linear's copy is not what was there before. Look at the card in Linear." ;;
    count) die "the $name was written to $card, but Linear's copy does not have it once. Look at the card in Linear." ;;
    *) die "the $name was written to $card, but Linear's answer could not be read to check it. Look at the card in Linear." ;;
  esac
  if [ "$replace" = true ]; then say "Wrote the $name on $card"
  else say "Added the $name to $card"
  fi
}

# How many of a sub-issue's relations the slices' question reads. Linear caps
# what one question may cost, and each of the card's sub-issues counts them
# again. Missing one costs nothing: Linear keeps one relation of a kind
# between two cards, so a blocker added again is the same blocker.
SLICE_RELATIONS=20

# Read the slices, on stdin, raw: a line "<n>. <name>" for each, and below it,
# indented, a needs: line, then its description. The needs: line is the
# first line below the name that is not blank, and is "needs: none" for an
# independent slice, or the numbers of the slices before it that it needs,
# apart by commas, like "needs: 1, 2". Blank lines may come anywhere. Print
# {"slices": [{n, name, description, needs}]}, the description without the
# indentation its lines share and needs the numbers, each once, smallest
# first, or {"bad": <what>, ...} for the first thing wrong: a line in no
# slice, fewer than two slices, numbers that are not 1, 2, 3 and so on, a
# name given twice, a slice with no needs: line, a needs: line that is
# neither none nor numbers, a slice with no description, or one that needs a
# number that is not one of the slices, itself or a slice after it.
SLICES_READ='
  def blank: test("^[ \t]*$");
  def indent: match("^[ \t]*").length;
  def drop_blank_ends: until(length == 0 or (.[0] | blank | not); .[1:])
    | until(length == 0 or (.[length - 1] | blank | not); .[:length - 1]);
  def body: drop_blank_ends
    | if length == 0 then ""
      else ([.[] | select(blank | not) | indent] | min) as $cut
        | map(if blank then "" else .[$cut:] end) | join("\n") end;
  def needs_line: test("^[ \t]*needs:"; "i");
  def numbers: if ascii_downcase == "none" then []
    elif test("^[0-9]+([ \t]*,[ \t]*[0-9]+)*$") then [scan("[0-9]+") | tonumber] | unique
    else null end;
  (split("\n") | map(rtrimstr("\r"))) as $lines
  | (reduce range(0; $lines | length) as $i ({slices: [], bad: null};
      $lines[$i] as $l
      | if .bad != null then .
        elif ($l | test("^[0-9]+\\.[ \t]+[^ \t]")) then
          ($l | capture("^(?<n>[0-9]+)\\.[ \t]+(?<name>.*)$")) as $c
          | .slices += [{n: ($c.n | tonumber), name: ($c.name | sub("[ \t]+$"; "")), lines: []}]
        elif ($l | blank) then
          if (.slices | length) == 0 then . else .slices[(.slices | length) - 1].lines += [""] end
        elif ($l | indent) > 0 and (.slices | length) > 0 then .slices[(.slices | length) - 1].lines += [$l]
        else .bad = {bad: "outside", line: ($i + 1)}
        end)) as $read
  | ($read.slices | map(
      . as $s
      | ([range(0; $s.lines | length) | select($s.lines[.] | blank | not)] | first) as $at
      | if $at != null and ($s.lines[$at] | needs_line) then
          ($s.lines[$at] | sub("^[ \t]*needs:[ \t]*"; ""; "i") | sub("[ \t]+$"; "")) as $said
          | {n, name, description: ($s.lines[$at + 1:] | body), said: $said, needs: ($said | numbers)}
        else {n, name, description: (.lines | body), said: null, needs: null} end)) as $slices
  | ($slices | length) as $total
  | ([$slices[] | . as $s | .needs[]? | select(. < 1 or . > $total or . >= $s.n)
      | {slice: {n: $s.n, name: $s.name}, needs: .}] | first) as $wrong
  | if $read.bad != null then $read.bad
    elif $total < 2 then {bad: "fewer", count: $total}
    elif ([$slices[].n] != [range(1; $total + 1)]) then {bad: "order", numbers: ([$slices[].n | tostring] | join(", "))}
    elif ($slices | map(.name) | unique | length) != $total then
      {bad: "twice", name: ($slices | group_by(.name) | map(select(length > 1)) | .[0][0].name)}
    elif any($slices[]; .said == null) then {bad: "noneeds", slice: first($slices[] | select(.said == null))}
    elif any($slices[]; .needs == null) then {bad: "needsread", slice: first($slices[] | select(.needs == null))}
    elif any($slices[]; .description == "") then {bad: "nodesc", slice: first($slices[] | select(.description == ""))}
    elif $wrong == null then {slices: [$slices[] | {n, name, description, needs}]}
    elif $wrong.needs < 1 or $wrong.needs > $total then $wrong + {bad: "notslice", total: $total}
    elif $wrong.needs == $wrong.slice.n then $wrong + {bad: "self"}
    else $wrong + {bad: "later"} end'

# Set SLICES_QUERY. It is built from READ_SUBS, which linear-read.sh sets,
# so it is set here when linear slices runs, not as this file loads, which
# lets this file load alone. linear_slices calls it first.
#   slices_values
slices_values() {
  # The question for linear slices: the card, its team, parent and labels, and
  # its sub-issues, each with the cards that block it.
  SLICES_QUERY='query($team: String!, $number: Float!) {
  issues(first: 1, filter: {team: {key: {eq: $team}}, number: {eq: $number}}) {
    nodes {
      id identifier
      team { id key }
      parent { identifier }
      labels(first: 100) { nodes { id name parent { name } } }
      children(first: '$READ_SUBS') {
        nodes { id identifier title
          inverseRelations(first: '$SLICE_RELATIONS') { nodes { type issue { id } } } }
        pageInfo { hasNextPage }
      }
    }
  }
}'
}

# From the answer to SLICES_QUERY, on stdin, and the slices ($slices, from
# SLICES_READ), what to do, as {"state": "ok", card, team, type, typeName,
# slices, others}: each slice with the id and identifier of its sub-issue when
# there is one, and the ids of the cards that block it; and the card's other
# sub-issues, which are left alone. Or {"state": <why not>, ...}: no such card,
# a card that is itself a sub-issue, one with no type or more than one, more
# sub-issues than were asked for, or two sub-issues of one slice's name. An
# answer with a card in it that is not in this form did not come from Linear.
# A sub-issue is a slice when its title is the slice's name, exactly.
SLICES_PLAN='
  def text: if type == "string" then . else error("unreadable") end;
  if (.issues.nodes | type) != "array" then error("no list of cards")
  elif (.issues.nodes | length) == 0 then {state: "none"}
  else .issues.nodes[0] as $card
    | ($card.id | text) as $id | ($card.team.id | text) as $team
    | (if ($card.children.nodes | type) == "array" then $card.children.nodes else error("unreadable") end
       | map({id: (.id | text), identifier: (.identifier | text), title: (.title | text),
              blockers: [.inverseRelations.nodes[]? | select(.type? == "blocks") | .issue.id? | strings]})) as $subs
    | ([$card.labels.nodes[]? | select(.parent.name? == $group)]) as $types
    | if $card.parent != null then {state: "sub", parent: ($card.parent.identifier? // "another card")}
      elif $card.children.pageInfo.hasNextPage? == true then {state: "more"}
      elif ($types | length) == 0 then {state: "notype"}
      elif ($types | length) > 1 then {state: "types", types: ([$types[].name] | join(", "))}
      else ([$slices[] | .name as $name | {slice: ., found: [$subs[] | select(.title == $name)]}]) as $each
        | if any($each[]; (.found | length) > 1) then
            first($each[] | select((.found | length) > 1))
            | {state: "twice", name: .slice.name, ids: ([.found[].identifier] | join(" and "))}
          else {state: "ok", card: $id, team: $team, type: ($types[0].id | text), typeName: ($types[0].name | text),
                slices: [$each[] | .slice + {id: (.found[0].id // null), identifier: (.found[0].identifier // null),
                         blockers: (.found[0].blockers // [])}],
                others: [$subs[] | .title as $title | select(all($slices[]; .name != $title)) | {identifier, title}]}
          end
      end
  end'

# The changes linear slices makes: a slice, and a slice's blocker. Each
# answers with what Linear made, to be read back.
SLICE_CREATE='mutation($input: IssueCreateInput!) {
  issueCreate(input: $input) { success issue { id identifier title parent { id } labels(first: 100) { nodes { id } } } }
}'
SLICE_BLOCK='mutation($input: IssueRelationCreateInput!) {
  issueRelationCreate(input: $input) { success issueRelation { type issue { id } relatedIssue { id } } }
}'

# Slices' IDs joined for a sentence, in jq: a, b and c.
SLICE_WORDS='def words: if length > 1 then (.[:-1] | join(", ")) + " and " + .[-1] else join("") end;'

# Stop linear slices partway, saying why, and that a run again picks up
# where this one stopped. The slices made so far are on stdout by now.
#   slices_stopped <what could not be done> <why, as linear_ask said it>
slices_stopped() {
  die "$1: $(first_sentence "$2"). Run this again with the same slices to make the rest: it finds the slices already there by their names, so none is made twice."
}

# Make a card's slices as its sub-issues, in order, from the list on stdin: a
# line "<n>. <name>" for each, and below it, indented, its needs: line and
# its description (SLICES_READ). Each is made in the card's team with the
# card's type, the name as its title, and is blocked by each slice it needs,
# and by no other: an independent slice, "needs: none", by none. A slice
# whose name a sub-issue of the card has as its title is there already, and
# only the blockers it lacks are added; none is removed. So a run that
# stopped partway is picked up by running it again with the same slices.
# Every other sub-issue is left alone, and named. Each slice and blocker made
# is read back before the next is made. It prints one line for each slice:
#   Slice <n> of <total>: <ID> <name> (made, independent)
#   Slice <n> of <total>: <ID> <name> (made, blocked by <ID> and <ID>)
#   ocnus linear slices <card>
linear_slices() {
  local card=${1:-} given slices vars key data plan bad which total i k n slice name id ident how made check
  local earlier='[]' wants count from from_ident added='[]'
  slices_values
  [ "$#" -eq 1 ] ||
    die "usage: ocnus linear slices <card>, with the slices on stdin: a line '<n>. <name>' for each, and below it, indented, a line 'needs: none' or 'needs: <the numbers of the slices before it that it needs>', then its description"
  [[ $card =~ $CARD_RE ]] || die "'$card' is not a card ID like ABC-122."
  card=$(printf '%s' "$card" | tr '[:lower:]' '[:upper:]')
  [ ! -t 0 ] || die "give the slices on stdin, like: ocnus linear slices $card <<'EOF'"
  # jq reads the slices, so it is checked for before they are.
  linear_tools
  given=$(cat | jq -Rsc "$SLICES_READ" 2>/dev/null) || given=
  bad=$(printf '%s' "$given" | jq -r 'if type == "object" then .bad // "" else "unreadable" end' 2>/dev/null) || bad=
  [ -n "$given" ] || bad=unreadable
  # The slice a refusal names, as "<n>, <name>".
  which=$(printf '%s' "$given" | jq -r "$PLAIN_DEF"' .slice? // empty | "\(.n), \(.name | plain)"' 2>/dev/null) || which=
  case $bad in
    '') ;;
    outside) die "line $(printf '%s' "$given" | jq -r '.line') of the slices is neither a slice, '<n>. <name>', nor indented below one as its needs: line or its description. Nothing was made." ;;
    fewer) die "give two slices or more: a card of one piece has no slices, and its Breakdown says so. Nothing was made." ;;
    order) die "the slices are numbered $(printf '%s' "$given" | jq -r '.numbers'), not 1, 2, 3 and so on in order. Nothing was made." ;;
    twice) die "the slice name '$(printf '%s' "$given" | jq -r "$PLAIN_DEF"' .name | plain')' is given twice, so its sub-issues could not be told apart. Nothing was made." ;;
    noneeds) die "slice $which, has no needs: line: give one as the first line below its name, indented, 'needs: none' for an independent slice, or the numbers of the slices before it that it needs, like 'needs: 1, 2'. Nothing was made." ;;
    needsread) die "slice $which, needs '$(printf '%s' "$given" | jq -r "$PLAIN_DEF"' .slice.said | plain')', which is neither none nor the numbers of slices before it, apart by commas, like 'needs: 1, 2'. Nothing was made." ;;
    nodesc) die "slice $which, has no description: give one or two sentences on what it delivers, indented below its needs: line. Nothing was made." ;;
    notslice) die "slice $which, needs slice $(printf '%s' "$given" | jq -r '.needs'), which is not one of the $(printf '%s' "$given" | jq -r '.total') slices given. Nothing was made." ;;
    self) die "slice $which, needs itself: a slice needs only slices before it. Nothing was made." ;;
    later) die "slice $which, needs slice $(printf '%s' "$given" | jq -r '.needs'), which comes after it: a slice needs only slices before it, which are made first. Nothing was made." ;;
    *) die "could not read the slices. Nothing was made." ;;
  esac
  slices=$(printf '%s' "$given" | jq -c '.slices')
  total=$(printf '%s' "$slices" | jq 'length')
  key=$(linear_saved_key) || exit 1
  vars=$(jq -cn --arg team "${card%-*}" --arg number "${card##*-}" '{team: $team, number: ($number | tonumber)}') ||
    die "'$card' is not a card ID like ABC-122."
  data=$(linear_ask "$key" "$SLICES_QUERY" "$vars") || exit 1
  # Judged by what jq prints: some versions exit zero on an empty answer.
  plan=$(printf '%s' "$data" | jq -c --arg group "$TYPE_GROUP" --argjson slices "$slices" "$SLICES_PLAN" 2>/dev/null) || plan=
  case $(printf '%s' "$plan" | jq -r '.state' 2>/dev/null) in
    ok) ;;
    none) die "Linear has no card $card that the saved key can see. Check the ID, then run this again." ;;
    sub) die "$card is itself a sub-issue, of $(printf '%s' "$plan" | jq -r "$PLAIN_DEF"' .parent | plain'), and slices go one level deep. Nothing was made." ;;
    more) die "$card has more than $READ_SUBS sub-issues, more than ocnus reads, so it cannot tell which slices are there already. Nothing was made." ;;
    notype) die "$card has no type, and its slices take the card's. Set it with: ocnus linear type $card <$(printf '%s' "$BRANCH_TYPES" | tr ' ' '|')>, then run this again. Nothing was made." ;;
    types) die "$card has more than one type ($(printf '%s' "$plan" | jq -r "$PLAIN_DEF"' .types | plain')), and its slices take the card's. Set the one with: ocnus linear type $card <$(printf '%s' "$BRANCH_TYPES" | tr ' ' '|')>, then run this again. Nothing was made." ;;
    twice) die "$card has two sub-issues titled '$(printf '%s' "$plan" | jq -r "$PLAIN_DEF"' .name | plain')', $(printf '%s' "$plan" | jq -r "$PLAIN_DEF"' .ids | plain'), so ocnus cannot tell which is the slice. Make it one in Linear, then run this again. Nothing was made." ;;
    *) die "Linear's answer was not one ocnus can read. Something between this machine and Linear may be answering for it." ;;
  esac
  for ((i = 0; i < total; i++)); do
    n=$((i + 1))
    slice=$(printf '%s' "$plan" | jq -c --argjson i "$i" '.slices[$i]')
    name=$(printf '%s' "$slice" | jq -r "$PLAIN_DEF"' .name | plain')
    id=$(printf '%s' "$slice" | jq -r '.id // empty')
    if [ -n "$id" ]; then
      ident=$(printf '%s' "$slice" | jq -r "$PLAIN_DEF"' .identifier | plain')
      how='there already'
    else
      vars=$(printf '%s' "$plan" | jq -c --argjson slice "$slice" \
        '{input: {teamId: .team, parentId: .card, labelIds: [.type], title: $slice.name, description: $slice.description}}')
      made=$(linear_ask "$key" "$SLICE_CREATE" "$vars" 2>&1) ||
        slices_stopped "could not make slice $n of $total, $name" "$made"
      # What Linear made: a sub-issue of the card, of its type, with the
      # slice's name as its title.
      check=$(printf '%s' "$made" | jq -c --arg card "$(printf '%s' "$plan" | jq -r '.card')" \
        --arg type "$(printf '%s' "$plan" | jq -r '.type')" --argjson slice "$slice" "$PLAIN_DEF"'
        .issueCreate.issue as $made
        | if ($made | type) != "object" or ($made.id | type) != "string" or ($made.identifier | type) != "string"
          then {state: "unreadable"}
          else {id: $made.id, identifier: ($made.identifier | plain)}
            + if $made.parent.id? != $card then {state: "parent"}
              elif $made.title != $slice.name then {state: "title", title: ($made.title // "" | tostring | plain)}
              elif any($made.labels.nodes[]?; .id? == $type) | not then {state: "type"}
              else {state: "ok"} end
          end' 2>/dev/null) || check=
      ident=$(printf '%s' "$check" | jq -r '.identifier // empty' 2>/dev/null) || ident=
      case $(printf '%s' "$check" | jq -r '.state' 2>/dev/null) in
        ok) ;;
        parent) die "Linear made slice $n of $total, $name, as $ident, but not as a sub-issue of $card, as its answer shows. Look at it in Linear." ;;
        title) die "Linear made slice $n of $total as $ident, but its answer shows it titled '$(printf '%s' "$check" | jq -r '.title')', not '$name'. Put its title right in Linear before running this again, or the slice would be made twice." ;;
        type) die "Linear made slice $n of $total, $name, as $ident, but its answer shows it without the type $(printf '%s' "$plan" | jq -r "$PLAIN_DEF"' .typeName | plain'). Look at it in Linear." ;;
        *) die "Linear's answer did not show slice $n of $total, $name, made. Look at $card's sub-issues in Linear, then run this again with the same slices: it makes only the ones not there." ;;
      esac
      id=$(printf '%s' "$check" | jq -r '.id')
      how=made
    fi
    # The slices it needs, made by now, each with whether it is one of the
    # slice's blockers already.
    wants=$(jq -cn --argjson slice "$slice" --argjson earlier "$earlier" \
      '[$slice.needs[] as $m | $earlier[$m - 1] | . + {there: (.id as $b | any($slice.blockers[]; . == $b))}]')
    count=$(printf '%s' "$wants" | jq 'length')
    added='[]'
    for ((k = 0; k < count; k++)); do
      [ "$(printf '%s' "$wants" | jq -r --argjson k "$k" '.[$k].there')" != true ] || continue
      from=$(printf '%s' "$wants" | jq -r --argjson k "$k" '.[$k].id')
      from_ident=$(printf '%s' "$wants" | jq -r --argjson k "$k" '.[$k].identifier')
      vars=$(jq -cn --arg from "$from" --arg to "$id" '{input: {issueId: $from, relatedIssueId: $to, type: "blocks"}}')
      if ! made=$(linear_ask "$key" "$SLICE_BLOCK" "$vars" 2>&1); then
        if [ "$how" = made ]; then
          slices_stopped "made slice $n of $total, $name, as $ident, but could not mark it as blocked by $from_ident" "$made"
        else
          slices_stopped "could not mark slice $n of $total, $ident $name, as blocked by $from_ident" "$made"
        fi
      fi
      [ "$(printf '%s' "$made" | jq -r --arg from "$from" --arg to "$id" '
          .issueRelationCreate.issueRelation | type == "object" and .type? == "blocks"
            and .issue.id? == $from and .relatedIssue.id? == $to' 2>/dev/null)" = true ] ||
        die "Linear did not mark $ident as blocked by $from_ident, as its answer shows. Look at it in Linear, then run this again with the same slices to add it."
      added=$(printf '%s' "$added" | jq -c --arg ident "$from_ident" '. + [$ident]')
    done
    # A slice made says what blocks it, or that it is independent; one there
    # already says which blockers were added, when any were.
    if [ "$how" = made ]; then
      how=$(printf '%s' "$wants" | jq -r "$SLICE_WORDS"' if length == 0 then "made, independent"
        else "made, blocked by \([.[].identifier] | words)" end')
    elif [ "$added" != '[]' ]; then
      how="there already, now blocked by $(printf '%s' "$added" | jq -r "$SLICE_WORDS"' words')"
    fi
    say "Slice $n of $total: $ident $name ($how)"
    earlier=$(printf '%s' "$earlier" | jq -c --arg id "$id" --arg ident "$ident" '. + [{id: $id, identifier: $ident}]')
  done
  printf '%s' "$plan" | jq -r --arg card "$card" "$PLAIN_DEF"'
    .others[] | "Left alone: \(.identifier | plain) \(.title | plain), a sub-issue of \($card) that is not one of its slices"'
}
