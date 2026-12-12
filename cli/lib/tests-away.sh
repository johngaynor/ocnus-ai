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
#
# With no OCNUS_TEST_ON, and "tests_send" true in the settings file, which
# `ocnus tests send on` sets and an agent's session cannot, tests_away_pick
# picks the machine instead, for ocnus's own test command as above, when
# the run would wait its turn here: the runs are set to queue, and a run is
# going in this machine's pool, test-runs/runs in ocnus's folder, as ahead()
# in test/run.sh counts them. It stays here when the run goes on the fast
# track, as test/run.sh decides that: it names areas, and its checkout is in
# the task's folder of a card on "fast", in one of the spaces' tasks/
# folders (tests_away_fast). A run of the whole suite, or one outside a
# task's folder, still waits there, so it may go. It stays here too when
# OCNUS_TEST_SHARD, OCNUS_TEST_JOBS or OCNUS_TEST_TIMES is set, as above.
# Otherwise it asks every machine "tests_hosts" names for its status at once,
# `status` over the same key, which the receiving command answers with one
# line:
#   ocnus-take-run 1 cpus=<processors> load=<1-minute load> runs=<runs> missing=<tools>
# It keeps the machines that answered version 1 within TESTS_AWAY_PICK_S
# seconds with no run going or waiting, nothing missing and a load under
# half their processors, and picks the one with the most processors, the
# first by name on a tie. With none, the run stays here, saying nothing.
# The run then goes to the machine picked as it goes to one OCNUS_TEST_ON
# names, and when that machine does not take it, it runs here, with the one
# line saying the machine was picked:
#   ocnus: running here: <machine>, which was picked as free, did not take
#   the run: <why>.
#
# While the run goes there, a marker in the pool test/run.sh keeps,
# test-runs/away/<this process's pid>.<machine>, says so, for `tests ls`
# here to list it (tests_ls in tests.sh). run.sh never reads away/, so a
# run here never waits behind it. And while the host is recorded, with the
# card and repo tests_run_repo finds, the run gets its row in test_runs as
# it starts, with the machine, this process's pid and its start, and its end
# and seconds as it ends, but no CPU, memory or fingerprint, since the run
# was the other machine's (host.sh). The marker is removed on every way out,
# and the row too when the receiving command never said it started, since
# no run ran there: tests_away_drop does both, on every way out and before
# a run that goes here instead, which `tests run` records as its own.

TESTS_AWAY_KEYS=$ENT_HOME/tests-send
TESTS_AWAY_SCRATCH='' TESTS_AWAY_SSH='' TESTS_AWAY_WRITER='' TESTS_AWAY_FILTER='' TESTS_AWAY_GOT=''
TESTS_AWAY_MARKER='' TESTS_AWAY_ROW=''
TESTS_AWAY_AREAS=()
# How long a machine has to answer its status, connecting included.
TESTS_AWAY_PICK_S=10
TESTS_AWAY_PICKED=''
# What an area's name may hold, spelt out, as in valid_group.
TESTS_AWAY_AREA_CHARS='abcdefghijklmnopqrstuvwxyz0123456789-'

# tests_away <command> [<arg>...]: send the run, as the notes above say, and
# exit as it ended there, or return when it is not to be sent, or when the
# machine did not take it, with TESTS_AWAY_WHY set.
tests_away() {
  local host=${OCNUS_TEST_ON:-} who='' dest='' name='' line='' card='' machine='' top='' folder='' code=0 again=0
  TESTS_AWAY_WHY='' TESTS_AWAY_STOPPED=''
  [ -z "${OCNUS_TEST_SHARD:-}" ] && [ -z "${OCNUS_TEST_JOBS:-}" ] && [ -z "${OCNUS_TEST_TIMES:-}" ] || return 0
  tests_away_command "$@" || return 0
  top=$PWD
  card=${OCNUS_CARD:-}
  if ! [[ $card =~ $CARD_RE ]]; then
    card=RUN-0
    for folder in "${top##*/}" "$(basename "$(dirname "$top")")"; do
      if [[ $folder =~ $TESTS_TASK_RE ]]; then card=${BASH_REMATCH[1]}; break; fi
    done
  fi
  card=$(printf '%s' "$card" | tr '[:lower:]' '[:upper:]')
  if [ -z "$host" ]; then
    settings_load 2>/dev/null || return 0
    tests_away_pick || return 0
    host=$TESTS_AWAY_PICKED
    who="$host, which was picked as free,"
  elif ! settings_load; then
    printf 'ocnus: OCNUS_TEST_ON names %s, but the settings cannot be read, so the run goes here: %s\n' "$host" "$SETTINGS_WHY" >&2
    return 0
  fi
  [ -n "$who" ] || who=$host
  while read -r name line; do
    [ "$name" != "$host" ] || dest=$line
  done <<< "$SET_HOSTS"
  if [ -z "$dest" ]; then
    printf 'ocnus: OCNUS_TEST_ON names %s, which "tests_hosts" in %s does not name, so the run goes here.\n' "$host" "$SETTINGS" >&2
    return 0
  fi
  machine=$(machine_name 2>/dev/null) || machine=$(machine_default 2>/dev/null) || machine=''
  [ -n "$machine" ] || machine=unnamed

  trap tests_away_clean EXIT
  trap 'tests_away_stop INT' INT
  trap 'tests_away_stop TERM' TERM
  trap 'tests_away_stop HUP' HUP
  if ! TESTS_AWAY_SCRATCH=$(mktemp -d "${TMPDIR:-/tmp}/ocnus-away.XXXXXX" 2>/dev/null); then
    tests_away_here "$who was not sent the run: it could not make a scratch folder"
    return 0
  fi
  if ! tests_away_pack; then
    line=$(tail -n 1 "$TESTS_AWAY_SCRATCH/said" 2>/dev/null) || line=''
    line=${line%.}
    tests_away_here "$who was not sent the run: it could not make the archive of the worktree${line:+: $line}"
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
    tests_away_here "$who was not sent the run: it could not make the FIFOs ssh reads and writes"
    return 0
  fi
  tests_away_mark "$host"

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
        TESTS_AWAY_WHY="$who did not take the run: it could not be reached at $dest${line:+: $line}"
        ;;
      64)
        line=$(sed -n 's/^ocnus-take-run: refused //p' "$TESTS_AWAY_SCRATCH/said" | tail -n 1) || line=''
        line=${line%.}
        TESTS_AWAY_WHY="$who did not take the run: it refused ${line:-the run}"
        ;;
      *)
        # Any other end before it started, as 127 for a receiving command
        # gone from where the key's command names it: nothing ran there.
        line=$(grep -v '^[[:space:]]*$' "$TESTS_AWAY_SCRATCH/before" | tail -n 1) || line=''
        line=${line%.}
        TESTS_AWAY_WHY="$who did not take the run: it ended with $code before the run started${line:+: $line}"
        ;;
    esac
  elif [ "$code" = 255 ]; then
    TESTS_AWAY_WHY="$who lost the connection to $dest after the run started there, so it starts again here"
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

# tests_away_pick: pick a free machine for the run, as the notes above say,
# into TESTS_AWAY_PICKED, or return 1 when the run stays here. The settings are loaded already. Each machine's ssh runs at
# once, in the background, under perl's alarm, which ends it after
# TESTS_AWAY_PICK_S seconds, and writes its answer to a file of its own in a
# scratch folder, numbered as the machines are, which goes on every way out.
tests_away_pick() {
  local line name dest scratch i=0 n pids='' pid magic version cpus load runs missing more free
  TESTS_AWAY_PICKED=''
  [ "$SET_SEND" = true ] && [ "$SET_TESTS" = queue ] && [ -n "$SET_HOSTS" ] || return 1
  ! tests_away_fast || return 1
  tests_away_waits || return 1
  scratch=$(mktemp -d "${TMPDIR:-/tmp}/ocnus-pick.XXXXXX" 2>/dev/null) || return 1
  # shellcheck disable=SC2064
  trap "rm -rf '$scratch'" EXIT
  while read -r name dest; do
    [ -n "$name" ] || continue
    i=$((i + 1))
    printf '%s\n' "$name" > "$scratch/$i.name"
    perl -e 'alarm shift; exec { $ARGV[0] } @ARGV or exit 127' "$TESTS_AWAY_PICK_S" \
      ssh -T -o BatchMode=yes -o IdentitiesOnly=yes -o StrictHostKeyChecking=yes \
      -o "UserKnownHostsFile=$TESTS_AWAY_KEYS/known_hosts" -i "$TESTS_AWAY_KEYS/id_ed25519" \
      -o ConnectTimeout=3 "$dest" status < /dev/null > "$scratch/$i.said" 2>/dev/null &
    pids="$pids $!"
  done <<< "$SET_HOSTS"
  for pid in $pids; do wait "$pid" 2>/dev/null || true; done

  # Each machine that is free, as "<processors> <name>", then the one with
  # the most, the first by name on a tie.
  : > "$scratch/free"
  n=0
  while [ "$n" -lt "$i" ]; do
    n=$((n + 1))
    name=$(cat "$scratch/$n.name")
    line=''
    { IFS= read -r line < "$scratch/$n.said"; } 2>/dev/null || true
    magic='' version='' cpus='' load='' runs='' missing='' more=''
    read -r magic version cpus load runs missing more <<< "$line" || true
    [ "$magic" = ocnus-take-run ] && [ "$version" = 1 ] || continue
    cpus=${cpus#cpus=} load=${load#load=} runs=${runs#runs=}
    case $cpus in '' | 0* | *[!0123456789]*) continue ;; esac
    case $load in '' | .* | *[!0123456789.]* | *.*.*) continue ;; esac
    [ "$runs" = 0 ] && [ "$missing" = missing= ] || continue
    free=$(awk -v l="$load" -v c="$cpus" 'BEGIN { print (l + 0 < c / 2) ? "yes" : "no" }')
    [ "$free" = yes ] || continue
    printf '%s %s\n' "$cpus" "$name" >> "$scratch/free"
  done
  TESTS_AWAY_PICKED=$(LC_ALL=C sort -k1,1nr -k2,2 "$scratch/free" | sed -n '1s/^[^ ]* //p')
  rm -rf "$scratch"
  trap - EXIT
  [ -n "$TESTS_AWAY_PICKED" ]
}

# Whether the run, at the top of the checkout in $PWD, goes on the fast
# track, as FAST in test/run.sh decides it with the runs set to queue: it
# names areas, and its checkout is in the task's folder of a card on "fast",
# in one of the spaces' tasks/ folders, compared as real paths.
tests_away_fast() {
  local checkout tasks root task card line
  [ "${#TESTS_AWAY_AREAS[@]}" -gt 0 ] && [ -n "$SET_FAST" ] || return 1
  checkout=$(pwd -P) || return 1
  for tasks in "$ENT_HOME"/spaces/*/tasks; do
    root=$(cd -P "$tasks" 2>/dev/null && pwd) || continue
    case $checkout in "$root"/?*) ;; *) continue ;; esac
    task=${checkout#"$root"/}
    task=${task%%/*}
    [[ $task =~ $TESTS_TASK_RE ]] || return 1
    card=$(printf '%s' "${BASH_REMATCH[1]}" | tr '[:lower:]' '[:upper:]')
    while IFS= read -r line; do
      [ "$line" != "$card" ] || return 0
    done <<< "$SET_FAST"
    return 1
  done
  return 1
}

# Whether a run started now would wait its turn behind a run going in this
# machine's pool: an entry of test-runs/runs in ocnus's folder,
# <number>.<pid>.<more>, whose process is going, as ahead() in test/run.sh
# counts them. Unlike it, it removes nothing.
tests_away_waits() {
  local f k pid
  for f in "$ENT_HOME"/test-runs/runs/*; do
    [ -e "$f" ] || continue
    k=${f##*/}
    pid=${k#*.}
    pid=${pid%%.*}
    k=${k%%.*}
    case $k in '' | *[!0123456789]* | 0*) continue ;; esac
    case $pid in '' | *[!0123456789]*) continue ;; esac
    ! kill -0 "$pid" 2>/dev/null || return 0
  done
  return 1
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

# Mark the run as gone to the machine $1, and record its row while the
# host is recorded, as the notes above say. Neither stops the run when it
# cannot be made.
tests_away_mark() {
  local marker=$TESTS_POOL/away/$$.$1 id
  if mkdir -p "$TESTS_POOL/away" 2>/dev/null && { : > "$marker"; } 2>/dev/null; then
    TESTS_AWAY_MARKER=$marker
  fi
  tests_run_repo || return 0
  host_table >/dev/null 2>&1 || return 0
  id=$(store "$HOST_DB" "insert into test_runs (card, repo, started, pid, machine)
    values ($(sql_str "$TESTS_CARD"), $(sql_str "$TESTS_REPO"), $(date +%s), $$, $(sql_str "$1"));
    select last_insert_rowid();" 2>/dev/null) || id=
  case $id in '' | *[!0-9]*) ;; *) TESTS_AWAY_ROW=$id ;; esac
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

# The EXIT trap: stop what is still going, remove the marker, end the run's
# row, or remove it when the run never started there, and remove the
# scratch folder, with its FIFOs, objects and archive. Signals are ignored
# first, so that one cannot end it part-way.
tests_away_clean() {
  trap '' HUP INT TERM
  tests_away_drop
}

# Stop what is still going, remove the marker, end the run's row, or remove
# it when the run never started there, and remove the scratch folder: the
# EXIT trap's work, and what tests_away does before the run goes here
# instead.
tests_away_drop() {
  local ended
  exec 3>&-
  [ -z "$TESTS_AWAY_SSH" ] || kill -TERM "$TESTS_AWAY_SSH" 2>/dev/null || true
  [ -z "$TESTS_AWAY_WRITER" ] || kill -TERM "$TESTS_AWAY_WRITER" 2>/dev/null || true
  [ -z "$TESTS_AWAY_FILTER" ] || kill -TERM "$TESTS_AWAY_FILTER" 2>/dev/null || true
  [ -z "$TESTS_AWAY_MARKER" ] || rm -f "$TESTS_AWAY_MARKER"
  if [ -n "$TESTS_AWAY_ROW" ]; then
    if grep -qx 'ocnus-take-run: started' "$TESTS_AWAY_SCRATCH/said" 2>/dev/null; then
      ended=$(date +%s)
      store "$HOST_DB" "update test_runs set ended = $ended, secs = $ended - started
        where id = $TESTS_AWAY_ROW and ended is null;" >/dev/null 2>&1 || true
    else
      store "$HOST_DB" "delete from test_runs where id = $TESTS_AWAY_ROW;" >/dev/null 2>&1 || true
    fi
  fi
  TESTS_AWAY_MARKER='' TESTS_AWAY_ROW=''
  [ -z "$TESTS_AWAY_SCRATCH" ] || rm -rf "$TESTS_AWAY_SCRATCH"
}

# --- setting a machine up -----------------------------------------------------

# `ocnus tests host add <name> <destination> [--from <patterns>]` does the
# steps on this machine that guide/setting-up/test-runs-on-another-machine.md
# gives by hand, and copies the receiving command to the other machine:
#   - it makes ocnus's key for test runs, TESTS_AWAY_KEYS/id_ed25519 with no
#     passphrase, when there is none, and keeps one that is there;
#   - it records the machine's host keys, which ssh-keyscan gets over the
#     tailnet, in TESTS_AWAY_KEYS/known_hosts, each line once;
#   - over the human's own SSH login, `ssh <destination>`, not ocnus's key,
#     which only runs the receiving command, it asks the machine for its
#     HOME and for node's folder, which its login shell finds, and writes
#     ~/.local/share/ocnus/take-run there, a copy of cli/take-run, and
#     take-run.env beside it naming node's folder, each to a temporary name
#     and then renamed;
#   - it names the machine in "tests_hosts" in the settings file, with
#     settings_write (settings.sh), leaving the rest of the file as it is;
#   - it prints the authorized_keys line that pins the key to the receiving
#     command, from this machine's addresses alone, with no shell, terminal
#     or forwarding: its Tailscale addresses, Self.TailscaleIPs in `tailscale
#     status --json`, or the patterns --from gives.
# Adding the line there is the human's. Everything that can be checked is
# checked first, and asked for, before anything is changed: the name, as a
# machine's name is (machine_valid), the destination, as "tests_hosts" takes
# it (tests_host_valid), the patterns, the settings, the addresses, the host
# keys and what the machine says. Only the human does this: in the session
# of an agent ocnus started (answer_from_agent, asks.sh) it is refused, and
# changes nothing. Running it again keeps the key and prints the same line.
TESTS_HOST_USAGE='usage: ocnus tests host add <name> <destination> [--from <patterns>], like: ocnus tests host add mac-b me@mac-b'
# What a --from pattern list, a home or node's folder there may hold, spelt
# out, as in valid_group: nothing a line of authorized_keys or a shell would
# read as more than a word.
TESTS_HOST_FROM_CHARS='abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.:/,*?!_-'
TESTS_HOST_PATH_CHARS='abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789/._+@-'
# What is asked of the machine, run by sh there, whatever its login shell:
# its HOME, and node, as its login shell finds it. Each is on a line of its
# own, after its name, since a login shell may print its own lines first.
# It holds no single quote, so that it goes inside one as it is.
TESTS_HOST_ASK='printf "home=%s\n" "$HOME"; printf "node=%s\n" "$("$SHELL" -lc "command -v node" 2>/dev/null | tail -n 1)"'

tests_host_add() {
  local name=${1:-} dest=${2:-} from='' given=0 machine='' ts='' status='' host='' keys='' said='' home='' node='' line=''
  local key=$TESTS_AWAY_KEYS/id_ed25519 known=$TESTS_AWAY_KEYS/known_hosts pub='' made=0 added=0 copy='' name_bad=0
  [ "$#" -ge 2 ] || die "$TESTS_HOST_USAGE"
  shift 2
  while [ "$#" -gt 0 ]; do
    case $1 in
      --from)
        [ "$#" -ge 2 ] || die "$TESTS_HOST_USAGE"
        from=$2 given=1
        shift 2
        ;;
      *) die "'$1' is not something tests host add takes. $TESTS_HOST_USAGE" ;;
    esac
  done
  ! answer_from_agent ||
    die "only you set a machine up to take test runs, and this runs in the session of an agent ocnus started, so nothing was changed."
  case $name in -*) name_bad=1 ;; *) name_bad=0 ;; esac
  [ "$name_bad" = 0 ] && machine_valid "$name" ||
    die "'$name' is not a machine's name, made of letters, digits, ., _ and - alone, like mac-b. $TESTS_HOST_USAGE"
  tests_host_valid "$dest" ||
    die "'$dest' is not an SSH destination, made of letters, digits, ., _, @ and - alone, not starting with -, like me@mac-b. $TESTS_HOST_USAGE"
  if [ "$given" = 1 ]; then
    case $from in '' | ,* | *,,* | *, | *[!$TESTS_HOST_FROM_CHARS]*)
      die "'$from' is not a list of addresses or patterns, such as 100.101.102.103 or 192.168.1.0/24, joined with commas. $TESTS_HOST_USAGE" ;;
    esac
  fi
  need_jq
  settings_check
  for line in ssh ssh-keygen ssh-keyscan; do
    command -v "$line" >/dev/null 2>&1 || die "$line is not installed, and setting a machine up needs it, so nothing was changed."
  done
  [ -f "$REPO/cli/take-run" ] || die "there is no $REPO/cli/take-run to copy to $dest, so nothing was changed."
  machine=$(machine_name 2>/dev/null) || machine=$(machine_default 2>/dev/null) || machine=''
  [ -n "$machine" ] || machine=unnamed

  # This machine's addresses, for from=.
  if [ "$given" = 0 ]; then
    ts=$(web_tailscale) ||
      die "Tailscale is not installed: there is no tailscale command on the PATH, and none at ${OCNUS_TAILSCALE_APP:-$WEB_TAILSCALE_APP}, so this machine's addresses are not known. Give them with --from <patterns>, so nothing was changed."
    status=$("$ts" status --json 2>/dev/null) || status=''
    from=$(jq -r 'if type == "object" and (.Self | type) == "object" and (.Self.TailscaleIPs | type) == "array"
      then .Self.TailscaleIPs | map(select(type == "string")) | join(",") else "" end' <<< "$status" 2>/dev/null) || from=''
    case $from in '' | *[!$TESTS_HOST_FROM_CHARS]*)
      die "Tailscale gave no addresses for this machine, from $ts status --json, so the line could not name them. Give them with --from <patterns>, so nothing was changed." ;;
    esac
  fi

  # The machine's host keys, a line each, as ssh-keyscan gives them.
  host=${dest#*@}
  keys=$(ssh-keyscan -T 5 "$host" 2>/dev/null | grep -v '^#' | grep -v '^[[:space:]]*$') || keys=''
  [ -n "$keys" ] || die "ssh-keyscan got no host key from $host, so nothing was changed. Check that $host is on and reachable."

  # What the machine says: its HOME and node.
  said=$(ssh -T "$dest" "sh -c '$TESTS_HOST_ASK'" < /dev/null) ||
    die "ssh $dest could not ask it for its home and for node, so nothing was changed."
  home=$(sed -n 's/^home=//p' <<< "$said" | tail -n 1)
  node=$(sed -n 's/^node=//p' <<< "$said" | tail -n 1)
  case $home in /*) ;; *) home='' ;; esac
  case $home in '' | *[!$TESTS_HOST_PATH_CHARS]*)
    die "$dest gave its home as '$home', which is not a folder the authorized_keys line can name, so nothing was changed." ;;
  esac
  case $node in /*/node) ;; *) node='' ;; esac
  case $node in '' | *[!$TESTS_HOST_PATH_CHARS]*)
    die "$dest's login shell found no node${node:+ it can name}, and ocnus's tests need it. Install node there, then run this again. Nothing was changed." ;;
  esac
  node=${node%/node}

  # The key, made when there is none.
  if [ ! -f "$key" ]; then
    mkdir -p "$TESTS_AWAY_KEYS" && chmod 700 "$TESTS_AWAY_KEYS" ||
      die "could not make $TESTS_AWAY_KEYS."
    ssh-keygen -q -t ed25519 -N '' -C "ocnus test runs from $machine" -f "$key" < /dev/null > /dev/null ||
      die "ssh-keygen could not make $key."
    made=1
  fi
  pub=$(ssh-keygen -y -P '' -f "$key" 2>/dev/null) ||
    die "could not read the public key of $key: it may have a passphrase, which a run sent with no one there to type it cannot use."
  pub=$(printf '%s\n' "$pub" | cut -d ' ' -f 1,2)

  # The host keys, each line once.
  touch "$known" || die "could not write $known."
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    grep -qxF -- "$line" "$known" && continue
    printf '%s\n' "$line" >> "$known" || die "could not write $known."
    added=$((added + 1))
  done <<< "$keys"

  # The receiving command, and node's folder beside it.
  copy="set -e; d=\$HOME/.local/share/ocnus; t=\$d/take-run.ocnus.\$\$; e=\$d/take-run.env.ocnus.\$\$"
  copy="$copy; trap \"rm -f \$t \$e\" EXIT; mkdir -p \"\$d\"; cat > \"\$t\"; chmod 755 \"\$t\""
  copy="$copy; printf \"NODE_DIR=%s\\n\" \"$node\" > \"\$e\"; mv -f \"\$t\" \"\$d/take-run\"; mv -f \"\$e\" \"\$d/take-run.env\""
  ssh -T "$dest" "sh -c '$copy'" < "$REPO/cli/take-run" ||
    die "ssh $dest could not copy the receiving command there. The key and the host keys are kept; run this again once it can."

  settings_write "$dest" '.tests_hosts = ((.tests_hosts // {}) + {($n): $d})' --arg n "$name" --arg d "$dest" -- tests_host_dest "$name"

  if [ "$made" = 1 ]; then say "Made ocnus's key for test runs: $key"; else say "Kept ocnus's key for test runs: $key"; fi
  if [ "$added" -gt 0 ]; then say "Recorded $host's host keys in $known."; else say "$host's host keys were in $known already."; fi
  say "Copied the receiving command to $dest: $home/.local/share/ocnus/take-run, with take-run.env naming node's folder there, $node."
  say "Named $name in $SETTINGS, as $dest."
  say ''
  say "Add this line to ~/.ssh/authorized_keys on $name, as the user $dest logs in as:"
  say ''
  say "restrict,from=\"$from\",command=\"$home/.local/share/ocnus/take-run\" $pub ocnus test runs from $machine"
  say ''
  say "Then a run sent with OCNUS_TEST_ON=$name goes there."
}

# The destination "tests_hosts" names for the machine $1, from the settings
# loaded, or nothing: the check settings_write runs for tests_host_add.
tests_host_dest() {
  local n d
  while read -r n d; do
    [ "$n" != "$1" ] || { printf '%s' "$d"; return 0; }
  done <<< "$SET_HOSTS"
}
