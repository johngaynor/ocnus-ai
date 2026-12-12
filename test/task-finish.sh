# Tests for `task finish`, which removes a task whose work has merged, and
# refuses one that would lose work. Sourced by test/run.sh.

# What the task areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/task.sh"

# --- tasks: finishing -------------------------------------------------------

# Push the branch of the worktree $1 to origin, then merge it there with a
# merge commit, as GitHub merges a pull request.
merge_on_origin() {
  local branch clone=$TMP/merging
  branch=$(branch_of "$1")
  git -C "$1" push -q origin "HEAD:refs/heads/$branch"
  git clone -q "$(git -C "$1" remote get-url origin)" "$clone"
  git -C "$clone" -c user.name=t -c user.email=t@t merge -q --no-ff -m "Merge $branch" "origin/$branch"
  git -C "$clone" push -q origin main
  rm -rf "$clone"
}

# Herdr shows the space with the card's write-up tab and the task's
# tab, tbtask. A space with another folder has a tab of the same name, and so
# does a closed space in "recent": neither is the task's.
herdr_shows_the_task() {
  cat > "$TMP/herdr-ls.json" <<EOF
{
  "spaces": [
    {
      "id": "spother",
      "name": "other",
      "folder": "$TMP/elsewhere",
      "tabs": [{"id": "tbother", "name": "abc-1-x"}]
    },
    {
      "id": "spdemo",
      "name": "demo",
      "folder": "$P/demo",
      "tabs": [{"id": "tbcard", "name": "ABC-1"}, {"id": "tbtask", "name": "abc-1-x"}]
    }
  ],
  "recent": [
    {"id": "spold", "name": "demo", "folder": "$P/demo", "tabs": [{"id": "tbold", "name": "abc-1-x"}]}
  ]
}
EOF
}
tab_closes() { grep -c '^do tab\.close ' "$TMP/herdr-calls.log" 2>/dev/null || true; }

# Give a repo made by task_demo a .gitignore and a justfile on its default
# branch, here and on its origin, before its task is started. $2 is the
# justfile's text, and $3, if given, more lines for the .gitignore.
give_ignores() {
  local repo=$HOME/Dev/$1
  printf 'node_modules/\n.env\ndocs/\n%b' "${3:-}" > "$repo/.gitignore"
  printf '%b' "$2" > "$repo/justfile"
  git -C "$repo" add .gitignore justfile
  git -C "$repo" -c user.name=t -c user.email=t@t commit -q -m ignores
  git -C "$repo" push -q origin main
}

# Give the repo ocnus, made by task_demo, this checkout's own justfile,
# .gitignore and herdr/.gitignore on its default branch, here and on its
# origin, before its task is started.
give_ocnus_ignores() {
  local repo=$HOME/Dev/ocnus
  mkdir -p "$repo/herdr"
  cp "$ROOT/justfile" "$repo/justfile"
  cp "$ROOT/.gitignore" "$repo/.gitignore"
  cp "$ROOT/herdr/.gitignore" "$repo/herdr/.gitignore"
  git -C "$repo" add justfile .gitignore herdr/.gitignore
  git -C "$repo" -c user.name=t -c user.email=t@t commit -q -m ignores
  git -C "$repo" push -q origin main
}

# Write what `herdr-app check` writes into a mod folder it checks, for the
# mods cards and steps of ocnus's worktree $1.
herdr_check_wrote() {
  local mod
  for mod in cards steps; do
    mkdir -p "$1/herdr/mods/$mod"
    echo '{}' > "$1/herdr/mods/$mod/jsconfig.json"
    echo 'export {};' > "$1/herdr/mods/$mod/gpui-kit.d.ts"
  done
}

# Write what gpui-shell writes into the folder $1 of a mod it runs: a
# gpui-kit.d.ts and a jsconfig.json, each starting as gpui-shell's do.
gpui_shell_ran() {
  mkdir -p "$1"
  printf '%s\n' '// Auto-generated — add `gpui-kit.d.ts` to your .gitignore.' 'export {};' > "$1/gpui-kit.d.ts"
  printf '%s\n' '{' '  "// why": [' '    "Written once by gpui-shell, then yours: an existing jsconfig.json or"' \
    '  ],' '  "compilerOptions": { "checkJs": true }' '}' > "$1/jsconfig.json"
}

case_task_finish_removes_the_task() {
  finish_demo api
  local wt=$T/abc-1-x/api out
  commit_in "$wt" f.txt
  merge_on_origin "$wt"
  herdr_shows_the_task
  out=$("$E" task finish demo ABC-1 2>&1) || fail "task finish exited non-zero: $out"
  [ ! -e "$T/abc-1-x" ] || fail "the task folder is still there: $(ls -A "$T/abc-1-x" 2>&1)"
  [ "$(worktrees_of "$API")" = 1 ] || fail "git still lists the worktree: $(git -C "$API" worktree list)"
  has_branch "$API" feat/abc-1-x && fail "the branch is still there"
  [ "$(branch_of "$API")" = main ] || fail "the repo's own checkout moved to $(branch_of "$API")"
  [ "$(last_call)" = 'do tab.close {"id":"tbtask"}' ] || fail "did not close the task's tab last: $(last_call)"
  [ "$(tab_closes)" = 1 ] || fail "closed more than the task's tab: $(cat "$TMP/herdr-calls.log")"
  case $out in *"Finished task 'abc-1-x'"*) ;; *) fail "did not say it finished: $out" ;; esac
}

# A build hand-off may have left the task's commits at
# refs/ocnus/wip/<branch> on origin, as once its delete failed: finishing
# the task deletes it too, past a pre-push hook that fails, saying so.
case_task_finish_deletes_a_wip_ref_left_on_origin() {
  finish_demo api
  local wt=$T/abc-1-x/api out
  commit_in "$wt" f.txt
  git -C "$wt" push -q origin "HEAD:refs/ocnus/wip/feat/abc-1-x" || fail "could not push the wip ref"
  merge_on_origin "$wt"
  failing_pre_push "$API"
  herdr_shows_the_task
  out=$("$E" task finish demo ABC-1 2>&1) || fail "task finish exited non-zero: $out"
  [ ! -e "$T/abc-1-x" ] || fail "the task folder is still there: $(ls -A "$T/abc-1-x" 2>&1)"
  [ -z "$(git -C "$API.origin.git" for-each-ref refs/ocnus)" ] ||
    fail "left the wip ref on origin: $(git -C "$API.origin.git" for-each-ref refs/ocnus): $out"
  case $out in
    *'branch    feat/abc-1-x deleted in api'*'wip ref   refs/ocnus/wip/feat/abc-1-x deleted on origin in api'*"Finished task 'abc-1-x'"*) ;;
    *) fail "did not say it deleted the wip ref, then finish: $out" ;;
  esac
}

# A wip ref at a commit neither the task's branch nor the default branch
# has, as one a take left at a commit only the machine the card came from
# had, holds work nothing else does: finishing the task leaves it, saying
# so and how to delete it, and finishes all the same.
case_task_finish_leaves_a_wip_ref_whose_commit_nothing_has() {
  finish_demo api
  local wt=$T/abc-1-x/api out lost
  commit_in "$wt" lost.txt
  lost=$(git -C "$wt" rev-parse HEAD)
  git -C "$wt" push -q origin "HEAD:refs/ocnus/wip/feat/abc-1-x" || fail "could not push the wip ref"
  git -C "$wt" reset -q --hard HEAD~1
  commit_in "$wt" f.txt
  merge_on_origin "$wt"
  herdr_shows_the_task
  out=$("$E" task finish demo ABC-1 2>&1) || fail "task finish exited non-zero: $out"
  [ ! -e "$T/abc-1-x" ] || fail "the task folder is still there: $(ls -A "$T/abc-1-x" 2>&1)"
  [ "$(git -C "$API.origin.git" for-each-ref --format='%(refname) %(objectname)' refs/ocnus)" = "refs/ocnus/wip/feat/abc-1-x $lost" ] ||
    fail "did not leave the wip ref at the commit nothing else has: $(git -C "$API.origin.git" for-each-ref refs/ocnus): $out"
  case $out in
    *"origin's refs/ocnus/wip/feat/abc-1-x in api is at $lost, which none of these has"*'so it was left'*'push --no-verify origin :refs/ocnus/wip/feat/abc-1-x'*) ;;
    *) fail "did not say it left the wip ref, and how to delete it: $out" ;;
  esac
  case $out in *'wip ref   refs/ocnus/wip/feat/abc-1-x deleted'*) fail "said it deleted the wip ref: $out" ;; esac
}

case_task_finish_removes_a_task_of_two_repos() {
  finish_demo api web
  local web=$HOME/Dev/web out
  commit_in "$T/abc-1-x/api" a.txt; merge_on_origin "$T/abc-1-x/api"
  commit_in "$T/abc-1-x/web" w.txt; merge_on_origin "$T/abc-1-x/web"
  herdr_shows_the_task
  out=$("$E" task finish demo ABC-1 2>&1) || fail "task finish exited non-zero: $out"
  [ ! -e "$T/abc-1-x" ] && [ ! -L "$T/abc-1-x/CLAUDE.md" ] || fail "the task folder or its links are still there: $(ls -A "$T/abc-1-x" 2>&1)"
  [ "$(worktrees_of "$API")" = 1 ] && [ "$(worktrees_of "$web")" = 1 ] || fail "git still lists a worktree"
  has_branch "$API" feat/abc-1-x && fail "the branch is still there in api"
  has_branch "$web" feat/abc-1-x && fail "the branch is still there in web"
  [ -f "$P/demo/SPACE.md" ] || fail "the space doc the links pointed to is gone"
  [ "$(last_call)" = 'do tab.close {"id":"tbtask"}' ] || fail "did not close the task's tab last: $(last_call)"
}

# A task whose branch has no commits of its own loses nothing. With no tab
# open for it, it says so and finishes.
case_task_finish_removes_a_branch_with_no_commits() {
  finish_demo api
  local out
  out=$("$E" task finish demo ABC-1 2>&1) || fail "task finish exited non-zero: $out"
  [ ! -e "$T/abc-1-x" ] || fail "the task folder is still there"
  has_branch "$API" feat/abc-1-x && fail "the branch is still there"
  [ "$(tab_closes)" = 0 ] || fail "closed a tab that is not the task's: $(cat "$TMP/herdr-calls.log")"
  case $out in *"tab"*"abc-1-x"*) ;; *) fail "did not say the task had no tab: $out" ;; esac
}

case_task_finish_refuses_uncommitted_changes() {
  finish_demo api
  local wt=$T/abc-1-x/api out
  commit_in "$wt" tracked.txt
  merge_on_origin "$wt"
  echo changed >> "$wt/tracked.txt"
  echo staged > "$wt/staged.txt"; git -C "$wt" add staged.txt
  mkdir -p "$wt/new"; echo untracked > "$wt/new/untracked.txt"
  echo notes > "$T/abc-1-x/notes.md"
  out=$("$E" task finish demo ABC-1 2>&1) && fail "finished a task with changes that are not committed"
  local change
  for change in " M tracked.txt" "A  staged.txt" "?? new/untracked.txt"; do
    case $out in *api*"$change"*) ;; *) fail "did not name api and the change '$change': $out" ;; esac
  done
  case $out in *"task folder"*"notes.md"*) ;; *) fail "did not name the file outside any worktree: $out" ;; esac
  [ "$(cat "$wt/new/untracked.txt" 2>/dev/null)" = untracked ] || fail "the untracked file is gone"
  [ -f "$T/abc-1-x/notes.md" ] || fail "the file in the task folder is gone"
  has_branch "$API" feat/abc-1-x || fail "deleted the branch"
}

# The branch was merged, then a fix was pushed to it (the PR 22 case): the
# fix is on origin's copy of the branch but not in main. Another repo has a
# commit that was never pushed at all.
case_task_finish_refuses_unmerged_commits() {
  finish_demo api web
  local a=$T/abc-1-x/api w=$T/abc-1-x/web out late local_
  commit_in "$a" one.txt; merge_on_origin "$a"
  commit_in "$a" late.txt "fix: pushed after the merge"
  git -C "$a" push -q origin HEAD:refs/heads/feat/abc-1-x
  commit_in "$w" local.txt "feat: never pushed"
  late=$(git -C "$a" rev-parse --short HEAD) local_=$(git -C "$w" rev-parse --short HEAD)
  out=$("$E" task finish demo ABC-1 2>&1) && fail "finished a task with commits that are not in main"
  case $out in *api*"$late fix: pushed after the merge"*web*"$local_ feat: never pushed"*) ;; *) fail "did not name each repo and its commits: $out" ;; esac
  case $out in *"origin/main"*) ;; *) fail "did not say what the commits are not in: $out" ;; esac
  case $out in *"one.txt"*) fail "named a commit that is in main: $out" ;; esac
  has_branch "$API" feat/abc-1-x && has_branch "$HOME/Dev/web" feat/abc-1-x || fail "deleted a branch"
  [ -d "$a" ] && [ -d "$w" ] || fail "removed a worktree"
}

# The repos named, under $HOME/Dev, on the forge $1, github or gitlab: their
# origins there, the forge set to it and its stand-in, asked nothing yet.
# Each repo's pull request is api's 7 or web's 8 (pull_num), at pull_url and
# with its head kept at pull_ref on origin.
#   on_forge <github|gitlab> <repo>...
FORGE_ON=''
on_forge() {
  local r
  FORGE_ON=$1
  shift
  if [ "$FORGE_ON" = github ]; then
    for r in "$@"; do on_github "$HOME/Dev/$r"; done
    stub_gh
    gh_reset
    "$E" forge github >/dev/null || fail "could not set the forge to GitHub"
  else
    gitlab_repos "$@"
    glab_reset
  fi
}
pull_num() { case $1 in api) echo 7 ;; *) echo 8 ;; esac; }
pull_url() {
  if [ "$FORGE_ON" = github ]; then echo "https://github.com/acme/$1/pull/$(pull_num "$1")"
  else echo "https://gitlab.com/acme/sub/$1/-/merge_requests/$(pull_num "$1")"
  fi
}
pull_ref() {
  if [ "$FORGE_ON" = github ]; then echo "refs/pull/$(pull_num "$1")/head"
  else echo "refs/merge-requests/$(pull_num "$1")/head"
  fi
}

# Start ABC-1's task afresh on the repos named, from main, for another row
# of a case: the task it has is thrown away by hand first, as
# guide/tasks/task-finish.md says to throw away one that task finish
# refuses, its branch is deleted on origin too, since task start refuses a
# branch origin has, and Linear answers task start again.
#   task_afresh <repo>...
task_afresh() {
  local r
  for r in "$@"; do
    [ ! -d "$T/abc-1-x/$r" ] || git -C "$HOME/Dev/$r" worktree remove --force "$T/abc-1-x/$r"
    ! has_branch "$HOME/Dev/$r" feat/abc-1-x || git -C "$HOME/Dev/$r" branch -q -D feat/abc-1-x
    git -C "$HOME/Dev/$r" push -q origin :refs/heads/feat/abc-1-x 2>/dev/null || true
    git -C "$HOME/Dev/$r" update-ref -d refs/remotes/origin/feat/abc-1-x
  done
  rm -rf "$T/abc-1-x" "$TMP/linear"
  linear_has_card ABC-1 X feat
  "$E" task start demo ABC-1 >/dev/null || fail "task start exited non-zero"
}

# Push the branch of the repo $1's worktree in ABC-1's task to origin, and to
# the ref where the forge keeps its pull request's head, then squash it into
# main there, as the forge merges a pull request by squash: one commit of its
# own on main, which holds none of the branch's. The forge then answers that
# the pull request has merged.
squash_on_origin() {
  local wt=$T/abc-1-x/$1 branch clone=$TMP/merging
  branch=$(branch_of "$wt")
  git -C "$wt" push -q origin "+HEAD:refs/heads/$branch" "+HEAD:$(pull_ref "$1")"
  rm -rf "$clone"
  git clone -q "$(git -C "$wt" remote get-url origin)" "$clone"
  git -C "$clone" merge -q --squash "origin/$branch" >/dev/null
  git -C "$clone" -c user.name=t -c user.email=t@t commit -q -m "X (#$(pull_num "$1"))"
  git -C "$clone" push -q origin main
  rm -rf "$clone"
  if [ "$FORGE_ON" = github ]; then gh_answers "$1" "$(pr_answer MERGED "$(pull_url "$1")" 600)"
  else glab_answers "acme_sub_$1" "$(mr_answer merged "$(pull_url "$1")" 600)"
  fi
}

# A pull request merged by squash, on GitHub or GitLab, leaves none of the
# branch's commits in main. The forge says it has merged, and every commit
# is in its head as it merged, so the task is finished as one merged with a
# merge commit is.
case_task_finish_removes_a_task_merged_by_squash() {
  task_demo api
  local forge wt=$T/abc-1-x/api out
  for forge in github gitlab; do
    on_forge "$forge" api
    task_afresh api
    commit_in "$wt" "$forge.txt"
    squash_on_origin api
    herdr_shows_the_task
    out=$("$E" task finish demo ABC-1 2>&1) || fail "task finish exited non-zero on $forge: $out"
    [ ! -e "$T/abc-1-x" ] || fail "the task folder is still there on $forge: $(ls -A "$T/abc-1-x" 2>&1)"
    [ "$(worktrees_of "$API")" = 1 ] || fail "git still lists the worktree on $forge: $(git -C "$API" worktree list)"
    has_branch "$API" feat/abc-1-x && fail "the branch is still there on $forge"
    [ "$(last_call)" = 'do tab.close {"id":"tbtask"}' ] || fail "did not close the task's tab last on $forge: $(last_call)"
    case $out in *"Finished task 'abc-1-x'"*) ;; *) fail "did not say it finished on $forge: $out" ;; esac
  done
}

# The branch of a slice below ABC-1's, which ABC-1's pull request goes
# into, and the URL of that slice's pull request, 5, on the forge.
BELOW=feat/abc-0-below
below_url() {
  if [ "$FORGE_ON" = github ]; then echo "https://github.com/acme/$1/pull/5"
  else echo "https://gitlab.com/acme/sub/$1/-/merge_requests/5"
  fi
}

# Push the branch of the repo $1's worktree in ABC-1's task to origin, and
# to the ref where the forge keeps its pull request's head, then squash it
# into BELOW there, a branch made from main, and squash BELOW into main, its
# head kept at the ref of its pull request first, as a stacked slice's pull
# request merges into the slice below's branch and the slice below's then
# merges by squash. None of the branch's commits is in main. The forge then
# answers that the pull request has merged into BELOW, as the commit the
# squash made there, and that BELOW's has merged into main.
#   squash_through_below <repo>
squash_through_below() {
  local wt=$T/abc-1-x/$1 branch clone=$TMP/merging ref merged
  branch=$(branch_of "$wt") ref=$(pull_ref "$1")
  git -C "$wt" fetch -q origin main
  git -C "$wt" push -q origin "+refs/remotes/origin/main:refs/heads/$BELOW" "+HEAD:refs/heads/$branch" "+HEAD:$ref"
  rm -rf "$clone"
  git clone -q "$(git -C "$wt" remote get-url origin)" "$clone"
  git -C "$clone" checkout -q "$BELOW"
  git -C "$clone" merge -q --squash "origin/$branch" >/dev/null
  git -C "$clone" -c user.name=t -c user.email=t@t commit -q -m "X (#$(pull_num "$1"))"
  merged=$(git -C "$clone" rev-parse HEAD)
  git -C "$clone" push -q origin "$BELOW" "HEAD:${ref%/*/head}/5/head"
  git -C "$clone" checkout -q main
  git -C "$clone" merge -q --squash "origin/$BELOW" >/dev/null
  git -C "$clone" -c user.name=t -c user.email=t@t commit -q -m "Below (#5)"
  git -C "$clone" push -q origin main
  rm -rf "$clone"
  if [ "$FORGE_ON" = github ]; then
    gh_answers "$1" "$(pr_all \
      "$(pr_on "$branch" "$(pr_merge_commit "$(pr_base "$BELOW" "$(pr_answer MERGED "$(pull_url "$1")" 600)" "$(git -C "$wt" rev-parse HEAD)")" "$merged")")" \
      "$(pr_on "$BELOW" "$(pr_answer MERGED "$(below_url "$1")" 900)")")"
  else
    glab_answers "acme_sub_$1" "$(printf '%s\n' \
      "$(mr_on "$branch" "$(mr_squash_commit "$(mr_into "$BELOW" "$(mr_answer merged "$(pull_url "$1")" 600)" "$(git -C "$wt" rev-parse HEAD)")" "$merged")")" \
      "$(mr_on "$BELOW" "$(mr_answer merged "$(below_url "$1")" 900)")" | jq -cs add)"
  fi
}

# A slice's pull request merged into the slice below's branch, which then
# merged into main by squash, leaves none of the slice's commits in main, on
# GitHub or GitLab. The forge says it has merged into the branch below, so
# its line is below, and the pull request below has taken its work into
# main, so task finish finishes the task as one merged into main.
case_task_finish_removes_a_task_merged_into_a_branch_squashed_below() {
  task_demo api
  local forge wt=$T/abc-1-x/api out
  for forge in github gitlab; do
    on_forge "$forge" api
    git -C "$API" push -q origin ":refs/heads/$BELOW" 2>/dev/null || true
    task_afresh api
    commit_in "$wt" "$forge.txt"
    squash_through_below api
    herdr_shows_the_task
    out=$("$E" task finish demo ABC-1 2>&1) || fail "task finish exited non-zero on $forge: $out"
    [ ! -e "$T/abc-1-x" ] || fail "the task folder is still there on $forge: $(ls -A "$T/abc-1-x" 2>&1)"
    case $out in *"Finished task 'abc-1-x'"*) ;; *) fail "did not say it finished on $forge: $out" ;; esac
  done
}

# Work the squash does not hold is kept: api has a fix pushed to its branch
# after its pull request merged by squash, and web a commit never pushed. Both
# are named, and the commits the squash holds are not, on GitHub and on
# GitLab. With GitHub out of reach, the forge cannot be asked, so every
# commit not in main is named, with why.
case_task_finish_refuses_commits_after_a_squash() {
  task_demo api web
  local row a=$T/abc-1-x/api w=$T/abc-1-x/web out late local_
  for row in github unreachable gitlab; do
    on_forge "${row/unreachable/github}" api web
    task_afresh api web
    commit_in "$a" "$row-one.txt" "feat: squashed in api"; squash_on_origin api
    commit_in "$w" "$row-two.txt" "feat: squashed in web"; squash_on_origin web
    commit_in "$a" "$row-late.txt" "fix: pushed after the merge"
    git -C "$a" push -q origin HEAD:refs/heads/feat/abc-1-x
    commit_in "$w" "$row-local.txt" "feat: never pushed"
    late=$(git -C "$a" rev-parse --short HEAD) local_=$(git -C "$w" rev-parse --short HEAD)
    [ "$row" != unreachable ] || gh_fails_at api 1
    out=$("$E" task finish demo ABC-1 2>&1) && fail "finished a task with work the squash does not hold, $row"
    case $out in *api*"$late fix: pushed after the merge"*web*"$local_ feat: never pushed"*) ;;
      *) fail "did not name each repo and the work after the squash, $row: $out" ;; esac
    if [ "$row" = unreachable ]; then
      case $out in *api*"feat: squashed in api"*web*"feat: squashed in web"*) ;;
        *) fail "did not name the squashed commits with GitHub out of reach: $out" ;; esac
      case $out in *"GitHub could not be asked"*"error connecting to api.github.com"*) ;;
        *) fail "did not say why the squashed commits were named: $out" ;; esac
    else
      case $out in *"feat: squashed in"*) fail "named a commit the squash holds on $row: $out" ;; esac
      case $out in *"$(pull_url api)"*"$(pull_url web)"*) ;; *) fail "did not name the merged pull requests on $row: $out" ;; esac
    fi
    has_branch "$API" feat/abc-1-x && has_branch "$HOME/Dev/web" feat/abc-1-x || fail "deleted a branch, $row"
    [ -d "$a" ] && [ -d "$w" ] || fail "removed a worktree, $row"
  done
}

case_task_finish_refuses_ignored_files() {
  stub_just; task_demo api
  give_ignores api 'made-by-setup:\n\t@echo node_modules/\n'
  "$E" task start demo ABC-1 >/dev/null || fail "task start exited non-zero"
  local wt=$T/abc-1-x/api out
  mkdir -p "$wt/node_modules/pkg" "$wt/docs"
  echo x > "$wt/node_modules/pkg/index.js"; echo secret > "$wt/.env"; echo notes > "$wt/docs/notes.md"
  out=$("$E" task finish demo ABC-1 2>&1) && fail "finished a task with ignored files that are work"
  case $out in *api*".env"*) ;; *) fail "did not name api and .env: $out" ;; esac
  case $out in *"docs/notes.md"*) ;; *) fail "did not name docs/notes.md: $out" ;; esac
  case $out in *node_modules*) fail "named what setup makes again: $out" ;; esac
  [ "$(cat "$wt/.env" 2>/dev/null)" = secret ] || fail "the ignored file is gone"
  [ -f "$wt/node_modules/pkg/index.js" ] || fail "removed what setup makes before refusing"
}

case_task_finish_removes_what_setup_makes() {
  stub_just; task_demo api
  give_ignores api 'setup:\n\t@echo installing\n\nmade-by-setup:\n\t@echo node_modules/\n'
  "$E" task start demo ABC-1 >/dev/null || fail "task start exited non-zero"
  local wt=$T/abc-1-x/api out
  mkdir -p "$wt/node_modules/pkg/lib"; echo x > "$wt/node_modules/pkg/lib/index.js"
  out=$("$E" task finish demo ABC-1 2>&1) || fail "task finish exited non-zero: $out"
  [ ! -e "$T/abc-1-x" ] || fail "the task folder is still there"
  has_branch "$API" feat/abc-1-x && fail "the branch is still there"
  grep -qx -- "--justfile $wt/justfile made-by-setup" "$TMP/just-calls.log" ||
    fail "did not run the worktree's made-by-setup recipe: $(cat "$TMP/just-calls.log")"
  case $out in *node_modules*) fail "said a word about what setup makes again: $out" ;; esac
}

case_task_finish_without_just_keeps_ignored_files() {
  task_demo api
  give_ignores api 'made-by-setup:\n\t@echo node_modules/\n'
  "$E" task start demo ABC-1 >/dev/null || fail "task start exited non-zero"
  local wt=$T/abc-1-x/api out
  mkdir -p "$wt/node_modules/pkg"; echo x > "$wt/node_modules/pkg/index.js"
  out=$("$E" task finish demo ABC-1 2>&1) && fail "finished a task with ignored files and no just to ask"
  case $out in *api*"node_modules/pkg/index.js"*) ;; *) fail "did not name the ignored file: $out" ;; esac
  case $out in *"just is not installed"*) ;; *) fail "did not say why every ignored file counts: $out" ;; esac
  [ -f "$wt/node_modules/pkg/index.js" ] || fail "removed the ignored file"
}

# What gpui-shell writes into each mod folder it runs a mod from is not work
# in any repo, even with no just to ask, so a task that ran its mods finishes,
# and says nothing of those files.
case_task_finish_removes_what_gpui_shell_writes() {
  task_demo api
  give_ignores api 'made-by-setup:\n\t@echo node_modules/\n' 'gpui-kit.d.ts\njsconfig.json\n'
  "$E" task start demo ABC-1 >/dev/null || fail "task start exited non-zero"
  local wt=$T/abc-1-x/api out
  gpui_shell_ran "$wt/mods/one"; gpui_shell_ran "$wt"
  out=$("$E" task finish demo ABC-1 2>&1) || fail "task finish exited non-zero: $out"
  [ ! -e "$T/abc-1-x" ] || fail "the task folder is still there: $(ls -A "$T/abc-1-x" 2>&1)"
  has_branch "$API" feat/abc-1-x && fail "the branch is still there"
  case $out in *jsconfig.json* | *gpui-kit.d.ts*) fail "named what gpui-shell writes: $out" ;; esac
}

# Only what gpui-shell wrote goes: another ignored file is still work, and so
# is a jsconfig.json that is the repo's own, with no gpui-kit.d.ts beside it
# or no longer as gpui-shell wrote it.
case_task_finish_keeps_other_ignored_files_beside_gpui_shells() {
  task_demo api
  give_ignores api 'made-by-setup:\n\t@echo node_modules/\n' 'gpui-kit.d.ts\njsconfig.json\n'
  "$E" task start demo ABC-1 >/dev/null || fail "task start exited non-zero"
  local wt=$T/abc-1-x/api out
  gpui_shell_ran "$wt/mods/one"; gpui_shell_ran "$wt/mods/two"
  echo '{"compilerOptions": {}}' > "$wt/mods/two/jsconfig.json"
  mkdir -p "$wt/web"; cp "$wt/mods/one/jsconfig.json" "$wt/web/jsconfig.json"
  echo secret > "$wt/.env"
  out=$("$E" task finish demo ABC-1 2>&1) && fail "finished a task with ignored files that are work"
  case $out in *api*".env"*) ;; *) fail "did not name api and .env: $out" ;; esac
  case $out in *"mods/two/jsconfig.json"*) ;; *) fail "did not name the jsconfig.json that was changed: $out" ;; esac
  case $out in *"web/jsconfig.json"*) ;; *) fail "did not name the jsconfig.json with no gpui-kit.d.ts: $out" ;; esac
  case $out in *gpui-kit.d.ts* | *"mods/one/jsconfig.json"*) fail "named what gpui-shell writes: $out" ;; esac
  [ "$(cat "$wt/.env" 2>/dev/null)" = secret ] || fail "the ignored file is gone"
  [ -f "$wt/mods/one/gpui-kit.d.ts" ] || fail "removed what gpui-shell writes before refusing"
}

# ocnus's own repo says that what `herdr-app check` writes into a mod
# folder is made again, so a task that checked its mods finishes, and says
# nothing of those files.
case_task_finish_removes_what_herdr_check_writes() {
  stub_just; task_demo ocnus; give_ocnus_ignores
  "$E" task start demo ABC-1 >/dev/null || fail "task start exited non-zero"
  local wt=$T/abc-1-x/ocnus out
  herdr_check_wrote "$wt"
  out=$("$E" task finish demo ABC-1 2>&1) || fail "task finish exited non-zero: $out"
  [ ! -e "$T/abc-1-x" ] || fail "the task folder is still there: $(ls -A "$T/abc-1-x" 2>&1)"
  has_branch "$HOME/Dev/ocnus" feat/abc-1-x && fail "the branch is still there"
  case $out in *jsconfig.json* | *gpui-kit.d.ts*) fail "named what herdr-app check writes: $out" ;; esac
}

# Only what herdr-app check writes goes without a word: a note in ocnus's
# ignored docs/ is still work.
case_task_finish_keeps_other_ignored_files_of_ocnus() {
  stub_just; task_demo ocnus; give_ocnus_ignores
  "$E" task start demo ABC-1 >/dev/null || fail "task start exited non-zero"
  local wt=$T/abc-1-x/ocnus out
  herdr_check_wrote "$wt"
  mkdir -p "$wt/docs"; echo notes > "$wt/docs/notes.md"
  out=$("$E" task finish demo ABC-1 2>&1) && fail "finished a task with a note in docs/"
  case $out in *ocnus*"docs/notes.md"*) ;; *) fail "did not name ocnus and docs/notes.md: $out" ;; esac
  case $out in *jsconfig.json* | *gpui-kit.d.ts*) fail "named what herdr-app check writes: $out" ;; esac
  [ "$(cat "$wt/docs/notes.md" 2>/dev/null)" = notes ] || fail "the note is gone"
}

# What herdr/.gitignore ignores is what herdr-app check writes, so ocnus's
# made-by-setup has to print each of its patterns as seen from the repo's
# root. A pattern added there alone would count as work at task finish.
case_task_finish_knows_every_pattern_herdr_ignores() {
  stub_just
  local made line n=0
  made=$(just --justfile "$ROOT/justfile" made-by-setup 2>&1) ||
    { fail "ocnus's justfile has no made-by-setup recipe: $made"; return; }
  while IFS= read -r line || [ -n "$line" ]; do
    case ${line//[[:space:]]/} in '' | '#'*) continue ;; esac
    n=$((n + 1))
    grep -qxF -- "herdr/$line" <<<"$made" ||
      fail "made-by-setup does not print herdr/$line, as herdr/.gitignore has it: $made"
  done < "$ROOT/herdr/.gitignore"
  [ "$n" -gt 0 ] || fail "found no pattern in herdr/.gitignore"
}

# A locked worktree may have something still working in it, and a worktree on
# another branch is not the task's to delete.
case_task_finish_refuses_a_locked_or_moved_worktree() {
  finish_demo api web
  local out
  git -C "$API" worktree lock --reason "a session is in it" "$T/abc-1-x/api"
  git -C "$T/abc-1-x/web" switch -q -c other
  out=$("$E" task finish demo ABC-1 2>&1) && fail "finished a locked worktree and one on another branch"
  case $out in *api*"locked (a session is in it)"*web*"other"*) ;; *) fail "did not name the lock and the branch: $out" ;; esac
  has_branch "$HOME/Dev/web" other && has_branch "$HOME/Dev/web" feat/abc-1-x || fail "deleted a branch"
  [ -d "$T/abc-1-x/api" ] && [ -d "$T/abc-1-x/web" ] || fail "removed a worktree"
}

# Problems in two repos are both named in one run, and nothing changes: the
# task folder, each repo's worktrees and branches, and the tab.
case_task_finish_refusal_changes_nothing() {
  finish_demo api web
  local a=$T/abc-1-x/api w=$T/abc-1-x/web web=$HOME/Dev/web out before
  commit_in "$a" f.txt "feat: not merged"
  echo x > "$w/untracked.txt"
  herdr_shows_the_task
  snapshot() {
    (cd "$T" && find . -print | LC_ALL=C sort)
    git -C "$API" worktree list --porcelain; git -C "$web" worktree list --porcelain
    git -C "$API" for-each-ref refs/heads; git -C "$web" for-each-ref refs/heads
  }
  before=$(snapshot)
  out=$("$E" task finish demo ABC-1 2>&1) && fail "finished a task that would lose work"
  case $out in *api*"feat: not merged"*web*"untracked.txt"*) ;; *) fail "did not name both repos' problems in one run: $out" ;; esac
  case $out in *"othing was removed"*) ;; *) fail "did not say that nothing was removed: $out" ;; esac
  [ "$(snapshot)" = "$before" ] || fail "something changed: $(diff <(echo "$before") <(snapshot))"
  [ "$(tab_closes)" = 0 ] || fail "closed the tab: $(cat "$TMP/herdr-calls.log")"
}

# Closing the tab the command runs in hangs up its shell, and the command with
# it. Everything else has been done by then, and said.
case_task_finish_from_its_own_tab() {
  finish_demo api
  local wt=$T/abc-1-x/api rc=0
  commit_in "$wt" f.txt
  merge_on_origin "$wt"
  herdr_shows_the_task
  stand_in "$TMP/bin/herdr-app" <<EOF
#!/usr/bin/env bash
echo "\$*" >> "$TMP/herdr-calls.log"
[ "\$1" = status ] && echo '  "layout": "test",'
[ "\$1" = ls ] && cat "$TMP/herdr-ls.json"
[ "\$2" = tab.close ] && kill -HUP "\$PPID"
exit 0
EOF
  (cd "$wt" && "$E" task finish demo ABC-1) > "$TMP/out" 2>&1 || rc=$?
  [ "$rc" = 129 ] || fail "the command was not hung up by its tab closing (exit $rc): $(cat "$TMP/out")"
  [ ! -e "$T/abc-1-x" ] || fail "the task folder is still there"
  [ "$(worktrees_of "$API")" = 1 ] || fail "git still lists the worktree"
  has_branch "$API" feat/abc-1-x && fail "the branch is still there"
  grep -q "Finished task 'abc-1-x'" "$TMP/out" || fail "did not say it finished before its tab closed: $(cat "$TMP/out")"
  [ "$(last_call)" = 'do tab.close {"id":"tbtask"}' ] || fail "closing the tab was not the last call: $(last_call)"
}

# With the app closed, the task's tab is its terminals in herdr-core, found by
# their labels. Each is ended, the one the command runs in last, since ending
# it ends the command. Another task's terminal, and one of another space with
# a tab of the same name, are left running.
case_task_finish_kills_the_terminals_with_the_app_closed() {
  finish_demo api
  local wt=$T/abc-1-x/api out
  commit_in "$wt" f.txt
  merge_on_origin "$wt"
  jq -n '{terminals: [
    {address: "t1", labels: {"ocnus.space": "demo", "ocnus.card": "ABC-1", "ocnus.tab": "abc-1-x"}},
    {address: "t2", labels: {"ocnus.space": "demo", "ocnus.card": "ABC-1", "ocnus.tab": "abc-1-x"}},
    {address: "t3", labels: {"ocnus.space": "demo", "ocnus.card": "ABC-2", "ocnus.tab": "abc-2-y"}},
    {address: "t4", labels: {"ocnus.space": "other", "ocnus.card": "ABC-1", "ocnus.tab": "abc-1-x"}}]}' > "$TMP/hc-ls.json"
  app_closed; : > "$TMP/herdr-calls.log"; : > "$TMP/hc-calls.log"
  out=$(HC_TERMINAL_ID=t1 "$E" task finish demo ABC-1 2>&1) || fail "task finish exited non-zero: $out"
  [ ! -e "$T/abc-1-x" ] || fail "the task folder is still there"
  has_branch "$API" feat/abc-1-x && fail "the branch is still there"
  grep -qx 'ls --json --label ocnus.space=demo --label ocnus.tab=abc-1-x' <<<"$(hc_calls)" ||
    fail "did not ask herdr-core for the task's terminals by their labels: $(hc_calls)"
  [ "$(hc_calls | grep '^kill ' | tr '\n' ' ')" = 'kill t2 kill t1 ' ] ||
    fail "did not end the task's two terminals, its own last: $(hc_calls)"
  [ "$(tab_closes)" = 0 ] || fail "asked the closed app to close a tab: $(cat "$TMP/herdr-calls.log")"
  case $out in *"Finished task 'abc-1-x'"*"t2"*"t1"*) ;; *) fail "did not say it finished, then which terminals it ended: $out" ;; esac
  case $out in *"not running"*) fail "said something is not running: $out" ;; esac
}

case_task_finish_with_no_task() {
  task_demo api
  # ABC-12's task is not ABC-1's.
  linear_answers "$(card_answer ABC-12 Y feat)"
  "$E" task start demo ABC-12 >/dev/null || fail "task start exited non-zero"
  local before out
  before=$(machine_snapshot)
  out=$("$E" task finish demo ABC-1 2>&1) && fail "task finish exited zero with no task"
  case $out in *ABC-1[!0-9]*) ;; *) fail "the message does not name the card: $out" ;; esac
  [ "$(machine_snapshot)" = "$before" ] || fail "changed the machine"
  [ -d "$T/abc-12-y/api" ] || fail "touched another card's task"
}
