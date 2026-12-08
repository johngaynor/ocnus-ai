# Tests for how the step skills read and write the card: through ocnus, each
# its own section with the command, revised in place with --replace, and with
# the Linear tools only when ocnus cannot.
# No agent runs here: these only read the text. Sourced by test/run.sh.

# What the skills areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/skills.sh"

# The card skills write to Linear through ocnus: each shows the command
# for its own section, and define and breakdown the one for the type.
case_each_skill_writes_its_section_with_the_command() {
  local s section
  for s in sdlc-define sdlc-plan sdlc-breakdown; do
    case $s in
      sdlc-define) section=Specification ;;
      sdlc-plan) section=Plan ;;
      sdlc-breakdown) section=Breakdown ;;
    esac
    grep -qF "ocnus linear section <card ID> $section <<'EOF'" "$REPO/skills/$s/SKILL.md" ||
      fail "$s does not show the command that writes its $section"
  done
  grep -qF 'ocnus linear type <card ID> <type>' "$REPO/skills/sdlc-define/SKILL.md" ||
    fail "sdlc-define does not show the command that sets the card's type"
  # The slices are made, each with the card's type, by one command; each
  # slice's sections then go on it, by its own ID.
  grep -qF "ocnus linear slices <card ID> <<'EOF'" "$REPO/skills/sdlc-breakdown/SKILL.md" ||
    fail "sdlc-breakdown does not show the command that makes the slices"
  grep -qF 'ocnus linear section <sub-issue ID>' "$REPO/skills/sdlc-breakdown/SKILL.md" ||
    fail "sdlc-breakdown does not show the command that writes a sub-issue's sections"
}

# The command adds a section's heading and folding. A skill that shows a
# section written with its heading, in any form, would have it written twice.
# The Review is sdlc-review's to write: sdlc-pr shows one as it reads it on
# the card, heading and all.
case_no_skill_writes_a_section_itself() {
  local s sections
  for s in $CARD_SKILL_NAMES; do
    sections='Specification|Plan|Breakdown|Question|Findings|Notes'
    [ "$s" != sdlc-review ] || sections="$sections|Review"
    ! grep -qE "^((>>>|\\+\\+\\+) )?## ($sections)\$" "$REPO/skills/$s/SKILL.md" ||
      fail "$s still shows a section written with its heading: $(grep -nE "^((>>>|\\+\\+\\+) )?## ($sections)\$" "$REPO/skills/$s/SKILL.md")"
  done
}

# Each skill revises its section in place, never by writing a second one.
case_each_skill_revises_its_section_with_replace() {
  local s section
  for s in sdlc-define sdlc-plan sdlc-breakdown; do
    case $s in
      sdlc-define) section=Specification ;;
      sdlc-plan) section=Plan ;;
      sdlc-breakdown) section=Breakdown ;;
    esac
    grep -q -- '--replace' "$REPO/skills/$s/SKILL.md" || fail "$s never says how to revise its $section"
  done
  grep -q -- '--replace' <<<"$(grep -F '| Change the breakdown |' "$REPO/skills/sdlc-breakdown/SKILL.md")" ||
    fail "sdlc-breakdown's change of the breakdown does not use --replace"
  grep -qF 'ocnus linear section <card ID> Breakdown --replace' "$REPO/skills/sdlc-breakdown/SKILL.md" ||
    fail "sdlc-breakdown does not replace the parent's Breakdown to add the sub-issue IDs"
}

# With no key saved, or a key Linear rejects, each skill still reads the card,
# and the write-up's skills still write, through the agent's Linear tools, and
# say so. The row names the words `linear read` says then
# (test/linear-read.sh).
case_each_skill_falls_back_without_a_key() {
  local s row
  for s in $CARD_SKILL_NAMES; do
    row=$(grep -E '^\| `ocnus linear( read)?` says no Linear key is saved' "$REPO/skills/$s/SKILL.md")
    [ -n "$row" ] || { fail "$s does not say what to do when no Linear key is saved"; continue; }
    case $row in *'Linear rejected the key'*) ;; *) fail "$s does not say what to do when Linear rejects the key: $row" ;; esac
    case $row in *'Read the card'*'Linear tools'*) ;; *) fail "$s does not read the card with the Linear tools then: $row" ;; esac
    case $row in *'`flags`'*) ;; *) fail "$s does not say so in flags: $row" ;; esac
  done
  # The steps that write the card up write with the Linear tools then too.
  for s in sdlc-define sdlc-plan sdlc-breakdown; do
    grep -qF '`ocnus linear` says no Linear key is saved' "$REPO/skills/$s/SKILL.md" ||
      fail "$s does not write with the Linear tools when no Linear key is saved"
  done
  # So does the review step, its Review, and when Linear refuses the write
  # too, as it does a key without Write permission (test/linear-write.sh).
  row=$(grep -E '^\| `ocnus linear` says no Linear key is saved' "$REPO/skills/sdlc-review/SKILL.md")
  case $row in
    *'write the Review'*'Linear tools'* | *'Linear tools'*'write the Review'*) ;;
    *) fail "sdlc-review does not write the Review with the Linear tools when ocnus cannot: $row" ;;
  esac
  case $row in *'Linear answered with an error'*) ;; *) fail "sdlc-review does not fall back when Linear answers the write with an error: $row" ;; esac
  case $row in *'`>>> ## Review`'*'closing `>>>`'*) ;; *) fail "sdlc-review does not say what form to write the Review in then: $row" ;; esac
  # So does sdlc-breakdown, its slices.
  row=$(grep -E '^\| `ocnus linear` says no Linear key is saved' "$REPO/skills/sdlc-breakdown/SKILL.md")
  case $row in
    *'make the slices'*'Linear tools'* | *'Linear tools'*'make the slices'*) ;;
    *) fail "sdlc-breakdown does not make the slices with the Linear tools when ocnus cannot: $row" ;;
  esac
  case $row in *'Linear answered with an error'*) ;; *) fail "sdlc-breakdown does not fall back when Linear answers the write with an error: $row" ;; esac
}

# The Linear tools are for when ocnus cannot read or write the card, and
# for other reads, such as a related card. So in a skill only a row of its
# "If something goes wrong" table names them, and in a phase profile only the
# sentence that says what else they are for. A profile's lines are joined, so
# a sentence a line break splits is still found.
case_no_skill_names_the_linear_tools_but_for_the_fallback() {
  local s f found text
  for s in $CARD_SKILL_NAMES; do
    f=$REPO/skills/$s/SKILL.md
    grep -qx '## If something goes wrong' "$f" || { fail "$s has no If something goes wrong section"; continue; }
    found=$(awk '
      /^## / { table = ($0 == "## If something goes wrong") }
      tolower($0) ~ /linear tools/ && !(table && /^\|/) { print NR ": " $0 }' "$f")
    [ -z "$found" ] || fail "$s names the Linear tools outside its If something goes wrong table: $found"
  done
  for f in $(factory_profiles); do
    # The frontmatter lists the tools by name, as Claude Code needs them.
    text=$(awk 'NR == 1 && $0 == "---" { fm = 1; next } fm && $0 == "---" { fm = 0; next } !fm' "$f" | tr '\n' ' ')
    case $text in
      *'Use the Linear tools when ocnus cannot read'*', and for other reads, such as a related card.'*) ;;
      *) fail "${f##*/} does not say what the Linear tools are for" ;;
    esac
    text=$(printf '%s' "$text" | sed 's/Use the Linear tools when ocnus cannot read [^.]*, and for other reads, such as a related card\.//')
    case $(printf '%s' "$text" | tr '[:upper:]' '[:lower:]') in
      *'linear tools'* | *mcp__linear*) fail "${f##*/} names the Linear tools outside the sentence on what they are for" ;;
    esac
  done
}

# Every card skill and each of the factory's profiles read the card through
# ocnus, and none says to read it with the Linear tools, which are for
# when ocnus cannot. Lines are joined, so a sentence a line break splits
# is still found.
case_each_skill_reads_the_card_through_ocnus() {
  local s f text
  for s in $CARD_SKILL_NAMES; do
    f=$REPO/skills/$s/SKILL.md
    grep -qF 'Read the card with `ocnus linear read <card ID>`' "$f" ||
      fail "$s does not read the card with ocnus linear read"
  done
  for f in $(factory_profiles); do
    grep -qF 'ocnus linear read' "$f" || fail "${f##*/} does not read the card with ocnus linear read"
  done
  for f in $(factory_profiles) $(for s in $CARD_SKILL_NAMES; do printf '%s\n' "$REPO/skills/$s/SKILL.md"; done); do
    text=$(tr '\n' ' ' < "$f")
    case $text in
      *'Read the card with the Linear tools'[:.,]*) fail "${f#"$REPO"/} still says to read the card with the Linear tools" ;;
    esac
  done
}
