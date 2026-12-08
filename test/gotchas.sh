# Tests that the shell code keeps out the traps of the gotchas skill,
# .claude/skills/gotchas/SKILL.md, that a pattern can find in the code: for
# now, a pipe into grep -q, which cuts the pipe that feeds it, so that under
# pipefail a check fails now and then though its line was there. Sourced by
# test/run.sh.

# --- a pipe into grep -q ------------------------------------------------------

# A line of code that pipes into grep -q, --quiet or --silent, as awk reads
# it: a | that is not half of ||, then grep, egrep or fgrep, with any
# settings before it, and any options before the one that quiets it. The
# program that reads it puts a space before each line, so that a | at its
# start has a character before it too.
GREP_Q_PIPE='[^|][|][ \t]*([A-Za-z_][A-Za-z0-9_]*=[^ \t]*[ \t]+)*(command[ \t]+)?[ef]?grep([ \t]+-[^ \t]+)*[ \t]+(-[A-Za-z]*q|--quiet|--silent)'

# grep_q_pipes <root>: each line of the bash under <root> that pipes into
# grep -q, as <file>:<line>, the file from <root>, by file and then line.
# It reads the bash files under cli/, test/, scripts/, .claude/skills/ and
# .github/scripts/: those named .sh, and those whose first line is a bash
# shebang, as cli/ocnus and scripts/after-merge are. It skips comment lines,
# and reads a line that ends in a | as piping into the next line that is not
# a comment, which is the line it names.
grep_q_pipes() {
  local d f first='' files=()
  while IFS= read -r f; do
    case $f in
      *.sh) ;;
      *)
        first=''
        IFS= read -r first < "$1/$f" || :
        case $first in
          '#!'*/bash | '#!'*/bash' '* | '#!'*' bash' | '#!'*' bash '*) ;;
          *) continue ;;
        esac
        ;;
    esac
    files+=("$f")
  done < <(
    for d in cli test scripts .claude/skills .github/scripts; do
      [ ! -d "$1/$d" ] || (cd "$1" && find "$d" -type f)
    done | LC_ALL=C sort
  )
  [ "${#files[@]}" -gt 0 ] || return 0
  (cd "$1" && LC_ALL=C awk -v pipe="$GREP_Q_PIPE" '
    FNR == 1 { piped = 0 }
    /^[ \t]*#/ { next }
    {
      line = " " (piped ? "| " : "") $0
      if (line ~ pipe) print FILENAME ":" FNR
      piped = (line ~ /[^|][|][ \t]*\\?[ \t]*$/)
    }
  ' "${files[@]}")
}

case_no_pipe_into_grep_q() {
  local found at
  found=$(grep_q_pipes "$ROOT")
  [ -z "$found" ] || while IFS= read -r at; do
    fail "$at pipes into grep -q, which cuts the pipe that feeds it: give grep its text from a here-string, as the gotchas skill says"
  done <<<"$found"
}

case_a_pipe_into_grep_q_is_named() {
  local bar='|' root=$TMP/scan want='' lines
  mkdir -p "$root/cli"
  cp "$ROOT/cli/ocnus" "$root/cli/ocnus"
  # Lines that only look like it: a ||, and a comment.
  {
    printf 'true %s%s grep -q x\n' "$bar" "$bar"
    printf '# printf x %s grep -q x\n' "$bar"
  } >> "$root/cli/ocnus"
  [ -z "$(grep_q_pipes "$root")" ] ||
    fail "names a line that does not pipe into grep -q: $(grep_q_pipes "$root")"

  # A pipe on one line, then one split across two lines with a comment
  # between them, and with options before the one that quiets grep.
  printf 'herdr_app status %s grep -q x\n' "$bar" >> "$root/cli/ocnus"
  lines=$(wc -l < "$root/cli/ocnus")
  want="cli/ocnus:$((lines))"
  printf 'printf x %s\n  # it is cut\n  grep -E --quiet y\n' "$bar" >> "$root/cli/ocnus"
  lines=$(wc -l < "$root/cli/ocnus")
  want="$want
cli/ocnus:$((lines))"
  [ "$(grep_q_pipes "$root")" = "$want" ] ||
    fail "names $(grep_q_pipes "$root"), not $want"
}
