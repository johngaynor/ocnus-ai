# Tests for the mod-check skill in .claude/skills/mod-check/, which the build
# step and the review step of a card that changes a Herdr mod use: what
# CLAUDE.md and the skill say, the skill's spec-diff.sh, which diffs what
# `herdr-app check <mod> --print-spec` prints for a worktree's copy of each
# mod against origin/main's copy, and its window.sh, which starts a second
# Herdr window on the worktree's mods for `herdr-app shot`. Each case that
# runs a script makes a real repo in its throwaway folder, cloned from a bare
# origin whose main has three mods, with a stand-in herdr-app, and for
# window.sh a stand-in hc too. Sourced by test/run.sh.

MOD_CHECK=$ROOT/.claude/skills/mod-check

# git in the throwaway worktree, as someone with a name: HOME is empty here.
mc_git() { git -C "$WORK" -c user.name=t -c user.email=t@t "$@"; }

# Make $WORK a task's worktree of a repo whose main, on a bare origin at
# $TMP/origin.git, has the mods cpu, steps and usage, each a main.js of two
# lines and a mod.json, with herdr/.gitignore and the skill as they are
# here, then a branch for a card. herdr-app is stub_check's.
mod_repo() {
  local seed=$TMP/seed mod
  WORK=$TMP/work
  for mod in cpu steps usage; do
    mkdir -p "$seed/herdr/mods/$mod"
    printf 'h_flex .size_full\n  text "%s"\n' "$mod" > "$seed/herdr/mods/$mod/main.js"
    echo '{}' > "$seed/herdr/mods/$mod/mod.json"
  done
  cp "$ROOT/herdr/.gitignore" "$seed/herdr/.gitignore"
  mkdir -p "$seed/.claude/skills"
  cp -R "$MOD_CHECK" "$seed/.claude/skills/mod-check"
  git init -q -b main "$seed"
  git -C "$seed" add -A
  git -C "$seed" -c user.name=t -c user.email=t@t commit -q -m start
  git clone -q --bare "$seed" "$TMP/origin.git"
  git clone -q "$TMP/origin.git" "$WORK"
  rm -rf "$seed"
  mc_git checkout -q -b feat/abc-1-x
  stub_check
}

# A stand-in for herdr-app, in place of the one setup makes, that answers
# `check <folder> --print-spec` as the real one does: it writes
# jsconfig.json and gpui-kit.d.ts into the folder, prints the folder's
# main.js as the spec, then a blank line and `check passed: <folder>`. A
# folder with no main.js, or whose main.js has the line BROKEN, fails as the
# real one does, saying so on stderr, with exit 1. Each call is logged in
# check-calls.log.
stub_check() {
  { printf '#!/usr/bin/env bash\nT=%q\n' "$TMP"; cat <<'EOF'; } > "$TMP/bin/herdr-app"
echo "$*" >> "$T/check-calls.log"
[ "$1" = check ] && [ "$3" = --print-spec ] || exit 2
dir=$2
if [ ! -f "$dir/main.js" ]; then
  printf '`%s` does not exist\n\ncheck failed: %s\n' "$dir" "$dir" >&2
  exit 1
fi
echo '{}' > "$dir/jsconfig.json"
echo '// types' > "$dir/gpui-kit.d.ts"
if grep -qx BROKEN "$dir/main.js"; then
  printf 'nope is not defined\n    at <anonymous> (%s/main.js?v=1:1:1)\n\ncheck failed: %s\n' "$dir" "$dir" >&2
  exit 1
fi
cat "$dir/main.js"
printf '\ncheck passed: %s\n' "$dir"
EOF
  chmod +x "$TMP/bin/herdr-app"
}

# Write the lines given as the worktree's main.js of the mod $1, with a
# mod.json, and commit them on the branch.
commit_mod() {
  local mod=$1
  shift
  mkdir -p "$WORK/herdr/mods/$mod"
  printf '%s\n' "$@" > "$WORK/herdr/mods/$mod/main.js"
  echo '{}' > "$WORK/herdr/mods/$mod/mod.json"
  mc_git add -A
  mc_git commit -q -m "feat: change $mod"
}

# Run the throwaway worktree's spec-diff.sh with the arguments given, from
# the worktree's root, with what it prints in out and err, and its exit code
# in code.
spec_diff() {
  code=0
  out=$(cd "$WORK" && .claude/skills/mod-check/spec-diff.sh "$@" 2> "$TMP/spec-diff.err") || code=$?
  err=$(cat "$TMP/spec-diff.err")
}

# What spec-diff printed has the line $1, or, with a third argument, err has.
said_line() { grep -qxF -- "$1" <<<"${3:-$out}" || fail "${2:-spec-diff} printed no line '$1': ${3:-$out}"; }

# The skill's SKILL.md, and the section of CLAUDE.md from its heading $1 to
# the next heading of its level.
skill() { cat "$MOD_CHECK/SKILL.md" 2>/dev/null; }
claude_md_section() { awk -v h="$1" '$0 == h { on = 1; print; next } on && /^## / { exit } on' "$ROOT/CLAUDE.md"; }

# The value of the field $1 in the frontmatter of the skill, without quotes.
skill_field() {
  skill | awk -v f="$1" 'NR == 1 && $0 == "---" { on = 1; next } on && $0 == "---" { exit } on && index($0, f ": ") == 1 { print substr($0, length(f) + 3) }' |
    sed 's/^"\(.*\)"$/\1/'
}

# On a card that changes a file under herdr/mods/, CLAUDE.md sends the build
# step and the review step to the skill, and on a card that changes no mod it
# does not: the skill is named mod-check, and Claude Code offers it for the
# files under herdr/mods/.
case_claude_md_sends_mod_cards_to_the_skill() {
  local section want
  [ -f "$MOD_CHECK/SKILL.md" ] || { fail "there is no .claude/skills/mod-check/SKILL.md"; return; }
  [ "$(skill_field name)" = mod-check ] || fail "the skill's name is '$(skill_field name)', not mod-check"
  [ "$(skill_field paths)" = 'herdr/mods/**' ] || fail "the skill's paths is '$(skill_field paths)', not herdr/mods/**"
  [ -n "$(skill_field description)" ] || fail "the skill has no description"
  section=$(claude_md_section '## Checking a mod change')
  [ -n "$section" ] || { fail "CLAUDE.md has no section '## Checking a mod change'"; return; }
  for want in 'On a card that changes a file under `herdr/mods/`, the build step and the review step load the `mod-check` skill, in `.claude/skills/mod-check/`, and check the change with it before anything is pushed.' \
    'On a card that changes no file under `herdr/mods/`, neither step uses it.'; do
    grep -qxF -- "$want" <<<"$section" || fail "CLAUDE.md's section on checking a mod change has no line: $want"
  done
}

# The skill has the build step's hand-off and the review step's Review say,
# for each Done when item about what a mod shows, whether the spec diff
# shows it met, shows it not met, or cannot show it, which the Review puts
# under For the human; and a mod origin/main does not have is all new.
case_skill_judges_each_done_when_item() {
  local text want
  text=$(skill)
  for want in 'spec-diff.sh' '**Met**' '**Not met**' '**The spec cannot show it**' \
    "the build step's hand-off" 'the Review' '**For the human.**' 'origin/main' 'as added'; do
    grep -qF -- "$want" <<<"$text" || fail "the skill does not say: $want"
  done
}

# The skill has a new face drawn under checking(), as test-runs' checked()
# draws each of its faces, and says that check does no layout or paint, and
# that the jsconfig.json and .d.ts files it writes are git-ignored and not
# work to commit.
case_skill_names_the_gotchas() {
  local text want
  text=$(skill)
  for want in '`checking()`' '`checked()`' '`herdr/mods/test-runs/main.js`' 'no layout or paint' \
    '`jsconfig.json`' '`.d.ts`' 'git-ignored' 'never work to commit'; do
    grep -qF -- "$want" <<<"$text" || fail "the skill does not say: $want"
  done
}

# A mod the branch changes shows its spec's changed lines, origin/main's as
# removed and the worktree's as added, with neither copy's folder in them.
case_spec_diff_shows_what_a_change_draws() {
  mod_repo
  commit_mod cpu 'h_flex .size_full' '  text "CPU %"'
  spec_diff cpu
  [ "$code" = 0 ] || fail "spec-diff exited $code: $out $err"
  said_line '== herdr/mods/cpu: the spec changed'
  said_line '--- origin/main herdr/mods/cpu'
  said_line '+++ worktree herdr/mods/cpu'
  said_line '-  text "cpu"'
  said_line '+  text "CPU %"'
  ! grep -qF -- "$TMP" <<<"$out" || fail "the diff names a copy's folder: $out"
  [ "$(grep -c '^[-+] ' <<<"$out")" = 2 ] || fail "the diff has more than the line that changed: $out"
}

# A mod the branch does not change prints that its spec is the same, and no
# diff: each copy's folder, in check's last line, is left out of its spec.
case_spec_diff_says_when_the_spec_is_the_same() {
  mod_repo
  commit_mod cpu 'h_flex .size_full' '  text "CPU %"'
  spec_diff steps
  [ "$code" = 0 ] || fail "spec-diff exited $code: $out $err"
  [ "$out" = '== herdr/mods/steps: the spec is the same' ] || fail "spec-diff printed more than that the spec is the same: $out"
  [ "$(grep -c 'herdr/mods/steps --print-spec$' "$TMP/check-calls.log")" = 2 ] ||
    fail "spec-diff did not check both copies of steps: $(cat "$TMP/check-calls.log")"
}

# A mod that origin/main does not have yet is diffed against an empty spec,
# so its whole spec shows as added, and one the worktree no longer has
# shows origin/main's as removed.
case_spec_diff_shows_a_new_mod_as_all_new() {
  mod_repo
  commit_mod fresh 'v_flex' '  text "new"'
  mc_git rm -q -r herdr/mods/usage
  mc_git commit -q -m 'feat: drop usage'
  spec_diff fresh herdr/mods/usage/
  [ "$code" = 0 ] || fail "spec-diff exited $code: $out $err"
  said_line '== herdr/mods/fresh: new: origin/main has no herdr/mods/fresh'
  said_line '@@ -0,0 +1,2 @@'
  said_line '+v_flex'
  said_line '+  text "new"'
  said_line '== herdr/mods/usage: gone: the worktree has no herdr/mods/usage'
  said_line '@@ -1,2 +0,0 @@'
  said_line '-  text "usage"'
}

# With no mods named, it diffs each mod the worktree changes against where
# its branch left origin/main, in the order of their names: committed,
# changed but not committed, or new and not yet added. It checks no other.
case_spec_diff_finds_the_mods_the_branch_changes() {
  mod_repo
  commit_mod usage 'v_flex' '  text "Usage"'
  printf 'h_flex\n  text "CPU %%"\n' > "$WORK/herdr/mods/cpu/main.js"
  mkdir -p "$WORK/herdr/mods/fresh"
  printf 'v_flex\n  text "new"\n' > "$WORK/herdr/mods/fresh/main.js"
  spec_diff
  [ "$code" = 0 ] || fail "spec-diff exited $code: $out $err"
  [ "$(grep '^== ' <<<"$out")" = '== herdr/mods/cpu: the spec changed
== herdr/mods/fresh: new: origin/main has no herdr/mods/fresh
== herdr/mods/usage: the spec changed' ] || fail "spec-diff did not diff cpu, fresh and usage, in that order: $out"
  ! grep -q 'mods/steps' "$TMP/check-calls.log" || fail "spec-diff checked steps, which the branch does not change"
}

# With no mods named, and no mod changed, it says so, and checks nothing.
case_spec_diff_says_when_no_mod_changed() {
  mod_repo
  spec_diff
  [ "$code" = 0 ] || fail "spec-diff exited $code: $out $err"
  said_line 'spec-diff: this worktree changes no mod under herdr/mods/ against origin/main'
  [ ! -e "$TMP/check-calls.log" ] || fail "spec-diff ran herdr-app: $(cat "$TMP/check-calls.log")"
}

# A check that fails on the worktree's copy exits 1, naming the mod and the
# copy, with what check said and without the copy's folder, and the other
# mods named are diffed still.
case_spec_diff_names_a_failing_check() {
  mod_repo
  commit_mod cpu 'h_flex' BROKEN
  spec_diff cpu steps
  [ "$code" = 1 ] || fail "spec-diff exited $code, not 1: $out $err"
  said_line "spec-diff: herdr-app check failed on the worktree's copy of herdr/mods/cpu:" "spec-diff's stderr" "$err"
  said_line 'nope is not defined' "spec-diff's stderr" "$err"
  said_line 'check failed: herdr/mods/cpu' "spec-diff's stderr" "$err"
  said_line '== herdr/mods/steps: the spec is the same'
  ! grep -q '== herdr/mods/cpu' <<<"$out" || fail "spec-diff printed a diff for cpu, whose check failed: $out"
}

# A check that fails on origin/main's copy exits 1 too, naming that copy.
case_spec_diff_names_a_check_that_fails_on_origin_main() {
  mod_repo
  commit_mod usage 'v_flex' BROKEN
  mc_git push -q origin HEAD:main
  mc_git fetch -q origin
  commit_mod usage 'v_flex' '  text "fixed"'
  spec_diff usage
  [ "$code" = 1 ] || fail "spec-diff exited $code, not 1: $out $err"
  said_line "spec-diff: herdr-app check failed on origin/main's copy of herdr/mods/usage:" "spec-diff's stderr" "$err"
}

# It leaves nothing in the worktree to commit: the files check writes into
# the worktree's mod are git-ignored, and origin/main's copy is checked in a
# folder that is gone once it ends.
case_spec_diff_leaves_the_worktree_clean() {
  local copy
  mod_repo
  commit_mod cpu 'h_flex .size_full' '  text "CPU %"'
  spec_diff cpu
  [ "$code" = 0 ] || fail "spec-diff exited $code: $out $err"
  [ -f "$WORK/herdr/mods/cpu/jsconfig.json" ] && [ -f "$WORK/herdr/mods/cpu/gpui-kit.d.ts" ] ||
    fail "the stand-in check wrote no jsconfig.json and .d.ts into the worktree's mod"
  [ -z "$(mc_git status --porcelain --untracked-files=all)" ] || fail "the worktree has changes: $(mc_git status --porcelain --untracked-files=all)"
  copy=$(awk '{ print $2 }' "$TMP/check-calls.log" | grep -vF "$WORK/")
  [ -n "$copy" ] || { fail "spec-diff did not check a copy outside the worktree: $(cat "$TMP/check-calls.log")"; return; }
  [ ! -e "$copy" ] || fail "origin/main's copy is still there: $copy"
}

# With no origin/main, it says to fetch, exits 2 and checks nothing.
case_spec_diff_needs_origin_main() {
  mod_repo
  mc_git update-ref -d refs/remotes/origin/main
  commit_mod cpu 'h_flex' '  text "CPU %"'
  spec_diff cpu
  [ "$code" = 2 ] || fail "spec-diff exited $code, not 2: $out $err"
  grep -qF 'there is no origin/main' <<<"$err" || fail "spec-diff did not say there is no origin/main: $err"
  [ ! -e "$TMP/check-calls.log" ] || fail "spec-diff ran herdr-app: $(cat "$TMP/check-calls.log")"
}

# Make $WORK a linked worktree, as a task's is, of the repo mod_repo makes,
# with the repo's cli/ and showcase layout, and a mod folder with no
# mod.json, which Herdr does not load. herdr-app and hc are stub_window's.
window_repo() {
  mod_repo
  mkdir -p "$WORK/herdr/mods/no-json" "$WORK/herdr/layouts" "$WORK/cli"
  echo x > "$WORK/herdr/mods/no-json/main.js"
  cp "$ROOT/herdr/layouts/showcase.json" "$WORK/herdr/layouts/showcase.json"
  cp "$ROOT/cli/ocnus" "$ROOT/cli/host-mark" "$WORK/cli/"
  cp -R "$ROOT/cli/lib" "$WORK/cli/lib"
  mc_git add -A
  mc_git commit -q -m 'feat: a cli and a layout'
  mc_git worktree add -q -b feat/abc-2-window "$TMP/wt"
  WORK=$TMP/wt
  mkdir -p "$TMP/w"
  stub_window
}

# Stand-ins for herdr-app and hc, in place of those setup and stub_check
# make, that answer window.sh as the real ones do. Each call is logged in
# window-calls.log, with the HERDR_APP_HOME, HC_SESSION and XDG_STATE_HOME it
# saw. herdr-app with no arguments is the app: it writes the environment it
# got to window-app.env, starts its core, a sleep whose pid is in core.pid
# beside the core.json naming it in its session's state folder, makes
# herdr-app.sock in its home, and runs until it is ended. status answers
# with the showcase layout while that window is up, but for no window while
# $TMP/window-silent exists; shot writes the file it is given. hc's server
# status names the session's core, or, while $TMP/hc-other-core exists, a
# core that is not the window's, and server stop ends the session's core.
stub_window() {
  { printf '#!/usr/bin/env bash\nT=%q\n' "$TMP"; cat <<'EOF'; } > "$TMP/bin/herdr-app"
printf '%s | home=%s session=%s state=%s\n' "$*" "${HERDR_APP_HOME-}" "${HC_SESSION-}" "${XDG_STATE_HOME-}" >> "$T/window-calls.log"
case ${1:-} in
  '')
    env > "$T/window-app.env"
    core=$XDG_STATE_HOME/herdr-core/$HC_SESSION
    mkdir -p "$core"
    printf '{\n  "id": "core-%s",\n  "name": "stand-in"\n}\n' "$HC_SESSION" > "$core/core.json"
    sleep 60 &
    echo $! > "$core/core.pid"
    : > "$HERDR_APP_HOME/herdr-app.sock"
    trap 'rm -f "$HERDR_APP_HOME/herdr-app.sock"; exit 0' TERM
    while :; do sleep 0.1; done
    ;;
  --version) echo 'herdr-app 0.1.20' ;;
  status)
    if [ -e "$HERDR_APP_HOME/herdr-app.sock" ] && [ ! -e "$T/window-silent" ]; then
      printf '{\n  "layout": "showcase",\n  "errors": []\n}\n'
    else
      echo "herdr-app: no Herdr window at $HERDR_APP_HOME/herdr-app.sock" >&2
      exit 1
    fi
    ;;
  do) echo '{"ok": true}' ;;
  shot) echo PNG > "$2" && echo "$2" ;;
  *) exit 2 ;;
esac
EOF
  { printf '#!/usr/bin/env bash\nT=%q\n' "$TMP"; cat <<'EOF'; } > "$TMP/bin/hc"
printf 'hc %s | session=%s state=%s\n' "$*" "${HC_SESSION-}" "${XDG_STATE_HOME-}" >> "$T/window-calls.log"
core=${XDG_STATE_HOME-}/herdr-core/${HC_SESSION-}
case "$*" in
  'server status --json')
    if [ -e "$T/hc-other-core" ]; then
      echo '{"pid": 1, "core": {"id": "the-humans"}}'
      exit 0
    fi
    pid=$(cat "$core/core.pid" 2>/dev/null)
    if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
      printf '{"pid": %s, "core": {"id": "%s"}}\n' "$pid" "$(sed -n 's/.*"id": "\(.*\)".*/\1/p' "$core/core.json")"
    else
      echo '{"error": {"kind": "not_running"}}' >&2
      exit 1
    fi
    ;;
  'server stop')
    pid=$(cat "$core/core.pid" 2>/dev/null)
    [ -n "$pid" ] && kill "$pid" 2>/dev/null
    rm -f "$core/core.pid"
    echo '{"stopped": true}'
    ;;
  *) exit 2 ;;
esac
EOF
  chmod +x "$TMP/bin/herdr-app" "$TMP/bin/hc"
}

# Run the throwaway worktree's window.sh with the arguments given, from the
# worktree's root, with its window's folder made in $TMP/w, with what it
# prints in out and err, and its exit code in code.
window_sh() {
  code=0
  out=$(cd "$WORK" && OCNUS_WINDOW_TMP=$TMP/w .claude/skills/mod-check/window.sh "$@" 2> "$TMP/window.err") || code=$?
  err=$(cat "$TMP/window.err")
}

# The value of the variable $1 in the environment the stand-in app got.
app_env() { sed -n "s/^$1=//p" "$TMP/window-app.env" 2>/dev/null; }

# The pid of the stand-in app, and of its core, in the window's folder $1.
window_pids() { cat "$1/app.pid" "$1/state/herdr-core/$(app_env HC_SESSION)/core.pid" 2>/dev/null; }

# Each pid given has ended.
ended() {
  local pid
  for pid in "$@"; do
    ! kill -0 "$pid" 2>/dev/null || fail "process $pid is still running: $(ps -o command= -p "$pid")"
  done
}

# start makes a window on a home of its own: its mods link the worktree's
# that Herdr loads, its layouts are copies, so that Herdr's writes to a
# layout stay there, its core's session and state are its own, and it shows
# showcase, with a space opened in the folder given. shot saves the window's
# frame, asking that home. stop ends the app and its core and removes the
# folder, and nothing under HOME, the human's Herdr home included, changed.
case_window_starts_shoots_and_stops_on_a_home_of_its_own() {
  local before dir home pids
  window_repo
  mkdir -p "$TMP/space"
  before=$(machine_snapshot)
  window_sh start "$TMP/space"
  [ "$code" = 0 ] || { fail "start exited $code: $out $err"; return; }
  dir=$out
  home=$dir/home
  case $dir in "$TMP/w/ocnus-window."*) ;; *) fail "the window's folder is not in OCNUS_WINDOW_TMP: $dir" ;; esac
  [ "$(cat "$TMP/work/.git/worktrees/wt/ocnus-window")" = "$dir" ] ||
    fail "the worktree's git folder does not name the window's folder"
  [ "$(readlink "$home/mods/cpu")" = "$WORK/herdr/mods/cpu" ] || fail "the window's mods/cpu does not link the worktree's: $(ls -l "$home/mods")"
  [ "$(readlink "$home/mods/usage")" = "$WORK/herdr/mods/usage" ] || fail "the window's mods/usage does not link the worktree's"
  [ ! -e "$home/mods/no-json" ] || fail "the window links a mod folder that has no mod.json"
  [ -f "$home/layouts/showcase.json" ] && [ ! -L "$home/layouts/showcase.json" ] ||
    fail "the window's showcase.json is not a copy: $(ls -l "$home/layouts")"
  cmp -s "$home/layouts/showcase.json" "$WORK/herdr/layouts/showcase.json" || fail "the window's showcase.json is not the worktree's"
  grep -qF '"layout": "showcase", "frame.welcomed": "skipped"' "$home/shared.json" || fail "shared.json: $(cat "$home/shared.json")"
  grep -qF '"last_run": "0.1.20"' "$home/update-notes.json" || fail "update-notes.json: $(cat "$home/update-notes.json")"
  grep -qF '"telemetry": false' "$home/settings.json" || fail "settings.json: $(cat "$home/settings.json")"
  [ "$(app_env HERDR_APP_HOME)" = "$home" ] || fail "the app's HERDR_APP_HOME is $(app_env HERDR_APP_HOME), not $home"
  [ "$(app_env HC_SESSION)" = "w${dir##*.}" ] || fail "the app's HC_SESSION is $(app_env HC_SESSION), not w${dir##*.}"
  [ "$(app_env XDG_STATE_HOME)" = "$dir/state" ] || fail "the app's XDG_STATE_HOME is $(app_env XDG_STATE_HOME)"
  grep -qxF "do layout.switch --name showcase | home=$home session=w${dir##*.} state=$dir/state" "$TMP/window-calls.log" ||
    fail "start did not show showcase in the window: $(cat "$TMP/window-calls.log")"
  grep -qxF "do space.new --name space --folder $TMP/space | home=$home session=w${dir##*.} state=$dir/state" "$TMP/window-calls.log" ||
    fail "start did not open a space in the folder given: $(cat "$TMP/window-calls.log")"
  pids=$(window_pids "$dir")
  [ "$(printf '%s\n' "$pids" | grep -c .)" = 2 ] || fail "no app and core pids in the window's folder: $pids"
  kill -0 $pids 2>/dev/null || fail "the app or its core is not running after start"

  window_sh shot "$TMP/shots.png"
  [ "$code" = 0 ] || fail "shot exited $code: $out $err"
  [ "$out" = "$TMP/shots.png" ] && [ -s "$TMP/shots.png" ] || fail "shot made no picture at $TMP/shots.png: $out"
  grep -qxF "shot $TMP/shots.png | home=$home session=w${dir##*.} state=$dir/state" "$TMP/window-calls.log" ||
    fail "shot did not ask the window's home: $(cat "$TMP/window-calls.log")"

  window_sh stop
  [ "$code" = 0 ] || fail "stop exited $code: $out $err"
  grep -qxF "hc server stop | session=w${dir##*.} state=$dir/state" "$TMP/window-calls.log" ||
    fail "stop did not stop the window's core: $(cat "$TMP/window-calls.log")"
  ended $pids
  [ ! -e "$dir" ] || fail "the window's folder is still there"
  [ ! -e "$TMP/work/.git/worktrees/wt/ocnus-window" ] || fail "the worktree still names a window"
  [ "$(machine_snapshot)" = "$before" ] || fail "changed a file under HOME"
  [ -z "$(mc_git status --porcelain)" ] || fail "the worktree has changes: $(mc_git status --porcelain)"
}

# The window's mods run the ocnus on its PATH, the worktree's cli/ocnus,
# which refuses a write. The app gets none of the agent's own variables
# that name the human's core, its terminal, its card or a live run.
case_window_gives_its_mods_the_worktrees_guarded_ocnus() {
  local dir path name
  window_repo
  HC_TERMINAL_ID=t7 HC_SOCKET=/x.sock OCNUS_LIVE=1 OCNUS_CARD=ABC-2 OCNUS_SPACE=demo CLAUDECODE=1 window_sh start
  [ "$code" = 0 ] || { fail "start exited $code: $out $err"; return; }
  dir=$out
  path=$(app_env PATH)
  [ "${path%%:*}" = "$WORK/cli" ] || fail "the worktree's cli/ is not first on the app's PATH: $path"
  [ "$(PATH=$path command -v ocnus)" = "$WORK/cli/ocnus" ] || fail "ocnus on the app's PATH is $(PATH=$path command -v ocnus)"
  for name in HC_TERMINAL_ID HC_SOCKET OCNUS_LIVE OCNUS_CARD OCNUS_SPACE CLAUDECODE; do
    ! grep -q "^$name=" "$TMP/window-app.env" || fail "the app got the agent's $name"
  done
  out=$(env -u OCNUS_LIVE PATH="$path" ocnus task new demo ABC-1 2>&1) && fail "the window's ocnus ran task new: $out"
  grep -qF "this is the copy of ocnus in the worktree $WORK" <<<"$out" || fail "the window's ocnus did not stop at the guard: $out"
  [ ! -e "$P/demo" ] || fail "task new made the space demo"
  window_sh stop
  [ ! -e "$dir" ] || fail "stop left the window's folder"
}

# A worktree has one window at a time: start refuses while it is up, and
# shot refuses once it is stopped. A first start that failed would leave no
# window up, so that the second would start one: the case says so instead.
case_window_start_refuses_a_second_window() {
  local dir
  window_repo
  window_sh start
  [ "$code" = 0 ] || { fail "the first start exited $code: $out $err"; return; }
  dir=$out
  window_sh start
  [ "$code" = 1 ] || fail "a second start exited $code, not 1: $out $err"
  grep -qF "this worktree's window is up already, in $dir" <<<"$err" || fail "a second start did not say a window is up: $err"
  [ "$(grep -c '^ | home' "$TMP/window-calls.log")" = 1 ] || fail "a second app was started: $(cat "$TMP/window-calls.log")"
  window_sh stop
  window_sh shot
  [ "$code" = 1 ] || fail "shot with no window up exited $code, not 1: $out $err"
  grep -qF 'this worktree has no window up' <<<"$err" || fail "shot did not say no window is up: $err"
}

# stop stops only the window's own core, the one whose state is in its
# folder: when the session reaches another core, it ends the app, leaves
# that core and the folder as they are, and says so.
case_window_stops_only_its_own_core() {
  local dir pids
  window_repo
  window_sh start
  dir=$out
  pids=$(window_pids "$dir")
  : > "$TMP/hc-other-core"
  window_sh stop
  [ "$code" = 1 ] || fail "stop exited $code, not 1: $out $err"
  grep -qF "reaches the core the-humans, not its own, core-w${dir##*.}" <<<"$err" || fail "stop did not say the core is not its own: $err"
  ! grep -q '^hc server stop' "$TMP/window-calls.log" || fail "stop stopped a core that is not the window's"
  [ -d "$dir" ] || fail "stop removed the folder of a window whose core it left"
  rm "$TMP/hc-other-core"
  window_sh stop
  [ "$code" = 0 ] || fail "stop exited $code once the core was its own: $out $err"
  ended $pids
  [ ! -e "$dir" ] || fail "stop left the window's folder"
}

# A window that does not answer in OCNUS_WINDOW_WAIT seconds is stopped,
# with its core, and start says so and exits 1.
case_window_start_stops_a_window_that_does_not_answer() {
  local dir pids
  window_repo
  : > "$TMP/window-silent"
  OCNUS_WINDOW_WAIT=2 window_sh start
  [ "$code" = 1 ] || fail "start exited $code, not 1: $out $err"
  grep -qF 'the window did not answer in 2s' <<<"$err" || fail "start did not say the window did not answer: $err"
  dir=$(ls -d "$TMP"/w/ocnus-window.* 2>/dev/null)
  [ -z "$dir" ] || fail "start left the window's folder: $dir"
  pids=$(awk '/^ \| home/ { n++ } END { print n }' "$TMP/window-calls.log")
  [ "$pids" = 1 ] || fail "start ran the app $pids times"
  grep -q '^hc server stop' "$TMP/window-calls.log" || fail "start did not stop the window's core"
  [ ! -e "$TMP/work/.git/worktrees/wt/ocnus-window" ] || fail "the worktree still names a window"
}

# CLAUDE.md allows the second window, as the only app the build and review
# steps start, and only on a card that changes a mod, and sdlc-build, which
# ships to every space, still starts no app.
case_claude_md_allows_the_window_on_mod_cards_only() {
  local section want
  section=$(claude_md_section '## Checking a mod change')
  for want in "On a card that changes a file under \`herdr/mods/\`, and on no other, the build step and the review step may start one app: the second Herdr window that the skill's \`window.sh\` starts, as the human allowed on LAB-329." \
    'On any other card, in this repo or another, they start no app.'; do
    grep -qxF -- "$want" <<<"$section" || fail "CLAUDE.md's section on checking a mod change has no line: $want"
  done
  grep -qF 'start no app' "$ROOT/skills/sdlc-build/SKILL.md" || fail "skills/sdlc-build/SKILL.md no longer says to start no app"
}

# The skill has the build and review steps start the window, shoot the
# changed mod in showcase, judge from the picture each item the spec cannot
# show, and stop it.
case_skill_shoots_the_changed_mod() {
  local text want
  text=$(skill)
  for want in '.claude/skills/mod-check/window.sh start' '.claude/skills/mod-check/window.sh shot' \
    '.claude/skills/mod-check/window.sh stop' '`showcase`' 'Read' 'clipping' 'text width' \
    '**The spec cannot show it**' 'the guard'; do
    grep -qF -- "$want" <<<"$text" || fail "the skill does not say: $want"
  done
  ! grep -qF 'It starts no app' <<<"$text" || fail "the skill still says it starts no app"
}
