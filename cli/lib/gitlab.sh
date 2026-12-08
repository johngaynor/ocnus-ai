# Asking GitLab about the merge requests of the cards that wait on their
# merge, and opening, reading and closing them. Sourced by cli/ocnus.
#
# This is GitLab's back end of the forge layer (forge.sh), for an install
# whose "forge" is gitlab: each forge_<op> there calls gitlab_<op> here,
# which sets the operation's FORGE_* results, in ocnus's words, as forge.sh's
# contract for it says, as github.sh does for GitHub. A merge request is
# what ocnus calls a pull request on GitHub. Every call goes to gitlab.com,
# GITLAB_HOST, with --hostname, whatever folder ocnus runs in: a repo on
# another GitLab is not asked about (LAB-427).
#
# It asks with glab, GitLab's command line tool, signed in with `glab auth
# login`, as github.sh asks with gh: ocnus keeps no token of its own. Every
# question is `glab api graphql`, whose -f fields are GraphQL variables, so
# that nothing in a path, a branch, a title or a description is read as
# GraphQL. glab prints GitLab's answer even when it names an error, and then
# exits 1, so each answer is read whatever glab exits with. With no token,
# glab asks GitLab signed out, which answers null for a project glab cannot
# see, with no error, so the reader names it itself (GITLAB_READ). A token
# GitLab refuses gets HTTP 401, which glab says as "Invalid token" for a
# GraphQL call and "401 Unauthorized (HTTP 401)" for any other
# (gitlab_signed_out).
#
# ocnus's watch on the merges (merges.sh) asks about the merge requests of
# every card that waits on its merge in one GraphQL call a pass, of up to
# GITLAB_BATCH projects, rather than once for each worktree (gitlab_pulls):
# for each worktree, its project, from its origin (gitlab_repo), and its
# branch, that branch's newest merge request, and the project's default
# branch. Its answer is read by these rules (GITLAB_READ): only the newest
# merge request counts; a closed one is closed, whatever else GitLab says of
# it; a merged one is merged when it went into the project's default branch,
# and below, as a stacked slice's into the slice below's branch, until the
# commit at its head is in the default branch (gitlab_landed); an open one
# that GitLab says conflicts is conflict; an open one is ready to merge,
# ready, when GitLab says it can be merged, CAN_BE_MERGED, and its head
# pipeline passed or it has none, which leaves approvals out, as GitHub's
# ready does; and any other open one is open, as one locked while GitLab
# merges it is.
#
# The `ocnus pr` commands (pr.sh) ask with the same GraphQL: whether glab is
# signed in, by `glab api user` (gitlab_auth), a project's default branch
# (gitlab_default), a branch's newest merge request (gitlab_newest), one
# merge request (gitlab_view), and its diff, by `glab mr diff --raw`
# (gitlab_diff). They open one with the mergeRequestCreate mutation, or
# update the one open on the branch with mergeRequestUpdate (gitlab_open),
# and close one with mergeRequestUpdate, which deletes no branch
# (gitlab_close). Nothing here merges, nothing turns on auto-merge, and
# nothing else changes anything on GitLab.
#
# What later slices add fails here, saying it does not work on GitLab yet:
# `task answer`'s merge (gitlab_merge, LAB-428), stacked slices
# (gitlab_retarget, gitlab_head_ref and gitlab_stacks, LAB-429) and `task
# replay` (gitlab_merge_commit, LAB-430). Their callers refuse first, where
# they can (answer_merge, in asks.sh, and stack_set, in stack.sh).

# The GitLab every call goes to.
GITLAB_HOST=gitlab.com

# The most worktrees one call asks about. GitLab caps a query's complexity
# at 250 for a signed-in user, and one project's part costs 16, plus 3 for
# the query, so 15 fit (LAB-378's Notes, N5). More are asked about in calls
# of this many.
GITLAB_BATCH=15

# What does not work on GitLab yet, for the operations of later slices.
GITLAB_NOT_YET='does not work on GitLab yet'

# Whether glab is on the PATH (forge_cli).
#   gitlab_cli
gitlab_cli() { command -v glab >/dev/null 2>&1; }

# A worktree's project on gitlab.com, from the URL of its origin as git keeps
# it, before any url.<base>.insteadOf rewrites it:
# https://gitlab.com/<path>, git@gitlab.com:<path> or
# ssh://git@gitlab.com/<path>, each with or without .git, where the path is
# the project's full path, which may hold subgroups, as group/sub/project. It
# sets GITLAB_PATH and FORGE_REPO to the path (forge_repo), or fails with why
# in GITLAB_WHY and FORGE_WHY: the worktree has no origin, or its origin is
# not on gitlab.com.
#   gitlab_repo <worktree>
GITLAB_PATH='' GITLAB_WHY=''
gitlab_repo() {
  local url path re='^(https://gitlab\.com/|git@gitlab\.com:|ssh://git@gitlab\.com/)([^[:space:]]+)$'
  GITLAB_PATH='' GITLAB_WHY='' FORGE_REPO='' FORGE_WHY=''
  url=$(git -C "$1" config --get remote.origin.url 2>/dev/null) || url=''
  if [ -z "$url" ]; then
    GITLAB_WHY='it has no origin, so GitLab cannot be asked about it'
    FORGE_WHY=$GITLAB_WHY
    return 1
  fi
  if [[ $url =~ $re ]]; then
    path=${BASH_REMATCH[2]%/}
    path=${path%.git}
    if gitlab_path_ok "$path"; then
      GITLAB_PATH=$path FORGE_REPO=$path
      return 0
    fi
  fi
  GITLAB_WHY="its origin, $url, is not on $GITLAB_HOST"
  FORGE_WHY=$GITLAB_WHY
  return 1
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
# none when the branch has none; missing for a project GitLab answered null,
# as one it cannot find or glab's sign-in cannot see, which GitLab gives no
# error for; or failed and GitLab's words when it answered that project with
# an error, one whose path starts with the project's alias. A closed merge
# request is closed, whatever GitLab says of its conflicts or whether it can
# be merged, and an open one, opened, is ready only when GitLab says it can
# be merged, CAN_BE_MERGED, and its head pipeline is SUCCESS, or it has
# none. One locked, as while GitLab merges it, is open. An answer that is
# empty, or holds no data, is an error, so that the whole call counts as
# failed.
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
        elif $mr.state == "merged" and ($root | type) == "string" and ($mr.targetBranch | type) == "string"
          and $mr.targetBranch != $root
          then "below \($mr.diffHeadSha // "-") \($root) \($mr.webUrl)"
        elif $mr.state == "merged" then "merged \($mr.webUrl)"
        elif $mr.state == "opened" and $mr.conflicts == true then "conflict \($mr.webUrl)"
        elif $mr.state == "opened" and $mr.mergeStatusEnum == "CAN_BE_MERGED"
          and ($mr.headPipeline == null or $mr.headPipeline.status == "SUCCESS") then "ready \($mr.webUrl)"
        else "open \($mr.webUrl)" end
    end
  | split("\r") | join(" ") | split("\n") | join(" ")'

# Ask GitLab for the newest merge request of each branch given, in one call,
# or in calls of GITLAB_BATCH when more are given (forge_pulls). Each line on
# stdin is a key, which holds no space, the worktree, and its branch, with
# the unit separator between them. It prints a line for each, in the same
# order:
#   <key> merged|ready|open|closed|conflict|below <the merge request's URL>
#   <key> none                       the branch has no merge request
#   <key> failed <the worktree's folder>: <why>
# as GITLAB_READ reads GitLab's answer. A call that fails as a whole, such as
# with GitLab out of reach, fails every line it asked about, with glab's
# words, which FORGE_CALL_WHY keeps: the first such call's, or empty when
# none did. FORGE_SIGN_IN is 1 then when GitLab refused glab's sign-in
# (gitlab_signed_out). A project that GitLab answers with an error, or
# null, fails only its own lines, and is not a call that failed, and a
# worktree whose origin is not on gitlab.com is not asked about. With merge,
# it asks nothing, and fails every line, since `task answer`'s merge does
# not work on GitLab yet (LAB-428).
#   gitlab_pulls <a folder for glab's answers> [merge]
gitlab_pulls() {
  local scratch=$1 sep=$'\x1f' key wt branch keys=() wts=() lines=() asks=() i n
  FORGE_SIGN_IN=0 FORGE_CALL_WHY=''
  while IFS=$sep read -r key wt branch; do
    [ -n "$key" ] || continue
    i=${#keys[@]}
    keys+=("$key") wts+=("$wt") lines+=('')
    if [ "${2:-}" = merge ]; then
      lines[i]="failed ${wt##*/}: task answer's merge $GITLAB_NOT_YET, so merge on GitLab's own page"
    elif gitlab_repo "$wt"; then
      asks+=("$i$sep$GITLAB_PATH$sep$branch")
    else
      lines[i]="failed ${wt##*/}: $GITLAB_WHY"
    fi
  done
  [ "${#keys[@]}" -gt 0 ] || return 0
  for ((n = 0; n < ${#asks[@]}; n += GITLAB_BATCH)); do
    gitlab_ask "$scratch" "${asks[@]:n:GITLAB_BATCH}"
  done
  for ((i = 0; i < ${#keys[@]}; i++)); do
    printf '%s %s\n' "${keys[i]}" "${lines[i]}"
  done
}

# One call to GitLab, for the branches given, as gitlab_pulls's asks: the
# line's number, the project's full path and the branch, with the unit
# separator between them. Each branch is a project() of its own in the
# query, p0, p1 and so on, with its path and branch passed as variables, so
# that nothing in them is read as GraphQL. It sets gitlab_pulls's line for
# each, in its lines, reading its wts for the worktree's folder, and
# FORGE_SIGN_IN and FORGE_CALL_WHY when the call fails as a whole.
#   gitlab_ask <a folder for glab's answers> <ask>...
gitlab_ask() {
  local scratch=$1 sep=$'\x1f' ask i path branch n=0 at=() paths=() args=() vars='' body='' code=0 why answer line
  local fields='nodes { webUrl state conflicts mergeStatusEnum diffHeadSha targetBranch headPipeline { status } } } repository { rootRef }'
  shift
  for ask in "$@"; do
    IFS=$sep read -r i path branch <<< "$ask"
    at+=("$i") paths+=("$path")
    lines[i]="failed ${wts[i]##*/}: its answer could not be read"
    vars="$vars, \$p$n: ID!, \$b$n: String!"
    body="$body p$n: project(fullPath: \$p$n) { mergeRequests(sourceBranches: [\$b$n], sort: CREATED_DESC, first: 1) { $fields }"
    args+=(-f "p$n=$path" -f "b$n=$branch")
    n=$((n + 1))
  done
  glab api graphql --hostname "$GITLAB_HOST" -f "query=query(${vars#, }) {$body }" "${args[@]}" \
    > "$scratch/answer" 2> "$scratch/err" < /dev/null || code=$?
  if answer=$(jq -rn --argjson n "$n" "$GITLAB_READ" "$scratch/answer" 2>/dev/null); then
    n=0
    while IFS= read -r line; do
      [ "$n" -lt "${#at[@]}" ] || break
      i=${at[n]}
      case $line in
        missing) lines[i]="failed ${wts[i]##*/}: GitLab cannot find ${paths[n]}, or glab's sign-in cannot see it. Check the repo's path in the worktree's origin, or sign glab in with: glab auth login" ;;
        'failed '*) lines[i]="failed ${wts[i]##*/}: ${line#failed }" ;;
        'below '*) lines[i]=$(gitlab_landed "${wts[i]}" ${line#below }) ;;
        *) lines[i]=$line ;;
      esac
      n=$((n + 1))
    done <<< "$answer"
    return 0
  fi
  why=$(gitlab_said "$scratch/err")
  [ "$code" != 0 ] || why='its answer could not be read'
  if gitlab_signed_out "$scratch/err"; then FORGE_SIGN_IN=1; fi
  [ -n "$FORGE_CALL_WHY" ] || FORGE_CALL_WHY=$why
  for i in "${at[@]}"; do lines[i]="failed ${wts[i]##*/}: $why"; done
}

# A merge request merged into another branch than the default branch, as
# GITLAB_READ says below of it: merged, with its URL, once the commit at its
# head is in the default branch, as GitLab has it once fetched, else below.
# Its work has reached the default branch then, as when the merge request it
# was merged into has merged there too. It asks git alone, as the first half
# of github_landed does: GitLab has no stacks of its own to ask about.
#   gitlab_landed <worktree> <head commit> <default branch> <URL>
gitlab_landed() {
  local wt=$1 head=$2 default=$3 url=$4 re='^[0123456789abcdef]{7,64}$'
  git -C "$wt" fetch -q origin "$default" 2>/dev/null || true
  if [[ $head =~ $re ]] &&
    git -C "$wt" merge-base --is-ancestor "$head" "refs/remotes/origin/$default" 2>/dev/null; then
    printf 'merged %s\n' "$url"
  else
    printf 'below %s\n' "$url"
  fi
}

# A merge request's URL, https://gitlab.com/<path>/-/merge_requests/<iid>:
# GITLAB_PULL_PATH and FORGE_PULL_REPO are the project's full path, and
# GITLAB_PULL_IID and FORGE_PULL_NUMBER its iid, its number in the project
# (forge_pull). It fails for any other URL.
#   gitlab_pull <URL>
GITLAB_PULL_PATH='' GITLAB_PULL_IID=''
gitlab_pull() {
  local re='^https://gitlab\.com/([^[:space:]]+)/-/merge_requests/([0-9]+)$' path iid
  GITLAB_PULL_PATH='' GITLAB_PULL_IID='' FORGE_PULL_REPO='' FORGE_PULL_NUMBER=''
  [[ $1 =~ $re ]] || return 1
  # Kept before gitlab_path_ok, whose own match sets BASH_REMATCH again.
  path=${BASH_REMATCH[1]} iid=${BASH_REMATCH[2]}
  gitlab_path_ok "$path" || return 1
  GITLAB_PULL_PATH=$path GITLAB_PULL_IID=$iid
  FORGE_PULL_REPO=$GITLAB_PULL_PATH FORGE_PULL_NUMBER=$GITLAB_PULL_IID
}

# Run glab with the arguments given, with nothing on its stdin: what it
# prints goes into GITLAB_OUT, but with --print first it goes straight to
# stdout. When glab fails, FORGE_WHY is the first line it said that is not
# blank (gitlab_said), and how to sign glab in when GitLab refused its
# sign-in (gitlab_signed_out).
#   gitlab_glab [--print] <glab's arguments>...
GITLAB_OUT=''
gitlab_glab() {
  local err print=0
  GITLAB_OUT='' FORGE_WHY=''
  if [ "${1:-}" = --print ]; then print=1; shift; fi
  err=$(mktemp) || { FORGE_WHY='could not make a file for what glab says'; return 1; }
  if [ "$print" = 1 ]; then
    if glab "$@" 2>"$err" </dev/null; then rm -f "$err"; return 0; fi
  elif GITLAB_OUT=$(glab "$@" 2>"$err" </dev/null); then
    rm -f "$err"
    return 0
  fi
  FORGE_WHY=$(gitlab_said "$err")
  if gitlab_signed_out "$err"; then
    FORGE_WHY="$FORGE_WHY: GitLab refused glab's sign-in. Sign glab in with: glab auth login"
  fi
  rm -f "$err"
  return 1
}

# One GraphQL call to GitLab, by `glab api graphql`: the query, then its
# variables, each as glab takes it, -f <name>=<text>, or -F <name>=@<file>
# for one read from a file. GitLab's answer goes into GITLAB_OUT. It fails
# with why in FORGE_WHY, glab's words, when glab fails, as when GitLab
# answers with an error, which glab prints as its words, or when the answer
# holds no data.
#   gitlab_query <query> [-f <name>=<text> | -F <name>=@<file>]...
gitlab_query() {
  local query=$1
  shift
  gitlab_glab api graphql --hostname "$GITLAB_HOST" -f "query=$query" "$@" || return 1
  if [ "$(jq -r '.data | type' <<< "$GITLAB_OUT" 2>/dev/null)" != object ]; then
    FORGE_WHY="GitLab's answer could not be read"
    return 1
  fi
}

# Why a project GitLab answered null for failed, as GITLAB_READ's missing.
#   gitlab_missing <path>
gitlab_missing() {
  FORGE_WHY="GitLab cannot find $1, or glab's sign-in cannot see it. Check the repo's path in its origin, or sign glab in with: glab auth login"
}

# Whether glab is signed in to gitlab.com, by `glab api user`, which GitLab
# refuses with 401 Unauthorized when glab has no token or GitLab refuses the
# one it has (forge_auth). FORGE_WHY is the first line glab said that is not
# blank, as "401 Unauthorized (HTTP 401)".
#   gitlab_auth
gitlab_auth() {
  local err
  FORGE_WHY=''
  err=$(mktemp) || { FORGE_WHY='could not make a file for what glab says'; return 1; }
  if glab api --hostname "$GITLAB_HOST" user >/dev/null 2>"$err" </dev/null; then
    rm -f "$err"
    return 0
  fi
  FORGE_WHY=$(gitlab_said "$err")
  rm -f "$err"
  return 1
}

# The default branch of a worktree's project on GitLab, its repository's
# rootRef, of the project its origin names (gitlab_repo), for
# forge_default.
#   gitlab_default <worktree>
gitlab_default() {
  FORGE_DEFAULT=''
  gitlab_repo "$1" || return 1
  gitlab_query 'query($p: ID!) { project(fullPath: $p) { repository { rootRef } } }' -f "p=$GITLAB_PATH" || return 1
  if [ "$(jq -r '.data.project | type' <<< "$GITLAB_OUT" 2>/dev/null)" != object ]; then
    gitlab_missing "$GITLAB_PATH"
    return 1
  fi
  FORGE_DEFAULT=$(jq -r '.data.project.repository.rootRef // empty | strings' <<< "$GITLAB_OUT" 2>/dev/null) ||
    FORGE_DEFAULT=''
  [ -n "$FORGE_DEFAULT" ] || { FORGE_WHY="GitLab gave no default branch for $GITLAB_PATH, as for a project with no commits"; return 1; }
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
  gitlab_query "query(\$p: ID!, \$b: String!) { project(fullPath: \$p) { mergeRequests(sourceBranches: [\$b],$state sort: CREATED_DESC, first: 1) { nodes { webUrl } } } }" \
    -f "p=$GITLAB_PATH" -f "b=$2" || return 1
  if [ "$(jq -r '.data.project | type' <<< "$GITLAB_OUT" 2>/dev/null)" != object ]; then
    gitlab_missing "$GITLAB_PATH"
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
#   gitlab_open <worktree> <base> <head> <title> <a file with the description>
gitlab_open() {
  local base=$2 head=$3 title=$4 body=$5 url path
  gitlab_newest "$1" "$head" open || return 1
  url=$FORGE_URL path=$GITLAB_PATH FORGE_URL=''
  if [ -n "$url" ]; then
    gitlab_pull "$url" || { FORGE_WHY="GitLab gave $url for the open merge request on $head, which is not a merge request's link"; return 1; }
    gitlab_query 'mutation($p: ID!, $i: String!, $t: String!, $b: String!, $d: String!) { mergeRequestUpdate(input: {projectPath: $p, iid: $i, title: $t, targetBranch: $b, description: $d}) { mergeRequest { webUrl } errors } }' \
      -f "p=$path" -f "i=$GITLAB_PULL_IID" -f "t=$title" -f "b=$base" -F "d=@$body" || return 1
    gitlab_changed mergeRequestUpdate || return 1
    FORGE_URL=$url
    return 0
  fi
  gitlab_query 'mutation($p: ID!, $s: String!, $b: String!, $t: String!, $d: String!) { mergeRequestCreate(input: {projectPath: $p, sourceBranch: $s, targetBranch: $b, title: $t, description: $d}) { mergeRequest { webUrl } errors } }' \
    -f "p=$path" -f "s=$head" -f "b=$base" -f "t=$title" -F "d=@$body" || return 1
  gitlab_changed mergeRequestCreate || return 1
  FORGE_URL=$(jq -r '.data.mergeRequestCreate.mergeRequest.webUrl // empty | strings' <<< "$GITLAB_OUT" 2>/dev/null) ||
    FORGE_URL=''
  gitlab_pull "$FORGE_URL" || { FORGE_URL=''; FORGE_WHY="GitLab opened a merge request on $head, but gave no link to it"; return 1; }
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
  gitlab_query 'query($p: ID!, $i: String!) { project(fullPath: $p) { mergeRequest(iid: $i) { webUrl title description targetBranch sourceBranch state conflicts commits { nodes { sha } } } } }' \
    -f "p=$GITLAB_PULL_PATH" -f "i=$GITLAB_PULL_IID" || return 1
  if [ "$(jq -r '.data.project | type' <<< "$GITLAB_OUT" 2>/dev/null)" != object ]; then
    gitlab_missing "$GITLAB_PULL_PATH"
    return 1
  fi
  if [ "$(jq -r '.data.project.mergeRequest | type' <<< "$GITLAB_OUT" 2>/dev/null)" != object ]; then
    FORGE_WHY="GitLab has no merge request $GITLAB_PULL_IID in $GITLAB_PULL_PATH that glab's sign-in can see"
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
# its project, named by its whole URL, so that its subgroups are read as
# GitLab has them (forge_diff).
#   gitlab_diff <URL>
gitlab_diff() {
  FORGE_WHY=''
  gitlab_pull "$1" || { FORGE_WHY="$1 is not a merge request on GitLab"; return 1; }
  gitlab_glab --print mr diff "$GITLAB_PULL_IID" --repo "https://$GITLAB_HOST/$GITLAB_PULL_PATH" --raw
}

# Close a merge request without merging it, by mergeRequestUpdate with
# state CLOSED, which deletes no branch (forge_close).
#   gitlab_close <URL>
gitlab_close() {
  FORGE_WHY=''
  gitlab_pull "$1" || { FORGE_WHY="$1 is not a merge request on GitLab"; return 1; }
  gitlab_query 'mutation($p: ID!, $i: String!) { mergeRequestUpdate(input: {projectPath: $p, iid: $i, state: CLOSED}) { mergeRequest { state } errors } }' \
    -f "p=$GITLAB_PULL_PATH" -f "i=$GITLAB_PULL_IID" || return 1
  gitlab_changed mergeRequestUpdate
}

# --- what later slices add ----------------------------------------------------

# `task answer`'s merge (forge_merge): it does not work on GitLab yet
# (LAB-428), so it merges nothing. answer_merge (asks.sh) refuses before it
# asks GitLab anything.
#   gitlab_merge <a folder> <id> <URL> <method> <head commit> [stacked]
gitlab_merge() {
  FORGE_MERGE_WHY="task answer's merge $GITLAB_NOT_YET, so merge on GitLab's own page"
  return 1
}

# Moving a merge request into another branch (forge_retarget), as the stack
# pass does for a stacked slice: stacked slices do not work on GitLab yet
# (LAB-429).
#   gitlab_retarget <URL> <the base branch>
gitlab_retarget() {
  FORGE_RETARGET_WHY="moving a merge request into another branch $GITLAB_NOT_YET"
  return 1
}

# The ref of a merge request's head for a fetch (forge_head_ref), which only
# the stack pass reads: stacked slices do not work on GitLab yet (LAB-429),
# so it prints nothing and fails.
#   gitlab_head_ref <URL>
gitlab_head_ref() { return 1; }

# Stacks of merge requests (forge_stacks): GitLab has no call that makes
# one, and stacked slices do not work on GitLab yet (LAB-429), so each way
# empties what it sets and fails, saying so.
#   gitlab_stacks of|below|add|unstack <a file> <URL> [...]
gitlab_stacks() {
  FORGE_STACK='' FORGE_BASE='' FORGE_BELOW='' FORGE_STACK_KEPT='' FORGE_STACK_REFUSED=0
  FORGE_STACK_WHY="stacked slices $GITLAB_NOT_YET"
  return 1
}

# The commit a merge request merged as (forge_merge_commit), which only `task
# replay` asks for: it does not work on GitLab yet (LAB-430).
#   gitlab_merge_commit <a file> <URL>
gitlab_merge_commit() {
  FORGE_MERGE_COMMIT=''
  FORGE_WHY="task replay $GITLAB_NOT_YET"
  return 1
}
