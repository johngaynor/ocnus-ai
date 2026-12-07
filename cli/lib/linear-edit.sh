# Linear: changing a card, with linear edit. Sourced by cli/ocnus.
#
# The Brainstorm chat (brainstorm.sh) changes the title or the description of
# a card the human names with `linear edit`, when they ask it to, as it makes
# one with `linear new`. The chat's prompt keeps it to cards not yet written
# up: in Backlog, with no Specification. This command changes any card it is
# given, whatever its status, since the limit is the chat's and not ocnus's.

# The question for linear edit: the card, with Linear's own id for it, its
# title, which is said back when it changes, and its link.
EDIT_QUERY='query($team: String!, $number: Float!) {
  issues(first: 1, filter: {team: {key: {eq: $team}}, number: {eq: $number}}) {
    nodes { id identifier title url }
  }
}'
LINEAR_EDIT_USAGE='usage: ocnus linear edit <card> [--title <title>] [--description], with the new description on stdin for --description'

# Change a card's title, its description or both, and nothing else. The
# title is the argument after --title, made one line as linear new makes it.
# With --description, the new description is on stdin, and takes the place of
# the whole of the one there; without it, stdin is never read, so a change of
# title alone cannot blank the card. The card is read first, so that a card
# Linear does not have is said and nothing is sent. Only the fields asked for
# are sent, so the card's status, labels and everything else stay as they
# are. What Linear saved is read back: the title as it was asked for, and a
# description, which is not compared word for word, since Linear keeps a
# description in its own markdown form (SECTION_FORMS). It prints what
# changed, with the title it had when that changed, then the card's link:
#   Changed ABC-122's title (it was: Export orders as CSV)
#   https://linear.app/…
# It changes nothing, and says why, for a card that is not an ID, no change
# asked for, an empty title or description, and a card Linear does not have,
# besides what linear_saved_key and linear_ask stop for. When it fails it
# prints nothing on stdout.
#   ocnus linear edit <card> [--title <title>] [--description]
linear_edit() {
  local card=${1:-} title='' titled=0 described=0 body='' key vars data found input saved what was
  [ "$#" -ge 1 ] || die "$LINEAR_EDIT_USAGE"
  [[ $card =~ $CARD_RE ]] || die "'$card' is not a card ID like ABC-122. Nothing was changed."
  card=$(printf '%s' "$card" | tr '[:lower:]' '[:upper:]')
  shift
  while [ "$#" -gt 0 ]; do
    case $1 in
      # A title that starts with a dash is taken as it is: it is the argument
      # after --title, whatever it holds.
      --title)
        [ "$#" -ge 2 ] || die "give the new title after --title, as one argument, in quotes. $LINEAR_EDIT_USAGE"
        [ "$titled" = 0 ] || die "give --title once. $LINEAR_EDIT_USAGE"
        title=$2 titled=1
        shift
        ;;
      --description)
        [ "$described" = 0 ] || die "give --description once. $LINEAR_EDIT_USAGE"
        described=1
        ;;
      -*) die "unknown option for linear edit: $1. $LINEAR_EDIT_USAGE" ;;
      *) die "give the new title after --title, as one argument, in quotes. $LINEAR_EDIT_USAGE" ;;
    esac
    shift
  done
  [ "$titled" = 1 ] || [ "$described" = 1 ] ||
    die "say what to change: --title with the new title, --description with the new description on stdin, or both. Nothing was changed."
  if [ "$titled" = 1 ]; then
    # The title is one line: spaces at either end, and any line break in it, go.
    title=$(printf '%s' "$title" | tr '\r\n\t' '   ')
    title=${title#"${title%%[![:space:]]*}"}
    title=${title%"${title##*[![:space:]]}"}
    [ -n "$title" ] ||
      die "the new title is empty. Give it after --title, as one argument, in quotes, like: ocnus linear edit $card --title 'Export orders as CSV'. Nothing was changed."
  fi
  if [ "$described" = 1 ]; then
    [ ! -t 0 ] ||
      die "give the card's new description on stdin, like: ocnus linear edit $card --description <<'EOF'. Nothing was changed."
  fi
  # jq reads the description, so it is checked for before it is.
  linear_tools
  if [ "$described" = 1 ]; then
    # Blank lines at either end are dropped.
    body=$(jq -Rs 'sub("\\A\\s+"; "") | sub("\\s+\\z"; "")') ||
      die "could not read the card's new description. Nothing was changed."
    [ "$body" != '""' ] ||
      die "the new description is empty. Give the whole of it on stdin: it takes the place of the one there. Nothing was changed."
  fi
  key=$(linear_saved_key) || exit 1
  vars=$(jq -cn --arg team "${card%-*}" --arg number "${card##*-}" '{team: $team, number: ($number | tonumber)}') ||
    die "'$card' is not a card ID like ABC-122. Nothing was changed."
  data=$(linear_ask "$key" "$EDIT_QUERY" "$vars") || exit 1
  # Judged by what jq prints: some versions exit zero on an empty answer.
  found=$(printf '%s' "$data" | jq -c '
    def text: if type == "string" then . else error("unreadable") end;
    if (.issues.nodes | type) != "array" then error("no list of cards")
    elif (.issues.nodes | length) == 0 then {state: "none"}
    else .issues.nodes[0] | {state: "ok", id: (.id | text), title: (.title | text), url: (.url | text)} end' 2>/dev/null) ||
    found=
  case $(printf '%s' "$found" | jq -r '.state' 2>/dev/null) in
    ok) ;;
    none) die "Linear has no card $card that the saved key can see. Check the ID, then run this again. Nothing was changed." ;;
    *) die "Linear's answer was not one ocnus can read. Something between this machine and Linear may be answering for it. Nothing was changed." ;;
  esac
  # Only the fields asked for are sent.
  input=$(jq -cn --arg title "$title" --argjson titled "$titled" --argjson body "${body:-null}" --argjson described "$described" \
    '{} + (if $titled == 1 then {title: $title} else {} end) + (if $described == 1 then {description: $body} else {} end)')
  data=$(linear_update "$key" "$(printf '%s' "$found" | jq -r '.id')" "$input" 'identifier title url description') ||
    exit 1
  # What Linear saved: the title asked for, and a description.
  saved=$(printf '%s' "$data" | jq -r --arg title "$title" --argjson titled "$titled" --argjson described "$described" '
    .issueUpdate.issue as $card
    | if ($card | type) != "object" or ($card.title | type) != "string" then "unreadable"
      elif $titled == 1 and $card.title != $title then "title"
      elif $described == 1 and (($card.description | type) != "string" or ($card.description | test("\\S") | not))
        then "description"
      else "ok" end' 2>/dev/null) || saved=
  case $saved in
    ok) ;;
    title) die "Linear changed $card, but its answer shows it with another title than '$title'. Look at it in Linear." ;;
    description) die "Linear changed $card, but its answer shows it with no description. Look at it in Linear." ;;
    *) die "Linear's answer did not show $card changed. Look at it in Linear before you run this again." ;;
  esac
  was=$(printf '%s' "$found" | jq -r "$PLAIN_DEF"' .title | plain')
  if [ "$titled" = 1 ] && [ "$described" = 1 ]; then what="title and description (the title was: $was)"
  elif [ "$titled" = 1 ]; then what="title (it was: $was)"
  else what=description
  fi
  say "Changed $card's $what"
  printf '%s' "$found" | jq -r "$PLAIN_DEF"' .url | plain'
}
