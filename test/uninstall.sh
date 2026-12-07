# Tests for `ocnus uninstall`, which takes ocnus out of the tools on this
# machine and keeps its data: the links and the dev profiles it removes, and
# what it leaves; the launchd agent, the watch on the merges, the recorder
# and Herdr's panels; its refusal while agents run in ocnus's tabs, and the
# question it asks first; and that `ocnus install` brings everything back.
# Sourced by test/run.sh.

# What the task areas share: a space with a started task, and the Herdr app
# closed.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/task.sh"

# The launchd agent's plist, and the service launchctl knows it as.
merges_plist_file() { printf '%s' "$HOME/Library/LaunchAgents/com.johngaynor.ocnus.merges.plist"; }
merges_service() { printf 'gui/%s/com.johngaynor.ocnus.merges' "$(id -u)"; }

# Every link in the folders given, to any depth, that points into the repo,
# a line each.
links_into_repo() {
  local f
  find "$@" -type l 2>/dev/null | while IFS= read -r f; do
    case $(readlink "$f") in "$REPO"/*) printf '%s -> %s\n' "$f" "$(readlink "$f")" ;; esac
  done
}

# The lines of machine_snapshot $1 under ~/.config/ocnus, or with out, the
# rest.
#   data_lines <snapshot> [out]
data_lines() {
  if [ "${2:-}" = out ]; then
    printf '%s\n' "$1" | grep -vE ' \./\.config/ocnus(/| |$)' || true
  else
    printf '%s\n' "$1" | grep -E ' \./\.config/ocnus(/| |$)' || true
  fi
}

# Fail, saying $1 and the lines that differ, unless the snapshots $2 and $3
# are the same.
same_snapshot() {
  [ "$2" = "$3" ] || fail "$1: $(diff <(printf '%s\n' "$2") <(printf '%s\n' "$3"))"
}

# --- what it removes, and what it leaves ------------------------------------

# On a clone, every link into this ocnus goes: Herdr's mods and layouts,
# the skills, the phase profiles and the PATH link, and so do the two dev
# profiles ocnus wrote. A real file among the skills, a link elsewhere among
# the mods, an agent with no mark, and one another clone wrote are left as
# they were.
case_uninstall_removes_the_links_and_dev_profiles() {
  local before out
  "$E" install >/dev/null || fail "install exited non-zero"
  [ -n "$(links_into_repo "$APP" "$HOME/.claude")" ] || fail "install linked nothing to remove"
  [ -f "$AG/ocnus-reviewer.md" ] && [ -f "$AG/ocnus-verifier.md" ] || fail "install wrote no dev profiles"
  is_link_to "$HOME/.local/bin/ocnus" "$REPO/cli/ocnus" || fail "install made no PATH link"
  mkdir -p "$TMP/elsewhere"
  echo mine > "$SK/notes.md"
  echo theirs > "$TMP/elsewhere/mod"
  ln -s "$TMP/elsewhere/mod" "$APP/mods/theirs"
  printf -- '---\nname: mine\n---\nmine\n' > "$AG/mine.md"
  printf -- '---\nname: ocnus-other\n# Written by ocnus from %s\n---\n' \
    "$TMP/other/.claude/profiles/ocnus-other.md" > "$AG/ocnus-other.md"
  before=$(machine_snapshot | grep -E '/(skills/notes\.md|mods/theirs|agents/mine\.md|agents/ocnus-other\.md)( |$)')
  [ "$(printf '%s\n' "$before" | grep -c '')" = 4 ] || fail "the four files of someone else's are not all there: $before"

  out=$("$E" uninstall --yes 2>&1) || fail "uninstall exited non-zero: $out"
  [ -z "$(links_into_repo "$APP" "$HOME/.claude" "$HOME/.local")" ] ||
    fail "links into the repo are left: $(links_into_repo "$APP" "$HOME/.claude" "$HOME/.local")"
  [ ! -e "$AG/ocnus-reviewer.md" ] && [ ! -e "$AG/ocnus-verifier.md" ] || fail "a dev profile is left"
  [ ! -e "$HOME/.local/bin/ocnus" ] && [ ! -L "$HOME/.local/bin/ocnus" ] || fail "the PATH link is left"
  same_snapshot "someone else's files changed" "$before" \
    "$(machine_snapshot | grep -E '/(skills/notes\.md|mods/theirs|agents/mine\.md|agents/ocnus-other\.md)( |$)')"
  [ -d "$APP/mods" ] && [ -d "$SK" ] && [ -d "$AG" ] && [ -d "$HOME/.local/bin" ] || fail "a folder was removed"
  case $out in *"removed  mods/cpu"*"removed  layouts/test.json"*"removed  skills/sdlc-define"*"removed  agents/ocnus-build.md"*) ;;
    *) fail "did not say each link it removed: $out" ;; esac
  case $out in *"removed  agents/ocnus-reviewer.md"*"removed  agents/ocnus-verifier.md"*) ;;
    *) fail "did not say each dev profile it removed: $out" ;; esac
  case $out in *"removed  $HOME/.local/bin/ocnus"*) ;; *) fail "did not say it removed the PATH link: $out" ;; esac
  case $out in *theirs* | *mine.md* | *ocnus-other* | *notes.md*) fail "named someone else's file: $out" ;; esac
}

# With HERDR_APP_HOME and CLAUDE_CONFIG_DIR set, uninstall clears the
# folders they name, and the default places, where an install without them
# linked too, are left as they were.
case_uninstall_follows_herdr_app_home_and_claude_config_dir() {
  local before out
  "$E" install >/dev/null || fail "install without the variables exited non-zero"
  export HERDR_APP_HOME=$TMP/herdr CLAUDE_CONFIG_DIR=$TMP/claude
  mkdir -p "$HERDR_APP_HOME"
  "$E" install >/dev/null || fail "install with the variables exited non-zero"
  is_link_to "$HERDR_APP_HOME/mods/cpu" "$REPO/herdr/mods/cpu" || fail "install did not link into HERDR_APP_HOME"
  is_link_to "$CLAUDE_CONFIG_DIR/skills/sdlc-define" "$REPO/skills/sdlc-define" || fail "install did not link into CLAUDE_CONFIG_DIR"
  [ -f "$CLAUDE_CONFIG_DIR/agents/ocnus-reviewer.md" ] || fail "install wrote no dev profile into CLAUDE_CONFIG_DIR"
  before=$(machine_snapshot | grep -E ' \./\.(config/herdr-app|claude)(/| |$)')
  [ -n "$(printf '%s\n' "$before" | grep ' -> ')" ] || fail "the default places have no links to leave"

  out=$("$E" uninstall --yes 2>&1) || fail "uninstall exited non-zero: $out"
  [ -z "$(links_into_repo "$HERDR_APP_HOME" "$CLAUDE_CONFIG_DIR")" ] ||
    fail "links into the repo are left in the named folders: $(links_into_repo "$HERDR_APP_HOME" "$CLAUDE_CONFIG_DIR")"
  [ ! -e "$CLAUDE_CONFIG_DIR/agents/ocnus-reviewer.md" ] && [ ! -e "$CLAUDE_CONFIG_DIR/agents/ocnus-verifier.md" ] ||
    fail "a dev profile is left in CLAUDE_CONFIG_DIR"
  same_snapshot "the default places changed" "$before" \
    "$(machine_snapshot | grep -E ' \./\.(config/herdr-app|claude)(/| |$)')"
}

# --- what runs and what shows -----------------------------------------------

# The launchd agent is booted out, then its plist removed; the watch on the
# merges and the recorder are stopped in herdr-core; and the Herdr app,
# showing test, a layout ocnus linked, is switched to its own main layout
# and left there.
case_uninstall_stops_what_runs_and_shows() {
  local out
  stub_core
  "$E" install >/dev/null || fail "install exited non-zero"
  [ -f "$(merges_plist_file)" ] || fail "install wrote no launchd agent"
  [ -f "$TMP/launchctl-print" ] || fail "install loaded no launchd agent"
  rm -f "$TMP/launchctl-calls.log" "$TMP/hc-calls.log" "$TMP/herdr-calls.log"

  out=$("$E" uninstall --yes 2>&1) || fail "uninstall exited non-zero: $out"
  [ "$(launchctl_calls | tail -n 1)" = "bootout $(merges_service)" ] ||
    fail "the launchd agent was not booted out: $(launchctl_calls)"
  [ ! -f "$TMP/launchctl-print" ] || fail "the launchd agent is still loaded"
  [ ! -e "$(merges_plist_file)" ] || fail "the launchd agent's plist is left"
  hc_calls | grep -qx 'kill ocnus-merges' || fail "the watch on the merges was not stopped: $(hc_calls)"
  hc_calls | grep -qx 'kill ocnus-host' || fail "the recorder was not stopped: $(hc_calls)"
  ! hc_calls | grep -q '^run ' || fail "started a terminal: $(hc_calls)"
  grep -qxF 'do layout.switch {"name":"main"}' "$TMP/herdr-calls.log" ||
    fail "Herdr was not switched to main: $(cat "$TMP/herdr-calls.log")"
  ! grep -qF 'layout.switch {"name":"test"}' "$TMP/herdr-calls.log" ||
    fail "Herdr was switched back to test, whose link is gone: $(cat "$TMP/herdr-calls.log")"
  case $out in *"booted out $(merges_service)"*"removed  $(merges_plist_file)"*) ;;
    *) fail "did not say it booted out the agent and removed its plist: $out" ;; esac
}

# The launchd agent booted out already, by hand: its plist is still removed.
# A layout of Herdr's own showing is switched away and back, as install
# refreshes it.
case_uninstall_removes_a_plist_with_nothing_loaded() {
  local out
  "$E" install >/dev/null || fail "install exited non-zero"
  rm -f "$TMP/launchctl-print"
  rm "$APP/layouts/test.json" && echo '{}' > "$APP/layouts/test.json"
  rm -f "$TMP/herdr-calls.log"
  out=$("$E" uninstall --yes 2>&1) || fail "uninstall exited non-zero: $out"
  [ ! -e "$(merges_plist_file)" ] || fail "the plist is left when nothing was loaded"
  grep -qxF 'do layout.switch {"name":"main"}' "$TMP/herdr-calls.log" &&
    grep -qxF 'do layout.switch {"name":"test"}' "$TMP/herdr-calls.log" ||
    fail "a layout of Herdr's own was not switched away and back: $(cat "$TMP/herdr-calls.log")"
  [ "$(cat "$APP/layouts/test.json")" = '{}' ] || fail "a layout of Herdr's own was changed"
}

# A machine with no launchctl has no launchd: a plist there is removed, and
# nothing is booted out.
case_uninstall_without_launchctl_removes_the_plist() {
  local out
  "$E" install >/dev/null || fail "install exited non-zero"
  [ -f "$(merges_plist_file)" ] || fail "install wrote no launchd agent"
  hide_cmd launchctl
  rm -f "$TMP/launchctl-calls.log"
  out=$("$E" uninstall --yes 2>&1) || fail "uninstall exited non-zero: $out"
  [ ! -e "$(merges_plist_file)" ] || fail "the plist is left with no launchctl"
  [ -z "$(launchctl_calls)" ] || fail "called a launchctl that is not there: $(launchctl_calls)"
  case $out in *"  booted out "*) fail "said it booted the agent out with no launchctl: $out" ;; esac
  case $out in *"  removed  $(merges_plist_file)"*) ;; *) fail "did not say it removed the plist: $out" ;; esac
}

# With the Herdr app closed, nothing is switched, and it says so.
case_uninstall_with_the_app_closed() {
  local out
  "$E" install >/dev/null || fail "install exited non-zero"
  app_closed
  rm -f "$TMP/herdr-calls.log"
  out=$("$E" uninstall --yes 2>&1) || fail "uninstall exited non-zero: $out"
  ! grep -q 'layout.switch' "$TMP/herdr-calls.log" 2>/dev/null ||
    fail "switched a closed app: $(cat "$TMP/herdr-calls.log")"
  case $out in *"the Herdr app is not open"*) ;; *) fail "did not say the app is closed: $out" ;; esac
  [ -z "$(links_into_repo "$APP" "$HOME/.claude")" ] || fail "links are left with the app closed"
}

# --- agents, then the question ----------------------------------------------

# demo's tab ABC-1, whose terminal t1 hc says is $1 ($2 and $3 as hc_term
# takes them), and other's terminal ty, which runs its shell alone.
agent_in_tab() {
  stub_core
  core_terminals ABC-1:t1
  hc_term t1 "$@"
  hc_term ty none '' shell
}

# Fail unless uninstall --yes refused, naming $1, and changed nothing.
refuses_for() {
  local before out
  before=$(machine_snapshot)
  rm -f "$TMP/hc-calls.log" "$TMP/launchctl-calls.log"
  out=$("$E" uninstall --yes 2>&1) && fail "uninstall exited zero with $1 running: $out"
  case $out in *"$1"*) ;; *) fail "did not name $1: $out" ;; esac
  case $out in *"Close those tabs first"*) ;; *) fail "did not say to close the tabs first: $out" ;; esac
  case $out in *"It removes:"*) fail "said what it would remove with $1 running: $out" ;; esac
  same_snapshot "changed the machine with $1 running" "$before" "$(machine_snapshot)"
  ! hc_calls | grep -q '^kill ' || fail "stopped a terminal with $1 running: $(hc_calls)"
  [ -z "$(launchctl_calls)" ] || fail "called launchctl with $1 running: $(launchctl_calls)"
}

# While an agent runs in a card's tab, or in a Brainstorm chat, uninstall
# refuses, even with --yes. Once the agent has exited, leaving its shell, it
# goes on.
case_uninstall_refuses_while_agents_run() {
  local out
  "$E" install >/dev/null || fail "install exited non-zero"
  agent_in_tab idle
  refuses_for 'demo: ABC-1 (idle)'

  jq -n '{terminals: [{address: "b1", agent: "claude-code", state: "live",
    labels: {"ocnus.brainstorm": "demo", "ocnus.brainstorm.chat": "c1", "ocnus.tab": "brainstorm: new"}}]}' > "$TMP/hc-ls.json"
  hc_term b1 working
  refuses_for 'demo: brainstorm: new (working)'

  agent_in_tab none '' shell
  out=$("$E" uninstall --yes 2>&1) || fail "uninstall exited non-zero once the agent had exited: $out"
  [ -z "$(links_into_repo "$APP" "$HOME/.claude")" ] || fail "links are left once the agent had exited"
}

# It says what it will remove and what it keeps, then asks. n, or no answer
# at all, removes nothing and says to use --yes; y removes; --yes asks
# nothing. Any other option is refused.
case_uninstall_asks_first() {
  local before out
  "$E" install >/dev/null || fail "install exited non-zero"
  before=$(machine_snapshot)
  out=$(echo n | "$E" uninstall 2>&1) && fail "uninstall exited zero on n: $out"
  case $out in *"It removes:"*"  link     skills/sdlc-define"*"  profile  agents/ocnus-reviewer.md"*"  launchd  $(merges_plist_file)"*"It keeps:"*"  $HOME/.config/ocnus"*"Remove them? [y/N]"*) ;;
    *) fail "did not say what it removes and keeps, then ask: $out" ;; esac
  case $out in *"nothing was removed"*"ocnus uninstall --yes"*) ;; *) fail "did not say to use --yes on n: $out" ;; esac
  same_snapshot "n changed the machine" "$before" "$(machine_snapshot)"

  out=$("$E" uninstall </dev/null 2>&1) && fail "uninstall exited zero with no answer: $out"
  case $out in *"nothing was removed"*"ocnus uninstall --yes"*) ;; *) fail "did not say to use --yes with no answer: $out" ;; esac
  same_snapshot "no answer changed the machine" "$before" "$(machine_snapshot)"

  out=$("$E" uninstall --purge 2>&1) && fail "uninstall exited zero with --purge: $out"
  case $out in *"It takes --yes."*) ;; *) fail "did not say it takes --yes alone: $out" ;; esac
  same_snapshot "an unknown option changed the machine" "$before" "$(machine_snapshot)"

  out=$(echo y | "$E" uninstall 2>&1) || fail "uninstall exited non-zero on y: $out"
  [ -z "$(links_into_repo "$APP" "$HOME/.claude")" ] || fail "y removed no links"

  "$E" install >/dev/null || fail "install again exited non-zero"
  out=$("$E" uninstall --yes </dev/null 2>&1) || fail "uninstall --yes exited non-zero: $out"
  case $out in *"Remove them?"*) fail "asked with --yes: $out" ;; esac
  [ -z "$(links_into_repo "$APP" "$HOME/.claude")" ] || fail "--yes removed no links"
}

# --- the data, and install again --------------------------------------------

# Everything under ~/.config/ocnus is left as it was, a started task among
# it, and install then brings the machine back to what it was before. A
# second uninstall finds nothing to remove, and says so.
case_uninstall_keeps_the_data_and_install_brings_it_back() {
  local before out
  "$E" install >/dev/null || fail "install exited non-zero"
  finish_demo api
  [ -n "$(ls -A "$T" 2>/dev/null)" ] || fail "task start made no task"
  before=$(machine_snapshot)
  out=$("$E" uninstall --yes 2>&1) || fail "uninstall exited non-zero: $out"
  same_snapshot "~/.config/ocnus changed" "$(data_lines "$before")" "$(data_lines "$(machine_snapshot)")"
  [ "$(data_lines "$before" out)" != "$(data_lines "$(machine_snapshot)" out)" ] || fail "uninstall removed nothing"
  case $out in *"To bring everything back, run: $REPO/cli/ocnus install"*) ;; *) fail "did not say how to bring it back: $out" ;; esac

  out=$("$E" uninstall --yes 2>&1) || fail "a second uninstall exited non-zero: $out"
  case $out in *"  nothing: no link, dev profile or launchd agent of this ocnus is left"*) ;;
    *) fail "a second uninstall did not say there is nothing to remove: $out" ;; esac

  "$E" install >/dev/null || fail "install after uninstall exited non-zero"
  same_snapshot "install did not bring the machine back" "$before" "$(machine_snapshot)"
}

# On a machine with Claude Code's folders, the PATH folder and the
# LaunchAgents folder there already, install then uninstall leaves the
# machine as it was, but for ~/.config/ocnus, which install made.
case_install_then_uninstall_leaves_only_the_data() {
  local before after
  mkdir -p "$SK" "$AG" "$HOME/.local/bin" "$HOME/Library/LaunchAgents"
  before=$(machine_snapshot)
  "$E" install >/dev/null || fail "install exited non-zero"
  "$E" uninstall --yes >/dev/null 2>&1 || fail "uninstall exited non-zero"
  after=$(machine_snapshot)
  same_snapshot "install then uninstall changed more than ~/.config/ocnus" \
    "$(data_lines "$before" out)" "$(data_lines "$after" out)"
  [ -n "$(data_lines "$after")" ] || fail "install made no ~/.config/ocnus"
}

# help lists the command.
case_help_lists_uninstall() {
  local out
  out=$("$E" help) || fail "help exited non-zero"
  case $out in *'  ocnus uninstall [--yes]  take ocnus out of the tools on this machine'*) ;;
    *) fail "help does not list uninstall: $out" ;; esac
}

# A worktree's copy is a change being built, and refuses it, as it refuses
# every command that changes the machine (guard.sh).
case_a_worktrees_copy_refuses_uninstall() {
  local before out
  "$E" install >/dev/null || fail "install exited non-zero"
  as_worktree
  before=$(machine_snapshot)
  out=$("$E" uninstall --yes 2>&1) && fail "a worktree's copy ran uninstall: $out"
  case $out in "ocnus: this is the copy of ocnus in the worktree $REPO."*) ;; *) fail "did not stop with the guard's message: $out" ;; esac
  same_snapshot "a worktree's copy changed the machine" "$before" "$(machine_snapshot)"
}
