# Tests for how the docs are written: one sentence per line, and the lists
# that cards add to sorted, one item per line, so that two cards that each
# change a doc merge into each other. Sourced by test/run.sh.

# The docs written one sentence per line, from the repo's root, a line each.
# A card that writes another doc so adds it here.
ONE_SENTENCE_PER_LINE='
CLAUDE.md
'

# Text that the line before each list cards add to holds, which finds it.
TOOLS_LIST='use the real tools listed after each area'
COMMANDS_LIST='so it runs only the commands that read:'

# sorted_lists: the lists that cards add to, a line each: the doc it is in,
# from the repo's root, a tab, then text that the line before the list
# holds. Each has one item per line, sorted by the first code span on its
# line. A card that makes another such list adds it here.
sorted_lists() {
  printf '%s\t%s\n' \
    CLAUDE.md "$TOOLS_LIST" \
    CLAUDE.md "$COMMANDS_LIST"
}

# sentence_problems <file> <name>: a line for each line of the Markdown file
# that holds the end of one sentence and the start of another, and for each
# that ends inside a sentence the next line goes on with. Each says the file
# by <name>, the line's number, what is wrong and the line. A sentence ends
# at a . ? or ! outside a code span, with any * _ ) or " that closes it. A
# line that starts a list item starts a sentence, and a table row's cells are
# each one sentence. Code blocks, headings and HTML are left out.
sentence_problems() {
  awk -v doc="$2" '
    # The line with its code spans as C and its escaped bars as P, so that
    # neither can end a sentence or a cell, its list marker gone, and the
    # spaces at its end.
    function prose(s) {
      gsub(/`[^`]*`/, "C", s)
      gsub(/\\[|]/, "P", s)
      sub(/^[ \t]*([-*+]|[0-9]+\.)[ \t]+/, "", s)
      sub(/[ \t]+$/, "", s)
      return s
    }
    function report(n, what, line) { printf "%s:%d: %s: %s\n", doc, n, what, line }
    /^[ \t]*(```|~~~)/ { code = !code; prev = 0; next }
    code { next }
    /^[ \t]*$/ || /^#/ || /^[ \t]*</ { prev = 0; next }
    /^[ \t]*\|/ {
      n = split(prose($0), cell, "|")
      for (i = 1; i <= n; i++)
        if (cell[i] ~ /[.?!][*_)"]*[ \t]+[^ \t]/) report(NR, "two sentences in one table cell", $0)
      prev = 0
      next
    }
    {
      s = prose($0)
      if (s ~ /[.?!][*_)"]*[ \t]+[^ \t]/) report(NR, "two sentences on one line", $0)
      if (prev && $0 !~ /^[ \t]*([-*+]|[0-9]+\.)[ \t]/ && last !~ /[.?!][*_)"]*$/)
        report(NR - 1, "a sentence goes on to the next line", lastline)
      prev = 1
      last = s
      lastline = $0
    }
  ' "$1"
}

# list_problems <file> <name> <text>: a line for each thing wrong with the
# list just after the first line of the file that holds <text>: a line in
# it that is not an item of its own, an item with no code span to sort it
# by, and an item whose code span sorts before the one above it, byte by
# byte. Each says the file by <name> and the line's number. Blank lines may
# come before the list, which ends at the next blank line. With no such line
# or no list after it, it says so.
list_problems() {
  LC_ALL=C awk -v doc="$2" -v text="$3" '
    function report(n, what, line) { printf "%s:%d: %s: %s\n", doc, n, what, line }
    state == 0 { if (index($0, text)) state = 1; next }
    state == 3 { next }
    /^[ \t]*$/ { if (state == 2) state = 3; next }
    state == 1 { match($0, /^ */); indent = substr($0, 1, RLENGTH); state = 2 }
    {
      if (substr($0, 1, length(indent) + 2) != (indent "- ")) {
        report(NR, "not an item of its own, as each item is one line", $0)
        next
      }
      if (!match($0, /`[^`]*`/)) { report(NR, "no code span to sort the item by", $0); next }
      key = substr($0, RSTART + 1, RLENGTH - 2)
      if (items && key < above) report(NR, "sorts before the item above it, `" above "`", $0)
      above = key
      items++
    }
    END {
      if (state == 0) printf "%s: no line holds \"%s\"\n", doc, text
      else if (!items) printf "%s: no list after the line that holds \"%s\"\n", doc, text
    }
  ' "$1"
}

# add_sorted <file> <text> <item>: add the item to the list just after the
# first line of the file that holds <text>, at its sorted place, as a card
# does: before the first item whose code span sorts after the item's, or
# after the last.
add_sorted() {
  LC_ALL=C awk -v text="$2" -v item="$3" '
    BEGIN { match(item, /`[^`]*`/); key = substr(item, RSTART + 1, RLENGTH - 2) }
    state == 0 { print; if (index($0, text)) state = 1; next }
    state == 3 { print; next }
    state == 1 && /^[ \t]*$/ { print; next }
    state == 1 { match($0, /^ */); indent = substr($0, 1, RLENGTH); state = 2 }
    /^[ \t]*$/ { print indent "- " item; print; state = 3; next }
    {
      match($0, /`[^`]*`/)
      if (substr($0, RSTART + 1, RLENGTH - 2) > key) { print indent "- " item; state = 3 }
      print
    }
    END { if (state == 2) print indent "- " item }
  ' "$1" > "$1.new" && mv "$1.new" "$1"
}

# The docs in ONE_SENTENCE_PER_LINE have one sentence on each line, and no
# sentence goes on from one line to the next.
docs_have_one_sentence_per_line() {
  local doc problems
  for doc in $ONE_SENTENCE_PER_LINE; do
    [ -f "$ROOT/$doc" ] || { fail "$doc is not there"; continue; }
    problems=$(sentence_problems "$ROOT/$doc" "$doc")
    [ -z "$problems" ] || fail "not one sentence per line:
$problems"
  done
}

# Each list that cards add to is one item per line, sorted.
lists_cards_add_to_are_sorted() {
  local doc text problems
  while IFS=$'\t' read -r doc text; do
    problems=$(list_problems "$ROOT/$doc" "$doc" "$text")
    [ -z "$problems" ] || fail "a list that cards add to is not one item per line, sorted:
$problems"
  done <<EOF
$(sorted_lists)
EOF
}

# Git in the throwaway repo of two_cards_adding_merge_clean, $CARDS.
cards_git() { git -C "$CARDS" -c user.name=t -c user.email=t@t "$@"; }

# add_a_card <branch> <area> <tool>: on a branch of its own off main, do
# what a card that adds a test area does: add the area's file, with one case
# that passes, its line in CLAUDE.md's list of the real tools each area
# uses, saying it uses <tool>, and a command of the area's name to the list
# of those a worktree's copy may run, each at its sorted place.
add_a_card() {
  cards_git checkout -q -b "$1" main
  printf '%s() { :; }\nCASES=%s\n' "in_$2" "in_$2" > "$CARDS/test/$2.sh"
  add_sorted "$CARDS/CLAUDE.md" "$TOOLS_LIST" "\`$2\`: \`$3\`"
  add_sorted "$CARDS/CLAUDE.md" "$COMMANDS_LIST" "\`$2\`"
  cards_git add -A
  cards_git commit -q -m "add the $2 area"
}

# Two cards that each add a test area and a command a worktree's copy may
# run merge into each other with no conflict, when their items sort apart:
# one card's sort first in each list, and the other's last. Neither changes
# test/run.sh, and the merged one finds and runs both areas.
two_cards_adding_merge_clean() {
  local tree out problems M=$TMP/merged d
  CARDS=$TMP/cards
  git init -q -b main "$CARDS"
  mkdir -p "$CARDS/test" "$M"
  cp "$ROOT/CLAUDE.md" "$CARDS/CLAUDE.md"
  cp "$ROOT/test/run.sh" "$ROOT/test/helpers.sh" "$CARDS/test/"
  cards_git add -A
  cards_git commit -q -m 'the docs and the runner'
  add_a_card first aaa git
  add_a_card last zzz jq
  [ "$(cards_git diff --name-only main first)" = "CLAUDE.md
test/aaa.sh" ] || fail "the first card changed other files: $(cards_git diff --name-only main first)"
  [ "$(cards_git diff --name-only main last)" = "CLAUDE.md
test/zzz.sh" ] || fail "the last card changed other files: $(cards_git diff --name-only main last)"
  tree=$(cards_git merge-tree --write-tree first last 2>&1) || { fail "the two cards conflict: $tree"; return; }
  cards_git archive "$tree" | tar -x -C "$M" || { fail "could not write out the merge"; return; }
  for d in '- `aaa`: `git`' '- `zzz`: `jq`' '  - `aaa`' '  - `zzz`'; do
    grep -qxF -- "$d" "$M/CLAUDE.md" || fail "the merged CLAUDE.md has no line '$d'"
  done
  problems=$(list_problems "$M/CLAUDE.md" CLAUDE.md "$TOOLS_LIST"; list_problems "$M/CLAUDE.md" CLAUDE.md "$COMMANDS_LIST")
  [ -z "$problems" ] || fail "the merged lists are not sorted, one item per line:
$problems"
  # The merged runner's cases copy these from beside it, as fake_suite's do.
  for d in cli herdr skills prompts agents .claude; do ln -s "$ROOT/$d" "$M/$d"; done
  out=$("$M/test/run.sh" 2>&1) || fail "the merged runner exited non-zero: $out"
  [ "$out" = "2 passed" ] || fail "the merged runner did not find and run both areas: $out"
}

# CLAUDE.md's Docs section gives the rule: one sentence per line, one
# sentence per table cell, an item at its sorted place in a list that other
# cards add to, and how to find the tests that read a doc.
claude_md_gives_the_docs_rule() {
  local section want
  section=$(awk '/^## / { on = ($0 == "## Docs") } on' "$ROOT/CLAUDE.md")
  [ -n "$section" ] || { fail "CLAUDE.md has no Docs section"; return; }
  for want in 'one sentence per line' 'one sentence per table cell' 'its sorted place' \
    "search \`test/\` for the file's path"; do
    case $section in *"$want"*) ;; *) fail "CLAUDE.md's Docs section does not say '$want'" ;; esac
  done
}

CASES="docs_have_one_sentence_per_line lists_cards_add_to_are_sorted
  two_cards_adding_merge_clean claude_md_gives_the_docs_rule"
