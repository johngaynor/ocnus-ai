# Tests for what sdlc-breakdown says: that it hands on to task start, that an
# approval, by the human or by the breakdown approval's setting, starts the
# build phase, what it tells the human when a card is not moved or task start
# holds it, the blockers it finds and records, and the release in place of
# the start for a card with the before build label.
# No agent runs here: these only read the text. Sourced by test/run.sh.

# What the skills areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/skills.sh"

# The step after breakdown is `ocnus task start`, and it has one name:
# start, the word its own row in the log uses. Breakdown hands on to it.
case_breakdown_hands_on_to_start() {
  local skill=$REPO/skills/sdlc-breakdown/SKILL.md
  grep -qx 'next: start' <<<"$(grep -A3 -F "ocnus task handoff <space> <card ID> <<'EOF'" "$skill")" ||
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
  [ "$(grep '^options: approve' "$skill")" = 'options: approve | change breakdown | change plan | change specification
options: approve | change breakdown | change plan | change specification | change research' ] ||
    fail "sdlc-breakdown has other approval options lines than the plain one and a researched card's: $(grep '^options: approve' "$skill")"
  for want in 'Go by what they mean, not by the exact words' 'An approval always starts the build phase' \
      'tell them that approving starts it, and ask again' 'stays unapproved, in Backlog' \
      '`task start` holds it by itself until every card that blocks it, or the card it was sliced from, is done'; do
    grep -qF -- "$want" "$skill" || fail "sdlc-breakdown does not say: $want"
  done
  section=$(sed -n '/^### Start the build phase/,/^## /p' "$skill")
  [ -n "$section" ] || { fail "sdlc-breakdown has no Start the build phase section"; return; }
  for want in 'each sub-issue whose `Needs:` line says `none, independent` and that is not already started, done or canceled' \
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
      'no Linear key is saved' 'Linear rejected the key' 'each sub-issue as above' "'\\''" \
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

# A sliced card's build phase starts every slice that needs no other slice of
# the card, not only the first: Start the build phase runs `task start` once
# for each open sub-issue whose `Needs:` line says it is independent, in
# order, each with its own ID, goes on to the next whatever came of the one
# before, and leaves each slice that needs another to ocnus's watch. It says
# what to tell the human of each slice, the one `task start` holds among them
# too, and the prompts that run it say to run it once for each such slice.
case_breakdown_starts_every_slice_that_needs_no_other() {
  local want
  section_says 'Start the build phase' "$(breakdown_section '### Start the build phase')" \
    'each sub-issue whose `Needs:` line says `none, independent` and that is not already started, done or canceled, one at a time, in order' \
    'each in a task and a tab of its own' \
    "Don't start a slice whose \`Needs:\` line names other slices: ocnus's watch starts it once the slices it needs are done" \
    'If every independent sub-issue is started, done or canceled already, start nothing and tell the human so.' \
    "For a sliced card, run it once for each sub-issue it takes, one after the other, with that sub-issue's ID" \
    'go on to the next one whatever came of the one before' \
    "the tab each sub-issue's start opened" \
    'the start of each slice after it finds this session already waiting to be put away' \
    'tell them what came of each sub-issue you started' \
    'waits in Todo for the cards it named while the others are built'
  ! grep -qF 'the first sub-issue' "$REPO/skills/sdlc-breakdown/SKILL.md" ||
    fail "sdlc-breakdown still starts the first sub-issue alone: $(grep -nF 'the first sub-issue' "$REPO/skills/sdlc-breakdown/SKILL.md")"
  for want in "$REPO/prompts/task-new.md" "$REPO/prompts/task-quick.md"; do
    grep -qF "once for each slice that needs no other, with that sub-issue's ID in place of {card}" "$want" ||
      fail "${want##*/} does not say to run task start once for each slice that needs no other"
    ! grep -qF "takes a sub-issue's ID in place of {card}" "$want" || fail "${want##*/} still starts one sub-issue alone"
  done
}

# At the approval of a researched card, which task new started at research,
# breakdown offers change research too, and on that answer runs sdlc-research
# again, then sdlc-define and sdlc-plan, each rewriting its section in place
# without asking, then re-checks the Breakdown and asks again. A card that was
# not researched is asked with the plain options, with no way back to
# research.
case_breakdown_sends_a_researched_card_back_to_research() {
  section_says 'Ask the human to approve' "$(breakdown_section '### Ask the human to approve')" \
    'in `ocnus task log <space> <card ID>`, its latest `new` row, the one this run started with, says `done, then research`' \
    'options: approve | change breakdown | change plan | change specification | change research' \
    'Ask any other card with the plain options above: research is chosen before a card' \
    'a card that was not researched has no research to go back to' \
    '| Change the research, on a researched card |' \
    'run the `sdlc-research` skill again, as its Sent back from the approval section says' \
    'run `sdlc-define`, then `sdlc-plan`, each rewriting its section in place, with `--replace`, from the new Approved list, without asking whether to revise' \
    're-check the Breakdown against the new Plan' \
    'The research task is still there' \
    '| Change the research, on a card that was not researched |'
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
    '`{"file":"…/settings.json","approval":{"breakdown":true,"rebuild":true}}`' \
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
# plan ask are theirs, and the setting is not theirs to read: neither names
# it, nor the command that reads it.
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
  ! grep -qiE 'ocnus approval|breakdown approval' "$define" ||
    fail "sdlc-define mentions the breakdown approval, which is breakdown's alone: $(grep -n -i -E 'ocnus approval|breakdown approval' "$define")"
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
# the summary the human approves from names it. A dependency of the whole
# card goes on each independent slice, not only the first, since every
# independent slice starts at the approval, and the approval's guide says the
# same. A blocker that cannot be recorded has a row in If something goes
# wrong, with the Linear tools as the fallback, as for the other writes.
case_breakdown_records_blockers_across_parents() {
  local skill=$REPO/skills/sdlc-breakdown/SKILL.md before order row
  ! grep -nF 'goes on its first slice' "$skill" "$ROOT/guide/tasks/approving.md" ||
    fail "a dependency of the whole card still goes on its first slice alone: $(grep -nF 'goes on its first slice' "$skill" "$ROOT/guide/tasks/approving.md")"
  grep -qF 'one the whole card needs goes on each slice that needs no other slice of the card' "$ROOT/guide/tasks/approving.md" ||
    fail "the approval's guide does not put a dependency of the whole card on each slice that needs no other"
  section_says 'Find the cards it depends on' "$(breakdown_section '### Find the cards it depends on')" \
    'ocnus task ls <space> --json' 'Its description, Specification and Plan' \
    'A dependency can be a slice of another card' 'name that slice, by its own ID, not the card it was sliced from' \
    'cards already approved and not started that need this card first' '`"type": "unstarted"`' \
    'the first of its slices whose work the other card needs' \
    'A card in Backlog is not approved yet' 'You record them once the card is approved, in part 3.'
  section_says 'Write it to the card' "$(breakdown_section '### Write it to the card')" \
    'Blocked by: <ID and title of each other card it depends on>' \
    '   - Blocked by: <ID and title of each other card this slice depends on>' \
    'A dependency of the whole card goes on each independent slice, whose `Needs:` line says `none, independent`, since each of them starts once the card is approved: a slice that needs another waits for it already.'
  section_says 'Ask the human to approve' "$(breakdown_section '### Ask the human to approve')" \
    'The other cards it depends on, by ID and title, for the card or for each slice' \
    'and the cards in Todo that need it first, which it will be recorded as blocking' \
    'When the card is sliced, go on to part 2 and part 3, then hand off. When it is one piece, go on to part 3, then hand off.' \
    "a card you can't tell whether to record as a blocker"
  section_says 'Part 3' "$(breakdown_section '## Part 3: Record the blockers')" \
    'Do this once the card is approved in this session, by the human or by the setting, whether it is one piece or sliced' \
    'ocnus linear block <card ID> <blocker ID>...' \
    'ocnus linear block <other card ID> <card ID or slice ID>' \
    'A dependency of the whole card goes on each independent slice, with a command for each, since each of them starts once the card is approved.' \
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

# Each slice in the Breakdown names the other slices of the card it needs, on
# a Needs: line beside its Blocked by: line, or says it is independent, and
# the summary the human approves from lists them. A later slice may be
# independent, and one that extends the one before it names it. Part 2 gives
# each slice's needs to `ocnus linear slices`, which blocks each slice by the
# slices it needs alone, and the parent's Breakdown keeps the lines. With the
# Linear tools, each slice is blocked the same way. The example shows it,
# with two slices that each need the first and not each other.
case_breakdown_says_which_slices_each_slice_needs() {
  local skill=$REPO/skills/sdlc-breakdown/SKILL.md row want
  section_says 'Write it to the card' "$(breakdown_section '### Write it to the card')" \
    '   - Needs: none, independent' \
    '   - Needs: <the number of each slice before it that it needs, like 1, or 1, 2>' \
    'The `Needs:` line names the slices of this card that the slice needs merged first, by their numbers' \
    'or says `none, independent` for a slice that needs no other slice of the card' \
    'A slice can need only slices before it.' \
    'A slice that extends the one before it names that slice.' \
    'Every slice has the line, the first slice too, which is always independent.' \
    'The slices on its `Needs:` line block it already, so don'"'"'t name them there.'
  section_says 'Part 1' "$(breakdown_section '## Part 1: Propose')" \
    'Each later slice extends a slice it needs, or is independent.' \
    '**Each slice needs only what it builds on.**'
  for want in 'Each later slice extends the one before.' 'Each builds on the last.' \
      'The slice before each slice blocks it already' 'blocked by the slice before it' 'The first slice is blocked by no slice.'; do
    ! grep -qF -- "$want" "$skill" || fail "sdlc-breakdown still says: $want"
  done
  section_says 'Ask the human to approve' "$(breakdown_section '### Ask the human to approve')" \
    'If several, the slice names in order, each with the slices it needs, by their numbers, or independent.'
  section_says 'Part 2' "$(breakdown_section '## Part 2: Create the sub-issues')" \
    '   needs: none' \
    '   needs: <the numbers on its Needs: line, like 1, or 1, 2, or none>' \
    'first a line `needs:` with what its `Needs:` line says' \
    'marks it as blocked by each slice it needs, and an independent slice by none' \
    'It refuses a slice with no `needs:` line, or one that needs itself, a later slice or a slice the list does not have, and makes nothing then.' \
    '`(made, independent)`' '`(made, blocked by <ID> and <ID>)`' \
    'only the blockers it lacks are added' \
    "Keep each slice's \`Needs:\` and \`Blocked by:\` lines as they are."
  row=$(grep -E '^\| `ocnus linear` says no Linear key is saved' "$skill")
  case $row in
    *'blocked by each slice its `Needs:` line names, and an independent slice by none'*) ;;
    *) fail "sdlc-breakdown's Linear tools fallback does not block each slice by the slices it needs: $row" ;;
  esac
  section_says 'Examples' "$(breakdown_section '## Examples')" \
    '   - Needs: none, independent' '   - Needs: 1' '   needs: 1' \
    'ABC-132 and ABC-133 each blocked by ABC-131'
}

# A card with the before build label of the Handover group is released for
# another machine at its approval, in place of started here, whoever
# approved it: breakdown reads the card's labels with linear read before its
# done hand-off, and its Release the card for another machine runs task
# handover once, with the card's own ID, sliced or not, and no task start.
# The prompts that run breakdown's approval say so too.
case_breakdown_releases_a_card_with_the_before_build_label() {
  local skill=$REPO/skills/sdlc-breakdown/SKILL.md section handoff read done want f
  handoff=$(sed -n '/^## Hand off/,/^### Start the build phase/p' "$skill")
  read=$(grep -n -F 'read the card once more, with `ocnus linear read <card ID> --json`' "$skill" | head -n 1 | cut -d: -f1)
  done=$(grep -n -F 'status: done' "$skill" | head -n 1 | cut -d: -f1)
  if [ -z "$read" ]; then
    fail "sdlc-breakdown does not read the card's labels with linear read before its done hand-off"
  elif [ -z "$done" ] || [ "$read" -gt "$done" ]; then
    fail "sdlc-breakdown reads the card's labels after its done hand-off, at line $read, not before line $done"
  fi
  for want in '`"handover": "before build"`' 'Release the card for another machine says, in place of Start the build phase' \
      '`Handover:` line under `Labels:`' 'Read the card itself, even when it is sliced'; do
    case $handoff in *"$want"*) ;; *) fail "sdlc-breakdown's Hand off does not say: $want" ;; esac
  done
  section=$(sed -n '/^### Release the card for another machine/,/^## /p' "$skill")
  [ -n "$section" ] || { fail "sdlc-breakdown has no Release the card for another machine section"; return; }
  for want in 'ocnus task handover <space> <card ID>' 'in place of `task start`, whoever approved it, the human or the setting' \
      "with the card's own ID even when the card was sliced, and run no \`task start\` for the card or for any of its sub-issues" \
      'it takes the `before build` label off the card' 'ocnus task pickup <space> <card ID>' "If it stops, don't run it again"; do
    case $section in *"$want"*) ;; *) fail "sdlc-breakdown's Release the card for another machine does not say: $want" ;; esac
  done
  grep -qF 'A card with the `before build` label of the `Handover` group is not started here' "$skill" ||
    fail "sdlc-breakdown's Start the build phase does not send a labelled card to the release"
  for f in task-new task-research task-quick; do
    grep -qF 'run `ocnus task handover {space} {card}` in place of every `task start`' "$REPO/prompts/$f.md" ||
      fail "the $f prompt does not release a card with the before build label with task handover"
  done
}

# When the card's labels cannot be read at the approval, breakdown neither
# starts nor releases it: it asks the human, as breakdown's own question
# before its done hand-off, since only ocnus records a hand-off under start,
# with releasing the card first, whoever approved it.
case_breakdown_asks_when_the_labels_cannot_be_read() {
  local skill=$REPO/skills/sdlc-breakdown/SKILL.md ask done block
  ask=$(grep -n -x -F 'question: Release <card ID> for another machine to build, or start its build phase here?' "$skill" | cut -d: -f1)
  [ -n "$ask" ] || { fail "sdlc-breakdown does not ask whether to release or start a card whose labels cannot be read"; return; }
  done=$(grep -n -x 'status: done' "$skill" | head -n 1 | cut -d: -f1)
  [ -n "$done" ] && [ "$ask" -lt "$done" ] || fail "sdlc-breakdown asks about the labels after its done hand-off"
  block=$(sed -n "$((ask - 3)),$((ask + 1))p" "$skill")
  [ "$block" = "step: breakdown
status: needs-human
summary: <card ID> is approved, but its labels could not be read from Linear: <why, in the command's words>. So I can't tell whether it has the before build label of the Handover group, which releases it for another machine in place of starting it here.
question: Release <card ID> for another machine to build, or start its build phase here?
options: release it for another machine | start it here" ] ||
    fail "sdlc-breakdown's question when the labels cannot be read is not breakdown's, with release first: $block"
  grep -qF "**The read fails, or prints anything but the card**: you can't tell whether the card is to be released or started, so do neither until the human says which. Ask them, whoever approved the card:" "$skill" ||
    fail "sdlc-breakdown does not say to neither start nor release the card when the read fails"
}
