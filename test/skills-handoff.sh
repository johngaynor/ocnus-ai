# Tests for how a card goes from step to step, as the skills and the prompts
# that drive them say: the handoff block every step skill shares, the command
# that records each hand-off, the answer recorded first, a done block before
# the next step, the prompts of task new and task build, the hand-offs that
# close a card or cancel it during its write-up or research, and the wait
# for the human once they dismiss a question.
# No agent runs here: these only read the text. Sourced by test/run.sh.

# What the skills areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/skills.sh"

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
    grep -qx "step: ${s#sdlc-}" <<<"$(grep -A1 -F "ocnus task handoff <space> <card ID> <<'EOF'" "$REPO/skills/$s/SKILL.md")" ||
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
  local s shown=''
  case $(handoff_section sdlc-define) in
    *"ocnus task handoff <space> <card ID> <<'EOF'"*) ;;
    *) fail "the handoff block section does not show the command to run" ;;
  esac
  # The quotes in <<'EOF' are what stop the shell running backticks and $()
  # in a value. Every place a skill shows the command has to keep them.
  for s in $CARD_SKILL_NAMES; do
    shown=$(grep -F 'ocnus task handoff <' "$REPO/skills/$s/SKILL.md")
    [ -z "$shown" ] || ! grep -qv "<<'EOF'\$" <<<"$shown" ||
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
# covers a cancel too, with closed: done for done; sdlc-research's section 3
# has a bullet for a cancel, and section 5's block has the closed line, after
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
  [ -n "$bullet" ] || fail "sdlc-research's section 3 has no bullet for a card the human says to cancel"
  for want in 'Leave the section as it is' 'hand off as `done` with `next: merged` and the line `closed: canceled`' 'Canceled in Linear, never to Done'; do
    case $bullet in *"$want"*) ;; *) fail "sdlc-research's bullet for a cancel does not say: $want" ;; esac
  done
  block=$(printf '%s\n' "$text" | awk '/^## 5\./ { on = 1 } on && /^## The handoff block/ { exit } on')
  case $block in
    *$'next: merged\nsummary: '*$'\nclosed: <done, or canceled when the human said to cancel the card>\nEOF'*) ;;
    *) fail "sdlc-research's section 5 block has no closed line after its summary: $block" ;;
  esac
  case $block in
    *"with \`closed: canceled\` to its team's first canceled status, never to Done"*) ;;
    *) fail "sdlc-research's section 5 does not say a cancel moves the card to Canceled, never to Done" ;;
  esac
  for p in task-new task-quick task-research; do
    line=$(grep -E '^- `done`:' "$REPO/prompts/$p.md")
    case $line in
      *'ocnus moves the card to Done, or to Canceled when I said to cancel it,'*) ;;
      *) fail "prompts/$p.md's done bullet does not say a cancel moves the card to Canceled: $line" ;;
    esac
  done
}

# Needs you's last row under an agent's own list of options, Something else /
# dismiss (ASK_DISMISS, in cli/lib/asks.sh), turns down every option, for
# the human to say what they want in the agent's chat. Each prompt that
# drives a step tells the agent what that answer means, in its exact text:
# record it as the answer, then ask nothing, record no other hand-off and
# run nothing, and wait for the human to type, whose words are then the
# answer. A brief in that wait gets the brief and then the same wait, not the
# question again. The four run prompts say so in their needs-human bullet,
# and task-restart.md in its answered part, for a fresh session after it.
# Before this change no prompt named the answer, and an agent given it would
# have taken it as words to act on.
case_prompts_wait_for_the_human_after_the_dismiss_row() {
  local dismiss prompt part want
  dismiss=$(sed -n "s/^ASK_DISMISS='\([^']*\)'\$/\1/p" "$REPO/cli/lib/asks.sh")
  [ -n "$dismiss" ] || { fail "could not read ASK_DISMISS from cli/lib/asks.sh"; return; }
  for prompt in task-new task-build task-quick task-research; do
    part=$(grep -E '^- `needs-human`:' "$REPO/prompts/$prompt.md")
    [ -n "$part" ] || { fail "prompts/$prompt.md has no needs-human bullet"; continue; }
    for want in "When my answer is \`$dismiss\`" "record it as \`answer: $dismiss\`" 'ask nothing' \
        'record no other hand-off' 'run nothing' 'wait for me to type' 'What I type next is my answer' \
        'give the brief, record nothing, and wait again, without asking the question again'; do
      case $part in *"$want"*) ;; *) fail "prompts/$prompt.md's needs-human bullet does not say: $want" ;; esac
    done
  done
  part=$(awk '/^## / { on = ($0 == "## answered") } on' "$REPO/prompts/task-restart.md")
  [ -n "$part" ] || { fail "prompts/task-restart.md has no answered part"; return; }
  for want in "When that answer is \`$dismiss\`" 'ask nothing' 'record no other hand-off' 'run nothing' \
      'wait for me to type' 'What I type next is my answer' 'give the brief, record nothing, and wait again'; do
    case $part in *"$want"*) ;; *) fail "prompts/task-restart.md's answered part does not say: $want" ;; esac
  done
}
