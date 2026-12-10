# Tests for ocnus's watch waking the card's agent when its pull request is in
# conflict with its default branch, was closed without merging, or has a
# check that failed. Sourced by test/run.sh.

# What the task areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/task.sh"

# --- tasks: ocnus's watch wakes the agent -----------------------------------

# What ocnus's watch tells ABC-1's agent when its pull request in api is
# in conflict with its default branch, or was closed without merging: what
# was seen, and what to do as sdlc-pr says, with no watch to start.
WAKE_CONFLICT="ocnus-merges: $API_PR is in conflict with its default branch. Bring it up to date, as sdlc-pr says."
WAKE_CLOSED="ocnus-merges: $API_PR was closed without merging. Ask the human whether to stop, as sdlc-pr says."
# ABC-1's agent in its task's tab, in t1, with its status $1 as hc_term takes
# it, or exited, with the tab's own shell in the foreground, for shell, or at
# rest, for rest: its claude, carrying the card's build turn hooks, reports
# no status, and its turn file says stop, written from t1 now.
agent_in_tab() {
  core_terminals abc-1-x:t1
  case $1 in
    shell) hc_term t1 none '' shell ;;
    rest) hc_term t1 none '' claude:ABC-1:build && turn_at ABC-1 build stop t1 ;;
    *) hc_term t1 "$1" ;;
  esac
}
# Where ocnus's watch notes what it woke ABC-1's agent for.
abc1_woke() { printf '%s' "$HOME/.config/ocnus/merges/demo/ABC-1.woke"; }
# Forget what the watch woke the agent for, for a case that starts again.
forget_wakes() { rm -rf "$HOME/.config/ocnus/merges"; }
# Put ABC-1's rows back to the first time it asked the human to merge.
abc1_back() {
  store_q "delete from handoffs where card = 'ABC-1' and id > (select min(id) from handoffs
    where card = 'ABC-1' and step = 'pr' and status = 'needs-human');" >/dev/null
}

# A pull request in conflict with its default branch, or closed without
# merging: an agent idle in the task's tab, or whose turn is done, is told
# what was seen and to bring it up to date, or to ask the human whether to
# stop, with the Herdr app open or closed. So is the card's own Claude Code
# at rest there though it reports no status, as its turn hooks say, which
# before LAB-515 was never told. The message starts no watch: it
# names no `task watch`. Nothing is recorded or pushed. Before ocnus's
# watch it sat there until the human looked.
case_task_merges_wakes_an_idle_agent() {
  merges_demo api web
  local before origin herdr state api want what
  before=$(abc1_rows)
  origin=$(git -C "$API" ls-remote origin)
  herdr_tabs abc-1-x:t1
  for herdr in stopped running; do
    herdr_as "$herdr"
    for state in idle done rest; do
      for api in CONFLICTING CLOSED; do
        what="Herdr $herdr, agent $state, api $api"
        forget_wakes
        agent_in_tab "$state"
        wake_pass "$api"
        want=$WAKE_CONFLICT
        [ "$api" = CONFLICTING ] || want=$WAKE_CLOSED
        [ "$(sends)" = "send t1 $want" ] || fail "$what: did not tell the agent once: $(sends) $MERGES_OUT"
        case $(sends) in *'task watch'*) fail "$what: the message names task watch: $(sends)" ;; esac
        nothing_recorded "$what" "$before"
      done
    done
  done
  case $WAKE_CONFLICT in *'Bring it up to date'*) ;; *) fail "the message for a conflict does not say to bring it up to date" ;; esac
  case $WAKE_CLOSED in *'Ask the human whether to stop'*) ;; *) fail "the message for a closed one does not say to ask the human whether to stop" ;; esac
  [ "$(git -C "$API" ls-remote origin)" = "$origin" ] || fail "changed what origin has: $(git -C "$API" ls-remote origin)"
  [ -z "$(git -C "$T/abc-1-x/api" status --porcelain)" ] || fail "changed the worktree"
}

# The session ID of ABC-1's build agent, as `task build` would have chosen
# it.
WAKE_BUILD=66666666-6666-4666-8666-666666666666
# ABC-1's build session recorded, with the transcript Claude Code keeps of it
# in the task's folder, where its agent runs above the task's two worktrees,
# so that the card is parked while it waits on its merge with no agent
# running. The build profile is linked (claude_links_made), and claude
# is on PATH.
build_session_kept() {
  claude_links_made
  stub claude
  session_at ABC-1 build "$WAKE_BUILD" 10:00:00
  write_transcript "$WAKE_BUILD" "$T/abc-1-x" >/dev/null
}
# The app's spaces, pretty-printed as the app prints them, which
# herdr_space_at reads by line, up to "recent": demo's, sp-demo, with no tab
# open.
app_lists_demo() {
  cat > "$TMP/herdr-ls.json" <<EOF
{
  "spaces": [
    {
      "id": "sp-demo",
      "name": "demo",
      "folder": "$(cd -P "$P/demo" && pwd)",
      "tabs": []
    }
  ],
  "recent": []
}
EOF
}
# The runs herdr-core was asked for that resume ABC-1, a line each.
resume_runs() { grep -F '"resume"' "$TMP/hc-runs.jsonl" 2>/dev/null || true; }
# The tabs the app was asked to open, a line each, as the JSON it was given.
tabs_asked() { grep '^do tab\.new ' "$TMP/herdr-calls.log" 2>/dev/null | sed 's/^do tab\.new //' || true; }

# A parked card, waiting on its merge with its tab closed and a session that
# can be continued, is resumed when its pull request comes into conflict or
# is closed without merging, with the Herdr app open or closed: its task's
# tab opens again in the task's folder, without Herdr showing it, running
# `task resume --in-tab` with the watch's message, which continues its build
# session with it as if typed in the tab. A later pass that sees the same
# does not resume it again. Nothing is recorded or pushed. Before this
# change a closed tab was not woken.
case_task_merges_resumes_a_parked_card() {
  merges_demo api web
  build_session_kept
  local before origin folder herdr api want what argv run
  before=$(abc1_rows)
  origin=$(git -C "$API" ls-remote origin)
  folder=$(cd -P "$T/abc-1-x" && pwd)
  app_lists_demo
  for herdr in stopped running; do
    herdr_as "$herdr"
    for api in CONFLICTING CLOSED; do
      what="Herdr $herdr, api $api"
      forget_wakes
      rm -f "$TMP/hc-ls.json"
      hc_forget
      : > "$TMP/herdr-calls.log"
      wake_pass "$api"
      want=$WAKE_CONFLICT
      [ "$api" = CONFLICTING ] || want=$WAKE_CLOSED
      argv=$(jq -cn --arg e "$REPO/cli/ocnus" '[$e, "task", "resume", "demo", "ABC-1", "--in-tab", "--"]')
      case $herdr in
        stopped)
          [ "$(resume_runs | grep -c .)" = 1 ] && [ -z "$(tabs_asked)" ] ||
            fail "$what: did not start one terminal in herdr-core to resume the card: $(resume_runs) $(tabs_asked) $MERGES_OUT"
          run=$(resume_runs)
          [ "$(jq -c '.[(index("--") + 5):]' <<< "$run")" = "$(jq -c --arg m "$want" '. + [$m]' <<< "$argv")" ] ||
            fail "$what: the terminal does not resume ABC-1 with the watch's message: $run"
          jq -e --arg d "$folder" '.[index("--cwd") + 1] == $d' <<< "$run" >/dev/null ||
            fail "$what: the terminal is not in the task's folder: $run"
          jq -e 'index("ocnus.tab=abc-1-x") != null' <<< "$run" >/dev/null ||
            fail "$what: the terminal is not labelled as the task's tab: $run"
          case $MERGES_OUT in *"so its agent is resumed in herdr-core, in terminal t9, since the Herdr app is not open"*) ;;
            *) fail "$what: did not say it resumed the agent: $MERGES_OUT" ;; esac
          ;;
        running)
          [ "$(tabs_asked | grep -c .)" = 1 ] && [ -z "$(resume_runs)" ] ||
            fail "$what: did not ask the app for one tab to resume the card: $(tabs_asked) $(resume_runs) $MERGES_OUT"
          [ "$(tabs_asked | jq -c '[.name, .folder, .argv, .task, .space, .focus]')" = \
            "$(jq -cn --arg f "$folder" --argjson a "$argv" --arg m "$want" '["abc-1-x", $f, $a, $m, "sp-demo", false]')" ] ||
            fail "$what: the tab is not the task's, behind what Herdr shows, resuming ABC-1 with the watch's message: $(tabs_asked)"
          ! grep -q 'space\.select' "$TMP/herdr-calls.log" || fail "$what: showed the space: $(cat "$TMP/herdr-calls.log")"
          case $MERGES_OUT in *"so its agent is resumed in its tab abc-1-x, in the space for 'demo'"*) ;;
            *) fail "$what: did not say it resumed the agent: $MERGES_OUT" ;; esac
          ;;
      esac
      [ -z "$(sends)" ] || fail "$what: typed into a terminal: $(sends)"
      nothing_recorded "$what" "$before"
      # The next pass sees the same, with the tab still closed.
      hc_forget
      : > "$TMP/herdr-calls.log"
      wake_pass "$api"
      [ -z "$(resume_runs)" ] && [ -z "$(tabs_asked)" ] || fail "$what: a second pass resumed the card again: $MERGES_OUT"
    done
  done
  # In the tab, that continues ABC-1's build session with the message.
  (cd "$TMP" && "$E" task resume demo ABC-1 --in-tab -- "$WAKE_CLOSED") || fail "the tab's command exited non-zero"
  case $(tail -n 1 "$TMP/claude-calls.log" 2>/dev/null) in
    *" --resume=$WAKE_BUILD -- $WAKE_CLOSED") ;;
    *) fail "the tab did not continue ABC-1's build session with the message: $(cat "$TMP/claude-calls.log" 2>&1)" ;;
  esac
  [ "$(git -C "$API" ls-remote origin)" = "$origin" ] || fail "changed what origin has: $(git -C "$API" ls-remote origin)"
}

# While a `task close` waits to put the card's build session away, as the
# one `task handoff` starts once its agent asks, the watch wakes nothing for
# a pull request in conflict or closed: not an agent idle in its tab, which
# the close may yet send /exit, nor a parked card whose tab is closed, which
# the close may yet close again. It says so, and the next pass once the
# close has ended wakes the agent. Before this change the watch told an
# agent the close was about to end.
case_task_merges_wakes_no_agent_whose_session_is_put_away() {
  merges_demo api web
  build_session_kept
  herdr_as running
  herdr_tabs abc-1-x:t1
  local before
  before=$(abc1_rows)
  agent_in_tab idle
  # The close that parks the card for its question at pr.
  close_waits ABC-1 build "$(store_q "select max(id) from handoffs where card = 'ABC-1'")"
  hc_forget
  : > "$TMP/herdr-calls.log"
  wake_pass CONFLICTING
  [ -z "$(sends)" ] && [ -z "$(resume_runs)" ] && [ -z "$(tabs_asked)" ] ||
    fail "woke the agent while its session was being put away: $(sends) $(resume_runs) $(tabs_asked) $MERGES_OUT"
  case $MERGES_OUT in *"ABC-1 in 'demo': its session is being put away; trying again at the next pass"*) ;;
    *) fail "did not say the session is being put away: $MERGES_OUT" ;; esac
  # The tab is closed, as once the close has put the session away, but the
  # close has not ended yet.
  app_lists_demo
  rm -f "$TMP/hc-ls.json"
  close_waits ABC-1 build
  hc_forget
  : > "$TMP/herdr-calls.log"
  wake_pass CONFLICTING
  [ -z "$(sends)" ] && [ -z "$(resume_runs)" ] && [ -z "$(tabs_asked)" ] ||
    fail "resumed the card while its session was being put away: $(sends) $(resume_runs) $(tabs_asked) $MERGES_OUT"
  nothing_recorded 'while the close waited' "$before"
  # The close has ended, and the agent is idle in its tab.
  herdr_tabs abc-1-x:t1
  agent_in_tab idle
  hc_forget
  wake_pass CONFLICTING
  [ "$(sends)" = "send t1 $WAKE_CONFLICT" ] || fail "did not wake the agent once the close had ended: $(sends) $MERGES_OUT"
}

# An agent that has exited, with the tab's own shell in the foreground, is
# started again there: the shell is given `ocnus task build demo ABC-1
# --continue` and the message, quoted, so that the shell reads it back as
# one word. A parked card, whose session can be continued, is resumed
# there, as `task resume` resumes one: the shell is given `task resume
# --in-tab` and the message, and no tab is opened. Nothing is recorded or
# pushed.
case_task_merges_starts_an_exited_agent_again() {
  merges_demo api web
  herdr_as stopped
  local before origin api want sent got
  before=$(abc1_rows)
  origin=$(git -C "$API" ls-remote origin)
  for api in CONFLICTING CLOSED; do
    forget_wakes
    agent_in_tab shell
    callers_afresh
    wake_pass "$api"
    want=$WAKE_CONFLICT
    [ "$api" = CONFLICTING ] || want=$WAKE_CLOSED
    sent=$(sends)
    case $sent in
      "send t1 ocnus task build demo ABC-1 --continue '"*) ;;
      *) fail "with api $api, did not start the agent again with task build --continue: $sent $MERGES_OUT"; continue ;;
    esac
    # The watch runs in a terminal of its own, t9, whose identity the command
    # goes without, since hc would mark it as a message from t9.
    [ "$(send_callers)" = 'send t1 -' ] ||
      fail "with api $api, typed the command with the identity of the watch's terminal: $(send_callers)"
    # What the shell runs, word by word.
    got=$(ocnus() { printf '%s\n' "$@"; }; eval "${sent#send t1 }")
    [ "$got" = "$(printf '%s\n' task build demo ABC-1 --continue "$want")" ] ||
      fail "with api $api, the shell would run another command: $got"
    nothing_recorded "with api $api" "$before"
  done
  # Parked: its session can be continued.
  build_session_kept
  for api in CONFLICTING CLOSED; do
    forget_wakes
    agent_in_tab shell
    hc_forget
    : > "$TMP/herdr-calls.log"; callers_afresh
    wake_pass "$api"
    want=$WAKE_CONFLICT
    [ "$api" = CONFLICTING ] || want=$WAKE_CLOSED
    sent=$(sends)
    [ "$sent" = "send t1 '$REPO/cli/ocnus' task resume 'demo' ABC-1 --in-tab -- '$want'" ] ||
      fail "with api $api, did not resume the parked card in its tab's shell: $sent $MERGES_OUT"
    [ "$(send_callers)" = 'send t1 -' ] ||
      fail "parked, with api $api, typed the command with the identity of the watch's terminal: $(send_callers)"
    [ -z "$(resume_runs)" ] && [ -z "$(tabs_asked)" ] || fail "with api $api, opened a tab for a card whose tab is open: $(tabs_asked) $(resume_runs)"
    case $MERGES_OUT in *"so its agent is resumed in its tab abc-1-x, in t1, where only its shell was running"*) ;;
      *) fail "with api $api, did not say it resumed the agent in the tab's shell: $MERGES_OUT" ;; esac
    nothing_recorded "parked, with api $api" "$before"
  done
  [ "$(git -C "$API" ls-remote origin)" = "$origin" ] || fail "changed what origin has: $(git -C "$API" ls-remote origin)"
}

# The agent is woken once for each conflict or closed pull request: later
# passes that see it still so send nothing. Once GitHub shows the pull
# request in another state, a new conflict wakes the agent again, and so does
# a closed one after a conflict. A pull request closed without merging, after
# it was open, wakes it once too, to ask the human whether to stop. A process
# that still runs `ocnus task watch` for the card, as one started before
# this change may, keeps no wake from it. A card whose agent has recorded
# what it was woken for no longer waits, so what the watch noted for it goes.
case_task_merges_wakes_the_agent_once_for_each() {
  merges_demo api web
  herdr_as stopped
  agent_in_tab idle
  wake_pass CONFLICTING
  [ "$(sends)" = "send t1 $WAKE_CONFLICT" ] || fail "the first pass did not wake the agent: $(sends) $MERGES_OUT"
  wake_pass CONFLICTING
  [ -z "$(sends)" ] || fail "a second pass with the same conflict woke the agent again: $(sends)"
  wake_pass CONFLICTING
  [ -z "$(sends)" ] || fail "a third pass with the same conflict woke the agent again: $(sends)"
  wake_pass OPEN
  [ -z "$(sends)" ] || fail "woke the agent for an open pull request: $(sends)"
  wake_pass CONFLICTING
  [ "$(sends)" = "send t1 $WAKE_CONFLICT" ] || fail "a new conflict, once it was open, did not wake the agent: $(sends)"
  wake_pass CLOSED
  [ "$(sends)" = "send t1 $WAKE_CLOSED" ] || fail "a closed pull request after a conflict did not wake the agent: $(sends)"
  wake_pass CLOSED
  [ -z "$(sends)" ] || fail "a second pass with it closed woke the agent again: $(sends)"
  # Closed without merging after it was open, with no conflict before.
  forget_wakes
  wake_pass OPEN
  [ -z "$(sends)" ] || fail "woke the agent for an open pull request: $(sends)"
  wake_pass CLOSED
  [ "$(sends)" = "send t1 $WAKE_CLOSED" ] || fail "a pull request closed after it was open did not wake the agent: $(sends) $MERGES_OUT"
  case $(sends) in *'Ask the human whether to stop'*) ;; *) fail "the wake for a closed one does not ask the human whether to stop: $(sends)" ;; esac
  wake_pass CLOSED
  [ -z "$(sends)" ] || fail "a second pass with it closed woke the agent again: $(sends)"
  # A process that runs `task watch` for the card does not stand in the way.
  forget_wakes
  stub_ps 'sleep 60' 'bash /x/cli/ocnus task watch demo ABC-1'
  wake_pass CONFLICTING
  [ "$(sends)" = "send t1 $WAKE_CONFLICT" ] || fail "a task watch in ps kept the agent from being woken: $(sends) $MERGES_OUT"
  [ -e "$(abc1_woke)" ] || fail "noted nothing of the wake"
  # The agent records what it was woken for: the card no longer waits.
  merges_reset
  abc1_block 'step: pr' 'status: answered' "answer: in conflict on GitHub, seen by ocnus's watch, $API_PR"
  merges --once
  [ ! -e "$(abc1_woke)" ] || fail "kept what it woke the agent for once the card no longer waits: $(cat "$(abc1_woke)")"
  [ ! -e "$HOME/.config/ocnus/merges" ] || fail "left the folder: $(ls -R "$HOME/.config/ocnus/merges")"
}

# An agent that works, waits on a person or hit an error is not woken, nor is
# a program in the tab that reports no status, nor a tab that is closed. At
# the next pass, with the agent idle, it is woken.
case_task_merges_wakes_a_busy_agent_once_its_turn_ends() {
  merges_demo api web
  herdr_as stopped
  local state
  for state in working blocked error none closed; do
    rm -f "$TMP/hc-ls.json" "$TMP/hc-get-t1.json"
    [ "$state" = closed ] || agent_in_tab "$state"
    wake_pass CONFLICTING
    [ -z "$(sends)" ] || fail "woke the agent with it $state: $(sends)"
  done
  agent_in_tab idle
  wake_pass CONFLICTING
  [ "$(sends)" = "send t1 $WAKE_CONFLICT" ] || fail "did not wake the agent once its turn ended: $(sends) $MERGES_OUT"
}

# A send that hc refuses is not noted as a wake, so it is sent again at the
# next pass, and only once taken is the agent left alone.
case_task_merges_wakes_again_when_hc_refuses_the_send() {
  merges_demo api web
  herdr_as stopped
  agent_in_tab idle
  : > "$TMP/hc-send-fails"
  wake_pass CONFLICTING
  [ "$(sends)" = "send t1 $WAKE_CONFLICT" ] || fail "did not try to wake the agent: $(sends) $MERGES_OUT"
  case $MERGES_OUT in *'could not wake its agent in t1 (the terminal did not take the text)'*) ;;
    *) fail "did not say it could not wake the agent, and hc's reason: $MERGES_OUT" ;; esac
  [ ! -e "$(abc1_woke)" ] || fail "noted a wake hc refused: $(cat "$(abc1_woke)")"
  rm "$TMP/hc-send-fails"
  wake_pass CONFLICTING
  [ "$(sends)" = "send t1 $WAKE_CONFLICT" ] || fail "did not wake the agent at the next pass: $(sends) $MERGES_OUT"
  wake_pass CONFLICTING
  [ -z "$(sends)" ] || fail "woke the agent again once hc took the wake: $(sends)"
}

# An agent that has seen the pull request so itself, since the card's latest
# hand-off of another step, is not woken for it: it recorded the closed one
# and is asking the human whether to stop, or recorded the conflict and it
# cannot be settled without the human, as when ocnus's watch woke it, or
# as an agent recorded it before this change, when its own watch saw it.
# One it saw before the review step checked its work again is over: a
# conflict now is a new one. So is an answer that names another pull
# request.
case_task_merges_wakes_no_agent_that_saw_it_itself() {
  merges_demo api web
  herdr_as stopped
  agent_in_tab idle
  abc1_block 'step: pr' 'status: answered' "answer: closed on GitHub, $API_PR"
  abc1_block 'step: pr' 'status: needs-human' "question: $API_PR was closed. Stop here?" 'options: stop here | keep it'
  wake_pass CLOSED
  [ -z "$(sends)" ] || fail "woke the agent for a closed one it is asking about: $(sends)"
  # The human answers, and the agent asks again: it still knows.
  abc1_block 'step: pr' 'status: answered' 'answer: wait'
  abc1_block 'step: pr' 'status: needs-human' 'question: Tell me once it is reopened.' 'options: reopened | stop here'
  wake_pass CLOSED
  [ -z "$(sends)" ] || fail "woke the agent for a closed one it asked about before: $(sends)"
  abc1_back
  abc1_block 'step: pr' 'status: answered' "answer: in conflict on GitHub, seen by ocnus's watch, $API_PR"
  abc1_block 'step: pr' 'status: needs-human' 'question: The conflict cannot be settled. How?' 'options: ours | theirs'
  wake_pass CONFLICTING
  [ -z "$(sends)" ] || fail "woke the agent for a conflict it is asking about: $(sends)"
  abc1_back
  abc1_block 'step: pr' 'status: answered' "answer: in conflict on GitHub, $API_PR"
  abc1_block 'step: review' 'status: done' 'next: pr' 'summary: Checked the merge.'
  abc1_block 'step: pr' 'status: needs-human' "question: Merge $API_PR." 'options: merged | stop here'
  wake_pass CONFLICTING
  [ "$(sends)" = "send t1 $WAKE_CONFLICT" ] || fail "did not wake the agent for a new conflict: $(sends) $MERGES_OUT"
  abc1_back
  forget_wakes
  abc1_block 'step: pr' 'status: answered' "answer: closed on GitHub, ${API_PR}1"
  abc1_block 'step: pr' 'status: needs-human' "question: ${API_PR}1 was closed. Stop here?" 'options: stop here | keep it'
  wake_pass CLOSED
  [ "$(sends)" = "send t1 $WAKE_CLOSED" ] || fail "an answer for another pull request kept the agent from being woken: $(sends) $MERGES_OUT"
}

# A card that was waiting on its merge before ocnus's watch was there,
# whose agent sits idle, with nothing done to it by hand: `ocnus
# update` wakes ocnus's watch, and its first pass wakes the agent for the
# conflict.
case_task_merges_wakes_an_agent_from_before_this_change() {
  merges_demo api web
  herdr_as stopped
  agent_in_tab idle
  api_is CONFLICTING
  stub_sleep_ends_at 1
  hc_forget
  local before out cmd=() arg
  before=$(abc1_rows)
  out=$("$E" update --no-pull 2>&1) || fail "update exited non-zero: $out"
  [ "$(merges_runs)" = "$(merges_run_want)" ] || fail "update did not wake the watch once: $(merges_runs)"
  # What update started, run as herdr-core would run it.
  while IFS= read -r arg; do cmd+=("$arg"); done < <(hc_run_argv | jq -r '.[]')
  out=$("${cmd[@]}" 2>&1) || fail "the watch exited non-zero: $out"
  [ "$(sends)" = "send t1 $WAKE_CONFLICT" ] || fail "the watch did not wake the agent: $(sends) $out"
  nothing_recorded 'woken by update' "$before"
}

# --- a check that failed ------------------------------------------------------

# ABC-1's merge request in api on GitLab, as gitlab_repos puts the repo there.
WAKE_GL_PR=https://gitlab.com/acme/sub/api/-/merge_requests/7
# What ocnus's watch tells ABC-1's agent when a check on the newest commit
# of its pull request in api failed, on GitHub and on GitLab: the URL $1,
# the commit $2, the check that failed, and to read the failed job, then
# fix it or tell the human, as sdlc-pr says.
#   wake_failed <url> <commit>
wake_failed() {
  printf '%s' "ocnus-merges: $1 has a check that failed on its commit $2: shard 2. Read the failed job, then fix it or tell the human, as sdlc-pr says."
}
# One pass of the watch after merges_reset, on the forge $1, github or
# gitlab, with ABC-1's pull request in api open and its head the commit $3,
# with the checks on it $2:
#   failed     lint passed and shard 2 failed
#   running    shard 2 failed, and shard 1 still runs
#   pending    shard 2 failed, and a status another app sets is pending
#   cancelled  a run cancelled 15 minutes ago, whose shard 2 and tests
#              failed, and the newer run on the same commit, which passed
#   passed     lint and shard 2 passed
# web's is open with no checks. On GitLab, each is a job of its head
# pipeline, which is FAILED for failed and RUNNING for running.
#   checks_pass <github|gitlab> <failed|running|pending|cancelled|passed> <head commit>
checks_pass() {
  local forge=$1 how=$2 head=$3 checks=()
  merges_reset
  if [ "$forge" = gitlab ]; then
    glab_reset
    case $how in
      failed) glab_answers acme_sub_api "$(mr_jobs "$(mr_answer opened "$WAKE_GL_PR" 600 false FAILED)" "$head" \
        11:lint:SUCCESS '12:shard 2:FAILED')" ;;
      running) glab_answers acme_sub_api "$(mr_jobs "$(mr_answer opened "$WAKE_GL_PR" 600 false RUNNING)" "$head" \
        '11:shard 1:RUNNING' '12:shard 2:FAILED')" ;;
      *) glab_answers acme_sub_api "$(mr_jobs "$(mr_answer opened "$WAKE_GL_PR" 600 false SUCCESS)" "$head" \
        11:lint:SUCCESS '12:shard 2:SUCCESS')" ;;
    esac
    glab_answers acme_sub_web "$(mr_answer opened https://gitlab.com/acme/sub/web/-/merge_requests/8 600 false none)"
  else
    case $how in
      failed) checks=("$(check_run lint COMPLETED SUCCESS 300)" "$(check_run 'shard 2' COMPLETED FAILURE 300 12)") ;;
      running) checks=("$(check_run 'shard 1' IN_PROGRESS - 300 11)" "$(check_run 'shard 2' COMPLETED FAILURE 300 12)") ;;
      pending) checks=("$(check_status deploy PENDING)" "$(check_run 'shard 2' COMPLETED FAILURE 300 12)") ;;
      cancelled)
        checks=("$(check_run 'shard 2' COMPLETED CANCELLED 900 12)" "$(check_run tests COMPLETED FAILURE 900 13)"
          "$(check_run 'shard 2' COMPLETED SUCCESS 300 22)" "$(check_run tests COMPLETED SUCCESS 300 23)")
        ;;
      *) checks=("$(check_run lint COMPLETED SUCCESS 300)" "$(check_run 'shard 2' COMPLETED SUCCESS 300 12)") ;;
    esac
    gh_answers api "$(pr_with_checks "$(pr_answer OPEN "$API_PR" 600 '' FAILURE)" "$head" "${checks[@]}")"
    gh_answers web "$(pr_answer OPEN "$WEB_PR" 600 '' none)"
  fi
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "on $forge, with checks $how, exited $MERGES_CODE: $MERGES_OUT"
}

# A check that failed on the newest commit of a card's pull request, while
# the card waits on its merge, wakes its agent as a conflict does, on GitHub
# and on GitLab: an agent idle in the task's tab is told the message, naming
# the check that failed and saying to read the failed job, then fix it or
# tell the human, as sdlc-pr says; one that has exited, with the tab's own
# shell in the foreground, is started again with `task build --continue` and
# the message; and a parked card, whose tab is closed and whose session can
# be continued, is resumed with it. Nothing is recorded or pushed. Before
# this change a red check stalled the card until the human looked.
case_task_merges_wakes_the_agent_for_a_failed_check() {
  merges_demo api web
  herdr_as stopped
  local before origin forge want sent got
  before=$(abc1_rows)
  origin=$(git -C "$API" ls-remote origin)
  for forge in github gitlab; do
    want=$(wake_failed "$API_PR" aaa111)
    if [ "$forge" = gitlab ]; then
      gitlab_repos api web
      want=$(wake_failed "$WAKE_GL_PR" aaa111)
    fi
    forget_wakes
    agent_in_tab idle
    checks_pass "$forge" failed aaa111
    [ "$(sends)" = "send t1 $want" ] || fail "on $forge, did not tell the idle agent once: $(sends) $MERGES_OUT"
    case $MERGES_OUT in *"has a check that failed, so its agent is told in t1"*) ;;
      *) fail "on $forge, did not say it told the agent: $MERGES_OUT" ;; esac
    forget_wakes
    agent_in_tab shell
    checks_pass "$forge" failed aaa111
    sent=$(sends)
    got=$(ocnus() { printf '%s\n' "$@"; }; eval "${sent#send t1 }")
    [ "$got" = "$(printf '%s\n' task build demo ABC-1 --continue "$want")" ] ||
      fail "on $forge, did not start the exited agent again with the message: $sent $MERGES_OUT"
    nothing_recorded "on $forge" "$before"
  done
  # Parked: its tab is closed, and its session can be continued.
  build_session_kept
  app_lists_demo
  forget_wakes
  rm -f "$TMP/hc-ls.json"
  hc_forget
  checks_pass gitlab failed aaa111
  [ "$(resume_runs | grep -c .)" = 1 ] || fail "did not resume the parked card once: $(resume_runs) $MERGES_OUT"
  [ "$(resume_runs | jq -r '.[-1]')" = "$(wake_failed "$WAKE_GL_PR" aaa111)" ] || fail "did not resume the parked card with the message: $(resume_runs)"
  [ -z "$(sends)" ] || fail "typed into a terminal for a parked card: $(sends)"
  nothing_recorded 'parked' "$before"
  [ "$(git -C "$API" ls-remote origin)" = "$origin" ] || fail "changed what origin has: $(git -C "$API" ls-remote origin)"
  [ -z "$(git -C "$T/abc-1-x/api" status --porcelain)" ] || fail "changed the worktree"
  # A card that waits on its checks, pr checking, is woken the same way.
  abc1_checking
  before=$(abc1_rows)
  forget_wakes
  agent_in_tab idle
  checks_pass gitlab failed aaa111
  [ "$(sends)" = "send t1 $(wake_failed "$WAKE_GL_PR" aaa111)" ] ||
    fail "did not tell the idle agent of a card at pr checking once: $(sends) $MERGES_OUT"
  nothing_recorded 'pr checking' "$before"
}

# The agent is woken once for each failure: later passes that see the same
# check failed on the same commit send nothing, and it is woken again once a
# check fails on a later commit, or fails again after it ran again. It is
# never woken for a failure on a commit once it has recorded that it saw it
# there, as sdlc-pr does, while it asks the human about it, and is woken
# again for a check that fails on a later commit once the human said to wait,
# as on a merge of the default branch that ocnus's watch had the forge make.
# The answer names the commit whole, or by 7 of its characters at least.
case_task_merges_wakes_once_for_each_failed_check() {
  merges_demo api web
  herdr_as stopped
  agent_in_tab idle
  checks_pass github failed aaa111
  [ "$(sends)" = "send t1 $(wake_failed "$API_PR" aaa111)" ] || fail "the first pass did not wake the agent: $(sends) $MERGES_OUT"
  [ "$(cat "$(abc1_woke)")" = "failing $API_PR aaa111" ] || fail "did not note the wake with its commit: $(cat "$(abc1_woke)")"
  checks_pass github failed aaa111
  [ -z "$(sends)" ] || fail "a second pass with the same failure woke the agent again: $(sends)"
  checks_pass github failed bbb222
  [ "$(sends)" = "send t1 $(wake_failed "$API_PR" bbb222)" ] || fail "a check that failed on a later commit did not wake the agent: $(sends) $MERGES_OUT"
  checks_pass github failed bbb222
  [ -z "$(sends)" ] || fail "a second pass with the later failure woke the agent again: $(sends)"
  checks_pass github passed bbb222
  [ -z "$(sends)" ] || fail "woke the agent for checks that passed: $(sends)"
  [ ! -e "$(abc1_woke)" ] || fail "kept the wake once the checks passed: $(cat "$(abc1_woke)")"
  checks_pass github failed bbb222
  [ "$(sends)" = "send t1 $(wake_failed "$API_PR" bbb222)" ] || fail "a check that failed again did not wake the agent: $(sends) $MERGES_OUT"
  # The agent records what it was woken for, and asks the human.
  forget_wakes
  abc1_block 'step: pr' 'status: answered' "answer: check failed on GitHub, seen by ocnus's watch, $API_PR at bbb222"
  abc1_block 'step: pr' 'status: needs-human' 'question: shard 2 failed on a case the change does not touch. Wait?' \
    'options: wait for the check to pass | stop here'
  checks_pass github failed bbb222
  [ -z "$(sends)" ] || fail "woke the agent for a failure it is asking the human about: $(sends)"
  # The human says to wait, and the agent asks for the merge again. A check
  # that fails on a later commit wakes it, though its answer names the pull
  # request, and once it has recorded that commit by 7 of its characters,
  # nothing more.
  abc1_block 'step: pr' 'status: answered' 'answer: wait for the check to pass'
  abc1_block 'step: pr' 'status: needs-human' 'question: Merge the pull request?' 'options: merged | something else'
  local later=c3c3c3c3c3c3c3c3c3c3
  checks_pass github failed "$later"
  [ "$(sends)" = "send t1 $(wake_failed "$API_PR" "$later")" ] ||
    fail "a check that failed on a later commit after the human said to wait did not wake the agent: $(sends) $MERGES_OUT"
  forget_wakes
  abc1_block 'step: pr' 'status: answered' "answer: check failed on GitHub, seen by ocnus's watch, $API_PR at c3c3c3c"
  abc1_block 'step: pr' 'status: needs-human' 'question: shard 2 failed again on a case the change does not touch. Wait?' \
    'options: wait for the check to pass | stop here'
  checks_pass github failed "$later"
  [ -z "$(sends)" ] || fail "woke the agent for a commit it recorded by 7 of its characters: $(sends)"
}

# A check that failed wakes nothing while another check of the pull request
# still runs, or a status another app sets is pending, and neither does a
# check that failed in a run cancelled by a newer run on the same commit,
# whose checks passed, as the tests job fails in a run cancelled by an edit
# of the pull request. On GitLab, a pipeline that still runs wakes nothing
# though a job of it failed.
case_task_merges_waits_for_every_check_to_end() {
  merges_demo api web
  herdr_as stopped
  agent_in_tab idle
  local how
  for how in running pending cancelled; do
    checks_pass github "$how" aaa111
    [ -z "$(sends)" ] || fail "woke the agent with the checks $how: $(sends)"
  done
  gitlab_repos api web
  checks_pass gitlab running aaa111
  [ -z "$(sends)" ] || fail "woke the agent while GitLab's pipeline runs: $(sends)"
  checks_pass gitlab failed aaa111
  [ "$(sends)" = "send t1 $(wake_failed "$WAKE_GL_PR" aaa111)" ] || fail "did not wake the agent once the pipeline failed: $(sends) $MERGES_OUT"
}

# --- tasks: the merge waits on the checks ------------------------------------

WAKE_GL_WEB=https://gitlab.com/acme/sub/web/-/merge_requests/8
# What ocnus's watch asks the human once every check on ABC-1's pull
# requests has passed, $1 and $2, on the forge $3: sdlc-pr's merge question.
merge_question() {
  printf '%s' "Merge $1 and $2. ocnus's watch sees the merge on $3 and records it; tell me here if you want a change instead."
}
# What the forge $1, github or gitlab, answers for the pull request $2 of the
# repo $3, api or web, open with the checks $4 on its head commit $5:
#   passed   lint and shard 2 passed
#   running  shard 1 still runs, and shard 2 passed
#   none     no check
#   checks_answer <github|gitlab> <URL> <api|web> <passed|running|none> <head commit>
checks_answer() {
  local forge=$1 url=$2 repo=$3 how=$4 head=$5
  if [ "$forge" = gitlab ]; then
    case $how in
      passed) mr_jobs "$(mr_answer opened "$url" 600 false SUCCESS)" "$head" 11:lint:SUCCESS '12:shard 2:SUCCESS' ;;
      running) mr_jobs "$(mr_answer opened "$url" 600 false RUNNING)" "$head" '11:shard 1:RUNNING' '12:shard 2:SUCCESS' ;;
      *) mr_answer opened "$url" 600 false none ;;
    esac
  else
    case $how in
      passed) pr_with_checks "$(pr_answer OPEN "$url" 600 '' SUCCESS)" "$head" \
        "$(check_run lint COMPLETED SUCCESS 300 11 "$repo")" "$(check_run 'shard 2' COMPLETED SUCCESS 300 12 "$repo")" ;;
      running) pr_with_checks "$(pr_answer OPEN "$url" 600 '' PENDING)" "$head" \
        "$(check_run 'shard 1' IN_PROGRESS - 300 11 "$repo")" "$(check_run 'shard 2' COMPLETED SUCCESS 300 12 "$repo")" ;;
      *) pr_answer OPEN "$url" 600 '' none ;;
    esac
  fi
}
# One pass of the watch after merges_reset, on the forge $1, with ABC-1's
# pull request in api open with the checks $2 on its head commit aaa111, and
# web's with the checks $3 on bbb222, as checks_answer takes them.
#   both_pass <github|gitlab> <api's checks> <web's checks>
both_pass() {
  local forge=$1
  merges_reset
  if [ "$forge" = gitlab ]; then
    glab_reset
    glab_answers acme_sub_api "$(checks_answer gitlab "$WAKE_GL_PR" api "$2" aaa111)"
    glab_answers acme_sub_web "$(checks_answer gitlab "$WAKE_GL_WEB" web "$3" bbb222)"
  else
    gh_answers api "$(checks_answer github "$API_PR" api "$2" aaa111)"
    gh_answers web "$(checks_answer github "$WEB_PR" web "$3" bbb222)"
  fi
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "on $forge, with api $2 and web $3, exited $MERGES_CODE: $MERGES_OUT"
}
# Put ABC-1's rows back to its wait for the checks (abc1_checking).
checking_back() {
  store_q "delete from handoffs where card = 'ABC-1' and id > (select max(id) from handoffs
    where card = 'ABC-1' and step = 'pr' and status = 'checking');" >/dev/null
}

# A card whose pr step waits for the checks of its pull requests, pr
# checking, is asked about only once every check on each of them has passed,
# on GitHub and on GitLab: while a check still runs, a pass records nothing.
# Once every check has passed, with its agent idle in the tab, its turn over,
# the watch records the merge question itself, once: pr needs-human, with the
# summary of the pr checking and the question and options sdlc-pr's section
# 5 gives, naming each pull request. A later pass records nothing more. It
# records nothing while the agent is busy, or once the card's latest row has
# moved on, as when its agent has recorded an answer. Before this change the
# pr step asked for the merge as soon as the pull requests were open, while
# their checks still ran.
case_task_merges_asks_for_the_merge_once_every_check_passed() {
  merges_demo api web
  abc1_checking
  herdr_as stopped
  local forge before want api web
  for forge in github gitlab; do
    api=$API_PR web=$WEB_PR want=GitHub
    if [ "$forge" = gitlab ]; then
      gitlab_repos api web
      api=$WAKE_GL_PR web=$WAKE_GL_WEB want=GitLab
    fi
    checking_back
    forget_wakes
    agent_in_tab idle
    before=$(abc1_rows)
    both_pass "$forge" running passed
    nothing_recorded "on $forge, a check running" "$before"
    [ -z "$(sends)" ] || fail "on $forge, woke the agent while a check runs: $(sends)"
    both_pass "$forge" passed passed
    [ "$(abc1_rows | tail -n 2 | tr '\n' '|')" = 'pr checking |pr needs-human |' ] ||
      fail "on $forge, did not ask for the merge once every check passed: $(abc1_rows) $MERGES_OUT"
    [ "$(store_q "select summary || '|' || question || '|' || options from handoffs where card = 'ABC-1' and status = 'needs-human'")" = \
      "$ABC1_CHECKING|$(merge_question "$api" "$web" "$want")|merged | a change you want made | stop here" ] ||
      fail "on $forge, the question is not sdlc-pr's: $(store_q "select summary, question, options from handoffs where status = 'needs-human'")"
    case $MERGES_OUT in *"every check on its"*"has passed, so the human is asked to merge them"*) ;;
      *) fail "on $forge, did not say it asked the human: $MERGES_OUT" ;; esac
    [ -z "$(sends)" ] || fail "on $forge, woke the agent to ask for the merge: $(sends)"
    before=$(abc1_rows)
    both_pass "$forge" passed passed
    nothing_recorded "on $forge, a second pass" "$before"
  done
  # Busy, or the latest row moved on.
  checking_back
  agent_in_tab working
  before=$(abc1_rows)
  both_pass gitlab passed passed
  nothing_recorded 'the agent busy' "$before"
  agent_in_tab idle
  abc1_block 'step: pr' 'status: answered' "answer: check failed on GitLab, seen by ocnus's watch, $WAKE_GL_PR at aaa111"
  before=$(abc1_rows)
  both_pass gitlab passed passed
  nothing_recorded 'an answer since' "$before"
}

# A pull request of a card at pr checking on whose newest commit no check
# has run, as in a repo whose pull requests run no checks: for its first 3
# minutes nothing happens. Once no check has run on it for 3 minutes, while
# every other pull request's checks have passed, the agent idle in the tab is
# woken once, told to say in its description that the whole suite was not
# run on its work, then to ask the human to merge, as sdlc-pr says. Nothing
# is recorded, and a later pass wakes it no more. A check that shows up on it
# later has the watch ask for the merge itself, once every check has passed,
# as for any other. Before this change no check was waited on, and nothing
# said that the whole suite had not run.
case_task_merges_wakes_the_agent_when_no_check_runs() {
  merges_demo api web
  abc1_checking
  herdr_as stopped
  agent_in_tab idle
  local before bare=$HOME/.config/ocnus/merges/demo/ABC-1.bare
  before=$(abc1_rows)
  both_pass github passed none
  nothing_recorded 'no check yet' "$before"
  [ -z "$(sends)" ] || fail "woke the agent before 3 minutes had passed: $(sends)"
  local head
  head=$(awk -v u="$WEB_PR" '$1 == u { print $2 }' "$bare" 2>/dev/null)
  grep -Eq "^$WEB_PR $head [0-9]+$" "$bare" && [ -n "$head" ] || fail "did not note when it first saw no check: $(cat "$bare" 2>&1)"
  both_pass github passed none
  [ -z "$(sends)" ] || fail "woke the agent at a second pass before 3 minutes had passed: $(sends)"
  printf '%s %s %s\n' "$WEB_PR" "$head" "$(($(date +%s) - 200))" > "$bare"
  both_pass github passed none
  [ "$(sends)" = "send t1 ocnus-merges: no check has run on $WEB_PR in 3 minutes. Say in its description that the whole suite was not run on its work, then ask the human to merge, as sdlc-pr says." ] ||
    fail "did not wake the agent once after 3 minutes: $(sends) $MERGES_OUT"
  nothing_recorded 'no check for 3 minutes' "$before"
  both_pass github passed none
  [ -z "$(sends)" ] || fail "woke the agent again: $(sends)"
  # A check shows up, and passes.
  both_pass github passed passed
  [ "$(abc1_rows | tail -n 1)" = 'pr needs-human ' ] || fail "did not ask for the merge once the check that showed up passed: $(abc1_rows) $MERGES_OUT"
  [ ! -e "$bare" ] || fail "kept the note of a pull request with no check: $(cat "$bare")"
}
