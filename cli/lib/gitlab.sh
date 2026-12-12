# Asking GitLab about the merge requests of the cards that wait on their
# merge, and opening, reading, closing and merging them. Sourced by
# cli/ocnus.
#
# This is GitLab's back end of the forge layer (forge.sh), for an install
# whose "forge" is gitlab: each forge_<op> there calls gitlab_<op> here,
# which sets the operation's FORGE_* results, in ocnus's words, as forge.sh's
# contract for it says, as github.sh does for GitHub. A merge request is
# what ocnus calls a pull request on GitHub.
#
# A repo's GitLab is the host in its origin: gitlab.com, or a GitLab of your
# own, self-managed, at a host of its own (gitlab_repo). A link to a merge
# request names its host too (gitlab_pull). Each call goes to the host of the
# repo or the link it is about, with --hostname, whatever folder ocnus runs
# in, and the watch asks each host in calls of its own (gitlab_pulls).
# Nothing else about GitLab belongs to gitlab.com: only the words that say
# how to sign glab in, which need no --hostname there (gitlab_login), and its
# version, which is never asked, since gitlab.com runs GitLab's newest
# release. Another host older than GITLAB_MIN_VERSION lacks fields ocnus
# asks for, so ocnus names its version and the one it needs (gitlab_old).
#
# It asks with glab, GitLab's command line tool, signed in to each host with
# `glab auth login`, as github.sh asks with gh: ocnus keeps no token of its
# own. glab keeps a sign-in for each host, so one host can be signed out
# while another is signed in, and only the first host's lines fail. Every
# question is `glab api graphql`, whose -f fields are GraphQL variables, so
# that nothing in a path, a branch, a title or a description is read as
# GraphQL, but for the sign-in and the version (gitlab_auth), a merge
# request's diff (gitlab_diff) and the commit it merged as, which GraphQL
# does not give (gitlab_merge_commit), as the walk down to the merge request
# below a stacked one asks too (gitlab_below_landed). glab prints GitLab's answer even when
# it names an error, and then exits 1, so each answer is read whatever glab
# exits with. With no token, glab asks GitLab signed out, which answers null
# for a project glab cannot see, with no error, so the reader names it
# itself (GITLAB_READ). A token GitLab refuses gets HTTP 401, which glab
# says as "Invalid token" for a GraphQL call and "401 Unauthorized (HTTP
# 401)" for any other (gitlab_signed_out).
#
# ocnus's watch on the merges (merges.sh) asks about the merge requests of
# every card that waits on its merge in one GraphQL call a pass for each
# host, of up to GITLAB_BATCH projects, rather than once for each worktree
# (gitlab_pulls):
# for each worktree, its project, from its origin (gitlab_repo), and its
# branch, that branch's newest merge request, and the project's default
# branch. Its answer is read by these rules (GITLAB_READ): only the newest
# merge request counts; a closed one is closed, whatever else GitLab says of
# it; a merged one is merged when it went into the project's default branch,
# and below, as a stacked slice's into the slice below's branch, until its
# work has reached the default branch, as when the commit at its head is
# there, or the merge request below has taken it there, by squash or after a
# rebase too (gitlab_landed); an open one
# that GitLab says conflicts is conflict; an open one is ready to merge,
# ready, when GitLab says it can be merged, CAN_BE_MERGED, and its head
# pipeline passed or it has none, which leaves approvals out, as GitHub's
# ready does; and any other open one is open, as one locked while GitLab
# merges it is. An open one into the default branch that GitLab blocks until
# it is rebased, its detailedMergeStatus NEED_REBASE, as only in a project
# that merges by fast-forward or semi-linear history, is open too, and the
# watch has GitLab rebase it (gitlab_update, by forge_update in behind.sh).
# The same call asks for each merge request's head pipeline and the names of
# its jobs that failed, and notes what it came to in a file of their own,
# checks (GITLAB_CHECKS_READ), from which the watch wakes the card's agent
# for a pipeline that failed (merges.sh).
#
# The `ocnus pr` commands (pr.sh) ask with the same GraphQL: whether glab is
# signed in to each host, by `glab api user`, and whether each host but
# gitlab.com is new enough, by `glab api version` (gitlab_auth), a
# project's default branch (gitlab_default), a branch's newest merge request
# (gitlab_newest), one
# merge request (gitlab_view), and its diff, by `glab mr diff --raw`
# (gitlab_diff), and the jobs of its head pipeline, with the log of each
# that failed, its trace, by REST (gitlab_checks). They open one with the mergeRequestCreate mutation, or
# update the one open on the branch with mergeRequestUpdate (gitlab_open),
# and close one with mergeRequestUpdate, which deletes no branch
# (gitlab_close).
#
# `task answer` merges a card's merge requests here, when the human answers
# its merge with merge (asks.sh), and so does ocnus's watch, in a space with
# auto merge on (automerge.sh). One call a host, of the watch's shape, asks
# what the merge of each needs (gitlab_pulls with merge): whether GitLab
# would merge it as it stands, its detailedMergeStatus, the commit at its
# head, its head pipeline, and whether its project allows squash merging:
# not where the project's squashReadOnly is true and the merge request's
# squashOnMerge false, as for "Do not allow". Then the mergeRequestAccept
# mutation merges each (gitlab_merge), only at that commit, by squash, with
# the project's own merge method deciding whether a merge commit comes
# beside the squash commit, and waits for GitLab to say it merged, as GitLab
# from 16.5 merges in the background. GitLab would pass over the squash
# silently in a project that does not allow it, which is why it is asked
# first.
# It never passes a strategy, so it starts no merge train and turns on no
# auto-merge.
#
# A stacked slice's merge request goes into the slice below's branch, as
# sdlc-pr opens it, and once the slice below's merge is recorded, the stack
# pass (stack.sh) rebases its branch onto the default branch and moves it
# there with mergeRequestUpdate (gitlab_retarget), unless GitLab has moved
# it there already. GitLab makes no stacks of merge requests that ocnus can
# link, so none is ever put in one (gitlab_stacks, and FORGE_STACKS in
# forge.sh).
# ocnus's watch has GitLab rebase a merge request it blocks until rebased,
# by REST, PUT projects/<path>/merge_requests/<iid>/rebase, as GitLab's
# Rebase button does (gitlab_update).
# Nothing else changes anything on GitLab.
#
# `task replay` asks for the commit that merged a miss's merge request, by
# REST, as GitLab's GraphQL gives no squash commit (gitlab_merge_commit).

# gitlab.com, the GitLab that a plain `glab auth login` signs glab in to,
# and the one whose version is never asked, as it runs GitLab's newest
# release.
GITLAB_COM=gitlab.com

# The oldest GitLab ocnus works with, as <major>.<minor>: the newest
# "Introduced in" among the GraphQL fields, arguments, enum values and
# mutations that gitlab.sh sends. It is MergeRequest.detailedMergeStatus's,
# for `task answer`'s merge and the watch's call, which came in 15.3 as an
# Alpha field and was marked stable in 15.6. Each of the others is in
# GitLab 15.0 already: mergeRequests(sourceBranches, state, sort:
# CREATED_DESC), mergeStatusEnum, conflicts, diffHeadSha, targetBranch,
# headPipeline { status }, repository { rootRef }, mergeRequest(iid),
# commits, squashOnMerge, Project.squashReadOnly, mergeError,
# mergeRequestCreate,
# mergeRequestUpdate(state: CLOSED, targetBranch) and
# mergeRequestAccept(sha, squash). Pipeline.jobs(statuses, first) and the
# CiJob fields id, name, status and webPath, which LAB-550 added for the
# checks of a merge request, were not read at those tags. Read from
# GitLab's GraphQL API reference, doc/api/graphql/reference/index.md in
# gitlab-org/gitlab, at the tags v15.0.0-ee, v15.2.0-ee, v15.3.0-ee and
# v15.6.0-ee (LAB-427). LAB-378 put it near 15.6, from REST's
# detailed_merge_status. The REST fields `task replay` reads of a merge
# request, state, merge_commit_sha and squash_commit_sha, are in GitLab 13.0
# already, as its REST API reference, doc/api/merge_requests.md, has them at
# v13.0.0-ee (LAB-430).
GITLAB_MIN_VERSION=15.6

# The most worktrees one call asks about. GitLab caps a query's complexity
# at 250 for a signed-in user, and one project's part cost 16, plus 3 for
# the query, so 15 fit (LAB-378's Notes, N5). The names of the head
# pipeline's jobs that failed, which LAB-550 added, cost a few more each,
# not measured, so 10 are asked about, with room to spare. More are asked
# about in calls of this many.
GITLAB_BATCH=10

# Whether glab is on the PATH (forge_cli).
#   gitlab_cli
gitlab_cli() { command -v glab >/dev/null 2>&1; }

# A worktree's project on GitLab, from the URL of its origin as git keeps
# it, before any url.<base>.insteadOf rewrites it, on gitlab.com or on a
# GitLab of your own: https://<host>[:<port>]/<path>, or http:// for a GitLab
# served over plain http, git@<host>:<path> or
# ssh://git@<host>[:<port>]/<path>, each with or without .git, where the path
# is the project's full path, which may hold subgroups, as group/sub/project.
# It sets GITLAB_PATH and FORGE_REPO to the path (forge_repo), and
# GITLAB_REPO_HOST to the host, in lower case, with the port of an https or
# http origin, which is where GitLab's API is, but without an SSH origin's,
# which is the port of GitLab's SSH alone. It fails with why in GITLAB_WHY and
# FORGE_WHY: the worktree has no origin, or its origin is not on GitLab, as
# one on github.com.
#   gitlab_repo <worktree>
GITLAB_PATH='' GITLAB_REPO_HOST='' GITLAB_WHY=''
gitlab_repo() {
  local url
  GITLAB_PATH='' GITLAB_REPO_HOST='' GITLAB_WHY='' FORGE_REPO='' FORGE_WHY=''
  url=$(git -C "$1" config --get remote.origin.url 2>/dev/null) || url=''
  if [ -z "$url" ]; then
    GITLAB_WHY='it has no origin, so GitLab cannot be asked about it'
    FORGE_WHY=$GITLAB_WHY
    return 1
  fi
  if gitlab_origin "$url"; then
    GITLAB_PATH=$GITLAB_ORIGIN_PATH GITLAB_REPO_HOST=$GITLAB_ORIGIN_HOST FORGE_REPO=$GITLAB_ORIGIN_PATH
    return 0
  fi
  GITLAB_WHY="its origin, $url, is not on GitLab"
  FORGE_WHY=$GITLAB_WHY
  return 1
}

# The host and the project's full path in an origin's URL, as gitlab_repo
# takes it, in GITLAB_ORIGIN_HOST and GITLAB_ORIGIN_PATH, or fail for a URL
# of another form, or on github.com, which is GitHub's, not a GitLab.
#   gitlab_origin <URL>
GITLAB_ORIGIN_HOST='' GITLAB_ORIGIN_PATH=''
gitlab_origin() {
  local web='^https?://([^/@[:space:]]+)/([^[:space:]]+)$' ssh='^ssh://git@([^/@[:space:]]+)/([^[:space:]]+)$'
  local scp='^git@([^/:@[:space:]]+):([^[:space:]]+)$' where path
  GITLAB_ORIGIN_HOST='' GITLAB_ORIGIN_PATH=''
  if [[ $1 =~ $web ]]; then
    where=${BASH_REMATCH[1]} path=${BASH_REMATCH[2]}
  elif [[ $1 =~ $ssh ]]; then
    where=${BASH_REMATCH[1]} path=${BASH_REMATCH[2]}
    # The port of GitLab's SSH, which is not where its API is, goes once it
    # is checked.
    gitlab_host_at "$where" || return 1
    where=${where%%:*}
  elif [[ $1 =~ $scp ]]; then
    where=${BASH_REMATCH[1]} path=${BASH_REMATCH[2]}
  else
    return 1
  fi
  gitlab_host_at "$where" || return 1
  [ "$GITLAB_AT" != github.com ] || return 1
  path=${path%/}
  path=${path%.git}
  gitlab_path_ok "$path" || return 1
  GITLAB_ORIGIN_HOST=$GITLAB_AT GITLAB_ORIGIN_PATH=$path
}

# Whether the text is a host, with or without a port after a colon, as
# gitlab.example.com or gitlab.example.com:8443: names of letters, digits
# and -, none starting or ending with -, with a dot between each, and a port
# of digits alone. GITLAB_AT is it in lower case, since a host's name is the
# same in any case, so that two origins on one host are asked in one call.
# Each character is spelled out, as a range takes others in some locales.
#   gitlab_host_at <host>[:<port>]
GITLAB_AT=''
gitlab_host_at() {
  local host=${1%%:*} port=''
  GITLAB_AT=''
  [ "$host" = "$1" ] || port=${1#*:}
  case $host in
    '' | .* | *. | *..* | -* | *- | *.-* | *-.*) return 1 ;;
    *[!abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.-]*) return 1 ;;
  esac
  if [ "$host" != "$1" ]; then
    case $port in '' | *[!0123456789]*) return 1 ;; esac
  fi
  GITLAB_AT=$(printf '%s' "$host" | tr ABCDEFGHIJKLMNOPQRSTUVWXYZ abcdefghijklmnopqrstuvwxyz)${port:+:$port}
}

# The words that name the GitLab at a host: GitLab for gitlab.com, and
# GitLab at <host> for any other, so that what ocnus says on gitlab.com
# reads as it always has.
#   gitlab_at <host>
gitlab_at() {
  if [ "$1" = "$GITLAB_COM" ]; then printf GitLab; else printf 'GitLab at %s' "$1"; fi
}

# The command that signs glab in to a host: glab auth login for gitlab.com,
# whose host glab takes when none is given, and glab auth login --hostname
# <host> for any other.
#   gitlab_login <host>
gitlab_login() {
  if [ "$1" = "$GITLAB_COM" ]; then printf 'glab auth login'; else printf 'glab auth login --hostname %s' "$1"; fi
}

# Whether the text is a project's full path on GitLab: two or more names
# with a slash between each, none empty or -, which GitLab keeps for its own
# pages, as /-/merge_requests/.
#   gitlab_path_ok <path>
gitlab_path_ok() {
  local re='^[^/[:space:]]+(/[^/[:space:]]+)+$'
  case /$1/ in
    *//* | */-/* | */./* | */../*) return 1 ;;
  esac
  [[ $1 =~ $re ]]
}

# Whether what glab said, in the file given, is GitLab refusing its sign-in:
# HTTP 401, which glab says as "Invalid token" for a GraphQL call and as
# "401 Unauthorized (HTTP 401)" for any other, or glab itself asking to be
# signed in again, as when its token has gone from the keyring.
#   gitlab_signed_out <a file of what glab said>
gitlab_signed_out() {
  grep -qE 'HTTP 401|401 Unauthorized|Invalid token|glab auth login' "$1" 2>/dev/null
}

# The first line glab said that is not blank, in the file given, without
# glab's own "glab: " before it, or glab failed when it said nothing.
#   gitlab_said <a file of what glab said>
gitlab_said() {
  local why
  why=$(sed -n '/[^[:space:]]/{s/^[[:space:]]*//;s/^glab: //;p;q;}' "$1" 2>/dev/null) || why=''
  why=${why//[[:cntrl:]]/ }
  printf '%s' "${why:-glab failed}"
}

# GitLab's answer to gitlab_ask's call, read as one line for each branch it
# asked about, p0 to p<$n - 1>, in order: merged, ready, open, closed or
# conflict, then the merge request's URL; below, the commit at its head, the
# project's default branch and the URL, for one merged into another branch;
# behind and the URL, for an open one into the default branch that GitLab
# blocks until it is rebased, its detailedMergeStatus NEED_REBASE, with no
# conflict; none when the branch has none; missing for a project GitLab answered null,
# as one it cannot find or glab's sign-in cannot see, which GitLab gives no
# error for; or failed and GitLab's words when it answered that project with
# an error, one whose path starts with the project's alias. A closed merge
# request is closed, whatever GitLab says of its conflicts or whether it can
# be merged, and an open one, opened, is ready only when GitLab says it can
# be merged, CAN_BE_MERGED, and its head pipeline is SUCCESS, or it has
# none. One locked, as while GitLab merges it, is open. An answer that is
# empty, or holds no data, is an error, so that the whole call counts as
# failed.
# With $merge, the answer is to gitlab_pulls with merge, and a merged merge
# request is merged whatever branch it went into. An open one's line, opened
# or locked, is open, then what its merge needs, in ocnus's words
# (forge_pulls): its status, from detailedMergeStatus, the method, its base,
# its iid and the commit at its head, diffHeadSha, what its checks came to,
# then its URL. MERGEABLE is clean;
# CONFLICT is dirty, and so is BROKEN_STATUS, which GitLab 15.6 to 16.0,
# having no CONFLICT, give for a conflict; NEED_REBASE is behind;
# DRAFT_STATUS is draft; UNCHECKED, CHECKING, PREPARING and
# APPROVALS_SYNCING, while GitLab works it out, and none, are unknown, and
# so is one locked, as while GitLab merges it; and any other, such as
# CI_MUST_PASS, NOT_APPROVED or BLOCKED_STATUS, is blocked. The method is
# squash, the one way ocnus merges, and none where the project does not
# allow squash merging: its squashReadOnly true, with the merge request's
# squashOnMerge false, as for "Do not allow", where the project's own
# setting decides the squash and GitLab would merge without one. The base is
# - for a merge request into the project's default branch, its rootRef, and
# its targetBranch otherwise, as a stacked slice's goes into the slice
# below's. The checks are passed when its head pipeline is SUCCESS, none
# when it has no head pipeline, as with no check on its newest commit, and
# pending for any other, a failed one too.
GITLAB_READ='input
  | if (.data | type) != "object" then error("no data") else . end
  | . as $all
  | ($all.errors // []) as $errors
  | range(0; $n) | "p\(.)" as $alias
  | ([$errors[] | select((.path // [])[0] == $alias) | .message | strings] | first) as $own
  | $all.data[$alias] as $project
  | if $own != null then "failed \($own)"
    elif $project == null then "missing"
    else ($project.mergeRequests.nodes // [])[0] as $mr
      | ($project.repository.rootRef // null) as $root
      | if $mr == null then "none"
        elif $mr.state == "closed" then "closed \($mr.webUrl)"
        elif $mr.state == "merged" and ($merge | not) and ($root | type) == "string"
          and ($mr.targetBranch | type) == "string" and $mr.targetBranch != $root
          then "below \($mr.diffHeadSha // "-") \($root) \($mr.webUrl)"
        elif $mr.state == "merged" then "merged \($mr.webUrl)"
        elif $merge then
          (if $mr.state == "locked" or $mr.detailedMergeStatus == null then "unknown"
           else {"MERGEABLE": "clean", "CONFLICT": "dirty", "BROKEN_STATUS": "dirty", "NEED_REBASE": "behind",
             "DRAFT_STATUS": "draft", "UNCHECKED": "unknown", "CHECKING": "unknown", "PREPARING": "unknown",
             "APPROVALS_SYNCING": "unknown"}[$mr.detailedMergeStatus | tostring] // "blocked" end) as $status
          | (if $project.squashReadOnly == true and $mr.squashOnMerge != true then "none" else "squash" end) as $method
          | (if ($mr.targetBranch | type) == "string" and ($root | type) == "string" and $mr.targetBranch != $root
             then $mr.targetBranch else "-" end) as $base
          | (if $mr.headPipeline == null then "none" elif $mr.headPipeline.status == "SUCCESS" then "passed"
             else "pending" end) as $checks
          | "open \($status) \($method) \($base) \($mr.iid // "-") \($mr.diffHeadSha // "-") \($checks) \($mr.webUrl)"
        elif $mr.state == "opened" and $mr.conflicts == true then "conflict \($mr.webUrl)"
        elif $mr.state == "opened" and $mr.detailedMergeStatus == "NEED_REBASE" and ($root | type) == "string"
          and ($mr.targetBranch | type) == "string" and $mr.targetBranch == $root then "behind \($mr.webUrl)"
        elif $mr.state == "opened" and $mr.mergeStatusEnum == "CAN_BE_MERGED"
          and ($mr.headPipeline == null or $mr.headPipeline.status == "SUCCESS") then "ready \($mr.webUrl)"
        else "open \($mr.webUrl)" end
    end
  | split("\r") | join(" ") | split("\n") | join(" ")'

# The checks of each open merge request in GitLab's answer to gitlab_ask's
# call, a line each, for the checks file (forge_pulls): its URL, what its
# head pipeline came to, the commit at its head, and the names of its jobs
# that failed, by a comma, when it failed. A pipeline created, waiting,
# preparing, pending, running, canceling, scheduled or manual, or in any
# other state, is running, one failed or canceled is failed, and one that
# succeeded or was skipped is passed; with no head pipeline, it is none. A
# project GitLab answered with an error, or null, has no line, nor has one
# whose newest merge request is not opened.
GITLAB_CHECKS_READ='input
  | . as $all
  | ($all.errors // []) as $errors
  | range(0; $n) | "p\(.)" as $alias
  | select(any($errors[]; (.path // [])[0] == $alias) | not)
  | (($all.data[$alias] // {}).mergeRequests.nodes // [])[0]
  | select(type == "object" and .state == "opened" and (.webUrl | type) == "string")
  | (.headPipeline.status // "" | tostring) as $status
  | (if .headPipeline == null then "none"
     elif $status == "FAILED" or $status == "CANCELED" then "failed"
     elif $status == "SUCCESS" or $status == "SKIPPED" then "passed"
     else "running" end) as $sum
  | (if $sum == "failed" then [.headPipeline.jobs.nodes[]?.name | strings] | unique | join(",") else "" end) as $failed
  | "\(.webUrl) \($sum) \(.diffHeadSha // "-") \($failed)"
  | split("\r") | join(" ") | split("\n") | join(" ")'

# Ask GitLab for the newest merge request of each branch given, in one call
# for each host, or in calls of GITLAB_BATCH when more on one host are given
# (forge_pulls). Each line on stdin is a key, which holds no space, the
# worktree, and its branch, with the unit separator between them. It prints
# a line for each, in the same order:
#   <key> merged|ready|open|closed|conflict|below <the merge request's URL>
#   <key> none                       the branch has no merge request
#   <key> failed <the worktree's folder>: <why>
# as GITLAB_READ reads GitLab's answer. An open one GitLab blocks until it
# is rebased is open, and the line <key> <the merge request's URL> goes into
# the file behind, in the folder given, which the call empties first
# (forge_pulls), and the line of each open one's checks goes into the file
# checks there, which it empties too (GITLAB_CHECKS_READ). Each worktree is
# asked about at the
# host of its origin (gitlab_repo), and a call goes to one host alone, so a
# worktree on gitlab.com and one on a GitLab of your own are asked in two
# calls. A call that fails as a whole, such as with its host out of reach,
# fails every line it asked about, with glab's words, which FORGE_CALL_WHY
# keeps: the first such call's, or empty when none did. FORGE_SIGN_IN is 1
# then when a host refused glab's sign-in (gitlab_signed_out), and
# FORGE_CALL_WHY is the first such call's words then. When that host is not
# gitlab.com, its words name the host, and FORGE_SIGN_IN_WITH is the command
# that signs glab in to it, glab auth login --hostname <host>; it is empty
# when FORGE_LOGIN does, as for gitlab.com. A call to a GitLab older than
# GITLAB_MIN_VERSION fails as a whole too, naming its version and the one
# ocnus needs (gitlab_ask). A project that GitLab answers with an error, or
# null, fails only its own lines, and is not a call that failed, and a
# worktree whose origin is not on GitLab is not asked about.
# With merge, it asks what the merge of each branch's newest merge request
# needs instead, in calls of the same shape, and prints the same lines, but
# for an open merge request's:
#   <key> open <status> <method> <base> <iid> <head commit> <checks> <URL>
# as GITLAB_READ says with $merge: the status is clean, dirty, blocked,
# behind, draft or unknown, from what GitLab's detailedMergeStatus says, the
# method squash, or none where the project does not allow squash merging,
# and the checks passed, none or pending, from its head pipeline.
#   gitlab_pulls <a folder for glab's answers> [merge]
gitlab_pulls() {
  local scratch=$1 merge=false sep=$'\x1f' key wt branch keys=() wts=() lines=() asks=() hosts=() mine=() ask host on i n
  [ "${2:-}" != merge ] || merge=true
  FORGE_SIGN_IN=0 FORGE_CALL_WHY='' FORGE_SIGN_IN_WITH=''
  : > "$scratch/behind"
  : > "$scratch/checks"
  while IFS=$sep read -r key wt branch; do
    [ -n "$key" ] || continue
    i=${#keys[@]}
    keys+=("$key") wts+=("$wt") lines+=('')
    if gitlab_repo "$wt"; then
      asks+=("$i$sep$GITLAB_REPO_HOST$sep$GITLAB_PATH$sep$branch")
      # A host holds no space (gitlab_host_at), so the list of them is one
      # line of words.
      case " ${hosts[*]-} " in
        *" $GITLAB_REPO_HOST "*) ;;
        *) hosts+=("$GITLAB_REPO_HOST") ;;
      esac
    else
      lines[i]="failed ${wt##*/}: $GITLAB_WHY"
    fi
  done
  [ "${#keys[@]}" -gt 0 ] || return 0
  # Each host's asks, in the order its first worktree came in, in calls of
  # GITLAB_BATCH.
  for host in ${hosts[@]+"${hosts[@]}"}; do
    mine=()
    for ask in "${asks[@]}"; do
      IFS=$sep read -r i on _ <<< "$ask"
      if [ "$on" = "$host" ]; then mine+=("$ask"); fi
    done
    for ((n = 0; n < ${#mine[@]}; n += GITLAB_BATCH)); do
      gitlab_ask "$scratch" "$host" "$merge" "${mine[@]:n:GITLAB_BATCH}"
    done
  done
  for ((i = 0; i < ${#keys[@]}; i++)); do
    printf '%s %s\n' "${keys[i]}" "${lines[i]}"
  done
}

# One call to the GitLab at the host given, for the branches given, as
# gitlab_pulls's asks: the line's number, the host, the project's full path
# and the branch, with the unit separator between them. Each branch is a
# project() of its own in the query, p0, p1 and so on, with its path and
# branch passed as variables, so that nothing in them is read as GraphQL.
# It sets gitlab_pulls's line for each, in its lines, adds the line of each
# that is behind to the folder's behind file, by its key in gitlab_pulls's
# keys, and without merge the line of each open one's checks to its checks
# file (GITLAB_CHECKS_READ), reading its wts for the worktree's folder, and FORGE_SIGN_IN, FORGE_CALL_WHY and
# FORGE_SIGN_IN_WITH when the call fails as a whole. When GitLab answers
# that a field or an argument the query names is not in its schema, it asks
# the host's version, once, and a host older than GITLAB_MIN_VERSION fails
# every line, naming its version and the one ocnus needs (gitlab_old), so
# that none is read as what GitLab says of its merge request. The third
# argument is true for gitlab_pulls's call with merge, which asks of each
# merge request what its merge needs.
#   gitlab_ask <a folder for glab's answers> <host> <true|false> <ask>...
gitlab_ask() {
  local scratch=$1 host=$2 merge=$3 sep=$'\x1f' ask i path branch n=0 at=() paths=() args=() vars='' body='' code=0
  local why answer line login=''
  local fields='nodes { webUrl state conflicts mergeStatusEnum detailedMergeStatus diffHeadSha targetBranch headPipeline { status jobs(statuses: [FAILED], first: 20) { nodes { name } } } } } repository { rootRef }'
  [ "$merge" != true ] ||
    fields='nodes { iid webUrl state detailedMergeStatus diffHeadSha targetBranch squashOnMerge headPipeline { status } } } repository { rootRef } squashReadOnly'
  shift 3
  for ask in "$@"; do
    IFS=$sep read -r i _ path branch <<< "$ask"
    at+=("$i") paths+=("$path")
    lines[i]="failed ${wts[i]##*/}: its answer could not be read"
    vars="$vars, \$p$n: ID!, \$b$n: String!"
    body="$body p$n: project(fullPath: \$p$n) { mergeRequests(sourceBranches: [\$b$n], sort: CREATED_DESC, first: 1) { $fields }"
    args+=(-f "p$n=$path" -f "b$n=$branch")
    n=$((n + 1))
  done
  glab api graphql --hostname "$host" -f "query=query(${vars#, }) {$body }" "${args[@]}" \
    > "$scratch/answer" 2> "$scratch/err" < /dev/null || code=$?
  if answer=$(jq -rn --argjson n "$n" --argjson merge "$merge" "$GITLAB_READ" "$scratch/answer" 2>/dev/null); then
    if [ "$merge" != true ]; then
      jq -rn --argjson n "$n" "$GITLAB_CHECKS_READ" "$scratch/answer" >> "$scratch/checks" 2>/dev/null || true
    fi
    n=0
    while IFS= read -r line; do
      [ "$n" -lt "${#at[@]}" ] || break
      i=${at[n]}
      case $line in
        missing) lines[i]="failed ${wts[i]##*/}: $(gitlab_at "$host") cannot find ${paths[n]}, or glab's sign-in cannot see it. Check the repo's path in the worktree's origin, or sign glab in with: $(gitlab_login "$host")" ;;
        'failed '*) lines[i]="failed ${wts[i]##*/}: ${line#failed }" ;;
        'below '*) lines[i]=$(gitlab_landed "${wts[i]}" "$scratch" ${line#below }) ;;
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
  why=$(gitlab_said "$scratch/err")
  [ "$code" != 0 ] || why='its answer could not be read'
  if gitlab_signed_out "$scratch/err"; then
    if [ "$host" != "$GITLAB_COM" ]; then
      why="$(gitlab_at "$host") refused glab's sign-in: $why"
      login=$(gitlab_login "$host")
    fi
    # The first refused sign-in is the one status names, whatever failed
    # before it.
    if [ "$FORGE_SIGN_IN" = 0 ]; then
      FORGE_SIGN_IN=1 FORGE_CALL_WHY=$why FORGE_SIGN_IN_WITH=$login
    fi
    [ -z "$login" ] || why="$why. Sign glab in with: $login"
  elif gitlab_unknown "$scratch/err" "$scratch/answer" && gitlab_old "$host"; then
    why=$GITLAB_OLD_WHY
  fi
  [ -n "$FORGE_CALL_WHY" ] || FORGE_CALL_WHY=$why
  for i in "${at[@]}"; do lines[i]="failed ${wts[i]##*/}: $why"; done
}

# Whether GitLab answered, in the files given, what glab said and the
# answer it printed, that the query names a field, an argument or a value
# its schema does not have, as an older GitLab does: Field '<name>' doesn't
# exist on type '<type>', Field '<name>' doesn't accept argument '<name>',
# or Argument '<name>' on Field '<name>' has an invalid value.
#   gitlab_unknown <file>...
gitlab_unknown() {
  grep -qE "doesn't exist on type|doesn't accept argument|has an invalid value" "$@" 2>/dev/null
}

# The version of the GitLab at the host given, in GITLAB_VERSION, as GitLab
# gives it, such as 16.11.2-ee, by `glab api --hostname <host> version`,
# GitLab's REST /version, which answers {"version":"16.11.2-ee",...}. It
# fails when glab fails, or the answer holds no version that starts with
# <major>.<minor>.
#   gitlab_version <host>
GITLAB_VERSION=''
gitlab_version() {
  local out re='^[0123456789]{1,6}\.[0123456789]{1,6}'
  GITLAB_VERSION=''
  out=$(glab api --hostname "$1" version 2>/dev/null </dev/null) || return 1
  GITLAB_VERSION=$(jq -r '.version // empty | strings' <<< "$out" 2>/dev/null) || GITLAB_VERSION=''
  GITLAB_VERSION=${GITLAB_VERSION//[[:cntrl:]]/ }
  [[ $GITLAB_VERSION =~ $re ]] || { GITLAB_VERSION=''; return 1; }
}

# Whether a version, as GitLab gives it, is older than GITLAB_MIN_VERSION, by
# its major and minor version. It fails for one that does not start with
# <major>.<minor>.
#   gitlab_older <version>
gitlab_older() {
  local re='^([0123456789]{1,6})\.([0123456789]{1,6})' major minor least_major least_minor
  [[ $GITLAB_MIN_VERSION =~ $re ]] || return 1
  least_major=$((10#${BASH_REMATCH[1]})) least_minor=$((10#${BASH_REMATCH[2]}))
  [[ $1 =~ $re ]] || return 1
  major=$((10#${BASH_REMATCH[1]})) minor=$((10#${BASH_REMATCH[2]}))
  if [ "$major" -ne "$least_major" ]; then
    [ "$major" -lt "$least_major" ]
    return
  fi
  [ "$minor" -lt "$least_minor" ]
}

# Whether the GitLab at the host given is older than ocnus needs, by its
# version (gitlab_version): GITLAB_OLD_WHY says so then, naming its version
# and the one ocnus needs. It fails when the host is new enough, or its
# version cannot be read, so that a host is never held to be old on a guess.
#   gitlab_old <host>
GITLAB_OLD_WHY=''
gitlab_old() {
  GITLAB_OLD_WHY=''
  gitlab_version "$1" || return 1
  gitlab_older "$GITLAB_VERSION" || return 1
  GITLAB_OLD_WHY="GitLab at $1 is $GITLAB_VERSION; ocnus needs $GITLAB_MIN_VERSION or later"
}

# A merge request merged into another branch than the default branch, as
# GITLAB_READ says below of it: merged, with its URL, once its work has
# reached the default branch, else below. It has once the commit at its head
# is in the default branch, as GitLab has it once fetched, as when the merge
# request it was merged into has merged there with a merge commit, or by a
# fast-forward. And so it has once the merge request below has taken it into
# the default branch, however each merged, by squash or after a rebase too
# (gitlab_below_landed). GitLab has no stacks of its own to ask about, as
# github_landed does.
#   gitlab_landed <worktree> <a folder for glab's answers> <head commit> <default branch> <URL>
gitlab_landed() {
  local wt=$1 scratch=$2 head=$3 default=$4 url=$5 re='^[0123456789abcdef]{7,64}$'
  git -C "$wt" fetch -q origin "$default" 2>/dev/null || true
  if [[ $head =~ $re ]] &&
    git -C "$wt" merge-base --is-ancestor "$head" "refs/remotes/origin/$default" 2>/dev/null; then
    printf 'merged %s\n' "$url"
  elif gitlab_below_landed "$wt" "$scratch" "$default" "$url"; then
    printf 'merged %s\n' "$url"
  else
    printf 'below %s\n' "$url"
  fi
}

# What GitLab's REST answer, as a merge request or the first of a list of
# them, gives as the commit it merged as, the branch it went into and
# whether it has merged, on a line: its merge_commit_sha, else its
# squash_commit_sha, as a squash in a project that merges by fast-forward
# makes no merge commit, else its head, sha, as a fast-forward without a
# squash merges the head as it is; then its target_branch; then merged, or
# its state; and its web_url. A value GitLab does not give is -, and an
# answer with no merge request in it is an empty line.
GITLAB_LANDED_READ='(if type == "array" then .[0] else . end) // empty
  | select(type == "object")
  | [([.merge_commit_sha, .squash_commit_sha, .sha] | map(select(type == "string" and . != "")) | first) // "-",
     (.target_branch // "-"), (.state // "-"), (.web_url // "-")]
  | map(tostring) | join(" ")'

# Whether the work of a merge request merged into another branch than the
# default branch has reached the default branch through the merge request
# below it, as a stacked slice's does once the slice below's merges, by
# squash or after a rebase too, which leave no commit of its head there. It
# asks GitLab by REST, with glab (gitlab_glab), for the merge request,
# projects/<its path, URL-encoded>/merge_requests/<iid>, for the commit it
# merged as on the branch it went into (GITLAB_LANDED_READ), then for the
# newest merge request of that branch, by source_branch. When that one has
# merged, and its head as it merged, fetched from the ref where GitLab keeps
# it (gitlab_head_ref), holds the commit, or a commit that makes the same
# change, as GitLab's merge after a rebase makes each commit again before it
# keeps the head (forge_holds with patch), the work went with
# it: into the default branch, when that one went there, else one level
# down, the same way, with the commit that one merged as, FORGE_BELOW_MOST
# levels at most. It fails when GitLab cannot be asked, and when the merge
# request below is still open, was closed without merging, or merged
# without the commit, as when the one above merged into its branch only
# after it had merged.
#   gitlab_below_landed <worktree> <a folder for glab's answers> <default branch> <URL>
gitlab_below_landed() {
  local wt=$1 scratch=$2 default=$3 host project level=0 line commit base state at next into url ref branch
  gitlab_pull "$4" || return 1
  host=$GITLAB_PULL_HOST
  project=$(jq -rn --arg p "$GITLAB_PULL_PATH" '$p | @uri' 2>/dev/null) || project=''
  [ -n "$project" ] || return 1
  gitlab_glab "$host" api --hostname "$host" "projects/$project/merge_requests/$GITLAB_PULL_IID" 2>/dev/null ||
    return 1
  line=$(jq -r "$GITLAB_LANDED_READ" <<< "$GITLAB_OUT" 2>/dev/null) || line=''
  commit='' base='' state='' at=''
  read -r commit base state at <<< "$line" || true
  while [ "$level" -lt "$FORGE_BELOW_MOST" ]; do
    level=$((level + 1))
    [ -n "$commit" ] && [ "$commit" != - ] && [ -n "$base" ] && [ "$base" != - ] && [ "$base" != "$default" ] ||
      return 1
    branch=$(jq -rn --arg b "$base" '$b | @uri' 2>/dev/null) || branch=''
    [ -n "$branch" ] || return 1
    gitlab_glab "$host" api --hostname "$host" \
      "projects/$project/merge_requests?source_branch=$branch&state=all&order_by=created_at&sort=desc&per_page=1" \
      2>/dev/null || return 1
    line=$(jq -r "$GITLAB_LANDED_READ" <<< "$GITLAB_OUT" 2>/dev/null) || line=''
    next='' into='' state='' url=''
    read -r next into state url <<< "$line" || true
    [ "$state" = merged ] || return 1
    ref=$(gitlab_head_ref "$url") || return 1
    forge_holds "$wt" "$ref" "$commit" patch || return 1
    [ "$into" != "$default" ] || return 0
    commit=$next base=$into
  done
  return 1
}

# A merge request's URL, https://<host>[:<port>]/<path>/-/merge_requests/<iid>,
# or http:// on a GitLab served over plain http, whose merge requests' links
# GitLab gives so, on gitlab.com or on a GitLab of your own:
# GITLAB_PULL_SCHEME is https or http, GITLAB_PULL_HOST its host, in lower
# case, with its port (gitlab_host_at), which every operation that takes the
# URL asks, GITLAB_PULL_PATH and FORGE_PULL_REPO the project's full path,
# and GITLAB_PULL_IID and FORGE_PULL_NUMBER its iid, its number in the
# project (forge_pull). It fails for any other URL.
#   gitlab_pull <URL>
GITLAB_PULL_SCHEME='' GITLAB_PULL_HOST='' GITLAB_PULL_PATH='' GITLAB_PULL_IID=''
gitlab_pull() {
  local re='^(https?)://([^/@[:space:]]+)/([^[:space:]]+)/-/merge_requests/([0123456789]+)$' scheme where path iid
  GITLAB_PULL_SCHEME='' GITLAB_PULL_HOST='' GITLAB_PULL_PATH='' GITLAB_PULL_IID='' FORGE_PULL_REPO='' FORGE_PULL_NUMBER=''
  [[ $1 =~ $re ]] || return 1
  # Kept before gitlab_path_ok, whose own match sets BASH_REMATCH again.
  scheme=${BASH_REMATCH[1]} where=${BASH_REMATCH[2]} path=${BASH_REMATCH[3]} iid=${BASH_REMATCH[4]}
  gitlab_host_at "$where" || return 1
  gitlab_path_ok "$path" || return 1
  GITLAB_PULL_SCHEME=$scheme GITLAB_PULL_HOST=$GITLAB_AT GITLAB_PULL_PATH=$path GITLAB_PULL_IID=$iid
  FORGE_PULL_REPO=$GITLAB_PULL_PATH FORGE_PULL_NUMBER=$GITLAB_PULL_IID
}

# Run glab with the arguments given, for the GitLab at the host given, with
# nothing on its stdin: what it prints goes into GITLAB_OUT, but with
# --print first it goes straight to stdout. When glab fails, FORGE_WHY is
# the first line it said that is not blank (gitlab_said), and how to sign
# glab in to that host when it refused glab's sign-in (gitlab_signed_out).
# The host is for those words alone: the arguments name it to glab.
#   gitlab_glab [--print] <host> <glab's arguments>...
GITLAB_OUT=''
gitlab_glab() {
  local err print=0 host
  GITLAB_OUT='' FORGE_WHY=''
  if [ "${1:-}" = --print ]; then print=1; shift; fi
  host=$1
  shift
  err=$(mktemp) || { FORGE_WHY='could not make a file for what glab says'; return 1; }
  if [ "$print" = 1 ]; then
    if glab "$@" 2>"$err" </dev/null; then rm -f "$err"; return 0; fi
  elif GITLAB_OUT=$(glab "$@" 2>"$err" </dev/null); then
    rm -f "$err"
    return 0
  fi
  FORGE_WHY=$(gitlab_said "$err")
  if gitlab_signed_out "$err"; then
    FORGE_WHY="$FORGE_WHY: $(gitlab_at "$host") refused glab's sign-in. Sign glab in with: $(gitlab_login "$host")"
  fi
  rm -f "$err"
  return 1
}

# One GraphQL call to the GitLab at the host given, by `glab api graphql
# --hostname <host>`: the query, then its variables, each as glab takes it,
# -f <name>=<text>, or -F <name>=@<file> for one read from a file. GitLab's
# answer goes into GITLAB_OUT. It fails with why in FORGE_WHY, glab's words,
# when glab fails, as when GitLab answers with an error, which glab prints
# as its words, or when the answer holds no data.
#   gitlab_query <host> <query> [-f <name>=<text> | -F <name>=@<file>]...
gitlab_query() {
  local host=$1 query=$2
  shift 2
  gitlab_glab "$host" api graphql --hostname "$host" -f "query=$query" "$@" || return 1
  if [ "$(jq -r '.data | type' <<< "$GITLAB_OUT" 2>/dev/null)" != object ]; then
    FORGE_WHY="GitLab's answer could not be read"
    return 1
  fi
}

# Why a project the GitLab at a host answered null for failed, as
# GITLAB_READ's missing.
#   gitlab_missing <path> <host>
gitlab_missing() {
  FORGE_WHY="$(gitlab_at "$2") cannot find $1, or glab's sign-in cannot see it. Check the repo's path in its origin, or sign glab in with: $(gitlab_login "$2")"
}

# Whether glab is signed in to the GitLab of each worktree given, the host
# of its origin (gitlab_repo), each host once, by `glab api --hostname <host>
# user`, which GitLab refuses with 401 Unauthorized when glab has no token
# for it or GitLab refuses the one it has (forge_auth). A worktree whose
# origin is not on GitLab is left for forge_repo to name, and with none on
# GitLab it asks gitlab.com. It fails at the first host that is not signed
# in, with FORGE_WHY the first line glab said that is not blank, as "401
# Unauthorized (HTTP 401)": for a host but gitlab.com, it names the host,
# and FORGE_SIGN_IN_WITH is the command that signs glab in to it, glab auth
# login --hostname <host>. Each host but gitlab.com, signed in, is asked its
# version too (gitlab_old), and one older than GITLAB_MIN_VERSION fails it
# with 2, FORGE_WHY naming its version and the one ocnus needs.
#   gitlab_auth [<worktree>...]
gitlab_auth() {
  local wt err host hosts=()
  FORGE_WHY='' FORGE_SIGN_IN_WITH=''
  for wt in "$@"; do
    gitlab_repo "$wt" || continue
    # A host holds no space (gitlab_host_at).
    case " ${hosts[*]-} " in
      *" $GITLAB_REPO_HOST "*) ;;
      *) hosts+=("$GITLAB_REPO_HOST") ;;
    esac
  done
  [ "${#hosts[@]}" -gt 0 ] || hosts=("$GITLAB_COM")
  for host in "${hosts[@]}"; do
    err=$(mktemp) || { FORGE_WHY='could not make a file for what glab says'; return 1; }
    if ! glab api --hostname "$host" user >/dev/null 2>"$err" </dev/null; then
      FORGE_WHY=$(gitlab_said "$err")
      if [ "$host" != "$GITLAB_COM" ]; then
        if gitlab_signed_out "$err"; then
          FORGE_WHY="$(gitlab_at "$host") refused glab's sign-in: $FORGE_WHY"
        else
          FORGE_WHY="$(gitlab_at "$host") could not be asked: $FORGE_WHY"
        fi
        FORGE_SIGN_IN_WITH=$(gitlab_login "$host")
      fi
      rm -f "$err"
      return 1
    fi
    rm -f "$err"
    [ "$host" != "$GITLAB_COM" ] || continue
    if gitlab_old "$host"; then
      FORGE_WHY=$GITLAB_OLD_WHY
      return 2
    fi
  done
}

# The default branch of a worktree's project on GitLab, its repository's
# rootRef, of the project its origin names (gitlab_repo), for
# forge_default.
#   gitlab_default <worktree>
gitlab_default() {
  FORGE_DEFAULT=''
  gitlab_repo "$1" || return 1
  gitlab_query "$GITLAB_REPO_HOST" 'query($p: ID!) { project(fullPath: $p) { repository { rootRef } } }' -f "p=$GITLAB_PATH" ||
    return 1
  if [ "$(jq -r '.data.project | type' <<< "$GITLAB_OUT" 2>/dev/null)" != object ]; then
    gitlab_missing "$GITLAB_PATH" "$GITLAB_REPO_HOST"
    return 1
  fi
  FORGE_DEFAULT=$(jq -r '.data.project.repository.rootRef // empty | strings' <<< "$GITLAB_OUT" 2>/dev/null) ||
    FORGE_DEFAULT=''
  [ -n "$FORGE_DEFAULT" ] ||
    { FORGE_WHY="$(gitlab_at "$GITLAB_REPO_HOST") gave no default branch for $GITLAB_PATH, as for a project with no commits"; return 1; }
}

# The newest merge request from a branch of a worktree's project on GitLab,
# newest first by when it was made: in any state, or with open only an open
# one, opened (forge_newest).
#   gitlab_newest <worktree> <branch> [open]
gitlab_newest() {
  local state=''
  FORGE_URL=''
  [ "${3:-}" != open ] || state=' state: opened,'
  gitlab_repo "$1" || return 1
  gitlab_query "$GITLAB_REPO_HOST" "query(\$p: ID!, \$b: String!) { project(fullPath: \$p) { mergeRequests(sourceBranches: [\$b],$state sort: CREATED_DESC, first: 1) { nodes { webUrl } } } }" \
    -f "p=$GITLAB_PATH" -f "b=$2" || return 1
  if [ "$(jq -r '.data.project | type' <<< "$GITLAB_OUT" 2>/dev/null)" != object ]; then
    gitlab_missing "$GITLAB_PATH" "$GITLAB_REPO_HOST"
    return 1
  fi
  FORGE_URL=$(jq -r '.data.project.mergeRequests.nodes[0].webUrl // empty | strings' <<< "$GITLAB_OUT" 2>/dev/null) ||
    FORGE_URL=''
}

# The errors a mutation's answer gives, in GITLAB_OUT, for the mutation
# named: GitLab says why it would not make a change in the payload's errors,
# not as an error of the call. It fails with them in FORGE_WHY, a line each
# joined by "; ", or with why when the answer holds no merge request.
#   gitlab_changed <the mutation's name>
gitlab_changed() {
  local why
  why=$(jq -r --arg m "$1" '.data[$m].errors // [] | map(strings) | join("; ")' <<< "$GITLAB_OUT" 2>/dev/null) || why=''
  why=${why//[[:cntrl:]]/ }
  [ -z "$why" ] || { FORGE_WHY=$why; return 1; }
  if [ "$(jq -r --arg m "$1" '.data[$m].mergeRequest | type' <<< "$GITLAB_OUT" 2>/dev/null)" != object ]; then
    FORGE_WHY="GitLab's answer to $1 gave no merge request"
    return 1
  fi
}

# Open a merge request on GitLab, or update the one open on the branch, for
# forge_open: mergeRequestUpdate gives the open one the title, the
# description and the target branch, and else mergeRequestCreate opens one,
# which is not a draft unless its title says so. The description is read
# from its file by glab (-F), so that the shell runs nothing in it.
# Both go to the host of the worktree's origin.
#   gitlab_open <worktree> <base> <head> <title> <a file with the description>
gitlab_open() {
  local base=$2 head=$3 title=$4 body=$5 url path host
  gitlab_newest "$1" "$head" open || return 1
  url=$FORGE_URL path=$GITLAB_PATH host=$GITLAB_REPO_HOST FORGE_URL=''
  if [ -n "$url" ]; then
    gitlab_pull "$url" ||
      { FORGE_WHY="$(gitlab_at "$host") gave $url for the open merge request on $head, which is not a merge request's link"; return 1; }
    gitlab_query "$host" 'mutation($p: ID!, $i: String!, $t: String!, $b: String!, $d: String!) { mergeRequestUpdate(input: {projectPath: $p, iid: $i, title: $t, targetBranch: $b, description: $d}) { mergeRequest { webUrl } errors } }' \
      -f "p=$path" -f "i=$GITLAB_PULL_IID" -f "t=$title" -f "b=$base" -F "d=@$body" || return 1
    gitlab_changed mergeRequestUpdate || return 1
    FORGE_URL=$url
    return 0
  fi
  gitlab_query "$host" 'mutation($p: ID!, $s: String!, $b: String!, $t: String!, $d: String!) { mergeRequestCreate(input: {projectPath: $p, sourceBranch: $s, targetBranch: $b, title: $t, description: $d}) { mergeRequest { webUrl } errors } }' \
    -f "p=$path" -f "s=$head" -f "b=$base" -f "t=$title" -F "d=@$body" || return 1
  gitlab_changed mergeRequestCreate || return 1
  FORGE_URL=$(jq -r '.data.mergeRequestCreate.mergeRequest.webUrl // empty | strings' <<< "$GITLAB_OUT" 2>/dev/null) ||
    FORGE_URL=''
  gitlab_pull "$FORGE_URL" ||
    { FORGE_URL=''; FORGE_WHY="$(gitlab_at "$host") opened a merge request on $head, but gave no link to it"; return 1; }
}

# One merge request, in forge_view's shape: its state, open for opened and
# for locked, as while GitLab merges it, merged or closed; conflict for an
# open one GitLab says conflicts; and the sha of each of its commits, which
# GitLab gives newest first, oldest first.
#   gitlab_view <URL>
gitlab_view() {
  local line
  FORGE_WHY=''
  gitlab_pull "$1" || { FORGE_WHY="$1 is not a merge request on GitLab"; return 1; }
  gitlab_query "$GITLAB_PULL_HOST" 'query($p: ID!, $i: String!) { project(fullPath: $p) { mergeRequest(iid: $i) { webUrl title description targetBranch sourceBranch state conflicts commits { nodes { sha } } } } }' \
    -f "p=$GITLAB_PULL_PATH" -f "i=$GITLAB_PULL_IID" || return 1
  if [ "$(jq -r '.data.project | type' <<< "$GITLAB_OUT" 2>/dev/null)" != object ]; then
    gitlab_missing "$GITLAB_PULL_PATH" "$GITLAB_PULL_HOST"
    return 1
  fi
  if [ "$(jq -r '.data.project.mergeRequest | type' <<< "$GITLAB_OUT" 2>/dev/null)" != object ]; then
    FORGE_WHY="$(gitlab_at "$GITLAB_PULL_HOST") has no merge request $GITLAB_PULL_IID in $GITLAB_PULL_PATH that glab's sign-in can see"
    return 1
  fi
  line=$(jq -c '.data.project.mergeRequest
    | ({opened: "open", locked: "open", merged: "merged", closed: "closed"}[.state // ""] // (.state | tostring)) as $state
    | {url: .webUrl, title, body: (.description // ""), base: .targetBranch, head: .sourceBranch,
       state: $state, conflict: ($state == "open" and .conflicts == true),
       commits: ([.commits.nodes[]?.sha | strings] | reverse)}' <<< "$GITLAB_OUT" 2>/dev/null) || line=''
  [ -n "$line" ] || { FORGE_WHY="GitLab's answer for $1 could not be read"; return 1; }
  printf '%s\n' "$line"
}

# A merge request's diff, as git makes a patch, by `glab mr diff --raw` of
# its project, named by its whole URL on the link's host, with the link's
# scheme, which is how glab mr takes a host, so that its subgroups are read
# as GitLab has them (forge_diff).
#   gitlab_diff <URL>
gitlab_diff() {
  FORGE_WHY=''
  gitlab_pull "$1" || { FORGE_WHY="$1 is not a merge request on GitLab"; return 1; }
  gitlab_glab --print "$GITLAB_PULL_HOST" mr diff "$GITLAB_PULL_IID" --repo "$GITLAB_PULL_SCHEME://$GITLAB_PULL_HOST/$GITLAB_PULL_PATH" --raw
}

# The jobs of a merge request's head pipeline, in forge_checks's shape: the
# newest job of each name, by its id, as a job retried keeps its name, sorted
# by name, with its state and its page, from GraphQL. A job that succeeded is
# passed, one failed or canceled is failed, one skipped or manual, not run,
# is skipped, and one in any other state is running. Each that failed gets
# the last FORGE_LOG_LINES lines of its log, its trace, by REST,
# projects/<path, URL-encoded>/jobs/<id>/trace, or why glab could not give
# it. With no head pipeline, it has no checks.
#   gitlab_checks <URL>
gitlab_checks() {
  local url=$1 line ids i id log enc
  FORGE_WHY=''
  gitlab_pull "$url" || { FORGE_WHY="$url is not a merge request on GitLab"; return 1; }
  gitlab_query "$GITLAB_PULL_HOST" 'query($p: ID!, $i: String!) { project(fullPath: $p) { mergeRequest(iid: $i) { webUrl diffHeadSha headPipeline { jobs(first: 100) { nodes { id name status webPath } } } } } }' \
    -f "p=$GITLAB_PULL_PATH" -f "i=$GITLAB_PULL_IID" || return 1
  if [ "$(jq -r '.data.project | type' <<< "$GITLAB_OUT" 2>/dev/null)" != object ]; then
    gitlab_missing "$GITLAB_PULL_PATH" "$GITLAB_PULL_HOST"
    return 1
  fi
  if [ "$(jq -r '.data.project.mergeRequest | type' <<< "$GITLAB_OUT" 2>/dev/null)" != object ]; then
    FORGE_WHY="$(gitlab_at "$GITLAB_PULL_HOST") has no merge request $GITLAB_PULL_IID in $GITLAB_PULL_PATH that glab's sign-in can see"
    return 1
  fi
  line=$(jq -c --arg site "$GITLAB_PULL_SCHEME://$GITLAB_PULL_HOST" '.data.project.mergeRequest
    | {url: .webUrl, head: (.diffHeadSha // ""),
       checks: [(.headPipeline // {}).jobs.nodes // [] | .[] | select(type == "object")
         | . + {n: ([.id // "" | tostring | capture("(?<n>[0-9]+)$") | .n | tonumber] | first // 0)}]
         | group_by(.name // "") | map(sort_by(.n) | last) | sort_by(.name // "")
         | map((.status // "" | tostring) as $s
           | {name: (.name // "" | tostring),
              state: (if $s == "SUCCESS" then "passed" elif $s == "FAILED" or $s == "CANCELED" then "failed"
                elif $s == "SKIPPED" or $s == "MANUAL" then "skipped" else "running" end),
              link: (if (.webPath | type) == "string" then $site + .webPath else "" end),
              log: "", job: .n})}
    | .checks |= map(if .state == "failed" then . else .job = 0 end)' <<< "$GITLAB_OUT" 2>/dev/null) || line=''
  [ -n "$line" ] || { FORGE_WHY="GitLab's answer for $url could not be read"; return 1; }
  enc=$(jq -rn --arg p "$GITLAB_PULL_PATH" '$p | @uri')
  ids=$(jq -r '.checks | to_entries[] | select(.value.job > 0) | "\(.key) \(.value.job)"' <<< "$line")
  while read -r i id; do
    [ -n "$id" ] || continue
    if gitlab_glab "$GITLAB_PULL_HOST" api --hostname "$GITLAB_PULL_HOST" "projects/$enc/jobs/$id/trace"; then
      log=$(printf '%s\n' "$GITLAB_OUT" | tail -n "$FORGE_LOG_LINES")
    else
      log="glab could not give its log: $FORGE_WHY"
    fi
    line=$(jq -c --argjson i "$i" --arg log "$log" '.checks[$i].log = $log' <<< "$line")
  done <<< "$ids"
  jq -c '.checks |= map(del(.job))' <<< "$line"
}

# Close a merge request without merging it, by mergeRequestUpdate with
# state CLOSED, which deletes no branch (forge_close).
#   gitlab_close <URL>
gitlab_close() {
  FORGE_WHY=''
  gitlab_pull "$1" || { FORGE_WHY="$1 is not a merge request on GitLab"; return 1; }
  gitlab_query "$GITLAB_PULL_HOST" 'mutation($p: ID!, $i: String!) { mergeRequestUpdate(input: {projectPath: $p, iid: $i, state: CLOSED}) { mergeRequest { state } errors } }' \
    -f "p=$GITLAB_PULL_PATH" -f "i=$GITLAB_PULL_IID" || return 1
  gitlab_changed mergeRequestUpdate
}

# Merge one merge request, as gitlab_pulls with merge saw it (forge_merge),
# with the mutation mergeRequestAccept at the host of its link: only while
# the commit at its head is still the one given, its sha, so that a push
# since is not merged unseen, and by squash, the one way ocnus merges, the
# project's own merge method deciding whether a merge commit comes beside
# the squash commit, as GitLab has no method to choose. The merge
# request is the one its link names, whose iid is the id given. It never
# passes a strategy, so it starts no merge train and turns on no auto-merge.
# GitLab before 16.5 merges within the mutation, and answers the merge
# request merged, or opened with why its merge failed in mergeError. From
# 16.5, as on gitlab.com, GitLab only takes the merge and makes it in the
# background, answering the merge request opened: it is looked at once a
# second, GITLAB_MERGE_WAIT times at most, while it is opened or locked
# with no mergeError, until GitLab says it merged. It succeeds only once
# GitLab says merged. Else it fails, with why in FORGE_MERGE_WHY: GitLab's
# own words when it refuses, in the payload's errors, as for a sha that is
# not the head's any more (gitlab_changed), or when its merge failed, its
# mergeError; glab's when the call fails, which name how to sign glab in to
# the host when it refused glab's sign-in (gitlab_query); and that it has
# not merged when the merge request is still opened after the wait, as in a
# project that merges through a merge train, or was closed, or could not
# be looked at. With stacked it fails too, as no merge request is ever in a
# stack on GitLab, which has none.
#   gitlab_merge <a folder> <id> <URL> squash <head commit> [stacked]
GITLAB_MERGE_WAIT=60
gitlab_merge() {
  local url=$3 sha=$5 squash=false state='' error='' host='' n=0
  FORGE_MERGE_WHY=''
  if [ "${6:-}" = stacked ]; then
    FORGE_MERGE_WHY="$url is not in a stack on GitLab, which has no stacks of merge requests"
    return 1
  fi
  gitlab_pull "$url" || { FORGE_MERGE_WHY="$url is not a merge request on GitLab"; return 1; }
  host=$GITLAB_PULL_HOST
  [ "$4" != squash ] || squash=true
  # The squash is one of two words, never what GitLab gave, so it goes in
  # the mutation's text, where GitLab reads it as a Boolean.
  if ! gitlab_query "$host" "mutation(\$p: ID!, \$i: String!, \$sha: String!) { mergeRequestAccept(input: {projectPath: \$p, iid: \$i, sha: \$sha, squash: $squash}) { mergeRequest { state mergeError } errors } }" \
    -f "p=$GITLAB_PULL_PATH" -f "i=$GITLAB_PULL_IID" -f "sha=$sha" ||
    ! gitlab_changed mergeRequestAccept; then
    FORGE_MERGE_WHY=${FORGE_WHY:-glab failed}
    return 1
  fi
  state=$(jq -r '.data.mergeRequestAccept.mergeRequest.state // empty | strings' <<< "$GITLAB_OUT" 2>/dev/null) || state=''
  error=$(jq -r '.data.mergeRequestAccept.mergeRequest.mergeError // empty | strings' <<< "$GITLAB_OUT" 2>/dev/null) || error=''
  while :; do
    state=${state//[[:cntrl:]]/ } error=${error//[[:cntrl:]]/ }
    case $state in
      merged) return 0 ;;
      closed)
        FORGE_MERGE_WHY="GitLab took the merge, but the merge request was closed without merging"
        return 1
        ;;
    esac
    # A merge request locked is still being merged, so its mergeError does
    # not say yet what came of this merge.
    if [ -n "$error" ] && [ "$state" != locked ]; then
      FORGE_MERGE_WHY="GitLab took the merge, but it failed: $error"
      return 1
    fi
    if [ "$n" -ge "$GITLAB_MERGE_WAIT" ]; then
      FORGE_MERGE_WHY="GitLab took the merge, but the merge request was still ${state:-not merged} after $GITLAB_MERGE_WAIT seconds, as in a project that merges through a merge train, so look on GitLab whether it merged"
      return 1
    fi
    sleep 1 || { FORGE_MERGE_WHY="stopped while waiting for GitLab's merge, so look on GitLab whether it merged"; return 1; }
    n=$((n + 1))
    if ! gitlab_query "$host" 'query($p: ID!, $i: String!) { project(fullPath: $p) { mergeRequest(iid: $i) { state mergeError } } }' \
      -f "p=$GITLAB_PULL_PATH" -f "i=$GITLAB_PULL_IID"; then
      FORGE_MERGE_WHY="GitLab took the merge, but could not be asked what came of it ($FORGE_WHY), so look on GitLab whether it merged"
      return 1
    fi
    if [ "$(jq -r '.data.project.mergeRequest | type' <<< "$GITLAB_OUT" 2>/dev/null)" != object ]; then
      FORGE_MERGE_WHY="GitLab took the merge, but no longer gives the merge request, so look on GitLab whether it merged"
      return 1
    fi
    state=$(jq -r '.data.project.mergeRequest.state // empty | strings' <<< "$GITLAB_OUT" 2>/dev/null) || state=''
    error=$(jq -r '.data.project.mergeRequest.mergeError // empty | strings' <<< "$GITLAB_OUT" 2>/dev/null) || error=''
  done
}

# Bring a merge request up to date with its target branch (forge_update), as
# GitLab's Rebase button does: by REST, at the host of its link, PUT
# projects/<its path, URL-encoded>/merge_requests/<iid>/rebase, which has
# GitLab rebase its branch onto the target branch, rewriting the branch, as
# a project that merges by fast-forward or semi-linear history needs. GitLab
# takes it at once, with 202, and rebases in the background, so the merge
# request is looked at once a second, GITLAB_MERGE_WAIT times at most, by
# GET projects/<path>/merge_requests/<iid>?include_rebase_in_progress=true,
# until rebase_in_progress is false. GitLab's REST API takes no commit to
# check the head against, so the head given is only what the rebase is told
# by: the head of the merge request's branch, its source_branch, has moved
# from it once GitLab has rebased. That head is read from the repository,
# by GET projects/<path>/repository/branches/<branch, URL-encoded>, never
# from the merge request's sha, which is its diff's head: GitLab moves that
# only once it has refreshed the merge request after the rebase's push,
# which may be after rebase_in_progress is false. It fails with why in
# FORGE_WHY: glab's words, which hold
# GitLab's message and its HTTP code; GitLab's merge_error, as for a rebase
# that conflicts; that the rebase left the branch where it was; or that the
# rebase was still going after the wait, for a later pass to take
# (behind_take). FORGE_UPDATE_REFUSED is 1 when GitLab refused it, with 403,
# 405 or 422, as for a token that may not push to the branch, when the
# rebase failed with a merge_error, or when it left the branch where it was,
# and 0 when it failed otherwise, as when GitLab could not be reached.
#   gitlab_update <URL> <head commit>
gitlab_update() {
  local url=$1 head=$2 host project path n=0 answer progress branch where sha error
  FORGE_WHY='' FORGE_UPDATE_REFUSED=0
  if ! gitlab_pull "$url"; then
    FORGE_WHY="$url is not a merge request on GitLab"
    return 1
  fi
  host=$GITLAB_PULL_HOST
  project=$(jq -rn --arg p "$GITLAB_PULL_PATH" '$p | @uri' 2>/dev/null) || project=''
  if [ -z "$project" ]; then
    FORGE_WHY="could not URL-encode $GITLAB_PULL_PATH, so GitLab could not be asked"
    return 1
  fi
  path=projects/$project/merge_requests/$GITLAB_PULL_IID
  if ! gitlab_glab "$host" api --method PUT --hostname "$host" "$path/rebase"; then
    case $FORGE_WHY in *'(HTTP 403)'* | *'(HTTP 405)'* | *'(HTTP 422)'*) FORGE_UPDATE_REFUSED=1 ;; esac
    return 1
  fi
  while :; do
    if ! gitlab_glab "$host" api --hostname "$host" "$path?include_rebase_in_progress=true"; then
      FORGE_WHY="GitLab took the rebase, but could not be asked what came of it ($FORGE_WHY)"
      return 1
    fi
    answer=$GITLAB_OUT
    if [ "$(jq -r 'type' <<< "$answer" 2>/dev/null)" != object ]; then
      FORGE_WHY="GitLab took the rebase, but its answer about the merge request could not be read"
      return 1
    fi
    progress=$(jq -r '.rebase_in_progress == true' <<< "$answer" 2>/dev/null) || progress=false
    [ "$progress" = true ] || break
    if [ "$n" -ge "$GITLAB_MERGE_WAIT" ]; then
      FORGE_WHY="GitLab took the rebase, but it was still going after $GITLAB_MERGE_WAIT seconds"
      return 1
    fi
    sleep 1 || { FORGE_WHY='stopped while waiting for GitLab to rebase'; return 1; }
    n=$((n + 1))
  done
  branch=$(jq -r '.source_branch // empty | strings' <<< "$answer" 2>/dev/null) || branch=''
  where=$(jq -rn --arg b "$branch" '$b | @uri' 2>/dev/null) || where=''
  if [ -z "$branch" ] || [ -z "$where" ]; then
    FORGE_WHY="GitLab took the rebase, but did not say which branch the merge request is from"
    return 1
  fi
  if ! gitlab_glab "$host" api --hostname "$host" "projects/$project/repository/branches/$where"; then
    FORGE_WHY="GitLab took the rebase, but could not be asked where $branch is now ($FORGE_WHY)"
    return 1
  fi
  sha=$(jq -r '.commit.id // empty | strings' <<< "$GITLAB_OUT" 2>/dev/null) || sha=''
  if [ -z "$sha" ]; then
    FORGE_WHY="GitLab took the rebase, but its answer about $branch could not be read"
    return 1
  fi
  # The branch moved: GitLab rebased it, whatever an older merge_error says.
  [ "$sha" = "$head" ] || return 0
  error=$(jq -r '.merge_error // empty | strings' <<< "$answer" 2>/dev/null) || error=''
  error=${error//[[:cntrl:]]/ }
  if [ -n "$error" ]; then
    FORGE_WHY="GitLab could not rebase it: $error" FORGE_UPDATE_REFUSED=1
    return 1
  fi
  # Nothing moved and nothing failed, as when GitLab found nothing to rebase
  # by the time it came to it: a refusal, so that it is not asked again
  # while the merge request and its target branch stay where they are.
  FORGE_WHY="GitLab's rebase left the branch at ${head:0:12}" FORGE_UPDATE_REFUSED=1
  return 1
}

# --- stacked slices -----------------------------------------------------------

# Move a merge request into another branch (forge_retarget), as the stack
# pass does for a stacked slice's once the slice below's merge is recorded:
# by the mutation mergeRequestUpdate with targetBranch, at the host of its
# link. The branch it goes into is read first, and one that goes into the
# branch given already is left as it is: GitLab itself moves the merge
# requests into the branch of one that merged with its source branch
# deleted, into the branch that one went into. It fails with why in
# FORGE_RETARGET_WHY: GitLab's own words when it refuses, in the payload's
# errors (gitlab_changed), glab's when the call fails, which name how to
# sign glab in to the host when it refused glab's sign-in (gitlab_query),
# or that GitLab gives no such merge request.
#   gitlab_retarget <URL> <the base branch>
gitlab_retarget() {
  local url=$1 base=$2 target
  FORGE_RETARGET_WHY=''
  if ! gitlab_pull "$url"; then
    FORGE_RETARGET_WHY="$url is not a merge request on GitLab"
    return 1
  fi
  if ! gitlab_query "$GITLAB_PULL_HOST" 'query($p: ID!, $i: String!) { project(fullPath: $p) { mergeRequest(iid: $i) { targetBranch } } }' \
    -f "p=$GITLAB_PULL_PATH" -f "i=$GITLAB_PULL_IID"; then
    FORGE_RETARGET_WHY=${FORGE_WHY:-glab failed}
    return 1
  fi
  if [ "$(jq -r '.data.project | type' <<< "$GITLAB_OUT" 2>/dev/null)" != object ]; then
    gitlab_missing "$GITLAB_PULL_PATH" "$GITLAB_PULL_HOST"
    FORGE_RETARGET_WHY=$FORGE_WHY
    return 1
  fi
  target=$(jq -r '.data.project.mergeRequest.targetBranch // empty | strings' <<< "$GITLAB_OUT" 2>/dev/null) || target=''
  if [ -z "$target" ]; then
    FORGE_RETARGET_WHY="$(gitlab_at "$GITLAB_PULL_HOST") has no merge request $GITLAB_PULL_IID in $GITLAB_PULL_PATH that glab's sign-in can see"
    return 1
  fi
  [ "$target" != "$base" ] || return 0
  if ! gitlab_query "$GITLAB_PULL_HOST" 'mutation($p: ID!, $i: String!, $b: String!) { mergeRequestUpdate(input: {projectPath: $p, iid: $i, targetBranch: $b}) { mergeRequest { targetBranch } errors } }' \
    -f "p=$GITLAB_PULL_PATH" -f "i=$GITLAB_PULL_IID" -f "b=$base" ||
    ! gitlab_changed mergeRequestUpdate; then
    FORGE_RETARGET_WHY=${FORGE_WHY:-glab failed}
    return 1
  fi
}

# The ref where GitLab keeps the head of a merge request, for a fetch from
# the repo's origin (forge_head_ref): refs/merge-requests/<iid>/head. It
# fails for any text that is not a link to a merge request on GitLab.
# gitlab_below_landed asks for it, for the head of the merge request below a
# stacked one, as it merged, and finish_landed for the head of a card's.
#   gitlab_head_ref <URL>
gitlab_head_ref() {
  gitlab_pull "$1" || return 1
  printf 'refs/merge-requests/%s/head\n' "$GITLAB_PULL_IID"
}

# Stacks of merge requests (forge_stacks): GitLab has no call that makes
# one, so each way empties what it sets and fails, saying so, as one that
# GitLab would not stack. No caller asks, as FORGE_STACKS is 0 on GitLab.
#   gitlab_stacks of|below|add|unstack <a file> <URL> [...]
gitlab_stacks() {
  FORGE_STACK='' FORGE_BASE='' FORGE_BELOW='' FORGE_STACK_KEPT='' FORGE_STACK_REFUSED=1
  FORGE_STACK_WHY="GitLab makes no stacks of merge requests"
  return 1
}

# --- task replay --------------------------------------------------------------

# The commit a merge request merged as (forge_merge_commit), which only `task
# replay` asks for: by REST, `glab api --hostname <host> projects/<its path,
# URL-encoded>/merge_requests/<iid>`, at the host of its link, since GitLab's
# GraphQL gives no squash commit (LAB-378, N6). GitLab's answer goes into the
# file given. FORGE_MERGE_COMMIT is open while its state is not merged; once
# it is, its merge_commit_sha, or else its squash_commit_sha, as a squash in
# a project that merges by fast-forward makes no merge commit; or empty when
# GitLab gives neither, as for a fast-forward merge without a squash. It
# fails with why in FORGE_WHY when the URL is not a merge request on GitLab,
# or when the call fails: glab's words, which hold GitLab's message, as 404
# Not found (HTTP 404) for one glab's sign-in cannot see, and name how to sign
# glab in to the host when GitLab refused its sign-in (gitlab_glab).
#   gitlab_merge_commit <a file for GitLab's answer> <URL>
gitlab_merge_commit() {
  local file=$1 project
  FORGE_MERGE_COMMIT='' FORGE_WHY=''
  if ! gitlab_pull "$2"; then
    FORGE_WHY="$2 is not a merge request on GitLab"
    return 1
  fi
  project=$(jq -rn --arg p "$GITLAB_PULL_PATH" '$p | @uri' 2>/dev/null) || project=''
  if [ -z "$project" ]; then
    FORGE_WHY="could not URL-encode $GITLAB_PULL_PATH, so GitLab could not be asked"
    return 1
  fi
  if ! gitlab_glab "$GITLAB_PULL_HOST" api --hostname "$GITLAB_PULL_HOST" \
    "projects/$project/merge_requests/$GITLAB_PULL_IID"; then
    printf '%s\n' "$GITLAB_OUT" 2>/dev/null > "$file" || true
    return 1
  fi
  if ! printf '%s\n' "$GITLAB_OUT" 2>/dev/null > "$file"; then
    FORGE_WHY="could not keep GitLab's answer in $file"
    return 1
  fi
  FORGE_MERGE_COMMIT=$(jq -r 'if type != "object" then ""
      elif .state != "merged" then "open"
      elif (.merge_commit_sha | type) == "string" and .merge_commit_sha != "" then .merge_commit_sha
      elif (.squash_commit_sha | type) == "string" and .squash_commit_sha != "" then .squash_commit_sha
      else "" end' "$file" 2>/dev/null) || FORGE_MERGE_COMMIT=''
}
