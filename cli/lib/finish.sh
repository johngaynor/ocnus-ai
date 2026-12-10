# Finishing a task: once its work has merged, remove what `task start` made
# for it. Sourced by cli/ocnus.

# `task finish` removes a task's worktrees, its branch in each repo and its
# folder, and deletes from origin the wip ref a hand-off of its build phase
# left (wip_clear, in handover.sh), unless neither the task's branch nor the
# default branch has its commit, as one a take left, then closes its tab, or with the Herdr
# app closed ends the task's terminals in herdr-core. Like `task start`, it
# checks everything before it changes anything, and here the checks are
# what keep work safe. It removes nothing when that would lose work, and
# names every problem in every repo of the task in one go. What would be
# lost:
#   - changes that are not committed: staged, unstaged or untracked;
#   - commits on the branch that are neither in the remote's default branch
#     nor in the head of the branch's pull request as it merged, which the
#     forge is asked about (finish_landed), even pushed ones, such as a fix
#     pushed after the pull request merged;
#   - ignored files that the repo's setup does not make again (setup_makes,
#     in recipes.sh), which `git worktree remove` deletes without a word,
#     other than what gpui-shell writes into a mod's folder (gpui_shells);
#   - anything in the task folder outside its worktrees.
# scripts/after-merge makes the same checks for Claude Code's own worktrees.
# A task that would lose work is still removed by hand.

# Lines on stdin, indented under a heading: at most 20, then how many more.
listed() { awk 'NR <= 20 { print "    " $0 } END { if (NR > 20) print "    and " NR - 20 " more" }'; }

# Print the lines on stdin, paths in the worktree $1, that are not what
# gpui-shell wrote. gpui-shell, which runs Herdr's mods, writes two files into
# the folder of each mod it runs, in any repo and whatever its setup says:
# gpui-kit.d.ts, which it rewrites on every run, and jsconfig.json, which it
# writes once, when there is none, and which is then the user's. So any
# gpui-kit.d.ts goes, but a jsconfig.json goes only while it is still
# gpui-shell's: it says it was written by gpui-shell, and a gpui-kit.d.ts is
# beside it. A jsconfig.json of the repo's own is still work.
gpui_shells() {
  local wt=$1 f
  while IFS= read -r f; do
    case /$f in
      */gpui-kit.d.ts) continue ;;
      */jsconfig.json)
        [ -f "$wt/${f%jsconfig.json}gpui-kit.d.ts" ] &&
          grep -qF 'Written once by gpui-shell' "$wt/$f" 2>/dev/null && continue
        ;;
    esac
    printf '%s\n' "$f"
  done
}

# A card's task folders on this machine, in TASK_FOLDERS: what is at
# tasks/<card>, then at tasks/<card>-*, in the order of their names, with the
# card in lower case, that the rule $3 counts as one. tasks/abc-12-… is not
# ABC-1's. With no card, '' in its place, it is every name in tasks/ that
# the rule counts, then those that start with a dot. Each command that looks
# for a card's task, or for every task, finds it here, and keeps the rule it
# has, on purpose:
#   folder  a folder, or a link to one: task_folder, chain_has_task and
#           stack_cards (stack.sh), which only read what they find.
#   real    a folder that is not a link: throw_task_away and discard_task,
#           which remove what they find, so never through a link, and
#           uninstall_worktrees (uninstall.sh), with no card, which finds
#           the worktrees in every task that uninstall --purge removes.
#   any     anything there, a plain file or a link that leads nowhere too:
#           task new's check on a researched card (task.sh), which makes
#           its research task at one of those names, so nothing there may be
#           in the way.
# An array, so that a name with any character in it stays whole.
#   task_folders <the space's folder> <card ID, or ''> <folder|real|any>
TASK_FOLDERS=()
task_folders() {
  local low f
  case $3 in folder | real | any) ;; *) die "task_folders has no rule '$3': it takes folder, real or any." ;; esac
  low=$(printf '%s' "$2" | tr '[:upper:]' '[:lower:]')
  TASK_FOLDERS=()
  for f in "$1/tasks/"* "$1/tasks/".[!.]* "$1/tasks/"..?*; do
    if [ -n "$low" ]; then
      case ${f##*/} in "$low" | "$low"-*) ;; *) continue ;; esac
    fi
    case $3 in
      folder) [ -d "$f" ] || continue ;;
      real) [ -d "$f" ] && [ ! -L "$f" ] || continue ;;
      any) [ -e "$f" ] || [ -L "$f" ] || continue ;;
    esac
    TASK_FOLDERS+=("$f")
  done
}

# Print the folder of a card's task, or stop when it has none on this
# machine: tasks/<card>-<short name>, or tasks/<card> for a title with no
# plain words, as `task build` finds it. A folder, or a link to one, counts
# (task_folders' folder rule). Linear is not asked.
#   $1 the space's folder   $2 the card, in upper case
task_folder() {
  local dir=$1 card=$2
  task_folders "$dir" "$card" folder
  case ${#TASK_FOLDERS[@]} in
    0) die "$card has no task on this machine: there is no folder for it in $dir/tasks. Nothing was changed." ;;
    1) printf '%s\n' "${TASK_FOLDERS[0]}" ;;
    *) die "$card has more than one task folder in $dir/tasks: ${TASK_FOLDERS[*]##*/}. Remove the ones that are not its task by hand, then run this again. Nothing was changed." ;;
  esac
}

# Print the repo a worktree is of: the folder that holds the git common dir
# git names for it, or the common dir itself for a bare repo. It fails when
# git names none, as for a .git file that leads nowhere.
#   worktree_repo <the worktree>
worktree_repo() {
  local common
  common=$(cd "$1" 2>/dev/null && c=$(git rev-parse --git-common-dir 2>/dev/null) && [ -n "$c" ] &&
    cd "$c" 2>/dev/null && pwd -P) || return 1
  [ "${common##*/}" != .git ] || common=${common%/.git}
  printf '%s\n' "$common"
}

# Print git's record of a worktree, from `git worktree list --porcelain` in
# its repo: its worktree and HEAD lines, branch or detached, and locked when
# it is locked. Nothing when git has no record of it.
#   $1 the repo   $2 the worktree's real path
worktree_record() {
  local repo=$1 want=$2 line on=0
  while IFS= read -r line; do
    case $line in
      'worktree '*)
        on=0
        [ "$(cd -P "${line#worktree }" 2>/dev/null && pwd)" != "$want" ] || on=1
        ;;
    esac
    [ "$on" = 0 ] || printf '%s\n' "$line"
  done < <(git -C "$repo" worktree list --porcelain 2>/dev/null)
}

# What check_worktree found: the problems, as lines under the worktree's name,
# those it found before it looked at the branch's commits in WT_BEFORE and
# the rest in FOUND, and the repo, branch and commit to remove once there are
# none. WT_BASE is the default branch, as origin/<branch>, when the
# worktree's HEAD is not in it, so that finish_landed asks the forge about
# the branch's pull request, and empty otherwise.
FOUND='' WT_BEFORE='' WT_REPO='' WT_BRANCH='' WT_HEAD='' WT_BASE=''
add_problem() { FOUND=$FOUND$*$'\n'; }
add_list() { FOUND=$FOUND$(listed)$'\n'; }

# Check one worktree of a task for what removing it would lose. It changes
# nothing but the repo's copy of origin, which it fetches.
#   $1 the worktree   $2 the task's name   $3 a folder for the checks' files
check_worktree() {
  local wt=$1 task=$2 scratch=$3 record out base why
  FOUND='' WT_BEFORE='' WT_REPO='' WT_BRANCH='' WT_HEAD='' WT_BASE=''
  # git names the worktree's repo. A .git file that leads nowhere names none.
  if ! WT_REPO=$(worktree_repo "$wt"); then
    WT_REPO=''
    add_problem "  git cannot read it as a worktree, so what removing it would lose is not known"
    return 0
  fi
  record=$(worktree_record "$WT_REPO" "$(cd -P "$wt" && pwd)")
  if [ -z "$record" ]; then
    add_problem "  $WT_REPO has no record of it as a worktree, so what removing it would lose is not known"
    return 0
  fi
  WT_HEAD=$(printf '%s\n' "$record" | sed -n 's/^HEAD //p')
  WT_BRANCH=$(printf '%s\n' "$record" | sed -n 's|^branch refs/heads/||p')

  if grep -q '^locked\( \|$\)' <<<"$record"; then
    why=$(printf '%s\n' "$record" | sed -n 's/^locked \{0,1\}//p')
    add_problem "  it is locked${why:+ ($why)}: something may still be working in it"
  fi
  if [ -z "$WT_BRANCH" ]; then
    add_problem "  it is not on a branch, so it is not on the task's branch"
  elif ! valid_branch "$WT_BRANCH" || [ "$(task_name "$WT_BRANCH")" != "$task" ]; then
    add_problem "  it is on the branch $WT_BRANCH, not on the task's branch"
  fi

  # Every commit up to the worktree's HEAD has to be in the remote's default
  # branch, by ancestry, as once its pull request merged with a merge
  # commit. When some are not, as once it merged by squash or rebase, the
  # forge is asked about the branch's pull request, for every worktree of the
  # task at once, once each has been checked (finish_landed), and only the
  # commits that are not in its head as it merged either are named. A fetch
  # that fails leaves what is local, which can only refuse more.
  if has_origin "$WT_REPO" && ! git -C "$WT_REPO" fetch -q origin 2>/dev/null; then
    say "  warning: could not fetch ${wt##*/}; checking it against what is local"
  fi
  base=$(base_ref "$WT_REPO" 2>/dev/null) || base=
  if [ -z "$base" ] || [ "$base" = "$WT_BRANCH" ] || ! resolves "$WT_REPO" "$base"; then
    add_problem "  it has no default branch to check the branch's commits against"
  elif ! git -C "$WT_REPO" merge-base --is-ancestor "$WT_HEAD" "$base" 2>/dev/null; then
    WT_BASE=$base
  fi
  WT_BEFORE=$FOUND FOUND=''

  # Changed, staged and untracked files, each one by name.
  if ! out=$(git -C "$wt" status --porcelain --untracked-files=all 2>&1); then
    add_problem "  git status failed, so what is not committed is not known:"
    add_list <<< "$out"
  elif [ -n "$out" ]; then
    add_problem "  changes that are not committed:"
    add_list <<< "$out"
  fi

  # Ignored files, file by file: each counts as work unless it is, or is in,
  # something the patterns that setup_makes prints match, or is what
  # gpui-shell wrote (gpui_shells). git quotes an odd name the same way in
  # both lists, so they can be compared line by line; a quoted name is never
  # taken for gpui-shell's, so it counts as work.
  if ! git -C "$wt" ls-files --others --ignored --exclude-standard > "$scratch/ignored" 2>/dev/null; then
    add_problem "  git could not list its ignored files, so what removing it would lose is not known"
  elif [ -s "$scratch/ignored" ]; then
    why=''
    if setup_makes "$wt" > "$scratch/patterns" 2> "$scratch/why"; then
      git -C "$wt" ls-files --others --ignored --exclude-from="$scratch/patterns" > "$scratch/made" 2>/dev/null ||
        { why="git could not read what its made-by-setup recipe printed"; : > "$scratch/made"; }
    else
      why=$(head -n 1 "$scratch/why"); : > "$scratch/made"
    fi
    out=$(awk 'FILENAME == ARGV[1] { made[$0]; next } !($0 in made)' "$scratch/made" "$scratch/ignored" |
      gpui_shells "$wt")
    if [ -n "$out" ]; then
      if [ -n "$why" ]; then add_problem "  ignored files, all of them counted as work since $why:"
      else add_problem "  ignored files that its setup does not make again:"
      fi
      add_list <<< "$out"
    fi
  fi
}

# What task_to_throw_away found of a card's task: its folder, THROW_DIR, empty
# when the card has none, and each worktree in it, in the order of their
# names. Each worktree is at the same place in each list: its path, its repo,
# git's record of it, its branch, and the line to say when git shows
# something wrong with it, or nothing. Not task_worktrees' TASK_WTS
# (merges.sh), which holds the worktrees of a task the watch reads.
THROW_DIR='' THROW_WTS=() THROW_REPOS=() THROW_RECORDS=() THROW_BRANCHES=() THROW_PROBLEMS=()

# The opening throw_task_away and discard_task share. It finds the card's one
# task folder that is not a link, task_folders' real rule, since they remove
# what it finds, and reads each worktree in it into the lists above: each
# folder there that is not a link and has a .git file. Two problems are the
# same for both, and stop both: a worktree git cannot read, so that its repo
# is not known, and one its repo has no record of. It returns 0 with
# THROW_DIR empty when the card has no such folder, and says so and returns
# 1, finding nothing, when it has more than one.
#   task_to_throw_away <the space's folder> <card ID, in upper case>
task_to_throw_away() {
  local dir=$1 card=$2 f repo record problem
  THROW_DIR='' THROW_WTS=() THROW_REPOS=() THROW_RECORDS=() THROW_BRANCHES=() THROW_PROBLEMS=()
  task_folders "$dir" "$card" real
  case ${#TASK_FOLDERS[@]} in
    0) return 0 ;;
    1) THROW_DIR=${TASK_FOLDERS[0]} ;;
    *) say "$card's task was not thrown away: $card has more than one task folder in $dir/tasks: ${TASK_FOLDERS[*]##*/}."
       return 1 ;;
  esac
  for f in "$THROW_DIR"/* "$THROW_DIR"/.[!.]* "$THROW_DIR"/..?*; do
    [ -f "$f/.git" ] && [ ! -L "$f" ] || continue
    record='' problem=''
    if ! repo=$(worktree_repo "$f"); then
      repo='' problem="  ${f##*/}: git cannot read it as a worktree"
    else
      record=$(worktree_record "$repo" "$(cd -P "$f" && pwd)")
      [ -n "$record" ] || problem="  ${f##*/}: ${repo##*/} has no record of it as a worktree"
    fi
    THROW_WTS+=("$f") THROW_REPOS+=("$repo") THROW_RECORDS+=("$record")
    THROW_BRANCHES+=("$(printf '%s\n' "$record" | sed -n 's|^branch refs/heads/||p')")
    THROW_PROBLEMS+=("$problem")
  done
}

# Throw a researched card's research task away, once the card is approved
# (`task handoff`, in handoff.sh), once it has been closed before then
# (`task close`, in close.sh), or once it is handed over (handover.sh):
# remove each of its worktrees with --force, though the
# agent's runs left files in it, changed, untracked or ignored, then the
# folder, with the links to the space's doc and anything else the runs left
# there. Its worktrees are detached, as `task new` made them, so there is no
# branch to delete. The card's task is found by task_to_throw_away: unlike
# task_folder, it counts only a folder that is not a link, so nothing is
# removed through a link. A card with none has nothing to throw away.
#
# Unlike `task finish`, it throws away what is not committed, since a
# research task is the agent's to run code in, and nothing in it is kept. But it checks each worktree before it removes anything, and removes
# nothing when one is not as `task new` made it: on a branch, which may hold
# work and would be left behind, locked, or one git cannot read. Then it says
# why, and fails, leaving the task as it was.
#   throw_task_away <the space's folder> <card ID, in upper case>
throw_task_away() {
  local dir=$1 card=$2 tdir f repo record branch problems='' i
  task_to_throw_away "$dir" "$card" || return 1
  [ -n "$THROW_DIR" ] || return 0
  tdir=$THROW_DIR
  for ((i = 0; i < ${#THROW_WTS[@]}; i++)); do
    f=${THROW_WTS[$i]} record=${THROW_RECORDS[$i]} branch=${THROW_BRANCHES[$i]}
    if [ -n "${THROW_PROBLEMS[$i]}" ]; then
      problems=$problems${THROW_PROBLEMS[$i]}$'\n'
    elif grep -q '^branch ' <<<"$record"; then
      problems=$problems"  ${f##*/}: it is on the branch ${branch:-that git names}, not detached as task new made it"$'\n'
    elif grep -q '^locked\( \|$\)' <<<"$record"; then
      problems=$problems"  ${f##*/}: it is locked, so something may still be working in it"$'\n'
    fi
  done
  if [ -n "$problems" ]; then
    printf "%s's task, %s, was not thrown away, since a worktree in it is not as task new made it:\n%s" \
      "$card" "${tdir#"$dir"/}" "$problems"
    return 1
  fi

  # The command may be running in a worktree it is about to remove.
  cd "$dir"
  say "Throwing away $card's task, ${tdir#"$dir"/}"
  for ((i = 0; i < ${#THROW_WTS[@]}; i++)); do
    f=${THROW_WTS[$i]} repo=${THROW_REPOS[$i]}
    if ! git -C "$repo" worktree remove --force "$f"; then
      say "  worktree  ${f##*/} could not be removed (git says why above), so it and the rest of the task were left."
      return 1
    fi
    say "  worktree  ${f##*/} removed"
  done
  # Every worktree is removed by now, so what is left is the links and what
  # the agent's runs left beside the worktrees.
  rm -rf "$tdir" 2>/dev/null || true
  if [ -e "$tdir" ]; then
    say "  folder    ${tdir#"$dir"/} could not be removed whole."
    return 1
  fi
  say "  folder    ${tdir#"$dir"/} removed"
}

# Whether the folder $3, where `task start` would make the card's task, is
# the card's research task, left behind when it should have been thrown
# away at the card's approval: the one task task_to_throw_away finds for the
# card, holding at least one worktree, each one git can read and detached,
# as `task new` made them. A researched card's research task has the name
# its task takes, so `task start` asks it to say what is in the way.
#   research_task_left <the space's folder> <card ID, in upper case> <the folder>
research_task_left() {
  local dir=$1 card=$2 tdir=$3 i
  task_to_throw_away "$dir" "$card" >/dev/null || return 1
  [ -n "$THROW_DIR" ] && [ "$THROW_DIR" = "$tdir" ] && [ "${#THROW_WTS[@]}" -gt 0 ] || return 1
  for ((i = 0; i < ${#THROW_WTS[@]}; i++)); do
    [ -z "${THROW_PROBLEMS[$i]}" ] || return 1
    ! grep -q '^branch ' <<< "${THROW_RECORDS[$i]}" || return 1
  done
}

# Throw away the task of a quick card whose build step handed it back for
# the full write-up (`task close --task`, in close.sh): remove each of its
# worktrees with --force, delete the task's branch in each repo with -D, then
# remove the folder, with the links to the space's doc and anything else left
# there, and deletes from origin the wip ref each hand-off of the build
# phase pushed the task's commits to (holder_sync, in linear-holder.sh), as
# wip_clear finds it, unless neither the task's branch nor the default
# branch has its commit, as one a take left, which holds work nothing else
# does and is left, saying so. The card's task is found by task_to_throw_away, as
# throw_task_away finds it: unlike task_folder, it counts only a folder that
# is not a link, so nothing is removed through a link. A card with none has
# nothing to throw away.
#
# Like throw_task_away, and unlike `task finish`, it throws away work that is
# not merged, committed or not, since the human chose to: they had the card
# written up in full, and its approval starts a new task. But nothing of it
# may have left this machine other than that wip ref, which is ocnus's own
# and no branch, so it checks each worktree before it removes anything, and
# removes nothing when one is not an unpushed worktree on the
# task's branch: one git cannot read, locked, on no branch or on another
# one, or whose branch has an upstream or is on origin as this clone last saw
# it, refs/remotes/origin/<branch>, and so may be a pull request's. Then it
# says why, and fails, leaving the task as it was. With --check, it only
# checks: `task new` runs it so before it opens the write-up tab (task.sh).
#   discard_task [--check] <the space's folder> <card ID, in upper case>
discard_task() {
  local check=0
  [ "${1:-}" != --check ] || { check=1; shift; }
  local dir=$1 card=$2 tdir task f repo record branch problems='' i head='' base=''
  task_to_throw_away "$dir" "$card" || return 1
  [ -n "$THROW_DIR" ] || return 0
  tdir=$THROW_DIR task=${THROW_DIR##*/}
  for ((i = 0; i < ${#THROW_WTS[@]}; i++)); do
    f=${THROW_WTS[$i]} repo=${THROW_REPOS[$i]} record=${THROW_RECORDS[$i]} branch=${THROW_BRANCHES[$i]}
    if [ -n "${THROW_PROBLEMS[$i]}" ]; then
      problems=$problems${THROW_PROBLEMS[$i]}$'\n'
    elif grep -q '^locked\( \|$\)' <<<"$record"; then
      problems=$problems"  ${f##*/}: it is locked, so something may still be working in it"$'\n'
    elif [ -z "$branch" ]; then
      problems=$problems"  ${f##*/}: it is not on a branch, so it is not on the task's branch"$'\n'
    elif ! valid_branch "$branch" || [ "$(task_name "$branch")" != "$task" ]; then
      problems=$problems"  ${f##*/}: it is on the branch $branch, not on the task's branch"$'\n'
    elif [ -n "$(git -C "$repo" config --get "branch.$branch.remote" 2>/dev/null)" ] ||
        [ -n "$(git -C "$repo" config --get "branch.$branch.merge" 2>/dev/null)" ]; then
      problems=$problems"  ${f##*/}: its branch $branch has an upstream, so it was pushed"$'\n'
    elif git -C "$repo" show-ref --verify --quiet "refs/remotes/origin/$branch" 2>/dev/null; then
      problems=$problems"  ${f##*/}: its branch $branch is on origin, so it was pushed"$'\n'
    fi
  done
  if [ -n "$problems" ]; then
    printf "%s's task, %s, was not thrown away, since a worktree in it is not an unpushed worktree on the task's branch:\n%s" \
      "$card" "${tdir#"$dir"/}" "$problems"
    return 1
  fi
  [ "$check" = 0 ] || return 0

  # The command may be running in a worktree it is about to remove.
  cd "$dir"
  say "Throwing away $card's task, ${tdir#"$dir"/}"
  for ((i = 0; i < ${#THROW_WTS[@]}; i++)); do
    f=${THROW_WTS[$i]} repo=${THROW_REPOS[$i]} branch=${THROW_BRANCHES[$i]}
    head=$(git -C "$repo" rev-parse -q --verify "refs/heads/$branch^{commit}" 2>/dev/null) || head=''
    base=$(base_ref "$repo" 2>/dev/null) || base=''
    if ! git -C "$repo" worktree remove --force "$f"; then
      say "  worktree  ${f##*/} could not be removed (git says why above), so it and the rest of the task were left."
      return 1
    fi
    say "  worktree  ${f##*/} removed"
    # -D, since the branch's commits are in no other branch: the human chose
    # to throw them away, and the checks above found nothing of it pushed.
    if ! git -C "$repo" branch -q -D "$branch"; then
      say "  branch    $branch could not be deleted in ${f##*/} (git says why above), so it and the rest of the task were left."
      return 1
    fi
    say "  branch    $branch deleted in ${f##*/}"
    # The commits the build phase's hand-offs pushed go from origin too, but
    # not one neither the branch, as it was, nor the default branch has.
    wip_clear "$repo" "$branch" ${head:+"$head"} ${base:+"$base"}
    [ -z "$WIP_CLEARED" ] || say "  wip ref   refs/ocnus/wip/$branch deleted on origin in ${f##*/}"
  done
  # Every worktree is removed by now, so what is left is the links and what
  # was left beside the worktrees.
  rm -rf "$tdir" 2>/dev/null || true
  if [ -e "$tdir" ]; then
    say "  folder    ${tdir#"$dir"/} could not be removed whole."
    return 1
  fi
  say "  folder    ${tdir#"$dir"/} removed"
}

# Throw away the task of a card handed over in its build phase (`task
# handover`, in handover.sh), once origin has its work: remove each of its
# worktrees, delete the task's branch in each repo with -D, then remove the
# folder. The card's task is found by task_to_throw_away, as discard_task
# finds it: only a folder that is not a link, so nothing is removed through
# a link. A card with none has nothing to throw away.
#
# Like discard_task, it removes commits that are not merged, but only those
# origin has, at refs/ocnus/wip/<branch>, where the handover pushed them
# and the pickup takes them from, or on the card's branch, where the pr step
# pushed them, as once the card waits on its merge. So it checks each
# worktree before it removes anything, and removes nothing when one is not a
# clean worktree on the task's branch whose HEAD is in its default branch,
# is what origin's wip ref names, or is in origin's branch of that name: one
# git cannot read, locked, on no branch or on another one, with changes not
# committed, or with commits origin does not have there. Then it says why,
# and fails, leaving the task as it was. A worktree is removed without
# --force, so that git refuses one that has changed since the check, and
# only the links to the space's doc are removed beside them: anything else
# left in the folder is kept, with the folder.
#   handover_throw <the space's folder> <card ID, in upper case>
handover_throw() {
  local dir=$1 card=$2 tdir task f repo record branch head='' base out wip onorigin problems='' i left=''
  task_to_throw_away "$dir" "$card" || return 1
  [ -n "$THROW_DIR" ] || return 0
  tdir=$THROW_DIR task=${THROW_DIR##*/}
  for ((i = 0; i < ${#THROW_WTS[@]}; i++)); do
    f=${THROW_WTS[$i]} repo=${THROW_REPOS[$i]} record=${THROW_RECORDS[$i]} branch=${THROW_BRANCHES[$i]}
    head=$(sed -n 's/^HEAD //p' <<< "$record")
    if [ -n "${THROW_PROBLEMS[$i]}" ]; then
      problems=$problems${THROW_PROBLEMS[$i]}$'\n'
    elif grep -q '^locked\( \|$\)' <<<"$record"; then
      problems=$problems"  ${f##*/}: it is locked, so something may still be working in it"$'\n'
    elif [ -z "$branch" ]; then
      problems=$problems"  ${f##*/}: it is not on a branch, so it is not on the task's branch"$'\n'
    elif ! valid_branch "$branch" || [ "$(task_name "$branch")" != "$task" ]; then
      problems=$problems"  ${f##*/}: it is on the branch $branch, not on the task's branch"$'\n'
    elif ! out=$(git -C "$f" status --porcelain --untracked-files=all 2>&1) || [ -n "$out" ]; then
      problems=$problems"  ${f##*/}: it has changes that are not committed, or git could not say"$'\n'
    else
      base=$(base_ref "$repo" 2>/dev/null) || base=''
      if [ -z "$base" ] || [ "$base" = "$branch" ] || ! resolves "$repo" "$base" ||
          ! git -C "$repo" merge-base --is-ancestor "$head" "$base" 2>/dev/null; then
        out=$(git -C "$repo" ls-remote origin "refs/ocnus/wip/$branch" "refs/heads/$branch" 2>/dev/null) || out=''
        wip=$(awk -v ref="refs/ocnus/wip/$branch" '$2 == ref { print $1; exit }' <<< "$out")
        onorigin=$(awk -v ref="refs/heads/$branch" '$2 == ref { print $1; exit }' <<< "$out")
        [ -n "$head" ] && { [ "$wip" = "$head" ] || { [ -n "$onorigin" ] &&
            git -C "$repo" merge-base --is-ancestor "$head" "$onorigin" 2>/dev/null; }; } ||
          problems=$problems"  ${f##*/}: origin does not have its commits at refs/ocnus/wip/$branch or on its branch $branch"$'\n'
      fi
    fi
  done
  if [ -n "$problems" ]; then
    printf "%s's task, %s, was not thrown away, since a worktree in it is not a clean worktree on the task's branch whose commits origin has:\n%s" \
      "$card" "${tdir#"$dir"/}" "$problems"
    return 1
  fi

  # The command may be running in a worktree it is about to remove.
  cd "$dir"
  say "Throwing away $card's task, ${tdir#"$dir"/}"
  for ((i = 0; i < ${#THROW_WTS[@]}; i++)); do
    f=${THROW_WTS[$i]} repo=${THROW_REPOS[$i]} branch=${THROW_BRANCHES[$i]}
    if ! git -C "$repo" worktree remove "$f"; then
      say "  worktree  ${f##*/} could not be removed (git says why above), so it and the rest of the task were left."
      return 1
    fi
    say "  worktree  ${f##*/} removed"
    # -D, since the branch's commits may be in no other branch here: the
    # checks above found each of them on origin, or in the default branch.
    if ! git -C "$repo" branch -q -D "$branch"; then
      say "  branch    $branch could not be deleted in ${f##*/} (git says why above), so it and the rest of the task were left."
      return 1
    fi
    say "  branch    $branch deleted in ${f##*/}"
  done
  # Every worktree is removed by now: the links to the space's doc go, and
  # anything else there is kept.
  for f in "$tdir/CLAUDE.md" "$tdir/AGENTS.md"; do
    [ ! -L "$f" ] || rm -f "$f"
  done
  if ! rmdir "$tdir" 2>/dev/null; then
    left=$(ls -A "$tdir" 2>/dev/null | listed) || left=''
    say "  folder    ${tdir#"$dir"/} was left, since it holds more than the task's worktrees:"
    [ -z "$left" ] || say "$left"
    return 1
  fi
  say "  folder    ${tdir#"$dir"/} removed"
}

# Close a tab of a space: the one of that name, in the space, while the Herdr
# app answers; otherwise its terminals in herdr-core (end_task_terminals).
# `task finish` closes a task's tab with it, and `task close` the tab of the
# session it puts away (close.sh). It is the last thing `task finish` does,
# because run in that tab, closing it ends the command. No `confirmed`, so
# Herdr asks first when it is the space's last tab, since closing that one
# closes the space.
#   $1 the space   $2 its folder   $3 the tab's name
close_task_tab() {
  local name=$1 dir=$2 tab=$3 id
  if ! herdr_running; then
    end_task_terminals "$name" "$tab"
    return 0
  fi
  if ! command -v jq >/dev/null 2>&1; then
    say "  tab       not closed: jq is not installed, so the tab could not be found. Close the tab $tab yourself."
    return 0
  fi
  id=$(herdr_app ls 2>/dev/null | jq -r --arg dir "$dir" --arg tab "$tab" \
    'first(.spaces[]? | select(.folder == $dir) | .tabs[]? | select(.name == $tab) | .id | strings) // empty' \
    2>/dev/null) || id=
  if [ -z "$id" ]; then
    say "  tab       none to close: no tab named $tab is open in the space for '$name'"
    return 0
  fi
  say "  tab       closing $tab"
  # Not in a subshell: run in this tab, the command ends here.
  herdr_app do tab.close "{\"id\":\"$(json_str "$id")\"}" >/dev/null 2>&1 ||
    say "  tab       could not close $tab. Close it yourself."
}

# End a tab's terminals in herdr-core, for when the Herdr app does not answer:
# each live terminal labelled with the space and with the tab's name, as
# `task new` and `task start` label the ones they start. The terminal the
# command runs in, $HC_TERMINAL_ID, is ended last, since ending it ends the
# command. With quiet, it says nothing when none is labelled for the tab, as
# when the app has just closed the tab.
#   $1 the space   $2 the tab's name   $3 quiet, or nothing
end_task_terminals() {
  local name=$1 tab=$2 quiet=${3:-} out t own='' terms=()
  if ! have_hc; then
    say "  tab       not closed: hc is not installed, so the tab's terminals could not be found. Close the tab $tab yourself."
    return 0
  fi
  if ! command -v jq >/dev/null 2>&1; then
    say "  tab       not closed: jq is not installed, so the tab's terminals could not be found. Close the tab $tab yourself."
    return 0
  fi
  if ! out=$(hc_cmd ls --json --label "ocnus.space=$name" --label "ocnus.tab=$tab" 2>&1); then
    out=$(printf '%s' "$out" | tr -s '\n' ' ')
    say "  tab       not closed: herdr-core could not list the tab's terminals${out:+ (${out% })}. Close the tab $tab yourself."
    return 0
  fi
  while IFS= read -r t; do
    if [ "$t" = "${HC_TERMINAL_ID:-}" ]; then own=$t
    elif [ -n "$t" ]; then terms+=("$t")
    fi
  done < <(printf '%s' "$out" | jq -r '.terminals[]? | .address // empty' 2>/dev/null)
  [ -z "$own" ] || terms+=("$own")
  if [ "${#terms[@]}" -eq 0 ]; then
    [ -n "$quiet" ] || say "  tab       none to close: no terminal in herdr-core is labelled for $tab in '$name'"
    return 0
  fi
  for t in "${terms[@]}"; do
    say "  tab       ending $t in herdr-core"
    # Not in a subshell: run in this terminal, the command ends here.
    hc_cmd kill "$t" >/dev/null 2>&1 || say "  tab       could not end $t. End it yourself: hc kill $t"
  done
}

# What finish_landed found: for each of task_finish's worktrees, at the same
# place, the lines that name the commits removing it would lose, or nothing.
LANDED_FOUND=()

# The commits of each of task_finish's worktrees whose HEAD is not in its
# default branch, its bases (check_worktree's WT_BASE), that removing it
# would lose. The forge is asked about the newest pull request of each of
# their branches, in one call (forge_pulls). For each that has merged, its
# head as it merged is fetched from origin, from the ref where the forge
# keeps it (forge_head_ref), and only the commits that are in neither the
# default branch nor that head are named: so a branch merged by squash or
# rebase, on the forge's own page or by ocnus, loses nothing, but a commit
# pushed to it after its pull request merged, or never pushed, is still
# named. When the pull request has not merged, or the forge cannot be asked,
# as with its tool not installed, or the head cannot be fetched, every
# commit that is not in the default branch is named, with why when it is
# not that the pull request has not merged. It reads task_finish's lists,
# wts, repos, branches, heads and bases, and sets LANDED_FOUND.
#   finish_landed <a folder for the forge's answers>
finish_landed() {
  local scratch=$1 sep=$'\x1f' n=${#wts[@]} i key state rest why='' note url ref merged out states=() rests=()
  LANDED_FOUND=()
  : > "$scratch/branches"
  for ((i = 0; i < n; i++)); do
    LANDED_FOUND+=('') states+=('') rests+=('')
    [ -n "${bases[i]}" ] && [ -n "${branches[i]}" ] || continue
    printf '%s\n' "$i$sep${wts[i]}$sep${branches[i]}" >> "$scratch/branches"
  done
  if [ -s "$scratch/branches" ]; then
    if ! forge_cli; then
      why="$FORGE_CLI is not installed, so $FORGE_NAME could not be asked whether its $FORGE_PULL merged"
    else
      forge_pulls "$scratch" < "$scratch/branches" > "$scratch/pulls" 2>/dev/null || true
      while read -r key state rest; do
        case $key in '' | *[!0123456789]*) continue ;; esac
        [ "$key" -lt "$n" ] || continue
        states[key]=$state rests[key]=$rest
      done < "$scratch/pulls"
    fi
  fi
  for ((i = 0; i < n; i++)); do
    [ -n "${bases[i]}" ] || continue
    note=$why merged='' url=''
    case ${states[i]} in
      merged)
        url=${rests[i]}
        if ! ref=$(forge_head_ref "$url") ||
          ! git -C "${wts[i]}" fetch -q origin "$ref" </dev/null 2>/dev/null ||
          ! merged=$(git -C "${wts[i]}" rev-parse -q --verify 'FETCH_HEAD^{commit}' 2>/dev/null); then
          merged=''
          note="the head of $url, which $FORGE_NAME says has merged, could not be fetched from origin"
        fi
        ;;
      failed) note="$FORGE_NAME could not be asked whether its $FORGE_PULL merged: ${rests[i]#*: }" ;;
    esac
    if [ -n "$merged" ]; then
      out=$(git -C "${repos[i]}" log --oneline "${heads[i]}" --not "${bases[i]}" "$merged" 2>&1) || true
      [ -n "$out" ] || continue
      LANDED_FOUND[i]="  commits that are in neither ${bases[i]} nor the head of $url as it merged:"$'\n'
    else
      out=$(git -C "${repos[i]}" log --oneline "${bases[i]}..${heads[i]}" 2>&1) || true
      LANDED_FOUND[i]="  commits that are not in ${bases[i]}${note:+ ($note)}:"$'\n'
    fi
    LANDED_FOUND[i]=${LANDED_FOUND[i]}$(listed <<< "$out")$'\n'
  done
}

task_finish() {
  local name=${1:-} card=${2:-} dir tdir task
  dir=$(space_dir "$name")
  [ -n "$card" ] ||
    die "which card? Usage: ocnus task finish $name <card>, like: ocnus task finish $name ABC-122"
  [[ $card =~ $CARD_RE ]] || die "'$card' is not a card ID like ABC-122."
  [ "$#" -le 2 ] || die "usage: ocnus task finish <space> <card>"
  card=$(printf '%s' "$card" | tr '[:lower:]' '[:upper:]')
  tdir=$(task_folder "$dir" "$card") || exit 1
  task=${tdir##*/}

  # What the task folder holds: a worktree of each repo, and with several
  # repos the links to the space's doc. Anything else, hidden or not, would
  # be lost with the folder.
  local f wts=() others=()
  for f in "$tdir"/* "$tdir"/.[!.]* "$tdir"/..?*; do
    [ -e "$f" ] || [ -L "$f" ] || continue
    if [ -f "$f/.git" ] && [ ! -L "$f" ]; then wts+=("$f"); continue; fi
    case ${f##*/} in CLAUDE.md | AGENTS.md) [ ! -L "$f" ] || continue ;; esac
    others+=("${f##*/}")
  done

  # Check everything before removing anything.
  local scratch wt problems='' repos=() branches=() heads=() bases=() befores=() afters=() i=0 found
  scratch=$(mktemp -d) || die "could not make a folder for the checks. Nothing was changed."
  trap "rm -rf $(sh_quote "$scratch")" EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM
  for wt in ${wts[@]+"${wts[@]}"}; do
    check_worktree "$wt" "$task" "$scratch"
    repos+=("$WT_REPO"); branches+=("$WT_BRANCH"); heads+=("$WT_HEAD"); bases+=("$WT_BASE")
    befores+=("$WT_BEFORE"); afters+=("$FOUND")
  done
  finish_landed "$scratch"
  for wt in ${wts[@]+"${wts[@]}"}; do
    found=${befores[i]}${LANDED_FOUND[i]}${afters[i]}
    i=$((i + 1))
    [ -z "$found" ] || problems=$problems"${wt##*/}, in ${wt#"$dir"/}:"$'\n'$found
  done
  if [ "${#others[@]}" -gt 0 ]; then
    problems=$problems"the task folder, ${tdir#"$dir"/}, outside its worktrees:"$'\n'
    problems=$problems$(printf '%s\n' "${others[@]}" | listed)$'\n'
  fi
  rm -rf "$scratch"
  trap - EXIT INT TERM
  if [ -n "$problems" ]; then
    printf "Task '%s' was not finished: finishing it would lose this.\n%s" "$task" "$problems" >&2
    die "nothing was removed. Keep that work first: commit it, push it and merge it into the default branch, or move it out of the task. Then run this again. To throw it away instead, remove the task by hand (see guide/tasks/task-finish.md)."
  fi

  # The command may be running in a worktree it is about to remove.
  cd "$dir"
  say "Finishing task '$task' in $tdir"
  local repo branch head base=''
  i=0
  for wt in ${wts[@]+"${wts[@]}"}; do
    repo=${repos[$i]} branch=${branches[$i]} head=${heads[$i]}
    i=$((i + 1))
    # No --force: git's own refusal, for changes made since the checks, stays
    # as a second safety net.
    git -C "$repo" worktree remove "$wt" ||
      die "could not remove the worktree $wt (git says why above). Everything listed before this was removed; the rest of the task is as it was."
    say "  worktree  ${wt##*/} removed"
    # -D, since the check above is what keeps the branch's work safe: -d
    # passes any branch whose upstream has it. Only while the branch is still
    # on the commit that was checked.
    if [ "$(git -C "$repo" rev-parse -q --verify "refs/heads/$branch" 2>/dev/null)" = "$head" ] &&
       git -C "$repo" branch -q -D "$branch" 2>/dev/null; then
      say "  branch    $branch deleted in ${wt##*/}"
    else
      say "  branch    $branch kept in ${wt##*/}: it moved after it was checked, or git would not delete it"
    fi
    # A wip ref a hand-off of the build phase left on origin outlives the
    # task no longer: the work it held has merged. But not one neither the
    # branch, at the commit checked, nor the default branch has, as one a
    # take left: it holds work nothing else does.
    if [ -n "$branch" ]; then
      base=$(base_ref "$repo" 2>/dev/null) || base=''
      wip_clear "$repo" "$branch" ${head:+"$head"} ${base:+"$base"}
      [ -z "$WIP_CLEARED" ] || say "  wip ref   refs/ocnus/wip/$branch deleted on origin in ${wt##*/}"
    fi
  done
  for f in CLAUDE.md AGENTS.md; do
    [ ! -L "$tdir/$f" ] || rm -f "$tdir/$f"
  done
  # rmdir, never rm -rf: what is still there was not checked.
  rmdir "$tdir" 2>/dev/null ||
    die "removed the task's worktrees, but not its folder $tdir: something was put in it after the checks. Look at what is there, then remove it yourself."
  say "  folder    ${tdir#"$dir"/} removed"
  say "Finished task '$task'"
  close_task_tab "$name" "$dir" "$task"
}
