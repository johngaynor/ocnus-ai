# Tests for what the recorder of the host (cli/lib/host.sh) reads of the
# agents: ocnus's agents apart from the rest, each agent's card, phase and
# step, whether it is working or waiting, and its time on the host and
# waiting on the model. The Mac's own tools are stand-ins (stub_host), and so
# is herdr-core (stub_core). Sourced by test/run.sh.

# What the host areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/host.sh"

# --- ocnus's agents apart from the rest ---------------------------------

# Two samples of mac_sample's Mac, 10 seconds apart, whose two cores are 40%
# busy, with 2438.25 MB of memory used, and the agent of t1 open: its shell
# is 77. ps prints $1 in sample 1 and $2 in sample 2, then no agent is open,
# so the recorder takes one reading. Each process's CPU time is in seconds,
# so 1 second of it over the 10 is 5% of the two cores.
agents_demo() {
  host_demo; recording_on
  mac_sample 1 1800000000; mac_sample 2 1800000010; host_no_agent 3
  host_tool 1 ps "$1"
  host_tool 2 ps "$2"
}

# The agent's shell, its harness and a test run under the harness are
# ocnus's. launchd, the terminals' server and Slack are not, so they
# count only in the rest, and the recorder's own CPU is in neither.
case_recorder_keeps_the_agents_apart() {
  local ps=$'    1     0  20480\n   60     1  30720\n   77    60   4096\n  500    77 409600\n  600   500 110592\n123456     1 921600'
  agents_demo "$ps" "$ps"
  agent_times 1 77 1.000 500 10.000 600 1.000
  # osascript is never asked for Slack's time, so a time for it is not counted.
  agent_times 2 77 1.000 500 11.500 600 1.500 123456 50.000
  record
  [ "$(host_rows)" = 1 ] || fail "expected 1 reading, got $(host_rows)"
  [ "$(osascript_pids 1)|$(osascript_pids 2)" = '77 500 600|77 500 600' ] ||
    fail "osascript was not asked for the agents' processes alone: $(cat "$TMP/osascript-args.log")"
  # 2 seconds of CPU, and 512 MB of RSS, of 2438.25 MB used.
  [ "$(host_sql 'select cpu_agents, mem_agents_mb, mem_rest_mb from readings;')" = '10.0|512|1926' ] ||
    fail "wrong share for the agents: $(agents_row)"
  # The rest is what was busy less the agents and the recorder, whose own
  # CPU is the case's own run. Each is rounded to 0.01, and cpu_busy and
  # cpu_agents are exact.
  grep -qx 1 <<<"$(host_sql 'select cpu_self > 0 and abs(cpu_rest - (cpu_busy - cpu_agents - cpu_self)) <= 0.0100001 from readings;')" ||
    fail "cpu_rest is not cpu_busy less cpu_agents and cpu_self: $(host_sql 'select cpu_busy, cpu_agents, cpu_self, cpu_rest from readings;')"
}

case_recorder_counts_a_new_process_under_an_agent() {
  agents_demo $'    1     0  20480\n   77     1   4096\n  500    77 409600' \
    $'    1     0  20480\n   77     1   4096\n  500    77 409600\n  700   500 102400'
  agent_times 1 77 1.000 500 10.000
  agent_times 2 77 1.000 500 10.500 700 1.000
  record
  # The harness's 0.5 seconds, and all of the new process's 1 second.
  [ "$(host_sql 'select cpu_agents, mem_agents_mb from readings;')" = '7.5|504' ] ||
    fail "did not count all of a new process's time: $(agents_row)"
}

# A test run, 600, and its child, 601, are both seen in sample 1, and both
# exit. 601 used 0.5 seconds more, and 600 waited for it; 600 used 0.5 more,
# and the harness, 500, waited for 600. So the harness's time holds their
# 4 seconds, 3 of them counted before, and its own 0.5.
case_recorder_counts_an_exited_process_once() {
  agents_demo $'    1     0  20480\n   77     1   4096\n  500    77 409600\n  600   500 10240\n  601   600 10240' \
    $'    1     0  20480\n   77     1   4096\n  500    77 409600'
  agent_times 1 77 1.000 500 10.000 600 2.000 601 1.000
  agent_times 2 77 1.000 500 14.500
  record
  [ "$(host_sql 'select cpu_agents from readings;')" = '7.5' ] ||
    fail "did not count the exited processes' time once: $(agents_row)"
}

# 610, under the harness, starts 700 and exits, and launchd takes 700 over.
# 610 used 0.5 seconds more, which the harness waited for and holds, with
# its own 0.2. 700 is no longer under the agent's terminal, so it counts in
# the rest from then on.
case_recorder_stops_counting_a_process_launchd_takes_over() {
  agents_demo $'    1     0  20480\n   77     1   4096\n  500    77 409600\n  610   500 10240\n  700   610 102400' \
    $'    1     0  20480\n   77     1   4096\n  500    77 409600\n  700     1 102400'
  agent_times 1 77 1.000 500 10.000 610 1.000 700 3.000
  agent_times 2 77 1.000 500 11.700
  record
  [ "$(osascript_pids 2)" = '77 500' ] || fail "osascript was asked for $(osascript_pids 2), not 77 500"
  [ "$(host_sql 'select cpu_agents, mem_agents_mb from readings;')" = '3.5|404' ] ||
    fail "counted the process launchd took over: $(agents_row)"
}

# A second tab, t2, holds only its shell, 88, whose time holds an agent that
# ran in it before. In sample 2 it starts an agent again, 800.
case_recorder_counts_a_tab_that_starts_again_once() {
  agents_demo $'    1     0  20480\n   77     1   4096\n  500    77 409600\n   88     1   4096' \
    $'    1     0  20480\n   77     1   4096\n  500    77 409600\n   88     1   4096\n  800    88 102400'
  local n
  for n in 1 2; do
    printf '%s\n' '{"terminals":[{"address":"t1","state":"live","labels":{"ocnus.space":"demo"}},{"address":"t2","state":"live","labels":{"ocnus.space":"demo"}}]}' \
      > "$TMP/host/$n/hc-ls.json"
  done
  cp "$TMP/host/1/hc-ls.json" "$TMP/hc-ls.json"
  printf '%s\n' '{"address":"t2","pid":88,"state":"live"}' > "$TMP/hc-get-t2.json"
  agent_times 1 77 1.000 500 10.000 88 30.000
  agent_times 2 77 1.000 500 10.500 88 30.000 800 2.000
  record
  [ "$(osascript_pids 1)|$(osascript_pids 2)" = '77 88 500|77 88 500 800' ] ||
    fail "osascript was not asked for both tabs' processes: $(cat "$TMP/osascript-args.log")"
  # The harness's 0.5 seconds and the new agent's 2, not the shell's 30.
  [ "$(host_sql 'select agents, cpu_agents from readings;')" = '2|12.5' ] ||
    fail "did not count the tab that started again once: $(host_sql 'select agents, cpu_agents from readings;')"
}

# osascript fails in sample 2, so neither that reading nor the next, which
# has no times to start from, can say what the agents used: each process
# would otherwise count all the time it has ever used.
case_recorder_leaves_the_agents_cpu_out_when_osascript_fails() {
  local ps=$'    1     0  20480\n   77     1   4096\n  500    77 409600'
  agents_demo "$ps" "$ps"
  mac_sample 3 1800000020; host_tool 3 ps "$ps"; host_no_agent 4
  agent_times 1 77 1.000 500 10.000
  rm -f "$TMP/host/2/osascript"
  agent_times 3 77 1.000 500 11.000
  record
  [ "$(host_sql "select group_concat(typeof(cpu_agents) || ':' || mem_agents_mb, ' ') from (select * from readings order by at);")" = 'null:404 null:404' ] ||
    fail "worked out the agents' CPU without the times: $(host_sql 'select at, cpu_agents, mem_agents_mb from readings;')"
}

case_recorder_keeps_the_rest_at_zero_or_more() {
  local ps=$'    1     0  20480\n   77     1   4096\n  500    77 3067904'
  agents_demo "$ps" "$ps"
  agent_times 1 77 1.000 500 10.000
  agent_times 2 77 1.000 500 30.000
  record
  # 20 seconds of the two cores' 20, beside 40% busy, and 3000 MB of RSS
  # beside 2438.25 MB used.
  [ "$(agents_row)" = '100.0|0.0|3000|0' ] || fail "the rest went below 0: $(agents_row)"
}

# --- each agent's card, phase and step --------------------------------------

# A write-up tab, ABC-1, on its card's plan step, and a build tab, named
# after its task, whose card task start has just started. Each has a tree of
# processes of its own: the shell, the harness and, for the build agent, a
# test run.
case_recorder_ties_each_agent_to_its_card_phase_and_step() {
  host_demo; recording_on
  handoff_row ABC-1 new done define
  handoff_row ABC-1 define done plan
  handoff_row ABC-2 start done build
  local n
  for n in 1 2; do
    work_sample "$n" $((1800000000 + 10 * (n - 1)))
    host_terminal "$n" t1 ABC-1 ABC-1 '77 1 4096' '500 77 409600'
    host_terminal "$n" t2 ABC-2 abc-2-export '88 1 4096' '800 88 204800' '801 800 102400'
  done
  host_no_agent 3
  agent_times 1 77 1.000 500 10.000 88 1.000 800 20.000 801 5.000
  agent_times 2 77 1.000 500 11.000 88 1.000 800 22.000 801 6.000
  record
  [ "$(host_rows)" = 1 ] || fail "expected 1 reading, got $(host_rows)"
  # 1 second, and 3, of the two cores' 20; 404 MB, and 304.
  [ "$(shares_of | tr '\n' ' ')" = 'ABC-1|write-up|plan|1|5.0|404 ABC-2|build|build|1|15.0|304 ' ] ||
    fail "wrong share for each agent: $(shares_of | tr '\n' ' ')"
  [ "$(host_sql 'select cpu_agents, mem_agents_mb, cores from readings;')" = '20.0|708|2' ] ||
    fail "wrong totals for the agents: $(host_sql 'select cpu_agents, mem_agents_mb, cores from readings;')"
  [ "$(shares_add_up)" = 1 ] || fail "the shares do not add up to the agents' totals: $(agents_row)"
}

# Under the build agent's harness, 800, a test run, 810, and its child, 811,
# exit, and the harness waited for them; a new process, 900, starts. Their
# time counts in ABC-2's share, and in no other: the harness's 4.5 seconds
# hold their 3 counted before, and the new one's 1 second is all its own.
case_recorder_counts_what_an_agent_ran_as_its_own() {
  host_demo; recording_on
  handoff_row ABC-1 define done plan
  handoff_row ABC-2 start done build
  work_sample 1 1800000000; work_sample 2 1800000010; host_no_agent 3
  host_terminal 1 t1 ABC-1 ABC-1 '77 1 4096' '500 77 409600'
  host_terminal 1 t2 ABC-2 abc-2-export '88 1 4096' '800 88 409600' '810 800 10240' '811 810 10240'
  host_terminal 2 t1 ABC-1 ABC-1 '77 1 4096' '500 77 409600'
  host_terminal 2 t2 ABC-2 abc-2-export '88 1 4096' '800 88 409600' '900 800 102400'
  agent_times 1 77 1.000 500 10.000 88 1.000 800 10.000 810 2.000 811 1.000
  agent_times 2 77 1.000 500 10.500 88 1.000 800 14.500 900 1.000
  record
  # ABC-1's harness used 0.5 seconds, and ABC-2's agent 2.5.
  [ "$(shares_of | tr '\n' ' ')" = 'ABC-1|write-up|plan|1|2.5|404 ABC-2|build|build|1|12.5|504 ' ] ||
    fail "did not count what the build agent ran as its own: $(shares_of | tr '\n' ' ')"
  [ "$(shares_add_up)" = 1 ] || fail "the shares do not add up to the agents' totals: $(agents_row)"
}

# ABC-1's write-up tab is still open after task start, beside its build tab,
# so its card is on the build step: the write-up agent is on no step of its
# phase. ABC-3's pull requests have merged, which is in no phase, and ABC-4
# has no hand-off. A tab that holds its shell alone has a share too, with
# open 0, so that the shares still add up.
case_recorder_leaves_out_a_step_outside_the_agents_phase() {
  host_demo; recording_on
  handoff_row ABC-1 define done plan
  handoff_row ABC-1 start done build
  handoff_row ABC-3 pr done merged
  local n
  for n in 1 2; do
    work_sample "$n" $((1800000000 + 10 * (n - 1)))
    host_terminal "$n" t1 ABC-1 ABC-1 '77 1 4096' '500 77 409600'
    host_terminal "$n" t2 ABC-1 abc-1-export '88 1 4096' '800 88 409600'
    host_terminal "$n" t3 ABC-3 abc-3-fix '99 1 4096' '900 99 409600'
    host_terminal "$n" t4 ABC-4 abc-4-new '66 1 4096'
  done
  host_no_agent 3
  record
  [ "$(shares_of | cut -d'|' -f1-4 | tr '\n' ' ')" = 'ABC-1|build|build|1 ABC-1|write-up|-|1 ABC-3|build|-|1 ABC-4|build|-|0 ' ] ||
    fail "gave an agent a step outside its phase: $(shares_of | tr '\n' ' ')"
  [ "$(host_sql 'select agents from readings;')" = 3 ] || fail "counted the tab with its shell alone as open: $(host_sql 'select agents from readings;')"
  [ "$(shares_add_up)" = 1 ] || fail "the shares do not add up to the agents' totals: $(agents_row)"
}

# The refresh step is the first step of the build phase: a build tab whose
# card task start has just started, with refresh next, is on it, and so is
# one whose refresh step asks the human. ABC-3's write-up tab, still open
# beside its build tab, is on no step of its phase.
case_recorder_counts_refresh_as_a_step_of_the_build_phase() {
  host_demo; recording_on
  handoff_row ABC-1 start done refresh
  handoff_row ABC-2 start done refresh
  handoff_row ABC-2 refresh needs-human
  handoff_row ABC-3 start done refresh
  local n
  for n in 1 2; do
    work_sample "$n" $((1800000000 + 10 * (n - 1)))
    host_terminal "$n" t1 ABC-1 abc-1-export '77 1 4096' '500 77 409600'
    host_terminal "$n" t2 ABC-2 abc-2-fix '88 1 4096' '800 88 409600'
    host_terminal "$n" t3 ABC-3 ABC-3 '99 1 4096' '900 99 409600'
  done
  host_no_agent 3
  record
  [ "$(shares_of | cut -d'|' -f1-4 | tr '\n' ' ')" = 'ABC-1|build|refresh|1 ABC-2|build|refresh|1 ABC-3|write-up|-|1 ' ] ||
    fail "did not count refresh as a step of the build phase alone: $(shares_of | tr '\n' ' ')"
}

# A card label that is not a card ID, as ocnus gives none, ties the
# agent to no card, so to no phase or step; its share is kept, so that the
# shares still add up. A lower-case one is a card's, in its usual form.
case_recorder_leaves_out_a_label_that_is_not_a_card() {
  host_demo; recording_on
  handoff_row ABC-5 define done plan
  local n
  for n in 1 2; do
    work_sample "$n" $((1800000000 + 10 * (n - 1)))
    host_terminal "$n" t1 'abc 1' 'abc 1' '77 1 4096' '500 77 409600'
    host_terminal "$n" t2 ABC- ABC- '88 1 4096' '800 88 409600'
    host_terminal "$n" t3 '' abc-3-fix '99 1 4096' '900 99 409600'
    host_terminal "$n" t4 abc-5 abc-5 '66 1 4096' '600 66 409600'
  done
  host_no_agent 3
  record
  [ "$(shares_of | cut -d'|' -f1-4 | tr '\n' ' ')" = '-|-|-|1 -|-|-|1 -|-|-|1 ABC-5|write-up|plan|1 ' ] ||
    fail "kept a label that is not a card: $(shares_of | tr '\n' ' ')"
  [ "$(shares_add_up)" = 1 ] || fail "the shares do not add up to the agents' totals: $(agents_row)"
}

# --- working or waiting -----------------------------------------------------

# Four terminals: t1's agent is taking its turn, t2's has ended its turn,
# t3's waits on the human in its tab, and t4's tab holds its shell alone,
# though hc still says it is working. Three agents are open: one working and
# two waiting. t4's is neither, and its share is not working.
case_recorder_counts_the_agents_working_and_waiting() {
  host_demo; recording_on
  local n
  for n in 1 2; do
    work_sample "$n" $((1800000000 + 10 * (n - 1)))
    HOST_STATUS=working host_terminal "$n" t1 ABC-1 abc-1-export '77 1 4096' '500 77 409600'
    HOST_STATUS=idle host_terminal "$n" t2 ABC-2 abc-2-fix '88 1 4096' '800 88 409600'
    HOST_STATUS=blocked host_terminal "$n" t3 ABC-3 abc-3-new '99 1 4096' '900 99 409600'
    HOST_STATUS=working host_terminal "$n" t4 ABC-4 abc-4-old '66 1 4096'
  done
  host_no_agent 3
  record
  [ "$(working_rows)" = '3|1|2' ] || fail "wrong agents working and waiting: $(working_rows)"
  [ "$(working_shares)" = 'ABC-1:1 ABC-2:0 ABC-3:0 ABC-4:0' ] || fail "wrong share working: $(working_shares)"
}

# An open agent that reports no status, as one that has not started its
# first turn, waits, and so does one that hit an error, or whose turn is
# done. The count follows each sample's statuses: t2 works in the second.
case_recorder_counts_an_agent_with_no_status_as_waiting() {
  host_demo; recording_on
  local n
  for n in 1 2 3; do
    work_sample "$n" $((1800000000 + 10 * (n - 1)))
    host_terminal "$n" t1 ABC-1 abc-1-export '77 1 4096' '500 77 409600'
    HOST_STATUS=error host_terminal "$n" t2 ABC-2 abc-2-fix '88 1 4096' '800 88 409600'
    HOST_STATUS=done host_terminal "$n" t3 ABC-3 abc-3-new '99 1 4096' '900 99 409600'
  done
  HOST_STATUS=working host_terminal 3 t4 ABC-4 abc-4-old '66 1 4096' '600 66 409600'
  jq -c '(.terminals[] | select(.address == "t2") | .status) = "working"' "$TMP/host/3/hc-ls.json" > "$TMP/ls" &&
    mv "$TMP/ls" "$TMP/host/3/hc-ls.json"
  host_no_agent 4
  record
  [ "$(working_rows | tr '\n' ' ')" = '3|0|3 4|2|2 ' ] || fail "wrong agents working and waiting: $(working_rows | tr '\n' ' ')"
  [ "$(working_shares)" = 'ABC-1:0 ABC-2:0 ABC-3:0 ABC-1:0 ABC-2:1 ABC-3:0 ABC-4:1' ] ||
    fail "wrong share working: $(working_shares)"
}

# The statuses are on the list of each space's terminals that the recorder
# asks hc for in every sample already, so it asks for nothing more: one ls
# of the space a sample, the last with none open, and one get of each
# terminal, the first time it is listed. Over two readings, with three
# terminals, two of them working.
case_recorder_asks_hc_no_more_than_before() {
  host_demo; recording_on
  local n want
  for n in 1 2 3; do
    work_sample "$n" $((1800000000 + 10 * (n - 1)))
    HOST_STATUS=working host_terminal "$n" t1 ABC-1 abc-1-export '77 1 4096' '500 77 409600'
    HOST_STATUS=idle host_terminal "$n" t2 ABC-2 abc-2-fix '88 1 4096' '800 88 409600'
    HOST_STATUS=working host_terminal "$n" t3 ABC-3 abc-3-new '99 1 4096' '900 99 409600'
  done
  host_no_agent 4
  : > "$TMP/hc-calls.log"
  record
  [ "$(working_rows | tr '\n' ' ')" = '3|2|1 3|2|1 ' ] || fail "wrong agents working and waiting: $(working_rows | tr '\n' ' ')"
  want=$(printf '%s\n' 'get t1 --json' 'get t2 --json' 'get t3 --json' \
    'ls --json --label ocnus.space=demo' 'ls --json --label ocnus.space=demo' \
    'ls --json --label ocnus.space=demo' 'ls --json --label ocnus.space=demo')
  [ "$(hc_calls | sort)" = "$want" ] || fail "asked hc more than before: $(diff <(printf '%s\n' "$want") <(hc_calls | sort))"
}

# --- each agent's time on the host and waiting on the model -----------------

# Samples 1 to $1 of mac_sample's Mac, 10 seconds apart from 1800000000,
# each with ABC-1's write-up agent on its plan step and ABC-2's build agent
# on its build step, and no agent in the sample after: $1 - 1 readings.
split_samples() {
  local n
  handoff_row ABC-1 define done plan
  handoff_row ABC-2 start done build
  for n in $(seq 1 "$1"); do
    work_sample "$n" $((1800000000 + 10 * (n - 1)))
    host_terminal "$n" t1 ABC-1 ABC-1 '77 1 4096' '500 77 409600'
    host_terminal "$n" t2 ABC-2 abc-2-export '88 1 4096' '800 88 409600'
  done
  host_no_agent $(($1 + 1))
}

# ABC-2's build agent's marks cover three readings: its tools run, it waits
# on the model, and it stops for the human, then is given a prompt again.
# Each reading's split gives, to the millisecond, its seconds on the host
# and waiting on the model, and with the rest they add up to the reading's.
# ABC-1's write-up agent has no marks, as one started in another harness,
# so it has no split.
case_recorder_splits_each_agents_time() {
  host_demo; recording_on
  split_samples 4
  host_marks ABC-2 build start 1799999990.000 prompt 1799999991.500 pre 1800000002.251 post 1800000007.125 \
    pre 1800000009.000 post 1800000012.500 stop 1800000015.000 prompt 1800000021.000 pre 1800000025.000
  record
  [ "$(host_rows)" = 3 ] || fail "expected 3 readings, got $(host_rows)"
  [ "$(splits_of)" = '1800000010|ABC-2|build|build|5.874|4.126|0.000 1800000020|ABC-2|build|build|2.500|2.500|5.000 1800000030|ABC-2|build|build|5.000|4.000|1.000' ] ||
    fail "did not split each reading of the agent's time: $(splits_of)"
  [ "$(host_sql "select count(*) from shares where card = 'ABC-2' and open = 1;")" = 3 ] ||
    fail "the agent was not open in each reading: $(shares_of | tr '\n' ' ')"
}

# Two tools run side by side, from 1 to 4 and from 2 to 6 seconds into the
# reading: on the host 5 seconds, not 7. A mark after a tool's end with no
# tool running, as when a tool's end is marked twice, leaves the count of
# tools at 0, so the next tool, from 7 to 7.5, is on the host.
case_recorder_counts_tools_run_side_by_side_once() {
  host_demo; recording_on
  split_samples 2
  host_marks ABC-2 build prompt 1799999999.000 pre 1800000001.000 pre 1800000002.000 post 1800000004.000 \
    post 1800000006.000 post 1800000006.500 pre 1800000007.000 post 1800000007.500 stop 1800000008.000
  record
  [ "$(splits_of)" = '1800000010|ABC-2|build|build|5.500|2.500|2.000' ] ||
    fail "did not count the tools run side by side once: $(splits_of)"
}

# A tool that asks for permission at 2 seconds runs once it is given, and
# ends at 6: from the ask to its end is the rest, as the human is asked.
case_recorder_counts_a_permission_wait_as_the_rest() {
  host_demo; recording_on
  split_samples 2
  host_marks ABC-2 build prompt 1799999999.000 pre 1800000001.000 ask 1800000002.000 post 1800000006.000 \
    pre 1800000007.000 post 1800000008.000
  record
  [ "$(splits_of)" = '1800000010|ABC-2|build|build|2.000|4.000|4.000' ] ||
    fail "did not count the wait for permission as the rest: $(splits_of)"
}

# ABC-2's agent was ended in the middle of a tool, with no end marked, and
# is continued: from its start it is the rest until its prompt, and its
# tools are counted from none. ABC-3's tab holds its shell alone, so it has
# no split, though it has marks.
case_recorder_starts_a_continued_session_from_the_rest() {
  host_demo; recording_on
  split_samples 2
  handoff_row ABC-3 start done build
  host_terminal 1 t3 ABC-3 abc-3-fix '99 1 4096'
  host_terminal 2 t3 ABC-3 abc-3-fix '99 1 4096'
  host_marks ABC-2 build start 1799999940.000 prompt 1799999941.000 pre 1799999950.000 \
    start 1799999999.000 prompt 1800000003.000 pre 1800000005.000 post 1800000006.000 stop 1800000008.000
  host_marks ABC-3 build prompt 1799999999.000 pre 1800000001.000 post 1800000002.000
  record
  [ "$(splits_of)" = '1800000010|ABC-2|build|build|1.000|4.000|5.000' ] ||
    fail "did not start the continued session from the rest: $(splits_of)"
}

# Each wait on the model, as started|ended|card|phase|step, to the
# millisecond, in order of its start, on one line.
waits_of() {
  host_sql "select printf('%.3f|%.3f|', started, ended) || card || '|' || phase || '|' || coalesce(step, '-')
    from model_waits order by started;" | tr '\n' ' ' | sed 's/ $//'
}

# ABC-2's build agent waits on the model five times over three readings.
# The first wait ends before the first reading's seconds, so no reading
# writes it. The second starts before them and ends in the first reading:
# it keeps its real start. The third starts once the last of two tools side
# by side has ended, and ends in the second reading, so it spans two. The
# fourth ends with the turn, and the fifth has not ended by the last
# reading. Three waits are written, each once, by the reading it ends in,
# with its card, phase and step. ABC-1's write-up agent has no marks, and no
# waits.
case_recorder_records_each_wait_on_the_model() {
  host_demo; recording_on
  split_samples 4
  host_marks ABC-2 build start 1799999980.000 prompt 1799999981.000 pre 1799999985.000 \
    post 1799999995.250 pre 1800000003.125 pre 1800000004.000 post 1800000005.000 post 1800000006.500 \
    pre 1800000014.750 post 1800000016.000 stop 1800000017.000 prompt 1800000025.000
  record
  [ "$(host_rows)" = 3 ] || fail "expected 3 readings, got $(host_rows)"
  [ "$(waits_of)" = '1799999995.250|1800000003.125|ABC-2|build|build 1800000006.500|1800000014.750|ABC-2|build|build 1800000016.000|1800000017.000|ABC-2|build|build' ] ||
    fail "did not record each wait on the model once, with its real start and end: $(waits_of)"
}
