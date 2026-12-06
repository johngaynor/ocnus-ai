# The host: stand-ins for the macOS tools `ocnus host` reads, what they
# print, and the readings. Sourced by test/run.sh.

# Stand-ins for the macOS tools `ocnus host` reads, for tests of the
# recorder. They answer from the files of the current sample, n, which is in
# $TMP/host/n and starts at 1:
#   uname        `uname -s` prints $TMP/host/uname, or Darwin; anything else
#                runs the real one
#   osascript, ps, vm_stat, sysctl, ioreg, df, scutil, netstat, nettop and
#   pmset
#                print $TMP/host/<n>/<tool>, or fail when there is none. ioreg
#                asked for the device tree (-p IODeviceTree) prints
#                $TMP/host/ioreg-tree, which is the same in every sample.
#                osascript also writes the arguments after its script to
#                osascript-args.log, a line a call; every other one writes
#                its name and arguments to host-calls.log.
#   date         `date +%s` prints $TMP/host/<n>/date; anything else runs the
#                real one
#   sleep        logs its seconds to sleep-calls.log, as stub_sleep does, then
#                moves on to the next sample, and copies its hc-ls.json for
#                stub_core, or lists no terminals when it has none. A sample
#                with a file called gone deletes the host folder first, and
#                one called hangup hangs the recorder up, as `hc kill` does.
#                One with a file called sql runs it on the readings, as a
#                test run that ends between two samples writes its row.
#   sudo, powermetrics, wdutil, curl, ssh and nc
#                log their calls, as stub does, and fail
stub_host() {
  local tool
  mkdir -p "$TMP/host/1"
  echo 1 > "$TMP/host/n"
  for tool in osascript ps vm_stat sysctl ioreg df scutil netstat nettop pmset; do
    { printf '#!/usr/bin/env bash\nT=%q\n' "$TMP"; cat <<'STUB'; } > "$TMP/bin/$tool"
f=$T/host/$(cat "$T/host/n")/${0##*/}
[ "${0##*/}" != ioreg ] || case " $* " in *" IODeviceTree "*) f=$T/host/ioreg-tree ;; esac
if [ "${0##*/}" = osascript ]; then
  while [ "$#" -gt 0 ] && [ "$1" != -e ]; do shift; done
  if [ "$#" -ge 2 ]; then shift 2; else set --; fi
  echo "$*" >> "$T/osascript-args.log"
else
  echo "${0##*/} $*" >> "$T/host-calls.log"
fi
[ -f "$f" ] || exit 1
cat "$f"
STUB
    chmod +x "$TMP/bin/$tool"
  done
  { printf '#!/usr/bin/env bash\nT=%q\n' "$TMP"; cat <<'STUB'; } > "$TMP/bin/uname"
if [ "$*" != -s ]; then
  for u in /usr/bin/uname /bin/uname; do [ ! -x "$u" ] || exec "$u" "$@"; done
fi
cat "$T/host/uname" 2>/dev/null || echo Darwin
STUB
  { printf '#!/usr/bin/env bash\nT=%q\n' "$TMP"; cat <<'STUB'; } > "$TMP/bin/date"
f=$T/host/$(cat "$T/host/n")/date
if [ "$*" = +%s ] && [ -f "$f" ]; then cat "$f"; exit 0; fi
exec /bin/date "$@"
STUB
  { printf '#!/usr/bin/env bash\nT=%q\nH=%q\n' "$TMP" "$HOME"; cat <<'STUB'; } > "$TMP/bin/sleep"
echo "$*" >> "$T/sleep-calls.log"
n=$(( $(cat "$T/host/n") + 1 ))
echo "$n" > "$T/host/n"
[ ! -e "$T/host/$n/gone" ] || rm -rf "$H/.config/ocnus/host"
[ ! -f "$T/host/$n/sql" ] || sqlite3 -init /dev/null -batch "$H/.config/ocnus/host/readings.db" < "$T/host/$n/sql" >/dev/null
if [ -f "$T/host/$n/hc-ls.json" ]; then cp "$T/host/$n/hc-ls.json" "$T/hc-ls.json"
else echo '{"terminals":[]}' > "$T/hc-ls.json"
fi
[ ! -e "$T/host/$n/hangup" ] || kill -HUP "$PPID"
exit 0
STUB
  chmod +x "$TMP/bin/uname" "$TMP/bin/date" "$TMP/bin/sleep"
  for tool in sudo powermetrics wdutil curl ssh nc; do stub "$tool" 1; done
}

# Write what the tool $2 prints in sample $1: host_tool <n> <tool> <output>.
host_tool() { mkdir -p "$TMP/host/$1"; printf '%s\n' "$3" > "$TMP/host/$1/$2"; }

# vm_stat's output, with the counts that make a reading, of 16 KB pages:
#   vm_stat_out <anonymous> <purgeable> <wired> <compressor> <swapins> <swapouts>
vm_stat_out() {
  printf 'Mach Virtual Memory Statistics: (page size of 16384 bytes)
Pages free:                               5030.
Pages wired down:                       %8s.
Pages purgeable:                        %8s.
"Translation faults":                 14569437630.
Anonymous pages:                        %8s.
Pages occupied by compressor:           %8s.
Swapins:                                %8s.
Swapouts:                               %8s.\n' "$3" "$2" "$1" "$4" "$5" "$6"
}
# ioreg's Statistics line for one disk, with its bytes read and written.
ioreg_out() {
  printf '+-o IOBlockStorageDriver  <class IOBlockStorageDriver>\n    "Statistics" = {"Operations (Write)"=81848662,"Bytes (Read)"=%s,"Errors (Write)"=0,"Bytes (Write)"=%s,"Operations (Read)"=179738519}\n' "$1" "$2"
}
# df -k's output for the home folder's disk: its size and what is available,
# in KB.
df_out() {
  printf 'Filesystem   1024-blocks      Used Available Capacity iused      ifree %%iused  Mounted on\n/dev/disk3s1 %s 1 %s 50%% 6917751 4724709840    0%%   /System/Volumes/Data\n' "$1" "$2"
}
# scutil --nwi's output, with the interface the host's traffic goes by, $1,
# or none when it is left out, and the interface's addresses.
nwi_out() {
  printf 'Network information\n\nIPv4 network interface information\n'
  if [ -n "${1:-}" ]; then
    printf '     %s : flags      : 0x7 (IPv4,IPv6,DNS)\n           address    : 192.168.77.20\n           reach      : 0x00000002 (Reachable)\n' "$1"
  else
    printf '   No IPv4 states found\n'
  fi
  printf '\n   REACH : flags 0x00000002 (Reachable)\n\nIPv6 network interface information\n   No IPv6 states found\n\n'
  printf 'Network interfaces: %s\n' "${1:-}"
}
# netstat -ibn's output for the interface $1, whose link is number $2, with
# its bytes in, $3, and out, $4, and an address line after the link's. With
# nomac as $5, the link's line has no address, as a tunnel's has not.
netstat_out() {
  local mac=a4:83:e7:12:34:56
  [ "${5:-}" != nomac ] || mac=
  printf 'Name       Mtu   Network       Address            Ipkts Ierrs     Ibytes    Opkts Oerrs     Obytes  Coll\n'
  printf '%-10s 1500  <Link#%s>   %17s 20441931     0 %s 15338345     0 %s     0\n' "$1" "$2" "$mac" "$3" "$4"
  printf '%-10s 1500  192.168.77    192.168.77.20   20441931     - %s 15338345     - %s     -\n' "$1" "$3" "$4"
}
# pmset -g batt's output, drawing from $1: AC or Battery.
pmset_out() {
  printf "Now drawing from '%s Power'\n -InternalBattery-0 (id=30474339)\t83%%; discharging; 4:12 remaining present: true\n" "$1"
}
# What osascript prints in sample $1 after the cores' ticks for the Wi-Fi
# interface, $2, or none when it is empty, with its signal and noise in dBm,
# $3 and $4, and for the power: the thermal state, $5, and Low Power Mode, $6.
# It goes after mac_sample or host_tool has written the cores' ticks:
#   wifi_power <n> <interface> <rssi> <noise> <thermal> <low power>
wifi_power() {
  { echo @wifi; [ -z "$2" ] || echo "$2 $3 $4"; echo @power; echo "$5 $6"; } >> "$TMP/host/$1/osascript"
}

# The device tree of a Mac with an E core and then a P core.
IOREG_TREE='+-o cpus  <class IOPlatformDevice, id 0x100000266>
  +-o cpu0@0  <class IOPlatformDevice, id 0x10000025d>
  |     "logical-cpu-id" = 0
  |     "cluster-type" = <"E">
  +-o cpu1@100  <class IOPlatformDevice, id 0x100000262>
  |     "cluster-type" = <"P">
  |     "logical-cpu-id" = 1'

# An agent open in sample $1, in the space demo: herdr-core lists the
# terminal t1, labelled with the space, whose shell is the process 77, and ps
# shows the agent, 500, as its child, each with its pid, ppid and RSS in KB.
# With closed as $2, the terminal holds its shell alone. Every sample before
# it is the same unless written again.
host_agent() {
  mkdir -p "$TMP/host/$1"
  printf '%s\n' '{"terminals":[{"address":"t1","agent":"claude","state":"live","labels":{"ocnus.space":"demo"}}]}' \
    > "$TMP/host/$1/hc-ls.json"
  printf '%s\n' '{"address":"t1","pid":77,"state":"live"}' > "$TMP/hc-get-t1.json"
  if [ "${2:-}" = closed ]; then host_tool "$1" ps $'    1     0  20480\n   77     1   4096'
  else host_tool "$1" ps $'    1     0  20480\n   77     1   4096\n  500    77 409600'
  fi
  [ "$1" != 1 ] || cp "$TMP/host/1/hc-ls.json" "$TMP/hc-ls.json"
}
# No agent open in sample $1: herdr-core lists no terminal of a space.
host_no_agent() {
  mkdir -p "$TMP/host/$1"
  echo '{"terminals":[]}' > "$TMP/host/$1/hc-ls.json"
  host_tool "$1" ps $'    1     0  20480\n   77     1   4096\n  500    77 409600'
  [ "$1" != 1 ] || cp "$TMP/host/1/hc-ls.json" "$TMP/hc-ls.json"
}
# A terminal open in sample $1, in the space demo, labelled as `task new` and
# `task start` label an agent's: herdr-core lists the terminal $2, labelled
# with the space, the card $3 and the tab $4, and `hc get` gives it those
# labels and its shell, the first of its processes. Each process, as
# "pid ppid rss", goes on the sample's ps after those already there, and the
# terminal on its list after those already there, so a sample can hold
# several. With HOST_STATUS set, the terminal has that status on the list,
# as hc ls gives one: working, idle, done, blocked or error. Without it, it
# has none, as one whose agent has reported none. It goes after mac_sample,
# and after work_sample in test/shared/host.sh, which leaves a sample with
# no terminal:
#   [HOST_STATUS=<status>] host_terminal <n> <terminal> <card> <tab> <pid ppid rss>...
host_terminal() {
  local n=$1 t=$2 card=$3 tab=$4 list p pp rss
  shift 4
  mkdir -p "$TMP/host/$n"
  list=$(cat "$TMP/host/$n/hc-ls.json" 2>/dev/null) || list='{"terminals":[]}'
  printf '%s' "$list" | jq -c --arg t "$t" --arg card "$card" --arg tab "$tab" --arg status "${HOST_STATUS:-}" \
    '.terminals += [{address: $t, agent: "claude", state: "live",
      labels: {"ocnus.space": "demo", "ocnus.card": $card, "ocnus.tab": $tab}}
      + (if $status == "" then {} else {status: $status} end)]' > "$TMP/host/$n/hc-ls.json"
  read -r p pp rss <<< "$1"
  jq -nc --arg t "$t" --argjson pid "$p" --arg card "$card" --arg tab "$tab" \
    '{address: $t, pid: $pid, state: "live",
      labels: {"ocnus.space": "demo", "ocnus.card": $card, "ocnus.tab": $tab}}' > "$TMP/hc-get-$t.json"
  for p in "$@"; do
    read -r p pp rss <<< "$p"
    printf '%5s %5s %6s\n' "$p" "$pp" "$rss" >> "$TMP/host/$n/ps"
  done
  [ "$n" != 1 ] || cp "$TMP/host/1/hc-ls.json" "$TMP/hc-ls.json"
}
# The CPU time of the agents' processes that osascript prints in sample $1,
# after the cores' ticks, so it goes after mac_sample or host_tool has
# written those: agent_times <n> <pid> <secs> [<pid> <secs> …].
agent_times() {
  local n=$1
  shift
  { echo @time; while [ "$#" -ge 2 ]; do echo "$1 $2"; shift 2; done; } >> "$TMP/host/$n/osascript"
}
# The pids osascript was given in sample $1, in order of number.
osascript_pids() {
  sed -n "${1}p" "$TMP/osascript-args.log" 2>/dev/null | tr ' ' '\n' | sed '/^$/d' | sort -n | tr '\n' ' ' | sed 's/ $//'
}

# Sample $1 of a Mac with two cores, at the time $2, with an agent open, on
# Wi-Fi and on AC power: every tool answers, and each counter has gone up by
# the same amount since the sample before, 10 seconds earlier.
mac_sample() {
  local n=$1
  host_tool "$n" date "$2"
  host_tool "$n" osascript "$((300 * n)) $((100 * n)) $((600 * n)) 0
$((300 * n)) $((100 * n)) $((600 * n)) 0"
  wifi_power "$n" en0 -60 -90 0 0
  host_tool "$n" vm_stat "$(vm_stat_out 100000 4000 50000 10048 $((10 * n)) $((5 * n)))"
  host_tool "$n" sysctl '1
total = 2048.00M  used = 512.00M  free = 1536.00M  (encrypted)'
  host_tool "$n" ioreg "$(ioreg_out $((1048576 * n)) $((2097152 * n)))"
  host_tool "$n" df "$(df_out 1000000 400000)"
  host_tool "$n" scutil "$(nwi_out en0)"
  host_tool "$n" netstat "$(netstat_out en0 12 $((1048576 * n)) $((524288 * n)))"
  host_tool "$n" nettop ",bytes_out,re-tx,
launchd.1,0,0,
curl.555,$((100000 * n)),$((1000 * n)),"
  host_tool "$n" pmset "$(pmset_out AC)"
  host_agent "$n"
  printf '%s\n' "$IOREG_TREE" > "$TMP/host/ioreg-tree"
}

# The host folder, and its readings.
host_dir() { printf '%s' "$HOME/.config/ocnus/host"; }
host_db() { printf '%s' "$HOME/.config/ocnus/host/readings.db"; }
# A query of the readings.
host_sql() { sqlite3 -init /dev/null -batch "$(host_db)" "$1" 2>&1; }
# One column of the newest reading, as sqlite3 prints it (NULL as nothing).
host_row() { host_sql "select $1 from readings order by at desc limit 1;"; }
host_rows() { host_sql 'select count(*) from readings;'; }
# The calls that started the recorder.
recorder_runs() { hc_calls | grep -- '--name ocnus-host' || true; }

# The marks of an agent's time, as Claude Code's hooks write them with
# cli/host-mark, for the card $1 of the space demo in the phase $2: each mark
# and its time after them, in seconds since 1970, a line each, after those
# already there.
#   host_marks <card> <phase> <mark> <time> [<mark> <time>...]
host_marks() {
  local f=$HOME/.config/ocnus/host/marks/demo/$1.$2
  shift 2
  mkdir -p "${f%/*}"
  while [ "$#" -ge 2 ]; do printf '%s %s\n' "$1" "$2" >> "$f"; shift 2; done
}
# A reading at $1 covering the $7 seconds before it, or 10, on a Mac of 4
# cores, with one agent open, whose share is the card $2, the phase $3 and
# the step $4, or none, at 5% of the cores and 100 MB, and whose split is $5
# seconds on the host and $6 waiting on the model.
#   split_at <at> <card> <phase> <step> <host secs> <model secs> [<secs>]
split_at() {
  host_sql "insert into readings (at, secs, agents, cores) values ($1, ${7:-10}, 1, 4);
    insert into shares (at, card, phase, step, open, cpu, mem_mb) values ($1, '$2', '$3', nullif('$4', ''), 1, 5, 100);
    insert into splits (at, card, phase, step, host_secs, model_secs) values ($1, '$2', '$3', nullif('$4', ''), $5, $6);" >/dev/null
}
# A wait on the model that ended at $1 and took the $2 seconds before it, of
# the agent on the card $3, the phase $4 and the step $5, or ABC-1's build
# step.
#   wait_at <ended> <secs> [<card> <phase> <step>]
wait_at() {
  host_sql "insert into model_waits (card, phase, step, started, ended)
    values ('${3:-ABC-1}', '${4:-build}', '${5:-build}', $1 - $2, $1);" >/dev/null
}

# --- test runs --------------------------------------------------------------

# A test run's row, put straight into the readings, started at $3, which
# took $4 seconds, used $5 seconds of CPU and held $6 MB at most, with $7
# seconds of recording's own CPU, or none, and $8 as the fingerprint of its
# command, or none, as a run from before they were kept:
#   host_test_run <card> <repo> <started> <secs> <cpu secs> <mem MB> [<watch secs>] [<cmd>]
host_test_run() {
  host_sql "insert into test_runs (card, repo, started, ended, secs, cpu_secs, mem_mb, watch_secs, pid, cut, cmd)
    values ('$1', '$2', $3, $3 + $4, $4, $5, $6, ${7:-NULL}, 99999, 0, ${8:-NULL});" >/dev/null
}
