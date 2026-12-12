#!/usr/bin/env bash
# Tests for cli/ocnus. With no arguments every area runs; name areas to
# run only those:
#   test/run.sh             everything
#   test/run.sh task-start  only test/task-start.sh
#   npm test -- space       the same, through npm
# Each area is a file in test/, which the run finds as it starts, so a new
# area needs no change here. Its cases are the functions it defines whose
# names start with case_, which the run finds by their names too, so a new
# case needs no line but its own. Any other function an area's file defines
# is a helper, and the run refuses to start, naming it, while nothing in
# test/ uses it: a case named without case_ would never run, and nothing
# else would say so. The helpers every case has are in test/helpers/, a file
# for each concern. The run sources every file there for every case, so a new
# one needs no change here either, and takes none of them for an area. What
# the areas of one family share, such as the task-* areas, is in
# test/shared/, a file for each family, which each of those areas sources
# itself.
#
# Cases run side by side, each in a process of its own. A case that fails is
# shown with all it printed, and a case that passes is only counted. Both go
# area by area, in the order the areas were named, or of their names when
# none were, and each area's cases in the order of their names, so a run
# shows them in the same order every time, whatever order they end in. The
# run ends with how many cases passed, and how many failed when any did, so
# that one run tells all there is to know:
#   686 passed
#   683 passed, 3 failed      and the run exits 1
#
# Asked to, a run also writes how long each case took, to find where a run's
# time goes; test/TIMES.md says where it went. OCNUS_TEST_TIMES names the
# file. The run empties it as it starts, and refuses a file it cannot write
# before any case runs, with exit 2, as it refuses a bad OCNUS_TEST_JOBS.
# Then it writes a line for each case as it counts the case, in that same
# order, and prints what it prints when it is not asked:
#   <wall> <user> <sys> <passed|failed> <area> <case>
#   1.204 0.311 0.402 passed install case_install_links_everything
# The times are in seconds, as bash's time gives them: the case's own, from
# the moment it has its slot to its end, with the CPU time of each process it
# waited for. A time the case's worker left none of is -. Each case's setup
# unsets the setting, so that no case, nor any run a case starts, writes to
# the file.
#
# A run can be one shard of the cases, so that several machines, such as the
# jobs of the pull request check (.github/workflows/tests.yml), each run a
# part of them side by side. OCNUS_TEST_SHARD=<i>/<n> runs the i-th of n
# shards of the cases the run would run, which are split among the shards by
# how long each case takes, from the times in test/case-times, so that each
# shard has about the same work. A case with no time there, such as a new
# one, weighs the median, and with no times at all every case weighs the
# same, so the cases are dealt out to the shards in turn, in the run's order,
# as cards are. So the n shards together run each case once, and a new area
# or case needs no change to how the shards are cut. scripts/refresh-case-times
# brings the times up to date from a run. A shard counts and shows only its
# own cases, in the run's order. The run refuses a value that names no shard,
# i and n whole numbers with i from 1 to n, before any case runs, with exit
# 2, as it refuses a bad OCNUS_TEST_JOBS. Each case's setup unsets the
# setting, so that no run a case starts is a shard.
#
# The test runs going on a machine share its
# processors: together they run one case per processor. A run alone runs one
# per processor, and while others are going each takes no more than its fair
# share, the processors divided by the runs that share them, rounded up.
# OCNUS_TEST_JOBS is how many cases a run runs at a time instead, however
# many other runs are going, and its cases count for the others. Set it to 1
# to run one case at a time.
#
# The human can have the runs go one at a time instead, with `ocnus tests
# queue`, which sets "tests": "queue" in settings.json in ocnus's own
# folder. Then a run that starts while another is going waits, before it
# starts any case, until no run that started before it is going, and says
# that it is waiting and how many runs are ahead of it. Once its turn comes,
# it takes slots as a run that shares does, so that alone it has every
# processor. A run that set OCNUS_TEST_JOBS waits its turn too, then runs
# that many at a time. The file is read with jq as the run starts, and with
# no file, no jq, or anything else in "tests", the runs share.
#
# The human can put a card on the fast track, with `ocnus tests fast <card>
# on`, which adds it to "fast" in the same file, for a small fix that
# unblocks other cards. With queue, a run started in the task of a card on
# it, its checkout in a task's folder under the spaces' tasks/, as `ocnus
# tests ls` names a run, that names areas does not wait its turn: it says
# that it is on the fast track, and takes slots as a run that shares does at
# once. So the run that has its turn takes no new slot past its fair share,
# and the fast run's first case starts as soon as one of the turn's cases
# ends: nothing is stopped or started again. The runs waiting were numbered
# before it, so they keep their order, and a run that starts after it waits
# for it as for any run ahead. A run of the whole suite, which names no area,
# still waits its turn, and with share the fast track has nothing to skip.
#
# The runs share the processors through a pool, the folder test-runs in
# ocnus's own folder ($OCNUS_HOME, or ~/.config/ocnus). Each entry
# is an empty file whose name says whose it is:
#   runs/<number>.<pid>.<share|jobs|wait|fast>
#                                     a run going, numbered in the order the
#                                     runs started; jobs is a run that set
#                                     OCNUS_TEST_JOBS, wait one that is
#                                     waiting its turn, which takes no share,
#                                     and fast one on the fast track, which
#                                     takes its share as share does
#   slots/<number>.<pid>.<run's pid>  a case being run, by the worker <pid>
# A run that shares takes slots 1 to the number of processors. A run that set
# OCNUS_TEST_JOBS never waits for a slot: it takes the lowest number free,
# above those if need be. A run stopped part-way, by Ctrl-C or kill -9, starts
# no more cases, and the run waiting behind it no longer waits for it. The
# cases it has going keep their slots until they end, and an entry whose
# process has gone is removed by whoever finds it. A run that cannot write to
# the pool says so, and runs as it would alone.
#
# Every folder a run and its cases make is in one folder of the run's own,
# ocnus-test-run.<the run's pid>.XXXXXX in TMPDIR, or in /tmp where that is
# not set: out, where each case's output waits its turn to be shown, and each
# case's own, case.XXXXXX, which setup in helpers/case.sh makes there, since
# the run names its folder to its cases in OCNUS_TEST_RUN_DIR. So a case that
# is killed, or a process a case leaves going that writes into the case's
# folder after the case has removed it, leaves nothing but inside the run's
# folder, which goes however the run ends. A run that ends, or is stopped
# with Ctrl-C or TERM, removes it as it exits, unless a case of its own is
# still going, as after Ctrl-C, when the cases it had going run to their end:
# then the last of those cases' workers removes it as the case ends. Which of
# its cases are going is noted in the run's folder itself, so that this holds
# for a run that cannot write to the pool too. A run killed with kill -9
# removes nothing, so a run that starts removes the folder of each run whose
# process has gone and none of whose cases is going, and touches nothing else
# in TMPDIR.
#
# The run's folder also holds programs, the run's one copy of each stand-in
# program its cases write, read-only, which stand_in in helpers/programs.sh
# links each case's to, so that macOS checks each once a run rather than once
# a case (test/TIMES.md).
#
# And it holds shared, the run's one copy of the CLI, the
# skills, prompts, agents and the other read-only trees, which setup links
# into each case's folder rather than copying them there, and shared.sum, the
# checksum of all in it. The run makes them itself, once its list of cases
# is made and before it enters the pool or starts any case, and the copy is
# read-only (shared_make in helpers/case.sh), so a case that removes or
# changes a file in it gets Permission denied, in its own case, and the other
# cases see it whole. A case that changes one of those trees calls own_copy
# first, for a copy of its own. After the last case is counted the run still
# checks the copy against shared.sum, and when a case has changed it, as one
# that gave itself write permission could, names each path that changed and
# own_copy, and fails, though every case passed. When the copy could not be
# made, each case copies the trees into its own folder, and the run says so
# once, above its last line, with why: which step of making it failed and
# what it printed (shared_missing in helpers/case.sh). Since the copy is
# read-only, a run's folder is removed with write permission given back to
# it (remove_run_folder).
set -uo pipefail

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# The areas, in the order of their names: the files here but this one, each
# named as its file is without .sh, as test/task-start.sh is the task-start
# area. A file in a folder here is not an area.
AREAS=
for area in "$HERE"/*.sh; do
  area=${area##*/}
  area=${area%.sh}
  case $area in run) ;; *) AREAS="$AREAS${AREAS:+ }$area" ;; esac
done
unset area
# The helpers every case has: each file in helpers/, which holds those of
# one concern.
for helpers in "$HERE"/helpers/*.sh; do
  # shellcheck source=/dev/null
  . "$helpers"
done
unset helpers

# --- one case ---------------------------------------------------------------

# run.sh --case <area> <case> <count file>: run one case in this process, and
# leave its number of failures in the count file. A case that dies leaves none.
if [ "${1:-}" = --case ]; then
  # A file that does not load leaves no count, which the run reports as a failure.
  # shellcheck source=/dev/null
  . "$HERE/$2.sh" || exit 1
  run_case "$3"
  echo "$failures" > "$4"
  exit 0
fi

# --- the pool the test runs on this machine share ---------------------------

POOL=${OCNUS_HOME:-$HOME/.config/ocnus}/test-runs

# entry <path>: take the pid and what follows it from the name of an entry in
# the pool, <number>.<pid>.<more>, into e_pid and e_more, and succeed if that
# process is still going. An entry whose process has gone is removed. A path
# that is not there, such as a pattern that matched nothing, is not an entry.
entry() {
  [ -e "$1" ] || return 1
  local name=${1##*/}
  name=${name#*.}
  e_pid=${name%%.*}
  e_more=${name#*.}
  case $e_pid in
    '' | *[!0-9]*) ;;
    *) if kill -0 "$e_pid" 2>/dev/null; then return 0; fi ;;
  esac
  rm -f "$1"
  return 1
}

# claim <number> <run's pid>: take slot <number> for this worker, unless a
# process going holds it. Two workers can make their entries for one number at
# the same moment, so each then looks for another, and gives the number up if
# it finds one: of two at once, at least one finds the other. Fails if the
# number is held or was given up. Succeeds with SLOT set to the entry, or with
# SLOT empty if the pool cannot be written to, so that the case still runs.
claim() {
  local f mine=$POOL/slots/$1.$$.$2
  for f in "$POOL/slots/$1".*; do
    if entry "$f"; then return 1; fi
  done
  { : > "$mine"; } 2>/dev/null || { SLOT=; return 0; }
  for f in "$POOL/slots/$1".*; do
    if [ "$f" != "$mine" ] && entry "$f"; then rm -f "$mine"; return 1; fi
  done
  SLOT=$mine
}

# take_slot <run's pid> <processors>: take a slot to run a case in. A run that
# shares, or is on the fast track, waits until fewer slots are held than there
# are processors, and its own are fewer than its fair share, the processors
# divided by the runs that share and those on the fast track. A run that set OCNUS_TEST_JOBS passes
# 0, and takes the lowest number free at once. Fails, having taken none, once
# the run has gone. While it waits it starts no process but sleep, and rm for
# an entry whose process has gone.
take_slot() {
  local run=$1 cpus=$2 f n runs held mine
  kill -0 "$run" 2>/dev/null || return 1
  if [ "$cpus" = 0 ]; then
    n=1
    until claim "$n" "$run"; do n=$((n + 1)); done
    return 0
  fi
  while :; do
    runs=0 held=0 mine=0
    for f in "$POOL"/runs/*; do
      if entry "$f"; then
        case $e_more in share | fast) runs=$((runs + 1)) ;; esac
      fi
    done
    for f in "$POOL"/slots/*; do
      entry "$f" || continue
      held=$((held + 1))
      if [ "$e_more" = "$run" ]; then mine=$((mine + 1)); fi
    done
    [ "$runs" -gt 0 ] || runs=1
    if [ "$held" -lt "$cpus" ] && [ "$mine" -lt $(((cpus + runs - 1) / runs)) ]; then
      n=1
      while [ "$n" -le "$cpus" ]; do
        if claim "$n" "$run"; then return 0; fi
        n=$((n + 1))
      done
    fi
    sleep 0.2
    kill -0 "$run" 2>/dev/null || return 1
  done
}

# --- the run's folder -------------------------------------------------------

# Whether a run is still going, and whether it has cases going, are read from
# its folder alone, never from the pool, which a run may not be able to write
# to, and where its cases then hold no slots. While the run's main process
# goes, its folder holds the file going, which the run removes as it ends
# before it looks for cases going. A worker notes itself in the folder's
# workers/, a file named by its pid, before it starts its case, then starts
# the case only if the run is still going, and takes its note away as it
# ends, before it looks for other cases going. Of a run that ends as a worker
# starts or ends a case, at least one of the two sees the other: a case never
# starts in a folder the run has removed, nor has its folder removed while it
# runs.

# run_going <run's folder> <run's pid>: succeed if the run is still going:
# its process is, and it has not begun to end.
run_going() { [ -e "$1/going" ] && kill -0 "$2" 2>/dev/null; }

# cases_going <run's folder>: succeed if a worker noted in the folder's
# workers/ is still going.
cases_going() {
  local f pid
  for f in "$1"/workers/*; do
    pid=${f##*/}
    case $pid in '' | *[!0-9]*) continue ;; esac
    if [ -e "$f" ] && kill -0 "$pid" 2>/dev/null; then return 0; fi
  done
  return 1
}

# remove_run_folder <folder>: remove a run's folder, and all that is in it,
# but nothing whose name is not ocnus-test-run.<…>. Its shared copy is
# read-only (shared_make in helpers/case.sh), so it is given write
# permission back first, which spares rm a pass of removals it would be
# refused. A removal that fails still, as one through the read-only copy of
# a run a case started, which that run left when it was killed, gives the
# whole folder write permission back and is tried again at once. And a
# process a case left going can write into it while rm goes through it,
# which leaves it there, so a removal that fails then is tried once more
# after a moment. chmod runs by its path, since in the run's shell chmod is
# a function (helpers/programs.sh).
remove_run_folder() {
  case ${1##*/} in ocnus-test-run.?*) ;; *) return 0 ;; esac
  [ ! -d "$1/shared" ] || /bin/chmod -R u+w "$1/shared" 2>/dev/null
  rm -rf "$1" 2>/dev/null && return 0
  /bin/chmod -R u+w "$1" 2>/dev/null
  rm -rf "$1" 2>/dev/null && return 0
  sleep 0.2
  rm -rf "$1" 2>/dev/null
}

# --- what a run starts for each case ----------------------------------------

# run.sh --worker <folder> <run's pid> <processors, or 0> <number> <area>
# <case>: what xargs starts. It takes a slot, runs the case, and gives the
# slot back when it ends, as it does when it is told to stop with TERM. It
# keeps everything the case prints in one file, this shell's own word on a
# case that was killed included, and marks the case as over. A worker whose
# run has gone starts no case, and writes nothing. Otherwise it exits zero, so
# that xargs carries on whatever happens to the case. Ctrl-C does not reach a
# worker: xargs and all it starts ignore it, as a command started in the
# background does. So when a run is stopped, the cases it has going run to
# their end.
#
# Once it has its slot, it notes itself in the run's folder, the one <folder>
# is in, and starts its case only if the run is still going. As it ends, it
# takes its note away, and when the run has gone, as after Ctrl-C or kill -9,
# and no other case of its is going, this worker's case was the run's last,
# so it removes the run's folder. A worker that cannot note itself, since the
# folder has gone, starts no case.
if [ "${1:-}" = --worker ]; then
  kill -0 "$3" 2>/dev/null || exit 0
  exec > "$2/$5.out" 2>&1
  SLOT= NOTE= RUN_PID=$3 RUN_DIR=${2%/*}
  # A signal that comes as it ends would otherwise stop it part-way.
  give_back() {
    trap '' HUP INT TERM
    [ -z "$SLOT" ] || rm -f "$SLOT"
    [ -n "$NOTE" ] || return 0
    rm -f "$NOTE"
    if run_going "$RUN_DIR" "$RUN_PID" || cases_going "$RUN_DIR"; then return 0; fi
    remove_run_folder "$RUN_DIR"
  }
  trap give_back EXIT
  trap 'exit 143' TERM
  take_slot "$3" "$4" || exit 0
  NOTE=$RUN_DIR/workers/$$
  { : > "$NOTE"; } 2>/dev/null || { NOTE=; exit 0; }
  run_going "$RUN_DIR" "$RUN_PID" || exit 0
  # The case runs in a function, called with the worker's own arguments, so
  # that what the shell says of a case that was killed goes with what the case
  # printed, and says the same, whether the case is timed or not. Timed, the
  # case's wall, user and sys times go in <number>.time, a line.
  the_case() { "$HERE/run.sh" --case "$6" "$7" "$2/$5.count"; }
  if [ -n "${OCNUS_TEST_TIMES:-}" ]; then
    TIMEFORMAT='%R %U %S'
    { time the_case "$@" 2>&3 3>&-; } 3>&2 2> "$2/$5.time"
  else
    the_case "$@"
  fi
  : > "$2/$5.done"
  exit 0
fi

# --- the run ----------------------------------------------------------------

# NAMED is 1 when the run was given areas, 0 for the whole suite.
NAMED=0
[ "$#" = 0 ] || NAMED=1
# shellcheck disable=SC2086
[ "$#" -gt 0 ] || set -- $AREAS
for area in "$@"; do
  case " $AREAS " in
    *" $area "*) ;;
    *) echo "no test area called '$area' (there are: $AREAS)" >&2; exit 2 ;;
  esac
done

# JOBS is how many workers xargs keeps going. CPUS is how many processors the
# run shares with the others, or 0 for a run that set OCNUS_TEST_JOBS.
JOBS=${OCNUS_TEST_JOBS:-}
if [ -n "$JOBS" ]; then
  case $JOBS in
    *[!0-9]* | 0*)
      echo "OCNUS_TEST_JOBS is how many cases run at a time: a whole number, 1 or more (it is '$JOBS')" >&2
      exit 2
      ;;
  esac
  CPUS=0 MODE=jobs
else
  CPUS=$(getconf _NPROCESSORS_ONLN 2>/dev/null) || CPUS=
  case $CPUS in '' | *[!0-9]* | 0*) CPUS=4 ;; esac
  JOBS=$CPUS MODE=share
fi

# SHARD and SHARDS: this run is the SHARD-th of SHARDS shards of the cases,
# or 1 of 1, the whole run, when OCNUS_TEST_SHARD is not set. A value longer
# than ten characters is refused too, so that bash can compare the numbers.
SHARD=1 SHARDS=1
if [ -n "${OCNUS_TEST_SHARD:-}" ]; then
  case $OCNUS_TEST_SHARD in
    */*) SHARD=${OCNUS_TEST_SHARD%%/*} SHARDS=${OCNUS_TEST_SHARD#*/} ;;
    *) SHARD= SHARDS= ;;
  esac
  case $SHARD/$SHARDS in
    /* | */ | *[!0123456789/]* | 0* | */0* | */*/* | ???????????*) SHARD= ;;
    *) [ "$SHARD" -le "$SHARDS" ] || SHARD= ;;
  esac
  if [ -z "$SHARD" ]; then
    echo "OCNUS_TEST_SHARD is which shard of the cases this run runs: <i>/<n>, the i-th of n, whole numbers with i from 1 to n (it is '$OCNUS_TEST_SHARD')" >&2
    exit 2
  fi
fi

# TIMES is the file each case's times are written to, when the run is asked
# for them. It is emptied now, so that a file the run cannot write is refused
# before any case runs.
TIMES=${OCNUS_TEST_TIMES:-}
if [ -n "$TIMES" ] && ! { : > "$TIMES"; } 2>/dev/null; then
  echo "OCNUS_TEST_TIMES is the file to write each case's times to, and this run cannot write to '$TIMES'" >&2
  exit 2
fi

# QUEUE is 1 when the runs go one at a time: "tests" in ocnus's settings
# file is "queue". FAST_CARDS is "fast" in the same file, the cards on the
# fast track, in capitals, a line each. The file is read with jq alone, in
# one read, not with cli/ocnus, whose copy in a worktree would load the env
# file and the guard for these values.
SETTINGS=${OCNUS_HOME:-$HOME/.config/ocnus}/settings.json
QUEUE=0 FAST_CARDS=
if [ -f "$SETTINGS" ] && command -v jq >/dev/null 2>&1; then
  while IFS=$'\t' read -r key value; do
    case $key in
      tests) [ "$value" != queue ] || QUEUE=1 ;;
      fast) FAST_CARDS=$FAST_CARDS$value$'\n' ;;
    esac
  done < <(jq -r 'if type == "object" then
      (.tests | strings | "tests\t" + .),
      (.fast | arrays | .[] | strings | select(test("^[A-Za-z][A-Za-z0-9]*-[0-9]+$")) | "fast\t" + ascii_upcase)
    else empty end' "$SETTINGS" 2>/dev/null)
fi

# FAST is the run's card when it goes on the fast track: the runs queue, it
# named areas, and its checkout is in the task's folder of a card on the
# list, in one of the spaces' tasks/ folders, compared as real paths, as
# `ocnus tests ls` names a run by its card.
FAST= TASK_RE='^([A-Za-z][A-Za-z0-9]*-[0-9]+)(-.*)?$'
if [ "$QUEUE" = 1 ] && [ "$NAMED" = 1 ] && [ -n "$FAST_CARDS" ] &&
  checkout=$(cd -P "$HERE/.." 2>/dev/null && pwd); then
  for tasks in "${OCNUS_HOME:-$HOME/.config/ocnus}"/spaces/*/tasks; do
    root=$(cd -P "$tasks" 2>/dev/null && pwd) || continue
    case $checkout in "$root"/?*) ;; *) continue ;; esac
    task=${checkout#"$root"/}
    task=${task%%/*}
    if [[ $task =~ $TASK_RE ]]; then
      card=$(printf '%s' "${BASH_REMATCH[1]}" | tr '[:lower:]' '[:upper:]')
      case $'\n'$FAST_CARDS in *$'\n'"$card"$'\n'*) FAST=$card ;; esac
    fi
    break
  done
fi

# The folder where this run's folders go, TMPDIR or /tmp. It is named in the
# template mktemp is given, since macOS's mktemp makes a folder given no
# template in a folder of its own choosing, whatever TMPDIR says.
BASE=${TMPDIR:-/tmp}
BASE=${BASE%/}

# sweep: remove the folder of each run that has gone without removing it, as
# a run killed with kill -9 has: each of this user's folders in BASE named
# ocnus-test-run.<pid>.<…>, whose process <pid> has gone, and none of whose
# cases is going, as the cases of a run whose main process alone was killed
# can be, read from the folder itself, whatever pool that run shared, if any.
# Nothing else in BASE is touched.
sweep() {
  local d pid
  for d in "$BASE"/ocnus-test-run.*; do
    if [ ! -d "$d" ] || [ -L "$d" ] || [ ! -O "$d" ]; then continue; fi
    pid=${d##*/ocnus-test-run.}
    pid=${pid%%.*}
    case $pid in '' | *[!0-9]*) continue ;; esac
    if kill -0 "$pid" 2>/dev/null || cases_going "$d"; then continue; fi
    remove_run_folder "$d"
  done
}
sweep

# This run's folder, which holds all that it and its cases make: going, while
# the run goes, workers/, where each worker notes itself while it runs a
# case, programs/, the run's one copy of each stand-in program its cases
# write, and OUT, where each case's output waits until it is its turn to be
# shown. The run removes its folder as it exits, unless a case of its own is
# still going, whose worker then removes it, the last of them.
RUN_DIR=$(mktemp -d "$BASE/ocnus-test-run.$$.XXXXXX" 2>/dev/null) && [ -d "$RUN_DIR" ] || {
  echo "could not make a folder for this run in ${BASE:-/}" >&2
  exit 1
}
OUT=$RUN_DIR/out
xpid= ENTRY=
# shellcheck disable=SC2317
finish() {
  trap '' HUP INT TERM
  [ -z "$xpid" ] || kill "$xpid" 2>/dev/null
  [ -z "$ENTRY" ] || rm -f "$ENTRY"
  rm -f "$RUN_DIR/going"
  cases_going "$RUN_DIR" || remove_run_folder "$RUN_DIR"
}
trap finish EXIT
{ : > "$RUN_DIR/going" && mkdir "$RUN_DIR/workers" "$RUN_DIR/programs" "$OUT"; } || exit 1
export OCNUS_TEST_RUN_DIR=$RUN_DIR
# Stopped with Ctrl-C, say which case the run was waiting for, and how many
# cases had passed and failed before it, since nothing else shows how far it got.
stopped() {
  [ -z "${waiting:-}" ] || echo "stopped while waiting for $waiting: $passed passed, $failed failed so far"
}
trap 'stopped; exit 130' INT
trap 'exit 143' TERM

# The cases to run. Each area's file is loaded in a subshell of its own, so
# that no area's functions are taken for another's and nothing a file sets
# reaches the run, and what it prints as it loads is left out. The functions
# it defines are those it adds to the run's own and those of the files in
# helpers/, which are in $OUT/known.
mkdir "$OUT/functions"
compgen -A function > "$OUT/known"
files=("$OUT/known")
for area in "$@"; do
  # A file that does not load would otherwise run no cases and count as passing.
  # shellcheck source=/dev/null
  ( . "$HERE/$area.sh" > /dev/null && compgen -A function ) > "$OUT/functions/$area" ||
    { echo "could not load test/$area.sh" >&2; exit 1; }
  files+=("$OUT/functions/$area")
done
# An area's cases are the functions it defines whose names start with case_,
# and any other function it defines is a helper. One awk reads each area's
# functions, then every line that is not a comment of test/*.sh and of the
# files in its folders, test/helpers/ and test/shared/, noting the helpers
# each line uses, though not the one a line defines: a helper that the areas
# of a family share may be used only by another, in test/shared/. It writes
# each case after its area's place among those named. It refuses, naming
# each, an area with no cases, which would otherwise run nothing and count as
# passing, and a helper that no line uses, which is likely a case named
# without case_ that would never run.
awk -v areas="$*" -v known="$OUT/known" -v functions="$OUT/functions/" '
  BEGIN { a = split(areas, area, " "); for (i = 1; i <= a; i++) place[area[i]] = i }
  FILENAME == known { had[$0] = 1; next }
  index(FILENAME, functions) == 1 {
    if ($0 in had) next
    this = substr(FILENAME, length(functions) + 1)
    if ($0 ~ /^case_/) { print place[this], this, $0; cases[this]++ }
    else if (!($0 in helper)) { helper[$0] = this; helpers[++h] = $0 }
    next
  }
  /^[ \t]*#/ { next }
  {
    n = split($0, word, "[^A-Za-z0-9_]+")
    i = $0 ~ /^[A-Za-z_][A-Za-z0-9_]*[ \t]*\(\)/ ? 2 : 1
    for (; i <= n; i++) if (word[i] in helper) used[word[i]] = 1
  }
  END {
    for (i = 1; i <= a; i++) if (!(area[i] in cases)) {
      printf "test/%s.sh has no cases: no function\047s name starts with case_\n", area[i] > "/dev/stderr"
      refused = 1
    }
    for (i = 1; i <= h; i++) if (!(helpers[i] in used)) {
      printf "test/%s.sh: %s is not a case, since its name does not start with case_, and nothing in test/ uses it\n", helper[helpers[i]], helpers[i] > "/dev/stderr"
      refused = 1
    }
    exit refused
  }' "${files[@]}" "$HERE"/*.sh "$HERE"/*/*.sh > "$OUT/cases" || exit 1
# The list is one case per line: its number, its area, its name. The areas
# go in the order named, and each area's cases in the order of their names.
# With more than one shard, the cases are split among the shards by how long
# each takes, so that every shard has about the same work. Each case weighs
# its time in test/case-times, a line for each case, <wall seconds> <area>
# <case>, in whole milliseconds, which scripts/refresh-case-times rewrites
# from a run's times. A case with no line there, such as a new one, weighs
# the median of the times of the run's cases that have one, and a line for a
# case the run does not have, or whose time is not a number, counts for
# nothing. The cases go slowest first, those that weigh the same in the
# order of their numbers, and each goes to the shard with the least time so
# far, the lowest of those that tie. So every shard works out the same split
# from the same commit and the same areas, each case lands in exactly one
# shard, and no two shards' totals differ by more than the longest case.
# With no list, every case weighs the same, so the cases are dealt out to
# the shards in turn, in the order of their numbers. A shard keeps its own cases in the order
# of their numbers. Of more shards than cases, only the first shards, one
# for each case, can be given one, so the others are not weighed at all.
LC_ALL=C sort -k1,1n -k3,3 -o "$OUT/cases" "$OUT/cases"
if [ "$SHARDS" = 1 ]; then
  awk '{ print NR, $2, $3 }' "$OUT/cases" > "$OUT/list"
else
  used=$(($(wc -l < "$OUT/cases")))
  [ "$SHARDS" -ge "$used" ] || used=$SHARDS
  awk -v times="$HERE/case-times" '
    BEGIN {
      while ((getline line < times) > 0) {
        if (split(line, f, " ") == 3 && f[1] ~ /^[0-9]+(\.[0-9]+)?$/) stored[f[2] " " f[3]] = int(f[1] * 1000 + 0.5)
      }
    }
    {
      n++
      area[n] = $2; name[n] = $3
      if (($2 " " $3) in stored) { ms[n] = stored[$2 " " $3]; known[++k] = ms[n] }
    }
    END {
      # The median of the known times, the lower of the middle two when
      # there is an even number of them, by an insertion sort: a run has a
      # thousand cases or so.
      for (i = 2; i <= k; i++) {
        v = known[i]
        for (j = i - 1; j >= 1 && known[j] > v; j--) known[j + 1] = known[j]
        known[j + 1] = v
      }
      median = k ? known[int((k + 1) / 2)] : 1
      for (i = 1; i <= n; i++) {
        w = i in ms ? ms[i] : median
        print w, i, area[i], name[i]
      }
    }' "$OUT/cases" |
    LC_ALL=C sort -k1,1nr -k2,2n |
    awk -v shard="$SHARD" -v shards="$used" '
      BEGIN { for (s = 1; s <= shards; s++) load[s] = 0 }
      {
        best = 1
        for (s = 2; s <= shards; s++) if (load[s] < load[best]) best = s
        load[best] += $1
        if (best == shard) print $2, $3, $4
      }' |
    LC_ALL=C sort -k1,1n > "$OUT/list"
fi

# The run's one copy of what setup links into every case's folder, made
# before the run enters the pool or starts any case, and read-only, so that
# no case waits for it or makes it, and none can change it (shared_make in
# helpers/case.sh). A run that cannot make it says why as it ends, and its
# cases copy the trees themselves. A run with no case to run, as a shard can
# be, makes none.
[ ! -s "$OUT/list" ] || shared_make "$RUN_DIR" || true

# This run's entry in the pool, numbered after every run in it. A run that
# waits its turn is a wait entry until its turn comes, and a run on the fast
# track is a fast entry.
NUMBER=
if mkdir -p "$POOL/runs" "$POOL/slots" 2>/dev/null; then
  last=0
  for f in "$POOL"/runs/*; do
    k=${f##*/}
    k=${k%%.*}
    case $k in '' | *[!0-9]* | 0*) ;; *) [ "$k" -le "$last" ] || last=$k ;; esac
  done
  NUMBER=$((last + 1))
  if [ -n "$FAST" ]; then ENTRY=$POOL/runs/$NUMBER.$$.fast
  elif [ "$QUEUE" = 1 ]; then ENTRY=$POOL/runs/$NUMBER.$$.wait
  else ENTRY=$POOL/runs/$NUMBER.$$.$MODE
  fi
  { : > "$ENTRY"; } 2>/dev/null || ENTRY=
fi
if [ -z "$ENTRY" ]; then
  if [ "$QUEUE" = 1 ]; then
    echo "could not write to $POOL, so this run does not wait its turn behind the other test runs" >&2
  else
    echo "could not write to $POOL, so this run does not share the processors with the other test runs" >&2
  fi
fi

# How many runs going started before this one, into AHEAD: those numbered
# lower, and those of its own number with a lower pid, since two runs that
# start at the same moment can take one number.
ahead() {
  local f k
  AHEAD=0
  for f in "$POOL"/runs/*; do
    k=${f##*/}
    k=${k%%.*}
    case $k in '' | *[!0-9]* | 0*) continue ;; esac
    [ "$k" -le "$NUMBER" ] || continue
    entry "$f" || continue
    if [ "$k" -lt "$NUMBER" ] || [ "$e_pid" -lt $$ ]; then
      AHEAD=$((AHEAD + 1))
    fi
  done
}

# One at a time, wait for this run's turn, saying so each time the number of
# runs ahead of it changes. While it waits it starts no process but sleep,
# and rm for an entry whose process has gone. Then its entry is one that
# shares, or that set OCNUS_TEST_JOBS, as a run's is that does not wait. A
# run on the fast track says so, and does not wait.
if [ -n "$FAST" ] && [ -n "$ENTRY" ]; then
  echo "on the fast track: $FAST is on it, so this run skips the queue of test runs and starts at once" >&2
elif [ "$QUEUE" = 1 ] && [ -n "$ENTRY" ]; then
  said=
  while ahead; [ "$AHEAD" -gt 0 ]; do
    if [ "$AHEAD" != "$said" ]; then
      if [ "$AHEAD" = 1 ]; then is='1 is'; else is="$AHEAD are"; fi
      echo "waiting for its turn: test runs on this machine go one at a time, and $is ahead of this one" >&2
      said=$AHEAD
    fi
    sleep 0.2
  done
  turn=$POOL/runs/$NUMBER.$$.$MODE
  if mv -f "$ENTRY" "$turn" 2>/dev/null; then ENTRY=$turn; fi
fi

# A shard can hold no cases, and GNU xargs, unlike macOS's, runs its command
# once on no input, which would start a worker with no case: so with no case
# to run, no xargs is started.
if [ -s "$OUT/list" ]; then
  xargs -P "$JOBS" -L 1 "$HERE/run.sh" --worker "$OUT" "$$" "$CPUS" < "$OUT/list" &
  xpid=$!
fi

# timed <number> <passed|failed> <area> <case>: add the case's line to the
# times file: the wall, user and sys times its worker left, or - for each when
# it left none, then whether the case passed, its area and its name.
TIME_RE='^[0-9]+\.[0-9]+ [0-9]+\.[0-9]+ [0-9]+\.[0-9]+$'
timed() {
  local t=
  [ ! -f "$OUT/$1.time" ] || IFS= read -r t < "$OUT/$1.time"
  [[ $t =~ $TIME_RE ]] || t='- - -'
  printf '%s %s %s %s\n' "$t" "$2" "$3" "$4" >> "$TIMES"
}

# Wait for each case to be over, in the list's order. Count a case that
# passed, and show one that failed with all it printed. A case passed when
# its count of failures is 0 and it printed no FAIL line: a check that fails
# in a subshell or a pipeline prints its line, but its count is lost. A case
# with no count did not finish. Asked for the times, write the case's line as
# it is counted.
passed=0 failed=0 waiting=
while read -r n area c; do
  waiting=$c
  until [ -e "$OUT/$n.done" ]; do
    # No workers left, so this case will never be over.
    kill -0 "$xpid" 2>/dev/null || break
    sleep 0.05
  done
  count=
  [ ! -f "$OUT/$n.count" ] || count=$(cat "$OUT/$n.count")
  if [ "$count" = 0 ] && ! grep -q '^FAIL: ' "$OUT/$n.out" 2>/dev/null; then
    passed=$((passed + 1))
    [ -z "$TIMES" ] || timed "$n" passed "$area" "$c"
    continue
  fi
  [ ! -f "$OUT/$n.out" ] || cat "$OUT/$n.out"
  case $count in '' | *[!0-9]*) echo "FAIL: $c: did not finish" ;; esac
  failed=$((failed + 1))
  [ -z "$TIMES" ] || timed "$n" failed "$area" "$c"
done < "$OUT/list"
waiting=
[ -z "$xpid" ] || wait "$xpid" 2>/dev/null

# A run with no one copy of what setup links, whose cases copied the trees
# themselves, says so once, and why, whether its cases passed or failed:
# the reason is in the run's folder, since a case that passed shows nothing
# it printed. It is no failure of its own.
shared_missing "$RUN_DIR"

# The run's one copy of what setup links into every case's folder is read by
# every case, so a case that changed it may have changed what the others saw.
# Each path whose checksum differs from the one taken as the copy was made is
# named, and the run fails, though every case passed.
changed=
if [ -d "$RUN_DIR/shared" ] && [ -f "$RUN_DIR/shared.sum" ]; then
  changed=$(shared_sum "$RUN_DIR/shared" | diff "$RUN_DIR/shared.sum" - |
    sed -n 's/^[<>] [^ ]* \.\///p' | LC_ALL=C sort -u)
fi
if [ -n "$changed" ]; then
  echo "FAIL: a case changed what setup links into every case's folder from the run's one copy, which the other cases read:"
  sed 's/^/  /' <<< "$changed"
  echo "A case that changes one of these calls own_copy <path> first, for a copy of its own (test/helpers/case.sh)."
fi

if [ "$failed" = 0 ] && [ -z "$changed" ]; then
  echo "$passed passed"
else
  echo "$passed passed, $failed failed"
  exit 1
fi
