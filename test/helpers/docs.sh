# The docs, listed for the checks that read them all, and the items of a
# list in one of them. Sourced by test/run.sh.

# The docs that say what ocnus does, a line each, from the repo's root: the
# two READMEs, then every Markdown file under guide/ and herdr/guide/, sorted
# by path. A check that reads the READMEs whole, for a word or a claim, reads
# each of these, so it reads the text the READMEs' sections moved into too.
docs_files() {
  local d
  printf '%s\n' README.md herdr/README.md
  for d in guide herdr/guide; do
    [ ! -d "$ROOT/$d" ] || (cd "$ROOT" && find "$d" -type f -name '*.md')
  done | LC_ALL=C sort
}

# Text that the line before CLAUDE.md's list of the commands a worktree's
# copy may run holds, which finds it: test/docs.sh checks the list is
# sorted, and test/guard.sh checks it against the guard.
COMMANDS_LIST='so it runs only the commands that read:'

# list_items <file> <text>: the items of the list just after the first line
# of the file that holds <text>, a line each, as list_problems in
# test/docs.sh reads them: a table's are its rows, under its head and the
# line below that.
list_items() {
  LC_ALL=C awk -v text="$2" '
    state == 0 { if (index($0, text)) state = 1; next }
    state == 3 { next }
    /^[ \t]*$/ { if (state == 2) state = 3; next }
    state == 1 { state = 2; if ($0 ~ /^[ \t]*\|/) head = 2 }
    head { head--; next }
    { print }
  ' "$1"
}
