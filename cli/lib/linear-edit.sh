# Linear: changing a card, with linear edit. Sourced by cli/ocnus.
#
# The Brainstorm chat (brainstorm.sh) changes the title or the description of
# any card the human names with `linear edit`, when they ask it to, as it
# makes one with `linear new`, whatever the card's status. A description
# change takes the place of the text above the card's sections alone: the
# sections the card skills write, from the first of them on, and those a
# research card had before a researched card had one Research section
# (KEPT_SECTIONS, in linear-write.sh), stay as they are, so a chat never has
# to write them out again.

# The question for linear edit: the card, with Linear's own id for it, its
# title, which is said back when it changes, its link, and its description,
# whose sections a new description keeps.
EDIT_QUERY='query($team: String!, $number: Float!) {
  issues(first: 1, filter: {team: {key: {eq: $team}}, number: {eq: $number}}) {
    nodes { id identifier title url description }
  }
}'
LINEAR_EDIT_USAGE='usage: ocnus linear edit <card> [--title <title>] [--description], with the new description on stdin for --description: the text above the card'"'"'s sections, which stay as they are'

# A card's sections, in a description: each line that starts one of the
# sections the card skills write, as linear section finds them
# (SECTION_FORMS): a folded one as "+++ ## <name>" or ">>> ## <name>", an open
# one as "## <name>", and either outside a fenced code block, which is the
# card's text. A card skill writes each section below the ones there, so the
# first such line starts them all, and everything from it on is the card's
# sections. These go after SECTION_FORMS where they are used, since this file
# may load before linear-write.sh does. SECTION_FORMS names $name and $open,
# which these never use: jq wants them given all the same. $sections is
# KEPT_SECTIONS, and $opens is KEPT_OPEN_SECTIONS.
#   - is_section: a line that starts a section, as linear section finds it.
#   - loose_lines($all): the line of a text where each heading starts that
#     Markdown reads as a section's, which Linear may tidy into the form
#     linear section finds once saved: up to three spaces in, with any blank
#     space inside it and a closing run of #, or an open section's name
#     underlined with dashes. A line four spaces in is code, never a heading.
#     Lines in a code block are left out, or with $all, read too.
#   - sections_from: the description from its first section on, as it is,
#     or null for one with no section.
#   - plain: a text with no \r at its lines' ends, which Linear may keep or
#     drop, each fold outside a code block written as +++, the form Linear
#     keeps it in whatever it was written with, and no blank space at its
#     end, for comparing two.
#   - section_names: the name of each section a text starts, in order.
EDIT_SECTIONS='
  def is_section: . as $l
    | any($sections | split(" ")[];
        . as $n | if any($opens | split(" ")[]; . == $n) then $l == "## " + $n
        else $l == "+++ ## " + $n or $l == ">>> ## " + $n end);
  def heading_form($n): if any($opens | split(" ")[]; . == $n) then "##" else "(\\+\\+\\+|>>>)[ \\t]+##" end;
  def loose_heading: . as $line
    | any($sections | split(" ")[]; . as $n | $line | test("^ {0,3}" + heading_form($n) + "[ \\t]+" + $n + "([ \\t]+#+)?[ \\t]*$"));
  def loose_name: . as $line | any($opens | split(" ")[]; . as $n | $line | test("^ {0,3}" + $n + "[ \\t]*$"));
  def is_underline: test("^ {0,3}-+[ \\t]*$");
  def loose_lines($all): (. // "") | split("\n") | map(rtrimstr("\r")) as $l
    | (if $all then [$l[] | false] else ($l | in_code) end) as $code
    | [range(0; $l | length) | select(($code[.] | not)
        and (($l[.] | loose_heading)
          or (($l[.] | loose_name) and . + 1 < ($l | length) and ($code[. + 1] | not) and ($l[. + 1] | is_underline))))];
  def lines_where(f): (. // "") | split("\n") | map(rtrimstr("\r")) as $l | ($l | in_code) as $code
    | [range(0; $l | length) | select(($code[.] | not) and ($l[.] | f))];
  def section_lines: lines_where(is_section);
  def sections_from: (. // "") as $d | ($d | section_lines | .[0]) as $at
    | if $at == null then null else $d | split("\n") | .[$at:] | join("\n") | trim_end end;
  def plain: split("\n") | map(rtrimstr("\r")) | . as $l | ($l | in_code) as $code
    | [range(0; $l | length) | if ($code[.] | not) and ($l[.] | is_fold) then $l[.] | sub("^>>>"; "+++") else $l[.] end]
    | join("\n") | trim_end;
  def section_names: (. // "") as $d | ($d | split("\n") | map(rtrimstr("\r"))) as $l
    | [$d | section_lines | .[] | $l[.] | sub("^((\\+\\+\\+|>>>) )?## "; "")];
  def said: if length == 1 then .[0] else (.[:-1] | join(", ")) + " and " + .[-1] end;'

# The new description, from the card's description and the new text above
# its sections, on stdin as {description, body}, after EDIT_SECTIONS. Prints
# {state, new}:
#   - "hidden" for a card whose description has a code block never closed,
#     with a line in it that would start a section: the card's sections may
#     be there, so none is taken to be missing.
#   - "none" for a card with no section, whose description the new one takes
#     the place of whole.
#   - "section", with the first line of the new text that Markdown reads as
#     a section's heading, since the card's sections stay below it.
#   - "code" for new text that hides the sections, as a code block it does
#     not close does.
#   - "ok" with the new text above the card's sections, kept as they are,
#     which it gives as kept.
EDIT_PLACE='
  (.description | sections_from) as $kept
  | (.description // "" | split("\n") | map(rtrimstr("\r"))) as $was
  | ($was | fences | last | .open?) as $unclosed
  | .body as $body
  | if $kept == null and $unclosed != null and ($was[($unclosed + 1):] | join("\n") | loose_lines(true) | length) > 0
      then {state: "hidden"}
    elif $kept == null then {state: "none", new: $body}
    elif ($body | loose_lines(false) | length) > 0 then
      ($body | split("\n") | map(rtrimstr("\r"))) as $l
      | $l[($body | loose_lines(false) | .[0])] as $line
      | {state: "section", line: (if $line | loose_heading then $line else ($line | sub("^ +"; "")) + ", underlined" end)}
    else ([$body, $kept] | join("\n\n")) as $new
      | ($new | sections_from) as $found
      | if $found == null then {state: "code"}
        elif ($found | plain) != ($kept | plain) then {state: "code"}
        else {state: "ok", new: $new, kept: $kept} end
    end'

# Check a description Linear saved, on stdin, after EDIT_SECTIONS, against
# the sections that were sent, $kept: prints ok when its sections are as they
# were, word for word but for what plain leaves out; "lost <names>" when it
# has lost one, naming each; or "changed" when they are there but not as they
# were.
EDIT_KEPT='
  (.issueUpdate.issue.description | sections_from) as $saved
  | if ($saved // "" | plain) == ($kept | plain) then "ok"
    else (($kept | section_names) - ($saved | section_names)) as $lost
      | if ($lost | length) > 0 then "lost " + ($lost | said) else "changed" end
    end'

# Change a card's title, its description or both, and nothing else. The
# title is the argument after --title, made one line as linear new makes it.
# With --description, the new description is on stdin, and takes the place of
# the text above the card's sections, which are sent back below it as they
# were, or of the whole of the description of a card with none; without it,
# stdin is never read, so a change of title alone cannot blank the card. The
# card is read first, so that a card Linear does not have is said and nothing
# is sent. Only the fields asked for are sent, so the card's status, labels
# and everything else stay as they are. What Linear saved is read back: the
# title as it was asked for, a description, whose text above the sections is
# not compared word for word, since Linear keeps a description in its own
# markdown form (SECTION_FORMS), and the sections as they were. It prints
# what changed, with the title it had when that changed, and that the
# sections were kept, then the card's link:
#   Changed ABC-122's title (it was: Export orders as CSV)
#   https://linear.app/…
# It changes nothing, and says why, for a card that is not an ID, no change
# asked for, an empty title or description, a new description with a
# section's heading or that would hide the card's sections, a card whose
# sections a code block never closed may hide, and a card Linear does not
# have, besides what linear_saved_key and linear_ask stop for. When it fails
# it prints nothing on stdout.
#   ocnus linear edit <card> [--title <title>] [--description]
linear_edit() {
  local card=${1:-} title='' titled=0 described=0 body='' key vars data found input saved what was
  local placed='' state=none kept=null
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
      die "the new description is empty. Give the whole of it on stdin: it takes the place of the text above the card's sections, or of the whole of a description with none. Nothing was changed."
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
    else .issues.nodes[0] | {state: "ok", id: (.id | text), title: (.title | text), url: (.url | text),
      description: (.description // "" | text)} end' 2>/dev/null) ||
    found=
  case $(printf '%s' "$found" | jq -r '.state' 2>/dev/null) in
    ok) ;;
    none) die "Linear has no card $card that the saved key can see. Check the ID, then run this again. Nothing was changed." ;;
    *) die "Linear's answer was not one ocnus can read. Something between this machine and Linear may be answering for it. Nothing was changed." ;;
  esac
  # A new description goes above the card's sections, which are sent back as
  # they were: one that would put a section's heading above them, or hide
  # them in a code block, changes nothing.
  if [ "$described" = 1 ]; then
    placed=$(printf '%s' "$found" | jq -c --argjson body "$body" --arg sections "$KEPT_SECTIONS" --arg opens "$KEPT_OPEN_SECTIONS" \
      --arg name '' --arg open false \
      "$SECTION_FORMS$EDIT_SECTIONS"' {description, body: $body} | '"$EDIT_PLACE" 2>/dev/null) || placed=
    state=$(printf '%s' "$placed" | jq -r '.state' 2>/dev/null) || state=
    case $state in
      none | ok) body=$(printf '%s' "$placed" | jq -c '.new') ;;
      hidden) die "$card's description has a code block that is never closed, with a section's heading in it, so ocnus cannot tell whether the card's sections are there. Close the code block in Linear, then run this again. Nothing was changed." ;;
      section) die "the new description has a section's heading, $(printf '%s' "$placed" | jq -r '.line'). Give only the text above $card's sections, which stay as they are, below it. Nothing was changed." ;;
      code) die "the new description opens a code block it does not close, which would hide $card's sections below it. Close it with the line that opened it (\`\`\` or ~~~), then run this again. Nothing was changed." ;;
      *) die "could not put the new description above $card's sections. Nothing was changed." ;;
    esac
    [ "$state" = none ] || kept=$(printf '%s' "$placed" | jq -c '.kept')
  fi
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
  # The card's sections, as they were sent.
  if [ "$state" = ok ]; then
    saved=$(printf '%s' "$data" | jq -r --argjson kept "$kept" --arg sections "$KEPT_SECTIONS" --arg opens "$KEPT_OPEN_SECTIONS" \
      --arg name '' --arg open false \
      "$SECTION_FORMS$EDIT_SECTIONS$EDIT_KEPT" 2>/dev/null) || saved=
    case $saved in
      ok) ;;
      lost\ *) die "Linear changed $card's description, but its copy has lost the card's ${saved#lost }, though ocnus sent its sections as they were. Look at the card in Linear." ;;
      changed) die "Linear changed $card's description, but its copy does not have the card's sections as they were, though ocnus sent them so. Look at the card in Linear." ;;
      *) die "Linear changed $card's description, but its answer could not be read to check the card's sections. Look at the card in Linear." ;;
    esac
  fi
  was=$(printf '%s' "$found" | jq -r "$PLAIN_DEF"' .title | plain')
  if [ "$titled" = 1 ] && [ "$described" = 1 ]; then what="title and description (the title was: $was)"
  elif [ "$titled" = 1 ]; then what="title (it was: $was)"
  else what=description
  fi
  [ "$state" != ok ] || what="$what, and kept its sections as they were"
  say "Changed $card's $what"
  printf '%s' "$found" | jq -r "$PLAIN_DEF"' .url | plain'
}
