# Tests for what the list of a space's cards gives the Step counts section
# and the card list: how many cards are at each step, what the card list shows
# of each card, and the two mods that draw them. Sourced by test/run.sh.

# What the hand-off areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/handoff.sh"

# --- how many cards are at each step, for the Step counts section -----------

# The counts in the list's JSON in $out, a step to a line: its name, how many
# cards are on it, their marks between brackets, with a comma between, and
# its text.
counts() { printf '%s' "$out" | jq -r '.counts[]? | "\(.step) \(.count) [\(.marks | join(","))] \(.text)"'; }
# What they are with no card on any step.
NO_COUNTS='research 0 [] 0
define 0 [] 0
plan 0 [] 0
breakdown 0 [] 0
start 0 [] 0 held
refresh 0 [] 0
build 0 [] 0
review 0 [] 0
pr 0 [] 0'
# Read demo's list of cards again, into $out, and fail unless its counts have
# the steps $2 and no other with a card on it: each as `<step> <count>
# [<marks>]`, the marks with a comma between, with `; ` between two steps, in
# the order of the steps, or nothing when no step has a card. The counts must
# also name the nine steps in order, research first, each with its count as
# its text, and start with how many are held. $1 says what the case is.
counts_are() {
  local what=$1 got
  out=$("$E" task log demo --json) || { fail "$what: task log --json exited non-zero: $out"; return; }
  got=$(printf '%s' "$out" |
    jq -r '[.counts[]? | select(.count > 0) | "\(.step) \(.count) [\(.marks | join(","))]"] | join("; ")')
  [ "$got" = "$2" ] || fail "$what: the counts are '$got', not '$2'"
  got=$(printf '%s' "$out" | jq -r '[.counts[]? | .step] | join(" ")')
  [ "$got" = 'research define plan breakdown start refresh build review pr' ] || fail "$what: the counts name the steps '$got'"
  printf '%s' "$out" | jq -e '[.counts[]? | .text == (if .step == "start" then "\(.count) held" else "\(.count)" end)] | all' >/dev/null ||
    fail "$what: a step's text is not its count: $(counts)"
}

# The list's JSON counts the cards at each step, for the Step counts section:
# counts names the nine steps in order, research first, in front of define,
# each with how many cards are on it, a mark for each card and its text.
# With no store, with only another space's cards and with only merged ones,
# every step has 0 and no marks. A card
# stands on the step that comes next after one that is done, or on the step
# of its question, its answer or its failure, and is counted once: it moves
# from define to pr as its hand-offs are recorded, and is on no step once its
# pull requests have merged. With no Herdr to ask, a step under way is marked
# working, a question needs-human and a failure stuck, and so are pull
# requests nothing can watch. Before this change the list had no counts.
case_log_counts_the_cards_at_each_step() {
  demo
  out=$("$E" task log demo --json) || fail "task log --json exited non-zero with no store"
  [ "$(counts)" = "$NO_COUNTS" ] || fail "with no store, the counts are: $(counts)"
  j_is '.counts | length' 9; j_is '.cards | length' 0
  space_made other
  printf '%s\n' "$DONE_BLOCK" | "$E" task handoff other ABC-1 >/dev/null
  out=$("$E" task log demo --json) || fail "task log --json exited non-zero"
  [ "$(counts)" = "$NO_COUNTS" ] || fail "with only another space's cards, the counts are: $(counts)"
  put_for ABC-7 2026-01-01T09:00:00Z pr done merged
  out=$("$E" task log demo --json) || fail "task log --json exited non-zero"
  [ "$(counts)" = "$NO_COUNTS" ] || fail "with only a merged card, the counts are: $(counts)"
  j_is '.cards | length' 1
  # One card, from its start to its merge.
  put 2026-01-01T10:00:00Z new done define;         counts_are 'started' 'define 1 [working]'
  put 2026-01-01T10:01:00Z define needs-human;      counts_are 'a question at define' 'define 1 [needs-human]'
  put 2026-01-01T10:02:00Z define answered '' yes;  counts_are 'an answer at define' 'define 1 [working]'
  put 2026-01-01T10:03:00Z define done plan;        counts_are 'define done' 'plan 1 [working]'
  put 2026-01-01T10:04:00Z plan failed;             counts_are 'plan failed' 'plan 1 [stuck]'
  put 2026-01-01T10:05:00Z plan done breakdown;     counts_are 'plan done' 'breakdown 1 [working]'
  put 2026-01-01T10:06:00Z breakdown needs-human;   counts_are 'a question at breakdown' 'breakdown 1 [needs-human]'
  put 2026-01-01T10:07:00Z breakdown answered '' approve
  put 2026-01-01T10:08:00Z breakdown done start;    counts_are 'approved' 'start 1 []'
  put 2026-01-01T10:08:30Z start done refresh;      counts_are 'the work started' 'refresh 1 [working]'
  put 2026-01-01T10:08:40Z refresh needs-human;     counts_are 'a question at refresh' 'refresh 1 [needs-human]'
  put 2026-01-01T10:08:50Z refresh answered '' yes
  put 2026-01-01T10:09:00Z refresh done build;      counts_are 'refresh done' 'build 1 [working]'
  put 2026-01-01T10:10:00Z build done review;       counts_are 'build done' 'review 1 [working]'
  put 2026-01-01T10:11:00Z review done build;       counts_are 'sent back to build' 'build 1 [working]'
  put 2026-01-01T10:12:00Z build needs-human;       counts_are 'a question at build' 'build 1 [needs-human]'
  put 2026-01-01T10:13:00Z build answered '' yes
  put 2026-01-01T10:14:00Z build done review
  put 2026-01-01T10:15:00Z review failed;           counts_are 'review failed' 'review 1 [stuck]'
  put 2026-01-01T10:16:00Z review done pr;          counts_are 'review done' 'pr 1 [working]'
  # With no hc, nothing can watch its pull requests.
  put 2026-01-01T10:17:00Z pr needs-human;          counts_are 'its pull requests open, no hc' 'pr 1 [stuck]'
  put 2026-01-01T10:18:00Z pr answered '' merged;   counts_are 'an answer at pr' 'pr 1 [working]'
  put 2026-01-01T10:19:00Z pr done merged;          counts_are 'merged' ''
  [ "$(counts)" = "$NO_COUNTS" ] || fail "once it has merged, the counts are: $(counts)"
  # The plain list is as it was: it has no counts.
  out=$("$E" task log demo) || fail "task log exited non-zero"
  [ "$(printf '%s\n' "$out" | grep -c '')" = 3 ] || fail "the plain list is not its heading and two cards: $out"
  # A space that does not exist is still refused, in words the section shows.
  out=$("$E" task log nosuch --json 2>&1) && fail "task log --json exited zero for a space that does not exist: $out"
  [ "$out" = "ocnus: there is no ocnus space called 'nosuch'. See: ocnus space ls" ] ||
    fail "did not say there is no such space: $out"
}

# Every card on a step is counted and marked, however many there are: twelve
# cards on the build step give a count of 12, the text 12 and twelve marks,
# so that the section can show the dots that fit and "+N" for the rest beside
# the whole count. A card on another step, a merged one and another space's
# are not among them.
case_log_counts_every_card_on_a_step() {
  demo; make_store
  q 'delete from handoffs'
  space_made other
  local i twelve=''
  for i in 1 2 3 4 5 6 7 8 9 10 11 12; do
    put_for "ABC-$i" 2026-01-01T10:00:00Z start done build
    twelve=$twelve${twelve:+,}working
  done
  put_for ABC-20 2026-01-01T10:00:00Z build done review
  put_for ABC-21 2026-01-01T10:00:00Z pr done merged
  q "insert into handoffs (at, space, card, step, status, next)
     values ('2026-01-01T10:00:00Z', 'other', 'ABC-30', 'start', 'done', 'build');"
  counts_are 'twelve cards on build' "build 12 [$twelve]; review 1 [working]"
  j_is '.counts[] | select(.step == "build") | .count' 12
  j_is '.counts[] | select(.step == "build") | .text' 12
  j_is '.counts[] | select(.step == "build") | .marks | length' 12
  j_is '.cards | length' 14
}

# A card's mark says how its agent is doing, as the section colours its dot:
# needs-human while its agent is blocked on a prompt in its tab, whatever
# kind; working while its step is under way; and stuck when the log says its
# agent hit an error, stopped without handing off, is not running, or can't
# be read, as for a program in its tab that reports no status. A card waiting on
# the human is needs-human whatever its tab is doing, unless its agent hit
# an error. A step that failed is stuck, unless its agent waits on a prompt.
# The marks of a step come most urgent first, whatever order its cards came
# in: stuck, then needs-human, then working.
case_log_counts_mark_each_card_by_its_agent() {
  planning
  stub_hc_status
  herdr_tabs ABC-122:t1
  local kind state
  for kind in permission question auth ''; do
    hc_term t1 blocked "$kind"
    counts_are "blocked on ${kind:-a prompt of no kind}" 'plan 1 [needs-human]'
    j_is "$CARD | .agent.state" blocked
  done
  hc_term t1 working; counts_are 'working' 'plan 1 [working]'
  hc_term t1 none;    counts_are 'a program that reports no status' 'plan 1 [stuck]'
  j_is "$CARD | .agent.state" unread
  j_is "$CARD | .agent.label" "agent can't be read: look in its tab, or end what runs there, then run: ocnus task resume demo ABC-122"
  j_is "$CARD | [.word, .mark] | join(\" \")" 'Stuck stuck'
  j_is "$CARD | .unread" "agent can't be read: look in its tab, or end what runs there, then run: ocnus task resume demo ABC-122"
  hc_term t1 working; counts_are 'working once more' 'plan 1 [working]'
  j_is "$CARD | .unread" null
  hc_term t1 error;   counts_are 'hit an error' 'plan 1 [stuck]'
  for state in done idle; do
    hc_term t1 "$state"; counts_are "its turn over, $state" 'plan 1 [stuck]'
  done
  herdr_tabs 1:t5;    counts_are 'its tab closed' 'plan 1 [stuck]'
  j_is "$CARD | .agent.state" 'not running'
  # Waiting on the human.
  put 2026-01-01T10:02:00Z plan needs-human
  counts_are 'a question, its tab closed' 'plan 1 [needs-human]'
  herdr_tabs ABC-122:t1
  hc_term t1 idle;             counts_are 'a question, its agent idle' 'plan 1 [needs-human]'
  hc_term t1 blocked question; counts_are 'a question, its agent blocked' 'plan 1 [needs-human]'
  hc_term t1 error;            counts_are 'a question, its agent hit an error' 'plan 1 [stuck]'
  # A step that failed.
  put 2026-01-01T10:03:00Z plan failed
  hc_term t1 idle;               counts_are 'failed, its agent idle' 'plan 1 [stuck]'
  hc_term t1 blocked permission; counts_are 'failed, its agent blocked' 'plan 1 [needs-human]'
  herdr_tabs 1:t5;               counts_are 'failed, its tab closed' 'plan 1 [stuck]'
  # Four cards on build, the working one first: the most urgent mark is first.
  q 'delete from handoffs'
  put_for ABC-1 2026-01-01T11:00:00Z start done build
  put_for ABC-2 2026-01-01T11:01:00Z build needs-human
  put_for ABC-3 2026-01-01T11:02:00Z start done build
  put_for ABC-4 2026-01-01T11:03:00Z build answered '' yes
  herdr_tabs abc-1-x:t1 abc-4-z:t4
  hc_term t1 working
  hc_term t4 blocked permission
  counts_are 'four cards on build' 'build 4 [stuck,needs-human,needs-human,working]'
  j_is '[.cards[] | .agent.state // "none"] | join(" ")' 'blocked not running none none'
}

# A card whose pull requests wait on the human is marked by what can see
# them, as the log says it: stuck when one is closed without merging or in
# conflict with no agent running to wake, and when nothing is watching them;
# needs-human while ocnus's watch watches them and they are open.
case_log_counts_mark_a_card_by_its_pull_requests() {
  pr_waits
  q "delete from handoffs where card = 'ABC-1'"
  merges_alive 10
  pr_tab closed
  merges_file demo ABC-122 10 open;                     counts_are 'open' 'pr 1 [needs-human]'
  merges_file demo ABC-122 10 "conflict $API7";         counts_are 'in conflict' 'pr 1 [stuck]'
  j_is "$CARD | .agent.state" conflict
  merges_file demo ABC-122 10 "closed $API7 $WEB8";     counts_are 'closed' 'pr 1 [stuck]'
  merges_file demo ABC-122 10 'failed api: HTTP 401: Bad credentials (https://api.github.com/graphql)'
  counts_are 'GitHub could not be asked' 'pr 1 [stuck]'
  merges_file demo ABC-122 10 open
  merges_alive 600;                                     counts_are 'no watch running' 'pr 1 [stuck]'
  j_is "$CARD | .agent.state" unwatched
  merges_alive 10
  : > "$TMP/core-stopped";                              counts_are 'herdr-core stopped' 'pr 1 [stuck]'
  rm "$TMP/core-stopped"
  # An agent idle in the tab is the watch's to wake for a conflict.
  pr_tab idle
  merges_file demo ABC-122 10 "conflict $API7";         counts_are 'in conflict, its agent idle' 'pr 1 [needs-human]'
}

# A card at the pr step is marked ready, which the section shows green, once
# ocnus's watch says its pull requests are ready to merge: its file says
# ready, from a pass in the last three minutes. It is needs-human while the
# file says open, or is older than that, and stuck once the watch itself has
# stopped. An agent blocked or with an error counts first, and an agent idle
# in the tab changes nothing. A ready card has no agent state: the list, the
# card's own log and their JSON show it as waiting on the human, as before.
# Of several cards at pr, ready comes after needs-human and before working.
case_log_counts_mark_a_card_ready_to_merge() {
  pr_waits
  q "delete from handoffs where card = 'ABC-1'"
  merges_alive 10
  local tab
  for tab in closed idle shell; do
    pr_tab "$tab"
    merges_file demo ABC-122 10 ready; counts_are "ready, tab $tab" 'pr 1 [ready]'
    j_is "$CARD | .agent" null; j_is "$CARD | has(\"agent\")" true
    j_is "$CARD | .state" 'waiting on the human'
    pr_as_today "ready, tab $tab"
    merges_file demo ABC-122 10 open;  counts_are "open, tab $tab" 'pr 1 [needs-human]'
  done
  pr_tab closed
  merges_file demo ABC-122 600 ready;  counts_are 'ready long ago' 'pr 1 [needs-human]'
  merges_alive 600
  merges_file demo ABC-122 10 ready;   counts_are 'ready, the watch stopped' 'pr 1 [stuck]'
  merges_alive 10
  pr_tab blocked permission;           counts_are 'ready, its agent blocked' 'pr 1 [needs-human]'
  pr_tab error;                        counts_are 'ready, its agent hit an error' 'pr 1 [stuck]'
  # Only a card whose pull requests wait on the human is ready.
  pr_tab closed
  put 2026-01-01T11:40:00Z pr answered '' 'a change'
  put 2026-01-01T11:45:00Z build needs-human
  counts_are 'a question at build, its file ready' 'build 1 [needs-human]'
  put 2026-01-01T11:50:00Z build answered '' yes
  put 2026-01-01T11:55:00Z pr needs-human
  counts_are 'at pr again' 'pr 1 [ready]'
  # Four cards at pr: one in conflict, one open, one ready and one whose
  # agent is still opening its pull requests.
  put_for ABC-2 2026-01-01T12:00:00Z review done pr
  put_for ABC-3 2026-01-01T12:01:00Z pr needs-human
  put_for ABC-4 2026-01-01T12:02:00Z pr needs-human
  core_terminals abc-2-y:t2
  hc_term t2 working
  merges_file demo ABC-3 10 open
  merges_file demo ABC-4 10 "conflict $API7"
  counts_are 'four cards at pr' 'pr 4 [stuck,needs-human,ready,working]'
  # With no jq, no agent is read and no card is ready.
  local json
  hide_cmd jq
  json=$("$E" task log demo --json)
  export PATH=$TMP/bin:/usr/bin:/bin
  out=$json
  [ "$(printf '%s' "$out" | jq -r '.counts[] | select(.step == "pr") | "\(.count) [\(.marks | join(","))]"')" = \
    '4 [needs-human,needs-human,needs-human,working]' ] || fail "with no jq, pr's counts are: $(counts)"
}

# The start row has no marks: it counts the cards that are approved and
# held, their work not yet started. A card whose latest hand-off is
# breakdown done with start next, or setup, its old name, is counted there,
# with the text "1 held", whatever its write-up tab is doing: closed, open
# with its agent's turn over, or blocked on a prompt. Once `task start`
# records its start, the card is on refresh, the first step of the build
# phase.
case_log_counts_the_cards_held_at_start() {
  demo; make_store
  q 'delete from handoffs'
  put 2026-01-01T10:02:34Z plan done breakdown
  put 2026-01-01T10:05:00Z breakdown done start
  counts_are 'approved, with no Herdr' 'start 1 []'
  j_is '.counts[] | select(.step == "start") | .text' '1 held'
  stub_hc_status
  herdr_tabs 1:t5;              counts_are 'its write-up tab closed' 'start 1 []'
  herdr_tabs ABC-122:t1
  hc_term t1 done;              counts_are 'its write-up tab open' 'start 1 []'
  hc_term t1 blocked question;  counts_are 'its write-up agent blocked' 'start 1 []'
  j_is "$CARD | .agent.state" blocked
  j_is '.counts[] | select(.step == "start") | .text' '1 held'
  put_for ABC-5 2026-01-01T10:06:00Z breakdown done setup
  counts_are 'a second card, held under its old name' 'start 2 []'
  j_is '.counts[] | select(.step == "start") | .text' '2 held'
  herdr_tabs abc-122-fix-it:t2
  hc_term t2 working
  put 2026-01-01T11:00:00Z start done refresh
  counts_are 'once task start has recorded its start' 'start 1 []; refresh 1 [working]'
  j_is '.counts[] | select(.step == "start") | .text' '1 held'
}

# The question ocnus's watch asks about a card it could not start, as a
# canceled card holds it (chain.sh), put in as the watch records it: start
# needs-human at $1, with the question $2 and its options.
#   watch_question <time> <question>
watch_question() {
  q "insert into handoffs (at, space, card, step, status, summary, question, options)
    values ('$1', 'demo', 'ABC-122', 'start', 'needs-human', 'Recorded by ocnus''s watch.', '$2',
      'remove the relation in Linear, then start ABC-122 with: ocnus task start demo ABC-122 | cancel ABC-122 in Linear');"
}

# The watch's question is no step's work, so its row has no time, and reads
# as a question. The card waits on the human: the list shows the question in
# place of where it stands, as an agent state of its own, asked, which the
# Cards panel marks with the question in its tooltip, whether Herdr's tabs
# are read or not, and the card's own log ends with it. The card list words
# it Asking, as any other question, not Stuck, as it would an agent state. The card is still
# held at start, with no mark. The human's answer, start answered, is timed
# as the wait it ends, and no agent is looked for to take it, though the
# write-up tab is open, its agent's turn over: no step is under way. Once
# the card starts, it shows as started, its start timing nothing.
case_log_shows_the_watchs_question_about_a_held_card() {
  demo; make_store
  q 'delete from handoffs'
  local question='ABC-4, which blocks ABC-122, was canceled, so ABC-122 cannot start while that relation stays. What should happen to ABC-122?'
  local label tabs
  label="waiting on the human: $question"
  put 2026-01-01T10:05:00Z breakdown done start
  watch_question 2026-01-01T11:00:00Z "$question"
  for tabs in none read; do
    if [ "$tabs" = read ]; then
      stub_hc_status
      herdr_tabs ABC-122:t1
      hc_term t1 done
    fi
    out=$("$E" task log demo) || fail "task log exited non-zero, with Herdr's tabs $tabs"
    grep -Eq '^ABC-122 .* for [0-9]+d [0-9]{2}h, tokens not recorded$' <<<"$(grep -F "$label for " <<<"$out")" ||
      fail "with Herdr's tabs $tabs, the list does not show the question in place of where the card stands: $out"
    out=$("$E" task log demo --json) || fail "task log --json exited non-zero, with Herdr's tabs $tabs"
    j_is "$CARD | .state" 'waiting on the human'
    j_is "$CARD | [.step, .status] | join(\" \")" 'start needs-human'
    j_is "$CARD | .agent.state" asked
    j_is "$CARD | .agent.label" "$label"
    j_is "$CARD | [.agent.kind, .agent.tab] | map(tostring) | join(\" \")" 'null null'
    j_is "$CARD | .agent.pulls | length" 0
    j_is "$CARD | .waiting | startswith(\"waiting on the human for \")" true
    # The card list words it as any other question, with no agent running.
    shows_are "the watch's question, with Herdr's tabs $tabs" ABC-122 'start false Asking needs-human 1'
  done
  counts_are "the watch's question" 'start 1 []'
  out=$("$E" task log demo ABC-122) || fail "task log for the card exited non-zero"
  log_has '^2026-01-01T11:00:00Z  start +needs-human$'
  log_has "^    question: ABC-4, which blocks ABC-122, was canceled"
  log_has '^    waiting on the human for '
  grep -qF "    now: $label, for " <<<"$(tail -n 1 <<<"$out")" || fail "the card's log does not end with the question: $out"
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json for the card exited non-zero"
  j_is '.steps[1].kind' step; j_is '.steps[1].label' 'start asked a question'
  j_is '.steps[1].seconds' null; j_is '.steps[1].took' ''; j_is '.steps[1].question' "$question"
  j_is .state 'waiting on the human'; j_is .agent.state asked; j_is .agent.label "$label"

  # The human answers it, half an hour later.
  put 2026-01-01T11:30:00Z start answered '' 'cancel ABC-122 in Linear'
  out=$("$E" task log demo --json) || fail "task log --json exited non-zero once answered"
  j_is "$CARD | .agent" null; j_is "$CARD | .state" answered
  counts_are "the watch's question answered" 'start 1 []'
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json for the card exited non-zero once answered"
  j_is '.steps[2].kind' wait; j_is '.steps[2].label' answered
  j_is '.steps[2].seconds' 1800; j_is '.steps[2].took' 'waited 30m 00s'
  j_is .agent null; j_is .waiting null
  shows_are "the watch's question answered" ABC-122 'start false null null null'
  out=$("$E" task log demo ABC-122) || fail "task log for the card exited non-zero once answered"
  log_has '^2026-01-01T11:30:00Z  start +answered +waited 30m 00s$'
  case $out in *'now:'*) fail "the card's log says what an agent is doing, though none runs: $out" ;; esac

  # The card starts.
  herdr_tabs abc-122-fix-it:t2
  hc_term t2 working
  put 2026-01-01T12:00:00Z start done refresh
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json for the card exited non-zero once started"
  j_is '.steps[3].kind' start; j_is '.steps[3].label' started; j_is '.steps[3].seconds' null
  j_is .state started
  counts_are 'the card started' 'refresh 1 [working]'
  shows_are 'the card started' ABC-122 'refresh true Working working 3'
}

# --- what the card list shows of each card ----------------------------------

# The card list in Herdr draws, for each card, what the list's JSON gives it
# beside where it stands and its agent: stand, the step it stands on;
# running, whether a tab ocnus opened for it is open for the phase still
# going on; word, its status in the list; mark, the word's colour, as the
# counts name their marks; and need, the word's place in the order of need.

# Read demo's list again, into $out, and fail unless ABC-122 stands on $2,
# null for none, and the counts have a card on that step alone: it is the
# only card on a step. $1 says what the case is.
stands_on() {
  out=$("$E" task log demo --json) || { fail "$1: task log --json exited non-zero: $out"; return; }
  [ "$(j "$CARD | .stand")" = "$2" ] || fail "$1: ABC-122 stands on '$(j "$CARD | .stand")', not '$2'"
  local counted
  counted=$(j '[.counts[] | select(.count > 0) | .step] | join(" ")')
  [ "$counted" = "${2#null}" ] || fail "$1: the counts have a card on '$counted', and ABC-122 stands on '$2'"
}
# Read demo's list again, into $out, and fail unless ABC-122's running is $2.
# $1 says what the case is.
is_running() {
  out=$("$E" task log demo --json) || { fail "$1: task log --json exited non-zero: $out"; return; }
  [ "$(j "$CARD | .running")" = "$2" ] || fail "$1: ABC-122's running is '$(j "$CARD | .running")', not $2"
}
# Read demo's list again, into $out, and fail unless ABC-122's word, mark and
# need are $2, a space between. $1 says what the case is.
word_is() {
  out=$("$E" task log demo --json) || { fail "$1: task log --json exited non-zero: $out"; return; }
  local got
  got=$(j "$CARD | \"\(.word) \(.mark) \(.need)\"")
  [ "$got" = "$2" ] || fail "$1: ABC-122's word, mark and need are '$got', not '$2'"
}

# Each card of the list's JSON stands on a step, by the rule the counts
# place it by: the step that comes next after one that is done, with setup,
# start's old name, as start, and otherwise the step that asked, was answered
# or failed. Once its pull requests have merged it stands on none, and its
# stand is null. It is counted on that step, its for is as it was, and the
# plain list says nothing of it. Before this change the list had no stand.
case_log_gives_the_step_each_card_stands_on() {
  demo; make_store
  q 'delete from handoffs'
  put 2026-01-01T10:00:00Z new done define;        stands_on 'started' define
  put 2026-01-01T10:01:00Z define needs-human;     stands_on 'a question at define' define
  put 2026-01-01T10:02:00Z define answered '' yes; stands_on 'an answer at define' define
  put 2026-01-01T10:03:00Z define done plan;       stands_on 'define done' plan
  put 2026-01-01T10:04:00Z plan failed;            stands_on 'plan failed' plan
  put 2026-01-01T10:05:00Z plan done breakdown;    stands_on 'plan done' breakdown
  put 2026-01-01T10:06:00Z breakdown needs-human;  stands_on 'a question at breakdown' breakdown
  put 2026-01-01T10:07:00Z breakdown answered '' approve
  put 2026-01-01T10:08:00Z breakdown done start;   stands_on 'approved' start
  put 2026-01-01T10:08:30Z start done refresh;     stands_on 'the work started' refresh
  put 2026-01-01T10:08:40Z refresh needs-human;    stands_on 'a question at refresh' refresh
  put 2026-01-01T10:08:50Z refresh answered '' yes
  put 2026-01-01T10:09:00Z refresh done build;     stands_on 'refresh done' build
  put 2026-01-01T10:10:00Z build done review;      stands_on 'build done' review
  put 2026-01-01T10:11:00Z review done build;      stands_on 'sent back to build' build
  put 2026-01-01T10:12:00Z build done review
  put 2026-01-01T10:16:00Z review done pr;         stands_on 'review done' pr
  put 2026-01-01T10:17:00Z pr needs-human;         stands_on 'its pull requests open' pr
  grep -Eq '^[0-9]+d [0-9]{2}h$' <<<"$(j "$CARD | .for")" || fail "ABC-122 has stood there for '$(j "$CARD | .for")'"
  put 2026-01-01T10:19:00Z pr done merged;         stands_on 'merged' null
  j_is "$CARD | .state" merged; j_is "$CARD | has(\"stand\")" true
  q 'delete from handoffs'
  put 2026-01-01T10:08:00Z breakdown done setup;   stands_on 'approved, under the old name' start
  out=$("$E" task log demo) || fail "task log exited non-zero"
  [ "$(printf '%s\n' "$out" | grep -c '')" = 2 ] || fail "the plain list is not its heading and one card: $out"
  log_has '^ABC-122 +breakdown done, then setup +for [0-9]+d [0-9]{2}h, tokens not recorded$'
}

# A card at its research step stands on research, the first of the nine
# steps, in front of define, and is counted there with its mark, as a card at
# define is: once task new has recorded research as the step that comes
# next, while research asks, once it is answered, and when it fails. Its own
# JSON's Trace has research now and the eight steps after it not reached.
# Once research hands on to define, the card stands on define, and research
# is done in its Trace. A research card's end, research done with merged
# next, stands it on no step. Before this change a card at research stood on
# a step that the counts, the card list and the Trace did not have.
case_log_counts_a_card_at_its_research_step() {
  demo; make_store
  q 'delete from handoffs'
  put 2026-01-01T10:00:00Z new done research;            stands_on 'started at research' research
  counts_are 'started at research' 'research 1 [working]'
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json for the card exited non-zero: $out"
  j_is .stand research
  j_is '[.trace.steps[] | "\(.step) \(.state)"] | join(", ")' \
    'research now, define not reached, plan not reached, breakdown not reached, start not reached, refresh not reached, build not reached, review not reached, pr not reached'
  put 2026-01-01T10:01:00Z research needs-human;         stands_on 'a question at research' research
  counts_are 'a question at research' 'research 1 [needs-human]'
  put 2026-01-01T10:02:00Z research answered '' 'make all of them'
  counts_are 'an answer at research' 'research 1 [working]'
  put 2026-01-01T10:03:00Z research failed;              stands_on 'research failed' research
  counts_are 'research failed' 'research 1 [stuck]'
  put 2026-01-01T10:04:00Z research done define;         stands_on 'research done' define
  counts_are 'research done' 'define 1 [working]'
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json for the card exited non-zero: $out"
  j_is '[.trace.steps[0:3][] | "\(.step) \(.state)"] | join(", ")' 'research done, define now, plan not reached'
  q 'delete from handoffs'
  put 2026-01-01T10:00:00Z new done research
  put 2026-01-01T10:05:00Z research done merged;         stands_on 'a research card that has ended' null
  counts_are 'a research card that has ended' ''
}

# A card is running while a tab ocnus opened for it is open for the phase
# that is going on, whatever its agent is doing there: its write-up tab until
# the card is approved, and at start while its write-up agent still works, is
# blocked or hit an error; then its task's tab, from the start until its pull
# requests have merged. It is not running with that tab closed, at start once
# its write-up agent's turn is over, once it has merged, and when Herdr's
# tabs cannot be read. Before this change the list had no running.
#
# The list gives each card its below too, the slice below a stacked slice
# (test/stack.sh). This store has no stacks table, which only a stacked start
# makes: the card is built on no other, so its below is null, and reading the
# log makes no table.
case_log_says_which_cards_are_running() {
  planning
  herdr_tabs ABC-122:t1
  hc_term t1 working
  is_running 'no hc' false
  stub_hc_status
  is_running 'its write-up tab open, its agent working' true
  j_is "$CARD | [has(\"below\"), .below] | tojson" '[true,null]'
  [ "$(q "select count(*) from sqlite_master where name = 'stacks'")" = 0 ] || fail "reading the log made a stacks table"
  herdr_as stopped;   is_running 'Herdr not running, and herdr-core unable to list its terminals' false
  herdr_as running 1; is_running 'herdr-app ls failing' false
  herdr_as running
  hide_cmd jq
  out=$("$E" task log demo --json)
  export PATH=$TMP/bin:/usr/bin:/bin
  [ "$(j "$CARD | .running")" = false ] || fail "with no jq, ABC-122's running is '$(j "$CARD | .running")'"
  local state
  for state in working idle done error; do
    hc_term t1 "$state"; is_running "its write-up tab open, its agent $state" true
  done
  hc_term t1 blocked question; is_running 'its write-up tab open, its agent blocked' true
  hc_term t1 none '' shell;    is_running 'its write-up tab open, its own shell in front' true
  herdr_tabs 1:t5;             is_running 'its write-up tab closed' false
  put 2026-01-01T10:02:00Z plan needs-human
  herdr_tabs ABC-122:t1
  hc_term t1 idle;             is_running 'a question, its tab open' true
  herdr_tabs 1:t5;             is_running 'a question, its tab closed' false
  put 2026-01-01T10:03:00Z plan answered '' yes
  put 2026-01-01T10:04:00Z plan done breakdown
  put 2026-01-01T10:05:00Z breakdown done start
  herdr_tabs ABC-122:t1
  for state in working blocked error; do
    hc_term t1 "$state"; is_running "at start, its write-up agent $state" true
  done
  for state in done idle; do
    hc_term t1 "$state"; is_running "at start, its write-up agent's turn over, $state" false
  done
  hc_term t1 none '' shell;    is_running 'at start, its write-up agent gone' false
  hc_term t1 none;             is_running 'at start, a program that reports nothing' false
  herdr_tabs 1:t5;             is_running 'at start, its write-up tab closed' false
  put 2026-01-01T11:00:00Z start done build
  herdr_tabs ABC-122:t1 abc-122-fix-it:t2
  hc_term t1 working
  hc_term t2 working;          is_running "the task's tab open, the write-up tab beside it" true
  herdr_tabs abc-122-fix-it:t2; is_running "the task's tab open alone" true
  herdr_tabs ABC-122:t1;       is_running 'the write-up tab open alone, once the work has started' false
  put 2026-01-01T11:20:00Z build done review
  put 2026-01-01T11:25:00Z review done pr
  put 2026-01-01T11:26:30Z pr needs-human
  herdr_tabs abc-122-fix-it:t2
  hc_term t2 idle;             is_running 'its pull requests waiting on the human, its tab open' true
  put 2026-01-01T12:00:00Z pr done merged
  is_running 'merged, its tab still open' false
}

# Each card of the list's JSON has a word, the first of these that holds,
# with its mark and its need:
#   Stuck       stuck        0  the log gives its agent a state other than
#                               blocked, as unread for a program in its tab
#                               that reports nothing, or its step failed
#   Permission  needs-human  1  its agent is blocked on a permission prompt
#   Approve?    needs-human  1  breakdown asks the human to approve the card
#   Asking      needs-human  1  its agent is blocked otherwise, or it asks
#                               another question
#   Working     working      3  it is running
# Before this change the list had none of them.
case_log_gives_each_card_its_word() {
  planning
  stub_hc_status
  herdr_tabs ABC-122:t1
  hc_term t1 working;            word_is 'its step under way' 'Working working 3'
  hc_term t1 error;              word_is 'its agent hit an error' 'Stuck stuck 0'
  hc_term t1 idle;               word_is 'its agent stopped' 'Stuck stuck 0'
  hc_term t1 none '' shell;      word_is 'its agent gone, its tab open' 'Stuck stuck 0'
  herdr_tabs 1:t5;               word_is 'its tab closed' 'Stuck stuck 0'
  herdr_tabs ABC-122:t1
  hc_term t1 blocked permission; word_is 'a permission prompt' 'Permission needs-human 1'
  local kind
  for kind in question auth ''; do
    hc_term t1 blocked "$kind";  word_is "its agent blocked on ${kind:-a prompt of no kind}" 'Asking needs-human 1'
  done
  hc_term t1 none;               word_is 'a program that reports nothing, its agent unread' 'Stuck stuck 0'
  asks_at 2026-01-01T10:02:00Z plan 'show them | hide them'
  hc_term t1 idle;               word_is 'a question' 'Asking needs-human 1'
  herdr_tabs 1:t5;               word_is 'a question, its tab closed' 'Asking needs-human 1'
  asks_at 2026-01-01T10:03:00Z breakdown "$APPROVE"
  word_is 'the approval, its tab closed' 'Approve? needs-human 1'
  herdr_tabs ABC-122:t1
  hc_term t1 idle;               word_is 'the approval' 'Approve? needs-human 1'
  hc_term t1 blocked question;   word_is 'the approval, its agent blocked on a question' 'Approve? needs-human 1'
  hc_term t1 blocked permission; word_is 'the approval, its agent on a permission prompt' 'Permission needs-human 1'
  hc_term t1 error;              word_is 'the approval, its agent hit an error' 'Stuck stuck 0'
  hc_term t1 idle
  asks_at 2026-01-01T10:04:00Z breakdown '  approve it | change plan'
  word_is 'the approval, its first option padded' 'Approve? needs-human 1'
  for kind in 'change plan | approve' 'Approve | change plan' 'approve'; do
    asks_at 2026-01-01T10:05:00Z breakdown "$kind"
    case $kind in approve) word_is 'the approval, its one option' 'Approve? needs-human 1' ;;
      *) word_is "another question at breakdown: $kind" 'Asking needs-human 1' ;; esac
  done
  asks_at 2026-01-01T10:06:00Z plan "$MERGE"
  word_is "a question at plan whose first option is merged" 'Asking needs-human 1'
  put 2026-01-01T10:07:00Z plan failed
  word_is 'failed, its agent idle' 'Stuck stuck 0'
  hc_term t1 blocked permission; word_is 'failed, its agent on a permission prompt' 'Stuck stuck 0'
  herdr_tabs 1:t5;               word_is 'failed, its tab closed' 'Stuck stuck 0'
}

# A running card whose agent has ended its turn to wait on a subagent it
# runs in the background is Delegating: in Working's colour, its mark, and at
# Working's place in the order of need, 3, with its agent's label as the
# label its row shows under its title. The counts mark it working, and its
# row has no Close, as a Working card's has none. Before this change it was
# Working, with no label.
case_log_words_an_agent_that_waits_on_its_subagent() {
  reviewing
  sub_turn build stop t1 30
  sub_runs build a1 ocnus-defects t1 180
  word_is 'a subagent runs, its turn ended' 'Delegating working 3'
  j_is "$CARD | .agent.state" delegating
  j_is "$CARD | .label" 'running ocnus-defects'
  counts_are 'a subagent runs, its turn ended' 'review 1 [working]'
  can_close 'a subagent runs, its turn ended' false
  # In the write-up phase, from the write-up phase's folder.
  q 'delete from handoffs'
  put 2026-01-01T10:00:00Z define done plan
  latest_ago 60
  herdr_tabs ABC-122:t1
  hc_term t1 working
  word_is "a subagent runs in the build phase's folder alone" 'Working working 3'
  sub_turn write-up stop t1 30
  sub_runs write-up a2 Explore t1 40
  word_is 'a subagent runs at plan, its turn ended' 'Delegating working 3'
  j_is "$CARD | .agent.label" 'running Explore'
}

# A running card whose agent hit an error that ocnus's watch has a retry of
# to come is Retrying: in Working's colour, its mark, and at Working's place
# in the order of need, 3, with its agent's label, which names the error and
# the retry to come, as the label its row shows under its title. The counts
# mark it working, and its row has Close, as a Stuck card's has, since its
# agent's turn has ended. A question or a failed step comes first, as for
# any agent state: Asking, marked needs-human, or Stuck, marked stuck, in the
# counts as in its word. It holds in the build phase too, from that phase's
# turn file. Once the 3 retries are made, or for an error that is never
# retried, it is Stuck, marked stuck, with no label, and with Close, and so
# is one with an error waiting can fix in a space whose retries are off,
# with the plain label. Before this change every such card was Stuck.
case_log_words_an_agent_whose_retry_is_to_come() {
  planning
  stub_hc_status
  herdr_tabs ABC-122:t1
  hc_term t1 error
  turn_error ABC-122 write-up server_error t1 10
  word_is 'a retry to come' 'Retrying working 3'
  j_is "$CARD | .agent.state" retrying
  grep -Eq '^agent hit an error: a server error, retry 1 of 3 in [0-5][0-9]s$' <<<"$(j "$CARD | .label")" ||
    fail "a retry to come: the label under its title is '$(j "$CARD | .label")'"
  counts_are 'a retry to come' 'plan 1 [working]'
  can_close 'a retry to come' true
  # A question or a failed step comes first, in the counts as in the word.
  asks_at 2026-01-01T10:02:00Z plan 'show them | hide them'
  word_is 'a question, a retry to come' 'Asking needs-human 1'
  j_is "$CARD | .agent.state" retrying
  counts_are 'a question, a retry to come' 'plan 1 [needs-human]'
  put 2026-01-01T10:03:00Z plan failed
  word_is 'failed, a retry to come' 'Stuck stuck 0'
  counts_are 'failed, a retry to come' 'plan 1 [stuck]'
  put 2026-01-01T10:04:00Z plan answered '' 'carry on'
  word_is 'answered, a retry to come' 'Retrying working 3'
  counts_are 'answered, a retry to come' 'plan 1 [working]'
  turn_retries ABC-122 write-up 3 5
  word_is 'its 3 retries made' 'Stuck stuck 0'
  j_is "$CARD | .agent.label" 'agent hit an error: a server error, retried 3 times'
  j_is "$CARD | .label" null
  counts_are 'its 3 retries made' 'plan 1 [stuck]'
  can_close 'its 3 retries made' true
  rm -f "$(turn_file demo ABC-122 write-up).retries"
  turn_error ABC-122 write-up billing_error t1 10
  word_is 'an error never retried' 'Stuck stuck 0'
  j_is "$CARD | .agent.label" 'agent hit an error: billing'
  counts_are 'an error never retried' 'plan 1 [stuck]'
  printf 'off\n' > "$P/demo/retry"
  turn_error ABC-122 write-up server_error t1 10
  word_is 'retries off in the space' 'Stuck stuck 0'
  j_is "$CARD | .agent.state" error
  j_is "$CARD | .agent.label" 'agent hit an error'
  counts_are 'retries off in the space' 'plan 1 [stuck]'
  rm -f "$P/demo/retry"
  # In the build phase, from the build phase's turn file alone.
  q 'delete from handoffs'
  put 2026-01-01T10:00:00Z start done refresh
  put 2026-01-01T10:20:00Z build done review
  latest_ago 60
  herdr_tabs abc-122-fix-it:t1
  turn_error ABC-122 write-up rate_limit t1 10
  word_is "a retry to come in the write-up phase's file alone" 'Stuck stuck 0'
  turn_error ABC-122 build rate_limit t1 10
  word_is 'a retry to come in the build phase' 'Retrying working 3'
  counts_are 'a retry to come in the build phase' 'review 1 [working]'
}

# The Cards and Steps panels mark a card's agent as stuck by its state, in
# their own stuck(), which leaves out retrying, an agent that hit an error
# that ocnus's watch has a retry of to come, as it leaves out delegating and
# checking, so that no panel marks a Retrying card as stuck. Before this
# change they marked it.
case_mods_leave_a_retrying_agent_unmarked() {
  local mod line state
  for mod in cards steps; do
    line=$(grep -E '^const stuck = ' "$ROOT/herdr/mods/$mod/main.js") || { fail "the $mod mod has no stuck()"; continue; }
    for state in delegating retrying checking; do
      grep -qF "agent.state !== \"$state\"" <<<"$line" || fail "the $mod mod's stuck() does not leave out $state: $line"
    done
  done
}

# Once no subagent runs, or those recorded were started by a session that
# no longer runs, the card shows as it did before this change: Working while
# its agent carries on, and Stuck once its turn has ended without a
# hand-off. So does one whose records are another terminal's, or whose stop
# is older than the card's latest hand-off or than when hc says the
# terminal's status last changed.
case_log_shows_a_card_whose_subagents_have_ended_as_today() {
  reviewing
  sub_turn build stop t1 30
  word_is 'no subagent recorded, its agent working' 'Working working 3'
  j_is "$CARD | .agent" null
  j_is "$CARD | .label" null
  hc_term t1 idle
  word_is 'no subagent recorded, its turn ended' 'Stuck stuck 0'
  j_is "$CARD | .agent.state" stopped
  hc_term t1 working
  sub_runs build a1 ocnus-defects t2 180
  word_is "another terminal's subagent" 'Working working 3'
  sub_runs build a2 ocnus-defects t1 180
  word_is 'a subagent runs, its turn ended' 'Delegating working 3'
  sub_turn build stop t1 120
  word_is 'a stop older than the hand-off' 'Working working 3'
  sub_turn build stop t1 30
  hc_term t1 working '' agent 10
  word_is "a stop older than t1's last change of status" 'Working working 3'
  hc_term t1 working
  sub_turn build stop t2 30
  word_is "another terminal's stop" 'Working working 3'
  sub_turn build stop t1 30
  word_is 'a subagent runs again, its turn ended' 'Delegating working 3'
  # The session has gone with its subagents' records left: its tab closed,
  # or its own shell in the foreground.
  herdr_tabs 1:t5
  word_is 'the tab closed, records left' 'Stuck stuck 0'
  j_is "$CARD | .agent.state" 'not running'
  herdr_tabs abc-122-fix-it:t1
  hc_term t1 none '' shell
  word_is 'its own shell in the foreground, records left' 'Stuck stuck 0'
  j_is "$CARD | .agent.state" 'not running'
}

# A card whose question the human dismissed, with Something else / dismiss
# in Needs you, waits on them in its agent's chat: its agent's state is
# dismissed, so it is Stuck, marked stuck, first in the order of need, and
# stuck on its step in the counts, with Close, as any Stuck card has. Once
# the human types there, it shows what its agent does: Working while it
# works, and Asking when it asks again. An agent that stops after recording
# the human's words as another answer has stopped without handing off.
# Before this change the card showed as one whose agent stopped.
case_log_shows_a_card_whose_question_was_dismissed_as_stuck() {
  planning
  stub_hc_status
  herdr_tabs ABC-122:t1
  asks_at 2026-01-01T10:02:00Z plan 'show them | hide them'
  put 2026-01-01T10:03:00Z plan answered '' 'Something else / dismiss'
  hc_term t1 idle
  word_is 'its question dismissed' 'Stuck stuck 0'
  j_is "$CARD | .agent.state" dismissed
  counts_are 'its question dismissed' 'plan 1 [stuck]'
  can_close 'its question dismissed' true
  hc_term t1 working
  word_is 'the human typed in its chat, its agent working' 'Working working 3'
  counts_are 'the human typed in its chat, its agent working' 'plan 1 [working]'
  put 2026-01-01T10:04:00Z plan answered '' 'show them to managers alone'
  hc_term t1 idle
  word_is "its agent stopped after the human's words" 'Stuck stuck 0'
  j_is "$CARD | .agent.state" stopped
  asks_at 2026-01-01T10:05:00Z plan 'managers | everyone'
  word_is 'its agent asks again' 'Asking needs-human 1'
  counts_are 'its agent asks again' 'plan 1 [needs-human]'
}

# Once the first of the subagents its agent waits on has run for 30 minutes,
# the card is Stuck, as its agent's state, overdue, is no longer delegating:
# marked stuck in the counts too, and its row has Close. Until then it is
# Delegating, and a subagent of another terminal's that has run longer
# counts for nothing. Before this change it was Delegating for as long as
# its subagents ran.
case_log_words_an_agent_whose_subagent_has_run_30_minutes() {
  reviewing
  sub_turn build stop t1 30
  sub_runs build a0 ocnus-defects t2 2400
  sub_runs build a1 ocnus-defects t1 1740
  sub_runs build a2 general-purpose t1 60
  word_is 'its first subagent at 29 minutes' 'Delegating working 3'
  j_is "$CARD | .agent.state" delegating
  counts_are 'its first subagent at 29 minutes' 'review 1 [working]'
  can_close 'its first subagent at 29 minutes' false
  sub_runs build a1 ocnus-defects t1 1860
  word_is 'its first subagent at 31 minutes' 'Stuck stuck 0'
  j_is "$CARD | .agent.state" overdue
  j_is "$CARD | .label" null
  counts_are 'its first subagent at 31 minutes' 'review 1 [stuck]'
  can_close 'its first subagent at 31 minutes' true
}

# A card whose agent looks hung, working on a step under way with no sign
# of work for 10 minutes and nothing of the card's to wait on, is Retrying
# while ocnus's watch has a try of it to come, as its agent's state,
# retrying, says: the working mark, need 3, in the counts too, with its
# agent's label under its title, naming the try to come, and Close on its
# row, which presses Esc to end the hung turn. Once the 3 tries are made it
# is Stuck, as its agent's state, hung, says, with the tries made in the
# agent's label and none under its title, marked stuck in the counts too,
# with Close, and so it is at once in a space whose retries are off. At 9
# minutes it is Working, as an agent hc says is working always was, and so
# is one waiting on a tool it called 30 minutes ago that has not ended.
# Before this change it was Stuck while a try of it was to come.
case_log_words_a_hung_agent() {
  reviewing
  hc_term t1 working '' claude:ABC-122:build 540
  turn_at ABC-122 build go t1 540
  turn_tools ABC-122 build pre 600 t1 post 540 t1
  word_is 'quiet for 9 minutes' 'Working working 3'
  counts_are 'quiet for 9 minutes' 'review 1 [working]'
  can_close 'quiet for 9 minutes' false
  hc_term t1 working '' claude:ABC-122:build 660
  turn_at ABC-122 build go t1 660
  turn_tools ABC-122 build pre 1800 t1
  word_is 'a tool called 30 minutes ago, not ended' 'Working working 3'
  turn_tools ABC-122 build pre 700 t1 post 660 t1
  word_is 'quiet for 11 minutes' 'Retrying working 3'
  j_is "$CARD | .agent.state" retrying
  j_is "$CARD | .label" 'agent looks hung, retry 1 of 3 due now'
  counts_are 'quiet for 11 minutes' 'review 1 [working]'
  can_close 'quiet for 11 minutes' true
  turn_retries ABC-122 build 3 5
  word_is 'its 3 tries made' 'Stuck stuck 0'
  j_is "$CARD | .agent.state" hung
  j_is "$CARD | .agent.label" 'agent looks hung, retried 3 times'
  j_is "$CARD | .label" null
  counts_are 'its 3 tries made' 'review 1 [stuck]'
  can_close 'its 3 tries made' true
  rm -f "$(turn_file demo ABC-122 build).retries"
  printf 'off\n' > "$P/demo/retry"
  word_is 'retries off in the space' 'Stuck stuck 0'
  j_is "$CARD | .agent.state" hung
  j_is "$CARD | .agent.label" 'agent looks hung'
  counts_are 'retries off in the space' 'review 1 [stuck]'
  can_close 'retries off in the space' true
}

# A card still waiting on its agent's question, whose tab has read as
# working for 10 minutes since the agent asked, is Stuck, marked stuck in the
# counts too, and its row has Close. Under 10 minutes it is Asking, as an
# agent working on after its question always was, and so is one whose tab
# has read as working for under 10 minutes, in a turn that started after the
# question. Once answered it is Working.
case_log_words_an_agent_still_working_since_it_asked() {
  planning
  stub_hc_status
  herdr_tabs ABC-122:t1
  hc_term t1 working '' agent 900
  asks_at 2026-01-01T10:02:00Z plan 'show them | hide them'
  latest_ago 540;                word_is 'asked 9 minutes ago, its agent working' 'Asking needs-human 1'
  counts_are 'asked 9 minutes ago, its agent working' 'plan 1 [needs-human]'
  can_close 'asked 9 minutes ago, its agent working' false
  latest_ago 660;                word_is 'asked 11 minutes ago, its agent working' 'Stuck stuck 0'
  j_is "$CARD | .agent.state" busy
  counts_are 'asked 11 minutes ago, its agent working' 'plan 1 [stuck]'
  can_close 'asked 11 minutes ago, its agent working' true
  hc_term t1 working;            word_is 'asked 11 minutes ago, a turn under way for 2 minutes' 'Asking needs-human 1'
  can_close 'asked 11 minutes ago, a turn under way for 2 minutes' false
  put 2026-01-01T10:03:00Z plan answered '' 'show them'
  latest_ago 60;                 word_is 'answered, its agent working' 'Working working 3'
}

# Pull requests that wait on the human have the word Merge?, and need 2:
# marked needs-human, and ready once ocnus's watch says they are ready to
# merge, as the counts mark it. That holds with the task's tab closed or its
# agent idle, while nothing in the log says otherwise: one closed without
# merging or in conflict with no agent running, or nothing watching them,
# is Stuck, an agent blocked is Permission or Asking, and one that hit an
# error is Stuck. Another question at pr is Asking.
case_log_words_pull_requests_that_wait_on_the_human() {
  pr_waits
  q "update handoffs set options = '$MERGE' where card = 'ABC-122' and step = 'pr' and status = 'needs-human';"
  merges_alive 10
  local tab
  for tab in closed idle; do
    pr_tab "$tab"
    merges_file demo ABC-122 10 open;  word_is "open, tab $tab" 'Merge? needs-human 2'
    merges_file demo ABC-122 10 ready; word_is "ready, tab $tab" 'Merge? ready 2'
  done
  is_running 'its agent idle in its tab' true
  merges_file demo ABC-122 10 "conflict $API7"; word_is 'in conflict, its agent idle' 'Merge? needs-human 2'
  pr_tab closed
  word_is 'in conflict, no agent running' 'Stuck stuck 0'
  is_running 'its tab closed' false
  merges_file demo ABC-122 10 "closed $API7";   word_is 'closed, no agent running' 'Stuck stuck 0'
  merges_file demo ABC-122 10 ready
  merges_alive 600;                             word_is 'ready, the watch stopped' 'Stuck stuck 0'
  merges_alive 10
  pr_tab blocked question;   word_is 'ready, its agent asking in its tab' 'Asking needs-human 1'
  pr_tab blocked permission; word_is 'ready, its agent on a permission prompt' 'Permission needs-human 1'
  pr_tab error;              word_is 'ready, its agent hit an error' 'Stuck stuck 0'
  pr_tab idle
  q "update handoffs set options = 'push again | stop here' where card = 'ABC-122' and step = 'pr' and status = 'needs-human';"
  word_is 'another question at pr' 'Asking needs-human 1'
}

# A card that is not running has no word, mark or need when nothing else
# holds, and is never Working: an approved card, its write-up tab closed or
# its agent's turn over there; a card just started, its tab not open yet; a
# merged card; and a step under way with no Herdr to ask. With its tab
# closed, a card whose agent is not running is still Stuck, and one whose
# pull requests wait on the human still Merge?. Every card has the five
# keys, with no Linear key saved, as none is in a case.
case_log_gives_no_word_to_a_card_that_is_not_running() {
  demo; make_store
  q 'delete from handoffs'
  put_for ABC-1 2026-01-01T10:05:00Z breakdown done start
  put_for ABC-2 2026-01-01T10:05:00Z breakdown done start
  q "insert into handoffs (at, space, card, step, status, next)
     values (strftime('%Y-%m-%dT%H:%M:%SZ', 'now', '-3 seconds'), 'demo', 'ABC-3', 'new', 'done', 'define');"
  put_for ABC-4 2026-01-01T11:00:00Z pr done merged
  put_for ABC-5 2026-01-01T11:00:00Z start done build
  put_for ABC-6 2026-01-01T11:00:00Z review done pr
  q "insert into handoffs (at, space, card, step, status, question, options)
     values ('2026-01-01T11:30:00Z', 'demo', 'ABC-6', 'pr', 'needs-human', 'Merge them?', '$MERGE');"
  stub_core
  core_terminals ABC-2:t2
  hc_term t2 idle
  merges_alive 10
  merges_file demo ABC-6 10 open
  shows_are 'approved, its tab closed' ABC-1 'start false null null null'
  shows_are "approved, its agent's turn over" ABC-2 'start false null null null'
  shows_are 'just started, no tab yet' ABC-3 'define false null null null'
  shows_are 'merged' ABC-4 'null false null null null'
  shows_are 'its step under way, its tab closed' ABC-5 'build false Stuck stuck 0'
  shows_are 'its pull requests waiting, its tab closed' ABC-6 'pr false Merge? needs-human 2'
  j_is '[.cards[] | has("stand") and has("running") and has("word") and has("mark") and has("need")] | all' true
  j_is '[.cards[] | .running | type] | unique | join(" ")' boolean
  rm -f "$TMP/bin/hc"
  shows_are 'its step under way, no hc' ABC-5 'build false null null null'
  shows_are 'its pull requests waiting, no hc' ABC-6 'pr false Stuck stuck 0'
}

# The session IDs of ABC-122's write-up agent and of its build agent, as
# `task new` and `task build` would have chosen them.
PARKED_WRITE=44444444-4444-4444-8444-444444444444
PARKED_BUILD=55555555-5555-4555-8555-555555555555

# Read demo's list again, into $out, and fail unless ABC-122's parked, the
# state of its agent, null with none, and its close are $2, a space between.
# $1 says what the case is.
parked_is() {
  out=$("$E" task log demo --json) || { fail "$1: task log --json exited non-zero: $out"; return; }
  local got
  got=$(j "$CARD | \"\(.parked) \(.agent.state // null) \(.close)\"")
  [ "$got" = "$2" ] || fail "$1: ABC-122's parked, agent state and close are '$got', not '$2'"
}

# A parked card, whose question waits with no agent running and whose
# session ocnus can continue (card_parked, in resume.sh), is parked in the
# list's JSON: not running, with no agent state and no Close, and with its
# question's word, Asking or Approve?, so that the card list keeps it in
# Agents and resumes it with a click. Its tab is closed, or holds only its
# own shell, which once made the card running with Close. The plain list
# says it waits on the human. A card whose agent is in its tab, whose
# session's transcript Claude Code no longer keeps, with no claude to
# continue it in, or with Herdr's tabs not read, is not parked, and shows as
# before. Before this change the list had no parked.
case_log_gives_a_parked_card_its_question_word() {
  planning
  stub claude
  stub_hc_status
  asks_at 2026-01-01T10:02:00Z plan 'show them | hide them'
  session_at ABC-122 write-up "$PARKED_WRITE" 10:00:00
  local kept
  kept=$(write_transcript "$PARKED_WRITE" "$P/demo")
  herdr_tabs 1:t5
  parked_is 'a question, its tab closed' 'true null false'
  shows_are 'a question, its tab closed' ABC-122 'plan false Asking needs-human 1'
  j_is '[.cards[] | .parked | type] | unique | join(" ")' boolean
  herdr_tabs ABC-122:t1
  hc_term t1 none '' shell
  parked_is 'a question, its own shell in its tab' 'true null false'
  shows_are 'a question, its own shell in its tab' ABC-122 'plan false Asking needs-human 1'
  hc_term t1 idle
  parked_is 'a question, its agent idle in its tab' 'false null true'
  shows_are 'a question, its agent idle in its tab' ABC-122 'plan true Asking needs-human 1'
  herdr_tabs 1:t5
  asks_at 2026-01-01T10:03:00Z breakdown "$APPROVE"
  parked_is 'the approval, its tab closed' 'true null false'
  shows_are 'the approval, its tab closed' ABC-122 'breakdown false Approve? needs-human 1'
  out=$("$E" task log demo) || fail "task log exited non-zero: $out"
  log_has '^ABC-122 +waiting on the human +for '
  rm -f "$TMP/bin/claude"
  parked_is 'no claude on the PATH' 'false null false'
  stub claude
  rm -f "$TMP/bin/hc"
  parked_is "Herdr's tabs not read" 'false null false'
  stub_hc_status
  parked_is 'its tabs read again' 'true null false'
  rm -f "$kept"
  parked_is 'its transcript gone' 'false null false'
  shows_are 'its transcript gone' ABC-122 'breakdown false Approve? needs-human 1'
}

# A parked card whose pull requests wait on the human is parked with Merge?,
# and no agent state, while they are open or ready to merge, as ocnus's
# watch says, with its tab closed or holding only its own shell: the plain
# list and its own log say it waits on the human. While the watch saw one
# closed without merging or in conflict, it is Stuck, closed or in conflict
# with no agent running, as any card with no agent running is, though still
# parked, until the watch has resumed it; so is it with nothing watching
# them. A card whose session cannot be continued is not parked: one closed
# is Stuck, as before. The profiles are linked, so that nothing stops the
# watch from resuming it.
case_log_words_a_parked_cards_pull_requests_that_wait_on_the_human() {
  pr_waits
  claude_links_made
  stub claude
  q "update handoffs set options = '$MERGE' where card = 'ABC-122' and step = 'pr' and status = 'needs-human';"
  mkdir -p "$P/demo/tasks/abc-122-fix-it"
  session_at ABC-122 build "$PARKED_BUILD" 11:00:00
  local kept
  kept=$(write_transcript "$PARKED_BUILD" "$P/demo/tasks/abc-122-fix-it")
  merges_alive 10
  local tab
  for tab in closed shell; do
    pr_tab "$tab"
    merges_file demo ABC-122 10 open
    parked_is "open, tab $tab" 'true null false'
    shows_are "open, tab $tab" ABC-122 'pr false Merge? needs-human 2'
    pr_as_today "open, tab $tab"
    merges_file demo ABC-122 10 ready
    parked_is "ready, tab $tab" 'true null false'
    shows_are "ready, tab $tab" ABC-122 'pr false Merge? ready 2'
    merges_file demo ABC-122 10 "closed $API7"
    parked_is "closed, tab $tab" 'true closed false'
    shows_are "closed, tab $tab" ABC-122 'pr false Stuck stuck 0'
    merges_file demo ABC-122 10 "conflict $API7"
    parked_is "in conflict, tab $tab" 'true conflict false'
    shows_are "in conflict, tab $tab" ABC-122 'pr false Stuck stuck 0'
  done
  pr_tab closed
  merges_alive 600
  parked_is 'ready, the watch stopped' 'true unwatched false'
  shows_are 'ready, the watch stopped' ABC-122 'pr false Stuck stuck 0'
  merges_alive 10
  merges_file demo ABC-122 10 "closed $API7"
  rm -f "$kept"
  parked_is 'closed, its transcript gone' 'false closed false'
  shows_are 'closed, its transcript gone' ABC-122 'pr false Stuck stuck 0'
}

# A stacked slice whose pr step waits for the pull request below to open, as
# pr waiting, asks the human nothing, so the card list never says Asking
# for it: its word is Waiting, marked working, at need 3, and its waits
# names the pull request of the slice below, ABC-101's pull request, as the
# stacks table does, so that its row says whose pull request it waits on. With its tab closed, or holding only
# its own shell, and a session ocnus can continue, it is parked, as a wait
# parks it, with no agent state, so it keeps its row in Agents and is never
# Stuck. With its agent idle in its tab, it is running, and Waiting still.
# The counts mark it working, and the plain list says what it waits on. With
# no slice below in the stacks table, it is Waiting with no waits. Every
# other card's waits is null. Before this change it had no word, mark or
# need, and its row in Agents said nothing.
case_log_gives_a_wait_for_the_pull_request_below_its_own_word() {
  pr_waits
  claude_links_made
  stub claude
  q "delete from handoffs where card = 'ABC-122' and step = 'pr';
    insert into handoffs (at, space, card, step, status, summary)
      values ('2026-01-01T11:26:30Z', 'demo', 'ABC-122', 'pr', 'waiting', 'The pull request below is not open yet.');"
  stack_recorded demo ABC-122 ABC-101 api feat/abc-101-export
  mkdir -p "$P/demo/tasks/abc-122-fix-it"
  session_at ABC-122 build "$PARKED_BUILD" 11:00:00
  write_transcript "$PARKED_BUILD" "$P/demo/tasks/abc-122-fix-it" >/dev/null
  local tab
  for tab in closed shell; do
    pr_tab "$tab"
    parked_is "waiting, tab $tab" 'true null false'
    shows_are "waiting, tab $tab" ABC-122 'pr false Waiting working 3'
    pr_is "waiting, tab $tab" "$CARD | .waits" "ABC-101's pull request"
    [ "$(counts | grep '^pr ')" = 'pr 1 [working] 1' ] || fail "waiting, tab $tab: the counts are: $(counts)"
  done
  j_is '[.cards[] | select(.card != "ABC-122") | .waits] | unique | tojson' '[null]'
  out=$("$E" task log demo) || fail "task log exited non-zero: $out"
  log_has "^ABC-122 +waiting on ABC-101's pull request +for "
  pr_tab idle
  parked_is 'waiting, its agent idle in its tab' 'false null true'
  shows_are 'waiting, its agent idle in its tab' ABC-122 'pr true Waiting working 3'
  pr_is 'waiting, its agent idle in its tab' "$CARD | .waits" "ABC-101's pull request"
  q "delete from stacks where card = 'ABC-122';"
  shows_are 'waiting, no slice below recorded' ABC-122 'pr true Waiting working 3'
  pr_is 'waiting, no slice below recorded' "$CARD | .waits" null
}

# A stacked slice's repos can sit on different slices below, a repo on the
# nearest slice down that changed it, so a Waiting card's waits names the
# slice each repo waits on, as ABC-122's api on ABC-102 and its web on
# ABC-101 do: ABC-102's pull request in api and ABC-101's in web, the text
# its row in the card list shows after waiting on. Repos on one slice name
# it once, with no repo, as before, and a repo on its default branch, or on
# a slice whose merge is recorded, is not named, but a card with no repo
# left, as once the slices below have merged, names the slice below. Before
# this change waits was ABC-102 alone.
case_log_gives_a_wait_the_slice_each_repo_waits_on() {
  pr_waits
  pr_tab closed
  q "delete from handoffs where card = 'ABC-122' and step = 'pr';
    insert into handoffs (at, space, card, step, status, summary)
      values ('2026-01-01T11:26:30Z', 'demo', 'ABC-122', 'pr', 'waiting', 'The pull requests below are not open yet.');"
  stack_recorded demo ABC-122 ABC-102 api feat/abc-102-export
  stack_recorded demo ABC-122 ABC-102 web feat/abc-101-export
  q "update stacks set base_slice = 'ABC-102' where card = 'ABC-122' and repo = 'api';
    update stacks set base_slice = 'ABC-101' where card = 'ABC-122' and repo = 'web';"
  out=$("$E" task log demo --json) || fail "task log --json exited non-zero: $out"
  pr_is 'two slices' "$CARD | .waits" "ABC-102's pull request in api and ABC-101's in web"
  q "update stacks set base_slice = 'ABC-102' where card = 'ABC-122' and repo = 'web';"
  out=$("$E" task log demo --json) || fail "task log --json exited non-zero: $out"
  pr_is 'both repos on ABC-102' "$CARD | .waits" "ABC-102's pull request"
  q "update stacks set base = 'main', base_slice = '' where card = 'ABC-122' and repo = 'web';"
  out=$("$E" task log demo --json) || fail "task log --json exited non-zero: $out"
  pr_is 'web on its default branch' "$CARD | .waits" "ABC-102's pull request"
  q "update stacks set base = 'feat/abc-101-export', base_slice = 'ABC-101' where card = 'ABC-122' and repo = 'web';
    insert into handoffs (at, space, card, step, status, next, summary)
      values ('2026-01-01T11:30:00Z', 'demo', 'ABC-101', 'pr', 'done', 'merged', 'Merged on GitHub.');"
  out=$("$E" task log demo --json) || fail "task log --json exited non-zero: $out"
  pr_is 'web on ABC-101, whose merge is recorded' "$CARD | .waits" "ABC-102's pull request"
  q "update stacks set base = 'main', base_slice = '' where card = 'ABC-122';
    insert into handoffs (at, space, card, step, status, next, summary)
      values ('2026-01-01T11:40:00Z', 'demo', 'ABC-102', 'pr', 'done', 'merged', 'Merged on GitHub.');"
  out=$("$E" task log demo --json) || fail "task log --json exited non-zero: $out"
  pr_is 'every repo on its default branch once the slices below merged' "$CARD | .waits" "ABC-102's pull request"
}

# Read demo's list again, into $out, and fail unless ABC-122's closing and
# close are $2, a space between. $1 says what the case is.
closes_are() {
  out=$("$E" task log demo --json) || { fail "$1: task log --json exited non-zero: $out"; return; }
  local got
  got=$(j "$CARD | \"\(.closing) \(.close)\"")
  [ "$got" = "$2" ] || fail "$1: ABC-122's closing and close are '$got', not '$2'"
}
# The same, for ABC-122's close alone, with no close waiting for it.
can_close() { closes_are "$1" "false $2"; }

# The card list offers Close on the row of a card while it is running, in its
# write-up phase, at research or in its build phase, when the card is Stuck,
# or its agent's turn has ended: its agent idle or done, or none running in
# its tab, as while its pull requests wait on the human to merge them. A row
# that is not Stuck has none while its agent works or is blocked on a prompt
# in its tab, and a Stuck one none while a program there reports nothing, as
# ocnus cannot tell that it is safe to end; nor has a card that
# is not running. A card at its quick step is in its write-up phase. Before
# this change a card in its build phase had no Close, Stuck or not, and nor
# had a card at its quick step.
case_log_says_which_cards_can_be_closed() {
  planning
  stub_hc_status
  herdr_tabs ABC-122:t1
  hc_term t1 working;            can_close 'Working' false
  hc_term t1 blocked permission; can_close 'Permission' false
  hc_term t1 blocked question;   can_close 'Asking in its tab' false
  hc_term t1 none;               can_close 'Stuck, a program that reports nothing' false
  hc_term t1 idle;               can_close 'Stuck, its agent stopped without handing off' true
  hc_term t1 error;              can_close 'Stuck, its agent hit an error' true
  hc_term t1 none '' shell;      can_close 'Stuck, no agent running in its tab' true
  herdr_tabs 1:t5;               can_close 'its tab closed, so not running' false
  herdr_tabs ABC-122:t1
  asks_at 2026-01-01T10:02:00Z plan 'show them | hide them'
  hc_term t1 idle;               can_close 'Asking, its agent idle' true
  hc_term t1 working;            can_close 'Asking, its agent working' false
  asks_at 2026-01-01T10:03:00Z breakdown "$APPROVE"
  hc_term t1 done;               can_close 'Approve?, its agent done' true
  hc_term t1 blocked permission; can_close 'Approve?, its agent on a permission prompt' false
  put 2026-01-01T10:04:00Z breakdown answered '' approve
  put 2026-01-01T10:05:00Z breakdown done start
  hc_term t1 error;              can_close 'approved, its write-up agent hit an error' true
  hc_term t1 idle;               can_close "approved, its write-up agent's turn over, so not running" false
  put 2026-01-01T11:00:00Z start done build
  herdr_tabs abc-122-fix-it:t2
  hc_term t2 working;            can_close 'its build phase, its agent working' false
  hc_term t2 blocked permission; can_close 'its build phase, its agent on a permission prompt' false
  hc_term t2 none;               can_close 'its build phase, a program that reports nothing' false
  hc_term t2 idle;               can_close 'its build phase, Stuck, its agent stopped without handing off' true
  j_is "$CARD | .word" Stuck
  hc_term t2 none '' shell;      can_close 'its build phase, Stuck, no agent running in its tab' true
  # Once its task's tab is closed, as Close leaves it, the card is not
  # running, so its row leaves Agents, though its write-up tab is open.
  herdr_tabs ABC-122:t1;         can_close "its build phase, its task's tab closed, so not running" false
  j_is "$CARD | .running" false
  herdr_tabs abc-122-fix-it:t2
  hc_term t2 working
  put 2026-01-01T11:20:00Z build failed
  can_close 'its build phase, its step failed' true
  j_is "$CARD | .word" Stuck
  q 'delete from handoffs'
  put 2026-01-01T10:00:00Z new done research
  herdr_tabs ABC-122:t1
  hc_term t1 working;            can_close 'research under way' false
  put 2026-01-01T10:30:00Z research failed
  hc_term t1 idle;               can_close 'research failed' true
  # A quick card's quick step is its write-up phase, in the tab named after
  # the card.
  q 'delete from handoffs'
  put 2026-01-01T10:00:00Z new done quick
  hc_term t1 working;            can_close 'its quick step under way' false
  asks_at 2026-01-01T10:10:00Z quick 'approve and start | take the full write-up instead | change something'
  hc_term t1 idle;               can_close 'its quick step, Approve?, its agent idle' true
  j_is "$CARD | .word" 'Approve?'
  hc_term t1 working;            can_close 'its quick step, Approve?, its agent working' false
  j_is '[.cards[] | (.close | type), (.closing | type)] | unique | join(" ")' boolean
  # Its pull requests wait on the human to merge them, and ocnus's watch is
  # watching them: its word is Merge?, and its build agent's turn has ended.
  q 'delete from handoffs'
  put 2026-01-01T11:00:00Z start done refresh
  put 2026-01-01T11:25:00Z review done pr
  asks_at 2026-01-01T11:26:30Z pr "$MERGE"
  stub_core
  core_terminals abc-122-fix-it:t2
  herdr_tabs abc-122-fix-it:t2
  merges_alive 10
  merges_file demo ABC-122 10 open
  hc_term t2 done;               can_close 'Merge?, its build agent done' true
  j_is "$CARD | .word" 'Merge?'
  hc_term t2 idle;               can_close 'Merge?, its build agent idle' true
  hc_term t2 working;            can_close 'Merge?, its build agent working' false
  hc_term t2 blocked question;   can_close 'its pull requests waiting, its build agent asking in its tab' false
}

# A close that waits in herdr-core for the agent's turn to end, as the card
# list's Close starts it, is a live terminal named ocnus-close-<the card in
# lower case>, for a card in its write-up phase or research, or
# ocnus-close-build-<the card in lower case>, for a card in its build phase.
# While it is live the card's closing is true, and its close too, so that its
# row keeps its button, which reads Closing…, though the agent works. Another
# card's close is not the card's, nor is the close of the phase the card is
# not in: the close of its build session while it is written up, or the close
# of its write-up session, which `task start` starts, once its build phase
# has started. Once its own has ended the card's closing is false again.
# Without hc no close is seen. Before this change the close of a card's
# write-up session marked it in its build phase too, and the close of its
# build session never did.
case_log_says_which_cards_are_closing() {
  planning
  stub_core
  core_terminals ABC-122:t1
  hc_term t1 working
  closes_are 'no close waiting, its agent working' 'false false'
  close_waits ABC-12;        closes_are "another card's close waiting" 'false false'
  close_waits ABC-122 build; closes_are 'the close of its build session waiting, in its write-up phase' 'false false'
  close_ends ABC-122 build
  close_waits ABC-122;       closes_are 'its close waiting, its agent working' 'true true'
  hc_term t1 idle;           closes_are 'its close waiting, its turn over' 'true true'
  close_ends ABC-122;        closes_are 'its close ended, its agent idle' 'false true'
  hc_term t1 working;        closes_are 'its close ended, its agent working' 'false false'
  # Its build phase has started: its agent works in its task's tab, and the
  # close `task start` started for its write-up session still waits.
  put 2026-01-01T10:04:00Z plan done breakdown
  put 2026-01-01T10:05:00Z breakdown done start
  put 2026-01-01T11:00:00Z start done refresh
  core_terminals ABC-122:t1 abc-122-fix-it:t2
  hc_term t1 working; hc_term t2 working
  close_waits ABC-12 build
  close_waits ABC-122;       closes_are 'the close of its write-up session waiting, in its build phase' 'false false'
  close_waits ABC-122 build; closes_are 'its close waiting, its build agent working' 'true true'
  hc_term t2 idle;           closes_are "its close waiting, its build agent's turn over" 'true true'
  close_ends ABC-122 build;  closes_are 'its close ended, its build agent idle' 'false true'
  hc_term t2 working;        closes_are 'its close ended, its build agent working' 'false false'
  close_waits ABC-122 build
  rm -f "$TMP/bin/hc"
  closes_are 'its close waiting, no hc' 'false false'
}

# --- whether a card's agent is out of date ---------------------------------

# demo as planning leaves it, on a machine where `task restart` would start
# a card's session afresh: its skills linked, an agent on PATH, and hc
# saying what each terminal is doing.
outdated_demo() {
  claude_links_made
  planning
  stub claude
  stub_hc_status
}

# Read demo's list again, into $out, and fail unless the card $2's outdated
# is $3. $1 says what the case is.
#   outdated_is <what> <card> <true or false>
outdated_is() {
  out=$("$E" task log demo --json) || { fail "$1: task log --json exited non-zero: $out"; return; }
  local got
  got=$(j ".cards[] | select(.card == \"$2\") | .outdated")
  [ "$got" = "$3" ] || fail "$1: $2's outdated is '$got', not $3"
}
# Fail unless the log of the card $2 ends with the line that marks it out of
# date, naming the profile $3 and the command that starts it afresh, or,
# with none as $3, has no such line. The list's line for it says so too, or
# does not. $1 says what the case is.
#   marked_in_log <what> <card> <profile, or none>
marked_in_log() {
  local log line
  log=$("$E" task log demo "$2" 2>&1) || { fail "$1: task log demo $2 exited non-zero: $log"; return; }
  line=$("$E" task log demo 2>&1 | grep "^$2 ")
  if [ "$3" = none ]; then
    case $log in *'out of date'*) fail "$1: $2's log marks it out of date: $log" ;; esac
    case $line in *'out of date'*) fail "$1: the list marks $2 out of date: $line" ;; esac
    return 0
  fi
  [ "$(printf '%s\n' "$log" | tail -n 1)" = "    out of date: its agent started before the $3 profile last changed. For a fresh session on it, run: ocnus task restart demo $2" ] ||
    fail "$1: $2's log does not end with the line that marks it out of date, naming $3: $log"
  grep -Eq "^$2 +[^ ].*, out of date +for " <<< "$line" ||
    fail "$1: the list does not say $2 is out of date after where it stands: $line"
}

# A card whose agent is in its tab, working, blocked, idle, done or with an
# error, is out of date when the session of its phase was recorded with the
# hash of its phase's profile as it was before an update changed it: the
# list's JSON gives it outdated true, the plain list says `, out of date`
# after where it stands, and its own log ends with a line naming the profile
# and `ocnus task restart`. It is not out of date on the profile as it is,
# with no agent in its tab, its tab closed or a program there that reports
# nothing, nor once a fresh session is recorded on the profile as it is now,
# as `task restart` records one. Every card's outdated is true or false.
# Before this change the list had no outdated, and nothing marked a card.
case_log_marks_a_card_whose_agent_is_out_of_date() {
  outdated_demo
  herdr_tabs ABC-122:t1
  hc_term t1 working
  profile_is ocnus-write-up 'The write-up profile, as the agent started on it.'
  session_at ABC-122 write-up sess-1 10:00:00 "$(profile_sum ocnus-write-up)"
  outdated_is 'started on the profile as it is' ABC-122 false
  marked_in_log 'started on the profile as it is' ABC-122 none
  # An update changes the profile, as when a skill comes to need a tool.
  profile_is ocnus-write-up 'The write-up profile, with a tool more.'
  local state
  for state in working idle done error; do
    hc_term t1 "$state"; outdated_is "its agent $state" ABC-122 true
  done
  hc_term t1 blocked permission; outdated_is 'its agent blocked' ABC-122 true
  j_is '[.cards[] | .outdated | type] | unique | join(" ")' boolean
  marked_in_log 'its agent blocked, on the profile as it was' ABC-122 ocnus-write-up
  hc_term t1 working
  marked_in_log 'its agent working, on the profile as it was' ABC-122 ocnus-write-up
  hc_term t1 none '' shell; outdated_is 'no agent in its tab' ABC-122 false
  marked_in_log 'no agent in its tab' ABC-122 none
  hc_term t1 none;          outdated_is 'a program that reports nothing' ABC-122 false
  herdr_tabs 1:t5;          outdated_is 'its tab closed' ABC-122 false
  herdr_tabs ABC-122:t1
  hc_term t1 working;       outdated_is 'its agent working again' ABC-122 true
  # A fresh session, on the profile as it is now.
  session_at ABC-122 write-up sess-2 11:00:00 "$(profile_sum ocnus-write-up)"
  outdated_is 'a fresh session on the profile as it is' ABC-122 false
  marked_in_log 'a fresh session on the profile as it is' ABC-122 none
}

# Which session and which profile count go by the phase the card is in: its
# write-up session and the write-up profile until the work starts, a
# researched card's too, then its build session and the build profile. A
# build phase with no build session recorded is not out of date, however
# old its write-up session's profile, and nor is one whose newest build
# session has no profile, as a row recorded before profiles were, or by
# another harness, has none. A card in its build phase has its task.
case_log_marks_out_of_date_by_the_phase_the_card_is_in() {
  outdated_demo
  profile_is ocnus-write-up 'The write-up profile.'
  profile_is ocnus-build 'The build profile.'
  session_at ABC-122 write-up sess-1 10:00:00 "$(profile_sum ocnus-write-up)"
  profile_is ocnus-write-up 'The write-up profile, changed.'
  herdr_tabs ABC-122:t1
  hc_term t1 working;  outdated_is 'its write-up phase, on the write-up profile as it was' ABC-122 true
  put 2026-01-01T10:04:00Z plan done breakdown
  put 2026-01-01T10:05:00Z breakdown done start
  put 2026-01-01T11:00:00Z start done refresh
  mkdir -p "$P/demo/tasks/abc-122-fix-it"
  herdr_tabs abc-122-fix-it:t2
  hc_term t2 working;  outdated_is 'its build phase, with no build session' ABC-122 false
  session_at ABC-122 build sess-2 11:00:00 "$(profile_sum ocnus-build)"
  outdated_is 'its build phase, on the build profile as it is' ABC-122 false
  profile_is ocnus-build 'The build profile, changed.'
  outdated_is 'its build phase, on the build profile as it was' ABC-122 true
  marked_in_log 'its build phase, on the build profile as it was' ABC-122 ocnus-build
  session_at ABC-122 build '' 12:00:00
  outdated_is 'its newest build session with no profile' ABC-122 false
  # A researched card, on the write-up profile, at research and at define,
  # which a change to the build profile leaves as it was.
  put_for ABC-2 2026-01-01T10:00:00Z new done research
  herdr_tabs abc-122-fix-it:t2 ABC-2:t3
  hc_term t3 working
  session_at ABC-2 write-up sess-3 10:00:00 "$(profile_sum ocnus-write-up)"
  profile_is ocnus-build 'The build profile, changed again.'
  outdated_is 'a researched card on the write-up profile as it is' ABC-2 false
  put_for ABC-2 2026-01-01T10:30:00Z research done define
  outdated_is 'a researched card at define on the write-up profile as it is' ABC-2 false
  profile_is ocnus-write-up 'The write-up profile, changed again.'
  outdated_is 'a researched card on the write-up profile as it was' ABC-2 true
  marked_in_log 'a researched card on the write-up profile as it was' ABC-2 ocnus-write-up
}

# A card is marked out of date only when `task restart`, which the mark
# names, would start its session afresh: not once it has merged, or been
# closed before it was built, though an agent is still in its tab, nor in
# its build phase with no task on this machine, nor with no harness on the
# PATH, nor with its phase's skills not linked. Each says why it refuses,
# and the log names a command for none of them. Before this change the log
# told the human to run `task restart` for a card it refuses.
case_log_marks_no_card_that_task_restart_would_refuse() {
  outdated_demo
  herdr_tabs ABC-122:t1
  hc_term t1 idle
  profile_is ocnus-write-up 'The write-up profile.'
  profile_is ocnus-build 'The build profile.'
  session_at ABC-122 write-up sess-1 10:00:00 "$(profile_sum ocnus-write-up)"
  profile_is ocnus-write-up 'The write-up profile, changed.'
  outdated_is 'its write-up phase, on the profile as it was' ABC-122 true
  put 2026-01-01T10:02:00Z define done merged
  outdated_is 'closed before it was built, its agent still in its tab' ABC-122 false
  marked_in_log 'closed before it was built, its agent still in its tab' ABC-122 none
  q "delete from handoffs where card = 'ABC-122' and next = 'merged'"
  # Its build phase, on the build profile as it was.
  put 2026-01-01T10:04:00Z plan done breakdown
  put 2026-01-01T10:05:00Z breakdown done start
  put 2026-01-01T11:00:00Z start done refresh
  herdr_tabs abc-122-fix-it:t2
  hc_term t2 working
  session_at ABC-122 build sess-2 11:00:00 "$(profile_sum ocnus-build)"
  profile_is ocnus-build 'The build profile, changed.'
  outdated_is 'its build phase, with no task on this machine' ABC-122 false
  marked_in_log 'its build phase, with no task on this machine' ABC-122 none
  mkdir -p "$P/demo/tasks/abc-122-fix-it"
  outdated_is 'its build phase, its task there' ABC-122 true
  put 2026-01-01T12:00:00Z pr done merged
  hc_term t2 idle
  outdated_is 'merged, its build agent still in its tab' ABC-122 false
  marked_in_log 'merged, its build agent still in its tab' ABC-122 none
  q "delete from handoffs where card = 'ABC-122' and next = 'merged'"
  outdated_is 'its build phase again' ABC-122 true
  rm -f "$TMP/bin/claude"
  outdated_is 'no claude on the PATH' ABC-122 false
  stub claude
  rm -f "$HOME/.claude/skills/sdlc-build"
  outdated_is 'the sdlc-build skill not linked' ABC-122 false
  marked_in_log 'the sdlc-build skill not linked' ABC-122 none
}

# Nor is a card whose session a `task close` still waits to put away, the
# card list's Close or the close that parks the card once its agent asks,
# which `task restart` refuses too: the close may yet end the fresh session
# with its tab. Once the close has ended, the card is marked again.
case_log_marks_no_card_whose_close_waits() {
  claude_links_made
  planning
  stub claude
  stub_core
  core_terminals ABC-122:t1
  hc_term t1 working
  profile_is ocnus-write-up 'The write-up profile.'
  session_at ABC-122 write-up sess-1 10:00:00 "$(profile_sum ocnus-write-up)"
  profile_is ocnus-write-up 'The write-up profile, changed.'
  outdated_is 'no close waiting' ABC-122 true
  close_waits ABC-122
  outdated_is "the card list's Close waiting" ABC-122 false
  marked_in_log "the card list's Close waiting" ABC-122 none
  close_ends ABC-122
  outdated_is 'its close ended' ABC-122 true
  put 2026-01-01T10:01:00Z define needs-human
  hc_term t1 blocked question
  close_waits ABC-122 '' "$(store_q "select max(id) from handoffs where card = 'ABC-122'")"
  outdated_is 'the close that parks it waiting' ABC-122 false
  marked_in_log 'the close that parks it waiting' ABC-122 none
}

# An `ocnus update` that leaves a phase's profile as it was marks none of
# that phase's cards: the profile written again with the same text, as npm
# writes every file of ocnus again, is newer, but its hash is the same.
case_log_marks_nothing_when_an_update_leaves_the_profile_as_it_was() {
  outdated_demo
  herdr_tabs ABC-122:t1
  hc_term t1 working
  profile_is ocnus-write-up 'The write-up profile.'
  touch -t 202601010000 "$HOME/.claude/agents/ocnus-write-up.md" "$TMP/then"
  session_at ABC-122 write-up sess-1 10:00:00 "$(profile_sum ocnus-write-up)"
  profile_is ocnus-write-up 'The write-up profile.'
  [ "$HOME/.claude/agents/ocnus-write-up.md" -nt "$TMP/then" ] || fail "the profile written again is not newer than it was"
  outdated_is 'its profile written again as it was' ABC-122 false
  marked_in_log 'its profile written again as it was' ABC-122 none
}

# A store made before profiles were recorded has a sessions table with no
# profile column: no card in it is out of date, and reading the log adds no
# column, since it reads a store it cannot write too.
case_log_marks_nothing_in_a_store_made_before_profiles() {
  outdated_demo
  herdr_tabs ABC-122:t1
  hc_term t1 working
  profile_is ocnus-write-up 'The write-up profile.'
  outdated_is 'a store with no sessions table' ABC-122 false
  session_at ABC-122 write-up sess-1 10:00:00
  outdated_is 'a sessions table with no profile column' ABC-122 false
  marked_in_log 'a sessions table with no profile column' ABC-122 none
  [ "$(q "select count(*) from pragma_table_info('sessions') where name = 'profile'")" = 0 ] ||
    fail "reading the log gave the sessions table a profile column"
}

# The Step counts section draws the counts that `ocnus task log <space>
# --json` gives, for the space that is showing, and holds no rules of its
# own: it names no step, no status and no agent state outside the sample
# that `herdr-app check` draws, counts no card itself, runs ocnus, or the
# copy it is linked from, and nothing else, and reads no file. It looks every
# 2 seconds, reads again every 6, and at once when Herdr's tabs in the space
# have changed, and not while the window is hidden. Each mark has the colour
# the README gives it: red for stuck, amber for needs-human, green for ready
# and blue for working. In place of the rows it has a line for a space that
# is not an ocnus space, and one for an ocnus too old to give the counts. The
# sample holds every mark, a row with more dots than fit, a held count, and a
# row for each of the nine steps, research among them, which it draws in two
# columns, of five and four. While the Dashboard shows, which it tells by the folder `space ls --json`
# gives under the key dashboard, it reads every space's counts from `task log
# --all --json`, and draws each space's name over its rows, in a list that
# scrolls; its sample is the Dashboard, with two spaces and one that could
# not be read.
case_step_counts_mod_asks_ocnus() {
  local f=$ROOT/herdr/mods/step-counts/main.js code sample look runner rest runs want
  [ -f "$f" ] || { fail "there is no herdr/mods/step-counts/main.js"; return; }
  for want in '["task", "log", space, "--json"]' '["space", "ls", "--json"]' \
    '["task", "log", "--all", "--json"]' 'this.dashboard = dashboardOf(r.stdout)' 'folder === this.dashboard' \
    '.overflow_y_scroll()' \
    'const LINKED_AT = "/herdr/mods/step-counts";' '${appHome()}/mods/step-counts' \
    'cx.timer.every(LOOK_MS, ' '"This space is not an ocnus space."' \
    'const OLD_CLI = "This ocnus is too old for the step counts. Run: ocnus update";' \
    'stuck: t.ansi1' '"needs-human": t.ansi3' 'ready: t.ansi2' 'working: t.ansi4' \
    '.border_t(1).border_color(t.border)' '`+${'; do
    grep -qF -- "$want" "$f" || fail "main.js does not have: $want"
  done
  grep -qE '^const LOOK_MS = 2000;' "$f" || fail "main.js does not look every 2 seconds"
  grep -qE '^const REREAD_MS = 6000;' "$f" || fail "main.js does not read again every 6 seconds"
  # Its code, without comments or the sample `herdr-app check` draws.
  code=$(awk '/^const SAMPLE = /{ skip = 1 } !skip && !/^ *\/\//{ print } skip && /^};/{ skip = 0 }' "$f")
  for want in '"research"' '"define"' '"plan"' '"breakdown"' '"start"' '"build"' '"review"' '"pr"' '"merged"' '"setup"' \
    held '"done"' '"failed"' '"answered"' '"blocked"' '"error"' '"stopped"' '"not running"' '"unwatched"' \
    '"conflict"' '"closed"' '.cards' '.agent' '.next' ocnus.db readTextFile writeTextFile watchFolder; do
    case $code in *"$want"*) fail "main.js names $want outside its sample: that is ocnus's to say" ;; esac
  done
  # What it reads again for, and when it does not read.
  look=$(printf '%s\n' "$code" | awk '/^  look\(cx\) \{/{ on = 1 } on { print } on && /^  }/{ exit }')
  [ -n "$look" ] || { fail "main.js has no look(cx)"; return; }
  for want in 'herdrSees(' 'Date.now() - this.readAt >= REREAD_MS' 'seen !== this.seen' \
    'window()?.visible === false' 'narrow()'; do
    case $look in *"$want"*) ;; *) fail "look() does not have: $want" ;; esac
  done
  # It runs a command only in ocnus(): ocnus, and readlink to find the copy
  # it is linked from, and nothing else.
  runner=$(printf '%s\n' "$code" | awk '/^  async ocnus\(args\) \{/{ on = 1 } on { print } on && /^  }/{ exit }')
  [ -n "$runner" ] || { fail "main.js has no ocnus(args)"; return; }
  rest=$(printf '%s\n' "$code" | awk '/^  async ocnus\(args\) \{/{ on = 1 } !on { print } on && /^  }/{ on = 0 }')
  case $rest in *'exec('*) fail "main.js runs a command outside ocnus(): $(printf '%s\n' "$rest" | grep -F 'exec(')" ;; esac
  runs=$(printf '%s\n' "$runner" | grep -o 'exec([^,]*' | grep -vx 'exec(this\.cmd' | grep -vx 'exec("readlink"')
  [ -z "$runs" ] || fail "ocnus() runs something other than ocnus: $runs"
  # The sample: every mark, a row of twelve, and a held count.
  sample=$(awk '/^const SAMPLE = /{ on = 1 } on { print } on && /^};/{ exit }' "$f")
  for want in '"stuck"' '"needs-human"' '"ready"' '"working"' 'count: 12' 'held"' \
    'space: "demo"' 'space: "other"' 'error: "'; do
    case $sample in *"$want"*) ;; *) fail "main.js's sample does not have: $want" ;; esac
  done
  for want in research define plan breakdown start refresh build review pr; do
    case $sample in *"step: \"$want\""*) ;; *) fail "main.js's sample has no row for $want" ;; esac
  done
  # Its rows are in two columns, of five and four: research to start, then
  # refresh to pr.
  grep -qE '^const LEFT = 5;' "$f" || fail "main.js does not put five rows in the left column"
  case $(mod_method "$code" 'render()') in
    *'.child(column(counts ?? [], 0, LEFT, at))'*'.child(column(counts ?? [], LEFT, (counts ?? []).length, at))'*) ;;
    *) fail "render() does not split the rows at LEFT" ;;
  esac
}

# The card list. The order of Agents' rows, and how far in each starts, is
# worked out in order.js, which imports nothing, so node runs it here. What
# main.js runs and draws is read from its source, since only Herdr can run
# it.
CARD_LIST=$ROOT/herdr/mods/card-list

# node, which runs order.js: the binary of the one on the PATH the run starts
# with, as test/ocnus-banner.sh finds it, since setup narrows the PATH to
# /usr/bin and /bin. Empty when there is no node.
NODE=$(node -p 'process.execPath' 2>/dev/null) || NODE=

# order_js <checks>: what node prints for the checks, which are JavaScript run
# after order.js as one module, so they call what it exports by name. Fails,
# saying why, when there is no node or no order.js.
order_js() {
  [ -n "$NODE" ] ||
    { echo "there is no node on the PATH the tests started with, and it takes one to run order.js"; return 1; }
  [ -f "$CARD_LIST/order.js" ] || { echo "there is no herdr/mods/card-list/order.js"; return 1; }
  { cat "$CARD_LIST/order.js"; printf '\n%s\n' "$1"; } | "$NODE" --input-type=module 2>&1
}

# search_js <checks>: what node prints for the checks, run after search.js
# as order_js runs them after order.js. Fails, saying why, when there is no
# node or no search.js.
search_js() {
  [ -n "$NODE" ] ||
    { echo "there is no node on the PATH the tests started with, and it takes one to run search.js"; return 1; }
  [ -f "$CARD_LIST/search.js" ] || { echo "there is no herdr/mods/card-list/search.js"; return 1; }
  { cat "$CARD_LIST/search.js"; printf '\n%s\n' "$1"; } | "$NODE" --input-type=module 2>&1
}

# Agents draws a card that is built on another running card, as a stacked
# slice is on the slice below, under that card's row, a level further in for
# each card its row is drawn under. order.js gives the running cards in the
# order of their rows, each with its depth, from the below that `task log
# --json` gives each card:
#   - A card whose below names a running card comes right after it, a level
#     deeper, whichever of the two the order of need, or of their IDs, would
#     put first, and a chain of three is at depths 0, 1 and 2 in the order
#     its cards are built. IDs match whatever their case.
#   - A stack is one group, where the first of its cards would be in the
#     order of need: before an Asking card while its top card is Stuck, and
#     after it once that card is Working, with the card the others are built
#     on first each time. Two cards built on the same card come in the order
#     of their IDs, each followed by the cards built on it. With no below, the
#     rows come as before: by need, then by ID, read as a number.
#   - A card built on one that is not running, or that the log does not have,
#     is at depth 0, with that card's ID as its on, for the note on its row.
#     A card built on none, and one drawn under the card it is built on, have
#     none.
#   - Every running card has one row, and no other card has one, also when
#     cards name each other in a ring: the one of them with the lowest ID is
#     then at depth 0, and keeps its on. The cards it is given are left as
#     they were.
case_card_list_keeps_a_stack_together() {
  local out want
  out=$(order_js '
    const card = (card, need, below = null, running = true) => ({ card, need, below, running });
    const plain = (card, need) => ({ card, need, running: true });
    const show = (cards) => agentOrder(cards)
      .map((r) => r.c.card + "@" + r.depth + (r.on === null ? "" : "(on " + r.on + ")")).join(" ");
    console.log("two:", [
      [card("ABC-2", 3, "ABC-1"), card("ABC-1", 3)],
      [card("ABC-2", 0, "ABC-1"), card("ABC-1", 3)],
      [card("ABC-1", 3, "ABC-2"), card("ABC-2", 0)],
      [card("ABC-1", 0, "ABC-2"), card("ABC-2", 3)],
      [card("ABC-2", 3, "abc-1"), card("ABC-1", 3)],
    ].map(show).join(" | "));
    console.log("three:", show([card("ABC-103", 1, "ABC-102"), card("ABC-101", 3), card("ABC-102", 0, "ABC-101")]));
    const asking = card("ABC-5", 1);
    console.log("group:", [
      [asking, card("ABC-11", 3), card("ABC-12", 0, "ABC-11")],
      [asking, card("ABC-11", 3), card("ABC-12", 3, "ABC-11")],
      [asking, card("ABC-9", 3), card("ABC-11", 2, "ABC-9"), card("ABC-10", 3, "ABC-9"), card("ABC-12", 3, "ABC-10")],
    ].map(show).join(" | "));
    console.log("as before:", show([plain("ABC-17", 3), plain("ABC-9", 3), plain("ABC-12", 0), plain("ABC-30", null),
      plain("ABC-14", 1), plain("ABD-2", 3)]));
    console.log("on:", [
      [card("ABC-2", 3, "ABC-1"), card("ABC-1", 2, null, false)],
      [card("ABC-2", 3, "ABC-1")],
      [card("ABC-103", 3, "ABC-102"), card("ABC-102", 0, "ABC-101", false), card("ABC-101", 3)],
    ].map(show).join(" | "), JSON.stringify(agentOrder([card("ABC-1", 3), card("ABC-2", 3, "ABC-1"), plain("ABC-3", 3)])
      .map((r) => r.on)));
    const ring = [card("ABC-2", 0, "ABC-1"), card("ABC-1", 3, "ABC-2"), card("ABC-3", 3, "ABC-1"),
      card("ABC-4", 1, "ABC-9", false), card("ABC-9", 3), card("ABC-13", 0, null, "yes"), { card: 5, running: true }, null];
    const kept = JSON.stringify(ring);
    const rows = agentOrder(ring).map((r) => r.c.card);
    console.log("ring:", [
      ring,
      [card("ABC-7", 3, "ABC-7")],
      [card("ABC-3", 3, "ABC-2"), card("ABC-2", 3, "ABC-1"), card("ABC-1", 3, "ABC-3"), card("ABC-4", 0, "ABC-3")],
    ].map(show).join(" | "));
    console.log("each once:", rows.length, new Set(rows).size, [...rows].sort(idOrder).join(" "), JSON.stringify(ring) === kept,
      JSON.stringify(agentOrder([])), JSON.stringify(agentOrder(undefined)));') || { fail "$out"; return; }
  want='two: ABC-1@0 ABC-2@1 | ABC-1@0 ABC-2@1 | ABC-2@0 ABC-1@1 | ABC-2@0 ABC-1@1 | ABC-1@0 ABC-2@1
three: ABC-101@0 ABC-102@1 ABC-103@2
group: ABC-11@0 ABC-12@1 ABC-5@0 | ABC-5@0 ABC-11@0 ABC-12@1 | ABC-5@0 ABC-9@0 ABC-10@1 ABC-12@2 ABC-11@1
as before: ABC-12@0 ABC-14@0 ABC-9@0 ABC-17@0 ABD-2@0 ABC-30@0
on: ABC-2@0(on ABC-1) | ABC-2@0(on ABC-1) | ABC-101@0 ABC-103@0(on ABC-102) [null,null,null]
ring: ABC-1@0(on ABC-2) ABC-2@1 ABC-3@1 ABC-9@0 | ABC-7@0(on ABC-7) | ABC-1@0(on ABC-3) ABC-2@1 ABC-3@2 ABC-4@3
each once: 4 4 ABC-1 ABC-2 ABC-3 ABC-9 true [] []'
  [ "$out" = "$want" ] || fail "order.js did not order the rows of Agents as it should. It gave:
$out
and not:
$want"
}

# Agents has a row for a parked card too, which waits on the human with no
# agent running and a session ocnus can continue, as `task log --json` gives
# it parked: order.js gives it in its order of need among the running cards,
# under the card it is built on, and with a card built on it under it, as it
# gives a running card. A card neither running nor parked, and one whose
# parked is anything but true, has none. Before this change only a running
# card had a row.
case_card_list_lists_a_parked_card_in_agents() {
  local out want
  out=$(order_js '
    const card = (card, need, how = "running", below = null) =>
      ({ card, need, below, running: how === "running", parked: how === "parked" });
    const show = (cards) => agentOrder(cards)
      .map((r) => r.c.card + "@" + r.depth + (r.on === null ? "" : "(on " + r.on + ")")).join(" ");
    console.log("need:", show([card("ABC-1", 3), card("ABC-2", 1, "parked"), card("ABC-3", 2, "parked"), card("ABC-4", 0),
      card("ABC-5", 1, "neither")]));
    console.log("stack:", [
      [card("ABC-11", 3), card("ABC-12", 1, "parked", "ABC-11")],
      [card("ABC-11", 1, "parked"), card("ABC-12", 3, "running", "ABC-11")],
      [card("ABC-11", 1, "neither"), card("ABC-12", 1, "parked", "ABC-11")],
    ].map(show).join(" | "));
    console.log("not parked:", show([{ card: "ABC-7", need: 1, running: false, parked: "yes" },
      { card: "ABC-8", need: 1, running: false }]) || "none");') || { fail "$out"; return; }
  want='need: ABC-4@0 ABC-2@0 ABC-3@0 ABC-1@0
stack: ABC-11@0 ABC-12@1 | ABC-11@0 ABC-12@1 | ABC-12@0(on ABC-11)
not parked: none'
  [ "$out" = "$want" ] || fail "order.js did not give a parked card its row in Agents. It gave:
$out
and not:
$want"
}

# The search box at the top of the card list narrows the view that shows to
# the cards that match it, which search.js works out from the rows main.js
# makes, and imports nothing, so node runs it here:
#   - A row matches when the search, without the spaces round it and
#     whatever its casing, is in its ID, its title, its parent line, its
#     place and its parent's ID and title in Linear (of), the card it is
#     built on (on), its stack's line, its word, what it waits on, a
#     Held card's waits or a Waiting card's waiting, or a parent's merged
#     count, but not across two of them, and not in its
#     time or its tokens, which change as its clock ticks.
#   - In Linear, a matching card shows with its parent's row and that
#     parent's other sub-issues, and a matching card with no parent under
#     the line No parent card, without the parentless cards that do not
#     match; the line is dropped when none does.
#   - In Agents, a matching card shows with the rest of its stack: a stack
#     of three shows whole when the card on top matches, and so does one
#     whose bottom card does.
#   - Only a matching row has hit, the rows shown with it for context have
#     none, and the rows given are left as they were.
#   - A search no row matches gives no row, and an empty or all-space one
#     gives the rows back as they were, in their order, with no hit.
case_card_list_narrows_rows_to_a_search() {
  local out want
  out=$(search_js '
    const ids = (rows) => rows.map((r) => (r.loose ? "loose" : r.id) + (r.hit ? "*" : "")).join(" ") || "none";
    const row = (id, more = {}) => ({ id, title: "", parent: null, word: "", time: "", tok: null, ...more });
    const card = row("LAB-297", { title: "Search the card list", word: "Working" });
    console.log("casing:", ["lab-297", "LAB-297", "Lab-297", "  lab-297 ", "SEARCH the"].map((q) => matches(card, q)).join(" "));
    const each = [
      ["id", row("ABC-1"), "abc-1"],
      ["title", row("ABC-1", { title: "Toast when an agent blocks" }), "agent block"],
      ["parent", row("ABC-1", { parent: "2/4 of ABC-30 Vibe layout in Herdr" }), "vibe layout"],
      ["place", row("ABC-1", { place: "2/4" }), "2/4"],
      ["of", row("ABC-1", { of: "ABC-30 Vibe layout in Herdr" }), "abc-30"],
      ["on", row("ABC-1", { on: "ABC-9" }), "on abc-9"],
      ["stack", row("ABC-1", { stack: "built on ABC-9 · a change on its way up" }), "its way"],
      ["word", row("ABC-1", { word: "Merge?" }), "merge?"],
      ["status", row("ABC-1", { word: "In Review" }), "in review"],
      ["waits", row("ABC-1", { waits: "waits on ABC-9, ABC-10" }), "abc-10"],
      ["waiting", row("ABC-1", { waiting: "waiting on ABC-15\x27s pull request" }), "abc-15\x27s pull"],
      ["fast", row("ABC-1", { fast: "fast track" }), "FAST TRACK"],
      ["merged", { head: true, id: "ABC-30", title: "Vibe", word: "no agent", merged: "1/4 merged" }, "1/4 merged"],
      ["no agent", { head: true, id: "ABC-30", title: "Vibe", word: "no agent", merged: "1/4 merged" }, "NO AGENT"],
    ];
    console.log("matches:", each.map(([what, r, q]) => what + "=" + matches(r, q)).join(" "));
    const not = [
      ["time", row("ABC-1", { time: "14m 02s" }), "14m"],
      ["tokens", row("ABC-1", { tok: "640k tok" }), "640k"],
      ["across", row("ABC-1", { title: "Toast" }), "abc-1 toast"],
      ["other", row("ABC-1", { title: "Toast" }), "lab-297"],
    ];
    console.log("not:", not.map(([what, r, q]) => what + "=" + matches(r, q)).join(" "));
    const linear = [
      { head: true, id: "ABC-30", title: "Vibe layout", word: "no agent", merged: "0/3 merged" },
      row("ABC-15", { title: "Brainstorm pane", place: "1/3", of: "ABC-30 Vibe layout" }),
      row("ABC-16", { title: "Agent board mod", place: "2/3", of: "ABC-30 Vibe layout" }),
      row("ABC-21", { title: "Toast", place: "3/3", of: "ABC-30 Vibe layout" }),
      { head: true, id: "ABC-8", title: "Sidebar polish", word: "Working", merged: "1/2 merged" },
      row("ABC-9", { title: "Space colors", place: "1/2", of: "ABC-8 Sidebar polish" }),
      row("ABC-12", { title: "Steps timeline", place: "2/2", of: "ABC-8 Sidebar polish" }),
      { loose: true },
      row("ABC-20", { title: "Board keyboard nav" }),
      row("ABC-13", { title: "Idle section" }),
      row("ABC-11", { title: "Space marks", waits: "waits on ABC-9" }),
    ];
    const kept = JSON.stringify(linear);
    console.log("linear:", ["board mod", "space", "keyboard", "sidebar", "nothing like it"]
      .map((q) => ids(narrowLinear(linear, q))).join(" | "));
    const agents = [
      row("ABC-5", { title: "Alone", depth: 0, on: null }),
      row("ABC-9", { title: "Space colors", depth: 0, on: null }),
      row("ABC-12", { title: "Steps timeline", depth: 1, on: null }),
      row("ABC-17", { title: "Retry sync", depth: 2, on: null }),
      row("ABC-15", { title: "Brainstorm pane", depth: 0, on: "ABC-19" }),
    ];
    console.log("agents:", ["retry", "space colors", "abc-19", "alone", "nothing like it"]
      .map((q) => ids(narrowAgents(agents, q))).join(" | "));
    console.log("left as they were:", JSON.stringify(linear) === kept);
    console.log("empty:", ["", "   ", null, undefined].map((q) => [narrowLinear(linear, q), narrowAgents(agents, q)]
      .every((rows, i) => JSON.stringify(rows) === JSON.stringify([linear, agents][i]))).join(" "),
      ids(narrowAgents(agents, "")), JSON.stringify(narrowLinear(undefined, "x")), JSON.stringify(narrowAgents(null, "x")));') ||
    { fail "$out"; return; }
  want='casing: true true true true true
matches: id=true title=true parent=true place=true of=true on=true stack=true word=true status=true waits=true waiting=true fast=true merged=true no agent=true
not: time=false tokens=false across=false other=false
linear: ABC-30 ABC-15 ABC-16* ABC-21 | ABC-8 ABC-9* ABC-12 loose ABC-11* | loose ABC-20* | ABC-8* ABC-9* ABC-12* | none
agents: ABC-9 ABC-12 ABC-17* | ABC-9* ABC-12 ABC-17 | ABC-15* | ABC-5* | none
left as they were: true
empty: true true true true ABC-5 ABC-9 ABC-12 ABC-17 ABC-15 [] []'
  [ "$out" = "$want" ] || fail "search.js did not narrow the card list's rows to a search as it should. It gave:
$out
and not:
$want"
}

# In Linear, the row of a card another machine holds names that machine as
# its word, and has the line `held by <machine> at <step>` under its title
# (main.js's awayRow), so a search for a machine's name, or part of it,
# finds the cards it holds, by their word or by that line, whatever its
# casing, and a search for the step it is at finds them too. The line is
# matched alone, so a search cannot match across it and the title.
case_card_list_search_finds_a_card_by_the_machine_that_holds_it() {
  local out want
  out=$(search_js '
    const ids = (rows) => rows.map((r) => (r.loose ? "loose" : r.id) + (r.hit ? "*" : "")).join(" ") || "none";
    const row = (id, more = {}) => ({ id, title: "", parent: null, word: "", time: "", tok: null, ...more });
    const held = row("ABC-27", { title: "Export the hand-off log", word: "mac-b", held: "held by mac-b at build" });
    const long = row("ABC-31", { title: "Long machine name", word: "john-mbp-m1-upstairs-studio",
      held: "held by john-mbp-m1-upstairs-studio at plan" });
    console.log("held:", ["mac-b", "MAC-B", "held by mac-b", "at build", "UPSTAIRS-studio", "held by john-mbp"]
      .map((q) => matches(q.includes("john") || q.includes("UPSTAIRS") ? long : held, q)).join(" "));
    console.log("line alone:", matches({ id: "ABC-1", title: "Toast", held: "held by mac-b at build" }, "toast held"));
    const linear = [
      { loose: true },
      row("ABC-20", { title: "Board keyboard nav" }),
      held,
      long,
      row("ABC-26", { title: "Hand a card over", word: "Released" }),
    ];
    console.log("linear:", ["mac-b", "john-mbp", "held by", "mac-c"].map((q) => ids(narrowLinear(linear, q))).join(" | "));') ||
    { fail "$out"; return; }
  want='held: true true true true true true
line alone: false
linear: loose ABC-27* | loose ABC-31* | loose ABC-27* ABC-31* | none'
  [ "$out" = "$want" ] || fail "search.js did not find the rows of the cards a machine holds by its name. It gave:
$out
and not:
$want"
}

# machines_js <checks>: what node prints for the checks, run after
# machines.js and search.js as one module, as order_js runs them after
# order.js, so that they can narrow Machines' rows with narrowMachines.
# Fails, saying why, when there is no node, no machines.js or no search.js.
machines_js() {
  [ -n "$NODE" ] ||
    { echo "there is no node on the PATH the tests started with, and it takes one to run machines.js"; return 1; }
  [ -f "$CARD_LIST/machines.js" ] || { echo "there is no herdr/mods/card-list/machines.js"; return 1; }
  [ -f "$CARD_LIST/search.js" ] || { echo "there is no herdr/mods/card-list/search.js"; return 1; }
  { cat "$CARD_LIST/machines.js" "$CARD_LIST/search.js"; printf '\n%s\n' "$1"; } | "$NODE" --input-type=module 2>&1
}

# Machines, the card list's third view, lists the open cards under the
# machine that holds each, which machines.js works out from the holder that
# `task ls --json` gives each card, and imports nothing, so node runs it
# here:
#   - A head row for each machine that holds a card, this machine's first,
#     marked as this machine, whatever its name, then the others by name,
#     each with its count of the cards it holds, followed by the cards it
#     holds, by ID, the highest number first, read as a number.
#   - Then the row No machine, with its count of the cards no machine holds,
#     and those cards: the ones a machine has released and those with no
#     holder, by ID the same way. With no name for this machine, no head is
#     marked, and the heads come by name alone.
#   - When a machine holds every card, No machine still ends the rows, with
#     a count of 0 and no card under it.
#   - A search narrows the rows with narrowMachines: a matching card shows
#     under its machine's head, a search for a machine's name, or for this
#     machine, shows that machine's cards, and a matching card no machine
#     holds shows under No machine, which keeps its count of all the cards
#     no machine holds. A search no card under No machine matches leaves it
#     out.
#   - With no cards, there are no rows, so No machine does not show.
#   - The cards given are left as they were.
case_card_list_lists_the_open_cards_by_machine() {
  local out want
  out=$(machines_js '
    const show = (rows) => rows.map((r) => (r.head ? `head:${r.title}(${[r.word, r.count].filter((v) => v !== "").join(",")})`
      : r.loose ? `loose:${r.title}(${r.count})` : r.id) + (r.hit ? "*" : "")).join(" ") || "none";
    const row = (k) => ({ id: k.id, title: k.title, parent: null, word: "Todo", time: null, tok: null });
    const held = (machine, released = false) => ({ machine, released, at: "2026-12-09T08:00:00.000Z", step: "build" });
    const cards = [
      { id: "LAB-3", title: "Mine, low", holder: held("mac-m") },
      { id: "LAB-7", title: "On b", holder: held("mac-b") },
      { id: "LAB-12", title: "Mine, high", holder: held("mac-m") },
      { id: "LAB-9", title: "On c", holder: held("mac-c") },
      { id: "LAB-5", title: "Released by b", holder: held("mac-b", true) },
      { id: "LAB-10", title: "No holder", holder: null },
      { id: "LAB-2", title: "Never held" },
    ];
    const kept = JSON.stringify(cards);
    const rows = machineRows(cards, "mac-m", row);
    console.log("rows:", show(rows));
    console.log("no name:", show(machineRows(cards, null, row)));
    console.log("search:", ["lab-7", "MAC-C", "this machine", "released", "ld", "nothing like it"]
      .map((q) => show(narrowMachines(rows, q))).join(" | "));
    const whole = machineRows(cards.filter((k) => k.holder && !k.holder.released), "mac-m", row);
    console.log("held whole:", show(whole));
    console.log("held whole searched:", ["mac-b", "nothing like it"].map((q) => show(narrowMachines(whole, q))).join(" | "));
    console.log("none:", show(machineRows([], "mac-m", row)), show(machineRows(undefined, "mac-m", row)));
    console.log("left as they were:", JSON.stringify(cards) === kept);') || { fail "$out"; return; }
  want='rows: head:mac-m(this machine,2) LAB-12 LAB-3 head:mac-b(1) LAB-7 head:mac-c(1) LAB-9 loose:No machine(3) LAB-10 LAB-5 LAB-2
no name: head:mac-b(1) LAB-7 head:mac-c(1) LAB-9 head:mac-m(2) LAB-12 LAB-3 loose:No machine(3) LAB-10 LAB-5 LAB-2
search: head:mac-b(1) LAB-7* | head:mac-c(1)* LAB-9 | head:mac-m(this machine,2)* LAB-12 LAB-3 | loose:No machine(3) LAB-5* | loose:No machine(3) LAB-10* LAB-2* | none
held whole: head:mac-m(this machine,2) LAB-12 LAB-3 head:mac-b(1) LAB-7 head:mac-c(1) LAB-9 loose:No machine(0)
held whole searched: head:mac-b(1)* LAB-7 | none
none: none none
left as they were: true'
  [ "$out" = "$want" ] || fail "machines.js did not list the open cards by machine as it should. It gave:
$out
and not:
$want"
}

# On the Dashboard, Machines is one list of every space's cards, each with
# its space, so that machines.js puts the cards one machine holds in two
# spaces under that machine's one head, each row with its own space. Cards
# of two teams come by team key, the highest first, and two cards of one ID
# by their spaces' names. A head's count is of its cards in every space, and
# No machine's of every space's cards that no machine holds. A sub-issue
# nests only under the parent of its own space: shop's SHOP-11 under shop's
# SHOP-10, whose row is made from shop's card and carries its space, and not
# under notes' SHOP-10, which no card of notes names, so that it keeps a
# card's row.
case_card_list_lists_every_spaces_cards_by_machine() {
  local out want
  out=$(machines_js '
    const show = (rows) => rows.map((r) => (r.machine ? `head:${r.title}(${[r.word, r.count].filter((v) => v !== "").join(",")})`
      : r.loose ? `loose:${r.title}(${r.count})` : r.head ? `[${r.space}/${r.id} ${r.merged}]`
      : `${r.place !== undefined ? `${r.place}:` : ""}${r.space}/${r.id}`)).join(" ");
    const row = (k) => ({ id: k.id, title: k.title, space: k.space });
    const head = (k) => ({ head: true, id: k.id, title: k.title, space: k.space });
    const held = (machine) => ({ machine, released: false, at: "2026-12-09T08:00:00.000Z", step: "build" });
    const gifts = { id: "SHOP-10", title: "Gift cards", subIssues: 2, done: 1 };
    console.log(show(machineRows([
      { space: "shop", id: "SHOP-2", title: "Notes", holder: held("mac-a") },
      { space: "shop", id: "SHOP-6", title: "Refunds", holder: held("mac-b") },
      { space: "shop", id: "SHOP-4", title: "Export", holder: null },
      { space: "site", id: "WEB-7", title: "Pricing", holder: held("mac-a") },
      { space: "site", id: "WEB-9", title: "Footer", holder: held("mac-b") },
      { space: "notes", id: "SHOP-4", title: "Same ID", holder: null },
      { space: "shop", id: "SHOP-11", title: "Gift card balance", parent: gifts, place: 2, holder: held("mac-a") },
      { space: "notes", id: "SHOP-10", title: "Same ID as a parent", holder: held("mac-a") },
      { space: "shop", id: "SHOP-10", title: "Gift cards", holder: held("mac-a") },
    ], "mac-a", row, head)));') || { fail "$out"; return; }
  want='head:mac-a(this machine,5) site/WEB-7 notes/SHOP-10 [shop/SHOP-10 1/2 merged] 2/2:shop/SHOP-11 shop/SHOP-2 head:mac-b(2) site/WEB-9 shop/SHOP-6 loose:No machine(2) notes/SHOP-4 shop/SHOP-4'
  [ "$out" = "$want" ] || fail "machines.js did not put every space's cards under the machine that holds each as it should. It gave:
$out
and not:
$want"
}

# Machines draws a sliced card with its open slices under it, as Linear
# does, wherever the machines that hold them are. machines.js gives a card
# that a listed card names as its parent the row its head callback makes,
# with how many of its sub-issues have merged, from what its sub-issues say
# of it, under the machine that holds it, or under No machine:
#   - Under mac-m, LAB-30's row reads 1/5 merged though its slice LAB-32 is
#     on mac-b. Directly under it come its sub-issues mac-m holds, by their
#     places, LAB-31 at 1/5 before LAB-33 at 3/5 though LAB-33 is listed
#     first, each with its place and its parent's ID and title as its of.
#   - A card with sub-issues is never nested itself: LAB-70, a sub-issue of
#     LAB-30 that LAB-71 names as its parent, has a parent's row of its own,
#     with LAB-71 under it.
#   - Under No machine, LAB-40, which no machine holds, has its sub-issues
#     that no machine holds under it, the one mac-b released among them.
#   - A sub-issue whose parent sits under another row stays under its own,
#     with the line about its parent, as `2/2 of LAB-50 On b`: LAB-52, whose
#     parent mac-b holds, LAB-43, whose parent no machine holds, and LAB-32,
#     on mac-b, whose parent mac-m holds. So does one whose parent is not
#     listed, LAB-61 under mac-m and LAB-62 under No machine. A nested row has
#     no such line, and a card with no parent, LAB-12, has none either.
#   - A card whose sub-issues have all merged, so that no listed card names
#     it, has a parent's row too, from its own counts, its children, as
#     `task ls --json` gives them, with nothing under it: LAB-80 under mac-m
#     reads 5/5 merged, and so does LAB-90 under No machine.
#   - The rows come in the order they did, a parent's row in its card's place
#     among them, and the counts are of every card a row holds, parents and
#     sub-issues alike.
#   - The cards given are left as they were.
case_card_list_draws_a_machines_sub_issues_under_their_parent() {
  local out want
  out=$(machines_js '
    const show = (rows) => rows.map((r) => (r.machine ? `${r.title}(${[r.word, r.count].filter((v) => v !== "").join(",")})`
      : r.loose ? `${r.title}(${r.count})` : r.head ? `  ${r.id} head ${r.merged}`
      : r.place !== undefined ? `    ${r.place} ${r.id} of ${r.of}${r.parent ? ` · ${r.parent}` : ""}`
      : `  ${r.id}${r.of ? ` of ${r.of}` : ""}${r.parent ? ` · ${r.parent}` : ""}`)).join("\n");
    const row = (k) => ({ id: k.id, title: k.title, parent: null, word: "Todo", time: null, tok: null });
    const head = (k) => ({ head: true, id: k.id, title: k.title, word: "no agent" });
    const held = (machine, released = false) => ({ machine, released, at: "2026-12-09T08:00:00.000Z", step: "build" });
    const vibe = { id: "LAB-30", title: "Vibe layout", subIssues: 5, done: 1 };
    const sub = { id: "LAB-70", title: "Sub-parent", subIssues: 1, done: 0 };
    const onB = { id: "LAB-50", title: "On b", subIssues: 2, done: 1 };
    const loose = { id: "LAB-40", title: "Loose parent", subIssues: 3, done: 0 };
    const gone = { id: "LAB-60", title: "Merged parent", subIssues: 2, done: 1 };
    const cards = [
      { id: "LAB-12", title: "No parent", holder: held("mac-m") },
      { id: "LAB-33", title: "Third", parent: vibe, place: 3, holder: held("mac-m") },
      { id: "LAB-30", title: "Vibe layout", holder: held("mac-m") },
      { id: "LAB-32", title: "Second, on b", parent: vibe, place: 2, holder: held("mac-b") },
      { id: "LAB-31", title: "First", parent: vibe, place: 1, holder: held("mac-m") },
      { id: "LAB-70", title: "Sub-parent", parent: vibe, place: 5, holder: held("mac-m") },
      { id: "LAB-71", title: "Under the sub-parent", parent: sub, place: 1, holder: held("mac-m") },
      { id: "LAB-50", title: "On b", holder: held("mac-b") },
      { id: "LAB-52", title: "Its parent on b", parent: onB, place: 2, holder: held("mac-m") },
      { id: "LAB-40", title: "Loose parent", holder: null },
      { id: "LAB-42", title: "Loose two", parent: loose, place: 2 },
      { id: "LAB-41", title: "Released one", parent: loose, place: 1, holder: held("mac-b", true) },
      { id: "LAB-43", title: "Its parent on no machine", parent: loose, place: 3, holder: held("mac-m") },
      { id: "LAB-61", title: "Its parent not open", parent: gone, place: 2, holder: held("mac-m") },
      { id: "LAB-62", title: "Its parent not open, loose", parent: gone, place: 1 },
      { id: "LAB-80", title: "All merged", children: { subIssues: 5, done: 5 }, holder: held("mac-m") },
      { id: "LAB-90", title: "All merged, loose", children: { subIssues: 5, done: 5 } },
    ];
    const kept = JSON.stringify(cards);
    console.log(show(machineRows(cards, "mac-m", row, head)));
    console.log("left as they were:", JSON.stringify(cards) === kept);') || { fail "$out"; return; }
  want='mac-m(this machine,10)
  LAB-80 head 5/5 merged
  LAB-70 head 0/1 merged
    1/1 LAB-71 of LAB-70 Sub-parent
  LAB-61 · 2/2 of LAB-60 Merged parent
  LAB-52 · 2/2 of LAB-50 On b
  LAB-43 · 3/3 of LAB-40 Loose parent
  LAB-30 head 1/5 merged
    1/5 LAB-31 of LAB-30 Vibe layout
    3/5 LAB-33 of LAB-30 Vibe layout
  LAB-12
mac-b(2)
  LAB-50 head 1/2 merged
  LAB-32 · 2/5 of LAB-30 Vibe layout
No machine(5)
  LAB-90 head 5/5 merged
  LAB-62 · 1/2 of LAB-60 Merged parent
  LAB-40 head 0/3 merged
    1/3 LAB-41 of LAB-40 Loose parent
    2/3 LAB-42 of LAB-40 Loose parent
left as they were: true'
  [ "$out" = "$want" ] || fail "machines.js did not draw each parent with its open sub-issues under it as it should. It gave:
$out
and not:
$want"
}

# A search in Machines keeps a sub-issue under its parent's row wherever it
# is drawn there with no search, as Linear does (search.js's narrowMachines):
#   - A search for a sub-issue under No machine shows its parent's row and
#     that parent's other sub-issues there, with only the match marked.
#   - A search for a card under No machine with no sub-issues shows that card
#     alone, and one for a parent's merged count shows its row with its
#     sub-issues, only the row marked.
#   - A search for a sub-issue under mac-m shows mac-m's whole group, as
#     a search for any card a machine holds does.
#   - A Dashboard note, the line for a space whose cards could not be listed,
#     is left out, even when a search names what it says.
#   - An empty search gives the rows back as they are, and so does one of
#     spaces alone; with no rows there are none.
#   - The rows given are left as they were.
case_card_list_search_keeps_a_sub_issue_under_its_parent_in_machines() {
  local out want
  out=$(machines_js '
    const ids = (rows) => rows.map((r) => (r.note ? "note" : r.machine ? `head:${r.title}` : r.loose ? "loose"
      : r.head ? `[${r.id}]` : r.id) + (r.hit ? "*" : "")).join(" ") || "none";
    const row = (k) => ({ id: k.id, title: k.title, parent: null, word: "Todo", time: null, tok: null });
    const head = (k) => ({ head: true, id: k.id, title: k.title, word: "no agent" });
    const held = (machine, released = false) => ({ machine, released, at: "2026-12-09T08:00:00.000Z", step: "build" });
    const vibe = { id: "LAB-30", title: "Vibe layout", subIssues: 3, done: 1 };
    const loose = { id: "LAB-40", title: "Loose parent", subIssues: 2, done: 0 };
    const rows = [{ note: "notes: space \x27notes\x27 has no Linear team", error: true }, ...machineRows([
      { id: "LAB-30", title: "Vibe layout", holder: held("mac-m") },
      { id: "LAB-31", title: "Brainstorm pane", parent: vibe, place: 1, holder: held("mac-m") },
      { id: "LAB-12", title: "Mine", holder: held("mac-m") },
      { id: "LAB-7", title: "On b", holder: held("mac-b") },
      { id: "LAB-40", title: "Loose parent" },
      { id: "LAB-41", title: "Toast", parent: loose, place: 1 },
      { id: "LAB-42", title: "Board keyboard nav", parent: loose, place: 2, holder: held("mac-b", true) },
      { id: "LAB-20", title: "Alone" },
    ], "mac-m", row, head)];
    const kept = JSON.stringify(rows);
    console.log("rows:", ids(rows));
    console.log("search:", ["keyboard", "alone", "0/2 merged", "brainstorm", "no linear team", "nothing like it"]
      .map((q) => ids(narrowMachines(rows, q))).join(" | "));
    console.log("empty:", ["", "   ", null, undefined].map((q) => JSON.stringify(narrowMachines(rows, q)) === kept).join(" "),
      JSON.stringify(narrowMachines(undefined, "x")));
    console.log("left as they were:", JSON.stringify(rows) === kept);') || { fail "$out"; return; }
  want='rows: note head:mac-m [LAB-30] LAB-31 LAB-12 head:mac-b LAB-7 loose [LAB-40] LAB-41 LAB-42 LAB-20
search: loose [LAB-40] LAB-41 LAB-42* | loose LAB-20* | loose [LAB-40]* LAB-41 LAB-42 | head:mac-m [LAB-30] LAB-31* LAB-12 | none | none
empty: true true true true []
left as they were: true'
  [ "$out" = "$want" ] || fail "search.js did not keep a sub-issue under its parent in Machines as it should. It gave:
$out
and not:
$want"
}

# The Machines side of the card list's toggle shows how many machines hold
# an open card, which machines.js's machineCount() counts as machineRows()
# makes their heads, so that the number is always as many heads as the view
# has:
#   - With the cards of case_card_list_lists_the_open_cards_by_machine, it
#     is 3: mac-m, mac-b and mac-c. The card mac-b released and the cards
#     with no holder are under No machine, which is not a machine.
#   - With cards no machine holds, and with no cards at all, it is 0.
#   - On the Dashboard, a machine that holds cards in two spaces counts
#     once: two spaces' cards that mac-a and mac-b each hold in both give 2,
#     not 4.
#   - The cards given are left as they were.
case_card_list_counts_the_machines_that_hold_cards() {
  local out want
  out=$(machines_js '
    const held = (machine, released = false) => ({ machine, released, at: "2026-12-09T08:00:00.000Z", step: "build" });
    const cards = [
      { id: "LAB-3", title: "Mine, low", holder: held("mac-m") },
      { id: "LAB-7", title: "On b", holder: held("mac-b") },
      { id: "LAB-12", title: "Mine, high", holder: held("mac-m") },
      { id: "LAB-9", title: "On c", holder: held("mac-c") },
      { id: "LAB-5", title: "Released by b", holder: held("mac-b", true) },
      { id: "LAB-10", title: "No holder", holder: null },
      { id: "LAB-2", title: "Never held" },
    ];
    const kept = JSON.stringify(cards);
    const heads = machineRows(cards, "mac-m", (k) => ({ id: k.id })).filter((r) => r.head).length;
    console.log("space:", machineCount(cards), "heads:", heads);
    console.log("no machine:", machineCount([
      { id: "LAB-5", holder: held("mac-b", true) }, { id: "LAB-10", holder: null }, { id: "LAB-2" }]));
    console.log("none:", machineCount([]), machineCount(undefined));
    console.log("dashboard:", machineCount([
      { space: "shop", id: "SHOP-2", holder: held("mac-a") },
      { space: "shop", id: "SHOP-6", holder: held("mac-b") },
      { space: "shop", id: "SHOP-4", holder: null },
      { space: "site", id: "WEB-7", holder: held("mac-a") },
      { space: "site", id: "WEB-9", holder: held("mac-b") },
    ]));
    console.log("left as they were:", JSON.stringify(cards) === kept);') || { fail "$out"; return; }
  want='space: 3 heads: 3
no machine: 0
none: 0 0
dashboard: 2
left as they were: true'
  [ "$out" = "$want" ] || fail "machines.js did not count the machines that hold an open card as it should. It gave:
$out
and not:
$want"
}

# fast_js <checks>: what node prints for the checks, run after fast.js as
# order_js runs them after order.js. Fails, saying why, when there is no
# node or no fast.js.
fast_js() {
  [ -n "$NODE" ] ||
    { echo "there is no node on the PATH the tests started with, and it takes one to run fast.js"; return 1; }
  [ -f "$CARD_LIST/fast.js" ] || { echo "there is no herdr/mods/card-list/fast.js"; return 1; }
  { cat "$CARD_LIST/fast.js"; printf '\n%s\n' "$1"; } | "$NODE" --input-type=module 2>&1
}

# The row of a card on this machine's test fast track has the mark `fast
# track`, which fast.js gives it from what `ocnus tests fast --json` prints,
# and imports nothing, so node runs it here:
#   - fastOf() gives the cards on it, in upper case, and whether test runs
#     share, which they do unless the setting is queue. It gives null for
#     what has no list of cards: an old ocnus's usage text, what is not JSON
#     and a fast that is not a list.
#   - markFast() marks the row of every card on the list, whatever the case
#     of its ID, in Agents, in Linear, a parent's row too, in Machines and on
#     the Dashboard. A machine's head, No machine, No parent card and a line
#     about a space are never marked, nor is a card not on the list: each
#     such row is the one given.
#   - With no list, or an empty one, every row is the one given, and the rows
#     given are left as they were.
case_card_list_marks_the_cards_on_the_fast_track() {
  local out want
  out=$(fast_js '
    const fast = fastOf(JSON.parse("{\"file\":\"/s.json\",\"tests\":\"queue\",\"fast\":[\"lab-5\",\"ABC-14\",\"ABC-30\",\"SHOP-2\"]}"));
    console.log("fast:", JSON.stringify(fast));
    console.log("share:", JSON.stringify(fastOf({ tests: "share", fast: [] })), JSON.stringify(fastOf({ fast: ["X-1"] })));
    console.log("none:", ["usage: ocnus tests fast", "{", "{\"fast\":\"ABC-1\"}", "{\"tests\":\"queue\"}", "null", "[]"]
      .map((t) => { let got; try { got = JSON.parse(t); } catch { got = null; } return String(fastOf(got)); }).join(" "));
    const views = {
      agents: [{ id: "ABC-9", depth: 0 }, { id: "Abc-14", depth: 1 }, { id: "LAB-5", depth: 0 }],
      linear: [
        { head: true, id: "ABC-30", title: "Vibe", word: "no agent", merged: "0/2 merged" },
        { id: "ABC-15", place: "1/2" }, { id: "ABC-14", place: "2/2" },
        { loose: true, text: "No parent card" }, { id: "ABC-20" },
      ],
      machines: [
        { head: true, machine: "mac-a", title: "mac-a", word: "this machine", count: 1 }, { id: "ABC-14" },
        { loose: true, title: "No machine", count: 2 }, { id: "ABC-20" }, { id: "LAB-5" },
      ],
      dashboard: [
        { note: "notes: no team", error: true }, { head: true, machine: "SHOP-2", title: "SHOP-2", count: 1 },
        { space: "shop", id: "SHOP-2" }, { space: "site", id: "WEB-7" },
      ],
    };
    const kept = JSON.stringify(views);
    const name = (r) => (r.machine ? "head:" + r.machine : r.loose ? "loose" : r.note ? "note" : r.id);
    for (const [view, rows] of Object.entries(views)) {
      const got = markFast(rows, fast);
      const same = got.every((r, i) => r.fast !== undefined || JSON.stringify(r) === JSON.stringify(rows[i]));
      console.log(view + ":", got.map((r) => name(r) + (r.fast ? "=" + r.fast : "")).join(" "), "others the same:", same,
        "length:", got.length === rows.length);
    }
    console.log("no list:", [null, undefined, { cards: [], share: false }].map((f) => Object.values(views)
      .every((rows) => JSON.stringify(markFast(rows, f)) === JSON.stringify(rows))).join(" "),
      JSON.stringify(markFast(undefined, fast)));
    console.log("left as they were:", JSON.stringify(views) === kept);') || { fail "$out"; return; }
  want='fast: {"cards":["LAB-5","ABC-14","ABC-30","SHOP-2"],"share":false}
share: {"cards":[],"share":true} {"cards":["X-1"],"share":true}
none: null null null null null null
agents: ABC-9 Abc-14=fast track LAB-5=fast track others the same: true length: true
linear: ABC-30=fast track ABC-15 ABC-14=fast track loose ABC-20 others the same: true length: true
machines: head:mac-a ABC-14=fast track loose ABC-20 LAB-5=fast track others the same: true length: true
dashboard: note head:SHOP-2 SHOP-2=fast track WEB-7 others the same: true length: true
no list: true true true []
left as they were: true'
  [ "$out" = "$want" ] || fail "fast.js did not mark the rows of the cards on the fast track as it should. It gave:
$out
and not:
$want"
}

# The mark's tooltip, which fast.js writes, says what the fast track does
# for the card, a run in its task that names areas skipping the queue, and
# ends with the command that takes that card off it, with its own ID:
#   - On the row of a card another machine holds and has not released, it
#     says the list is this machine's, so that it does not say whether that
#     machine, which it names, has the card on its fast track. A card a
#     machine has released, and one no machine holds, has no such words.
#   - While test runs share, the mark is dimmed, and its tooltip says the
#     fast track changes nothing until `ocnus tests queue`. With queue, it is
#     not dimmed, and says nothing of it.
case_card_list_says_what_a_fast_track_mark_means() {
  local out want
  out=$(fast_js '
    const rows = [
      { id: "ABC-14" },
      { id: "ABC-27", pick: { machine: "mac-b", released: false, at: "x" } },
      { id: "ABC-26", pick: { machine: "mac-b", released: true, at: "x" } },
    ];
    for (const tests of ["queue", "share"]) {
      for (const r of markFast(rows, fastOf({ tests, fast: ["ABC-14", "ABC-27", "ABC-26"] }))) {
        const tip = r.fastTip;
        console.log(tests, r.id, "dim=" + r.fastDim,
          "areas=" + tip.includes("a test run in its task that names areas skips the queue"),
          "off=" + tip.endsWith("Take it off with: ocnus tests fast " + r.id + " off"),
          "mine=" + tip.includes("The list is this machine\x27s, so this does not say whether mac-b, which holds " + r.id
            + ", has it on its fast track."),
          "queue=" + tip.includes("the fast track changes nothing until: ocnus tests queue"));
      }
    }') || { fail "$out"; return; }
  want='queue ABC-14 dim=false areas=true off=true mine=false queue=false
queue ABC-27 dim=false areas=true off=true mine=true queue=false
queue ABC-26 dim=false areas=true off=true mine=false queue=false
share ABC-14 dim=true areas=true off=true mine=false queue=true
share ABC-27 dim=true areas=true off=true mine=true queue=true
share ABC-26 dim=true areas=true off=true mine=false queue=true'
  [ "$out" = "$want" ] || fail "fast.js did not say what a fast-track mark means as it should. It gave:
$out
and not:
$want"
}

# The card list draws what `ocnus task ls <space> --json` and `ocnus task
# log <space> --json` give for the space that is showing, joined by card ID,
# and holds no rules of its own: outside the sample `herdr-app check` draws,
# it names no step but start, where a held card stands, no hand-off status,
# no agent state and no word, and reads no file. It runs ocnus, or the copy
# it is linked from, and nothing else. It starts on Agents, its rows in a
# scroll area; Agents lists the running cards in the order of need, then by
# ID, a card built on another running card under it, as order.js gives them
# (case_card_list_keeps_a_stack_together): main.js makes a row for each card
# order.js gives, so the toggle still counts every running card, starts a
# row further in by its depth alone, and notes the card it is built on, as
# `on ABC-9`, from the row's on alone. Only order.js reads a card's below,
# and it imports nothing; the mod runs no stack command for it. The card
# list looks every 2 seconds, reads the log again every 6 and at once when
# Herdr's tabs in the space have changed, the cards every 60 and for another
# space, and nothing while the window is hidden. Only a running or parked
# card's row has a click, which sets the shared value ocnus.open, and the
# selected row is the one that value names. A parked card's row, which the
# log gives parked, runs `task resume` for its card first, in resumeAgent()
# alone, one card at a time, with --no-focus on the Dashboard and no
# fallback, and sets ocnus.open only once it has exited 0, with a
# notification in ocnus's words when it fails. It runs task new only in
# start(), one card at a time, saying Starting… and with a notification
# when it fails, and offers
# Start only for a card of a status of type triage or backlog that is not
# held and that task ls's waits does not say is approved, so that a card a
# team's map keeps in Backlog once it is approved has none: a held card is
# Held, with what it waits on and no Start, whatever its status, its steps
# at start once it is approved and none reached before. It offers
# Close only on a row of Agents whose card the log says can be closed, runs
# task close --detach only in closeCard(), one card at a time, with a
# notification in ocnus's words when it fails, and once more when a close
# that waited in herdr-core has ended with the card still to close; the
# button reads Closing…, with no click, while the command runs or while the
# log says a close waits for the card. It has a line
# for a space that is not an ocnus space, an ocnus too old, no card running
# and no open card, and when task ls fails, Linear shows what it said and
# Agents still draws. Each mark has the colour the Step counts section gives
# it. In Linear, a slice's row, running or not, has its stack's line from
# task ls's stack field under its title: the slice it is built on, whether
# its pull request is in a stack on GitHub, a change on its way up, and, in
# green, that it can be merged now. The sample holds every word and mark,
# the rows the README names, a stack of three, a card built on one that is
# not running, a parked card and a stack in Linear.
# While the Dashboard shows, which it tells by the folder `space ls --json`
# gives under the key dashboard, it reads `task ls --all --json` and `task
# log --all --json`, on the same timers, and at once when Herdr's tabs in
# any space have changed. It runs shape() for each space, with that space's
# own part, so that a space's error is its Linear line alone, and draws each
# space's rows under its name with the space's own name for Start, Close and
# the click, and with no row drawn selected. Start runs task new with
# --no-focus there, so that Herdr keeps showing the Dashboard. The toggle's
# counts for Agents and Linear are the sums, and Machines counts each machine
# once. Its sample, which `herdr-app check` draws, has the
# Dashboard with two spaces and one whose cards could not be listed.
#
# A click on a running card's row, or on a running parent's, runs
# openAgent(), as a parked card's does once its resume has exited 0, which
# sets ocnus.open first and then, only while the
# Dashboard shows, shows the card's space as the Ocnus spaces panel's pick()
# shows a space: the commands show.js gives for the Herdr space at the
# space's folder, or, when Herdr has none, `ocnus space open` and, once it
# has answered with no error, those opened() gives, after DRAWN_MS, with a
# notification in ocnus's words when it fails. The mod imports both from its
# own copy of show.js. It runs Herdr's commands in runAll() alone, each
# list in order with nothing awaited between two, and names no command that
# selects a space or hides a block: those are show.js's. Nothing else sets
# ocnus.open or shows a space, so Start and Close stay on the Dashboard.
#
# Where each view's description was, a search box has it as its placeholder:
# init() makes a box for each view before checking() returns, and an empty
# search, which search() alone sets, putting it in both boxes, so that it
# stays when the other view shows. Escape round the box, and the × drawn
# only while there is a search, empty it. render() narrows what shown()
# gives each time it draws, with searched(), which runs search.js on each
# view's rows, or each space's on the Dashboard, leaving out a space with
# none, gives the line NO_MATCH when no card is left, and leaves the counts.
# A sub-issue's row in Linear has its parent's ID and title for the search
# to find, and row() and head() draw a row that matches with a border in the
# accent colour. Its sample has the views and the Dashboard searched.
case_card_list_mod_asks_ocnus() {
  local f=$CARD_LIST/main.js code sample part runner rest runs want order from
  [ -f "$f" ] || { fail "there is no herdr/mods/card-list/main.js"; return; }
  [ -f "$CARD_LIST/order.js" ] || { fail "there is no herdr/mods/card-list/order.js"; return; }
  jq -e '.place == "none" and .title == "Card list"' "$ROOT/herdr/mods/card-list/mod.json" >/dev/null 2>&1 ||
    fail "herdr/mods/card-list/mod.json is not titled Card list and placed by the layouts alone"
  for want in '["space", "ls", "--json"]' '["task", "ls", space, "--json"]' '["task", "log", space, "--json"]' \
    '["task", "ls", "--all", "--json"]' '["task", "log", "--all", "--json"]' 'got.dashboard?.folder === folder' \
    'const LINKED_AT = "/herdr/mods/card-list";' '${appHome()}/mods/card-list' 'cx.timer.every(LOOK_MS, ' \
    'const OPEN = "ocnus.open";' 'const HELD_AT = "start";' 'const NOT_STARTED = new Set(["triage", "backlog"]);' \
    'stuck: t.ansi1' '"needs-human": t.ansi3' 'ready: t.ansi2' 'working: t.ansi4' \
    'const NOT_A_SPACE = "The shown space is not an ocnus space.";' \
    'const OLD_CLI = "This ocnus is too old for the card list. Run: ocnus update";' \
    'const NONE_RUNNING = "No card is running.";' 'const NONE_OPEN = "No open card.";' \
    '"No parent card"' '"no agent"' '"Not started"' '"Held"' '`waits on ${' ' merged`' ' tok`' \
    'Number(t.total) > 0' 'c.agent?.for ?? c.for'; do
    grep -qF -- "$want" "$f" || fail "main.js does not have: $want"
  done
  # The line about a card's parent is machines.js's, which Agents' rows and
  # Machines' share.
  grep -qF '"no parent card"' "$CARD_LIST/machines.js" || fail "machines.js does not have: \"no parent card\""
  grep -qE '^const LOOK_MS = 2000;' "$f" || fail "main.js does not look every 2 seconds"
  grep -qE '^const LOG_MS = 6000;' "$f" || fail "main.js does not read the log again every 6 seconds"
  grep -qE '^const CARDS_MS = 60000;' "$f" || fail "main.js does not read the cards again every 60 seconds"
  # Its code, without comments or the sample `herdr-app check` draws.
  code=$(awk '/^const (SAMPLE[A-Z_]*|sampleCard) = /{ skip = 1 } !skip && !/^ *\/\//{ print } skip && /;$/{ skip = 0 }' "$f")
  # A notification's level is "error", which is no agent's state.
  for want in '"define"' '"plan"' '"breakdown"' '"build"' '"review"' '"pr"' '"merged"' '"setup"' '"done"' \
    '"failed"' '"answered"' '"blocked"' '"stopped"' '"not running"' '"unwatched"' '"conflict"' \
    '"closed"' '"permission"' '"Stuck"' '"Permission"' '"Approve?"' '"Asking"' '"Merge?"' '"Working"' \
    '.state' '.next' '.kind' '.ready' 'ocnus.db' readTextFile writeTextFile watchFolder localStorage; do
    case $code in *"$want"*) fail "main.js names $want outside its sample: that is ocnus's to say" ;; esac
  done
  # It starts on Agents, kept in the instance, and its rows scroll.
  case $(mod_method "$code" 'init(') in *'this.view = "agents";'*) ;; *) fail "init() does not start on Agents" ;; esac
  grep -qF 'v_flex().id("card-list-rows").flex_1().min_h(0).px(10).pb(10).overflow_y_scrollbar()' "$f" ||
    fail "main.js does not put the rows in a scroll area"
  # Agents: the running cards, in the order of need, then by ID, as order.js
  # gives them, which alone reads the card each is built on, and imports
  # nothing. main.js makes a row for each card it gives, and drops none.
  order=$(grep -v '^ *//' "$CARD_LIST/order.js")
  part=$(printf '%s\n' "$order" | awk '/^export function agentOrder\(/{ on = 1 } on { print } on && /^}$/{ exit }')
  for want in '(c?.running === true || c?.parked === true)' \
    '.sort((a, b) => (a.need ?? 9) - (b.need ?? 9) || idOrder(a.card, b.card))' 'c.below'; do
    case $part in *"$want"*) ;; *) fail "order.js's agentOrder() does not have: $want" ;; esac
  done
  ! grep -qE '^import |require\(|process\.' <<< "$order" ||
    fail "order.js imports something, or reads the process it runs in, so node cannot run it as Herdr does"
  from=$(grep -v '^ *//' "$f" | sed -n 's/^import .* from "\(.*\)";$/\1/p' | LC_ALL=C sort | tr '\n' ' ')
  [ "$from" = './fast.js ./machines.js ./order.js ./search.js ./show.js gpui-base gpui-kit herdr ' ] ||
    fail "main.js imports from something other than Herdr's modules, fast.js, machines.js, order.js, search.js and show.js: $from"
  [ -f "$CARD_LIST/fast.js" ] && ! grep -qE '^import |require\(|process\.' <<<"$(grep -v '^ *//' "$CARD_LIST/fast.js")" ||
    fail "there is no fast.js, or it imports something or reads the process it runs in, so node cannot run it as Herdr does"
  [ -f "$CARD_LIST/search.js" ] && ! grep -qE '^import |require\(|process\.' <<<"$(grep -v '^ *//' "$CARD_LIST/search.js")" ||
    fail "there is no search.js, or it imports something or reads the process it runs in, so node cannot run it as Herdr does"
  [ -f "$CARD_LIST/machines.js" ] && ! grep -qE '^import |require\(|process\.' <<<"$(grep -v '^ *//' "$CARD_LIST/machines.js")" ||
    fail "there is no machines.js, or it imports something or reads the process it runs in, so node cannot run it as Herdr does"
  # The log's below, the card a running card is built on, is order.js's to
  # read. stackLine() reads another: the below of the stack that task ls
  # gives a card, which a slice's row in Linear names.
  part=$(printf '%s\n' "$code" | awk '/^function stackLine\(/{ skip = 1 } !skip { print } skip && /^}$/{ skip = 0 }')
  case $part in *below*) fail "main.js reads a card's below itself, which is order.js's to read: $(printf '%s\n' "$part" | grep -F below)" ;; esac
  case "$code$order" in *'"stack"'*) fail "the card list runs a stack command: the card each is built on is task log's to give" ;; esac
  part=$(printf '%s\n' "$code" | awk '/^function agentRows\(/{ on = 1 } on { print } on && /^}$/{ exit }')
  for want in 'return agentOrder(log.cards).map(({ c, depth, on }) => ({' \
    '...runningRow(c, listed.get(c.card.toUpperCase()) ?? null, log.steps, true),' 'depth, on }));'; do
    case $part in *"$want"*) ;; *) fail "agentRows() does not have: $want" ;; esac
  done
  case $part in *'.filter('* | *'.slice('*) fail "agentRows() drops a card that order.js gives: $part" ;; esac
  case $(printf '%s\n' "$code" | awk '/^function shape\(/{ on = 1 } on { print } on && /^}$/{ exit }') in
    *'counts.agents = rows.length;'*) ;;
    *) fail "shape() does not count every row of Agents on the toggle" ;;
  esac
  # A row starts further in by its depth alone, and the line under its title
  # starts with the label of a card whose agent can't be read, from the log's
  # unread alone, or the label the log gives the card, as for a Delegating
  # card, from the log's label alone, then the mark of a card whose agent is
  # out of date, naming the command that starts it afresh, from the log's
  # outdated alone, then the pull requests a Waiting card waits on, from the
  # log's waits alone, then the card it is built on, from its on alone.
  grep -qE '^const STACK_PX = 20;' "$f" || fail "main.js does not start a row 20px further in for each level of its depth"
  part=$(printf '%s\n' "$code" | awk '/^function runningRow\(/{ on = 1 } on { print } on && /^}$/{ exit }')
  case $part in
    *'waiting: typeof c.waits === "string" && c.waits ? `waiting on ${c.waits}` : null,'*) ;;
    *) fail "runningRow() does not name the pull requests a card waits on from the log's waits: $part" ;;
  esac
  part=$(mod_method "$code" 'row(r, key, space, open, starting, wide, t)')
  for want in '.when(r.depth > 0, (el) => el.pl(10 + STACK_PX * r.depth))' \
    'const under = [r.unread, r.label, r.outdated ? `out of date: ocnus task restart ${space} ${r.id}` : null, r.waiting ?? null,' \
    'r.on ? `on ${r.on}` : null, r.parent].filter(Boolean).join(" · ");' \
    '.when(under !== "", (el) => el.child(div().truncate().text_size(11).text_color(t.dim).child(under)))'; do
    case $part in *"$want"*) ;; *) fail "row() does not have: $want" ;; esac
  done
  [ "$(printf '%s\n' "$code" | grep -cF 'c.outdated === true')" = 1 ] &&
    grep -qF 'parent: withParent && k ? parentLine(k) : null, outdated: c.outdated === true,' <<< "$code" &&
    [ "$(printf '%s\n' "$code" | grep -cF 'out of date')" = 1 ] ||
    fail "main.js marks a row out of date other than in runningRow() from the log's outdated: $(printf '%s\n' "$code" | grep -F -e outdated -e 'out of date')"
  # The label of an agent that can't be read starts that line, from the log's
  # unread alone.
  [ "$(printf '%s\n' "$code" | grep -cF 'c.unread')" = 1 ] &&
    grep -qF '    unread: typeof c.unread === "string" ? c.unread : null,' <<< "$code" ||
    fail "main.js gives a row the label of an agent that can't be read other than in runningRow() from the log's unread: $(printf '%s\n' "$code" | grep -F unread)"
  [ "$(printf '%s\n' "$code" | grep -cF 'c.label')" = 1 ] &&
    grep -qF 'label: typeof c.label === "string" && c.label ? c.label : null,' <<< "$code" &&
    [ "$(printf '%s\n' "$code" | grep -cF 'r.label')" = 1 ] ||
    fail "main.js puts a label under a row's title other than in runningRow() from the log's label: $(printf '%s\n' "$code" | grep -F label)"
  [ "$(printf '%s\n' "$code" | grep -cF '.pl(')" = 1 ] && [ "$(printf '%s\n' "$code" | grep -cF 'STACK_PX')" = 2 ] ||
    fail "main.js starts a row further in other than by its depth: $(printf '%s\n' "$code" | grep -F -e '.pl(' -e STACK_PX)"
  [ "$(printf '%s\n' "$code" | grep -cF '`on ${')" = 1 ] ||
    fail "main.js notes the card a row's card is built on other than from the row's on: $(printf '%s\n' "$code" | grep -F '`on ${')"
  # When it reads, and that it reads nothing while the window is hidden.
  part=$(mod_method "$code" 'look(cx)')
  for want in 'window()?.visible === false' 'shownFolder() !== this.folder' 'Date.now() - this.cardsAt >= every' \
    'this.readCards(cx)' 'this.lookLog(cx)'; do
    case $part in *"$want"*) ;; *) fail "look() does not have: $want" ;; esac
  done
  part=$(mod_method "$code" 'lookLog(cx)')
  for want in 'herdrSees(found.dashboard ? found.dashboard.map((s) => s.folder) : [folder])' 'seen === this.seen' \
    'Date.now() - this.logAt < LOG_MS' 'const space = found.dashboard ? null : found.space;' \
    'if (log.parts) for (const p of log.parts) this.closeEnded(p.space, p, at, cx);'; do
    case $part in *"$want"*) ;; *) fail "lookLog() does not have: $want" ;; esac
  done
  # The fast track: read on each look, one read at a time, with the fallback
  # of the other reads, and none when it fails, then marked on what shown()
  # gives, a space's or the Dashboard's, and drawn after a row's title and a
  # parent's, dimmed while test runs share.
  case $(mod_method "$code" 'look(cx)') in *'this.readFast(cx);'*) ;; *) fail "look() does not read the fast track" ;; esac
  part=$(mod_method "$code" 'readFast(cx)')
  for want in 'if (this.fastBusy) return;' 'await this.ocnus(["tests", "fast", "--json"], { fallback: true });' \
    'fast = r.code === 0 ? fastOf(parse(r.stdout)) : null;' 'fast = null;' 'this.fast = fast;' 'this.redraw(cx);'; do
    case $part in *"$want"*) ;; *) fail "readFast() does not have: $want" ;; esac
  done
  part=$(mod_method "$code" 'shown()')
  for want in 'return marked(board(this.found.dashboard, this.got, log), this.fast);' \
    'return marked(shape(folder, mine ? this.found : null, mine ? this.got : null, log), this.fast);'; do
    case $part in *"$want"*) ;; *) fail "shown() does not mark the fast track on: $want" ;; esac
  done
  part=$(printf '%s\n' "$code" | awk '/^function marked\(/{ on = 1 } on { print } on && /^}$/{ exit }')
  for want in 'rows: markFast(v.rows, fast)' 'rows: markFast(p.rows, fast)'; do
    case $part in *"$want"*) ;; *) fail "marked() does not have: $want" ;; esac
  done
  for want in 'row(r, key, space, open, starting, wide, t)' 'head(r, key, space, open, t)'; do
    case $(mod_method "$code" "$want") in *'.when(Boolean(r.fast), (el) => el.child(this.fastMark(key, r, t)))'*) ;;
      *) fail "${want%%(*}() does not draw the fast track's mark after its title" ;;
    esac
  done
  part=$(mod_method "$code" 'fastMark(key, r, t)')
  for want in '.id(`${key}-fast`)' '.tooltip(r.fastTip)' '.when(Boolean(r.fastDim), (el) => el.opacity(0.45))' '.child(r.fast)'; do
    case $part in *"$want"*) ;; *) fail "fastMark() does not have: $want" ;; esac
  done
  part=$(mod_method "$code" 'readCards(cx)')
  case $part in *'found.dashboard ? await this.readList(null)'*) ;; *) fail "readCards() does not read every space's cards on the Dashboard" ;; esac
  # Only a running or parked card's row has a click, and it opens the card's
  # agent, on the Dashboard too: a parked card's once `task resume` has
  # resumed it.
  [ "$(printf '%s\n' "$code" | grep -cxF '      .when(r.opens, (el) => el.on_click((_e, cx) => this.openRow(space, r, cx)))')" = 2 ] &&
    [ "$(printf '%s\n' "$code" | grep -cF 'this.openRow(')" = 2 ] ||
    fail "main.js does not open a card from its row and its parent's row alone: $(printf '%s\n' "$code" | grep -F 'openRow(')"
  part=$(mod_method "$code" 'openRow(space, r, cx)')
  [ "$(tr -d ' \n' <<<"$part")" = 'openRow(space,r,cx){if(r.resumes)this.resumeAgent(space,r.id,cx);elsethis.openAgent(space,r.id,cx);}' ] ||
    fail "openRow() does not resume a parked card's row and open any other's: $part"
  [ "$(printf '%s\n' "$code" | grep -cF 'this.openAgent(')" = 2 ] && [ "$(printf '%s\n' "$code" | grep -cF 'this.resumeAgent(')" = 1 ] ||
    fail "main.js opens a card other than from openRow() and resumeAgent(): $(printf '%s\n' "$code" | grep -F -e 'openAgent(' -e 'resumeAgent(')"
  # A row resumes its card only when the log gives it parked.
  [ "$(printf '%s\n' "$code" | grep -cF 'resumes:')" = 2 ] &&
    grep -qF 'opens: true, resumes: c.parked === true,' <<<"$code" &&
    grep -qF 'resumes: c?.parked === true };' <<<"$code" ||
    fail "a row resumes its card other than when the log gives it parked: $(printf '%s\n' "$code" | grep -F 'resumes:')"
  # resumeAgent(): task resume, one card at a time, with --no-focus on the
  # Dashboard and no fallback, and ocnus.open set only once it has exited 0.
  part=$(mod_method "$code" 'resumeAgent(space, id, cx)')
  for want in 'if (this.resuming) return;' 'this.resuming = cardKey(space, id);' \
    'const stay = this.onDashboard() ? ["--no-focus"] : [];' \
    'const r = await this.ocnus(["task", "resume", space, id, ...stay], { timeout: RESUME_TIMEOUT_MS });' \
    'if (r.code !== 0) failed = said(r)' 'failed = `Could not run ocnus: ' 'this.resuming = null;' \
    'if (failed !== null) notify({ title: `Could not resume ${id}`, body: failed, level: "error" });' \
    'else this.openAgent(space, id, cx);' 'this.logAgain = true;'; do
    case $part in *"$want"*) ;; *) fail "resumeAgent() does not have: $want" ;; esac
  done
  case $part in *fallback*) fail "resumeAgent() runs task resume with a fallback: $part" ;; esac
  case $part in *'"task", "resume"'*'this.openAgent('*) ;; *) fail "resumeAgent() opens the agent before task resume has run: $part" ;; esac
  [ "$(printf '%s\n' "$code" | grep -cF '"resume"')" = 1 ] ||
    fail "main.js runs task resume other than in resumeAgent(): $(printf '%s\n' "$code" | grep -F '"resume"')"
  grep -qE '^const RESUME_TIMEOUT_MS = 60000;' "$f" || fail "resumeAgent() does not give task resume 60 seconds"
  part=$(mod_method "$code" 'parts(v, view, starting, t)')
  case $part in *'this.items(p.rows, view, p.space, null, starting, t)'*'this.line(p, t)'*) ;;
    *) fail "parts() does not draw each space's rows with its space and none selected, or its one line: $part" ;;
  esac
  [ "$(printf '%s\n' "$code" | grep -cE 'opens: (true|live|false)')" = 3 ] &&
    grep -qxF '  const live = c?.running === true || c?.parked === true;' <<<"$code" ||
    fail "a row opens other than when its card is running or parked: $(printf '%s\n' "$code" | grep -F -e 'opens:' -e 'const live')"
  grep -qF 'const opened = shared(OPEN);' "$f" || fail "main.js does not draw the selected row from shared(\"ocnus.open\")"
  # openAgent() sets ocnus.open, and then shows the card's space while the
  # Dashboard shows, and nothing else sets it or shows a space.
  part=$(mod_method "$code" 'openAgent(space, id, cx)')
  [ "$(tr -d ' \n' <<<"$part")" = 'openAgent(space,id,cx){constdashboard=this.onDashboard();setShared(OPEN,{space,card:id});if(dashboard)this.showSpace(space,cx);}' ] ||
    fail "openAgent() does not set ocnus.open and then, on the Dashboard alone, show the card's space: $part"
  [ "$(printf '%s\n' "$code" | grep -cF 'setShared(')" = 1 ] ||
    fail "main.js sets ocnus.open other than in openAgent(): $(printf '%s\n' "$code" | grep -F 'setShared(')"
  [ "$(printf '%s\n' "$code" | grep -cF 'this.showSpace(')" = 1 ] ||
    fail "main.js shows a space other than from openAgent(): $(printf '%s\n' "$code" | grep -F 'showSpace(')"
  dashboard_shows_a_space card-list opened
  # The space's folder is the one `space ls --json` gave for it on the
  # Dashboard.
  case $(mod_method "$code" 'showSpace(name, cx)') in
    *'const folder = this.found?.dashboard?.find((s) => s.name === name)?.folder ?? null;'*) ;;
    *) fail "showSpace() does not take the space's folder from what space ls gave on the Dashboard" ;;
  esac
  # Start: task new in start() alone, one card at a time, and only for a
  # card of a status not approved yet.
  part=$(mod_method "$code" 'start(space, id, cx)')
  for want in 'if (this.starting) return;' 'this.starting = cardKey(space, id);' \
    'const stay = this.onDashboard() ? ["--no-focus"] : [];' '["task", "new", space, id, ...stay]' 'notify({' 'this.starting = null;'; do
    case $part in *"$want"*) ;; *) fail "start() does not have: $want" ;; esac
  done
  [ "$(printf '%s\n' "$code" | grep -cF '"new"')" = 1 ] || fail "main.js runs task new other than in start()"
  [ "$(printf '%s\n' "$code" | grep -cF 'start: true')" = 1 ] &&
    grep -qF 'if (NOT_STARTED.has(k.status?.type) && k.waits !== true) {' <<<"$(grep -B1 -F 'start: true' <<<"$code")" ||
    fail "main.js offers Start for a card other than one whose status is of type triage or backlog and that is not approved"
  # In Linear, a held card is Held, with no Start, whatever its status: the
  # held row comes before Not started, and has no start. Its steps are at
  # HELD_AT once it is approved, which task ls's waits says, in a team with
  # a map too, and none are reached before, whatever its status: not its
  # status, which a team's map can put an unapproved card in or keep an
  # approved one out of.
  part=$(printf '%s\n' "$code" | awk '/^function linearRow\(/{ on = 1 } on { print } on && /^}$/{ exit }')
  case $part in
    *'if (k.held === true) {'*'if (NOT_STARTED.has(k.status?.type) && k.waits !== true) {'*) ;;
    *) fail "linearRow() does not give a held card its row before Not started: $part" ;;
  esac
  rest=$(printf '%s\n' "$part" | awk '/^  if \(k\.held === true\) \{$/{ on = 1 } on { print } on && /^  }$/{ exit }')
  for want in 'const approved = k.waits === true;' 'at: approved ? steps.indexOf(HELD_AT) : -1' \
    'tip: approved ? HELD_AT : ""' 'word: "Held"' '`waits on ${'; do
    case $rest in *"$want"*) ;; *) fail "linearRow()'s held row does not have: $want" ;; esac
  done
  case $rest in *'start:'*) fail "linearRow()'s held row has Start: $rest" ;; esac
  case $rest in *NOT_STARTED*) fail "linearRow()'s held row tells whether its card is approved by its status: $rest" ;; esac
  part=$(mod_method "$code" 'startButton(')
  case $part in *'"Starting…"'*) ;; *) fail "startButton() does not say Starting…" ;; esac
  # Pick up and Take: a card another machine has in Linear, as task ls's
  # holder and machine say, has one of them in Start's place, before Held,
  # whatever its status. task pickup runs in pickUp() alone, one card at a
  # time, with --no-focus on the Dashboard and --take for a card another
  # machine holds, and only from pickClick(), where Take's first click asks
  # and only a second within TAKE_MS takes the card.
  part=$(printf '%s\n' "$code" | awk '/^function linearRow\(/{ on = 1 } on { print } on && /^}$/{ exit }')
  case $part in
    *'if (h && typeof h.machine === "string" && h.machine !== me) return awayRow(row, h, steps);'*'if (k.held === true) {'*) ;;
    *) fail "linearRow() does not give a card another machine has its row before Held: $part" ;;
  esac
  part=$(mod_method "$code" 'pickUp(space, id, take, cx)')
  for want in 'if (this.picking) return;' 'this.picking = cardKey(space, id);' \
    'const stay = this.onDashboard() ? ["--no-focus"] : [];' '["task", "pickup", space, id, ...(take ? ["--take"] : []), ...stay]' \
    'if (r.code !== 0) failed = said(r)' 'notify({' 'this.picking = null;' 'this.logAgain = true;'; do
    case $part in *"$want"*) ;; *) fail "pickUp() does not have: $want" ;; esac
  done
  case $part in *fallback*) fail "pickUp() runs task pickup with a fallback: $part" ;; esac
  [ "$(printf '%s\n' "$code" | grep -cF '"pickup"')" = 1 ] && [ "$(printf '%s\n' "$code" | grep -cF '"--take"')" = 1 ] ||
    fail "main.js runs task pickup other than in pickUp(): $(printf '%s\n' "$code" | grep -F -e '"pickup"' -e '"--take"')"
  [ "$(printf '%s\n' "$code" | grep -cF 'this.pickUp(')" = 1 ] ||
    fail "main.js picks a card up other than from pickClick(): $(printf '%s\n' "$code" | grep -F 'pickUp(')"
  part=$(mod_method "$code" 'pickClick(space, r, cx)')
  for want in 'if (!r.pick.released && (this.taking !== key || Date.now() - this.takingAt >= TAKE_MS)) {' \
    'cx.timer.after(TAKE_MS, ' 'this.pickUp(space, r.id, !r.pick.released, cx);'; do
    case $part in *"$want"*) ;; *) fail "pickClick() does not have: $want" ;; esac
  done
  part=$(mod_method "$code" 'pickButton(')
  for want in '"Picking up…"' '"Taking…"' '"Pick up"' '`Take from ${p.machine}?`' '"Take"'; do
    case $part in *"$want"*) ;; *) fail "pickButton() does not have: $want" ;; esac
  done
  # Close: on a row of Agents alone, drawn only from the log's close, and
  # task close --detach in closeCard() alone, one card at a time, with a
  # notification in ocnus's words when it fails, and once more when a close
  # that waited in herdr-core has ended with the card still to close.
  part=$(printf '%s\n' "$code" | awk '/^function agentRows\(/{ on = 1 } on { print } on && /^}$/{ exit }')
  case $part in *'close: c.close === true, closing: c.closing === true'*) ;; *) fail "agentRows() does not take close and closing from the log" ;; esac
  [ "$(printf '%s\n' "$code" | grep -cF 'c.close === true')" = 1 ] ||
    fail "main.js offers Close other than from the log's close on a row of Agents: $(printf '%s\n' "$code" | grep -F 'c.close')"
  [ "$(printf '%s\n' "$code" | grep -cF 'this.closeButton(')" = 1 ] &&
    grep -qF '.when(r.close, ' <<<"$(grep -F 'this.closeButton(' <<<"$code")" ||
    fail "main.js draws Close other than on a row whose close is true: $(printf '%s\n' "$code" | grep -F 'closeButton(')"
  part=$(mod_method "$code" 'closeCard(space, id, cx')
  for want in 'if (this.closing) return;' '["task", "close", space, id, "--detach"]' 'notify({' 'said(r)' \
    'this.closing = null;' 'this.logAgain = true;'; do
    case $part in *"$want"*) ;; *) fail "closeCard() does not have: $want" ;; esac
  done
  [ "$(printf '%s\n' "$code" | grep -cF '"close"')" = 1 ] && [ "$(printf '%s\n' "$code" | grep -cF '"--detach"')" = 1 ] ||
    fail "main.js runs task close other than in closeCard(): $(printf '%s\n' "$code" | grep -F '"close"')"
  [ "$(printf '%s\n' "$code" | grep -cF 'this.closeCard(')" = 2 ] ||
    fail "main.js runs closeCard() other than from Close and once more after a close that waited: $(printf '%s\n' "$code" | grep -F 'closeCard(')"
  part=$(mod_method "$code" 'closeEnded(')
  for want in 'c?.closing === true' 'c?.close === true' 'this.closeCard(space, id, cx, true)'; do
    case $part in *"$want"*) ;; *) fail "closeEnded() does not have: $want" ;; esac
  done
  # Closing…, with no click, while the command runs, until a read of the
  # log after it shows how it ended, or while a close waits.
  part=$(mod_method "$code" 'closeButton(')
  for want in 'const busy = this.closing === cardKey(space, r.id) || r.closing || this.closes.has(cardKey(space, r.id));' '"Closing…"' \
    '.when(!busy && !waiting, (el) => el.cursor_pointer()' 'cx.stop_propagation();'; do
    case $part in *"$want"*) ;; *) fail "closeButton() does not have: $want" ;; esac
  done
  [ "$(printf '%s\n' "$part" | grep -cF 'on_click(')" = 1 ] &&
    grep -qF '.when(!busy && !waiting, ' <<<"$(grep -F 'on_click(' <<<"$part")" ||
    fail "closeButton() has a click other than when no close runs or waits: $(printf '%s\n' "$part" | grep -F 'on_click(')"
  # In Linear, each row has its stack's line, from task ls's stack field.
  part=$(printf '%s\n' "$code" | awk '/^function stackLine\(/{ on = 1 } on { print } on && /^}$/{ exit }')
  for want in 'const s = k?.stack;' '`built on ${s.below}`' 's.inGitHubStack === true' '"in a stack on GitHub"' \
    's.inGitHubStack === false' '"not in a stack on GitHub"' 's.changeComing === true' '"a change on its way up"' \
    's.canMerge === true' '"can be merged now"' 'mergeNow: s.canMerge === true'; do
    case $part in *"$want"*) ;; *) fail "stackLine() does not have: $want" ;; esac
  done
  part=$(printf '%s\n' "$code" | awk '/^function linearRow\(/{ on = 1 } on { print } on && /^}$/{ exit }')
  [ "$(printf '%s\n' "$part" | grep -cF '...stackLine(k)')" = 2 ] ||
    fail "linearRow() does not give both a running row and any other its stack's line"
  part=$(mod_method "$code" 'row(r, key, space, open, starting, wide, t)')
  case $part in
    *'.when(Boolean(r.stack), '*'.text_color(r.mergeNow ? t.ansi2 : t.dim).child(r.stack)'*) ;;
    *) fail "row() does not draw the stack's line under the title, green when it can be merged now" ;;
  esac
  # When task ls fails, Linear shows what it said, and Agents still draws.
  part=$(printf '%s\n' "$code" | awk '/^function shape\(/{ on = 1 } on { print } on && /^}$/{ exit }')
  for want in 'else if (got.error) linear = line(got.error, true);' 'const rows = agentRows(log, listed);'; do
    case $part in *"$want"*) ;; *) fail "shape() does not have: $want" ;; esac
  done
  # On the Dashboard: shape() for each space, with its own part of each
  # read, a space that task ls --all could not list keeping what it said,
  # and the counts summed.
  part=$(printf '%s\n' "$code" | awk '/^function board\(/{ on = 1 } on { print } on && /^}$/{ exit }')
  for want in 'listed.map((s) => ({ space: s.name, ...shape(s.folder, { space: s.name }, mine(got, s.name), mine(log, s.name)) }))' \
    'known.reduce((a, b) => a + b, 0)' '{ parts: each.map((s) => ({ space: s.space, ...s.linear })) }'; do
    case $part in *"$want"*) ;; *) fail "board() does not have: $want" ;; esac
  done
  grep -qF ': { space: String(p?.space ?? ""), error: p?.error || "ocnus task ls failed" }' "$f" ||
    fail "readList() does not keep what task ls --all says for a space it could not list"
  part=$(mod_method "$code" 'shown()')
  case $part in *'if (mine && this.found?.dashboard) return marked(board(this.found.dashboard, this.got, log), this.fast);'*) ;;
    *) fail "shown() does not draw the Dashboard with board()" ;;
  esac
  # It runs a command only in ocnus(): ocnus, through env, and readlink to
  # find the copy it is linked from, and nothing else.
  runner=$(printf '%s\n' "$code" | awk '/^  async ocnus\(args/{ on = 1 } on { print } on && /^  }/{ exit }')
  [ -n "$runner" ] || { fail "main.js has no ocnus(args)"; return; }
  rest=$(printf '%s\n' "$code" | awk '/^  async ocnus\(args/{ on = 1 } !on { print } on && /^  }/{ on = 0 }')
  case $rest in *'exec('*) fail "main.js runs a command outside ocnus(): $(printf '%s\n' "$rest" | grep -F 'exec(')" ;; esac
  runs=$(printf '%s\n' "$runner" | grep -o 'exec([^,]*' | grep -vx 'exec(ENV' | grep -vx 'exec("readlink"')
  [ -z "$runs" ] || fail "ocnus() runs something other than ocnus: $runs"
  # It runs ocnus through env, naming itself as the caller of the Linear
  # requests ocnus sends, or dashboard for a read of every space's cards,
  # which `linear usage` counts them under, and takes env's word that it
  # could not run ocnus as exec's own, to try the linked copy.
  for want in 'const ENV = "/usr/bin/env";' \
    'const CALLER = "card-list";' \
    'const DASHBOARD_CALLER = "dashboard";'; do
    grep -qF -- "$want" "$f" || fail "main.js does not have: $want"
  done
  for want in 'const caller = args[0] === "task" && args[1] === "ls" && args[2] === "--all" ? DASHBOARD_CALLER : CALLER;' \
    'const r = await exec(ENV, [`OCNUS_CALLER=${caller}`, cmd, ...args]' \
    'if ((r.code === 126 || r.code === 127) && r.stderr.startsWith("env: ")) throw new Error(r.stderr.trim());' \
    'return viaEnv(this.cmd);'; do
    case $runner in *"$want"*) ;; *) fail "ocnus() does not have: $want" ;; esac
  done
  # The sample: every word and mark, and the rows it is to have.
  sample=$(awk '/^const (SAMPLE[A-Z_]*|sampleCard) = /{ on = 1 } on { print } on && /;$/{ on = 0 }' "$f")
  for want in '"Working"' '"Stuck"' '"Permission"' '"Approve?"' '"Asking"' '"Merge?"' '"working"' '"stuck"' \
    '"needs-human"' '"ready"' 'running: false' 'held: true' 'waits: true' 'tokens: null' 'tokens: { total: 0' 'tokens: null, outdated: true' \
    'const SAMPLE_STARTING = ' 'const SAMPLE_TAKING = ' 'const SAMPLE_PICKS = ' 'machine: "mac-a",' \
    'sampleHolder("mac-b", true, ' 'sampleHolder("mac-b", false, ' 'sampleHolder("mac-c", false, ' 'sampleHolder("mac-a", false, ' \
    'type: "backlog"' 'type: "unstarted"' 'SAMPLE_OTHER' 'SAMPLE_LINES' 'children: { subIssues: 5, done: 5 }' \
    'close: true, closing: false' 'close: true, closing: true' 'const SAMPLE_BOARD = ' \
    'stack: { below: null, inGitHubStack: true, changeComing: false, canMerge: true }' \
    'stack: { below: "ABC-9", inGitHubStack: null, changeComing: true, canMerge: false }' \
    '{ space: "shop", machine: "mac-a", statuses: [' '{ space: "site", machine: "mac-a", statuses: [' \
    "{ space: \"notes\", error: \"space 'notes' has no Linear team"; do
    case $sample in *"$want"*) ;; *) fail "main.js's sample does not have: $want" ;; esac
  done
  # A stack of three running cards, ABC-17 on ABC-12 on ABC-9, and ABC-15,
  # built on ABC-19, which is not running.
  for want in '{ card: "ABC-9", stand: "pr", running: true, ' \
    '{ card: "ABC-12", stand: "build", running: true, below: "ABC-9", ' \
    '{ card: "ABC-17", stand: "build", running: true, below: "ABC-12", ' \
    '{ card: "ABC-15", stand: "review", running: true, below: "ABC-19", ' \
    '{ card: "ABC-19", stand: "pr", running: false, ' \
    '{ card: "ABC-23", stand: "review", running: false, parked: true, '; do
    case $sample in *"$want"*) ;; *) fail "main.js's sample does not have: $want" ;; esac
  done
  for want in '...this.parts(b.agents, "agents", SAMPLE_STARTING, t),' '...this.parts(b.linear, "linear", SAMPLE_STARTING, t),'; do
    grep -qF -- "$want" "$f" || fail "the check does not draw the Dashboard's sample: $want"
  done
  # The fast track's mark in every view of the sample and the Dashboard's,
  # on a running card, one mac-b holds, a running parent and SHOP-2, and
  # dimmed in Linear with test runs shared.
  case $sample in *'const SAMPLE_FAST = { cards: ["ABC-14", "ABC-27", "ABC-30", "SHOP-2"], share: false };'*) ;;
    *) fail "main.js's sample has no SAMPLE_FAST with a running card, one mac-b holds, a running parent and SHOP-2" ;;
  esac
  for want in 'const s = marked(shape("sample", { space: "sample" }, SAMPLE_CARDS, SAMPLE_LOG), SAMPLE_FAST);' \
    'const b = marked(board(SAMPLE_BOARD, SAMPLE_ALL_CARDS, SAMPLE_ALL_LOG), SAMPLE_FAST);' \
    '{ ...SAMPLE_FAST, share: true });' '...this.items(shared.linear.rows, "linear", "shared", SAMPLE_OPEN, SAMPLE_STARTING, t),'; do
    grep -qF -- "$want" "$f" || fail "the check does not draw the fast track's mark: $want"
  done
  # The search: a box for each view, with what it lists as its placeholder,
  # in place of that text, sharing one search, empty as Herdr starts, which
  # search() puts in both boxes.
  part=$(mod_method "$code" 'init(')
  for want in 'this.query = "";' 'for (const name of Object.keys(VIEWS)) {' \
    'const box = InputState.new({ placeholder: VIEWS[name] });' 'box.on("change", (_e, cx) => this.search(box.value(), cx));' \
    'this.handle = cx.focus_handle();'; do
    case $part in *"$want"*) ;; *) fail "init() does not have: $want" ;; esac
  done
  case $part in *'this.query = "";'*'if (checking()) return;'*) ;; *) fail "init() does not make the search before checking() returns" ;; esac
  part=$(mod_method "$code" 'search(text, cx)')
  for want in 'this.query = text;' 'for (const box of Object.values(this.boxes)) if (box.value() !== text) box.set_value(text);' \
    'cx.notify();'; do
    case $part in *"$want"*) ;; *) fail "search() does not have: $want" ;; esac
  done
  [ "$(printf '%s\n' "$code" | grep -cF 'this.query = ')" = 2 ] ||
    fail "main.js sets the search other than in init() and search(): $(printf '%s\n' "$code" | grep -F 'this.query = ')"
  # Escape round the box and its ×, drawn only while there is a search, both
  # empty it.
  part=$(mod_method "$code" 'header(view, counts, query, t)')
  for want in '.track_focus(this.handle)' 'if (e.key !== "escape" || this.query === "") return;' 'this.search("", cx);' \
    '.child(Input.new(this.boxes[view])' '.when(query !== "", (el) => el.child(div().id("card-list-clear")' \
    '.on_click((_e, cx) => this.search("", cx))' '.child("×")'; do
    case $part in *"$want"*) ;; *) fail "header() does not have: $want" ;; esac
  done
  case $part in *'VIEWS[view]'*) fail "header() still draws what the view lists as text, not as the search box's placeholder" ;; esac
  # The list narrows what shown() gives each time it is drawn, so the
  # search holds as the list updates, and the toggle's counts stay.
  part=$(mod_method "$code" 'render()')
  case $part in *'const s = searched(this.shown(), this.query);'*'.child(this.header(this.view, s.counts, this.query, t))'*) ;;
    *) fail "render() does not narrow what shown() gives to the search" ;;
  esac
  grep -qxF 'const NO_MATCH = "No card matches the search.";' "$f" || fail "main.js has no line for a search no card matches"
  part=$(printf '%s\n' "$code" | awk '/^function searched\(/{ on = 1 } on { print } on && /^}$/{ exit }')
  for want in 'const narrow = { agents: narrowAgents, linear: narrowLinear, machines: narrowMachines };' \
    'for (const name of Object.keys(narrow)) {' \
    'out[name] = rows.length ? { rows } : { line: NO_MATCH, error: false };' '.filter((p) => p.rows.length);' \
    'out[name] = parts.length ? { parts } : { line: NO_MATCH, error: false };'; do
    case $part in *"$want"*) ;; *) fail "searched() does not have: $want" ;; esac
  done
  case $part in *counts*) fail "searched() changes the toggle's counts: $part" ;; esac
  part=$(printf '%s\n' "$code" | awk '/^function linearRows\(/{ on = 1 } on { print } on && /^}$/{ exit }')
  case $part in *'const of = `${g.parent.id} ${g.parent.title ?? ""}`.trim();'*', of });'*) ;;
    *) fail "linearRows() does not give a sub-issue's row its parent's ID and title, for the search" ;;
  esac
  case $part in *'rows.push({ loose: true, text: "No parent card" });'*) ;;
    *) fail "linearRows() does not give its line for the cards with no parent its text" ;;
  esac
  case $part in *'rows.push(parentRow(g.parent, logged.get(id) ?? null));'*) ;;
    *) fail "linearRows() does not draw a parent's row with parentRow(), as Machines does" ;;
  esac
  # Machines: a third view, on the toggle with its count of the machines that
  # hold an open card, as machines.js counts them
  # (case_card_list_counts_the_machines_that_hold_cards), known only when the
  # cards were read, as Linear's count is, whose rows machines.js puts under
  # the machine that holds each card
  # (case_card_list_lists_the_open_cards_by_machine), each drawn as Linear
  # draws it. On the Dashboard it is one list of every space's cards, each row
  # with its space, drawn before its ID, and acting in that space, and its
  # count is no sum: machineCount() counts every listed space's cards at
  # once, so that a machine counts once, and it stays null when no space's
  # count is known. Agents and Linear are the sums of the spaces' counts.
  # Machines has rows only where Linear has them, so No machine, which
  # machines.js gives whenever a card is listed, never shows where one line
  # stands in place of the rows. No machine, a loose row with a count, is
  # drawn as a machine's row is, with its count in brackets after its name,
  # and Linear's No parent card, which has none, as the dim line it was. A
  # parent card's row is the one Linear draws a parent's with (parentRow),
  # with its space on the Dashboard, which head() draws before its ID, and
  # which items() keys it and acts in, as it does a card's row
  # (case_card_list_draws_a_machines_sub_issues_under_their_parent).
  grep -qF 'machines: "every open card · by machine"' "$f" || fail "VIEWS has no Machines view"
  case $(mod_method "$code" 'header(view, counts, query, t)') in
    *'.child(side("linear", "Linear", counts.linear))'*'.child(side("machines", "Machines", counts.machines)))'*) ;;
    *) fail "header() does not have Machines as the toggle's third side, with its count" ;;
  esac
  part=$(printf '%s\n' "$code" | awk '/^function machinesRows\(/{ on = 1 } on { print } on && /^}$/{ exit }')
  for want in 'return machineRows(cards, me, (k) => {' 'linearRow(k, logged(log).get(k.id.toUpperCase()) ?? null, log.steps, undefined, me)' \
    '{ ...row, space: k.space }' '(k, p) => inSpace(k, parentRow(p, logged(logFor(k)).get(k.id.toUpperCase()) ?? null))'; do
    case $part in *"$want"*) ;; *) fail "machinesRows() does not have: $want" ;; esac
  done
  part=$(printf '%s\n' "$code" | awk '/^function shape\(/{ on = 1 } on { print } on && /^}$/{ exit }')
  case $part in
    *'if (got?.statuses) {'*'counts.linear = cards.length;'*'counts.machines = machineCount(cards);'*'}'*'machinesRows(cards, () => log, '*) ;;
    *) fail "shape() does not give Machines every open card, and count the machines that hold them on the toggle, once the cards are read" ;;
  esac
  case $part in *'const machines = linear.rows'*'? { rows: machinesRows(cards, () => log, '*': linear;'*) ;;
    *) fail "shape() does not give Machines its rows only where Linear has rows, and Linear's line otherwise" ;;
  esac
  part=$(printf '%s\n' "$code" | awk '/^function board\(/{ on = 1 } on { print } on && /^}$/{ exit }')
  for want in 'for (const name of ["agents", "linear"]) {' 'const counted = each.filter((s) => s.counts.machines !== null);' \
    'if (counted.length) counts.machines = machineCount(counted.flatMap((s) => openCards(mine(got, s.space))));' \
    'const counts = { agents: null, linear: null, machines: null };' 'cards.push({ ...k, space: s.space })' \
    'machinesRows(cards, (k) => logs.get(k.space), me)' '{ note: `${s.space}: ${s.linear.line}`, error: true }'; do
    case $part in *"$want"*) ;; *) fail "board() does not have: $want" ;; esac
  done
  case $part in *'"machines"]'*) fail "board() adds up the spaces' counts of machines, which counts a machine once for each space" ;; esac
  part=$(mod_method "$code" 'items(rows, view, space, opened, starting, t)')
  for want in 'if (r.loose && r.count !== undefined) return this.machineHead(r, `${view}-none-${space}`, t);' \
    'if (r.loose) return' '.child(r.text);' 'if (r.machine) return this.machineHead(' 'const at = r.space ?? space;' \
    'if (r.head) return this.head(r, `${view}-head-${at}-${r.id}`, at, open(r.id), t);' \
    'this.row(r, `${view}-${at}-${r.id}`, at, open(r.id), starting, view !== "agents", t)'; do
    case $part in *"$want"*) ;; *) fail "items() does not have: $want" ;; esac
  done
  case $part in *'if (r.loose && r.count !== undefined) return'*'if (r.loose) return div()'*) ;;
    *) fail "items() does not draw a loose row with a count as a machine's row before it draws one without as a line" ;;
  esac
  case $(mod_method "$code" 'machineHead(r, key, t)') in
    *'.child(div().min_w(0).truncate().child(r.title))'*'.child(div().flex_none().child(`(${r.count})`)))'*'.child(r.word)'*) ;;
    *) fail "machineHead() does not draw the count in brackets after the name, kept whole, and this machine at the row's end" ;;
  esac
  for want in 'row(r, key, space, open, starting, wide, t)' 'head(r, key, space, open, t)'; do
    case $(mod_method "$code" "$want") in
      *'.when(Boolean(r.space), (el) => el.child('*'.child(r.space)))'*'.child(r.id))'*) ;;
      *) fail "${want%%(*}() does not draw a row's own space before its ID" ;;
    esac
  done
  # A row that matches has a border in the accent colour, and keeps its
  # click, Start and Close, which the checks above find unchanged.
  for want in 'row(r, key, space, open, starting, wide, t)' 'head(r, key, space, open, t)'; do
    case $(mod_method "$code" "$want") in *'.when(Boolean(r.hit), (el) => el.border_1().border_color(t.accent))'*) ;;
      *) fail "${want%%(*}() does not draw a row that matches the search with a border in the accent colour" ;;
    esac
  done
  # The sample has a search, its × and its line, with the views and the
  # Dashboard searched.
  for want in 'const SAMPLE_QUERY = ' 'const SAMPLE_BOARD_QUERY = ' '{ line: NO_MATCH }'; do
    case $sample in *"$want"*) ;; *) fail "main.js's sample does not have: $want" ;; esac
  done
  for want in 'const q = searched(s, SAMPLE_QUERY);' 'const qb = searched(b, SAMPLE_BOARD_QUERY);' \
    '.child(this.header("linear", s.counts, SAMPLE_QUERY, t))' '...found(qb.agents, "agents"),' '...found(qb.linear, "linear"),'; do
    grep -qF -- "$want" "$f" || fail "the check does not draw the searched sample: $want"
  done
}

# The card list and Needs you show a card's space from the Dashboard with
# the commands show.js gives, as the Ocnus spaces panel shows a space. A mod
# imports only from its own folder, so each has its own copy of show.js,
# which is the same file as the panel's, so that the cases in test/space.sh
# that run the panel's with node hold for each copy too.
case_show_js_is_the_same_in_each_mod() {
  local from=$ROOT/herdr/mods/ocnus-spaces/show.js mod
  [ -f "$from" ] || { fail "there is no herdr/mods/ocnus-spaces/show.js"; return; }
  for mod in card-list needs-you; do
    [ -f "$ROOT/herdr/mods/$mod/show.js" ] || { fail "there is no herdr/mods/$mod/show.js"; continue; }
    diff "$from" "$ROOT/herdr/mods/$mod/show.js" >"$TMP/show-$mod.diff" ||
      fail "herdr/mods/$mod/show.js is not the same as herdr/mods/ocnus-spaces/show.js (< is the panel's): $(cat "$TMP/show-$mod.diff")"
  done
}
