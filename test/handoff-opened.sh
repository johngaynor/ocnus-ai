# Tests for the opened agent: what `task log <space> <card> --json` gives of
# the card it shows, and the mod that draws it. Sourced by test/run.sh.

# What the hand-off areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/handoff.sh"

# --- the opened agent: a card's own JSON ------------------------------------
#
# The opened agent on vibe draws what `task log <space> <card> --json` gives
# of the card it shows: in its header, where the card stands, its word and
# mark, as the card list shows them, and its pull requests; in Conversation,
# its agent's terminal; and in Trace, its latest run.

# The time $1 seconds before BASE, the moment a case took with date +%s, in
# UTC as the store keeps times. sqlite3 words it, since date's options differ
# between macOS and Linux.
ago() { sqlite3 :memory: "select strftime('%Y-%m-%dT%H:%M:%SZ', $BASE - $1, 'unixepoch');"; }
# Put a row for ABC-122 of demo straight into the store, at a set time, with
# what its block says, each of its summary, flags, question, options and
# answer given as name=value. No value holds a quote.
#   put_row <time> <step> <status> <next> [<name>=<value>]...
put_row() {
  local at=$1 step=$2 status=$3 next=$4 summary='' flags='' question='' options='' answer='' kv
  shift 4
  for kv in "$@"; do
    case $kv in
      summary=*) summary=${kv#*=} ;;
      flags=*) flags=${kv#*=} ;;
      question=*) question=${kv#*=} ;;
      options=*) options=${kv#*=} ;;
      answer=*) answer=${kv#*=} ;;
      *) fail "put_row cannot set $kv" ;;
    esac
  done
  q "insert into handoffs (at, space, card, step, status, next, summary, flags, question, options, answer)
     values ('$at', 'demo', 'ABC-122', '$step', '$status', nullif('$next', ''), nullif('$summary', ''),
       nullif('$flags', ''), nullif('$question', ''), nullif('$options', ''), nullif('$answer', ''));"
}
# Fail unless ABC-122's own JSON gives the stand, word and mark that the list's
# JSON gives the card, read now from demo's store, and unless they are $2, as
# a JSON list. $1 says what the case is. The card's JSON is left in $out.
shown_as_listed() {
  local listed own
  out=$("$E" task log demo --json) || { fail "$1: task log --json exited non-zero: $out"; return; }
  listed=$(j "$CARD | [.stand, .word, .mark] | tojson")
  out=$("$E" task log demo ABC-122 --json) || { fail "$1: task log --json for the card exited non-zero: $out"; return; }
  own=$(j '[.stand, .word, .mark] | tojson')
  [ "$own" = "$listed" ] || fail "$1: the card's own JSON gives $own, and the list's $listed"
  [ "$own" = "$2" ] || fail "$1: the card's stand, word and mark are $own, not $2"
}

# The header of an opened agent shows the card as its row in the card list
# shows it: the card's own JSON gives the stand, word and mark that the list's
# gives it, from the same store and the same Herdr, with its step under way,
# a question, a failed step and an agent that stopped. Its Trace names the
# nine steps in order, research first, which the header draws. Before this change the card's
# JSON had none of them.
case_log_gives_a_card_as_the_list_shows_it() {
  planning
  stub_hc_status
  herdr_tabs ABC-122:t1
  hc_term t1 working;  shown_as_listed 'its step under way' '["plan","Working","working"]'
  j_is '[.trace.steps[].step] | join(" ")' 'research define plan breakdown start refresh build review pr'
  asks_at 2026-01-01T10:02:00Z plan 'show them | hide them'
  hc_term t1 idle;     shown_as_listed 'a question' '["plan","Asking","needs-human"]'
  put 2026-01-01T10:03:00Z plan failed
  shown_as_listed 'its step failed' '["plan","Stuck","stuck"]'
  put 2026-01-01T10:04:00Z plan done breakdown
  shown_as_listed 'its agent stopped' '["breakdown","Stuck","stuck"]'
  hc_term t1 blocked permission
  shown_as_listed 'its agent on a permission prompt' '["breakdown","Permission","needs-human"]'
  j_is '[.trace.steps[].step] | join(" ")' 'research define plan breakdown start refresh build review pr'
}

# Fail unless ABC-122's pull requests, as its own JSON gives them, are $2, as
# a JSON list. $1 says what the case is.
pulls_are() {
  out=$("$E" task log demo ABC-122 --json) || { fail "$1: task log --json exited non-zero: $out"; return; }
  [ "$(j '.pulls | tojson')" = "$2" ] || fail "$1: the card's pulls are $(j '.pulls | tojson'), not $2"
}

# The header links the card's pull requests: the links in the text of the pr
# step's hand-offs in the card's latest run, each once, the first seen first.
# None before the pr step, whatever another step's text names; one, then two
# when the pr step asks again naming both, and the same once the merge is
# recorded. A run before the latest names none of its own. With no jq, the
# card's JSON gives none. Before this change it had no pulls.
case_log_gives_a_cards_pull_requests() {
  demo; make_store
  q 'delete from handoffs'
  local one="[\"$API7\"]" two="[\"$API7\",\"https://github.com/acme/web/pull/3\"]"
  put_row 2025-12-01T09:00:00Z new done define
  put_row 2025-12-01T10:00:00Z pr needs-human '' question="Merge https://github.com/acme/old/pull/1." options="$MERGE"
  put_row 2026-01-01T10:00:00Z new done define
  put_row 2026-01-01T11:00:00Z start done build
  put_row 2026-01-01T11:20:00Z build done review summary="Built it, as in https://github.com/acme/api/pull/5."
  put_row 2026-01-01T11:25:00Z review done pr summary='Every item is met.'
  pulls_are 'before the pr step' '[]'
  put_row 2026-01-01T11:26:30Z pr needs-human '' summary='Opened one pull request.' \
    question="Merge $API7. The watch records the merge." options="$MERGE"
  pulls_are 'the pr step asking to merge one' "$one"
  put_row 2026-01-01T11:30:00Z pr answered '' answer='a change you want made'
  put_row 2026-01-01T11:40:00Z pr needs-human '' summary="Pushed the change to $API7 and opened another." \
    question="Merge $API7 and https://github.com/acme/web/pull/3. The watch records the merge." options="$MERGE"
  pulls_are 'the pr step asking again, naming both' "$two"
  put_row 2026-01-01T12:00:00Z pr answered '' answer='merged on GitHub, seen by the watch'
  put_row 2026-01-01T12:00:00Z pr done merged \
    summary="Merged on GitHub: $API7, https://github.com/acme/web/pull/3. Recorded by the watch."
  pulls_are 'the merge recorded' "$two"
  hide_cmd jq
  out=$("$E" task log demo ABC-122 --json)
  export PATH=$TMP/bin:/usr/bin:/bin
  [ "$(j '.pulls | tojson')" = '[]' ] || fail "with no jq, the card's pulls are $(j '.pulls | tojson')"
  [ "$(j '.trace.steps | length')" = 9 ] || fail "with no jq, the card has no Trace: $out"
}

# Fail unless ABC-122's terminal, as its own JSON gives it, is $2, null for
# none. $1 says what the case is.
terminal_is() {
  out=$("$E" task log demo ABC-122 --json) || { fail "$1: task log --json exited non-zero: $out"; return; }
  [ "$(j .terminal)" = "$2" ] || fail "$1: the card's terminal is '$(j .terminal)', not '$2'"
}

# Conversation is the terminal of the card's agent, from the tab the log
# looks for it in: the write-up tab until `task start` records its start,
# then the task's, whether the write-up tab is still open or not, and none
# with neither open. In that tab, the terminal that reports a status, the
# most urgent of them, or else the first live one; none when hc cannot answer
# for any, or each has finished. Before this change the card's JSON had no
# terminal.
case_log_gives_the_terminal_of_a_cards_agent() {
  planning
  stub_hc_status
  herdr_tabs ABC-9:t5;            terminal_is 'no tab of its own open' null
  herdr_tabs ABC-122:t1
  hc_term t1 working;             terminal_is 'the write-up tab, its agent working' t1
  herdr_tabs ABC-122:t1,t2
  hc_term t1 none '' shell
  hc_term t2 blocked permission;  terminal_is 'a second terminal of the tab on a prompt' t2
  hc_term t1 idle;                terminal_is 'the more urgent of two that report' t2
  hc_term t2 none;                terminal_is 'one reporting, beside one that reports nothing' t1
  hc_term t1 none '' shell;       terminal_is 'none reporting: the first live one' t1
  jq -c '.state = "finished"' "$TMP/hc-get-t1.json" > "$TMP/finished.json"
  mv "$TMP/finished.json" "$TMP/hc-get-t1.json"
  terminal_is 'none reporting, the first finished: the first live one' t2
  herdr_tabs ABC-122:t7;          terminal_is 'a terminal hc cannot answer for' null
  herdr_tabs ABC-122:t1
  hc_term t1 idle
  put 2026-01-01T10:02:34Z plan done breakdown
  put 2026-01-01T10:05:00Z breakdown done start
  terminal_is 'approved, the write-up tab open' t1
  put 2026-01-01T11:00:00Z start done build
  terminal_is "the work started, the task's tab not open yet" null
  herdr_tabs ABC-122:t1 abc-122-fix-it:t3
  hc_term t3 working;             terminal_is "the task's tab, the write-up tab open beside it" t3
  herdr_tabs abc-122-fix-it:t3;   terminal_is "the task's tab alone" t3
  herdr_tabs ABC-122:t1;          terminal_is 'the write-up tab alone, once the work has started' null
  herdr_tabs ABC-9:t5;            terminal_is 'neither tab open' null
}

# The Trace of the card's latest run, as `task log` times it. In this run:
#   no research row, as the card was not
#     researched                              no time, not logged
#   new, then define done                     work 60s
#   plan asks a question, and is done with no
#     answer recorded                         work 120s, then both 420s
#   no breakdown row, then task start         no time
#   refresh                                   work 120s
#   build, review sends it back, build again  work 1080s, 300s and 600s
#   review asks, is answered, is done         work 60s, wait 600s, work 60s
#   pr under way, or asking                   to now
# Each stretch is at the seconds of those before it, so the stretches lie end
# to end from 0, and the time between plan and the start takes no room. Each
# time the card was in a step is a pass of its own, and start's pass has no
# time. Before this change the card's JSON had no trace.
case_log_traces_a_cards_latest_run() {
  demo; make_store
  q 'delete from handoffs'
  BASE=$(date +%s)
  local open
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero: $out"
  j_is .trace null; j_is '.pulls | tojson' '[]'; j_is .stand null; j_is .terminal null
  put "$(ago 20000)" new done define
  put "$(ago 19940)" define done plan
  put "$(ago 10000)" new done define
  put "$(ago 9940)" define done plan
  put "$(ago 9820)" plan needs-human
  put "$(ago 9400)" plan done breakdown
  put "$(ago 6000)" start done refresh
  put "$(ago 5880)" refresh done build
  put "$(ago 4800)" build done review
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero: $out"
  [ "$(trace_lines)" = 'research not logged 0 0 -
define done 60 0 [work:60@0]
plan done 540 0 [work:120@60,both:420@180]
breakdown not logged 0 0 -
start done 0 0 []
refresh done 120 0 [work:120@600]
build done 1080 0 [work:1080@720]
review now now 0 [work:now@1800]
pr not reached 0 0 -' ] || fail "the trace with review under way is wrong: $(trace_lines)"
  put "$(ago 4500)" review done build
  put "$(ago 3900)" build done review
  put "$(ago 3840)" review needs-human
  put "$(ago 3240)" review answered '' approve
  put "$(ago 3180)" review done pr
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero: $out"
  [ "$(trace_lines)" = 'research not logged 0 0 -
define done 60 0 [work:60@0]
plan done 540 0 [work:120@60,both:420@180]
breakdown not logged 0 0 -
start done 0 0 []
refresh done 120 0 [work:120@600]
build done 1680 0 [work:1080@720] [work:600@2100]
review done 1020 600 [work:300@1800] [work:60@2700,wait:600@2760,work:60@3360]
pr now now 0 [work:now@3420]' ] || fail "the trace with pr under way is wrong: $(trace_lines)"
  j_is .trace.run 2; j_is .trace.waited 600; j_is .trace.waited_for '10m 00s'; j_is .trace.open true
  j_is '.trace.steps[6].took' '28m 00s'; j_is '.trace.steps[7].waited_for' '10m 00s'
  # The step under way runs to now, and the run's time is the stretches'.
  open=$(j '.trace.steps[8].passes[0].stretches[0].seconds')
  [ "$open" -ge 3180 ] && [ "$open" -le 3240 ] || fail "pr has been under way for $open seconds, not about 3180"
  j_is '.trace.seconds' $((3420 + open)); j_is '.trace.steps[8].seconds' "$open"
  j_is '[.trace.steps[].passes[].stretches[]] | sort_by(.offset) | . as $s
    | .[0].offset == 0 and ([range(1; length) | $s[.].offset == $s[. - 1].offset + $s[. - 1].seconds] | all)' true
  j_is '[.trace.steps[].passes[] | select(.open) | .open] | length' 1
  # A pass runs from the hand-off before its first to its last, and start's
  # from its row to its row, at the offset where it falls.
  j_is '.trace.steps[2].passes[0].start' "$(ago 9940)"; j_is '.trace.steps[2].passes[0].end' "$(ago 9400)"
  j_is '.trace.steps[2].passes[0].took' '9m 00s'
  grep -Eq '^[0-9]{2}:[0-9]{2}$' <<<"$(j '.trace.steps[2].passes[0].clock')" ||
    fail "plan's pass has the clock '$(j '.trace.steps[2].passes[0].clock')'"
  j_is '.trace.steps[4].passes[0] | [.start, .end, .seconds, .offset, .open] | tojson' \
    "[\"$(ago 6000)\",\"$(ago 6000)\",0,600,false]"
  # A question still waiting is a wait to now, open, in its step's pass.
  put "$(ago 125)" pr needs-human
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero: $out"
  [ "$(trace_lines | tail -n 1)" = 'pr now now now [work:3055@3420,wait:now@6475]' ] ||
    fail "the trace with a question waiting is wrong: $(trace_lines | tail -n 1)"
  open=$(j '.trace.steps[8].passes[0].stretches[1].seconds')
  [ "$open" -ge 125 ] && [ "$open" -le 185 ] || fail "pr's question has waited $open seconds, not about 125"
  j_is .trace.waited $((600 + open)); j_is .trace.open true; j_is '.trace.steps[8].passes[0].open' true
  # Merged: nothing is going on, and the card has gone past every step.
  put "$(ago 60)" pr answered '' 'merged on GitHub, seen by the watch'
  put "$(ago 60)" pr done merged
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero: $out"
  j_is '[.trace.steps[].state] | join(",")' 'not logged,done,done,not logged,done,done,done,done,done'
  j_is .trace.open false; j_is '[.trace.steps[].passes[].stretches[] | select(.open)] | length' 0
  j_is .trace.seconds $((3420 + 3055 + 65)); j_is .trace.waited 665; j_is .trace.waited_for '11m 05s'
}
# The Trace in $out, a line for each of the nine steps: its name, its state,
# its seconds and waits, now for a step with an open pass, and each of its
# passes in brackets, with its stretches as kind:seconds@offset, now for the
# seconds of the open one, or - for a step with none.
trace_lines() {
  j '.trace.steps[] | (any(.passes[]; .open)) as $open
    | "\(.step) \(.state) \(if $open then "now" else .seconds end) \(if $open and .waited > 0 then "now" else .waited end) "
      + (if (.passes | length) == 0 then "-" else
          [.passes[] | "[" + ([.stretches[] | "\(.kind):\(if .open then "now" else .seconds end)@\(.offset)"] | join(",")) + "]"]
          | join(" ") end)'
}

# Clicking a step of the Trace shows what each time the card was in it
# recorded: each pass holds its own hand-offs, as the card's steps give them,
# with their times, summaries, flags, questions, options and answers. A step
# is marked as flagged only when one of its hand-offs has flags.
case_log_traces_what_each_step_recorded() {
  demo; make_store
  q 'delete from handoffs'
  BASE=$(date +%s)
  put_row "$(ago 900)" new done define
  put_row "$(ago 840)" define done plan summary='Wrote the Specification.'
  put_row "$(ago 780)" plan needs-human '' summary='Two ways to store the prices.' \
    question='Store them in USD?' options='yes | no'
  put_row "$(ago 720)" plan answered '' answer=yes
  put_row "$(ago 660)" plan done breakdown summary='Planned it.' flags='The importer has no tests yet.'
  put_row "$(ago 600)" breakdown needs-human '' summary='One piece.' question='Approve ABC-122?' options="$APPROVE"
  put_row "$(ago 540)" breakdown answered '' answer='change plan'
  put_row "$(ago 480)" plan done breakdown summary='Planned it again.'
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero: $out"
  j_is '.trace.steps[2].passes | length' 2
  j_is '.trace.steps[2].passes[0].handoffs | map(.status) | join(" ")' 'needs-human answered done'
  j_is '.trace.steps[2].passes[0].handoffs[0] | [.question, .options, .summary] | join(" / ")' \
    'Store them in USD? / yes | no / Two ways to store the prices.'
  j_is '.trace.steps[2].passes[0].handoffs[1].answer' yes
  j_is '.trace.steps[2].passes[0].handoffs[2] | [.summary, .flags] | join(" / ")' \
    'Planned it. / The importer has no tests yet.'
  j_is '.trace.steps[2].passes[1].handoffs | map(.summary) | join(" ")' 'Planned it again.'
  j_is '.trace.steps[3].passes[0].handoffs | map(.answer // .question) | join(" / ")' 'Approve ABC-122? / change plan'
  j_is '.trace.steps[3].passes[0].handoffs[0].options' "$APPROVE"
  j_is '.trace.steps[1].passes[0].handoffs[0] | [.at, (.clock | length)] | tojson' "[\"$(ago 840)\",5]"
  j_is '[.trace.steps[] | .flags] | tojson' '[false,false,true,false,false,false,false,false,false]'
  # The hand-offs are the card's steps, as its JSON gives them, but for new.
  j_is '([.trace.steps[].passes[].handoffs[]] | sort_by(.at)) == ([.steps[] | select(.step != "new")] | sort_by(.at))' true
}

# The question ocnus's watch asks about a card a canceled card holds is a
# start question: in start's pass, a wait on the human that runs to now while
# it waits. The human's answer ends the wait, and no agent takes it, so
# nothing is under way after it: the card stands on start, with nothing
# open, until it starts. Without this, the answer opened work on start that
# ran to now.
case_log_traces_the_watchs_question_at_start() {
  demo; make_store
  q 'delete from handoffs'
  BASE=$(date +%s)
  put_row "$(ago 3000)" new done define
  put_row "$(ago 2940)" define done plan
  put_row "$(ago 2820)" plan done breakdown
  put_row "$(ago 2760)" breakdown done start
  put_row "$(ago 600)" start needs-human '' question='What should happen to ABC-122?' \
    options='remove the relation in Linear, then start ABC-122 | cancel ABC-122 in Linear'
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero: $out"
  [ "$(trace_lines | sed -n 5p)" = 'start now now now [wait:now@240]' ] ||
    fail "the watch's question waiting is not a wait on start that runs to now: $(trace_lines)"
  j_is .trace.open true
  put_row "$(ago 540)" start answered '' answer='cancel ABC-122 in Linear'
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero: $out"
  [ "$(trace_lines | sed -n '5,6p')" = 'start now 60 60 [wait:60@240]
refresh not reached 0 0 -' ] || fail "the answer to the watch's question left something under way: $(trace_lines)"
  j_is .trace.open false; j_is .trace.waited 60; j_is .trace.seconds 300
  put_row "$(ago 480)" start done refresh
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero: $out"
  [ "$(trace_lines | sed -n '5,6p')" = 'start done 60 60 [wait:60@240]
refresh now now 0 [work:now@300]' ] || fail "the card's start after the question is wrong: $(trace_lines)"
  j_is '.trace.steps[4].passes[0].handoffs | map(.status) | join(" ")' 'needs-human answered done'
}

# A stacked slice's pr step that waits for the pull request of the slice
# below to open, pr waiting, waits on no human, and does no work: the
# Trace gives that wait no room. While the card waits, nothing is open and
# nothing is a wait. The row after the wait, which the log times as it,
# has no stretch, so the pr step's question that follows starts where the
# pr step's work before the wait ended, and the run's time and waits are
# those of the rest. Before this change the row after the wait was drawn as
# the pr step's work.
case_log_traces_no_wait_for_the_pull_request_below() {
  demo; make_store
  q 'delete from handoffs'
  BASE=$(date +%s)
  put_row "$(ago 1000)" start done build
  put_row "$(ago 900)" build done review
  put_row "$(ago 800)" review done pr
  put_row "$(ago 700)" pr waiting '' summary='The pull request below is not open yet.'
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero: $out"
  [ "$(trace_lines | tail -n 3)" = 'build done 100 0 [work:100@0]
review done 100 0 [work:100@100]
pr now 100 0 [work:100@200]' ] || fail "the trace while the card waits for the pull request below is wrong: $(trace_lines)"
  j_is .trace.open false; j_is .trace.waited 0; j_is .trace.seconds 300
  put_row "$(ago 100)" pr needs-human '' question='Merge it?' options="$MERGE"
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero: $out"
  [ "$(trace_lines | tail -n 1)" = 'pr now now now [work:100@200,wait:now@300]' ] ||
    fail "the trace after the wait for the pull request below is wrong: $(trace_lines | tail -n 1)"
  local open
  open=$(j '.trace.steps[8].passes[0].stretches[1].seconds')
  [ "$open" -ge 100 ] && [ "$open" -le 160 ] || fail "pr's question has waited $open seconds, not about 100"
  j_is .trace.seconds $((300 + open)); j_is .trace.waited "$open"
  j_is '.trace.steps[8].passes[0].handoffs | map(.status) | join(" ")' 'waiting needs-human'
}

# An opened card stays open when its agent goes. Once its merge is recorded,
# it is Merged, stands on no step and has no terminal, though its tab is still
# open, and its Trace holds every step it recorded. Its start named build,
# as before the refresh step, so refresh is not logged. With the task's tab
# closed in the middle of build, it has no terminal, and its word is the
# list's.
case_log_keeps_a_card_whose_agent_has_gone() {
  pr_waits
  q "update handoffs set options = '$MERGE' where card = 'ABC-122' and step = 'pr' and status = 'needs-human';"
  merges_alive 10
  merges_file demo ABC-122 10 open
  pr_tab idle
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero: $out"
  j_is '[.stand, .word, .terminal] | tojson' '["pr","Merge?","t1"]'
  put 2026-01-01T12:00:00Z pr answered '' 'merged on GitHub, seen by the watch'
  put 2026-01-01T12:00:00Z pr done merged
  out=$("$E" task log demo ABC-122 --json) || fail "task log --json exited non-zero: $out"
  j_is '[.stand, .word, .mark, .terminal] | tojson' '[null,"Merged",null,null]'
  j_is '[.trace.steps[] | "\(.step):\(.state)"] | join(" ")' \
    'research:not logged define:not logged plan:not logged breakdown:not logged start:done refresh:not logged build:done review:done pr:done'
  j_is '[.trace.steps[].passes[].handoffs[]] | length' 6
  shows_are 'merged, in the list' ABC-122 'null false null null null'
  q "delete from handoffs where card = 'ABC-122' and step in ('pr', 'review');"
  put 2026-01-01T11:21:00Z review done build
  pr_tab closed
  shown_as_listed "build under way, the task's tab closed" '["build","Stuck","stuck"]'
  j_is .terminal null; j_is '.trace.steps[6].state' now
}

# A top-level function of a mod's code in $1, from its line, which starts
# with $2, to the line that closes it.
mod_function() { printf '%s\n' "$1" | awk -v m="$2" 'index($0, m) == 1 { on = 1 } on { print } on && /^}$/ { exit }'; }

# The opened agent is drawn by the Needs you mod, from opened.js and trace.js,
# and holds no rules of its own, since no test can run a mod's code. Neither
# file runs a command, sets a shared value or reads a terminal's text: they
# draw what main.js read of the open card. Its pull requests are links that
# open the browser, with No PR yet before there are any. Its conversation is
# one window, with no frame, whose layout is the agent's terminal block
# alone, opened again when its place, its size or its terminal changes, with
# a line in its place for a merged card and for one with no agent running. A
# question shows only as its entry in the list does, drawn by the list's
# function, which answers it. Trace's bars are never under 3px wide, and it
# shows what task log said when it could not read the log. The brief comes
# from task brief, with --refresh only from Refresh, and the opened agent
# says when one is being made and why there is none. Under it, where the
# card sits among slices comes from linear place, read on its own when the
# card is opened and again on Refresh, and shows as ocnus gives it whether
# or not there is a brief, or what linear place said in its place when it
# failed. The mod may take the keyboard; Escape on its root, and "← Needs
# you", clear ocnus.open; and Next opens the card of the entry after the
# open card's in the list's order, going round from the last to the first.
# While the open card's questions stand alone, Conversation's terminal is
# none, by tabTerminal() in fold.js, so the window closes, and a change only in whether a question's agent runs draws
# again, so that the terminal comes back once it runs.
case_opened_agent_asks_ocnus() {
  local dir=$ROOT/herdr/mods/needs-you main opened trace both body want
  for want in main.js opened.js trace.js mod.json; do
    [ -f "$dir/$want" ] || { fail "there is no herdr/mods/needs-you/$want"; return; }
  done
  jq -e '.focusable == true' "$dir/mod.json" >/dev/null 2>&1 ||
    fail "the Needs you mod cannot take the keyboard: $(cat "$dir/mod.json")"
  # The code of each file, without comments, and main.js's without its sample.
  main=$(awk '/^const SAMPLE = /{ skip = 1 } !skip && !/^ *\/\//{ print } skip && /^};/{ skip = 0 }' "$dir/main.js")
  opened=$(grep -v '^ *//' "$dir/opened.js")
  trace=$(grep -v '^ *//' "$dir/trace.js")
  both="$opened
$trace"
  for want in 'exec(' '.ocnus(' 'hc(' 'run(' 'setShared(' 'terminalRows(' '.answer(' '"task"' 'readTextFile' \
    '"answered"' '"done"' '"merged"' '"start"' '"blocked"' '.sort(' '.reverse('; do
    case $both in *"$want"*) fail "opened.js or trace.js has $want: they draw what ocnus gives, and run nothing" ;; esac
  done
  # needs-human is named once, as a mark's colour, as the card list names it.
  [ "$(printf '%s\n' "$both" | grep -c '"needs-human"')" = 1 ] &&
    grep -qF 'const marks = (t) => ({ stuck: t.ansi1, "needs-human": t.ansi3, ready: t.ansi2, working: t.ansi4 });' <<<"$opened" ||
    fail "opened.js or trace.js names needs-human other than as a mark's colour"
  grep -qF 'const colors = (t) => ({ stuck: t.ansi1, "needs-human": t.ansi3, ready: t.ansi2, working: t.ansi4 });' \
    "$ROOT/herdr/mods/card-list/main.js" || fail "the card list colours its marks other than as the opened agent does"
  case $main in *terminalRows*|*'"read"'*) fail "main.js reads a terminal's text" ;; esac

  # Its pull requests: a link each, opened in the browser.
  body=$(mod_function "$opened" 'function pullLink(')
  for want in 'pullName(url)' 'cx.open_url(url)'; do
    case $body in *"$want"*) ;; *) fail "a pull request's link does not have: $want" ;; esac
  done
  for want in 'export const NO_PR = "No PR yet";' 'pulls.map((url, i) => pullLink(' ': [div().text_size(12).text_color(t.dim).child(NO_PR)]'; do
    case $opened in *"$want"*) ;; *) fail "opened.js does not have: $want" ;; esac
  done

  # The terminal's window: the one overlay, a window with no frame, whose
  # layout is the terminal block alone, opened again on any change.
  [ "$(printf '%s\n' "$main$both" | grep -c 'openOverlay(')" = 1 ] || fail "the mod opens other than one overlay"
  body=$(mod_function "$opened" 'export function place(')
  for want in 'const key = want ? JSON.stringify(want) : null;' 'if (key === view.windowKey) return;' 'shut(view);' \
    'kind: "window",' 'frame: "none",' 'layout: { type: "block", content: { terminal: want.terminal } },'; do
    case $body in *"$want"*) ;; *) fail "place() does not have: $want" ;; esac
  done
  body=$(mod_function "$opened" 'function spot(')
  for want in 'const terminal = view.terminal();' 'window.viewport_size()' 'settings().zoom' 'terminal,'; do
    case $body in *"$want"*) ;; *) fail "spot() does not have: $want" ;; esac
  done
  case $(mod_method "$main" 'terminal(') in *'this.log?.terminal'*) ;;
    *) fail "the terminal's window does not show the terminal task log gives" ;; esac
  case $(mod_method "$main" 'terminal(') in
    *'return tabTerminal(this.tab, this.log?.terminal, ofCard(this.questions, open.card));'*) ;;
    *) fail "terminal() does not go through tabTerminal(), which gives Conversation none while the open card's questions stand alone, with no agent in it" ;; esac
  case $(mod_method "$main" 'redraw(') in *'q.running ?? null,'*) ;;
    *) fail "redraw() leaves out whether a question's agent runs, so the terminal would not come back at once" ;; esac
  for want in "export const ENDED = \"Session ended: the card merged and ocnus's watch finished its task.\";" \
    'export const CLOSED_ENDED = "Session ended: the card was closed, and ocnus put its tab away.";' \
    'export const NO_AGENT = "No agent is running for this card.";' \
    'line = log.word === MERGED ? ENDED : log.word === CLOSED ? CLOSED_ENDED : NO_AGENT;'; do
    case $opened in *"$want"*) ;; *) fail "opened.js does not have: $want" ;; esac
  done

  # A question shows as the list draws it, by entry(), which answers it.
  [ "$(printf '%s\n' "$main" | grep -c 't, true, !alone)')" = 2 ] ||
    fail "the opened agent does not draw the open card's questions with entry(), as the list does"
  case $opened in *'.children(o.entries)'*) ;; *) fail "opened.js does not draw the entries main.js gives it" ;; esac

  # Trace: bars never under 3px, and what task log said in place of rows.
  for want in 'const LEAST_PX = 3;' '.min_w(LEAST_PX)' 'if (o.error) return line(o.error, t.blocked);' \
    'x.kind === "wait" ? t.ansi3 : t.muted'; do
    case $trace in *"$want"*) ;; *) fail "trace.js does not have: $want" ;; esac
  done

  # The brief, from task brief, with --refresh only from Refresh.
  body=$(mod_method "$main" 'readBrief(')
  for want in '["task", "brief", open.space, open.card, "--json", "--refresh"]' \
    '["task", "brief", open.space, open.card, "--json"]' '{ timeout: BRIEF_TIMEOUT_MS }'; do
    case $body in *"$want"*) ;; *) fail "readBrief() does not have: $want" ;; esac
  done
  [ "$(printf '%s\n' "$main" | grep -c -- '--refresh')" = 1 ] || fail "main.js asks for --refresh outside readBrief()"
  [ "$(printf '%s\n' "$main" | grep -c 'this.readBrief(open, true, cx)')" = 1 ] &&
    case $(mod_method "$main" 'refreshBrief(') in *'this.readBrief(open, true, cx)'*) true ;; *) false ;; esac ||
    fail "a new brief is asked for other than from Refresh"
  case $(mod_method "$main" 'lookOpen(') in *'this.readBrief(open, false, cx)'*) ;;
    *) fail "the brief is not asked for when a card is opened" ;; esac
  grep -qE '^const BRIEF_TIMEOUT_MS = 180000;' "$dir/main.js" || fail "task brief does not have 3 minutes"
  # Nor does the mod send anything to a terminal itself. run() is the
  # command with which a mod sends a key or a paste to one, and the mod runs
  # it only in runAll(), with the lists show.js gives, which show a space
  # from the Dashboard (dashboard_shows_a_space, which test/asks.sh runs on
  # the mod). Only task answer, from answer(), sends to a terminal.
  body=$(sed -n 's/^import { \(.*\) } from "herdr";$/\1/p' "$dir/main.js")
  [ -n "$body" ] || fail "main.js does not import from herdr on one line"
  body=$(printf '%s\n' "$main" | grep -n 'run(' | grep -vxE '[0-9]+:  for \(const \[name, args\] of list\) run\(name, args\);' || true)
  [ -z "$body" ] || fail "main.js can send keys to a terminal: it runs a Herdr command outside runAll(): $body"
  body=$(printf '%s\n' "$main" | grep -o 'runAll([A-Za-z]*(' | grep -vxF 'runAll(commands(' | grep -vxF 'runAll(spaceOpened(' || true)
  [ -z "$body" ] || fail "main.js can send keys to a terminal: it runs a list show.js did not give: $body"
  for want in 'export const MAKING = "Making a brief…";' '(_e, cx) => { if (!o.making) view.refreshBrief(cx); }' \
    '.child(o.why)'; do
    case $opened in *"$want"*) ;; *) fail "opened.js does not have: $want" ;; esac
  done

  # Where the card sits among slices, from linear place, which asks Linear,
  # not the model: read on its own when a card is opened, never from
  # readBrief(), so it never waits on a brief, and again on Refresh. What
  # linear place said when it failed is kept as slicesWhy, and what an
  # ocnus from before it says, its usage line, is put in words of the mod's.
  body=$(mod_method "$main" 'readSlices(')
  for want in 'this.ocnus(["linear", "place", open.card, "--json"], { fallback: true, timeout: LIST_TIMEOUT_MS })' \
    'Array.isArray(got.lists)' 'said(r).startsWith("usage:") ? OLD_SLICES : said(r)' \
    'if (this.openKey === key) {' 'this.slices = slices;' 'this.slicesWhy = why;'; do
    case $body in *"$want"*) ;; *) fail "readSlices() does not have: $want" ;; esac
  done
  [ "$(printf '%s\n' "$main" | grep -c '"linear", "place"')" = 1 ] || fail "main.js runs linear place outside readSlices()"
  grep -qF 'const OLD_SLICES = "This ocnus cannot list the slices. Run: ocnus update";' "$dir/main.js" ||
    fail "main.js does not say what an ocnus from before linear place cannot do"
  case $(mod_method "$main" 'lookOpen(') in *'if (!this.slicesBusy && this.slicesFor !== key) this.readSlices(open, cx);'*) ;;
    *) fail "the slices are not read on their own when a card is opened" ;; esac
  case $(mod_method "$main" 'readBrief(') in *lices*) fail "readBrief() reads the slices, so they would wait on the brief" ;; esac
  case $(mod_method "$main" 'refreshBrief(') in *'this.readSlices(open, cx);'*) ;; *) fail "Refresh does not read the slices again" ;; esac
  body=$(mod_method "$main" 'openedOf(')
  for want in 'slices: mine ? this.slices : null,' 'slicesWhy: mine ? this.slicesWhy : null,'; do
    case $body in *"$want"*) ;; *) fail "openedOf() does not have: $want" ;; esac
  done
  # opened.js draws what linear place said alone, in the lists' place, or
  # else each list's line as ocnus gives it and a row for each slice, and
  # nothing more, so nothing for a card with no lists; and a row draws the
  # slice's ID, its status and its title, the open card's bright and marked
  # →. Each function is compared whole, as nextCard() is, since a check of
  # its pieces passes on one that puts the line in a tooltip alone, leaves
  # out rows or draws more. They are the last of the brief's block, outside
  # its conditions on a brief being made and on there being one, so they
  # show either way.
  body=$(mod_function "$opened" 'function slicesOf(')
  [ "$body" = 'function slicesOf(o, t) {
  if (has(o.slicesWhy)) return [div().text_size(12).whitespace_normal().text_color(t.dim).child(o.slicesWhy)];
  const lists = Array.isArray(o.slices?.lists) ? o.slices.lists : [];
  return lists.map((list, i) => v_flex().pt(4).gap(2)
    .child(div().text_size(12.5).font_medium().whitespace_normal().text_color(t.foreground)
      .child(String(list?.line ?? "")))
    .children((Array.isArray(list?.slices) ? list.slices : [])
      .map((s, j) => sliceRow(`opened-slice-${i}-${j}`, s, t))));
}' ] || fail "slicesOf() does not draw what linear place said alone, or else each list's line as given, a row for each slice and nothing more: $body"
  body=$(mod_function "$opened" 'function sliceRow(')
  [ "$body" = 'function sliceRow(id, s, t) {
  const on = s?.current === true;
  return h_flex().gap(8).items_center().text_size(12)
    .child(div().w(12).flex_none().text_color(t.foreground).child(on ? "→" : ""))
    .child(div().flex_none().text_color(on ? t.foreground : t.dim).child(String(s?.id ?? "")))
    .child(div().flex_none().text_color(on ? t.foreground : t.muted).child(String(s?.status?.name ?? "")))
    .child(div().id(id).flex_1().min_w(0).truncate().text_color(on ? t.foreground : t.muted)
      .tooltip(String(s?.title ?? "")).child(String(s?.title ?? "")));
}' ] || fail "sliceRow() does not draw the slice's ID, status and title, the open card's bright and marked →: $body"
  case $(mod_function "$opened" 'function briefOf(') in *$'\n''    .children(slicesOf(o, t));'$'\n''}') ;;
    *) fail "briefOf() does not end with the slices, outside its conditions on the brief" ;; esac
  # The sample, which herdr-app check draws: ABC-4's slices under its brief
  # and under a brief being made, ABC-1's own slices, and for ABC-9, with no
  # brief, why its slices could not be read.
  body=$(awk '/^const SAMPLE = /{ on = 1 } on { print } on && /^};/{ exit }' "$dir/main.js")
  for want in '{ card: "ABC-4", log: "asking", tab: "conversation", brief: "made", slices: "slice" }' \
    '{ card: "ABC-4", log: "asking", tab: "trace", making: true, slices: "slice" }' \
    '{ card: "ABC-1", log: "merging", tab: "conversation", brief: "merging", slices: "own" }' 'slicesWhy: "' \
    'slices: s.slices ? SAMPLE.places[s.slices] : null,' 'slicesWhy: s.slicesWhy ?? null,'; do
    case $body$'\n'$(mod_method "$main" 'samples(') in *"$want"*) ;; *) fail "the sample does not have: $want" ;; esac
  done

  # Back, Esc and Next.
  body=$(mod_method "$main" 'root(')
  for want in '.track_focus(this.handle)' 'e.key !== "escape"' 'this.back(cx);' '.on_mouse_down("left", () => this.handle.focus())'; do
    case $body in *"$want"*) ;; *) fail "the mod's root does not have: $want" ;; esac
  done
  case $(mod_method "$main" 'back(') in *'setShared(OPEN, null);'*) ;; *) fail "back() does not clear ocnus.open" ;; esac
  case $opened in *'link("opened-back", "← Needs you", t.muted, (_e, cx) => view.back(cx))'*) ;;
    *) fail "← Needs you does not go back" ;; esac
  case $main in *'next: nextCard(listed, open.card),'*) ;; *) fail "Next does not follow the list's order" ;; esac
  body=$(mod_function "$opened" 'export function nextCard(')
  [ "$body" = 'export function nextCard(questions, card) {
  const cards = [];
  for (const q of questions) {
    const c = String(q.card ?? "");
    if (c && !cards.includes(c)) cards.push(c);
  }
  const at = cards.indexOf(card);
  if (cards.length === 0 || (cards.length === 1 && at === 0)) return null;
  return at < 0 ? cards[0] : cards[(at + 1) % cards.length];
}' ] || fail "nextCard() does not take the entry after the open card's, round to the first: $body"
}

# On Conversation, the open card's questions show in a box as tall as they
# are, up to 320 px, which scrolls the rest with the wheel, and shows a bar
# while there is more to see. overflow_y_scrollbar() wraps the element it is
# called on, so a cap there never reached the layout, and the box cut a long
# question off with nothing to scroll. So the box is drawn as Herdr's own
# mods draw a capped list: a plain overflow_y_scroll() area, capped at
# 320 px, round a column of the entries that keeps their height, in a box
# with the bar laid over it. The slot under the box, drawn by slot(), as
# Terminal draws it, still takes the rest of the tab, and is measured for the
# terminal's window, which follows it.
# While the questions stand alone, the box is drawn the same way but takes
# the whole tab, with no cap, and scrolls only what the tab cannot hold, and
# there is no slot under it, for the terminal's window or its line.
case_opened_questions_box_scrolls() {
  local file=$ROOT/herdr/mods/needs-you/opened.js body slot want alone
  # conversation()'s code on one line, without comments, each call of a
  # chain straight after the one before it.
  body=$(mod_function "$(grep -v '^ *//' "$file")" 'function conversation(' | sed 's/^ *//' | tr -d '\n')
  [ -n "$body" ] || { fail "opened.js has no conversation()"; return; }
  case $body in *overflow_y_scrollbar*)
    fail "conversation() calls overflow_y_scrollbar(), which wraps its element, so a cap there scrolls nothing" ;;
  esac
  for want in '.when(o.entries.length > 0, (el) => el.child(div().relative().flex_none()' \
    '.child(v_flex().id("opened-entries").max_h(320).overflow_y_scroll().child(v_flex().flex_none()' \
    '.children(o.entries))).child(Scrollbar.vertical("opened-entries").mode("always").absolute().inset_0())))' \
    '.child(slot(view, o, t));'; do
    case $body in *"$want"*) ;; *) fail "conversation() does not have: $want" ;; esac
  done
  slot=$(mod_function "$(grep -v '^ *//' "$file")" 'function slot(' | sed 's/^ *//' | tr -d '\n')
  for want in 'return v_flex().id("opened-slot").flex_1().min_h(0)' \
    '.when(o.measure, (el) => el.on_size_change((size, cx) => view.slotSized(size, cx)))'; do
    case $slot in *"$want"*) ;; *) fail "slot() does not have: $want" ;; esac
  done
  grep -qE '^import [{] ([^}]*, )?Scrollbar(, [^}]*)? [}] from "gpui-base";$' "$file" ||
    fail "opened.js does not import Scrollbar from gpui-base"
  case ${body%%slot(view, o, t)*} in *'if (o.alone) {'*) ;;
    *) fail "conversation() has no branch for questions that stand alone, before the slot: $body" ;; esac
  alone=${body#*if (o.alone) \{}
  alone=${alone%%\}*}
  [ "$alone" = 'return v_flex().flex_1().min_h(0).child(div().relative().flex_1().min_h(0).child(v_flex().id("opened-entries").size_full().overflow_y_scroll().child(v_flex().flex_none().px(20).py(12).gap(10).children(o.entries))).child(Scrollbar.vertical("opened-entries").mode("always").absolute().inset_0()));' ] ||
    fail "conversation() does not draw questions that stand alone as the whole tab, uncapped, scrolling, with no slot: $alone"
}

# --- minimizing the question box and the brief ------------------------------

# The Needs you mod's main.js, without comments or the sample `herdr-app
# check` draws, as case_opened_agent_asks_ocnus reads it.
needs_you_main() {
  awk '/^const SAMPLE = /{ skip = 1 } !skip && !/^ *\/\//{ print } skip && /^};/{ skip = 0 }' \
    "$ROOT/herdr/mods/needs-you/main.js"
}

# node, which runs fold.js: the binary of the one on the PATH the run starts
# with, as test/handoff-cards.sh finds it for order.js, since setup narrows
# the PATH to /usr/bin and /bin. Empty when there is no node.
NODE=$(node -p 'process.execPath' 2>/dev/null) || NODE=

# fold_js <checks>: what node prints for the checks, which are JavaScript run
# after fold.js as one module, so they call what it exports by name. Fails,
# saying why, when there is no node or no fold.js.
fold_js() {
  local f=$ROOT/herdr/mods/needs-you/fold.js
  [ -n "$NODE" ] ||
    { echo "there is no node on the PATH the tests started with, and it takes one to run fold.js"; return 1; }
  [ -f "$f" ] || { echo "there is no herdr/mods/needs-you/fold.js"; return 1; }
  { cat "$f"; printf '\n%s\n' "$1"; } | "$NODE" --input-type=module 2>&1
}

# In the opened agent, each question's entry has Minimize at the end of its
# header row, above its text, for every kind, since it is outside the choice
# between buttons and rows, and in the opened agent alone, so Needs you and
# the Dashboard stay as they are. Minimized, the box holds one line in place
# of its entries and their scroll area: the first question's card, in the
# order Needs you lists them, its kind's word in the colour its entry has,
# its text cut to one line, and Expand, which shows the whole box again,
# whose entries answer as they do in the list. The sample `herdr-app check`
# draws has ABC-4 with its box and its brief minimized. While the questions
# stand alone, with no terminal to give the room to, the entries have no
# Minimize, and a box minimized before shows whole.
case_opened_questions_box_minimizes() {
  local dir=$ROOT/herdr/mods/needs-you main body want at_fold at_text sample
  main=$(needs_you_main)
  case $main in *'const kindColor = (q, t) => (q.kind === "merge" ? t.done : t.blocked);'*) ;;
    *) fail "main.js does not colour a kind's word by kindColor()" ;; esac
  body=$(mod_method "$main" 'entry(')
  [ -n "$body" ] || { fail "main.js has no entry()"; return; }
  for want in 'const color = kindColor(q, t);' \
    'entry(space, q, title, st, t, inOpened = false, foldable = inOpened) {' \
    '.when(foldable, (el) => el.child(this.textLink(`ask-${q.id}-minimize`, "Minimize", t, (_e, cx) => this.foldQuestions(cx)))))' \
    '.when(!inOpened, (el) => el.child(this.openLink(space, q, t)));'; do
    case $body in *"$want"*) ;; *) fail "entry() does not have: $want" ;; esac
  done
  at_fold=$(printf '%s\n' "$body" | grep -n 'this.foldQuestions(cx)' | cut -d: -f1 | head -n 1)
  at_text=$(printf '%s\n' "$body" | grep -nF '.child(div().whitespace_normal().child(String(q.text ?? "")))' | cut -d: -f1 | head -n 1)
  [ -n "$at_fold" ] && [ -n "$at_text" ] && [ "$at_fold" -lt "$at_text" ] ||
    fail "entry() does not put Minimize on its header row, above the question's text: $body"
  [ "$(printf '%s\n' "$main" | grep -c 'this.foldQuestions(cx)')" = 1 ] ||
    fail "main.js minimizes the box other than from entry()'s header row"
  case $(printf '%s\n' "$body" | grep -F 'HAS_BUTTONS') in *foldQuestions*)
    fail "entry() gives Minimize to some kinds alone, in its choice between buttons and rows" ;; esac

  body=$(mod_method "$main" 'entryLine(')
  [ -n "$body" ] || { fail "main.js has no entryLine()"; return; }
  for want in 'const text = String(q.text ?? "").replace(/\s+/g, " ").trim();' \
    '.child(div().flex_none().text_size(11.5).text_color(t.dim).child(String(q.card ?? "")))' \
    '.text_color(kindColor(q, t))' '.child(WORDS.get(q.kind) ?? String(q.kind ?? ""))' \
    '.flex_1().min_w(0).truncate()' '.child(text)' \
    '.child(this.textLink("opened-expand", "Expand", t, (_e, cx) => this.unfoldQuestions(cx)));'; do
    case $body in *"$want"*) ;; *) fail "entryLine() does not have: $want" ;; esac
  done
  case $(mod_method "$main" 'unfoldQuestions(') in *'this.folded = null;'*) ;;
    *) fail "Expand does not show the whole box again" ;; esac
  case $(mod_method "$main" 'foldQuestions(') in *'this.folded = idsOf(ofCard(this.questions, open.card));'*) ;;
    *) fail "Minimize does not keep the IDs of the questions the box holds" ;; esac
  body=$(mod_method "$main" 'openedOf(')
  for want in 'const listed = ordered(questions);' 'const own = ofCard(listed, open.card);' \
    'entries: own.map((q) => this.entry(' 'answers.get(keyOf(open.space, q)) ?? null, t, true, !alone)),' \
    'const folded = mine && !alone && ' 'line: folded ? this.entryLine(own[0], t) : null,'; do
    case $body in *"$want"*) ;; *) fail "openedOf() does not have: $want" ;; esac
  done

  # opened.js draws the line in the box, in place of the entries and their
  # scroll area, and the entries when it is open.
  body=$(mod_function "$(grep -v '^ *//' "$dir/opened.js")" 'function conversation(' | sed 's/^ *//' | tr -d '\n')
  for want in '.when(o.folded, (box) => box.child(o.line))' \
    '.when(!o.folded, (box) => box.child(v_flex().id("opened-entries").max_h(320).overflow_y_scroll()'; do
    case $body in *"$want"*) ;; *) fail "conversation() does not have: $want" ;; esac
  done

  sample=$(awk '/^const SAMPLE = /{ on = 1 } on { print } on && /^};/{ exit }' "$dir/main.js")
  case $sample in
    *'{ card: "ABC-4", log: "asking", tab: "conversation", brief: "made", slices: "slice", folded: true, briefFolded: true }'*) ;;
    *) fail "the sample has no opened agent with its box and its brief minimized" ;;
  esac
  body=$(mod_method "$main" 'samples(')
  for want in 'const folded = s.folded === true && !alone;' 'folded,' 'line: folded ? this.entryLine(own[0], t) : null,' \
    'answers.get(keyOf(SAMPLE.space, q)) ?? null, t, true, !alone)),' 'briefFolded: s.briefFolded === true,'; do
    case $body in *"$want"*) ;; *) fail "samples() does not have: $want" ;; esac
  done
}

# The brief has Minimize at the end of its heading, beside Refresh, or Expand
# while it is minimized, and minimized it is its heading alone: Brief, how
# long ago it was made or Making a brief…, and Refresh, which still makes a
# new one. Task, So far, Now, why there is none and the slices are drawn
# after the heading, only while it is open.
case_opened_brief_minimizes() {
  local opened main body want line at_return
  opened=$(grep -v '^ *//' "$ROOT/herdr/mods/needs-you/opened.js")
  body=$(mod_function "$opened" 'function briefOf(')
  [ -n "$body" ] || { fail "opened.js has no briefOf()"; return; }
  for want in '.child(note))' '(_e, cx) => { if (!o.making) view.refreshBrief(cx); })' \
    '.child(link("opened-brief-fold", o.briefFolded ? "Expand" : "Minimize", t.muted,' \
    '(_e, cx) => view.foldBrief(!o.briefFolded, cx))));' 'if (o.briefFolded) return block;'; do
    case $body in *"$want"*) ;; *) fail "briefOf() does not have: $want" ;; esac
  done
  at_return=$(printf '%s\n' "$body" | grep -nF 'if (o.briefFolded) return block;' | cut -d: -f1 | head -n 1)
  for want in '.child(note))' 'view.refreshBrief(cx)' 'view.foldBrief('; do
    line=$(printf '%s\n' "$body" | grep -nF -- "$want" | cut -d: -f1 | head -n 1)
    [ -n "$line" ] && [ -n "$at_return" ] && [ "$line" -lt "$at_return" ] ||
      fail "briefOf() leaves $want out of the minimized brief: $body"
  done
  for want in 'parts.map(' '.child(o.why)' 'slicesOf(o, t)'; do
    line=$(printf '%s\n' "$body" | grep -nF -- "$want" | cut -d: -f1 | head -n 1)
    [ -n "$line" ] && [ -n "$at_return" ] && [ "$line" -gt "$at_return" ] ||
      fail "briefOf() draws $want in the minimized brief: $body"
  done
  main=$(needs_you_main)
  case $(mod_method "$main" 'foldBrief(') in *'this.briefFolded = on === true;'*) ;;
    *) fail "foldBrief() does not minimize and expand the brief" ;; esac
  case $(mod_method "$main" 'openedOf(') in *'briefFolded: mine && this.briefFolded,'*) ;;
    *) fail "openedOf() does not give whether the brief is minimized" ;; esac
}

# A new question opens a minimized question box again: the box stays one line
# only while every question listed for the card was in it when it was
# minimized, as fold.js, which node runs here, says. An answered question
# leaves it minimized, and an open box, with no IDs kept, is not minimized.
# main.js draws the box by that rule, and lookOpen() opens it for good once
# the rule no longer holds, so a question that comes and goes leaves it open.
case_opened_box_opens_for_a_new_question() {
  local out main
  out=$(fold_js '
console.log(stillFolded(["41"], ["41"]));
console.log(stillFolded(["41"], ["41", "pa1"]));
console.log(stillFolded(["41", "pa1"], ["pa1"]));
console.log(stillFolded(["41"], ["42"]));
console.log(stillFolded(null, ["41"]));') || { fail "$out"; return; }
  [ "$out" = 'true
false
true
false
false' ] || fail "stillFolded() does not keep the box minimized only while every question listed was in it: $out"
  ! grep -qE '^import |require\(|process\.' <<<"$(grep -v '^ *//' "$ROOT/herdr/mods/needs-you/fold.js")" ||
    fail "fold.js imports something, or reads the process it runs in, so node cannot run it as Herdr does"
  main=$(needs_you_main)
  grep -qxF 'import { stillFolded, standsAlone, tabTerminal } from "./fold.js";' <<<"$main" ||
    fail "main.js does not import stillFolded, standsAlone and tabTerminal from fold.js"
  case $(mod_method "$main" 'lookOpen(') in
    *'if (this.folded !== null && !stillFolded(this.folded, idsOf(ofCard(this.questions, open.card)))) {'*'this.folded = null;'*) ;;
    *) fail "lookOpen() does not open the box for good once a question it did not hold is listed" ;;
  esac
  case $(mod_method "$main" 'openedOf(') in *'stillFolded(this.folded, idsOf(own))'*) ;;
    *) fail "openedOf() does not draw the box minimized by stillFolded()" ;; esac
}

# While the open card's questions wait and its agent is not running, the
# question box stands alone in Conversation, in place of the terminal, as
# fold.js, which node runs here, says: for a parked card, and for one whose
# agent cannot be resumed, which task asks gives as running false and parked
# false. A question whose agent runs, one from an ocnus that gives no
# running, and a card with no question leave the terminal as it was.
# main.js works it out from the card's questions for the opened agent and
# for each of the sample's faces, which `herdr-app check` draws: ABC-17,
# parked, with its tab's shell and its box minimized before, and with no
# tab, and ABC-18, whose agent cannot be resumed.
case_opened_box_stands_alone_while_no_agent_runs() {
  local out main body want sample
  out=$(fold_js '
console.log(standsAlone([{ id: "48", running: false, parked: true }]));
console.log(standsAlone([{ id: "49", running: false, parked: false }]));
console.log(standsAlone([{ id: "48", running: false, parked: true }, { id: "pa1", running: false, parked: false }]));
console.log(standsAlone([{ id: "44", running: true, parked: false }]));
console.log(standsAlone([{ id: "48", running: false, parked: true }, { id: "pa1", running: true, parked: false }]));
console.log(standsAlone([{ id: "44" }]));
console.log(standsAlone([{ id: "48", parked: true }]));
console.log(standsAlone([]));
console.log(standsAlone(null));') || { fail "$out"; return; }
  [ "$out" = 'true
true
true
false
false
false
false
false
false' ] || fail "standsAlone() does not hold only while a question waits and none has its agent running: $out"
  main=$(needs_you_main)
  for name in openedOf samples; do
    case $(mod_method "$main" "$name(") in *'const alone = standsAlone(own);'*'alone,'*) ;;
      *) fail "$name() does not give opened.js whether the card's questions stand alone, by standsAlone()" ;; esac
  done
  sample=$(awk '/^const SAMPLE = /{ on = 1 } on { print } on && /^};/{ exit }' "$ROOT/herdr/mods/needs-you/main.js")
  for want in '{ card: "ABC-17", log: "parked", tab: "conversation", folded: true }' \
    '{ card: "ABC-17", log: "closed", tab: "conversation" }' '{ card: "ABC-18", log: "closed", tab: "conversation",' \
    'options: ["start one in Docker", "use the staging database", "stop here"], running: false, parked: false },' \
    '"ABC-18": "' 'parked: { stand: "review", word: "Asking", mark: "needs-human", terminal: "t17",' \
    'closed: { stand: "review", word: "Asking", mark: "needs-human", terminal: null,'; do
    case $sample in *"$want"*) ;; *) fail "the sample does not have: $want" ;; esac
  done
}

# The question box and the brief are open each time an agent is opened:
# lookOpen() opens both when another card opens, or none, and so do
# ← Needs you and Esc, by back(), and Next needing you, so that a card left
# and opened again within one look starts open too. The opened agent draws
# them minimized only for the card they were minimized on. Each card opens
# on Conversation, whichever tab showed before: init() starts there,
# lookOpen() goes back to it when another card opens, or none, and the
# opened agent shows it for a card other than the one last looked at.
case_opened_agent_starts_open_again() {
  local main body name want
  main=$(needs_you_main)
  case $(mod_method "$main" 'init(') in *'this.folded = null;'*'this.briefFolded = false;'*) ;;
    *) fail "init() does not start with the box and the brief open" ;; esac
  body=$(mod_method "$main" 'lookOpen(' | awk '/^    if \(key !== this.openKey\) \{$/{ on = 1 } on { print } on && /^    }$/{ exit }')
  [ -n "$body" ] || { fail "lookOpen() has no branch for another card opening"; return; }
  for want in 'this.folded = null;' 'this.briefFolded = false;' 'this.tab = "conversation";'; do
    case $body in *"$want"*) ;; *) fail "lookOpen() does not have, when another card opens: $want" ;; esac
  done
  case $(mod_method "$main" 'init(') in *'this.tab = "conversation";'*) ;;
    *) fail "init() does not start on Conversation" ;; esac
  case $(mod_method "$main" 'openedOf(') in *'tab: mine ? this.tab : "conversation",'*) ;;
    *) fail "openedOf() does not show Conversation for a card other than the one last looked at" ;; esac
  for name in back openNext; do
    case $(mod_method "$main" "$name(") in *'this.folded = null;'*'this.briefFolded = false;'*) ;;
      *) fail "$name() does not open the box and the brief" ;; esac
  done
  body=$(mod_method "$main" 'openedOf(')
  for want in 'const folded = mine && !alone && own.length > 0 && stillFolded(this.folded, idsOf(own));' \
    'briefFolded: mine && this.briefFolded,'; do
    case $body in *"$want"*) ;; *) fail "openedOf() does not have: $want" ;; esac
  done
}

# The opened agent's part of the needs-you mod's docs file,
# herdr/guide/mods/needs-you.md, says how to open an agent, what its header,
# brief, Conversation, Trace and Terminal show, how tall Conversation's
# questions get before they scroll, how Minimize and Expand fold them and the brief, what
# Esc does, and what shows for a step the card has not reached or its log
# has nothing for. It names linear place, which the
# slices under the brief come from. It names every key of the Trace, as the
# card's JSON gives them, read from the JSON itself, and Hand-offs, in its
# file on stuck and stopped agents,
# herdr/guide/hand-offs/stuck-agents.md, names the keys the card's JSON
# gives beside it.
case_herdr_readme_says_what_the_opened_agent_shows() {
  local doc=herdr/guide/mods/needs-you.md part handoffs want keys
  part=$(awk '/^## The opened agent$/{ on = 1; next } on && /^##/{ exit } on' "$ROOT/$doc")
  handoffs=$(cat "$ROOT/herdr/guide/hand-offs/stuck-agents.md")
  for want in stand word mark terminal pulls trace Merged Closed; do
    case $handoffs in *"\`$want\`"*) ;; *) fail "herdr/guide/hand-offs/stuck-agents.md does not name \`$want\`" ;; esac
  done
  [ -n "$part" ] || { fail "$doc has no part called The opened agent"; return; }
  for want in 'Brief me & open →' 'ocnus.open' 'header' 'Brief' 'Refresh' 'Conversation' 'Trace' 'Terminal' 'Esc' \
    '← Needs you' 'Next needing you →' 'not reached' 'not logged' 'No PR yet' 'Making a brief…' 'linear place' '320 px' \
    'Minimize' 'Expand' \
    'No agent is running for this card.' "Session ended: the card merged and ocnus's watch finished its task." \
    'Session ended: the card was closed, and ocnus put its tab away.'; do
    case $part in *"$want"*) ;; *) fail "The opened agent in $doc does not say: $want" ;; esac
  done
  demo; make_store
  q 'delete from handoffs'
  put 2026-01-01T10:00:00Z new done define
  put 2026-01-01T10:00:50Z define done plan
  out=$("$E" task log demo ABC-122 --json) || { fail "task log --json exited non-zero: $out"; return; }
  keys=$(j '[.trace | keys[]] + [.trace.steps[] | keys[]] + [.trace.steps[].passes[] | keys[]]
    + [.trace.steps[].passes[].stretches[] | keys[]] | unique | .[]')
  [ -n "$keys" ] || { fail "could not read the keys of the Trace: $out"; return; }
  for want in $keys; do
    case $part in *"\`$want\`"*) ;; *) fail "The opened agent in $doc does not name the key \`$want\`" ;; esac
  done
}

# A pull request's link shows by its short name: on GitHub its repo and
# number, as acme/api#7, unchanged, and on GitLab a merge request's
# project, by its full path with its subgroups, and its number, as
# acme/sub/api!12. Any other link shows whole. pullName reads no setting,
# since each link says which host it is on.
case_opened_pull_name_names_github_and_gitlab_links() {
  local body out
  [ -n "$NODE" ] || { fail "there is no node on the PATH the tests started with, and it takes one to run pullName"; return; }
  body=$(mod_function "$(cat "$ROOT/herdr/mods/needs-you/opened.js")" 'export function pullName(')
  [ -n "$body" ] || { fail "opened.js has no pullName"; return; }
  out=$({
    printf '%s\n' "$body"
    printf '%s\n' 'for (const u of ["https://github.com/acme/api/pull/7", "https://gitlab.com/acme/sub/api/-/merge_requests/12",' \
      '  "https://gitlab.com/acme/api/-/merge_requests/3", "https://example.com/acme/api"]) console.log(pullName(u));'
  } | "$NODE" --input-type=module 2>&1)
  [ "$out" = 'acme/api#7
acme/sub/api!12
acme/api!3
https://example.com/acme/api' ] || fail "pullName gave: $out"
}

# The opened agent has a third tab, Terminal, after Conversation and Trace,
# which shows the card's terminal over the whole tab, with no question box,
# in the one window Conversation lays over its slot. Which terminal each tab
# shows is tabTerminal() in fold.js, which node runs here: Trace none,
# Conversation none while its questions stand alone and otherwise the
# terminal, and Terminal the terminal task log gives, whatever the
# questions, so a running agent's while a question waits, and the tab's own
# shell while no agent runs and the tab is open. With none, as once the tab
# is closed, Terminal draws the same slot as Conversation, with its line.
# terminal() in main.js gives what tabTerminal() says, show() keeps
# "terminal", and leaving the card from any tab closes the window. The
# sample `herdr-app check` draws has Terminal on a card that asks, on a
# parked card with its tab's shell, on one with its tab closed and on a
# merged one.
case_opened_terminal_tab_shows_the_terminal_alone() {
  local dir=$ROOT/herdr/mods/needs-you out main opened body want name sample at_c at_tr at_te
  out=$(fold_js '
const asking = [{ id: "44", running: true, parked: false }];
const parked = [{ id: "48", running: false, parked: true }];
console.log(tabTerminal("terminal", "t4", asking));
console.log(tabTerminal("terminal", "t4", []));
console.log(tabTerminal("terminal", "t17", parked));
console.log(tabTerminal("conversation", "t17", parked));
console.log(tabTerminal("terminal", null, parked));
console.log(tabTerminal("terminal", "", asking));
console.log(tabTerminal("terminal", "t5", asking));
console.log(tabTerminal("trace", "t4", asking));
console.log(tabTerminal("conversation", "t4", asking));
console.log(tabTerminal("conversation", "t4", []));
console.log(tabTerminal("conversation", null, asking));') || { fail "$out"; return; }
  [ "$out" = 't4
t4
t17
null
null
null
t5
null
t4
t4
null' ] || fail "tabTerminal() does not give Terminal the terminal whatever the questions, Trace none, and Conversation none while its questions stand alone: $out"

  main=$(needs_you_main)
  grep -qxF 'import { stillFolded, standsAlone, tabTerminal } from "./fold.js";' <<<"$main" ||
    fail "main.js does not import tabTerminal from fold.js"
  case $(mod_method "$main" 'terminal(') in
    *'return tabTerminal(this.tab, this.log?.terminal, ofCard(this.questions, open.card));'*) ;;
    *) fail "terminal() does not give the terminal tabTerminal() says the tab showing has" ;; esac
  case $(mod_method "$main" 'show(') in
    *'this.tab = tab === "trace" || tab === "terminal" ? tab : "conversation";'*'place(this);'*) ;;
    *) fail "show() does not keep \"terminal\" and put the window where it goes" ;; esac
  for name in back openNext close; do
    case $(mod_method "$main" "$name(") in *'shut(this);'*) ;; *) fail "$name() does not close the terminal's window" ;; esac
  done

  opened=$(grep -v '^ *//' "$dir/opened.js")
  # Conversation, Trace and Terminal, in that order, each lit by its name.
  body=$(mod_function "$opened" 'function tabs(')
  at_c=$(printf '%s\n' "$body" | grep -nF '.child(tab("opened-tab-conversation", "Conversation", on === "conversation", "conversation"))' | cut -d: -f1)
  at_tr=$(printf '%s\n' "$body" | grep -nF '.child(tab("opened-tab-trace", "Trace", on === "trace", "trace"))' | cut -d: -f1)
  at_te=$(printf '%s\n' "$body" | grep -nF '.child(tab("opened-tab-terminal", "Terminal", on === "terminal", "terminal"))' | cut -d: -f1)
  [ -n "$at_c" ] && [ -n "$at_tr" ] && [ -n "$at_te" ] && [ "$at_c" -lt "$at_tr" ] && [ "$at_tr" -lt "$at_te" ] ||
    fail "tabs() does not draw Conversation, Trace and Terminal in that order, each lit by its own name: $body"
  # Terminal's body is the slot alone, the one Conversation draws.
  body=$(mod_function "$opened" 'export function opened(')
  case $body in *'if (o.tab === "terminal") body = slot(view, o, t);'*) ;;
    *) fail "opened() does not draw the slot alone as Terminal's body: $body" ;; esac
  case $(mod_function "$opened" 'function conversation(') in *'.child(slot(view, o, t));'*) ;;
    *) fail "conversation() does not draw the same slot() as Terminal" ;; esac
  [ "$(printf '%s\n' "$opened" | grep -c 'id("opened-slot")')" = 1 ] || fail "opened.js draws opened-slot other than in slot()"
  body=$(mod_function "$opened" 'function slot(')
  for want in 'v_flex().id("opened-slot").flex_1().min_h(0)' \
    '.when(o.measure, (el) => el.on_size_change((size, cx) => view.slotSized(size, cx)))' \
    'line = log.word === MERGED ? ENDED : log.word === CLOSED ? CLOSED_ENDED : NO_AGENT;'; do
    case $body in *"$want"*) ;; *) fail "slot() does not have: $want" ;; esac
  done
  case $body in *entries*) fail "slot() draws the card's questions: $body" ;; esac

  sample=$(awk '/^const SAMPLE = /{ on = 1 } on { print } on && /^};/{ exit }' "$dir/main.js")
  for want in '{ card: "ABC-4", log: "asking", tab: "terminal", brief: "made", slices: "slice" }' \
    '{ card: "ABC-17", log: "parked", tab: "terminal" }' '{ card: "ABC-17", log: "closed", tab: "terminal" }' \
    '{ card: "ABC-9", log: "merged", tab: "terminal",'; do
    case $sample in *"$want"*) ;; *) fail "the sample does not have: $want" ;; esac
  done
}
