# Tests for how the docs are written: one sentence per line, and the lists
# that cards add to sorted, one item per line, so that two cards that each
# change a doc merge into each other; a docs file of its own for each Herdr
# mod and layout, and for each part of Herdr's other docs, each linked from
# herdr/README.md's index, which is all that file holds but the paragraph
# that opens it; the same for each part of README.md, under guide/, linked
# from its index, which is all it holds but its banner and the paragraph
# that opens it; and links and pointers that lead to what they name. Sourced
# by test/run.sh.

# The docs written one sentence per line, from the repo's root, a line each,
# beside every file under guide/ and herdr/guide/ that docs_files lists. A
# card that writes another doc so, such as GLOSSARY.md, adds it here.
ONE_SENTENCE_PER_LINE='
CLAUDE.md
README.md
REVIEW.md
herdr/README.md
test/TIMES.md
'

# Text that the line before each list cards add to holds, which finds it.
WHATS_HERE="## What's here"
SETTING_UP_GROUP='## Setting up'
TASKS_GROUP='## Tasks'
BRAINSTORM_GROUP='## The Brainstorm chat'
SETTINGS_GROUP='## Agent settings'
HOST_GROUP='## Recording the host'
STATUS_GROUP='## Status'
SETTING_UP_A_MACHINE_GROUP='## Setting up a machine'
SPACES_GROUP='## Spaces'
RELEASING_GROUP='## Releasing'
SENSITIVE_PATHS='## Sensitive paths'
IGNORED_PATHS='## Ignore'
# COMMANDS_LIST, which finds CLAUDE.md's list of the commands a worktree's
# copy may run, is in test/helpers/docs.sh, since test/guard.sh reads it too.

# sorted_lists: the lists that cards add to, a line each: the doc it is in,
# from the repo's root, a tab, text that the line before the list holds, a
# tab, then what its items sort by: code, the first code span on an item's
# line, or title, the text of its first link, in lower case and without
# backticks, as the groups of each README's index sort the guide files by
# their titles. Each has one item per line, sorted: a table's items are its
# rows, under its head. A card that makes another such list adds it here.
sorted_lists() {
  printf '%s\t%s\t%s\n' \
    CLAUDE.md "$COMMANDS_LIST" code \
    README.md "$STATUS_GROUP" title \
    README.md "$SETTING_UP_A_MACHINE_GROUP" title \
    README.md "$SPACES_GROUP" title \
    README.md "$TASKS_GROUP" title \
    README.md "$HOST_GROUP" title \
    README.md "$RELEASING_GROUP" title \
    REVIEW.md "$IGNORED_PATHS" code \
    REVIEW.md "$SENSITIVE_PATHS" code \
    herdr/README.md "$WHATS_HERE" code \
    herdr/README.md "$SETTING_UP_GROUP" title \
    herdr/README.md "$TASKS_GROUP" title \
    herdr/README.md "$BRAINSTORM_GROUP" title \
    herdr/README.md "$SETTINGS_GROUP" title \
    herdr/README.md "$HOST_GROUP" title
}

# The awk function sortkey(s): what the item s sorts by, as the awk
# variable by says, code or title, as sorted_lists names them. Empty when
# the item has no code span, or no link.
SORTKEY='
    function sortkey(s,   a, b) {
      if (by == "title") {
        a = index(s, "[")
        if (!a) return ""
        s = substr(s, a + 1)
        b = index(s, "](")
        if (!b) return ""
        s = substr(s, 1, b - 1)
        gsub(/`/, "", s)
        return tolower(s)
      }
      if (!match(s, /`[^`]*`/)) return ""
      return substr(s, RSTART + 1, RLENGTH - 2)
    }'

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

# list_problems <file> <name> <text> [<by>]: a line for each thing wrong
# with the list just after the first line of the file that holds <text>: a
# line in it that is not an item of its own, an item with nothing to sort it
# by, and an item that sorts before the one above it, byte by byte, by what
# <by> says, code or title, as sorted_lists names them, code when not given.
# Each says the file by <name> and the line's number. Blank lines may come
# before the list, which ends at the next blank line. A list that is a table
# has its rows for items, under its head and the line below that. With no
# such line or no list after it, it says so.
list_problems() {
  LC_ALL=C awk -v doc="$2" -v text="$3" -v by="${4:-code}" "$SORTKEY"'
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
      key = sortkey($0)
      if (key == "") { report(NR, "no " (by == "title" ? "link" : "code span") " to sort the item by", $0); next }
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

# add_sorted <file> <text> <item> [<by>]: add the item to the list just
# after the first line of the file that holds <text>, at its sorted place,
# as a card does: before the first item that sorts after it, by what <by>
# says, as for list_problems, or after the last. In a table, the item is a
# whole row, and goes under the table's head.
add_sorted() {
  LC_ALL=C awk -v text="$2" -v item="$3" -v by="${4:-code}" "$SORTKEY"'
    BEGIN { key = sortkey(item) }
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
      if (sortkey($0) > key) { print indent mark item; state = 3 }
      print
    }
    END { if (state == 2) print indent mark item }
  ' "$1" > "$1.new" && mv "$1.new" "$1"
}

# The docs in ONE_SENTENCE_PER_LINE, and the files under guide/ and
# herdr/guide/, have one sentence on each line, and no sentence goes on from
# one line to the next.
case_docs_have_one_sentence_per_line() {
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
# one other row, links across to the docs on spaces, guide/spaces.md.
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
    printf '%s\n' '[`spaces/template/`](../guide/spaces.md)'
  } | LC_ALL=C sort
}

# Each mod and each layout has a docs file of its own, herdr/guide/mods/
# <mod>.md or herdr/guide/layouts/<layout>.md, and each file there is a mod's
# or a layout's. What's here in herdr/README.md is their index: a row for
# each path, sorted by path, each a link to the file over the path, then one
# sentence.
case_every_mod_and_layout_has_its_file() {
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

# The awk program that prints the text of each heading of the Markdown files
# it reads, outside code blocks, without its #s, a line each; and
# headings_of <file>..., which runs it.
HEADINGS='
    FNR == 1 { code = 0 }
    /^[ \t]*(```|~~~)/ { code = !code; next }
    !code && /^#+[ \t]/ { sub(/^#+[ \t]+/, ""); sub(/[ \t]+$/, ""); print }'
headings_of() { awk "$HEADINGS" "$@"; }

# Each README's index links each file under the guide folder beside it once:
# README.md's each file under guide/, and herdr/README.md's each file under
# herdr/guide. A file is linked from one of the README's groups, the lists
# sorted_lists names in it: by the first link of a row of What's here, or of
# a line of another group, such as the Tasks group. A line of those groups
# is a link to its file over the file's title, the text of its # heading,
# and nothing else. A group's line may link across to a file under the other
# README's guide folder, as herdr/README.md's Tasks group links the files of
# guide/tasks that merged_docs names, and README.md's links the mods' files
# in herdr/guide/mods: it is checked for its title, and is no link to a file
# of the README's own. No heading of a README but those of its
# groups is a heading of a file under its guide folder, so none of the
# sections those files hold is left in the README.
case_readme_index_links_every_guide_file() {
  local readme guide h doc text by group line path title want got twice groups left
  for readme in README.md herdr/README.md; do
    guide=${readme%README.md}guide
    h=$ROOT/${readme%README.md}
    h=${h%/}
    groups=
    : > "$TMP/linked"
    while IFS=$'\t' read -r doc text by; do
      [ "$doc" = "$readme" ] || continue
      group=${text#\#* }
      case $text in '#'*) groups="$groups$group"$'\n' ;; esac
      list_items "$h/README.md" "$text" > "$TMP/items"
      [ -s "$TMP/items" ] || { fail "$readme has no list after the line that holds '$text'"; continue; }
      while IFS= read -r line; do
        path=${line#*']('}
        [ "$path" != "$line" ] || { fail "a line of $readme's index links to nothing: $line"; continue; }
        path=${path%%')'*}
        case $path in guide/*) printf '%s\n' "${path%%#*}" >> "$TMP/linked" ;; esac
        [ "$by" = title ] || continue
        title=${line#'- ['}
        title=${title%%']('*}
        [ "$line" = "- [$title]($path)" ] || { fail "a line of $readme's $group group is not a link over a title, and nothing else: $line"; continue; }
        [ -f "$h/$path" ] || { fail "a line of $readme's $group group links to no file: $line"; continue; }
        [ "$(sed -n 1p "$h/$path")" = "# $title" ] ||
          fail "a line of $readme's $group group does not link over its file's title, which is '$(sed -n 1p "$h/$path")': $line"
      done < "$TMP/items"
    done <<EOF
$(sorted_lists)
EOF
    want=$(cd "$h" && find guide -type f -name '*.md' | LC_ALL=C sort)
    got=$(LC_ALL=C sort -u "$TMP/linked")
    [ "$got" = "$want" ] || fail "$readme's index does not link each file under $guide, and no other (< is a file not linked, > a link to no file):
$(diff <(printf '%s\n' "$want") <(printf '%s\n' "$got"))"
    twice=$(LC_ALL=C sort "$TMP/linked" | uniq -d)
    [ -z "$twice" ] || fail "$readme's index links these files more than once: $twice"
    find "$h/guide" -type f -name '*.md' -exec awk "$HEADINGS" {} + | LC_ALL=C sort -u > "$TMP/guide-heads"
    headings_of "$h/README.md" | grep -vxF -- "$(printf '%s' "$groups")" | LC_ALL=C sort -u > "$TMP/readme-heads"
    left=$(LC_ALL=C comm -12 "$TMP/readme-heads" "$TMP/guide-heads")
    [ -z "$left" ] || fail "$readme still has these headings of sections that files under $guide hold:
$left"
  done
}

# merged_docs: the topics whose two files, one under guide/ and one under
# herdr/guide, a card has made one, a line each, sorted: the one file, from
# the repo's root, under either tree, a tab, the file it replaced, a tab,
# then the group of README.md's index and the group of herdr/README.md's
# that link to it, each a tab apart, or - for a README that links it from
# What's here, as herdr/README.md links a mod's file and the docs on
# spaces. A card that makes another pair one adds it here, at its sorted
# place.
merged_docs() {
  printf '%s\t%s\t%s\t%s\n' \
    guide/recording-the-host.md herdr/guide/recording-the-host/overview.md 'Recording the host' 'Recording the host' \
    guide/recording-the-host/agent-shares.md herdr/guide/recording-the-host/agent-shares.md 'Recording the host' 'Recording the host' \
    guide/recording-the-host/agents-apart-from-the-rest.md herdr/guide/recording-the-host/agents-apart-from-the-rest.md 'Recording the host' 'Recording the host' \
    guide/recording-the-host/card-report.md herdr/guide/recording-the-host/card-report.md 'Recording the host' 'Recording the host' \
    guide/recording-the-host/host-report.md herdr/guide/recording-the-host/host-report.md 'Recording the host' 'Recording the host' \
    guide/recording-the-host/in-a-worktree.md herdr/guide/recording-the-host/in-a-worktree.md 'Recording the host' 'Recording the host' \
    guide/recording-the-host/model-waits.md herdr/guide/recording-the-host/model-waits.md 'Recording the host' 'Recording the host' \
    guide/recording-the-host/nothing-starts-with-the-machine.md herdr/guide/recording-the-host/nothing-starts-with-the-machine.md 'Recording the host' 'Recording the host' \
    guide/recording-the-host/on-and-off.md herdr/guide/recording-the-host/on-and-off.md 'Recording the host' 'Recording the host' \
    guide/recording-the-host/only-while-an-agent-is-open.md herdr/guide/recording-the-host/only-while-an-agent-is-open.md 'Recording the host' 'Recording the host' \
    guide/recording-the-host/readings.md herdr/guide/recording-the-host/readings.md 'Recording the host' 'Recording the host' \
    guide/recording-the-host/safe-on-a-work-computer.md herdr/guide/recording-the-host/safe-on-a-work-computer.md 'Recording the host' 'Recording the host' \
    guide/recording-the-host/test-run-shares.md herdr/guide/recording-the-host/test-run-shares.md 'Recording the host' 'Recording the host' \
    guide/recording-the-host/test-runs.md herdr/guide/recording-the-host/test-runs.md 'Recording the host' 'Recording the host' \
    guide/recording-the-host/the-recorder.md herdr/guide/recording-the-host/the-recorder.md 'Recording the host' 'Recording the host' \
    guide/recording-the-host/time-splits.md herdr/guide/recording-the-host/time-splits.md 'Recording the host' 'Recording the host' \
    guide/recording-the-host/what-a-reading-never-holds.md herdr/guide/recording-the-host/what-a-reading-never-holds.md 'Recording the host' 'Recording the host' \
    guide/recording-the-host/working-or-waiting.md herdr/guide/recording-the-host/working-or-waiting.md 'Recording the host' 'Recording the host' \
    guide/setting-up/archiving.md herdr/guide/archiving-merged-cards.md 'Setting up a machine' 'Agent settings' \
    guide/setting-up/billing.md herdr/guide/billing.md 'Setting up a machine' 'Agent settings' \
    guide/setting-up/breakdown-approval.md herdr/guide/the-breakdown-approval.md 'Setting up a machine' 'Agent settings' \
    guide/setting-up/chain.md herdr/guide/starting-blocked-cards.md 'Setting up a machine' 'Agent settings' \
    guide/setting-up/install.md herdr/guide/keeping-a-machine-up-to-date.md 'Setting up a machine' 'Setting up' \
    guide/setting-up/install.md herdr/guide/set-up-a-clean-machine.md 'Setting up a machine' 'Setting up' \
    guide/setting-up/profiles.md herdr/guide/agent-settings.md 'Setting up a machine' 'Agent settings' \
    guide/setting-up/test-runs.md herdr/guide/test-runs-one-at-a-time.md 'Setting up a machine' 'Agent settings' \
    guide/spaces.md herdr/guide/spaces.md Spaces - \
    guide/tasks/approving.md herdr/guide/writing-the-card-up/the-approval.md Tasks Tasks \
    guide/tasks/merge-watch.md herdr/guide/hand-offs/merge-watch.md Tasks Tasks \
    guide/tasks/overview.md herdr/guide/tasks.md Tasks Tasks \
    guide/tasks/permission-prompts.md herdr/guide/hand-offs/permission-prompts.md Tasks Tasks \
    guide/tasks/research-cards.md herdr/guide/research-cards.md Tasks Tasks \
    guide/tasks/targets-and-branches.md herdr/guide/starting-the-work/setup.md Tasks Tasks \
    guide/tasks/targets-and-branches.md herdr/guide/starting-the-work/targets-and-worktrees.md Tasks Tasks \
    guide/tasks/targets-and-branches.md herdr/guide/starting-the-work/the-branch-name.md Tasks Tasks \
    guide/tasks/task-answer.md herdr/guide/hand-offs/task-answer.md Tasks Tasks \
    guide/tasks/task-asks.md herdr/guide/hand-offs/task-asks.md Tasks Tasks \
    guide/tasks/task-brief.md herdr/guide/hand-offs/task-brief.md Tasks Tasks \
    guide/tasks/task-close.md herdr/guide/putting-the-write-up-away.md Tasks Tasks \
    guide/tasks/task-events.md herdr/guide/hand-offs/task-events.md Tasks Tasks \
    guide/tasks/task-finish.md herdr/guide/finishing-a-task.md Tasks Tasks \
    guide/tasks/task-log.md herdr/guide/hand-offs/task-log.md Tasks Tasks \
    guide/tasks/task-new.md herdr/guide/writing-the-card-up/overview.md Tasks Tasks \
    guide/tasks/task-new.md herdr/guide/writing-the-card-up/the-checks.md Tasks Tasks \
    guide/tasks/task-new.md herdr/guide/writing-the-card-up/the-tab-and-its-terminal.md Tasks Tasks \
    guide/tasks/task-new.md herdr/guide/writing-the-card-up/the-write-up-agent.md Tasks Tasks \
    guide/tasks/task-start.md herdr/guide/starting-the-work/holding-a-blocked-card.md Tasks Tasks \
    guide/tasks/task-start.md herdr/guide/starting-the-work/moving-the-card.md Tasks Tasks \
    guide/tasks/task-start.md herdr/guide/starting-the-work/overview.md Tasks Tasks \
    guide/tasks/task-start.md herdr/guide/starting-the-work/the-tab-and-agent.md Tasks Tasks \
    guide/tasks/the-brainstorm-chat.md herdr/guide/the-brainstorm-chat.md Tasks 'The Brainstorm chat' \
    guide/tasks/the-chain.md herdr/guide/the-chain.md Tasks Tasks \
    guide/tasks/the-skills-and-linear.md herdr/guide/writing-the-card-up/the-skills-and-linear.md Tasks Tasks \
    herdr/guide/mods/card-list.md guide/tasks/card-list.md Tasks - \
    herdr/guide/mods/needs-you.md guide/tasks/opened-agent.md Tasks - \
    herdr/guide/mods/step-counts.md guide/tasks/step-counts.md Tasks -
}

# group_lines <file> <group>: the lines of the group the README <file> has
# under the heading "## <group>", that heading alone, up to the next heading.
group_lines() {
  awk -v head="## $2" '/^#/ { on = ($0 == head); next } on && /^- /' "$1"
}

# readme_link <readme> <file>: the link to <file>, a path from the repo's
# root, as the README <readme> writes it: as it is from README.md, and from
# herdr/README.md with herdr/ taken off a file under herdr/guide, or ../
# before any other.
readme_link() {
  case $1:$2 in
    herdr/README.md:herdr/*) printf '%s' "${2#herdr/}" ;;
    herdr/README.md:*) printf '../%s' "$2" ;;
    *) printf '%s' "$2" ;;
  esac
}

# Each topic merged_docs names has one file, under guide/ or herdr/guide,
# and the file it replaced is gone. Both READMEs' indexes link to the one
# file, as readme_link writes the link from each: over its title, from the
# group merged_docs names in each, or, where it names -, from a row of
# What's here, as herdr/README.md links a mod's file, which
# case_every_mod_and_layout_has_its_file checks the rest of.
case_merged_docs_are_one_file_linked_from_both_readmes() {
  local one gone group herdr_group title list readme by link lines
  list=$(merged_docs)
  [ "$list" = "$(printf '%s\n' "$list" | LC_ALL=C sort)" ] || fail "merged_docs is not sorted"
  while IFS=$'\t' read -r one gone group herdr_group; do
    [ -f "$ROOT/$one" ] || { fail "$one, the one file of its topic, is not there"; continue; }
    [ ! -e "$ROOT/$gone" ] || fail "$gone is still there, though $one took its place"
    case $one in guide/* | herdr/guide/*) ;; *) fail "$one, the one file of its topic, is under neither guide/ nor herdr/guide/" ;; esac
    title=$(sed -n '1s/^# //p' "$ROOT/$one")
    [ -n "$title" ] || { fail "$one does not open with its title"; continue; }
    for readme in README.md herdr/README.md; do
      by=$group
      [ "$readme" = README.md ] || by=$herdr_group
      link=$(readme_link "$readme" "$one")
      if [ "$by" = - ]; then
        lines=$(awk -v head="$WHATS_HERE" '/^## / { on = ($0 == head) } on && /^\|/' "$ROOT/$readme")
        grep -qF -- "]($link)" <<< "$lines" || fail "$readme's What's here has no row that links $link"
      else
        lines=$(group_lines "$ROOT/$readme" "$by")
        grep -qxF -- "- [$title]($link)" <<< "$lines" || fail "$readme's $by group has no line '- [$title]($link)'"
      fi
    done
  done <<EOF
$list
EOF
}

# Each README holds its # title, the paragraph that opens it, and its index,
# and nothing else: after the paragraph, each line that is not blank is the
# heading of one of the groups sorted_lists names in it, or a row or a link
# of that group's list. Above its title, README.md has its banner, the HTML
# that case_readme_opens_with_the_banner in test/install.sh checks, and
# herdr/README.md has nothing. So each part of the docs is in a file of its
# own, under guide/ or herdr/guide, which its README's index links.
case_readme_is_an_opening_and_an_index() {
  local readme banner problems
  for readme in README.md herdr/README.md; do
    banner=
    [ "$readme" != README.md ] || banner=1
    sorted_lists | awk -F'\t' -v doc="$readme" '$1 == doc { print $2 }' > "$TMP/groups"
    [ -s "$TMP/groups" ] || { fail "sorted_lists names no group of $readme"; continue; }
    problems=$(awk -v banner="$banner" '
      FNR == NR { group[$0] = 1; next }
      # The banner: the lines of HTML above the title, and the blank ones.
      !title && banner && (/^[ \t]*</ || /^[ \t]*$/) { next }
      !title { title = 1; if ($0 !~ /^# [^ \t]/) print FNR ": not a # title: " $0; next }
      # The paragraph: from the first line that is not blank to the next blank one.
      !part && /^[ \t]*$/ { next }
      !part { part = 1 }
      part == 1 && /^[ \t]*$/ { part = 2; next }
      part == 1 { if ($0 ~ /^[ \t]*([#|]|[-*+][ \t])/) print FNR ": not a line of the paragraph that opens it: " $0; next }
      /^[ \t]*$/ { next }
      /^#/ {
        ingroup = ($0 in group)
        if (!ingroup) print FNR ": a heading that is not one of the index'"'"'s groups: " $0
        next
      }
      ingroup && /^(\||- \[)/ { next }
      { print FNR ": not a line of one of the index'"'"'s groups: " $0 }
      END { if (!title) print "no # title"; else if (!part) print "no paragraph opens it" }
    ' "$TMP/groups" "$ROOT/$readme")
    [ -z "$problems" ] || fail "$readme holds more than its title, the paragraph that opens it and its index:
$problems"
  done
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
case_docs_links_resolve() {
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

# Where outside the docs a plain-text pointer to them may be: what the CLI
# prints, the skills, the prompts, the profiles, the scripts and the
# justfile, from the repo's root.
POINTER_PLACES='cli skills prompts agents .claude scripts justfile'

# Each plain-text pointer to the docs in POINTER_PLACES leads to what it
# names: "<heading>" in README.md or herdr/README.md, its quotes escaped or
# not, names a heading that README has, and a path to a Markdown file under
# guide/ or herdr/guide/ names a file that is there. One named in cli/ is in
# the package npm installs, under an entry of package.json's files, since
# what the CLI prints goes to every machine. The message task finish prints
# when it removes nothing is one of them.
case_pointers_into_a_readme_name_its_headings() {
  local pointer file line match heading readme path entry shipped
  (cd "$ROOT" && grep -rnoE '\\?"[^"\\]+\\?" in (herdr/)?README\.md' $POINTER_PLACES) > "$TMP/to-readmes"
  while IFS= read -r pointer; do
    file=${pointer%%:*}
    line=${pointer#*:}
    match=${line#*:}
    line=${line%%:*}
    heading=${match#*'"'}
    heading=${heading%%'"'*}
    heading=${heading%'\'}
    readme=${match##* in }
    grep -qxF -- "$heading" <<<"$(headings_of "$ROOT/$readme")" ||
      fail "$file:$line points to \"$heading\" in $readme, which has no such heading"
  done < "$TMP/to-readmes"
  (cd "$ROOT" && grep -rnoE '(herdr/)?guide/[A-Za-z0-9._/-]+\.md' $POINTER_PLACES) > "$TMP/to-guides"
  while IFS= read -r pointer; do
    file=${pointer%%:*}
    line=${pointer#*:}
    path=${line#*:}
    line=${line%%:*}
    [ -f "$ROOT/$path" ] || { fail "$file:$line points to $path, which is not there"; continue; }
    case $file in cli/*) ;; *) continue ;; esac
    shipped=
    for entry in $(jq -r '.files[]' "$ROOT/package.json"); do
      case $entry in
        */) case $path in "$entry"*) shipped=1 ;; esac ;;
        *) [ "$path" != "$entry" ] || shipped=1 ;;
      esac
    done
    [ -n "$shipped" ] || fail "$file:$line points to $path, which the package npm installs leaves out"
  done < "$TMP/to-guides"
  grep -qF 'guide/tasks/task-finish.md' "$ROOT/cli/lib/finish.sh" ||
    fail "the message task finish prints when it removes nothing does not point to guide/tasks/task-finish.md"
}

# Each list that cards add to is one item per line, sorted.
case_lists_cards_add_to_are_sorted() {
  local doc text by problems
  while IFS=$'\t' read -r doc text by; do
    problems=$(list_problems "$ROOT/$doc" "$doc" "$text" "$by")
    [ -z "$problems" ] || fail "a list that cards add to is not one item per line, sorted:
$problems"
  done <<EOF
$(sorted_lists)
EOF
}

# Git in the throwaway repo of case_two_cards_adding_merge_clean, $CARDS.
cards_git() { git -C "$CARDS" -c user.name=t -c user.email=t@t "$@"; }

# The row What's here gives the mod $1: a link to its docs file over its
# path, then one sentence.
mod_row() { printf '| [`mods/%s/`](guide/mods/%s.md) | A mod a card adds. |' "$1" "$1"; }

# The link the index's Tasks group gives the feature $1, as its line after
# the list's "- ": a link to its docs file over its title.
feature_link() { printf '[The `%s` feature](guide/%s.md)' "$1" "$1"; }

# The same in README.md's Tasks group, for the feature $1's docs file in
# guide/tasks, whose title names the group as the others there do.
readme_feature_link() { printf '[Tasks: the `%s` feature](guide/tasks/%s.md)' "$1" "$1"; }

# add_a_card <branch> <area>: on a branch of its own off main, do what a
# card that adds a test area does: add the area's file, with one case that
# passes, which needs no line in any doc. Then do what a card that adds a
# command of the area's name does: add it to CLAUDE.md's list of those a
# worktree's copy may run, at its sorted place.
# Then do what a card that adds a mod of the area's name does for its docs:
# add its docs file in herdr/guide/mods, and its row in What's here at its
# sorted place. Then do what a card that adds a feature of that name to the
# task docs does: add its docs file in herdr/guide, and its line in the
# index's Tasks group at its sorted place, by its title, and the same in
# guide/tasks and README.md's Tasks group.
add_a_card() {
  cards_git checkout -q -b "$1" main
  printf 'case_in_%s() { :; }\n' "$2" > "$CARDS/test/$2.sh"
  add_sorted "$CARDS/CLAUDE.md" "$COMMANDS_LIST" "\`$2\`"
  mkdir -p "$CARDS/herdr/guide/mods" "$CARDS/guide/tasks"
  printf '# The `%s` mod\n\nA mod a card adds.\n' "$2" > "$CARDS/herdr/guide/mods/$2.md"
  add_sorted "$CARDS/herdr/README.md" "$WHATS_HERE" "$(mod_row "$2")"
  printf '# The `%s` feature\n\nA feature a card adds.\n' "$2" > "$CARDS/herdr/guide/$2.md"
  add_sorted "$CARDS/herdr/README.md" "$TASKS_GROUP" "$(feature_link "$2")" title
  printf '# Tasks: the `%s` feature\n\nA feature a card adds.\n' "$2" > "$CARDS/guide/tasks/$2.md"
  add_sorted "$CARDS/README.md" "$TASKS_GROUP" "$(readme_feature_link "$2")" title
  cards_git add -A
  cards_git commit -q -m "add the $2 area, mod and feature"
}

# Two cards that each add a test area, a command a worktree's copy may run,
# a mod's docs and a feature's docs merge into each other with no conflict,
# when their items sort apart: one card's sort first in each list, and the
# other's last, but in the Tasks groups. In herdr/README.md's, one card's
# line sorts just before The Dashboard's and the other's just after it, and in
# README.md's, one card's just after `task start`'s and the other's just
# after the rules hook's, before the lines that link across to the mods'
# files. Neither changes test/run.sh, and the merged one finds and runs both
# areas.
case_two_cards_adding_merge_clean() {
  local tree out problems M=$TMP/merged d
  CARDS=$TMP/cards
  git init -q -b main "$CARDS"
  mkdir -p "$CARDS/test" "$CARDS/herdr/guide" "$CARDS/guide/tasks" "$M"
  cp "$ROOT/CLAUDE.md" "$CARDS/CLAUDE.md"
  cp "$ROOT/README.md" "$CARDS/README.md"
  cp "$ROOT/herdr/README.md" "$CARDS/herdr/README.md"
  cp -R "$ROOT/test/run.sh" "$ROOT/test/helpers" "$CARDS/test/"
  cards_git add -A
  cards_git commit -q -m 'the docs and the runner'
  add_a_card first aaa
  add_a_card last zzz
  [ "$(cards_git diff --name-only main first)" = "CLAUDE.md
README.md
guide/tasks/aaa.md
herdr/README.md
herdr/guide/aaa.md
herdr/guide/mods/aaa.md
test/aaa.sh" ] || fail "the first card changed other files: $(cards_git diff --name-only main first)"
  [ "$(cards_git diff --name-only main last)" = "CLAUDE.md
README.md
guide/tasks/zzz.md
herdr/README.md
herdr/guide/mods/zzz.md
herdr/guide/zzz.md
test/zzz.sh" ] || fail "the last card changed other files: $(cards_git diff --name-only main last)"
  tree=$(cards_git merge-tree --write-tree first last 2>&1) || { fail "the two cards conflict: $tree"; return; }
  cards_git archive "$tree" | tar -x -C "$M" || { fail "could not write out the merge"; return; }
  for d in '  - `aaa`' '  - `zzz`'; do
    grep -qxF -- "$d" "$M/CLAUDE.md" || fail "the merged CLAUDE.md has no line '$d'"
  done
  for d in aaa zzz; do
    grep -qxF -- "$(mod_row "$d")" "$M/herdr/README.md" || fail "the merged What's here has no row for mods/$d/"
    [ -f "$M/herdr/guide/mods/$d.md" ] || fail "the merge has no herdr/guide/mods/$d.md"
    grep -qxF -- "- $(feature_link "$d")" "$M/herdr/README.md" || fail "the merged Tasks group has no line for the $d feature"
    [ -f "$M/herdr/guide/$d.md" ] || fail "the merge has no herdr/guide/$d.md"
    grep -qxF -- "- $(readme_feature_link "$d")" "$M/README.md" || fail "the merged README.md's Tasks group has no line for the $d feature"
    [ -f "$M/guide/tasks/$d.md" ] || fail "the merge has no guide/tasks/$d.md"
  done
  problems=$(list_problems "$M/CLAUDE.md" CLAUDE.md "$COMMANDS_LIST"
    list_problems "$M/herdr/README.md" herdr/README.md "$WHATS_HERE"
    list_problems "$M/herdr/README.md" herdr/README.md "$TASKS_GROUP" title
    list_problems "$M/README.md" README.md "$TASKS_GROUP" title)
  [ -z "$problems" ] || fail "the merged lists are not sorted, one item per line:
$problems"
  # The merged runner's cases copy these from beside it, as fake_suite's do,
  # and it makes its folders in a TMPDIR of the case's own, as theirs do, so
  # that its folder goes with the case's whatever happens to the case.
  for d in cli skills prompts agents .claude herdr/spaces; do ln -s "$ROOT/$d" "$M/$d"; done
  mkdir -p "$TMP/tmpdir"
  out=$(TMPDIR=$TMP/tmpdir "$M/test/run.sh" 2>&1) || fail "the merged runner exited non-zero: $out"
  [ "$out" = "2 passed" ] || fail "the merged runner did not find and run both areas: $out"
}

# CLAUDE.md's Docs section gives the rule: one sentence per line, one
# sentence per table cell, an item at its sorted place in a list that other
# cards add to, What's here and the Tasks group among them, and how to find
# the tests that read a doc, the ones that call docs_files among them. It
# says that a new feature's docs go in a file of their own, with a line in a
# group of its README's index at its sorted place, and which tree a topic
# belongs in: guide/ for the ocnus CLI, and herdr/guide only for what the
# Herdr setup provides, its mods, its layouts and how the app shows ocnus.
# A topic has one file, which the other README's index links across to. It
# says which group is for what in README.md's index and in herdr/README.md's,
# a group's lines sorting by title, which
# case_readme_index_links_every_guide_file checks. Beside the rule for a new
# mod's block in the showcase, it says that the mod gets a docs file of its
# own in herdr/guide/mods, and a row in What's here at its sorted place.
case_claude_md_gives_the_docs_rule() {
  local section want line
  section=$(awk '/^## / { on = ($0 == "## Docs") } on' "$ROOT/CLAUDE.md")
  [ -n "$section" ] || { fail "CLAUDE.md has no Docs section"; return; }
  for want in 'one sentence per line' 'one sentence per table cell' 'its sorted place' \
    "What's here in \`herdr/README.md\`" 'Tasks group' "search \`test/\` for the file's path" '`docs_files`' \
    "A new feature's docs go in a file of their own" '`guide/`' '`herdr/guide/`' "its README's index" \
    'A topic about the ocnus CLI, such as its commands, its settings and its steps, goes in `guide/`' \
    '`herdr/guide/` holds only what the Herdr setup provides' 'its mods, its layouts and how the app shows ocnus' \
    'A topic has one file, never a copy in each tree' 'links across to the file, over its title' \
    "\`README.md\`'s index" "\`herdr/README.md\`'s index" 'sort by title' \
    '`case_readme_index_links_every_guide_file`'; do
    case $section in *"$want"*) ;; *) fail "CLAUDE.md's Docs section does not say '$want'" ;; esac
  done
  line=$(grep -A 1 -F 'case_showcase_places_every_mod' "$ROOT/CLAUDE.md" | sed -n 2p)
  for want in 'A new mod' '`herdr/guide/mods/<mod>.md`' "What's here" 'its sorted place'; do
    case $line in *"$want"*) ;; *) fail "CLAUDE.md does not say beside the showcase's rule that a new mod gets its docs file and its row, '$want': $line" ;; esac
  done
}

# CLAUDE.md names the real tools the tests use in one sentence, which says
# that they have to be in /usr/bin or /bin, so that a card that adds a test
# area changes no line of it: no other line speaks of real tools, and no
# line is an area's item in a list of the tools each area uses.
case_claude_md_names_the_tools_the_tests_use() {
  local line tool items
  [ "$(grep -c 'real tools' "$ROOT/CLAUDE.md")" = 1 ] ||
    { fail "CLAUDE.md does not speak of real tools on one line alone: $(grep -n 'real tools' "$ROOT/CLAUDE.md")"; return; }
  line=$(grep 'real tools' "$ROOT/CLAUDE.md")
  for tool in git jq perl ps script shasum sqlite3 stty /usr/bin /bin; do
    case $line in *"\`$tool\`"*) ;; *) fail "CLAUDE.md's sentence on the real tools does not name \`$tool\`: $line" ;; esac
  done
  items=$(grep -nE '^[ ]*- `[^`]+`: `' "$ROOT/CLAUDE.md")
  [ -z "$items" ] || fail "CLAUDE.md still lists the tools each test area uses:
$items"
}

# CLAUDE.md says which test areas a change to ocnus needs, for the build
# step, the review step and the pr step to run, leaving the whole suite to
# the pull request's checks: they run scripts/test-areas <commit> and what it
# prints, not prose rules to map each file by hand, and it says in brief what
# the command does and which files need every area. Each path it names is in
# the repo, so that a rule does not outlive the file it names.
case_claude_md_says_which_areas_a_change_needs() {
  local section want whole span
  section=$(awk '/^## / { on = ($0 == "## Which test areas a change needs") } on' "$ROOT/CLAUDE.md")
  [ -n "$section" ] || { fail "CLAUDE.md has no part 'Which test areas a change needs'"; return; }
  for want in "The build step, the review step and the pr step run only the test areas a change needs, and leave the whole suite to the pull request's checks" \
      '(see [Tasks: test areas](guide/tasks/test-areas.md))' \
      'They find those areas with `scripts/test-areas <commit>`' \
      'and run what it prints: its areas all in one command' \
      'the whole suite where it prints `all`, and nothing where it prints nothing' \
      'through the call graph that `cli/lib-index --calls` prints' \
      'A changed `test/<area>.sh` maps to that area.' \
      'such as a skill, a prompt, an agent profile, a doc, a mod or a layout' \
      'the areas that reach `docs_files`' \
      "for any file whose areas can't be told"; do
    case $section in *"$want"*) ;; *) fail "CLAUDE.md's part on test areas does not say: $want" ;; esac
  done
  # The prose rules the steps once mapped each file by are gone.
  for want in '`git grep -lw`' 'the area named for each command' 'These need the whole suite:'; do
    case $section in *"$want"*) fail "CLAUDE.md's part on test areas still has the prose rule: $want" ;; esac
  done
  whole=$(printf '%s\n' "$section" | grep '^It prints `all`')
  for want in test/run.sh package.json justfile cli/lib-index; do
    case $whole in *"\`$want\`"*) ;; *) fail "CLAUDE.md's part on test areas does not give $want every area: $whole" ;; esac
    [ -e "$ROOT/$want" ] || fail "CLAUDE.md's part on test areas names $want, which is not in the repo"
  done
  # Each code span that names a path, a word with a slash, is in the repo; a
  # span with a <placeholder> or a space is a pattern or a command, not a
  # path.
  while IFS= read -r span; do
    case $span in *'<'* | *' '*) continue ;; */*) ;; *) continue ;; esac
    [ -e "$ROOT/$span" ] || fail "CLAUDE.md's part on test areas names $span, which is not in the repo"
  done < <(printf '%s\n' "$section" | grep -o '`[^`]*`' | tr -d '`' | sort -u)
}

# Each feature's doc names what it has to, a row for each doc and a thing
# it names, so that a new feature's doc is a row here, not a case of its own.
# guide/tasks/every-space-at-once.md names each of the three `--all` forms,
# of task ls, task log and task asks. herdr/guide/the-dashboard.md says how
# to show the Dashboard, with the Dashboard button on every layout or `ocnus
# dashboard`, and what each panel shows on it, the Cards panel, the Steps
# panel and the Step counts section, and on vibe and showcase the card list
# and Needs you, with a card started there by `task new --no-focus`.
# guide/tasks/the-web-page-on-the-home-screen.md says how to add the web
# page to a phone's home screen as an app, with Add to Home Screen on an
# iPhone, what the app shows when the Mac is out of reach, and that it keeps
# nothing under /api/ (LAB-685).
case_each_features_doc_names_what_it_has_to() {
  local doc want text
  while IFS='|' read -r doc want; do
    text=$(cat "$ROOT/$doc" 2>/dev/null) || { fail "there is no $doc"; continue; }
    case $text in *"$want"*) ;; *) fail "$doc does not name: $want" ;; esac
  done <<'ROWS'
guide/tasks/every-space-at-once.md|ocnus task ls --all
guide/tasks/every-space-at-once.md|ocnus task log --all
guide/tasks/every-space-at-once.md|ocnus task asks --all
guide/tasks/the-web-page-on-the-home-screen.md|Add to Home Screen
guide/tasks/the-web-page-on-the-home-screen.md|out of reach
guide/tasks/the-web-page-on-the-home-screen.md|`/api/`
herdr/guide/the-dashboard.md|a button that says Dashboard
herdr/guide/the-dashboard.md|On every layout
herdr/guide/the-dashboard.md|ocnus dashboard
herdr/guide/the-dashboard.md|**The Cards panel**
herdr/guide/the-dashboard.md|**The Steps panel**
herdr/guide/the-dashboard.md|**The Step counts section**
herdr/guide/the-dashboard.md|**The card list**
herdr/guide/the-dashboard.md|**Needs you**
herdr/guide/the-dashboard.md|ocnus task new <space> <card> --no-focus
ROWS
}

# `ocnus help` lists each of the three `--all` forms, of task ls, task log
# and task asks, which guide/tasks/every-space-at-once.md names
# (case_each_features_doc_names_what_it_has_to).
case_every_space_at_once_is_in_the_docs() {
  local help form
  help=$("$E" help) || fail "help exited non-zero"
  for form in 'task ls' 'task log' 'task asks'; do
    case $help in *"ocnus $form --all [--json"*) ;; *) fail "ocnus help does not list ocnus $form --all with --json" ;; esac
  done
}

# `ocnus help` lists `ocnus dashboard`, and the glossary says what the
# Dashboard is, which herdr/guide/the-dashboard.md says how to show and what
# each panel on it shows (case_each_features_doc_names_what_it_has_to).
case_the_dashboard_is_in_the_docs() {
  local help glossary
  help=$("$E" help) || fail "help exited non-zero"
  case $help in *'  ocnus dashboard  '*) ;; *) fail "ocnus help does not list ocnus dashboard" ;; esac
  glossary=$(awk '/^## / { on = ($0 == "## Dashboard") } on' "$ROOT/GLOSSARY.md")
  [ -n "$glossary" ] || { fail "the glossary has no Dashboard"; return; }
  case $glossary in *'ocnus dashboard'*) ;; *) fail "the glossary's Dashboard does not name ocnus dashboard: $glossary" ;; esac
}

# The guide says which clicks leave the Dashboard for a card's own space, in
# the section Opening an agent from it of herdr/guide/the-dashboard.md: a
# click on a running or parked card's row in the card list, and `Brief me &
# open →` and Something else in Needs you, with a space not open in Herdr
# opened first by `ocnus space open`, and a parked card resumed first by
# `ocnus task resume`; and that every other click in those two
# stays on the Dashboard, an answer, Start and Close among them. The card
# list's and Needs you's own files say so too, and link to that section.
case_the_dashboard_says_which_clicks_leave_it() {
  local doc=herdr/guide/the-dashboard.md section want mod
  section=$(awk '/^## / { on = ($0 == "## Opening an agent from it") } on' "$ROOT/$doc" 2>/dev/null)
  [ -n "$section" ] || { fail "$doc has no section Opening an agent from it"; return; }
  for want in "**A click on a running or parked card's row in the card list**" '**`Brief me & open →`**' '**Something else**' \
    'ocnus space open' 'ocnus task resume <space> <card> --no-focus' \
    'Every other click in the card list and Needs you stays on the Dashboard' \
    'an option that answers a question, Start, Close'; do
    case $section in *"$want"*) ;; *) fail "$doc's Opening an agent from it does not name: $want" ;; esac
  done
  for mod in card-list needs-you; do
    grep -qF '](../the-dashboard.md#opening-an-agent-from-it)' "$ROOT/herdr/guide/mods/$mod.md" ||
      fail "herdr/guide/mods/$mod.md does not link to Opening an agent from it in $doc"
  done
}

# The guide says what the Dashboard's Brainstorm chats are and how to list
# them: the Brainstorm chat's one file, guide/tasks/the-brainstorm-chat.md,
# names `ocnus brainstorm --dashboard` and says a Dashboard chat starts no
# card, the Dashboard's own file and the brainstorm mod's say Brainstorm has
# the Dashboard's own chats there, and `ocnus help` lists the form. The
# glossary's Brainstorm chat entry covers the Dashboard's chats, and its
# sentence on starting a card says a Dashboard chat starts none.
case_the_dashboards_brainstorm_chat_is_in_the_docs() {
  local doc=guide/tasks/the-brainstorm-chat.md text glossary want
  if text=$(tr '\n' ' ' < "$ROOT/$doc" 2>/dev/null); then
    for want in 'ocnus brainstorm --dashboard' 'It starts no card' "a space's chat's alone"; do
      case $text in *"$want"*) ;; *) fail "$doc does not say: $want" ;; esac
    done
  else
    fail "there is no $doc"
  fi
  grep -qF '**Brainstorm**, on `vibe`, has the Dashboard'"'"'s own Brainstorm chats' "$ROOT/herdr/guide/the-dashboard.md" ||
    fail "herdr/guide/the-dashboard.md does not say what Brainstorm shows on the Dashboard"
  grep -qF "the row has the Dashboard's own chats, which \`ocnus brainstorm --dashboard\` finds or starts" \
    "$ROOT/herdr/guide/mods/brainstorm.md" || fail "herdr/guide/mods/brainstorm.md does not say what it shows on the Dashboard"
  case $("$E" help) in *'  ocnus brainstorm --dashboard [--new | --close <chat> | --show <chat>] [--json]'*) ;;
    *) fail "ocnus help does not list ocnus brainstorm --dashboard" ;; esac
  glossary=$(awk '/^## / { on = ($0 == "## Brainstorm chat") } on' "$ROOT/GLOSSARY.md" | tr '\n' ' ')
  [ -n "$glossary" ] || { fail "the glossary has no Brainstorm chat entry"; return; }
  for want in "or of the Dashboard's" "The Dashboard's chats are no space's" 'ocnus brainstorm --dashboard' \
      'a Dashboard chat starts none'; do
    case $glossary in *"$want"*) ;; *) fail "the glossary's Brainstorm chat does not say '$want': $glossary" ;; esac
  done
}

# The Orchestrate chat has its one file, guide/tasks/the-orchestrate-chat.md,
# which README.md's index links from the Tasks group and herdr/README.md's
# from The Brainstorm chat group, beside the Brainstorm chat's. It says how
# the chat is run, where it reads what is stuck, how it starts a card,
# closes, resumes or restarts its session and answers its agent when you
# tell it to or say yes to what it offers, that it offers what would
# unblock each card it names stuck, that a restart waits for the agent's
# turn to end, and that it asks you first before a merge or a thrown-away
# task, offering either in a message of its own, as it does allow from
# now on, naming the rules it would allow, and in a section of
# its own, what the Dashboard's Orchestrate chats are: how to list them,
# that they read every space with --all, naming each card's space, what
# they are told, and that they do the same in each card's space, keeping the
# Dashboard showing. It no longer says the chat restarts no session afresh.
# The brainstorm mod's file names both
# pills, and says the Dashboard's Orchestrate chats are under its own, as
# the Dashboard's file does. The glossary has an Orchestrate chat entry,
# which tells it apart from the orchestrator, covers the Dashboard's, and
# says what it does with sessions, restarting included, on a yes to its
# offer too, and what it asks first, and its Dashboard entry names them.
case_the_orchestrate_chat_is_in_the_docs() {
  local doc=guide/tasks/the-orchestrate-chat.md text glossary want readme group
  for readme in README.md:Tasks 'herdr/README.md:The Brainstorm chat'; do
    group=${readme#*:} readme=${readme%%:*}
    want="- [Tasks: the Orchestrate chat]($(readme_link "$readme" "$doc"))"
    grep -qxF -- "$want" <<< "$(group_lines "$ROOT/$readme" "$group")" ||
      fail "$readme's $group group does not have the line: $want"
  done
  if text=$(tr '\n' ' ' < "$ROOT/$doc" 2>/dev/null); then
    for want in '# Tasks: the Orchestrate chat' 'ocnus orchestrate <space> [--new | --close <chat> | --show <chat>] [--json]' \
        '`ocnus task log <space>` and `ocnus task asks <space>`' 'ocnus pr view <link> --json' \
        '**It starts a card, closes, resumes or restarts its session, and answers its agent, when you tell it to or say yes to what it offers.**' \
        '**It says what is stuck when you ask, and offers what would unblock it.**' \
        'it says too what it would do to unblock it, with the command it would run, and asks you whether to do it' \
        'A plain yes runs every offer of the message it answers' 'Anything else runs nothing.' \
        'When it offers either, as for a card whose agent asks whether to merge, it asks in a message that asks nothing else' \
        'It never offers `merge` or `allow from now on`, or to throw a card'"'"'s task away, among other offers' \
        'naming the card and the rules it would allow from now on' \
        '`ocnus task new <space> <card>`' '`ocnus task close <space> <card> --detach`' '`ocnus task resume <space> <card>`' \
        '`ocnus task restart <space> <card>`' "which waits for the agent's turn to end, however long that takes" \
        '`ocnus task answer <space> <card> <question> <answer>`' "**It asks you first before what can't be undone.**" \
        'every time, even when you have just told it to' '`ocnus.brainstorm.kind=orchestrate`' \
        '`prompts/orchestrate.md`' '**It changes nothing in the space'"'"'s repos.**' \
        "## The Dashboard's Orchestrate chats" \
        'ocnus orchestrate --dashboard [--new | --close <chat> | --show <chat>] [--json]' \
        '`ocnus task log --all` and `ocnus task asks --all`' 'with its space, its ID and why' \
        '`prompts/orchestrate-dashboard.md`' '`orchestrate-_dashboard`' "**It starts a card, closes, resumes or restarts its session, and answers its agent, in the card's space**" \
        '`ocnus task new <space> <card> --no-focus`' '`ocnus task resume <space> <card> --no-focus`'; do
      case $text in *"$want"*) ;; *) fail "$doc does not say: $want" ;; esac
    done
    case $text in *'It restarts no session afresh'*) fail "$doc still says the chat restarts no session afresh" ;; esac
    case $text in *'not even for a card it has just found stuck'*) fail "$doc still says the chat does nothing for a card it has just found stuck" ;; esac
  else
    fail "there is no $doc"
  fi
  text=$(tr '\n' ' ' < "$ROOT/herdr/guide/mods/brainstorm.md")
  case $text in *'three pills, `Brainstorm`, `Orchestrate` and `Admin`'*) ;;
    *) fail "herdr/guide/mods/brainstorm.md does not name the three pills" ;; esac
  case $text in *"the row has the Dashboard's own Orchestrate chats, which \`ocnus orchestrate --dashboard\` finds or starts"*) ;;
    *) fail "herdr/guide/mods/brainstorm.md does not say the Dashboard has Orchestrate chats" ;; esac
  grep -qF "the \`Orchestrate\` pill has the Dashboard's own Orchestrate chats" "$ROOT/herdr/guide/the-dashboard.md" ||
    fail "herdr/guide/the-dashboard.md does not say what the Orchestrate pill shows on the Dashboard"
  glossary=$(awk '/^## / { on = ($0 == "## Orchestrate chat") } on' "$ROOT/GLOSSARY.md" | tr '\n' ' ')
  [ -n "$glossary" ] || { fail "the glossary has no Orchestrate chat entry"; return; }
  for want in 'what is stuck in the space and why' '`ocnus orchestrate`' 'It is not the orchestrator' \
      "or of the Dashboard's" 'ocnus orchestrate --dashboard' 'what is stuck in every space' \
      'It starts a card, closes, resumes or restarts its session, and answers its agent only when the human tells it to, or says yes to what it offers to unblock a stuck card' \
      'asks the human in the chat first, every time, before it merges a card'"'"'s pull requests or throws a task away'; do
    case $glossary in *"$want"*) ;; *) fail "the glossary's Orchestrate chat does not say '$want': $glossary" ;; esac
  done
  glossary=$(awk '/^## / { on = ($0 == "## Dashboard") } on' "$ROOT/GLOSSARY.md" | tr '\n' ' ')
  case $glossary in *'ocnus orchestrate --dashboard'*) ;;
    *) fail "the glossary's Dashboard does not name its Orchestrate chats: $glossary" ;; esac
}

# The Admin chat has its guide, Tasks: the Admin chat, with its line in the
# Tasks group of README.md and in The Brainstorm chat group of
# herdr/README.md. The guide names both forms of `ocnus admin`, the five
# things the chat asks before, that a message sent to it from Herdr mobile
# runs with full permissions, Claude Code's warning on bypass mode, which
# the human accepts in the chat's tab, and the setting that keeps the chat
# from starting in bypass mode. The brainstorm mod's guide names the Admin
# pill and the Dashboard's Admin chats, the Dashboard's guide its Admin
# pill, and the glossary has an Admin chat entry, which says what it may do
# and what it asks first, and names it in the Dashboard's entry.
case_the_admin_chat_is_in_the_docs() {
  local doc=guide/tasks/the-admin-chat.md text glossary want readme group
  for readme in README.md:Tasks 'herdr/README.md:The Brainstorm chat'; do
    group=${readme#*:} readme=${readme%%:*}
    want="- [Tasks: the Admin chat]($(readme_link "$readme" "$doc"))"
    grep -qxF -- "$want" <<< "$(group_lines "$ROOT/$readme" "$group")" ||
      fail "$readme's $group group does not have the line: $want"
  done
  if text=$(tr '\n' ' ' < "$ROOT/$doc" 2>/dev/null); then
    for want in '# Tasks: the Admin chat' 'ocnus admin <space> [--new | --close <chat> | --show <chat>] [--json]' \
        'ocnus admin --dashboard [--new | --close <chat> | --show <chat>] [--json]' \
        '`--permission-mode=bypassPermissions`' '`ocnus.brainstorm.kind=admin`' '`prompts/admin.md`' \
        '**It asks you first before what can'"'"'t be undone.**' 'every time, even when you have just told it to' \
        'with `ocnus task answer` and `merge`' '`ocnus task close --task`' 'deletes files' \
        "pushes to a repo's default branch" 'force-pushes' 'does it only once you say yes to that question' \
        "The space's repos are the copies every task's worktree is made from, so a change the chat leaves on a repo's default branch reaches the next task's worktree" \
        '**A message sent to it from Herdr mobile runs with full permissions.**' \
        'Claude Code shows a warning the first time a session on the machine starts with `--permission-mode=bypassPermissions`' \
        'Accept it there, in the chat'"'"'s tab: ocnus does not accept it on your behalf.' \
        'Declining it ends that chat' '`permissions.disableBypassPermissionsMode`' \
        "## The Dashboard's Admin chats" '`prompts/admin-dashboard.md`' '`admin-_dashboard`'; do
      case $text in *"$want"*) ;; *) fail "$doc does not say: $want" ;; esac
    done
  else
    fail "there is no $doc"
  fi
  text=$(tr '\n' ' ' < "$ROOT/herdr/guide/mods/brainstorm.md")
  case $text in *"the row has the Dashboard's own Admin chats, which \`ocnus admin --dashboard\` finds or starts"*) ;;
    *) fail "herdr/guide/mods/brainstorm.md does not say the Dashboard has Admin chats" ;; esac
  grep -qF "The \`Admin\` pill has the Dashboard's own Admin chats" "$ROOT/herdr/guide/the-dashboard.md" ||
    fail "herdr/guide/the-dashboard.md does not say what the Admin pill shows on the Dashboard"
  glossary=$(awk '/^## / { on = ($0 == "## Admin chat") } on' "$ROOT/GLOSSARY.md" | tr '\n' ' ')
  [ -n "$glossary" ] || { fail "the glossary has no Admin chat entry"; return; }
  for want in 'work that does not fit the card flow' '`ocnus admin`' '`prompts/admin.md`' 'every tool and no permission prompts' \
      'asks the human in the chat first, every time, before it merges a pull request, throws a task away, deletes files, pushes to a repo'"'"'s default branch or force-pushes' \
      'ocnus admin --dashboard' "every space's repos"; do
    case $glossary in *"$want"*) ;; *) fail "the glossary's Admin chat does not say '$want': $glossary" ;; esac
  done
  glossary=$(awk '/^## / { on = ($0 == "## Dashboard") } on' "$ROOT/GLOSSARY.md" | tr '\n' ' ')
  case $glossary in *'ocnus admin --dashboard'*) ;;
    *) fail "the glossary's Dashboard does not name its Admin chats: $glossary" ;; esac
}

# `ocnus help` prints the command list, then a blank line and one line that
# points to the guides: the index in the README.md that came with this
# install, by its full path. Nothing comes after that line, since the prose
# that once followed the list is in the guides. `ocnus` alone, `-h` and
# `--help` print the same, and an unknown command prints it on stderr alone
# and exits 2. The case's copy of the repo has no docs, so the README's
# index is read where the tests run from.
case_help_lists_the_commands_then_points_to_the_guides() {
  local tail pointer args code
  "$E" help > "$TMP/help" || fail "help exited non-zero"
  grep -qx '  ocnus help' "$TMP/help" || { fail "help does not list ocnus help: $(cat "$TMP/help")"; return; }
  tail=$(sed -n '/^  ocnus help$/,$p' "$TMP/help" | sed 's/$/|/')
  [ "$(sed -n '/^  ocnus help$/,$p' "$TMP/help" | grep -c '')" = 3 ] ||
    fail "help does not end with ocnus help, a blank line and the pointer line, each line ending at |: $tail"
  [ -z "$(sed -n '/^  ocnus help$/{n;p;}' "$TMP/help")" ] || fail "no blank line follows ocnus help: $tail"
  pointer=$(sed -n '/^  ocnus help$/{n;n;p;}' "$TMP/help")
  case $pointer in *" $REPO/README.md"*) ;; *) fail "the pointer line does not give $REPO/README.md: $pointer" ;; esac
  case $pointer in *index*) ;; *) fail "the pointer line does not point to the index: $pointer" ;; esac
  grep -qx '## Tasks' "$ROOT/README.md" || fail "README.md has no index group called Tasks"
  for args in '' -h --help; do
    # shellcheck disable=SC2086
    "$E" $args > "$TMP/same" || fail "ocnus ${args:-alone} exited non-zero"
    cmp -s "$TMP/same" "$TMP/help" || fail "ocnus ${args:-alone} does not print what help prints: $(diff "$TMP/help" "$TMP/same")"
  done
  code=0
  "$E" nonsense > "$TMP/out" 2> "$TMP/err" || code=$?
  [ "$code" = 2 ] || fail "an unknown command exited $code, not 2"
  [ ! -s "$TMP/out" ] || fail "an unknown command printed on stdout: $(cat "$TMP/out")"
  cmp -s "$TMP/err" "$TMP/help" || fail "an unknown command does not print on stderr what help prints: $(diff "$TMP/help" "$TMP/err")"
}
