# Linear: a research card's project, with linear project. Sourced by
# cli/ocnus.
#
# The research step (sdlc-research) makes each card the human approves with
# `linear new --related`, related to the research card. When the human
# approves three or more at once, or when the research card is in a project
# already, it then runs `linear project` with the research card and the
# cards it made, which groups them in one Linear project, so that the
# project shows how far the follow-up work has got. The cards are made and
# related before the project is asked for, so a project that fails leaves
# them as they would be without it.

# What the description of a project linear project makes says, with the
# research card's ID in place of %s. It marks the project as ocnus's: a
# project the human made is never taken for one ocnus made.
PROJECT_MARK='Follow-up cards of research card %s, grouped by ocnus.'

# The question for linear project: a card, by its team's key and its number,
# with Linear's own id for it, its title, its team's id, and its project.
PROJECT_CARD_QUERY='query($team: String!, $number: Float!) {
  issues(first: 1, filter: {team: {key: {eq: $team}}, number: {eq: $number}}) {
    nodes { id identifier title team { id } project { id name url } }
  }
}'
# From the answer to PROJECT_CARD_QUERY, on stdin, the card as
# {"state": "ok", id, title, team, project}, project being null or
# {id, name, url}, or {"state": "none"} when Linear has no such card. An
# answer with a card in it that is not in this form did not come from Linear.
PROJECT_CARD_SHAPE='
  def text: if type == "string" then . else error("unreadable") end;
  if (.issues.nodes | type) != "array" then error("no list of cards")
  elif (.issues.nodes | length) == 0 then {state: "none"}
  else .issues.nodes[0]
    | {state: "ok", id: (.id | text), title: (.title | text), team: (.team.id | text),
       project: (if .project == null then null
         else {id: (.project.id | text), name: (.project.name | text), url: (.project.url | text)} end)}
  end'
# The change that makes the project. Its answer gives back what Linear made,
# to be read back.
PROJECT_CREATE='mutation($input: ProjectCreateInput!) {
  projectCreate(input: $input) { success project { id name url description } }
}'
# The change that puts a card in a project. Its answer gives back the
# card's project, to be read back.
PROJECT_PUT='mutation($id: String!, $project: String!) {
  issueUpdate(id: $id, input: {projectId: $project}) { success issue { identifier project { id } } }
}'
# The name of the project made for a research card, from its title, read
# raw on stdin: the title without "Research:", in any case, and the spaces
# after it, with its first letter in capitals. A title that is nothing more
# keeps it.
PROJECT_NAME_OF='
  (sub("^\\s*research\\s*:\\s*"; ""; "i") | if . == "" then null else . end) as $name
  | ($name // .) | (.[0:1] | ascii_upcase) + .[1:]'
LINEAR_PROJECT_USAGE='usage: ocnus linear project <research card> [<card>...], like: ocnus linear project ABC-120 ABC-130 ABC-131, which puts ABC-120 and each card after it in the project ABC-120 is in, made when it is in none'

# Print a card as PROJECT_CARD_SHAPE has it, one line of JSON, or stop and
# say why, ending with "Nothing was made.".
#   project_read_card <key> <card ID, in upper case>
project_read_card() {
  local key=$1 card=$2 vars data found
  vars=$(jq -cn --arg team "${card%-*}" --arg number "${card##*-}" '{team: $team, number: ($number | tonumber)}') ||
    die "'$card' is not a card ID like ABC-122. Nothing was made."
  data=$(linear_ask "$key" "$PROJECT_CARD_QUERY" "$vars") || exit 1
  # Judged by what jq prints: some versions exit zero on an empty answer.
  found=$(printf '%s' "$data" | jq -c "$PROJECT_CARD_SHAPE" 2>/dev/null) || found=
  case $(printf '%s' "$found" | jq -r '.state' 2>/dev/null) in
    ok) printf '%s\n' "$found" ;;
    none) die "Linear has no card $card that the saved key can see. Check the ID, then run this again. Nothing was made." ;;
    *) die "Linear's answer was not one ocnus can read. Something between this machine and Linear may be answering for it. Nothing was made." ;;
  esac
}

# Stop linear project once the project is there but a card is not put in it,
# saying why, which of the cards are in it by now and which not, and where
# the project is, so that the rest are put in it there. While the research
# card is not in it, running this again would make a second project, which
# it says; once it is, a run again would not, but the cards are put in by
# hand all the same, so that what to do next is said one way.
#   project_unput <"Made the project X, but"> <why> <link> <cards in> <cards not> <research card in it: yes|no>
project_unput() {
  local so_far again=''
  # The lists are card IDs, with no spaces in them, so they split into one
  # word each.
  # shellcheck disable=SC2086
  if [ -z "$4" ]; then
    so_far="$(card_words and $5) $(project_are $5) not in it."
  else
    so_far="$(card_words and $4) $(project_are $4) in it, but $(card_words and $5) $(project_are $5) not."
  fi
  [ "$6" = yes ] || again=' Running this again would make a second project, since the research card is not in this one.'
  # shellcheck disable=SC2086
  die "$1 $2. $so_far The project is at $3: put $(card_words and $5) in it there.$again"
}

# "is" for one card given, "are" for more.
#   project_are <card>...
project_are() { if [ "$#" -gt 1 ]; then printf are; else printf is; fi; }

# Put a research card and the cards made from it in one Linear project, in
# the research card's team. With the research card in a project already,
# that project is used and none is made. With none, the project is made,
# named after the research card's title (PROJECT_NAME_OF), with PROJECT_MARK as
# its description, and the research card is put in it first. Then each card
# given is put in it, in the order given, each once, and a card in it
# already is left as it is. Every card is read first, so a card Linear does
# not have, or a card given that is in another project, makes nothing. Each
# change is read back before the next. It prints the project's name and link,
# then a line for each card:
#   Made the project <name> in team ABC       or  ABC-1 is in the project <name> already
#   https://linear.app/…
#   ABC-130 is now in the project             or  ABC-130 is in the project already
# A project Linear does not make stops it, with Linear's reason, before any
# card is put in a project, and so does one made otherwise than asked, with
# its link. Once the project is there, a card that is not put in it stops
# it, saying which cards are in it and which not, with its link, for them to
# be put in it in Linear. When it fails it prints nothing on stdout.
#   ocnus linear project <research card> [<card>...]
linear_project() {
  local card=${1:-} given each cards='' key found title team project='' url='' name='' shown='' mark vars made check
  local ids='' one id put head='' in_it='' left='' lines='' research_in=yes
  [ "$#" -ge 1 ] || die "$LINEAR_PROJECT_USAGE"
  [[ $card =~ $CARD_RE ]] || die "'$card' is not a card ID like ABC-122. Nothing was made."
  card=$(printf '%s' "$card" | tr '[:lower:]' '[:upper:]')
  shift
  for given in "$@"; do
    [[ $given =~ $CARD_RE ]] || die "'$given' is not a card ID like ABC-130. Nothing was made."
    each=$(printf '%s' "$given" | tr '[:lower:]' '[:upper:]')
    # The research card goes in first whatever is given, and each card once.
    [ "$each" = "$card" ] || in_list "$each" "$cards" || cards=${cards:+$cards }$each
  done
  linear_tools
  key=$(linear_saved_key) || exit 1
  found=$(project_read_card "$key" "$card") || exit 1
  if [ "$(printf '%s' "$found" | jq -r '.project != null')" = true ]; then
    project=$(printf '%s' "$found" | jq -r '.project.id')
    url=$(printf '%s' "$found" | jq -r "$PLAIN_DEF"' .project.url | plain')
    shown=$(printf '%s' "$found" | jq -r "$PLAIN_DEF"' .project.name | plain')
  fi
  # Each card given, read before anything is made: Linear's own id for it,
  # then whether it is in the project already, in, or in none, out, as
  # <id>:<in|out>, in the order given.
  for each in $cards; do
    one=$(project_read_card "$key" "$each") || exit 1
    id=$(printf '%s' "$one" | jq -r '.id')
    case $(printf '%s' "$one" | jq -r --arg project "$project" \
        'if .project == null then "out" elif .project.id == $project then "in" else "other" end') in
      out) ids="$ids $id:out" ;;
      in) ids="$ids $id:in" ;;
      *) die "$each is in another project, $(printf '%s' "$one" | jq -r "$PLAIN_DEF"' .project.name | plain'), so it was not moved. Nothing was made." ;;
    esac
  done
  if [ -z "$project" ]; then
    team=$(printf '%s' "$found" | jq -r '.team')
    title=$(printf '%s' "$found" | jq -r '.title')
    name=$(printf '%s' "$title" | jq -Rrs "$PROJECT_NAME_OF")
    shown=$(printf '%s' "$name" | jq -Rrs "$PLAIN_DEF"' plain')
    # shellcheck disable=SC2059
    mark=$(printf "$PROJECT_MARK" "$card")
    vars=$(jq -cn --arg name "$name" --arg team "$team" --arg mark "$mark" \
      '{input: {name: $name, teamIds: [$team], description: $mark}}')
    if ! made=$(linear_ask "$key" "$PROJECT_CREATE" "$vars" 2>&1); then
      made=$(first_sentence "$made")
      case $made in
        'Linear answered with an error'* | 'Linear rejected the key'*)
          die "could not make the project $shown: $made. No card was put in a project." ;;
        *) die "could not make the project $shown: $made. Linear may have made it all the same: look for a project named $shown in Linear before you run this again, or it may be made twice. No card was put in a project." ;;
      esac
    fi
    # What Linear made: a project with the name and the description asked
    # for, and a link to it.
    check=$(printf '%s' "$made" | jq -c --arg name "$name" --arg mark "$mark" '
      .projectCreate.project as $made
      | if ($made | type) != "object" or ($made.id | type) != "string" or ($made.url | type) != "string"
          then {state: "unreadable"}
        elif $made.name != $name then {state: "name", url: $made.url, now: ($made.name // "no name" | tostring)}
        elif $made.description != $mark then {state: "description", url: $made.url}
        else {state: "ok", id: $made.id, url: $made.url} end' 2>/dev/null) || check=
    url=$(printf '%s' "$check" | jq -r "$PLAIN_DEF"' .url // "" | plain' 2>/dev/null) || url=
    # A project made otherwise than asked has no card put in it. A run
    # again would make a second one. The cards are card IDs, with no spaces
    # in them.
    # shellcheck disable=SC2086
    case $(printf '%s' "$check" | jq -r '.state' 2>/dev/null) in
      ok) ;;
      name) die "Linear made the project, but its answer shows it named $(printf '%s' "$check" | jq -r "$PLAIN_DEF"' .now | plain'), not $shown. No card was put in it. Look at it in Linear, at $url, and put $(card_words and $card $cards) in it there: running this again would make a second project." ;;
      description) die "Linear made the project $shown, but its answer shows it with another description than '$mark', which marks it as ocnus's. No card was put in it. Look at it in Linear, at $url, and put $(card_words and $card $cards) in it there: running this again would make a second project." ;;
      *) die "Linear's answer did not show the project made. Look for a project named $shown in Linear before you run this again, or it may be made twice. No card was put in a project." ;;
    esac
    project=$(printf '%s' "$check" | jq -r '.id')
    head="Made the project $shown, but"
    lines="Made the project $shown in team ${card%-*}"$'\n'"$url"
    # The research card goes in first, so that a run again finds the
    # project on it. Until it is in, a run again would make a second one.
    ids=" $(printf '%s' "$found" | jq -r '.id'):out$ids"
    cards="$card${cards:+ $cards}"
    research_in=no
  else
    head="$card's project is $shown, but"
    lines="$card is in the project $shown already"$'\n'"$url"
  fi
  # Each card, in order, read back before the next. in_it holds the cards in
  # the project by now, those there already among them, and left the rest,
  # from the one being put in on. The ids are Linear's, with no spaces in
  # them, one for each card, in the same order.
  left=$cards
  # shellcheck disable=SC2086
  set -- $ids
  for each in $cards; do
    one=$1
    shift
    id=${one%:*}
    if [ "${one##*:}" = in ]; then
      lines="$lines"$'\n'"$each is in the project already"
    else
      vars=$(jq -cn --arg id "$id" --arg project "$project" '{id: $id, project: $project}')
      put=$(linear_ask "$key" "$PROJECT_PUT" "$vars" 2>&1) ||
        project_unput "$head" "could not put $each in it: $(first_sentence "$put")" "$url" "$in_it" "$left" "$research_in"
      [ "$(printf '%s' "$put" | jq -r --arg project "$project" '.issueUpdate.issue.project.id? == $project' 2>/dev/null)" = true ] ||
        project_unput "$head" "Linear did not put $each in it, as its answer shows" "$url" "$in_it" "$left" "$research_in"
      lines="$lines"$'\n'"$each is now in the project"
    fi
    [ "$each" != "$card" ] || research_in=yes
    in_it=${in_it:+$in_it }$each
    left=${left#"$each"}
    left=${left# }
  done
  say "$lines"
}
