# Shared by every test file. Each case runs against a throwaway copy of the
# repo layout, a throwaway HOME, and a stub herdr-app, so nothing real is
# touched. Sourced by test/run.sh, as every file in test/helpers/ is, for
# every case: each holds the helpers of one concern, and this one what every
# case starts from, how it is run, and how a case times a command.

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
failures=0
TMP=

fail() { printf 'FAIL: %s: %s\n' "$case_name" "$*"; failures=$((failures + 1)); case_failed=1; }

setup() {
  # The case before may have left a PATH inside its own folder, now removed.
  export PATH=/usr/bin:/bin
  # The case's folder goes in its run's folder, which the run removes however
  # it ends, so that a case that is killed leaves nothing behind (test/run.sh).
  # A case run with no run's folder named makes it where a bare mktemp -d
  # does. A folder it cannot make stops the case before it does anything,
  # rather than have it work, and remove what it made, wherever it happens to
  # be.
  if [ -n "${OCNUS_TEST_RUN_DIR:-}" ]; then
    TMP=$(mktemp -d "$OCNUS_TEST_RUN_DIR/case.XXXXXX")
  else
    TMP=$(mktemp -d)
  fi || TMP=
  [ -n "$TMP" ] && TMP=$(cd -P "$TMP" && pwd) && [ -n "$TMP" ] ||
    { fail "could not make the case's folder"; exit 1; }
  REPO=$TMP/repo
  export HOME=$TMP/home
  unset HERDR_APP_HOME
  APP=$HOME/.config/herdr-app
  mkdir -p "$REPO/.git" "$REPO/cli" "$REPO/herdr/mods/cpu" "$REPO/herdr/mods/layout-switch" "$REPO/herdr/layouts"
  cp "$ROOT/cli/ocnus" "$REPO/cli/ocnus"
  cp "$ROOT/cli/host-mark" "$REPO/cli/host-mark"
  cp "$ROOT/cli/agent-rules" "$REPO/cli/agent-rules"
  cp "$ROOT/cli/turn-mark" "$REPO/cli/turn-mark"
  cp -R "$ROOT/cli/lib" "$REPO/cli/lib"
  # Every real mod has a mod.json, and a folder without one is not linked.
  echo x > "$REPO/herdr/mods/cpu/main.js"
  echo '{}' > "$REPO/herdr/mods/cpu/mod.json"
  echo x > "$REPO/herdr/mods/layout-switch/main.js"
  echo '{}' > "$REPO/herdr/mods/layout-switch/mod.json"
  echo '{}' > "$REPO/herdr/layouts/default.json"
  echo '{}' > "$REPO/herdr/layouts/test.json"
  mkdir -p "$REPO/herdr/spaces/template"
  cp "$ROOT/herdr/spaces/template/SPACE.md" "$REPO/herdr/spaces/template/SPACE.md"
  cp -R "$ROOT/skills" "$REPO/skills"
  cp -R "$ROOT/prompts" "$REPO/prompts"
  cp -R "$ROOT/agents" "$REPO/agents"
  # The reviewer and verifier for work on ocnus, which a clone writes
  # into Claude Code's agents folder.
  mkdir -p "$REPO/.claude"
  cp -R "$ROOT/.claude/profiles" "$REPO/.claude/profiles"
  # A key exported in the shell that runs the tests must not reach a case.
  unset CLAUDE_CONFIG_DIR OCNUS_HARNESS OCNUS_SETUP OCNUS_SQLITE LINEAR_API_KEY
  # Nor may a run asking a worktree's copy to act on the real machine, nor
  # the card and space `task build` names to the agent running the tests, nor
  # the profile Claude Code names to it: `task answer` refuses to run in the
  # session of an agent ocnus started, and a build agent running the tests
  # is not the agent in a case. Nor may a model the human has `task brief`
  # make its briefs on.
  unset OCNUS_LIVE OCNUS_SPACE OCNUS_CARD CLAUDE_CODE_AGENT OCNUS_BRIEF_MODEL
  # Nor may what the banner reads: a case sets its own, for the terminal
  # in_terminal gives it.
  unset NO_COLOR TERM
  SK=$HOME/.claude/skills
  AG=$HOME/.claude/agents
  # Nor may the file the run writes each case's times to (OCNUS_TEST_TIMES
  # in test/run.sh), or a run the case starts would write to it too, nor the
  # shard of the cases the run runs (OCNUS_TEST_SHARD), or a run the case
  # starts would run only a part of its own, nor the run's folder
  # (OCNUS_TEST_RUN_DIR), which the case's folder is in.
  unset OCNUS_HOME OCNUS_TEST_TIMES OCNUS_TEST_SHARD OCNUS_TEST_RUN_DIR
  P=$HOME/.config/ocnus/spaces
  mkdir -p "$APP/mods" "$APP/layouts" "$TMP/bin"
  # Stub herdr-app: logs calls, and the environment each one sees in
  # herdr-env.log (see in_claude_session), reports the "test" layout as
  # shown, and names the terminal of a tab it is asked to make, and the id
  # of a space, spnew. While
  # $TMP/herdr-closed exists it answers as the app does with its window
  # closed: status shows no layout, and ls and do fail.
  cat > "$TMP/bin/herdr-app" <<EOF
#!/usr/bin/env bash
echo "\$*" >> "$TMP/herdr-calls.log"
{ printf '@@ %s\n' "\${*:1:2}"; env; } >> "$TMP/herdr-env.log"
if [ -e "$TMP/herdr-closed" ]; then
  [ "\$1" = status ] && { echo '{"errors": ["the Herdr window is not open"]}'; exit 0; }
  echo 'herdr-app: the Herdr window is not open' >&2
  exit 1
fi
[ "\$1" = status ] && echo '  "layout": "test",'
[ "\$1" = ls ] && [ -f "$TMP/herdr-ls.json" ] && cat "$TMP/herdr-ls.json"
[ "\$2" = tab.new ] && echo '  "terminal": "t9"'
[ "\$2" = space.new ] && echo '  "space": "spnew",'
exit 0
EOF
  chmod +x "$TMP/bin/herdr-app"
  # install and update load a launchd agent; no case may reach this
  # machine's launchd.
  stub_launchctl
  export PATH=$TMP/bin:/usr/bin:/bin
  E=$REPO/cli/ocnus
}

# A stand-in for macOS's launchctl, which every case has, so that no case
# loads anything into this machine's launchd. It logs each call's arguments
# on a line of launchctl-calls.log, and answers, as launchctl does:
#   print <service>        with $TMP/launchctl-print, while the agent is
#                          loaded, or fails with 113 when it is not, as for a
#                          service launchd does not know. A case writes the
#                          file to have it loaded already.
#   bootstrap <domain> <plist>
#                          by writing $TMP/launchctl-print, or fails with 5,
#                          as launchctl does, while the agent is loaded
#                          already or while $TMP/launchctl-fails exists
#   bootout <service>      by removing it, or fails with 3 while it is not
#                          loaded
# and fails for anything else.
stub_launchctl() {
  { printf '#!/usr/bin/env bash\nT=%q\n' "$TMP"; cat <<'EOF'; } > "$TMP/bin/launchctl"
printf '%s\n' "$*" >> "$T/launchctl-calls.log"
case ${1:-} in
  print)
    if [ -f "$T/launchctl-print" ]; then cat "$T/launchctl-print"; exit 0; fi
    printf 'Bad request.\nCould not find service "%s" in domain for user gui: %s\n' "${2##*/}" "$(id -u)" >&2
    exit 113 ;;
  bootstrap)
    if [ -e "$T/launchctl-fails" ] || [ -f "$T/launchctl-print" ]; then
      echo 'Bootstrap failed: 5: Input/output error' >&2
      exit 5
    fi
    printf '%s = {\n\tpath = %s\n\tstate = not running\n}\n' "$2" "$3" > "$T/launchctl-print"
    exit 0 ;;
  bootout)
    if [ -f "$T/launchctl-print" ]; then rm -f "$T/launchctl-print"; exit 0; fi
    echo 'Boot-out failed: 3: No such process' >&2
    exit 3 ;;
esac
echo "Unrecognized subcommand: ${1:-}" >&2
exit 64
EOF
  chmod +x "$TMP/bin/launchctl"
}
# Every call made to the stand-in launchctl, a line each.
launchctl_calls() { cat "$TMP/launchctl-calls.log" 2>/dev/null; }

# A case passes when it fails no check. The runner counts it from the case's
# count of failures and shows only a case that failed, so a passing case
# prints nothing of its own here.
run_case() {
  case_name=$1 case_failed=0
  # The run lists each case by the function it found, but the file can change
  # before the case runs, and a name with no function behind it would
  # otherwise pass.
  declare -F "$1" >/dev/null || { fail "there is no test case with this name"; return; }
  setup
  "$1"
  rm -rf "$TMP"
}

is_link_to() { [ -L "$1" ] && [ "$(readlink "$1")" = "$2" ]; }

# The seconds since 1970, to the millisecond or so, as jq gives them, and
# the seconds since such a time: for a case that times a command.
now() { jq -n now; }
seconds_since() { jq -n --argjson start "$1" 'now - $start'; }

# Whether the seconds $1 are less than twice the seconds $2.
under_twice() { jq -en --argjson a "$1" --argjson b "$2" '$a < 2 * $b' >/dev/null; }
