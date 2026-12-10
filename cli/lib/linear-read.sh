# Linear: reading a card. Sourced by cli/ocnus.
#
# The card skills read a card here, so that the read goes the same way on
# every run, with the card's sections, comments and sub-issues. A mod reads
# it too, with --json.

# Linear's text as a line of a list or of a card: every control character
# becomes a space, so that a newline cannot start what looks like another line
# and an escape sequence cannot reach the terminal. No regex, so any jq does
# it. `task ls` uses it too.
PLAIN_DEF='def plain: explode | map(if . < 32 or (. > 126 and . < 160) then 32 else . end) | implode;'

# How many labels, comments, sub-issues and relations a read asks Linear
# for. A card with more than that is not printed, since what was read would
# pass for the whole of it. The relations are asked for each way: those from
# the card to another card, and those from another card to it.
READ_LABELS=100
READ_COMMENTS=100
READ_SUBS=50
READ_RELATIONS=50

# The question for linear read: the card whole. Its relations of the kind
# "blocks" name the cards it blocks, as their relatedIssue, and its inverse
# relations of that kind the cards that block it, as their issue. Those of
# the kind "related", either way, name the cards it is related to. Linear
# leaves an archived card out of its lists unless asked for it, so it is
# asked for archived cards, with when the card was archived, and its
# sub-issues are too, since archiving a card archives its sub-issues with it
# (archive.sh). Its relations are too, each way, since archiving a card
# archives its relations with it, so that the cards that block it are the
# ones `task start` reads (CARD_BLOCKERS_READ, in linear.sh). A card in
# Linear's trash has been deleted, and is archived too, so each says whether
# it is there.
READ_QUERY='query($team: String!, $number: Float!) {
  issues(first: 1, includeArchived: true, filter: {team: {key: {eq: $team}}, number: {eq: $number}}) {
    nodes {
      identifier title url description archivedAt trashed
      state { name type }
      labels(first: '$READ_LABELS') { nodes { name parent { name } } pageInfo { hasNextPage } }
      parent { identifier title }
      project { name }
      comments(first: '$READ_COMMENTS') { nodes { body createdAt user { name } botActor { name } } pageInfo { hasNextPage } }
      children(first: '$READ_SUBS', includeArchived: true) { nodes { identifier title createdAt trashed state { name type } } pageInfo { hasNextPage } }
      relations(first: '$READ_RELATIONS', includeArchived: true) { nodes { type relatedIssue { identifier title trashed state { name type } } } pageInfo { hasNextPage } }
      inverseRelations(first: '$READ_RELATIONS', includeArchived: true) { nodes { type issue { identifier title trashed state { name type } } } pageInfo { hasNextPage } }
    }
  }
}'

# From the answer to READ_QUERY, on stdin, print "none" when Linear has no
# such card, or has it in its trash, {"more": <what>} when it has more
# comments, sub-issues, labels or relations than were asked for, or
# {"card": <the card>}, the card as linear read --json prints it. archived is
# whether Linear has archived the card, and a sub-issue in the trash is left
# out, and so is a card in the trash that it blocks, is blocked by or is
# related to. A comment's author is the app Linear credits with it, or else the
# user who wrote it. Comments come oldest first, and so
# do sub-issues, in the order they were made, which is the order linear
# slices makes a card's slices in, whatever order Linear lists them in; when
# each was made is left out. blockedBy are the cards that block it and blocks
# the cards it blocks, from its relations of the kind "blocks" alone, done or
# not, each as a sub-issue is, in the order Linear lists them. related are
# the cards it is related to, from its relations of the kind "related"
# either way, done or not, each once, as a sub-issue is: those its own
# relations name first, then those whose relations name it, in the order
# Linear lists them. An answer with a card in it that is not in this form
# did not come from Linear. $group is TYPE_GROUP, and $handover
# HANDOVER_LABEL_GROUP.
READ_SHAPE='
  def text: if type == "string" then . else error("unreadable") end;
  def list: if (.nodes | type) == "array" then .nodes[] else error("unreadable") end;
  def status: if type == "object" then {name: (.name | text), type: (.type | text)} else error("unreadable") end;
  def other: if type == "object" then {id: (.identifier | text), title: (.title | text), status: (.state | status)}
    else error("unreadable") end;
  def live: select(type != "object" or .trashed != true);
  if (.issues.nodes | type) != "array" then error("no list of cards")
  elif (.issues.nodes | length) == 0 or .issues.nodes[0].trashed? == true then "none"
  else .issues.nodes[0]
    | if .comments.pageInfo.hasNextPage? == true then {more: "comments"}
      elif .children.pageInfo.hasNextPage? == true then {more: "sub-issues"}
      elif .labels.pageInfo.hasNextPage? == true then {more: "labels"}
      elif .relations.pageInfo.hasNextPage? == true or .inverseRelations.pageInfo.hasNextPage? == true
        then {more: "relations"}
      else {card: {
        id: (.identifier | text),
        title: (.title | text),
        url: (.url // "" | text),
        status: (.state | status),
        archived: (if .archivedAt == null then false else (.archivedAt | text | true) end),
        type: ([.labels | list | select(.parent.name? == $group) | .name] | first),
        handover: ([.labels | list | select(.parent.name? == $handover) | .name] | first),
        labels: [.labels | list | .name | text],
        parent: (if .parent == null then null else {id: (.parent.identifier | text), title: (.parent.title | text)} end),
        blockedBy: [.inverseRelations | list | select((.type | text) == "blocks") | .issue | live | other],
        blocks: [.relations | list | select((.type | text) == "blocks") | .relatedIssue | live | other],
        related: (reduce ((.relations | list | select((.type | text) == "related") | .relatedIssue | live | other),
            (.inverseRelations | list | select((.type | text) == "related") | .issue | live | other)) as $r
          ([]; if any(.[]; .id == $r.id) then . else . + [$r] end)),
        project: (if .project == null then null else {name: (.project.name | text)} end),
        description: (.description // "" | text),
        comments: ([.comments | list
          | {author: (.botActor.name? // .user.name? // "unknown" | text),
             createdAt: (.createdAt | text), body: (.body // "" | text)}] | sort_by(.createdAt)),
        subIssues: ([.children | list | select(.trashed != true)
          | {id: (.identifier | text), title: (.title | text), status: (.state | status),
             createdAt: (.createdAt | text)}] | sort_by(.createdAt) | map(del(.createdAt)))
      }}
      end
  end'

# The card from READ_SHAPE, on stdin, laid out like the card: its head, with
# (archived) after the status of an archived card, a line for each card that
# blocks it, each card it blocks and each card it is related to, the
# description as written, the comments, each with its
# body indented under who wrote it and when, and the sub-issues. Every field
# is made plain, but the description and the comments keep their line
# breaks, without the \r Linear may end a line with, and lose only the blank
# lines at either end.
READ_TEXT=$PLAIN_DEF'
  def blank: explode | all(. == 32);
  def trim_blank: if length > 0 and (.[0] | blank) then .[1:] | trim_blank
    elif length > 0 and (.[-1] | blank) then .[:-1] | trim_blank else . end;
  def lines: split("\n") | map(rtrimstr("\r") | plain) | trim_blank;
  "\(.id | plain)  \(.title | plain)",
  "Status: \(.status.name | plain)\(if .archived then " (archived)" else "" end)",
  "Labels: \(if .labels == [] then "none" else .labels | map(plain) | join(", ") end)",
  (.handover // empty | "Handover: \(plain)"),
  (.parent // empty | "Parent: \(.id | plain)  \(.title | plain)"),
  (.blockedBy[] | "Blocked by: \(.id | plain)  \(.status.name | plain)  \(.title | plain)"),
  (.blocks[] | "Blocks: \(.id | plain)  \(.status.name | plain)  \(.title | plain)"),
  (.related[] | "Related: \(.id | plain)  \(.status.name | plain)  \(.title | plain)"),
  (.project // empty | "Project: \(.name | plain)"),
  "URL:    \(.url | plain)",
  "",
  ((.description | lines) as $lines | if $lines == [] then "No description." else $lines[] end),
  "",
  "Comments (\(.comments | length))",
  (.comments[]
    | "  \(.author | plain), \(.createdAt | sub("\\.[0-9]+Z$"; "Z") | plain)",
      (.body | lines[] | if blank then "" else "    " + . end)),
  "",
  "Sub-issues (\(.subIssues | length))",
  (.subIssues[] | "  \(.id | plain)  \(.status.name | plain)  \(.title | plain)")'

# Print a card whole, laid out like the card, or with --json as one line of
# JSON, for a mod:
#   {"id":"ABC-122","title":"…","url":"…","status":{"name":"In Progress","type":"started"},
#    "archived":false,"type":"feat","handover":"before build","labels":["feat","before build"],"parent":{"id":"ABC-100","title":"…"},
#    "blockedBy":[{"id":"ABC-121","title":"…","status":{"name":"In Progress","type":"started"}}],
#    "blocks":[{"id":"ABC-130","title":"…","status":{"name":"Todo","type":"unstarted"}}],
#    "related":[{"id":"ABC-140","title":"…","status":{"name":"Backlog","type":"backlog"}}],
#    "project":{"name":"…"},
#    "description":"…",
#    "comments":[{"author":"…","createdAt":"…","body":"…"}],
#    "subIssues":[{"id":"ABC-123","title":"…","status":{"name":"Todo","type":"unstarted"}}]}
# type is the card's label in the Type group, or null, and handover its label
# in the Handover group, or null; parent and project, the
# card's Linear project, are null for a card with none. archived is true for
# a card Linear has archived, which it reads as it does any other. blockedBy
# are the cards that block it, blocks the cards it blocks, and related the cards it
# is related to, either way, done or not. When it fails it prints nothing on
# stdout.
#   ocnus linear read <card> [--json]
linear_read() {
  local card=${1:-} json=0 key vars data shape more=''
  [ "$#" -ge 1 ] && [ "$#" -le 2 ] ||
    die "usage: ocnus linear read <card> [--json], like: ocnus linear read ABC-122"
  case ${2:-} in
    --json) json=1 ;;
    '') ;;
    *) die "unknown option for linear read: $2" ;;
  esac
  [[ $card =~ $CARD_RE ]] || die "'$card' is not a card ID like ABC-122."
  card=$(printf '%s' "$card" | tr '[:lower:]' '[:upper:]')
  linear_tools
  key=$(linear_saved_key) || exit 1
  vars=$(jq -cn --arg team "${card%-*}" --arg number "${card##*-}" '{team: $team, number: ($number | tonumber)}') ||
    die "'$card' is not a card ID like ABC-122."
  data=$(linear_ask "$key" "$READ_QUERY" "$vars") || exit 1
  # Judged by what jq prints: some versions exit zero on an empty answer.
  shape=$(printf '%s' "$data" | jq -c --arg group "$TYPE_GROUP" --arg handover "$HANDOVER_LABEL_GROUP" "$READ_SHAPE" 2>/dev/null) || shape=
  case $shape in
    '{"card":'*) ;;
    '"none"') die "Linear has no card $card that the saved key can see. Check the ID, then run this again." ;;
    '{"more":"comments"}') more="$READ_COMMENTS comments" ;;
    '{"more":"sub-issues"}') more="$READ_SUBS sub-issues" ;;
    '{"more":"labels"}') more="$READ_LABELS labels" ;;
    '{"more":"relations"}') more="$READ_RELATIONS relations" ;;
    *) die "Linear's answer was not one ocnus can read. Something between this machine and Linear may be answering for it." ;;
  esac
  [ -z "$more" ] ||
    die "$card has more than $more, more than ocnus reads, so it printed none of the card: what it read would pass for the whole. Read the card in Linear, or with an agent's Linear tools."
  if [ "$json" = 1 ]; then
    printf '%s' "$shape" | jq -c '.card'
  else
    printf '%s' "$shape" | jq -r '.card | '"$READ_TEXT"
  fi
}
