# Tests for the quick path: sdlc-quick and the task-quick prompt, define's
# offer of the quick path, the short sections that define and plan replace,
# and the build step's stop on a quick card that outgrows its Plan.
# No agent runs here: these only read the text. Sourced by test/run.sh.

# What the skills areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/skills.sh"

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

# A card the quick step refuses, as one with a Specification already or one
# typed research, is started again with a plain task new, which sets the
# card's quick label of the Flow group aside once a quick step has run, until
# the card's task starts. So each of the two rows says to start it so, and
# neither asks the human to take the label off in Linear.
case_quick_says_a_plain_task_new_sets_the_quick_label_aside() {
  local text row line
  text=$(quick_skill)
  [ -n "$text" ] || { fail "there is no skills/sdlc-quick/SKILL.md"; return; }
  for row in '| The card is typed `research` |' '| The card has a Specification, a Plan or a Breakdown already |'; do
    line=$(grep -F -- "$row" <<< "$text")
    case $line in
      *'without `--quick`'*'sets the card'"'"'s `quick` label aside until the card'"'"'s task starts'*) ;;
      *) fail "sdlc-quick's row '$row' does not say a plain task new sets the quick label aside" ;;
    esac
    case $line in *'label off'*) fail "sdlc-quick's row '$row' still says to take the quick label off" ;; esac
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
