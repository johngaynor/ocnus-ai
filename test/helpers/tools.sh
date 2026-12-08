# Stand-in tools: a command that only logs its calls, a PATH without a
# command, and stand-ins for just, jq, sleep, ps, getconf, time and
# caffeinate. Sourced by test/run.sh.

# A stub command that logs its arguments and exits with the given code.
stub() {
  printf '#!/usr/bin/env bash\necho "$*" >> "%s"\nexit %s\n' "$TMP/$1-calls.log" "${2:-0}" > "$TMP/bin/$1"
  chmod +x "$TMP/bin/$1"
}

# A stand-in for `just`, for tests that want it installed. It answers
# `just --justfile <file> --summary` with the file's recipe names on one line,
# and fails for a file that contains the line BROKEN, as just does for a
# justfile it cannot parse. `just --justfile <file> <recipe>` runs a recipe
# whose body is @echo lines, by printing what they echo, and fails for a
# recipe the file does not have. Every call is logged.
stub_just() {
  cat > "$TMP/bin/just" <<EOF
#!/usr/bin/env bash
echo "\$*" >> "$TMP/just-calls.log"
[ "\$1" = --justfile ] && [ -n "\${3:-}" ] || exit 2
grep -qx BROKEN "\$2" && { echo "error: could not parse" >&2; exit 1; }
if [ "\$3" = --summary ]; then
  sed -n 's/^\([a-zA-Z0-9_-][a-zA-Z0-9_-]*\):.*/\1/p' "\$2" | tr '\n' ' ' | sed 's/ \$//'
  echo
  exit 0
fi
awk -v r="\$3" '
  index(\$0, r ":") == 1 { on = 1; found = 1; next }
  on && /^[ \t]/ { l = \$0; sub(/^[ \t]+/, "", l)
                   if (sub(/^@echo /, "", l)) { if (l ~ /^".*"\$/) l = substr(l, 2, length(l) - 2); print l }
                   next }
  { on = 0 }
  END { exit !found }' "\$2" || { echo "error: justfile does not contain recipe \$3" >&2; exit 1; }
EOF
  chmod +x "$TMP/bin/just"
}

# A PATH with every command but $1, for a machine that does not have it, such
# as jq or curl. A stand-in of that name in $TMP/bin goes too.
hide_cmd() {
  mkdir "$TMP/no$1"
  ln -s /usr/bin/* /bin/* "$TMP/no$1/" 2>/dev/null
  rm -f "$TMP/no$1/$1" "$TMP/bin/$1"
  export PATH=$TMP/bin:$TMP/no$1
}

# A stand-in for jq 1.6, which Debian 12 and Ubuntu 22.04 ship. With -e it
# exits zero when it is given no JSON at all, where later versions exit 4.
# This one exits zero wherever the real jq exits 4, which covers that.
old_jq() {
  local real
  real=$(command -v jq)
  cat > "$TMP/bin/jq" <<EOF
#!/usr/bin/env bash
"$real" "\$@"
code=\$?
[ "\$code" = 4 ] && exit 0
exit "\$code"
EOF
  chmod +x "$TMP/bin/jq"
}

# A stand-in for `sleep` that returns at once, logging the seconds it was
# given, one call to a line.
stub_sleep() {
  printf '#!/usr/bin/env bash\necho "$*" >> "%s"\n' "$TMP/sleep-calls.log" > "$TMP/bin/sleep"
  chmod +x "$TMP/bin/sleep"
}
# The seconds each sleep was given, in order, on one line.
sleeps() { cat "$TMP/sleep-calls.log" 2>/dev/null | tr '\n' ' ' | sed 's/ $//'; }

# A stand-in for `sleep` that logs the seconds it was given, as stub_sleep's
# does, and fails at its call number $1, as a sleep that is stopped does, so
# that whatever sleeps between checks ends there.
stub_sleep_ends_at() {
  cat > "$TMP/bin/sleep" <<EOF
#!/usr/bin/env bash
echo "\$*" >> "$TMP/sleep-calls.log"
[ "\$(grep -c '' "$TMP/sleep-calls.log")" -lt $1 ]
EOF
  chmod +x "$TMP/bin/sleep"
}

# A stand-in for `ps` that answers `ps -A -o args=`, the command line of
# every process, with the lines given, one argument each, and runs the real
# one for anything else.
stub_ps() {
  printf '%s\n' "$@" > "$TMP/ps-lines"
  cat > "$TMP/bin/ps" <<EOF
#!/usr/bin/env bash
if [ "\$*" = '-A -o args=' ]; then cat "$TMP/ps-lines"; exit 0; fi
PATH=/usr/bin:/bin exec ps "\$@"
EOF
  chmod +x "$TMP/bin/ps"
}

# The machine has this many processors, as test/run.sh and `tests ls` see it.
stub_getconf() {
  printf '#!/usr/bin/env bash\necho %s\n' "$1" > "$TMP/bin/getconf"
  chmod +x "$TMP/bin/getconf"
}

# A stand-in for macOS's /usr/bin/time, which `ocnus tests run` runs the
# test command under: CI runs on Ubuntu, whose time has no -l. It takes
# `time -l -o <file> <command> [<arg>...]`, writes its pid to time-pid and
# its arguments to time-calls.log, runs the command as it is, then writes
# what macOS's `time -l` writes into <file>, with these figures, and exits
# as the command did:
#   stub_time <real secs> <user secs> <sys secs> <peak bytes>
# While $TMP/time-waits is there, it runs the command only once ps has
# printed its process, so that the sampler has seen the run.
stub_time() {
  { printf '#!/usr/bin/env bash\nT=%q\nREAL=%q USER_S=%q SYS_S=%q PEAK=%q\n' "$TMP" "$1" "$2" "$3" "$4"; cat <<'STUB'; } > "$TMP/bin/time"
echo "$$" > "$T/time-pid"
echo "$*" >> "$T/time-calls.log"
out=
while [ "$#" -gt 0 ]; do
  case $1 in
    -l) shift ;;
    -o) out=$2; shift 2 ;;
    *) break ;;
  esac
done
if [ -e "$T/time-waits" ]; then
  n=0
  until [ -e "$T/ps-saw-job" ] || [ "$n" -ge 200 ]; do sleep 0.05; n=$((n + 1)); done
fi
code=0
"$@" || code=$?
printf '%13s real %12s user %12s sys\n%20s  maximum resident set size\n%20s  average shared memory size\n%20s  peak memory footprint\n' \
  "$REAL" "$USER_S" "$SYS_S" "$PEAK" 0 "$PEAK" > "$out"
exit "$code"
STUB
  chmod +x "$TMP/bin/time"
}
# The calls made to the stand-in time.
time_calls() { cat "$TMP/time-calls.log" 2>/dev/null; }

# A stand-in for macOS's caffeinate, which `ocnus tests run` starts to keep
# the Mac awake while its command runs, so that no case holds this machine
# awake. It takes `caffeinate -i -w <pid>`, writes its arguments to
# caffeinate-calls.log and the pid of the process that started it to
# caffeinate-parents.log, a call to a line, waits until the process <pid> has
# gone, as caffeinate -w does, then writes <pid> to caffeinate-ended.log and
# exits. It sleeps with the real sleep, whatever stand-in a case has.
stub_caffeinate() {
  { printf '#!/usr/bin/env bash\nT=%q\n' "$TMP"; cat <<'STUB'; } > "$TMP/bin/caffeinate"
echo "$*" >> "$T/caffeinate-calls.log"
echo "$PPID" >> "$T/caffeinate-parents.log"
pid=
while [ "$#" -gt 0 ]; do
  case $1 in
    -w) pid=${2:-}; shift; [ "$#" = 0 ] || shift ;;
    *) shift ;;
  esac
done
if [ -n "$pid" ]; then
  while kill -0 "$pid" 2>/dev/null; do PATH=/usr/bin:/bin sleep 0.05; done
fi
echo "$pid" >> "$T/caffeinate-ended.log"
STUB
  chmod +x "$TMP/bin/caffeinate"
}
# The calls made to the stand-in caffeinate.
caffeinate_calls() { cat "$TMP/caffeinate-calls.log" 2>/dev/null; }
