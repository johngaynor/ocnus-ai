# Asking GitHub about the pull requests of the cards that wait on their
# merge. Sourced by cli/ocnus.
#
# This is GitHub's back end of the forge layer (forge.sh): each forge_<op>
# there calls github_<op> here, which sets the operation's FORGE_* results,
# in ocnus's words, as forge.sh's contract for it says.
#
# ocnus's watch on the merges (merges.sh) asks GitHub about the pull
# requests of every card that waits on its merge at once, in one GraphQL call
# a pass, with `gh api graphql` (github_pulls), rather than with one `gh pr
# list` in each worktree of each card. So while cards wait on their merges,
# GitHub is asked once a minute, however many cards wait, in however many
# spaces and repos. The call names each worktree's repo, from its origin
# (github_repo), and its branch, and asks for that branch's newest pull
# request, with whether it can be merged and what its checks came to. Its
# answer is read by these rules (GITHUB_READ): only the newest pull request
# counts, an open one that GitHub says conflicts with its default branch is
# conflict, and one whose mergeable is still UNKNOWN, while GitHub works
# that out, is open. An open one is ready to merge, ready, when GitHub says
# that it can be merged, MERGEABLE, and that every check on its newest
# commit passed: its statusCheckRollup, which sums up its check runs and
# commit statuses, is SUCCESS, or null, as for a pull request with no
# checks. It is open while a check is pending, and once one has failed. A
# review that the repo's rules ask for is not a check, so ready does not say
# that GitHub would let it merge. A pull request merged into another branch
# than its repo's default branch, as a stacked slice's may be merged into the
# slice below's branch (stack.sh), is below, not merged, until its work has
# reached the default branch: the commit at its head is there, or the pull
# request below has taken it there, by a merge commit, a squash or a rebase
# (github_landed). An open one that GitHub says is BEHIND
# its default branch, as where the base branch requires branches to be up to
# date before they merge, is open, never ready, and the call notes it in a
# file of its own, behind, for ocnus's watch to bring up to date: it asks
# GitHub to merge the default branch into it (github_update, by forge_update
# in behind.sh). The same call asks for the checks on each open pull
# request's newest commit, and notes what they came to in a file of their
# own, checks (GITHUB_CHECKS_READ), from which ocnus's watch wakes the card's
# agent for a check that failed (merges.sh). Asking GitHub sits here alone,
# so that another host, such as GitLab, can sit beside it later.
#
# `gh search prs` asks across repos too, but it cannot say whether an open
# pull request is in conflict.
#
# `task answer` merges a card's pull requests here too, when the human
# answers its merge with merge (asks.sh), and so does ocnus's watch, in a
# space with auto merge on (automerge.sh). One call of the same shape asks
# what the merge of each needs (github_pulls with merge): whether GitHub
# would merge it as it stands, the commit at its head, what its checks came
# to, and whether its repo allows squash merging, squashMergeAllowed. Then
# one mutation merges each (github_merge), by squash, whatever method
# GitHub's merge button would use for the human there, and only at that
# commit. The stack pass moves
# a stacked slice's pull request into its default branch once the slice below
# has merged (github_retarget). Once one merges in a stack, its head, as
# GitHub merged it, is fetched from GitHub's ref for it (github_head_ref).
#
# Stacks on GitHub, in which each pull request goes into the branch of the
# one below it and GitHub moves each into the default branch as the one below
# it merges, are asked for with GitHub's REST API, as GraphQL cannot make
# them: `gh api`, with the version of the API that has them (github_rest).
# The stack pass links a stacked slice's pull request into a stack with the
# one below it (stack.sh, by github_stacks), and `task answer` merges one in
# a stack with GitHub's asynchronous merge, which GitHub asks for to merge a
# stacked pull request (github_merge with stacked, by github_merge_async).
# `task replay` asks it for the commit a miss's pull request merged as
# (github_merge_commit). `task restack --onto-default`, which rebuilds
# a slice without the work of a slice below whose pull request was closed
# without merging, first has GitHub take the slice's pull request off its
# stack (github_stacks, by github_unstack).
#
# The `ocnus pr` commands (pr.sh), which the skills and prompts run in place
# of gh, ask with gh's own commands: `gh auth status` whether gh is signed in
# (github_auth), `gh repo view` a repo's default branch (github_default), `gh
# pr list` a branch's newest pull request (github_newest), `gh pr view` and
# `gh pr diff` one pull request (github_view and github_diff), `gh api
# graphql` the checks on its newest commit and `gh run view --log-failed` the
# log of each that failed (github_checks), `gh pr create`
# or `gh pr edit` to open one or update it (github_open), and `gh pr close` to
# close one, never with --delete-branch (github_close). Nothing else here
# changes anything on GitHub, nothing merges a pull request but github_merge,
# and nothing turns on auto-merge. github_update merges the default branch
# into a pull request's branch, as GitHub's Update branch button does.
#
# The same call says what became of the pull request below each stacked
# slice: the stack pass adds the branch each one sits on to the branches of
# the cards that wait (stack_asks, in stack.sh), and wakes the agent of each
# slice above one closed without merging.

# The most worktrees one call asks about. More are asked about in calls of
# this many, so the common case stays one call.
GITHUB_BATCH=100

# Whether gh is on the PATH (forge_cli).
#   github_cli
github_cli() { command -v gh >/dev/null 2>&1; }

# A worktree's repo on GitHub, from the URL of its origin as git keeps it,
# before any url.<base>.insteadOf rewrites it:
# https://github.com/<owner>/<name> or git@github.com:<owner>/<name>, each
# with or without .git. It sets GITHUB_OWNER and GITHUB_NAME, and FORGE_REPO
# to <owner>/<name> (forge_repo), or fails with why in GITHUB_WHY and
# FORGE_WHY: the worktree has no origin, or its origin is not on GitHub.
#   github_repo <worktree>
GITHUB_OWNER='' GITHUB_NAME='' GITHUB_WHY=''
github_repo() {
  local url re='^(https://github\.com/|git@github\.com:)([^/[:space:]]+)/([^/[:space:]]+)/?$'
  GITHUB_OWNER='' GITHUB_NAME='' GITHUB_WHY='' FORGE_REPO='' FORGE_WHY=''
  url=$(git -C "$1" config --get remote.origin.url 2>/dev/null) || url=''
  if [ -z "$url" ]; then
    GITHUB_WHY='it has no origin, so GitHub cannot be asked about it'
    FORGE_WHY=$GITHUB_WHY
    return 1
  fi
  if [[ $url =~ $re ]] && [ -n "${BASH_REMATCH[3]%.git}" ]; then
    GITHUB_OWNER=${BASH_REMATCH[2]} GITHUB_NAME=${BASH_REMATCH[3]%.git}
    FORGE_REPO=$GITHUB_OWNER/$GITHUB_NAME
    return 0
  fi
  GITHUB_WHY="its origin, $url, is not on GitHub"
  FORGE_WHY=$GITHUB_WHY
  return 1
}

# GitHub's answer to github_ask's call, read as one line for each branch it
# asked about, p0 to p<$n - 1>, in order: merged, ready, open, closed or
# conflict, then the pull request's URL; below, the commit at its head, the
# repo's default branch and the URL, for one merged into another branch,
# which github_landed reads as merged once its work has reached the default
# branch; behind and the URL, for an open one into the default branch that GitHub's
# mergeStateStatus says is BEHIND it, with no conflict; none when the branch
# has none; or
# failed and GitHub's words when it answered that repo with an error, such
# as one it cannot find. A closed pull request is closed, whatever GitHub
# says of its conflicts, and an open one is ready only when it can be merged
# and its checks passed, or it has none. An error that GitHub gives for a
# pull request's checks alone, as when gh's token may not read them, fails
# nothing: the pull request is read without them, so an open one is open,
# never ready, and a merged one is still merged. An answer that is empty, or
# holds no data, is an error, so that the whole call counts as failed. With
# $merge, the answer is to github_pulls with merge, and an open pull
# request's line is open, then what GitHub's mergeStateStatus for it says,
# the method, its base, the pull request's id, the commit at its head, what
# its checks came to, and its URL:
# never ready or conflict, which mergeStateStatus says better. The status
# and the method are in ocnus's words (forge_pulls):
# CLEAN, and HAS_HOOKS and UNSTABLE, which GitHub merges too, are clean,
# DIRTY, BLOCKED, BEHIND and DRAFT are dirty, blocked, behind and draft, and
# any other, as UNKNOWN while GitHub works it out, is unknown. The method is
# squash, the one way ocnus merges, where the repo's squashMergeAllowed is
# true, and none where it is not, so that nothing of the card is merged. The
# base is - for a pull request into the repo's default branch, and the
# branch it goes into otherwise, as a stacked slice's goes into the slice
# below's. The checks are passed when its statusCheckRollup is SUCCESS, none
# when it is null, as with no check on its newest commit, and pending for
# any other, a failure too, and when GitHub gave an error for them.
GITHUB_READ='input
  | if (.data | type) != "object" then error("no data") else . end
  | . as $all
  | ($all.errors // []) as $errors
  | range(0; $n) | "p\(.)" as $alias
  | [$errors[] | select((.path // [])[0] == $alias)] as $mine
  | ([$mine[] | select(any(.path[]; . == "statusCheckRollup") | not) | .message] | first) as $own
  | any($mine[]; any(.path[]; . == "statusCheckRollup")) as $unchecked
  | $all.data[$alias] as $repo
  | if $own != null then "failed \($own)"
    elif $repo == null then "failed \(([$errors[] | .message] | first) // "GitHub gave no answer for it")"
    else ($repo.pullRequests.nodes // [])[0] as $pr
      | if $pr == null then "none"
        elif $pr.state == "MERGED" and ($merge | not) and ($pr.baseRefName | type) == "string"
          and ($repo.defaultBranchRef.name | type) == "string" and $pr.baseRefName != $repo.defaultBranchRef.name
          then "below \($pr.headRefOid // "-") \($repo.defaultBranchRef.name) \($pr.url)"
        elif $pr.state == "MERGED" then "merged \($pr.url)"
        elif $pr.state == "CLOSED" then "closed \($pr.url)"
        elif $merge then
          ({"CLEAN": "clean", "HAS_HOOKS": "clean", "UNSTABLE": "clean", "DIRTY": "dirty", "BLOCKED": "blocked",
            "BEHIND": "behind", "DRAFT": "draft"}[$pr.mergeStateStatus // "" | tostring] // "unknown") as $status
          | (if $repo.squashMergeAllowed == true then "squash" else "none" end) as $method
          | (if ($pr.baseRefName | type) == "string" and ($repo.defaultBranchRef.name | type) == "string"
              and $pr.baseRefName != $repo.defaultBranchRef.name then $pr.baseRefName else "-" end) as $base
          | (if $unchecked then "pending" elif $pr.statusCheckRollup == null then "none"
             elif $pr.statusCheckRollup.state == "SUCCESS" then "passed" else "pending" end) as $checks
          | "open \($status) \($method) \($base) \($pr.id // "-") \($pr.headRefOid // "-") \($checks) \($pr.url)"
        elif $pr.state == "OPEN" and $pr.mergeable == "CONFLICTING" then "conflict \($pr.url)"
        elif $pr.state == "OPEN" and $pr.mergeStateStatus == "BEHIND" and ($pr.baseRefName | type) == "string"
          and $pr.baseRefName == $repo.defaultBranchRef.name then "behind \($pr.url)"
        elif $pr.state == "OPEN" and $pr.mergeable == "MERGEABLE" and ($unchecked | not)
          and ($pr.statusCheckRollup == null or $pr.statusCheckRollup.state == "SUCCESS") then "ready \($pr.url)"
        else "open \($pr.url)" end
    end
  | split("\r") | join(" ") | split("\n") | join(" ")'

# What the checks on a pull request's newest commit came to, for
# GITHUB_CHECKS_READ and github_checks, from the nodes of its
# statusCheckRollup's contexts: each a check run, as a job of a GitHub
# Actions workflow is, or a commit status, as another app may set.
#   check_name     a check run's name, or a status's context
#   check_state    passed, running, failed or skipped: a check run not
#                  completed is running; one completed is passed for
#                  SUCCESS or NEUTRAL, skipped for SKIPPED or STALE, and
#                  failed for FAILURE, TIMED_OUT, CANCELLED, STARTUP_FAILURE,
#                  ACTION_REQUIRED or any other. A status is passed for
#                  SUCCESS, failed for ERROR or FAILURE, and running for
#                  PENDING, EXPECTED or any other.
#   newest_checks  the newest check of each name, by when it started, one
#                  not started yet the newest: a run cancelled by a later
#                  run of the same workflow on the same commit, as an edit
#                  of the pull request starts, does not count, though its
#                  jobs ended as cancelled or failed.
#   checks_sum     running while one runs, failed when none runs and one
#                  failed, passed when none of them did, and none with no
#                  check at all.
GITHUB_CHECK_DEFS='def check_name: (if .__typename == "StatusContext" then .context else .name end) // "" | tostring;
  def check_state:
    if .__typename == "StatusContext" then
      ({"SUCCESS": "passed", "ERROR": "failed", "FAILURE": "failed"}[.state // "" | tostring] // "running")
    elif .status != "COMPLETED" then "running"
    else ({"SUCCESS": "passed", "NEUTRAL": "passed", "SKIPPED": "skipped", "STALE": "skipped"}[.conclusion // "" | tostring]
      // "failed") end;
  def newest_checks: [.[]? | select(type == "object")] | group_by(check_name) | map(sort_by(.startedAt // "9999") | last);
  def checks_sum: [.[] | check_state] as $s
    | if ($s | length) == 0 then "none" elif any($s[]; . == "running") then "running"
      elif any($s[]; . == "failed") then "failed" else "passed" end;'

# The checks of each open pull request in GitHub's answer to github_ask's
# call, a line each, for the checks file (forge_pulls): its URL, what its
# checks came to (checks_sum), running, failed, passed or none, the commit at
# its head, and the names of those that failed, by a comma, when they
# failed. A branch GitHub answered with an error, its checks' alone too, has
# no line, nor has one whose newest pull request is not open.
GITHUB_CHECKS_READ='input
  | . as $all
  | ($all.errors // []) as $errors
  | range(0; $n) | "p\(.)" as $alias
  | select(any($errors[]; (.path // [])[0] == $alias) | not)
  | (($all.data[$alias] // {}).pullRequests.nodes // [])[0]
  | select(type == "object" and .state == "OPEN" and (.url | type) == "string")
  | ((.statusCheckRollup // {}).contexts.nodes // [] | newest_checks) as $checks
  | ($checks | checks_sum) as $sum
  | (if $sum == "failed" then [$checks[] | select(check_state == "failed") | check_name] | join(",") else "" end) as $failed
  | "\(.url) \($sum) \(.headRefOid // "-") \($failed)"
  | split("\r") | join(" ") | split("\n") | join(" ")'

# Ask GitHub for the newest pull request of each branch given, in one call,
# or in calls of GITHUB_BATCH when more are given (forge_pulls). Each line on
# stdin is a key, which holds no space, the worktree, and its branch, with
# the unit separator between them. It prints a line for each, in the same
# order:
#   <key> merged|ready|open|closed|conflict|below <the pull request's URL>
#   <key> none                       the branch has no pull request
#   <key> failed <the worktree's folder>: <why>
# ready is an open pull request that can be merged and whose checks passed,
# and below one merged into another branch than the default branch, whose
# work has not reached it yet, as its head has not, nor has the pull request
# below taken it there (GITHUB_READ, github_landed). An open one GitHub says is behind its
# default branch is open, and the line <key> <the pull request's URL> goes
# into the file behind, in the folder given, which the call empties first
# (forge_pulls). The line of each open pull request's checks goes into the
# file checks, in the same folder, which the call empties first too
# (GITHUB_CHECKS_READ). A call that fails as a whole, such as with GitHub out of
# reach, fails every line it asked about, with gh's words, which
# FORGE_CALL_WHY keeps: the first such call's, or empty when none did.
# FORGE_SIGN_IN is 1 then when gh needs signing in: it exits 4 when it has
# no sign-in (gh help exit-codes), and names HTTP 401 when GitHub refuses its
# token. A repo that GitHub answers with an error fails only its own lines,
# with GitHub's words, and is not a call that failed, and a worktree whose
# origin is not on GitHub is not asked about.
# With merge, it asks what the merge of each branch's newest pull request
# needs instead, and prints the same lines, but for an open pull request's:
#   <key> open <status> <method> <base> <id> <head commit> <checks> <URL>
# The status is what GitHub's mergeStateStatus says, whether it would merge
# it as it stands, in ocnus's words (GITHUB_READ): clean, or why not, dirty
# for a conflict, blocked for a required check or review, behind, draft, or
# unknown while GitHub works that out. The method is squash where the repo's
# squashMergeAllowed is true, and none where it does not allow squash
# merging, the base - for a pull request into the default branch, or the
# branch it goes into, and the checks passed, none or pending, from its
# statusCheckRollup (GITHUB_READ).
#   github_pulls <a folder for gh's answers> [merge]
github_pulls() {
  local scratch=$1 merge=false sep=$'\x1f' key wt branch keys=() wts=() lines=() asks=() i n
  [ "${2:-}" != merge ] || merge=true
  FORGE_SIGN_IN=0 FORGE_CALL_WHY=''
  : > "$scratch/behind"
  : > "$scratch/checks"
  while IFS=$sep read -r key wt branch; do
    [ -n "$key" ] || continue
    i=${#keys[@]}
    keys+=("$key") wts+=("$wt") lines+=('')
    if github_repo "$wt"; then
      asks+=("$i$sep$GITHUB_OWNER$sep$GITHUB_NAME$sep$branch")
    else
      lines[i]="failed ${wt##*/}: $GITHUB_WHY"
    fi
  done
  [ "${#keys[@]}" -gt 0 ] || return 0
  for ((n = 0; n < ${#asks[@]}; n += GITHUB_BATCH)); do
    github_ask "$scratch" "$merge" "${asks[@]:n:GITHUB_BATCH}"
  done
  for ((i = 0; i < ${#keys[@]}; i++)); do
    printf '%s %s\n' "${keys[i]}" "${lines[i]}"
  done
}

# One call to GitHub, for the branches given, as github_pulls's asks: the
# line's number, the repo's owner, its name and the branch, with the unit
# separator between them. Each branch is a repository() of its own in the
# query, p0, p1 and so on, with its owner, name and branch passed as
# variables, so that nothing in them is read as GraphQL. It sets
# github_pulls's line for each, in its lines, adds the line of each that is
# behind to the folder's behind file, by its key in github_pulls's keys,
# and the line of each open pull request's checks to its checks file,
# without merge (GITHUB_CHECKS_READ), reading its wts for the
# worktree's folder, and FORGE_SIGN_IN and FORGE_CALL_WHY when the call
# fails as a whole. The second argument is true for github_pulls's call with
# merge, which asks of each pull request what its merge needs and what its
# checks came to, and of each repo whether it allows squash merging, and its
# default branch.
#   github_ask <a folder for gh's answers> <true|false> <ask>...
github_ask() {
  local scratch=$1 merge=$2 sep=$'\x1f' ask i owner name branch n=0 at=() args=() vars='' body='' code=0 why answer line
  local checks='contexts(first: 100) { nodes { __typename ... on CheckRun { name status conclusion startedAt } ... on StatusContext { context state } } }'
  local fields="nodes { url state mergeable mergeStateStatus baseRefName headRefOid statusCheckRollup { state $checks } } } defaultBranchRef { name }"
  [ "$merge" != true ] ||
    fields='nodes { id url state mergeStateStatus baseRefName headRefOid statusCheckRollup { state } } } squashMergeAllowed defaultBranchRef { name }'
  shift 2
  for ask in "$@"; do
    IFS=$sep read -r i owner name branch <<< "$ask"
    at+=("$i")
    lines[i]="failed ${wts[i]##*/}: its answer could not be read"
    vars="$vars, \$o$n: String!, \$n$n: String!, \$b$n: String!"
    body="$body p$n: repository(owner: \$o$n, name: \$n$n) { pullRequests(headRefName: \$b$n, states: [OPEN, CLOSED, MERGED], first: 1, orderBy: {field: CREATED_AT, direction: DESC}) { $fields }"
    args+=(-f "o$n=$owner" -f "n$n=$name" -f "b$n=$branch")
    n=$((n + 1))
  done
  # gh prints GitHub's answer even when it names an error for some repo, and
  # then exits 1, so the answer is read whatever gh exits with.
  gh api graphql -f "query=query(${vars#, }) {$body }" "${args[@]}" > "$scratch/answer" 2> "$scratch/err" ||
    code=$?
  if answer=$(jq -rn --argjson n "$n" --argjson merge "$merge" "$GITHUB_READ" "$scratch/answer" 2>/dev/null); then
    if [ "$merge" != true ]; then
      jq -rn --argjson n "$n" "$GITHUB_CHECK_DEFS $GITHUB_CHECKS_READ" "$scratch/answer" >> "$scratch/checks" 2>/dev/null ||
        true
    fi
    n=0
    while IFS= read -r line; do
      [ "$n" -lt "${#at[@]}" ] || break
      i=${at[n]}
      case $line in
        'failed '*) lines[i]="failed ${wts[i]##*/}: ${line#failed }" ;;
        'below '*) lines[i]=$(github_landed "${wts[i]}" "$scratch" ${line#below }) ;;
        'behind '*)
          lines[i]="open ${line#behind }"
          printf '%s %s\n' "${keys[i]}" "${line#behind }" >> "$scratch/behind"
          ;;
        *) lines[i]=$line ;;
      esac
      n=$((n + 1))
    done <<< "$answer"
    return 0
  fi
  why=$(sed -n '/[^[:space:]]/{p;q;}' "$scratch/err" 2>/dev/null) || why=''
  [ "$code" != 0 ] || why='its answer could not be read'
  if [ "$code" = 4 ] || grep -qF 'HTTP 401' "$scratch/err" 2>/dev/null; then FORGE_SIGN_IN=1; fi
  [ -n "$FORGE_CALL_WHY" ] || FORGE_CALL_WHY=${why:-gh failed}
  for i in "${at[@]}"; do lines[i]="failed ${wts[i]##*/}: ${why:-gh failed}"; done
}

# A pull request merged into another branch than the default branch, as
# GITHUB_READ says below of it: merged, with its URL, once its work has
# reached the default branch, else below. It has once the commit at its head
# is in the default branch, as GitHub has it once fetched, as when the pull
# request it was merged into has merged there with a merge commit too. So it
# has once it merged in a stack on GitHub that goes into the default branch,
# as GitHub's REST API says of it (github_rest): a stack merges into its
# base alone, from the bottom, and one merged by squash or rebase leaves no
# commit of its head there. And so it has once the pull request below,
# whose branch took it, has taken it into the default branch, however each
# merged, by squash or rebase too (github_below_landed).
#   github_landed <worktree> <a folder for gh's answers> <head commit> <default branch> <URL>
github_landed() {
  local wt=$1 scratch=$2 head=$3 default=$4 url=$5
  git -C "$wt" fetch -q origin "$default" 2>/dev/null || true
  if [ "$head" != - ] && git -C "$wt" merge-base --is-ancestor "$head" "refs/remotes/origin/$default" 2>/dev/null; then
    printf 'merged %s\n' "$url"
  elif github_pull "$url" && github_rest "$scratch/landed" GET "$GITHUB_PULL" &&
    { [ "$(jq -r --arg d "$default" '.merged_at != null and .stack.base.ref == $d' "$scratch/landed" 2>/dev/null)" = true ] ||
      github_below_landed "$wt" "$scratch" "$default"; }; then
    printf 'merged %s\n' "$url"
  else
    printf 'below %s\n' "$url"
  fi
}

# Whether the work of a pull request merged into another branch than the
# default branch has reached the default branch through the pull request
# below it, as a stacked slice's does once the slice below's merges, by
# squash or rebase too, which leave no commit of its head there. It reads
# the pull request from GitHub's REST answer github_landed has in
# <scratch>/landed: its merge_commit_sha, the commit it merged as on the
# branch it went into, its base. Then it asks for the newest pull request of
# that branch, as github_stacks below does, into <scratch>/landed-below, a
# name of its own, since the stack pass reads <scratch>/below. When that one
# has merged, and its head as it merged, fetched from the ref where GitHub
# keeps it (github_head_ref), holds the commit (forge_holds), the work went
# with it: into the default branch, when that one went there, else one
# level down, the same way, with the commit that one merged as,
# FORGE_BELOW_MOST levels at most. It fails when GitHub cannot be asked, and
# when the pull request below is still open, was closed without merging, or
# merged without the commit, as when the one above merged into its branch
# only after it had merged.
#   github_below_landed <worktree> <a folder for gh's answers> <default branch>
github_below_landed() {
  local wt=$1 scratch=$2 default=$3 commit base repo owner level=0 line merged url into next ref
  commit=$(jq -r '.merge_commit_sha // empty | strings' "$scratch/landed" 2>/dev/null) || commit=''
  base=$(jq -r '.base.ref // empty | strings' "$scratch/landed" 2>/dev/null) || base=''
  repo=$GITHUB_PULL_REPO owner=$GITHUB_PULL_OWNER
  while [ "$level" -lt "$FORGE_BELOW_MOST" ]; do
    level=$((level + 1))
    [ -n "$commit" ] && [ "$commit" != - ] && [ -n "$base" ] && [ "$base" != - ] && [ "$base" != "$default" ] ||
      return 1
    github_rest "$scratch/landed-below" GET "$repo/pulls?head=$owner:$base&state=all&per_page=1" || return 1
    line=$(jq -r '.[0] // empty | [(.merged_at // "-"), (.html_url // "-"), (.base.ref // "-"),
        (.merge_commit_sha // "-")] | map(tostring) | join(" ")' "$scratch/landed-below" 2>/dev/null) || line=''
    merged='' url='' into='' next=''
    read -r merged url into next <<< "$line" || true
    [ -n "$merged" ] && [ "$merged" != - ] || return 1
    ref=$(github_head_ref "$url") || return 1
    forge_holds "$wt" "$ref" "$commit" || return 1
    [ "$into" != "$default" ] || return 0
    commit=$next base=$into
  done
  return 1
}

# The version of GitHub's REST API that ocnus asks for: the one that has
# stacked pull requests and the asynchronous merge.
GITHUB_REST_VERSION=2026-03-10

# One call to GitHub's REST API, with `gh api`: the method, the path, as
# repos/<owner>/<repo>/..., and, for a call that takes one, a JSON body, which
# gh sends from stdin. GitHub's answer goes into the file given, whatever it
# is. It fails when GitHub answers with an error, or cannot be reached: with
# the HTTP status in GITHUB_REST_CODE, which gh names, or empty when it names
# none, as when it cannot reach GitHub, and why in GITHUB_REST_WHY, GitHub's
# message when it gives one, else gh's words.
#   github_rest <a file for GitHub's answer> <GET|POST|PUT> <path> [<JSON body>]
GITHUB_REST_CODE='' GITHUB_REST_WHY=''
github_rest() {
  local out=$1 method=$2 path=$3 body=${4:-} err re='\(HTTP ([0-9]{3})\)'
  GITHUB_REST_CODE='' GITHUB_REST_WHY=''
  if [ -n "$body" ]; then
    err=$(printf '%s' "$body" | gh api --method "$method" -H 'Accept: application/vnd.github+json' \
      -H "X-GitHub-Api-Version: $GITHUB_REST_VERSION" "$path" --input - 2>&1 >"$out") && return 0
  else
    err=$(gh api --method "$method" -H 'Accept: application/vnd.github+json' \
      -H "X-GitHub-Api-Version: $GITHUB_REST_VERSION" "$path" 2>&1 >"$out" </dev/null) && return 0
  fi
  if [[ $err =~ $re ]]; then GITHUB_REST_CODE=${BASH_REMATCH[1]}; fi
  GITHUB_REST_WHY=$(jq -r '.message // empty | strings' "$out" 2>/dev/null) || GITHUB_REST_WHY=''
  [ -n "$GITHUB_REST_WHY" ] || GITHUB_REST_WHY=$(printf '%s' "$err" | sed -n '/[^[:space:]]/{s/^gh: //;p;q;}')
  GITHUB_REST_WHY=${GITHUB_REST_WHY//[[:cntrl:]]/ }
  GITHUB_REST_WHY=${GITHUB_REST_WHY:-gh failed}
  return 1
}

# A pull request's URL, https://github.com/<owner>/<repo>/pull/<number>, as
# GitHub's REST API names it: GITHUB_PULL is repos/<owner>/<repo>/pulls/<number>,
# GITHUB_PULL_REPO repos/<owner>/<repo>, GITHUB_PULL_OWNER the owner, and
# GITHUB_PULL_NUMBER the number. FORGE_PULL_REPO is <owner>/<repo>, and
# FORGE_PULL_NUMBER the number (forge_pull). It fails for any other URL.
#   github_pull <URL>
GITHUB_PULL='' GITHUB_PULL_REPO='' GITHUB_PULL_OWNER='' GITHUB_PULL_NUMBER=''
github_pull() {
  local re='^https://github\.com/([^/[:space:]]+)/([^/[:space:]]+)/pull/([0-9]+)$'
  GITHUB_PULL='' GITHUB_PULL_REPO='' GITHUB_PULL_OWNER='' GITHUB_PULL_NUMBER=''
  FORGE_PULL_REPO='' FORGE_PULL_NUMBER=''
  [[ $1 =~ $re ]] || return 1
  GITHUB_PULL_OWNER=${BASH_REMATCH[1]} GITHUB_PULL_NUMBER=${BASH_REMATCH[3]}
  GITHUB_PULL_REPO=repos/${BASH_REMATCH[1]}/${BASH_REMATCH[2]}
  GITHUB_PULL=$GITHUB_PULL_REPO/pulls/$GITHUB_PULL_NUMBER
  FORGE_PULL_REPO=${BASH_REMATCH[1]}/${BASH_REMATCH[2]} FORGE_PULL_NUMBER=$GITHUB_PULL_NUMBER
}

# The commit a pull request merged as, from GitHub's REST API (github_rest),
# for forge_merge_commit: FORGE_MERGE_COMMIT is its merge_commit_sha once it
# has merged, open while it has not, or empty when GitHub gives none.
# GitHub's answer goes into the file given. It fails with why in FORGE_WHY
# when the URL is not one of a pull request on GitHub (github_pull), or when
# GitHub answers with an error or cannot be reached: GitHub's message, or
# gh's words.
#   github_merge_commit <a file for GitHub's answer> <URL>
github_merge_commit() {
  FORGE_MERGE_COMMIT='' FORGE_WHY=''
  if ! github_pull "$2"; then
    FORGE_WHY="$2 is not a pull request on GitHub"
    return 1
  fi
  if ! github_rest "$1" GET "$GITHUB_PULL"; then
    FORGE_WHY=$GITHUB_REST_WHY
    return 1
  fi
  FORGE_MERGE_COMMIT=$(jq -r 'if type != "object" then ""
      elif .merged_at == null then "open"
      elif (.merge_commit_sha | type) == "string" then .merge_commit_sha
      else "" end' "$1" 2>/dev/null) || FORGE_MERGE_COMMIT=''
}

# Take the pull requests that have not merged off a stack on GitHub, with
# its REST API (github_rest): GitHub has no call that takes one alone off.
# Each keeps the branch it goes into, and is linked to the others no more.
# One GitHub cannot take off, as one queued to merge, stays, with those that
# have merged: then GitHub's answer, in the file given, is the stack as it is
# left, with its pull_requests. With none left the stack is gone, and the
# answer is empty. It fails as github_rest does, with the status in
# GITHUB_REST_CODE and why in GITHUB_REST_WHY: 404 for a stack GitHub does not
# have, 409 while another request changes it, 422 when it can take none off.
#   github_unstack <a file for GitHub's answer> <repos/<owner>/<repo>> <the stack's number>
github_unstack() { github_rest "$1" POST "$2/stacks/$3/unstack"; }

# The ref GitHub keeps the head of a pull request at, refs/pull/<number>/head,
# which a fetch from the repo's origin takes (forge_head_ref). It fails for a
# URL that is not one of a pull request on GitHub (github_pull).
#   github_head_ref <URL>
github_head_ref() {
  github_pull "$1" || return 1
  printf 'refs/pull/%s/head\n' "$GITHUB_PULL_NUMBER"
}

# Stacks on GitHub, with its REST API (github_rest), for forge_stacks, which
# says what each way sets. of reads the pull request, and below the newest
# of the branch given in its repo, by its owner, with state=all and
# per_page=1. add posts the pull request to stacks/<number>/add, the stack
# of the one below, or the one below and the pull request, in that order, to
# stacks, which makes a new stack of the two. unstack takes the stack apart
# (github_unstack). Each fails with why in FORGE_STACK_WHY: that the URL is
# not one of a pull request on GitHub (github_pull), or GitHub's message, or
# gh's words, as github_rest has them. add sets FORGE_STACK_REFUSED to 1 when
# GitHub answers 404 or 422, as where stacks are not turned on for the repo.
#   github_stacks of|below|add|unstack <a file for GitHub's answer> <URL> [...]
github_stacks() {
  local way=${1:-} file=${2:-} url=${3:-} path='' body=''
  FORGE_STACK_WHY=''
  case $way in
    of) FORGE_STACK='' FORGE_BASE='' ;;
    below) FORGE_BELOW='' ;;
    add) FORGE_STACK='' FORGE_STACK_REFUSED=0 ;;
    unstack) FORGE_STACK_KEPT='' ;;
    *)
      FORGE_STACK_WHY="github_stacks takes of, below, add or unstack, not '$way'"
      return 1
      ;;
  esac
  if ! github_pull "$url"; then
    FORGE_STACK_WHY="$url is not a pull request on GitHub"
    return 1
  fi
  case $way in
    of)
      if ! github_rest "$file" GET "$GITHUB_PULL"; then
        FORGE_STACK_WHY=$GITHUB_REST_WHY
        return 1
      fi
      FORGE_STACK=$(jq -r '.stack.number // empty' "$file" 2>/dev/null) || FORGE_STACK=''
      FORGE_BASE=$(jq -r '.base.ref // empty | strings' "$file" 2>/dev/null) || FORGE_BASE=''
      ;;
    below)
      if ! github_rest "$file" GET "$GITHUB_PULL_REPO/pulls?head=$GITHUB_PULL_OWNER:${4:-}&state=all&per_page=1"; then
        FORGE_STACK_WHY=$GITHUB_REST_WHY
        return 1
      fi
      FORGE_BELOW=$(jq -r '.[0] // empty
          | [.number, .html_url, .state, (.merged_at // "-"), .base.ref, (.stack.number // "-")]
          | map(tostring) | join(" ")' "$file" 2>/dev/null) || FORGE_BELOW=''
      ;;
    add)
      if [ "${5:-}" != - ]; then
        path=$GITHUB_PULL_REPO/stacks/${5:-}/add body="{\"pull_requests\":[$GITHUB_PULL_NUMBER]}"
      else
        path=$GITHUB_PULL_REPO/stacks body="{\"pull_requests\":[${4:-},$GITHUB_PULL_NUMBER]}"
      fi
      if ! github_rest "$file" POST "$path" "$body"; then
        FORGE_STACK_WHY=$GITHUB_REST_WHY
        case $GITHUB_REST_CODE in 404 | 422) FORGE_STACK_REFUSED=1 ;; esac
        return 1
      fi
      FORGE_STACK=$(jq -r '.number // empty' "$file" 2>/dev/null) || FORGE_STACK=''
      [ -n "$FORGE_STACK" ] || FORGE_STACK=${5:-}
      ;;
    unstack)
      if ! github_unstack "$file" "$GITHUB_PULL_REPO" "${4:-}"; then
        FORGE_STACK_WHY=$GITHUB_REST_WHY
        return 1
      fi
      FORGE_STACK_KEPT=$(jq -r '.pull_requests[]?.html_url // empty | strings' "$file" 2>/dev/null) || FORGE_STACK_KEPT=''
      ;;
  esac
}

# Merge one pull request, as GitHub's merge button does (forge_merge): by
# the method given, squash, the one way ocnus merges, which GitHub names in
# upper case, and only while the commit at its head is still the one given,
# so that a push since github_pulls asked is not merged unseen. One in a
# stack on GitHub, with stacked, is merged by its URL with GitHub's
# asynchronous merge (github_merge_async), which GitHub asks for to merge a
# stacked pull request. Any other is merged by its id with one GraphQL
# mutation: the id, the method and the commit are passed as variables, so
# that nothing in them is read as GraphQL. It succeeds only when GitHub
# answers that the pull request has merged. Else it fails, with why in
# FORGE_MERGE_WHY: GitHub's own words when it refuses, as for a required
# check that has not passed, or gh's when the call fails. GitHub is asked for
# the merge as it stands and no more: nothing is forced past what protects
# the branch, and no auto-merge is turned on.
#   github_merge <a folder for gh's answers> <the pull request's id> <its URL> squash <head commit> [stacked]
github_merge() {
  local scratch=$1 id=$2 url=$3 method oid=$5 state why
  FORGE_MERGE_WHY=''
  method=$(printf '%s' "$4" | tr '[:lower:]' '[:upper:]')
  if [ "${6:-}" = stacked ]; then
    github_merge_async "$scratch" "$url" "$method" "$oid" || return 1
    return 0
  fi
  # gh prints GitHub's answer even when it refuses, and then exits 1, so the
  # answer is read whatever gh exits with.
  gh api graphql \
    -f 'query=mutation($id: ID!, $method: PullRequestMergeMethod!, $oid: GitObjectID!) { mergePullRequest(input: {pullRequestId: $id, mergeMethod: $method, expectedHeadOid: $oid}) { pullRequest { url state } } }' \
    -f "id=$id" -f "method=$method" -f "oid=$oid" > "$scratch/merged" 2> "$scratch/err" || true
  state=$(jq -r '.data.mergePullRequest.pullRequest.state // empty' "$scratch/merged" 2>/dev/null) || state=''
  [ "$state" != MERGED ] || return 0
  why=$(jq -r '[.errors[]?.message | strings] | first // empty' "$scratch/merged" 2>/dev/null) || why=''
  [ -n "$why" ] || why=$(sed -n '/[^[:space:]]/{p;q;}' "$scratch/err" 2>/dev/null) || why=''
  [ -z "$state" ] ||
    why="GitHub took the merge, but the pull request is still $state, as in a repo that merges through a queue"
  why=${why//[[:cntrl:]]/ }
  FORGE_MERGE_WHY=${why:-gh failed}
  return 1
}

# Merge one pull request in a stack on GitHub, with GitHub's asynchronous
# merge, which GitHub asks for to merge a stacked pull request: every open
# pull request below it in the stack merges with it, from the bottom. It asks
# for the merge only while the commit at its head is still the one given, by
# the method given, and with merge_action default, so that the repo's merge
# queue takes it where the default branch has one, as GitHub's merge button
# does. GitHub takes it at once, with a uuid, or with the uuid of one under
# way already, and merges in the background: what came of it is asked once
# a second, GITHUB_ASYNC_WAIT times at most, until it is no longer pending.
# It succeeds only once GitHub says merged. Else it fails, with why in
# FORGE_MERGE_WHY, as github_merge's GraphQL merge does: GitHub's own words
# when it refuses the merge or it failed, and for one that went into the
# merge queue, or was still under way after the wait, that it has not merged
# yet. github_merge, with stacked, merges by it.
#   github_merge_async <a folder for gh's answers> <the pull request's URL> SQUASH <head commit>
GITHUB_ASYNC_WAIT=120
github_merge_async() {
  local scratch=$1 url=$2 method body path status uuid n=0
  FORGE_MERGE_WHY=''
  if ! github_pull "$url"; then
    FORGE_MERGE_WHY="$url is not a pull request of GitHub's"
    return 1
  fi
  path=$GITHUB_PULL/merge-async
  method=$(printf '%s' "$3" | tr '[:upper:]' '[:lower:]')
  body=$(jq -cn --arg sha "$4" --arg m "$method" '{sha: $sha, merge_method: $m, merge_action: "default"}')
  # 409: a merge of it is under way already, and GitHub gives its uuid.
  if ! github_rest "$scratch/merged" PUT "$path" "$body" && [ "$GITHUB_REST_CODE" != 409 ]; then
    FORGE_MERGE_WHY=$GITHUB_REST_WHY
    return 1
  fi
  status=$(jq -r '.status // empty | strings' "$scratch/merged" 2>/dev/null) || status=''
  uuid=$(jq -r '.details.uuid // empty | strings' "$scratch/merged" 2>/dev/null) || uuid=''
  [ "$GITHUB_REST_CODE" != 409 ] || status=pending
  while [ "$status" = pending ]; do
    if [ -z "$uuid" ]; then
      FORGE_MERGE_WHY="GitHub took the merge, but gave no uuid to ask what came of it, so look on GitHub whether it merged"
      return 1
    fi
    if [ "$n" -ge "$GITHUB_ASYNC_WAIT" ]; then
      FORGE_MERGE_WHY="GitHub took the merge, but it was still under way after $GITHUB_ASYNC_WAIT seconds, so look on GitHub whether it merged"
      return 1
    fi
    sleep 1 || { FORGE_MERGE_WHY="stopped while waiting for GitHub's merge, so look on GitHub whether it merged"; return 1; }
    n=$((n + 1))
    if ! github_rest "$scratch/merged" GET "$path/$uuid"; then
      FORGE_MERGE_WHY="GitHub took the merge, but could not be asked what came of it ($GITHUB_REST_WHY), so look on GitHub whether it merged"
      return 1
    fi
    status=$(jq -r '.status // empty | strings' "$scratch/merged" 2>/dev/null) || status=''
  done
  case $status in
    merged) return 0 ;;
    enqueued) FORGE_MERGE_WHY="GitHub took the merge, but put the pull request in the merge queue, so it has not merged yet" ;;
    failed)
      FORGE_MERGE_WHY=$(jq -r '.details.message // empty | strings' "$scratch/merged" 2>/dev/null) || FORGE_MERGE_WHY=''
      FORGE_MERGE_WHY=${FORGE_MERGE_WHY:-GitHub says the merge failed}
      ;;
    *) FORGE_MERGE_WHY="GitHub's answer could not be read, so look on GitHub whether it merged" ;;
  esac
  FORGE_MERGE_WHY=${FORGE_MERGE_WHY//[[:cntrl:]]/ }
  return 1
}

# Bring a pull request up to date with its base branch, as GitHub's Update
# branch button does (forge_update): with its REST API (github_rest), PUT
# pulls/<number>/update-branch, which has GitHub merge the base branch into
# the pull request's branch, only while the commit at its head is still the
# one given, as expected_head_sha. GitHub takes it at once, with 202, and
# makes the merge a moment later. It fails with why in FORGE_WHY: GitHub's
# message, or gh's words. FORGE_UPDATE_REFUSED is 1 when GitHub refused it,
# with 422, as for a head that has moved, a conflict or a branch with
# nothing to take, or 403, as for a token that may not push to the branch,
# and 0 when it failed otherwise, as when GitHub could not be reached.
#   github_update <the pull request's URL> <head commit>
github_update() {
  local out body rc=0
  FORGE_WHY='' FORGE_UPDATE_REFUSED=0
  if ! github_pull "$1"; then
    FORGE_WHY="$1 is not a pull request on GitHub"
    return 1
  fi
  out=$(mktemp) || { FORGE_WHY='could not make a file for what GitHub says'; return 1; }
  body=$(jq -cn --arg sha "$2" '{expected_head_sha: $sha}')
  github_rest "$out" PUT "$GITHUB_PULL/update-branch" "$body" || rc=1
  rm -f "$out"
  [ "$rc" = 1 ] || return 0
  FORGE_WHY=$GITHUB_REST_WHY
  case $GITHUB_REST_CODE in 403 | 422) FORGE_UPDATE_REFUSED=1 ;; esac
  return 1
}

# Move a pull request into another base branch, as `gh pr edit --base` does
# (forge_retarget): the stack pass moves a stacked slice's into its default
# branch once the slice below has merged (stack.sh). It fails with gh's words
# in FORGE_RETARGET_WHY.
#   github_retarget <the pull request's URL> <the base branch>
github_retarget() {
  local out
  FORGE_RETARGET_WHY=''
  out=$(gh pr edit "$1" --base "$2" 2>&1 >/dev/null) && return 0
  out=$(printf '%s' "$out" | sed -n '/[^[:space:]]/{p;q;}')
  FORGE_RETARGET_WHY=${out:-gh failed}
  return 1
}

# Run gh with the arguments given, with nothing on its stdin: what it prints
# goes into GITHUB_OUT, but with --print first it goes straight to stdout.
# When gh fails, FORGE_WHY is the first line it said that is not blank,
# without gh's own "gh: " before it, or gh failed when it said nothing.
#   github_gh [--print] <gh's arguments>...
GITHUB_OUT=''
github_gh() {
  local err print=0
  GITHUB_OUT='' FORGE_WHY=''
  if [ "${1:-}" = --print ]; then print=1; shift; fi
  err=$(mktemp) || { FORGE_WHY='could not make a file for what gh says'; return 1; }
  if [ "$print" = 1 ]; then
    if gh "$@" 2>"$err" </dev/null; then rm -f "$err"; return 0; fi
  elif GITHUB_OUT=$(gh "$@" 2>"$err" </dev/null); then
    rm -f "$err"
    return 0
  fi
  FORGE_WHY=$(sed -n '/[^[:space:]]/{s/^[[:space:]]*//;s/^gh: //;p;q;}' "$err" 2>/dev/null) || FORGE_WHY=''
  rm -f "$err"
  FORGE_WHY=${FORGE_WHY//[[:cntrl:]]/ }
  FORGE_WHY=${FORGE_WHY:-gh failed}
  return 1
}

# Whether gh is signed in, by `gh auth status`, which fails when it is not, as
# when no account is signed in or the token GitHub had for one is no longer
# good (forge_auth). FORGE_WHY is the first line it said that is a sentence,
# such as "You are not logged into any GitHub hosts", not a host's name alone,
# else its first line that is not blank. The worktrees forge_auth gives are
# not read: gh signs in to GitHub, whatever repo it is asked about.
#   github_auth [<worktree>...]
github_auth() {
  local out
  FORGE_WHY=''
  out=$(gh auth status 2>&1 </dev/null) && return 0
  FORGE_WHY=$(sed -n '/[^[:space:]][[:space:]][^[:space:]]/{s/^[[:space:]]*//;s/^X //;p;q;}' <<< "$out")
  [ -n "$FORGE_WHY" ] || FORGE_WHY=$(sed -n '/[^[:space:]]/{s/^[[:space:]]*//;p;q;}' <<< "$out")
  FORGE_WHY=${FORGE_WHY//[[:cntrl:]]/ }
  FORGE_WHY=${FORGE_WHY:-gh is not signed in}
  return 1
}

# The default branch of a worktree's repo on GitHub, by `gh repo view` of the
# repo its origin names (github_repo), for forge_default.
#   github_default <worktree>
github_default() {
  FORGE_DEFAULT=''
  github_repo "$1" || return 1
  github_gh repo view "$FORGE_REPO" --json defaultBranchRef --jq .defaultBranchRef.name || return 1
  FORGE_DEFAULT=$GITHUB_OUT
  [ -n "$FORGE_DEFAULT" ] || { FORGE_WHY="GitHub gave no default branch for $FORGE_REPO"; return 1; }
}

# The newest pull request from a branch of a worktree's repo on GitHub, by
# `gh pr list`, which lists the newest first: in any state, or with open only
# an open one (forge_newest).
#   github_newest <worktree> <branch> [open]
github_newest() {
  local state=all
  FORGE_URL=''
  [ "${3:-}" != open ] || state=open
  github_repo "$1" || return 1
  github_gh pr list --repo "$FORGE_REPO" --head "$2" --state "$state" --limit 1 --json url --jq '.[0].url // empty' ||
    return 1
  FORGE_URL=$GITHUB_OUT
}

# Open a pull request on GitHub, or update the one open on the branch, for
# forge_open: `gh pr edit` gives the open one the title and the description,
# and the base only when it differs from the base `gh pr view` gives, since
# GitHub refuses any change of base on a pull request in a stack, even to the
# base it has, and else `gh pr create` opens one, which is never a draft
# without --draft. gh prints the new one's URL last.
#   github_open <worktree> <base> <head> <title> <a file with the description>
github_open() {
  local base=$2 head=$3 title=$4 body=$5 url line now
  local -a move=()
  github_newest "$1" "$head" open || return 1
  url=$FORGE_URL FORGE_URL=''
  if [ -n "$url" ]; then
    github_gh pr view "$url" --json baseRefName || return 1
    now=$(jq -r '.baseRefName // empty' <<< "$GITHUB_OUT" 2>/dev/null) || now=''
    [ -n "$now" ] || { FORGE_WHY="GitHub gave no base for $url"; return 1; }
    [ "$now" = "$base" ] || move=(--base "$base")
    github_gh pr edit "$url" --title "$title" --body-file "$body" ${move[@]+"${move[@]}"} || return 1
    FORGE_URL=$url
    return 0
  fi
  github_gh pr create --repo "$FORGE_REPO" --base "$base" --head "$head" --title "$title" --body-file "$body" ||
    return 1
  while IFS= read -r line; do
    if github_pull "$line"; then FORGE_URL=$line; fi
  done <<< "$GITHUB_OUT"
  [ -n "$FORGE_URL" ] || { FORGE_WHY="gh opened a pull request on $head, but gave no link to it"; return 1; }
}

# One pull request by `gh pr view`, in forge_view's shape: its state in lower
# case, conflict for one GitHub says is CONFLICTING, and the oid of each of
# its commits.
#   github_view <URL>
github_view() {
  local line
  FORGE_WHY=''
  github_pull "$1" || { FORGE_WHY="$1 is not a pull request on GitHub"; return 1; }
  github_gh pr view "$1" --json url,title,body,baseRefName,headRefName,state,mergeable,commits || return 1
  line=$(jq -c '{url, title, body, base: .baseRefName, head: .headRefName,
      state: (.state | ascii_downcase), conflict: (.mergeable == "CONFLICTING"),
      commits: [.commits[]?.oid]}' <<< "$GITHUB_OUT" 2>/dev/null) || line=''
  [ -n "$line" ] || { FORGE_WHY="GitHub's answer for $1 could not be read"; return 1; }
  printf '%s\n' "$line"
}

# A pull request's diff, by `gh pr diff` (forge_diff).
#   github_diff <URL>
github_diff() {
  FORGE_WHY=''
  github_pull "$1" || { FORGE_WHY="$1 is not a pull request on GitHub"; return 1; }
  github_gh --print pr diff "$1"
}

# The question github_checks asks of one pull request: its URL, the commit
# at its head, and each check on that commit, with its link and what GitHub
# says of it.
GITHUB_CHECKS_QUERY='query($o: String!, $n: String!, $p: Int!) { repository(owner: $o, name: $n) { pullRequest(number: $p) { url headRefOid statusCheckRollup { contexts(first: 100) { nodes { __typename ... on CheckRun { name status conclusion startedAt detailsUrl title summary } ... on StatusContext { context state targetUrl description } } } } } } }'

# The checks on a pull request's newest commit, in forge_checks's shape, by
# `gh api graphql`: the newest check of each name (newest_checks), sorted by
# name, with its state (check_state) and its link. A check run of a GitHub
# Actions job that failed, whose link is its job's page,
# /actions/runs/<run>/job/<job>, gets the last FORGE_LOG_LINES lines of the
# log of its steps that failed, by `gh run view --job <job> --log-failed`,
# or why gh could not give it. Any other that failed, as a check of another
# app's, gets what GitHub says of it: a check run's title and summary, or a
# status's description.
#   github_checks <URL>
github_checks() {
  local url=$1 line ids i id log
  FORGE_WHY=''
  github_pull "$url" || { FORGE_WHY="$url is not a pull request on GitHub"; return 1; }
  github_gh api graphql -f "query=$GITHUB_CHECKS_QUERY" -f "o=$GITHUB_PULL_OWNER" -f "n=${FORGE_PULL_REPO#*/}" \
    -F "p=$GITHUB_PULL_NUMBER" || return 1
  line=$(jq -c "$GITHUB_CHECK_DEFS"'
      .data.repository.pullRequest | select(type == "object")
      | {url, head: (.headRefOid // ""),
         checks: [(.statusCheckRollup // {}).contexts.nodes // [] | newest_checks | sort_by(check_name)[]
           | check_state as $state
           | {name: check_name, state: $state,
              link: ((if .__typename == "StatusContext" then .targetUrl else .detailsUrl end) // "" | tostring),
              log: (if $state != "failed" then ""
                elif .__typename == "StatusContext" then .description // ""
                else [.title, .summary] | map(strings | select(length > 0)) | join("\n") end),
              job: (if $state == "failed" and .__typename == "CheckRun"
                then [.detailsUrl // "" | strings | capture("/actions/runs/[0-9]+/job/(?<j>[0-9]+)") | .j] | first // ""
                else "" end)}]}' <<< "$GITHUB_OUT" 2>/dev/null) || line=''
  [ -n "$line" ] || { FORGE_WHY="GitHub's answer for $url could not be read"; return 1; }
  ids=$(jq -r '.checks | to_entries[] | select(.value.job != "") | "\(.key) \(.value.job)"' <<< "$line")
  while read -r i id; do
    [ -n "$id" ] || continue
    if github_gh run view --job "$id" --log-failed -R "$FORGE_PULL_REPO"; then
      log=$(printf '%s\n' "$GITHUB_OUT" | tail -n "$FORGE_LOG_LINES")
    else
      log="gh could not give its log: $FORGE_WHY"
    fi
    line=$(jq -c --argjson i "$i" --arg log "$log" '.checks[$i].log = $log' <<< "$line")
  done <<< "$ids"
  jq -c '.checks |= map(del(.job))' <<< "$line"
}

# Close a pull request without merging it, by `gh pr close`, never with
# --delete-branch, so that its branch is kept (forge_close).
#   github_close <URL>
github_close() {
  FORGE_WHY=''
  github_pull "$1" || { FORGE_WHY="$1 is not a pull request on GitHub"; return 1; }
  github_gh pr close "$1"
}
