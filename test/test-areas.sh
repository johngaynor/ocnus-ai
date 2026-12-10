# Tests for scripts/test-areas, the dev script that prints the test areas a
# change needs, by tracing what it changed to the areas that reach it, with
# the call graph `cli/lib-index --calls` prints. Each case runs the script
# from a git repo of its own in the case's folder, with the script and
# cli/lib-index linked in from this repo. Sourced by test/run.sh.

# areas_repo <dir>: a small repo at <dir>, its files committed, with a CLI of
# two commands, alpha, whose arms up and down call alpha_up and alpha_down,
# and beta, which calls "${KIND}_go", as red_go; two files of cli/lib; the
# helpers setup, which reaches stand_up, lone, which one area calls, and
# chain_a, which calls chain_b; a here-string and a shift, one with
# parentheses in it, in a function of a helper and of cli/lib, before a
# statement each file runs as it loads;
# docs_files; a test/shared family, fam; and
# three areas:
#   up    sources fam, runs alpha up, and calls lone and fam_used, and names
#         skills/demo/SKILL.md
#   down  sources fam, runs alpha down, through as_me, a wrapper with a
#         here-string and a shift before its run of the CLI, and beta, and
#         calls chain_a
#   any   runs alpha "$sub", calls chain_a and docs_files, and names
#         fam_used, which it has not sourced
areas_repo() {
  local d=$1
  mkdir -p "$d/cli/lib" "$d/scripts" "$d/test/helpers" "$d/test/shared" "$d/skills/demo" "$d/guide"
  cat > "$d/cli/ocnus" <<'EOF'
#!/usr/bin/env bash
# The small CLI.
set -euo pipefail
usage() {
  echo 'usage: ocnus alpha|beta'
}
REPO=$(cd -P "$(dirname "$0")/.." && pwd)
for part in "$REPO"/cli/lib/*.sh; do
  . "$part"
done
start_up
case ${1:-help} in
  alpha) shift; cmd_alpha "$@" ;;
  beta) shift; cmd_beta "$@" ;;
  help | -h | --help) usage ;;
  *) usage >&2; exit 2 ;;
esac
EOF
  cat > "$d/cli/lib/one.sh" <<'EOF'
# The commands.
ONE_NAME=one
start_up() {
  : started
}
cmd_alpha() {
  case ${1:-} in
    up) shift; alpha_up "$@" ;;
    down) shift; alpha_down "$@" ;;
  esac
}
alpha_up() {
  shared_step up
}
alpha_down() {
  echo down
}
cmd_beta() {
  "${KIND}_go" "$@"
}
EOF
  cat > "$d/cli/lib/two.sh" <<'EOF'
shared_step() {
  echo "step $1"
}
red_go() {
  echo red
}
two_words() {
  grep -q two <<< 'two words'
  : $(( (n*(m)) << m ))
}
TWO_LATE=1
EOF
  cat > "$d/test/helpers/case.sh" <<'EOF'
# What every case starts from.
CASE_READY=1
setup() {
  stand_up
}
run_case() {
  setup
  "$1"
}
stand_up() {
  : up
}
lone() {
  : lone
}
chain_a() {
  chain_b
}
chain_b() {
  : b
}
shifted() {
  grep -q x <<< "abc"
  : $((1 << 2))
  : $(( (n*(m)) << m ))
}
CASE_LATE=1
EOF
  cat > "$d/test/helpers/docs.sh" <<'EOF'
docs_files() {
  printf '%s\n' README.md guide/topic.md
}
EOF
  cat > "$d/test/shared/fam.sh" <<'EOF'
FAM_READY=1
fam_used() {
  : used
}
EOF
  cat > "$d/test/up.sh" <<'EOF'
. "${BASH_SOURCE[0]%/*}/shared/fam.sh"
case_up() {
  "$E" alpha up
  lone
  fam_used
  grep -q x "$ROOT/skills/demo/SKILL.md"
}
EOF
  cat > "$d/test/down.sh" <<'EOF'
. "${BASH_SOURCE[0]%/*}/shared/fam.sh"
as_me() {
  grep -q x <<< "abc"
  : $(( (n*(m)) << m ))
  "$E" "$@"
}
case_down() {
  as_me alpha down
  "$E" beta
  chain_a
}
EOF
  cat > "$d/test/any.sh" <<'EOF'
case_any() {
  local sub
  for sub in up down; do
    "$E" alpha "$sub"
  done
  chain_a
  docs_files
  echo fam_used
}
EOF
  echo 'run the areas' > "$d/test/run.sh"
  echo 'Say what you mean.' > "$d/skills/demo/SKILL.md"
  echo '# Topic' > "$d/guide/topic.md"
  echo '# Small' > "$d/README.md"
  echo '{}' > "$d/package.json"
  echo 'setup:' > "$d/justfile"
  git init -q -b main "$d"
  areas_programs "$d"
  git -C "$d" add -A
  git -C "$d" -c user.name=t -c user.email=t@t commit -q -m base
}

# areas_programs <dir>: the script and cli/lib-index, from this repo, in
# <dir>.
areas_programs() {
  stand_in "$1/scripts/test-areas" < "$ROOT/scripts/test-areas"
  stand_in "$1/cli/lib-index" < "$ROOT/cli/lib-index"
}

# areas_run <dir> [<arg>...]: run the script in <dir>, into $TMP/areas.out
# and $TMP/areas.err, with its exit code in areas_code.
areas_run() {
  local d=$1
  shift
  areas_code=0
  "$d/scripts/test-areas" "$@" > "$TMP/areas.out" 2> "$TMP/areas.err" || areas_code=$?
}

case_test_areas_maps_each_change() {
  local d=$TMP/small label='' arg='' change='' want='' err='' got=''
  areas_repo "$d"
  # Each row: a label, the commit to give (none for the default, the commit
  # origin's default branch and HEAD share), the change, what the script
  # prints, and what its stderr holds.
  while IFS='|' read -r label arg change want err; do
    [ -n "$label" ] || continue
    git -C "$d" checkout -q -- . && git -C "$d" clean -qfd
    areas_programs "$d"
    (cd "$d" && eval "$change") || { fail "$label: could not make the change"; continue; }
    if [ "$arg" = none ]; then areas_run "$d"; else areas_run "$d" "$arg"; fi
    got=$(cat "$TMP/areas.out")
    case $want in
      'exit 2')
        [ "$areas_code" = 2 ] || fail "$label: exited $areas_code, not 2: $(cat "$TMP/areas.err")"
        [ -z "$got" ] || fail "$label: printed $got" ;;
      *)
        [ "$areas_code" = 0 ] || { fail "$label: exited $areas_code: $(cat "$TMP/areas.err")"; continue; }
        [ "$got" = "$want" ] || fail "$label: printed '$got', not '$want': $(cat "$TMP/areas.err")" ;;
    esac
    if [ -n "$err" ]; then
      grep -qF -- "$err" "$TMP/areas.err" || fail "$label: said nothing of $err: $(cat "$TMP/areas.err")"
    elif [ "$want" != 'exit 2' ] && [ -s "$TMP/areas.err" ]; then
      fail "$label: said $(cat "$TMP/areas.err")"
    fi
  done <<'EOF'
no change|HEAD|:||
a commit it cannot read|nosuch|:|exit 2|nosuch
no commit, and no default branch to start from|none|:|exit 2|default branch
no commit: the one HEAD shares with origin's default branch|none|git update-ref refs/remotes/origin/main HEAD && git symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main && perl -0pi -e 's/: lone/: alone/' test/helpers/case.sh|up|
a helper one area calls|HEAD|perl -0pi -e 's/: lone/: alone/' test/helpers/case.sh|up|
a helper reached through another helper|HEAD|perl -0pi -e 's/: b/: bee/' test/helpers/case.sh|any down|
a helper setup reaches|HEAD|perl -0pi -e 's/: up\n/: upright\n/' test/helpers/case.sh|all|stand_up
a comment in a helper|HEAD|perl -0pi -e 's/(lone\(\) \{\n)/$1  # Alone.\n/' test/helpers/case.sh||
a function of test/shared, which only the areas that source it have|HEAD|perl -0pi -e 's/: used/: in use/' test/shared/fam.sh|up|
a function one arm of a command reaches|HEAD|perl -0pi -e 's/shared_step up/shared_step upward/' cli/lib/one.sh|any up|
a function of another file of cli/lib that arm calls|HEAD|perl -0pi -e 's/step \$1/stepped \$1/' cli/lib/two.sh|any up|
a function called by a name built at run time|HEAD|perl -0pi -e 's/echo red/echo crimson/' cli/lib/two.sh|down|
a function removed|HEAD|perl -0pi -e 's/alpha_down\(\) \{\n  echo down\n\}\n//' cli/lib/one.sh|any down|
an arm of the CLI|HEAD|perl -0pi -e 's/beta\) shift; cmd_beta/beta) shift; KIND=red cmd_beta/' cli/ocnus|down|
a function every start of the CLI calls|HEAD|perl -0pi -e 's/: started/: begun/' cli/lib/one.sh|all|start_up
what the CLI runs as it starts|HEAD|perl -0pi -e 's/\nstart_up\n/\n: begin\nstart_up\n/' cli/ocnus|all|cli/ocnus
what a file of cli/lib runs as it loads|HEAD|perl -0pi -e 's/ONE_NAME=one/ONE_NAME=first/' cli/lib/one.sh|all|cli/lib/one.sh
what a helper runs as it loads|HEAD|perl -0pi -e 's/CASE_READY=1/CASE_READY=2/' test/helpers/case.sh|all|test/helpers/case.sh
what a helper runs as it loads, after a here-string and a shift|HEAD|perl -0pi -e 's/CASE_LATE=1/CASE_LATE=2/' test/helpers/case.sh|all|test/helpers/case.sh
what a file of cli/lib runs as it loads, after a here-string|HEAD|perl -0pi -e 's/TWO_LATE=1/TWO_LATE=2/' cli/lib/two.sh|all|cli/lib/two.sh
what a file of test/shared runs as it loads|HEAD|perl -0pi -e 's/FAM_READY=1/FAM_READY=2/' test/shared/fam.sh|down up|
an area's own file|HEAD|echo '# More.' >> test/any.sh|any|
the runner|HEAD|echo more >> test/run.sh|all|test/run.sh
package.json|HEAD|echo '{"a": 1}' > package.json|all|package.json
the justfile|HEAD|echo 'more:' >> justfile|all|justfile
cli/lib-index|HEAD|rm cli/lib-index && echo '# More.' > cli/lib-index|all|cli/lib-index
a new script no test names|HEAD|echo 'echo hi' > scripts/greet|all|scripts/greet
a skill one area names by its path|HEAD|echo 'Mean it.' >> skills/demo/SKILL.md|up|
a guide, which docs_files lists|HEAD|echo 'More.' >> guide/topic.md|any|
Markdown no test names|HEAD|echo '# Notes' > notes.md||
EOF
}

# LAB-580's own example, on a copy of this repo's cli/, test/ and scripts/:
# a change to the body of the chmod guard in test/helpers/programs.sh needs
# the areas whose cases run chmod, not every area, since setup reaches it
# only through /bin/chmod, which is a path, not a call.
case_test_areas_keeps_the_chmod_guard_to_its_areas() {
  local d=$TMP/real got=''
  mkdir -p "$d"
  cp -R "$ROOT/cli" "$ROOT/test" "$ROOT/scripts" "$d/" || { fail "could not copy the repo"; return; }
  rm -f "$d/cli/lib.index"
  git init -q -b main "$d"
  areas_programs "$d"
  git -C "$d" add -A
  git -C "$d" -c user.name=t -c user.email=t@t commit -q -m base
  perl -0pi -e 's/(\nchmod\(\) \{\n)/$1  : guarded\n/' "$d/test/helpers/programs.sh"
  git -C "$d" diff --quiet && { fail "could not change the chmod guard"; return; }
  areas_run "$d" HEAD
  [ "$areas_code" = 0 ] || { fail "exited $areas_code: $(cat "$TMP/areas.err")"; return; }
  got=$(cat "$TMP/areas.out")
  [ -n "$got" ] && [ "$got" != all ] || fail "printed '$got': $(cat "$TMP/areas.err")"
  [ ! -s "$TMP/areas.err" ] || fail "said $(cat "$TMP/areas.err")"
  case " $got " in *" install "*) ;; *) fail "left out install, whose cases run chmod: $got" ;; esac
  case " $got " in *" gotchas "*) fail "named gotchas, which runs no chmod: $got" ;; esac
}
