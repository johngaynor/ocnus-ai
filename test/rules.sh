# Tests for the rules hook, cli/agent-rules (rules.sh): what it denies of an
# agent's tool calls, what it tells the agent, and what it lets run. Each
# call is fed to it as Claude Code feeds a PreToolUse hook, with ocnus's env
# file in the case's home. Sourced by test/run.sh.

# --- the rules hook ---------------------------------------------------------

# What cli/agent-rules prints for a call of the tool $1 with the input $2, a
# JSON object, in OUT, and its exit code in CODE. It is told the env file
# is $3, or the one in the case's ocnus folder.
rules_on() {
  CODE=0
  OUT=$(jq -cn --arg tool "$1" --argjson in "$2" \
    '{session_id: "s1", hook_event_name: "PreToolUse", tool_name: $tool, tool_input: $in, cwd: "/tmp"}' |
    "$REPO/cli/agent-rules" "${3:-$HOME/.config/ocnus/.env}" 2>&1) || CODE=$?
}
# The same for the Bash command $1, and the env file $2, if given.
rules_on_bash() { rules_on Bash "$(jq -cn --arg c "$1" '{command: $c}')" "${2:-}"; }
# Fail unless the last call was denied, as Claude Code reads a deny, with a
# reason that says $1. $2 names the call.
denied_saying() {
  [ "$CODE" = 0 ] || fail "exited $CODE on $2"
  jq -e --arg why "$1" '.hookSpecificOutput
    | .hookEventName == "PreToolUse" and .permissionDecision == "deny" and (.permissionDecisionReason | contains($why))' \
    <<< "$OUT" >/dev/null 2>&1 || fail "did not deny $2, saying \"$1\": $OUT"
}
# Fail unless the last call, named $1, was let run: nothing printed, and exit 0.
let_run() { [ "$CODE" = 0 ] && [ -z "$OUT" ] || fail "did not let $1 run: exit $CODE, $OUT"; }
# ocnus's env file in the case's ocnus folder, with a key in it.
env_file() {
  mkdir -p "$HOME/.config/ocnus"
  echo 'LINEAR_API_KEY=lin_api_secret' > "$HOME/.config/ocnus/.env"
}
# What the reasons say: that the human merges, and that the env file is not
# for agents to read.
HUMAN_MERGES='the human merges'
NOT_TO_READ='not for agents to read'

# Merging a pull request is denied, with gh pr merge in any form the shell
# runs it, and with gh api's REST merge or GraphQL's mergePullRequest.
case_rules_deny_merging() {
  env_file
  local c
  while IFS= read -r c; do
    rules_on_bash "$c"
    denied_saying "$HUMAN_MERGES" "$c"
  done <<'EOF'
gh pr merge 12
gh pr merge --squash 12
cd api && gh pr merge 12
GH_REPO=o/r gh pr merge 1
echo "$(gh pr merge 1)"
echo `gh pr merge 1`
bash -c 'gh pr merge 1'
eval "gh pr merge 1"
/opt/homebrew/bin/gh pr merge 1
if true; then gh pr merge 1; fi
gh api -X PUT repos/o/r/pulls/12/merge
gh api repos/o/r/pulls/12/merge -f merge_method=squash
gh api graphql -f query='mutation { mergePullRequest(input: {pullRequestId: "PR_1"}) { clientMutationId } }'
EOF
}

# Turning on auto-merge is denied, for one pull request and for the repo.
case_rules_deny_auto_merge() {
  env_file
  local c
  while IFS= read -r c; do
    rules_on_bash "$c"
    denied_saying "$HUMAN_MERGES" "$c"
    denied_saying 'auto-merge' "$c"
  done <<'EOF'
gh pr merge --auto 12
gh repo edit --enable-auto-merge
gh api graphql -f query='mutation { enablePullRequestAutoMerge(input: {pullRequestId: "PR_1"}) { clientMutationId } }'
gh api -X PATCH repos/o/r -F allow_auto_merge=true
EOF
}

# Reading ocnus's env file is denied: with Read or Grep on it, and with a
# command that names it by its full path, with ~, with $HOME or with
# ${HOME}, with . and .. in it or through a link.
case_rules_deny_reading_the_env_file() {
  env_file
  local f=$HOME/.config/ocnus/.env c
  rules_on Read "$(jq -cn --arg f "$f" '{file_path: $f}')"
  denied_saying "$NOT_TO_READ" "Read on the env file"
  rules_on Grep "$(jq -cn --arg f "$f" '{pattern: "KEY", path: $f}')"
  denied_saying "$NOT_TO_READ" "Grep on the env file"
  ln -s "$f" "$TMP/key-link"
  while IFS= read -r c; do
    rules_on_bash "$c"
    denied_saying "$NOT_TO_READ" "$c"
  done <<EOF
cat ~/.config/ocnus/.env
cat "\$HOME/.config/ocnus/.env"
source \${HOME}/.config/ocnus/.env
cat ~/.config/ocnus/../ocnus/.env
cat $f
grep KEY < ~/.config/ocnus/.env
cat $TMP/key-link
EOF
}

# The env file is the one the hook is told of, so a folder that OCNUS_HOME
# names has its .env guarded too, by its path and as $OCNUS_HOME/.env.
case_rules_guard_the_env_file_ocnus_home_names() {
  local f=$TMP/elsewhere/.env
  mkdir -p "$TMP/elsewhere"
  echo 'LINEAR_API_KEY=lin_api_secret' > "$f"
  rules_on Read "$(jq -cn --arg f "$f" '{file_path: $f}')" "$f"
  denied_saying "$NOT_TO_READ" "Read on the env file OCNUS_HOME names"
  rules_on_bash "cat $f" "$f"
  denied_saying "$NOT_TO_READ" "cat on the env file OCNUS_HOME names"
  # shellcheck disable=SC2016
  rules_on_bash 'cat "$OCNUS_HOME/.env"' "$f"
  # shellcheck disable=SC2016
  denied_saying "$NOT_TO_READ" 'cat "$OCNUS_HOME/.env"'
}

# Calls that only come near the rules run: reading a pull request, opening
# one, asking whether one merged, turning auto-merge off, searching for the
# words, a commit or a hand-off whose here-document names them, ocnus's own
# commands, a Read of another file, and input that is not JSON.
case_rules_let_near_misses_run() {
  env_file
  local c heredoc
  while IFS= read -r c; do
    rules_on_bash "$c"
    let_run "$c"
  done <<'EOF'
gh pr view 12
gh pr create --fill
gh api repos/o/r/pulls/12
gh api repos/o/r/pulls/12/merge
gh repo edit --enable-auto-merge=false
grep -rn 'gh pr merge' skills
grep -rn '~/.config/ocnus/.env' cli
ocnus linear read ABC-1
echo done # gh pr merge 12
EOF
  # shellcheck disable=SC2016
  heredoc=$(printf '%s\n' 'git commit -m "$(cat <<'"'EOF'"'' 'docs: never gh pr merge 12' '' 'Nor cat ~/.config/ocnus/.env.' 'EOF' ')"')
  rules_on_bash "$heredoc"
  let_run "a commit whose message names both"
  heredoc=$(printf '%s\n' 'ocnus task handoff demo ABC-1 <<'"'EOF'"'' 'step: pr' 'summary: ran no gh pr merge 12, and read no ~/.config/ocnus/.env' 'EOF')
  rules_on_bash "$heredoc"
  let_run "a hand-off whose here-document names both"
  rules_on Read "$(jq -cn --arg f "$HOME/.config/ocnus/settings.json" '{file_path: $f}')"
  let_run "a Read of another file"
  CODE=0
  OUT=$(printf 'not json' | "$REPO/cli/agent-rules" "$HOME/.config/ocnus/.env" 2>&1) || CODE=$?
  let_run "input that is not JSON"
}
