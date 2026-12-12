# Tests for the view of the hand-offs that Herdr reads: `task log --json`,
# the space's cards, every space's cards at once, the agent on a card's step,
# as Herdr sees it, and a card's pull requests while they wait on the human.
# Sourced by test/run.sh.

# What the hand-off areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/handoff.sh"

# --- the view as JSON, for Herdr --------------------------------------------

case_log_json_is_the_same_view_on_one_line() {
  demo; make_store; seven_rows
  out=$("$E" task log demo abc-122 --json) || fail "task log --json exited non-zero"
  [ "$(printf '%s\n' "$out" | wc -l | tr -d ' ')" = 1 ] || fail "not one line: $out"
  printf '%s' "$out" | jq -e . >/dev/null || fail "not JSON: $out"
  j_is .space demo; j_is .card ABC-122; j_is '.steps | length' 7
  # Every label and time is worked out already: the reader formats nothing.
  j_is '.steps[0].label' started;                      j_is '.steps[0].took' '';  j_is '.steps[0].kind' start
  j_is '.steps[1].label' 'define done';                j_is '.steps[1].took' 50s; j_is '.steps[1].seconds' 50
  # Each step names its step.
  j_is '.steps[1].step' define
  j_is '.steps[2].took' '1m 44s'
  j_is '.steps[3].label' 'breakdown asked a question'; j_is '.steps[3].took' 5s
  j_is '.steps[4].label' answered;                     j_is '.steps[4].took' 'waited 7m 04s'
  j_is '.steps[4].kind' wait;                          j_is '.steps[4].answer' 'change specification'
  j_is '.steps[0].short' '';  j_is '.steps[1].short' 50s;  j_is '.steps[4].short' '7m 04s'
  j_is '.steps[5].took' 20s;                           j_is '.steps[5].kind' step
  j_is '.steps[6].took' '1h 02m';                      j_is '.steps[6].next' breakdown
  j_is .state 'plan done, then breakdown';             j_is .waiting null
  j_is 'has("waiting")' true;                          j_is .run 1
  # And it says what the plain log says.
  text=$("$E" task log demo ABC-122)
  for i in 1 2 3 4 5 6; do
    took=$(j ".steps[$i].took")
    case $text in *"$took"*) ;; *) fail "the plain log does not show '$took': $text" ;; esac
  done
}

case_log_json_with_nothing_recorded() {
  demo
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero with no store"
  none=$out
  # An empty list, not a missing one, and every key a reader looks for.
  j_is '.steps | type' array; j_is '.steps | length' 0; j_is .card ABC-122; j_is .state null
  j_is '.sessions | tojson' '[]'
  j_is '[has("space", "card", "state", "waiting", "run", "steps", "sessions")] | all' true
  make_store
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero for a card with none"
  j_is '.steps | type' array; j_is '.steps | length' 0; j_is .space demo
  # The store has no sessions table yet, as one made before sessions were
  # recorded has none: the card's sessions are an empty list all the same.
  j_is '.sessions | tojson' '[]'
  # No store and a store with nothing for this card look the same to a reader.
  [ "$(j -S .)" = "$(printf '%s' "$none" | jq -S .)" ] || fail "no store gives $none, an empty one gives $out"
}

# The Claude Code session of each agent ocnus starts on a card is recorded,
# and task log --json lists them, oldest first: the write-up session task new
# started, then each build session task build started, each with its session
# ID, the one claude was given, its phase and when it started. A card with
# none has an empty list, in a store that has other cards' too. An agent
# started in another harness has no session ID, so it is not listed.
case_log_json_lists_the_cards_sessions() {
  started_demo
  local wt=$P/demo/tasks/abc-122-x/api writeup builds re='^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$'
  mkdir -p "$wt"
  "$E" task new demo ABC-122 >/dev/null || fail "task new exited non-zero"
  writeup=$(last_call | sed 's/^do tab\.new //' | jq -r '.argv[-1] | ltrimstr("--session-id=")')
  (cd "$wt" && "$E" task build demo ABC-122 >/dev/null) || fail "task build exited non-zero"
  (cd "$wt" && "$E" task build demo ABC-122 >/dev/null) || fail "a second task build exited non-zero"
  # The stand-in claude logs its arguments: the two build sessions, in order.
  builds=$(grep -o -- '--session-id=[0-9a-f-]*' "$TMP/claude-calls.log" | sed 's/^--session-id=//' | tr '\n' ' ')
  # Another card's session, and a start in another harness.
  "$E" task new demo ABC-9 >/dev/null || fail "task new exited non-zero for another card"
  stub codex
  OCNUS_HARNESS=codex "$E" task new demo ABC-122 >/dev/null || fail "task new exited non-zero for another harness"
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
  j_is '.sessions | length' 3
  j_is '[.sessions[].phase] | join(" ")' 'write-up build build'
  j_is '[.sessions[].session] | join(" ") + " "' "$writeup $builds"
  j_is '[.sessions[] | keys == ["at", "phase", "session"]] | all' true
  j_is '[.sessions[].session] | unique | length' 3
  local at
  for at in $(j '.sessions[].at'); do
    [[ $at =~ $re ]] || fail "a session's time is not UTC in ISO form: $at"
  done
  [[ $writeup =~ $UUID4 ]] || fail "the write-up session is not the ID claude was given: $writeup"
  out=$("$E" task log demo ABC-9 --json) || fail "task log --json exited non-zero for another card"
  j_is '.sessions | length' 1; j_is '.sessions[0].phase' write-up
  out=$("$E" task log demo ABC-7 --json) || fail "task log --json exited non-zero for a card with no session"
  j_is '.sessions | tojson' '[]'
  # The list of cards and the plain log are as they were.
  out=$("$E" task log demo --json) || fail "task log --json with no card exited non-zero"
  j_is '[.cards[] | has("sessions")] | any' false
}

case_log_json_keeps_awkward_text() {
  demo
  IFS= read -r text <<'EOF'
It's "done" \ back\\slash, a `tick`, $HOME, <b>, café 日本語 and a 100% {brace}
EOF
  hand "step: define
status: done
next: plan
summary: $text" >/dev/null || fail "task handoff exited non-zero"
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
  [ "$(j '.steps[0].summary')" = "$text" ] || fail "the summary changed: $(j '.steps[0].summary')"
}

# A card can be written up more than once. The row that starts a run has no
# step before it, so it shows no time, however long ago the run before ended.
case_a_start_row_shows_no_time() {
  demo; make_store
  put 2026-01-01T10:00:00Z new done define
  put 2026-01-01T10:00:50Z define done plan
  put 2026-01-01T10:24:02Z new done define
  put 2026-01-01T10:24:48Z define done plan
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero"
  [ "$(printf '%s\n' "$out" | grep -Ec 'new +done, then define$')" = 2 ] || fail "a start row shows a time: $out"
  log_has 'define +done, then plan +46s$'
  out=$("$E" task log demo ABC-122 --json)
  j_is '.steps[2].took' ''; j_is '.steps[2].seconds' null; j_is '.steps[3].took' 46s
  j_is '.steps[2] | has("seconds")' true
  # Each step says which run it belongs to, and the view names the latest,
  # so a reader can show that one alone.
  j_is '.steps[0].run' 1; j_is '.steps[1].run' 1; j_is '.steps[2].run' 2; j_is '.steps[3].run' 2
  j_is .run 2
}

# `task start` records a start row. It shows as started, with no time, as a
# write-up's start does, but it begins no new run: the write-up's steps stay
# in the run beside the build's, and the build is timed from it.
case_a_task_start_row_keeps_the_run() {
  demo; make_store
  put 2026-01-01T10:00:00Z new done define
  put 2026-01-01T10:00:50Z define done plan
  put 2026-01-01T10:02:34Z plan done breakdown
  put 2026-01-01T10:05:00Z breakdown done start
  put 2026-01-01T11:00:00Z start done build
  out=$("$E" task log demo ABC-122 --json)
  j_is '.steps[3].next' start
  j_is '.steps[4].kind' start; j_is '.steps[4].label' started; j_is '.steps[4].seconds' null
  j_is '.steps[4].run' 1; j_is .run 1; j_is .state started
  out=$("$E" task log demo) || fail "task log exited non-zero"
  log_has '^ABC-122 +started +for '
  put 2026-01-01T11:20:00Z build done review
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero"
  log_has 'start +done, then build$'
  log_has 'build +done, then review +20m 00s$'
  log_has 'define +done, then plan +50s$'
  out=$("$E" task log demo ABC-122 --json)
  j_is '.steps[5].run' 1; j_is .run 1
}

# A hand-off recorded before the step after breakdown was called start keeps
# the name it was recorded with, and the log still reads a store that holds one.
case_an_old_setup_row_is_kept() {
  demo; make_store
  put 2026-01-01T10:02:34Z plan done breakdown
  put 2026-01-01T10:05:00Z breakdown done setup
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero on a store with an old setup row"
  log_has 'breakdown +done, then setup +2m 26s$'
  out=$("$E" task log demo) || fail "task log with no card exited non-zero"
  log_has '^ABC-122 +breakdown done, then setup +for '
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
  j_is '.steps[1].next' setup; j_is .state 'breakdown done, then setup'
  out=$("$E" task log demo --json) || fail "task log --json with no card exited non-zero"
  j_is '[.cards[] | select(.card == "ABC-122") | .next] | join(" ")' setup
  [ "$(q "select step || '|' || status || '|' || next from handoffs where card = 'ABC-122' order by id desc limit 1")" = 'breakdown|done|setup' ] ||
    fail "the old row was changed: $(q "select * from handoffs where card = 'ABC-122'")"
}

# --- the space's cards ------------------------------------------------------

# Three cards of demo, put in so that the order their first rows came in is
# not the order their latest rows came in. ABC-3 is still waiting on a
# question asked 125 seconds ago. The store is made by a hand-off for another
# space's card, which must not be listed.
three_cards() {
  space_made other
  printf 'step: define\nstatus: done\nnext: plan\nsummary: Another space entirely.\n' |
    "$E" task handoff other ABC-9 >/dev/null
  put_for ABC-2 2026-01-01T09:00:00Z new done define
  put_for ABC-1 2026-01-01T10:00:00Z new done define
  put_for ABC-1 2026-01-01T10:01:00Z define done plan
  put_for ABC-1 2026-01-01T10:05:00Z plan done breakdown
  put_for ABC-3 2026-01-01T10:30:00Z new done define
  put_for ABC-2 2026-01-01T11:00:00Z define failed
  q "insert into handoffs (at, space, card, step, status, question, options)
     values (strftime('%Y-%m-%dT%H:%M:%SZ', 'now', '-125 seconds'), 'demo', 'ABC-3', 'define', 'needs-human', 'Approve?', 'approve | change');"
}

case_log_lists_the_spaces_cards_newest_first() {
  demo; three_cards
  out=$("$E" task log demo) || fail "task log with no card exited non-zero"
  [ "$(printf '%s\n' "$out" | grep -Eo 'ABC-[0-9]+' | tr '\n' ' ')" = 'ABC-3 ABC-2 ABC-1 ' ] ||
    fail "not newest first by each card's latest row, or another space's card is shown: $out"
  # Where each stands, and for how long. A time of a day or more is in days.
  log_has '^ABC-3 +waiting on the human +for 2m [0-5][0-9]s, tokens not recorded$'
  log_has '^ABC-2 +define failed +for [0-9]+d [0-9]{2}h, tokens not recorded$'
  log_has '^ABC-1 +plan done, then breakdown +for [0-9]+d [0-9]{2}h, tokens not recorded$'
  text=$out

  out=$("$E" task log demo --json) || fail "task log --json with no card exited non-zero"
  [ "$(printf '%s\n' "$out" | wc -l | tr -d ' ')" = 1 ] || fail "not one line: $out"
  printf '%s' "$out" | jq -e . >/dev/null || fail "not JSON: $out"
  j_is .space demo; j_is '[.cards[].card] | join(" ")' 'ABC-3 ABC-2 ABC-1'
  j_is '.cards[0].state' 'waiting on the human'; j_is '.cards[0].status' needs-human
  grep -Eq '^waiting on the human for 2m [0-5][0-9]s$' <<<"$(j .cards[0].waiting)" || fail "wrong waiting line: $(j .cards[0].waiting)"
  j_is '.cards[1].state' 'define failed';        j_is '.cards[1].waiting' null
  j_is '.cards[1] | has("waiting")' true
  j_is '.cards[2].state' 'plan done, then breakdown'; j_is '.cards[2].next' breakdown
  j_is '.cards[2].step' plan
  j_is '.cards[2].at' 2026-01-01T10:05:00Z
  [ "$(j '.cards[2].seconds')" -gt 86400 ] 2>/dev/null || fail "ABC-1 has stood there for $(j '.cards[2].seconds') seconds"
  # How long, as the plain list words it. Each time is still running, so one
  # read is not compared with another's.
  grep -Eq '^2m [0-5][0-9]s$' <<<"$(j '.cards[0].for')" || fail "ABC-3 has stood there for '$(j '.cards[0].for')'"
  grep -Eq '^[0-9]+d [0-9]{2}h$' <<<"$(j '.cards[2].for')" || fail "ABC-1 has stood there for '$(j '.cards[2].for')'"
  # The plain list says where each card stands as the JSON does, and that
  # is what the card's own view says.
  local i card
  for i in 0 1 2; do
    card=$(j ".cards[$i].card")
    grep -Eq "^$card +$(j ".cards[$i].state") +for " <<<"$text" ||
      fail "the plain list does not say $card is '$(j ".cards[$i].state")': $text"
    [ "$("$E" task log demo "$card" --json | jq -r .state)" = "$(j ".cards[$i].state")" ] ||
      fail "$card's own view does not say '$(j ".cards[$i].state")'"
  done
}

case_log_list_with_nothing_recorded() {
  demo
  out=$("$E" task log demo) || fail "task log with no card exited non-zero with no store"
  case $out in *"No hand-offs recorded in 'demo'."*) ;; *) fail "does not say there are none: $out" ;; esac
  out=$("$E" task log demo --json) || fail "task log --json with no card exited non-zero with no store"
  none=$out
  j_is .space demo; j_is '.cards | type' array; j_is '.cards | length' 0
  # A store with only another space's cards looks the same to a reader.
  space_made other
  printf '%s\n' "$DONE_BLOCK" | "$E" task handoff other ABC-1 >/dev/null
  out=$("$E" task log demo) || fail "task log with no card exited non-zero"
  case $out in *"No hand-offs recorded in 'demo'."*) ;; *) fail "does not say there are none: $out" ;; esac
  out=$("$E" task log demo --json)
  [ "$(j -S .)" = "$(printf '%s' "$none" | jq -S .)" ] || fail "no store gives $none, an empty one gives $out"
}

# --- every space's cards at once --------------------------------------------

# A space's part of the JSON in $out, $1, with the space each card names
# left out, and with how long each card has stood where it is, which counts
# on while a case runs.
#   all_part <space>
all_part() {
  printf '%s' "$out" | jq -c --arg s "$1" '.spaces[] | select(.space == $s)
    | .cards |= map(del(.space, .for, .seconds, .waiting))'
}

# `task log --all` lists each space's cards that have hand-offs as `task log
# <space>` lists them, each card's line starting with its space, in the order
# `space ls` lists the spaces, and leaves out a space with none. With --json,
# each space's part is what `task log <space> --json` prints, with the space
# put first in each card, and a space with none is there too. With no
# hand-offs in any space it says so in one line, and with no space, as
# `space ls` does.
case_log_all_lists_every_space() {
  out=$("$E" task log --all) || fail "task log --all exited non-zero with no space"
  [ "$out" = 'No spaces yet. Make one with: ocnus space new <name>' ] || fail "with no space, it said: $out"
  out=$("$E" task log --all --json) || fail "task log --all --json exited non-zero with no space"
  [ "$out" = '{"spaces":[]}' ] || fail "with no space, the JSON is: $out"
  demo
  space_made quiet
  out=$("$E" task log --all) || fail "task log --all exited non-zero with nothing recorded"
  [ "$out" = 'No hand-offs recorded in any space.' ] || fail "with nothing recorded, it said: $out"
  # demo's ABC-1, ABC-2 and ABC-3, and other's ABC-9.
  three_cards
  local text want space one
  text=$("$E" task log --all) || fail "task log --all exited non-zero"
  want="$("$E" task log demo | sed -E 's/^ABC-/demo  ABC-/')

$("$E" task log other | sed -E 's/^ABC-/other  ABC-/')"
  [ "$(printf '%s\n' "$text" | untimed)" = "$(printf '%s\n' "$want" | untimed)" ] ||
    fail "did not list each space with hand-offs as task log lists it: $text"
  out=$text
  log_has '^demo  ABC-3 +waiting on the human +for 2m [0-5][0-9]s, tokens not recorded$'
  log_has '^other  ABC-9 +define done, then plan +for '
  case $text in *quiet*) fail "listed quiet, which has no hand-offs: $text" ;; esac

  out=$("$E" task log --all --json) || fail "task log --all --json exited non-zero"
  [ "$(printf '%s\n' "$out" | wc -l | tr -d ' ')" = 1 ] || fail "not one line: $out"
  j_is '[.spaces[].space] | join(" ")' 'demo other quiet'
  for space in demo other quiet; do
    one=$("$E" task log "$space" --json | jq -c '.cards |= map(del(.for, .seconds, .waiting))') ||
      fail "task log $space --json exited non-zero"
    [ "$(all_part "$space")" = "$one" ] || fail "$space's part is not what task log $space --json prints: $(all_part "$space")"
  done
  j_is '[.spaces[] | .space as $s | .cards[] | [.space == $s, keys_unsorted[0]]] | unique | tojson' '[[true,"space"]]'
  j_is '[.spaces[] | .space as $s | .cards[] | "\($s) \(.card)"] | join(", ")' 'demo ABC-3, demo ABC-2, demo ABC-1, other ABC-9'

  # --all takes the space's place, with no card, and --json alone after it.
  out=$("$E" task log --all ABC-1 2>&1) && fail "task log --all took a card"
  case $out in *'usage: ocnus task log <space> [<card>] [--json], or: ocnus task log --all [--json]'*) ;; *) fail "no usage for --all with a card: $out" ;; esac
  "$E" task log --all demo >/dev/null 2>&1 && fail "task log --all took a space"
  "$E" task log --all --yaml >/dev/null 2>&1 && fail "task log --all took --yaml"
  "$E" task log demo ABC-1 --all >/dev/null 2>&1 && fail "task log took --all with a space and a card"
}

# The spaces are read at once, with what herdr-core says of each card's
# agent, so that every space's cards take about as long as one space's, as
# the Dashboard's panels need to keep their times: with three spaces, and
# herdr-core taking a second over each answer, `task log --all` ends, with
# --json or without, in less than twice the time `task log` takes for one.
case_log_all_reads_the_spaces_at_once() {
  local name start one all form
  for name in alpha beta gamma; do
    space_made "$name"
    printf '%s\n' "$DONE_BLOCK" | "$E" task handoff "$name" ABC-1 >/dev/null || fail "could not record a hand-off in $name"
  done
  stub_core
  hc_waits 1
  start=$(now)
  "$E" task log alpha >/dev/null || fail "task log alpha exited non-zero"
  one=$(seconds_since "$start")
  grep -qx 'ls --json --label ocnus.space=alpha' "$TMP/hc-calls.log" 2>/dev/null ||
    fail "task log did not ask herdr-core about alpha's terminals: $(hc_calls)"
  for form in --all '--all --json'; do
    start=$(now)
    # shellcheck disable=SC2086
    out=$("$E" task log $form) || fail "task log $form exited non-zero"
    all=$(seconds_since "$start")
    case $form in
      --all) [ "$(printf '%s\n' "$out" | grep -c '^Cards in ')" = 3 ] || fail "did not list the three spaces: $out" ;;
      *) [ "$(printf '%s' "$out" | jq '[.spaces[] | select(.cards | length == 1)] | length')" = 3 ] || fail "did not list the three spaces: $out" ;;
    esac
    under_twice "$all" "$one" || fail "task log $form took ${all}s, and task log for one space ${one}s"
  done
}

# --- the agent on a card's step, as Herdr sees it ---------------------------

# What the label for an agent blocked with the kind $1 reads.
blocked_label() {
  case $1 in
    permission) echo 'agent waiting on a permission prompt' ;;
    question) echo 'agent asking a question in its tab' ;;
    auth) echo 'agent waiting for a sign-in' ;;
    *) echo 'agent waiting on you in its tab' ;;
  esac
}

# The log on stdin, with how long each card has stood where it is
# left out, since that counts on while a case runs. In the list the card's
# total follows the time.
untimed() { sed -E 's/ for [0-9][0-9dhms ]*(, |$)/ for (time)\1/'; }
# The JSON in $out with the agent left out, sorted, and the times of its
# Trace, which count on to now while the card's step is under way.
no_agent() { printf '%s' "$out" | jq -cS "del(.agent) | $TRACE_UNTIMED"; }

# When hc says the card's agent is blocked, the log says so in place of where
# the card stands, naming what it is waiting on, and the card's own log ends
# with it. The card's own state keeps its meaning, so a reader can tell the
# two apart.
case_log_shows_a_blocked_agent() {
  planning
  stub_hc_status
  herdr_tabs ABC-122:t1 1:t5
  local kind label
  for kind in permission question auth ''; do
    hc_term t1 blocked "$kind"
    label=$(blocked_label "$kind")
    rm -f "$TMP/hc-calls.log"
    out=$("$E" task log demo) || fail "task log exited non-zero"
    log_has "^ABC-122 +$label +for 2m [0-5][0-9]s, tokens not recorded$"
    out=$("$E" task log demo --json) || fail "task log --json exited non-zero"
    j_is "$CARD | .agent.state" blocked
    j_is "$CARD | .agent.kind" "${kind:-null}"
    j_is "$CARD | .agent.label" "$label"
    j_is "$CARD | .agent.tab" ABC-122
    j_is "$CARD | .state" 'define done, then plan'
    grep -Eq '^2m [0-5][0-9]s$' <<<"$(j "$CARD | .agent.for")" || fail "the agent has been blocked for '$(j "$CARD | .agent.for")'"
    [ "$(j "$CARD | .agent.seconds")" -ge 125 ] 2>/dev/null || fail "the agent has been blocked for $(j "$CARD | .agent.seconds") seconds"
    out=$("$E" task log demo ABC-122) || fail "task log for the card exited non-zero"
    grep -Eq "^    now: $label, for 2m [0-5][0-9]s$" <<<"$(tail -n 1 <<<"$out")" ||
      fail "the card's log does not end with what its agent is doing: $out"
    log_has 'define +done, then plan +50s$'
    out=$("$E" task log demo ABC-122 --json) || fail "task log --json for the card exited non-zero"
    j_is .agent.state blocked; j_is .agent.kind "${kind:-null}"; j_is .agent.label "$label"
    j_is .state 'define done, then plan'
    # Only the card's own tab, in its space, is asked about, besides
    # herdr-core's lists of the space's terminals and of every terminal, by
    # name, for a `task close` that waits.
    [ -z "$(hc_calls | grep -v '^get t1 --json$' | grep -vxF 'ls --json --label ocnus.space=demo' | grep -vxF 'ls --json')" ] ||
      fail "asked hc about another terminal: $(hc_calls)"
  done
}

# An agent that hit an error shows too, and both show for a card waiting on
# the human, whose log ends with it after the wait. With no error kept beside
# its turn file it is plain "agent hit an error". With one kept, from the
# terminal hc says is in error, it is named: while ocnus's watch has a retry
# of it to come the agent is retrying, with the retry that is next out of 3
# and when it falls due; once the 3 retries are made it is in error with
# the retries made; and an error that is never retried, or of a type ocnus
# does not know, is in error at once, named. One kept from another terminal
# is not the agent's, which stays plain. In a space whose retries are off,
# a server error the watch would otherwise retry is plain too, in error at
# once. Before this change every one was plain "agent hit an error".
case_log_shows_an_agent_that_hit_an_error() {
  planning
  stub_hc_status
  herdr_tabs ABC-122:t1
  hc_term t1 error
  out=$("$E" task log demo) || fail "task log exited non-zero"
  log_has '^ABC-122 +agent hit an error +for 2m [0-5][0-9]s, tokens not recorded$'
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
  j_is .agent.state error; j_is .agent.kind null; j_is .agent.label 'agent hit an error'
  # <what> | <type> | <seconds since the error> | <retries made> | <terminal> | <state> | <label, as a pattern>
  local what type ago made term state label
  while IFS='|' read -r what type ago made term state label; do
    rm -f "$(turn_file demo ABC-122 write-up)".*
    turn_error ABC-122 write-up "$type" "$term" "$ago"
    [ "$made" = 0 ] || turn_retries ABC-122 write-up "$made" 5
    out=$("$E" task log demo) || { fail "$what: task log exited non-zero"; continue; }
    grep -Eq "^ABC-122 +$label +for 2m [0-5][0-9]s, tokens not recorded\$" <<<"$out" ||
      fail "$what: the log has no line like '$label': $out"
    out=$("$E" task log demo ABC-122 --json) || { fail "$what: task log --json exited non-zero"; continue; }
    [ "$(j .agent.state)" = "$state" ] || fail "$what: the agent's state is '$(j .agent.state)', not '$state'"
    grep -Eq "^$label\$" <<<"$(j .agent.label)" || fail "$what: the agent's label is '$(j .agent.label)', not like '$label'"
  done <<'ROWS'
a server error, no retry made|server_error|10|0|t1|retrying|agent hit an error: a server error, retry 1 of 3 in [0-5][0-9]s
a rate limit, 1 retry made|rate_limit|10|1|t1|retrying|agent hit an error: a rate limit, retry 2 of 3 in 4m [0-5][0-9]s
an overloaded API, its retry due|overloaded|70|0|t1|retrying|agent hit an error: an overloaded API, retry 1 of 3 due now
a server error, 3 retries made|server_error|10|3|t1|error|agent hit an error: a server error, retried 3 times
a failed sign-in|authentication_failed|10|0|t1|error|agent hit an error: a failed sign-in
billing|billing_error|10|0|t1|error|agent hit an error: billing
an account on hold|account_on_hold|10|0|t1|error|agent hit an error: an account on hold
an organisation not allowed|oauth_org_not_allowed|10|0|t1|error|agent hit an error: an organisation not allowed
a bad request|invalid_request|10|0|t1|error|agent hit an error: a bad request
a model not found|model_not_found|10|0|t1|error|agent hit an error: a model not found
verification required|verification_required|10|0|t1|error|agent hit an error: verification required
cloud credentials|cloud_credential_error|10|0|t1|error|agent hit an error: cloud credentials
a type ocnus does not know|some_new_error|10|0|t1|error|agent hit an error: some_new_error
a server error from another terminal|server_error|10|0|t2|error|agent hit an error
ROWS
  rm -f "$(turn_file demo ABC-122 write-up)".*
  printf 'off\n' > "$P/demo/retry"
  turn_error ABC-122 write-up server_error t1 10
  out=$("$E" task log demo ABC-122 --json) || fail "with the retries off, task log --json exited non-zero"
  j_is .agent.state error; j_is .agent.kind null; j_is .agent.label 'agent hit an error'
  rm -rf "$HOME/.config/ocnus/turns" "$P/demo/retry"
  put 2026-01-01T10:02:00Z plan needs-human
  for state in error blocked; do
    hc_term t1 "$state" question
    out=$("$E" task log demo ABC-122) || fail "task log exited non-zero"
    log_has '^    waiting on the human for '
    label='agent hit an error'
    [ "$state" = error ] || label=$(blocked_label question)
    grep -Eq "^    now: $label, for 2m [0-5][0-9]s$" <<<"$(tail -n 1 <<<"$out")" ||
      fail "the log of a card waiting on the human does not end with its agent: $out"
    out=$("$E" task log demo --json)
    j_is "$CARD | .state" 'waiting on the human'; j_is "$CARD | .agent.state" "$state"
  done
}

# While a step is under way, an agent whose turn has ended without a hand-off
# has stopped: hc says done, or idle once someone has looked.
case_log_shows_an_agent_that_stopped() {
  planning
  stub_hc_status
  herdr_tabs ABC-122:t1
  for state in done idle; do
    hc_term t1 "$state"
    out=$("$E" task log demo) || fail "task log exited non-zero"
    log_has '^ABC-122 +agent stopped without handing off +for 2m [0-5][0-9]s, tokens not recorded$'
    out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
    j_is .agent.state stopped; j_is .agent.kind null; j_is .agent.tab ABC-122
    j_is .agent.label 'agent stopped without handing off'
  done
  # A working agent is where it should be, and the card shows as today.
  hc_term t1 working
  out=$("$E" task log demo) || fail "task log exited non-zero"
  log_has '^ABC-122 +define done, then plan +for '
  out=$("$E" task log demo ABC-122 --json); j_is .agent null; j_is 'has("agent")' true
  # So does an answer, which the agent goes on from.
  put 2026-01-01T10:02:00Z plan needs-human
  put 2026-01-01T10:04:00Z plan answered '' approve
  hc_term t1 done
  out=$("$E" task log demo ABC-122 --json); j_is .agent.state stopped
}

# While a step is under way, an agent hc says is working whose own turn has
# ended, after the card's latest hand-off, while a subagent it started from
# that terminal runs on in the background, is delegating: the log says
# which subagent runs, in place of where the card stands, for as long as it
# has run, and the card's own log ends with it. Once its turn goes on, the
# card shows as today. Before this change it showed as today all through.
case_log_shows_an_agent_that_waits_on_its_subagent() {
  reviewing
  sub_turn build stop t1 30
  sub_runs build a1b2 ocnus-defects t1 180
  out=$("$E" task log demo) || fail "task log exited non-zero"
  log_has '^ABC-122 +running ocnus-defects +for 3m [0-5][0-9]s, tokens not recorded$'
  out=$("$E" task log demo --json) || fail "task log --json exited non-zero"
  j_is "$CARD | .agent.state" delegating; j_is "$CARD | .agent.kind" null
  j_is "$CARD | .agent.label" 'running ocnus-defects'; j_is "$CARD | .agent.tab" abc-122-fix-it
  j_is "$CARD | .agent.pulls | length" 0
  j_is "$CARD | .state" 'build done, then review'
  [ "$(j "$CARD | .agent.seconds")" -ge 180 ] 2>/dev/null || fail "the subagent has run for $(j "$CARD | .agent.seconds") seconds"
  out=$("$E" task log demo ABC-122) || fail "task log for the card exited non-zero"
  grep -Eq '^    now: running ocnus-defects, for 3m [0-5][0-9]s$' <<<"$(tail -n 1 <<<"$out")" ||
    fail "the card's log does not end with the subagent its agent waits on: $out"
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json for the card exited non-zero"
  j_is .agent.state delegating; j_is .agent.label 'running ocnus-defects'
  # The agent's turn goes on, as when the subagent's result starts one.
  sub_turn build go t1
  out=$("$E" task log demo) || fail "task log exited non-zero"
  log_has '^ABC-122 +build done, then review +for '
  out=$("$E" task log demo ABC-122 --json); j_is .agent null
}

# With several subagents running, the label names each type once, in the
# order they started, with how many run of a type that runs more than once,
# and the time counts from the first of them. A record written from another
# terminal, or that is not a type and a time, is left out.
case_log_names_each_subagent_an_agent_waits_on() {
  reviewing
  sub_turn build stop t1 10
  sub_runs build a1 ocnus-defects t1 120
  sub_runs build a2 general-purpose t1 300
  sub_runs build a3 ocnus-defects t1 30
  sub_runs build a4 Explore t2 900
  printf 'ocnus-verifier soon t1\n' > "$(subs_dir build)/agent.a5"
  out=$("$E" task log demo --json) || fail "task log --json exited non-zero"
  j_is "$CARD | .agent.state" delegating
  j_is "$CARD | .agent.label" 'running general-purpose, ocnus-defects ×2'
  grep -Eq '^5m [0-5][0-9]s$' <<<"$(j "$CARD | .agent.for")" ||
    fail "the time does not count from the first subagent to start: $(j "$CARD | .agent.for")"
  out=$("$E" task log demo) || fail "task log exited non-zero"
  log_has '^ABC-122 +running general-purpose, ocnus-defects ×2 +for 5m [0-5][0-9]s, tokens not recorded$'
}

# An agent whose question the human dismissed, with Something else / dismiss
# in Needs you (ASK_DISMISS, in asks.sh), records that as its answer and then
# waits for them in its chat, its turn over. So with that answer the latest
# hand-off, an agent idle or done has the state dismissed, not stopped, and
# its label says why it waits, in the plain list, in the JSON and on the
# card's own now: line. The answer counts in any case and with spaces around
# it. A working agent has none, as once the human types; a closed tab is an
# agent not running, as for any step under way; and any other answer, or a
# later hand-off, is as it was. Before this change it showed as stopped.
case_log_shows_an_agent_whose_question_was_dismissed() {
  planning
  stub_hc_status
  herdr_tabs ABC-122:t1
  put 2026-01-01T10:02:00Z plan needs-human
  put 2026-01-01T10:04:00Z plan answered '' 'Something else / dismiss'
  local state label='question dismissed: waiting on you in its chat'
  for state in done idle; do
    hc_term t1 "$state"
    out=$("$E" task log demo) || fail "task log exited non-zero"
    log_has "^ABC-122 +$label +for 2m [0-5][0-9]s, tokens not recorded\$"
    out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
    j_is .agent.state dismissed; j_is .agent.kind null; j_is .agent.tab ABC-122; j_is .agent.label "$label"
    out=$("$E" task log demo ABC-122) || fail "the card's task log exited non-zero"
    grep -Eq "^    now: $label, for 2m [0-5][0-9]s\$" <<<"$(tail -n 1 <<<"$out")" ||
      fail "the card's log does not end with now: and its label: $out"
  done
  put 2026-01-01T10:05:00Z plan needs-human
  put 2026-01-01T10:06:00Z plan answered '' '  something ELSE / Dismiss '
  out=$("$E" task log demo ABC-122 --json); j_is .agent.state dismissed
  hc_term t1 working
  out=$("$E" task log demo ABC-122 --json); j_is .agent null
  herdr_tabs 1:t5
  out=$("$E" task log demo ABC-122 --json); j_is .agent.state 'not running'
  herdr_tabs ABC-122:t1
  hc_term t1 idle
  for state in 'Something else' 'Something else / dismiss, then show them'; do
    put 2026-01-01T10:07:00Z plan answered '' "$state"
    out=$("$E" task log demo ABC-122 --json); j_is .agent.state stopped
  done
  put 2026-01-01T10:08:00Z plan answered '' 'Something else / dismiss'
  put 2026-01-01T10:09:00Z plan done breakdown
  out=$("$E" task log demo ABC-122 --json); j_is .agent.state stopped
}

# Once the first of the subagents an agent waits on has run for 30 minutes,
# the agent is overdue: the log says what holds the card, the subagent's
# type and that it has run for over 30 minutes, in place of where the card
# stands, for as long as it has run, and the card's own log ends with it.
# Before this change it said `running ocnus-defects` for as long as the
# subagent ran.
case_log_shows_an_agent_whose_subagent_has_run_30_minutes() {
  reviewing
  sub_turn build stop t1 30
  sub_runs build a1b2 ocnus-defects t1 1860
  out=$("$E" task log demo) || fail "task log exited non-zero"
  log_has '^ABC-122 +subagent running for over 30 minutes: ocnus-defects +for 31m [0-5][0-9]s, tokens not recorded$'
  out=$("$E" task log demo --json) || fail "task log --json exited non-zero"
  j_is "$CARD | .agent.state" overdue; j_is "$CARD | .agent.kind" null
  j_is "$CARD | .agent.label" 'subagent running for over 30 minutes: ocnus-defects'
  j_is "$CARD | .agent.tab" abc-122-fix-it; j_is "$CARD | .agent.pulls | length" 0
  [ "$(j "$CARD | .agent.seconds")" -ge 1860 ] 2>/dev/null || fail "the subagent has run for $(j "$CARD | .agent.seconds") seconds"
  out=$("$E" task log demo ABC-122) || fail "task log for the card exited non-zero"
  grep -Eq '^    now: subagent running for over 30 minutes: ocnus-defects, for 31m [0-5][0-9]s$' <<<"$(tail -n 1 <<<"$out")" ||
    fail "the card's log does not end with the subagent that holds it: $out"
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json for the card exited non-zero"
  j_is .agent.state overdue
}

# The file $1 was last written $2 seconds before now.
#   written_ago <file> <seconds ago>
written_ago() { perl -e 'utime $ARGV[0], $ARGV[0], $ARGV[1] or exit 1' "$(($(date +%s) - $2))" "$1" || fail "could not date $1"; }

# An agent hc says is working, on a step under way, is hung once its turn
# file says go from its terminal, no tool of its runs, as the .tools file
# beside it counts them, no subagent from its terminal runs, its command
# line carries the turn hooks that mark a batch of tool calls that has
# resolved, and for 10 minutes there has been no turn mark, no .tools line,
# no change of hc's status and no write to its session's transcript. While
# ocnus's watch has a try of it to come, the agent is retrying, not hung:
# the log says `agent looks hung`, the try that is next out of 3 and when
# it falls due, as `agent looks hung, retry 1 of 3 due now`, in place of
# where the card stands, timed from its last sign of work, in the plain
# list, in --json and on the card's own now: line. So it does with a try
# made 5 seconds ago, retry 2 of 3 next. Once the 3 tries are made it is
# hung, with the tries made, and so it is with the space's retries off,
# with the plain label. A tool another terminal left open does not hold it
# off, nor does a call 30 minutes ago with no end, as a denied call has,
# once a batch of its terminal's has resolved since. Each row with no
# state changes one thing from the hung one: the same at 9 minutes, a tool
# called 30 minutes ago that has not ended, as a foreground command or test
# run, the same with a batch of another terminal's since, a subagent from
# its terminal, its turn file at stop while hc says working, as when the
# agent ended its turn to wait for a background command, its transcript
# written 2 minutes ago, hc's status changed 2 minutes ago, and a command
# line without the hook that marks a batch, as an agent started before it
# was given one has. Before this change a hung agent was hung, and its card
# Stuck, while a try of it was to come.
case_log_tells_a_hung_agent_from_a_busy_one() {
  reviewing
  local session=0b1c2d3e-0000-4000-8000-000000000001 log row state label due='agent looks hung, retry 1 of 3 due now'
  session_at ABC-122 build "$session" 2026-01-01T10:00:00Z
  log=$HOME/.claude/projects/-demo-tasks-abc-122-fix-it/$session.jsonl
  mkdir -p "${log%/*}"
  # <what>|<state, or none>|<label, as a pattern>
  for row in "quiet for 11 minutes|retrying|$due" "another terminal's tool open|retrying|$due" \
      "a denied call, then its batch|retrying|$due" \
      'a try made 5 seconds ago|retrying|agent looks hung, retry 2 of 3 in 4m [0-5][0-9]s' \
      'its 3 tries made|hung|agent looks hung, retried 3 times' 'retries off in the space|hung|agent looks hung' \
      'quiet for 9 minutes||' 'a tool called 30 minutes ago, not ended||' "the same, then another terminal's batch||" \
      'a subagent from its terminal||' 'its turn ended, hc says working||' 'its transcript written 2 minutes ago||' \
      "hc's status changed 2 minutes ago||" 'no hook for a batch that has resolved||'; do
    label=${row##*|} row=${row%|*}
    state=${row#*|} row=${row%|*}
    rm -rf "$HOME/.config/ocnus/turns" "$(subs_dir build)" "$P/demo/retry"
    hc_term t1 working '' claude:ABC-122:build 660
    turn_at ABC-122 build go t1 690
    turn_tools ABC-122 build pre 700 t1 post 660 t1
    printf '{}\n' > "$log"
    written_ago "$log" 680
    case $row in
      "another terminal's tool open") turn_tools ABC-122 build pre 1800 t2 pre 700 t1 post 660 t1 ;;
      'a denied call, then its batch') turn_tools ABC-122 build pre 1800 t1 batch 1790 t1 pre 700 t1 post 660 t1 ;;
      'a try made 5 seconds ago') turn_retries ABC-122 build 1 5 ;;
      'its 3 tries made') turn_retries ABC-122 build 3 5 ;;
      'retries off in the space') printf 'off\n' > "$P/demo/retry" ;;
      "the same, then another terminal's batch") turn_tools ABC-122 build pre 1800 t1 batch 1790 t2 pre 700 t1 post 660 t1 ;;
      'quiet for 9 minutes')
        hc_term t1 working '' claude:ABC-122:build 540
        turn_at ABC-122 build go t1 570
        turn_tools ABC-122 build pre 580 t1 post 540 t1
        written_ago "$log" 560
        ;;
      'a tool called 30 minutes ago, not ended') turn_tools ABC-122 build pre 1800 t1 pre 700 t1 post 660 t1 ;;
      'a subagent from its terminal') sub_runs build a1 general-purpose t1 1200 ;;
      'its turn ended, hc says working') turn_at ABC-122 build stop t1 690 ;;
      'its transcript written 2 minutes ago') written_ago "$log" 120 ;;
      "hc's status changed 2 minutes ago") hc_term t1 working '' claude:ABC-122:build 120 ;;
      'no hook for a batch that has resolved') hc_term t1 working '' agent 660 ;;
    esac
    out=$("$E" task log demo --json) || fail "$row: task log --json exited non-zero"
    if [ -z "$state" ]; then
      [ "$(j "$CARD | .agent")" = null ] || fail "$row: the agent is $(j "$CARD | .agent"), not null"
      continue
    fi
    [ "$(j "$CARD | .agent.state")" = "$state" ] || { fail "$row: the agent is $(j "$CARD | .agent"), not $state"; continue; }
    j_is "$CARD | .agent.kind" null
    grep -Eq "^$label\$" <<<"$(j "$CARD | .agent.label")" ||
      fail "$row: the agent's label is '$(j "$CARD | .agent.label")', not like '$label'"
    j_is "$CARD | .agent.tab" abc-122-fix-it; j_is "$CARD | .agent.pulls | length" 0
    [ "$(j "$CARD | .agent.seconds")" -ge 660 ] && [ "$(j "$CARD | .agent.seconds")" -lt 690 ] 2>/dev/null ||
      fail "$row: timed $(j "$CARD | .agent.seconds") seconds, not from its last sign of work"
    out=$("$E" task log demo) || fail "$row: task log exited non-zero"
    log_has "^ABC-122 +$label +for 11m [0-5][0-9]s, tokens not recorded\$"
    out=$("$E" task log demo ABC-122) || fail "$row: the card's task log exited non-zero"
    grep -Eq "^    now: $label, for 11m [0-5][0-9]s\$" <<<"$(tail -n 1 <<<"$out")" ||
      fail "$row: the card's log does not end with now: and its label: $out"
    out=$("$E" task log demo ABC-122 --json) || fail "$row: task log --json for the card exited non-zero"
    j_is .agent.state "$state"
  done
}

# A card still waiting on its agent's question, whose tab has read as
# working for 10 minutes since the agent asked, is busy, whatever keeps it
# so, as when the turn that asked never ends: the log says so in place of
# where the card stands, counting from the question rather than from when
# hc says the status last changed, before it. So does a card whose pull
# requests wait on the human, whatever ocnus's watch saw.
case_log_shows_an_agent_still_working_since_it_asked() {
  planning
  stub_hc_status
  herdr_tabs ABC-122:t1
  hc_term t1 working '' agent 900
  asks_at 2026-01-01T10:02:00Z plan 'this | that'
  latest_ago 660
  local label='agent still working since it asked'
  out=$("$E" task log demo) || fail "task log exited non-zero"
  log_has "^ABC-122 +$label +for 11m [0-5][0-9]s, tokens not recorded$"
  out=$("$E" task log demo --json) || fail "task log --json exited non-zero"
  j_is "$CARD | .agent.state" busy
  j_is "$CARD | .state" 'waiting on the human'
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json for the card exited non-zero"
  j_is .agent.state busy; j_is .agent.kind null; j_is .agent.tab ABC-122
  j_is .agent.label "$label"; j_is .agent.pulls '[]'
  [ "$(j .agent.seconds)" -ge 660 ] 2>/dev/null || fail "busy for $(j .agent.seconds) seconds, not since the question"
  out=$("$E" task log demo ABC-122) || fail "task log for the card exited non-zero"
  grep -Eq "^    now: $label, for 11m [0-5][0-9]s$" <<<"$(tail -n 1 <<<"$out")" ||
    fail "the card's log does not end with its busy agent: $out"
  # A turn that started after the question, and has read as working for 10
  # minutes since.
  latest_ago 1800
  hc_term t1 working '' agent 720
  out=$("$E" task log demo ABC-122 --json); j_is .agent.state busy
  # Blocked or an error still shows as itself.
  hc_term t1 blocked permission
  out=$("$E" task log demo ABC-122 --json); j_is .agent.state blocked
  hc_term t1 error
  out=$("$E" task log demo ABC-122 --json); j_is .agent.state error
  # Pull requests that wait on the human, with the watch saying they are
  # ready: the agent still working since it asked comes first.
  q 'delete from handoffs'
  put 2026-01-01T11:00:00Z start done build
  put 2026-01-01T11:20:00Z build done review
  put 2026-01-01T11:25:00Z review done pr
  put 2026-01-01T11:26:30Z pr needs-human
  stub_core
  merges_alive 10
  merges_file demo ABC-122 10 ready
  pr_tab working '' agent 900
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json for the card exited non-zero"
  j_is .agent.state busy; j_is .agent.tab abc-122-fix-it
}

# Under 10 minutes after its agent asked, or once the card no longer waits on
# its question, a card whose tab reads as working shows as it does today. So
# does one whose tab has read as working for under 10 minutes, however long
# ago the question was: a turn that started since, as when `task answer`
# types the answer in before the agent records it.
case_log_shows_an_agent_working_under_10_minutes_since_it_asked_as_today() {
  planning
  stub_hc_status
  herdr_tabs ABC-122:t1
  hc_term t1 working '' agent 900
  asks_at 2026-01-01T10:02:00Z plan 'this | that'
  latest_ago 540
  out=$("$E" task log demo) || fail "task log exited non-zero"
  log_has '^ABC-122 +waiting on the human +for 9m [0-5][0-9]s, tokens not recorded$'
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
  j_is .agent null; j_is 'has("agent")' true
  out=$("$E" task log demo ABC-122) || fail "task log for the card exited non-zero"
  case $out in *'now:'*) fail "under 10 minutes, the card's log says what its agent is doing: $out" ;; esac
  # A turn that started 2 minutes ago, 30 minutes after the question.
  latest_ago 1920
  hc_term t1 working
  out=$("$E" task log demo) || fail "task log exited non-zero"
  log_has '^ABC-122 +waiting on the human +for 32m [0-5][0-9]s, tokens not recorded$'
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
  j_is .agent null
  out=$("$E" task log demo ABC-122) || fail "task log for the card exited non-zero"
  case $out in *'now:'*) fail "a turn under 10 minutes old, the card's log says what its agent is doing: $out" ;; esac
  # Answered, 11 minutes after the question, with the agent at work on it
  # since before it.
  hc_term t1 working '' agent 900
  latest_ago 660
  put 2026-01-01T10:03:00Z plan answered '' this
  latest_ago 60
  out=$("$E" task log demo) || fail "task log exited non-zero"
  case $out in *'still working since it asked'*) fail "an answered card is busy: $out" ;; esac
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
  j_is .agent null
  out=$("$E" task log demo ABC-122) || fail "task log for the card exited non-zero"
  case $out in *'now:'*) fail "an answered card's log says what its agent is doing: $out" ;; esac
}

# A card still waiting on its agent's question, whose tab hc has read as
# working for 15 minutes, as a background shell its session started keeps
# it, but whose agent has ended its turn since the question, as the turn
# file of its write-up phase says for t1 (turns.sh): its agent is idle, not
# busy, so the log shows the card waiting on the human, as with an agent
# idle in its tab, and its row has Close. A stop older than the question, or
# written from another terminal, is a turn that goes on, which still shows
# as busy. Before this change it showed as an agent still working since it
# asked for as long as the shell ran.
case_log_reads_an_agent_whose_turn_has_ended_as_idle() {
  planning
  stub_hc_status
  herdr_tabs ABC-122:t1
  hc_term t1 working '' agent 900
  asks_at 2026-01-01T10:02:00Z plan 'this | that'
  latest_ago 660
  local f=$HOME/.config/ocnus/turns/demo/ABC-122.write-up
  mkdir -p "${f%/*}"
  printf 'stop %s t1\n' "$(($(date +%s) - 600))" > "$f"
  out=$("$E" task log demo) || fail "task log exited non-zero"
  log_has '^ABC-122 +waiting on the human +for 11m [0-5][0-9]s, tokens not recorded$'
  out=$("$E" task log demo --json) || fail "task log --json exited non-zero"
  j_is "$CARD | .agent" null
  j_is "$CARD | .close" true
  out=$("$E" task log demo ABC-122) || fail "task log for the card exited non-zero"
  case $out in *'now:'*) fail "the card's log says what its idle agent is doing: $out" ;; esac
  printf 'stop %s t1\n' "$(($(date +%s) - 700))" > "$f"
  out=$("$E" task log demo ABC-122 --json); j_is .agent.state busy
  printf 'stop %s t2\n' "$(($(date +%s) - 600))" > "$f"
  out=$("$E" task log demo ABC-122 --json); j_is .agent.state busy
  # A step under way is read as hc says, as for an agent that ended its turn
  # to wait for a command it started in the background, which Claude Code
  # begins its next turn on once it ends: it has not stopped without handing
  # off, and its row has no Close.
  put 2026-01-01T10:04:00Z plan answered '' this
  latest_ago 300
  printf 'stop %s t1\n' "$(($(date +%s) - 60))" > "$f"
  out=$("$E" task log demo --json) || fail "task log --json exited non-zero with a step under way"
  j_is "$CARD | .agent" null
  j_is "$CARD | .close" false
  # The pr step's wait for the pull request below parks the card as a
  # question does, so an agent whose turn has ended since is idle there too.
  q 'delete from handoffs'
  put 2026-01-01T11:00:00Z start done build
  put 2026-01-01T11:26:30Z pr waiting
  latest_ago 660
  herdr_tabs abc-122-fix-it:t2
  hc_term t2 working '' agent 900
  f=$HOME/.config/ocnus/turns/demo/ABC-122.build
  printf 'stop %s t2\n' "$(($(date +%s) - 600))" > "$f"
  out=$("$E" task log demo --json) || fail "task log --json exited non-zero with the pr step waiting"
  j_is "$CARD | .close" true
  printf 'stop %s t2\n' "$(($(date +%s) - 700))" > "$f"
  out=$("$E" task log demo --json); j_is "$CARD | .close" false
}

# The card's own write-up claude in t1, which reports no status to hc, its
# command line carrying the card's turn hooks (turns.sh). While the card
# waits on its agent's question, a stop from t1 since then is rest, as for
# an agent hc says is working: the card waits on the human, with Close. With
# a step under way, a stop is not rest, as main reads it for such an agent,
# since its agent may have ended its turn to wait for a command it started in
# the background: not stopped without handing off, and no Close, but an
# agent that can't be read, as for any program that reports no status. A
# start, a session that has taken no prompt since it began, is rest whatever
# the step, so that card has stopped without handing off.
# Before round 4 of LAB-515 a stop with a step under way read as stopped.
case_log_reads_an_agent_at_rest_that_reports_no_status_by_the_step() {
  planning
  stub_hc_status
  herdr_tabs ABC-122:t1
  hc_term t1 none '' claude:ABC-122:write-up
  asks_at 2026-01-01T10:02:00Z plan 'this | that'
  latest_ago 660
  turn_at ABC-122 write-up stop t1 600
  out=$("$E" task log demo --json) || fail "task log --json exited non-zero with the card asking"
  j_is "$CARD | .agent" null
  j_is "$CARD | .close" true
  put 2026-01-01T10:04:00Z plan answered '' this
  latest_ago 300
  turn_at ABC-122 write-up stop t1 60
  out=$("$E" task log demo --json) || fail "task log --json exited non-zero with a step under way"
  j_is "$CARD | .agent.state" unread
  j_is "$CARD | .close" false
  turn_at ABC-122 write-up start t1 60
  out=$("$E" task log demo --json) || fail "task log --json exited non-zero with a start"
  j_is "$CARD | .agent.state" stopped
}

# Once the work has started, the card's agent is the build phase's, in the
# tab named after the task's folder. The write-up phase's tab is not looked at.
case_log_looks_at_the_tab_of_the_step_under_way() {
  demo; make_store
  put 2026-01-01T10:02:34Z plan done breakdown
  put 2026-01-01T10:05:00Z breakdown done start
  put 2026-01-01T11:00:00Z start done build
  stub_hc_status
  herdr_tabs ABC-122:t1 abc-122-fix-it:t2
  hc_term t1 done
  hc_term t2 done
  out=$("$E" task log demo) || fail "task log exited non-zero"
  log_has '^ABC-122 +agent stopped without handing off +for 2m [0-5][0-9]s, tokens not recorded$'
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
  j_is .agent.state stopped; j_is .agent.tab abc-122-fix-it
  [ -z "$(hc_calls | grep -v '^get t2 --json$' | grep -vxF 'ls --json --label ocnus.space=demo' | grep -vxF 'ls --json')" ] ||
    fail "asked hc about a terminal other than the task's: $(hc_calls)"
  # The task's tab is not taken for another card's whose ID it starts with.
  put_for ABC-12 2026-01-01T11:00:00Z start done build
  out=$("$E" task log demo --json)
  j_is '.cards[] | select(.card == "ABC-12") | .agent.state' 'not running'
  j_is '.cards[] | select(.card == "ABC-12") | .agent.tab' null
  # The review step and the pr step are the build phase's too.
  put 2026-01-01T11:20:00Z build done review
  hc_term t2 idle
  out=$("$E" task log demo ABC-122 --json); j_is .agent.state stopped; j_is .agent.tab abc-122-fix-it
  put 2026-01-01T11:25:00Z review done pr
  out=$("$E" task log demo ABC-122 --json); j_is .agent.state stopped
}

# While a step is under way, an agent whose tab is closed, has exited or never
# started is not running, for as long as the hand-off before it.
case_log_shows_an_agent_that_is_not_running() {
  planning
  stub_hc_status
  herdr_tabs 1:t5
  out=$("$E" task log demo) || fail "task log exited non-zero"
  log_has '^ABC-122 +agent not running +for [0-9]+d [0-9]{2}h, tokens not recorded$'
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
  j_is .agent.state 'not running'; j_is .agent.tab null; j_is .agent.kind null
  j_is .agent.label 'agent not running'
  grep -Eq '^[0-9]+d [0-9]{2}h$' <<<"$(j .agent.for)" || fail "not running for '$(j .agent.for)'"
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero"
  grep -Eq '^    now: agent not running, for [0-9]+d [0-9]{2}h$' <<<"$(tail -n 1 <<<"$out")" ||
    fail "the card's log does not end with its agent: $out"
  # The tab is open, but its shell is in the foreground with no status: the
  # agent has exited, or never started.
  herdr_tabs ABC-122:t1
  hc_term t1 none '' shell
  out=$("$E" task log demo ABC-122 --json)
  j_is .agent.state 'not running'; j_is .agent.tab ABC-122
  # A tab with no terminal in it.
  herdr_tabs ABC-122:
  out=$("$E" task log demo ABC-122 --json); j_is .agent.state 'not running'
  # Something other than its shell is running there but reports no status, as
  # an agent that never reported does: what it is doing is not known, so its
  # agent can't be read, and the log says what the human can do.
  local going="agent can't be read: look in its tab, or end what runs there, then run: ocnus task resume demo ABC-122"
  local asked="agent can't be read: answer it in its tab, or end what runs there so ocnus can resume it with your answer"
  herdr_tabs ABC-122:t1
  hc_term t1 none
  out=$("$E" task log demo ABC-122 --json)
  j_is .agent.state unread; j_is .agent.tab ABC-122; j_is .agent.kind null; j_is .agent.label "$going"
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero"
  grep -Eq "^    now: $going, for [0-9]+d [0-9]{2}h\$" <<<"$(tail -n 1 <<<"$out")" ||
    fail "the card's log does not end with its agent that can't be read: $out"
  out=$("$E" task log demo) || fail "task log exited non-zero"
  log_has "^ABC-122 +$going +for [0-9]+d [0-9]{2}h, tokens not recorded\$"
  # A terminal hc cannot answer for can't be read either.
  herdr_tabs ABC-122:t7
  out=$("$E" task log demo ABC-122 --json); j_is .agent.state unread; j_is .agent.label "$going"
  # Waiting on its agent's question, as LAB-467 was: the human can answer it
  # in its tab, or end what runs there.
  put 2026-01-01T10:01:00Z plan needs-human
  herdr_tabs ABC-122:t1
  out=$("$E" task log demo ABC-122 --json); j_is .agent.state unread; j_is .agent.label "$asked"
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero"
  grep -Eq "^    now: $asked, for [0-9]+d [0-9]{2}h\$" <<<"$(tail -n 1 <<<"$out")" ||
    fail "the card's log does not end with its agent that can't be read: $out"
  # A step that failed, or a card approved and not yet started, waits on
  # nothing its agent does, so nothing is said.
  put 2026-01-01T10:02:00Z plan failed
  out=$("$E" task log demo ABC-122 --json); j_is .agent null
  put 2026-01-01T10:03:00Z breakdown done start
  out=$("$E" task log demo ABC-122 --json); j_is .agent null
  # After `task start`, the task's tab missing is the agent not running.
  put 2026-01-01T10:05:00Z breakdown done start
  put 2026-01-01T11:00:00Z start done build
  herdr_tabs ABC-122:t1
  hc_term t1 working
  out=$("$E" task log demo ABC-122 --json); j_is .agent.state 'not running'; j_is .agent.tab null
}

# For 15 seconds after `task new` or `task start` records its start, the
# agent is still starting, so no tab or no status yet says nothing.
case_log_gives_a_starting_agent_time() {
  demo; make_store
  stub_hc_status
  herdr_tabs 1:t5
  local step next
  for step in new start; do
    next=define
    [ "$step" = new ] || next=build
    q "insert into handoffs (at, space, card, step, status, next)
       values (strftime('%Y-%m-%dT%H:%M:%SZ', 'now', '-3 seconds'), 'demo', 'ABC-122', '$step', 'done', '$next');"
    out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
    j_is .agent null; j_is .state started
    out=$("$E" task log demo) || fail "task log exited non-zero"
    log_has '^ABC-122 +started +for [0-9]s, tokens not recorded$'
    q "update handoffs set at = strftime('%Y-%m-%dT%H:%M:%SZ', 'now', '-20 seconds') where card = 'ABC-122' and step = '$step';"
    out=$("$E" task log demo ABC-122 --json); j_is .agent.state 'not running'
  done
}

# A card with no step under way (waiting on the human, failed, approved and
# not yet started, or merged) shows as it does today, whatever its tab is
# doing, unless its agent is blocked or hit an error.
case_log_shows_a_card_with_no_step_under_way_as_today() {
  demo; make_store
  q 'delete from handoffs'
  put_for ABC-1 2026-01-01T10:00:00Z define needs-human
  put_for ABC-2 2026-01-01T10:01:00Z plan failed
  put_for ABC-3 2026-01-01T10:02:00Z breakdown done start
  put_for ABC-4 2026-01-01T10:03:00Z pr done merged
  put_for ABC-5 2026-01-01T10:04:00Z breakdown done setup
  local today
  today=$("$E" task log demo) || fail "task log exited non-zero"
  stub_hc_status
  # Each tab closed.
  herdr_tabs 1:t5
  out=$("$E" task log demo) || fail "task log exited non-zero"
  [ "$out" = "$today" ] || fail "with every tab closed, the list changed: $(diff <(printf '%s\n' "$today") <(printf '%s\n' "$out"))"
  out=$("$E" task log demo --json)
  j_is '[.cards[] | .agent] | unique | tostring' '[null]'
  # Each tab open, with its agent done.
  herdr_tabs ABC-1:t1 ABC-2:t2 ABC-3:t3 abc-4-ship-it:t4 abc-5-old:t6
  for t in t1 t2 t3 t4 t6; do hc_term "$t" done; done
  out=$("$E" task log demo) || fail "task log exited non-zero"
  [ "$out" = "$today" ] || fail "with each agent done, the list changed: $(diff <(printf '%s\n' "$today") <(printf '%s\n' "$out"))"
  out=$("$E" task log demo --json)
  j_is '[.cards[] | .agent] | unique | tostring' '[null]'
  out=$("$E" task log demo ABC-1)
  case $out in *'now:'*) fail "a card waiting on the human says what its agent is doing: $out" ;; esac
  # Blocked still shows.
  hc_term t4 blocked permission
  out=$("$E" task log demo)
  log_has '^ABC-4 +agent waiting on a permission prompt +for 2m [0-5][0-9]s, tokens not recorded$'
}

# With no hc or no jq, or with neither herdr-core nor Herdr able to list the
# space's tabs, every card shows as it does today, and hc is asked about no
# terminal. With Herdr not running, or unable to list its tabs, the agent is
# read from herdr-core.
case_log_without_herdr_shows_as_today() {
  planning
  local today json
  today=$("$E" task log demo | untimed) || fail "task log exited non-zero"
  out=$("$E" task log demo ABC-122 --json); json=$(no_agent)
  herdr_tabs ABC-122:t1
  hc_term t1 blocked permission
  # No hc.
  out=$("$E" task log demo | untimed); [ "$out" = "$today" ] || fail "with no hc, the list changed: $out"
  out=$("$E" task log demo ABC-122 --json); j_is .agent null; j_is 'has("agent")' true
  [ "$(no_agent)" = "$json" ] || fail "with no hc, the card's view changed: $out"
  # With hc, the agent shows.
  stub_hc_status
  out=$("$E" task log demo --json); j_is "$CARD | .agent.state" blocked
  rm -f "$TMP/hc-calls.log" "$TMP/herdr-calls.log"
  # Herdr not running, and herdr-core unable to list its terminals, as this
  # hc is.
  herdr_as stopped
  out=$("$E" task log demo | untimed); [ "$out" = "$today" ] || fail "with Herdr not running, the list changed: $out"
  out=$("$E" task log demo ABC-122 --json); j_is .agent null
  # Herdr running, but `herdr-app ls` fails.
  herdr_as running 1
  out=$("$E" task log demo | untimed); [ "$out" = "$today" ] || fail "with herdr-app ls failing, the list changed: $out"
  out=$("$E" task log demo --json); j_is "$CARD | .agent" null
  grep -q '^ls' "$TMP/herdr-calls.log" || fail "never asked Herdr for its tabs"
  [ -z "$(hc_calls | grep -vxF 'ls --json --label ocnus.space=demo')" ] ||
    fail "asked hc about a terminal with neither herdr-core nor Herdr listing the tabs: $(hc_calls)"
  # herdr-core lists the agent's terminal, labelled with its tab, so the
  # agent shows with Herdr not running, and with Herdr unable to list its tabs.
  stub_core
  core_terminals ABC-122:t1
  hc_term t1 blocked permission
  herdr_as stopped
  out=$("$E" task log demo --json); j_is "$CARD | .agent.state" blocked; j_is "$CARD | .agent.tab" ABC-122
  out=$("$E" task log demo ABC-122 --json); j_is .agent.state blocked; j_is .agent.kind permission
  herdr_as running 1
  out=$("$E" task log demo --json); j_is "$CARD | .agent.state" blocked
  rm -f "$TMP/hc-calls.log"
  # No jq.
  herdr_as running
  hide_cmd jq
  out=$("$E" task log demo | untimed); [ "$out" = "$today" ] || fail "with no jq, the list changed: $out"
  out=$("$E" task log demo ABC-122)
  case $out in *'now:'*) fail "with no jq, the card's log says what its agent is doing: $out" ;; esac
  json=$("$E" task log demo ABC-122 --json)
  [ -z "$(hc_calls)" ] || fail "asked hc with no jq: $(hc_calls)"
  export PATH=$TMP/bin:/usr/bin:/bin
  out=$json; j_is .agent null; j_is 'has("agent")' true
}

# What the log says about ABC-122's agent, with how long left out: the agent
# in the JSON of the card's own log, the last line of that log, and the list
# of the space's cards.
agent_view() {
  "$E" task log demo ABC-122 --json | jq -c '.agent | if . == null then . else del(.for, .seconds) end'
  "$E" task log demo ABC-122 | tail -n 1 | untimed
  "$E" task log demo | untimed
}

# The view with the Herdr app open and showing the tabs $@, read from the app
# alone, in $open, then with the app closed, read from herdr-core alone, in
# $closed. core_terminals and hc_term have set the terminals, and the two
# views must be the same. $out is left with the closed one's agent, as
# {"agent": ...}.
open_then_closed() {
  mv "$TMP/hc-ls.json" "$TMP/hc-ls.saved"
  rm -f "$TMP/herdr-closed"
  herdr_tabs "$@"
  open=$(agent_view)
  mv "$TMP/hc-ls.saved" "$TMP/hc-ls.json"
  touch "$TMP/herdr-closed"
  closed=$(agent_view)
  [ "$closed" = "$open" ] ||
    fail "with the app closed, the log is not as with it open: $(diff <(printf '%s\n' "$open") <(printf '%s\n' "$closed"))"
  out="{\"agent\":$(printf '%s\n' "$closed" | head -n 1)}"
}

# Does the list in $closed have a line matching the extended regex in $1?
closed_has() { grep -Eq -- "$1" <<<"$closed" || fail "with the app closed, no line like '$1': $closed"; }

# With the Herdr app closed, each card's agent is read from herdr-core: its
# terminals labelled with the space, in the tab each one's label names. The
# log says what it says with the app open, in the list of the space's cards
# and for the card, and a terminal labelled for another space changes
# nothing.
case_log_reads_agents_from_herdr_core() {
  planning
  stub_core
  local kind label state open closed
  # Blocked, as in case_log_shows_a_blocked_agent.
  core_terminals ABC-122:t1 1:t5
  for kind in permission question auth ''; do
    hc_term t1 blocked "$kind"
    label=$(blocked_label "$kind")
    open_then_closed ABC-122:t1 1:t5
    j_is .agent.state blocked; j_is .agent.kind "${kind:-null}"; j_is .agent.label "$label"
    j_is .agent.tab ABC-122
    out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
    grep -Eq '^2m [0-5][0-9]s$' <<<"$(j .agent.for)" || fail "the agent has been blocked for '$(j .agent.for)'"
    closed_has "^ABC-122 +$label +for \(time\), tokens not recorded$"
    closed_has "^    now: $label, for \(time\)$"
  done
  grep -qx 'ls --json --label ocnus.space=demo' <<<"$(hc_calls)" ||
    fail "never asked herdr-core for the space's terminals: $(hc_calls)"
  ! grep -Eq '(^| )ty( |$)' <<<"$(hc_calls)" || fail "asked hc about another space's terminal: $(hc_calls)"
  # Stopped, or working, as in case_log_shows_an_agent_that_stopped.
  core_terminals ABC-122:t1
  for state in done idle; do
    hc_term t1 "$state"
    open_then_closed ABC-122:t1
    j_is .agent.state stopped; j_is .agent.tab ABC-122; j_is .agent.label 'agent stopped without handing off'
    closed_has '^ABC-122 +agent stopped without handing off +for \(time\), tokens not recorded$'
  done
  hc_term t1 working
  open_then_closed ABC-122:t1
  j_is .agent null; j_is 'has("agent")' true
  closed_has '^ABC-122 +define done, then plan +for \(time\), tokens not recorded$'
  put 2026-01-01T10:02:00Z plan needs-human
  put 2026-01-01T10:04:00Z plan answered '' approve
  hc_term t1 done
  open_then_closed ABC-122:t1
  j_is .agent.state stopped
  # Not running, as in case_log_shows_an_agent_that_is_not_running: no terminal
  # in the card's tab, then its own shell in the foreground with no status.
  core_terminals 1:t5
  open_then_closed 1:t5
  j_is .agent.state 'not running'; j_is .agent.tab null
  closed_has '^ABC-122 +agent not running +for \(time\), tokens not recorded$'
  closed_has '^    now: agent not running, for \(time\)$'
  core_terminals ABC-122:t1
  hc_term t1 none '' shell
  open_then_closed ABC-122:t1
  j_is .agent.state 'not running'; j_is .agent.tab ABC-122
  # A program other than its shell that reports nothing can't be read.
  hc_term t1 none
  open_then_closed ABC-122:t1
  j_is .agent.state unread; j_is .agent.tab ABC-122
  closed_has "^ABC-122 +agent can't be read: look in its tab, .* +for \(time\), tokens not recorded\$"
  # Once the work has started, it is the task's tab, and the write-up
  # phase's is not looked at.
  put 2026-01-01T10:05:00Z breakdown done start
  put 2026-01-01T11:00:00Z start done build
  core_terminals ABC-122:t1 abc-122-fix-it:t2
  hc_term t1 working
  hc_term t2 done
  open_then_closed ABC-122:t1 abc-122-fix-it:t2
  j_is .agent.state stopped; j_is .agent.tab abc-122-fix-it
  core_terminals ABC-122:t1
  hc_term t1 working
  open_then_closed ABC-122:t1
  j_is .agent.state 'not running'; j_is .agent.tab null
  ! grep -Eq '(^| )ty( |$)' <<<"$(hc_calls)" || fail "asked hc about another space's terminal: $(hc_calls)"
}

# While the Herdr app is open, its tabs in the space are read as well, so an
# agent in a tab whose terminals have no labels, as one opened before
# ocnus labelled them, is still seen. An unlabelled terminal in the same
# tab as a labelled one counts too, and a terminal both list counts once.
case_log_reads_an_unlabelled_tab_while_the_app_is_open() {
  planning
  stub_core
  herdr_tabs ABC-122:t1
  hc_term t1 blocked permission
  out=$("$E" task log demo) || fail "task log exited non-zero"
  log_has '^ABC-122 +agent waiting on a permission prompt +for 2m [0-5][0-9]s, tokens not recorded$'
  out=$("$E" task log demo ABC-122) || fail "task log for the card exited non-zero"
  grep -Eq '^    now: agent waiting on a permission prompt, for 2m [0-5][0-9]s$' <<<"$(tail -n 1 <<<"$out")" ||
    fail "the card's log does not end with what its agent is doing: $out"
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
  j_is .agent.state blocked; j_is .agent.kind permission; j_is .agent.tab ABC-122
  hc_term t1 done
  out=$("$E" task log demo ABC-122 --json); j_is .agent.state stopped; j_is .agent.tab ABC-122
  # The task's tab: the agent's terminal is labelled, and a second one,
  # opened beside it in the app, is not.
  put 2026-01-01T10:05:00Z breakdown done start
  put 2026-01-01T11:00:00Z start done build
  core_terminals abc-122-fix-it:t2
  hc_term t2 done
  herdr_tabs abc-122-fix-it:t2,t3
  hc_term t3 blocked question
  rm -f "$TMP/hc-calls.log"
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero"
  j_is .agent.state blocked; j_is .agent.kind question; j_is .agent.tab abc-122-fix-it
  # t2 is asked about once for its tab's name, and once for what it is doing.
  [ "$(hc_calls | grep -cx 'get t2 --json')" -le 2 ] || fail "t2 counted more than once in its tab: $(hc_calls)"
  [ "$(hc_calls | grep -cx 'get t3 --json')" = 1 ] || fail "t3 was not asked about once: $(hc_calls)"
  hc_term t3 working
  out=$("$E" task log demo ABC-122 --json); j_is .agent null
}

# What Herdr says is read for each run and never stored: the store's rows,
# and how long each step took, are the same with it as without it.
case_log_stores_none_of_the_agent_state() {
  planning
  put 2026-01-01T10:02:00Z plan needs-human
  put 2026-01-01T10:04:00Z plan answered '' approve
  local rows times sum
  rows=$(q 'select * from handoffs order by id')
  sum=$(cksum < "$(STORE)")
  times=$("$E" task log demo ABC-122 --json | jq -c '[.steps[] | {took, seconds, short}]')
  stub_hc_status
  herdr_tabs ABC-122:t1
  hc_term t1 blocked question
  "$E" task log demo >/dev/null || fail "task log exited non-zero"
  "$E" task log demo --json >/dev/null || fail "task log --json exited non-zero"
  "$E" task log demo ABC-122 >/dev/null || fail "task log for the card exited non-zero"
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json for the card exited non-zero"
  j_is .agent.state blocked
  local now
  now=$(printf '%s' "$out" | jq -c '[.steps[] | {took, seconds, short}]')
  [ "$now" = "$times" ] || fail "the steps' times changed: $times became $now"
  [ "$(q 'select * from handoffs order by id')" = "$rows" ] || fail "the store's rows changed"
  [ "$(cksum < "$(STORE)")" = "$sum" ] || fail "the store changed"
  [ -z "$(q "select name from sqlite_master where name != 'handoffs'")" ] || fail "a table was added to the store"
}

# --- a card's pull requests while they wait on the human --------------------

# Fail unless the log says of ABC-122's agent the label $2, with the state
# $1: in place of where the card stands in the list, in the list's JSON and
# the card's, and on the last line of the card's own log, after now:. The
# card's own state is still that it waits on the human. $3 says what the
# case is. The card's JSON is left in $out.
says_of_pr() {
  local state=$1 label=$2 what=$3 got
  got=$("$E" task log demo | sed -n 's/^ABC-122  *//p' | sed -E 's/ +for [0-9][0-9dhms ]*(, .*)?$//')
  [ "$got" = "$label" ] || fail "$what: the list says '$got', not '$label'"
  got=$("$E" task log demo ABC-122 | tail -n 1 | sed -E 's/, for [0-9][0-9dhms ]*$//')
  [ "$got" = "    now: $label" ] || fail "$what: the card's log ends with '$got', not now: and '$label'"
  out=$("$E" task log demo --json) || fail "$what: task log --json exited non-zero"
  pr_is "$what" "$CARD | .agent.state" "$state"
  pr_is "$what" "$CARD | .agent.label" "$label"
  pr_is "$what" "$CARD | .state" 'waiting on the human'
  out=$("$E" task log demo ABC-122 --json) || fail "$what: task log --json for the card exited non-zero"
  pr_is "$what" .agent.state "$state"
  pr_is "$what" .agent.label "$label"
  pr_is "$what" .agent.kind "$([ "$state" = blocked ] && echo permission || echo null)"
}

# A pull request in conflict with its default branch, or with a check that
# failed, or closed without merging, while the card has no agent running to
# wake, since its tab is closed or its own shell is back in the foreground:
# the log names the pull request and says that no agent is running, the JSON
# gives its URL, and the card is stuck. An agent idle in the tab is the
# watch's to wake, so it shows as today. Before this change, each showed only
# that the card waits on the human.
case_log_names_a_pull_request_with_no_agent_to_wake() {
  pr_waits
  merges_alive 10
  local tab tb row state label
  for tab in closed shell; do
    pr_tab "$tab"
    tb=null
    [ "$tab" = closed ] || tb=abc-122-fix-it
    for row in 'conflict|acme/api#7 in conflict, no agent running' 'failing|acme/api#7: a check failed, no agent running'; do
      state=${row%%|*} label=${row#*|}
      merges_file demo ABC-122 10 "$state $API7"
      says_of_pr "$state" "$label" "tab $tab, $state"
      pr_is "tab $tab, $state" '.agent.pulls | join(" ")' "$API7"
      pr_is "tab $tab, $state" .agent.tab "$tb"
      pr_marked "tab $tab, $state" stuck Stuck
    done
    merges_file demo ABC-122 10 "closed $API7 $WEB8"
    says_of_pr closed 'acme/api#7, acme/web#8 closed without merging, no agent running' "tab $tab, closed"
    pr_is "tab $tab, closed" '.agent.pulls | join(" ")' "$API7 $WEB8"
    out=$("$E" task log demo --json)
    pr_is "tab $tab, closed" "$CARD | .agent.pulls | length" 2
  done
  # With the Herdr app closed too.
  touch "$TMP/herdr-closed"
  says_of_pr closed 'acme/api#7, acme/web#8 closed without merging, no agent running' 'the app closed'
  pr_tab idle
  for state in conflict failing; do
    merges_file demo ABC-122 10 "$state $API7"
    pr_as_today "an idle agent, $state"
  done
}

# The pr step's mark of demo's cards, as `task log --json` counts them for
# the Step counts section, with a comma between, and the card list's word for
# ABC-122. $1 says what the case is, $2 the mark and $3 the word.
pr_marked() {
  local got
  got=$("$E" task log demo --json | jq -r '(.counts[] | select(.step == "pr") | .marks | join(",")),
    (.cards[] | select(.card == "ABC-122") | .word)' | paste -sd ' ' -)
  [ "$got" = "$2 $3" ] || fail "$1: the pr step's mark and the card's word are '$got', not '$2 $3'"
}

# The checks of a pull request that waits on the human, while ocnus's watch
# saw them still running within the last minutes: the log names the pull
# requests and says so, whatever the agent in the tab is doing, the JSON gives
# their URLs, and the card keeps its needs-human mark and the word it has
# with no agent state, Asking for pr_waits's question, since it is no stall.
# A check that failed is case_log_names_a_pull_request_with_no_agent_to_wake's.
# Seen long ago, it shows as today. Before this change, each showed only that
# the card waits on the human.
case_log_shows_checks_running() {
  pr_waits
  merges_alive 10
  local tab
  for tab in closed shell idle; do
    pr_tab "$tab"
    merges_file demo ABC-122 10 "checking $API7 $WEB8"
    says_of_pr checking 'acme/api#7, acme/web#8: checks running' "tab $tab, checks running"
    pr_is "tab $tab, checks running" '.agent.pulls | join(" ")' "$API7 $WEB8"
    pr_marked "tab $tab, checks running" needs-human Asking
  done
  merges_file demo ABC-122 600 "checking $API7"
  pr_as_today 'the watch saw checks running long ago'
}

# While ABC-122's pull requests wait on the human, and ocnus's watch
# cannot watch them, the log says that nothing is watching
# them, and why: ocnus's watch is not running, gh could not ask GitHub,
# herdr-core is not running, or hc is not installed. That holds with the
# task's tab closed, and with the agent idle in it. Before this change, each
# showed only that the card waits on the human.
case_log_says_when_nothing_watches_the_pull_requests() {
  pr_waits
  local tab what
  for tab in closed idle; do
    rm -rf "$HOME/.config/ocnus/merges" "$TMP/core-stopped"
    pr_tab "$tab"
    what="tab $tab"
    says_of_pr unwatched "nothing watching its pull requests: ocnus's watch not running" "$what, no watch has run"
    pr_is "$what" '.agent.pulls | length' 0
    merges_alive 600
    merges_file demo ABC-122 600 open
    says_of_pr unwatched "nothing watching its pull requests: ocnus's watch not running" "$what, the watch stopped"
    merges_alive 10
    merges_file demo ABC-122 10 'failed api: HTTP 401: Bad credentials (https://api.github.com/graphql)'
    says_of_pr unwatched 'nothing watching its pull requests: api: HTTP 401: Bad credentials (https://api.github.com/graphql)' \
      "$what, gh refused"
    merges_file demo ABC-122 10 "conflict $API7"
    : > "$TMP/core-stopped"
    says_of_pr unwatched 'nothing watching its pull requests: herdr-core not running' "$what, herdr-core stopped"
  done
  hide_cmd hc
  says_of_pr unwatched "nothing watching its pull requests: Herdr's hc not installed" 'no hc'
  pr_is 'no hc' .agent.tab null
}

# A pull request behind its default branch that GitHub would not bring up
# to date, as ocnus's watch saw it within the last minutes: the log names
# the pull request, says so with GitHub's words, and the JSON gives its URL,
# whatever the agent in the tab is doing, as for nothing watching, unless it
# is blocked. A refusal seen long ago shows as today.
case_log_says_a_pull_request_was_not_brought_up_to_date() {
  pr_waits
  merges_alive 10
  local tab
  for tab in closed idle; do
    pr_tab "$tab"
    merges_file demo ABC-122 10 "behind $API7 Resource not accessible by integration"
    says_of_pr behind 'acme/api#7 behind its default branch, not brought up to date: Resource not accessible by integration' \
      "tab $tab, refused"
    pr_is "tab $tab, refused" '.agent.pulls | join(" ")' "$API7"
  done
  merges_file demo ABC-122 600 "behind $API7 Resource not accessible by integration"
  pr_as_today 'the watch saw the refusal long ago'
  merges_file demo ABC-122 10 "behind $API7 Resource not accessible by integration"
  pr_tab blocked permission
  says_of_pr blocked 'agent waiting on a permission prompt' 'blocked, refused'
}

# While ocnus's watch watches the card and saw no pull request closed or
# in conflict, the card shows as today, unless its agent is blocked or hit an
# error. A process that runs `ocnus task watch` for the card, as one
# started before this change may, changes nothing: what ocnus's watch
# saw is said. So does a card that waits on the human at another step, and,
# with no jq, a card nothing watches.
case_log_shows_a_watched_pull_request_as_today() {
  pr_waits
  merges_alive 10
  local what
  for what in open merged none; do
    merges_file demo ABC-122 10 "$what"
    pr_as_today "the watch saw $what"
  done
  rm -f "$HOME/.config/ocnus/merges/demo/ABC-122"
  pr_as_today 'the watch has not seen the card yet'
  merges_file demo ABC-122 600 "conflict $API7"
  pr_as_today 'the watch saw a conflict long ago'
  # A task watch in ps: what ocnus's watch saw is said all the same.
  merges_file demo ABC-122 10 "conflict $API7"
  stub_ps 'sleep 60' '/bin/bash /Users/a/.local/bin/ocnus task watch demo abc-122'
  says_of_pr conflict 'acme/api#7 in conflict, no agent running' 'a task watch in ps, in conflict'
  : > "$TMP/core-stopped"
  says_of_pr unwatched 'nothing watching its pull requests: herdr-core not running' 'a task watch in ps, herdr-core stopped'
  rm "$TMP/core-stopped"
  stub_ps 'sleep 60'
  # Blocked or hit an error shows first.
  pr_tab blocked permission
  says_of_pr blocked 'agent waiting on a permission prompt' 'blocked, in conflict'
  merges_alive 600
  says_of_pr blocked 'agent waiting on a permission prompt' 'blocked, no watch'
  pr_tab error
  says_of_pr error 'agent hit an error' 'an error, no watch'
  pr_tab closed
  # Waiting on the human at another step.
  put 2026-01-01T11:40:00Z pr answered '' 'a change'
  put 2026-01-01T11:45:00Z build needs-human
  pr_as_today 'build waiting on the human, no watch'
  merges_alive 10
  pr_as_today 'build waiting on the human, in conflict'
  # No jq: nothing is said.
  put 2026-01-01T11:50:00Z build answered '' yes
  put 2026-01-01T11:55:00Z pr needs-human
  merges_alive 600
  local list log json
  hide_cmd jq
  list=$("$E" task log demo)
  log=$("$E" task log demo ABC-122)
  json=$("$E" task log demo ABC-122 --json)
  export PATH=$TMP/bin:/usr/bin:/bin
  grep -Eq '^ABC-122 +waiting on the human +for ' <<<"$list" ||
    fail "with no jq, the list does not show the card as waiting on the human: $list"
  case $log in *'now:'*) fail "with no jq, the card's log says what its agent is doing: $log" ;; esac
  out=$json; pr_is 'no jq' .agent null
}

# --- a stacked slice's wait for the pull request below ----------------------

# A stacked slice whose pr step waits for the pull request of the slice
# below to open, as pr waiting, waits on that slice, not on the human. While
# it waits, its log says so, naming the slice below, ABC-101, as the stacks
# table does: the row is pr waits for ABC-101's pull request, under it how
# long it has waited, the card's state is waiting on ABC-101's pull request,
# and its pr step is open, so that `task events` runs it to now. That time
# is in the JSON as waiting_below, of the card, of its row and of the list,
# never as waiting, which the mods read as a wait on the human. The row
# after the wait, once ocnus's watch has resumed the card, is timed as that
# wait, waited 30m 00s for ABC-101's pull request, its kind below: neither a
# wait on the human nor a time that includes one. With no slice below in
# the stacks table, the wait is for the pull request below. Before this
# change the log said pr waiting, with no time, and timed the row after it
# as the pr step's work.
case_log_times_a_wait_for_the_pull_request_below() {
  pr_waits
  pr_tab closed
  q "delete from handoffs where card = 'ABC-122' and step = 'pr';
    insert into handoffs (at, space, card, step, status, summary)
      values ('2026-01-01T11:26:30Z', 'demo', 'ABC-122', 'pr', 'waiting', 'The pull request below is not open yet.');"
  stack_recorded demo ABC-122 ABC-101 api feat/abc-101-export
  latest_ago 125
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero: $out"
  log_has '^[0-9TZ:-]+  pr +waiting +[0-9]'
  log_has "^    waiting on ABC-101's pull request for 2m 0[5-9]s$"
  case $out in *'waiting on the human'*) fail "the wait is said to be on the human: $out" ;; esac
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero: $out"
  j_is .state "waiting on ABC-101's pull request"
  [[ $(j .waiting_below) =~ ^"waiting on ABC-101's pull request for 2m 0"[5-9]s$ ]] ||
    fail "the card's waiting_below is '$(j .waiting_below)'"
  j_is .waiting null; j_is '.steps[-1].waiting' null
  [ "$(j '.steps[-1].waiting_below')" = "$(j .waiting_below)" ] || fail "the row's waiting_below is '$(j '.steps[-1].waiting_below')'"
  j_is '.steps[-1] | [.label, .kind] | join(" / ")' "pr waits for ABC-101's pull request / step"
  out=$("$E" task log demo --json) || fail "task log --json exited non-zero: $out"
  j_is "$CARD | .waiting" null
  [[ $(j "$CARD | .waiting_below") =~ ^"waiting on ABC-101's pull request for 2m" ]] ||
    fail "the list's waiting_below is '$(j "$CARD | .waiting_below")'"
  out=$("$E" task events demo ABC-122 --json) || fail "task events --json exited non-zero: $out"
  j_is '.steps[-1] | [.step, .open] | join(" ")' 'pr true'
  q "update handoffs set at = '2026-01-01T11:26:30Z' where card = 'ABC-122' and status = 'waiting';
    insert into handoffs (at, space, card, step, status, question, options)
      values ('2026-01-01T11:56:30Z', 'demo', 'ABC-122', 'pr', 'needs-human', 'Merge it?', '$MERGE');"
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero: $out"
  log_has "^2026-01-01T11:56:30Z  pr +needs-human +waited 30m 00s for ABC-101's pull request$"
  case $out in *'includes waiting on the human'*) fail "the wait is said to include waiting on the human: $out" ;; esac
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero: $out"
  j_is '.steps[-1] | [.kind, .took, .seconds] | join(" / ")' "below / waited 30m 00s for ABC-101's pull request / 1800"
  j_is .state 'waiting on the human'
  q "delete from stacks where card = 'ABC-122';"
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero: $out"
  j_is '.steps[-1].took' 'waited 30m 00s for the pull request below'
  j_is '.steps[-2].label' 'pr waits for the pull request below'
}

# The pr step's wait for the checks of its pull requests, pr checking, is no
# wait on the human either. While it waits, the row is pr waits for its
# checks, the card stands waiting on its checks, how long it has waited is
# its waiting_below, never its waiting, and its pr step is open. In the list
# it is Waiting, waiting on its checks, marked as working at pr, whatever
# its tab, and while ocnus's watch saw its checks running, too; a check that
# failed with no agent running marks it stuck. The row after the wait, the
# merge question ocnus's watch records once every check has passed, is timed
# as that wait, waited 30m 00s for its checks, its kind checks, and the
# Trace gives it no room. Before this change the pr step asked for the
# merge at once, and the log knew no such wait.
case_log_shows_a_wait_for_the_checks() {
  pr_waits
  pr_tab closed
  q "update handoffs set status = 'checking', summary = 'Opened them.' where card = 'ABC-122' and step = 'pr';"
  latest_ago 125
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero: $out"
  log_has '^[0-9TZ:-]+  pr +checking +[0-9]'
  log_has "^    waiting on its checks for 2m 0[5-9]s$"
  case $out in *'waiting on the human'*) fail "the wait is said to be on the human: $out" ;; esac
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero: $out"
  j_is .state 'waiting on its checks'
  [[ $(j .waiting_below) =~ ^"waiting on its checks for 2m 0"[5-9]s$ ]] || fail "the card's waiting_below is '$(j .waiting_below)'"
  j_is .waiting null
  j_is '.steps[-1] | [.label, .kind] | join(" / ")' 'pr waits for its checks / step'
  out=$("$E" task events demo ABC-122 --json) || fail "task events --json exited non-zero: $out"
  j_is '.steps[-1] | [.step, .open] | join(" ")' 'pr true'
  local tab
  merges_alive 10
  merges_file demo ABC-122 10 open
  for tab in closed idle; do
    pr_tab "$tab"
    pr_marked "tab $tab" working Waiting
    out=$("$E" task log demo --json) || fail "task log --json exited non-zero: $out"
    j_is "$CARD | .waits" 'its checks'
    j_is "$CARD | .waiting" null
  done
  merges_file demo ABC-122 10 "checking $API7"
  pr_marked 'checks running' working Waiting
  rm -rf "$HOME/.config/ocnus/merges"
  pr_marked 'no watch running' stuck Stuck
  merges_alive 10
  pr_tab closed
  merges_file demo ABC-122 10 "failing $API7"
  pr_marked 'a check failed, no agent running' stuck Stuck
  rm -rf "$HOME/.config/ocnus/merges"
  q "update handoffs set at = '2026-01-01T11:26:30Z' where card = 'ABC-122' and status = 'checking';
    insert into handoffs (at, space, card, step, status, summary, question, options)
      values ('2026-01-01T11:56:30Z', 'demo', 'ABC-122', 'pr', 'needs-human', 'Opened them.', 'Merge it?', '$MERGE');"
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero: $out"
  log_has "^2026-01-01T11:56:30Z  pr +needs-human +waited 30m 00s for its checks$"
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero: $out"
  j_is '.steps[-1] | [.kind, .took, .seconds] | join(" / ")' 'checks / waited 30m 00s for its checks / 1800'
  j_is '.steps[-2].label' 'pr waits for its checks'
  j_is .state 'waiting on the human'
  [ "$(j '[.trace.steps[] | select(.step == "pr") | .passes[].stretches[] | select(.seconds == 1800)] | length')" = 0 ] ||
    fail "the Trace gave the wait for the checks room: $(j .trace)"
}

# A stacked slice's repos can sit on different slices below, a repo on the
# nearest slice down that changed it, so its wait names the slice each repo
# waits on, as ABC-122's api on ABC-102 and its web on ABC-101 do: the row
# is pr waits for ABC-102's pull request in api and ABC-101's in web, and so
# are how long it has waited, where it stands, in its own log and the list,
# and the time of the row after the wait. Repos on one slice name it once,
# with no repo, as before; a repo on its default branch, or on a slice
# whose merge is recorded, is not named, but a card with no repo left, as
# once the slices below have merged and its repos moved to the default
# branch, names the slice below, so that a finished wait keeps its name; a
# third repo is named in its sorted place; and a stacks table from before
# the slice column names the slice below, as before. Before this change the
# wait named ABC-102 alone.
case_log_names_the_slice_each_repo_waits_on() {
  pr_waits
  pr_tab closed
  q "delete from handoffs where card = 'ABC-122' and step = 'pr';
    insert into handoffs (at, space, card, step, status, summary)
      values ('2026-01-01T11:26:30Z', 'demo', 'ABC-122', 'pr', 'waiting', 'The pull requests below are not open yet.');"
  stack_recorded demo ABC-122 ABC-102 api feat/abc-102-export
  stack_recorded demo ABC-122 ABC-102 web feat/abc-101-export
  q "update stacks set base_slice = 'ABC-102' where card = 'ABC-122' and repo = 'api';
    update stacks set base_slice = 'ABC-101' where card = 'ABC-122' and repo = 'web';"
  local two="ABC-102's pull request in api and ABC-101's in web"
  latest_ago 125
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero: $out"
  log_has "^    waiting on $two for 2m 0[5-9]s$"
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero: $out"
  j_is .state "waiting on $two"
  [[ $(j .waiting_below) =~ ^"waiting on $two for 2m 0"[5-9]s$ ]] || fail "the card's waiting_below is '$(j .waiting_below)'"
  j_is '.steps[-1].label' "pr waits for $two"
  out=$("$E" task log demo) || fail "task log exited non-zero: $out"
  log_has "^ABC-122 +waiting on $two +for "
  out=$("$E" task log demo --json) || fail "task log --json exited non-zero: $out"
  [[ $(j "$CARD | .waiting_below") =~ ^"waiting on $two for 2m" ]] ||
    fail "the list's waiting_below is '$(j "$CARD | .waiting_below")'"
  q "update handoffs set at = '2026-01-01T11:26:30Z' where card = 'ABC-122' and status = 'waiting';
    insert into handoffs (at, space, card, step, status, question, options)
      values ('2026-01-01T11:56:30Z', 'demo', 'ABC-122', 'pr', 'needs-human', 'Merge it?', '$MERGE');"
  out=$("$E" task log demo ABC-122) || fail "task log exited non-zero: $out"
  log_has "^2026-01-01T11:56:30Z  pr +needs-human +waited 30m 00s for $two$"
  wait_named 'two slices' "$two"
  q "update stacks set base_slice = 'ABC-102' where card = 'ABC-122' and repo = 'web';"
  wait_named 'both repos on ABC-102' "ABC-102's pull request"
  q "update stacks set base = 'main', base_slice = '' where card = 'ABC-122' and repo = 'web';"
  wait_named 'web on its default branch' "ABC-102's pull request"
  q "update stacks set base = 'feat/abc-101-export', base_slice = 'ABC-101' where card = 'ABC-122' and repo = 'web';
    insert into handoffs (at, space, card, step, status, next, summary)
      values ('2026-01-01T11:30:00Z', 'demo', 'ABC-101', 'pr', 'done', 'merged', 'Merged on GitHub.');"
  wait_named "web on ABC-101, whose merge is recorded" "ABC-102's pull request"
  q "update stacks set base = 'main', base_slice = '' where card = 'ABC-122';
    insert into handoffs (at, space, card, step, status, next, summary)
      values ('2026-01-01T11:40:00Z', 'demo', 'ABC-102', 'pr', 'done', 'merged', 'Merged on GitHub.');"
  wait_named 'every repo moved to its default branch once the slices below merged' "ABC-102's pull request"
  q "delete from handoffs where card in ('ABC-101', 'ABC-102');
    update stacks set base = 'feat/abc-102-export', base_slice = 'ABC-102' where card = 'ABC-122' and repo = 'api';
    update stacks set base = 'feat/abc-101-export', base_slice = 'ABC-101' where card = 'ABC-122' and repo = 'web';"
  stack_recorded demo ABC-122 ABC-102 docs feat/abc-102-export
  q "update stacks set base_slice = 'ABC-102' where card = 'ABC-122' and repo = 'docs';"
  wait_named 'three repos' "ABC-102's pull request in api, ABC-102's in docs and ABC-101's in web"
  q "drop table stacks;
    create table stacks (space text not null, card text not null, repo text not null,
      below text not null, base text not null, sha text not null, at text not null,
      onto text, lease text, primary key (space, card, repo));
    insert into stacks (space, card, repo, below, base, sha, at)
      values ('demo', 'ABC-122', 'api', 'ABC-101', 'feat/abc-101-export', '0000000', '2026-01-01T11:26:00Z');"
  wait_named 'a stacks table from before the slice column' "ABC-101's pull request"
}

# Read ABC-122's log as JSON, into $out, and fail unless its pr step waits
# for $2 and the row after the wait is timed as waiting for it. $1 says
# what the case is.
wait_named() {
  out=$("$E" task log demo ABC-122 --json) || { fail "$1: task log --json exited non-zero: $out"; return; }
  [ "$(j '.steps[-2].label')" = "pr waits for $2" ] || fail "$1: the wait's row is '$(j '.steps[-2].label')'"
  [ "$(j '.steps[-1].took')" = "waited 30m 00s for $2" ] || fail "$1: the row after the wait took '$(j '.steps[-1].took')'"
}
