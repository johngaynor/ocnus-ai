# The helpers and fixtures that more than one host area uses: the areas
# test/host-*.sh, the tests for recording the host (cli/lib/host.sh). Each of
# them sources this file as it loads, after the helpers every case has, in
# test/helpers/, which test/run.sh sources first. This file is not an area:
# test/run.sh takes no file in a folder for one. A helper that only one host
# area uses is in that area's file.

BLOCK='step: build
status: done
next: review
summary: Built the export.'

# A machine the recorder can run on: the space demo, herdr-core, and the
# Mac's tools as stand-ins. Every call to hc so far is forgotten.
host_demo() {
  "$E" space new demo >/dev/null
  stub_core
  stub_host
  : > "$TMP/hc-calls.log"
}
# Recording on, as `host on` leaves it, with every call to hc forgotten.
recording_on() {
  "$E" host on >/dev/null 2>"$TMP/err" || fail "host on exited non-zero: $(cat "$TMP/err")"
  : > "$TMP/hc-calls.log"
}
# Run the recorder as its terminal does, and fail when it exits non-zero.
record() {
  "$E" host record >"$TMP/out" 2>&1 || fail "host record exited non-zero: $(cat "$TMP/out")"
}
# What the machine holds, leaving out the host folder.
outside_host() { machine_snapshot | grep -v ' \./\.config/ocnus/host' || true; }

# --- ocnus's agents apart from the rest ---------------------------------

# The new columns of the reading, as cpu_agents|cpu_rest|mem_agents_mb|mem_rest_mb.
agents_row() { host_sql 'select cpu_agents, cpu_rest, mem_agents_mb, mem_rest_mb from readings;'; }

# --- each agent's card, phase and step --------------------------------------

# Sample $1 of mac_sample's Mac, at the time $2, with no terminal yet, and ps
# showing launchd alone: host_terminal adds each terminal and its processes.
work_sample() {
  mac_sample "$1" "$2"
  echo '{"terminals":[]}' > "$TMP/host/$1/hc-ls.json"
  host_tool "$1" ps '    1     0  20480'
  [ "$1" != 1 ] || cp "$TMP/host/1/hc-ls.json" "$TMP/hc-ls.json"
}
# A hand-off row for the card $1 of demo, put straight into the store, which
# a hand-off recorded for another card makes first:
#   handoff_row <card> <step> <status> [<next>]
handoff_row() {
  local db=$HOME/.config/ocnus/ocnus.db
  [ -f "$db" ] || "$E" task handoff demo ZZZ-9 <<< "$BLOCK" >/dev/null || fail "could not make the store"
  sqlite3 -init /dev/null "$db" "insert into handoffs (at, space, card, step, status, next)
    values (strftime('%Y-%m-%dT%H:%M:%SZ', 'now'), 'demo', '$1', '$2', '$3', nullif('${4:-}', ''));" ||
    fail "could not put a hand-off for $1"
}
# Each share of the reading at $1, or of every reading, a line each, in
# order of card, phase and step: card|phase|step|open|cpu|mem_mb, with an
# empty value as -.
shares_of() {
  host_sql "select coalesce(card, '-') || '|' || coalesce(phase, '-') || '|' || coalesce(step, '-') || '|' || open
      || '|' || coalesce(cpu, '-') || '|' || coalesce(mem_mb, '-')
    from shares ${1:+where at = $1} order by card, phase, step;"
}
# Whether the shares of each reading add up to its cpu_agents and
# mem_agents_mb, or are empty when it is: 1 for each reading that they do.
shares_add_up() {
  host_sql 'select (select round(sum(cpu), 2) from shares s where s.at = r.at) is round(r.cpu_agents, 2)
      and (select sum(mem_mb) from shares s where s.at = r.at) is r.mem_agents_mb
    from readings r order by at;'
}

# --- working or waiting -----------------------------------------------------

# How many agents each reading counts as working and as waiting, as
# agents|working|waiting, a reading a line.
working_rows() { host_sql "select agents || '|' || coalesce(working, '-') || '|' || coalesce(waiting, '-') from readings order by at;"; }
# Each share's card and whether its agent was working, as ABC-1:1, in order
# of reading and card, on one line, with an empty value as -.
working_shares() {
  host_sql "select coalesce(card, '-') || ':' || coalesce(working, '-') from shares order by at, card;" | tr '\n' ' ' | sed 's/ $//'
}

# --- each test run's share --------------------------------------------------

# Each test run's share of every reading, as run|at|cpu|mem_mb, in order of
# run and reading, with an empty value as -, on one line.
run_shares_of() {
  host_sql "select run || '|' || at || '|' || coalesce(cpu, '-') || '|' || coalesce(mem_mb, '-')
    from run_shares order by run, at;" | tr '\n' ' ' | sed 's/ $//'
}
# A test run of ABC-2's in api, started at $1, as `tests run` writes its row
# while its job, the process $2, runs.
going_run() {
  host_sql "insert into test_runs (card, repo, started, pid) values ('ABC-2', 'api', $1, $2);" >/dev/null
}

# --- each agent's time on the host and waiting on the model -----------------

# Each split, as at|card|phase|step|host_secs|model_secs, and the rest, the
# reading's seconds less the two, each to the millisecond, a line each, in
# order of reading and card, on one line.
splits_of() {
  host_sql "select x.at || '|' || x.card || '|' || x.phase || '|' || coalesce(x.step, '-') || '|'
      || printf('%.3f|%.3f|%.3f', x.host_secs, x.model_secs, r.secs - x.host_secs - x.model_secs)
    from splits x join readings r on r.at = x.at order by x.at, x.card;" | tr '\n' ' ' | sed 's/ $//'
}

# --- the network, and power and heat ----------------------------------------

# A share of the reading at $1, put straight into the store, of the card $2,
# in the phase $3 and the step $4, or none, at $5% of the cores and $6 MB. It
# does not say whether its agent was working, as a share from before they
# were told apart: share_in <at> <card> <phase> <step> <cpu> <mem>.
share_in() {
  host_sql "insert into shares (at, card, phase, step, open, cpu, mem_mb)
    values ($1, nullif('$2', ''), nullif('$3', ''), nullif('$4', ''), 1, $5, $6);" >/dev/null
}

# --- test runs --------------------------------------------------------------

# What run_demo, in test/host-tests.sh, adds to host_demo with recording on.
# caffeinate is a stand-in, so that no test run here holds this machine
# awake: stub_host's uname says Darwin.
run_repo() {
  rm -f "$TMP/bin/ps" "$TMP/bin/sleep" "$TMP/bin/date"
  stub_caffeinate
  API=$HOME/Dev/api
  git init -q -b main "$API"
  git -C "$API" -c user.name=t -c user.email=t@t commit -q --allow-empty -m init
  "$E" space add demo "$API" >/dev/null || fail "could not add api to demo"
  WT=$P/demo/tasks/abc-2-x/api
  mkdir -p "${WT%/*}"
  git -C "$API" worktree add -q -b feat/abc-2-x "$WT" main
  export OCNUS_SPACE=demo OCNUS_CARD=ABC-2
  cat > "$TMP/suite" <<'EOF'
#!/usr/bin/env bash
line=
read -r line || true
printf '%s %s\n' "${2:-}" "$line"
exit "${1:-0}"
EOF
  chmod +x "$TMP/suite"
}
# The rows of test_runs, a line each in order of id.
test_runs() { host_sql 'select * from test_runs order by id;'; }

# --- the report -------------------------------------------------------------

# 2026-11-29 12:00 UTC: now, for the report.
NOW=1795953600
# Recording on, now NOW, in UTC.
report_demo() {
  export TZ=UTC
  host_demo; recording_on
  host_tool 1 date "$NOW"
}
# Fail unless the report $1 has the line $2.
has_line() { printf '%s\n' "$1" | grep -qxF -- "$2" || fail "no line '$2' in: $1"; }

# --- the work, by step, phase and repo --------------------------------------

# A line of the work summed up: a step, a phase or a repo, $1, and its
# figures, $2.
work_line() { printf '  %-18s %s\n' "$1" "$2"; }
