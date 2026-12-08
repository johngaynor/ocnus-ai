# Linear: commenting on a card. Sourced by cli/ocnus.
#
# ocnus's watch on the merges comments on a card that a merge freed in part
# but that it could not start (chain.sh), so that the human hears of it on
# the card. A comment is all it writes there: nothing else in Linear is
# changed, and no relation is removed. `linear comment` lets a person, or a
# chat they ask, comment on any card the same way: a card in any status, an
# archived one too.

# The question that makes a comment. Linear takes the card by its ID, such as
# ABC-122, and answers with the comment it made and the card it is on.
COMMENT_CREATE='mutation($input: CommentCreateInput!) {
  commentCreate(input: $input) { success comment { id body issue { identifier } } }
}'

# Comment on a card, and read back from Linear's answer that the comment was
# made, on that card, or stop and say why. Its text is not read back: Linear
# may change the Markdown as it saves it. It asks Linear once, and prints
# nothing when the comment is made.
#   linear_comment <card ID, in upper case> <the comment, in Markdown>
linear_comment() {
  local card=$1 body=$2 key vars made
  linear_tools
  key=$(linear_saved_key) || exit 1
  vars=$(jq -cn --arg card "$card" --arg body "$body" '{input: {issueId: $card, body: $body}}' 2>/dev/null) ||
    die "could not put the comment on $card together."
  made=$(linear_ask "$key" "$COMMENT_CREATE" "$vars") || exit 1
  [ "$(printf '%s' "$made" | jq -r --arg card "$card" '.commentCreate | type == "object" and .success == true
      and (.comment | type == "object") and (.comment.id | type == "string")
      and .comment.issue.identifier? == $card' 2>/dev/null)" = true ] ||
    die "Linear's answer did not show the comment made on $card. Look at $card in Linear."
}

# The question that finds the card for linear comment, by its team and
# number, with its link. Linear leaves an archived card out of its lists
# unless asked for it, so it is asked for archived cards, and an archived
# card gets the comment as any other does. A card in Linear's trash has been
# deleted, and is archived too, so each says whether it is there.
COMMENT_FIND='query($team: String!, $number: Float!) {
  issues(first: 1, includeArchived: true, filter: {team: {key: {eq: $team}}, number: {eq: $number}}) {
    nodes { identifier url trashed }
  }
}'

# From the answer to COMMENT_FIND, on stdin, the card as {"state": "ok",
# url}, or {"state": "none"} when Linear has no such card, or has it in its
# trash, as linear read takes one there. An answer with a card in it that is
# not in this form, or that is not the card asked for, $card, did not come
# from Linear.
COMMENT_SHAPE='
  def text: if type == "string" then . else error("unreadable") end;
  if (.issues.nodes | type) != "array" then error("no list of cards")
  elif (.issues.nodes | length) == 0 or .issues.nodes[0].trashed? == true then {state: "none"}
  else .issues.nodes[0]
    | if (.identifier | text) != $card then error("another card") else {state: "ok", url: (.url | text)} end
  end'
LINEAR_COMMENT_USAGE='usage: ocnus linear comment <card>, with the comment on stdin, like: ocnus linear comment ABC-122 <<'"'"'EOF'"'"

# Comment on a card, in any status, an archived one too, with the comment on
# stdin, in Markdown. Blank lines at either end are dropped. A comment with
# nothing else in it, or stdin on a terminal, is refused before Linear is
# asked anything. The card is found first, by its team and number, so a card
# Linear does not have, or has in its trash, gets no comment. Then the
# comment is made and read back, with linear_comment. Nothing else on the
# card changes. It prints the card and its link:
#   Commented on ABC-122
#   https://linear.app/…
# When it fails it prints nothing on stdout.
#   ocnus linear comment <card>
linear_comment_cmd() {
  local card=${1:-} body key vars data found url
  [ "$#" -eq 1 ] || die "$LINEAR_COMMENT_USAGE"
  [[ $card =~ $CARD_RE ]] || die "'$card' is not a card ID like ABC-122. No comment was made."
  card=$(printf '%s' "$card" | tr '[:lower:]' '[:upper:]')
  [ ! -t 0 ] ||
    die "give the comment on stdin, like: ocnus linear comment $card <<'EOF'. No comment was made."
  # jq reads the comment, so it is checked for before the comment is.
  linear_tools
  # Blank lines at either end are dropped.
  body=$(jq -Rs 'sub("\\A\\s+"; "") | sub("\\s+\\z"; "")') || die "could not read the comment. No comment was made."
  [ "$body" != '""' ] ||
    die "the comment is empty. Give what it says on stdin, like: ocnus linear comment $card <<'EOF'. No comment was made."
  body=$(printf '%s' "$body" | jq -r .) || die "could not read the comment. No comment was made."
  key=$(linear_saved_key) || exit 1
  vars=$(jq -cn --arg team "${card%-*}" --arg number "${card##*-}" '{team: $team, number: ($number | tonumber)}') ||
    die "'$card' is not a card ID like ABC-122. No comment was made."
  data=$(linear_ask "$key" "$COMMENT_FIND" "$vars") || exit 1
  # Judged by what jq prints: some versions exit zero on an empty answer.
  found=$(printf '%s' "$data" | jq -c --arg card "$card" "$COMMENT_SHAPE" 2>/dev/null) || found=
  case $(printf '%s' "$found" | jq -r '.state' 2>/dev/null) in
    ok) url=$(printf '%s' "$found" | jq -r '.url') ;;
    none) die "Linear has no card $card that the saved key can see. Check the ID, then run this again. No comment was made." ;;
    *) die "Linear's answer was not one ocnus can read. Something between this machine and Linear may be answering for it. No comment was made." ;;
  esac
  linear_comment "$card" "$body"
  say "Commented on $card"
  say "$url"
}
