# Tests for changing a card's title, its description or both with `linear
# edit`, as the Brainstorm chat does when it is asked to. No case reaches
# Linear: a stand-in curl answers from canned files (stub_linear, in
# helpers/linear.sh). Sourced by test/run.sh.

# What the Linear areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/linear.sh"

# --- changing a card: linear edit -------------------------------------------

# The card the Brainstorm chat changes, ABC-122: its title and its link, and
# the new title and description it is given, with a fold written as >>>.
EDIT_TITLE='Export orders as CSV'
EDIT_URL='https://linear.app/x/issue/ABC-122/export-orders-as-csv'
EDIT_NEW_TITLE='Export orders as CSV or Excel'
EDIT_BODY='Staff can download the orders they see as a CSV or Excel file.

>>> Agent notes
The export is in api/app/orders.
>>>'
# Linear's answer when card ABC-122 is read for linear edit: its id, ID,
# title and link. $1, a jq filter, changes the card before it is sent.
edit_read() {
  jq -cn --arg title "$EDIT_TITLE" --arg url "$EDIT_URL" '
    {id: "uuid-122", identifier: "ABC-122", title: $title, url: $url} | '"${1:-.}"'
    | {data: {issues: {nodes: [.]}}}'
}
# Linear's answer to the change: the card as it is now, titled $1, with the
# description $2 in the form Linear keeps it, which folds with +++ where >>>
# was written.
edit_saved() {
  jq -cn --arg title "$1" --arg d "$2" --arg url "$EDIT_URL" '
    {data: {issueUpdate: {success: true, issue: {identifier: "ABC-122", title: $title, url: $url,
      description: ($d | gsub(">>>"; "+++"))}}}}'
}
# What the change sent: the card's id and the input, from the second call.
edit_sent() { sent_body 2 | jq -c '.variables' 2>&1; }
# Run linear edit on ABC-122, with $EDIT_BODY on stdin and the options after
# $2, and fail unless it exits non-zero, prints nothing on stdout, and says
# on stderr what matches the pattern $2, without the key. $1 says which run.
edit_fails() {
  local what=$1 want=$2 out err
  shift 2
  out=$(printf '%s\n' "$EDIT_BODY" | "$E" linear edit ABC-122 "$@" 2>"$TMP/err") && fail "exited zero with $what"
  [ -z "$out" ] || fail "printed on stdout with $what: $out"
  err=$(cat "$TMP/err")
  # shellcheck disable=SC2254
  case $err in $want) ;; *) fail "did not say why, with $what: $err" ;; esac
  case $err in *"$KEY"*) fail "printed the key, with $what: $err" ;; esac
}

# A new title alone: the card is read by its team and number, given in any
# case, then its title alone is sent, made one line, to Linear's id for the
# card. stdin is never read, so what is on it never reaches the card. It says
# the title changed, and what it was, then the link. A title that starts
# with a dash is taken as it is.
case_linear_edit_changes_the_title_alone() {
  saved_key; stub_linear
  linear_answers "$(edit_read)" "$(edit_saved "$EDIT_NEW_TITLE" "$ORIGINAL")"
  out=$(printf '%s\n' "$EDIT_BODY" | "$E" linear edit abc-122 --title "  Export orders as CSV
or Excel " 2>"$TMP/err") || fail "linear edit exited non-zero: $(cat "$TMP/err")"
  [ "$(curl_count)" = 2 ] || fail "asked Linear $(curl_count) times, not twice: $(curl_calls)"
  [ "$(sent_body 1 | jq -c '.variables')" = '{"team":"ABC","number":122}' ] ||
    fail "did not ask for ABC-122 by its team and number: $(sent_body 1)"
  [ "$(edit_sent)" = "$(jq -cn --arg t "$EDIT_NEW_TITLE" '{id: "uuid-122", input: {title: $t}}')" ] ||
    fail "did not send the new title alone: $(edit_sent)"
  [ "$out" = "Changed ABC-122's title (it was: $EDIT_TITLE)
$EDIT_URL" ] || fail "did not say what changed: $out"
  [ ! -s "$TMP/err" ] || fail "said something on stderr: $(cat "$TMP/err")"
  fresh_answers "$(edit_read)" "$(edit_saved '-v is gone' "$ORIGINAL")"
  out=$("$E" linear edit ABC-122 --title '-v is gone' 2>&1 < /dev/null) || fail "a title that starts with a dash was refused: $out"
  [ "$(edit_sent | jq -r .input.title)" = '-v is gone' ] || fail "did not send the title that starts with a dash: $(edit_sent)"
}

# A new description alone, on stdin, with the blank lines at either end
# dropped: it alone is sent. Linear keeps it in its own form, folding with
# +++ where >>> was written, which is still the description asked for. It
# says the description changed, then the link.
case_linear_edit_changes_the_description_alone() {
  saved_key; stub_linear
  linear_answers "$(edit_read)" "$(edit_saved "$EDIT_TITLE" "$EDIT_BODY")"
  out=$(printf '\n%s\n\n' "$EDIT_BODY" | "$E" linear edit ABC-122 --description 2>"$TMP/err") ||
    fail "linear edit exited non-zero: $(cat "$TMP/err")"
  [ "$(edit_sent)" = "$(jq -cn --arg d "$EDIT_BODY" '{id: "uuid-122", input: {description: $d}}')" ] ||
    fail "did not send the new description alone: $(edit_sent)"
  [ "$out" = "Changed ABC-122's description
$EDIT_URL" ] || fail "did not say what changed: $out"
}

# Both at once, in either order: the two are sent, and it says both changed,
# with the title the card had, then the link.
case_linear_edit_changes_the_title_and_the_description() {
  saved_key; stub_linear
  linear_answers "$(edit_read)" "$(edit_saved "$EDIT_NEW_TITLE" "$EDIT_BODY")"
  out=$(printf '%s\n' "$EDIT_BODY" | "$E" linear edit ABC-122 --description --title "$EDIT_NEW_TITLE" 2>"$TMP/err") ||
    fail "linear edit exited non-zero: $(cat "$TMP/err")"
  [ "$(edit_sent)" = "$(jq -cn --arg t "$EDIT_NEW_TITLE" --arg d "$EDIT_BODY" '{id: "uuid-122", input: {title: $t, description: $d}}')" ] ||
    fail "did not send the new title and description: $(edit_sent)"
  [ "$out" = "Changed ABC-122's title and description (the title was: $EDIT_TITLE)
$EDIT_URL" ] || fail "did not say what changed: $out"
}

# The command changes any card it is given, whatever its status and its
# sections: it asks Linear for neither, and a card in In Progress with a
# Specification is changed like any other. Only the chats' prompts keep them
# to cards not yet written up. The change names no field but the title, so
# the card's status, labels and the rest stay as they are.
case_linear_edit_changes_a_card_in_any_status() {
  saved_key; stub_linear
  linear_answers "$(edit_read '. + {state: {name: "In Progress", type: "started"},
      description: "+++ ## Specification\n**Why:** A manager can download the order list.\n+++"}')" \
    "$(edit_saved "$EDIT_NEW_TITLE" "$ORIGINAL")"
  out=$("$E" linear edit ABC-122 --title "$EDIT_NEW_TITLE" 2>&1 < /dev/null) || fail "linear edit exited non-zero: $out"
  ! sent_body 1 | jq -r .query | grep -Eq 'state|description' ||
    fail "asked Linear for the card's status or description: $(sent_body 1 | jq -r .query)"
  [ "$(edit_sent | jq -c '.input | keys')" = '["title"]' ] || fail "sent more than the title: $(edit_sent)"
}

# With no key saved it says how to save one, and asks Linear nothing.
case_linear_edit_without_a_key_says_how_to_save_one() {
  stub_linear
  edit_fails 'no key saved' '*no Linear key is saved*ocnus linear key*' --title "$EDIT_NEW_TITLE"
  [ "$(curl_count)" = 0 ] || fail "asked Linear with no key: $(curl_calls)"
}

# A card Linear does not have is said, and nothing is sent.
case_linear_edit_refuses_a_card_linear_does_not_have() {
  saved_key; stub_linear; linear_answers "$NO_CARD"
  edit_fails 'no such card' '*Linear has no card ABC-122*Nothing was changed*' --description
  [ "$(curl_count)" = 1 ] || fail "changed something: $(curl_calls)"
}

# Linear out of reach, at the read or at the change, says so, and so does
# Linear refusing the change, with what it said. What Linear saved is read
# back: another title, no description, or an answer with no card in it, is
# said, with what to look at, and so is an answer to the read that is not
# Linear's.
case_linear_edit_says_why_a_change_fails() {
  saved_key; stub_linear; echo 6 > "$TMP/linear/exit"
  edit_fails 'Linear out of reach' '*could not reach Linear*' --title "$EDIT_NEW_TITLE"
  rm "$TMP/linear/exit"
  fresh_answers "$(edit_read)"
  linear_gone_from 2
  edit_fails 'Linear gone before the change' '*could not reach Linear*' --description
  rm "$TMP/linear/exit-from"
  fresh_answers "$(edit_read)" "$NO_WRITE"
  linear_status_at 2 400
  edit_fails 'Linear refusing the change' '*Linear answered with an error: Invalid scope: `write` required*' --title "$EDIT_NEW_TITLE"
  rm "$TMP/linear/2.status"
  fresh_answers "$(edit_read)" "$(edit_saved 'Another title' "$ORIGINAL")"
  edit_fails 'another title in the answer' "*Linear changed ABC-122, but its answer shows it with another title than '$EDIT_NEW_TITLE'*" \
    --title "$EDIT_NEW_TITLE"
  fresh_answers "$(edit_read)" "$(edit_saved "$EDIT_TITLE" '')"
  edit_fails 'no description in the answer' '*Linear changed ABC-122, but its answer shows it with no description*' --description
  fresh_answers "$(edit_read)" '{"data":{"issueUpdate":{"success":false,"issue":null}}}'
  edit_fails 'no card in the answer' "*Linear's answer did not show ABC-122 changed*" --title "$EDIT_NEW_TITLE"
  fresh_answers '{"data":{"issues":"none"}}'
  edit_fails 'an answer it cannot read' "*Linear's answer was not one ocnus can read*Nothing was changed*" --title "$EDIT_NEW_TITLE"
  [ "$(curl_count)" = 1 ] || fail "changed a card it could not read: $(curl_calls)"
}

# Something to change, a title with something in it, a description with
# something in it, and a card ID are wanted before Linear is asked.
case_linear_edit_wants_a_change_to_make() {
  saved_key; stub_linear
  edit_fails 'nothing to change' '*say what to change*Nothing was changed*'
  edit_fails 'a blank title' '*the new title is empty*' --title '  '
  edit_fails 'no title after --title' '*give the new title after --title*' --title
  edit_fails 'a title of two arguments' '*as one argument*' --title Export orders
  edit_fails 'two titles' '*give --title once*' --title Export --title Import
  edit_fails 'an unknown option' '*unknown option for linear edit: --nope*' --nope
  out=$(printf '\n  \n' | "$E" linear edit ABC-122 --description 2>&1) && fail "changed a card to a blank description: $out"
  case $out in *'the new description is empty'*) ;; *) fail "did not say the description is empty: $out" ;; esac
  out=$("$E" linear edit ABC-122 --description < /dev/null 2>&1) && fail "changed a card with an empty stdin: $out"
  case $out in *'the new description is empty'*) ;; *) fail "did not say the description is empty: $out" ;; esac
  out=$("$E" linear edit nope --title "$EDIT_NEW_TITLE" 2>&1) && fail "changed a card that is not an ID: $out"
  case $out in *"'nope' is not a card ID"*) ;; *) fail "did not say it is not a card ID: $out" ;; esac
  out=$("$E" linear edit 2>&1) && fail "linear edit with nothing after it exited zero: $out"
  case $out in *'usage: ocnus linear edit'*) ;; *) fail "did not give the usage: $out" ;; esac
  [ "$(curl_count)" = 0 ] || fail "asked Linear: $(curl_calls)"
}

# ocnus help lists linear edit, after linear new.
case_linear_edit_is_in_the_help() {
  local help
  help=$("$E" help) || fail "help exited non-zero"
  case $help in *'ocnus linear new '*'ocnus linear edit <card> [--title <title>] [--description]'*) ;;
    *) fail "ocnus help does not list linear edit after linear new" ;; esac
}
