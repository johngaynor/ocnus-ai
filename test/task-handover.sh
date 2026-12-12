# Tests for handing a card over from one machine to another: `task
# handover` on the machine that has the card, and `task pickup` on the one
# that takes it, the ocnus attachment on the card in Linear that carries its
# log between them, the fresh agent the pickup starts, and what each
# refuses. Two homes in one case stand for the two machines: A, mac-a, the
# case's own ocnus folder, and B, mac-b, another, through OCNUS_HOME, and in
# a few cases a third and a fourth, C, mac-c, and D, mac-d. They all ask
# the same stand-in Linear, which keeps each card's attachment, so what A
# writes there is what B reads. Sourced by test/run.sh.

# What the task areas share, and what the Linear areas do: the cost of a
# question, by Linear's rule.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/task.sh"
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/linear.sh"

# --- tasks: handing a card over ---------------------------------------------

# Run the case's copy of ocnus as machine B.
as_b() { OCNUS_HOME=$TMP/b "$E" "$@"; }
# One statement against the store of machine A, the case's own, or of B.
a_q() { store_q "$1"; }
b_q() { sqlite3 -init /dev/null -batch "$TMP/b/ocnus.db" "$1" 2>&1; }
# How many rows ABC-122 has on the machine $1, a or b: 0 when it has no
# store yet, as a machine that has recorded no hand-off has none.
rows_on() {
  local db=$HOME/.config/ocnus/ocnus.db
  [ "$1" = a ] || db=$TMP/b/ocnus.db
  if [ -f "$db" ]; then sqlite3 -init /dev/null -batch "$db" "select count(*) from handoffs where card = 'ABC-122'" 2>&1
  else echo 0
  fi
}

# Record a hand-off of ABC-122 of demo straight into the store of the ocnus
# folder $1: the step $2, the status $3, what comes next $4, the summary $5,
# the question $6 and its options $7, each left empty when it is not given.
# None of them may hold a '. The first makes the store, with a hand-off of
# ABC-9 recorded as an agent records one, with no key, so that it writes
# nothing in Linear.
#   handover_row <ocnus folder> <step> <status> [<next>] [<summary>] [<question>] [<options>]
handover_row() {
  [ -f "$1/ocnus.db" ] ||
    printf 'step: define\nstatus: done\nnext: plan\nsummary: Done.\n' | LINEAR_API_KEY='' OCNUS_HOME=$1 "$E" task handoff demo ABC-9 >/dev/null ||
    fail "could not make the hand-off store in $1"
  sqlite3 -init /dev/null -batch "$1/ocnus.db" "insert into handoffs (at, space, card, step, status, next, summary, question, options)
    values ('$(date -u +%Y-%m-%dT%H:%M:%SZ)', 'demo', 'ABC-122', '$2', '$3', nullif('${4:-}', ''),
      nullif('${5:-}', ''), nullif('${6:-}', ''), nullif('${7:-}', ''));" >/dev/null 2>&1 ||
    fail "could not record ABC-122's $2 row in $1"
}

# The space demo on machine A, named mac-a, as card_demo sets it up, with a
# sleep that returns at once and the stand-in Linear that keeps attachments,
# with a key to ask it with: ABC-122 at plan, done with breakdown next, after
# its new and define rows. Its write-up tab, ABC-122, is open in the app and
# in herdr-core, with its agent in t1, whose turn has ended, and /exit
# leaves t1 with its shell. Machine B, named mac-b, is set up too, with a
# space demo of its own, and nothing of ABC-122.
handover_demo() {
  local a=$HOME/.config/ocnus
  # The case runs in no terminal of a tab, whatever terminal runs the tests.
  unset HC_TERMINAL_ID
  card_demo
  stub_sleep
  machine_named mac-a
  export LINEAR_API_KEY=$KEY
  stub_linear_holder
  handover_row "$a" new done define 'Took the full write-up.'
  handover_row "$a" define done plan 'Wrote the Specification.'
  handover_row "$a" plan done breakdown 'Wrote the Plan.'
  core_terminals ABC-122:t1
  herdr_tabs ABC-122:t1
  close_term t1 idle; close_term t1 shell after-send
  app_in_hc_log
  OCNUS_HOME=$TMP/b space_made demo
  machine_named mac-b "$TMP/b"
  : > "$TMP/hc-calls.log"; : > "$TMP/herdr-calls.log"
}

# ABC-122's write-up tab closed, as once its card is parked or its tab was
# closed by hand: neither herdr-core nor the app has it open.
tab_closed() {
  core_terminals
  herdr_tabs
}

# ABC-122's rows in the store of A, or with b as $1, of B, oldest first, a
# line each: each of its lines as the store keeps them, but where it came
# from. A's handover row is left out, as it is no hand-off of its own.
rows_of() {
  local sql="select at, step, status, coalesce(next, '-'), coalesce(summary, '-'), coalesce(flags, '-'),
      coalesce(question, '-'), coalesce(options, '-'), coalesce(answer, '-'), coalesce(reason, '-')
    from handoffs where card = 'ABC-122' and step <> 'handover' order by id"
  if [ "${1:-}" = b ]; then b_q "$sql"; else a_q "$sql"; fi
}

# The metadata of the ocnus attachment the stand-in Linear keeps for
# ABC-122, as JSON, or nothing.
kept() { cat "$TMP/linear/attachment-ABC-122.json" 2>/dev/null; }

# Fail unless `task handover` or `task pickup`, as the machine $1 (a or b),
# with the arguments after it, exits non-zero, saying $2, with nothing
# written in Linear, no row recorded for ABC-122 on either machine, no
# /exit sent and no tab opened.
#   refused <a|b> <what it says> <command> <card>
refused() {
  local who=$1 want=$2 out before_a before_b
  shift 2
  before_a=$(rows_on a) before_b=$(rows_on b)
  rm -f "$TMP/curl-calls.log"
  : > "$TMP/hc-calls.log"; : > "$TMP/herdr-calls.log"
  if [ "$who" = b ]; then out=$(as_b task "$@" 2>&1); else out=$("$E" task "$@" 2>&1); fi &&
    { fail "task $* on $who exited zero: $out"; return; }
  case $out in *"$want"*) ;; *) fail "task $* on $who did not say '$want': $out" ;; esac
  [ -z "$(attachments_sent)" ] || fail "task $* on $who wrote in Linear: $(attachments_sent)"
  [ "$(rows_on a)" = "$before_a" ] || fail "task $* on $who recorded a row of ABC-122's on A"
  [ "$(rows_on b)" = "$before_b" ] || fail "task $* on $who recorded a row of ABC-122's on B"
  [ -z "$(sends)" ] || fail "task $* on $who sent something to a terminal: $(sends)"
  [ "$(tab_calls)" = 0 ] && [ "$(hc_runs)" = 0 ] || fail "task $* on $who opened a tab: $(hc_calls)"
}

# The argv and folder of the tab the app was last asked to open, as one line
# of JSON, or nothing.
tab_opened() {
  grep '^do tab\.new ' "$TMP/herdr-calls.log" 2>/dev/null | tail -n 1 | sed 's/^do tab\.new //' |
    jq -c '{name, folder, argv}' 2>&1
}

# A summary of about 1,800 characters, numbered $1, as a step that wrote at
# length gives one: nine of them make a log of more than 16 KB.
long_summary() {
  local n=0 text="Summary $1."
  while [ "$n" -lt 30 ]; do
    text="$text The step wrote this sentence at length, so that the log comes to sixteen kilobytes or more."
    n=$((n + 1))
  done
  printf '%s' "${text:0:1800}"
}

# ABC-122 as a researched card, on A and B as handover_demo sets them up:
# task new started it with research next, and its agent asked which of the
# things it found the card should do. The space demo has the repo api on each machine, A's at
# ~/Dev/api and B's at $TMP/b-dev/api, both cloned from one bare origin,
# and Linear has the card, titled How are orders exported and typed
# research. Its task on A, RA, is a worktree of api detached at origin's
# default branch, as task new makes it, holding a file the agent's runs
# left there, and its tab, ABC-122, is open as handover_demo opens it. RB
# is where B's task goes.
research_handover_demo() {
  local a=$HOME/.config/ocnus
  handover_demo
  a_q "delete from handoffs where card = 'ABC-122'" >/dev/null
  handover_row "$a" new done research 'Took the research step first, since the card is typed research.'
  handover_row "$a" research needs-human '' 'Wrote the Research.' 'Which things should the card do?' 'all of them | look further'
  make_git_repo "$HOME/Dev/api"
  space_repo_made demo "$HOME/Dev/api"
  git clone -q "$HOME/Dev/api.origin.git" "$TMP/b-dev/api" || fail "could not clone api for B"
  OCNUS_HOME=$TMP/b space_repo_made demo "$TMP/b-dev/api"
  RA=$P/demo/tasks/abc-122-how-are-orders-exported
  RB=$TMP/b/spaces/demo/tasks/abc-122-how-are-orders-exported
  mkdir -p "$RA"
  git -C "$HOME/Dev/api" worktree add -q --detach "$RA/api" origin/main || fail "could not make A's research task"
  echo 'not ok 1 - export' > "$RA/api/test.log"
  linear_holder_card ABC-122 'How are orders exported' research
  : > "$TMP/hc-calls.log"; : > "$TMP/herdr-calls.log"
}

# Without a name, a machine neither hands a card over nor picks one up, and
# says to run install, with nothing changed.
case_handover_and_pickup_need_the_machine_named() {
  handover_demo
  rm -f "$HOME/.config/ocnus/machine" "$TMP/b/machine"
  refused a 'Run ocnus install in a terminal to give it one' handover demo ABC-122
  refused b 'Run ocnus install in a terminal to give it one' pickup demo ABC-122
  [ -z "$(curl_calls)" ] || fail "asked Linear something: $(curl_calls)"
}

# A write-up card's handover waits for its agent's turn to end, ends its
# session with /exit and closes its tab, then writes the attachment once, at
# ocnus's URL for the card, as released by this machine, with the step its
# latest hand-off is at, how it ended and the step next, and the card's
# whole log, and reads it back, having read it twice before, to see that no
# other machine took the card. The card's latest row here is then its
# handover, done with no next, which the log shows as handed over.
case_handover_puts_the_write_up_away_and_releases_the_card() {
  handover_demo
  local out sent meta
  close_term t1 working; close_term t1 idle after-wait
  out=$("$E" task handover demo abc-122 2>&1) || fail "task handover exited non-zero: $out"
  [ "$(close_order | grep -E '^(wait|send|app do) ' | uniq)" = "wait t1
send t1 /exit
app do tab.close {\"id\":\"tb-ABC-122\"}" ] || fail "did not wait for the turn, end the session, then close the tab: $(close_order)"
  [ "$(attachments_sent | grep -c '')" = 1 ] || { fail "did not write the attachment once: $(attachments_sent)"; return; }
  sent=$(attachments_sent)
  [ "$(jq -r '[.issueId, .url, .title, .subtitle] | join("|")' <<< "$sent")" = \
    'ABC-122|https://ocnus.invalid/card/ABC-122|ocnus: released by mac-a|plan done, then breakdown' ] ||
    fail "did not write the attachment at ocnus's URL, released by mac-a, at plan done: $sent"
  meta=$(jq -c .metadata <<< "$sent")
  [ "$(jq -c '[.machine, .released, .step, .status, .next, .repos]' <<< "$meta")" = '["mac-a",true,"plan","done","breakdown",[]]' ] ||
    fail "the metadata does not say mac-a released it at plan done, with breakdown next: $meta"
  [[ $(jq -r .at <<< "$meta") =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$ ]] ||
    fail "the metadata does not say when, in UTC: $meta"
  [ "$(jq -r '.log | fromjson | map(.step + " " + .origin + " " + (.id | tostring)) | join(",")' <<< "$meta")" = \
    "new mac-a $(a_q "select id from handoffs where card = 'ABC-122' and step = 'new'"),define mac-a $(a_q "select id from handoffs where card = 'ABC-122' and step = 'define'"),plan mac-a $(a_q "select id from handoffs where card = 'ABC-122' and step = 'plan'")" ] ||
    fail "the log is not the card's three rows, each with this machine and its id: $(jq -r .log <<< "$meta")"
  [ "$(grep -c 'attachments(' "$TMP/curl-calls.log")" = 3 ] ||
    fail "did not read the attachment before it acted, before it wrote, and back once: $(curl_calls)"
  [ "$(a_q "select step || ' ' || status || ' ' || coalesce(next, '-') from handoffs where card = 'ABC-122' order by id desc limit 1")" = 'handover done -' ] ||
    fail "the card's latest row is not its handover: $(a_q "select step, status from handoffs where card = 'ABC-122'")"
  case $(a_q "select summary from handoffs where card = 'ABC-122' and step = 'handover'") in
    *mac-a*) ;; *) fail "the handover row does not name this machine" ;;
  esac
  grep -Eq '  handover +handed over$' <<< "$(log_of ABC-122)" || fail "task log does not show the card handed over: $(log_of ABC-122)"
  case $out in *'ocnus task pickup <space> ABC-122'*) ;; *) fail "did not say how to pick it up: $out" ;; esac
}

# Linear refuses a question that would cost more than 10,000 by its rule
# (question_cost), so the questions that handover and pickup ask about the
# attachment, its write and its read, are within that: a handover reads it
# before it acts and again before it writes, to see that no other machine
# took the card, then writes it and reads it back. Then it asks for the
# card's Machine label (holder_label), which the card has none of here, so
# it changes nothing.
case_handover_keeps_its_questions_within_linears_cap() {
  handover_demo
  local n cost
  tab_closed
  rm -f "$TMP/curl-calls.log"
  "$E" task handover demo ABC-122 >/dev/null 2>&1 || fail "task handover exited non-zero"
  [ "$(curl_count)" = 5 ] ||
    fail "did not ask Linear five times, to read the attachment before it acts and before it writes, to write it, to read it back and to ask for the card's Machine label: $(curl_calls)"
  for n in 1 2 3 4 5; do
    if ! cost=$(sent_body "$n" | question_cost 2>&1); then fail "could not count the cost of question $n: $cost"; continue; fi
    [ "$cost" -le 10000 ] || fail "question $n would cost $cost, over Linear's cap of 10,000: $(sent_body "$n" | jq -r .query)"
  done
}

# A card that is parked, or whose tab is closed, has no session to put
# away: it is handed over as it is, with nothing sent to a terminal.
case_handover_takes_a_parked_card_as_it_is() {
  handover_demo
  local out
  tab_closed
  handover_row "$HOME/.config/ocnus" breakdown needs-human '' '' 'Approve ABC-122?' 'approve | change'
  out=$("$E" task handover demo ABC-122 2>&1) || fail "task handover exited non-zero: $out"
  [ -z "$(sends)" ] || fail "sent something to a terminal: $(sends)"
  case $out in *'Nothing to put away'*) ;; *) fail "did not say there was nothing to put away: $out" ;; esac
  [ "$(jq -r '.subtitle' <<< "$(attachments_sent)")" = 'breakdown needs-human' ] ||
    fail "the attachment does not say the card waits at breakdown: $(attachments_sent)"
  [ "$(a_q "select step from handoffs where card = 'ABC-122' order by id desc limit 1")" = handover ] ||
    fail "the handover was not recorded"
}

# A store made before handovers has no columns for where a row came from,
# and a machine may hand a card over before anything else has added them:
# handover adds them as it starts, before it puts anything away, and hands
# the card over with its whole log.
case_handover_takes_a_store_made_before_it() {
  handover_demo
  local out
  tab_closed
  a_q "create table old (id integer primary key, at text not null, space text not null, card text not null,
      step text not null, status text not null, next text, summary text, flags text, question text,
      options text, answer text, reason text, approved text, closed text, risk text, findings text);
    insert into old select id, at, space, card, step, status, next, summary, flags, question, options,
      answer, reason, approved, closed, risk, findings from handoffs;
    drop table handoffs;
    alter table old rename to handoffs;" >/dev/null
  case $(a_q 'select name from pragma_table_info('"'handoffs'"')') in
    *origin*) fail "could not make a store as it was before handovers" ;;
  esac
  out=$("$E" task handover demo ABC-122 2>&1) || fail "task handover exited non-zero on a store made before it: $out"
  [ "$(jq -r '.metadata.log | fromjson | map(.step) | join(",")' <<< "$(attachments_sent)")" = new,define,plan ] ||
    fail "the attachment does not carry the card's whole log: $(attachments_sent)"
  [ "$(a_q "select step from handoffs where card = 'ABC-122' order by id desc limit 1")" = handover ] ||
    fail "the handover was not recorded"
}

# The turn handover waits on may move the card on, so the card is read again
# once it has ended: a hand-off its agent records then is the one the
# attachment says the card is at, as its log does.
case_handover_reads_the_card_again_once_the_turn_has_ended() {
  handover_demo
  local db=$HOME/.config/ocnus/ocnus.db out
  # The agent asks for the card's approval as its turn ends.
  cp "$db" "$TMP/db.before"
  handover_row "$HOME/.config/ocnus" breakdown needs-human '' '' 'Approve ABC-122?' 'approve | change'
  mv "$db" "$db.on-wait"
  mv "$TMP/db.before" "$db"
  on_wait "$db"
  close_term t1 working; close_term t1 idle after-wait
  out=$("$E" task handover demo ABC-122 2>&1) || fail "task handover exited non-zero: $out"
  [ "$(jq -r '[.subtitle, .metadata.step, .metadata.status, (.metadata.log | fromjson | last | .step + " " + .status)] | join("|")'       <<< "$(attachments_sent)")" = 'breakdown needs-human|breakdown|needs-human|breakdown needs-human' ] ||
    fail "the attachment does not say the card is at the hand-off its agent recorded as its turn ended: $(attachments_sent)"
}

# A card whose agent starts its task as the turn handover waits on ends is in
# its build phase now, so it is not handed over: the session was put away,
# but nothing is written in Linear or recorded, and it says so.
case_handover_leaves_a_card_that_started_during_the_turn() {
  handover_demo
  local db=$HOME/.config/ocnus/ocnus.db out
  cp "$db" "$TMP/db.before"
  handover_row "$HOME/.config/ocnus" breakdown answered
  handover_row "$HOME/.config/ocnus" start done refresh
  mv "$db" "$db.on-wait"
  mv "$TMP/db.before" "$db"
  on_wait "$db"
  close_term t1 working; close_term t1 idle after-wait
  if out=$("$E" task handover demo ABC-122 2>&1); then fail "task handover exited zero for a card that started its build phase: $out"; fi
  case $out in
    *'ABC-122 is in its build phase'*"It changed while its agent's turn ended"*'nothing was written in Linear, and ABC-122 stays on this machine.') ;;
    *) fail "did not say the card moved on while its turn ended, with nothing written in Linear: $out" ;;
  esac
  [ -z "$(attachments_sent)" ] || fail "wrote in Linear: $(attachments_sent)"
  [ "$(a_q "select step || ' ' || status from handoffs where card = 'ABC-122' order by id desc limit 1")" = 'start done' ] ||
    fail "recorded the handover of a card in its build phase: $(a_q "select step, status from handoffs where card = 'ABC-122'")"
}

# Handover never kills an agent: one that does not exit, as one that takes
# /exit as a message, beginning a turn on it, is left running in its tab,
# and the card is not handed over. Nothing is written in Linear or recorded.
case_handover_leaves_an_agent_that_does_not_exit() {
  handover_demo
  local out
  : > "$TMP/hc-send-starts"
  mkdir -p "$HOME/.config/ocnus/turns/demo"
  printf '%s' "$(turn_file demo ABC-122 write-up)" > "$TMP/hc-send-turn-t1"
  if out=$("$E" task handover demo ABC-122 2>&1); then fail "task handover exited zero: $out"; fi
  case $out in *'was not handed over'*) ;; *) fail "did not say the card was not handed over: $out" ;; esac
  ! grep -q '^kill \|^app do tab.close' "$TMP/hc-calls.log" || fail "closed the tab or killed the agent: $(hc_calls)"
  [ -z "$(attachments_sent)" ] || fail "wrote in Linear: $(attachments_sent)"
  [ "$(a_q "select count(*) from handoffs where card = 'ABC-122' and step = 'handover'")" = 0 ] ||
    fail "recorded the handover"
}

# A card whose agent ended its turn while a background shell its session
# started still runs is handed over: its agent reads /exit as the command
# and shows Claude Code's "Background work is running" dialog, while hc says
# it is working and that it started on /exit. The turn file says stop and
# no go since /exit, so handover chooses "Exit and stop tasks", the agent
# exits, its tab closes and the handover is recorded. Before this change it
# said the agent took /exit as a message, and the card was not handed over.
case_handover_hands_over_a_card_whose_ended_turn_left_a_shell_running() {
  handover_demo
  local out
  close_term t1 working
  turn_at ABC-122 write-up stop t1
  : > "$TMP/hc-send-starts"
  rm -f "$TMP/hc-get-t1.after-send.json"
  close_term t1 shell after-keys
  exit_dialog_screen "$TMP/hc-read-t1.txt"
  out=$("$E" task handover demo ABC-122 2>&1) || fail "task handover exited non-zero for an agent at the exit dialog: $out"
  grep -qx 'keys t1 1' "$TMP/hc-calls.log" || fail "did not choose Exit and stop tasks: $(hc_calls)"
  grep -q '^app do tab.close' "$TMP/hc-calls.log" || fail "did not close the tab: $(hc_calls)"
  [ "$(a_q "select count(*) from handoffs where card = 'ABC-122' and step = 'handover'")" = 1 ] ||
    fail "did not record the handover: $out"
}

# Handover refuses a card that has ended, a card in its build phase with no
# task here, a card handed over already and a card with no hand-offs here,
# each before it asks Linear or an agent anything. A card approved and not
# started, or held on the watch's question, it hands over (see
# case_handover_releases_an_approved_card_and_puts_its_write_up_away).
case_handover_refuses_a_card_it_cannot_hand_over() {
  handover_demo
  local a=$HOME/.config/ocnus
  handover_row "$a" plan done merged
  refused a 'has ended' handover demo ABC-122
  handover_row "$a" new done define
  handover_row "$a" start done refresh
  refused a 'is in its build phase, but has no task on this machine' handover demo ABC-122
  handover_row "$a" handover done
  refused a 'was handed over already' handover demo ABC-122
  a_q "delete from handoffs where card = 'ABC-122'" >/dev/null
  refused a 'has no hand-offs recorded' handover demo ABC-122
  [ -z "$(curl_calls)" ] || fail "asked Linear something: $(curl_calls)"
}

# A pickup brings the card's whole log, a 16 KB one too, into the other
# machine's store, row for row, in order, holds the card there in Linear,
# and opens its tab in the space's folder, named after the card, running
# the fresh session of its write-up phase, picked up from mac-a. That
# session starts with the write-up phase's first message, then
# task-pickup.md's opening, naming mac-a, and the part for a done hand-off:
# plan done goes straight on to breakdown.
case_pickup_brings_the_whole_log_and_starts_a_fresh_agent() {
  handover_demo
  local a=$HOME/.config/ocnus n=1 out meta dir msg want
  tab_closed
  while [ "$n" -le 9 ]; do
    handover_row "$a" plan done breakdown "$(long_summary "$n")"
    n=$((n + 1))
  done
  "$E" task handover demo ABC-122 >/dev/null 2>&1 || fail "task handover exited non-zero"
  [ "$(jq -r '.metadata.log | length' <<< "$(attachments_sent)")" -gt 16384 ] ||
    fail "the log sent is not over 16 KB: $(jq -r '.metadata.log | length' <<< "$(attachments_sent)")"
  agent_stub claude
  : > "$TMP/herdr-calls.log"
  out=$(as_b task pickup demo ABC-122 2>&1) || fail "task pickup exited non-zero: $out"
  [ "$(rows_of b)" = "$(rows_of)" ] || fail "B's rows of ABC-122 are not A's, in order: $(diff <(rows_of) <(rows_of b))"
  [ "$(b_q "select count(*) from handoffs where card = 'ABC-122'")" = 12 ] ||
    fail "B does not have each of the card's 12 rows once: $(b_q "select count(*) from handoffs where card = 'ABC-122'")"
  grep -Eq '  plan +done, then breakdown' <<< "$(as_b task log demo ABC-122 2>&1)" ||
    fail "task log on B does not show the card's hand-offs: $(as_b task log demo ABC-122 2>&1)"
  meta=$(kept)
  [ "$(jq -c '[.machine, .released]' <<< "$meta")" = '["mac-b",false]' ] || fail "Linear does not have the card held by mac-b: $meta"
  [ "$(jq -r '.title' <<< "$(attachments_sent | tail -n 1)")" = 'ocnus: held by mac-b' ] ||
    fail "the attachment's title does not say mac-b holds it: $(attachments_sent | tail -n 1)"
  dir=$(cd -P "$TMP/b/spaces/demo" && pwd)
  [ "$(tab_opened)" = "$(jq -cn --arg dir "$dir" --arg e "$REPO/cli/ocnus" \
      '{name: "ABC-122", folder: $dir, argv: [$e, "task", "restart", "demo", "ABC-122", "--in-tab=write-up", "--picked-up=mac-a"]}')" ] ||
    fail "did not open ABC-122's tab in B's space, picked up from mac-a: $(tab_opened)"

  # What the tab runs, run as it runs it.
  (cd "$TMP" && as_b task restart demo ABC-122 --in-tab=write-up --picked-up=mac-a) ||
    fail "the tab's task restart exited non-zero"
  agent_ran || { fail "the agent did not start"; return; }
  [ "$(cat "$TMP/agent-folder")" = "$dir" ] || fail "the agent started in $(cat "$TMP/agent-folder"), not $dir"
  msg=$(cat "$TMP/agent-message")
  want=$(sed -e 's/{card}/ABC-122/g' -e 's/{space}/demo/g' -e 's/{machine}/mac-a/g' -e 's/{step}/plan/g' \
    -e 's/{status}/done/g' "$REPO/prompts/task-pickup.md")
  case $msg in
    "$(first_message ABC-122)"$'\n\n'"$want"$'\n\n'*'Its `next` is `breakdown`'*) ;;
    *) fail "the first message is not task-new.md, then task-pickup.md's opening naming mac-a, then the done part: $msg" ;;
  esac
  case $msg in
    *'started this one in its place'* | *'{card}'* | *'{space}'* | *'{machine}'* | *'{step}'* | *'{status}'* | *'{next}'*)
      fail "the first message has task-restart.md's opening or a placeholder: $msg" ;;
  esac
  [ "$(b_q "select phase || ' ' || harness from sessions where card = 'ABC-122'")" = 'write-up claude' ] ||
    fail "B did not record the fresh write-up session: $(b_q "select * from sessions")"
}

# A card that waits on the human's answer is asked again on the machine
# that picks it up: the fresh agent's first message holds the question and
# its options.
case_pickup_asks_the_question_again() {
  handover_demo
  tab_closed
  handover_row "$HOME/.config/ocnus" plan needs-human '' '' 'Which slice comes first?' 'the API | the page'
  "$E" task handover demo ABC-122 >/dev/null 2>&1 || fail "task handover exited non-zero"
  agent_stub claude
  as_b task pickup demo ABC-122 >/dev/null 2>&1 || fail "task pickup exited non-zero"
  (cd "$TMP" && as_b task restart demo ABC-122 --in-tab=write-up --picked-up=mac-a) ||
    fail "the tab's task restart exited non-zero"
  case $(cat "$TMP/agent-message" 2>/dev/null) in
    *'ask me the same question again'*'Question: Which slice comes first?'*'Options: the API | the page'*) ;;
    *) fail "the first message does not ask the question again: $(cat "$TMP/agent-message" 2>/dev/null)" ;;
  esac
}

# A card that goes from A to B and back shows each row once on A, its own
# rows and B's, after its handover, which stays in its log. B's handover
# writes the same attachment, at the same URL, released by mac-b, and A's
# pickup holds it again. A's clock runs fast, so its own rows are dated
# after B's, yet A gets B's row: all of A's rows are in B's log, so A is
# never ahead of it, whatever its clock says.
case_a_card_back_where_it_was_has_each_row_once() {
  handover_demo
  local out
  tab_closed
  "$E" task handover demo ABC-122 >/dev/null 2>&1 || fail "task handover on A exited non-zero"
  as_b task pickup demo ABC-122 >/dev/null 2>&1 || fail "task pickup on B exited non-zero"
  handover_row "$TMP/b" breakdown needs-human '' '' 'Approve ABC-122?' 'approve | change'
  out=$(as_b task handover demo ABC-122 2>&1) || fail "task handover on B exited non-zero: $out"
  [ "$(attachments_sent | jq -r .url | sort -u)" = 'https://ocnus.invalid/card/ABC-122' ] ||
    fail "the attachments were not all at the card's one URL: $(attachments_sent | jq -r .url)"
  [ "$(jq -c '[.machine, .released]' <<< "$(kept)")" = '["mac-b",true]' ] || fail "Linear does not have it released by mac-b: $(kept)"
  a_q "update handoffs set at = '2099-01-01T00:00:00Z' where card = 'ABC-122'" >/dev/null
  out=$("$E" task pickup demo ABC-122 2>&1) || fail "task pickup on A exited non-zero: $out"
  case $out in *'Kept ABC-122'*) fail "A kept the card as ahead of its attachment, by its fast clock: $out" ;; esac
  [ "$(a_q "select step || ' ' || status from handoffs where card = 'ABC-122' order by id")" = "new done
define done
plan done
handover done
breakdown needs-human" ] || fail "A does not have its rows, its handover, then B's row, each once: $(a_q "select step, status from handoffs where card = 'ABC-122'")"
  [ "$(jq -c '[.machine, .released]' <<< "$(kept)")" = '["mac-a",false]' ] || fail "Linear does not have it held by mac-a: $(kept)"
  # A card that came back with nothing recorded of it elsewhere is this
  # machine's again: its handover goes, since nothing came after it.
  tab_closed
  handover_row "$HOME/.config/ocnus" breakdown answered
  a_q "update handoffs set answer = 'approve' where card = 'ABC-122' and step = 'breakdown' and status = 'answered'" >/dev/null
  "$E" task handover demo ABC-122 >/dev/null 2>&1 || fail "the second task handover on A exited non-zero"
  "$E" task pickup demo ABC-122 >/dev/null 2>&1 || fail "the second task pickup on A exited non-zero"
  [ "$(a_q "select step || ' ' || status from handoffs where card = 'ABC-122' order by id desc limit 1")" = 'breakdown answered' ] ||
    fail "A's latest row is not its own last hand-off once it picked the card up again: $(a_q "select step, status from handoffs where card = 'ABC-122'")"
}

# Pickup refuses, changing nothing, a card with no ocnus attachment, which
# was never handed over, a card another machine holds and has not released,
# naming that machine and when it last wrote the attachment, and saying how
# to take it, and, with --take too, a card that has ended.
case_pickup_refuses_a_card_it_cannot_take() {
  handover_demo
  refused b 'was never handed over' pickup demo ABC-122
  printf '%s\n' '{"machine":"mac-c","released":false,"at":"2026-12-01T09:30:00Z","step":"plan","status":"done","next":"breakdown","repos":[],"log":"[]"}' \
    > "$TMP/linear/attachment-ABC-122.json"
  refused b 'is held by mac-c, which has not released it: Linear has it as mac-c wrote it at 2026-12-01T09:30:00Z' pickup demo ABC-122
  refused b 'take it from there with: ocnus task pickup demo ABC-122 --take. Nothing was changed.' pickup demo ABC-122
  printf '%s\n' '{"machine":"mac-c","released":false,"at":"2026-12-01T09:30:00Z","step":"pr","status":"done","next":"merged","repos":[],"log":"[]"}' \
    > "$TMP/linear/attachment-ABC-122.json"
  refused b 'ABC-122 has ended: its work has merged, or it was closed, so there is nothing to pick up' pickup demo ABC-122 --take
}

# With --no-focus, as the card list runs it while the Dashboard shows, the
# pickup opens the card's tab without Herdr showing it: nothing is selected
# or made, and the tab opens in the space's own Herdr space with focus
# false, as `task new --no-focus` opens one. Any other option is refused,
# with nothing changed.
case_pickup_no_focus_keeps_the_shown_space() {
  handover_demo
  local dir out call
  tab_closed
  "$E" task handover demo ABC-122 >/dev/null 2>&1 || fail "task handover exited non-zero"
  dir=$(cd -P "$TMP/b/spaces/demo" && pwd)
  # As the app lists it, on several lines, which ocnus reads a line at a time.
  jq -n --arg dir "$dir" '{spaces: [{id: "spcb", name: "demo", folder: $dir, tabs: []}], recent: []}' > "$TMP/herdr-ls.json"
  agent_stub claude
  refused b 'unknown option for task pickup: --focus. usage: ocnus task pickup <space> <card> [--take] [--no-focus]' \
    pickup demo ABC-122 --focus
  : > "$TMP/herdr-calls.log"
  out=$(as_b task pickup demo ABC-122 --no-focus 2>&1) || fail "task pickup --no-focus exited non-zero: $out"
  ! grep -q 'space\.\(select\|new\)' "$TMP/herdr-calls.log" ||
    fail "selected or made a space with --no-focus: $(cat "$TMP/herdr-calls.log")"
  call=$(grep '^do tab\.new ' "$TMP/herdr-calls.log" | tail -n 1)
  [ "$(printf '%s' "${call#do tab.new }" | jq -c '[.name, .space, .focus, .folder]' 2>&1)" = "[\"ABC-122\",\"spcb\",false,\"$dir\"]" ] ||
    fail "did not open ABC-122's tab in B's Herdr space with focus false: $call"
  [ "$(jq -c '[.machine, .released]' <<< "$(kept)")" = '["mac-b",false]' ] || fail "Linear does not have the card held by mac-b: $(kept)"
}

# When the card reads back as held by another machine right after the
# pickup wrote this one in, as when two machines pick it up at once, the
# pickup stops: no row is added and no tab is opened.
case_pickup_stops_when_another_machine_holds_it_after_all() {
  handover_demo
  local out
  tab_closed
  "$E" task handover demo ABC-122 >/dev/null 2>&1 || fail "task handover exited non-zero"
  linear_afresh
  # Its first call reads the attachment, its second writes it, and its third
  # reads it back, as held by mac-c.
  linear_answers '' '' "$(attachment_answer ABC-122 '{"machine":"mac-c","released":false,"at":"2026-12-01T09:30:00Z","step":"plan","status":"done","next":"breakdown","repos":[],"log":"[]"}')"
  rm -f "$TMP/linear/1.json" "$TMP/linear/2.json" "$TMP/curl-calls.log"
  : > "$TMP/herdr-calls.log"
  if out=$(as_b task pickup demo ABC-122 2>&1); then fail "task pickup exited zero: $out"; fi
  case $out in *'held by mac-c'*'no tab was opened'*) ;; *) fail "did not say mac-c holds it and no tab was opened: $out" ;; esac
  ! grep -qF 'mine: issueLabels(' "$TMP/curl-calls.log" || fail "asked for the card's Machine label: $(curl_calls)"
  [ -z "$(label_changes)" ] || fail "changed the card's Machine label: $(label_changes)"
  [ "$(rows_on b)" = 0 ] || fail "B recorded rows of ABC-122's"
  [ "$(tab_calls)" = 0 ] || fail "opened a tab: $(cat "$TMP/herdr-calls.log")"
}

# --- tasks: handing a researched card over ---------------------------------

# A researched card's handover puts its session away as a write-up card's
# is put away, writes the attachment as released at its research question,
# records the handover, and then throws the card's research task away, as
# task close throws it away once such a card is closed: its worktree, which
# is on no branch, with what the agent's runs left in it, and its folder.
case_handover_throws_a_research_cards_task_away() {
  research_handover_demo
  local out
  close_term t1 working; close_term t1 idle after-wait
  out=$("$E" task handover demo ABC-122 2>&1) || fail "task handover exited non-zero: $out"
  [ "$(close_order | grep -E '^(wait|send|app do) ' | uniq)" = "wait t1
send t1 /exit
app do tab.close {\"id\":\"tb-ABC-122\"}" ] || fail "did not wait for the turn, end the session, then close the tab: $(close_order)"
  [ "$(jq -c '[.title, .subtitle, .metadata.machine, .metadata.released, .metadata.step, .metadata.status]' <<< "$(attachments_sent)")" = \
    '["ocnus: released by mac-a","research needs-human","mac-a",true,"research","needs-human"]' ] ||
    fail "did not write the attachment as released by mac-a at the research question: $(attachments_sent)"
  [ "$(a_q "select step || ' ' || status from handoffs where card = 'ABC-122' order by id desc limit 1")" = 'handover done' ] ||
    fail "the card's latest row is not its handover: $(a_q "select step, status from handoffs where card = 'ABC-122'")"
  [ ! -e "$RA" ] || fail "the research task is still there: $(ls -A "$RA" 2>&1)"
  [ "$(worktrees_of "$HOME/Dev/api")" = 1 ] || fail "api still has the task's worktree: $(git -C "$HOME/Dev/api" worktree list)"
  case $out in
    *'Handed over ABC-122'*'Throwing away ABC-122'*'worktree  api removed'*'folder    tasks/abc-122-how-are-orders-exported removed'*'ocnus task pickup <space> ABC-122'*) ;;
    *) fail "did not say it handed the card over, then threw its task away: $out" ;;
  esac
}

# A research task with a worktree put on a branch, which may hold work, is
# not thrown away: it is left whole, the note names the worktree and its
# branch, and the card is handed over all the same.
case_handover_leaves_a_research_task_it_cannot_throw_away() {
  research_handover_demo
  local out
  tab_closed
  git -C "$RA/api" checkout -q -b mine
  out=$("$E" task handover demo ABC-122 2>&1) || fail "task handover exited non-zero: $out"
  [ "$(a_q "select step from handoffs where card = 'ABC-122' order by id desc limit 1")" = handover ] ||
    fail "the card was not handed over"
  [ "$(jq -r '.metadata.released' <<< "$(attachments_sent)")" = true ] || fail "did not release the card in Linear: $(attachments_sent)"
  [ -f "$RA/api/test.log" ] && [ "$(git -C "$RA/api" branch --show-current)" = mine ] ||
    fail "did not leave the task as it was: $(ls -A "$RA" "$RA/api" 2>&1)"
  case $out in
    *'Handed over ABC-122'*'api: it is on the branch mine'*'ABC-122 is handed over all the same'*'ocnus task pickup <space> ABC-122'*) ;;
    *) fail "did not say the card was handed over and its task left, naming the worktree on a branch: $out" ;;
  esac
}

# A researched card picked up gets its research task made again, as task
# new makes it: a worktree of the space's repo, on no branch, at origin's
# default branch after a fetch, so with a commit pushed since the handover,
# and with nothing the old task held. Its tab opens in B's space's folder,
# as task new opens it, running the fresh session of the card, picked up
# from mac-a, which starts there on the write-up profile with the research
# step's first message, then task-pickup.md's opening, naming mac-a, and
# the part that asks its question again.
case_pickup_makes_a_research_cards_task_again() {
  research_handover_demo
  local out dir msg want first space
  tab_closed
  "$E" task handover demo ABC-122 >/dev/null 2>&1 || fail "task handover exited non-zero"
  git clone -q "$HOME/Dev/api.origin.git" "$TMP/other"
  git -C "$TMP/other" -c user.name=t -c user.email=t@t commit -q --allow-empty -m newer
  git -C "$TMP/other" push -q origin main
  agent_stub claude
  : > "$TMP/herdr-calls.log"
  out=$(as_b task pickup demo ABC-122 2>&1) || fail "task pickup exited non-zero: $out"
  dir=$(cd -P "$RB" 2>/dev/null && pwd) || { fail "B has no task for ABC-122: $out"; return; }
  [ -f "$dir/api/.git" ] || { fail "B's task has no worktree of api: $(ls -A "$dir" 2>&1)"; return; }
  [ -z "$(git -C "$dir/api" branch --show-current)" ] || fail "B's worktree is on a branch: $(git -C "$dir/api" branch --show-current)"
  [ "$(git -C "$dir/api" rev-parse HEAD)" = "$(git -C "$TMP/other" rev-parse HEAD)" ] ||
    fail "B's worktree is not at origin's default branch, fetched: $(git -C "$dir/api" log --oneline -1)"
  [ ! -e "$dir/api/test.log" ] || fail "B's task holds what A's runs left"
  space=$(cd -P "$TMP/b/spaces/demo" && pwd)
  [ "$(tab_opened)" = "$(jq -cn --arg dir "$space" --arg e "$REPO/cli/ocnus" \
      '{name: "ABC-122", folder: $dir, argv: [$e, "task", "restart", "demo", "ABC-122", "--in-tab=research", "--picked-up=mac-a"]}')" ] ||
    fail "did not open ABC-122's tab in B's space's folder, picked up from mac-a: $(tab_opened)"
  case $out in *"Making task 'abc-122-how-are-orders-exported' for ABC-122"*'worktree  api (from origin/main)'*'Picked up ABC-122 from mac-a'*) ;;
    *) fail "did not say it made the card's task, then picked the card up: $out" ;;
  esac

  # What the tab runs, run as it runs it.
  (cd "$TMP" && as_b task restart demo ABC-122 --in-tab=research --picked-up=mac-a) ||
    fail "the tab's task restart exited non-zero"
  agent_ran || { fail "the agent did not start"; return; }
  [ "$(cat "$TMP/agent-folder")" = "$space" ] || fail "the agent started in $(cat "$TMP/agent-folder"), not $space"
  grep -qx -e '--agent=ocnus-write-up' "$TMP"/agent-arg.* || fail "the agent did not start on the write-up profile: $(cat "$TMP"/agent-arg.*)"
  msg=$(cat "$TMP/agent-message")
  first=$(sed -e 's/{card}/ABC-122/g' -e 's/{space}/demo/g' "$REPO/prompts/task-research.md")
  want=$(sed -e 's/{card}/ABC-122/g' -e 's/{space}/demo/g' -e 's/{machine}/mac-a/g' -e 's/{step}/research/g' \
    -e 's/{status}/needs-human/g' "$REPO/prompts/task-pickup.md")
  case $msg in
    "$first"$'\n\n'"$want"$'\n\n'*'Question: Which things should the card do?'*'Options: all of them | look further'*) ;;
    *) fail "the first message is not task-research.md, then task-pickup.md's opening naming mac-a, then the question again: $msg" ;;
  esac
  [ "$(b_q "select phase || ' ' || harness from sessions where card = 'ABC-122'")" = 'write-up claude' ] ||
    fail "B did not record the fresh session as the card's write-up session: $(b_q "select * from sessions")"
}

# Anything at one of the card's names in B's tasks is in the way of the
# research task a researched card's pickup makes, as it is for task new: the pickup refuses,
# naming it, before it holds the card in Linear or makes anything.
case_pickup_refuses_a_research_card_with_a_task_in_its_way() {
  research_handover_demo
  local before
  tab_closed
  "$E" task handover demo ABC-122 >/dev/null 2>&1 || fail "task handover exited non-zero"
  mkdir -p "$RB-old"
  before=$(kept)
  refused b "ABC-122 has a task here already, at $(cd -P "$RB-old" && pwd)" pickup demo ABC-122
  [ "$(kept)" = "$before" ] || fail "changed the attachment: $(kept)"
  [ "$(worktrees_of "$TMP/b-dev/api")" = 1 ] || fail "made a worktree: $(git -C "$TMP/b-dev/api" worktree list)"
}

# The research task is made before the card is held, so a pickup that
# finds the card held by another machine after all removes it again, with
# no row added and no tab opened.
case_pickup_removes_the_research_task_when_another_machine_holds_it() {
  research_handover_demo
  local out
  tab_closed
  "$E" task handover demo ABC-122 >/dev/null 2>&1 || fail "task handover exited non-zero"
  linear_afresh
  # Its first call reads the attachment, its second the card's title, its
  # third writes the attachment, and its fourth reads it back, as held by
  # mac-c.
  linear_answers '' '' '' "$(attachment_answer ABC-122 '{"machine":"mac-c","released":false,"at":"2026-12-01T09:30:00Z","step":"research","status":"needs-human","next":null,"repos":[],"log":"[]"}')"
  rm -f "$TMP/linear/1.json" "$TMP/linear/2.json" "$TMP/linear/3.json"
  : > "$TMP/herdr-calls.log"
  if out=$(as_b task pickup demo ABC-122 2>&1); then fail "task pickup exited zero: $out"; fi
  case $out in *'held by mac-c'*'no tab was opened, and the task made for it was removed'*) ;;
    *) fail "did not say mac-c holds it and the task made for it was removed: $out" ;;
  esac
  [ ! -e "$RB" ] || fail "left the task it made: $(ls -A "$RB" 2>&1)"
  [ "$(worktrees_of "$TMP/b-dev/api")" = 1 ] || fail "left a worktree: $(git -C "$TMP/b-dev/api" worktree list)"
  [ "$(rows_on b)" = 0 ] || fail "B recorded rows of ABC-122's"
  [ "$(tab_calls)" = 0 ] || fail "opened a tab: $(cat "$TMP/herdr-calls.log")"
}

# --- tasks: handing a card over in its build phase --------------------------

# ABC-122 in its build phase, on A and B as handover_demo sets them up: its
# build step done, with review next. The space demo has the repo api on each
# machine, A's at ~/Dev/api and B's at $TMP/b-dev/api, both cloned from one
# bare origin, ORIGIN. Its task on A, BA, is a worktree of api on BRANCH, cut
# from origin's default branch as task start cuts it, with one commit of the
# card's work, and its build tab, named after the task's folder, is open in
# the app and in herdr-core, with its agent in t1, whose turn has ended, and
# /exit leaves t1 with its shell. BB is where B's task goes.
build_handover_demo() {
  local a=$HOME/.config/ocnus
  handover_demo
  a_q "delete from handoffs where card = 'ABC-122'" >/dev/null
  handover_row "$a" new done define 'Took the full write-up.'
  handover_row "$a" breakdown done start 'Approved.'
  handover_row "$a" start done refresh
  handover_row "$a" refresh done build 'The Plan stands.'
  handover_row "$a" build done review 'Built it.'
  make_git_repo "$HOME/Dev/api"
  space_repo_made demo "$HOME/Dev/api"
  git clone -q "$HOME/Dev/api.origin.git" "$TMP/b-dev/api" || fail "could not clone api for B"
  OCNUS_HOME=$TMP/b space_repo_made demo "$TMP/b-dev/api"
  ORIGIN=$HOME/Dev/api.origin.git
  BRANCH=feat/abc-122-export-orders
  BA=$P/demo/tasks/abc-122-export-orders
  BB=$TMP/b/spaces/demo/tasks/abc-122-export-orders
  mkdir -p "$BA"
  git -C "$HOME/Dev/api" worktree add -q --no-track -b "$BRANCH" "$BA/api" origin/main || fail "could not make A's task"
  commit_in "$BA/api" orders.csv 'feat: export orders'
  core_terminals abc-122-export-orders:t1
  herdr_tabs abc-122-export-orders:t1
  close_term t1 idle; close_term t1 shell after-send
  : > "$TMP/hc-calls.log"; : > "$TMP/herdr-calls.log"
}

# The refs of ORIGIN under $1, a line each, or nothing.
origin_refs() { git -C "$ORIGIN" for-each-ref --format='%(refname) %(objectname)' "$1"; }

# A build card's handover waits for its agent's turn to end, ends its build
# session with /exit and closes the task's tab, then pushes the work to
# refs/ocnus/wip/<branch> on origin, never to a branch of that name, and
# names the worktree in the attachment's repos. Once the card is handed
# over, it throws the task away: the worktree, the local branch, whose
# commits origin has, and the folder.
case_handover_pushes_a_build_cards_work_and_throws_its_task_away() {
  build_handover_demo
  local out head
  head=$(git -C "$BA/api" rev-parse HEAD)
  close_term t1 working; close_term t1 idle after-wait
  out=$("$E" task handover demo ABC-122 2>&1) || fail "task handover exited non-zero: $out"
  [ "$(close_order | grep -E '^(wait|send|app do) ' | uniq)" = "wait t1
send t1 /exit
app do tab.close {\"id\":\"tb-abc-122-export-orders\"}" ] ||
    fail "did not wait for the turn, end the build session, then close the task's tab: $(close_order)"
  [ "$(origin_refs refs/ocnus)" = "refs/ocnus/wip/$BRANCH $head" ] ||
    fail "origin does not have the work at refs/ocnus/wip/$BRANCH, at the worktree's HEAD: $(origin_refs refs/ocnus)"
  [ "$(origin_refs refs/heads | cut -d' ' -f1)" = refs/heads/main ] ||
    fail "origin has a branch other than main: $(origin_refs refs/heads)"
  [ "$(jq -c '.metadata | [.step, .status, .next, .repos]' <<< "$(attachments_sent)")" = \
    "$(jq -cn --arg b "$BRANCH" --arg h "$head" '["build", "done", "review", [{repo: "api", branch: $b, head: $h, wip: true}]]')" ] ||
    fail "the attachment does not name the repo, its branch and the commit pushed: $(attachments_sent)"
  [ "$(a_q "select step || ' ' || status from handoffs where card = 'ABC-122' order by id desc limit 1")" = 'handover done' ] ||
    fail "the card's latest row is not its handover: $(a_q "select step, status from handoffs where card = 'ABC-122'")"
  [ ! -e "$BA" ] || fail "the task is still there: $(ls -A "$BA" 2>&1)"
  [ "$(worktrees_of "$HOME/Dev/api")" = 1 ] || fail "api still has the task's worktree: $(git -C "$HOME/Dev/api" worktree list)"
  ! has_branch "$HOME/Dev/api" "$BRANCH" || fail "api still has the task's branch"
  case $out in
    *"api: pushed $BRANCH to refs/ocnus/wip/$BRANCH"*'Handed over ABC-122'*'Throwing away ABC-122'*'worktree  api removed'*"branch    $BRANCH deleted in api"*'folder    tasks/abc-122-export-orders removed'*'ocnus task pickup <space> ABC-122'*) ;;
    *) fail "did not say it pushed the work, handed the card over, then threw its task away: $out" ;;
  esac
}

# Handover refuses a build card it cannot carry whole, before it puts the
# session away, changing nothing and naming what it found: a worktree with
# an untracked file or a change not committed, a card whose rebase that task
# restack began is not pushed yet, a card whose branch GitHub has at a
# commit the worktree does not have, as once another machine pushed to it,
# and a card with no task here. Nothing is pushed, and the task's tab is
# left open. Before a card waiting on its merge could be handed over, it
# refused any card whose branch GitHub has, and before a stack was handed
# over whole, a card stacked on the slice below and a card another card is
# stacked on.
case_handover_refuses_a_build_card_it_cannot_carry() {
  build_handover_demo
  echo notes > "$BA/api/notes.txt"
  refused a 'notes.txt' handover demo ABC-122
  rm "$BA/api/notes.txt"
  echo changed >> "$BA/api/orders.csv"
  refused a 'orders.csv' handover demo ABC-122
  git -C "$BA/api" checkout -q -- orders.csv
  a_q "create table if not exists stacks (space text not null, card text not null, repo text not null,
      below text not null, base text not null, sha text not null, at text not null, onto text, lease text,
      primary key (space, card, repo));
    insert into stacks (space, card, repo, below, base, sha, at, onto)
      values ('demo', 'ABC-122', 'api', '', 'main', 'abc', '2026-12-01T09:30:00Z', 'def');" >/dev/null
  refused a "ABC-122's rebase onto the slice below in api, which task restack began, is not pushed yet" handover demo ABC-122
  a_q "delete from stacks" >/dev/null
  git clone -q "$ORIGIN" "$TMP/other"
  git -C "$TMP/other" -c user.name=t -c user.email=t@t commit -q --allow-empty -m 'elsewhere'
  git -C "$TMP/other" push -q origin "HEAD:refs/heads/$BRANCH" || fail "could not push the branch"
  refused a "origin's branch $BRANCH has commits it does not have" handover demo ABC-122
  git -C "$ORIGIN" update-ref -d "refs/heads/$BRANCH"
  git -C "$HOME/Dev/api" worktree remove -q --force "$BA/api"
  rm -rf "$BA"
  refused a 'has no task on this machine' handover demo ABC-122
  [ -z "$(origin_refs refs/ocnus)" ] || fail "pushed a wip ref: $(origin_refs refs/ocnus)"
}

# The worktrees are checked again once the agent has exited, since its
# turn may have left a change: a file it wrote as its turn ended stops the
# handover, with its session put away but nothing pushed or written in
# Linear, and the task left as it is.
case_handover_checks_the_worktrees_again_after_the_turn() {
  build_handover_demo
  local out
  echo '*.on-wait' >> "$HOME/Dev/api/.git/info/exclude"
  echo late > "$BA/api/late.txt.on-wait"
  on_wait "$BA/api/late.txt"
  close_term t1 working; close_term t1 idle after-wait
  if out=$("$E" task handover demo ABC-122 2>&1); then fail "task handover exited zero with a file left after the turn: $out"; fi
  case $out in
    *'late.txt'*"It changed while its agent's turn ended"*'nothing was pushed or written in Linear, and ABC-122 stays on this machine.') ;;
    *) fail "did not name the file left after the turn, with nothing pushed or written in Linear: $out" ;;
  esac
  [ -z "$(origin_refs refs/ocnus)" ] || fail "pushed a wip ref: $(origin_refs refs/ocnus)"
  [ -z "$(attachments_sent)" ] || fail "wrote in Linear: $(attachments_sent)"
  [ -f "$BA/api/late.txt" ] && has_branch "$HOME/Dev/api" "$BRANCH" || fail "did not leave the task as it was"
}

# A build card picked up gets its task made again on its branch, with every
# commit handed over: a worktree of the space's repo, from the wip ref, in a
# folder named after the branch, and the wip ref is deleted from origin.
# Its tab, named after the task's folder, opens in the worktree, running
# the fresh session of its build phase, picked up from mac-a, which starts
# on the build profile with the build phase's first message, then
# task-pickup.md's opening, naming mac-a, and the part for a done hand-off:
# build done goes straight on to review, not back to refresh.
case_pickup_makes_a_build_cards_task_on_its_branch() {
  build_handover_demo
  local out dir head msg first want
  tab_closed
  head=$(git -C "$BA/api" rev-parse HEAD)
  "$E" task handover demo ABC-122 >/dev/null 2>&1 || fail "task handover exited non-zero"
  agent_stub claude
  : > "$TMP/herdr-calls.log"
  out=$(as_b task pickup demo ABC-122 2>&1) || fail "task pickup exited non-zero: $out"
  dir=$(cd -P "$BB" 2>/dev/null && pwd) || { fail "B has no task for ABC-122: $out"; return; }
  [ -f "$dir/api/.git" ] || { fail "B's task has no worktree of api: $(ls -A "$dir" 2>&1)"; return; }
  [ "$(git -C "$dir/api" branch --show-current)" = "$BRANCH" ] ||
    fail "B's worktree is not on $BRANCH: $(git -C "$dir/api" branch --show-current)"
  [ "$(git -C "$dir/api" rev-parse HEAD)" = "$head" ] || fail "B's worktree is not at A's commit: $(git -C "$dir/api" log --oneline -2)"
  [ "$(git -C "$dir/api" log -1 --format=%s)" = 'feat: export orders' ] || fail "B's branch does not have A's commit"
  [ -z "$(origin_refs refs/ocnus)" ] || fail "the wip ref is still on origin: $(origin_refs refs/ocnus)"
  [ "$(tab_opened)" = "$(jq -cn --arg dir "$dir/api" --arg e "$REPO/cli/ocnus" \
      '{name: "abc-122-export-orders", folder: $dir, argv: [$e, "task", "restart", "demo", "ABC-122", "--in-tab=build", "--picked-up=mac-a"]}')" ] ||
    fail "did not open the task's tab in B's task, picked up from mac-a: $(tab_opened)"
  case $out in *"Making task 'abc-122-export-orders' for ABC-122 on branch $BRANCH"*"worktree  api (from $head)"*'Picked up ABC-122 from mac-a'*"api: deleted refs/ocnus/wip/$BRANCH"*) ;;
    *) fail "did not say it made the task on the card's branch, picked the card up, then deleted the wip ref: $out" ;;
  esac

  # What the tab runs, run as it runs it.
  (cd "$TMP" && as_b task restart demo ABC-122 --in-tab=build --picked-up=mac-a) ||
    fail "the tab's task restart exited non-zero"
  agent_ran || { fail "the agent did not start"; return; }
  [ "$(cat "$TMP/agent-folder")" = "$dir/api" ] || fail "the agent started in $(cat "$TMP/agent-folder"), not $dir/api"
  grep -qx -e '--agent=ocnus-build' "$TMP"/agent-arg.* || fail "the agent did not start on the build profile: $(cat "$TMP"/agent-arg.*)"
  [ "$(cat "$TMP/agent-env")" = 'demo|ABC-122' ] || fail "the agent was not given the space and card: $(cat "$TMP/agent-env")"
  msg=$(cat "$TMP/agent-message")
  first=$(sed -e 's/{card}/ABC-122/g' -e 's/{space}/demo/g' "$REPO/prompts/task-build.md")
  want=$(sed -e 's/{card}/ABC-122/g' -e 's/{space}/demo/g' -e 's/{machine}/mac-a/g' -e 's/{step}/build/g' \
    -e 's/{status}/done/g' "$REPO/prompts/task-pickup.md")
  case $msg in
    "$first"$'\n\n'"$want"$'\n\n'*'Its `next` is `review`'*) ;;
    *) fail "the first message is not task-build.md, then task-pickup.md's opening naming mac-a, then the done part: $msg" ;;
  esac
  [ "$(b_q "select phase || ' ' || harness from sessions where card = 'ABC-122'")" = 'build claude' ] ||
    fail "B did not record the fresh build session: $(b_q "select * from sessions")"
}

# What the pr step reads before its first push holds on the machine that
# picked a build card up: GitHub has no branch of the card's name, and the
# branch has no upstream, so the pr step merges the default branch in before
# it pushes, as on the machine it came from.
case_a_picked_up_build_card_has_no_branch_on_origin() {
  build_handover_demo
  tab_closed
  "$E" task handover demo ABC-122 >/dev/null 2>&1 || fail "task handover exited non-zero"
  agent_stub claude
  as_b task pickup demo ABC-122 >/dev/null 2>&1 || fail "task pickup exited non-zero"
  [ -d "$BB/api" ] || { fail "B has no task for ABC-122"; return; }
  [ -z "$(git -C "$BB/api" ls-remote origin "refs/heads/$BRANCH")" ] ||
    fail "origin has the branch: $(git -C "$BB/api" ls-remote origin "refs/heads/$BRANCH")"
  [ -z "$(git -C "$BB/api" config --get "branch.$BRANCH.remote")" ] && [ -z "$(git -C "$BB/api" config --get "branch.$BRANCH.merge")" ] ||
    fail "the branch has an upstream: $(git -C "$BB/api" config --get-regexp "^branch\.")"
}

# Pickup refuses a build card whose repo the space here lacks, naming it,
# before it makes anything or holds the card in Linear, and one whose wip
# ref on origin is not at the commit the handover pushed, where origin has
# that commit nowhere else, as once git's gc has removed it, saying how to
# push it back from mac-a.
case_pickup_refuses_a_build_card_it_cannot_make_again() {
  build_handover_demo
  local before head
  tab_closed
  head=$(git -C "$BA/api" rev-parse HEAD)
  "$E" task handover demo ABC-122 >/dev/null 2>&1 || fail "task handover exited non-zero"
  before=$(kept)
  jq -c '.repos[0].repo = "web"' <<< "$before" > "$TMP/linear/attachment-ABC-122.json"
  refused b "the space 'demo' here has no repo web" pickup demo ABC-122
  printf '%s\n' "$before" > "$TMP/linear/attachment-ABC-122.json"
  git clone -q "$ORIGIN" "$TMP/other"
  git -C "$TMP/other" -c user.name=t -c user.email=t@t commit -q --allow-empty -m elsewhere
  git -C "$TMP/other" push -q -f origin "HEAD:refs/ocnus/wip/$BRANCH"
  git -C "$ORIGIN" gc -q --prune=now
  refused b "is not at the commit mac-a pushed, $head, but at $(git -C "$TMP/other" rev-parse HEAD), and origin has that commit nowhere else" pickup demo ABC-122
  refused b "push it back there with git push --no-verify origin $head:refs/ocnus/wip/$BRANCH" pickup demo ABC-122
  [ "$(kept)" = "$before" ] || fail "changed the attachment: $(kept)"
  [ ! -e "$BB" ] && [ "$(worktrees_of "$TMP/b-dev/api")" = 1 ] || fail "made a task: $(git -C "$TMP/b-dev/api" worktree list)"
}

# A wip ref moved by hand since the handover, as by a push on top of it,
# would leave the card where no machine could take it, so the pickup takes
# the commit mac-a pushed, which origin still has under the moved ref, by its
# hash, says so, and leaves the wip ref as it is, since it holds no handover
# of this card's now.
case_pickup_takes_the_commit_handed_over_when_its_wip_ref_moved() {
  build_handover_demo
  local out head later
  tab_closed
  head=$(git -C "$BA/api" rev-parse HEAD)
  "$E" task handover demo ABC-122 >/dev/null 2>&1 || fail "task handover exited non-zero"
  git clone -q "$ORIGIN" "$TMP/other"
  git -C "$TMP/other" fetch -q origin "refs/ocnus/wip/$BRANCH" && git -C "$TMP/other" checkout -q FETCH_HEAD
  git -C "$TMP/other" -c user.name=t -c user.email=t@t commit -q --allow-empty -m later
  git -C "$TMP/other" push -q origin "HEAD:refs/ocnus/wip/$BRANCH"
  later=$(git -C "$TMP/other" rev-parse HEAD)
  agent_stub claude
  out=$(as_b task pickup demo ABC-122 2>&1) || { fail "task pickup exited non-zero: $out"; return; }
  [ "$(git -C "$BB/api" rev-parse HEAD 2>&1)" = "$head" ] || fail "B's worktree is not at the commit mac-a pushed: $out"
  [ "$(origin_refs refs/ocnus)" = "refs/ocnus/wip/$BRANCH $later" ] || fail "did not leave the moved wip ref as it is: $(origin_refs refs/ocnus)"
  case $out in
    *"api: origin's refs/ocnus/wip/$BRANCH is at $later, not at the commit mac-a pushed, $head"*'the wip ref is left as it is'*'Picked up ABC-122 from mac-a'*) ;;
    *) fail "did not say the wip ref moved and it took mac-a's commit, then pick the card up: $out" ;;
  esac
  case $out in *"deleted refs/ocnus/wip/$BRANCH"*) fail "said it deleted the moved wip ref: $out" ;; esac
}

# The task is made before the card is held, so a pickup that finds the card
# held by another machine after all removes it again, its branch with it,
# and leaves the wip ref on origin, so that the work is not lost.
case_pickup_leaves_the_work_on_origin_when_another_machine_holds_it() {
  build_handover_demo
  local out
  tab_closed
  "$E" task handover demo ABC-122 >/dev/null 2>&1 || fail "task handover exited non-zero"
  linear_afresh
  # Its first call reads the attachment, its second writes it, and its third
  # reads it back, as held by mac-c.
  linear_answers '' '' "$(attachment_answer ABC-122 '{"machine":"mac-c","released":false,"at":"2026-12-01T09:30:00Z","step":"build","status":"done","next":"review","repos":[],"log":"[]"}')"
  rm -f "$TMP/linear/1.json" "$TMP/linear/2.json"
  : > "$TMP/herdr-calls.log"
  if out=$(as_b task pickup demo ABC-122 2>&1); then fail "task pickup exited zero: $out"; fi
  case $out in *'held by mac-c'*'no tab was opened, and the task made for it was removed'*) ;;
    *) fail "did not say mac-c holds it and the task made for it was removed: $out" ;;
  esac
  [ ! -e "$BB" ] || fail "left the task it made: $(ls -A "$BB" 2>&1)"
  ! has_branch "$TMP/b-dev/api" "$BRANCH" || fail "left the branch it made"
  [ -n "$(origin_refs refs/ocnus)" ] || fail "deleted the wip ref from origin"
  [ "$(rows_on b)" = 0 ] || fail "B recorded rows of ABC-122's"
  [ "$(tab_calls)" = 0 ] || fail "opened a tab: $(cat "$TMP/herdr-calls.log")"
}

# The wip ref is ocnus's own, so a pre-push hook that fails, in A's repo
# and in B's, stops neither the handover's push to it nor the pickup's
# delete of it: B's task is made at the commit A handed over, and origin is
# left with no wip ref.
case_handover_and_pickup_go_past_a_failing_pre_push_hook() {
  build_handover_demo
  local out head
  tab_closed
  failing_pre_push "$HOME/Dev/api"
  failing_pre_push "$TMP/b-dev/api"
  head=$(git -C "$BA/api" rev-parse HEAD)
  out=$("$E" task handover demo ABC-122 2>&1) || { fail "task handover exited non-zero: $out"; return; }
  [ "$(origin_refs refs/ocnus)" = "refs/ocnus/wip/$BRANCH $head" ] ||
    fail "origin does not have the work at refs/ocnus/wip/$BRANCH: $(origin_refs refs/ocnus): $out"
  agent_stub claude
  out=$(as_b task pickup demo ABC-122 2>&1) || { fail "task pickup exited non-zero: $out"; return; }
  [ "$(git -C "$BB/api" rev-parse HEAD 2>&1)" = "$head" ] || fail "B's worktree is not at A's commit: $out"
  [ -z "$(origin_refs refs/ocnus)" ] || fail "the failing pre-push hook stopped the pickup's delete of the wip ref: $(origin_refs refs/ocnus): $out"
  case $out in *"api: deleted refs/ocnus/wip/$BRANCH"*) ;; *) fail "did not say it deleted the wip ref: $out" ;; esac
}

# A worktree with nothing to push, as one reset to its default branch since
# an earlier hand-off pushed its commit, leaves no wip ref behind: the
# handover deletes the one that hand-off pushed, saying so, and the
# attachment names the repo with no wip ref.
case_handover_with_nothing_to_push_deletes_a_wip_ref_left_before() {
  build_handover_demo
  local out
  tab_closed
  git -C "$BA/api" push -q origin "HEAD:refs/ocnus/wip/$BRANCH" || fail "could not push the wip ref"
  git -C "$BA/api" reset -q --hard origin/main
  out=$("$E" task handover demo ABC-122 2>&1) || { fail "task handover exited non-zero: $out"; return; }
  [ -z "$(origin_refs refs/ocnus)" ] || fail "left the wip ref an earlier hand-off pushed: $(origin_refs refs/ocnus): $out"
  [ "$(jq -c '.metadata.repos' <<< "$(attachments_sent)")" = "$(jq -cn --arg b "$BRANCH" '[{repo: "api", branch: $b, wip: false}]')" ] ||
    fail "the attachment does not name the repo with no wip ref: $(attachments_sent)"
  case $out in
    *"api: nothing to push, as its default branch has every commit of $BRANCH"*"api: deleted refs/ocnus/wip/$BRANCH on origin"*'Handed over ABC-122'*) ;;
    *) fail "did not say there was nothing to push, then that it deleted the wip ref, then hand the card over: $out" ;;
  esac
  [ ! -e "$BA" ] || fail "the task is still there: $(ls -A "$BA" 2>&1)"
}

# A pickup leaves no wip ref behind for a repo whose entry says it has none,
# wip false, as one the handover could not delete: B deletes it once the
# card is held there, as it deletes one it took its commit from, though B's
# task lacks its commit. A machine pushes nothing once it has released a
# card, so what the handover wrote is all there is of it.
case_pickup_deletes_a_wip_ref_its_entry_says_is_not_there() {
  build_handover_demo
  local out stale
  tab_closed
  stale=$(git -C "$BA/api" rev-parse HEAD)
  git -C "$BA/api" reset -q --hard origin/main
  "$E" task handover demo ABC-122 >/dev/null 2>&1 || fail "task handover exited non-zero"
  [ "$(jq -c '.repos | map(.wip)' <<< "$(kept)")" = '[false]' ] || fail "the attachment does not say the repo has no wip ref: $(kept)"
  git -C "$HOME/Dev/api" push -q origin "$stale:refs/ocnus/wip/$BRANCH" || fail "could not push the wip ref"
  agent_stub claude
  out=$(as_b task pickup demo ABC-122 2>&1) || { fail "task pickup exited non-zero: $out"; return; }
  [ "$(git -C "$BB/api" rev-parse HEAD 2>&1)" = "$(git -C "$ORIGIN" rev-parse main)" ] ||
    fail "B's worktree is not at the default branch: $out"
  [ -z "$(origin_refs refs/ocnus)" ] || fail "left the wip ref the entry says is not there: $(origin_refs refs/ocnus): $out"
  case $out in *'Picked up ABC-122 from mac-a'*"api: deleted refs/ocnus/wip/$BRANCH on origin"*) ;;
    *) fail "did not pick the card up, then say it deleted the wip ref: $out" ;;
  esac
}

# ABC-122 waiting on its merge, on A and B as build_handover_demo sets them
# up: the pr step pushed its branch to origin, with its upstream set, as
# sdlc-pr pushes it, and asked the human to merge its pull request, the
# card's latest row. ORIGIN_HEAD is the commit origin has on the branch.
# Each machine's api has the origin https://github.com/acme/api.git, which
# git turns into ORIGIN, so that the stand-in gh is asked about it. Its tab
# is closed.
merge_wait_demo() {
  local a=$HOME/.config/ocnus
  build_handover_demo
  on_github "$HOME/Dev/api"
  git -C "$TMP/b-dev/api" config "url.$ORIGIN.insteadOf" https://github.com/acme/api.git
  git -C "$TMP/b-dev/api" remote set-url origin https://github.com/acme/api.git
  stub_gh
  git -C "$BA/api" push -q -u origin "$BRANCH" || fail "could not push the branch"
  ORIGIN_HEAD=$(git -C "$BA/api" rev-parse HEAD)
  handover_row "$a" review done pr 'Reviewed it.'
  handover_row "$a" pr needs-human '' 'Opened the pull request.' 'Merge it?' 'merged | stop here'
  tab_closed
}

# A card waiting on its merge is handed over with its branch on origin: the
# commit made since the pr step pushed it goes to the wip ref, origin's
# branch is left as it is, the attachment names the repo as on origin, and
# A's task goes, as origin has every commit of it. B makes its task from
# origin's branch, with the wip ref's commit on top, on the card's branch,
# which tracks origin's, deletes the wip ref, and opens the task's tab,
# whose fresh build session asks the merge question again.
case_pickup_makes_a_merge_waiting_cards_task_from_github() {
  merge_wait_demo
  local out dir head
  commit_in "$BA/api" late.csv 'fix: a change asked for on the pull request'
  head=$(git -C "$BA/api" rev-parse HEAD)
  out=$("$E" task handover demo ABC-122 2>&1) || fail "task handover exited non-zero: $out"
  [ "$(origin_refs refs/ocnus)" = "refs/ocnus/wip/$BRANCH $head" ] ||
    fail "origin does not have the commit made since the push at refs/ocnus/wip/$BRANCH: $(origin_refs refs/ocnus)"
  [ "$(origin_refs "refs/heads/$BRANCH")" = "refs/heads/$BRANCH $ORIGIN_HEAD" ] ||
    fail "the handover moved origin's branch: $(origin_refs refs/heads)"
  [ "$(jq -c '.metadata | [.step, .status, .repos]' <<< "$(attachments_sent)")" = \
    "$(jq -cn --arg b "$BRANCH" --arg h "$head" '["pr", "needs-human", [{repo: "api", branch: $b, head: $h, wip: true, onOrigin: true}]]')" ] ||
    fail "the attachment does not name the repo as on origin, with the commit pushed: $(attachments_sent)"
  [ ! -e "$BA" ] || fail "A's task is still there: $out"
  agent_stub claude
  : > "$TMP/herdr-calls.log"
  out=$(as_b task pickup demo ABC-122 2>&1) || fail "task pickup exited non-zero: $out"
  dir=$(cd -P "$BB" 2>/dev/null && pwd) || { fail "B has no task for ABC-122: $out"; return; }
  [ -f "$dir/api/.git" ] || { fail "B's task has no worktree of api: $(ls -A "$dir" 2>&1)"; return; }
  [ "$(git -C "$dir/api" branch --show-current)" = "$BRANCH" ] ||
    fail "B's worktree is not on $BRANCH: $(git -C "$dir/api" branch --show-current)"
  [ "$(git -C "$dir/api" rev-parse HEAD)" = "$head" ] || fail "B's worktree is not at the wip ref's commit: $(git -C "$dir/api" log --oneline -3)"
  [ "$(git -C "$dir/api" config --get "branch.$BRANCH.remote")" = origin ] &&
    [ "$(git -C "$dir/api" config --get "branch.$BRANCH.merge")" = "refs/heads/$BRANCH" ] ||
    fail "B's branch does not track origin's: $(git -C "$dir/api" config --get-regexp '^branch\.')"
  [ "$(git -C "$dir/api" rev-parse '@{upstream}')" = "$ORIGIN_HEAD" ] ||
    fail "B's upstream is not at origin's commit: $(git -C "$dir/api" rev-parse '@{upstream}' 2>&1)"
  [ -z "$(origin_refs refs/ocnus)" ] || fail "the wip ref is still on origin: $(origin_refs refs/ocnus)"
  [ "$(origin_refs "refs/heads/$BRANCH")" = "refs/heads/$BRANCH $ORIGIN_HEAD" ] ||
    fail "the pickup moved origin's branch: $(origin_refs refs/heads)"
  [ "$(b_q "select step || ' ' || status from handoffs where card = 'ABC-122' order by id desc limit 1")" = 'pr needs-human' ] ||
    fail "B's latest row of ABC-122 is not its question to merge: $(rows_of b)"
  [ "$(tab_opened)" = "$(jq -cn --arg dir "$dir/api" --arg e "$REPO/cli/ocnus" \
      '{name: "abc-122-export-orders", folder: $dir, argv: [$e, "task", "restart", "demo", "ABC-122", "--in-tab=build", "--picked-up=mac-a"]}')" ] ||
    fail "did not open the task's tab in B's task, picked up from mac-a: $(tab_opened)"
  case $out in
    *"Making task 'abc-122-export-orders' for ABC-122 on branch $BRANCH"*'from its branch on origin and the commits mac-a pushed'*"upstream  api: $BRANCH tracks origin/$BRANCH"*'Picked up ABC-122 from mac-a'*"api: deleted refs/ocnus/wip/$BRANCH"*) ;;
    *) fail "did not say it made the task from origin's branch, set its upstream, picked the card up, then deleted the wip ref: $out" ;;
  esac

  # What the tab runs, run as it runs it.
  (cd "$TMP" && as_b task restart demo ABC-122 --in-tab=build --picked-up=mac-a) ||
    fail "the tab's task restart exited non-zero"
  [ "$(cat "$TMP/agent-folder" 2>/dev/null)" = "$dir/api" ] || fail "the agent did not start in $dir/api: $(cat "$TMP/agent-folder" 2>&1)"
  case $(cat "$TMP/agent-message" 2>/dev/null) in
    *'ask me the same question again'*'Question: Merge it?'*'Options: merged | stop here'*) ;;
    *) fail "the first message does not ask the merge question again: $(cat "$TMP/agent-message" 2>/dev/null)" ;;
  esac
}

# With nothing committed since the pr step pushed its branch, a card
# waiting on its merge pushes nothing: the attachment names the repo as on
# origin, with its commit and no wip ref, and A's task goes all the same, as
# origin has its HEAD on the card's branch. B's worktree is at origin's
# commit, tracking it.
case_handover_takes_a_merge_waiting_card_with_nothing_to_push() {
  merge_wait_demo
  local out
  out=$("$E" task handover demo ABC-122 2>&1) || fail "task handover exited non-zero: $out"
  [ -z "$(origin_refs refs/ocnus)" ] || fail "pushed a wip ref with nothing to push: $(origin_refs refs/ocnus)"
  [ "$(jq -c '.metadata.repos' <<< "$(attachments_sent)")" = \
    "$(jq -cn --arg b "$BRANCH" --arg h "$ORIGIN_HEAD" '[{repo: "api", branch: $b, head: $h, wip: false, onOrigin: true}]')" ] ||
    fail "the attachment does not name the repo as on origin, with its commit and no wip ref: $(attachments_sent)"
  case $out in
    *"api: nothing to push, as origin's $BRANCH has every commit of it"*'Throwing away ABC-122'*'folder    tasks/abc-122-export-orders removed'*) ;;
    *) fail "did not say there was nothing to push, then throw the task away: $out" ;;
  esac
  [ ! -e "$BA" ] || fail "A's task is still there: $(ls -A "$BA" 2>&1)"
  ! has_branch "$HOME/Dev/api" "$BRANCH" || fail "A still has the task's branch"
  agent_stub claude
  out=$(as_b task pickup demo ABC-122 2>&1) || fail "task pickup exited non-zero: $out"
  [ "$(git -C "$BB/api" rev-parse HEAD 2>&1)" = "$ORIGIN_HEAD" ] || fail "B's worktree is not at origin's commit: $out"
  [ "$(git -C "$BB/api" rev-parse '@{upstream}' 2>&1)" = "$ORIGIN_HEAD" ] ||
    fail "B's branch does not track origin's: $(git -C "$BB/api" rev-parse '@{upstream}' 2>&1)"
}

# A card waiting on its merge with nothing to push leaves no wip ref behind
# either: one an earlier hand-off pushed, before the pr step pushed the
# branch, holds nothing origin's branch lacks, and the handover deletes it.
case_handover_of_a_merge_waiting_card_deletes_a_wip_ref_left_before() {
  merge_wait_demo
  local out
  git -C "$BA/api" push -q origin "HEAD~1:refs/ocnus/wip/$BRANCH" || fail "could not push the wip ref"
  out=$("$E" task handover demo ABC-122 2>&1) || { fail "task handover exited non-zero: $out"; return; }
  [ -z "$(origin_refs refs/ocnus)" ] || fail "left the wip ref an earlier hand-off pushed: $(origin_refs refs/ocnus): $out"
  [ "$(origin_refs "refs/heads/$BRANCH")" = "refs/heads/$BRANCH $ORIGIN_HEAD" ] ||
    fail "the handover moved origin's branch: $(origin_refs refs/heads)"
  case $out in
    *"api: nothing to push, as origin's $BRANCH has every commit of it"*"api: deleted refs/ocnus/wip/$BRANCH on origin"*'Handed over ABC-122'*) ;;
    *) fail "did not say there was nothing to push, then that it deleted the wip ref, then hand the card over: $out" ;;
  esac
}

# Make a commit on main in a clone of ORIGIN, and push it to origin's
# branch of the card, so that origin's branch is at a commit the card's work
# does not have, as once its pull request was brought up to date on GitHub.
# The commit goes in MOVED.
branch_moved() {
  git clone -q "$ORIGIN" "$TMP/other" && git -C "$TMP/other" fetch -q origin "$BRANCH" &&
    git -C "$TMP/other" checkout -q FETCH_HEAD &&
    git -C "$TMP/other" -c user.name=t -c user.email=t@t commit -q --allow-empty -m 'Merge main into the branch' &&
    git -C "$TMP/other" push -q origin "HEAD:refs/heads/$BRANCH" || fail "could not move origin's branch"
  MOVED=$(git -C "$TMP/other" rev-parse HEAD)
}

# Put B back as it was before it picked ABC-122 up, and the attachment as
# A's handover left it, $1, for another pickup in the same case.
b_forget() {
  git -C "$TMP/b-dev/api" worktree remove --force "$BB/api" 2>/dev/null || true
  rm -rf "$BB"
  git -C "$TMP/b-dev/api" worktree prune
  git -C "$TMP/b-dev/api" branch -q -D "$BRANCH" 2>/dev/null || true
  b_q "delete from handoffs where card = 'ABC-122'" >/dev/null
  printf '%s\n' "$1" > "$TMP/linear/attachment-ABC-122.json"
}

# What GitHub does to a card's branch while it waits on its merge never
# stops its pickup, which would leave it where no machine could take it.
# With origin's branch moved since the handover pushed a commit on top of
# it, as once the pull request was brought up to date on GitHub, B starts
# from the commit pushed, tracking origin's branch, and says git pull brings
# origin's commits in.
case_pickup_takes_a_card_whose_branch_moved_on_origin() {
  merge_wait_demo
  local out head
  commit_in "$BA/api" late.csv 'fix: a change asked for on the pull request'
  head=$(git -C "$BA/api" rev-parse HEAD)
  "$E" task handover demo ABC-122 >/dev/null 2>&1 || fail "task handover exited non-zero"
  branch_moved
  agent_stub claude
  out=$(as_b task pickup demo ABC-122 2>&1) || { fail "task pickup exited non-zero: $out"; return; }
  [ "$(git -C "$BB/api" rev-parse HEAD 2>&1)" = "$head" ] || fail "B's worktree is not at the commit A pushed: $out"
  [ "$(git -C "$BB/api" rev-parse '@{upstream}' 2>&1)" = "$MOVED" ] ||
    fail "B's branch does not track origin's, where it is now: $(git -C "$BB/api" rev-parse '@{upstream}' 2>&1)"
  case $out in
    *"api: origin's $BRANCH has commits that the commit mac-a pushed does not have"*'git pull brings them in'*'Picked up ABC-122 from mac-a'*) ;;
    *) fail "did not say origin's branch has commits B's lacks, and how to bring them in: $out" ;;
  esac
  [ -z "$(origin_refs refs/ocnus)" ] || fail "the wip ref is still on origin: $(origin_refs refs/ocnus)"
}

# With origin's branch deleted since the handover, as once its pull request
# has merged and GitHub deleted the branch, B picks the card up all the
# same, from the commit A pushed to the wip ref, on a branch that tracks
# nothing, saying so, and holds the card, so that its watch can record the
# merge.
case_pickup_takes_a_card_whose_branch_is_gone_from_origin() {
  merge_wait_demo
  local out head
  commit_in "$BA/api" late.csv 'fix: a change asked for on the pull request'
  head=$(git -C "$BA/api" rev-parse HEAD)
  "$E" task handover demo ABC-122 >/dev/null 2>&1 || fail "task handover exited non-zero"
  git -C "$ORIGIN" update-ref -d "refs/heads/$BRANCH"
  agent_stub claude
  out=$(as_b task pickup demo ABC-122 2>&1) || { fail "task pickup exited non-zero: $out"; return; }
  [ "$(git -C "$BB/api" branch --show-current 2>&1)" = "$BRANCH" ] || fail "B's worktree is not on $BRANCH: $out"
  [ "$(git -C "$BB/api" rev-parse HEAD 2>&1)" = "$head" ] || fail "B's worktree is not at the commit A pushed: $out"
  [ -z "$(git -C "$BB/api" config --get "branch.$BRANCH.remote")" ] ||
    fail "B's branch tracks a branch origin does not have: $(git -C "$BB/api" config --get-regexp '^branch\.')"
  [ "$(jq -c '[.machine, .released]' <<< "$(kept)")" = '["mac-b",false]' ] || fail "Linear does not have the card held by mac-b: $(kept)"
  case $out in
    *"api: origin no longer has $BRANCH"*'tracks nothing'*'Picked up ABC-122 from mac-a'*) ;;
    *) fail "did not say origin no longer has the branch, then pick the card up: $out" ;;
  esac
}

# With nothing pushed to a wip ref, and origin's branch deleted since the
# handover, B starts from the commit A's handover found on origin's
# branch, fetched by its hash: from the pull request's own ref, which GitHub
# keeps, and from origin's main once the pull request has merged there,
# where B's watch then records the merge and finishes the task. Where origin
# has the commit nowhere, as once git's gc has removed it, B starts from
# origin's main, without the card's commits, saying so.
case_pickup_finds_the_commit_of_a_card_whose_branch_is_gone() {
  merge_wait_demo
  local out before pr=https://github.com/acme/api/pull/7
  "$E" task handover demo ABC-122 >/dev/null 2>&1 || fail "task handover exited non-zero"
  before=$(kept)
  git -C "$ORIGIN" update-ref -d "refs/heads/$BRANCH"
  git -C "$ORIGIN" gc -q --prune=now
  agent_stub claude
  out=$(as_b task pickup demo ABC-122 2>&1) || { fail "with the commit nowhere, task pickup exited non-zero: $out"; return; }
  [ "$(git -C "$BB/api" rev-parse HEAD 2>&1)" = "$(git -C "$ORIGIN" rev-parse main)" ] ||
    fail "with the commit nowhere, B's worktree is not at origin's main: $out"
  case $out in
    *"api: origin has neither $BRANCH nor mac-a's commit of it, $ORIGIN_HEAD"*'without ABC-122'"'"'s commits'*) ;;
    *) fail "with the commit nowhere, did not say B's worktree lacks the card's commits: $out" ;;
  esac

  b_forget "$before"
  git -C "$HOME/Dev/api" push -q origin "$ORIGIN_HEAD:refs/pull/7/head" || fail "could not give origin the pull request's ref"
  out=$(as_b task pickup demo ABC-122 2>&1) || { fail "with the pull request's ref, task pickup exited non-zero: $out"; return; }
  [ "$(git -C "$BB/api" rev-parse HEAD 2>&1)" = "$ORIGIN_HEAD" ] ||
    fail "with the pull request's ref, B's worktree is not at A's commit: $out"
  case $out in *'neither'*) fail "with the pull request's ref, said the commit was nowhere: $out" ;; esac

  b_forget "$before"
  git -C "$ORIGIN" update-ref -d refs/pull/7/head
  git -C "$ORIGIN" update-ref refs/heads/main "$ORIGIN_HEAD"
  out=$(as_b task pickup demo ABC-122 2>&1) || { fail "merged into main, task pickup exited non-zero: $out"; return; }
  [ "$(git -C "$BB/api" rev-parse HEAD 2>&1)" = "$ORIGIN_HEAD" ] || fail "merged into main, B's worktree is not at A's commit: $out"
  herdr_as stopped
  core_terminals
  gh_answers api "$(pr_answer MERGED "$pr" 600)"
  out=$(HC_TERMINAL_ID=t9 as_b task merges --once 2>&1) || fail "B's pass exited non-zero: $out"
  [ "$(b_q "select step || ' ' || status || ' ' || coalesce(next, '') from handoffs where card = 'ABC-122' order by id desc limit 1")" = 'pr done merged' ] ||
    fail "B's watch did not record the merge: $(rows_of b) $out"
  [ ! -e "$BB" ] || fail "B's task is still there: $out"
}

# Once a card waiting on its merge is picked up, only the machine that has
# it watches its pull request. With it in conflict, A's watch asks GitHub
# nothing and wakes no agent, and B's wakes the card's agent in its tab
# there. Once it has merged, A's watch still asks nothing and records
# nothing, and B's records the merge and finishes the task.
case_only_the_machine_that_picked_a_card_up_watches_its_merge() {
  merge_wait_demo
  local pr=https://github.com/acme/api/pull/7 out rows
  "$E" task handover demo ABC-122 >/dev/null 2>&1 || fail "task handover exited non-zero"
  agent_stub claude
  as_b task pickup demo ABC-122 >/dev/null 2>&1 || fail "task pickup exited non-zero"
  [ -d "$BB/api" ] || { fail "B has no task for ABC-122"; return; }
  rows=$(a_q "select count(*) from handoffs where card = 'ABC-122'")
  # The fresh agent in the task's tab on B, its turn ended, seen through
  # herdr-core with the app closed.
  herdr_as stopped
  core_terminals abc-122-export-orders:t2
  hc_term t2 idle

  gh_answers api "$(pr_answer OPEN "$pr" 600 CONFLICTING)"
  : > "$TMP/hc-calls.log"; rm -f "$TMP/gh-calls.log"
  out=$(HC_TERMINAL_ID=t9 "$E" task merges --once 2>&1) || fail "A's pass exited non-zero: $out"
  [ "$(gh_count)" = 0 ] || fail "A's pass asked GitHub about the card: $(gh_calls)"
  [ -z "$(sends)" ] || fail "A's pass woke an agent: $(sends)"
  out=$(HC_TERMINAL_ID=t9 as_b task merges --once 2>&1) || fail "B's pass exited non-zero: $out"
  [ "$(gh_count)" = 1 ] || fail "B's pass did not ask GitHub once: $(gh_calls)"
  [ "$(sends)" = "send t2 ocnus-merges: $pr is in conflict with its default branch. Bring it up to date, as sdlc-pr says." ] ||
    fail "B's pass did not wake the card's agent: $(sends) $out"

  # GitHub merges it, as the human does: origin's main has its commits.
  git -C "$BB/api" push -q origin HEAD:main || fail "could not merge the branch into main"
  gh_reset
  gh_answers api "$(pr_answer MERGED "$pr" 600)"
  core_terminals
  : > "$TMP/hc-calls.log"
  out=$(HC_TERMINAL_ID=t9 "$E" task merges --once 2>&1) || fail "A's pass exited non-zero: $out"
  [ "$(gh_count)" = 0 ] || fail "A's pass asked GitHub about the card: $(gh_calls)"
  [ "$(a_q "select count(*) from handoffs where card = 'ABC-122'")" = "$rows" ] || fail "A's pass recorded something: $(rows_of)"
  out=$(HC_TERMINAL_ID=t9 as_b task merges --once 2>&1) || fail "B's pass exited non-zero: $out"
  [ "$(b_q "select step || ' ' || status || ' ' || coalesce(next, '') from handoffs where card = 'ABC-122' order by id desc limit 2")" = \
    "pr done merged
pr answered " ] || fail "B did not record the answer, then the merge: $(rows_of b) $out"
  [ ! -e "$BB" ] || fail "B's task is still there: $out"
  ! has_branch "$TMP/b-dev/api" "$BRANCH" || fail "B still has the task's branch: $out"
}

# --- tasks: taking a card from a machine that never released it -------------

# A records a hand-off of ABC-122 through ocnus, as an agent records one, the
# block $1, which holds the card in Linear on mac-a with its whole log.
a_hands() { printf '%s\n' "$1" | "$E" task handoff demo ABC-122 >/dev/null 2>&1 || fail "A's hand-off exited non-zero: $1"; }

# Each hand-off on A holds the card there in Linear, so B's pickup refuses
# it, saying how to take it. With --take, B takes it from mac-a, which never
# released it, saying what stays on mac-a: B holds it in Linear, from mac-a,
# and has every hand-off of A's, up to A's last, then opens its tab, picked
# up from mac-a.
case_pickup_takes_a_card_its_machine_never_released() {
  handover_demo
  local out
  a_hands 'step: plan
status: done
next: breakdown
summary: Revised the Plan.'
  [ "$(jq -c '[.machine, .released, .step]' <<< "$(kept)")" = '["mac-a",false,"plan"]' ] ||
    fail "A's hand-off did not hold the card on mac-a in Linear: $(kept)"
  refused b 'is held by mac-a, which has not released it' pickup demo ABC-122
  out=$(as_b task pickup demo ABC-122 --take 2>&1) || fail "task pickup --take exited non-zero: $out"
  case $out in
    *"Taking ABC-122 from mac-a, which holds it and has not released it: what mac-a recorded of it after its last hand-off, at "*", and any commits of it that mac-a had not pushed by then, stay on mac-a"*'Picked up ABC-122 from mac-a'*) ;;
    *) fail "did not say what stays on mac-a, then pick the card up: $out" ;;
  esac
  [ "$(jq -c '[.machine, .released, .from]' <<< "$(kept)")" = '["mac-b",false,"mac-a"]' ] ||
    fail "Linear does not have the card held by mac-b, from mac-a: $(kept)"
  [ "$(rows_of b)" = "$(rows_of a)" ] || fail "B does not have every hand-off of A's: $(rows_of b) / $(rows_of a)"
  [ "$(rows_of b | tail -n 1 | cut -d'|' -f2,5)" = 'plan|Revised the Plan.' ] || fail "B does not have A's last hand-off: $(rows_of b)"
  [ "$(jq -r '.argv | join(" ")' <<< "$(tab_opened)")" = "$REPO/cli/ocnus task restart demo ABC-122 --in-tab=write-up --picked-up=mac-a" ] ||
    fail "did not open the card's tab, picked up from mac-a: $(tab_opened)"
}

# A researched card approved on A, whose research task went at the
# approval, is taken as any card approved whose build phase has not started:
# B makes no research task, which would stop task start at the name it makes
# the card's task under, and starts its build phase, as task start starts
# it, which stops here at the card's type, research, so it opens no tab.
case_take_makes_no_research_task_for_an_approved_researched_card() {
  research_handover_demo
  local a=$HOME/.config/ocnus out
  # The whole card, with no sub-issue, as the take asks Linear for it.
  sliced_card_answer ABC-122 '{}' | jq -c '.data.issues.nodes[0] |= (.title = "How are orders exported"
    | .labels.nodes = [{name: "research", parent: {name: "Type"}}])' > "$TMP/linear/card.json"
  handover_row "$a" research answered
  handover_row "$a" research done define 'Approved all of them.'
  handover_row "$a" define done plan 'Wrote the Specification.'
  handover_row "$a" plan done breakdown 'Wrote the Plan.'
  a_hands 'step: breakdown
status: done
next: start
summary: Approved as one piece.'
  [ ! -e "$RA" ] || fail "A's approval did not throw its research task away: $(ls -A "$RA" 2>&1)"
  [ "$(jq -c '[.machine, .released, .step]' <<< "$(kept)")" = '["mac-a",false,"breakdown"]' ] ||
    fail "A's approval did not hold the card on mac-a in Linear: $(kept)"
  : > "$TMP/hc-calls.log"; : > "$TMP/herdr-calls.log"
  out=$(as_b task pickup demo ABC-122 --take 2>&1) || fail "task pickup --take exited non-zero: $out"
  [ ! -e "$RB" ] || fail "B made a research task for an approved card: $(ls -A "$RB" 2>&1)"
  case $out in *'Making task'*) fail "B made a task for an approved card: $out" ;; esac
  case $out in
    *'Picked up ABC-122 from mac-a'*'Starting ABC-122 here'*) ;;
    *) fail "did not take the approved researched card and start it: $out" ;;
  esac
  [ "$(tab_calls)" = 0 ] && [ "$(hc_runs)" = 0 ] || fail "opened a tab for the approved researched card: $(hc_calls) $(tab_opened)"
}

# A card approved on A, mac-a, whose build phase has not started, has no
# task to carry and no agent to start, so should mac-a be lost, B's take
# starts its build phase on B, as task start starts it, as a released
# card's pickup does (case_pickup_starts_a_released_approved_card), with
# nothing more run: its task on its branch, its build tab, whose agent
# builds it, and B's start row. The take starts it, not ocnus's watch, so
# it starts with the chain on or off: first ABC-122, whose log ends at its
# approval, as the approval holds a card, with the chain on; then ABC-123,
# a slice that mac-a holds from its approval with an empty log
# (holder_approve), with the chain off. Before this, the take started
# nothing, and said to run task start.
case_take_starts_an_approved_card() {
  handover_demo
  local row card chain lower out
  b_repo
  tab_closed
  typed_card_answer ABC-122 '{}' > "$TMP/linear/card-ABC-122.json"
  typed_card_answer ABC-123 '{}' > "$TMP/linear/card-ABC-123.json"
  a_hands "$(printf 'step: breakdown\nstatus: done\nnext: start\nsummary: Approved as one piece.')"
  [ "$(jq -c '[.machine, .released, .step]' <<< "$(kept)")" = '["mac-a",false,"breakdown"]' ] ||
    fail "A's approval did not hold the card on mac-a in Linear: $(kept)"
  b_approval | jq -c '.machine = "mac-a"' > "$TMP/linear/attachment-ABC-123.json"
  for row in 'ABC-122 on' 'ABC-123 off'; do
    read -r card chain <<< "$row"
    lower=$(printf '%s' "$card" | tr '[:upper:]' '[:lower:]')
    as_b chain "$chain" >/dev/null 2>&1 || fail "$card: chain $chain on B exited non-zero"
    : > "$TMP/hc-calls.log"; : > "$TMP/herdr-calls.log"
    out=$(as_b task pickup demo "$card" --take 2>&1) || fail "$card: the take exited non-zero: $out"
    [ "$(git -C "$TMP/b/spaces/demo/tasks/$lower-sliced/api" branch --show-current 2>&1)" = "feat/$lower-sliced" ] ||
      fail "$card: the take did not make its task on its branch: $(ls -A "$TMP/b/spaces/demo/tasks" 2>&1) $out"
    [ "$(tab_calls)" = 1 ] || fail "$card: the take did not open one tab: $(tab_calls) $out"
    [ "$(tab_opened | jq -r '.name')" = "$lower-sliced" ] &&
      [ "$(tab_opened | jq -r '.argv | join(" ")')" = "/bin/sh -c ocnus task build demo $card" ] ||
      fail "$card: the take did not open its build tab: $(tab_opened)"
    case $out in
      *"Taking $card from mac-a"*"Picked up $card from mac-a"*"Starting $card here"*"Opened task '$lower-sliced' on branch feat/$lower-sliced"*) ;;
      *) fail "$card: the take did not say it started the card: $out" ;;
    esac
    case $out in *'no tab was opened'* | *'was not started'*) fail "$card: the take said the card did not start: $out" ;; esac
    [ "$(b_q "select step || ' ' || status from handoffs where card = '$card' order by id desc limit 1")" = 'start done' ] ||
      fail "$card: B did not record its start: $(b_q "select step, status from handoffs where card = '$card'")"
  done
}

# A card approved on A, mac-a, whose build phase has not started, that B's
# take cannot start now is taken all the same: should mac-a be lost, B's
# take holds it on mac-b, from mac-a, with A's hand-offs, and starts its
# build phase, as task start starts it, which stops here, since B's space
# has no repo, so the take says why, and how to start it, and opens no tab:
# first ABC-122 itself, whose log ends at its approval, as the approval
# holds a card; then ABC-122 as a slice that mac-a holds from its approval
# with an empty log (holder_approve), which gives B no rows. Without
# --take, B's pickup refuses it. Before the take started such a card, it
# read one as a card in its write-up phase, and opened a write-up tab whose
# agent started it again from define.
case_take_says_how_to_start_an_approved_card_it_could_not() {
  handover_demo
  local out
  tab_closed
  sliced_card_answer ABC-122 '{}' > "$TMP/linear/card.json"
  a_hands "$(printf 'step: breakdown\nstatus: done\nnext: start\nsummary: Approved as one piece.')"
  [ "$(jq -c '[.machine, .step, .next]' <<< "$(kept)")" = '["mac-a","breakdown","start"]' ] ||
    fail "A's approval did not hold the card on mac-a in Linear: $(kept)"
  refused b 'is held by mac-a, which has not released it' pickup demo ABC-122
  : > "$TMP/hc-calls.log"; : > "$TMP/herdr-calls.log"
  out=$(as_b task pickup demo ABC-122 --take 2>&1) || fail "the take of the approved card exited non-zero: $out"
  case $out in
    *'Taking ABC-122 from mac-a'*'Picked up ABC-122 from mac-a'*"note      ABC-122 was not started: task start stopped: space 'demo' has no repos. Start it here with: ocnus task start demo ABC-122"*) ;;
    *) fail "did not take the approved card and say why it did not start, and how to start it: $out" ;;
  esac
  [ "$(jq -c '[.machine, .released, .from, .step, .next]' <<< "$(kept)")" = '["mac-b",false,"mac-a","breakdown","start"]' ] ||
    fail "Linear does not have the approved card held by mac-b, from mac-a: $(kept)"
  [ "$(rows_of b)" = "$(rows_of a)" ] || fail "B does not have every hand-off of A's: $(rows_of b) / $(rows_of a)"
  [ "$(tab_calls)" = 0 ] && [ "$(hc_runs)" = 0 ] || fail "opened a tab for the approved card: $(hc_calls) $(tab_opened)"
  # As a slice mac-a holds from its approval, with no hand-off of its own.
  b_q "delete from handoffs where card = 'ABC-122'" >/dev/null
  b_approval | jq -c '.machine = "mac-a"' > "$TMP/linear/attachment-ABC-122.json"
  : > "$TMP/hc-calls.log"; : > "$TMP/herdr-calls.log"
  out=$(as_b task pickup demo ABC-122 --take 2>&1) || fail "the take of the slice exited non-zero: $out"
  case $out in
    *'Picked up ABC-122 from mac-a'*"ABC-122 was not started: task start stopped: space 'demo' has no repos. Start it here with: ocnus task start demo ABC-122"*) ;;
    *) fail "did not take the slice and say why it did not start, and how to start it: $out" ;;
  esac
  [ "$(jq -c '[.machine, .released, .from, .step, .next, .log]' <<< "$(kept)")" = '["mac-b",false,"mac-a","breakdown","start","[]"]' ] ||
    fail "Linear does not have the slice held by mac-b, from mac-a: $(kept)"
  [ "$(rows_on b)" = 0 ] || fail "recorded rows on B from an empty log: $(rows_of b)"
  [ "$(tab_calls)" = 0 ] && [ "$(hc_runs)" = 0 ] || fail "opened a tab for the slice: $(hc_calls) $(tab_opened)"
}

# B approved ABC-122 and holds it from its approval, as b_approval has it,
# and A started it while Linear could not say so, as LAB-645 was started:
# A's first hand-off that can write Linear holds the card on mac-a, taken
# from mac-b. B leaves it alone from then on: B's task start refuses it,
# recording it as taken by mac-a, and makes no task, and B's watch, its
# catch-up due, starts nothing of it. Before LAB-666, A's hand-offs left
# the card held by mac-b, which would start it again.
case_a_card_started_over_another_machines_approval_is_left_alone_there() {
  handover_demo
  local a=$HOME/.config/ocnus out
  tab_closed
  b_repo
  typed_card_answer ABC-122 '{}' > "$TMP/linear/card.json"
  handover_row "$TMP/b" breakdown done start 'Approved.'
  b_approval > "$TMP/linear/attachment-ABC-122.json"
  a_q "delete from handoffs where card = 'ABC-122'" >/dev/null
  handover_row "$a" start done refresh
  a_hands 'step: refresh
status: done
next: build
summary: The Plan stands.'
  [ "$(jq -c '[.machine, .released, .step, .taken]' <<< "$(kept)")" = '["mac-a",false,"refresh",["mac-b"]]' ] ||
    fail "A's hand-off did not hold the card on mac-a, taken from mac-b: $(kept)"
  out=$(as_b task start demo ABC-122 2>&1) && fail "B's task start exited zero for a card A started: $out"
  case $out in
    *'ABC-122 was not started: ABC-122 was taken by mac-a at '*', and Linear has it held by mac-a now, so this machine leaves it alone: it is recorded here as handed over'*'Nothing was made.') ;;
    *) fail "B's task start did not say mac-a took the card: $out" ;;
  esac
  [ "$(b_q "select step || ' ' || status from handoffs where card = 'ABC-122' order by id desc limit 1")" = 'handover done' ] ||
    fail "B did not record the card as taken by mac-a: $(rows_of b)"
  [ -z "$(ls -A "$TMP/b/spaces/demo/tasks" 2>/dev/null)" ] || fail "B made a task: $(ls -A "$TMP/b/spaces/demo/tasks")"
  stub_gh
  OCNUS_HOME=$TMP/b space_team_made demo ABC
  linear_afresh
  waiting_page "[$(waiting_card ABC-122 Todo)]" > "$TMP/linear/1.json"
  : > "$TMP/hc-calls.log"; : > "$TMP/herdr-calls.log"
  out=$(HC_TERMINAL_ID=t9 as_b task merges --once 2>&1) || fail "B's watch exited non-zero: $out"
  case $out in
    *"Looking for the cards of 'demo' that are ready to start"*"ABC-122 was not started: it was handed over from 'demo' to another machine, which has it now"*) ;;
    *) fail "B's watch did not leave the card as taken: $out" ;;
  esac
  [ "$(b_q "select count(*) from handoffs where card = 'ABC-122' and step = 'start'")" = 0 ] || fail "B's watch started the card: $(rows_of b)"
  [ -z "$(ls -A "$TMP/b/spaces/demo/tasks" 2>/dev/null)" ] || fail "B's watch made a task: $(ls -A "$TMP/b/spaces/demo/tasks")"
  [ "$(tab_calls)" = 0 ] && [ "$(hc_runs)" = 0 ] || fail "B's watch opened a tab: $(hc_calls) $(tab_opened)"
  [ "$(jq -r .machine <<< "$(kept)")" = mac-a ] || fail "B changed the card's hold in Linear: $(kept)"
}

# --- tasks: a card this machine carried past its attachment -----------------

# ABC-122 carried past its attachment on A, as LAB-645 was: A has it at pr
# needs-human, with its task, as merge_wait_demo sets it up, and the
# attachment says mac-b has it at its approval, breakdown done with start
# next, with no repos and a log of mac-b's new, define, plan and breakdown
# rows, each recorded in 2020, before any of A's. A's rows, as rows_of has
# them, are in AHEAD_ROWS, and its newest id in AHEAD_LAST.
ahead_demo() {
  merge_wait_demo
  agent_stub claude
  AHEAD_ROWS=$(rows_of)
  AHEAD_LAST=$(a_q "select max(id) from handoffs")
}
# Have the attachment say mac-b holds ABC-122 as ahead_demo says, released
# when $1 is true, and A's hc and herdr logs start afresh.
#   ahead_attachment <true|false>
ahead_attachment() {
  jq -cn --argjson released "$1" '{machine: "mac-b", released: $released, at: "2020-01-02T10:04:00Z",
      step: "breakdown", status: "done", next: "start", repos: [],
      log: ([["new", "define"], ["define", "plan"], ["plan", "breakdown"], ["breakdown", "start"]] | to_entries
        | map({origin: "mac-b", id: (.key + 1), at: ("2020-01-02T10:0\(.key):00Z"), step: .value[0],
            status: "done", next: .value[1], summary: "Done on mac-b."}) | tojson)}' \
    > "$TMP/linear/attachment-ABC-122.json"
  : > "$TMP/hc-calls.log"; : > "$TMP/herdr-calls.log"
}

# A take of a card that this machine carried past its attachment, or a
# pickup of it once mac-b released it, leaves it where A's own hand-offs
# put it, as LAB-645's take did not: it adds none of mac-b's rows, which
# came before A's, says the hand-off it kept the card at and how many of
# mac-b's it left out, holds the card on mac-a, from mac-b, with A's log,
# and makes no task, opens no tab, starts nothing and does not say the
# chain will start it.
case_a_take_keeps_a_card_this_machine_carried_past_its_attachment() {
  ahead_demo
  local released args out
  for released in false true; do
    ahead_attachment "$released"
    args=(pickup demo ABC-122)
    [ "$released" = true ] || args+=(--take)
    out=$("$E" task "${args[@]}" 2>&1) || fail "task ${args[*]} exited non-zero: $out"
    [ "$(rows_of)" = "$AHEAD_ROWS" ] || fail "task ${args[*]} changed A's rows: $(rows_of)"
    [ "$(a_q "select count(*) from handoffs where id > $AHEAD_LAST or origin is not null")" = 0 ] ||
      fail "task ${args[*]} added rows to A: $(a_q "select id, origin, step, status from handoffs where id > $AHEAD_LAST")"
    case $out in
      *'Kept ABC-122 at its latest hand-off here, pr needs-human, recorded at '*': this machine carried it past its attachment in Linear, so the 4 hand-offs there that its log lacks, from mac-b, were not added'*) ;;
      *) fail "task ${args[*]} did not say the hand-off it kept the card at and how many it left out: $out" ;;
    esac
    case $out in
      *'Picked up'* | *'Making task'* | *'Start it here'* | *'With the chain on'* | *'Starting ABC-122'*)
        fail "task ${args[*]} said it picked the card up, made a task or would start it: $out" ;;
    esac
    [ "$(jq -c '[.machine, .released, .from, .step, .status]' <<< "$(kept)")" = '["mac-a",false,"mac-b","pr","needs-human"]' ] ||
      fail "task ${args[*]} did not hold the card on mac-a, from mac-b, at its pr hand-off: $(kept)"
    [ "$(jq -c '.log | fromjson | [length, (map(.origin) | unique)]' <<< "$(kept)")" = \
      "[$(a_q "select count(*) from handoffs where card = 'ABC-122'"),[\"mac-a\"]]" ] ||
      fail "task ${args[*]} did not put A's log in the attachment: $(kept)"
    # Only ocnus's watch is woken, as after any pickup.
    [ "$(tab_calls)" = 0 ] && [ "$(hc_calls | grep '^run ' | grep -vc -- '--name ocnus-merges ' || true)" = 0 ] ||
      fail "task ${args[*]} opened a tab: $(hc_calls | tr '\n' ';') $(tab_opened)"
    a_q "delete from handoffs where id > $AHEAD_LAST" >/dev/null
  done
}

# Once a take has kept a card at its pr hand-off, ocnus's watch here goes on
# with it from that hand-off: once its pull request has merged, it records
# the answer, then the merge, and nothing starts the card again.
case_the_watch_records_the_merge_of_a_card_a_take_kept() {
  ahead_demo
  local pr=https://github.com/acme/api/pull/7 out
  ahead_attachment false
  out=$("$E" task pickup demo ABC-122 --take 2>&1) || fail "task pickup --take exited non-zero: $out"
  git -C "$BA/api" push -q origin HEAD:main || fail "could not merge the branch into main"
  herdr_as stopped
  core_terminals
  gh_answers api "$(pr_answer MERGED "$pr" 600)"
  out=$(HC_TERMINAL_ID=t9 "$E" task merges --once 2>&1) || fail "the watch's pass exited non-zero: $out"
  out=$(a_q "select card || ' ' || step || ' ' || status || ' ' || coalesce(next, '-') from handoffs where id > $AHEAD_LAST order by id")
  [ "$out" = "ABC-122 pr answered -
ABC-122 pr done merged" ] || fail "the watch did not record the answer, then the merge, alone: $(tr '\n' ';' <<< "$out")"
}

# Run the case's copy of ocnus as the machine $1, a, b or c, with the
# arguments after it.
#   as_on <a|b|c> <argument>...
as_on() {
  local m=$1
  shift
  case $m in a) "$E" "$@" ;; b) as_b "$@" ;; *) OCNUS_HOME=$TMP/$m "$E" "$@" ;; esac
}
# One statement against the store of the machine $1, a, b or c.
q_on() {
  case $1 in a) a_q "$2" ;; b) b_q "$2" ;; *) sqlite3 -init /dev/null -batch "$TMP/$1/ocnus.db" "$2" 2>&1 ;; esac
}
# The ocnus folder of the machine $1, a, b or c.
home_of() { if [ "$1" = a ]; then printf '%s' "$HOME/.config/ocnus"; else printf '%s' "$TMP/$1"; fi; }

# Put the machines back as handover_demo left them, for another row of a
# case: ABC-122's rows go from every store, A has its new, define and plan
# rows again, and the attachment goes.
handover_afresh() {
  local m
  for m in a b c; do
    [ ! -f "$(home_of "$m")/ocnus.db" ] || q_on "$m" "delete from handoffs where card = 'ABC-122'" >/dev/null
  done
  rm -f "$TMP/linear/attachment-ABC-122.json"
  handover_row "$HOME/.config/ocnus" new done define 'Took the full write-up.'
  handover_row "$HOME/.config/ocnus" define done plan 'Wrote the Specification.'
  handover_row "$HOME/.config/ocnus" plan done breakdown 'Wrote the Plan.'
}

# A machine the card was taken from is never ahead of the log of a machine
# that went on with it, for a row it recorded after the take, before it
# saw it, with no key, so that no handover row follows it (holder_moved),
# though the row is dated after that machine's newest: once the card comes
# back, the machine taken from gets the row it lacks. Its rows:
#   took       B takes the card from A, so B's log holds A's rows;
#   took-back  B picks the card up from A, and A takes it back, so A's log
#              holds none of B's, and only the attachment's from names B;
#   passed-on  as took-back, then C picks the card up and hands it over,
#              which writes from anew, so only the attachment's taken
#              names B.
case_a_machine_taken_from_is_never_ahead() {
  handover_demo
  another_machine c
  local how x y out want
  for how in took took-back passed-on; do
    [ "$how" = took ] || handover_afresh
    tab_closed
    if [ "$how" = took ]; then
      x=a y=b
      a_hands 'step: plan
status: done
next: breakdown
summary: Revised the Plan.'
      as_b task pickup demo ABC-122 --take >/dev/null 2>&1 || fail "$how: the take on B exited non-zero"
    else
      x=b y=a
      "$E" task handover demo ABC-122 >/dev/null 2>&1 || fail "$how: the handover on A exited non-zero"
      as_b task pickup demo ABC-122 >/dev/null 2>&1 || fail "$how: the pickup on B exited non-zero"
      "$E" task pickup demo ABC-122 --take >/dev/null 2>&1 || fail "$how: the take on A exited non-zero"
    fi
    printf 'step: plan\nstatus: done\nnext: breakdown\nsummary: Stray on %s.\n' "$x" |
      LINEAR_API_KEY='' as_on "$x" task handoff demo ABC-122 >/dev/null 2>&1 || fail "$how: the stray hand-off on $x exited non-zero"
    [ "$(q_on "$x" "select summary from handoffs where card = 'ABC-122' order by id desc limit 1")" = "Stray on $x." ] ||
      fail "$how: $x's stray row is not its latest, with no handover after it: $(q_on "$x" "select step, status, summary from handoffs where card = 'ABC-122'")"
    q_on "$x" "update handoffs set at = '2099-01-01T00:00:00Z' where card = 'ABC-122' and summary = 'Stray on $x.'" >/dev/null
    handover_row "$(home_of "$y")" breakdown needs-human '' '' 'Approve ABC-122?' 'approve | change'
    tab_closed
    out=$(as_on "$y" task handover demo ABC-122 2>&1) || fail "$how: the handover on $y exited non-zero: $out"
    case $how in
      took) want='["mac-a",null,["mac-a","mac-b"]]' ;;
      took-back) want='["mac-b",null,["mac-a"]]' ;;
      passed-on)
        as_c task pickup demo ABC-122 >/dev/null 2>&1 || fail "$how: the pickup on C exited non-zero"
        tab_closed
        out=$(as_c task handover demo ABC-122 2>&1) || fail "$how: the handover on C exited non-zero: $out"
        want='["mac-a",["mac-b"],["mac-a"]]'
        ;;
    esac
    [ "$(jq -c '[.from, .taken, (.log | fromjson | map(.origin) | unique)]' <<< "$(kept)")" = "$want" ] ||
      fail "$how: the attachment does not name the machine taken from as $want: $(kept)"
    out=$(as_on "$x" task pickup demo ABC-122 2>&1) || fail "$how: the pickup on $x exited non-zero: $out"
    case $out in *'Kept ABC-122'*) fail "$how: $x kept the card at the row it recorded after the take: $out" ;; esac
    [ "$(q_on "$x" "select step || ' ' || status || ' ' || coalesce(question, '-') from handoffs where card = 'ABC-122' order by id desc limit 1")" = \
      'breakdown needs-human Approve ABC-122?' ] ||
      fail "$how: $x did not get $y's row: $(q_on "$x" "select step, status, question from handoffs where card = 'ABC-122'") $out"
  done
}

# A sliced card approved on A, mac-a, is built in its open sub-issues, not
# itself, so should mac-a be lost, B's take of the card takes with it each
# sub-issue that mac-a holds from its approval and has not started,
# ABC-123 and ABC-124: each is held on mac-b, from mac-a, with mac-b's
# Machine label alone, and its build phase starts, in order, as a released
# card's pickup starts it
# (case_pickup_starts_each_released_sub_issue_that_needs_no_other):
# ABC-123, which needs no other slice, with its task and build tab, and
# ABC-124, which ABC-123 blocks, held, as task start holds it, with no task,
# for ocnus's watch on B to start once ABC-123 is done. The card itself does
# not start. Before this, the take held the card alone, and named each
# sub-issue to take with --take.
case_take_starts_each_unstarted_sub_issue() {
  approved_demo '{"ABC-123":"Backlog","ABC-124":"Backlog"}' 'ABC-123 ABC-124'
  local out sub tasks=$TMP/b/spaces/demo/tasks
  b_repo
  tab_closed
  b_approval | jq -c '.machine = "mac-a"' > "$TMP/linear/attachment-ABC-122.json"
  typed_card_answer ABC-122 '{"ABC-123":"Backlog","ABC-124":"Backlog"}' > "$TMP/linear/card.json"
  blocked_card_answer ABC-123 'First slice' feat Backlog '{}' ABC-122 > "$TMP/linear/card-ABC-123.json"
  blocked_card_answer ABC-124 'Second slice' feat Backlog '{"ABC-123":{"status":"Backlog","parent":"ABC-122"}}' ABC-122 \
    > "$TMP/linear/card-ABC-124.json"
  : > "$TMP/hc-calls.log"; : > "$TMP/herdr-calls.log"
  out=$(as_b task pickup demo ABC-122 --take 2>&1) || fail "the take of the sliced card exited non-zero: $out"
  [ "$(jq -c '[.machine, .released, .from]' <<< "$(kept)")" = '["mac-b",false,"mac-a"]' ] ||
    fail "Linear does not have the sliced card held by mac-b, from mac-a: $(kept)"
  for sub in ABC-123 ABC-124; do
    [ "$(jq -c '[.machine, .released, .from]' <<< "$(held_meta "$sub")")" = '["mac-b",false,"mac-a"]' ] ||
      fail "Linear does not have $sub held by mac-b, from mac-a: $(held_meta "$sub")"
    [ "$(machine_label "$sub")" = mac-b ] || fail "$sub has not mac-b's Machine label alone: $(machine_label "$sub")"
  done
  [ "$(git -C "$tasks/abc-123-first-slice/api" branch --show-current 2>&1)" = feat/abc-123-first-slice ] ||
    fail "the take did not make ABC-123's task on its branch: $(ls -A "$tasks" 2>&1) $out"
  [ "$(tab_calls)" = 1 ] && [ "$(tab_opened | jq -r '.argv | join(" ")')" = '/bin/sh -c ocnus task build demo ABC-123' ] ||
    fail "the take did not open ABC-123's build tab alone: $(tab_calls) $(tab_opened)"
  [ -z "$(ls -d "$tasks"/abc-124-* "$tasks"/abc-122-* 2>/dev/null)" ] ||
    fail "the take made a task for ABC-124 or ABC-122: $(ls -A "$tasks")"
  case $out in
    *'Taking ABC-122 from mac-a'*'Picked up ABC-122 from mac-a'*'Picked up ABC-123 from mac-a'*'Picked up ABC-124 from mac-a'*'held      ABC-123 ABC-124, its sub-issues, which mac-a approved and had not started'*'Starting ABC-123, a slice of ABC-122, here'*"Opened task 'abc-123-first-slice'"*'Starting ABC-124, a slice of ABC-122, here'*'ABC-124 is held: a card that blocks it is not done yet, so no task was made for it.'*'blocker   ABC-123, in Backlog, blocks ABC-124'*) ;;
    *) fail "the take did not hold both sub-issues, start ABC-123 and hold ABC-124: $out" ;;
  esac
  case $out in *'Starting ABC-122 here'* | *'was not started:'* | *'no tab was opened'*) fail "the take started the card, or a sub-issue stopped: $out" ;; esac
}

# A take on B that stopped once it held the card and ABC-123, before their
# hand-offs were added, as when the store could not be written, is run
# again down the path of a card this machine holds, and takes ABC-123, which
# B holds by then, from mac-a, with an empty log, and ABC-124, which mac-a
# holds still, as the first would have, then starts each, as task start
# starts it, which stops here, since B's space has no repo.
case_take_run_again_takes_the_sub_issues() {
  approved_demo '{"ABC-123":"Backlog","ABC-124":"Backlog"}' 'ABC-123 ABC-124'
  local out sub
  tab_closed
  a_hands "$(printf 'step: breakdown\nstatus: done\nnext: start\nsummary: Approved in two slices.')"
  # The first take held the card and ABC-123 on mac-b, from mac-a, and
  # stopped there.
  kept | jq -c '.machine = "mac-b" | .released = false | .from = "mac-a"' > "$TMP/linear/attachment-ABC-122.new"
  mv "$TMP/linear/attachment-ABC-122.new" "$TMP/linear/attachment-ABC-122.json"
  b_approval | jq -c '.from = "mac-a"' > "$TMP/linear/attachment-ABC-123.json"
  b_approval | jq -c '.machine = "mac-a"' > "$TMP/linear/attachment-ABC-124.json"
  out=$(as_b task pickup demo ABC-122 --take 2>&1) || fail "the take run again exited non-zero: $out"
  for sub in ABC-123 ABC-124; do
    [ "$(jq -c '[.machine, .released, .from]' <<< "$(held_meta "$sub")")" = '["mac-b",false,"mac-a"]' ] ||
      fail "the take run again did not hold $sub for mac-b, from mac-a: $(held_meta "$sub")"
  done
  [ "$(b_q "select count(*) from handoffs where card = 'ABC-122' and step = 'breakdown'")" != 0 ] ||
    fail "the take run again did not add the card's hand-offs on B: $(b_q "select step, status from handoffs where card = 'ABC-122'")"
  case $out in
    *'held      ABC-123 ABC-124, its sub-issues, which mac-a approved and had not started'*"ABC-123, a slice of ABC-122, was not started: task start stopped: space 'demo' has no repos"*"ABC-124, a slice of ABC-122, was not started: task start stopped: space 'demo' has no repos"*) ;;
    *) fail "the take run again did not hold both sub-issues and start each: $out" ;;
  esac
}

# A sliced card approved on A, mac-a, is built in its open sub-issues, not
# itself, so should mac-a be lost, B's take of the card holds it on mac-b,
# from mac-a, and leaves each open sub-issue that mac-a did not approve and
# leave unstarted where it is: it takes none of them, makes no task for the
# card and opens no tab, and it names each and how to take it by itself, by
# who holds it in Linear: ABC-123, which mac-a holds and has started there,
# to take with --take; ABC-124, which mac-c holds and has not released, to
# hand over there, or to take should mac-c be lost too; ABC-125, which no
# machine holds, to start here; and ABC-126, which mac-c released, to pick
# up. Each sub-issue stays where it is.
case_take_leaves_a_sub_issue_another_machine_holds_or_that_started() {
  approved_demo '{"ABC-123":"Backlog","ABC-124":"Backlog","ABC-125":"Backlog","ABC-126":"Backlog"}' 'ABC-123'
  local out want started
  tab_closed
  b_approval | jq -c '.machine = "mac-a"' > "$TMP/linear/attachment-ABC-122.json"
  started='[{"origin":"mac-a","id":7,"at":"2026-12-08T11:00:00Z","step":"start","status":"done","next":"refresh"}]'
  b_approval | jq -c --arg log "$started" '.machine = "mac-a" | .step = "start" | .next = "refresh" | .log = $log' \
    > "$TMP/linear/attachment-ABC-123.json"
  b_approval | jq -c '.machine = "mac-c"' > "$TMP/linear/attachment-ABC-124.json"
  b_approval | jq -c '.machine = "mac-c" | .released = true' > "$TMP/linear/attachment-ABC-126.json"
  : > "$TMP/hc-calls.log"; : > "$TMP/herdr-calls.log"
  out=$(as_b task pickup demo ABC-122 --take 2>&1) || fail "the take of the sliced card exited non-zero: $out"
  case $out in
    *'Taking ABC-122 from mac-a'*'Picked up ABC-122 from mac-a'*'note      ABC-122 was not started, since its open sub-issues start in its place: ABC-123, ABC-124, ABC-125, ABC-126'*) ;;
    *) fail "did not take the sliced card and say its sub-issues start in its place: $out" ;;
  esac
  for want in \
    'note      ABC-123 is held by mac-a, which has not released it, and has started there, so it was not taken with ABC-122: take it here by itself with: ocnus task pickup demo ABC-123 --take' \
    'note      ABC-124 is held by mac-c, which has not released it, so it was left there: hand it over there with: ocnus task handover <space> ABC-124, then pick it up here with: ocnus task pickup demo ABC-124. Should mac-c be lost too, take it here with: ocnus task pickup demo ABC-124 --take' \
    'note      ABC-125 is held by no machine in Linear: start it here with: ocnus task start demo ABC-125' \
    'note      ABC-126 was released by mac-c: pick it up here with: ocnus task pickup demo ABC-126'; do
    case $out in *"$want"*) ;; *) fail "did not say: $want: $out" ;; esac
  done
  case $out in *'Starting ABC-12'* | *'held      '*) fail "took or started the card or a sub-issue: $out" ;; esac
  [ -z "$(ls -A "$TMP/b/spaces/demo/tasks" 2>/dev/null)" ] || fail "made a task for the sliced card: $(ls -A "$TMP/b/spaces/demo/tasks")"
  [ "$(tab_calls)" = 0 ] && [ "$(hc_runs)" = 0 ] || fail "opened a tab for the sliced card: $(hc_calls) $(tab_opened)"
  [ "$(jq -c '[.machine, .released, .from]' <<< "$(kept)")" = '["mac-b",false,"mac-a"]' ] ||
    fail "Linear does not have the sliced card held by mac-b, from mac-a: $(kept)"
  [ "$(jq -c '[.machine, .released, .step]' <<< "$(held_meta ABC-123)")" = '["mac-a",false,"start"]' ] ||
    fail "the take moved ABC-123 from mac-a: $(held_meta ABC-123)"
  [ "$(jq -c '[.machine, .released]' <<< "$(held_meta ABC-124)")" = '["mac-c",false]' ] ||
    fail "the take moved ABC-124 from mac-c: $(held_meta ABC-124)"
  [ "$(jq -c '[.machine, .released]' <<< "$(held_meta ABC-126)")" = '["mac-c",true]' ] ||
    fail "the take changed ABC-126, which mac-c released: $(held_meta ABC-126)"
  [ -z "$(held_meta ABC-125)" ] || fail "the take wrote an attachment for ABC-125: $(held_meta ABC-125)"
}

# --- an approved card, handed over with its sub-issues ----------------------

# ABC-122 approved on A, mac-a, as handover_demo sets it up, with its
# approval as its latest row in A's store, breakdown done with start next,
# and Linear's answer for the card, sliced into the sub-issues $1, as
# sliced_card_answer takes them, or into none when it is left out. Each
# open one that $2 names, a space between, mac-a holds from its approval,
# as holder_approve wrote it, with mac-a's Machine label on it, as on the
# card. Its write-up tab is open, its agent's turn ended.
#   approved_demo [<the sub-issues>] [<those mac-a holds>]
approved_demo() {
  local a=$HOME/.config/ocnus sub subs=${1:-} mine='[{"id":"machine-mac-a","name":"mac-a","parent":{"name":"Machine"}}]'
  [ -n "$subs" ] || subs='{}'
  handover_demo
  handover_row "$a" breakdown done start 'Approved.'
  sliced_card_answer ABC-122 "$subs" > "$TMP/linear/card.json"
  card_labels ABC-122 "$mine"
  for sub in ${2:-}; do
    b_approval | jq -c '.machine = "mac-a"' > "$TMP/linear/attachment-$sub.json"
    card_labels "$sub" "$mine"
  done
}

# The metadata the stand-in Linear keeps for the card $1's attachment.
held_meta() { cat "$TMP/linear/attachment-$1.json" 2>/dev/null; }

# A card approved and not started has no task and no agent at work, so
# --check says it can go, though its write-up agent is mid-turn, and its
# handover releases it, putting nothing away first: Linear has it released
# by mac-a at its approval, with its whole log, its latest row here is its
# handover, no task is made and nothing is sent to its agent. Its write-up
# session is put away once that turn ends, by a task close started
# detached in herdr-core, in the space's folder, as task start starts one.
# Before this card, task handover refused such a card.
case_handover_releases_an_approved_card_and_puts_its_write_up_away() {
  approved_demo
  local out run want
  close_term t1 working
  checked ready
  [ "$(checked_card)" = '["breakdown","done","start","write-up","working"]' ] ||
    fail "--check does not give the approval, in the write-up phase, with its agent working: $CHECKED"
  : > "$TMP/hc-calls.log"; : > "$TMP/herdr-calls.log"
  out=$("$E" task handover demo ABC-122 2>&1) || fail "task handover of the approved card exited non-zero: $out"
  [ "$(attachments_sent | jq -r .issueId)" = ABC-122 ] || fail "did not write ABC-122's attachment alone: $(attachments_sent)"
  [ "$(jq -c '[.machine, .released, .step, .status, .next, .repos, has("parent")]' <<< "$(kept)")" = \
    '["mac-a",true,"breakdown","done","start",[],false]' ] ||
    fail "Linear does not have the card released by mac-a at its approval: $(kept)"
  [ "$(jq -r '.log | fromjson | map(.step) | join(",")' <<< "$(kept)")" = new,define,plan,breakdown ] ||
    fail "the attachment does not carry the card's whole log: $(kept)"
  [ "$(a_q "select step || ' ' || status from handoffs where card = 'ABC-122' order by id desc limit 1")" = 'handover done' ] ||
    fail "the card's latest row is not its handover: $(rows_of)"
  [ -z "$(ls -A "$P/demo/tasks" 2>/dev/null)" ] || fail "made a task: $(ls -A "$P/demo/tasks")"
  [ -z "$(sends)" ] || fail "sent something to the agent: $(sends)"
  ! grep -q '^wait ' "$TMP/hc-calls.log" || fail "waited on the agent's turn: $(hc_calls)"
  [ "$(machine_label ABC-122)" = '' ] || fail "the card kept a Machine label: $(machine_label ABC-122)"
  run=$(grep -F '"ocnus-close-abc-122"' "$TMP/hc-runs.jsonl" 2>/dev/null)
  [ -n "$run" ] || { fail "did not start task close for the write-up session: $(cat "$TMP/hc-runs.jsonl" 2>&1) $out"; return; }
  want=$(jq -cn --arg e "$REPO/cli/ocnus" '[$e, "task", "close", "demo", "ABC-122", "--write-up"]')
  [ "$(jq -c '.[(index("--") + 1):]' <<< "$run")" = "$want" ] || fail "did not start task close demo ABC-122 --write-up: $run"
  jq -e --arg dir "$P/demo" '.[:index("--")] as $o | ($o | index("--bg")) and ($o | index("--no-parent"))
    and ($o | index("--rm")) and $o[($o | index("--cwd")) + 1] == $dir' <<< "$run" >/dev/null ||
    fail "task close was not started detached, in the space's folder: $run"
  case $out in
    *"Handed over ABC-122: Linear has it released by mac-a"*"write-up  ABC-122's write-up session is put away once its agent's turn ends"*'Pick it up on the other machine with: ocnus task pickup <space> ABC-122') ;;
    *) fail "did not say it handed the card over, its session is put away, and how to pick it up: $out" ;;
  esac
}

# The release of an approved card labelled before build, in the Handover
# group, as sdlc-breakdown runs it at the approval, takes that label off
# once the release reads back, sending removedLabelIds with it alone, and
# the card keeps its type, feat. The Machine label comes off on its own, as
# before. A label of that name in another group is left as it is. The
# question for the card's labels is within Linear's cap (question_cost).
case_handover_takes_the_before_build_label_off_an_approved_card() {
  approved_demo
  local out n cost
  card_labels ABC-122 '[{"id":"type-feat","name":"feat","parent":{"name":"Type"}},
    {"id":"handover-before-build","name":"before build","parent":{"name":"Handover"}},
    {"id":"other-before-build","name":"before build","parent":{"name":"Other"}},
    {"id":"machine-mac-a","name":"mac-a","parent":{"name":"Machine"}}]'
  tab_closed
  out=$("$E" task handover demo ABC-122 2>&1) || fail "task handover of the approved card exited non-zero: $out"
  [ "$(jq -r '.released' <<< "$(kept)")" = true ] || fail "the card is not released: $(kept)"
  [ "$(jq -c '[.[] | [.name, .parent.name]]' "$TMP/linear/labels-ABC-122.json")" = '[["feat","Type"],["before build","Other"]]' ] ||
    fail "the card does not have feat alone of its labels but the other group's: $(cat "$TMP/linear/labels-ABC-122.json")"
  [ "$(label_changes | tail -n 1)" = '{"id":"uuid-ABC-122","input":{"removedLabelIds":["handover-before-build"]}}' ] ||
    fail "did not take the before build label off with removedLabelIds alone: $(label_changes)"
  [ "$(label_changes | grep -c '')" = 2 ] || fail "did not change the labels twice, the Machine label and before build: $(label_changes)"
  case $out in *note*) fail "said a note: $out" ;; esac
  n=$(curl_calls | grep -n -F 'query HandoverLabel(' | head -n 1 | cut -d: -f1)
  if [ -z "$n" ]; then
    fail "did not ask Linear for the card's labels: $(curl_calls)"
  elif ! cost=$(sent_body "$n" | question_cost 2>&1); then
    fail "could not count what the question for the card's labels costs: $cost"
  elif [ "$cost" -gt 10000 ]; then
    fail "the question for the card's labels costs $cost points, over Linear's cap of 10000"
  fi
}

# The release of an approved card with no before build label changes no
# label but its Machine label.
case_handover_takes_off_no_other_label() {
  approved_demo
  local out
  card_labels ABC-122 '[{"id":"type-feat","name":"feat","parent":{"name":"Type"}},
    {"id":"machine-mac-a","name":"mac-a","parent":{"name":"Machine"}}]'
  tab_closed
  out=$("$E" task handover demo ABC-122 2>&1) || fail "task handover of the approved card exited non-zero: $out"
  [ "$(label_changes)" = '{"id":"uuid-ABC-122","input":{"removedLabelIds":["machine-mac-a"]}}' ] ||
    fail "changed another label than the Machine label: $(label_changes)"
}

# A sliced card's handover, at the chain's question as at its approval,
# releases each open sub-issue with it: ABC-123 and ABC-124, which mac-a
# holds from its approval, and ABC-125, which its approval could not hold.
# Each reads back released by mac-a at the approval, with ABC-122 as its
# parent, and none of them, nor the card, keeps a Machine label. ABC-124,
# which mac-a took from mac-c, which had it from mac-d, keeps both in taken,
# so that neither counts as ahead of its log (holder_took). ABC-126,
# canceled, is left as it is. Its tab is closed, so nothing is put away.
case_handover_releases_each_sub_issue_of_an_approved_card() {
  approved_demo '{"ABC-123":"Backlog","ABC-124":"Todo","ABC-125":"Backlog","ABC-126":"Canceled"}' 'ABC-123 ABC-124'
  local out sub want
  jq -c '.from = "mac-c" | .taken = ["mac-d"]' <<< "$(held_meta ABC-124)" > "$TMP/linear/attachment-ABC-124.json"
  handover_row "$HOME/.config/ocnus" start needs-human '' '' 'Start it anyway?' 'start | wait'
  tab_closed
  out=$("$E" task handover demo ABC-122 2>&1) || fail "task handover of the sliced card exited non-zero: $out"
  for sub in ABC-123 ABC-124 ABC-125; do
    want=null
    [ "$sub" != ABC-124 ] || want='["mac-c","mac-d"]'
    [ "$(jq -c '[.machine, .released, .parent, .step, .status, .next, .repos, .log, .from, .taken]' <<< "$(held_meta "$sub")")" = \
      "[\"mac-a\",true,\"ABC-122\",\"breakdown\",\"done\",\"start\",[],\"[]\",null,$want]" ] ||
      fail "Linear does not have $sub released by mac-a with ABC-122, taken from $want: $(held_meta "$sub")"
    [ "$(machine_label "$sub")" = '' ] || fail "$sub kept a Machine label: $(machine_label "$sub")"
  done
  [ -z "$(held_meta ABC-126)" ] || fail "wrote the canceled ABC-126: $(held_meta ABC-126)"
  [ "$(jq -c '[.machine, .released, .step, .status]' <<< "$(kept)")" = '["mac-a",true,"start","needs-human"]' ] ||
    fail "Linear does not have the card released by mac-a at the chain's question: $(kept)"
  [ "$(machine_label ABC-122)" = '' ] || fail "the card kept a Machine label: $(machine_label ABC-122)"
  [ "$(hc_runs)" = 0 ] || fail "started something for a closed tab: $(hc_calls)"
  case $out in *'released  ABC-123 ABC-124 ABC-125, its sub-issues, with it'*) ;;
    *) fail "did not say which sub-issues it released: $out" ;; esac
}

# A sliced card's handover stops, writing nothing, when a sub-issue cannot
# go with it: ABC-123 has started here, and mac-b holds ABC-124. ABC-123
# has started here still once it was built and handed over alone, its rows
# ending in that handover and its attachment released by mac-a with its log
# and its repo, which the release would write over; and it has started when
# its attachment carries them, though this machine has no row of it. And
# when Linear cannot be asked for the sub-issues.
case_handover_refuses_an_approved_card_whose_sub_issue_cannot_go() {
  approved_demo '{"ABC-123":"Todo","ABC-124":"Backlog"}' ABC-123
  local built
  tab_closed
  a_q "insert into handoffs (at, space, card, step, status, next) values ('2026-12-08T09:00:00Z', 'demo', 'ABC-123', 'start', 'done', 'refresh')" >/dev/null
  b_approval > "$TMP/linear/attachment-ABC-124.json"
  refused a 'ABC-123 has started here' handover demo ABC-122
  refused a 'ABC-124 is held by mac-b in Linear' handover demo ABC-122
  [ "$(machine_label ABC-122)" = mac-a ] || fail "took the card's Machine label off: $(machine_label ABC-122)"
  rm -f "$TMP/linear/attachment-ABC-124.json"
  a_q "insert into handoffs (at, space, card, step, status, next) values ('2026-12-08T10:00:00Z', 'demo', 'ABC-123', 'build', 'done', 'review');
    insert into handoffs (at, space, card, step, status) values ('2026-12-08T11:00:00Z', 'demo', 'ABC-123', 'handover', 'done');" >/dev/null
  built='{"machine":"mac-a","released":true,"at":"2026-12-08T11:00:00Z","step":"build","status":"done","next":"review","repos":[{"repo":"api","branch":"feat/abc-123-x","head":"abc","wip":true}],"log":"[{\"origin\":\"mac-a\",\"id\":1,\"step\":\"start\"}]"}'
  printf '%s\n' "$built" > "$TMP/linear/attachment-ABC-123.json"
  refused a 'ABC-123 has started here' handover demo ABC-122
  [ "$(held_meta ABC-123)" = "$built" ] || fail "changed the attachment of ABC-123, built and handed over: $(held_meta ABC-123)"
  a_q "delete from handoffs where card = 'ABC-123'" >/dev/null
  refused a 'ABC-123 has started, as its attachment in Linear shows, at build done' handover demo ABC-122
  [ "$(held_meta ABC-123)" = "$built" ] || fail "changed the attachment of ABC-123, built elsewhere: $(held_meta ABC-123)"
  printf '%s\n' '{"errors":[{"message":"Linear is down for maintenance"}]}' > "$TMP/linear/card.json"
  refused a "Linear could not be asked for ABC-122's sub-issues" handover demo ABC-122
}

# B's pickup of a sliced card A released at its approval holds the card and
# each sub-issue A released with it for mac-b, the card from mac-a and each
# sub-issue with no machine it came from, ABC-124 still naming mac-c, which
# A took it from, among those it was taken from, with mac-b's
# Machine label on each, and opens no write-up tab. Then it starts each
# sub-issue, as task start starts it, which stops here, since B's space has
# no repo: the pickup says why, and how to start each, and goes on to the
# next. The take of an approved card, which was never released, takes with
# it each sub-issue the machine it was taken from approved and had not
# started (case_take_starts_each_unstarted_sub_issue).
case_pickup_holds_a_released_card_and_its_sub_issues() {
  approved_demo '{"ABC-123":"Backlog","ABC-124":"Backlog"}' 'ABC-123 ABC-124'
  local out sub want
  jq -c '.from = "mac-c"' <<< "$(held_meta ABC-124)" > "$TMP/linear/attachment-ABC-124.json"
  tab_closed
  "$E" task handover demo ABC-122 >/dev/null 2>&1 || fail "A's handover exited non-zero"
  : > "$TMP/hc-calls.log"; : > "$TMP/herdr-calls.log"
  out=$(as_b task pickup demo ABC-122 2>&1) || fail "B's pickup exited non-zero: $out"
  [ "$(jq -c '[.machine, .released, .from, .step, .next]' <<< "$(kept)")" = '["mac-b",false,"mac-a","breakdown","start"]' ] ||
    fail "Linear does not have the card held by mac-b, from mac-a: $(kept)"
  for sub in ABC-122 ABC-123 ABC-124; do
    [ "$(machine_label "$sub")" = mac-b ] || fail "$sub has not mac-b's Machine label alone: $(machine_label "$sub")"
  done
  for sub in ABC-123 ABC-124; do
    want=null
    [ "$sub" != ABC-124 ] || want='["mac-c"]'
    [ "$(jq -c '[.machine, .released, has("from"), .step, .next, has("parent"), .taken]' <<< "$(held_meta "$sub")")" = \
      "[\"mac-b\",false,false,\"breakdown\",\"start\",false,$want]" ] ||
      fail "Linear does not have $sub held by mac-b, with no machine it came from, taken from $want: $(held_meta "$sub")"
  done
  case $out in
    *'held      ABC-123 ABC-124, its sub-issues, which mac-a released with it'*'Starting ABC-123, a slice of ABC-122, here'*"ABC-123, a slice of ABC-122, was not started: task start stopped: space 'demo' has no repos. Start it here with: ocnus task start demo ABC-123"*'Starting ABC-124, a slice of ABC-122, here'*"ABC-124, a slice of ABC-122, was not started: task start stopped: space 'demo' has no repos. Start it here with: ocnus task start demo ABC-124"*) ;;
    *) fail "did not say it held the sub-issues, and why each did not start, and how to start it: $out" ;;
  esac
  case $out in *'no tab was opened'*) fail "said it opened no tab, as before it started the sub-issues: $out" ;; esac
  [ "$(tab_calls)" = 0 ] && [ "$(hc_runs)" = 0 ] || fail "opened a tab for the approved card: $(hc_calls) $(tab_opened)"
}

# The card $1's answer, as sliced_card_answer gives it with the sub-issues
# $2, of the type feat, as task start reads it to name the card's branch.
typed_card_answer() {
  sliced_card_answer "$1" "$2" | jq -c '.data.issues.nodes[0].labels.nodes = [{name: "feat", parent: {name: "Type"}}]'
}

# The repo api in B's space demo, cloned from a bare origin, for task start
# on B to make a task of.
b_repo() {
  make_git_repo "$TMP/b-dev/api"
  OCNUS_HOME=$TMP/b space_repo_made demo "$TMP/b-dev/api"
}

# B's pickup of a card of one piece that A approved and released starts its
# build phase on B, as task start starts it, with nothing more run: its task
# on its branch, and its build tab, whose agent builds it, with no write-up
# tab. Before this, the pickup opened no tab, and said to run task start.
case_pickup_starts_a_released_approved_card() {
  approved_demo
  local out task=$TMP/b/spaces/demo/tasks/abc-122-sliced
  b_repo
  typed_card_answer ABC-122 '{}' > "$TMP/linear/card.json"
  tab_closed
  "$E" task handover demo ABC-122 >/dev/null 2>&1 || fail "A's handover exited non-zero"
  : > "$TMP/hc-calls.log"; : > "$TMP/herdr-calls.log"
  out=$(as_b task pickup demo ABC-122 2>&1) || fail "B's pickup exited non-zero: $out"
  [ "$(git -C "$task/api" branch --show-current 2>&1)" = feat/abc-122-sliced ] ||
    fail "B's pickup did not make ABC-122's task on its branch: $(ls -A "$TMP/b/spaces/demo/tasks" 2>&1) $out"
  [ "$(tab_calls)" = 1 ] || fail "B's pickup did not open one tab: $(tab_calls) $out"
  [ "$(tab_opened | jq -r '.name')" = abc-122-sliced ] && [ "$(tab_opened | jq -r '.argv | join(" ")')" = '/bin/sh -c ocnus task build demo ABC-122' ] ||
    fail "B's pickup did not open ABC-122's build tab: $(tab_opened)"
  case $out in *'Picked up ABC-122 from mac-a'*'Starting ABC-122 here'*"Opened task 'abc-122-sliced' on branch feat/abc-122-sliced"*) ;;
    *) fail "B's pickup did not say it started ABC-122: $out" ;; esac
  case $out in *'no tab was opened'* | *'was not started'*) fail "B's pickup said ABC-122 did not start: $out" ;; esac
  [ "$(b_q "select step || ' ' || status from handoffs where card = 'ABC-122' order by id desc limit 1")" = 'start done' ] ||
    fail "B did not record ABC-122's start: $(b_q "select step, status from handoffs where card = 'ABC-122'")"
}

# B's pickup of a sliced card A approved and released starts each sub-issue
# that needs no other slice, ABC-123, with its task and build tab, and
# leaves the one that needs it, ABC-124, which ABC-123 blocks, held, as
# task start holds it, with no task, for ocnus's watch on B to start once
# ABC-123 is done.
case_pickup_starts_each_released_sub_issue_that_needs_no_other() {
  approved_demo '{"ABC-123":"Backlog","ABC-124":"Backlog"}' 'ABC-123 ABC-124'
  local out tasks=$TMP/b/spaces/demo/tasks
  b_repo
  typed_card_answer ABC-122 '{"ABC-123":"Backlog","ABC-124":"Backlog"}' > "$TMP/linear/card.json"
  blocked_card_answer ABC-123 'First slice' feat Backlog '{}' ABC-122 > "$TMP/linear/card-ABC-123.json"
  blocked_card_answer ABC-124 'Second slice' feat Backlog '{"ABC-123":{"status":"Backlog","parent":"ABC-122"}}' ABC-122 \
    > "$TMP/linear/card-ABC-124.json"
  tab_closed
  "$E" task handover demo ABC-122 >/dev/null 2>&1 || fail "A's handover exited non-zero"
  : > "$TMP/hc-calls.log"; : > "$TMP/herdr-calls.log"
  out=$(as_b task pickup demo ABC-122 2>&1) || fail "B's pickup exited non-zero: $out"
  [ "$(git -C "$tasks/abc-123-first-slice/api" branch --show-current 2>&1)" = feat/abc-123-first-slice ] ||
    fail "B's pickup did not make ABC-123's task on its branch: $(ls -A "$tasks" 2>&1) $out"
  [ "$(tab_calls)" = 1 ] && [ "$(tab_opened | jq -r '.argv | join(" ")')" = '/bin/sh -c ocnus task build demo ABC-123' ] ||
    fail "B's pickup did not open ABC-123's build tab alone: $(tab_calls) $(tab_opened)"
  [ -z "$(ls -d "$tasks"/abc-124-* "$tasks"/abc-122-* 2>/dev/null)" ] ||
    fail "B's pickup made a task for ABC-124 or ABC-122: $(ls -A "$tasks")"
  case $out in
    *'Starting ABC-123, a slice of ABC-122, here'*"Opened task 'abc-123-first-slice'"*'Starting ABC-124, a slice of ABC-122, here'*'ABC-124 is held: a card that blocks it is not done yet, so no task was made for it.'*'blocker   ABC-123, in Backlog, blocks ABC-124'*) ;;
    *) fail "B's pickup did not start ABC-123 and hold ABC-124: $out" ;;
  esac
  case $out in *'was not started'*) fail "B's pickup said a sub-issue stopped: $out" ;; esac
}

# A pickup on B that stopped once it held the card, before its hand-offs
# were added, as when the store could not be written, is run again down
# the path of a card this machine holds, and holds each sub-issue A
# released with the card then, as the first would have.
case_pickup_run_again_holds_the_sub_issues() {
  approved_demo '{"ABC-123":"Backlog","ABC-124":"Backlog"}' 'ABC-123 ABC-124'
  local out sub
  tab_closed
  "$E" task handover demo ABC-122 >/dev/null 2>&1 || fail "A's handover exited non-zero"
  # The first pickup held the card on mac-b, from mac-a, and stopped there.
  kept | jq -c '.machine = "mac-b" | .released = false | .from = "mac-a"' > "$TMP/linear/attachment-ABC-122.new"
  mv "$TMP/linear/attachment-ABC-122.new" "$TMP/linear/attachment-ABC-122.json"
  out=$(as_b task pickup demo ABC-122 2>&1) || fail "B's pickup run again exited non-zero: $out"
  for sub in ABC-123 ABC-124; do
    [ "$(jq -c '[.machine, .released, has("parent")]' <<< "$(held_meta "$sub")")" = '["mac-b",false,false]' ] ||
      fail "the pickup run again did not hold $sub for mac-b: $(held_meta "$sub")"
  done
  case $out in *'held      ABC-123 ABC-124, its sub-issues, which mac-a released with it'*) ;;
    *) fail "the pickup run again did not say it held the sub-issues: $out" ;; esac
}

# A card's sub-issues go round and come back whole: A hands ABC-122 over
# with ABC-123 and ABC-124, B picks it up, and A, looking at ABC-123 while
# B has it, records nothing of it, since B took nothing from A. A handover
# row A has of ABC-123 all the same, as one a sub-issue picked up alone
# leaves, goes once A picks the card up again from B, so that A's pickup
# names it to start, and A can hand the card over once more.
case_handover_and_pickup_bring_the_sub_issues_back() {
  approved_demo '{"ABC-123":"Backlog","ABC-124":"Backlog"}' 'ABC-123 ABC-124'
  local out
  tab_closed
  "$E" task handover demo ABC-122 >/dev/null 2>&1 || fail "A's handover exited non-zero"
  as_b task pickup demo ABC-122 >/dev/null 2>&1 || fail "B's pickup exited non-zero"
  "$E" task resume demo ABC-123 >/dev/null 2>&1 || true
  [ "$(a_q "select count(*) from handoffs where card = 'ABC-123'")" = 0 ] ||
    fail "A recorded a row of ABC-123, which it released: $(a_q "select step, status from handoffs where card = 'ABC-123'")"
  a_q "insert into handoffs (at, space, card, step, status, summary) values ('2026-12-08T09:00:00Z', 'demo', 'ABC-123', 'handover', 'done', 'Taken by mac-b.')" >/dev/null
  out=$(as_b task handover demo ABC-122 2>&1) || fail "B's handover exited non-zero: $out"
  [ "$(jq -c '[.machine, .released, .parent]' <<< "$(held_meta ABC-123)")" = '["mac-b",true,"ABC-122"]' ] ||
    fail "B did not release ABC-123 with the card: $(held_meta ABC-123)"
  out=$("$E" task pickup demo ABC-122 2>&1) || fail "A's pickup exited non-zero: $out"
  case $out in *'ocnus task start demo ABC-123'*) ;; *) fail "A's pickup did not name ABC-123 to start: $out" ;; esac
  [ "$(a_q "select count(*) from handoffs where card = 'ABC-123'")" = 0 ] ||
    fail "A's pickup left its handover row of ABC-123: $(a_q "select step, status from handoffs where card = 'ABC-123'")"
  out=$("$E" task handover demo ABC-122 2>&1) || fail "A's handover once more exited non-zero: $out"
  [ "$(jq -c '[.machine, .released, .parent]' <<< "$(held_meta ABC-123)")" = '["mac-a",true,"ABC-122"]' ] ||
    fail "A did not release ABC-123 once more: $(held_meta ABC-123)"
}

# B holds a sub-issue A released with its card, but drops no handover row
# of it from an earlier run of it on B: B's rows of ABC-124 end start, then
# handover, from a run that went elsewhere, and the pickup leaves them, and
# says why task start on B refuses it, where dropping the handover would
# leave the start its latest row.
case_pickup_keeps_an_earlier_run_of_a_sub_issue() {
  approved_demo '{"ABC-123":"Backlog","ABC-124":"Backlog"}' 'ABC-123 ABC-124'
  local out
  tab_closed
  "$E" task handover demo ABC-122 >/dev/null 2>&1 || fail "A's handover exited non-zero"
  # B's store, made as an agent's hand-off of ABC-9 makes it, with no key.
  printf 'step: define\nstatus: done\nnext: plan\nsummary: Done.\n' | LINEAR_API_KEY='' OCNUS_HOME=$TMP/b "$E" task handoff demo ABC-9 >/dev/null ||
    fail "could not make B's hand-off store"
  b_q "insert into handoffs (at, space, card, step, status, next) values ('2026-12-07T09:00:00Z', 'demo', 'ABC-124', 'start', 'done', 'refresh');
    insert into handoffs (at, space, card, step, status) values ('2026-12-07T10:00:00Z', 'demo', 'ABC-124', 'handover', 'done');" >/dev/null
  out=$(as_b task pickup demo ABC-122 2>&1) || fail "B's pickup exited non-zero: $out"
  [ "$(b_q "select group_concat(step, ',') from (select step from handoffs where card = 'ABC-124' order by id)")" = start,handover ] ||
    fail "B's pickup changed ABC-124's earlier rows: $(b_q "select step from handoffs where card = 'ABC-124'")"
  [ "$(jq -c '[.machine, .released]' <<< "$(held_meta ABC-124)")" = '["mac-b",false]' ] ||
    fail "B's pickup did not hold ABC-124: $(held_meta ABC-124)"
  case $out in *'ABC-124 is held by mac-b in Linear now, unstarted, but this machine has rows of an earlier run of it'*) ;;
    *) fail "B's pickup did not say ABC-124's earlier rows stand in task start's way: $out" ;; esac
}

# A build card is taken from what A's last hand-off left on origin: each
# hand-off on A pushed the task's commits to the wip ref and named them in
# the attachment, so B's task starts at that commit, and a commit A made
# after it stays on A. Once B holds it, A's next resume sees mac-b in
# Linear, records the card as handed over and stops, leaving A's task as it
# was and naming the commit origin lacks; a second resume finds the card
# handed over.
case_take_makes_a_build_card_from_its_last_hand_off_and_a_sees_it() {
  build_handover_demo
  local out head dir flags
  tab_closed
  a_hands 'step: build
status: done
next: review
summary: Built the export.'
  head=$(git -C "$BA/api" rev-parse HEAD)
  [ "$(origin_refs refs/ocnus)" = "refs/ocnus/wip/$BRANCH $head" ] ||
    fail "A's hand-off did not push the task's commit to the wip ref: $(origin_refs refs/ocnus)"
  commit_in "$BA/api" late.csv 'feat: after the last hand-off'
  out=$(as_b task pickup demo ABC-122 --take 2>&1) || fail "task pickup --take exited non-zero: $out"
  dir=$(cd -P "$BB" 2>/dev/null && pwd) || { fail "B has no task for ABC-122: $out"; return; }
  [ "$(git -C "$dir/api" rev-parse HEAD)" = "$head" ] ||
    fail "B's task is not at the commit of A's last hand-off: $(git -C "$dir/api" log --oneline -3)"
  [ "$(rows_of b)" = "$(rows_of a)" ] || fail "B does not have every hand-off of A's: $(rows_of b) / $(rows_of a)"
  [ -z "$(origin_refs refs/ocnus)" ] || fail "the wip ref is still on origin: $(origin_refs refs/ocnus)"

  out=$("$E" task resume demo ABC-122 2>&1) && fail "A's resume exited zero once mac-b took the card: $out"
  case $out in
    *'ABC-122 was taken by mac-b at '*', and Linear has it held by mac-b now, so this machine leaves it alone: it is recorded here as handed over'*'Nothing was resumed.') ;;
    *) fail "A's resume did not say mac-b took the card: $out" ;;
  esac
  [ "$(a_q "select step || ' ' || status from handoffs where card = 'ABC-122' order by id desc limit 1")" = 'handover done' ] ||
    fail "A did not record the card as handed over: $(a_q "select step, status from handoffs where card = 'ABC-122'")"
  flags=$(a_q "select flags from handoffs where card = 'ABC-122' order by id desc limit 1")
  [ "$flags" = "$(taken_left "$BA")" ] || fail "the moved row's flags do not name the task and the commit origin lacks: $flags"
  [ -f "$BA/api/late.csv" ] && has_branch "$HOME/Dev/api" "$BRANCH" || fail "A's task was not left as it was"
  [ "$(jq -c '[.machine, .released]' <<< "$(kept)")" = '["mac-b",false]' ] || fail "A wrote in Linear: $(kept)"
  out=$("$E" task resume demo ABC-122 2>&1) && fail "A's second resume exited zero: $out"
  case $out in *'ABC-122 was handed over to another machine'*) ;; *) fail "A's second resume did not find the card handed over: $out" ;; esac
}

# A pre-push hook that fails, in A's repo and in B's, loses a take nothing:
# A's build hand-off still pushes the task's commit to the wip ref, B's
# take makes its task at that commit, and deletes the wip ref.
case_take_goes_past_a_failing_pre_push_hook() {
  build_handover_demo
  local out head
  tab_closed
  failing_pre_push "$HOME/Dev/api"
  failing_pre_push "$TMP/b-dev/api"
  a_hands 'step: build
status: done
next: review
summary: Built the export.'
  head=$(git -C "$BA/api" rev-parse HEAD)
  [ "$(origin_refs refs/ocnus)" = "refs/ocnus/wip/$BRANCH $head" ] ||
    fail "the failing pre-push hook stopped A's hand-off from pushing the task's commit to the wip ref: $(origin_refs refs/ocnus)"
  out=$(as_b task pickup demo ABC-122 --take 2>&1) || { fail "task pickup --take exited non-zero: $out"; return; }
  [ "$(git -C "$BB/api" rev-parse HEAD 2>&1)" = "$head" ] ||
    fail "B's task is not at the commit of A's last hand-off: $(git -C "$BB/api" log --oneline -3 2>&1): $out"
  [ -z "$(origin_refs refs/ocnus)" ] || fail "the failing pre-push hook stopped the take's delete of the wip ref: $(origin_refs refs/ocnus): $out"
}

# A take reads an attachment that may be older than origin's wip ref, as
# when A's last hand-off pushed a commit but could not write Linear, so a
# wip ref of a repo whose entry says it has none may hold work the
# attachment never named. B leaves that one on origin, saying so, and
# deletes one whose commit B's task has, as one left at the default branch.
case_take_leaves_a_wip_ref_whose_commit_it_lacks() {
  build_handover_demo
  local out before later main
  tab_closed
  git -C "$BA/api" reset -q --hard origin/main
  a_hands 'step: build
status: done
next: review
summary: Built nothing yet.'
  [ "$(jq -c '.repos | map(.wip)' <<< "$(kept)")" = '[false]' ] || fail "A's hand-off did not name the repo with no wip ref: $(kept)"
  before=$(kept)
  # A's next hand-off pushed its commit, but did not write the attachment.
  commit_in "$BA/api" later.csv 'feat: after the attachment was written'
  later=$(git -C "$BA/api" rev-parse HEAD)
  git -C "$BA/api" push -q origin "HEAD:refs/ocnus/wip/$BRANCH" || fail "could not push the wip ref"
  out=$(as_b task pickup demo ABC-122 --take 2>&1) || { fail "task pickup --take exited non-zero: $out"; return; }
  [ "$(origin_refs refs/ocnus)" = "refs/ocnus/wip/$BRANCH $later" ] ||
    fail "deleted a wip ref holding a commit B's task lacks: $(origin_refs refs/ocnus): $out"
  case $out in
    *"origin's refs/ocnus/wip/$BRANCH in api is at $later, which none of these has"*'so it was left'*) ;;
    *) fail "did not say it left the wip ref, and why: $out" ;;
  esac
  case $out in *"api: deleted refs/ocnus/wip/$BRANCH"*) fail "said it deleted the wip ref: $out" ;; esac
  # Left at a commit the default branch has, it holds nothing, and goes.
  b_forget "$before"
  main=$(git -C "$ORIGIN" rev-parse main)
  git -C "$ORIGIN" update-ref "refs/ocnus/wip/$BRANCH" "$main"
  out=$(as_b task pickup demo ABC-122 --take 2>&1) || { fail "the second take exited non-zero: $out"; return; }
  [ -z "$(origin_refs refs/ocnus)" ] || fail "left a wip ref at a commit the default branch has: $(origin_refs refs/ocnus): $out"
  case $out in *"api: deleted refs/ocnus/wip/$BRANCH on origin"*) ;; *) fail "did not say it deleted the wip ref: $out" ;; esac
}

# The wip ref a take left, at a commit only A had, holds no hand-off of
# B's, so B neither pushes over it nor deletes it: B's next build hand-off
# leaves it, skips the push of B's commit, saying so, and leaves the
# attachment naming none of the task's repos, since B's commit is on no ref
# of origin's, and B's handover refuses the card, naming it, before it
# changes anything. So a take from B, once B is lost, refuses the card, as
# LAB-492 has it refuse one whose commits never reached origin, rather than
# make the task without B's work.
case_a_hand_off_after_a_take_leaves_a_wip_ref_its_branch_never_had() {
  build_handover_demo
  local out later
  tab_closed
  git -C "$BA/api" reset -q --hard origin/main
  a_hands 'step: build
status: done
next: review
summary: Built nothing yet.'
  commit_in "$BA/api" later.csv 'feat: after the attachment was written'
  later=$(git -C "$BA/api" rev-parse HEAD)
  git -C "$BA/api" push -q origin "HEAD:refs/ocnus/wip/$BRANCH" || fail "could not push the wip ref"
  as_b task pickup demo ABC-122 --take >/dev/null 2>&1 || { fail "task pickup --take exited non-zero"; return; }
  commit_in "$BB/api" b.csv 'feat: on B'
  out=$(printf 'step: build\nstatus: done\nnext: review\nsummary: Built it on B.\n' | as_b task handoff demo ABC-122 2>&1) ||
    fail "B's hand-off exited non-zero: $out"
  [ "$(origin_refs refs/ocnus)" = "refs/ocnus/wip/$BRANCH $later" ] ||
    fail "B's hand-off moved or deleted the wip ref holding A's commit: $(origin_refs refs/ocnus): $out"
  case $out in
    *"origin's refs/ocnus/wip/$BRANCH is at $later, a commit $BRANCH here never had"*'so it was left'*) ;;
    *) fail "B's hand-off did not say it left the wip ref, and why: $out" ;;
  esac
  [ "$(jq -c '[.machine, .step, .repos]' <<< "$(kept)")" = '["mac-b","build",[]]' ] ||
    fail "the attachment names a repo whose commits B did not push: $(kept)"
  case $out in *"ABC-122's attachment in Linear names none of its task's repos"*) ;; *) fail "B's hand-off did not say the attachment names no repos: $out" ;; esac
  refused b "origin's refs/ocnus/wip/$BRANCH is at $later, a commit $BRANCH here never had" handover demo ABC-122
  [ "$(origin_refs refs/ocnus)" = "refs/ocnus/wip/$BRANCH $later" ] || fail "B's handover moved the wip ref: $(origin_refs refs/ocnus)"
  # B is lost: A's take refuses the card, which B's commit never left.
  rm -rf "$BA"
  git -C "$HOME/Dev/api" worktree prune
  refused a "ABC-122 is in its build phase, at build done, then review, but its attachment in Linear names none of its task's repos: its commits never reached origin, since no hand-off on mac-b could push them there" \
    pickup demo ABC-122 --take
}

# A hand-off that leaves a take's wip ref, but has nothing to push, as once
# B's branch is on origin as the pr step pushes it, skips no push: the
# attachment names the repo on origin's branch as before, and a take from B,
# once B is lost, makes the task from origin's branch, with B's commit.
case_a_hand_off_after_a_take_names_a_repo_with_nothing_to_push() {
  build_handover_demo
  local out later mine
  tab_closed
  git -C "$BA/api" reset -q --hard origin/main
  a_hands 'step: build
status: done
next: review
summary: Built nothing yet.'
  commit_in "$BA/api" later.csv 'feat: after the attachment was written'
  later=$(git -C "$BA/api" rev-parse HEAD)
  git -C "$BA/api" push -q origin "HEAD:refs/ocnus/wip/$BRANCH" || fail "could not push the wip ref"
  as_b task pickup demo ABC-122 --take >/dev/null 2>&1 || { fail "task pickup --take exited non-zero"; return; }
  commit_in "$BB/api" b.csv 'feat: on B'
  mine=$(git -C "$BB/api" rev-parse HEAD)
  git -C "$BB/api" push -q --no-verify origin "HEAD:refs/heads/$BRANCH" || fail "could not push B's branch"
  out=$(printf 'step: build\nstatus: done\nnext: review\nsummary: Built it on B.\n' | as_b task handoff demo ABC-122 2>&1) ||
    fail "B's hand-off exited non-zero: $out"
  [ "$(origin_refs refs/ocnus)" = "refs/ocnus/wip/$BRANCH $later" ] ||
    fail "B's hand-off moved or deleted the wip ref holding A's commit: $(origin_refs refs/ocnus): $out"
  [ "$(jq -c '[.machine, (.repos | map([.repo, .head, .wip, .onOrigin]))]' <<< "$(kept)")" = "[\"mac-b\",[[\"api\",\"$mine\",false,true]]]" ] ||
    fail "the attachment does not name api on origin's branch, with nothing to push: $(kept)"
  case $out in *"names none of its task's repos"*) fail "B's hand-off said the attachment names no repos, with nothing to push: $out" ;; esac
  # B is lost: A's take makes the task from origin's branch, with B's commit.
  rm -rf "$BA"
  git -C "$HOME/Dev/api" worktree prune
  git -C "$HOME/Dev/api" branch -q -D "$BRANCH"
  out=$("$E" task pickup demo ABC-122 --take 2>&1) || { fail "A's take exited non-zero: $out"; return; }
  [ "$(git -C "$BA/api" rev-parse HEAD 2>&1)" = "$mine" ] || fail "A's task is not at B's commit: $(git -C "$BA/api" log --oneline -3 2>&1): $out"
}

# A card B took from A while A still had it, as once A was thought lost: A's
# handover finds that mac-b holds it before it puts anything away, records
# the card as handed over, and stops, so that mac-b's hold stands. No /exit
# is sent, nothing is written in Linear or pushed to origin, and A's task is
# left as it is. B goes on with the card as its own.
case_handover_stops_at_a_card_another_machine_took() {
  build_handover_demo
  local out
  tab_closed
  a_hands 'step: build
status: done
next: review
summary: Built the export.'
  out=$(as_b task pickup demo ABC-122 --take 2>&1) || fail "B's take exited non-zero: $out"
  # A's build tab is open again, with its agent's turn ended.
  core_terminals abc-122-export-orders:t1
  herdr_tabs abc-122-export-orders:t1
  close_term t1 idle; close_term t1 shell after-send
  : > "$TMP/hc-calls.log"; : > "$TMP/herdr-calls.log"
  rm -f "$TMP/curl-calls.log"
  out=$("$E" task handover demo ABC-122 2>&1) && fail "A's handover exited zero once mac-b took the card: $out"
  case $out in
    *'ABC-122 was taken by mac-b at '*', and Linear has it held by mac-b now, so this machine leaves it alone: it is recorded here as handed over'*'Nothing was handed over.') ;;
    *) fail "A's handover did not say mac-b took the card: $out" ;;
  esac
  [ -z "$(sends)" ] || fail "A's handover put the build session away: $(sends)"
  [ -z "$(attachments_sent)" ] || fail "A's handover wrote in Linear: $(attachments_sent)"
  [ "$(jq -c '[.machine, .released, .from]' <<< "$(kept)")" = '["mac-b",false,"mac-a"]' ] ||
    fail "Linear no longer has the card held by mac-b, from mac-a: $(kept)"
  [ -z "$(origin_refs refs/ocnus)" ] || fail "A's handover pushed to origin: $(origin_refs refs/ocnus)"
  case $(a_q "select step || ' ' || status || ' ' || summary from handoffs where card = 'ABC-122' order by id desc limit 1") in
    'handover done Taken by mac-b at '*) ;;
    *) fail "A did not record the card as handed over: $(a_q "select step, status, summary from handoffs where card = 'ABC-122'")" ;;
  esac
  [ -f "$BA/api/orders.csv" ] && has_branch "$HOME/Dev/api" "$BRANCH" || fail "A's task was not left as it was"
  printf 'step: review\nstatus: done\nnext: pr\nsummary: Reviewed it on B.\n' | as_b task handoff demo ABC-122 >/dev/null 2>&1 ||
    fail "B's hand-off exited non-zero"
  [ "$(b_q "select step from handoffs where card = 'ABC-122' order by id desc limit 1")" = review ] ||
    fail "B recorded the card as handed over: $(b_q "select step, summary from handoffs where card = 'ABC-122'")"
  [ "$(jq -c '[.machine, .released, .step]' <<< "$(kept)")" = '["mac-b",false,"review"]' ] ||
    fail "B's hand-off did not hold the card on mac-b: $(kept)"
}

# A build card whose hand-offs on A could not push its commits, as from a
# repo with no origin, has an attachment that names none of its task's
# repos. B's take refuses it, saying its commits never reached origin and to
# hand it over on mac-a once mac-a is back, rather than open a write-up
# session for a card in its build phase: no tab opens, nothing is written in
# Linear, no row is recorded and no task is made. Before LAB-492, B took it
# as a write-up card.
case_take_refuses_a_build_card_whose_attachment_names_no_repos() {
  build_handover_demo
  git -C "$HOME/Dev/api" remote remove origin
  a_hands 'step: build
status: done
next: review
summary: Built the export.'
  [ "$(jq -c '[.machine, .released, .step, .repos]' <<< "$(kept)")" = '["mac-a",false,"build",[]]' ] ||
    fail "A's hand-off did not hold the card at its build step with no repos in Linear: $(kept)"
  refused b "ABC-122 is in its build phase, at build done, then review, but its attachment in Linear names none of its task's repos: its commits never reached origin, since no hand-off on mac-a could push them there (each hand-off's note on mac-a says why), so its task cannot be made here. ABC-122 stays on mac-a: once mac-a is back, hand it over there with: ocnus task handover <space> ABC-122. Nothing was changed." \
    pickup demo ABC-122 --take
  [ ! -e "$BB" ] || fail "B made a task for the card it refused: $(ls -A "$BB" 2>&1)"
}

# A slice whose attachment says it is in a stack of slices in words alone,
# as each hand-off on a machine with an ocnus from before LAB-538 wrote it,
# carries no record of the stack, which this machine could not rebuild. So
# B's take refuses it, saying so, and changes nothing.
case_take_refuses_a_slice_whose_stack_is_in_words_alone() {
  build_handover_demo
  a_hands 'step: build
status: done
next: review
summary: Built the export.'
  jq -c '.stack = "ABC-122 is stacked on ABC-121 (see: ocnus task stack demo ABC-122)."' <<< "$(kept)" > "$TMP/linear/attachment-ABC-122.new" &&
    mv "$TMP/linear/attachment-ABC-122.new" "$TMP/linear/attachment-ABC-122.json"
  refused b "ABC-122 is in a stack of slices on mac-a, as its last hand-off there wrote in Linear at " pickup demo ABC-122 --take
  refused b 'ABC-122 is stacked on ABC-121 (see: ocnus task stack demo ABC-122). But that hand-off carries no record of the stack, as mac-a'"'"'s ocnus wrote none, so the stack cannot be rebuilt here from it' \
    pickup demo ABC-122 --take
  [ ! -e "$BB" ] || fail "B made a task for the stacked slice: $(ls -A "$BB" 2>&1)"
}

# --- tasks: handing a stack of slices over -----------------------------------

# Record a hand-off of the card $1 of demo straight into A's store: the step
# $2, the status $3, what comes next $4, and the question $5, each left
# empty when it is not given. None of them may hold a '.
#   slice_row <card> <step> <status> [<next>] [<question>]
slice_row() {
  a_q "insert into handoffs (at, space, card, step, status, next, summary, question, options)
    values ('$(date -u +%Y-%m-%dT%H:%M:%SZ)', 'demo', '$1', '$2', '$3', nullif('${4:-}', ''), 'Did the $2 step.',
      nullif('${5:-}', ''), case when '${5:-}' = '' then null else 'merged | stop here' end);" >/dev/null ||
    fail "could not record $1's $2 row on A"
}

# A stack of three slices of ABC-100 on A, as handover_demo sets the two
# machines up, with stacking on in each and each tab closed. ABC-121 is at
# the bottom, on S1, its task's worktree SA1 cut from origin's main once
# ABC-120, the slice below it, had merged; ABC-122 is on S2, its worktree
# SA2 cut from S1; and ABC-123 is on S3, its worktree SA3 cut from S2; each
# with a commit of its own. ABC-121's and ABC-122's branches are on origin,
# with their pull requests waiting on the human, and ABC-123 has built, with
# review next. The stacks table has each slice on the slice below, as a
# stacked start records it, ABC-121 on main. Linear has each slice, as a
# card sliced from none. The space has the repo api on
# each machine, A's at ~/Dev/api and B's at $TMP/b-dev/api, both cloned from
# one bare origin, ORIGIN, which each reaches as GitHub's acme/api. SB1, SB2
# and SB3 are where B's worktrees go.
stack_handover_demo() {
  local r c
  handover_demo
  tab_closed
  git config --global user.name t
  git config --global user.email t@t
  a_q "delete from handoffs where card = 'ABC-122'" >/dev/null
  make_git_repo "$HOME/Dev/api"
  ORIGIN=$HOME/Dev/api.origin.git
  git clone -q "$ORIGIN" "$TMP/b-dev/api" || fail "could not clone api for B"
  for r in "$HOME/Dev/api" "$TMP/b-dev/api"; do
    git -C "$r" config "url.$ORIGIN.insteadOf" https://github.com/acme/api.git
    git -C "$r" remote set-url origin https://github.com/acme/api.git
  done
  space_repo_made demo "$HOME/Dev/api"
  OCNUS_HOME=$TMP/b space_repo_made demo "$TMP/b-dev/api"
  "$E" stack on >/dev/null || fail "could not turn stacking on on A"
  as_b stack on >/dev/null || fail "could not turn stacking on on B"
  S1=feat/abc-121-first-slice S2=feat/abc-122-second-slice S3=feat/abc-123-third-slice
  SA1=$P/demo/tasks/abc-121-first-slice/api SA2=$P/demo/tasks/abc-122-second-slice/api SA3=$P/demo/tasks/abc-123-third-slice/api
  SB1=$TMP/b/spaces/demo/tasks/abc-121-first-slice/api SB2=$TMP/b/spaces/demo/tasks/abc-122-second-slice/api
  SB3=$TMP/b/spaces/demo/tasks/abc-123-third-slice/api
  git -C "$HOME/Dev/api" worktree add -q --no-track -b "$S1" "$SA1" origin/main || fail "could not make ABC-121's task"
  commit_in "$SA1" one.txt 'feat: the first slice'
  git -C "$SA1" push -q -u origin "$S1" || fail "could not push $S1"
  git -C "$HOME/Dev/api" worktree add -q --no-track -b "$S2" "$SA2" "$S1" || fail "could not make ABC-122's task"
  commit_in "$SA2" two.txt 'feat: the second slice'
  git -C "$SA2" push -q -u origin "$S2" || fail "could not push $S2"
  git -C "$HOME/Dev/api" worktree add -q --no-track -b "$S3" "$SA3" "$S2" || fail "could not make ABC-123's task"
  commit_in "$SA3" three.txt 'feat: the third slice'
  slice_row ABC-120 pr done merged
  for c in ABC-121 ABC-122 ABC-123; do
    slice_row "$c" breakdown done start
    slice_row "$c" start done refresh
    slice_row "$c" build done review
  done
  slice_row ABC-121 pr needs-human '' 'Merge https://github.com/acme/api/pull/7.'
  for c in ABC-121 ABC-122 ABC-123; do sliced_card_answer "$c" '{}' > "$TMP/linear/card-$c.json"; done
  slice_row ABC-122 pr needs-human '' 'Merge https://github.com/acme/api/pull/8.'
  a_q "create table if not exists stacks (space text not null, card text not null, repo text not null,
      below text not null, base text not null, sha text not null, at text not null, onto text, lease text,
      primary key (space, card, repo));
    insert into stacks (space, card, repo, below, base, sha, at) values
      ('demo', 'ABC-121', 'api', 'ABC-120', 'main', '$(head_of "$HOME/Dev/api" origin/main)', '2026-12-01T09:30:00Z'),
      ('demo', 'ABC-122', 'api', 'ABC-121', '$S1', '$(head_of "$SA1")', '2026-12-01T09:40:00Z'),
      ('demo', 'ABC-123', 'api', 'ABC-122', '$S2', '$(head_of "$SA2")', '2026-12-01T09:50:00Z');" >/dev/null
  : > "$TMP/hc-calls.log"; : > "$TMP/herdr-calls.log"
}

# The metadata of the ocnus attachment the stand-in Linear keeps for the
# card $1, as JSON, or nothing.
kept_of() { cat "$TMP/linear/attachment-$1.json" 2>/dev/null; }

# What `task stack demo <card> --json` says of each slice, on A, or with b
# as $1, on B, a line each.
stacks_on() {
  local c
  for c in ABC-121 ABC-122 ABC-123; do
    if [ "$1" = b ]; then as_b task stack demo "$c" --json 2>&1; else "$E" task stack demo "$c" --json 2>&1; fi
  done
}

# Handing over the slice in the middle of a stack hands over every slice of
# it that has not ended, the bottom first: each slice's commits that origin
# lacks go to its wip ref, each attachment reads released by A with the
# slice's whole log, its repos and the stack's record, which names the
# three slices and the slice's own rows, each slice's latest row is its
# handover, and each task is thrown away. ABC-120, the slice below that has
# merged, is left as it was, and nothing is written for it, but ABC-121's
# attachment carries its merge, as A recorded it. Then A's watch
# leaves the stack alone: a pass rebases, pushes and moves nothing, wakes no
# agent and records nothing, with stacking on.
case_handover_of_a_slice_hands_over_the_whole_stack() {
  stack_handover_demo
  local out c n heads before
  heads="$(head_of "$SA1") $(head_of "$SA2") $(head_of "$SA3")"
  before=$(a_q "select count(*) from handoffs where card = 'ABC-120'")
  out=$("$E" task handover demo ABC-122 2>&1) || fail "task handover exited non-zero: $out"
  case $out in
    'Handing over the stack of ABC-121, ABC-122 and ABC-123 from mac-a, as ABC-122 is in it'*'Handed over ABC-121'*'Handed over ABC-122'*'Handed over ABC-123'*'ocnus task pickup <space> ABC-122, which picks up every slice of it') ;;
    *) fail "did not say it handed over each slice of the stack, the bottom first: $out" ;;
  esac
  [ "$(attachments_sent | jq -r '.issueId' | paste -sd' ' -)" = 'ABC-121 ABC-122 ABC-123' ] ||
    fail "did not write each slice's attachment once, the bottom first: $(attachments_sent | jq -c '.issueId')"
  n=0
  for c in ABC-121 ABC-122 ABC-123; do
    n=$((n + 1))
    [ "$(jq -c '[.machine, .released, .stack.cards, (.stack.rows | map(.below)), (.log | fromjson | map(.step))]' <<< "$(kept_of "$c")" 2>&1)" = \
      "$(jq -cn --arg c "$c" '["mac-a", true, ["ABC-121", "ABC-122", "ABC-123"],
        [{"ABC-121": "ABC-120", "ABC-122": "ABC-121", "ABC-123": "ABC-122"}[$c]],
        (if $c == "ABC-123" then ["breakdown", "start", "build"] else ["breakdown", "start", "build", "pr"] end)]')" ] ||
      fail "$c's attachment does not read released by mac-a, with the stack, its row and its log: $(kept_of "$c")"
    [ "$(jq -r '.repos[0].head' <<< "$(kept_of "$c")")" = "$(cut -d' ' -f"$n" <<< "$heads")" ] ||
      fail "$c's attachment does not name its commit: $(kept_of "$c")"
    [ "$(jq -c '.stack.merged | map([.card, .row.next])' <<< "$(kept_of "$c")")" = \
      "$(if [ "$c" = ABC-121 ]; then echo '[["ABC-120","merged"]]'; else echo '[]'; fi)" ] ||
      fail "$c's attachment does not carry the merge of its slice below alone when it has merged: $(kept_of "$c")"
    [ "$(a_q "select step || ' ' || status from handoffs where card = '$c' order by id desc limit 1")" = 'handover done' ] ||
      fail "$c's latest row is not its handover: $(a_q "select step, status from handoffs where card = '$c'")"
  done
  [ "$(origin_refs refs/ocnus)" = "refs/ocnus/wip/$S3 $(cut -d' ' -f3 <<< "$heads")" ] ||
    fail "origin does not have ABC-123's work alone at its wip ref: $(origin_refs refs/ocnus)"
  [ ! -e "$P/demo/tasks/abc-121-first-slice" ] && [ ! -e "$P/demo/tasks/abc-122-second-slice" ] &&
    [ ! -e "$P/demo/tasks/abc-123-third-slice" ] || fail "a slice's task is still there: $(ls -A "$P/demo/tasks" 2>&1)"
  [ "$(a_q "select count(*) from handoffs where card = 'ABC-120'")" = "$before" ] && [ -z "$(kept_of ABC-120)" ] ||
    fail "something was recorded or written of ABC-120, which has merged"

  # A's watch, with stacking on, leaves the stack alone.
  stub_gh
  : > "$TMP/hc-calls.log"
  before=$(a_q "select count(*) from handoffs")
  heads=$(git -C "$ORIGIN" for-each-ref --format='%(refname) %(objectname)')
  out=$(HC_TERMINAL_ID=t9 "$E" task merges --once 2>&1) || fail "A's pass exited non-zero: $out"
  [ "$(git -C "$ORIGIN" for-each-ref --format='%(refname) %(objectname)')" = "$heads" ] ||
    fail "A's pass pushed something: $(git -C "$ORIGIN" for-each-ref)"
  [ "$(a_q "select count(*) from handoffs")" = "$before" ] || fail "A's pass recorded something: $out"
  [ -z "$(sends)" ] || fail "A's pass woke an agent: $(sends)"
  [ -z "$(gh_calls | grep '^pr edit ' || true)" ] || fail "A's pass moved a pull request: $(gh_calls)"
}

# A stack is handed over all or none: with an untracked file in the top
# slice's task, a handover of the bottom slice is refused, naming the top
# slice and the file, before any session is put away, with nothing pushed
# or written in Linear and every task left as it was. --check of the bottom
# slice says the same of the stack: refused, with the stack's slices and a
# why that names the top slice under its ID. Once the file is gone, the
# stack can go.
case_handover_of_a_stack_is_all_or_nothing() {
  stack_handover_demo
  local out
  echo notes > "$SA3/notes.txt"
  rm -f "$TMP/curl-calls.log"
  out=$("$E" task handover demo ABC-121 2>&1) && fail "task handover exited zero with the top slice not clean: $out"
  case $out in
    *"ABC-123's task, tasks/abc-123-third-slice, cannot be handed over as it is:"*'notes.txt'*'ABC-121 is in a stack of slices with ABC-122 and ABC-123, which is handed over whole, so no slice of it was handed over. Nothing was changed.') ;;
    *) fail "did not refuse the stack, naming the top slice and the file: $out" ;;
  esac
  [ -z "$(attachments_sent)" ] || fail "wrote in Linear: $(attachments_sent)"
  [ -z "$(origin_refs refs/ocnus)" ] || fail "pushed a wip ref: $(origin_refs refs/ocnus)"
  [ -z "$(sends)" ] || fail "put a session away: $(sends)"
  [ "$(a_q "select count(*) from handoffs where step = 'handover'")" = 0 ] || fail "recorded a handover"
  [ -d "$SA1" ] && [ -d "$SA2" ] && [ -f "$SA3/notes.txt" ] || fail "did not leave every task as it was"
  out=$("$E" task handover demo ABC-121 --check --json 2>&1) || fail "--check exited non-zero: $out"
  [ "$(jq -c '[.card, .result, .stack]' <<< "$out" 2>&1)" = '["ABC-121","refused",["ABC-121","ABC-122","ABC-123"]]' ] ||
    fail "--check of the bottom slice is not the stack's refusal: $out"
  case $(jq -r '.why' <<< "$out") in
    'ABC-123:'$'\n'"  ABC-123's task"*'notes.txt'*) ;;
    *) fail "--check's why does not name the top slice under its ID: $out" ;;
  esac
  [ "$(jq -c '[.uncommitted[] | .path]' <<< "$out")" = "[\"$SA3\"]" ] ||
    fail "--check's uncommitted does not name the top slice's worktree: $out"
  out=$("$E" task handover demo ABC-121 --check 2>&1) || fail "--check exited non-zero: $out"
  case $out in
    'ABC-121 cannot be handed over now, nor can the rest of its stack, which is handed over whole:'*'stack     ABC-121, ABC-122 and ABC-123') ;;
    *) fail "--check's words do not refuse the stack: $out" ;;
  esac
  rm "$SA3/notes.txt"
  out=$("$E" task handover demo ABC-123 --check --json 2>&1) || fail "--check exited non-zero: $out"
  [ "$(jq -c '[.result, .why, .stack]' <<< "$out")" = '["ready",null,["ABC-121","ABC-122","ABC-123"]]' ] ||
    fail "--check of the top slice does not say the stack can go once the file is gone: $out"
}

# With --tell-agent, every slice's agents are judged before any is told:
# with ABC-121's agent idle and its task not clean, and ABC-122's agent
# waiting on a person, the handover of ABC-121 is refused, naming ABC-122,
# with no message sent to any slice's agent, nothing pushed or written in
# Linear, and every task left as it was.
case_handover_tell_agent_judges_every_slice_first() {
  stack_handover_demo
  local out
  echo notes > "$SA1/notes.txt"
  core_terminals abc-121-first-slice:t1 abc-122-second-slice:t2
  herdr_tabs abc-121-first-slice:t1 abc-122-second-slice:t2
  close_term t1 idle
  close_term t2 blocked
  : > "$TMP/hc-calls.log"
  out=$(HC_TERMINAL_ID=t7 "$E" task handover demo ABC-121 --tell-agent 2>&1) &&
    fail "task handover --tell-agent exited zero with ABC-122's agent waiting on a person: $out"
  case $out in
    *"ABC-122's agent in t2 waits on a person in its tab abc-122-second-slice"*'Nothing was sent or changed.') ;;
    *) fail "did not refuse the stack, naming ABC-122's agent: $out" ;;
  esac
  case $out in *'agent     told'*) fail "said it told an agent: $out" ;; esac
  [ -z "$(sends)" ] || fail "sent a slice's agent something: $(sends)"
  [ -z "$(attachments_sent)" ] || fail "wrote in Linear: $(attachments_sent)"
  [ -z "$(origin_refs refs/ocnus)" ] || fail "pushed a wip ref: $(origin_refs refs/ocnus)"
  [ "$(a_q "select count(*) from handoffs where step = 'handover'")" = 0 ] || fail "recorded a handover"
  [ -f "$SA1/notes.txt" ] && [ -d "$SA2" ] && [ -d "$SA3" ] || fail "did not leave every task as it was"
}

# The pickup of any slice of a stack handed over picks up every slice: B
# reads the three attachments in one question, makes each slice's task on
# its branch at A's commits, the bottom first, ABC-121's and ABC-122's from
# their branches on origin, tracking them, and ABC-123's from its wip ref,
# holds each in Linear, imports each slice's log, records the stack and the
# merge of ABC-120 below it, as A recorded it, which B's report and digest
# leave out as A's, so that task stack on B says of each slice what A said,
# deletes the wip ref and
# opens each slice's tab. Then B's watch keeps the stack lined up: a commit
# pushed to the bottom slice's branch reaches the slices above it at its
# next pass, ABC-122's branch rebased onto it and pushed with lease, and
# ABC-123's rebased onto ABC-122's. The case runs in a zone a day behind
# UTC, as a pickup between midnight UTC and local midnight does, and reads
# B's report and digest of the local day a day ahead of UTC too.
case_pickup_of_a_slice_picks_up_the_whole_stack() {
  # A zone a whole day behind UTC, so that the local date is a day behind
  # UTC's at every hour, as it is between midnight UTC and local midnight
  # west of UTC: the case runs the same whenever and wherever it runs.
  export TZ=ZZZ+24
  stack_handover_demo
  local out want c heads w n tip day
  want=$(stacks_on a)
  heads="$(head_of "$SA1") $(head_of "$SA2") $(head_of "$SA3")"
  "$E" task handover demo ABC-122 >/dev/null 2>&1 || fail "task handover exited non-zero"
  agent_stub claude
  : > "$TMP/herdr-calls.log"; rm -f "$TMP/curl-calls.log"
  out=$(as_b task pickup demo ABC-123 2>&1) || fail "task pickup exited non-zero: $out"
  case $out in
    'Picking up the stack of ABC-121, ABC-122 and ABC-123 from mac-a, as ABC-123 is in it'*"Making task 'abc-121-first-slice'"*"Making task 'abc-122-second-slice'"*"Making task 'abc-123-third-slice'"*'Picked up ABC-121'*'Picked up ABC-122'*'Picked up ABC-123'*) ;;
    *) fail "did not say it picked up each slice of the stack, the bottom first: $out" ;;
  esac
  [ "$(curl_calls | grep -c 'issues(first' || true)" = 1 ] ||
    fail "did not read the slices' attachments in one question: $(curl_calls)"
  n=0
  for w in "$SB1" "$SB2" "$SB3"; do
    n=$((n + 1))
    [ "$(head_of "$w" 2>&1)" = "$(cut -d' ' -f"$n" <<< "$heads")" ] || fail "B's $w is not at A's commit: $(git -C "$w" log --oneline -3 2>&1)"
  done
  [ "$(git -C "$SB2" rev-parse --abbrev-ref '@{upstream}' 2>&1)" = "origin/$S2" ] || fail "ABC-122's branch does not track origin's"
  for c in ABC-121 ABC-122 ABC-123; do
    [ "$(b_q "select step || ' ' || status from handoffs where card = '$c' order by id desc limit 1")" = \
      "$(if [ "$c" = ABC-123 ]; then echo 'build done'; else echo 'pr needs-human'; fi)" ] ||
      fail "B does not have $c's log: $(b_q "select step, status from handoffs where card = '$c'")"
    [ "$(jq -c '[.machine, .released]' <<< "$(kept_of "$c")")" = '["mac-b",false]' ] || fail "B does not hold $c: $(kept_of "$c")"
  done
  [ "$(stacks_on b)" = "$want" ] || fail "task stack on B does not say what A said: $(stacks_on b), not $want"
  [ "$(b_q "select step || ' ' || status || ' ' || next || ' ' || origin from handoffs where card = 'ABC-120'")" = 'pr done merged mac-a' ] ||
    fail "B does not know that ABC-120, below the stack, has merged, as A recorded it: $(b_q "select * from handoffs where card = 'ABC-120'")"
  # A's merge of ABC-120 is A's shipment: B's report and digest leave it out.
  [ "$("$E" task report demo --json 2>&1 | jq -c '[.cards[].card]')" = '["ABC-120"]' ] ||
    fail "A's report does not count ABC-120, whose merge A recorded: $("$E" task report demo --json 2>&1)"
  # The digest of the local day, a day behind UTC's here, then a day ahead.
  for TZ in ZZZ+24 ZZZ-24; do
    [ "$(as_b task report demo --json 2>&1 | jq -c '[.cards[].card]')" = '[]' ] ||
      fail "B's report in $TZ counts a merge A recorded: $(as_b task report demo --json 2>&1)"
    day=$(date +%Y-%m-%d)
    [ "$(as_b task digest demo "$day" --json 2>&1 | jq -c '[.day, [.cards[].card]]')" = "[\"$day\",[]]" ] ||
      fail "B's digest of $day in $TZ is not that day's, with no card: $(as_b task digest demo "$day" --json 2>&1)"
  done
  export TZ=ZZZ+24
  [ -z "$(origin_refs refs/ocnus)" ] || fail "the wip ref is still on origin: $(origin_refs refs/ocnus)"
  [ "$(grep -c '^do tab\.new ' "$TMP/herdr-calls.log")" = 3 ] || fail "did not open a tab for each slice: $(cat "$TMP/herdr-calls.log")"

  # B's watch: a commit pushed to the bottom slice's branch on origin.
  tab_closed
  stub_gh
  gh_answers api "$(pr_all "$(pr_on "$S1" "$(pr_answer OPEN https://github.com/acme/api/pull/7 600)")" \
    "$(pr_on "$S2" "$(pr_base "$S1" "$(pr_answer OPEN https://github.com/acme/api/pull/8 600)")")")"
  git clone -q "$ORIGIN" "$TMP/elsewhere"
  git -C "$TMP/elsewhere" checkout -q "$S1"
  commit_in "$TMP/elsewhere" more.txt 'feat: more of the first slice'
  git -C "$TMP/elsewhere" push -q origin "$S1" || fail "could not push to $S1"
  tip=$(head_of "$TMP/elsewhere")
  out=$(HC_TERMINAL_ID=t9 as_b task merges --once 2>&1) || fail "B's pass exited non-zero: $out"
  git -C "$SB2" merge-base --is-ancestor "$tip" HEAD 2>/dev/null ||
    fail "B's pass did not bring the change below into ABC-122: $out"
  [ "$(git -C "$SB2" log --format=%s "$tip..HEAD")" = 'feat: the second slice' ] ||
    fail "ABC-122 does not have its own commit alone on top of the change below: $(git -C "$SB2" log --oneline -4)"
  [ "$(git -C "$ORIGIN" rev-parse "refs/heads/$S2")" = "$(head_of "$SB2")" ] ||
    fail "B's pass did not push ABC-122's branch: $out"
  git -C "$SB3" merge-base --is-ancestor "$(head_of "$SB2")" HEAD 2>/dev/null ||
    fail "B's pass did not bring ABC-122's change into ABC-123: $out"
}

# stack_handover_demo's stack, of slices of ABC-100, with ABC-123 past its
# review step, and the rest of ABC-100 in Linear: ABC-120, below the stack,
# done, ABC-124, which needs ABC-123 and has not started, held by mac-a
# from its approval, with mac-a's Machine label, as holder_approve wrote it,
# ABC-125, canceled, and ABC-126, held by mac-b. Linear says ABC-122 was
# sliced from ABC-100, and has ABC-124 blocked by ABC-123.
unstarted_demo() {
  local mine='[{"id":"machine-mac-a","name":"mac-a","parent":{"name":"Machine"}}]'
  stack_handover_demo
  slice_row ABC-123 review done pr
  sliced_card_answer ABC-100 \
    '{"ABC-120":"Done","ABC-121":"In Review","ABC-122":"In Review","ABC-123":"In Progress","ABC-124":"Backlog","ABC-125":"Canceled","ABC-126":"Todo"}' \
    > "$TMP/linear/card-ABC-100.json"
  sliced_card_answer ABC-122 '{}' | jq -c '.data.issues.nodes[0].parent = {identifier: "ABC-100", title: "Whole"}' \
    > "$TMP/linear/card-ABC-122.json"
  blocked_card_answer ABC-124 'Fourth slice' feat Backlog '{"ABC-123":{"status":"In Progress","parent":"ABC-100"}}' ABC-100 \
    > "$TMP/linear/card-ABC-124.json"
  b_approval | jq -c '.machine = "mac-a" | .from = "mac-c"' > "$TMP/linear/attachment-ABC-124.json"
  card_labels ABC-124 "$mine"
  b_approval > "$TMP/linear/attachment-ABC-126.json"
}

# The slices of the stack's card that have not started go with the stack:
# ABC-124, which mac-a holds from its approval, is released by mac-a with
# ABC-100 as its parent and ABC-122, the slice handed over, as the stack it
# went with, still naming mac-c, which mac-a took it from, among those it
# was taken from, its Machine label off, and each slice's attachment names it.
# ABC-126, which mac-b holds, stays as it is, saying so, and ABC-120, done,
# and ABC-125, canceled, are not written. Before that, a handover that
# cannot ask Linear for ABC-100's sub-issues changes nothing. Then A leaves
# ABC-124 alone: its task start refuses it, naming the stack's pickup, and
# its watch, though ABC-123 has passed its review step here, starts nothing.
case_handover_of_a_stack_releases_its_slices_not_started() {
  unstarted_demo
  local out c
  cp "$TMP/linear/card-ABC-100.json" "$TMP/linear/card-ABC-100.kept"
  printf '%s\n' '{"errors":[{"message":"Linear is down for maintenance"}]}' > "$TMP/linear/card-ABC-100.json"
  out=$("$E" task handover demo ABC-122 2>&1) && fail "task handover exited zero with no answer from Linear: $out"
  case $out in *"Linear could not be asked for ABC-100's sub-issues"*'Nothing was changed.') ;;
    *) fail "did not stop, saying Linear could not be asked: $out" ;; esac
  [ -z "$(attachments_sent)" ] || fail "wrote in Linear with no answer from Linear: $(attachments_sent)"
  [ "$(a_q "select count(*) from handoffs where step = 'handover'")" = 0 ] || fail "recorded a handover with no answer from Linear"
  [ -d "$SA1" ] && [ -d "$SA2" ] && [ -d "$SA3" ] || fail "did not leave every task as it was"
  mv "$TMP/linear/card-ABC-100.kept" "$TMP/linear/card-ABC-100.json"
  out=$("$E" task handover demo ABC-122 2>&1) || fail "task handover exited non-zero: $out"
  [ "$(jq -c '[.machine, .released, .parent, .with, .step, .status, .next, .repos, .log, .from, .taken]' <<< "$(kept_of ABC-124)")" = \
    '["mac-a",true,"ABC-100","ABC-122","breakdown","done","start",[],"[]",null,["mac-c"]]' ] ||
    fail "Linear does not have ABC-124 released by mac-a with the stack: $(kept_of ABC-124)"
  [ "$(machine_label ABC-124)" = '' ] || fail "ABC-124 kept a Machine label: $(machine_label ABC-124)"
  [ "$(kept_of ABC-126)" = "$(b_approval)" ] || fail "changed ABC-126, which mac-b holds: $(kept_of ABC-126)"
  [ -z "$(kept_of ABC-120)" ] && [ -z "$(kept_of ABC-125)" ] || fail "wrote ABC-120 or ABC-125"
  for c in ABC-121 ABC-122 ABC-123; do
    [ "$(jq -c '.unstarted' <<< "$(kept_of "$c")")" = '{"parent":"ABC-100","cards":["ABC-124"]}' ] ||
      fail "$c's attachment does not name ABC-124: $(kept_of "$c")"
  done
  case $out in
    *'ABC-126, a slice of ABC-100, stays as it is: mac-b holds it in Linear'*'released  ABC-124, slices of ABC-100 that had not started, with the stack of ABC-121, ABC-122 and ABC-123'*'Handed over ABC-121'*) ;;
    *) fail "did not say it left ABC-126 and released ABC-124 with the stack: $out" ;;
  esac
  case $out in *'ABC-126, a slice of ABC-100, stays as it is'*'ABC-126, a slice of ABC-100, stays as it is'*)
    fail "said twice that ABC-126 stays: $out" ;; esac

  out=$("$E" task start demo ABC-124 2>&1) && fail "A's task start of ABC-124 exited zero: $out"
  case $out in
    *'ABC-124 is released by mac-a in Linear, a slice of ABC-100 that had not started, with the stack of slices ABC-122 is in, for another machine to pick up, so this machine leaves it alone until that stack is picked up here again, with: ocnus task pickup demo ABC-122.'*) ;;
    *) fail "A's task start did not refuse ABC-124, naming the stack's pickup: $out" ;;
  esac
  stub_gh
  out=$(HC_TERMINAL_ID=t9 "$E" task merges --once 2>&1) || fail "A's pass exited non-zero: $out"
  [ -z "$(ls -d "$P"/demo/tasks/abc-124-* 2>/dev/null)" ] || fail "A made a task for ABC-124: $out"
  [ "$(a_q "select count(*) from handoffs where card = 'ABC-124'")" = 0 ] || fail "A recorded a row of ABC-124: $out"
  [ "$(jq -c '[.machine, .released]' <<< "$(kept_of ABC-124)")" = '["mac-a",true]' ] ||
    fail "A's pass changed ABC-124 in Linear: $(kept_of ABC-124)"
}

# B's pickup of the stack holds ABC-124, which mac-a released with it, for
# mac-b, with mac-b's Machine label and nothing left of the release, and
# starts it no more than A would have: no task. B's task start of it, with
# ABC-123, the slice below it, past its review step, cuts its branch from
# ABC-123's, stacked on it.
case_pickup_of_a_stack_holds_its_slices_not_started() {
  unstarted_demo
  local out w=$TMP/b/spaces/demo/tasks/abc-124-fourth-slice/api
  "$E" task handover demo ABC-122 >/dev/null 2>&1 || fail "A's handover exited non-zero"
  agent_stub claude
  out=$(as_b task pickup demo ABC-123 2>&1) || fail "B's pickup exited non-zero: $out"
  [ "$(jq -c '[.machine, .released, has("parent"), has("with"), has("from"), .step, .status, .next]' <<< "$(kept_of ABC-124)")" = \
    '["mac-b",false,false,false,false,"breakdown","done","start"]' ] ||
    fail "Linear does not have ABC-124 held by mac-b: $(kept_of ABC-124)"
  [ "$(machine_label ABC-124)" = mac-b ] || fail "ABC-124 has not mac-b's Machine label alone: $(machine_label ABC-124)"
  case $out in *"held      ABC-124, slices of ABC-100 that had not started, which mac-a released with the stack"*) ;;
    *) fail "B's pickup did not say it held ABC-124: $out" ;; esac
  [ -z "$(ls -d "$TMP"/b/spaces/demo/tasks/abc-124-* 2>/dev/null)" ] || fail "B's pickup made a task for ABC-124: $out"
  [ "$(kept_of ABC-126)" = "$(b_approval)" ] || fail "B's pickup changed ABC-126: $(kept_of ABC-126)"

  out=$(as_b task start demo ABC-124 2>&1) || fail "B's task start of ABC-124 exited non-zero: $out"
  [ "$(git -C "$w" branch --show-current 2>&1)" = feat/abc-124-fourth-slice ] ||
    fail "B's task start did not make ABC-124's task on its branch: $out"
  [ "$(head_of "$w")" = "$(head_of "$SB3")" ] ||
    fail "ABC-124's branch was not cut from ABC-123's: $(git -C "$w" log --oneline -3 2>&1)"
  [ "$(as_b task stack demo ABC-124 --json 2>&1 | jq -c '[.below, (.repos[] | .base)]' 2>&1)" = "[\"ABC-123\",\"$S3\"]" ] ||
    fail "task stack on B does not have ABC-124 on ABC-123: $(as_b task stack demo ABC-124 --json 2>&1)"
}

# The stack of stack_handover_demo, with ABC-122's rebase onto a commit
# pushed to ABC-121's branch since, which conflicts, left to settle by task
# restack and then settled, but not pushed: SA2 sits beside origin's S2, at
# SETTLED, rebased onto ONTO, ABC-121's new commit, and the stacks table
# holds the rebase, with LEASE, the commit origin's S2 was at when it began.
settled_stack_demo() {
  local out
  stack_handover_demo
  printf 'not what the second slice wrote\n' > "$SA1/two.txt"
  git -C "$SA1" add two.txt
  git -C "$SA1" commit -q -m 'feat: two.txt in the first slice' || fail "could not commit in $SA1"
  git -C "$SA1" push -q origin "$S1" || fail "could not push $S1"
  ONTO=$(head_of "$SA1") LEASE=$(head_of "$ORIGIN" "refs/heads/$S2")
  out=$("$E" task restack demo ABC-122 2>&1) && fail "task restack exited zero at a conflict: $out"
  [ "$(a_q "select onto || ' ' || lease from stacks where card = 'ABC-122'")" = "$ONTO $LEASE" ] ||
    fail "task restack did not hold the rebase left to settle: $out"
  printf 'both\n' > "$SA2/two.txt"
  git -C "$SA2" add two.txt
  GIT_EDITOR=true git -C "$SA2" rebase --continue >/dev/null 2>&1 || fail "could not settle the rebase"
  SETTLED=$(head_of "$SA2")
  : > "$TMP/hc-calls.log"; : > "$TMP/herdr-calls.log"
}

# A slice whose rebase task restack left to settle, settled but not pushed,
# travels at its rebased commits: --check says the stack can go, and that
# the rebase is pushed as it is handed over; the handover pushes it to
# origin's branch, with lease, before it writes anything in Linear, so that
# the slice's pull request shows it, and its attachment names that commit,
# on origin, with the stack's row at the commit it was rebased onto and no
# rebase held. B's pickup makes its worktree at that commit, with no rebase
# held.
case_handover_pushes_a_settled_rebase_with_its_stack() {
  settled_stack_demo
  local out
  out=$("$E" task handover demo ABC-121 --check 2>&1) || fail "--check exited non-zero: $out"
  case $out in
    'ABC-121 can be handed over now, with the rest of its stack'*"  rebase    ABC-122's rebase onto the slice below in api, which task restack left to settle and which is settled, is pushed to its branch on origin, with lease, as the stack is handed over") ;;
    *) fail "--check does not say the stack can go, with the settled rebase pushed: $out" ;;
  esac
  out=$("$E" task handover demo ABC-121 2>&1) || fail "task handover exited non-zero: $out"
  case $out in
    *"api: pushed ABC-122's rebase onto the slice below, which task restack left to settle and which is settled, to its branch on origin, with lease"*'Handed over ABC-121'*'Handed over ABC-122'*'Handed over ABC-123'*) ;;
    *) fail "did not say it pushed the settled rebase, then handed the stack over: $out" ;;
  esac
  [ "$(head_of "$ORIGIN" "refs/heads/$S2")" = "$SETTLED" ] || fail "origin's $S2 is not at the settled rebase: $out"
  [ "$(jq -c '[.repos[0].head, .repos[0].onOrigin, .repos[0].wip, (.stack.rows[0] | [.sha, .onto, .lease, .base_slice])]' <<< "$(kept_of ABC-122)")" = \
    "[\"$SETTLED\",true,false,[\"$ONTO\",null,null,\"ABC-121\"]]" ] ||
    fail "ABC-122's attachment does not name the settled commit on origin, with the row at the commit it was rebased onto, on ABC-121, and nothing held: $(kept_of ABC-122)"
  agent_stub claude
  out=$(as_b task pickup demo ABC-122 2>&1) || fail "task pickup exited non-zero: $out"
  [ "$(head_of "$SB2" 2>&1)" = "$SETTLED" ] || fail "B's worktree of ABC-122 is not at the settled rebase: $(git -C "$SB2" log --oneline -3 2>&1)"
  [ "$(b_q "select sha || '|' || coalesce(onto, '') || '|' || coalesce(lease, '') from stacks where card = 'ABC-122'")" = "$ONTO||" ] ||
    fail "B holds a rebase of ABC-122, or has it at another commit: $(b_q "select * from stacks where card = 'ABC-122'")"
}

# When origin's branch has moved since task restack began the rebase that
# was settled, no slice of the stack is handed over: the handover is
# refused before any session is put away, naming the slice, the repo and
# why, with nothing pushed or written in Linear, and --check refuses the
# stack the same way, without saying the rebase is pushed.
case_handover_refuses_a_settled_rebase_origin_has_moved_past() {
  settled_stack_demo
  local out moved
  git clone -q "$ORIGIN" "$TMP/elsewhere"
  git -C "$TMP/elsewhere" checkout -q "$S2"
  commit_in "$TMP/elsewhere" elsewhere.txt 'pushed from elsewhere'
  git -C "$TMP/elsewhere" push -q origin "$S2" || fail "could not push to $S2"
  moved=$(head_of "$TMP/elsewhere")
  rm -f "$TMP/curl-calls.log"
  out=$("$E" task handover demo ABC-123 2>&1) && fail "task handover exited zero with origin's branch moved: $out"
  case $out in
    *"ABC-122's task, tasks/abc-122-second-slice, cannot be handed over as it is:"*"api: its rebase onto the slice below, which task restack began and which is settled, cannot be pushed, as origin's branch $S2 has moved since the rebase began"*"ocnus task restack demo ABC-122"*'ABC-123 is in a stack of slices with ABC-121 and ABC-122, which is handed over whole, so no slice of it was handed over. Nothing was changed.') ;;
    *) fail "did not refuse the stack, naming ABC-122 and why: $out" ;;
  esac
  [ "$(head_of "$ORIGIN" "refs/heads/$S2")" = "$moved" ] || fail "pushed over the commit pushed from elsewhere"
  [ "$(head_of "$SA2")" = "$SETTLED" ] || fail "did not leave the settled rebase as it was"
  [ -z "$(attachments_sent)" ] || fail "wrote in Linear: $(attachments_sent)"
  [ -z "$(origin_refs refs/ocnus)" ] || fail "pushed a wip ref: $(origin_refs refs/ocnus)"
  [ -z "$(sends)" ] || fail "put a session away: $(sends)"
  [ "$(a_q "select onto || ' ' || lease from stacks where card = 'ABC-122'")" = "$ONTO $LEASE" ] ||
    fail "no longer holds the rebase: $(a_q "select * from stacks where card = 'ABC-122'")"
  out=$("$E" task handover demo ABC-123 --check 2>&1) || fail "--check exited non-zero: $out"
  case $out in
    'ABC-123 cannot be handed over now, nor can the rest of its stack'*"has moved since the rebase began"*) ;;
    *) fail "--check does not refuse the stack: $out" ;;
  esac
  case $out in *'rebase    '*) fail "--check says the rebase is pushed: $out" ;; esac
  true
}

# --- tasks: taking a stack from a machine that is lost ---------------------

# A records a hand-off of the card $1 of demo through ocnus, the block $2, as
# an agent records one, which writes the card's attachment in Linear, held
# by mac-a.
#   slice_hands <card> <block>
slice_hands() { printf '%s\n' "$2" | "$E" task handoff demo "$1" >/dev/null 2>&1 || fail "A's hand-off of $1 exited non-zero: $2"; }

# The stack of ABC-100's slices on A, as stack_handover_demo has it, with
# each slice's attachment written by a hand-off on A, which holds it on
# mac-a with the stack's record: ABC-121's and ABC-122's at the human's
# answer to their pr step, and ABC-123's at its review step. ABC-123's last
# hand-off came before ABC-121 joined the stack, so its record names
# ABC-122 and ABC-123 alone. ABC-100 has three more slices: ABC-124, which
# mac-a holds from its approval and has not started, ABC-125, which mac-b
# holds so, and ABC-126, canceled. Then A is lost.
stack_take_demo() {
  local c
  stack_handover_demo
  for c in ABC-121 ABC-122; do
    slice_hands "$c" 'step: pr
status: answered
answer: Not yet.'
  done
  slice_hands ABC-123 'step: review
status: done
next: pr
summary: Every Done when item is met.'
  jq -c '.stack.cards = ["ABC-122", "ABC-123"]' <<< "$(kept_of ABC-123)" > "$TMP/linear/attachment-ABC-123.new" &&
    mv "$TMP/linear/attachment-ABC-123.new" "$TMP/linear/attachment-ABC-123.json"
  b_approval | jq -c '.machine = "mac-a"' > "$TMP/linear/attachment-ABC-124.json"
  b_approval > "$TMP/linear/attachment-ABC-125.json"
  sliced_card_answer ABC-100 '{"ABC-121":"In Progress","ABC-122":"In Progress","ABC-123":"In Progress","ABC-124":"Todo","ABC-125":"Todo","ABC-126":"Canceled"}' \
    > "$TMP/linear/card-ABC-100.json"
  sliced_card_answer ABC-123 '{}' | jq -c '.data.issues.nodes[0].parent = {identifier: "ABC-100", title: "Sliced"}' \
    > "$TMP/linear/card-ABC-123.json"
  : > "$TMP/hc-calls.log"; : > "$TMP/herdr-calls.log"
}

# Each hand-off on A writes the stack's record in the slice's attachment, so
# should A be lost, B's take of the top slice takes every slice of the
# stack, though that slice's record names the slice below alone, since the
# slice below's names all three: the bottom first, each from its last
# hand-off on A, at A's commits, each held by mac-b from mac-a in Linear,
# with A's rows of the stacks table, so that task stack on B says of each
# slice what A said, and the merge of ABC-120 below it, as A recorded it.
# It takes ABC-124, the slice A approved and had not started, with no task
# and no tab, and leaves ABC-125, which mac-b held already, as it was. A
# pickup without --take refuses it, saying how to take the stack.
case_take_of_a_slice_takes_the_whole_stack() {
  stack_take_demo
  local out want heads n w c
  want=$(stacks_on a)
  heads="$(head_of "$SA1") $(head_of "$SA2") $(head_of "$SA3")"
  for c in ABC-121 ABC-122; do
    [ "$(jq -c '[.machine, .released, .stack.cards, (.stack.rows | map(.below))]' <<< "$(kept_of "$c")" 2>&1)" = \
      "$(jq -cn --arg c "$c" '["mac-a", false, ["ABC-121", "ABC-122", "ABC-123"], [{"ABC-121": "ABC-120", "ABC-122": "ABC-121"}[$c]]]')" ] ||
      fail "A's hand-off of $c did not write the stack's record in Linear: $(kept_of "$c")"
  done
  refused b 'take the whole stack here with: ocnus task pickup demo ABC-123 --take' pickup demo ABC-123
  agent_stub claude
  : > "$TMP/herdr-calls.log"
  out=$(as_b task pickup demo ABC-123 --take 2>&1) || fail "task pickup --take exited non-zero: $out"
  case $out in
    'Taking the stack of ABC-121, ABC-122 and ABC-123 from mac-a, as ABC-123 is in it'*"Making task 'abc-121-first-slice'"*"Making task 'abc-122-second-slice'"*"Making task 'abc-123-third-slice'"*'Taking ABC-124 from mac-a'*'Picked up ABC-121 from mac-a'*'Picked up ABC-122 from mac-a'*'Picked up ABC-123 from mac-a'*'Picked up ABC-124 from mac-a'*'note      ABC-124 is approved and its build phase has not started, so no tab was opened. Start it here with: ocnus task start demo ABC-124.'*) ;;
    *) fail "did not take each slice of the stack, the bottom first, and the slice not started: $out" ;;
  esac
  case $out in *ABC-125*) fail "took ABC-125, which mac-b held already: $out" ;; esac
  n=0
  for w in "$SB1" "$SB2" "$SB3"; do
    n=$((n + 1))
    [ "$(head_of "$w" 2>&1)" = "$(cut -d' ' -f"$n" <<< "$heads")" ] || fail "B's $w is not at A's commit: $(git -C "$w" log --oneline -3 2>&1)"
  done
  for c in ABC-121 ABC-122 ABC-123 ABC-124; do
    [ "$(jq -c '[.machine, .released, .from]' <<< "$(kept_of "$c")")" = '["mac-b",false,"mac-a"]' ] ||
      fail "Linear does not have $c held by mac-b, from mac-a: $(kept_of "$c")"
  done
  for c in ABC-121 ABC-122 ABC-123; do
    [ "$(b_q "select step || ' ' || status from handoffs where card = '$c' order by id desc limit 1")" = \
      "$(if [ "$c" = ABC-123 ]; then echo 'review done'; else echo 'pr answered'; fi)" ] ||
      fail "B does not have $c's log up to its last hand-off on A: $(b_q "select step, status from handoffs where card = '$c'")"
  done
  [ "$(jq -c '[.machine, has("from")]' <<< "$(kept_of ABC-125)")" = '["mac-b",false]' ] ||
    fail "ABC-125, which mac-b held, was changed: $(kept_of ABC-125)"
  [ "$(stacks_on b)" = "$want" ] || fail "task stack on B does not say what A said: $(stacks_on b), not $want"
  [ "$(b_q "select stacks.card || ' ' || below || ' ' || base from stacks order by card")" = \
    "$(a_q "select stacks.card || ' ' || below || ' ' || base from stacks order by card")" ] ||
    fail "B's stacks table does not have A's rows: $(b_q 'select * from stacks')"
  [ "$(b_q "select step || ' ' || status || ' ' || next || ' ' || origin from handoffs where card = 'ABC-120'")" = 'pr done merged mac-a' ] ||
    fail "B does not know that ABC-120, below the stack, has merged, as A recorded it: $(b_q "select * from handoffs where card = 'ABC-120'")"
  [ "$(b_q "select count(*) from handoffs where card = 'ABC-124'")" = 0 ] || fail "B recorded rows of ABC-124, whose log is empty"
  [ "$(ls -A "$TMP/b/spaces/demo/tasks")" = $'abc-121-first-slice\nabc-122-second-slice\nabc-123-third-slice' ] ||
    fail "B's tasks are not the stack's three: $(ls -A "$TMP/b/spaces/demo/tasks")"
  [ "$(grep -c '^do tab\.new ' "$TMP/herdr-calls.log")" = 3 ] || fail "did not open a tab for each slice alone: $(cat "$TMP/herdr-calls.log")"
}

# A slice that has left the stack on A, as once task restack --onto-default
# took ABC-123 off it, records a hand-off there that drops the stack from
# its attachment, while ABC-122's older record still names it. Then A
# stacks ABC-127 on ABC-123, so that ABC-123's record names a stack again,
# another one, with ABC-127, whose own record links it to ABC-123. Should A
# be lost, B's take of ABC-122 takes ABC-121 and ABC-122, with ABC-124, the
# slice not started, and leaves ABC-123 and ABC-127 out, held by mac-a as
# they were, rather than refuse the whole stack for ABC-123 or take the
# other stack with it.
case_take_leaves_out_a_slice_that_left_the_stack() {
  stack_take_demo
  local out c
  a_q "delete from stacks where card = 'ABC-123'" >/dev/null
  slice_hands ABC-123 'step: review
status: done
next: pr
summary: Reviewed it on the default branch.'
  [ "$(jq -c '[.machine, has("stack")]' <<< "$(kept_of ABC-123)")" = '["mac-a",false]' ] ||
    fail "A's hand-off of ABC-123 off the stack did not drop the stack from Linear: $(kept_of ABC-123)"
  [ "$(jq -c '.stack.cards' <<< "$(kept_of ABC-122)")" = '["ABC-121","ABC-122","ABC-123"]' ] ||
    fail "ABC-122's older record does not name ABC-123: $(kept_of ABC-122)"
  jq -c --argjson rows "$(jq -c '.stack.rows | map(.below = "ABC-123")' <<< "$(kept_of ABC-122)")" \
    '.stack = {cards: ["ABC-123", "ABC-127"], rows: $rows, links: [], merged: []}' <<< "$(kept_of ABC-123)" \
    > "$TMP/linear/attachment-ABC-127.json"
  jq -c '.stack = {cards: ["ABC-123", "ABC-127"], rows: [], links: [], merged: []}' <<< "$(kept_of ABC-123)" \
    > "$TMP/linear/attachment-ABC-123.new" && mv "$TMP/linear/attachment-ABC-123.new" "$TMP/linear/attachment-ABC-123.json"
  sliced_card_answer ABC-122 '{}' | jq -c '.data.issues.nodes[0].parent = {identifier: "ABC-100", title: "Sliced"}' \
    > "$TMP/linear/card-ABC-122.json"
  agent_stub claude
  out=$(as_b task pickup demo ABC-122 --take 2>&1) || fail "task pickup --take exited non-zero: $out"
  case $out in
    'Taking the stack of ABC-121 and ABC-122 from mac-a, as ABC-122 is in it'*'Picked up ABC-121 from mac-a'*'Picked up ABC-122 from mac-a'*'Picked up ABC-124 from mac-a'*) ;;
    *) fail "did not take the stack without the slice that left it: $out" ;;
  esac
  case $out in *'ABC-123'* | *'ABC-127'*) fail "named ABC-123 or ABC-127, which are in another stack: $out" ;; esac
  for c in ABC-123 ABC-127; do
    [ "$(jq -c '[.machine, .released]' <<< "$(kept_of "$c")")" = '["mac-a",false]' ] ||
      fail "$c, in the stack ABC-123 left for, is no longer held by mac-a: $(kept_of "$c")"
  done
  [ "$(ls -A "$TMP/b/spaces/demo/tasks")" = $'abc-121-first-slice\nabc-122-second-slice' ] ||
    fail "B's tasks are not the two slices of the stack: $(ls -A "$TMP/b/spaces/demo/tasks")"
}

# A slice a repo of a card sits on is in the card's stack, even once the
# slice below between them has ended, on the machine the stack is taken from
# as in a take: with ABC-122 merged and ABC-123's api sitting on ABC-121's
# branch, as a repo that ABC-122 never changed sits, A's hand-off of ABC-123
# writes a record that links it to ABC-121 through that repo alone, and
# should A be lost, B's take of ABC-123 takes ABC-121 with it, the bottom
# first, though no slice's rows name ABC-121 as a slice below that is open.
case_take_follows_the_slice_a_repo_sits_on() {
  stack_take_demo
  local out c
  a_q 'alter table stacks add column base_slice text;' >/dev/null || true
  a_q "update stacks set base = '$S1', base_slice = 'ABC-121' where card = 'ABC-123';" >/dev/null
  slice_row ABC-122 pr done merged
  jq -c '.status = "done" | .next = "merged"' <<< "$(kept_of ABC-122)" > "$TMP/linear/attachment-ABC-122.new" &&
    mv "$TMP/linear/attachment-ABC-122.new" "$TMP/linear/attachment-ABC-122.json"
  slice_hands ABC-123 'step: review
status: done
next: pr
summary: Every Done when item is met.'
  [ "$(jq -c '[.stack.cards, (.stack.rows | map([.below, .base_slice]))]' <<< "$(kept_of ABC-123)")" = \
    '[["ABC-121","ABC-123"],[["ABC-122","ABC-121"]]]' ] ||
    fail "A's hand-off of ABC-123 did not link it to ABC-121 through its api: $(kept_of ABC-123)"
  agent_stub claude
  out=$(as_b task pickup demo ABC-123 --take 2>&1) || fail "task pickup --take exited non-zero: $out"
  case $out in
    'Taking the stack of ABC-121 and ABC-123 from mac-a, as ABC-123 is in it'*'Picked up ABC-121 from mac-a'*'Picked up ABC-123 from mac-a'*) ;;
    *) fail "did not take ABC-121, which ABC-123's api sits on, with ABC-123, the bottom first: $out" ;;
  esac
  for c in ABC-121 ABC-123; do
    [ "$(jq -c '[.machine, .from]' <<< "$(kept_of "$c")")" = '["mac-b","mac-a"]' ] ||
      fail "Linear does not have $c held by mac-b, from mac-a: $(kept_of "$c")"
  done
}

# Once A, which the stack was taken from, is back, its watch leaves the
# stack alone: a pass, with a commit pushed to the bottom slice's branch on
# origin that it would otherwise bring into the slices above it, asks Linear
# about each slice whose stack is open on A, ABC-122 and ABC-123, records
# each as handed over, taken by mac-b, and rebases, pushes and moves
# nothing, and wakes no agent. ABC-121, whose slice below has merged, keeps
# no stack open, and its pr step waits on no merge, so the pass has nothing
# to do for it: A records it as taken at its next hand-off.
# Then A's task start of ABC-124, as A's chain would start it, sees mac-b
# took it, records it as handed over, and starts nothing.
case_the_machine_a_stack_was_taken_from_leaves_it_alone() {
  stack_take_demo
  local out c heads before
  agent_stub claude
  as_b task pickup demo ABC-123 --take >/dev/null 2>&1 || fail "B's take exited non-zero"
  git clone -q "$ORIGIN" "$TMP/elsewhere"
  git -C "$TMP/elsewhere" checkout -q "$S1"
  commit_in "$TMP/elsewhere" more.txt 'feat: more of the first slice'
  git -C "$TMP/elsewhere" push -q origin "$S1" || fail "could not push to $S1"
  stub_gh
  : > "$TMP/hc-calls.log"
  heads=$(git -C "$ORIGIN" for-each-ref --format='%(refname) %(objectname)')
  before="$(head_of "$SA2") $(head_of "$SA3")"
  out=$(HC_TERMINAL_ID=t9 "$E" task merges --once 2>&1) || fail "A's pass exited non-zero: $out"
  for c in ABC-122 ABC-123; do
    case $(a_q "select step || ' ' || status || ' ' || summary from handoffs where card = '$c' order by id desc limit 1") in
      'handover done Taken by mac-b at '*) ;;
      *) fail "A's pass did not record $c as taken by mac-b: $(a_q "select step, status, summary from handoffs where card = '$c'") $out" ;;
    esac
  done
  [ "$(git -C "$ORIGIN" for-each-ref --format='%(refname) %(objectname)')" = "$heads" ] ||
    fail "A's pass pushed something: $(git -C "$ORIGIN" for-each-ref) $out"
  [ "$(head_of "$SA2") $(head_of "$SA3")" = "$before" ] || fail "A's pass moved a slice's branch: $out"
  [ -z "$(sends)" ] || fail "A's pass woke an agent: $(sends)"
  [ -z "$(gh_calls | grep '^pr edit ' || true)" ] || fail "A's pass moved a pull request: $(gh_calls)"
  card_answer ABC-124 Slice feat ABC-100 > "$TMP/linear/card-ABC-124.json"
  out=$("$E" task start demo ABC-124 2>&1) && fail "A's start of ABC-124 exited zero once mac-b took it: $out"
  case $out in *'ABC-124 was taken by mac-b at '*) ;; *) fail "A's start of ABC-124 did not say mac-b took it: $out" ;; esac
  [ ! -e "$P/demo/tasks/abc-124-slice" ] || fail "A made a task for ABC-124"
  [ "$(a_q "select step || ' ' || status from handoffs where card = 'ABC-124' order by id desc limit 1")" = 'handover done' ] ||
    fail "A did not record ABC-124 as handed over: $(a_q "select step, status from handoffs where card = 'ABC-124'")"
}

# A slice a repo of a card sits on is in the card's stack, even once the
# slice below between them has ended: with ABC-122 merged and ABC-123's api
# sitting on ABC-121's branch, as a repo that ABC-122 never changed sits,
# --check of ABC-121 judges it with ABC-123, as one stack.
case_handover_counts_a_slice_a_repo_sits_on_in_the_stack() {
  stack_handover_demo
  local out
  a_q "alter table stacks add column base_slice text;
    update stacks set base = '$S1', base_slice = 'ABC-121' where card = 'ABC-123';" >/dev/null
  slice_row ABC-122 pr done merged
  out=$("$E" task handover demo ABC-121 --check --json 2>&1) || fail "--check exited non-zero: $out"
  [ "$(jq -c '.stack' <<< "$out" 2>&1)" = '["ABC-121","ABC-123"]' ] ||
    fail "--check of ABC-121 does not judge it with ABC-123, whose api sits on it: $out"
}

# The pickup keeps the slice each repo sits on: with ABC-123's api on
# ABC-121's branch, as a repo that ABC-122 never changed sits, task stack on
# B names ABC-121 as api's slice once the stack is picked up, as A did.
case_pickup_keeps_the_slice_a_repo_sits_on() {
  stack_handover_demo
  local out want
  a_q "alter table stacks add column base_slice text;
    update stacks set base = '$S1', base_slice = 'ABC-121' where card = 'ABC-123';" >/dev/null
  want=$(stacks_on a)
  [ "$("$E" task stack demo ABC-123 --json 2>&1 | jq -c '[.below, (.repos[] | .slice)]')" = '["ABC-122","ABC-121"]' ] ||
    fail "task stack on A does not name ABC-121 as api's slice: $want"
  "$E" task handover demo ABC-122 >/dev/null 2>&1 || fail "task handover exited non-zero"
  [ "$(jq -c '.stack.rows | map(.base_slice)' <<< "$(kept_of ABC-123)")" = '["ABC-121"]' ] ||
    fail "ABC-123's attachment does not carry the slice its api sits on: $(kept_of ABC-123)"
  agent_stub claude
  out=$(as_b task pickup demo ABC-123 2>&1) || fail "task pickup exited non-zero: $out"
  [ "$(stacks_on b)" = "$want" ] || fail "task stack on B does not say what A said: $(stacks_on b), not $want"
}

# --- tasks: a run that takes a card over from one that ended ---------------

# Run the case's copy of ocnus as machine C, or as machine D.
as_c() { OCNUS_HOME=$TMP/c "$E" "$@"; }
as_d() { OCNUS_HOME=$TMP/d "$E" "$@"; }

# Set up machine C, or D with d as $1, as handover_demo sets up B: the
# skills and profiles linked, a space demo in $TMP/c, and the name mac-c.
#   another_machine <c|d>
another_machine() {
  claude_links_made
  OCNUS_HOME=$TMP/$1 space_made demo
  machine_named "mac-$1" "$TMP/$1"
}

# ABC-122 in its build phase, as build_handover_demo has it, taken from A
# and then taken over: A's hand-off holds it on mac-a, as before A was lost.
# B takes it with --take, from mac-a, and records its merge, so B's run of
# it ends. Then machine C, named mac-c and set up as handover_demo sets up
# B, records a hand-off of its own, which holds the card on mac-c from the
# run that ended there. A's task is left as it was, its tab closed, and the
# calls to the stand-ins are counted afresh.
taken_over_demo() {
  build_handover_demo
  tab_closed
  a_hands 'step: build
status: done
next: review
summary: Built the export.'
  as_b task pickup demo ABC-122 --take >/dev/null 2>&1 || fail "B's take exited non-zero"
  printf 'step: pr\nstatus: done\nnext: merged\nsummary: Merged on GitHub.\n' | as_b task handoff demo ABC-122 >/dev/null 2>&1 ||
    fail "B's merge exited non-zero"
  [ "$(jq -c '[.machine, .status, .next]' <<< "$(kept)")" = '["mac-b","done","merged"]' ] ||
    fail "B's merge did not end its run of the card in Linear: $(kept)"
  another_machine c
  printf 'step: define\nstatus: done\nnext: plan\nsummary: Wrote it up on C.\n' | as_c task handoff demo ABC-122 >/dev/null 2>&1 ||
    fail "C's hand-off exited non-zero"
  [ "$(jq -c '[.machine, .released, .step]' <<< "$(kept)")" = '["mac-c",false,"define"]' ] ||
    fail "C's hand-off did not hold the card on mac-c: $(kept)"
  : > "$TMP/hc-calls.log"; : > "$TMP/herdr-calls.log"
  rm -f "$TMP/curl-calls.log"
}

# When A comes back to a card taken from it, whose run then ended on B and
# which C has taken over since, it sees that the card was taken from it, as
# it does when no ended run lies between: the attachment keeps mac-a among
# the machines the card was taken from, so A's resume says mac-c holds the
# card, records it as handed over and stops, writing nothing in Linear and
# leaving A's task as it was.
case_a_takeover_of_an_ended_run_keeps_the_machine_it_was_taken_from() {
  taken_over_demo
  local out
  [ "$(jq -c '[.taken, has("from")]' <<< "$(kept)")" = '[["mac-a"],false]' ] ||
    fail "C's takeover did not keep mac-a as a machine the card was taken from: $(kept)"
  out=$("$E" task resume demo ABC-122 2>&1) && fail "A's resume exited zero once mac-c held the card: $out"
  case $out in
    *'ABC-122 was taken by mac-c at '*', and Linear has it held by mac-c now, so this machine leaves it alone: it is recorded here as handed over'*'Nothing was resumed.') ;;
    *) fail "A's resume did not say mac-c holds the card: $out" ;;
  esac
  case $(a_q "select step || ' ' || status || ' ' || summary from handoffs where card = 'ABC-122' order by id desc limit 1") in
    'handover done Taken by mac-c at '*) ;;
    *) fail "A did not record the card as handed over: $(a_q "select step, status, summary from handoffs where card = 'ABC-122'")" ;;
  esac
  [ -z "$(attachments_sent)" ] || fail "A's resume wrote in Linear: $(attachments_sent)"
  [ "$(jq -c '[.machine, .released]' <<< "$(kept)")" = '["mac-c",false]' ] || fail "Linear no longer has the card held by mac-c: $(kept)"
  [ -f "$BA/api/orders.csv" ] && has_branch "$HOME/Dev/api" "$BRANCH" || fail "A's task was not left as it was"
}

# Once C's run has ended too, as once its merge was recorded there, A's
# stale hand-off finds no run to take the card over from: the card was
# taken from it, so the hand-off records it as handed over, writes nothing
# in Linear, and pushes nothing of A's task to refs/ocnus on origin.
case_a_stale_hand_off_takes_nothing_once_a_takeover_of_an_ended_run_ends() {
  taken_over_demo
  local out
  printf 'step: pr\nstatus: done\nnext: merged\nsummary: Merged on GitHub.\n' | as_c task handoff demo ABC-122 >/dev/null 2>&1 ||
    fail "C's merge exited non-zero"
  [ "$(jq -c '[.machine, .status, .next, .taken]' <<< "$(kept)")" = '["mac-c","done","merged",["mac-a"]]' ] ||
    fail "C's merge did not keep mac-a as a machine the card was taken from: $(kept)"
  rm -f "$TMP/curl-calls.log"
  out=$(printf 'step: review\nstatus: done\nnext: pr\nsummary: Reviewed it on A.\n' | "$E" task handoff demo ABC-122 2>&1) ||
    fail "A's hand-off exited non-zero: $out"
  case $out in
    *'ABC-122 was taken by mac-c at '*', and Linear has it held by mac-c now, so this machine leaves it alone: it is recorded here as handed over'*) ;;
    *) fail "A's hand-off did not say mac-c took the card: $out" ;;
  esac
  [ "$(a_q "select step || ' ' || status from handoffs where card = 'ABC-122' order by id desc limit 2")" = 'handover done
review done' ] || fail "A did not record its hand-off, then the card as handed over: $(a_q "select step, status from handoffs where card = 'ABC-122'")"
  [ -z "$(attachments_sent)" ] || fail "A's hand-off wrote in Linear: $(attachments_sent)"
  [ "$(jq -c '[.machine, .status, .next]' <<< "$(kept)")" = '["mac-c","done","merged"]' ] ||
    fail "Linear no longer has C's ended run of the card: $(kept)"
  [ -z "$(origin_refs refs/ocnus)" ] || fail "A's hand-off pushed to origin: $(origin_refs refs/ocnus)"
}

# A take of a take: B takes the write-up card from A, and C from B, so the
# attachment names mac-b as the machine C took it from, and mac-a only by
# A's rows in its log. Once C's run ends and D takes it over, the attachment
# keeps both mac-a and mac-b, but not mac-c, whose run ended, nor mac-d. So
# A's stale hand-off records the card as handed over, and writes nothing in
# Linear.
case_a_takeover_of_an_ended_run_keeps_the_machines_its_log_was_taken_from() {
  handover_demo
  local out
  tab_closed
  a_hands 'step: plan
status: done
next: breakdown
summary: Revised the Plan.'
  as_b task pickup demo ABC-122 --take >/dev/null 2>&1 || fail "B's take exited non-zero"
  another_machine c
  as_c task pickup demo ABC-122 --take >/dev/null 2>&1 || fail "C's take exited non-zero"
  [ "$(jq -c '[.machine, .from]' <<< "$(kept)")" = '["mac-c","mac-b"]' ] || fail "C did not take the card from mac-b: $(kept)"
  printf 'step: pr\nstatus: done\nnext: merged\nsummary: Merged on GitHub.\n' | as_c task handoff demo ABC-122 >/dev/null 2>&1 ||
    fail "C's merge exited non-zero"
  another_machine d
  printf 'step: define\nstatus: done\nnext: plan\nsummary: Wrote it up on D.\n' | as_d task handoff demo ABC-122 >/dev/null 2>&1 ||
    fail "D's hand-off exited non-zero"
  [ "$(jq -c '[.machine, .taken, has("from")]' <<< "$(kept)")" = '["mac-d",["mac-a","mac-b"],false]' ] ||
    fail "D's takeover did not keep mac-a and mac-b alone as the machines the card was taken from: $(kept)"
  rm -f "$TMP/curl-calls.log"
  out=$(printf 'step: plan\nstatus: done\nnext: breakdown\nsummary: Revised the Plan again.\n' | "$E" task handoff demo ABC-122 2>&1) ||
    fail "A's hand-off exited non-zero: $out"
  case $out in
    *'ABC-122 was taken by mac-d at '*', and Linear has it held by mac-d now, so this machine leaves it alone: it is recorded here as handed over'*) ;;
    *) fail "A's hand-off did not say mac-d took the card: $out" ;;
  esac
  [ "$(a_q "select step || ' ' || status from handoffs where card = 'ABC-122' order by id desc limit 1")" = 'handover done' ] ||
    fail "A did not record the card as handed over: $(a_q "select step, status from handoffs where card = 'ABC-122'")"
  [ -z "$(attachments_sent)" ] || fail "A's hand-off wrote in Linear: $(attachments_sent)"
}

# A handover after a takeover keeps the machines the card was taken from:
# C hands the card it took over to no machine yet, and the attachment, now
# released by mac-c, still names mac-a in taken. So A's resume says mac-c
# has it, records it as handed over and stops, writing nothing in Linear.
case_a_handover_after_a_takeover_keeps_the_machines_the_card_was_taken_from() {
  taken_over_demo
  local out
  out=$(as_c task handover demo ABC-122 2>&1) || fail "C's handover exited non-zero: $out"
  [ "$(jq -c '[.machine, .released, .taken]' <<< "$(kept)")" = '["mac-c",true,["mac-a"]]' ] ||
    fail "C's handover did not keep mac-a as a machine the card was taken from: $(kept)"
  rm -f "$TMP/curl-calls.log"
  out=$("$E" task resume demo ABC-122 2>&1) && fail "A's resume exited zero once mac-c released the card: $out"
  case $out in
    *'ABC-122 was taken by mac-c at '*', and Linear has it released by mac-c now, so this machine leaves it alone: it is recorded here as handed over'*'Nothing was resumed.') ;;
    *) fail "A's resume did not say mac-c has the card: $out" ;;
  esac
  [ "$(a_q "select step || ' ' || status from handoffs where card = 'ABC-122' order by id desc limit 1")" = 'handover done' ] ||
    fail "A did not record the card as handed over: $(a_q "select step, status from handoffs where card = 'ABC-122'")"
  [ -z "$(attachments_sent)" ] || fail "A's resume wrote in Linear: $(attachments_sent)"
}

# A handover over another machine's run that has ended takes the card over,
# as a hand-off would: A has a run of ABC-122 of its own and never wrote the
# attachment, C holds the card, B takes it from C and records its merge, and
# A hands the card over. The attachment then names mac-c in taken, not as
# where it came from. So once D has picked it up and its run has ended too,
# C's stale hand-off records the card as handed over, and writes nothing in
# Linear.
case_a_handover_over_an_ended_run_keeps_the_machines_the_card_was_taken_from() {
  handover_demo
  local out
  tab_closed
  another_machine c
  printf 'step: define\nstatus: done\nnext: plan\nsummary: Wrote it up on C.\n' | as_c task handoff demo ABC-122 >/dev/null 2>&1 ||
    fail "C's hand-off exited non-zero"
  as_b task pickup demo ABC-122 --take >/dev/null 2>&1 || fail "B's take exited non-zero"
  printf 'step: pr\nstatus: done\nnext: merged\nsummary: Merged on GitHub.\n' | as_b task handoff demo ABC-122 >/dev/null 2>&1 ||
    fail "B's merge exited non-zero"
  [ "$(jq -c '[.machine, .from, .next]' <<< "$(kept)")" = '["mac-b","mac-c","merged"]' ] ||
    fail "B's run of the card it took from mac-c did not end: $(kept)"
  out=$("$E" task handover demo ABC-122 2>&1) || fail "A's handover exited non-zero: $out"
  [ "$(jq -c '[.machine, .released, .taken, has("from")]' <<< "$(kept)")" = '["mac-a",true,["mac-c"],false]' ] ||
    fail "A's handover did not take the card over, keeping mac-c as a machine it was taken from: $(kept)"
  another_machine d
  as_d task pickup demo ABC-122 >/dev/null 2>&1 || fail "D's pickup exited non-zero"
  printf 'step: pr\nstatus: done\nnext: merged\nsummary: Merged on GitHub.\n' | as_d task handoff demo ABC-122 >/dev/null 2>&1 ||
    fail "D's merge exited non-zero"
  [ "$(jq -c '[.machine, .from, .taken, .next]' <<< "$(kept)")" = '["mac-d","mac-a",["mac-c"],"merged"]' ] ||
    fail "D's pickup and merge did not keep mac-c as a machine the card was taken from: $(kept)"
  rm -f "$TMP/curl-calls.log"
  out=$(printf 'step: plan\nstatus: done\nnext: breakdown\nsummary: Wrote the Plan on C.\n' | as_c task handoff demo ABC-122 2>&1) ||
    fail "C's hand-off exited non-zero: $out"
  [ "$(sqlite3 -init /dev/null -batch "$TMP/c/ocnus.db" "select step || ' ' || status from handoffs where card = 'ABC-122' order by id desc limit 1" 2>&1)" = 'handover done' ] ||
    fail "C did not record the card as handed over: $out"
  [ -z "$(attachments_sent)" ] || fail "C's stale hand-off wrote in Linear: $(attachments_sent)"
}

# A handover whose second check gets no answer from Linear keeps what the
# first check read: C hands over the card it took over, Linear fails the
# second read of its attachment, and the attachment it writes still names
# mac-a in taken, so A's resume says mac-c has the card and records it as
# handed over.
case_a_handover_keeps_the_first_checks_attachment_when_the_second_gets_no_answer() {
  taken_over_demo
  local out
  linear_afresh
  echo '{"errors":[{"message":"Linear is down for maintenance"}]}' > "$TMP/linear/2.json"
  out=$(as_c task handover demo ABC-122 2>&1) || fail "C's handover exited non-zero: $out"
  case $out in *'could not ask Linear who holds ABC-122'*) ;; *) fail "C's handover did not note that Linear did not answer: $out" ;; esac
  rm -f "$TMP/linear/2.json"
  [ "$(jq -c '[.machine, .released, .taken]' <<< "$(kept)")" = '["mac-c",true,["mac-a"]]' ] ||
    fail "C's handover did not keep mac-a as a machine the card was taken from: $(kept)"
  out=$("$E" task resume demo ABC-122 2>&1) && fail "A's resume exited zero once mac-c released the card: $out"
  case $out in
    *'ABC-122 was taken by mac-c at '*', and Linear has it released by mac-c now'*'Nothing was resumed.') ;;
    *) fail "A's resume did not say mac-c has the card: $out" ;;
  esac
}

# A handover that Linear answers neither check of writes nothing over the
# attachment it could not read: C's handover of the card it took over
# stops, saying so, and the attachment still has the card held by mac-c,
# with mac-a in taken.
case_a_handover_that_cannot_read_the_attachment_writes_nothing() {
  taken_over_demo
  local out
  linear_afresh
  echo '{"errors":[{"message":"Linear is down for maintenance"}]}' > "$TMP/linear/1.json"
  cp "$TMP/linear/1.json" "$TMP/linear/2.json"
  out=$(as_c task handover demo ABC-122 2>&1) && fail "C's handover exited zero though Linear answered neither check: $out"
  case $out in
    *'Linear did not say who holds ABC-122, before its write-up session was put away or after, so ABC-122 was not handed over'*) ;;
    *) fail "C's handover did not say why it stopped: $out" ;;
  esac
  rm -f "$TMP/linear/1.json" "$TMP/linear/2.json"
  [ -z "$(attachments_sent)" ] || fail "C's handover wrote in Linear: $(attachments_sent)"
  [ "$(jq -c '[.machine, .released, .taken]' <<< "$(kept)")" = '["mac-c",false,["mac-a"]]' ] ||
    fail "the attachment does not still have the card held by mac-c, with mac-a in taken: $(kept)"
}

# --- checking a card before a handover ---------------------------------------

# Run `task handover demo ABC-122 --check --json` on A, which has to exit
# zero with the result $1, and a why that says $2, or none for ready, and
# change nothing: A's store as it was, nothing asked of Linear, nothing sent
# to a terminal, no hc wait or kill, nothing asked of the app but ls, and no
# tab opened. Its answer is left in CHECKED.
#   checked <ready|agent|refused> [<what its why says>]
CHECKED=''
checked() {
  local before out
  before=$(shasum "$HOME/.config/ocnus/ocnus.db" 2>&1)
  rm -f "$TMP/curl-calls.log"
  : > "$TMP/hc-calls.log"; : > "$TMP/herdr-calls.log"
  CHECKED=''
  out=$("$E" task handover demo ABC-122 --check --json 2>&1) || { fail "task handover --check exited non-zero: $out"; return; }
  CHECKED=$out
  [ "$(jq -r .result <<< "$out" 2>&1)" = "$1" ] || fail "the result is not $1: $out"
  if [ "$1" = ready ]; then
    [ "$(jq -r .why <<< "$out" 2>&1)" = null ] || fail "a card that can go has a why: $out"
  else
    case $(jq -r '.why // ""' <<< "$out" 2>&1) in *"${2:-}"*) ;; *) fail "its why does not say '${2:-}': $out" ;; esac
  fi
  [ "$(shasum "$HOME/.config/ocnus/ocnus.db" 2>&1)" = "$before" ] || fail "the check changed the store: $out"
  [ -z "$(curl_calls)" ] || fail "the check asked Linear something: $(curl_calls)"
  [ -z "$(sends)" ] || fail "the check sent something to a terminal: $(sends)"
  ! grep -Eq '^(wait|kill) |^app (do|ui) ' "$TMP/hc-calls.log" || fail "the check waited on, killed or closed something: $(hc_calls)"
  [ "$(tab_calls)" = 0 ] && [ "$(hc_runs)" = 0 ] || fail "the check opened a tab: $(hc_calls)"
}

# The card's latest hand-off, its phase and what its agent is doing, from
# the answer `checked` left, as one line of JSON.
checked_card() { jq -c '[.step, .status, .next, .phase, .agent]' <<< "$CHECKED" 2>&1; }

# --check says a card can go when nothing stands in its way, changing
# nothing and asking Linear nothing: a write-up card whose agent's turn has
# ended, and one whose tab is closed. Its answer, with --json, names the card, its space, its latest hand-off, its
# phase and what its agent is doing, and its words say so too, with the
# command that hands it over. --json goes with --check alone, and `ocnus
# help` lists it.
case_handover_check_says_a_card_can_go() {
  handover_demo
  local out
  checked ready
  [ "$(jq -c '[.card, .space, .uncommitted]' <<< "$CHECKED")" = '["ABC-122","demo",[]]' ] ||
    fail "the answer does not name ABC-122 of demo, with nothing uncommitted: $CHECKED"
  [ "$(checked_card)" = '["plan","done","breakdown","write-up","idle"]' ] ||
    fail "the answer does not give the latest hand-off, the phase and the idle agent: $CHECKED"
  out=$("$E" task handover demo ABC-122 --check 2>&1) || fail "task handover --check exited non-zero: $out"
  case $out in
    'ABC-122 can be handed over now: nothing stands in the way. Hand it over with: ocnus task handover demo ABC-122'*'latest    plan done, then breakdown'*'phase     write-up'*'agent     idle, in its tab ABC-122') ;;
    *) fail "the check's words do not say the card can go, with its latest hand-off, phase and agent: $out" ;;
  esac
  tab_closed
  checked ready
  [ "$(jq -r .agent <<< "$CHECKED")" = 'not running' ] || fail "the agent of a closed tab is not 'not running': $CHECKED"
  out=$("$E" task handover demo ABC-122 --json 2>&1) && fail "task handover took --json without --check: $out"
  case $out in *'--json goes with --check alone'*) ;; *) fail "did not say --json goes with --check: $out" ;; esac
  case $("$E" help) in *'  ocnus task handover <space> <card> --check [--json]'*) ;;
    *) fail "ocnus help does not list task handover --check" ;; esac
}

# --check says why a card cannot go, reading the space as it is then, and
# changes nothing: in a build card's task with no agent running, it names
# each file that is changed, staged or untracked, in its answer's
# uncommitted and in its why, and once they are gone, it says the card can
# go, in its build phase; it refuses a card stacked on a slice below
# with no hand-offs here, naming that slice under its ID, as a stack is
# handed over whole, one with no hand-offs here, one that has ended and one
# handed over already, as the handover does; and a card approved whose
# build phase has not started can go, in its write-up phase, as its
# handover takes it.
case_handover_check_names_why_a_card_cannot_go() {
  build_handover_demo
  local a=$HOME/.config/ocnus
  tab_closed
  echo notes > "$BA/api/notes.txt"
  echo changed >> "$BA/api/orders.csv"
  echo staged > "$BA/api/staged.txt"
  git -C "$BA/api" add staged.txt
  checked refused 'changes that are not committed'
  for f in notes.txt orders.csv staged.txt; do
    case $(jq -r .why <<< "$CHECKED") in *"$f"*) ;; *) fail "its why does not name $f: $CHECKED" ;; esac
  done
  [ "$(jq -c '[.uncommitted[] | .worktree, (.files | sort_by(.file) | map(.file + " " + .state))]' <<< "$CHECKED")" = \
    '["api",["notes.txt untracked","orders.csv changed","staged.txt staged"]]' ] ||
    fail "uncommitted does not name each file with how it stands: $CHECKED"
  [ "$(jq -r .agent <<< "$CHECKED")" = 'not running' ] || fail "the agent is not 'not running': $CHECKED"
  git -C "$BA/api" rm -q --cached staged.txt
  rm "$BA/api/notes.txt" "$BA/api/staged.txt"
  git -C "$BA/api" checkout -q -- orders.csv
  checked ready
  [ "$(checked_card)" = '["build","done","review","build","not running"]' ] ||
    fail "the answer does not give the build card's latest hand-off and its phase, with no agent running: $CHECKED"
  a_q "create table if not exists stacks (space text not null, card text not null, repo text not null,
      below text not null, base text not null, sha text not null, at text not null, onto text, lease text,
      primary key (space, card, repo));
    insert into stacks (space, card, repo, below, base, sha, at)
      values ('demo', 'ABC-122', 'api', 'ABC-121', 'feat/abc-121-first', 'abc', '2026-12-01T09:30:00Z');" >/dev/null
  checked refused 'ABC-121:'$'\n''  ABC-121 has no hand-offs recorded'
  [ "$(jq -c '.stack' <<< "$CHECKED")" = '["ABC-121","ABC-122"]' ] || fail "the answer does not name the stack: $CHECKED"
  a_q "delete from stacks" >/dev/null
  handover_row "$a" breakdown done start
  checked ready
  [ "$(checked_card)" = '["breakdown","done","start","write-up","not running"]' ] ||
    fail "the answer does not give the approval as the latest hand-off, in the write-up phase, with no agent running: $CHECKED"
  handover_row "$a" pr done merged
  checked refused 'has ended'
  handover_row "$a" handover done
  checked refused 'was handed over already'
  a_q "delete from handoffs where card = 'ABC-122'" >/dev/null
  checked refused 'has no hand-offs recorded'
  [ "$(checked_card)" = '[null,null,null,null,null]' ] || fail "a card with no hand-offs has a hand-off: $CHECKED"
  [ -d "$BA/api" ] && [ -z "$(origin_refs refs/ocnus)" ] || fail "the check pushed or removed something"
}

# --check reads a build card's worktree with git status, which leaves the
# worktree's index as it was though a file's stat has changed, so that a git
# add or commit the card's agent runs meanwhile never meets an index.lock of
# its own. A worktree's copy runs it, and it leaves the machine as it was.
case_handover_check_leaves_the_worktrees_index_alone() {
  build_handover_demo
  local index=$HOME/Dev/api/.git/worktrees/api/index before out
  touch -t 202001010000 "$BA/api/orders.csv"
  echo notes > "$BA/api/notes.txt"
  before=$(cksum < "$index")
  checked agent 'notes.txt'
  [ "$(cksum < "$index")" = "$before" ] || fail "the check rewrote the worktree's index"
  as_worktree
  before=$(machine_snapshot)
  out=$("$E" task handover demo ABC-122 --check --json 2>&1) || fail "a worktree's copy's check exited non-zero: $out"
  [ "$(jq -r .result <<< "$out")" = agent ] || fail "a worktree's copy's check did not give agent: $out"
  [ "$(machine_snapshot)" = "$before" ] || fail "a worktree's copy's check changed the machine: $(diff <(echo "$before") <(machine_snapshot))"
}

# --check gives agent when only the card's agent stands in the way: an
# agent working in its tab, whose turn a handover would wait on, and a
# change not committed with the agent running, which it could commit or
# remove. It gives ready for an agent hc says works whose turn has ended,
# as the turn hooks say, and refused for a change not committed with no
# agent running, and for an agent that waits on a person, whose turn a
# handover would wait on until someone answers. It judges each terminal of
# the tab, as the handover does: a second terminal whose program reports no
# status, or that hc cannot answer for, is refused, and a second agent at
# work is waited on though the turn file says the first one's turn has
# ended. Run from a terminal of the card's tab, where a handover would wait
# on its own turn, it is refused. It hands nothing over.
case_handover_check_waits_on_the_agent() {
  build_handover_demo
  close_term t1 working
  checked agent "is working in its tab abc-122-export-orders"
  [ "$(jq -r .agent <<< "$CHECKED")" = working ] || fail "the agent is not working: $CHECKED"
  turn_at ABC-122 build stop t1
  checked ready
  [ "$(jq -r .agent <<< "$CHECKED")" = idle ] || fail "an agent whose turn has ended is not idle: $CHECKED"
  export HC_TERMINAL_ID=t1
  checked refused 'where a handover would wait on its own turn'
  unset HC_TERMINAL_ID
  # A second terminal in the build tab, t2.
  core_terminals abc-122-export-orders:t1,t2
  herdr_tabs abc-122-export-orders:t1,t2
  close_term t1 idle; close_term t2 program
  checked refused 't2, in ABC-122'"'"'s tab abc-122-export-orders, runs a program that reports no status'
  [ "$(jq -r .agent <<< "$CHECKED")" = unknown ] || fail "the agent of a tab with a program that reports no status is not unknown: $CHECKED"
  rm -f "$TMP/hc-get-t2.json"
  checked refused 't2, in ABC-122'"'"'s tab abc-122-export-orders, runs a program that reports no status, or hc cannot answer for it'
  close_term t1 working; close_term t2 working
  checked agent "ABC-122's agent in t2 is working in its tab abc-122-export-orders"
  case $(jq -r .why <<< "$CHECKED") in *'agent in t1 is working'*) fail "the agent whose turn has ended is read as working: $CHECKED" ;; esac
  rm -f "$(turn_file demo ABC-122 build)" "$TMP/hc-get-t2.json"
  core_terminals abc-122-export-orders:t1
  herdr_tabs abc-122-export-orders:t1
  close_term t1 idle
  checked ready
  echo notes > "$BA/api/notes.txt"
  checked agent 'notes.txt'
  case $(jq -r .why <<< "$CHECKED") in *'so it can commit them or remove them first'*) ;;
    *) fail "its why does not say the agent can commit or remove the change: $CHECKED" ;; esac
  [ "$(jq -c '.uncommitted | map(.worktree, .files)' <<< "$CHECKED")" = '["api",[{"file":"notes.txt","state":"untracked"}]]' ] ||
    fail "uncommitted does not name notes.txt: $CHECKED"
  close_term t1 blocked
  checked refused 'waits on a person in its tab abc-122-export-orders'
  tab_closed
  checked refused 'notes.txt'
  [ "$(jq -r .agent <<< "$CHECKED")" = 'not running' ] || fail "the agent is not 'not running': $CHECKED"
  [ -f "$BA/api/notes.txt" ] && [ -z "$(origin_refs refs/ocnus)" ] || fail "the check pushed or removed something"
}

# --- listing what can be handed over ------------------------------------------

# Record a hand-off of the card $2 of the space $1 straight into A's store:
# the step $3, the status $4 and what comes next $5, left empty when it is
# not given. None of them may hold a '.
#   card_row <space> <card> <step> <status> [<next>]
card_row() {
  a_q "insert into handoffs (at, space, card, step, status, next)
    values ('$(date -u +%Y-%m-%dT%H:%M:%SZ)', '$1', '$2', '$3', '$4', nullif('${5:-}', ''));" >/dev/null ||
    fail "could not record $2's $3 row in $1"
}

# Given no card, --check gives each card of the space with hand-offs here
# that has neither ended nor been handed over, in the order of their IDs,
# each with its result and why, as --check gives it for that card alone,
# and its words list them by their result, each with its latest hand-off,
# its phase and its agent, its reasons under it, and for a card that can go
# the command that hands it over. A card approved and not started can go.
# A card that has ended, one handed over
# already and a card of another space are left out. It changes nothing,
# asks Linear nothing and hands nothing over. With no card to check, it
# says so.
case_handover_check_lists_every_card() {
  handover_demo
  local out card one before
  close_term t1 working
  card_row demo ABC-7 breakdown done start
  card_row demo ABC-5 pr done merged
  card_row demo ABC-6 build done review
  card_row demo ABC-6 handover done
  card_row other XYZ-1 define done plan
  before=$(shasum "$HOME/.config/ocnus/ocnus.db" 2>&1)
  rm -f "$TMP/curl-calls.log"
  : > "$TMP/hc-calls.log"; : > "$TMP/herdr-calls.log"
  out=$("$E" task handover demo --check --json 2>&1) || { fail "task handover demo --check --json exited non-zero: $out"; return; }
  [ "$(printf '%s\n' "$out" | grep -c '')" = 1 ] || fail "the JSON is not one line: $out"
  [ "$(jq -c '[.space, [.cards[] | [.card, .space, .result]]]' <<< "$out" 2>&1)" = \
    '["demo",[["ABC-7","demo","ready"],["ABC-9","demo","ready"],["ABC-122","demo","agent"]]]' ] ||
    fail "the cards are not each listed with its space and result, in the order of their IDs: $out"
  for card in ABC-7 ABC-9 ABC-122; do
    one=$("$E" task handover demo "$card" --check --json 2>&1) || fail "task handover demo $card --check --json exited non-zero: $one"
    [ "$(jq -c --arg c "$card" '.cards[] | select(.card == $c)' <<< "$out")" = "$one" ] ||
      fail "$card's part is not what --check gives for it alone: $out"
  done
  [ "$(jq -r '.cards[] | select(.card == "ABC-7") | .why' <<< "$out")" = null ] ||
    fail "ABC-7, approved and not started, has a why: $out"
  case $(jq -r '.cards[] | select(.card == "ABC-122") | .why' <<< "$out") in
    *'is working in its tab ABC-122'*) ;; *) fail "ABC-122's why does not say its agent is working: $out" ;; esac

  out=$("$E" task handover demo --check 2>&1) || fail "task handover demo --check exited non-zero: $out"
  case $out in
    "Cards in 'demo' and whether each can be handed over now"$'\n'"Ready to hand over now:"$'\n'"  ABC-7  breakdown done, then start, write-up phase, agent not running"$'\n'"      hand it over with: ocnus task handover demo ABC-7"$'\n'"  ABC-9  define done, then plan, write-up phase, agent not running"$'\n'"      hand it over with: ocnus task handover demo ABC-9"$'\n'"Ready once its agent has done what is said, and not handed over until then:"$'\n'"  ABC-122  plan done, then breakdown, write-up phase, agent working"$'\n'"      ABC-122's agent in t1 is working in its tab ABC-122"*) ;;
    *) fail "the words do not list the cards by their result, each with its reasons: $out" ;;
  esac
  case $out in *ABC-5* | *ABC-6* | *XYZ-1*) fail "listed a card that has ended, was handed over or is of another space: $out" ;; esac

  [ "$(shasum "$HOME/.config/ocnus/ocnus.db" 2>&1)" = "$before" ] || fail "the check changed the store"
  [ -z "$(curl_calls)" ] || fail "the check asked Linear something: $(curl_calls)"
  [ -z "$(attachments_sent)" ] || fail "the check wrote in Linear: $(attachments_sent)"
  [ -z "$(sends)" ] || fail "the check sent something to a terminal: $(sends)"
  ! grep -Eq '^(wait|kill) |^app (do|ui) ' "$TMP/hc-calls.log" || fail "the check waited on, killed or closed something: $(hc_calls)"
  [ "$(tab_calls)" = 0 ] && [ "$(hc_runs)" = 0 ] || fail "the check opened a tab: $(hc_calls)"

  a_q "delete from handoffs where space = 'demo' and card not in ('ABC-5', 'ABC-6')" >/dev/null
  out=$("$E" task handover demo --check 2>&1) || fail "task handover demo --check exited non-zero with no card to check: $out"
  [ "$out" = "No card in 'demo' to check: none has hand-offs on this machine that have not ended or been handed over." ] ||
    fail "with no card to check, it said: $out"
  out=$("$E" task handover demo --check --json 2>&1) || fail "task handover demo --check --json exited non-zero with no card to check: $out"
  [ "$out" = '{"space":"demo","cards":[]}' ] || fail "with no card to check, the JSON is: $out"
}

# Without --check, a handover takes the one card it is given: with no card,
# or with --all, it is a usage error, and hands nothing over, writes nothing
# in Linear, records no row and sends nothing to a terminal. --all takes the
# space's place, with --check, and --json alone after it.
case_handover_without_a_card_needs_check() {
  handover_demo
  refused a 'which card?' handover demo
  refused a 'usage: ocnus task handover' handover --all
  refused a 'usage: ocnus task handover' handover --all --json
  refused a 'usage: ocnus task handover' handover --all demo --check
  refused a 'usage: ocnus task handover' handover --all demo ABC-122 --check
  refused a 'unknown option for task handover: --yaml' handover --all --check --yaml
  [ "$(kept)" = '' ] || fail "Linear has an attachment for ABC-122: $(kept)"
  case $("$E" help) in *'  ocnus task handover <space> --check [--json]'*'  ocnus task handover --all --check [--json]'*) ;;
    *) fail "ocnus help does not list task handover --check with no card, and with --all" ;; esac
}

# With --all in the space's place, --check lists every space's cards, as it
# lists each space's, in the order `space ls` lists the spaces, each under a
# line that names its space and each card's line starting with it, and a
# space that cannot be read named with why, while the others are listed. It
# leaves out a space with no card to check, and says when no space has one.
# With --json, each space's part is what --check gives for that space, or
# its error. It exits 0, and changes nothing.
case_handover_check_all_names_each_space() {
  handover_demo
  local out space one before
  space_made other
  space_made broken
  space_made quiet
  card_row other XYZ-1 define done plan
  chmod 000 "$P/broken"
  before=$(shasum "$HOME/.config/ocnus/ocnus.db" 2>&1)
  out=$("$E" task handover --all --check --json 2>&1) || fail "task handover --all --check --json exited non-zero: $out"
  [ "$(printf '%s\n' "$out" | grep -c '')" = 1 ] || fail "the JSON is not one line: $out"
  [ "$(jq -c '[.spaces[] | [.space, (.error != null), ([.cards[]?.card])]]' <<< "$out" 2>&1)" = \
    '[["broken",true,[]],["demo",false,["ABC-9","ABC-122"]],["other",false,["XYZ-1"]],["quiet",false,[]]]' ] ||
    fail "the spaces are not listed in the order space ls gives, each with its cards, and broken with its error: $out"
  case $(jq -r '.spaces[] | select(.space == "broken") | .error' <<< "$out") in
    *"could not open the space's folder"*) ;; *) fail "broken's error does not say its folder could not be opened: $out" ;; esac
  for space in demo other quiet; do
    one=$("$E" task handover "$space" --check --json 2>&1) || fail "task handover $space --check --json exited non-zero: $one"
    [ "$(jq -c --arg s "$space" '.spaces[] | select(.space == $s)' <<< "$out")" = "$one" ] ||
      fail "$space's part is not what --check gives for $space: $out"
  done
  out=$("$E" task handover --all --check 2>&1) || fail "task handover --all --check exited non-zero: $out"
  grep -qx "Could not check the cards in 'broken': could not open the space's folder, .*" <<< "$out" ||
    fail "did not name broken with why it could not be read: $out"
  grep -qxF "Cards in 'demo' and whether each can be handed over now" <<< "$out" &&
    grep -qxF "Cards in 'other' and whether each can be handed over now" <<< "$out" ||
    fail "did not list demo and other each under its name: $out"
  grep -qxF '  demo  ABC-9  define done, then plan, write-up phase, agent not running' <<< "$out" &&
    grep -qxF '  other  XYZ-1  define done, then plan, write-up phase, agent not running' <<< "$out" &&
    grep -qxF '      hand it over with: ocnus task handover other XYZ-1' <<< "$out" ||
    fail "a card's line does not start with its space: $out"
  case $out in *quiet*) fail "listed quiet, which has no card to check: $out" ;; esac
  [ "$(shasum "$HOME/.config/ocnus/ocnus.db" 2>&1)" = "$before" ] || fail "the check changed the store"
  [ -z "$(sends)" ] || fail "the check sent something to a terminal: $(sends)"
  chmod 755 "$P/broken"
  a_q "delete from handoffs" >/dev/null
  out=$("$E" task handover --all --check 2>&1) || fail "task handover --all --check exited non-zero with no card to check: $out"
  [ "$out" = 'No card to check for a handover in any space.' ] || fail "with no card to check, it said: $out"
}

# --- the Machine label ------------------------------------------------------

# A handover takes mac-a's label of the Machine group off the card once the
# release reads back, and the pickup on mac-b puts mac-b's on once its hold
# reads back, each in one change that sends nothing of the card's other
# labels.
case_handover_and_pickup_move_the_machine_label() {
  handover_demo
  local out
  tab_closed
  card_labels ABC-122 '[{"id":"type-fix","name":"fix","parent":{"name":"Type"}},{"id":"machine-mac-a","name":"mac-a","parent":{"name":"Machine"}}]'
  out=$("$E" task handover demo ABC-122 2>&1) || fail "task handover exited non-zero: $out"
  [ -z "$(machine_label ABC-122)" ] || fail "the handover did not take the Machine label off: $(label_changes)"
  [ "$(label_changes)" = '{"id":"uuid-ABC-122","input":{"removedLabelIds":["machine-mac-a"]}}' ] ||
    fail "the handover did not take mac-a's label off alone: $(label_changes)"
  agent_stub claude
  rm -f "$TMP/curl-calls.log"
  out=$(as_b task pickup demo ABC-122 2>&1) || fail "task pickup exited non-zero: $out"
  [ "$(machine_label ABC-122)" = mac-b ] || fail "the pickup did not put mac-b's label on: $(label_changes)"
  [ "$(label_changes)" = '{"id":"uuid-ABC-122","input":{"addedLabelIds":["machine-mac-b"]}}' ] ||
    fail "the pickup did not put mac-b's label on alone: $(label_changes)"
  [ "$(jq -r '[.[].name] | join(",")' "$TMP/linear/labels-ABC-122.json")" = fix,mac-b ] ||
    fail "the card's other labels did not stay: $(cat "$TMP/linear/labels-ABC-122.json")"
}

# The Machine label of B's pickup, which Linear refuses for an error that
# may pass, is kept on B, in place of the note that it was not changed, and
# B's watch makes it once Linear can be asked, as it makes a kept move. B
# picks the card up while Linear refuses the question for its label, then
# hands it over, and the handover's label off, kept the same way, replaces
# the pickup's label on: B's watch makes the later one alone, so no change
# ever puts mac-b's label on, and the card ends with none. B then picks the
# card up again, still refused, and B's watch puts mac-b's label on, with
# the card's other labels left as they are. Before this change, each
# refused label was a note, and the card stayed with the label it had.
case_a_machine_label_linear_refused_is_kept_then_made() {
  handover_demo
  local out
  tab_closed
  stub_gh
  card_labels ABC-122 '[{"id":"type-fix","name":"fix","parent":{"name":"Type"}},{"id":"machine-mac-a","name":"mac-a","parent":{"name":"Machine"}}]'
  "$E" task handover demo ABC-122 >/dev/null 2>&1 || fail "task handover on A exited non-zero"
  agent_stub claude
  holder_refuses label 503
  out=$(as_b task pickup demo ABC-122 2>&1) || fail "task pickup on B exited non-zero: $out"
  case $out in
    *"ABC-122's label (on) is kept: Linear answered with an error: Service unavailable; ocnus's watch makes it at "*) ;;
    *) fail "the pickup did not say its label is kept: $out" ;;
  esac
  case $out in *"could not ask Linear for ABC-122's Machine label"*) fail "the pickup noted the label was not changed, though it is kept: $out" ;; esac
  handover_row "$TMP/b" breakdown needs-human '' '' 'Approve ABC-122?' 'approve | change'
  out=$(as_b task handover demo ABC-122 2>&1) || fail "task handover on B exited non-zero: $out"
  case $out in *"ABC-122's label (off) is kept: "*) ;; *) fail "the handover did not say its label is kept: $out" ;; esac
  [ "$(b_q "select kind || ' ' || arg || ' ' || state from linear_writes order by id")" = 'label on replaced
label off kept' ] || fail "the handover's label did not replace the pickup's: $(b_q 'select * from linear_writes')"
  [ "$(b_q "select count(*) from handoffs h join linear_writes w on w.row = h.id where h.card = 'ABC-122' and h.step = 'handover'")" = 1 ] ||
    fail "the handover's label is not kept for its row: $(b_q 'select * from linear_writes')"
  holder_refuses label none
  b_q "update linear_writes set due = strftime('%s', 'now') - 1;" >/dev/null
  rm -f "$TMP/curl-calls.log"
  out=$(HC_TERMINAL_ID=t9 as_b task merges --once 2>&1) || fail "B's pass exited non-zero: $out"
  [ -z "$(machine_label ABC-122)" ] && [ -z "$(label_changes)" ] ||
    fail "B's pass did not make the later label alone: $(machine_label ABC-122) $(label_changes) $out"
  [ "$(b_q "select state from linear_writes order by id" | tr '\n' ' ')" = 'replaced made ' ] ||
    fail "B's pass did not mark the label made: $(b_q 'select * from linear_writes')"
  holder_refuses label 503
  out=$(as_b task pickup demo ABC-122 2>&1) || fail "task pickup on B, again, exited non-zero: $out"
  holder_refuses label none
  b_q "update linear_writes set due = strftime('%s', 'now') - 1;" >/dev/null
  rm -f "$TMP/curl-calls.log"
  out=$(HC_TERMINAL_ID=t9 as_b task merges --once 2>&1) || fail "B's second pass exited non-zero: $out"
  [ "$(machine_label ABC-122)" = mac-b ] || fail "B's pass did not put mac-b's label on: $(label_changes) $out"
  [ "$(label_changes)" = '{"id":"uuid-ABC-122","input":{"addedLabelIds":["machine-mac-b"]}}' ] ||
    fail "B's pass did not put mac-b's label on alone: $(label_changes)"
  [ "$(jq -r '[.[].name] | join(",")' "$TMP/linear/labels-ABC-122.json")" = fix,mac-b ] ||
    fail "the card's other labels did not stay: $(cat "$TMP/linear/labels-ABC-122.json")"
}

# A take on mac-b of a card that mac-a holds, its hand-offs having put
# mac-a's label on it, leaves the card with mac-b's label alone, in one
# change that takes mac-a's off.
case_take_moves_the_machine_label() {
  handover_demo
  local out
  a_hands 'step: plan
status: done
next: breakdown
summary: Revised the Plan.'
  [ "$(machine_label ABC-122)" = mac-a ] || fail "A's hand-off did not put mac-a's label on: $(label_changes)"
  agent_stub claude
  rm -f "$TMP/curl-calls.log"
  out=$(as_b task pickup demo ABC-122 --take 2>&1) || fail "task pickup --take exited non-zero: $out"
  [ "$(machine_label ABC-122)" = mac-b ] || fail "the take did not leave mac-b's label alone: $(label_changes)"
  [ "$(label_changes)" = '{"id":"uuid-ABC-122","input":{"addedLabelIds":["machine-mac-b"],"removedLabelIds":["machine-mac-a"]}}' ] ||
    fail "the take did not move the label in one change: $(label_changes)"
}

# --- tasks: telling the card's agent before a handover ----------------------

# The agent in t1 of ABC-122's tab, told by `task handover --tell-agent`:
# it starts a turn on the message, the turn ends, and /exit leaves t1 with
# its shell. It is working when $1 is working, and its turn has ended when
# it is idle, the default.
#   told_agent [idle|working]
told_agent() {
  close_term t1 "${1:-idle}"
  close_term t1 working after-send
  close_term t1 idle after-wait
  close_term t1 shell after-send.next
}

# The agent of ABC-122's build task commits every change in the worktree $1
# when it is sent the message, as one told to commit does, before hc says
# its turn has started: the stand-in hc that is in place commits there when
# it is asked to send anything but /exit.
agent_commits() {
  mv "$TMP/bin/hc" "$TMP/bin/hc-before-commit"
  stand_in "$TMP/bin/hc" <<END
#!/usr/bin/env bash
if [ "\$1" = send ] && [ "\${3:-}" != /exit ]; then
  git -C "$1" add -A && git -C "$1" -c user.name=agent -c user.email=agent@example.com commit -q -m 'feat: the rest of the export'
fi
exec "$TMP/bin/hc-before-commit" "\$@"
END
}

# The message the handover sent to t1, as hc was given it, or nothing.
message_sent() { sends | grep -v '^send t1 /exit$' | sed 's/^send t1 //'; }

# The message says the card is moving to another machine with `task
# handover`, that this is no step's hand-off, so that the agent records
# none, and to stop its test runs and end its turn, on one line, with
# nothing left to fill in. A build card's says to commit every change on
# the task's branch too; a write-up card's does not.
#   message_says <the message> <build|write-up>
message_says() {
  local want
  [ -n "$1" ] || { fail "no message was sent to the agent"; return; }
  [ "$(printf '%s\n' "$1" | wc -l | tr -d ' ')" = 1 ] || fail "the message is not one line: $1"
  for want in 'ocnus-handover: ABC-122 is moving to another machine.' '`ocnus task handover`' \
      "This is not a step's hand-off" 'record no hand-off with `ocnus task handoff`' \
      'Stop any test run you started or wait on' 'Then end your turn, asking nothing.'; do
    case $1 in *"$want"*) ;; *) fail "the message does not say '$want': $1" ;; esac
  done
  case $1 in *'{'*) fail "the message has a part left to fill in: $1" ;; esac
  case $2/$1 in
    build/*'Commit every change in the task'"'"'s worktrees on the task'"'"'s branch'*'Push nothing.'*) ;;
    build/*) fail "a build card's message does not say to commit every change: $1" ;;
    */*'Commit every change'*) fail "a $2 card's message says to commit: $1" ;;
  esac
}

# With --tell-agent, a build card whose task has a change not committed,
# which a handover alone refuses, is handed over once its agent has done
# what it was told: the message from prompts/task-handover.md goes to the
# agent's terminal with hc send, as from the terminal the handover runs in,
# before the handover waits for the turn to end and ends the session with
# /exit, sent as typed. The agent commits in that turn, so the commit is
# pushed to refs/ocnus/wip/<branch>, Linear has the card released, and the
# task is thrown away.
case_handover_tell_agent_sends_the_message_then_hands_over() {
  build_handover_demo
  local out head
  echo notes > "$BA/api/notes.txt"
  refused a 'notes.txt' handover demo ABC-122
  told_agent
  agent_commits "$BA/api"
  callers_afresh
  out=$(HC_TERMINAL_ID=t7 "$E" task handover demo ABC-122 --tell-agent 2>&1) ||
    fail "task handover --tell-agent exited non-zero: $out"
  message_says "$(message_sent)" build
  [ "$(close_order | grep -E '^(wait|send|app do) ' | sed 's/^send t1 ocnus-handover: .*/send t1 <the message>/')" = "send t1 <the message>
wait t1
send t1 /exit
app do tab.close {\"id\":\"tb-abc-122-export-orders\"}" ] ||
    fail "did not tell the agent, then wait for its turn, end the session and close the tab: $(close_order)"
  [ "$(send_callers)" = 'send t1 t7
send t1 -' ] || fail "the message did not go as from the handover's terminal, or /exit not as typed: $(send_callers)"
  case $out in
    *'agent     told t1 that ABC-122 is moving to another machine'*'Handed over ABC-122'*) ;;
    *) fail "did not say it told the agent, then handed the card over: $out" ;;
  esac
  head=$(git -C "$ORIGIN" rev-parse "refs/ocnus/wip/$BRANCH" 2>&1)
  [ "$(git -C "$ORIGIN" show --format= --name-only "$head" 2>&1)" = notes.txt ] ||
    fail "origin's wip ref is not at the agent's commit of notes.txt: $(origin_refs refs/ocnus)"
  [ "$(jq -r '.metadata.released' <<< "$(attachments_sent)")" = true ] || fail "Linear does not have the card released: $(attachments_sent)"
  [ ! -e "$BA" ] || fail "the task is still there: $(ls -A "$BA" 2>&1)"
}

# A write-up card's agent at work is told too, with no word of commits,
# while its turn goes on, then its session is put away once the turn has
# ended, and the card is released.
case_handover_tell_agent_tells_a_write_up_agent_at_work() {
  handover_demo
  local out
  told_agent working
  out=$("$E" task handover demo ABC-122 --tell-agent 2>&1) || fail "task handover --tell-agent exited non-zero: $out"
  message_says "$(message_sent)" write-up
  [ "$(sends | sed 's/^send t1 ocnus-handover: .*/send t1 <the message>/')" = 'send t1 <the message>
send t1 /exit' ] || fail "did not send the message, then /exit: $(sends)"
  [ "$(jq -r '.metadata | "\(.released) \(.step) \(.status)"' <<< "$(attachments_sent)")" = 'true plan done' ] ||
    fail "Linear does not have the card released at plan done: $(attachments_sent)"
  [ "$(a_q "select step || ' ' || status from handoffs where card = 'ABC-122' order by id desc limit 1")" = 'handover done' ] ||
    fail "the card's latest row is not its handover"
}

# An agent told to commit that ends its turn with the change still there
# leaves the card on this machine: its session is put away, as the
# handover puts it away before it checks the task again, but nothing is
# pushed or written in Linear, no handover row is recorded, the task is
# left as it is, and the handover says what it found.
case_handover_tell_agent_leaves_a_card_whose_agent_did_not_commit() {
  build_handover_demo
  local out before
  echo notes > "$BA/api/notes.txt"
  told_agent
  before=$(rows_on a)
  if out=$("$E" task handover demo ABC-122 --tell-agent 2>&1); then
    fail "task handover --tell-agent exited zero with the change still there: $out"
  fi
  case $out in
    *'notes.txt'*'Its agent was told to commit and to end its turn'*'nothing was pushed or written in Linear, and ABC-122 stays on this machine.'*) ;;
    *) fail "did not name the change left, with nothing pushed or written in Linear: $out" ;;
  esac
  message_says "$(message_sent)" build
  [ "$(sends | grep -cx 'send t1 /exit')" = 1 ] || fail "did not put the session away: $(sends)"
  [ -z "$(origin_refs refs/ocnus)" ] || fail "pushed a wip ref: $(origin_refs refs/ocnus)"
  [ -z "$(attachments_sent)" ] || fail "wrote in Linear: $(attachments_sent)"
  [ "$(rows_on a)" = "$before" ] || fail "recorded a row of ABC-122's"
  [ -f "$BA/api/notes.txt" ] && has_branch "$HOME/Dev/api" "$BRANCH" || fail "did not leave the task as it was"
}

# --tell-agent tells no agent, and hands nothing over, when none can take
# the message: a parked card, whose tab is closed, an agent that waits on
# a person or hit an error, and a terminal whose program reports no
# status. It is not given with --check, and `ocnus help` lists it.
case_handover_tell_agent_refuses_with_no_agent() {
  build_handover_demo
  local out
  echo notes > "$BA/api/notes.txt"
  tab_closed
  refused a "no agent of ABC-122's is running in its build tab, so there is none to tell" handover demo ABC-122 --tell-agent
  core_terminals abc-122-export-orders:t1
  herdr_tabs abc-122-export-orders:t1
  close_term t1 blocked
  refused a 'waits on a person in its tab abc-122-export-orders' handover demo ABC-122 --tell-agent
  close_term t1 error
  refused a 'hit an error in its tab abc-122-export-orders' handover demo ABC-122 --tell-agent
  close_term t1 program
  refused a 'runs a program that reports no status' handover demo ABC-122 --tell-agent
  [ -f "$BA/api/notes.txt" ] && [ -z "$(origin_refs refs/ocnus)" ] || fail "pushed or removed something"
  out=$("$E" task handover demo ABC-122 --tell-agent --check 2>&1) && fail "task handover took --tell-agent with --check: $out"
  case $out in *'give one of them'*) ;; *) fail "did not say --tell-agent and --check go apart: $out" ;; esac
  case $("$E" help) in *'  ocnus task handover <space> <card> --tell-agent'*) ;;
    *) fail "ocnus help does not list task handover --tell-agent" ;; esac
}

# The agent in t1 of ABC-122's write-up tab writes its turn file when it is
# sent the message, as its turn hooks would: stop at once, for a turn that
# starts and ends between two looks, go, for one that takes a while, then
# stop once the handover first waits 5 seconds for its turn to end, so that
# go is always seen first and stop at a later look, or go alone, for one
# that never marks its end, as a turn interrupted with Esc, or a session
# that exits mid-turn. With go-stop, the stand-in for `sleep` logs the
# seconds it was given, as stub_sleep's does, and returns at once, and the
# stop it writes is stamped with the second that wait would end in, 5 on
# from now, so that the turn ends in a later second than the one before.
#   agent_turns <stop | go-stop | go>
agent_turns() {
  local file
  file=$(turn_file demo ABC-122 write-up)
  mv "$TMP/bin/hc" "$TMP/bin/hc-before-turn"
  stand_in "$TMP/bin/hc" <<END
#!/usr/bin/env bash
if [ "\$1" = send ] && [ "\${3:-}" != /exit ]; then
  "$TMP/bin/hc-before-turn" "\$@" || exit
  case $1 in
    stop) printf 'stop %s t1\n' "\$(date +%s)" > "$file" ;;
    go | go-stop) printf 'go %s t1\n' "\$(date +%s)" > "$file" ;;
  esac
  exit 0
fi
exec "$TMP/bin/hc-before-turn" "\$@"
END
  [ "$1" = go-stop ] || return 0
  stand_in "$TMP/bin/sleep" <<END
#!/usr/bin/env bash
if [ "\$*" = 5 ] && ! grep -qx 5 "$TMP/sleep-calls.log" 2> /dev/null; then
  printf 'stop %s t1\n' "\$((\$(date +%s) + 5))" > "$file"
fi
echo "\$*" >> "$TMP/sleep-calls.log"
END
}

# The clock held in the second this is called in: a stand-in for `date`
# that answers `date +%s` with that second, as a run on a fast machine sees
# a handover's quick steps all fall in one second, and runs the real one
# for anything else, as stub_host's does.
clock_held() {
  printf '#!/usr/bin/env bash\nif [ "$*" = +%%s ]; then echo %s; exit 0; fi\nexec /bin/date "$@"\n' \
    "$(/bin/date +%s)" | stand_in "$TMP/bin/date"
}

# An agent that reports no status to Herdr, at rest by its turn file, is
# told, and the handover sees it start on the message by its turn file,
# which says go, as hc says nothing of its turn, then waits for its turn
# file to say stop before it puts the session away and hands the card over.
# The clock is held in one second, as a fast machine runs the handover's
# looks, so the told turn's stop is stamped with the second its wait ends
# in: a stop written in the same second as the one before it is the same
# line, which the handover reads as no turn at all (turn_moved, in
# cli/lib/turns.sh), and no real agent's turn on the message ends in the
# second its last turn ended.
case_handover_tell_agent_waits_on_an_agent_that_reports_no_status() {
  handover_demo
  local out
  close_term t1 claude:ABC-122:write-up
  close_term t1 claude:ABC-122:write-up after-send
  close_term t1 shell after-send.next
  clock_held
  turn_at ABC-122 write-up stop t1
  agent_turns go-stop
  out=$("$E" task handover demo ABC-122 --tell-agent 2>&1) || fail "task handover --tell-agent exited non-zero: $out"
  case $out in
    *'agent     told t1'*'waiting for the turn in t1 to end, as its agent reports no status to Herdr'*'Handed over ABC-122'*) ;;
    *) fail "did not tell the agent, wait for its turn to end, then hand the card over: $out" ;;
  esac
  [ "$(sleeps | tr ' ' '\n' | grep -cx 5)" = 1 ] || fail "did not wait once for the turn to end: $(sleeps)"
  message_says "$(message_sent)" write-up
  [ "$(sends | sed 's/^send t1 ocnus-handover: .*/send t1 <the message>/')" = 'send t1 <the message>
send t1 /exit' ] || fail "did not send the message, then /exit: $(sends)"
  [ "$(jq -r '.metadata.released' <<< "$(attachments_sent)")" = true ] || fail "Linear does not have the card released: $(attachments_sent)"
}

# An agent whose turn on the message starts and ends between two looks,
# with hc saying idle at each, is seen to have taken it by its turn file,
# which says stop, written from its terminal since the message was sent,
# and the card is handed over without waiting out the time an agent has
# to start.
case_handover_tell_agent_sees_a_turn_that_ended_between_looks() {
  handover_demo
  local out start
  close_term t1 idle
  close_term t1 idle after-send
  close_term t1 shell after-send.next
  turn_at ABC-122 write-up stop t1 30
  agent_turns stop
  start=$(date +%s)
  out=$("$E" task handover demo ABC-122 --tell-agent 2>&1) || fail "task handover --tell-agent exited non-zero: $out"
  [ "$(($(date +%s) - start))" -lt 10 ] || fail "waited out the time an agent has to start on the message"
  case $out in *'Handed over ABC-122'*) ;; *) fail "did not hand the card over: $out" ;; esac
  [ "$(sends | sed 's/^send t1 ocnus-handover: .*/send t1 <the message>/')" = 'send t1 <the message>
send t1 /exit' ] || fail "did not send the message, then /exit: $(sends)"
}

# An agent that reports no status, whose session exits mid-turn, so that
# its turn file is left at go, is not waited on once its terminal is back
# at its shell: the close sees to it, and the card is handed over.
case_handover_tell_agent_goes_on_when_the_agent_exits_mid_turn() {
  handover_demo
  local out
  close_term t1 claude:ABC-122:write-up
  close_term t1 shell after-send
  turn_at ABC-122 write-up stop t1
  agent_turns go
  stub_sleep
  out=$("$E" task handover demo ABC-122 --tell-agent 2>&1) || fail "task handover --tell-agent exited non-zero: $out"
  case $out in *'Handed over ABC-122'*) ;; *) fail "did not hand the card over: $out" ;; esac
  case " $(sleeps) " in *' 5 '*) fail "waited on an agent that had exited: $(sleeps)" ;; esac
  [ "$(jq -r '.metadata.released' <<< "$(attachments_sent)")" = true ] || fail "Linear does not have the card released: $(attachments_sent)"
}

# An agent that reports no status, whose turn on the message never marks
# its end, as one interrupted with Esc, is waited on for 5 minutes, a look
# each 5 seconds, then the card stays on this machine, with nothing written
# in Linear, and the handover says why.
case_handover_tell_agent_stops_waiting_on_a_turn_that_never_ends() {
  handover_demo
  local out
  close_term t1 claude:ABC-122:write-up
  close_term t1 claude:ABC-122:write-up after-send
  turn_at ABC-122 write-up stop t1
  agent_turns go
  stub_sleep
  if out=$("$E" task handover demo ABC-122 --tell-agent 2>&1); then
    fail "task handover --tell-agent exited zero with the turn still going: $out"
  fi
  case $out in
    *'has not ended 300 seconds after it started on the message'*'a turn interrupted with Esc marks no end'*'Nothing was written in Linear, and ABC-122 stays on this machine'*) ;;
    *) fail "did not say the turn had not ended, with nothing written: $out" ;;
  esac
  [ "$(sleeps | tr ' ' '\n' | grep -cx 5)" = 60 ] || fail "did not look 60 times, 5 seconds apart: $(sleeps)"
  [ -z "$(attachments_sent)" ] || fail "wrote in Linear: $(attachments_sent)"
  [ "$(sends | grep -c '^send t1 /exit$')" = 0 ] || fail "sent /exit to an agent mid-turn: $(sends)"
}
