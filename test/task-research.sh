# Tests for a research card: the research agent `task new` starts in a task
# of detached worktrees, and `task close` throwing that task away once the
# card has ended. Sourced by test/run.sh.

# What the task areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/task.sh"

# --- tasks: a research card -------------------------------------------------

# The first message task new gives the research agent for the card $1.
research_message() { sed -e "s/{card}/$1/g" -e "s/{space}/demo/g" "$REPO/prompts/task-research.md"; }

# What a repo's own checkout, at $1, and its origin show: the checkout's
# branch and its status, and each branch of the checkout's and of the
# origin's with its commit, so that a branch made, a commit or a push shows.
checkout_state() {
  printf '%s\n' "$(branch_of "$1")" "$(git -C "$1" status --porcelain)" \
    "$(git -C "$1" for-each-ref --format='%(refname) %(objectname)' refs/heads)" \
    "$(git -C "$1.origin.git" for-each-ref --format='%(refname) %(objectname)')"
}

# A card typed research gets the research agent in place of the write-up
# agent: in the tab named after the card, in the card's task, in the
# worktree of the space's one repo, with the research profile on the
# research profile's model and effort, set with `profile set research`,
# never the write-up's or the build's, and the research first message, which
# names sdlc-research and none of the other steps' skills. Its session is a
# write-up session, and its log starts with research next. Claude Code asks
# once to trust the repo, as in any task of one repo.
case_task_new_starts_a_research_agent() {
  research_demo api
  local mcp="--mcp-config=$REPO/agents/linear-mcp.json" call task skill
  "$E" profile set research model sonnet >/dev/null && "$E" profile set research effort high >/dev/null &&
    "$E" profile set write-up model fable >/dev/null && "$E" profile set write-up effort medium >/dev/null &&
    "$E" profile set build model haiku >/dev/null && "$E" profile set build effort low >/dev/null ||
    fail "could not set the profiles"
  "$E" task new demo ABC-1 >"$TMP/out" 2>&1 || fail "task new exited non-zero: $(cat "$TMP/out")"
  [ "$(tab_calls)" = 1 ] || fail "expected one tab, got $(tab_calls)"
  call=$(last_call | sed 's/^do tab\.new //')
  [ "$(jq -r '.name + " " + .folder' <<< "$call")" = "ABC-1 $RT/api" ] ||
    fail "the tab is not ABC-1 in the worktree of api in the card's task: $call"
  [ "$(tab_argv)" = "[\"env\",\"-u\",\"ANTHROPIC_API_KEY\",\"-u\",\"ANTHROPIC_AUTH_TOKEN\",\"claude\",\"--agent=ocnus-research\",\"--strict-mcp-config\",\"$mcp\",\"--model=sonnet\",\"--effort=high\",$(usage_settings_json demo ABC-1 write-up subscription)]" ] ||
    fail "the research agent did not start with its profile on the research profile's sonnet at high: $(tab_argv)"
  [ "$(sessions_of ABC-1)" = "write-up claude $(cat "$TMP/tab-session")" ] ||
    fail "the agent's session is not recorded as a write-up session: $(sessions_of ABC-1)"
  task=$(jq -r '.task' <<< "$call")
  [ "$task" = "$(research_message ABC-1)" ] || fail "the first message is not the research one: $task"
  case $task in *'Linear card ABC-1 '*sdlc-research*) ;; *) fail "the first message does not name the card and sdlc-research: $task" ;; esac
  for skill in sdlc-define sdlc-plan sdlc-breakdown sdlc-refresh sdlc-build sdlc-review sdlc-pr; do
    case $task in *"$skill"*) fail "the first message names $skill: $task" ;; esac
  done
  grep -Eq '  new +done, then research$' <<< "$(log_of ABC-1)" ||
    fail "the log does not start with research next: $(log_of ABC-1)"
  case $(cat "$TMP/out") in
    *'writes the card up'*) fail "said the card is written up: $(cat "$TMP/out")" ;;
    *"Making task 'abc-1-how-are-orders-exported' for ABC-1"*'worktree  api (from origin/main)'*'Started ABC-1 '*'asks you'*) ;;
    *) fail "did not say it made the card's task, that the card started and that its agent asks: $(cat "$TMP/out")" ;;
  esac
  case $(cat "$TMP/out") in *'whether to trust api'*) ;; *) fail "did not say Claude Code may ask to trust api: $(cat "$TMP/out")" ;; esac
}

# A research card's task is made as `task start` makes one, from the latest
# default branch, but on no branch: a worktree of each of the space's repos,
# detached at origin's default branch, and with several repos the space's
# doc linked in the folder above them, where the tab starts, here in
# herdr-core, with the app closed. What the agent's runs leave in a
# worktree, such as a test's output and a build, leaves each repo's own
# checkout as it was, with its branch, status and branches, and no branch is
# made, here or on origin.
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
  [ "$(hc_run_opts | jq -r '.[(index("--cwd") + 1)]')" = "$RT" ] || fail "the tab does not start in the task's folder: $(hc_run_opts)"
  [ "$(hc_run_label ocnus.tab)" = ABC-1 ] || fail "the tab is not named after the card: $(hc_run_opts)"
  # The agent runs a test that fails, which writes what it found, and a build.
  (cd "$RT/api" && sh -c 'echo "not ok 1 - export" > test.log; mkdir -p build && echo x > build/out; exit 1') && :
  [ -f "$RT/api/test.log" ] || fail "the test's output is not in the worktree"
  [ "$(checkout_state "$API")$(checkout_state "$WEB")" = "$before" ] ||
    fail "a repo's own checkout, or a branch here or on origin, changed: $(checkout_state "$API")$(checkout_state "$WEB")"
}

# A card has one task. While a research card's task is there, whether its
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
# tasks is its task to task new on a research card. A plain file, a link to
# a folder and a link that leads nowhere each stop it, naming the path,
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
  cat > "$TMP/bin/herdr-app" <<'EOF'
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

# A card of any other type, or with no type, is written up as before, with a
# key saved and Linear asked.
case_task_new_writes_up_a_card_of_another_type() {
  card_demo; linear_has_card ABC-1 'Export orders as CSV' feat
  "$E" task new demo ABC-1 >/dev/null 2>"$TMP/err" || fail "task new exited non-zero: $(cat "$TMP/err")"
  case $(tab_argv) in *'"--agent=ocnus-write-up"'*) ;; *) fail "a feat card did not get the write-up agent: $(tab_argv)" ;; esac
  [ "$(last_call | sed 's/^do tab\.new //' | jq -r '.task')" = "$(first_message ABC-1)" ] ||
    fail "a feat card was not given the write-up's first message: $(last_call)"
  start_logged ABC-1 || fail "the feat card's log does not start with define next: $(log_of ABC-1)"
  linear_answers "$(card_answer ABC-2 'Export orders as CSV')"
  "$E" task new demo ABC-2 >/dev/null 2>"$TMP/err" || fail "task new exited non-zero for a card with no type: $(cat "$TMP/err")"
  case $(tab_argv) in *'"--agent=ocnus-write-up"'*) ;; *) fail "a card with no type did not get the write-up agent: $(tab_argv)" ;; esac
  start_logged ABC-2 || fail "the card with no type's log does not start with define next: $(log_of ABC-2)"
  [ "$(curl_count)" = 2 ] || fail "asked Linear $(curl_count) times for two cards"
}

# A research card starts only with the research skill and profile linked, and
# says so, as a write-up does for its own.
case_task_new_needs_the_research_skill_and_profile_linked() {
  card_demo; linear_has_card ABC-1 X research
  rm "$AG/ocnus-research.md"
  "$E" task new demo ABC-1 >/dev/null 2>"$TMP/err" && fail "started a research card with no research profile linked"
  grep -q ocnus-research "$TMP/err" && grep -q 'ocnus update' "$TMP/err" ||
    fail "did not say the research profile is missing: $(cat "$TMP/err")"
  "$E" install >/dev/null
  rm "$SK/sdlc-research"
  "$E" task new demo ABC-1 >/dev/null 2>"$TMP/err" && fail "started a research card with no research skill linked"
  grep -q sdlc-research "$TMP/err" && grep -q 'ocnus update' "$TMP/err" ||
    fail "did not say the research skill is missing: $(cat "$TMP/err")"
  [ "$(tab_calls)" = 0 ] || fail "opened a tab"
  start_logged ABC-1 && fail "recorded a write-up's start"
  grep -Eq '  new +done' <<< "$(log_of ABC-1)" && fail "recorded a start: $(log_of ABC-1)"
  return 0
}

# A research card has no branch: task new makes its task, on no branch. So
# task start refuses it, whether Linear or --type says research, makes
# nothing, and says to start it with task new.
case_task_start_refuses_a_research_card() {
  task_demo api
  linear_answers "$(card_answer ABC-1 X research)"
  start_refused 'ABC-1 is a research card' ABC-1
  start_refused 'ocnus task new demo ABC-1' ABC-1
  start_refused 'ocnus task new demo ABC-1' ABC-1 --type research --title X
  unset LINEAR_API_KEY
  start_refused 'ocnus task new demo ABC-1' ABC-1 --type research --title X
  [ -z "$(git -C "$API" branch --list 'research/*')" ] || fail "made a branch: $(git -C "$API" branch --list)"
}

# --- tasks: throwing a research card's task away ----------------------------

# Record that ABC-1 has ended, as its agent does once the human has closed
# it: research done, with merged next, now its latest hand-off.
research_ends() {
  store_q "insert into handoffs (at, space, card, step, status, next)
    values ('$(date -u +%Y-%m-%dT%H:%M:%SZ)', 'demo', 'ABC-1', 'research', 'done', 'merged');" >/dev/null
}

# What the research agent's runs leave in ABC-1's task, as tests that fail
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

# Once a research card has ended, task close waits for its agent's turn to
# end, ends the session with /exit and waits for its shell, then throws the
# card's task away before it closes the tab: each worktree, though the
# agent's runs left files in it, changed, untracked and ignored, then the
# links and the folder, with what the runs left there. No worktree or branch
# is left in a repo, each repo's own checkout is as it was, and nothing is
# asked of the rest.
case_task_close_throws_a_research_task_away() {
  research_demo api web
  local before out
  git clone -q "$API.origin.git" "$TMP/other"
  echo 'id,total' > "$TMP/other/orders.csv"
  git -C "$TMP/other" add orders.csv
  git -C "$TMP/other" -c user.name=t -c user.email=t@t commit -q -m orders
  git -C "$TMP/other" push -q origin main
  "$E" task new demo ABC-1 >/dev/null 2>&1 || fail "task new exited non-zero"
  [ -f "$RT/api/.git" ] && [ -f "$RT/web/.git" ] || { fail "task new made no task: $(ls -A "$T" 2>&1)"; return; }
  before=$(checkout_state "$API")$(checkout_state "$WEB")
  runs_leave_files
  research_ends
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
# task close throws an ended research card's task away at once, with the
# links of a space with no repos. A research card that has not ended keeps
# its task, and so does a card of any other type, such as one whose task
# task start made: task close only puts their sessions away.
case_task_close_throws_an_ended_task_away_with_no_tab() {
  research_demo
  local out before
  "$E" task new demo ABC-1 >/dev/null 2>&1 || fail "task new exited non-zero"
  [ "$(jq -r .folder <<< "$(last_call | sed 's/^do tab\.new //')")" = "$RT" ] || fail "the tab is not in the task's folder: $(last_call)"
  is_link_to "$RT/CLAUDE.md" ../../SPACE.md && is_link_to "$RT/AGENTS.md" ../../SPACE.md ||
    fail "the space's doc is not linked in a task of no repos: $(ls -lA "$RT" 2>&1)"
  stub_sleep; core_terminals; herdr_tabs
  store_q "insert into handoffs (at, space, card, step, status, question, options)
    values ('$(date -u +%Y-%m-%dT%H:%M:%SZ)', 'demo', 'ABC-1', 'research', 'needs-human', 'Close it?', 'close it | look further');" >/dev/null
  before=$(machine_snapshot)
  out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-1 2>&1) || fail "task close exited non-zero: $out"
  [ "$(machine_snapshot)" = "$before" ] || fail "changed the machine for a research card that has not ended: $out"
  research_ends
  out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-1 2>&1) || fail "task close exited non-zero for an ended card: $out"
  case $out in *'Nothing to put away'*"Throwing away ABC-1's task"*'removed'*) ;; *) fail "did not say it threw the task away: $out" ;; esac
  [ ! -e "$RT" ] || fail "left the task: $(ls -A "$RT" 2>&1)"
  out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-1 2>&1) || fail "task close exited non-zero with nothing left: $out"
  case $out in *'Throwing'*) fail "threw away a task that is not there: $out" ;; esac
  make_git_repo "$HOME/Dev/api"
  "$E" space add demo "$HOME/Dev/api" >/dev/null
  linear_answers "$(card_answer ABC-2 Y feat)"
  "$E" task start demo ABC-2 >/dev/null 2>&1 || fail "task start exited non-zero"
  store_q "insert into handoffs (at, space, card, step, status, next)
    values ('$(date -u +%Y-%m-%dT%H:%M:%SZ)', 'demo', 'ABC-2', 'pr', 'done', 'merged');" >/dev/null
  out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-2 2>&1) || fail "task close exited non-zero for a feat card: $out"
  [ -d "$T/abc-2-y/api" ] || fail "threw away a feat card's task: $out"
}

# A research card the human canceled ends as one they closed as done does,
# research done with merged next, with closed: canceled on the row: task
# close throws its task away the same way, here at once with no tab of the
# card's open, though the agent's runs left files in it. No worktree or
# branch is left in the repo, and its own checkout is as it was. Before this
# change no block could say canceled, so no such row was recorded.
case_task_close_throws_a_canceled_research_task_away() {
  research_demo api
  local out before
  git clone -q "$API.origin.git" "$TMP/other"
  echo 'id,total' > "$TMP/other/orders.csv"
  git -C "$TMP/other" add orders.csv
  git -C "$TMP/other" -c user.name=t -c user.email=t@t commit -q -m orders
  git -C "$TMP/other" push -q origin main
  "$E" task new demo ABC-1 >/dev/null 2>&1 || fail "task new exited non-zero"
  [ -f "$RT/api/.git" ] || { fail "task new made no task: $(ls -A "$T" 2>&1)"; return; }
  before=$(checkout_state "$API")
  runs_leave_files
  stub_sleep; core_terminals; herdr_tabs
  store_q "insert into handoffs (at, space, card, step, status, next, closed)
    values ('$(date -u +%Y-%m-%dT%H:%M:%SZ)', 'demo', 'ABC-1', 'research', 'done', 'merged', 'canceled');" >/dev/null ||
    { fail "could not record the canceled end"; return; }
  out=$(unset HC_TERMINAL_ID; "$E" task close demo ABC-1 2>&1) || fail "task close exited non-zero for a canceled card: $out"
  case $out in
    *'Nothing to put away'*"Throwing away ABC-1's task, tasks/abc-1-how-are-orders-exported"*'worktree  api removed'*'folder    tasks/abc-1-how-are-orders-exported removed'*) ;;
    *) fail "did not throw the canceled card's task away: $out" ;;
  esac
  [ ! -e "$RT" ] || fail "left the task: $(ls -A "$RT" 2>&1)"
  [ "$(worktrees_of "$API")" = 1 ] || fail "left a worktree: $(git -C "$API" worktree list)"
  [ "$(checkout_state "$API")" = "$before" ] || fail "the repo's own checkout, or a branch here or on origin, changed: $(checkout_state "$API")"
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
  research_ends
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
