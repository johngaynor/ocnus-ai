# Tests for the agent profiles: the reviewer and the verifier, each named
# with only its tools and carrying the review rules, the write-up and build
# profiles with only their tools, every profile on Opus, and no step skill or
# profile naming a person.
# No agent runs here: these only read the text. Sourced by test/run.sh.

# What the skills areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/skills.sh"

# --- agent profiles ---------------------------------------------------------

# A profile is a Claude Code agent definition: frontmatter between two ---
# lines, then the agent's instructions. The reviewer and the verifier are for
# work on ocnus itself, in the repo's own .claude/profiles/, which a clone
# writes into Claude Code's agents folder with their model and effort. The
# write-up, the build and the research ship in agents/, and factory_profiles,
# in test/shared/skills.sh, lists them.
REVIEW_PROFILES="$ROOT/.claude/profiles/ocnus-reviewer.md $ROOT/.claude/profiles/ocnus-verifier.md"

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
