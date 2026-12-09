# Tests for the Memory mod (herdr/mods/memory): the reading it works out from
# what macOS's tools print, what it runs and draws, and what the docs say of
# it. The reading is worked out in reading.js, which imports nothing, so node
# runs it here on canned text: no case runs sysctl, vm_stat, ps or perl.
# What main.js runs and draws is read from its source, since only Herdr can
# run it. Sourced by test/run.sh.

MEMORY=$ROOT/herdr/mods/memory

# node, which runs reading.js: the binary of the one on the PATH the run
# starts with. setup narrows the PATH to /usr/bin and /bin, where node rarely
# is, and a version manager's stand-in for node would not run with that PATH
# and a throwaway home. Empty when there is no node.
NODE=$(node -p 'process.execPath' 2>/dev/null) || NODE=

# A Mac's memory, as sysctl's hw.memsize gives it: 16 GB in bytes.
GB16=17179869184

# What sysctl prints for the three values the mod asks it for: the Mac's
# memory in bytes, $1, the pressure level, $2, and the swap in use as
# vm.swapusage writes it, $3, such as 512.00M.
sysctl_out() {
  printf 'hw.memsize: %s\nkern.memorystatus_vm_pressure_level: %s\nvm.swapusage: total = 8192.00M  used = %s  free = 1024.00M  (encrypted)\n' "$1" "$2" "$3"
}

# The vm_stat that case_recorder_reads_the_host, in test/host-recorder.sh,
# gives the recorder for the reading it checks: 156048 pages of 16 KB in use,
# which the recorder writes down as 2438 MB.
vm_out() { vm_stat_out 100000 4000 50000 10048 1012 503; }

# What `ps -axc -o pid=,comm=` prints: each process's pid, then its
# command's name, which can hold spaces. Two of these are claude.
PS_OUT='    1 launchd
  501 claude
  502 Claude
  503 Claude Helper (Renderer)
  504 claude-x
  505 node
  506 claude'

# What the mod's perl read prints: `<pid> <bytes>`, each process's physical
# footprint, for every pid in PS_OUT. The two claude processes' are 700 MB
# and 900 MB, 1600 MB in all, which reads as 1.6 GB.
FOOT_OUT='1 19120128
501 734003200
502 249167872
503 386859008
504 52428800
505 102398976
506 943718400'

# reading_js <sysctl> <vm_stat> <ps> <footprints> <checks>: what node prints
# for the checks, which are JavaScript run after reading.js as one module, so
# they call what it exports by name. r is the reading of the four texts.
# Fails, saying why, when there is no node or no reading.js.
reading_js() {
  [ -n "$NODE" ] ||
    { echo "there is no node on the PATH the tests started with, and it takes one to run reading.js"; return 1; }
  [ -f "$MEMORY/reading.js" ] || { echo "there is no herdr/mods/memory/reading.js"; return 1; }
  {
    cat "$MEMORY/reading.js"
    printf '\n%s\n%s\n' \
      'const r = reading(process.env.MEM_SYSCTL, process.env.MEM_VM_STAT, process.env.MEM_PS, process.env.MEM_FOOT);' "$5"
  } | MEM_SYSCTL=$1 MEM_VM_STAT=$2 MEM_PS=$3 MEM_FOOT=$4 "$NODE" --input-type=module 2>&1
}

# The mod's code in the files named, without the lines that are comments.
memory_code() {
  local f
  for f in "$@"; do grep -v '^ *//' "$MEMORY/$f"; done
}

# --- the reading ------------------------------------------------------------

# Memory used is counted as the recorder counts mem_used_mb: anonymous pages
# less purgeable, plus wired and the compressor's. So the recorder's 2438 MB
# is 2438 MB here, and reads 2.4 of the 16 GB.
case_memory_used_is_what_the_recorder_records() {
  local out
  out=$(reading_js "$(sysctl_out "$GB16" 1 0.00M)" "$(vm_out)" "$PS_OUT" "$FOOT_OUT" \
    'console.log(Math.round(r.used / 1048576), r.total, gb(r.used), outOf(r.total));') || { fail "$out"; return; }
  [ "$out" = "2438 $GB16 2.4 / 16 GB" ] ||
    fail "the recorder's 2438 MB of a 16 GB Mac is not 2438 MB, read as 2.4 and / 16 GB: $out"
  # The card's own example, and a total that is not a whole number of GB.
  out=$(reading_js '' '' '' '' \
    'console.log(gb(9.4 * 1024 ** 3), outOf(16 * 1024 ** 3) + ",", gb(10 * 1024 ** 3), outOf(6.5 * 1024 ** 3));') ||
    { fail "$out"; return; }
  [ "$out" = '9.4 / 16 GB, 10.0 / 6.5 GB' ] || fail "9.4 of 16 GB and 10 of 6.5 GB do not read as that: $out"
}

# A bar is as high as the share of the Mac's memory in use, and its colour is
# macOS's memory pressure at that reading: levels 1, 2 and 4 are normal,
# warning and critical, which main.js draws in the theme's green, yellow and
# red. It takes a reading every two seconds, and none while nobody can see
# the window, as the CPU mod does.
case_memory_bar_is_the_share_in_use_coloured_by_pressure() {
  local out level f=$MEMORY/main.js want sample
  out=$(reading_js "$(sysctl_out "$GB16" 1 0.00M)" "$(vm_out)" "$PS_OUT" "$FOOT_OUT" \
    'console.log(share(r).toFixed(4), r.pressure);') || { fail "$out"; return; }
  [ "$out" = '0.1488 normal' ] || fail "156048 pages of 16 KB are not 0.1488 of 16 GB, at normal pressure: $out"
  # More in use than the Mac has, as its total read wrongly would give: a
  # bar as high as the history, and no higher.
  out=$(reading_js "$(sysctl_out 1073741824 1 0.00M)" "$(vm_out)" "$PS_OUT" "$FOOT_OUT" 'console.log(share(r));') ||
    { fail "$out"; return; }
  [ "$out" = 1 ] || fail "2.4 GB in use of 1 GB is a share of $out, not 1"
  # A level macOS does not have, or none, is no pressure the mod can name.
  for level in '2 warning' '4 critical' '3 null' ' null'; do
    out=$(reading_js "$(sysctl_out "$GB16" "${level%% *}" 0.00M)" "$(vm_out)" "$PS_OUT" "$FOOT_OUT" 'console.log(r.pressure);') ||
      { fail "$out"; return; }
    [ "$out" = "${level#* }" ] || fail "pressure level '${level%% *}' is $out, not ${level#* }"
  done
  [ -f "$f" ] || { fail "there is no herdr/mods/memory/main.js"; return; }
  for want in 'const SAMPLE_MS = 2000;' 'cx.timer.every(SAMPLE_MS, ' 'window()?.visible === false' \
    'normal: t.ansi2' 'warning: t.ansi3' 'critical: t.ansi1' 'share(s)' 'if (checking()) return;'; do
    grep -qF -- "$want" "$f" || fail "main.js does not have: $want"
  done
  # What `herdr-app check` draws, where no reading is taken: a bar of each colour.
  sample=$(awk '/^const SAMPLE = /{ on = 1 } on { print } on && /^\];/{ exit }' "$f")
  for want in normal warning critical; do
    case $sample in *"\"$want\""*) ;; *) fail "main.js's sample for herdr-app check has no bar at $want pressure: $sample" ;; esac
  done
}

# What the claude processes hold is the sum of the physical footprints of
# every process whose command is exactly claude, matched by pid: not the
# Claude app or its helpers, not a command that only starts with it, and not
# what an agent runs, such as node, though perl printed a footprint for each.
# ps lists an agent as claude where top lists it by its version. With none,
# and with no swap in use, the figure is 0. Swap is read as vm.swapusage
# writes it, in M, G or K.
case_memory_counts_claude_and_swap() {
  local out swap
  out=$(reading_js "$(sysctl_out "$GB16" 1 512.00M)" "$(vm_out)" "$PS_OUT" "$FOOT_OUT" \
    'console.log(r.claude / 1048576, gb(r.claude), r.swap, gb(r.swap), JSON.stringify(claudePids(process.env.MEM_PS)));') ||
    { fail "$out"; return; }
  [ "$out" = '1600 1.6 536870912 0.5 ["501","506"]' ] ||
    fail "the two claude processes, pids 501 and 506, do not hold 1600 MB, read as 1.6, beside 512 MB of swap, read as 0.5: $out"
  out=$(reading_js "$(sysctl_out "$GB16" 1 0.00M)" "$(vm_out)" "$(printf '%s\n' "$PS_OUT" | grep -v ' claude$')" "$FOOT_OUT" \
    'console.log(r.claude, gb(r.claude), r.swap, gb(r.swap), JSON.stringify(claudePids(process.env.MEM_PS)));') ||
    { fail "$out"; return; }
  [ "$out" = '0 0 0 0 []' ] || fail "no claude process and no swap in use are not 0, read as 0: $out"
  for swap in '1.50G 1610612736 1.5' '2048.00K 2097152 0.0' '0.00M 0 0'; do
    # shellcheck disable=SC2086
    set -- $swap
    out=$(reading_js "$(sysctl_out "$GB16" 1 "$1")" "$(vm_out)" "$PS_OUT" "$FOOT_OUT" 'console.log(r.swap, gb(r.swap));') ||
      { fail "$out"; return; }
    [ "$out" = "$2 $3" ] || fail "swap of $1 is not $2 bytes, read as $3: $out"
  done
}

# A claude process counts at its physical footprint, which holds what macOS
# has compressed or swapped out of it, and not at its resident memory, which
# does not. The card's own example: an idle agent with 33 MB resident and a
# 181 MB footprint, 174 MB of it compressed, counts as 181 MB.
case_memory_counts_claude_at_its_footprint() {
  local out
  out=$(reading_js "$(sysctl_out "$GB16" 2 0.00M)" "$(vm_out)" "$(printf '%s\n' '    1 launchd' ' 4242 claude')" \
    "$(printf '%s\n' '1 19120128' "4242 $((181 * 1048576))")" 'console.log(r.claude / 1048576);') ||
    { fail "$out"; return; }
  [ "$out" = 181 ] || fail "a claude process with a 181 MB footprint does not count as 181 MB: $out"
}

# Without the Mac's total, or without one of vm_stat's counts, there is no
# reading: one short line says which tool gave none, and no figure is worked
# out from what is missing. A value the mod can do without, such as swap, is
# left unknown, and the rest of the reading is kept.
case_memory_without_a_reading_gives_a_reason() {
  local out text sysctl vm show='console.log(JSON.stringify(r), Object.values(r).some(Number.isNaN));'
  sysctl=$(sysctl_out "$GB16" 1 0.00M)
  vm=$(vm_out)
  # sysctl printed nothing, as where it is not macOS's, the other two values
  # alone, or a total that is no amount of memory.
  for text in '' "$(printf '%s\n' "$sysctl" | grep -v '^hw\.memsize')" "$(sysctl_out 0 1 0.00M)" "$(sysctl_out '' 1 0.00M)"; do
    out=$(reading_js "$text" "$vm" "$PS_OUT" "$FOOT_OUT" "$show") || { fail "$out"; return; }
    [ "$out" = '{"reason":"no reading from sysctl"} false' ] ||
      fail "sysctl without the Mac's total gave something other than a reason: $out, from: $text"
  done
  # vm_stat printed nothing, its first line alone, no page size, or all but
  # one of the four counts.
  for text in '' "$(printf '%s\n' "$vm" | head -n 1)" "$(printf '%s\n' "$vm" | sed 1d)" \
    "$(printf '%s\n' "$vm" | grep -v '^Anonymous pages')" "$(printf '%s\n' "$vm" | grep -v '^Pages purgeable')" \
    "$(printf '%s\n' "$vm" | grep -v '^Pages wired down')" "$(printf '%s\n' "$vm" | grep -v '^Pages occupied by compressor')"; do
    out=$(reading_js "$sysctl" "$text" "$PS_OUT" "$FOOT_OUT" "$show") || { fail "$out"; return; }
    [ "$out" = '{"reason":"no reading from vm_stat"} false' ] ||
      fail "vm_stat without a count gave something other than a reason: $out, from: $text"
  done
  # The total alone from sysctl, and nothing from ps: memory used is known,
  # and the pressure, the swap and what claude holds are not.
  out=$(reading_js "hw.memsize: $GB16" "$vm" '' "$FOOT_OUT" \
    'console.log(JSON.stringify(r), Object.values(r).some(Number.isNaN), gb(r.used), gb(r.swap), gb(r.claude));') ||
    { fail "$out"; return; }
  [ "$out" = "{\"total\":$GB16,\"used\":2556690432,\"pressure\":null,\"swap\":null,\"claude\":null} false 2.4 – –" ] ||
    fail "a reading without the pressure, the swap and ps did not keep the rest, with the unknown as –: $out"
  # ps listed claude processes, but no footprint could be read for them,
  # whether perl printed nothing or only other processes': what claude holds
  # is not known, and the bar, memory used, the pressure and the swap are kept.
  for text in '' "$(printf '%s\n' "$FOOT_OUT" | grep -v '^50[16] ')"; do
    out=$(reading_js "$(sysctl_out "$GB16" 2 512.00M)" "$vm" "$PS_OUT" "$text" \
      'console.log(JSON.stringify(r), share(r).toFixed(4), gb(r.used), gb(r.swap), gb(r.claude));') ||
      { fail "$out"; return; }
    [ "$out" = "{\"total\":$GB16,\"used\":2556690432,\"pressure\":\"warning\",\"swap\":536870912,\"claude\":null} 0.1488 2.4 0.5 –" ] ||
      fail "a reading with no footprint for the claude processes did not keep the rest, with claude as –: $out, from: $text"
  done
  # main.js draws the reason where the claude and swap figures go, as the CPU
  # mod draws its error, with – for memory used.
  [ -f "$MEMORY/main.js" ] || { fail "there is no herdr/mods/memory/main.js"; return; }
  grep -qF 'text_color(t.blocked).truncate().child(error)' "$MEMORY/main.js" ||
    fail "main.js does not draw the reason on one line, in the colour the CPU mod draws its error in"
}

# What `top -l 1 -pid <pid> -stats pid,mem` prints, given the pid, $1, and
# its MEM, $2: top's summary, then its header and the line for the pid.
top_out() {
  printf '%s\n' 'Processes: 809 total, 6 running, 803 sleeping, 4932 threads ' '2026/12/09 08:58:20' \
    'Load Avg: 28.38, 26.28, 24.58 ' 'PhysMem: 29G used (3495M wired, 584M compressor), 6907M unused.' '' \
    'PID    MEM  ' "$1  $2  "
}

# The checks that print, for each line of top's output in the env's
# MEM_TOPS, a line each, what topBytes reads in it for the pid in ps's
# output, then whether that has run away and the warning, if any.
FSEVENTSD_JS='const pid = fseventsdPid(process.env.MEM_PS);
for (const top of JSON.parse(process.env.MEM_TOPS)) {
  const bytes = topBytes(top, pid);
  console.log(bytes, runaway(bytes), JSON.stringify(warning(bytes)));
}'

# fseventsd_js <ps> <top>...: what FSEVENTSD_JS prints for the tops given.
fseventsd_js() {
  local ps=$1 tops
  shift
  tops=$(jq -cn '$ARGS.positional' --args "$@")
  MEM_TOPS=$tops reading_js '' '' "$ps" '' "$FSEVENTSD_JS"
}

# The ps the mod reads, with fseventsd as pid 322.
PS_FSEVENTSD="$PS_OUT
  322 fseventsd"

# Once fseventsd, macOS's file-event daemon, holds more than a GB, compressed
# memory included, which top's MEM counts, the mod warns: the warning names
# fseventsd, gives what it holds in GB to one decimal and gives the command
# that frees it. top writes MEM in B, K, M or G, with a + or - after it when
# the process grew or shrank. The pid is the one ps lists as fseventsd.
case_memory_warns_when_fseventsd_runs_away() {
  local out want
  out=$(fseventsd_js "$PS_FSEVENTSD" "$(top_out 322 4176K)" "$(top_out 322 1023M)" "$(top_out 322 1025M)" \
    "$(top_out 322 3.2G+)" "$(top_out 322 20G)" "$(top_out 322 '21.1G-')" "$(top_out 322 512B)") || { fail "$out"; return; }
  want='4276224 false null
1072693248 false null
1074790400 true ["fseventsd holds 1.0 GB","free it: sudo killall fseventsd"]
3435973837 true ["fseventsd holds 3.2 GB","free it: sudo killall fseventsd"]
21474836480 true ["fseventsd holds 20.0 GB","free it: sudo killall fseventsd"]
22655952486 true ["fseventsd holds 21.1 GB","free it: sudo killall fseventsd"]
512 false null'
  [ "$out" = "$want" ] || fail "top's MEM for fseventsd is not read as wanted (< wanted, > read):
$(diff <(printf '%s\n' "$want") <(printf '%s\n' "$out"))"
}

# While fseventsd holds a GB or less, as after a restart, there is no
# warning, and none when what it holds cannot be read: top printed nothing,
# printed no line for its pid, or ps lists no fseventsd. What fseventsd holds
# is no part of the reading, so its figures are as before.
case_memory_no_warning_while_fseventsd_is_well_or_unread() {
  local out want
  out=$(fseventsd_js "$PS_FSEVENTSD" "$(top_out 322 1024M)" "$(top_out 322 1G)" "$(top_out 322 4M)" '' \
    "$(top_out 323 20G)" "$(top_out 322 '')") || { fail "$out"; return; }
  want='1073741824 false null
1073741824 false null
4194304 false null
null false null
null false null
null false null'
  [ "$out" = "$want" ] || fail "fseventsd at a GB or less, or unread, gave a warning (< wanted, > read):
$(diff <(printf '%s\n' "$want") <(printf '%s\n' "$out"))"
  out=$(fseventsd_js "$PS_OUT" "$(top_out 322 20G)") || { fail "$out"; return; }
  [ "$out" = 'null false null' ] || fail "with no fseventsd in ps, top's line for another pid gave: $out"
  out=$(reading_js "$(sysctl_out "$GB16" 1 512.00M)" "$(vm_out)" "$PS_FSEVENTSD" "$FOOT_OUT" 'console.log(JSON.stringify(r));') ||
    { fail "$out"; return; }
  [ "$out" = "{\"total\":$GB16,\"used\":2556690432,\"pressure\":\"normal\",\"swap\":536870912,\"claude\":1677721600}" ] ||
    fail "a ps that lists fseventsd changed the reading: $out"
}

# --- what it runs -----------------------------------------------------------

# The mod reads macOS itself, so it shows the same whether recording is on or
# off: its code runs sysctl, vm_stat, ps, perl and top, each by its full path,
# and nothing else, and it names nothing of ocnus's or of the recorder's. The
# claude processes' footprints are read with perl, not top or footprint,
# since either costs several times the CPU a reading may take. top is run
# once, for fseventsd alone, since perl may not read a root process's
# footprint and footprint needs root, and only every 30 seconds
# (case_memory_reads_fseventsd_with_top_every_30_seconds). reading.js imports
# nothing, which is what lets node run it here.
case_memory_mod_reads_macos_alone() {
  local f code runs want from
  for f in main.js reading.js; do
    [ -f "$MEMORY/$f" ] || { fail "there is no herdr/mods/memory/$f"; return; }
  done
  code=$(memory_code main.js reading.js)
  runs=$(grep -o 'exec([^,)]*' <<< "$code" | LC_ALL=C sort | tr '\n' ' ')
  [ "$runs" = 'exec("/bin/ps" exec("/usr/bin/perl" exec("/usr/bin/top" exec("/usr/bin/vm_stat" exec("/usr/sbin/sysctl" ' ] ||
    fail "the mod does not run sysctl, vm_stat, ps, perl and top alone, once each: $runs"
  for want in '"hw.memsize", "kern.memorystatus_vm_pressure_level", "vm.swapusage"' '"-axc", "-o", "pid=,comm="'; do
    grep -qF -- "$want" "$MEMORY/main.js" || fail "main.js does not ask for: $want"
  done
  for want in ocnus readings.db sqlite3 herdr-app; do
    ! grep -qiF -- "$want" <<< "$code" || fail "the mod's code names $want: $(grep -iF -- "$want" <<< "$code")"
  done
  ! grep -qw hc <<< "$code" || fail "the mod's code names hc: $(grep -w hc <<< "$code")"
  from=$(memory_code main.js | sed -n 's/^import .* from "\(.*\)";$/\1/p' | LC_ALL=C sort | tr '\n' ' ')
  [ "$from" = './reading.js gpui-base gpui-kit herdr ' ] ||
    fail "main.js imports from something other than Herdr's modules and reading.js: $from"
  ! grep -qE '^import |require\(|process\.' <<< "$(memory_code reading.js)" ||
    fail "reading.js imports something, or reads the process it runs in, so node cannot run it as Herdr does"
}

# The mod reads what fseventsd holds with top, the one tool that reads
# another user's process's footprint without root, for the pid ps lists as
# fseventsd. top costs about 0.6 s of CPU, so it runs once every 30 seconds,
# one at a time, and none while nobody can see the window, which still warns
# within a minute. Under herdr-app check, the mod draws the warning face too,
# from a sample over a GB.
case_memory_reads_fseventsd_with_top_every_30_seconds() {
  local f=$MEMORY/main.js want watch
  [ -f "$f" ] || { fail "there is no herdr/mods/memory/main.js"; return; }
  for want in 'const TOP_MS = 30000;' 'cx.timer.every(TOP_MS, ' 'fseventsdPid(ps)' \
    'exec("/usr/bin/top", ["-l", "1", "-pid", pid, "-stats", "pid,mem"], { timeout: TIMEOUT_MS })' \
    'topBytes(top, pid)' 'warning(fseventsd)'; do
    grep -qF -- "$want" "$f" || fail "main.js does not have: $want"
  done
  # The method that runs top: from its line to the next method's.
  watch=$(awk '/^  watch\(cx\) \{/{ on = 1 } on { print } on && /^  \}$/{ exit }' "$f")
  [ -n "$watch" ] || { fail "main.js has no watch(cx) method, which runs top"; return; }
  for want in 'window()?.visible === false' 'this.watching' '/usr/bin/top'; do
    case $watch in *"$want"*) ;; *) fail "main.js's watch(cx) does not have: $want" ;; esac
  done
  grep -qE '^const FSEVENTSD_SAMPLE = [0-9.]+ \* GB;' "$f" ||
    fail "main.js has no FSEVENTSD_SAMPLE in GB, for the warning face herdr-app check draws"
  grep -qF 'FSEVENTSD_SAMPLE, "runaway")' "$f" ||
    fail "main.js does not draw the warning face from FSEVENTSD_SAMPLE under checking()"
}

# --- the docs ---------------------------------------------------------------

# herdr/README.md's What's here has a row for the mod, which links to its
# docs file, and that file says which processes count as claude, that the
# figure is their footprint, with compressed and swapped memory, and not
# their resident memory, and that it is for macOS only. It also says when
# the mod warns, past 1 GB of fseventsd's, what the warning says, the
# command that frees it, and that the mod reads it with top. The default
# layout's docs file names the mod. The sentence on Linux in
# guide/what-is-still-off.md names it with the CPU mod.
# A sentence may wrap onto the next line, so each docs file is read as one.
case_readmes_describe_the_memory_mod() {
  local f=$ROOT/herdr/guide/mods/memory.md text
  grep -qF '| [`mods/memory/`](guide/mods/memory.md) |' "$ROOT/herdr/README.md" ||
    fail "herdr/README.md's What's here has no row for mods/memory/ that links to its docs file"
  [ -f "$f" ] || { fail "there is no herdr/guide/mods/memory.md"; return; }
  text=$(tr '\n' ' ' < "$f")
  case $text in *'every process whose command is `claude`'*) ;;
    *) fail "herdr/guide/mods/memory.md does not say which processes count as claude" ;; esac
  case $text in *'`claude` is the physical footprint of every process'*) ;;
    *) fail "herdr/guide/mods/memory.md does not say the claude figure is the processes' physical footprint" ;; esac
  case $text in *'compressed'*'swapped'*) ;;
    *) fail "herdr/guide/mods/memory.md does not say the footprint includes compressed and swapped memory" ;; esac
  case $text in *[Rr]esident*) fail "herdr/guide/mods/memory.md still speaks of resident memory" ;; esac
  case $text in *'`perl`'*) ;; *) fail "herdr/guide/mods/memory.md does not name perl among what the mod reads" ;; esac
  case $text in *'macOS only'*) ;; *) fail "herdr/guide/mods/memory.md does not say it is for macOS only" ;; esac
  for want in 'more than 1 GB' '`fseventsd`' '`fseventsd holds 20.1 GB`' '`free it: sudo killall fseventsd`' \
    '`top` every 30 seconds' '(../../../guide/file-events.md)'; do
    case $text in *"$want"*) ;; *) fail "herdr/guide/mods/memory.md does not say when the mod warns, missing: $want" ;; esac
  done
  text=$(tr '\n' ' ' < "$ROOT/herdr/guide/layouts/default.md")
  case $text in *'the Memory mod'*) ;; *) fail "herdr/guide/layouts/default.md does not name the Memory mod" ;; esac
  grep -qE 'On +Linux, .{0,200}the Memory mod' <<< "$(tr '\n' ' ' < "$ROOT/guide/what-is-still-off.md")" ||
    fail "guide/what-is-still-off.md's sentence on Linux does not name the Memory mod"
}

# guide/file-events.md is for anyone running ocnus on a Mac, and the README's
# Status group links it. It says what heavy file churn, such as the test
# runs, does to fseventsd, how to see it, by the Memory mod's warning, top or
# its log line, that sudo killall fseventsd frees the memory, and that a
# watchdog running as root can do the restart unattended. test/docs.sh checks
# it is written one sentence per line, and its line in the index.
case_guide_says_how_to_recover_fseventsd() {
  local f=$ROOT/guide/file-events.md text status want
  [ -f "$f" ] || { fail "there is no guide/file-events.md"; return; }
  status=$(awk '/^## /{ on = ($0 == "## Status") } on' "$ROOT/README.md")
  grep -qF "](guide/file-events.md)" <<< "$status" || fail "README.md's Status group does not link guide/file-events.md"
  text=$(tr '\n' ' ' < "$f")
  for want in 'on a Mac' 'test runs' 'Memory mod shows a warning' '`top -l 1 -pid' \
    '`event table has grown too large`' '`sudo killall fseventsd` frees the memory' 'watchdog running as root'; do
    case $text in *"$want"*) ;; *) fail "guide/file-events.md does not say: $want" ;; esac
  done
}
