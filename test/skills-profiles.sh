# Tests for the agent profiles: the reviewer and the verifier, each named
# with only its tools and carrying the review rules, the write-up and build
# profiles with only their tools, the defect pass's subagent with only its
# tools and carrying its rules, every profile on Opus, no step skill or
# profile naming a person, and each profile whose agent runs tests saying
# how to wait for a test run; and the repo's own gotchas skill, which comes up
# for its shell code alone and names each trap with the commit that paid for
# it.
# No agent runs here: these only read the text. Sourced by test/run.sh.

# What the skills areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/skills.sh"

# --- agent profiles ---------------------------------------------------------

# A profile is a Claude Code agent definition: frontmatter between two ---
# lines, then the agent's instructions. The reviewer and the verifier are for
# work on ocnus itself, in the repo's own .claude/profiles/, which a clone
# writes into Claude Code's agents folder with their model and effort. The
# write-up and the build ship in agents/, and factory_profiles,
# in test/shared/skills.sh, lists them. agents/ also ships the subagents the
# steps start, which are no phase profiles: no phase starts with one, and
# none reads the card.
REVIEW_PROFILES="$ROOT/.claude/profiles/ocnus-reviewer.md $ROOT/.claude/profiles/ocnus-verifier.md"
FACTORY_SUBAGENTS="$ROOT/agents/ocnus-defects.md"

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
# They forbid touching the live copy, and find it on the machine they run on
# with `command -v ocnus`, so they name no folder from another machine, such
# as ~/Dev/ocnus, which they once did.
case_review_profiles_carry_the_review_rules() {
  local f want
  for f in $REVIEW_PROFILES; do
    for want in '~/.config/ocnus/.env' LINEAR_API_KEY api.linear.app herdr-app 'mktemp -d' \
        OCNUS_HOME 'Never touch the live copy' 'command -v ocnus' 'bash 3.2' subagents \
        CLAUDE.md README.md herdr/README.md herdr/guide/ '`guide/`'; do
      grep -qF -- "$want" "$f" || fail "${f##*/} does not mention $want"
    done
    ! grep -qF -- '~/Dev/ocnus' "$f" || fail "${f##*/} still names ~/Dev/ocnus as the live copy"
  done
  for want in Critical Important Minor verdict; do
    grep -qF -- "$want" "$ROOT/.claude/profiles/ocnus-reviewer.md" || fail "ocnus-reviewer.md does not mention $want"
  done
  for want in fix-now fix-later skip refute; do
    grep -qF -- "$want" "$ROOT/.claude/profiles/ocnus-verifier.md" || fail "ocnus-verifier.md does not mention $want"
  done
}

# The write-up profile has only the tools a write-up uses, the web's among
# them for a researched card's research step, and no Edit or Write, and the
# Linear server its session is given is the only one it has. It says where a
# researched card's task is, and that code runs only there. The research
# profile a research card once had is gone: a researched card runs on the
# write-up profile.
case_write_up_profile_has_only_its_tools() {
  local f=$REPO/agents/ocnus-write-up.md mcp=$REPO/agents/linear-mcp.json text want
  [ -f "$f" ] || { fail "there is no agents/ocnus-write-up.md"; return; }
  [ "$(profile_field "$f" name)" = ocnus-write-up ] || fail "the write-up profile is not named ocnus-write-up"
  profile_tools_are "$f" 'Bash, Read, Skill, WebSearch, WebFetch, mcp__linear-server__get_issue, mcp__linear-server__list_comments, mcp__linear-server__list_issues, mcp__linear-server__save_issue'
  text=$(tr '\n' ' ' < "$f")
  for want in 'WebSearch and WebFetch' 'no Edit or Write tool' "under the space's \`tasks/\` folder" \
      "never in a repo's own checkout" 'approved or closed'; do
    case $text in *"$want"*) ;; *) fail "the write-up profile does not say: $want" ;; esac
  done
  [ ! -e "$REPO/agents/ocnus-research.md" ] || fail "agents/ocnus-research.md is still there"
  jq -e '.mcpServers | keys == ["linear-server"]' "$mcp" >/dev/null 2>&1 ||
    fail "agents/linear-mcp.json does not parse, or names other servers than linear-server: $(cat "$mcp" 2>&1)"
  jq -e '.mcpServers["linear-server"] | .type == "http" and .url == "https://mcp.linear.app/mcp"' "$mcp" >/dev/null 2>&1 ||
    fail "agents/linear-mcp.json does not give Linear's own server: $(cat "$mcp" 2>&1)"
}

# The build profile has only the tools a build and a review use. Its Agent
# tool starts only ocnus-defects, for the review step's defect pass: Claude
# Code takes Agent(<type>) in a --agent session's tools as the subagents it
# may start, and no other.
case_build_profile_has_only_its_tools() {
  local f=$REPO/agents/ocnus-build.md
  [ -f "$f" ] || { fail "there is no agents/ocnus-build.md"; return; }
  [ "$(profile_field "$f" name)" = ocnus-build ] || fail "the build profile is not named ocnus-build"
  profile_tools_are "$f" 'Bash, Read, Edit, Write, Skill, Agent(ocnus-defects), mcp__linear-server__get_issue, mcp__linear-server__list_comments, mcp__linear-server__save_issue'
}

# The defect pass's subagent has only the tools it uses: it reads, runs
# what reaches nothing outside the task, and writes only in scratch folders.
# It leaves out Edit, since it changes nothing in the worktrees, and Agent,
# since it starts no subagents. It carries its rules, the three grades and
# the line each finding opens with, since the review step gives it only the
# worktrees, the range and the earlier findings.
case_defects_subagent_has_only_its_tools_and_rules() {
  local f=$REPO/agents/ocnus-defects.md want
  [ -f "$f" ] || { fail "there is no agents/ocnus-defects.md"; return; }
  [ "$(profile_field "$f" name)" = ocnus-defects ] || fail "the defect pass's subagent is not named ocnus-defects"
  [ -n "$(profile_field "$f" description)" ] || fail "ocnus-defects.md has no description, so the Agent tool cannot list it"
  profile_tools_are "$f" 'Read, Bash, Write'
  for want in CLAUDE.md AGENTS.md README '**The worktrees are read-only.**' 'mktemp -d' \
      '**Start no subagents.**' '**Critical**' '**Important**' '**Minor**' 'class of bug' \
      'concrete' 'by a run' 'by reading' 'none of the' "build session's context" \
      '`- **Fixed**` or `- **Not fixed**`' 'No findings.'; do
    grep -qF -- "$want" "$f" || fail "ocnus-defects.md does not say: $want"
  done
}

# The write-up and the build say Opus, though --model= beats it: the settings
# file picks each profile's model and effort (settings.sh). The defect pass's
# subagent says Opus too, which it runs on, since no setting names it. No source sets an
# effort, and the reviewer's and verifier's set no model either, since
# ocnus writes both into the file it makes of each.
case_every_profile_runs_on_opus() {
  local f
  for f in $(factory_profiles) $FACTORY_SUBAGENTS; do
    [ -f "$f" ] || { fail "there is no $f"; continue; }
    [ "$(profile_field "$f" model)" = opus ] || fail "${f##*/} does not say model: opus"
  done
  for f in $REVIEW_PROFILES; do
    [ -f "$f" ] || { fail "there is no $f"; continue; }
    [ -z "$(profile_field "$f" model)" ] || fail "${f##*/} sets a model, which ocnus writes"
  done
  for f in $REVIEW_PROFILES $(factory_profiles) $FACTORY_SUBAGENTS; do
    [ -z "$(profile_field "$f" effort)" ] || fail "${f##*/} sets an effort"
  done
}

# The card skills and the factory's profiles ship to everyone who installs
# ocnus, so they name no one. They say "the human".
case_no_skill_or_profile_names_a_person() {
  local s f
  for f in $(for s in $CARD_SKILL_NAMES; do printf '%s\n' "$REPO/skills/$s/SKILL.md"; done) $(factory_profiles) $FACTORY_SUBAGENTS; do
    ! grep -qw 'John' "$f" || fail "${f#"$REPO"/} names John; say 'the human'"
  done
}

# The defect pass's subagent follows the parts of the repo's REVIEW.md the
# review step gives it: a kind of failure listed there is graded at least
# Important, nothing is reported in an ignored path, which matches as a
# prefix, and what it says not to nitpick is left out.
case_defects_subagent_follows_the_repos_review_md() {
  local f=$REPO/agents/ocnus-defects.md want
  [ -f "$f" ] || { fail "there is no agents/ocnus-defects.md"; return; }
  for want in "## The repo's REVIEW.md" '**`## Failures`**' 'at least **Important**' '**`## Ignore`**' \
      'matches every file under it' 'Report nothing in a file one of them matches' "**\`## Don't nitpick\`**" \
      'whatever grade it would have'; do
    grep -qF -- "$want" "$f" || fail "ocnus-defects.md does not say: $want"
  done
  grep -qF 'REVIEW.md' <<<"$(profile_field "$f" description)" ||
    fail "ocnus-defects.md's description does not say the review step gives it the repo's REVIEW.md rules"
}

# Each profile whose agent runs tests says how to wait for a test run: the
# defect pass, the build, and the write-up, whose research step runs code
# such as tests. It runs the run in the foreground, as one Bash call with the
# longest timeout Claude Code allows, and never makes a pause of its own. A
# defect pass on LAB-448 made one, read -t on tail -f /dev/null, which never
# returns under zsh, so the pass hung on its first loop and its shell held
# the card as working for hours. Claude Code moves a foreground call to the
# background at its timeout, or sooner, as it does after 3 minutes in a
# subagent, and its notice that the run has ended still comes, so each
# profile says to wait for that notice, which wakes an agent that has ended
# its turn. The build also starts a run that may take longer in the
# background, and the defect pass hands back only once every run it started
# has ended, no longer giving up on a run the move left going. The text is
# read with its lines joined, since the profiles wrap.
case_profiles_that_run_tests_say_how_to_wait_for_a_test_run() {
  local f text want
  for f in "$REPO/agents/ocnus-defects.md" "$REPO/agents/ocnus-build.md" "$REPO/agents/ocnus-write-up.md"; do
    [ -f "$f" ] || { fail "there is no ${f#"$REPO"/}"; continue; }
    text=$(tr -s '\n ' '  ' < "$f")
    for want in 'in the foreground, as one Bash call' 'its timeout at the longest, 600000 ms' \
        'its output in a file' 'When Claude Code moves a run to the background, at its timeout or sooner' \
        'wait for its notice that the run has ended, without polling it' 'end your turn: the notice wakes you' \
        'Never make a pause of your own' '`sleep`' '`read -t`' '`tail -f`' 'in the foreground or the background'; do
      case $text in *"$want"*) ;; *) fail "${f##*/} does not say: $want" ;; esac
    done
  done
  text=$(tr -s '\n ' '  ' < "$REPO/agents/ocnus-build.md")
  case $text in *'`run_in_background`'*) ;; *) fail 'ocnus-build.md does not say: `run_in_background`' ;; esac
  text=$(tr -s '\n ' '  ' < "$REPO/agents/ocnus-defects.md")
  for want in 'after 3 minutes in a subagent' 'Hand back your report only once every run you started has ended'; do
    case $text in *"$want"*) ;; *) fail "ocnus-defects.md does not say: $want" ;; esac
  done
  case $text in *"don't wait on it again"*) fail "ocnus-defects.md still gives up on a run moved to the background" ;; esac
}

# --- the repo's own skills --------------------------------------------------

# The gotchas skill is for work on ocnus itself, as the reviewer and the
# verifier are: it is in the repo's own .claude/skills/, which npm does not
# ship and ocnus install does not link, and Claude Code finds it in a session
# started in a checkout or a worktree of the repo.
GOTCHAS_SKILL=$ROOT/.claude/skills/gotchas/SKILL.md

# Claude Code brings the skill up once a file under cli/ or test/ is read or
# changed, and keeps it out of a session that touches only docs: its paths:
# are a list of those two folders and no other.
case_gotchas_skill_comes_up_for_shell_code_only() {
  local f=$GOTCHAS_SKILL paths
  [ -f "$f" ] || { fail "there is no .claude/skills/gotchas/SKILL.md"; return; }
  [ "$(profile_field "$f" name)" = gotchas ] || fail "the gotchas skill is not named gotchas: '$(profile_field "$f" name)'"
  [ -n "$(profile_field "$f" description)" ] || fail "the gotchas skill has no description, so Claude Code cannot list it"
  paths=$(awk '
    NR == 1 { if ($0 != "---") exit; next }
    $0 == "---" { exit }
    on && /^  - / { print substr($0, 5); next }
    { on = ($0 == "paths:") }
  ' "$f")
  [ "$paths" = "$(printf '%s\n' 'cli/**' 'test/**')" ] ||
    fail "the gotchas skill's paths: are not the list cli/** and test/**: $(printf '%s' "$paths" | tr '\n' ' ')"
}

# Each trap is an item of the skill's, from its bold lead to the blank line
# after it, and holds the commit that paid for it, or for the bash 3.2 rules,
# the profile they come from. Each line below is a phrase that finds the
# item, then what that item has to hold too, separated by |. The skill ends
# with how a commit that fixes another such trap adds it. Whether each
# commit is in the repo's history is checked by hand: CI's checkout is
# shallow, so it has none of them.
case_gotchas_skill_names_each_trap_and_its_commit() {
  local f=$GOTCHAS_SKILL items='' item='' want=''
  local -a wants=()
  [ -f "$f" ] || { fail "there is no .claude/skills/gotchas/SKILL.md"; return; }
  items=$(awk '
    /^- \*\*/ { if (item != "") print item; item = $0; next }
    /^[ \t]*$/ || /^#/ { if (item != "") print item; item = ""; next }
    item != "" { item = item " " $0 }
    END { if (item != "") print item }
  ' "$f")
  while IFS='|' read -r -a wants; do
    if ! item=$(grep -m 1 -F -- "${wants[0]}" <<< "$items"); then
      fail "the gotchas skill has no trap that says: ${wants[0]}"
      continue
    fi
    for want in "${wants[@]}"; do
      [[ $item == *"$want"* ]] || fail "the gotchas skill's trap '${wants[0]}' does not say: $want"
    done
  done <<'EOF'
declared without a value|bash 5|set -u|Bash 3.2|d33cbbb
cuts the pipe that feeds it|`grep -q`|pipefail|here-string|c66ac07|fce0697|66255e0|fc4bfb9|4613ae2|32fe825
character range|locale|valid_group|85bc7c4
signal whose trap calls `exit`|EXIT trap|hold_done|trap '' HUP INT TERM|afe5a2f
two files of `cli/lib` each set|HANDOVER_GROUP|handover_label_off|git grep -nw|HANDOVER_LABEL_GROUP|97fbb5b
exits 0 on an empty file|jq 1.6|-e|true|ce1734d
runs the repo's pre-push hook|`--no-verify`|wip_push|failing_pre_push|wip_lfs|git lfs push|30e424c|297d28d
joins the fields of one item of an `or` filter with `or` too|{or: [{team|{and: [{team|CARDS_NAMED_DEF|linear_reads_filters|64e940d
leaves archived cards and their relations out of a list|includeArchived: true|BLOCKS_QUERY|trashed|linear_hides_archived|archived_in|9890f84|42e6e29|b432196
more than 10,000 points|first:|question_cost|test/shared/linear.sh|only some|ae81dcb|4788730
holds a send back while the human has a draft|hc|background|aa9fbff|f911e74|f380bd6
marks text sent from an agent's terminal|HC_TERMINAL_ID|hc_send_command|task answer|ef9df1b|8b40605
reads text that starts with a dash as its options|`--help`|answer_send|hc_send_command "$t" -- <words>|case_task_tell_types_the_words_as_typed|67bb8c0
says a Claude Code agent is working for as long as a background shell|hc wait|close_doing|turn_over|cli/lib/turns.sh|card_seen|started|Background work is running|close_went|close_prompts|close_confirm_exit|eabaad5|0635178|d7027a0|c2c0fc2
takes a terminal's name of 32 characters at most|hc run --name|brainstorm_name|start_close|ed79baf
given to a command that reads a local day|`date -u`|TZ=ZZZ+24|TZ=ZZZ-24|noon_zone|decbf9d
logs in two writes|stub_ocnus_for_web|printf -v args|8900195
starts with `&` may not have run yet|tailscale_serving|serve.pid|8900195
logs a call before it counts it|stub_linear|$TMP/linear/count|curl_count|linear_waits_at|00bd00a2
stand-in `sleep` that returns at once|stub_sleep|turn_moved|agent_turns go-stop|clock_held|e6e0274
Removing a stand-in from `$TMP/bin`|/usr/bin|ubuntu-latest|hide_cmd|test/helpers/tools.sh|21a5a3c
ignores `$TMPDIR` on a Mac|/var/folders|case_ctrl_c_stops_status_and_leaves_the_terminal_usable|"${TMPDIR:-/tmp}/ocnus-linear.XXXXXX"|EXIT trap|035aa60
`stat -f` gives a format on a Mac|GNU `stat`|case_tests_host_add_makes_copies_names_and_prints|perl|1cfe409a
.claude/profiles/ocnus-reviewer.md|bash 3.2|declare -A|mapfile|${x,,}|${arr[@]+"${arr[@]}"}
EOF
  for want in '## Adding a trap' 'adds the trap here, with its commit' 'git cat-file -e'; do
    grep -qF -- "$want" "$f" || fail "the gotchas skill does not say: $want"
  done
}
