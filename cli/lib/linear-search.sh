# Linear: searching every card of a space's teams by words. Sourced by
# cli/ocnus.
#
# `linear search` finds the cards that have words in their title or
# description, whatever their status: open, done, canceled, or archived in
# Linear, so that a person, or a chat, can tell whether an idea or a bug has
# a card already. It only reads. Linear's own search (searchIssues) ranks what
# it finds and matches loosely, so it could list a card without the words;
# this asks Linear's list of cards with a filter instead, so a card is listed
# when it has every word and never otherwise.

# The teams Linear knows of those asked for, and one page of their cards,
# archived ones too, that have each word in their title or description:
# $words holds a clause for each word (SEARCH_WORDS). Each card comes with
# its link, its status, when it was made, and when it was archived, which is
# null for one that is not. A card in Linear's trash is archived too, and
# says so with trashed. The pages come in the order the cards were made,
# which nothing changes, so that no card moves onto a page already fetched.
SEARCH_QUERY='query($teams: [String!], $words: [IssueFilter!], $first: Int, $after: String) {
  teams(first: 50, filter: {key: {in: $teams}}) { nodes { key } }
  issues(first: $first, after: $after, includeArchived: true, orderBy: createdAt,
      filter: {team: {key: {in: $teams}}, and: $words}) {
    nodes { identifier title url createdAt archivedAt trashed state { name type } }
    pageInfo { hasNextPage endCursor }
  }
}'

# From the words, a JSON list of strings on stdin, the clauses of $words: for
# each word, the card has it in its title or in its description, in upper or
# lower case. Linear takes a card that meets every clause.
SEARCH_WORDS='[.[] | {or: [{title: {containsIgnoreCase: .}}, {description: {containsIgnoreCase: .}}]}]'

# From the pages of the search (lines of JSON as linear_pages prints them,
# under the name list, slurped), the teams Linear lacks of those asked for,
# $teams, and the cards found: each once, the newest first, by when it was
# made, those made at the same moment in the order Linear gave them. A card
# in Linear's trash has been deleted, so it is left out. An answer with a
# card that is not in this form did not come from Linear, so nothing is
# listed.
SEARCH_SHAPE='
  def text: if type == "string" then . else error("unreadable") end;
  def status: if type == "object" then {name: (.name | text), type: (.type | text)} else error("unreadable") end;
  [.[] | .list | values] as $pages
  | {missing: ($teams - [$pages[0].teams.nodes[].key]),
     cards: ([$pages[] | if (.issues.nodes | type) == "array" then .issues.nodes[] else error("unreadable") end]
       | map(if type == "object" then . else error("unreadable") end)
       | map(select(.trashed != true))
       | to_entries | unique_by(.value.identifier | text)
       | sort_by([(.value.createdAt | text), -.key]) | reverse | map(.value)
       | map({id: (.identifier | text), title: (.title | text), url: (.url | text), status: (.state | status),
              archived: (if .archivedAt == null then false else (.archivedAt | text | true) end)}))}'

# The words, as a search line names them: each in double quotes, made plain,
# with "and" between the last two and commas between the rest. It needs
# PLAIN_DEF, from linear-read.sh, put before it where it is used, so that
# this file loads alone.
SEARCH_NAMED='
  map("\"" + plain + "\"") | if length < 2 then join("") else (.[:-1] | join(", ")) + " and " + .[-1] end'

# The words given, as a JSON list of strings, one --arg each, so that a word
# holding a newline or a quote is still the one word.
#   search_words <word>...
search_words() {
  local words='[]' word
  for word in "$@"; do
    words=$(jq -cn --argjson words "$words" --arg word "$word" '$words + [$word]') ||
      die "could not put the search together."
  done
  printf '%s' "$words"
}

LINEAR_SEARCH_USAGE='usage: ocnus linear search <space> <word>..., or: ocnus linear search --all <word>..., like: ocnus linear search demo export "order list"'

# ocnus linear search <space> <word>... | --all <word>...: list the cards of
# the space's Linear teams that have every word in their title or
# description, whatever their status, archived ones too, with --all in the
# space's place for every space at once (search_all). Each word is one
# argument, so a phrase in quotes is one word. It takes no option: a word
# that starts with -- is refused, as are no words and an empty one, before
# Linear is asked anything. It needs only Read permission.
linear_search() {
  local name=${1:-} word blank='^[[:space:]]*$'
  [ "$#" -ge 1 ] || die "$LINEAR_SEARCH_USAGE"
  shift
  [ "$#" -ge 1 ] || die "linear search needs at least one word to search for. $LINEAR_SEARCH_USAGE"
  for word in "$@"; do
    case $word in
      --*) die "'$word' is not a word to search for: linear search takes no option but --all, in the space's place. $LINEAR_SEARCH_USAGE" ;;
    esac
    [[ ! $word =~ $blank ]] || die "linear search was given an empty word, which every card has. $LINEAR_SEARCH_USAGE"
  done
  if [ "$name" = --all ]; then
    search_all "$@"
  else
    space_dir "$name" >/dev/null
    search_space "$name" 0 "$@"
  fi
}

# The cards of a space that have every word, as `linear search <space>`
# lists them, or stop, as die does, saying why. Each card is a line, its ID,
# its status, with (archived) after it for an archived card, and its title,
# and its link is indented below it. With all 1, as `linear search --all`
# lists the space: under a line that names it, each card's line starting
# with the space's name, and nothing at all when it has no such card.
#   search_space <space> <all: 1 or 0> <word>...
search_space() {
  local name=$1 all=$2 dir keys team teams words vars key pages found missing named
  local -a list=()
  shift 2
  dir=$(space_dir "$name")
  # Read first, so that a bad line in the teams file stops it with its own
  # message, not one saying there is no team.
  keys=$(space_teams "$dir") || exit 1
  while IFS= read -r team; do [ -z "$team" ] || list+=("$team"); done <<< "$keys"
  [ "${#list[@]}" -gt 0 ] ||
    die "space '$name' has no Linear team, so there are no cards to search. Set it with: ocnus space team $name <team key>, like: ocnus space team $name ABC"
  linear_tools
  key=$(linear_saved_key) || exit 1
  teams=$(printf '%s\n' "${list[@]}" | jq -Rcn '[inputs]')
  words=$(search_words "$@")
  vars=$(printf '%s' "$words" | jq -c --argjson teams "$teams" "{teams: \$teams, words: $SEARCH_WORDS}") ||
    die "could not put the search together."
  pages=$(linear_pages "$key" list cards "$SEARCH_QUERY" "$vars") || exit 1
  # The pages go to jq on stdin, not as an argument: a long list of cards is
  # more than a command's arguments may hold.
  found=$(printf '%s\n' "$pages" | jq -cs --argjson teams "$teams" "$SEARCH_SHAPE" 2>/dev/null) ||
    die "Linear's answer was not one ocnus can read."
  missing=$(printf '%s' "$found" | jq -r '.missing | join(", ")')
  [ -z "$missing" ] ||
    die "Linear has no team with the key $missing that the saved key can see. See the space's teams with: ocnus space team $name"
  if [ "$(printf '%s' "$found" | jq '.cards | length')" = 0 ]; then
    [ "$all" = 0 ] || return 0
    named=$(printf '%s' "$words" | jq -r "$PLAIN_DEF$SEARCH_NAMED")
    say "No card in '$name' has $named in its title or description."
    return 0
  fi
  if [ "$all" = 1 ]; then
    named=$(printf '%s' "$words" | jq -r "$PLAIN_DEF$SEARCH_NAMED")
    say "Cards in '$name' with $named"
  fi
  # Titles and status names are anyone's text, so every control character
  # becomes a space (PLAIN_DEF, in linear-read.sh), as in `task ls`.
  printf '%s' "$found" |
    jq -r --arg space "$([ "$all" = 0 ] || printf '%s  ' "$name")" "$PLAIN_DEF"'
      .cards[] | "\($space | plain)\(.id | plain)  \(.status.name | plain)\(if .archived then " (archived)" else "" end)  \(.title | plain)",
        "    \(.url | plain)"'
}

# `linear search --all`: every space's cards that have the words, each space
# in a subshell of its own (each_space), in the order `space ls` lists the
# spaces. A space with no such card is left out, and a space that cannot be
# searched, such as one with no team, is named with what `linear search
# <space>` says for it. When no space has such a card, it says so in one
# line. It exits 0 once it has been through every space.
#   search_all <word>...
search_all() {
  local named
  command -v jq >/dev/null 2>&1 || die "jq is not installed, and ocnus needs it to ask Linear anything. Install it, then run this again."
  if [ -z "$(space_names)" ]; then
    say "$NO_SPACES"
    return 0
  fi
  each_space search_space 1 "$@"
  each_plain 'Could not search the cards in'
  [ "$EACH_LISTED" = 0 ] || return 0
  named=$(search_words "$@" | jq -r "$PLAIN_DEF$SEARCH_NAMED")
  each_none "No card has $named in its title or description"
}
