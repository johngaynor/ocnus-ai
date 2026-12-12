# Tests for the brief skill: three parts in five lines, read from the card in
# an ocnus session, recording nothing, never an answer, never stopping a run
# and opening every needs-human stop, a slice's place among its parent's
# slices, and the brief in a copy made by ocnus task brief.
# No agent runs here: these only read the text. Sourced by test/run.sh.

# What the skills areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/skills.sh"

# --- the brief --------------------------------------------------------------

# The brief skill is no step, so it is not named sdlc-… and is not in
# CARD_SKILL_NAMES. The human gets one by saying "brief" or /brief, in any
# Claude Code session: three parts, in no more than five lines.
case_brief_gives_three_parts_in_five_lines() {
  local brief=$REPO/skills/brief/SKILL.md want description
  [ -f "$brief" ] || { fail "there is no skills/brief/SKILL.md"; return; }
  [ "$(profile_field "$brief" name)" = brief ] || fail "skills/brief/SKILL.md is not named brief"
  description=$(profile_field "$brief" description)
  case $description in *'"brief"'*'`/brief`'*) ;; *) fail "the brief skill's description does not name \"brief\" and \`/brief\`: $description" ;; esac
  case $description in *'any Claude Code session'*) ;; *) fail "the brief skill's description does not say it is for any Claude Code session" ;; esac
  for want in 'no more than five lines' 'the original task' 'what has happened so far' \
      'what you are working on right now' '**Task:**' '**So far:**' '**Now:**'; do
    grep -qF -- "$want" "$brief" || fail "the brief skill does not say: $want"
  done
}

# In a session ocnus started for a card, the brief reads the card, its
# log and its branch's commits again, since they hold what a long session's
# memory may not. Anywhere else it starts from the session's first request.
case_brief_reads_the_card_in_an_ocnus_session() {
  local brief=$REPO/skills/brief/SKILL.md want
  [ -f "$brief" ] || { fail "there is no skills/brief/SKILL.md"; return; }
  for want in 'ocnus linear read <card>' 'ocnus task log <space> <card>' \
      'commits on the task'"'"'s branch' 'parent card' 'Linear project' \
      'In any other session' 'first request'; do
    grep -qF -- "$want" "$brief" || fail "the brief skill does not say: $want"
  done
}

# A brief is no hand-off. It records nothing, so task log and the Steps panel
# read after it as they did before, and a card waiting on the human still
# shows it. The skill says so, and shows no hand-off to run.
case_brief_records_nothing() {
  local brief=$REPO/skills/brief/SKILL.md
  [ -f "$brief" ] || { fail "there is no skills/brief/SKILL.md"; return; }
  grep -qF 'A brief records nothing' "$brief" || fail "the brief skill does not say a brief records nothing"
  grep -qF 'Never run `ocnus task handoff`' "$brief" ||
    fail "the brief skill does not say never to run ocnus task handoff for it"
  ! grep -qF -e 'ocnus task handoff <' -e "<<'EOF'" -e 'status: answered' "$brief" ||
    fail "the brief skill shows a hand-off to record"
}

# "brief" said while the agent waits on a needs-human question is no answer,
# in either phase: the agent gives the brief, records nothing, and asks the
# same question again.
case_brief_is_never_an_answer() {
  local brief=$REPO/skills/brief/SKILL.md prompt want
  for prompt in "$REPO/prompts/task-new.md" "$REPO/prompts/task-build.md" "$REPO/prompts/task-research.md" \
      "$REPO/prompts/task-quick.md"; do
    for want in 'If I say "brief" or `/brief` while you wait, it is not my answer' \
        'give the brief' 'record nothing' 'ask the same question again'; do
      grep -qF -- "$want" "$prompt" || fail "${prompt#"$REPO"/} does not say: $want"
    done
  done
  [ -f "$brief" ] || { fail "there is no skills/brief/SKILL.md"; return; }
  grep -qF '"brief" is never an answer' "$brief" || fail "the brief skill does not say \"brief\" is never an answer"
  grep -qF 'ask the same question again' "$brief" || fail "the brief skill does not say to ask the same question again"
}

# A brief said in the middle of a step does not end it.
case_brief_never_stops_a_run() {
  local brief=$REPO/skills/brief/SKILL.md
  [ -f "$brief" ] || { fail "there is no skills/brief/SKILL.md"; return; }
  grep -qF 'A brief never stops a run' "$brief" || fail "the brief skill does not say a brief never stops a run"
  grep -qF 'carry on with the step' "$brief" || fail "the brief skill does not say to carry on with the step"
}

# Every needs-human stop opens with a brief, above the block, with the
# question as what is happening now. It is said once, in the handoff block
# section all eight step skills share, which points to the brief skill for its
# shape, and the brief skill says the same from its side.
case_a_needs_human_stop_opens_with_a_brief() {
  local brief=$REPO/skills/brief/SKILL.md want
  for want in 'open your message with a brief' 'the `brief` skill' 'The brief goes above the block' \
      'the question as what is happening now'; do
    case $(handoff_section sdlc-define) in
      *"$want"*) ;;
      *) fail "the handoff block section does not say: $want" ;;
    esac
  done
  [ -f "$brief" ] || { fail "there is no skills/brief/SKILL.md"; return; }
  grep -qF 'Every `needs-human` stop' "$brief" || fail "the brief skill does not say every needs-human stop opens with one"
}

# For a slice, the brief reads the card it was sliced from and gives the
# card's place among that card's slices, counted in the order breakdown made
# them, which is the order `ocnus linear read <parent>` lists them in. It
# names what has shipped under the parent, and for a card with slices of its
# own, which of those have, saying so when none has. A Done slice is named by
# its ID and number, not its title, so that many of them still fit.
case_brief_places_a_slice_among_its_parents_slices() {
  local brief=$REPO/skills/brief/SKILL.md section want sentence
  [ -f "$brief" ] || { fail "there is no skills/brief/SKILL.md"; return; }
  section=$(awk '/^### In a session ocnus started for a card$/ { on = 1; next } on && /^##/ { exit } on' "$brief")
  [ -n "$section" ] || { fail "the brief skill has no section \"In a session ocnus started for a card\""; return; }
  for want in 'ocnus linear read <parent>' 'in the order breakdown made them' \
      '`slice N of M of <parent ID> <parent title>`' 'by ID and slice number'; do
    case $section in *"$want"*) ;; *) fail "the brief skill's section for a card does not say: $want" ;; esac
  done
  # What the sentence for each kind of card tells the agent to do, from its
  # opening words to the end of the sentence.
  for want in "For a slice,|the parent's other slices that are Done" 'For a slice,|none has shipped yet' \
      'For a card with slices of its own,|those of them that are Done' 'For a card with slices of its own,|none has shipped yet'; do
    case $section in
      *"${want%%|*}"*)
        sentence=${section#*"${want%%|*}"}
        sentence="${want%%|*}${sentence%%. *}"
        case $sentence in *"${want#*|}"*) ;; *) fail "the brief skill's sentence \"$sentence\" does not say: ${want#*|}" ;; esac ;;
      *) fail "the brief skill's section for a card has no sentence starting: ${want%%|*}" ;;
    esac
  done
}

# Every example brief in the skill, a slice's among them, has its three parts
# in no more than five lines.
case_brief_examples_fit_in_five_lines() {
  local brief=$REPO/skills/brief/SKILL.md examples
  [ -f "$brief" ] || { fail "there is no skills/brief/SKILL.md"; return; }
  # Each fenced block, as one line: how many lines it has, a tab, its text.
  examples=$(awk '
    /^```/ { if (on) { gsub(/\t/, " ", text); print n "\t" text; on = 0 } else { on = 1; n = 0; text = "" }; next }
    on { n++; text = text " " $0 }' "$brief")
  [ -n "$examples" ] || { fail "the brief skill has no example brief"; return; }
  grep -qE 'slice [0-9]+ of [0-9]+ of ' <<<"$examples" ||
    fail "no example brief is a slice's, with its place among its parent's slices"
  while IFS="$(printf '\t')" read -r n text; do
    [ "$n" -le 5 ] || fail "an example brief has $n lines, more than five: $text"
    case $text in
      *'**Task:**'*'**So far:**'*'**Now:**'*) ;;
      *) fail "an example brief lacks one of its three parts: $text" ;;
    esac
  done <<EOF
$examples
EOF
}

# The section of the brief skill for a copy `ocnus task brief` made of an
# agent's session, without its heading: nothing when it has none.
copy_section() {
  awk '$0 == "## In a copy made by `ocnus task brief`" { on = 1; next } on && /^## / { exit } on' \
    "$REPO/skills/brief/SKILL.md"
}

# `ocnus task brief` has claude give a brief in a copy of an agent's
# session, with no tools, starting from /brief and `ocnus task brief`, with
# the card, its parent, its log and its commits after them. The skill says
# that such a copy gives the brief alone, while the agent goes on: it uses
# no tool, carries on with no step and asks no question again, and it reads
# nothing, taking each part from what ocnus gave it. Now is where the
# conversation ends: a tool call with no result is still running or waits on
# a permission prompt, and the log's now: line is what ocnus sees.
case_brief_in_a_copy_gives_the_brief_alone() {
  local section want
  section=$(copy_section)
  [ -n "$section" ] || { fail "the brief skill has no section for a copy made by \`ocnus task brief\`"; return; }
  for want in 'When the arguments start with `ocnus task brief`' 'You are that copy' \
      'the agent goes on in its tab without you' 'nothing you write reaches it' \
      'Give the brief and nothing else' 'Use no tool' "don't carry on with the step" \
      "don't ask the agent's question again" 'Read nothing yourself' \
      'The card, its parent card, the card'"'"'s `ocnus task log` and the commits on the task'"'"'s branch are in the arguments' \
      'in place of the reads it asks for' 'what the agent was doing or asking when the copy was made' \
      'A tool call with no result after it is still running there, or waiting on a permission prompt' \
      'When the log'"'"'s last line is a `now:` line, it is what ocnus sees of the agent'; do
    case $section in *"$want"*) ;; *) fail "the brief skill's section for a copy does not say: $want" ;; esac
  done
}

# A merged card, whose task is finished, still gets a brief from a copy of
# its build session. Its last hand-off row is the merge, whatever message and
# linear rows come after it, as a move kept at the merge puts one there, and
# the skill has the copy say on Now that the card has merged.
case_brief_in_a_copy_says_a_merged_card_has_merged() {
  local section
  section=$(copy_section)
  [ -n "$section" ] || { fail "the brief skill has no section for a copy made by \`ocnus task brief\`"; return; }
  case $section in
    *'When the log'"'"'s last hand-off row is `done, then merged`, the card'"'"'s pull requests have merged'*'whatever `message` and `linear` rows, which are no hand-offs, come after it'*'**Now:** says that the card has merged'*) ;;
    *) fail "the brief skill's section for a copy does not say what Now says of a merged card: $section" ;;
  esac
}
