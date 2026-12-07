# Linear: commenting on a card. Sourced by cli/ocnus.
#
# ocnus's watch on the merges comments on a card that a merge freed in part
# but that it could not start (chain.sh), so that the human hears of it on
# the card. A comment is all it writes there: nothing else in Linear is
# changed, and no relation is removed.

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
