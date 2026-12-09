# Tests for `task resume`: opening the tab of a card whose tab is closed, in
# the phase the card is in, and continuing its recorded Claude Code session
# there, with the Herdr app open or closed, and what it refuses. Sourced by
# test/run.sh.

# What the task areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/task.sh"

# The session IDs the cases record, as `task new` and `task build` would
# have chosen them.
RS_WRITE=11111111-1111-4111-8111-111111111111
RS_BUILD=22222222-2222-4222-8222-222222222222
RS_LATER=33333333-3333-4333-8333-333333333333

# --- tasks: resuming a card -------------------------------------------------

# Record a hand-off of the card $1 of demo straight into the store: the step
# $2, the status $3 and what comes next $4. The first makes the store, with a
# hand-off of ABC-9 recorded as an agent records one.
#   resume_row <card> <step> <status> [<next>]
resume_row() {
  [ -f "$HOME/.config/ocnus/ocnus.db" ] ||
    printf 'step: define\nstatus: done\nnext: plan\nsummary: Done.\n' | "$E" task handoff demo ABC-9 >/dev/null ||
    fail "could not make the hand-off store"
  store_q "insert into handoffs (at, space, card, step, status, next)
    values ('$(date -u +%Y-%m-%dT%H:%M:%SZ)', 'demo', '$1', '$2', '$3', nullif('${4:-}', ''));" >/dev/null
}

# The space demo as card_demo sets it up, with an agent on PATH that notes
# how it was started (agent_stub), and ABC-122 waiting on the human at
# define: its write-up session, RS_WRITE, recorded, with the transcript
# Claude Code keeps of it, and no tab of it open.
resume_demo() {
  # The case runs in no terminal of a tab, whatever terminal runs the tests.
  unset HC_TERMINAL_ID
  card_demo
  agent_stub claude
  resume_row ABC-122 define needs-human
  session_at ABC-122 write-up "$RS_WRITE" 10:00:00
  write_transcript "$RS_WRITE" "$P/demo" >/dev/null
}

# The space demo with ABC-1 in its build phase, waiting on the human at the
# build step, in its task abc-1-x, which holds a worktree of api: its build
# session, RS_BUILD, recorded, and a write-up session started later,
# RS_LATER, each with its transcript. No tab of it is open.
resume_build_demo() {
  unset HC_TERMINAL_ID
  card_demo
  agent_stub claude
  resume_build_card
}
# ABC-1 in its build phase, as resume_build_demo leaves it, in a space that
# is set up already.
resume_build_card() {
  WT=$P/demo/tasks/abc-1-x/api
  mkdir -p "$WT"
  : > "$WT/.git"
  resume_row ABC-1 start done build
  resume_row ABC-1 build needs-human
  session_at ABC-1 build "$RS_BUILD" 10:00:00
  session_at ABC-1 write-up "$RS_LATER" 11:00:00
  write_transcript "$RS_BUILD" "$WT" >/dev/null
  write_transcript "$RS_LATER" "$P/demo" >/dev/null
}

# The call that opens the card $1's tab named $2 in the folder $3, with the
# app open, as `task resume` asks the app for it: its argv is the case's copy
# of ocnus, resuming the card in the tab, and with a message $4, the message
# is tab.new's task, which Herdr puts after the argv, after the -- that ends
# task resume's options.
#   resume_tab <card> <tab> <folder> [<message>]
resume_tab() {
  printf 'do tab.new {"name":"%s","folder":"%s","argv":["%s","task","resume","demo","%s","--in-tab","--"]%s}' \
    "$2" "$3" "$REPO/cli/ocnus" "$1" "${4:+,\"task\":\"$4\"}"
}

# Fail unless the agent was started in the folder $1 on the profile $2, with
# the settings of the card $3 in the phase $4, continuing the session $5, and
# with the message $6, after --, or none when it is left out.
#   resumed_with <folder> <profile> <card> <phase> <session> [<message>]
resumed_with() {
  local n=7
  [ -z "${6:-}" ] || n=9
  agent_ran || { fail "the agent did not start"; return; }
  [ "$(cat "$TMP/agent-folder")" = "$1" ] || fail "the agent started in $(cat "$TMP/agent-folder"), not $1"
  [ "$(cat "$TMP/agent-argc")" = "$n" ] || fail "the agent was given $(cat "$TMP/agent-argc") arguments, not $n: $(agent_args)"
  [ "$(agent_arg 1)" = "--agent=$2" ] || fail "the first argument is '$(agent_arg 1)', not --agent=$2"
  [ "$(agent_arg 2)" = --strict-mcp-config ] || fail "the second argument is '$(agent_arg 2)'"
  [ "$(agent_arg 3)" = "--mcp-config=$REPO/agents/linear-mcp.json" ] || fail "the third argument is '$(agent_arg 3)'"
  [ "$(agent_arg 4)" = --model=opus ] || fail "the fourth argument is '$(agent_arg 4)'"
  [ "$(agent_arg 5)" = --effort=xhigh ] || fail "the fifth argument is '$(agent_arg 5)'"
  [ "$(agent_arg 6)" = "$(usage_settings demo "$3" "$4" subscription)" ] ||
    fail "the sixth argument is not the settings of $3 in its $4 phase: $(agent_arg 6)"
  [ "$(agent_arg 7)" = "--resume=$5" ] || fail "the seventh argument is '$(agent_arg 7)', not --resume=$5"
  [ -z "${6:-}" ] || [ "$(agent_arg 8)" = -- ] || fail "the eighth argument is '$(agent_arg 8)', not the -- before the message"
  [ -z "${6:-}" ] || [ "$(agent_arg 9)" = "$6" ] || fail "the last argument is '$(agent_arg 9)', not the message"
  [ ! -e "$TMP/agent-session" ] || fail "a continued session was given a new session ID: $(cat "$TMP/agent-session")"
  [ "$(cat "$TMP/agent-anthropic" 2>/dev/null)" = 'unset|unset' ] ||
    fail "the agent was continued with the Anthropic variables: $(cat "$TMP/agent-anthropic" 2>/dev/null)"
}

# Fail unless `task resume demo` with the arguments given exits non-zero,
# saying $1 and that nothing was changed, with no tab opened, no terminal
# started in herdr-core, nothing typed into one, and no agent started.
#   resume_refused <what it says> <argument>...
resume_refused() {
  local want=$1 out
  shift
  : > "$TMP/herdr-calls.log"
  rm -f "$TMP/hc-calls.log" "$TMP/agent-folder"
  if out=$("$E" task resume demo "$@" 2>&1); then fail "task resume demo $* exited zero: $out"; return; fi
  case $out in *"$want"*) ;; *) fail "task resume demo $* did not say '$want': $out" ;; esac
  case $out in *'Nothing was changed.') ;; *) fail "task resume demo $* did not say nothing was changed: $out" ;; esac
  [ "$(tab_calls)" = 0 ] || fail "task resume demo $* opened a tab: $(cat "$TMP/herdr-calls.log")"
  [ "$(hc_runs)" = 0 ] || fail "task resume demo $* started a terminal in herdr-core: $(hc_calls)"
  [ -z "$(sends)" ] || fail "task resume demo $* typed into a terminal: $(sends)"
  agent_ran && fail "task resume demo $* started an agent"
}

# A write-up card whose tab is closed gets its tab back, named after the
# card, in the space's folder, as `task new` opened it, and the tab runs
# `task resume --in-tab`, with the message when one is given. In the tab,
# that continues the card's write-up session by its ID, on the write-up
# profile, model and effort, in the space's folder wherever it is run, with
# no new session recorded and no space or card named to the agent.
case_task_resume_opens_a_write_up_card_in_its_tab() {
  resume_demo
  local out
  out=$("$E" task resume demo abc-122 2>&1) || fail "task resume exited non-zero: $out"
  [ "$(tab_calls)" = 1 ] || fail "did not open one tab: $(cat "$TMP/herdr-calls.log")"
  [ "$(last_call)" = "$(resume_tab ABC-122 ABC-122 "$P/demo")" ] || fail "did not open the write-up tab: $(last_call)"
  [ "$(hc_calls | grep '^label ')" = 'label t9 ocnus.space=demo ocnus.card=ABC-122 ocnus.tab=ABC-122' ] ||
    fail "did not label the tab's terminal: $(hc_calls)"
  case $out in *"Resumed ABC-122's write-up session in its tab ABC-122, in the space for 'demo'"*) ;;
    *) fail "did not say it resumed the session: $out" ;; esac
  : > "$TMP/herdr-calls.log"
  "$E" task resume demo ABC-122 'Take the first option.' >/dev/null 2>"$TMP/err" || fail "task resume with a message exited non-zero: $(cat "$TMP/err")"
  [ "$(last_call)" = "$(resume_tab ABC-122 ABC-122 "$P/demo" 'Take the first option.')" ] ||
    fail "did not give the tab the message: $(last_call)"

  (cd "$TMP" && "$E" task resume demo ABC-122 --in-tab -- 'Take the first option.') ||
    fail "task resume --in-tab exited non-zero"
  resumed_with "$P/demo" ocnus-write-up ABC-122 write-up "$RS_WRITE" 'Take the first option.'
  [ "$(cat "$TMP/agent-env" 2>/dev/null)" = 'unset|unset' ] ||
    fail "the write-up agent was named a space and card: $(cat "$TMP/agent-env" 2>/dev/null)"
  rm -f "$TMP/agent-folder"
  (cd "$P/demo" && "$E" task resume demo ABC-122 --in-tab --) || fail "task resume --in-tab with no message exited non-zero"
  resumed_with "$P/demo" ocnus-write-up ABC-122 write-up "$RS_WRITE"
  [ "$(sessions_of ABC-122)" = "write-up claude $RS_WRITE" ] || fail "recorded a session: $(sessions_of ABC-122)"
}

# A researched card's tab runs in the space's folder, under the card's name,
# as `task new` opened it, at its research step and at each write-up step
# after it, and its session continues on the write-up profile. It is
# recorded as a write-up session, as `task new` records it. Its research
# task, where the research step runs code by its path, is not needed: the
# tab comes back the same way once the task is gone.
case_task_resume_opens_a_researched_card_in_the_spaces_folder() {
  resume_demo
  local rt=$P/demo/tasks/abc-1-how-are-orders-exported
  mkdir -p "$rt/api"
  : > "$rt/api/.git"
  resume_row ABC-1 new done research
  resume_row ABC-1 research needs-human
  session_at ABC-1 write-up "$RS_LATER" 10:00:00
  write_transcript "$RS_LATER" "$P/demo" >/dev/null
  "$E" task resume demo ABC-1 >/dev/null 2>"$TMP/err" || fail "task resume exited non-zero: $(cat "$TMP/err")"
  [ "$(last_call)" = "$(resume_tab ABC-1 ABC-1 "$P/demo")" ] || fail "did not open the researched card's tab in the space's folder: $(last_call)"
  (cd "$TMP" && "$E" task resume demo ABC-1 --in-tab --) || fail "task resume --in-tab exited non-zero"
  resumed_with "$P/demo" ocnus-write-up ABC-1 write-up "$RS_LATER"
  rm -rf "$rt"
  resume_row ABC-1 research answered
  resume_row ABC-1 research done define
  resume_row ABC-1 define needs-human
  : > "$TMP/herdr-calls.log"
  rm -f "$TMP/agent-folder"
  "$E" task resume demo ABC-1 >/dev/null 2>"$TMP/err" || fail "task resume exited non-zero at define with no task: $(cat "$TMP/err")"
  [ "$(last_call)" = "$(resume_tab ABC-1 ABC-1 "$P/demo")" ] || fail "did not open the researched card's tab in the space's folder at define: $(last_call)"
  (cd "$TMP" && "$E" task resume demo ABC-1 --in-tab --) || fail "task resume --in-tab exited non-zero at define"
  resumed_with "$P/demo" ocnus-write-up ABC-1 write-up "$RS_LATER"
}

# A card in its build phase gets its task's tab back, named after the task's
# folder, in its worktree, and continues its newest build session, not a
# newer write-up session, on the build profile, named its space and card as
# `task build` names them.
case_task_resume_opens_a_build_card_in_its_task() {
  resume_build_demo
  local out
  out=$("$E" task resume demo ABC-1 'Bring it up to date.' 2>&1) || fail "task resume exited non-zero: $out"
  [ "$(last_call)" = "$(resume_tab ABC-1 abc-1-x "$WT" 'Bring it up to date.')" ] ||
    fail "did not open the task's tab: $(last_call)"
  case $out in *"Resumed ABC-1's build session in its tab abc-1-x"*) ;; *) fail "did not say it resumed the build session: $out" ;; esac
  (cd "$TMP" && "$E" task resume demo ABC-1 --in-tab -- 'Bring it up to date.') || fail "task resume --in-tab exited non-zero"
  resumed_with "$WT" ocnus-build ABC-1 build "$RS_BUILD" 'Bring it up to date.'
  [ "$(cat "$TMP/agent-env" 2>/dev/null)" = 'demo|ABC-1' ] ||
    fail "the build agent was not named its space and card: $(cat "$TMP/agent-env" 2>/dev/null)"
}

# With --no-focus the tab opens without Herdr showing it, as `task new
# --no-focus` opens one.
case_task_resume_no_focus_keeps_the_shown_space() {
  resume_demo
  # Pretty-printed, as the app prints it, which herdr_space_at reads by line.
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
  "$E" task resume demo ABC-122 --no-focus >/dev/null 2>"$TMP/err" || fail "task resume --no-focus exited non-zero: $(cat "$TMP/err")"
  ! grep -q 'space\.\(select\|new\)' "$TMP/herdr-calls.log" ||
    fail "selected or made a space with --no-focus: $(cat "$TMP/herdr-calls.log")"
  [ "$(last_call | sed 's/^do tab\.new //' | jq -c '[.name, .space, .focus]' 2>&1)" = '["ABC-122","spcmine",false]' ] ||
    fail "did not open the tab in the space's Herdr space with focus false: $(last_call)"
}

# With the Herdr app closed, herdr-core starts the tab's terminal itself,
# labelled for the card and with Herdr's herdr.space and herdr.tab labels,
# which make the app show it as a tab once it is opened, and in the login
# shell Herdr's tab.new wraps an argv in.
case_task_resume_starts_in_herdr_core_with_the_app_closed() {
  resume_build_demo; app_closed
  local out want label
  out=$(SHELL=/bin/zsh "$E" task resume demo ABC-1 'Go on.' 2>&1) || fail "task resume exited non-zero: $out"
  [ "$(tab_calls)" = 0 ] || fail "asked the closed app for a tab: $(cat "$TMP/herdr-calls.log")"
  [ "$(hc_runs)" = 1 ] || fail "did not start one terminal in herdr-core: $(hc_calls)"
  jq -e --arg d "$WT" '.[index("--cwd") + 1] == $d' <<< "$(hc_run_opts)" >/dev/null ||
    fail "the terminal is not in the task's worktree: $(hc_run_opts)"
  for label in ocnus.space=demo ocnus.card=ABC-1 ocnus.tab=abc-1-x; do
    [ "$(hc_run_label "${label%%=*}")" = "${label#*=}" ] || fail "no label $label: $(hc_run_opts)"
  done
  grep -Eqx "sp$HEX32" <<<"$(hc_run_label herdr.space)" || fail "herdr.space is not an id of Herdr's form: $(hc_run_opts)"
  grep -Eqx "tb$HEX32" <<<"$(hc_run_label herdr.tab)" || fail "herdr.tab is not an id of Herdr's form: $(hc_run_opts)"
  want=$(jq -cn --arg e "$REPO/cli/ocnus" \
    '["/bin/zsh", "-lic", "\"$@\"; exec \"$0\" -li", "/bin/zsh", $e, "task", "resume", "demo", "ABC-1", "--in-tab", "--", "Go on."]')
  [ "$(hc_run_argv)" = "$want" ] || fail "wrong command: $(hc_run_argv)"
  case $out in *"Resumed ABC-1's build session in herdr-core, in terminal t9"*'hc attach t9'*) ;;
    *) fail "did not say where the session is, and how to see it: $out" ;; esac
}

# A tab of the card's that is still open with only its shell running, as
# once its agent has exited there, gets the command typed into its shell, as
# ocnus's watch wakes an agent that has exited, and no tab is opened.
case_task_resume_types_into_a_tab_that_holds_only_its_shell() {
  resume_demo
  core_terminals ABC-122:t1
  herdr_tabs ABC-122:t1
  hc_term t1 none '' shell
  local out
  # Run from an agent's terminal, t6, the command goes without that
  # terminal's identity, which hc would mark it with as a message from t6.
  callers_afresh
  out=$(HC_TERMINAL_ID=t6 "$E" task resume demo ABC-122 "It's the first option." 2>&1) || fail "task resume exited non-zero: $out"
  [ "$(sends)" = "send t1 '$REPO/cli/ocnus' task resume 'demo' ABC-122 --in-tab -- 'It'\\''s the first option.'" ] ||
    fail "did not type the command into the tab's shell: $(sends)"
  [ "$(send_callers)" = 'send t1 -' ] || fail "typed the command with the identity of the terminal it ran in: $(send_callers)"
  [ "$(tab_calls)" = 0 ] || fail "opened a tab: $(cat "$TMP/herdr-calls.log")"
  [ "$(hc_runs)" = 0 ] || fail "started a terminal in herdr-core: $(hc_calls)"
  case $out in *"Resumed ABC-122's write-up session in its tab ABC-122, in t1"*) ;; *) fail "did not say where it resumed it: $out" ;; esac
  # hc refusing the text is said, and nothing more is done.
  : > "$TMP/hc-send-fails"
  : > "$TMP/herdr-calls.log"; rm -f "$TMP/hc-calls.log"
  out=$("$E" task resume demo ABC-122 2>&1) && fail "task resume exited zero when hc refused the text: $out"
  case $out in "ocnus: could not type the command into t1, in ABC-122's tab ABC-122: the terminal did not take the text. Nothing was changed.") ;;
    *) fail "did not say the command could not be typed: $out" ;; esac
  [ "$(tab_calls)" = 0 ] && [ "$(hc_runs)" = 0 ] || fail "opened a tab or started a terminal once hc refused the text: $(hc_calls)"
}

# Run in the card's own tab, in its shell, whose agent has exited, it
# continues the session there, in place of itself: its own terminal, which
# runs it, is no agent of the card's. With the app open or closed, and in a
# build tab as in a write-up tab. Another terminal of the tab whose agent
# still runs is refused, as from anywhere else.
case_task_resume_continues_in_the_cards_own_tab() {
  resume_demo
  local out
  core_terminals ABC-122:t1
  herdr_tabs ABC-122:t1
  # Its own ocnus is in the foreground, and reports no status.
  hc_term t1 none
  out=$(cd "$TMP" && HC_TERMINAL_ID=t1 "$E" task resume demo ABC-122 'Go on.' 2>&1) || fail "task resume exited non-zero in the card's tab: $out"
  resumed_with "$P/demo" ocnus-write-up ABC-122 write-up "$RS_WRITE" 'Go on.'
  [ -z "$(sends)" ] || fail "typed into a terminal: $(sends)"
  [ "$(tab_calls)" = 0 ] && [ "$(hc_runs)" = 0 ] || fail "opened a tab or started a terminal: $(hc_calls)"
  case $out in *"Resuming ABC-122's write-up session here, in its tab ABC-122"*) ;; *) fail "did not say it resumed the session here: $out" ;; esac
  # Another terminal of the tab whose agent works.
  core_terminals ABC-122:t1,t2
  herdr_tabs ABC-122:t1,t2
  hc_term t1 none; hc_term t2 working
  HC_TERMINAL_ID=t1 resume_refused "ABC-122's agent is still in its tab ABC-122, and is working" ABC-122

  resume_build_card; app_closed
  core_terminals abc-1-x:t3
  hc_term t3 none
  rm -f "$TMP/agent-folder"
  out=$(HC_TERMINAL_ID=t3 "$E" task resume demo ABC-1 2>&1) || fail "task resume exited non-zero in the task's tab: $out"
  resumed_with "$WT" ocnus-build ABC-1 build "$RS_BUILD"
  [ "$(hc_runs)" = 0 ] && [ -z "$(sends)" ] || fail "started or typed into a terminal from the task's tab: $(hc_calls)"
}

# A card whose agent is still in its tab is refused, whatever the agent is
# doing there, and so is one with no session to continue: no session
# recorded for its phase, a session on another harness, a transcript Claude
# Code no longer keeps, a card that has ended, or a build phase with no task.
# Each says why, and nothing is opened, started or typed. In the tab, the
# same checks stop `--in-tab` before any agent starts.
case_task_resume_refuses_what_it_cannot_resume() {
  resume_demo
  local state
  core_terminals ABC-122:t1
  herdr_tabs ABC-122:t1
  for state in working idle done blocked error; do
    hc_term t1 "$state"
    resume_refused "ABC-122's agent is still in its tab ABC-122" ABC-122
  done
  # A program that reports no status.
  hc_term t1 none
  resume_refused "ABC-122's agent is still in its tab ABC-122, and may still run there" ABC-122
  rm -f "$TMP/hc-ls.json" "$TMP/herdr-ls.json"

  resume_refused 'ABC-123 has no write-up session recorded' ABC-123
  resume_refused 'ABC-123 has no write-up session recorded' ABC-123 --in-tab
  session_at ABC-123 write-up '' 10:00:00
  resume_refused "ABC-123's write-up session runs on 'codex'" ABC-123
  session_at ABC-124 write-up "$RS_LATER" 10:00:00
  resume_refused "Claude Code no longer keeps the transcript of ABC-124's write-up session, $RS_LATER" ABC-124
  resume_refused "Claude Code no longer keeps the transcript" ABC-124 --in-tab
  OCNUS_HARNESS=codex resume_refused "the harness here is 'codex'" ABC-122
  resume_row ABC-122 define done merged
  resume_refused 'ABC-122 has ended' ABC-122

  # A build phase whose task is not there.
  resume_row ABC-125 start done build
  session_at ABC-125 build "$RS_BUILD" 10:00:00
  write_transcript "$RS_BUILD" "$P/demo/tasks/abc-125-x" >/dev/null
  resume_refused 'ABC-125 has no task on this machine' ABC-125
}

# A card handed over to another machine is that machine's now: task resume
# refuses it here, in its tab or not, saying so, until it is picked up here
# again.
case_task_resume_leaves_a_handed_over_card_alone() {
  resume_demo
  resume_row ABC-122 handover done
  resume_refused 'ABC-122 was handed over to another machine, so this machine leaves it alone until it is picked up here again with task pickup (see: ocnus task log demo ABC-122)' ABC-122
  resume_refused 'ABC-122 was handed over to another machine' ABC-122 --in-tab
}

# A card another machine has taken since, as with task pickup --take, is
# that machine's: task resume asks Linear who holds it, records it as
# handed over here, naming its task and the commit origin lacks, and stops,
# resuming nothing and leaving the task as it was. A second resume finds
# it handed over, as one handed over from here, and asks Linear nothing.
case_task_resume_stops_at_a_card_another_machine_took() {
  resume_demo
  local out tdir=$P/demo/tasks/abc-1-x
  make_git_repo "$HOME/Dev/api"
  "$E" space add demo "$HOME/Dev/api" >/dev/null || fail "space add exited non-zero"
  git -C "$HOME/Dev/api" worktree add -q --no-track -b feat/abc-1-x "$tdir/api" main || fail "could not make the task"
  commit_in "$tdir/api" orders.csv
  resume_row ABC-1 start done build
  resume_row ABC-1 build needs-human
  taken_by_b ABC-1
  : > "$TMP/herdr-calls.log"
  out=$("$E" task resume demo ABC-1 2>&1) && fail "task resume exited zero for a card mac-b took: $out"
  case $out in *"$(taken_says ABC-1) Nothing was resumed.") ;; *) fail "did not say mac-b took the card: $out" ;; esac
  taken_recorded ABC-1 "$(taken_left "$tdir")"
  [ "$(tab_calls)" = 0 ] && [ "$(hc_runs)" = 0 ] && [ -z "$(sends)" ] || fail "opened, started or typed something: $(hc_calls)"
  agent_ran && fail "started an agent"
  [ -f "$tdir/api/orders.csv" ] && has_branch "$HOME/Dev/api" feat/abc-1-x || fail "did not leave the task as it was"
  rm -f "$TMP/curl-calls.log"
  resume_refused 'ABC-1 was handed over to another machine' ABC-1
  [ "$(curl_count)" = 0 ] || fail "asked Linear again for a card recorded as handed over: $(curl_calls)"
}

# Anything but one card, one message and the two options is refused with
# the usage, before anything is asked of Herdr.
case_task_resume_refuses_a_bad_line() {
  resume_demo
  local args out
  for args in '' 'ABC-122 one two' 'ABC-122 --focus' "ABC-122 ''" 'not-a-card'; do
    eval "set -- $args"
    : > "$TMP/herdr-calls.log"
    out=$("$E" task resume demo "$@" 2>&1) && fail "task resume demo $args exited zero: $out"
    case $out in *'usage: ocnus task resume'* | *'which card?'* | *'is not a card ID'*) ;;
      *) fail "task resume demo $args did not say how to use it: $out" ;; esac
    [ "$(tab_calls)" = 0 ] || fail "task resume demo $args opened a tab"
  done
}

# A message that starts with -, such as one written as a list, is taken for
# an option unless it comes after --, which ends task resume's options: the
# command says so, and opens nothing. After --, it is the message. The tab
# gets it after the -- that ends its own command's options, and claude after
# -- too, so that neither takes it for an option.
case_task_resume_takes_a_dash_led_message_after_its_options() {
  resume_demo
  local msg=$'- Take the first option.\n- Then split the last slice.' out want
  : > "$TMP/herdr-calls.log"
  out=$("$E" task resume demo ABC-122 "$msg" 2>&1) && fail "took a message that starts with - without --: $out"
  case $out in *'unknown option for task resume: - Take the first option.'*'A message that starts with - goes after --.'*) ;;
    *) fail "did not say that a message that starts with - goes after --: $out" ;; esac
  [ "$(tab_calls)" = 0 ] || fail "opened a tab for a message taken for an option: $(cat "$TMP/herdr-calls.log")"
  out=$("$E" task resume demo ABC-122 -- "$msg" 2>&1) || fail "task resume with the message after -- exited non-zero: $out"
  want=$(jq -cn --arg e "$REPO/cli/ocnus" --arg m "$msg" '[[$e, "task", "resume", "demo", "ABC-122", "--in-tab", "--"], $m]')
  [ "$(last_call | sed 's/^do tab\.new //' | jq -c '[.argv, .task]' 2>&1)" = "$want" ] ||
    fail "did not give the tab the message after --: $(last_call)"
  (cd "$TMP" && "$E" task resume demo ABC-122 --in-tab -- "$msg") || fail "the tab's command took the message for an option"
  resumed_with "$P/demo" ocnus-write-up ABC-122 write-up "$RS_WRITE" "$msg"
}
