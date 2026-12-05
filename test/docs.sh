# Tests for how the docs are written: one sentence per line, and the lists
# that cards add to sorted, one item per line, so that two cards that each
# change a doc merge into each other; a docs file of its own for each Herdr
# mod and layout; and links that lead to what they name. Sourced by
# test/run.sh.

# The docs written one sentence per line, from the repo's root, a line each,
# beside every file under guide/ and herdr/guide/ that docs_files lists. A
# card that writes another doc so, such as a README, adds it here.
ONE_SENTENCE_PER_LINE='
CLAUDE.md
'

# Text that the line before each list cards add to holds, which finds it.
TOOLS_LIST='use the real tools listed after each area'
COMMANDS_LIST='so it runs only the commands that read:'
WHATS_HERE="## What's here"

# sorted_lists: the lists that cards add to, a line each: the doc it is in,
# from the repo's root, a tab, then text that the line before the list
# holds. Each has one item per line, sorted by the first code span on its
# line: a table's items are its rows, under its head. A card that makes
# another such list adds it here.
sorted_lists() {
  printf '%s\t%s\n' \
    CLAUDE.md "$TOOLS_LIST" \
    CLAUDE.md "$COMMANDS_LIST" \
    herdr/README.md "$WHATS_HERE"
}

# sentence_problems <file> <name>: a line for each line of the Markdown file
# that holds the end of one sentence and the start of another, and for each
# that ends inside a sentence the next line goes on with. Each says the file
# by <name>, the line's number, what is wrong and the line. A sentence ends
# at a . ? or ! outside a code span, with any * _ ) or " that closes it, but
# for a ? or ! before a lowercase letter, as a label such as Approve? is in
# the middle of a sentence. A line that starts a list item starts a
# sentence, and a table row's cells are each one sentence. Code blocks,
# headings and HTML are left out.
sentence_problems() {
  LC_ALL=C awk -v doc="$2" '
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
    # Whether s holds the end of a sentence and the start of another.
    function two(s) { return s ~ /\.[*_)"]*[ \t]+[^ \t]/ || s ~ /[?!][*_)"]*[ \t]+[^ \ta-z]/ }
    function report(n, what, line) { printf "%s:%d: %s: %s\n", doc, n, what, line }
    /^[ \t]*(```|~~~)/ { code = !code; prev = 0; next }
    code { next }
    /^[ \t]*$/ || /^#/ || /^[ \t]*</ { prev = 0; next }
    /^[ \t]*\|/ {
      n = split(prose($0), cell, "|")
      for (i = 1; i <= n; i++)
        if (two(cell[i])) report(NR, "two sentences in one table cell", $0)
      prev = 0
      next
    }
    {
      s = prose($0)
      if (two(s)) report(NR, "two sentences on one line", $0)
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
# come before the list, which ends at the next blank line. A list that is a
# table has its rows for items, under its head and the line below that. With
# no such line or no list after it, it says so.
list_problems() {
  LC_ALL=C awk -v doc="$2" -v text="$3" '
    function report(n, what, line) { printf "%s:%d: %s: %s\n", doc, n, what, line }
    state == 0 { if (index($0, text)) state = 1; next }
    state == 3 { next }
    /^[ \t]*$/ { if (state == 2) state = 3; next }
    state == 1 {
      match($0, /^ */)
      indent = substr($0, 1, RLENGTH)
      state = 2
      if (substr($0, RLENGTH + 1, 1) == "|") { mark = "|"; head = 2 } else mark = "- "
    }
    head { head--; next }
    {
      if (substr($0, 1, length(indent) + length(mark)) != (indent mark)) {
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
# after the last. In a table, the item is a whole row, and goes under the
# table's head.
add_sorted() {
  LC_ALL=C awk -v text="$2" -v item="$3" '
    BEGIN { match(item, /`[^`]*`/); key = substr(item, RSTART + 1, RLENGTH - 2) }
    state == 0 { print; if (index($0, text)) state = 1; next }
    state == 3 { print; next }
    state == 1 && /^[ \t]*$/ { print; next }
    state == 1 {
      match($0, /^ */)
      indent = substr($0, 1, RLENGTH)
      state = 2
      if (substr($0, RLENGTH + 1, 1) == "|") { mark = ""; head = 2 } else mark = "- "
    }
    head { head--; print; next }
    /^[ \t]*$/ { print indent mark item; print; state = 3; next }
    {
      match($0, /`[^`]*`/)
      if (substr($0, RSTART + 1, RLENGTH - 2) > key) { print indent mark item; state = 3 }
      print
    }
    END { if (state == 2) print indent mark item }
  ' "$1" > "$1.new" && mv "$1.new" "$1"
}

# The docs in ONE_SENTENCE_PER_LINE, and the files under guide/ and
# herdr/guide/, have one sentence on each line, and no sentence goes on from
# one line to the next.
docs_have_one_sentence_per_line() {
  local doc problems
  for doc in $ONE_SENTENCE_PER_LINE $(docs_files | grep -E '^(herdr/)?guide/'); do
    [ -f "$ROOT/$doc" ] || { fail "$doc is not there"; continue; }
    problems=$(sentence_problems "$ROOT/$doc" "$doc")
    [ -z "$problems" ] || fail "not one sentence per line:
$problems"
  done
}

# The first cell of each row What's here in herdr/README.md has, a line
# each, sorted by path: a link over the path to the docs file of the mod or
# layout. Each folder in herdr/mods with a mod.json is a mod, as install
# links it, and each .json in herdr/layouts a layout. spaces/template/, the
# one other row, has no file of its own, and links to the Spaces section.
whats_here_paths() {
  local d name
  {
    for d in "$ROOT"/herdr/layouts/*.json; do
      [ -f "$d" ] || continue
      name=${d##*/}
      printf '[`layouts/%s`](guide/layouts/%s.md)\n' "$name" "${name%.json}"
    done
    for d in "$ROOT"/herdr/mods/*/; do
      [ -f "$d/mod.json" ] || continue
      name=${d%/}
      name=${name##*/}
      printf '[`mods/%s/`](guide/mods/%s.md)\n' "$name" "$name"
    done
    printf '%s\n' '[`spaces/template/`](#spaces)'
  } | LC_ALL=C sort
}

# Each mod and each layout has a docs file of its own, herdr/guide/mods/
# <mod>.md or herdr/guide/layouts/<layout>.md, and each file there is a mod's
# or a layout's. What's here in herdr/README.md is their index: a row for
# each path, sorted by path, each a link to the file over the path, then one
# sentence.
every_mod_and_layout_has_its_file() {
  local h=$ROOT/herdr d name rows got want problems
  for d in "$h"/layouts/*.json; do
    [ -f "$d" ] || continue
    name=${d##*/}
    name=${name%.json}
    [ -f "$h/guide/layouts/$name.md" ] || fail "the layout $name has no docs file, herdr/guide/layouts/$name.md"
  done
  for d in "$h"/mods/*/; do
    [ -f "$d/mod.json" ] || continue
    name=${d%/}
    name=${name##*/}
    [ -f "$h/guide/mods/$name.md" ] || fail "the mod $name has no docs file, herdr/guide/mods/$name.md"
  done
  for d in "$h"/guide/layouts/*.md; do
    [ -f "$d" ] || continue
    name=${d##*/}
    [ -f "$h/layouts/${name%.md}.json" ] || fail "herdr/guide/layouts/$name is the docs file of no layout in herdr/layouts"
  done
  for d in "$h"/guide/mods/*.md; do
    [ -f "$d" ] || continue
    name=${d##*/}
    [ -f "$h/mods/${name%.md}/mod.json" ] || fail "herdr/guide/mods/$name is the docs file of no mod in herdr/mods"
  done
  # The table's rows, under its head and the line below it.
  rows=$(awk '/^## / { on = ($0 == "## What'"'"'s here") } on && /^\|/' "$h/README.md" | sed 1,2d)
  [ -n "$rows" ] || { fail "herdr/README.md's What's here has no table"; return; }
  got=$(printf '%s\n' "$rows" | awk -F'|' '{ sub(/^ +/, "", $2); sub(/ +$/, "", $2); print $2 }')
  want=$(whats_here_paths)
  [ "$got" = "$want" ] || fail "What's here's rows are not a link over each path to its docs file, sorted by path, and no others (< is a row wanted, > a row there):
$(diff <(printf '%s\n' "$want") <(printf '%s\n' "$got"))"
  printf '%s\n' "$rows" > "$TMP/whats-here.md"
  problems=$(sentence_problems "$TMP/whats-here.md" "What's here"
    printf '%s\n' "$rows" | awk -F'|' 'NF != 4 || $3 !~ /[.?!] *$/ { print "a row that is not a link and one sentence: " $0 }')
  [ -z "$problems" ] || fail "What's here's rows are not one sentence each:
$problems"
}

# link_problems <doc>...: for each relative link in the Markdown files,
# named from the repo's root, a line of a tab-separated pair: the path it
# leads to, from the repo's root, and where the link is, as
# <doc>:<line>: <target>. After it comes a line saying so when the link's
# #anchor names no heading of the file it leads to. A link that is empty or
# leads out of the repo has only a line saying so, with no pair. Links are
# read outside code blocks and code spans. A heading's anchor is
# its slug, as GitHub makes it: its text lowercased, with each character but
# a letter, a digit, a space, - or _ left out and each space made a -, and
# -1, -2 and so on after a slug the file has had before. A file a link leads
# to that is not one of <doc> is read for its headings too.
link_problems() {
  LC_ALL=C awk '
    function slug(h, s) {
      s = h
      sub(/^#+[ \t]+/, "", s)
      sub(/[ \t]+#+[ \t]*$/, "", s)
      sub(/[ \t]+$/, "", s)
      gsub(/\]\([^)]*\)/, "", s)
      s = tolower(s)
      gsub(/[^a-z0-9 _-]/, "", s)
      gsub(/ /, "-", s)
      return s
    }
    function heading(file, h, s) {
      s = slug(h)
      if (seen[file, s]++) s = s "-" (seen[file, s] - 1)
      anchor[file, s] = 1
    }
    function headings(file, line, code) {
      read[file] = 1
      while ((getline line < file) > 0) {
        if (line ~ /^[ \t]*(```|~~~)/) { code = !code; continue }
        if (!code && line ~ /^#+[ \t]/) heading(file, line)
      }
      close(file)
    }
    # The path p, from the folder of the file f, with each . and .. gone.
    function resolve(f, p, n, i, part, out, k, r, d) {
      d = f
      if (!sub(/\/[^\/]*$/, "", d)) d = ""
      n = split(d "/" p, part, "/")
      k = 0
      for (i = 1; i <= n; i++) {
        if (part[i] == "" || part[i] == ".") continue
        if (part[i] == ".." && k > 0 && out[k] != "..") { k--; continue }
        out[++k] = part[i]
      }
      r = ""
      for (i = 1; i <= k; i++) r = r (i > 1 ? "/" : "") out[i]
      return r
    }
    FNR == 1 { code = 0; read[FILENAME] = 1 }
    /^[ \t]*(```|~~~)/ { code = !code; next }
    code { next }
    /^#+[ \t]/ { heading(FILENAME, $0) }
    {
      s = $0
      gsub(/`[^`]*`/, "", s)
      while (match(s, /\]\([^)]*\)/)) {
        t = substr(s, RSTART + 2, RLENGTH - 3)
        s = substr(s, RSTART + RLENGTH)
        if (t ~ /^[a-z][a-z0-9+.-]*:/) continue
        links++
        at[links] = FILENAME ":" FNR ": " t
        from[links] = FILENAME
        target[links] = t
      }
    }
    END {
      for (i = 1; i <= links; i++) {
        t = target[i]
        p = t
        a = ""
        if (index(t, "#")) { p = substr(t, 1, index(t, "#") - 1); a = substr(t, index(t, "#") + 1) }
        if (t == "") { print at[i] "is an empty link"; continue }
        f = p == "" ? from[i] : resolve(from[i], p)
        if (f == "" || f ~ /^\.\.(\/|$)/) { print at[i] " leads out of the repo"; continue }
        print f "\t" at[i]
        if (a == "") continue
        if (!(f in read)) headings(f)
        if (!((f, a) in anchor)) print at[i] " names no heading of " f
      }
    }
  ' "$@"
}

# Every relative link in the docs leads to a file or folder that is there,
# and each #anchor to a heading of the file it names: in the files
# docs_files lists, CLAUDE.md and GLOSSARY.md.
docs_links_resolve() {
  local docs out path where problems=
  docs=$(docs_files)
  out=$(cd "$ROOT" && link_problems $docs CLAUDE.md GLOSSARY.md) || { fail "could not read the links: $out"; return; }
  while IFS= read -r path; do
    case $path in
      '') ;;
      *$'\t'*)
        where=${path#*$'\t'}
        path=${path%%$'\t'*}
        [ -e "$ROOT/$path" ] || problems="$problems$where leads to nothing"$'\n' ;;
      *) problems="$problems$path"$'\n' ;;
    esac
  done <<EOF
$out
EOF
  [ -z "$problems" ] || fail "these links lead nowhere:
$problems"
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

# The row What's here gives the mod $1: a link to its docs file over its
# path, then one sentence.
mod_row() { printf '| [`mods/%s/`](guide/mods/%s.md) | A mod a card adds. |' "$1" "$1"; }

# add_a_card <branch> <area> <tool>: on a branch of its own off main, do
# what a card that adds a test area does: add the area's file, with one case
# that passes, its line in CLAUDE.md's list of the real tools each area
# uses, saying it uses <tool>, and a command of the area's name to the list
# of those a worktree's copy may run, each at its sorted place. Then do what
# a card that adds a mod of the area's name does for its docs: add its docs
# file in herdr/guide/mods, and its row in What's here at its sorted place.
add_a_card() {
  cards_git checkout -q -b "$1" main
  printf '%s() { :; }\nCASES=%s\n' "in_$2" "in_$2" > "$CARDS/test/$2.sh"
  add_sorted "$CARDS/CLAUDE.md" "$TOOLS_LIST" "\`$2\`: \`$3\`"
  add_sorted "$CARDS/CLAUDE.md" "$COMMANDS_LIST" "\`$2\`"
  mkdir -p "$CARDS/herdr/guide/mods"
  printf '# The `%s` mod\n\nA mod a card adds.\n' "$2" > "$CARDS/herdr/guide/mods/$2.md"
  add_sorted "$CARDS/herdr/README.md" "$WHATS_HERE" "$(mod_row "$2")"
  cards_git add -A
  cards_git commit -q -m "add the $2 area and mod"
}

# Two cards that each add a test area, a command a worktree's copy may run
# and a mod's docs merge into each other with no conflict, when their items
# sort apart: one card's sort first in each list, and the other's last.
# Neither changes test/run.sh, and the merged one finds and runs both areas.
two_cards_adding_merge_clean() {
  local tree out problems M=$TMP/merged d
  CARDS=$TMP/cards
  git init -q -b main "$CARDS"
  mkdir -p "$CARDS/test" "$CARDS/herdr" "$M"
  cp "$ROOT/CLAUDE.md" "$CARDS/CLAUDE.md"
  cp "$ROOT/herdr/README.md" "$CARDS/herdr/README.md"
  cp "$ROOT/test/run.sh" "$ROOT/test/helpers.sh" "$CARDS/test/"
  cards_git add -A
  cards_git commit -q -m 'the docs and the runner'
  add_a_card first aaa git
  add_a_card last zzz jq
  [ "$(cards_git diff --name-only main first)" = "CLAUDE.md
herdr/README.md
herdr/guide/mods/aaa.md
test/aaa.sh" ] || fail "the first card changed other files: $(cards_git diff --name-only main first)"
  [ "$(cards_git diff --name-only main last)" = "CLAUDE.md
herdr/README.md
herdr/guide/mods/zzz.md
test/zzz.sh" ] || fail "the last card changed other files: $(cards_git diff --name-only main last)"
  tree=$(cards_git merge-tree --write-tree first last 2>&1) || { fail "the two cards conflict: $tree"; return; }
  cards_git archive "$tree" | tar -x -C "$M" || { fail "could not write out the merge"; return; }
  for d in '- `aaa`: `git`' '- `zzz`: `jq`' '  - `aaa`' '  - `zzz`'; do
    grep -qxF -- "$d" "$M/CLAUDE.md" || fail "the merged CLAUDE.md has no line '$d'"
  done
  for d in aaa zzz; do
    grep -qxF -- "$(mod_row "$d")" "$M/herdr/README.md" || fail "the merged What's here has no row for mods/$d/"
    [ -f "$M/herdr/guide/mods/$d.md" ] || fail "the merge has no herdr/guide/mods/$d.md"
  done
  problems=$(list_problems "$M/CLAUDE.md" CLAUDE.md "$TOOLS_LIST"; list_problems "$M/CLAUDE.md" CLAUDE.md "$COMMANDS_LIST"
    list_problems "$M/herdr/README.md" herdr/README.md "$WHATS_HERE")
  [ -z "$problems" ] || fail "the merged lists are not sorted, one item per line:
$problems"
  # The merged runner's cases copy these from beside it, as fake_suite's do.
  for d in cli skills prompts agents .claude herdr/spaces; do ln -s "$ROOT/$d" "$M/$d"; done
  out=$("$M/test/run.sh" 2>&1) || fail "the merged runner exited non-zero: $out"
  [ "$out" = "2 passed" ] || fail "the merged runner did not find and run both areas: $out"
}

# CLAUDE.md's Docs section gives the rule: one sentence per line, one
# sentence per table cell, an item at its sorted place in a list that other
# cards add to, What's here among them, and how to find the tests that read
# a doc, the ones that call docs_files among them. Beside the rule for a new
# mod's block in the showcase, it says that the mod gets a docs file of its
# own in herdr/guide/mods, and a row in What's here at its sorted place.
claude_md_gives_the_docs_rule() {
  local section want line
  section=$(awk '/^## / { on = ($0 == "## Docs") } on' "$ROOT/CLAUDE.md")
  [ -n "$section" ] || { fail "CLAUDE.md has no Docs section"; return; }
  for want in 'one sentence per line' 'one sentence per table cell' 'its sorted place' \
    "What's here in \`herdr/README.md\`" "search \`test/\` for the file's path" '`docs_files`'; do
    case $section in *"$want"*) ;; *) fail "CLAUDE.md's Docs section does not say '$want'" ;; esac
  done
  line=$(grep -A 1 -F 'showcase_places_every_mod' "$ROOT/CLAUDE.md" | sed -n 2p)
  for want in 'A new mod' '`herdr/guide/mods/<mod>.md`' "What's here" 'its sorted place'; do
    case $line in *"$want"*) ;; *) fail "CLAUDE.md does not say beside the showcase's rule that a new mod gets its docs file and its row, '$want': $line" ;; esac
  done
}

CASES="docs_have_one_sentence_per_line every_mod_and_layout_has_its_file
  docs_links_resolve lists_cards_add_to_are_sorted
  two_cards_adding_merge_clean claude_md_gives_the_docs_rule"
