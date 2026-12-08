# Tests for sweep-flags, the skill that sweeps a space's hand-off flags into
# proposed cards, which only the human starts: what it reads, keeps, drops
# and merges, the one question it asks, the cards it makes and when it
# records the sweep. No agent runs here: these only read the text. The
# commands it runs, `task flags` and `task swept`, are tested in
# test/task-flags.sh. Sourced by test/run.sh.

# What the skills areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/skills.sh"

# --- the sweep of a space's flags -------------------------------------------

# The skill's text, with its lines joined, so that a sentence a line break
# splits is still found.
sweep_text() { tr '\n' ' ' < "$REPO/skills/sweep-flags/SKILL.md" 2>/dev/null; }

# Fail unless the skill's text says each of the words given.
sweep_says() {
  local text want
  text=$(sweep_text)
  [ -n "$text" ] || { fail "there is no skills/sweep-flags/SKILL.md"; return; }
  for want in "$@"; do
    case $text in *"$want"*) ;; *) fail "sweep-flags does not say: $want" ;; esac
  done
}

# Print one of the skill's numbered sections: its heading, such as "## 7.",
# and everything up to the next second-level heading.
sweep_section() {
  awk -v want="## $1. " '/^## / { if (on) exit } index($0, want) == 1 { on = 1 } on' \
    "$REPO/skills/sweep-flags/SKILL.md"
}

# The skill is named sweep-flags, and Claude Code starts it only when the
# human names it: disable-model-invocation is on, and the skill says so. The
# skills guide lists it, saying the human starts it and Claude never does.
case_sweep_is_started_by_its_name_alone() {
  local f=$REPO/skills/sweep-flags/SKILL.md row
  [ -f "$f" ] || { fail "there is no skills/sweep-flags/SKILL.md"; return; }
  [ "$(profile_field "$f" name)" = sweep-flags ] || fail "the skill is not named sweep-flags"
  [ -n "$(profile_field "$f" description)" ] || fail "the skill has no description, so it cannot be listed"
  [ "$(profile_field "$f" disable-model-invocation)" = true ] || fail "Claude Code can start the skill on its own"
  sweep_says 'Only the human starts a sweep' 'Never start it on your own'
  row=$(grep -E '^\| `sweep-flags` \|' "$ROOT/guide/skills.md")
  [ -n "$row" ] || { fail "guide/skills.md has no row for sweep-flags"; return; }
  grep -qE '^- `sweep-flags`: Only you start it, by its name, .*Claude never starts it on its own' "$ROOT/guide/skills.md" ||
    fail "guide/skills.md does not say only the human starts sweep-flags"
}

# It reads the space's flags since its last sweep with task flags, and keeps
# through for the record. It keeps only the points that name work outside
# their own card, and leaves out, counting them, those about the card's own
# work.
case_sweep_reads_the_flags_and_keeps_work_outside_the_card() {
  sweep_says 'ocnus task flags <space> --json' 'since its last sweep, or all of them on its first' \
    'Keep it: the sweep is recorded through it' \
    'Keep a point only when it names work outside its own card' 'A point about the card'"'"'s own work is not proposed' \
    'count how many you left out'
}

# It drops a flag that no longer holds, reading origin's default branch with
# git and leaving the human's checkout as it is, and one an open card covers,
# from task ls, and names each dropped flag with its reason. It merges flags
# about the same work into one proposal that names every card that flagged
# it.
case_sweep_drops_what_no_longer_holds_or_is_covered_and_merges() {
  sweep_says 'git fetch origin' 'git symbolic-ref --short refs/remotes/origin/HEAD' \
    'git show origin/<branch>:<path>' "git grep -n '<text>' origin/<branch>" \
    "never in the checkout's own files" 'Never check out, switch, pull, merge, stash, edit or commit in it' \
    'no longer holds: <what the default branch shows now>' \
    'ocnus task ls <space> --json' 'covered by <card ID> <title>' \
    'The dropped flags**, each with its card, the step of its hand-off and the reason it was dropped' \
    'Make it one proposal, naming every card that flagged it'
}

# It asks the human once, in the session, giving each proposed card's title,
# what it would do and why, and makes the cards they approve, and only
# those, each with linear new in the Backlog of a flagging card's team,
# related to every card that flagged its work: --related once for each, so
# that work several cards flagged is related to each of them. The skills
# guide says so too, and neither says a card is related to one of them. It
# records no hand-off, since it has no card.
case_sweep_asks_once_and_makes_only_the_approved_cards() {
  local ask make
  sweep_says 'Ask once, in one message, and wait for the answer' \
    'each with its title, what it would do and why, and the cards that flagged it' \
    'Which of these cards should I make: all of them, some of them, by number, or none?' \
    'Make each card the human approved, and only those' \
    "ocnus linear new <space> --team <team> --related <first card that flagged it> --related <next card that flagged it> '<title>' <<'EOF'" \
    'and is related to every card that flagged it' \
    'Give `--related` once for each card that flagged the work, oldest first: once for work one card flagged, and once for each of them for work several cards flagged' \
    'records in Linear that it is related to each of them' \
    'Record no hand-off' 'never run `ocnus task handoff`'
  ! grep -q 'related to a card that flagged it' "$REPO/skills/sweep-flags/SKILL.md" ||
    fail "sweep-flags still relates each card to one card that flagged it: $(grep -n 'related to a card that flagged it' "$REPO/skills/sweep-flags/SKILL.md")"
  grep -qE '^\| `sweep-flags` \|.*each related to every card that flagged it' "$ROOT/guide/skills.md" ||
    fail "guide/skills.md does not say sweep-flags relates each card to every card that flagged it"
  ask=$(sweep_section 7)
  make=$(sweep_section 8)
  [ -n "$ask" ] || { fail "sweep-flags has no section 7 that asks the human"; return; }
  case $ask in *'## 7. Ask the human once'*) ;; *) fail "sweep-flags' section 7 is not the one question: $ask" ;; esac
  case $ask in *'ocnus linear new'*) fail "sweep-flags makes a card before the human has answered: $ask" ;; esac
  case $make in *'ocnus linear new'*) ;; *) fail "sweep-flags' section 8 makes no card: $make" ;; esac
  ! grep -qE '^ocnus task handoff' "$REPO/skills/sweep-flags/SKILL.md" || fail "sweep-flags records a hand-off"
}

# It records the sweep with task swept, through the hand-off task flags
# gave, once the human has answered, whether they approved all, some or
# none, and never before: no section before the question runs it, and a
# sweep stopped before the answer records nothing. With nothing to propose,
# it says so, asks nothing, makes no card, and records the sweep.
case_sweep_records_the_sweep_once_answered() {
  local n part
  sweep_says 'ocnus task swept <space> <through>' \
    'Once the human has answered, whether they approved all of the cards, some or none' \
    'Record the sweep only once the human has answered' 'never before' \
    'A sweep stopped before their answer records nothing' \
    'When `flags` is empty, there is nothing to propose. Say so' 'ask nothing, make no card, and go straight to section 8 to record the sweep' \
    'With nothing to propose, record it the same way'
  for n in 1 2 3 4 5 6 7; do
    part=$(sweep_section "$n")
    [ -n "$part" ] || { fail "sweep-flags has no section $n"; continue; }
    case $part in *'ocnus task swept <space>'*) fail "sweep-flags records the sweep in section $n, before the human has answered" ;; esac
  done
  case $(sweep_section 7) in *'make no card and record nothing'*) ;; *) fail "sweep-flags records a sweep the human stopped" ;; esac
}
