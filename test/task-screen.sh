# Tests for `task screen`: what a card's agent's terminal shows now, as text
# (cli/lib/screen.sh), which the web page's card view shows. Sourced by
# test/run.sh.

# What the task areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/task.sh"

# The screen of the agent's terminal, as the stand-in hc's `hc read` prints
# it from hc-read-<t>.txt: Claude Code's prompt, with a line that holds a tab,
# an escape and a bell, which `task screen` leaves out but for the tab, and
# HTML, which it leaves as it is.
SCREEN_TEXT=$(printf '%s\n' '✻ Running the tests…' '  ⎿  npm test -- web'$'\t''<b>&</b>' 'odd'$'\033''[31m'$'\a'' end' '❯ ')
# The screen as `task screen` gives it: the escape and the bell left out.
SCREEN_SHOWN=$(printf '%s\n' '✻ Running the tests…' '  ⎿  npm test -- web'$'\t''<b>&</b>' 'odd[31m end' '❯ ')

# Each row: the step ABC-122's latest hand-off is at, the tab its agent is in
# for it, the terminal there, what hc says it is doing, the kind of a blocked
# one, then the line `task screen` opens with in words, after the card's ID.
SCREEN_ROWS="define|ABC-122|t1|idle||'s agent, in t1 of the tab ABC-122, is idle. Its screen:
build|abc-122-fix-it|t2|working||'s agent, in t2 of the tab abc-122-fix-it, is working. Its screen:
define|ABC-122|t1|blocked|permission|'s agent, in t1 of the tab ABC-122, is blocked, waiting on you. Its screen:"

# A card's agent in its tab, idle, working or blocked, at define in the
# write-up tab or at build in the task's tab: `task screen` says where it is
# and what it is doing, then gives its screen as hc reads it, with every
# control character but a tab left out, and --json gives the same with the
# tab, the terminal and what card_seen says it is doing. hc is asked only
# what the space's terminals are and what one is doing, and to read that
# one's screen. With no tab of the card's open, or with its terminal holding
# its own shell alone, no agent runs: it says so, reads no screen, and --json
# gives no tab, terminal or text.
case_task_screen_gives_the_agents_screen() {
  local row step tab t state kind said out json
  space_made demo
  stub_core
  while IFS='|' read -r step tab t state kind said; do
    rm -f "$TMP"/hc-get-*.json "$TMP"/hc-read-*.txt
    core_terminals "$tab:$t"
    hc_term "$t" "$state" "$kind"
    printf '%s\n' "$SCREEN_TEXT" > "$TMP/hc-read-$t.txt"
    printf 'step: %s\nstatus: done\nnext: review\nsummary: Did it.\n' "$step" |
      "$E" task handoff demo ABC-122 >/dev/null 2>&1 || fail "could not record ABC-122's $step"
    : > "$TMP/hc-calls.log"
    out=$("$E" task screen demo abc-122 2>&1) || { fail "task screen exited non-zero for a $state agent: $out"; continue; }
    [ "$out" = "ABC-122$said
$SCREEN_SHOWN" ] || fail "did not give the $state agent's screen as words: $out"
    json=$("$E" task screen demo ABC-122 --json 2>&1) || { fail "task screen --json exited non-zero for a $state agent: $json"; continue; }
    [ "$(jq -c '[.space, .card, .tab, .terminal, .seen]' <<< "$json" 2>&1)" = "[\"demo\",\"ABC-122\",\"$tab\",\"$t\",\"$state\"]" ] ||
      fail "--json did not give the $state agent's tab, terminal and state: $json"
    [ "$(jq -r .text <<< "$json")" = "$SCREEN_SHOWN" ] || fail "--json did not give the $state agent's screen: $json"
    [ "$(grep -c "^read $t\$" "$TMP/hc-calls.log")" = 2 ] || fail "did not read $t's screen once a run: $(hc_calls)"
    ! grep -Evx "ls --json --label ocnus\\.space=demo|get $t --json|get ty --json|read $t" "$TMP/hc-calls.log" >/dev/null 2>&1 ||
      fail "asked hc for more than what its terminals are doing and the agent's screen: $(hc_calls)"
  done <<< "$SCREEN_ROWS"

  # No agent: the terminal holds its own shell, or no tab of the card's is open.
  for row in "shell|No agent of ABC-122's runs in t1, of the tab ABC-122, so it has no screen to show.|none" \
    "closed|No tab of ABC-122's is open in the space for 'demo', so no agent of its runs, and it has no screen to show.|closed"; do
    rm -f "$TMP"/hc-get-*.json
    printf '%s\n' "$SCREEN_TEXT" > "$TMP/hc-read-t1.txt"
    if [ "${row%%|*}" = shell ]; then
      core_terminals ABC-122:t1
      hc_term t1 none '' shell
    else
      core_terminals ABC-9:t2
    fi
    printf 'step: define\nstatus: needs-human\nquestion: Which way?\noptions: this way | that way\n' |
      "$E" task handoff demo ABC-122 >/dev/null 2>&1 || fail "could not record ABC-122's question"
    : > "$TMP/hc-calls.log"
    said=${row#*|}
    out=$("$E" task screen demo ABC-122 2>&1) || fail "task screen exited non-zero with no agent (${row%%|*}): $out"
    [ "$out" = "${said%|*}" ] || fail "did not say no agent runs (${row%%|*}): $out"
    out=$("$E" task screen demo ABC-122 --json 2>&1) || fail "task screen --json exited non-zero with no agent (${row%%|*}): $out"
    [ "$out" = "{\"space\":\"demo\",\"card\":\"ABC-122\",\"tab\":null,\"terminal\":null,\"seen\":\"${row##*|}\",\"text\":null}" ] ||
      fail "--json did not say no agent runs (${row%%|*}): $out"
    ! grep -q '^read ' "$TMP/hc-calls.log" || fail "read a screen with no agent running (${row%%|*}): $(hc_calls)"
  done
}

# When hc cannot read the agent's screen, as once its terminal has closed
# since the tab was read, it exits non-zero, saying so, with words and with
# --json alike.
case_task_screen_says_when_the_screen_cannot_be_read() {
  local args out
  space_made demo
  stub_core
  core_terminals ABC-122:t1
  hc_term t1 working
  for args in '' --json; do
    # shellcheck disable=SC2086
    if out=$("$E" task screen demo ABC-122 $args 2>&1); then fail "task screen $args exited zero with no screen to read: $out"; fi
    [ "$out" = "ocnus: Herdr's hc could not read the screen of t1, the terminal of ABC-122's agent in the tab ABC-122, which may have closed since." ] ||
      fail "task screen $args did not say the screen could not be read: $out"
  done
}

# It takes a space and a card, alone or with --json, and says how to run it
# otherwise. It refuses a card that is no card ID and a space that is not
# there, and stops, saying why, when hc is not installed, reading no screen.
case_task_screen_says_how_to_run_it() {
  local args out
  space_made demo
  for args in 'demo' 'demo ABC-122 ABC-123' 'demo ABC-122 --all' 'demo ABC-122 --end 1'; do
    # shellcheck disable=SC2086
    if out=$("$E" task screen $args 2>&1); then fail "task screen $args exited zero: $out"; fi
    case $out in *'usage: ocnus task screen <space> <card> [--json]'*) ;;
      *) fail "task screen $args did not say how to run it: $out" ;;
    esac
  done
  if out=$("$E" task screen demo 'ABC 122' 2>&1); then fail "a card that is no card ID exited zero: $out"; fi
  case $out in "ocnus: 'ABC 122' is not a card ID like ABC-122."*) ;; *) fail "did not refuse a card that is no card ID: $out" ;; esac
  if out=$("$E" task screen nowhere ABC-122 2>&1); then fail "a space that is not there exited zero: $out"; fi
  case $out in "ocnus: no space called 'nowhere'."*) ;; *) fail "did not refuse a space that is not there: $out" ;; esac
  hide_cmd hc
  if out=$("$E" task screen demo ABC-122 2>&1); then fail "exited zero with no hc: $out"; fi
  [ "$out" = "ocnus: Herdr's hc is not installed, so ABC-122's tab could not be found, and no screen was read." ] ||
    fail "did not say hc is not installed: $out"
}
