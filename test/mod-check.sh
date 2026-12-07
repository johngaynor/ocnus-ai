# Tests for the mod-check skill in .claude/skills/mod-check/, which the build
# step and the review step of a card that changes a Herdr mod use: what
# CLAUDE.md and the skill say, and the skill's spec-diff.sh, which diffs what
# `herdr-app check <mod> --print-spec` prints for a worktree's copy of each
# mod against origin/main's copy. Each case that runs the script makes a
# real repo in its throwaway folder, cloned from a bare origin whose main has
# three mods, with a stand-in herdr-app. Sourced by test/run.sh.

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
said_line() { printf '%s\n' "${3:-$out}" | grep -qxF -- "$1" || fail "${2:-spec-diff} printed no line '$1': ${3:-$out}"; }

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
