# The helpers that more than one chats area uses: test/brainstorm.sh, the
# tests for the Brainstorm chats, and test/orchestrate.sh, those for the
# Orchestrate chats, which `ocnus brainstorm` and `ocnus orchestrate` keep
# with the same code (cli/lib/brainstorm.sh). Each of them sources this file
# as it loads, after the helpers every case has, in test/helpers/, which
# test/run.sh sources first. This file is not an area: test/run.sh takes no
# file in a folder for one. A helper that only one chats area uses is in
# that area's file.

# The space demo, with two repos on this machine and one that is not, and
# the Linear team ABC, on a machine set up by install, with the harness,
# herdr-core and the machine's boot stood in for and the Herdr app closed.
# Every call to them so far is forgotten.
chat_demo() {
  mkdir -p "$HOME/Dev/api/.git" "$HOME/Dev/web/.git"
  "$E" install >/dev/null || fail "install exited non-zero"
  "$E" space new demo "$HOME/Dev/api" "$HOME/Dev/web" >/dev/null 2>&1 || fail "space new exited non-zero"
  printf '%s\n' '~/Dev/gone' >> "$P/demo/repos"
  "$E" space team demo ABC >/dev/null || fail "space team exited non-zero"
  stub claude
  chat_core
  chat_boot
  herdr_as closed
  rm -f "$TMP/hc-calls.log" "$TMP/herdr-calls.log" "$TMP/hc-env.log" "$TMP/herdr-env.log"
}

# The Herdr app is open, with demo's Herdr space and the Dashboard's, named
# Dashboard as `ocnus dashboard` names it, in the Dashboard's folder, which
# need not have been made, each with no tab.
dashboard_open() {
  jq -n --arg dash "$HOME/.config/ocnus/dashboard" --arg demo "$P/demo" '{recent: [], spaces: [
      {id: "sp-demo", name: "demo", folder: $demo, tabs: []},
      {id: "sp-dash", name: "Dashboard", folder: $dash, tabs: []}]}' > "$TMP/herdr-ls.json"
  herdr_as running
}

# A stand-in for sysctl, which `ocnus brainstorm` reads the machine's boot
# from, before Linux's /proc: whatever it is asked, it prints what
# $TMP/boot holds, boot-1 to begin with, so that a case restarts the machine
# by writing another boot there (restart).
chat_boot() {
  echo boot-1 > "$TMP/boot"
  { printf '#!/usr/bin/env bash\nT=%q\n' "$TMP"; cat <<'EOF'; } > "$TMP/bin/sysctl"
printf '%s\n' "$*" >> "$T/sysctl-calls.log"
cat "$T/boot"
EOF
  chmod +x "$TMP/bin/sysctl"
}

# The machine restarts: its boot is the next one, and no chat runs, since
# each chat's terminal ends with it, and none comes back.
restart() {
  local n
  n=$(sed 's/^boot-//' "$TMP/boot")
  echo "boot-$((n + 1))" > "$TMP/boot"
  rm -f "$TMP/hc-ls.json"
}

# Record session $2 for the chat with ID $1, as `brainstorm --new` records
# the one it starts claude with, and with kept, the transcript Claude Code
# keeps of that session, in a folder of its own, whose name starts with a -.
chat_session() {
  sqlite3 "$HOME/.config/ocnus/ocnus.db" "update brainstorm set session = '$2' where id = '$1';"
  if [ "${3:-}" = kept ]; then
    mkdir -p "$HOME/.claude/projects/-Users-me-demo"
    : > "$HOME/.claude/projects/-Users-me-demo/$2.jsonl"
  fi
}

# The ID of the chat that shows, as `brainstorm $1 --json` says.
showing() { jq -r '.showing' <<< "$(chat_json "$1")" 2>&1; }

# hc's runs, each given a terminal of its own, t11, then t12 and so on, in
# place of the t9 stub_core gives every one, by a stand-in put in front.
hc_numbers_runs() {
  mv "$TMP/bin/hc" "$TMP/hc-core"
  { printf '#!/usr/bin/env bash\nT=%q\n' "$TMP"; cat <<'EOF'; } > "$TMP/bin/hc"
if [ "$1" = run ]; then
  "$T/hc-core" "$@" >/dev/null || exit
  n=$(cat "$T/hc-run-number" 2>/dev/null || echo 10)
  n=$((n + 1))
  echo "$n" > "$T/hc-run-number"
  printf '{"address":"t%s","state":"live"}\n' "$n"
  exit 0
fi
exec "$T/hc-core" "$@"
EOF
  chmod +x "$TMP/bin/hc"
}

# stub_core's hc, moved to $TMP/hc-stub, behind one that keeps what
# herdr-core keeps once a call has worked: the labels `hc label <t> k=v...`
# sets, in the terminal's `hc get` file and on its line of hc-ls.json, and
# the end of a terminal that `hc kill` ends, or that is sent /exit while
# $TMP/hc-ignores-exit-<t> is not there. A terminal that has ended is
# finished in its `hc get` file and exited in hc-ls.json. Once a send to
# terminal <t> has worked, it makes $TMP/hc-sent-<t>. A case that puts a
# stand-in of its own in front moves this one to $TMP/hc-core.
chat_core() {
  stub_core
  mv "$TMP/bin/hc" "$TMP/hc-stub"
  { printf '#!/usr/bin/env bash\nT=%q\n' "$TMP"; cat <<'EOF'; } > "$TMP/bin/hc"
"$T/hc-stub" "$@" || exit
t=${2:-}
# Run the jq program $2 on the JSON file $1, when it is there, with $t the
# terminal and the rest jq's arguments, and keep what it prints.
edit() {
  local f=$1 program=$2
  shift 2
  [ ! -f "$f" ] || { jq -c --arg t "$t" "$@" "$program" "$f" > "$f.next" && mv "$f.next" "$f"; }
}
ends() {
  edit "$T/hc-get-$t.json" '.state = "finished"'
  edit "$T/hc-ls.json" '.terminals |= map(if .address == $t then .state = "exited" else . end)'
}
case ${1:-} in
  label)
    shift 2
    for kv in "$@"; do
      edit "$T/hc-get-$t.json" '.labels[$k] = $v' --arg k "${kv%%=*}" --arg v "${kv#*=}"
      edit "$T/hc-ls.json" '.terminals |= map(if .address == $t then .labels[$k] = $v else . end)' \
        --arg k "${kv%%=*}" --arg v "${kv#*=}"
    done ;;
  kill) ends ;;
  send)
    [ "${3:-}" != /exit ] || [ -e "$T/hc-ignores-exit-$t" ] || ends
    : > "$T/hc-sent-$t" ;;
esac
exit 0
EOF
  chmod +x "$TMP/bin/hc"
}

# The terminals herdr-core lists, one argument each, as
# <address>:<space>:<state>[:<chat ID>[:<title>]]: a terminal labelled as a
# Brainstorm chat of that space, live or not, with the chat label of the
# chat it is when an ID is given, as `ocnus brainstorm` labels each chat it
# starts. `hc get` gives each one those labels and the labels of its tab,
# in demo's Herdr space, with ocnus.tab=Brainstorm, as a chat started before
# chats were named brainstorm: has, its keep off, no status, and the title
# given, which may hold a colon, or else the empty title hc gives a terminal
# no program has titled. With none, it lists no terminals.
chats() {
  local spec t space state id title labels terms='[]'
  for spec in "$@"; do
    IFS=: read -r t space state id title <<< "$spec"
    labels=$(jq -cn --arg space "$space" --arg id "$id" \
      '{"ocnus.brainstorm": $space} + (if $id == "" then {} else {"ocnus.brainstorm.chat": $id} end)')
    terms=$(jq -c --arg t "$t" --arg state "$state" --argjson labels "$labels" \
      '. + [{address: $t, agent: "claude-code", state: $state, labels: $labels}]' <<< "$terms")
    jq -cn --arg t "$t" --arg state "$state" --arg title "$title" --argjson labels "$labels" \
      '{address: $t, pid: 4300, state: (if $state == "live" then "live" else "finished" end), keep: false,
        title: $title, labels: ($labels + {"ocnus.tab": "Brainstorm", "herdr.space": "sp-demo", "herdr.tab": ("tb-" + $t)})}' \
      > "$TMP/hc-get-$t.json"
  done
  jq -n --argjson terms "$terms" '{terminals: $terms}' > "$TMP/hc-ls.json"
}

# What hc says the chat in terminal $1 is doing: $2, one of working,
# blocked, error, idle or done, as Claude Code reports it.
chat_doing() {
  jq -c --arg s "$2" '.status = {app: "claude-code", state: $s}' "$TMP/hc-get-$1.json" > "$TMP/hc-get-$1.next"
  mv "$TMP/hc-get-$1.next" "$TMP/hc-get-$1.json"
}

# A stand-in for `sleep` that logs the seconds it was given, as stub_sleep's
# does, then waits until there is a file $TMP/$1, for five seconds at most.
# --close sends a chat /exit in the background, and a second is long enough
# for that send to get as far as making the file, such as chat_core's
# hc-sent-<t>.
sleep_until() {
  { printf '#!/usr/bin/env bash\nT=%q\nF=%q\n' "$TMP" "$TMP/$1"; cat <<'EOF'; } > "$TMP/bin/sleep"
echo "$*" >> "$T/sleep-calls.log"
n=0
while [ ! -e "$F" ] && [ "$n" -lt 100 ]; do
  PATH=/usr/bin:/bin sleep 0.05
  n=$((n + 1))
done
EOF
  chmod +x "$TMP/bin/sleep"
}

# The record of the chats of space $1 (demo when left out), a line each, in
# the order of their tabs: ID, number, whether it is being closed, and its
# Claude session ID, with a | between.
chat_rows() {
  sqlite3 "$HOME/.config/ocnus/ocnus.db" \
    "select id, number, closing, coalesce(session, '') from brainstorm where space = '${1:-demo}' order by rowid;" 2>&1
}

# The chats an answer of `brainstorm --json` lists, in order, on one line,
# each as its ID, terminal and name: [["chA","t4","brainstorm: new"]].
listed() { jq -c '[.chats[]? | [.id, .terminal, .name]]' <<< "$1" 2>&1; }

# `brainstorm <space> --json`, which must exit zero, and print one line.
chat_json() {
  local out
  out=$("$E" brainstorm "$1" --json 2>"$TMP/err") || fail "brainstorm $1 --json exited non-zero: $(cat "$TMP/err")"
  printf '%s' "$out"
}

# The --name the last hc run gave, and its option $1's value.
run_opt() { jq -r --arg o "$1" '.[:index("--")] as $a | ($a | index($o)) as $i | if $i == null then "" else $a[$i + 1] end' "$TMP/hc-run.json"; }

# The prompt the chat's claude was given, from the last hc run.
chat_prompt() {
  jq -r '.[(index("--") + 1):][] | select(startswith("--append-system-prompt=")) | ltrimstr("--append-system-prompt=")' \
    "$TMP/hc-run.json"
}

# The statusLine command of the --settings= the last hc run gave claude.
settings_of_run() {
  jq -r '.[(index("--") + 1):][] | select(startswith("--settings=")) | ltrimstr("--settings=")' "$TMP/hc-run.json"
}

# What the chat's statusLine runs: the case's copy of ocnus, told where its
# folder is, with `usage record` and nothing after it.
CHAT_LINE() { printf "OCNUS_HOME='%s' '%s' usage record" "$HOME/.config/ocnus" "$REPO/cli/ocnus"; }

# Fail unless the last run exited non-zero, printed nothing on stdout, said
# why on one line that has $1, and started nothing. $2 says which run it was.
said_why() {
  [ ! -s "$TMP/out" ] || fail "printed on stdout ($2): $(cat "$TMP/out")"
  [ "$(grep -c '' "$TMP/err")" = 1 ] || fail "did not say why on one line ($2): $(cat "$TMP/err")"
  grep -qF -- "$1" "$TMP/err" || fail "did not say '$1' ($2): $(cat "$TMP/err")"
  [ ! -e "$TMP/hc-run.json" ] || fail "started a terminal ($2): $(cat "$TMP/hc-run.json")"
}
