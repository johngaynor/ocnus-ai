# Tests for setup: the justfile recipe `task start` runs in each new
# worktree when setup is on, in the task's tab. Sourced by test/run.sh.

# What the task areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/task.sh"

# --- tasks: setup -----------------------------------------------------------

case_task_start_leaves_setup_off() {
  stub_just; task_demo api; give_setup api
  linear_answers "$(card_answer ABC-1 X feat)" "$(card_answer ABC-2 Y feat)"
  out=$("$E" task start demo ABC-1) || fail "task start exited non-zero"
  [ -d "$T/abc-1-x/api" ] || fail "no worktree"
  [ "$(last_call)" = "$(start_tab abc-1-x "$T/abc-1-x/api")" ] || fail "did not open the tab with the agent alone: $(last_call)"
  case $out in *"setup     not run"*"OCNUS_SETUP=1"*) ;; *) fail "did not say setup is off: $out" ;; esac
  case $out in *"running in the tab"*) fail "said setup is running: $out" ;; esac
  # Only 1 turns it on.
  OCNUS_SETUP=0 "$E" task start demo ABC-2 >/dev/null || fail "task start exited non-zero with OCNUS_SETUP=0"
  [ "$(tab_line)" = "ocnus task build demo ABC-2" ] || fail "OCNUS_SETUP=0 put setup in the tab: $(tab_line)"
}

case_task_start_turns_setup_on_from_the_env_file() {
  stub_just; task_demo api; give_setup api
  mkdir -p "$(dirname "$(env_file)")"
  echo 'OCNUS_SETUP=1' > "$(env_file)"; chmod 600 "$(env_file)"
  "$E" task start demo ABC-1 >/dev/null || fail "task start exited non-zero"
  [ "$(tab_line)" = "just setup && ocnus task build demo ABC-1" ] || fail "the env file did not turn setup on: $(tab_line)"
}

case_task_start_runs_setup_one_repo() {
  setup_on
  stub_just; task_demo api; give_setup api
  out=$("$E" task start demo ABC-1) || fail "task start exited non-zero"
  [ "$(tab_line)" = "just setup && ocnus task build demo ABC-1" ] || fail "wrong line for the tab: $(tab_line)"
  case $out in *"setup     api (running in the tab)"*) ;; *) fail "did not report setup: $out" ;; esac
}

# How `task start` asks herdr-core for demo's tabs, to find a write-up
# session to put away, which asks about no terminal of its own.
SPACE_TABS_READ='ls --json --label ocnus.space=demo'

# Setup goes to the new tab as part of its command, never typed into it, and
# the terminal tab.new names is the one hc labels.
case_task_start_sends_setup_to_the_new_tab() {
  setup_on
  stub_just; task_demo api; give_setup api
  stand_in "$TMP/bin/herdr-app" <<EOF
#!/usr/bin/env bash
echo "\$*" >> "$TMP/herdr-calls.log"
[ "\$1" = status ] && echo '  "layout": "test",'
[ "\$2" = tab.new ] && printf '{\n  "space": "sp1",\n  "tab": "tb1",\n  "terminal": "t42"\n}\n'
exit 0
EOF
  "$E" task start demo ABC-1 >/dev/null || fail "task start exited non-zero"
  [ "$(last_call)" = "$(start_tab abc-1-x "$T/abc-1-x/api" 'just setup && ocnus task build demo ABC-1')" ] ||
    fail "the tab does not run setup, then the agent: $(last_call)"
  [ "$(hc_calls | grep -v '^server ' | grep -vxF "$SPACE_TABS_READ")" = "label t42 $TASK_LABELS" ] ||
    fail "did not label the terminal tab.new named, and only that: $(hc_calls)"
}

case_task_start_runs_setup_several_repos() {
  setup_on
  stub_just; task_demo api web docs; give_setup api; give_setup docs
  out=$("$E" task start demo ABC-1) || fail "task start exited non-zero"
  [ "$(tab_line)" = "(cd ./'api' && just setup) && (cd ./'docs' && just setup) && ocnus task build demo ABC-1" ] || fail "wrong line for the tab: $(tab_line)"
  case $out in *"setup     web skipped: no justfile"*) ;; *) fail "did not report the skipped repo: $out" ;; esac
  case $out in *"setup     docs (running in the tab)"*) ;; *) fail "did not report docs: $out" ;; esac
}

# ocnus's own repo provides what it asks of others: with its justfile, a
# task on it runs `just setup` in the tab and skips nothing. Without the file,
# give_setup would fall back to its own recipe, so the case checks first.
case_task_start_runs_ocnus_own_setup() {
  setup_on
  [ -f "$ROOT/justfile" ] || { fail "ocnus has no justfile at its root"; return; }
  stub_just; task_demo ocnus; give_setup ocnus "$(cat "$ROOT/justfile")"
  out=$("$E" task start demo ABC-1) || fail "task start exited non-zero"
  [ "$(tab_line)" = "just setup && ocnus task build demo ABC-1" ] || fail "did not run just setup in the tab: $(tab_line)"
  case $out in *"setup     ocnus (running in the tab)"*) ;; *) fail "did not report setup: $out" ;; esac
  case $out in *skipped*) fail "said setup was skipped: $out" ;; esac
}

case_task_start_skips_setup_without_a_recipe() {
  setup_on
  stub_just; task_demo api; give_setup api 'setup-db:\n\techo\npresetup:\n\techo\n'
  out=$("$E" task start demo ABC-1) || fail "task start exited non-zero"
  [ "$(tab_line)" = "ocnus task build demo ABC-1" ] || fail "put setup in the tab: $(tab_line)"
  case $out in *"setup     api skipped: its justfile has no setup recipe"*) ;; *) fail "did not say why: $out" ;; esac
}

case_task_start_skips_an_unreadable_justfile() {
  setup_on
  stub_just; task_demo api; give_setup api 'BROKEN\nsetup:\n\techo\n'
  out=$("$E" task start demo ABC-1) || fail "task start exited non-zero"
  [ "$(tab_line)" = "ocnus task build demo ABC-1" ] || fail "put setup in the tab: $(tab_line)"
  case $out in *"setup     api skipped: its justfile could not be read by just"*) ;; *) fail "did not say why: $out" ;; esac
}

case_task_start_ignores_a_parent_justfile() {
  setup_on
  export OCNUS_HOME=$TMP/outer
  mkdir -p "$OCNUS_HOME"
  printf 'setup:\n\techo\n' > "$OCNUS_HOME/justfile"
  stub_just; task_demo api
  out=$("$E" task start demo ABC-1) || fail "task start exited non-zero"
  [ -d "$OCNUS_HOME/spaces/demo/tasks/abc-1-x/api" ] || fail "no worktree"
  [ "$(tab_line)" = "ocnus task build demo ABC-1" ] || fail "ran a justfile from above the task: $(tab_line)"
  case $out in *"setup     api skipped: no justfile"*) ;; *) fail "did not report the skip: $out" ;; esac
}

case_task_start_quotes_repo_names() {
  setup_on
  stub_just; task_demo "my api" "it's"; give_setup "my api"; give_setup "it's"
  "$E" task start demo ABC-1 >/dev/null || fail "task start exited non-zero"
  [ "$(tab_line)" = "(cd ./'my api' && just setup) && (cd ./'it'\\''s' && just setup) && ocnus task build demo ABC-1" ] || fail "wrong line for the tab: $(tab_line)"
}

case_task_start_without_just() {
  setup_on
  task_demo api; give_setup api
  out=$("$E" task start demo ABC-1) || fail "task start exited non-zero without just"
  [ -d "$T/abc-1-x/api" ] || fail "no worktree"
  [ "$(tab_line)" = "ocnus task build demo ABC-1" ] || fail "put setup in the tab: $(tab_line)"
  case $out in *"just is not installed"*"https://just.systems"*) ;; *) fail "did not say just is missing: $out" ;; esac
}

# Without hc, Herdr is not installed, setup or not: task start stops before it
# makes anything, and says how to install Herdr.
case_task_start_without_hc() {
  setup_on
  stub_just; task_demo api; give_setup api
  hide_cmd hc
  "$E" task start demo ABC-1 >"$TMP/out" 2>"$TMP/err" && fail "task start exited zero without hc"
  grep -qF 'curl -fsSL https://releases.herdr.dev/app/install.sh | sh' "$TMP/err" || fail "did not give the install line: $(cat "$TMP/err")"
  nothing_started "no hc"
  case $(cat "$TMP/out") in *"running in the tab"* | *"starting in the tab"*) fail "said setup or the agent is running: $(cat "$TMP/out")" ;; esac
}

# tab.new names no terminal: the tab runs setup and the agent all the same,
# since they are its command, and only the labels are missing.
case_task_start_without_a_terminal() {
  setup_on
  stub_just; task_demo api; give_setup api
  stand_in "$TMP/bin/herdr-app" <<EOF
#!/usr/bin/env bash
echo "\$*" >> "$TMP/herdr-calls.log"
[ "\$1" = status ] && echo '  "layout": "test",'
exit 0
EOF
  out=$("$E" task start demo ABC-1) || fail "task start exited non-zero with no terminal"
  [ -d "$T/abc-1-x/api" ] || fail "no worktree"
  [ "$(tab_line)" = "just setup && ocnus task build demo ABC-1" ] || fail "wrong line for the tab: $(tab_line)"
  [ -z "$(hc_calls | grep -v '^server ' | grep -vxF "$SPACE_TABS_READ")" ] || fail "asked hc about a terminal it was not given: $(hc_calls)"
  case $out in *"could not label the tab's terminal"*) ;; *) fail "did not say the terminal is not labelled: $out" ;; esac
  case $out in *"setup     api (running in the tab)"*"agent     starting in the tab"*) ;; *) fail "did not say setup and the agent are running: $out" ;; esac
}

# hc cannot label the tab's terminal: that is a note, and the task and its
# agent go on, since the tab already runs them.
case_task_start_when_the_terminal_cannot_be_labelled() {
  setup_on
  stub_just; task_demo api; give_setup api
  mv "$TMP/bin/hc" "$TMP/bin/hc-core"
  cat > "$TMP/bin/hc" <<EOF
#!/usr/bin/env bash
[ "\$1" = label ] && { echo "\$*" >> "$TMP/hc-calls.log"; exit 3; }
exec "$TMP/bin/hc-core" "\$@"
EOF
  chmod +x "$TMP/bin/hc"
  out=$("$E" task start demo ABC-1) || fail "task start exited non-zero when hc could not label the terminal"
  [ -d "$T/abc-1-x/api" ] || fail "no worktree"
  grep -qx "label t9 $TASK_LABELS" <<<"$(hc_calls)" || fail "did not try to label the terminal: $(hc_calls)"
  case $out in *"could not label the tab's terminal"*) ;; *) fail "did not say the terminal is not labelled: $out" ;; esac
  case $out in *"setup     api (running in the tab)"*"agent     starting in the tab"*) ;; *) fail "did not say setup and the agent are running: $out" ;; esac
  case $out in *"Opened task 'abc-1-x'"*) ;; *) fail "did not say the task was opened: $out" ;; esac
}
