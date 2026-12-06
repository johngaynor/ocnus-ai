# The docs, listed for the checks that read them all. Sourced by
# test/run.sh.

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
