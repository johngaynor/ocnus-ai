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

# The command changes any card it is given, whatever its status: it asks
# Linear for none, and a card in In Progress with a Specification is changed
# like any other. It reads the card's description, to keep its sections, but
# a change of title alone sends no field but the title, so the card's status,
# labels, description and the rest stay as they are. The question it asks is
# within what Linear allows one to cost (question_cost).
case_linear_edit_changes_a_card_in_any_status() {
  local query cost
  saved_key; stub_linear
  linear_answers "$(edit_read '. + {state: {name: "In Progress", type: "started"},
      description: "+++ ## Specification\n**Why:** A manager can download the order list.\n+++"}')" \
    "$(edit_saved "$EDIT_NEW_TITLE" "$ORIGINAL")"
  out=$("$E" linear edit ABC-122 --title "$EDIT_NEW_TITLE" 2>&1 < /dev/null) || fail "linear edit exited non-zero: $out"
  query=$(sent_body 1 | jq -r .query)
  ! grep -q state <<< "$query" || fail "asked Linear for the card's status: $query"
  grep -q description <<< "$query" || fail "did not ask Linear for the card's description, to keep its sections: $query"
  [ "$(edit_sent | jq -c '.input | keys')" = '["title"]' ] || fail "sent more than the title: $(edit_sent)"
  if ! cost=$(sent_body 1 | question_cost 2>&1); then
    fail "could not count what the question costs: $cost"
  elif [ "$cost" -gt 10000 ]; then
    fail "the question costs $cost points, over Linear's cap of 10000"
  fi
}

# --- keeping a card's sections ----------------------------------------------

# A card that has been written up, as Linear keeps it: the text above its
# sections, which shows a fold in a code block, the card's text and no
# section, then its Specification and Plan, folded, and its open Breakdown,
# with a line that ends with \r, as Linear's copy may.
EDIT_ABOVE='Managers keep asking for the order list.

```
+++ ## Plan
```'
EDIT_WRITTEN=$'+++ ## Specification\r
**Why:** A manager can download the order list.
+++

+++ ## Plan
**Approach:** A button on the orders page.
+++

## Breakdown

One piece.'
# The new text above the sections, as the chat gives it.
EDIT_NEW_ABOVE='Managers keep asking for the order list, as a CSV or an Excel file.'
# Linear's answer when the written-up card is read, in status In Progress.
edit_read_written() {
  edit_read '. + {state: {name: "In Progress", type: "started"}}' |
    jq -c --arg d "$EDIT_ABOVE

$EDIT_WRITTEN" '.data.issues.nodes[0].description = $d'
}

# A description change to a written-up card takes the place of the text
# above its first section alone, a fold in a code block being the card's
# text: the Specification, the Plan and the Breakdown below it are sent back
# word for word, \r and all. Linear's copy may drop the \r, which leaves
# them as they were. It says the description changed and the sections were
# kept, then the link, and with the title too, both.
case_linear_edit_keeps_the_cards_sections() {
  local want
  saved_key; stub_linear
  want="$EDIT_NEW_ABOVE

$EDIT_WRITTEN"
  linear_answers "$(edit_read_written)" "$(edit_saved "$EDIT_TITLE" "$(printf '%s' "$want" | tr -d '\r')")"
  out=$(printf '\n%s\n\n' "$EDIT_NEW_ABOVE" | "$E" linear edit ABC-122 --description 2>"$TMP/err") ||
    fail "linear edit exited non-zero: $(cat "$TMP/err")"
  [ "$(edit_sent)" = "$(jq -cn --arg d "$want" '{id: "uuid-122", input: {description: $d}}')" ] ||
    fail "did not send the new text above the card's sections, with the sections as they were: $(edit_sent)"
  [ "$out" = "Changed ABC-122's description, and kept its sections as they were
$EDIT_URL" ] || fail "did not say what changed: $out"
  [ ! -s "$TMP/err" ] || fail "said something on stderr: $(cat "$TMP/err")"
  fresh_answers "$(edit_read_written)" "$(edit_saved "$EDIT_NEW_TITLE" "$want")"
  out=$(printf '%s\n' "$EDIT_NEW_ABOVE" | "$E" linear edit ABC-122 --title "$EDIT_NEW_TITLE" --description 2>&1) ||
    fail "linear edit with a title exited non-zero: $out"
  [ "$(edit_sent)" = "$(jq -cn --arg t "$EDIT_NEW_TITLE" --arg d "$want" '{id: "uuid-122", input: {title: $t, description: $d}}')" ] ||
    fail "did not send the new title, and the new text above the sections with them: $(edit_sent)"
  [ "$out" = "Changed ABC-122's title and description (the title was: $EDIT_TITLE), and kept its sections as they were
$EDIT_URL" ] || fail "did not say what changed: $out"
}

# A card whose sections are written as >>>, as Linear's own tools show them,
# keeps them as well.
case_linear_edit_keeps_sections_written_as_its_own_tools_show_them() {
  local written want
  saved_key; stub_linear
  written=$(printf '%s' "$EDIT_WRITTEN" | tr -d '\r' | sed 's/^+++/>>>/')
  want="$EDIT_NEW_ABOVE

$written"
  linear_answers "$(edit_read | jq -c --arg d "$EDIT_ABOVE

$written" '.data.issues.nodes[0].description = $d')" "$(edit_saved "$EDIT_TITLE" "$want")"
  out=$(printf '%s\n' "$EDIT_NEW_ABOVE" | "$E" linear edit ABC-122 --description 2>&1) ||
    fail "linear edit exited non-zero: $out"
  [ "$(edit_sent | jq -r .input.description)" = "$want" ] ||
    fail "did not keep the sections written as >>>: $(edit_sent)"
}

# A card a research card's research step answered before a researched card
# had one Research section: its Question and its Notes folded, and its
# Findings open between them, as `linear section` wrote them then.
EDIT_OLD_RESEARCH='+++ ## Question
How are orders exported?
+++

## Findings

The export job writes the CSV.

### Proposed cards

1. **Export as Excel**: add an Excel export.

+++ ## Notes
api/app/orders/export.py writes it.
+++'
# A card the old research step answered keeps its Question, Findings and
# Notes as it keeps any section, though `linear section` writes none of them
# now, and so does such a card started again with --research, whose new
# Research section and Specification are below them: a new description
# takes the place of the text above the first of them alone, and says the
# sections were kept.
case_linear_edit_keeps_an_old_research_cards_sections() {
  local sections want
  saved_key; stub_linear
  for sections in "$EDIT_OLD_RESEARCH" "$EDIT_OLD_RESEARCH

## Research

### Question

How are orders exported?

+++ ## Specification
**Why:** A manager can download the order list.
+++"; do
    want="$EDIT_NEW_ABOVE

$sections"
    fresh_answers "$(edit_read | jq -c --arg d "Export the orders.

$sections" '.data.issues.nodes[0].description = $d')" "$(edit_saved "$EDIT_TITLE" "$want")"
    out=$(printf '%s\n' "$EDIT_NEW_ABOVE" | "$E" linear edit ABC-122 --description 2>&1) ||
      { fail "linear edit exited non-zero on an old research card: $out"; continue; }
    [ "$(edit_sent | jq -r .input.description)" = "$want" ] ||
      fail "did not keep the old research card's sections below the new text: $(edit_sent)"
    case $out in *'and kept its sections as they were'*) ;; *) fail "did not say the sections were kept: $out" ;; esac
  done
  # A new description with one of their headings is refused, as for any
  # section's.
  fresh_answers "$(edit_read | jq -c --arg d "Export the orders.

$EDIT_OLD_RESEARCH" '.data.issues.nodes[0].description = $d')"
  out=$(printf '%s\n\n## Findings\n\nNone.\n' "$EDIT_NEW_ABOVE" | "$E" linear edit ABC-122 --description 2>&1) &&
    fail "changed an old research card to a description with its Findings' heading: $out"
  case $out in *"the new description has a section's heading, ## Findings."*) ;; *) fail "did not name the Findings' heading: $out" ;; esac
}

# What Linear saved is read back: when its copy has lost a section, folded or
# open, it says which, and when its sections are not as they were, it says
# that, each with what to look at, and prints nothing on stdout.
case_linear_edit_says_when_linear_loses_a_section() {
  local sent
  saved_key; stub_linear
  sent="$EDIT_BODY

$EDIT_WRITTEN"
  linear_answers "$(edit_read_written)" "$(edit_saved "$EDIT_TITLE" "${sent%%+++ ## Plan*}")"
  edit_fails 'a Plan Linear lost' "*Linear changed ABC-122's description, but its copy has lost the card's Plan*Look at the card in Linear*" \
    --description
  fresh_answers "$(edit_read_written)" "$(edit_saved "$EDIT_TITLE" "$EDIT_NEW_ABOVE")"
  edit_fails 'every section lost' "*but its copy has lost the card's Specification, Plan and Breakdown,*" --description
  fresh_answers "$(edit_read_written)" "$(edit_saved "$EDIT_TITLE" "${sent%%## Breakdown*}")"
  edit_fails 'the Breakdown lost' "*but its copy has lost the card's Breakdown,*" --description
  fresh_answers "$(edit_read_written)" "$(edit_saved "$EDIT_TITLE" "${sent/One piece./Two pieces.}")"
  edit_fails 'a section changed' "*Linear changed ABC-122's description, but its copy does not have the card's sections as they were*Look at the card in Linear*" \
    --description
}

# A new description with a section's heading in it, which would put that
# section on the card twice, or with a code block it does not close, which
# would hide the sections below it, changes nothing on a card with sections,
# and says why: Linear is asked for the card alone. A section's heading in a
# code block the text closes is the card's text, and is sent.
case_linear_edit_refuses_a_description_that_would_change_the_sections() {
  local heading
  saved_key; stub_linear
  linear_answers "$(edit_read_written)"
  out=$(printf '%s\n\n%s\n' "$EDIT_NEW_ABOVE" "$EDIT_WRITTEN" | "$E" linear edit ABC-122 --description 2>&1) &&
    fail "changed a card to a description with its sections twice: $out"
  case $out in *"the new description has a section's heading, +++ ## Specification"*"Give only the text above ABC-122's sections"*'Nothing was changed'*) ;;
    *) fail "did not say the new description has a section's heading: $out" ;; esac
  # An open section's heading, as linear section finds it, and one written
  # in any way Markdown reads as that heading, which Linear may tidy into it:
  # with blank space around it or inside it, up to three spaces in, or with
  # a closing run of #.
  for heading in '## Breakdown' '## Research' '## Findings' '+++ ## Specification ' '  >>>  ## Plan' '   ## Breakdown' \
      '## Breakdown ##' '## Research #' '## Findings #' '+++ ## Plan ##'; do
    fresh_answers "$(edit_read_written)"
    out=$(printf '%s\n\n%s\n\nTwo pieces.\n' "$EDIT_NEW_ABOVE" "$heading" | "$E" linear edit ABC-122 --description 2>&1) &&
      fail "changed a card to a description with the heading '$heading': $out"
    case $out in *"the new description has a section's heading, $heading."*'Nothing was changed'*) ;;
      *) fail "did not say the new description has the heading '$heading': $out" ;; esac
    [ "$(curl_count)" = 1 ] || fail "changed the card with the heading '$heading': $(curl_calls)"
  done
  # The name of an open section underlined with dashes, which Markdown reads
  # as its heading too.
  fresh_answers "$(edit_read_written)"
  out=$(printf '%s\n\nBreakdown\n---------\n\nTwo pieces.\n' "$EDIT_NEW_ABOVE" | "$E" linear edit ABC-122 --description 2>&1) &&
    fail "changed a card to a description with the Breakdown's name underlined: $out"
  case $out in *"the new description has a section's heading, Breakdown, underlined."*'Nothing was changed'*) ;;
    *) fail "did not say the new description has the Breakdown's name underlined: $out" ;; esac
  [ "$(curl_count)" = 1 ] || fail "changed the card with the Breakdown's name underlined: $(curl_calls)"
  fresh_answers "$(edit_read_written)"
  out=$(printf '%s\n\n```\nnpm test\n' "$EDIT_NEW_ABOVE" | "$E" linear edit ABC-122 --description 2>&1) &&
    fail "changed a card to a description with a code block it does not close: $out"
  case $out in *"the new description opens a code block it does not close, which would hide ABC-122's sections"*'Nothing was changed'*) ;;
    *) fail "did not say the new description opens a code block it does not close: $out" ;; esac
  [ "$(curl_count)" = 1 ] || fail "changed the card with a code block it does not close: $(curl_calls)"
  # A block opened with three backticks closes only on backticks: tildes are
  # its text, so the sections below would be in it.
  fresh_answers "$(edit_read_written)"
  out=$(printf '%s\n\n```\nnpm test\n~~~\n' "$EDIT_NEW_ABOVE" | "$E" linear edit ABC-122 --description 2>&1) &&
    fail "changed a card to a description whose code block a fence of tildes does not close: $out"
  case $out in *"opens a code block it does not close"*) ;; *) fail "did not say a fence of tildes leaves it open: $out" ;; esac
  [ "$(curl_count)" = 1 ] || fail "changed the card with a code block tildes do not close: $(curl_calls)"
  # A closed block that shows a fence of the other kind is the card's text,
  # and so is a section's heading in a code block the text closes.
  fresh_answers "$(edit_read_written)" "$(edit_saved "$EDIT_TITLE" "$(printf '%s\n\n~~~\n```\n~~~' "$EDIT_NEW_ABOVE")

$EDIT_WRITTEN")"
  out=$(printf '%s\n\n~~~\n```\n~~~\n' "$EDIT_NEW_ABOVE" | "$E" linear edit ABC-122 --description 2>&1) ||
    fail "refused a closed block that shows a fence of the other kind: $out"
  fresh_answers "$(edit_read_written)" "$(edit_saved "$EDIT_TITLE" "$EDIT_ABOVE

$EDIT_WRITTEN")"
  out=$(printf '%s\n' "$EDIT_ABOVE" | "$E" linear edit ABC-122 --description 2>&1) ||
    fail "refused a section's heading in a code block the text closes: $out"
  # Lines four spaces in are a code block, which Markdown never reads as a
  # heading, and neither is a section's name with something else after it.
  for above in "$(printf 'The form a card skill writes:\n\n    +++ ## Specification\n    ...\n    +++')" \
      "$(printf 'How to split it:\n\n    ## Breakdown')" "$(printf '## Breakdown of the costs\n\nBreakdown: two pieces')"; do
    fresh_answers "$(edit_read_written)" "$(edit_saved "$EDIT_TITLE" "$above

$EDIT_WRITTEN")"
    out=$(printf '%s\n' "$above" | "$E" linear edit ABC-122 --description 2>&1) ||
      fail "refused a line Markdown reads as no section's heading: $out"
  done
}

# The card's own text above its sections may show a fence line in a code
# block, as a block of four backticks holding a line of three does, or a
# block of backticks holding a line of tildes: a block closes only on a fence
# of its own character, at least as long, as CommonMark has it, so the
# sections below are found, and kept. A card whose first section is its open
# Breakdown keeps it too.
case_linear_edit_finds_the_sections_below_a_code_block_showing_a_fence() {
  local above want
  saved_key; stub_linear
  want="$EDIT_NEW_ABOVE

$EDIT_WRITTEN"
  for above in "$(printf 'The docs open each example with a fence:\n\n````\n```sh\n````')" \
      "$(printf 'A fence of tildes:\n\n```\n~~~\n```')"; do
    fresh_answers "$(edit_read | jq -c --arg d "$above

$EDIT_WRITTEN" '.data.issues.nodes[0].description = $d')" "$(edit_saved "$EDIT_TITLE" "$want")"
    out=$(printf '%s\n' "$EDIT_NEW_ABOVE" | "$E" linear edit ABC-122 --description 2>&1) ||
      fail "linear edit exited non-zero below a code block showing a fence: $out"
    [ "$(edit_sent | jq -r .input.description)" = "$want" ] ||
      fail "did not keep the sections below a code block showing a fence: $(edit_sent)"
    case $out in *'and kept its sections as they were'*) ;; *) fail "did not say it kept the sections: $out" ;; esac
  done
  want="$EDIT_NEW_ABOVE

## Breakdown

One piece."
  fresh_answers "$(edit_read | jq -c '.data.issues.nodes[0].description = "Intro.\n\n## Breakdown\n\nOne piece."')" \
    "$(edit_saved "$EDIT_TITLE" "$want")"
  out=$(printf '%s\n' "$EDIT_NEW_ABOVE" | "$E" linear edit ABC-122 --description 2>&1) || fail "linear edit exited non-zero: $out"
  [ "$(edit_sent | jq -r .input.description)" = "$want" ] || fail "did not keep an open Breakdown: $(edit_sent)"
}

# A card whose description has a code block never closed, with a section's
# heading in it, may have its sections there: it changes nothing, and says
# why, rather than take the place of the whole description.
case_linear_edit_refuses_a_card_whose_sections_a_code_block_may_hide() {
  saved_key; stub_linear
  linear_answers "$(edit_read | jq -c --arg d "$(printf 'Intro.\n\n```\nnpm test')

$EDIT_WRITTEN" '.data.issues.nodes[0].description = $d')"
  out=$(printf '%s\n' "$EDIT_NEW_ABOVE" | "$E" linear edit ABC-122 --description 2>&1) &&
    fail "changed a card whose sections a code block never closed may hide: $out"
  case $out in *"ABC-122's description has a code block that is never closed, with a section's heading in it"*'Nothing was changed'*) ;;
    *) fail "did not say a code block never closed may hide the sections: $out" ;; esac
  [ "$(curl_count)" = 1 ] || fail "changed the card: $(curl_calls)"
  # A heading Markdown would read as a section's, with a closing run of #, in
  # the block never closed, is refused the same way.
  fresh_answers "$(edit_read | jq -c --arg d "$(printf 'Intro.\n\n```\nnpm test\n\n## Breakdown ##\n\nOne piece.')" '.data.issues.nodes[0].description = $d')"
  out=$(printf '%s\n' "$EDIT_NEW_ABOVE" | "$E" linear edit ABC-122 --description 2>&1) &&
    fail "changed a card whose Breakdown, with a closing run of #, a code block never closed may hide: $out"
  case $out in *"has a code block that is never closed, with a section's heading in it"*) ;;
    *) fail "did not say a code block never closed may hide the Breakdown: $out" ;; esac
}

# A card with no sections works as it did: the new description takes the
# place of the whole of the one there, a section in it and all.
case_linear_edit_takes_the_place_of_a_description_with_no_sections() {
  saved_key; stub_linear
  linear_answers "$(edit_read | jq -c --arg d "$ORIGINAL" '.data.issues.nodes[0].description = $d')" \
    "$(edit_saved "$EDIT_TITLE" "$EDIT_NEW_ABOVE

$EDIT_WRITTEN")"
  out=$(printf '%s\n\n%s\n' "$EDIT_NEW_ABOVE" "$EDIT_WRITTEN" | "$E" linear edit ABC-122 --description 2>&1) ||
    fail "linear edit exited non-zero: $out"
  [ "$(edit_sent | jq -r .input.description)" = "$EDIT_NEW_ABOVE

$EDIT_WRITTEN" ] || fail "did not send the new description whole: $(edit_sent)"
  [ "$out" = "Changed ABC-122's description
$EDIT_URL" ] || fail "did not say what changed: $out"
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
