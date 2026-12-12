# Tests for the questions that wait on the human (cli/lib/asks.sh): `task
# asks`, which lists them, `task answer`, which answers one with no one typing
# in the agent's tab, and `task hold`, the hook behind a permission prompt.
# They run against the real sqlite3, jq and git, with stand-ins for hc, gh
# and sleep. Sourced by test/run.sh.

# The id of the latest hand-off of the card $1 in demo: a question's id, while
# that hand-off is one.
row_id() { store_q "select id from handoffs where space = 'demo' and card = '$1' order by id desc limit 1"; }
# Every row of the card $1 in demo, a line each, oldest first.
card_rows() { store_q "select step || ' ' || status || ' ' || coalesce(next, '') from handoffs where card = '$1' order by id"; }

# The real sleep, whatever stand-in the case has put on PATH.
real_sleep() { PATH=/usr/bin:/bin sleep "$1"; }

# A stand-in for sleep that logs the seconds it was given, as stub_sleep's
# does, and pauses a moment whatever they are: a fiftieth of a second for a
# hook that hold_start started, which names ASKS_PAUSE to what it runs, so
# that it does not spin, and a tenth for anything else, so that a wait of
# half a minute is soon over. An answer's second is five of its hook's, so
# the hook has many looks in which to take an option before the answer gives
# up, however busy the machine is.
stub_short_sleep() {
  printf '#!/usr/bin/env bash\necho "$*" >> "%s"\nPATH=/usr/bin:/bin exec sleep "${ASKS_PAUSE:-0.1}"\n' \
    "$TMP/sleep-calls.log" | stand_in "$TMP/bin/sleep"
}

# The space demo, with a stand-in for herdr-core that runs no terminal yet,
# and a sleep that is over at once.
asks_demo() {
  space_made demo
  stub_core
  stub_short_sleep
  T=$P/demo/tasks
  ASKS_HOME=$HOME/.config/ocnus/asks
}

# Record the block $2 for the card $1 in demo, as its agent does.
hand() { printf '%s\n' "$2" | "$E" task handoff demo "$1" >/dev/null 2>&1 || fail "could not record a hand-off for $1: $2"; }

# The block a skill records, read from the skill itself: the first one in
# skills/$1/SKILL.md whose options line starts with $2, from its step line
# to its options line, with <forge> on the question line put as GitHub, the
# forge with no setting, and each other hint in angle brackets there put in
# place by $3, and no summary line.
skill_block() {
  awk -v first="options: $2" -v put="$3" '
    /^step: / { block = ""; on = 1 }
    on && /^summary: / { next }
    on && /^question: / { gsub(/<forge>/, "GitHub"); gsub(/<[^>]*>/, put) }
    on { block = block $0 "\n" }
    on && /^options: / { if (index($0, first) == 1) { printf "%s", block; exit } on = 0 }' \
    "$REPO/skills/$1/SKILL.md"
}

API_PR=https://github.com/acme/api/pull/7
WEB_PR=https://github.com/acme/web/pull/8

# ABC-1 waits on its approval, as sdlc-breakdown asks for it.
approval_waits() { hand ABC-1 "$(skill_block sdlc-breakdown approve ABC-1)"; }
# ABC-2 waits on a question of its agent's own, which sdlc-pr asks about a
# conflict, with a summary.
choice_waits() {
  hand ABC-2 'step: pr
status: needs-human
summary: The tests fail after the merge of main.
question: '"$WEB_PR"' is in conflict with main in app.ts. Keep both exports?
options: keep both exports | keep main'"'"'s | stop here'
}
# ABC-3 waits on its merge, as sdlc-pr asks for it, naming both pull requests.
merge_waits() { hand ABC-3 "$(skill_block sdlc-pr merged "$API_PR and $WEB_PR")"; }

# The tabs of the agents that asked, each with its agent's turn ended: t1 in
# ABC-1's write-up tab, which `task new` names after the card, t2 in ABC-2's
# task tab, and with any argument t3 in ABC-3's task tab too.
tabs_open() {
  if [ "$#" -gt 0 ]; then
    core_terminals ABC-1:t1 abc-2-fix-it:t2 abc-3-x:t3
    hc_term t3 done
  else
    core_terminals ABC-1:t1 abc-2-fix-it:t2
  fi
  hc_term t1 done
  hc_term t2 idle
}

# What hc says of the terminal $1 once it has taken a send, or once a wait on
# it has ended, as hc_term says it: the stand-in puts it in place then.
#   hc_after <terminal> <send|wait> <state> [<kind> [<agent|shell>]]
hc_after() {
  local t=$1 on=$2
  shift 2
  mv "$TMP/hc-get-$t.json" "$TMP/hc-get-$t.now"
  hc_term "$t" "$@"
  mv "$TMP/hc-get-$t.json" "$TMP/hc-get-$t.after-$on.json"
  mv "$TMP/hc-get-$t.now" "$TMP/hc-get-$t.json"
}

# What Claude Code hands a PermissionRequest hook: the Bash command $1 it
# asks to run, and its suggestions for allowing it from now on, the JSON list
# $2, or none.
permission_input() {
  jq -cn --arg cmd "$1" --argjson suggestions "${2:-[]}" '{session_id: "0b1c2d3e",
    transcript_path: "/tmp/t.jsonl", cwd: "/tmp", permission_mode: "default",
    hook_event_name: "PermissionRequest", tool_name: "Bash",
    tool_input: {command: $cmd, description: "Run the tests"}, permission_suggestions: $suggestions}'
}
# The suggestions Claude Code makes for a Bash command: a rule to add.
SUGGESTIONS='[{"type":"addRules","rules":[{"toolName":"Bash","ruleContent":"npm test:*"}],"behavior":"allow","destination":"localSettings"}]'

# Start the hook for the card $1 in the terminal $2 with the input $3, as
# Claude Code runs it beside a prompt, and wait until it has written its
# question. HOOK_PID is its process, HOOK_T its terminal and HOOK_ID its
# question's id, which is empty when it wrote none within 5 seconds.
hold_start() {
  local card=$1 n=0 f up
  up=$(printf '%s' "$1" | tr '[:lower:]' '[:upper:]')
  HOOK_T=$2 HOOK_ID=''
  printf '%s' "$3" > "$TMP/hook-in-$HOOK_T"
  HC_TERMINAL_ID=$HOOK_T ASKS_PAUSE=0.02 "$E" task hold demo "$card" < "$TMP/hook-in-$HOOK_T" \
    > "$TMP/hook-out-$HOOK_T" 2> "$TMP/hook-err-$HOOK_T" &
  HOOK_PID=$!
  while [ "$n" -lt 100 ]; do
    for f in "$ASKS_HOME/demo/$up"/p*.json; do
      [ -f "$f" ] && [ "$(jq -r .pid "$f" 2>/dev/null)" = "$HOOK_PID" ] || continue
      HOOK_ID=${f##*/}
      HOOK_ID=${HOOK_ID%.json}
      return 0
    done
    real_sleep 0.05
    n=$((n + 1))
  done
  fail "the hook for $card wrote no question within 5 seconds: $(cat "$TMP/hook-err-$HOOK_T")"
}
# Whether the process $1 has ended within 5 seconds.
ended() {
  local n=0
  while kill -0 "$1" 2>/dev/null; do
    [ "$n" -lt 100 ] || return 1
    real_sleep 0.05
    n=$((n + 1))
  done
}
# Wait for the hook hold_start started to end, and leave what it printed in
# HOOK_OUT and its exit code in HOOK_CODE. One still waiting after 5 seconds
# is stopped, and the case fails. $1 says what the case is.
hold_ends() {
  ended "$HOOK_PID" || { kill "$HOOK_PID" 2>/dev/null; fail "$1: the hook did not end"; }
  HOOK_CODE=0
  wait "$HOOK_PID" 2>/dev/null || HOOK_CODE=$?
  HOOK_OUT=$(cat "$TMP/hook-out-$HOOK_T")
  [ ! -s "$TMP/hook-err-$HOOK_T" ] || fail "$1: the hook wrote to stderr: $(cat "$TMP/hook-err-$HOOK_T")"
}
# Stop the hooks given by their processes, at the end of a case that leaves
# one waiting.
hold_stop() {
  local pid
  for pid in "$@"; do
    kill -CONT "$pid" 2>/dev/null
    kill "$pid" 2>/dev/null
    wait "$pid" 2>/dev/null
  done
}
# Every file ocnus keeps for the questions, a line each, or nothing.
asks_files() { [ ! -d "$ASKS_HOME" ] || (cd "$ASKS_HOME" && find . -type f | LC_ALL=C sort); }

# ABC-3's task, as `task start` makes it: a real repo for each name given,
# in demo, whose origin is on GitHub as acme/<name>, with a worktree on the
# task's branch, feat/abc-3-x, in the task's folder. git turns the origin's
# URL into the repo's local origin, a bare repo beside it, so that it still
# fetches from there. And a stand-in for gh.
merge_task() {
  local r repo
  for r in "$@"; do
    repo=$HOME/Dev/$r
    mkdir -p "$HOME/Dev"
    git init -q -b main "$repo.seed"
    git -C "$repo.seed" -c user.name=t -c user.email=t@t commit -q --allow-empty -m init
    git clone -q --bare "$repo.seed" "$repo.origin.git"
    git clone -q "$repo.origin.git" "$repo"
    rm -rf "$repo.seed"
    space_repo_made demo "$repo"
    git -C "$repo" worktree add -q --no-track -b feat/abc-3-x "$T/abc-3-x/$r" main ||
      fail "could not make the task's worktree of $r"
    git -C "$repo" config "url.$repo.origin.git.insteadOf" "https://github.com/acme/$r.git"
    git -C "$repo" remote set-url origin "https://github.com/acme/$r.git"
  done
  stub_gh
}
# How many times ocnus's watch on the merges was woken: each `hc run` of it.
watch_wakes() { grep -cF '"ocnus-merges"' "$TMP/hc-runs.jsonl" 2>/dev/null || true; }

# Run `task answer` with the arguments given, leaving what it said in OUT and
# its exit code in CODE.
answer() {
  CODE=0
  OUT=$("$E" task answer "$@" 2>&1) || CODE=$?
}
# Fail unless the answer was refused: a non-zero exit, with $2 in what it
# said. $1 says what the case is.
refused_with() {
  [ "$CODE" != 0 ] || fail "$1: task answer exited zero: $OUT"
  case $OUT in *"$2"*) ;; *) fail "$1: did not say '$2': $OUT" ;; esac
}

# The sends made through the stand-in hc, a line each: the terminal, then the
# text, without the -- that the human's own words go after. And every call
# that types into a terminal, send or keys.
hc_sends() { grep '^send ' "$TMP/hc-calls.log" 2>/dev/null | sed 's/^send //; s/^\([^ ]*\) -- /\1 /' || true; }
hc_typed() { grep -E '^(send|keys) ' "$TMP/hc-calls.log" 2>/dev/null || true; }

# Run `task asks demo --json` into ASKS, and fail when it exits non-zero or
# does not print JSON.
asks_json() {
  ASKS=$("$E" task asks demo --json 2>&1) || fail "task asks --json exited non-zero: $ASKS"
  printf '%s' "$ASKS" | jq -e . >/dev/null 2>&1 || fail "task asks --json did not print JSON: $ASKS"
}
# A value of the question of the card $1 in ASKS, as jq prints the filter $2.
ask_of() { printf '%s' "$ASKS" | jq -c --arg c "$1" ".questions[] | select(.card == \$c) | $2" 2>&1; }

# --- the list ---------------------------------------------------------------

# With no question waiting, in a space with no hand-offs or with none that
# waits, `task asks` says so and the JSON's list is empty. Before this change
# there was no such command.
case_asks_says_when_none_waits() {
  asks_demo
  local out
  out=$("$E" task asks demo 2>&1) || fail "task asks exited non-zero with no store: $out"
  [ "$out" = "No questions waiting on you in 'demo'." ] || fail "did not say that none waits, with no store: $out"
  out=$("$E" task asks demo --json 2>&1) || fail "task asks --json exited non-zero with no store: $out"
  [ "$out" = '{"space":"demo","questions":[]}' ] || fail "the JSON's list is not empty, with no store: $out"
  hand ABC-1 'step: define
status: done
next: plan
summary: Set the type to fix.'
  out=$("$E" task asks demo 2>&1) || fail "task asks exited non-zero: $out"
  [ "$out" = "No questions waiting on you in 'demo'." ] || fail "did not say that none waits: $out"
  out=$("$E" task asks --json demo 2>&1) || fail "task asks --json exited non-zero: $out"
  [ "$out" = '{"space":"demo","questions":[]}' ] || fail "the JSON's list is not empty: $out"
  # A question that has been answered no longer waits.
  approval_waits
  hand ABC-1 'step: breakdown
status: answered
answer: approve'
  out=$("$E" task asks demo --json 2>&1) || fail "task asks --json exited non-zero: $out"
  [ "$out" = '{"space":"demo","questions":[]}' ] || fail "listed a question that was answered: $out"
}

# It takes a space and --json alone, and names what it was given wrongly.
case_asks_checks_its_arguments() {
  asks_demo
  local out
  out=$("$E" task asks 2>&1) && fail "task asks exited zero with no space"
  case $out in *'usage: ocnus task asks <space> [--json]'*) ;; *) fail "no usage with no space: $out" ;; esac
  out=$("$E" task asks demo extra 2>&1) && fail "task asks exited zero with a word too many"
  case $out in *'usage: ocnus task asks <space> [--json]'*) ;; *) fail "no usage with a word too many: $out" ;; esac
  out=$("$E" task asks demo --yaml 2>&1) && fail "task asks exited zero with an option it does not have"
  out=$("$E" task asks nope 2>&1) && fail "task asks exited zero for a space that is not there"
  case $out in *"no ocnus space called 'nope'"*) ;; *) fail "did not say there is no such space: $out" ;; esac
  out=$("$E" task frob 2>&1) && fail "'task frob' exited zero"
  case $out in *'ocnus task asks <space> [--json]'*'ocnus task answer <space> <card> <question> <answer>'*) ;;
    *) fail "the usage of task does not name task asks and task answer: $out" ;; esac
  out=$("$E" help 2>&1) || fail "help exited non-zero"
  case $out in *'ocnus task asks <space> [--json]'*'ocnus task answer <space> <card> <question> <answer>'*) ;;
    *) fail "the help does not name task asks and task answer" ;; esac
}

# One question of each hand-off kind waits in the space: an approval, a
# choice and a merge. `task asks` lists each with its card, its kind, its
# text, its options and when it was asked, oldest first, and --json gives the
# same to a program, the options as a list.
case_asks_lists_each_question() {
  asks_demo
  approval_waits
  choice_waits
  merge_waits
  tabs_open
  local out a c m
  a=$(row_id ABC-1) c=$(row_id ABC-2) m=$(row_id ABC-3)
  store_q "update handoffs set at = strftime('%Y-%m-%dT%H:%M:%SZ', 'now', '-10 minutes') where card = 'ABC-1';
    update handoffs set at = strftime('%Y-%m-%dT%H:%M:%SZ', 'now', '-2 hours') where card = 'ABC-2';" >/dev/null
  asks_json
  [ "$(printf '%s' "$ASKS" | jq -c '[.space, (.questions | map(.card))]')" = '["demo",["ABC-2","ABC-1","ABC-3"]]' ] ||
    fail "the JSON does not list the three cards, oldest first: $ASKS"
  [ "$(ask_of ABC-1 '[.id, .kind, .text, .options, .summary, .words, .running]')" = \
    "[\"$a\",\"approval\",\"Approve ABC-1 as specified, planned and broken down, and start its build phase?\",[\"approve\",\"change breakdown\",\"change plan\",\"change specification\"],null,true,true]" ] ||
    fail "wrong approval: $(ask_of ABC-1 .)"
  [ "$(ask_of ABC-2 '[.id, .kind, .text, .options, .summary, .words, .running]')" = \
    "[\"$c\",\"choice\",\"$WEB_PR is in conflict with main in app.ts. Keep both exports?\",[\"keep both exports\",\"keep main's\",\"stop here\"],\"The tests fail after the merge of main.\",true,true]" ] ||
    fail "wrong choice: $(ask_of ABC-2 .)"
  [ "$(ask_of ABC-3 '[.id, .kind, .options, .pulls, .words]')" = \
    "[\"$m\",\"merge\",[\"merge\",\"a change you want made\",\"stop here\"],[\"$API_PR\",\"$WEB_PR\"],true]" ] ||
    fail "wrong merge: $(ask_of ABC-3 .)"
  case $(ask_of ABC-3 .text) in "\"Merge $API_PR and $WEB_PR. ocnus's watch sees the merge on GitHub"*) ;;
    *) fail "the merge's text is not sdlc-pr's question: $(ask_of ABC-3 .text)" ;; esac
  # When each was asked: the hand-off's own time, and the seconds since.
  [ "$(ask_of ABC-1 .at)" = "\"$(store_q "select at from handoffs where id = $a")\"" ] ||
    fail "the approval's time is not its hand-off's: $(ask_of ABC-1 .at)"
  local secs
  secs=$(ask_of ABC-1 .seconds)
  [ "$secs" -ge 600 ] && [ "$secs" -lt 660 ] || fail "the approval was asked 10 minutes ago, not $secs seconds"
  secs=$(ask_of ABC-2 .seconds)
  [ "$secs" -ge 7200 ] && [ "$secs" -lt 7260 ] || fail "the choice was asked 2 hours ago, not $secs seconds"
  # Only a permission prompt names a tool and its rules, and only a merge its
  # pull requests.
  [ "$(printf '%s' "$ASKS" | jq -c '[.questions[] | [has("tool"), has("rules"), has("pulls")]]')" = \
    '[[false,false,false],[false,false,false],[false,false,true]]' ] ||
    fail "a question has a tool, rules or pull requests that is not its kind's: $ASKS"

  out=$("$E" task asks demo 2>&1) || fail "task asks exited non-zero: $out"
  case $out in "Questions waiting on you in 'demo', oldest first"*) ;; *) fail "no heading: $out" ;; esac
  grep -Eq "^ABC-2  choice  $c  asked [0-9T:Z-]+, 2h 00m ago\$" <<<"$out" || fail "no line for the choice: $out"
  grep -Eq "^ABC-1  approval  $a  asked [0-9T:Z-]+, 10m [0-9]{2}s ago\$" <<<"$out" || fail "no line for the approval: $out"
  grep -Eq "^ABC-3  merge  $m  asked [0-9T:Z-]+, [0-9]+s ago, agent not running\$" <<<"$out" || fail "no line for the merge: $out"
  grep -qxF '    Approve ABC-1 as specified, planned and broken down, and start its build phase?' <<<"$out" ||
    fail "the approval's text is not listed: $out"
  grep -qxF '    options: approve | change breakdown | change plan | change specification' <<<"$out" ||
    fail "the approval's options are not listed: $out"
  grep -qxF '    summary: The tests fail after the merge of main.' <<<"$out" || fail "the choice's summary is not listed: $out"
  grep -qxF "    options: keep both exports | keep main's | stop here" <<<"$out" || fail "the choice's options are not listed: $out"
  grep -qxF "    pull requests: $API_PR $WEB_PR" <<<"$out" || fail "the merge's pull requests are not listed: $out"
  grep -qxF '    options: merge | a change you want made | stop here' <<<"$out" || fail "the merge's options are not listed: $out"
  case $out in *"ocnus task answer demo <card> <question> <answer>"*) ;; *) fail "does not say how to answer one: $out" ;; esac
  # The cards come in the same order as in the JSON.
  [ "$(printf '%s\n' "$out" | grep -E '^ABC-[0-9]+  ' | cut -d' ' -f1 | tr '\n' ' ')" = 'ABC-2 ABC-1 ABC-3 ' ] ||
    fail "the list is not oldest first: $out"
  # It only reads: nothing was typed into a terminal, and no row was added.
  [ -z "$(hc_typed)" ] || fail "task asks typed into a terminal: $(hc_typed)"
  [ "$(store_q 'select count(*) from handoffs')" = 3 ] || fail "task asks changed the store: $(store_q 'select count(*) from handoffs')"
  [ ! -e "$HOME/.config/ocnus/asks" ] || fail "task asks made a folder for questions"
}

# --- every space's questions at once ----------------------------------------

# Record the block $3 for the card $2 in the space $1, as its agent does.
hand_in() { printf '%s\n' "$3" | "$E" task handoff "$1" "$2" >/dev/null 2>&1 || fail "could not record a hand-off for $2 in $1: $3"; }

# The question an agent of the space's own asks, as its build step.
EXPORT_BLOCK='step: build
status: needs-human
question: The export has two formats. Which one?
options: CSV | JSON'

# A list of questions on stdin, with how long ago each was asked, which counts
# on while a case runs, left out.
asked_untimed() { sed -E 's/, [0-9][0-9dhms ]* ago/, (time) ago/'; }

# `task asks --all` lists the questions that wait in each space as `task asks
# <space>` lists them, each question's line starting with its space, in the
# order `space ls` lists the spaces, leaves out a space where none waits, and
# ends with how to answer one. With --json, each space's part is what `task
# asks <space> --json` prints, with the space put first in each question, and
# a space where none waits is there too. When none waits in any space it says
# so in one line, and with no space, as `space ls` does.
case_asks_all_lists_every_space() {
  local out want text space one
  stub_core
  out=$("$E" task asks --all) || fail "task asks --all exited non-zero with no space"
  [ "$out" = 'No spaces yet. Make one with: ocnus space new <name>' ] || fail "with no space, it said: $out"
  out=$("$E" task asks --all --json) || fail "task asks --all --json exited non-zero with no space"
  [ "$out" = '{"spaces":[]}' ] || fail "with no space, the JSON is: $out"
  asks_demo
  space_made other
  space_made quiet
  out=$("$E" task asks --all) || fail "task asks --all exited non-zero with none waiting"
  [ "$out" = 'No questions waiting on you in any space.' ] || fail "with none waiting, it said: $out"
  approval_waits
  choice_waits
  hand_in other XYZ-4 "$EXPORT_BLOCK"
  tabs_open
  text=$("$E" task asks --all) || fail "task asks --all exited non-zero"
  want="$("$E" task asks demo | sed -E -e 's/^ABC-/demo  ABC-/' -e '/^Answer one with/d')

$("$E" task asks other | sed -E -e 's/^XYZ-/other  XYZ-/' -e '/^Answer one with/d')

Answer one with: ocnus task answer <space> <card> <question> <answer>, where <space> and <card> start its line, <question> is the id after its kind, and <answer> is one of its options, or your own words for any kind but a permission prompt."
  [ "$(printf '%s\n' "$text" | asked_untimed)" = "$(printf '%s\n' "$want" | asked_untimed)" ] ||
    fail "did not list each space where a question waits as task asks lists it: $text"
  grep -Eq "^demo  ABC-1  approval  $(row_id ABC-1)  asked " <<<"$text" || fail "ABC-1's line does not start with its space: $text"
  grep -Eq '^other  XYZ-4  choice  [0-9]+  asked .*, agent not running$' <<<"$text" || fail "XYZ-4's line does not start with its space: $text"
  case $text in *quiet*) fail "listed quiet, where no question waits: $text" ;; esac

  out=$("$E" task asks --all --json) || fail "task asks --all --json exited non-zero"
  [ "$(printf '%s\n' "$out" | grep -c '')" = 1 ] || fail "the JSON is not one line: $out"
  [ "$(printf '%s' "$out" | jq -c '[.spaces[].space]')" = '["demo","other","quiet"]' ] ||
    fail "the spaces are not in the order space ls lists them: $out"
  for space in demo other quiet; do
    one=$("$E" task asks "$space" --json | jq -c '.questions |= map(del(.seconds))') || fail "task asks $space --json exited non-zero"
    [ "$(printf '%s' "$out" | jq -c --arg s "$space" '.spaces[] | select(.space == $s) | .questions |= map(del(.space, .seconds))')" = "$one" ] ||
      fail "$space's part is not what task asks $space --json prints: $out"
  done
  [ "$(printf '%s' "$out" | jq -c '[.spaces[] | .space as $s | .questions[] | [.space == $s, keys_unsorted[0]]] | unique')" = '[[true,"space"]]' ] ||
    fail "a question does not name its space first: $out"
  [ "$(printf '%s' "$out" | jq -r '[.spaces[] | .questions[] | "\(.space) \(.card)"] | join(", ")')" = 'demo ABC-1, demo ABC-2, other XYZ-4' ] ||
    fail "not every question is listed with its space: $out"

  # --all takes the space's place, and --json alone with it.
  out=$("$E" task asks --all demo 2>&1) && fail "task asks --all took a space"
  case $out in *'usage: ocnus task asks <space> [--json], or: ocnus task asks --all [--json]'*) ;; *) fail "no usage for --all with a space: $out" ;; esac
  "$E" task asks demo --all >/dev/null 2>&1 && fail "task asks took a space with --all after it"
  "$E" task asks --all --yaml >/dev/null 2>&1 && fail "task asks --all took --yaml"
  # It only reads.
  [ -z "$(hc_typed)" ] || fail "task asks --all typed into a terminal: $(hc_typed)"
  [ "$(store_q 'select count(*) from handoffs')" = 3 ] || fail "task asks --all changed the store"
}

# The spaces are read at once, with what herdr-core says of each question's
# agent, so that every space's questions take about as long as one space's,
# as the Dashboard's panels need to keep their times: with three spaces, and
# herdr-core taking two seconds over each answer, `task asks --all` ends,
# with --json or without, in less than twice the time `task asks` takes for
# one.
case_asks_all_reads_the_spaces_at_once() {
  local name start one all form
  for name in alpha beta gamma; do
    space_made "$name"
    hand_in "$name" ABC-1 "$EXPORT_BLOCK"
  done
  stub_core
  hc_waits 2
  start=$(now)
  "$E" task asks alpha >/dev/null || fail "task asks alpha exited non-zero"
  one=$(seconds_since "$start")
  grep -qx 'ls --json --label ocnus.space=alpha' "$TMP/hc-calls.log" 2>/dev/null ||
    fail "task asks did not ask herdr-core about alpha's terminals: $(hc_calls)"
  for form in --all '--all --json'; do
    start=$(now)
    # shellcheck disable=SC2086
    out=$("$E" task asks $form) || fail "task asks $form exited non-zero"
    all=$(seconds_since "$start")
    case $form in
      --all) [ "$(printf '%s\n' "$out" | grep -c '^Questions waiting on you in ')" = 3 ] || fail "did not list the three spaces: $out" ;;
      *) [ "$(printf '%s' "$out" | jq '[.spaces[] | select(.questions | length == 1)] | length')" = 3 ] || fail "did not list the three spaces: $out" ;;
    esac
    under_twice "$all" "$one" || fail "task asks $form took ${all}s, and task asks for one space ${one}s"
  done
}

# A permission prompt waits in two tabs. Claude Code runs the hook beside
# each, and `task asks` lists it with its tool and what it would do, and with
# three options when the prompt came with suggestions for allowing it from
# now on, and two when it did not. It is listed only while its hook waits and
# hc says its terminal is blocked: once the prompt is answered in the tab,
# the hook ends with no decision, and its question is gone.
case_asks_lists_a_permission_prompt() {
  asks_demo
  core_terminals abc-4-x:t4 abc-5-x:t5
  hc_term t4 blocked permission
  hc_term t5 blocked permission
  local with without pid4 pid5 out secs
  hold_start ABC-4 t4 "$(permission_input 'npm test -- asks' "$SUGGESTIONS")"
  with=$HOOK_ID pid4=$HOOK_PID
  hold_start abc-5 t5 "$(permission_input $'git status\ngit diff')"
  without=$HOOK_ID pid5=$HOOK_PID
  [ -n "$with" ] && [ -n "$without" ] || { hold_stop "$pid4" "$pid5"; return; }
  asks_json
  [ "$(ask_of ABC-4 '[.id, .kind, .tool, .text, .options, .summary, .words, .running]')" = \
    "[\"$with\",\"permission\",\"Bash\",\"Allow Bash to run: npm test -- asks\",[\"allow\",\"refuse\",\"allow from now on\"],null,false,true]" ] ||
    fail "wrong prompt with suggestions: $(ask_of ABC-4 .)"
  [ "$(ask_of ABC-5 '[.id, .kind, .tool, .text, .options, .words]')" = \
    "[\"$without\",\"permission\",\"Bash\",\"Allow Bash to run: git status\\ngit diff\",[\"allow\",\"refuse\"],false]" ] ||
    fail "wrong prompt without suggestions: $(ask_of ABC-5 .)"
  [[ $(ask_of ABC-4 .at) =~ ^\"[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z\"$ ]] ||
    fail "the prompt's time is not UTC in ISO form: $(ask_of ABC-4 .at)"
  secs=$(ask_of ABC-4 .seconds)
  [ "$secs" -ge 0 ] && [ "$secs" -lt 60 ] || fail "the prompt was asked just now, not $secs seconds ago"
  [ "$(printf '%s' "$ASKS" | jq -c '[.questions[] | has("pulls")]')" = '[false,false]' ] ||
    fail "a permission prompt has pull requests: $ASKS"
  [ "$(printf '%s' "$ASKS" | jq -c '[.questions[] | keys] | add | unique')" = \
    '["at","card","dismiss","id","kind","options","parked","rules","running","seconds","step","summary","text","tool","words"]' ] ||
    fail "a permission prompt has other fields than the list's: $ASKS"
  [[ $with =~ ^p[0-9a-f]{8}$ ]] || fail "the prompt's id is not p and eight hex digits: $with"
  # The question copies a command, so only the human can read it.
  [ "$(ls -ld "$ASKS_HOME/demo/ABC-4/$with.json" | cut -c1-10)" = '-rw-------' ] ||
    fail "the question is not the human's alone: $(ls -ld "$ASKS_HOME/demo/ABC-4/$with.json")"
  [ "$(ls -ld "$ASKS_HOME/demo/ABC-4" | cut -c1-10)" = 'drwx------' ] ||
    fail "the folder of questions is not the human's alone: $(ls -ld "$ASKS_HOME/demo/ABC-4")"
  # A narrow terminal hides no prompt: the command line of each hook, which
  # says that it is one, is read whole.
  out=$(COLUMNS=20 "$E" task asks demo --json 2>&1) || fail "task asks --json exited non-zero in a narrow terminal: $out"
  [ "$(printf '%s' "$out" | jq -c '[.questions[].card] | sort')" = '["ABC-4","ABC-5"]' ] ||
    fail "a narrow terminal hides a prompt: $out"

  out=$("$E" task asks demo 2>&1) || fail "task asks exited non-zero: $out"
  grep -Eq "^ABC-4  permission  $with  asked [0-9T:Z-]+, [0-9]+s ago\$" <<<"$out" || fail "no line for the prompt: $out"
  grep -qxF '    Allow Bash to run: npm test -- asks' <<<"$out" || fail "the tool and its command are not listed: $out"
  grep -qxF '    options: allow | refuse | allow from now on' <<<"$out" || fail "the three options are not listed: $out"
  # A command of two lines is one line of the list.
  grep -qxF '    Allow Bash to run: git status git diff' <<<"$out" || fail "the second prompt's command is not listed on one line: $out"
  grep -qxF '    options: allow | refuse' <<<"$out" || fail "the two options are not listed: $out"
  # The hook keeps the question and nothing else of what it was handed, and
  # has decided nothing.
  ! grep -rqE 'transcript|session_id|permission_suggestions|Run the tests' "$ASKS_HOME" ||
    fail "the hook kept more than the question: $(cat "$ASKS_HOME"/demo/*/*.json)"
  [ ! -s "$TMP/hook-out-t4" ] || fail "the hook decided before any answer: $(cat "$TMP/hook-out-t4")"
  [ -z "$(hc_typed)" ] || fail "something was typed into a terminal: $(hc_typed)"

  # The prompt in t4 is answered in its tab: the agent goes on.
  hc_term t4 working
  HOOK_PID=$pid4 HOOK_T=t4
  hold_ends 'answered in the tab'
  [ -z "$HOOK_OUT" ] && [ "$HOOK_CODE" = 0 ] || fail "the hook decided, or failed, for a prompt answered in the tab: exit $HOOK_CODE, $HOOK_OUT"
  asks_json
  [ "$(printf '%s' "$ASKS" | jq -c '[.questions[].card]')" = '["ABC-5"]' ] || fail "still lists the prompt answered in the tab: $ASKS"
  [ "$(asks_files)" = "./demo/ABC-5/$without.json" ] || fail "the hook left its question behind: $(asks_files)"
  # A terminal that hc no longer says is blocked lists nothing, though its
  # hook, held still here, has not looked yet.
  kill -STOP "$pid5"
  hc_term t5 working
  asks_json
  [ "$ASKS" = '{"space":"demo","questions":[]}' ] || fail "lists a prompt whose terminal is not blocked: $ASKS"
  hold_stop "$pid5"
  [ ! -e "$ASKS_HOME" ] || fail "the folder of questions is left behind: $(asks_files)"
}

# A permission prompt keeps the rules its suggestions would add, as text, for
# a confirm to show before allow from now on: a rule as its tool and what it
# covers, or its tool alone, a mode as `mode <mode>`, a folder as
# `folder <path>`, a rule that would be denied or asked about with that
# word first, and a suggestion of any other kind with its kind first, as
# none is left out. --json gives them as rules, empty for a prompt that came
# with no suggestions, and the text lists them in a from now on: line under
# the options. What Claude Code suggested is still not kept as it was.
case_asks_gives_a_prompts_rules() {
  asks_demo
  core_terminals abc-4-x:t4 abc-5-x:t5 abc-6-x:t6
  hc_term t4 blocked permission
  hc_term t5 blocked permission
  hc_term t6 blocked permission
  local one many none pids out
  hold_start ABC-4 t4 "$(permission_input 'npm test -- asks' "$SUGGESTIONS")"
  one=$HOOK_ID pids=$HOOK_PID
  hold_start ABC-5 t5 "$(permission_input 'npm test' '[
    {"type":"addRules","rules":[{"toolName":"Bash","ruleContent":"npm test:*"},{"toolName":"WebFetch"},
      {"toolName":"Read","ruleContent":""},"not a rule",{"ruleContent":"no tool"}],"behavior":"allow","destination":"localSettings"},
    {"type":"addRules","rules":[{"toolName":"Bash","ruleContent":"rm -rf:*"}],"behavior":"deny","destination":"session"},
    {"type":"setMode","mode":"acceptEdits","destination":"session"},
    {"type":"addDirectories","directories":["/tmp/build","/tmp/out"],"destination":"session"},
    {"type":"removeDirectories","directories":["/tmp/old"],"destination":"session"},
    {"type":"replaceRules","destination":"session"},
    "not a suggestion"]')"
  many=$HOOK_ID pids="$pids $HOOK_PID"
  hold_start ABC-6 t6 "$(permission_input 'git status')"
  none=$HOOK_ID pids="$pids $HOOK_PID"
  # shellcheck disable=SC2086
  [ -n "$one" ] && [ -n "$many" ] && [ -n "$none" ] || { hold_stop $pids; return; }
  asks_json
  [ "$(ask_of ABC-4 '[.options, .rules]')" = '[["allow","refuse","allow from now on"],["Bash(npm test:*)"]]' ] ||
    fail "a prompt's rule is not given as text: $(ask_of ABC-4 .)"
  [ "$(ask_of ABC-5 .rules)" = '["Bash(npm test:*)","WebFetch","Read","deny Bash(rm -rf:*)","mode acceptEdits","folder /tmp/build","folder /tmp/out","removeDirectories /tmp/old","replaceRules"]' ] ||
    fail "a prompt's suggestions of each kind are not given as text: $(ask_of ABC-5 .rules)"
  [ "$(ask_of ABC-6 '[.options, .rules]')" = '[["allow","refuse"],[]]' ] ||
    fail "a prompt with no suggestions does not give an empty list of rules: $(ask_of ABC-6 .)"

  out=$("$E" task asks demo 2>&1) || fail "task asks exited non-zero: $out"
  [ "$(grep -A3 -F "ABC-4  permission  $one" <<<"$out" | sed -n 3,4p)" = '    options: allow | refuse | allow from now on
    from now on: Bash(npm test:*)' ] || fail "the from now on: line is not under the options: $out"
  grep -qxF '    from now on: Bash(npm test:*), WebFetch, Read, deny Bash(rm -rf:*), mode acceptEdits, folder /tmp/build, folder /tmp/out, removeDirectories /tmp/old, replaceRules' <<<"$out" ||
    fail "the text does not list every rule of a prompt: $out"
  [ "$(grep -c 'from now on:' <<<"$out")" = 2 ] || fail "a prompt with no suggestions has a from now on: line: $out"
  ! grep -rqE 'transcript|session_id|permission_suggestions|destination|localSettings|Run the tests' "$ASKS_HOME" ||
    fail "the hook kept more than the question and its rules: $(cat "$ASKS_HOME"/demo/*/*.json)"
  # shellcheck disable=SC2086
  hold_stop $pids
}

# What the list says a prompt would do, for tools other than Bash: the file
# a tool would change, the address one would fetch, or the tool's input.
case_asks_says_what_each_tool_would_do() {
  asks_demo
  core_terminals abc-4-x:t4
  hc_term t4 blocked permission
  local tool input want pids=''
  while IFS='|' read -r tool input want; do
    hold_start ABC-4 t4 "$(permission_input x | jq -c --arg t "$tool" --argjson in "$input" '.tool_name = $t | .tool_input = $in')"
    pids="$pids $HOOK_PID"
    asks_json
    [ "$(printf '%s' "$ASKS" | jq -r --arg id "$HOOK_ID" '.questions[] | select(.id == $id) | "\(.tool)|\(.text)"')" = "$tool|$want" ] ||
      fail "wrong text for $tool: $ASKS"
  done <<'EOF'
Edit|{"file_path":"/repo/app.ts","old_string":"a","new_string":"b"}|Allow Edit on the file: /repo/app.ts
Write|{"file_path":"/repo/new file.md","content":"x"}|Allow Write on the file: /repo/new file.md
NotebookEdit|{"notebook_path":"/repo/n.ipynb","new_source":"1"}|Allow NotebookEdit on the notebook: /repo/n.ipynb
WebFetch|{"url":"https://example.com/docs","prompt":"read it"}|Allow WebFetch to fetch: https://example.com/docs
mcp__linear__save_issue|{"id":"ABC-4","title":"New"}|Allow mcp__linear__save_issue with: {"id":"ABC-4","title":"New"}
Skill|{}|Allow Skill
EOF
  # Several prompts of one card wait at once, each with an id of its own.
  [ "$(printf '%s' "$ASKS" | jq -c '[.questions[].id] | (length == 6) and (unique | length == 6)')" = true ] ||
    fail "six prompts of one card are not six questions: $ASKS"
  # shellcheck disable=SC2086
  hold_stop $pids
}

# Each question gives the step its agent is at, as `step`. An approval, a
# choice and a merge give the step of their hand-off. A permission prompt
# gives the step its card stands on, as the Step counts section places a
# card: the step that comes next when the card's latest hand-off is done,
# with setup, start's old name, counted as start, and that hand-off's own
# step otherwise, as after an answer. A card with no hand-off stands on no
# step. The plain list does not show it.
case_asks_gives_each_question_its_step() {
  asks_demo
  approval_waits
  merge_waits
  hand ABC-2 'step: plan
status: needs-human
question: Keep the old exporter?
options: keep it | remove it'
  # ABC-4 has done its build step, ABC-5's question has been answered, ABC-6
  # was started before start had its name, and ABC-7 has no hand-off.
  hand ABC-4 'step: build
status: done
next: review
summary: Built it in one commit.'
  hand ABC-5 'step: review
status: needs-human
question: Build again?
options: build again | stop here'
  hand ABC-5 'step: review
status: answered
answer: build again'
  store_q "insert into handoffs (at, space, card, step, status, next)
    values (strftime('%Y-%m-%dT%H:%M:%SZ', 'now'), 'demo', 'ABC-6', 'breakdown', 'done', 'setup');" >/dev/null
  core_terminals abc-4-x:t4 abc-5-x:t5 abc-6-x:t6 abc-7-x:t7
  local t pids='' out
  for t in 4 5 6 7; do
    hc_term "t$t" blocked permission
    hold_start "ABC-$t" "t$t" "$(permission_input "npm test -- $t")"
    pids="$pids $HOOK_PID"
  done
  asks_json
  [ "$(printf '%s' "$ASKS" | jq -c '[.questions[] | [.card, .kind, .step]] | sort')" = \
    '[["ABC-1","approval","breakdown"],["ABC-2","choice","plan"],["ABC-3","merge","pr"],["ABC-4","permission","review"],["ABC-5","permission","review"],["ABC-6","permission","start"],["ABC-7","permission",null]]' ] ||
    fail "wrong steps: $(printf '%s' "$ASKS" | jq -c '[.questions[] | [.card, .kind, .step]]')"
  # Only the step is new, with a merge's used, checks and dismiss
  # (case_asks_gives_an_agents_choice_its_dismiss_row,
  # case_asks_gives_each_pull_request_its_checks): what only task answer
  # reads is still left out.
  [ "$(printf '%s' "$ASKS" | jq -c '[.questions[] | select(.kind != "permission") | keys] | add | unique')" = \
    '["at","card","checks","dismiss","id","kind","options","parked","pulls","running","seconds","step","summary","text","used","words"]' ] ||
    fail "a hand-off's question has other fields than the list's: $ASKS"
  out=$("$E" task asks demo 2>&1) || fail "task asks exited non-zero: $out"
  grep -Eq '^ABC-4  permission  p[0-9a-f]{8}  asked [0-9T:Z-]+, [0-9]+s ago$' <<<"$out" ||
    fail "the plain list's line for a prompt changed: $out"
  ! grep -Eq 'step|review' <<<"$out" || fail "the plain list shows the step: $out"
  # shellcheck disable=SC2086
  hold_stop $pids
}

# ASK_DISMISS, in cli/lib/asks.sh: the last row Needs you draws under an
# agent's own list of options.
ask_dismiss() { sed -n "s/^ASK_DISMISS='\([^']*\)'\$/\1/p" "$ROOT/cli/lib/asks.sh"; }

# An agent's own list of options has a last row of ocnus's own, dismiss,
# which reads Something else / dismiss (ASK_DISMISS) and turns down every
# option: Needs you draws it and answers with it as with any option. Only an
# agent's choice has it. It is null for an approval, a merge, a permission
# prompt and the question ocnus's watch asks about a card a canceled card
# holds, which has no agent and no chat to wait in. It is not among the
# options, and the plain list is as it was. Before this change no question
# had it.
case_asks_gives_an_agents_choice_its_dismiss_row() {
  asks_demo
  approval_waits
  choice_waits
  merge_waits
  watch_asks ABC-12 5
  core_terminals abc-4-x:t4
  hc_term t4 blocked permission
  hold_start ABC-4 t4 "$(permission_input 'npm test')"
  local pid=$HOOK_PID out
  [ "$(ask_dismiss)" = 'Something else / dismiss' ] || fail "ASK_DISMISS in cli/lib/asks.sh is '$(ask_dismiss)'"
  asks_json
  [ "$(printf '%s' "$ASKS" | jq -c '[.questions[] | [.card, .kind, .dismiss]] | sort')" = \
    '[["ABC-1","approval",null],["ABC-12","choice",null],["ABC-2","choice","Something else / dismiss"],["ABC-3","merge",null],["ABC-4","permission",null]]' ] ||
    fail "wrong dismiss rows: $(printf '%s' "$ASKS" | jq -c '[.questions[] | [.card, .kind, .dismiss]]')"
  [ "$(printf '%s' "$ASKS" | jq -c '[.questions[] | has("dismiss")] | all')" = true ] ||
    fail "a question has no dismiss: $ASKS"
  [ "$(ask_of ABC-2 .options)" = '["keep both exports","keep main'"'"'s","stop here"]' ] ||
    fail "the dismiss row is among the choice's options: $(ask_of ABC-2 .options)"
  out=$("$E" task asks --all --json 2>&1) || fail "task asks --all --json exited non-zero: $out"
  [ "$(printf '%s' "$out" | jq -c '[.spaces[].questions[] | select(.card == "ABC-2") | .dismiss]')" = '["Something else / dismiss"]' ] ||
    fail "task asks --all --json does not give the choice its dismiss row: $out"
  out=$("$E" task asks demo 2>&1) || fail "task asks exited non-zero: $out"
  ! grep -qiF 'dismiss' <<<"$out" || fail "the plain list shows the dismiss row: $out"
  hold_stop "$pid"
}

# --- what a merge's card cost -------------------------------------------------

# A row of the card $1 in demo, put in at the time $2, in UTC as a hand-off's
# is: its step $3 done, with $4 next, as its agent records it, or as `task
# start` does with start. Each case records a question first, which makes the
# store.
#   done_row <card> <time> <step> <next>
done_row() {
  store_q "insert into handoffs (at, space, card, step, status, next)
    values ('$2', 'demo', '$1', '$3', 'done', '$4');" >/dev/null
}
# The card $1 waits on its merge from the time $2, as sdlc-pr asks for it.
merge_at() {
  hand "$1" "$(skill_block sdlc-pr merged "$API_PR")"
  store_q "update handoffs set at = '$2' where id = $(row_id "$1");" >/dev/null
}
# The card $1's build phase on the first of January: `task start` at $2, and
# its build agent's session, s and the card's number, on the account $3,
# first read five seconds later, before any turn. The case says what its
# turns used.
#   build_from <card> <time> <account>
build_from() {
  done_row "$1" "$2" start build
  reading "$1" build "$3" "s${1#*-}" 0
  first_read "s${1#*-}" "${2%:*}:05Z"
}
# A model turn of the card $1's build agent at the time $2, which used $3
# input, $4 output, $5 cache read and $6 cache write tokens, read on the
# account $7 with the session's cost so far $8 dollars.
#   turn_of <card> <time> <input> <output> <cache read> <cache write> <account> <cost so far>
turn_of() {
  turn_line "$(transcript "s${1#*-}")" "msg_${1#*-}_${2//[^0-9]/}" "$2" "$3" "$4" "$5" "$6"
  reading "$1" build "$7" "s${1#*-}" "$8"
}
# What the card $1's merge used in all, in ASKS, as jq -c prints it, and its
# text alone.
used_of() { ask_of "$1" .used; }
used_text() { printf '%s' "$ASKS" | jq -r --arg c "$1" '.questions[] | select(.card == $c) | .used.text // empty'; }
# Fail unless the merge of each card named gives what `task log demo` gives
# its card: tokens, cost and partial as the list's JSON has them, and text as
# its line words them, after how long the card has stood where it is. $1 says
# what the case is.
#   used_as_task_log <what> <card>...
used_as_task_log() {
  local what=$1 card log list line
  shift
  log=$("$E" task log demo --json 2>&1) || fail "$what: task log --json exited non-zero: $log"
  list=$("$E" task log demo 2>&1) || fail "$what: task log exited non-zero: $list"
  for card in "$@"; do
    [ "$(ask_of "$card" '.used | [.tokens, .cost, .partial]')" = \
      "$(printf '%s' "$log" | jq -c --arg c "$card" '.cards[] | select(.card == $c) | [.tokens, .cost, .partial]')" ] ||
      fail "$what: $card's merge does not give its card's total as task log --json does: $(used_of "$card") against $log"
    line=$(printf '%s\n' "$list" | grep "^$card ")
    [ -n "$(used_text "$card")" ] && [[ $line =~ \ for\ [0-9]+[smhd](\ [0-9]+[smhd])?,\ (.*)$ ]] &&
      [ "${BASH_REMATCH[2]}" = "$(used_text "$card")" ] ||
      fail "$what: $card's merge does not word its card's total as task log does: '$(used_text "$card")' against '$line'"
  done
}

# A merge gives what its card's agents have used in all, as used: the card's
# total as `task log demo` gives it, tokens, cost and partial as its JSON has
# them and text as its line words them, such as 1.2M tokens, ≈$3.10 at API
# prices. It grows with the card's total, as the agent goes on while the
# merge waits. Only a merge has it: the approval and the choice listed with
# it have none, and the plain list is as it was. Before this change no
# question gave a cost.
case_asks_gives_a_merge_its_cards_cost() {
  asks_demo
  approval_waits
  choice_waits
  build_from ABC-3 2026-01-01T10:00:00Z subscription
  turn_of ABC-3 2026-01-01T10:20:00Z 10 1000 1200000 0 subscription 3.10
  done_row ABC-3 2026-01-01T10:40:00Z build review
  done_row ABC-3 2026-01-01T10:50:00Z review pr
  merge_at ABC-3 2026-01-01T11:00:00Z
  asks_json
  [ "$(ask_of ABC-3 '.used | [keys, .tokens.total, .tokens.short, .cost.usd, .cost.kind, .partial, .text]')" = \
    '[["cost","partial","text","tokens"],1201010,"1.2M",3.1,"api-prices",false,"1.2M tokens, ≈$3.10 at API prices"]' ] ||
    fail "the merge does not give its card's 1.2M tokens and \$3.10 at API prices: $(used_of ABC-3)"
  used_as_task_log 'a merge' ABC-3
  [ "$(printf '%s' "$ASKS" | jq -c '[.questions[] | [.card, .kind, has("used")]]')" = \
    '[["ABC-3","merge",true],["ABC-1","approval",false],["ABC-2","choice",false]]' ] ||
    fail "a question but the merge gives a cost, or the merge gives none: $ASKS"
  local out
  out=$("$E" task asks demo 2>&1) || fail "task asks exited non-zero: $out"
  case $out in *tokens* | *'API prices'* | *'This card used'*) fail "the plain list gives the merge's cost: $out" ;; esac
  grep -qxF '    options: merge | a change you want made | stop here' <<<"$out" || fail "the plain list's merge changed: $out"
  # The agent goes on while the merge waits: its turns count on the step the
  # card is in, and the merge's cost grows with the card's total.
  turn_of ABC-3 2026-01-01T11:05:00Z 0 2000 98000 0 subscription 3.60
  asks_json
  [ "$(ask_of ABC-3 '.used | [.tokens.total, .cost.usd, .partial, .text]')" = '[1301010,3.6,false,"1.3M tokens, ≈$3.60 at API prices"]' ] ||
    fail "the merge's cost did not grow with its card's total: $(used_of ABC-3)"
  used_as_task_log 'a merge whose agent went on' ABC-3
}

# A merge's cost is labelled as `task log` labels its card's, by the account
# each of its agents ran on: what the work would cost at API prices, for
# work on the subscription; spend, on an API key; or both, with the part
# spent on the key. A card with a step that has no figures, here a define
# row with no write-up session, says its cost is not the whole card's. Each
# is its card's line in `task log demo`, and `ocnus billing api` changes
# none of them.
case_asks_labels_a_merges_cost_as_task_log_does() {
  asks_demo
  approval_waits
  # ABC-3 on the subscription, ABC-4 on a key.
  build_from ABC-3 2026-01-01T10:00:00Z subscription
  turn_of ABC-3 2026-01-01T10:20:00Z 10 1000 1200000 0 subscription 3.10
  done_row ABC-3 2026-01-01T10:50:00Z review pr
  merge_at ABC-3 2026-01-01T11:00:00Z
  build_from ABC-4 2026-01-01T09:00:00Z api
  turn_of ABC-4 2026-01-01T09:10:00Z 100 900 0 1000 api 0.05
  done_row ABC-4 2026-01-01T09:30:00Z review pr
  merge_at ABC-4 2026-01-01T09:40:00Z
  # ABC-5's build agent on a key, then on the subscription, as a session
  # continued on the other account.
  build_from ABC-5 2026-01-01T08:00:00Z api
  turn_of ABC-5 2026-01-01T08:10:00Z 10 100 1000 0 api 0.40
  done_row ABC-5 2026-01-01T08:20:00Z build review
  turn_of ABC-5 2026-01-01T08:30:00Z 10 100 1000 0 subscription 0.75
  done_row ABC-5 2026-01-01T08:40:00Z review pr
  merge_at ABC-5 2026-01-01T08:50:00Z
  # ABC-6's define step ran before any session was recorded.
  done_row ABC-6 2026-01-01T07:00:00Z define plan
  build_from ABC-6 2026-01-01T07:20:00Z subscription
  turn_of ABC-6 2026-01-01T07:30:00Z 0 40000 59960000 0 subscription 24.75
  done_row ABC-6 2026-01-01T07:50:00Z review pr
  merge_at ABC-6 2026-01-01T08:00:00Z
  local want='ABC-3 false 1.2M tokens, ≈$3.10 at API prices
ABC-4 false 2k tokens, $0.05 spent on the API key
ABC-5 false 2k tokens, ≈$0.75 at API prices, $0.40 of it spent on the API key
ABC-6 true 60.0M tokens, ≈$24.75 at API prices, not the whole card' before
  asks_json
  [ "$(printf '%s' "$ASKS" | jq -r '.questions[] | select(.kind == "merge") | "\(.card) \(.used.partial) \(.used.text)"' | LC_ALL=C sort)" = "$want" ] ||
    fail "the merges' costs are not labelled by account, or not marked as part of the card: $(printf '%s' "$ASKS" | jq -c '[.questions[] | [.card, .used]]')"
  [ "$(ask_of ABC-5 '.used.cost | [.usd, .spent, .kind]')" = '[0.75,0.4,"both"]' ] ||
    fail "ABC-5's cost is not both, with the part spent on the key: $(used_of ABC-5)"
  [ "$(ask_of ABC-1 'has("used")')" = false ] || fail "the approval gives a cost: $(ask_of ABC-1 .)"
  used_as_task_log 'each account' ABC-3 ABC-4 ABC-5 ABC-6
  before=$(printf '%s' "$ASKS" | jq -c '[.questions[] | [.card, .used]]')
  "$E" billing api >/dev/null 2>&1 || fail "billing api exited non-zero"
  asks_json
  [ "$(printf '%s' "$ASKS" | jq -c '[.questions[] | [.card, .used]]')" = "$before" ] ||
    fail "switching billing changed a merge's cost: $before became $(printf '%s' "$ASKS" | jq -c '[.questions[] | [.card, .used]]')"
  used_as_task_log 'billing on api' ABC-3 ABC-4 ABC-5 ABC-6
}

# A merge whose card ocnus has no figures for gives used null, never a 0:
# one whose card's agents ran before any session was recorded, one whose
# agent's session recorded no tokens, and every merge, one with figures
# among them, when the cost file is not a database or is gone. Each time
# `task asks` exits zero and lists every question, with the rest of what it
# gives as before.
case_asks_gives_no_cost_without_figures() {
  asks_demo
  approval_waits
  choice_waits
  done_row ABC-3 2026-01-01T10:00:00Z start build
  done_row ABC-3 2026-01-01T10:40:00Z build review
  merge_at ABC-3 2026-01-01T11:00:00Z
  build_from ABC-4 2026-01-01T09:00:00Z subscription
  reading ABC-4 build subscription s4 0
  merge_at ABC-4 2026-01-01T09:40:00Z
  build_from ABC-5 2026-01-01T08:00:00Z subscription
  turn_of ABC-5 2026-01-01T08:10:00Z 10 100 1000 0 subscription 0.10
  merge_at ABC-5 2026-01-01T08:50:00Z
  local all what
  asks_json
  all=$(printf '%s' "$ASKS" | jq -c '[.questions[] | del(.used, .seconds)]')
  [ "$(printf '%s' "$ASKS" | jq -c '[.questions[] | select(.kind == "merge") | [.card, .used.text // .used]]')" = \
    '[["ABC-5","1k tokens, ≈$0.10 at API prices"],["ABC-4",null],["ABC-3",null]]' ] ||
    fail "a merge whose card has no figures, or none but 0, gives a cost: $ASKS"
  used_as_task_log 'a merge with figures' ABC-5
  printf 'not a database\n' > "$(cost_file)"
  for what in 'a cost file that is not a database' 'no cost file'; do
    [ "$what" != 'no cost file' ] || rm -f "$(cost_file)"
    asks_json
    [ "$(printf '%s' "$ASKS" | jq -c '[.questions[] | select(.kind == "merge") | [.card, .used]]')" = \
      '[["ABC-5",null],["ABC-4",null],["ABC-3",null]]' ] || fail "with $what, a merge gives a cost: $ASKS"
    [ "$(printf '%s' "$ASKS" | jq -c '[.questions[] | del(.used, .seconds)]')" = "$all" ] ||
      fail "with $what, the list is not as it was: $all became $(printf '%s' "$ASKS" | jq -c '[.questions[] | del(.used, .seconds)]')"
  done
}

# The hook decides nothing, says nothing and exits zero for the prompts only
# the person in the tab can answer, AskUserQuestion and ExitPlanMode, with no
# terminal to ask hc about, for an input it cannot read or that is another
# hook's, for arguments that are not a space and a card, and for a prompt
# that never shows in its terminal. Each leaves the prompt in the tab as it
# was, and no question.
case_hold_leaves_other_prompts_alone() {
  asks_demo
  core_terminals abc-4-x:t4
  hc_term t4 blocked question
  local tool out
  for tool in AskUserQuestion ExitPlanMode; do
    out=$(permission_input x | jq -c --arg t "$tool" '.tool_name = $t' | HC_TERMINAL_ID=t4 "$E" task hold demo ABC-4 2>&1) ||
      fail "the hook exited non-zero for $tool: $out"
    [ -z "$out" ] || fail "the hook said something for $tool: $out"
  done
  [ -z "$(hc_calls)" ] || fail "the hook asked hc about a prompt it leaves alone: $(hc_calls)"
  out=$(permission_input x | (unset HC_TERMINAL_ID; "$E" task hold demo ABC-4) 2>&1) || fail "exited non-zero with no terminal: $out"
  [ -z "$out" ] || fail "said something with no terminal: $out"
  out=$(echo 'not json' | HC_TERMINAL_ID=t4 "$E" task hold demo ABC-4 2>&1) || fail "exited non-zero for an input that is not JSON: $out"
  [ -z "$out" ] || fail "said something for an input that is not JSON: $out"
  out=$(permission_input x | jq -c '.hook_event_name = "PreToolUse"' | HC_TERMINAL_ID=t4 "$E" task hold demo ABC-4 2>&1) ||
    fail "exited non-zero for another hook's input: $out"
  [ -z "$out" ] || fail "said something for another hook's input: $out"
  out=$(permission_input x | HC_TERMINAL_ID=t4 "$E" task hold demo 2>&1) || fail "exited non-zero with no card: $out"
  [ -z "$out" ] || fail "said something with no card: $out"
  out=$(permission_input x | HC_TERMINAL_ID=t4 "$E" task hold 'No Such' ABC-4 2>&1) || fail "exited non-zero for a bad space: $out"
  [ -z "$out" ] || fail "said something for a bad space: $out"
  [ ! -e "$ASKS_HOME" ] || fail "a prompt the hook leaves alone left a question: $(asks_files)"
  [ -z "$(hc_calls)" ] || fail "the hook asked hc about an input it cannot use: $(hc_calls)"
  # A prompt that does not show in the terminal: hc never says it is blocked.
  hc_term t4 working
  out=$(permission_input 'npm test' | HC_TERMINAL_ID=t4 "$E" task hold demo ABC-4 2>&1) || fail "exited non-zero for a prompt that never showed: $out"
  [ -z "$out" ] || fail "decided for a prompt that never showed: $out"
  [ "$(grep -c '^get t4 --json$' "$TMP/hc-calls.log")" = 10 ] || fail "did not look 10 times for the prompt: $(hc_calls)"
  [ ! -e "$ASKS_HOME" ] || fail "a prompt that never showed left a question: $(asks_files)"
  [ -z "$(hc_typed)" ] || fail "the hook typed into a terminal: $(hc_typed)"
}

# A hook that was killed leaves its question's file. It is not listed, since
# its hook is not alive, an answer to it is refused, and the next hook of the
# card removes it, with any other file there that is no live hook's question.
case_hold_removes_what_a_killed_hook_left() {
  asks_demo
  core_terminals abc-4-x:t4
  hc_term t4 blocked permission
  local dead
  hold_start ABC-4 t4 "$(permission_input 'npm test')"
  dead=$HOOK_ID
  [ -n "$dead" ] || { hold_stop "$HOOK_PID"; return; }
  kill -9 "$HOOK_PID"
  wait "$HOOK_PID" 2>/dev/null
  [ "$(asks_files)" = "./demo/ABC-4/$dead.json" ] || fail "the killed hook's question is not there to start from: $(asks_files)"
  asks_json
  [ "$ASKS" = '{"space":"demo","questions":[]}' ] || fail "lists the question of a hook that is not alive: $ASKS"
  [ "$(asks_files)" = "./demo/ABC-4/$dead.json" ] || fail "task asks changed the questions' files: $(asks_files)"
  answer demo ABC-4 "$dead" allow
  refused_with 'a killed hook' "ABC-4 has no permission prompt $dead waiting"
  [ "$(asks_files)" = "./demo/ABC-4/$dead.json" ] || fail "an answer to a dead prompt left a file: $(asks_files)"
  # Nor is a file that is not a question a hook wrote, and the list still
  # works with one there.
  echo 'not a question' > "$ASKS_HOME/demo/ABC-4/p00000000.json"
  echo '{"id":"p11111111"}' > "$ASKS_HOME/demo/ABC-4/p11111111.json"
  asks_json
  [ "$ASKS" = '{"space":"demo","questions":[]}' ] || fail "lists a file that is no hook's question: $ASKS"
  hold_start ABC-4 t4 "$(permission_input 'npm run lint')"
  [ "$(asks_files)" = "./demo/ABC-4/$HOOK_ID.json" ] || fail "the next hook did not remove what the killed one left: $(asks_files)"
  hold_stop "$HOOK_PID"
}

# A hook stopped as it ends still removes its folders. Here the hook ends by
# itself, as the prompt goes, and is sent a TERM while it removes its
# question, as when it is stopped just as it ends: the stand-in for rm sends
# it once it is given the question and its .new, which only the hook's
# clean-up gives it, and the signal waits for the rm to end. The TERM's trap
# exits the hook, which once cut the clean-up short before the folders the
# question was in were removed.
case_hold_tidies_its_folders_when_stopped_as_it_ends() {
  asks_demo
  core_terminals abc-4-x:t4
  hc_term t4 blocked permission
  hold_start ABC-4 t4 "$(permission_input 'npm test')"
  [ -n "$HOOK_ID" ] || { hold_stop "$HOOK_PID"; return; }
  { printf '#!/usr/bin/env bash\nT=%q\n' "$TMP"; cat <<'EOF'; } | stand_in "$TMP/bin/rm"
if [ "$#" = 3 ] && [ "$1" = -f ] && [ "$3" = "$2.new" ]; then
  echo "$PPID ${2##*/}" >> "$T/rm-terms.log"
  kill -TERM "$PPID"
fi
PATH=/usr/bin:/bin exec rm "$@"
EOF
  hc_term t4 working
  hold_ends 'stopped as it ends'
  [ "$(cat "$TMP/rm-terms.log" 2>/dev/null)" = "$HOOK_PID $HOOK_ID.json" ] ||
    fail "the hook was not sent a TERM as it removed its question: $(cat "$TMP/rm-terms.log" 2>/dev/null)"
  [ -z "$HOOK_OUT" ] && [ "$HOOK_CODE" = 0 ] || fail "the hook decided, or failed, as it was stopped: exit $HOOK_CODE, $HOOK_OUT"
  [ ! -e "$ASKS_HOME" ] || fail "the folder of questions is left behind: $(asks_files)"
}

# --- answering ---------------------------------------------------------------

# `task answer` takes a space, a card, a question's id and an answer, and
# names what it was given wrongly. Nothing is sent.
case_answer_checks_its_arguments() {
  asks_demo
  approval_waits
  tabs_open
  local a
  a=$(row_id ABC-1)
  answer
  refused_with 'no arguments' 'usage: ocnus task answer <space> <card> <question> <answer>'
  answer demo ABC-1 "$a"
  refused_with 'no answer' 'usage: ocnus task answer <space> <card> <question> <answer>'
  answer demo ABC-1 "$a" '  '
  refused_with 'an empty answer' 'the answer is empty'
  answer nope ABC-1 "$a" approve
  refused_with 'no such space' "no ocnus space called 'nope'"
  answer demo nocard "$a" approve
  refused_with 'a bad card' "'nocard' is not a card ID"
  answer demo ABC-1 first approve
  refused_with 'a bad id' "'first' is not a question's id"
  answer demo ABC-1 "$a" "$(printf 'approve\033[201~')"
  refused_with 'a control character' 'control character'
  answer demo ABC-9 "$a" approve
  refused_with "another card's id" "ABC-9 has no question $a"
  answer demo ABC-1 999 approve
  refused_with 'an id that is no row' 'ABC-1 has no question 999'
  [ -z "$(hc_typed)" ] || fail "something was typed into a terminal: $(hc_typed)"
  [ ! -e "$ASKS_HOME" ] || fail "a refused answer left a file: $(asks_files)"
}

# An answer reaches the agent as if typed in its tab, whatever terminal
# `task answer` runs in. Run in a Herdr terminal, as from an Orchestrate
# chat's Bash tool or a shell tab, it is sent without HC_TERMINAL_ID, which
# hc names as the sender, so that the agent gets the human's own answer and
# not a message from that terminal, as <hc from="t9">approve</hc>.
case_answer_is_sent_as_typed_from_any_terminal() {
  asks_demo
  approval_waits
  tabs_open
  local a
  a=$(row_id ABC-1)
  hc_after t1 send working
  CODE=0
  OUT=$(HC_TERMINAL_ID=t9 "$E" task answer demo ABC-1 "$a" approve 2>&1) || CODE=$?
  [ "$CODE" = 0 ] || fail "answering from terminal t9 exited $CODE: $OUT"
  [ "$(hc_sends)" = 't1 approve' ] || fail "the approval's option was not sent once to t1: $(hc_calls)"
  [ "$(send_callers)" = 'send t1 -' ] ||
    fail "the answer was sent as from the terminal task answer ran in: $(send_callers)"
}

# A stacked slice whose pr step waits for the pull request below to open, as
# pr waiting, asks the human nothing: `task asks` lists no question for it,
# in words or in JSON, and `task answer` refuses an answer to the wait,
# typing nothing into its tab. The slice below has its task on this machine,
# as one that can still open its pull request has.
case_asks_lists_no_wait_for_the_pull_request_below() {
  asks_demo
  tabs_open
  stack_recorded demo ABC-2 ABC-1 api feat/abc-1-first
  mkdir -p "$T/abc-1-first"
  hand ABC-2 'step: pr
status: waiting
summary: The pull request of ABC-1, the slice below, is not open yet, so nothing was pushed.'
  local out w
  w=$(row_id ABC-2)
  out=$("$E" task asks demo 2>&1) || fail "task asks exited non-zero: $out"
  [ "$out" = "No questions waiting on you in 'demo'." ] || fail "listed the wait as a question: $out"
  asks_json
  [ "$ASKS" = '{"space":"demo","questions":[]}' ] || fail "the JSON lists the wait as a question: $ASKS"
  answer demo ABC-2 "$w" 'go on'
  refused_with 'an answer to a wait' "ABC-2 has no question $w"
  [ -z "$(hc_typed)" ] || fail "something was typed into a terminal: $(hc_typed)"
}

# An approval and a choice are answered with one of their options: the
# option goes to the agent's terminal with one `hc send`, as if typed in its
# tab, the write-up tab for an approval and the task's tab for a choice, and
# the command exits zero once hc shows the agent working. The card is taken
# in either case, and no row is recorded: the agent records the answer.
case_answer_sends_an_option_to_the_agent() {
  asks_demo
  approval_waits
  choice_waits
  tabs_open
  local a c
  a=$(row_id ABC-1) c=$(row_id ABC-2)
  hc_after t1 send working
  answer demo ABC-1 "$a" approve
  [ "$CODE" = 0 ] || fail "answering the approval exited $CODE: $OUT"
  [ "$(hc_sends)" = 't1 approve' ] || fail "the approval's option was not sent once to t1: $(hc_calls)"
  case $OUT in *"ABC-1's agent, in t1, took the answer: approve"*) ;; *) fail "did not say the agent took it: $OUT" ;; esac
  hc_after t2 send working
  answer demo abc-2 "$c" "keep main's"
  [ "$CODE" = 0 ] || fail "answering the choice exited $CODE: $OUT"
  [ "$(hc_sends | tail -n 1)" = "t2 keep main's" ] || fail "the choice's option was not sent to t2: $(hc_calls)"
  [ "$(hc_sends | grep -c .)" = 2 ] || fail "expected two sends in all: $(hc_sends)"
  ! grep -q '^keys ' "$TMP/hc-calls.log" || fail "pressed keys in a terminal: $(hc_calls)"
  [ "$(store_q 'select count(*) from handoffs')" = 2 ] || fail "task answer recorded a row: $(store_q 'select step, status from handoffs')"
  [ ! -e "$ASKS_HOME" ] || fail "an answer left a file behind: $(asks_files)"
  # An agent that has come to a prompt in the turn the answer began has
  # taken it too.
  hand ABC-2 'step: pr
status: answered
answer: keep main'"'"'s'
  choice_waits
  c=$(row_id ABC-2)
  hc_term t2 done
  hc_after t2 send blocked permission
  answer demo ABC-2 "$c" 'stop here'
  [ "$CODE" = 0 ] || fail "an answer taken by an agent now at a prompt exited $CODE: $OUT"
  [ "$(hc_sends | tail -n 1)" = 't2 stop here' ] || fail "the option was not sent: $(hc_sends)"
}

# The dismiss row of an agent's choice, as `task asks --json` gives it, is
# answered as any option is: `task answer` sends it whole to the agent whose
# turn has ended, as if typed in its tab, and records nothing. Once the agent
# has recorded it as its answer, the question is no longer listed, so it
# leaves Needs you. Before this change Needs you's last row answered nothing.
case_answer_sends_the_dismiss_row_to_the_agent() {
  asks_demo
  choice_waits
  tabs_open
  local c d
  c=$(row_id ABC-2)
  asks_json
  d=$(printf '%s' "$ASKS" | jq -r '.questions[] | select(.card == "ABC-2") | .dismiss')
  [ "$d" = "$(ask_dismiss)" ] || { fail "the choice's dismiss row is '$d'"; return; }
  hc_after t2 send working
  answer demo ABC-2 "$c" "$d"
  [ "$CODE" = 0 ] || fail "answering with the dismiss row exited $CODE: $OUT"
  [ "$(hc_sends)" = "t2 $d" ] || fail "the dismiss row was not sent whole, once, to t2: $(hc_calls)"
  case $OUT in *"ABC-2's agent, in t2, took the answer: $d"*) ;; *) fail "did not say the agent took it: $OUT" ;; esac
  [ "$(store_q 'select count(*) from handoffs')" = 1 ] || fail "task answer recorded a row: $(store_q 'select step, status from handoffs')"
  asks_json
  [ "$(ask_of ABC-2 .id)" = "\"$c\"" ] || fail "the question went before its agent recorded the answer: $ASKS"
  hand ABC-2 "step: pr
status: answered
answer: $d"
  asks_json
  [ -z "$(ask_of ABC-2 .id)" ] || fail "the question is still listed once its agent recorded the dismiss row: $ASKS"
  [ "$(printf '%s' "$ASKS" | jq -c '.questions')" = '[]' ] || fail "a question is listed: $ASKS"
}

# A researched card's question, which sdlc-research asks once the Research
# section is on the card, which of the things it found the card should do,
# is a choice, as `task asks` lists it, and an answer in your own words,
# such as the things to do by number, goes as an option does. Its agent
# works in the tab `task new` named after the card, as a write-up agent
# does, so its answer is typed there, and never into a task's tab named
# after the card in lower case.
case_answer_sends_a_research_cards_answer_to_its_tab() {
  asks_demo
  hand ABC-9 'step: define
status: done
next: plan
summary: Defined.'
  store_q "insert into handoffs (at, space, card, step, status, next)
    values ('$(date -u +%Y-%m-%dT%H:%M:%SZ)', 'demo', 'ABC-1', 'new', 'done', 'research');" >/dev/null
  hand ABC-1 "$(skill_block sdlc-research 'all of them' ABC-1)"
  core_terminals ABC-1:t1 abc-1-x:t2
  hc_term t1 done
  hc_term t2 idle
  local r
  r=$(row_id ABC-1)
  asks_json
  [ "$(ask_of ABC-1 '[.id, .kind, .options, .words, .running]')" = "[\"$r\",\"choice\",[\"all of them\",\"some of them, by number\",\"none of them\",\"look further\"],true,true]" ] ||
    fail "the research card's question is not a choice its agent waits on: $(ask_of ABC-1 .)"
  case $(ask_of ABC-1 .text) in
    '"Which of the things worth doing on ABC-1 should the card do'*) ;;
    *) fail "the question is not sdlc-research's: $(ask_of ABC-1 .text)" ;;
  esac
  hc_after t1 send working
  answer demo ABC-1 "$r" '1 and 3'
  [ "$CODE" = 0 ] || fail "answering the research card's question exited $CODE: $OUT"
  [ "$(hc_sends)" = 't1 1 and 3' ] || fail "the answer was not sent once to t1, in the tab named after the card: $(hc_calls)"
  case $OUT in *"ABC-1's agent, in t1, took the answer: 1 and 3"*) ;; *) fail "did not say the agent took it: $OUT" ;; esac
}

# A quick card's question, which sdlc-quick asks once its short sections are
# on the card, is an approval, as `task asks` lists it, with its three
# options, and the card list shows its card as waiting on one. Its agent
# works in the tab `task new` named after the card, so its answer is typed
# there, and never into a task's tab named after the card in lower case.
case_answer_sends_a_quick_cards_approval_to_its_tab() {
  asks_demo
  hand ABC-1 "$(skill_block sdlc-quick approve ABC-1)"
  core_terminals ABC-1:t1 abc-1-x:t2
  hc_term t1 done
  hc_term t2 idle
  local a out
  a=$(row_id ABC-1)
  asks_json
  [ "$(ask_of ABC-1 '[.id, .kind, .text, .options, .words, .running]')" = \
    "[\"$a\",\"approval\",\"Approve ABC-1 on the quick path, and start its build phase?\",[\"approve and start\",\"take the full write-up instead\",\"change something\"],true,true]" ] ||
    fail "the quick card's question is not an approval its agent waits on: $(ask_of ABC-1 .)"
  out=$("$E" task asks demo 2>&1) || fail "task asks exited non-zero: $out"
  grep -Eq "^ABC-1  approval  $a  asked " <<<"$out" || fail "no line for the approval: $out"
  grep -qxF '    options: approve and start | take the full write-up instead | change something' <<<"$out" ||
    fail "the approval's options are not listed: $out"
  out=$("$E" task log demo --json 2>&1) || fail "task log --json exited non-zero: $out"
  [ "$(printf '%s' "$out" | jq -c '[.cards[] | select(.card == "ABC-1") | [.stand, .word]]')" = '[["quick","Approve?"]]' ] ||
    fail "the card list does not show the card waiting on its approval: $out"
  hc_after t1 send working
  answer demo ABC-1 "$a" 'approve and start'
  [ "$CODE" = 0 ] || fail "answering the quick card's approval exited $CODE: $OUT"
  [ "$(hc_sends)" = 't1 approve and start' ] || fail "the answer was not sent once to t1, in the tab named after the card: $(hc_calls)"
  case $OUT in *"ABC-1's agent, in t1, took the answer: approve and start"*) ;; *) fail "did not say the agent took it: $OUT" ;; esac
}

# An agent still ending its turn, as one that has just recorded its question,
# is waited for: the answer goes to it once its turn has ended. One still at
# work after half a minute gets nothing, and the command says so.
case_answer_waits_for_an_agent_ending_its_turn() {
  asks_demo
  choice_waits
  tabs_open
  local c
  c=$(row_id ABC-2)
  hc_term t2 working
  answer demo ABC-2 "$c" 'stop here'
  refused_with 'an agent still at work' "ABC-2's agent is still working after 30 seconds, so nothing was sent"
  [ "$(sleeps)" = '1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1' ] || fail "did not wait 30 seconds, a second at a time: $(sleeps)"
  [ -z "$(hc_typed)" ] || fail "typed into the terminal of an agent at work: $(hc_typed)"
  [ ! -e "$ASKS_HOME" ] || fail "a refused answer left a file: $(asks_files)"
  # Its turn ends at the third look: the sleep stand-in has hc say so.
  hc_after t2 ended done
  stand_in "$TMP/bin/sleep" <<EOF
#!/usr/bin/env bash
echo "\$*" >> "$TMP/sleep-calls.log"
[ "\$(grep -c '' "$TMP/sleep-calls.log")" != 2 ] || mv "$TMP/hc-get-t2.after-ended.json" "$TMP/hc-get-t2.json"
EOF
  rm -f "$TMP/sleep-calls.log"
  hc_term t2 done
  hc_after t2 send working
  hc_term t2 working
  mv "$TMP/hc-get-t2.json" "$TMP/hc-get-t2.working"
  hc_term t2 done
  mv "$TMP/hc-get-t2.json" "$TMP/hc-get-t2.after-ended.json"
  mv "$TMP/hc-get-t2.working" "$TMP/hc-get-t2.json"
  answer demo ABC-2 "$c" 'stop here'
  [ "$CODE" = 0 ] || fail "an answer to an agent whose turn ended while it waited exited $CODE: $OUT"
  [ "$(hc_sends)" = 't2 stop here' ] || fail "the answer was not sent once the turn ended: $(hc_calls)"
  [ "$(sleeps)" = '1 1' ] || fail "did not stop waiting once the turn ended: $(sleeps)"
  case $OUT in *'still ending its turn'*) ;; *) fail "did not say it was waiting for the turn to end: $OUT" ;; esac
}

# An agent that ended its turn after its question, while a background shell
# its session started keeps hc saying working, is sent the answer at once:
# the turn file of its build phase says stop from t2 after the question
# (turns.sh), so the answer goes to t2 without waiting for the turn to end.
# It counts as taken once the turn file says go, as the agent's prompt hook
# writes it on taking the answer, though hc says working throughout. While
# the file still says stop, the answer has not been taken, as when it is
# still in the prompt box, and the command says so. Before this change it
# waited 30 seconds for hc to say the turn had ended, and sent nothing.
case_answer_goes_to_an_agent_whose_turn_has_ended_while_a_shell_runs() {
  asks_demo
  choice_waits
  tabs_open
  local c f=$HOME/.config/ocnus/turns/demo/ABC-2.build
  c=$(row_id ABC-2)
  hc_term t2 working
  mkdir -p "${f%/*}"
  printf 'stop %s t2\n' "$(/bin/date +%s)" > "$f"
  # The agent takes the answer by the first look after the send: the sleep
  # stand-in writes go, as its prompt hook would.
  stand_in "$TMP/bin/sleep" <<EOF
#!/usr/bin/env bash
echo "\$*" >> "$TMP/sleep-calls.log"
printf 'go %s t2\n' "\$(/bin/date +%s)" > "$f"
EOF
  answer demo ABC-2 "$c" 'stop here'
  [ "$CODE" = 0 ] || fail "an answer to an agent whose turn had ended exited $CODE: $OUT"
  [ "$(hc_sends)" = 't2 stop here' ] || fail "the answer was not sent once to t2: $(hc_calls)"
  case $OUT in *'still ending its turn'*) fail "waited for a turn that had ended: $OUT" ;; esac
  [ "$(sleeps)" = 1 ] || fail "did not look once more for the agent to take it: $(sleeps)"
  case $OUT in *"ABC-2's agent, in t2, took the answer: stop here"*) ;; *) fail "did not say the agent took it: $OUT" ;; esac
  # The file still says stop after the send: the answer was not taken.
  choice_waits
  c=$(row_id ABC-2)
  printf 'stop %s t2\n' "$(/bin/date +%s)" > "$f"
  stub_short_sleep
  rm -f "$TMP/sleep-calls.log"
  answer demo ABC-2 "$c" 'keep both exports'
  refused_with 'an answer the agent did not take' "the answer was sent to ABC-2's agent in t2, but the agent has not started on it after 15 seconds"
  [ "$(hc_sends | tail -n 1)" = 't2 keep both exports' ] || fail "the second answer was not sent to t2: $(hc_sends)"
}

# A permission prompt is answered with one of its options: the hook that
# waits beside it prints the decision that closes it, allow, deny with a
# message and no interrupt, or allow with the prompt's own suggestions, and
# nothing is typed into the agent's terminal.
case_answer_decides_a_permission_prompt() {
  asks_demo
  core_terminals abc-4-x:t4
  hc_term t4 blocked permission
  local option want
  for option in allow refuse 'allow from now on'; do
    hold_start ABC-4 t4 "$(permission_input 'npm test -- asks' "$SUGGESTIONS")"
    [ -n "$HOOK_ID" ] || { hold_stop "$HOOK_PID"; return; }
    answer demo ABC-4 "$HOOK_ID" "$option"
    [ "$CODE" = 0 ] || fail "answering with '$option' exited $CODE: $OUT"
    case $OUT in *"ABC-4's permission prompt: $option"*) ;; *) fail "did not say the prompt was given '$option': $OUT" ;; esac
    hold_ends "answered with '$option'"
    [ "$HOOK_CODE" = 0 ] || fail "the hook exited $HOOK_CODE for '$option'"
    case $option in
      allow) want='{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"allow"}}}' ;;
      refuse) want='{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"deny","message":"The human refused this, with ocnus task answer."}}}' ;;
      *) want="{\"hookSpecificOutput\":{\"hookEventName\":\"PermissionRequest\",\"decision\":{\"behavior\":\"allow\",\"updatedPermissions\":$SUGGESTIONS}}}" ;;
    esac
    [ "$HOOK_OUT" = "$want" ] || fail "wrong decision for '$option': $HOOK_OUT"
    [ ! -e "$ASKS_HOME" ] || fail "'$option' left a file behind: $(asks_files)"
  done
  [ -z "$(hc_typed)" ] || fail "typed into the agent's terminal: $(hc_typed)"
  # From now on is an option only of a prompt that came with suggestions.
  hold_start ABC-4 t4 "$(permission_input 'npm test')"
  answer demo ABC-4 "$HOOK_ID" 'allow from now on'
  refused_with 'no suggestions' 'takes only one of its options, not your own words: allow | refuse.'
  [ ! -s "$TMP/hook-out-t4" ] || fail "the hook decided for an option its prompt does not have: $(cat "$TMP/hook-out-t4")"
  hold_stop "$HOOK_PID"
}

# An approval, a choice and a merge are each answered in the human's own
# words, which go to the agent as their reply, after --, so that words that
# start with a dash, as a list does, are hc's text and not its options, and
# for a merge GitHub is asked nothing. A permission prompt given words is refused, naming its
# options, and its hook goes on waiting.
case_answer_takes_the_humans_own_words() {
  asks_demo
  merge_task api
  approval_waits
  choice_waits
  merge_waits
  tabs_open with-the-merge
  local a c m
  a=$(row_id ABC-1) c=$(row_id ABC-2) m=$(row_id ABC-3)
  hc_after t1 send working
  hc_after t2 send working
  hc_after t3 send working
  answer demo ABC-1 "$a" 'change plan: keep the old exporter, and say why'
  [ "$CODE" = 0 ] || fail "words for the approval exited $CODE: $OUT"
  # Words given unquoted are joined.
  answer demo ABC-2 "$c" neither, rename the export first
  [ "$CODE" = 0 ] || fail "words for the choice exited $CODE: $OUT"
  # Words of two lines, a list, go as they are, in one send.
  answer demo ABC-3 "$m" '- Not yet: add a line to the changelog
- and push again'
  [ "$CODE" = 0 ] || fail "words for the merge exited $CODE: $OUT"
  [ "$(hc_sends)" = 't1 change plan: keep the old exporter, and say why
t2 neither, rename the export first
t3 - Not yet: add a line to the changelog' ] || fail "the words were not sent as they are: $(hc_sends)"
  [ "$(grep -c '^send ' "$TMP/hc-calls.log")" = 3 ] && grep -qx -e '- and push again' "$TMP/hc-calls.log" ||
    fail "the words of two lines did not go in one send: $(hc_calls)"
  [ "$(grep -c '^send t[0-9]* -- ' "$TMP/hc-calls.log")" = 3 ] ||
    fail "the words did not go after --, so hc would take words that start with a dash for its options: $(hc_calls)"
  [ "$(gh_count)" = 0 ] || fail "asked GitHub for a merge answered in words: $(gh_calls)"
  # An option of a merge other than merge is words too.
  hand ABC-3 'step: pr
status: answered
answer: asked for a change'
  merge_waits
  m=$(row_id ABC-3)
  hc_term t3 done
  hc_after t3 send working
  answer demo ABC-3 "$m" 'stop here'
  [ "$CODE" = 0 ] || fail "stop here for the merge exited $CODE: $OUT"
  [ "$(hc_sends | tail -n 1)" = 't3 stop here' ] || fail "stop here was not sent to the agent: $(hc_sends)"
  [ "$(gh_count)" = 0 ] || fail "asked GitHub for a merge answered with stop here: $(gh_calls)"

  core_terminals abc-4-x:t4
  hc_term t4 blocked permission
  hold_start ABC-4 t4 "$(permission_input 'npm test' "$SUGGESTIONS")"
  answer demo ABC-4 "$HOOK_ID" 'only this once, please'
  refused_with 'words for a permission prompt' 'takes only one of its options, not your own words: allow | refuse | allow from now on.'
  kill -0 "$HOOK_PID" 2>/dev/null || fail "the hook ended when its prompt was given words"
  [ ! -s "$TMP/hook-out-t4" ] || fail "the hook decided when its prompt was given words: $(cat "$TMP/hook-out-t4")"
  [ "$(asks_files)" = "./demo/ABC-4/$HOOK_ID.json" ] || fail "words for a permission prompt left an option: $(asks_files)"
  asks_json
  [ "$(ask_of ABC-4 .id)" = "\"$HOOK_ID\"" ] || fail "the prompt is no longer listed: $ASKS"
  hold_stop "$HOOK_PID"
}

# Answering a merge with merge merges each of the card's open pull requests
# on GitHub, by squash, whatever method GitHub's merge button would use for
# the human in that repo, and at the commit it saw, with one call that asks
# and one mutation each. The watch is woken, and its next pass records the
# merge, as it does when the human merges on GitHub. It merges with the
# card's tab closed, nothing is sent to an agent, and no call names
# auto-merge.
case_answer_merges_the_pull_requests() {
  asks_demo
  merge_task api web
  merge_waits
  local m wakes out
  m=$(row_id ABC-3)
  gh_answers api "$(pr_merge_state "$(pr_answer OPEN "$API_PR" 600)" CLEAN aaa111)"
  gh_answers web "$(pr_merge_state "$(pr_answer OPEN "$WEB_PR" 600)" UNSTABLE bbb222)"
  gh_method api MERGE
  gh_method web REBASE
  # No tab is open for the card: the list marks it, and merge still merges.
  asks_json
  [ "$(ask_of ABC-3 .running)" = false ] || fail "the merge's agent is not marked as not running: $ASKS"
  wakes=$(watch_wakes)
  answer demo ABC-3 "$m" merge
  [ "$CODE" = 0 ] || fail "answering the merge exited $CODE: $OUT"
  [ "$(gh_calls)" = "graphql mergeable acme/api:feat/abc-3-x acme/web:feat/abc-3-x
graphql merge PR_api_7 SQUASH aaa111
graphql merge PR_web_8 SQUASH bbb222" ] || fail "did not ask once, then merge each by squash at its commit: $(gh_calls)"
  case $OUT in *"merged   $API_PR by squash"*"merged   $WEB_PR by squash"*) ;; *) fail "did not say what it merged, and how: $OUT" ;; esac
  [ "$(watch_wakes)" = $((wakes + 1)) ] || fail "the watch was not woken once: $(watch_wakes) wakes, from $wakes"
  [ -z "$(hc_typed)" ] || fail "typed into a terminal: $(hc_typed)"
  ! grep -qi 'automerge' "$TMP/gh-queries.log" || fail "a call names auto-merge: $(grep -i automerge "$TMP/gh-queries.log")"
  [ "$(card_rows ABC-3)" = 'pr needs-human ' ] || fail "task answer recorded a row: $(card_rows ABC-3)"
  [ ! -e "$ASKS_HOME" ] || fail "the merge left a file behind: $(asks_files)"
  # The watch's next pass sees them merged, and records it.
  linear_for_moves "$(move_answer ABC-3 'In Review')" "$(moved_answer Done)"
  out=$(HC_TERMINAL_ID=t9 "$E" task merges --once 2>&1) || fail "the watch's pass exited non-zero: $out"
  [ "$(card_rows ABC-3 | tail -n 2 | tr '\n' '|')" = 'pr answered |pr done merged|' ] ||
    fail "the watch's pass did not record the merge: $(card_rows ABC-3) $out"
}

# Only the open pull requests are merged: a repo the work did not change has
# none, and one that has merged already is left as it is.
case_answer_merges_only_the_open_ones() {
  asks_demo
  merge_task api web docs
  merge_waits
  local m
  m=$(row_id ABC-3)
  gh_answers api "$(pr_answer MERGED "$API_PR" 600)"
  gh_answers web "$(pr_merge_state "$(pr_answer OPEN "$WEB_PR" 600)" HAS_HOOKS ccc333)"
  gh_method web REBASE
  answer demo ABC-3 "$m" merge
  [ "$CODE" = 0 ] || fail "merging the one open pull request exited $CODE: $OUT"
  [ "$(gh_merges)" = 'PR_web_8 SQUASH ccc333' ] || fail "did not merge the open one alone, by squash: $(gh_calls)"
  [ "$(gh_count)" = 2 ] || fail "expected one call that asks and one merge: $(gh_calls)"
  case $OUT in *"merged   $WEB_PR by squash"*) ;; *) fail "did not say what it merged, and how: $OUT" ;; esac
}

# Record that the pull request $2 of the repo $1 of ABC-3 is in a stack on
# GitHub, as the stack pass does once it has linked it there.
in_github_stack() {
  store_q "create table if not exists github_stacks (
      space text not null, card text not null, repo text not null,
      url text not null, stack integer not null, at text not null,
      primary key (space, card, repo));
    insert into github_stacks (space, card, repo, url, stack, at)
      values ('demo', 'ABC-3', '$1', '$2', 1, '2026-01-01T00:00:00Z');" >/dev/null
}

# A pull request in a stack on GitHub is merged with GitHub's asynchronous
# merge, which GitHub asks for to merge one, at the commit it saw and by
# squash, whatever its repo's method: the answer waits, asking what came
# of it, until GitHub says it merged, and then merges the next as it does
# any. It goes into the slice below's branch, as a stacked one does, yet
# merges, since the stack merges into the default branch. The watch is
# woken once, and no call names auto-merge.
case_answer_merges_a_pull_request_in_a_stack_on_github() {
  asks_demo
  merge_task api web
  merge_waits
  local m wakes
  m=$(row_id ABC-3)
  in_github_stack api "$API_PR"
  gh_answers api "$(pr_merge_state "$(pr_base feat/abc-2-y "$(pr_answer OPEN "$API_PR" 600)")" CLEAN aaa111)"
  gh_answers web "$(pr_merge_state "$(pr_answer OPEN "$WEB_PR" 600)" CLEAN bbb222)"
  gh_method api MERGE
  gh_merge_async api 2 merged
  wakes=$(watch_wakes)
  answer demo ABC-3 "$m" merge
  [ "$CODE" = 0 ] || fail "answering the merge exited $CODE: $OUT"
  [ "$(gh_calls)" = "graphql mergeable acme/api:feat/abc-3-x acme/web:feat/abc-3-x
rest PUT repos/acme/api/pulls/7/merge-async {\"sha\":\"aaa111\",\"merge_method\":\"squash\",\"merge_action\":\"default\"}
rest GET repos/acme/api/pulls/7/merge-async/uuid-api-7
rest GET repos/acme/api/pulls/7/merge-async/uuid-api-7
rest GET repos/acme/api/pulls/7/merge-async/uuid-api-7
graphql merge PR_web_8 SQUASH bbb222" ] ||
    fail "did not merge the pull request in a stack with the asynchronous merge, waiting till it merged, then the other: $(gh_calls)"
  case $OUT in
    *"merged   $API_PR by squash, with each open pull request below it in its stack on GitHub"*"merged   $WEB_PR by squash"*) ;;
    *) fail "did not say what it merged, and how: $OUT" ;;
  esac
  [ "$(watch_wakes)" = $((wakes + 1)) ] || fail "the watch was not woken once: $(watch_wakes) wakes, from $wakes"
  ! grep -qi 'automerge\|auto_merge' "$TMP/gh-queries.log" "$TMP/gh-calls.log" || fail "a call names auto-merge"
  [ "$(card_rows ABC-3)" = 'pr needs-human ' ] || fail "task answer recorded a row: $(card_rows ABC-3)"
}

# When GitHub's asynchronous merge of a pull request in a stack fails, or
# puts it in a merge queue, so that it has not merged, the answer stops
# there, saying why, with nothing after it merged, and the watch not woken.
case_answer_stops_at_a_merge_in_a_stack_that_does_not_merge() {
  asks_demo
  merge_task api web
  merge_waits
  local m wakes
  m=$(row_id ABC-3)
  in_github_stack api "$API_PR"
  gh_answers api "$(pr_merge_state "$(pr_answer OPEN "$API_PR" 600)" CLEAN aaa111)"
  gh_answers web "$(pr_merge_state "$(pr_answer OPEN "$WEB_PR" 600)" CLEAN bbb222)"
  wakes=$(watch_wakes)
  gh_merge_async api 1 failed 'Merge conflict between base and head'
  answer demo ABC-3 "$m" merge
  refused_with "a failed merge" "GitHub did not merge $API_PR: Merge conflict between base and head. Nothing was forced, and no auto-merge was turned on."
  [ -z "$(gh_merges)" ] || fail "merged another after a merge that failed: $(gh_merges)"
  rm -rf "$TMP/gh-async" "$TMP/gh-calls.log"
  gh_merge_async api 1 enqueued
  answer demo ABC-3 "$m" merge
  refused_with "a merge put in a queue" "GitHub did not merge $API_PR: GitHub took the merge, but put the pull request in the merge queue, so it has not merged yet."
  [ -z "$(gh_merges)" ] || fail "merged another after a merge put in a queue: $(gh_merges)"
  [ "$(watch_wakes)" = "$wakes" ] || fail "woke the watch for a merge that did not merge"
}

# When GitHub would not merge one of the card's pull requests as it stands,
# in conflict, blocked by a required check, behind, a draft, closed, or not
# worked out yet, or it is in a repo that does not allow squash merging,
# none is merged: the command names that pull request and why, and exits
# non-zero. So it does when GitHub cannot be asked, when every pull request
# has merged already, and when GitHub refuses the merge itself. Nothing is
# forced, and no call names auto-merge.
case_answer_merges_nothing_github_would_not() {
  asks_demo
  merge_task api web
  merge_waits
  local m state why wakes
  m=$(row_id ABC-3)
  while IFS='|' read -r state why; do
    gh_reset
    gh_answers api "$(pr_merge_state "$(pr_answer OPEN "$API_PR" 600)" CLEAN aaa111)"
    gh_answers web "$(pr_merge_state "$(pr_answer OPEN "$WEB_PR" 600)" "$state" bbb222)"
    answer demo ABC-3 "$m" merge
    refused_with "a pull request that is $state" "  $WEB_PR: $why"
    case $OUT in *'None was merged, nothing was forced and no auto-merge was turned on.'*) ;; *) fail "$state: did not say that none was merged: $OUT" ;; esac
    case $OUT in *"$API_PR"*) fail "$state: named the pull request GitHub would merge: $OUT" ;; esac
    [ -z "$(gh_merges)" ] || fail "$state: merged something: $(gh_calls)"
    [ "$(gh_count)" = 1 ] || fail "$state: asked GitHub more than once: $(gh_calls)"
    ! grep -qi 'automerge' "$TMP/gh-queries.log" || fail "$state: a call names auto-merge"
  done <<'EOF'
DIRTY|it is in conflict with its base branch
BLOCKED|GitHub blocks its merge, as with a required check not passed or a required review missing
BEHIND|it is behind its base branch, and its repo wants it up to date first
DRAFT|it is a draft
UNKNOWN|GitHub has not worked out yet whether it can be merged; try again in a moment
EOF
  # One GitHub would merge, but ocnus would not: in a repo that does not
  # allow squash merging, the one way ocnus merges, or into the slice below's
  # branch, in no stack on GitHub, where a squash would keep its commits from
  # the default branch for good.
  local how web
  while IFS='|' read -r how why; do
    gh_reset
    gh_answers api "$(pr_merge_state "$(pr_answer OPEN "$API_PR" 600)" CLEAN aaa111)"
    web=$(pr_answer OPEN "$WEB_PR" 600)
    case $how in
      no-squash) gh_no_squash web ;;
      *) web=$(pr_base "$how" "$web") ;;
    esac
    gh_answers web "$(pr_merge_state "$web" CLEAN bbb222)"
    answer demo ABC-3 "$m" merge
    refused_with "$how" "  $WEB_PR: $why"
    case $OUT in *'None was merged'*) ;; *) fail "$how: did not say that none was merged: $OUT" ;; esac
    case $OUT in *"$API_PR"*) fail "$how: named the pull request GitHub would merge: $OUT" ;; esac
    [ -z "$(gh_merges)" ] || fail "$how: merged something: $(gh_calls)"
  done <<'EOF'
no-squash|its repo, acme/web, does not allow squash merging, the one way ocnus merges: turn on "Allow squash merging" in its settings on GitHub, under Pull Requests
feat/abc-2-y|it goes into the slice below's branch, feat/abc-2-y, where a squash would keep its commits from the default branch: merge the slice below first, and ocnus's watch moves it into the default branch
EOF
  # One closed without merging.
  gh_reset
  gh_answers api "$(pr_merge_state "$(pr_answer OPEN "$API_PR" 600)" CLEAN aaa111)"
  gh_answers web "$(pr_answer CLOSED "$WEB_PR" 600)"
  answer demo ABC-3 "$m" merge
  refused_with 'a closed pull request' "  $WEB_PR: it was closed without merging"
  [ -z "$(gh_merges)" ] || fail "merged beside a closed pull request: $(gh_calls)"
  # GitHub cannot be asked: gh is signed out.
  gh_reset
  gh_signed_out_at api 1
  answer demo ABC-3 "$m" merge
  refused_with 'gh signed out' 'GitHub could not be asked about it'
  case $OUT in *'gh auth login'*) ;; *) fail "did not say to sign in: $OUT" ;; esac
  [ -z "$(gh_merges)" ] || fail "merged with gh signed out: $(gh_calls)"
  # Every pull request has merged already: nothing to merge, and the watch
  # is woken to record it.
  gh_reset
  gh_answers api "$(pr_answer MERGED "$API_PR" 600)"
  gh_answers web "$(pr_answer MERGED "$WEB_PR" 600)"
  wakes=$(watch_wakes)
  answer demo ABC-3 "$m" merge
  refused_with 'all merged already' "ABC-3's pull requests have merged already, so nothing was merged"
  [ -z "$(gh_merges)" ] || fail "merged what had merged: $(gh_calls)"
  [ "$(watch_wakes)" = $((wakes + 1)) ] || fail "the watch was not woken for pull requests that had merged"
  # No pull request at all.
  gh_reset
  answer demo ABC-3 "$m" merge
  refused_with 'no pull request' 'ABC-3 has no pull request to merge'
  # A push reached one since GitHub was asked: GitHub refuses its merge, at
  # the commit it was asked about, and the command says so.
  gh_reset
  gh_answers api "$(pr_merge_state "$(pr_answer OPEN "$API_PR" 600)" CLEAN aaa111)"
  gh_head_moved api fff999
  answer demo ABC-3 "$m" merge
  refused_with 'a head commit that moved' "GitHub did not merge $API_PR: Head branch was modified. Review and try the merge again."
  [ "$(gh_merges)" = 'PR_api_7 SQUASH aaa111' ] || fail "did not ask for the merge at the commit GitHub gave: $(gh_calls)"
  # GitHub refuses the second merge itself: the first has merged by then, and
  # the command says so.
  gh_reset
  gh_answers api "$(pr_merge_state "$(pr_answer OPEN "$API_PR" 600)" CLEAN aaa111)"
  gh_answers web "$(pr_merge_state "$(pr_answer OPEN "$WEB_PR" 600)" CLEAN bbb222)"
  gh_merge_refused web 'Required status check "ci" is expected.'
  wakes=$(watch_wakes)
  answer demo ABC-3 "$m" merge
  refused_with 'a merge GitHub refuses' "GitHub did not merge $WEB_PR: Required status check \"ci\" is expected."
  case $OUT in *"Merged before it: $API_PR"*) ;; *) fail "did not say what had merged before it: $OUT" ;; esac
  [ "$(gh_merges | grep -c .)" = 2 ] || fail "did not stop at the merge GitHub refused: $(gh_calls)"
  # A repo that merges through a queue takes the merge and leaves the pull
  # request open: that is not merged.
  gh_reset
  gh_answers api "$(pr_merge_state "$(pr_answer OPEN "$API_PR" 600)" CLEAN aaa111)"
  : > "$TMP/gh/api/merge.queued"
  answer demo ABC-3 "$m" merge
  refused_with 'a merge queue' "GitHub did not merge $API_PR: GitHub took the merge, but the pull request is still OPEN"
  ! grep -qi 'automerge' "$TMP/gh-queries.log" || fail "a call names auto-merge"
  [ -z "$(hc_typed)" ] || fail "typed into a terminal: $(hc_typed)"
  [ "$(card_rows ABC-3)" = 'pr needs-human ' ] || fail "task answer recorded a row: $(card_rows ABC-3)"
  [ ! -e "$ASKS_HOME" ] || fail "a refused merge left a file behind: $(asks_files)"
}

# A merge needs gh: without it nothing is merged, and the command says what
# to install.
case_answer_merge_needs_gh() {
  asks_demo
  merge_task api
  hide_cmd gh
  merge_waits
  answer demo ABC-3 "$(row_id ABC-3)" merge
  refused_with 'no gh' 'gh is not installed'
  case $OUT in *'Nothing was merged'*) ;; *) fail "did not say that nothing was merged: $OUT" ;; esac
}

# ABC-3's merge requests on GitLab: api's and web's on gitlab.com, and web's
# on a GitLab of its own.
API_MR=https://gitlab.com/acme/sub/api/-/merge_requests/7
WEB_MR=https://gitlab.com/acme/sub/web/-/merge_requests/8
OWN_MR=https://gitlab.example.com/team/web/-/merge_requests/8

# ABC-3 waits on its merge, as sdlc-pr asks for it on GitLab, naming the
# merge requests given.
#   mr_merge_waits <the links, as the question names them>
mr_merge_waits() { hand ABC-3 "$(skill_block sdlc-pr merged "$1" | sed 's/ on GitHub / on GitLab /')"; }

# With the forge on GitLab, answering a merge with merge merges each of the
# card's open merge requests, each on the GitLab of its repo's origin, with
# one call a host that asks and one mutation each: at the commit GitLab gave
# for its head, and by squash, whether or not GitLab would squash the merge
# request when it merges, the project's own merge method deciding whether a
# merge commit comes beside the squash commit. A GitLab that
# merges in the background, as gitlab.com does, answers the mutation with
# the merge request opened: the answer looks at it once a second until
# GitLab says it merged, and only then merges the next. No call names a
# strategy, so no merge train is started and no auto-merge is turned on.
# The watch is woken, and its next pass records the merge, as it does when
# the human merges on GitLab's own page. Nothing is sent to an agent.
case_answer_merges_on_gitlab() {
  asks_demo
  merge_task api web
  gitlab_repos api web
  on_gitlab "$HOME/Dev/web" https://gitlab.example.com/team/web.git
  mr_merge_waits "$API_MR and $OWN_MR"
  local m wakes out
  m=$(row_id ABC-3)
  glab_answers acme_sub_api "$(mr_merge_status "$(mr_answer opened "$API_MR" 600)" MERGEABLE aaa111)"
  glab_answers gitlab.example.com_team_web "$(mr_merge_status "$(mr_answer opened "$OWN_MR" 600)" MERGEABLE bbb222 true)"
  glab_merge_async acme_sub_api
  wakes=$(watch_wakes)
  answer demo ABC-3 "$m" merge
  [ "$CODE" = 0 ] || fail "answering the merge exited $CODE: $OUT"
  [ "$(glab_calls)" = "graphql mergeable acme/sub/api:feat/abc-3-x
--hostname gitlab.example.com graphql mergeable team/web:feat/abc-3-x
graphql accept acme/sub/api!7 aaa111 true
graphql state acme/sub/api!7
graphql state acme/sub/api!7
--hostname gitlab.example.com graphql accept team/web!8 bbb222 true" ] ||
    fail "did not ask each host once, then merge each at its head by squash, waiting for the merge GitLab made in the background: $(glab_calls)"
  case $OUT in
    *"merged   $API_MR by squash"*"merged   $OWN_MR by squash"*) ;;
    *) fail "did not say what it merged, and how: $OUT" ;;
  esac
  [ "$(watch_wakes)" = $((wakes + 1)) ] || fail "the watch was not woken once: $(watch_wakes) wakes, from $wakes"
  grep -q mergeRequestAccept "$TMP/glab-queries.log" || fail "no mergeRequestAccept was sent: $(cat "$TMP/glab-queries.log")"
  ! grep -qi 'strategy\|automerge\|auto_merge' "$TMP/glab-queries.log" ||
    fail "a call names a strategy or auto-merge: $(grep -i 'strategy\|automerge\|auto_merge' "$TMP/glab-queries.log")"
  [ "$(gh_count)" = 0 ] || fail "asked GitHub with the forge on GitLab: $(gh_calls)"
  [ -z "$(hc_typed)" ] || fail "typed into a terminal: $(hc_typed)"
  [ "$(card_rows ABC-3)" = 'pr needs-human ' ] || fail "task answer recorded a row: $(card_rows ABC-3)"
  [ ! -e "$ASKS_HOME" ] || fail "the merge left a file behind: $(asks_files)"
  # The watch's next pass sees them merged, and records it.
  linear_for_moves "$(move_answer ABC-3 'In Review')" "$(moved_answer Done)"
  out=$(HC_TERMINAL_ID=t9 "$E" task merges --once 2>&1) || fail "the watch's pass exited non-zero: $out"
  [ "$(card_rows ABC-3 | tail -n 2 | tr '\n' '|')" = 'pr answered |pr done merged|' ] ||
    fail "the watch's pass did not record the merge: $(card_rows ABC-3) $out"
}

# When GitLab would not merge one of the card's merge requests as it stands,
# as its detailedMergeStatus says, none is merged: the command names that
# merge request and why, in ocnus's words for its status, and exits
# non-zero, with no mergeRequestAccept sent. A conflict is dirty, as GitLab
# 15.6 to 16.0 say one with BROKEN_STATUS, a merge request that needs a
# rebase is behind, a draft is draft, one GitLab is still checking, or
# locked while GitLab merges it, is not worked out yet, and every other
# status, as for a pipeline that must pass or an approval missing, is
# blocked. So it is for one in a project that does not allow squash
# merging, for one closed without merging, when every one has merged
# already, and when the branches have none.
case_answer_merges_nothing_gitlab_would_not() {
  asks_demo
  merge_task api web
  gitlab_repos api web
  mr_merge_waits "$API_MR and $WEB_MR"
  local m status why wakes blocked unknown
  m=$(row_id ABC-3)
  blocked='GitLab blocks its merge, as with a required check not passed or a required review missing'
  unknown='GitLab has not worked out yet whether it can be merged; try again in a moment'
  while IFS='|' read -r status why; do
    glab_reset
    glab_answers acme_sub_api "$(mr_merge_status "$(mr_answer opened "$API_MR" 600)" MERGEABLE aaa111)"
    glab_answers acme_sub_web "$(mr_merge_status "$(mr_answer opened "$WEB_MR" 600)" "$status" bbb222)"
    case $why in blocked) why=$blocked ;; unknown) why=$unknown ;; esac
    answer demo ABC-3 "$m" merge
    refused_with "a merge request that is $status" "  $WEB_MR: $why"
    case $OUT in *'None was merged, nothing was forced and no auto-merge was turned on.'*) ;;
      *) fail "$status: did not say that none was merged: $OUT" ;; esac
    case $OUT in *"$API_MR"*) fail "$status: named the merge request GitLab would merge: $OUT" ;; esac
    [ -z "$(glab_merges)" ] || fail "$status: merged something: $(glab_calls)"
    [ "$(glab_count)" = 1 ] || fail "$status: asked GitLab more than once: $(glab_calls)"
  done <<'EOF'
CONFLICT|it is in conflict with its base branch
BROKEN_STATUS|it is in conflict with its base branch
NEED_REBASE|it is behind its base branch, and its repo wants it up to date first
DRAFT_STATUS|it is a draft
UNCHECKED|unknown
CHECKING|unknown
PREPARING|unknown
APPROVALS_SYNCING|unknown
CI_MUST_PASS|blocked
CI_STILL_RUNNING|blocked
NOT_APPROVED|blocked
DISCUSSIONS_NOT_RESOLVED|blocked
BLOCKED_STATUS|blocked
EOF
  # One locked, as while GitLab merges it, is not worked out yet.
  glab_reset
  glab_answers acme_sub_web "$(mr_merge_status "$(mr_answer locked "$WEB_MR" 600)" MERGEABLE bbb222)"
  answer demo ABC-3 "$m" merge
  refused_with 'a locked merge request' "  $WEB_MR: $unknown"
  [ -z "$(glab_merges)" ] || fail "merged a locked merge request: $(glab_calls)"
  # One GitLab would merge, but ocnus would not: in a project that does not
  # allow squash merging, the one way ocnus merges, or into the slice below's
  # branch, as every stacked slice's is on GitLab, where a squash would keep
  # its commits from the default branch for good.
  local how web
  while IFS='|' read -r how why; do
    glab_reset
    glab_answers acme_sub_api "$(mr_merge_status "$(mr_answer opened "$API_MR" 600)" MERGEABLE aaa111)"
    web=$(mr_answer opened "$WEB_MR" 600)
    case $how in
      no-squash) glab_squash_never acme_sub_web ;;
      *) web=$(mr_into "$how" "$web" bbb222) ;;
    esac
    glab_answers acme_sub_web "$(mr_merge_status "$web" MERGEABLE bbb222)"
    answer demo ABC-3 "$m" merge
    refused_with "$how" "  $WEB_MR: $why"
    case $OUT in *'None was merged'*) ;; *) fail "$how: did not say that none was merged: $OUT" ;; esac
    case $OUT in *"$API_MR"*) fail "$how: named the merge request GitLab would merge: $OUT" ;; esac
    [ -z "$(glab_merges)" ] || fail "$how: merged something: $(glab_calls)"
  done <<'EOF'
no-squash|its repo, acme/sub/web, does not allow squash merging, the one way ocnus merges: set "Squash commits when merging" to anything but "Do not allow" in its settings on GitLab, under Merge requests
feat/abc-2-y|it goes into the slice below's branch, feat/abc-2-y, where a squash would keep its commits from the default branch: merge the slice below first, and ocnus's watch moves it into the default branch
EOF
  # One closed without merging.
  glab_reset
  glab_answers acme_sub_api "$(mr_merge_status "$(mr_answer opened "$API_MR" 600)" MERGEABLE aaa111)"
  glab_answers acme_sub_web "$(mr_answer closed "$WEB_MR" 600)"
  answer demo ABC-3 "$m" merge
  refused_with 'a closed merge request' "  $WEB_MR: it was closed without merging"
  [ -z "$(glab_merges)" ] || fail "merged beside a closed merge request: $(glab_calls)"
  # Every merge request has merged already: nothing to merge, and the watch
  # is woken to record it.
  glab_reset
  glab_answers acme_sub_api "$(mr_answer merged "$API_MR" 600)"
  glab_answers acme_sub_web "$(mr_answer merged "$WEB_MR" 600)"
  wakes=$(watch_wakes)
  answer demo ABC-3 "$m" merge
  refused_with 'all merged already' "ABC-3's merge requests have merged already, so nothing was merged"
  [ -z "$(glab_merges)" ] || fail "merged what had merged: $(glab_calls)"
  [ "$(watch_wakes)" = $((wakes + 1)) ] || fail "the watch was not woken for merge requests that had merged"
  # No merge request at all.
  glab_reset
  answer demo ABC-3 "$m" merge
  refused_with 'no merge request' 'ABC-3 has no merge request to merge'
  [ "$(gh_count)" = 0 ] || fail "asked GitHub with the forge on GitLab: $(gh_calls)"
  [ "$(card_rows ABC-3)" = 'pr needs-human ' ] || fail "task answer recorded a row: $(card_rows ABC-3)"
  [ ! -e "$ASKS_HOME" ] || fail "a refused merge left a file behind: $(asks_files)"
}

# When GitLab refuses a merge, as for a push since it was asked, or its merge
# fails inside GitLab, whether GitLab merges in the background or within the
# mutation, the answer stops there with GitLab's words, naming the merge
# requests merged before it. So it does, saying it has not merged, when the
# merge request is still opened after a minute of looks, as in a project
# that merges through a merge train. A GitLab of its own that refuses
# glab's sign-in merges nothing, and the answer says to sign glab in to that
# host. Nothing is forced, and no call names a strategy or auto-merge.
case_answer_stops_where_gitlab_does_not_merge() {
  asks_demo
  merge_task api web
  gitlab_repos api web
  mr_merge_waits "$API_MR and $WEB_MR"
  local m wakes
  m=$(row_id ABC-3)
  # A push reached one since GitLab was asked: GitLab refuses its merge at
  # the commit it gave.
  glab_answers acme_sub_api "$(mr_merge_status "$(mr_answer opened "$API_MR" 600)" MERGEABLE aaa111)"
  glab_head_moved acme_sub_api fff999
  wakes=$(watch_wakes)
  answer demo ABC-3 "$m" merge
  refused_with 'a head commit that moved' "GitLab did not merge $API_MR: The merge-head is not at the anticipated SHA. Nothing was forced, and no auto-merge was turned on."
  [ "$(glab_merges)" = 'acme/sub/api!7 aaa111 true' ] || fail "did not ask for the merge at the commit GitLab gave: $(glab_calls)"
  [ "$(watch_wakes)" = "$wakes" ] || fail "woke the watch with nothing merged"
  # A merge GitLab makes in the background fails: GitLab's words, from the
  # merge request's mergeError, and nothing after it.
  glab_reset
  glab_answers acme_sub_api "$(mr_merge_status "$(mr_answer opened "$API_MR" 600)" MERGEABLE aaa111)"
  glab_answers acme_sub_web "$(mr_merge_status "$(mr_answer opened "$WEB_MR" 600)" MERGEABLE bbb222)"
  glab_merge_async acme_sub_api 2
  glab_merge_fails acme_sub_api 'Something went wrong during merge pre-receive hook'
  answer demo ABC-3 "$m" merge
  refused_with 'a background merge that failed' "GitLab did not merge $API_MR: GitLab took the merge, but it failed: Something went wrong during merge pre-receive hook. Nothing was forced"
  [ "$(glab_merges)" = 'acme/sub/api!7 aaa111 true' ] || fail "asked for another merge after one that failed: $(glab_calls)"
  [ "$(glab_calls | grep -c 'graphql state acme/sub/api!7')" = 3 ] ||
    fail "did not look at the merge request until its merge had failed: $(glab_calls)"
  # A merge GitLab makes within the mutation fails, as before 16.5: the
  # mutation's own answer gives GitLab's words, and the one before it merged.
  glab_reset
  glab_answers acme_sub_api "$(mr_merge_status "$(mr_answer opened "$API_MR" 600)" MERGEABLE aaa111)"
  glab_answers acme_sub_web "$(mr_merge_status "$(mr_answer opened "$WEB_MR" 600)" MERGEABLE bbb222)"
  glab_merge_fails acme_sub_web '3:Rebase failed'
  answer demo ABC-3 "$m" merge
  refused_with 'a merge that failed' "GitLab did not merge $WEB_MR: GitLab took the merge, but it failed: 3:Rebase failed. Merged before it: $API_MR. Nothing was forced"
  case $(glab_calls) in *'graphql state'*) fail "looked again at a merge whose failure the mutation gave: $(glab_calls)" ;; esac
  # A merge train: GitLab takes the second merge and leaves it opened, look
  # after look, so it has not merged, and the first has.
  glab_reset
  glab_answers acme_sub_api "$(mr_merge_status "$(mr_answer opened "$API_MR" 600)" MERGEABLE aaa111)"
  glab_answers acme_sub_web "$(mr_merge_status "$(mr_answer opened "$WEB_MR" 600)" MERGEABLE bbb222)"
  glab_merge_train acme_sub_web
  ASKS_PAUSE=0 answer demo ABC-3 "$m" merge
  refused_with 'a merge train' "GitLab did not merge $WEB_MR: GitLab took the merge, but the merge request was still opened after 60 seconds, as in a project that merges through a merge train, so look on GitLab whether it merged. Merged before it: $API_MR. Nothing was forced"
  [ "$(glab_merges)" = 'acme/sub/api!7 aaa111 true
acme/sub/web!8 bbb222 true' ] || fail "did not merge the first, then ask for the second: $(glab_calls)"
  [ "$(glab_calls | grep -c 'graphql state acme/sub/web!8')" = 60 ] ||
    fail "did not look at the merge request once a second for a minute: $(glab_calls | grep -c 'graphql state')"
  # A GitLab of its own that refuses glab's sign-in.
  glab_reset
  on_gitlab "$HOME/Dev/web" https://gitlab.example.com/team/web.git
  glab_answers acme_sub_api "$(mr_merge_status "$(mr_answer opened "$API_MR" 600)" MERGEABLE aaa111)"
  glab_answers gitlab.example.com_team_web "$(mr_merge_status "$(mr_answer opened "$OWN_MR" 600)" MERGEABLE bbb222)"
  glab_signed_out gitlab.example.com
  answer demo ABC-3 "$m" merge
  refused_with 'a GitLab of its own signed out' "  the merge request of web: GitLab could not be asked about it (GitLab at gitlab.example.com refused glab's sign-in"
  case $OUT in *'glab needs signing in to GitLab'*'Sign in with: glab auth login --hostname gitlab.example.com'*) ;;
    *) fail "did not say to sign glab in to gitlab.example.com: $OUT" ;; esac
  [ -z "$(glab_merges)" ] || fail "merged with a host signed out: $(glab_calls)"
  ! grep -qi 'strategy\|automerge\|auto_merge' "$TMP/glab-queries.log" || fail "a call names a strategy or auto-merge"
  [ -z "$(hc_typed)" ] || fail "typed into a terminal: $(hc_typed)"
  [ "$(card_rows ABC-3)" = 'pr needs-human ' ] || fail "task answer recorded a row: $(card_rows ABC-3)"
  [ ! -e "$ASKS_HOME" ] || fail "a refused merge left a file behind: $(asks_files)"
}

# --- one question, still waiting ---------------------------------------------

# An answer is for one question, the one the list showed. One answered in the
# tab since, or that the agent has asked past, gets nothing: the command says
# why and exits non-zero. The question that waits now takes its answer.
case_answer_refuses_a_question_that_no_longer_waits() {
  asks_demo
  merge_task api
  approval_waits
  merge_waits
  tabs_open with-the-merge
  local a b m
  a=$(row_id ABC-1) m=$(row_id ABC-3)
  gh_answers api "$(pr_merge_state "$(pr_answer OPEN "$API_PR" 600)" CLEAN aaa111)"
  # Answered in the tab: the agent has recorded the answer.
  hand ABC-1 'step: breakdown
status: answered
answer: change plan'
  hand ABC-3 'step: pr
status: answered
answer: asked for a change'
  answer demo ABC-1 "$a" approve
  refused_with 'an approval answered in the tab' "ABC-1's question $a no longer waits: it was answered already, in the tab or by an earlier answer. Nothing was sent or merged."
  answer demo ABC-3 "$m" merge
  refused_with 'a merge answered in the tab' "ABC-3's question $m no longer waits: it was answered already"
  # The agent has asked another since.
  hand ABC-1 'step: plan
status: needs-human
question: Keep the old exporter?
options: keep it | remove it'
  b=$(row_id ABC-1)
  answer demo ABC-1 "$a" approve
  refused_with 'a question the agent has asked past' "ABC-1's question $a no longer waits: its agent has asked another since, question $b."
  [ -z "$(hc_typed)" ] || fail "typed into a terminal for a question that no longer waits: $(hc_typed)"
  [ "$(gh_count)" = 0 ] || fail "asked GitHub for a merge that no longer waits: $(gh_calls)"
  [ ! -e "$ASKS_HOME" ] || fail "a refused answer left a file: $(asks_files)"
  # The list shows the question that waits now, and it takes its answer.
  asks_json
  [ "$(ask_of ABC-1 '[.id, .kind, .options]')" = "[\"$b\",\"choice\",[\"keep it\",\"remove it\"]]" ] || fail "the list does not show the newer question: $ASKS"
  hc_after t1 send working
  answer demo ABC-1 "$b" 'remove it'
  [ "$CODE" = 0 ] || fail "answering the newer question exited $CODE: $OUT"
  [ "$(hc_sends)" = 't1 remove it' ] || fail "the newer question's answer was not the only send: $(hc_sends)"
}

# A second answer to a question, given while the agent works on the first and
# has recorded nothing yet, is not sent: once the agent's turn has ended, the
# question is found answered.
case_answer_is_not_sent_twice() {
  asks_demo
  choice_waits
  tabs_open
  local c
  c=$(row_id ABC-2)
  hc_after t2 send working
  answer demo ABC-2 "$c" 'keep both exports'
  [ "$CODE" = 0 ] || fail "the first answer exited $CODE: $OUT"
  # The agent records the first answer and ends its turn while the second
  # waits: the sleep stand-in has it do so at its first call.
  hc_term t2 done
  mv "$TMP/hc-get-t2.json" "$TMP/hc-get-t2.ended.json"
  hc_term t2 working
  stand_in "$TMP/bin/sleep" <<EOF
#!/usr/bin/env bash
echo "\$*" >> "$TMP/sleep-calls.log"
[ -e "$TMP/hc-get-t2.ended.json" ] || exit 0
PATH=/usr/bin:/bin sqlite3 -init /dev/null -batch "$HOME/.config/ocnus/ocnus.db" "insert into handoffs (at, space, card, step, status, answer)
  values (strftime('%Y-%m-%dT%H:%M:%SZ', 'now'), 'demo', 'ABC-2', 'pr', 'answered', 'keep both exports');" >/dev/null 2>&1
mv "$TMP/hc-get-t2.ended.json" "$TMP/hc-get-t2.json"
EOF
  answer demo ABC-2 "$c" "keep main's"
  refused_with 'a second answer' "ABC-2's question $c no longer waits: it was answered already, in the tab or by an earlier answer."
  [ "$(hc_sends)" = 't2 keep both exports' ] || fail "the second answer was sent: $(hc_sends)"
  [ ! -e "$ASKS_HOME" ] || fail "a refused answer left a file: $(asks_files)"
}

# The session IDs of the parked cards' agents, as `task new` and `task
# build` would have chosen them.
PARKED_WRITE=44444444-4444-4444-8444-444444444444
PARKED_BUILD=55555555-5555-4555-8555-555555555555

# ABC-1's write-up session and ABC-2's build session recorded, each with the
# transcript Claude Code keeps of it, so that each card can be resumed while
# its question waits with no agent running: ABC-2's in its task,
# abc-2-fix-it, which holds a worktree of api. The skills and phase profiles
# are linked (claude_links_made), and claude is on PATH, a stand-in that logs
# how it was started. Run it once the cards' hand-offs are recorded.
sessions_kept() {
  claude_links_made
  stub claude
  mkdir -p "$T/abc-2-fix-it/api"
  : > "$T/abc-2-fix-it/api/.git"
  session_at ABC-1 write-up "$PARKED_WRITE" 10:00:00
  write_transcript "$PARKED_WRITE" "$P/demo" >/dev/null
  session_at ABC-2 build "$PARKED_BUILD" 10:00:00
  write_transcript "$PARKED_BUILD" "$T/abc-2-fix-it/api" >/dev/null
}
# How many tabs the app was asked to open, and the last of them, as the
# JSON it was given.
tabs_opened() { grep -c '^do tab\.new ' "$TMP/herdr-calls.log" 2>/dev/null || true; }
tab_opened() { grep '^do tab\.new ' "$TMP/herdr-calls.log" 2>/dev/null | tail -n 1 | sed 's/^do tab\.new //'; }
# Forget what was asked of Herdr and of herdr-core.
herdr_forget() { : > "$TMP/herdr-calls.log"; rm -f "$TMP/hc-calls.log"; }

# A question whose card is parked, with no agent running and a session that
# can be continued, is listed as one that an answer resumes, in place of
# agent not running, and has parked true in the JSON. A card whose agent
# runs, or whose session cannot be continued, is not parked. The list only
# reads: it opens, starts and types nothing. Before this change a parked
# card's question was listed as one whose agent is not running.
case_asks_marks_a_parked_card() {
  asks_demo
  approval_waits
  choice_waits
  merge_waits
  sessions_kept
  core_terminals abc-2-fix-it:t2
  hc_term t2 idle
  local a m out
  a=$(row_id ABC-1) m=$(row_id ABC-3)
  herdr_forget
  asks_json
  [ "$(ask_of ABC-1 '[.running, .parked]')" = '[false,true]' ] || fail "the parked card's question is not parked: $(ask_of ABC-1 .)"
  [ "$(ask_of ABC-2 '[.running, .parked]')" = '[true,false]' ] || fail "the question of a card whose agent runs is parked: $(ask_of ABC-2 .)"
  [ "$(ask_of ABC-3 '[.running, .parked]')" = '[false,false]' ] ||
    fail "the question of a card with no session to continue is parked: $(ask_of ABC-3 .)"
  out=$("$E" task asks demo 2>&1) || fail "task asks exited non-zero: $out"
  grep -Eq "^ABC-1  approval  $a  asked .* ago, parked: an answer resumes it\$" <<<"$out" ||
    fail "the list does not mark the parked card's question: $out"
  grep -Eq "^ABC-3  merge  $m  asked .* ago, agent not running\$" <<<"$out" ||
    fail "the list does not mark the question whose agent is not running: $out"
  [ "$(tabs_opened)" = 0 ] && [ "$(hc_runs)" = 0 ] && [ -z "$(hc_typed)" ] ||
    fail "task asks opened, started or typed something: $(hc_calls) $(cat "$TMP/herdr-calls.log")"
}

# A card handed over to another machine waits there, not here: task asks no
# longer lists its question, and task answer refuses it, saying so, with
# nothing sent, opened or resumed, even though it is parked.
case_asks_and_answer_leave_a_handed_over_card_alone() {
  asks_demo
  approval_waits
  choice_waits
  sessions_kept
  core_terminals abc-2-fix-it:t2
  hc_term t2 idle
  local a
  a=$(row_id ABC-1)
  record_handover demo ABC-1
  herdr_forget
  asks_json
  [ "$(printf '%s' "$ASKS" | jq -c '[.questions[].card]')" = '["ABC-2"]' ] ||
    fail "the list still shows the handed-over card's question: $ASKS"
  answer demo ABC-1 "$a" approve
  refused_with 'a handed-over card' "ABC-1's question $a no longer waits here: ABC-1 was handed over to another machine, so this machine leaves it alone until it is picked up here again with task pickup"
  case $OUT in *'Nothing was sent or merged.') ;; *) fail "did not say nothing was sent: $OUT" ;; esac
  [ "$(tabs_opened)" = 0 ] && [ "$(hc_runs)" = 0 ] && [ -z "$(hc_typed)" ] ||
    fail "task answer opened, started or typed something: $(hc_calls) $(cat "$TMP/herdr-calls.log")"
  [ ! -e "$ASKS_HOME" ] || fail "a refused answer left a file: $(asks_files)"
}

# A card another machine has taken since, as with task pickup --take, waits
# there, not here: task answer asks Linear who holds it, records it as
# handed over here, naming its task and the commit origin lacks, and stops,
# with nothing sent to its agent and nothing merged on GitHub, its task left
# as it was. A second answer finds it handed over, as one handed over from
# here.
case_answer_stops_at_a_card_another_machine_took() {
  asks_demo
  merge_task api
  choice_waits
  merge_waits
  echo export > "$T/abc-3-x/api/orders.csv"
  git -C "$T/abc-3-x/api" add orders.csv
  git -C "$T/abc-3-x/api" -c user.name=t -c user.email=t@t commit -q -m 'add orders.csv'
  core_terminals abc-2-fix-it:t2
  hc_term t2 idle
  taken_by_b ABC-2 ABC-3
  local merge choice
  merge=$(row_id ABC-3) choice=$(row_id ABC-2)
  rm -f "$TMP/gh-calls.log"
  herdr_forget
  answer demo ABC-3 "$merge" merge
  refused_with 'a merge' "ABC-3's question $merge no longer waits here: $(taken_says ABC-3) Nothing was sent or merged."
  [ "$(gh_count)" = 0 ] || fail "asked GitHub about a card mac-b took: $(gh_calls)"
  taken_recorded ABC-3 "$(taken_left "$T/abc-3-x")"
  [ -f "$T/abc-3-x/api/orders.csv" ] && git -C "$HOME/Dev/api" show-ref --verify --quiet refs/heads/feat/abc-3-x ||
    fail "did not leave the task as it was"
  answer demo ABC-2 "$choice" 'keep both exports'
  refused_with 'a choice' "ABC-2's question $choice no longer waits here: $(taken_says ABC-2) Nothing was sent or merged."
  taken_recorded ABC-2
  [ -z "$(hc_typed)" ] && [ "$(hc_runs)" = 0 ] || fail "typed into a terminal or started one: $(hc_calls)"
  answer demo ABC-3 "$merge" merge
  refused_with 'a second answer' "ABC-3's question $merge no longer waits here: ABC-3 was handed over to another machine"
}

# A parked card, whose question waits with no agent running and whose
# session can be continued, is resumed with the answer, as `task resume
# --no-focus` resumes one. With its tab closed, the app opens the tab again
# without showing it, running `task resume --in-tab` with the answer as its
# message, which continues the card's session by its ID with the answer, as
# if typed in the tab. The command waits for claude to start, and exits zero
# once the new terminal says the agent is working, or, for an agent that
# reports no status, once the card's turn file says go, written from that
# terminal since the resume began. With only its own shell
# in its tab, that shell is given the command, and no tab is opened. Nothing
# is recorded: the agent records the answer. One that does not start within
# a minute is said, and the command exits non-zero. Before this change the
# answer was refused, since no agent was running.
case_answer_resumes_a_parked_card() {
  asks_demo
  approval_waits
  choice_waits
  sessions_kept
  local a c want dash=$'- approve\n- and split the last slice'
  a=$(row_id ABC-1) c=$(row_id ABC-2)
  # ABC-1's tab is closed. The app opens the tab in t9, whose agent is
  # working once claude has started, after the second look.
  hc_term t9 none '' shell
  hc_after t9 started working
  stand_in "$TMP/bin/sleep" <<EOF
#!/usr/bin/env bash
echo "\$*" >> "$TMP/sleep-calls.log"
[ "\$(grep -c '' "$TMP/sleep-calls.log")" != 2 ] || mv "$TMP/hc-get-t9.after-started.json" "$TMP/hc-get-t9.json"
EOF
  rm -f "$TMP/sleep-calls.log"
  herdr_forget
  answer demo ABC-1 "$a" approve
  [ "$CODE" = 0 ] || fail "answering a parked card exited $CODE: $OUT"
  [ "$(tabs_opened)" = 1 ] || fail "did not open one tab: $(cat "$TMP/herdr-calls.log")"
  want=$(jq -cn --arg f "$(cd -P "$P/demo" && pwd)" --arg e "$REPO/cli/ocnus" \
    '["ABC-1", $f, [$e, "task", "resume", "demo", "ABC-1", "--in-tab", "--"], "approve", false]')
  [ "$(tab_opened | jq -c '[.name, .folder, .argv, .task, .focus]' 2>&1)" = "$want" ] ||
    fail "did not open ABC-1's write-up tab, behind what Herdr shows, resuming it with the answer: $(tab_opened)"
  ! grep -q 'space\.select' "$TMP/herdr-calls.log" || fail "showed the space: $(cat "$TMP/herdr-calls.log")"
  [ "$(sleeps)" = '1 1' ] || fail "did not wait for the resumed agent to start: $(sleeps)"
  case $OUT in
    *"ABC-1's agent was not running, so its write-up session was resumed with the answer, in its tab ABC-1, in the space for 'demo', and the agent took it: approve"*) ;;
    *) fail "did not say it resumed the card with the answer: $OUT" ;;
  esac
  [ -z "$(hc_typed)" ] || fail "typed into a terminal: $(hc_typed)"
  # In the tab, that continues ABC-1's write-up session by its ID, with the
  # answer as its message.
  (cd "$TMP" && "$E" task resume demo ABC-1 --in-tab -- approve) || fail "the tab's command exited non-zero"
  case $(tail -n 1 "$TMP/claude-calls.log" 2>/dev/null) in
    *" --resume=$PARKED_WRITE -- approve") ;;
    *) fail "the tab did not continue ABC-1's session with the answer: $(cat "$TMP/claude-calls.log" 2>&1)" ;;
  esac

  # ABC-2's tab holds only its own shell: the command goes to that shell.
  core_terminals abc-2-fix-it:t2
  hc_term t2 none '' shell
  hc_after t2 send working
  rm -f "$TMP/sleep-calls.log"
  herdr_forget
  answer demo ABC-2 "$c" "keep main's"
  [ "$CODE" = 0 ] || fail "answering a parked card whose tab holds its shell exited $CODE: $OUT"
  [ "$(hc_sends)" = "t2 '$REPO/cli/ocnus' task resume 'demo' ABC-2 --in-tab -- 'keep main'\\''s'" ] ||
    fail "did not give the tab's shell the command that resumes ABC-2 with the answer: $(hc_calls)"
  [ "$(tabs_opened)" = 0 ] && [ "$(hc_runs)" = 0 ] || fail "opened a tab or started a terminal: $(hc_calls)"
  case $OUT in
    *"ABC-2's agent was not running, so its build session was resumed with the answer, in its tab abc-2-fix-it, in t2, where only its shell was running, and the agent took it: keep main's"*) ;;
    *) fail "did not say it resumed the card in its tab's shell: $OUT" ;;
  esac
  (cd "$TMP" && "$E" task resume demo ABC-2 --in-tab -- "keep main's") || fail "the shell's command exited non-zero"
  case $(tail -n 1 "$TMP/claude-calls.log" 2>/dev/null) in
    *" --resume=$PARKED_BUILD -- keep main's") ;;
    *) fail "the shell did not continue ABC-2's build session with the answer: $(cat "$TMP/claude-calls.log" 2>&1)" ;;
  esac
  [ "$(store_q 'select count(*) from handoffs')" = 2 ] || fail "task answer recorded a row: $(store_q 'select step, status from handoffs')"
  [ ! -e "$ASKS_HOME" ] || fail "an answer left a file behind: $(asks_files)"
  # The resumed agent reports no status, but takes the answer, as its turn
  # hooks say: that is the answer taken, without the minute's wait.
  hc_term t2 none '' shell
  hc_after t2 send none '' claude:ABC-2:build
  mkdir -p "$HOME/.config/ocnus/turns/demo"
  printf '%s' "$(turn_file demo ABC-2 build)" > "$TMP/hc-send-turn-t2"
  rm -f "$TMP/sleep-calls.log"
  herdr_forget
  answer demo ABC-2 "$c" "keep main's"
  [ "$CODE" = 0 ] || fail "answering a parked card whose resumed agent reports no status exited $CODE: $OUT"
  case $OUT in *"and the agent took it: keep main's"*) ;; *) fail "did not say the resumed agent took it: $OUT" ;; esac
  rm -f "$TMP/hc-send-turn-t2"
  [ ! -e "$ASKS_HOME" ] || fail "an answer left a file behind: $(asks_files)"

  # An answer that starts with -, as one written as a list does, is still
  # the answer: it comes after the -- that ends the options of the tab's
  # command, and in the tab, claude is given it after -- too.
  rm -f "$TMP/sleep-calls.log" "$TMP/hc-ls.json"
  herdr_forget
  hc_term t9 none '' shell
  hc_after t9 started working
  answer demo ABC-1 "$a" "$dash"
  [ "$CODE" = 0 ] || fail "answering a parked card with an answer that starts with - exited $CODE: $OUT"
  [ "$(tab_opened | jq -c '[.argv[-1], .task]' 2>&1)" = "$(jq -cn --arg d "$dash" '["--", $d]')" ] ||
    fail "did not give the tab the answer after --: $(tab_opened)"
  (cd "$TMP" && "$E" task resume demo ABC-1 --in-tab -- "$dash") || fail "the tab's command took the answer for an option"
  # claude-calls.log holds a call a line, and the answer is two lines.
  case $(tail -n 2 "$TMP/claude-calls.log" 2>/dev/null) in
    *" --resume=$PARKED_WRITE -- $dash") ;;
    *) fail "the tab did not continue ABC-1's session with the answer after --: $(cat "$TMP/claude-calls.log" 2>&1)" ;;
  esac

  # A resumed agent that has not started within a minute.
  stub_short_sleep
  rm -f "$TMP/sleep-calls.log" "$TMP/hc-ls.json"
  hc_term t9 none '' shell
  answer demo ABC-1 "$a" approve
  refused_with 'a resumed agent that does not start' "ABC-1's agent was not running, so its write-up session was resumed with the answer, in its tab ABC-1, in the space for 'demo', but the agent has not started on it after 60 seconds"
  [ "$(grep -c '' "$TMP/sleep-calls.log")" = 60 ] || fail "did not wait a minute for the agent to start: $(sleeps)"
}

# A parked card's question has the dismiss row too, and answering with it
# resumes the card's session with it as its message, as any other option
# does, so that the agent takes it as if typed in its tab. Before this
# change Needs you's last row resumed the card with no message and answered
# nothing.
case_answer_resumes_a_parked_card_with_the_dismiss_row() {
  asks_demo
  choice_waits
  sessions_kept
  local c d
  c=$(row_id ABC-2)
  # ABC-2's tab holds only its own shell: the command goes to that shell.
  core_terminals abc-2-fix-it:t2
  hc_term t2 none '' shell
  asks_json
  [ "$(ask_of ABC-2 '[.parked, .dismiss]')" = "[true,\"$(ask_dismiss)\"]" ] ||
    fail "ABC-2's question is not parked with the dismiss row: $(ask_of ABC-2 .)"
  d=$(printf '%s' "$ASKS" | jq -r '.questions[] | select(.card == "ABC-2") | .dismiss')
  hc_after t2 send working
  herdr_forget
  answer demo ABC-2 "$c" "$d"
  [ "$CODE" = 0 ] || fail "answering a parked card with the dismiss row exited $CODE: $OUT"
  [ "$(hc_sends)" = "t2 '$REPO/cli/ocnus' task resume 'demo' ABC-2 --in-tab -- '$d'" ] ||
    fail "did not give the tab's shell the command that resumes ABC-2 with the dismiss row: $(hc_calls)"
  case $OUT in
    *"ABC-2's agent was not running, so its build session was resumed with the answer, in its tab abc-2-fix-it, in t2, where only its shell was running, and the agent took it: $d"*) ;;
    *) fail "did not say it resumed the card with the dismiss row: $OUT" ;;
  esac
  (cd "$TMP" && "$E" task resume demo ABC-2 --in-tab -- "$d") || fail "the shell's command exited non-zero"
  case $(tail -n 1 "$TMP/claude-calls.log" 2>/dev/null) in
    *" --resume=$PARKED_BUILD -- $d") ;;
    *) fail "the shell did not continue ABC-2's build session with the dismiss row: $(cat "$TMP/claude-calls.log" 2>&1)" ;;
  esac
  [ "$(store_q 'select count(*) from handoffs')" = 1 ] || fail "task answer recorded a row: $(store_q 'select step, status from handoffs')"
}

# While a `task close` waits to put a card's session away, as the one `task
# handoff` starts once its agent asks, an answer neither types into its tab
# nor resumes it: it waits for the close to end, saying so, then resumes the
# card the close parked, as it resumes any parked card. A close that has not
# ended after 30 seconds has the answer refused, saying why, with nothing
# opened, started or typed, so that the wait and the resumed agent's minute
# after it fit in the 2 minutes Herdr's Needs you gives the command. Before this change the answer went to the agent
# as the close sent it /exit, or resumed it in a tab the close then closed.
case_answer_waits_for_a_close_that_puts_the_session_away() {
  asks_demo
  approval_waits
  sessions_kept
  local a
  a=$(row_id ABC-1)
  # ABC-1's tab is closed, but the close that parks it for its question
  # still waits. It ends at the first look, and the app opens the tab in t9,
  # whose agent is working once claude has started, at the second.
  close_waits ABC-1 '' "$a"
  hc_term t9 none '' shell
  hc_after t9 started working
  stand_in "$TMP/bin/sleep" <<EOF
#!/usr/bin/env bash
echo "\$*" >> "$TMP/sleep-calls.log"
case \$(grep -c '' "$TMP/sleep-calls.log") in
  1)
    PATH=/usr/bin:/bin jq -c '.terminals |= map(select(.name != "$(close_name ABC-1 '' "$a")"))' "$TMP/hc-ls.json" > "$TMP/hc-ls.next"
    mv "$TMP/hc-ls.next" "$TMP/hc-ls.json"
    rm -f "$TMP/hc-get-$(close_name ABC-1 '' "$a").json" "$TMP/hc-live-$(close_name ABC-1 '' "$a")" ;;
  2) mv "$TMP/hc-get-t9.after-started.json" "$TMP/hc-get-t9.json" ;;
esac
EOF
  rm -f "$TMP/sleep-calls.log"
  herdr_forget
  answer demo ABC-1 "$a" approve
  [ "$CODE" = 0 ] || fail "answering a card whose session was being put away exited $CODE: $OUT"
  [ "$(sleeps)" = '1 1' ] || fail "did not wait for the close to end, then for the resumed agent: $(sleeps)"
  [ "$(tabs_opened)" = 1 ] || fail "did not open one tab once the close ended: $(cat "$TMP/herdr-calls.log")"
  [ -z "$(hc_typed)" ] || fail "typed into a terminal: $(hc_typed)"
  case $OUT in
    *"ABC-1's session is being put away: waiting up to 30 seconds for that to end"*"ABC-1's agent was not running, so its write-up session was resumed with the answer"*"and the agent took it: approve"*) ;;
    *) fail "did not say it waited for the close, then resumed the card with the answer: $OUT" ;;
  esac
  # A close that does not end: the card list's Close, here.
  stub_sleep
  close_waits ABC-1
  rm -f "$TMP/sleep-calls.log"
  herdr_forget
  answer demo ABC-1 "$a" approve
  refused_with 'a close that does not end' "ABC-1's write-up session is being put away: a task close waits in herdr-core for its agent's turn to end, and its tab may close yet. Try again once it has ended. It has not ended after 30 seconds, so nothing was sent."
  [ "$(grep -c '' "$TMP/sleep-calls.log")" = 30 ] || fail "did not wait 30 seconds for the close: $(grep -c '' "$TMP/sleep-calls.log") sleeps"
  [ "$(tabs_opened)" = 0 ] && [ "$(hc_runs)" = 0 ] && [ -z "$(hc_typed)" ] ||
    fail "opened, started or typed something while the close waited: $(hc_calls) $(cat "$TMP/herdr-calls.log")"
}

# A card whose Claude Code agent is idle in its tab but reports no status to
# Herdr, as LAB-467's did once its session was resumed there with no prompt,
# is answered as one whose agent reports idle: its claude carries the card's
# turn hooks for its phase, and its turn file says start, or stop, written
# from that terminal since the card's latest hand-off. `task asks --json`
# lists the question with its agent running and its options, as Needs you
# reads it to offer them, and `task answer` with one of them, as Needs you
# sends it, types it into that terminal, in the task's tab for a build
# agent and in the write-up tab for a write-up agent. It counts as taken once
# hc says the agent is working, or, while hc still reports nothing, once the
# turn file says go, written from that terminal since the answer was sent.
# Before this change each answer was refused: what the agent was doing was
# not known.
case_answer_reaches_an_idle_agent_that_reports_no_status() {
  asks_demo
  approval_waits
  choice_waits
  core_terminals ABC-1:t1 abc-2-fix-it:t2
  hc_term t1 none '' claude:ABC-1:write-up
  hc_term t2 none '' claude:ABC-2:build
  turn_at ABC-1 write-up stop t1
  turn_at ABC-2 build start t2
  local a c approve
  a=$(row_id ABC-1) c=$(row_id ABC-2)
  asks_json
  [ "$(ask_of ABC-2 '[.running, .parked, .options]')" = "[true,false,[\"keep both exports\",\"keep main's\",\"stop here\"]]" ] ||
    fail "the list does not offer the options of a question whose agent runs: $ASKS"
  approve=$(ask_of ABC-1 '.options[0]')
  [ "$(ask_of ABC-1 '[.running, .parked]')" = '[true,false]' ] && [ -n "$approve" ] ||
    fail "the list does not offer the approval of a card whose agent runs: $ASKS"
  hc_after t2 send working
  answer demo ABC-2 "$c" 'keep both exports'
  [ "$CODE" = 0 ] || fail "answering a build agent that reports no status exited $CODE: $OUT"
  [ "$(hc_sends)" = 't2 keep both exports' ] || fail "the option was not sent once to t2: $(hc_calls)"
  case $OUT in *"ABC-2's agent, in t2, took the answer: keep both exports"*) ;; *) fail "did not say the agent took it: $OUT" ;; esac
  # hc still reports nothing once the agent has taken it: its turn hooks say so.
  printf '%s' "$(turn_file demo ABC-1 write-up)" > "$TMP/hc-send-turn-t1"
  answer demo ABC-1 "$a" "$approve"
  [ "$CODE" = 0 ] || fail "answering a write-up agent that reports no status exited $CODE: $OUT"
  [ "$(hc_sends | tail -n 1)" = "t1 $approve" ] || fail "the approval was not sent to t1: $(hc_calls)"
  [ "$(hc_sends | grep -c .)" = 2 ] || fail "expected two sends in all: $(hc_sends)"
  case $OUT in *"ABC-1's agent, in t1, took the answer: $approve"*) ;; *) fail "did not say the agent took it: $OUT" ;; esac
  [ "$(store_q 'select count(*) from handoffs')" = 2 ] || fail "task answer recorded a row: $(store_q 'select step, status from handoffs')"
}

# A program in the card's tab that reports no status and is not the card's
# own agent at rest gets no answer: `task answer` refuses it, saying what it
# is doing is not known, and types nothing. That is a program whose
# arguments lack the card's turn hooks, as an editor or a command the human
# runs in the tab, whatever the turn file says; a claude given another
# card's turn hooks, or those of the card's other phase; and the card's own
# claude whose turn file says go, as in a turn, says start or stop from
# another terminal, or from before the card's latest hand-off, or is not
# there.
case_answer_leaves_alone_what_is_not_the_cards_resting_agent() {
  asks_demo
  choice_waits
  store_q "update handoffs set at = strftime('%Y-%m-%dT%H:%M:%SZ', 'now', '-300 seconds') where card = 'ABC-2';" >/dev/null
  core_terminals abc-2-fix-it:t2
  local c what
  c=$(row_id ABC-2)
  for what in 'a program without the hooks' "another card's hooks" "the other phase's hooks" 'a turn going on' \
      "another terminal's start" 'a start before the hand-off' 'a stop before the hand-off' 'no turn file'; do
    rm -rf "$HOME/.config/ocnus/turns"
    hc_term t2 none '' claude:ABC-2:build
    case $what in
      'a program without the hooks') hc_term t2 none '' agent && turn_at ABC-2 build stop t2 ;;
      "another card's hooks") hc_term t2 none '' claude:ABC-9:build && turn_at ABC-2 build start t2 && turn_at ABC-9 build start t2 ;;
      "the other phase's hooks")
        hc_term t2 none '' claude:ABC-2:write-up && turn_at ABC-2 build start t2 && turn_at ABC-2 write-up start t2
        ;;
      'a turn going on') turn_at ABC-2 build go t2 ;;
      "another terminal's start") turn_at ABC-2 build start t3 ;;
      'a start before the hand-off') turn_at ABC-2 build start t2 400 ;;
      'a stop before the hand-off') turn_at ABC-2 build stop t2 400 ;;
    esac
    : > "$TMP/hc-calls.log"
    answer demo ABC-2 "$c" 'stop here'
    refused_with "$what" "what ABC-2's agent is doing is not known"
    [ -z "$(hc_typed)" ] || fail "typed into a terminal ($what): $(hc_typed)"
  done
}

# An answer goes to a running agent, or resumes a parked card. With the tab
# closed, or its own shell in the foreground, a card that cannot be resumed,
# as with no session recorded, is refused, saying why, with nothing opened,
# started or typed, and the list marks its question as one whose agent is
# not running. So is an answer for an agent at a prompt, with an error, or
# whose state is not known. The command exits non-zero when hc refuses the
# send, and when the agent does not start on what it was sent.
case_answer_needs_a_running_agent_or_a_parked_card() {
  asks_demo
  approval_waits
  choice_waits
  local a c out
  a=$(row_id ABC-1) c=$(row_id ABC-2)
  # No tab is open, and no session is recorded.
  herdr_forget
  answer demo ABC-1 "$a" approve
  refused_with 'a closed tab' "ABC-1's agent is not running"
  case $OUT in
    *'ABC-1 has no write-up session recorded, so there is no session to continue'*'Nothing was sent.') ;;
    *) fail "did not say why it could not be resumed, and that nothing was sent: $OUT" ;;
  esac
  [ "$(tabs_opened)" = 0 ] && [ "$(hc_runs)" = 0 ] || fail "opened a tab or started a terminal: $(hc_calls) $(cat "$TMP/herdr-calls.log")"
  # The tab holds its own shell alone: the agent has exited.
  core_terminals ABC-1:t1 abc-2-fix-it:t2
  hc_term t1 none '' shell
  hc_term t2 idle
  answer demo ABC-1 "$a" approve
  refused_with "the tab's own shell" "ABC-1's agent is not running"
  [ -z "$(hc_typed)" ] || fail "typed into the tab's shell: $(hc_typed)"
  asks_json
  [ "$(ask_of ABC-1 '[.running, .parked]')" = '[false,false]' ] && [ "$(ask_of ABC-2 '[.running, .parked]')" = '[true,false]' ] ||
    fail "the list does not mark the question whose agent is not running: $ASKS"
  out=$("$E" task asks demo 2>&1)
  grep -Eq "^ABC-1  approval  $a  asked .* ago, agent not running\$" <<<"$out" || fail "the list's text does not mark it: $out"
  grep -Eq "^ABC-2  choice  $c  asked .* ago\$" <<<"$out" || fail "the list's text marks a running agent: $out"
  # At a prompt, with an error, and running a program that reports nothing.
  hc_term t2 blocked permission
  answer demo ABC-2 "$c" 'stop here'
  refused_with 'an agent at a prompt' "ABC-2's agent waits on a prompt in its tab"
  hc_term t2 error
  answer demo ABC-2 "$c" 'stop here'
  refused_with 'an agent with an error' "ABC-2's agent hit an error in its tab"
  hc_term t2 none '' agent
  answer demo ABC-2 "$c" 'stop here'
  refused_with 'an agent whose state is not known' "what ABC-2's agent is doing is not known"
  refused_with 'an agent whose state is not known' \
    "its tab abc-2-fix-it runs a program that reports no status, or hc cannot answer for it. Nothing was sent. Type the answer in that tab yourself, or end what runs there and run this again, which then resumes the card with the answer."
  [ -z "$(hc_typed)" ] || fail "typed into a terminal that could not take the answer: $(hc_typed)"
  # hc refuses the send.
  hc_term t2 idle
  : > "$TMP/hc-send-fails"
  answer demo ABC-2 "$c" 'stop here'
  refused_with 'hc refusing the send' "hc did not send the answer to ABC-2's agent in t2"
  rm -f "$TMP/hc-send-fails"
  # The agent does not start on what it was sent.
  rm -f "$TMP/sleep-calls.log"
  answer demo ABC-2 "$c" 'stop here'
  refused_with 'an agent that does not start' "the agent has not started on it after 15 seconds"
  [ "$(grep -c '' "$TMP/sleep-calls.log")" = 15 ] || fail "did not wait 15 seconds for the agent to start: $(sleeps)"
  [ ! -e "$ASKS_HOME" ] || fail "a refused answer left a file: $(asks_files)"
  [ "$(store_q 'select count(*) from handoffs')" = 2 ] || fail "a refused answer changed the store"
}

# A permission prompt that no longer waits gets nothing. One whose terminal
# is no longer at a prompt, as when it was answered in the tab, is refused.
# An option its hook does not take is withdrawn, so that nothing is allowed
# or refused later, and the command exits non-zero. A second answer beside
# one being taken is refused, as is an id of another card.
case_answer_refuses_a_prompt_that_no_longer_waits() {
  asks_demo
  core_terminals abc-4-x:t4
  hc_term t4 blocked permission
  hold_start ABC-4 t4 "$(permission_input 'npm test' "$SUGGESTIONS")"
  local id=$HOOK_ID pid=$HOOK_PID
  [ -n "$id" ] || { hold_stop "$pid"; return; }
  # The hook is held still, as one between two looks: it takes nothing.
  kill -STOP "$pid"
  # Answered in the tab meanwhile: the terminal is no longer at a prompt.
  hc_term t4 working
  answer demo ABC-4 "$id" allow
  refused_with 'a prompt answered in the tab' 'is no longer at a prompt, so it was answered in the tab. Nothing was sent.'
  [ "$(asks_files)" = "./demo/ABC-4/$id.json" ] || fail "an answer to a prompt that is gone left an option: $(asks_files)"
  # Still at a prompt, but the hook does not take the option.
  hc_term t4 blocked permission
  answer demo ABC-4 "$id" 'allow from now on'
  refused_with 'a hook that does not take the option' 'did not take the answer within 15 seconds, so the answer was withdrawn: nothing was allowed or refused.'
  [ "$(asks_files)" = "./demo/ABC-4/$id.json" ] || fail "the option was not withdrawn: $(asks_files)"
  # An answer is there already.
  echo refuse > "$ASKS_HOME/demo/ABC-4/$id.answer"
  answer demo ABC-4 "$id" allow
  refused_with 'a second answer' 'has an answer already'
  [ "$(cat "$ASKS_HOME/demo/ABC-4/$id.answer")" = refuse ] || fail "the second answer replaced the first: $(cat "$ASKS_HOME/demo/ABC-4/$id.answer")"
  rm -f "$ASKS_HOME/demo/ABC-4/$id.answer"
  # The id is the prompt of another card.
  answer demo ABC-5 "$id" allow
  refused_with "another card's prompt" "ABC-5 has no permission prompt $id waiting"
  # The hook goes on, having decided nothing, and ends once the prompt has
  # gone from its terminal. An answer after that finds no prompt.
  kill -CONT "$pid"
  hc_term t4 working
  HOOK_PID=$pid HOOK_T=t4
  hold_ends 'a prompt answered in the tab'
  [ -z "$HOOK_OUT" ] || fail "the hook decided, though every answer was refused or withdrawn: $HOOK_OUT"
  answer demo ABC-4 "$id" allow
  refused_with 'a prompt that is gone' "ABC-4 has no permission prompt $id waiting"
  [ -z "$(hc_typed)" ] || fail "typed into a terminal: $(hc_typed)"
  [ ! -e "$ASKS_HOME" ] || fail "a file is left behind: $(asks_files)"
}

# --- only the human answers --------------------------------------------------

# Run from inside the session of an agent ocnus started, with the variables
# such a session has, `task answer` sends nothing, merges nothing and leaves
# no option for a hook, whatever the kind, and says so. `task asks` still
# lists there. A session of the human's own is not an agent's.
case_answer_refuses_inside_an_agents_session() {
  asks_demo
  merge_task api
  approval_waits
  merge_waits
  core_terminals ABC-1:t1 abc-3-x:t3 abc-4-x:t4
  hc_term t1 done
  hc_term t3 done
  hc_term t4 blocked permission
  gh_answers api "$(pr_merge_state "$(pr_answer OPEN "$API_PR" 600)" CLEAN aaa111)"
  hold_start ABC-4 t4 "$(permission_input 'npm test')"
  local a m p=$HOOK_ID session out said='only the human answers a question. Nothing was sent and nothing was merged.'
  [ -n "$p" ] || { hold_stop "$HOOK_PID"; return; }
  a=$(row_id ABC-1) m=$(row_id ABC-3)
  for session in 'CLAUDE_CODE_AGENT=ocnus-write-up' 'CLAUDE_CODE_AGENT=ocnus-build OCNUS_SPACE=demo OCNUS_CARD=ABC-9' \
    'OCNUS_SPACE=demo OCNUS_CARD=ABC-1' 'OCNUS_CARD=ABC-3'; do
    # shellcheck disable=SC2086
    {
      CODE=0; OUT=$(env $session "$E" task answer demo ABC-1 "$a" approve 2>&1) || CODE=$?
      refused_with "an approval, with $session" "$said"
      CODE=0; OUT=$(env $session "$E" task answer demo ABC-1 "$a" change the plan, please 2>&1) || CODE=$?
      refused_with "words, with $session" "$said"
      CODE=0; OUT=$(env $session "$E" task answer demo ABC-3 "$m" merge 2>&1) || CODE=$?
      refused_with "a merge, with $session" "$said"
      CODE=0; OUT=$(env $session "$E" task answer demo ABC-4 "$p" allow 2>&1) || CODE=$?
      refused_with "a permission prompt, with $session" "$said"
      out=$(env $session "$E" task asks demo --json 2>&1) || fail "task asks exited non-zero with $session: $out"
    }
    [ "$(printf '%s' "$out" | jq -c '[.questions[].kind] | sort')" = '["approval","merge","permission"]' ] ||
      fail "task asks does not list with $session: $out"
  done
  [ -z "$(hc_typed)" ] || fail "typed into a terminal from an agent's session: $(hc_typed)"
  [ "$(gh_count)" = 0 ] || fail "asked GitHub from an agent's session: $(gh_calls)"
  [ "$(asks_files)" = "./demo/ABC-4/$p.json" ] || fail "left an option from an agent's session: $(asks_files)"
  [ ! -s "$TMP/hook-out-t4" ] || fail "the hook decided from an agent's session: $(cat "$TMP/hook-out-t4")"
  [ "$(store_q 'select count(*) from handoffs')" = 2 ] || fail "an agent's session changed the store"
  # The human's own Claude Code session, with a profile of their own, answers.
  hc_after t1 send working
  CODE=0
  OUT=$(env CLAUDECODE=1 CLAUDE_CODE_AGENT=my-own "$E" task answer demo ABC-1 "$a" approve 2>&1) || CODE=$?
  [ "$CODE" = 0 ] || fail "the human's own session could not answer: $OUT"
  [ "$(hc_sends)" = 't1 approve' ] || fail "the human's own answer was not sent: $(hc_sends)"
  hold_stop "$HOOK_PID"
}

# --- what the list reads from the watch, and the hook an agent starts with ----

# ocnus's watch on the merges keeps the pull requests it saw for a card
# that waits on its merge, and the list gives the ones still open, one in
# conflict among them, in place of every link in the question's text. The
# file goes once the card no longer waits.
case_asks_lists_the_open_pull_requests_the_watch_saw() {
  asks_demo
  merge_task api web
  merge_waits
  local out f=$HOME/.config/ocnus/merges/demo/ABC-3.pulls
  # Before the watch's first pass: the links in the question's own text.
  asks_json
  [ "$(ask_of ABC-3 .pulls)" = "[\"$API_PR\",\"$WEB_PR\"]" ] || fail "the links are not the text's before a pass: $ASKS"
  gh_answers api "$(pr_answer OPEN "$API_PR" 600 CONFLICTING)"
  gh_answers web "$(pr_answer MERGED "$WEB_PR" 600)"
  out=$(HC_TERMINAL_ID=t9 "$E" task merges --once 2>&1) || fail "the watch's pass exited non-zero: $out"
  [ "$(cat "$f" 2>&1)" = "conflict $API_PR
merged $WEB_PR" ] || fail "the pass did not keep the pull requests it saw: $(cat "$f" 2>&1)"
  asks_json
  [ "$(ask_of ABC-3 .pulls)" = "[\"$API_PR\"]" ] || fail "the list does not give the open pull request alone: $ASKS"
  out=$("$E" task asks demo 2>&1) || fail "task asks exited non-zero: $out"
  grep -qxF "    pull requests: $API_PR" <<<"$out" || fail "the list's text does not give the open pull request alone: $out"
  # A pass that cannot ask GitHub leaves the file as it was.
  gh_reset
  gh_fails_at api 1
  gh_fails_at web 1
  out=$(HC_TERMINAL_ID=t9 "$E" task merges --once 2>&1) || fail "the watch's pass exited non-zero with GitHub out of reach: $out"
  [ "$(cat "$f" 2>&1)" = "conflict $API_PR
merged $WEB_PR" ] || fail "a pass that could not ask GitHub changed the file: $(cat "$f" 2>&1)"
  # The card no longer waits: the next pass removes the file.
  hand ABC-3 'step: pr
status: answered
answer: stop here'
  out=$(HC_TERMINAL_ID=t9 "$E" task merges --once 2>&1) || fail "the watch's pass exited non-zero with no card waiting: $out"
  [ ! -e "$HOME/.config/ocnus/merges" ] || fail "the pull requests' file was not removed: $(find "$HOME/.config/ocnus/merges")"
}

# ocnus's watch keeps, beside the pull requests it saw, those whose checks
# still run or have failed, and the list marks each of the merge's pull
# requests so: in its text, after its link, and in the JSON's checks, from
# each such link to running or failed, which is {} with none. pulls stays the
# list of links. Before this change, the list said nothing of the checks.
case_asks_gives_each_pull_request_its_checks() {
  asks_demo
  merge_task api web
  merge_waits
  local out
  # Before the watch's first pass, and with no checks running or failed.
  asks_json
  [ "$(ask_of ABC-3 .checks)" = '{}' ] || fail "a merge with no checks seen has checks: $ASKS"
  merges_pulls_file demo ABC-3 "open $API_PR" "open $WEB_PR"
  asks_json
  [ "$(ask_of ABC-3 .checks)" = '{}' ] || fail "a merge whose checks neither run nor failed has checks: $ASKS"
  printf 'failed %s\nrunning %s\n' "$API_PR" "$WEB_PR" > "$HOME/.config/ocnus/merges/demo/ABC-3.checks"
  asks_json
  [ "$(ask_of ABC-3 .checks)" = "{\"$API_PR\":\"failed\",\"$WEB_PR\":\"running\"}" ] ||
    fail "the JSON does not give each pull request's checks: $ASKS"
  [ "$(ask_of ABC-3 .pulls)" = "[\"$API_PR\",\"$WEB_PR\"]" ] || fail "pulls is not the list of links: $ASKS"
  out=$("$E" task asks demo 2>&1) || fail "task asks exited non-zero: $out"
  grep -qxF "    pull requests: $API_PR (a check failed) $WEB_PR (checks running)" <<<"$out" ||
    fail "the list's text does not mark each pull request's checks: $out"
  # A pull request no longer open is not marked.
  merges_pulls_file demo ABC-3 "open $API_PR" "merged $WEB_PR"
  asks_json
  [ "$(ask_of ABC-3 .checks)" = "{\"$API_PR\":\"failed\"}" ] || fail "a merged pull request has checks: $ASKS"
  out=$("$E" task asks demo 2>&1) || fail "task asks exited non-zero: $out"
  grep -qxF "    pull requests: $API_PR (a check failed)" <<<"$out" ||
    fail "the list's text does not give the open pull request alone, marked: $out"
}

# The question ocnus's watch asks about a card it could not start, as the
# watch records it (chain.sh): ABC-12, which a canceled card blocks, waits on
# the human at start, with the question and its options.
#   watch_asks <card> <minutes ago>
watch_asks() {
  local card=$1 q
  q="ABC-4, which blocks $card, was canceled, so $card cannot start while that relation stays. What should happen to $card?"
  store_q "insert into handoffs (at, space, card, step, status, summary, question, options)
    values (strftime('%Y-%m-%dT%H:%M:%SZ', 'now', '-$2 minutes'), 'demo', '$card', 'start', 'needs-human',
      'ABC-1 has merged, but ocnus''s watch did not start $card: ABC-4, in Canceled, still blocks it. Recorded by ocnus''s watch.',
      '$q', 'remove the relation in Linear, then start $card with: ocnus task start demo $card | cancel $card in Linear');" >/dev/null
  [ "$(store_q "select step || ' ' || status from handoffs where card = '$card' order by id desc limit 1")" = 'start needs-human' ] ||
    fail "could not put the watch's question about $card in the store"
}

# The watch's question has no agent: the card has no task yet. So `task asks`
# lists it as running, whatever tab is open, and `task answer` sends it
# nothing: it records the answer as the card's start answered, an option or
# the human's own words, made one line, which ends the wait. `task asks` no
# longer lists it, and `task log` shows the card answered, with no agent
# state. A second answer is refused, and so is an answer once the card has
# started. Before this change `task answer` refused it, with no agent running.
case_answer_records_an_answer_to_the_watchs_question() {
  asks_demo
  choice_waits
  watch_asks ABC-12 5
  local id out q='ABC-4, which blocks ABC-12, was canceled, so ABC-12 cannot start while that relation stays. What should happen to ABC-12?'
  id=$(row_id ABC-12)
  asks_json
  [ "$(ask_of ABC-12 '[.kind, .id, .text, .options, .running]')" = "$(jq -cn --arg id "$id" --arg q "$q" \
      '["choice", $id, $q, ["remove the relation in Linear, then start ABC-12 with: ocnus task start demo ABC-12", "cancel ABC-12 in Linear"], true]')" ] ||
    fail "the list does not give the watch's question as one that can be answered: $ASKS"
  [ "$(ask_of ABC-2 .running)" = false ] || fail "the list marks ABC-2's agent as running, with no tab open: $ASKS"
  [ "$(ask_of ABC-12 .step)" = '"start"' ] || fail "the list does not give the watch's question the step of its hand-off: $ASKS"
  out=$("$E" task asks demo 2>&1) || fail "task asks exited non-zero: $out"
  grep -Eq "^ABC-12  choice  $id  asked .* ago\$" <<<"$out" || fail "the list's text marks the watch's question as having no agent running: $out"
  answer demo ABC-12 "$id" 'cancel ABC-12 in Linear'
  [ "$CODE" = 0 ] || fail "task answer exited $CODE: $OUT"
  case $OUT in *"Recorded your answer to ABC-12's question: cancel ABC-12 in Linear"*) ;; *) fail "did not say the answer was recorded: $OUT" ;; esac
  case $OUT in *'what it says is yours to do'*) ;; *) fail "did not say the answer is the human's to carry out: $OUT" ;; esac
  [ "$(card_rows ABC-12)" = 'start needs-human '$'\n''start answered ' ] || fail "did not record the answer as start answered: $(card_rows ABC-12)"
  [ "$(store_q "select answer from handoffs where card = 'ABC-12' order by id desc limit 1")" = 'cancel ABC-12 in Linear' ] ||
    fail "did not record the answer given: $(store_q "select * from handoffs where card = 'ABC-12'")"
  [ -z "$(hc_typed)" ] || fail "typed the answer into a terminal: $(hc_typed)"
  [ ! -e "$ASKS_HOME" ] || fail "the answer left a file: $(asks_files)"
  asks_json
  [ -z "$(ask_of ABC-12 .id)" ] || fail "the list still gives the answered question: $ASKS"
  out=$("$E" task log demo --json 2>&1) || fail "task log --json exited non-zero: $out"
  [ "$(printf '%s' "$out" | jq -c '.cards[] | select(.card == "ABC-12") | [.state, .agent]')" = '["answered",null]' ] ||
    fail "task log does not show ABC-12 answered, with no agent state: $out"
  # A second answer to it.
  answer demo ABC-12 "$id" 'cancel ABC-12 in Linear'
  refused_with 'a second answer' "ABC-12's question $id no longer waits"
  [ "$(card_rows ABC-12 | grep -c '')" = 2 ] || fail "a refused answer was recorded: $(card_rows ABC-12)"

  # Asked again, then answered in the human's own words, across two lines.
  watch_asks ABC-12 1
  id=$(row_id ABC-12)
  answer demo ABC-12 "$id" 'I removed it in Linear.
Start it now.'
  [ "$CODE" = 0 ] || fail "task answer exited $CODE for the human's own words: $OUT"
  [ "$(store_q "select answer from handoffs where card = 'ABC-12' order by id desc limit 1")" = 'I removed it in Linear. Start it now.' ] ||
    fail "did not record the human's own words on one line: $(store_q "select answer from handoffs where card = 'ABC-12' order by id desc limit 1")"

  # Asked again, then the card starts before the answer.
  watch_asks ABC-12 1
  id=$(row_id ABC-12)
  store_q "insert into handoffs (at, space, card, step, status, next)
    values (strftime('%Y-%m-%dT%H:%M:%SZ', 'now'), 'demo', 'ABC-12', 'start', 'done', 'build');" >/dev/null
  answer demo ABC-12 "$id" 'cancel ABC-12 in Linear'
  refused_with 'a card started since' "ABC-12's question $id no longer waits"
  [ "$(card_rows ABC-12 | tail -n 1)" = 'start done build' ] || fail "an answer was recorded after the start: $(card_rows ABC-12)"
}

# Every claude that `task new` and `task build` start is given the hook, in
# its one --settings=: a command that runs this copy of ocnus as `task hold`
# for its space and card, for every tool, with a week for Claude Code to let
# it wait. Run as Claude Code runs it, beside a prompt, the command lists
# the prompt and takes its answer.
case_agents_start_with_the_permission_hook() {
  claude_links_made
  asks_demo
  stub claude
  : > "$TMP/herdr-calls.log"
  local settings cmd out
  "$E" task new demo ABC-4 >/dev/null 2>"$TMP/err" || fail "task new exited non-zero: $(cat "$TMP/err")"
  settings=$(sed -n 's/^do tab\.new //p' "$TMP/herdr-calls.log" | tail -n 1 |
    jq -r '[.argv[] | select(startswith("--settings="))] | if length == 1 then .[0] | ltrimstr("--settings=") else empty end')
  [ -n "$settings" ] || fail "task new did not give claude one --settings=: $(cat "$TMP/herdr-calls.log")"
  [ "$(printf '%s' "$settings" | jq -c '.hooks.PermissionRequest | [length, .[0].matcher, (.[0].hooks | length), .[0].hooks[0].type, .[0].hooks[0].timeout]')" = \
    '[1,"*",1,"command",604800]' ] || fail "the hook is not one command for every tool, with a week to wait: $settings"
  cmd=$(printf '%s' "$settings" | jq -r '.hooks.PermissionRequest[0].hooks[0].command')
  [ "$cmd" = "OCNUS_HOME='$HOME/.config/ocnus' '$REPO/cli/ocnus' task hold demo ABC-4" ] || fail "wrong command for the hook: $cmd"
  printf '%s' "$settings" | jq -e 'keys == ["hooks", "statusLine"]' >/dev/null || fail "the settings are not the hook and the statusLine: $settings"
  # The build agent gets the same, for its own card.
  printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$@" > "%s"\n' "$TMP/agent-args" | stand_in "$TMP/bin/claude"
  mkdir -p "$T/abc-5-x/api"
  (cd "$T/abc-5-x/api" && "$E" task build demo abc-5 >/dev/null 2>"$TMP/err") || fail "task build exited non-zero: $(cat "$TMP/err")"
  [ "$(grep -c -e '^--settings=' "$TMP/agent-args")" = 1 ] || fail "task build did not give claude one --settings=: $(cat "$TMP/agent-args")"
  [ "$(sed -n 's/^--settings=//p' "$TMP/agent-args" | jq -r '.hooks.PermissionRequest[0].hooks[0].command')" = \
    "OCNUS_HOME='$HOME/.config/ocnus' '$REPO/cli/ocnus' task hold demo ABC-5" ] || fail "wrong command for the build agent's hook: $(cat "$TMP/agent-args")"

  # As Claude Code runs it: by a shell, in the agent's terminal, the prompt on stdin.
  core_terminals ABC-4:t4
  hc_term t4 blocked permission
  permission_input 'npm test' > "$TMP/hook-in"
  HC_TERMINAL_ID=t4 sh -c "$cmd" < "$TMP/hook-in" > "$TMP/hook-out" 2> "$TMP/hook-err" &
  local pid=$! n=0 id=''
  while [ "$n" -lt 100 ] && [ -z "$id" ]; do
    id=$("$E" task asks demo --json 2>/dev/null | jq -r '.questions[0].id // empty' 2>/dev/null)
    [ -n "$id" ] || real_sleep 0.05
    n=$((n + 1))
  done
  [ -n "$id" ] || { kill "$pid" 2>/dev/null; fail "the hook's command listed no prompt: $(cat "$TMP/hook-err")"; return; }
  answer demo ABC-4 "$id" allow
  [ "$CODE" = 0 ] || fail "the prompt of the hook's command could not be answered: $OUT"
  ended "$pid" || { kill "$pid" 2>/dev/null; fail "the hook's command did not end once answered"; }
  wait "$pid" 2>/dev/null
  [ "$(cat "$TMP/hook-out")" = '{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"allow"}}}' ] ||
    fail "the hook's command did not print the decision: $(cat "$TMP/hook-out") $(cat "$TMP/hook-err")"
}

# --- the Needs you mod --------------------------------------------------------

# A method of the Needs you mod's code, NEEDS_YOU_CODE: from the line that
# starts with $1 after a method's indent to the line that ends it.
needs_you_method() {
  printf '%s\n' "$NEEDS_YOU_CODE" | awk -v m="  $1" 'index($0, m) == 1 { on = 1 } on { print } on && /^  }/{ exit }'
}
# The Needs you mod's code but the method that starts with $1.
needs_you_rest() {
  printf '%s\n' "$NEEDS_YOU_CODE" | awk -v m="  $1" 'index($0, m) == 1 { on = 1 } !on { print } on && /^  }/{ on = 0 }'
}

# The Needs you mod draws what `ocnus task asks <space> --json` lists for the
# space that is showing, and answers with `ocnus task answer`, holding no
# rules about questions, since no test can run a mod's code. Its heading
# counts the questions, and the one thing it orders is the merges, which it
# moves after the rest: nothing else is put out of ocnus's order. A question
# shows its card's title from `task ls <space> --json`, and its kind's word.
# Its buttons answer with a permission prompt's options as asks.sh has them,
# and a merge's with sdlc-pr's change. Open PR opens the pull request and
# runs nothing. An agent's own rows end with the row ocnus gives as dismiss
# (ASK_DISMISS, in asks.sh), which answers with it in answer(), as any row
# does; a question with none, as the watch's, ends with Something else,
# which answers nothing: it sets ocnus.open for the opened agent. The mod
# words no dismiss row of its own. task answer runs only in answer(), with the question's
# card, its id and the option and no fallback, and the mod runs nothing but
# ocnus and readlink. ✓ Sent comes from exit 0 alone, and a refusal shows what
# ocnus said and puts the buttons back. It looks every second, reads every 4
# seconds, at once when Herdr's tabs change and once an answer has ended, and
# not while the window is hidden. It has a line for each thing that stands in
# place of the list, and its sample, which `herdr-app check` draws, has a
# question of each kind and each state of a click, choices with a dismiss
# row and the watch's question with none.
#
# While Herdr's shared value ocnus.open names a card of the space showing, it
# draws that card's opened agent in place of the list, and each entry has
# "Brief me & open →" (OPEN_LINK), which sets ocnus.open as Something else
# does. One
# function, entry(), draws a question in the list and in the opened agent.
# For the open card it reads `task log <space> <card> --json`, and only
# there, every 6 seconds and at once when Herdr's tabs change, from the look
# that stops while the window is hidden. Escape on its root goes back. Its
# sample has an opened agent too.
#
# While the Dashboard shows, which it tells by the folder `space ls --json`
# gives under the key dashboard, it reads `task asks --all --json` and the
# titles from `task ls --all --json`, on the same timers, at once when
# Herdr's tabs in any space change. It draws each space's entries under its
# name, in ordered()'s order, with "Brief me & open →" and Something else as
# in the space, leaves out a space with none, says why for one it could not
# read, answers with the question's own space, and counts every space's
# questions in its heading. Its sample has the Dashboard, with two spaces'
# questions and one that could not be read.
#
# "Brief me & open →" and Something else run open(), which sets ocnus.open
# first and then, only while the Dashboard shows, shows the card's space as
# the Ocnus spaces panel's pick() shows a space, with the commands of the
# mod's own copy of show.js, for the Herdr space at the folder `space ls`
# gave for the space, or once `ocnus space open` has opened it. Nothing else
# sets ocnus.open but going back and Next in the opened agent, and nothing
# else shows a space, so an answer stays on the Dashboard.
#
# For a question whose card is parked, as `task asks --json` gives it,
# open() first runs resume(), which runs `task resume` for the card, in
# resume() alone of the questions' code, one card at a time, with --no-focus on the Dashboard and
# no fallback, and opens the card as open() does for any other only once it
# has exited 0. When it fails, the question shows what ocnus said, as a
# refused answer does, under OPEN_LINK, and nothing opens. The sample has a
# parked question. The only other `task resume` is resumeCard()'s, for a
# parked card of the graph, and the only other read of the log is
# readAgents()'s, for the graph's clicks, which
# case_needs_you_mod_draws_the_graph_when_nothing_waits checks.
case_needs_you_mod_asks_ocnus() {
  local dir=$ROOT/herdr/mods/needs-you f sample body runner rest runs want allow refuse always change cards titled
  f=$dir/main.js
  [ -f "$f" ] || { fail "there is no herdr/mods/needs-you/main.js"; return; }
  jq -e '.place == "none" and .title == "Needs you"' "$dir/mod.json" >/dev/null 2>&1 ||
    fail "herdr/mods/needs-you/mod.json is not titled Needs you and placed by the layouts alone: $(cat "$dir/mod.json" 2>&1)"
  # Its code, without comments or the sample `herdr-app check` draws.
  NEEDS_YOU_CODE=$(awk '/^const SAMPLE = /{ skip = 1 } !skip && !/^ *\/\//{ print } skip && /^};/{ skip = 0 }' "$f")
  for want in '["space", "ls", "--json"]' '["task", "asks", space, "--json"]' '["task", "ls", space, "--json"]' \
    'const LINKED_AT = "/herdr/mods/needs-you";' '${appHome()}/mods/needs-you' 'cx.timer.every(LOOK_MS, ' \
    '`Needs you · ${waiting}`' 'ordered(questions).map((q) => this.entry(' \
    '["task", "asks", "--all", "--json"]' '["task", "ls", "--all", "--json"]' 'folder === this.dashboard' \
    'board.reduce((n, p) => n + (p.questions?.length ?? 0), 0)' \
    '["permission", "Permission"]' '["approval", "Approve?"]' '["choice", "Asking"]' '["merge", "Merge?"]' \
    'q.kind === "merge" ? t.done : t.blocked' \
    'const NOT_A_SPACE = "This space is not an ocnus space.";' \
    'const OLD_CLI = "This ocnus cannot list the questions. Run: ocnus update";' \
    'const NOTHING = "Nothing needs you.";' 'failure(r, "ocnus task asks")' \
    'line(NOT_A_SPACE, ' 'line(OLD_CLI, ' 'line(this.error, ' 'line(NOTHING, '; do
    case $NEEDS_YOU_CODE in *"$want"*) ;; *) fail "main.js does not have: $want" ;; esac
  done
  grep -qE '^const LOOK_MS = 1000;' "$f" || fail "main.js does not look every second"
  grep -qE '^const ASKS_MS = 4000;' "$f" && grep -qE '^const DUE_MS = ASKS_MS - LOOK_MS / 2;' "$f" ||
    fail "main.js does not read the questions every 4 seconds, at the fourth look"
  grep -qE '^const TITLES_MS = 60000;' "$f" || fail "main.js does not read the titles every minute"
  # Which questions wait, and what became of an answer, are ocnus's to say.
  for want in ocnus.db readTextFile writeTextFile watchFolder 'asks/' '"needs-human"' '"answered"' '"merged"' \
    '"task", "hold"' 'hc(' '.sort(' '.reverse(' '.toSorted(' '.toReversed('; do
    case $NEEDS_YOU_CODE in *"$want"*) fail "main.js names $want outside its sample: that is ocnus's to say" ;; esac
  done
  # The log is read for the open card, and for the graph's clicks, never for
  # the questions.
  case $(NEEDS_YOU_CODE=$(needs_you_rest 'readLog(') needs_you_rest 'readAgents(') in
    *'"task", "log"'*) fail "main.js reads the log outside readLog() and readAgents()" ;; esac
  body=$(needs_you_method 'readLog(')
  for want in '["task", "log", open.space, open.card, "--json"]' 'herdrSees(' 'seen === this.logSeen' \
    'Date.now() - this.logAt < LOG_DUE_MS' 'if (this.openKey !== key) return;'; do
    case $body in *"$want"*) ;; *) fail "readLog() does not have: $want" ;; esac
  done
  grep -qE '^const LOG_MS = 6000;' "$f" && grep -qE '^const LOG_DUE_MS = LOG_MS - LOOK_MS / 2;' "$f" ||
    fail "main.js does not read the open card's log every 6 seconds"
  case $(needs_you_method 'lookOpen(') in *'this.readLog(open, cx);'*) ;; *) fail "lookOpen() does not read the log" ;; esac
  # The opened agent is drawn while ocnus.open names a card of the space
  # showing, in place of the list.
  case $(needs_you_method 'openCard(') in *'const o = shared(OPEN);'*'o.space !== this.space'*) ;;
    *) fail "openCard() does not read ocnus.open for a card of the space showing" ;; esac
  case $(needs_you_method 'render(') in *'const open = sample ? null : this.openCard();'*'if (open) return this.root(t, opened(this, this.openedOf(open, '*) ;;
    *) fail "render() does not draw the opened agent in place of the list" ;; esac
  grep -qE '^const OPEN = "ocnus.open";' "$f" || fail "main.js does not name ocnus.open"
  case $(needs_you_method 'root(') in *'.track_focus(this.handle)'*'e.key !== "escape"'*'this.back(cx);'*) ;;
    *) fail "Escape on the mod's root does not go back" ;; esac
  case $NEEDS_YOU_CODE in *'this.handle = cx.focus_handle();'*) ;; *) fail "main.js has no focus handle" ;; esac
  # Most urgent first: the entries are drawn from ordered(), which is the
  # questions that are not merges, in ocnus's order, oldest first, then the
  # merges, in the same order.
  body=$(printf '%s\n' "$NEEDS_YOU_CODE" | awk '/^const ordered = /{ on = 1 } on { print } on && /^\];/{ exit }')
  [ "$body" = 'const ordered = (questions) => [
  ...questions.filter((q) => q.kind !== "merge"),
  ...questions.filter((q) => q.kind === "merge"),
];' ] || fail "ordered() does not keep ocnus's order with the merges moved after the rest: $body"

  # The buttons answer with the options as ocnus gives them.
  allow=$(sed -n "s/^ASK_ALLOW='\([^']*\)'.*/\1/p" "$ROOT/cli/lib/asks.sh")
  refuse=$(sed -n "s/.* ASK_REFUSE='\([^']*\)'.*/\1/p" "$ROOT/cli/lib/asks.sh")
  always=$(sed -n "s/.* ASK_ALWAYS='\([^']*\)'.*/\1/p" "$ROOT/cli/lib/asks.sh")
  change=$(sed -n 's/^options: merged | \([^|]*[^| ]\) | .*/\1/p' "$ROOT/skills/sdlc-pr/SKILL.md" | head -n 1)
  [ -n "$allow" ] && [ -n "$refuse" ] && [ -n "$always" ] ||
    fail "could not read a permission prompt's options from cli/lib/asks.sh: '$allow' '$refuse' '$always'"
  [ -n "$change" ] || fail "could not read the change a merge asks for from skills/sdlc-pr/SKILL.md"
  for want in "[\"$allow\", \"Yes\"]" "[\"$refuse\", \"No\"]" "[\"$always\", \"Yes, and don't ask again\"]" \
    '["merge", "Merge"]' "[\"$change\", \"Ask for changes\"]" 'o.charAt(0).toUpperCase() + o.slice(1)'; do
    case $NEEDS_YOU_CODE in *"$want"*) ;; *) fail "main.js does not have: $want" ;; esac
  done
  # Open PR, and Something else, answer nothing, and Open PR runs no command.
  body=$(needs_you_method 'buttons(')
  case $body in *'q.kind === "merge" && Array.isArray(q.pulls)'*'this.pull('*) ;;
    *) fail "a merge has no Open PR button for each of its pull requests: $body" ;; esac
  body=$(needs_you_method 'pull(')
  case $body in *'cx.open_url(url)'*) ;; *) fail "Open PR does not open the pull request with open_url: $body" ;; esac
  for want in 'this.ocnus(' 'exec(' 'this.answer(' 'setShared('; do
    case $body in *"$want"*) fail "Open PR does more than open the pull request: $want" ;; esac
  done
  # Brief me & open, and Something else, set ocnus.open, and then show the
  # card's space while the Dashboard shows, but for a parked card, which
  # they resume first.
  body=$(needs_you_method 'open(space, q, cx)')
  [ "$(tr -d ' \n' <<<"$body")" = 'open(space,q,cx){if(q.parked===true){this.resume(space,q,cx);return;}constdashboard=this.onDashboard();setShared(OPEN,{space,card:q.card});if(dashboard)this.showSpace(space,cx);}' ] ||
    fail "open() does not resume a parked card first, or does not set ocnus.open to the card and then, on the Dashboard alone, show the card's space: $body"
  # resume(): task resume, one card at a time, with --no-focus on the
  # Dashboard and no fallback, then open() as for any card only once it has
  # exited 0, or what ocnus said on the question.
  body=$(needs_you_method 'resume(space, q, cx)')
  [ -n "$body" ] || { fail "main.js has no resume()"; return; }
  for want in 'if (this.resuming) return;' 'const key = keyOf(space, q);' 'this.resuming = key;' \
    'const stay = this.onDashboard() ? ["--no-focus"] : [];' \
    'const r = await this.ocnus(["task", "resume", space, q.card, ...stay], { timeout: RESUME_TIMEOUT_MS });' \
    'if (r.code !== 0) failed = said(r)' 'failed = `Could not run ocnus: ' 'this.resuming = null;' \
    'if (failed !== null) this.answers.set(key, { state: "failed", label: OPEN_LINK, said: failed });' \
    'this.open(space, { ...q, parked: false }, cx);' 'this.again = true;' 'this.look(cx);'; do
    case $body in *"$want"*) ;; *) fail "resume() does not have: $want" ;; esac
  done
  case $body in *fallback*) fail "resume() runs task resume with a fallback: $body" ;; esac
  case $body in *'"task", "resume"'*'this.open('*) ;; *) fail "resume() opens the card before task resume has run: $body" ;; esac
  [ "$(printf '%s\n' "$NEEDS_YOU_CODE" | grep -cF '"task", "resume"')" = 2 ] && [ "$(printf '%s\n' "$NEEDS_YOU_CODE" | grep -cF 'this.resume(')" = 1 ] &&
    [ "$(printf '%s\n' "$NEEDS_YOU_CODE" | grep -cF 'this.resumeCard(')" = 1 ] &&
    [ "$(needs_you_method 'resumeCard(' | grep -cF '"task", "resume"')" = 1 ] ||
    fail "main.js runs task resume other than in resume(), from open(), and in resumeCard(), from a card of the graph: $(printf '%s\n' "$NEEDS_YOU_CODE" | grep -F -e '"task", "resume"' -e 'this.resume(' -e 'this.resumeCard(')"
  grep -qE '^const RESUME_TIMEOUT_MS = 60000;' "$f" || fail "resume() does not give task resume 60 seconds"
  case $(needs_you_method 'onDashboard(') in *'return folder !== null && folder === this.key && folder === this.dashboard;'*) ;;
    *) fail "onDashboard() does not tell the Dashboard by the folder space ls gives under the key dashboard" ;; esac
  case $(needs_you_method 'showSpace(name, cx)') in
    *'const folder = (this.listed ?? []).find((s) => s.name === name)?.folder ?? null;'*) ;;
    *) fail "showSpace() does not take the space's folder from what space ls gave" ;;
  esac
  [ "$(printf '%s\n' "$NEEDS_YOU_CODE" | grep -cF 'this.showSpace(')" = 1 ] ||
    fail "main.js shows a space other than from open(): $(printf '%s\n' "$NEEDS_YOU_CODE" | grep -F 'showSpace(')"
  [ "$(printf '%s\n' "$NEEDS_YOU_CODE" | grep -F 'setShared(' | LC_ALL=C sort | tr -s ' ')" = \
    "$(printf '%s\n' ' setShared(OPEN, null);' ' setShared(OPEN, { space, card: q.card });' ' setShared(OPEN, { space: this.space, card });' | LC_ALL=C sort)" ] ||
    fail "main.js sets ocnus.open other than in open(), back() and openNext(): $(printf '%s\n' "$NEEDS_YOU_CODE" | grep -F 'setShared(')"
  [ "$(printf '%s\n' "$NEEDS_YOU_CODE" | grep -cF 'this.open(space, q, cx)')" = 2 ] ||
    fail "main.js opens a card other than from Something else and Brief me & open →: $(printf '%s\n' "$NEEDS_YOU_CODE" | grep -F 'this.open(')"
  dashboard_shows_a_space needs-you spaceOpened
  # The last row: the dismiss row ocnus gives, which answers with it as any
  # row does, or Something else, which opens the agent, for a question with
  # none. Its text is ocnus's alone.
  body=$(needs_you_method 'rows(')
  for want in '(_e, cx) => this.answer(space, q, o, o, cx)' \
    'const dismiss = typeof q.dismiss === "string" && q.dismiss !== "";' \
    '.child(dismiss' \
    '? this.row(`ask-${q.id}-else`, options.length + 1, q.dismiss, t, (_e, cx) => this.answer(space, q, q.dismiss, q.dismiss, cx))' \
    ': this.row(`ask-${q.id}-else`, options.length + 1, SOMETHING_ELSE, t, (_e, cx) => this.open(space, q, cx)));'; do
    case $body in *"$want"*) ;; *) fail "rows() does not have: $want" ;; esac
  done
  for want in 'const SOMETHING_ELSE = "Something else";' '.toLowerCase() === SOMETHING_ELSE.toLowerCase()' \
    'const OPEN_LINK = "Brief me & open →";'; do
    case $NEEDS_YOU_CODE in *"$want"*) ;; *) fail "main.js does not have: $want" ;; esac
  done
  case $(needs_you_method 'redraw(') in *'q.dismiss'*) ;; *) fail "redraw() does not compare the dismiss row" ;; esac
  case $NEEDS_YOU_CODE in *'/ dismiss'*) fail "main.js words a dismiss row of its own: that is ocnus's to say" ;; esac

  # task answer runs only in answer(), with no fallback, and ✓ Sent comes
  # from its exit 0 alone. Anything else puts the buttons or rows back, under
  # what ocnus said.
  body=$(needs_you_method 'answer(')
  [ -n "$body" ] || { fail "main.js has no answer()"; return; }
  case $body in *'this.ocnus(["task", "answer", space, q.card, q.id, option], { timeout: ANSWER_TIMEOUT_MS })'*) ;;
    *) fail "answer() does not run task answer with the question's card, its id and the option: $body" ;; esac
  case $body in *fallback*) fail "answer() runs task answer with a fallback: $body" ;; esac
  case $(needs_you_rest 'answer(') in *'"answer"'*) fail "main.js runs task answer outside answer()" ;; esac
  grep -qE '^const ANSWER_TIMEOUT_MS = 120000;' "$f" || fail "answer() does not give task answer 120 seconds"
  for want in 'if (r.code !== 0) failed = said(r)' 'failed = `Could not run ocnus: ' \
    'failed === null ? { state: "sent", label } : { state: "failed", label, said: failed }' \
    'this.again = true;' 'this.look(cx);'; do
    case $body in *"$want"*) ;; *) fail "answer() does not have: $want" ;; esac
  done
  [ "$(printf '%s\n' "$NEEDS_YOU_CODE" | grep -c 'state: "sent"')" = 1 ] || fail "something other than answer() marks a question sent"
  body=$(needs_you_method 'entry(')
  for want in 'const taken = st?.state === "sending" || st?.state === "sent";' 'st?.state === "failed"' '.child(st.said)' \
    '.when(!taken, (el) => el.child(HAS_BUTTONS.has(q.kind) ? this.buttons(space, q, t) : this.rows(space, q, t)))' \
    '.when(taken, (el) => el.child(this.status(st, t)))' '.when(!inOpened, (el) => el.child(this.openLink(space, q, t)))'; do
    case $body in *"$want"*) ;; *) fail "entry() does not have: $want" ;; esac
  done
  # On the Dashboard: each space's entries under its name, in ordered()'s
  # order, with its own space, drawn as in that space.
  body=$(needs_you_method 'boardItems(')
  [ -n "$body" ] || { fail "main.js has no boardItems()"; return; }
  for want in 'if (!p.error && !p.questions.length) continue;' '.child(p.space)' 'items.push(line(p.error, t.blocked));' \
    'for (const q of ordered(p.questions)) {' 'this.entry(p.space, q, ' 'answers.get(keyOf(p.space, q)) ?? null, t));' \
    'return items.length ? items : [line(NOTHING, t.dim)];'; do
    case $body in *"$want"*) ;; *) fail "boardItems() does not have: $want" ;; esac
  done
  case $(needs_you_method 'render(') in *'else if (board) items = this.boardItems(board, '*) ;; *) fail "render() does not draw the Dashboard with boardItems()" ;; esac
  case $(needs_you_method 'foldersOf(') in *'folder === this.dashboard ? (this.listed ?? []).map((s) => s.folder) : [folder]'*) ;;
    *) fail "foldersOf() does not watch every space's tabs on the Dashboard" ;; esac
  case $(needs_you_method 'lookTitles(') in *'const space = this.board ? ALL : this.space;'*'this.readTitles(space === ALL ? null : space)'*) ;;
    *) fail "lookTitles() does not read every space's titles on the Dashboard" ;; esac
  # Brief me & open: opens the card's agent as Something else does, and
  # nothing else.
  body=$(needs_you_method 'openLink(')
  case $body in *'.on_click((_e, cx) => this.open(space, q, cx))'*'.child(OPEN_LINK)'*) ;;
    *) fail "an entry has no Brief me & open → that opens the card's agent: $body" ;; esac
  for want in 'this.ocnus(' 'exec(' 'this.answer('; do
    case $body in *"$want"*) fail "Brief me & open → does more than open the agent: $want" ;; esac
  done
  # One function draws an entry, in the list and in the opened agent.
  [ "$(printf '%s\n' "$NEEDS_YOU_CODE" | grep -c 'this\.entry(')" = 4 ] ||
    fail "main.js draws a question other than by entry(): $(printf '%s\n' "$NEEDS_YOU_CODE" | grep 'this\.entry(')"
  case $(needs_you_method 'status(') in *'`✓ Sent: ${st.label}`'*) ;; *) fail "status() does not show ✓ Sent and the choice" ;; esac
  [ "$(printf '%s\n' "$NEEDS_YOU_CODE" | grep -c '✓ Sent')" = 1 ] || fail "main.js shows ✓ Sent outside status()"

  # It looks every second, and reads nothing while the window is hidden.
  body=$(needs_you_method 'look(')
  [ -n "$body" ] || { fail "main.js has no look(cx)"; return; }
  [ "$(printf '%s\n' "$body" | sed -n 2p)" = '    if (window()?.visible === false) return;' ] ||
    fail "look() does not stop first while the window is hidden: $body"
  # A read is due 4 seconds after the last one began, not after it ended.
  for want in 'herdrSees(this.foldersOf(folder))' 'seen !== this.seen' 'Date.now() - this.readAt >= DUE_MS' 'this.again ||' \
    'const stale = this.space || this.board || this.error' 'const started = Date.now();' 'this.readAt = started;' \
    'this.lookOpen(cx);' 'this.board = board;'; do
    case $body in *"$want"*) ;; *) fail "look() does not have: $want" ;; esac
  done
  # It runs a command only in ocnus(): ocnus, through env, and readlink to
  # find the copy it is linked from, and nothing else.
  runner=$(needs_you_method 'async ocnus(')
  [ -n "$runner" ] || { fail "main.js has no ocnus(args)"; return; }
  rest=$(needs_you_rest 'async ocnus(')
  case $rest in *'exec('*) fail "main.js runs a command outside ocnus(): $(printf '%s\n' "$rest" | grep -F 'exec(')" ;; esac
  runs=$(printf '%s\n' "$runner" | grep -o 'exec([^,]*' | grep -vx 'exec(ENV' | grep -vx 'exec("readlink"')
  [ -z "$runs" ] || fail "ocnus() runs something other than ocnus: $runs"
  # It runs ocnus through env, naming itself as the caller of the Linear
  # requests ocnus sends, or dashboard for a read of every space's cards,
  # which `linear usage` counts them under, and takes env's word that it
  # could not run ocnus as exec's own, to try the linked copy.
  for want in 'const ENV = "/usr/bin/env";' \
    'const CALLER = "needs-you";' \
    'const DASHBOARD_CALLER = "dashboard";'; do
    grep -qF -- "$want" "$f" || fail "main.js does not have: $want"
  done
  for want in 'const caller = args[0] === "task" && args[1] === "ls" && args[2] === "--all" ? DASHBOARD_CALLER : CALLER;' \
    'const r = await exec(ENV, [`OCNUS_CALLER=${caller}`, cmd, ...args]' \
    'if ((r.code === 126 || r.code === 127) && r.stderr.startsWith("env: ")) throw new Error(r.stderr.trim());' \
    'return viaEnv(this.cmd);'; do
    case $runner in *"$want"*) ;; *) fail "ocnus() does not have: $want" ;; esac
  done

  # The sample: each kind, the merge first, prompts with two options and with
  # three, a merge with two pull requests, an own last Something else, a
  # choice with the dismiss row and the watch's question with none, each
  # state of a click, and a card with no title.
  sample=$(awk '/^const SAMPLE = /{ on = 1 } on { print } on && /^};/{ exit }' "$f")
  for want in 'kind: "permission"' 'kind: "approval"' 'kind: "choice"' 'kind: "merge"' \
    'options: ["allow", "refuse"]' 'options: ["allow", "refuse", "allow from now on"]' '"something else"],' \
    'dismiss: "Something else / dismiss"' 'step: "start"' 'dismiss: null' \
    'state: "sending"' 'state: "sent"' 'state: "failed"' 'running: false, parked: true }' \
    'opened: [' 'tab: "conversation"' 'tab: "trace"' \
    'word: "Merged"' 'making: true' 'error: "' 'board: [' '{ space: "shop", questions: [' '{ space: "site", questions: [' \
    '{ space: "quiet", questions: [] }' '{ space: "notes", error: "' 'boardTitles: {'; do
    case $sample in *"$want"*) ;; *) fail "main.js's sample does not have: $want" ;; esac
  done
  case $(needs_you_method 'render(') in *'...this.boardItems(SAMPLE.board, '*) ;; *) fail "the check does not draw the Dashboard's sample" ;; esac
  [ "$(printf '%s\n' "$sample" | grep -o 'kind: "[a-z]*"' | head -n 1)" = 'kind: "merge"' ] ||
    fail "the sample's first question is not a merge, for the order to move"
  grep -qE 'pulls: \["[^"]+", "[^"]+"\]' <<<"$sample" || fail "the sample has no merge with two pull requests"
  cards=$(printf '%s\n' "$sample" | grep -oE 'card: "[A-Z]+-[0-9]+"' | sed 's/^card: //' | LC_ALL=C sort -u)
  titled=$(printf '%s\n' "$sample" | grep -oE '^    "[A-Z]+-[0-9]+": "' | sed -E 's/^    ("[^"]+").*/\1/' | LC_ALL=C sort -u)
  [ -n "$(LC_ALL=C comm -23 <(printf '%s\n' "$cards") <(printf '%s\n' "$titled"))" ] || fail "the sample has no card without a title"
}

# While no question waits in a space, Needs you draws the graph of the
# space's cards, from graph.js, in place of the lone Nothing needs you., on
# the space's branch of render() alone: never on the Dashboard, which keeps
# its one line, nor while a question waits, so that it gives way to the
# questions as soon as they are read, every 4 seconds, and comes back as
# soon as the last one goes. It draws it from the same read of `task ls
# <space> --json` that gives the titles, which keeps what it printed, and
# reads it every 40 seconds while the graph shows, counted from the read's
# start, so that a change shows within a minute even when task ls waits its
# full 20 seconds on Linear. redraw() compares the graph, so a change in the
# cards redraws. When that read fails, it draws Nothing needs you. and then
# what task ls said. The graph draws an arrow from each blocker to each card
# it blocks, its segments as 1px lines and its head as Herdr's chevron, and
# each blocker it does not otherwise show as a stub, a faint node, all in a
# layer that leaves the gutter on its right for the arrows' tracks. Its
# sample, which `herdr-app check` draws, has the graph with arrows and stubs,
# a graph with no arrows, and the face of a read that failed.
#
# A card's click is clickOf()'s, from graph.js, which clickable() gives each
# card from the agents `task log <space> --json` lists, which readAgents()
# reads, while the graph shows alone, every 6 seconds from the read's start
# and at once when Herdr's tabs change, with a fallback, as readLog() does.
# A card whose click is open opens its agent through open(), as Brief me &
# open → does, which sets ocnus.open; one whose click is resume runs
# resumeCard(), which runs `task resume <space> <card>`, one card at a
# time, with no fallback, opens the card through open() only once it has
# exited 0, and otherwise shows a notification with what ocnus said; and
# one with none has no click and no hover. The sample's agents have a
# running card and a parked card of this machine, and the sample has a card
# of this machine with no agent here.
case_needs_you_mod_draws_the_graph_when_nothing_waits() {
  local f=$ROOT/herdr/mods/needs-you/main.js body want sample
  [ -f "$f" ] || { fail "there is no herdr/mods/needs-you/main.js"; return; }
  NEEDS_YOU_CODE=$(awk '/^const SAMPLE = /{ skip = 1 } !skip && !/^ *\/\//{ print } skip && /^};/{ skip = 0 }' "$f")
  grep -qxF 'import { graphOf, clickOf, HEAD_PX, PAD_PX } from "./graph.js";' "$f" ||
    fail "main.js does not import graphOf and clickOf from graph.js"
  grep -qE '^const GRAPH_MS = 40000;' "$f" || fail "main.js does not read the cards every 40 seconds while the graph shows"
  grep -qxF 'const FAINT = 0.45;' "$f" || fail "main.js does not draw a stub at 0.45 opacity"
  grep -qxF 'const ARROW_DOWN = "mods/workspace-chrome/chevron-down.svg";' "$f" &&
    grep -qxF 'const ARROW_LEFT = "mods/workspace-chrome/chevron-left.svg";' "$f" ||
    fail "main.js does not draw the arrows' heads with Herdr's own chevrons"
  # render(): the graph on the space's branch with no question, and nowhere
  # else but the sample.
  body=$(needs_you_method 'render(')
  awk '
    /^    else if \(board\) items = this\.boardItems\(board, / { board = NR }
    /^    else if \(!space\) items = \[line\(NOT_A_SPACE, t\.dim\)\];$/ { if (board) none = NR }
    $0 == "    else if (!questions?.length) items = this.graph(this.cardsGraph(space), this.listingWhyOf(space), line, t," {
      if (none && NR == none + 1) drawn = NR
    }
    /^    else items = entries\(\);$/ { if (drawn && NR == drawn + 2) ok = 1 }
    END { exit !ok }' <<<"$body" ||
    fail "render() does not draw the graph on the space's branch with no question alone, after the Dashboard's: $body"
  [ "$(grep -c 'this\.graph(' <<<"$NEEDS_YOU_CODE")" = 5 ] ||
    fail "main.js draws the graph other than in render(): $(grep -F 'this.graph(' <<<"$NEEDS_YOU_CODE")"
  for want in '...this.graph(clickable(SAMPLE.graph.listing, SAMPLE.graph.agents, true), null, line, t,' \
    '...this.graph(clickable(SAMPLE.graph.quiet, null), null, line, t, {}, "quiet"),' \
    '...this.graph(null, SAMPLE.graph.error, line, t),'; do
    case $body in *"$want"*) ;; *) fail "render() does not draw the sample's graph: $want" ;; esac
  done
  # graph(): a read that failed draws Nothing needs you. and then what task
  # ls said; one not yet made draws Nothing needs you. alone.
  body=$(needs_you_method 'graph(')
  [ -n "$body" ] || { fail "main.js has no graph()"; return; }
  [ "$(sed -n 2p <<<"$body")" = '    if (why) return [line(NOTHING, t.dim), line(why, t.blocked)];' ] &&
    [ "$(sed -n 3p <<<"$body")" = '    if (!g) return [line(NOTHING, t.dim)];' ] ||
    fail "graph() does not draw Nothing needs you. and then what task ls said when the cards could not be read: $body"
  for want in 'g.lanes.map(' 'g.nodes.filter((n) => !n.stub).map(' '.child(lane.title)' '.child(lane.word)' '.child(String(lane.count))' \
    '.left(`${n.x.toFixed(3)}%`).w(`${n.w.toFixed(3)}%`).top(n.y).h(n.h)' '.child(n.id)' '.child(n.step ?? "")' \
    '.when(n.started, ' '.child(n.title)' '.relative().h(g.h)' '.right(g.gutter).h(g.h)' 'g.nodes.filter((n) => n.stub)' \
    '.px(PAD_PX).opacity(FAINT)' '.child(n.machine ?? "")' 'g.edges.flatMap((e) => e.segs.map(' '.right(-s.x2[1] - 1)' \
    'svg(down ? ARROW_DOWN : ARROW_LEFT)'; do
    case $body in *"$want"*) ;; *) fail "graph() does not have: $want" ;; esac
  done
  # graphShows(): in a space whose questions were read, with none waiting.
  case $(needs_you_method 'graphShows(') in
    *'Boolean(this.space) && !this.board && !this.error && Array.isArray(this.questions)'*'this.questions.length === 0'*) ;;
    *) fail "graphShows() does not hold only in a space with no question waiting" ;;
  esac
  # lookTitles(): every GRAPH_MS while the graph shows, from the read's start.
  body=$(needs_you_method 'lookTitles(')
  for want in 'const every = this.graphShows() ? GRAPH_MS : TITLES_MS;' \
    'if (space === this.titlesFor && Date.now() - this.titlesAt < every) return;' \
    'const { titles, listing, why } = await this.readTitles(' 'this.listing = listing;' 'this.listingWhy = why;' \
    'this.titlesAt = started;'; do
    case $body in *"$want"*) ;; *) fail "lookTitles() does not have: $want" ;; esac
  done
  case $body in *'const started = Date.now();'*'cx.spawn('*) ;;
    *) fail "lookTitles() does not count from the read's start: $body" ;; esac
  # readTitles(): the listing kept whole, or what task ls said.
  body=$(needs_you_method 'async readTitles(')
  for want in 'return { titles: byId(got.statuses), listing: got, why: null };' 'failure(r, "ocnus task ls")' \
    'why: `Could not run ocnus: '; do
    case $body in *"$want"*) ;; *) fail "readTitles() does not have: $want" ;; esac
  done
  case $(needs_you_method 'redraw(') in *'this.listingWhyOf(this.space), this.backlogOf(this.space),'*'this.scopeOf(this.space), this.cardsGraph(this.space)]);'*) ;;
    *) fail "redraw() does not compare the graph, so a change in the cards would not redraw" ;; esac
  # The clicks: clickable() gives each card its click, from what task log
  # listed for the space, which the graph, and so redraw(), carries.
  body=$(printf '%s\n' "$NEEDS_YOU_CODE" | awk '/^function clickable\(/{ on = 1 } on { print } on && /^}/{ exit }')
  for want in 'const g = graphOf(listing, { me, backlog, scope });' 'click: clickOf(n, agents, me)'; do
    case $body in *"$want"*) ;; *) fail "clickable() does not have: $want" ;; esac
  done
  case $(needs_you_method 'cardsGraph(') in *'return clickable(listing, this.agentsFor === space ? this.agents : null, this.backlogOf(space), this.scopeOf(space));'*) ;;
    *) fail "cardsGraph() does not give the cards their clicks from the space's agents" ;; esac
  case $(needs_you_method 'look(') in *'this.readAgents(cx);'*) ;; *) fail "look() does not read the agents" ;; esac
  body=$(needs_you_method 'readAgents(')
  [ -n "$body" ] || { fail "main.js has no readAgents()"; return; }
  for want in 'if (this.agentsBusy || !this.graphShows()) return;' 'herdrSees(' \
    'if (this.agentsFor === space && seen === this.agentsSeen && Date.now() - this.agentsAt < LOG_DUE_MS) return;' \
    'const started = Date.now();' 'cx.spawn(' \
    'const r = await this.ocnus(["task", "log", space, "--json"], { fallback: true });' \
    'if (Array.isArray(got?.cards)) agents = got.cards;' 'this.agentsAt = started;' 'this.redraw(cx);'; do
    case $body in *"$want"*) ;; *) fail "readAgents() does not have: $want" ;; esac
  done
  # graph(): a card with a click opens it, or resumes it first, and one
  # with none has no click and no hover.
  body=$(needs_you_method 'graph(')
  for want in '.when(n.click !== null, (el) => el.cursor_pointer().hover(' \
    '.on_click((_e, cx) => (n.click === "resume" ? this.resumeCard(n.id, cx) : this.open(this.space, { card: n.id }, cx))))'; do
    case $body in *"$want"*) ;; *) fail "graph() does not have: $want" ;; esac
  done
  [ "$(grep -c 'on_click(' <<<"$body")" = 1 ] && [ "$(grep -c 'cursor_pointer(' <<<"$body")" = 1 ] ||
    fail "graph() gives a card a click other than through its click: $body"
  # resumeCard(): task resume, with no fallback, then open() only once it
  # has exited 0, or a notification with what ocnus said.
  body=$(needs_you_method 'resumeCard(')
  [ -n "$body" ] || { fail "main.js has no resumeCard()"; return; }
  for want in 'if (this.resuming) return;' 'this.resuming = `${space}/${card}`;' \
    'const r = await this.ocnus(["task", "resume", space, card], { timeout: RESUME_TIMEOUT_MS });' \
    'if (r.code !== 0) failed = said(r)' 'failed = `Could not run ocnus: ' 'this.resuming = null;' \
    'if (failed !== null) notify({ title: `Could not resume ${card}`, body: failed, level: "error" });' \
    'else this.open(space, { card }, cx);'; do
    case $body in *"$want"*) ;; *) fail "resumeCard() does not have: $want" ;; esac
  done
  case $body in *fallback*) fail "resumeCard() runs task resume with a fallback: $body" ;; esac
  case $body in *'"task", "resume"'*'this.open('*) ;; *) fail "resumeCard() opens the card before task resume has run: $body" ;; esac
  # The sample.
  sample=$(awk '/^const SAMPLE = /{ on = 1 } on { print } on && /^};/{ exit }' "$f")
  for want in '  graph: {' 'listing: { space: "demo", machine: "mac-mini", statuses: [' 'released: true' \
    'type: "backlog"' 'type: "unstarted"' 'type: "started"' 'machine: "mac-studio"' 'holder: null,' \
    '{ id: "ABC-61", status: { name: "Todo", type: "unstarted" } }' '{ id: "OPS-7", status:' '    quiet: {' 'error: "could not reach Linear' \
    '{ card: "ABC-30", running: true, parked: false },' '{ card: "ABC-31", running: false, parked: true },' '{ id: "ABC-34", '; do
    case $sample in *"$want"*) ;; *) fail "main.js's sample has no graph with: $want" ;; esac
  done
}

# The graph's controls, in a row above its lanes, each the side it is set
# to marked: Backlog, Off · On, off for a space until it is turned on there,
# and Scope, This machine · All machines, on All machines until This machine
# is picked there. A click on the other side of either sets the space's
# choice, keeps it in localStorage under "graph", as { <space>: { backlog,
# scope } }, so that it holds across a restart of Herdr, and draws the graph
# again, which graphOf() is given the space's choices for. The mod reads
# the choices back as it starts, keeps nothing else in localStorage, and
# draws a card the Backlog control added at 0.45 opacity. The sample draws
# the graph with Backlog on, on All machines and on This machine.
case_needs_you_mod_keeps_the_graph_choices_by_space() {
  local f=$ROOT/herdr/mods/needs-you/main.js body want
  [ -f "$f" ] || { fail "there is no herdr/mods/needs-you/main.js"; return; }
  NEEDS_YOU_CODE=$(awk '/^const SAMPLE = /{ skip = 1 } !skip && !/^ *\/\//{ print } skip && /^};/{ skip = 0 }' "$f")
  # loadGraph() and saveGraph(): localStorage "graph", keyed by the space.
  body=$(awk '/^function loadGraph\(/{ on = 1 } on { print } on && /^}/{ exit }' <<<"$NEEDS_YOU_CODE")
  for want in 'JSON.parse(localStorage.getItem("graph") ?? "{}")' 'return {};'; do
    case $body in *"$want"*) ;; *) fail "loadGraph() does not have: $want" ;; esac
  done
  body=$(awk '/^function saveGraph\(/{ on = 1 } on { print } on && /^}/{ exit }' <<<"$NEEDS_YOU_CODE")
  case $body in *'localStorage.setItem("graph", JSON.stringify(all));'*) ;;
    *) fail "saveGraph() does not write localStorage \"graph\": $body" ;; esac
  [ "$(grep -c 'localStorage' <<<"$NEEDS_YOU_CODE")" = 2 ] ||
    fail "main.js keeps something in localStorage other than the graph's controls: $(grep -F localStorage <<<"$NEEDS_YOU_CODE")"
  grep -qxF '    this.graphs = loadGraph();' <<<"$NEEDS_YOU_CODE" || fail "init() does not read the kept choices back"
  # Off until it is turned on, for each space; a click sets the space's alone.
  case $(needs_you_method 'backlogOf(') in *'return this.graphs[space]?.backlog === true;'*) ;;
    *) fail "backlogOf() is not off for a space with no choice kept" ;; esac
  case $(needs_you_method 'scopeOf(') in *'return this.graphs[space]?.scope === "mine" ? "mine" : "all";'*) ;;
    *) fail "scopeOf() is not on All machines for a space with no choice kept" ;; esac
  # Each control's click keeps its choice beside the other's, for the space.
  for want in 'setBacklog(|backlog: on === true' 'setScope(|scope: scope === "mine" ? "mine" : "all"'; do
    body=$(needs_you_method "${want%%|*}")
    for line in "this.graphs = { ...this.graphs, [space]: { ...this.graphs[space], ${want#*|} } };" \
      'saveGraph(this.graphs);' 'this.redraw(cx);'; do
      case $body in *"$line"*) ;; *) fail "${want%%|*}) does not have: $line" ;; esac
    done
  done
  case $(needs_you_method 'render(') in *'line, t,'*'      this.controlsOf(space));'*) ;;
    *) fail "render() does not draw the graph with the space's controls" ;; esac
  body=$(needs_you_method 'controlsOf(')
  for want in 'backlog: this.backlogOf(space), scope: this.scopeOf(space),' \
    'onBacklog: (on, cx) => this.setBacklog(space, on, cx),' 'onScope: (scope, cx) => this.setScope(space, scope, cx),'; do
    case $body in *"$want"*) ;; *) fail "controlsOf() does not have: $want" ;; esac
  done
  # The controls, above the lanes, and the faint cards.
  body=$(needs_you_method 'graph(')
  for want in 'return [this.controlRow(controls, t, name),' '.when(n.faint, (el) => el.opacity(FAINT))'; do
    case $body in *"$want"*) ;; *) fail "graph() does not have: $want" ;; esac
  done
  grep -qxF 'const FAINT = 0.45;' <<<"$NEEDS_YOU_CODE" || fail "main.js does not draw the added cards at 0.45 opacity"
  body=$(needs_you_method 'controlRow(')
  for want in '.child(toggle("backlog", "Backlog", [[false, "Off"], [true, "On"]], backlog === true, onBacklog))' \
    '.child(toggle("scope", "Scope", [["mine", "This machine"], ["all", "All machines"]], scope === "mine" ? "mine" : "all", onScope))' \
    'value !== now && pick !== null' '.on_click((_e, cx) => pick(value, cx))'; do
    case $body in *"$want"*) ;; *) fail "controlRow() does not have: $want" ;; esac
  done
  # The sample: Backlog on, on All machines and on This machine.
  body=$(needs_you_method 'render(')
  for want in '{ backlog: true, scope: "all" }),' \
    '...this.graph(clickable(SAMPLE.graph.listing, SAMPLE.graph.agents, true, "mine"), null, line, t,' \
    '{ backlog: true, scope: "mine" }, "mine"),'; do
    case $body in *"$want"*) ;; *) fail "render() does not draw the sample's graph with: $want" ;; esac
  done
  for want in 'type: "triage"' 'type: "backlog"'; do
    grep -qF "$want" "$f" || fail "main.js's sample has no card with: $want"
  done
}

# Needs you draws a merge's cost as `task asks` gives it, in entry(), the one
# function that draws a question in the list and in the opened agent: a line
# `This card used <used.text>.` under the question's text and summary and
# above its buttons, in the summary's size and colour, and no line for a
# question whose used has no text, as when it is null or missing. opened.js
# draws no cost of its own, so Conversation shows the entry's line. redraw()
# compares used's text, so a change in the cost redraws, and the cost comes
# with the questions, so main.js runs no command for it: on the Dashboard
# too, where it reads every space's questions and titles with --all. The
# mod words nothing of the cost itself: its labels, not the whole card, and
# when there is none are ocnus's to say. Its sample, which `herdr-app check`
# draws, has a merge with a cost, ABC-1, which it also opens on
# Conversation, and one with none, ABC-10, among the questions of its space,
# above the Dashboard's.
case_needs_you_shows_a_merges_cost() {
  local dir=$ROOT/herdr/mods/needs-you f body sample want style at_summary at_used at_buttons other log
  f=$dir/main.js
  [ -f "$f" ] || { fail "there is no herdr/mods/needs-you/main.js"; return; }
  # Its code, without comments or the sample `herdr-app check` draws.
  NEEDS_YOU_CODE=$(awk '/^const SAMPLE = /{ skip = 1 } !skip && !/^ *\/\//{ print } skip && /^};/{ skip = 0 }' "$f")
  body=$(needs_you_method 'entry(')
  [ -n "$body" ] || { fail "main.js has no entry()"; return; }
  for want in 'const used = typeof q.used?.text === "string" ? q.used.text : "";' \
    '.when(used !== "", (el) => el.child(' '.child(`This card used ${used}.`)'; do
    case $body in *"$want"*) ;; *) fail "entry() does not have: $want" ;; esac
  done
  # In the summary's size and colour.
  style=$(printf '%s\n' "$body" | sed -n 's/.*\.when(Boolean(q\.summary), (el) => el\.child(\(div()[^ ]*\)$/\1/p')
  [ -n "$style" ] || fail "could not find how entry() draws the summary: $body"
  case $body in *".when(used !== \"\", (el) => el.child($style"*) ;;
    *) fail "entry() does not draw the cost in the summary's size and colour, $style: $body" ;; esac
  # After the text and the summary, and above the buttons.
  at_summary=$(printf '%s\n' "$body" | grep -n 'String(q\.summary)' | cut -d: -f1 | head -n 1)
  at_used=$(printf '%s\n' "$body" | grep -n 'This card used ' | cut -d: -f1 | head -n 1)
  at_buttons=$(printf '%s\n' "$body" | grep -n 'this\.buttons(space, q, t)' | cut -d: -f1 | head -n 1)
  [ -n "$at_summary" ] && [ -n "$at_used" ] && [ -n "$at_buttons" ] &&
    [ "$at_summary" -lt "$at_used" ] && [ "$at_used" -lt "$at_buttons" ] ||
    fail "entry() does not draw the cost after the summary and above the buttons: $body"
  # entry() alone draws it, and the opened agent draws none of its own.
  [ "$(printf '%s\n' "$NEEDS_YOU_CODE" | grep -c 'This card used')" = 1 ] ||
    fail "main.js draws a cost outside entry(): $(printf '%s\n' "$NEEDS_YOU_CODE" | grep 'This card used')"
  for other in opened.js trace.js; do
    ! grep -qE 'This card used|\.used([^A-Za-z_]|$)' "$dir/$other" ||
      fail "$other draws a cost of its own: $(grep -nE 'This card used|\.used([^A-Za-z_]|$)' "$dir/$other")"
  done
  # The labels, a total that is not the whole card's and a card with no cost
  # are ocnus's words, and so are the tokens and dollars.
  for want in 'API prices' 'API key' 'not the whole card' 'partial' 'tokens' '.cost' 'usd' '"spend"' '"both"'; do
    case $NEEDS_YOU_CODE in *"$want"*) fail "main.js names $want outside its sample: that is ocnus's to say" ;; esac
  done
  # A change in the cost redraws.
  case $(needs_you_method 'redraw(') in *'q.used?.text'*) ;; *) fail "redraw() does not compare the merge's cost" ;; esac
  # The cost comes with the questions, from task asks: main.js runs no command
  # for it, only these, of which linear place is the opened agent's slices,
  # the --all reads the Dashboard's, space open shows a card's space from
  # the Dashboard, task resume resumes a parked card before it opens, and
  # task log <space> reads which of the graph's cards have an agent here.
  [ "$(printf '%s\n' "$NEEDS_YOU_CODE" | grep -oE 'this\.ocnus\((\[[^]]*\]|refresh)' | LC_ALL=C sort)" = \
    "$(printf '%s\n' 'this.ocnus(["space", "ls", "--json"]' 'this.ocnus(["task", "answer", space, q.card, q.id, option]' \
      'this.ocnus(["task", "asks", space, "--json"]' 'this.ocnus(["task", "log", open.space, open.card, "--json"]' \
      'this.ocnus(["task", "ls", space, "--json"]' 'this.ocnus(["linear", "place", open.card, "--json"]' \
      'this.ocnus(["task", "asks", "--all", "--json"]' 'this.ocnus(["task", "ls", "--all", "--json"]' \
      'this.ocnus(["space", "open", name]' 'this.ocnus(refresh' \
      'this.ocnus(["task", "resume", space, q.card, ...stay]' 'this.ocnus(["task", "log", space, "--json"]' \
      'this.ocnus(["task", "resume", space, card]' | LC_ALL=C sort)" ] ||
    fail "main.js runs other commands than these: $(printf '%s\n' "$NEEDS_YOU_CODE" | grep -oE 'this\.ocnus\((\[[^]]*\]|refresh)')"

  # The sample: ABC-1's merge has a cost, as the card's own example words it,
  # ABC-10's has none, and ABC-1 opens on Conversation, with a log of its own.
  # The merges are its space's questions', above the Dashboard's board.
  sample=$(awk '/^const SAMPLE = /{ on = 1 } on { print } on && /^};/{ exit }' "$f")
  [ "$(printf '%s\n' "$sample" | awk '/^  board: \[/{ exit } /\{ id: "/ { match($0, /card: "[A-Z]+-[0-9]+"/); card = substr($0, RSTART + 7, RLENGTH - 8) }
      /used: / { u = $0; sub(/.*used: /, "", u); split(u, w, /[ ,}]/); print card, w[1] }')" = 'ABC-1 {
ABC-10 null' ] || fail "the sample's merges are not ABC-1 with a cost and ABC-10 with none: $sample"
  grep -qF 'text: "1.2M tokens, ≈$3.10 at API prices"' <<<"$sample" || fail "the sample's cost is not the card's example"
  log=$(printf '%s\n' "$sample" | sed -n 's/^    { card: "ABC-1", log: "\([a-z]*\)", tab: "conversation".*/\1/p' | head -n 1)
  [ -n "$log" ] || fail "the sample does not open ABC-1 on Conversation"
  [ -z "$log" ] || grep -qE "^    $log: \\{ stand: \"pr\", word: \"Merge\\?\"" <<<"$sample" ||
    fail "the sample has no log of its own for ABC-1, waiting on its merge: $log"
}
