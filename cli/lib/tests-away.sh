# Sending a run of ocnus's own tests to another machine, over SSH, and
# bringing back its lines and its exit code. Sourced by cli/ocnus.
#
# `ocnus tests run` calls tests_away before anything else it does but keep
# the Mac awake (tests_run in tests.sh). It sends the run only while
# OCNUS_TEST_ON names a machine that "tests_hosts" in the settings file
# names (settings.sh), and only for ocnus's own test command: `npm test`,
# `npm test -- <area>...`, `test/run.sh [<area>...]` or `./test/run.sh
# [<area>...]`, run at the top of a worktree, or a clone, whose package.json
# names @johngaynor/ocnus. With OCNUS_TEST_SHARD, OCNUS_TEST_JOBS or
# OCNUS_TEST_TIMES set it sends nothing, since the other machine's run would
# not take them. Otherwise it returns, and `tests run` goes on as it does
# without it. When OCNUS_TEST_ON names a machine the settings do not, or
# they cannot be read, it says so in one line on stderr first.
#
# The run goes as an archive of the worktree as it stands, its uncommitted
# and untracked changes included, made without touching the worktree, its
# index or the repo: a copy of the index is given to `git add -A` as
# GIT_INDEX_FILE, with new objects going to a scratch GIT_OBJECT_DIRECTORY
# that reads the repo's own as GIT_ALTERNATE_OBJECT_DIRECTORIES, and
# GIT_OPTIONAL_LOCKS=0. `git write-tree` gives its tree, and `git archive`
# of that tree, gzipped, is the archive. Nothing goes to GitHub.
#
# A header line, then the archive, go to ssh's stdin:
#   ocnus-run 1 <bytes> <this machine> <card> [<area>...]
# and ssh runs `run` on the destination, with the key and known hosts in
# tests-send in ocnus's folder, which the other machine's authorized_keys
# pins to its receiving command, cli/take-run, as
# guide/setting-up/test-runs-on-another-machine.md says. The card is
# OCNUS_CARD, or else the card of the task's folder the worktree is in, or
# RUN-0 outside a task. ssh's stdout is this command's, as it is, and its
# stderr is too, but for the receiving command's own lines, which start
# with `ocnus-take-run:`, and those that come before it says it started,
# which are told only when it does not start.
#
# ssh reads from a FIFO this shell holds open on fd 3, so that the other
# end's stdin stays open as long as the run goes: sshd sends a command run
# without a terminal no signal when the caller goes away, so the receiving
# command stops its run when its stdin ends. On INT, TERM or HUP, ssh is
# sent TERM and fd 3 is closed. The FIFOs, the scratch objects and the
# archive are removed on every way out, and this command exits as ssh did.
#
# But when the machine does not take the run, the run goes here instead:
# when ssh ends in any way before the receiving command says it started,
# since nothing ran there then, as with 255 when it cannot reach the
# machine or the machine refuses its key, with 64 when the receiving
# command refuses the run, as when it is busy, lacks a tool or is too old
# for the header, or with 127 when the receiving command is gone; when this
# machine cannot send it, for want of a scratch folder, the archive or the
# FIFOs; and when ssh ends with 255 after it started, as when the
# connection is lost partway, though the lines the run printed there have
# been passed on already. tests_away then removes all it made, puts its
# traps back, sets TESTS_AWAY_WHY to the machine and why, and returns, and
# `tests run` says so in one line before it runs the command here:
#   ocnus: running here: <machine> did not take the run: <why>.
#   ocnus: running here: <machine> was not sent the run: <why>.
#   ocnus: running here: <machine> lost the connection to <where> after the
#   run started there, so it starts again here.
# A run this command was told to stop, with INT, TERM or HUP, is not run
# here: it exits as ssh did.

TESTS_AWAY_KEYS=$ENT_HOME/tests-send
TESTS_AWAY_SCRATCH='' TESTS_AWAY_SSH='' TESTS_AWAY_WRITER='' TESTS_AWAY_FILTER='' TESTS_AWAY_GOT=''
TESTS_AWAY_AREAS=()
# What an area's name may hold, spelt out, as in valid_group.
TESTS_AWAY_AREA_CHARS='abcdefghijklmnopqrstuvwxyz0123456789-'

# tests_away <command> [<arg>...]: send the run, as the notes above say, and
# exit as it ended there, or return when it is not to be sent, or when the
# machine did not take it, with TESTS_AWAY_WHY set.
tests_away() {
  local host=${OCNUS_TEST_ON:-} dest='' name='' line='' card='' machine='' top='' folder='' code=0 again=0
  TESTS_AWAY_WHY='' TESTS_AWAY_STOPPED=''
  [ -n "$host" ] || return 0
  [ -z "${OCNUS_TEST_SHARD:-}" ] && [ -z "${OCNUS_TEST_JOBS:-}" ] && [ -z "${OCNUS_TEST_TIMES:-}" ] || return 0
  tests_away_command "$@" || return 0
  if ! settings_load; then
    printf 'ocnus: OCNUS_TEST_ON names %s, but the settings cannot be read, so the run goes here: %s\n' "$host" "$SETTINGS_WHY" >&2
    return 0
  fi
  while read -r name line; do
    [ "$name" != "$host" ] || dest=$line
  done <<< "$SET_HOSTS"
  if [ -z "$dest" ]; then
    printf 'ocnus: OCNUS_TEST_ON names %s, which "tests_hosts" in %s does not name, so the run goes here.\n' "$host" "$SETTINGS" >&2
    return 0
  fi
  top=$PWD
  card=${OCNUS_CARD:-}
  if ! [[ $card =~ $CARD_RE ]]; then
    card=RUN-0
    for folder in "${top##*/}" "$(basename "$(dirname "$top")")"; do
      if [[ $folder =~ $TESTS_TASK_RE ]]; then card=${BASH_REMATCH[1]}; break; fi
    done
  fi
  card=$(printf '%s' "$card" | tr '[:lower:]' '[:upper:]')
  machine=$(machine_name 2>/dev/null) || machine=$(machine_default 2>/dev/null) || machine=''
  [ -n "$machine" ] || machine=unnamed

  trap tests_away_clean EXIT
  trap 'tests_away_stop INT' INT
  trap 'tests_away_stop TERM' TERM
  trap 'tests_away_stop HUP' HUP
  if ! TESTS_AWAY_SCRATCH=$(mktemp -d "${TMPDIR:-/tmp}/ocnus-away.XXXXXX" 2>/dev/null); then
    tests_away_here "$host was not sent the run: it could not make a scratch folder"
    return 0
  fi
  if ! tests_away_pack; then
    line=$(tail -n 1 "$TESTS_AWAY_SCRATCH/said" 2>/dev/null) || line=''
    line=${line%.}
    tests_away_here "$host was not sent the run: it could not make the archive of the worktree${line:+: $line}"
    return 0
  fi
  {
    printf 'ocnus-run 1 %s %s %s' "$(wc -c < "$TESTS_AWAY_SCRATCH/run.tgz" | tr -d ' ')" "$machine" "$card"
    [ "${#TESTS_AWAY_AREAS[@]}" = 0 ] || printf ' %s' "${TESTS_AWAY_AREAS[@]}"
    printf '\n'
  } > "$TESTS_AWAY_SCRATCH/header"
  : > "$TESTS_AWAY_SCRATCH/said"
  : > "$TESTS_AWAY_SCRATCH/before"
  if ! mkfifo "$TESTS_AWAY_SCRATCH/in" "$TESTS_AWAY_SCRATCH/err" 2>/dev/null; then
    tests_away_here "$host was not sent the run: it could not make the FIFOs ssh reads and writes"
    return 0
  fi

  # The filter on ssh's stderr: the receiving command's own lines go to the
  # file said, and every other line to stderr, but those that come before
  # the receiving command says it started, which go to the file before, and
  # to stderr once it has started: so that when it never starts, what ssh
  # said is told in the one line that says why.
  perl -e '
    my ($said, $before) = @ARGV;
    open(my $s, ">>", $said) or exit 1;
    open(my $b, ">>", $before) or exit 1;
    select((select($s), $| = 1)[0]);
    select((select($b), $| = 1)[0]);
    my $on = 0;
    while (my $l = <STDIN>) {
      if ($l =~ /^ocnus-take-run: /) {
        print $s $l;
        if (!$on && $l =~ /^ocnus-take-run: started$/) {
          $on = 1;
          close($b);
          if (open(my $r, "<", $before)) { print STDERR while <$r>; close($r); }
        }
      }
      elsif ($on) { print STDERR $l; }
      else { print $b $l; }
    }' "$TESTS_AWAY_SCRATCH/said" "$TESTS_AWAY_SCRATCH/before" < "$TESTS_AWAY_SCRATCH/err" &
  TESTS_AWAY_FILTER=$!
  ssh -T -o BatchMode=yes -o IdentitiesOnly=yes -o StrictHostKeyChecking=yes \
    -o "UserKnownHostsFile=$TESTS_AWAY_KEYS/known_hosts" -i "$TESTS_AWAY_KEYS/id_ed25519" \
    -o ConnectTimeout=3 -o ServerAliveInterval=15 "$dest" run \
    < "$TESTS_AWAY_SCRATCH/in" 2> "$TESTS_AWAY_SCRATCH/err" &
  TESTS_AWAY_SSH=$!
  exec 3> "$TESTS_AWAY_SCRATCH/in"
  # One process writes the header and the archive, so that killing it
  # leaves nothing else holding the FIFO open.
  cat "$TESTS_AWAY_SCRATCH/header" "$TESTS_AWAY_SCRATCH/run.tgz" >&3 2>/dev/null &
  TESTS_AWAY_WRITER=$!

  # A signal cuts the wait short: wait again, which gives how ssh ended once
  # it has. 127 says it was waited for already, and code holds how it ended.
  wait "$TESTS_AWAY_SSH" || code=$?
  while [ -n "$TESTS_AWAY_GOT" ]; do
    TESTS_AWAY_GOT=
    again=0
    wait "$TESTS_AWAY_SSH" 2>/dev/null || again=$?
    [ "$again" = 127 ] || code=$again
  done
  TESTS_AWAY_SSH=
  exec 3>&-
  kill "$TESTS_AWAY_WRITER" 2>/dev/null || true
  wait "$TESTS_AWAY_FILTER" 2>/dev/null || true
  TESTS_AWAY_FILTER=
  if ! grep -qx 'ocnus-take-run: started' "$TESTS_AWAY_SCRATCH/said"; then
    case $code in
      255)
        line=$(grep -v '^[[:space:]]*$' "$TESTS_AWAY_SCRATCH/before" | tail -n 1) || line=''
        line=${line%.}
        TESTS_AWAY_WHY="$host did not take the run: it could not be reached at $dest${line:+: $line}"
        ;;
      64)
        line=$(sed -n 's/^ocnus-take-run: refused //p' "$TESTS_AWAY_SCRATCH/said" | tail -n 1) || line=''
        line=${line%.}
        TESTS_AWAY_WHY="$host did not take the run: it refused ${line:-the run}"
        ;;
      *)
        # Any other end before it started, as 127 for a receiving command
        # gone from where the key's command names it: nothing ran there.
        line=$(grep -v '^[[:space:]]*$' "$TESTS_AWAY_SCRATCH/before" | tail -n 1) || line=''
        line=${line%.}
        TESTS_AWAY_WHY="$host did not take the run: it ended with $code before the run started${line:+: $line}"
        ;;
    esac
  elif [ "$code" = 255 ]; then
    TESTS_AWAY_WHY="$host lost the connection to $dest after the run started there, so it starts again here"
  fi
  if [ -n "$TESTS_AWAY_WHY" ] && [ -z "$TESTS_AWAY_STOPPED" ]; then
    tests_away_here "$TESTS_AWAY_WHY"
    return 0
  fi
  exit "$code"
}

# Whether the command, $@, is ocnus's own test command run at the top of a
# worktree or clone of ocnus, as the notes above say. Sets TESTS_AWAY_AREAS
# to the areas it names.
tests_away_command() {
  local area top here
  TESTS_AWAY_AREAS=()
  if [ "$1" = npm ] && [ "${2:-}" = test ]; then
    shift 2
    if [ "$#" -gt 0 ]; then
      [ "$1" = -- ] || return 1
      shift
    fi
  elif [ "$1" = test/run.sh ] || [ "$1" = ./test/run.sh ]; then
    shift
  else
    return 1
  fi
  for area in "$@"; do
    case $area in '' | -* | *[!$TESTS_AWAY_AREA_CHARS]*) return 1 ;; esac
    TESTS_AWAY_AREAS+=("$area")
  done
  top=$(git rev-parse --show-toplevel 2>/dev/null) || return 1
  top=$(cd "$top" 2>/dev/null && pwd -P) || return 1
  here=$(pwd -P) || return 1
  [ "$here" = "$top" ] || return 1
  [ -f package.json ] && [ -f test/run.sh ] || return 1
  [ "$(jq -r 'if type == "object" then .name else empty end' package.json 2>/dev/null)" = @johngaynor/ocnus ]
}

# Make the archive of the worktree as it stands, run.tgz in the scratch
# folder, leaving the worktree, its index and the repo's objects as they
# were. What git says when it fails goes to the file said.
tests_away_pack() {
  local s=$TESTS_AWAY_SCRATCH index objects tree
  index=$(git rev-parse --git-path index 2>/dev/null) || return 1
  objects=$(git rev-parse --git-path objects 2>/dev/null) || return 1
  case $index in /*) ;; *) index=$PWD/$index ;; esac
  case $objects in /*) ;; *) objects=$PWD/$objects ;; esac
  mkdir "$s/objects" || return 1
  if [ -f "$index" ]; then cp "$index" "$s/index" || return 1; fi
  tree=$(
    export GIT_INDEX_FILE=$s/index GIT_OBJECT_DIRECTORY=$s/objects GIT_ALTERNATE_OBJECT_DIRECTORIES=$objects GIT_OPTIONAL_LOCKS=0
    git add -A >/dev/null 2>"$s/said" && git write-tree 2>>"$s/said"
  ) || return 1
  (
    export GIT_OBJECT_DIRECTORY=$s/objects GIT_ALTERNATE_OBJECT_DIRECTORIES=$objects GIT_OPTIONAL_LOCKS=0
    git archive --format=tar "$tree" 2>>"$s/said" | gzip -1 > "$s/run.tgz"
  ) || return 1
}

# The run goes here instead, as the notes above say, for the why $1: remove
# all that sending it made, with the stop traps still set, so that a signal
# then is not lost, and the run is not started here after it. Then put the
# traps back, and set TESTS_AWAY_WHY to $1 for `tests run` to say. When a
# signal came, it exits as a stopped command does instead.
tests_away_here() {
  TESTS_AWAY_WHY=$1
  tests_away_drop
  trap - EXIT HUP INT TERM
  TESTS_AWAY_SCRATCH='' TESTS_AWAY_SSH='' TESTS_AWAY_WRITER='' TESTS_AWAY_FILTER=''
  case $TESTS_AWAY_STOPPED in
    '') return 0 ;;
    HUP) exit 129 ;;
    INT) exit 130 ;;
    *) exit 143 ;;
  esac
}

# The trap for a signal, $1: stop ssh and the writer, and close fd 3, so
# that the other end's stdin ends and it stops the run.
tests_away_stop() {
  TESTS_AWAY_GOT=$1
  TESTS_AWAY_STOPPED=$1
  [ -z "$TESTS_AWAY_SSH" ] || kill -TERM "$TESTS_AWAY_SSH" 2>/dev/null || true
  [ -z "$TESTS_AWAY_WRITER" ] || kill -TERM "$TESTS_AWAY_WRITER" 2>/dev/null || true
  exec 3>&-
}

# The EXIT trap: stop what is still going, and remove the scratch folder,
# with its FIFOs, objects and archive. Signals are ignored first, so that
# one cannot end it part-way.
tests_away_clean() {
  trap '' HUP INT TERM
  tests_away_drop
}

# Stop what is still going, and remove the scratch folder: the EXIT trap's
# work, and what tests_away does before the run goes here instead.
tests_away_drop() {
  exec 3>&-
  [ -z "$TESTS_AWAY_SSH" ] || kill -TERM "$TESTS_AWAY_SSH" 2>/dev/null || true
  [ -z "$TESTS_AWAY_WRITER" ] || kill -TERM "$TESTS_AWAY_WRITER" 2>/dev/null || true
  [ -z "$TESTS_AWAY_FILTER" ] || kill -TERM "$TESTS_AWAY_FILTER" 2>/dev/null || true
  [ -z "$TESTS_AWAY_SCRATCH" ] || rm -rf "$TESTS_AWAY_SCRATCH"
}
