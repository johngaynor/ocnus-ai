# The helpers and fixtures that more than one skills area uses: the areas
# test/skills-*.sh, the tests for what the skills and the prompts must say
# the same way. Each of them sources this file as it loads, after the helpers
# every case has, in test/helpers/, which test/run.sh sources first. This
# file is not an area: test/run.sh takes no file in a folder for one. A
# helper that only one skills area uses is in that area's file.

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

# sdlc-build section <n>: the section, from its heading to the next one.
build_section() {
  awk -v n="$1" '/^## / { if (on) exit } index($0, "## " n ". ") == 1 { on = 1 } on' \
    "$REPO/skills/sdlc-build/SKILL.md"
}

# sdlc-pr's section that waits for the merge, from its heading to the next.
pr_wait_section() {
  awk '/^## / { if (on) exit } /^## [0-9]+\. Wait for the merge/ { on = 1 } on' "$REPO/skills/sdlc-pr/SKILL.md"
}

# Print one of sdlc-pr's numbered sections: its heading, such as "## 7.", and
# everything up to the next second-level heading.
pr_section() {
  awk -v want="## $1. " '/^## / { if (on) exit } index($0, want) == 1 { on = 1 } on' \
    "$REPO/skills/sdlc-pr/SKILL.md"
}

# sdlc-pr's section that brings a pull request in conflict up to date, from
# its heading to the next.
pr_up_to_date_section() {
  awk '/^## / { if (on) exit } /^## [0-9]+\. Bring a pull request up to date/ { on = 1 } on' \
    "$REPO/skills/sdlc-pr/SKILL.md"
}

# The part of sdlc-pr's section 4 that brings the task's branch up to date
# before its first push: from its lead in bold to the paragraph that says
# what to do back from the review step.
pr_before_the_first_push_part() {
  pr_section 4 | awk '/^\*\*Before the first push, bring the branch up to date\.\*\*/ { on = 1 }
    /^\*\*Back from the review step\.\*\*/ { exit } on'
}

# --- agent profiles ---------------------------------------------------------

# The profiles the factory ships, in agents/: the write-up, the build and the
# research. A profile is a Claude Code agent definition: frontmatter between
# two --- lines, then the agent's instructions.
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

# --- research ---------------------------------------------------------------

# The research skill's text.
research_skill() { cat "$REPO/skills/sdlc-research/SKILL.md" 2>/dev/null; }
