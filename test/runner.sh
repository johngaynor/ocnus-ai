# Tests for the test runner itself. Sourced by test/run.sh.

# A copy of the runner and its helpers with tiny areas of its own, so that the
# runner can be run on cases that fail, die or wait on purpose. The copy sits
# beside links to the real cli/, herdr/, skills/, prompts/, agents/ and
# .claude/, which its cases' setup links to or copies from. Every area starts with no cases, which the
# runner refuses, so a case here writes the areas it wants and names them when
# it runs the copy. A case in the copy can leave notes in $FAKE. The copy is
# in $TMP/suite, or in the folder named; $R is the last one made. Copies made
# in one case share its HOME, and so share the processors as runs on one
# machine do. They share its TMPDIR too, $TMP/tmpdir, where their runs make
# their folders, so that a check can see what a run leaves there, and the
# case's own folder takes it with it as it goes.
fake_suite() {
  local area d
  R=${1:-$TMP/suite}
  mkdir -p "$R/test"
  cp -R "$ROOT/test/run.sh" "$ROOT/test/helpers" "$R/test/"
  for d in cli herdr skills prompts agents .claude; do ln -s "$ROOT/$d" "$R/$d"; done
  for area in $AREAS; do : > "$R/test/$area.sh"; done
  export FAKE=$TMP/notes
  mkdir -p "$FAKE"
  export TMPDIR=$TMP/tmpdir
  mkdir -p "$TMPDIR"
  # As many at a time as the machine allows, unless a case says otherwise.
  unset OCNUS_TEST_JOBS
}

# Run the copy. Its output, errors included, is in $out and its exit code in $code.
run_suite() { out=$("$R/test/run.sh" "$@" 2>&1); code=$?; }

# Cases that each leave a note and wait for all the others'. Only cases that
# run at the same time can all find theirs. $FAKE_WAITS is how many tenths of a
# second each waits. Each name given is a case named case_<name>, and with no
# names there are two, case_left and case_right.
meeting_cases() {
  local names= c
  for c in ${*:-left right}; do names="$names${names:+ }case_$c"; done
  {
    cat <<'EOF'
meet() {
  local other n=0
  : > "$FAKE/$case_name"
  for other in $MEETING; do
    until [ -e "$FAKE/$other" ]; do
      n=$((n + 1))
      [ "$n" -le "$FAKE_WAITS" ] || { fail "ran alone"; return; }
      sleep 0.1
    done
  done
}
EOF
    echo "MEETING='$names'"
    for c in $names; do echo "$c() { meet; }"; done
  } > "$R/test/install.sh"
}

# kit_cases <run> <kind>:<name>...: write cases of these kinds into the area
# of the copy last made, for the run named <run>. Each is named
# case_<place>_<name>, its place among those given in two digits, so that
# they run in the order given. Kinds:
#   hold  notes $FAKE/held.<run>.<case>, then holds its slot until
#         $FAKE/release is there. The note holds the folders a run that is
#         killed leaves behind: the case's own, and its run's output folder,
#         where the count file the runner gave the case is.
#   busy  notes in $FAKE/most how many busy cases of every run are going, as
#         it starts, then waits until $FAKE/go is there, and ends a moment
#         later, noting <run> in $FAKE/ends. It notes start <run> in
#         $FAKE/order as it starts, and end <run> as it ends
#   note  notes $FAKE/ran.<run>.<case>, which holds the case's folder
#   bad   notes as note does, then fails
#   dies  notes as note does, then is killed with kill -9, as a case killed
#         part-way is, before it can remove its folder
#   lingers
#         notes as note does, then leaves a process going that waits until
#         $FAKE/late is there, then makes the case's folder again and writes a
#         file into it, as a process that writes into the folder while it is
#         being removed leaves it, then makes $FAKE/wrote
#   late  notes as note does, then makes $FAKE/late, and waits until
#         $FAKE/wrote is there
# Each waits for at most sixty seconds, then fails. Only the kinds given are
# written, with what they wait with and note with, since the run refuses a
# function that nothing uses.
kit_cases() {
  local run=$1 kc kinds=' ' place=0
  shift
  mkdir -p "$FAKE/live"
  for kc in "$@"; do kinds="$kinds${kc%%:*} "; done
  {
    case $kinds in *' hold '* | *' busy '* | *' lingers '* | *' late '*)
      cat <<'EOF'
there() {
  local n=0
  until [ -e "$1" ]; do
    n=$((n + 1))
    [ "$n" -le 600 ] || { fail "waited too long for ${1##*/}"; return 1; }
    sleep 0.1
  done
}
EOF
      ;;
    esac
    case $kinds in *' hold '*)
      cat <<'EOF'
RUN_OUT=
case ${4:-} in */*) RUN_OUT=${4%/*} ;; esac
hold() { printf '%s\n' "$TMP" "$RUN_OUT" > "$FAKE/held.$RUN.$case_name"; there "$FAKE/release"; }
EOF
      ;;
    esac
    case $kinds in *' busy '*)
      cat <<'EOF'
busy() {
  local f n=0
  echo "start $RUN" >> "$FAKE/order"
  : > "$FAKE/live/$RUN.$case_name"
  for f in "$FAKE"/live/*; do n=$((n + 1)); done
  echo "$n" >> "$FAKE/most"
  there "$FAKE/go"
  sleep 0.2
  rm -f "$FAKE/live/$RUN.$case_name"
  echo "$RUN" >> "$FAKE/ends"
  echo "end $RUN" >> "$FAKE/order"
}
EOF
      ;;
    esac
    case $kinds in *' note '* | *' bad '* | *' dies '* | *' lingers '* | *' late '*)
      # shellcheck disable=SC2016
      echo 'note() { printf "%s\n" "$TMP" > "$FAKE/ran.$RUN.$case_name"; }'
      ;;
    esac
    # shellcheck disable=SC2016
    case $kinds in *' bad '*) echo 'bad() { note; fail "it failed"; }' ;; esac
    # shellcheck disable=SC2016
    case $kinds in *' dies '*) echo 'dies() { note; kill -9 $$; }' ;; esac
    case $kinds in *' lingers '*)
      cat <<'EOF'
lingers() {
  note
  { there "$FAKE/late" && mkdir -p "$TMP" && echo late > "$TMP/late.log"; : > "$FAKE/wrote"; } > /dev/null 2>&1 &
}
EOF
      ;;
    esac
    # shellcheck disable=SC2016
    case $kinds in *' late '*) echo 'late() { note; : > "$FAKE/late"; there "$FAKE/wrote"; }' ;; esac
    echo "RUN=$run"
    for kc in "$@"; do
      place=$((place + 1))
      printf 'case_%02d_%s() { %s; }\n' "$place" "${kc#*:}" "${kc%%:*}"
    done
  } > "$R/test/install.sh"
}

# start_suite <folder> <name> [<jobs>]: start the copy in <folder> on its
# install area in the background, as a run started in a terminal is: in a
# process group of its own, which a case can stop as Ctrl-C or kill -9 in the
# terminal would, and with Ctrl-C not ignored. A case here ignores it, as all
# a run starts does, and bash cannot undo that for what it starts, so perl
# makes the group and lets Ctrl-C through. <jobs> is its OCNUS_TEST_JOBS;
# with none, or an empty one, it shares the processors. With whole after it,
# it names no area, as a run of the whole suite does, which runs every area
# the copy has: whole_suite_copy leaves it install alone. Its output, errors
# included, goes to $TMP/<name>.out. $started is its process.
start_suite() {
  local as_from_a_terminal='setpgrp(0, 0); $SIG{INT} = "DEFAULT"; exec @ARGV or die "$!\n"'
  local areas=install
  [ "${4:-}" != whole ] || areas=
  # shellcheck disable=SC2086
  if [ -n "${3:-}" ]; then
    OCNUS_TEST_JOBS=$3 perl -e "$as_from_a_terminal" "$1/test/run.sh" $areas > "$TMP/$2.out" 2>&1 &
  else
    perl -e "$as_from_a_terminal" "$1/test/run.sh" $areas > "$TMP/$2.out" 2>&1 &
  fi
  started=$!
}

# whole_suite_copy: leave the copy last made its install area alone, so that
# a run of it that names no area runs that area's cases, where the empty
# areas would have it refuse to start.
whole_suite_copy() {
  local area
  for area in $AREAS; do
    [ "$area" = install ] || rm -f "$R/test/$area.sh"
  done
}

# end_suite <process> <name>: wait for a run start_suite started, for at most
# sixty seconds, then kill it. Its output is in $out and its exit code in $code.
end_suite() {
  within 600 gone "$1" || { kill -9 -- "-$1"; fail "$2 was still going after sixty seconds"; }
  wait "$1" 2>/dev/null
  code=$?
  out=$(cat "$TMP/$2.out")
}

# within <tenths> <command>...: run the command every tenth of a second until
# it succeeds, for at most <tenths> tenths. Fails if it never does.
within() {
  local n=$1
  shift
  until "$@"; do
    n=$((n - 1))
    [ "$n" -gt 0 ] || return 1
    sleep 0.1
  done
}

# at_least <n> <pattern>: at least <n> files match the pattern.
at_least() {
  local f n=0
  for f in $2; do [ ! -e "$f" ] || n=$((n + 1)); done
  [ "$n" -ge "$1" ]
}

# gone <process>: the process has ended. -<process> is its process group.
gone() { ! kill -0 -- "$1" 2>/dev/null; }

# The folder in the case's HOME where the runs it starts share the processors.
pool() { echo "$HOME/.config/ocnus/test-runs"; }

# With no area named, every area runs, in the runner's own order. When every
# case passes, the run prints only how many did.
case_runner_runs_every_area_by_default() {
  fake_suite
  local area n=0 want=
  for area in $AREAS; do
    echo "case_in_$area() { :; }" > "$R/test/$area.sh"
    n=$((n + 1))
  done
  run_suite
  [ "$code" = 0 ] || fail "exited $code: $out"
  [ "$out" = "$n passed" ] || fail "wrong output when all pass: $out"
  # A case that fails is shown, so failing ones show the order.
  for area in $AREAS; do
    echo "case_in_$area() { fail ran; }" > "$R/test/$area.sh"
    want="${want}FAIL: case_in_$area: ran
"
  done
  run_suite
  [ "$code" = 1 ] || fail "exited $code, not 1: $out"
  [ "$out" = "${want}0 passed, $n failed" ] || fail "wrong output when all fail: $out"
}

# An area is a file in test/, which the runner finds as it starts, so a new
# area needs no change to run.sh: named, its cases run, and with none named,
# they run with every other area's. run.sh is not an area, nor is the folder
# helpers/ or a file in it, nor a file that does not end in .sh.
case_runner_finds_a_new_area_by_its_file() {
  fake_suite
  local area n=0 name
  echo 'case_in_new() { fail ran; }' > "$R/test/new.sh"
  run_suite new
  [ "$code" = 1 ] || fail "exited $code, not 1, with the new area named: $out"
  [ "$out" = "FAIL: case_in_new: ran
0 passed, 1 failed" ] || fail "did not run the new area's case when it was named: $out"
  for area in $AREAS; do
    echo "case_in_$area() { :; }" > "$R/test/$area.sh"
    n=$((n + 1))
  done
  echo 'case_in_notes() { :; }' > "$R/test/notes.md"
  run_suite
  [ "$code" = 1 ] || fail "exited $code, not 1, with no area named: $out"
  [ "$out" = "FAIL: case_in_new: ran
$n passed, 1 failed" ] || fail "did not run the new area's case with every other area's: $out"
  for name in helpers notes; do
    run_suite "$name"
    [ "$code" = 2 ] || fail "took '$name' for an area (exit $code): $out"
    case $out in *"no test area called '$name'"*) ;; *) fail "did not say '$name' is no area: $out" ;; esac
  done
}

# A case is found by its name, so one added to an area's file runs with no
# other line changed, whether its area is named or every area runs. The
# helper added beside it, which it uses, is not run as a case.
case_runner_finds_a_new_case_by_its_name() {
  fake_suite
  local area n=0
  for area in $AREAS; do
    echo "case_in_$area() { :; }" > "$R/test/$area.sh"
    n=$((n + 1))
  done
  cat >> "$R/test/task-start.sh" <<'EOF'
noted() { echo "noted $1"; }
case_added() { noted it; fail "it ran"; }
EOF
  run_suite task-start
  [ "$code" = 1 ] || fail "exited $code, not 1, with its area named: $out"
  [ "$out" = "noted it
FAIL: case_added: it ran
1 passed, 1 failed" ] || fail "did not run the case added, or ran its helper as a case, with its area named: $out"
  run_suite
  [ "$code" = 1 ] || fail "exited $code, not 1, with no area named: $out"
  [ "$out" = "noted it
FAIL: case_added: it ran
$n passed, 1 failed" ] || fail "did not run the case added, or ran its helper as a case, with every area: $out"
}

# The slow case comes first in name order and finishes last. The quick one
# passes, so it is only counted.
case_runner_reports_cases_in_name_order() {
  fake_suite
  cat > "$R/test/install.sh" <<'EOF'
case_1_slow() { sleep 1; fail "it was slow"; }
case_2_quick() { :; }
EOF
  cat > "$R/test/task.sh" <<'EOF'
case_last() { fail "it was last"; }
EOF
  export OCNUS_TEST_JOBS=3
  run_suite install task
  [ "$out" = "FAIL: case_1_slow: it was slow
FAIL: case_last: it was last
1 passed, 2 failed" ] || fail "wrong output: $out"
}

# What a failing case prints stays with that case, and is all shown. The run
# counts cases, not the checks in them that failed.
case_runner_counts_failures_and_exits_non_zero() {
  fake_suite
  cat > "$R/test/install.sh" <<'EOF'
case_good() { :; }
case_bad() { echo "something it printed"; fail "first thing"; fail "second thing"; }
case_after() { :; }
EOF
  run_suite install
  [ "$code" = 1 ] || fail "exited $code, not 1: $out"
  [ "$out" = "something it printed
FAIL: case_bad: first thing
FAIL: case_bad: second thing
2 passed, 1 failed" ] || fail "wrong output: $out"
}

# A case that passes is only counted: nothing it prints is shown.
case_runner_hides_what_a_passing_case_prints() {
  fake_suite
  cat > "$R/test/install.sh" <<'EOF'
case_chatty() { echo "something it printed"; echo "and something on stderr" >&2; }
EOF
  run_suite install
  [ "$code" = 0 ] || fail "exited $code: $out"
  [ "$out" = "1 passed" ] || fail "wrong output: $out"
}

# A check that fails in a pipeline or a subshell adds to a count the case
# never sees. Its FAIL line still makes the case one that failed.
case_runner_counts_a_fail_in_a_subshell() {
  fake_suite
  cat > "$R/test/install.sh" <<'EOF'
case_piped() { printf 'a\nb\n' | while read -r l; do [ "$l" = a ] || fail "line was $l"; done; }
case_sub() { ( fail "in a subshell" ); }
case_fine() { :; }
EOF
  run_suite install
  [ "$code" = 1 ] || fail "exited $code, not 1: $out"
  [ "$out" = "FAIL: case_piped: line was b
FAIL: case_sub: in a subshell
1 passed, 2 failed" ] || fail "wrong output: $out"
}

# Stopped with Ctrl-C, a run says which case it was waiting for, and how many
# had passed and failed before it.
case_runner_says_where_it_was_stopped() {
  fake_suite
  kit_cases a note:one note:two hold:stuck note:four
  start_suite "$R" a 1
  within 600 at_least 1 "$FAKE/held.*" || fail "the case that holds did not start"
  # Time for the run to count the two cases before it.
  sleep 1
  kill -INT -- "-$started" 2>/dev/null
  : > "$FAKE/release"
  end_suite "$started" a
  [ "$code" = 130 ] || fail "exited $code, not 130: $out"
  case $out in
    *"stopped while waiting for case_03_stuck: 2 passed, 0 failed so far"*) ;;
    *) fail "did not say where it stopped: $out" ;;
  esac
}

case_runner_runs_only_the_areas_named() {
  fake_suite
  echo 'case_a() { fail ran; }' > "$R/test/install.sh"
  echo 'case_b() { fail ran; }' > "$R/test/space.sh"
  echo 'case_c() { fail ran; }' > "$R/test/task.sh"
  run_suite task install
  [ "$out" = "FAIL: case_c: ran
FAIL: case_a: ran
0 passed, 2 failed" ] || fail "wrong output: $out"
}

case_runner_refuses_an_unknown_area() {
  fake_suite
  echo 'case_a() { :; }' > "$R/test/install.sh"
  run_suite nope
  [ "$code" = 2 ] || fail "exited $code, not 2: $out"
  case $out in *"no test area called 'nope'"*) ;; *) fail "did not say which area is unknown: $out" ;; esac
  case $out in *passed*) fail "ran cases anyway: $out" ;; esac
}

# An area with no cases, or that does not load, would otherwise run nothing
# and count as passing.
case_runner_refuses_an_area_with_no_cases() {
  fake_suite
  echo 'case_a() { :; }' > "$R/test/install.sh"
  run_suite install task-start
  [ "$code" = 1 ] || fail "exited $code, not 1: $out"
  case $out in *"test/task-start.sh has no cases: no function's name starts with case_"*) ;; *) fail "did not say which area is empty: $out" ;; esac
  case $out in *passed*) fail "ran cases and counted them: $out" ;; esac
}

# A function in an area's file that is not a case, and that no line of test/
# uses but its own definition, is likely a case named without case_, which
# would never run. The run refuses to start, naming the file and the
# function, though a comment names it too, and not the helper a case uses.
# Named as a case, the function runs.
case_runner_refuses_a_function_nothing_uses() {
  fake_suite
  cat > "$R/test/install.sh" <<'EOF'
noted() { : > "$FAKE/ran.$1"; }
case_used() { noted used; }
# forgotten checks something, but its name does not start with case_.
forgotten() { noted it; fail "it ran"; }
EOF
  run_suite install
  [ "$code" = 1 ] || fail "exited $code, not 1: $out"
  [ "$out" = "test/install.sh: forgotten is not a case, since its name does not start with case_, and nothing in test/ uses it" ] ||
    fail "did not name the file and the function nothing uses, and it alone: $out"
  [ ! -e "$FAKE/ran.used" ] || fail "ran a case before refusing"
  cat > "$R/test/install.sh" <<'EOF'
noted() { : > "$FAKE/ran.$1"; }
case_used() { noted used; }
case_forgotten() { noted it; fail "it ran"; }
EOF
  run_suite install
  [ "$code" = 1 ] || fail "exited $code, not 1, with the function named as a case: $out"
  [ "$out" = "FAIL: case_forgotten: it ran
1 passed, 1 failed" ] || fail "did not run the function once it was named as a case: $out"
}

case_runner_refuses_an_area_that_does_not_load() {
  fake_suite
  echo 'case_a() { :; }; return 1' > "$R/test/install.sh"
  run_suite install
  [ "$code" = 1 ] || fail "exited $code, not 1: $out"
  case $out in *"could not load test/install.sh"*) ;; *) fail "did not say which area did not load: $out" ;; esac
  case $out in *passed*) fail "ran cases and counted them: $out" ;; esac
}

# A case that is killed never reports. That must count as a failure, and the
# cases after it must still run: the two that pass are counted.
case_runner_notices_a_case_that_dies() {
  fake_suite
  cat > "$R/test/install.sh" <<'EOF'
case_1_before() { :; }
case_2_dies() { kill -9 $$; }
case_3_after() { :; }
EOF
  run_suite install
  [ "$code" = 1 ] || fail "exited $code, not 1: $out"
  case $out in
    *"FAIL: case_2_dies: did not finish
2 passed, 1 failed") ;;
    *) fail "wrong output: $out" ;;
  esac
}

# What one case exports or changes must not reach the next, even one at a time.
case_runner_keeps_a_case_to_itself() {
  fake_suite
  cat > "$R/test/install.sh" <<'EOF'
case_1_leaks() { export LEAKED=yes; }
case_2_clean() { [ -z "${LEAKED:-}" ] || fail "saw what the case before exported"; }
EOF
  export OCNUS_TEST_JOBS=1
  run_suite install
  [ "$code" = 0 ] || fail "exited $code: $out"
}

case_runner_runs_cases_side_by_side() {
  fake_suite
  meeting_cases
  export OCNUS_TEST_JOBS=2 FAKE_WAITS=50
  run_suite install
  [ "$code" = 0 ] || fail "the two cases did not overlap: $out"
}

# OCNUS_TEST_JOBS=1 is for looking at one case at a time.
case_runner_runs_one_at_a_time_when_asked() {
  fake_suite
  meeting_cases
  export OCNUS_TEST_JOBS=1 FAKE_WAITS=10
  run_suite install
  [ "$code" = 1 ] || fail "exited $code, not 1: $out"
  case $out in
    *"FAIL: case_left: ran alone"*"1 passed, 1 failed") ;;
    *) fail "the two cases overlapped: $out" ;;
  esac
}

case_runner_refuses_a_bad_job_count() {
  fake_suite
  echo 'case_a() { :; }' > "$R/test/install.sh"
  local n
  for n in 0 -1 two 1.5; do
    export OCNUS_TEST_JOBS=$n
    run_suite install
    [ "$code" = 2 ] || fail "accepted OCNUS_TEST_JOBS='$n' (exit $code): $out"
    case $out in *OCNUS_TEST_JOBS*) ;; *) fail "did not name the setting for '$n': $out" ;; esac
  done
}

# A run that cannot write the pool still runs, as if it were alone.
case_runner_runs_alone_when_it_cannot_share() {
  fake_suite
  echo 'case_a() { :; }' > "$R/test/install.sh"
  mkdir -p "$HOME/.config/ocnus"
  echo 'not a folder' > "$(pool)"
  run_suite install
  [ "$code" = 0 ] || fail "exited $code: $out"
  case $out in
    *"could not write to $(pool)"*"1 passed") ;;
    *) fail "did not run, or did not say it cannot share: $out" ;;
  esac
}

# Alone, a run takes every processor: three cases meet on three.
case_runner_runs_one_case_per_processor_alone() {
  stub_getconf 3
  fake_suite
  meeting_cases one two three
  export FAKE_WAITS=50
  run_suite install
  [ "$code" = 0 ] || fail "the three cases did not all run at once: $out"
}

# Two runs that start together on two processors run no more than two cases
# at a time between them, and each finishes cases while the other goes on.
case_runner_shares_the_processors_between_runs() {
  stub_getconf 2
  local name a b
  for name in a b; do
    fake_suite "$TMP/$name"
    kit_cases "$name" busy:one busy:two busy:three busy:four
  done
  start_suite "$TMP/a" a
  a=$started
  start_suite "$TMP/b" b
  b=$started
  # Hold the first cases until both runs are going and the slots are full.
  # A run makes its shared copy before it enters the pool, so once both are
  # in it, neither makes its copy while the other's cases end, and go lets
  # the two runs' cases take turns.
  within 600 at_least 2 "$(pool)/runs/*" || fail "both runs did not start"
  within 600 at_least 2 "$FAKE/live/*" || fail "the first cases did not start"
  : > "$FAKE/go"
  end_suite "$a" a
  [ "$code" = 0 ] || fail "the first run failed: $out"
  end_suite "$b" b
  [ "$code" = 0 ] || fail "the second run failed: $out"
  [ "$(sort -n "$FAKE/most" | tail -n 1)" = 2 ] || fail "more than two cases ran at once: $(tr '\n' ' ' < "$FAKE/most")"
  awk '{ if (!($1 in first)) first[$1] = NR; last[$1] = NR }
       END { exit !(first["a"] < last["b"] && first["b"] < last["a"]) }' "$FAKE/ends" ||
    fail "one run finished all its cases before the other finished one: $(tr '\n' ' ' < "$FAKE/ends")"
  ! at_least 1 "$(pool)/*/*" || fail "the runs left entries in the pool: $(ls "$(pool)"/*)"
}

# A run with OCNUS_TEST_JOBS set runs that many cases at once even while
# another run holds every slot.
case_runner_runs_its_own_number_beside_other_runs() {
  stub_getconf 2
  local h j
  fake_suite "$TMP/h"
  kit_cases h hold:one hold:two
  fake_suite "$TMP/j"
  meeting_cases
  export FAKE_WAITS=50
  start_suite "$TMP/h" h
  h=$started
  within 600 at_least 2 "$FAKE/held.*" || fail "the first run did not hold both slots"
  start_suite "$TMP/j" j 2
  j=$started
  end_suite "$j" j
  [ "$code" = 0 ] || fail "the run with OCNUS_TEST_JOBS=2 did not run two at once: $out"
  : > "$FAKE/release"
  end_suite "$h" h
  [ "$code" = 0 ] || fail "the run holding the slots failed: $out"
}

# A case of a run with OCNUS_TEST_JOBS set takes a processor from the runs
# that share.
case_runner_counts_a_run_of_its_own_number_for_the_others() {
  stub_getconf 2
  local j s
  fake_suite "$TMP/j"
  kit_cases j hold:one
  fake_suite "$TMP/s"
  kit_cases s busy:one busy:two busy:three
  : > "$FAKE/go"
  start_suite "$TMP/j" j 1
  j=$started
  within 600 at_least 1 "$FAKE/held.*" || fail "the run with OCNUS_TEST_JOBS=1 did not start"
  start_suite "$TMP/s" s
  s=$started
  end_suite "$s" s
  [ "$code" = 0 ] || fail "the run that shares failed: $out"
  [ "$(sort -n "$FAKE/most" | tail -n 1)" = 1 ] || fail "the run that shares ran more than one at once: $(tr '\n' ' ' < "$FAKE/most")"
  : > "$FAKE/release"
  end_suite "$j" j
  [ "$code" = 0 ] || fail "the run with OCNUS_TEST_JOBS=1 failed: $out"
}

# stop_a_run_holding_the_slots <signal> <group|main>: on two processors, start
# run a, whose first two cases hold both slots and whose last two leave notes,
# and run b, whose two cases meet. Then send the signal to a's process group,
# as Ctrl-C or kill -9 in a terminal does, or to its main process alone. $a and
# $b are the two runs.
stop_a_run_holding_the_slots() {
  local target
  stub_getconf 2
  fake_suite "$TMP/a"
  kit_cases a hold:one hold:two note:three note:four
  fake_suite "$TMP/b"
  meeting_cases
  export FAKE_WAITS=50
  start_suite "$TMP/a" a
  a=$started
  within 600 at_least 2 "$FAKE/held.*" || fail "the first run did not hold both slots"
  start_suite "$TMP/b" b
  b=$started
  within 600 at_least 2 "$(pool)/runs/*" || fail "the second run did not start"
  target=$a
  [ "$2" = main ] || target=-$a
  { kill "-$1" -- "$target"; wait "$a"; } 2>/dev/null
}

# Remove the folders the stopped run left behind, once all of it has ended.
remove_what_the_stopped_run_left() {
  local note d
  for note in "$FAKE"/held.*; do
    [ ! -e "$note" ] || while read -r d; do
      case $d in /*) rm -rf "$d" ;; esac
    done < "$note"
  done
}

# The cases the stopped run had going run to their end, and keep their slots
# till then. Then the other run gets both, and none of the stopped run's other
# cases starts. Once they have ended, the folders of both runs are gone from
# TMPDIR, the stopped run's with those of the cases it had going.
the_slots_come_back_when_its_cases_end() {
  local f
  : > "$FAKE/release"
  end_suite "$b" b
  [ "$code" = 0 ] || fail "the second run did not get both slots: $out"
  within 600 gone "-$a" || { kill -9 -- "-$a" 2>/dev/null; fail "the stopped run's workers did not end"; }
  for f in "$FAKE"/ran.*; do
    [ ! -e "$f" ] || fail "the stopped run started ${f##*.}"
  done
  within 600 tmpdir_is_empty ||
    fail "sixty seconds after the stopped run's cases ended, TMPDIR still held: $(ls -A "$TMPDIR")"
  remove_what_the_stopped_run_left
}

# kill -9 on the whole run kills the cases it had going, so the other run
# takes their slots at once.
case_runner_takes_the_slots_of_a_run_killed_with_kill_9() {
  local a b
  stop_a_run_holding_the_slots KILL group
  end_suite "$b" b
  [ "$code" = 0 ] || fail "the second run did not get both slots: $out"
  remove_what_the_stopped_run_left
}

case_runner_takes_the_slots_of_a_run_stopped_with_ctrl_c() {
  local a b
  stop_a_run_holding_the_slots INT group
  the_slots_come_back_when_its_cases_end
}

# TERM on the whole run, as a shell that times a command out sends it, ends
# the cases it had going before they can remove their folders.
case_runner_takes_the_slots_of_a_run_stopped_with_term() {
  local a b
  stop_a_run_holding_the_slots TERM group
  the_slots_come_back_when_its_cases_end
}

case_runner_starts_no_cases_for_a_run_that_was_killed() {
  local a b
  stop_a_run_holding_the_slots KILL main
  the_slots_come_back_when_its_cases_end
}

# --- the folders a run leaves -------------------------------------------------

# Whether the TMPDIR the copies share holds nothing.
tmpdir_is_empty() { [ -z "$(ls -A "$TMPDIR" 2>/dev/null)" ]; }

# no_folder_left <what>: the folder each case of the copies noted in
# $FAKE/ran.* is gone, and the TMPDIR they share holds nothing. A case's
# folder found left is named, then removed, so that a case here that fails
# leaks nothing itself, wherever the copy made the folder.
no_folder_left() {
  local note d
  for note in "$FAKE"/ran.*; do
    [ -f "$note" ] || continue
    IFS= read -r d < "$note" || continue
    case $d in /*) ;; *) continue ;; esac
    case ${d##*/} in tmp.* | case.*) ;; *) continue ;; esac
    [ -e "$d" ] || continue
    fail "$1 left the folder of ${note##*.}: $d, holding: $(ls -A "$d" | tr '\n' ' ')"
    rm -rf "$d"
  done
  tmpdir_is_empty || fail "$1 left this in TMPDIR: $(ls -A "$TMPDIR" | tr '\n' ' ')"
}

# A run that ends by itself, with a case that passes and one that fails, makes
# each case's folder inside a folder of its own in TMPDIR, and leaves none of
# them there.
case_runner_leaves_no_folder_when_it_ends() {
  local c d
  fake_suite
  kit_cases r note:good bad:bad
  run_suite install
  [ "$code" = 1 ] || fail "exited $code, not 1: $out"
  [ "$out" = "FAIL: case_02_bad: it failed
1 passed, 1 failed" ] || fail "wrong output: $out"
  for c in case_01_good case_02_bad; do
    d=
    [ ! -f "$FAKE/ran.r.$c" ] || IFS= read -r d < "$FAKE/ran.r.$c"
    case $d in
      "$TMPDIR"/ocnus-test-run.*/case.*) ;;
      *) fail "$c's folder was not in a folder of its run's own in TMPDIR: '$d'" ;;
    esac
  done
  no_folder_left "a run that ended by itself"
}

# A case killed part-way, as one is by kill -9, never removes its folder
# itself: the run's folder takes it.
case_runner_leaves_no_folder_of_a_case_that_dies() {
  fake_suite
  kit_cases r note:before dies:dies note:after
  run_suite install
  [ "$code" = 1 ] || fail "exited $code, not 1: $out"
  case $out in
    *"FAIL: case_02_dies: did not finish
2 passed, 1 failed") ;;
    *) fail "wrong output: $out" ;;
  esac
  [ -s "$FAKE/ran.r.case_02_dies" ] || fail "the case that dies did not note its folder"
  no_folder_left "a run with a case that died"
}

# A process a case leaves going can write into the case's folder after the
# case has removed it, or while it does, which leaves the folder behind: the
# run's folder takes it.
case_runner_leaves_no_folder_a_lingering_process_writes() {
  fake_suite
  kit_cases r lingers:lingers late:late
  export OCNUS_TEST_JOBS=1
  run_suite install
  [ "$code" = 0 ] || fail "exited $code: $out"
  [ -e "$FAKE/wrote" ] || fail "the process the case left going did not write"
  no_folder_left "a run whose case left a process writing into its folder"
}

# run_folders <pid>: whether a folder of the run <pid>, or of any run for *,
# is in the TMPDIR the copies share.
run_folders() { at_least 1 "$TMPDIR/ocnus-test-run.$1.*"; }
no_run_folders() { ! run_folders '*'; }

# A run killed with kill -9 removes nothing, so a run that starts removes the
# folder of a run whose process has gone and none of whose cases holds a slot.
# It leaves the folder of a run killed while one of its cases still holds a
# slot, which the last of those cases removes as it ends, that of a run going,
# and a folder no test run made.
case_runner_removes_the_folders_of_a_run_killed_with_kill_9() {
  local a k h pid
  fake_suite "$TMP/a"
  kit_cases a hold:one
  start_suite "$TMP/a" a 1
  a=$started
  fake_suite "$TMP/k"
  kit_cases k hold:one
  start_suite "$TMP/k" k 1
  k=$started
  fake_suite "$TMP/h"
  kit_cases h hold:one
  start_suite "$TMP/h" h 1
  h=$started
  within 600 at_least 3 "$FAKE/held.*" || fail "the three runs did not each start their case"
  mkdir "$TMPDIR/tmp.someone"
  echo notes > "$TMPDIR/tmp.someone/notes"
  { kill -KILL -- "-$a"; wait "$a"; kill -KILL -- "$k"; wait "$k"; } 2>/dev/null
  for pid in "$a" "$k" "$h"; do
    run_folders "$pid" || fail "no folder of run $pid was there before the next run started"
  done
  fake_suite "$TMP/n"
  kit_cases n note:one
  export OCNUS_TEST_JOBS=1
  run_suite install
  [ "$code" = 0 ] || fail "the next run failed: $out"
  ! run_folders "$a" || fail "the next run left the folder of the run killed with kill -9"
  run_folders "$k" || fail "the next run removed the folder of a run killed while one of its cases held a slot"
  run_folders "$h" || fail "the next run removed the folder of a run going"
  [ "$(cat "$TMPDIR/tmp.someone/notes" 2>/dev/null)" = notes ] || fail "the next run removed a folder no test run made"
  : > "$FAKE/release"
  end_suite "$h" h
  [ "$code" = 0 ] || fail "the run going failed: $out"
  within 600 gone "-$k" || { kill -9 -- "-$k" 2>/dev/null; fail "the case of the run killed did not end"; }
  within 600 no_run_folders ||
    fail "sixty seconds after the last case ended, TMPDIR still held: $(ls -A "$TMPDIR" | tr '\n' ' ')"
}

# A run that cannot write to the pool holds no slots, so which of its cases
# are going is read from its folder. Stopped with Ctrl-C, such a run leaves
# its folder while a case it had going runs on, and so does a run killed on
# its main process alone, and a run that starts meanwhile removes neither.
# Each folder goes once the last of its run's cases ends.
case_runner_keeps_the_folder_of_a_case_going_when_it_cannot_share() {
  local a k note d
  mkdir -p "$HOME/.config/ocnus"
  echo 'not a folder' > "$(pool)"
  fake_suite "$TMP/a"
  kit_cases a hold:one note:two
  start_suite "$TMP/a" a 1
  a=$started
  fake_suite "$TMP/k"
  kit_cases k hold:one
  start_suite "$TMP/k" k 1
  k=$started
  within 600 at_least 2 "$FAKE/held.*" || fail "the two runs did not each start their case"
  { kill -INT -- "-$a"; wait "$a"; kill -KILL -- "$k"; wait "$k"; } 2>/dev/null
  fake_suite "$TMP/n"
  kit_cases n note:one
  export OCNUS_TEST_JOBS=1
  run_suite install
  [ "$code" = 0 ] || fail "the next run failed: $out"
  for note in "$FAKE"/held.*; do
    d=
    [ ! -f "$note" ] || IFS= read -r d < "$note"
    [ -n "$d" ] && [ -d "$d/bin" ] || fail "the folder of ${note##*.}, a case still going, was removed: '$d'"
  done
  : > "$FAKE/release"
  within 600 gone "-$a" || { kill -9 -- "-$a" 2>/dev/null; fail "the case of the run stopped with Ctrl-C did not end"; }
  within 600 gone "-$k" || { kill -9 -- "-$k" 2>/dev/null; fail "the case of the run killed did not end"; }
  [ ! -e "$FAKE/ran.a.case_02_two" ] || fail "the run stopped with Ctrl-C started another case"
  within 600 tmpdir_is_empty ||
    fail "sixty seconds after the last case ended, TMPDIR still held: $(ls -A "$TMPDIR" | tr '\n' ' ')"
}

# --- one test run at a time -------------------------------------------------

# Whether the run named $1 has said it is waiting its turn, with $2 runs ahead
# of it.
says_it_waits() {
  local ahead="$2 are"
  [ "$2" != 1 ] || ahead="1 is"
  grep -q "^waiting for its turn: test runs on this machine go one at a time, and $ahead ahead of this one$" "$TMP/$1.out" 2>/dev/null
}

# On two processors, start run a, whose one case holds its slot until
# $FAKE/release is there. $a is the run.
a_run_holds_a_slot() {
  stub_getconf 2
  fake_suite "$TMP/a"
  kit_cases a hold:one
  start_suite "$TMP/a" a
  a=$started
  within 600 at_least 1 "$FAKE/held.*" || fail "the first run did not start its case"
}

# Set to one at a time with the case's own ocnus, as the human sets it,
# runs that start while another is going start no case, and say they are
# waiting and how many runs are ahead. Once it ends, the next has both
# processors, and runs every case before the one after it starts one.
case_runner_runs_one_at_a_time_in_the_order_they_started() {
  local a b c
  "$E" tests queue >/dev/null || fail "ocnus tests queue exited non-zero"
  a_run_holds_a_slot
  fake_suite "$TMP/b"
  kit_cases b busy:one busy:two busy:three
  fake_suite "$TMP/c"
  kit_cases c busy:one busy:two
  start_suite "$TMP/b" b
  b=$started
  within 600 says_it_waits b 1 || fail "the second run did not say one run is ahead of it: $(cat "$TMP/b.out")"
  start_suite "$TMP/c" c
  c=$started
  within 600 says_it_waits c 2 || fail "the third run did not say two runs are ahead of it: $(cat "$TMP/c.out")"
  # A run that shares would have taken the free slot by now.
  sleep 1
  ! at_least 1 "$FAKE/live/*" || fail "a run started a case while the first was going: $(ls "$FAKE/live")"
  : > "$FAKE/release"
  end_suite "$a" a
  [ "$code" = 0 ] || fail "the first run failed: $out"
  # The second run's first cases take both slots, and are held there until
  # the third run has said that one run is ahead of it now.
  within 600 at_least 2 "$FAKE/live/*" || fail "the second run did not take both slots: $(ls "$FAKE/live")"
  within 600 says_it_waits c 1 || fail "the third run did not say when one run was ahead of it: $(cat "$TMP/c.out")"
  : > "$FAKE/go"
  end_suite "$b" b
  [ "$code" = 0 ] || fail "the second run failed: $out"
  end_suite "$c" c
  [ "$code" = 0 ] || fail "the third run failed: $out"
  [ "$(sort -n "$FAKE/most" | tail -n 1)" = 2 ] || fail "not two cases at once, as two processors take: $(tr '\n' ' ' < "$FAKE/most")"
  awk '$2 == "b" { lastb = NR } $1 == "start" && $2 == "c" && !firstc { firstc = NR }
       END { exit !(lastb && firstc && lastb < firstc) }' "$FAKE/order" ||
    fail "the third run started a case before the second had run all of its: $(tr '\n' ' ' < "$FAKE/order")"
  ! at_least 1 "$(pool)/*/*" || fail "the runs left entries in the pool: $(ls "$(pool)"/*)"
}

# A run with OCNUS_TEST_JOBS set waits its turn too, when they go one at a
# time, though it would otherwise start at once.
case_runner_waits_its_turn_with_its_own_number() {
  local a j
  "$E" tests queue >/dev/null || fail "ocnus tests queue exited non-zero"
  a_run_holds_a_slot
  fake_suite "$TMP/j"
  kit_cases j note:one note:two
  start_suite "$TMP/j" j 2
  j=$started
  within 600 says_it_waits j 1 || fail "the run with OCNUS_TEST_JOBS=2 did not say it is waiting: $(cat "$TMP/j.out")"
  sleep 1
  ! at_least 1 "$FAKE/ran.*" || fail "the run with OCNUS_TEST_JOBS=2 started a case while the first was going"
  : > "$FAKE/release"
  end_suite "$a" a
  [ "$code" = 0 ] || fail "the first run failed: $out"
  end_suite "$j" j
  [ "$code" = 0 ] || fail "the run with OCNUS_TEST_JOBS=2 failed: $out"
  at_least 2 "$FAKE/ran.j.*" || fail "the run with OCNUS_TEST_JOBS=2 did not run its cases"
}

# stop_the_run_ahead <signal>: one at a time, run b waits behind run a, whose
# one case holds one of two slots. Then the signal goes to a's process group,
# as Ctrl-C or kill -9 in its terminal sends it. $a and $b are the two runs.
stop_the_run_ahead() {
  "$E" tests queue >/dev/null || fail "ocnus tests queue exited non-zero"
  a_run_holds_a_slot
  fake_suite "$TMP/b"
  kit_cases b note:one note:two
  start_suite "$TMP/b" b
  b=$started
  within 600 says_it_waits b 1 || fail "the second run did not say it is waiting: $(cat "$TMP/b.out")"
  { kill "-$1" -- "-$a"; wait "$a"; } 2>/dev/null
}

# kill -9 leaves the run's entry in the pool, which the run waiting finds
# has no process, so it starts.
case_runner_starts_the_next_run_once_the_one_ahead_is_killed() {
  local a b
  stop_the_run_ahead KILL
  end_suite "$b" b
  [ "$code" = 0 ] || fail "the run waiting did not start once the one ahead was killed: $out"
  at_least 2 "$FAKE/ran.b.*" || fail "the run waiting did not run its cases"
  remove_what_the_stopped_run_left
}

# After Ctrl-C the case the run had going holds its slot to its end, and the
# run waiting starts beside it, in the other slot.
case_runner_starts_the_next_run_once_the_one_ahead_is_stopped_with_ctrl_c() {
  local a b
  stop_the_run_ahead INT
  end_suite "$b" b
  [ "$code" = 0 ] || fail "the run waiting did not start once the one ahead was stopped: $out"
  at_least 2 "$FAKE/ran.b.*" || fail "the run waiting did not run its cases"
  : > "$FAKE/release"
  within 600 gone "-$a" || { kill -9 -- "-$a" 2>/dev/null; fail "the stopped run's case did not end"; }
  remove_what_the_stopped_run_left
}

# Set back to share, a run that starts while another is going runs beside
# it, and so does one when "tests" is anything but queue.
case_runner_shares_unless_set_to_queue() {
  local a b
  "$E" tests queue >/dev/null || fail "ocnus tests queue exited non-zero"
  "$E" tests share >/dev/null || fail "ocnus tests share exited non-zero"
  a_run_holds_a_slot
  fake_suite "$TMP/b"
  kit_cases b note:one
  start_suite "$TMP/b" b
  end_suite "$started" b
  [ "$code" = 0 ] || fail "set back to share, the run did not run beside the one going: $out"
  case $out in *waiting*) fail "set back to share, the run waited: $out" ;; esac
  printf '%s\n' '{"tests":"Queue"}' > "$HOME/.config/ocnus/settings.json"
  start_suite "$TMP/b" b
  end_suite "$started" b
  [ "$code" = 0 ] || fail "with \"tests\": \"Queue\", the run did not run beside the one going: $out"
  case $out in *waiting*) fail "with \"tests\": \"Queue\", the run waited: $out" ;; esac
  : > "$FAKE/release"
  end_suite "$a" a
  [ "$code" = 0 ] || fail "the run holding a slot failed: $out"
}

# --- the fast track ----------------------------------------------------------

# Whether the run named $1 has said it is on the fast track, as the card $2.
says_it_is_fast() {
  grep -q "^on the fast track: $2 is on it, so this run skips the queue of test runs and starts at once$" \
    "$TMP/$1.out" 2>/dev/null
}

# The task's folder of the card $1, in the case's space demo, where a run
# on the fast track is started from a worktree of ocnus.
task_checkout() { printf '%s' "$P/demo/tasks/$1/ocnus"; }

# One at a time, with LAB-548 on the fast track, a run started in its task
# that names an area starts its cases while run a has its turn and holds its
# slot, and says it is on the fast track, never that it waits. Run a carries
# on, its one case run once, and run b, which was waiting before it started,
# still has one run ahead of it, and runs once a has ended.
case_runner_starts_a_fast_track_run_at_once() {
  local a b f
  "$E" tests queue >/dev/null || fail "ocnus tests queue exited non-zero"
  "$E" tests fast lab-548 on >/dev/null || fail "ocnus tests fast lab-548 on exited non-zero"
  a_run_holds_a_slot
  fake_suite "$TMP/b"
  kit_cases b note:one
  start_suite "$TMP/b" b
  b=$started
  within 600 says_it_waits b 1 || fail "the second run did not say it is waiting: $(cat "$TMP/b.out")"
  fake_suite "$(task_checkout lab-548-fix)"
  kit_cases f note:one note:two
  start_suite "$(task_checkout lab-548-fix)" f
  f=$started
  end_suite "$f" f
  [ "$code" = 0 ] || fail "the run on the fast track failed: $out"
  at_least 2 "$FAKE/ran.f.*" || fail "the run on the fast track did not run its cases while run a had its turn"
  says_it_is_fast f LAB-548 || fail "the run on the fast track did not say it is on it: $out"
  case $out in *waiting*) fail "the run on the fast track said it was waiting: $out" ;; esac
  kill -0 "$a" 2>/dev/null || fail "run a, which had its turn, ended while the run on the fast track went"
  [ ! -e "$FAKE/ran.b.case_01_one" ] || fail "run b started a case before run a, which had its turn, had ended"
  ! grep -q 'are ahead of this one' "$TMP/b.out" || fail "run b came to have more than one run ahead of it: $(cat "$TMP/b.out")"
  : > "$FAKE/release"
  end_suite "$a" a
  [ "$code" = 0 ] || fail "run a failed: $out"
  [ "$out" = "1 passed" ] || fail "run a did not run its one case once, and pass: $out"
  end_suite "$b" b
  [ "$code" = 0 ] || fail "run b failed: $out"
  at_least 1 "$FAKE/ran.b.*" || fail "run b did not run its case once run a had ended"
}

# One at a time, with LAB-548 on the fast track, a run of the whole suite in
# its task, which names no area, waits its turn, and so does a run that names
# an area in the task of lab-9, which is not on it.
case_runner_keeps_whole_suites_and_other_cards_in_the_queue() {
  local a w o
  "$E" tests queue >/dev/null || fail "ocnus tests queue exited non-zero"
  "$E" tests fast LAB-548 on >/dev/null || fail "ocnus tests fast LAB-548 on exited non-zero"
  a_run_holds_a_slot
  fake_suite "$(task_checkout lab-548-fix)"
  whole_suite_copy
  kit_cases w note:one
  start_suite "$(task_checkout lab-548-fix)" w '' whole
  w=$started
  within 600 says_it_waits w 1 || fail "the whole suite of LAB-548 did not say it is waiting: $(cat "$TMP/w.out")"
  fake_suite "$(task_checkout lab-9-other)"
  kit_cases o note:one
  start_suite "$(task_checkout lab-9-other)" o
  o=$started
  within 600 says_it_waits o 2 || fail "the run of lab-9 did not say it is waiting: $(cat "$TMP/o.out")"
  sleep 1
  ! at_least 1 "$FAKE/ran.*" || fail "a run started a case while run a had its turn: $(ls "$FAKE")"
  ! grep -q 'fast track' "$TMP/w.out" "$TMP/o.out" || fail "a run said it is on the fast track: $(cat "$TMP/w.out" "$TMP/o.out")"
  : > "$FAKE/release"
  end_suite "$a" a
  [ "$code" = 0 ] || fail "run a failed: $out"
  end_suite "$w" w
  [ "$code" = 0 ] || fail "the whole suite of LAB-548 failed: $out"
  end_suite "$o" o
  [ "$code" = 0 ] || fail "the run of lab-9 failed: $out"
  at_least 2 "$FAKE/ran.*" || fail "the runs that waited did not run their cases"
}

# With share, a card on the fast track changes nothing: its run runs beside
# run a, as any run does, and says nothing of the fast track or of waiting.
case_runner_fast_track_changes_nothing_when_runs_share() {
  local a
  "$E" tests fast LAB-548 on >/dev/null || fail "ocnus tests fast LAB-548 on exited non-zero"
  a_run_holds_a_slot
  fake_suite "$(task_checkout lab-548-fix)"
  kit_cases f note:one
  start_suite "$(task_checkout lab-548-fix)" f
  end_suite "$started" f
  [ "$code" = 0 ] || fail "with share, the run of LAB-548 did not run beside the one going: $out"
  case $out in *'fast track'* | *waiting*) fail "with share, the run of LAB-548 spoke of the fast track or of waiting: $out" ;; esac
  ! at_least 1 "$(pool)/runs/*.fast" || fail "with share, the run of LAB-548 left a fast entry in the pool"
  : > "$FAKE/release"
  end_suite "$a" a
  [ "$code" = 0 ] || fail "run a failed: $out"
}

# `ocnus tests ls` lists the runs of run.sh going, each started in a folder
# of the case's own and named by it: one at a time, the run holding a slot
# has its turn, and the one behind it waits, holding none. Once the first has
# ended, the one that waited has its turn, unmarked, and holds its slot.
case_runner_lists_the_runs_going() {
  local a b out
  "$E" tests queue >/dev/null || fail "ocnus tests queue exited non-zero"
  mkdir -p "$TMP/a" "$TMP/b"
  cd "$TMP/a" || return
  a_run_holds_a_slot
  cd "$TMP/b" || return
  fake_suite "$TMP/b"
  kit_cases b busy:one
  start_suite "$TMP/b" b
  b=$started
  cd "$TMP" || return
  within 600 says_it_waits b 1 || fail "the second run did not say it is waiting: $(cat "$TMP/b.out")"
  out=$("$E" tests ls --json 2>&1) || fail "tests ls --json exited non-zero: $out"
  jq -e --argjson a "$a" --argjson b "$b" '.tests == "queue" and .cpus == 2 and
    (.runs | map([.name, .pid, .state, .doing, .mark, .slots, .holds])) == [
      ["a", $a, "turn", "its turn", null, 1, "1/2"],
      ["b", $b, "wait", "waiting", null, 0, "0/2"]]' <<< "$out" >/dev/null ||
    fail "tests ls --json did not list the run having its turn, then the one waiting: $out"
  out=$("$E" tests ls 2>&1) || fail "tests ls exited non-zero: $out"
  grep -qE '^  a +its turn +[0-9][0-9dhms ]* ago +1/2 processors$' <<<"$out" ||
    fail "tests ls did not say the first run has its turn: $out"
  grep -qE '^  b +waiting +[0-9][0-9dhms ]* ago +0/2 processors$' <<<"$out" ||
    fail "tests ls did not say the second run is waiting: $out"
  : > "$FAKE/release"
  end_suite "$a" a
  [ "$code" = 0 ] || fail "the first run failed: $out"
  within 600 at_least 1 "$FAKE/live/*" || fail "the second run did not start its case once the first ended"
  out=$("$E" tests ls --json 2>&1) || fail "tests ls --json exited non-zero: $out"
  jq -e --argjson b "$b" '(.runs | map([.name, .pid, .state, .doing, .mark, .slots, .holds])) == [
      ["b", $b, "turn", "its turn", null, 1, "1/2"]]' <<< "$out" >/dev/null ||
    fail "once the first run ended, tests ls --json did not say the run that waited has its turn: $out"
  : > "$FAKE/go"
  end_suite "$b" b
  [ "$code" = 0 ] || fail "the second run failed: $out"
}

# --- each case's times --------------------------------------------------------

# What a run printed, with the pid in what the shell says of a case it killed
# made the same each time.
same_pids() { printf '%s\n' "$1" | sed -E 's/: *[0-9]+ Killed/: PID Killed/'; }

# Asked to, a run writes a line for each case to the file named: its wall,
# user and sys times in seconds, whether it passed, its area and its name, in
# the order of their names, not the order they are defined in or the order
# they end. Otherwise it prints what it prints when it is not asked.
case_runner_writes_each_case_times_when_asked() {
  fake_suite
  cat > "$R/test/install.sh" <<'EOF'
case_3_dies() { kill -9 $$; }
case_1_slow() { sleep 1; }
case_2_bad() { fail "it failed"; }
EOF
  echo 'case_last() { :; }' > "$R/test/task.sh"
  export OCNUS_TEST_JOBS=4
  run_suite install task
  local plain=$out plain_code=$code times=$TMP/times w u s rest
  local re='^[0-9]+\.[0-9]+ [0-9]+\.[0-9]+ [0-9]+\.[0-9]+$'
  case $plain in *Killed*) ;; *) fail "the shell did not say the case was killed, without the setting: $plain" ;; esac
  # A file there already is emptied, not added to.
  echo 'an old line' > "$times"
  export OCNUS_TEST_TIMES=$times
  run_suite install task
  [ "$code" = "$plain_code" ] || fail "exited $code with the setting, and $plain_code without"
  [ "$(same_pids "$out")" = "$(same_pids "$plain")" ] ||
    fail "printed other than it does without the setting:
--- with it
$out
--- without it
$plain"
  [ "$(cut -d ' ' -f 4- "$times")" = "passed install case_1_slow
failed install case_2_bad
failed install case_3_dies
passed task case_last" ] || fail "not a line per case, in the order of their names: $(cat "$times")"
  while read -r w u s rest; do
    [[ "$w $u $s" =~ $re ]] || fail "the times are not three numbers of seconds: $w $u $s $rest"
  done < "$times"
  read -r w rest < "$times"
  [ "${w%%.*}" -ge 1 ] 2>/dev/null || fail "the case that sleeps a second took less: $w"
}

# A file the run cannot write is refused before any case runs, as a bad
# OCNUS_TEST_JOBS is.
case_runner_refuses_a_times_file_it_cannot_write() {
  fake_suite
  echo 'case_a() { : > "$FAKE/ran"; }' > "$R/test/install.sh"
  export OCNUS_TEST_TIMES=$TMP/nowhere/times
  run_suite install
  [ "$code" = 2 ] || fail "exited $code, not 2: $out"
  case $out in *OCNUS_TEST_TIMES*) ;; *) fail "did not name the setting: $out" ;; esac
  case $out in *passed*) fail "ran cases anyway: $out" ;; esac
  [ ! -e "$FAKE/ran" ] || fail "the case ran"
}

# --- a shard of the cases -----------------------------------------------------

# Seven cases in two areas, each noting $FAKE/ran.<its name>, of which
# case_e fails, and every one fails if it sees OCNUS_TEST_SHARD, which no
# case, nor any run a case starts, may see.
shard_cases() {
  local c
  for c in a b c d; do
    echo "case_$c() { : > \"\$FAKE/ran.case_$c\"; [ -z \"\${OCNUS_TEST_SHARD:-}\" ] || fail 'saw the shard'; }"
  done > "$R/test/install.sh"
  echo 'case_e() { : > "$FAKE/ran.case_e"; fail "it failed"; }' >> "$R/test/install.sh"
  for c in f g; do
    echo "case_$c() { : > \"\$FAKE/ran.case_$c\"; [ -z \"\${OCNUS_TEST_SHARD:-}\" ] || fail 'saw the shard'; }"
  done > "$R/test/task.sh"
}

# The cases a run ran, from their notes, on one line, in the order of their
# names, and the notes taken away for the next run.
shard_ran() {
  local f ran=
  for f in "$FAKE"/ran.*; do
    [ -e "$f" ] || continue
    ran="$ran${ran:+ }${f##*/ran.}"
    rm -f "$f"
  done
  echo "$ran"
}

# OCNUS_TEST_SHARD=<i>/<n> runs the i-th of n shards. With no stored list
# of case times, as here, every case weighs the same, so the cases of a whole
# run, numbered in its order, are dealt out to the shards in turn. So each
# case is in exactly one shard, the n shards together run every case once,
# and each shard counts only its own cases, and shows only its own that
# fail.
case_runner_runs_only_its_own_shard() {
  fake_suite
  shard_cases
  export OCNUS_TEST_JOBS=4
  local i want all=
  for i in 1 2 3; do
    export OCNUS_TEST_SHARD=$i/3
    run_suite install task
    case $i in
      1) want='case_a case_d case_g'
        [ "$code" = 0 ] && [ "$out" = '3 passed' ] || fail "shard 1/3 did not pass its 3 cases (exit $code): $out" ;;
      2) want='case_b case_e'
        [ "$code" = 1 ] && [ "$out" = 'FAIL: case_e: it failed
1 passed, 1 failed' ] || fail "shard 2/3 did not count its 2 cases, one failing (exit $code): $out" ;;
      3) want='case_c case_f'
        [ "$code" = 0 ] && [ "$out" = '2 passed' ] || fail "shard 3/3 did not pass its 2 cases (exit $code): $out" ;;
    esac
    local ran; ran=$(shard_ran)
    [ "$ran" = "$want" ] || fail "shard $i/3 ran '$ran', not '$want'"
    all="$all $ran"
  done
  [ "$(tr ' ' '\n' <<<"$all" | sed '/^$/d' | sort | tr '\n' ' ')" = 'case_a case_b case_c case_d case_e case_f case_g ' ] ||
    fail "the three shards together did not run each case once:$all"
  # One shard of one is the whole run, and more shards than cases leaves
  # some with nothing to run, which pass.
  export OCNUS_TEST_SHARD=1/1
  run_suite install task
  [ "$code" = 1 ] && [ "$out" = 'FAIL: case_e: it failed
6 passed, 1 failed' ] || fail "shard 1/1 was not the whole run (exit $code): $out"
  [ "$(shard_ran)" = 'case_a case_b case_c case_d case_e case_f case_g' ] || fail "shard 1/1 did not run every case"
  export OCNUS_TEST_SHARD=9/9
  run_suite install task
  [ "$code" = 0 ] && [ "$out" = '0 passed' ] || fail "shard 9/9 of 7 cases did not run none (exit $code): $out"
  [ -z "$(shard_ran)" ] || fail "shard 9/9 of 7 cases ran a case"
}

# The total of the times in $R/test/case-times of the cases named, in
# milliseconds.
shard_total() {
  local c total=0 ms
  for c in "$@"; do
    ms=$(awk -v c="$c" '$3 == c { printf "%d", $1 * 1000 + 0.5 }' "$R/test/case-times")
    total=$((total + ${ms:-0}))
  done
  echo "$total"
}

# How many cases a run counted, from its last line: those that passed and
# those that failed.
shard_count() {
  local last
  last=$(tail -n 1 <<<"$out")
  case $last in
    *' passed, '*' failed') echo $((${last%% passed*} + $(sed 's/.*passed, \([0-9]*\) failed/\1/' <<<"$last"))) ;;
    *' passed') echo "${last%% passed}" ;;
    *) echo "?" ;;
  esac
}

# With a stored list of case times, test/case-times, the cases are split
# among the shards by their times: slowest first, each to the shard with the
# least time so far, the lowest of those that tie. Here case_a alone takes
# as long as any two shards' others, so it has a shard to itself, which the
# split with no list, every third case, would not give it. Each shard shows
# its cases in the run's order, and no two shards' totals differ by more than
# the longest case.
case_runner_splits_its_shards_by_case_time() {
  fake_suite
  shard_cases
  printf '%s\n' '9.0 install case_a' '1.0 install case_b' '1.0 install case_c' '4.0 install case_d' \
    '5.0 install case_e' '3.0 task case_f' '2.0 task case_g' > "$R/test/case-times"
  export OCNUS_TEST_JOBS=4 OCNUS_TEST_TIMES=$TMP/times
  local i want ran order totals= lo= hi=
  for i in 1 2 3; do
    export OCNUS_TEST_SHARD=$i/3
    run_suite install task
    case $i in
      1) want='case_a' ;;
      2) want='case_b case_e case_g' ;;
      3) want='case_c case_d case_f' ;;
    esac
    ran=$(shard_ran)
    [ "$ran" = "$want" ] || fail "shard $i/3 ran '$ran', not '$want'"
    order=$(awk '{ print $6 }' "$TMP/times" | tr '\n' ' ')
    [ "$order" = "$want " ] || fail "shard $i/3 did not count its cases in the run's order: $order"
    totals="$totals $(shard_total $ran)"
  done
  for i in $totals; do
    [ -n "$lo" ] && [ "$lo" -le "$i" ] || lo=$i
    [ -n "$hi" ] && [ "$hi" -ge "$i" ] || hi=$i
  done
  [ $((hi - lo)) -le 9000 ] || fail "the shards' totals,$totals, differ by more than the longest case"
}

# A case with no time in the list, such as a new one, weighs the median of
# the times the list has for the run's cases, and a line that is not a time,
# or for a case the run does not have, counts for nothing. Still each case
# runs in exactly one shard, and the shards' counts add up to the whole
# run's.
case_runner_gives_a_case_with_no_time_a_shard() {
  fake_suite
  shard_cases
  printf '%s\n' '9.0 install case_a' '1.0 install case_b' '1.0 install case_c' '4.0 install case_d' \
    '50.0 install case_gone' '3.0 task case_f' '- task case_g' > "$R/test/case-times"
  export OCNUS_TEST_JOBS=4
  local i want ran all= count=0
  for i in 1 2 3; do
    export OCNUS_TEST_SHARD=$i/3
    run_suite install task
    # The median of 1, 1, 3, 4 and 9 is 3, which case_e and case_g weigh.
    case $i in
      1) want='case_a' ;;
      2) want='case_c case_d case_g' ;;
      3) want='case_b case_e case_f' ;;
    esac
    ran=$(shard_ran)
    [ "$ran" = "$want" ] || fail "shard $i/3 ran '$ran', not '$want'"
    all="$all $ran"
    count=$((count + $(shard_count)))
  done
  [ "$(tr ' ' '\n' <<<"$all" | sed '/^$/d' | sort | tr '\n' ' ')" = 'case_a case_b case_c case_d case_e case_f case_g ' ] ||
    fail "the three shards together did not run each case once:$all"
  [ "$count" = 7 ] || fail "the three shards counted $count cases, not the whole run's 7"
}

# A stand-in for xargs that does what GNU xargs, which CI's Linux runners
# have, does with no input: it runs its command once, with no arguments of
# the input's, where macOS's xargs runs nothing. With input, it is the real
# xargs.
stub_gnu_xargs() {
  stand_in "$TMP/bin/xargs" <<'EOF'
#!/usr/bin/env bash
input=$(cat)
if [ -n "$input" ]; then exec /usr/bin/xargs "$@" <<<"$input"; fi
while [ "$#" -gt 0 ]; do
  case $1 in -P | -L) shift 2 ;; *) break ;; esac
done
exec "$@"
EOF
}

# A shard with no cases runs nothing and passes, saying only that none
# passed, even where xargs runs its command once on no input, as GNU xargs
# does.
case_runner_runs_nothing_in_an_empty_shard_with_gnu_xargs() {
  stub_gnu_xargs
  fake_suite
  echo 'case_a() { : > "$FAKE/ran"; }' > "$R/test/install.sh"
  export OCNUS_TEST_SHARD=2/2
  run_suite install
  [ "$code" = 0 ] && [ "$out" = '0 passed' ] || fail "an empty shard did not just pass with none (exit $code): $out"
  [ ! -e "$FAKE/ran" ] || fail "the case ran in a shard that does not hold it"
  # The stand-in is GNU xargs's to the letter otherwise: the shard that
  # holds the case runs it.
  export OCNUS_TEST_SHARD=1/2
  run_suite install
  [ "$code" = 0 ] && [ "$out" = '1 passed' ] || fail "the shard that holds the case did not run it (exit $code): $out"
  [ -e "$FAKE/ran" ] || fail "the case did not run in its shard"
}

# A value that names no shard is refused before any case runs, as a bad
# OCNUS_TEST_JOBS is.
case_runner_refuses_a_bad_shard() {
  fake_suite
  echo 'case_a() { : > "$FAKE/ran"; }' > "$R/test/install.sh"
  local s
  for s in 0/4 5/4 1/0 4 /4 1/ / a/b 1/4/2 -1/4 01/4 1/04 ' 1/4' 1.5/4 99999999999999999999/99999999999999999999; do
    export OCNUS_TEST_SHARD=$s
    run_suite install
    [ "$code" = 2 ] || fail "accepted OCNUS_TEST_SHARD='$s' (exit $code): $out"
    case $out in *OCNUS_TEST_SHARD*) ;; *) fail "did not name the setting for '$s': $out" ;; esac
    case $out in *passed*) fail "ran cases anyway for '$s': $out" ;; esac
    [ ! -e "$FAKE/ran" ] || fail "the case ran for '$s'"
  done
}

# The repo's instructions say how to ask for the times, and point to the
# report of where a run's time goes, which is there.
case_runner_times_are_in_the_instructions_for_agents() {
  grep -qF OCNUS_TEST_TIMES "$ROOT/CLAUDE.md" || fail "CLAUDE.md does not say how to ask for each case's times"
  grep -qF test/TIMES.md "$ROOT/CLAUDE.md" || fail "CLAUDE.md does not point to test/TIMES.md"
  [ -s "$ROOT/test/TIMES.md" ] || fail "test/TIMES.md is not there"
}

# The repo's instructions say how to name a case so that the run finds it,
# and that cli/ocnus loads every file in cli/lib/, with no list. They speak
# of no list of cases or of libs, nor of cases run in the order they are
# listed, and each case they name is one the run finds by that name.
case_runner_rules_are_in_the_instructions_for_agents() {
  local doc=$ROOT/CLAUDE.md name f areas=()
  grep -qF 'whose name starts with `case_`' "$doc" || fail "CLAUDE.md does not say a case's name starts with case_"
  grep -qF 'sources every file in `cli/lib/`' "$doc" || fail "CLAUDE.md does not say cli/ocnus loads every file in cli/lib/"
  # The patterns are written so that they do not match themselves.
  ! grep -n 'CASE[S]' "$doc" || fail "CLAUDE.md still speaks of the lists of cases"
  ! grep -n 'list in `cli/ocnu[s]`' "$doc" || fail "CLAUDE.md still speaks of a list of libs in cli/ocnus"
  ! grep -n 'order liste[d]' "$doc" || fail "CLAUDE.md still says cases run in the order of a list"
  for f in "$ROOT"/test/*.sh; do
    case ${f##*/} in run.sh) ;; *) areas+=("$f") ;; esac
  done
  for name in $(tr -cs 'A-Za-z0-9_' '\n' < "$doc" | grep -E '^case_[A-Za-z0-9_]+$' | sort -u); do
    grep -qE "^$name\(\)" "${areas[@]}" || fail "CLAUDE.md names $name, which is no case the run finds in test/"
  done
}

# --- what setup links -------------------------------------------------------

# The checks on a case's folder fresh from setup: it holds 40 files and
# folders or fewer, and its repo has each file and tree setup gave every case
# when it copied them into the case's folder, at the same path and the same
# as in $ROOT, cli/ocnus a program still.
fresh_case_checks() {
  local n p
  n=$(find "$TMP" | wc -l | tr -d ' ')
  [ "$n" -le 40 ] || fail "a case's folder fresh from setup holds $n files and folders, not 40 or fewer"
  for p in cli/ocnus cli/host-mark cli/agent-rules cli/turn-mark herdr/spaces/template/SPACE.md; do
    [ -f "$REPO/$p" ] && cmp -s "$REPO/$p" "$ROOT/$p" || fail "the case's $p is not the repo's"
  done
  [ -x "$REPO/cli/ocnus" ] || fail "the case's cli/ocnus is no program"
  for p in cli/lib skills prompts agents .claude/profiles; do
    [ -d "$REPO/$p" ] && diff -r "$REPO/$p" "$ROOT/$p" > /dev/null 2>&1 || fail "the case's $p is not the repo's"
  done
}

# A case's folder, fresh from setup in this run, holds no copy of the CLI,
# the skills, prompts, agents and the other trees it reads and never
# changes, but links to the run's one copy, and finds them where it did.
case_setup_links_the_read_only_trees() {
  fresh_case_checks
}

# In a run of their own, whose cases all reach setup at once, each finds the
# run's one copy, which one of them makes.
case_setup_links_the_read_only_trees_in_a_run_of_its_own() {
  fake_suite
  {
    declare -f fresh_case_checks
    echo 'case_1() { fresh_case_checks; }'
    echo 'case_2() { fresh_case_checks; }'
    echo 'case_3() { fresh_case_checks; }'
  } > "$R/test/install.sh"
  run_suite install
  [ "$code" = 0 ] || fail "exited $code: $out"
  [ "$out" = "3 passed" ] || fail "the cases did not find what setup gave them: $out"
}

# When a step of making the run's shared copy fails, the run says once,
# above its last line, that it has no shared copy, which step failed and what
# it printed, and its cases, which copy the trees themselves, still pass. A
# row a step: the suite's prompts gone, so that copying them fails with cp's
# error, and its cli/lib-index a program that prints a line and fails.
case_runner_says_which_step_of_the_shared_copy_failed() {
  local row step said
  for row in prompts lib-index; do
    copied_suite "$TMP/suite-$row"
    case $row in
      prompts)
        rm -rf "$R/prompts"
        step='copy prompts' said=$R/prompts ;;
      lib-index)
        printf '#!/usr/bin/env bash\necho "lib-index: no index today"\nexit 1\n' | stand_in "$R/cli/lib-index"
        step='write the index of cli/lib with cli/lib-index' said='lib-index: no index today' ;;
    esac
    printf 'case_%s() { :; }\n' 1 2 3 > "$R/test/install.sh"
    run_suite install
    [ "$code" = 0 ] || fail "$row: exited $code: $out"
    [ "$(tail -n 1 <<< "$out")" = "3 passed" ] || fail "$row: the last line is not 3 passed: $out"
    [ "$(grep -c '^No shared copy' <<< "$out")" = 1 ] || fail "$row: did not say once that it had no shared copy: $out"
    grep -qF "The step \"$step\" failed, with exit 1, and printed:" <<< "$out" || fail "$row: did not name the step: $out"
    case $(sed -n '/^The step /{n;p;}' <<< "$out") in
      "  "*"$said"*) ;;
      *) fail "$row: did not show what the step printed: $out" ;;
    esac
  done
}

# Each stand-in program that setup or a helper writes is written once a run,
# with no case's folder in it, and each case that writes the same one runs
# the same file: hc from stub_core, a tool from stub, the herdr-app and
# launchctl setup gives every case, and loop, a program outside bin that the
# case writes itself with stand_in, as an area file does. Each case notes the
# inode of each, and the second looks for both cases' folders in the run's
# programs/. Before this, each case wrote its own, with its folder in it.
case_cases_of_a_run_share_each_stand_in() {
  fake_suite
  cat > "$R/test/install.sh" <<'CASES'
inodes() {
  local p
  stub_core
  stub x 3
  stand_in "$TMP/loop" <<LOOP
#!/usr/bin/env bash
echo "\$*" >> "$TMP/loop-calls.log"
LOOP
  for p in bin/hc bin/x bin/herdr-app bin/launchctl loop; do ls -i "$TMP/$p" | awk '{print $1}'; done > "$FAKE/inodes.$1"
  echo "$TMP" >> "$FAKE/folders"
  "$TMP/bin/x"; [ "$?" = 3 ] || fail "x did not exit 3"
  "$TMP/loop" round
  grep -qx round "$TMP/loop-calls.log" || fail "loop did not log to the case's folder"
  "$TMP/bin/hc" ls --json > /dev/null 2>&1
  grep -qx 'ls --json' "$TMP/hc-calls.log" || fail "hc did not log to the case's folder"
}
case_1() { inodes 1; }
case_2() {
  local f
  inodes 2
  [ -d "$PROGRAMS" ] || fail "there is no folder of the run's programs"
  while IFS= read -r f; do
    ! grep -rqF "$f" "$PROGRAMS" || fail "the run's programs name the case's folder $f"
  done < "$FAKE/folders"
}
CASES
  export OCNUS_TEST_JOBS=1
  run_suite install
  [ "$code" = 0 ] || fail "exited $code: $out"
  [ "$out" = "2 passed" ] || fail "the cases did not pass: $out"
  [ "$(grep -c '' "$FAKE/folders" 2>/dev/null)" = 2 ] || fail "the cases did not note their folders"
  [ -s "$FAKE/inodes.1" ] && cmp -s "$FAKE/inodes.1" "$FAKE/inodes.2" ||
    fail "the cases' stand-ins are not the same files: $(paste "$FAKE/inodes.1" "$FAKE/inodes.2" 2>&1 | tr '\n' ' ')"
}

# A case that changes a stand-in for itself writes it again with stand_in,
# and the case after it still has the stand-in as the helper wrote it:
# writing over the run's one copy the old way fails, with Permission denied.
# A stand-in that names the case's folder in single quotes, where it could
# not be found as the program runs, fails its case, saying so, and is a file
# of the case's own, which still works.
case_a_case_s_own_stand_in_reaches_no_other_case() {
  fake_suite
  cat > "$R/test/install.sh" <<'CASES'
case_1_changes() {
  stub x 3
  ! { echo 'exit 7' >> "$TMP/bin/x"; } 2>/dev/null || fail "wrote over the run's copy of x"
  printf '#!/usr/bin/env bash\nexit 7\n' | stand_in "$TMP/bin/x"
  "$TMP/bin/x"; [ "$?" = 7 ] || fail "x written again did not exit 7"
}
case_2_reads() {
  stub x 3
  [ "$(tail -n 1 "$TMP/bin/x")" = 'exit 3' ] || fail "x is not as stub wrote it: $(cat "$TMP/bin/x")"
  "$TMP/bin/x"; [ "$?" = 3 ] || fail "x did not exit 3"
}
case_3_quotes() {
  printf "#!/usr/bin/env bash\\necho hi > '%s/q.log'\\n" "$TMP" | stand_in "$TMP/bin/q"
  "$TMP/bin/q" && [ -f "$TMP/q.log" ] || fail "q did not write its log"
}
CASES
  export OCNUS_TEST_JOBS=1
  run_suite install
  [ "$code" = 1 ] || fail "exited $code, not 1: $out"
  case $out in
    "FAIL: case_3_quotes: the stand-in "*"/bin/q names the case's folder in single quotes, where \${STAND_IN_CASE} would not be read: quote it with double quotes
2 passed, 1 failed") ;;
    *) fail "wrong output: $out" ;;
  esac
}

# A case run alone, with run.sh --case and no run's folder, writes each
# stand-in as a file of its own, which it can write to, and passes.
case_a_case_run_alone_writes_its_own_stand_ins() {
  fake_suite
  cat > "$R/test/install.sh" <<'CASES'
case_alone() {
  [ -z "$PROGRAMS" ] || fail "has the run's programs $PROGRAMS"
  stub_core
  [ "$(ls -l "$TMP/bin/hc" | awk '{print $2}')" = 1 ] || fail "hc is linked: $(ls -l "$TMP/bin/hc")"
  [ -x "$TMP/bin/hc" ] && [ -w "$TMP/bin/hc" ] || fail "hc is not a program of the case's own: $(ls -l "$TMP/bin/hc")"
  "$TMP/bin/hc" ls --json > /dev/null 2>&1
  grep -qx 'ls --json' "$TMP/hc-calls.log" || fail "hc did not log to the case's folder"
}
CASES
  out=$("$R/test/run.sh" --case install case_alone "$TMP/alone.count" 2>&1) || fail "run.sh --case exited non-zero: $out"
  [ "$(cat "$TMP/alone.count" 2>/dev/null)" = 0 ] || fail "the case failed alone: $out"
  # It copies the trees by design, with no run's copy, and says nothing of one.
  case $out in *'shared copy'*) fail "run.sh --case spoke of a shared copy: $out" ;; esac
}

# A case that writes a program into its own folder the old way, a fresh file
# made executable with chmod, fails the run, naming the case, the file and
# stand_in, in bin or out of it, and with a mode in letters or in digits. A
# chmod that leaves no new program, as on a folder of the case's own or on a
# file it only makes read-only, passes, and so does the program a case run
# alone, with run.sh --case, writes the old way.
case_a_program_written_the_old_way_fails_its_case() {
  local c
  fake_suite
  cat > "$R/test/install.sh" <<'CASES'
case_1_bin() {
  printf '#!/usr/bin/env bash\nexit 0\n' > "$TMP/bin/foo"
  chmod a+x "$TMP/bin/foo"
}
case_2_outside() {
  cd "$TMP" && printf '#!/usr/bin/env bash\nexit 0\n' > foo
  chmod 755 foo
}
case_3_folder() {
  mkdir "$TMP/d" && printf 'x\n' > "$TMP/d/f"
  chmod 700 "$TMP/d"
  chmod 444 "$TMP/d/f"
}
CASES
  export OCNUS_TEST_JOBS=1
  run_suite install
  [ "$code" = 1 ] || fail "exited $code, not 1: $out"
  case $out in
    "FAIL: case_1_bin: made "*"/bin/foo a program of the case's own with chmod, which macOS checks again in every case: write it with stand_in "*"/bin/foo, which links it to the run's one copy
FAIL: case_2_outside: made "*"/foo a program of the case's own with chmod, which macOS checks again in every case: write it with stand_in "*"/foo, which links it to the run's one copy
1 passed, 2 failed") ;;
    *) fail "wrong output: $out" ;;
  esac
  for c in case_1_bin case_2_outside; do
    out=$("$R/test/run.sh" --case install "$c" "$TMP/$c.count" 2>&1) || fail "run.sh --case $c exited non-zero: $out"
    [ "$(cat "$TMP/$c.count" 2>/dev/null)" = 0 ] || fail "$c failed alone: $out"
  done
}

# A copy of the runner, as fake_suite makes, whose trees are copies of the
# repo's rather than links to them, so that a case in it that writes into a
# tree setup gives it, through its link to the run's copy or not, never
# reaches the repo. It goes where fake_suite puts it, or in the folder given.
copied_suite() {
  local d
  fake_suite "$@"
  for d in cli herdr skills prompts agents .claude; do rm "$R/$d"; done
  cp -R "$ROOT/cli" "$ROOT/skills" "$ROOT/prompts" "$ROOT/agents" "$R/"
  mkdir -p "$R/herdr/spaces/template" "$R/.claude"
  cp "$ROOT/herdr/spaces/template/SPACE.md" "$R/herdr/spaces/template/"
  cp -R "$ROOT/.claude/profiles" "$R/.claude/"
}

# A case that calls own_copy before it changes a tree or a file setup links
# changes a copy of its own: the case after it does not see the change, nor
# does the repo, and the run passes.
case_runner_keeps_a_case_s_changes_to_itself() {
  copied_suite
  cat > "$R/test/install.sh" <<'CASES'
case_1_writes() {
  own_copy skills
  echo mine > "$REPO/skills/mine.md"
  own_copy cli/ocnus
  echo '# mine' >> "$REPO/cli/ocnus"
}
case_2_reads() {
  [ ! -e "$REPO/skills/mine.md" ] || fail "saw the skill the case before wrote"
  ! grep -qx '# mine' "$REPO/cli/ocnus" || fail "saw the line the case before added to cli/ocnus"
}
CASES
  export OCNUS_TEST_JOBS=1
  run_suite install
  [ "$code" = 0 ] || fail "exited $code: $out"
  [ "$out" = "2 passed" ] || fail "wrong output: $out"
  [ ! -e "$R/skills/mine.md" ] || fail "the skill the case wrote reached the repo"
  ! grep -qx '# mine' "$R/cli/ocnus" || fail "the line the case added reached the repo's cli/ocnus"
}

# The run makes its one copy of what setup links before any case starts,
# read-only, so a case that removes a file through its link to a tree of it,
# or adds a line to a file linked from it, with no own_copy first, gets
# Permission denied in its own case, and changes nothing: the cases after it
# find the copy whole, and the run passes, naming nothing that changed.
case_runner_keeps_its_shared_copy_read_only() {
  copied_suite
  {
    declare -f fresh_case_checks
    cat <<'CASES'
case_1_tries() {
  local said
  said=$(rm -f "$REPO/skills/sdlc-plan/SKILL.md" 2>&1) && fail "removed skills/sdlc-plan/SKILL.md from the run's copy"
  case $said in *'Permission denied'*) ;; *) fail "removing a skill did not say Permission denied: $said" ;; esac
  said=$({ echo '# mine' >> "$REPO/cli/ocnus"; } 2>&1) && fail "added a line to the run's cli/ocnus"
  case $said in *'Permission denied'*) ;; *) fail "adding to cli/ocnus did not say Permission denied: $said" ;; esac
  cmp -s "$REPO/skills/sdlc-plan/SKILL.md" "$ROOT/skills/sdlc-plan/SKILL.md" || fail "the skill is not as it was"
  cmp -s "$REPO/cli/ocnus" "$ROOT/cli/ocnus" || fail "cli/ocnus is not as it was"
}
case_2_reads() { fresh_case_checks; }
case_3_reads() { fresh_case_checks; }
case_4_reads() { fresh_case_checks; }
CASES
  } > "$R/test/install.sh"
  export OCNUS_TEST_JOBS=1
  run_suite install
  [ "$code" = 0 ] || fail "exited $code: $out"
  [ "$out" = "4 passed" ] || fail "a case changed the run's copy, or the others did not find it whole: $out"
  [ -f "$R/skills/sdlc-plan/SKILL.md" ] || fail "the skill the case removed is gone from the repo"
}

# A case that gets past the read-only copy, by giving itself write
# permission, and changes a tree or a file setup links, with no own_copy
# first, changes what the other cases of the run read, so the run fails,
# though every case passed, naming each path that changed and own_copy.
case_runner_fails_when_a_case_changes_what_setup_links() {
  copied_suite
  cat > "$R/test/install.sh" <<'CASES'
case_writes() {
  /bin/chmod u+w "$REPO/prompts/" "$REPO/herdr/spaces/template/SPACE.md"
  echo mine > "$REPO/prompts/mine.md"
  echo more >> "$REPO/herdr/spaces/template/SPACE.md"
}
CASES
  run_suite install
  [ "$code" = 1 ] || fail "exited $code, not 1: $out"
  [ "$out" = "FAIL: a case changed what setup links into every case's folder from the run's one copy, which the other cases read:
  herdr/spaces/template/SPACE.md
  prompts/mine.md
A case that changes one of these calls own_copy <path> first, for a copy of its own (test/helpers/case.sh).
1 passed, 0 failed" ] || fail "did not fail, naming what changed and own_copy: $out"
  [ ! -e "$R/prompts/mine.md" ] || fail "the file the case wrote reached the repo"
}
