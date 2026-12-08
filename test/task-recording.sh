# Tests for the agents while the host is recorded: waking the recorder as an
# agent starts, and the hooks that mark the agent's time. Sourced by
# test/run.sh.

# What the task areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/task.sh"

# --- tasks: waking the recorder ---------------------------------------------

# The call that starts the recorder in herdr-core, in the host folder.
wake_line() {
  printf 'run --bg --no-parent --rm --name ocnus-host --cwd %s -- %s host record' \
    "$HOME/.config/ocnus/host" "$REPO/cli/ocnus"
}

case_task_new_starts_no_recorder_while_off() {
  card_demo
  "$E" task new demo ABC-122 >/dev/null 2>"$TMP/err" || fail "task new exited non-zero: $(cat "$TMP/err")"
  app_closed
  "$E" task new demo ABC-123 >/dev/null 2>"$TMP/err" || fail "task new exited non-zero with the app closed: $(cat "$TMP/err")"
  [ -z "$(recorder_runs)" ] || fail "started the recorder while recording is off: $(recorder_runs)"
  [ ! -e "$HOME/.config/ocnus/host" ] || fail "made the host folder"
}

case_task_new_wakes_the_recorder() {
  card_demo; host_recording_on
  "$E" task new demo ABC-122 >/dev/null 2>"$TMP/err" || fail "task new exited non-zero: $(cat "$TMP/err")"
  [ "$(recorder_runs)" = "$(wake_line)" ] || fail "did not wake the recorder once: $(hc_calls)"
  # With the app closed, after the agent's own terminal has started.
  : > "$TMP/hc-calls.log"
  app_closed
  "$E" task new demo ABC-123 >/dev/null 2>"$TMP/err" || fail "task new exited non-zero with the app closed: $(cat "$TMP/err")"
  [ "$(recorder_runs)" = "$(wake_line)" ] || fail "did not wake the recorder once with the app closed: $(hc_calls)"
  [ "$(hc_calls | grep '^run ' | tail -n 1)" = "$(wake_line)" ] || fail "woke the recorder before the agent started: $(hc_calls)"
}

case_task_start_wakes_the_recorder() {
  task_demo api; host_recording_on
  "$E" task start demo ABC-1 >/dev/null 2>"$TMP/err" || fail "task start exited non-zero: $(cat "$TMP/err")"
  [ "$(recorder_runs)" = "$(wake_line)" ] || fail "did not wake the recorder once: $(hc_calls)"
}

case_task_build_wakes_the_recorder() {
  build_demo; stub_core; host_recording_on
  (cd "$WT" && "$E" task build demo ABC-1) || fail "task build exited non-zero"
  agent_ran || fail "the agent did not start"
  [ "$(recorder_runs)" = "$(wake_line)" ] || fail "did not wake the recorder once: $(hc_calls)"
}

case_task_new_goes_on_when_the_recorder_cannot_start() {
  card_demo; host_recording_on
  # herdr-core refuses the recorder, as it does while one already runs
  # under its name.
  mv "$TMP/bin/hc" "$TMP/bin/hc-core"
  cat > "$TMP/bin/hc" <<EOF
#!/usr/bin/env bash
case " \$* " in
  *" --name ocnus-host "*)
    echo "\$*" >> "$TMP/hc-calls.log"
    echo 'error: a live terminal is already called ocnus-host' >&2
    exit 1 ;;
esac
exec "$TMP/bin/hc-core" "\$@"
EOF
  chmod +x "$TMP/bin/hc"
  local out
  out=$("$E" task new demo ABC-122 2>&1) || fail "task new exited non-zero: $out"
  [ -n "$(recorder_runs)" ] || fail "did not try to wake the recorder: $(hc_calls)"
  case $out in *"Started ABC-122"*) ;; *) fail "did not say the agent started: $out" ;; esac
  case $out in *ocnus-host* | *"already called"*) fail "said something about the recorder: $out" ;; esac
  start_logged ABC-122 || fail "the start was not recorded: $("$E" task log demo ABC-122 2>&1)"
}

# --- tasks: marking the agent's time while recording ------------------------

# While recording is on, the write-up agent starts with hooks that mark its
# time in its card's write-up marks file, each running host-mark, in the tab
# the app opens and in the terminal herdr-core starts. Each hook's command
# runs as a shell runs it, and writes its mark; the hook behind a permission
# prompt, which is beside them, writes none.
case_task_new_marks_the_agents_time_while_recording() {
  card_demo; host_recording_on
  local f c
  f=$(marks_file ABC-122 write-up)
  "$E" task new demo ABC-122 >/dev/null 2>"$TMP/err" || fail "task new exited non-zero: $(cat "$TMP/err")"
  [ "$(tab_argv | jq -r '.[]' | hooks_in)" = "$(want_hooks "$f")" ] ||
    fail "the agent did not start with the hooks: $(diff <(want_hooks "$f") <(tab_argv | jq -r '.[]' | hooks_in))"
  [ "$(tab_argv | jq -r '.[-2]' | cut -c1-9)" = --effort= ] && [ "$(tab_argv | jq -r '.[-1]' | cut -c1-11)" = --settings= ] ||
    fail "the hooks are not last, after the profile's flags: $(tab_argv)"
  [ -d "${f%/*}" ] && [ ! -e "$f" ] || fail "did not make the space's marks folder alone: $(find "$HOME/.config/ocnus/host")"
  while IFS= read -r c; do
    sh -c "${c#* * command }" </dev/null || fail "the hook failed: $c"
  done <<< "$(tab_argv | jq -r '.[]' | hooks_in)"
  [ "$(cut -d' ' -f1 "$f" 2>&1 | tr '\n' ' ')" = 'start prompt pre post post ask stop stop stop ' ] ||
    fail "the hooks did not write their marks: $(cat "$f" 2>&1)"
  app_closed
  : > "$TMP/hc-runs.jsonl"
  "$E" task new demo ABC-123 >/dev/null 2>"$TMP/err" || fail "task new exited non-zero with the app closed: $(cat "$TMP/err")"
  [ "$(head -n 1 "$TMP/hc-runs.jsonl" | jq -r '.[]' | hooks_in)" = "$(want_hooks "$(marks_file ABC-123 write-up)")" ] ||
    fail "the agent herdr-core started did not have the hooks: $(head -n 1 "$TMP/hc-runs.jsonl")"
}

# While recording is on, the build agent starts with hooks that mark its
# time in its card's build marks file, when it starts and when it is
# continued.
case_task_build_marks_the_agents_time_while_recording() {
  build_demo; stub_core; host_recording_on
  local f
  f=$(marks_file ABC-1 build)
  (cd "$WT" && "$E" task build demo abc-1) || fail "task build exited non-zero"
  agent_ran || fail "the agent did not start"
  [ "$(agent_args | hooks_in)" = "$(want_hooks "$f")" ] ||
    fail "the agent did not start with the hooks: $(diff <(want_hooks "$f") <(agent_args | hooks_in))"
  [ "$(cat "$TMP/agent-argc")" = 7 ] && [ "$(agent_arg 6 | cut -c1-11)" = --settings= ] ||
    fail "the hooks are not after the profile's flags: $(agent_args)"
  (cd "$WT" && "$E" task build demo ABC-1 --continue msg) || fail "task build --continue exited non-zero"
  [ "$(agent_args | hooks_in)" = "$(want_hooks "$f")" ] ||
    fail "the continued agent did not have the hooks: $(agent_args)"
  [ "$(agent_arg 7)" = --continue ] && [ "$(agent_arg 8)" = -- ] && [ "$(agent_arg 9)" = msg ] ||
    fail "the hooks are not before --continue: $(agent_args)"
}

# While recording is off, the agent starts with none of the hooks that mark
# its time, only the one behind its permission prompts, and no marks folder
# is made.
case_task_new_adds_no_hooks_while_off() {
  card_demo
  "$E" task new demo ABC-122 >/dev/null 2>"$TMP/err" || fail "task new exited non-zero: $(cat "$TMP/err")"
  [ "$(tab_argv | jq -r '.[-1]')" = "$(usage_settings demo ABC-122 write-up subscription)" ] || fail "the agent started with hooks that mark its time: $(tab_argv)"
  [ ! -e "$HOME/.config/ocnus/host" ] || fail "made the host folder: $(find "$HOME/.config/ocnus/host")"
  agent_stub claude
  WT=$P/demo/tasks/abc-1-x/api
  mkdir -p "$WT"
  (cd "$WT" && "$E" task build demo ABC-1) || fail "task build exited non-zero"
  agent_ran || fail "the build agent did not start"
  [ "$(agent_args | grep -e --settings)" = "$(usage_settings demo ABC-1 build subscription)" ] ||
    fail "the build agent started with hooks that mark its time: $(agent_args)"
}

# Another harness has no Claude Code hooks, so its agent starts with none,
# and its steps have no split.
case_task_build_adds_no_hooks_for_another_harness() {
  build_demo; stub_core; host_recording_on
  agent_stub codex
  (cd "$WT" && OCNUS_HARNESS=codex "$E" task build demo ABC-1) || fail "task build exited non-zero"
  agent_ran || fail "the agent did not start"
  [ "$(cat "$TMP/agent-argc")" = 1 ] || fail "codex was given flags: $(agent_args)"
  [ ! -e "$HOME/.config/ocnus/host/marks" ] || fail "made a marks folder: $(find "$HOME/.config/ocnus/host/marks")"
}
