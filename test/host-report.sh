# Tests for the report of the host (cli/lib/host.sh), `host report`: the
# host's numbers, the work, by step, phase and repo, where the steps' time
# went, and what the report leaves to its reader. The Mac's own tools are
# stand-ins (stub_host), and so is herdr-core (stub_core). Sourced by
# test/run.sh.

# What the host areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/host.sh"

# --- the report -------------------------------------------------------------

# A reading at $1 covering the $2 seconds before it, with the CPU busy $3,
# memory pressure $4, the disk free $5, and the recorder's own CPU $6, or
# none. It has no count of the agents working, as a reading from before they
# were counted.
reading() {
  host_sql "insert into readings (at, secs, agents, cpu_busy, mem_pressure, disk_free_pct, cpu_self)
    values ($1, $2, 1, $3, $4, $5, ${6:-NULL});" >/dev/null
}
# The report for the period $1, or none; fails when it exits non-zero.
report() {
  "$E" host report "$@" 2>&1 || fail "host report $* exited non-zero: $("$E" host report "$@" 2>&1)"
}

# --- the host's numbers -----------------------------------------------------

# The numbers a reading holds of the host, in the order the report gives
# them: CPU, memory, disk, network, and power and heat.
NUMBERS='cpu_busy cpu_system cpu_agents cpu_rest cpu_self cpu_p cpu_e
mem_pressure mem_used_mb mem_agents_mb mem_rest_mb compressed_mb swap_used_mb swap_ins swap_outs
disk_read_kb disk_write_kb disk_free_pct
net_in_kb net_out_kb net_wifi net_resent_pct wifi_rssi wifi_noise
on_battery low_power thermal'
# A reading at $1 covering the $2 seconds before it, on a Mac of 8 cores,
# with one agent open, and each of NUMBERS after them, in that order, NULL
# for one not read:
#   numbers_at <at> <secs> <cpu_busy> <cpu_system> ... <thermal>
numbers_at() {
  local at=$1 secs=$2 cols
  shift 2
  [ "$#" = 27 ] || { fail "numbers_at was given $# numbers, not 27: $*"; return; }
  # shellcheck disable=SC2086
  cols=$(echo $NUMBERS)
  host_sql "insert into readings (at, secs, agents, cores, ${cols// /, })
    values ($at, $secs, 1, 8, $(IFS=,; printf '%s' "$*"));" >/dev/null
}
# A reading at $1 covering the $2 seconds before it, with one agent open,
# and each column after them, as <column>=<value>; the rest were not read:
#   reading_with <at> <secs> [<column>=<value>...]
reading_with() {
  local cols='at, secs, agents' vals="$1, $2, 1" set
  shift 2
  for set in "$@"; do cols="$cols, ${set%%=*}" vals="$vals, ${set#*=}"; done
  host_sql "insert into readings ($cols) values ($vals);" >/dev/null
}
# The host's numbers in the report $1: its lines from the CPU's heading to
# the last of power and heat, with the blank lines between them.
numbers_of() {
  printf '%s\n' "$1" | awk '/^CPU, as a share of all cores/ { on = 1 } /^Power and heat:$/ { last = 1 } on && last && /^$/ { exit } on'
}
# A line of the host's numbers: its label, $1, and its figures, $2.
number_line() { printf '  %-19s%s\n' "$1" "$2"; }

# Three readings with every number set, and a fourth before the period,
# above or below each of them, which is not counted. The first covers 10
# seconds across the period's start, so 5 of them count, and the others 10
# and 30: 45 seconds recorded. Each average weighs a reading by its seconds
# in the period, so the busy CPU's 90, 30 and 50% average 50.0%, where the
# readings alone would give 56.7%. Each peak is the highest in one reading,
# or the lowest for the disk's free space and the Wi-Fi's signal. Each total
# adds what each reading grew by, the first's half of it, so 20480, 10240 and
# 51200 KB read are 70.0 MB. Each state says how long each value lasted.
case_report_sums_up_the_hosts_numbers() {
  report_demo
  # Each reading's numbers, a line for each heading, in NUMBERS' order:
  #   CPU: busy, system, the agents, the rest, recording, performance, efficiency
  #   memory: pressure, used, the agents, the rest, compressed, swap used, in, out
  #   disk: read, written, free; network: received, sent, Wi-Fi, sent again,
  #   signal, noise; power and heat: on battery, Low Power Mode, thermal state
  numbers_at $((NOW - 3595)) 10 \
    90 18 45 36 0.9 100 60 \
    4 16000 6000 10000 4000 2048 100 1000 \
    20480 1024 5 \
    40960 10240 1 12 -71 -84 \
    1 1 3
  numbers_at $((NOW - 100)) 10 \
    30 9 18 12 0.3 40 10 \
    2 9000 1500 7500 900 512 30 400 \
    10240 512 40 \
    2048 1024 1 0.3 -58 -92 \
    0 1 2
  numbers_at $((NOW - 60)) 30 \
    50 6 21 18 0.2 70 25 \
    1 12000 2400 9600 1200 1024 50 600 \
    51200 2560 41.5 \
    8192 3072 1 0.1 -55 -95 \
    0 0 0
  numbers_at $((NOW - 3700)) 10 \
    99 99 99 99 9.9 99 99 \
    4 99999 99999 99999 99999 99999 99999 99999 \
    99999 99999 1 \
    99999 99999 0 99 -99 -10 \
    1 1 3
  local out want
  out=$(report 1h)
  has_line "$out" '  recorded   45s of 1h 00m'
  want=$(
    echo "CPU, as a share of all cores' time:"
    number_line busy '50.0% on average, 90.0% at most'
    number_line system '8.0% on average, 18.0% at most'
    number_line 'the agents' '23.0% on average, 45.0% at most'
    number_line 'the rest' '18.7% on average, 36.0% at most'
    number_line recording '0.30% on average, 0.90% at most'
    number_line 'performance cores' '66.7% busy on average, 100.0% at most'
    number_line 'efficiency cores' '25.6% busy on average, 60.0% at most'
    echo
    echo 'Memory:'
    number_line pressure 'normal 30s, warning 10s, critical 5s'
    number_line used '11778 MB on average, 16000 MB at most'
    number_line 'the agents' '2600 MB on average, 6000 MB at most'
    number_line 'the rest' '9178 MB on average, 10000 MB at most'
    number_line compressed '1444 MB on average, 4000 MB at most'
    number_line 'swap used' '1024 MB on average, 2048 MB at most'
    number_line 'swapped in' '130 pages'
    number_line 'swapped out' '1500 pages'
    echo
    echo 'Disk:'
    number_line read '70.0 MB'
    number_line written '3.5 MB'
    number_line free '37.1% on average, 5.0% at the lowest'
    echo
    echo 'Network:'
    number_line received '30.0 MB'
    number_line sent '9.0 MB'
    number_line interface 'Wi-Fi 45s, another 0s'
    number_line 'sent again' '1.5% of TCP bytes on average, 12.0% at most'
    number_line 'Wi-Fi signal' '-57 dBm on average, -71 dBm at the lowest'
    number_line 'Wi-Fi noise' '-93 dBm on average, -84 dBm at most'
    echo
    echo 'Power and heat:'
    number_line power 'on battery 5s, on power 40s'
    number_line 'Low Power Mode' 'on 15s, off 30s'
    number_line 'thermal state' 'nominal 30s, fair 0s, serious 10s, critical 5s')
  [ "$(numbers_of "$out")" = "$want" ] ||
    fail "wrong numbers: $(diff <(printf '%s\n' "$want") <(numbers_of "$out"))"
  # They come after the days, a blank line before them, and before the work.
  case $out in
    *'By day:'*'  2026-11-29  recorded 45s, missing 59m 15s'$'\n\n'"CPU, as a share of all cores' time:"*'No step, phase or test run'*) ;;
    *) fail "the numbers are not between the days and the lists: $out" ;;
  esac
}

# Readings in each state, and with some not read: the first covers 10
# seconds across the period's start, of which 4 count, and in all 1m 54s
# is recorded. Each state's line says how long each value lasted, and how
# long it was not read, offline for the interface, when that is more than
# nothing. So each adds up to the time recorded.
case_report_says_how_long_each_state_lasted() {
  report_demo
  local at line got out
  reading_with $((NOW - 3596)) 10 mem_pressure=1 net_wifi=1 on_battery=0 low_power=0 thermal=0
  reading_with $((NOW - 1000)) 10 mem_pressure=2 net_wifi=0 on_battery=1 low_power=1 thermal=1
  reading_with $((NOW - 900)) 30 mem_pressure=4 on_battery=1 low_power=0 thermal=2
  for at in 500 480 460; do reading_with $((NOW - at)) 20 mem_pressure=1 net_wifi=1 thermal=3; done
  reading_with $((NOW - 100)) 10 net_wifi=1 on_battery=0 low_power=0
  out=$(report 1h)
  has_line "$out" '  recorded   1m 54s of 1h 00m'
  has_line "$out" "$(number_line pressure 'normal 1m 04s, warning 10s, critical 30s, not read 10s')"
  has_line "$out" "$(number_line interface 'Wi-Fi 1m 14s, another 10s, offline or not read 30s')"
  has_line "$out" "$(number_line power 'on battery 40s, on power 14s, not read 1m 00s')"
  has_line "$out" "$(number_line 'Low Power Mode' 'on 10s, off 44s, not read 1m 00s')"
  has_line "$out" "$(number_line 'thermal state' 'nominal 4s, fair 10s, serious 30s, critical 1m 00s, not read 10s')"
  for line in pressure interface power 'Low Power Mode' 'thermal state'; do
    got=$(printf '%s\n' "$out" | grep -E "^  $line  " | grep -oE '([0-9]+m )?[0-9]+s' |
      awk '{ if (/m/) { split($0, p, "m "); t += p[1] * 60 + p[2] } else t += $0 } END { print t + 0 }')
    [ "$got" = 114 ] || fail "$line adds up to ${got}s, not the 114 recorded: $out"
  done
}

# A Mac whose cores have no type, on a wired network, so with no Wi-Fi
# signal or noise, and a third reading whose vm_stat failed, so with no
# memory used, compressed or swapped, nor the rest's. A reading before the
# period holds what the others lack, and is not counted. A number no reading
# in the period holds says not read, never 0, and one some hold is summed up
# over those: 8000 and 4000 MB used, over 10 and 30 seconds, average 5000 MB,
# where counting the third as 0 would give 4000. A 0 that was read is 0.
case_report_shows_a_number_not_read_as_not_read() {
  report_demo
  local out
  numbers_at $((NOW - 300)) 10 \
    20 5 10 9.8 0.2 NULL NULL \
    1 8000 2000 6000 500 0 10 20 \
    1024 1024 50 \
    1024 1024 0 0.5 NULL NULL \
    0 0 0
  numbers_at $((NOW - 200)) 30 \
    40 10 20 19.8 0.2 NULL NULL \
    1 4000 2000 2000 300 0 20 40 \
    1024 1024 50 \
    1024 1024 0 0.5 NULL NULL \
    0 0 0
  numbers_at $((NOW - 100)) 10 \
    60 10 30 29.8 0.2 NULL NULL \
    1 NULL 2000 NULL NULL 0 NULL NULL \
    1024 1024 50 \
    1024 1024 0 0.5 NULL NULL \
    0 0 0
  reading_with $((NOW - 7200)) 10 cpu_p=50 cpu_e=50 wifi_rssi=-50 wifi_noise=-90
  out=$(report 1h)
  has_line "$out" "$(number_line 'performance cores' 'not read')"
  has_line "$out" "$(number_line 'efficiency cores' 'not read')"
  has_line "$out" "$(number_line 'Wi-Fi signal' 'not read')"
  has_line "$out" "$(number_line 'Wi-Fi noise' 'not read')"
  has_line "$out" "$(number_line interface 'Wi-Fi 0s, another 50s')"
  has_line "$out" "$(number_line used '5000 MB on average, 8000 MB at most')"
  has_line "$out" "$(number_line 'the rest' '3000 MB on average, 6000 MB at most')"
  has_line "$out" "$(number_line compressed '350 MB on average, 500 MB at most')"
  has_line "$out" "$(number_line 'swapped in' '30 pages')"
  has_line "$out" "$(number_line 'swapped out' '60 pages')"
  has_line "$out" "$(number_line 'swap used' '0 MB on average, 0 MB at most')"
}

case_report_takes_each_kind_of_period() {
  report_demo
  reading $((NOW - 1800)) 10 50 1 50
  reading $((NOW - 86400)) 10 50 1 50
  reading $((NOW - 9 * 86400)) 10 50 1 50
  reading $((NOW - 28 * 86400)) 10 50 1 50
  local out
  out=$(report 1h)
  has_line "$out" 'The host from 2026-11-29 11:00 to 2026-11-29 12:00 (1h)'
  has_line "$out" '  recorded   10s of 1h 00m'
  out=$(report 2d)
  has_line "$out" '  recorded   20s of 2d 00h'
  out=$(report)
  has_line "$out" 'The host from 2026-11-22 12:00 to 2026-11-29 12:00 (7d)'
  has_line "$out" '  recorded   20s of 7d 00h'
  out=$(report 30d)
  has_line "$out" '  recorded   40s of 30d 00h'
  out=$(report 2026-11-28)
  has_line "$out" 'The host from 2026-11-28 00:00 to 2026-11-29 00:00 (2026-11-28)'
  has_line "$out" '  recorded   10s of 1d 00h'
  out=$(report 2026-11-20..2026-11-28)
  has_line "$out" 'The host from 2026-11-20 00:00 to 2026-11-29 00:00 (2026-11-20..2026-11-28)'
  has_line "$out" '  recorded   20s of 9d 00h'
  # Today ends now.
  out=$(report 2026-11-29)
  has_line "$out" 'The host from 2026-11-29 00:00 to 2026-11-29 12:00 (2026-11-29)'
  has_line "$out" '  recorded   10s of 12h 00m'
  # A day is a local one: five hours behind UTC, 2026-11-28 starts at 05:00
  # UTC, so it holds the reading at noon UTC, and not the one the next day.
  export TZ=XST+5
  out=$(report 2026-11-28)
  has_line "$out" 'The host from 2026-11-28 00:00 to 2026-11-29 00:00 (2026-11-28)'
  has_line "$out" '  recorded   10s of 1d 00h'
  out=$(report 2026-11-29)
  has_line "$out" 'The host from 2026-11-29 00:00 to 2026-11-29 07:00 (2026-11-29)'
  has_line "$out" '  recorded   10s of 7h 00m'
}

case_report_refuses_a_period_it_cannot_read() {
  report_demo
  reading $((NOW - 100)) 10 50 1 50
  local p out code before
  before=$(machine_snapshot)
  for p in 2026-02-30 2026-13-01 2026-1-5 0d 07d 7w 1.5h 1d2h yesterday 2026-11-29..2026-11-01 2026-11-01..2026-02-30 2027-01-01; do
    code=0
    out=$("$E" host report "$p" 2>&1) || code=$?
    [ "$code" = 1 ] || fail "host report $p exited $code, not 1: $out"
    case $out in
      *"'$p' is not a period"* | *"is not a date like"* | *"ends before it starts"* | *"has not started yet"*) ;;
      *) fail "host report $p did not say why: $out" ;;
    esac
  done
  code=0
  out=$("$E" host report 7d 1h 2>&1) || code=$?
  [ "$code" = 1 ] || fail "host report with two periods exited $code, not 1: $out"
  [ "$(machine_snapshot)" = "$before" ] || fail "a refused report changed the machine"
}

case_report_shows_time_with_no_readings_as_missing() {
  report_demo
  # Two hours of readings on 2026-11-28, from 09:00 to 11:00.
  host_sql "with recursive r(at) as (select $((NOW - 86400 - 3 * 3600 + 10))
      union all select at + 10 from r where at < $((NOW - 86400 - 3600)))
    insert into readings (at, secs, agents, cpu_busy, mem_pressure, disk_free_pct) select at, 10, 1, 20, 1, 50 from r;" >/dev/null
  local out
  out=$(report 2026-11-28)
  has_line "$out" '  recorded   2h 00m of 1d 00h'
  has_line "$out" '  missing    22h 00m, shown as missing, not idle: no reading was taken then'
  has_line "$out" '  2026-11-28  recorded 2h 00m, missing 22h 00m'
  # A day with no reading is missing all through.
  out=$(report 2d)
  has_line "$out" '  2026-11-27  recorded 0s, missing 12h 00m'
  has_line "$out" '  2026-11-28  recorded 2h 00m, missing 22h 00m'
  has_line "$out" '  2026-11-29  recorded 0s, missing 12h 00m'
}

case_report_with_no_readings_says_so() {
  report_demo
  reading $((NOW - 30 * 86400)) 10 50 1 50
  local out
  out=$(report)
  has_line "$out" 'No readings of this machine from 2026-11-22 12:00 to 2026-11-29 12:00 (7d): all 7d 00h of it is missing.'
  case $out in *"Recording is on"*) ;; *) fail "did not say recording is on: $out" ;; esac
}

case_report_when_recording_is_off_says_so() {
  export TZ=UTC
  host_demo
  host_tool 1 date "$NOW"
  local out
  out=$(report)
  case $out in "Recording is off, so there are no readings"*"ocnus host on") ;; *) fail "did not say recording is off: $out" ;; esac
  [ ! -e "$(host_dir)" ] || fail "made the host folder"
}

# Recording's own CPU: 0.2% over 10 seconds and 0.4% over 30, so 0.35% on
# average over the 40 seconds it was read, and 0.40% at most in one reading.
# The third reading has none, so it counts in neither.
case_report_says_what_recording_cost() {
  report_demo
  reading $((NOW - 100)) 10 50 1 50 0.2
  reading $((NOW - 70)) 30 50 1 50 0.4
  reading $((NOW - 40)) 10 50 1 50
  local out
  out=$(report 1h)
  has_line "$out" "$(number_line recording '0.35% on average, 0.40% at most')"
  # On 4 cores, the recorder used 0.56 seconds of CPU over the 40 recorded,
  # and watching the test runs in the period 0.8: 1.36 of 160 core-seconds.
  # A run before the period does not count. No reading holds the watching,
  # so the most in one reading is still the recorder's own.
  host_sql 'update readings set cores = 4;' >/dev/null
  host_test_run ABC-1 api $((NOW - 300)) 60 30 500 0.5
  host_test_run ABC-1 web $((NOW - 200)) 60 30 500 0.3
  host_test_run ABC-1 api $((NOW - 7200)) 60 30 500 50
  out=$(report 1h)
  has_line "$out" "$(number_line recording '0.85% on average, 0.40% at most')"
}

# A store whose test runs are from before they kept a fingerprint has no
# column for it. The report reads it as it is, the test run in it too, and
# changes nothing in it. Nor does it change one whose readings have none of
# the columns added since the first, from before the network and the power
# and heat were recorded: those say not read, and the rest is summed up. The
# next test run adds the columns. Nor one from before the readings counted
# the cores, and before the test runs and the splits, which has no table of
# either: the steps' and the phases' CPU time is not read, no test run was
# recorded, and no step was split.
case_report_reads_an_older_store() {
  report_demo
  local out schema label want
  local older='create table readings (at integer not null, secs integer not null, agents integer not null,
      cpu_busy real, cpu_system real, cpu_p real, cpu_e real, cpu_self real, cpu_agents real, cpu_rest real,
      mem_pressure integer, mem_used_mb integer, mem_agents_mb integer, mem_rest_mb integer,
      swap_used_mb integer, swap_ins integer, swap_outs integer, compressed_mb integer,
      disk_read_kb integer, disk_write_kb integer, disk_free_pct real);
    create index readings_at on readings (at);'
  host_sql "drop table test_runs;
    create table test_runs (id integer primary key, card text not null, repo text not null,
      started integer not null, ended integer, secs real, cpu_secs real,
      mem_mb integer, watch_secs real, pid integer, cut integer not null default 0);
    insert into test_runs (card, repo, started, ended, secs, cpu_secs, mem_mb, pid)
      values ('ABC-1', 'api', $((NOW - 300)), $((NOW - 288)), 12, 4, 300, 99999);" >/dev/null
  reading $((NOW - 100)) 10 50 1 50
  schema=$(sqlite3 -init /dev/null "$(host_db)" .schema 2>&1)
  out=$(report 1h)
  has_line "$out" '  recorded   10s of 1h 00m'
  has_line "$out" "$(work_line api '1 run, 12s in all, 12s on average, 12s at the longest; CPU time 4s; memory 300 MB at most')"
  [ "$(sqlite3 -init /dev/null "$(host_db)" .schema 2>&1)" = "$schema" ] ||
    fail "the report changed the store: $(diff <(printf '%s\n' "$schema") <(sqlite3 -init /dev/null "$(host_db)" .schema 2>&1))"
  host_sql "drop table readings; $older" >/dev/null
  reading $((NOW - 100)) 10 50 1 50
  schema=$(sqlite3 -init /dev/null "$(host_db)" .schema 2>&1)
  out=$(report 1h)
  has_line "$out" '  recorded   10s of 1h 00m'
  has_line "$out" "$(number_line busy '50.0% on average, 50.0% at most')"
  has_line "$out" "$(number_line pressure 'normal 10s, warning 0s, critical 0s')"
  has_line "$out" "$(number_line free '50.0% on average, 50.0% at the lowest')"
  for label in received sent interface 'sent again' 'Wi-Fi signal' 'Wi-Fi noise' power 'Low Power Mode' 'thermal state'; do
    has_line "$out" "$(number_line "$label" 'not read')"
  done
  [ "$(sqlite3 -init /dev/null "$(host_db)" .schema 2>&1)" = "$schema" ] ||
    fail "the report changed the older readings: $(diff <(printf '%s\n' "$schema") <(sqlite3 -init /dev/null "$(host_db)" .schema 2>&1))"
  run_repo
  stub_time 1.00 0.50 0.10 1048576
  (cd "$WT" && "$E" tests run "$TMP/suite" 0 </dev/null >/dev/null) || fail "tests run exited non-zero"
  [ "$(host_sql 'select group_concat(typeof(cmd), " ") from (select cmd from test_runs order by id);')" = 'null integer' ] ||
    fail "did not add the fingerprint: $(test_runs)"
  [ "$(host_sql "select count(*) from pragma_table_info('readings') where name in ('net_in_kb', 'thermal');")" = 2 ] ||
    fail "did not add the readings' columns: $(sqlite3 -init /dev/null "$(host_db)" .schema 2>&1)"
  host_sql "drop table readings; drop table test_runs; drop table run_shares; drop table splits; drop table model_waits;
    $older" >/dev/null
  # run_repo took the stand-in date away, for the test run: now is NOW again.
  printf '#!/usr/bin/env bash\n[ "$*" != +%%s ] || { echo %s; exit 0; }\nexec /bin/date "$@"\n' "$NOW" | stand_in "$TMP/bin/date"
  reading $((NOW - 100)) 10 50 1 50
  share_in $((NOW - 100)) ABC-1 build build 20 500
  schema=$(sqlite3 -init /dev/null "$(host_db)" .schema 2>&1)
  out=$(report 1h)
  want=$(
    echo 'Steps:'
    work_line build '1 card, 10s in all, 10s on average, 10s at the longest; CPU time not read; memory 500 MB at most'
    echo 'Phases:'
    work_line build '1 card, 10s in all, 10s on average, 10s at the longest; CPU time not read; memory 500 MB at most'
    echo 'Test runs:'
    echo '  none recorded')
  [ "$(report_from "$out" 'Steps:')" = "$want" ] ||
    fail "wrong work from a store with no cores or test runs: $(diff <(printf '%s\n' "$want") <(report_from "$out" 'Steps:'))"
  want=$(echo "$SPLIT_HEAD"; echo "  no step was split, as $NO_SPLIT")
  [ "$(report_from "$out" "$SPLIT_HEAD")" = "$want" ] ||
    fail "did not say no step was split in a store with no splits: $(report_from "$out" "$SPLIT_HEAD")"
  [ "$(sqlite3 -init /dev/null "$(host_db)" .schema 2>&1)" = "$schema" ] ||
    fail "the report changed the store with no test runs: $(diff <(printf '%s\n' "$schema") <(sqlite3 -init /dev/null "$(host_db)" .schema 2>&1))"
}

# --- the work, by step, phase and repo --------------------------------------

# A reading at $1 covering the 10 seconds before it, on a Mac of 4 cores,
# with one agent, whose share is the card $2, the phase $3 and the step $4,
# at $5% of the cores and $6 MB.
#   share_at <at> <card> <phase> <step> <cpu> <mem>
share_at() {
  host_sql "insert into readings (at, secs, agents, cores) values ($1, 10, 1, 4);
    insert into shares (at, card, phase, step, open, cpu, mem_mb)
      values ($1, nullif('$2', ''), nullif('$3', ''), nullif('$4', ''), 1, $5, $6);" >/dev/null
}
# The report $1's lines from the heading $2 to the blank line that ends its
# part, or to the end.
report_from() { printf '%s\n' "$1" | sed -n "/^$2\$/,/^\$/{/^\$/!p;}"; }
# A number of seconds under an hour, as the report words it: 50s, 1m 04s.
took() { if [ "$1" -lt 60 ]; then echo "${1}s"; else printf '%dm %02ds\n' $(($1 / 60)) $(($1 % 60)); fi; }

# 12 steps, across 6 cards and both phases. Step i has i readings of 10
# seconds, so it was open for 10i seconds; it used 5i% of the 4 cores, 2i
# seconds of CPU time a reading, and held 100 * (13 - i) MB in its first
# reading, 50 less in the rest. ABC-6's build phase holds two steps, build
# and review, so it was open for 110 + 120 seconds. In the first reading of
# its review step, a second tab of ABC-6 is in that step too: the reading
# counts once, and their CPU and memory add up. A reading whose agents were
# not open, a shell alone in each tab, counts for nothing, ABC-7's pr step
# included. Each step and phase is summed up, never card by card, in the
# order the steps go, which is not the order of their size: plan has 5
# cards of 10 to 90 seconds, CPU time 2 * (1 + 9 + 25 + 49 + 81) seconds;
# build 6 cards of 20 to 110 seconds, 410 in all; review ABC-6 alone.
case_report_sums_up_steps_and_phases_by_kind() {
  report_demo
  local i j card phase step at out want
  for i in 1 2 3 4 5 6 7 8 9 10 11 12; do
    card=ABC-$(((i + 1) / 2)) phase=write-up step=plan
    [ $((i % 2)) = 1 ] || phase=build step=build
    [ "$i" -lt 11 ] || { card=ABC-6 phase=build step=build; }
    [ "$i" != 12 ] || step=review
    for j in $(seq 0 $((i - 1))); do
      share_at $((NOW - 3600 + 120 * i + 10 * j)) "$card" "$phase" "$step" $((5 * i)) $((100 * (13 - i) - (j > 0 ? 50 : 0)))
    done
  done
  share_in $((NOW - 3600 + 120 * 12)) ABC-6 build review 5 100
  at=$((NOW - 600))
  share_at "$at" ABC-7 build pr 90 9000
  share_in "$at" ABC-1 write-up plan 90 9000
  host_sql "update shares set open = 0 where at = $at;" >/dev/null
  out=$(report 1h)
  want=$(
    echo 'Steps:'
    work_line plan '5 cards, 4m 10s in all, 50s on average, 1m 30s at the longest; CPU time 5m 30s; memory 1200 MB at most'
    work_line build '6 cards, 6m 50s in all, 1m 08s on average, 1m 50s at the longest; CPU time 11m 22s; memory 1100 MB at most'
    work_line review '1 card, 2m 00s in all, 2m 00s on average, 2m 00s at the longest; CPU time 4m 50s; memory 200 MB at most'
    echo 'Phases:'
    work_line write-up '5 cards, 4m 10s in all, 50s on average, 1m 30s at the longest; CPU time 5m 30s; memory 1200 MB at most'
    work_line build '6 cards, 8m 50s in all, 1m 28s on average, 3m 50s at the longest; CPU time 16m 12s; memory 1100 MB at most'
    echo 'Test runs:'
    echo '  none recorded')
  [ "$(report_from "$out" 'Steps:')" = "$want" ] ||
    fail "wrong steps and phases: $(diff <(printf '%s\n' "$want") <(report_from "$out" 'Steps:'))"
  # They come after the host's numbers, a blank line before them.
  case $out in *'By day:'*'2026-11-29  recorded 13m 10s'*'  thermal state'*$'\n\nSteps:\n'*) ;;
    *) fail "the steps and phases are not after the host's numbers: $out" ;; esac
  case $out in *'No step, phase or test run'*) fail "said there was no step, phase or test run: $out" ;; esac
  case $out in *ABC-*) fail "named a card: $(printf '%s\n' "$out" | grep -F ABC-)" ;; esac
}

# Readings with no share, a share that names no work, and a step and a test
# run outside the period: no step, phase or test run was recorded in it. In
# a period that holds them, each kind has its line, and with the test run
# alone, the steps and the phases say none was recorded.
case_report_says_when_no_work_was_recorded() {
  report_demo
  reading $((NOW - 100)) 10 50 1 50
  share_at $((NOW - 90)) '' '' '' 20 500
  share_at $((NOW - 7200)) ABC-1 build build 20 500
  host_test_run ABC-1 api $((NOW - 7100)) 12 4 300
  local out want
  out=$(report 1h)
  has_line "$out" '  recorded   20s of 1h 00m'
  has_line "$out" 'No step, phase or test run was recorded in this period.'
  case $out in *'Steps:'* | *'Phases:'* | *'Test runs:'*) fail "listed steps, phases or test runs: $out" ;; esac
  out=$(report 3h)
  want=$(
    echo 'Steps:'
    work_line build '1 card, 10s in all, 10s on average, 10s at the longest; CPU time 8s; memory 500 MB at most'
    echo 'Phases:'
    work_line build '1 card, 10s in all, 10s on average, 10s at the longest; CPU time 8s; memory 500 MB at most'
    echo 'Test runs:'
    work_line api '1 run, 12s in all, 12s on average, 12s at the longest; CPU time 4s; memory 300 MB at most')
  [ "$(report_from "$out" 'Steps:')" = "$want" ] ||
    fail "wrong steps, phases and test runs: $(diff <(printf '%s\n' "$want") <(report_from "$out" 'Steps:'))"
  # With test runs alone, the steps and phases say none was recorded.
  host_sql 'delete from shares;' >/dev/null
  out=$(report 3h)
  want=$(
    echo 'Steps:'; echo '  none recorded'
    echo 'Phases:'; echo '  none recorded'
    echo 'Test runs:'
    work_line api '1 run, 12s in all, 12s on average, 12s at the longest; CPU time 4s; memory 300 MB at most')
  [ "$(report_from "$out" 'Steps:')" = "$want" ] ||
    fail "did not say no step or phase was recorded: $(diff <(printf '%s\n' "$want") <(report_from "$out" 'Steps:'))"
  case $out in *'No step, phase or test run'*) fail "said nothing was recorded: $out" ;; esac
}

# 12 test runs, of 3 cards and 2 repos, each started a minute after the one
# before. Run i ran 10i seconds, used 5i seconds of CPU and held
# 100 * (13 - i) MB at most: api's are the odd ones, web's the even ones.
# The two that started before the period, or after it, are left out. Of
# api's, one more was cut short by the recorder, after 100 seconds, with no
# CPU counted, and one more is still going, with no time and no CPU yet:
# api's 8 runs have the time of the 7 that ended, 460 seconds, and their
# CPU time, 5 * (1 + 3 + 5 + 7 + 9 + 11) seconds. Each repo's runs are summed
# up, never run by run, and the repos come by name, not by size. Two of
# api's runs were sent to mac-b, and are summed up on a line of their own,
# after api's own, with no CPU time or memory, since they were mac-b's.
case_report_sums_up_test_runs_by_repo() {
  report_demo
  reading $((NOW - 100)) 10 50 1 50
  local i card repo want out
  for i in 1 2 3 4 5 6 7 8 9 10 11 12; do
    card=ABC-$(((i + 3) / 4)) repo=api
    [ $((i % 2)) = 1 ] || repo=web
    host_test_run "$card" "$repo" $((NOW - 3600 + 60 * i)) $((10 * i)) $((5 * i)) $((100 * (13 - i)))
  done
  host_test_run ABC-9 api $((NOW - 3700)) 10 9999 9999
  host_test_run ABC-9 api $((NOW + 100)) 10 9999 9999
  host_sql "insert into test_runs (card, repo, started, ended, secs, mem_mb, pid, cut)
      values ('ABC-4', 'api', $((NOW - 1800)), $((NOW - 1700)), 100, 50, 4242, 1);
    insert into test_runs (card, repo, started, mem_mb, pid) values ('ABC-4', 'api', $((NOW - 600)), 400, 4343);
    insert into test_runs (card, repo, started, ended, secs, pid, machine) values
      ('ABC-5', 'api', $((NOW - 3000)), $((NOW - 1800)), 1200, 5151, 'mac-b'),
      ('ABC-5', 'api', $((NOW - 1500)), $((NOW - 1200)), 300, 5252, 'mac-b');" >/dev/null
  out=$(report 1h)
  want=$(
    echo 'Steps:'; echo '  none recorded'
    echo 'Phases:'; echo '  none recorded'
    echo 'Test runs:'
    work_line api '8 runs, 7m 40s in all, 1m 06s on average, 1m 50s at the longest; CPU time 3m 00s; memory 1200 MB at most; 1 cut short, 1 still going'
    work_line 'api on mac-b' '2 runs, 25m 00s in all, 12m 30s on average, 20m 00s at the longest; CPU time not read; memory not read'
    work_line web '6 runs, 7m 00s in all, 1m 10s on average, 2m 00s at the longest; CPU time 3m 30s; memory 1100 MB at most')
  [ "$(report_from "$out" 'Steps:')" = "$want" ] ||
    fail "wrong test runs: $(diff <(printf '%s\n' "$want") <(report_from "$out" 'Steps:'))"
  case $out in *9999*) fail "counted a test run outside the period: $out" ;; esac
  case $out in *ABC-*) fail "named a card: $(printf '%s\n' "$out" | grep -F ABC-)" ;; esac
  # With the cut run and the one still going alone, the time is the cut
  # one's, and no CPU was read. With the one still going alone, no time was
  # either.
  host_sql 'delete from test_runs where (cut = 0 and ended is not null) or machine is not null;' >/dev/null
  out=$(report 1h)
  has_line "$out" "$(work_line api '2 runs, 1m 40s in all, 1m 40s on average, 1m 40s at the longest; CPU time not read; memory 400 MB at most; 1 cut short, 1 still going')"
  host_sql 'delete from test_runs where cut = 1;' >/dev/null
  out=$(report 1h)
  has_line "$out" "$(work_line api '1 run, time not read; CPU time not read; memory 400 MB at most; 1 still going')"
}

# --- where the steps' time went ---------------------------------------------

# The heading of where the steps' time went.
SPLIT_HEAD="Where the steps' time went:"
# Why a step has no split.
NO_SPLIT="an agent's time is split only when it starts in Claude Code while recording is on"
# A line of where the steps' time went: a step, or all agents, $1, the
# seconds it was open, $2, and of them on the host, $3, waiting on the
# model, $4, and the rest, $5.
split_line() {
  printf '  %-18s open %s: on the host %s, waiting on the model %s, the rest %s\n' \
    "$1" "$(took "$2")" "$(took "$3")" "$(took "$4")" "$(took "$5")"
}

# 11 steps, of 11 cards, in both phases. Step i was open for i readings of
# 10 seconds, each split into 3.25 seconds on the host, 4.5 waiting on the
# model and 2.25 for the rest. ABC-1's one reading starts 6 seconds before
# the hour, so 4 of its seconds count, and that part of its split. ABC-13's
# write-up agent is on no step of its phase, and counts in the agents'
# totals alone. Each step adds up every card's splits in it, and comes in
# the order the steps go, not by size: plan's 6 cards were open for 4 + 300
# seconds, build's 5 for 350. Its three parts, to the second, add up to the
# time it was open, which is its time in all where the steps are summed up.
# ABC-12's review step has no split, and is counted.
case_report_splits_where_the_steps_time_went() {
  report_demo
  local i j phase step want out
  split_at $((NOW - 3600 + 4)) ABC-1 write-up plan 3.25 4.5
  for i in 2 3 4 5 6 7 8 9 10 11; do
    phase=write-up step=plan
    [ $((i % 2)) = 0 ] || phase=build step=build
    for j in $(seq 1 "$i"); do split_at $((NOW - 3600 + 300 * (i - 1) + 10 * j)) "ABC-$i" "$phase" "$step" 3.25 4.5; done
  done
  split_at $((NOW - 120)) ABC-13 write-up '' 1 2
  share_at $((NOW - 60)) ABC-12 build review 5 100
  out=$(report 1h)
  # In all, 664 seconds: on the host 213.55, waiting on the model 296.3.
  # plan: 304 seconds, on the host 1.3 + 97.5, waiting on the model 1.8 + 135.
  # build: 350 seconds, on the host 113.75, waiting on the model 157.5.
  want=$(
    echo "$SPLIT_HEAD"
    split_line 'all agents' 664 214 296 154
    split_line plan 304 99 137 68
    split_line build 350 114 157 79
    echo "  1 step had no split, as $NO_SPLIT")
  [ "$(report_from "$out" "$SPLIT_HEAD")" = "$want" ] ||
    fail "wrong split of the steps' time: $(diff <(printf '%s\n' "$want") <(report_from "$out" "$SPLIT_HEAD"))"
  has_line "$out" "$(work_line plan '6 cards, 5m 04s in all, 51s on average, 1m 40s at the longest; CPU time 1m 01s; memory 100 MB at most')"
  has_line "$out" "$(work_line build '5 cards, 5m 50s in all, 1m 10s on average, 1m 50s at the longest; CPU time 1m 10s; memory 100 MB at most')"
  # It comes after the work.
  case $out in *'Test runs:'*"$SPLIT_HEAD"*) ;;
    *) fail "the split is not after the work: $out" ;; esac
  case $out in *ABC-*) fail "named a card: $(printf '%s\n' "$out" | grep -F ABC-)" ;; esac
}

# Steps with no split, as of agents started in another harness, a split
# outside the period, and a reading with no share: no step was split in the
# period. A store made before the splits has none, and says the same.
case_report_says_when_no_step_was_split() {
  report_demo
  reading $((NOW - 100)) 10 50 1 50
  share_at $((NOW - 90)) ABC-1 build build 20 500
  share_at $((NOW - 80)) ABC-2 write-up plan 20 500
  split_at $((NOW - 7200)) ABC-1 build build 2 3
  local out want
  want=$(echo "$SPLIT_HEAD"; echo "  no step was split, as $NO_SPLIT")
  out=$(report 1h)
  [ "$(report_from "$out" "$SPLIT_HEAD")" = "$want" ] ||
    fail "did not say no step was split: $(report_from "$out" "$SPLIT_HEAD")"
  case $out in *'all agents'*) fail "gave the agents' totals: $out" ;; esac
  out=$(report 3h)
  has_line "$out" "$(split_line build 10 2 3 5)"
  has_line "$out" "  1 step had no split, as $NO_SPLIT"
  host_sql 'drop table splits;' >/dev/null
  out=$(report 3h)
  [ "$(report_from "$out" "$SPLIT_HEAD")" = "$want" ] ||
    fail "did not say no step was split with a store made before the splits: $(report_from "$out" "$SPLIT_HEAD")"
  has_line "$out" "$(work_line build '1 card, 20s in all, 20s on average, 20s at the longest; CPU time 10s; memory 500 MB at most')"
}

# --- what the report leaves to its reader -----------------------------------

# A store with all that the report once judged the host by. Ten steps were
# open for 10 minutes each, 7 of them on the host: 1h 10m of the agents'
# time on the host. Through the last two, the CPU was at 95%, memory
# pressure critical and 5% of the disk free. After them come six readings of
# 10 seconds with one agent working, as in the steps' readings, then six with
# two working, the last three of them at 95%, critical and 5% free too. In
# each six, one command's test run ran three times: in 10 seconds with one
# agent working, and in 13 with two. Ten waits on the model took 2 seconds,
# and three took 5, over twice the median, in readings with the CPU at 50%.
# The report says nothing of any of it: no time at its limit, no agents
# working at once, no number from which the host was the limit, no slowdown,
# no stretches, no network line and no verdict. Nor does it rank anything or
# name a card: no step, phase or test run that used the most or held the
# most, and none of the ten cards. It ends with where the steps' time went.
case_report_judges_nothing() {
  report_demo
  local i word out
  for i in 1 2 3 4 5 6 7 8 9 10; do split_at $((NOW - 9600 + 600 * i)) "ABC-$i" build build 420 60 600; done
  host_sql "update readings set cpu_busy = 95, mem_pressure = 4, disk_free_pct = 5 where at > $((NOW - 4800));" >/dev/null
  for i in 1 2 3 4 5 6; do reading $((NOW - 3000 + 10 * i)) 10 50 1 50; done
  for i in 1 2 3; do reading $((NOW - 2000 + 10 * i)) 10 50 1 50; done
  for i in 4 5 6; do reading $((NOW - 2000 + 10 * i)) 10 95 4 5; done
  host_sql "update readings set working = case when at > $((NOW - 2500)) then 2 else 1 end;" >/dev/null
  for i in 0 1 2; do
    host_test_run ABC-1 api $((NOW - 3000 + 20 * i)) 10 1 100 '' 101
    host_test_run ABC-1 api $((NOW - 2000 + 20 * i)) 13 1 100 '' 101
  done
  for i in 1 2 3 4 5 6 7 8 9 10; do wait_at $((NOW - 3000 + 5 * i)) 2; done
  for i in 1 2 3; do wait_at $((NOW - 2000 + 8 * i)) 5; done
  out=$(report 3h)
  has_line "$out" '  recorded   1h 42m of 3h 00m'
  for word in 'at its limit' 'at their limit' 'Agents working at once' 'the limit from' 'not the limit' \
      slower faster 'cannot tell yet' 'Longest stretches' 'The network may be the cause' Verdict \
      'used the most' 'held the most' ABC-; do
    case $out in *"$word"*) fail "the report still says '$word': $(printf '%s\n' "$out" | grep -F -- "$word")" ;; esac
  done
  has_line "$out" "$SPLIT_HEAD"
  [ "$(printf '%s\n' "$out" | sed -n "/^$SPLIT_HEAD\$/,\$p")" = "$(report_from "$out" "$SPLIT_HEAD")" ] ||
    fail "the report does not end with where the steps' time went: $(printf '%s\n' "$out" | sed -n "/^$SPLIT_HEAD\$/,\$p")"
}

# Nothing describes what the report no longer says: `ocnus help` and the
# docs, the READMEs and the files docs_files lists beside them, speak of no
# time at its limit, no number from which the host was the limit, no
# slowdown, no stretch, no network as a cause and no verdict, and of no
# step, phase or test run that used the most, held the most or was open
# longest. The case's copy of the repo has no docs, so they are read where
# the tests are. The part on the opened agent, under its heading in the
# needs-you mod's docs file, is read for every word but stretch: it
# describes a card's Trace, whose stretches, in the glossary's sense, are no
# stretches of the report's.
case_nothing_speaks_of_a_limit_or_a_verdict() {
  local f name found words
  words='at its limit|at their limit|was the limit|verdict|upgrade|slower|may be the cause|cannot tell yet|used the most|held the most|open longest'
  "$E" help > "$TMP/help" 2>&1 || fail "ocnus help exited non-zero: $(cat "$TMP/help")"
  for name in 'ocnus help' $(docs_files); do
    f=$ROOT/$name
    [ "$name" != 'ocnus help' ] || f=$TMP/help
    [ -s "$f" ] || { fail "there is no $name"; continue; }
    found=$(awk -v all="$words|stretch" -v trace="$words" '
      /^(#|##|###) / { part = $0; sub(/^#+ /, "", part) }
      tolower($0) ~ (part == "The opened agent" ? trace : all) { print NR ":" $0 }' "$f")
    [ -z "$found" ] || fail "$name still speaks of what the report no longer says: $found"
  done
}
