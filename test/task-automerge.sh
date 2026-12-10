# Tests for auto merge (cli/lib/automerge.sh): ocnus's watch on the merges
# merging a card's pull requests itself, in a space with auto merge on, once
# their checks pass, and what `task log` shows of it. Sourced by
# test/run.sh.

# What the task areas share: the space demo with ABC-1's task, the stand-ins
# for gh and Linear, and one pass of the watch.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/task.sh"

# --- the space, the pull requests and what a pass did -----------------------

# ABC-1's task on the repos named, waiting on its merge, as merges_demo
# makes it, its tab closed and the Herdr app closed, in the space demo with
# auto merge on.
automerge_demo() {
  merges_demo "$@"
  herdr_as stopped
  "$E" space automerge demo on >/dev/null || fail "could not turn auto merge on in demo"
}

# GitHub's answer for the pull request $2 of the repo $1, open, mergeable
# and with its checks passed, as the watch sees it ready to merge, with what
# GitHub says of merging it: its mergeStateStatus $3, CLEAN when left out,
# and the commit $4 at its head, head-of-PR_<repo>_<number> when left out.
#   ready_pr <repo> <URL> [<mergeStateStatus>] [<head commit>]
ready_pr() { pr_merge_state "$(pr_answer OPEN "$2" 600 MERGEABLE SUCCESS)" "${3:-CLEAN}" "${4:-}"; }

# The merges a pass asked of GitHub, a line each, as gh_merges gives them.
# Fail unless there are none. $1 says what the case is.
merged_none() { [ -z "$(gh_merges)" ] || fail "$1: merged: $(gh_merges) $MERGES_OUT"; }

# The card's .auto file, where the watch names each pull request it merged.
auto_of() { cat "$HOME/.config/ocnus/merges/demo/$1.auto" 2>/dev/null; }

# ABC-1's answer and merge, as the watch recorded them.
abc1_answer() { store_q "select answer from handoffs where card = 'ABC-1' and status = 'answered'"; }
abc1_summary() { store_q "select summary from handoffs where card = 'ABC-1' and next = 'merged'"; }

# Fail unless ABC-1's task is gone, as `task finish` removes it: its folder,
# and its worktree and branch in each repo. $1 says what the case is.
abc1_finished() {
  local r
  [ ! -e "$T/abc-1-x" ] || fail "$1: the task folder is still there: $(ls -A "$T/abc-1-x" 2>&1)"
  for r in $MERGES_REPOS; do
    ! has_branch "$HOME/Dev/$r" feat/abc-1-x || fail "$1: the branch is still there in $r"
  done
}

# Fail when a call asked GitHub or GitLab to turn on its own auto-merge, or
# to merge with a strategy, as a merge train. $1 says what the case is.
no_host_automerge() {
  ! grep -qiE 'automerge|auto_merge|strategy' "$TMP/gh-queries.log" 2>/dev/null ||
    fail "$1: a call to GitHub names auto-merge: $(grep -iE 'automerge|auto_merge|strategy' "$TMP/gh-queries.log")"
  ! grep -qE -- '--auto( |$)' "$TMP/gh-calls.log" 2>/dev/null ||
    fail "$1: gh was asked for --auto: $(grep -E -- '--auto( |$)' "$TMP/gh-calls.log")"
  ! grep -qiE 'automerge|auto_merge|strategy' "$TMP/glab-queries.log" 2>/dev/null ||
    fail "$1: a call to GitLab names auto-merge: $(grep -iE 'automerge|auto_merge|strategy' "$TMP/glab-queries.log")"
}

# --- merged once the checks pass --------------------------------------------

# In a space with auto merge on, a pass that sees both of ABC-1's pull
# requests open, mergeable and their checks passed asks GitHub once more what
# the merge of each needs, then merges each, by the method GitHub's merge
# button would use for the human in its repo and at the commit it saw, and
# names each in the card's .auto file. It records nothing: the next pass
# records the merge, as merged by ocnus, moves the card to Done and finishes
# the task. No call turns on GitHub's own auto-merge.
case_task_automerge_merges_once_checks_pass() {
  automerge_demo api web
  local before out
  before=$(abc1_rows)
  gh_answers api "$(ready_pr api "$API_PR" CLEAN aaa111)"
  gh_answers web "$(ready_pr web "$WEB_PR" UNSTABLE bbb222)"
  gh_method api SQUASH
  gh_method web MERGE
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "the pass that merges exited $MERGES_CODE: $MERGES_OUT"
  [ "$(gh_calls)" = "graphql acme/api:feat/abc-1-x acme/web:feat/abc-1-x
graphql mergeable acme/api:feat/abc-1-x acme/web:feat/abc-1-x
graphql merge PR_api_7 SQUASH aaa111
graphql merge PR_web_8 MERGE bbb222" ] ||
    fail "did not ask once, ask what each merge needs, then merge each by its method at its commit: $(gh_calls)"
  case $MERGES_OUT in
    *"merged   $API_PR by squash"*"merged   $WEB_PR with a merge commit"*"ABC-1 in 'demo': auto merge is on, and every pull request's checks passed, so ocnus merged them"*) ;;
    *) fail "the pass did not say what it merged: $MERGES_OUT" ;;
  esac
  [ "$(auto_of ABC-1)" = "$API_PR
$WEB_PR" ] || fail "the .auto file does not name each pull request merged: $(auto_of ABC-1)"
  nothing_recorded 'the pass that merges' "$before"
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "the pass that records exited $MERGES_CODE: $MERGES_OUT"
  merge_recorded_once 'merged by ocnus'
  [ "$(abc1_answer)" = 'merged by ocnus on GitHub once its checks passed' ] ||
    fail "did not record the answer as merged by ocnus: $(abc1_answer)"
  [ "$(abc1_summary)" = "Merged by ocnus on GitHub: $API_PR, $WEB_PR. Recorded by ocnus's watch." ] ||
    fail "the merge does not say ocnus merged each pull request: $(abc1_summary)"
  abc1_finished 'merged by ocnus'
  [ -z "$(auto_of ABC-1)" ] || fail "the .auto file is still there once the merge is recorded: $(auto_of ABC-1)"
  no_host_automerge 'merged by ocnus'
  out=$("$E" task log demo ABC-1 2>&1)
  grep -qF '    answer: merged by ocnus on GitHub once its checks passed' <<< "$out" ||
    fail "task log does not show the card as merged by ocnus: $out"
}

# With the forge on GitLab, the same pass asks GitLab what the merge of each
# merge request needs, then merges each with mergeRequestAccept at the
# commit it saw, squashing only where GitLab says to, and the next pass
# records the merge as merged by ocnus on GitLab. Nothing names a strategy
# or auto-merge, and GitHub is asked nothing.
case_task_automerge_merges_on_gitlab() {
  automerge_demo api web
  gitlab_repos api web
  local api=https://gitlab.com/acme/sub/api/-/merge_requests/7 web=https://gitlab.com/acme/sub/web/-/merge_requests/8
  glab_answers acme_sub_api "$(mr_merge_status "$(mr_answer opened "$api" 600 false SUCCESS)" MERGEABLE aaa111)"
  glab_answers acme_sub_web "$(mr_merge_status "$(mr_answer opened "$web" 600 false SUCCESS)" MERGEABLE bbb222 true)"
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "the pass that merges exited $MERGES_CODE: $MERGES_OUT"
  [ "$(glab_calls)" = "graphql acme/sub/api:feat/abc-1-x acme/sub/web:feat/abc-1-x
graphql mergeable acme/sub/api:feat/abc-1-x acme/sub/web:feat/abc-1-x
graphql accept acme/sub/api!7 aaa111 false
graphql accept acme/sub/web!8 bbb222 true" ] ||
    fail "did not ask once, ask what each merge needs, then merge each at its head: $(glab_calls)"
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "the pass that records exited $MERGES_CODE: $MERGES_OUT"
  merge_recorded_once 'merged by ocnus on GitLab'
  [ "$(abc1_answer)" = 'merged by ocnus on GitLab once its checks passed' ] ||
    fail "did not record the answer as merged by ocnus on GitLab: $(abc1_answer)"
  [ "$(abc1_summary)" = "Merged by ocnus on GitLab: $api, $web. Recorded by ocnus's watch." ] ||
    fail "the merge does not say ocnus merged each merge request: $(abc1_summary)"
  abc1_finished 'merged by ocnus on GitLab'
  no_host_automerge 'merged by ocnus on GitLab'
  [ "$(gh_count)" = 0 ] || fail "asked GitHub with the forge on GitLab: $(gh_calls)"
}

# --- waiting for the human --------------------------------------------------

# In a space with auto merge on, a card waits for the human, as with it off,
# while either pull request has no check on its newest commit, a check there
# pending or failed, or something GitHub would not merge it for as it
# stands, a required review missing (BLOCKED) or a conflict (DIRTY); while
# its head has moved since GitHub was asked, so that GitHub refuses the
# merge at the commit it saw; while it goes into another branch than the
# default branch; and while the card's agent is at work in its tab. Two
# passes merge nothing and record nothing.
case_task_automerge_waits_for_the_human() {
  automerge_demo api web
  local what before
  before=$(abc1_rows)
  for what in 'no check' 'a check pending' 'a check failed' 'a review missing' 'a conflict' \
    'a push since' 'another base' 'its agent at work'; do
    merges_reset
    rm -f "$TMP/hc-ls.json" "$TMP"/hc-get-t1*.json
    herdr_tabs 1:t5
    gh_answers api "$(ready_pr api "$API_PR" CLEAN aaa111)"
    case $what in
      'no check') gh_answers web "$(pr_merge_state "$(pr_answer OPEN "$WEB_PR" 600 MERGEABLE none)" CLEAN)" ;;
      # The watch saw its checks passed, and by the merge's question a check
      # on a commit pushed since is pending, or one has failed.
      'a check pending')
        gh_answers web "$(ready_pr web "$WEB_PR")" "$(pr_merge_state "$(pr_answer OPEN "$WEB_PR" 600 MERGEABLE PENDING)" CLEAN)"
        ;;
      'a check failed')
        gh_answers web "$(ready_pr web "$WEB_PR")" "$(pr_merge_state "$(pr_answer OPEN "$WEB_PR" 600 MERGEABLE FAILURE)" CLEAN)"
        ;;
      'a review missing') gh_answers web "$(ready_pr web "$WEB_PR" BLOCKED)" ;;
      'a conflict') gh_answers web "$(ready_pr web "$WEB_PR" DIRTY)" ;;
      'a push since') gh_answers web "$(ready_pr web "$WEB_PR" CLEAN bbb222)"; gh_head_moved api ccc333 ;;
      'another base') gh_answers web "$(pr_base feature/x "$(ready_pr web "$WEB_PR")")" ;;
      'its agent at work')
        gh_answers web "$(ready_pr web "$WEB_PR")"
        core_terminals abc-1-x:t1; hc_term t1 working; herdr_tabs abc-1-x:t1
        ;;
    esac
    merges --once
    [ "$MERGES_CODE" = 0 ] || fail "$what: the first pass exited $MERGES_CODE: $MERGES_OUT"
    if [ "$what" = 'a push since' ]; then
      [ "$(gh_merges)" = 'PR_api_7 MERGE aaa111' ] || fail "$what: did not ask for the merge at the commit it saw: $(gh_calls)"
      case $MERGES_OUT in *"GitHub did not merge $API_PR: Head branch was modified"*) ;;
        *) fail "$what: the pass did not say GitHub refused the merge: $MERGES_OUT" ;; esac
    else
      merged_none "$what"
    fi
    [ -z "$(auto_of ABC-1)" ] || fail "$what: the .auto file names a pull request: $(auto_of ABC-1)"
    merges --once
    [ "$MERGES_CODE" = 0 ] || fail "$what: the second pass exited $MERGES_CODE: $MERGES_OUT"
    nothing_recorded "$what" "$before"
    [ "$(abc1_rows | tail -n 1)" = 'pr needs-human ' ] || fail "$what: the card no longer waits for the human: $(abc1_rows)"
  done
  case $MERGES_OUT in *"ABC-1 in 'demo': its pull requests are ready, but its agent is at work, so auto merge waits for a later pass"*) ;;
    *) fail "the pass did not say auto merge waits for the agent at work: $MERGES_OUT" ;; esac
}

# With the forge on GitLab, a card waits for the human too while a merge
# request has no head pipeline, or GitLab would not merge it for an
# approval missing (NOT_APPROVED).
case_task_automerge_waits_for_the_human_on_gitlab() {
  automerge_demo api
  gitlab_repos api
  local api=https://gitlab.com/acme/sub/api/-/merge_requests/7 what before
  before=$(abc1_rows)
  for what in 'no pipeline' 'an approval missing'; do
    merges_reset
    glab_reset
    case $what in
      'no pipeline') glab_answers acme_sub_api "$(mr_merge_status "$(mr_answer opened "$api" 600 false none)" MERGEABLE)" ;;
      *) glab_answers acme_sub_api "$(mr_merge_status "$(mr_answer opened "$api" 600 false SUCCESS)" NOT_APPROVED)" ;;
    esac
    merges --once
    [ "$MERGES_CODE" = 0 ] || fail "$what: exited $MERGES_CODE: $MERGES_OUT"
    [ "$(glab_calls)" = "graphql acme/sub/api:feat/abc-1-x
graphql mergeable acme/sub/api:feat/abc-1-x" ] || fail "$what: did not ask what the merge needs, and stop there: $(glab_calls)"
    nothing_recorded "$what" "$before"
  done
}

# The pr step asks the human other things than the merge too, with the card
# at pr needs-human and its pull requests open, as before a change that
# would alter a Done when item. While the card's latest question is not the
# merge, a pass that sees its pull requests ready asks nothing of the merge,
# merges nothing and says it waits for the human's answer. Once the merge is
# asked again, the next pass merges them.
case_task_automerge_waits_while_its_agent_asks_another_question() {
  automerge_demo api
  local before
  store_q "insert into handoffs (at, space, card, step, status, question, options)
    values (strftime('%Y-%m-%dT%H:%M:%SZ', 'now', '-5 minutes'), 'demo', 'ABC-1', 'pr', 'needs-human',
      'Dropping the retry changes Done when item 2. Go ahead?', 'yes, drop it | no, keep it');" >/dev/null
  before=$(abc1_rows)
  gh_answers api "$(ready_pr api "$API_PR" CLEAN aaa111)"
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "with another question: exited $MERGES_CODE: $MERGES_OUT"
  merged_none 'with another question'
  ! grep -q '^graphql mergeable' "$TMP/gh-calls.log" || fail "with another question, asked what the merge needs: $(gh_calls)"
  case $MERGES_OUT in
    *"ABC-1 in 'demo': its pull requests are ready, but its agent asks you something other than the merge, so auto merge waits for your answer"*) ;;
    *) fail "the pass did not say auto merge waits for the answer: $MERGES_OUT" ;;
  esac
  [ -z "$(auto_of ABC-1)" ] || fail "the .auto file names a pull request: $(auto_of ABC-1)"
  nothing_recorded 'with another question' "$before"
  store_q "insert into handoffs (at, space, card, step, status, answer)
      values (strftime('%Y-%m-%dT%H:%M:%SZ', 'now', '-4 minutes'), 'demo', 'ABC-1', 'pr', 'answered', 'no, keep it');
    insert into handoffs (at, space, card, step, status, question, options)
      values (strftime('%Y-%m-%dT%H:%M:%SZ', 'now', '-3 minutes'), 'demo', 'ABC-1', 'pr', 'needs-human',
        'Merge them.', 'merged | stop here');" >/dev/null
  merges_reset
  gh_answers api "$(ready_pr api "$API_PR" CLEAN aaa111)"
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "with the merge asked again: exited $MERGES_CODE: $MERGES_OUT"
  [ "$(gh_merges)" = 'PR_api_7 MERGE aaa111' ] || fail "did not merge once the merge was asked again: $(gh_calls) $MERGES_OUT"
}

# --- a card half merged -----------------------------------------------------

# A card some of whose pull requests have merged and the rest are open is
# half merged: later passes see one merged and one open, not ready. Once the
# rest are ready, with the card's question still the merge, a pass merges
# them at the commit it sees then, whoever merged the first and whatever
# became of the card's .auto file, and records nothing. A card is left half
# merged:
#   - when the second merge fails, as when a push moved its head since
#     GitHub was asked, after the first has merged;
#   - when GitHub takes the first merge but leaves it open, as a repo with
#     a merge queue does, and the second is not asked for, once the queue
#     has merged the first;
#   - when the human merges one;
#   - and, as the first, when the card then stops waiting for a pass, as
#     once its agent records pr answered for a change asked for, so that the
#     pass tidies its .auto file away, then asks for the merge again.
# The card merged by the watch alone is recorded as merged by ocnus.
case_task_automerge_merges_the_rest_of_a_half_merged_card() {
  automerge_demo api web
  local what before auto=$HOME/.config/ocnus/merges/demo/ABC-1.auto
  for what in 'its second merge refused' 'its first merge queued' 'one merged by you' \
    'a pass not waiting between'; do
    merges_reset
    rm -f "$auto"
    gh_answers api "$(ready_pr api "$API_PR" CLEAN aaa111)"
    gh_answers web "$(ready_pr web "$WEB_PR" CLEAN bbb222)"
    case $what in
      'its second merge refused' | 'a pass not waiting between')
        gh_head_moved web ccc333
        merges --once
        [ "$MERGES_CODE" = 0 ] || fail "$what: the first pass exited $MERGES_CODE: $MERGES_OUT"
        [ "$(gh_merges)" = 'PR_api_7 MERGE aaa111
PR_web_8 MERGE bbb222' ] || fail "$what: did not ask for both merges: $(gh_calls)"
        case $MERGES_OUT in *"GitHub did not merge $WEB_PR: Head branch was modified"*"Merged before it: $API_PR"*) ;;
          *) fail "$what: the pass did not say the second merge failed after the first: $MERGES_OUT" ;; esac
        [ "$(auto_of ABC-1)" = "$API_PR" ] || fail "$what: the .auto file does not name the one merged: $(auto_of ABC-1)"
        ;;
      'its first merge queued')
        : > "$TMP/gh/api/merge.queued"
        merges --once
        [ "$MERGES_CODE" = 0 ] || fail "$what: the first pass exited $MERGES_CODE: $MERGES_OUT"
        [ "$(gh_merges)" = 'PR_api_7 MERGE aaa111' ] || fail "$what: did not stop at the queued merge: $(gh_calls)"
        case $MERGES_OUT in *"GitHub did not merge $API_PR: GitHub took the merge, but the pull request is still OPEN"*) ;;
          *) fail "$what: the pass did not say the merge was queued: $MERGES_OUT" ;; esac
        [ ! -e "$auto" ] || fail "$what: the queued merge left a .auto file: $(auto_of ABC-1)"
        ;;
    esac
    if [ "$what" = 'a pass not waiting between' ]; then
      store_q "insert into handoffs (at, space, card, step, status, answer)
        values (strftime('%Y-%m-%dT%H:%M:%SZ', 'now', '-4 minutes'), 'demo', 'ABC-1', 'pr', 'answered', 'a change you want made');" >/dev/null
      merges --once
      [ "$MERGES_CODE" = 0 ] || fail "$what: the pass while not waiting exited $MERGES_CODE: $MERGES_OUT"
      [ ! -e "$auto" ] || fail "$what: the pass while not waiting left the .auto file: $(auto_of ABC-1)"
      store_q "insert into handoffs (at, space, card, step, status, question, options)
        values (strftime('%Y-%m-%dT%H:%M:%SZ', 'now', '-3 minutes'), 'demo', 'ABC-1', 'pr', 'needs-human',
          'Merge them.', 'merged | a change you want made | stop here');" >/dev/null
    fi
    merges_reset
    before=$(abc1_rows)
    gh_answers api "$(pr_answer MERGED "$API_PR" 600)"
    gh_answers web "$(ready_pr web "$WEB_PR" CLEAN ccc333)"
    merges --once
    [ "$MERGES_CODE" = 0 ] || fail "$what: the pass that merges the rest exited $MERGES_CODE: $MERGES_OUT"
    [ "$(gh_merges)" = 'PR_web_8 MERGE ccc333' ] || fail "$what: did not merge the rest at the commit it saw: $(gh_calls) $MERGES_OUT"
    case $MERGES_OUT in *"ABC-1 in 'demo': auto merge is on, and every pull request's checks passed, so ocnus merged them"*) ;;
      *) fail "$what: the pass did not say it merged the rest: $MERGES_OUT" ;; esac
    nothing_recorded "$what: the pass that merges the rest" "$before"
    no_host_automerge "$what"
    [ "$what" = 'its second merge refused' ] || continue
    [ "$(auto_of ABC-1)" = "$API_PR
$WEB_PR" ] || fail "$what: the .auto file does not name both: $(auto_of ABC-1)"
    merges_reset
    gh_answers api "$(pr_answer MERGED "$API_PR" 600)"
    gh_answers web "$(pr_answer MERGED "$WEB_PR" 600)"
    merges --once
    [ "$MERGES_CODE" = 0 ] || fail "$what: the pass that records exited $MERGES_CODE: $MERGES_OUT"
    merge_recorded_once "$what"
    [ "$(abc1_answer)" = 'merged by ocnus on GitHub once its checks passed' ] ||
      fail "$what: did not record the answer as merged by ocnus: $(abc1_answer)"
  done
}

# --- off, and another space -------------------------------------------------

# With auto merge off in demo, a pass that sees ABC-1 ready merges nothing
# and asks GitHub nothing about its merge. With it on in demo and off in the
# space other, a pass merges ABC-1's pull requests alone: XYZ-2's, in other,
# ready too, are not asked about or merged, and XYZ-2 waits for the human.
case_task_automerge_off_changes_nothing() {
  merges_demo api web
  herdr_as stopped
  "$E" space new other >/dev/null
  "$E" space add other "$HOME/Dev/web" >/dev/null || fail "could not add web to other"
  git -C "$HOME/Dev/web" worktree add -q --no-track -b feat/xyz-2-y "$P/other/tasks/xyz-2-y/web" main ||
    fail "could not make XYZ-2's worktree"
  store_q "insert into handoffs (at, space, card, step, status, question, options)
    values (strftime('%Y-%m-%dT%H:%M:%SZ', 'now', '-10 minutes'), 'other', 'XYZ-2', 'pr', 'needs-human',
      'Merge it.', 'merged | stop here');" >/dev/null
  local xyz=https://github.com/acme/web/pull/9 answers
  answers=$(pr_all "$(pr_on feat/abc-1-x "$(ready_pr web "$WEB_PR")")" "$(pr_on feat/xyz-2-y "$(ready_pr web "$xyz")")")
  gh_answers api "$(ready_pr api "$API_PR")"
  gh_answers web "$answers"
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "with auto merge off: exited $MERGES_CODE: $MERGES_OUT"
  ! grep -q '^graphql mergeable' "$TMP/gh-calls.log" || fail "with auto merge off, asked what a merge needs: $(gh_calls)"
  merged_none 'with auto merge off'
  merges_reset
  gh_answers api "$(ready_pr api "$API_PR")"
  gh_answers web "$answers"
  "$E" space automerge demo on >/dev/null || fail "could not turn auto merge on in demo"
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "with auto merge on in demo: exited $MERGES_CODE: $MERGES_OUT"
  [ "$(grep '^graphql mergeable' "$TMP/gh-calls.log")" = 'graphql mergeable acme/api:feat/abc-1-x acme/web:feat/abc-1-x' ] ||
    fail "did not ask about ABC-1's merge alone: $(gh_calls)"
  [ "$(gh_merges | cut -d ' ' -f 1 | tr '\n' ' ')" = 'PR_api_7 PR_web_8 ' ] || fail "did not merge ABC-1's alone: $(gh_merges)"
  merges --once
  [ "$(store_q "select step || ' ' || status from handoffs where card = 'XYZ-2' order by id desc limit 1")" = \
    'pr needs-human' ] || fail "XYZ-2 no longer waits for the human: $(store_q "select * from handoffs where card = 'XYZ-2'")"
  [ "$(abc1_rows | grep -c '^pr done merged$')" = 1 ] || fail "ABC-1's merge is not recorded: $(abc1_rows) $MERGES_OUT"
}

# --- stacked slices ---------------------------------------------------------

# Record that ABC-1's task, in its repo $1, is stacked on the slice ABC-0,
# its branch cut from the branch $2.
stacked_on_abc0() {
  store_q "create table if not exists stacks (
      space text not null, card text not null, repo text not null,
      below text not null, base text not null, sha text not null, at text not null,
      onto text, lease text,
      primary key (space, card, repo));
    insert or replace into stacks (space, card, repo, below, base, sha, at)
      values ('demo', 'ABC-1', '$1', 'ABC-0', '$2', '$(git -C "$T/abc-1-x/$1" rev-parse HEAD)', '2026-01-01T00:00:00Z');" >/dev/null
}

# With stacking on, a stacked slice merges from the bottom up. ABC-1, stacked
# on ABC-0, has its ready pull request into ABC-0's branch: it is not merged.
# Its ready pull request into main, in a repo ABC-0 did not change, is not
# merged either while ABC-0's merge is not recorded, and the pass says it
# waits for it. Once ABC-0's merge is recorded, it is merged.
case_task_automerge_merges_a_stack_from_the_bottom_up() {
  automerge_demo api
  "$E" stack on >/dev/null || fail "could not turn stacking on"
  git -C "$HOME/Dev/api" branch feat/abc-0-y main
  git -C "$HOME/Dev/api" push -q origin feat/abc-0-y
  stacked_on_abc0 api feat/abc-0-y
  gh_answers api "$(pr_base feat/abc-0-y "$(ready_pr api "$API_PR")")"
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "into the slice below's branch: exited $MERGES_CODE: $MERGES_OUT"
  merged_none "into the slice below's branch"
  merges_reset
  stacked_on_abc0 api main
  gh_answers api "$(ready_pr api "$API_PR")"
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "into main, ABC-0 not merged: exited $MERGES_CODE: $MERGES_OUT"
  merged_none 'into main, ABC-0 not merged'
  case $MERGES_OUT in *"ABC-1 in 'demo': its pull requests are ready, but auto merge waits until the merge of ABC-0, the slice below, is recorded"*) ;;
    *) fail "the pass did not say auto merge waits for ABC-0: $MERGES_OUT" ;; esac
  store_q "insert into handoffs (at, space, card, step, status, next, summary)
    values (strftime('%Y-%m-%dT%H:%M:%SZ', 'now', '-5 minutes'), 'demo', 'ABC-0', 'pr', 'done', 'merged',
      'Merged on GitHub: https://github.com/acme/api/pull/6. Recorded by ocnus''s watch.');" >/dev/null
  merges_reset
  stacked_on_abc0 api main
  gh_answers api "$(ready_pr api "$API_PR" CLEAN aaa111)"
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "into main, ABC-0 merged: exited $MERGES_CODE: $MERGES_OUT"
  [ "$(gh_merges)" = 'PR_api_7 MERGE aaa111' ] || fail "did not merge once ABC-0 had merged: $(gh_calls) $MERGES_OUT"
}

# --- who merged it, in task log ---------------------------------------------

# In a space with auto merge on, a card the human merged on GitHub before the
# watch could, ABC-2, shows in task log as it does today, merged on GitHub,
# seen by ocnus's watch, and ABC-1, which ocnus merged, as merged by ocnus.
case_task_automerge_task_log_says_who_merged() {
  automerge_demo api web
  git -C "$HOME/Dev/api" worktree add -q --no-track -b feat/abc-2-y "$T/abc-2-y/api" main ||
    fail "could not make ABC-2's worktree"
  store_q "insert into handoffs (at, space, card, step, status, question, options)
    values (strftime('%Y-%m-%dT%H:%M:%SZ', 'now', '-10 minutes'), 'demo', 'ABC-2', 'pr', 'needs-human',
      'Merge it.', 'merged | stop here');" >/dev/null
  local abc2=https://github.com/acme/api/pull/9 out
  gh_answers api "$(pr_all "$(pr_on feat/abc-1-x "$(ready_pr api "$API_PR")")" \
    "$(pr_on feat/abc-2-y "$(pr_answer MERGED "$abc2" 600)")")"
  gh_answers web "$(ready_pr web "$WEB_PR")"
  linear_for_moves "$(move_answer ABC-2 'In Review')" "$(moved_answer Done)" "$(blocks_answer ABC-2 Done)" \
    "$(move_answer ABC-1 'In Review')" "$(moved_answer Done)" "$(blocks_answer ABC-1 Done)"
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "the first pass exited $MERGES_CODE: $MERGES_OUT"
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "the second pass exited $MERGES_CODE: $MERGES_OUT"
  out=$("$E" task log demo ABC-1 2>&1)
  grep -qF '    answer: merged by ocnus on GitHub once its checks passed' <<< "$out" ||
    fail "task log does not show ABC-1 as merged by ocnus: $out"
  out=$("$E" task log demo ABC-2 2>&1)
  grep -qF "    answer: merged on GitHub, seen by ocnus's watch" <<< "$out" ||
    fail "task log does not show ABC-2 as merged by the human, seen by the watch: $out"
  ! grep -qF 'merged by ocnus' <<< "$out" || fail "task log shows ABC-2 as merged by ocnus: $out"
}

# --- GitLab's cap -----------------------------------------------------------

# The question that asks what each merge needs asks more of each merge
# request than the watch's does, so it asks about 13 worktrees a call at
# most, under GitLab's cap on a query's complexity: ABC-1's 14 worktrees on
# one host take two such calls, the first of 13.
case_task_automerge_asks_about_13_worktrees_a_merge_call_on_gitlab() {
  automerge_demo api
  gitlab_repos api
  local n api=https://gitlab.com/acme/sub/api/-/merge_requests/7
  for ((n = 1; n <= 13; n++)); do
    git -C "$HOME/Dev/api" worktree add -q --no-track -b "feat/abc-1-x-$n" "$T/abc-1-x/api-$n" main ||
      fail "could not make ABC-1's worktree $n"
  done
  glab_answers acme_sub_api "$(mr_on feat/abc-1-x "$(mr_merge_status "$(mr_answer opened "$api" 600 false SUCCESS)" MERGEABLE aaa111)")"
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "exited $MERGES_CODE: $MERGES_OUT"
  [ "$(glab_calls | grep '^graphql mergeable ' | awk '{ print NF - 2 }' | tr '\n' ' ')" = '13 1 ' ] ||
    fail "did not ask what the merge needs of 13 worktrees, then 1: $(glab_calls)"
  [ "$(glab_merges)" = 'acme/sub/api!7 aaa111 false' ] || fail "did not merge ABC-1's one merge request: $(glab_calls)"
}
