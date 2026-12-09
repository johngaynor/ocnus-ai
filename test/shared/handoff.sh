# The helpers and fixtures that more than one hand-off area uses: the area
# test/handoff.sh, the tests for recording a hand-off, and the areas
# test/handoff-*.sh, the tests for what follows from one and what `task log`
# shows of the hand-offs. Each of them sources this file as it loads, after
# the helpers every case has, in test/helpers/, which test/run.sh sources
# first. This file is not an area: test/run.sh takes no file in a folder for
# one. A helper that only one hand-off area uses is in that area's file.

# --- recording a hand-off ---------------------------------------------------

STORE() { printf '%s\n' "${OCNUS_HOME:-$HOME/.config/ocnus}/ocnus.db"; }
# Run one query against the store and print its answer.
q() { sqlite3 "$(STORE)" "$1" 2>/dev/null; }
rows() { q 'select count(*) from handoffs' || true; }

demo() { "$E" space new demo >/dev/null; }
# Hand the block in $1 off for ABC-122 in demo.
hand() { printf '%s\n' "$1" | "$E" task handoff demo ABC-122; }

DONE_BLOCK='step: define
status: done
next: plan
summary: Set the type to fix.
flags: Not reproduced.'

# The block in $1 must be refused with a message holding $2, and leave no row.
refused() {
  local out
  if out=$(hand "$1" 2>&1); then fail "accepted a block it should refuse: $1"; fi
  case $out in *"$2"*) ;; *) fail "the refusal does not mention '$2': $out" ;; esac
  [ "$(rows)" = 0 ] || [ -z "$(rows)" ] || fail "recorded a refused hand-off: $1"
}

# A machine that is set up, as in the tests of the task-* areas: skills
# linked, an agent on PATH, and herdr-core running.
started_demo() {
  "$E" install >/dev/null
  demo
  stub claude
  stub_core
  : > "$TMP/herdr-calls.log"
}

# --- the card moves to done on its merge ------------------------------------

MERGE_BLOCK='step: pr
status: done
next: merged
summary: https://github.com/acme/shop/pull/7 has merged into main.'

# A researched card's end at its research step, once the human approved none
# of the things it found, as sdlc-research records it.
RESEARCH_END='step: research
status: done
next: merged
summary: The export job writes the CSV, from the orders on screen.'

# The card $1, ABC-122 when none is given, started at the research step, as
# `task new --research` records it: its new row, with research next. The
# store is made first when it has no hand-offs table, with nothing else left
# in it: the file alone may be there, empty, since rows, which refused runs,
# opens the store, and sqlite3 makes the file it opens.
researched() {
  if [ "$(q "select count(*) from sqlite_master where type = 'table' and name = 'handoffs'")" != 1 ]; then
    printf '%s\n' "$DONE_BLOCK" | "$E" task handoff demo ABC-999 >/dev/null || fail "could not make the store"
    q "delete from handoffs where card = 'ABC-999';"
  fi
  q "insert into handoffs (at, space, card, step, status, next)
    values ('$(date -u +%Y-%m-%dT%H:%M:%SZ)', 'demo', '${1:-ABC-122}', 'new', 'done', 'research');"
}

# The card $1, ABC-122 when none is given, started at research, as
# researched leaves it, with the human's answer to its research question
# its latest row, as the agent records it before research hands on.
research_answered() {
  researched "${1:-ABC-122}"
  q "insert into handoffs (at, space, card, step, status, answer)
    values ('$(date -u +%Y-%m-%dT%H:%M:%SZ)', 'demo', '${1:-ABC-122}', 'research', 'answered', 'none of them');"
}

# --- the card and its slices move to not-started on approval ----------------

APPROVE_BLOCK='step: breakdown
status: done
next: start
summary: Approved as one piece.'

# --- an approval by the setting ---------------------------------------------

approval_off() { "$E" approval --breakdown off >/dev/null || fail "could not turn the breakdown approval off"; }
rebuild_off() { "$E" approval --rebuild off >/dev/null || fail "could not turn the rebuild approval off"; }

# --- answers and times ------------------------------------------------------

# Put a row for a card of demo straight into the store at a set time. The
# store has to exist first, so each case that uses this records one row for
# another card.
#   put_for <card> <time> <step> <status> [<next>] [<answer>]
put_for() {
  q "insert into handoffs (at, space, card, step, status, next, answer)
     values ('$2', 'demo', '$1', '$3', '$4', nullif('${5:-}', ''), nullif('${6:-}', ''));"
}
# The same, for ABC-122.
#   put <time> <step> <status> [<next>] [<answer>]
put() { put_for ABC-122 "$@"; }
# A write-up whose breakdown asked the human, who asked for a change to the
# Specification, so define and plan ran again.
seven_rows() {
  put 2026-01-01T10:00:00Z new done define
  put 2026-01-01T10:00:50Z define done plan
  put 2026-01-01T10:02:34Z plan done breakdown
  put 2026-01-01T10:02:39Z breakdown needs-human
  put 2026-01-01T10:09:43Z breakdown answered '' 'change specification'
  put 2026-01-01T10:10:03Z define done plan
  put 2026-01-01T11:12:03Z plan done breakdown
}
make_store() { printf '%s\n' "$DONE_BLOCK" | "$E" task handoff demo ABC-1 >/dev/null; }
# Does the log in $out have a line matching the extended regex in $1?
log_has() { grep -Eq -- "$1" <<<"$out" || fail "the log has no line like '$1': $out"; }

# --- the view as JSON, for Herdr --------------------------------------------

# Read one value out of the JSON in $out.
j() { printf '%s' "$out" | jq -r "$1"; }
# The value at jq path $1 must be $2.
j_is() { [ "$(j "$1")" = "$2" ] || fail "$1 is '$(j "$1")', not '$2'"; }

# --- the agent on a card's step, as Herdr sees it ---------------------------

# ABC-122 in the list's JSON in $out.
CARD='.cards[] | select(.card == "ABC-122")'

# A write-up whose define step is done, with plan under way. It is the only
# card in the store.
planning() {
  demo; make_store
  q 'delete from handoffs'
  put 2026-01-01T10:00:00Z new done define
  put 2026-01-01T10:00:50Z define done plan
}

# --- the subagents a card's agent runs --------------------------------------

# ABC-122's review step is under way in its task's tab, abc-122-fix-it, with
# the terminal t1, whose agent hc says is working. It is the only card in the
# store, and its latest hand-off was recorded a minute ago.
reviewing() {
  demo; make_store
  q 'delete from handoffs'
  put 2026-01-01T10:00:00Z start done refresh
  put 2026-01-01T10:20:00Z build done review
  latest_ago 60
  stub_hc_status
  herdr_tabs abc-122-fix-it:t1
  hc_term t1 working
}
# The folder of ABC-122's subagents in demo in the phase $1, which the
# subagent hooks write (subagents.sh).
#   subs_dir <write-up | build>
subs_dir() { printf '%s' "$HOME/.config/ocnus/subagents/demo/ABC-122.$1"; }
# ABC-122's agent's own turn in the phase $1, as cli/agent-mark writes it
# from the terminal $3: the mark $2, go or stop, made $4 seconds ago, or now
# when it is not given.
#   sub_turn <write-up | build> <go | stop> <terminal> [<seconds ago>]
sub_turn() {
  mkdir -p "$(subs_dir "$1")"
  printf '%s %s %s\n' "$2" "$(($(date +%s) - ${4:-0}))" "$3" > "$(subs_dir "$1")/turn"
}
# A subagent of the type $3 that ABC-122's agent started from the terminal
# $4 in the phase $1, $5 seconds ago, or now, under the id $2, as
# cli/agent-mark records it.
#   sub_runs <write-up | build> <id> <type> <terminal> [<seconds ago>]
sub_runs() {
  mkdir -p "$(subs_dir "$1")"
  printf '%s %s %s\n' "$3" "$(($(date +%s) - ${5:-0}))" "$4" > "$(subs_dir "$1")/agent.$2"
}

# --- a card's pull requests while they wait on the human --------------------

API7=https://github.com/acme/api/pull/7
WEB8=https://github.com/acme/web/pull/8

# ABC-122's pull requests wait on the human: its latest hand-off is the pr
# step's question. herdr-core is running, and the task's tab is closed. What
# ocnus's watch saw is for each case to write, with merges_alive and
# merges_file.
pr_waits() {
  demo; make_store
  put 2026-01-01T11:00:00Z start done build
  put 2026-01-01T11:20:00Z build done review
  put 2026-01-01T11:25:00Z review done pr
  put 2026-01-01T11:26:30Z pr needs-human
  stub_core
}
# The tab of ABC-122's task, abc-122-fix-it, with t1 in it, as hc_term takes
# it: idle, or shell for its own shell in the foreground. closed closes it.
pr_tab() {
  rm -f "$TMP/hc-ls.json" "$TMP/hc-get-t1.json"
  [ "$1" = closed ] && return 0
  core_terminals abc-122-fix-it:t1
  case $1 in
    shell) hc_term t1 none '' shell ;;
    *) hc_term t1 "$@" ;;
  esac
}
# Read one value out of $out, and fail unless it is $3. $1 says what the
# case is.
pr_is() { [ "$(j "$2")" = "$3" ] || fail "$1: $2 is '$(j "$2")', not '$3'"; }

# Fail unless ABC-122 shows as it does with no agent state: waiting on the
# human in the list, its agent null in the JSON, and no now: line. $1 says
# what the case is.
pr_as_today() {
  local got
  got=$("$E" task log demo | grep '^ABC-122 ')
  grep -Eq '^ABC-122 +waiting on the human +for ' <<<"$got" ||
    fail "$1: the list does not show the card as waiting on the human: $got"
  got=$("$E" task log demo ABC-122)
  case $got in *'now:'*) fail "$1: the card's log says what its agent is doing: $got" ;; esac
  out=$("$E" task log demo ABC-122 --json) || fail "$1: task log --json exited non-zero"
  pr_is "$1" .agent null
}

# --- what a card's agents used ----------------------------------------------

# The JSON in $out must pass the jq test $1, or the case fails with $2 and
# the part of the JSON at the jq path $3.
j_holds() { jq -e "$1" <<< "$out" >/dev/null 2>&1 || fail "$2: $(jq -c "${3:-.}" <<< "$out" 2>&1)"; }

# --- what the card list shows of each card ----------------------------------

# What the card list would show of the card $1, ABC-122 when left out, from
# the list's JSON in $out: where it stands, whether it is running, its word,
# its mark and its need, a space between, and null for what it has none of.
card_shows() {
  printf '%s' "$out" | jq -r --arg c "${1:-ABC-122}" \
    '.cards[] | select(.card == $c) | "\(.stand) \(.running) \(.word) \(.mark) \(.need)"'
}
# Read demo's list again, into $out, and fail unless the card list would show
# the card $2 as $3, as card_shows gives it. $1 says what the case is.
shows_are() {
  out=$("$E" task log demo --json) || { fail "$1: task log --json exited non-zero: $out"; return; }
  local got
  got=$(card_shows "$2")
  [ "$got" = "$3" ] || fail "$1: the card list would show $2 as '$got', not '$3'"
}

# ABC-122's step $2 asks the human a question at the time $1, with the
# options $3, as an agent records it.
#   asks_at <time> <step> <options>
asks_at() {
  q "insert into handoffs (at, space, card, step, status, question, options)
     values ('$1', 'demo', 'ABC-122', '$2', 'needs-human', 'Which one?', '$3');"
}
# ABC-122's latest hand-off was recorded $1 seconds ago, so that how long
# its question has waited counts from it.
#   latest_ago <seconds>
latest_ago() {
  q "update handoffs set at = strftime('%Y-%m-%dT%H:%M:%SZ', 'now', '-$1 seconds')
     where id = (select max(id) from handoffs where space = 'demo' and card = 'ABC-122');"
}
# The options sdlc-breakdown and sdlc-pr record when they ask for the
# approval and wait for the merge, as test/skills-breakdown.sh and
# test/skills-pr.sh pin them.
APPROVE='approve | change breakdown | change plan | change specification'
MERGE='merged | a change you want made | stop here'

# The code of the method $2 of the mod's code in $1: from its first line,
# which starts with two spaces and $2, to the line that closes it.
mod_method() { printf '%s\n' "$1" | awk -v m="  $2" 'index($0, m) == 1 { on = 1 } on { print } on && /^  }$/ { exit }'; }
