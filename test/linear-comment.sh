# Tests for commenting on a card with `linear comment`, an archived card
# too. The watch's own comments, which go through the same linear_comment,
# are tested in test/linear-block.sh. No case reaches Linear: a stand-in curl
# answers from canned files (stub_linear, in helpers/linear.sh). Sourced by
# test/run.sh.

# What the Linear areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/linear.sh"

# A comment, in Markdown, with what a shell or JSON could take for its own:
# quotes, a dollar sign and a backslash.
COMMENT='The CSV export has to cover refunds too.

- "Refunded" orders show as **negative** rows, at $0 \ net.'

# Linear's answer to linear comment's question about the card $1, like
# ABC-122: the card, with its link, out of the trash, or in it when $2 is
# true.
comment_find() {
  jq -cn --arg card "$1" --argjson trashed "${2:-false}" '
    {data: {issues: {nodes: [{identifier: $card, url: ("https://linear.app/x/issue/" + $card + "/a-card"),
      trashed: $trashed}]}}}'
}

# The card is found by its team and number, then the comment on stdin, with
# the blank lines at either end dropped, goes to Linear as it is, for that
# card, and nothing else is asked of Linear: the description is left as it
# is. The key goes on curl's stdin. It prints the card and its link. Each
# question is within Linear's cap (question_cost).
case_linear_comment_puts_the_comment_on_the_card() {
  local n cost
  saved_key; stub_linear
  linear_answers "$(comment_find ABC-122)" "$(comment_answer ABC-122)"
  out=$(printf '\n  \n%s\n\n' "$COMMENT" | "$E" linear comment abc-122 2>"$TMP/err") ||
    fail "linear comment exited non-zero: $(cat "$TMP/err")"
  [ "$(curl_count)" = 2 ] || fail "asked Linear $(curl_count) times, not twice: $(curl_calls)"
  [ "$(sent_body 1 | jq -c .variables)" = '{"team":"ABC","number":122}' ] ||
    fail "did not find the card by its team and number: $(sent_body 1)"
  case $(sent_body 2 | jq -r .query) in
    *'commentCreate(input: $input)'*) ;;
    *) fail "the second question did not make a comment: $(sent_body 2)" ;;
  esac
  [ "$(sent_body 2 | jq -c .variables)" = "$(jq -cn --arg body "$COMMENT" '{input: {issueId: "ABC-122", body: $body}}')" ] ||
    fail "did not send the comment as given, for ABC-122: $(sent_body 2)"
  [ -z "$(changes_sent)" ] || fail "changed the card: $(changes_sent)"
  [ "$(curl_calls | grep -c mutation)" = 1 ] || fail "asked Linear to change something besides the comment: $(curl_calls)"
  [ "$(key_given_to_curl)" = "$KEY" ] || fail "curl was not given the key on stdin"
  case $(curl_calls) in *"$KEY"*) fail "passed the key to curl as an argument" ;; esac
  [ "$out" = 'Commented on ABC-122
https://linear.app/x/issue/ABC-122/a-card' ] || fail "did not say which card it commented on: $out"
  [ ! -s "$TMP/err" ] || fail "said something on stderr: $(cat "$TMP/err")"
  for n in 1 2; do
    if ! cost=$(sent_body "$n" | question_cost 2>&1); then
      fail "could not count the cost of question $n: $cost"
    elif [ "$cost" -gt 10000 ]; then
      fail "question $n would cost $cost, over Linear's cap of 10,000: $(sent_body "$n" | jq -r .query)"
    fi
  done
}

# Linear leaves an archived card out of its lists unless asked for it, so the
# card is asked for with the archived ones, and whether it is in the trash,
# and an archived card gets the comment as any other does.
case_linear_comment_comments_on_an_archived_card() {
  saved_key; stub_linear
  linear_answers "$(comment_find LAB-328)" "$(comment_answer LAB-328)"
  out=$(printf '%s\n' "$COMMENT" | "$E" linear comment LAB-328 2>"$TMP/err") ||
    fail "linear comment exited non-zero: $(cat "$TMP/err")"
  case $(sent_body 1 | jq -r .query) in
    *'issues(first: 1, includeArchived: true, filter: {team: {key: {eq: $team}}, number: {eq: $number}})'*'trashed'*) ;;
    *) fail "did not ask for the card among the archived ones, and whether it is in the trash: $(sent_body 1 | jq -r .query)" ;;
  esac
  [ "$(comments_sent)" = "$(printf 'LAB-328\t%s' "$COMMENT")" ] || fail "did not comment on LAB-328: $(comments_sent)"
  [ "$out" = 'Commented on LAB-328
https://linear.app/x/issue/LAB-328/a-card' ] || fail "did not say which card it commented on: $out"
}

# A card Linear does not have, and one in its trash, which has been deleted,
# get no comment, and the card is named, as linear read names it. Nothing is
# printed on stdout.
case_linear_comment_makes_none_on_a_card_linear_lacks() {
  local answer
  saved_key; stub_linear
  for answer in "$NO_CARD" "$(comment_find ABC-122 true)"; do
    fresh_answers "$answer" "$(comment_answer ABC-122)"
    out=$(printf '%s\n' "$COMMENT" | "$E" linear comment ABC-122 2>"$TMP/err") &&
      fail "exited zero when Linear answered: $answer"
    [ -z "$out" ] || fail "printed on stdout when Linear answered $answer: $out"
    case $(cat "$TMP/err") in
      *'Linear has no card ABC-122 that the saved key can see.'*'No comment was made.') ;;
      *) fail "did not say Linear has no card ABC-122 when it answered $answer: $(cat "$TMP/err")" ;;
    esac
    [ "$(curl_count)" = 1 ] || fail "asked Linear more than for the card when it answered $answer: $(curl_calls)"
  done
}

# One card ID, and a comment on stdin with something in it, are wanted before
# Linear is asked anything: blank lines alone, or nothing, are no comment.
case_linear_comment_wants_one_card_and_a_comment() {
  saved_key; stub_linear
  out=$(printf '\n  \n\t\n' | "$E" linear comment ABC-122 2>&1) && fail "made a blank comment: $out"
  case $out in *'the comment is empty'*'No comment was made.') ;; *) fail "did not say the comment is empty: $out" ;; esac
  out=$("$E" linear comment ABC-122 < /dev/null 2>&1) && fail "made a comment from an empty stdin: $out"
  case $out in *'the comment is empty'*) ;; *) fail "did not say the comment is empty: $out" ;; esac
  out=$(printf '%s\n' "$COMMENT" | "$E" linear comment 2>&1) && fail "commented with no card named: $out"
  case $out in *'usage: ocnus linear comment <card>'*) ;; *) fail "did not give the usage: $out" ;; esac
  out=$(printf '%s\n' "$COMMENT" | "$E" linear comment ABC-122 ABC-123 2>&1) && fail "took two cards: $out"
  case $out in *'usage: ocnus linear comment <card>'*) ;; *) fail "did not give the usage for two cards: $out" ;; esac
  out=$(printf '%s\n' "$COMMENT" | "$E" linear comment ABC 2>&1) && fail "took a card ID with no number: $out"
  case $out in *"'ABC' is not a card ID like ABC-122. No comment was made."*) ;; *) fail "did not say ABC is not a card ID: $out" ;; esac
  [ "$(curl_count)" = 0 ] || fail "asked Linear: $(curl_calls)"
}

# Stdin on a terminal would wait for a comment to be typed, so it is
# refused, saying how to give one, before Linear is asked anything.
case_linear_comment_refuses_stdin_on_a_terminal() {
  saved_key; stub_linear
  in_terminal 200 24 "$E" linear comment ABC-122 && fail "exited zero with stdin on a terminal: $(cat "$TMP/terminal")"
  case $(cat "$TMP/terminal") in
    *"give the comment on stdin, like: ocnus linear comment ABC-122 <<'EOF'. No comment was made."*) ;;
    *) fail "did not say to give the comment on stdin: $(cat "$TMP/terminal")" ;;
  esac
  [ "$(curl_count)" = 0 ] || fail "asked Linear: $(curl_calls)"
}

# What Linear answered is checked. An answer about another card than the one
# asked for, or one not in the form of Linear's, makes no comment, and an
# answer to the comment that does not show it made on the card is said
# (linear_comment). Nothing is printed on stdout.
case_linear_comment_checks_what_linear_answered() {
  local answer
  saved_key; stub_linear
  for answer in "$(comment_find ABC-123)" '{"data":{"issues":{"nodes":[{"identifier":"ABC-122"}]}}}' '{"data":{"issues":null}}'; do
    fresh_answers "$answer" "$(comment_answer ABC-122)"
    out=$(printf '%s\n' "$COMMENT" | "$E" linear comment ABC-122 2>"$TMP/err") &&
      fail "exited zero when Linear answered: $answer"
    [ -z "$out" ] || fail "printed on stdout when Linear answered $answer: $out"
    case $(cat "$TMP/err") in
      *"Linear's answer was not one ocnus can read."*'No comment was made.') ;;
      *) fail "did not say Linear's answer $answer could not be read: $(cat "$TMP/err")" ;;
    esac
    [ "$(curl_count)" = 1 ] || fail "made a comment when Linear answered $answer: $(curl_calls)"
  done
  fresh_answers "$(comment_find ABC-122)" '{"data":{"commentCreate":{"success":false,"comment":null}}}'
  out=$(printf '%s\n' "$COMMENT" | "$E" linear comment ABC-122 2>"$TMP/err") && fail "exited zero when Linear made no comment: $out"
  [ -z "$out" ] || fail "printed on stdout when Linear made no comment: $out"
  case $(cat "$TMP/err") in
    *"Linear's answer did not show the comment made on ABC-122."*) ;;
    *) fail "did not say the comment was not made: $(cat "$TMP/err")" ;;
  esac
}

# A key with Read permission alone finds the card, and is refused the
# comment. The command says what Linear said.
case_linear_comment_with_a_key_without_write_says_so() {
  saved_key; stub_linear
  linear_answers "$(comment_find ABC-122)" "$NO_WRITE"
  linear_status_at 2 400
  out=$(printf '%s\n' "$COMMENT" | "$E" linear comment ABC-122 2>"$TMP/err") && fail "exited zero when Linear refused the comment: $out"
  [ -z "$out" ] || fail "printed on stdout when Linear refused the comment: $out"
  case $(cat "$TMP/err") in
    *'Linear answered with an error: Invalid scope: `write` required'*) ;;
    *) fail "did not say Linear answered with an error: $(cat "$TMP/err")" ;;
  esac
}

# ocnus help lists the command, and what it takes.
case_linear_comment_is_in_help() {
  case $("$E" help) in
    *'  ocnus linear comment <card>  '*'with the comment on stdin'*) ;;
    *) fail "ocnus help does not list linear comment: $("$E" help)" ;;
  esac
}
