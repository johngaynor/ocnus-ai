# Tests for sending a run of ocnus's own tests to another machine over SSH
# (cli/lib/tests-away.sh) and the command that takes it there
# (cli/take-run). Sourced by test/run.sh.
#
# Each case has two homes. mac-a is the case's own HOME, the machine the run
# is sent from, with a demo repo whose package.json names @johngaynor/ocnus,
# a bare origin it was pushed to, and settings naming mac-b, mac-c and mac-d
# in "tests_hosts". mac-b is $TMP/mac-b, the machine the run goes to, which
# has a copy of cli/take-run and nothing else of ocnus. A stand-in ssh plays
# sshd: for me@mac-b, it runs that copy as a forced command runs, with
# SSH_ORIGINAL_COMMAND set to the command words, HOME set to $TMP/mac-b and
# no other variable of the case's, from a process of its own that stands for
# sshd, so that the run is stopped only by what reaches it over the wire.
# me@mac-d refuses the key, and any other destination cannot be reached, as
# ssh says of each. But `status` to a machine with a file of its name in
# $TMP/status is answered from that file, as a machine's take-run would
# answer, so that a case sets what each machine says it is doing.

# The demo's test runner, which the archive takes to mac-b. With no area,
# or alpha and beta, it prints a line to stdout and one to stderr that read
# the staged, unstaged and untracked files, then its HOME and its folder,
# leaves a mark in its HOME, and exits 3. With envs, it prints its
# environment. With sleepy, it writes its pid to its HOME and waits on a
# sleep in its own process group.
AWAY_DEMO_RUN='#!/bin/bash
: > "$HOME/ran"
case ${1:-} in
  envs) env; exit 0 ;;
  sleepy)
    sleep 300 &
    echo "$$ $!" > "$HOME/run.pid"
    wait
    exit 0 ;;
esac
printf "out: %s %s %s areas=%s\n" "$(cat staged.txt)" "$(cat unstaged.txt)" "$(cat untracked.txt 2>/dev/null)" "$*"
printf "err: %s %s %s\n" "$(cat staged.txt)" "$(cat unstaged.txt)" "$(cat untracked.txt 2>/dev/null)" >&2
printf "home=%s\n" "$HOME"
printf "dir=%s\n" "$PWD"
exit 3
'

# The two homes, the demo repo and the stand-in ssh, as the notes above say.
# The demo's worktree has a staged change, an unstaged change and an
# untracked file. mac-b's take-run.env names a folder holding a stand-in
# node, since the tests' PATH may have none.
away_demo() {
  export TMPDIR=$TMP/a-tmp
  mkdir -p "$TMPDIR" "$TMP/mac-b/.local/share/ocnus" "$TMP/mac-b/node-bin" "$TMP/mac-b-tmp" "$HOME/.config/ocnus"
  machine_named mac-a
  printf '%s\n' '{"tests_hosts": {"mac-b": "me@mac-b", "mac-c": "me@mac-c", "mac-d": "me@mac-d"}}' > "$HOME/.config/ocnus/settings.json"
  stub_caffeinate
  stand_in "$TMP/mac-b/.local/share/ocnus/take-run" < "$ROOT/cli/take-run"
  printf '#!/bin/sh\nexit 0\n' | stand_in "$TMP/mac-b/node-bin/node"
  printf 'NODE_DIR=%s\n' "$TMP/mac-b/node-bin" > "$TMP/mac-b/.local/share/ocnus/take-run.env"
  stand_in "$TMP/bin/ssh" <<EOF
#!/usr/bin/env bash
printf -v args '[%s]' "\$@"
printf '%s\n' "\$args" >> "$TMP/ssh-calls.log"
while [ "\$#" -gt 0 ]; do
  case \$1 in
    -o | -i) shift 2 ;;
    -*) shift ;;
    *) break ;;
  esac
done
dest=\$1
shift
if [ "\$dest" = me@mac-d ]; then
  echo "\$dest: Permission denied (publickey)." >&2
  exit 255
fi
if [ "\$*" = status ] && [ -f "$TMP/status/\${dest#*@}" ]; then
  cat "$TMP/status/\${dest#*@}"
  exit 0
fi
if [ "\$dest" != me@mac-b ]; then
  echo "ssh: connect to host \${dest#*@} port 22: Connection refused" >&2
  exit 255
fi
(
  /usr/bin/env -i HOME="$TMP/mac-b" PATH=/usr/bin:/bin TMPDIR="$TMP/mac-b-tmp" SSH_ORIGINAL_COMMAND="\$*" \
    SECRET_OF_SSHD=leaked "$TMP/mac-b/.local/share/ocnus/take-run"
  exit \$?
) <&0 &
wait \$!
EOF
  local d=$TMP/demo
  git init -q --bare "$TMP/origin.git"
  git init -q "$d"
  git -C "$d" config user.email t@example.com
  git -C "$d" config user.name t
  printf '{"name": "@johngaynor/ocnus", "scripts": {"test": "test/run.sh"}}\n' > "$d/package.json"
  mkdir -p "$d/test"
  printf '%s' "$AWAY_DEMO_RUN" | stand_in "$d/test/run.sh"
  echo committed > "$d/staged.txt"
  echo committed > "$d/unstaged.txt"
  git -C "$d" add -A
  git -C "$d" commit -qm demo
  git -C "$d" remote add origin "$TMP/origin.git"
  git -C "$d" push -q origin HEAD:refs/heads/main 2>/dev/null
  echo staged > "$d/staged.txt"
  git -C "$d" add staged.txt
  echo unstaged > "$d/unstaged.txt"
  echo untracked > "$d/untracked.txt"
}

# What the demo repo is, for a check that a run left it as it was: its
# index's checksum, its status, its objects and its origin's refs. The
# checksum comes first, and status is told not to refresh the index, which
# would write it.
away_repo_state() {
  local d=$TMP/demo
  /usr/bin/shasum -a 256 < "$d/.git/index"
  GIT_OPTIONAL_LOCKS=0 git -C "$d" status --porcelain
  git -C "$d" count-objects -v
  git -C "$d" ls-remote origin
}

# The folders the receiving command makes runs in on mac-b, a line each.
away_from() {
  find "$TMP/mac-b/.config/ocnus/test-runs/from" -mindepth 1 2>/dev/null || true
}

# What sending a run left on mac-a: anything in its TMPDIR, as the FIFOs,
# the scratch objects or the archive.
away_left() { ls -A "$TMPDIR" 2>/dev/null || true; }

# Run cli/take-run as sshd would, with SSH_ORIGINAL_COMMAND $2 (unset for
# -), the input file $3 on stdin, and any more variables after it. With $1
# held, its stdin is held open until it ends, as a caller's is while the run
# goes; with $1 shut, it ends with the input. Its stdout goes to
# $TMP/take-out and its stderr to $TMP/take-err, and it returns as it
# exited.
take_direct() {
  local hold=$1 cmd=$2 input=$3 code=0 pid
  local -a vars=()
  shift 3
  [ "$cmd" = - ] || vars=("SSH_ORIGINAL_COMMAND=$cmd")
  if [ "$hold" = shut ]; then
    /usr/bin/env -i HOME="$TMP/mac-b" PATH=/usr/bin:/bin TMPDIR="$TMP/mac-b-tmp" ${vars[@]+"${vars[@]}"} "$@" \
      "$TMP/mac-b/.local/share/ocnus/take-run" < "$input" > "$TMP/take-out" 2> "$TMP/take-err" || code=$?
    return "$code"
  fi
  rm -f "$TMP/take-in"
  mkfifo "$TMP/take-in"
  /usr/bin/env -i HOME="$TMP/mac-b" PATH=/usr/bin:/bin TMPDIR="$TMP/mac-b-tmp" ${vars[@]+"${vars[@]}"} "$@" \
    "$TMP/mac-b/.local/share/ocnus/take-run" < "$TMP/take-in" > "$TMP/take-out" 2> "$TMP/take-err" &
  pid=$!
  exec 4> "$TMP/take-in"
  cat "$input" >&4 2>/dev/null || true
  wait "$pid" || code=$?
  exec 4>&-
  return "$code"
}

# Write to $1 the input of a run: the header, with the archive's bytes in
# place of BYTES, then the archive $2.
take_input() {
  local bytes
  bytes=$(wc -c < "$2" | tr -d ' ')
  { printf '%s\n' "${3//BYTES/$bytes}"; cat "$2"; } > "$1"
}

# A run started here with OCNUS_TEST_ON naming mac-b runs there, on the
# worktree as it stands, with nothing pushed: the agent sees the lines the
# run printed, each on the stream it was printed on, and none of the
# receiving command's own, and the command exits as the run did. The run's
# folder is in mac-b's own test-runs, outside any task, so it is a run of
# mac-b's pool and never on its fast track, and mac-b has nothing of ocnus
# but take-run. ssh is given the options that pin the key and the host.
case_tests_away_runs_there_on_the_worktree_as_it_is() {
  away_demo
  local before out code=0 calls dir
  before=$(away_repo_state)
  out=$(cd "$TMP/demo" && OCNUS_TEST_ON=mac-b OCNUS_CARD=ABC-2 "$E" tests run npm test -- alpha beta 2>"$TMP/err") || code=$?
  [ "$code" = 3 ] || fail "exited $code, not 3 as the run did: $out $(cat "$TMP/err")"
  case $out in *'out: staged unstaged untracked areas=alpha beta'*) ;; *) fail "did not print the run's stdout from the worktree as it is: $out" ;; esac
  case $(cat "$TMP/err") in *'err: staged unstaged untracked'*) ;; *) fail "did not print the run's stderr: $(cat "$TMP/err")" ;; esac
  case $out in *'err: '*) fail "printed the run's stderr on stdout: $out" ;; esac
  if grep -q 'ocnus-take-run:' "$TMP/err"; then fail "let the receiving command's lines through: $(cat "$TMP/err")"; fi
  case $out in *"home=$TMP/mac-b"*) ;; *) fail "did not run with mac-b's HOME: $out" ;; esac
  dir=$(sed -n 's/^dir=//p' <<< "$out")
  case $dir in
    "$TMP/mac-b/.config/ocnus/test-runs/from/mac-a/abc-2-"*/ocnus) ;;
    *) fail "did not run in a folder of mac-b's test-runs, named for mac-a and the card: $dir" ;;
  esac
  case $dir in */spaces/*/tasks/*) fail "ran in a task's folder, on the fast track: $dir" ;; esac
  [ -e "$TMP/mac-b/ran" ] || fail "the run did not run on mac-b"
  [ -z "$(away_from)" ] || fail "left the run's folder on mac-b: $(away_from)"
  [ "$(cd "$TMP/mac-b" && find . -type f ! -name ran | sort | tr '\n' ' ')" = './.local/share/ocnus/take-run ./.local/share/ocnus/take-run.env ./node-bin/node ' ] ||
    fail "mac-b holds more than take-run: $(cd "$TMP/mac-b" && find . -type f | sort | tr '\n' ' ')"
  calls=$(cat "$TMP/ssh-calls.log" 2>/dev/null)
  for want in '[-T]' '[-o][BatchMode=yes]' '[-o][IdentitiesOnly=yes]' '[-o][StrictHostKeyChecking=yes]' \
    "[-o][UserKnownHostsFile=$HOME/.config/ocnus/tests-send/known_hosts]" "[-i][$HOME/.config/ocnus/tests-send/id_ed25519]" \
    '[me@mac-b][run]'; do
    case $calls in *"$want"*) ;; *) fail "did not give ssh $want: $calls" ;; esac
  done
  [ "$(away_repo_state)" = "$before" ] || fail "changed the repo: $(diff <(printf '%s\n' "$before") <(away_repo_state))"
  [ -z "$(away_left)" ] || fail "left something behind on mac-a: $(away_left)"
}

# Stopping the run here with TERM stops the run there, its whole process
# group, within 5 seconds, and leaves nothing behind there, nor here, and the
# repo as it was. ssh is stopped alone: the sshd it stands for runs on, so
# what stops the run is its stdin ending.
case_tests_away_stop_carries_across() {
  away_demo
  local before pid n=0 run='' kid='' code=0 start
  before=$(away_repo_state)
  (cd "$TMP/demo" && OCNUS_TEST_ON=mac-b exec "$E" tests run test/run.sh sleepy </dev/null >/dev/null 2>"$TMP/err") &
  pid=$!
  until [ -s "$TMP/mac-b/run.pid" ] || [ "$n" -ge 200 ]; do sleep 0.05; n=$((n + 1)); done
  read -r run kid < "$TMP/mac-b/run.pid" 2>/dev/null || fail "the run did not start on mac-b: $(cat "$TMP/err")"
  [ -n "$run" ] || return 0
  kill -0 -- "-$run" 2>/dev/null || fail "the run is not in a process group of its own"
  start=$(now)
  kill -TERM "$pid"
  n=0
  while { kill -0 -- "-$run" 2>/dev/null || kill -0 "$kid" 2>/dev/null; } && [ "$n" -lt 100 ]; do sleep 0.05; n=$((n + 1)); done
  if kill -0 -- "-$run" 2>/dev/null || kill -0 "$kid" 2>/dev/null; then
    fail "the run's process group was still going 5 seconds after the TERM"
    kill -KILL -- "-$run" 2>/dev/null
  fi
  wait "$pid" || code=$?
  [ "$code" != 0 ] || fail "exited 0, though it was stopped"
  n=0
  while [ -n "$(away_from)" ] && [ "$n" -lt 100 ]; do sleep 0.05; n=$((n + 1)); done
  [ -z "$(away_from)" ] || fail "left the run's folder on mac-b: $(away_from)"
  under_twice "$(seconds_since "$start")" 5 || fail "took $(seconds_since "$start") seconds to stop"
  [ "$(away_repo_state)" = "$before" ] || fail "changed the repo: $(diff <(printf '%s\n' "$before") <(away_repo_state))"
  [ -z "$(away_left)" ] || fail "left something behind on mac-a: $(away_left)"
}

# The receiving command takes a checked test run and nothing else: each row
# is refused with exit 64 and a refused line, with no folder made and the
# demo's mark absent. An area holding a space is two areas in the header,
# so the row for it holds a vertical tab, which does not split it. A machine
# missing a tool ocnus's tests need is refused, naming it: node, with
# take-run.env naming a folder with none. On a machine with node in /usr/bin
# or /bin, which take-run looks in too, it cannot be missing, so that row is
# not run there. A run it
# takes gets PATH, HOME and TMPDIR alone, with the shell's own variables:
# no other variable sshd gave the command reaches it.
case_tests_away_take_run_takes_nothing_but_a_checked_run() {
  away_demo
  local ok=$TMP/ok.tgz bare=$TMP/bare.tgz row cmd header input code names
  git -C "$TMP/demo" archive --format=tar HEAD | gzip -1 > "$ok"
  mkdir -p "$TMP/bare"
  echo readme > "$TMP/bare/README"
  tar -czf "$bare" -C "$TMP/bare" README
  while IFS='|' read -r row cmd header; do
    [ -n "$row" ] || continue
    input=$TMP/input
    case $row in
      'no test/run.sh') take_input "$input" "$bare" "$header" ;;
      'bytes not sent') take_input "$input" "$ok" "$header"; head -c 100 "$input" > "$input.cut"; mv "$input.cut" "$input" ;;
      *) take_input "$input" "$ok" "$header" ;;
    esac
    rm -rf "$TMP/mac-b/.config/ocnus/test-runs/runs"
    printf 'NODE_DIR=%s\n' "$TMP/mac-b/node-bin" > "$TMP/mac-b/.local/share/ocnus/take-run.env"
    if [ "$row" = 'no node' ]; then
      [ ! -x /usr/bin/node ] && [ ! -x /bin/node ] || continue
      mkdir -p "$TMP/empty"
      printf 'NODE_DIR=%s\n' "$TMP/empty" > "$TMP/mac-b/.local/share/ocnus/take-run.env"
    fi
    if [ "$row" = 'a live run in the pool' ]; then
      mkdir -p "$TMP/mac-b/.config/ocnus/test-runs/runs"
      : > "$TMP/mac-b/.config/ocnus/test-runs/runs/1.$$.share"
    fi
    code=0
    take_direct shut "$cmd" "$input" || code=$?
    [ "$code" = 64 ] || fail "$row: exited $code, not 64: $(cat "$TMP/take-err")"
    grep -q '^ocnus-take-run: refused ' "$TMP/take-err" || fail "$row: said no refused line: $(cat "$TMP/take-err")"
    [ "$row" != 'no node' ] || grep -q '^ocnus-take-run: refused .*node' "$TMP/take-err" || fail "$row: did not name node: $(cat "$TMP/take-err")"
    [ -z "$(away_from)" ] || fail "$row: made a folder: $(away_from)"
    [ ! -e "$TMP/mac-b/ran" ] || fail "$row: ran the demo"
  done <<EOF
no command|-|ocnus-run 1 BYTES mac-a ABC-2
sh|sh|ocnus-run 1 BYTES mac-a ABC-2
scp|scp -t .|ocnus-run 1 BYTES mac-a ABC-2
sftp|sftp|ocnus-run 1 BYTES mac-a ABC-2
status and more|status; touch x|ocnus-run 1 BYTES mac-a ABC-2
run and more|run; touch x|ocnus-run 1 BYTES mac-a ABC-2
a wrong magic word|run|ocnus-runs 1 BYTES mac-a ABC-2
version 9|run|ocnus-run 9 BYTES mac-a ABC-2
bytes not a number|run|ocnus-run 1 12x mac-a ABC-2
bytes over 256 MB|run|ocnus-run 1 268435457 mac-a ABC-2
bytes not sent|run|ocnus-run 1 BYTES mac-a ABC-2
a bad machine|run|ocnus-run 1 BYTES mac/a ABC-2
a bad card|run|ocnus-run 1 BYTES mac-a ABC_2
an area with /|run|ocnus-run 1 BYTES mac-a ABC-2 ../x
an area with a vertical tab|run|ocnus-run 1 BYTES mac-a ABC-2 a$(printf '\v')b
an area of ..|run|ocnus-run 1 BYTES mac-a ABC-2 ..
an area that is an option|run|ocnus-run 1 BYTES mac-a ABC-2 --case
no test/run.sh|run|ocnus-run 1 BYTES mac-a ABC-2
a live run in the pool|run|ocnus-run 1 BYTES mac-a ABC-2
no node|run|ocnus-run 1 BYTES mac-a ABC-2
EOF
  rm -rf "$TMP/mac-b/.config/ocnus/test-runs/runs"
  printf 'NODE_DIR=%s\n' "$TMP/mac-b/node-bin" > "$TMP/mac-b/.local/share/ocnus/take-run.env"
  take_input "$TMP/input" "$ok" 'ocnus-run 1 BYTES mac-a ABC-2 envs'
  code=0
  take_direct held run "$TMP/input" SECRET_OF_SSHD=leaked LC_ALL=C || code=$?
  [ "$code" = 0 ] || fail "the run of envs exited $code: $(cat "$TMP/take-err")"
  names=$(sed -n 's/=.*//p' "$TMP/take-out" | grep -v -x -e PATH -e HOME -e TMPDIR -e PWD -e SHLVL -e _ -e OLDPWD | tr '\n' ' ') || names=''
  [ -z "$names" ] || fail "let more than PATH, HOME and TMPDIR reach the run: $names"
  grep -qx "PATH=$TMP/mac-b/node-bin:/usr/bin:/bin:/usr/sbin:/sbin" "$TMP/take-out" || fail "did not give the run node's folder and the system's: $(cat "$TMP/take-out")"
  grep -qx "HOME=$TMP/mac-b" "$TMP/take-out" || fail "did not give the run its HOME: $(cat "$TMP/take-out")"
  [ "$(cat "$TMP/take-err")" = 'ocnus-take-run: started' ] || fail "said more than that it started: $(cat "$TMP/take-err")"
  [ -z "$(away_from)" ] || fail "left the run's folder: $(away_from)"
}

# When the machine does not take the run, `tests run` runs it here instead,
# after one line that says why: for one ssh cannot reach, or whose key it
# refuses, with what ssh said, for a refusal of the receiving command, here
# of a machine busy with a run of its own, one with no node or an older
# take-run, for a receiving command that ends any other way before the run
# starts, as one gone from where the key's command names it, for a run
# this machine cannot send, here for want of a scratch folder, and for a
# connection lost after the run started there, whose lines it has passed
# on already. It exits as the run here did, and leaves
# nothing behind on mac-a. A run mac-b takes passes on how it ended there,
# with no such line. A machine "tests_hosts" does not name runs the tests
# here, saying so, and a run with OCNUS_TEST_JOBS set, or with an option to
# test/run.sh, runs them here without a word. On a machine with node in
# /usr/bin or /bin, which take-run looks in too, node cannot be missing, so
# that row is not run there.
case_tests_away_says_why_a_machine_did_not_take_the_run() {
  away_demo
  local row host set cmd want where said code out
  while IFS='|' read -r row host set cmd want where said; do
    [ -n "$row" ] || continue
    rm -f "$HOME/ran" "$TMP/mac-b/ran"
    rm -rf "$TMP/mac-b/.config/ocnus/test-runs/runs"
    stand_in "$TMP/mac-b/.local/share/ocnus/take-run" < "$ROOT/cli/take-run"
    printf 'NODE_DIR=%s\n' "$TMP/mac-b/node-bin" > "$TMP/mac-b/.local/share/ocnus/take-run.env"
    case $row in
      busy)
        mkdir -p "$TMP/mac-b/.config/ocnus/test-runs/runs"
        : > "$TMP/mac-b/.config/ocnus/test-runs/runs/1.$$.share"
        ;;
      'no node')
        [ ! -x /usr/bin/node ] && [ ! -x /bin/node ] || continue
        mkdir -p "$TMP/empty"
        printf 'NODE_DIR=%s\n' "$TMP/empty" > "$TMP/mac-b/.local/share/ocnus/take-run.env"
        ;;
      'an older take-run')
        printf '#!/bin/sh\necho "ocnus-take-run: refused a header of a version that is not 0" >&2\nexit 64\n' |
          stand_in "$TMP/mac-b/.local/share/ocnus/take-run"
        ;;
      gone)
        printf '#!/bin/sh\necho "sh: take-run: No such file or directory" >&2\nexit 127\n' |
          stand_in "$TMP/mac-b/.local/share/ocnus/take-run"
        ;;
      'lost partway')
        printf '#!/bin/sh\necho "ocnus-take-run: started" >&2\necho "there: partway"\nexit 255\n' |
          stand_in "$TMP/mac-b/.local/share/ocnus/take-run"
        ;;
    esac
    code=0
    # shellcheck disable=SC2086
    out=$(cd "$TMP/demo" && env OCNUS_TEST_ON="$host" ${set#-} "$E" tests run $cmd 2>"$TMP/err") || code=$?
    [ "$code" = "$want" ] || fail "$row: exited $code, not $want: $out $(cat "$TMP/err")"
    case $where in
      here)
        [ -e "$HOME/ran" ] || fail "$row: did not run the tests here: $out $(cat "$TMP/err")"
        [ ! -e "$TMP/mac-b/ran" ] || fail "$row: ran the tests on mac-b"
        ;;
      there)
        [ -e "$TMP/mac-b/ran" ] || fail "$row: did not run the tests on mac-b: $out $(cat "$TMP/err")"
        [ ! -e "$HOME/ran" ] || fail "$row: ran the tests here too"
        ;;
    esac
    # The run prints the demo's own line on stderr after what was said.
    [ "$(tail -n 1 "$TMP/err")" = 'err: staged unstaged untracked' ] || fail "$row: did not print the run's stderr: $(cat "$TMP/err")"
    [ "$(sed '$d' "$TMP/err")" = "$said" ] || fail "$row: did not say just '$said': $(cat "$TMP/err")"
    if [ "$row" = 'lost partway' ]; then
      case $out in *'there: partway'*'out: staged unstaged untracked'*) ;; *) fail "$row: did not pass on mac-b's line, then the run here's: $out" ;; esac
    fi
    [ -z "$(away_left)" ] || fail "$row: left something behind on mac-a: $(away_left)"
  done <<EOF
unreachable|mac-c|-|test/run.sh|3|here|ocnus: running here: mac-c did not take the run: it could not be reached at me@mac-c: ssh: connect to host mac-c port 22: Connection refused.
a refused key|mac-d|-|test/run.sh|3|here|ocnus: running here: mac-d did not take the run: it could not be reached at me@mac-d: me@mac-d: Permission denied (publickey).
busy|mac-b|-|test/run.sh|3|here|ocnus: running here: mac-b did not take the run: it refused a run, since this machine is busy with a test run of its own.
no node|mac-b|-|test/run.sh|3|here|ocnus: running here: mac-b did not take the run: it refused a run, since this machine has no node.
an older take-run|mac-b|-|test/run.sh|3|here|ocnus: running here: mac-b did not take the run: it refused a header of a version that is not 0.
gone|mac-b|-|test/run.sh|3|here|ocnus: running here: mac-b did not take the run: it ended with 127 before the run started: sh: take-run: No such file or directory.
no scratch folder|mac-b|TMPDIR=$TMP/none|test/run.sh|3|here|ocnus: running here: mac-b was not sent the run: it could not make a scratch folder.
lost partway|mac-b|-|test/run.sh|3|here|ocnus: running here: mac-b lost the connection to me@mac-b after the run started there, so it starts again here.
taken|mac-b|-|test/run.sh|3|there|
not named|mac-z|-|test/run.sh|3|here|ocnus: OCNUS_TEST_ON names mac-z, which "tests_hosts" in $HOME/.config/ocnus/settings.json does not name, so the run goes here.
jobs|mac-b|OCNUS_TEST_JOBS=1|test/run.sh|3|here|
an option|mac-b|-|./test/run.sh --case x|3|here|
EOF
}

# While the host is recorded, a run sent to mac-b gets one row in test_runs,
# as the card's in its repo, with machine mac-b, its start, its end and its
# seconds, and no CPU, memory or fingerprint, since it ran there; a run
# stopped partway gets its end too. While a run goes there, its away/ marker
# in the pool here names this command's process and mac-b, for tests ls
# (test/test-runs.sh), and it is gone once the run ends. A run mac-b
# refused, which never started there, leaves no row of mac-b's and no
# marker: it runs here instead, and gets a row of its own, with no machine.
case_tests_away_records_the_run_with_its_machine() {
  # The host recorded, as `host on` leaves it, then the real ps, sleep and
  # date back, and away_demo's ssh in place of stub_host's.
  space_made demo
  stub_core
  stub_host
  stub_time 1.00 0.50 0.10 1048576
  "$E" host on >/dev/null 2>"$TMP/err" || fail "host on exited non-zero: $(cat "$TMP/err")"
  rm -f "$TMP/bin/ps" "$TMP/bin/sleep" "$TMP/bin/date"
  away_demo
  space_repo_made demo "$TMP/demo"
  local away=$HOME/.config/ocnus/test-runs/away code=0 row pid n=0 before after
  before=$(date +%s)
  (cd "$TMP/demo" && OCNUS_TEST_ON=mac-b OCNUS_SPACE=demo OCNUS_CARD=ABC-2 "$E" tests run npm test >/dev/null 2>"$TMP/err") || code=$?
  after=$(date +%s)
  [ "$code" = 3 ] || fail "exited $code, not 3 as the run did: $(cat "$TMP/err")"
  row=$(host_sql "select card, repo, machine, started between $before and $after, ended between started and $after,
    secs = ended - started, typeof(cpu_secs), typeof(mem_mb), typeof(watch_secs), typeof(cmd), pid > 0, cut from test_runs;")
  [ "$row" = 'ABC-2|demo|mac-b|1|1|1|null|null|null|null|1|0' ] || fail "wrong row for the run on mac-b: $row"
  [ -z "$(ls -A "$away" 2>/dev/null)" ] || fail "left its marker in the pool: $(ls -A "$away")"
  [ ! -e "$TMP/time-pid" ] || fail "ran the run here under time"

  rm -f "$TMP/mac-b/run.pid"
  (cd "$TMP/demo" && OCNUS_TEST_ON=mac-b OCNUS_SPACE=demo OCNUS_CARD=ABC-2 exec "$E" tests run test/run.sh sleepy </dev/null >/dev/null 2>"$TMP/err") &
  pid=$!
  until [ -s "$TMP/mac-b/run.pid" ] || [ "$n" -ge 200 ]; do sleep 0.05; n=$((n + 1)); done
  [ -s "$TMP/mac-b/run.pid" ] || fail "the run did not start on mac-b: $(cat "$TMP/err")"
  [ "$(ls -A "$away" 2>/dev/null)" = "$pid.mac-b" ] || fail "did not mark the run as on mac-b while it went: $(ls -A "$away" 2>/dev/null)"
  [ "$(host_sql "select machine, ended is null from test_runs order by id desc limit 1;")" = 'mac-b|1' ] ||
    fail "the run going has no row without an end: $(host_sql 'select * from test_runs;')"
  kill -TERM "$pid"
  wait "$pid" 2>/dev/null || true
  [ -z "$(ls -A "$away" 2>/dev/null)" ] || fail "left its marker in the pool once stopped: $(ls -A "$away")"
  [ "$(host_sql "select machine, ended >= started from test_runs order by id desc limit 1;")" = 'mac-b|1' ] ||
    fail "the run stopped has no end: $(host_sql 'select * from test_runs;')"

  mkdir -p "$TMP/mac-b/.config/ocnus/test-runs/runs"
  : > "$TMP/mac-b/.config/ocnus/test-runs/runs/1.$$.share"
  code=0
  (cd "$TMP/demo" && OCNUS_TEST_ON=mac-b OCNUS_SPACE=demo OCNUS_CARD=ABC-2 "$E" tests run test/run.sh >/dev/null 2>"$TMP/err") || code=$?
  [ "$code" = 3 ] || fail "exited $code, not 3 as the run here did after mac-b refused it: $(cat "$TMP/err")"
  [ "$(host_sql "select count(*) || ':' || sum(machine is null) || ':' || (select machine is null from test_runs order by id desc limit 1)
      from test_runs;")" = '3:1:1' ] ||
    fail "kept a row of mac-b's for a run it refused, or did not record the run here: $(host_sql 'select * from test_runs;')"
  [ -z "$(ls -A "$away" 2>/dev/null)" ] || fail "left its marker in the pool after a refusal: $(ls -A "$away")"
}

# A home for `tests host add`, apart from away_demo's: mac-a, whose settings
# name no host, with stand-ins for ssh-keyscan, tailscale and ssh, and mac-b
# behind them, which has nothing of ocnus yet. ssh-keyscan answers for mac-b
# alone, with two host keys and a comment on stderr, as it does. tailscale's
# status --json gives this machine's two addresses. ssh plays the human's own
# login: for me@mac-b, it runs the command words with sh, as mac-b's own
# user, its HOME $TMP/mac-b and its SHELL a stand-in login shell that prints
# a line of its profile, then runs what it was given with node's folder,
# $TMP/mac-b/node-bin, on its PATH. Any other destination cannot be reached.
# Each logs its calls, a line each, in one write. The case's copy of the
# repo gets cli/take-run, which a clone and the npm package have, and which
# setup does not give a case.
host_demo() {
  mkdir -p "$TMP/mac-b/node-bin" "$HOME/.config/ocnus"
  cp "$ROOT/cli/take-run" "$REPO/cli/take-run"
  machine_named mac-a
  printf '%s\n' '{"tests": "queue"}' > "$HOME/.config/ocnus/settings.json"
  export OCNUS_TAILSCALE_APP=$TMP/no-app/Tailscale
  printf '#!/bin/sh\nexit 0\n' | stand_in "$TMP/mac-b/node-bin/node"
  stand_in "$TMP/bin/ssh-keyscan" <<EOF
#!/usr/bin/env bash
printf -v args '[%s]' "\$@"
printf '%s\n' "\$args" >> "$TMP/keyscan-calls.log"
for host in "\$@"; do :; done
[ "\$host" = mac-b ] || exit 1
echo "# mac-b:22 SSH-2.0-OpenSSH_9.8" >&2
echo "mac-b ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHostKeyOfMacB"
echo "mac-b ecdsa-sha2-nistp256 AAAAE2VjZHNhLXNoYTItbmlzdHAyNTYAAAAIbmlzdHAyNTYHostKeyOfMacB"
EOF
  stand_in "$TMP/bin/tailscale" <<EOF
#!/usr/bin/env bash
printf -v args '[%s]' "\$@"
printf '%s\n' "\$args" >> "$TMP/tailscale-calls.log"
[ "\$*" = 'status --json' ] || exit 1
echo '{"BackendState":"Running","Self":{"DNSName":"mac-a.example.ts.net.","TailscaleIPs":["100.66.157.124","fd7a:115c:a1e0::4535:9d7d"]}}'
EOF
  stand_in "$TMP/mac-b-shell" <<EOF
#!/bin/sh
[ "\$1" = -lc ] || exit 64
echo "Welcome to mac-b"
PATH=$TMP/mac-b/node-bin:\$PATH
export PATH
exec /bin/sh -c "\$2"
EOF
  stand_in "$TMP/bin/ssh" <<EOF
#!/usr/bin/env bash
printf -v args '[%s]' "\$@"
printf '%s\n' "\$args" >> "$TMP/ssh-calls.log"
while [ "\$#" -gt 0 ]; do
  case \$1 in
    -o | -i) shift 2 ;;
    -*) shift ;;
    *) break ;;
  esac
done
dest=\$1
shift
if [ "\$dest" != me@mac-b ]; then
  echo "ssh: connect to host \${dest#*@} port 22: Connection refused" >&2
  exit 255
fi
exec /usr/bin/env -i HOME="$TMP/mac-b" SHELL="$TMP/mac-b-shell" PATH=/usr/bin:/bin /bin/sh -c "\$*"
EOF
}

# What `tests host add` could change: the settings file, ocnus's tests-send
# folder, what mac-b holds and the stand-ins' logs.
host_state() {
  cksum < "$HOME/.config/ocnus/settings.json"
  ls -la "$HOME/.config/ocnus/tests-send" 2>&1
  (cd "$TMP/mac-b" && find . | sort)
  cat "$TMP/keyscan-calls.log" "$TMP/tailscale-calls.log" "$TMP/ssh-calls.log" 2>/dev/null || true
}

# `tests host add mac-b me@mac-b` makes ocnus's key for test runs, with no
# passphrase and mode 600, records mac-b's host keys in ocnus's own known
# hosts, copies take-run to mac-b with a take-run.env naming node's folder
# there, names mac-b in "tests_hosts" beside what the settings held, and
# prints the authorized_keys line that pins the key to take-run there, from
# this machine's Tailscale addresses alone. Run again, it keeps the key and
# the known hosts as they were, and prints the same line. With --from, the
# line takes the patterns given in place of the Tailscale addresses, and no
# Tailscale is asked.
case_tests_host_add_makes_copies_names_and_prints() {
  host_demo
  local out code=0 keys=$HOME/.config/ocnus/tests-send line pub known again
  out=$("$E" tests host add mac-b me@mac-b 2>"$TMP/err") || code=$?
  [ "$code" = 0 ] || { fail "exited $code: $out $(cat "$TMP/err")"; return; }
  [ -f "$keys/id_ed25519" ] && [ -f "$keys/id_ed25519.pub" ] || fail "did not make the key and its .pub: $(ls -la "$keys" 2>&1)"
  [ "$(perl -e 'printf "%o\n", (stat $ARGV[0])[2] & 07777' "$keys/id_ed25519")" = 600 ] || fail "the key is not mode 600: $(ls -la "$keys")"
  ssh-keygen -y -P '' -f "$keys/id_ed25519" >/dev/null 2>&1 || fail "the key has a passphrase, or is not a key"
  grep -qx 'mac-b ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHostKeyOfMacB' "$keys/known_hosts" &&
    grep -qx 'mac-b ecdsa-sha2-nistp256 AAAAE2VjZHNhLXNoYTItbmlzdHAyNTYAAAAIbmlzdHAyNTYHostKeyOfMacB' "$keys/known_hosts" ||
    fail "did not record mac-b's host keys: $(cat "$keys/known_hosts" 2>&1)"
  cmp -s "$ROOT/cli/take-run" "$TMP/mac-b/.local/share/ocnus/take-run" || fail "did not copy take-run's bytes to mac-b"
  [ -x "$TMP/mac-b/.local/share/ocnus/take-run" ] || fail "take-run on mac-b is not a program"
  [ "$(cat "$TMP/mac-b/.local/share/ocnus/take-run.env" 2>&1)" = "NODE_DIR=$TMP/mac-b/node-bin" ] ||
    fail "take-run.env does not name node's folder on mac-b: $(cat "$TMP/mac-b/.local/share/ocnus/take-run.env" 2>&1)"
  [ "$(cd "$TMP/mac-b/.local/share/ocnus" && ls -A | tr '\n' ' ')" = 'take-run take-run.env ' ] ||
    fail "left more than take-run and take-run.env on mac-b: $(ls -A "$TMP/mac-b/.local/share/ocnus")"
  jq -e '.tests_hosts == {"mac-b": "me@mac-b"} and .tests == "queue"' "$HOME/.config/ocnus/settings.json" >/dev/null ||
    fail "did not name mac-b beside what the settings held: $(cat "$HOME/.config/ocnus/settings.json")"
  "$E" tests --json | jq -e '.hosts == {"mac-b": "me@mac-b"}' >/dev/null || fail "tests --json does not list mac-b: $("$E" tests --json 2>&1)"
  case $("$E" tests 2>&1) in *'mac-b (me@mac-b)'*) ;; *) fail "tests does not list mac-b: $("$E" tests 2>&1)" ;; esac
  pub=$(cut -d ' ' -f 2 "$keys/id_ed25519.pub")
  line=$(grep '^restrict,' <<< "$out") || line=''
  [ "$line" = "restrict,from=\"100.66.157.124,fd7a:115c:a1e0::4535:9d7d\",command=\"$TMP/mac-b/.local/share/ocnus/take-run\" ssh-ed25519 $pub ocnus test runs from mac-a" ] ||
    fail "did not print the line that pins the key: $out"
  known=$(cat "$keys/known_hosts")
  again=$("$E" tests host add mac-b me@mac-b 2>"$TMP/err") || fail "exited non-zero run again: $again $(cat "$TMP/err")"
  [ "$(cut -d ' ' -f 2 "$keys/id_ed25519.pub")" = "$pub" ] || fail "made a new key when run again"
  [ "$(cat "$keys/known_hosts")" = "$known" ] || fail "changed the known hosts when run again: $(cat "$keys/known_hosts")"
  [ "$(grep '^restrict,' <<< "$again")" = "$line" ] || fail "printed another line when run again: $again"
  rm -f "$TMP/tailscale-calls.log"
  out=$("$E" tests host add mac-b me@mac-b --from 192.168.1.0/24 2>"$TMP/err") || fail "exited non-zero with --from: $out $(cat "$TMP/err")"
  [ "$(grep '^restrict,' <<< "$out")" = "restrict,from=\"192.168.1.0/24\",command=\"$TMP/mac-b/.local/share/ocnus/take-run\" ssh-ed25519 $pub ocnus test runs from mac-a" ] ||
    fail "did not put --from's patterns in from=: $out"
  [ ! -e "$TMP/tailscale-calls.log" ] || fail "asked Tailscale though --from was given: $(cat "$TMP/tailscale-calls.log")"
}

# Only the human sets a machine up: in the session of an agent ocnus
# started, `tests host add` is refused, and so is a bad name, a bad
# destination, bad --from patterns, no Tailscale with no --from, and a
# machine ssh-keyscan gets no host key from. Each says why, and leaves the
# settings, ocnus's tests-send folder and mac-b as they were, having made
# no key. But for the last, which asks ssh-keyscan, no stand-in is called.
case_tests_host_add_refuses_what_is_not_the_humans() {
  host_demo
  local row set args said before out code a
  local -a words
  while IFS='|' read -r row set args said; do
    [ -n "$row" ] || continue
    IFS='~' read -r -a words <<< "$args"
    [ "$row" != 'no Tailscale' ] || rm -f "$TMP/bin/tailscale"
    before=$(host_state)
    code=0
    # shellcheck disable=SC2086
    out=$(env ${set#-} "$E" tests host add "${words[@]}" 2>&1) || code=$?
    [ "$code" != 0 ] || fail "$row: exited 0: $out"
    case $out in *"$said"*) ;; *) fail "$row: did not say '$said': $out" ;; esac
    [ ! -e "$HOME/.config/ocnus/tests-send" ] || fail "$row: made ocnus's tests-send: $(ls -la "$HOME/.config/ocnus/tests-send")"
    if [ "$row" = 'no host key' ]; then
      a=$(cat "$TMP/keyscan-calls.log" 2>/dev/null) || a=''
      [ "$a" = '[-T][5][mac-c]' ] || fail "$row: did not ask ssh-keyscan for mac-c alone: $a"
      rm -f "$TMP/keyscan-calls.log" "$TMP/tailscale-calls.log"
    fi
    [ "$(host_state)" = "$before" ] || fail "$row: changed something: $(diff <(printf '%s\n' "$before") <(host_state))"
  done <<EOF
an agent's card|OCNUS_CARD=LAB-706 OCNUS_SPACE=ocnus|mac-b~me@mac-b|only you set a machine up to take test runs
the write-up profile|CLAUDE_CODE_AGENT=ocnus-write-up|mac-b~me@mac-b|only you set a machine up to take test runs
the build profile|CLAUDE_CODE_AGENT=ocnus-build|mac-b~me@mac-b|only you set a machine up to take test runs
a name with a space|-|mac b~me@mac-b|'mac b' is not a machine's name
a name with a slash|-|mac/b~me@mac-b|'mac/b' is not a machine's name
a destination with a space|-|mac-b~me@mac b|'me@mac b' is not an SSH destination
a destination that is an option|-|mac-b~-oProxyCommand=x|'-oProxyCommand=x' is not an SSH destination
no destination|-|mac-b|usage: ocnus tests host add
from with a quote|-|mac-b~me@mac-b~--from~1.2.3.4" x|'1.2.3.4" x' is not a list of addresses
from with nothing|-|mac-b~me@mac-b~--from|usage: ocnus tests host add
no Tailscale|-|mac-b~me@mac-b|Tailscale is not installed
no host key|-|mac-c~me@mac-c~--from~10.0.0.1|ssh-keyscan got no host key from mac-c
EOF
}

# The receiving command answers `status` with one line and exit 0, reading
# no header and making no folder: the processors getconf counts, a load
# average, the live entries of mac-b's own pool, a dead one left out, and
# the tools missing, node when take-run.env names a folder with none. On a
# machine with node in /usr/bin or /bin, it cannot be missing, so that check
# is not run there.
case_tests_away_take_run_answers_its_status() {
  away_demo
  local cpus out code runs
  cpus=$(getconf _NPROCESSORS_ONLN)
  mkdir -p "$TMP/mac-b/.config/ocnus/test-runs/runs"
  for runs in 0 1; do
    [ "$runs" = 0 ] || : > "$TMP/mac-b/.config/ocnus/test-runs/runs/1.$$.share"
    : > "$TMP/mac-b/.config/ocnus/test-runs/runs/2.999999.wait"
    code=0
    take_direct shut status /dev/null || code=$?
    [ "$code" = 0 ] || fail "runs=$runs: exited $code, not 0: $(cat "$TMP/take-err")"
    [ ! -s "$TMP/take-err" ] || fail "runs=$runs: said something on stderr: $(cat "$TMP/take-err")"
    out=$(cat "$TMP/take-out")
    [[ $out =~ ^ocnus-take-run\ 1\ cpus=$cpus\ load=[0123456789]+(\.[0123456789]+)?\ runs=$runs\ missing=$ ]] ||
      fail "runs=$runs: did not answer with $cpus processors, a load, $runs runs and nothing missing: $out"
    [ -z "$(away_from)" ] || fail "runs=$runs: made a folder: $(away_from)"
  done
  [ ! -x /usr/bin/node ] && [ ! -x /bin/node ] || return 0
  mkdir -p "$TMP/empty"
  printf 'NODE_DIR=%s\n' "$TMP/empty" > "$TMP/mac-b/.local/share/ocnus/take-run.env"
  take_direct shut status /dev/null || fail "no node: exited non-zero: $(cat "$TMP/take-err")"
  case $(cat "$TMP/take-out") in *' missing=node') ;; *) fail "no node: did not say node is missing: $(cat "$TMP/take-out")" ;; esac
}

# With sending on and the runs set to queue, a run that would wait its turn
# here, behind a run going in mac-a's pool, asks each machine "tests_hosts"
# names for its status, mac-d's refused key among them, and goes by itself
# to the free machine with the most processors, the first by name on a tie.
# A machine with a run going, a load of half its processors or more, a tool
# missing, an answer of another version, or no answer is not free. mac-c's
# status is answered, but a run sent there cannot reach it, so a run it was
# picked for runs here, saying so. Each row gives what mac-b and mac-c say
# (- for no file: mac-b's own take-run answers, and mac-c cannot be
# reached), a jq filter on the settings, a variable, whether the run is in
# the demo or in a copy of it in ABC-2's task folder, its command, whether
# the machines are asked, the machine sent the run, where it ran and the
# line said. The rows that stay here ask nothing, and those that send it run
# it there as OCNUS_TEST_ON does. A run of a card on the fast track stays
# here only when test/run.sh would fast-track it: it names areas, in the
# card's task folder. Its whole suite, or a run outside a task folder whose
# OCNUS_CARD is on it, would wait its turn, so it goes. Only the human turns sending on or off: an agent's
# session is refused, with the file left as it was.
case_tests_away_picks_a_free_machine_by_itself() {
  away_demo
  local row b c filter set dir cmd asked sent where said code out calls want before agent
  local task=$HOME/.config/ocnus/spaces/shop/tasks/abc-2-fix/ocnus
  local free4='ocnus-take-run 1 cpus=4 load=0.50 runs=0 missing='
  local free8='ocnus-take-run 1 cpus=8 load=0.00 runs=0 missing='
  local free2='ocnus-take-run 1 cpus=2 load=0.10 runs=0 missing='
  mkdir -p "$TMP/status" "${task%/*}"
  cp -R "$TMP/demo" "$task"
  while IFS='|' read -r row b c filter set dir cmd asked sent where said; do
    [ -n "$row" ] || continue
    rm -f "$HOME/ran" "$TMP/mac-b/ran" "$TMP/ssh-calls.log" "$TMP/status/mac-b" "$TMP/status/mac-c"
    rm -rf "$TMP/mac-b/.config/ocnus/test-runs/runs" "$HOME/.config/ocnus/test-runs/runs"
    [ "$b" = - ] || printf '%s\n' "$b" > "$TMP/status/mac-b"
    [ "$c" = - ] || printf '%s\n' "$c" > "$TMP/status/mac-c"
    [ "$filter" != - ] || filter=.
    jq -n --argjson base '{"tests": "queue", "tests_send": true, "tests_hosts": {"mac-b": "me@mac-b", "mac-c": "me@mac-c", "mac-d": "me@mac-d"}}' \
      "\$base | $filter" > "$HOME/.config/ocnus/settings.json" || { fail "$row: bad filter $filter"; continue; }
    if [ "$row" != 'no run going here' ]; then
      mkdir -p "$HOME/.config/ocnus/test-runs/runs"
      : > "$HOME/.config/ocnus/test-runs/runs/1.$$.share"
    fi
    if [ "$row" = 'busy when sent' ]; then
      mkdir -p "$TMP/mac-b/.config/ocnus/test-runs/runs"
      : > "$TMP/mac-b/.config/ocnus/test-runs/runs/1.$$.share"
    fi
    code=0
    [ "$dir" = task ] && dir=$task || dir=$TMP/demo
    # shellcheck disable=SC2086
    out=$(cd "$dir" && env ${set#-} "$E" tests run $cmd 2>"$TMP/err") || code=$?
    [ "$code" = 3 ] || fail "$row: exited $code, not 3: $out $(cat "$TMP/err")"
    case $where in
      here)
        [ -e "$HOME/ran" ] || fail "$row: did not run the tests here: $out $(cat "$TMP/err")"
        [ ! -e "$TMP/mac-b/ran" ] || fail "$row: ran the tests on mac-b"
        ;;
      there)
        [ -e "$TMP/mac-b/ran" ] || fail "$row: did not run the tests on mac-b: $out $(cat "$TMP/err")"
        [ ! -e "$HOME/ran" ] || fail "$row: ran the tests here too"
        ;;
    esac
    calls=$(cat "$TMP/ssh-calls.log" 2>/dev/null) || calls=''
    if [ "$asked" = no ]; then
      [ -z "$calls" ] || fail "$row: called ssh: $calls"
    else
      for want in me@mac-b me@mac-c me@mac-d; do
        grep -qxF "[-T][-o][BatchMode=yes][-o][IdentitiesOnly=yes][-o][StrictHostKeyChecking=yes][-o][UserKnownHostsFile=$HOME/.config/ocnus/tests-send/known_hosts][-i][$HOME/.config/ocnus/tests-send/id_ed25519][-o][ConnectTimeout=3][$want][status]" <<< "$calls" ||
          fail "$row: did not ask $want for its status over ocnus's key: $calls"
      done
    fi
    want=$(sed -n 's/.*\[\(me@[^]]*\)\]\[run\]$/\1/p' <<< "$calls")
    [ "$want" = "${sent#-}" ] || fail "$row: sent the run to '$want', not $sent: $calls"
    [ "$(tail -n 1 "$TMP/err")" = 'err: staged unstaged untracked' ] || fail "$row: did not print the run's stderr: $(cat "$TMP/err")"
    [ "$(sed '$d' "$TMP/err")" = "$said" ] || fail "$row: did not say just '$said': $(cat "$TMP/err")"
    [ -z "$(away_left)" ] || fail "$row: left something behind on mac-a: $(away_left)"
  done <<EOF
mac-c busy|$free4|${free8/runs=0/runs=1}|-|-|-|test/run.sh|yes|me@mac-b|there|
more processors|$free4|$free8|-|-|-|test/run.sh|yes|me@mac-c|here|ocnus: running here: mac-c, which was picked as free, did not take the run: it could not be reached at me@mac-c: ssh: connect to host mac-c port 22: Connection refused.
a tie|$free8|$free8|-|-|-|test/run.sh|yes|me@mac-b|there|
half loaded|${free8/load=0.00/load=4.00}|$free2|-|-|-|test/run.sh|yes|me@mac-c|here|ocnus: running here: mac-c, which was picked as free, did not take the run: it could not be reached at me@mac-c: ssh: connect to host mac-c port 22: Connection refused.
a tool missing|${free8/missing=/missing=node,jq}|$free2|-|-|-|test/run.sh|yes|me@mac-c|here|ocnus: running here: mac-c, which was picked as free, did not take the run: it could not be reached at me@mac-c: ssh: connect to host mac-c port 22: Connection refused.
version 0|${free8/take-run 1/take-run 0}|$free2|-|-|-|test/run.sh|yes|me@mac-c|here|ocnus: running here: mac-c, which was picked as free, did not take the run: it could not be reached at me@mac-c: ssh: connect to host mac-c port 22: Connection refused.
out of reach|$free4|-|-|-|-|test/run.sh|yes|me@mac-b|there|
busy when sent|$free4|${free8/runs=0/runs=1}|-|-|-|test/run.sh|yes|me@mac-b|here|ocnus: running here: mac-b, which was picked as free, did not take the run: it refused a run, since this machine is busy with a test run of its own.
no machine free|${free4/runs=0/runs=1}|${free8/load=0.00/load=7.50}|-|-|-|test/run.sh|yes|-|here|
send off|$free4|$free8|.tests_send = false|-|-|test/run.sh|no|-|here|
send left out|$free4|$free8|del(.tests_send)|-|-|test/run.sh|no|-|here|
runs share|$free4|$free8|.tests = "share"|-|-|test/run.sh|no|-|here|
no run going here|$free4|$free8|-|-|-|test/run.sh|no|-|here|
areas on the fast track|$free4|$free8|.fast = ["ABC-2"]|-|task|test/run.sh alpha|no|-|here|
the whole suite on the fast track|$free4|${free8/runs=0/runs=1}|.fast = ["ABC-2"]|-|task|test/run.sh|yes|me@mac-b|there|
OCNUS_CARD on the fast track|$free4|${free8/runs=0/runs=1}|.fast = ["ABC-2"]|OCNUS_CARD=abc-2|-|test/run.sh alpha|yes|me@mac-b|there|
a shard|$free4|$free8|-|OCNUS_TEST_SHARD=1/1|-|test/run.sh|no|-|here|
jobs|$free4|$free8|-|OCNUS_TEST_JOBS=1|-|test/run.sh|no|-|here|
times|$free4|$free8|-|OCNUS_TEST_TIMES=$TMP/times|-|test/run.sh|no|-|here|
EOF

  printf '%s\n' '{"tests": "queue", "tests_hosts": {"mac-b": "me@mac-b"}}' > "$HOME/.config/ocnus/settings.json"
  for agent in OCNUS_CARD=ABC-2 CLAUDE_CODE_AGENT=ocnus-build OCNUS_SPACE=shop; do
    before=$(cksum < "$HOME/.config/ocnus/settings.json")
    if out=$(env "$agent" "$E" tests send on 2>&1); then fail "$agent: tests send on exited zero: $out"; fi
    case $out in *'only you turn sending on or off'*) ;; *) fail "$agent: did not say only the human turns sending on: $out" ;; esac
    [ "$(cksum < "$HOME/.config/ocnus/settings.json")" = "$before" ] || fail "$agent: changed the settings: $(cat "$HOME/.config/ocnus/settings.json")"
  done
  for want in on off; do
    out=$("$E" tests send "$want" 2>&1) || fail "tests send $want exited non-zero: $out"
    out=$("$E" tests --json 2>&1) || fail "tests --json exited non-zero: $out"
    [ "$(jq -c '.send' <<< "$out")" = "$([ "$want" = on ] && echo true || echo false)" ] || fail "tests --json does not say send is $want: $out"
    out=$("$E" tests 2>&1) || fail "tests exited non-zero: $out"
    grep -q "^Sending is $want: " <<< "$out" || fail "tests does not say sending is $want: $out"
  done
  [ "$(jq -c '.tests_hosts' "$HOME/.config/ocnus/settings.json")" = '{"mac-b":"me@mac-b"}' ] ||
    fail "tests send changed the rest of the settings: $(cat "$HOME/.config/ocnus/settings.json")"
  if out=$("$E" tests send maybe 2>&1); then fail "tests send maybe exited zero: $out"; fi
}
