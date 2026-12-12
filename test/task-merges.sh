# Tests for ocnus's watch on the merges, `task merges`: the merges it records
# and the tasks it finishes, how it asks GitHub once a pass, and what it
# leaves for task log. Sourced by test/run.sh.

# What the task areas share, and what the Linear areas do: the cost of a
# question, by Linear's rule.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/task.sh"
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/linear.sh"

# --- tasks: ocnus's watch on the merges -------------------------------------

# Both of ABC-1's pull requests have merged.
both_merged() {
  gh_answers api "$(pr_answer MERGED "$API_PR" 600)"
  gh_answers web "$(pr_answer MERGED "$WEB_PR" 600)"
}

# The pull requests merge while no agent is at work on the card: its tab is
# closed, the agent has exited, leaving its shell in the tab, or its turn has
# ended. With the Herdr app closed or open, a pass of ocnus's watch
# records the merge, as the human's answer and then the merge, and moves the
# card to Done, whether the pr step waits on its merge question or on the
# checks of its pull requests, pr checking, as when the human merged them
# before the watch asked. The answer is timed as the wait it ends. Before
# `task merges` there was nothing to record it, and the card stayed waiting
# on the human, and before LAB-553 only pr needs-human was watched.
case_task_merges_records_a_merge_no_agent_watches() {
  merges_demo api web
  local wait waited agent herdr
  for wait in needs-human checking; do
    waited=''
    [ "$wait" = needs-human ] || waited=' for its checks'
    for agent in closed exited idle; do
      rm -f "$TMP/hc-ls.json" "$TMP"/hc-get-t1.json
      herdr_tabs 1:t5
      case $agent in
        exited) core_terminals abc-1-x:t1; hc_term t1 none '' shell; herdr_tabs abc-1-x:t1 ;;
        idle) core_terminals abc-1-x:t1; hc_term t1 idle; herdr_tabs abc-1-x:t1 ;;
      esac
      for herdr in stopped running; do
        merges_reset
        if [ "$wait" = checking ]; then abc1_checking; checking_back; fi
        herdr_as "$herdr"
        both_merged
        merges --once
        [ "$MERGES_CODE" = 0 ] || fail "pr $wait, agent $agent, Herdr $herdr: exited $MERGES_CODE: $MERGES_OUT"
        merge_recorded_once "pr $wait, agent $agent, Herdr $herdr" "$waited"
        grep -qx "pr $wait  pr answered  pr done merged " <<<"$(abc1_rows | tail -n 3 | tr '\n' ' ')" ||
          fail "pr $wait, agent $agent, Herdr $herdr: did not record the answer, then the merge: $(abc1_rows)"
      done
    done
  done
  # What it recorded, as the agent would: the answer, then the merge with
  # each pull request.
  [ "$(store_q "select answer from handoffs where card = 'ABC-1' and status = 'answered'")" = \
    "merged on GitHub, seen by ocnus's watch" ] || fail "recorded another answer: $(store_q 'select * from handoffs')"
  case $(store_q "select summary from handoffs where card = 'ABC-1' and next = 'merged'") in
    *"$API_PR"*"$WEB_PR"*) ;;
    *) fail "the merge does not name each pull request: $(store_q "select summary from handoffs where next = 'merged'")" ;;
  esac
}

# A card handed over to another machine is that machine's now: its
# handover is the last thing recorded of it here, so the watch waits on
# nothing of it, whatever it waited on before. `task merges --wake` starts no
# watch for it, and a pass asks GitHub nothing about it and records nothing,
# though its pull requests have merged.
case_task_merges_leaves_a_handed_over_card_alone() {
  merges_demo api web
  local out before
  record_handover demo ABC-1
  before=$(store_q "select count(*) from handoffs where card = 'ABC-1'")
  hc_forget
  out=$("$E" task merges --wake 2>&1) || fail "--wake exited non-zero: $out"
  [ -z "$(merges_runs)" ] || fail "started the watch for a handed-over card: $(merges_runs)"
  both_merged
  rm -f "$TMP/gh-calls.log"
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "the pass exited $MERGES_CODE: $MERGES_OUT"
  [ "$(gh_count)" = 0 ] || fail "the pass asked GitHub about a handed-over card: $(gh_calls)"
  [ "$(store_q "select count(*) from handoffs where card = 'ABC-1'")" = "$before" ] ||
    fail "the pass recorded something of a handed-over card: $(abc1_rows)"
  [ -z "$(sends)" ] || fail "the pass typed into a terminal: $(sends)"
}

# A card another machine has taken since, as with task pickup --take, is
# that machine's to watch: a pass asks Linear once who holds the cards that
# wait, within Linear's cap, records each that mac-b holds as handed over
# here, naming its task and the commit origin lacks, and asks GitHub nothing
# about it, records no merge though its pull requests have merged, and
# leaves its task as it was. The next pass finds it handed over, and asks
# Linear nothing.
case_task_merges_leaves_a_card_another_machine_took() {
  merges_demo api web
  local cost
  commit_in "$T/abc-1-x/api" orders.csv
  # No canned answers: the stand-in answers from the attachments it keeps.
  rm -rf "$TMP/linear"
  taken_by_b ABC-1
  both_merged
  rm -f "$TMP/gh-calls.log" "$TMP/curl-calls.log"
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "the pass exited $MERGES_CODE: $MERGES_OUT"
  [ "$(curl_count)" = 1 ] || fail "did not ask Linear once: $(curl_calls)"
  [ "$(sent_body 1 | jq -c '.variables | [.first, .urls, .filter]')" = \
    '[1,["https://ocnus.invalid/card/ABC-1"],{"or":[{"and":[{"team":{"key":{"eq":"ABC"}}},{"number":{"in":[1]}}]}]}]' ] ||
    fail "did not ask for ABC-1's attachment by its team and number: $(sent_body 1)"
  if ! cost=$(sent_body 1 | question_cost 2>&1); then fail "could not count the question's cost: $cost"
  elif [ "$cost" -gt 10000 ]; then fail "the question costs $cost points, over Linear's cap"
  fi
  [ "$(gh_count)" = 0 ] || fail "the pass asked GitHub about a card mac-b took: $(gh_calls)"
  taken_recorded ABC-1 "$(taken_left "$T/abc-1-x")"
  [ "$(abc1_rows | grep -c '^pr done merged$')" = 0 ] || fail "recorded the merge of a card mac-b took: $(abc1_rows)"
  task_whole 'a card mac-b took'
  case $MERGES_OUT in *"$(taken_says ABC-1)"*) ;; *) fail "the pass did not say mac-b took ABC-1: $MERGES_OUT" ;; esac
  rm -f "$TMP/curl-calls.log"
  merges --once
  [ "$(curl_count)" = 0 ] && [ "$(gh_count)" = 0 ] || fail "the next pass asked about the card: $(curl_calls) $(gh_calls)"
}

# A card that mac-b holds in Linear, which it took nothing from here, is
# left out of a pass, with a note, and nothing of it is recorded here or
# written in Linear, so the next pass asks again, though this machine has a
# start of it: as once mac-b wrote it up, at plan, or once mac-b started it,
# past its approval, which no start here takes from mac-b. With no other
# card waiting, the pass ends without writing .alive, and task log says
# that mac-b holds the card, with the commands to go on, task merged among
# them, as the pass left it in the card's .holder file. Before LAB-668 it
# said only that ocnus's watch was not running, as LAB-645's did. Once
# mac-b's run of it has ended, it holds the card for no machine, and the
# pass watches it: its merge is recorded here, and the .holder file goes.
case_task_merges_leaves_out_a_card_held_elsewhere_and_records_nothing() {
  merges_demo api web
  local held at out now holder=$HOME/.config/ocnus/merges/demo/ABC-1.holder
  # No canned answers: the stand-in answers from the attachments it keeps.
  rm -rf "$TMP/linear"
  held_by_b ABC-1
  both_merged
  for held in "$(b_attachment)" "$(b_approval | jq -c '.step = "start" | .next = "refresh"')"; do
    at="mac-b at $(jq -r .step <<< "$held")"
    printf '%s\n' "$held" > "$TMP/linear/attachment-ABC-1.json"
    rm -f "$TMP/gh-calls.log" "$TMP/curl-calls.log"
    merges --once
    [ "$MERGES_CODE" = 0 ] || fail "$at: the pass exited $MERGES_CODE: $MERGES_OUT"
    [ "$(gh_count)" = 0 ] || fail "$at: the pass asked GitHub about a card mac-b holds: $(gh_calls)"
    case $MERGES_OUT in *"$(held_says ABC-1)"*) ;; *) fail "$at: the pass did not say mac-b holds ABC-1: $MERGES_OUT" ;; esac
    [ "$(abc1_rows | grep -c '^handover ')" = 0 ] || fail "$at: recorded a card mac-b holds as handed over: $(abc1_rows)"
    [ -z "$(attachments_sent)" ] || fail "$at: wrote the attachment of a card mac-b holds: $(attachments_sent)"
    task_whole "a card mac-b holds, $at"
    [ ! -e "$HOME/.config/ocnus/merges/.alive" ] || fail "$at: the pass wrote .alive with no card to watch"
    out=$("$E" task log demo ABC-1 2>&1)
    now=$(tail -n 1 <<< "$out")
    case $now in
      "    now: nothing watching its pull requests: $(held_watch_says ABC-1), for "*) ;;
      *) fail "$at: task log does not name mac-b and the commands to go on, task merged among them: $out" ;;
    esac
    case $now in *"ocnus's watch not running"*) fail "$at: task log says the watch is not running: $now" ;; esac
  done
  b_attachment ended > "$TMP/linear/attachment-ABC-1.json"
  merges --once
  [ "$(abc1_rows | grep -c '^pr done merged$')" = 1 ] ||
    fail "did not record the merge of a card whose run ended on mac-b: $(abc1_rows) $MERGES_OUT"
  [ ! -e "$holder" ] || fail "left the .holder file of a card it watched: $(cat "$holder")"
}

# A card this machine started while mac-b held it approved and unstarted,
# as LAB-645 was, is watched here: one pass holds it on mac-a, taken from
# mac-b, records the answer and then the merge, moves the card to Done and
# finishes its task. So it is too when Linear refuses the pass's first
# write with an error: the merge's own write holds the card then, at its
# merge. When it refuses it for its rate limit, which holds back every
# question until it resets, the merge's write too (LAB-657), the pass
# records nothing, says the merge waits for the reset and leaves the task
# and Linear as they are; the first pass after the reset holds the card,
# records the merge and finishes the task. And when the limit begins after
# the pass's write, at the move to Done, the merge's write has held the
# card already, as the first thing the merge asks Linear: the merge is
# recorded and the task finished, with the move to Done kept, for the watch
# to make once the limit resets, and its flags saying so (LAB-677). Before
# LAB-666, the pass left the card out as mac-b's, and its merge was never
# recorded; before round 5 of LAB-666, a refused first write left mac-b
# holding the card after its merge; before round 7, a rate-limited one did,
# for good; and before round 8, so did a limit that the move reached.
case_task_merges_watches_a_card_it_started_over_another_machines_approval() {
  merges_demo api web
  local first move
  for first in written refused limited move-limited; do
    merges_reset
    rm -f "$HOME/.config/ocnus/linear/limited"
    # Each row starts with no write kept, as the limited row keeps one.
    store_q "delete from linear_writes;" >/dev/null 2>&1 || true
    # No canned answers but the move's, and the refusals: the stand-in
    # answers from the attachments it keeps. The pass asks who holds the
    # cards that wait, then reads the hold and writes it, which with the
    # Machine label takes four calls; then the merge reads and writes the
    # hold again, and takes the label off, in four more, so the move's three
    # answers come from the tenth call on. With the pass's write refused at
    # the third, which puts no label on, there is no label to take off, which
    # one call finds, so they come from the seventh; with it
    # refused for the rate limit, which asks nothing more that pass and keeps
    # the hold, from the eighth: the next pass asks from the fourth who holds
    # the cards, writes nothing while the hold is kept, and the merge's
    # write, with no label to take off, takes three calls (LAB-678); and
    # with the write refused and the limit at the move, the seventh call is
    # the limit's, and nothing more is asked.
    rm -rf "$TMP/linear"
    held_by_b ABC-1
    b_approval > "$TMP/linear/attachment-ABC-1.json"
    move=10
    case $first in
      refused | move-limited)
        echo '{"errors":[{"message":"Internal server error","extensions":{"code":"INTERNAL_SERVER_ERROR"}}]}' > "$TMP/linear/3.json"
        move=7 ;;
      limited)
        echo '{"errors":[{"message":"Rate limit exceeded","extensions":{"code":"RATELIMITED"}}]}' > "$TMP/linear/3.json"
        move=8 ;;
    esac
    if [ "$first" = move-limited ]; then
      echo '{"errors":[{"message":"Rate limit exceeded","extensions":{"code":"RATELIMITED"}}]}' > "$TMP/linear/$move.json"
    else
      move_answer ABC-1 'In Review' > "$TMP/linear/$move.json"
      moved_answer Done > "$TMP/linear/$((move + 1)).json"
      blocks_answer ABC-1 Done > "$TMP/linear/$((move + 2)).json"
    fi
    both_merged
    merges --once
    [ "$MERGES_CODE" = 0 ] || fail "first write $first: the pass exited $MERGES_CODE: $MERGES_OUT"
    if [ "$first" = limited ]; then
      case $MERGES_OUT in
        *"ABC-1 in 'demo': every pull request has merged, but Linear's rate limit was reached, and it resets at "*", so the merge is recorded once it resets"*) ;;
        *) fail "first write limited: did not say the merge waits for the limit to reset: $MERGES_OUT" ;;
      esac
      [ "$(abc1_rows | grep -c '^pr done merged$')" = 0 ] || fail "first write limited: recorded the merge while Linear limited ocnus: $(abc1_rows)"
      task_whole 'first write limited'
      [ "$(cat "$TMP/linear/attachment-ABC-1.json")" = "$(b_approval)" ] ||
        fail "first write limited: changed mac-b's attachment while Linear limited ocnus: $(cat "$TMP/linear/attachment-ABC-1.json")"
      [ "$(kept_rows | cut -d '|' -f 2,4,5,9)" = 'ABC-1|hold|sync|kept' ] ||
        fail "first write limited: did not keep the pass's write: $(kept_rows)"
      # The limit resets.
      rm -f "$HOME/.config/ocnus/linear/limited"
      merges --once
      [ "$MERGES_CODE" = 0 ] || fail "first write limited: the pass after the reset exited $MERGES_CODE: $MERGES_OUT"
      [ "$(kept_rows | cut -d '|' -f 2,4,5,9)" = 'ABC-1|hold|sync|replaced' ] ||
        fail "first write limited: the merge's write did not replace the hold kept: $(kept_rows)"
    fi
    if [ "$first" = move-limited ]; then
      [ "$(abc1_rows | grep -c '^pr done merged$')" = 1 ] || fail "first write move-limited: the merge is not recorded once: $(abc1_rows) $MERGES_OUT"
      case $MERGES_OUT in
        *"ABC-1's move (merged) is kept: Linear's rate limit was reached; ocnus's watch makes it at "*) ;;
        *) fail "first write move-limited: did not say the move is kept until the limit resets: $MERGES_OUT" ;;
      esac
      [ "$(kept_rows | cut -d '|' -f 2,4,5,6,9)" = 'ABC-1|move|merged|limit|kept' ] ||
        fail "first write move-limited: did not keep the move to Done: $(kept_rows)"
      case $(store_q "select coalesce(flags, '') from handoffs where card = 'ABC-1' and next = 'merged'") in
        *"ABC-1's move (merged) is kept: Linear's rate limit was reached"*) ;;
        *) fail "first write move-limited: the merge's flags do not say the move is kept: $(store_q "select flags from handoffs where card = 'ABC-1' and next = 'merged'")" ;;
      esac
    else
      merge_recorded_once "first write $first"
    fi
    grep -qx "pr needs-human  pr answered  pr done merged " <<<"$(abc1_rows | tail -n 3 | tr '\n' ' ')" ||
      fail "first write $first: did not record the answer, then the merge: $(abc1_rows)"
    task_finished "first write $first"
    [ "$(jq -c '[.machine, .taken, .step, .next]' "$TMP/linear/attachment-ABC-1.json")" = '["mac-a",["mac-b"],"pr","merged"]' ] ||
      fail "first write $first: Linear does not have the card held by mac-a at its merge, taken from mac-b: $(cat "$TMP/linear/attachment-ABC-1.json") $MERGES_OUT"
  done
}

# The question about who holds the cards that wait gets the attachments of
# exactly those cards, as Linear reads its filter, however many newer cards
# their teams have: ABC-1 and XYZ-2 wait on their merges, and mac-b holds
# both, and Linear keeps mac-b's attachment on 23 newer cards of ABC, among
# them ABC-2, whose number is named for XYZ, and on XYZ-1, whose number is
# named for ABC, none of which waits. The pass leaves both cards out as held
# by mac-b, with a note, and asks GitHub nothing. What Linear answered holds
# ABC-1 and XYZ-2 alone, and the question costs no more than Linear lets one
# cost. The request is counted under the watch, as `linear usage` shows. Before this change each team's key and numbers were one item of the
# filter's or, which Linear joins with or, so it answered with the newest 2
# cards of both teams, and the pass watched both cards as held by no machine.
case_task_merges_asks_linear_who_holds_exactly_the_cards_that_wait() {
  merges_demo api web
  local n cost
  store_q "insert into handoffs (at, space, card, step, status, question, options)
    values (strftime('%Y-%m-%dT%H:%M:%SZ', 'now', '-5 minutes'), 'demo', 'XYZ-2', 'pr', 'needs-human',
      'Merge them.', 'merged | stop here');" >/dev/null
  # No canned answers: the stand-in answers from the attachments it keeps.
  rm -rf "$TMP/linear"
  held_by_b ABC-1 XYZ-2 XYZ-1
  for n in $(seq 2 24); do b_attachment > "$TMP/linear/attachment-ABC-$n.json"; done
  both_merged
  rm -f "$TMP/gh-calls.log" "$TMP/curl-calls.log" "$HOME/.config/ocnus/linear/requests"
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "the pass exited $MERGES_CODE: $MERGES_OUT"
  [ "$(curl_count)" = 1 ] || fail "did not ask Linear once: $(curl_calls)"
  [ "$(judged_cards 1)" = '["ABC-1","XYZ-2"]' ] ||
    fail "Linear did not answer with ABC-1 and XYZ-2 alone: $(judged_cards 1) for $(sent_body 1 | jq -c .variables)"
  if ! cost=$(sent_body 1 | question_cost 2>&1); then fail "could not count the question's cost: $cost"
  elif [ "$cost" -gt 10000 ]; then fail "the question costs $cost points, over Linear's cap"
  fi
  [ "$(gh_count)" = 0 ] || fail "the pass asked GitHub about the cards mac-b holds: $(gh_calls)"
  # The request is counted as the watch's.
  [ "$("$E" linear usage --json | jq -c '[.callers, .commands]')" = '[[{"caller":"watch","requests":1}],[{"command":"task merges","requests":1}]]' ] ||
    fail "the pass's request was not counted under the watch: $("$E" linear usage --json 2>&1)"
  case $MERGES_OUT in *"$(held_says ABC-1)"*) ;; *) fail "the pass did not say mac-b holds ABC-1: $MERGES_OUT" ;; esac
  case $MERGES_OUT in *"$(held_says XYZ-2)"*) ;; *) fail "the pass did not say mac-b holds XYZ-2: $MERGES_OUT" ;; esac
  [ "$(abc1_rows | grep -c '^pr done merged$')" = 0 ] || fail "recorded the merge of a card mac-b holds: $(abc1_rows)"
  task_whole 'a card mac-b holds'
}

# Fail unless ABC-1's task is gone, as `task finish` removes it: its folder,
# and its worktree and branch in each repo. $1 says what the case is.
task_finished() {
  local r
  [ ! -e "$T/abc-1-x" ] || fail "$1: the task folder is still there: $(ls -A "$T/abc-1-x" 2>&1)"
  for r in $MERGES_REPOS; do
    [ "$(worktrees_of "$HOME/Dev/$r")" = 1 ] || fail "$1: git still lists a worktree of $r: $(git -C "$HOME/Dev/$r" worktree list)"
    ! has_branch "$HOME/Dev/$r" feat/abc-1-x || fail "$1: the branch is still there in $r"
  done
}
# Fail unless ABC-1's task is whole: its worktree and branch in each repo.
# $1 says what the case is.
task_whole() {
  local r
  for r in $MERGES_REPOS; do
    [ "$(branch_of "$T/abc-1-x/$r" 2>/dev/null)" = feat/abc-1-x ] || fail "$1: the worktree of $r is gone: $MERGES_OUT"
    has_branch "$HOME/Dev/$r" feat/abc-1-x || fail "$1: the branch is gone in $r"
  done
}
# The line of hc-calls.log that first matches the pattern $1, or nothing.
hc_line_of() { grep -nE "$1" "$TMP/hc-calls.log" 2>/dev/null | head -n 1 | cut -d: -f1; }

# Once the merge is recorded, the task is finished with `task finish`, which
# no agent runs now: its worktrees, its branch in each repo and its
# folder are removed, then its tab is closed in the app, or with the app
# closed its terminals are ended in herdr-core. An agent idle in the tab is
# ended first with /exit, as `task close` ends one; with the tab closed, or
# its own shell in the foreground, no /exit is sent. Before this change the
# task stayed on the machine until the human finished it.
case_task_merges_finishes_the_task() {
  merges_demo api web
  local agent herdr what exit close
  for agent in closed exited idle; do
    for herdr in running stopped; do
      what="agent $agent, Herdr $herdr"
      merges_reset
      rm -f "$TMP/hc-ls.json" "$TMP"/hc-get-t1*.json
      herdr_tabs 1:t5
      case $agent in
        exited) core_terminals abc-1-x:t1; hc_term t1 none '' shell; herdr_tabs abc-1-x:t1 ;;
        idle) core_terminals abc-1-x:t1; hc_term t1 idle; close_term t1 shell after-send; herdr_tabs abc-1-x:t1 ;;
      esac
      herdr_as "$herdr"; app_in_hc_log; : > "$TMP/herdr-calls.log"
      both_merged
      merges --once
      [ "$MERGES_CODE" = 0 ] || fail "$what: exited $MERGES_CODE: $MERGES_OUT"
      merge_recorded_once "$what"
      task_finished "$what"
      exit=$(hc_line_of '^send t1 /exit$')
      if [ "$agent" = idle ]; then
        [ -n "$exit" ] || fail "$what: did not end the idle agent with /exit: $(hc_calls)"
      else
        [ -z "$exit" ] || fail "$what: sent /exit with no agent running: $(hc_calls)"
      fi
      ! grep -q '^kill t1$' "$TMP/hc-calls.log" || [ "$herdr" = stopped ] ||
        fail "$what: killed a terminal with the app open: $(hc_calls)"
      [ "$agent" != closed ] || continue
      case $herdr in
        running)
          grep -qxF 'do tab.close {"id":"tb-abc-1-x"}' "$TMP/herdr-calls.log" ||
            fail "$what: did not close the task's tab: $(cat "$TMP/herdr-calls.log")"
          close=$(hc_line_of '^app do tab\.close ') ;;
        stopped) close=$(hc_line_of '^kill t1$') ;;
      esac
      [ -n "$close" ] || { fail "$what: did not close the tab or end its terminal: $(hc_calls)"; continue; }
      [ -z "$exit" ] || [ "$exit" -lt "$close" ] || fail "$what: closed the tab before the agent exited: $(hc_calls)"
    done
  done
}

# A parked card, waiting on its merge with its tab closed and a session that
# can be continued, is not resumed once its pull requests have all merged,
# with the Herdr app open or closed: the merge is recorded, as for any card
# no agent watches, and the task is finished, with no tab opened and no
# terminal started.
case_task_merges_finishes_a_parked_card_without_resuming_it() {
  merges_demo api web
  claude_links_made
  stub claude
  session_at ABC-1 build 77777777-7777-4777-8777-777777777777 10:00:00
  write_transcript 77777777-7777-4777-8777-777777777777 "$T/abc-1-x/api" >/dev/null
  local herdr what
  for herdr in stopped running; do
    what="Herdr $herdr"
    merges_reset
    rm -f "$TMP/hc-ls.json"
    herdr_tabs
    herdr_as "$herdr"
    hc_forget
    : > "$TMP/herdr-calls.log"
    both_merged
    merges --once
    [ "$MERGES_CODE" = 0 ] || fail "$what: exited $MERGES_CODE: $MERGES_OUT"
    merge_recorded_once "$what"
    task_finished "$what"
    ! grep -q '^do tab\.new ' "$TMP/herdr-calls.log" || fail "$what: opened a tab: $(cat "$TMP/herdr-calls.log")"
    ! grep -qF '"resume"' "$TMP/hc-runs.jsonl" 2>/dev/null || fail "$what: started a terminal to resume the card: $(cat "$TMP/hc-runs.jsonl")"
    [ -z "$(sends)" ] || fail "$what: typed into a terminal: $(sends)"
  done
}

# A task that cannot be finished is left whole, nothing in its tab is closed
# or killed, and the merge's flags say what is in the way, so `task log`
# shows it: an agent idle in the tab that does not exit after /exit, one that
# has started a turn since the pass looked, which is left at once with no
# /exit and no wait, a program beside the agent that reports no status, and
# a file in api that is not committed. Each time the merge is still recorded
# once.
case_task_merges_leaves_a_task_it_cannot_finish() {
  merges_demo api web
  local herdr what out
  core_terminals abc-1-x:t1; herdr_tabs abc-1-x:t1
  for herdr in running stopped; do
    what="agent that does not exit, Herdr $herdr"
    merges_reset
    hc_term t1 idle
    herdr_as "$herdr"; : > "$TMP/herdr-calls.log"
    both_merged
    merges --once
    [ "$MERGES_CODE" = 0 ] || fail "$what: exited $MERGES_CODE: $MERGES_OUT"
    merge_recorded_once "$what"
    task_whole "$what"
    [ "$(grep -c '^send t1 /exit$' "$TMP/hc-calls.log")" = 1 ] || fail "$what: did not send /exit once: $(hc_calls)"
    ! grep -q '^kill ' "$TMP/hc-calls.log" || fail "$what: killed a terminal: $(hc_calls)"
    ! grep -q 'tab\.close' "$TMP/herdr-calls.log" || fail "$what: closed the tab: $(cat "$TMP/herdr-calls.log")"
    out=$("$E" task log demo ABC-1 2>&1)
    grep -qxF '    flags: task not finished: its agent did not exit' <<<"$out" ||
      fail "$what: the log does not say what is in the way: $out"
  done

  # The agent starts a turn once the pass has seen it idle, while Linear is
  # asked to move the card.
  what='agent busy since the pass looked'
  merges_reset
  hc_term t1 idle
  mv "$TMP/bin/curl" "$TMP/bin/curl-stub"
  stand_in "$TMP/bin/curl" <<EOF
#!/usr/bin/env bash
sed 's/"state":"idle"/"state":"working"/' "$TMP/hc-get-t1.json" > "$TMP/hc-get-t1.busy"
mv "$TMP/hc-get-t1.busy" "$TMP/hc-get-t1.json"
exec "$TMP/bin/curl-stub" "\$@"
EOF
  : > "$TMP/sleep-calls.log"
  both_merged
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "$what: exited $MERGES_CODE: $MERGES_OUT"
  merge_recorded_once "$what"
  task_whole "$what"
  ! grep -Eq '^(send|wait|kill) ' "$TMP/hc-calls.log" || fail "$what: asked the agent something: $(hc_calls)"
  [ -z "$(sleeps)" ] || fail "$what: waited on its turn: $(sleeps)"
  out=$("$E" task log demo ABC-1 2>&1)
  grep -qxF '    flags: task not finished: its agent did not exit' <<<"$out" ||
    fail "$what: the log does not say what is in the way: $out"

  # Beside the idle agent, a program in the tab that reports no status: the
  # tab cannot be closed, so the agent is not ended either.
  what='a program that reports no status beside the agent'
  merges_reset
  core_terminals abc-1-x:t1,t2; herdr_tabs abc-1-x:t1,t2
  hc_term t1 idle; close_term t1 shell after-send; hc_term t2 none
  both_merged
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "$what: exited $MERGES_CODE: $MERGES_OUT"
  merge_recorded_once "$what"
  task_whole "$what"
  ! grep -Eq '^(send|wait|kill) ' "$TMP/hc-calls.log" || fail "$what: asked a terminal something: $(hc_calls)"
  out=$("$E" task log demo ABC-1 2>&1)
  grep -qxF '    flags: task not finished: t2, in its tab, runs a program that reports no status, so it is left running' <<<"$out" ||
    fail "$what: the log does not say what is in the way: $out"

  what='a file not committed'
  rm -f "$TMP/hc-ls.json" "$TMP/hc-get-t1.json"; herdr_tabs 1:t5
  merges_reset
  echo notes > "$T/abc-1-x/api/notes.txt"
  herdr_as running; : > "$TMP/herdr-calls.log"
  both_merged
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "$what: exited $MERGES_CODE: $MERGES_OUT"
  merge_recorded_once "$what"
  task_whole "$what"
  [ "$(cat "$T/abc-1-x/api/notes.txt" 2>/dev/null)" = notes ] || fail "$what: the file is gone"
  ! grep -q 'tab\.close' "$TMP/herdr-calls.log" || fail "$what: closed the tab: $(cat "$TMP/herdr-calls.log")"
  out=$("$E" task log demo ABC-1 2>&1)
  grep -Eq '^    flags: task not finished: .*api.*notes\.txt' <<<"$out" ||
    fail "$what: the log does not name the file: $out"
}
# The block an agent records once the pull requests are open.
PR_WAITS='step: pr
status: needs-human
question: Merge https://github.com/acme/api/pull/7.
options: merged | a change you want made | stop here'

# The watch checks a minute after each pass, however long the pull requests
# have waited, by running itself again, and records the merge in the pass
# that first sees it. Each pass asks GitHub once about both pull requests.
# It ends once no card waits: after the merge, the pass that follows finds
# none, asks GitHub nothing and does not sleep.
case_task_merges_checks_every_minute_until_no_card_waits() {
  merges_demo api web
  herdr_as stopped
  stub_sleep_ends_at 3
  gh_answers api "$(pr_answer OPEN "$API_PR" 18000)" "$(pr_answer MERGED "$API_PR" 18000)"
  gh_answers web "$(pr_answer OPEN "$WEB_PR" 18000)" "$(pr_answer MERGED "$WEB_PR" 18000)"
  merges
  [ "$MERGES_CODE" = 0 ] || fail "exited $MERGES_CODE: $MERGES_OUT"
  [ "$(sleeps)" = '60 60' ] || fail "slept '$(sleeps)', not a minute after each of the two passes"
  [ "$(gh_count)" = 2 ] || fail "asked GitHub $(gh_count) times, not once in each of two passes: $(gh_calls)"
  merge_recorded_once 'merged at the second check'
}

PR_CHECKS='step: pr
status: checking
summary: Opened acme/api#7 into main.'

# Recording the agent's question with the pull requests' links wakes the
# watch, and so does its wait for their checks, pr checking, and nothing
# else it records does. herdr-core not running, it starts nothing, and the
# hand-off is recorded all the same.
case_task_handoff_wakes_the_merges_watch() {
  watch_demo api
  local out block wake
  hc_forget
  for block in 'step: build
status: needs-human
question: Build on top of it?
options: yes | no' 'step: pr
status: done
next: merged
summary: Merged.'; do
    out=$(printf '%s\n' "$block" | "$E" task handoff demo ABC-9 2>&1) || fail "task handoff exited non-zero: $out"
  done
  [ -z "$(merges_runs)" ] || fail "woke the watch with no card waiting on its merge: $(merges_runs)"
  for wake in "$PR_WAITS" "$PR_CHECKS"; do
    hc_forget
    rm -f "$TMP/core-stopped"
    out=$(printf '%s\n' "$wake" | "$E" task handoff demo ABC-1 2>&1) || fail "task handoff exited non-zero: $out"
    [ "$out" = "$wake" ] || fail "did not print the block back as it is: $out"
    [ "$(hc_run_opts)" = "$(merges_run_want | jq -c '.[:index("--")]')" ] || fail "did not start the watch as it should: $(hc_run_opts)"
    [ "$(hc_run_argv)" = "$(merges_run_want | jq -c '.[(index("--") + 1):]')" ] ||
      fail "the watch does not run task merges: $(hc_run_argv)"
    [ "$(merges_runs | grep -c '')" = 1 ] || fail "did not start the watch once for $wake: $(merges_runs)"
    hc_forget
    : > "$TMP/core-stopped"
    out=$(printf '%s\n' "$wake" | "$E" task handoff demo ABC-1 2>&1) || fail "with herdr-core stopped, task handoff exited non-zero: $out"
    [ -z "$(merges_runs)" ] || fail "woke the watch with herdr-core stopped: $(merges_runs)"
    ! grep -q '^server start' <<<"$(hc_calls)" || fail "started herdr-core: $(hc_calls)"
  done
  [ "$(store_q "select count(*) from handoffs where card = 'ABC-1' and status in ('needs-human', 'checking')")" = 4 ] ||
    fail "did not record every hand-off: $(abc1_rows)"
}

# `task merges --wake`, which the launchd agent runs every minute, wakes the
# watch as the other wakes do: it starts ocnus-merges while a card waits
# on its merge, a retry of an agent that hit an error waiting can fix is
# left, or a try for an agent that looks hung, quiet for 10 minutes, is,
# herdr-core runs and no watch runs. It starts nothing with no card
# waiting and no retry or try left, as in a space whose retries are off, for
# an agent the watch passes over until its turn file changes, while a
# watch holds the name, which hc refuses a second
# terminal, or with herdr-core stopped, which it never starts. It says
# nothing, and exits zero, whatever it found.
case_task_merges_wake_starts_the_watch_only_when_needed() {
  watch_demo api
  hc_forget
  local out
  out=$("$E" task merges --wake 2>&1) || fail "exited non-zero with no card waiting: $out"
  [ -z "$out" ] || fail "said something with no card waiting: $out"
  [ -z "$(merges_runs)" ] || fail "started the watch with no card waiting: $(merges_runs)"

  # With no card waiting, a retry of ABC-1's agent that is left, due or to
  # come, starts it, and one spent, for an error waiting can't fix or in a
  # space whose retries are off does not. So does a try for its agent that
  # looks hung, its turn going on with no tool open and no mark for over 10
  # minutes, but not once the 3 are spent, with the retries off, nor while
  # its .calm file holds its turn file's line, as once the watch found the
  # agent not working.
  local row f
  f=$(turn_file demo ABC-1 build)
  for row in 'to come|1' 'due|1' 'spent|0' 'not retryable|0' 'due, retries off|0' \
      'hang to come|1' 'hang spent|0' 'hang, retries off|0' 'hang passed over|0'; do
    rm -rf "$HOME/.config/ocnus/turns"
    rm -f "$P/demo/retry"
    case ${row%|*} in
      'to come') turn_error ABC-1 build server_error t1 10 ;;
      due) turn_error ABC-1 build server_error t1 61 ;;
      spent) turn_error ABC-1 build server_error t1 61 && turn_retries ABC-1 build 3 0 ;;
      'not retryable') turn_error ABC-1 build billing_error t1 61 ;;
      'due, retries off') turn_error ABC-1 build server_error t1 61 && printf 'off\n' > "$P/demo/retry" ;;
      hang*) turn_at ABC-1 build go t1 680 && turn_tools ABC-1 build pre 680 t1 post 640 t1 ;;
    esac
    case ${row%|*} in
      'hang spent') turn_retries ABC-1 build 3 0 ;;
      'hang, retries off') printf 'off\n' > "$P/demo/retry" ;;
      'hang passed over') cp "$f" "$f.calm" ;;
    esac
    hc_forget
    out=$("$E" task merges --wake 2>&1) || fail "exited non-zero with a retry ${row%|*}: $out"
    [ "$(merges_runs | grep -c '')" = "${row#*|}" ] || fail "a retry ${row%|*} started the watch $(merges_runs | grep -c '') times: $(merges_runs)"
  done
  rm -rf "$HOME/.config/ocnus/turns"
  rm -f "$P/demo/retry"

  store_q "insert into handoffs (at, space, card, step, status, question, options)
    values (strftime('%Y-%m-%dT%H:%M:%SZ', 'now', '-10 minutes'), 'demo', 'ABC-1', 'pr', 'needs-human',
      'Merge them.', 'merged | stop here');" >/dev/null
  hc_forget
  out=$("$E" task merges --wake 2>&1) || fail "exited non-zero with a card waiting: $out"
  [ -z "$out" ] || fail "said something when it started the watch: $out"
  [ "$(merges_runs | grep -c '')" = 1 ] || fail "did not start the watch once: $(merges_runs) $(hc_calls)"
  [ "$(hc_run_opts)" = "$(merges_run_want | jq -c '.[:index("--")]')" ] || fail "did not start the watch as it should: $(hc_run_opts)"
  [ "$(hc_run_argv)" = "$(merges_run_want | jq -c '.[(index("--") + 1):]')" ] ||
    fail "the watch does not run task merges: $(hc_run_argv)"

  hc_forget
  : > "$TMP/hc-live-ocnus-merges"
  out=$("$E" task merges --wake 2>&1) || fail "exited non-zero with a watch running: $out"
  [ -z "$out" ] || fail "said something with a watch running: $out"
  grep -q -- '^run .*--name ocnus-merges' <<<"$(hc_calls)" || fail "did not ask hc for the watch by its name: $(hc_calls)"
  [ -z "$(merges_runs)" ] || fail "started a second watch: $(merges_runs)"

  rm -f "$TMP/hc-live-ocnus-merges"
  hc_forget
  : > "$TMP/core-stopped"
  out=$("$E" task merges --wake 2>&1) || fail "exited non-zero with herdr-core stopped: $out"
  [ -z "$out" ] || fail "said something with herdr-core stopped: $out"
  [ -z "$(merges_runs)" ] || fail "started the watch with herdr-core stopped: $(merges_runs)"
  ! grep -q '^server start' <<<"$(hc_calls)" || fail "started herdr-core: $(hc_calls)"

  out=$("$E" task merges --wake --once 2>&1) && fail "took --once after --wake: $out"
  case $out in *'usage: ocnus task merges [--once | --wake]'*) ;; *) fail "did not give the usage: $out" ;; esac
}

# With the agent idle in its tab, the merge is recorded and the task
# finished, without a turn from the agent: ocnus's watch is the only one,
# so a process that still runs `ocnus task watch demo abc-1`, as an
# agent started before this change may, keeps nothing from it. With the
# Herdr app closed or open, the agent is ended with /exit, the task removed
# and its tab closed. An agent that /exit leaves at Claude Code's exit
# dialog, since background work still runs in its session, holds nothing up
# either: the pass presses 1, Exit and stop tasks, once, after /exit, and
# finishes the task once the agent's shell is back. Before this change, such
# a card was left to the agent's own watch, and before LAB-545 an agent at
# the dialog was left running, and the task with it.
case_task_merges_records_a_merge_with_an_idle_agent() {
  merges_demo api web
  local herdr at what exit pressed
  for what in 'Herdr stopped, exits on /exit' 'Herdr running, exits on /exit' 'Herdr running, at the exit dialog'; do
    herdr=${what#Herdr }; herdr=${herdr%%,*}; at=${what##*, }
    merges_reset
    rm -f "$TMP/hc-ls.json" "$TMP"/hc-get-t1*.json "$TMP"/hc-read-t1*.txt
    herdr_tabs 1:t5
    core_terminals abc-1-x:t1; hc_term t1 idle; herdr_tabs abc-1-x:t1
    if [ "$at" = 'at the exit dialog' ]; then
      close_term t1 idle after-send
      exit_dialog_screen "$TMP/hc-read-t1.after-send.txt"
      close_term t1 shell after-keys
    else
      close_term t1 shell after-send
    fi
    herdr_as "$herdr"; app_in_hc_log; : > "$TMP/herdr-calls.log"
    stub_ps 'sleep 60' '/bin/bash /Users/a/.local/bin/ocnus task watch demo abc-1'
    both_merged
    merges --once
    [ "$MERGES_CODE" = 0 ] || fail "$what: exited $MERGES_CODE: $MERGES_OUT"
    [ "$(gh_count)" = 1 ] || fail "$what: did not ask GitHub once: $(gh_calls)"
    merge_recorded_once "$what"
    task_finished "$what"
    [ -n "$(hc_line_of '^send t1 /exit$')" ] || fail "$what: did not end the idle agent with /exit: $(hc_calls)"
    if [ "$at" = 'at the exit dialog' ]; then
      exit=$(hc_line_of '^send t1 /exit$') pressed=$(hc_line_of '^keys t1 1$')
      [ -n "$pressed" ] && [ "$exit" -lt "$pressed" ] && [ "$(grep -c '^keys ' "$TMP/hc-calls.log")" = 1 ] ||
        fail "$what: did not press 1 once in t1 after /exit: $(hc_calls)"
    else
      ! grep -q '^keys ' "$TMP/hc-calls.log" || fail "$what: pressed a key though the agent exited on /exit: $(hc_calls)"
    fi
    case $MERGES_OUT in
      *'no agent is watching'*) fail "$what: still says no agent is watching: $MERGES_OUT" ;;
    esac
  done
  case $(store_q "select summary from handoffs where card = 'ABC-1' and next = 'merged'") in
    *'no agent was watching'*) fail "the merge still says no agent was watching: $(store_q "select summary from handoffs where next = 'merged'")" ;;
  esac
}

# An agent that works, waits on a person or hit an error is left to go on;
# so is a program in the tab that reports no status. Once its turn has ended,
# the merge is recorded.
case_task_merges_leaves_a_busy_agent() {
  merges_demo api web
  herdr_as stopped
  core_terminals abc-1-x:t1
  local before state
  before=$(abc1_rows)
  for state in working blocked error none; do
    merges_reset
    hc_term t1 "$state" permission
    both_merged
    merges --once
    [ "$MERGES_CODE" = 0 ] || fail "with the agent $state, exited $MERGES_CODE: $MERGES_OUT"
    nothing_recorded "with the agent $state" "$before"
  done
  merges_reset
  hc_term t1 done
  both_merged
  merges --once
  merge_recorded_once 'once the turn has ended'
}

# A card whose agent asked, then ended its turn with a background shell its
# session started still running, which keeps hc saying working for as long
# as it runs: the turn hooks wrote stop from t1 a minute ago, after the
# question and after hc says t1's status last changed (turns.sh). With the
# Herdr app closed or open, a pass reads the agent as idle, records the merge
# once, ends the agent with /exit and finishes the task. The stop is older
# than the merge the pass records before it ends the agent, which no turn of
# the agent's follows, so it still counts then. /exit is read as the command,
# and Claude Code shows its "Background work is running" dialog, while hc
# says the agent started on /exit: the pass chooses "Exit and stop tasks",
# and the agent exits. Before this change the watch left the card for as
# long as the shell ran, as it left LAB-448's merge for two and a half
# hours, and then, at the dialog, said its agent did not exit.
case_task_merges_records_a_merge_while_a_shell_of_an_ended_turn_runs() {
  merges_demo api web
  local herdr what
  for herdr in stopped running; do
    what="Herdr $herdr"
    merges_reset
    rm -f "$TMP/hc-ls.json" "$TMP"/hc-get-t1*.json
    herdr_tabs 1:t5
    core_terminals abc-1-x:t1; hc_term t1 working; close_term t1 shell after-keys; herdr_tabs abc-1-x:t1
    : > "$TMP/hc-send-starts"; exit_dialog_screen "$TMP/hc-read-t1.txt"
    turn_at ABC-1 build stop t1 60
    herdr_as "$herdr"; app_in_hc_log; : > "$TMP/herdr-calls.log"
    both_merged
    merges --once
    [ "$MERGES_CODE" = 0 ] || fail "$what: exited $MERGES_CODE: $MERGES_OUT"
    merge_recorded_once "$what"
    task_finished "$what"
    [ -n "$(hc_line_of '^send t1 /exit$')" ] || fail "$what: did not end the agent whose turn had ended with /exit: $(hc_calls)"
    [ -n "$(hc_line_of '^keys t1 1$')" ] || fail "$what: did not choose Exit and stop tasks: $(hc_calls)"
    case $(store_q "select flags from handoffs where card = 'ABC-1' and next = 'merged'") in
      *'task not finished'* | *'did not exit'*) fail "$what: the merge says the task was not finished: $(store_q "select flags from handoffs where card = 'ABC-1' and next = 'merged'")" ;;
    esac
  done
}

# An agent whose turn is still going after it asked is left to go on, though
# its turn file is there, as before this change: one that called a tool after
# its question, whose file says go, one whose stop is older than the
# question, one whose stop was written from another terminal, and one whose
# stop is older than hc says t1's status last changed, as when a session
# started there since without the hooks. A pass records nothing, and sends
# nothing to t1.
case_task_merges_leaves_an_agent_whose_turn_goes_on() {
  merges_demo api web
  herdr_as stopped
  core_terminals abc-1-x:t1
  local before what
  before=$(abc1_rows)
  for what in 'go after the question' 'stop before the question' "another terminal's stop" "stop before t1's status changed"; do
    merges_reset
    rm -rf "$HOME/.config/ocnus/turns"
    hc_term t1 working
    case $what in
      'go after the question') turn_at ABC-1 build go t1 60 ;;
      'stop before the question') turn_at ABC-1 build stop t1 900 ;;
      "another terminal's stop") turn_at ABC-1 build stop t2 60 ;;
      "stop before t1's status changed") hc_term t1 working '' agent 30 && turn_at ABC-1 build stop t1 60 ;;
    esac
    both_merged
    merges --once
    [ "$MERGES_CODE" = 0 ] || fail "$what: exited $MERGES_CODE: $MERGES_OUT"
    nothing_recorded "$what" "$before"
    ! grep -Eq '^(send|kill) t1' "$TMP/hc-calls.log" || fail "$what: sent or ended something: $(hc_calls)"
  done
}

# The card's own Claude Code idle in the task's tab, though it reports no
# status, its claude carrying the card's build turn hooks and its turn file
# saying start, written from that terminal since the card's latest hand-off:
# once the pull requests have all merged, the merge is recorded and the task
# finished, the agent ended first with /exit, as for an agent that reports
# idle. A program in the tab without those hooks is still left to go on,
# with nothing recorded, whatever its turn file says. Before LAB-515 the
# merge of such a card was never recorded, and once card_seen read it as
# idle, its task was left unfinished, as a program that reports no status.
case_task_merges_finishes_with_an_idle_agent_that_reports_no_status() {
  merges_demo api web
  herdr_as stopped
  core_terminals abc-1-x:t1
  local before
  before=$(abc1_rows)
  merges_reset
  hc_term t1 none '' agent
  turn_at ABC-1 build start t1
  both_merged
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "with a program without the hooks, exited $MERGES_CODE: $MERGES_OUT"
  nothing_recorded 'a program without the hooks' "$before"
  merges_reset
  hc_term t1 none '' claude:ABC-1:build; close_term t1 shell after-send
  turn_at ABC-1 build start t1
  both_merged
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "with an agent at rest, exited $MERGES_CODE: $MERGES_OUT"
  merge_recorded_once 'an agent at rest that reports no status'
  task_finished 'an agent at rest that reports no status'
  [ -n "$(hc_line_of '^send t1 /exit$')" ] || fail "did not end the agent at rest with /exit: $(hc_calls)"
  case $(store_q "select coalesce(flags, '') from handoffs where card = 'ABC-1' and next = 'merged'") in
    *'not finished'*) fail "left the task unfinished: $(store_q "select flags from handoffs where next = 'merged'")" ;;
  esac
}

# The human's answer that they have merged, as the agent records it once told
# in the tab, before it asks again.
AGENT_ANSWER='step: pr
status: answered
answer: merged, says the human'

# An agent that has recorded the human's answer itself keeps it: the card's
# latest row is no longer the question, so the watch records nothing. That
# holds when the agent records it while the watch is asking GitHub, after
# the watch has read the store: the log holds the agent's answer alone.
case_task_merges_leaves_a_card_the_agent_has_answered_for() {
  merges_demo api web
  herdr_as stopped
  local before
  printf '%s\n' "$AGENT_ANSWER" | "$E" task handoff demo ABC-1 >/dev/null || fail "could not record the agent's answer"
  before=$(abc1_rows)
  both_merged
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "exited $MERGES_CODE: $MERGES_OUT"
  nothing_recorded 'after the agent answered' "$before"
  [ "$(gh_count)" = 0 ] || fail "asked GitHub about a card that waits on nothing: $(gh_calls)"
  # The agent answers while GitHub is asked about the pull requests.
  store_q "delete from handoffs where card = 'ABC-1' and status = 'answered'" >/dev/null
  merges_reset
  mv "$TMP/bin/gh" "$TMP/bin/gh-stub"
  stand_in "$TMP/bin/gh" <<EOF
#!/usr/bin/env bash
printf '%s\n' "\$AGENT_ANSWER" | "$E" task handoff demo ABC-1 >/dev/null
exec "$TMP/bin/gh-stub" "\$@"
EOF
  both_merged
  AGENT_ANSWER=$AGENT_ANSWER merges --once
  [ "$MERGES_CODE" = 0 ] || fail "with the agent answering meanwhile, exited $MERGES_CODE: $MERGES_OUT"
  [ "$(gh_calls)" = 'graphql acme/api:feat/abc-1-x acme/web:feat/abc-1-x' ] ||
    fail "did not ask GitHub about both pull requests in one call: $(gh_calls)"
  [ "$(abc1_rows)" = "$before" ] || fail "recorded more than the agent's answer: $(abc1_rows)"
  [ -z "$(changes_sent)" ] || fail "asked Linear to change the card: $(changes_sent)"
}

# Until every pull request has merged, nothing is recorded and nothing is
# pushed: one still open, one closed without merging, one in conflict, or
# one GitHub could not be asked about.
case_task_merges_records_nothing_until_every_pull_request_has_merged() {
  merges_demo api web
  herdr_as stopped
  local before origin web
  before=$(abc1_rows)
  origin=$(git -C "$API" ls-remote origin)
  for web in "$(pr_answer OPEN "$WEB_PR" 600)" "$(pr_answer CLOSED "$WEB_PR" 600)" \
    "$(pr_answer OPEN "$WEB_PR" 600 CONFLICTING)" fails; do
    merges_reset
    gh_answers api "$(pr_answer MERGED "$API_PR" 600)"
    if [ "$web" = fails ]; then gh_fails_at web 1; else gh_answers web "$web"; fi
    merges --once
    [ "$MERGES_CODE" = 0 ] || fail "with web $web, exited $MERGES_CODE: $MERGES_OUT"
    nothing_recorded "with web $web" "$before"
  done
  [ "$(git -C "$API" ls-remote origin)" = "$origin" ] || fail "changed what origin has: $(git -C "$API" ls-remote origin)"
  [ -z "$(git -C "$T/abc-1-x/api" status --porcelain)" ] || fail "changed the worktree"
}

# A card that cannot be checked is passed over, and the others are still
# checked: a card with no task on this machine, and one in a space that has
# gone.
case_task_merges_passes_over_a_card_it_cannot_check() {
  merges_demo api web
  herdr_as stopped
  store_q "insert into handoffs (at, space, card, step, status, question, options) values
    (strftime('%Y-%m-%dT%H:%M:%SZ', 'now', '-1 day'), 'demo', 'ABC-7', 'pr', 'needs-human', 'Merge it.', 'merged'),
    (strftime('%Y-%m-%dT%H:%M:%SZ', 'now', '-1 day'), 'gone', 'ABC-1', 'pr', 'needs-human', 'Merge it.', 'merged');" >/dev/null
  both_merged
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "exited $MERGES_CODE: $MERGES_OUT"
  merge_recorded_once 'beside cards it cannot check'
  [ "$(store_q "select count(*) from handoffs where card = 'ABC-7' or space = 'gone'")" = 2 ] ||
    fail "recorded something for a card it could not check: $(store_q 'select * from handoffs')"
}

# A card that was waiting on its merge before ocnus's watch was there,
# whose agent has gone: nothing ever woke a watch for it. `ocnus update`,
# which follows a change to ocnus, wakes the watch, and the watch it
# starts records the merge.
case_task_merges_covers_a_card_from_before_this_change() {
  merges_demo api web
  herdr_as stopped
  both_merged
  hc_forget
  local out cmd=() arg
  out=$("$E" update --no-pull 2>&1) || fail "update exited non-zero: $out"
  [ "$(merges_runs)" = "$(merges_run_want)" ] || fail "update did not wake the watch once: $(merges_runs)"
  # What update started, run as herdr-core would run it.
  while IFS= read -r arg; do cmd+=("$arg"); done < <(hc_run_argv | jq -r '.[]')
  out=$("${cmd[@]}" 2>&1) || fail "the watch exited non-zero: $out"
  merge_recorded_once 'woken by update'
  [ "$(sleeps)" = 60 ] || fail "slept '$(sleeps)', not once before the pass that found no card waiting"
}

# A card that waits on its merge, recorded with no hc to wake a watch.
card_waits() {
  local hc=$TMP/bin/hc
  [ ! -e "$hc" ] || mv "$hc" "$hc.away"
  printf '%s\n' "$PR_WAITS" | "$E" task handoff demo ABC-9 >/dev/null || fail "could not record ABC-9's question"
  [ ! -e "$hc.away" ] || mv "$hc.away" "$hc"
  hc_forget
}

# With a card waiting on its merge, starting an agent wakes the watch too,
# as it wakes the host recorder.
case_task_new_start_and_build_wake_the_merges_watch() {
  task_demo api
  card_waits
  "$E" task start demo ABC-1 >/dev/null 2>"$TMP/err" || fail "task start exited non-zero: $(cat "$TMP/err")"
  [ "$(merges_runs)" = "$(merges_run_want)" ] || fail "task start did not wake the watch once: $(merges_runs)"
  hc_forget
  stub claude
  claude_links_made
  "$E" task new demo ABC-2 >/dev/null 2>"$TMP/err" || fail "task new exited non-zero: $(cat "$TMP/err")"
  [ "$(merges_runs)" = "$(merges_run_want)" ] || fail "task new did not wake the watch once: $(merges_runs)"
  hc_forget
  agent_stub claude
  (cd "$T/abc-1-x/api" && "$E" task build demo ABC-1) || fail "task build exited non-zero"
  agent_ran || fail "the agent did not start"
  [ "$(merges_runs)" = "$(merges_run_want)" ] || fail "task build did not wake the watch once: $(merges_runs)"
}

# Once the merge is recorded, `task new` starts the card again, and the
# blocks of that run are recorded.
case_task_new_starts_a_new_run_after_the_merge() {
  merges_demo api web
  herdr_as stopped
  both_merged
  merges --once
  merge_recorded_once 'before task new'
  stub claude
  claude_links_made
  "$E" task new demo ABC-1 >/dev/null 2>"$TMP/err" || fail "task new exited non-zero: $(cat "$TMP/err")"
  start_logged ABC-1 || fail "the new run was not recorded: $("$E" task log demo ABC-1 2>&1)"
  printf 'step: define\nstatus: done\nnext: plan\nsummary: Set the type.\n' | "$E" task handoff demo ABC-1 >/dev/null ||
    fail "refused a block of the new run"
}

# --- tasks: ocnus's watch asks GitHub once a pass ---------------------------

API9=https://github.com/acme/api/pull/9
WEB10=https://github.com/acme/web/pull/10

# The card $2, in the space $1, waits on its merge: its agent asked the human
# to merge its pull requests ten minutes ago, its latest hand-off.
#   merge_asked <space> <card>
merge_asked() {
  store_q "insert into handoffs (at, space, card, step, status, question, options)
    values (strftime('%Y-%m-%dT%H:%M:%SZ', 'now', '-10 minutes'), '$1', '$2', 'pr', 'needs-human',
      'Merge them.', 'merged | stop here');" >/dev/null
}
# The card $2, in the space $1, waits on its merge, with a task in the folder
# $3 of the space's tasks: a worktree of each repo named after it, made under
# $HOME/Dev, on the branch feat/$3, as `task start` makes it.
#   card_waits_in <space> <card> <the task's folder> <repo>...
card_waits_in() {
  local space=$1 card=$2 folder=$3 r
  shift 3
  for r in "$@"; do
    git -C "$HOME/Dev/$r" worktree add -q --no-track -b "feat/$folder" "$P/$space/tasks/$folder/$r" main ||
      fail "could not make $card's worktree of $r"
  done
  merge_asked "$space" "$card"
}
# Fail unless the last pass left, in the file of the card $2 of the space $1,
# what it saw: $3. $4 says what the case is.
card_saw() {
  local at what
  { read -r at what < "$HOME/.config/ocnus/merges/$1/$2"; } 2>/dev/null ||
    { fail "$4: left no file for $2 in $1: $MERGES_OUT"; return; }
  [ "$what" = "$3" ] || fail "$4: $2's file says '$what', not '$3': $MERGES_OUT"
}

# A pass asks GitHub about the pull requests of every card that waits on its
# merge in one call, however many cards wait, in however many spaces and
# repos: ABC-1 in demo, on api and web, ABC-2 in demo, on api, and ABC-3 in
# the space other, on web. The call names each worktree's repo and branch,
# GitHub answers each for its own branch, and each card's file says what it
# saw of its own. The next pass makes one call again. Before this change, a
# pass asked once for each worktree: four calls.
case_task_merges_asks_github_once_a_pass() {
  merges_demo api web
  herdr_as stopped
  space_made other
  space_repo_made other "$HOME/Dev/web"
  card_waits_in demo ABC-2 abc-2-y api
  card_waits_in other ABC-3 abc-3-z web
  gh_answers api "$(pr_all "$(pr_on feat/abc-1-x "$(pr_answer OPEN "$API_PR" 600)")" \
    "$(pr_on feat/abc-2-y "$(pr_answer OPEN "$API9" 600 CONFLICTING)")")"
  gh_answers web "$(pr_all "$(pr_on feat/abc-1-x "$(pr_answer OPEN "$WEB_PR" 600)")" \
    "$(pr_on feat/abc-3-z "$(pr_answer CLOSED "$WEB10" 600)")")"
  stub_sleep_ends_at 2
  merges
  [ "$MERGES_CODE" = 0 ] || fail "exited $MERGES_CODE: $MERGES_OUT"
  [ "$(sleeps)" = '60 60' ] || fail "did not make two passes: slept '$(sleeps)'"
  local call='graphql acme/api:feat/abc-1-x acme/web:feat/abc-1-x acme/api:feat/abc-2-y acme/web:feat/abc-3-z'
  [ "$(gh_calls)" = "$call
$call" ] || fail "did not ask GitHub about every card's branches in one call a pass: $(gh_calls)"
  card_saw demo ABC-1 open 'ABC-1, open in both repos'
  card_saw demo ABC-2 "conflict $API9" 'ABC-2, in conflict'
  card_saw other ABC-3 "closed $WEB10" 'ABC-3, closed'
}

# Of a branch's pull requests, only the newest counts:
# one closed before another was opened is over, whichever GitHub lists
# first. An open one whose mergeable GitHub has not worked out yet, UNKNOWN,
# is open. A closed one is closed, though GitHub says it conflicts, and it
# comes before one in conflict in the other repo, in either repo.
case_task_merges_reads_each_branchs_newest_pull_request() {
  merges_demo api web
  herdr_as stopped
  local old=${API_PR%/*}/3
  gh_answers api "$(jq -cn --arg old "$old" --arg new "$API_PR" \
    '[{url: $old, state: "CLOSED", mergeable: "MERGEABLE", createdAt: "2026-01-01T00:00:00Z"},
      {url: $new, state: "OPEN", mergeable: "UNKNOWN", createdAt: "2026-01-02T00:00:00Z"}]')"
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "exited $MERGES_CODE: $MERGES_OUT"
  abc1_saw open 'an old one closed, the newest open with UNKNOWN, none in web'
  merges_reset
  gh_answers api "$(pr_answer CLOSED "$API_PR" 600 CONFLICTING)"
  gh_answers web "$(pr_answer OPEN "$WEB_PR" 600 CONFLICTING)"
  merges --once
  abc1_saw "closed $API_PR" 'api closed and said to conflict, web in conflict'
  merges_reset
  gh_answers api "$(pr_answer OPEN "$API_PR" 600 CONFLICTING)"
  gh_answers web "$(pr_answer CLOSED "$WEB_PR" 600)"
  merges --once
  abc1_saw "closed $WEB_PR" 'api in conflict, web closed'
  merges_reset
  gh_answers api "$(jq -cn --arg old "$old" --arg new "$API_PR" \
    '[{url: $new, state: "MERGED", mergeable: "UNKNOWN", createdAt: "2026-01-02T00:00:00Z"},
      {url: $old, state: "OPEN", mergeable: "CONFLICTING", createdAt: "2026-01-01T00:00:00Z"}]')"
  gh_answers web "$(pr_answer MERGED "$WEB_PR" 600)"
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "with the newest merged, exited $MERGES_CODE: $MERGES_OUT"
  merge_recorded_once 'the newest merged, listed before an older one in conflict'
}

# A repo that GitHub answers with an error, such as one it cannot find, and
# a worktree whose origin is not on GitHub, fail only their own card, which
# records nothing, though its other pull requests have merged; the other
# cards are answered from the same call. Here ABC-1 is on api and web, ABC-2
# on api, and ABC-3 on ops, whose origin is on this machine. A call refused
# as a whole, with gh signed out or its token refused, fails every card it
# asked about, with gh's words, and the watch says to sign in.
case_task_merges_marks_only_the_card_github_could_not_answer() {
  merges_demo api web
  herdr_as stopped
  make_git_repo "$HOME/Dev/ops"
  space_repo_made demo "$HOME/Dev/ops"
  card_waits_in demo ABC-2 abc-2-y api
  card_waits_in demo ABC-3 abc-3-z ops
  local before not_github how
  before=$(abc1_rows)
  not_github="failed ops: its origin, $HOME/Dev/ops.origin.git, is not on GitHub"
  gh_answers api "$(pr_all "$(pr_on feat/abc-1-x "$(pr_answer MERGED "$API_PR" 600)")" \
    "$(pr_on feat/abc-2-y "$(pr_answer OPEN "$API9" 600)")")"
  gh_no_repo_at web 1
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "with web not found, exited $MERGES_CODE: $MERGES_OUT"
  [ "$(gh_calls)" = 'graphql acme/api:feat/abc-1-x acme/web:feat/abc-1-x acme/api:feat/abc-2-y' ] ||
    fail "did not ask GitHub about the cards on GitHub in one call: $(gh_calls)"
  abc1_saw "failed web: Could not resolve to a Repository with the name 'acme/web'." 'web not found'
  nothing_recorded 'web not found' "$before"
  card_saw demo ABC-2 open 'web not found'
  card_saw demo ABC-3 "$not_github" 'web not found'
  for how in signed_out refused; do
    merges_reset
    gh_answers api "$(pr_answer MERGED "$API_PR" 600)"
    gh_answers web "$(pr_answer MERGED "$WEB_PR" 600)"
    "gh_${how}_at" web 1
    merges --once
    [ "$MERGES_CODE" = 0 ] || fail "gh $how: exited $MERGES_CODE: $MERGES_OUT"
    [ "$(gh_count)" = 1 ] || fail "gh $how: asked GitHub $(gh_count) times, not once: $(gh_calls)"
    nothing_recorded "gh $how" "$before"
    case $how in
      signed_out) abc1_saw 'failed api: To get started with GitHub CLI, please run:  gh auth login' "gh $how"
        card_saw demo ABC-2 'failed api: To get started with GitHub CLI, please run:  gh auth login' "gh $how" ;;
      refused) abc1_saw 'failed api: HTTP 401: Bad credentials (https://api.github.com/graphql)' "gh $how"
        card_saw demo ABC-2 'failed api: HTTP 401: Bad credentials (https://api.github.com/graphql)' "gh $how" ;;
    esac
    card_saw demo ABC-3 "$not_github" "gh $how"
    case $MERGES_OUT in
      *'gh needs signing in'*'gh auth login'*) ;;
      *) fail "gh $how: did not say gh needs signing in, with gh auth login: $MERGES_OUT" ;;
    esac
  done
}

# More than 100 worktrees are asked about in calls of 100: ABC-1's 2 and
# ABC-2's 99, in two calls, the first of 100 and the second of 1. Each card
# is answered from its own, though ABC-2's are in both calls.
case_task_merges_asks_about_100_worktrees_a_call() {
  merges_demo api web
  herdr_as stopped
  local n
  for ((n = 1; n <= 99; n++)); do
    git -C "$HOME/Dev/api" worktree add -q --no-track -b "feat/abc-2-y-$n" "$T/abc-2-y/api-$n" main ||
      fail "could not make ABC-2's worktree $n"
  done
  merge_asked demo ABC-2
  gh_answers api "$(pr_all "$(pr_answer OPEN "$API_PR" 600)" \
    "$(pr_on feat/abc-2-y-99 "$(pr_answer CLOSED "$API9" 60)")")"
  gh_answers web "$(pr_answer OPEN "$WEB_PR" 600)"
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "exited $MERGES_CODE: $MERGES_OUT"
  [ "$(gh_count)" = 2 ] || fail "asked GitHub $(gh_count) times about 101 worktrees, not twice: $(gh_calls)"
  [ "$(gh_calls | awk '{ print NF - 1 }' | tr '\n' ' ')" = '100 1 ' ] ||
    fail "did not ask about 100 worktrees, then 1: $(gh_calls | awk '{ print NF - 1 }' | tr '\n' ' ')"
  [ "$(gh_calls | tail -n 1)" = 'graphql acme/api:feat/abc-2-y-99' ] || fail "the second call is not for the last worktree: $(gh_calls | tail -n 1)"
  abc1_saw open 'ABC-1, in the first call'
  card_saw demo ABC-2 "closed $API9" 'ABC-2, its last in the second call'
}

# --- tasks: what ocnus's watch leaves for task log --------------------------

# Fail unless the last pass left, in ABC-1's file, the time of the pass and
# $1, and in .alive the time it began, both within the last minute. $2 says
# what the case is.
abc1_saw() {
  local dir=$HOME/.config/ocnus/merges at what now
  now=$(date +%s)
  { read -r at what < "$dir/demo/ABC-1"; } 2>/dev/null || { fail "$2: left no file for ABC-1: $MERGES_OUT"; return; }
  [ "$what" = "$1" ] || fail "$2: the file says '$what', not '$1'"
  case $at in '' | *[!0-9]*) fail "$2: the file's time is '$at'" ;; *) [ $((now - at)) -le 60 ] || fail "$2: the file's time is $at, not now" ;; esac
  { read -r at < "$dir/.alive"; } 2>/dev/null || { fail "$2: left no .alive"; return; }
  case $at in '' | *[!0-9]*) fail "$2: .alive's time is '$at'" ;; *) [ $((now - at)) -le 60 ] || fail "$2: .alive's time is $at, not now" ;; esac
}
# Fail unless the last pass left in merges/.gh, for status, the time it
# began, within the last minute, then $1, sign-in or failed, and gh's words,
# $2. $3 says what the case is.
gh_left() {
  local at how words now
  now=$(date +%s)
  { read -r at how words < "$HOME/.config/ocnus/merges/.gh"; } 2>/dev/null || { fail "$3: left no .gh: $MERGES_OUT"; return; }
  [ "$how $words" = "$1 $2" ] || fail "$3: .gh says '$how $words', not '$1 $2'"
  case $at in '' | *[!0-9]*) fail "$3: .gh's time is '$at'" ;; *) [ $((now - at)) -le 60 ] || fail "$3: .gh's time is $at, not now" ;; esac
}
# Fail unless the last pass left no merges/.gh. $1 says what the case is.
no_gh_left() {
  [ ! -e "$HOME/.config/ocnus/merges/.gh" ] || fail "$1: left .gh: $(cat "$HOME/.config/ocnus/merges/.gh")"
}

# Each pass leaves for `task log` the time it began, in merges/.alive, and
# for each card waiting on its merge, in merges/<space>/<card>, the time and
# what it saw: the pull requests closed or in conflict, gh's error when
# GitHub could not be asked about one, open, or none for a card it did not
# check, as one whose task is not on this machine. So with the task's tab
# closed, `task log` names the pull
# request in conflict. A pass whose call to GitHub failed leaves, for
# status, in merges/.gh, the time, whether gh needs signing in, and gh's
# words; the next pass whose call worked removes it. Once no card waits, all
# of them go.
case_task_merges_leaves_what_it_saw_for_task_log() {
  merges_demo api web
  herdr_as stopped
  local out
  wake_pass CONFLICTING
  abc1_saw "conflict $API_PR" 'in conflict'
  no_gh_left 'in conflict'
  out=$("$E" task log demo 2>&1)
  grep -Eq '^ABC-1 +acme/api#7 in conflict, no agent running +for ' <<<"$out" ||
    fail "task log does not name the pull request in conflict: $out"
  wake_pass CLOSED
  abc1_saw "closed $API_PR" 'closed'
  merges_reset
  gh_fails_at api 1
  gh_answers web "$(pr_answer OPEN "$WEB_PR" 600)"
  merges --once
  abc1_saw 'failed api: error connecting to api.github.com' 'gh failing'
  gh_left failed 'error connecting to api.github.com' 'gh failing'
  merges_reset
  gh_signed_out_at api 1
  merges --once
  abc1_saw 'failed api: To get started with GitHub CLI, please run:  gh auth login' 'gh signed out'
  gh_left sign-in 'To get started with GitHub CLI, please run:  gh auth login' 'gh signed out'
  out=$("$E" task log demo ABC-1 2>&1)
  grep -Eq '^    now: nothing watching its pull requests: api: To get started with GitHub CLI, please run:  gh auth login, for ' <<<"$(tail -n 1 <<<"$out")" ||
    fail "task log does not say that nothing is watching them: $out"
  # api's checks still run, then one has failed: the card's file names the
  # pull request, and its .checks file has its line, which task log reads.
  local f=$HOME/.config/ocnus/merges/demo/ABC-1.checks
  merges_reset
  gh_answers api "$(pr_with_checks "$(pr_answer OPEN "$API_PR" 600)" - "$(check_run tests IN_PROGRESS - 60 11)")"
  gh_answers web "$(pr_answer OPEN "$WEB_PR" 600)"
  merges --once
  abc1_saw "checking $API_PR" 'checks running'
  [ "$(cat "$f" 2>&1)" = "running $API_PR" ] || fail "checks running: the .checks file is not api's line: $(cat "$f" 2>&1)"
  out=$("$E" task log demo 2>&1)
  grep -Eq '^ABC-1 +acme/api#7: checks running +for ' <<<"$out" ||
    fail "task log does not say that api's checks are running: $out"
  merges_reset
  gh_answers api "$(pr_with_checks "$(pr_answer OPEN "$API_PR" 600 '' FAILURE)" - "$(check_run tests COMPLETED FAILURE 60 11)")"
  gh_answers web "$(pr_with_checks "$(pr_answer OPEN "$WEB_PR" 600)" - "$(check_run tests IN_PROGRESS - 60 21)")"
  merges --once
  abc1_saw "failing $API_PR" 'a check failed'
  [ "$(cat "$f" 2>&1)" = "failed $API_PR
running $WEB_PR" ] || fail "a check failed: the .checks file is not api's and web's lines: $(cat "$f" 2>&1)"
  out=$("$E" task log demo 2>&1)
  grep -Eq '^ABC-1 +acme/api#7: a check failed, no agent running +for ' <<<"$out" ||
    fail "task log does not name the pull request whose check failed: $out"
  wake_pass OPEN
  abc1_saw open 'open'
  [ ! -e "$f" ] || fail "left the .checks file once no checks run or failed: $(cat "$f")"
  no_gh_left 'the call after gh was signed in again'
  merges_reset
  gh_refused_at api 1
  merges --once
  gh_left sign-in 'HTTP 401: Bad credentials (https://api.github.com/graphql)' 'token refused'
  # The task is not on this machine: GitHub is asked nothing.
  mv "$T/abc-1-x" "$TMP/abc-1-x.away"
  gh_reset
  merges --once
  abc1_saw none 'no task'
  [ "$(gh_count)" = 0 ] || fail "asked GitHub about a card with no task: $(gh_calls)"
  no_gh_left 'a pass that asked GitHub nothing'
  mv "$TMP/abc-1-x.away" "$T/abc-1-x"
  # The card no longer waits.
  merges_reset
  abc1_block 'step: pr' 'status: answered' 'answer: stop here'
  merges --once
  [ ! -e "$HOME/.config/ocnus/merges" ] || fail "left the folder once no card waits: $(ls -AR "$HOME/.config/ocnus/merges")"
}

# The marks of demo's cards at the pr step, as `task log --json` counts them
# for the Step counts section, with a comma between.
pr_marks() { "$E" task log demo --json | jq -r '.counts[] | select(.step == "pr") | .marks | join(",")'; }
# One pass of the watch after merges_reset. api's pull request is open, with
# its mergeable $1 and its checks $2, as pr_answer takes them, and web's is
# open with $3 and $4, or web has no pull request when they are left out.
ready_pass() {
  merges_reset
  gh_answers api "$(pr_answer OPEN "$API_PR" 600 "$1" "$2")"
  [ $# -lt 4 ] || gh_answers web "$(pr_answer OPEN "$WEB_PR" 600 "$3" "$4")"
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "with api $1 $2 and web ${3:-with no pull request} ${4:-}, exited $MERGES_CODE: $MERGES_OUT"
}

# A pass says ready, in the card's file, once every pull request of the card
# is open and ready to merge: GitHub says that each can be merged, MERGEABLE,
# and that its checks passed, SUCCESS, or that it has none, as in a repo with
# no checks. So `task log --json` marks the card ready at the pr step, which
# the Step counts section shows green, while the list still shows it as
# waiting on the human. Nothing is recorded: the card still waits on its
# merge, in one call to GitHub a pass. Before this change the pass said open,
# and GitHub was not asked what the checks came to.
case_task_merges_says_when_a_card_is_ready_to_merge() {
  merges_demo api web
  herdr_as stopped
  local before out
  before=$(abc1_rows)
  ready_pass MERGEABLE SUCCESS MERGEABLE SUCCESS
  abc1_saw ready 'both passed'
  [ "$(pr_marks)" = ready ] || fail "with both passed, task log marks the card: $(pr_marks)"
  out=$("$E" task log demo 2>&1)
  grep -Eq '^ABC-1 +waiting on the human +for ' <<<"$out" ||
    fail "the list does not show the ready card as waiting on the human: $out"
  nothing_recorded 'both passed' "$before"
  [ "$(gh_calls)" = 'graphql acme/api:feat/abc-1-x acme/web:feat/abc-1-x' ] ||
    fail "did not ask GitHub about both branches in one call: $(gh_calls)"
  ready_pass MERGEABLE SUCCESS MERGEABLE none
  abc1_saw ready 'api passed, web has no checks'
  ready_pass MERGEABLE none MERGEABLE none
  abc1_saw ready 'neither has checks'
  [ "$(pr_marks)" = ready ] || fail "with no checks, task log marks the card: $(pr_marks)"
  ready_pass MERGEABLE SUCCESS
  abc1_saw ready 'api passed, web has no pull request'
  nothing_recorded 'api passed, web has no pull request' "$before"
}

# A pass says open, as before, while a pull request of the card is open and
# not ready to merge: its checks are still running, PENDING or EXPECTED, or
# one failed, FAILURE or ERROR; GitHub has not yet said whether it can merge,
# UNKNOWN; or another pull request of the card has merged already. `task log
# --json` marks such a card needs-human. One in conflict is conflict, though
# its checks passed. A pull request whose checks GitHub will not give, as
# when gh's token may not read them, is open too: never ready, with nothing
# counted as failed. Nothing is recorded for any of them, and the merge of a
# card whose pull requests were ready is recorded as before, once they
# merge, whether or not their checks can be read.
case_task_merges_says_open_until_every_pull_request_is_ready() {
  merges_demo api web
  herdr_as stopped
  local before checks
  before=$(abc1_rows)
  for checks in PENDING EXPECTED FAILURE ERROR; do
    ready_pass MERGEABLE SUCCESS MERGEABLE "$checks"
    abc1_saw open "web's checks $checks"
    [ "$(pr_marks)" = needs-human ] || fail "with web's checks $checks, task log marks the card: $(pr_marks)"
    ready_pass MERGEABLE "$checks"
    abc1_saw open "api's checks $checks, web has no pull request"
  done
  ready_pass UNKNOWN SUCCESS MERGEABLE SUCCESS
  abc1_saw open 'api not yet known to merge'
  ready_pass MERGEABLE SUCCESS UNKNOWN none
  abc1_saw open 'web not yet known to merge, with no checks'
  ready_pass CONFLICTING SUCCESS MERGEABLE SUCCESS
  abc1_saw "conflict $API_PR" 'api in conflict, its checks passed'
  [ "$(pr_marks)" = stuck ] || fail "with api in conflict and no agent running, task log marks the card: $(pr_marks)"
  # GitHub will not say what api's checks came to.
  ready_pass MERGEABLE forbidden MERGEABLE SUCCESS
  abc1_saw open "api's checks cannot be read"
  no_gh_left "api's checks cannot be read"
  [ "$(pr_marks)" = needs-human ] || fail "with api's checks not readable, task log marks the card: $(pr_marks)"
  nothing_recorded "api's checks cannot be read" "$before"
  # One has merged and the other is ready: the card still waits, not ready.
  merges_reset
  gh_answers api "$(pr_answer MERGED "$API_PR" 600 MERGEABLE SUCCESS)"
  gh_answers web "$(pr_answer OPEN "$WEB_PR" 600 MERGEABLE SUCCESS)"
  merges --once
  abc1_saw open 'api merged, web ready'
  [ "$(pr_marks)" = needs-human ] || fail "with api merged and web ready, task log marks the card: $(pr_marks)"
  nothing_recorded 'api merged, web ready' "$before"
  # Ready, then merged.
  ready_pass MERGEABLE SUCCESS MERGEABLE SUCCESS
  abc1_saw ready 'both ready'
  nothing_recorded 'both ready' "$before"
  merges_reset
  gh_answers api "$(pr_answer MERGED "$API_PR" 600 MERGEABLE forbidden)"
  gh_answers web "$(pr_answer MERGED "$WEB_PR" 600)"
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "with both merged, exited $MERGES_CODE: $MERGES_OUT"
  merge_recorded_once "ready, then merged, api's checks not readable"
}

# --- tasks: bringing a pull request behind its default branch up to date ----

# Whether the branch $2 on the origin of the repo $1 holds main's newest
# commit there.
holds_main() { git --git-dir="$HOME/Dev/$1.origin.git" merge-base --is-ancestor main "$2" 2>/dev/null; }
# GitHub's answer for the pull request $2 of the branch $1: open, its checks
# passed, and with what GitHub says of merging it, $3: BEHIND, CLEAN, BLOCKED
# or DIRTY, which is in conflict too.
behind_answer() {
  local mergeable=MERGEABLE
  [ "$3" != DIRTY ] || mergeable=CONFLICTING
  pr_merge_state "$(pr_on "$1" "$(pr_answer OPEN "$2" 600 "$mergeable" SUCCESS)")" "$3"
}
# Stand-ins for npm and for ocnus that only log, so that a case can tell that
# the watch ran no test.
no_tests_run() {
  stub npm 1
  stub ocnus 1
}
tests_ran() { cat "$TMP/npm-calls.log" "$TMP/ocnus-calls.log" 2>/dev/null; }

# Where main takes a pull request only once it is up to date with it, a pass
# brings every open pull request of a waiting card that GitHub calls BEHIND
# up to date: here ABC-1's and ABC-2's, on api. It asks GitHub for its Update
# branch at the head each had, so each branch on origin then holds a merge of
# main, and wakes no agent and runs no test. Before this change, each stayed
# blocked as behind until the human clicked Update branch on GitHub.
case_task_merges_brings_a_behind_pull_request_up_to_date() {
  behind_demo
  card_waits_in demo ABC-2 abc-2-y api
  commit_in "$T/abc-2-y/api" items.csv
  git -C "$T/abc-2-y/api" push -q -u origin feat/abc-2-y 2>/dev/null || fail "could not push ABC-2's branch"
  local head1 head2 updates
  head1=$(origin_at api feat/abc-1-x) head2=$(origin_at api feat/abc-2-y)
  gh_answers api "$(pr_all "$(behind_answer feat/abc-1-x "$API_PR" BEHIND)" "$(behind_answer feat/abc-2-y "$API9" BEHIND)")"
  no_tests_run
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "exited $MERGES_CODE: $MERGES_OUT"
  holds_main api feat/abc-1-x || fail "ABC-1's branch on origin does not hold main: $MERGES_OUT"
  holds_main api feat/abc-2-y || fail "ABC-2's branch on origin does not hold main: $MERGES_OUT"
  updates=$(gh_updates)
  [ "$updates" = "repos/acme/api/pulls/7/update-branch {\"expected_head_sha\":\"$head1\"}
repos/acme/api/pulls/9/update-branch {\"expected_head_sha\":\"$head2\"}" ] ||
    fail "did not ask GitHub to update each pull request once, at its head: $updates"
  [ "$(git --git-dir="$HOME/Dev/api.origin.git" log -1 --format=%s feat/abc-1-x)" = "Merge branch 'main' into feat/abc-1-x" ] ||
    fail "ABC-1's branch was not brought up to date by GitHub's merge"
  [ -z "$(sends)" ] || fail "woke an agent: $(sends)"
  [ -z "$(tests_ran)" ] || fail "ran tests: $(tests_ran)"
  case $MERGES_OUT in
    *"ABC-1 in 'demo': acme/api#7 is behind its default branch, so GitHub was asked to bring it up to date by a merge"*) ;;
    *) fail "did not say it brought ABC-1's pull request up to date: $MERGES_OUT" ;;
  esac
  # GitHub calls them BLOCKED now, while their checks run again: nothing more.
  rm -f "$TMP/gh-calls.log"
  merges --once
  [ -z "$(gh_updates)" ] || fail "asked GitHub again: $(gh_updates)"
}

# The task's worktree takes GitHub's merge in the same pass, so a plain git
# push from it goes through without a force. A merge GitHub made that the
# worktree has not taken yet, after the agent has committed on top of the
# head it had, is taken at the next pass with the agent's commit on top.
case_task_merges_takes_the_update_into_the_worktree() {
  behind_demo
  local wt=$T/abc-1-x/api head merged out
  gh_answers api "$(behind_answer feat/abc-1-x "$API_PR" BEHIND)"
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "exited $MERGES_CODE: $MERGES_OUT"
  [ "$(git -C "$wt" rev-parse HEAD)" = "$(origin_at api feat/abc-1-x)" ] ||
    fail "the worktree is not at GitHub's merge: $MERGES_OUT"
  git -C "$wt" merge-base --is-ancestor "$(origin_at api main)" HEAD || fail "the worktree does not hold main"
  [ ! -e "$HOME/.config/ocnus/merges/demo/ABC-1.update" ] ||
    fail "kept a note of the update once the worktree took it: $(cat "$HOME/.config/ocnus/merges/demo/ABC-1.update")"
  commit_in "$wt" after.txt
  out=$(git -C "$wt" push -q 2>&1) || fail "a plain git push from the worktree failed: $out"
  # GitHub's merge, made on origin, that the worktree has not taken yet, and
  # a commit the agent made since on the head it had.
  merges_reset
  main_moves api two
  head=$(git -C "$wt" rev-parse HEAD)
  elsewhere_merge api feat/abc-1-x
  merged=$(origin_at api feat/abc-1-x)
  mkdir -p "$HOME/.config/ocnus/merges/demo"
  printf 'made %s api %s\n' "$API_PR" "$head" > "$HOME/.config/ocnus/merges/demo/ABC-1.update"
  commit_in "$wt" mine.txt
  gh_answers api "$(behind_answer feat/abc-1-x "$API_PR" BLOCKED)"
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "the next pass exited $MERGES_CODE: $MERGES_OUT"
  [ "$(git -C "$wt" rev-parse HEAD^)" = "$merged" ] || fail "the agent's commit is not on top of GitHub's merge: $MERGES_OUT"
  [ "$(git -C "$wt" log -1 --format=%s)" = 'add mine.txt' ] || fail "the agent's commit is not the newest"
  [ -z "$(gh_updates)" ] || fail "asked GitHub to update it again: $(gh_updates)"
  out=$(git -C "$wt" push -q 2>&1) || fail "a plain git push after the take failed: $out"
}

# While the agent works in the task's tab, or the worktree has a change not
# committed, a pass asks GitHub nothing and leaves the worktree and the
# branch on origin as they were, saying why. Once the turn has ended, with
# nothing left uncommitted, the next pass brings it up to date.
case_task_merges_leaves_a_behind_pull_request_to_a_working_agent() {
  behind_demo
  local wt=$T/abc-1-x/api head files
  core_terminals abc-1-x:t1
  head=$(git -C "$wt" rev-parse HEAD)
  hc_term t1 working
  gh_answers api "$(behind_answer feat/abc-1-x "$API_PR" BEHIND)"
  merges --once
  [ -z "$(gh_updates)" ] || fail "asked GitHub to update it while the agent works: $(gh_updates)"
  [ "$(git -C "$wt" rev-parse HEAD)" = "$head" ] && [ "$(origin_at api feat/abc-1-x)" = "$head" ] ||
    fail "changed the branch while the agent works"
  case $MERGES_OUT in *"acme/api#7 is behind its default branch, but its agent is at work"*) ;; *) fail "did not say it waits for the agent: $MERGES_OUT" ;; esac
  merges_reset
  hc_term t1 idle
  printf 'not yet\n' > "$wt/orders.csv"
  files=$(ls -a "$wt")
  gh_answers api "$(behind_answer feat/abc-1-x "$API_PR" BEHIND)"
  merges --once
  [ -z "$(gh_updates)" ] || fail "asked GitHub to update it with a change not committed: $(gh_updates)"
  [ "$(cat "$wt/orders.csv")" = 'not yet' ] && [ "$(ls -a "$wt")" = "$files" ] || fail "changed the worktree's files"
  [ "$(origin_at api feat/abc-1-x)" = "$head" ] || fail "changed the branch on origin with a change not committed"
  git -C "$wt" checkout -q -- orders.csv
  merges_reset
  gh_answers api "$(behind_answer feat/abc-1-x "$API_PR" BEHIND)"
  merges --once
  [ "$(gh_updates | grep -c '')" = 1 ] || fail "did not bring it up to date once the turn had ended: $(gh_updates) $MERGES_OUT"
  [ "$(git -C "$wt" rev-parse HEAD)" = "$(origin_at api feat/abc-1-x)" ] && holds_main api feat/abc-1-x ||
    fail "the worktree did not take GitHub's merge once the turn had ended: $MERGES_OUT"
}

# GitHub refuses the update, as for a branch it may not push to: the branch
# on origin and the worktree stay as they were, `task log` shows the pull
# request behind its default branch with GitHub's words, and the next pass
# asks GitHub nothing more while nothing has moved. Once main moves again,
# it asks again. The note goes once the card no longer waits.
case_task_merges_says_why_it_could_not_update() {
  behind_demo
  local wt=$T/abc-1-x/api head out
  head=$(git -C "$wt" rev-parse HEAD)
  gh_answers api "$(behind_answer feat/abc-1-x "$API_PR" BEHIND)"
  gh_update_refused api 'Resource not accessible by integration'
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "exited $MERGES_CODE: $MERGES_OUT"
  [ "$(gh_updates | grep -c '')" = 1 ] || fail "did not ask GitHub once: $(gh_updates)"
  [ "$(origin_at api feat/abc-1-x)" = "$head" ] && [ "$(git -C "$wt" rev-parse HEAD)" = "$head" ] ||
    fail "changed the branch though GitHub refused"
  abc1_saw "behind $API_PR Resource not accessible by integration" 'refused'
  out=$("$E" task log demo 2>&1)
  grep -Eq '^ABC-1 +acme/api#7 behind its default branch, not brought up to date: Resource not accessible by integration +for ' <<<"$out" ||
    fail "task log does not say why it was not brought up to date: $out"
  [ "$(pr_marks)" = stuck ] || fail "task log does not mark the card stuck: $(pr_marks)"
  rm -f "$TMP/gh-calls.log"
  merges --once
  [ -z "$(gh_updates)" ] || fail "asked GitHub again while nothing had moved: $(gh_updates)"
  abc1_saw "behind $API_PR Resource not accessible by integration" 'refused, the next pass'
  main_moves api two
  rm -f "$TMP/gh-calls.log" "$TMP/gh/api/update.err"
  merges --once
  [ "$(gh_updates | grep -c '')" = 1 ] || fail "did not ask again once main moved: $(gh_updates) $MERGES_OUT"
  abc1_saw open 'brought up to date once main moved'
  # The card no longer waits.
  gh_answers api "$(behind_answer feat/abc-1-x "$API_PR" BEHIND)"
  gh_update_refused api 'Resource not accessible by integration'
  main_moves api three
  merges --once
  [ -e "$HOME/.config/ocnus/merges/demo/ABC-1.update" ] || fail "kept no note of the refusal: $MERGES_OUT"
  abc1_block 'step: pr' 'status: answered' 'answer: stop here'
  merges --once
  [ ! -e "$HOME/.config/ocnus/merges" ] || fail "left the folder once no card waits: $(ls -AR "$HOME/.config/ocnus/merges")"
}

# Only what GitHub calls BEHIND is brought up to date: a branch behind main
# on origin whose pull request GitHub calls CLEAN or BLOCKED, as in a repo
# that does not require branches to be up to date, gets no call, and one in
# conflict, DIRTY, goes to the agent as before, with no update either.
case_task_merges_updates_only_what_the_forge_blocks() {
  behind_demo
  local state head
  head=$(origin_at api feat/abc-1-x)
  core_terminals abc-1-x:t1
  hc_term t1 idle
  for state in CLEAN BLOCKED DIRTY; do
    merges_reset
    gh_answers api "$(behind_answer feat/abc-1-x "$API_PR" "$state")"
    merges --once
    [ "$MERGES_CODE" = 0 ] || fail "$state: exited $MERGES_CODE: $MERGES_OUT"
    [ -z "$(gh_updates)" ] || fail "$state: asked GitHub to update it: $(gh_updates)"
    [ "$(origin_at api feat/abc-1-x)" = "$head" ] || fail "$state: changed the branch on origin"
  done
  case $(sends) in *"send t1 ocnus-merges: $API_PR is in conflict with its default branch."*) ;; *) fail "DIRTY: did not wake the agent for the conflict: $(sends)" ;; esac
}

# --- tasks: ocnus's watch on GitLab -----------------------------------------

GL_API=https://gitlab.com/acme/sub/api/-/merge_requests/7
GL_WEB=https://gitlab.com/acme/sub/web/-/merge_requests/8

# merges_demo, with the forge on GitLab: each repo's origin is a project in
# the subgroup acme/sub on gitlab.com, and glab is the stand-in, which has
# been asked nothing (gitlab_repos).
gitlab_demo() {
  merges_demo "$@"
  gitlab_repos "$@"
}
# One pass of the watch on GitLab after merges_reset, with api's merge
# request the answer $1 and web's $2, as mr_answer makes them, or web with
# none when it is left out.
gitlab_pass() {
  merges_reset
  glab_reset
  glab_answers acme_sub_api "$1"
  [ $# -lt 2 ] || glab_answers acme_sub_web "$2"
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "exited $MERGES_CODE: $MERGES_OUT"
}

# With the forge on GitLab, a pass asks GitLab about the merge requests of
# the card's task in one glab api graphql call to gitlab.com, naming each
# project by its full path, in a subgroup, and its branch, each as a
# variable of type ID! or String!, and asks GitHub nothing. It reads
# GitLab's states as it reads GitHub's: none with no merge request;
# checking while the pipeline of one opened runs, and failing once it has
# failed, naming it; open while GitLab cannot merge one yet, or it is
# locked as GitLab merges it; ready once each is opened,
# GitLab can merge it and its pipeline passed or it has none; conflict for
# one GitLab says conflicts, which task log names by its short name,
# acme/sub/api!7; and closed for one closed, whatever else GitLab says of
# it. Nothing is recorded for any of them.
case_task_merges_reads_each_state_on_gitlab() {
  gitlab_demo api web
  herdr_as stopped
  local before out
  before=$(abc1_rows)
  gitlab_pass '[]' '[]'
  abc1_saw none 'no merge request'
  [ "$(glab_calls)" = 'graphql acme/sub/api:feat/abc-1-x acme/sub/web:feat/abc-1-x' ] ||
    fail "did not ask GitLab about both projects' branches in one call: $(glab_calls)"
  [ "$(gh_count)" = 0 ] || fail "asked GitHub with the forge on GitLab: $(gh_calls)"
  out=$(cat "$TMP/glab-queries.log")
  case $out in *'$p0: ID!, $b0: String!, $p1: ID!, $b1: String!'*) ;; *) fail "the query does not take each path and branch as a variable: $out" ;; esac
  case $out in *acme/sub*) fail "the query holds a project's path: $out" ;; esac
  gitlab_pass "$(mr_answer opened "$GL_API" 600)" "$(mr_answer opened "$GL_WEB" 600)"
  abc1_saw "checking $GL_API $GL_WEB" 'both opened, pipelines running'
  gitlab_pass "$(mr_answer opened "$GL_API" 600 false none)" "$(mr_answer opened "$GL_WEB" 600 false none)"
  abc1_saw ready 'both opened, no pipelines'
  gitlab_pass "$(mr_answer opened "$GL_API" 600 false SUCCESS)" "$(mr_answer opened "$GL_WEB" 600 false SUCCESS)"
  abc1_saw ready 'both opened, pipelines passed'
  gitlab_pass "$(mr_answer opened "$GL_API" 600 false SUCCESS)" "$(mr_answer opened "$GL_WEB" 600 false RUNNING)"
  abc1_saw "checking $GL_WEB" "web's pipeline running"
  gitlab_pass "$(mr_answer opened "$GL_API" 600 false SUCCESS)" "$(mr_answer opened "$GL_WEB" 600 false FAILED)"
  abc1_saw "failing $GL_WEB" "web's pipeline failed"
  gitlab_pass "$(mr_answer opened "$GL_API" 600 false SUCCESS)" "$(mr_answer opened "$GL_WEB" 600 false SUCCESS CHECKING)"
  abc1_saw open 'GitLab still checking whether web can merge'
  gitlab_pass "$(mr_answer opened "$GL_API" 600 false SUCCESS)" "$(mr_answer locked "$GL_WEB" 600 false SUCCESS)"
  abc1_saw open 'web locked as GitLab merges it'
  nothing_recorded 'opened' "$before"
  gitlab_pass "$(mr_answer opened "$GL_API" 600 true SUCCESS)" "$(mr_answer opened "$GL_WEB" 600 false SUCCESS)"
  abc1_saw "conflict $GL_API" 'api in conflict'
  out=$("$E" task log demo 2>&1)
  grep -Eq '^ABC-1 +acme/sub/api!7 in conflict, no agent running +for ' <<<"$out" ||
    fail "task log does not name the merge request in conflict by its short name: $out"
  gitlab_pass "$(mr_answer closed "$GL_API" 600 true none CANNOT_BE_MERGED)" "$(mr_answer opened "$GL_WEB" 600)"
  abc1_saw "closed $GL_API" 'api closed'
  [ "$(abc1_rows | grep -c '^pr done merged$')" = 0 ] || fail "recorded a merge: $(abc1_rows)"
  [ -z "$(changes_sent)" ] || fail "asked Linear to change the card: $(changes_sent)"
}

# The human merges each merge request on GitLab's own page. The pass that
# sees every one merged into the default branch records the merge, as
# merged on GitLab, seen by ocnus's watch, then the merge with each merge
# request, moves the card to Done and finishes the task. While one is still
# open, nothing is recorded.
case_task_merges_records_a_merge_on_gitlab() {
  gitlab_demo api web
  herdr_as stopped
  local before
  before=$(abc1_rows)
  glab_reset
  glab_answers acme_sub_api "$(mr_answer opened "$GL_API" 600 false SUCCESS)" "$(mr_answer merged "$GL_API" 600)"
  glab_answers acme_sub_web "$(mr_answer opened "$GL_WEB" 600 false SUCCESS)" "$(mr_answer merged "$GL_WEB" 600)"
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "with both opened, exited $MERGES_CODE: $MERGES_OUT"
  abc1_saw ready 'both opened, pipelines passed'
  nothing_recorded 'both opened' "$before"
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "with both merged, exited $MERGES_CODE: $MERGES_OUT"
  merge_recorded_once 'merged on GitLab'
  [ "$(store_q "select answer from handoffs where card = 'ABC-1' and status = 'answered'")" = \
    "merged on GitLab, seen by ocnus's watch" ] || fail "recorded another answer: $(store_q 'select * from handoffs')"
  [ "$(store_q "select summary from handoffs where card = 'ABC-1' and next = 'merged'")" = \
    "Merged on GitLab: $GL_API, $GL_WEB. Recorded by ocnus's watch." ] ||
    fail "the merge does not name each merge request on GitLab: $(store_q "select summary from handoffs where next = 'merged'")"
  case $MERGES_OUT in *"ABC-1 in 'demo': every merge request has merged, so the merge is recorded"*) ;;
    *) fail "the pass did not say every merge request has merged: $MERGES_OUT" ;; esac
  task_finished 'merged on GitLab'
  [ "$(gh_count)" = 0 ] || fail "asked GitHub with the forge on GitLab: $(gh_calls)"
}

# A merge request merged into another branch than the default branch, as a
# slice's into the slice below's, is below, which waits as an open one
# does, until the commit at its head is in the default branch: then it is
# merged, and the merge is recorded.
case_task_merges_waits_for_a_merge_below_on_gitlab() {
  gitlab_demo api
  herdr_as stopped
  local before head
  before=$(abc1_rows)
  git -C "$T/abc-1-x/api" -c user.name=t -c user.email=t@t commit -q --allow-empty -m 'feat: x' ||
    fail "could not make the task's commit"
  head=$(git -C "$T/abc-1-x/api" rev-parse HEAD)
  gitlab_pass "$(mr_into feat/abc-0-below "$(mr_answer merged "$GL_API" 600)" "$head")"
  abc1_saw open 'merged into the slice below'
  nothing_recorded 'merged into the slice below' "$before"
  git -C "$T/abc-1-x/api" push -q origin "$head:refs/heads/main" || fail "could not put the head in main"
  gitlab_pass "$(mr_into feat/abc-0-below "$(mr_answer merged "$GL_API" 600)" "$head")"
  merge_recorded_once 'its head in the default branch'
  [ "$(store_q "select summary from handoffs where card = 'ABC-1' and next = 'merged'")" = \
    "Merged on GitLab: $GL_API. Recorded by ocnus's watch." ] ||
    fail "the merge does not name the merge request: $(store_q "select summary from handoffs where next = 'merged'")"
}

# A pass asks about 10 projects' branches a call at most, as GitLab caps a
# query's complexity: 16 worktrees take two calls, the first of 10.
case_task_merges_asks_about_10_worktrees_a_call_on_gitlab() {
  gitlab_demo api web
  herdr_as stopped
  local n
  for ((n = 1; n <= 14; n++)); do
    git -C "$HOME/Dev/api" worktree add -q --no-track -b "feat/abc-2-y-$n" "$T/abc-2-y/api-$n" main ||
      fail "could not make ABC-2's worktree $n"
  done
  merge_asked demo ABC-2
  glab_reset
  glab_answers acme_sub_api "$(mr_on feat/abc-1-x "$(mr_answer opened "$GL_API" 600)" |
    jq -c --argjson c "$(mr_on feat/abc-2-y-9 "$(mr_answer closed https://gitlab.com/acme/sub/api/-/merge_requests/9 60)")" '. + $c')"
  glab_answers acme_sub_web "$(mr_answer opened "$GL_WEB" 600)"
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "exited $MERGES_CODE: $MERGES_OUT"
  [ "$(glab_count)" = 2 ] || fail "asked GitLab $(glab_count) times about 16 worktrees, not twice: $(glab_calls)"
  [ "$(glab_calls | awk '{ print NF - 1 }' | tr '\n' ' ')" = '10 6 ' ] ||
    fail "did not ask about 10 worktrees, then 6: $(glab_calls | awk '{ print NF - 1 }' | tr '\n' ' ')"
  # The task's worktrees are asked about in the order of their names, so
  # api-9 is the last.
  [ "$(glab_calls | tail -n 1 | awk '{ print $NF }')" = 'acme/sub/api:feat/abc-2-y-9' ] ||
    fail "the second call does not end with the last worktree: $(glab_calls | tail -n 1)"
  abc1_saw "checking $GL_API $GL_WEB" 'ABC-1, in the first call'
  card_saw demo ABC-2 'closed https://gitlab.com/acme/sub/api/-/merge_requests/9' 'ABC-2, its last in the second call'
}

# With the forge on GitLab, task merges stops with no glab, naming it and
# where to get it, and the card's file is left as the last pass wrote it. A
# call GitLab refuses glab's token for fails each line it asked about, as
# a sign-in for status, naming glab auth login. A project GitLab answers
# null for, as one it cannot find or glab's sign-in cannot see, fails that
# project's line alone, saying so, and how to fix it, and another card is
# seen as GitLab has it. A worktree whose origin is not on GitLab, as one on
# github.com, fails its own line, saying so. None of them is marked merged or
# closed, and nothing is recorded.
case_task_merges_says_what_gitlab_could_not_answer() {
  gitlab_demo api web
  herdr_as stopped
  local before out saw
  before=$(abc1_rows)
  gitlab_pass "$(mr_answer opened "$GL_API" 600)" "$(mr_answer opened "$GL_WEB" 600)"
  abc1_saw "checking $GL_API $GL_WEB" 'both opened'
  saw=$(cat "$HOME/.config/ocnus/merges/demo/ABC-1")
  rm -f "$TMP/bin/glab"
  merges --once
  [ "$MERGES_CODE" != 0 ] || fail "task merges exited zero with no glab: $MERGES_OUT"
  case $MERGES_OUT in
    *'glab is not installed, so GitLab cannot be asked about the merge requests. Install it (https://gitlab.com/gitlab-org/cli), sign in with: glab auth login'*) ;;
    *) fail "task merges did not name glab and where to get it: $MERGES_OUT" ;;
  esac
  [ "$(cat "$HOME/.config/ocnus/merges/demo/ABC-1")" = "$saw" ] || fail "with no glab, changed what the watch saw: $(cat "$HOME/.config/ocnus/merges/demo/ABC-1")"
  stub_glab
  merges_reset
  glab_reset
  glab_signed_out_at acme_sub_api 1
  merges --once
  abc1_saw 'failed api: Invalid token' 'GitLab refused the token'
  gh_left sign-in 'Invalid token' 'GitLab refused the token'
  case $MERGES_OUT in *'glab needs signing in to GitLab'*'Sign in with: glab auth login'*) ;;
    *) fail "the pass did not say glab needs signing in: $MERGES_OUT" ;; esac
  card_waits_in demo ABC-2 abc-2-y api
  merges_reset
  glab_reset
  glab_answers acme_sub_api "$(mr_on feat/abc-2-y "$(mr_answer opened https://gitlab.com/acme/sub/api/-/merge_requests/9 600)")"
  glab_no_project_at acme_sub_web 1
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "with web's project null, exited $MERGES_CODE: $MERGES_OUT"
  abc1_saw "failed web: GitLab cannot find acme/sub/web, or glab's sign-in cannot see it. Check the repo's path in the worktree's origin, or sign glab in with: glab auth login" 'no project'
  card_saw demo ABC-2 'checking https://gitlab.com/acme/sub/api/-/merge_requests/9' 'ABC-2, beside a project GitLab cannot find'
  no_gh_left 'no project'
  git -C "$HOME/Dev/web" remote set-url origin https://github.com/acme/web.git
  merges_reset
  glab_reset
  merges --once
  abc1_saw 'failed web: its origin, https://github.com/acme/web.git, is not on GitLab' 'not on GitLab'
  [ "$(glab_calls)" = 'graphql acme/sub/api:feat/abc-1-x acme/sub/api:feat/abc-2-y' ] ||
    fail "asked GitLab about a worktree whose origin is not on GitLab: $(glab_calls)"
  nothing_recorded 'what GitLab could not answer' "$before"
}

# --- tasks: GitLab rebases a merge request behind its default branch --------

# behind_demo on GitLab: ABC-1's branch on api, pushed, behind main on
# origin, and its project acme/sub/api on gitlab.com, asked nothing yet.
gitlab_behind_demo() {
  behind_demo
  gitlab_repos api
}
# GitLab's answer for the merge request $2 of the branch $1: opened, its
# pipeline passed, and with what GitLab says of merging it, $3: NEED_REBASE,
# MERGEABLE, CI_MUST_PASS or another of its detailedMergeStatus.
gl_behind_answer() { mr_merge_status "$(mr_on "$1" "$(mr_answer opened "$2" 600 '' SUCCESS)")" "$3"; }
# GitLab's rebase of the branch $2 onto main, on the origin of the repo $1,
# as its Rebase button makes it.
elsewhere_rebase() {
  local d=$TMP/elsewhere
  rm -rf "$d"
  git clone -q "$HOME/Dev/$1.origin.git" "$d"
  git -C "$d" checkout -q "$2"
  git -C "$d" rebase -q origin/main >/dev/null || fail "could not rebase $2 onto main"
  git -C "$d" push -q -f origin "$2" 2>/dev/null || fail "could not push GitLab's rebase of $2"
}
# ABC-1's commit on api changes line 10 of f.txt, which main had, and main
# then changes line 8, so that GitLab's rebase of ABC-1's branch, clean as
# it is, gives ABC-1's commit other context lines, and so another patch-id.
gl_edits_near() {
  local wt=$T/abc-1-x/api d=$TMP/elsewhere
  rm -rf "$d"
  git clone -q "$HOME/Dev/api.origin.git" "$d"
  seq 1 20 > "$d/f.txt"
  git -C "$d" add f.txt
  git -C "$d" -c user.name=t -c user.email=t@t commit -q -m 'add f.txt'
  git -C "$d" push -q origin main 2>/dev/null || fail "could not land f.txt on main"
  git -C "$wt" fetch -q origin main
  git -C "$wt" rebase -q origin/main >/dev/null || fail "could not put ABC-1's branch on main"
  sed -i.bak 's/^10$/ten/' "$wt/f.txt" && rm -f "$wt/f.txt.bak"
  git -C "$wt" -c user.name=t -c user.email=t@t commit -q -am 'change line 10'
  git -C "$wt" push -q -f origin feat/abc-1-x 2>/dev/null || fail "could not push ABC-1's branch"
  git -C "$d" pull -q --rebase origin main
  sed -i.bak 's/^8$/eight/' "$d/f.txt" && rm -f "$d/f.txt.bak"
  git -C "$d" -c user.name=t -c user.email=t@t commit -q -am 'change line 8'
  git -C "$d" push -q origin main 2>/dev/null || fail "could not land line 8 on main"
}
# Whether the branch $2 on the origin of the repo $1 sits on main with no
# merge commit, as a rebase leaves it.
rebased_on_main() {
  holds_main "$1" "$2" &&
    [ -z "$(git --git-dir="$HOME/Dev/$1.origin.git" rev-list --merges "main..$2" 2>/dev/null)" ]
}

# Where the project merges by fast-forward, GitLab blocks a merge request
# behind its target branch until it is rebased, NEED_REBASE. A pass has
# GitLab rebase it, waiting until GitLab says its rebase is no longer in
# progress, so the branch on origin sits on main, and wakes no agent and runs
# no test. Before this change, it stayed blocked until the human clicked
# Rebase on GitLab.
case_task_merges_rebases_a_behind_merge_request_on_gitlab() {
  gitlab_behind_demo
  local enc=acme%2Fsub%2Fapi head
  head=$(origin_at api feat/abc-1-x)
  glab_answers acme_sub_api "$(gl_behind_answer feat/abc-1-x "$GL_API" NEED_REBASE)"
  no_tests_run
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "exited $MERGES_CODE: $MERGES_OUT"
  rebased_on_main api feat/abc-1-x || fail "ABC-1's branch on origin was not rebased onto main: $MERGES_OUT"
  [ "$(origin_at api feat/abc-1-x)" != "$head" ] || fail "ABC-1's branch on origin did not move"
  [ "$(glab_rebases)" = "projects/$enc/merge_requests/7/rebase" ] ||
    fail "did not ask GitLab to rebase the merge request once: $(glab_rebases)"
  grep -qxF "api projects/$enc/merge_requests/7?include_rebase_in_progress=true" <<< "$(glab_calls)" ||
    fail "did not ask GitLab whether its rebase was still going: $(glab_calls)"
  [ "$(gh_count)" = 0 ] || fail "asked GitHub with the forge on GitLab: $(gh_calls)"
  [ -z "$(sends)" ] || fail "woke an agent: $(sends)"
  [ -z "$(tests_ran)" ] || fail "ran tests: $(tests_ran)"
  case $MERGES_OUT in
    *"ABC-1 in 'demo': acme/sub/api!7 is behind its default branch, so GitLab was asked to bring it up to date by a rebase"*) ;;
    *) fail "did not say it had GitLab rebase ABC-1's merge request: $MERGES_OUT" ;;
  esac
  # GitLab says CI_MUST_PASS now, while its pipeline runs again: nothing more.
  glab_reset_calls
  merges --once
  [ -z "$(glab_rebases)" ] || fail "asked GitLab to rebase it again: $(glab_rebases)"
}

# The task's worktree takes GitLab's rebased branch in the same pass, though
# the rebase rewrote it, and though main changed a line next to one the
# card's commit changes, so that the rebased commit's patch-id is not the
# commit's own: a plain git push from it then goes through without a force. A rebase GitLab made that the worktree has not taken yet, after the
# agent has committed on top of the head it had, is taken at the next pass,
# with the agent's commit on top.
case_task_merges_takes_a_rebased_branch_on_gitlab() {
  gitlab_behind_demo
  local wt=$T/abc-1-x/api head rebased out
  gl_edits_near
  glab_answers acme_sub_api "$(gl_behind_answer feat/abc-1-x "$GL_API" NEED_REBASE)"
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "exited $MERGES_CODE: $MERGES_OUT"
  [ "$(git -C "$wt" rev-parse HEAD)" = "$(origin_at api feat/abc-1-x)" ] ||
    fail "the worktree is not at GitLab's rebased branch: $MERGES_OUT"
  git -C "$wt" merge-base --is-ancestor "$(origin_at api main)" HEAD || fail "the worktree does not hold main"
  [ ! -e "$HOME/.config/ocnus/merges/demo/ABC-1.update" ] ||
    fail "kept a note of the rebase once the worktree took it: $(cat "$HOME/.config/ocnus/merges/demo/ABC-1.update")"
  case $MERGES_OUT in *"the worktree $wt took GitLab's rebase of acme/sub/api!7, at "*) ;; *) fail "did not say the worktree took the rebase: $MERGES_OUT" ;; esac
  [ "$(sed -n '8p;10p' "$wt/f.txt" | tr '\n' ' ')" = 'eight ten ' ] || fail "the worktree's f.txt lacks main's line or the card's: $(cat "$wt/f.txt")"
  commit_in "$wt" after.txt
  out=$(git -C "$wt" push -q 2>&1) || fail "a plain git push from the worktree failed: $out"
  # GitLab's rebase, made on origin, that the worktree has not taken yet,
  # and a commit the agent made since on the head it had.
  merges_reset
  glab_reset
  main_moves api two
  head=$(git -C "$wt" rev-parse HEAD)
  elsewhere_rebase api feat/abc-1-x
  rebased=$(origin_at api feat/abc-1-x)
  mkdir -p "$HOME/.config/ocnus/merges/demo"
  printf 'made %s api %s\n' "$GL_API" "$head" > "$HOME/.config/ocnus/merges/demo/ABC-1.update"
  commit_in "$wt" mine.txt
  glab_answers acme_sub_api "$(gl_behind_answer feat/abc-1-x "$GL_API" CI_MUST_PASS)"
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "the next pass exited $MERGES_CODE: $MERGES_OUT"
  [ "$(git -C "$wt" rev-parse HEAD^)" = "$rebased" ] || fail "the agent's commit is not on top of GitLab's rebase: $MERGES_OUT"
  [ "$(git -C "$wt" log -1 --format=%s)" = 'add mine.txt' ] || fail "the agent's commit is not the newest"
  [ -z "$(glab_rebases)" ] || fail "asked GitLab to rebase it again: $(glab_rebases)"
  out=$(git -C "$wt" push -q 2>&1) || fail "a plain git push after the take failed: $out"
  # A branch rewritten on origin that lacks the worktree's commit, mine.txt,
  # is not taken: the worktree stays as it was, saying why.
  merges_reset
  glab_reset
  head=$(git -C "$wt" rev-parse HEAD)
  git -C "$wt" push -q -f origin "$head~1:refs/heads/feat/abc-1-x" 2>/dev/null || fail "could not rewrite ABC-1's branch on origin"
  git -C "$TMP/elsewhere" fetch -q origin feat/abc-1-x && git -C "$TMP/elsewhere" checkout -q -B lost FETCH_HEAD &&
    commit_in "$TMP/elsewhere" other.txt && git -C "$TMP/elsewhere" push -q -f origin lost:feat/abc-1-x 2>/dev/null ||
    fail "could not rewrite ABC-1's branch without mine.txt"
  printf 'made %s api %s\n' "$GL_API" "$head" > "$HOME/.config/ocnus/merges/demo/ABC-1.update"
  glab_answers acme_sub_api "$(gl_behind_answer feat/abc-1-x "$GL_API" CI_MUST_PASS)"
  merges --once
  [ "$(git -C "$wt" rev-parse HEAD)" = "$head" ] || fail "took a rewritten branch that lacks the worktree's commit: $MERGES_OUT"
  case $MERGES_OUT in *"could not take GitLab's rebase of acme/sub/api!7 into the worktree $wt, as it lacks a change of the worktree's own commits"*) ;; *) fail "did not say why it left the worktree: $MERGES_OUT" ;; esac
}

# Only what GitLab blocks until it is rebased is rebased: a branch behind
# main on origin whose merge request GitLab calls MERGEABLE or CI_MUST_PASS,
# as in a project that merges by a merge commit, gets no call, and nor does
# one GitLab calls NEED_REBASE that goes into another branch than the
# default branch, as a stacked slice's does, which the stack pass brings up
# to date.
case_task_merges_rebases_only_what_gitlab_blocks() {
  gitlab_behind_demo
  local state head answer
  head=$(origin_at api feat/abc-1-x)
  for state in MERGEABLE CI_MUST_PASS below; do
    merges_reset
    glab_reset
    if [ "$state" = below ]; then
      answer=$(mr_into feat/abc-0-w "$(gl_behind_answer feat/abc-1-x "$GL_API" NEED_REBASE)" "$head")
    else
      answer=$(gl_behind_answer feat/abc-1-x "$GL_API" "$state")
    fi
    glab_answers acme_sub_api "$answer"
    merges --once
    [ "$MERGES_CODE" = 0 ] || fail "$state: exited $MERGES_CODE: $MERGES_OUT"
    [ -z "$(glab_rebases)" ] || fail "$state: asked GitLab to rebase it: $(glab_rebases)"
    [ "$(origin_at api feat/abc-1-x)" = "$head" ] || fail "$state: changed the branch on origin"
  done
}

# GitLab refuses the rebase, as for a token that may not push to the branch,
# or takes it and fails it, with its merge_error, as for one that conflicts:
# either way the branch on origin and the worktree stay as they were, and
# `task log` shows the merge request behind its default branch with GitLab's
# words. The next pass asks GitLab nothing more while nothing has moved.
case_task_merges_says_why_gitlab_could_not_rebase() {
  gitlab_behind_demo
  local wt=$T/abc-1-x/api head out d=$TMP/elsewhere
  head=$(git -C "$wt" rev-parse HEAD)
  glab_answers acme_sub_api "$(gl_behind_answer feat/abc-1-x "$GL_API" NEED_REBASE)"
  glab_rebase_refused acme_sub_api 'You are not allowed to push into this branch'
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "refused: exited $MERGES_CODE: $MERGES_OUT"
  [ "$(glab_rebases | grep -c '')" = 1 ] || fail "refused: did not ask GitLab once: $(glab_rebases)"
  [ "$(origin_at api feat/abc-1-x)" = "$head" ] && [ "$(git -C "$wt" rev-parse HEAD)" = "$head" ] ||
    fail "refused: changed the branch though GitLab refused"
  abc1_saw "behind $GL_API You are not allowed to push into this branch (HTTP 403)" 'refused'
  out=$("$E" task log demo 2>&1)
  grep -Eq '^ABC-1 +acme/sub/api!7 behind its default branch, not brought up to date: You are not allowed to push into this branch \(HTTP 403\) +for ' <<<"$out" ||
    fail "refused: task log does not say why it was not rebased: $out"
  glab_reset_calls
  merges --once
  [ -z "$(glab_rebases)" ] || fail "refused: asked GitLab again while nothing had moved: $(glab_rebases)"
  # A rebase that conflicts: main changes the file ABC-1's commit adds.
  rm -f "$HOME/.config/ocnus/merges/demo/ABC-1.update" "$TMP/glab/acme_sub_api/rebase.err"
  rm -rf "$d"
  git clone -q "$HOME/Dev/api.origin.git" "$d"
  echo theirs > "$d/orders.csv"
  git -C "$d" add orders.csv
  git -C "$d" -c user.name=t -c user.email=t@t commit -q -m 'add orders.csv elsewhere'
  git -C "$d" push -q origin main 2>/dev/null || fail "could not land orders.csv on main"
  glab_reset_calls
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "conflict: exited $MERGES_CODE: $MERGES_OUT"
  [ "$(glab_rebases | grep -c '')" = 1 ] || fail "conflict: did not ask GitLab once: $(glab_rebases)"
  [ "$(origin_at api feat/abc-1-x)" = "$head" ] && [ "$(git -C "$wt" rev-parse HEAD)" = "$head" ] ||
    fail "conflict: changed the branch though GitLab's rebase failed"
  [ -z "$(git -C "$wt" status --porcelain)" ] || fail "conflict: left the worktree changed: $(git -C "$wt" status --porcelain)"
  abc1_saw "behind $GL_API GitLab could not rebase it: Rebase failed: Rebase locally, resolve all conflicts, then push the branch." 'conflict'
  out=$("$E" task log demo 2>&1)
  grep -Eq '^ABC-1 +acme/sub/api!7 behind its default branch, not brought up to date: GitLab could not rebase it: Rebase failed' <<<"$out" ||
    fail "conflict: task log does not say why it was not rebased: $out"
  [ -z "$(sends)" ] || fail "woke an agent: $(sends)"
}

# --- tasks: the merge question waits for the checks after an update ----------

# ABC-1's latest row asks the human to merge its pull request $1 on the forge
# $2, as ocnus's watch asks it once every check has passed (merges_ask), with
# the summary of the pr step's wait for the checks, ABC1_CHECKING.
#   abc1_asks_merge <URL> <GitHub|GitLab>
abc1_asks_merge() {
  store_q "update handoffs set summary = '$ABC1_CHECKING',
      question = 'Merge $1. ocnus''s watch sees the merge on $2 and records it; tell me here if you want a change instead.',
      options = 'merged | a change you want made | stop here'
    where card = 'ABC-1' and step = 'pr' and status = 'needs-human';" >/dev/null
}
# One pass of the watch with ABC-1's pull request on api, on the forge $1,
# as the forge says of it $2: behind its default branch, its checks passed
# on the head it had; bare, behind it on GitHub with no check on that head;
# running, its checks running on the commit $3, as while
# they run again on an update; or passed, every check passed on $3, ready to
# merge.
#   recheck_pass <github|gitlab> <behind|bare|running|passed> [<head commit>]
recheck_pass() {
  local forge=$1 how=$2 head=${3:-}
  if [ "$forge" = gitlab ]; then
    glab_reset
    case $how in
      behind) glab_answers acme_sub_api "$(gl_behind_answer feat/abc-1-x "$GL_API" NEED_REBASE)" ;;
      running) glab_answers acme_sub_api "$(mr_jobs "$(mr_merge_status "$(mr_on feat/abc-1-x \
        "$(mr_answer opened "$GL_API" 600 false RUNNING)")" CI_MUST_PASS)" "$head" '11:shard 1:RUNNING')" ;;
      passed) glab_answers acme_sub_api "$(mr_jobs "$(mr_merge_status "$(mr_on feat/abc-1-x \
        "$(mr_answer opened "$GL_API" 600 false SUCCESS)")" MERGEABLE)" "$head" 11:lint:SUCCESS)" ;;
    esac
  else
    gh_reset
    case $how in
      behind) gh_answers api "$(pr_with_checks "$(behind_answer feat/abc-1-x "$API_PR" BEHIND)" - \
        "$(check_run lint COMPLETED SUCCESS 300 11 api)")" ;;
      bare) gh_answers api "$(pr_merge_state "$(pr_on feat/abc-1-x "$(pr_answer OPEN "$API_PR" 600 '' none)")" BEHIND)" ;;
      running) gh_answers api "$(pr_with_checks "$(pr_merge_state "$(pr_on feat/abc-1-x \
        "$(pr_answer OPEN "$API_PR" 600 '' PENDING)")" BLOCKED)" "$head" "$(check_run 'shard 1' IN_PROGRESS - 300 11 api)")" ;;
      passed) gh_answers api "$(pr_with_checks "$(pr_merge_state "$(pr_on feat/abc-1-x \
        "$(pr_answer OPEN "$API_PR" 600 '' SUCCESS)")" CLEAN)" "$head" "$(check_run lint COMPLETED SUCCESS 300 11 api)")" ;;
    esac
  fi
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "on $forge, $how: exited $MERGES_CODE: $MERGES_OUT"
}

# Once ocnus's watch has the forge bring a pull request up to date, the
# forge runs its checks again on the new commit and will not merge it till
# they pass, so the merge question the card waits on is withdrawn: the pass
# records pr checking, with the question's summary and, in its flags, which
# pull request was brought up to date and the commit its checks run on. A
# pass while they run records nothing more, and once they have passed the
# watch asks the human to merge again, with the same summary, on GitHub and
# on GitLab. An answer the human records while the forge is being asked
# keeps the card's question from being withdrawn. Before this change the
# question stood while the forge would refuse the merge.
case_task_merges_waits_for_the_check_after_an_update() {
  behind_demo
  local forge url name want asked new before row
  asked=$(store_q "select max(id) from handoffs where card = 'ABC-1'")
  # The human answers while GitHub is asked to update it: the answer stands.
  abc1_asks_merge "$API_PR" GitHub
  stand_in "$TMP/gh-real" < "$TMP/bin/gh"
  stand_in "$TMP/bin/gh" <<EOF
#!/bin/bash
case " \$* " in
  *'/update-branch '*)
    sqlite3 -init /dev/null -batch "\$HOME/.config/ocnus/ocnus.db" "insert into handoffs (at, space, card, step, status, answer)
      values (strftime('%Y-%m-%dT%H:%M:%SZ', 'now'), 'demo', 'ABC-1', 'pr', 'answered', 'a change you want made');" ;;
esac
exec "$TMP/gh-real" "\$@"
EOF
  recheck_pass github behind
  holds_main api feat/abc-1-x || fail "answered: the branch was not brought up to date: $MERGES_OUT"
  [ "$(abc1_rows | tail -n 2 | tr '\n' '|')" = 'pr needs-human |pr answered |' ] ||
    fail "answered: recorded a wait after the human's answer: $(abc1_rows) $MERGES_OUT"
  stand_in "$TMP/bin/gh" < "$TMP/gh-real"
  for forge in github gitlab; do
    url=$API_PR name=acme/api#7 want=GitHub
    if [ "$forge" = gitlab ]; then
      gitlab_repos api
      url=$GL_API name=acme/sub/api!7 want=GitLab
    fi
    main_moves api "$forge"
    store_q "delete from handoffs where card = 'ABC-1' and id > $asked;" >/dev/null
    recheck_pass "$forge" behind
    new=$(origin_at api feat/abc-1-x)
    holds_main api feat/abc-1-x || fail "on $forge, the branch was not brought up to date: $MERGES_OUT"
    [ "$(abc1_rows | tail -n 2 | tr '\n' '|')" = 'pr needs-human |pr checking |' ] ||
      fail "on $forge, did not withdraw the merge question: $(abc1_rows) $MERGES_OUT"
    row=$(store_q "select summary || '|' || coalesce(question, '-') || '|' || coalesce(options, '-') || '|' || flags
      from handoffs where card = 'ABC-1' order by id desc limit 1")
    [ "$row" = "$ABC1_CHECKING|-|-|ocnus's watch brought $name up to date with main; its checks run again on ${new:0:12}." ] ||
      fail "on $forge, the wait for the checks is not as it should be: $row"
    [ -z "$(sends)" ] || fail "on $forge, woke the agent: $(sends)"
    before=$(abc1_rows)
    recheck_pass "$forge" running "$new"
    nothing_recorded "on $forge, the checks running on the update" "$before"
    recheck_pass "$forge" passed "$new"
    [ "$(abc1_rows | tail -n 2 | tr '\n' '|')" = 'pr checking |pr needs-human |' ] ||
      fail "on $forge, did not ask for the merge again once the checks passed: $(abc1_rows) $MERGES_OUT"
    row=$(store_q "select summary || '|' || question || '|' || options from handoffs where card = 'ABC-1' order by id desc limit 1")
    [ "$row" = "$ABC1_CHECKING|Merge $url. ocnus's watch sees the merge on $want and records it; tell me here if you want a change instead.|merged | a change you want made | stop here" ] ||
      fail "on $forge, the merge question asked again is not sdlc-pr's: $row"
  done
}

# A pass that brings a pull request up to date records nothing for a card
# whose question does not wait on checks: one already waiting on its checks,
# pr checking, gets no second wait, and one whose pull request had no check
# on its newest commit, as in a repo whose pull requests run no checks,
# keeps the merge question its agent asked, which the forge would take at
# once, with no check to wait for. Withdrawn, the watch would wake the agent
# to ask it again once no check had run on the update for 3 minutes.
case_task_merges_adds_no_wait_but_to_a_question_on_checks() {
  behind_demo
  local how asked
  asked=$(store_q "select max(id) from handoffs where card = 'ABC-1'")
  for how in bare checking; do
    main_moves api "$how"
    store_q "delete from handoffs where card = 'ABC-1' and id > $asked;" >/dev/null
    if [ "$how" = checking ]; then
      abc1_checking
      recheck_pass github behind
    else
      abc1_asks_merge "$API_PR" GitHub
      recheck_pass github bare
    fi
    holds_main api feat/abc-1-x || fail "$how: the branch was not brought up to date: $MERGES_OUT"
    [ "$(abc1_rows | tail -n 1)" = "$([ "$how" = checking ] && echo 'pr checking ' || echo 'pr needs-human ')" ] ||
      fail "$how: recorded a wait: $(abc1_rows) $MERGES_OUT"
  done
}

# --- tasks: ocnus's watch on a GitLab of your own -----------------------------

GL_OWN_API=https://gitlab.example.com/team/sub/api/-/merge_requests/7
GL_OWN_WEB=https://gitlab.example.com/team/sub/web/-/merge_requests/8

# With the forge on GitLab, a card in a repo whose origin is on a GitLab of
# your own, over SSH, as git@gitlab.example.com:team/sub/api.git, goes from
# open to merged as on gitlab.com. Each call goes to that host, with
# --hostname gitlab.example.com, asking about the project by its full path,
# and the pass that sees its merge request merged records the merge, as
# merged on GitLab, seen by ocnus's watch, and finishes the task.
case_task_merges_records_a_merge_on_a_gitlab_of_your_own() {
  gitlab_demo api
  herdr_as stopped
  on_gitlab "$HOME/Dev/api" git@gitlab.example.com:team/sub/api.git
  local before
  before=$(abc1_rows)
  glab_reset
  glab_answers gitlab.example.com_team_sub_api \
    "$(mr_answer opened "$GL_OWN_API" 600 false SUCCESS)" "$(mr_answer merged "$GL_OWN_API" 600)"
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "with it opened, exited $MERGES_CODE: $MERGES_OUT"
  abc1_saw ready 'opened, its pipeline passed'
  nothing_recorded 'opened' "$before"
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "with it merged, exited $MERGES_CODE: $MERGES_OUT"
  merge_recorded_once 'merged on a GitLab of your own'
  [ "$(store_q "select answer from handoffs where card = 'ABC-1' and status = 'answered'")" = \
    "merged on GitLab, seen by ocnus's watch" ] || fail "recorded another answer: $(store_q 'select * from handoffs')"
  [ "$(store_q "select summary from handoffs where card = 'ABC-1' and next = 'merged'")" = \
    "Merged on GitLab: $GL_OWN_API. Recorded by ocnus's watch." ] ||
    fail "the merge does not name the merge request on its host: $(store_q "select summary from handoffs where next = 'merged'")"
  task_finished 'merged on a GitLab of your own'
  [ "$(glab_calls)" = '--hostname gitlab.example.com graphql team/sub/api:feat/abc-1-x
--hostname gitlab.example.com graphql team/sub/api:feat/abc-1-x' ] ||
    fail "did not ask the GitLab of the repo's origin alone: $(glab_calls)"
}

# With the forge on GitLab, a card in a repo whose origin is on a GitLab of
# your own served over plain http, http://gitlab.internal/team/api.git, is
# asked about at that host, and its merge request's http:// link is read as
# GitLab gives it: task log names one in conflict by its short name.
case_task_merges_reads_a_gitlab_served_over_http() {
  gitlab_demo api
  herdr_as stopped
  on_gitlab "$HOME/Dev/api" http://gitlab.internal/team/api.git
  local out url=http://gitlab.internal/team/api/-/merge_requests/7
  glab_reset
  glab_http_at gitlab.internal
  glab_answers gitlab.internal_team_api "$(mr_answer opened "$url" 600 true SUCCESS)"
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "exited $MERGES_CODE: $MERGES_OUT"
  abc1_saw "conflict $url" 'in conflict, on a GitLab served over http'
  [ "$(glab_calls)" = '--hostname gitlab.internal graphql team/api:feat/abc-1-x' ] ||
    fail "did not ask the host of the http:// origin: $(glab_calls)"
  out=$("$E" task log demo 2>&1)
  grep -Eq '^ABC-1 +team/api!7 in conflict, no agent running +for ' <<<"$out" ||
    fail "task log does not name the merge request in conflict by its short name: $out"
}

# With the forge on GitLab, worktrees on gitlab.com and on a GitLab of your
# own are asked in a call for each host: gitlab.com's as it always was, and
# the other's with --hostname. With that host refusing glab's token, its
# lines alone fail, naming the host and the command that signs glab in to
# it, glab auth login --hostname <host>, and so does the pass, and what it
# leaves for status: a card on gitlab.com in the same pass is seen as GitLab
# has it. Nothing is recorded.
case_task_merges_asks_each_gitlab_in_calls_of_its_own() {
  gitlab_demo api web
  herdr_as stopped
  on_gitlab "$HOME/Dev/web" https://gitlab.example.com/team/sub/web.git
  card_waits_in demo ABC-2 abc-2-y api
  local before answer
  before=$(abc1_rows)
  answer=$(mr_on feat/abc-1-x "$(mr_answer opened "$GL_API" 600 false SUCCESS)" |
    jq -c --argjson c "$(mr_on feat/abc-2-y "$(mr_answer opened https://gitlab.com/acme/sub/api/-/merge_requests/9 600)")" '. + $c')
  glab_reset
  glab_answers acme_sub_api "$answer"
  glab_answers gitlab.example.com_team_sub_web "$(mr_answer opened "$GL_OWN_WEB" 600 false SUCCESS)"
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "with both hosts answering, exited $MERGES_CODE: $MERGES_OUT"
  [ "$(glab_calls)" = 'graphql acme/sub/api:feat/abc-1-x acme/sub/api:feat/abc-2-y
--hostname gitlab.example.com graphql team/sub/web:feat/abc-1-x' ] ||
    fail "did not ask each host in a call of its own: $(glab_calls)"
  abc1_saw ready 'ABC-1, on both hosts'
  card_saw demo ABC-2 'checking https://gitlab.com/acme/sub/api/-/merge_requests/9' 'ABC-2, on gitlab.com'
  no_gh_left 'both hosts answered'

  merges_reset
  glab_reset
  glab_answers acme_sub_api "$answer"
  glab_answers gitlab.example.com_team_sub_web "$(mr_answer merged "$GL_OWN_WEB" 600)"
  glab_signed_out gitlab.example.com
  merges --once
  abc1_saw "failed web: GitLab at gitlab.example.com refused glab's sign-in: Invalid token. Sign glab in with: glab auth login --hostname gitlab.example.com" \
    'that host signed out'
  card_saw demo ABC-2 'checking https://gitlab.com/acme/sub/api/-/merge_requests/9' 'ABC-2, on gitlab.com, beside a host signed out'
  gh_left sign-in "GitLab at gitlab.example.com refused glab's sign-in: Invalid token" 'that host signed out'
  [ "$(sed -n 2p "$HOME/.config/ocnus/merges/.gh")" = 'glab auth login --hostname gitlab.example.com' ] ||
    fail "did not leave status the command that signs glab in to that host: $(cat "$HOME/.config/ocnus/merges/.gh")"
  case $MERGES_OUT in
    *"ocnus: glab needs signing in: GitLab at gitlab.example.com refused glab's sign-in: Invalid token, so the merge requests there cannot be seen. Sign in with: glab auth login --hostname gitlab.example.com"*) ;;
    *) fail "the pass did not say to sign glab in to that host: $MERGES_OUT" ;;
  esac
  nothing_recorded 'that host signed out' "$before"
}

# With the forge on GitLab, a GitLab of your own older than ocnus needs
# answers the watch's query with an error for a field its schema does not
# have. The pass then asks the host its version, once, and fails each line
# of that call, naming the version and the one ocnus needs, whatever it says
# of the merge requests: none is marked merged or closed, even one merged
# there, and the merge requests the last pass saw, for task asks, are kept.
# A GitLab new enough that fails so all the same keeps GitLab's words. An
# SSH origin's port is not the host's: both repos are asked in one call.
case_task_merges_names_the_version_a_gitlab_of_your_own_needs() {
  gitlab_demo api web
  herdr_as stopped
  on_gitlab "$HOME/Dev/api" git@gitlab.example.com:team/sub/api.git
  on_gitlab "$HOME/Dev/web" ssh://git@GitLab.Example.com:2222/team/sub/web.git
  local before pulls f=$HOME/.config/ocnus/merges/demo/ABC-1.pulls
  before=$(abc1_rows)
  glab_reset
  glab_answers gitlab.example.com_team_sub_api "$(mr_answer opened "$GL_OWN_API" 600)"
  glab_answers gitlab.example.com_team_sub_web "$(mr_answer opened "$GL_OWN_WEB" 600)"
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "with both opened, exited $MERGES_CODE: $MERGES_OUT"
  abc1_saw "checking $GL_OWN_API $GL_OWN_WEB" 'both opened, on a GitLab new enough'
  [ "$(glab_calls)" = '--hostname gitlab.example.com graphql team/sub/api:feat/abc-1-x team/sub/web:feat/abc-1-x' ] ||
    fail "did not ask both repos in one call to their host, and nothing else: $(glab_calls)"
  pulls=$(cat "$f" 2>/dev/null) || fail "left no merge requests for task asks"

  merges_reset
  glab_reset
  glab_answers gitlab.example.com_team_sub_api "$(mr_answer merged "$GL_OWN_API" 600)"
  glab_answers gitlab.example.com_team_sub_web "$(mr_answer closed "$GL_OWN_WEB" 600)"
  glab_old_at gitlab.example.com
  glab_version_at gitlab.example.com 13.12.0
  merges --once
  abc1_saw 'failed api: GitLab at gitlab.example.com is 13.12.0; ocnus needs 15.6 or later' 'a GitLab too old'
  [ "$(glab_calls)" = '--hostname gitlab.example.com graphql team/sub/api:feat/abc-1-x team/sub/web:feat/abc-1-x
--hostname gitlab.example.com api version' ] || fail "did not ask the host's version once: $(glab_calls)"
  [ "$(cat "$f" 2>/dev/null)" = "$pulls" ] || fail "changed the merge requests the last pass saw: $(cat "$f" 2>/dev/null)"
  gh_left failed 'GitLab at gitlab.example.com is 13.12.0; ocnus needs 15.6 or later' 'a GitLab too old'
  nothing_recorded 'a GitLab too old' "$before"

  merges_reset
  glab_reset
  glab_old_at gitlab.example.com
  glab_version_at gitlab.example.com 16.11.2-ee
  merges --once
  abc1_saw "failed api: Field 'mergeStatusEnum' doesn't exist on type 'MergeRequest'" 'a GitLab new enough, failing all the same'
  nothing_recorded 'a GitLab new enough, failing all the same' "$before"
}

# The forge is not switched while a card waits on its merge: ocnus's watch
# would ask the other forge about its pull requests. forge gitlab is
# refused, naming the card, and the settings file is left as it was. Once
# the merge is recorded, it switches.
case_forge_is_kept_while_a_card_waits_on_its_merge() {
  merges_demo api web
  herdr_as stopped
  local before out f=$HOME/.config/ocnus/settings.json
  before=$(cksum < "$f" 2>/dev/null || echo none)
  out=$("$E" forge gitlab 2>&1) && fail "forge gitlab exited zero with a card waiting on its merge: $out"
  case $out in
    *"the forge is still GitHub, since these cards' pull requests are on GitHub"*"  ABC-1 in 'demo' waits on its merge"*"Switch once each has merged or been closed, and no stack is open."*) ;;
    *) fail "forge gitlab did not name the card that waits on its merge: $out" ;;
  esac
  [ "$(cksum < "$f" 2>/dev/null || echo none)" = "$before" ] || fail "forge gitlab changed the file: $(cat "$f")"
  both_merged
  merges --once
  merge_recorded_once 'the merge before the switch'
  out=$("$E" forge gitlab 2>&1) || fail "forge gitlab exited non-zero once the merge was recorded: $out"
  [ "$(jq -r .forge "$f")" = gitlab ] || fail "the file does not hold the forge: $(cat "$f")"
}

# The merge that ocnus's watch records ends the card's run, so the
# attachment it writes then holds the card for no machine, and the card's
# Machine label comes off, alone.
case_task_merges_takes_the_machine_label_off_at_the_merge() {
  merges_demo api web
  # No canned answers: the stand-in answers from the attachments and labels
  # it keeps.
  rm -rf "$TMP/linear"
  machine_named mac-a
  export LINEAR_API_KEY=$KEY
  stub_linear_holder
  card_labels ABC-1 '[{"id":"type-feat","name":"feat","parent":{"name":"Type"}},{"id":"machine-mac-a","name":"mac-a","parent":{"name":"Machine"}}]'
  both_merged
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "the pass exited $MERGES_CODE: $MERGES_OUT"
  [ "$(abc1_rows | grep -c '^pr done merged$')" = 1 ] || fail "did not record the merge: $(abc1_rows) $MERGES_OUT"
  [ -z "$(machine_label ABC-1)" ] || fail "did not take the Machine label off at the merge: $(label_changes)"
  [ "$(label_changes)" = '{"id":"uuid-ABC-1","input":{"removedLabelIds":["machine-mac-a"]}}' ] ||
    fail "did not take mac-a's label off alone: $(label_changes)"
}

# --- tasks: `task merged`, a merge the watch did not see ---------------------

# Run `task merged demo` for the card $1, in the terminal $2, t9 when left
# out, none of the task's, leaving what it said in MERGES_OUT and its exit
# code in MERGES_CODE, as merges leaves them.
merged_run() {
  MERGES_CODE=0
  MERGES_OUT=$(HC_TERMINAL_ID=${2:-t9} "$E" task merged demo "$1" 2>&1) || MERGES_CODE=$?
}

# Both of ABC-1's pull requests have merged, but the watch left the card
# alone, since mac-b holds it in Linear, as LAB-645 was left. `task merged`
# records the merge as the watch would have, whichever machine Linear says
# holds it: the human's answer, timed as the wait it ends, then pr done with
# merged next, naming each pull request, then the move to Done, and it
# finishes the task, so that task log shows the card merged. Before this
# change nothing recorded such a merge: the card stayed waiting in task log
# and In Review in Linear, and kept its task.
case_task_merged_records_a_merge_the_watch_did_not_see() {
  merges_demo api web
  herdr_as stopped
  held_by_b ABC-1
  # merges_demo's answers, a call later: the merge first asks who holds
  # ABC-1 (holder_sync), and leaves mac-b's attachment as it is.
  mv "$TMP/linear/3.json" "$TMP/linear/4.json"
  mv "$TMP/linear/2.json" "$TMP/linear/3.json"
  mv "$TMP/linear/1.json" "$TMP/linear/2.json"
  both_merged
  merged_run abc-1
  [ "$MERGES_CODE" = 0 ] || fail "task merged exited $MERGES_CODE: $MERGES_OUT"
  merge_recorded_once 'task merged'
  [ "$(abc1_rows | tail -n 3 | tr '\n' ' ')" = 'pr needs-human  pr answered  pr done merged ' ] ||
    fail "did not record the answer, then the merge: $(abc1_rows)"
  [ "$(store_q "select answer from handoffs where card = 'ABC-1' and status = 'answered'")" = \
    'merged on GitHub, recorded with ocnus task merged' ] ||
    fail "recorded another answer: $(store_q "select answer from handoffs where card = 'ABC-1'")"
  [ "$(store_q "select summary from handoffs where card = 'ABC-1' and next = 'merged'")" = \
    "Merged on GitHub: $API_PR, $WEB_PR. Recorded with ocnus task merged." ] ||
    fail "the merge's summary is not as the command records it: $(store_q "select summary from handoffs where next = 'merged'")"
  task_finished 'task merged'
}

# `task merged` refuses a card whose pull requests have not all merged,
# naming each one that has not, or why it found none: api's open, closed
# without merging or in conflict, no pull request on either branch, and
# GitHub answering with an error. It refuses too, with both merged, when it
# runs in a terminal of the card's tab, with the agent idle there, which it
# would read as the card's agent and end with the task; on a machine
# with no store, which it leaves with none, so that task log still says no
# hand-off is recorded, rather than failing on an empty file; and while
# Linear's rate limit holds, which would hold back the move to Done and the
# card's attachment, saying when it resets (LAB-666). Each exits
# non-zero, records nothing, asks Linear to change nothing and leaves the
# task whole.
case_task_merged_refuses_a_card_not_all_merged() {
  merges_demo api web
  herdr_as stopped
  local before row api says term db=$HOME/.config/ocnus/ocnus.db out
  before=$(abc1_rows)
  for row in open closed conflict none error own-tab no-store limited; do
    merges_reset
    rm -f "$TMP/hc-ls.json" "$TMP"/hc-get-t1.json "$HOME/.config/ocnus/linear/limited"
    herdr_tabs 1:t5
    term=t9
    gh_answers web "$(pr_answer MERGED "$WEB_PR" 600)"
    case $row in
      open) api=$(pr_answer OPEN "$API_PR" 600) says="$API_PR is open" ;;
      closed) api=$(pr_answer CLOSED "$API_PR" 600) says="$API_PR was closed without merging" ;;
      conflict) api=$(pr_answer OPEN "$API_PR" 600 CONFLICTING) says="$API_PR is in conflict with its default branch" ;;
      none) api='[]' says="no pull request on any of ABC-1's branches"; gh_answers web '[]' ;;
      error) api='' says='could not ask GitHub'; gh_fails_at api 1 ;;
      own-tab)
        api=$(pr_answer MERGED "$API_PR" 600) says="this runs in the tab of ABC-1's task, abc-1-x, in t1"
        core_terminals abc-1-x:t1; hc_term t1 idle; herdr_tabs abc-1-x:t1; term=t1 ;;
      no-store) api=$(pr_answer MERGED "$API_PR" 600) says="ABC-1 has no hand-offs in 'demo'"; mv "$db" "$db.kept" ;;
      limited)
        api=$(pr_answer MERGED "$API_PR" 600) says="Linear's rate limit was reached, and it resets at "
        linear_limited $(( $(date +%s) + 600 )) ;;
    esac
    [ -z "$api" ] || gh_answers api "$api"
    merged_run ABC-1 "$term"
    [ "$MERGES_CODE" != 0 ] || fail "$row: task merged exited 0: $MERGES_OUT"
    case $MERGES_OUT in
      *"$says"*'Nothing was recorded or removed.'*) ;;
      *) fail "$row: did not say '$says', and that nothing was recorded or removed: $MERGES_OUT" ;;
    esac
    if [ "$row" = no-store ]; then
      [ ! -e "$db" ] || fail "no-store: left a store behind: $(ls -l "$db")"
      out=$("$E" task log demo 2>&1) || fail "no-store: task log failed after it: $out"
      [ "$out" = "No hand-offs recorded in 'demo'." ] || fail "no-store: task log says: $out"
      mv "$db.kept" "$db"
    fi
    nothing_recorded "$row" "$before"
    task_whole "$row"
  done
}

# --- tasks: ocnus's watch makes the moves Linear refused ---------------------

# The moves Linear refused for its rate limit are made by ocnus's watch,
# with no human running anything and no card waiting on its merge: `task
# merges --once`, a process of its own, as after a restart, makes each move
# once the limit has reset, in the order they were kept, ABC-1's start's,
# then its merge's, and marks each made, though the start's move is a change
# of the card's status after the merge's was kept. The start's move is kept
# for the start's row, which `task start` records after its move. A wake
# starts the watch while a move is kept, and the watch runs on while one is,
# sleeping only until the next is due when that comes sooner than its
# minute, as case_task_merges_spaces_the_retries has it do for a retry.
# Before this change, nothing made a move Linear had refused.
case_task_merges_makes_the_kept_moves_in_order() {
  task_demo api
  stub_gh
  stub_sleep
  local out start merge
  linear_limited $(( $(date +%s) + 600 ))
  out=$("$E" task start demo ABC-1 --type feat --title X 2>&1) || fail "task start exited non-zero: $out"
  out=$(printf 'step: pr\nstatus: done\nnext: merged\nsummary: Merged.\n' | "$E" task handoff demo ABC-1 2>&1) ||
    fail "task handoff exited non-zero: $out"
  start=$(store_q "select id from handoffs where card = 'ABC-1' and step = 'start'")
  merge=$(store_q "select id from handoffs where card = 'ABC-1' and next = 'merged'")
  [ "$(kept_rows | cut -d '|' -f 2-5,9)" = "ABC-1|$start|move|started|kept
ABC-1|$merge|move|merged|kept" ] || fail "did not keep the start's move, then the merge's, each for its row: $(kept_rows)"
  hc_forget
  out=$("$E" task merges --wake 2>&1) || fail "the wake exited non-zero: $out"
  [ "$(merges_runs | grep -c '')" = 1 ] || fail "a move kept did not start the watch: $(merges_runs)"

  # The reset has come, 700 seconds after the moves were kept, and with it
  # the time each is due. The merge's move is asked for the card's history
  # once the start's move is made, so the history holds that change, stamped
  # in the second the pass begins, as Linear's would: it is ocnus's own, and
  # drops nothing.
  rm -f "$TMP/curl-calls.log"
  linear_limited $(( $(date +%s) - 1 ))
  store_q "update linear_writes set due = due - 700, at = strftime('%Y-%m-%dT%H:%M:%SZ', at, '-700 seconds');" >/dev/null
  linear_answers "$(history_answer ABC-1)" "$(move_answer ABC-1 Todo)" "$(moved_answer 'In Progress')" \
    "$(history_answer ABC-1 "$(date +%s)" s-progress)" "$(move_answer ABC-1 'In Progress')" "$(moved_answer Done)"
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "the pass exited $MERGES_CODE: $MERGES_OUT"
  [ "$(changes_sent | grep -c '')" = 2 ] || fail "did not make both moves: $(changes_sent) $MERGES_OUT"
  case $(changes_sent | tr '\n' ' ') in
    *'"stateId":"s-progress"'*'"stateId":"s-done"'*) ;;
    *) fail "did not make the start's move, then the merge's: $(changes_sent)" ;;
  esac
  [ "$(kept_rows | cut -d '|' -f 9 | tr '\n' ' ')" = 'made made ' ] || fail "did not mark the moves made: $(kept_rows)"

  # A move due in 30 seconds: the watch sleeps no longer than that, and runs
  # on. One 5 minutes on: it sleeps its minute. None kept: it ends.
  store_q "update linear_writes set state = 'kept', due = strftime('%s', 'now') + 30 where id = 1;" >/dev/null
  stub_sleep_ends_at 1
  out=$(HC_TERMINAL_ID=t9 "$E" task merges 2>&1) || fail "the watch exited non-zero with a move to come: $out"
  case $(sleeps) in [1-9] | [12][0-9] | 30) ;; *) fail "slept '$(sleeps)', not until the move 30 seconds on" ;; esac
  store_q "update linear_writes set due = strftime('%s', 'now') + 300 where id = 1;" >/dev/null
  rm -f "$TMP/sleep-calls.log"
  out=$(HC_TERMINAL_ID=t9 "$E" task merges 2>&1) || fail "the watch exited non-zero with a move 5 minutes on: $out"
  [ "$(sleeps)" = 60 ] || fail "slept '$(sleeps)', not its minute, with the move minutes away"
  store_q "update linear_writes set state = 'made' where id = 1;" >/dev/null
  rm -f "$TMP/sleep-calls.log"
  out=$(HC_TERMINAL_ID=t9 "$E" task merges 2>&1) || fail "the watch exited non-zero with no move kept: $out"
  [ -z "$(sleeps)" ] || fail "slept '$(sleeps)' with no move kept"
}
