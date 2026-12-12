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
  # Kept before the run's folder is unset below: where the run's one copy of
  # the read-only trees is, for setup to link them to.
  SHARED=
  [ -z "${OCNUS_TEST_RUN_DIR:-}" ] || ! shared_copy "$OCNUS_TEST_RUN_DIR" || SHARED=${TMP%/*}/shared
  # And where the run keeps its one copy of each stand-in program, which
  # stand_in links the case's programs to (helpers/programs.sh). A case with
  # none writes programs of its own.
  PROGRAMS=
  [ -z "${OCNUS_TEST_RUN_DIR:-}" ] || [ ! -d "$OCNUS_TEST_RUN_DIR/programs" ] || PROGRAMS=${TMP%/*}/programs
  # Where a run the case starts, as test/runner.sh's cases do, finds this
  # run's index of cli/lib, which it copies when its cli/lib is the same
  # (shared_build).
  if [ -n "$SHARED" ]; then export OCNUS_TEST_LIB_INDEX=$SHARED/cli/lib.index; else unset OCNUS_TEST_LIB_INDEX; fi
  export HOME=$TMP/home
  unset HERDR_APP_HOME
  APP=$HOME/.config/herdr-app
  mkdir -p "$REPO/.git" "$REPO/cli" "$REPO/herdr/mods/cpu" "$REPO/herdr/mods/layout-switch" "$REPO/herdr/layouts"
  # Every real mod has a mod.json, and a folder without one is not linked.
  echo x > "$REPO/herdr/mods/cpu/main.js"
  echo '{}' > "$REPO/herdr/mods/cpu/mod.json"
  echo x > "$REPO/herdr/mods/layout-switch/main.js"
  echo '{}' > "$REPO/herdr/mods/layout-switch/mod.json"
  echo '{}' > "$REPO/herdr/layouts/default.json"
  echo '{}' > "$REPO/herdr/layouts/test.json"
  # The CLI, the template of a space's SPACE.md, the skills, prompts and
  # agents, and the reviewer and verifier for work on ocnus, which a clone
  # writes into Claude Code's agents folder. No case changes them but the few
  # that call own_copy first, so in a run they are linked to the run's one
  # copy rather than copied into each case's folder: the copies were most of
  # what a case wrote, and every file written is work for macOS's file-event
  # daemon (LAB-478). The single files are hard links, since cli/ocnus finds
  # its repo from its own real path, which a symlink would put in the run's
  # copy. The trees are symlinks, since a hard link is still a new path for
  # each file. A case with no run's folder, as run.sh --case alone, copies
  # them, as does one whose run could not make its copy.
  mkdir -p "$REPO/herdr/spaces/template" "$REPO/.claude"
  local p=''
  for p in $SHARED_FILES; do
    if [ -z "$SHARED" ] || ! ln "$SHARED/$p" "$REPO/$p" 2>/dev/null; then cp "$ROOT/$p" "$REPO/$p"; fi
  done
  # The run's index of cli/lib, so that every case's CLI loads only what its
  # command reaches, as an installed one does (cli/lib-index). A case with no
  # run's copy has none, and its CLI loads every file of cli/lib.
  [ -z "$SHARED" ] || ln "$SHARED/cli/lib.index" "$REPO/cli/lib.index" 2>/dev/null || true
  for p in $SHARED_TREES; do
    if [ -n "$SHARED" ]; then ln -s "$SHARED/$p" "$REPO/$p"; else cp -R "$ROOT/$p" "$REPO/$p"; fi
  done
  # A key exported in the shell that runs the tests must not reach a case.
  unset CLAUDE_CONFIG_DIR OCNUS_HARNESS OCNUS_SETUP OCNUS_SQLITE LINEAR_API_KEY
  # Nor may a run asking a worktree's copy to act on the real machine, nor
  # the card and space `task build` names to the agent running the tests, nor
  # the caller ocnus names it (OCNUS_CALLER), which would count a case's
  # Linear requests as that agent's, nor the profile Claude Code names to
  # it: `task answer` refuses to run in the session of an agent ocnus
  # started, and a build agent running the tests is not the agent in a case. Nor may a model the human has `task brief`
  # make its briefs on. Nor may the terminal herdr-core names to whatever
  # runs the tests in it (HC_TERMINAL_ID), which `task new` and `task start`
  # ask hc about as their own (in_chat and in_agent, in task.sh): a case
  # that runs a command in a terminal names it itself.
  unset OCNUS_LIVE OCNUS_SPACE OCNUS_CARD OCNUS_CALLER CLAUDE_CODE_AGENT OCNUS_BRIEF_MODEL HC_TERMINAL_ID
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
  # Nor may what ocnus update installs (OCNUS_NPM_SPEC), exported for a
  # one-off install: it overrides the channel the install cases check, and
  # the cases that need it set it themselves.
  unset OCNUS_NPM_SPEC
  # The cache of Linear's answers off (linear-cache.sh): a case gives each
  # call to the stand-in for Linear its own answer, and counts its calls,
  # so every question is asked. The cases of the cache turn it on.
  export OCNUS_LINEAR_CACHE=0
  P=$HOME/.config/ocnus/spaces
  mkdir -p "$APP/mods" "$APP/layouts" "$TMP/bin"
  # Stub herdr-app: logs calls, and the environment each one sees in
  # herdr-env.log (see in_claude_session), reports the "test" layout as
  # shown, and names the terminal of a tab it is asked to make, and the id
  # of a space, spnew. While
  # $TMP/herdr-closed exists it answers as the app does with its window
  # closed: status shows no layout, and ls and do fail.
  stand_in "$TMP/bin/herdr-app" <<EOF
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
  # install and update load a launchd agent; no case may reach this
  # machine's launchd.
  stub_launchctl
  export PATH=$TMP/bin:/usr/bin:/bin
  E=$REPO/cli/ocnus
}

# What setup links, in a run, from the run's one copy, paths under the repo:
# the single files, hard-linked, and the trees, symlinked.
SHARED_FILES='cli/ocnus cli/host-mark cli/agent-mark cli/agent-rules cli/turn-mark cli/lib-index herdr/spaces/template/SPACE.md'
SHARED_TREES='cli/lib skills prompts agents .claude/profiles'

# shared_copy <run's folder>: make sure the run has its one copy of what
# setup links, <folder>/shared, copied from $ROOT, and beside it the checksum
# of all in it, <folder>/shared.sum, which the run checks the copy against
# as it ends (test/run.sh). The first case of the run to get here makes them,
# under the lock folder shared.lock, which mkdir makes for one case alone and
# in which it writes its name, case, and its pid, and the others wait until
# the copy is there. The copy is built as shared.tmp and moved into place
# whole, so that no case sees part of it. Fails, and the case copies what it
# needs itself, when the copy cannot be made, or the case making it has gone
# without making it. Each step of making it runs through shared_step, and
# when one fails, which it was and what it printed go in shared.failed,
# which the run shows as it ends (shared_missing), since a passing case's
# output is never shown.
shared_copy() {
  local d=$1/shared pid=''
  [ -d "$d" ] && return 0
  if mkdir "$d.lock" 2>/dev/null; then
    echo "${case_name:-}" > "$d.lock/case"
    echo "$$" > "$d.lock/pid"
    rm -rf "$d.tmp"
    SHARED_WHY=
    if shared_build "$d.tmp" &&
      shared_step "take the copy's checksum" shared_sum "$d.tmp" "$1/shared.sum" &&
      shared_step "move the copy into place" mv "$d.tmp" "$d"; then
      return 0
    fi
    rm -rf "$d.tmp" "$1/shared.sum"
    printf '%s\n' "${SHARED_WHY:-No step said why.}" > "$1/shared.failed"
    return 1
  fi
  until [ -d "$d" ]; do
    [ ! -e "$1/shared.failed" ] || return 1
    [ ! -f "$d.lock/pid" ] || IFS= read -r pid < "$d.lock/pid" || pid=''
    if [ -n "$pid" ] && ! kill -0 "$pid" 2>/dev/null && [ ! -d "$d" ]; then return 1; fi
    sleep 0.05
  done
}

# shared_step <step> <command>...: run one step of making the run's shared
# copy, keeping all it prints. When it fails, SHARED_WHY says which step it
# was, its exit code and what it printed, for shared_copy to write into
# shared.failed.
SHARED_WHY=
shared_step() {
  local step=$1 said='' code=0
  shift
  said=$("$@" 2>&1) && return 0
  code=$?
  if [ -n "$said" ]; then
    SHARED_WHY="The step \"$step\" failed, with exit $code, and printed:
$(sed 's/^/  /' <<< "$said")"
  else
    SHARED_WHY="The step \"$step\" failed, with exit $code, and printed nothing."
  fi
  return 1
}

# shared_build <folder>: copy what setup links from $ROOT into <folder>,
# then write the index of its cli/lib with its cli/lib-index, or copy the one
# of the run this run was started from, $OCNUS_TEST_LIB_INDEX, when what that
# one was written from, its cli/lib, cli/ocnus and cli/lib-index, is the
# same. cli/ocnus takes the index for fresh while nothing it was written from
# is newer, by the second on bash 3.2, so the copy is dated a minute before
# the index, and both long ago: a file a case writes into a cli/lib of its
# own, or a cli/ocnus or cli/lib-index of its own, in any second, is newer.
# Each step runs through shared_step, which notes the one that fails.
shared_build() {
  local p from=${OCNUS_TEST_LIB_INDEX:-}
  shared_step "make the copy's folders" mkdir -p "$1/cli" "$1/herdr/spaces/template" "$1/.claude" || return 1
  for p in $SHARED_FILES $SHARED_TREES; do
    shared_step "copy $p" cp -R "$ROOT/$p" "$1/$p" || return 1
  done
  shared_step "date the copy" touch -t 200101010000 "$1/cli/lib" "$1"/cli/lib/* "$1/cli/ocnus" "$1/cli/lib-index" || return 1
  if [ -f "$from" ] && diff -r "${from%.index}" "$1/cli/lib" > /dev/null 2>&1 &&
    cmp -s "${from%/*}/ocnus" "$1/cli/ocnus" && cmp -s "${from%/*}/lib-index" "$1/cli/lib-index"; then
    shared_step "copy the index of cli/lib of the run this one was started from" cp "$from" "$1/cli/lib.index" || return 1
  else
    shared_step "write the index of cli/lib with cli/lib-index" "$1/cli/lib-index" || return 1
  fi
  shared_step "date the index" touch -t 200101010001 "$1/cli/lib.index"
}

# shared_sum <folder> [<file>]: a line for each path in <folder>, sorted by
# path: the checksum of a file's contents, x for an executable file, o for
# anything else, then the path, as ./skills/sdlc-plan/SKILL.md, one space
# between them, written into <file> when one is given. shasum puts two, which
# the sed makes one, so that the run can take the path from each line that
# changed with one pattern (test/run.sh).
shared_sum() {
  [ -z "${2:-}" ] || { shared_sum "$1" > "$2"; return; }
  (
    cd "$1" || exit 1
    {
      find . -type f -exec shasum {} + | sed 's/^\([^ ]*\)  /\1 /'
      find . -type f -perm -u+x -exec printf 'x %s\n' {} +
      find . ! -type f -exec printf 'o %s\n' {} +
    } | LC_ALL=C sort -k2 -k1,1
  )
}

# shared_missing <run's folder>: what the run says once, as it ends, when it
# has no shared copy: that its cases copied the trees themselves, then why,
# from shared.failed, or that the case making it went away, named from
# shared.lock. Nothing when it has its copy, or when no case began one.
shared_missing() {
  local who=''
  [ ! -d "$1/shared" ] || return 0
  [ -f "$1/shared.failed" ] || [ -d "$1/shared.lock" ] || return 0
  echo "No shared copy: this run could not make its one copy of what setup links, so each case copied the trees into its own folder."
  if [ -f "$1/shared.failed" ]; then
    cat "$1/shared.failed"
  else
    [ ! -f "$1/shared.lock/case" ] || IFS= read -r who < "$1/shared.lock/case" || true
    echo "The case making it${who:+, $who,} went away without making it."
  fi
}

# own_copy <path>: give the case a copy of its own, from $ROOT, of a file or
# tree setup links, such as skills or cli/ocnus, in place of its link to the
# run's one copy, which the other cases of the run read. A case that changes
# one calls it first, or the run fails as it ends, naming what changed. A
# path the case has a copy of already is copied again.
own_copy() {
  local p=$REPO/$1
  if [ -L "$p" ]; then
    rm "$p" && cp -R "$ROOT/$1" "$p"
  elif [ -f "$p" ]; then
    cp "$ROOT/$1" "$p.own" && mv -f "$p.own" "$p"
  elif [ -d "$p" ]; then
    rm -rf "$p" && cp -R "$ROOT/$1" "$p"
  else
    false
  fi || fail "could not give the case a copy of its own of $1"
}

# A stand-in for macOS's launchctl, which every case has, so that no case
# loads anything into this machine's launchd. It logs each call's arguments
# on a line of launchctl-calls.log, and answers, as launchctl does, for each
# agent apart, by its label: the one that wakes ocnus's watch on the merges
# is loaded while $TMP/launchctl-print exists, as cases have long written
# it, and any other while $TMP/launchctl-print.<label> does.
#   print <service>        with that file, while the agent is loaded, or
#                          fails with 113 when it is not, as for a service
#                          launchd does not know. A case writes the file to
#                          have it loaded already.
#   bootstrap <domain> <plist>
#                          by writing the file for the plist's Label, or
#                          fails with 5, as launchctl does, while that agent
#                          is loaded already or while $TMP/launchctl-fails
#                          exists. It runs nothing: a case runs the agent's
#                          command as launchd would, with launchd_run.
#   bootout <service>      by removing it, or fails with 3 while it is not
#                          loaded
# and fails for anything else.
stub_launchctl() {
  { printf '#!/usr/bin/env bash\nT=%q\n' "$TMP"; cat <<'EOF'; } | stand_in "$TMP/bin/launchctl"
printf '%s\n' "$*" >> "$T/launchctl-calls.log"
# The file that says the agent of the label is loaded.
loaded() {
  if [ "$1" = com.johngaynor.ocnus.merges ]; then printf '%s\n' "$T/launchctl-print"
  else printf '%s\n' "$T/launchctl-print.$1"
  fi
}
case ${1:-} in
  print)
    f=$(loaded "${2##*/}")
    if [ -f "$f" ]; then cat "$f"; exit 0; fi
    printf 'Bad request.\nCould not find service "%s" in domain for user gui: %s\n' "${2##*/}" "$(id -u)" >&2
    exit 113 ;;
  bootstrap)
    label=$(sed -n '/<key>Label<\/key>/{n;s/^[[:space:]]*<string>\(.*\)<\/string>$/\1/p;q;}' "$3" 2>/dev/null) || label=''
    [ -n "$label" ] || label=$(basename "$3" .plist)
    f=$(loaded "$label")
    if [ -e "$T/launchctl-fails" ] || [ -f "$f" ]; then
      echo 'Bootstrap failed: 5: Input/output error' >&2
      exit 5
    fi
    printf '%s = {\n\tpath = %s\n\tstate = not running\n}\n' "$2/$label" "$3" > "$f"
    exit 0 ;;
  bootout)
    f=$(loaded "${2##*/}")
    if [ -f "$f" ]; then rm -f "$f"; exit 0; fi
    echo 'Boot-out failed: 3: No such process' >&2
    exit 3 ;;
esac
echo "Unrecognized subcommand: ${1:-}" >&2
exit 64
EOF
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
