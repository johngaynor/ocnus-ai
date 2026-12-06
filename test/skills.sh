# Tests for what the skills and the prompts must say the same way.
# No agent runs here: these only read the text. Sourced by test/run.sh.

# The skills for the steps of a card's lifecycle, each named sdlc-<step>: the
# three that write it up, then the one that checks its Plan against what has
# merged since, the one that builds it, the one that reviews the build and the
# one that opens its pull request and waits for the merge; the one step of a
# research card, which answers its question in the write-up phase's place;
# and the one step of a quick card, which writes it up in that place too.
CARD_SKILL_NAMES='sdlc-define sdlc-plan sdlc-breakdown sdlc-refresh sdlc-build sdlc-review sdlc-pr sdlc-research sdlc-quick'

# Print a skill's "The handoff block" section: its heading and everything up
# to the next second-level heading.
handoff_section() {
  awk '/^## The handoff block$/ { on = 1; print; next } on && /^## / { exit } on' \
    "$REPO/skills/$1/SKILL.md"
}

case_skills_share_one_handoff_block() {
  local first s
  first=$(handoff_section sdlc-define)
  [ -n "$first" ] || fail "sdlc-define has no 'The handoff block' section"
  for s in $CARD_SKILL_NAMES; do
    [ "$(handoff_section "$s")" = "$first" ] ||
      fail "the handoff block section in $s differs from the one in sdlc-define"
  done
}

case_handoff_block_names_every_status() {
  local section status
  section=$(handoff_section sdlc-define)
  for status in done needs-human answered failed; do
    case $section in
      *"\`$status\`"*) ;;
      *) fail "the handoff block section does not name the $status status" ;;
    esac
  done
}

case_each_skill_hands_off_as_itself() {
  local s
  for s in $CARD_SKILL_NAMES; do
    grep -A1 -F "ocnus task handoff <space> <card ID> <<'EOF'" "$REPO/skills/$s/SKILL.md" |
      grep -qx "step: ${s#sdlc-}" ||
      fail "$s does not show the command for handing off with step: ${s#sdlc-}"
  done
}

# task start takes the card, and names the branch from it. The command that
# starts the work after approval is the card's, not a branch put together.
case_task_new_prompt_gives_task_start_the_card() {
  local prompt=$REPO/prompts/task-new.md
  grep -qF 'ocnus task start {space} {card}' "$prompt" ||
    fail "the task-new prompt does not give: ocnus task start {space} {card}"
  ! grep -q '<type>/' "$prompt" ||
    fail "the task-new prompt still has the agent put a branch together"
}

case_task_new_prompt_follows_the_block() {
  local prompt=$REPO/prompts/task-new.md want
  for want in '`done`' '`needs-human`' '`failed`' 'next: start' '{card}' '{space}'; do
    grep -qF -- "$want" "$prompt" || fail "the task-new prompt does not mention $want"
  done
}

# The step after breakdown is `ocnus task start`, and it has one name:
# start, the word its own row in the log uses. Breakdown hands on to it.
case_breakdown_hands_on_to_start() {
  local skill=$REPO/skills/sdlc-breakdown/SKILL.md
  grep -A3 -F "ocnus task handoff <space> <card ID> <<'EOF'" "$skill" | grep -qx 'next: start' ||
    fail "sdlc-breakdown does not show its done hand-off with next: start"
}

# Approving the card starts its build phase: breakdown asks the human to
# approve or to change a section, with no choice to start later, and the agent
# runs task start as soon as the card is approved, by the human or by the
# setting. A card that a card not done yet blocks is held by task start, and
# the skill says what to tell the human then: that ocnus's watch starts it
# once those cards are done, and what to run when the chain is off.
case_approval_starts_the_build() {
  local skill=$REPO/skills/sdlc-breakdown/SKILL.md prompt=$REPO/prompts/task-new.md section want
  grep -qxF 'question: Approve <card ID> as specified, planned and broken down, and start its build phase?' "$skill" ||
    fail "the approval's question does not ask to approve the card and start its build phase"
  grep -qxF 'options: approve | change breakdown | change plan | change specification' "$skill" ||
    fail "sdlc-breakdown does not offer approve, change breakdown, change plan and change specification alone"
  [ "$(grep -c '^options: approve' "$skill")" = 1 ] ||
    fail "sdlc-breakdown has another approval options line: $(grep '^options: approve' "$skill")"
  for want in 'Go by what they mean, not by the exact words' 'An approval always starts the build phase' \
      'tell them that approving starts it, and ask again' 'stays unapproved, in Backlog' \
      '`task start` holds it by itself until every card that blocks it, or the card it was sliced from, is done'; do
    grep -qF -- "$want" "$skill" || fail "sdlc-breakdown does not say: $want"
  done
  section=$(sed -n '/^### Start the build phase/,/^## /p' "$skill")
  [ -n "$section" ] || { fail "sdlc-breakdown has no Start the build phase section"; return; }
  for want in 'the first sub-issue in order that is not already started, done or canceled' \
      'Whoever approved the card, the human or the setting, run that command yourself, once, after the hand-off above is recorded' \
      'every `agent` and `note` line' "If it stops, don't run it again." \
      'It held the card: it says `<ID> is held`' 'waits for those cards in Todo, with nothing made for it' \
      "ocnus's watch starts it once they are done: its build tab opens then, with no one running anything" \
      'When its last line says the chain is off, that the watch will not start it: to run `ocnus task start <space> <ID>` once they are done, from any terminal, or to turn the chain on with `ocnus chain on`' \
      'Before it made the task, for any other reason' \
      'it says `made the task at <folder>`' 'run `ocnus task build <space> <ID>` there'; do
    case $section in *"$want"*) ;; *) fail "sdlc-breakdown's Start the build phase does not say: $want" ;; esac
  done
  ! grep -qF 'which the human runs' "$skill" || fail "sdlc-breakdown still says the human always runs task start"
  for want in 'approving it starts its build phase' \
      'Run it yourself as soon as the card is approved, by me or by the setting.' \
      "it holds the card and makes nothing: tell me which cards it named, and that ocnus's watch starts the card once they are done"; do
    grep -qF -- "$want" "$prompt" || fail "the task-new prompt does not say: $want"
  done
}

# Nothing offers to start a card later any more: no skill, prompt, the help
# in cli/ocnus or a doc, a README or a file docs_files lists beside them. A
# card is held by task start, not by the human. The case's copy of the repo
# has no docs, so they are read where the tests are. Approve and start, the
# quick step's first answer, starts the card at once: it offered a later
# start only beside approve, start later, which the first pattern finds.
case_nothing_offers_to_start_later() {
  local f found
  for f in "$REPO"/skills/*/SKILL.md "$REPO"/prompts/*.md "$REPO/cli/ocnus" $(docs_files); do
    case $f in /*) ;; *) f=$ROOT/$f ;; esac
    [ -f "$f" ] || { fail "there is no $f"; continue; }
    found=$(grep -n -i -E 'start(ing)? (it |the build phase |the card )?later|(hold|held) (it |the build phase )?(back )?for later' "$f") || true
    [ -z "$found" ] || fail "$f still offers to start a card later: $found"
  done
}

# Recording the approval moves the card, and its slices, to the team's
# not-started status. The hand-off is recorded either way, so when the command
# notes that a card was not moved, sdlc-breakdown tells the human which, and
# why, in its message, rather than recording the hand-off again.
case_breakdown_tells_the_human_when_the_approval_did_not_move_a_card() {
  local skill=$REPO/skills/sdlc-breakdown/SKILL.md section
  section=$(awk '/^## / { if (on) exit } /^## Hand off$/ { on = 1 } on' "$skill")
  [ -n "$section" ] || { fail "sdlc-breakdown has no Hand off section"; return; }
  case $section in
    *'moves the card'*'first not-started status'*'sub-issues'*) ;;
    *) fail "sdlc-breakdown's Hand off does not say that recording the approval moves the card and its sub-issues to the team's first not-started status" ;;
  esac
  case $section in
    *'not moved'*'tell the human'*'which card'*'why'*) ;;
    *) fail "sdlc-breakdown's Hand off does not say to tell the human which card was not moved, and why" ;;
  esac
  case $section in
    *"don't record it again"*) ;;
    *) fail "sdlc-breakdown's Hand off does not say the hand-off is recorded even when a card was not moved" ;;
  esac
}

# Without a key Linear accepts, task start cannot read the card's type and
# title, so the command sdlc-breakdown runs or gives the human carries them,
# quoted so that it runs as pasted whatever the title holds. The approval's
# note is what says the key is missing or was rejected.
case_breakdown_gives_the_type_and_title_without_a_key() {
  local skill=$REPO/skills/sdlc-breakdown/SKILL.md prompt=$REPO/prompts/task-new.md section want
  section=$(sed -n '/^### Start the build phase/,/^## /p' "$skill")
  [ -n "$section" ] || { fail "sdlc-breakdown has no Start the build phase section"; return; }
  for want in "ocnus task start <space> <ID> --type <type> --title '<title>'" \
      'no Linear key is saved' 'Linear rejected the key' 'first sub-issue' "'\\''" \
      'whether you run it or give it' 'the plain `ocnus task start <space> <ID>`'; do
    case $section in
      *"$want"*) ;;
      *) fail "sdlc-breakdown's Start the build phase does not say: $want" ;;
    esac
  done
  for want in '--type' '--title'; do
    grep -qF -- "$want" "$prompt" || fail "the task-new prompt does not name $want"
  done
}

# Once task start has opened the build tab, it puts the write-up session
# away when that session's turn ends, so the agent says everything in the
# turn that ran it. When task start holds the card, it puts the session
# away too, since the watch opens the build tab once it starts the card. When
# it stops for any other reason, the session stays open.
case_breakdown_says_when_the_write_up_session_is_put_away() {
  local skill=$REPO/skills/sdlc-breakdown/SKILL.md section want
  section=$(sed -n '/^### Start the build phase/,/^## /p' "$skill")
  [ -n "$section" ] || { fail "sdlc-breakdown has no Start the build phase section"; return; }
  for want in 'it puts this write-up session away' "once this session's turn has ended" '`/exit`' \
      "archives the session in the Claude app's list" 'once a sub-issue is started' \
      "It puts this session away in the same way when it holds the card: the card waits in Linear, and ocnus's watch opens its build tab once it starts it." \
      'Its `write-up` line says this session is put away once this turn ends.' \
      'say everything in this turn and ask nothing after it' \
      'Its `write-up` line says this session is put away once this turn ends, so say all of it in this turn and ask nothing after it' \
      'Unless it held the card, this session stays open, since `task start` puts it away only once it has opened the build tab or held the card.'; do
    case $section in
      *"$want"*) ;;
      *) fail "sdlc-breakdown's Start the build phase does not say: $want" ;;
    esac
  done
}

# A section of sdlc-breakdown: from the heading given, a whole line, to the
# next second-level heading.
breakdown_section() {
  HEAD=$1 awk '$0 == ENVIRON["HEAD"] { on = 1; print; next } on && /^## / { exit } on' \
    "$REPO/skills/sdlc-breakdown/SKILL.md"
}

# Whether a section of sdlc-breakdown, given as $2, says each of the rest.
# $1 names it in the failure.
section_says() {
  local name=$1 section=$2 want
  shift 2
  [ -n "$section" ] || { fail "sdlc-breakdown has no $name section"; return; }
  for want in "$@"; do
    case $section in *"$want"*) ;; *) fail "sdlc-breakdown's $name does not say: $want" ;; esac
  done
}

# Breakdown reads the breakdown approval with `ocnus approval --json`
# when it gets to the approval. With it on, which is what nothing set gives,
# or when the setting cannot be read, it asks the human the approval's
# question and waits, as it always has.
case_breakdown_asks_while_the_approval_is_on() {
  local section
  section=$(breakdown_section '### Ask the human to approve')
  section_says 'Ask the human to approve' "$section" \
    'First read the breakdown approval, with `ocnus approval --json`.' \
    '`{"file":"…/settings.json","approval":{"breakdown":true}}`' \
    '**`"breakdown": true`**: ask the human, as below.' \
    'With nothing set, no setting in the file or no file, it is `true`.' \
    '**The command fails, or prints anything else**' \
    'ask the human, as below, and say in the summary that the breakdown approval could not be read, and why' \
    'question: Approve <card ID> as specified, planned and broken down, and start its build phase?' \
    'Wait for their answer.'
}

# With it off and no doubt to raise, breakdown goes by the setting as it is
# when it gets to the approval: it doesn't ask, makes the sub-issues of a
# sliced card, hands off done with next: start, saying the setting approved
# it, and runs task start as for the human's approval. The prompt says
# so, and fills nothing in for the setting, which is read at the approval.
case_breakdown_approves_by_the_setting_when_it_is_off() {
  local prompt=$REPO/prompts/task-new.md placeholders want
  section_says 'Ask the human to approve' "$(breakdown_section '### Ask the human to approve')" \
    'Read it when you get to the approval, not before' \
    "**\`\"breakdown\": false\`, and you have no doubt to raise**: don't ask. The setting approves the card, which starts it as the human's approval does." \
    'When the card is sliced, go on to part 2 and part 3, then hand off.' \
    'there is no answer to record'
  section_says 'Part 2' "$(breakdown_section '## Part 2: Create the sub-issues')" \
    'only when the card has been approved in this session, by the human or by the setting'
  section_says 'Hand off' "$(breakdown_section '## Hand off')" \
    'when the card is approved, by the human or by the setting' \
    'Approved by the setting, with the breakdown approval off, to start now.' \
    'next: start'
  section_says 'Start the build phase' "$(breakdown_section '### Start the build phase')" \
    'Whoever approved the card, the human or the setting, run that command yourself'
  for want in 'ocnus approval --breakdown off' 'approves a card it has no doubt about by itself' \
      'Run it yourself as soon as the card is approved, by me or by the setting.'; do
    grep -qF -- "$want" "$prompt" || fail "the task-new prompt does not say: $want"
  done
  placeholders=$(grep -o '{[^}]*}' "$prompt" | LC_ALL=C sort -u | tr '\n' ' ')
  [ "$placeholders" = '{card} {space} ' ] ||
    fail "the task-new prompt fills in more than the card and the space: $placeholders"
}

# When the setting approved the card, breakdown's done block says so in an
# `approved: setting` line, which `task log` shows under the row. The command
# refuses it while the approval is on, and then the skill asks the human.
case_breakdown_hands_off_the_settings_approval() {
  local section
  section=$(breakdown_section '## Hand off')
  section_says 'Hand off' "$section" \
    'approved: setting' \
    'When the setting approved the card, start the summary with' \
    'and end the block with the line `approved: setting`, so that `ocnus task log` shows that the setting approved the card, not the human' \
    "The human's approval never has that line" \
    "refuses the line while the breakdown approval is on, or while the settings file can't be read, and records nothing" \
    'Then ask the human, as in Ask the human to approve above'
  # The block for the human's approval has no such line.
  case $(printf '%s\n' "$section" | awk '/^```$/ { n++ } n == 1') in
    *approved:*) fail "sdlc-breakdown's hand-off block for the human's approval has an approved line" ;;
  esac
}

# With it off, breakdown still asks, and waits, when it has a doubt to raise:
# each doubt the skill says to raise when it asks. The questions define and
# plan ask are theirs, and the setting is not theirs to read: plan never
# names it, and define names it only to say that it does not count where it
# hands a card that looks quick on to the quick step, and never the command
# that reads it.
case_breakdown_still_asks_a_doubt_with_the_approval_off() {
  local skill=$REPO/skills/sdlc-breakdown/SKILL.md define=$REPO/skills/sdlc-define/SKILL.md want
  section_says 'Ask the human to approve' "$(breakdown_section '### Ask the human to approve')" \
    '**`"breakdown": false`, and you have a doubt to raise**: ask the human, as below, and put the doubt in the summary.' \
    'a sub-issue that looks too big to stay one piece' 'more than six slices' \
    "a card that can't be cut and is large" \
    'A question define or plan asked earlier in the write-up waited for the human'
  for want in 'If it looks too big, say so when you ask the human to approve.' \
      'Propose what you have and say so when you ask the human to approve.' \
      'if it is large, say so when you ask the human to approve.'; do
    grep -qF -- "$want" "$skill" || fail "sdlc-breakdown no longer says: $want"
  done
  ! grep -qiE 'ocnus approval|breakdown approval' "$REPO/skills/sdlc-plan/SKILL.md" ||
    fail "sdlc-plan mentions the breakdown approval, which is breakdown's alone"
  ! grep -qiF 'ocnus approval' "$define" ||
    fail "sdlc-define names the command that reads the breakdown approval, which is breakdown's alone to read"
  ! grep -i 'breakdown approval' "$define" | grep -qvF 'whatever the breakdown approval says' ||
    fail "sdlc-define mentions the breakdown approval elsewhere than where it hands a card on to the quick step: $(grep -n -i 'breakdown approval' "$define")"
}

# Breakdown's search for the cards already approved and not started goes by
# what `task ls --json` says with "waits": true. In a team with no map those
# are still the cards in a not-started status. In a team that maps a move,
# the status does not tell, so the skill takes every card that has it, in
# whatever status its team's map has put it, and no card that lacks it: an
# approved card its map left in Backlog is found, and a card its map put in
# a not-started status before its approval is not. The moves follow the map
# too: the ask moves the card when its team maps written-up, and the
# approval moves each card by its own team's map.
case_breakdown_finds_the_approved_cards_by_what_task_ls_says_waits() {
  local skill=$REPO/skills/sdlc-breakdown/SKILL.md section
  section_says 'Find the cards it depends on' "$(breakdown_section '### Find the cards it depends on')" \
    'They are the cards `ocnus task ls <space> --json` gives `"waits": true`' \
    'In a team with no map, those are the cards in a not-started status' \
    'In a team that maps a move with `ocnus linear moves`, a card'"'"'s status does not tell' \
    'says that ocnus recorded the card'"'"'s approval and not its start' \
    'take every card that has it, in whatever status it is listed, and no card that lacks it' \
    'A card in Backlog is not approved yet, unless it has `"waits": true`'
  section_says 'Ask the human to approve' "$(breakdown_section '### Ask the human to approve')" \
    'When the card'"'"'s team maps the written-up move with `ocnus linear moves`, recording this ask moves the card' \
    'The ask is recorded either way'
  section=$(awk '/^## / { if (on) exit } /^## Hand off$/ { on = 1 } on' "$skill")
  case $section in
    *'A card whose team maps the approved move with `ocnus linear moves` goes to the status its team'"'"'s map names instead'*'each card goes by its own team'"'"'s map'*) ;;
    *) fail "sdlc-breakdown's Hand off does not say that the approval's move follows each card's own team's map" ;;
  esac
}

# Breakdown finds every other card that the card, or one of its slices,
# depends on, a slice of another card too, from the card and from the open
# cards of the space's teams, and names them in the Breakdown under the slice
# they block. Once the card is approved, one piece or sliced, and before it
# hands off, so before task start reads them, it records each with
# `ocnus linear block`; nothing is recorded before the approval. The reverse
# too: a card already approved and in Todo that needs this card first gets
# this card, or its first slice that it needs, recorded as its blocker, and
# the summary the human approves from names it. A blocker that cannot be
# recorded has a row in If something goes wrong, with the Linear tools as the
# fallback, as for the other writes.
case_breakdown_records_blockers_across_parents() {
  local skill=$REPO/skills/sdlc-breakdown/SKILL.md before order row
  section_says 'Find the cards it depends on' "$(breakdown_section '### Find the cards it depends on')" \
    'ocnus task ls <space> --json' 'Its description, Specification and Plan' \
    'A dependency can be a slice of another card' 'name that slice, by its own ID, not the card it was sliced from' \
    'cards already approved and not started that need this card first' '`"type": "unstarted"`' \
    'the first of its slices whose work the other card needs' \
    'A card in Backlog is not approved yet' 'You record them once the card is approved, in part 3.'
  section_says 'Write it to the card' "$(breakdown_section '### Write it to the card')" \
    'Blocked by: <ID and title of each other card it depends on>' \
    '   - Blocked by: <ID and title of each other card this slice depends on>' \
    'A dependency of the whole card goes on its first slice.'
  section_says 'Ask the human to approve' "$(breakdown_section '### Ask the human to approve')" \
    'The other cards it depends on, by ID and title, for the card or for each slice' \
    'and the cards in Todo that need it first, which it will be recorded as blocking' \
    'When the card is sliced, go on to part 2 and part 3, then hand off. When it is one piece, go on to part 3, then hand off.' \
    "a card you can't tell whether to record as a blocker"
  section_says 'Part 3' "$(breakdown_section '## Part 3: Record the blockers')" \
    'Do this once the card is approved in this session, by the human or by the setting, whether it is one piece or sliced' \
    'ocnus linear block <card ID> <blocker ID>...' \
    'ocnus linear block <other card ID> <card ID or slice ID>' \
    'A dependency of the whole card goes on its first slice.' \
    'A blocker that is a slice of another card is given by that slice' \
    'Record nothing before the approval'
  # Nothing is recorded before the approval: the command is shown nowhere
  # above the parts that run once the card is approved.
  before=$(awk '$0 == "## Part 2: Create the sub-issues" { exit } { print }' "$skill")
  case $before in *'ocnus linear block'*) fail "sdlc-breakdown shows ocnus linear block before the card is approved" ;; esac
  # The blockers are recorded after the slices are made, which gives the
  # slices' IDs, and before the hand-off, which task start follows.
  order=$(grep -x -e '## Part 2: Create the sub-issues' -e '## Part 3: Record the blockers' -e '## Hand off' "$skill" | tr '\n' '|')
  [ "$order" = '## Part 2: Create the sub-issues|## Part 3: Record the blockers|## Hand off|' ] ||
    fail "sdlc-breakdown does not record the blockers between making the slices and handing off: $order"
  section_says 'Hand off' "$(breakdown_section '## Hand off')" 'each blocker you recorded'
  row=$(grep -E '^\| `ocnus linear block` ' "$skill")
  case $row in
    *'Linear tools'*'`flags`'*) ;;
    *) fail "sdlc-breakdown has no row for a blocker it cannot record, with the Linear tools as the fallback: $row" ;;
  esac
  row=$(grep -E '^\| `ocnus linear` says no Linear key is saved' "$skill")
  case $row in *'record the blockers'*) ;; *) fail "sdlc-breakdown does not record the blockers with the Linear tools when ocnus cannot: $row" ;; esac
}

# The build's agent starts from prompts/task-build.md, which drives the
# refresh step, build, review and the pull request as task-new.md drives the
# write-up, and ends the run when the pull request has merged.
case_task_build_prompt_drives_build_and_review() {
  local prompt=$REPO/prompts/task-build.md want
  for want in 'Start with the sdlc-refresh skill' '`review` is the sdlc-review skill' \
      '`build` is the sdlc-build skill' '`pr` is the sdlc-pr skill' 'next: merged' \
      '`done`' '`needs-human`' '`failed`' \
      '{card}' '{space}' 'ocnus task handoff {space} {card}' 'record my answer'; do
    grep -qF -- "$want" "$prompt" || fail "the task-build prompt does not mention $want"
  done
}

# When the human asks for a change at approval, breakdown sends the agent to
# sdlc-define or sdlc-plan. That skill's `done` block names its own next step,
# which is wrong there: the agent has to come back to breakdown.
case_a_routed_change_returns_to_breakdown() {
  case $(handoff_section sdlc-define) in
    *"go back to that step"*) ;;
    *) fail "the handoff block section does not send a revising skill back to the step that called it" ;;
  esac
  grep -qF 'does not apply here' "$REPO/skills/sdlc-breakdown/SKILL.md" ||
    fail "sdlc-breakdown does not say the routed skill's next does not apply"
  grep -qF 'go back to sdlc-breakdown' "$REPO/prompts/task-new.md" ||
    fail "the task-new prompt does not send a routed change back to sdlc-breakdown"
}

# On the first real card the agent ran define and plan with no block between
# them: the skills asked for one "every time you stop", and under task new it
# does not stop between skills. The block marks the step ending, stop or not.
case_a_done_block_is_written_before_the_next_step() {
  case $(handoff_section sdlc-define) in
    *"even when you go straight on to another step"*) ;;
    *) fail "the handoff block section does not ask for a block when the agent carries straight on" ;;
  esac
  grep -qF 'before you start the next skill' "$REPO/prompts/task-new.md" ||
    fail "the task-new prompt does not ask for each block before the next skill starts"
}

# Two real runs showed that an agent chaining skills writes no block between
# them, whatever the wording. So the hand-off is a command it runs.
case_handoffs_are_recorded_with_the_command() {
  local s
  case $(handoff_section sdlc-define) in
    *"ocnus task handoff <space> <card ID> <<'EOF'"*) ;;
    *) fail "the handoff block section does not show the command to run" ;;
  esac
  # The quotes in <<'EOF' are what stop the shell running backticks and $()
  # in a value. Every place a skill shows the command has to keep them.
  for s in $CARD_SKILL_NAMES; do
    ! grep -F 'ocnus task handoff <' "$REPO/skills/$s/SKILL.md" | grep -qv "<<'EOF'\$" ||
      fail "$s shows the command without the quoted <<'EOF'"
  done
  grep -qF 'ocnus task handoff {space} {card}' "$REPO/prompts/task-new.md" ||
    fail "the task-new prompt does not name the command, with the space and card filled in"
}

# Waiting on the human can only be told from work if the agent says when the
# answer came.
case_the_answer_is_recorded_first() {
  case $(handoff_section sdlc-define) in
    *'record it before anything else'*'status: answered'*) ;;
    *) fail "the handoff block section does not say to record the answer first" ;;
  esac
  grep -qF 'record my answer' "$REPO/prompts/task-new.md" ||
    fail "the task-new prompt does not say to record the answer"
}

# The build commits on the task's branch and stops there. Review, pushing and
# the pull request come after it, so the human sees the work before anyone
# else does.
case_build_pushes_nothing() {
  local skill=$REPO/skills/sdlc-build/SKILL.md
  grep -qF 'Push nothing and open no pull request' "$skill" ||
    fail "sdlc-build does not say to push nothing and open no pull request"
}

# A build is done only when the tests pass, and review comes after it.
case_build_is_done_only_when_the_tests_pass() {
  local skill=$REPO/skills/sdlc-build/SKILL.md
  grep -A3 -F "ocnus task handoff <space> <card ID> <<'EOF'" "$skill" | grep -qx 'next: review' ||
    fail "sdlc-build does not show its done hand-off with next: review"
  grep -qF 'only when the tests pass' "$skill" ||
    fail "sdlc-build does not say it is done only when the tests pass"
}

# A new task's worktree may have nothing installed, so the build installs what
# the tests need, the way the repo's own docs say, before it first runs them,
# which is in section 2, for the Plan's first test. It installs only, and
# starts nothing that would outlive the build.
case_build_installs_what_the_tests_need_first() {
  local skill=$REPO/skills/sdlc-build/SKILL.md install first_run
  install=$(grep -niF "install what the tests need the way the repo's docs say" "$skill" | head -n1 | cut -d: -f1)
  first_run=$(grep -n '^## 2\. ' "$skill" | head -n1 | cut -d: -f1)
  grep -qF 'Install only: start no app, dev server or database' "$skill" ||
    fail "sdlc-build does not say to install only, starting no app, dev server or database"
  if [ -z "$install" ]; then
    fail "sdlc-build does not say to install what the tests need the way the repo's docs say"
  elif [ -z "$first_run" ]; then
    fail "sdlc-build has no section 2, where it first runs a test"
  elif [ "$install" -ge "$first_run" ]; then
    fail "sdlc-build runs the tests before it installs what they need"
  fi
}

# sdlc-build section <n>: the section, from its heading to the next one.
build_section() {
  awk -v n="$1" '/^## / { if (on) exit } index($0, "## " n ". ") == 1 { on = 1 } on' \
    "$REPO/skills/sdlc-build/SKILL.md"
}

# The whole suite first runs once the change is done, not before anything has
# changed: a run then shows nothing a run at the end does not. The build step
# runs it once and keeps what it prints, rather than running it again.
case_build_runs_the_whole_suite_once_its_change_is_done() {
  local skill=$REPO/skills/sdlc-build/SKILL.md first third before
  first=$(build_section 1)
  third=$(build_section 3)
  [ -n "$first" ] && [ -n "$third" ] || { fail "sdlc-build has no section 1 or no section 3"; return; }
  case $first in
    *"Don't run the whole test suite yet. Section 3 runs it once your change is done"*) ;;
    *) fail "sdlc-build's section 1 does not leave the whole suite to section 3" ;;
  esac
  # Nothing before section 3 says to run the suite, but the line that says not yet.
  before=$(awk '/^## 3\. / { exit } { print }' "$skill" | grep -iE "run (the )?(repo's )?(whole )?(test suite|tests)" |
    grep -vF "Don't run the whole test suite yet")
  [ -z "$before" ] || fail "sdlc-build says to run the tests before section 3: $before"
  case $third in
    *"When every Done when item has its change, run the repo's whole test suite"*"It is the build step's first whole run."*) ;;
    *) fail "sdlc-build's section 3 does not run the whole test suite as its first whole run" ;;
  esac
  case $third in
    *'Run it once, and keep what it prints'*) ;;
    *) fail "sdlc-build's section 3 does not say to run it once and keep what it prints" ;;
  esac
}

# Every test command the build phase runs, whole suite or part, goes through
# `ocnus tests run`, so that the host's history has each test run as
# the card's: the build step's runs as it builds, its whole run and the check
# on the default branch, the review step's run, and the pr step's run after a
# change asked for in the tab and after a conflict merge.
case_build_phase_runs_its_tests_through_ocnus() {
  local section want
  section=$(build_section 2)
  for want in 'Run every test command through `ocnus tests run`, whole suite or part, as in `ocnus tests run npm test -- orders`.' \
      'It runs the command as it is' 'not a line for a shell'; do
    case $section in *"$want"*) ;; *) fail "sdlc-build's section 2 does not say: $want" ;; esac
  done
  section=$(build_section 3)
  for want in 'Run it through `ocnus tests run`, as section 2 says, as in `ocnus tests run npm test`.' \
      'run only the part of the suite that holds the test, or the whole suite where the repo can'"'"'t run less, through `ocnus tests run` there too'; do
    case $section in *"$want"*) ;; *) fail "sdlc-build's section 3 does not say: $want" ;; esac
  done
  section=$(awk '/^## / { if (on) exit } /^## 2\. Run the tests/ { on = 1 } on' "$REPO/skills/sdlc-review/SKILL.md")
  want='Run it through `ocnus tests run`, as the build step does, as in `ocnus tests run npm test`'
  case $section in *"$want"*) ;; *) fail "sdlc-review's section 2 does not say: $want" ;; esac
  section=$(awk '/^## / { if (on) exit } /^## 6\. / { on = 1 } on' "$REPO/skills/sdlc-pr/SKILL.md")
  want='Run the repo'"'"'s whole test suite, once, through `ocnus tests run` as the build step does'
  case $section in *"$want"*) ;; *) fail "sdlc-pr's section 6 does not say: $want" ;; esac
  section=$(awk '/^## / { if (on) exit } /^## 8\. / { on = 1 } on' "$REPO/skills/sdlc-pr/SKILL.md")
  want='Run the repo'"'"'s whole test suite through `ocnus tests run`, as section 6 does.'
  case $section in *"$want"*) ;; *) fail "sdlc-pr's section 8 does not say: $want" ;; esac
}

# A test that fails at the end, that the change does not explain, is run on
# the commit the task started from, in a worktree of its own, so the task's
# work is never put at risk. One that fails there too is not the card's to
# fix: the human says whether to build on top of it.
case_build_checks_a_failing_test_on_the_default_branch() {
  local skill=$REPO/skills/sdlc-build/SKILL.md third want
  third=$(build_section 3)
  for want in 'Make a folder for it with `mktemp -d`, and note the folder it prints.' \
      'git merge-base HEAD origin/<default branch>' 'git symbolic-ref --short refs/remotes/origin/HEAD' \
      'A repo with no `origin` uses its own default branch' 'git worktree add --detach <the folder> <that commit>' \
      'git submodule update --init' 'Copy into it any file the human put in the task' \
      'Remove it with `git worktree remove <the folder>`, naming the folder `mktemp -d` printed, never the task' \
      'If it fails there the same way, with the same error, it was broken before this card. Ask the human whether to build on top of it, in a handoff block with `status: needs-human`' \
      'If it passes there, your change broke it: fix it.' \
      'If it fails there for another reason' 'giving both errors'; do
    case $third in
      *"$want"*) ;;
      *) fail "sdlc-build's section 3 does not say: $want" ;;
    esac
  done
  case $third in *'git stash'*) fail "sdlc-build's section 3 stashes the task's work" ;; esac
  case $third in *'git worktree remove --force'* | *'remove -f '*) fail "sdlc-build's section 3 forces the removal" ;; esac
  # The folder is made, and printed, before the worktree goes in it.
  case $third in
    *'mktemp -d'*'git worktree add --detach'*'git worktree remove'*) ;;
    *) fail "sdlc-build's section 3 does not make the folder, then the worktree, then remove it, in that order" ;;
  esac
  grep -qF '| A test that fails at the end fails on the default branch too |' "$skill" ||
    fail "sdlc-build's table has no row for a test that fails on the default branch too"
  if grep -qF 'A test fails before you have changed anything' "$skill"; then
    fail "sdlc-build's table still has a row for a test that fails before anything changed"
  fi
}

# Once the human says to build on top of a test that was broken before the
# card, the steps after can still finish: it is a test the human let stand.
# The build step commits and hands off naming it, the review step sends
# nothing back for it, and the pr step opens the pull request with it in the
# description.
case_a_test_the_human_let_stand_does_not_stop_the_work() {
  local build review pr want
  build=$(build_section 3)
  review=$(awk '/^## / { if (on) exit } /^## 2\. Run the tests/ { on = 1 } on' "$REPO/skills/sdlc-review/SKILL.md")
  pr=$(cat "$REPO/skills/sdlc-pr/SKILL.md")
  for want in 'When the human says to build on top of it, it is a test the human let stand.' \
      'the tests pass when every other test passes, in this step and in the review step and the pr step after it' \
      'Name each test the human let stand in `flags` when you hand off.' \
      'When they say not to, hand off as `failed`' \
      'the tests the Review found failing are what you are here to fix, but for any the human let stand'; do
    case $build in *"$want"*) ;; *) fail "sdlc-build's section 3 does not say: $want" ;; esac
  done
  grep -qF '| Tests the human did not let stand still fail after you have tried what you can |' \
    "$REPO/skills/sdlc-build/SKILL.md" || fail "sdlc-build's table still fails the work for a test the human let stand"
  for want in 'A failing test is work that goes back to the build step, but for a test the human let stand.' \
      'ocnus task log <space> <card ID>' 'it sends nothing back'; do
    case $review in *"$want"*) ;; *) fail "sdlc-review's section 2 does not say: $want" ;; esac
  done
  for want in 'or it says a test fails that the human did not let stand, the work has not passed' \
      'nor does a test the human let stand. Each goes in the description'; do
    case $pr in *"$want"*) ;; *) fail "sdlc-pr does not say: $want" ;; esac
  done
}

# A card with no Plan is not built. The skill says so in its first section,
# before any step that changes a file.
case_build_stops_on_a_card_with_no_plan() {
  local first
  first=$(awk '/^## / { if (on) exit; on = 1 } on' "$REPO/skills/sdlc-build/SKILL.md")
  case $first in
    '## Before you change anything'*) ;;
    *) fail "sdlc-build's first section is not 'Before you change anything'" ;;
  esac
  case $first in
    *'no Plan'*'`failed`'*) ;;
    *) fail "sdlc-build's first section does not hand a card with no Plan off as failed" ;;
  esac
}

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
  grep -F '| Change the breakdown |' "$REPO/skills/sdlc-breakdown/SKILL.md" | grep -q -- '--replace' ||
    fail "sdlc-breakdown's change of the breakdown does not use --replace"
  grep -qF 'ocnus linear section <card ID> Breakdown --replace' "$REPO/skills/sdlc-breakdown/SKILL.md" ||
    fail "sdlc-breakdown does not replace the parent's Breakdown to add the sub-issue IDs"
}

# With no key saved, or a key Linear rejects, each skill still reads the card,
# and the write-up's skills still write, through the agent's Linear tools, and
# say so. The row names the words `linear read` says then (test/linear.sh).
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
  # too, as it does a key without Write permission (test/linear.sh).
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

# When the review sends the work back, build takes it as a later round: only
# what the Review names, on top of the commits already there.
case_build_takes_a_later_round_from_the_review() {
  local skill=$REPO/skills/sdlc-build/SKILL.md
  grep -qF 'later round' "$skill" || fail "sdlc-build does not say how it takes a later round"
  grep -qF 'on top of the commits already there' "$skill" ||
    fail "sdlc-build does not build a later round on top of the commits already there"
  grep -qF 'is the work, not a reason to ask' "$skill" ||
    fail "sdlc-build would ask about a test the Review names as failing"
}

# The review checks the build before anything is pushed. It changes no code:
# what falls short goes back to build, and pushing and the pull request come
# after it.
case_review_pushes_nothing() {
  local skill=$REPO/skills/sdlc-review/SKILL.md
  grep -qF 'Push nothing and open no pull request' "$skill" ||
    fail "sdlc-review does not say to push nothing and open no pull request"
  grep -qF 'changes no code' "$skill" || fail "sdlc-review does not say it changes no code"
}

# The review step runs the whole suite unless a step saw it pass on exactly
# what the worktree holds now: the build step's last run, or the pr step's
# after a conflict merge, in any session. The hand-off names the tree the run
# passed on, and the review step compares it with the tree of HEAD, so a file
# changed after the run, by a fix or a commit hook, means it runs again.
case_review_runs_the_suite_unless_the_tree_passed() {
  local second want
  second=$(awk '/^## / { if (on) exit } /^## 2\. Run the tests/ { on = 1 } on' "$REPO/skills/sdlc-review/SKILL.md")
  [ -n "$second" ] || { fail "sdlc-review has no section 2 that runs the tests"; return; }
  for want in "Run the repo's whole test suite in each worktree with commits, unless a step has already seen it pass on exactly what that worktree holds now." \
      'take the last `done` hand-off from the build step, or from the pr step after a conflict merge' \
      'git rev-parse --short HEAD^{tree}' 'whichever session ran the tests' \
      'by a fix or by a commit hook, gives another tree and means the run no longer counts' \
      '`git status` shows no changes.' \
      "Then don't run it again, and say so on the Review's round line" \
      "When no hand-off names a tree, when the trees differ, or when you can't tell, run it yourself: the review step is what shows it." \
      'every file the task'"'"'s commits change is documentation' \
      'When you run it, run it once, and keep what it prints'; do
    case $second in
      *"$want"*) ;;
      *) fail "sdlc-review's section 2 does not say: $want" ;;
    esac
  done
  case $second in
    *'though the build step said it passed'*) fail "sdlc-review's section 2 still runs the suite whatever its session saw" ;;
    *'This session ran the build step'*) fail "sdlc-review's section 2 still trusts only its own session's run" ;;
  esac
}

# The build step names the tree its last whole run passed on, so the review
# step can use that run, and a change to docs alone runs only the tests that
# read the files it changes. A skill or a prompt is not docs.
case_build_names_the_tree_and_runs_less_for_docs_alone() {
  local third want
  third=$(build_section 3)
  for want in '`git add -A && git write-tree`' "say in the hand-off's \`summary\` which tree it passed on" \
      'gives another tree, and the review step runs the suite again' \
      '**A change to docs alone.**' 'Documentation is a file nothing runs or loads' \
      'A Markdown file a program loads or an agent follows, such as a skill, a prompt or a template, is not documentation.' \
      'search the repo'"'"'s tests for its path and its name with `git grep -l`' \
      'or the whole suite when the repo can'"'"'t run less'; do
    case $third in
      *"$want"*) ;;
      *) fail "sdlc-build's section 3 does not say: $want" ;;
    esac
  done
  grep -qF 'the tree the tests passed on' "$REPO/skills/sdlc-build/SKILL.md" ||
    fail "sdlc-build's done hand-off does not name the tree the tests passed on"
  grep -qF 'the tree the tests passed on' "$REPO/skills/sdlc-pr/SKILL.md" ||
    fail "sdlc-pr's done hand-off for a merge does not name the tree the tests passed on"
}

# A review that finds every Done when item met hands on to the pull request.
# One that finds an item not met, or the tests failing, sends the work back to
# build.
case_review_sends_what_is_not_met_back_to_build() {
  local skill=$REPO/skills/sdlc-review/SKILL.md next
  for next in pr build; do
    grep -A3 -F "ocnus task handoff <space> <card ID> <<'EOF'" "$skill" | grep -qx "next: $next" ||
      fail "sdlc-review does not show its done hand-off with next: $next"
  done
}

# The build step and the review step must not send the work back and forth
# with no one watching. After one send-back, the review step asks the human
# instead.
case_review_asks_the_human_after_one_send_back() {
  local skill=$REPO/skills/sdlc-review/SKILL.md
  grep -qF 'already shows a hand-off from the review step with `next: build`' "$skill" ||
    fail "sdlc-review does not look in the log for a hand-off from the review step that sent the work back"
  grep -qF 'ocnus task log <space> <card ID>' "$skill" ||
    fail "sdlc-review does not say how to read the card's log"
  grep -A3 -F "ocnus task handoff <space> <card ID> <<'EOF'" "$skill" | grep -qx 'status: needs-human' ||
    fail "sdlc-review does not show the needs-human hand-off it makes after a send-back"
}

# What the review found goes on the card, so the build it sends back to, and
# the pull request after it, can read it from a fresh session.
case_review_writes_what_it_found_on_the_card() {
  local skill=$REPO/skills/sdlc-review/SKILL.md
  grep -qF "ocnus linear section <card ID> Review <<'EOF'" "$skill" ||
    fail "sdlc-review does not show the command that writes its Review"
  grep -qF "ocnus linear section <card ID> Review --replace <<'EOF'" "$skill" ||
    fail "sdlc-review does not revise its Review with --replace on a later round"
  grep -qF 'after the Breakdown' "$skill" || fail "sdlc-review does not say where the Review goes"
  grep -qF 'revise it in place' "$skill" || fail "sdlc-review does not revise its Review on a later round"
}

# The pull request goes up only for work the review passed, from the Review
# the review wrote on the card. The skill says so in its first section,
# before any step that pushes.
case_pr_opens_nothing_unless_the_review_met_every_item() {
  local first
  first=$(awk '/^## / { if (on) exit; on = 1 } on' "$REPO/skills/sdlc-pr/SKILL.md")
  case $first in
    '## Before you push anything'*) ;;
    *) fail "sdlc-pr's first section is not 'Before you push anything'" ;;
  esac
  case $first in
    *'Open nothing unless the Review'*) ;;
    *) fail "sdlc-pr's first section does not say to open nothing unless the Review passed the work" ;;
  esac
  case $first in
    *'**Not met.**'*'`failed`'*) ;;
    *) fail "sdlc-pr's first section does not hand a Review with an item not met off as failed" ;;
  esac
}

# Only the repos the work changed get a pull request: the worktrees whose
# branch has commits the default branch does not.
case_pr_pushes_only_the_worktrees_with_commits() {
  local skill=$REPO/skills/sdlc-pr/SKILL.md
  grep -qF 'commits ahead of the default branch' "$skill" ||
    fail "sdlc-pr does not find the worktrees with commits ahead of the default branch"
  grep -qF 'and no other' "$skill" || fail "sdlc-pr does not say to push those worktrees and no other"
  grep -qF 'git log --oneline origin/' "$skill" || fail "sdlc-pr does not say how to find the commits"
}

# A pull request follows the repo's own rules, and says, for each Done when
# item, how the review step showed it.
case_pr_follows_the_repos_rules_for_pull_requests() {
  local skill=$REPO/skills/sdlc-pr/SKILL.md want
  for want in 'CLAUDE.md' 'CONTRIBUTING' '.github/pull_request_template.md' \
      'links the card' 'each Done when item' 'how the review step showed it' 'left to the human'; do
    grep -qF -- "$want" "$skill" || fail "sdlc-pr does not mention $want"
  done
  # A description written on the command line would have its backticks run
  # by the shell, so it goes in a file.
  grep -qF -- '--body-file' "$skill" || fail "sdlc-pr does not give the description as a file"
}

# sdlc-pr's section that waits for the merge, from its heading to the next.
pr_wait_section() {
  awk '/^## / { if (on) exit } /^## [0-9]+\. Wait for the merge/ { on = 1 } on' "$REPO/skills/sdlc-pr/SKILL.md"
}

# While the pull requests wait, the agent runs no watch of its own:
# ocnus's watch on the merges is the only one. The wait hands off
# needs-human with the links, saying that ocnus's watch records the
# merge, and runs nothing in the background. Told "merged", the agent records
# the answer, hands off needs-human again, saying ocnus's watch records
# the merge within a minute, and does nothing more: it checks nothing on
# GitHub, records no merge and runs no `task finish`. Nothing in the skill
# names `task watch`, which is gone.
case_pr_waits_without_a_watch_of_its_own() {
  local skill=$REPO/skills/sdlc-pr/SKILL.md wait merged
  wait=$(pr_wait_section)
  [ -n "$wait" ] || { fail "sdlc-pr has no section that waits for the merge"; return; }
  printf '%s\n' "$wait" | grep -A3 -F "ocnus task handoff <space> <card ID> <<'EOF'" |
    grep -qx 'status: needs-human' || fail "sdlc-pr does not show its needs-human hand-off with the links"
  printf '%s\n' "$wait" | grep -E '^question: Merge ' | grep -qF "ocnus's watch" ||
    fail "sdlc-pr's question does not say that ocnus's watch records the merge"
  printf '%s\n' "$wait" | grep -qx 'options: merged | a change you want made | stop here' ||
    fail "sdlc-pr's wait does not take merged, a change or stop"
  case $wait in *'`ocnus task merges`'*) ;; *) fail "sdlc-pr's wait does not name ocnus's watch, ocnus task merges" ;; esac
  case $wait in *'run nothing in the background'*) ;; *) fail "sdlc-pr's wait does not say to run nothing in the background" ;; esac
  ! grep -qF 'task watch' "$skill" || fail "sdlc-pr still names task watch: $(grep -nF 'task watch' "$skill")"
  ! grep -qF 'run_in_background' "$skill" || fail "sdlc-pr still runs something in the background"
  merged=$(printf '%s\n' "$wait" | awk '/^- \*\*They say it has merged/ { on = 1; print; next } on && /^- \*\*/ { exit } on')
  [ -n "$merged" ] || { fail "sdlc-pr does not say what to do when the human says it has merged"; return; }
  case $wait in
    *'When the human answers in the tab, record the answer first'*'They say it has merged'*) ;;
    *) fail "sdlc-pr does not record the human's answer before it hands off again" ;;
  esac
  case $merged in *'`needs-human` again'*) ;; *) fail "sdlc-pr does not hand off needs-human again when told it has merged" ;; esac
  case $merged in
    *"ocnus's watch records the merge within a minute"*) ;;
    *) fail "sdlc-pr does not say that ocnus's watch records the merge within a minute" ;;
  esac
  case $merged in
    *'record no merge and run no `task finish`'*) ;;
    *) fail "sdlc-pr does not say to record no merge and run no task finish when told it has merged" ;;
  esac
  case $merged in *'--once'* | *'gh pr view'*) fail "sdlc-pr still checks GitHub when told it has merged: $merged" ;; esac
  grep -E '^\| The human says it has merged' "$skill" | grep -qF '`needs-human` again' ||
    fail "sdlc-pr's 'If something goes wrong' has no row that hands off needs-human again when told it has merged"
}

# When ocnus's watch wakes the agent for a pull request closed without
# merging, the agent records that, then asks the human whether to stop. Such
# a card never reaches section 7, so the task stays: it runs no `task finish`.
case_pr_asks_when_a_pull_request_is_closed() {
  local wait closed
  wait=$(pr_wait_section)
  case $wait in
    *'status: answered'*"\`closed on GitHub, seen by ocnus's watch, <its link>\`"*) ;;
    *) fail "sdlc-pr does not record answered, closed on GitHub, when ocnus's watch wakes it for a closed one" ;;
  esac
  # What to do for it, from its bullet to the next one or the paragraph after.
  closed=$(printf '%s\n' "$wait" | awk '/^- \*\*A pull request closed without merging/ { on = 1; print; next }
    on && (/^- \*\*/ || /^$/) { exit } on')
  [ -n "$closed" ] || { fail "sdlc-pr does not say what to do for a pull request closed without merging"; return; }
  case $closed in
    *'whether to stop'*'`needs-human`'* | *'`needs-human`'*'whether to stop'*) ;;
    *) fail "sdlc-pr does not ask the human whether to stop when a pull request was closed" ;;
  esac
  case $closed in
    *'no `task finish`'*) ;;
    *) fail "sdlc-pr does not say it runs no task finish for a pull request closed without merging" ;;
  esac
  grep -E '^\| A pull request was closed without merging' "$REPO/skills/sdlc-pr/SKILL.md" |
    grep -qF 'no `task finish`' ||
    fail "sdlc-pr's 'If something goes wrong' row for a closed pull request does not say it runs no task finish"
}

# ocnus's watch records the merge, and once it has, `task handoff`
# refuses the agent's blocks. The agent knows that refusal: the merge is
# recorded, so it records nothing more and runs no `task finish`, both in
# section 7 and in its table of what goes wrong.
case_pr_knows_a_merge_ocnus_recorded() {
  local section row
  case $(pr_wait_section) in
    *'`ocnus task merges`'*) ;;
    *) fail "sdlc-pr's wait does not say that ocnus's watch records the merge" ;;
  esac
  section=$(pr_section 7)
  case $section in
    *'`ocnus task handoff` refuses a block, saying that the card'\''s merge is recorded already'*'ecord nothing more for the card, and run no `task finish`'*) ;;
    *) fail "sdlc-pr's section 7 does not say what to do when task handoff says the merge is recorded already" ;;
  esac
  row=$(grep -E '^\| `ocnus task handoff` refuses a block, saying that the card'\''s merge is recorded already' "$REPO/skills/sdlc-pr/SKILL.md")
  [ -n "$row" ] || { fail "sdlc-pr's 'If something goes wrong' has no row for a merge recorded already"; return; }
  case $row in
    *'Record nothing more for the card, and run no `task finish`'*) ;;
    *) fail "sdlc-pr's row for a merge recorded already does not say to record nothing more and run no task finish: $row" ;;
  esac
  # What the skill says the refusal reads like is what `task handoff` says.
  grep -qF "merge is recorded already, so this hand-off was not recorded" "$REPO/cli/lib/handoff.sh" ||
    fail "task handoff does not say that the merge is recorded already, as sdlc-pr expects"
}

# ocnus's watch wakes the agent when a pull request comes into conflict
# or is closed without merging: a message in the tab that starts with
# ocnus-merges:, or for a session that had exited, `task build
# --continue` with it. The agent records the answer, seen by ocnus's
# watch, then takes it up, starting no watch: it brings one in conflict up to
# date as section 8 says, or asks the human whether to stop for a closed one.
# So say its wait and its table of what goes wrong, and the message is the
# one ocnus's watch sends, which starts no watch either.
case_pr_takes_a_wake_from_ocnus_watch() {
  local skill=$REPO/skills/sdlc-pr/SKILL.md wait wake want row
  wait=$(pr_wait_section)
  for want in '`ocnus-merges:`' 'ocnus task build <space> <card ID> --continue' \
    'not the human'\''s answer' 'status: answered' \
    "answer: in conflict on GitHub, seen by ocnus's watch, <its link>" \
    "\`closed on GitHub, seen by ocnus's watch, <its link>\`" \
    'Then take it up, starting no watch' \
    '- **A pull request in conflict.** Bring it up to date as section 8' \
    '- **A pull request closed without merging.** Ask the human whether to stop'; do
    case $wait in *"$want"*) ;; *) fail "sdlc-pr's wait does not say: $want" ;; esac
  done
  # From where the wake is told of to the end of the wait: no watch, and
  # nothing in the background.
  wake=$(printf '%s\n' "$wait" | awk '/ocnus'\''s watch wakes you/ { on = 1 } on')
  [ -n "$wake" ] || fail "sdlc-pr's wait does not say that ocnus's watch wakes it"
  case $wake in *'background'* | *'watch again'*) fail "sdlc-pr still starts a watch when woken: $wake" ;; esac
  row=$(grep -E '^\| A message from `ocnus-merges` in the tab' "$skill")
  [ -n "$row" ] || { fail "sdlc-pr's 'If something goes wrong' has no row for a message from ocnus-merges"; return; }
  for want in "\`in conflict on GitHub, seen by ocnus's watch, <its link>\`" \
    "\`closed on GitHub, seen by ocnus's watch, <its link>\`" \
    'section 8' 'ask the human whether to stop' 'Start no watch'; do
    case $row in *"$want"*) ;; *) fail "sdlc-pr's row for a message from ocnus-merges does not say: $want" ;; esac
  done
  case $row in *'Start the watch again'* | *'background'*) fail "sdlc-pr's row for a message from ocnus-merges still starts a watch: $row" ;; esac
  # The message the skill names is the one ocnus's watch sends, and the
  # answers it records are the ones that keep the watch from waking it again.
  grep -qF 'msg="ocnus-merges: $target ' "$REPO/cli/lib/merges.sh" ||
    fail "ocnus's watch does not send a message that starts with ocnus-merges:, as sdlc-pr expects"
  ! grep -F 'msg="ocnus-merges: ' "$REPO/cli/lib/merges.sh" | grep -qF 'watch' ||
    fail "ocnus's watch sends a message that names a watch: $(grep -F 'msg="ocnus-merges: ' "$REPO/cli/lib/merges.sh")"
  grep -qF "said='in conflict on GitHub'" "$REPO/cli/lib/merges.sh" && grep -qF "said='closed on GitHub'" "$REPO/cli/lib/merges.sh" ||
    fail "ocnus's watch does not know the answers sdlc-pr records for what it was woken for"
}

# The human merges. No agent does, by hand or by auto-merge.
case_no_agent_merges_a_pull_request() {
  local skill=$REPO/skills/sdlc-pr/SKILL.md line
  grep -qF 'Never run `gh pr merge`' "$skill" || fail "sdlc-pr does not say never to run gh pr merge"
  grep -qF 'auto-merge' "$skill" || fail "sdlc-pr does not say never to turn on auto-merge"
  # Any other line that names the command says never to run it.
  while IFS= read -r line; do
    case $line in *[Nn]ever*) ;; *) fail "sdlc-pr names gh pr merge without saying never: $line" ;; esac
  done < <(grep -F 'gh pr merge' "$skill")
}

# While the pull requests wait to be merged, the human can ask in the tab for a
# change instead. It goes into the same pull request: made on the task's
# branch with its test, committed, pushed, added to the description, and then
# the agent waits again. That no push is forced is checked for the whole skill
# in case_pr_checks_it_can_push_before_pushing.
case_pr_makes_a_change_asked_for_in_the_tab() {
  local skill=$REPO/skills/sdlc-pr/SKILL.md section want
  # The wait names a change as one of its answers.
  grep -A5 -F "ocnus task handoff <space> <card ID> <<'EOF'" "$skill" |
    grep -E '^options: merged \|' | grep -q 'change' ||
    fail "sdlc-pr's wait for the merge does not name a change as an answer"
  # The section that makes a change, from its heading to the next one.
  section=$(awk '/^## / { if (on) exit } /^## [0-9]+\. Make a change/ { on = 1 } on' "$skill")
  [ -n "$section" ] || fail "sdlc-pr has no section that makes a change asked for in the tab"
  for want in "task's branch" 'whole test suite' 'git commit' 'git push' \
      'gh pr edit' '--body-file' 'Ask first' 'Done when item' 'new dependency'; do
    case $section in
      *"$want"*) ;;
      *) fail "sdlc-pr's section that makes a change does not mention $want" ;;
    esac
  done
  # Once the change is pushed, the agent waits for the merge again.
  case $section in
    *'`needs-human` again'*) ;;
    *) fail "sdlc-pr does not hand off needs-human again once the change is pushed" ;;
  esac
}

# Print one of sdlc-pr's numbered sections: its heading, such as "## 7.", and
# everything up to the next second-level heading.
pr_section() {
  awk -v want="## $1. " '/^## / { if (on) exit } index($0, want) == 1 { on = 1 } on' \
    "$REPO/skills/sdlc-pr/SKILL.md"
}

# Once every pull request has merged, ocnus's watch records the merge,
# done with merged next, and finishes the task with `task finish`, which
# closes the agent's tab: the agent records no merge and runs no `task
# finish`, whatever happens. Section 7 says so, and shows what the watch
# records, and the task-build prompt leaves both to the watch too. Before
# this change, the agent recorded the merge its own watch saw, then ran
# `task finish` as its last command.
case_pr_leaves_the_merge_to_ocnus_watch() {
  local skill=$REPO/skills/sdlc-pr/SKILL.md section prompt=$REPO/prompts/task-build.md
  section=$(pr_section 7)
  [ -n "$section" ] || { fail "sdlc-pr has no section 7"; return; }
  case $section in
    *'Record no merge, and run no `task finish`: ocnus'\''s watch does both'*) ;;
    *) fail "sdlc-pr's section 7 does not leave the merge and task finish to ocnus's watch" ;;
  esac
  printf '%s\n' "$section" | grep -A1 -x 'status: done' | grep -qx 'next: merged' ||
    fail "sdlc-pr's section 7 does not show the watch's done hand-off with next: merged"
  case $section in
    *"merged on GitHub, seen by ocnus's watch"*) ;;
    *) fail "sdlc-pr's section 7 does not name the answer ocnus's watch records" ;;
  esac
  grep -qF "MERGES_ANSWER=\"merged on GitHub, seen by ocnus's watch\"" "$REPO/cli/lib/merges.sh" ||
    fail "ocnus's watch does not record the answer sdlc-pr names"
  case $section in
    *'the watch finishes the task, with `ocnus task finish <space> <card ID>`'*) ;;
    *) fail "sdlc-pr's section 7 does not say that ocnus's watch finishes the task" ;;
  esac
  case $section in
    *"ocnus task handoff <space> <card ID> <<'EOF'"*) fail "sdlc-pr's section 7 still has the agent record a hand-off" ;;
  esac
  ! grep -qx 'ocnus task finish <space> <card ID>' "$skill" || fail "sdlc-pr still runs ocnus task finish"
  ! grep -qF 'answer: merged on GitHub, seen by the watch' "$skill" || fail "sdlc-pr still records the merge itself"
  case $(profile_field "$skill" description) in
    *'recording the merge once GitHub shows it'*) fail "sdlc-pr's description still says it records the merge" ;;
    *"ocnus's watch"*) ;;
    *) fail "sdlc-pr's description does not say that ocnus's watch records the merge" ;;
  esac
  # The prompt leaves the merge and the task to ocnus's watch.
  grep -F 'next: merged' "$prompt" | grep -qF "ocnus's watch" ||
    fail "the task-build prompt does not say that ocnus's watch records the merge"
  grep -qF 'ocnus task finish {space} {card}' "$prompt" ||
    fail "the task-build prompt does not name the task finish that ends the run"
  ! grep -qF 'Then finish the task with' "$prompt" || fail "the task-build prompt still has the agent finish the task"
  grep -qF 'run no `task finish`' "$prompt" || fail "the task-build prompt does not say to run no task finish"
}

# When finishing the task would lose work, `task finish` removes nothing and
# names it, and ocnus's watch leaves the task, with all it named on the
# merge's flags. The agent records no other hand-off for it, and changes
# nothing more: what to keep is the human's call.
case_pr_says_what_finish_would_lose() {
  local section want
  section=$(pr_section 7)
  for want in 'removes nothing' 'everything it named'; do
    case $section in
      *"$want"*) ;;
      *) fail "sdlc-pr's section 7 does not say, for a task finish that refuses: $want" ;;
    esac
  done
  case $section in
    *[Cc]'hange nothing more'*) ;;
    *) fail "sdlc-pr's section 7 does not say to change nothing more when task finish refuses" ;;
  esac
  # It records no hand-off for it: the merge is recorded already.
  case $section in
    *'no other hand-off'*) ;;
    *) fail "sdlc-pr's section 7 does not say to record no other hand-off when task finish refuses" ;;
  esac
  grep -E '^\| `task finish` ' "$REPO/skills/sdlc-pr/SKILL.md" | grep -qF 'everything it named' ||
    fail "sdlc-pr's 'If something goes wrong' has no row for a task finish that refuses"
}

# sdlc-pr's section that brings a pull request in conflict up to date, from
# its heading to the next.
pr_up_to_date_section() {
  awk '/^## / { if (on) exit } /^## [0-9]+\. Bring a pull request up to date/ { on = 1 } on' \
    "$REPO/skills/sdlc-pr/SKILL.md"
}

# When ocnus's watch wakes the agent for a pull request in conflict with
# its default branch, the agent records that as the answer and brings it up
# to date without asking: it merges the default branch in, never by a rebase,
# which would need a forced push, runs the whole test suite and commits the
# merge, pushing nothing, then hands off done with review next. The review
# checks the merge again and says so on its round line. Back in pr, the pull
# request is open already: it pushes only a branch that moved, keeps the
# description's added lines, adds one under Brought up to date:, and waits
# again.
case_pr_brings_a_conflicting_branch_up_to_date() {
  local skill=$REPO/skills/sdlc-pr/SKILL.md wait ended section open want
  wait=$(pr_wait_section)
  ended=$(printf '%s\n' "$wait" | awk '/^- \*\*A pull request in conflict/ { on = 1; print; next } on && (/^- \*\*/ || /^$/) { exit } on')
  [ -n "$ended" ] || fail "sdlc-pr does not say what to do when ocnus's watch wakes it for a conflict"
  case $wait in
    *'status: answered'*'answer: in conflict on GitHub'*'- **A pull request in conflict.**'*'Bring a pull request up to date'*) ;;
    *) fail "sdlc-pr does not record a conflict ocnus's watch sees as the answer, then bring the pull request up to date" ;;
  esac
  case $ended in *'without asking the human'*) ;; *) fail "sdlc-pr asks the human before it brings a pull request up to date" ;; esac
  case $(pr_section 8) in *'waits for the merge again'*) ;; *) fail "sdlc-pr does not wait again once the pull request is brought up to date" ;; esac

  section=$(pr_up_to_date_section)
  [ -n "$section" ] || { fail "sdlc-pr has no section that brings a pull request up to date"; return; }
  for want in 'without asking the human' 'no conflict gets no push' 'git fetch origin' \
      'git merge origin/<default branch>' 'never a rebase' 'whole test suite' 'git commit' 'Push nothing'; do
    case $section in
      *"$want"*) ;;
      *) fail "sdlc-pr's section that brings a pull request up to date does not mention $want" ;;
    esac
  done
  case $section in *'git rebase'* | *'git push'*) fail "sdlc-pr's section that brings a pull request up to date rebases or pushes" ;; esac
  printf '%s\n' "$section" | grep -A3 -F "ocnus task handoff <space> <card ID> <<'EOF'" |
    grep -A1 -x 'status: done' | grep -qx 'next: review' ||
    fail "sdlc-pr's section that brings a pull request up to date does not hand off done with review next"
  printf '%s\n' "$section" | grep -A4 -F "ocnus task handoff <space> <card ID> <<'EOF'" |
    grep -E '^summary: ' | grep 'files that conflicted' | grep -q 'what the fix changed' ||
    fail "sdlc-pr's done hand-off for a merge does not name the files that conflicted and what the fix changed"

  # The suite runs once on the merge: the review step relies on this run.
  case $section in
    *'relies on this run, so the suite runs once on the merge'*) ;;
    *) fail "sdlc-pr's section that brings a pull request up to date does not say the review step relies on its run" ;;
  esac

  # The review it hands on to checks the merge, and says so.
  grep -qF 'default branch was merged in' "$REPO/skills/sdlc-review/SKILL.md" ||
    fail "sdlc-review does not say on its round line that the default branch was merged in"
  grep -F '`review` is the sdlc-review skill' "$REPO/prompts/task-build.md" | grep -qF 'from sdlc-pr' ||
    fail "the task-build prompt does not say review may come next from sdlc-pr"

  # Back in pr, with the pull request open already.
  open=$(pr_section 4)
  for want in 'already has an open pull request' 'origin/<branch>..HEAD' 'push nothing in that worktree' \
      '**Changes asked for:**' '**Brought up to date:**' 'files that conflicted' 'what the fix changed'; do
    case $open in
      *"$want"*) ;;
      *) fail "sdlc-pr's section 4 does not mention, for a pull request already open: $want" ;;
    esac
  done
}

# The agent asks the human about a conflict only when it cannot settle it:
# the tests cannot be made to pass, or a resolution would change what a Done
# when item says. It names the pull request and the files in conflict, and
# commits and pushes nothing until they answer.
case_pr_asks_only_when_a_conflict_cannot_be_settled() {
  local skill=$REPO/skills/sdlc-pr/SKILL.md section want row
  section=$(pr_up_to_date_section)
  [ -n "$section" ] || { fail "sdlc-pr has no section that brings a pull request up to date"; return; }
  case $section in
    *'Ask the human only when'*'cannot be made to pass'*'what a Done when item says'*) ;;
    *) fail "sdlc-pr does not name the two times it asks the human about a conflict" ;;
  esac
  printf '%s\n' "$section" | grep -A3 -F "ocnus task handoff <space> <card ID> <<'EOF'" |
    grep -qx 'status: needs-human' ||
    fail "sdlc-pr's section that brings a pull request up to date does not show its needs-human hand-off"
  printf '%s\n' "$section" | grep -A4 -F "ocnus task handoff <space> <card ID> <<'EOF'" |
    grep -E '^question: ' | grep '<the pull request>' | grep -q '<the files in conflict>' ||
    fail "sdlc-pr's question about a conflict does not name the pull request and the files in conflict"
  for want in 'Until they answer, commit and push nothing' 'record the answer first' '`failed`'; do
    case $section in
      *"$want"*) ;;
      *) fail "sdlc-pr's question about a conflict does not say: $want" ;;
    esac
  done
  row=$(grep -E '^\| A pull request is in conflict' "$skill")
  [ -n "$row" ] || { fail "sdlc-pr's 'If something goes wrong' has no row for a conflict it cannot settle"; return; }
  case $row in
    *'`needs-human`'*'files in conflict'*'push nothing'*) ;;
    *) fail "sdlc-pr's row for a conflict does not ask as needs-human, with the files, pushing nothing: $row" ;;
  esac
}

# The part of sdlc-pr's section 4 that brings the task's branch up to date
# before its first push: from its lead in bold to the paragraph that says
# what to do back from the review step.
pr_before_the_first_push_part() {
  pr_section 4 | awk '/^\*\*Before the first push, bring the branch up to date\.\*\*/ { on = 1 }
    /^\*\*Back from the review step\.\*\*/ { exit } on'
}

# Before it first pushes a task's branch, the pr step takes in what other
# cards merged since the task started, so that each pull request opens with
# no conflict. In each worktree with commits whose branch GitHub does not
# have yet, it fetches, and when the default branch has commits the branch
# lacks, merges them in, never by a rebase, as section 8's items 1 to 4 say:
# they settle each conflict, keeping both sides, run the whole suite on the
# merge and commit it. Nothing is pushed while a test fails, but for one the
# human let stand. A branch that holds everything already gets no merge
# commit and no second test run. All of it comes before the first push. The
# wait's summary names each merge and the tree its tests passed on, and a
# pull request opened after a merge with conflicts says, under Brought up to
# date:, which files conflicted and what the fix changed.
case_pr_brings_the_branch_up_to_date_before_the_first_push() {
  local section part want merge push item
  section=$(pr_section 4)
  [ -n "$section" ] || { fail "sdlc-pr has no section 4"; return; }
  part=$(pr_before_the_first_push_part)
  [ -n "$part" ] || { fail "sdlc-pr's section 4 has no part that brings the branch up to date before the first push"; return; }
  for want in 'whose branch GitHub does not have yet' 'git ls-remote origin refs/heads/<branch>' \
      'git fetch origin' 'git log --oneline HEAD..origin/<default branch>' \
      'Make no merge commit and run no tests' 'git merge origin/<default branch>' 'never a rebase' \
      "section 8's items 1 to 4" 'whole suite' '`ocnus tests run`' \
      'Push nothing while a test fails, other than one the human let stand.'; do
    case $part in
      *"$want"*) ;;
      *) fail "sdlc-pr's part that brings the branch up to date before the first push does not say: $want" ;;
    esac
  done
  case $part in
    *'git rebase'* | *'git push'*) fail "sdlc-pr's part that brings the branch up to date before the first push rebases or pushes" ;;
  esac
  # Section 8's item 2, which the part follows, keeps both sides of a conflict.
  pr_up_to_date_section | grep -E '^2\. ' |
    grep -qF "keeping both what the card's work does and what the default branch has done since" ||
    fail "sdlc-pr's section 8, item 2, does not keep both what the card's work does and what the default branch has done since"
  # The merge comes before the first push.
  merge=$(printf '%s\n' "$section" | grep -nF 'git merge origin/<default branch>' | head -n1 | cut -d: -f1)
  push=$(printf '%s\n' "$section" | grep -nF 'git push -u origin <branch>' | head -n1 | cut -d: -f1)
  if [ -z "$merge" ] || [ -z "$push" ]; then
    fail "sdlc-pr's section 4 does not both merge with git merge origin/<default branch> and push with git push -u origin <branch>"
  elif [ "$merge" -ge "$push" ]; then
    fail "sdlc-pr's section 4 pushes before it brings the branch up to date"
  fi
  # The wait names each merge made before the push, and the tree its tests
  # passed on.
  pr_wait_section | grep -A5 -F "ocnus task handoff <space> <card ID> <<'EOF'" | grep -E '^summary: ' |
    grep -F 'each merge of the default branch made before the push' | grep -qF 'the tree its tests passed on' ||
    fail "sdlc-pr's hand-off that waits does not name each merge made before the push and the tree its tests passed on"
  # The description of a pull request opened after a merge with conflicts.
  item=$(printf '%s\n' "$section" | grep -E '^3\. Write the description')
  [ -n "$item" ] || { fail "sdlc-pr's section 4 has no item 3 that writes the description"; return; }
  for want in 'with conflicts before the first push' '**Brought up to date:**' 'files that conflicted' \
      'what the fix changed' 'ocnus task log <space> <card ID>'; do
    case $item in
      *"$want"*) ;;
      *) fail "sdlc-pr's section 4, item 3, does not say, for a merge with conflicts before the first push: $want" ;;
    esac
  done
}

# Before the first push, only a merge with conflicts goes to the review step:
# the part hands off done with review next, naming the merge, and pushes
# nothing in any repo, while a merge git made itself goes on to the push.
# Back from the review step, a branch GitHub does not have yet goes through
# the push list as on a first pass, and one it has is section 8's, as before.
# A conflict the part cannot settle is a needs-human question naming the
# repo and the files in conflict, with nothing pushed in any repo until the
# human answers, and a row in the table. sdlc-review says it follows such a
# merge too, and the task-build prompt that review may come next from
# sdlc-pr, before the first push.
case_pr_sends_only_a_merge_with_conflicts_to_review() {
  local skill=$REPO/skills/sdlc-pr/SKILL.md section part clean back want row opening
  section=$(pr_section 4)
  part=$(pr_before_the_first_push_part)
  [ -n "$part" ] || { fail "sdlc-pr's section 4 has no part that brings the branch up to date before the first push"; return; }
  # A merge with conflicts: done with review next, pushing nothing.
  printf '%s\n' "$part" | grep -A3 -F "ocnus task handoff <space> <card ID> <<'EOF'" |
    grep -A1 -x 'status: done' | grep -qx 'next: review' ||
    fail "sdlc-pr's part before the first push does not hand a merge with conflicts off done with review next"
  printf '%s\n' "$part" | grep -A4 -F "ocnus task handoff <space> <card ID> <<'EOF'" | grep -E '^summary: ' |
    grep -F 'files that conflicted' | grep -F 'what the fix changed' | grep -qF 'the tree the tests passed on' ||
    fail "sdlc-pr's done hand-off for a merge before the first push does not name the files that conflicted, what the fix changed and the tree the tests passed on"
  case $part in
    *'**A merge had conflicts.** Push nothing yet, in any repo'*) ;;
    *) fail "sdlc-pr's part before the first push does not push nothing, in any repo, after a merge with conflicts" ;;
  esac
  # A merge with none goes on to the push, without the review step.
  clean=$(printf '%s\n' "$part" | grep -F '**No merge had conflicts.**')
  case $clean in
    *'without the review step'*) ;;
    *) fail "sdlc-pr's part before the first push does not send a merge with no conflict on to the push without the review step: $clean" ;;
  esac
  # A conflict it cannot settle.
  printf '%s\n' "$part" | grep -A3 -F "ocnus task handoff <space> <card ID> <<'EOF'" |
    grep -qx 'status: needs-human' ||
    fail "sdlc-pr's part before the first push does not show its needs-human hand-off"
  printf '%s\n' "$part" | grep -A4 -F "ocnus task handoff <space> <card ID> <<'EOF'" | grep -E '^question: ' |
    grep -F '<the repo>' | grep -qF '<the files in conflict>' ||
    fail "sdlc-pr's question about a conflict before the first push does not name the repo and the files in conflict"
  for want in 'Ask the human only when' 'cannot be made to pass' 'what a Done when item says' \
      'Until they answer, commit and push nothing, in any repo.' 'record the answer first' '`failed`'; do
    case $part in
      *"$want"*) ;;
      *) fail "sdlc-pr's question about a conflict before the first push does not say: $want" ;;
    esac
  done
  row=$(grep -E '^\| The task'"'"'s branch is in conflict with its default branch before the first push' "$skill")
  case $row in
    '') fail "sdlc-pr's 'If something goes wrong' has no row for a conflict before the first push that it cannot settle" ;;
    *'`needs-human`'*'files in conflict'*'push nothing, in any repo'*) ;;
    *) fail "sdlc-pr's row for a conflict before the first push does not ask as needs-human, with the files, pushing nothing in any repo: $row" ;;
  esac
  # Back from the review step, by whether GitHub has the branch.
  back=$(printf '%s\n' "$section" | awk '/^\*\*Back from the review step\.\*\*/ { on = 1 }
    on && /^For each worktree with commits, and no other:/ { exit } on')
  [ -n "$back" ] || fail "sdlc-pr's section 4 does not say what to do back from the review step"
  for want in 'GitHub does not have yet' 'as on a first pass' 'section 8' \
      'origin/<branch>..HEAD' 'push nothing in that worktree'; do
    case $back in
      *"$want"*) ;;
      *) fail "sdlc-pr's section 4, back from the review step, does not say: $want" ;;
    esac
  done
  case $section in *'**Back from section 8.**'*) fail "sdlc-pr's section 4 still comes back from section 8 alone" ;; esac
  # The review step says it follows such a merge, and the prompt that review
  # may come next from sdlc-pr, before the first push.
  opening=$(awk '/^# / { on = 1; next } on && NF { said = 1; print; next } on && said { exit }' \
    "$REPO/skills/sdlc-review/SKILL.md")
  case $opening in
    *'before the first push'*) ;;
    *) fail "sdlc-review's opening paragraph does not say it follows sdlc-pr's merge before the first push: $opening" ;;
  esac
  grep -F '`review` is the sdlc-review skill' "$REPO/prompts/task-build.md" | grep -F 'from sdlc-pr' |
    grep -qF 'before the first push' ||
    fail "the task-build prompt does not say review may come next from sdlc-pr, before the first push"
}

# What can stop the push is checked before anything is pushed, and a check
# that fails is a failed hand-off with the reason, not a push that half works.
# No push in the skill is ever forced: the first one, a change asked for in
# the tab, or a branch brought up to date.
case_pr_checks_it_can_push_before_pushing() {
  local skill=$REPO/skills/sdlc-pr/SKILL.md auth remote push
  auth=$(grep -nF 'gh auth status' "$skill" | head -n1 | cut -d: -f1)
  remote=$(grep -nF 'gh repo view' "$skill" | head -n1 | cut -d: -f1)
  push=$(grep -nF 'git push' "$skill" | head -n1 | cut -d: -f1)
  if [ -z "$auth" ] || [ -z "$remote" ]; then
    fail "sdlc-pr does not check gh auth status and the remote with gh repo view"
  elif [ -z "$push" ]; then
    fail "sdlc-pr does not say how to push the branch"
  elif [ "$auth" -ge "$push" ] || [ "$remote" -ge "$push" ]; then
    fail "sdlc-pr pushes before it checks that it can"
  fi
  # The section that checks says to hand off as failed, and pushes nothing.
  local checks
  checks=$(awk '/^## / { if (s ~ /gh auth status/) exit; s = "" } { s = s $0 "\n" } END { printf "%s", s }' "$skill")
  case $checks in
    *'gh auth status'*'`failed`'* | *'`failed`'*'gh auth status'*) ;;
    *) fail "sdlc-pr's checks before the push do not hand off as failed when one fails" ;;
  esac
  case $checks in *'git push'*) fail "sdlc-pr pushes in the section that checks it can" ;; esac
  grep -qF 'never forced' "$skill" || fail "sdlc-pr does not say the push is never forced"
  ! grep -qE -- 'git push[^`]*--force' "$skill" || fail "sdlc-pr shows a forced push"
}

# Once every pull request for the card is open and read back, sdlc-pr moves
# the card to In Review with one run of linear move: after the read-back, and
# after the steps it takes for each repo, so a card with pull requests in
# several repos does not move before the last one is open.
case_pr_moves_the_card_to_review_once_every_pull_request_is_open() {
  local skill=$REPO/skills/sdlc-pr/SKILL.md section readback last_step move
  section=$(awk '/^## / { if (on) exit } /^## [0-9]+\. Push the branch/ { on = 1 } on' "$skill")
  [ -n "$section" ] || { fail "sdlc-pr has no section that pushes the branch and opens the pull requests"; return; }
  readback=$(printf '%s\n' "$section" | grep -nF 'gh pr view <url> --json url,title,body,baseRefName,headRefName' | head -n1 | cut -d: -f1)
  last_step=$(printf '%s\n' "$section" | grep -nE '^[0-9]+\. ' | tail -n1 | cut -d: -f1)
  move=$(printf '%s\n' "$section" | grep -nF 'ocnus linear move <card ID> review' | head -n1 | cut -d: -f1)
  if [ -z "$move" ]; then
    fail "sdlc-pr's section that opens the pull requests does not run ocnus linear move <card ID> review"
    return
  elif [ -z "$readback" ] || [ "$move" -le "$readback" ]; then
    fail "sdlc-pr moves the card before it reads every pull request back"
  elif [ "$move" -le "$last_step" ]; then
    fail "sdlc-pr moves the card in the steps it takes for each repo"
  fi
  # The move comes before the wait for the merge.
  [ "$(grep -nF 'ocnus linear move' "$skill" | head -n1 | cut -d: -f1)" -lt \
    "$(grep -nE '^## [0-9]+\. Wait for the merge' "$skill" | cut -d: -f1)" ] ||
    fail "sdlc-pr moves the card after it waits for the merge"
}

# A move that fails does not stop the step: sdlc-pr says that the card was not
# moved, and why, in the summary of the hand-off that waits, and goes on to
# wait for the merge. The hand-off that ends the card is ocnus's watch's,
# so the agent has no done hand-off of its own to flag it in.
case_pr_goes_on_when_the_card_cannot_be_moved() {
  local skill=$REPO/skills/sdlc-pr/SKILL.md section row
  section=$(awk '/^## / { if (on) exit } /^## [0-9]+\. Push the branch/ { on = 1 } on' "$skill")
  case $section in
    *'exits non-zero'*'not moved'*'wait for the merge'*'summary of the hand-off that waits'*) ;;
    *) fail "sdlc-pr does not say to go on to wait for the merge, with the move in the summary of the hand-off that waits, when the card is not moved" ;;
  esac
  row=$(grep -F '| `ocnus linear move` exits non-zero |' "$skill")
  [ -n "$row" ] || fail "sdlc-pr's table of what goes wrong has no row for a move that fails"
  case $row in
    *'summary of the hand-off that waits'*'wait for the merge'*) ;;
    *) fail "sdlc-pr's row for a move that fails does not say to put it in the summary and wait for the merge: $row" ;;
  esac
  # The hand-off that waits has room for it.
  grep -A5 -F "ocnus task handoff <space> <card ID> <<'EOF'" "$skill" | grep -A3 -x 'status: needs-human' |
    grep -E '^summary: ' | grep -q 'not moved' ||
    fail "sdlc-pr's hand-off that waits does not say a card that was not moved goes in its summary"
}

# --- the refresh step -------------------------------------------------------

# Each hand-off sdlc-refresh shows for its own step, one to a line: the lines
# of the block after the command, each followed by "|".
refresh_blocks() {
  awk '/^ocnus task handoff <space> <card ID> <<.EOF.$/ { on = 1; b = ""; next }
    on && /^EOF$/ { if (b ~ /^step: refresh\|/) print b; on = 0; next }
    on { b = b $0 "|" }' "$REPO/skills/sdlc-refresh/SKILL.md"
}

# A card's Plan is written long before the card starts, so the refresh step
# checks it against what has merged since, looking hardest at the cards that
# blocked it: their merged pull requests, which the merge row in each one's
# log names, or else the merges on the default branch that name it. The Plan
# was written at the card's plan hand-off, its parent's for a slice, a quick
# card's first quick hand-off, the question its quick step asked once it had
# written the Plan, or else at the card's approval. Everything else merged
# into each default branch since then is read too, not the blockers' pull
# requests alone, since cards built side by side merge there as well.
case_refresh_reads_what_merged_since_the_plan() {
  local skill=$REPO/skills/sdlc-refresh/SKILL.md want
  [ -f "$skill" ] || { fail "there is no skills/sdlc-refresh/SKILL.md"; return; }
  for want in '`Blocked by:`' 'ocnus task log <space> <blocker ID>' '`Merged on GitHub: <each pull request>.`' \
      "git log --first-parent -i -E --grep='<blocker ID>([^0-9]|\$)'" 'gh pr diff <pull request>' \
      'last `plan` hand-off that is `done`' 'ocnus task log <space> <parent ID>' \
      'the `breakdown` hand-off that is `done` with `next: start`' \
      'A quick card, approved in the quick step, has no `plan` hand-off: take its first `quick` hand-off' \
      '**Everything else merged since.**' "git log --first-parent --since=<the Plan's time>"; do
    grep -qF -- "$want" "$skill" || fail "sdlc-refresh does not say: $want"
  done
}

# When nothing that has merged touches the Plan, the refresh step hands off
# done with build next, as it does straight away when nothing has merged at
# all. When only the Plan is touched, it rewrites the Plan on the card with
# --replace first, and its done hand-off says so in flags, for sdlc-pr.
# Either way the build step goes on, and the task-build prompt starts with
# the refresh step.
case_refresh_goes_on_or_rewrites_the_plan() {
  local skill=$REPO/skills/sdlc-refresh/SKILL.md prompt=$REPO/prompts/task-build.md done
  [ -f "$skill" ] || { fail "there is no skills/sdlc-refresh/SKILL.md"; return; }
  done=$(refresh_blocks | grep -E '^step: refresh\|status: done\|') || true
  printf '%s\n' "$done" | grep -vF 'Rewrote the Plan:' | grep -qF '|next: build|' ||
    fail "sdlc-refresh shows no done hand-off with next: build for when nothing touches the Plan: $done"
  printf '%s\n' "$done" | grep -F '|next: build|' | grep -qF '|flags: Rewrote the Plan: ' ||
    fail "sdlc-refresh shows no done hand-off with next: build that says it rewrote the Plan: $done"
  ! printf '%s\n' "$done" | grep -qvF '|next: build|' ||
    fail "a done hand-off of sdlc-refresh hands on to another step than build: $done"
  grep -qF "ocnus linear section <card ID> Plan --replace <<'EOF'" "$skill" ||
    fail "sdlc-refresh does not show the command that rewrites the Plan"
  grep -qF 'hand off as `done` straight away' "$skill" ||
    fail "sdlc-refresh does not go on straight away when nothing has merged since the Plan was written"
  grep -qF 'Start with the sdlc-refresh skill' "$prompt" || fail "the task-build prompt does not start with sdlc-refresh"
  ! grep -qF 'Start with the sdlc-build skill' "$prompt" || fail "the task-build prompt still starts with sdlc-build"
  grep -qF '`build` is the sdlc-build skill, which comes after the sdlc-refresh skill' "$prompt" ||
    fail "the task-build prompt does not say that the build step comes after the refresh step"
}

# When what has merged means a Done when item would have to change, the
# refresh step asks the human, and changes nothing on the card until they
# answer: the Specification is theirs.
case_refresh_asks_when_a_done_when_item_would_change() {
  local skill=$REPO/skills/sdlc-refresh/SKILL.md asks want
  [ -f "$skill" ] || { fail "there is no skills/sdlc-refresh/SKILL.md"; return; }
  asks=$(refresh_blocks | grep -E '^step: refresh\|status: needs-human\|') || true
  case $asks in
    *'|question: '*'would have to change'*'|options: '*) ;;
    *) fail "sdlc-refresh shows no needs-human hand-off that asks about a Done when item that would have to change: $asks" ;;
  esac
  for want in 'a Done when item would have to change' 'change nothing on the card until they answer' \
      'The Specification is the human'"'"'s'; do
    grep -qF -- "$want" "$skill" || fail "sdlc-refresh does not say: $want"
  done
}

# When the refresh step rewrote the Plan, each pull request says so, and what
# changed in it, from the flags of the refresh step's done hand-off, so that
# the human does not review the code against a Plan they never saw.
case_pr_says_when_the_plan_was_refreshed() {
  local section want
  section=$(awk '/^## / { if (on) exit } /^## [0-9]+\. Push the branch/ { on = 1 } on' "$REPO/skills/sdlc-pr/SKILL.md")
  [ -n "$section" ] || { fail "sdlc-pr has no section that pushes the branch and opens the pull request"; return; }
  for want in 'ocnus task log <space> <card ID>' '`refresh` hand-off' '`Rewrote the Plan:`' \
      '**Plan refreshed:**' 'a Plan they never saw'; do
    case $section in *"$want"*) ;; *) fail "sdlc-pr's description of the pull request does not say: $want" ;; esac
  done
}

# --- a stacked slice --------------------------------------------------------

# With stacking on, a slice starts on the slice below's branch before that
# slice has merged, so the refresh step checks the Plan against that branch,
# in place of what has merged: `task stack` names each repo's base and the
# commit it sits on, and the refresh step reads all the slice below changed,
# against the default branch, what else reached its branch since the Plan's
# time, and the code at that commit.
case_refresh_reads_the_slice_below_for_a_stacked_slice() {
  local skill=$REPO/skills/sdlc-refresh/SKILL.md section want
  section=$(awk '/^## / { if (on) exit } /^## 2\. / { on = 1 } on' "$skill")
  [ -n "$section" ] || { fail "sdlc-refresh has no section 2"; return; }
  for want in '**A stacked slice.**' 'ocnus task stack <space> <card ID>' 'whose base is not the default branch' \
      'read that branch in place of what has merged' 'git diff origin/<branch>...<the commit>' \
      "git log --first-parent --since=<the Plan's time> --format='%h %cI %s' --name-only <the commit>" \
      'git show <the commit>:<path>' 'When `ocnus task stack` fails'; do
    case $section in *"$want"*) ;; *) fail "sdlc-refresh's section 2 does not say, for a stacked slice: $want" ;; esac
  done
  case $(profile_field "$skill" description) in
    *"for a slice stacked on the slice below, what that slice's branch holds"*) ;;
    *) fail "sdlc-refresh's description does not say it reads the slice below's branch for a stacked slice" ;;
  esac
}

# A stacked slice's pull request goes into the slice below's branch, as `task
# stack` names it, and is never a draft. sdlc-pr runs `task stack`, then `task
# restack`, before anything else; it finds the work against the commit `task
# stack` names, opens each pull request with gh pr create --base <that base>,
# and brings it up to date with `task restack`, never a merge, also when
# woken for a conflict, or for a pull request ocnus's watch could not move
# into the default branch, which it records first as the answer. The message
# it takes up is the one stack.sh sends.
case_pr_opens_a_stacked_slice_into_its_base() {
  local skill=$REPO/skills/sdlc-pr/SKILL.md section first want
  section=$(pr_section 9)
  [ -n "$section" ] || { fail "sdlc-pr has no section 9 for a stacked slice"; return; }
  case $section in '## 9. A stacked slice'*) ;; *) fail "sdlc-pr's section 9 is not A stacked slice" ;; esac
  first=$(awk '/^## / { if (on) exit; on = 1 } on' "$skill")
  case $first in
    *'8. Run `ocnus task stack <space> <card ID>`.'*'run `ocnus task restack <space> <card ID>` now'*) ;;
    *) fail "sdlc-pr does not run task stack, then task restack, before it pushes anything" ;;
  esac
  for want in 'gh pr create --base <the base task stack names> --head <branch> --title <title> --body-file <file>' \
      'never as a draft' 'never with `--draft`' 'git log --oneline <the commit task stack names>..HEAD' \
      "in place of section 8's merge" 'never a merge' 'GIT_EDITOR=true git rebase --continue' '`ocnus tests run`' \
      'hand off as `done` with `review` next' '**Brought up to date:**'; do
    case $section in *"$want"*) ;; *) fail "sdlc-pr's section 9 does not say: $want" ;; esac
  done
  ! grep -qE -- 'gh pr create[^`]*--draft' "$skill" || fail "sdlc-pr opens a pull request as a draft"
  case $(pr_section 4) in
    *"A stacked repo's goes into its base instead, never as a draft, as section 9 says."*'or into its base for a stacked repo'*) ;;
    *) fail "sdlc-pr's section 4 does not open a stacked repo's pull request into its base and check it there" ;;
  esac
  case $(pr_before_the_first_push_part) in
    *'A stacked repo is left out too'*) ;;
    *) fail "sdlc-pr merges the default branch into a stacked repo before its first push" ;;
  esac
  case $(pr_up_to_date_section) in
    *'bring its pull request up to date as section 9 says, by `ocnus task restack`, and never by a merge'*) ;;
    *) fail "sdlc-pr's section 8 does not send a stacked repo to section 9" ;;
  esac
  case $(pr_wait_section) in
    *"\`could not be moved into its default branch, seen by ocnus's watch, <its link>\`"*'- **A stacked pull request that could not be moved into its default branch.** Bring it up to date with `ocnus task restack`'*) ;;
    *) fail "sdlc-pr's wait does not record and take up a pull request ocnus's watch could not move" ;;
  esac
  grep -qE '^\| A message from `ocnus-merges` says a stacked pull request could not be moved' "$skill" ||
    fail "sdlc-pr's 'If something goes wrong' has no row for a pull request ocnus's watch could not move"
  grep -qF 'msg="ocnus-merges: $url could not be moved into its default branch once the pull request below it merged: ' "$REPO/cli/lib/stack.sh" ||
    fail "ocnus's watch does not send the message sdlc-pr takes up for a pull request it could not move"
}

# The one forced push is `task restack`'s, of a stacked slice's own branch,
# with lease. sdlc-pr shows no forced git push, says never to force one
# yourself, and each of its lines that names --force names `task restack`,
# or says never. Every push it has the agent make is never forced: the
# first, in section 4, and a change asked for, in section 6.
case_pr_keeps_every_other_push_never_forced() {
  local skill=$REPO/skills/sdlc-pr/SKILL.md line
  ! grep -qE -- 'git push[^`]*(--force|-f( |`)|[+])' "$skill" || fail "sdlc-pr shows a forced push: $(grep -E -- 'git push[^`]*(--force|-f( |`)|[+])' "$skill")"
  while IFS= read -r line; do
    case $line in
      *'task restack'* | *[Nn]ever*) ;;
      *) fail "sdlc-pr names a forced push without task restack or never: $line" ;;
    esac
  done < <(grep -F -- '--force' "$skill")
  grep -qF "Push the task's branch and nothing else, and never forced. The one forced push is \`ocnus task restack\`'s, of a stacked slice's own branch once it is rebased, with lease, as section 9 says: never force a push yourself." "$skill" ||
    fail "sdlc-pr does not say the one forced push is task restack's, and never to force one yourself"
  case $(pr_section 9) in
    *'It is the only push ever forced. Never force a push yourself'*'push every other branch never forced'*) ;;
    *) fail "sdlc-pr's section 9 does not keep every other push never forced" ;;
  esac
  pr_section 4 | grep -E "^1\. Push the task's branch" | grep -qF 'never forced' ||
    fail "sdlc-pr's first push is not never forced"
  pr_section 6 | grep -E '^4\. ' | grep -F 'git push' | grep -qF 'never forced' ||
    fail "sdlc-pr's push of a change asked for is not never forced"
}

# A stacked task's build step and review step begin with `task restack`, as
# the pr step does, so that an agent at work when a change below reached the
# slice below's branch takes it in its own turn, where ocnus's watch left it.
# Neither pushes: once GitHub has the task's branch, the pr step brings it up
# to date. Each settles a rebase that conflicts as sdlc-pr's section 9 says,
# asking the human when a resolution would change a Done when item, and takes
# up ocnus's watch's wake for a change below that conflicts, recording what
# it saw first, as the answer.
case_build_and_review_begin_with_task_restack() {
  local s first want
  for s in sdlc-build sdlc-review; do
    first=$(awk '/^## / { if (on) exit; on = 1 } on' "$REPO/skills/$s/SKILL.md")
    for want in '8. Run `ocnus task stack <space> <card ID>`.' 'run `ocnus task restack <space> <card ID>`' \
        "unless GitHub has the task's branch already" 'as section 9 of the `sdlc-pr` skill says' \
        'when a resolution would change what a Done when item says' 'starts with `ocnus-merges:`' \
        "\`a change below conflicts, seen by ocnus's watch, <the slice below>\`"; do
      case $first in *"$want"*) ;; *) fail "$s's first section does not say: $want" ;; esac
    done
  done
}

# ocnus's watch brings a change below into a stacked slice by itself, and
# wakes its agent only for one that conflicts with the card's work. sdlc-pr
# records that wake first, as the answer, then brings the slice up to date
# with `task restack`, as section 9 says, asking the human only when section
# 8 would, as when a resolution would change what a Done when item says. Its
# 'If something goes wrong' has the row, and the watch sends the message the
# skills take up.
case_pr_takes_a_change_below_that_conflicts() {
  local wait want
  wait=$(pr_wait_section)
  for want in "\`a change below conflicts, seen by ocnus's watch, <the slice below>\`" \
      '- **A change below that conflicts.** Bring it up to date with `ocnus task restack`, as section 9 says' \
      'Ask the human only when section 8 would' 'when a resolution would change what a Done when item says'; do
    case $wait in *"$want"*) ;; *) fail "sdlc-pr's wait does not say: $want" ;; esac
  done
  case $(pr_section 9) in
    *'**A change below reaches it by itself.**'*'wakes you only for one that conflicts with the card'"'"'s work'*) ;;
    *) fail "sdlc-pr's section 9 does not say a change below reaches the slice by itself" ;;
  esac
  grep -qE '^\| A message from `ocnus-merges` says a change below conflicts' "$REPO/skills/sdlc-pr/SKILL.md" ||
    fail "sdlc-pr's 'If something goes wrong' has no row for a change below that conflicts"
  grep -qF 'as the sdlc skills say for a change below that conflicts."' "$REPO/cli/lib/stack.sh" ||
    fail "ocnus's watch does not send the message the skills take up for a change below that conflicts"
}

# Where the repo lets GitHub stack pull requests, ocnus's watch puts a
# stacked slice's pull request in a stack on GitHub with the slice below's,
# and GitHub moves it into the default branch once that has merged. The
# bottom slice of a stack on GitHub is brought up to date with its default
# branch by a rebase, never a merge, by ocnus's watch, or else by `task
# restack`: sdlc-pr runs it before it pushes anything, as it does for a
# stacked slice, and when the watch wakes it for one it could not bring up
# to date, which it records first, as the answer. The message it takes up is
# the one stack.sh sends.
case_pr_brings_the_bottom_of_a_stack_on_github_up_to_date() {
  local skill=$REPO/skills/sdlc-pr/SKILL.md first section want
  first=$(awk '/^## / { if (on) exit; on = 1 } on' "$skill")
  case $first in
    *"When it says instead that the card's pull request is at the bottom of a stack on GitHub, run \`ocnus task restack <space> <card ID>\` now too"*) ;;
    *) fail "sdlc-pr does not run task restack for the bottom of a stack on GitHub before it pushes anything" ;;
  esac
  section=$(pr_section 9)
  for want in '- **A stack on GitHub.**' 'GitHub rebases this slice'"'"'s branch onto the default branch' \
      'Where GitHub would not stack it, the pull request stays into the slice below'"'"'s branch' \
      'ocnus'"'"'s watch records the merge of each card it brought in' '- **The bottom slice of a stack on GitHub.**' \
      'by a rebase, never a merge' 'each time the default branch moves ahead' 'pushes it with lease' \
      '`ocnus task restack <space> <card ID>` brings it up to date then'; do
    case $section in *"$want"*) ;; *) fail "sdlc-pr's section 9 does not say: $want" ;; esac
  done
  case $(pr_up_to_date_section) in
    *'and so is the bottom slice of a stack on GitHub'*'by `ocnus task restack`, and never by a merge'*) ;;
    *) fail "sdlc-pr's section 8 does not bring the bottom of a stack on GitHub up to date with task restack" ;;
  esac
  case $(pr_wait_section) in
    *"\`behind its default branch in a stack on GitHub, seen by ocnus's watch, <its link>\`"*'- **The bottom of a stack on GitHub that could not be brought up to date.** Bring it up to date with `ocnus task restack`'*) ;;
    *) fail "sdlc-pr's wait does not record and take up the bottom of a stack on GitHub that could not be brought up to date" ;;
  esac
  grep -qE '^\| A message from `ocnus-merges` says the bottom of a stack on GitHub could not be brought up to date' "$skill" ||
    fail "sdlc-pr's 'If something goes wrong' has no row for the bottom of a stack on GitHub"
  grep -qF 'msg="ocnus-merges: $url is at the bottom of a stack on GitHub, which merges only once it is up to date with its default branch' "$REPO/cli/lib/stack.sh" ||
    fail "ocnus's watch does not send the message sdlc-pr takes up for the bottom of a stack on GitHub"
}

# --- a pull request below closed without merging ----------------------------

# What the task-build prompt says of a pull request below closed without
# merging: its paragraph, and the list of what to do for each answer.
closed_below_part() {
  awk '/^Do every step yourself/ { on = 0 }
    /the pull request of a slice below it was closed without merging/ { on = 1 } on' "$REPO/prompts/task-build.md"
}
# One item of that list, by the words in bold it starts with.
closed_below_item() { closed_below_part | grep -F -- "- **$1:**" || true; }

# ocnus's watch tells the agent of a stacked slice when the pull request of
# a slice below it was closed without merging, in whatever step the agent
# is. The task-build prompt says what that message is, that it is not the
# human's answer, and what to do then: record what the watch saw, stop, and
# ask the human whether to rebuild the slice or to cancel it. The message is
# the one the stack pass sends, for the slice right above the closed one and
# for one further up, and it points at the prompt.
case_build_prompt_asks_when_a_slice_below_was_closed() {
  local part want sent stack=$REPO/cli/lib/stack.sh
  part=$(closed_below_part)
  [ -n "$part" ] || { fail "the task-build prompt says nothing of a pull request below closed without merging"; return; }
  for want in 'When {card} is stacked on a slice below it' 'in whatever step you are' '`ocnus-merges:`' \
      'It is not my answer' 'as a hand-off of the step you are in' '`status: answered`' \
      "\`answer: closed below, seen by ocnus's watch, <its link>\`" 'Then stop where you are, changing nothing more' \
      'ask me, as `needs-human` in that step' "whether to rebuild {card} without the closed slice's work or to cancel it" \
      'When I answer, record my answer, then do as I said'; do
    case $part in *"$want"*) ;; *) fail "the task-build prompt does not say: $want" ;; esac
  done
  [ "$(printf '%s\n' "$part" | grep -c -- '^- \*\*')" = 3 ] ||
    fail "the task-build prompt does not say what to do for each of three answers: $(printf '%s\n' "$part" | grep -- '^- \*\*' | cut -c1-80)"
  sent=$(grep -F 'msg="ocnus-merges: $target, the pull request of $nearunder, ' "$stack") || sent=''
  [ "$(printf '%s\n' "$sent" | grep -c 'was closed without merging\. Stop where you are and ask the human whether to rebuild \$card')" = 2 ] ||
    fail "the stack pass does not send a stop-and-ask message for the slice right above and for one further up: $sent"
  [ "$(printf '%s\n' "$sent" | grep -c "or to cancel it, as this session's first message says\\.\"\$")" = 2 ] ||
    fail "the stack pass's message does not point at the session's first message, the task-build prompt: $sent"
  printf '%s\n' "$sent" | grep -qF 'the slice below $card' || fail "no message is for the slice right above the closed one: $sent"
  printf '%s\n' "$sent" | grep -qF 'a slice further below $card' || fail "no message is for a slice further up: $sent"
}

# When the human answers rebuild, the agent of the slice right above the
# closed one runs task restack --onto-default, and no rebase or push of its
# own. A rebase that conflicts is settled as sdlc-pr's section 9 says, then
# task restack takes it up. Then the agent goes back to the refresh step,
# since its Plan was written for work built on the closed slice's, and on
# through the build step and the review step to the pr step. The agent of a
# slice further up runs nothing: its slice stays on the slice below it.
case_build_prompt_rebuilds_then_goes_back_to_the_refresh_step() {
  local right further want
  right=$(closed_below_item 'Rebuild, when the closed slice is the one right below {card}')
  [ -n "$right" ] || { fail "the task-build prompt does not say how the slice right above a closed one is rebuilt"; return; }
  for want in 'run `ocnus task restack {space} {card} --onto-default`' "off its stack on GitHub" \
      "onto the default branch, without the closed slice's" 'with lease' 'moves its pull request into the default branch' \
      'stacked no more' 'Never rebase or push the branch yourself' 'section 9 of the sdlc-pr skill' \
      'then run `ocnus task restack {space} {card}`' 'hand off as `failed`' \
      'Then go back to the refresh step: start again with the sdlc-refresh skill' \
      'through the build step and the review step to the pr step'; do
    case $right in *"$want"*) ;; *) fail "the task-build prompt's rebuild does not say: $want" ;; esac
  done
  case $(pr_section 9) in
    *'GIT_EDITOR=true git rebase --continue'*) ;;
    *) fail "sdlc-pr's section 9 does not say how a rebase that conflicts is settled, as the task-build prompt has it" ;;
  esac
  grep -qF -- '--onto-default) mode=rebuild ;;' "$REPO/cli/lib/stack.sh" ||
    fail "task restack does not take --onto-default, which the task-build prompt runs"
  further=$(closed_below_item 'Rebuild, when the closed slice is further below')
  [ -n "$further" ] || { fail "the task-build prompt does not say what a slice further up does on rebuild"; return; }
  for want in 'run nothing' '{card} stays on the slice below it' 'once that slice is rebuilt' \
      "holds the closed slice's work no more" 'Go on where you were' 'ask the same question again'; do
    case $further in *"$want"*) ;; *) fail "the task-build prompt's rebuild of a slice further up does not say: $want" ;; esac
  done
  case $further in *'ocnus task restack'*) fail "the task-build prompt has a slice further up run task restack: $further" ;; esac
}

# When the human answers cancel, the agent closes each pull request the card
# has open with gh pr close, never with --delete-branch, so that its branch
# is kept, moves the card to Canceled with linear move, keeps the task, and
# ends the run as failed, with why. No other prompt and no skill has an agent
# close a pull request, and wherever --delete-branch is named, it is to say
# never.
case_build_prompt_cancels_keeping_the_branch() {
  local cancel want f line
  cancel=$(closed_below_item Cancel)
  [ -n "$cancel" ] || { fail "the task-build prompt does not say how a slice is cancelled"; return; }
  for want in 'close each pull request {card} has open with `gh pr close <its link>`' 'never with `--delete-branch`' \
      'so that its branch is kept' 'only because I said to cancel' 'run `ocnus linear move {card} canceled`' \
      'moves the card to Canceled in Linear' 'Keep the task as it is, and run no `ocnus task finish`' \
      'hand off as `failed`' 'reason: cancelled, as the human said'; do
    case $cancel in *"$want"*) ;; *) fail "the task-build prompt's cancel does not say: $want" ;; esac
  done
  for f in "$REPO"/skills/*/SKILL.md "$REPO"/prompts/*.md; do
    while IFS= read -r line; do
      case $line in *[Nn]ever*) ;; *) fail "${f#"$REPO"/} names --delete-branch without saying never: $line" ;; esac
    done < <(grep -F -- '--delete-branch' "$f")
    [ "$f" = "$REPO/prompts/task-build.md" ] || ! grep -qF 'gh pr close' "$f" ||
      fail "${f#"$REPO"/} has an agent close a pull request: $(grep -nF 'gh pr close' "$f")"
  done
  [ "$(grep -cF 'gh pr close' "$REPO/prompts/task-build.md")" = 1 ] ||
    fail "the task-build prompt closes a pull request in more places than its cancel"
  # linear move takes the word the prompt gives it.
  grep -qxF "MOVE_WORDS='approved started review done canceled'" "$REPO/cli/lib/linear.sh" ||
    fail "linear move does not take canceled, which the task-build prompt runs"
}

# --- agent profiles ---------------------------------------------------------

# A profile is a Claude Code agent definition: frontmatter between two ---
# lines, then the agent's instructions. The reviewer and the verifier are for
# work on ocnus itself, in the repo's own .claude/profiles/, which a clone
# writes into Claude Code's agents folder with their model and effort. The
# write-up, the build and the research ship in agents/.
REVIEW_PROFILES="$ROOT/.claude/profiles/ocnus-reviewer.md $ROOT/.claude/profiles/ocnus-verifier.md"
factory_profiles() { printf '%s\n' "$REPO/agents/ocnus-write-up.md" "$REPO/agents/ocnus-build.md" "$REPO/agents/ocnus-research.md"; }

# Print the value of one key in a profile's frontmatter, or nothing.
profile_field() {
  awk -v k="$2" '
    NR == 1 { if ($0 != "---") exit; next }
    $0 == "---" { exit }
    { i = index($0, ":"); if (i && substr($0, 1, i - 1) == k) { v = substr($0, i + 1); sub(/^[ \t]+/, "", v); print v } }
  ' "$1"
}

# Fail unless a profile's tools are exactly the list given.
profile_tools_are() {
  local tools
  tools=$(profile_field "$1" tools)
  [ "$tools" = "$2" ] || fail "${1##*/} has the tools '$tools', not '$2'"
}

# A reviewer and a verifier can be started by name, as ocnus-reviewer and
# ocnus-verifier, each with only the tools it uses. Those include writing
# files: reviewers write throwaway copies and repro scripts. They leave out
# Skill and ToolSearch, so a session starts without the skill listing and the
# deferred tool list, and Agent, so it starts no subagents of its own. The
# ocnus- names keep them from standing in for a person's own reviewer.
case_review_profiles_are_named_with_only_their_tools() {
  local f name
  for f in $REVIEW_PROFILES; do
    [ -f "$f" ] || { fail "there is no ${f#"$ROOT"/}"; continue; }
    name=${f##*/}; name=${name%.md}
    case $name in ocnus-*) ;; *) fail "${f##*/} is not named ocnus-<something>" ;; esac
    [ "$(profile_field "$f" name)" = "$name" ] || fail "${f##*/} is not named $name: '$(profile_field "$f" name)'"
    [ -n "$(profile_field "$f" description)" ] || fail "${f##*/} has no description, so the Agent tool cannot list it"
    profile_tools_are "$f" 'Read, Bash, Edit, Write'
  done
}

# The rules that every review prompt used to repeat are in the profiles, so a
# prompt can leave them out. They send the reviewer to the docs through both
# READMEs' indexes, to the files under `guide/` and under `herdr/guide/`: the
# first is looked for with its backticks, since `herdr/guide/` holds guide/.
case_review_profiles_carry_the_review_rules() {
  local f want
  for f in $REVIEW_PROFILES; do
    for want in '~/.config/ocnus/.env' LINEAR_API_KEY api.linear.app herdr-app 'mktemp -d' \
        OCNUS_HOME '~/Dev/ocnus' 'bash 3.2' subagents CLAUDE.md README.md herdr/README.md herdr/guide/ '`guide/`'; do
      grep -qF -- "$want" "$f" || fail "${f##*/} does not mention $want"
    done
  done
  for want in Critical Important Minor verdict; do
    grep -qF -- "$want" "$ROOT/.claude/profiles/ocnus-reviewer.md" || fail "ocnus-reviewer.md does not mention $want"
  done
  for want in fix-now fix-later skip refute; do
    grep -qF -- "$want" "$ROOT/.claude/profiles/ocnus-verifier.md" || fail "ocnus-verifier.md does not mention $want"
  done
}

# The write-up profile has only the tools a write-up uses, and the Linear
# server its session is given is the only one it has.
case_write_up_profile_has_only_its_tools() {
  local f=$REPO/agents/ocnus-write-up.md mcp=$REPO/agents/linear-mcp.json
  [ -f "$f" ] || { fail "there is no agents/ocnus-write-up.md"; return; }
  [ "$(profile_field "$f" name)" = ocnus-write-up ] || fail "the write-up profile is not named ocnus-write-up"
  profile_tools_are "$f" 'Bash, Read, Skill, mcp__linear-server__get_issue, mcp__linear-server__list_comments, mcp__linear-server__list_issues, mcp__linear-server__save_issue'
  jq -e '.mcpServers | keys == ["linear-server"]' "$mcp" >/dev/null 2>&1 ||
    fail "agents/linear-mcp.json does not parse, or names other servers than linear-server: $(cat "$mcp" 2>&1)"
  jq -e '.mcpServers["linear-server"] | .type == "http" and .url == "https://mcp.linear.app/mcp"' "$mcp" >/dev/null 2>&1 ||
    fail "agents/linear-mcp.json does not give Linear's own server: $(cat "$mcp" 2>&1)"
}

# The build profile has only the tools a build and a review use.
case_build_profile_has_only_its_tools() {
  local f=$REPO/agents/ocnus-build.md
  [ -f "$f" ] || { fail "there is no agents/ocnus-build.md"; return; }
  [ "$(profile_field "$f" name)" = ocnus-build ] || fail "the build profile is not named ocnus-build"
  profile_tools_are "$f" 'Bash, Read, Edit, Write, Skill, mcp__linear-server__get_issue, mcp__linear-server__list_comments, mcp__linear-server__save_issue'
}

# The write-up, the build and the research say Opus, though --model= beats it: the settings
# file picks each profile's model and effort (settings.sh). No source sets an
# effort, and the reviewer's and verifier's set no model either, since
# ocnus writes both into the file it makes of each.
case_every_profile_runs_on_opus() {
  local f
  for f in $(factory_profiles); do
    [ -f "$f" ] || { fail "there is no $f"; continue; }
    [ "$(profile_field "$f" model)" = opus ] || fail "${f##*/} does not say model: opus"
  done
  for f in $REVIEW_PROFILES; do
    [ -f "$f" ] || { fail "there is no $f"; continue; }
    [ -z "$(profile_field "$f" model)" ] || fail "${f##*/} sets a model, which ocnus writes"
  done
  for f in $REVIEW_PROFILES $(factory_profiles); do
    [ -z "$(profile_field "$f" effort)" ] || fail "${f##*/} sets an effort"
  done
}

# The card skills and the factory's profiles ship to everyone who installs
# ocnus, so they name no one. They say "the human".
case_no_skill_or_profile_names_a_person() {
  local s f
  for f in $(for s in $CARD_SKILL_NAMES; do printf '%s\n' "$REPO/skills/$s/SKILL.md"; done) $(factory_profiles); do
    ! grep -qw 'John' "$f" || fail "${f#"$REPO"/} names John; say 'the human'"
  done
}

# --- research ---------------------------------------------------------------

# The research skill's text.
research_skill() { cat "$REPO/skills/sdlc-research/SKILL.md" 2>/dev/null; }

# The research profile has only the tools a research card's agent uses: it
# reads the space's repos and the web, and writes on the card alone, so it
# has no Edit or Write. Its Linear tools are the write-up profile's.
case_research_profile_has_only_its_tools() {
  local f=$REPO/agents/ocnus-research.md
  [ -f "$f" ] || { fail "there is no agents/ocnus-research.md"; return; }
  [ "$(profile_field "$f" name)" = ocnus-research ] || fail "the research profile is not named ocnus-research"
  [ -n "$(profile_field "$f" description)" ] || fail "the research profile has no description, so it cannot be listed"
  profile_tools_are "$f" 'Bash, Read, Skill, WebSearch, WebFetch, mcp__linear-server__get_issue, mcp__linear-server__list_comments, mcp__linear-server__list_issues, mcp__linear-server__save_issue'
}

# The research agent's first message names the card, the space and
# sdlc-research, and none of the other steps' skills, and drives the step by
# its hand-offs as the write-up's does: it waits on needs-human, records the
# human's answer, stops at failed, and ends at done with merged next. It
# starts no task.
case_task_research_prompt_drives_the_research() {
  local prompt=$REPO/prompts/task-research.md want s
  [ -f "$prompt" ] || { fail "there is no prompts/task-research.md"; return; }
  for want in 'Linear card {card}' '`{space}`' 'the sdlc-research skill' 'ocnus task handoff {space} {card}' \
      '`done`' '`needs-human`' '`failed`' 'record my answer' 'next: merged' \
      "Don't hand a step to a subagent"; do
    grep -qF -- "$want" "$prompt" || fail "the task-research prompt does not say: $want"
  done
  for s in $CARD_SKILL_NAMES; do
    [ "$s" = sdlc-research ] || ! grep -qF "$s" "$prompt" || fail "the task-research prompt names $s"
  done
  ! grep -qF 'ocnus task start' "$prompt" || fail "the task-research prompt starts a task"
}

# The research step reads and searches, and runs code only in the
# worktrees of the card's task, never in a repo's own checkout. It changes
# nothing else in the space, leaves each worktree on no branch, commits
# nothing, pushes nothing and opens no pull request. Its profile has no Edit
# or Write tool, and says the same. Lines are joined, so a sentence a line
# break splits is still found.
case_research_runs_code_only_in_its_task() {
  local text profile want
  text=$(research_skill | tr '\n' ' ')
  [ -n "$text" ] || { fail "there is no skills/sdlc-research/SKILL.md"; return; }
  for want in "Run code only in the card's task" 'a worktree of each of the space'"'"'s repos, detached there' \
      "Never run code in a repo's own checkout" 'the way the repo'"'"'s docs say' \
      'Change nothing in the space but the task' 'leave each worktree on no branch' 'no Edit or Write tool' \
      'Commit nothing' 'Push nothing and open no pull request' 'WebSearch' 'WebFetch' 'ocnus linear read <card ID>'; do
    case $text in *"$want"*) ;; *) fail "sdlc-research does not say: $want" ;; esac
  done
  case $(printf '%s' "$text" | tr '[:upper:]' '[:lower:]') in
    *'run no code'* | *'runs no code'*) fail "sdlc-research still says it runs no code" ;;
  esac
  profile=$(tr '\n' ' ' < "$REPO/agents/ocnus-research.md")
  for want in "only in the worktrees of the card's task, never in a repo's own checkout" 'no Edit or Write tool'; do
    case $profile in *"$want"*) ;; *) fail "the research profile does not say: $want" ;; esac
  done
  case $(printf '%s' "$profile" | tr '[:upper:]' '[:lower:]') in
    *'run no code'*) fail "the research profile still says it runs no code" ;;
  esac
}

# It writes each of its three sections with the command, below the card's
# description: the Question, with what would count as an answer, the
# Findings, which open with the answer or say that none was found and what
# was tried, and the Notes, the raw material the Findings rest on.
case_research_writes_its_sections_with_the_command() {
  local text section want
  text=$(research_skill)
  [ -n "$text" ] || { fail "there is no skills/sdlc-research/SKILL.md"; return; }
  for section in Question Findings Notes; do
    case $text in
      *"ocnus linear section <card ID> $section <<'EOF'"*) ;;
      *) fail "sdlc-research does not show the command that writes the $section" ;;
    esac
  done
  for want in '**An answer would:**' 'open with the answer' '**Answer:**' 'no answer was found' 'what you tried' \
      'raw material' 'left as it is'; do
    case $text in *"$want"*) ;; *) fail "sdlc-research does not say: $want" ;; esac
  done
}

# Below the answer, the Findings propose the cards to build from it, under a
# heading of their own, each numbered, with a title and what to change and
# why, enough to write the card up from, or say that they propose none, and
# why.
case_research_proposes_cards_in_its_findings() {
  local text want
  text=$(research_skill)
  [ -n "$text" ] || { fail "there is no skills/sdlc-research/SKILL.md"; return; }
  for want in '### Proposed cards' '1. **<title>**: <what to change>. <why>.' 'a title' 'what to change' 'why' \
      'numbered' 'write the card up from' 'No cards proposed'; do
    case $text in *"$want"*) ;; *) fail "sdlc-research does not say: $want" ;; esac
  done
}

# It always stops once, even when the Findings propose no card, with a
# question task asks lists: which of the cards they propose to make, all of
# them, some of them, by number, or none, or whether to look further, and
# with none proposed, whether to close the card or look further. Looking
# further writes each section again in its place, with --replace, and asks
# again.
case_research_always_asks_once() {
  local text want
  text=$(research_skill)
  [ -n "$text" ] || { fail "there is no skills/sdlc-research/SKILL.md"; return; }
  case $text in
    *"ocnus task handoff <space> <card ID> <<'EOF'"$'\n'"step: research"$'\n'"status: needs-human"$'\n'*) ;;
    *) fail "sdlc-research does not show the needs-human block it stops with" ;;
  esac
  for want in 'Always stop once' 'even when the Findings propose no card' \
      'question: Which of the cards the Findings on <card ID> propose should I make before I close the card' \
      'options: make all of them | make some of them, by number | make none of them | look further' \
      'options: close it | look further' 'ask again' "ocnus linear section <card ID> Findings --replace <<'EOF'"; do
    case $text in *"$want"*) ;; *) fail "sdlc-research does not say: $want" ;; esac
  done
}

# Once the human has chosen, it makes the cards they approved, and only
# those, with linear new, each in the Backlog of the card's team and related
# to the card, and never one an earlier session made. Then it writes the
# Findings again, naming each card made by its ID, and saying of the rest
# that they were not made. A card made but not related is never made again.
# Its profile says it makes the cards the human approves too.
case_research_makes_only_the_approved_cards() {
  local text want row profile
  text=$(research_skill)
  [ -n "$text" ] || { fail "there is no skills/sdlc-research/SKILL.md"; return; }
  for want in "ocnus linear new <space> --team <the card's team> --related <card ID> '<title>' <<'EOF'" \
      'Make each card the human approved, and only those' 'make no card but those the human approves' \
      'never make one of those again' '1. **ABC-130 <title>**:' 'not made' \
      "ocnus linear section <card ID> Findings --replace <<'EOF'"; do
    case $text in *"$want"*) ;; *) fail "sdlc-research does not say: $want" ;; esac
  done
  case $text in *'Make no card, and leave'*) fail "sdlc-research still says it makes no card" ;; esac
  row=$(grep -E '^\| `ocnus linear new` says it made the card' "$REPO/skills/sdlc-research/SKILL.md")
  [ -n "$row" ] || { fail "sdlc-research has no row for a card made but not related to the card"; return; }
  case $row in
    *"Don't make it again"*'related'*'`flags`'*) ;;
    *) fail "sdlc-research's row for a card made but not related does not say what to do: $row" ;;
  esac
  profile=$(tr '\n' ' ' < "$REPO/agents/ocnus-research.md")
  case $profile in *'make the cards the human approves'*) ;; *) fail "the research profile does not say it makes the cards the human approves" ;; esac
}

# Once the human closes the card, the step hands off done with merged next,
# where a card ends, which moves the card to Done and puts its session away.
case_research_closes_the_card_with_merged_next() {
  local text
  text=$(research_skill)
  [ -n "$text" ] || { fail "there is no skills/sdlc-research/SKILL.md"; return; }
  case $text in
    *"ocnus task handoff <space> <card ID> <<'EOF'"$'\n'"step: research"$'\n'"status: done"$'\n'"next: merged"$'\n'*) ;;
    *) fail "sdlc-research does not show the done block with next: merged" ;;
  esac
  case $text in *'Done in Linear'*'tab closes'*) ;; *) fail "sdlc-research does not say the card goes to Done and its tab closes" ;; esac
}

# The write-up's first skill stops on a card typed research, which task new
# writes up only when it could not read the card's type in Linear.
case_define_stops_on_a_research_card() {
  local row
  row=$(grep -E '^\| The card is typed `research`' "$REPO/skills/sdlc-define/SKILL.md")
  [ -n "$row" ] || { fail "sdlc-define has no row for a card typed research"; return; }
  case $row in *'`failed`'*) ;; *) fail "sdlc-define does not stop with failed on a research card: $row" ;; esac
  case $row in *'ocnus task new'*) ;; *) fail "sdlc-define does not say to start a research card with task new: $row" ;; esac
}

# When the human says at define, plan or breakdown that the card is done, as
# when other cards have built what it asks, the step ends the card there.
# Each of the three write-up skills has the same row in If something goes
# wrong: it hands off done with next: merged, says everything in that turn
# and runs nothing after, and tells the human why when ocnus says the card
# was not moved. Both prompts that drive define, plan and breakdown,
# task-new.md and, for a quick card that takes the full write-up,
# task-quick.md, say in their done bullet that merged ends the run there.
# Before this change no skill said how to end a card closed during its
# write-up, and an agent recorded failed.
case_write_up_skills_close_the_card_with_merged_next() {
  local s p row first='' line want
  for s in sdlc-define sdlc-plan sdlc-breakdown; do
    row=$(awk '/^## / { table = ($0 == "## If something goes wrong") } table && /^\| The human says the card is done/' \
      "$REPO/skills/$s/SKILL.md")
    [ -n "$row" ] || { fail "$s's If something goes wrong has no row for a card the human says is done"; continue; }
    for want in 'hand off as `done` with `next: merged`' 'moves it to Done in Linear' \
        'puts this session away once your turn ends' 'say everything in that turn and run nothing after it' \
        'When ocnus says the card was not moved, tell the human, with why'; do
      case $row in *"$want"*) ;; *) fail "$s's row for a card the human says is done does not say: $want" ;; esac
    done
    [ -z "$first" ] || [ "$row" = "$first" ] ||
      fail "$s's row for a card the human says is done is not sdlc-define's: $row"
    first=${first:-$row}
  done
  for p in task-new task-quick; do
    line=$(grep -E '^- `done`:' "$REPO/prompts/$p.md")
    [ -n "$line" ] || { fail "prompts/$p.md has no done bullet"; continue; }
    case $line in
      *'`merged` means I have closed the card'*'puts this session away once your turn ends'*'run nothing after it'*) ;;
      *) fail "prompts/$p.md's done bullet does not say that merged ends the run there: $line" ;;
    esac
  done
}

# When the human says at define, plan, breakdown or research to cancel the
# card, the step ends it with closed: canceled, which moves it to Canceled,
# never to Done. The three write-up skills' row for a card the human closes
# covers a cancel too, with closed: done for done; sdlc-research's section 5
# has a bullet for a cancel, and section 7's block has the closed line, after
# the summary, as task handoff prints it back. The done bullet of each prompt
# that drives one of those steps says a cancel ends at Canceled. Before this
# change no skill said how to cancel a card, and each said it went to Done.
case_skills_cancel_the_card_with_closed_canceled() {
  local s p row bullet block line want text
  for s in sdlc-define sdlc-plan sdlc-breakdown; do
    row=$(awk '/^## / { table = ($0 == "## If something goes wrong") } table && /^\| The human says the card is done/' \
      "$REPO/skills/$s/SKILL.md")
    [ -n "$row" ] || { fail "$s's If something goes wrong has no row for a card the human closes"; continue; }
    for want in '| The human says the card is done, as when other cards have built what it asks, or says to cancel it |' \
        '`closed: done` when they said the card is done' '`closed: canceled` when they said to cancel it' \
        "for \`closed: canceled\` to its team's first canceled status, never to Done"; do
      case $row in *"$want"*) ;; *) fail "$s's row for a card the human closes does not say: $want" ;; esac
    done
  done
  text=$(research_skill)
  [ -n "$text" ] || { fail "there is no skills/sdlc-research/SKILL.md"; return; }
  bullet=$(printf '%s\n' "$text" | grep -E '^- \*\*They say to cancel the card\*\*')
  [ -n "$bullet" ] || fail "sdlc-research's section 5 has no bullet for a card the human says to cancel"
  for want in 'Make no card' 'hand off as `done` with the line `closed: canceled`' 'Canceled in Linear, never to Done'; do
    case $bullet in *"$want"*) ;; *) fail "sdlc-research's bullet for a cancel does not say: $want" ;; esac
  done
  block=$(printf '%s\n' "$text" | awk '/^## 7\./ { on = 1 } on && /^## The handoff block/ { exit } on')
  case $block in
    *$'next: merged\nsummary: '*$'\nclosed: <done, or canceled when the human said to cancel the card>\nEOF'*) ;;
    *) fail "sdlc-research's section 7 block has no closed line after its summary: $block" ;;
  esac
  case $block in
    *"with \`closed: canceled\` to its team's first canceled status, never to Done"*) ;;
    *) fail "sdlc-research's section 7 does not say a cancel moves the card to Canceled, never to Done" ;;
  esac
  for p in task-new task-quick task-research; do
    line=$(grep -E '^- `done`:' "$REPO/prompts/$p.md")
    case $line in
      *'ocnus moves the card to Done, or to Canceled when I said to cancel it,'*) ;;
      *) fail "prompts/$p.md's done bullet does not say a cancel moves the card to Canceled: $line" ;;
    esac
  done
}

# --- a quick card -----------------------------------------------------------

# The quick skill's text.
quick_skill() { cat "$REPO/skills/sdlc-quick/SKILL.md" 2>/dev/null; }

# What each section sdlc-quick writes with the command holds, in the order
# the skill shows them, a line each: for a Specification, its Why lines,
# Done when items and Out of scope lines; for a Plan, its Changes lines and
# Tests lines.
quick_sections() {
  quick_skill | awk '
    /^ocnus linear section .* (Specification|Plan) <</ {
      sec = ($0 ~ / Specification <</) ? "Specification" : "Plan"
      why = items = out = changes = tests = 0; part = ""; next
    }
    sec != "" && /^EOF$/ {
      if (sec == "Specification") print sec, "why=" why, "items=" items, "out=" out
      else print sec, "changes=" changes, "tests=" tests
      sec = ""; next
    }
    sec == "Specification" && /^\*\*Why:\*\*/ { why++ }
    sec == "Specification" && /^- \[ \] / { items++ }
    sec == "Specification" && /^\*\*Out of scope:\*\*/ { out++ }
    sec == "Plan" && /^\*\*Changes:\*\*/ { part = "changes"; next }
    sec == "Plan" && /^\*\*Tests:\*\*/ { part = "tests"; next }
    sec == "Plan" && part == "changes" && /^[-*] / { changes++ }
    sec == "Plan" && part == "tests" && /^[0-9]+\. / { tests++ }'
}

# sdlc-quick takes the quick path only for a card that passes the five quick
# tests, which it names in order, and a test it cannot tell passes fails. It
# sets the type with the command and writes the short Specification and Plan
# with it, below the description, as define and plan write theirs: one line
# of Why, one or two Done when items and no Out of scope, then one Changes
# line and one Tests line, in its template and in its example alike.
case_quick_writes_short_sections_for_a_card_that_passes_the_five_tests() {
  local text want sections line
  text=$(quick_skill)
  [ -n "$text" ] || { fail "there is no skills/sdlc-quick/SKILL.md"; return; }
  for want in 'passes all five quick tests' '1. **One repo.** The change is in one of the space'"'"'s repos.' \
      '2. **Nothing new.** It adds no command, setting or schema.' \
      '3. **Two items at most.** One or two Done when items say what is wanted.' \
      '4. **One sentence.** The change can be said in one sentence.' \
      '5. **Tested already.** The repo'"'"'s existing tests cover it, or one new test case does.' \
      "When you can't tell whether a test passes, it fails" 'ocnus linear read <card ID>' \
      'ocnus linear type <card ID> <type>' "ocnus linear section <card ID> Specification <<'EOF'" \
      "ocnus linear section <card ID> Plan <<'EOF'" 'Leave Out of scope out' \
      'Leave the original description exactly as it is'; do
    case $text in *"$want"*) ;; *) fail "sdlc-quick does not say: $want" ;; esac
  done
  sections=$(quick_sections)
  [ "$(grep -c '^Specification ' <<< "$sections")" -ge 2 ] && [ "$(grep -c '^Plan ' <<< "$sections")" -ge 2 ] ||
    fail "sdlc-quick does not show a Specification and a Plan, in its template and its example: $sections"
  while read -r line; do
    case $line in
      'Specification why=1 items='[12]' out=0' | 'Plan changes=1 tests=1') ;;
      *) fail "a section sdlc-quick shows is not short: $line" ;;
    esac
  done <<< "$sections"
}

# A quick card is one piece: sdlc-quick writes no Breakdown, slices nothing
# and records no blocker, so it runs neither command that does. No setting
# approves a quick card, so it never reads the breakdown approval and never
# writes the line that says the setting approved one.
case_quick_writes_no_breakdown_and_takes_no_settings_approval() {
  local text want
  text=$(quick_skill)
  [ -n "$text" ] || { fail "there is no skills/sdlc-quick/SKILL.md"; return; }
  for want in 'The card gets no Breakdown' 'No setting approves a quick card'; do
    case $text in *"$want"*) ;; *) fail "sdlc-quick does not say: $want" ;; esac
  done
  for want in 'ocnus linear block' 'ocnus linear slices' 'ocnus approval' 'Breakdown <<' 'approved:'; do
    case $text in *"$want"*) fail "sdlc-quick names $want" ;; esac
  done
}

# A card that fails a quick test gets the full write-up: the step hands off
# done with define next, naming the first test it fails and why, and goes on
# with sdlc-define in the same session.
case_quick_hands_a_card_that_fails_a_test_on_to_define() {
  local text want
  text=$(quick_skill)
  [ -n "$text" ] || { fail "there is no skills/sdlc-quick/SKILL.md"; return; }
  case $text in
    *"ocnus task handoff <space> <card ID> <<'EOF'"$'\n'"step: quick"$'\n'"status: done"$'\n'"next: define"$'\n'"summary: <card ID> fails the quick test <the test, in a few words>: <why>. It gets the full write-up."$'\n'"EOF"*) ;;
    *) fail "sdlc-quick does not show the block that hands a card failing a test on to define, naming the test" ;;
  esac
  for want in 'saying which test it fails and why' 'Name the first it fails' \
      'go straight on with the full write-up in this session' 'the `sdlc-define` skill, then `sdlc-plan` and `sdlc-breakdown`'; do
    case $(tr '\n' ' ' <<< "$text") in *"$want"*) ;; *) fail "sdlc-quick does not say: $want" ;; esac
  done
}

# It asks the human one question, an approval, with three answers, and its
# options line is the only one it shows but the shared block's. Approve and
# start hands on to start, the full write-up to define, and a change rewrites
# a section in its place, applies the tests again and asks again.
case_quick_asks_the_human_once_with_three_answers() {
  local text row want
  text=$(quick_skill)
  [ -n "$text" ] || { fail "there is no skills/sdlc-quick/SKILL.md"; return; }
  case $text in
    *"ocnus task handoff <space> <card ID> <<'EOF'"$'\n'"step: quick"$'\n'"status: needs-human"$'\n'*$'\n'"question: Approve <card ID> on the quick path, and start its build phase?"$'\n'"options: approve and start | take the full write-up instead | change something"$'\n'"EOF"*) ;;
    *) fail "sdlc-quick does not show the needs-human block it asks with" ;;
  esac
  [ "$(grep '^options: ' <<< "$text" | grep -v '^options: <')" = 'options: approve and start | take the full write-up instead | change something' ] ||
    fail "sdlc-quick shows other options: $(grep '^options: ' <<< "$text")"
  case $text in
    *"step: quick"$'\n'"status: done"$'\n'"next: start"$'\n'"summary: Approved by the human on the quick path."*) ;;
    *) fail "sdlc-quick does not show the block that hands an approved card on to start" ;;
  esac
  case $text in
    *"step: quick"$'\n'"status: done"$'\n'"next: define"$'\n'"summary: The human took the full write-up instead of the quick path."*) ;;
    *) fail "sdlc-quick does not show the block that hands the card on to the full write-up" ;;
  esac
  row=$(grep -E '^\| Approve and start \|' <<< "$text")
  case $row in *'`next: start`'*) ;; *) fail "approving does not hand on to start: $row" ;; esac
  row=$(grep -E '^\| Take the full write-up instead \|' <<< "$text")
  case $row in *'`next: define`'*) ;; *) fail "the full write-up does not hand on to define: $row" ;; esac
  row=$(grep -E '^\| Change something \|' <<< "$text")
  for want in '`--replace`' 'apply the quick tests again' 'ask again' '`next: define`'; do
    case $row in *"$want"*) ;; *) fail "a change does not say: $want: $row" ;; esac
  done
  case $row in *'apply the quick tests again'*'ask again'*) ;; *) fail "a change is not followed by the question again: $row" ;; esac
}

# The full write-up that follows the quick step replaces the short sections
# it wrote, without asking: define the Specification and plan the Plan, each
# with --replace.
case_define_and_plan_replace_the_quick_sections() {
  local skill text
  for skill in sdlc-define sdlc-plan; do
    text=$(tr '\n' ' ' < "$REPO/skills/$skill/SKILL.md")
    case $text in
      *'this session wrote with the `sdlc-quick` skill'*'is replaced the same way, with `--replace`, without asking'*) ;;
      *) fail "$skill does not replace the section sdlc-quick wrote, with --replace, without asking" ;;
    esac
  done
}

# The quick path's first message names the card, the space and sdlc-quick,
# before any other skill, and drives the step by its hand-offs as the
# write-up's does. Approved, the agent runs task start; taken to the full
# write-up, it goes on with sdlc-define. It names none of the build phase's
# skills, and says no setting approves a quick card.
case_task_quick_prompt_drives_the_quick_path() {
  local prompt=$REPO/prompts/task-quick.md want s
  [ -f "$prompt" ] || { fail "there is no prompts/task-quick.md"; return; }
  for want in 'Linear card {card} on the quick path' '`{space}`' 'Start with the sdlc-quick skill' \
      'ocnus task handoff {space} {card}' '`done`' '`needs-human`' '`failed`' 'record my answer' \
      "Don't hand a step to a subagent" 'When sdlc-quick hands off with `next: start`, I have approved the card' \
      '    ocnus task start {space} {card}' 'Run it yourself, once' \
      'When sdlc-quick hands off with `next: define`' 'go on with sdlc-define, then sdlc-plan and sdlc-breakdown' \
      'No setting approves a quick card'; do
    grep -qF -- "$want" "$prompt" || fail "the task-quick prompt does not say: $want"
  done
  [ "$(grep -o 'sdlc-[a-z]*' "$prompt" | head -n 1)" = sdlc-quick ] || fail "the task-quick prompt names another skill first"
  for s in sdlc-refresh sdlc-build sdlc-review sdlc-pr sdlc-research; do
    ! grep -qF "$s" "$prompt" || fail "the task-quick prompt names $s"
  done
}

# The five quick tests as the skill $1 lists them, a line each: its numbered
# lines that open with a test's name in bold.
quick_tests_of() { grep -E '^[1-5]\. \*\*[^*]+\.\*\* ' "$REPO/skills/$1/SKILL.md" 2>/dev/null; }

# What sdlc-define says before it sets the type, on one line: its Before you
# write anything section, down to the heading of Set the type.
define_before_the_type() {
  sed -n '/^## Before you write anything$/,/^## 1\. Set the type$/p' "$REPO/skills/sdlc-define/SKILL.md" 2>/dev/null | tr '\n' ' '
}

# sdlc-define offers the quick path on a card started without --quick. A card
# looks quick by the five quick tests, which it lists as sdlc-quick does, word
# for word, and judges from the card's text and the space's doc, reading no
# code: a test left in doubt is not passed. It hands such a card on to the
# quick step with next: quick, in a block it shows, whose summary says why
# the card looks quick, before it sets the type, so in Before you write
# anything, and changes nothing on the card. The human's one question is then
# the quick step's, whatever the breakdown approval says: sdlc-quick gives
# the short sections with it, in its message, and its three answers are the
# ones case_quick_asks_the_human_once_with_three_answers pins. The first
# message of task new says what quick is, that sdlc-quick always asks the
# human, and to run task start once it hands off with next: start.
case_define_hands_a_card_that_looks_quick_on_to_the_quick_step() {
  local skill=$REPO/skills/sdlc-define/SKILL.md prompt=$REPO/prompts/task-new.md text before tests want
  [ -f "$skill" ] || { fail "there is no skills/sdlc-define/SKILL.md"; return; }
  text=$(cat "$skill")
  tests=$(quick_tests_of sdlc-quick)
  [ "$(grep -c '' <<< "$tests")" = 5 ] || { fail "sdlc-quick does not list its five quick tests, a numbered line each: $tests"; return; }
  [ "$(quick_tests_of sdlc-define)" = "$tests" ] ||
    fail "sdlc-define does not name the five quick tests as sdlc-quick lists them: $(quick_tests_of sdlc-define)"
  case $text in
    *"ocnus task handoff <space> <card ID> <<'EOF'"$'\n'"step: define"$'\n'"status: done"$'\n'"next: quick"$'\n'"summary: <card ID> looks quick: <why, by the five quick tests>. It goes on to the quick path."$'\n'"EOF"*) ;;
    *) fail "sdlc-define does not show the block that hands a card that looks quick on to the quick step, saying why it looks quick" ;;
  esac
  [ "$(grep -c '^next: quick$' "$skill")" = 1 ] || fail "sdlc-define shows next: quick $(grep -c '^next: quick$' "$skill") times, not once"
  before=$(define_before_the_type)
  for want in 'step: define status: done next: quick' 'See whether the card looks quick' \
      "The one question the human answers is then the quick step's: it carries the short sections, and their approval there both takes the quick path and approves the card" \
      'A card looks quick when it passes all five quick tests' \
      "Judge them from what you have read by now, the card's text and the space's doc, and read no code for it" \
      'the quick step reads the code and applies the tests again' \
      'When what you have read leaves a test in doubt, the card does not look quick' \
      'Hand a card that looks quick on before you set its type, and change nothing on the card' \
      'The step that follows is the quick step: go straight on with the `sdlc-quick` skill, in this session' \
      'It always asks the human to approve the card, whatever the breakdown approval says: no setting approves a quick card'; do
    case $before in *"$want"*) ;; *) fail "sdlc-define does not say, before it sets the type: $want" ;; esac
  done
  for want in 'Give the human what they approve from, without opening Linear: the type, the Specification and the Plan, as they are on the card' \
      'end your message with the sections and, below them, the block the command printed'; do
    case $(quick_skill) in *"$want"*) ;; *) fail "sdlc-quick does not say, of the question it asks: $want" ;; esac
  done
  for want in '`quick` is the sdlc-quick skill, which always asks me to approve the card itself' \
      'sdlc-define hands a card that looks small enough on to the quick path, with `next: quick`' \
      'No setting approves a quick card: sdlc-quick always asks me, and waits for my answer, whatever the breakdown approval says' \
      'When sdlc-quick hands off with `next: start`, I have approved the card: run `ocnus task start {space} {card}` yourself, once, as soon as that hand-off is recorded'; do
    grep -qF -- "$want" "$prompt" || fail "the task-new prompt does not say: $want"
  done
}

# Define offers the quick path once, and only on a card with nothing written
# up yet. In a session that has run sdlc-quick the quick path has ended for
# the card, because the quick step refused it or the human took the full
# write-up instead, so define hands nothing on and writes the card up as it
# does without the offer. So does it for a card that does not look quick, and
# for one with a section already, which the quick step would refuse. The
# first message of task new says to go on with sdlc-define, which writes the
# card up in full, once sdlc-quick hands off with next: define.
case_define_offers_the_quick_path_once() {
  local prompt=$REPO/prompts/task-new.md before want
  before=$(define_before_the_type)
  [ -n "$before" ] || { fail "sdlc-define has no Before you write anything section above Set the type"; return; }
  for want in 'Offer the quick path once, and only on a card that has nothing written up yet' \
      '**The card has a Specification, a Plan or a Breakdown section.** It was written up before, and the quick step refuses such a card. Hand nothing on.' \
      '**This session has run the `sdlc-quick` skill.** The quick path has ended for the card: the quick step refused it, or the human took the full write-up instead.' \
      'Hand nothing on in a session that has run the `sdlc-quick` skill: define the card as the sections below say, without offering the quick path again' \
      'the card does not look quick: define it as the sections below say'; do
    case $before in *"$want"*) ;; *) fail "sdlc-define does not say, before it sets the type: $want" ;; esac
  done
  grep -qF -- 'When sdlc-quick hands off with `next: define`, the card gets the full write-up instead: go on with sdlc-define, which writes the card up in full without offering the quick path again' "$prompt" ||
    fail "the task-new prompt does not say to go on with sdlc-define, which writes the card up in full, after sdlc-quick's next: define"
}

# sdlc-build's part on a quick card that outgrows its Plan: from its heading
# to the heading of section 3.
build_quick_part() {
  sed -n '/^### A quick card that outgrows its Plan$/,/^## 3\. Run the tests$/p' "$REPO/skills/sdlc-build/SKILL.md" 2>/dev/null
}

# On a quick card, the build step never grows the change on its own. Stay
# inside the Plan names the rule, and its part tells a quick card by its log,
# the latest done, then start row being the quick step's. When the change
# needs more than the Plan's Changes and Tests lines say, it stops before it
# makes any change they don't cover and asks the human, in a block it shows,
# whose options are carry on and write it up fully, the one it recommends
# first, and the only options line the skill shows but the shared block's.
# It grows nothing before the answer: the question comes before either
# answer's part, and it waits and records the answer first. Carry on builds
# the larger change in the same task.
case_build_stops_and_asks_on_a_quick_card_that_outgrows_its_plan() {
  local skill=$REPO/skills/sdlc-build/SKILL.md part flat want
  part=$(build_quick_part)
  [ -n "$part" ] || { fail "sdlc-build has no part on a quick card that outgrows its Plan, in section 2"; return; }
  case $(build_section 2) in
    *"### A quick card that outgrows its Plan"*) ;;
    *) fail "the part on a quick card is not in section 2, Build what the Plan says" ;;
  esac
  grep -qF -- "- **A quick card's change outgrows its Plan.** On a quick card, never grow the change on your own: stop and ask the human" "$skill" ||
    fail "Stay inside the Plan does not name the quick card's rule"
  flat=$(tr '\n' ' ' <<< "$part")
  for want in 'Tell one by its log: in `ocnus task log <space> <card ID>`, the card'"'"'s latest row that is `done, then start` is the `quick` step'"'"'s' \
      'A card whose latest such row is `breakdown`'"'"'s is not a quick card' \
      'the change may turn out to need more than those lines say' 'Never grow the change on your own' \
      "Stop as soon as you see it, before you make any change the Plan's lines don't cover, and ask the human" \
      'Put the answer you recommend first in `options`' 'Wait for their answer, and record it first' \
      '**They say to carry on.** Build the larger change in this task'; do
    case $flat in *"$want"*) ;; *) fail "sdlc-build does not say, of a quick card that outgrows its Plan: $want" ;; esac
  done
  case $part in
    *"ocnus task handoff <space> <card ID> <<'EOF'"$'\n'"step: build"$'\n'"status: needs-human"$'\n'*$'\n'"question: <card ID> needs more than its quick Plan says: <what more, in a few words>. Carry on in this task, or write the card up fully?"$'\n'"options: carry on | write it up fully"$'\n'"EOF"*) ;;
    *) fail "sdlc-build does not show the needs-human block it asks with on a quick card" ;;
  esac
  [ "$(grep '^options: ' "$skill" | grep -v '^options: <')" = 'options: carry on | write it up fully' ] ||
    fail "sdlc-build shows other options: $(grep '^options: ' "$skill")"
  case $flat in
    *'options: carry on | write it up fully'*'Wait for their answer, and record it first'*'**They say to carry on.**'*'**They say to write it up fully.**'*) ;;
    *) fail "sdlc-build does not ask, then wait for the answer, before either answer's part" ;;
  esac
}

# Write it up fully hands the card back for the full write-up: the build step
# commits nothing more and pushes nothing, records build done with define
# next, in a block it shows once, which the command takes only for a quick
# card, and then runs ocnus task new on the card, with no --quick. It passes
# on what that printed, says this task is thrown away once the turn ends, and
# runs no other skill. When task new stops, it records nothing again and
# removes nothing itself. The build's first message says to run no other
# skill after next: define, since sdlc-build has run task new by then, and
# that the session is put away once the turn ends.
case_build_hands_a_quick_card_back_for_the_full_write_up() {
  local skill=$REPO/skills/sdlc-build/SKILL.md prompt=$REPO/prompts/task-build.md part flat want row
  part=$(build_quick_part)
  [ -n "$part" ] || { fail "sdlc-build has no part on a quick card that outgrows its Plan, in section 2"; return; }
  flat=$(tr '\n' ' ' <<< "$part")
  case $part in
    *"ocnus task handoff <space> <card ID> <<'EOF'"$'\n'"step: build"$'\n'"status: done"$'\n'"next: define"$'\n'"summary: <card ID> needs more than its quick Plan says: <what more>. The human chose the full write-up, so this task is thrown away with what was built in it."$'\n'"EOF"*) ;;
    *) fail "sdlc-build does not show the block that hands a quick card back for the full write-up" ;;
  esac
  [ "$(grep -c '^next: define$' "$skill")" = 1 ] || fail "sdlc-build shows next: define $(grep -c '^next: define$' "$skill") times, not once"
  for want in '**They say to write it up fully.** The card gets the full write-up, in a new write-up tab, and this task is thrown away' \
      'So commit nothing more and push nothing, and record the hand-off, with define next' \
      'The command records it only for a quick card' \
      'Then run `ocnus task new <space> <card ID>` yourself, once, with no `--quick`' \
      'the full Specification and Plan take the place of the short ones, and the approval at the end of that write-up starts a new task' \
      "removes the task's worktrees, its branch in each repo and its folder, and closes this tab" \
      'Pass on what it printed, and tell the human that this task is thrown away once this turn ends' \
      'Run no other skill after this hand-off' \
      'When `ocnus task new` stops instead, it has opened no tab, and this task stays as it is' \
      "The hand-off is recorded, so don't record it again"; do
    case $flat in *"$want"*) ;; *) fail "sdlc-build does not say, of the full write-up: $want" ;; esac
  done
  case $flat in
    *'**They say to write it up fully.**'*'next: define'*'Then run `ocnus task new <space> <card ID>`'*) ;;
    *) fail "sdlc-build does not record the hand-off before it runs ocnus task new" ;;
  esac
  row=$(grep -F '| `ocnus task handoff` refuses the hand-off with `next: define`' "$skill")
  case $row in *'not a quick card'*'run no `ocnus task new`'*) ;; *) fail "sdlc-build does not say what to do when next: define is refused: $row" ;; esac
  row=$(grep -F '| `ocnus task new` stops after the hand-off with `next: define`' "$skill")
  case $row in *"Don't record the hand-off again"*) ;; *) fail "sdlc-build does not say what to do when task new stops: $row" ;; esac
  for want in 'sdlc-build may hand off `done` with `next: define`' 'Run no other skill after that hand-off' \
      'sdlc-build has run `ocnus task new {space} {card}` by then' 'this session is put away once your turn ends'; do
    grep -qF -- "$want" "$prompt" || fail "the task-build prompt does not say: $want"
  done
}

# The full write-up of a quick card its build step sent back replaces the
# short sections too, without asking, though another session wrote them:
# define the Specification and plan the Plan, each telling the card by its
# log, where the row just before the run's start is build done, then define.
# Define offers no quick path then: it hands nothing on for such a card.
case_define_and_plan_replace_the_quick_sections_of_a_card_sent_back() {
  local skill text before
  for skill in sdlc-define sdlc-plan; do
    text=$(tr '\n' ' ' < "$REPO/skills/$skill/SKILL.md")
    case $text in
      *'is replaced the same way, with `--replace`, without asking. So is the short '*' of a quick card that its build step sent back for the full write-up: run `ocnus task log <space> <card ID>`, and when the row just before this run'"'"'s start, the last `new` row, is `build` `done, then define`'*) ;;
      *) fail "$skill does not replace, without asking, the short section of a quick card its build step sent back, told by its log" ;;
    esac
  done
  before=$(define_before_the_type)
  case $before in
    *'Offer the quick path once'*"**The card's build step sent it back for the full write-up.** In \`ocnus task log <space> <card ID>\`, the row just before this run's start, the last \`new\` row, is \`build\` \`done, then define\`."*'Hand nothing on: define the card as the sections below say, without offering the quick path again.'*) ;;
    *) fail "sdlc-define does not say, before it sets the type, that it offers no quick path on a card its build step sent back" ;;
  esac
}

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
  printf '%s\n' "$examples" | grep -qE 'slice [0-9]+ of [0-9]+ of ' ||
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
# its build session. Its log ends with the merge, and the skill has the copy
# say on Now that the card has merged.
case_brief_in_a_copy_says_a_merged_card_has_merged() {
  local section
  section=$(copy_section)
  [ -n "$section" ] || { fail "the brief skill has no section for a copy made by \`ocnus task brief\`"; return; }
  case $section in
    *'When the log'"'"'s last row is `done, then merged`, the card'"'"'s pull requests have merged'*'**Now:** says that the card has merged'*) ;;
    *) fail "the brief skill's section for a copy does not say what Now says of a merged card: $section" ;;
  esac
}
