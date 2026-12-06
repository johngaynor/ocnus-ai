# A terminal for a case to run ocnus in, and the stand-ins for the cases of
# the picture that install and status show. Sourced by test/run.sh.

# What runs a command inside the terminal in_terminal makes, with perl:
#   <columns> <rows> <code file> <command> [<arg>...]
# It gives the terminal its size, with stty, and turns its echo off: macOS and
# Linux do not show the same of what a case types. A case ignores Ctrl-C and
# Ctrl-\, as all a test run starts does, and bash cannot undo that for what it
# starts, so perl lets them through to the command, as a terminal a person
# opened does. It ignores them itself, to stay and write how the command
# ended into the code file: its exit code, or 128 and the signal's number
# for one a signal stopped, as a shell gives it.
IN_TERMINAL='my ($cols, $rows, $code, @cmd) = @ARGV;
system("stty", "columns", $cols, "rows", $rows, "-echo") == 0
  or die "in_terminal: stty could not give the terminal its size\n";
$SIG{INT} = $SIG{QUIT} = "IGNORE";
defined(my $pid = fork()) or die "in_terminal: $!\n";
if (!$pid) {
  $SIG{INT} = $SIG{QUIT} = "DEFAULT";
  exec { $cmd[0] } @cmd or do { print STDERR "in_terminal: $cmd[0]: $!\n"; exit 127 };
}
waitpid($pid, 0);
my $status = ($? & 127) ? 128 + ($? & 127) : $? >> 8;
open(my $out, ">", $code) or die "in_terminal: $code: $!\n";
print $out "$status\n";
close($out);
exit($status);'

# in_terminal <columns> <rows> <command> [<arg>...]: run a command in a
# terminal of that size, as a person runs it in one: its stdin, stdout and
# stderr are the terminal, and Ctrl-C reaches it. TERM is xterm-256color
# unless the case gives another, as in `TERM=dumb in_terminal 100 40 "$E"
# help`. What a case pipes into this function is typed into the terminal,
# such as \003 for Ctrl-C. Any other stdin types nothing: a test run gives a
# case /dev/null, and macOS's `script` will not start on a socket, which an
# agent's shell may give a case run by hand. What the terminal was sent is
# left in $TMP/terminal, without the carriage returns a terminal puts before
# each newline, and the function returns as the command exited, or with 125
# when it could not be run. A terminal puts one there, and macOS's now and
# then two, which show as one: it sent two before lines 284 and 349 of
# help, every time, once help had grown to them. A command's own carriage
# return before a newline would go too, and none that a case runs prints one.
#
# While the command runs, $TMP/terminal.raw holds what the terminal has
# passed on so far, carriage returns and all. A case that types Ctrl-C waits
# for what it expects there first: Ctrl-C makes a terminal drop whatever the
# command has printed that has not been passed on yet.
#
# The terminal is the one `script` makes, which macOS and Linux both ship.
# macOS's takes the command as its arguments and Linux's as one string after
# -c, with -e to pass on how it ended, so the command goes in a file that
# both can run. macOS's also shows a ^D when its stdin ends, which is dropped.
in_terminal() {
  local cols=$1 rows=$2 code run
  shift 2
  rm -f "$TMP/terminal" "$TMP/terminal.raw" "$TMP/terminal.code"
  {
    printf '#!/usr/bin/env bash\nexec perl -e %q' "$IN_TERMINAL"
    printf ' %q' "$cols" "$rows" "$TMP/terminal.code" "$@"
    printf '\n'
  } > "$TMP/in-terminal"
  chmod +x "$TMP/in-terminal"
  case $(script --version 2>&1) in
    *util-linux*) run=(script -qec "$(printf '%q' "$TMP/in-terminal")" /dev/null) ;;
    *) run=(script -q /dev/null "$TMP/in-terminal") ;;
  esac
  if [ -p /dev/stdin ]; then TERM=${TERM:-xterm-256color} "${run[@]}" > "$TMP/terminal.raw"
  else TERM=${TERM:-xterm-256color} "${run[@]}" < /dev/null > "$TMP/terminal.raw"
  fi
  LC_ALL=C sed -e $'s/\\^D\b\b//g' -e $'s/\r*$//' "$TMP/terminal.raw" > "$TMP/terminal"
  code=$(cat "$TMP/terminal.code" 2>/dev/null) || code=
  case $code in '' | *[!0-9]*) return 125 ;; esac
  return "$code"
}

# --- the picture install and status show ------------------------------------

# Have the picture's folder, which progress_begin makes in TMPDIR
# (progress.sh), made in the case's own folder, so that a case can see it
# while the picture shows and see that it is gone once it has been put away.
picture_tmp() { export TMPDIR=$TMP/tmp; mkdir -p "$TMPDIR"; }

# How many times the drawing process has paused, as the log the stand-in
# sleep keeps counts them.
pauses() { cat "$TMP/sleep-calls.log" 2>/dev/null | wc -l | tr -d ' '; }

# A stand-in for `sleep` that logs the seconds it was given, as stub_sleep's
# does, then pauses for a fiftieth of a second, whatever it was given. The
# drawing process pauses after each frame for as long as its command works,
# so with a sleep that returned at once it would start processes as fast as
# the machine can, and slow the command it draws for and the cases running
# beside it.
stub_sleep_briefly() {
  { printf '#!/usr/bin/env bash\nT=%q\n' "$TMP"
    printf '%s\n' 'echo "$*" >> "$T/sleep-calls.log"' 'PATH=/usr/bin:/bin exec sleep 0.02'; } > "$TMP/bin/sleep"
  chmod +x "$TMP/bin/sleep"
}

# Hold the command $1 when it is next called, until the drawing process has
# paused $2 times more than it had then, so that a case sees what the picture
# shows while that step runs. It looks at the log every twentieth of a
# second, with one process a look. Ctrl-C ends it meanwhile, as it ends a
# command that hangs, and after a minute it gives up holding, so that no case
# can hang, however busy the machine. Then what stood in for it before, such
# as stub_linear's curl or the launchctl every case has, or else the command
# itself, runs as it would have, and so does every later call. The call that
# holds notes it in $TMP/<command>-held. Called again, it holds the next call
# anew.
#   hold_tool <command> <pauses>
hold_tool() {
  local real
  mkdir -p "$TMP/held"
  if [ -e "$TMP/held/$1" ]; then real=$TMP/held/$1
  elif [ -e "$TMP/bin/$1" ]; then mv "$TMP/bin/$1" "$TMP/held/$1"; real=$TMP/held/$1
  else real=$(PATH=/usr/bin:/bin command -v "$1") || real=$1
  fi
  rm -f "$TMP/$1-held"
  { printf '#!/usr/bin/env bash\nT=%q\nREAL=%q\nNAME=%q\nMORE=%q\n' "$TMP" "$real" "$1" "$2"
    cat <<'EOF'
# 2> before <: a log not there yet must not be complained of on stderr.
paused() { PAUSED=$(wc -l 2>/dev/null < "$T/sleep-calls.log") || PAUSED=0; PAUSED=$((PAUSED + 0)); }
if [ ! -e "$T/$NAME-held" ]; then
  : > "$T/$NAME-held"
  paused
  until=$((PAUSED + MORE)) n=0
  while paused; [ "$PAUSED" -lt "$until" ] && [ "$n" -lt 1200 ]; do
    PATH=/usr/bin:/bin sleep 0.05
    n=$((n + 1))
  done
fi
exec "$REAL" "$@"
EOF
  } > "$TMP/bin/$1"
  chmod +x "$TMP/bin/$1"
}

# What a stand-in sleep runs to wait until the command has told the picture
# the end, or to stop, in the file it writes in the picture's folder
# (progress.sh), or until there is no such folder. It reads the file with
# the shell's own read every twentieth of a second, and gives up after a
# minute. The drawing process ignores Ctrl-C, and so does what it starts, so
# such a sleep has to end by itself.
SLEEP_UNTIL_TOLD='n=0
while [ "$n" -lt 1200 ]; do
  told=1
  for f in "$T"/tmp/*/state; do
    [ -e "$f" ] || continue
    s=
    IFS= read -r s 2>/dev/null < "$f"
    case $s in end | stop*) ;; *) told=0 ;; esac
  done
  [ "$told" = 0 ] || exit 0
  PATH=/usr/bin:/bin sleep 0.05
  n=$((n + 1))
done'

# A stand-in for `sleep` whose first call waits until the picture has been
# told the end, or to stop, and every later call returns at once. Each call
# logs the seconds it was given, as stub_sleep's does.
stub_sleep_waits_for_the_end() {
  { printf '#!/usr/bin/env bash\nT=%q\n' "$TMP"
    printf '%s\n' 'echo "$*" >> "$T/sleep-calls.log"' '[ ! -e "$T/sleep-began" ] || exit 0' ': > "$T/sleep-began"'
    printf '%s\n' "$SLEEP_UNTIL_TOLD"; } > "$TMP/bin/sleep"
  chmod +x "$TMP/bin/sleep"
}

# A stand-in for `sleep` that pauses as stub_sleep_briefly's does, logging
# the seconds it was given, until hold_tool's command $1 has begun to hold.
# The first call after that notes it in $TMP/sleep-holding, then waits until
# the picture has been told to stop, or the end, so that the drawing process
# prints nothing while a case types Ctrl-C (ctrl_c_once_held).
stub_sleep_holds_once_held() {
  { printf '#!/usr/bin/env bash\nT=%q\nNAME=%q\n' "$TMP" "$1"
    printf '%s\n' 'echo "$*" >> "$T/sleep-calls.log"' \
      '[ -e "$T/$NAME-held" ] && [ ! -e "$T/sleep-holding" ] || PATH=/usr/bin:/bin exec sleep 0.02' \
      ': > "$T/sleep-holding"'
    printf '%s\n' "$SLEEP_UNTIL_TOLD"; } > "$TMP/bin/sleep"
  chmod +x "$TMP/bin/sleep"
}

# Type Ctrl-C into the terminal in_terminal makes, for a case to pipe into
# it, once the drawing process waits in the pause stub_sleep_holds_once_held
# holds and the terminal has passed on all it was sent: what it has not
# passed on yet, Ctrl-C makes it drop (in_terminal). It takes the terminal to
# have passed on all of it once what it passed on has not grown for a fifth
# of a second. It gives up waiting after a minute, and types it then.
ctrl_c_once_held() {
  local n=0 was=-1 now same=0
  while [ "$n" -lt 600 ]; do
    if [ -e "$TMP/sleep-holding" ]; then
      now=$(wc -c 2>/dev/null < "$TMP/terminal.raw" | tr -d ' ')
      if [ "$now" = "$was" ]; then same=$((same + 1)); else same=0; fi
      [ "$same" -lt 2 ] || break
      was=$now
    fi
    /bin/sleep 0.1
    n=$((n + 1))
  done
  printf '\003'
}
