# Tests for the test runs the host records (cli/lib/host.sh): each test
# run's share of an agent's reading, and the test runs themselves, as `tests
# run` records them. The Mac's own tools are stand-ins (stub_host), and so is
# herdr-core (stub_core). Sourced by test/run.sh.

# What the host areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/host.sh"

# --- each test run's share --------------------------------------------------

# ABC-2's test run, run 1, is its job, 810, under the build agent's harness,
# 800, and a child, 811. Its share is their CPU and memory, and the agent's
# share holds it too. Run 2's process, 4343, is under no terminal, so it has
# no share, and osascript is never asked about it.
case_recorder_names_the_test_runs_going() {
  host_demo; recording_on
  handoff_row ABC-2 start done build
  going_run 1799999995 810
  going_run 1799999995 4343
  local n
  for n in 1 2; do
    work_sample "$n" $((1800000000 + 10 * (n - 1)))
    printf '%5s %5s %6s\n' 4343 1 51200 >> "$TMP/host/$n/ps"
    host_terminal "$n" t2 ABC-2 abc-2-export '88 1 4096' '800 88 409600' '810 800 102400' '811 810 204800'
  done
  host_no_agent 3
  agent_times 1 88 1.000 800 20.000 810 2.000 811 1.000
  agent_times 2 88 1.000 800 21.000 810 3.000 811 3.000
  record
  [ "$(host_rows)" = 1 ] || fail "expected 1 reading, got $(host_rows)"
  # 3 seconds of the two cores' 20, and 300 MB.
  [ "$(run_shares_of)" = '1|1800000010|15.0|300' ] || fail "wrong share for the test run: $(run_shares_of)"
  # The harness's second, and the run's 3; 704 MB.
  [ "$(shares_of | tr '\n' ' ')" = 'ABC-2|build|build|1|20.0|704 ' ] ||
    fail "the agent's share does not hold the test run's: $(shares_of | tr '\n' ' ')"
  [ "$(shares_add_up)" = 1 ] || fail "the shares do not add up to the agents' totals: $(agents_row)"
  ! grep -q 4343 "$TMP/osascript-args.log" || fail "osascript was asked about a run under no terminal: $(cat "$TMP/osascript-args.log")"
  [ "$(host_sql 'select count(*) from test_runs where ended is null;')" = 2 ] || fail "ended a run that is going: $(test_runs)"
}

# ABC-2's test run, run 1, 810, is in the first two samples, and has ended
# by the third, as its row says: 7 seconds of CPU in all. 3 of them were
# used before the first sample, and the first reading counted 2. The second
# reading gets the rest, 2 seconds, with the most memory the run held. Run
# 3 started and ended between the second sample and the third, so that
# reading gets all its CPU, 1 second. The agent's share holds both: what its
# harness waited for, less what was counted. Run 2's process, 4343, was
# under no terminal, so it has no share, before its end or after. The third
# reading gives none of them anything, though each ended in the seconds the
# recorder looks back over.
case_recorder_counts_the_rest_of_a_run_that_ended() {
  host_demo; recording_on
  handoff_row ABC-2 start done build
  going_run 1799999995 810
  going_run 1799999995 4343
  local n
  for n in 1 2 3 4; do
    work_sample "$n" $((1800000000 + 10 * (n - 1)))
    if [ "$n" -le 2 ]; then
      printf '%5s %5s %6s\n' 4343 1 51200 >> "$TMP/host/$n/ps"
      host_terminal "$n" t2 ABC-2 abc-2-export '88 1 4096' '800 88 409600' '810 800 102400' '811 810 204800'
    else
      host_terminal "$n" t2 ABC-2 abc-2-export '88 1 4096' '800 88 409600'
    fi
  done
  host_no_agent 5
  echo "update test_runs set ended = 1800000015, secs = 20, cpu_secs = 7, mem_mb = 400 where id = 1;
    update test_runs set ended = 1800000015, secs = 20, cpu_secs = 30, mem_mb = 50 where id = 2;
    insert into test_runs (card, repo, started, ended, secs, cpu_secs, mem_mb, pid, cut)
      values ('ABC-2', 'web', 1800000012, 1800000014, 2, 1, 80, 900, 0);" > "$TMP/host/3/sql"
  agent_times 1 88 1.000 800 20.000 810 2.000 811 1.000
  agent_times 2 88 1.000 800 20.000 810 3.000 811 2.000
  agent_times 3 88 1.000 800 28.000
  agent_times 4 88 1.000 800 28.000
  record
  [ "$(host_rows)" = 3 ] || fail "expected 3 readings, got $(host_rows)"
  [ "$(run_shares_of)" = '1|1800000010|10.0|300 1|1800000020|10.0|400 3|1800000020|5.0|80' ] ||
    fail "did not give each run the rest of its CPU once, and the run under no terminal none: $(run_shares_of)"
  [ "$(shares_of 1800000020)" = 'ABC-2|build|build|1|15.0|404' ] ||
    fail "the agent's share does not hold the rest: $(shares_of 1800000020)"
  [ "$(host_sql 'select group_concat(cpu_secs || ":" || cut, " ") from (select * from test_runs order by id);')" = '7.0:0 30.0:0 1.0:0' ] ||
    fail "changed a run's row: $(test_runs)"
}

# --- test runs --------------------------------------------------------------

# Recording on, and the space demo with one repo, api, a git repo at
# $API, and the task's worktree of it at $WT, as `task start` makes it for
# the card ABC-2. The commands run here are named the card and space, as
# `task build` names them to its agent. The Mac's tools are the real ones
# but uname, so that `host on` runs, and time, which stub_time gives.
# $TMP/suite is a test command: it prints its second argument and the first
# line of its stdin, and exits with its first.
run_demo() {
  host_demo; recording_on
  run_repo
}

case_tests_run_records_a_test_run() {
  run_demo
  stub_time 12.34 3.00 1.00 209715200
  local out code=0 before after row
  before=$(date +%s)
  out=$(cd "$WT" && printf 'from stdin\n' | "$E" tests run "$TMP/suite" 3 'a line') || code=$?
  after=$(date +%s)
  [ "$code" = 3 ] || fail "exited $code, not 3 as the command did"
  [ "$out" = 'a line from stdin' ] || fail "did not print what the command printed, with its stdin: $out"
  case $(time_calls) in
    "-l -o $(host_dir)/run."*" $TMP/suite 3 a line") ;;
    *) fail "did not run the command under time -l, with its file in the host folder: $(time_calls)" ;;
  esac
  row=$(host_sql "select card, repo, started between $before and $after, ended between started and $after, secs, cpu_secs,
    mem_mb, typeof(watch_secs), watch_secs >= 0, pid > 0, cut from test_runs;")
  [ "$row" = 'ABC-2|api|1|1|12.34|4.0|200|real|1|1|0' ] || fail "wrong row: $(test_runs)"
  # time's file is gone with the run.
  [ -z "$(ls "$(host_dir)" | grep -v '^readings\.db')" ] || fail "left a file in the host folder: $(ls -A "$(host_dir)")"
  # From any folder in the worktree, and from the repo's own checkout, the
  # repo is api: the folder of its git common dir.
  mkdir -p "$WT/sub"
  (cd "$WT/sub" && "$E" tests run "$TMP/suite" 0 </dev/null >/dev/null) || fail "a run in a folder of the worktree exited non-zero"
  (cd "$API" && "$E" tests run "$TMP/suite" 0 </dev/null >/dev/null) || fail "a run in the repo's checkout exited non-zero"
  [ "$(host_sql 'select group_concat(card || " " || repo, ",") from test_runs;')" = 'ABC-2 api,ABC-2 api,ABC-2 api' ] ||
    fail "did not record each run as api's: $(test_runs)"
}

# Each run keeps a fingerprint of its command: the first 15 hex digits of
# the SHA-256 of its arguments, each ended by a NUL, as a number, so its text
# cannot be read back from it. The same command gets the same one, from the
# task's worktree and from the repo's own checkout. One argument changed, or
# the same words split into other arguments, gets another.
case_tests_run_keeps_a_fingerprint_of_its_command() {
  run_demo
  stub_time 1.00 0.50 0.10 1048576
  local want
  (cd "$WT" && "$E" tests run "$TMP/suite" 0 a b </dev/null >/dev/null) || fail "the first run exited non-zero"
  (cd "$WT" && "$E" tests run "$TMP/suite" 0 a b </dev/null >/dev/null) || fail "the second run exited non-zero"
  (cd "$API" && "$E" tests run "$TMP/suite" 0 a b </dev/null >/dev/null) || fail "the run in the repo's checkout exited non-zero"
  (cd "$WT" && "$E" tests run "$TMP/suite" 0 a c </dev/null >/dev/null) || fail "the run with another argument exited non-zero"
  (cd "$WT" && "$E" tests run "$TMP/suite" 0 'a b' </dev/null >/dev/null) || fail "the run with the words split otherwise exited non-zero"
  want=$((16#$(printf '%s\0' "$TMP/suite" 0 a b | /usr/bin/shasum -a 256 | cut -c1-15)))
  [ "$(host_sql 'select group_concat(typeof(cmd), " ") from (select cmd from test_runs order by id);')" = \
    'integer integer integer integer integer' ] || fail "a run's fingerprint is not a number: $(test_runs)"
  [ "$(host_sql 'select cmd from test_runs where id = 1;')" = "$want" ] ||
    fail "the fingerprint is not the start of the SHA-256 of the arguments, $want: $(test_runs)"
  [ "$(host_sql 'select count(distinct cmd) from test_runs where id <= 3;')" = 1 ] ||
    fail "the same command got another fingerprint: $(test_runs)"
  [ "$(host_sql 'select count(distinct cmd) from test_runs;')" = 3 ] ||
    fail "another command got the same fingerprint: $(test_runs)"
}

# A run that starts and ends between two readings, with no recorder going,
# is there too, with the peak time saw as its memory.
case_tests_run_records_a_run_between_two_readings() {
  run_demo
  stub_time 0.40 0.10 0.05 209715200
  (cd "$WT" && "$E" tests run "$TMP/suite" 0 </dev/null >/dev/null) || fail "tests run exited non-zero"
  [ "$(host_rows)" = 0 ] || fail "took a reading: $(host_rows)"
  [ "$(host_sql 'select secs, cpu_secs, mem_mb from test_runs;')" = '0.4|0.15|200' ] || fail "wrong row: $(test_runs)"
  [ -z "$(recorder_runs)" ] || fail "started the recorder: $(hc_calls)"
}

# time's peak is the largest process's. The run's processes held more than
# that at once: the job, 100 MB, and two workers under it, 300 MB each, as
# ps prints them while it runs. The most it saw is kept.
case_tests_run_keeps_the_most_memory_it_saw() {
  run_demo
  stub_time 1.00 0.50 0.10 209715200
  touch "$TMP/time-waits"
  { printf '#!/usr/bin/env bash\nT=%q\n' "$TMP"; cat <<'STUB'; } > "$TMP/bin/ps"
echo "$*" >> "$T/ps-calls.log"
job=$(cat "$T/time-pid" 2>/dev/null) || job=
[ -n "$job" ] || exit 0
printf '%5s %5s %6s\n' 1 0 20480 "$job" 1 102400 90001 "$job" 307200 90002 90001 307200
touch "$T/ps-saw-job"
STUB
  chmod +x "$TMP/bin/ps"
  (cd "$WT" && "$E" tests run "$TMP/suite" 0 </dev/null >/dev/null) || fail "tests run exited non-zero"
  [ -e "$TMP/ps-saw-job" ] || fail "never asked ps about the run's processes: $(cat "$TMP/ps-calls.log" 2>/dev/null)"
  grep -qx -- '-A -o pid=,ppid=,rss=' "$TMP/ps-calls.log" || fail "did not ask ps for each process's RSS: $(cat "$TMP/ps-calls.log")"
  [ "$(host_sql 'select mem_mb from test_runs;')" = 700 ] || fail "did not keep the most memory it saw: $(test_runs)"
}

# A TERM to `tests run` goes on to the command, and the row is finished.
case_tests_run_finishes_its_row_when_stopped() {
  run_demo
  stub_time 2.00 0.50 0.10 1048576
  cat > "$TMP/suite" <<EOF
#!/usr/bin/env bash
trap 'echo TERM > "$TMP/suite-got"; exit 143' TERM
: > "$TMP/suite-started"
while :; do sleep 0.1; done
EOF
  local pid code=0 n=0
  (cd "$WT" && exec "$E" tests run "$TMP/suite" </dev/null >/dev/null 2>&1) &
  pid=$!
  until [ -e "$TMP/suite-started" ] || [ "$n" -ge 200 ]; do sleep 0.05; n=$((n + 1)); done
  [ -e "$TMP/suite-started" ] || fail "the command did not start"
  kill -TERM "$pid"
  wait "$pid" || code=$?
  [ "$code" = 143 ] || fail "exited $code, not 143 as the command did"
  [ "$(cat "$TMP/suite-got" 2>/dev/null)" = TERM ] || fail "the TERM did not reach the command"
  [ "$(host_sql 'select ended >= started, secs, cpu_secs, cut from test_runs;')" = '1|2.0|0.6|0' ] ||
    fail "did not finish the row: $(test_runs)"
}

case_tests_run_runs_the_command_alone_while_recording_is_off() {
  run_demo
  "$E" host off >/dev/null 2>&1 || fail "host off exited non-zero"
  stub_time 1.00 0.50 0.10 1048576
  local out code=0
  out=$(cd "$WT" && printf 'in\n' | "$E" tests run "$TMP/suite" 4 off) || code=$?
  [ "$code" = 4 ] || fail "exited $code, not 4 as the command did"
  [ "$out" = 'off in' ] || fail "did not print what the command printed: $out"
  [ ! -e "$(host_dir)" ] || fail "made the host folder: $(ls -A "$(host_dir)")"
  [ -z "$(time_calls)" ] || fail "ran the command under time: $(time_calls)"
}

# Run $TMP/suite through `tests run`, with stdin, as run_demo leaves things
# but for $1, which says what is missing, and exit as it did.
run_outside() {
  cd "$WT" || return 99
  case $1 in
    'no card') unset OCNUS_CARD ;;
    'no space') unset OCNUS_SPACE ;;
    'not a card') export OCNUS_CARD='ABC 2' ;;
    'no such space') export OCNUS_SPACE=nope ;;
    'outside a repo') cd "$TMP/elsewhere" || return 99 ;;
    "another space's repo") cd "$TMP/other" || return 99 ;;
    'the env file')
      unset OCNUS_SPACE OCNUS_CARD
      printf 'OCNUS_SPACE=demo\nOCNUS_CARD=ABC-2\n' > "$(env_file)" ;;
  esac
  printf 'in\n' | "$E" tests run "$TMP/suite" 5 out
}

# With no card, a card or space ocnus would not give, or a folder that is
# not in one of the space's repos, the command runs as it is, and nothing is
# recorded. The env file cannot name the card and space either.
case_tests_run_records_nothing_outside_a_task() {
  run_demo
  stub_time 1.00 0.50 0.10 1048576
  mkdir -p "$TMP/elsewhere"
  git init -q -b main "$TMP/other"
  local out code how
  for how in 'no card' 'no space' 'not a card' 'no such space' 'outside a repo' "another space's repo" 'the env file'; do
    code=0
    out=$(run_outside "$how") || code=$?
    rm -f "$(env_file)"
    [ "$code" = 5 ] || fail "$how: exited $code, not 5 as the command did"
    [ "$out" = 'out in' ] || fail "$how: did not print what the command printed: $out"
  done
  [ "$(host_sql 'select count(*) from test_runs;')" = 0 ] || fail "recorded a run: $(test_runs)"
  [ -z "$(time_calls)" ] || fail "ran the command under time: $(time_calls)"
}

# --- keeping the Mac awake ----------------------------------------------------

# Wait until the stand-in caffeinate has been called $1 times, or fail after
# 10 seconds: `tests run` starts it in the background.
hold_calls() {
  local f=$TMP/caffeinate-calls.log n=0
  until [ -f "$f" ] && [ "$(grep -c '' "$f")" -ge "$1" ]; do
    [ "$n" -lt 200 ] || return 1
    sleep 0.05
    n=$((n + 1))
  done
}
# Wait until the stand-in caffeinate has ended its hold on the process $1, or
# fail after 10 seconds.
hold_ended() {
  local n=0
  until grep -qx -- "$1" "$TMP/caffeinate-ended.log" 2>/dev/null; do
    [ "$n" -lt 200 ] || return 1
    sleep 0.05
    n=$((n + 1))
  done
}
# The stand-in caffeinate's processes still going, a line each.
holds_going() {
  local all
  all=$(ps -A -o pid=,args= 2>/dev/null) || all=
  grep -F -- "$TMP/bin/caffeinate" <<< "$all" || true
}

# While the command runs, the wait for its turn in the test queue included,
# the Mac is held awake: caffeinate holds off idle sleep for as long as the
# process of `tests run`, $pid, is there. The suite waits on a file, as a run
# waiting its turn does. The hold is not that process's own child, so that a
# command that waits for all its children does not wait for it, and its CPU
# is not counted in the run's watch_secs.
case_tests_run_keeps_the_mac_awake_while_it_runs() {
  run_demo
  stub_time 1.00 0.50 0.10 1048576
  cat > "$TMP/suite" <<EOF
#!/usr/bin/env bash
: > "$TMP/suite-started"
until [ -e "$TMP/suite-go" ]; do sleep 0.05; done
echo let go
exit 3
EOF
  local pid code=0 n=0
  (cd "$WT" && exec "$E" tests run "$TMP/suite" </dev/null >"$TMP/out" 2>&1) &
  pid=$!
  until [ -e "$TMP/suite-started" ] || [ "$n" -ge 200 ]; do sleep 0.05; n=$((n + 1)); done
  [ -e "$TMP/suite-started" ] || fail "the command did not start"
  hold_calls 1 || fail "did not hold the Mac awake while the command waited"
  [ "$(caffeinate_calls)" = "-i -w $pid" ] || fail "did not hold off idle sleep for the process of tests run, $pid: $(caffeinate_calls)"
  [ ! -e "$TMP/caffeinate-ended.log" ] || fail "the hold ended while the command was still running"
  [ "$(cat "$TMP/caffeinate-parents.log")" != "$pid" ] || fail "the hold is a child of the process of tests run"
  touch "$TMP/suite-go"
  wait "$pid" || code=$?
  [ "$code" = 3 ] || fail "exited $code, not 3 as the command did"
  [ "$(cat "$TMP/out")" = 'let go' ] || fail "did not print what the command printed: $(cat "$TMP/out")"
  hold_ended "$pid" || fail "the hold did not end once tests run had"
  [ "$(host_sql 'select count(*) from test_runs where ended is not null;')" = 1 ] || fail "did not record the run: $(test_runs)"
}

# Every run gets the hold, recorded or not: in each of run_outside's ways,
# and with recording off, the stand-in is called for the process of `tests
# run`, and ends once that process has.
case_tests_run_keeps_the_mac_awake_unrecorded() {
  run_demo
  stub_time 1.00 0.50 0.10 1048576
  mkdir -p "$TMP/elsewhere"
  git init -q -b main "$TMP/other"
  local out code how runs=0 flag w pid
  for how in 'no card' 'no space' 'not a card' 'no such space' 'outside a repo' "another space's repo" 'the env file'; do
    code=0
    out=$(run_outside "$how") || code=$?
    rm -f "$(env_file)"
    [ "$code" = 5 ] || fail "$how: exited $code, not 5 as the command did"
    [ "$out" = 'out in' ] || fail "$how: did not print what the command printed: $out"
    runs=$((runs + 1))
  done
  [ "$(host_sql 'select count(*) from test_runs;')" = 0 ] || fail "recorded a run: $(test_runs)"
  "$E" host off >/dev/null 2>&1 || fail "host off exited non-zero"
  code=0
  out=$(cd "$WT" && printf 'in\n' | "$E" tests run "$TMP/suite" 4 off) || code=$?
  [ "$code" = 4 ] || fail "recording off: exited $code, not 4 as the command did"
  [ "$out" = 'off in' ] || fail "recording off: did not print what the command printed: $out"
  runs=$((runs + 1))
  [ -z "$(time_calls)" ] || fail "ran the command under time: $(time_calls)"
  hold_calls "$runs" || fail "did not hold the Mac awake for each of the $runs runs: $(caffeinate_calls)"
  [ "$(grep -cEx -- '-i -w [1-9][0-9]*' "$TMP/caffeinate-calls.log")" = "$runs" ] ||
    fail "did not hold off idle sleep for the process of each run: $(caffeinate_calls)"
  while read -r flag w pid; do
    hold_ended "$pid" || fail "the hold on $pid did not end once its tests run had"
  done < "$TMP/caffeinate-calls.log"
}

# The hold lasts no longer than the command: once `tests run` has ended,
# after a pass, a failure or a TERM, recorded and not, its hold has ended
# too, and no stand-in is left going.
case_tests_run_lets_the_mac_sleep_once_the_command_ends() {
  run_demo
  stub_time 1.00 0.50 0.10 1048576
  cat > "$TMP/loop" <<EOF
#!/usr/bin/env bash
trap 'exit 143' TERM
: > "$TMP/loop-started"
while :; do sleep 0.1; done
EOF
  chmod +x "$TMP/loop"
  local how want pid code n
  for how in recorded unrecorded; do
    [ "$how" = recorded ] || "$E" host off >/dev/null 2>&1 || fail "host off exited non-zero"
    for want in 0 3; do
      (cd "$WT" && exec "$E" tests run "$TMP/suite" "$want" </dev/null >/dev/null) &
      pid=$!
      code=0
      wait "$pid" || code=$?
      [ "$code" = "$want" ] || fail "$how: exited $code, not $want as the command did"
      hold_ended "$pid" || fail "$how: the hold did not end once tests run exited $want"
    done
    rm -f "$TMP/loop-started"
    (cd "$WT" && exec "$E" tests run "$TMP/loop" </dev/null >/dev/null 2>&1) &
    pid=$!
    n=0
    until [ -e "$TMP/loop-started" ] || [ "$n" -ge 200 ]; do sleep 0.05; n=$((n + 1)); done
    [ -e "$TMP/loop-started" ] || fail "$how: the command did not start"
    kill -TERM "$pid"
    code=0
    wait "$pid" || code=$?
    [ "$code" = 143 ] || fail "$how: exited $code, not 143 as the command did"
    hold_ended "$pid" || fail "$how: the hold did not end once tests run was stopped"
    [ "$how" = unrecorded ] || [ "$(host_sql 'select count(*) from test_runs where ended is not null;')" = 3 ] ||
      fail "did not record the runs: $(test_runs)"
  done
  [ "$(grep -c '' "$TMP/caffeinate-calls.log" 2>/dev/null)" = 6 ] || fail "did not hold the Mac awake for each run: $(caffeinate_calls)"
  [ -z "$(holds_going)" ] || fail "left a hold going: $(holds_going)"
}

# On Linux, and on a Mac with no caffeinate, the command runs as it does
# without the hold, recorded or not: its stdout, its stderr and its exit
# code are its own, and nothing else is printed. Recorded, bash 3.2 at times
# warns, `run_pending_traps: bad value in trap_list[15]`, as `tests run`
# stops its sampler with a TERM: that comes from recording, with or without
# the hold, so it is left out of stderr.
case_tests_run_runs_as_before_without_caffeinate() {
  run_demo
  stub_time 1.00 0.50 0.10 1048576
  mkdir -p "$TMP/elsewhere"
  cat > "$TMP/both" <<'EOF'
#!/usr/bin/env bash
line=
read -r line || true
echo "out $line"
echo "err $line" >&2
exit 6
EOF
  chmod +x "$TMP/both"
  local how where code err
  for how in Linux 'no caffeinate'; do
    if [ "$how" = Linux ]; then
      echo Linux > "$TMP/host/uname"
    else
      rm -f "$TMP/host/uname"
      hide_cmd caffeinate
    fi
    for where in "$WT" "$TMP/elsewhere"; do
      code=0
      (cd "$where" && printf 'in\n' | "$E" tests run "$TMP/both") >"$TMP/out" 2>"$TMP/err" || code=$?
      [ "$code" = 6 ] || fail "$how, in $where: exited $code, not 6 as the command did"
      [ "$(cat "$TMP/out")" = 'out in' ] || fail "$how, in $where: did not print the command's stdout alone: $(cat "$TMP/out")"
      err=$(grep -v ': warning: run_pending_traps: ' "$TMP/err") || err=
      [ "$err" = 'err in' ] || fail "$how, in $where: did not print the command's stderr alone: $(cat "$TMP/err")"
    done
  done
  [ -z "$(caffeinate_calls)" ] || fail "held the Mac awake: $(caffeinate_calls)"
  [ "$(host_sql 'select count(*) from test_runs;')" = 2 ] || fail "did not record the runs in the task's worktree: $(test_runs)"
}

# A run with no end whose process has gone, as after kill -9, is ended by
# the recorder at its next reading, as cut short, with the CPU the recorder
# counted of it as its CPU. api's, 610, under the agent's harness, used 2
# seconds before the first sample, and the first reading counted 1 more,
# and it has gone by the third sample. db's, 4242, was never seen, so the
# recorder counted none of it, and it has no CPU. web's, 620, whose process
# is still there, is left going.
case_recorder_ends_a_run_whose_process_went() {
  host_demo; recording_on
  local ps=$'    1     0  20480\n   77     1   4096\n  500    77 409600\n  610   500 10240\n  620   500 10240'
  mac_sample 1 1800000000; mac_sample 2 1800000010; mac_sample 3 1800000020; host_no_agent 4
  host_tool 1 ps "$ps"; host_tool 2 ps "$ps"
  host_tool 3 ps $'    1     0  20480\n   77     1   4096\n  500    77 409600\n  620   500 10240'
  agent_times 1 77 1.000 500 10.000 610 2.000 620 1.000
  agent_times 2 77 1.000 500 10.000 610 3.000 620 1.000
  agent_times 3 77 1.000 500 10.000 620 1.000
  host_sql "insert into test_runs (card, repo, started, pid, mem_mb) values
    ('ABC-2', 'api', 1799999990, 610, 300), ('ABC-2', 'web', 1799999995, 620, 100),
    ('ABC-2', 'db', 1799999990, 4242, 200);" >/dev/null
  record
  [ "$(host_sql "select repo || ':' || coalesce(ended, '-') || ':' || coalesce(secs, '-') || ':' || coalesce(cpu_secs, '-')
      || ':' || mem_mb || ':' || cut from test_runs order by id;" | tr '\n' ' ')" = \
    'api:1800000020:30.0:3.0:300:1 web:-:-:-:100:0 db:1800000010:20.0:-:200:1 ' ] ||
    fail "did not end the runs whose process went, and only them, with the CPU counted: $(test_runs)"
}

# What a test run never runs: no admin command, and nothing that reaches
# another machine. It writes nothing outside the host folder.
case_tests_run_runs_no_admin_or_network_command() {
  run_demo
  stub_time 1.00 0.50 0.10 1048576
  local before tool
  before=$(outside_host)
  (cd "$WT" && "$E" tests run "$TMP/suite" 0 </dev/null >/dev/null) || fail "tests run exited non-zero"
  [ "$(host_sql 'select count(*) from test_runs;')" = 1 ] || fail "did not record the run: $(test_runs)"
  for tool in sudo powermetrics wdutil curl ssh nc; do
    [ ! -e "$TMP/$tool-calls.log" ] || fail "ran $tool: $(cat "$TMP/$tool-calls.log")"
  done
  [ "$(outside_host)" = "$before" ] ||
    fail "wrote outside the host folder: $(diff <(printf '%s\n' "$before") <(outside_host))"
}
