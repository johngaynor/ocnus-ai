# Tests for the rules hook, cli/agent-rules (rules.sh): what it denies of an
# agent's tool calls, what it tells the agent, and what it lets run. Each
# call is fed to it as Claude Code feeds a PreToolUse hook, with ocnus's env
# file in the case's home. Sourced by test/run.sh.

# --- the rules hook ---------------------------------------------------------

# What cli/agent-rules prints for a call of the tool $1 with the input $2, a
# JSON object, in OUT, and its exit code in CODE. It is told the env file
# is $3, or the one in the case's ocnus folder, and the call is made in the
# folder $4, or /tmp.
rules_on() {
  CODE=0
  OUT=$(jq -cn --arg tool "$1" --argjson in "$2" --arg cwd "${4:-/tmp}" \
    '{session_id: "s1", hook_event_name: "PreToolUse", tool_name: $tool, tool_input: $in, cwd: $cwd}' |
    "$REPO/cli/agent-rules" "${3:-$HOME/.config/ocnus/.env}" 2>&1) || CODE=$?
}
# The same for the Bash command $1, the env file $2, if given, and the
# folder $3, if given.
rules_on_bash() { rules_on Bash "$(jq -cn --arg c "$1" '{command: $c}')" "${2:-}" "${3:-}"; }
# Fail unless the last call was denied, as Claude Code reads a deny, with a
# reason that says $1. $2 names the call.
denied_saying() {
  [ "$CODE" = 0 ] || fail "exited $CODE on $2"
  jq -e --arg why "$1" '.hookSpecificOutput
    | .hookEventName == "PreToolUse" and .permissionDecision == "deny" and (.permissionDecisionReason | contains($why))' \
    <<< "$OUT" >/dev/null 2>&1 || fail "did not deny $2, saying \"$1\": $OUT"
}
# Fail unless the last call, named $1, was let run: nothing printed, and exit 0.
let_run() { [ "$CODE" = 0 ] && [ -z "$OUT" ] || fail "did not let $1 run: exit $CODE, $OUT"; }
# ocnus's env file in the case's ocnus folder, with a key in it.
env_file() {
  mkdir -p "$HOME/.config/ocnus"
  echo 'LINEAR_API_KEY=lin_api_secret' > "$HOME/.config/ocnus/.env"
}
# What the reasons say: that the human merges, that an agent never runs a
# check again, and that the env file is not for agents to read.
HUMAN_MERGES='the human merges'
NOT_AGAIN="never runs a pull request's check again"
NOT_TO_READ='not for agents to read'

# Merging a pull request is denied, with gh pr merge in any form the shell
# runs it, and with gh api's REST merge or GraphQL's mergePullRequest.
case_rules_deny_merging() {
  env_file
  local c
  while IFS= read -r c; do
    rules_on_bash "$c"
    denied_saying "$HUMAN_MERGES" "$c"
  done <<'EOF'
gh pr merge 12
gh pr merge --squash 12
cd api && gh pr merge 12
GH_REPO=o/r gh pr merge 1
echo "$(gh pr merge 1)"
echo `gh pr merge 1`
bash -c 'gh pr merge 1'
eval "gh pr merge 1"
/opt/homebrew/bin/gh pr merge 1
if true; then gh pr merge 1; fi
gh api -X PUT repos/o/r/pulls/12/merge
gh api -iX PUT repos/o/r/pulls/12/merge
gh api repos/o/r/pulls/12/merge -f merge_method=squash
gh api graphql -f query='mutation { mergePullRequest(input: {pullRequestId: "PR_1"}) { clientMutationId } }'
EOF
}

# Turning on auto-merge is denied, for one pull request and for the repo.
case_rules_deny_auto_merge() {
  env_file
  local c
  while IFS= read -r c; do
    rules_on_bash "$c"
    denied_saying "$HUMAN_MERGES" "$c"
    denied_saying 'auto-merge' "$c"
  done <<'EOF'
gh pr merge --auto 12
gh repo edit --enable-auto-merge
gh api graphql -f query='mutation { enablePullRequestAutoMerge(input: {pullRequestId: "PR_1"}) { clientMutationId } }'
gh api -X PATCH repos/o/r -F allow_auto_merge=true
EOF
}

# Merging a merge request on GitLab is denied, with glab mr merge, or its
# alias accept, with any flags and in any form the shell runs it, and with
# glab api's REST merge or GraphQL's mergeRequestAccept, its endpoint read as
# GitLab routes it: with a format such as .json, a %XX, or a / doubled or at
# its end.
case_rules_deny_glab_merging() {
  env_file
  local c
  while IFS= read -r c; do
    rules_on_bash "$c"
    denied_saying "$HUMAN_MERGES" "$c"
  done <<'EOF'
glab mr merge 12
glab mr merge --auto-merge=false --squash 12
glab mr accept 12
glab mr merge -R g/p 12
glab mr -R g/p merge 12
cd api && glab mr merge 12
/opt/homebrew/bin/glab mr merge 1
bash -c 'glab mr merge 1'
eval "glab mr merge 1"
glab api -X PUT projects/:id/merge_requests/12/merge
glab api --method=PUT 'projects/g%2Fp/merge_requests/12/merge' -f squash=true
glab api projects/:id/merge_requests/12/merge -F squash=true
glab api --input body.json /api/v4/projects/7/merge_requests/12/merge
glab api -Xput projects/:id/merge_requests/12/merge
glab api -iXPUT projects/:id/merge_requests/12/merge
glab api -iX PUT projects/:id/merge_requests/12/merge
glab api -X=PUT projects/:id/merge_requests/12/merge
glab api -X PUT projects/:id/merge_requests/12/merge.json
glab api -X PUT projects/7/merge_requests/12/merg%65
glab api graphql -f query='mutation { mergeRequestAccept(input: {projectPath: "g/p", iid: "12", sha: "abc"}) { errors } }'
glab api 'https://gitlab.com/api/graphql?x=1' -f query='mutation { mergeRequestAccept(input: {projectPath: "g/p", iid: "12", sha: "abc"}) { errors } }'
glab api api/graphql.json -f query='mutation { mergeRequestAccept(input: {projectPath: "g/p", iid: "12", sha: "abc"}) { errors } }'
glab api -X PUT projects/7/merge_requests/12//merge
glab api -X PUT projects/7/merge_requests//12/merge
glab api -X PUT projects/7/merge_requests/12/merge//
glab api -X PUT projects/7/merge_requests/12/merge.json/
glab api -X PUT projects/7/merge_requests/12/merge%2F
glab api -X PUT https://gitlab.com/api/v4/projects/7//merge_requests/12//merge
glab api api/graphql// -f query='mutation { mergeRequestAccept(input: {projectPath: "g/p", iid: "12", sha: "abc"}) { errors } }'
glab api https://gitlab.com//api//graphql -f query='mutation { mergeRequestAccept(input: {projectPath: "g/p", iid: "12", sha: "abc"}) { errors } }'
EOF
}

# Turning on auto-merge with a push to GitLab is denied: git push with the
# push option merge_request.auto_merge or merge_request.merge_when_pipeline_succeeds,
# in every form git takes a push option, and as GitLab reads one: with mr
# for merge_request, and spaces around its parts.
case_rules_deny_gitlab_auto_merge() {
  env_file
  local c
  while IFS= read -r c; do
    rules_on_bash "$c"
    denied_saying "$HUMAN_MERGES" "$c"
    denied_saying 'auto-merge' "$c"
  done <<'EOF'
git push -o merge_request.auto_merge
git push -o mr.auto_merge
git push -o mr.merge_when_pipeline_succeeds
git push -o 'merge_request.auto_merge '
git push -o ' mr . auto_merge = true'
git push -o merge_request.create -o merge_request.merge_when_pipeline_succeeds origin feat/x
git push --push-option=merge_request.auto_merge
git push --push-option merge_request.merge_when_pipeline_succeeds
git push -omerge_request.auto_merge
git push -fo merge_request.auto_merge
git push -uomerge_request.auto_merge origin feat/x
git push --push-opt=merge_request.auto_merge
git push --pu merge_request.auto_merge
git push origin feat/x -o merge_request.auto_merge=true
git -C ../web push -o merge_request.auto_merge
git -c core.quotepath=off --no-pager push -o merge_request.auto_merge
cd web && git push -o merge_request.auto_merge
EOF
}

# Calls that only come near the GitLab rules run: reading a merge request,
# opening one, reading one, asking whether it merged or changing its title
# with glab api, a note that names mergeRequestAccept, reading a pipeline,
# its jobs and its log, a plain push, a push
# with any other push option or with the words after --, and a search for
# the words.
case_rules_let_gitlab_near_misses_run() {
  env_file
  local c
  while IFS= read -r c; do
    rules_on_bash "$c"
    let_run "$c"
  done <<'EOF'
glab mr view 12
glab mr create --fill
glab mr list --merged
glab api projects/:id/merge_requests/12
glab api projects/:id/merge_requests/12/merge
glab api -X GET projects/:id/merge_requests/12/merge
glab api -iX GET projects/:id/merge_requests/12/merge
glab api -X=GET projects/:id/merge_requests/12/merge
glab api projects/7/merge_requests/12//merge/
glab api -X PUT projects/7/merge_requests/12// -f title=x
glab api -X POST projects/:id/merge_requests/12/notes -f body=mergeRequestAccept
glab api projects/:id/merge_requests/12/merge_ref
glab api graphql -f query='query { project(fullPath: "g/p") { mergeRequest(iid: "12") { state } } }'
glab ci view
glab ci trace 12
glab ci status
glab ci list
glab schedule list
glab api projects/7/jobs/12/retry
glab api -X GET projects/7/pipelines/9/retry
glab api projects/7/pipelines
glab api projects/7/pipeline
glab api projects/7/merge_requests/12/pipelines
glab api projects/7/pipeline_schedules/3
glab api graphql -f query='query { project(fullPath: "g/p") { pipeline(iid: "9") { status } } }'
grep -rn 'glab ci retry' skills
git push
git push -u origin feat/lab-1-x
git push -o merge_request.create -o merge_request.target=main
git push -o ci.skip
git push -o mr.create -o mr.target=main
git push -o merge_request.title=auto_merge
git push --porcelain origin feat/x
git push origin -- -o merge_request.auto_merge
git log --grep merge_request.auto_merge
git commit -m 'never git push -o merge_request.auto_merge'
grep -rn 'glab mr merge' skills
EOF
}

# Running a pull request's check again, or starting a run that may hold one,
# is denied, on GitHub and on GitLab: gh run rerun, gh workflow run, glab ci
# retry, run, push, run-trig or trigger, and glab schedule run, with any
# flags and in any form the shell runs them, gh api and glab api on a path that starts a run, a pipeline or
# a job, by any method but GET, and GraphQL's mutations that do.
case_rules_deny_running_a_check_again() {
  env_file
  local c
  while IFS= read -r c; do
    rules_on_bash "$c"
    denied_saying "$NOT_AGAIN" "$c"
  done <<'EOF'
gh run rerun 123
gh run rerun 123 --failed
gh run rerun --job 456
gh run rerun -dj 456
gh -R o/r run rerun 123
gh run -R o/r rerun 123 --failed
cd api && gh run rerun 123
env GH_REPO=o/r gh run rerun 1
bash -c 'gh run rerun 1 --failed'
eval "gh run rerun 1"
echo "$(gh run rerun 1)"
/opt/homebrew/bin/gh run rerun 1
gh api -X POST repos/o/r/actions/runs/1/rerun
gh api -XPOST repos/o/r/actions/runs/1/rerun-failed-jobs
gh api -iXPOST /repos/o/r/actions/runs/1/rerun
gh api --method=POST repos/o/r/actions/jobs/2/rerun
gh api repos/o/r/actions/jobs/2/rerun -F enable_debug_logging=true
gh api -X POST repos/o/r/check-suites/3/rerequest
gh api -X POST repos/o/r/check-runs/4/rerequest
gh api -X POST repos/o/r/actions/runs/1/approve
gh workflow run tests.yml --ref feat/x
gh workflow run -R o/r tests.yml
gh api -X POST repos/o/r/actions/workflows/tests.yml/dispatches -f ref=feat/x
gh api repos/o/r/dispatches -f event_type=tests
gh api graphql -f query='mutation { rerequestCheckSuite(input: {repositoryId: "R_1", checkSuiteId: "CS_1"}) { clientMutationId } }'
glab ci retry 12
glab ci retry
glab ci run
glab ci run -b main --variables X:1
glab ci create -b main
glab ci run-trig -t tok -b main
glab ci push -b main
glab schedule run 3
glab sched run 3
glab -R g/p schedule run 3
glab ci trigger 12
glab pipeline retry 12
glab pipe run
glab -R g/p ci retry 12
glab ci -R g/p run
cd web && glab ci retry 12
bash -c 'glab ci run'
glab api -X POST projects/:id/jobs/12/retry
glab api -XPOST projects/7/pipelines/9/retry
glab api --method=POST 'projects/g%2Fp/pipelines/9/retry'
glab api -X POST projects/7//jobs/12/retry/
glab api -X POST projects/7/jobs/12/retry.json
glab api projects/7/pipeline -f ref=main
glab api -X POST 'projects/7/pipeline?ref=main'
glab api -X POST https://gitlab.com/api/v4/projects/7/pipeline
glab api projects/7/trigger/pipeline -f ref=main -f token=x
glab api -X POST projects/7/merge_requests/12/pipelines
glab api -X POST projects/7/pipeline_schedules/3/play
glab api -X POST projects/7/jobs/12/play
glab api graphql -f query='mutation { pipelineRetry(input: {id: "gid://gitlab/Ci::Pipeline/9"}) { errors } }'
glab api graphql -f query='mutation { jobRetry(input: {id: "gid://gitlab/Ci::Build/12"}) { errors } }'
glab api graphql -f query='mutation { jobPlay(input: {id: "gid://gitlab/Ci::Build/12"}) { errors } }'
glab api graphql -f query='mutation { pipelineSchedulePlay(input: {id: "gid://gitlab/Ci::PipelineSchedule/3"}) { errors } }'
EOF
}

# Reading ocnus's env file is denied: with Read or Grep on it, and with a
# command that names it by its full path, with ~, with $HOME or with
# ${HOME}, with . and .. in it or through a link.
case_rules_deny_reading_the_env_file() {
  env_file
  local f=$HOME/.config/ocnus/.env c
  rules_on Read "$(jq -cn --arg f "$f" '{file_path: $f}')"
  denied_saying "$NOT_TO_READ" "Read on the env file"
  rules_on Grep "$(jq -cn --arg f "$f" '{pattern: "KEY", path: $f}')"
  denied_saying "$NOT_TO_READ" "Grep on the env file"
  ln -s "$f" "$TMP/key-link"
  while IFS= read -r c; do
    rules_on_bash "$c"
    denied_saying "$NOT_TO_READ" "$c"
  done <<EOF
cat ~/.config/ocnus/.env
cat "\$HOME/.config/ocnus/.env"
source \${HOME}/.config/ocnus/.env
cat ~/.config/ocnus/../ocnus/.env
cat $f
grep KEY < ~/.config/ocnus/.env
cat $TMP/key-link
EOF
}

# The env file is the one the hook is told of, so a folder that OCNUS_HOME
# names has its .env guarded too, by its path and as $OCNUS_HOME/.env.
case_rules_guard_the_env_file_ocnus_home_names() {
  local f=$TMP/elsewhere/.env
  mkdir -p "$TMP/elsewhere"
  echo 'LINEAR_API_KEY=lin_api_secret' > "$f"
  rules_on Read "$(jq -cn --arg f "$f" '{file_path: $f}')" "$f"
  denied_saying "$NOT_TO_READ" "Read on the env file OCNUS_HOME names"
  rules_on_bash "cat $f" "$f"
  denied_saying "$NOT_TO_READ" "cat on the env file OCNUS_HOME names"
  # shellcheck disable=SC2016
  rules_on_bash 'cat "$OCNUS_HOME/.env"' "$f"
  # shellcheck disable=SC2016
  denied_saying "$NOT_TO_READ" 'cat "$OCNUS_HOME/.env"'
}

# Calls that only come near the rules run: reading a pull request, opening
# one, asking whether one merged, turning auto-merge off, reading a check's
# runs and jobs, searching for the words, a commit or a hand-off whose here-document names them, ocnus's own
# commands, a Read of another file, and input that is not JSON.
case_rules_let_near_misses_run() {
  env_file
  local c heredoc
  while IFS= read -r c; do
    rules_on_bash "$c"
    let_run "$c"
  done <<'EOF'
gh pr view 12
gh pr create --fill
gh api repos/o/r/pulls/12
gh api repos/o/r/pulls/12/merge
gh repo edit --enable-auto-merge=false
gh run view 123
gh run view 123 --log-failed
gh run list --workflow tests.yml
gh run watch 123
gh api repos/o/r/actions/runs/1/rerun
gh api -X GET repos/o/r/actions/runs/1/rerun-failed-jobs
gh api repos/o/r/actions/runs/1/jobs
gh api repos/o/r/check-suites/3
gh workflow list
gh workflow view tests.yml
gh api repos/o/r/actions/workflows/tests.yml/runs
grep -rn 'gh pr merge' skills
grep -rn 'gh run rerun' guide
grep -rn '~/.config/ocnus/.env' cli
ocnus linear read ABC-1
echo done # gh pr merge 12
EOF
  # shellcheck disable=SC2016
  heredoc=$(printf '%s\n' 'git commit -m "$(cat <<'"'EOF'"'' 'docs: never gh pr merge 12' '' 'Nor cat ~/.config/ocnus/.env.' 'EOF' ')"')
  rules_on_bash "$heredoc"
  let_run "a commit whose message names both"
  heredoc=$(printf '%s\n' 'ocnus task handoff demo ABC-1 <<'"'EOF'"'' 'step: pr' 'summary: ran no gh pr merge 12, and read no ~/.config/ocnus/.env' 'EOF')
  rules_on_bash "$heredoc"
  let_run "a hand-off whose here-document names both"
  rules_on Read "$(jq -cn --arg f "$HOME/.config/ocnus/settings.json" '{file_path: $f}')"
  let_run "a Read of another file"
  CODE=0
  OUT=$(printf 'not json' | "$REPO/cli/agent-rules" "$HOME/.config/ocnus/.env" 2>&1) || CODE=$?
  let_run "input that is not JSON"
}

# --- the whole suite --------------------------------------------------------

# The repo of a card's task, in the case's ocnus folder.
TASK_REPO_PATH=.config/ocnus/spaces/demo/tasks/abc-1-x/ocnus
# areas_repo <folder> <areas> [<exit>]: make <folder> a git repo whose
# scripts/test-areas prints <areas> and exits <exit>, or 0, or one with no
# scripts/test-areas when <areas> is -.
areas_repo() {
  mkdir -p "$1/scripts" "$1/test"
  git -C "$1" init -q
  [ "$2" = - ] || printf "#!/bin/sh\necho '%s'\nexit %s\n" "$2" "${3:-0}" | stand_in "$1/scripts/test-areas"
}
# What the reason says: to run the areas scripts/test-areas prints.
RUN_THE_AREAS='scripts/test-areas'

# In a card's task in ocnus's repo, an agent's run of the whole suite is
# denied while scripts/test-areas does not say the change needs every area,
# however the run is started, and the reason names the command to run and
# what it printed: in the task's folder, after a cd into it, and when it
# prints no area at all.
case_rules_deny_a_whole_suite_run_the_change_does_not_need() {
  local repo=$HOME/$TASK_REPO_PATH c
  areas_repo "$repo" 'task-close handoff'
  while IFS= read -r c; do
    rules_on_bash "$c" '' "$repo"
    denied_saying "$RUN_THE_AREAS" "$c"
    denied_saying 'task-close handoff' "$c"
  done <<'EOF'
npm test
npm t
npm run test
npm run-script test
npm test --
npm test --silent
test/run.sh
./test/run.sh
bash test/run.sh
just test
ocnus tests run npm test
ocnus tests run test/run.sh
./cli/ocnus tests run npm test
OCNUS_TEST_JOBS=1 npm test
time npm test
npm test > /tmp/out 2>&1
npm test 2>&1 | tail -5
EOF
  while IFS= read -r c; do
    rules_on_bash "$c" '' "$TMP"
    denied_saying "$RUN_THE_AREAS" "$c"
  done <<EOF
cd $repo && npm test
cd ~/${TASK_REPO_PATH%/*} && cd ocnus && npm test
EOF
  areas_repo "$repo" ''
  rules_on_bash 'npm test' '' "$repo"
  denied_saying 'no area' "npm test when scripts/test-areas prints no area"
}

# What the suite rule lets run: a run that names its areas, in each form the
# whole suite is denied in; the whole suite when scripts/test-areas prints
# all, or fails; a cd out of the task first; and the whole suite outside a
# card's task, or in a task whose repo has no scripts/test-areas, as another
# space's has none.
case_rules_let_test_runs_through() {
  local repo=$HOME/$TASK_REPO_PATH c
  areas_repo "$repo" 'rules'
  while IFS= read -r c; do
    rules_on_bash "$c" '' "$repo"
    let_run "$c"
  done <<'EOF'
npm test -- rules handoff
npm test rules
npm t -- rules
npm run test -- rules
test/run.sh rules
./test/run.sh rules
bash test/run.sh rules
just test rules
ocnus tests run npm test -- rules
OCNUS_TEST_JOBS=1 npm test -- rules
npm install
npm run lint
scripts/test-areas
cd /tmp && npm test
EOF
  areas_repo "$repo" all
  rules_on_bash 'npm test' '' "$repo"
  let_run "npm test when scripts/test-areas prints all"
  areas_repo "$repo" '' 2
  rules_on_bash 'npm test' '' "$repo"
  let_run "npm test when scripts/test-areas fails"
  areas_repo "$TMP/elsewhere/ocnus" 'rules'
  rules_on_bash 'npm test' '' "$TMP/elsewhere/ocnus"
  let_run "npm test outside a card's task"
  repo=$HOME/.config/ocnus/spaces/shop/tasks/abc-2-y/api
  areas_repo "$repo" -
  rules_on_bash 'npm test' '' "$repo"
  let_run "npm test in a task whose repo has no scripts/test-areas"
}
