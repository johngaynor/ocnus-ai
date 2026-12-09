# Tests for writing a card up with `task new`: the write-up agent it starts
# in the card's tab, with the Herdr app open or closed, the harness it takes
# from the env file, its check of the card with Linear, the quick path, and
# a quick card its build step hands back for the full write-up. Sourced by
# test/run.sh.

# What the task areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/task.sh"
# And what the Linear areas share, for the change task new --quick sends:
# sent_body, fresh_answers, question_cost, REJECTED.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/linear.sh"

# --- tasks: writing a card up -----------------------------------------------

case_task_new_starts_an_agent() {
  card_demo
  "$E" task new demo ABC-122 >/dev/null || fail "task new exited non-zero"
  call=$(last_call)
  # The argv ends with the session ID, which is new at each start, so the
  # call is matched with the one it holds.
  sid=$(printf '%s' "$call" | sed -n 's/.*"--session-id=\([0-9a-f-]*\)".*/\1/p')
  case $call in
    "do tab.new {\"name\":\"ABC-122\",\"folder\":\"$P/demo\",\"argv\":[\"env\",\"-u\",\"ANTHROPIC_API_KEY\",\"-u\",\"ANTHROPIC_AUTH_TOKEN\",\"claude\",\"--agent=ocnus-write-up\",\"--strict-mcp-config\",\"--mcp-config=$REPO/agents/linear-mcp.json\",\"--model=opus\",\"--effort=xhigh\",$(usage_settings_json demo ABC-122 write-up subscription),\"--session-id=$sid\"],\"task\":\""*"\"}") ;;
    *) fail "wrong last call: $call" ;;
  esac
  # The first message has several lines; the call must still be one line of JSON.
  [ "$(tab_calls)" = 1 ] || fail "expected one tab.new line, got $(tab_calls)"
  printf '%s' "${call#do tab.new }" | jq -e '.task | contains("\n")' >/dev/null 2>&1 ||
    fail "the call is not valid JSON with a task of several lines: $call"
  for want in "Linear card ABC-122" sdlc-define sdlc-plan sdlc-breakdown "ocnus task start demo ABC-122"; do
    case $call in *"$want"*) ;; *) fail "the first message does not mention '$want': $call" ;; esac
  done
  case $call in *"{card}"* | *"{space}"*) fail "a placeholder was left in the first message: $call" ;; esac
  grep -qF "do space.new {\"name\":\"demo\",\"folder\":\"$P/demo\"}" <<<"$(sed '$d' "$TMP/herdr-calls.log")" ||
    fail "did not make the space before the tab: $(cat "$TMP/herdr-calls.log")"
  # The app opened the tab, so herdr-core starts no agent of its own, and the
  # tab's terminal, which tab.new names, gets ocnus's labels once.
  [ "$(hc_runs)" = 0 ] || fail "started an agent in herdr-core too: $(hc_calls)"
  [ "$(hc_calls | grep '^label ')" = 'label t9 ocnus.space=demo ocnus.card=ABC-122 ocnus.tab=ABC-122' ] ||
    fail "did not label the tab's terminal once: $(hc_calls)"
}

case_task_new_takes_a_lowercase_card() {
  card_demo
  "$E" task new demo abc-122 >/dev/null || fail "task new exited non-zero"
  case $(last_call) in *'"name":"ABC-122"'*"Linear card ABC-122"*) ;; *) fail "did not use the card's usual form: $(last_call)" ;; esac
}

case_task_new_makes_no_task_folder() {
  card_demo
  "$E" task new demo ABC-122 >/dev/null || fail "task new exited non-zero"
  [ ! -e "$P/demo/tasks" ] || fail "made a tasks folder"
}

# task new asks Linear who holds the card before it opens anything: a card
# mac-b holds, which it took nothing from here, gets no tab and no row, and
# nothing is written in Linear. Nor does a card handed over from here, which
# mac-b took, while its run there has not ended.
case_task_new_stops_at_a_card_another_machine_holds() {
  card_demo
  local out
  printf 'step: define\nstatus: done\nnext: plan\nsummary: Done.\n' | "$E" task handoff demo ABC-9 >/dev/null ||
    fail "could not make the hand-off store"
  held_by_b ABC-122
  linear_answers "$(card_answer ABC-122 X feat)"
  out=$("$E" task new demo ABC-122 2>&1) && fail "task new exited zero for a card mac-b holds: $out"
  case $out in *"$(held_says ABC-122) Nothing was started.") ;; *) fail "did not say mac-b holds the card: $out" ;; esac
  [ "$(tab_calls)" = 0 ] && [ "$(hc_runs)" = 0 ] || fail "opened a tab or started an agent: $(cat "$TMP/herdr-calls.log")"
  [ "$(store_q "select count(*) from handoffs where card = 'ABC-122'")" = 0 ] || fail "recorded a row of ABC-122's"
  [ -z "$(attachments_sent)" ] || fail "wrote in Linear: $(attachments_sent)"
  store_q "insert into handoffs (at, space, card, step, status, summary)
    values ('2026-12-08T09:00:00Z', 'demo', 'ABC-122', 'handover', 'done', 'Handed over by mac-a.')" >/dev/null
  taken_by_b ABC-122
  linear_afresh
  out=$("$E" task new demo ABC-122 2>&1) && fail "task new exited zero for a card handed over from here: $out"
  case $out in
    *'ABC-122 was handed over to another machine, so this machine leaves it alone until it is picked up here again with task pickup (see: ocnus task log demo ABC-122). Nothing was started.') ;;
    *) fail "did not say the card was handed over: $out" ;;
  esac
  [ "$(tab_calls)" = 0 ] && [ "$(hc_runs)" = 0 ] || fail "opened a tab or started an agent for a card handed over: $(cat "$TMP/herdr-calls.log")"
  [ "$(store_q "select count(*) from handoffs where card = 'ABC-122'")" = 1 ] || fail "recorded more of ABC-122"
}

case_task_new_selects_an_open_space() {
  card_demo
  cat > "$TMP/herdr-ls.json" <<EOF
{
  "spaces": [
    {
      "id": "spcmine",
      "name": "demo",
      "folder": "$P/demo",
      "tabs": []
    }
  ],
  "recent": []
}
EOF
  "$E" task new demo ABC-122 >/dev/null || fail "task new exited non-zero"
  grep -qF 'do space.select {"id":"spcmine"}' "$TMP/herdr-calls.log" || fail "did not select the open space"
  grep -q 'space.new' "$TMP/herdr-calls.log" && fail "made a second space"
  case $(last_call) in "do tab.new "*) ;; *) fail "the tab was not opened last: $(last_call)" ;; esac
}

# With --no-focus, as the card list and the Cards panel run it while the
# Dashboard shows, Herdr keeps showing what it shows: nothing is selected,
# and the card's tab opens in the space's own Herdr space, named by its id,
# with focus false, as it opens without the option but for those two. When
# Herdr has no space open for the space, one is made with focus false too,
# and the tab goes in the one made. The option goes anywhere after the
# space, with --quick too.
case_task_new_no_focus_keeps_the_shown_space() {
  card_demo
  cat > "$TMP/herdr-ls.json" <<EOF
{
  "spaces": [
    {
      "id": "spcmine",
      "name": "demo",
      "folder": "$P/demo",
      "tabs": []
    }
  ],
  "recent": []
}
EOF
  local call shown
  out=$("$E" task new demo ABC-122 --no-focus 2>&1) || fail "task new --no-focus exited non-zero: $out"
  ! grep -q 'space\.\(select\|new\)' "$TMP/herdr-calls.log" ||
    fail "selected or made a space with --no-focus: $(cat "$TMP/herdr-calls.log")"
  call=$(last_call)
  case $call in "do tab.new "*) ;; *) fail "the tab was not opened last: $call" ;; esac
  shown=$(printf '%s' "${call#do tab.new }" | jq -c '[.name, .space, .focus, .folder, .argv[5]]' 2>&1)
  [ "$shown" = "[\"ABC-122\",\"spcmine\",false,\"$P/demo\",\"claude\"]" ] ||
    fail "did not open the tab in the space's Herdr space with focus false: $call"
  [ "$(hc_calls | grep '^label ')" = 'label t9 ocnus.space=demo ocnus.card=ABC-122 ocnus.tab=ABC-122' ] ||
    fail "did not label the tab's terminal: $(hc_calls)"
  case $out in *"Started ABC-122 in the space for 'demo'"*) ;; *) fail "did not say it started the card: $out" ;; esac

  rm "$TMP/herdr-ls.json"
  : > "$TMP/herdr-calls.log"
  out=$("$E" task new demo --no-focus ABC-123 --quick 2>&1) || fail "task new --no-focus --quick exited non-zero: $out"
  grep -qxF "do space.new {\"name\":\"demo\",\"folder\":\"$P/demo\",\"focus\":false}" "$TMP/herdr-calls.log" ||
    fail "did not make the space's Herdr space with focus false: $(cat "$TMP/herdr-calls.log")"
  ! grep -q 'space\.select' "$TMP/herdr-calls.log" || fail "selected a space: $(cat "$TMP/herdr-calls.log")"
  call=$(last_call)
  case $call in "do tab.new "*) ;; *) fail "the tab was not opened last: $call" ;; esac
  shown=$(printf '%s' "${call#do tab.new }" | jq -c '[.name, .space, .focus]' 2>&1)
  [ "$shown" = '["ABC-123","spnew",false]' ] || fail "did not open the tab in the space it made, with focus false: $call"
  case $call in *sdlc-quick*) ;; *) fail "--quick was lost beside --no-focus: $call" ;; esac
}

# Herdr has the space's Herdr space open, spcmine, listed on several lines,
# as the app lists it, and the stand-in hc says the terminal tc, which
# HC_TERMINAL_ID names to every command run in it, has the labels $1, a JSON
# object, or knows no tc with none.
#   from_terminal [<labels>]
from_terminal() {
  cat > "$TMP/herdr-ls.json" <<EOF
{
  "spaces": [
    {
      "id": "spcmine",
      "name": "demo",
      "folder": "$P/demo",
      "tabs": []
    }
  ],
  "recent": []
}
EOF
  rm -f "$TMP/hc-get-tc.json"
  [ -z "${1:-}" ] || printf '{"address":"tc","state":"live","labels":%s}\n' "$1" > "$TMP/hc-get-tc.json"
  : > "$TMP/herdr-calls.log"
}

# Run in a chat's terminal, as a chat runs it, `task new` opens the tab as
# --no-focus does, though the chat left the option out: nothing is selected
# or made, and the tab opens in the space's own Herdr space with focus false.
# A chat is any terminal labelled ocnus.brainstorm, whatever its value: a
# space's chat, the Dashboard's, and an Orchestrate chat (LAB-379), which
# keeps the label and adds its kind. --quick is kept beside it.
case_task_new_from_a_chat_keeps_the_shown_space() {
  card_demo
  local labels card call shown quick
  for labels in \
      '{"ocnus.brainstorm":"demo","ocnus.brainstorm.chat":"ch1","ocnus.tab":"brainstorm: new"}' \
      '{"ocnus.brainstorm":"_dashboard","ocnus.brainstorm.chat":"ch2","ocnus.tab":"brainstorm: new"}' \
      '{"ocnus.brainstorm":"demo","ocnus.brainstorm.kind":"orchestrate","ocnus.brainstorm.chat":"ch3"}'; do
    case $labels in *_dashboard*) card=ABC-123 quick=--quick ;; *orchestrate*) card=ABC-124 quick='' ;; *) card=ABC-122 quick='' ;; esac
    from_terminal "$labels"
    out=$(HC_TERMINAL_ID=tc "$E" task new demo "$card" $quick 2>&1) || { fail "task new from $labels exited non-zero: $out"; continue; }
    ! grep -q 'space\.\(select\|new\)' "$TMP/herdr-calls.log" ||
      fail "selected or made a space from the chat $labels: $(cat "$TMP/herdr-calls.log")"
    call=$(last_call)
    case $call in "do tab.new "*) ;; *) fail "the tab was not opened last from $labels: $call"; continue ;; esac
    shown=$(printf '%s' "${call#do tab.new }" | jq -c '[.name, .space, .focus]' 2>&1)
    [ "$shown" = "[\"$card\",\"spcmine\",false]" ] ||
      fail "did not open the tab in the space's Herdr space with focus false from $labels: $call"
    [ -z "$quick" ] || case $call in *sdlc-quick*) ;; *) fail "--quick was lost from the chat: $call" ;; esac
    case $out in *"Started $card in the space for 'demo'"*) ;; *) fail "did not say it started $card: $out" ;; esac
  done
}

# Run anywhere but a chat, `task new` without --no-focus has Herdr show the
# new tab, as it always has: in a card's agent's terminal, labelled with its
# space and card, and in a terminal hc does not know, it selects the space's
# Herdr space and opens the tab with no focus false.
case_task_new_from_an_agent_shows_the_tab() {
  card_demo
  local labels card call
  for labels in '{"ocnus.space":"demo","ocnus.card":"ABC-100","ocnus.tab":"abc-100-fix-it"}' ''; do
    card=ABC-122
    [ -n "$labels" ] || card=ABC-123
    from_terminal "$labels"
    out=$(HC_TERMINAL_ID=tc "$E" task new demo "$card" 2>&1) || { fail "task new from '$labels' exited non-zero: $out"; continue; }
    grep -qxF 'do space.select {"id":"spcmine"}' "$TMP/herdr-calls.log" ||
      fail "did not select the space from '$labels': $(cat "$TMP/herdr-calls.log")"
    call=$(last_call)
    case $call in "do tab.new "*) ;; *) fail "the tab was not opened last from '$labels': $call"; continue ;; esac
    case $call in *'"focus":false'*) fail "opened the tab with focus false from '$labels': $call" ;; esac
  done
}

# Nothing is started for any of these. The last is a branch, which is what
# `task start` takes, so the message points there.
case_task_new_refuses_a_bad_card() {
  card_demo
  for c in "" 122 abc abc- -122 "abc 122" abc_122 ABC-12x 'ABC-1"2' feat/abc-122-x; do
    "$E" task new demo "$c" >/dev/null 2>"$TMP/err" && fail "accepted the card '$c'"
    case $c in
      */*) grep -q 'ocnus task start demo' "$TMP/err" || fail "did not point the branch '$c' to task start: $(cat "$TMP/err")" ;;
    esac
  done
  [ "$(tab_calls)" = 0 ] || fail "opened a tab for a refused card"
}

case_task_new_refuses_unknown_space() {
  card_demo
  "$E" task new nope ABC-122 >/dev/null 2>&1 && fail "accepted a space that does not exist"
  [ ! -e "$P/nope" ] || fail "made a space folder"
  [ "$(tab_calls)" = 0 ] || fail "opened a tab"
}

case_task_new_needs_the_skills_linked() {
  "$E" space new demo >/dev/null
  stub claude
  stub_core
  "$E" task new demo ABC-122 >/dev/null 2>"$TMP/err" && fail "started an agent with no skills linked"
  grep -q 'ocnus update' "$TMP/err" || fail "did not say how to link the skills: $(cat "$TMP/err")"
  [ "$(tab_calls)" = 0 ] || fail "opened a tab"
}

case_task_new_needs_a_harness() {
  "$E" install >/dev/null
  "$E" space new demo >/dev/null
  stub_core
  : > "$TMP/herdr-calls.log"
  "$E" task new demo ABC-122 >/dev/null 2>"$TMP/err" && fail "exited zero with no harness on PATH"
  grep -q 'OCNUS_HARNESS' "$TMP/err" || fail "did not name the setting: $(cat "$TMP/err")"
  [ "$(tab_calls)" = 0 ] || fail "opened a tab"
}

# Another harness starts as it always has: no profile, and none needed.
case_task_new_honors_the_harness_setting() {
  card_demo
  stub codex
  rm "$AG/ocnus-write-up.md"
  # Nor are the profiles' settings read: a broken file does not stop it.
  echo 'not json' > "$HOME/.config/ocnus/settings.json"
  OCNUS_HARNESS=codex "$E" task new demo ABC-122 >/dev/null || fail "task new exited non-zero"
  case $(last_call) in *'"argv":["codex"],'*) ;; *) fail "did not start the chosen harness alone: $(last_call)" ;; esac
}

# claude starts with the write-up profile, so without it nothing is started.
case_task_new_needs_the_write_up_profile_linked() {
  card_demo
  rm "$AG/ocnus-write-up.md"
  "$E" task new demo ABC-122 >/dev/null 2>"$TMP/err" && fail "started an agent with no write-up profile linked"
  grep -q ocnus-write-up "$TMP/err" && grep -q 'ocnus update' "$TMP/err" ||
    fail "did not say the write-up profile is missing: $(cat "$TMP/err")"
  [ "$(tab_calls)" = 0 ] || fail "opened a tab"
  ! grep -q '^do space\.' "$TMP/herdr-calls.log" || fail "showed the space first: $(cat "$TMP/herdr-calls.log")"
}

# An app that answers with no layout, as with its window closed, is no reason
# to stop: herdr-core runs the agent.
case_task_new_runs_with_the_app_closed() {
  card_demo
  printf '#!/usr/bin/env bash\necho "$*" >> "%s"\nexit 0\n' "$TMP/herdr-calls.log" > "$TMP/bin/herdr-app"
  "$E" task new demo ABC-122 >"$TMP/out" 2>"$TMP/err" || fail "exited non-zero with the app closed: $(cat "$TMP/err")"
  ! grep -q 'not running' "$TMP/out" "$TMP/err" || fail "said something is not running: $(cat "$TMP/out" "$TMP/err")"
  [ "$(tab_calls)" = 0 ] || fail "opened a tab"
  [ "$(hc_runs)" = 1 ] || fail "did not start the agent in herdr-core: $(hc_calls)"
}

# --- tasks: writing a card up with the Herdr app closed ---------------------

case_task_new_starts_in_herdr_core() {
  card_demo; app_closed
  out=$(SHELL=/bin/zsh "$E" task new demo ABC-122 2>"$TMP/err") || fail "task new exited non-zero: $(cat "$TMP/err")"
  [ "$(hc_runs)" = 1 ] || fail "expected one hc run, got $(hc_runs): $(hc_calls)"
  [ "$(tab_calls)" = 0 ] || fail "asked the closed app for a tab: $(cat "$TMP/herdr-calls.log")"
  ! grep -q '^do ' "$TMP/herdr-calls.log" || fail "asked the closed app to do something: $(cat "$TMP/herdr-calls.log")"
  local opts want flag
  opts=$(hc_run_opts)
  for flag in --bg --keep --no-parent --json; do
    jq -e --arg f "$flag" 'index($f) != null' <<< "$opts" >/dev/null || fail "hc run has no $flag: $opts"
  done
  jq -e --arg d "$P/demo" '.[index("--cwd") + 1] == $d' <<< "$opts" >/dev/null ||
    fail "hc run is not in the space's folder: $opts"
  for want in ocnus.space=demo ocnus.card=ABC-122 ocnus.tab=ABC-122; do
    [ "$(hc_run_label "${want%%=*}")" = "${want#*=}" ] || fail "no label $want: $opts"
  done
  grep -Eqx "sp$HEX32" <<<"$(hc_run_label herdr.space)" || fail "herdr.space is not an id of Herdr's form: $opts"
  grep -Eqx "tb$HEX32" <<<"$(hc_run_label herdr.tab)" || fail "herdr.tab is not an id of Herdr's form: $opts"
  # The wrapper Herdr's tab.new puts around an argv, then env's words, the
  # harness, its profile's flags, the settings and the first message, as
  # case_task_new_starts_an_agent has them.
  want=$(jq -cn --arg mcp "--mcp-config=$REPO/agents/linear-mcp.json" --arg msg "$(first_message ABC-122)" \
    --arg usage "$(usage_settings demo ABC-122 write-up subscription)" \
    '["/bin/zsh", "-lic", "\"$@\"; exec \"$0\" -li", "/bin/zsh",
      "env", "-u", "ANTHROPIC_API_KEY", "-u", "ANTHROPIC_AUTH_TOKEN",
      "claude", "--agent=ocnus-write-up", "--strict-mcp-config", $mcp, "--model=opus", "--effort=xhigh", $usage, $msg]')
  [ "$(hc_run_argv)" = "$want" ] || fail "wrong command: $(hc_run_argv)"
  start_logged ABC-122 || fail "the start was not recorded: $("$E" task log demo ABC-122 2>&1)"
  case $out in *herdr-core*'hc attach t9'*) ;; *) fail "did not say where the agent is, and how to see it: $out" ;; esac
  ! grep -q 'not running' "$TMP/err" || fail "said something is not running: $(cat "$TMP/err")"
}

# With no SHELL, the login shell around the argv is /bin/sh. Bash fills in a
# SHELL that is not set at all, from the login shell, so it is set empty here.
case_task_new_starts_in_herdr_core_with_no_shell() {
  card_demo; app_closed
  SHELL= "$E" task new demo ABC-122 >/dev/null || fail "task new exited non-zero"
  jq -e '.[0] == "/bin/sh" and .[3] == "/bin/sh" and .[4] == "env" and .[9] == "claude"' <<< "$(hc_run_argv)" >/dev/null ||
    fail "did not run the argv in /bin/sh: $(hc_run_argv)"
}

# The write-up agent runs on the Claude subscription: either variable would put
# claude on the API instead. The tab's login shell reads the human's profile,
# which can export them, before it runs the argv, so the argv starts claude
# through env, which leaves them out. With the app open, tab.new's argv starts
# with env's words. With it closed, the argv herdr-core runs, from env on, is
# run with both exported, as such a profile would leave them, and the agent
# sees neither; from claude on, it sees both.
case_task_new_leaves_anthropic_keys_out() {
  card_demo
  agent_stub claude
  "$E" task new demo ABC-122 >/dev/null || fail "task new exited non-zero"
  [ "$(tab_argv | jq -c '.[:6]')" = "$NO_ANTHROPIC" ] ||
    fail "the tab does not start claude through env without the Anthropic variables: $(tab_argv)"
  app_closed
  "$E" task new demo ABC-123 >/dev/null || fail "task new exited non-zero with the app closed"
  # Nothing is run without them: the argv before env is the login shell.
  jq -e --argjson want "$NO_ANTHROPIC" 'index("env") as $i | $i != null and .[$i:$i + 6] == $want' \
    <<< "$(hc_run_argv)" >/dev/null || {
    fail "herdr-core does not start claude through env without the Anthropic variables: $(hc_run_argv)"
    return
  }
  local cmd
  eval "cmd=($(hc_run_argv | jq -r '.[index("env"):] | @sh'))"
  # shellcheck disable=SC2016
  ANTHROPIC_API_KEY=sk-ant-made-up ANTHROPIC_AUTH_TOKEN=made-up-token sh -c '"$@"' sh "${cmd[@]}" ||
    fail "the agent's command exited non-zero"
  [ "$(cat "$TMP/agent-anthropic" 2>/dev/null)" = 'unset|unset' ] ||
    fail "the agent was started with the Anthropic variables: $(cat "$TMP/agent-anthropic" 2>/dev/null)"
  # shellcheck disable=SC2016
  ANTHROPIC_API_KEY=sk-ant-made-up ANTHROPIC_AUTH_TOKEN=made-up-token sh -c '"$@"' sh "${cmd[@]:5}" ||
    fail "claude's own command exited non-zero"
  [ "$(cat "$TMP/agent-anthropic" 2>/dev/null)" = 'sk-ant-made-up|made-up-token' ] ||
    fail "the agent stub did not see the variables claude alone is given: $(cat "$TMP/agent-anthropic" 2>/dev/null)"
}

# The new terminal goes in the Herdr space the space's terminals are in, so
# that the app shows them together: the one a terminal labelled with the space
# has, else the one a terminal in the space's folder has.
case_task_new_reuses_the_spaces_herdr_id() {
  card_demo; app_closed
  local mine=sp11111111111111111111111111111111 other=sp22222222222222222222222222222222
  local inside=sp33333333333333333333333333333333 near=sp44444444444444444444444444444444 t
  # A terminal of another space, one in a folder whose name starts with the
  # space's, one in a folder above it, and one in a task's worktree.
  jq -n --arg dir "$P/demo" --arg tmp "$TMP" '{terminals: [
    {address: "t1", cwd: "/elsewhere", labels: {"ocnus.space": "other"}},
    {address: "t2", cwd: ($dir + "2")},
    {address: "t3", cwd: $tmp},
    {address: "t4", cwd: ($dir + "/tasks/abc-1-x/api")}]}' > "$TMP/hc-ls.json"
  for t in t1:$other t2:$near t3:$near t4:$inside; do
    printf '{"address":"%s","labels":{"herdr.space":"%s","herdr.tab":"tb1"}}\n' "${t%%:*}" "${t#*:}" > "$TMP/hc-get-${t%%:*}.json"
  done
  "$E" task new demo ABC-122 >/dev/null || fail "task new exited non-zero"
  [ "$(hc_run_label herdr.space)" = "$inside" ] ||
    fail "did not take the Herdr space of the terminal in the space's folder: $(hc_run_label herdr.space)"
  # A live terminal labelled for demo comes first. One labelled for demo
  # with no herdr.space of its own is passed over.
  jq '.terminals = [{address: "t5", cwd: "/somewhere", labels: {"ocnus.space": "demo"}},
                    {address: "t6", cwd: "/somewhere", labels: {"ocnus.space": "demo"}}] + .terminals' \
    "$TMP/hc-ls.json" > "$TMP/hc-ls.new" && mv "$TMP/hc-ls.new" "$TMP/hc-ls.json"
  printf '{"address":"t5","labels":{"ocnus.space":"demo"}}\n' > "$TMP/hc-get-t5.json"
  printf '{"address":"t6","labels":{"ocnus.space":"demo","herdr.space":"%s"}}\n' "$mine" > "$TMP/hc-get-t6.json"
  "$E" task new demo ABC-123 >/dev/null || fail "task new exited non-zero"
  [ "$(hc_run_label herdr.space)" = "$mine" ] ||
    fail "did not take the Herdr space of the terminal labelled for demo: $(hc_run_label herdr.space)"
  grep -qx 'ls --json --label ocnus.space=demo' <<<"$(hc_calls)" || fail "did not ask for demo's terminals by label: $(hc_calls)"
  # With none, the id is a new one.
  rm "$TMP/hc-ls.json"
  "$E" task new demo ABC-124 >/dev/null || fail "task new exited non-zero"
  case $(hc_run_label herdr.space) in "$mine" | "$inside" | "$near" | "$other") fail "reused an id with no terminals" ;; esac
  grep -Eqx "sp$HEX32" <<<"$(hc_run_label herdr.space)" || fail "the new herdr.space is not of Herdr's form: $(hc_run_label herdr.space)"
}

# herdr-core stopped: task new starts it, then goes on, with the app open or
# closed.
case_task_new_starts_herdr_core() {
  card_demo; : > "$TMP/core-stopped"
  out=$("$E" task new demo ABC-122 2>"$TMP/err") || fail "task new exited non-zero: $(cat "$TMP/err")"
  grep -qx 'server start' <<<"$(hc_calls)" || fail "did not start herdr-core: $(hc_calls)"
  [ ! -e "$TMP/core-stopped" ] || fail "herdr-core is still stopped"
  [ "$(tab_calls)" = 1 ] || fail "opened no tab once herdr-core was started"
  case $out in *"Started herdr-core"*) ;; *) fail "did not say it started herdr-core: $out" ;; esac
  : > "$TMP/core-stopped"; app_closed; : > "$TMP/hc-calls.log"
  "$E" task new demo ABC-123 >/dev/null 2>"$TMP/err" || fail "task new exited non-zero with the app closed: $(cat "$TMP/err")"
  [ "$(hc_calls | grep -E '^(server start|run )' | cut -d' ' -f1 | tr '\n' ' ')" = 'server run ' ] ||
    fail "did not start herdr-core, then the agent: $(hc_calls)"
}

# Run from inside a Claude Code session, as an agent runs it, task new hands
# hc and herdr-app none of the session's variables. herdr-core, which it
# starts here, would keep them for every terminal it runs, and a claude that
# sees CLAUDE_CODE_CHILD_SESSION saves no transcript. With herdr-core
# stopped, with the app open, then closed.
case_task_new_leaves_claude_variables_out_of_herdr() {
  in_claude_session
  card_demo; : > "$TMP/core-stopped"; env_logs_afresh
  "$E" task new demo ABC-122 >/dev/null 2>"$TMP/err" || fail "task new exited non-zero: $(cat "$TMP/err")"
  local calls want
  calls=$(env_calls hc | tr '\n' ',')
  for want in 'server status' 'server start' 'label t9'; do
    case ",$calls" in *",$want,"*) ;; *) fail "hc was not asked for $want with the app open: $calls" ;; esac
  done
  calls=$(env_calls herdr | tr '\n' ',')
  for want in status 'do space.new' 'do tab.new'; do
    case ",$calls" in *",$want,"*) ;; *) fail "herdr-app was not asked for $want with the app open: $calls" ;; esac
  done
  saw_no_session hc "app open"
  saw_no_session herdr "app open"
  : > "$TMP/core-stopped"; app_closed; env_logs_afresh
  "$E" task new demo ABC-123 >/dev/null 2>"$TMP/err" || fail "task new exited non-zero with the app closed: $(cat "$TMP/err")"
  calls=$(env_calls hc | tr '\n' ',')
  for want in 'server status' 'server start' 'run --bg'; do
    case ",$calls" in *",$want,"*) ;; *) fail "hc was not asked for $want with the app closed: $calls" ;; esac
  done
  saw_no_session hc "app closed"
  saw_no_session herdr "app closed"
}

# herdr-core does not start: stop before anything is started, and say what hc
# said and how to start it. Never that Herdr is not running.
case_task_new_says_when_herdr_core_will_not_start() {
  card_demo; : > "$TMP/core-stopped"; : > "$TMP/core-wont-start"
  local closed
  for closed in no yes; do
    [ "$closed" = no ] || app_closed
    : > "$TMP/herdr-calls.log"; : > "$TMP/hc-calls.log"
    "$E" task new demo ABC-122 >"$TMP/out" 2>"$TMP/err"
    [ "$?" = 1 ] || fail "did not exit 1 when herdr-core would not start (app closed: $closed)"
    grep -q 'herdr-core' "$TMP/err" && grep -q 'hc server start' "$TMP/err" ||
      fail "did not name herdr-core and hc server start: $(cat "$TMP/err")"
    grep -q 'address already in use' "$TMP/err" || fail "did not say what hc said: $(cat "$TMP/err")"
    ! grep -q 'Herdr is not running' "$TMP/out" "$TMP/err" || fail "said Herdr is not running: $(cat "$TMP/err")"
    [ "$(hc_runs)" = 0 ] || fail "started an agent in herdr-core: $(hc_calls)"
    [ "$(tab_calls)" = 0 ] || fail "opened a tab"
    ! grep -q '^do ' "$TMP/herdr-calls.log" || fail "asked the app to do something: $(cat "$TMP/herdr-calls.log")"
    ! start_logged ABC-122 || fail "recorded a start"
  done
}

# herdr-app and hc both come with Herdr, so either one missing is Herdr not
# installed: say how to install it, and start nothing.
case_task_new_without_herdr() {
  card_demo
  mkdir "$TMP/away"
  local gone c
  for gone in "herdr-app hc" hc herdr-app; do
    for c in $gone; do mv "$TMP/bin/$c" "$TMP/away/$c"; done
    : > "$TMP/herdr-calls.log"; : > "$TMP/hc-calls.log"
    "$E" task new demo ABC-122 >"$TMP/out" 2>"$TMP/err"
    [ "$?" = 1 ] || fail "did not exit 1 with no $gone"
    grep -qF 'curl -fsSL https://releases.herdr.dev/app/install.sh | sh' "$TMP/err" ||
      fail "did not give the install line with no $gone: $(cat "$TMP/err")"
    ! grep -q 'not running' "$TMP/out" "$TMP/err" || fail "said something is not running with no $gone: $(cat "$TMP/err")"
    [ ! -s "$TMP/herdr-calls.log" ] && [ ! -s "$TMP/hc-calls.log" ] ||
      fail "asked Herdr something with no $gone: $(cat "$TMP/herdr-calls.log" "$TMP/hc-calls.log")"
    ! start_logged ABC-122 || fail "recorded a start with no $gone"
    for c in $gone; do mv "$TMP/away/$c" "$TMP/bin/$c"; done
  done
}

case_task_new_says_when_the_tab_fails() {
  card_demo
  cat > "$TMP/bin/herdr-app" <<EOF
#!/usr/bin/env bash
echo "\$*" >> "$TMP/herdr-calls.log"
[ "\$1" = status ] && echo '  "layout": "test",'
[ "\$2" = tab.new ] && exit 1
exit 0
EOF
  "$E" task new demo ABC-122 >/dev/null 2>"$TMP/err" && fail "exited zero when the tab could not be opened"
  grep -q 'ABC-122' "$TMP/err" || fail "did not name the card: $(cat "$TMP/err")"
}

# A folder name with a quote and a space must still give valid JSON.
case_task_new_escapes_the_folder() {
  export OCNUS_HOME="$TMP/od\"d home"
  card_demo
  "$E" task new demo ABC-122 >/dev/null || fail "task new exited non-zero"
  case $(last_call) in
    *"\"folder\":\"$TMP/od\\\"d home/spaces/demo\""*) ;;
    *) fail "the folder was not escaped: $(last_call)" ;;
  esac
}

# The agent starts in the space's folder, so Claude Code has to trust it by
# then. `space new` does that; `task new` checks again.
case_task_new_trusts_before_the_tab_opens() {
  card_demo
  claude_state
  # A stub Herdr that notes whether the folder is trusted when a tab is asked for.
  cat > "$TMP/bin/herdr-app" <<EOF
#!/usr/bin/env bash
echo "\$*" >> "$TMP/herdr-calls.log"
[ "\$1" = status ] && echo '  "layout": "test",'
if [ "\$2" = tab.new ]; then
  jq -e --arg d "$P/demo" '.projects[\$d].hasTrustDialogAccepted == true' "$HOME/.claude.json" >/dev/null 2>&1 &&
    : > "$TMP/trusted-at-tab"
  echo '  "terminal": "t9"'
fi
exit 0
EOF
  "$E" task new demo ABC-122 >/dev/null || fail "task new exited non-zero"
  [ "$(tab_calls)" = 1 ] || fail "no tab was opened"
  [ -e "$TMP/trusted-at-tab" ] || fail "the tab was opened before the folder was trusted"
  no_trust_litter
}

case_task_new_leaves_trusted_claude_state_alone() {
  claude_state
  card_demo
  is_trusted "$P/demo" || fail "space new did not trust the folder"
  local before out
  before=$(ls -i "$HOME/.claude.json")
  out=$("$E" task new demo ABC-122) || fail "task new exited non-zero"
  [ "$(ls -i "$HOME/.claude.json")" = "$before" ] || fail "rewrote a state file that already trusts the folder"
  case $out in
    # The words of the two trust lines, not any note: another part of the CLI
    # may have a note of its own to print, as it does without sqlite3.
    *"Claude Code may ask to trust"* | *"Claude Code will not ask to trust"*)
      fail "spoke of trust when there was nothing to do: $out" ;;
  esac
}

# A space name that is a link leads to a folder ocnus did not make,
# perhaps a repo. ocnus answers only for folders it made.
case_task_new_does_not_trust_a_linked_space() {
  card_demo
  mv "$P/demo" "$TMP/elsewhere"
  ln -s "$TMP/elsewhere" "$P/demo"
  claude_state
  cp "$HOME/.claude.json" "$TMP/before"
  "$E" task new demo ABC-122 >/dev/null || fail "task new exited non-zero"
  [ "$(tab_calls)" = 1 ] || fail "no tab was opened"
  cmp -s "$HOME/.claude.json" "$TMP/before" ||
    fail "trusted a folder ocnus did not make: $(cat "$HOME/.claude.json")"
}

case_task_new_starts_when_trust_cannot_be_written() {
  card_demo
  printf '{broken' > "$HOME/.claude.json"
  local out
  out=$("$E" task new demo ABC-122) || fail "task new exited non-zero"
  [ "$(tab_calls)" = 1 ] || fail "no tab was opened"
  [ "$(cat "$HOME/.claude.json")" = '{broken' ] || fail "the state file changed"
  case $out in *"could not be updated"*) ;; *) fail "did not say why the folder is not trusted: $out" ;; esac
}

# --- tasks: the harness the env file names ----------------------------------

# ocnus's variables can be set in its env file. Herdr starts commands
# without a shell's exports, so the file is the only place a mod's run of
# `task new` can find them.
case_task_new_takes_the_harness_from_the_env_file() {
  card_demo; stub myharness
  echo 'OCNUS_HARNESS=myharness' > "$(env_file)"
  "$E" task new demo ABC-122 >/dev/null || fail "task new exited non-zero"
  case $(last_call) in
    *'"argv":["myharness"]'*) ;;
    *) fail "did not start the harness the env file names: $(last_call)" ;;
  esac
}

case_task_new_prefers_an_exported_harness_to_the_env_file() {
  card_demo; stub myharness; stub other
  echo 'OCNUS_HARNESS=myharness' > "$(env_file)"
  OCNUS_HARNESS=other "$E" task new demo ABC-122 >/dev/null || fail "task new exited non-zero"
  case $(last_call) in
    *'"argv":["other"]'*) ;;
    *) fail "did not start the exported harness: $(last_call)" ;;
  esac
}

# --- task new checks the card with Linear -----------------------------------

# What Linear answers when it has the card. NO_CARD, for when it has none, is
# in helpers/linear.sh.
HAS_CARD=$(card_answer ABC-122 'Export orders as CSV' feat)

# A mistyped card ID stops it before anything is opened, so no agent is left
# looking for a card that is not there.
case_task_new_refuses_a_card_linear_does_not_have() {
  card_demo; saved_key; stub_linear; linear_answers "$NO_CARD"
  out=$("$E" task new demo ABC-999 2>&1) && fail "exited zero for a card Linear does not have"
  case $out in *"Linear has no card ABC-999"*) ;; *) fail "did not say Linear has no such card: $out" ;; esac
  [ "$(tab_calls)" = 0 ] || fail "opened a tab: $(cat "$TMP/herdr-calls.log")"
  ! grep -q '^do space\.' "$TMP/herdr-calls.log" || fail "showed the space first: $(cat "$TMP/herdr-calls.log")"
}

# The card is looked up by its team's key and its number, as Linear keeps it.
case_task_new_starts_a_card_linear_has() {
  card_demo; saved_key; stub_linear; linear_answers "$HAS_CARD"
  "$E" task new demo abc-122 >/dev/null || fail "task new exited non-zero"
  [ "$(tab_calls)" = 1 ] || fail "expected one tab, got $(tab_calls)"
  [ "$(curl_count)" = 1 ] || fail "asked Linear $(curl_count) times, not once"
  case $(curl_calls) in
    *'"team":"ABC"'*'"number":122'*) ;;
    *) fail "did not ask for team ABC and number 122: $(curl_calls)" ;;
  esac
  # The stand-in answers the same whatever is asked, so the question itself is
  # checked: one card, of that team, with exactly that number.
  case $(curl_calls) in
    *'filter: {team: {key: {eq: $team}}, number: {eq: $number}}'*) ;;
    *) fail "did not filter on the team's key and the number: $(curl_calls)" ;;
  esac
}

# With no key saved, Linear is not asked, and the card starts as before: no
# note, even on a machine without curl.
case_task_new_asks_linear_nothing_without_a_key() {
  card_demo; stub_linear; linear_answers "$NO_CARD"
  out=$("$E" task new demo ABC-122 2>&1) || fail "task new exited non-zero: $out"
  [ "$(tab_calls)" = 1 ] || fail "expected one tab, got $(tab_calls)"
  [ "$(curl_count)" = 0 ] || fail "asked Linear with no key saved: $(curl_calls)"
  case $out in *"could not check"*) fail "printed a note with no key saved: $out" ;; esac
  hide_cmd curl
  out=$("$E" task new demo ABC-122 2>&1) || fail "task new exited non-zero without curl: $out"
  case $out in *"could not check"*) fail "printed a note with no key saved and no curl: $out" ;; esac
}

# An answer with no list of cards in it is not Linear saying it has none. Only
# something answering in Linear's place sends one, and the card starts.
case_task_new_starts_anyway_when_the_answer_lists_no_cards() {
  card_demo; saved_key; stub_linear
  for answer in '{"data":{}}' '{"data":{"issues":null}}' '{"data":{"issues":{"nodes":null}}}' '{"data":{"issues":{"nodes":{}}}}'; do
    linear_answers "$answer"; : > "$TMP/herdr-calls.log"
    out=$("$E" task new demo ABC-122 2>&1) || fail "stopped on the answer $answer: $out"
    [ "$(tab_calls)" = 1 ] || fail "opened no tab on the answer $answer"
    case $out in *"could not check ABC-122"*) ;; *) fail "did not say the card was not checked on $answer: $out" ;; esac
  done
}

case_task_new_starts_anyway_without_curl() {
  card_demo; saved_key; hide_cmd curl
  out=$("$E" task new demo ABC-122 2>&1) || fail "task new exited non-zero: $out"
  [ "$(tab_calls)" = 1 ] || fail "expected one tab, got $(tab_calls)"
  case $out in *"could not check ABC-122 with Linear: curl is not installed"*) ;; *) fail "did not say curl is missing: $out" ;; esac
}

case_task_new_starts_anyway_without_jq() {
  # The stand-in curl goes first on PATH, before jq is hidden. With a
  # settings file and no jq it stops (case_task_new_needs_jq_only_for_a_settings_file).
  card_demo; saved_key; stub_linear; hide_cmd jq
  rm "$HOME/.config/ocnus/settings.json"
  out=$("$E" task new demo ABC-122 2>&1) || fail "task new exited non-zero: $out"
  [ "$(tab_calls)" = 1 ] || fail "expected one tab, got $(tab_calls)"
  [ "$(curl_count)" = 0 ] || fail "asked Linear with no jq to read the answer: $(curl_calls)"
  case $out in *"could not check ABC-122 with Linear: jq is not installed"*) ;; *) fail "did not say jq is missing: $out" ;; esac
}

# Only a definite no stops it. When Linear cannot be asked, the card starts
# with a note: the network is no reason to keep an agent from starting.
case_task_new_starts_anyway_when_linear_is_out_of_reach() {
  card_demo; saved_key; stub_linear; echo 6 > "$TMP/linear/exit"
  out=$("$E" task new demo ABC-122 2>&1) || fail "task new exited non-zero: $out"
  [ "$(tab_calls)" = 1 ] || fail "expected one tab, got $(tab_calls)"
  case $out in *"could not check ABC-122"*) ;; *) fail "did not say the card was not checked: $out" ;; esac
  # The card has started, so advice to run it again would open a second agent.
  case $out in *"run this again"*) fail "said to run it again, though the card started: $out" ;; esac
  case $out in *..*) fail "the note has a doubled full stop: $out" ;; esac
}

case_task_new_starts_anyway_with_a_key_linear_rejects() {
  card_demo; saved_key; stub_linear
  linear_answers '{"errors":[{"message":"Authentication required, not authenticated","extensions":{"type":"authentication error"}}]}'
  linear_status 401
  out=$("$E" task new demo ABC-122 2>&1) || fail "task new exited non-zero: $out"
  [ "$(tab_calls)" = 1 ] || fail "expected one tab, got $(tab_calls)"
  case $out in *"could not check ABC-122"*rejected*) ;; *) fail "did not say why the card was not checked: $out" ;; esac
  case $out in *"$KEY"*) fail "printed the key: $out" ;; esac
}

# --- tasks: a quick card ----------------------------------------------------

# The first message task new --quick gives the write-up agent for the card $1.
quick_message() { sed -e "s/{card}/$1/g" -e "s/{space}/demo/g" "$REPO/prompts/task-quick.md"; }

# task new --quick starts the write-up agent as task new does: in the tab
# named after the card, in the space's folder, with the write-up profile on
# the write-up's model and effort, as a write-up session. Only its first
# message differs: the quick path's, which names sdlc-quick before any other
# skill. Its log starts with quick next, and it says the agent writes the
# card up on the quick path. --quick may come before the card too, and a
# card whose type Linear was not asked for takes it as well.
case_task_new_takes_the_quick_path() {
  card_demo
  linear_has_card ABC-1 'Say No orders yet on the empty orders page' fix
  local mcp="--mcp-config=$REPO/agents/linear-mcp.json" call task first
  "$E" task new demo ABC-1 --quick >"$TMP/out" 2>&1 || fail "task new --quick exited non-zero: $(cat "$TMP/out")"
  [ "$(tab_calls)" = 1 ] || fail "expected one tab, got $(tab_calls)"
  call=$(last_call | sed 's/^do tab\.new //')
  [ "$(jq -r '.name + " " + .folder' <<< "$call")" = "ABC-1 $P/demo" ] ||
    fail "the tab is not ABC-1 in the space's folder: $call"
  [ "$(tab_argv)" = "[\"env\",\"-u\",\"ANTHROPIC_API_KEY\",\"-u\",\"ANTHROPIC_AUTH_TOKEN\",\"claude\",\"--agent=ocnus-write-up\",\"--strict-mcp-config\",\"$mcp\",\"--model=opus\",\"--effort=xhigh\",$(usage_settings_json demo ABC-1 write-up subscription)]" ] ||
    fail "the quick path did not start the write-up agent as task new does: $(tab_argv)"
  [ "$(sessions_of ABC-1)" = "write-up claude $(cat "$TMP/tab-session")" ] ||
    fail "the agent's session is not recorded as a write-up session: $(sessions_of ABC-1)"
  task=$(jq -r '.task' <<< "$call")
  [ "$task" = "$(quick_message ABC-1)" ] || fail "the first message is not the quick path's: $task"
  first=$(grep -o 'sdlc-[a-z]*' <<< "$task" | head -n 1)
  [ "$first" = sdlc-quick ] || fail "the first message names $first first, not sdlc-quick: $task"
  case $task in *'Linear card ABC-1 '*'ocnus task start demo ABC-1'*) ;; *) fail "the first message does not name the card and its task start: $task" ;; esac
  grep -Eq '  new +done, then quick$' <<< "$(log_of ABC-1)" || fail "the log does not start with quick next: $(log_of ABC-1)"
  case $(cat "$TMP/out") in
    *'Started ABC-1 '*'The agent writes the card up on the quick path, then asks you to approve it.'*) ;;
    *) fail "did not say the agent writes the card up on the quick path: $(cat "$TMP/out")" ;;
  esac
  unset LINEAR_API_KEY
  : > "$TMP/herdr-calls.log"
  "$E" task new demo --quick ABC-2 >/dev/null 2>"$TMP/err" || fail "task new --quick before the card exited non-zero: $(cat "$TMP/err")"
  [ "$(last_call | sed 's/^do tab\.new //' | jq -r '.task')" = "$(quick_message ABC-2)" ] ||
    fail "--quick before the card did not give the quick path's first message: $(last_call)"
  grep -Eq '  new +done, then quick$' <<< "$(log_of ABC-2)" || fail "ABC-2's log does not start with quick next: $(log_of ABC-2)"
}

# A card with the quick label of the Flow group takes the quick path with a
# plain task new, as the card list's Start runs it, as --quick gives it: the
# quick path's first message, its log starting with quick next, and the
# terminal saying so. The label comes with the one question task new asks
# Linear anyway, and nothing is written to the card.
case_task_new_takes_the_quick_path_for_a_card_labelled_quick() {
  card_demo
  linear_has_card ABC-1 'Say No orders yet on the empty orders page' fix '' quick
  "$E" task new demo ABC-1 >"$TMP/out" 2>&1 || fail "task new exited non-zero for a card labelled quick: $(cat "$TMP/out")"
  [ "$(tab_calls)" = 1 ] || fail "expected one tab, got $(tab_calls)"
  case $(tab_argv) in *'"--agent=ocnus-write-up"'*) ;; *) fail "did not start the write-up agent: $(tab_argv)" ;; esac
  [ "$(last_call | sed 's/^do tab\.new //' | jq -r '.task')" = "$(quick_message ABC-1)" ] ||
    fail "the first message is not the quick path's: $(last_call)"
  grep -Eq '  new +done, then quick$' <<< "$(log_of ABC-1)" || fail "the log does not start with quick next: $(log_of ABC-1)"
  case $(cat "$TMP/out") in
    *'The agent writes the card up on the quick path, then asks you to approve it.'*) ;;
    *) fail "did not say the agent writes the card up on the quick path: $(cat "$TMP/out")" ;;
  esac
  [ "$(curl_count)" = 1 ] || fail "asked Linear $(curl_count) times, not once: $(curl_calls)"
  [ -z "$(changes_sent)" ] || fail "wrote to the card: $(changes_sent)"
}

# What the new row task new recorded for the card $1 has as its $2, summary
# or flags, as `task log --json` gives it, with null as nothing.
new_row() { "$E" task log demo "$1" --json | jq -r --arg f "$2" '[.steps[] | select(.step == "new")] | last | .[$f] // ""'; }

# The new row says which path task new took and what decided it, in the
# log under the row and in --json: the card's Flow label, --quick, or
# neither. A quick label outside the Flow group, or another label in it,
# decides nothing. --quick on a card with no Flow label puts the quick label
# on it, which the summary says too. With the labels read, the row has no
# flags.
case_task_new_says_on_its_row_what_decided_the_path() {
  card_demo
  local card want summary
  linear_has_card ABC-1 X feat
  for card in ABC-1 ABC-2 ABC-3 ABC-4 ABC-5 ABC-6; do
    case $card in
      ABC-1) fresh_answers "$(card_answer ABC-1 X feat '' quick)" ;;
      ABC-2) fresh_answers "$(card_answer ABC-2 X feat)" "$(flow_read ABC-2)" "$(flow_saved '{"name":"quick","parent":{"name":"Flow"}}')" ;;
      ABC-3) fresh_answers "$(card_answer ABC-3 X feat)" ;;
      ABC-4) fresh_answers "$(card_answer ABC-4 X feat '' quick)" ;;
      ABC-5) fresh_answers '{"data":{"issues":{"nodes":[{"identifier":"ABC-5","title":"X","labels":{"nodes":[{"name":"quick","parent":null},{"name":"quick","parent":{"name":"Speed"}}]},"parent":null}]}}}' ;;
      ABC-6) fresh_answers "$(card_answer ABC-6 X feat '' slow)" ;;
    esac
    case $card in
      ABC-2 | ABC-4) "$E" task new demo "$card" --quick >/dev/null 2>"$TMP/err" ;;
      *) "$E" task new demo "$card" >/dev/null 2>"$TMP/err" ;;
    esac || fail "task new $card exited non-zero: $(cat "$TMP/err")"
    case $card in
      ABC-1) want="Took the quick path, since the card's Flow label is quick." ;;
      ABC-2) want="Took the quick path, since task new was given --quick. Put the quick label of the Flow group on the card." ;;
      ABC-4) want="Took the quick path, since task new was given --quick and the card's Flow label is quick." ;;
      *) want="Took the full write-up, since neither the card's Flow label nor --quick asked for the quick path." ;;
    esac
    summary=$(new_row "$card" summary)
    [ "$summary" = "$want" ] || fail "$card's new row says '$summary', not '$want'"
    [ -z "$(new_row "$card" flags)" ] || fail "$card's new row has flags with its labels read: $(new_row "$card" flags)"
    case $(log_of "$card") in
      *'  new '*"    summary: $want"*) ;;
      *) fail "$card's log does not say under its new row what decided the path: $(log_of "$card")" ;;
    esac
  done
  for card in ABC-1 ABC-2 ABC-4; do
    grep -Eq '  new +done, then quick$' <<< "$(log_of "$card")" || fail "$card did not take the quick path: $(log_of "$card")"
  done
  for card in ABC-3 ABC-5 ABC-6; do
    start_logged "$card" || fail "$card did not take the full write-up: $(log_of "$card")"
  done
}

# When task new could not read the card's labels, its new row says why in
# its flags: no Linear key saved, a key Linear rejects, or Linear out of
# reach. The card takes the full write-up then, or the quick path with
# --quick, as its summary says, and with --quick the flags say too that the
# quick label was not written. With no key saved, the terminal stays as
# quiet as before, but for --quick: only the row says so.
case_task_new_says_on_its_row_why_it_could_not_read_the_labels() {
  card_demo
  local out flags
  out=$("$E" task new demo ABC-1 2>&1) || fail "task new exited non-zero with no key saved: $out"
  [ "$(new_row ABC-1 flags)" = "Could not read the card's labels in Linear: no Linear key is saved." ] ||
    fail "the row does not say no key is saved: $(new_row ABC-1 flags)"
  [ "$(new_row ABC-1 summary)" = "Took the full write-up, since neither the card's Flow label nor --quick asked for the quick path." ] ||
    fail "the row does not say it took the full write-up: $(new_row ABC-1 summary)"
  case $(log_of ABC-1) in
    *"    flags: Could not read the card's labels in Linear: no Linear key is saved."*) ;;
    *) fail "the log does not show why the labels were not read: $(log_of ABC-1)" ;;
  esac
  case $out in *"could not check"* | *"labels"*) fail "printed a note with no key saved: $out" ;; esac
  "$E" task new demo ABC-2 --quick >/dev/null 2>&1 || fail "task new --quick exited non-zero with no key saved"
  [ "$(new_row ABC-2 summary)" = "Took the quick path, since task new was given --quick." ] ||
    fail "the row does not say --quick decided it: $(new_row ABC-2 summary)"
  [ "$(new_row ABC-2 flags)" = "Could not read the card's labels in Linear: no Linear key is saved. Did not put the quick label of the Flow group on the card: no Linear key is saved." ] ||
    fail "the --quick row does not say no key is saved: $(new_row ABC-2 flags)"
  saved_key; stub_linear
  linear_answers '{"errors":[{"message":"Authentication required, not authenticated","extensions":{"type":"authentication error"}}]}'
  linear_status 401
  "$E" task new demo ABC-3 >/dev/null 2>&1 || fail "task new exited non-zero with a key Linear rejects"
  flags=$(new_row ABC-3 flags)
  [ "$flags" = "Could not read the card's labels in Linear: Linear rejected the key." ] ||
    fail "the row does not say Linear rejected the key: $flags"
  case $flags in *"$KEY"*) fail "the row holds the key: $flags" ;; esac
  rm -f "$TMP/linear/status"
  echo 6 > "$TMP/linear/exit"
  "$E" task new demo ABC-4 >/dev/null 2>&1 || fail "task new exited non-zero with Linear out of reach"
  flags=$(new_row ABC-4 flags)
  case $flags in
    "Could not read the card's labels in Linear: could not reach Linear"*.) ;;
    *) fail "the row does not say Linear is out of reach: $flags" ;;
  esac
  case $flags in *"run this again"* | *..) fail "the row's flags carry advice or a doubled full stop: $flags" ;; esac
  for out in ABC-1 ABC-3 ABC-4; do
    start_logged "$out" || fail "$out did not take the full write-up: $(log_of "$out")"
  done
}

# What task new --quick says of a quick label it did not write, for the
# reason $1: on the terminal, for the card $2, and on the card's new row.
unmarked_note() { printf '  note      did not put the quick label of the Flow group on %s in Linear: %s. It takes the quick path anyway.' "$2" "$1"; }
unmarked_flag() { printf 'Did not put the quick label of the Flow group on the card: %s.' "$1"; }

# task new --quick on a card with no Flow label puts the quick label of the
# Flow group on it in Linear, with the saved key, before the tab is asked
# for: the team's label, added alone, so that nothing comes off. The tab
# opens on the quick path, with no note on the label, and the new row's
# summary says the label was put on. Each question is within what Linear
# allows one to cost (question_cost). A card that has the label already is
# not changed, whether task new read it there or found it there as it went
# to put it on.
case_task_new_quick_puts_the_quick_label_on_the_card() {
  card_demo
  local fix='{"id":"abc-fix","name":"fix","parent":{"name":"Type"}}' n cost got
  linear_has_card ABC-1 X fix
  linear_answers "$(card_answer ABC-1 X fix)" "$(flow_read ABC-1 "$fix")" \
    "$(flow_saved '{"name":"fix","parent":{"name":"Type"}},{"name":"quick","parent":{"name":"Flow"}}')"
  # The stand-in app notes how many changes Linear had been sent when the
  # tab was asked for.
  mv "$TMP/bin/herdr-app" "$TMP/bin/herdr-app-stub"
  cat > "$TMP/bin/herdr-app" <<EOF
#!/usr/bin/env bash
[ "\${2:-}" != tab.new ] || grep -c issueUpdate "$TMP/curl-calls.log" > "$TMP/changes-at-tab"
exec "$TMP/bin/herdr-app-stub" "\$@"
EOF
  chmod +x "$TMP/bin/herdr-app"
  "$E" task new demo ABC-1 --quick >"$TMP/out" 2>&1 || fail "task new --quick exited non-zero: $(cat "$TMP/out")"
  [ "$(tab_calls)" = 1 ] || fail "expected one tab, got $(tab_calls)"
  [ "$(last_call | sed 's/^do tab\.new //' | jq -r '.task')" = "$(quick_message ABC-1)" ] ||
    fail "the first message is not the quick path's: $(last_call)"
  grep -Eq '  new +done, then quick$' <<< "$(log_of ABC-1)" || fail "the log does not start with quick next: $(log_of ABC-1)"
  [ "$(curl_count)" = 3 ] || fail "asked Linear $(curl_count) times, not 3: $(curl_calls)"
  got=$(sent_body 2 | jq -c '.variables | {type, group}' 2>&1)
  [ "$got" = '{"type":"quick","group":"Flow"}' ] || fail "did not look up the quick label of the Flow group: $(sent_body 2)"
  got=$(sent_body 3 | jq -c '.variables | {id, input}' 2>&1)
  [ "$got" = '{"id":"uuid-ABC-1","input":{"addedLabelIds":["abc-quick"]}}' ] ||
    fail "did not add the quick label alone: $got (all of it: $(sent_body 3))"
  [ "$(cat "$TMP/changes-at-tab" 2>/dev/null)" = 1 ] ||
    fail "the label was not written before the tab was asked for: $(cat "$TMP/changes-at-tab" 2>&1)"
  [ "$(new_row ABC-1 summary)" = "Took the quick path, since task new was given --quick. Put the quick label of the Flow group on the card." ] ||
    fail "the row does not say the label was put on: $(new_row ABC-1 summary)"
  [ -z "$(new_row ABC-1 flags)" ] || fail "the row has flags: $(new_row ABC-1 flags)"
  case $(cat "$TMP/out") in *'did not put the quick label'*) fail "said the label was not written: $(cat "$TMP/out")" ;; esac
  for n in 2 3; do
    if ! cost=$(sent_body "$n" | question_cost 2>&1); then
      fail "could not count what question $n costs: $cost"
    elif [ "$cost" -gt 10000 ]; then
      fail "question $n costs $cost points, over Linear's cap of 10000"
    fi
  done
  fresh_answers "$(card_answer ABC-2 X fix '' quick)"
  "$E" task new demo ABC-2 --quick >/dev/null 2>"$TMP/err" || fail "task new --quick exited non-zero for a card labelled quick: $(cat "$TMP/err")"
  [ "$(curl_count)" = 1 ] || fail "asked Linear more than for the card, which has the label: $(curl_calls)"
  fresh_answers "$(card_answer ABC-3 X fix)" "$(flow_read ABC-3 '{"id":"abc-quick","name":"quick","parent":{"name":"Flow"}}')"
  "$E" task new demo ABC-3 --quick >/dev/null 2>"$TMP/err" || fail "task new --quick exited non-zero: $(cat "$TMP/err")"
  [ -z "$(changes_sent)" ] || fail "changed a card that had the label by then: $(changes_sent)"
  [ -z "$(new_row ABC-3 flags)" ] || fail "ABC-3's row has flags: $(new_row ABC-3 flags)"
  grep -Eq '  new +done, then quick$' <<< "$(log_of ABC-3)" || fail "ABC-3 did not take the quick path: $(log_of ABC-3)"
}

# When task new --quick cannot put the quick label on the card, the card
# takes the quick path all the same, and the terminal's note and the new
# row's flags both say the label was not written, and why: no key saved,
# when Linear is asked nothing, a key Linear rejects at the change, a key
# that can only read, Linear out of reach by then, or no quick label in a
# Flow group, the team's or the workspace's, when they say how to make it.
# The summary does not say the label was put on.
case_task_new_quick_starts_when_the_label_cannot_be_written() {
  card_demo
  local card why out flags want
  out=$("$E" task new demo ABC-1 --quick 2>&1) || fail "task new --quick exited non-zero with no key saved: $out"
  [ "$(curl_count)" = 0 ] || fail "asked Linear with no key saved: $(curl_calls)"
  case $out in *"$(unmarked_note 'no Linear key is saved' ABC-1)"*) ;; *) fail "did not say the label was not written with no key: $out" ;; esac
  [ "$(new_row ABC-1 flags)" = "Could not read the card's labels in Linear: no Linear key is saved. $(unmarked_flag 'no Linear key is saved')" ] ||
    fail "the row does not say the label was not written with no key: $(new_row ABC-1 flags)"
  linear_has_card ABC-2 X fix
  for card in ABC-2 ABC-3 ABC-4 ABC-5; do
    rm -f "$TMP/linear/"*.status "$TMP/linear/exit-from"
    case $card in
      ABC-2) fresh_answers "$(card_answer ABC-2 X fix)" "$(flow_read ABC-2)" "$REJECTED"
             linear_status_at 3 401
             why='Linear rejected the key' ;;
      ABC-3) fresh_answers "$(card_answer ABC-3 X fix)" "$(flow_read ABC-3)" "$NO_WRITE"
             linear_status_at 3 400
             why='Linear answered with an error: Invalid scope: `write` required' ;;
      ABC-4) fresh_answers "$(card_answer ABC-4 X fix)" "$(flow_read ABC-4)"
             linear_gone_from 3
             why='could not reach Linear (curl: (6) Could not resolve host: api.linear.app)' ;;
      ABC-5) fresh_answers "$(card_answer ABC-5 X fix)" "$(flow_read ABC-5 '' none)"
             why="neither team ABC nor the workspace has a quick label in a label group called Flow. Make a label group called Flow with a label called quick in it, among team ABC's labels or the workspace's in Linear's settings" ;;
    esac
    : > "$TMP/herdr-calls.log"
    out=$("$E" task new demo "$card" --quick 2>&1) || fail "task new --quick exited non-zero for $card: $out"
    [ "$(tab_calls)" = 1 ] || fail "$card: expected one tab, got $(tab_calls)"
    [ "$(last_call | sed 's/^do tab\.new //' | jq -r '.task')" = "$(quick_message "$card")" ] ||
      fail "$card: the first message is not the quick path's: $(last_call)"
    grep -Eq '  new +done, then quick$' <<< "$(log_of "$card")" || fail "$card did not take the quick path: $(log_of "$card")"
    case $out in *"$(unmarked_note "$why" "$card")"*) ;; *) fail "$card: the note does not say the label was not written, and why: $out" ;; esac
    flags=$(new_row "$card" flags)
    [ "$flags" = "$(unmarked_flag "$why")" ] || fail "$card's row does not say the label was not written, and why: $flags"
    [ "$(new_row "$card" summary)" = "Took the quick path, since task new was given --quick." ] ||
      fail "$card's row says '$(new_row "$card" summary)'"
    case $out$flags in *"$KEY"* | *"run this again"*) fail "$card: said the key or advice to run it again: $out $flags" ;; esac
  done
  [ "$(curl_count)" = 2 ] || fail "asked Linear $(curl_count) times for a team with no quick label, not twice: $(curl_calls)"
}

# The first message of the last tab task new opened.
last_task() { last_call | sed 's/^do tab\.new //' | jq -r '.task'; }

# Once the quick path has been taken for a card labelled quick, a plain
# task new, as Start runs it, writes the card up in full, whatever its label
# says, and its new row says why: after a start of the quick path that
# recorded nothing, as when its tab was closed at once, after the quick step
# asked and its tab was closed, after it refused the card, and after it
# handed the card on to the full write-up. So is it by each task new run
# again before the card is approved, though the write-up's own rows come
# between. --quick still takes the quick path, and the start of the task the
# approval makes ends it: the label picks the quick path again.
case_task_new_writes_up_in_full_a_card_the_quick_path_was_taken_for() {
  card_demo
  local card want="Took the full write-up, since the quick path was taken for it already, and only --quick takes it again."
  linear_has_card ABC-1 X feat '' quick
  "$E" task new demo ABC-1 >/dev/null 2>"$TMP/err" || fail "task new exited non-zero: $(cat "$TMP/err")"
  [ "$(last_task)" = "$(quick_message ABC-1)" ] || fail "the label did not pick the quick path the first time: $(log_of ABC-1)"
  for card in ABC-2 ABC-3 ABC-4; do records_row "$card" demo new done quick; done
  records_row ABC-2 demo quick needs-human ''
  records_row ABC-3 demo quick failed ''
  records_row ABC-4 demo quick done define
  records_row ABC-4 demo define done plan
  for card in ABC-1 ABC-2 ABC-3 ABC-4; do
    fresh_answers "$(card_answer "$card" X feat '' quick)"
    "$E" task new demo "$card" >/dev/null 2>"$TMP/err" || fail "task new $card exited non-zero: $(cat "$TMP/err")"
    [ "$(last_task)" = "$(first_message "$card")" ] ||
      fail "$card took the quick path though it was taken already: $(log_of "$card")"
    [ "$(new_row "$card" summary)" = "$want" ] || fail "$card's new row says '$(new_row "$card" summary)', not '$want'"
    start_logged "$card" || fail "$card's log does not start the full write-up: $(log_of "$card")"
  done
  "$E" task new demo ABC-4 >/dev/null 2>"$TMP/err" || fail "task new run again exited non-zero: $(cat "$TMP/err")"
  [ "$(last_task)" = "$(first_message ABC-4)" ] ||
    fail "task new run again before the card was approved took the quick path: $(log_of ABC-4)"
  "$E" task new demo ABC-4 --quick >/dev/null 2>"$TMP/err" || fail "task new --quick exited non-zero: $(cat "$TMP/err")"
  [ "$(last_task)" = "$(quick_message ABC-4)" ] || fail "--quick did not take the quick path: $(last_call)"
  records_row ABC-4 demo quick done start
  start_recorded ABC-4
  "$E" task new demo ABC-4 >/dev/null 2>"$TMP/err" || fail "task new exited non-zero: $(cat "$TMP/err")"
  [ "$(last_task)" = "$(quick_message ABC-4)" ] ||
    fail "the label did not pick the quick path once the card's task had started: $(log_of ABC-4)"
}

# --quick wins on a card still typed research: task new takes the quick
# path, whose step gives the card a type of its own, makes no research task
# and starts no research step. An option task new does not know, or a
# second card, is refused before Linear is asked, naming the usage.
case_task_new_takes_the_quick_path_for_a_card_typed_research() {
  research_demo api
  local out
  out=$("$E" task new demo ABC-1 --quick 2>&1) || fail "refused the quick path for a card typed research: $out"
  [ "$(last_task)" = "$(quick_message ABC-1)" ] || fail "the card did not start on the quick path: $(log_of ABC-1)"
  grep -Eq '  new +done, then quick$' <<< "$(log_of ABC-1)" || fail "the log does not start with quick next: $(log_of ABC-1)"
  [ ! -e "$RT" ] || fail "made a research task: $(ls -A "$RT" 2>&1)"
  [ "$(worktrees_of "$API")" = 1 ] || fail "made a worktree: $(git -C "$API" worktree list)"
  : > "$TMP/herdr-calls.log"
  out=$("$E" task new demo ABC-1 --quik 2>&1) && fail "took an option it does not know: $out"
  case $out in *'unknown option for task new: --quik'*'ocnus task new <space> <card> [--quick | --research]'*) ;; *) fail "did not name the option and the usage: $out" ;; esac
  out=$("$E" task new demo ABC-1 ABC-2 2>&1) && fail "took two cards: $out"
  case $out in *'task new takes one card'*) ;; *) fail "did not say it takes one card: $out" ;; esac
  [ "$(tab_calls)" = 0 ] || fail "opened a tab"
}

# The quick label of the Flow group stops a plain task new on a card still
# typed research, since the label and the type ask for different paths:
# before anything is made, naming the label and saying to run it with
# --research or --quick, with no tab, no task and no start recorded. Once
# the quick path has been taken for the card, the label and the type are
# set aside, and a plain task new writes it up in full.
case_task_new_refuses_a_research_card_labelled_quick() {
  research_demo api
  linear_answers "$(card_answer ABC-1 'How are orders exported' research '' quick)"
  local out
  out=$("$E" task new demo ABC-1 2>&1) && fail "started a research card labelled quick: $out"
  case $out in
    *'ABC-1 is typed research'*'quick label of the Flow group'*'--research'*'--quick'*'ocnus task new demo ABC-1 --research.'*'Nothing was changed.'*) ;;
    *) fail "did not name the label, and say what to do: $out" ;;
  esac
  [ "$(tab_calls)" = 0 ] || fail "opened a tab"
  [ ! -e "$RT" ] || fail "made the research card's task: $(ls -A "$RT" 2>&1)"
  [ "$(worktrees_of "$API")" = 1 ] || fail "made a worktree: $(git -C "$API" worktree list)"
  ! grep -Eq '  new +done' <<< "$(log_of ABC-1)" || fail "recorded a start: $(log_of ABC-1)"
  records_row ABC-1 demo quick failed ''
  out=$("$E" task new demo ABC-1 2>&1) || fail "refused a research card whose quick path was taken: $out"
  [ "$(new_row ABC-1 summary)" = "Took the full write-up, since the quick path was taken for it already, and only --quick takes it again." ] ||
    fail "did not write it up in full once the label and the type were set aside: $(new_row ABC-1 summary)"
  start_logged ABC-1 || fail "the full write-up was not started: $(log_of ABC-1)"
  [ ! -e "$RT" ] || fail "made a research task: $(ls -A "$RT" 2>&1)"
}

# task new --quick starts only with sdlc-quick linked, and says what to run,
# as a write-up does for its skills; a plain task new does not need it.
case_task_new_needs_the_quick_skill_linked() {
  card_demo
  rm "$SK/sdlc-quick"
  "$E" task new demo ABC-122 --quick >/dev/null 2>"$TMP/err" && fail "took the quick path with no sdlc-quick linked"
  grep -q sdlc-quick "$TMP/err" && grep -q 'ocnus update' "$TMP/err" ||
    fail "did not say the quick skill is missing: $(cat "$TMP/err")"
  [ "$(tab_calls)" = 0 ] || fail "opened a tab"
  ! grep -Eq '  new +done' <<< "$(log_of ABC-122)" || fail "recorded a start: $(log_of ABC-122)"
  "$E" task new demo ABC-122 >/dev/null 2>"$TMP/err" || fail "a plain task new needs sdlc-quick: $(cat "$TMP/err")"
  start_logged ABC-122 || fail "a plain task new does not start with define next: $(log_of ABC-122)"
}

# --- tasks: a quick card its build step hands back --------------------------

# Hand the block $1 off for ABC-1 in demo, as its agent does.
hand_abc1() { printf '%s\n' "$1" | "$E" task handoff demo ABC-1 >/dev/null 2>&1; }

# The space demo as card_demo sets it up, with a real repo for each name
# given, and the quick card ABC-1, titled X and typed feat: the human
# approved it on the quick path, and task start made its task, BT, with a
# worktree of each repo on feat/abc-1-x. Nothing has been asked of Herdr or
# of herdr-core since.
quick_task_demo() {
  local r
  card_demo
  for r in "$@"; do
    make_git_repo "$HOME/Dev/$r"
    "$E" space add demo "$HOME/Dev/$r" >/dev/null
  done
  API=$HOME/Dev/api WEB=$HOME/Dev/web T=$P/demo/tasks BT=$P/demo/tasks/abc-1-x
  linear_has_card ABC-1 X feat
  hand_abc1 'step: quick
status: needs-human
question: Approve ABC-1 on the quick path, and start its build phase?
options: approve and start | take the full write-up instead | change something' &&
    hand_abc1 'step: quick
status: answered
answer: approve and start' &&
    hand_abc1 'step: quick
status: done
next: start
summary: Approved by the human on the quick path.' || fail "could not record the quick card's approval"
  "$E" task start demo ABC-1 >/dev/null 2>&1 || fail "task start exited non-zero"
  [ -f "$BT/api/.git" ] || fail "task start made no task for the quick card: $(ls -A "$T" 2>&1)"
  : > "$TMP/herdr-calls.log"; : > "$TMP/hc-calls.log"; rm -f "$TMP/hc-runs.jsonl"
}

# ABC-1's build step hands it back for the full write-up, as sdlc-build
# records it once the human has said to write the card up fully.
build_hands_back() {
  hand_abc1 'step: build
status: done
next: define
summary: ABC-1 needs more than its quick Plan says: a second file. The human chose the full write-up, so this task is thrown away with what was built in it.' ||
    fail "task handoff refused build done with define next for a quick card"
}

# The hc run that started `task close --task` for the card $1, as a JSON
# list, or nothing.
discard_run() { grep -F "\"ocnus-close-task-$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')\"" "$TMP/hc-runs.jsonl" 2>/dev/null; }

# On a card whose latest hand-off is build done with define next, task new
# opens the card's write-up tab as it does for any card, named after the
# card, in the space's folder, with the write-up's first message, never the
# quick path's, and records its start, with define next. Then it starts
# `task close --task` for the card, detached, under a name of its own and
# with no labels, and says the task is thrown away once the build agent's
# turn ends. It removes nothing itself, and asks no agent anything: the
# task, with a commit that is not merged and a file that is not committed,
# is still there. A card whose build step has not handed it back gets no
# such thing started. The card's quick label in the Flow group does not
# change that: a card handed back is written up in full whatever its label,
# and its new row says the hand-back decided it. So is it by a task new run
# again before that write-up is approved, as when its tab was closed, though
# the latest row is then the first write-up's new row: only the task its
# approval starts ends the hand-back.
case_task_new_writes_up_in_full_a_card_its_build_step_handed_back() {
  quick_task_demo api
  local out call run want
  "$E" task new demo ABC-1 >/dev/null 2>"$TMP/err" || fail "task new exited non-zero for a card being built: $(cat "$TMP/err")"
  [ -z "$(discard_run ABC-1)" ] || fail "started task close --task for a card its build step has not handed back: $(cat "$TMP/hc-runs.jsonl")"
  : > "$TMP/herdr-calls.log"; : > "$TMP/hc-calls.log"; rm -f "$TMP/hc-runs.jsonl"
  commit_in "$BT/api" f.txt 'feat: half of it'
  echo mine > "$BT/api/untracked.txt"
  build_hands_back
  linear_answers "$(card_answer ABC-1 X feat '' quick)"
  out=$("$E" task new demo ABC-1 2>"$TMP/err") || fail "task new exited non-zero: $(cat "$TMP/err")"
  [ "$(tab_calls)" = 1 ] || fail "expected one tab, got $(tab_calls)"
  call=$(grep '^do tab\.new ' "$TMP/herdr-calls.log" | sed 's/^do tab\.new //')
  [ "$(jq -r '.name + " " + .folder' <<< "$call")" = "ABC-1 $P/demo" ] ||
    fail "the tab is not ABC-1 in the space's folder: $call"
  [ "$(jq -r '.task' <<< "$call")" = "$(first_message ABC-1)" ] ||
    fail "the first message is not the write-up's, as task new without --quick gives it: $call"
  case $(tab_argv) in *'"--agent=ocnus-write-up"'*) ;; *) fail "did not start the write-up agent: $(tab_argv)" ;; esac
  [ "$(log_of ABC-1 | grep -E '^[0-9]{4}-[0-9T:-]+Z  ' | tail -n 2 | sed -E 's/^[^ ]+  ([a-z]+) +(done, then [a-z]+).*/\1 \2/')" = 'build done, then define
new done, then define' ] || fail "the log does not end with build done, then define, and the new write-up's start: $(log_of ABC-1)"
  run=$(discard_run ABC-1)
  [ -n "$run" ] || { fail "did not start task close --task for ABC-1: $(cat "$TMP/hc-runs.jsonl" 2>&1)"; return; }
  want=$(jq -cn --arg e "$REPO/cli/ocnus" '[$e, "task", "close", "demo", "ABC-1", "--task"]')
  [ "$(jq -c '.[(index("--") + 1):]' <<< "$run")" = "$want" ] || fail "did not start task close demo ABC-1 --task: $run"
  jq -e '.[:index("--")] as $o
    | ($o | index("--bg")) and ($o | index("--no-parent")) and ($o | index("--rm"))
      and $o[($o | index("--name")) + 1] == "ocnus-close-task-abc-1" and ($o | index("--label") | not) and ($o | index("--keep") | not)' \
    <<< "$run" >/dev/null || fail "task close --task was not started detached, under a name of its own and with no labels: $run"
  [ "$(grep -c '' "$TMP/hc-runs.jsonl")" = 1 ] || fail "started more than task close --task: $(cat "$TMP/hc-runs.jsonl")"
  [ -z "$(close_run ABC-1)" ] || fail "started the put-away of a write-up session too: $(cat "$TMP/hc-runs.jsonl")"
  case $out in
    *"Started ABC-1 "*"  task      ABC-1's task is thrown away once its build agent's turn ends"*'The agent writes the card up, then asks you to approve it.'*) ;;
    *) fail "did not say the card started, and that its task is thrown away once the build agent's turn ends: $out" ;;
  esac
  ! grep -Eq '^(send|wait|kill) ' "$TMP/hc-calls.log" || fail "task new itself asked an agent something: $(hc_calls)"
  [ -f "$BT/api/f.txt" ] && [ -f "$BT/api/untracked.txt" ] && has_branch "$API" feat/abc-1-x ||
    fail "task new itself removed part of the task: $(ls -A "$BT/api" 2>&1)"
  [ "$(new_row ABC-1 summary)" = "Took the full write-up, since its build step handed it back for one." ] ||
    fail "the new row does not say the hand-back decided the path: $(new_row ABC-1 summary)"
  : > "$TMP/herdr-calls.log"
  "$E" task new demo ABC-1 >/dev/null 2>"$TMP/err" || fail "task new run again exited non-zero: $(cat "$TMP/err")"
  [ "$(grep '^do tab\.new ' "$TMP/herdr-calls.log" | sed 's/^do tab\.new //' | jq -r '.task')" = "$(first_message ABC-1)" ] ||
    fail "task new run again before the write-up was approved took the quick path: $(log_of ABC-1)"
  [ "$(new_row ABC-1 summary)" = "Took the full write-up, since its build step handed it back for one." ] ||
    fail "the second new row does not say the hand-back decided the path: $(new_row ABC-1 summary)"
}

# `task close --task` waits for the build agent's turn to end, in the tab
# named after the task, ends its session with /exit and waits for its shell,
# then throws the card's task away before it closes that tab: each worktree,
# though it holds a commit that is not merged and files that are not
# committed, the task's branch in each repo, and the folder. Nothing of it
# was pushed, each repo's own checkout stays on its branch, and nothing is
# asked of the card's new write-up tab or of another card's. With the task
# gone, a second run has nothing to throw away, and the approval at the end
# of the full write-up starts a new task, which --task then refuses to throw
# away.
case_task_close_throws_away_the_task_of_a_card_handed_back() {
  quick_task_demo api web
  local out asked=''
  commit_in "$BT/api" f.txt 'feat: half of it'
  echo changed > "$BT/api/f.txt"
  echo mine > "$BT/web/untracked.txt"
  build_hands_back
  "$E" task new demo ABC-1 >/dev/null 2>"$TMP/err" || fail "task new exited non-zero: $(cat "$TMP/err")"
  stub_sleep
  core_terminals abc-1-x:t1 ABC-1:t2 ABC-2:t3
  herdr_tabs abc-1-x:t1 ABC-1:t2 ABC-2:t3
  close_term t1 working; close_term t1 done after-wait; close_term t1 shell after-send
  close_term t2 working; close_term t3 done
  app_in_hc_log
  : > "$TMP/hc-calls.log"; callers_afresh
  # Run as herdr-core runs it, in a terminal of its own, whose identity /exit
  # goes without, since hc would mark it as a message from that terminal.
  out=$(HC_TERMINAL_ID=c-ocnus-close-task-abc-1 "$E" task close demo ABC-1 --task 2>&1) || fail "task close --task exited non-zero: $out"
  [ "$(send_callers)" = 'send t1 -' ] || fail "sent /exit with the identity of the terminal it ran in: $(send_callers)"
  [ "$(close_order)" = 'get t1 --json
wait t1
get t1 --json
send t1 /exit
get t1 --json
app do tab.close {"id":"tb-abc-1-x"}
kill t1' ] || fail "did not wait for the turn, send /exit, wait for the shell, then close the task's tab: $(close_order)"
  case $out in
    *'/exit'*"Throwing away ABC-1's task, tasks/abc-1-x"*'worktree  api removed'*'branch    feat/abc-1-x deleted in api'*'worktree  web removed'*'branch    feat/abc-1-x deleted in web'*'folder    tasks/abc-1-x removed'*'closing abc-1-x'*"Threw away ABC-1's task") ;;
    *) fail "did not end the agent, then throw the task away, then close its tab: $out" ;;
  esac
  [ ! -e "$BT" ] || fail "left the task: $(ls -A "$BT" 2>&1)"
  [ "$(worktrees_of "$API")" = 1 ] && [ "$(worktrees_of "$WEB")" = 1 ] ||
    fail "left a worktree: $(git -C "$API" worktree list; git -C "$WEB" worktree list)"
  [ -z "$(git -C "$API" worktree prune --dry-run -v 2>&1)" ] || fail "left git a record of a worktree: $(git -C "$API" worktree prune --dry-run -v 2>&1)"
  has_branch "$API" feat/abc-1-x && fail "left the task's branch in api"
  has_branch "$WEB" feat/abc-1-x && fail "left the task's branch in web"
  [ "$(branch_of "$API")" = main ] && [ "$(branch_of "$WEB")" = main ] || fail "a repo's own checkout moved"
  [ "$(git -C "$API.origin.git" for-each-ref --format='%(refname)')" = refs/heads/main ] &&
    [ "$(git -C "$WEB.origin.git" for-each-ref --format='%(refname)')" = refs/heads/main ] ||
    fail "something was pushed: $(git -C "$API.origin.git" for-each-ref; git -C "$WEB.origin.git" for-each-ref)"
  ! grep -Eq '^(wait|send|kill) t[23]' "$TMP/hc-calls.log" || fail "asked something of the write-up tab, or of another card's: $(hc_calls)"
  asked=$(grep '^app do ' "$TMP/hc-calls.log")
  [ -z "$asked" ] || ! grep -vqxF 'app do tab.close {"id":"tb-abc-1-x"}' <<<"$asked" ||
    fail "asked the app to do more than close the task's tab: $asked"
  out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-1 --task 2>&1) || fail "task close --task exited non-zero with the task gone: $out"
  case $out in *'Nothing to throw away: ABC-1 has no task on this machine'*) ;; *) fail "did not say there is nothing to throw away: $out" ;; esac
  # The approval at the end of the full write-up starts a new task, on a
  # branch of the same name, with none of what the old one held, and that
  # one is not thrown away: the card's build phase has started again.
  core_terminals ABC-1:t2; herdr_tabs ABC-1:t2; close_term t2 done
  hand_abc1 'step: breakdown
status: done
next: start
summary: Approved as one piece.' || fail "could not record the approval of the full write-up"
  "$E" task start demo ABC-1 >/dev/null 2>"$TMP/err" || fail "task start exited non-zero once the old task was thrown away: $(cat "$TMP/err")"
  [ -f "$BT/api/.git" ] && [ -f "$BT/web/.git" ] && [ ! -e "$BT/api/f.txt" ] && [ ! -e "$BT/web/untracked.txt" ] ||
    { fail "the approval did not start a new task, with none of the old one's work: $(ls -A "$BT" "$BT/api" 2>&1)"; return; }
  [ "$(branch_of "$BT/api")" = feat/abc-1-x ] || fail "the new task is on $(branch_of "$BT/api"), not on feat/abc-1-x"
  out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-1 --task 2>&1) && fail "threw away the new task: $out"
  case $out in *'has not handed it back for the full write-up'*'Nothing was changed.'*) ;; *) fail "did not refuse to throw the new task away: $out" ;; esac
  [ -f "$BT/api/.git" ] && has_branch "$API" feat/abc-1-x || fail "removed part of the new task"
}

# On a machine with a name and a Linear key, the hand-back, as every
# hand-off of the build phase, pushed the task's commit to
# refs/ocnus/wip/<branch> on origin, past a pre-push hook that fails. That
# is ocnus's own ref, not a pushed branch, so the task is thrown away all the
# same, and the wip ref goes from origin with it, past the hook, saying so.
case_task_close_deletes_the_wip_ref_of_a_card_handed_back() {
  quick_task_demo api
  local out
  commit_in "$BT/api" f.txt 'feat: half of it'
  failing_pre_push "$API"
  machine_named mac-a
  export LINEAR_API_KEY=$KEY
  stub_linear_holder
  build_hands_back
  [ "$(git -C "$API.origin.git" for-each-ref --format='%(refname)' refs/ocnus)" = refs/ocnus/wip/feat/abc-1-x ] ||
    { fail "the hand-back did not push the task's commit to the wip ref: $(git -C "$API.origin.git" for-each-ref)"; return; }
  stub_sleep
  core_terminals ABC-1:t2; herdr_tabs ABC-1:t2; close_term t2 working
  out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-1 --task 2>&1) || fail "task close --task exited non-zero: $out"
  [ ! -e "$BT" ] || fail "left the task: $(ls -A "$BT" 2>&1)"
  [ -z "$(git -C "$API.origin.git" for-each-ref refs/ocnus)" ] ||
    fail "left the wip ref on origin: $(git -C "$API.origin.git" for-each-ref refs/ocnus): $out"
  case $out in
    *'branch    feat/abc-1-x deleted in api'*'wip ref   refs/ocnus/wip/feat/abc-1-x deleted on origin in api'*'folder    tasks/abc-1-x removed'*) ;;
    *) fail "did not say it deleted the wip ref with the task's branch: $out" ;;
  esac
}

# A wip ref at a commit neither the task's branch nor the default branch
# has, as one a take left, holds work nothing else does: throwing the task
# away leaves it, saying so, and throws the task away all the same.
case_task_close_leaves_a_wip_ref_whose_commit_nothing_has() {
  quick_task_demo api
  local out lost
  commit_in "$BT/api" lost.txt 'feat: only on the wip ref'
  lost=$(git -C "$BT/api" rev-parse HEAD)
  git -C "$BT/api" push -q origin "HEAD:refs/ocnus/wip/feat/abc-1-x" || fail "could not push the wip ref"
  git -C "$BT/api" reset -q --hard HEAD~1
  commit_in "$BT/api" f.txt 'feat: half of it'
  build_hands_back
  stub_sleep
  core_terminals ABC-1:t2; herdr_tabs ABC-1:t2; close_term t2 working
  out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-1 --task 2>&1) || fail "task close --task exited non-zero: $out"
  [ ! -e "$BT" ] || fail "left the task: $(ls -A "$BT" 2>&1)"
  [ "$(git -C "$API.origin.git" for-each-ref --format='%(refname) %(objectname)' refs/ocnus)" = "refs/ocnus/wip/feat/abc-1-x $lost" ] ||
    fail "did not leave the wip ref at the commit nothing else has: $(git -C "$API.origin.git" for-each-ref refs/ocnus): $out"
  case $out in
    *"origin's refs/ocnus/wip/feat/abc-1-x in api is at $lost, which none of these has"*'so it was left'*) ;;
    *) fail "did not say it left the wip ref, and why: $out" ;;
  esac
  case $out in *'wip ref   refs/ocnus/wip/feat/abc-1-x deleted'*) fail "said it deleted the wip ref: $out" ;; esac
}

# A task whose branch was pushed is kept: its work may be a pull request's.
# With an upstream in one repo, and the branch on origin without one in
# another, task new stops before it opens a tab, naming both, records no
# start and starts nothing, and `task close --task` says the same and fails
# before it ends the agent, so that the task, its branches and its tab are
# all as they were.
case_task_close_keeps_a_task_whose_branch_was_pushed() {
  quick_task_demo api web
  local out before
  commit_in "$BT/api" f.txt 'feat: half of it'
  git -C "$BT/api" push -q -u origin feat/abc-1-x 2>/dev/null || fail "could not push api's branch with an upstream"
  git -C "$BT/web" push -q origin feat/abc-1-x 2>/dev/null || fail "could not push web's branch"
  build_hands_back
  before=$(machine_snapshot)
  out=$("$E" task new demo ABC-1 2>&1) && fail "task new exited zero for a card whose task cannot be thrown away: $out"
  case $out in
    *"ABC-1's task, tasks/abc-1-x, was not thrown away"*'api: its branch feat/abc-1-x has an upstream, so it was pushed'*'web: its branch feat/abc-1-x is on origin, so it was pushed'*'no write-up tab was opened'*'Nothing was changed.'*) ;;
    *) fail "did not say why the task cannot be thrown away, naming both repos, and that no tab was opened: $out" ;;
  esac
  [ "$(tab_calls)" = 0 ] || fail "opened a tab"
  [ ! -s "$TMP/hc-runs.jsonl" ] || fail "started something in herdr-core: $(cat "$TMP/hc-runs.jsonl")"
  [ "$(machine_snapshot)" = "$before" ] || fail "task new changed the machine"
  ! grep -Eq '  new +done' <<< "$(log_of ABC-1)" || fail "recorded a start: $(log_of ABC-1)"
  stub_sleep
  core_terminals abc-1-x:t1; herdr_tabs abc-1-x:t1; close_term t1 done; close_term t1 shell after-send
  app_in_hc_log
  : > "$TMP/hc-calls.log"
  out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-1 --task 2>&1) && fail "task close --task exited zero with the task kept: $out"
  case $out in
    *"ABC-1's task, tasks/abc-1-x, was not thrown away"*'api: its branch feat/abc-1-x has an upstream, so it was pushed'*'web: its branch feat/abc-1-x is on origin, so it was pushed'*'Nothing was changed.'*) ;;
    *) fail "task close --task did not say why it kept the task: $out" ;;
  esac
  ! grep -Eq '^(wait|send|kill) |^app do ' "$TMP/hc-calls.log" || fail "ended the agent or closed the tab of a task it kept: $(close_order)"
  [ -f "$BT/api/f.txt" ] && [ -f "$BT/web/.git" ] || fail "removed part of the task: $(ls -A "$BT" 2>&1)"
  [ "$(worktrees_of "$API")" = 2 ] && [ "$(worktrees_of "$WEB")" = 2 ] || fail "removed a worktree"
  has_branch "$API" feat/abc-1-x && has_branch "$WEB" feat/abc-1-x || fail "deleted a branch"
  [ "$(machine_snapshot)" = "$before" ] || fail "task close --task changed the machine"
}

# --task is only for a card its build step handed back. For a quick card
# still being built, whose task holds the work its pull request is to come
# from, it is refused, saying so, and nothing changes: no agent is asked
# anything, and the task stays. Run in the task's own tab, it would wait on
# its own turn, so it refuses there too. It takes no option it does not
# know, and with --task neither --detach, which waits for nothing, nor
# --write-up, which keeps it to the tab named after the card.
case_task_close_throws_away_only_a_task_handed_back() {
  quick_task_demo api
  local out before
  commit_in "$BT/api" f.txt 'feat: all of it'
  stub_sleep
  core_terminals abc-1-x:t1; herdr_tabs abc-1-x:t1; close_term t1 done; close_term t1 shell after-send
  app_in_hc_log
  : > "$TMP/hc-calls.log"
  before=$(machine_snapshot)
  out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-1 --task 2>&1) && fail "threw away the task of a card being built: $out"
  case $out in
    *"ABC-1's build step has not handed it back for the full write-up, so its task is not thrown away"*'Nothing was changed.'*) ;;
    *) fail "did not say --task is for a card its build step handed back: $out" ;;
  esac
  [ "$(machine_snapshot)" = "$before" ] || fail "changed a file on the machine for a card being built"
  build_hands_back
  before=$(machine_snapshot)
  out=$(HC_TERMINAL_ID=t1 "$E" task close demo ABC-1 --task 2>&1) && fail "task close --task exited zero in the task's own tab: $out"
  case $out in *"the tab of ABC-1's task"*'wait on its own turn'*) ;; *) fail "did not say why it refuses in the task's tab: $out" ;; esac
  # A program in the task's tab that reports no status: it says what to do.
  close_term t1 program
  out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-1 --task 2>&1) && fail "task close --task exited zero with a program in the tab: $out"
  case $out in
    *"t1, in the tab of ABC-1's task, runs a program that reports no status"*'Close the tab abc-1-x yourself once it is done with, then run this again. Nothing was changed.') ;;
    *) fail "did not say what to do about a program that reports no status: $out" ;;
  esac
  out=$("$E" task close demo ABC-1 --tsk 2>&1) && fail "took an option it does not know: $out"
  case $out in *'usage: ocnus task close <space> <card> [--write-up] [--detach], or: ocnus task close <space> <card> --task'*) ;; *) fail "did not give the usage: $out" ;; esac
  out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-1 --task --detach 2>&1) && fail "took --task with --detach: $out"
  case $out in *'usage: ocnus task close <space> <card> [--write-up] [--detach], or: ocnus task close <space> <card> --task'*) ;; *) fail "did not give the usage for --task with --detach: $out" ;; esac
  out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-1 --task --write-up 2>&1) && fail "took --task with --write-up: $out"
  case $out in *'usage: ocnus task close <space> <card> [--write-up] [--detach], or: ocnus task close <space> <card> --task'*) ;; *) fail "did not give the usage for --task with --write-up: $out" ;; esac
  ! grep -Eq '^(wait|send|kill) |^app do ' "$TMP/hc-calls.log" || fail "did something: $(close_order)"
  [ "$(machine_snapshot)" = "$before" ] || fail "changed a file on the machine"
  [ -f "$BT/api/f.txt" ] && has_branch "$API" feat/abc-1-x || fail "removed part of the task"
}
