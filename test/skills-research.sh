# Tests for a research card: sdlc-research, its profile and the
# task-research prompt, which answer its question in the write-up phase's
# place, and sdlc-define's stop on a card typed research.
# No agent runs here: these only read the text. Sourced by test/run.sh.

# What the skills areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/skills.sh"

# --- research ---------------------------------------------------------------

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

# --- grouping the cards made in a project -----------------------------------

# sdlc-research section <n>: the section, from its heading to the next one.
research_section() {
  awk -v n="$1" '/^## / { if (on) exit } index($0, "## " n ". ") == 1 { on = 1 } on' \
    "$REPO/skills/sdlc-research/SKILL.md"
}

# When the human approves three or more cards in one answer, section 6
# groups them with the card in one Linear project with `ocnus linear
# project`, once each card is made with `linear new --related`, and asks
# no question of its own for it. The Findings name the project, with its
# link, its section 7 summary names it, and the rule on what the step
# changes in Linear allows it.
case_research_groups_three_or_more_cards_in_a_project() {
  local six text want new project
  six=$(research_section 6)
  [ -n "$six" ] || { fail "sdlc-research has no section 6"; return; }
  for want in 'when the human approved three or more cards in this answer' 'without a question of its own' \
      'Once every approved card is made' 'ocnus linear project <card ID> <each card made, by its ID, in the order made>' \
      'named after this card'"'"'s title without "Research: "' 'marks it as ocnus'"'"'s' \
      'The cards made are in the Linear project <name>: <link>'; do
    case $six in *"$want"*) ;; *) fail "sdlc-research's section 6 does not say: $want" ;; esac
  done
  new=$(grep -n -m 1 -F 'ocnus linear new <space> --team' <<< "$six" | cut -d: -f1)
  project=$(grep -n -m 1 -F 'ocnus linear project <card ID>' <<< "$six" | cut -d: -f1)
  [ -n "$new" ] && [ -n "$project" ] && [ "$new" -lt "$project" ] ||
    fail "sdlc-research's section 6 does not run linear project after linear new --related"
  case $six in *'status: needs-human'* | *'question:'*) fail "sdlc-research's section 6 asks a question of its own" ;; esac
  text=$(research_skill | tr '\n' ' ')
  for want in 'make no Linear project but the one that groups them with this card' \
      'the Linear project they are in, by its name, if any' 'grouped with it in one Linear project when they approve three or more'; do
    case $text in *"$want"*) ;; *) fail "sdlc-research does not say: $want" ;; esac
  done
}

# With one or two cards approved, and no project on the card, no project is
# made. A card in a project already, as linear read shows, has the cards
# made put in that one, and no second one is made.
case_research_makes_a_project_only_for_three_or_more_or_the_one_there() {
  local six want
  six=$(research_section 6)
  [ -n "$six" ] || { fail "sdlc-research has no section 6"; return; }
  for want in 'With one or two cards approved, and this card in no Linear project, run no `linear project`' \
      'when `ocnus linear read <card ID>` names a Linear project this card is in already' \
      'it uses that one and makes none'; do
    case $six in *"$want"*) ;; *) fail "sdlc-research's section 6 does not say: $want" ;; esac
  done
}

# A project that is not made leaves the cards made and related, and the
# hand-off's flags say the project is missing. The command is never run
# again then, since the research agent's Linear tools cannot tell whether
# Linear made it all the same. A card not put in the project is put there
# with the Linear tools, which can change a card, or named in the flags, and
# the command is never run again for it. With no key, no tool of the agent's
# makes a project, so the flags say it is missing.
case_research_keeps_the_cards_when_the_project_fails() {
  local row
  row=$(grep -E '^\| `ocnus linear project` says it could not make the Linear project' "$REPO/skills/sdlc-research/SKILL.md")
  [ -n "$row" ] || { fail "sdlc-research has no row for a project not made"; return; }
  case $row in
    *'made and related'*'make none of them again'*"Don't run the command again"*'`flags`'*'the Linear project is missing'*) ;;
    *) fail "sdlc-research's row for a project not made does not keep the cards, run nothing again and flag it: $row" ;;
  esac
  case $row in
    *'with the Linear tools'*) fail "sdlc-research's row for a project not made has the agent look for it with Linear tools that cannot list projects: $row" ;;
  esac
  row=$(grep -E '^\| `ocnus linear` says no Linear key is saved' "$REPO/skills/sdlc-research/SKILL.md")
  [ -n "$row" ] || { fail "sdlc-research has no row for no Linear key saved"; return; }
  case $row in
    *'None of your Linear tools makes a Linear project'*'`flags`'*'the Linear project is missing'*) ;;
    *) fail "sdlc-research's row for no Linear key does not say the Linear project is missing then: $row" ;;
  esac
  row=$(grep -E '^\| `ocnus linear project` says it made the Linear project' "$REPO/skills/sdlc-research/SKILL.md")
  [ -n "$row" ] || { fail "sdlc-research has no row for a card not put in the project"; return; }
  case $row in
    *"Don't run it again"*'Linear tools'*'`flags`'*) ;;
    *) fail "sdlc-research's row for a card not put in the project does not say what to do: $row" ;;
  esac
}
