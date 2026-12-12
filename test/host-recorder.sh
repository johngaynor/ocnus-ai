# Tests for the recorder of the host (cli/lib/host.sh): turning recording on
# and off, what the recorder reads and when it takes a reading, the network,
# and power and heat, and what a reading never holds. The Mac's own tools are
# stand-ins (stub_host), and so is herdr-core (stub_core). Sourced by
# test/run.sh.

# What the host areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/host.sh"

# --- on and off -------------------------------------------------------------

case_host_on_makes_the_store_and_wakes_the_recorder() {
  host_demo
  local out
  out=$("$E" host on 2>&1) || fail "host on exited non-zero: $out"
  [ -d "$(host_dir)" ] || fail "made no host folder"
  [ "$(host_rows)" = 0 ] || fail "made no table of readings: $(host_rows)"
  [ "$(recorder_runs)" = "run --bg --no-parent --rm --name ocnus-host --cwd $(host_dir) -- $REPO/cli/ocnus host record" ] ||
    fail "did not wake the recorder once: $(hc_calls)"
  case $out in *"Recording is on"*"ocnus host off"*) ;; *) fail "did not say recording is on, and how to turn it off: $out" ;; esac
}

case_host_off_stops_the_recorder_and_deletes_every_reading() {
  host_demo; recording_on
  "$E" task handoff demo ABC-1 <<< "$BLOCK" >/dev/null || fail "could not record a hand-off to start from"
  host_sql "insert into readings (at, secs, agents) values (1800000000, 10, 1);
    insert into shares (at, card, phase, step, open, cpu, mem_mb) values (1800000000, 'ABC-1', 'build', 'build', 1, 5, 100);" >/dev/null
  host_test_run ABC-1 api 1800000000 12 4 300 0.1
  split_at 1800000010 ABC-1 build build 2 3
  wait_at 1800000008 3
  host_marks ABC-1 build pre 1800000001.000 post 1800000003.000
  local counts='select count(*) from shares; select count(*) from test_runs; select count(*) from splits; select count(*) from model_waits;'
  [ "$(host_sql "$counts" | tr '\n' ' ')" = '2 1 1 1 ' ] ||
    fail "could not store a share, a test run, a split and a wait on the model to start from: $(host_sql "$counts")"
  # The recorder is live until hc kill has stopped it, which takes one wait.
  printf '%s\n' '{"address":"t3","name":"ocnus-host","state":"live"}' > "$TMP/hc-get-ocnus-host.json"
  printf '#!/usr/bin/env bash\necho "$*" >> "%s"\nrm -f "%s"\n' "$TMP/sleep-calls.log" "$TMP/hc-get-ocnus-host.json" | stand_in "$TMP/bin/sleep"
  local out
  out=$("$E" host off 2>&1) || fail "host off exited non-zero: $out"
  [ "$(hc_calls | head -n 2 | tr '\n' '|')" = 'kill ocnus-host|get ocnus-host --json|' ] ||
    fail "did not stop the recorder, then look whether it had stopped: $(hc_calls)"
  [ "$(sleeps)" = 0.2 ] || fail "did not wait once for the recorder to stop: $(sleeps)"
  [ ! -e "$(host_dir)" ] || fail "left the host folder: $(ls -A "$(host_dir)")"
  case $out in *"Recording is off, and every reading is deleted."*) ;; *) fail "did not say so: $out" ;; esac
  # Read whole before it is matched: task log goes on writing after the
  # hand-off, and grep -q stopping early would break its pipe.
  out=$("$E" task log demo ABC-1 2>&1)
  case $out in *'Built the export.'*) ;; *) fail "deleted a hand-off: $out" ;; esac
}

case_host_on_when_on() {
  host_demo; recording_on
  host_sql "insert into readings (at, secs, agents) values (1800000000, 10, 1);" >/dev/null
  local out
  out=$("$E" host on 2>&1) || fail "host on exited non-zero when on: $out"
  case $out in *"Recording is already on"*) ;; *) fail "did not say it is on already: $out" ;; esac
  [ "$(host_rows)" = 1 ] || fail "turning it on again lost readings: $(host_rows)"
}

case_host_off_when_off() {
  host_demo
  local out
  out=$("$E" host off 2>&1) || fail "host off exited non-zero when off: $out"
  case $out in *"Recording is already off"*) ;; *) fail "did not say it is off already: $out" ;; esac
  [ -z "$(hc_calls)" ] || fail "asked herdr-core something: $(hc_calls)"
}

case_host_on_refuses_another_os() {
  host_demo
  echo Linux > "$TMP/host/uname"
  local before out code=0
  before=$(machine_snapshot)
  out=$("$E" host on 2>&1) || code=$?
  [ "$code" = 1 ] || fail "exited $code on Linux, not 1: $out"
  case $out in *"macOS only"*Linux*) ;; *) fail "did not say why: $out" ;; esac
  [ "$(machine_snapshot)" = "$before" ] || fail "made something: $(diff <(printf '%s\n' "$before") <(machine_snapshot))"
  [ -z "$(hc_calls)" ] || fail "asked herdr-core something: $(hc_calls)"
}

case_host_says_whether_recording_is_on() {
  host_demo
  local out
  out=$("$E" host 2>&1) || fail "host exited non-zero: $out"
  case $out in "Recording is off"*"ocnus host on") ;; *) fail "did not say it is off: $out" ;; esac
  recording_on
  out=$("$E" host 2>&1) || fail "host exited non-zero: $out"
  case $out in "Recording is on"*"readings  none yet"*"recorder  not running"*) ;; *) fail "did not say it is on, with no readings: $out" ;; esac
  host_sql "insert into readings (at, secs, agents) values (1800000000, 10, 1), (1800000010, 10, 1);" >/dev/null
  printf '%s\n' '{"address":"t3","name":"ocnus-host","state":"live"}' > "$TMP/hc-get-ocnus-host.json"
  out=$(TZ=UTC "$E" host 2>&1) || fail "host exited non-zero: $out"
  case $out in *"readings  2, from 2027-01-15 08:00 to 2027-01-15 08:00"*"recorder  running"*) ;; *) fail "did not say what it has: $out" ;; esac
}

# `host --json` says whether recording is on as one line for programs, such
# as the settings button: off before `host on`, on after it, and off again
# after `host off`. A `host on` that fails, as on Linux, leaves it off. Any
# word after --json is refused with the usage.
case_host_json_says_whether_recording_is_on() {
  host_demo
  local out code=0
  out=$("$E" host --json 2>&1) || fail "host --json exited non-zero: $out"
  [ "$out" = '{"host":"off"}' ] || fail "did not say off, as one line: $out"
  echo Linux > "$TMP/host/uname"
  out=$("$E" host on 2>&1) || code=$?
  [ "$code" = 1 ] || fail "host on exited $code on Linux, not 1: $out"
  case $out in *"macOS only"*Linux*) ;; *) fail "host on did not say why: $out" ;; esac
  out=$("$E" host --json 2>&1) || fail "host --json exited non-zero: $out"
  [ "$out" = '{"host":"off"}' ] || fail "did not say off after a host on that failed: $out"
  rm -f "$TMP/host/uname"
  recording_on
  out=$("$E" host --json 2>&1) || fail "host --json exited non-zero: $out"
  [ "$out" = '{"host":"on"}' ] || fail "did not say on, as one line: $out"
  [ -z "$(hc_calls)" ] || fail "host --json asked herdr-core something: $(hc_calls)"
  "$E" host off >/dev/null 2>"$TMP/err" || fail "host off exited non-zero: $(cat "$TMP/err")"
  out=$("$E" host --json 2>&1) || fail "host --json exited non-zero: $out"
  [ "$out" = '{"host":"off"}' ] || fail "did not say off after host off: $out"
  code=0
  out=$("$E" host --json on 2>&1) || code=$?
  [ "$code" = 1 ] || fail "host --json on exited $code, not 1: $out"
  case $out in *'usage: ocnus host [--json|'*) ;; *) fail "host --json on was not refused with the usage: $out" ;; esac
  [ ! -e "$(host_dir)" ] || fail "host --json on turned recording on"
}

case_host_on_leaves_nothing_to_start_with_the_machine() {
  host_demo
  stub launchctl; stub crontab
  local before
  before=$(outside_host)
  "$E" host on >/dev/null 2>&1 || fail "host on exited non-zero"
  [ "$(outside_host)" = "$before" ] ||
    fail "made something outside the host folder: $(diff <(printf '%s\n' "$before") <(outside_host))"
  [ ! -e "$HOME/Library/LaunchAgents" ] || fail "made a LaunchAgents folder"
  [ ! -e "$TMP/launchctl-calls.log" ] && [ ! -e "$TMP/crontab-calls.log" ] || fail "asked launchd or cron to start something"
  case $(recorder_runs) in *--keep*) fail "the recorder's terminal comes back after a restart: $(recorder_runs)" ;; esac
  case $(recorder_runs) in *--label*) fail "the recorder's terminal is labelled, so the app could show it: $(recorder_runs)" ;; esac
}

# --- the recorder -----------------------------------------------------------

case_recorder_reads_every_10_seconds_while_an_agent_is_open() {
  host_demo; recording_on
  local n base=1800000000
  for n in 1 2 3 4; do mac_sample "$n" $((base + 10 * (n - 1))); done
  host_no_agent 4
  record
  [ "$(host_rows)" = 2 ] || fail "expected 2 readings, got $(host_rows)"
  [ "$(sleeps)" = "10 10 10" ] || fail "slept $(sleeps), not 10 10 10"
  [ "$(host_sql 'select group_concat(at || ":" || secs || ":" || agents, " ") from (select * from readings order by at);')" = \
    "$((base + 10)):10:1 $((base + 20)):10:1" ] || fail "wrong readings: $(host_sql 'select * from readings;')"
}

# Two samples of a Mac with an E core and a P core, whose every counter is
# known, give every column of the reading.
case_recorder_reads_the_host() {
  host_demo; recording_on
  printf '%s\n' "$IOREG_TREE" > "$TMP/host/ioreg-tree"
  host_agent 1; host_agent 2; host_no_agent 3
  host_tool 1 date 1800000000
  host_tool 2 date 1800000010
  # User, system, idle and nice ticks: the E core is 40% busy, 10% in the
  # system, and the P core 90%, 15% in the system.
  host_tool 1 osascript $'1000 500 8000 0\n2000 1000 7000 100'
  host_tool 2 osascript $'1300 600 8600 0\n2700 1150 7100 150'
  host_tool 1 vm_stat "$(vm_stat_out 90000 3000 40000 9000 1000 500)"
  host_tool 2 vm_stat "$(vm_stat_out 100000 4000 50000 10048 1012 503)"
  host_tool 1 sysctl $'1\ntotal = 2048.00M  used = 1000.00M  free = 1048.00M  (encrypted)'
  host_tool 2 sysctl $'2\ntotal = 2048.00M  used = 1024.25M  free = 1023.75M  (encrypted)'
  host_tool 1 ioreg "$(ioreg_out 10485760 20971520; ioreg_out 1048576 1048576)"
  host_tool 2 ioreg "$(ioreg_out 12582912 22020096; ioreg_out 2097152 1048576)"
  host_tool 1 df "$(df_out 1000000 100000)"
  host_tool 2 df "$(df_out 1000000 95000)"
  record
  [ "$(host_rows)" = 1 ] || fail "expected 1 reading, got $(host_rows)"
  # Memory used is anonymous less purgeable, plus wired and compressed:
  # 156048 pages of 16 KB. Disk is the change in both disks' bytes.
  local got want='1800000010|10|1|65.0|12.5|90.0|40.0|2|2438|1024|12|3|157|3072|1024|9.5'
  got=$(host_sql 'select at, secs, agents, cpu_busy, cpu_system, cpu_p, cpu_e, mem_pressure, mem_used_mb,
    swap_used_mb, swap_ins, swap_outs, compressed_mb, disk_read_kb, disk_write_kb, disk_free_pct from readings;')
  [ "$got" = "$want" ] || fail "wrong reading: got $got, want $want"
  # The recorder's own CPU, every tool it ran included, as a share of both
  # cores: what the case's own run took, so a number between none and all.
  grep -qx 1 <<<"$(host_sql "select typeof(cpu_self) = 'real' and cpu_self >= 0 and cpu_self <= 100 from readings;")" ||
    fail "cpu_self is not a share of the cores: $(host_row cpu_self)"
}

case_recorder_reads_a_mac_without_core_types() {
  host_demo; recording_on
  mac_sample 1 1800000000; mac_sample 2 1800000010; host_no_agent 3
  rm -f "$TMP/host/ioreg-tree"
  record
  [ "$(host_sql 'select typeof(cpu_p), typeof(cpu_e), cpu_busy from readings;')" = 'null|null|40.0' ] ||
    fail "wrong CPU for a Mac without core types: $(host_sql 'select cpu_busy, cpu_p, cpu_e from readings;')"
}

# A tool that fails leaves its own values out of the reading, and only them.
case_recorder_keeps_a_reading_when_a_tool_fails() {
  host_demo; recording_on
  mac_sample 1 1800000000; mac_sample 2 1800000010; host_no_agent 3
  rm -f "$TMP/host/2/df"
  record
  [ "$(host_sql 'select typeof(disk_free_pct), cpu_busy, disk_read_kb from readings;')" = 'null|40.0|1024' ] ||
    fail "lost more than the disk's free space: $(host_sql 'select * from readings;')"
}

case_recorder_exits_with_no_agent_open() {
  host_demo; recording_on
  mac_sample 1 1800000000; host_no_agent 1
  record
  [ "$(host_rows)" = 0 ] || fail "took a reading: $(host_rows)"
  [ -z "$(sleeps)" ] || fail "slept: $(sleeps)"
}

# Two Brainstorm chats of demo, live in sample $1 beside the terminals the
# sample has already: herdr-core lists t7 and t8, labelled as `ocnus
# brainstorm` labels its chats, each with its chat ID, in a Brainstorm tab of
# its own in demo's Herdr space, with neither ocnus.space nor ocnus.card,
# which an agent's has, and `hc get` gives each its shell, 88 and 89, under
# which claude, 900 and 901, runs, on the sample's ps.
host_chat() {
  local list t pid
  mkdir -p "$TMP/host/$1"
  list=$(cat "$TMP/host/$1/hc-ls.json" 2>/dev/null) || list='{"terminals":[]}'
  for t in t7 t8; do
    pid=$([ "$t" = t7 ] && echo 88 || echo 89)
    list=$(printf '%s' "$list" | jq -c --arg t "$t" '.terminals += [{address: $t, agent: "claude", state: "live",
      labels: {"ocnus.brainstorm": "demo", "ocnus.brainstorm.chat": ("ch-" + $t), "ocnus.tab": "Brainstorm",
        "herdr.space": "sp-demo", "herdr.tab": ("tb-Brainstorm-" + $t)}}]')
    jq -cn --arg t "$t" --argjson pid "$pid" '{address: $t, pid: $pid, state: "live",
      labels: {"ocnus.brainstorm": "demo", "ocnus.brainstorm.chat": ("ch-" + $t), "ocnus.tab": "Brainstorm",
        "herdr.space": "sp-demo", "herdr.tab": ("tb-Brainstorm-" + $t)}}' > "$TMP/hc-get-$t.json"
  done
  printf '%s\n' "$list" > "$TMP/host/$1/hc-ls.json"
  printf '%5s %5s %6s\n' 88 1 4096 900 88 204800 89 1 4096 901 89 204800 >> "$TMP/host/$1/ps"
  [ "$1" != 1 ] || cp "$TMP/host/1/hc-ls.json" "$TMP/hc-ls.json"
}

# The chats are no agents: with only the chats live, the recorder exits as
# with no agent open, and with an agent open too, it counts one, and never
# asks about a chat's terminal.
case_recorder_leaves_the_brainstorm_chat_out() {
  host_demo; recording_on
  mac_sample 1 1800000000; host_no_agent 1; host_chat 1
  record
  [ "$(host_rows)" = 0 ] || fail "took a reading with only the chats live: $(host_rows)"
  [ -z "$(sleeps)" ] || fail "slept with only the chats live: $(sleeps)"
  # The samples begin again.
  rm -f "$TMP/sleep-calls.log" "$TMP/hc-ls.json"
  rm -rf "$TMP/host"/[0-9]*
  echo 1 > "$TMP/host/n"
  : > "$TMP/hc-calls.log"
  mac_sample 1 1800000000; mac_sample 2 1800000010; host_no_agent 3
  host_chat 1; host_chat 2; host_chat 3
  record
  [ "$(host_sql 'select agents from readings;')" = 1 ] ||
    fail "did not count one agent beside the chats: $(host_sql 'select * from readings;')"
  ! grep -Eq 't[78]' <<<"$(hc_calls)" || fail "asked about a chat's terminal: $(hc_calls)"
}

case_recorder_counts_a_tab_with_only_its_shell_as_closed() {
  host_demo; recording_on
  mac_sample 1 1800000000; mac_sample 2 1800000010
  host_agent 1 closed
  record
  [ "$(host_rows)" = 0 ] || fail "took a reading: $(host_rows)"
  [ -z "$(sleeps)" ] || fail "slept: $(sleeps)"
}

case_recorder_stops_when_the_folder_goes() {
  host_demo; recording_on
  local n
  for n in 1 2 3; do mac_sample "$n" $((1800000000 + 10 * (n - 1))); done
  touch "$TMP/host/2/gone"
  record
  [ "$(sleeps)" = 10 ] || fail "slept $(sleeps), not once"
  [ ! -e "$(host_dir)" ] || fail "made the host folder again: $(ls -A "$(host_dir)")"
}

case_recorder_stops_on_a_hangup() {
  host_demo; recording_on
  local n
  for n in 1 2 3 4; do mac_sample "$n" $((1800000000 + 10 * (n - 1))); done
  touch "$TMP/host/3/hangup"
  record
  [ "$(sleeps)" = "10 10" ] || fail "slept $(sleeps), not twice"
  [ "$(host_rows)" = 1 ] || fail "expected 1 reading, got $(host_rows)"
}

case_recorder_starts_again_after_the_host_slept() {
  host_demo; recording_on
  mac_sample 1 1800000000; mac_sample 2 1800003600; mac_sample 3 1800003610; host_no_agent 4
  record
  [ "$(host_sql 'select at || ":" || secs from readings;')" = '1800003610:10' ] ||
    fail "a reading covers the gap, or none came after it: $(host_sql 'select * from readings;')"
}

# --- the network, and power and heat ----------------------------------------

# The cores' ticks of mac_sample's sample $1, for an osascript written again.
mac_ticks() { printf '%s %s %s 0\n' $((300 * $1)) $((100 * $1)) $((600 * $1)) $((300 * $1)) $((100 * $1)) $((600 * $1)); }
# The network, power and heat columns of the reading, in order, as typeof()
# gives each when $1 is typeof, and as values otherwise.
net_row() {
  local c cols=
  for c in net_in_kb net_out_kb net_wifi net_resent_pct wifi_rssi wifi_noise on_battery low_power thermal; do
    if [ "${1:-}" = typeof ]; then cols="$cols${cols:+, }typeof($c)"; else cols="$cols${cols:+, }$c"; fi
  done
  host_sql "select $cols from readings;"
}

# Two samples of mac_sample's Mac, on Wi-Fi, whose network counters are
# known. Its interface took in 5 MB and sent 1 MB. Of the processes nettop
# lists, Slack sent 400000 bytes, 20000 of them again; curl's count went
# down, as its connections closed, so its 10000 now are all new; 777 is new,
# and its name has dots in it; and 888 has exited, so counts no more.
case_recorder_reads_the_network_and_power() {
  host_demo; recording_on
  mac_sample 1 1800000000; mac_sample 2 1800000010; host_no_agent 3
  host_tool 1 netstat "$(netstat_out en0 12 10485760 2097152)"
  host_tool 2 netstat "$(netstat_out en0 12 15728640 3145728)"
  host_tool 1 nettop $',bytes_out,re-tx,\nSlack.123456,1000000,1000,\ncurl.555,50000,0,\nssh.888,7000,7000,'
  host_tool 2 nettop $',bytes_out,re-tx,\nSlack.123456,1400000,21000,\ncurl.555,10000,0,\nHelper.app.777,90000,0,'
  # The reading holds this sample's signal and heat, not the one before's.
  host_tool 2 osascript "$(mac_ticks 2)"; wifi_power 2 en0 -61 -92 1 0
  record
  [ "$(host_rows)" = 1 ] || fail "expected 1 reading, got $(host_rows)"
  # 20000 bytes sent again of 500000 sent.
  [ "$(net_row)" = '5120|1024|1|4.0|-61|-92|0|0|1' ] || fail "wrong network, power or heat: $(net_row)"
  grep -qx 'netstat -ibn -I en0' "$TMP/host-calls.log" || fail "netstat was not asked for en0: $(cat "$TMP/host-calls.log")"
  grep -qx 'nettop -m tcp -P -L 1 -n -x -J bytes_out,re-tx' "$TMP/host-calls.log" ||
    fail "nettop was not asked for each process's TCP bytes out and sent again: $(cat "$TMP/host-calls.log")"
  grep -qx 'pmset -g batt' "$TMP/host-calls.log" || fail "pmset was not asked for the power source: $(cat "$TMP/host-calls.log")"
}

# A wired host's interface in use, en5, is not the Wi-Fi one, en0, though
# Wi-Fi is joined too, so the reading holds no signal. Its link's line has no
# address, so netstat's counts are read from the end of the line.
case_recorder_reads_a_wired_host() {
  host_demo; recording_on
  local n
  for n in 1 2; do
    mac_sample "$n" $((1800000000 + 10 * (n - 1)))
    host_tool "$n" scutil "$(nwi_out en5)"
    host_tool "$n" netstat "$(netstat_out en5 18 $((2097152 * n)) $((1048576 * n)) nomac)"
  done
  host_no_agent 3
  record
  [ "$(host_sql 'select net_in_kb, net_out_kb, net_wifi, typeof(wifi_rssi), typeof(wifi_noise), net_resent_pct from readings;')" = \
    '2048|1024|0|null|null|1.0' ] || fail "wrong reading for a wired host: $(net_row)"
  grep -qx 'netstat -ibn -I en5' "$TMP/host-calls.log" || fail "netstat was not asked for en5: $(cat "$TMP/host-calls.log")"
}

# With no interface in use, every network column is empty, and netstat and
# nettop are not run. Power and heat are still read.
case_recorder_reads_an_offline_host() {
  host_demo; recording_on
  mac_sample 1 1800000000; mac_sample 2 1800000010; host_no_agent 3
  host_tool 1 scutil "$(nwi_out)"; host_tool 2 scutil "$(nwi_out)"
  record
  [ "$(host_rows)" = 1 ] || fail "expected 1 reading, got $(host_rows)"
  [ "$(net_row typeof)" = 'null|null|null|null|null|null|integer|integer|integer' ] ||
    fail "wrong reading for an offline host: $(net_row typeof)"
  ! grep -Eq '^(netstat|nettop) ' "$TMP/host-calls.log" || fail "asked for the network's counts: $(cat "$TMP/host-calls.log")"
}

case_recorder_reads_the_host_on_battery_in_low_power_mode_and_hot() {
  host_demo; recording_on
  mac_sample 1 1800000000; mac_sample 2 1800000010; host_no_agent 3
  host_tool 2 pmset "$(pmset_out Battery)"
  host_tool 2 osascript "$(mac_ticks 2)"; wifi_power 2 en0 -60 -90 3 1
  record
  [ "$(host_sql 'select on_battery, low_power, thermal from readings;')" = '1|1|3' ] ||
    fail "did not read the host on battery, in Low Power Mode and hot: $(net_row)"
}

# A store made before readings held the network, power and heat, before
# test runs, and before the agents working were counted, gains their columns
# and table when the recorder starts, and keeps its readings and shares.
case_recorder_adds_the_new_columns_to_an_older_store() {
  host_demo; recording_on
  host_sql 'drop table readings;
    drop table test_runs;
    drop table shares;
    create table readings (at integer not null, secs integer not null, agents integer not null,
      cpu_busy real, cpu_system real, cpu_p real, cpu_e real, cpu_self real, cpu_agents real, cpu_rest real,
      mem_pressure integer, mem_used_mb integer, mem_agents_mb integer, mem_rest_mb integer,
      swap_used_mb integer, swap_ins integer, swap_outs integer, compressed_mb integer,
      disk_read_kb integer, disk_write_kb integer, disk_free_pct real);
    create table shares (at integer not null, card text, phase text, step text,
      open integer not null, cpu real, mem_mb integer);
    insert into readings (at, secs, agents, cpu_busy) values (1799999990, 10, 1, 95);' >/dev/null
  share_in 1799999990 ABC-1 build build 20 100
  mac_sample 1 1800000000; mac_sample 2 1800000010; host_no_agent 3
  # The report reads it as it is, before the recorder has added them, and
  # changes nothing in it.
  local out schema
  schema=$(sqlite3 -init /dev/null "$(host_db)" .schema 2>&1)
  out=$("$E" host report 1h 2>&1) || fail "host report exited non-zero on an older store: $out"
  has_line "$out" '  recorded   10s of 1h 00m'
  has_line "$out" "$(work_line build '1 card, 10s in all, 10s on average, 10s at the longest; CPU time not read; memory 100 MB at most')"
  [ "$(sqlite3 -init /dev/null "$(host_db)" .schema 2>&1)" = "$schema" ] ||
    fail "the report changed the store: $(diff <(printf '%s\n' "$schema") <(sqlite3 -init /dev/null "$(host_db)" .schema 2>&1))"
  record
  [ "$(host_sql "select count(*) from sqlite_master where name = 'test_runs';")" = 1 ] || fail "did not make the table of test runs"
  [ "$(host_sql "select group_concat(at || ':' || coalesce(net_wifi, '-') || ':' || coalesce(thermal, '-') || ':' || coalesce(cores, '-'), ' ')
      from (select * from readings order by at);")" = '1799999990:-:-:- 1800000010:1:0:2' ] ||
    fail "did not add the columns and keep the reading: $(host_sql 'select * from readings;')"
  # mac_sample's agent, t1, reports no status, so it is waiting.
  [ "$(working_rows | tr '\n' ' ')" = '1|-|- 1|0|1 ' ] || fail "did not count the agents working: $(working_rows | tr '\n' ' ')"
  # Its terminal has no card label, so its share names no work.
  [ "$(shares_of | tr '\n' ' ')" = '-|-|-|1|-|404 ABC-1|build|build|1|20.0|100 ' ] || fail "did not add the shares: $(shares_of)"
  [ "$(working_shares)" = 'ABC-1:- -:0' ] || fail "did not mark the share working or not: $(working_shares)"
}

# --- what a reading never holds ---------------------------------------------

# Every value is a number but the card, phase and step of a share, a split
# and a wait on the model, and a test run's card, repo and machine, which
# hold only the values ocnus gives them: a run here names no machine.
case_history_names_work_only_by_card_phase_step_and_repo() {
  host_demo; recording_on
  mac_sample 1 1800000000; mac_sample 2 1800000010; host_no_agent 3
  # Tools that print names, a command line and a secret beside the numbers,
  # as ps does when asked for them, after each process's pid, ppid and RSS.
  host_tool 2 ps $'    1     0  20480 /sbin/launchd\n   77     1   4096 -zsh\n  500    77 409600 claude --token=SECRET-TOKEN\n123456     1 921600 /Applications/Slack.app/Contents/MacOS/Slack'
  # The agent's terminal, t1, has a card label that holds a quote and a
  # space, and a second agent, t2, is on its card's build step, in a tab named
  # after its task.
  printf '%s\n' '{"address":"t1","pid":77,"state":"live","labels":{"ocnus.space":"demo","ocnus.card":"EVIL'"'"' ONE","ocnus.tab":"EVIL'"'"' ONE"}}' \
    > "$TMP/hc-get-t1.json"
  handoff_row ABC-2 start done build
  host_terminal 1 t2 ABC-2 abc-2-export '88 1 4096' '800 88 102400'
  host_terminal 2 t2 ABC-2 abc-2-export '88 1 4096' '800 88 102400'
  agent_times 1 77 1.000 500 10.000 88 1.000 800 2.000
  agent_times 2 77 1.000 500 11.000 88 1.000 800 3.000
  host_tool 2 ioreg "$(ioreg_out 2097152 4194304)
    \"Product Name\" = \"Slack Disk\""
  host_tool 2 df "Filesystem   1024-blocks      Used Available Capacity iused      ifree %iused  Mounted on
/dev/disk3s1 1000000 1 400000 50% 6917751 4724709840    0%   /Volumes/Slack --token=SECRET-TOKEN"
  # The network's name, addresses and the hosts and sites reached, beside the
  # interface in use, each process's bytes and the Wi-Fi signal.
  host_tool 2 scutil "$(nwi_out en0)
   network    : CoffeeShopWiFi
   server     : api.example.com 2603:900a:14f0:b6"
  host_tool 2 nettop $',bytes_out,re-tx,\ncurl.555,200000,2000,\nSlack.123456,500000,0,\ntcp4 192.168.77.20:52000<->api.example.com:443,40000,0,'
  printf '%s\n' @wifi 'CoffeeShopWiFi 192.168.77.1 router.home' >> "$TMP/host/2/osascript"
  # The marks of ABC-2's agent's time, as its hooks write them, each hook
  # given a prompt, a reply and what a tool was called with, as Claude Code
  # gives them.
  local mark marks=$HOME/.config/ocnus/host/marks/demo/ABC-2.build
  mkdir -p "${marks%/*}"
  for mark in start prompt pre post stop; do
    printf '%s\n' '{"prompt":"read SECRET-TOKEN","last_assistant_message":"done with suite","tool_input":{"command":"claude --token=SECRET-TOKEN"},"tool_response":"export hunter2"}' |
      "$REPO/cli/host-mark" "$mark" "$marks" || fail "host-mark $mark exited non-zero"
  done
  # The hooks mark the time now, before the reading, so a wait on the model
  # in the reading is marked as they would mark it then.
  host_marks ABC-2 build prompt 1800000002.000 pre 1800000005.000
  record
  [ "$(host_rows)" = 1 ] || fail "expected 1 reading, got $(host_rows)"
  [ "$(host_sql "select card || '|' || phase || '|' || step from splits;")" = 'ABC-2|build|build' ] ||
    fail "did not split the agent's time: $(host_sql 'select * from splits;')"
  [ "$(host_sql "select card || '|' || phase || '|' || step || '|' || (ended - started) from model_waits;")" = 'ABC-2|build|build|3.0' ] ||
    fail "did not record the wait on the model: $(host_sql 'select * from model_waits;')"
  [ -z "$(grep -Evx '(start|prompt|pre|post|ask|stop) [0-9]+\.[0-9]{3}' "$marks")" ] && [ "$(grep -c '' "$marks")" = 7 ] ||
    fail "the marks hold more than a mark and its time: $(cat "$marks")"
  # A test run of ABC-2's, whose command line holds a secret, in the task's
  # worktree of api, on its branch.
  run_repo
  stub_time 1.00 0.50 0.10 1048576
  (cd "$WT" && "$E" tests run "$TMP/suite" 0 --token=hunter2 </dev/null >/dev/null) || fail "tests run exited non-zero"
  [ "$(host_sql 'select card, repo from test_runs;')" = 'ABC-2|api' ] || fail "did not record the test run: $(test_runs)"
  local table types word card phase step
  for table in readings shares test_runs run_shares splits model_waits; do
    types=$(host_sql "select group_concat(type, ' ') from pragma_table_info('$table') where name not in ('card', 'phase', 'step', 'repo', 'machine');")
    [ -n "$types" ] && [ -z "$(printf '%s\n' $types | grep -Evx 'INTEGER|REAL')" ] ||
      fail "a column of $table is not a number: $types"
  done
  for table in shares splits model_waits; do
    [ "$(host_sql "select group_concat(name || ':' || type, ' ') from pragma_table_info('$table') where type not in ('INTEGER', 'REAL');")" = \
      'card:TEXT phase:TEXT step:TEXT' ] || fail "a column of $table but card, phase and step is not a number: $(host_sql "select * from pragma_table_info('$table');")"
  done
  [ "$(host_sql "select group_concat(name || ':' || type, ' ') from pragma_table_info('test_runs') where type not in ('INTEGER', 'REAL');")" = \
    'card:TEXT repo:TEXT machine:TEXT' ] ||
    fail "a column of test_runs but card, repo and machine is not a number: $(host_sql "select * from pragma_table_info('test_runs');")"
  [ "$(host_sql 'select count(*) from test_runs where machine is not null;')" = 0 ] ||
    fail "a test run here names a machine: $(test_runs)"
  while IFS='|' read -r card phase step; do
    [ -z "$card" ] || [[ $card =~ ^[A-Z][A-Z0-9]*-[0-9]+$ ]] || fail "a share's card is not a card ID: $card"
    case $phase in '' | write-up | build) ;; *) fail "a share's phase is not a phase: $phase" ;; esac
    case $step in '' | define | plan | breakdown | build | review | pr) ;; *) fail "a share's step is not a step of a phase: $step" ;; esac
  done <<< "$(host_sql 'select card, phase, step from shares union all select card, phase, step from splits
    union all select card, phase, step from model_waits;')"
  # t1's label names no card, so its share names no work.
  [ "$(shares_of | tr '\n' ' ')" = '-|-|-|1|5.0|404 ABC-2|build|build|1|5.0|104 ' ] ||
    fail "wrong share for each agent: $(shares_of | tr '\n' ' ')"
  sqlite3 -init /dev/null "$(host_db)" .dump > "$TMP/dump" 2>&1
  # Slack's pid, 123456, is outside the agents' terminals, so it is neither
  # written down nor asked about, though nettop lists it with its bytes. The
  # tab's name and the space's are never kept, nor anything of the test
  # run's command line, its folder or its branch.
  for word in Slack SECRET-TOKEN claude zsh launchd Volumes 123456 CoffeeShopWiFi 192.168.77 2603:900a example.com router.home \
      EVIL export demo hunter2 suite abc-2-x tasks; do
    ! grep -q -- "$word" "$TMP/dump" || fail "a reading holds '$word': $(grep -- "$word" "$TMP/dump")"
    ! grep -rq -- "$word" "$(host_dir)" || fail "the host folder holds '$word': $(grep -rl -- "$word" "$(host_dir)")"
  done
  ! grep -q 123456 "$TMP/osascript-args.log" || fail "osascript was asked about Slack: $(cat "$TMP/osascript-args.log")"
  [ "$(host_sql 'select cpu_agents, mem_agents_mb from readings;')" = '10.0|508' ] ||
    fail "the agents' share is not in the reading: $(host_sql 'select cpu_agents, mem_agents_mb from readings;')"
  # curl sent 100000 bytes, 1000 of them again, and Slack's 500000 are new.
  [ "$(host_sql 'select net_wifi, wifi_rssi, net_resent_pct from readings;')" = '1|-60|0.17' ] ||
    fail "the network is not in the reading: $(net_row)"
}

# Claude Code gives a hook what the tool was called with on its stdin, and
# host-mark never reads it: it appends the mark and the time, to the
# millisecond, and nothing else. It prints nothing, since what some hooks
# print goes into the agent's context, and exits 0 whatever happens, since a
# hook that exits 2 stops the tool. A mark it does not know is not written,
# and once the folder has gone, as after `host off`, it writes nothing.
case_host_mark_reads_nothing_of_the_tool_call() {
  local dir=$HOME/.config/ocnus/host/marks/demo f out code=0 before after
  f=$dir/ABC-1.build
  mkdir -p "$dir"
  before=$(/bin/date +%s)
  out=$(printf '%s\n' '{"session_id":"s1","hook_event_name":"PreToolUse","tool_name":"Bash","tool_input":{"command":"echo hunter2"}}' |
    "$REPO/cli/host-mark" pre "$f" 2>&1) || code=$?
  after=$(/bin/date +%s)
  [ "$code" = 0 ] || fail "exited $code"
  [ -z "$out" ] || fail "printed something: $out"
  grep -Eqx 'pre [0-9]+\.[0-9]{3}' "$f" && [ "$(grep -c '' "$f")" = 1 ] ||
    fail "did not write one mark with its time to the millisecond: $(cat "$f" 2>&1)"
  awk -v a="$before" -v b="$after" '{ exit !($2 >= a && $2 < b + 1) }' "$f" || fail "the time is not now: $(cat "$f") not in $before..$after"
  ! grep -q hunter2 "$f" || fail "wrote what the tool was called with: $(cat "$f")"
  for out in "post $f" "ask $f" "lunch $f" "pre" ""; do
    # shellcheck disable=SC2086
    out=$("$REPO/cli/host-mark" $out </dev/null 2>&1) || fail "exited non-zero with: $out"
    [ -z "$out" ] || fail "printed something: $out"
  done
  [ "$(cut -d' ' -f1 "$f" | tr '\n' ' ')" = 'pre post ask ' ] || fail "wrong marks: $(cat "$f")"
  rm -rf "$HOME/.config/ocnus/host"
  out=$("$REPO/cli/host-mark" stop "$f" </dev/null 2>&1) || fail "exited non-zero once the folder had gone: $out"
  [ -z "$out" ] || fail "printed something once the folder had gone: $out"
  [ ! -e "$HOME/.config/ocnus/host" ] || fail "wrote once the folder had gone: $(find "$HOME/.config/ocnus/host")"
}

# CoreWLAN can say which network the Wi-Fi has joined, but the recorder
# never asks it.
case_recorder_never_asks_for_the_network_name() {
  local jxa
  jxa=$(sed -n "/^HOST_JXA='/,/^}'/p" "$REPO/cli/lib/host.sh")
  case $jxa in *CWWiFiClient*) ;; *) fail "found no JXA that reads the Wi-Fi in cli/lib/host.sh: $jxa" ;; esac
  ! grep -qi ssid <<<"$jxa" || fail "the JXA asks for the network's name: $(printf '%s\n' "$jxa" | grep -i ssid)"
}

# With an agent tied to its card's step, which the recorder reads from the
# hand-off store, a test run going under it, and the marks of its time: the
# store is read, and never written to.
case_recorder_runs_no_admin_or_network_command() {
  host_demo; recording_on
  handoff_row ABC-2 start done build
  going_run 1799999995 810
  host_marks ABC-2 build prompt 1799999999.000 pre 1800000004.000 post 1800000016.000
  local n before tool
  for n in 1 2 3; do
    mac_sample "$n" $((1800000000 + 10 * (n - 1)))
    host_terminal "$n" t2 ABC-2 abc-2-export '88 1 4096' '800 88 102400' '810 800 10240'
  done
  host_no_agent 4
  before=$(outside_host)
  record
  [ "$(host_rows)" = 2 ] || fail "expected 2 readings, got $(host_rows)"
  [ "$(host_sql "select count(*) from shares where card = 'ABC-2' and step = 'build';")" = 2 ] ||
    fail "did not tie the agent to its step: $(shares_of | tr '\n' ' ')"
  [ "$(splits_of)" = '1800000010|ABC-2|build|build|6.000|4.000|0.000 1800000020|ABC-2|build|build|6.000|4.000|0.000' ] ||
    fail "did not split the agent's time: $(splits_of)"
  [ "$(host_sql 'select count(*) from run_shares where run = 1;')" = 2 ] || fail "did not give the test run a share: $(run_shares_of)"
  for tool in sudo powermetrics wdutil curl ssh nc; do
    [ ! -e "$TMP/$tool-calls.log" ] || fail "ran $tool: $(cat "$TMP/$tool-calls.log")"
  done
  [ "$(outside_host)" = "$before" ] ||
    fail "wrote outside the host folder: $(diff <(printf '%s\n' "$before") <(outside_host))"
}

case_recorder_drops_readings_older_than_90_days() {
  host_demo; recording_on
  local now=1800000000
  host_sql "insert into readings (at, secs, agents) values ($((now - 91 * 86400)), 10, 1), ($((now - 89 * 86400)), 10, 1);
    insert into shares (at, card, phase, step, open, cpu, mem_mb) values
      ($((now - 91 * 86400)), 'ABC-1', 'build', 'build', 1, 5, 100), ($((now - 89 * 86400)), 'ABC-1', 'build', 'review', 1, 5, 100);" >/dev/null
  host_test_run ABC-1 api $((now - 91 * 86400)) 12 4 300
  host_test_run ABC-1 web $((now - 89 * 86400)) 12 4 300
  host_sql "insert into run_shares (at, run, cpu, mem_mb) values ($((now - 91 * 86400)), 1, 5, 100), ($((now - 89 * 86400)), 2, 5, 100);
    insert into splits (at, card, phase, step, host_secs, model_secs) values
      ($((now - 91 * 86400)), 'ABC-1', 'build', 'build', 2, 3), ($((now - 89 * 86400)), 'ABC-1', 'build', 'review', 2, 3);" >/dev/null
  # A wait on the model that started over 90 days ago and ended under, is
  # kept, and one that ended over 90 days ago is not.
  wait_at $((now - 91 * 86400)) 4 ABC-1 build build
  wait_at $((now - 90 * 86400 + 2)) 5 ABC-1 build review
  # A marks file untouched for 100 days, and one touched 80 days ago. Their
  # age is by the clock, as the files' times are.
  host_marks ABC-1 build pre 1.000
  host_marks ABC-2 build pre 1.000
  perl -e 'utime $ARGV[0], $ARGV[0], $ARGV[1] or die; utime $ARGV[2], $ARGV[2], $ARGV[3] or die' \
    $(($(/bin/date +%s) - 100 * 86400)) "$(host_dir)/marks/demo/ABC-1.build" \
    $(($(/bin/date +%s) - 80 * 86400)) "$(host_dir)/marks/demo/ABC-2.build" || fail "could not age the marks files"
  host_tool 1 date "$now"; host_no_agent 1
  record
  [ "$(host_sql 'select at || step from splits;')" = "$((now - 89 * 86400))review" ] ||
    fail "kept the wrong splits: $(host_sql 'select * from splits;')"
  [ "$(host_sql 'select cast(ended as integer) || step from model_waits;')" = "$((now - 90 * 86400 + 2))review" ] ||
    fail "kept the wrong waits on the model: $(host_sql 'select * from model_waits;')"
  [ "$(cd "$(host_dir)/marks" && find . -type f | sort | tr '\n' ' ')" = './demo/ABC-2.build ' ] ||
    fail "kept the wrong marks files: $(cd "$(host_dir)/marks" && find . -type f)"
  [ "$(host_sql 'select at from readings;')" = "$((now - 89 * 86400))" ] ||
    fail "kept the wrong readings: $(host_sql 'select at from readings;')"
  [ "$(host_sql 'select at || step from shares;')" = "$((now - 89 * 86400))review" ] ||
    fail "kept the wrong shares: $(host_sql 'select * from shares;')"
  [ "$(host_sql 'select repo from test_runs;')" = web ] || fail "kept the wrong test runs: $(test_runs)"
  [ "$(run_shares_of)" = "2|$((now - 89 * 86400))|5.0|100" ] || fail "kept the wrong test runs' shares: $(run_shares_of)"
}
