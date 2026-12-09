# Tests for a researched card: sdlc-research, the task-research prompt,
# which starts its write-up at the research step and goes on to define, plan
# and breakdown, and how sdlc-define and sdlc-plan write the card up from
# the things the human approved. No agent runs here: these only read the
# text. Sourced by test/run.sh.

# What the skills areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/skills.sh"

# --- research ---------------------------------------------------------------

# The research step's first message names the card, the space and the four
# skills of a researched card's write-up, sdlc-research, sdlc-define,
# sdlc-plan and sdlc-breakdown, in that order, and none of the build phase's
# or the quick step's. It drives the run by its hand-offs as the write-up's
# does: it goes on at done, from research to define, waits on needs-human,
# records the human's answer, stops at failed, ends at merged, and starts the
# task once the card is approved. It says where the research task is, and
# that the research step asks whether the breakdown approval is on or off.
case_task_research_prompt_drives_the_research_then_the_write_up() {
  local prompt=$REPO/prompts/task-research.md want s at last=0 text
  [ -f "$prompt" ] || { fail "there is no prompts/task-research.md"; return; }
  for want in 'Linear card {card}' '`{space}`' 'Start with the sdlc-research skill' 'ocnus task handoff {space} {card}' \
      '`done`' '`needs-human`' '`failed`' 'record my answer' '`define` is the sdlc-define skill' \
      '`plan` is the sdlc-plan skill' '`breakdown` is the sdlc-breakdown skill' '`merged`' \
      "under the space's \`tasks/\` folder" 'by its path' 'approved or closed' 'whether the approval is on or off' \
      'ocnus task start {space} {card}' "Don't hand a step to a subagent"; do
    grep -qF -- "$want" "$prompt" || fail "the task-research prompt does not say: $want"
  done
  text=$(cat "$prompt")
  for s in sdlc-research sdlc-define sdlc-plan sdlc-breakdown; do
    at=$(awk -v s="$s" '{ i = index($0, s); if (i) { print NR * 10000 + i; exit } }' "$prompt")
    [ -n "$at" ] || { fail "the task-research prompt does not name $s"; continue; }
    [ "$at" -gt "$last" ] || fail "the task-research prompt names $s before the skill that comes before it"
    last=$at
  done
  for s in sdlc-refresh sdlc-build sdlc-review sdlc-pr sdlc-quick; do
    case $text in *"$s"*) fail "the task-research prompt names $s" ;; esac
  done
}

# The research step reads and searches, and runs code only in the
# worktrees of the card's research task, by its path, in a subshell, since
# its session starts in the space's folder, never in a repo's own checkout.
# It changes nothing else in the space, leaves each worktree on no branch,
# commits nothing, pushes nothing and opens no pull request, with no Edit or
# Write tool. Lines are joined, so a sentence a line break splits is still
# found.
case_research_runs_code_only_in_its_task_by_its_path() {
  local text want
  text=$(research_skill | tr '\n' ' ')
  [ -n "$text" ] || { fail "there is no skills/sdlc-research/SKILL.md"; return; }
  for want in "Run code only in the card's research task" 'a worktree of each of the space'"'"'s repos, detached there' \
      "This session starts in the space's folder, not in the task, so reach the task by its path" \
      '( cd tasks/abc-122-export-orders/api && npm test )' "ls -d tasks/<the card's ID in lower case>*" \
      "Never run code in a repo's own checkout" 'the way the repo'"'"'s docs say' \
      'Change nothing in the space but the task' 'leave each worktree on no branch' 'no Edit or Write tool' \
      'Commit nothing' 'Push nothing and open no pull request' 'WebSearch' 'WebFetch' 'ocnus linear read <card ID>'; do
    case $text in *"$want"*) ;; *) fail "sdlc-research does not say: $want" ;; esac
  done
  case $(printf '%s' "$text" | tr '[:upper:]' '[:lower:]') in
    *'runs no code'*) fail "sdlc-research says it runs no code" ;;
  esac
}

# It writes one Research section with the command, below the card's
# description: the question as it took it, what it found, the material that
# rests on, and a numbered list of the things worth doing, each part under a
# ### heading, in that order, so that the open section holds no heading of
# its own level. It makes no card: the things approved are the card's own
# work, which define and plan write up.
case_research_writes_one_research_section() {
  local text want at last=0 part
  text=$(research_skill)
  [ -n "$text" ] || { fail "there is no skills/sdlc-research/SKILL.md"; return; }
  case $text in
    *"ocnus linear section <card ID> Research <<'EOF'"$'\n''### Question'*) ;;
    *) fail "sdlc-research does not show the command that writes the Research, its Question first" ;;
  esac
  for part in '### Question' '### Findings' '### Material' '### Worth doing'; do
    at=$(awk -v p="$part" '$0 == p { print NR; exit }' "$REPO/skills/sdlc-research/SKILL.md")
    [ -n "$at" ] || { fail "sdlc-research's Research has no part $part"; continue; }
    [ "$at" -gt "$last" ] || fail "sdlc-research's Research has $part before the part that comes before it"
    last=$at
  done
  for want in '**An answer would:**' '**Answer:**' 'no answer was found' 'what you tried' 'raw material' \
      '1. **<title>**: <what to do>. <why>.' 'numbered' 'Nothing worth doing' 'left as it is' 'make no card'; do
    case $text in *"$want"*) ;; *) fail "sdlc-research does not say: $want" ;; esac
  done
  for want in 'ocnus linear new' 'linear section <card ID> Question' 'linear section <card ID> Findings' \
      'linear section <card ID> Notes' '--related'; do
    case $text in *"$want"*) fail "sdlc-research still says: $want" ;; esac
  done
}

# It always stops once, with a question task asks lists, whether the
# breakdown approval is on or off: which of the things to do, all of them,
# some of them, by number, or none, or whether to look further, and with
# nothing worth doing, whether to close the card or look further. Looking
# further writes the whole section again in its place, with --replace, and
# asks again.
case_research_always_asks_which_things_to_do() {
  local text want
  text=$(research_skill)
  [ -n "$text" ] || { fail "there is no skills/sdlc-research/SKILL.md"; return; }
  case $text in
    *"ocnus task handoff <space> <card ID> <<'EOF'"$'\n'"step: research"$'\n'"status: needs-human"$'\n'*) ;;
    *) fail "sdlc-research does not show the needs-human block it stops with" ;;
  esac
  for want in 'Always stop once' 'whether the breakdown approval is on or off' \
      'question: Which of the things worth doing on <card ID> should the card do' \
      'options: all of them | some of them, by number | none of them | look further' \
      'options: close it | look further' 'Then ask again, the same way' \
      "ocnus linear section <card ID> Research --replace <<'EOF'"; do
    case $text in *"$want"*) ;; *) fail "sdlc-research does not say: $want" ;; esac
  done
}

# Once the human has approved some of the things or all of them, it ends the
# section with the approved list and the ones turned down, then hands off
# done with define next, which ocnus takes only right after their answer.
case_research_ends_the_section_with_the_approved_list() {
  local text want
  text=$(research_skill)
  [ -n "$text" ] || { fail "there is no skills/sdlc-research/SKILL.md"; return; }
  for want in '### Approved' '### Turned down' 'Define and plan write the card up from the Approved list alone' \
      'research answered' 'the `sdlc-define` skill, in this session'; do
    case $text in *"$want"*) ;; *) fail "sdlc-research does not say: $want" ;; esac
  done
  case $text in
    *"ocnus task handoff <space> <card ID> <<'EOF'"$'\n'"step: research"$'\n'"status: done"$'\n'"next: define"$'\n'*) ;;
    *) fail "sdlc-research does not show the done block with next: define" ;;
  esac
}

# When the human approves none of the things, or says to cancel the card,
# the step hands off done with merged next and a closed line, where the card
# ends, which moves it to Done, or Canceled, and puts its session away, its
# research task with it.
case_research_closes_the_card_when_none_is_approved() {
  local text
  text=$(research_skill)
  [ -n "$text" ] || { fail "there is no skills/sdlc-research/SKILL.md"; return; }
  case $text in
    *"ocnus task handoff <space> <card ID> <<'EOF'"$'\n'"step: research"$'\n'"status: done"$'\n'"next: merged"$'\n'*'closed: <done, or canceled'*) ;;
    *) fail "sdlc-research does not show the done block with next: merged and its closed line" ;;
  esac
  case $text in *'Done in Linear'*'with only its Research section'*'research task is thrown away'*'tab closes'*) ;;
    *) fail "sdlc-research does not say the card goes to Done with its Research alone, its task goes and its tab closes" ;; esac
}

# Define and plan write a researched card up from the things the human
# approved alone, under ### Approved, and leave the Research as it is. Define
# puts a type of its own in place of research, and stops on a card typed
# research no more.
case_define_and_plan_write_up_the_approved_list() {
  local define plan want
  define=$(tr '\n' ' ' < "$REPO/skills/sdlc-define/SKILL.md")
  plan=$(tr '\n' ' ' < "$REPO/skills/sdlc-plan/SKILL.md")
  for want in 'If the card has a Research section, it was researched' '`### Approved`' '`### Turned down`' \
      'define the card from the Approved list alone' 'still typed `research`' 'Leave the Research section as it is'; do
    case $define in *"$want"*) ;; *) fail "sdlc-define does not say: $want" ;; esac
  done
  for want in 'If the card has a Research section' 'Plan the things under `### Approved` alone' '`### Turned down`' \
      'Leave the Research section as it is'; do
    case $plan in *"$want"*) ;; *) fail "sdlc-plan does not say: $want" ;; esac
  done
  ! grep -qE '^\| The card is typed `research`' "$REPO/skills/sdlc-define/SKILL.md" ||
    fail "sdlc-define still stops on a card typed research"
}

# At the breakdown approval, the human can send a researched card back to
# research. sdlc-research knows such a run by the card's latest hand-off,
# breakdown answered, and has a section for it: it reads what the human
# asked, looks into it in the research task, which is still there, writes the
# whole Research section again with --replace, asks again, and hands on to
# define once it has their answer. Define and plan then rewrite their
# sections in place from the new Approved list, without asking, and the
# prompt sends the session back to sdlc-breakdown after them.
case_research_runs_again_when_sent_back_from_the_approval() {
  local text section define plan want
  text=$(research_skill)
  [ -n "$text" ] || { fail "there is no skills/sdlc-research/SKILL.md"; return; }
  case $text in *'latest hand-off is `breakdown` `answered`'*'do as section 6 says'*) ;;
    *) fail "sdlc-research's Before you start does not send a card sent back from the approval to section 6" ;; esac
  section=$(awk '/^## / { if (on) exit } /^## 6\. Sent back from the approval$/ { on = 1 } on' "$REPO/skills/sdlc-research/SKILL.md")
  [ -n "$section" ] || { fail "sdlc-research has no section 6, Sent back from the approval"; return; }
  for want in '`change research`' 'The research task is still there' 'Write the Research section again in its place, with `--replace`' \
      'without the Approved and Turned down lists' 'Ask again, as section 3 says' 'hand off `done` with `next: define`' \
      'section 5' 'rewrite their sections in place from the new Approved list, without asking whether to revise' \
      'back to `sdlc-breakdown`'; do
    case $section in *"$want"*) ;; *) fail "sdlc-research's section 6 does not say: $want" ;; esac
  done
  define=$(tr '\n' ' ' < "$REPO/skills/sdlc-define/SKILL.md")
  plan=$(tr '\n' ' ' < "$REPO/skills/sdlc-plan/SKILL.md")
  want='that the human sent back to research at its approval'
  case $define in *"Specification of a researched card $want"*'without asking'*) ;; *) fail "sdlc-define does not rewrite the Specification of a card sent back to research without asking" ;; esac
  case $plan in *"Plan of a researched card $want"*'without asking'*) ;; *) fail "sdlc-plan does not rewrite the Plan of a card sent back to research without asking" ;; esac
  for want in 'When I send the card back to research' 'go back to sdlc-breakdown once sdlc-plan hands off'; do
    grep -qF -- "$want" "$REPO/prompts/task-research.md" || fail "the task-research prompt does not say: $want"
  done
}
