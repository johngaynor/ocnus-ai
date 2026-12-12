# Tests for the agent in a task's tab: `task start` starting it there with
# `task build`, how `task build` starts it, the Claude Code session it
# continues, and the model and effort each phase profile starts on. Sourced
# by test/run.sh.

# What the task areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/task.sh"

# --- tasks: the profile's model and effort ----------------------------------

# The write-up runs on the write-up's model and effort from the settings
# file, the defaults when there is no file, and never on the build's.
case_task_new_starts_with_the_write_up_settings() {
  card_demo
  local mcp="--mcp-config=$REPO/agents/linear-mcp.json"
  rm -f "$HOME/.config/ocnus/settings.json"
  "$E" task new demo ABC-122 >/dev/null || fail "task new exited non-zero with no settings file"
  [ "$(tab_argv)" = "[\"env\",\"-u\",\"ANTHROPIC_API_KEY\",\"-u\",\"ANTHROPIC_AUTH_TOKEN\",\"OCNUS_CALLER=agent:ABC-122\",\"claude\",\"--agent=ocnus-write-up\",\"--strict-mcp-config\",\"$mcp\",\"--model=opus\",\"--effort=xhigh\",$(usage_settings_json demo ABC-122 write-up subscription)]" ] ||
    fail "with no settings file the write-up did not start on opus at xhigh: $(tab_argv)"
  "$E" profile set write-up model sonnet >/dev/null && "$E" profile set write-up effort high >/dev/null &&
    "$E" profile set build model haiku >/dev/null && "$E" profile set build effort low >/dev/null ||
    fail "could not set the profiles"
  "$E" task new demo ABC-123 >/dev/null || fail "task new exited non-zero"
  [ "$(tab_argv)" = "[\"env\",\"-u\",\"ANTHROPIC_API_KEY\",\"-u\",\"ANTHROPIC_AUTH_TOKEN\",\"OCNUS_CALLER=agent:ABC-123\",\"claude\",\"--agent=ocnus-write-up\",\"--strict-mcp-config\",\"$mcp\",\"--model=sonnet\",\"--effort=high\",$(usage_settings_json demo ABC-123 write-up subscription)]" ] ||
    fail "the write-up did not start on sonnet at high: $(tab_argv)"
}

# A file that is not valid settings stops it before anything is opened, and
# says which file and what is wrong.
case_task_new_stops_on_a_broken_settings_file() {
  card_demo
  local f=$HOME/.config/ocnus/settings.json body want
  while IFS='|' read -r body want; do
    printf '%s\n' "$body" > "$f"
    : > "$TMP/herdr-calls.log"
    "$E" task new demo ABC-122 >/dev/null 2>"$TMP/err" && fail "task new exited zero with the file '$body'"
    grep -qF "$f is not valid settings: $want" "$TMP/err" || fail "the file '$body' did not give '$want': $(cat "$TMP/err")"
    [ "$(tab_calls)" = 0 ] || fail "opened a tab with the file '$body'"
    ! grep -q '^do space\.' "$TMP/herdr-calls.log" || fail "showed the space first: $(cat "$TMP/herdr-calls.log")"
  done <<'EOF'
not json|it is not JSON
{"profiles":{"write-up":{"effort":"extreme"}}}|the effort of write-up is "extreme"
EOF
}

# Without jq the file cannot be read, so it stops; with no file there is
# nothing to read, and it starts on the defaults.
case_task_new_needs_jq_only_for_a_settings_file() {
  card_demo
  settings_made
  hide_cmd jq
  "$E" task new demo ABC-122 >/dev/null 2>"$TMP/err" && fail "task new exited zero with a settings file and no jq"
  grep -q 'jq is not installed' "$TMP/err" || fail "did not say jq is missing: $(cat "$TMP/err")"
  [ "$(tab_calls)" = 0 ] || fail "opened a tab"
  rm "$HOME/.config/ocnus/settings.json"
  "$E" task new demo ABC-122 >/dev/null 2>"$TMP/err" || fail "task new exited non-zero with no settings file and no jq: $(cat "$TMP/err")"
  # The permission hook and the statusLine are put together without jq too,
  # and so is the session ID after them, which is new at each start: the call
  # is matched with the one it holds.
  local sid
  sid=$(last_call | sed -n 's/.*"--session-id=\([0-9a-f-]*\)".*/\1/p')
  case $(last_call) in *'"--model=opus","--effort=xhigh",'"$(usage_settings_json demo ABC-122 write-up subscription),\"--session-id=$sid\"]"*) ;; *) fail "did not start on the defaults: $(last_call)" ;; esac
}

# --- tasks: the rules hook --------------------------------------------------

# The agent's settings hold the rules hook (rules.sh), the first of its two
# PreToolUse hooks on every tool, before the turn hook's (turns.sh), and its
# command, run by a shell as Claude Code runs it with the tool call on stdin,
# denies a merge.
case_task_new_gives_the_agent_the_rules_hook() {
  card_demo
  local settings cmd out
  "$E" task new demo ABC-122 >/dev/null 2>"$TMP/err" || fail "task new exited non-zero: $(cat "$TMP/err")"
  settings=$(tab_argv | jq -r '.[] | select(startswith("--settings=")) | ltrimstr("--settings=")')
  jq -e 'type == "object"' <<< "$settings" >/dev/null 2>&1 || fail "the agent's settings are not one JSON object: $settings"
  cmd=$(jq -r '.hooks.PreToolUse | if length == 2 and all(.[]; .matcher == "*" and (.hooks | length) == 1)
    then .[0].hooks[0].command else empty end' <<< "$settings" 2>/dev/null)
  [ -n "$cmd" ] || { fail "the agent has not two PreToolUse hooks on every tool: $settings"; return; }
  out=$(printf '%s' '{"hook_event_name":"PreToolUse","tool_name":"Bash","tool_input":{"command":"gh pr merge 1"}}' |
    sh -c "$cmd" 2>&1) || fail "the hook's command exited non-zero: $out"
  [ "$(jq -r '.hookSpecificOutput.permissionDecision' <<< "$out" 2>/dev/null)" = deny ] ||
    fail "the hook's command did not deny gh pr merge 1: $out"
}

# On a machine without perl, the agent starts without the rules hook, the
# turn hooks and the subagent hooks, which perl runs, and with the rest of
# its settings as they are.
case_task_new_starts_without_the_rules_hook_with_no_perl() {
  card_demo
  hide_cmd perl
  "$E" task new demo ABC-122 >/dev/null 2>"$TMP/err" || fail "task new exited non-zero with no perl: $(cat "$TMP/err")"
  [ "$(tab_argv | jq -r '.[] | select(startswith("--settings=")) | ltrimstr("--settings=")' | jq -c .)" = \
    "$(usage_settings demo ABC-122 write-up subscription | sed 's/^--settings=//' | jq -c 'del(.hooks.PreToolUse, .hooks.SessionStart, .hooks.UserPromptSubmit, .hooks.PostToolUse, .hooks.PostToolUseFailure, .hooks.PostToolBatch, .hooks.Stop, .hooks.StopFailure, .hooks.SubagentStart, .hooks.SubagentStop)')" ] ||
    fail "the agent did not start with its settings but the rules hook, the turn hooks and the subagent hooks: $(tab_argv)"
}

# --- tasks: the agent in the task's tab -------------------------------------

# The task's tab runs `ocnus task build` as its command, after setup when
# setup runs, so the agent starts on the card with no one typing there.
case_task_start_starts_the_agent_in_the_tab() {
  task_demo api
  out=$("$E" task start demo abc-1) || fail "task start exited non-zero"
  [ "$(tab_line)" = "ocnus task build demo ABC-1" ] || fail "wrong line for the tab: $(tab_line)"
  ! grep -q '^send ' <<<"$(hc_calls)" || fail "typed into the tab: $(hc_calls)"
  case $out in *"agent     starting in the tab: ocnus task build demo ABC-1"*) ;; *) fail "did not say the agent is starting: $out" ;; esac
}

# No tab could be opened for the task, with the app open or closed: the agent
# did not start, so the message says how to start it.
case_task_start_says_how_to_start_the_agent_when_the_tab_fails() {
  setup_on
  stub_just; task_demo api; give_setup api
  linear_answers "$(card_answer ABC-1 X feat)" "$(card_answer ABC-2 Y feat)"
  stand_in "$TMP/bin/herdr-app" <<EOF
#!/usr/bin/env bash
[ -e "$TMP/herdr-closed" ] && exit 1
[ "\$1" = status ] && echo '  "layout": "test",'
[ "\$2" = tab.new ] && exit 1
exit 0
EOF
  "$E" task start demo ABC-1 >"$TMP/out" 2>"$TMP/err" && fail "exited zero when the tab could not be opened"
  grep -qF "just setup && ocnus task build demo ABC-1" "$TMP/err" || fail "did not say how to start the agent: $(cat "$TMP/err")"
  app_closed; core_run_fails
  "$E" task start demo ABC-2 >"$TMP/out" 2>"$TMP/err" && fail "exited zero when herdr-core could not start the terminal"
  grep -qF "just setup && ocnus task build demo ABC-2" "$TMP/err" || fail "did not say how to start the agent: $(cat "$TMP/err")"
  case $(cat "$TMP/out") in *"starting in the tab"* | *"running in the tab"*) fail "said the agent is starting: $(cat "$TMP/out")" ;; esac
}

# A worktree takes the trust of its repo's own checkout, never of the space
# folder above it. task start only reads Claude Code's file, and says when the
# agent will be asked.
case_task_start_notes_a_repo_claude_code_has_not_trusted() {
  claude_state; task_demo api
  cp "$HOME/.claude.json" "$TMP/before"
  out=$("$E" task start demo ABC-1) || fail "task start exited non-zero"
  case $out in *"Claude Code will ask once in the tab whether to trust api"*) ;; *) fail "did not say Claude Code will ask: $out" ;; esac
  cmp -s "$HOME/.claude.json" "$TMP/before" || fail "wrote Claude Code's file: $(cat "$HOME/.claude.json")"
}

case_task_start_says_nothing_of_a_trusted_repo() {
  task_demo api
  claude_state "{\"projects\":{\"$HOME/Dev/api\":{\"hasTrustDialogAccepted\":true}}}"
  out=$("$E" task start demo ABC-1) || fail "task start exited non-zero"
  case $out in *"whether to trust"*) fail "spoke of trust for a repo Claude Code trusts: $out" ;; esac
}

# With several repos the tab is in the task folder, inside the space folder
# that space new trusts.
case_task_start_says_nothing_of_trust_for_several_repos() {
  claude_state; task_demo api web
  out=$("$E" task start demo ABC-1) || fail "task start exited non-zero"
  case $out in *"whether to trust"*) fail "spoke of trust for a tab in the task folder: $out" ;; esac
}

# The log shows when the work was started, and reads straight through from the
# approval to the build: breakdown hands on to start, and start is the row
# task start records.
case_task_start_follows_breakdown_by_one_name() {
  task_demo api
  printf 'step: breakdown\nstatus: done\nnext: start\nsummary: Approved as one piece.\n' |
    "$E" task handoff demo ABC-1 >/dev/null 2>&1 || fail "task handoff refused breakdown with next: start"
  out=$("$E" task log demo) || fail "task log with no card exited non-zero"
  grep -Eq '^ABC-1 +breakdown done, then start +for ' <<<"$out" ||
    fail "the card list does not show breakdown done, then start: $out"
  "$E" task start demo ABC-1 >/dev/null || fail "task start exited non-zero"
  out=$("$E" task log demo ABC-1) || fail "task log exited non-zero"
  grep -Eq '  breakdown  done, then start( |$)' <<<"$out" ||
    fail "the log does not show breakdown done, then start: $out"
  grep -Eq '  start      done, then refresh$' <<<"$out" ||
    fail "the log does not show start done, then refresh: $out"
  [ "$(printf '%s\n' "$out" | grep -Eo '(breakdown|start) +done, then [a-z]+' | tr -s ' ' | tr '\n' '|')" = \
    'breakdown done, then start|start done, then refresh|' ] || fail "not breakdown, then start, in that order: $out"
}

# A store that cannot be written never stops the task.
case_task_start_starts_when_the_store_cannot_be_written() {
  task_demo api
  mkdir -p "$HOME/.config/ocnus/ocnus.db"
  out=$("$E" task start demo ABC-1) || fail "task start exited non-zero with a store it cannot write"
  [ -d "$T/abc-1-x/api" ] || fail "no worktree"
  case $out in *"could not record"*) ;; *) fail "did not say the start was not recorded: $out" ;; esac
}

case_task_build_starts_the_agent() {
  build_demo
  (cd "$WT" && "$E" task build demo abc-1) || fail "task build exited non-zero"
  agent_ran || fail "the agent did not start"
  [ "$(cat "$TMP/agent-folder")" = "$WT" ] || fail "the agent started in $(cat "$TMP/agent-folder")"
  local msg want d
  # The build profile, the Linear server alone, the build's model and
  # effort, the settings, then the first message last.
  [ "$(cat "$TMP/agent-argc")" = 7 ] || fail "the agent was given $(cat "$TMP/agent-argc") arguments, not 7"
  [ "$(agent_arg 1)" = --agent=ocnus-build ] || fail "the first argument is '$(agent_arg 1)'"
  [ "$(agent_arg 2)" = --strict-mcp-config ] || fail "the second argument is '$(agent_arg 2)'"
  [ "$(agent_arg 3)" = "--mcp-config=$REPO/agents/linear-mcp.json" ] || fail "the third argument is '$(agent_arg 3)'"
  [ "$(agent_arg 4)" = --model=opus ] || fail "the fourth argument is '$(agent_arg 4)'"
  [ "$(agent_arg 5)" = --effort=xhigh ] || fail "the fifth argument is '$(agent_arg 5)'"
  [ "$(agent_arg 6)" = "$(usage_settings demo ABC-1 build subscription)" ] || fail "the sixth argument is not the settings: $(agent_arg 6)"
  msg=$(cat "$TMP/agent-message")
  [ "$(agent_arg 7)" = "$msg" ] || fail "the first message is not the last argument"
  for want in "Linear card ABC-1" "ocnus space \`demo\`" sdlc-refresh sdlc-build sdlc-review sdlc-pr "ocnus task handoff demo ABC-1"; do
    case $msg in *"$want"*) ;; *) fail "the first message does not mention '$want': $msg" ;; esac
  done
  case $msg in *"{card}"* | *"{space}"*) fail "a placeholder was left in the first message: $msg" ;; esac
  # The task folder of several repos, and that of a card whose title had no
  # plain words, are the card's too.
  mkdir -p "$P/demo/tasks/abc-1"
  for d in "$P/demo/tasks/abc-1-x" "$P/demo/tasks/abc-1"; do
    (cd "$d" && "$E" task build demo ABC-1) || fail "task build refused $d"
    [ "$(cat "$TMP/agent-folder")" = "$d" ] || fail "the agent started in $(cat "$TMP/agent-folder"), not $d"
  done
}

# With --continue and a message, and no build session recorded, task build
# continues claude's last session in the task, with that message: the build profile, the Linear server alone,
# the build's model and effort, the statusLine, then --continue, -- and the
# message, as
# ocnus's watch has the tab's shell run it to wake an agent that has
# exited. A bare `claude --continue` would lose the profile. Another harness
# refuses it, and so does --continue with no message, or anything else
# after the card.
case_task_build_continues_the_agents_last_session() {
  build_demo
  (cd "$WT" && "$E" task build demo ABC-1 --continue msg) || fail "task build --continue exited non-zero"
  agent_ran || fail "the agent did not start"
  [ "$(cat "$TMP/agent-folder")" = "$WT" ] || fail "the agent started in $(cat "$TMP/agent-folder")"
  [ "$(cat "$TMP/agent-argc")" = 9 ] || fail "the agent was given $(cat "$TMP/agent-argc") arguments, not 9"
  [ "$(agent_arg 1)" = --agent=ocnus-build ] || fail "the first argument is '$(agent_arg 1)'"
  [ "$(agent_arg 2)" = --strict-mcp-config ] || fail "the second argument is '$(agent_arg 2)'"
  [ "$(agent_arg 3)" = "--mcp-config=$REPO/agents/linear-mcp.json" ] || fail "the third argument is '$(agent_arg 3)'"
  [ "$(agent_arg 4)" = --model=opus ] || fail "the fourth argument is '$(agent_arg 4)'"
  [ "$(agent_arg 5)" = --effort=xhigh ] || fail "the fifth argument is '$(agent_arg 5)'"
  [ "$(agent_arg 6)" = "$(usage_settings demo ABC-1 build subscription)" ] || fail "the sixth argument is '$(agent_arg 6)', not the settings"
  [ "$(agent_arg 7)" = --continue ] || fail "the seventh argument is '$(agent_arg 7)', not --continue"
  [ "$(agent_arg 8)" = -- ] || fail "the eighth argument is '$(agent_arg 8)', not the -- before the message"
  [ "$(agent_arg 9)" = msg ] || fail "the last argument is '$(agent_arg 9)', not the message"
  [ "$(cat "$TMP/agent-env" 2>/dev/null)" = 'demo|ABC-1' ] ||
    fail "the agent was not named its space and card: $(cat "$TMP/agent-env" 2>/dev/null)"
  # A message that starts with -, as one written as a list does, is given
  # after -- too, so that claude does not take it for an option.
  (cd "$WT" && "$E" task build demo ABC-1 --continue '- one') || fail "task build --continue with a message that starts with - exited non-zero"
  [ "$(agent_arg 8)" = -- ] && [ "$(agent_arg 9)" = '- one' ] ||
    fail "the message that starts with - is not the last argument, after --: '$(agent_arg 8)' '$(agent_arg 9)'"
  rm -f "$TMP/agent-folder"
  agent_stub codex
  (cd "$WT" && OCNUS_HARNESS=codex "$E" task build demo ABC-1 --continue msg) >/dev/null 2>"$TMP/err" &&
    fail "codex was started with --continue"
  grep -qF -- '--continue is Claude Code' "$TMP/err" || fail "did not say --continue is Claude Code's: $(cat "$TMP/err")"
  local args
  for args in '--continue' "--continue ''" 'msg' '--continue msg more'; do
    eval "set -- $args"
    (cd "$WT" && "$E" task build demo ABC-1 "$@") >/dev/null 2>"$TMP/err" && fail "started the agent with: $args"
    grep -qF 'usage: ocnus task build <space> <card> [--continue <message>]' "$TMP/err" ||
      fail "did not give the usage for: $args: $(cat "$TMP/err")"
  done
  agent_ran && fail "the agent started"
}

# The build agent is named its space and card, so that every command it
# runs has them: `ocnus tests run` records its test runs as the card's.
# The card is in its usual upper-case form, whatever form it was given in.
case_task_build_names_the_card_and_space_to_the_agent() {
  build_demo
  (cd "$WT" && "$E" task build demo abc-1) || fail "task build exited non-zero"
  agent_ran || fail "the agent did not start"
  [ "$(cat "$TMP/agent-env" 2>/dev/null)" = 'demo|ABC-1' ] ||
    fail "the agent was not named its space and card: $(cat "$TMP/agent-env" 2>/dev/null)"
}

# The build agent runs on the Claude subscription: an ANTHROPIC_API_KEY or
# ANTHROPIC_AUTH_TOKEN exported where task build runs would put claude on the
# API instead, so claude starts without them, and continues without them too.
case_task_build_leaves_anthropic_keys_out() {
  build_demo
  export ANTHROPIC_API_KEY=sk-ant-made-up ANTHROPIC_AUTH_TOKEN=made-up-token
  (cd "$WT" && "$E" task build demo ABC-1) || fail "task build exited non-zero"
  [ "$(cat "$TMP/agent-anthropic" 2>/dev/null)" = 'unset|unset' ] ||
    fail "the agent was started with the Anthropic variables: $(cat "$TMP/agent-anthropic" 2>/dev/null)"
  rm -f "$TMP/agent-anthropic"
  (cd "$WT" && "$E" task build demo ABC-1 --continue msg) || fail "task build --continue exited non-zero"
  [ "$(cat "$TMP/agent-anthropic" 2>/dev/null)" = 'unset|unset' ] ||
    fail "the agent was continued with the Anthropic variables: $(cat "$TMP/agent-anthropic" 2>/dev/null)"
  [ "$(agent_arg 7)" = --continue ] && [ "$(agent_arg 8)" = -- ] && [ "$(agent_arg 9)" = msg ] ||
    fail "the session was not continued with the message: '$(agent_arg 7)' '$(agent_arg 8)' '$(agent_arg 9)'"
}

# The agent works where it starts, so that has to be the card's own task.
case_task_build_refuses_outside_the_cards_task() {
  build_demo
  mkdir -p "$P/demo/tasks/abc-2-y" "$P/demo/tasks/abc-12-z" "$TMP/elsewhere"
  local d
  for d in "$P/demo" "$P/demo/tasks" "$P/demo/tasks/abc-2-y" "$P/demo/tasks/abc-12-z" "$TMP/elsewhere"; do
    (cd "$d" && "$E" task build demo ABC-1) >/dev/null 2>"$TMP/err" && fail "started the agent in $d"
    grep -qF 'ocnus task start demo ABC-1' "$TMP/err" || fail "did not say how to start the task, in $d: $(cat "$TMP/err")"
  done
  agent_ran && fail "the agent started"
}

case_task_build_needs_a_harness() {
  build_demo
  hide_cmd claude
  (cd "$WT" && "$E" task build demo ABC-1) >/dev/null 2>"$TMP/err" && fail "exited zero with no harness on PATH"
  grep -q OCNUS_HARNESS "$TMP/err" || fail "did not name the setting: $(cat "$TMP/err")"
}

case_task_build_needs_the_skills_linked() {
  build_demo
  rm "$SK/sdlc-refresh"
  (cd "$WT" && "$E" task build demo ABC-1) >/dev/null 2>"$TMP/err" && fail "started the agent without sdlc-refresh"
  grep -q sdlc-refresh "$TMP/err" && grep -q 'ocnus update' "$TMP/err" || fail "did not say sdlc-refresh is missing: $(cat "$TMP/err")"
  ln -s "$REPO/skills/sdlc-refresh" "$SK/sdlc-refresh"
  rm "$SK/sdlc-review"
  (cd "$WT" && "$E" task build demo ABC-1) >/dev/null 2>"$TMP/err" && fail "started the agent without sdlc-review"
  grep -q sdlc-review "$TMP/err" && grep -q 'ocnus update' "$TMP/err" || fail "did not say sdlc-review is missing: $(cat "$TMP/err")"
  ln -s "$REPO/skills/sdlc-review" "$SK/sdlc-review"
  rm "$SK/sdlc-build"
  (cd "$WT" && "$E" task build demo ABC-1) >/dev/null 2>"$TMP/err" && fail "started the agent without sdlc-build"
  grep -q sdlc-build "$TMP/err" && grep -q 'ocnus update' "$TMP/err" || fail "did not say sdlc-build is missing: $(cat "$TMP/err")"
  ln -s "$REPO/skills/sdlc-build" "$SK/sdlc-build"
  rm "$SK/sdlc-pr"
  (cd "$WT" && "$E" task build demo ABC-1) >/dev/null 2>"$TMP/err" && fail "started the agent without sdlc-pr"
  grep -q sdlc-pr "$TMP/err" && grep -q 'ocnus update' "$TMP/err" || fail "did not say sdlc-pr is missing: $(cat "$TMP/err")"
  agent_ran && fail "the agent started"
}

# claude starts with the build profile, so without it nothing is started.
case_task_build_needs_the_build_profile_linked() {
  build_demo
  rm "$AG/ocnus-build.md"
  (cd "$WT" && "$E" task build demo ABC-1) >/dev/null 2>"$TMP/err" && fail "started the agent with no build profile linked"
  grep -q ocnus-build "$TMP/err" && grep -q 'ocnus update' "$TMP/err" ||
    fail "did not say the build profile is missing: $(cat "$TMP/err")"
  agent_ran && fail "the agent started"
}

# Another harness starts as it always has: the first message alone, no
# profile, and none needed.
case_task_build_starts_another_harness_with_no_profile() {
  build_demo
  agent_stub codex
  rm "$AG/ocnus-build.md"
  # Nor are the profiles' settings read: a broken file does not stop it.
  echo 'not json' > "$HOME/.config/ocnus/settings.json"
  (cd "$WT" && OCNUS_HARNESS=codex "$E" task build demo ABC-1) || fail "task build exited non-zero"
  agent_ran || fail "the harness did not start"
  [ "$(cat "$TMP/agent-argc")" = 1 ] || fail "codex was given $(cat "$TMP/agent-argc") arguments, not the first message alone: $(agent_arg 1)"
  case $(cat "$TMP/agent-message") in *"Linear card ABC-1"*) ;; *) fail "codex was not given the first message: $(cat "$TMP/agent-message")" ;; esac
}

# The env file names the harness for `task build` too. claude is taken off
# PATH, so only the harness the file names can start.
case_task_build_takes_the_harness_from_the_env_file() {
  build_demo
  agent_stub myharness
  hide_cmd claude
  echo 'OCNUS_HARNESS=myharness' > "$(env_file)"
  (cd "$WT" && "$E" task build demo ABC-1) 2>"$TMP/err" || fail "task build exited non-zero: $(cat "$TMP/err")"
  agent_ran || fail "the harness did not start"
  [ "$(cat "$TMP/agent-argc")" = 1 ] || fail "myharness was given $(cat "$TMP/agent-argc") arguments, not the first message alone: $(agent_arg 1)"
}

# The build runs on the build's model and effort from the settings file, and
# never on the write-up's.
case_task_build_starts_with_the_build_settings() {
  build_demo
  "$E" profile set build model sonnet >/dev/null && "$E" profile set build effort high >/dev/null &&
    "$E" profile set write-up model haiku >/dev/null && "$E" profile set write-up effort low >/dev/null ||
    fail "could not set the profiles"
  (cd "$WT" && "$E" task build demo ABC-1) || fail "task build exited non-zero"
  [ "$(cat "$TMP/agent-argc")" = 7 ] || fail "the agent was given $(cat "$TMP/agent-argc") arguments, not 7"
  [ "$(agent_arg 4)" = --model=sonnet ] || fail "the fourth argument is '$(agent_arg 4)', not --model=sonnet"
  [ "$(agent_arg 5)" = --effort=high ] || fail "the fifth argument is '$(agent_arg 5)', not --effort=high"
}

case_task_build_stops_on_a_broken_settings_file() {
  build_demo
  local f=$HOME/.config/ocnus/settings.json
  printf '%s\n' '{"profiles":{"build":{"model":"gpt-5"}}}' > "$f"
  (cd "$WT" && "$E" task build demo ABC-1) >/dev/null 2>"$TMP/err" && fail "task build exited zero with a broken settings file"
  grep -qF "$f is not valid settings: the model of build is \"gpt-5\"" "$TMP/err" || fail "did not say what is wrong: $(cat "$TMP/err")"
  agent_ran && fail "the agent started"
}

# --- tasks: the agent's Claude Code session ---------------------------------

# task new chooses the session ID of the claude it starts: a new version 4
# UUID in lower case, given as --session-id=<ID>, the last flag before the
# first message, in the tab the app opens and in the terminal herdr-core
# starts. Each start gets an ID of its own, and each is recorded as a
# write-up session of its card, in the order they started.
case_task_new_gives_claude_a_session_id() {
  card_demo
  local raw first second third
  "$E" task new demo ABC-122 >/dev/null 2>"$TMP/err" || fail "task new exited non-zero: $(cat "$TMP/err")"
  raw=$(last_call | sed 's/^do tab\.new //')
  # Herdr puts the first message, tab.new's task, after the argv.
  first=$(jq -r '.argv[-1]' <<< "$raw")
  case $first in --session-id=*) ;; *) fail "the tab's last flag before the first message is not --session-id=: $raw" ;; esac
  first=${first#--session-id=}
  [[ $first =~ $UUID4 ]] || fail "the session ID is not a version 4 UUID in lower case: $first"
  [ "$(jq '[.argv[] | select(startswith("--session-id"))] | length' <<< "$raw")" = 1 ] ||
    fail "the tab's claude was not given one --session-id=: $raw"
  jq -e '.argv[-2] | startswith("--settings=")' <<< "$raw" >/dev/null ||
    fail "the session ID does not come after the profile's flags: $raw"
  tab_argv >/dev/null
  [ "$(cat "$TMP/tab-session")" = "$first" ] || fail "tab_argv did not set the session ID aside: $(cat "$TMP/tab-session" 2>&1)"
  "$E" task new demo ABC-122 >/dev/null 2>"$TMP/err" || fail "a second task new exited non-zero: $(cat "$TMP/err")"
  second=$(last_call | sed 's/^do tab\.new //' | jq -r '.argv[-1] | ltrimstr("--session-id=")')
  [[ $second =~ $UUID4 ]] || fail "the second session ID is not a version 4 UUID in lower case: $second"
  [ "$second" != "$first" ] || fail "two starts were given one session ID: $first"
  app_closed
  "$E" task new demo ABC-123 >/dev/null 2>"$TMP/err" || fail "task new exited non-zero with the app closed: $(cat "$TMP/err")"
  jq -e --arg msg "$(first_message ABC-123)" \
    '.[-1] == $msg and (.[-2] | startswith("--session-id=")) and (.[-3] | startswith("--settings="))
     and ([.[] | select(startswith("--session-id"))] | length) == 1' "$TMP/hc-run.json" >/dev/null ||
    fail "herdr-core's claude was not given --session-id= as its last flag before the first message: $(cat "$TMP/hc-run.json")"
  third=$(jq -r '.[-2] | ltrimstr("--session-id=")' "$TMP/hc-run.json")
  [[ $third =~ $UUID4 ]] || fail "herdr-core's session ID is not a version 4 UUID in lower case: $third"
  hc_run_argv >/dev/null
  [ "$(cat "$TMP/hc-session")" = "$third" ] || fail "hc_run_argv did not set the session ID aside: $(cat "$TMP/hc-session" 2>&1)"
  [ "$(sessions_of ABC-122)" = "write-up claude $first
write-up claude $second" ] || fail "ABC-122's write-up sessions were not recorded in order: $(sessions_of ABC-122)"
  [ "$(sessions_of ABC-123)" = "write-up claude $third" ] ||
    fail "ABC-123's write-up session was not recorded: $(sessions_of ABC-123)"
}

# task build chooses the session ID of the claude it starts too, given as the
# last flag before the first message. A build agent started again gets an ID
# of its own, and each is recorded as a build session of the card.
case_task_build_gives_claude_a_session_id() {
  build_demo
  local first second
  (cd "$WT" && "$E" task build demo ABC-1) || fail "task build exited non-zero"
  agent_ran || { fail "the agent did not start"; return; }
  first=$(cat "$TMP/agent-session" 2>/dev/null)
  [[ $first =~ $UUID4 ]] || fail "the session ID is not a version 4 UUID in lower case: '$first'"
  # Seven arguments without it: it is the seventh of eight, before the first message.
  [ "$(cat "$TMP/agent-session-at" 2>/dev/null)" = '7 8' ] ||
    fail "--session-id= is not the last flag before the first message: argument $(cat "$TMP/agent-session-at" 2>&1)"
  [ "$(agent_arg 6 | cut -c1-11)" = --settings= ] && [ "$(agent_arg 7)" = "$(cat "$TMP/agent-message")" ] ||
    fail "the session ID is not between the profile's flags and the first message: $(agent_args)"
  (cd "$WT" && "$E" task build demo ABC-1) || fail "a second task build exited non-zero"
  second=$(cat "$TMP/agent-session" 2>/dev/null)
  [[ $second =~ $UUID4 ]] || fail "the second session ID is not a version 4 UUID in lower case: '$second'"
  [ "$second" != "$first" ] || fail "a build agent started again was given the session ID of the one before: $first"
  [ "$(sessions_of ABC-1)" = "build claude $first
build claude $second" ] || fail "the build sessions were not recorded in order: $(sessions_of ABC-1)"
}

# --session-id= is Claude Code's, so another harness is given none, by task
# new or by task build. Its start is recorded with no session ID.
case_task_gives_another_harness_no_session_id() {
  card_demo
  agent_stub codex
  WT=$P/demo/tasks/abc-1-x/api
  mkdir -p "$WT"
  OCNUS_HARNESS=codex "$E" task new demo ABC-122 >/dev/null 2>"$TMP/err" || fail "task new exited non-zero: $(cat "$TMP/err")"
  case $(last_call) in *'"argv":["codex"],'*) ;; *) fail "codex was not started alone: $(last_call)" ;; esac
  case $(last_call) in *session-id*) fail "task new gave codex a session ID: $(last_call)" ;; esac
  (cd "$WT" && OCNUS_HARNESS=codex "$E" task build demo ABC-1) || fail "task build exited non-zero"
  agent_ran || fail "the harness did not start"
  [ ! -e "$TMP/agent-session" ] || fail "task build gave codex a session ID: $(cat "$TMP/agent-session")"
  [ "$(cat "$TMP/agent-argc")" = 1 ] || fail "codex was given $(cat "$TMP/agent-argc") arguments, not the first message alone"
  [ "$(sessions_of ABC-122)" = 'write-up codex -' ] || fail "task new's start was not recorded with no session ID: $(sessions_of ABC-122)"
  [ "$(sessions_of ABC-1)" = 'build codex -' ] || fail "task build's start was not recorded with no session ID: $(sessions_of ABC-1)"
}

# task build --continue continues the card's newest build session by its ID,
# with --resume=<ID> where --continue stood, once ocnus has recorded one and
# Claude Code still keeps its transcript. With none recorded, as for an agent
# started before sessions were, or with its transcript gone, it is given
# --continue, as it always was. Either way it is given no new session ID, and
# no session is recorded: it is the same conversation.
case_task_build_continues_the_recorded_session() {
  build_demo; stub_core
  local first second
  (cd "$WT" && "$E" task build demo ABC-1 --continue msg) || fail "task build --continue exited non-zero with no session recorded"
  [ "$(cat "$TMP/agent-argc")" = 9 ] && [ "$(agent_arg 7)" = --continue ] && [ "$(agent_arg 8)" = -- ] && [ "$(agent_arg 9)" = msg ] ||
    fail "with no session recorded the agent was not given --continue and the message: $(agent_args)"
  [ ! -e "$TMP/agent-session" ] || fail "a continued session was given a new session ID: $(cat "$TMP/agent-session")"
  [ -z "$(sessions_of ABC-1)" ] || fail "--continue recorded a session: $(sessions_of ABC-1)"
  (cd "$WT" && "$E" task build demo ABC-1) || fail "task build exited non-zero"
  first=$(cat "$TMP/agent-session")
  (cd "$WT" && "$E" task build demo ABC-1) || fail "a second task build exited non-zero"
  second=$(cat "$TMP/agent-session")
  # Claude Code keeps neither transcript: there is nothing to continue by ID.
  (cd "$WT" && "$E" task build demo ABC-1 --continue msg) || fail "task build --continue exited non-zero with no transcript"
  [ "$(agent_arg 7)" = --continue ] && [ "$(agent_arg 8)" = -- ] && [ "$(agent_arg 9)" = msg ] ||
    fail "with no transcript the agent was not given --continue and the message: $(agent_args)"
  write_transcript "$first" "$WT" >/dev/null
  write_transcript "$second" "$WT" >/dev/null
  # Another card's session, and this card's write-up session, are not its
  # build session, however new.
  "$E" task new demo ABC-1 >/dev/null 2>"$TMP/err" || fail "task new exited non-zero: $(cat "$TMP/err")"
  write_transcript "$(last_call | sed 's/^do tab\.new //' | jq -r '.argv[-1] | ltrimstr("--session-id=")')" "$P/demo" >/dev/null
  rm -f "$TMP/agent-folder"
  (cd "$WT" && "$E" task build demo ABC-1 --continue msg) || fail "task build --continue exited non-zero"
  agent_ran || fail "the agent did not start"
  [ "$(cat "$TMP/agent-argc")" = 9 ] || fail "the agent was given $(cat "$TMP/agent-argc") arguments, not 9: $(agent_args)"
  [ "$(agent_arg 6)" = "$(usage_settings demo ABC-1 build subscription)" ] || fail "the sixth argument is '$(agent_arg 6)', not the settings"
  [ "$(agent_arg 7)" = "--resume=$second" ] ||
    fail "the agent was not given --resume= with the newest build session, $second, where --continue stood: $(agent_args)"
  [ "$(agent_arg 8)" = -- ] && [ "$(agent_arg 9)" = msg ] ||
    fail "the message is not the last argument, after --: '$(agent_arg 8)' '$(agent_arg 9)'"
  case $(agent_args) in *--continue*) fail "the agent was given --continue too: $(agent_args)" ;; esac
  [ ! -e "$TMP/agent-session" ] || fail "a continued session was given a new session ID: $(cat "$TMP/agent-session")"
  [ "$(sessions_of ABC-1 | grep -c '^build ')" = 2 ] || fail "--continue recorded a session: $(sessions_of ABC-1)"
}

# Each agent task new and task build start is recorded with the hash of the
# profile it starts on, as it is in Claude Code's agents folder then, so
# that `task log` can tell once the profile has changed since
# (cli/lib/sessions.sh). task build --continue continues the newest build
# session on the profile as it is now, so it gives that session's row the
# hash of the profile now, and records no row of its own. Another harness,
# which starts with no profile, is recorded with none.
case_task_records_the_profile_each_agent_starts_on() {
  build_demo; stub_core
  local first old
  "$E" task new demo ABC-122 >/dev/null 2>"$TMP/err" || fail "task new exited non-zero: $(cat "$TMP/err")"
  [ "$(profiles_of ABC-122)" = "write-up $(profile_sum ocnus-write-up)" ] ||
    fail "task new did not record the hash of the write-up profile: $(profiles_of ABC-122)"
  (cd "$WT" && "$E" task build demo ABC-1) || fail "task build exited non-zero"
  first=$(cat "$TMP/agent-session" 2>/dev/null)
  old=$(profile_sum ocnus-build)
  [ "$(profiles_of ABC-1)" = "build $old" ] || fail "task build did not record the hash of the build profile: $(profiles_of ABC-1)"
  # An update changes the build profile, and --continue continues the
  # session on the profile as it is now.
  profile_is ocnus-build 'The build profile, with a tool more.'
  [ "$(profile_sum ocnus-build)" != "$old" ] || fail "the build profile's hash did not change with its text"
  write_transcript "$first" "$WT" >/dev/null
  (cd "$WT" && "$E" task build demo ABC-1 --continue msg) || fail "task build --continue exited non-zero"
  [ "$(agent_arg 7)" = "--resume=$first" ] || fail "task build --continue did not continue $first: $(agent_args)"
  [ "$(profiles_of ABC-1)" = "build $(profile_sum ocnus-build)" ] ||
    fail "task build --continue did not give the session's row the hash of the profile now: $(profiles_of ABC-1)"
  agent_stub codex
  (cd "$WT" && OCNUS_HARNESS=codex "$E" task build demo ABC-1) || fail "task build exited non-zero with codex"
  [ "$(profiles_of ABC-1 | tail -n 1)" = 'build -' ] ||
    fail "another harness was recorded with a profile: $(profiles_of ABC-1)"
}

# A session that cannot be recorded never stops the agent: with no sqlite3,
# or a store that cannot be written, task build says so and starts it all the
# same, with its session ID.
case_task_build_starts_when_the_session_cannot_be_recorded() {
  build_demo
  local out
  out=$(cd "$WT" && OCNUS_SQLITE=no-such-sqlite3 "$E" task build demo ABC-1 2>&1) || fail "task build exited non-zero without sqlite3: $out"
  agent_ran || fail "the agent did not start without sqlite3"
  [[ $(cat "$TMP/agent-session" 2>/dev/null) =~ $UUID4 ]] || fail "the agent was given no session ID without sqlite3"
  case $out in *"session is not recorded"*) ;; *) fail "did not say the session is not recorded: $out" ;; esac
  rm -f "$TMP/agent-folder"
  mkdir -p "$HOME/.config/ocnus/ocnus.db"
  out=$(cd "$WT" && "$E" task build demo ABC-1 2>&1) || fail "task build exited non-zero with a store it cannot write: $out"
  agent_ran || fail "the agent did not start with a store it cannot write"
  case $out in *"could not record the agent's session"*) ;; *) fail "did not say the session was not recorded: $out" ;; esac
}
