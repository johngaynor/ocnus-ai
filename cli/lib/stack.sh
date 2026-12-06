# Stacking slices: a slice starts on the slice below's pull request, rather
# than waiting for its merge. Sourced by cli/ocnus.
#
# sdlc-breakdown cuts a card into slices, each a sub-issue of the card, and
# `linear slices` has each slice blocked by the one before it, the slice
# below. A slice waits for the slice below to merge, as a card waits for every
# card that blocks it (task.sh, chain.sh). With stacking on, the slice below
# stops holding it once the store has the slice below's review hand-off done
# with next: pr, in the same space: its work has passed the review step, and
# its pull request is about to open. Only that blocker stops holding it: one
# that blocks the slice itself, not done yet, a sub-issue of the same parent,
# and the only such blocker past its review step. Any other blocker still
# holds it. card_branch (task.sh), CHAIN_VERDICTS (chain.sh) and LIST_SHAPE
# (linear.sh) all judge it so, from the cards stack_past lists.
#
# A slice that starts so is stacked: `task start` cuts each repo's branch
# from the slice below's branch, as its task's worktree has it, or from the
# default branch in a repo the slice below has no worktree in. It records the
# stack in the stacks table, beside the hand-offs: the slice, the slice below,
# and for each repo the branch its branch sits on, its base, and the commit
# it sits on (stack_record). `task stack` reads it.
#
# Recording the slice below's review hand-off wakes ocnus's watch
# (handoff.sh), which runs while a stacked start is due (stack_due), and
# while a stack is open, whether or not a card waits on its merge
# (stack_open). Each pass
# runs the stack pass (merges.sh): for each card past its review step that it
# has not asked about yet, it asks Linear once for the cards that card blocks,
# notes under merges/ that it asked, and starts each one that is ready through
# chain_start, whether or not the chain is on (stack_starts).
#
# A stacked slice's pull request goes into its base (sdlc-pr), and `task
# restack` brings its branches up to date by a rebase, never a merge
# (stack_restack): its own commits, those after the commit its branch sits
# on, go on top of the newest commit of its base. That is the default branch
# once the slice below's merge is recorded, else the slice below's branch on
# GitHub, else its branch here. A branch GitHub has already is pushed with
# --force-with-lease, against the commit this machine last saw there, and only
# when that commit is in the branch: the one forced push in ocnus. A pull
# request moved onto the default branch is moved there on GitHub too, with
# `gh pr edit --base` (github_retarget). A repo whose base is the default
# branch is left alone: its pull request is brought up to date as any is, by
# merging the default branch in. A rebase that conflicts stops there, under
# way, for whoever ran `task restack` to settle, and the stacks table holds
# what it was rebasing onto and the lease (stack_hold): once it is settled,
# `task restack` again pushes it with that lease and records it.
#
# Once the slice below's merge is recorded, the stack pass does the same for
# each stacked card that waits on its merge (stack_move), but only in clean
# worktrees whose agent is not at work, and never in one whose rebase is left
# to settle. A rebase that conflicts there, or a push GitHub refuses, leaves
# the worktree as it was and wakes the agent once.
#
# Until the slice below has merged, the stack pass brings each change pushed
# to its branch into every slice above it, at the end of each pass, the
# slice below first, whatever step each is in (stack_follow): by the same
# rebase, in clean worktrees whose agent is not at work, and never in one
# whose rebase is left to settle. An agent at work takes the change with the
# `task restack` its step begins with (the sdlc skills). A rebase that
# conflicts leaves the worktree as it was and wakes the agent once, and the
# conflict GitHub then shows wakes it no more (stack_move); a branch GitHub
# has a commit of that the worktree has not, or a push GitHub refuses, leaves
# it as it was and wakes no agent, as it is no conflict with the card's work.
#
# Stacking is off unless the settings file says "stack": true (settings.sh),
# which `ocnus stack on` writes. Off, none of it runs: a slice waits for the
# slice below to merge, and the watch starts and moves nothing for a stack.
# `task stack` and `task restack` still read and bring up to date a slice that
# started stacked.

# What `stack` takes after it.
TAKES_STACK='on or off, or nothing to say whether stacking is on (--json for programs)'

# --- the setting ------------------------------------------------------------

# ocnus stack [on|off|--json]: say whether stacking is on, or turn it on or
# off. --json prints it as one line for programs, with the file it is kept
# in, for a Herdr mod. on and off write "stack" into the settings file as
# chain_set writes "chain": everything is checked before the file is
# touched, and the new file is checked before it takes the old one's place,
# so a refusal or a failure leaves the file as it was.
cmd_stack() {
  local usage="usage: ocnus stack [on|off|--json]: it takes $TAKES_STACK"
  case $# in
    0) stack_show plain ;;
    1)
      case $1 in
        --json) stack_show json ;;
        on) stack_set true ;;
        off) stack_set false ;;
        *) die "'$1' is not on or off. ocnus stack takes $TAKES_STACK." ;;
      esac
      ;;
    *) die "$usage" ;;
  esac
}

# Say whether stacking is on: plain, for a person, or json, for programs.
stack_show() {
  need_jq
  settings_check
  if [ "$1" = json ]; then
    printf '{"file":"%s","stack":%s}\n' "$(json_str "$SETTINGS")" "$SET_STACK"
  elif [ "$SET_STACK" = true ]; then
    say "Stacking is on: a slice starts once the slice below it has passed its review step, on a branch cut from that slice's branch, without waiting for its merge. Its pull request goes into the slice below's branch, and ocnus's watch moves it into the default branch once the one below has merged."
    say "Turn it off with: ocnus stack off"
  else
    say "Stacking is off: a slice waits for the slice below it to merge, as a card waits for every card that blocks it."
    say "Turn it on with: ocnus stack on"
  fi
}

# Write "stack": true or false into the settings file. With no file yet, the
# new one starts from the defaults, so that it names every profile.
stack_set() {
  local want=$1 tmp ok=0
  need_jq
  settings_check
  mkdir -p "${SETTINGS%/*}"
  tmp=$SETTINGS.ocnus.$$
  if { if [ -e "$SETTINGS" ]; then cat "$SETTINGS"; else settings_default; fi; } |
      jq --argjson on "$want" '.stack = $on' > "$tmp" 2>/dev/null &&
    [ "$(SETTINGS=$tmp; settings_load && printf '%s' "$SET_STACK")" = "$want" ] &&
    mv -f "$tmp" "$SETTINGS"; then
    ok=1
  fi
  rm -f "$tmp"
  [ "$ok" = 1 ] || die "could not change $SETTINGS, so it is as it was."
  settings_check
  if [ "$want" = true ]; then
    say "Stacking is on now. Once a slice's review step hands on to its pull request, ocnus's watch starts the slice above it, on a branch cut from the slice's branch, and moves its pull request into the default branch once the one below has merged."
  else
    say "Stacking is off now. A slice waits for the slice below it to merge. A slice already started on the slice below's branch stays there: bring it up to date with: ocnus task restack <space> <card>"
  fi
}

# --- which blocker is the slice below ---------------------------------------

# The cards past their review step, as one line of JSON: for each space, the
# cards whose review hand-off there is done with next: pr, like
# {"demo":["ABC-101"]}. With stacking off, settings that cannot be read, or
# no store, there are none: {}. So nothing stacks then.
stack_past() {
  local rows
  if ! settings_load 2>/dev/null || [ "$SET_STACK" != true ] || ! have_sqlite || [ ! -e "$STORE" ]; then
    printf '{}\n'
    return 0
  fi
  rows=$(store -separator $'\t' "$STORE" "select distinct space, card from handoffs
    where step = 'review' and status = 'done' and next = 'pr' order by space, card;") || rows=''
  printf '%s\n' "$rows" |
    jq -Rcn '[inputs | select(length > 0) | split("\t") | select(length == 2)]
      | reduce .[] as $r ({}; .[$r[0]] += [$r[1]])' 2>/dev/null || printf '{}\n'
}

# The slice below of the card card_branch has read, as STACK_BELOW, with it
# taken out of CARD_OPEN: of the cards that block the card itself, are not
# done yet and are sub-issues of its parent, the one past its review step in
# the space (stack_past). Nothing when stacking is off, when no blocker is
# open, or when none or more than one is such a card: the card is held as
# before then.
#   stack_below <space> <the card, as linear_card prints it>
STACK_BELOW=''
stack_below() {
  local name=$1 found=$2 past below
  STACK_BELOW=''
  [ -n "$CARD_OPEN" ] || return 0
  past=$(stack_past)
  [ "$past" != '{}' ] || return 0
  below=$(printf '%s' "$found" | jq -r --arg space "$name" --argjson past "$past" '
    ($past[$space] // []) as $done
    | .id as $id | .parent as $parent
    | if $parent == null then empty
      else [.blockers[]? | select(.type != "completed" and .of == $id and .parent == $parent
          and (.id as $b | any($done[]; . == $b)))]
        | if length == 1 then .[0].id else empty end
      end' 2>/dev/null) || below=''
  [[ $below =~ $CARD_RE ]] || return 0
  STACK_BELOW=$(printf '%s' "$below" | tr '[:lower:]' '[:upper:]')
  CARD_OPEN=$(printf '%s' "$CARD_OPEN" |
    jq -c --arg below "$STACK_BELOW" '[.[] | select(.id != $below)] | select(length > 0)')
}

# --- the record -------------------------------------------------------------

# Make the stacks table on its first use, in a store that has the hand-offs'
# table too (store_ready). A row is one repo of a stacked slice: the repo, by
# its worktree's folder in the task, the slice below, the base its branch sits
# on, the slice below's branch or the default branch, by name, as a pull
# request names its base, and the commit it sits on. While a rebase that `task
# restack` began stops at a conflict, for whoever ran it to settle, the row
# also has the commit it was rebasing onto, onto, and the commit GitHub had of
# the branch then, lease, or none when GitHub did not have it (stack_hold).
stack_table() {
  store_ready &&
    store "$STORE" 'create table if not exists stacks (
      space text not null, card text not null, repo text not null,
      below text not null, base text not null, sha text not null, at text not null,
      onto text, lease text,
      primary key (space, card, repo));'
}

# Whether the store has the stacks table, which only a stacked start makes.
stack_has_table() {
  have_sqlite && [ -e "$STORE" ] &&
    [ "$(store "$STORE" "select count(*) from sqlite_master where type = 'table' and name = 'stacks';")" = 1 ]
}

# Forget the stack of a card, as `task start` does before it records a new
# one, so that a card started again is stacked only as it starts then.
#   stack_forget <space> <card>
stack_forget() {
  stack_has_table || return 0
  store "$STORE" "delete from stacks where space = $(sql_str "$1") and card = $(sql_str "$2");"
}

# Record where one repo's branch of a stacked slice sits, timed now in UTC,
# in place of what was recorded for it before, a rebase left to settle
# included.
#   stack_record <space> <card> <the slice below> <repo> <base> <commit>
stack_record() {
  have_sqlite && stack_table &&
    store "$STORE" "insert or replace into stacks (space, card, repo, below, base, sha, at)
      values ($(sql_str "$1"), $(sql_str "$2"), $(sql_str "$4"), $(sql_str "$3"), $(sql_str "$5"),
        $(sql_str "$6"), $(sql_str "$(date -u +%Y-%m-%dT%H:%M:%SZ)"));"
}

# The stack of a card, a line for each repo, by name: the repo, the slice
# below, the base, the commit, when it was recorded, and the onto and lease
# of a rebase left to settle, or nothing for them, separated by the unit
# separator. Nothing for a card that is not stacked.
#   stack_rows <space> <card>
stack_rows() {
  stack_has_table || return 0
  store -separator $'\x1f' "$STORE" "select repo, below, base, sha, at, coalesce(onto, ''), coalesce(lease, '')
    from stacks where space = $(sql_str "$1") and card = $(sql_str "$2") order by repo;"
}

# Note that the rebase of one repo of a stacked slice stopped at a conflict,
# left for whoever ran `task restack` to settle: the commit it rebases onto,
# and the commit GitHub had of the branch before it, or none. With no commit
# to rebase onto, the note is taken away.
#   stack_hold <space> <card> <repo> <onto> <lease>
stack_hold() {
  store "$STORE" "update stacks set onto = nullif($(sql_str "$4"), ''), lease = nullif($(sql_str "$5"), '')
    where space = $(sql_str "$1") and card = $(sql_str "$2") and repo = $(sql_str "$3");"
}

# The default branch of a worktree's repo, by name, as a pull request names
# its base: main where base_ref finds origin/main.
#   stack_default <worktree>
stack_default() {
  local ref
  ref=$(base_ref "$1" 2>/dev/null) || ref=''
  printf '%s\n' "${ref#origin/}"
}

# ocnus task stack <space> <card> [--json]: what the stack of a card's task
# is, from the stacks table: the slice below, and for each repo the base its
# branch sits on and the commit. A card that is not stacked says so, and its
# JSON has no slice below and no repos:
#   {"space":"demo","card":"ABC-102","below":"ABC-101",
#    "repos":[{"repo":"api","base":"feat/abc-101-first-slice","commit":"<sha>"}]}
# It reads, and changes nothing.
task_stack() {
  local name=${1:-} card=${2:-} json=0 rows sep=$'\x1f' repo below base sha at items='' under=''
  local usage='usage: ocnus task stack <space> <card> [--json]'
  [ "$#" -ge 2 ] && [ "$#" -le 3 ] || die "$usage"
  case ${3:-} in
    '') ;;
    --json) json=1 ;;
    *) die "unknown option for task stack: $3. Usage: ocnus task stack $name $card [--json]" ;;
  esac
  space_dir "$name" >/dev/null
  [[ $card =~ $CARD_RE ]] || die "'$card' is not a card ID like ABC-122. Usage: ocnus task stack $name <card> [--json]"
  card=$(printf '%s' "$card" | tr '[:lower:]' '[:upper:]')
  have_sqlite || die "$SQLITE is not installed, so no stack is recorded on this machine."
  rows=$(stack_rows "$name" "$card") || die "could not read the stacks in $STORE. It may not be ocnus's store."
  # The slice below, kept apart: read empties its variables at the end.
  while IFS=$sep read -r repo below base sha at _; do
    [ -n "$repo" ] || continue
    under=$below
    items="$items${items:+,}{\"repo\":\"$(json_str "$repo")\",\"base\":\"$(json_str "$base")\",\"commit\":\"$(json_str "$sha")\"}"
  done <<< "$rows"
  if [ "$json" = 1 ]; then
    printf '{"space":"%s","card":"%s","below":%s,"repos":[%s]}\n' "$(json_str "$name")" "$card" \
      "$(if [ -n "$items" ]; then printf '"%s"' "$(json_str "$under")"; else printf null; fi)" "$items"
    return 0
  fi
  if [ -z "$items" ]; then
    say "$card is not stacked: each repo's branch was cut from its default branch, so its pull requests go into the default branch."
    return 0
  fi
  say "$card is stacked on $under. Each repo's branch sits on its base, and its pull request goes into it:"
  while IFS=$sep read -r repo below base sha at _; do
    [ -n "$repo" ] || continue
    printf '  %-10s %s at %s\n' "$repo" "$base" "${sha:0:12}"
  done <<< "$rows"
}

# --- bringing a stack up to date --------------------------------------------

# The newest pull request of each branch of a task's worktrees, as
# github_pulls finds it, into the file given: a line each, the repo, its
# state, then its URL or why GitHub could not be asked.
#   stack_pulls <the task's folder> <file>
stack_pulls() {
  local tdir=$1 file=$2 sep=$'\x1f' f branch scratch
  scratch=$(mktemp -d) || return 1
  : > "$scratch/branches"
  for f in "$tdir"/*; do
    [ -f "$f/.git" ] && [ ! -L "$f" ] || continue
    case ${f##*/} in *[[:space:]]*) continue ;; esac
    branch=$(git -C "$f" symbolic-ref -q --short HEAD 2>/dev/null) || continue
    printf '%s\n' "${f##*/}$sep$f$sep$branch" >> "$scratch/branches"
  done
  github_pulls "$scratch" < "$scratch/branches" > "$file"
  rm -rf "$scratch"
}

# What the last stack_restack did: STACK_SAID, a line for each repo it
# brought up to date, or why it stopped, STACK_WHY, and how, STACK_HOW: busy
# for a worktree with changes, conflict for a rebase that met a conflict,
# moved for a branch GitHub has commits of that the worktree has not, or that
# GitHub refused, tried for one the stack pass left as it was, since it tried
# it at this base before, held for a rebase left to settle, which the stack
# pass leaves to whoever ran `task restack`, and empty for anything else.
# STACK_REPO is the repo it stopped at, and STACK_TIP the commit it would
# have put it on.
STACK_SAID=() STACK_WHY='' STACK_HOW='' STACK_REPO='' STACK_TIP=''
# Whether the last stack_move took the card in hand: the slice below has
# merged, a repo is still on its branch, and an agent may be in the task's
# tab, so that the stack pass moves its pull requests into the default
# branch, or wakes its agent to, and the pass leaves them be: 1 when it did.
STACK_TOOK=0

# Bring a stacked card's branches up to date by a rebase onto the newest
# commit of each one's base, as the header says, one repo at a time. Every
# worktree is checked first: none may have changes not committed, or be off
# its branch. A repo whose base is its default branch is left as it is: it
# is not stacked, or not any more, and its pull request is brought up to
# date by merging the default branch in, as any is. For each other repo:
# fetch; take the newest commit of its base, which is the default branch
# once the merge of the slice below is recorded; leave the repo as it is
# when GitHub has a commit of the branch that the branch does not hold, since
# a push would lose it; rebase the commits after the recorded one onto the
# base, unless the branch holds it already; push a rebased branch that GitHub
# has, with --force-with-lease against the commit this machine last saw
# there; move its pull request into the default branch when the base moves
# there; and record the base and the commit. It stops at the first repo it
# cannot bring up to date, with STACK_WHY saying why, and returns 1; a repo
# it brought up to date before stays so.
#
# A rebase that conflicts is left under way for whoever ran `task restack`
# (command), noted in the stacks table (stack_hold); in the stack pass
# (watch), it is aborted, so the worktree is left as it was. A push GitHub
# refuses puts the branch back where this run found it. Once the rebase is
# settled, the branch holds the commit it was rebasing onto: the next `task
# restack` takes up from there, and pushes with the lease noted when the
# rebase began, since the branch no longer holds what GitHub has. A rebase
# that was aborted instead is begun again. The stack pass returns 2, saying
# nothing, for a card with a rebase left to settle, and for a repo it tried
# at the same base commit before, which waits for the agent. In watch mode it
# says nothing of a repo it left as it was.
#   stack_restack <space> <the space's folder> <card> <command|watch> [<the task's pull requests, as stack_pulls writes them>]
stack_restack() {
  local name=$1 dir=$2 card=$3 mode=$4 pulls=${5:-} rows tdir sep=$'\x1f' repo below base sha at onto held branch line under=''
  local wt default newbase tipref tip lease old files merged=0 rebased settled err state url scratch='' list=()
  STACK_SAID=() STACK_WHY='' STACK_HOW='' STACK_REPO='' STACK_TIP=''
  rows=$(stack_rows "$name" "$card") || rows=''
  if [ -z "$rows" ]; then
    STACK_WHY="$card is not stacked in '$name': its branches were cut from their default branches, so there is nothing to restack. Its pull requests go into the default branch, and are brought up to date by merging it in."
    return 1
  fi
  if ! tdir=$(task_folder "$dir" "$card" 2>&1); then
    STACK_WHY=${tdir#ocnus: }
    return 1
  fi
  # Every worktree is checked before any is changed. The slice below is
  # kept apart: read empties its variables at the end.
  while IFS=$sep read -r repo below base sha at onto held; do
    [ -n "$repo" ] || continue
    wt=$tdir/$repo
    if [ ! -e "$wt/.git" ]; then
      STACK_WHY="$card's task has no worktree of $repo at $wt, so its stack cannot be brought up to date. Nothing was changed."
      return 1
    fi
    # A rebase left to settle is for whoever ran `task restack`.
    if [ -n "$onto" ] && [ "$mode" = watch ]; then
      STACK_HOW=held STACK_REPO=$repo
      return 2
    fi
    if ! branch=$(git -C "$wt" symbolic-ref -q --short HEAD 2>/dev/null); then
      if [ -n "$onto" ]; then
        STACK_HOW=conflict
        STACK_WHY="the rebase of $repo's branch onto ${onto:0:12} is still under way in $wt, so nothing was changed. Settle each file in conflict, git add it and run GIT_EDITOR=true git rebase --continue until git says it is done, then run this again. To leave the branch as it was instead: git rebase --abort"
      else
        STACK_WHY="the worktree $wt is not on a branch, as while a rebase or a merge is under way there, so nothing was changed. Finish it or abort it first."
      fi
      return 1
    fi
    if [ -n "$(git -C "$wt" status --porcelain --untracked-files=no 2>/dev/null)" ]; then
      STACK_HOW=busy
      STACK_WHY="the worktree $wt has changes that are not committed, so nothing was changed. Commit them first."
      return 1
    fi
    under=$below
    list+=("$repo$sep$below$sep$base$sep$sha$sep$branch$sep$onto$sep$held")
  done <<< "$rows"
  ! chain_merged "$name" "$under" || merged=1
  for line in "${list[@]}"; do
    IFS=$sep read -r repo below base sha branch onto held <<< "$line"
    wt=$tdir/$repo
    STACK_REPO=$repo STACK_TIP=''
    default=$(stack_default "$wt")
    if [ "$base" = "$default" ]; then
      [ "$mode" = watch ] ||
        STACK_SAID+=("$repo: on $default, its default branch, so left as it is: its pull request is brought up to date by merging $default in")
      continue
    fi
    # What this machine last saw of the branch on GitHub, read before the
    # fetch can change it, or else what the fetch finds there. With neither,
    # GitHub does not have it yet.
    lease=$(git -C "$wt" rev-parse -q --verify "refs/remotes/origin/$branch^{commit}" 2>/dev/null) || lease=''
    if has_origin "$wt" && ! git -C "$wt" fetch -q origin 2>/dev/null; then
      STACK_WHY="could not fetch $repo, so its branch was left as it was."
      return 1
    fi
    [ -n "$lease" ] ||
      lease=$(git -C "$wt" rev-parse -q --verify "refs/remotes/origin/$branch^{commit}" 2>/dev/null) || lease=''
    # A rebase left to settle: settled once the branch holds the commit it
    # was rebasing onto, which it sits on now, to be pushed with the lease
    # noted when it began. Else it was aborted, and is begun again.
    settled=0
    if [ -n "$onto" ]; then
      if git -C "$wt" merge-base --is-ancestor "$onto" HEAD 2>/dev/null; then
        settled=1 sha=$onto
        [ -z "$held" ] || lease=$held
      elif ! stack_hold "$name" "$card" "$repo" '' ''; then
        STACK_WHY="the rebase of $repo's $branch was aborted, but that could not be recorded in $STORE, so it was left as it was."
        return 1
      fi
    fi
    newbase=$base
    [ "$merged" = 0 ] || newbase=$default
    if [ "$newbase" = "$default" ]; then
      tipref=$default
      ! resolves "$wt" "refs/remotes/origin/$default" || tipref=refs/remotes/origin/$default
    elif resolves "$wt" "refs/remotes/origin/$base"; then
      tipref=refs/remotes/origin/$base
    elif resolves "$wt" "refs/heads/$base"; then
      tipref=refs/heads/$base
    else
      STACK_WHY="the branch of $below that $repo's branch sits on, $base, is neither on GitHub nor on this machine, so $repo's branch was left as it was."
      return 1
    fi
    if ! tip=$(git -C "$wt" rev-parse -q --verify "$tipref^{commit}" 2>/dev/null); then
      STACK_WHY="$newbase has no commit in $repo to put its branch on, so it was left as it was."
      return 1
    fi
    STACK_TIP=$tip
    if [ "$mode" = watch ] && stack_tried "$name" "$card" "$repo" "$tip"; then
      STACK_HOW=tried
      return 2
    fi
    old=$(git -C "$wt" rev-parse HEAD)
    # A settled rebase no longer holds what GitHub had when it began: the
    # lease noted then guards its push instead.
    if [ -n "$lease" ] && { [ "$settled" = 0 ] || [ -z "$held" ]; } &&
      ! git -C "$wt" merge-base --is-ancestor "$lease" HEAD 2>/dev/null; then
      STACK_HOW=moved
      STACK_WHY="$branch on GitHub has a commit that the worktree $wt does not, ${lease:0:12}, so it was left as it was: a push would lose it."
      return 1
    fi
    rebased=$settled
    if ! git -C "$wt" merge-base --is-ancestor "$tip" HEAD 2>/dev/null; then
      if ! git -C "$wt" merge-base --is-ancestor "$sha" HEAD 2>/dev/null; then
        STACK_WHY="$repo's $branch no longer holds the commit it was recorded on, ${sha:0:12}, so its own commits cannot be told from $below's, and it was left as it was."
        return 1
      fi
      if ! err=$(git -C "$wt" rebase -q --onto "$tip" "$sha" 2>&1); then
        files=$(git -C "$wt" diff --name-only --diff-filter=U 2>/dev/null | tr '\n' ' ')
        if [ -n "$files" ] && [ "$mode" = command ] && stack_hold "$name" "$card" "$repo" "$tip" "$lease"; then
          STACK_HOW=conflict
          STACK_WHY="rebasing $repo's $branch onto $newbase stopped at a conflict in ${files% }, and is left under way in $wt for you to settle: resolve each file, git add it and run GIT_EDITOR=true git rebase --continue until git says it is done, then run ocnus task restack $name $card again, which pushes the branch where GitHub has it, with lease, and records it. To leave the branch as it was instead: git rebase --abort"
          return 1
        fi
        git -C "$wt" rebase --abort >/dev/null 2>&1 || true
        [ "$(git -C "$wt" rev-parse HEAD 2>/dev/null)" = "$old" ] || git -C "$wt" reset -q --hard "$old" 2>/dev/null || true
        if [ -n "$files" ]; then
          STACK_HOW=conflict
          STACK_WHY="rebasing $repo's $branch onto $newbase conflicts in ${files% }, so it was left as it was."
        else
          STACK_WHY="could not rebase $repo's $branch onto $newbase, so it was left as it was: $(printf '%s' "$err" | sed -n '/[^[:space:]]/{p;q;}')"
        fi
        return 1
      fi
      rebased=1
    fi
    # The one forced push in ocnus: a stacked slice's own branch, rebased,
    # with lease.
    if [ "$rebased" = 1 ] && [ -n "$lease" ] &&
      ! err=$(git -C "$wt" push -q --force-with-lease="$branch:$lease" origin "$branch" 2>&1); then
      git -C "$wt" reset -q --hard "$old" 2>/dev/null || true
      case $err in
        *'stale info'* | *rejected*)
          STACK_HOW=moved
          STACK_WHY="GitHub refused the push of $repo's $branch, since it has moved there since this machine last saw it at ${lease:0:12}, so the branch was left as it was, there and here."
          ;;
        *)
          STACK_WHY="could not push $repo's $branch, so it was left as it was: $(printf '%s' "$err" | sed -n '/[^[:space:]]/{p;q;}')"
          ;;
      esac
      return 1
    fi
    # A pull request moved onto the default branch moves there on GitHub too.
    url=''
    if [ "$newbase" != "$base" ] && [ -n "$lease" ]; then
      if [ -z "$pulls" ]; then
        scratch=$(mktemp -d) || { STACK_WHY="could not make a folder for GitHub's answers."; return 1; }
        pulls=$scratch/pulls
        stack_pulls "$tdir" "$pulls"
      fi
      state='' url=''
      read -r state url < <(awk -v r="$repo" '$1 == r { $1 = ""; sub(/^ /, ""); print; exit }' "$pulls") || true
      case $state in
        open | ready | conflict)
          if ! github_retarget "$url" "$newbase"; then
            STACK_WHY="$repo's $branch is on $newbase now, but GitHub did not move its pull request, $url, there: $GITHUB_RETARGET_WHY"
            [ -z "$scratch" ] || rm -rf "$scratch"
            return 1
          fi
          ;;
        failed)
          STACK_WHY="$repo's $branch is on $newbase now, but GitHub could not be asked for its pull request: ${url#*: }"
          [ -z "$scratch" ] || rm -rf "$scratch"
          return 1
          ;;
        *) url='' ;;
      esac
    fi
    if [ "$rebased" = 0 ] && [ "$newbase" = "$base" ] && [ "$tip" = "$sha" ]; then
      [ "$mode" = watch ] || STACK_SAID+=("$repo: on $base at ${tip:0:12} already")
      continue
    fi
    if ! stack_record "$name" "$card" "$below" "$repo" "$newbase" "$tip"; then
      STACK_WHY="$repo's $branch is on $newbase now, but that could not be recorded in $STORE."
      [ -z "$scratch" ] || rm -rf "$scratch"
      return 1
    fi
    line="$repo: on $newbase at ${tip:0:12}"
    [ "$rebased" = 0 ] || line="$line, rebased"
    [ "$rebased" = 0 ] || [ -z "$lease" ] || line="$line and pushed"
    [ -z "$url" ] || line="$line, and its pull request moved into $newbase"
    STACK_SAID+=("$line")
  done
  [ -z "$scratch" ] || rm -rf "$scratch"
  return 0
}

# ocnus task restack <space> <card>: bring a stacked card's branches up to
# date (stack_restack), and say what came of each repo. It stops, as die
# does, when one cannot be, saying why.
task_restack() {
  local name=${1:-} card=${2:-} dir said
  [ "$#" = 2 ] || die "usage: ocnus task restack <space> <card>"
  dir=$(space_dir "$name")
  [[ $card =~ $CARD_RE ]] || die "'$card' is not a card ID like ABC-122. Usage: ocnus task restack $name <card>"
  card=$(printf '%s' "$card" | tr '[:lower:]' '[:upper:]')
  have_sqlite || die "$SQLITE is not installed, so no stack is recorded on this machine."
  if ! stack_restack "$name" "$dir" "$card" command; then
    for said in ${STACK_SAID[@]+"${STACK_SAID[@]}"}; do say "  $said"; done
    die "$STACK_WHY"
  fi
  say "$card's branches are up to date:"
  for said in ${STACK_SAID[@]+"${STACK_SAID[@]}"}; do say "  $said"; done
}

# --- the stack pass ---------------------------------------------------------

# The note the stack pass leaves once it has asked Linear for the cards a
# card blocks, and the one it keeps of each repo of a card it could not move
# into the default branch, a line each: the repo, then the commit it tried
# to put it on.
stack_note() { printf '%s/merges/%s/%s.above' "$ENT_HOME" "$1" "$2"; }
stack_tries() { printf '%s/merges/%s/%s.restack' "$ENT_HOME" "$1" "$2"; }

# Whether the stack pass tried a repo of a card at this commit before.
#   stack_tried <space> <card> <repo> <commit>
stack_tried() { grep -qxF "$3 $4" "$(stack_tries "$1" "$2")" 2>/dev/null; }

# Whether a card's .restack note has a line for the repo: the stack pass has
# tried it, and woken its agent for it, or found no pull request to wake it
# for.
#   stack_woke <the card's .restack note> <repo>
stack_woke() { awk -v r="$2" '$1 == r { found = 1 } END { exit !found }' "$1" 2>/dev/null; }

# Note in a card's .restack note that the stack pass tried the repo at the
# commit, in place of any line the repo had. It fails, saying so, when the
# note cannot be written.
#   stack_try_note <the card's .restack note> <repo> <commit> <card>
stack_try_note() {
  mkdir -p "${1%/*}" &&
    { awk -v r="$2" '$1 != r' "$1" 2>/dev/null || true; printf '%s %s\n' "$2" "$3"; } > "$1.new" &&
    mv -f "$1.new" "$1" && return 0
  say "could not note in $1 that $4's $2 was tried"
  return 1
}

# Drop each line of a card's .restack note whose commit its repo's branch
# holds now, as once its agent has settled the conflict it was woken for:
# a later change below that conflicts is a new conflict, and wakes it again.
# The note goes once it has no line left.
#   stack_settled <the card's .restack note> <the task's folder>
stack_settled() {
  local tries=$1 tdir=$2 repo tip kept='' dropped=0
  [ -f "$tries" ] || return 0
  while read -r repo tip; do
    [ -n "$tip" ] || continue
    if git -C "$tdir/$repo" merge-base --is-ancestor "$tip" HEAD 2>/dev/null; then
      dropped=1
      continue
    fi
    kept="$kept$repo $tip"$'\n'
  done < "$tries"
  [ "$dropped" = 1 ] || return 0
  if [ -n "$kept" ]; then printf '%s' "$kept" > "$tries"; else rm -f "$tries"; fi
}

# Each card past its review step, in every space, that the stack pass has
# not asked Linear about yet: its space, the unit separator, then the card, a
# line each. A card whose merge is the last thing recorded of it is past all
# that: the chain starts what its merge frees.
stack_pending() {
  local rows sep=$'\x1f' space card
  [ -e "$STORE" ] || return 0
  rows=$(store -separator "$sep" "$STORE" "select space, card from (
      select space, card, step, status, next,
        row_number() over (partition by space, card order by id desc) as nth
      from handoffs) as h
    where nth = 1 and not (step = 'pr' and status = 'done' and coalesce(next, '') = 'merged')
      and exists (select 1 from handoffs r where r.space = h.space and r.card = h.card
        and r.step = 'review' and r.status = 'done' and r.next = 'pr')
    order by space, card;") || return 1
  while IFS=$sep read -r space card; do
    [ -n "$card" ] || continue
    [ -e "$(stack_note "$space" "$card")" ] || printf '%s%s%s\n' "$space" "$sep" "$card"
  done <<< "$rows"
}

# Whether a stacked start is due, for merges_wake and task_merges: stacking
# is on, a Linear key is saved, gh and jq are there, as the watch needs
# both, and a card past its review step waits for the stack pass.
stack_due() {
  have_sqlite || return 1
  [ -n "${LINEAR_API_KEY:-}" ] || return 1
  command -v gh >/dev/null 2>&1 && command -v jq >/dev/null 2>&1 || return 1
  settings_load 2>/dev/null && [ "$SET_STACK" = true ] || return 1
  [ -n "$(stack_pending 2>/dev/null)" ]
}

# The stacked cards whose stack is open, in every space: the space, the unit
# separator, then the card, a line each, each card after the slice below it,
# so that a slice the stack pass moves onto a change below is a moved base
# for the slice above it in the same pass. A card's stack is open while its
# task is on this machine and neither its merge nor the slice below's is
# recorded: its branches sit on the slice below's branch, and a change
# pushed there is for it to take (stack_follow). A card whose latest
# hand-off is failed is left out, as its work is left as it is for the
# human, until its agent records another.
stack_cards() {
  local rows sep=$'\x1f' space card low f
  stack_has_table || return 0
  rows=$(store -separator "$sep" "$STORE" "with recursive
      latest as (
        select space, card, status, coalesce(next, '') as next from (
          select space, card, status, next,
            row_number() over (partition by space, card order by id desc) as nth
          from handoffs)
        where nth = 1),
      open as (
        select distinct s.space, s.card, s.below from stacks s
        where not exists (select 1 from latest l where l.space = s.space and l.card = s.card
            and (l.status = 'failed' or (l.status = 'done' and l.next = 'merged')))
          and not exists (select 1 from latest l where l.space = s.space and l.card = s.below
            and l.status = 'done' and l.next = 'merged')),
      depth (space, card, n) as (
        select space, card, 0 from open
        union all
        select o.space, o.card, d.n + 1 from open o join depth d on o.space = d.space and o.below = d.card
        where d.n < 50)
    select space, card from depth group by space, card order by max(n), space, card;") || return 1
  while IFS=$sep read -r space card; do
    [ -n "$card" ] || continue
    low=$(printf '%s' "$card" | tr '[:upper:]' '[:lower:]')
    for f in "$SPACES/$space/tasks/$low" "$SPACES/$space/tasks/$low-"*; do
      [ -d "$f" ] || continue
      printf '%s%s%s\n' "$space" "$sep" "$card"
      break
    done
  done <<< "$rows"
}

# Whether a stack is open, for merges_wake and task_merges, so that the
# watch runs while one is, whether or not a card waits on its merge:
# stacking is on, gh and jq are there, as the watch needs both, and
# stack_cards lists a card.
stack_open() {
  have_sqlite || return 1
  command -v gh >/dev/null 2>&1 && command -v jq >/dev/null 2>&1 || return 1
  settings_load 2>/dev/null && [ "$SET_STACK" = true ] || return 1
  [ -n "$(stack_cards 2>/dev/null)" ]
}

# The stack pass's starts: for each card stack_pending lists, ask Linear once
# for the cards it blocks, and start each one that is ready through
# chain_start, whatever the chain is set to. With stacking on, the slice
# above a card past its review step is ready once every other card that
# blocks it is done, and starts on the card's branches (task_start). The
# note goes under merges/ once Linear has answered and every card that was
# ready has started; a card whose question Linear could not answer, or one of
# whose cards could not be started, gets none, so the next pass asks again.
# What became of each card is said, a line each, and nothing is recorded: a
# card that starts records its own start.
stack_starts() {
  local pending sep=$'\x1f' space card found
  settings_load 2>/dev/null && [ "$SET_STACK" = true ] || return 0
  [ -n "${LINEAR_API_KEY:-}" ] || return 0
  pending=$(stack_pending) || return 0
  while IFS=$sep read -r space card; do
    [ -n "$card" ] || continue
    say "Looking for the slice above $card in '$space', which has passed its review step"
    # Only the last line is the answer: anything before it was said on stderr.
    if ! found=$(linear_blocks "$card" 2>&1); then
      say "the cards $card blocks were not looked for: $(first_sentence "$found")"
      continue
    fi
    found=${found##*$'\n'}
    [ "$(printf '%s' "$found" | jq -r '.cut' 2>/dev/null)" != true ] ||
      say "$card blocks more cards in Linear than ocnus reads at once, so some were not looked at"
    chain_start "$found" "$space"
    [ "$CHAIN_FAILED" = 0 ] || continue
    merges_write "$space/$card.above" "$(date +%s)"
  done <<< "$pending"
}

# The stack pass's move of a card that waits on its merge, in merges_check:
# once the merge of the slice below is recorded, each repo of the card still
# on the slice below's branch is brought up to date onto the default branch,
# and its pull request moved there (stack_restack), but only while no agent
# is at work in the task's tab, closed, none, idle or done (card_seen), and
# in worktrees with no changes. Else it waits for a later pass. A rebase that
# conflicts, or a push GitHub refuses, wakes the agent once for that pull
# request (agent_wake), and the repo is tried again only once its base has a
# new commit. A card with a rebase left to settle is left to whoever ran
# `task restack`. A card still on the branch of a slice below that has not
# merged is taken too, though nothing is moved: a conflict GitHub shows for
# its pull request comes of a change pushed below, which stack_follow brings
# in, or wakes its agent for, so that the pass sends no wake of its own for
# it. With stacking off it does nothing.
#   stack_move <space> <the space's folder> <card> <the card's lines of github_pulls>
stack_move() {
  local name=$1 dir=$2 card=$3 lines=$4 rows tdir sep=$'\x1f' repo below base sha at stacked=0 low under=
  local j=0 key state rest file rc=0 said url msg tries
  STACK_TOOK=0
  settings_load 2>/dev/null && [ "$SET_STACK" = true ] || return 0
  rows=$(stack_rows "$name" "$card") || return 0
  [ -n "$rows" ] || return 0
  tdir=$(task_folder "$dir" "$card" 2>/dev/null) || return 0
  while IFS=$sep read -r repo below base sha at _; do
    [ -n "$repo" ] && [ -e "$tdir/$repo/.git" ] || continue
    under=$below
    [ "$base" = "$(stack_default "$tdir/$repo")" ] || stacked=1
  done <<< "$rows"
  [ "$stacked" = 1 ] || return 0
  if ! chain_merged "$name" "$under"; then
    STACK_TOOK=1
    return 0
  fi
  [ "$AGENTS_ON" = 1 ] || return 0
  STACK_TOOK=1
  low=$(printf '%s' "$card" | tr '[:upper:]' '[:lower:]')
  card_seen "$card" "$low" pr
  case $AGENT_SEEN in
    closed | none | idle | done) ;;
    *)
      say "$card in '$name': $under has merged, but its agent is at work, so its pull requests move into the default branch at a later pass"
      return 0
      ;;
  esac
  # Each worktree's pull request, as this pass saw it: the card's lines of
  # github_pulls are in the order of its worktrees.
  task_worktrees "$dir" "$tdir" "$card" || return 0
  file=$(mktemp) || return 0
  while read -r key state rest; do
    [ "$j" -lt "${#TASK_WTS[@]}" ] || break
    printf '%s %s %s\n' "${TASK_WTS[j]##*/}" "$state" "$rest" >> "$file"
    j=$((j + 1))
  done < "$lines"
  stack_restack "$name" "$dir" "$card" watch "$file" || rc=$?
  url=$(awk -v r="$STACK_REPO" '$1 == r && ($2 == "open" || $2 == "ready" || $2 == "conflict") { print $3; exit }' "$file")
  rm -f "$file"
  for said in ${STACK_SAID[@]+"${STACK_SAID[@]}"}; do say "$card in '$name': $under has merged, so $said"; done
  tries=$(stack_tries "$name" "$card")
  case $rc in
    0) rm -f "$tries"; return 0 ;;
    2) return 0 ;;
  esac
  case $STACK_HOW in
    conflict | moved) ;;
    *) say "$card in '$name': $STACK_WHY Trying again at the next pass."; return 0 ;;
  esac
  # The agent is woken once for the pull request, the first time a repo of
  # it could not be moved; while it cannot be woken, as with its tab closed,
  # the next pass tries the repo again. Once woken, the repo is noted as tried
  # at this commit, so that the next pass leaves it for the agent.
  say "$card in '$name': $STACK_WHY"
  if ! stack_woke "$tries" "$STACK_REPO" && [ -n "$url" ]; then
    msg="ocnus-merges: $url could not be moved into its default branch once the pull request below it merged: $STACK_WHY Bring it up to date with ocnus task restack $name $card, as sdlc-pr says."
    agent_wake "$name" "$card" "$low" "$msg" || return 0
    say "$card in '$name': $url could not be moved, so its agent is $WAKE_HOW"
  fi
  stack_try_note "$tries" "$STACK_REPO" "$STACK_TIP" "$card" || true
}

# The stack pass's follow, at the end of each pass: each card whose stack is
# open (stack_cards), the slice below first, whose base has a commit that its
# branch does not hold, a change pushed below it: the slice below's branch on
# GitHub, once fetched, or its branch here before its first push. Its
# branches are brought up to date onto it (stack_restack), whatever step the
# card is in, but only while no agent is at work in the task's tab, closed,
# none, idle or done (card_seen), and in worktrees with no changes. Else it
# waits for a later pass, or for the `task restack` the agent's step begins
# with. A slice that moves is a moved base for the slice above it, which
# follows it in the same pass. A slice whose own commits are in its base
# already, as once its pull request has merged into the slice below's
# branch, is left as it is, and a card with a rebase left to settle is left
# to whoever ran `task restack`.
#
# A rebase that conflicts is aborted, and wakes the agent once (agent_wake):
# the repo is noted in the card's .restack note with the commit it tried, so
# that the passes leave it to the agent, until its branch holds that commit,
# as once the agent has settled it (stack_settled). While the agent cannot be
# woken, as with its tab closed, the next pass tries the repo again. A
# branch GitHub has a commit of that the worktree has not, or a push GitHub
# refuses, leaves the worktree as it was, saying so, and wakes no agent: it
# is no conflict with the card's work. Nothing is asked of GitHub but by
# git, and with stacking off it does nothing.
stack_follow() {
  local cards sep=$'\x1f' space card last='' dir='' tdir rows repo below base sha at onto held under wt
  local tipref tip moved low rc said tries msg line list=()
  settings_load 2>/dev/null && [ "$SET_STACK" = true ] || return 0
  cards=$(stack_cards 2>/dev/null) || return 0
  # Read first, so that nothing a card's turn runs reads the next cards.
  while IFS= read -r line; do [ -z "$line" ] || list+=("$line"); done <<< "$cards"
  for line in ${list[@]+"${list[@]}"}; do
    IFS=$sep read -r space card <<< "$line"
    # The space's tabs, read once for its cards.
    if [ "$space" != "$last" ]; then
      last=$space dir=''
      [ ! -d "$SPACES/$space" ] || dir=$(cd -P "$SPACES/$space" && pwd) || dir=''
      [ -z "$dir" ] || agents_read "$space" "$dir"
    fi
    [ -n "$dir" ] && [ "$AGENTS_ON" = 1 ] || continue
    tdir=$(task_folder "$dir" "$card" 2>/dev/null) || continue
    rows=$(stack_rows "$space" "$card") || continue
    tries=$(stack_tries "$space" "$card")
    stack_settled "$tries" "$tdir"
    # Whether a repo's base has a commit its branch does not hold. Only the
    # base is fetched, so that what this machine last saw of the slice's own
    # branch on GitHub is still the lease its push is made with.
    moved=0 under=''
    while IFS=$sep read -r repo below base sha at onto held; do
      [ -n "$repo" ] || continue
      under=$below wt=$tdir/$repo
      [ -e "$wt/.git" ] && [ -z "$onto" ] || continue
      [ "$base" != "$(stack_default "$wt")" ] || continue
      ! has_origin "$wt" || git -C "$wt" fetch -q origin "$base" </dev/null 2>/dev/null || true
      tipref=refs/remotes/origin/$base
      resolves "$wt" "$tipref" || tipref=refs/heads/$base
      tip=$(git -C "$wt" rev-parse -q --verify "$tipref^{commit}" 2>/dev/null) || continue
      ! git -C "$wt" merge-base --is-ancestor "$tip" HEAD 2>/dev/null || continue
      [ "$(git -C "$wt" rev-parse HEAD 2>/dev/null)" = "$sha" ] ||
        ! git -C "$wt" merge-base --is-ancestor HEAD "$tip" 2>/dev/null || continue
      moved=1
    done <<< "$rows"
    [ "$moved" = 1 ] || continue
    low=$(printf '%s' "$card" | tr '[:upper:]' '[:lower:]')
    card_seen "$card" "$low" build
    case $AGENT_SEEN in
      closed | none | idle | done) ;;
      *)
        say "$card in '$space': $under's branch has moved, but its agent is at work, so it takes the change at a later pass, or with the task restack its step begins with"
        continue
        ;;
    esac
    rc=0
    stack_restack "$space" "$dir" "$card" watch || rc=$?
    for said in ${STACK_SAID[@]+"${STACK_SAID[@]}"}; do say "$card in '$space': $under's branch has moved, so $said"; done
    case $rc in
      0) rm -f "$tries"; continue ;;
      2) continue ;;
    esac
    if [ "$STACK_HOW" != conflict ]; then
      say "$card in '$space': $under's branch has moved, but $STACK_WHY Trying again at the next pass."
      continue
    fi
    # The agent is woken once for a conflict, the first time a repo meets
    # it: a repo the note has a line for is one it was woken for already.
    say "$card in '$space': $STACK_WHY"
    if ! stack_woke "$tries" "$STACK_REPO"; then
      msg="ocnus-merges: a change pushed to the branch of $under, the slice below $card, conflicts with $card's work: $STACK_WHY Bring it up to date with ocnus task restack $space $card, as the sdlc skills say for a change below that conflicts."
      agent_wake "$space" "$card" "$low" "$msg" || continue
      say "$card in '$space': a change below conflicts with its work, so its agent is $WAKE_HOW"
    fi
    stack_try_note "$tries" "$STACK_REPO" "$STACK_TIP" "$card" || true
  done
  return 0
}

# Remove the notes of the stack pass that are of no more use: a card's
# .above note once its merge is recorded, and its .restack note once it
# neither waits on its merge nor has its stack open (stack_cards). While
# the open stacks cannot be read, every .restack note stays.
#   stack_tidy <the cards that wait, as merges_waiting prints them>
stack_tidy() {
  local waiting=$1 f space card sep=$'\x1f' open='' got=0
  for f in "$ENT_HOME"/merges/*/*.above "$ENT_HOME"/merges/*/*.restack; do
    [ -f "$f" ] || continue
    card=${f##*/} card=${card%.*}
    space=${f%/*} space=${space##*/}
    case $f in
      *.restack)
        if [ "$got" = 0 ]; then
          open=$(stack_cards 2>/dev/null) && got=1 || got=2
        fi
        [ "$got" = 1 ] || continue
        case $'\n'$waiting$'\n'$open$'\n' in *$'\n'"$space$sep$card"$'\n'*) ;; *) rm -f "$f" ;; esac
        ;;
      *)
        ! chain_merged "$space" "$card" || rm -f "$f"
        ;;
    esac
  done
  rmdir "$ENT_HOME"/merges/*/ "$ENT_HOME/merges" 2>/dev/null || true
}
