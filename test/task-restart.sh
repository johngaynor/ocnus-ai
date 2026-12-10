# Tests for `task restart`: ending a card's session in its tab once its
# agent's turn has ended, and starting a fresh session there, on the profile,
# model and effort its phase has now, whose first message carries the card
# on from its latest hand-off, and what it refuses. Sourced by test/run.sh.

# What the task areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/task.sh"

# The session IDs the cases record, as `task new` and `task build` would
# have chosen them.
RR_WRITE=11111111-1111-4111-8111-111111111111
RR_BUILD=22222222-2222-4222-8222-222222222222

# --- tasks: restarting a card's session fresh -------------------------------

# Record a hand-off of the card $1 of demo straight into the store: the step
# $2, the status $3, what comes next $4, the question $5, its options $6, the
# answer $7 and the reason $8, each left empty when it is not given. None of
# them may hold a '. The first makes the store, with a hand-off of ABC-9
# recorded as an agent records one.
#   restart_row <card> <step> <status> [<next>] [<question>] [<options>] [<answer>] [<reason>]
restart_row() {
  [ -f "$HOME/.config/ocnus/ocnus.db" ] ||
    printf 'step: define\nstatus: done\nnext: plan\nsummary: Done.\n' | "$E" task handoff demo ABC-9 >/dev/null ||
    fail "could not make the hand-off store"
  store_q "insert into handoffs (at, space, card, step, status, next, question, options, answer, reason)
    values ('$(date -u +%Y-%m-%dT%H:%M:%SZ)', 'demo', '$1', '$2', '$3', nullif('${4:-}', ''),
      nullif('${5:-}', ''), nullif('${6:-}', ''), nullif('${7:-}', ''), nullif('${8:-}', ''));" >/dev/null
}

# The space demo as card_demo sets it up, with an agent on PATH that notes
# how it was started (agent_stub) and a sleep that returns at once, and
# ABC-122 waiting on the human at define: its write-up session, RR_WRITE,
# recorded, with the transcript Claude Code keeps of it, whose path is OLD.
# Its tab, ABC-122, is open in the app and in herdr-core, with its agent in
# t1, whose turn has ended, and /exit leaves t1 with its shell.
restart_demo() {
  # The case runs in no terminal of a tab, whatever terminal runs the tests.
  unset HC_TERMINAL_ID
  card_demo
  agent_stub claude
  stub_sleep
  restart_row ABC-122 define needs-human '' 'Which slice comes first?' 'the API | the page'
  session_at ABC-122 write-up "$RR_WRITE" 10:00:00
  OLD=$(write_transcript "$RR_WRITE" "$P/demo")
  core_terminals ABC-122:t1
  herdr_tabs ABC-122:t1
  close_term t1 idle; close_term t1 shell after-send
}

# ABC-1 in its build phase, in a space that is set up already: its review
# step failed, in its task abc-1-x, which holds a worktree of api, WT. Its
# build session, RR_BUILD, is recorded, with no transcript: a fresh session
# needs none. Its tab, abc-1-x, has its agent in t3, whose turn has ended,
# and /exit leaves t3 with its shell.
restart_build_card() {
  WT=$P/demo/tasks/abc-1-x/api
  mkdir -p "$WT"
  : > "$WT/.git"
  restart_row ABC-1 start done refresh
  restart_row ABC-1 review failed '' '' '' '' 'the defect pass needs Agent(ocnus-defects) & the old profile has no such tool'
  session_at ABC-1 build "$RR_BUILD" 10:00:00
  core_terminals abc-1-x:t3
  herdr_tabs abc-1-x:t3
  close_term t3 idle; close_term t3 shell after-send
}

# What `task restart` types into the terminal $2, in the card $1's tab, once
# its agent has exited, as hc logs the send: the case's copy of ocnus,
# starting the fresh session of the phase $3 there.
#   typed_restart <card> <terminal> <write-up|research|build>
typed_restart() { printf "send %s '%s' task restart 'demo' %s --in-tab=%s" "$2" "$REPO/cli/ocnus" "$1" "$3"; }

# Fail unless the agent was started fresh in the folder $1, on the profile
# $2 with the model $3 and the effort $4 and the settings of the card $5 in
# the phase $6: given a new session ID, which is the card's newest session
# of that phase now, and a first message that starts with the phase's
# prompt, prompts/$7, filled in for the card, then a blank line.
#   started_fresh <folder> <profile> <model> <effort> <card> <phase> <prompt>
started_fresh() {
  local id msg
  agent_ran || { fail "the agent did not start"; return; }
  [ "$(cat "$TMP/agent-folder")" = "$1" ] || fail "the agent started in $(cat "$TMP/agent-folder"), not $1"
  [ "$(cat "$TMP/agent-argc")" = 7 ] || fail "the agent was given $(cat "$TMP/agent-argc") arguments, not 7: $(agent_args)"
  [ "$(agent_arg 1)" = "--agent=$2" ] || fail "the first argument is '$(agent_arg 1)', not --agent=$2"
  [ "$(agent_arg 2)" = --strict-mcp-config ] || fail "the second argument is '$(agent_arg 2)'"
  [ "$(agent_arg 3)" = "--mcp-config=$REPO/agents/linear-mcp.json" ] || fail "the third argument is '$(agent_arg 3)'"
  [ "$(agent_arg 4)" = "--model=$3" ] || fail "the fourth argument is '$(agent_arg 4)', not --model=$3"
  [ "$(agent_arg 5)" = "--effort=$4" ] || fail "the fifth argument is '$(agent_arg 5)', not --effort=$4"
  [ "$(agent_arg 6)" = "$(usage_settings demo "$5" "$6" subscription)" ] ||
    fail "the sixth argument is not the settings of $5 in its $6 phase: $(agent_arg 6)"
  msg=$(cat "$TMP/agent-message")
  [ "$(agent_arg 7)" = "$msg" ] || fail "the first message is not the last argument"
  id=$(cat "$TMP/agent-session" 2>/dev/null)
  [[ $id =~ $UUID4 ]] || fail "the agent was not given a new session ID: '$id'"
  [ "$id" != "$RR_WRITE" ] && [ "$id" != "$RR_BUILD" ] || fail "the agent was given the old session's ID: $id"
  [ "$(cat "$TMP/agent-session-at" 2>/dev/null)" = '7 8' ] ||
    fail "--session-id= is not the last flag before the first message: argument $(cat "$TMP/agent-session-at" 2>&1)"
  [ "$(sessions_of "$5" | grep "^$6 " | tail -n 1)" = "$6 claude $id" ] ||
    fail "the fresh session is not $5's newest $6 session: $(sessions_of "$5")"
  case $msg in
    "$(sed -e "s/{card}/$5/g" -e "s/{space}/demo/g" "$REPO/prompts/$7")"$'\n\n'*) ;;
    *) fail "the first message does not start with $7, filled in for $5, and a blank line: $msg" ;;
  esac
  case $msg in *'{'[a-z]*'}'*) fail "a placeholder was left in the first message: $msg" ;; esac
}

# Fail unless the first message the agent was given says each text given.
#   message_says <text>...
message_says() {
  local msg want
  msg=$(cat "$TMP/agent-message" 2>/dev/null)
  for want in "$@"; do
    case $msg in *"$want"*) ;; *) fail "the first message does not say '$want': $msg" ;; esac
  done
}

# Fail unless `task restart demo` with the arguments given exits non-zero,
# saying $1 and that nothing was changed, with nothing typed into a
# terminal, no tab opened, no terminal started in herdr-core, no agent
# started and no session recorded.
#   restart_refused <what it says> <argument>...
restart_refused() {
  local want=$1 out before
  shift
  : > "$TMP/herdr-calls.log"
  rm -f "$TMP/hc-calls.log" "$TMP/agent-folder"
  before=$(store_q 'select count(*) from sessions')
  if out=$("$E" task restart demo "$@" 2>&1); then fail "task restart demo $* exited zero: $out"; return; fi
  case $out in *"$want"*) ;; *) fail "task restart demo $* did not say '$want': $out" ;; esac
  case $out in *'Nothing was changed.') ;; *) fail "task restart demo $* did not say nothing was changed: $out" ;; esac
  [ -z "$(sends)" ] || fail "task restart demo $* typed into a terminal: $(sends)"
  [ "$(tab_calls)" = 0 ] || fail "task restart demo $* opened a tab: $(cat "$TMP/herdr-calls.log")"
  [ "$(hc_runs)" = 0 ] || fail "task restart demo $* started a terminal in herdr-core: $(hc_calls)"
  ! agent_ran || fail "task restart demo $* started an agent"
  [ "$(store_q 'select count(*) from sessions')" = "$before" ] || fail "task restart demo $* recorded a session"
}

# A write-up card whose agent's turn has ended gets /exit in its tab, which
# ends its session, then the command that starts the fresh one typed into
# the tab's shell, sent without the identity of the terminal it ran in. In
# the tab, that starts claude in the space's folder, wherever it is run, on
# the write-up profile with the model and effort it has now, with a new
# session ID, recorded as the card's newest write-up session. The old
# session's transcript is kept.
case_task_restart_starts_a_write_up_card_fresh_in_its_tab() {
  restart_demo
  local out
  "$E" profile set write-up model sonnet >/dev/null && "$E" profile set write-up effort high >/dev/null ||
    fail "could not set the write-up profile's model and effort"
  callers_afresh
  out=$(HC_TERMINAL_ID=t6 "$E" task restart demo abc-122 2>&1) || fail "task restart exited non-zero: $out"
  [ "$(sends)" = "send t1 /exit
$(typed_restart ABC-122 t1 write-up)" ] || fail "did not end the session, then type the fresh start into the tab's shell: $(sends)"
  [ "$(send_callers | sort -u)" = 'send t1 -' ] || fail "sent with the identity of the terminal it ran in: $(send_callers)"
  [ "$(tab_calls)" = 0 ] && [ "$(hc_runs)" = 0 ] || fail "opened a tab or started a terminal: $(hc_calls)"
  case $out in *"Restarted ABC-122's write-up session in its tab ABC-122, in t1"*) ;;
    *) fail "did not say it restarted the session: $out" ;; esac

  (cd "$TMP" && "$E" task restart demo ABC-122 --in-tab=write-up) || fail "task restart --in-tab exited non-zero"
  started_fresh "$P/demo" ocnus-write-up sonnet high ABC-122 write-up task-new.md
  [ "$(cat "$TMP/agent-env" 2>/dev/null)" = 'unset|unset' ] ||
    fail "the write-up agent was named a space and card: $(cat "$TMP/agent-env" 2>/dev/null)"
  [ "$(cat "$TMP/agent-anthropic" 2>/dev/null)" = 'unset|unset' ] ||
    fail "the agent was started with the Anthropic variables: $(cat "$TMP/agent-anthropic" 2>/dev/null)"
  [ -f "$OLD" ] || fail "the old session's transcript is gone: $OLD"
  [ "$(sessions_of ABC-122 | grep -c '^write-up ')" = 2 ] || fail "did not record one fresh session: $(sessions_of ABC-122)"
}

# A card in its build phase is restarted in its task's tab, named after the
# task's folder, with the Herdr app closed as with it open: the fresh
# session starts in the task's worktree, on the build profile, named its
# space and card as `task build` names them. Its old session needs no
# transcript, since nothing of it is continued.
case_task_restart_starts_a_build_card_fresh_in_its_task() {
  unset HC_TERMINAL_ID
  card_demo
  agent_stub claude
  stub_sleep
  restart_build_card
  app_closed
  local out
  out=$("$E" task restart demo ABC-1 2>&1) || fail "task restart exited non-zero: $out"
  [ "$(sends)" = "send t3 /exit
$(typed_restart ABC-1 t3 build)" ] || fail "did not end the build session, then type the fresh start into the tab's shell: $(sends)"
  case $out in *"Restarted ABC-1's build session in its tab abc-1-x, in t3"*) ;;
    *) fail "did not say it restarted the build session: $out" ;; esac
  (cd "$TMP" && "$E" task restart demo ABC-1 --in-tab=build) || fail "task restart --in-tab exited non-zero"
  started_fresh "$WT" ocnus-build opus xhigh ABC-1 build task-build.md
  [ "$(cat "$TMP/agent-env" 2>/dev/null)" = 'demo|ABC-1' ] ||
    fail "the build agent was not named its space and card: $(cat "$TMP/agent-env" 2>/dev/null)"
}

# An agent whose turn goes on is waited for: no /exit is sent until hc says
# its turn has ended, and the fresh start is typed only once it has exited.
case_task_restart_waits_for_the_turn_to_end() {
  restart_demo
  local out
  close_term t1 working; close_term t1 idle after-wait
  out=$("$E" task restart demo ABC-122 2>&1) || fail "task restart exited non-zero: $out"
  [ "$(grep -E '^(wait t1$|send t1 )' "$TMP/hc-calls.log")" = "wait t1
send t1 /exit
$(typed_restart ABC-122 t1 write-up)" ] || fail "did not wait for the turn to end before /exit, then type the fresh start: $(hc_calls)"
  case $out in *'t1 is working: waiting for its turn to end'*) ;; *) fail "did not say it waits for the turn: $out" ;; esac
  (cd "$P/demo" && "$E" task restart demo ABC-122 --in-tab=write-up) || fail "task restart --in-tab exited non-zero"
  agent_ran || fail "the fresh session did not start"
  [ -f "$OLD" ] || fail "the old session's transcript is gone: $OLD"
}

# The card may move on while its agent's turn goes on, so once the turn has
# ended it is asked again, before anything is typed into the tab: a close
# that started meanwhile, as the one that parks the card once its agent
# asks, or the card's agent having started its task, leaves the old session
# ended, nothing typed and no session recorded. In the tab,
# `--in-tab=<phase>` refuses the same way, and refuses a card whose session
# to restart is no longer of the phase ended there.
case_task_restart_asks_again_once_the_turn_has_ended() {
  restart_demo
  local out asked db=$HOME/.config/ocnus/ocnus.db
  asked=$(store_q "select max(id) from handoffs where card = 'ABC-122'")
  # The agent asks as its turn ends, which starts the close that parks the
  # card.
  cp "$TMP/hc-ls.json" "$TMP/hc-ls.before"
  close_waits ABC-122 '' "$asked"
  mv "$TMP/hc-ls.json" "$TMP/hc-ls.json.on-wait"
  mv "$TMP/hc-ls.before" "$TMP/hc-ls.json"
  on_wait "$TMP/hc-ls.json"
  close_term t1 working; close_term t1 idle after-wait
  out=$("$E" task restart demo ABC-122 2>&1) && fail "task restart exited zero when a close started during the turn: $out"
  [ "$(grep -E '^(wait t1$|send t1 )' "$TMP/hc-calls.log")" = "wait t1
send t1 /exit" ] || fail "did more than wait for the turn and end the session when a close started: $(hc_calls)"
  case $out in
    *"ABC-122's write-up session is being put away"*"Its old write-up session in t1 has ended, as said above, and nothing was typed there.") ;;
    *) fail "did not say a close waits, and that nothing was typed: $out" ;;
  esac
  ! agent_ran || fail "started an agent when a close started during the turn"
  [ "$(sessions_of ABC-122)" = "write-up claude $RR_WRITE" ] || fail "recorded a session: $(sessions_of ABC-122)"
  restart_refused "ABC-122's write-up session is being put away" ABC-122 --in-tab=write-up
  close_ends ABC-122 '' "$asked"

  # The agent starts the card's task as its turn ends: the card is in its
  # build phase, with its build session recorded in its task.
  cp "$db" "$TMP/db.before"
  restart_row ABC-122 start done refresh
  session_at ABC-122 build "$RR_BUILD" 10:05:00
  mv "$db" "$db.on-wait"
  mv "$TMP/db.before" "$db"
  mkdir -p "$P/demo/tasks/abc-122-x/api"
  : > "$P/demo/tasks/abc-122-x/api/.git"
  on_wait "$db"
  close_term t1 working; close_term t1 idle after-wait; close_term t1 shell after-send
  : > "$TMP/hc-calls.log"
  out=$("$E" task restart demo ABC-122 2>&1) && fail "task restart exited zero when the card moved on during the turn: $out"
  [ "$(grep -E '^(wait t1$|send t1 )' "$TMP/hc-calls.log")" = "wait t1
send t1 /exit" ] || fail "did more than wait for the turn and end the session when the card moved on: $(hc_calls)"
  case $out in
    *"ABC-122's session to restart is its build session now, not its write-up session"*"Its old write-up session in t1 has ended, as said above, and nothing was typed there.") ;;
    *) fail "did not say the card moved on, and that nothing was typed: $out" ;;
  esac
  ! agent_ran || fail "started an agent when the card moved on during the turn"
  [ "$(sessions_of ABC-122)" = "write-up claude $RR_WRITE
build claude $RR_BUILD" ] || fail "recorded a session: $(sessions_of ABC-122)"
  # In the tab: a fresh write-up session for a card in its build phase, and
  # a fresh build session while its close waits.
  restart_refused "ABC-122's session to restart is its build session now, not its write-up session" ABC-122 --in-tab=write-up
  close_waits ABC-122 build
  restart_refused "ABC-122's build session is being put away" ABC-122 --in-tab=build
}
# A tab of the card's that holds only its shell, as once its agent has
# exited there, has nothing to end: the fresh start is typed into its shell
# alone.
case_task_restart_types_into_a_tab_that_holds_only_its_shell() {
  restart_demo
  local out
  close_term t1 shell
  rm -f "$TMP/hc-get-t1.after-send.json"
  out=$("$E" task restart demo ABC-122 2>&1) || fail "task restart exited non-zero: $out"
  [ "$(sends)" = "$(typed_restart ABC-122 t1 write-up)" ] || fail "did not type the fresh start, and that alone: $(sends)"
  case $out in *"Restarted ABC-122's write-up session in its tab ABC-122, in t1"*) ;;
    *) fail "did not say it restarted the session: $out" ;; esac
  # hc refusing the text is said, and nothing more is done.
  : > "$TMP/hc-send-fails"
  rm -f "$TMP/hc-calls.log"
  out=$("$E" task restart demo ABC-122 2>&1) && fail "task restart exited zero when hc refused the text: $out"
  case $out in *"could not type the command into t1, in ABC-122's tab ABC-122: the terminal did not take the text"*) ;;
    *) fail "did not say the command could not be typed: $out" ;; esac
}

# Run in the card's own tab, in its shell once its agent has exited, it
# starts the fresh session there, in its own place, and types nothing: its
# own terminal is no agent of the card's. Run by the card's agent, in its own
# terminal, it is refused, since it would wait on its own turn.
case_task_restart_starts_fresh_in_the_cards_own_tab() {
  restart_demo
  local out
  # Its own ocnus is in the foreground, and reports no status.
  close_term t1 program
  out=$(cd "$TMP" && HC_TERMINAL_ID=t1 "$E" task restart demo ABC-122 2>&1) ||
    fail "task restart exited non-zero in the card's tab: $out"
  started_fresh "$P/demo" ocnus-write-up opus xhigh ABC-122 write-up task-new.md
  [ -z "$(sends)" ] || fail "typed into a terminal: $(sends)"
  case $out in *"Restarting ABC-122's write-up session here, in its tab ABC-122"*) ;;
    *) fail "did not say it restarts the session here: $out" ;; esac
  for out in working idle; do
    close_term t1 "$out"
    HC_TERMINAL_ID=t1 restart_refused "this runs in ABC-122's tab ABC-122, in t1, where its agent runs" ABC-122
  done
}

# The first message carries the card on from its latest hand-off: it names
# the step, how it ended and what to do. After done, it goes on to the step
# next; after failed, it runs the step again, given the reason; after
# needs-human, it asks the recorded question again, with its options,
# without recording it again; after the pr step's wait for the pull request
# below, it runs the pr step again from the top, asking nothing; after
# answered, it carries on from the answer. The phase's prompt comes first:
# the quick path's for a card whose latest start names quick next, and the
# research prompt for a researched card, whose session starts in the
# space's folder on the write-up profile, at research and at define, with
# its research task there or gone, until the card is approved.
case_task_restart_carries_on_from_the_latest_handoff() {
  restart_demo
  restart_build_card
  local rt=$P/demo/tasks/abc-2-how-are-orders-exported
  # The build card's review step failed, saying why, with a & in it.
  (cd "$TMP" && "$E" task restart demo ABC-1 --in-tab) || fail "task restart --in-tab exited non-zero for review failed"
  started_fresh "$WT" ocnus-build opus xhigh ABC-1 build task-build.md
  message_says 'the `review` step ended `failed`' 'Run the `review` step again with the sdlc-review skill' \
    'the defect pass needs Agent(ocnus-defects) & the old profile has no such tool'
  restart_row ABC-1 pr needs-human '' 'Merge https://github.com/acme/api/pull/7. Tell me here if you want a change instead.' \
    'merged | a change you want made | stop here'
  (cd "$TMP" && "$E" task restart demo ABC-1 --in-tab) || fail "task restart --in-tab exited non-zero for pr needs-human"
  message_says 'the `pr` step ended `needs-human`' 'with the sdlc-pr skill' \
    'Merge https://github.com/acme/api/pull/7. Tell me here if you want a change instead.' \
    'merged | a change you want made | stop here' "don't record it again"
  # The build card's pr step waits for the pull request below to open.
  restart_row ABC-1 pr waiting
  (cd "$TMP" && "$E" task restart demo ABC-1 --in-tab) || fail "task restart --in-tab exited non-zero for pr waiting"
  message_says 'the `pr` step ended `waiting`' 'waiting for the pull request of the slice below to open' \
    'Go back into the `pr` step with the sdlc-pr skill, and run it from the top' 'record the wait again' 'asking me nothing'

  # The write-up card's define step asked a question.
  (cd "$TMP" && "$E" task restart demo ABC-122 --in-tab) || fail "task restart --in-tab exited non-zero for define needs-human"
  message_says 'the `define` step ended `needs-human`' 'with the sdlc-define skill' 'Which slice comes first?' 'the API | the page'
  restart_row ABC-122 define answered '' '' '' 'the API first'
  (cd "$TMP" && "$E" task restart demo ABC-122 --in-tab) || fail "task restart --in-tab exited non-zero for define answered"
  message_says 'the `define` step ended `answered`' 'the API first' 'with the sdlc-define skill'
  restart_row ABC-122 breakdown done start
  (cd "$TMP" && "$E" task restart demo ABC-122 --in-tab) || fail "task restart --in-tab exited non-zero for breakdown done"
  started_fresh "$P/demo" ocnus-write-up opus xhigh ABC-122 write-up task-new.md
  message_says 'the `breakdown` step ended `done`' 'Its `next` is `start`' 'go straight on to it'

  # A quick card.
  restart_row ABC-122 new done quick
  restart_row ABC-122 quick needs-human '' 'Approve it?' 'approve | write it up fully'
  (cd "$TMP" && "$E" task restart demo ABC-122 --in-tab) || fail "task restart --in-tab exited non-zero for a quick card"
  started_fresh "$P/demo" ocnus-write-up opus xhigh ABC-122 write-up task-quick.md
  message_says 'the `quick` step ended `needs-human`' 'with the sdlc-quick skill' 'Approve it?'

  # A researched card, in the space's folder, its research task there.
  mkdir -p "$rt/api"
  : > "$rt/api/.git"
  restart_row ABC-2 new done research
  restart_row ABC-2 research needs-human '' 'Which things should the card do?' 'all of them | look further'
  session_at ABC-2 write-up "$RR_WRITE" 11:00:00
  (cd "$TMP" && "$E" task restart demo ABC-2 --in-tab) || fail "task restart --in-tab exited non-zero for a researched card"
  started_fresh "$P/demo" ocnus-write-up opus xhigh ABC-2 write-up task-research.md
  message_says 'the `research` step ended `needs-human`' 'with the sdlc-research skill' 'Which things should the card do?'
  # At define, with its research task gone.
  rm -rf "$rt"
  restart_row ABC-2 research answered '' '' '' 'all of them'
  restart_row ABC-2 research done define
  restart_row ABC-2 define needs-human '' 'Which users?' 'managers | everyone'
  (cd "$TMP" && "$E" task restart demo ABC-2 --in-tab) || fail "task restart --in-tab exited non-zero for a researched card at define"
  started_fresh "$P/demo" ocnus-write-up opus xhigh ABC-2 write-up task-research.md
  message_says 'the `define` step ended `needs-human`' 'with the sdlc-define skill' 'Which users?'
  # Once approved, its research is over: the write-up's first message, which
  # goes straight on to task start.
  restart_row ABC-2 breakdown done start
  (cd "$TMP" && "$E" task restart demo ABC-2 --in-tab) || fail "task restart --in-tab exited non-zero for an approved researched card"
  started_fresh "$P/demo" ocnus-write-up opus xhigh ABC-2 write-up task-new.md
  message_says 'the `breakdown` step ended `done`' 'Its `next` is `start`' 'go straight on to it'
}

# The fresh session is the card's newest session of its phase, so `task
# resume` and `task build --continue`, which ocnus's watch types to wake an
# agent, continue it, not the old one.
case_task_restart_is_the_newest_session_of_its_phase() {
  unset HC_TERMINAL_ID
  card_demo
  agent_stub claude
  restart_build_card
  local id
  (cd "$TMP" && "$E" task restart demo ABC-1 --in-tab) || fail "task restart --in-tab exited non-zero"
  id=$(cat "$TMP/agent-session" 2>/dev/null)
  [ -n "$id" ] || { fail "the fresh session was given no ID"; return; }
  write_transcript "$id" "$WT" >/dev/null
  write_transcript "$RR_BUILD" "$WT" >/dev/null
  rm -f "$TMP/agent-folder"
  (cd "$TMP" && "$E" task resume demo ABC-1 --in-tab -- 'Go on.') || fail "task resume --in-tab exited non-zero"
  [ "$(agent_arg 7)" = "--resume=$id" ] || fail "task resume did not continue the fresh session, $id: $(agent_args)"
  rm -f "$TMP/agent-folder"
  (cd "$WT" && "$E" task build demo ABC-1 --continue 'Go on.') || fail "task build --continue exited non-zero"
  [ "$(agent_arg 7)" = "--resume=$id" ] || fail "task build --continue did not continue the fresh session, $id: $(agent_args)"
}

# The fresh session is recorded with the hash of the profile it starts on,
# as it is now, so that `task log` marks its card out of date no more
# (cli/lib/sessions.sh), and a session `task resume` continues gets the hash
# of the profile as it is now on its row, since claude starts on it then
# too, and no row of its own.
case_task_restart_records_the_profile_it_starts_on() {
  restart_demo
  restart_build_card
  profile_is ocnus-build 'The build profile, with a tool more.'
  (cd "$TMP" && "$E" task restart demo ABC-1 --in-tab) || fail "task restart --in-tab exited non-zero"
  [ "$(profiles_of ABC-1)" = "build -
build $(profile_sum ocnus-build)" ] ||
    fail "the fresh session was not recorded with the hash of the build profile now: $(profiles_of ABC-1)"
  profile_is ocnus-write-up 'The write-up profile, with a tool more.'
  (cd "$TMP" && "$E" task resume demo ABC-122 --in-tab -- 'Go on.') || fail "task resume --in-tab exited non-zero"
  [ "$(agent_arg 7)" = "--resume=$RR_WRITE" ] || fail "task resume did not continue $RR_WRITE: $(agent_args)"
  [ "$(profiles_of ABC-122)" = "write-up $(profile_sum ocnus-write-up)" ] ||
    fail "task resume did not give the session's row the hash of the write-up profile now: $(profiles_of ABC-122)"
}

# A card with no session to restart is refused, and so is one whose tab is
# closed, with a pointer to `task resume`, and one whose tab runs a program
# that reports no status: a card that has ended, merged or closed, one with
# no session recorded for its phase, one whose session ran on another
# harness, a harness here other than claude, and a build phase with no task.
# So is one whose session a `task close` still waits to put away, as the one
# that parks the card for its question, or the card list's Close, since its
# tab may yet close with the fresh session in it. Each says why, and nothing
# is typed, opened, started or recorded. In the tab, the same checks stop
# `--in-tab` before any agent starts.
case_task_restart_refuses_what_it_cannot_restart() {
  local asked closing="session is being put away: a task close waits in herdr-core for its agent's turn to end, and its tab may close yet. Try again once it has ended."
  restart_demo
  asked=$(store_q "select max(id) from handoffs where card = 'ABC-122'")
  close_waits ABC-122 '' "$asked"
  restart_refused "ABC-122's write-up $closing" ABC-122
  close_ends ABC-122 '' "$asked"
  close_waits ABC-122
  restart_refused "ABC-122's write-up $closing" ABC-122
  close_ends ABC-122
  close_term t1 program
  restart_refused "ABC-122's tab ABC-122 runs a program that reports no status" ABC-122
  restart_refused 'so its session was not restarted. End what runs there, so that the tab holds its own shell, then run this again. Nothing was changed.' ABC-122
  rm -f "$TMP/hc-ls.json" "$TMP/herdr-ls.json"
  restart_refused "ABC-122's tab is closed, so there is no session in it to restart. To open it again and continue its session, run: ocnus task resume demo ABC-122" ABC-122

  restart_refused 'ABC-123 has no write-up session recorded' ABC-123
  restart_refused 'ABC-123 has no write-up session recorded' ABC-123 --in-tab
  session_at ABC-123 write-up '' 10:00:00
  restart_refused "ABC-123's write-up session runs on 'codex'" ABC-123
  OCNUS_HARNESS=codex restart_refused "the harness here is 'codex'" ABC-122
  OCNUS_HARNESS=codex restart_refused "the harness here is 'codex'" ABC-122 --in-tab

  # A build phase whose task is not there.
  restart_row ABC-125 start done refresh
  session_at ABC-125 build "$RR_BUILD" 10:00:00
  restart_refused 'ABC-125 has no task on this machine' ABC-125

  restart_row ABC-122 define done merged
  restart_refused 'ABC-122 has ended' ABC-122
  restart_refused 'ABC-122 has ended' ABC-122 --in-tab

  # The close of a build session, in its task's tab.
  restart_build_card
  close_waits ABC-1 build
  restart_refused "ABC-1's build $closing" ABC-1
}

# A card whose Claude Code agent is idle in its tab but reports no status to
# Herdr, its claude carrying the card's turn hooks for its phase and its
# turn file saying start or stop, written from that terminal since the
# card's latest hand-off, is restarted as one whose agent reports idle: its
# session gets /exit, then the fresh start is typed into the tab's shell, in
# the write-up tab and in the task's tab. Before this change it was refused,
# as a program that reports no status.
case_task_restart_restarts_an_idle_agent_that_reports_no_status() {
  restart_demo
  close_term t1 claude:ABC-122:write-up
  turn_at ABC-122 write-up start t1
  local out
  out=$("$E" task restart demo ABC-122 2>&1) || fail "task restart exited non-zero for a write-up agent that reports no status: $out"
  [ "$(sends)" = "send t1 /exit
$(typed_restart ABC-122 t1 write-up)" ] || fail "did not end the write-up session, then type the fresh start into the tab's shell: $(sends)"
  case $out in *"Restarted ABC-122's write-up session in its tab ABC-122, in t1"*) ;;
    *) fail "did not say it restarted the write-up session: $out" ;; esac
  restart_build_card
  close_term t3 claude:ABC-1:build
  turn_at ABC-1 build stop t3
  rm -f "$TMP/hc-calls.log"
  out=$("$E" task restart demo ABC-1 2>&1) || fail "task restart exited non-zero for a build agent that reports no status: $out"
  [ "$(sends)" = "send t3 /exit
$(typed_restart ABC-1 t3 build)" ] || fail "did not end the build session, then type the fresh start into the tab's shell: $(sends)"
}

# A build agent that ended its turn while a background shell its session
# started still runs, as one waiting for its tests, reads /exit as the
# command, then shows Claude Code's "Background work is running" dialog,
# while hc says it is working and that it started on /exit. `task restart`
# reads the turn file, which says stop, so it takes no turn to have begun,
# chooses "Exit and stop tasks" in the dialog, and once the agent has exited
# types the fresh start into the tab's shell. Before this change it said the
# agent took /exit as a message, exited non-zero and started nothing.
case_task_restart_restarts_an_agent_whose_ended_turn_left_a_shell_running() {
  restart_demo
  restart_build_card
  local out
  close_term t3 working
  turn_at ABC-1 build stop t3
  : > "$TMP/hc-send-starts"
  rm -f "$TMP/hc-get-t3.after-send.json"
  close_term t3 shell after-keys
  exit_dialog t3
  rm -f "$TMP/hc-calls.log"
  out=$("$E" task restart demo ABC-1 2>&1) || fail "task restart exited non-zero for an agent at the exit dialog: $out"
  [ "$(grep -E '^(send|keys) ' "$TMP/hc-calls.log")" = "send t3 /exit
keys t3 1
$(typed_restart ABC-1 t3 build)" ] || fail "did not send /exit, choose Exit and stop tasks, then type the fresh start: $(hc_calls)"
  case $out in *'t3 asked to confirm its exit, as Claude Code does while background work runs, so chose Exit and stop tasks'*) ;;
    *) fail "did not say it chose Exit and stop tasks: $out" ;; esac
  case $out in *"Restarted ABC-1's build session in its tab abc-1-x, in t3"*) ;;
    *) fail "did not say it restarted the build session: $out" ;; esac
}

# A program in the card's tab that reports no status and is not the card's
# own agent at rest is never ended: `task restart` refuses it, as a program
# that reports no status, with nothing typed or started. That is a program
# whose arguments lack the card's turn hooks, as an editor the human runs in
# the tab, whatever the turn file says; a claude given another card's turn
# hooks, or those of the card's other phase; and the card's own claude
# whose turn file says go, as in a turn, or says start from before the
# card's latest hand-off.
case_task_restart_leaves_alone_what_is_not_the_cards_resting_agent() {
  restart_demo
  store_q "update handoffs set at = strftime('%Y-%m-%dT%H:%M:%SZ', 'now', '-300 seconds') where card = 'ABC-122';" >/dev/null
  local what
  for what in 'a program without the hooks' "another card's hooks" "the other phase's hooks" 'a turn going on' \
      'a start before the hand-off'; do
    rm -rf "$HOME/.config/ocnus/turns"
    close_term t1 claude:ABC-122:write-up
    case $what in
      'a program without the hooks') close_term t1 program && turn_at ABC-122 write-up stop t1 ;;
      "another card's hooks")
        close_term t1 claude:ABC-9:write-up && turn_at ABC-122 write-up start t1 && turn_at ABC-9 write-up start t1
        ;;
      "the other phase's hooks")
        close_term t1 claude:ABC-122:build && turn_at ABC-122 write-up start t1 && turn_at ABC-122 build start t1
        ;;
      'a turn going on') turn_at ABC-122 write-up go t1 ;;
      'a start before the hand-off') turn_at ABC-122 write-up start t1 400 ;;
    esac
    restart_refused "ABC-122's tab ABC-122 runs a program that reports no status" ABC-122
  done
}

# A card handed over to another machine is that machine's now: task restart
# refuses it here, in its tab or not, picked up or not, saying so, with
# nothing typed into its tab, until it is picked up here again.
case_task_restart_leaves_a_handed_over_card_alone() {
  restart_demo
  restart_row ABC-122 handover done
  restart_refused 'ABC-122 was handed over to another machine, so this machine leaves it alone until it is picked up here again with task pickup' ABC-122
  restart_refused 'ABC-122 was handed over to another machine' ABC-122 --in-tab
  restart_refused 'ABC-122 was handed over to another machine' ABC-122 --in-tab=write-up --picked-up=mac-b
}

# A card another machine has taken since, as with task pickup --take, is
# that machine's: task restart asks Linear who holds it, records it as
# handed over here, naming its task and the commit origin lacks, and stops
# before it ends the session in its tab, leaving the task as it was. A
# second restart finds it handed over, as one handed over from here.
case_task_restart_stops_at_a_card_another_machine_took() {
  restart_demo
  local out tdir=$P/demo/tasks/abc-1-x
  make_git_repo "$HOME/Dev/api"
  "$E" space add demo "$HOME/Dev/api" >/dev/null || fail "space add exited non-zero"
  git -C "$HOME/Dev/api" worktree add -q --no-track -b feat/abc-1-x "$tdir/api" main || fail "could not make the task"
  commit_in "$tdir/api" orders.csv
  restart_row ABC-1 start done build
  restart_row ABC-1 review failed '' '' '' '' 'The tests fail.'
  taken_by_b ABC-1 ABC-122
  : > "$TMP/herdr-calls.log"
  out=$("$E" task restart demo ABC-1 2>&1) && fail "task restart exited zero for a card mac-b took: $out"
  case $out in *"$(taken_says ABC-1) Nothing was restarted.") ;; *) fail "did not say mac-b took the card: $out" ;; esac
  taken_recorded ABC-1 "$(taken_left "$tdir")"
  [ -f "$tdir/api/orders.csv" ] && has_branch "$HOME/Dev/api" feat/abc-1-x || fail "did not leave the task as it was"
  # A write-up card has no task, so nothing of it is left here: its tab is
  # open, and nothing is typed into it.
  out=$("$E" task restart demo ABC-122 2>&1) && fail "task restart exited zero for ABC-122, which mac-b took: $out"
  case $out in *"$(taken_says ABC-122) Nothing was restarted.") ;; *) fail "did not say mac-b took ABC-122: $out" ;; esac
  taken_recorded ABC-122
  [ -z "$(sends)" ] && [ "$(tab_calls)" = 0 ] || fail "typed into the tab or opened one: $(sends) $(cat "$TMP/herdr-calls.log")"
  restart_refused 'ABC-1 was handed over to another machine' ABC-1
  restart_refused 'ABC-122 was handed over to another machine' ABC-122
}

# An agent that does not exit on /exit, as one that takes it as a message,
# is left running, and no fresh session is started or typed. It began a turn
# on /exit, as its turn hooks wrote go from t1 since it was sent, so restart
# says so at once, with no wait for it to exit and no key pressed.
case_task_restart_starts_nothing_when_the_agent_does_not_exit() {
  restart_demo
  local out
  : > "$TMP/hc-send-starts"
  mkdir -p "$HOME/.config/ocnus/turns/demo"
  printf '%s' "$(turn_file demo ABC-122 write-up)" > "$TMP/hc-send-turn-t1"
  out=$("$E" task restart demo ABC-122 2>&1) && fail "task restart exited zero when the agent did not exit: $out"
  [ "$(sends)" = 'send t1 /exit' ] || fail "typed more than /exit: $(sends)"
  [ -z "$(sleeps)" ] || fail "waited for an agent that took /exit as a message: $(sleeps)"
  ! grep -q '^keys ' "$TMP/hc-calls.log" || fail "pressed a key in the tab: $(hc_calls)"
  case $out in *'t1 took /exit as a message, not as the command, and began a turn on it'*) ;;
    *) fail "did not say the agent took /exit as a message: $out" ;; esac
  case $out in *"left ABC-122's write-up session running in t1"*) ;; *) fail "did not say the session was left running: $out" ;; esac
  [ "$(sessions_of ABC-122)" = "write-up claude $RR_WRITE" ] || fail "recorded a session: $(sessions_of ABC-122)"
}

# Anything but one card and --in-tab, or --in-tab= with a phase, is refused
# with the usage, before anything is asked of Herdr.
case_task_restart_refuses_a_bad_line() {
  restart_demo
  local args out
  for args in '' 'ABC-122 ABC-123' 'ABC-122 --focus' 'ABC-122 --in-tab=review' 'not-a-card' \
    'ABC-122 --picked-up=mac-a' 'ABC-122 --in-tab --picked-up=mac-a' \
    "ABC-122 --in-tab=write-up '--picked-up=mac a'" 'ABC-122 --in-tab=write-up --picked-up='; do
    eval "set -- $args"
    : > "$TMP/herdr-calls.log"
    rm -f "$TMP/hc-calls.log"
    out=$("$E" task restart demo "$@" 2>&1) && fail "task restart demo $args exited zero: $out"
    case $out in *'usage: ocnus task restart'* | *'which card?'* | *'is not a card ID'*) ;;
      *) fail "task restart demo $args did not say how to use it: $out" ;; esac
    [ -z "$(hc_calls)" ] && [ "$(tab_calls)" = 0 ] || fail "task restart demo $args asked Herdr something: $(hc_calls)"
  done
}
