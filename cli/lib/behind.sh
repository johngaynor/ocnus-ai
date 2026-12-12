# Bringing a pull request that is behind its default branch up to date, for
# ocnus's watch on the merges (merges.sh). Sourced by cli/ocnus.
#
# Where the default branch takes a pull request only once it is up to date
# with it, as main's ruleset asks of ocnus's own (guide/pull-request-checks.md),
# each merge leaves every other open pull request blocked as behind it, until
# someone has the forge merge the default branch in. The forge says so of
# each: GitHub's mergeStateStatus is BEHIND only where the base branch
# requires it (github.sh), and GitLab's detailedMergeStatus is NEED_REBASE
# only where the project merges by fast-forward or semi-linear history,
# which takes a merge request only once it is rebased onto its target branch
# (gitlab.sh). forge_pulls notes each such pull request into the default
# branch, with no conflict, in its behind file.
#
# In a card's turn, once no pull request of the card is closed or in
# conflict, and the stack pass has not taken the card (stack_move, in
# stack.sh), the watch has the forge bring each pull request behind its
# default branch up to date (forge_update): on GitHub by a merge GitHub makes
# on the branch, as its Update branch button does, and on GitLab by a rebase
# GitLab makes of the branch, as its Rebase button does, FORGE_UPDATE_BY.
# Then it takes the forge's commit into the task's worktree, so that the
# agent's next push goes through without a force. No human acts, no agent is woken and no test runs here: the
# pull request's own checks run again on the forge. The forge will not merge
# it until they pass, so a merge question the card waits on is withdrawn
# meanwhile, as pr checking, and ocnus's watch asks it again once they have
# passed (behind_recheck).
#
# A repo of a stacked slice is left to the stack pass: one whose pull request
# goes into the slice below's branch, and one in a stack on GitHub, which the
# stack pass brings up to date by a rebase (stack_move). The bottom slice of
# a stack not on GitHub goes into the default branch, so it is brought up to
# date as any other, and the stack pass brings each slice above onto the
# change to its branch (stack_follow).
#
# The forge is asked only while the agent is not at work in the task's tab,
# as card_seen reads it (closed, none, idle or done), while the worktree has
# no changes that are not committed, and while its branch is at the commit
# the forge has at the pull request's head, once fetched. Otherwise the pass
# says why and leaves it for a later pass.
#
# What it did is noted in the card's .update file in the merges folder, a
# line for each pull request, which merges_tidy removes once the card no
# longer waits on its merge:
#   made <URL> <repo> <head>    the forge was asked to bring it up to date,
#                               when its head was <head>, and the worktree
#                               has not taken the forge's commit yet. It is
#                               noted before the forge is asked, so that a
#                               commit the forge makes after a call that
#                               failed is still taken.
#   refused <URL> <head> <tip> <why>
#                               the forge refused, with <why>, while its head
#                               was <head> and the default branch's newest
#                               commit <tip>. It is not asked again while
#                               both stay where they were, and `task log`
#                               shows why (merges_saw, merges_seen and
#                               card_agent, in agents.sh). The line goes once
#                               the pull request is not behind any more.
# The worktree takes the forge's commit straight after the forge took the
# update, waiting BEHIND_WAIT seconds at most for the forge to make it, and
# at each later pass (behind_take). When the worktree is at the head noted,
# that is a fast-forward to GitHub's merge, or, to GitLab's rebase, which
# rewrote the branch, a reset to it once it holds every change of the
# worktree's own commits. When the agent has committed on top since, its own
# commits are rebased onto the forge's commit. A rebase that conflicts is
# aborted, and the worktree left as it was.

# How long to wait, in seconds, for the forge to make the commit it took,
# straight after the update: GitHub makes its merge a moment later.
BEHIND_WAIT=30

# Set by `task take` (task_take), so that behind_take keeps the line of a
# take that failed, for the take that follows once it is settled.
BEHIND_KEEP=''

# The card's .update file.
#   behind_file <space> <card ID, in upper case>
behind_file() { printf '%s/merges/%s/%s.update' "$ENT_HOME" "$1" "$2"; }

# Put a line in a card's .update file in place of any line for its pull
# request, the line's second word, or, with no line given, take that
# pull request's line away. The file is written whole, and goes once it
# holds nothing.
#   behind_note <the card's .update file> <URL> [<line>]
behind_note() {
  local file=$1 url=$2 line=${3:-}
  mkdir -p "${file%/*}" 2>/dev/null || return 1
  {
    [ ! -f "$file" ] || awk -v u="$url" '$2 != u' "$file"
    [ -z "$line" ] || printf '%s\n' "$line"
  } > "$file.new" && mv -f "$file.new" "$file" || {
    rm -f "$file.new"
    say "could not write $file, so ocnus's watch may not remember what it asked of $FORGE_NAME"
    return 1
  }
  [ -s "$file" ] || rm -f "$file"
}

# Whether a card's .update file has a line of the kind given for the pull
# request given.
#   behind_has <the card's .update file> <made|refused> <URL>
behind_has() {
  [ -f "$1" ] && awk -v k="$2" -v u="$3" '$1 == k && $2 == u { found = 1 } END { exit !found }' "$1"
}

# Whether the agent of the card may have its worktree changed now: not at
# work in the task's tab, as card_seen reads it once a card's turn. It is
# read the first time it is asked, and kept in BEHIND_AGENT for the rest of
# the turn.
#   behind_agent <card ID, in upper case>
BEHIND_AGENT=''
behind_agent() {
  if [ -z "$BEHIND_AGENT" ]; then
    card_seen "$1" "$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')" pr
    BEHIND_AGENT=$AGENT_SEEN
  fi
  case $BEHIND_AGENT in closed | none | idle | done) return 0 ;; esac
  return 1
}

# Whether the commit given, as the forge's rewrite of a worktree's branch,
# holds every change of the commits at the worktree's HEAD since their
# merge base with it: for each file those commits change, a three-way merge
# of their change into the commit's version, by git merge-file, gives that
# version back, with no conflict. It reads the files, not each commit's
# patch-id, as git cherry does, which a clean rebase changes when the
# default branch has changed a line next to one the commits change, and it
# uses only what every git has. A file the commits remove holds only when the
# commit lacks it too. Anything it cannot read counts as a change the commit
# lacks.
#   behind_holds <worktree> <commit>
behind_holds() {
  local wt=$1 commit=$2 base tmp f h r b rc=0
  base=$(git -C "$wt" merge-base "$commit" HEAD 2>/dev/null) || return 1
  tmp=$(mktemp -d) || return 1
  if ! git -C "$wt" diff --no-renames --name-only -z "$base" HEAD > "$tmp/files" 2>/dev/null; then
    rm -rf "$tmp"
    return 1
  fi
  while IFS= read -r -d '' f; do
    h=$(git -C "$wt" rev-parse -q --verify "HEAD:$f" 2>/dev/null) || h=''
    r=$(git -C "$wt" rev-parse -q --verify "$commit:$f" 2>/dev/null) || r=''
    if [ -z "$h" ]; then
      [ -z "$r" ] || { rc=1; break; }
      continue
    fi
    [ -n "$r" ] || { rc=1; break; }
    [ "$h" != "$r" ] || continue
    b=$(git -C "$wt" rev-parse -q --verify "$base:$f" 2>/dev/null) || b=''
    git -C "$wt" cat-file blob "$r" > "$tmp/theirs" 2>/dev/null &&
      git -C "$wt" cat-file blob "$h" > "$tmp/mine" 2>/dev/null || { rc=1; break; }
    if [ -n "$b" ]; then
      git -C "$wt" cat-file blob "$b" > "$tmp/base" 2>/dev/null || { rc=1; break; }
    else
      : > "$tmp/base"
    fi
    git -C "$wt" merge-file -p "$tmp/theirs" "$tmp/base" "$tmp/mine" > "$tmp/merged" 2>/dev/null &&
      cmp -s "$tmp/merged" "$tmp/theirs" || { rc=1; break; }
  done < "$tmp/files"
  rm -rf "$tmp"
  return "$rc"
}

# Whether a worktree is on a branch with no changes that are not committed,
# so that the forge's commit can be taken into it.
#   behind_clean <worktree>
behind_clean() {
  git -C "$1" symbolic-ref -q HEAD >/dev/null 2>&1 &&
    [ -z "$(git -C "$1" status --porcelain --untracked-files=no 2>/dev/null)" ]
}

# A card's part in a pass, once its turn has come to its open pull requests
# (merges_check, in merges.sh): first each commit the forge was asked for
# before is taken into the worktree (behind_take), then each pull request
# the forge saw behind its default branch is brought up to date
# (behind_update). It needs the task's tabs read (AGENTS_ON), as it reads
# what the agent is doing. The check's lines and the checks file tell
# whether the merge question waits on checks (behind_checked).
#   behind_pass <space> <the space's folder> <card ID, in upper case> <the card's lines of forge_pulls> <the card's lines of the behind file> [<the check's lines> <the checks file>]
behind_pass() {
  local space=$1 dir=$2 card=$3 lines=$4 behind=$5 check=${6:-} checks=${7:-} file tdir
  file=$(behind_file "$space" "$card")
  [ -s "$behind" ] || [ -s "$file" ] || return 0
  [ "$AGENTS_ON" = 1 ] || return 0
  tdir=$(task_folder "$dir" "$card" 2>/dev/null) || return 0
  task_worktrees "$dir" "$tdir" "$card" || return 0
  BEHIND_AGENT=''
  behind_take "$space" "$card" "$tdir" "$file" || true
  behind_update "$space" "$card" "$tdir" "$file" "$lines" "$behind" "$check" "$checks"
}

# Have the forge bring each of a card's pull requests that it saw behind its
# default branch up to date, as the top of this file says, then take its
# commit into the worktree. TASK_WTS and TASK_BRANCHES are the card's
# worktrees, in the order of its lines of forge_pulls. A refused line of a
# pull request that is not behind any more goes first. Once the forge has
# taken an update, the merge question the card waits on is withdrawn
# (behind_recheck), but only while every open pull request of the card had
# a check on its newest commit (behind_checked).
#   behind_update <space> <card ID, in upper case> <the task's folder> <the card's .update file> <the card's lines of forge_pulls> <the card's lines of the behind file> [<the check's lines> <the checks file>]
behind_update() {
  local space=$1 card=$2 tdir=$3 file=$4 lines=$5 behind=$6 check=${7:-} checks=${8:-} sep=$'\x1f'
  local url kind u rest j wt branch repo default rows links base head tip now kept='' notes='' line list=()
  if [ -f "$file" ]; then
    while read -r kind u rest; do
      [ "$kind" = refused ] || continue
      awk -v u="$u" '$2 == u { found = 1 } END { exit !found }' "$behind" 2>/dev/null || kept="$kept $u"
    done < "$file"
    for u in $kept; do behind_note "$file" "$u" || true; done
  fi
  [ -s "$behind" ] || return 0
  rows=$(stack_rows "$space" "$card" 2>/dev/null) || rows=''
  links=$(stack_links "$space" "$card" 2>/dev/null) || links=''
  # Read first, so that nothing a pull request's turn runs reads the rest.
  while IFS= read -r line; do list+=("$line"); done < "$behind"
  for line in ${list[@]+"${list[@]}"}; do
    read -r _ url <<< "$line"
    [ -n "$url" ] || continue
    # The worktree whose pull request it is.
    wt='' branch='' j=0
    while read -r _ _ rest; do
      [ "$j" -lt "${#TASK_WTS[@]}" ] || break
      [ "$rest" != "$url" ] || { wt=${TASK_WTS[j]} branch=${TASK_BRANCHES[j]}; }
      j=$((j + 1))
    done < "$lines"
    [ -n "$wt" ] || continue
    repo=${wt##*/}
    default=$(stack_default "$wt")
    # A stacked slice's pull request into the slice below's branch, and one
    # in a stack on GitHub, are the stack pass's.
    base=$(awk -F "$sep" -v r="$repo" '$1 == r { print $3; exit }' <<< "$rows")
    [ -z "$base" ] || [ "$base" = "$default" ] || continue
    [ -z "$(stack_link_of "$links" "$repo")" ] || continue
    # An update asked for already, that the worktree has not taken yet.
    ! behind_has "$file" made "$url" || continue
    pull_name "$url"
    if ! behind_agent "$card"; then
      say "$card in '$space': $PULL_NAME is behind its default branch, but its agent is at work, so it is brought up to date at a later pass"
      continue
    fi
    if ! behind_clean "$wt"; then
      say "$card in '$space': $PULL_NAME is behind its default branch, but the worktree $wt has changes that are not committed, so it is brought up to date at a later pass"
      continue
    fi
    git -C "$wt" fetch -q origin "$branch" "$default" </dev/null 2>/dev/null || {
      say "$card in '$space': $PULL_NAME is behind its default branch, but $repo could not be fetched, so it is brought up to date at a later pass"
      continue
    }
    head=$(git -C "$wt" rev-parse -q --verify "refs/remotes/origin/$branch^{commit}" 2>/dev/null) || continue
    tip=$(git -C "$wt" rev-parse -q --verify "refs/remotes/origin/$default^{commit}" 2>/dev/null) || continue
    # The branch holds the default branch's newest commit already: what the
    # forge said is out of date.
    ! git -C "$wt" merge-base --is-ancestor "$tip" "$head" 2>/dev/null || continue
    # Refused at this head and this commit of the default branch.
    awk -v u="$url" -v h="$head" -v t="$tip" '$1 == "refused" && $2 == u && $3 == h && $4 == t { found = 1 } END { exit !found }' \
      "$file" 2>/dev/null && continue
    if [ "$(git -C "$wt" rev-parse HEAD 2>/dev/null)" != "$head" ]; then
      say "$card in '$space': $PULL_NAME is behind its default branch, but the worktree's $branch is not at ${head:0:12}, the commit $FORGE_NAME has, so it is brought up to date at a later pass"
      continue
    fi
    behind_note "$file" "$url" "made $url $repo $head" || continue
    if forge_update "$url" "$head"; then
      say "$card in '$space': $PULL_NAME is behind its default branch, so $FORGE_NAME was asked to bring it up to date by a $FORGE_UPDATE_BY"
      behind_take "$space" "$card" "$tdir" "$file" "$url" || true
      # The commit the forge made, as the take's fetch read it, on which its
      # checks run again.
      now=$(git -C "$wt" rev-parse -q --verify "refs/remotes/origin/$branch^{commit}" 2>/dev/null) || now=''
      pull_name "$url"
      if [ -n "$now" ] && [ "$now" != "$head" ]; then
        notes="${notes:+$notes }ocnus's watch brought $PULL_NAME up to date with $default; its checks run again on ${now:0:12}."
      else
        notes="${notes:+$notes }ocnus's watch brought $PULL_NAME up to date with $default; its checks run again once $FORGE_NAME has made its $FORGE_UPDATE_BY."
      fi
    elif [ "$FORGE_UPDATE_REFUSED" = 1 ]; then
      behind_note "$file" "$url" "refused $url $head $tip $(plain_note "$FORGE_WHY")" || true
      say "$card in '$space': $PULL_NAME is behind its default branch, and $FORGE_NAME would not bring it up to date: $FORGE_WHY"
    else
      # The forge may have taken it all the same: the line stays, so that
      # the next pass takes a commit it made, or asks again.
      say "$card in '$space': $PULL_NAME is behind its default branch, but $FORGE_NAME could not be asked to bring it up to date ($FORGE_WHY). Trying again at the next pass."
    fi
  done
  [ -n "$notes" ] || return 0
  behind_checked "$check" "$checks" || return 0
  behind_recheck "$space" "$card" "$notes" || true
}

# Whether every open pull request of a card had a check on its newest
# commit, passed, running or failed, as the checks file of forge_pulls says,
# with at least one open: so that its merge question waits on checks, which
# run again once it is brought up to date. Where one has none, as in a repo
# whose pull requests run no checks, the question is the one the agent asks
# itself once the watch has woken it for that (merges_bare_wake), and the
# forge merges the update at once, with no check to wait for, so it is not
# withdrawn: withdrawn, the watch would wake the agent to ask it again.
#   behind_checked <the check's lines> <the checks file>
behind_checked() {
  local check=$1 checks=$2 state url u s sum n=0
  [ -f "$check" ] && [ -f "$checks" ] || return 1
  while read -r state url; do
    [ "$state" = open ] && [ -n "$url" ] || continue
    sum=''
    while read -r u s _; do [ "$u" != "$url" ] || sum=$s; done < "$checks"
    case $sum in passed | running | failed) n=$((n + 1)) ;; *) return 1 ;; esac
  done < "$check"
  [ "$n" -gt 0 ]
}

# Withdraw the merge question once the forge has taken an update of the
# card's pull requests: the forge runs their checks again on its new commit,
# and will not merge them until those pass, so the human is not to be asked
# meanwhile. When the card's latest row is the merge question, pr
# needs-human with the options MERGES_ASK_OPTIONS, on pull requests that
# each have a check (behind_checked, which behind_update asks first), it
# records pr checking, with the question's summary as its own, since
# merges_ask, in merges.sh, puts that summary on the question it asks again
# once every check has passed, and the note given, which pull requests were
# brought up to date and the commit their checks run on, as its flags. It
# does so in one statement, and only while that question is still the
# card's latest row, so that an answer recorded first wins. Another question
# of the pr step, as about a check that failed, and a card already at pr
# checking, get nothing. The agent is told nothing: the question it was
# parked on drops out of `task asks` and Needs you, as any question no
# longer the latest does, and merges_ask asks it again. Then the card's
# attachment in Linear is brought up to date (holder_sync), kept for the
# watch to make when Linear refused it for a reason that may pass
# (kept_write, in linear-kept.sh). It fails when the store could not be
# written.
#   behind_recheck <space> <card ID, in upper case> <the note>
behind_recheck() {
  local space=$1 card=$2 note=$3 s c at id
  s=$(sql_str "$space") c=$(sql_str "$card")
  at=$(date -u +%Y-%m-%dT%H:%M:%SZ)
  id=$(store -bail "$STORE" "begin immediate;
    insert into handoffs (at, space, card, step, status, summary, flags)
      select $(sql_str "$at"), $s, $c, 'pr', 'checking', summary, $(sql_str "$note")
      from handoffs where space = $s and card = $c and step = 'pr' and status = 'needs-human'
        and options = $(sql_str "$MERGES_ASK_OPTIONS")
        and id = (select max(id) from handoffs where space = $s and card = $c);
    select case when changes() = 1 then last_insert_rowid() else '' end;
    commit;") || return 1
  case $id in '' | *[!0123456789]*) return 0 ;; esac
  say "$card in '$space': its ${FORGE_PULL}s' checks run again on the update, so the human is asked to merge them again once those pass"
  kept_write "$space" "$card" "$id" hold sync
}

# Take the commit the forge made on a pull request's branch, its merge or its
# rebase, FORGE_UPDATE_BY, into the task's
# worktree, for each made line of the card's .update file, or only the one of
# the pull request given, straight after its update, when it waits
# BEHIND_WAIT seconds at most for the forge to make it. The line goes once
# the worktree holds the forge's head, and stays while the agent is at work
# or the worktree has changes not committed, for a later pass. A later pass
# that finds the forge's head where it was noted drops the line, as the
# forge never made its commit: the pull request, still behind, is asked
# about again. A worktree at the head noted fast-forwards to the forge's
# commit, or, where the forge rewrote the branch, as GitLab's rebase does,
# so that its commit no longer holds the head noted, is reset to it once it
# holds every change of the worktree's own commits (behind_holds), by their
# files, not by each commit's patch-id, which a clean rebase changes when
# the default branch has changed a line next to one the commits change. Its
# own commits on top of the head noted, as the agent's since, go onto the
# forge's commit by a rebase, aborted on a conflict, and the line goes then
# too, saying so. It fails when it leaves a worktree without the forge's
# commit, for any reason but one the worktree does not need it for, as a
# commit the forge never made, so that `task take` can stop (task_take);
# the watch's own calls go on all the same. With BEHIND_KEEP set, as `task
# take` sets it, a line whose take failed stays, so that the take is made
# again once what stopped it is settled; the watch drops it, as the forge is
# asked again once the pull request is behind again.
#   behind_take <space> <card ID, in upper case> <the task's folder> <the card's .update file> [<URL>]
behind_take() {
  local space=$1 card=$2 tdir=$3 file=$4 only=${5:-} kind url repo noted rest line list=()
  local wt branch remote n old err files left=0
  [ -f "$file" ] || return 0
  while IFS= read -r line; do list+=("$line"); done < "$file"
  for line in ${list[@]+"${list[@]}"}; do
    read -r kind url repo noted rest <<< "$line"
    [ "$kind" = made ] && [ -n "$noted" ] || continue
    [ -z "$only" ] || [ "$url" = "$only" ] || continue
    pull_name "$url"
    wt=$tdir/$repo
    if ! branch=$(git -C "$wt" symbolic-ref -q --short HEAD 2>/dev/null); then
      [ -e "$wt/.git" ] || { behind_note "$file" "$url" || true; continue; }
    fi
    if ! behind_agent "$card" || ! behind_clean "$wt"; then
      say "$card in '$space': $FORGE_NAME's $FORGE_UPDATE_OF $PULL_NAME is taken into the worktree $wt at a later pass, once its agent is not at work and it has no changes that are not committed"
      left=1
      continue
    fi
    git -C "$wt" fetch -q origin "$branch" </dev/null 2>/dev/null || true
    remote=$(git -C "$wt" rev-parse -q --verify "refs/remotes/origin/$branch^{commit}" 2>/dev/null) || remote=''
    n=0
    while [ -n "$only" ] && [ "$remote" = "$noted" ] && [ "$n" -lt "$BEHIND_WAIT" ]; do
      sleep 1 || break
      n=$((n + 1))
      git -C "$wt" fetch -q origin "$branch" </dev/null 2>/dev/null || true
      remote=$(git -C "$wt" rev-parse -q --verify "refs/remotes/origin/$branch^{commit}" 2>/dev/null) || remote=''
    done
    if [ -z "$remote" ]; then
      say "$card in '$space': $FORGE_NAME has no $branch for $PULL_NAME now, so its worktree is left as it is"
      behind_note "$file" "$url" || true
      continue
    fi
    if [ "$remote" = "$noted" ]; then
      if [ -n "$only" ]; then
        say "$card in '$space': $FORGE_NAME has not made its $FORGE_UPDATE_OF $PULL_NAME yet, so the worktree takes it at a later pass"
      else
        behind_note "$file" "$url" || true
      fi
      continue
    fi
    old=$(git -C "$wt" rev-parse HEAD 2>/dev/null) || { left=1; continue; }
    if git -C "$wt" merge-base --is-ancestor "$remote" HEAD 2>/dev/null; then
      :
    elif [ "$old" = "$noted" ] && git -C "$wt" merge-base --is-ancestor "$noted" "$remote" 2>/dev/null; then
      if ! git -C "$wt" merge -q --ff-only "$remote" </dev/null >/dev/null 2>&1; then
        say "$card in '$space': could not take $FORGE_NAME's $FORGE_UPDATE_OF $PULL_NAME into the worktree $wt, so it is left as it was"
        [ -n "$BEHIND_KEEP" ] || behind_note "$file" "$url" || true
        left=1
        continue
      fi
      say "$card in '$space': the worktree $wt took $FORGE_NAME's $FORGE_UPDATE_OF $PULL_NAME, at ${remote:0:12}"
    elif [ "$old" = "$noted" ]; then
      # The forge rewrote the branch, as GitLab's rebase does: the worktree
      # takes it whole once it holds every change of the worktree's own
      # commits, so that nothing of theirs is lost.
      if ! behind_holds "$wt" "$remote" ||
        ! git -C "$wt" checkout -q --no-track -B "$branch" "$remote" </dev/null >/dev/null 2>&1; then
        say "$card in '$space': could not take $FORGE_NAME's $FORGE_UPDATE_OF $PULL_NAME into the worktree $wt, as it lacks a change of the worktree's own commits or would overwrite a file there, so it is left as it was"
        [ -n "$BEHIND_KEEP" ] || behind_note "$file" "$url" || true
        left=1
        continue
      fi
      say "$card in '$space': the worktree $wt took $FORGE_NAME's $FORGE_UPDATE_OF $PULL_NAME, at ${remote:0:12}"
    elif git -C "$wt" merge-base --is-ancestor "$noted" HEAD 2>/dev/null; then
      if ! err=$(git -C "$wt" rebase -q --onto "$remote" "$noted" </dev/null 2>&1); then
        files=$(git -C "$wt" diff --name-only --diff-filter=U 2>/dev/null | tr '\n' ' ')
        git -C "$wt" rebase --abort >/dev/null 2>&1 || true
        [ "$(git -C "$wt" rev-parse HEAD 2>/dev/null)" = "$old" ] || git -C "$wt" reset -q --hard "$old" 2>/dev/null || true
        if [ -n "$files" ]; then
          say "$card in '$space': taking $FORGE_NAME's $FORGE_UPDATE_OF $PULL_NAME into the worktree $wt, with the commits made there since on top, conflicts in ${files% }, so it was left as it was"
        else
          say "$card in '$space': could not take $FORGE_NAME's $FORGE_UPDATE_OF $PULL_NAME into the worktree $wt, so it was left as it was: $(printf '%s' "$err" | sed -n '/[^[:space:]]/{p;q;}')"
        fi
        [ -n "$BEHIND_KEEP" ] || behind_note "$file" "$url" || true
        left=1
        continue
      fi
      say "$card in '$space': the worktree $wt took $FORGE_NAME's $FORGE_UPDATE_OF $PULL_NAME, at ${remote:0:12}, with the commits made there since on top"
    else
      say "$card in '$space': the worktree $wt no longer holds ${noted:0:12}, the head of $PULL_NAME when $FORGE_NAME was asked to bring it up to date, so it is left as it is"
      left=1
      [ -n "$BEHIND_KEEP" ] || behind_note "$file" "$url" || true
      continue
    fi
    behind_note "$file" "$url" || true
  done
  [ "$left" = 0 ]
}

# `ocnus task take <space> <card>`: take into the card's task's worktrees each
# merge ocnus's watch had the forge make on one of the card's pull requests
# that they do not hold yet, for each made line of the card's .update file,
# so that a push from them goes through without a force. sdlc-pr runs it
# before it changes anything, as when it is woken to make a change asked
# for in the tab or to settle a conflict, right after an update the watch
# has not taken yet. It is the agent's own call, from the tab where it is at
# work, so the agent counts as not at work here (BEHIND_AGENT). Each take
# waits BEHIND_WAIT seconds at most for a merge the forge has not made yet,
# as the watch's does straight after the update (behind_take), and leaves one
# the forge has still not made for a later take, keeping its line, since a
# push from a worktree without it goes through. It says when there is nothing
# to take, and stops, saying why, when a worktree is left without the forge's
# merge, as one with changes not committed, or with the agent's own commits
# that conflict with the merge, keeping the line (BEHIND_KEEP), so that the
# take is made again once that is settled.
#   task_take <space> <card>
task_take() {
  local name=${1:-} card=${2:-} dir tdir file kind url repo rest wt before line list=() took=0 left=0
  [ "$#" -eq 2 ] || die "usage: ocnus task take <space> <card>"
  dir=$(space_dir "$name")
  [[ $card =~ $CARD_RE ]] || die "'$card' is not a card ID like ABC-122. Usage: ocnus task take $name <card>"
  card=$(printf '%s' "$card" | tr '[:lower:]' '[:upper:]')
  tdir=$(task_folder "$dir" "$card")
  file=$(behind_file "$name" "$card")
  if [ -f "$file" ]; then
    while IFS= read -r line; do list+=("$line"); done < "$file"
  fi
  for line in ${list[@]+"${list[@]}"}; do
    read -r kind url repo rest <<< "$line"
    [ "$kind" = made ] && [ -n "$repo" ] || continue
    wt=$tdir/$repo
    before=$(git -C "$wt" rev-parse -q --verify HEAD 2>/dev/null) || before=''
    BEHIND_AGENT=idle
    BEHIND_KEEP=1
    behind_take "$name" "$card" "$tdir" "$file" "$url" || left=$((left + 1))
    [ "$(git -C "$wt" rev-parse -q --verify HEAD 2>/dev/null)" = "$before" ] || took=$((took + 1))
  done
  [ "$left" = 0 ] ||
    die "$card's worktrees do not hold every commit ocnus's watch had $FORGE_NAME make, as said above, so a push from them may be refused. Settle what it says, then run ocnus task take $name $card again."
  if [ "$took" = 0 ]; then
    say "Nothing to take: $card's worktrees hold every commit ocnus's watch had $FORGE_NAME make."
  else
    say "$card's worktrees hold every commit ocnus's watch had $FORGE_NAME make, so a push from them goes through without a force."
  fi
}
