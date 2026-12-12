# Tests for `ocnus pr`, the commands that the skills and prompts open, read
# and close pull requests with, through the forge layer, in place of the
# host's own command line tool, and that no skill, prompt or skill test names
# that tool. Each case asks the stand-in gh (test/helpers/github.sh). Sourced
# by test/run.sh.

# What the task areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/task.sh"

# Record the repo $1 of ABC-1's task as stacked on the branch $2, with the
# slice below ABC-0, as a stacked start records it, by the CLI's own
# stack_record.
stacked_on() {
  sed '/^# --- the rest of the CLI/,$d' "$E" > "$REPO/cli/head"
  {
    cat "$REPO/cli/head"
    # shellcheck disable=SC2016
    printf 'for part in "$REPO"/cli/lib/*.sh; do . "$part"; done\n'
    printf 'stack_record demo ABC-1 ABC-0 %q %q 0000000\n' "$1" "$2"
  } > "$REPO/cli/call"
  bash "$REPO/cli/call" || fail "could not record ABC-1's $1 as stacked on $2"
}

# --- pr check -----------------------------------------------------------------

# pr check says that gh is signed in, then gives each worktree of the card's
# task, by its folder, with its repo on GitHub and the default branch GitHub
# gives for it, which need not be main.
case_pr_check_names_the_forge_and_each_repo() {
  watch_demo api web
  mkdir -p "$TMP/gh/web"
  echo trunk > "$TMP/gh/web/default"
  local out calls repo
  out=$("$E" pr check demo abc-1 2>&1) || fail "pr check exited non-zero: $out"
  [ "$out" = "forge      GitHub, gh is signed in
api        acme/api, default branch main
web        acme/web, default branch trunk" ] || fail "pr check printed: $out"
  calls=$(gh_calls)
  [ "$(sed -n 1p <<< "$calls")" = 'auth status' ] || fail "pr check did not ask whether gh is signed in first: $calls"
  for repo in api web; do
    grep -qxF "repo view acme/$repo --json defaultBranchRef --jq .defaultBranchRef.name" <<< "$calls" ||
      fail "pr check did not ask GitHub for the default branch of acme/$repo: $calls"
  done
}

# A repo stacked on the slice below's branch gets the newest pull request
# from that branch, the slice below's, or says it has none yet. A repo whose
# base is its default branch, as at the bottom of a stack on GitHub, is not
# stacked on another branch, and GitHub is not asked for one.
case_pr_check_gives_a_stacked_repos_slice_below() {
  watch_demo api docs web
  stacked_on api feat/abc-0-below
  stacked_on docs main
  stacked_on web feat/abc-0-below
  gh_answers api "$(pr_all "$(pr_on feat/abc-0-below "$(pr_answer OPEN https://github.com/acme/api/pull/6 600)")" \
    "$(pr_on feat/abc-1-x "$(pr_answer OPEN "$API_PR" 60)")")"
  local out calls repo
  out=$("$E" pr check demo ABC-1 2>&1) || fail "pr check exited non-zero: $out"
  [ "$out" = "forge      GitHub, gh is signed in
api        acme/api, default branch main, stacked on feat/abc-0-below: https://github.com/acme/api/pull/6
docs       acme/docs, default branch main
web        acme/web, default branch main, stacked on feat/abc-0-below: no pull request yet" ] ||
    fail "pr check printed: $out"
  calls=$(gh_calls)
  grep -qxF 'pr list --repo acme/api --head feat/abc-0-below --state all --limit 1 --json url --jq .[0].url // empty' \
    <<< "$calls" || fail "pr check did not ask for the newest pull request of the slice below's branch: $calls"
  ! grep -qF 'pr list --repo acme/docs' <<< "$calls" || fail "pr check asked for a slice below of a repo on its default branch: $calls"
}

# pr check stops at the first thing that fails, exits 1, and says what to
# run: with gh signed out, gh auth login, before it asks about any repo; with
# no gh, where to get it; for a repo GitHub cannot find, the worktree and
# gh's words; and for a worktree with no origin, how to give it one.
case_pr_check_says_what_to_run_when_github_cannot_be_asked() {
  watch_demo api
  local out
  gh_signed_out
  out=$("$E" pr check demo ABC-1 2>&1) && fail "pr check exited zero with gh signed out: $out"
  case $out in
    *'gh is not signed in to GitHub: You are not logged into any GitHub hosts.'*'Sign in with: gh auth login'*) ;;
    *) fail "pr check does not say gh is signed out and to run gh auth login: $out" ;;
  esac
  case $out in *'gh is signed in'*) fail "pr check printed the forge line with gh signed out: $out" ;; esac
  ! grep -q '^repo view' <<< "$(gh_calls)" || fail "pr check asked about a repo with gh signed out: $(gh_calls)"

  gh_reset
  # Hidden, not only removed: CI's Linux runner has a real gh in /usr/bin.
  hide_cmd gh
  out=$("$E" pr check demo ABC-1 2>&1) && fail "pr check exited zero with no gh: $out"
  case $out in
    *'gh is not installed'*'https://cli.github.com'*'gh auth login'*) ;;
    *) fail "pr check does not say where to get gh: $out" ;;
  esac

  export PATH=$TMP/bin:/usr/bin:/bin
  stub_gh
  gh_repo_unknown api
  out=$("$E" pr check demo ABC-1 2>&1) && fail "pr check exited zero for a repo GitHub cannot find: $out"
  case $out in
    *"api: GitHub could not give the default branch of acme/api: GraphQL: Could not resolve to a Repository with the name 'acme/api'."*) ;;
    *) fail "pr check does not name the worktree and what gh said for a repo GitHub cannot find: $out" ;;
  esac

  git -C "$HOME/Dev/api" remote remove origin
  out=$("$E" pr check demo ABC-1 2>&1) && fail "pr check exited zero for a worktree with no origin: $out"
  case $out in
    *'api: it has no origin'*"git -C $T/abc-1-x/api remote add origin"*) ;;
    *) fail "pr check does not say how to give a worktree with no origin one: $out" ;;
  esac
}

# --- pr open ------------------------------------------------------------------

# pr open opens a pull request from the worktree's branch when it has none
# open, and updates the open one when it has, its title, description and
# base, rather than opening a second, giving the base only when it differs
# from the open one's, since GitHub refuses any change of base on a pull
# request in a stack. It prints the link either way. A closed one does not
# count. No call has --draft.
case_pr_open_opens_one_or_updates_the_open_one() {
  watch_demo api
  local out calls body=$TMP/body.md url=https://github.com/acme/api/pull/1 view
  # shellcheck disable=SC2016
  printf '%s\n' 'Builds ABC-1.' '' 'Names `ocnus pr open` between backticks.' > "$body"
  out=$("$E" pr open demo ABC-1 api --base main --title 'feat: x' --body-file "$body" 2>&1) ||
    fail "pr open exited non-zero: $out"
  [ "$out" = "$url" ] || fail "pr open did not print the new pull request's link: $out"
  calls=$(gh_calls)
  grep -qxF 'pr list --repo acme/api --head feat/abc-1-x --state open --limit 1 --json url --jq .[0].url // empty' \
    <<< "$calls" || fail "pr open did not look for an open pull request on the branch first: $calls"
  grep -qxF "pr create --repo acme/api --base main --head feat/abc-1-x --title feat: x --body-file $body" <<< "$calls" ||
    fail "pr open did not open the pull request with gh pr create: $calls"
  view=$("$E" pr view "$url" --json 2>&1) || fail "pr view exited non-zero: $view"
  [ "$(jq -r '.title' <<< "$view")" = 'feat: x' ] && [ "$(jq -r '.body' <<< "$view")" = "$(cat "$body")" ] &&
    [ "$(jq -r '.base' <<< "$view")" = main ] || fail "the pull request is not as pr open gave it: $view"

  rm -f "$TMP/gh-calls.log"
  printf '%s\n' 'Builds ABC-1, on the slice below.' > "$body"
  out=$("$E" pr open demo ABC-1 api --base feat/abc-0-below --title 'feat: y' --body-file "$body" 2>&1) ||
    fail "pr open of a branch with an open pull request exited non-zero: $out"
  [ "$out" = "$url" ] || fail "pr open did not print the open pull request's link: $out"
  calls=$(gh_calls)
  grep -qxF "pr edit $url --title feat: y --body-file $body --base feat/abc-0-below" <<< "$calls" ||
    fail "pr open did not update the open pull request with gh pr edit: $calls"
  ! grep -q '^pr create' <<< "$calls" || fail "pr open opened a second pull request on the branch: $calls"
  view=$("$E" pr view "$url" --json 2>&1) || fail "pr view exited non-zero: $view"
  [ "$(jq -r '.title' <<< "$view")" = 'feat: y' ] && [ "$(jq -r '.body' <<< "$view")" = 'Builds ABC-1, on the slice below.' ] &&
    [ "$(jq -r '.base' <<< "$view")" = feat/abc-0-below ] || fail "pr open did not update the pull request: $view"

  rm -f "$TMP/gh-calls.log"
  out=$("$E" pr open demo ABC-1 api --base feat/abc-0-below --title 'feat: y2' --body-file "$body" 2>&1) ||
    fail "pr open of an open pull request with the same base exited non-zero: $out"
  [ "$out" = "$url" ] || fail "pr open with the same base did not print the open pull request's link: $out"
  calls=$(gh_calls)
  [ "$(grep '^pr edit' <<< "$calls")" = "pr edit $url --title feat: y2 --body-file $body" ] ||
    fail "pr open gave the base to gh pr edit though it is the open pull request's already: $calls"
  view=$("$E" pr view "$url" --json 2>&1) || fail "pr view exited non-zero: $view"
  [ "$(jq -r '.title' <<< "$view")" = 'feat: y2' ] && [ "$(jq -r '.base' <<< "$view")" = feat/abc-0-below ] ||
    fail "pr open with the same base did not update the title: $view"

  "$E" pr close "$url" >/dev/null 2>&1 || fail "pr close exited non-zero"
  out=$("$E" pr open demo ABC-1 api --base main --title 'feat: z' --body-file "$body" 2>&1) ||
    fail "pr open after a close exited non-zero: $out"
  [ "$out" = https://github.com/acme/api/pull/2 ] || fail "pr open took a closed pull request for an open one: $out"
  ! grep -qF -- '--draft' <<< "$(gh_calls)" || fail "pr open opened a draft: $(gh_calls)"
}

# Fail unless `pr open demo ABC-1` with the arguments after $1 is refused,
# saying $1, before GitHub is asked anything.
open_refused() {
  local want=$1 out
  shift
  rm -f "$TMP/gh-calls.log"
  out=$("$E" pr open demo "$@" 2>&1) && fail "pr open $* exited zero: $out"
  case $out in *"$want"*) ;; *) fail "pr open $* does not say '$want': $out" ;; esac
  [ "$(gh_count)" = 0 ] || fail "pr open $* asked GitHub: $(gh_calls)"
}

# A usage error, a repo the task has no worktree of, or a description that
# cannot be read is refused before GitHub is asked.
case_pr_open_refuses_before_asking_github() {
  watch_demo api
  local body=$TMP/body.md
  echo 'Builds ABC-1.' > "$body"
  open_refused "ABC-1's task has no worktree called 'nope'. Its worktrees: api." ABC-1 nope --base main --title t --body-file "$body"
  open_refused "ABC-1's task has no worktree called '../abc-1-x'." ABC-1 ../abc-1-x --base main --title t --body-file "$body"
  open_refused 'cannot read the description in' ABC-1 api --base main --title t --body-file "$TMP/missing.md"
  open_refused 'pr open needs --base, --title and --body-file' ABC-1 api --base main --body-file "$body"
  open_refused 'unknown option for pr open: --draft' ABC-1 api --base main --title t --body-file "$body" --draft
  open_refused '--title needs a value' ABC-1 api --base main --title
  open_refused "'nope' is not a card ID like ABC-122" nope api --base main --title t --body-file "$body"
}

# --- pr view, diff and close ----------------------------------------------------

# pr view --json gives one shape, whatever the forge: an open, a merged and a
# conflicting pull request, each with its branches and commits. Plain, it
# gives a line each. A link that is not a pull request's is refused before
# GitHub is asked, and one GitHub cannot find fails with what gh said.
case_pr_view_gives_one_shape_for_open_merged_and_conflict() {
  watch_demo api
  local out u=https://github.com/acme/api/pull
  gh_answers api "$(pr_all "$(pr_on feat/abc-1-x "$(pr_answer OPEN "$u/7" 60)")" \
    "$(pr_on feat/abc-2-y "$(pr_answer MERGED "$u/8" 600)")" \
    "$(pr_base feat/abc-0-below "$(pr_on feat/abc-3-z "$(pr_answer OPEN "$u/9" 60 CONFLICTING)")" abc123 |
      jq -c 'map(. + {title: "feat: z", body: "Builds ABC-3."})')")"
  out=$("$E" pr view "$u/7" --json 2>&1) || fail "pr view of an open one exited non-zero: $out"
  [ "$out" = '{"url":"'"$u"'/7","title":"","body":"","base":"main","head":"feat/abc-1-x","state":"open","conflict":false,"commits":["head-of-PR_api_7"]}' ] ||
    fail "pr view --json of an open pull request gave: $out"
  out=$("$E" pr view "$u/8" --json 2>&1) || fail "pr view of a merged one exited non-zero: $out"
  [ "$out" = '{"url":"'"$u"'/8","title":"","body":"","base":"main","head":"feat/abc-2-y","state":"merged","conflict":false,"commits":["head-of-PR_api_8"]}' ] ||
    fail "pr view --json of a merged pull request gave: $out"
  out=$("$E" pr view "$u/9" --json 2>&1) || fail "pr view of a conflicting one exited non-zero: $out"
  [ "$out" = '{"url":"'"$u"'/9","title":"feat: z","body":"Builds ABC-3.","base":"feat/abc-0-below","head":"feat/abc-3-z","state":"open","conflict":true,"commits":["abc123"]}' ] ||
    fail "pr view --json of a conflicting pull request gave: $out"
  grep -qxF "pr view $u/9 --json url,title,body,baseRefName,headRefName,state,mergeable,commits" <<< "$(gh_calls)" ||
    fail "pr view did not ask gh pr view for the fields it gives: $(gh_calls)"
  out=$("$E" pr view "$u/9" 2>&1) || fail "pr view exited non-zero: $out"
  [ "$out" = "$u/9
feat: z
state     open
branches  feat/abc-0-below <- feat/abc-3-z
conflict  yes
commits   1

Builds ABC-3." ] || fail "pr view printed: $out"

  rm -f "$TMP/gh-calls.log"
  out=$("$E" pr view https://github.com/acme/api/issues/9 2>&1) && fail "pr view of an issue exited zero: $out"
  case $out in *"'https://github.com/acme/api/issues/9' is not a link to a pull request on GitHub"*) ;; *) fail "pr view of an issue said: $out" ;; esac
  [ "$(gh_count)" = 0 ] || fail "pr view of an issue asked GitHub: $(gh_calls)"
  out=$("$E" pr view "$u/99" --json 2>&1) && fail "pr view of a pull request GitHub cannot find exited zero: $out"
  case $out in *'Could not resolve to a PullRequest with the number of 99'*) ;; *) fail "pr view of a missing pull request said: $out" ;; esac
}

# pr diff prints the pull request's diff as gh gives it, and fails with gh's
# words for one GitHub cannot find.
case_pr_diff_prints_the_diff() {
  watch_demo api
  local out
  mkdir -p "$TMP/gh/api"
  printf '%s\n' 'diff --git a/x b/x' '--- a/x' '+++ b/x' '@@ -1 +1 @@' '-old' '+new' > "$TMP/gh/api/7.diff"
  out=$("$E" pr diff "$API_PR" 2>&1) || fail "pr diff exited non-zero: $out"
  [ "$out" = "$(cat "$TMP/gh/api/7.diff")" ] || fail "pr diff printed: $out"
  [ "$(gh_calls)" = "pr diff $API_PR" ] || fail "pr diff did not ask gh pr diff alone: $(gh_calls)"
  out=$("$E" pr diff https://github.com/acme/api/pull/99 2>&1) && fail "pr diff of a missing pull request exited zero: $out"
  case $out in *'Could not resolve to a PullRequest with the number of 99'*) ;; *) fail "pr diff of a missing pull request said: $out" ;; esac
}

# pr checks gives the checks on the pull request's newest commit, the newest
# of each name, sorted by name, each with its state and its link: a check run
# that passed, one still running, one skipped, one of a GitHub Actions job
# that failed, with the last 200 lines of the log of its steps that failed,
# as gh run view --log-failed gives it, one whose log gh cannot give, saying
# so, and a check of another app's and a commit status that failed, with
# what GitHub says of them. --json gives the same as one line. A link that is
# not a pull request's is refused before GitHub is asked, and one GitHub
# cannot find fails with what gh said.
case_pr_checks_lists_each_check_and_the_failed_log() {
  watch_demo api
  local out n
  gh_answers api "$(pr_with_checks "$(pr_answer OPEN "$API_PR" 60)" abc123 \
    "$(check_run lint COMPLETED SUCCESS 300 10)" "$(check_run 'shard 1' IN_PROGRESS - 300 11)" \
    "$(check_run 'shard 2' COMPLETED CANCELLED 900 22)" "$(check_run 'shard 2' COMPLETED FAILURE 300 12)" \
    "$(check_run 'shard 3' COMPLETED TIMED_OUT 300 13)" "$(check_run docs COMPLETED SKIPPED 300 14)" \
    "$(check_run review-bot COMPLETED ACTION_REQUIRED 300)" "$(check_status deploy ERROR)")"
  gh_job_log api 12 $(for ((n = 1; n <= 250; n++)); do printf 'line-%s ' "$n"; done)
  out=$("$E" pr checks "$API_PR" --json 2>&1) || fail "pr checks --json exited non-zero: $out"
  [ "$(jq -r '"\(.url) \(.head)"' <<< "$out")" = "$API_PR abc123" ] || fail "pr checks --json gave another pull request: $out"
  [ "$(jq -r '.checks[] | "\(.name)|\(.state)|\(.link)"' <<< "$out")" = "deploy|failed|https://ci.example.com/deploy
docs|skipped|https://github.com/acme/api/actions/runs/914/job/14
lint|passed|https://github.com/acme/api/actions/runs/910/job/10
review-bot|failed|https://checks.example.com/review-bot
shard 1|running|https://github.com/acme/api/actions/runs/911/job/11
shard 2|failed|https://github.com/acme/api/actions/runs/912/job/12
shard 3|failed|https://github.com/acme/api/actions/runs/913/job/13" ] || fail "pr checks --json gave these checks: $out"
  [ "$(jq -r '.checks[] | select(.state != "failed") | .log' <<< "$out" | sort -u)" = '' ] ||
    fail "pr checks gave a log for a check that did not fail: $out"
  [ "$(jq -r '.checks[] | select(.name == "shard 2") | .log' <<< "$out")" = \
    "$(for ((n = 51; n <= 250; n++)); do echo "line-$n"; done)" ] || fail "pr checks did not give the last 200 lines of shard 2's log: $out"
  [ "$(jq -r '.checks[] | select(.name == "shard 3") | .log' <<< "$out")" = \
    'gh could not give its log: failed to get run log: HTTP 404: Not Found' ] || fail "pr checks did not say why shard 3's log is missing: $out"
  [ "$(jq -r '.checks[] | select(.name == "review-bot") | .log' <<< "$out")" = 'review-bot said no
Another app found a problem.' ] || fail "pr checks did not give what the other app says: $out"
  [ "$(jq -r '.checks[] | select(.name == "deploy") | .log' <<< "$out")" = 'deploy is error' ] ||
    fail "pr checks did not give the status's description: $out"
  [ "$(gh_calls)" = "graphql checks acme/api#7
run view --job 12 --log-failed -R acme/api
run view --job 13 --log-failed -R acme/api" ] || fail "pr checks asked gh: $(gh_calls)"
  out=$("$E" pr checks "$API_PR" 2>&1) || fail "pr checks exited non-zero: $out"
  [ "$(sed -n '1,12p' <<< "$out")" = "$API_PR
head      abc123

failed   deploy  https://ci.example.com/deploy
skipped  docs  https://github.com/acme/api/actions/runs/914/job/14
passed   lint  https://github.com/acme/api/actions/runs/910/job/10
failed   review-bot  https://checks.example.com/review-bot
running  shard 1  https://github.com/acme/api/actions/runs/911/job/11
failed   shard 2  https://github.com/acme/api/actions/runs/912/job/12
failed   shard 3  https://github.com/acme/api/actions/runs/913/job/13

deploy failed:" ] || fail "pr checks printed: $out"
  case $out in *"shard 2 failed:"$'\n'"line-51"$'\n'*"line-250"*) ;; *) fail "pr checks did not print shard 2's log: $out" ;; esac

  gh_answers api "$(pr_answer OPEN "$API_PR" 60 '' none)"
  out=$("$E" pr checks "$API_PR" 2>&1) || fail "pr checks of a pull request with no checks exited non-zero: $out"
  case $out in *'no checks on its newest commit'*) ;; *) fail "pr checks of a pull request with no checks printed: $out" ;; esac
  rm -f "$TMP/gh-calls.log"
  out=$("$E" pr checks https://github.com/acme/api/issues/9 2>&1) && fail "pr checks of an issue exited zero: $out"
  case $out in *"'https://github.com/acme/api/issues/9' is not a link to a pull request on GitHub"*) ;; *) fail "pr checks of an issue said: $out" ;; esac
  [ "$(gh_count)" = 0 ] || fail "pr checks of an issue asked GitHub: $(gh_calls)"
  out=$("$E" pr checks https://github.com/acme/api/pull/99 --json 2>&1) && fail "pr checks of a missing pull request exited zero: $out"
  case $out in *'Could not resolve to a PullRequest with the number of 99'*) ;; *) fail "pr checks of a missing pull request said: $out" ;; esac
}

# pr close closes the pull request with gh pr close and nothing after it, so
# that its branch is kept, and it reads as closed after.
case_pr_close_closes_without_deleting_the_branch() {
  watch_demo api
  gh_answers api "$(pr_answer OPEN "$API_PR" 60)"
  local out
  out=$("$E" pr close "$API_PR" 2>&1) || fail "pr close exited non-zero: $out"
  case $out in *'without merging it. Its branch is kept.'*) ;; *) fail "pr close said: $out" ;; esac
  [ "$(gh_calls)" = "pr close $API_PR" ] || fail "pr close did not run gh pr close with nothing after the link: $(gh_calls)"
  [ "$(jq -r .state <<< "$("$E" pr view "$API_PR" --json 2>&1)")" = closed ] || fail "the pull request is not closed"
}

# --- on GitLab ------------------------------------------------------------------

# With the forge on GitLab, pr check says that glab is signed in, asking
# GitLab for the signed-in user at gitlab.com, then gives each worktree's
# project by its full path, in a subgroup, and the default branch GitLab
# gives for it. GitHub is asked nothing.
case_pr_check_names_gitlab_and_each_project() {
  watch_demo api web
  gitlab_repos api web
  mkdir -p "$TMP/glab/acme_sub_web"
  echo trunk > "$TMP/glab/acme_sub_web/default"
  local out
  out=$("$E" pr check demo abc-1 2>&1) || fail "pr check exited non-zero: $out"
  [ "$out" = "forge      GitLab, glab is signed in
api        acme/sub/api, default branch main
web        acme/sub/web, default branch trunk" ] || fail "pr check printed: $out"
  [ "$(glab_calls)" = 'api user
graphql default acme/sub/api
graphql default acme/sub/web' ] || fail "pr check did not ask whether glab is signed in, then each project's default branch: $(glab_calls)"
  [ "$(gh_count)" = 0 ] || fail "pr check asked GitHub with the forge on GitLab: $(gh_calls)"
}

# With the forge on GitLab, pr check stops at the first thing that fails,
# exits 1, and says what to run: with glab signed out, glab auth login,
# before it asks about any project; with no glab, where to get it; for a
# project GitLab cannot find, or glab's sign-in cannot see, the worktree and
# how to fix it; and for a worktree whose origin is not on GitLab, as one on
# github.com, that it is not.
case_pr_check_says_what_to_run_when_gitlab_cannot_be_asked() {
  watch_demo api
  gitlab_repos api
  local out
  glab_signed_out
  out=$("$E" pr check demo ABC-1 2>&1) && fail "pr check exited zero with glab signed out: $out"
  case $out in
    *'glab is not signed in to GitLab: 401 Unauthorized (HTTP 401). Sign in with: glab auth login'*) ;;
    *) fail "pr check does not say glab is signed out and to run glab auth login: $out" ;;
  esac
  [ "$(glab_calls)" = 'api user' ] || fail "pr check asked about a project with glab signed out: $(glab_calls)"

  glab_reset
  rm -f "$TMP/bin/glab"
  out=$("$E" pr check demo ABC-1 2>&1) && fail "pr check exited zero with no glab: $out"
  case $out in
    *'glab is not installed, so GitLab cannot be asked about merge requests. Install it (https://gitlab.com/gitlab-org/cli), then sign in with: glab auth login'*) ;;
    *) fail "pr check does not say where to get glab: $out" ;;
  esac

  stub_glab
  glab_unknown acme_sub_api
  out=$("$E" pr check demo ABC-1 2>&1) && fail "pr check exited zero for a project GitLab cannot find: $out"
  case $out in
    *"api: GitLab could not give the default branch of acme/sub/api: GitLab cannot find acme/sub/api, or glab's sign-in cannot see it. Check the repo's path in its origin, or sign glab in with: glab auth login"*) ;;
    *) fail "pr check does not name the worktree, and how to fix it, for a project GitLab cannot find: $out" ;;
  esac

  git -C "$HOME/Dev/api" remote set-url origin https://github.com/acme/api.git
  out=$("$E" pr check demo ABC-1 2>&1) && fail "pr check exited zero for a worktree whose origin is not on GitLab: $out"
  case $out in
    *'api: its origin, https://github.com/acme/api.git, is not on GitLab'*) ;;
    *) fail "pr check does not say the worktree's origin is not on GitLab: $out" ;;
  esac
}

# With the forge on GitLab, pr open opens a merge request from the
# worktree's branch into the base given, with mergeRequestCreate, when the
# branch has none open, and updates the open one, its title, description
# and target branch, with mergeRequestUpdate, rather than opening a second.
# It prints the link either way. The description goes to glab as a file,
# so that nothing in it is run. pr close closes it with mergeRequestUpdate,
# keeping its branch, and a closed one does not count: the next pr open
# opens another.
case_pr_open_and_close_on_gitlab() {
  watch_demo api
  gitlab_repos api
  local out view body=$TMP/body.md url=https://gitlab.com/acme/sub/api/-/merge_requests/1
  # shellcheck disable=SC2016
  printf '%s\n' 'Builds ABC-1.' '' 'Names `ocnus pr open` and $(id) between backticks.' > "$body"
  out=$("$E" pr open demo ABC-1 api --base main --title 'feat: x' --body-file "$body" 2>&1) ||
    fail "pr open exited non-zero: $out"
  [ "$out" = "$url" ] || fail "pr open did not print the new merge request's link: $out"
  [ "$(glab_calls)" = 'graphql newest acme/sub/api:feat/abc-1-x:opened
graphql create acme/sub/api feat/abc-1-x:main' ] ||
    fail "pr open did not look for an open merge request on the branch, then open one: $(glab_calls)"
  view=$("$E" pr view "$url" --json 2>&1) || fail "pr view exited non-zero: $view"
  [ "$(jq -c '{title, body, base, head, state, conflict}' <<< "$view")" = \
    "$(jq -cn --rawfile b "$body" '{title: "feat: x", body: $b, base: "main", head: "feat/abc-1-x", state: "open", conflict: false}')" ] ||
    fail "the merge request is not as pr open gave it: $view"

  glab_reset_calls
  printf '%s\n' 'Builds ABC-1, on the slice below.' > "$body"
  out=$("$E" pr open demo ABC-1 api --base feat/abc-0-below --title 'feat: y' --body-file "$body" 2>&1) ||
    fail "pr open of a branch with an open merge request exited non-zero: $out"
  [ "$out" = "$url" ] || fail "pr open did not print the open merge request's link: $out"
  [ "$(glab_calls)" = 'graphql newest acme/sub/api:feat/abc-1-x:opened
graphql update acme/sub/api!1' ] || fail "pr open did not update the open merge request alone: $(glab_calls)"
  view=$("$E" pr view "$url" --json 2>&1) || fail "pr view exited non-zero: $view"
  [ "$(jq -c '{title, body, base}' <<< "$view")" = \
    "$(jq -cn --rawfile b "$body" '{title: "feat: y", body: $b, base: "feat/abc-0-below"}')" ] ||
    fail "pr open did not give the open merge request the new title, description and target branch: $view"

  glab_reset_calls
  out=$("$E" pr close "$url" 2>&1) || fail "pr close exited non-zero: $out"
  [ "$out" = "Closed $url without merging it. Its branch is kept." ] || fail "pr close said: $out"
  [ "$(glab_calls)" = 'graphql close acme/sub/api!1' ] || fail "pr close did not close the merge request alone: $(glab_calls)"
  [ "$(jq -r .state <<< "$("$E" pr view "$url" --json 2>&1)")" = closed ] || fail "the merge request is not closed"
  out=$("$E" pr open demo ABC-1 api --base main --title 'feat: x' --body-file "$body" 2>&1) ||
    fail "pr open after a close exited non-zero: $out"
  [ "$out" = https://gitlab.com/acme/sub/api/-/merge_requests/2 ] || fail "pr open after a close did not open another: $out"

  mkdir -p "$TMP/glab/acme_sub_api"
  echo 'Source branch does not exist' > "$TMP/glab/acme_sub_api/create.err"
  glab_reset_calls
  "$E" pr close https://gitlab.com/acme/sub/api/-/merge_requests/2 >/dev/null 2>&1 || fail "could not close the second merge request"
  out=$("$E" pr open demo ABC-1 api --base main --title 'feat: x' --body-file "$body" 2>&1) &&
    fail "pr open exited zero when GitLab would not open the merge request: $out"
  case $out in *'api: Source branch does not exist'*) ;; *) fail "pr open did not give GitLab's words: $out" ;; esac
  [ "$(gh_count)" = 0 ] || fail "asked GitHub with the forge on GitLab: $(gh_calls)"
}

# With the forge on GitLab, pr view --json gives the shape it gives on
# GitHub: an opened or a locked merge request is open, one GitLab says
# conflicts is in conflict only while it is open, and its commits, which
# GitLab gives newest first, come oldest first. A GitHub link is not a
# merge request's, and is refused before GitLab is asked. pr diff prints the
# diff glab gives, of the project the link names.
case_pr_view_and_diff_on_gitlab() {
  watch_demo api
  gitlab_repos api
  local out u=https://gitlab.com/acme/sub/api/-/merge_requests
  glab_answers acme_sub_api "$(jq -cn --arg u "$u" '[
    {webUrl: "\($u)/7", state: "opened", sourceBranch: "feat/abc-1-x", targetBranch: "main", commits: ["aaa111", "bbb222"]},
    {webUrl: "\($u)/8", state: "merged", sourceBranch: "feat/abc-2-y", targetBranch: "main", conflicts: true},
    {webUrl: "\($u)/9", state: "opened", sourceBranch: "feat/abc-3-z", targetBranch: "feat/abc-0-below", conflicts: true,
     title: "feat: z", description: "Builds ABC-3.", diffHeadSha: "abc123"},
    {webUrl: "\($u)/10", state: "locked", sourceBranch: "feat/abc-4-w", targetBranch: "main"}]')"
  out=$("$E" pr view "$u/7" --json 2>&1) || fail "pr view of an opened one exited non-zero: $out"
  [ "$out" = '{"url":"'"$u"'/7","title":"","body":"","base":"main","head":"feat/abc-1-x","state":"open","conflict":false,"commits":["aaa111","bbb222"]}' ] ||
    fail "pr view --json of an opened merge request gave: $out"
  out=$("$E" pr view "$u/8" --json 2>&1) || fail "pr view of a merged one exited non-zero: $out"
  [ "$(jq -c '{state, conflict}' <<< "$out")" = '{"state":"merged","conflict":false}' ] ||
    fail "pr view --json of a merged merge request gave: $out"
  out=$("$E" pr view "$u/10" --json 2>&1) || fail "pr view of a locked one exited non-zero: $out"
  [ "$(jq -c '{state, conflict}' <<< "$out")" = '{"state":"open","conflict":false}' ] ||
    fail "pr view --json of a locked merge request gave: $out"
  out=$("$E" pr view "$u/9" 2>&1) || fail "pr view exited non-zero: $out"
  [ "$out" = "$u/9
feat: z
state     open
branches  feat/abc-0-below <- feat/abc-3-z
conflict  yes
commits   1

Builds ABC-3." ] || fail "pr view printed: $out"

  glab_reset_calls
  out=$("$E" pr view "$API_PR" 2>&1) && fail "pr view of a GitHub link exited zero: $out"
  case $out in *"'$API_PR' is not a link to a merge request on GitLab"*) ;; *) fail "pr view of a GitHub link said: $out" ;; esac
  [ "$(glab_count)" = 0 ] || fail "pr view of a GitHub link asked GitLab: $(glab_calls)"
  out=$("$E" pr view "$u/99" --json 2>&1) && fail "pr view of a merge request GitLab cannot find exited zero: $out"
  case $out in *'GitLab has no merge request 99 in acme/sub/api'*) ;; *) fail "pr view of a missing merge request said: $out" ;; esac

  printf '%s\n' 'diff --git a/x b/x' '--- a/x' '+++ b/x' '@@ -1 +1 @@' '-old' '+new' > "$TMP/glab/acme_sub_api/7.diff"
  glab_reset_calls
  out=$("$E" pr diff "$u/7" 2>&1) || fail "pr diff exited non-zero: $out"
  [ "$out" = "$(cat "$TMP/glab/acme_sub_api/7.diff")" ] || fail "pr diff printed: $out"
  [ "$(glab_calls)" = 'mr diff 7 --repo https://gitlab.com/acme/sub/api --raw' ] || fail "pr diff did not ask glab mr diff alone: $(glab_calls)"
  out=$("$E" pr diff "$u/99" 2>&1) && fail "pr diff of a missing merge request exited zero: $out"
  case $out in *'404 Not found'*) ;; *) fail "pr diff of a missing merge request said: $out" ;; esac
  [ "$(gh_count)" = 0 ] || fail "asked GitHub with the forge on GitLab: $(gh_calls)"
}

# With the forge on GitLab, pr checks gives the jobs of the merge request's
# head pipeline, the newest of each name, as a job retried keeps its name,
# sorted by name, each with its state and its page: one that passed, one
# running, one manual, which has not run and is skipped, one that failed and
# then passed when retried, and one that failed, with the last lines of its
# trace, which glab gives by REST. A merge request with no pipeline has no
# checks.
case_pr_checks_on_gitlab() {
  watch_demo api
  gitlab_repos api
  local out u=https://gitlab.com/acme/sub/api/-/merge_requests
  glab_answers acme_sub_api "$(mr_jobs "$(mr_on feat/abc-1-x "$(mr_answer opened "$u/7" 60 false FAILED)")" abc123 \
    11:lint:SUCCESS '12:shard 1:FAILED' '13:shard 2:FAILED' 14:docs:MANUAL '15:shard 1:SUCCESS' 16:build:RUNNING)"
  glab_job_log acme_sub_api 13 'Running case_x' 'case_x failed: wanted 1, got 2'
  out=$("$E" pr checks "$u/7" --json 2>&1) || fail "pr checks --json exited non-zero: $out"
  [ "$(jq -r '"\(.url) \(.head)"' <<< "$out")" = "$u/7 abc123" ] || fail "pr checks --json gave another merge request: $out"
  [ "$(jq -r '.checks[] | "\(.name)|\(.state)|\(.link)|\(.log)"' <<< "$out")" = "build|running|https://gitlab.com/acme/sub/api/-/jobs/16|
docs|skipped|https://gitlab.com/acme/sub/api/-/jobs/14|
lint|passed|https://gitlab.com/acme/sub/api/-/jobs/11|
shard 1|passed|https://gitlab.com/acme/sub/api/-/jobs/15|
shard 2|failed|https://gitlab.com/acme/sub/api/-/jobs/13|Running case_x
case_x failed: wanted 1, got 2" ] || fail "pr checks --json gave these jobs: $out"
  [ "$(glab_calls)" = 'graphql checks acme/sub/api!7
api projects/acme%2Fsub%2Fapi/jobs/13/trace' ] || fail "pr checks asked glab: $(glab_calls)"
  glab_answers acme_sub_api "$(mr_answer opened "$u/7" 60 false none)"
  out=$("$E" pr checks "$u/7" --json 2>&1) || fail "pr checks of one with no pipeline exited non-zero: $out"
  [ "$(jq -c .checks <<< "$out")" = '[]' ] || fail "pr checks of a merge request with no pipeline gave: $out"
  [ "$(gh_count)" = 0 ] || fail "asked GitHub with the forge on GitLab: $(gh_calls)"
}

# --- on a GitLab of your own ---------------------------------------------------

# With the forge on GitLab and a repo whose origin is on a GitLab of your
# own, git@gitlab.example.com:team/sub/api.git, pr check asks that host
# whether glab is signed in and its version, then the project's default
# branch. pr open creates the merge request there, and pr view, diff and
# close of its link ask that host, each by --hostname gitlab.example.com,
# or by a --repo URL there.
case_pr_commands_ask_a_gitlab_of_your_own() {
  watch_demo api
  gitlab_repos api
  on_gitlab "$HOME/Dev/api" git@gitlab.example.com:team/sub/api.git
  local out body=$TMP/body.md url=https://gitlab.example.com/team/sub/api/-/merge_requests/1
  out=$("$E" pr check demo ABC-1 2>&1) || fail "pr check exited non-zero: $out"
  [ "$out" = "forge      GitLab, glab is signed in
api        team/sub/api, default branch main" ] || fail "pr check printed: $out"
  [ "$(glab_calls)" = '--hostname gitlab.example.com api user
--hostname gitlab.example.com api version
--hostname gitlab.example.com graphql default team/sub/api' ] ||
    fail "pr check did not ask that host whether glab is signed in, its version, then the default branch: $(glab_calls)"

  glab_reset_calls
  printf '%s\n' 'Builds ABC-1.' > "$body"
  out=$("$E" pr open demo ABC-1 api --base main --title 'feat: x' --body-file "$body" 2>&1) ||
    fail "pr open exited non-zero: $out"
  [ "$out" = "$url" ] || fail "pr open did not print the link of the merge request on that host: $out"
  [ "$(glab_calls)" = '--hostname gitlab.example.com graphql newest team/sub/api:feat/abc-1-x:opened
--hostname gitlab.example.com graphql create team/sub/api feat/abc-1-x:main' ] ||
    fail "pr open did not open the merge request on that host: $(glab_calls)"

  glab_reset_calls
  out=$("$E" pr view "$url" --json 2>&1) || fail "pr view exited non-zero: $out"
  [ "$(jq -r '.url + " " + .state' <<< "$out")" = "$url open" ] || fail "pr view --json gave: $out"
  printf '%s\n' 'diff --git a/x b/x' > "$TMP/glab/gitlab.example.com_team_sub_api/1.diff"
  out=$("$E" pr diff "$url" 2>&1) || fail "pr diff exited non-zero: $out"
  [ "$out" = 'diff --git a/x b/x' ] || fail "pr diff printed: $out"
  out=$("$E" pr close "$url" 2>&1) || fail "pr close exited non-zero: $out"
  [ "$(glab_calls)" = '--hostname gitlab.example.com graphql view team/sub/api!1
mr diff 1 --repo https://gitlab.example.com/team/sub/api --raw
--hostname gitlab.example.com graphql close team/sub/api!1' ] ||
    fail "pr view, diff and close did not ask the link's host: $(glab_calls)"
  [ "$(gh_count)" = 0 ] || fail "asked GitHub with the forge on GitLab: $(gh_calls)"
}

# With the forge on GitLab, a GitLab of your own that serves its pages over
# plain http works as one over https: an origin on it, http:// or over SSH,
# names its host, and a merge request's link there starts http://. pr check
# asks that host once for both repos. pr open prints the link GitLab gives,
# and run again finds that merge request and updates it, rather than
# failing or opening a second. pr view, diff and close take the link, diff
# naming the project by an http:// URL.
case_pr_commands_on_a_gitlab_served_over_http() {
  watch_demo api web
  gitlab_repos api web
  on_gitlab "$HOME/Dev/api" git@gitlab.internal:team/api.git
  on_gitlab "$HOME/Dev/web" http://gitlab.internal/team/web.git
  glab_http_at gitlab.internal
  local out body=$TMP/body.md url=http://gitlab.internal/team/api/-/merge_requests/1
  out=$("$E" pr check demo ABC-1 2>&1) || fail "pr check exited non-zero: $out"
  [ "$out" = "forge      GitLab, glab is signed in
api        team/api, default branch main
web        team/web, default branch main" ] || fail "pr check printed: $out"
  [ "$(glab_calls)" = '--hostname gitlab.internal api user
--hostname gitlab.internal api version
--hostname gitlab.internal graphql default team/api
--hostname gitlab.internal graphql default team/web' ] ||
    fail "pr check did not ask the one host of both origins: $(glab_calls)"

  printf '%s\n' 'Builds ABC-1.' > "$body"
  out=$("$E" pr open demo ABC-1 api --base main --title 'feat: x' --body-file "$body" 2>&1) ||
    fail "pr open exited non-zero: $out"
  [ "$out" = "$url" ] || fail "pr open did not print the http:// link GitLab gave: $out"
  glab_reset_calls
  out=$("$E" pr open demo ABC-1 api --base main --title 'feat: y' --body-file "$body" 2>&1) ||
    fail "pr open of a branch with an open merge request exited non-zero: $out"
  [ "$out" = "$url" ] || fail "pr open did not print the open merge request's link: $out"
  [ "$(glab_calls)" = '--hostname gitlab.internal graphql newest team/api:feat/abc-1-x:opened
--hostname gitlab.internal graphql update team/api!1' ] || fail "pr open did not update the open merge request: $(glab_calls)"

  glab_reset_calls
  out=$("$E" pr view "$url" --json 2>&1) || fail "pr view exited non-zero: $out"
  [ "$(jq -r '.url + " " + .title' <<< "$out")" = "$url feat: y" ] || fail "pr view --json gave: $out"
  printf '%s\n' 'diff --git a/x b/x' > "$TMP/glab/gitlab.internal_team_api/1.diff"
  out=$("$E" pr diff "$url" 2>&1) || fail "pr diff exited non-zero: $out"
  [ "$out" = 'diff --git a/x b/x' ] || fail "pr diff printed: $out"
  out=$("$E" pr close "$url" 2>&1) || fail "pr close exited non-zero: $out"
  [ "$(glab_calls)" = '--hostname gitlab.internal graphql view team/api!1
mr diff 1 --repo http://gitlab.internal/team/api --raw
--hostname gitlab.internal graphql close team/api!1' ] ||
    fail "pr view, diff and close did not ask the link's host: $(glab_calls)"
}

# With the forge on GitLab, pr check asks whether glab is signed in to each
# host its worktrees' origins name, each once, before it asks about any
# project. With a GitLab of your own signed out, it stops, exiting 1, naming
# that host and glab auth login --hostname <host>, though glab is signed in
# to gitlab.com. With that GitLab older than ocnus needs, it stops, exiting
# 1, naming its version and the one ocnus needs. At that version, it goes
# on.
case_pr_check_says_what_a_gitlab_of_your_own_needs() {
  watch_demo api web
  gitlab_repos api web
  on_gitlab "$HOME/Dev/web" https://gitlab.example.com/team/sub/web.git
  local out code
  glab_signed_out gitlab.example.com
  code=0
  out=$("$E" pr check demo ABC-1 2>&1) || code=$?
  [ "$code" = 1 ] || fail "pr check exited $code with that host signed out: $out"
  case $out in
    *"glab is not signed in to GitLab: GitLab at gitlab.example.com refused glab's sign-in: 401 Unauthorized (HTTP 401). Sign in with: glab auth login --hostname gitlab.example.com"*) ;;
    *) fail "pr check does not name the host signed out and how to sign glab in to it: $out" ;;
  esac
  [ "$(glab_calls)" = 'api user
--hostname gitlab.example.com api user' ] || fail "pr check did not ask each host whether glab is signed in, and stop: $(glab_calls)"

  glab_reset
  glab_old_at gitlab.example.com
  glab_version_at gitlab.example.com 13.12.0
  code=0
  out=$("$E" pr check demo ABC-1 2>&1) || code=$?
  [ "$code" = 1 ] || fail "pr check exited $code with that GitLab too old: $out"
  case $out in
    *'GitLab at gitlab.example.com is 13.12.0; ocnus needs 15.6 or later'*) ;;
    *) fail "pr check does not name the host's version and the one ocnus needs: $out" ;;
  esac
  [ "$(glab_calls)" = 'api user
--hostname gitlab.example.com api user
--hostname gitlab.example.com api version' ] || fail "pr check asked about a project on a GitLab too old: $(glab_calls)"

  glab_reset
  glab_version_at gitlab.example.com 15.6.0-ee
  out=$("$E" pr check demo ABC-1 2>&1) || fail "pr check exited non-zero with that GitLab at 15.6: $out"
  [ "$out" = "forge      GitLab, glab is signed in
api        acme/sub/api, default branch main
web        team/sub/web, default branch main" ] || fail "pr check printed: $out"
}

# --- the skills and prompts -------------------------------------------------------

# No skill, prompt or skill test names a host's command line tool, gh or
# glab, as a word: they open, read and close pull requests through `ocnus
# pr`, so that another forge needs no change to any of them.
case_no_skill_or_prompt_names_a_host_cli() {
  local found
  [ -d "$ROOT/skills" ] && [ -d "$ROOT/prompts" ] || { fail "there is no skills or prompts folder in $ROOT"; return; }
  if found=$(cd "$ROOT" && grep -rnwE 'gh|glab' skills prompts test/skills-*.sh); then
    fail "a skill, prompt or skill test names a host's command line tool: $found"
  fi
}
