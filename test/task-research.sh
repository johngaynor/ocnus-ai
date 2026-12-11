# Tests for a researched card: the write-up `task new --research` starts at
# the research step, with its research task of detached worktrees, the task
# thrown away at the card's approval, before `task start` makes the card's
# task under the same name, and `task close` throwing it away once the card
# is closed before then. Sourced by test/run.sh.

# What the task areas share, and the Linear areas' answers and what was sent.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/task.sh"
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/linear.sh"

# --- tasks: a researched card -----------------------------------------------

# The first message task new gives a researched card's agent for the card $1.
research_message() { sed -e "s/{card}/$1/g" -e "s/{space}/demo/g" "$REPO/prompts/task-research.md"; }

# What a repo's own checkout, at $1, and its origin show: the checkout's
# branch and its status, and each branch of the checkout's and of the
# origin's with its commit, so that a branch made, a commit or a push shows.
checkout_state() {
  printf '%s\n' "$(branch_of "$1")" "$(git -C "$1" status --porcelain)" \
    "$(git -C "$1" for-each-ref --format='%(refname) %(objectname)' refs/heads)" \
    "$(git -C "$1.origin.git" for-each-ref --format='%(refname) %(objectname)')"
}

# The card's log's latest new row's summary, which says what decided its path.
new_summary() { "$E" task log demo "$1" --json | jq -r '[.steps[] | select(.step == "new")] | last | .summary // ""'; }

# task new --research, or a plain task new on a card still typed research,
# starts the card's write-up at the research step: in the tab named after
# the card, in the space's folder, as every write-up tab is, on the
# write-up profile, with the write-up profile's model and effort, never the
# build's, nor those of the research profile a settings file made before it
# went still names, and the research first message, which
# names sdlc-research, then sdlc-define, sdlc-plan and sdlc-breakdown, and
# none of the build phase's skills. Its session is a write-up session, its
# log starts with research next, and its summary says what decided it. The
# tab is in the space's folder, so Claude Code asks no trust of a repo.
case_task_new_starts_a_researched_card_at_research() {
  research_demo api
  local mcp="--mcp-config=$REPO/agents/linear-mcp.json" call task skill card
  local settings=$HOME/.config/ocnus/settings.json
  mkdir -p "${settings%/*}"
  { if [ -f "$settings" ]; then cat "$settings"; else printf '{}'; fi; } |
    jq '.profiles.research = {"model": "sonnet", "effort": "high"}' > "$TMP/settings.json" &&
    mv "$TMP/settings.json" "$settings" &&
    "$E" profile set write-up model fable >/dev/null && "$E" profile set write-up effort medium >/dev/null &&
    "$E" profile set build model haiku >/dev/null && "$E" profile set build effort low >/dev/null ||
    fail "could not set the profiles"
  [ "$(jq -r '.profiles.research.model' "$settings")" = sonnet ] || fail "the settings file lost its research entry: $(cat "$settings")"
  "$E" task new demo ABC-1 >"$TMP/out" 2>&1 || fail "task new exited non-zero for a card typed research: $(cat "$TMP/out")"
  linear_answers "$(card_answer ABC-2 'Why is the export slow' feat)"
  "$E" task new demo ABC-2 --research >>"$TMP/out" 2>&1 || fail "task new --research exited non-zero: $(cat "$TMP/out")"
  [ "$(tab_calls)" = 2 ] || fail "expected two tabs, got $(tab_calls)"
  for card in ABC-1 ABC-2; do
    call=$(grep "^do tab\.new .*\"name\":\"$card\"" "$TMP/herdr-calls.log" | tail -1 | sed 's/^do tab\.new //')
    [ "$(jq -r '.name + " " + .folder' <<< "$call")" = "$card $P/demo" ] ||
      fail "$card's tab is not named after it in the space's folder: $call"
    task=$(jq -r '.task' <<< "$call")
    [ "$task" = "$(research_message "$card")" ] || fail "$card's first message is not the research one: $task"
    case $task in *"Linear card $card,"*sdlc-research*sdlc-define*sdlc-plan*sdlc-breakdown*) ;;
      *) fail "$card's first message does not name the card, then the four skills in order: $task" ;; esac
    for skill in sdlc-refresh sdlc-build sdlc-review sdlc-pr sdlc-quick; do
      case $task in *"$skill"*) fail "$card's first message names $skill: $task" ;; esac
    done
    grep -Eq '  new +done, then research$' <<< "$(log_of "$card")" ||
      fail "$card's log does not start with research next: $(log_of "$card")"
    [ "$(sessions_of "$card" | cut -d' ' -f1-2)" = 'write-up claude' ] ||
      fail "$card's session is not recorded as a write-up session: $(sessions_of "$card")"
  done
  call=$(grep '^do tab\.new .*"name":"ABC-2"' "$TMP/herdr-calls.log" | tail -1 | sed 's/^do tab\.new //')
  [ "$(jq -c '.argv | map(select(startswith("--session-id=") | not))' <<< "$call" 2>&1)" = "[\"env\",\"-u\",\"ANTHROPIC_API_KEY\",\"-u\",\"ANTHROPIC_AUTH_TOKEN\",\"OCNUS_CALLER=agent:ABC-2\",\"claude\",\"--agent=ocnus-write-up\",\"--strict-mcp-config\",\"$mcp\",\"--model=fable\",\"--effort=medium\",$(usage_settings_json demo ABC-2 write-up subscription)]" ] ||
    fail "the agent did not start on the write-up profile's fable at medium: $call"
  [ "$(new_summary ABC-1)" = 'Took the research step first, since the card is typed research.' ] ||
    fail "ABC-1's new row does not say its type took the research step: $(new_summary ABC-1)"
  [ "$(new_summary ABC-2)" = 'Took the research step first, since task new was given --research.' ] ||
    fail "ABC-2's new row does not say --research took the research step: $(new_summary ABC-2)"
  case $(cat "$TMP/out") in
    *"Making task 'abc-1-how-are-orders-exported' for ABC-1"*'worktree  api (from origin/main)'*'Started ABC-1 '*'asks you which of the things it found to do'*'asks you to approve it'*"Making task 'abc-2-why-is-export-slow' for ABC-2"*) ;;
    *) fail "did not say it made each card's task, that the card started and what its agent asks: $(cat "$TMP/out")" ;;
  esac
  case $(cat "$TMP/out") in *'whether to trust api'*) fail "said Claude Code may ask to trust api: $(cat "$TMP/out")" ;; esac
}

# A card with the research label of the Flow group starts at the research
# step with a plain task new, as Start in the card list runs it, as it does
# with --research, whatever its type, and its new row names the label. A
# flag wins over the Flow label that asks for the other path: --quick takes
# the quick path on a card with the research label, and makes no task, and
# --research the research step on a card with the quick label. Each row says
# what decided it. No label is written on a card that has a Flow label.
case_task_new_starts_a_card_labelled_research_at_research() {
  research_demo api
  local card want
  for card in ABC-1 ABC-2 ABC-3 ABC-4 ABC-5; do
    case $card in
      ABC-1) research_answers "$(card_answer ABC-1 'How are orders exported' feat '' research)" ;;
      ABC-2) research_answers "$(card_answer ABC-2 'Why is the export slow' research '' research)" ;;
      ABC-3) research_answers "$(card_answer ABC-3 'Export orders as CSV' '' '' research)" ;;
      ABC-4) research_answers "$(card_answer ABC-4 'Which orders are lost' fix '' quick)" ;;
      ABC-5) research_answers "$(card_answer ABC-5 'Who reads the export' '' '' research)" ;;
    esac
    case $card in
      ABC-3) "$E" task new demo "$card" --quick >"$TMP/out" 2>&1 ;;
      ABC-4 | ABC-5) "$E" task new demo "$card" --research >"$TMP/out" 2>&1 ;;
      *) "$E" task new demo "$card" >"$TMP/out" 2>&1 ;;
    esac || { fail "task new exited non-zero for $card: $(cat "$TMP/out")"; continue; }
    [ "$(curl_count)" = 1 ] || fail "$card: asked Linear more than for the card, which has a Flow label: $(curl_calls)"
    if [ "$card" = ABC-3 ]; then
      grep -Eq '  new +done, then quick$' <<< "$(log_of "$card")" ||
        fail "--quick did not take the quick path on a card labelled research: $(log_of "$card")"
      [ ! -e "$T/abc-3-export-orders-as-csv" ] || fail "made a research task for a card on the quick path"
    else
      grep -Eq '  new +done, then research$' <<< "$(log_of "$card")" ||
        fail "$card did not start at research: $(log_of "$card")"
      [ "$(grep "^do tab\.new .*\"name\":\"$card\"" "$TMP/herdr-calls.log" | tail -1 | sed 's/^do tab\.new //' | jq -r '.task')" = "$(research_message "$card")" ] ||
        fail "$card's first message is not the research one: $(grep "^do tab\.new .*\"name\":\"$card\"" "$TMP/herdr-calls.log")"
      case $(cat "$TMP/out") in *"Making task '"*"for $card"*'for its research step'*) ;;
        *) fail "$card: did not make its research task: $(cat "$TMP/out")" ;; esac
    fi
    case $card in
      ABC-1 | ABC-2) want="Took the research step first, since the card's Flow label is research." ;;
      ABC-3) want="Took the quick path, since task new was given --quick, which wins over the card's Flow label, research." ;;
      ABC-4) want="Took the research step first, since task new was given --research, which wins over the card's Flow label, quick." ;;
      ABC-5) want="Took the research step first, since task new was given --research and the card's Flow label is research." ;;
    esac
    [ "$(new_summary "$card")" = "$want" ] || fail "$card's new row says: $(new_summary "$card")"
  done
}

# Once a card's write-up has gone past where its Flow label or a research
# type starts it, a plain task new sets them aside until the approval's
# task start: once its research step has handed it on to define, or once the
# quick path has been taken for it, whichever path took it there, it is
# written up in full, with no research task, and its new row says why. So
# are a card with the research label, one with the quick label, and one
# still typed research with no label. A research round that has not handed
# on yet, a second one the breakdown approval sent the card back to among
# them, is taken again, --research takes the research step whatever its log
# says, and a start ends the setting aside: once that run has ended, as task
# new refuses a card in its build phase, the label takes the card again.
# None of the cards here has a research task left.
case_task_new_sets_the_flow_label_aside_once_the_write_up_is_past_it() {
  research_demo api
  local card want next
  records_row ABC-1 demo new done research; records_row ABC-1 demo research done define; records_row ABC-1 demo define done plan
  records_row ABC-2 demo new done research; records_row ABC-2 demo research done define
  records_row ABC-3 demo new done quick; records_row ABC-3 demo quick needs-human ''
  records_row ABC-4 demo new done research; records_row ABC-4 demo research needs-human ''
  records_row ABC-5 demo new done research; records_row ABC-5 demo research done define
  records_row ABC-6 demo research done define; records_row ABC-6 demo breakdown done start; records_row ABC-6 demo start done refresh
  merged_in_store ABC-6
  records_row ABC-7 demo new done research; records_row ABC-7 demo research done define
  records_row ABC-8 demo new done quick; records_row ABC-8 demo quick needs-human ''
  records_row ABC-9 demo new done research; records_row ABC-9 demo research done define; records_row ABC-9 demo define done plan
  records_row ABC-9 demo plan done breakdown; records_row ABC-9 demo breakdown needs-human ''
  records_row ABC-9 demo breakdown answered ''; records_row ABC-9 demo research needs-human ''
  for card in ABC-1 ABC-2 ABC-3 ABC-4 ABC-5 ABC-6 ABC-7 ABC-8 ABC-9; do
    case $card in
      ABC-2) research_answers "$(card_answer ABC-2 'Why is the export slow' research '' research)" ;;
      ABC-7) research_answers "$(card_answer ABC-7 'Card ABC-7' feat '' quick)" ;;
      ABC-8) research_answers "$(card_answer ABC-8 'Card ABC-8' research)" ;;
      *) research_answers "$(card_answer "$card" "Card $card" feat '' research)" ;;
    esac
    if [ "$card" = ABC-5 ]; then
      "$E" task new demo "$card" --research >"$TMP/out" 2>&1
    else
      "$E" task new demo "$card" >"$TMP/out" 2>&1
    fi || { fail "task new exited non-zero for $card: $(cat "$TMP/out")"; continue; }
    next=$("$E" task log demo "$card" --json | jq -r '[.steps[] | select(.step == "new")] | last | .next // ""')
    case $card in
      ABC-1 | ABC-2 | ABC-7) want="define Took the full write-up, since its research step was taken already, and only --research takes it again." ;;
      ABC-3 | ABC-8) want="define Took the full write-up, since the quick path was taken for it already, and only --quick takes it again." ;;
      ABC-4 | ABC-6 | ABC-9) want="research Took the research step first, since the card's Flow label is research." ;;
      ABC-5) want="research Took the research step first, since task new was given --research and the card's Flow label is research." ;;
    esac
    [ "$next $(new_summary "$card")" = "$want" ] || fail "$card's new row is: $next $(new_summary "$card")"
    case $want in
      define*)
        case $(cat "$TMP/out") in *'Making task'*) fail "$card: made a research task: $(cat "$TMP/out")" ;; esac
        [ "$(grep "^do tab\.new .*\"name\":\"$card\"" "$TMP/herdr-calls.log" | tail -1 | sed 's/^do tab\.new //' | jq -r '.task')" = "$(first_message "$card")" ] ||
          fail "$card was not given the write-up's first message" ;;
    esac
  done
}

# A researched card keeps its research task from its research step until
# its approval, and is told by its latest new row, which names research
# next. While that task is there, task new starts no other path for the
# card, which would leave the task to stop task start: once its research
# step has handed it on, a plain task new, as Start runs it, refuses the
# card, and so do --quick and --research, before anything is made, saying
# where the task is and to go on in its tab or with task resume. Once the
# task is gone, as removed by hand, a plain task new writes it up in full.
case_task_new_refuses_a_researched_card_whose_research_task_is_there() {
  research_demo api
  local args out
  research_answers "$(card_answer ABC-1 'How are orders exported' feat '' research)"
  "$E" task new demo ABC-1 >"$TMP/out" 2>&1 || fail "task new exited non-zero: $(cat "$TMP/out")"
  [ -d "$RT/api" ] || { fail "made no research task: $(cat "$TMP/out")"; return; }
  records_row ABC-1 demo research done define
  records_row ABC-1 demo define done plan
  : > "$TMP/herdr-calls.log"
  for args in '' --quick --research; do
    research_answers "$(card_answer ABC-1 'How are orders exported' feat '' research)"
    # shellcheck disable=SC2086
    out=$("$E" task new demo ABC-1 $args 2>&1) && fail "started the researched card again with '$args': $out"
    case $out in
      *"ABC-1 was researched, and its write-up keeps its research task, at $RT"*'ocnus task resume demo ABC-1'*'Nothing was changed.'* | \
        *"ABC-1 has a task already, at $RT"*'Nothing was changed.'*) ;;
      *) fail "did not say where the research task is, and what to do, with '$args': $out" ;;
    esac
  done
  [ "$(tab_calls)" = 0 ] || fail "opened a tab"
  [ "$("$E" task log demo ABC-1 --json | jq '[.steps[] | select(.step == "new")] | length')" = 1 ] ||
    fail "recorded another start: $(log_of ABC-1)"
  [ -d "$RT/api" ] || fail "the research task went"
  git -C "$API" worktree remove --force "$RT/api" && rm -rf "$RT" || fail "could not remove the research task"
  research_answers "$(card_answer ABC-1 'How are orders exported' feat '' research)"
  "$E" task new demo ABC-1 >"$TMP/out" 2>&1 || fail "task new exited non-zero once the task was gone: $(cat "$TMP/out")"
  [ "$(new_summary ABC-1)" = "Took the full write-up, since its research step was taken already, and only --research takes it again." ] ||
    fail "did not write the card up in full once its task was gone: $(new_summary ABC-1)"
}

# The answers the stand-in Linear gives from now on, one for each call, as
# if no call had been made yet: what was sent before is forgotten too.
research_answers() {
  rm -f "$TMP/linear/count" "$TMP/curl-calls.log" "$TMP/curl-stdin.log" "$TMP/linear/"*.json \
    "$TMP/linear/"*.status "$TMP/linear/exit-from"
  linear_answers "$@"
}

# task new --research on a card with no Flow label puts the research label of
# the Flow group on it in Linear, with the saved key, as --quick puts the
# quick label on: the team's label, added alone, so that nothing comes off,
# once the card's research task is made and before the tab is asked for.
# The card starts at the research step, with no note on the label, and its
# new row says the label was put on. A card that has the label by the time
# it is asked for is not changed.
case_task_new_research_puts_the_research_label_on_the_card() {
  research_demo api
  local feat='{"id":"abc-feat","name":"feat","parent":{"name":"Type"}}' got
  research_answers "$(card_answer ABC-1 'How are orders exported' feat)" "$(flow_read ABC-1 "$feat" '' research)" \
    "$(flow_saved '{"name":"feat","parent":{"name":"Type"}},{"name":"research","parent":{"name":"Flow"}}')"
  "$E" task new demo ABC-1 --research >"$TMP/out" 2>&1 || fail "task new --research exited non-zero: $(cat "$TMP/out")"
  [ "$(tab_calls)" = 1 ] || fail "expected one tab, got $(tab_calls)"
  grep -Eq '  new +done, then research$' <<< "$(log_of ABC-1)" || fail "the log does not start with research next: $(log_of ABC-1)"
  [ "$(curl_count)" = 3 ] || fail "asked Linear $(curl_count) times, not 3: $(curl_calls)"
  got=$(sent_body 2 | jq -c '.variables | {type, group}' 2>&1)
  [ "$got" = '{"type":"research","group":"Flow"}' ] || fail "did not look up the research label of the Flow group: $(sent_body 2)"
  got=$(sent_body 3 | jq -c '.variables | {id, input}' 2>&1)
  [ "$got" = '{"id":"uuid-ABC-1","input":{"addedLabelIds":["abc-research"]}}' ] ||
    fail "did not add the research label alone: $got (all of it: $(sent_body 3))"
  [ "$(new_summary ABC-1)" = "Took the research step first, since task new was given --research. Put the research label of the Flow group on the card." ] ||
    fail "the row does not say the label was put on: $(new_summary ABC-1)"
  [ -z "$(new_flags ABC-1)" ] || fail "the row has flags: $(new_flags ABC-1)"
  case $(cat "$TMP/out") in
    *'did not put the'*) fail "said the label was not written: $(cat "$TMP/out")" ;;
    *"Making task 'abc-1-how-are-orders-exported'"*) ;;
    *) fail "did not make the research task: $(cat "$TMP/out")" ;;
  esac
  research_answers "$(card_answer ABC-2 'Why is the export slow' feat)" \
    "$(flow_read ABC-2 '{"id":"abc-research","name":"research","parent":{"name":"Flow"}}' '' research)"
  "$E" task new demo ABC-2 --research >/dev/null 2>"$TMP/err" || fail "task new --research exited non-zero: $(cat "$TMP/err")"
  [ -z "$(changes_sent)" ] || fail "changed a card that had the label by then: $(changes_sent)"
  [ -z "$(new_flags ABC-2)" ] || fail "ABC-2's row has flags: $(new_flags ABC-2)"
}

# The card's log's latest new row's flags.
new_flags() { "$E" task log demo "$1" --json | jq -r '[.steps[] | select(.step == "new")] | last | .flags // ""'; }

# When task new --research cannot put the research label on the card, the
# card starts at the research step all the same, and the terminal's note and
# the new row's flags both say the label was not written, and why: no key
# saved, when Linear is asked nothing, or no research label in a Flow group,
# the team's or the workspace's, when they say how to make it.
case_task_new_research_starts_when_the_label_cannot_be_written() {
  research_demo api
  local why out
  unset LINEAR_API_KEY
  out=$("$E" task new demo ABC-1 --research 2>&1) || fail "task new --research exited non-zero with no key saved: $out"
  [ "$(curl_count)" = 0 ] || fail "asked Linear with no key saved: $(curl_calls)"
  case $out in
    *'  note      did not put the research label of the Flow group on ABC-1 in Linear: no Linear key is saved. It starts at the research step anyway.'*) ;;
    *) fail "did not say the label was not written with no key: $out" ;;
  esac
  [ "$(new_flags ABC-1)" = "Could not read the card's labels in Linear: no Linear key is saved. Did not put the research label of the Flow group on the card: no Linear key is saved." ] ||
    fail "the row does not say the label was not written with no key: $(new_flags ABC-1)"
  grep -Eq '  new +done, then research$' <<< "$(log_of ABC-1)" || fail "ABC-1 did not start at research: $(log_of ABC-1)"
  export LINEAR_API_KEY=$KEY
  research_answers "$(card_answer ABC-2 'Why is the export slow' feat)" "$(flow_read ABC-2 '' none research)"
  why="neither team ABC nor the workspace has a research label in a label group called Flow. Make a label group called Flow with a label called research in it, among team ABC's labels or the workspace's in Linear's settings"
  out=$("$E" task new demo ABC-2 --research 2>&1) || fail "task new --research exited non-zero with no research label: $out"
  [ "$(curl_count)" = 2 ] || fail "asked Linear $(curl_count) times for a team with no research label, not twice: $(curl_calls)"
  case $out in
    *"  note      did not put the research label of the Flow group on ABC-2 in Linear: $why. It starts at the research step anyway."*) ;;
    *) fail "did not say the label was not written, and how to make it: $out" ;;
  esac
  [ "$(new_flags ABC-2)" = "Did not put the research label of the Flow group on the card: $why." ] ||
    fail "the row does not say the label was not written, and why: $(new_flags ABC-2)"
  [ "$(new_summary ABC-2)" = 'Took the research step first, since task new was given --research.' ] ||
    fail "ABC-2's row says: $(new_summary ABC-2)"
  grep -Eq '  new +done, then research$' <<< "$(log_of ABC-2)" || fail "ABC-2 did not start at research: $(log_of ABC-2)"
}

# A researched card's task is made as `task start` makes one, from the
# latest default branch, but on no branch: a worktree of each of the space's
# repos, detached at origin's default branch, and with several repos the
# space's doc linked in the folder above them. The tab starts in the space's
# folder, here in herdr-core, with the app closed, and the agent runs code
# in the task by its path. What its runs leave in a worktree, such as a
# test's output and a build, leaves each repo's own checkout as it was, with
# its branch, status and branches, and no branch is made, here or on origin.
case_task_new_makes_a_research_task_of_detached_worktrees() {
  research_demo api web
  local before repo wt
  git clone -q "$API.origin.git" "$TMP/other"
  git -C "$TMP/other" -c user.name=t -c user.email=t@t commit -q --allow-empty -m newer
  git -C "$TMP/other" push -q origin main
  git -C "$API" checkout -q -b wip
  echo mine > "$API/untracked.txt"
  before=$(checkout_state "$API")$(checkout_state "$WEB")
  app_closed
  "$E" task new demo ABC-1 >"$TMP/out" 2>&1 || fail "task new exited non-zero: $(cat "$TMP/out")"
  for repo in api web; do
    wt=$RT/$repo
    [ -f "$wt/.git" ] || { fail "the task has no worktree of $repo: $(ls -A "$RT" 2>&1)"; continue; }
    [ -z "$(git -C "$wt" branch --show-current)" ] || fail "the worktree of $repo is on a branch: $(git -C "$wt" branch --show-current)"
    [ "$(head_of "$wt")" = "$(head_of "$HOME/Dev/$repo" origin/main)" ] || fail "the worktree of $repo is not at origin's default branch"
    grep -q '(detached HEAD)' <<<"$(git -C "$HOME/Dev/$repo" worktree list | grep -F "$wt ")" ||
      fail "git does not list the worktree of $repo as detached: $(git -C "$HOME/Dev/$repo" worktree list)"
  done
  [ "$(head_of "$RT/api")" = "$(head_of "$TMP/other")" ] || fail "api's worktree did not start from the fetched commit"
  is_link_to "$RT/CLAUDE.md" ../../SPACE.md && is_link_to "$RT/AGENTS.md" ../../SPACE.md ||
    fail "the space's doc is not linked in the task's folder"
  [ "$(hc_run_opts | jq -r '.[(index("--cwd") + 1)]')" = "$P/demo" ] || fail "the tab does not start in the space's folder: $(hc_run_opts)"
  [ "$(hc_run_label ocnus.tab)" = ABC-1 ] || fail "the tab is not named after the card: $(hc_run_opts)"
  # The agent runs a test that fails by the task's path, which writes what
  # it found, and a build.
  (cd "$P/demo" && ( cd "tasks/abc-1-how-are-orders-exported/api" && sh -c 'echo "not ok 1 - export" > test.log; mkdir -p build && echo x > build/out; exit 1' )) && :
  [ -f "$RT/api/test.log" ] || fail "the test's output is not in the worktree"
  [ "$(checkout_state "$API")$(checkout_state "$WEB")" = "$before" ] ||
    fail "a repo's own checkout, or a branch here or on origin, changed: $(checkout_state "$API")$(checkout_state "$WEB")"
}

# A card has one task. While a researched card's task is there, whether its
# agent still works in it or it was left behind, task new starts no second
# agent: it stops before anything is made, says where the task is and what
# to do, and leaves the task as it was. A folder of another name for the
# card is its task too.
case_task_new_refuses_a_research_card_with_a_task() {
  research_demo api
  local before out
  "$E" task new demo ABC-1 >/dev/null 2>&1 || fail "the first task new exited non-zero"
  echo mine > "$RT/api/notes.txt"
  before=$(machine_snapshot)
  : > "$TMP/herdr-calls.log"
  out=$("$E" task new demo ABC-1 2>&1) && fail "started a second research agent on a card with a task: $out"
  case $out in *"ABC-1 has a task already, at $RT"*'guide/tasks/research-cards.md'*) ;; *) fail "did not say where the card's task is and what to do: $out" ;; esac
  [ "$(tab_calls)" = 0 ] || fail "opened a second tab"
  [ "$(machine_snapshot)" = "$before" ] || fail "changed the machine"
  [ "$(grep -c '  new ' <<< "$(log_of ABC-1)")" = 1 ] || fail "recorded a second start: $(log_of ABC-1)"
  git -C "$API" worktree remove --force "$RT/api" && rm -rf "$RT" || fail "could not remove the task"
  mkdir -p "$T/abc-1"
  out=$("$E" task new demo ABC-1 2>&1) && fail "started a research agent on a card with a folder of another name: $out"
  case $out in *"ABC-1 has a task already, at $T/abc-1"*) ;; *) fail "did not name the card's other folder: $out" ;; esac
  [ "$(worktrees_of "$API")" = 1 ] || fail "made a worktree: $(git -C "$API" worktree list)"
}

# Not only a folder: anything at one of the card's names in the space's
# tasks is its task to task new on a researched card. A plain file, a link
# to a folder and a link that leads nowhere each stop it, naming the path,
# before anything is made: no tab, no worktree, no task folder and no start
# recorded.
case_task_new_refuses_a_research_card_with_a_file_or_a_link_at_its_task() {
  research_demo api
  local kind out
  mkdir -p "$T"
  for kind in file link nowhere; do
    put_at "$kind" "$T/abc-1-x"
    out=$("$E" task new demo ABC-1 2>&1) && fail "started a research agent with a $kind at tasks/abc-1-x: $out"
    case $out in *"ABC-1 has a task already, at $T/abc-1-x, "*) ;; *) fail "with a $kind at tasks/abc-1-x, did not name it: $out" ;; esac
    [ "$(tab_calls)" = 0 ] || fail "with a $kind at tasks/abc-1-x, opened a tab"
    [ "$(worktrees_of "$API")" = 1 ] || fail "with a $kind at tasks/abc-1-x, made a worktree: $(git -C "$API" worktree list)"
    [ ! -e "$RT" ] || fail "with a $kind at tasks/abc-1-x, made the task's folder"
  done
  case $(log_of ABC-1) in *'  new '*) fail "recorded a start: $(log_of ABC-1)" ;; esac
}

# When no tab can be opened for it, the research task is thrown away, so
# that nothing is left behind and task new can be run again: no folder, no
# worktree in the repo, and no start recorded.
case_task_new_throws_the_research_task_away_when_the_tab_fails() {
  research_demo api
  local out
  stand_in "$TMP/bin/herdr-app" <<'EOF'
#!/usr/bin/env bash
[ "$1" = status ] && echo '  "layout": "test",'
[ "$2" = tab.new ] && exit 1
exit 0
EOF
  out=$("$E" task new demo ABC-1 2>&1) && fail "exited zero when the tab could not be opened: $out"
  case $out in
    *"Making task 'abc-1-how-are-orders-exported'"*'worktree  api'*'could not open a tab for ABC-1'*'The task made for it was removed.'*) ;;
    *) fail "did not make the task, then say why it stopped and that the task was removed: $out" ;;
  esac
  [ ! -e "$RT" ] || fail "left the task behind: $(ls -A "$RT" 2>&1)"
  [ "$(worktrees_of "$API")" = 1 ] || fail "left the worktree behind: $(git -C "$API" worktree list)"
  ! grep -Eq '  new +done' <<< "$(log_of ABC-1)" || fail "recorded a start: $(log_of ABC-1)"
}

# --research with --quick is refused, since the quick path takes the full
# write-up's place, which research comes before: before Linear or Herdr is
# asked, with nothing changed, whichever comes first. A card of any other
# type, or with no type, started without --research is written up as
# before, at define, with no task.
case_task_new_refuses_research_with_quick_and_writes_up_a_plain_card() {
  research_demo api
  local before out args
  before=$(machine_snapshot)
  for args in '--research --quick' '--quick --research'; do
    # shellcheck disable=SC2086
    out=$("$E" task new demo ABC-1 $args 2>&1) && fail "took $args: $out"
    case $out in *'task new takes --quick or --research, not both'*'Nothing was changed.'*) ;; *) fail "did not say why it refused $args: $out" ;; esac
  done
  [ "$(machine_snapshot)" = "$before" ] || fail "changed the machine"
  [ "$(tab_calls)" = 0 ] || fail "opened a tab"
  [ "$(curl_count)" = 0 ] || fail "asked Linear: $(curl_calls)"
  ! grep -Eq '  new +done' <<< "$(log_of ABC-1)" || fail "recorded a start: $(log_of ABC-1)"
  linear_answers "$(card_answer ABC-2 'Export orders as CSV' feat)"
  "$E" task new demo ABC-2 >/dev/null 2>"$TMP/err" || fail "task new exited non-zero: $(cat "$TMP/err")"
  case $(tab_argv) in *'"--agent=ocnus-write-up"'*) ;; *) fail "a feat card did not get the write-up agent: $(tab_argv)" ;; esac
  [ "$(last_call | sed 's/^do tab\.new //' | jq -r '.task')" = "$(first_message ABC-2)" ] ||
    fail "a feat card was not given the write-up's first message: $(last_call)"
  start_logged ABC-2 || fail "the feat card's log does not start with define next: $(log_of ABC-2)"
  [ -z "$(ls -A "$T" 2>/dev/null)" ] || fail "made a task for a plain card: $(ls -A "$T")"
  linear_answers "$(card_answer ABC-3 'Export orders as CSV')"
  "$E" task new demo ABC-3 >/dev/null 2>"$TMP/err" || fail "task new exited non-zero for a card with no type: $(cat "$TMP/err")"
  start_logged ABC-3 || fail "the card with no type's log does not start with define next: $(log_of ABC-3)"
}

# A researched card starts only with the research skill linked, and says so,
# as a write-up does for its own, and with the write-up profile, which it
# runs on now: the research profile is not asked for.
case_task_new_needs_the_research_skill_linked() {
  card_demo; linear_has_card ABC-1 X research
  rm -f "$AG/ocnus-research.md"
  rm "$SK/sdlc-research"
  "$E" task new demo ABC-1 >/dev/null 2>"$TMP/err" && fail "started a researched card with no research skill linked"
  grep -q sdlc-research "$TMP/err" && grep -q 'ocnus update' "$TMP/err" ||
    fail "did not say the research skill is missing: $(cat "$TMP/err")"
  [ "$(tab_calls)" = 0 ] || fail "opened a tab"
  grep -Eq '  new +done' <<< "$(log_of ABC-1)" && fail "recorded a start: $(log_of ABC-1)"
  claude_links_made
  "$E" task new demo ABC-1 --research >/dev/null 2>"$TMP/err" ||
    fail "a researched card needed the research profile: $(cat "$TMP/err")"
}

# A card still typed research has no branch type, so task start refuses it,
# whether Linear's type or --type says so, makes nothing, and says to set a
# type of its own, as define does for a researched card.
case_task_start_refuses_a_card_still_typed_research() {
  task_demo api
  linear_answers "$(card_answer ABC-1 X research)"
  start_refused "type in Linear is 'research', which is not a branch type" ABC-1
  start_refused 'Set its type to feat, fix or chore' ABC-1
  start_refused "'research' is not a branch type" ABC-1 --type research --title X
  unset LINEAR_API_KEY
  start_refused "'research' is not a branch type" ABC-1 --type research --title X
  [ -z "$(git -C "$API" branch --list 'research/*')" ] || fail "made a branch: $(git -C "$API" branch --list)"
}

# --- tasks: throwing a researched card's task away --------------------------

# Record that ABC-1 was closed before it was built, as its agent does once
# the human has closed it: done, with merged next, at the step $1, research
# when none is given, and with closed: $2 when it is given.
card_closed() {
  store_q "insert into handoffs (at, space, card, step, status, next, closed)
    values ('$(date -u +%Y-%m-%dT%H:%M:%SZ)', 'demo', 'ABC-1', '${1:-research}', 'done', 'merged', $(if [ -n "${2:-}" ]; then printf "'%s'" "$2"; else printf null; fi));" >/dev/null
}

# What the research step's runs leave in ABC-1's task, as tests that fail
# and a build do: in api's worktree, a tracked file changed, a file git does
# not track and a build it ignores, and in the task folder, beside the
# worktrees, a file of its own.
runs_leave_files() {
  printf 'build/\n' >> "$API/.git/info/exclude"
  echo changed > "$RT/api/orders.csv"
  (cd "$RT/api" && echo 'not ok 1 - export' > test.log && mkdir -p build && echo x > build/out)
  echo notes > "$RT/notes.txt"
  [ "$(git -C "$RT/api" status --porcelain --ignored | LC_ALL=C sort | tr '\n' ' ')" = ' M orders.csv !! build/ ?? test.log ' ] ||
    fail "the runs did not leave a change, an untracked file and an ignored build: $(git -C "$RT/api" status --porcelain --ignored)"
}

# A commit on origin's default branch that adds orders.csv, so that the
# research task's worktree has a tracked file to change.
origin_has_orders() {
  git clone -q "$API.origin.git" "$TMP/other"
  echo 'id,total' > "$TMP/other/orders.csv"
  git -C "$TMP/other" add orders.csv
  git -C "$TMP/other" -c user.name=t -c user.email=t@t commit -q -m orders
  git -C "$TMP/other" push -q origin main
}

# Once the card is approved, as the agent records it, breakdown done with
# start next, its research task is thrown away whole, before the agent runs
# task start, though the runs left files in it, and the hand-off still
# prints the block alone on stdout. task start then makes the card's task
# under the same name, on its branch. Each repo's own checkout is as it was.
case_approval_throws_the_research_task_away_before_task_start() {
  research_demo api
  local before out row
  origin_has_orders
  "$E" task new demo ABC-1 >/dev/null 2>&1 || fail "task new exited non-zero"
  [ -f "$RT/api/.git" ] || { fail "task new made no task: $(ls -A "$T" 2>&1)"; return; }
  runs_leave_files
  for row in "'research', 'answered', null" "'research', 'done', 'define'" "'define', 'done', 'plan'" \
      "'plan', 'done', 'breakdown'" "'breakdown', 'answered', null"; do
    store_q "insert into handoffs (at, space, card, step, status, next)
      values ('$(date -u +%Y-%m-%dT%H:%M:%SZ)', 'demo', 'ABC-1', $row);" >/dev/null
  done
  before=$(checkout_state "$API")
  unset LINEAR_API_KEY
  out=$(printf 'step: breakdown\nstatus: done\nnext: start\nsummary: Approved as one piece.\n' |
    "$E" task handoff demo ABC-1 2>"$TMP/err") || fail "task handoff exited non-zero: $(cat "$TMP/err")"
  [ "$out" = "$(printf 'step: breakdown\nstatus: done\nnext: start\nsummary: Approved as one piece.')" ] ||
    fail "did not print the block alone on stdout: $out"
  case $(cat "$TMP/err") in
    *"Throwing away ABC-1's task, tasks/abc-1-how-are-orders-exported"*'worktree  api removed'*'folder    tasks/abc-1-how-are-orders-exported removed'*) ;;
    *) fail "did not throw the research task away at the approval: $(cat "$TMP/err")" ;;
  esac
  [ ! -e "$RT" ] || fail "left the research task: $(ls -A "$RT" 2>&1)"
  [ "$(worktrees_of "$API")" = 1 ] || fail "left a worktree: $(git -C "$API" worktree list)"
  [ "$(checkout_state "$API")" = "$before" ] || fail "the repo's own checkout changed: $(checkout_state "$API")"
  linear_has_card ABC-1 'How are orders exported' feat
  "$E" task start demo ABC-1 >"$TMP/out" 2>&1 || fail "task start exited non-zero after the approval: $(cat "$TMP/out")"
  [ "$(git -C "$RT/api" branch --show-current)" = feat/abc-1-how-are-orders-exported ] ||
    fail "task start did not make the card's task on its branch at the research task's name: $(ls -A "$T" 2>&1)"
}

# A research task left at the name the card's task takes, as when it could
# not be thrown away at the approval, makes task start say what it is and
# how to remove it, with nothing made. Anything else there is in the way as
# before.
case_task_start_says_a_research_task_was_left() {
  research_demo api
  local out
  "$E" task new demo ABC-1 >/dev/null 2>&1 || fail "task new exited non-zero"
  [ -f "$RT/api/.git" ] || { fail "task new made no task: $(ls -A "$T" 2>&1)"; return; }
  linear_has_card ABC-1 'How are orders exported' feat
  out=$("$E" task start demo ABC-1 2>&1) && fail "task start exited zero with the research task left: $out"
  case $out in
    *"ABC-1's research task is still at $RT"*'remove it yourself (see guide/tasks/research-cards.md)'*'Nothing was changed.'*) ;;
    *) fail "did not say the research task was left, and what to do: $out" ;;
  esac
  [ -z "$(git -C "$API" branch --list 'feat/*')" ] || fail "made a branch: $(git -C "$API" branch --list)"
  [ "$(worktrees_of "$API")" = 2 ] || fail "changed the worktrees: $(git -C "$API" worktree list)"
  git -C "$API" worktree remove --force "$RT/api" && rm -rf "$RT" && mkdir -p "$RT" || fail "could not put a plain folder there"
  out=$("$E" task start demo ABC-1 2>&1) && fail "task start exited zero with a folder in the way: $out"
  case $out in *"task 'abc-1-how-are-orders-exported' already exists at $RT"*) ;; *) fail "did not say the task's folder is there: $out" ;; esac
}

# Once a researched card has been closed at its research step, task close
# waits for its agent's turn to end, ends the session with /exit and waits
# for its shell, then throws the card's task away before it closes the tab:
# each worktree, though the agent's runs left files in it, changed,
# untracked and ignored, then the links and the folder, with what the runs
# left there. No worktree or branch is left in a repo, each repo's own
# checkout is as it was, and nothing is asked of the rest.
case_task_close_throws_a_research_task_away() {
  research_demo api web
  local before out
  origin_has_orders
  "$E" task new demo ABC-1 >/dev/null 2>&1 || fail "task new exited non-zero"
  [ -f "$RT/api/.git" ] && [ -f "$RT/web/.git" ] || { fail "task new made no task: $(ls -A "$T" 2>&1)"; return; }
  before=$(checkout_state "$API")$(checkout_state "$WEB")
  runs_leave_files
  card_closed
  stub_sleep
  core_terminals ABC-1:t1 ABC-2:t2
  herdr_tabs ABC-1:t1 ABC-2:t2
  close_term t1 working; close_term t1 done after-wait; close_term t1 shell after-send; close_term t2 done
  app_in_hc_log
  : > "$TMP/hc-calls.log"
  out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-1 2>&1) || fail "task close exited non-zero: $out"
  [ "$(close_order)" = 'get t1 --json
wait t1
get t1 --json
send t1 /exit
get t1 --json
app do tab.close {"id":"tb-ABC-1"}
kill t1' ] || fail "did not wait for the turn, send /exit, wait for the shell, then close the tab: $(close_order)"
  case $out in
    *'/exit'*"Throwing away ABC-1's task, tasks/abc-1-how-are-orders-exported"*'worktree  api removed'*'worktree  web removed'*'folder    tasks/abc-1-how-are-orders-exported removed'*'closing ABC-1'*"Put away ABC-1's research session") ;;
    *) fail "did not end the agent, then throw the task away, then close the tab: $out" ;;
  esac
  [ ! -e "$RT" ] || fail "left the task: $(ls -A "$RT" 2>&1)"
  [ "$(worktrees_of "$API")" = 1 ] && [ "$(worktrees_of "$WEB")" = 1 ] ||
    fail "left a worktree: $(git -C "$API" worktree list; git -C "$WEB" worktree list)"
  [ -z "$(git -C "$API" worktree prune --dry-run -v 2>&1)" ] || fail "left git a record of a worktree: $(git -C "$API" worktree prune --dry-run -v 2>&1)"
  [ "$(checkout_state "$API")$(checkout_state "$WEB")" = "$before" ] ||
    fail "a repo's own checkout, or a branch here or on origin, changed: $(checkout_state "$API")$(checkout_state "$WEB")"
  ! grep -Eq '^(wait|send|kill) t2' "$TMP/hc-calls.log" || fail "asked something of another card's tab: $(hc_calls)"
}

# With no tab of the card's open, as when its agent was put away already,
# task close throws a closed researched card's task away at once, with the
# links of a space with no repos. A researched card that has not been
# closed keeps its task, and so does a card of any other type, such as one
# whose task task start made: task close only puts their sessions away.
case_task_close_throws_an_ended_task_away_with_no_tab() {
  research_demo
  local out before
  "$E" task new demo ABC-1 >/dev/null 2>&1 || fail "task new exited non-zero"
  [ "$(jq -r .folder <<< "$(last_call | sed 's/^do tab\.new //')")" = "$P/demo" ] || fail "the tab is not in the space's folder: $(last_call)"
  is_link_to "$RT/CLAUDE.md" ../../SPACE.md && is_link_to "$RT/AGENTS.md" ../../SPACE.md ||
    fail "the space's doc is not linked in a task of no repos: $(ls -lA "$RT" 2>&1)"
  stub_sleep; core_terminals; herdr_tabs
  store_q "insert into handoffs (at, space, card, step, status, question, options)
    values ('$(date -u +%Y-%m-%dT%H:%M:%SZ)', 'demo', 'ABC-1', 'research', 'needs-human', 'Which things?', 'all of them | look further');" >/dev/null
  before=$(machine_snapshot)
  out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-1 2>&1) || fail "task close exited non-zero: $out"
  [ "$(machine_snapshot)" = "$before" ] || fail "changed the machine for a researched card that is not closed: $out"
  card_closed
  out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-1 2>&1) || fail "task close exited non-zero for a closed card: $out"
  case $out in *'Nothing to put away'*"Throwing away ABC-1's task"*'removed'*) ;; *) fail "did not say it threw the task away: $out" ;; esac
  [ ! -e "$RT" ] || fail "left the task: $(ls -A "$RT" 2>&1)"
  out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-1 2>&1) || fail "task close exited non-zero with nothing left: $out"
  case $out in *'Throwing'*) fail "threw away a task that is not there: $out" ;; esac
  make_git_repo "$HOME/Dev/api"
  space_repo_made demo "$HOME/Dev/api"
  linear_answers "$(card_answer ABC-2 Y feat)"
  "$E" task start demo ABC-2 >/dev/null 2>&1 || fail "task start exited non-zero"
  store_q "insert into handoffs (at, space, card, step, status, next)
    values ('$(date -u +%Y-%m-%dT%H:%M:%SZ)', 'demo', 'ABC-2', 'pr', 'done', 'merged');" >/dev/null
  out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-2 2>&1) || fail "task close exited non-zero for a feat card: $out"
  [ -d "$T/abc-2-y/api" ] || fail "threw away a feat card's task: $out"
}

# A researched card the human closed at define, plan or breakdown, as done
# or canceled, has its research task thrown away the same way as one closed
# at research, here at once with no tab of the card's open, though the
# agent's runs left files in it: its session is the research session, as
# its new row says, until it is approved. No worktree or branch is left in
# the repo, and its own checkout is as it was.
case_task_close_throws_a_research_task_away_at_any_write_up_step() {
  research_demo api
  local out before step closed
  origin_has_orders
  for step in define plan breakdown research; do
    for closed in done canceled; do
      "$E" task new demo ABC-1 >/dev/null 2>&1 || { fail "task new exited non-zero at $step $closed"; continue; }
      [ -f "$RT/api/.git" ] || { fail "task new made no task at $step $closed: $(ls -A "$T" 2>&1)"; continue; }
      before=$(checkout_state "$API")
      runs_leave_files
      stub_sleep; core_terminals; herdr_tabs
      card_closed "$step" "$closed"
      out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-1 2>&1) || fail "task close exited non-zero at $step $closed: $out"
      case $out in
        *"no research tab named ABC-1"*"Throwing away ABC-1's task, tasks/abc-1-how-are-orders-exported"*'worktree  api removed'*'folder    tasks/abc-1-how-are-orders-exported removed'*) ;;
        *) fail "did not throw the task away of a card closed at $step as $closed: $out" ;;
      esac
      [ ! -e "$RT" ] || fail "left the task at $step $closed: $(ls -A "$RT" 2>&1)"
      [ "$(worktrees_of "$API")" = 1 ] || fail "left a worktree at $step $closed: $(git -C "$API" worktree list)"
      [ "$(checkout_state "$API")" = "$before" ] || fail "the repo's own checkout changed at $step $closed: $(checkout_state "$API")"
      rm -f "$API/.git/info/exclude"
      store_q "delete from handoffs where card = 'ABC-1';" >/dev/null
    done
  done
}

# A worktree in the task that is not as task new made it, here one the
# agent put on a branch, which may hold work and would be left behind, keeps
# the whole task, which task close names, with why: the tab still closes,
# and it fails.
case_task_close_keeps_a_research_task_on_a_branch() {
  research_demo api web
  local out
  "$E" task new demo ABC-1 >/dev/null 2>&1 || fail "task new exited non-zero"
  git -C "$RT/web" checkout -q -b mine || fail "could not put web's worktree on a branch"
  echo mine > "$RT/api/notes.txt"
  card_closed
  stub_sleep
  core_terminals ABC-1:t1; herdr_tabs ABC-1:t1; close_term t1 shell
  app_in_hc_log
  out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-1 2>&1) && fail "task close exited zero with the task left: $out"
  case $out in
    *"tasks/abc-1-how-are-orders-exported, was not thrown away"*'web: it is on the branch mine'*'closing ABC-1'*'remove it yourself'*) ;;
    *) fail "did not say why it kept the task, close the tab, then say what to do: $out" ;;
  esac
  [ -f "$RT/api/notes.txt" ] && [ -f "$RT/web/.git" ] || fail "removed part of the task: $(ls -A "$RT" 2>&1)"
  [ "$(worktrees_of "$API")" = 2 ] && [ "$(worktrees_of "$WEB")" = 2 ] || fail "removed a worktree"
  grep -qxF 'app do tab.close {"id":"tb-ABC-1"}' "$TMP/hc-calls.log" || fail "did not close the tab: $(hc_calls)"
}
