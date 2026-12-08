# Tests for what each command counts as a card's task folder, at
# tasks/<card> or tasks/<card>-* in a space: a folder, a link to a folder, a
# link that leads nowhere or a plain file. Each keeps the rule it has, on
# purpose: task_folder, chain_has_task and stack_cards count a folder or a
# link to one, and throw_task_away and discard_task, which remove worktrees,
# count only a folder that is not a link. What task new on a research card
# counts is in test/task-research.sh. Sourced by test/run.sh.

# What the task areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/task.sh"

# Run the CLI's function $1, with the arguments after it, as the CLI has it:
# in a bash that has run the head of the case's cli/ocnus, everything before
# `# --- the rest of the CLI`, then sourced each file in cli/lib/, as
# case_each_lib_loads_alone in test/install.sh loads them. It prints what
# the function prints, and exits as the function returns, or as it dies.
cli_call() {
  sed '/^# --- the rest of the CLI/,$d' "$E" > "$REPO/cli/head"
  {
    cat "$REPO/cli/head"
    # shellcheck disable=SC2016
    printf 'for part in "$REPO"/cli/lib/*.sh; do . "$part"; done\n'
    printf '%q ' "$@"
    echo
  } > "$REPO/cli/call"
  bash "$REPO/cli/call"
}

# The space demo's folder, $D, with an empty folder of tasks, $T, and where
# a real repo, api, goes, $API. No space is made: each function is given the
# space's folder.
folders_demo() {
  D=$P/demo T=$P/demo/tasks API=$HOME/Dev/api
  mkdir -p "$T"
}

# Empty the folder of tasks and $TMP/elsewhere, with every worktree of api
# in them, so that a case can try another call from the start.
fresh() {
  rm -rf "$T"/* "$TMP/elsewhere"
  [ ! -d "$API" ] || git -C "$API" worktree prune
}

# A worktree of api at $2/api, for the call $1 to find: detached for throw,
# as task new makes a research card's, and for check and discard on the
# task's branch, chore/<the folder's name>, as task start makes a quick
# card's.
worktree_for() {
  [ -d "$API" ] || make_git_repo "$API"
  if [ "$1" = throw ]; then git -C "$API" worktree add -q --detach "$2/api"
  else git -C "$API" worktree add -q -B "chore/${2##*/}" "$2/api"
  fi
}

# Whether git has the worktree $1 of api on its list.
has_worktree() { grep -qxF "worktree $1" <<<"$(git -C "$API" worktree list --porcelain)"; }

# Run the call $1 for ABC-1 in demo: throw is throw_task_away, check is
# discard_task --check, and discard is discard_task.
throw_call() {
  case $1 in
    throw) cli_call throw_task_away "$D" ABC-1 ;;
    check) cli_call discard_task --check "$D" ABC-1 ;;
    discard) cli_call discard_task "$D" ABC-1 ;;
  esac
}

# One helper finds a card's task folders: the only loop in cli/lib over the
# names tasks/<card> and tasks/<card>-* is task_folders', in finish.sh, so
# that each command that looks for them calls it, with its own rule, and has
# no loop of its own.
case_one_loop_finds_a_cards_task_folders() {
  local loops
  loops=$(cd "$ROOT" && awk '
    /^[A-Za-z_][A-Za-z0-9_]*\(\) *\{/ { fn = $1; sub(/\(\).*/, "", fn) }
    /^[[:space:]]*for [A-Za-z_]+ in .*\/tasks\// { print FILENAME " " fn }' cli/lib/*.sh)
  [ "$loops" = 'cli/lib/finish.sh task_folders' ] ||
    fail "a card's task folders are found by other loops than task_folders' one:
$loops"
}

# With no card, '' in its place, task_folders lists every name in tasks/
# that the rule counts, then the names that start with a dot, as uninstall
# --purge finds every task with the real rule (uninstall_worktrees, in
# uninstall.sh). With an empty tasks/ it lists nothing.
case_task_folders_with_no_card_lists_every_task() {
  folders_demo
  local rule out got=''
  for rule in real folder any; do
    out=$(cli_call eval "task_folders $(printf %q "$D") '' $rule"'; printf "%s\n" ${TASK_FOLDERS[@]+"${TASK_FOLDERS[@]}"}' 2>&1) ||
      fail "task_folders with no card and the $rule rule failed on an empty tasks/: $out"
    [ -z "$out" ] || fail "task_folders with no card and the $rule rule listed something in an empty tasks/: $out"
  done
  put_at folder "$T/abc-1-x"
  put_at link "$T/abc-12-y"
  put_at nowhere "$T/def-2"
  put_at file "$T/notes"
  put_at folder "$T/.ghi-3-z"
  for rule in real folder any; do
    out=$(cli_call eval "task_folders $(printf %q "$D") '' $rule"'; printf "%s\n" ${TASK_FOLDERS[@]+"${TASK_FOLDERS[@]}"}' 2>&1) ||
      fail "task_folders with no card and the $rule rule failed: $out"
    got="$got $rule:$(printf '%s\n' "$out" | sed 's|.*/||' | paste -sd, -)"
  done
  [ "$got" = ' real:abc-1-x,.ghi-3-z folder:abc-1-x,abc-12-y,.ghi-3-z any:abc-1-x,abc-12-y,def-2,notes,.ghi-3-z' ] ||
    fail "task_folders with no card did not list every task folder the rule counts:$got"
}

# task_folder counts a folder, or a link to one, as the card's task, and
# not a link that leads nowhere or a plain file: with one of those alone,
# the card has no task. tasks/<card> counts as tasks/<card>-* does, and a
# folder and a link to another are two task folders. tasks/abc-12-x is not
# ABC-1's.
case_task_folder_counts_a_folder_or_a_link_to_one() {
  folders_demo
  local kind out got=''
  for kind in folder link nowhere file; do
    put_at "$kind" "$T/abc-1-x"
    if out=$(cli_call task_folder "$D" ABC-1 2>&1); then
      [ "$out" = "$T/abc-1-x" ] && got="$got $kind:task" || got="$got $kind:($out)"
    else
      case $out in *"ABC-1 has no task on this machine"*) got="$got $kind:none" ;; *) got="$got $kind:($out)" ;; esac
    fi
  done
  [ "$got" = ' folder:task link:task nowhere:none file:none' ] ||
    fail "task_folder did not count a folder or a link to one alone:$got"
  fresh
  put_at link "$T/abc-1"
  out=$(cli_call task_folder "$D" ABC-1 2>&1) && [ "$out" = "$T/abc-1" ] ||
    fail "task_folder did not count a link to a folder at tasks/abc-1: $out"
  put_at folder "$T/abc-1-x"
  out=$(cli_call task_folder "$D" ABC-1 2>&1) && fail "task_folder took one of a folder and a link to another: $out"
  case $out in *"ABC-1 has more than one task folder in $T: abc-1 abc-1-x."*) ;; *) fail "task_folder did not name a folder and a link to another as two: $out" ;; esac
  fresh
  put_at folder "$T/abc-12-x"
  out=$(cli_call task_folder "$D" ABC-1 2>&1) && fail "task_folder took tasks/abc-12-x for ABC-1's: $out"
}

# chain_has_task counts a folder, or a link to one, as the card's task, as
# task_folder does, and not a link that leads nowhere or a plain file.
case_chain_has_task_counts_a_folder_or_a_link_to_one() {
  folders_demo
  local kind got=''
  cli_call chain_has_task "$D" ABC-1 && got=' empty:task' || got=' empty:none'
  for kind in folder link nowhere file; do
    put_at "$kind" "$T/abc-1-x"
    cli_call chain_has_task "$D" ABC-1 && got="$got $kind:task" || got="$got $kind:none"
  done
  [ "$got" = ' empty:none folder:task link:task nowhere:none file:none' ] ||
    fail "chain_has_task did not count a folder or a link to one alone:$got"
}

# stack_cards lists a stacked card whose task is on this machine, and counts
# a folder, or a link to one, as its task, as task_folder does, and not a
# link that leads nowhere or a plain file.
case_stack_cards_counts_a_folder_or_a_link_to_one() {
  folders_demo
  local kind out got='' sep=$'\x1f'
  cli_call stack_table || { fail "could not make the stacks table"; return; }
  store_q "insert into stacks (space, card, repo, below, base, sha, at)
    values ('demo', 'ABC-1', 'api', 'ABC-0', 'chore/abc-0-x', '0000000', '2026-01-01T00:00:00Z');" >/dev/null
  for kind in folder link nowhere file; do
    put_at "$kind" "$T/abc-1-x"
    out=$(cli_call stack_cards 2>&1) || got="$got $kind:failed($out)"
    case $out in
      "demo${sep}ABC-1") got="$got $kind:listed" ;;
      '') got="$got $kind:left" ;;
      *) got="$got $kind:($out)" ;;
    esac
  done
  [ "$got" = ' folder:listed link:listed nowhere:left file:left' ] ||
    fail "stack_cards did not count a folder or a link to one alone:$got"
}

# throw_task_away and discard_task, with --check or not, count only a folder
# that is not a link. A link to a folder, a link that leads nowhere or a
# plain file is no task to them: each returns 0, says nothing and removes
# nothing, through the link or otherwise. The worktree in the folder a link
# leads to stays, and so does its branch.
case_throwing_away_passes_over_links_and_files() {
  folders_demo
  local call kind out
  for call in throw check discard; do
    for kind in link nowhere file; do
      fresh
      put_at "$kind" "$T/abc-1-x"
      [ "$kind" != link ] || worktree_for "$call" "$TMP/elsewhere/abc-1-x"
      out=$(throw_call "$call" 2>&1) || fail "$call with a $kind failed: $out"
      [ -z "$out" ] || fail "$call with a $kind said something: $out"
      case $kind in
        link)
          [ -L "$T/abc-1-x" ] || fail "$call removed a link to a folder"
          [ -f "$TMP/elsewhere/abc-1-x/api/.git" ] && has_worktree "$TMP/elsewhere/abc-1-x/api" ||
            fail "$call removed the worktree in the folder a link leads to"
          [ "$call" = throw ] || has_branch "$API" chore/abc-1-x || fail "$call deleted the branch of a worktree behind a link"
          ;;
        nowhere) [ -L "$T/abc-1-x" ] || fail "$call removed a link that leads nowhere" ;;
        file) [ -f "$T/abc-1-x" ] || fail "$call removed a plain file" ;;
      esac
    done
  done
}

# Beside a link to another folder, the one folder that is not a link is the
# card's task to throw_task_away and discard_task: --check passes it, and
# both throw it away, worktree, branch and all for discard_task. The link,
# the folder it leads to, the worktree there and its branch stay.
case_throwing_away_takes_the_real_folder_beside_a_link() {
  folders_demo
  local call out
  for call in throw check discard; do
    fresh
    put_at folder "$T/abc-1-x"
    worktree_for "$call" "$T/abc-1-x"
    put_at link "$T/abc-1-y"
    worktree_for "$call" "$TMP/elsewhere/abc-1-y"
    out=$(throw_call "$call" 2>&1) || fail "$call failed with a folder beside a link: $out"
    if [ "$call" = check ]; then
      [ -z "$out" ] || fail "check said something: $out"
      [ -d "$T/abc-1-x/api" ] && has_worktree "$T/abc-1-x/api" || fail "check removed the folder"
      has_branch "$API" chore/abc-1-x || fail "check deleted the folder's branch"
    else
      case $out in *"Throwing away ABC-1's task, tasks/abc-1-x"*"folder    tasks/abc-1-x removed"*) ;; *) fail "$call did not say it threw away tasks/abc-1-x: $out" ;; esac
      [ ! -e "$T/abc-1-x" ] || fail "$call did not remove the folder: $out"
      ! has_worktree "$T/abc-1-x/api" || fail "$call left git's record of the folder's worktree"
      [ "$call" = throw ] || ! has_branch "$API" chore/abc-1-x || fail "discard did not delete the folder's branch"
    fi
    case $out in *abc-1-y*) fail "$call named the link: $out" ;; esac
    [ -L "$T/abc-1-y" ] || fail "$call removed the link"
    [ -f "$TMP/elsewhere/abc-1-y/api/.git" ] && has_worktree "$TMP/elsewhere/abc-1-y/api" ||
      fail "$call removed the worktree in the folder the link leads to"
    [ "$call" = throw ] || has_branch "$API" chore/abc-1-y || fail "$call deleted the branch of the worktree behind the link"
  done
}

# Two folders that are not links are two task folders to throw_task_away
# and discard_task: each, --check too, says the card has more than one,
# naming them, fails, and removes nothing.
case_throwing_away_refuses_two_real_folders() {
  folders_demo
  local call out code f
  for call in throw check discard; do
    fresh
    put_at folder "$T/abc-1-x"
    worktree_for "$call" "$T/abc-1-x"
    put_at folder "$T/abc-1-y"
    worktree_for "$call" "$T/abc-1-y"
    out=$(throw_call "$call" 2>&1)
    code=$?
    [ "$code" = 1 ] || fail "$call exited $code, not 1, with two task folders: $out"
    [ "$out" = "ABC-1's task was not thrown away: ABC-1 has more than one task folder in $T: abc-1-x abc-1-y." ] ||
      fail "$call did not say ABC-1 has two task folders: $out"
    for f in "$T/abc-1-x" "$T/abc-1-y"; do
      [ -f "$f/api/.git" ] && has_worktree "$f/api" || fail "$call removed ${f##*/} or its worktree"
      [ "$call" = throw ] || has_branch "$API" "chore/${f##*/}" || fail "$call deleted ${f##*/}'s branch"
    done
  done
}
