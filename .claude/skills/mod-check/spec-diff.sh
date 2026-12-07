#!/usr/bin/env bash
# spec-diff.sh [<mod>...]: how what each Herdr mod draws differs between
# origin/main and this worktree, from the element tree that
# `herdr-app check <folder> --print-spec` builds for each copy of the mod.
# The worktree is the one this script is in.
#
# It diffs the mods named, as cpu or herdr/mods/cpu, or with none named,
# each mod under herdr/mods/ that the worktree changes against where its
# branch left origin/main: committed, changed but not committed, or new and
# not yet added. For each, in the order of their names, it prints a line
# "== herdr/mods/<mod>: " and what it found:
#   the spec changed               then diff -u, origin/main's spec (-)
#                                  against the worktree's (+)
#   the spec is the same           and nothing more
#   new: origin/main has no ...    then the whole spec, as added
#   gone: the worktree has no ...  then origin/main's whole spec, as removed
# Each copy's folder shows as herdr/mods/<mod> in its spec, and check's
# closing "check passed:" line is left out, so neither shows in the diff.
#
# origin/main's copy is checked in a mktemp -d folder, which goes when the
# script ends. The worktree's is checked where it is, and check writes its
# git-ignored jsconfig.json and .d.ts files there, and nothing else. A check
# that fails is said on stderr, naming the mod and the copy, with what check
# said, and the script goes on with the other mods, then exits 1. It exits
# 2, having checked nothing, when there is no origin/main or no herdr-app.
set -uo pipefail

BASE=origin/main
ME=spec-diff
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)
ROOT=$(git -C "$HERE" rev-parse --show-toplevel 2>/dev/null) || {
  echo "$ME: $HERE is not in a git worktree" >&2
  exit 2
}
ROOT=$(cd "$ROOT" && pwd -P)

git -C "$ROOT" rev-parse --verify --quiet "$BASE^{commit}" >/dev/null || {
  echo "$ME: there is no $BASE in $ROOT: run git fetch origin" >&2
  exit 2
}
command -v herdr-app >/dev/null || {
  echo "$ME: there is no herdr-app on PATH" >&2
  exit 2
}

# The mods the worktree changes against where its branch left origin/main,
# committed or not, and new ones not yet added, a line each, sorted.
changed_mods() {
  local from
  from=$(git -C "$ROOT" merge-base "$BASE" HEAD) || return 1
  {
    git -C "$ROOT" diff --name-only "$from" -- herdr/mods/ || return 1
    git -C "$ROOT" ls-files --others --exclude-standard -- herdr/mods/
  } | awk -F/ 'NF > 3 { print $3 }' | LC_ALL=C sort -u
}

# tidy <folder> <mod>: what check printed for the folder, from stdin, with
# the folder's path as herdr/mods/<mod>, and without the closing
# "check passed:" line or the blank lines at the end.
tidy() {
  FROM=$1 TO=herdr/mods/$2 awk '
    {
      s = $0; out = ""
      while ((i = index(s, ENVIRON["FROM"])) > 0) {
        out = out substr(s, 1, i - 1) ENVIRON["TO"]
        s = substr(s, i + length(ENVIRON["FROM"]))
      }
      $0 = out s
    }
    /^check passed: / { next }
    /^$/ { blank++; next }
    { for (; blank > 0; blank--) print ""; print }'
}

# spec <folder> <mod> <file>: check the folder, and write the spec it
# prints to the file, and what it says on stderr to <file>.err, each as
# tidy leaves it. It fails when the check does.
spec() {
  local code=0
  herdr-app check "$1" --print-spec < /dev/null > "$3.raw" 2> "$3.err.raw" || code=$?
  tidy "$1" "$2" < "$3.raw" > "$3"
  tidy "$1" "$2" < "$3.err.raw" > "$3.err"
  return "$code"
}

if [ "$#" -gt 0 ]; then
  MODS=
  for mod in "$@"; do
    mod=${mod%/}
    MODS="$MODS ${mod##*/}"
  done
else
  MODS=$(changed_mods) || {
    echo "$ME: could not find where this branch left $BASE" >&2
    exit 2
  }
  if [ -z "$MODS" ]; then
    echo "$ME: this worktree changes no mod under herdr/mods/ against $BASE"
    exit 0
  fi
fi

TMPD=$(mktemp -d) || exit 2
TMPD=$(cd "$TMPD" && pwd -P)
trap 'rm -rf "$TMPD"' EXIT

failed=0
for mod in $MODS; do
  dir=herdr/mods/$mod
  was=$TMPD/main-$mod.spec
  now=$TMPD/worktree-$mod.spec
  : > "$was"
  : > "$now"
  had=1 has=1
  git -C "$ROOT" cat-file -e "$BASE:$dir" 2>/dev/null || had=0
  [ -d "$ROOT/$dir" ] || has=0
  if [ "$had" = 0 ] && [ "$has" = 0 ]; then
    echo "$ME: neither $BASE nor the worktree has $dir" >&2
    failed=1
    continue
  fi
  ok=1
  if [ "$had" = 1 ]; then
    mkdir -p "$TMPD/main"
    if ! git -C "$ROOT" archive "$BASE" "$dir" | tar -x -C "$TMPD/main"; then
      echo "$ME: could not copy $BASE's $dir" >&2
      ok=0
    elif ! spec "$TMPD/main/$dir" "$mod" "$was"; then
      { echo "$ME: herdr-app check failed on $BASE's copy of $dir:"; cat "$was.err"; } >&2
      ok=0
    fi
  fi
  if [ "$has" = 1 ] && ! spec "$ROOT/$dir" "$mod" "$now"; then
    { echo "$ME: herdr-app check failed on the worktree's copy of $dir:"; cat "$now.err"; } >&2
    ok=0
  fi
  if [ "$ok" = 0 ]; then
    failed=1
    continue
  fi
  if [ "$had" = 0 ]; then
    echo "== $dir: new: $BASE has no $dir"
  elif [ "$has" = 0 ]; then
    echo "== $dir: gone: the worktree has no $dir"
  elif cmp -s "$was" "$now"; then
    echo "== $dir: the spec is the same"
    continue
  else
    echo "== $dir: the spec changed"
  fi
  diff -u -L "$BASE $dir" -L "worktree $dir" "$was" "$now"
done
exit "$failed"
