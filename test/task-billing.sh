# Tests for the account the agents run on, the subscription or an Anthropic
# API key, and the status line that records what each session used. Sourced
# by test/run.sh.

# What the task areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/task.sh"

# --- tasks: billing ---------------------------------------------------------

# An Anthropic API key saved in the env file, as `billing key` saves it, and
# another, exported where ocnus runs, as a human's shell profile could.
SAVED_ANTHROPIC=sk-ant-api03-Saved0123456789_abc
EXPORTED_ANTHROPIC=sk-ant-api03-Exported9876543210
save_anthropic_key() {
  printf '%s\n' "$SAVED_ANTHROPIC" | "$E" billing key >/dev/null || fail "could not save an Anthropic key"
}
export_other_keys() { export ANTHROPIC_API_KEY=$EXPORTED_ANTHROPIC ANTHROPIC_AUTH_TOKEN=made-up-token; }

# The value of the --settings= argument in the JSON argv on stdin, or
# nothing when it has none.
settings_arg() { jq -r '[.[] | strings | select(startswith("--settings="))] | .[0] // empty | ltrimstr("--settings=")'; }

# Fail unless the JSON $1 has an apiKeyHelper, a command that names the
# case's copy of ocnus and not the key, and, run with sh -c as claude runs
# it, prints the saved key, while another key is exported. $2 says which run
# it was.
helper_prints_the_key() {
  local helper out
  helper=$(printf '%s' "$1" | jq -er 'select(type == "object") | .apiKeyHelper | strings' 2>/dev/null) ||
    { fail "the --settings= JSON has no apiKeyHelper ($2): $1"; return; }
  case $helper in *"$REPO/cli/ocnus"*) ;; *) fail "the apiKeyHelper does not run the case's ocnus ($2): $helper" ;; esac
  case $helper in *"$SAVED_ANTHROPIC"*) fail "the apiKeyHelper holds the key ($2): $helper" ;; esac
  out=$(ANTHROPIC_API_KEY=$EXPORTED_ANTHROPIC ANTHROPIC_AUTH_TOKEN=made-up-token sh -c "$helper" 2>&1) ||
    { fail "the apiKeyHelper exited non-zero ($2): $out"; return; }
  [ "$out" = "$SAVED_ANTHROPIC" ] || fail "the apiKeyHelper did not print the saved key ($2): $out"
}

# Fail if the saved key is anywhere the case can see what hc, herdr-app or
# the agent were given: their calls, the environment each saw, and the
# agent's arguments and environment. $1 says which run it was.
key_seen_nowhere() {
  local f
  for f in "$TMP/hc-calls.log" "$TMP/hc-env.log" "$TMP/hc-runs.jsonl" "$TMP/herdr-calls.log" "$TMP/herdr-env.log" \
      "$TMP"/agent-arg.* "$TMP/agent-environ" "$TMP/agent-anthropic"; do
    [ -e "$f" ] || continue
    ! grep -qF "$SAVED_ANTHROPIC" "$f" || fail "the saved key is in ${f##*/} ($1)"
  done
}

# Fail unless the --settings= JSON $1 is the apiKeyHelper, the hook behind
# the agent's permission prompts, the rules hook, the turn hooks, the
# subagent hooks and the statusLine alone, whose command is usage_line's for
# the space $2, the card $3 and the phase $4 on the account api. $5 says
# which run it was.
helper_and_line() {
  jq -e --arg line "$(usage_line "$2" "$3" "$4" api)" \
    'keys == ["apiKeyHelper", "hooks", "statusLine"]
     and (.hooks | keys) == ["PermissionRequest", "PostToolBatch", "PostToolUse", "PostToolUseFailure", "PreToolUse", "SessionStart", "Stop", "StopFailure", "SubagentStart", "SubagentStop", "UserPromptSubmit"]
     and .statusLine == {type: "command", command: $line}' <<< "$1" >/dev/null 2>&1 ||
    fail "the --settings= JSON is not the apiKeyHelper, the permission hook, the rules hook, the turn hooks, the subagent hooks and the statusLine for $3 on api ($5): $1"
}

# With billing on api, the write-up agent runs on the saved key: claude
# starts through env's words, with the profile's flags as on the
# subscription, and one --settings= whose apiKeyHelper asks ocnus for the
# key, beside the permission hook and the statusLine with the card's words
# and the account, api. Neither the key nor an exported one is in an
# argument, or the environment, of hc, herdr-app or claude. With the app
# open, the tab's argv says so; with it closed, the argv herdr-core runs is
# run from env on, as the login shell around it would, with another key
# exported.
case_task_new_runs_on_the_api_key() {
  card_demo
  agent_stub claude
  save_anthropic_key
  "$E" billing api >/dev/null || fail "billing api exited non-zero"
  export_other_keys
  local mcp="--mcp-config=$REPO/agents/linear-mcp.json" argv cmd
  "$E" task new demo ABC-122 >/dev/null || fail "task new exited non-zero"
  argv=$(tab_argv)
  jq -e --argjson env "$(no_anthropic ABC-122)" --arg mcp "$mcp" \
    '.[:7] == $env and .[7:12] == ["--agent=ocnus-write-up", "--strict-mcp-config", $mcp, "--model=opus", "--effort=xhigh"]
     and length == 13 and (.[12] | startswith("--settings="))' <<< "$argv" >/dev/null ||
    fail "the tab does not start claude on its profile with an apiKeyHelper: $argv"
  helper_prints_the_key "$(settings_arg <<< "$argv")" "the app open"
  helper_and_line "$(settings_arg <<< "$argv")" demo ABC-122 write-up "the app open"
  key_seen_nowhere "the app open"
  app_closed
  "$E" task new demo ABC-123 >/dev/null || fail "task new exited non-zero with the app closed"
  argv=$(hc_run_argv)
  jq -e --argjson env "$(no_anthropic ABC-123)" --arg mcp "$mcp" --arg msg "$(first_message ABC-123)" \
    'index("env") as $i | $i != null and .[$i:$i + 7] == $env
     and .[$i + 7:$i + 12] == ["--agent=ocnus-write-up", "--strict-mcp-config", $mcp, "--model=opus", "--effort=xhigh"]
     and (.[$i + 12] | startswith("--settings=")) and .[$i + 13:] == [$msg]' <<< "$argv" >/dev/null || {
    fail "herdr-core does not start claude on its profile with an apiKeyHelper: $argv"
    return
  }
  helper_prints_the_key "$(settings_arg <<< "$argv")" "the app closed"
  helper_and_line "$(settings_arg <<< "$argv")" demo ABC-123 write-up "the app closed"
  eval "cmd=($(jq -r '.[index("env"):] | @sh' <<< "$argv"))"
  # shellcheck disable=SC2016
  sh -c '"$@"' sh "${cmd[@]}" || fail "the agent's command exited non-zero"
  [ "$(cat "$TMP/agent-anthropic" 2>/dev/null)" = 'unset|unset' ] ||
    fail "the agent was started with the Anthropic variables: $(cat "$TMP/agent-anthropic" 2>/dev/null)"
  case $(agent_arg 6) in --settings=*) ;; *) fail "the agent's sixth argument is not --settings=: $(agent_arg 6)" ;; esac
  key_seen_nowhere "the app closed"
}

# With billing on api, the build agent runs on the saved key, as the
# write-up agent does, with the statusLine in the same --settings=, and so
# does a session continued with --continue.
case_task_build_runs_on_the_api_key() {
  build_demo
  save_anthropic_key
  "$E" billing api >/dev/null || fail "billing api exited non-zero"
  export_other_keys
  (cd "$WT" && "$E" task build demo ABC-1) || fail "task build exited non-zero"
  agent_ran || { fail "the agent did not start"; return; }
  [ "$(cat "$TMP/agent-argc")" = 7 ] || fail "the agent was given $(cat "$TMP/agent-argc") arguments, not 7"
  [ "$(agent_arg 1)" = --agent=ocnus-build ] || fail "the first argument is '$(agent_arg 1)'"
  [ "$(agent_arg 2)" = --strict-mcp-config ] || fail "the second argument is '$(agent_arg 2)'"
  [ "$(agent_arg 3)" = "--mcp-config=$REPO/agents/linear-mcp.json" ] || fail "the third argument is '$(agent_arg 3)'"
  [ "$(agent_arg 4)" = --model=opus ] || fail "the fourth argument is '$(agent_arg 4)'"
  [ "$(agent_arg 5)" = --effort=xhigh ] || fail "the fifth argument is '$(agent_arg 5)'"
  case $(agent_arg 6) in --settings=*) ;; *) fail "the sixth argument is not --settings=: $(agent_arg 6)" ;; esac
  [ "$(agent_arg 7)" = "$(cat "$TMP/agent-message")" ] || fail "the first message is not the last argument"
  case $(agent_arg 7) in *"Linear card ABC-1"*) ;; *) fail "the last argument is not the first message: $(agent_arg 7)" ;; esac
  [ "$(cat "$TMP/agent-anthropic" 2>/dev/null)" = 'unset|unset' ] ||
    fail "the agent was started with the Anthropic variables: $(cat "$TMP/agent-anthropic" 2>/dev/null)"
  helper_prints_the_key "$(agent_arg 6 | sed 's/^--settings=//')" "task build"
  helper_and_line "$(agent_arg 6 | sed 's/^--settings=//')" demo ABC-1 build "task build"
  key_seen_nowhere "task build"
  (cd "$WT" && "$E" task build demo ABC-1 --continue msg) || fail "task build --continue exited non-zero"
  [ "$(cat "$TMP/agent-argc")" = 9 ] || fail "the continued agent was given $(cat "$TMP/agent-argc") arguments, not 9"
  case $(agent_arg 6) in --settings=*) ;; *) fail "the continued agent's sixth argument is not --settings=: $(agent_arg 6)" ;; esac
  [ "$(agent_arg 7)" = --continue ] && [ "$(agent_arg 8)" = -- ] && [ "$(agent_arg 9)" = msg ] ||
    fail "the session was not continued with the message: '$(agent_arg 7)' '$(agent_arg 8)' '$(agent_arg 9)'"
  [ "$(cat "$TMP/agent-anthropic" 2>/dev/null)" = 'unset|unset' ] ||
    fail "the agent was continued with the Anthropic variables: $(cat "$TMP/agent-anthropic" 2>/dev/null)"
  helper_prints_the_key "$(agent_arg 6 | sed 's/^--settings=//')" "task build --continue"
  helper_and_line "$(agent_arg 6 | sed 's/^--settings=//')" demo ABC-1 build "task build --continue"
  key_seen_nowhere "task build --continue"
}

# On the subscription, a saved key changes nothing: the one --settings= is
# the permission hook and the statusLine alone, with no apiKeyHelper, and the
# key is nowhere the agents see, for task build or task new.
case_task_build_leaves_the_key_out_on_the_subscription() {
  build_demo
  stub_core
  save_anthropic_key
  "$E" billing subscription >/dev/null || fail "billing subscription exited non-zero"
  (cd "$WT" && "$E" task build demo ABC-1) || fail "task build exited non-zero"
  agent_ran || { fail "the agent did not start"; return; }
  [ "$(cat "$TMP/agent-argc")" = 7 ] || fail "the agent was given $(cat "$TMP/agent-argc") arguments, not 7"
  [ "$(agent_args | grep -c -e '^--settings')" = 1 ] && [ "$(agent_arg 6)" = "$(usage_settings demo ABC-1 build subscription)" ] ||
    fail "the agent was not given the permission hook and the statusLine alone: $(agent_args)"
  case $(agent_args) in *apiKeyHelper*) fail "the agent was given an apiKeyHelper: $(agent_args)" ;; esac
  [ "$(cat "$TMP/agent-anthropic" 2>/dev/null)" = 'unset|unset' ] ||
    fail "the agent was started with the Anthropic variables: $(cat "$TMP/agent-anthropic" 2>/dev/null)"
  key_seen_nowhere "task build"
  : > "$TMP/herdr-calls.log"
  "$E" task new demo ABC-122 >/dev/null || fail "task new exited non-zero"
  [ "--settings=$(tab_argv | settings_arg)" = "$(usage_settings demo ABC-122 write-up subscription)" ] ||
    fail "task new gave claude more than the permission hook and the statusLine on the subscription: $(tab_argv)"
  [ "$(tab_argv | jq -c 'length')" = 13 ] || fail "task new's tab does not start claude as on the subscription: $(tab_argv)"
  key_seen_nowhere "task new"
}

# With billing on api and no key saved, task new stops before anything is
# opened or started, with the app open or closed, and says how to save one.
case_task_new_stops_on_api_with_no_key() {
  card_demo
  "$E" billing api >/dev/null || fail "billing api exited non-zero"
  export_other_keys
  "$E" task new demo ABC-122 >/dev/null 2>"$TMP/err" && fail "task new exited zero on api with no key saved"
  grep -qF 'ocnus billing key' "$TMP/err" || fail "did not say how to save a key: $(cat "$TMP/err")"
  [ "$(tab_calls)" = 0 ] || fail "opened a tab"
  ! grep -q '^do ' "$TMP/herdr-calls.log" || fail "asked Herdr to do something: $(cat "$TMP/herdr-calls.log")"
  app_closed
  "$E" task new demo ABC-122 >/dev/null 2>"$TMP/err" && fail "task new exited zero on api with no key saved, the app closed"
  grep -qF 'ocnus billing key' "$TMP/err" || fail "did not say how to save a key with the app closed: $(cat "$TMP/err")"
  [ "$(hc_runs)" = 0 ] || fail "started an agent in herdr-core: $(hc_calls)"
  start_logged ABC-122 && fail "recorded a start"
}

# The same for task build, and for a session it would continue.
case_task_build_stops_on_api_with_no_key() {
  build_demo
  "$E" billing api >/dev/null || fail "billing api exited non-zero"
  export_other_keys
  (cd "$WT" && "$E" task build demo ABC-1) >/dev/null 2>"$TMP/err" && fail "task build exited zero on api with no key saved"
  grep -qF 'ocnus billing key' "$TMP/err" || fail "did not say how to save a key: $(cat "$TMP/err")"
  (cd "$WT" && "$E" task build demo ABC-1 --continue msg) >/dev/null 2>"$TMP/err" &&
    fail "task build --continue exited zero on api with no key saved"
  grep -qF 'ocnus billing key' "$TMP/err" || fail "--continue did not say how to save a key: $(cat "$TMP/err")"
  agent_ran && fail "the agent started"
}

# --- tasks: the usage status line -------------------------------------------

# Fail unless the --settings= JSON $1 gives claude the statusLine that saves
# the usage limits and records what the session used as the card $4's of the
# space $3, in the phase $5, on the account $6, and the command in it, run
# with sh -c as claude runs it and handed a status line JSON on stdin, exits
# zero, prints nothing, saves the limits for `usage --json` and records the
# session as that card's, from anywhere and with no OCNUS_HOME of its own.
# $2 says which run it was.
#   status_line_saves_the_usage <JSON> <which run> <space> <card> <phase> <account>
status_line_saves_the_usage() {
  local line out now
  line=$(printf '%s' "$1" | jq -er '.statusLine | select(.type == "command") | .command | strings' 2>/dev/null) ||
    { fail "the --settings= JSON has no statusLine command ($2): $1"; return; }
  [ "$line" = "$(usage_line "$3" "$4" "$5" "$6")" ] ||
    fail "the statusLine does not run the case's ocnus usage record with the card's words ($2): $line"
  rm -f "$(usage_file)" "$(cost_file)"
  now=$(date +%s)
  out=$(status_json 37 $((now + 3600)) 64 $((now + 86400)) | jq -c --arg t "$TMP/t.jsonl" '.transcript_path = $t' |
    (cd / && env -u OCNUS_HOME sh -c "$line") 2>&1) ||
    { fail "the statusLine exited non-zero ($2): $out"; return; }
  [ -z "$out" ] || fail "the statusLine printed something ($2): $out"
  jq -e '.five_hour.used == 37 and .seven_day.used == 64' <<< "$("$E" usage --json 2>&1)" >/dev/null ||
    fail "the statusLine did not save the usage ($2): $("$E" usage --json 2>&1)"
  [ "$(cost_q "select space || ' ' || card || ' ' || phase from sessions where id = '0b1c2d3e';")" = "$3 $4 $5" ] ||
    fail "the statusLine did not record the session as $4's ($2): $(cost_q 'select * from sessions;')"
}

# On the subscription, the write-up agent starts with a --settings= whose
# statusLine saves the usage limits Claude Code hands it, after the profile's
# flags, in the tab the app opens and in the terminal herdr-core starts.
case_task_new_gives_the_agent_the_usage_status_line() {
  card_demo
  "$E" task new demo ABC-122 >/dev/null 2>"$TMP/err" || fail "task new exited non-zero: $(cat "$TMP/err")"
  [ "$(tab_argv | jq -r '.[-1]')" = "$(usage_settings demo ABC-122 write-up subscription)" ] && [ "$(tab_argv | jq -r '.[-2]')" = --effort=xhigh ] ||
    fail "the agent did not start with the statusLine after its profile's flags: $(tab_argv)"
  status_line_saves_the_usage "$(tab_argv | settings_arg)" "the app open" demo ABC-122 write-up subscription
  app_closed
  "$E" task new demo ABC-123 >/dev/null 2>"$TMP/err" || fail "task new exited non-zero with the app closed: $(cat "$TMP/err")"
  jq -e --arg usage "$(usage_settings demo ABC-123 write-up subscription)" '.[-2] == $usage and .[-3] == "--effort=xhigh"' <<< "$(hc_run_argv)" >/dev/null ||
    fail "herdr-core did not start the agent with the statusLine before its first message: $(hc_run_argv)"
  status_line_saves_the_usage "$(hc_run_argv | settings_arg)" "the app closed" demo ABC-123 write-up subscription
}

# On the subscription, the build agent starts with the statusLine too, and
# so does a session continued with --continue.
case_task_build_gives_the_agent_the_usage_status_line() {
  build_demo
  (cd "$WT" && "$E" task build demo ABC-1) || fail "task build exited non-zero"
  agent_ran || { fail "the agent did not start"; return; }
  [ "$(agent_arg 6)" = "$(usage_settings demo ABC-1 build subscription)" ] || fail "the agent did not start with the statusLine: $(agent_args)"
  status_line_saves_the_usage "$(agent_arg 6 | sed 's/^--settings=//')" "task build" demo ABC-1 build subscription
  (cd "$WT" && "$E" task build demo ABC-1 --continue msg) || fail "task build --continue exited non-zero"
  [ "$(agent_arg 6)" = "$(usage_settings demo ABC-1 build subscription)" ] || fail "the continued agent did not have the statusLine: $(agent_args)"
}

# While the host is recorded, the hooks and the statusLine are in one
# --settings=, for task new and task build.
case_task_agents_get_the_hooks_and_the_status_line_in_one_settings() {
  build_demo; stub_core; host_recording_on
  local f
  "$E" task new demo ABC-122 >/dev/null 2>"$TMP/err" || fail "task new exited non-zero: $(cat "$TMP/err")"
  [ "$(tab_argv | jq '[.[] | select(startswith("--settings="))] | length')" = 1 ] ||
    fail "task new gave claude more than one --settings=: $(tab_argv)"
  f=$(marks_file ABC-122 write-up)
  [ "$(tab_argv | jq -r '.[]' | hooks_in)" = "$(want_hooks "$f")" ] || fail "task new's agent lost its hooks: $(tab_argv)"
  tab_argv | settings_arg | jq -e 'keys == ["hooks", "statusLine"]' >/dev/null ||
    fail "task new's --settings= is not the hooks and the statusLine: $(tab_argv | settings_arg)"
  status_line_saves_the_usage "$(tab_argv | settings_arg)" "task new" demo ABC-122 write-up subscription
  (cd "$WT" && "$E" task build demo ABC-1) || fail "task build exited non-zero"
  [ "$(cat "$TMP/agent-argc")" = 7 ] && [ "$(agent_args | grep -c -e '^--settings=')" = 1 ] ||
    fail "task build did not give claude one --settings=: $(agent_args)"
  [ "$(agent_args | hooks_in)" = "$(want_hooks "$(marks_file ABC-1 build)")" ] || fail "task build's agent lost its hooks: $(agent_args)"
  status_line_saves_the_usage "$(agent_arg 6 | sed 's/^--settings=//')" "task build" demo ABC-1 build subscription
}

# On the API there are no usage limits to read, but each agent's statusLine
# records what its session used all the same, as spend: both agents get it,
# with the account api, whether the host is recorded or not. It is in the
# one --settings= that holds the apiKeyHelper and the hooks, the permission
# hook among them, since Claude Code reads only the last one it is given.
case_task_agents_get_the_status_line_on_api() {
  build_demo; stub_core
  save_anthropic_key
  "$E" billing api >/dev/null || fail "billing api exited non-zero"
  local rec keys='["apiKeyHelper", "hooks", "statusLine"]'
  for rec in off on; do
    [ "$rec" = off ] || host_recording_on
    : > "$TMP/herdr-calls.log"
    "$E" task new demo ABC-122 >/dev/null 2>"$TMP/err" || fail "task new exited non-zero, recording $rec: $(cat "$TMP/err")"
    [ "$(tab_argv | jq '[.[] | select(startswith("--settings="))] | length')" = 1 ] ||
      fail "task new gave claude more than one --settings= on the API, recording $rec: $(tab_argv)"
    tab_argv | settings_arg | jq -e "keys == $keys" >/dev/null ||
      fail "task new's --settings= on the API is not $keys, recording $rec: $(tab_argv | settings_arg)"
    helper_prints_the_key "$(tab_argv | settings_arg)" "task new, recording $rec"
    status_line_saves_the_usage "$(tab_argv | settings_arg)" "task new, recording $rec" demo ABC-122 write-up api
    (cd "$WT" && "$E" task build demo ABC-1) || fail "task build exited non-zero, recording $rec"
    [ "$(cat "$TMP/agent-argc")" = 7 ] && [ "$(agent_args | grep -c -e '^--settings=')" = 1 ] ||
      fail "task build did not give claude one --settings= on the API, recording $rec: $(agent_args)"
    agent_arg 6 | sed 's/^--settings=//' | jq -e "keys == $keys" >/dev/null ||
      fail "task build's --settings= on the API is not $keys, recording $rec: $(agent_arg 6)"
    helper_prints_the_key "$(agent_arg 6 | sed 's/^--settings=//')" "task build, recording $rec"
    status_line_saves_the_usage "$(agent_arg 6 | sed 's/^--settings=//')" "task build, recording $rec" demo ABC-1 build api
  done
  [ "$(tab_argv | jq -r '.[]' | hooks_in)" = "$(want_hooks "$(marks_file ABC-122 write-up)")" ] ||
    fail "task new's agent lost its hooks on the API: $(tab_argv)"
  [ "$(agent_args | hooks_in)" = "$(want_hooks "$(marks_file ABC-1 build)")" ] || fail "task build's agent lost its hooks on the API: $(agent_args)"
}
