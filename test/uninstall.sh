# Tests for `ocnus uninstall`, which takes ocnus out of the tools on this
# machine and keeps its data: the links and the dev profiles it removes, and
# what it leaves; the launchd agent, the watch on the merges, the recorder
# and Herdr's panels; its refusal while agents run in ocnus's tabs, and the
# question it asks first; and that `ocnus install` brings everything back.
# Then `ocnus uninstall --purge`, which goes on to remove the task
# worktrees, keeping their branches, ~/.config/ocnus and on an npm install
# the package: its refusal while a worktree has changes, unless --force is
# given, and for a folder it must not delete; and that install then purge
# leaves the machine as it was. Then --transcripts, which --purge alone
# takes, and which goes on to remove Claude Code's transcripts of ocnus's
# tasks and Brainstorm chats, and leaves every other folder's. Sourced by
# test/run.sh.

# What the task areas share: a space with a started task, and the Herdr app
# closed.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/task.sh"

# The launchd agent's plist, and the service launchctl knows it as.
merges_plist_file() { printf '%s' "$HOME/Library/LaunchAgents/com.johngaynor.ocnus.merges.plist"; }
merges_service() { printf 'gui/%s/com.johngaynor.ocnus.merges' "$(id -u)"; }
# The same for the launchd agent that starts the web page at login, which
# `ocnus web login on` writes.
web_login_plist_file() { printf '%s' "$HOME/Library/LaunchAgents/com.johngaynor.ocnus.web.plist"; }
web_login_service() { printf 'gui/%s/com.johngaynor.ocnus.web' "$(id -u)"; }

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

# Each launchd agent, the one that wakes the watch on the merges and the one
# that starts the web page at login, is booted out, then its plist removed,
# and since install does not write the page's again, the end says to run
# web login on after install; the watch on the merges and the recorder are
# stopped in herdr-core; and
# the Herdr app, showing test, a layout ocnus linked, is switched to its own
# main layout and left there.
case_uninstall_stops_what_runs_and_shows() {
  local out
  stub_core
  "$E" install >/dev/null || fail "install exited non-zero"
  [ -f "$(merges_plist_file)" ] || fail "install wrote no launchd agent"
  [ -f "$TMP/launchctl-print" ] || fail "install loaded no launchd agent"
  # The page's agent, as web login on leaves it: written and loaded.
  printf '<plist/>\n' > "$(web_login_plist_file)"
  : > "$TMP/launchctl-print.com.johngaynor.ocnus.web"
  rm -f "$TMP/launchctl-calls.log" "$TMP/hc-calls.log" "$TMP/herdr-calls.log"

  out=$("$E" uninstall --yes 2>&1) || fail "uninstall exited non-zero: $out"
  [ "$(launchctl_calls)" = "bootout $(merges_service)
bootout $(web_login_service)" ] ||
    fail "the launchd agents were not booted out, and only that: $(launchctl_calls)"
  [ ! -f "$TMP/launchctl-print" ] || fail "the launchd agent is still loaded"
  [ ! -e "$(merges_plist_file)" ] || fail "the launchd agent's plist is left"
  [ ! -f "$TMP/launchctl-print.com.johngaynor.ocnus.web" ] || fail "the page's launchd agent is still loaded"
  [ ! -e "$(web_login_plist_file)" ] || fail "the page's launchd agent's plist is left, so the page starts at the next login"
  case $out in *"  launchd  $(web_login_plist_file), the launchd agent that starts the web page at login, booted out first"*) ;;
    *) fail "did not say first that it removes the page's launchd agent: $out" ;; esac
  case $out in *"booted out $(web_login_service)"*"removed  $(web_login_plist_file)"*) ;;
    *) fail "did not say it booted out the page's agent and removed its plist: $out" ;; esac
  case $(tail -n 1 <<< "$out") in *"To bring everything back, run: $REPO/cli/ocnus install, then, since the web page started at each login, which install does not turn on again, run: ocnus web login on") ;;
    *) fail "did not end saying to run web login on after install: $out" ;; esac
  grep -qx 'kill ocnus-merges' <<<"$(hc_calls)" || fail "the watch on the merges was not stopped: $(hc_calls)"
  grep -qx 'kill ocnus-host' <<<"$(hc_calls)" || fail "the recorder was not stopped: $(hc_calls)"
  ! grep -q '^run ' <<<"$(hc_calls)" || fail "started a terminal: $(hc_calls)"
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

# Fail unless uninstall --yes, with the options after $1, refused, naming
# $1, and changed nothing.
#   refuses_for <what runs> [<option>...]
refuses_for() {
  local before out
  before=$(machine_snapshot)
  rm -f "$TMP/hc-calls.log" "$TMP/launchctl-calls.log"
  out=$("$E" uninstall --yes "${@:2}" 2>&1) && fail "uninstall exited zero with $1 running: $out"
  case $out in *"$1"*) ;; *) fail "did not name $1: $out" ;; esac
  case $out in *"Close those tabs first"*) ;; *) fail "did not say to close the tabs first: $out" ;; esac
  case $out in *"It removes:"*) fail "said what it would remove with $1 running: $out" ;; esac
  same_snapshot "changed the machine with $1 running" "$before" "$(machine_snapshot)"
  ! grep -q '^kill ' <<<"$(hc_calls)" || fail "stopped a terminal with $1 running: $(hc_calls)"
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
# nothing. Any other option is refused, and so is --force without --purge.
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

  out=$("$E" uninstall --force --yes 2>&1) && fail "uninstall exited zero with --force alone: $out"
  case $out in *"--force goes with --purge alone"*"It takes --yes and --purge, and --force and --transcripts with --purge."*) ;;
    *) fail "did not say --force goes with --purge alone: $out" ;; esac
  same_snapshot "--force alone changed the machine" "$before" "$(machine_snapshot)"
  out=$("$E" uninstall --all --yes 2>&1) && fail "uninstall exited zero with --all: $out"
  case $out in *"unknown option for uninstall: --all. It takes --yes and --purge, and --force and --transcripts with --purge."*) ;;
    *) fail "did not say which options it takes: $out" ;; esac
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
  case $out in *'web login on'*) fail "said to turn on starting the web page at login, which was not on: $out" ;; esac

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

# help lists the command, and --purge, --force and --transcripts.
case_help_lists_uninstall() {
  local out
  out=$("$E" help) || fail "help exited non-zero"
  case $out in *'  ocnus uninstall [--yes]  take ocnus out of the tools on this machine'*) ;;
    *) fail "help does not list uninstall: $out" ;; esac
  case $out in *'  ocnus uninstall --purge [--transcripts] [--force] [--yes]'*"each task's worktree"*'(--force: remove them anyway'*"--transcripts: also remove"*"Claude Code's transcripts of ocnus's tasks and Brainstorm"*) ;;
    *) fail "help does not list --purge, --force and --transcripts: $out" ;; esac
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

# --- --purge ----------------------------------------------------------------

# The worktree of api in demo's task for ABC-1, which finish_demo started.
purge_worktree() { printf '%s\n' "$T"/*/api; }

# machine_snapshot of the folder $1 in place of the throwaway HOME.
folder_snapshot() { (HOME=$1 && machine_snapshot); }

# --purge removes the task's worktree with git, so that api lists it no
# more, then ~/.config/ocnus whole, with an older projects/ folder in it.
# api's own files are as they were, and the task's branch stays there,
# named under what it keeps. An ignored file in the worktree does not stop
# it.
case_purge_removes_the_worktrees_and_the_folder_and_keeps_the_branches() {
  local wt branch before out
  "$E" install >/dev/null || fail "install exited non-zero"
  finish_demo api
  wt=$(purge_worktree)
  [ -d "$wt" ] || { fail "task start made no worktree of api: $wt"; return; }
  branch=$(branch_of "$wt")
  [ "$(worktrees_of "$API")" = 2 ] || fail "api does not list the task's worktree: $(git -C "$API" worktree list)"
  mkdir -p "$HOME/.config/ocnus/projects/old/tasks"
  echo '# old' > "$HOME/.config/ocnus/projects/old/PROJECT.md"
  echo run.log >> "$API/.git/info/exclude"
  echo ran > "$wt/run.log"
  before=$(git -C "$API" status --porcelain; ls -A "$API")

  out=$("$E" uninstall --purge --yes 2>&1) || fail "uninstall --purge exited non-zero: $out"
  [ "$(worktrees_of "$API")" = 1 ] || fail "api still lists a worktree: $(git -C "$API" worktree list)"
  [ ! -e "$wt" ] || fail "the worktree is left"
  [ ! -e "$HOME/.config/ocnus" ] || fail "~/.config/ocnus is left: $(ls -A "$HOME/.config/ocnus")"
  [ "$(git -C "$API" status --porcelain; ls -A "$API")" = "$before" ] || fail "api's files changed"
  has_branch "$API" "$branch" || fail "the task's branch $branch is gone from api"
  case $out in *"It removes:"*"  worktree $wt"*"  folder   $HOME/.config/ocnus, whole"*"It keeps:"*"  branch   $API: $branch"*) ;;
    *) fail "did not say it removes the worktree and the folder, and keeps the branch: $out" ;; esac
  case $out in *"  removed  $wt, and kept its branch $branch in $API"*"  deleted  $HOME/.config/ocnus"*) ;;
    *) fail "did not say what it removed: $out" ;; esac
}

# With OCNUS_HOME set, --purge deletes the folder it names, worktrees and
# all, and ~/.config/ocnus is left as it was.
case_purge_removes_the_folder_ocnus_home_names() {
  local before out
  export OCNUS_HOME=$TMP/data
  "$E" install >/dev/null || fail "install exited non-zero"
  finish_demo api
  [ -d "$OCNUS_HOME/spaces/demo/tasks" ] || fail "the task is not in OCNUS_HOME"
  mkdir -p "$HOME/.config/ocnus"
  echo mine > "$HOME/.config/ocnus/notes"
  before=$(data_lines "$(machine_snapshot)")
  out=$("$E" uninstall --purge --yes 2>&1) || fail "uninstall --purge exited non-zero: $out"
  [ ! -e "$OCNUS_HOME" ] || fail "the folder OCNUS_HOME names is left: $(ls -A "$OCNUS_HOME")"
  [ "$(worktrees_of "$API")" = 1 ] || fail "api still lists a worktree: $(git -C "$API" worktree list)"
  same_snapshot "~/.config/ocnus changed" "$before" "$(data_lines "$(machine_snapshot)")"
}

# --purge refuses, and removes nothing, when the folder it would delete is
# the home folder or holds it, or holds a repo a space links to.
case_purge_refuses_a_folder_it_must_not_delete() {
  local before out home
  "$E" install >/dev/null || fail "install exited non-zero"
  before=$(machine_snapshot)
  for home in "$HOME" "$TMP"; do
    out=$(OCNUS_HOME=$home "$E" uninstall --purge --yes 2>&1) && fail "uninstall --purge exited zero with OCNUS_HOME=$home: $out"
    case $out in *"$home is your home folder or holds it, and --purge deletes it whole. Nothing was removed."*) ;;
      *) fail "did not refuse OCNUS_HOME=$home: $out" ;; esac
  done
  same_snapshot "a refused OCNUS_HOME changed the machine" "$before" "$(machine_snapshot)"

  export OCNUS_HOME=$TMP/data
  space_made demo
  make_git_repo "$OCNUS_HOME/code/api"
  space_repo_made demo "$OCNUS_HOME/code/api"
  out=$("$E" uninstall --purge --yes 2>&1) && fail "uninstall --purge exited zero with a repo in OCNUS_HOME: $out"
  case $out in *"$OCNUS_HOME holds $OCNUS_HOME/code/api, and --purge deletes it whole. Nothing was removed."*) ;;
    *) fail "did not refuse a repo in OCNUS_HOME: $out" ;; esac
  [ -d "$OCNUS_HOME/code/api/.git" ] && [ -d "$OCNUS_HOME/spaces/demo" ] || fail "removed something with a repo in OCNUS_HOME"
  same_snapshot "a repo in OCNUS_HOME changed the machine" "$before" "$(machine_snapshot)"
}

# While the task's worktree has a file that is not committed, --purge
# refuses, naming the worktree and the file, and changes nothing. With
# --force it goes on, and the file goes with the worktree.
case_purge_refuses_while_a_worktree_has_changes() {
  local wt before out
  "$E" install >/dev/null || fail "install exited non-zero"
  finish_demo api
  wt=$(purge_worktree)
  echo draft > "$wt/draft.txt"
  before=$(machine_snapshot)
  out=$("$E" uninstall --purge --yes 2>&1) && fail "uninstall --purge exited zero with a change in the worktree: $out"
  case $out in *"not committed, so nothing was removed:"*"  $wt"*"?? draft.txt"*"run: ocnus uninstall --purge --force"*) ;;
    *) fail "did not name the worktree and its file, and --force: $out" ;; esac
  case $out in *"It removes:"*) fail "said what it would remove with a change in the worktree: $out" ;; esac
  same_snapshot "changed the machine with a change in the worktree" "$before" "$(machine_snapshot)"

  out=$("$E" uninstall --purge --yes --force 2>&1) || fail "uninstall --purge --force exited non-zero: $out"
  [ ! -e "$wt" ] || fail "--force left the worktree"
  [ "$(worktrees_of "$API")" = 1 ] || fail "api still lists a worktree: $(git -C "$API" worktree list)"
  [ ! -e "$HOME/.config/ocnus" ] || fail "--force left ~/.config/ocnus"
}

# A worktree git cannot read, as one whose .git file leads nowhere, counts
# as one with changes, since what it holds is not known. With --force it
# goes with the folder.
case_purge_takes_a_worktree_git_cannot_read_with_the_folder() {
  local wt out
  "$E" install >/dev/null || fail "install exited non-zero"
  space_made demo
  wt=$HOME/.config/ocnus/spaces/demo/tasks/abc-9-gone/web
  mkdir -p "$wt"
  printf 'gitdir: %s\n' "$TMP/nowhere/.git/worktrees/web" > "$wt/.git"
  out=$("$E" uninstall --purge --yes 2>&1) && fail "uninstall --purge exited zero with a worktree git cannot read: $out"
  case $out in *"  $wt"*"git cannot read it as a worktree of its repo"*) ;; *) fail "did not name the worktree git cannot read: $out" ;; esac
  [ -f "$wt/.git" ] || fail "removed the worktree git cannot read without --force"
  out=$("$E" uninstall --purge --yes --force 2>&1) || fail "uninstall --purge --force exited non-zero: $out"
  case $out in *"  left     $wt, which git cannot read, to go with $HOME/.config/ocnus"*) ;; *) fail "did not say the worktree goes with the folder: $out" ;; esac
  [ ! -e "$HOME/.config/ocnus" ] || fail "--force left ~/.config/ocnus"
}

# --force never goes past an agent that runs in ocnus's tabs, even with a
# change in a worktree that it would otherwise go past.
case_purge_force_never_goes_past_running_agents() {
  "$E" install >/dev/null || fail "install exited non-zero"
  finish_demo api
  echo draft > "$(purge_worktree)/draft.txt"
  agent_in_tab idle
  refuses_for 'demo: ABC-1 (idle)' --purge --force
}

# On a machine installed through npm, --purge ends by uninstalling the
# package. With no npm on the PATH, it removes the rest and says to.
case_purge_on_an_npm_install_uninstalls_the_package() {
  local out
  rmdir "$REPO/.git"
  "$E" install >/dev/null || fail "install exited non-zero"
  stub npm
  out=$("$E" uninstall --purge --yes 2>&1) || fail "uninstall --purge exited non-zero: $out"
  [ "$(tail -n 1 "$TMP/npm-calls.log" 2>&1)" = 'uninstall -g @johngaynor/ocnus' ] ||
    fail "did not have npm uninstall the package: $(cat "$TMP/npm-calls.log" 2>&1)"
  [ ! -e "$HOME/.config/ocnus" ] || fail "~/.config/ocnus is left"
  case $out in *"  package  @johngaynor/ocnus, with npm uninstall -g, last"*) ;; *) fail "did not say it removes the package: $out" ;; esac

  "$E" install >/dev/null || fail "install again exited non-zero"
  hide_cmd npm
  out=$("$E" uninstall --purge --yes 2>&1) && fail "uninstall --purge exited zero with no npm: $out"
  case $out in *"npm is not on your PATH"*"Remove it with: npm uninstall -g @johngaynor/ocnus"*) ;;
    *) fail "did not say to remove the package with npm: $out" ;; esac
  [ ! -e "$HOME/.config/ocnus" ] || fail "~/.config/ocnus is left with no npm"
}

# On a clone, --purge calls no npm, and leaves the clone as it was.
case_purge_on_a_clone_leaves_the_clone() {
  local before out
  "$E" install >/dev/null || fail "install exited non-zero"
  stub npm
  before=$(folder_snapshot "$REPO")
  out=$("$E" uninstall --purge --yes 2>&1) || fail "uninstall --purge exited non-zero: $out"
  [ ! -e "$TMP/npm-calls.log" ] || fail "called npm on a clone: $(cat "$TMP/npm-calls.log")"
  same_snapshot "the clone changed" "$before" "$(folder_snapshot "$REPO")"
  [ ! -e "$HOME/.config/ocnus" ] || fail "~/.config/ocnus is left"
  case $out in *"The clone, $REPO, is left as it is: to set ocnus up again, run: $REPO/cli/ocnus install"*) ;;
    *) fail "did not say the clone is left, and how to set ocnus up again: $out" ;; esac
}

# On a machine with Claude Code's folders, the PATH folder and the
# LaunchAgents folder there already, install then --purge leaves the
# machine just as it was.
case_install_then_purge_leaves_the_machine_as_it_was() {
  local before
  mkdir -p "$SK" "$AG" "$HOME/.local/bin" "$HOME/Library/LaunchAgents"
  before=$(machine_snapshot)
  "$E" install >/dev/null || fail "install exited non-zero"
  "$E" uninstall --purge --yes >/dev/null 2>&1 || fail "uninstall --purge exited non-zero"
  same_snapshot "install then --purge changed the machine" "$before" "$(machine_snapshot)"
}

# --- --transcripts ----------------------------------------------------------

# The folder Claude Code keeps the transcripts of sessions started in $1 in,
# named as tx_new names it.
tx_folder() { printf '%s/projects/%s\n' "$HOME/.claude" "$(printf '%s' "$1" | LC_ALL=C tr -c 'A-Za-z0-9' '-')"; }

# The lines of machine_snapshot for the transcript folders of the folders
# given, and what is in them.
#   tx_lines <folder>...
tx_lines() {
  local f pat=''
  for f in "$@"; do pat="$pat${pat:+|}$(tx_folder "$f" | sed "s|^$HOME|.|")"; done
  machine_snapshot | grep -E " ($pat)(/| |$)" || true
}

# demo with the task for ABC-1 started on api, and a transcript in each of
# five folders: the task's, with a subagent's beside it, and demo's, where
# its Brainstorm chats run, which are ocnus's; and /tmp/demo, ~/.config/ocnus-x
# and ~/.config/ocnus/y, which are not, though the folders of the last two
# are named as ocnus's start. The transcript in ~/.config/ocnus/y records no
# cwd, so whose it is is not known. TASK_DIR is the task's folder.
transcripts_demo() {
  "$E" install >/dev/null || fail "install exited non-zero"
  finish_demo api
  TASK_DIR=$(dirname "$(purge_worktree)")
  tx_new s-task "$TASK_DIR" 10:00:00
  mkdir -p "$(tx_folder "$TASK_DIR")/s-task/subagents"
  echo '{}' > "$(tx_folder "$TASK_DIR")/s-task/subagents/agent-1.jsonl"
  tx_new s-chat "$P/demo" 10:01:00 'What should we build next?'
  tx_new s-tmp /tmp/demo 10:02:00
  tx_new s-x "$HOME/.config/ocnus-x" 10:03:00
  mkdir -p "$(tx_folder "$HOME/.config/ocnus/y")"
  echo '{"type":"summary","summary":"no cwd"}' > "$(tx_folder "$HOME/.config/ocnus/y")/s-y.jsonl"
}

# With --transcripts, --purge removes the transcript folders of the task's
# folder and the Brainstorm chat's, subagents and all, and says so. The
# folders of /tmp/demo, ~/.config/ocnus-x and the one with no cwd are left
# as they were.
case_purge_transcripts_removes_ocnuss_and_keeps_others() {
  local before out
  transcripts_demo
  before=$(tx_lines /tmp/demo "$HOME/.config/ocnus-x" "$HOME/.config/ocnus/y")
  [ "$(printf '%s\n' "$before" | grep -c '^file ')" = 3 ] || fail "the kept folders hold no transcripts: $before"
  out=$("$E" uninstall --purge --transcripts --yes 2>&1) || fail "uninstall --purge --transcripts exited non-zero: $out"
  [ ! -e "$(tx_folder "$TASK_DIR")" ] || fail "the task's transcripts are left: $(ls -A "$(tx_folder "$TASK_DIR")")"
  [ ! -e "$(tx_folder "$P/demo")" ] || fail "the Brainstorm chat's transcripts are left"
  same_snapshot "the other folders' transcripts changed" "$before" \
    "$(tx_lines /tmp/demo "$HOME/.config/ocnus-x" "$HOME/.config/ocnus/y")"
  case $out in *"It removes:"*"  sessions Claude Code's transcripts of ocnus's tasks and Brainstorm chats in $HOME/.claude/projects: 2 folders"*"It keeps:"*"  the transcripts of every other folder, in $HOME/.claude/projects"*) ;;
    *) fail "did not say it removes the 2 folders and keeps the rest: $out" ;; esac
  case $out in *"  removed  the transcripts of ocnus's tasks and Brainstorm chats in $HOME/.claude/projects: 2 folders"*"  deleted  $HOME/.config/ocnus"*) ;;
    *) fail "did not say it removed the transcripts: $out" ;; esac
}

# Without --transcripts, --purge leaves every transcript as it was, ocnus's
# among them, and says it keeps them.
case_purge_keeps_the_transcripts_without_the_option() {
  local before out
  transcripts_demo
  before=$(tx_lines "$TASK_DIR" "$P/demo" /tmp/demo "$HOME/.config/ocnus-x" "$HOME/.config/ocnus/y")
  out=$("$E" uninstall --purge --yes 2>&1) || fail "uninstall --purge exited non-zero: $out"
  [ ! -e "$HOME/.config/ocnus" ] || fail "~/.config/ocnus is left"
  same_snapshot "the transcripts changed" "$before" \
    "$(tx_lines "$TASK_DIR" "$P/demo" /tmp/demo "$HOME/.config/ocnus-x" "$HOME/.config/ocnus/y")"
  case $out in *"It keeps:"*"  Claude Code's transcripts, in $HOME/.claude/projects, those of ocnus's tasks and Brainstorm chats among them"*) ;;
    *) fail "did not say it keeps the transcripts: $out" ;; esac
  case $out in *"  sessions "*) fail "said it removes transcripts: $out" ;; esac
}

# ~/.config/ocnus/x and ~/.config/ocnus-x share a transcript folder, as
# Claude Code names them. With --transcripts, the session of the first goes,
# with its subagents' folder, and the second's stays, with the folder.
case_purge_transcripts_keeps_another_folders_in_a_shared_folder() {
  local dir before out
  "$E" install >/dev/null || fail "install exited non-zero"
  tx_new s-ours "$HOME/.config/ocnus/x" 10:00:00
  tx_new s-theirs "$HOME/.config/ocnus-x" 10:01:00
  dir=$(tx_folder "$HOME/.config/ocnus-x")
  [ "$(tx_folder "$HOME/.config/ocnus/x")" = "$dir" ] || fail "the two folders do not share a transcript folder"
  mkdir -p "$dir/s-ours/subagents"
  echo '{}' > "$dir/s-ours/subagents/agent-1.jsonl"
  before=$(machine_snapshot | grep -F "/s-theirs.jsonl ")
  out=$("$E" uninstall --purge --transcripts --yes 2>&1) || fail "uninstall --purge --transcripts exited non-zero: $out"
  [ ! -e "$dir/s-ours.jsonl" ] && [ ! -e "$dir/s-ours" ] || fail "ocnus's session in the shared folder is left: $(ls -A "$dir")"
  same_snapshot "the other folder's transcript changed" "$before" "$(machine_snapshot | grep -F "/s-theirs.jsonl ")"
  case $out in *"  sessions Claude Code's transcripts of ocnus's tasks and Brainstorm chats in $HOME/.claude/projects: 1 transcript in a folder that also holds another folder's"*) ;;
    *) fail "did not count the transcript in the shared folder: $out" ;; esac
}

# With OCNUS_HOME a link, the sessions Claude Code started in the folder it
# leads to, as a space's and the Dashboard's are given by their real paths,
# are ocnus's too, and so are those it recorded by the link.
case_purge_transcripts_follows_a_linked_ocnus_home() {
  local out
  mkdir -p "$TMP/data"
  ln -s "$TMP/data" "$TMP/link"
  export OCNUS_HOME=$TMP/link
  "$E" install >/dev/null || fail "install exited non-zero"
  tx_new s-real "$TMP/data/dashboard" 10:00:00
  tx_new s-link "$TMP/link/spaces/demo" 10:01:00
  out=$("$E" uninstall --purge --transcripts --yes 2>&1) || fail "uninstall --purge --transcripts exited non-zero: $out"
  [ ! -e "$(tx_folder "$TMP/data/dashboard")" ] || fail "the transcripts by the real path are left"
  [ ! -e "$(tx_folder "$TMP/link/spaces/demo")" ] || fail "the transcripts by the link are left"
  [ ! -e "$TMP/data" ] && [ ! -e "$TMP/link" ] || fail "OCNUS_HOME is left"
}

# --transcripts without --purge is refused, saying it goes with --purge, and
# nothing is removed, a transcript of ocnus's among it.
case_transcripts_is_refused_without_purge() {
  local before out
  "$E" install >/dev/null || fail "install exited non-zero"
  tx_new s-chat "$P/demo" 10:00:00
  before=$(machine_snapshot)
  out=$("$E" uninstall --transcripts --yes 2>&1) && fail "uninstall exited zero with --transcripts alone: $out"
  case $out in *"--transcripts goes with --purge alone"*"It takes --yes and --purge, and --force and --transcripts with --purge."*) ;;
    *) fail "did not say --transcripts goes with --purge alone: $out" ;; esac
  case $out in *"It removes:"*) fail "said what it would remove with --transcripts alone: $out" ;; esac
  same_snapshot "--transcripts alone changed the machine" "$before" "$(machine_snapshot)"
}
