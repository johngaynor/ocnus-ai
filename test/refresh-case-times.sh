# Tests for scripts/refresh-case-times, the dev script that rewrites
# test/case-times, the times test/run.sh splits the shards by, from a run's
# times files, or from a Tests run's artifacts on GitHub. Each case copies
# the script into a throwaway clone, $TMP/clone, whose test/case-times it
# rewrites, with a stand-in for gh. Sourced by test/run.sh.

# The clone's list of case times, before the script runs: a line for a case
# that has gone, and a time for case_a that a run brings up to date.
OLD_TIMES='9.000 install case_a
3.000 install case_gone'

# The list the times of times_files make: each case that passed and has a
# time, sorted by area and then case.
NEW_TIMES='1.500 install case_a
0.250 install case_d
14.000 task case_f'

# A clone with the script and the old list.
times_clone() {
  mkdir -p "$TMP/clone/scripts" "$TMP/clone/test"
  cp "$ROOT/scripts/refresh-case-times" "$TMP/clone/scripts/"
  printf '%s\n' "$OLD_TIMES" > "$TMP/clone/test/case-times"
}

# The times files two shards' runs wrote with OCNUS_TEST_TIMES, into the
# folder $1, as $1/1 and $1/2, or as each shard's artifact,
# $1/case-times-<i>-of-2/case-times, when $2 is artifacts. Of the first
# shard's cases, case_b failed and the run took no time of case_c's.
times_files() {
  local one=$1/1 two=$1/2
  if [ "${2:-}" = artifacts ]; then
    one=$1/case-times-1-of-2/case-times two=$1/case-times-2-of-2/case-times
  fi
  mkdir -p "$(dirname "$one")" "$(dirname "$two")"
  printf '%s\n' '1.500 0.300 0.200 passed install case_a' '2.000 0.400 0.100 failed install case_b' \
    '- - - passed install case_c' > "$one"
  printf '%s\n' '0.250 0.100 0.100 passed install case_d' '14.000 3.000 2.000 passed task case_f' > "$two"
}

# A stand-in for gh: `run list` answers with the id in $TMP/gh-newest, as
# --jq gives it, and `run download <id> ... --dir <dir>` copies the folders
# in $TMP/artifacts/<id> into <dir>, as gh puts each artifact a pattern
# matches in a folder of its own. Every call is logged.
stub_gh_runs() {
  cat > "$TMP/bin/gh" <<EOF
#!/usr/bin/env bash
echo "\$*" >> "$TMP/gh-calls.log"
case "\$1 \$2" in
  'run list') cat "$TMP/gh-newest" ;;
  'run download')
    id=\$3 dir=
    while [ "\$#" -gt 0 ]; do
      [ "\$1" != --dir ] || dir=\$2
      shift
    done
    [ -d "$TMP/artifacts/\$id" ] || { echo "no artifacts for \$id" >&2; exit 1; }
    mkdir -p "\$dir"
    cp -R "$TMP/artifacts/\$id/." "\$dir/" ;;
  *) exit 2 ;;
esac
EOF
  chmod +x "$TMP/bin/gh"
}

# Run the clone's script with the arguments given. What it prints goes in
# $TMP/out, its exit code in $code.
refresh_times() {
  code=0
  "$TMP/clone/scripts/refresh-case-times" "$@" > "$TMP/out" 2>&1 || code=$?
}

# Each way in writes the list from the cases that passed, with their times,
# sorted by area and then case, and drops the line of a case that has gone:
# from times files named, from a run named by its id, and from the newest
# Tests run that passed, which gh is asked for.
case_refresh_case_times_writes_the_times_of_the_cases_that_passed() {
  local row
  times_clone
  stub_gh_runs
  times_files "$TMP/files"
  times_files "$TMP/artifacts/41" artifacts
  echo 41 > "$TMP/gh-newest"
  for row in files id newest; do
    printf '%s\n' "$OLD_TIMES" > "$TMP/clone/test/case-times"
    : > "$TMP/gh-calls.log"
    case $row in
      files) refresh_times "$TMP/files/1" "$TMP/files/2" ;;
      id) refresh_times --run 41 ;;
      newest) refresh_times --run ;;
    esac
    [ "$code" = 0 ] || fail "$row: exited $code: $(cat "$TMP/out")"
    [ "$(cat "$TMP/clone/test/case-times")" = "$NEW_TIMES" ] ||
      fail "$row: the list is not the times of the cases that passed: $(cat "$TMP/clone/test/case-times")"
    grep -qF 'Wrote the times of 3 cases to test/case-times' "$TMP/out" ||
      fail "$row: did not say what it wrote: $(cat "$TMP/out")"
    case $row in
      files) [ ! -s "$TMP/gh-calls.log" ] || fail "files: asked GitHub: $(cat "$TMP/gh-calls.log")" ;;
      id)
        grep -q '^run download 41 ' "$TMP/gh-calls.log" || fail "id: did not fetch run 41: $(cat "$TMP/gh-calls.log")"
        ! grep -q '^run list' "$TMP/gh-calls.log" || fail "id: looked for the newest run though it was named" ;;
      newest)
        grep -q '^run list --workflow tests.yml --status success ' "$TMP/gh-calls.log" ||
          fail "newest: did not ask for the newest Tests run that passed: $(cat "$TMP/gh-calls.log")"
        grep -q '^run download 41 ' "$TMP/gh-calls.log" || fail "newest: did not fetch run 41: $(cat "$TMP/gh-calls.log")" ;;
    esac
  done
}

# A run that lacks any shard's times, as when a shard failed, would drop the
# times of every case in that shard, so the script refuses it, naming the
# shard, and leaves the list as it was.
case_refresh_case_times_refuses_a_run_missing_a_shard() {
  times_clone
  stub_gh_runs
  times_files "$TMP/artifacts/7" artifacts
  rm -r "$TMP/artifacts/7/case-times-2-of-2"
  refresh_times --run 7
  [ "$code" != 0 ] || fail "wrote the list from a run that lacks a shard: $(cat "$TMP/out")"
  grep -qF 'shard 2 of 2' "$TMP/out" || fail "did not name the shard it lacks: $(cat "$TMP/out")"
  [ "$(cat "$TMP/clone/test/case-times")" = "$OLD_TIMES" ] ||
    fail "changed the list: $(cat "$TMP/clone/test/case-times")"
}
