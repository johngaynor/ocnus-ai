# GitHub: a stand-in gh that answers from the files a case writes, those
# answers, and what ocnus's watch on the merges leaves. Sourced by
# test/run.sh.

# A stand-in for `gh`, for tests of ocnus's watch on the merges, and of
# an answer that merges a card's pull requests. It
# answers from the files the case writes for each repo, by its name, one
# answer per call that names the repo: the repo's Nth call gets
# $TMP/gh/<repo>/N.json, or the last answer there is, and a repo with no
# answers gets []. An answer is a list of pull requests (pr_answer). It
# answers `gh api graphql`, as `task merges` calls it, `gh auth status`, `gh
# repo view` and the `gh pr` commands that `ocnus pr` runs, below, and
# nothing else: each repository() of the query, by the
# owner, name and branch passed for it with -f, from the answers of the repo
# of that name: its pull requests on
# that branch, or on any branch when they name none (pr_on), newest first and
# as many as the query asks for. Each has its url, its state and its
# mergeable, and, only when the query asks for statusCheckRollup { state },
# what its checks came to: the answer's own statusCheckRollup, which is null
# for a pull request with no checks, or one still PENDING when the answer has
# none, and, when it asks for its contexts too, as the watch does, the
# answer's own checks as their nodes (pr_with_checks), or none. A pull
# request whose answer has a checksError gets null for them, and the whole
# answer an error at its statusCheckRollup with those words, after
# which gh exits 1, as it does when its token may not read the checks. When
# the query asks for baseRefName, each has its baseRefName, the answer's own
# (pr_base), else the repo's default branch, and its headRefOid, the
# answer's own, else head-of-PR_<repo>_<number>; and when it asks for
# defaultBranchRef { name }, the repo has it: what $TMP/gh/<repo>/default
# says, or main. A call counts once for each repo it names,
# however many times. With $TMP/gh/<repo>/N.missing, GitHub cannot find the
# repo at its Nth call: its part of the answer is null, with an error, and gh
# exits 1 once it has printed the answer, as it does.
# With $TMP/gh/<repo>/N.exit, the repo's Nth call fails with that code, as gh
# does when it cannot reach GitHub, saying what $TMP/gh/<repo>/N.err says, or
# that it could not connect, and the whole call fails. Each call goes on a
# line of gh-calls.log: graphql, then <owner>/<name>:<branch> for each
# repository() of the query, in its order.
#
# `gh auth status` says gh is signed in, unless $TMP/gh/signed-out is there
# (gh_signed_out), when it fails as gh does with no account signed in. `gh
# repo view <owner>/<name> --json defaultBranchRef --jq
# .defaultBranchRef.name` prints the repo's default branch, what
# $TMP/gh/<repo>/default says, or main, or fails as for a repo GitHub cannot
# find with $TMP/gh/<repo>/unknown (gh_repo_unknown). `gh pr list --repo
# <owner>/<name> --head <branch> --state all|open --limit 1 --json url --jq
# '.[0].url // empty'` prints the URL of the newest pull request of the
# repo's latest answer on that branch, an open one with open, or nothing. `gh
# pr create --repo <owner>/<name> --base --head --title --body-file` adds an
# OPEN pull request to every answer of the repo, numbered one after its
# highest, with that base, head, title and description, and prints its URL;
# with $TMP/gh/<repo>/create.err it fails, saying what that file says. `gh pr
# view <URL> --json <fields>` prints the fields asked for of the pull request
# of that URL in the repo's latest answer: its url, title, body,
# baseRefName, headRefName, state, mergeable and commits, a list of {oid}, of
# its own commits, else its headRefOid alone. `gh pr diff <URL>` prints what
# $TMP/gh/<repo>/<number>.diff says, and fails without it.
#
# The question of `ocnus pr checks`, `gh api graphql` with a
# pullRequest(number: $p) and its number as -F p=<number>, is logged as
# graphql checks <owner>/<name>#<number>, and answers the pull request of
# that number in the repo's latest answer: its url, its headRefOid, the
# answer's own, else head-of-PR_<repo>_<number>, and its statusCheckRollup,
# null for one whose answer's is null, else with the answer's own checks as
# its contexts' nodes (pr_with_checks). It fails as GitHub does for a number the
# answer does not have. `gh run view --job <job> --log-failed -R
# <owner>/<name>` prints what $TMP/gh/<repo>/job-<job>.log says
# (gh_job_log), and fails as gh does for a job GitHub does not have
# without it.
#
# `gh pr edit <URL>` with --base, --title or --body-file gives the pull
# request of that URL each one, as the stack pass moves one into another
# branch with --base once the one below has merged: it is logged as it is,
# and from then on every answer of its repo gives it that baseRefName, title
# or body. With $TMP/gh/<repo>/edit.err, it fails, saying what that file
# says. `gh pr close <URL>` closes the pull request of that URL without
# merging it, as the human does on GitHub, or an agent they had cancel a
# slice: it is logged as it is, and from then on every answer of its repo
# gives it as CLOSED. Its branch is left alone, and with anything more, as
# --delete-branch, it is not answered. Any other command is logged as it is,
# and fails, but for `gh api` with GitHub's REST API, below.
#
# `gh api` with a path, a --method, the headers and, for a body, --input -
# is GitHub's REST API, which the stack pass and `task answer` call for
# stacks on GitHub. It is logged as: rest <method> <path>, then the body, if
# any. Without the header X-GitHub-Api-Version: 2026-03-10, the one that has
# stacks, it fails as an endpoint GitHub does not know. It answers from the
# repo's latest answer, as a pull request's REST object: GET
# repos/<owner>/<repo>/pulls/<number>, and GET repos/<owner>/<repo>/pulls
# with head=<owner>:<branch>, state and per_page, newest first. Each has its
# number, html_url, state, open or closed, merged_at, base and head, its
# merge_commit_sha, the answer's own mergeCommitOid (pr_merge_commit), else
# null; and its stack, while it is in one, with the stack's number, size,
# position, from 1 at the bottom, and base. The stacks are the stand-in's own, in
# $TMP/gh-stacks/<repo>.json, which only a repo whose case turns stacks on
# has (gh_stacks_on): a list of {number, base, pulls}, the pull requests by
# number, bottom first. For another repo, a stack call is refused with 422,
# as GitHub refuses one where stacks are off. POST repos/<owner>/<repo>/stacks
# makes one of the pull requests given, bottom first, and POST
# repos/<owner>/<repo>/stacks/<number>/add puts those given on top of one,
# each checked as GitHub checks it: every pull request open and in no stack
# yet, and each going into the branch of the one below it. POST
# repos/<owner>/<repo>/stacks/<number>/unstack takes every pull request that
# has not merged off the stack, open or closed, as GitHub does: with one that
# has merged left in it, it answers the stack as it is then, and with none
# left the stack is gone, and it answers 204, with nothing. While
# $TMP/gh-stacks/<repo>.busy is there, the next one is refused with 409, as
# while another request changes the stack, and the file goes.
#
# PUT repos/<owner>/<repo>/pulls/<number>/merge-async is GitHub's
# asynchronous merge, with the sha, merge_method and merge_action given: it
# answers 202, pending, with a uuid, or 400 for a pull request that is not
# open; and GET .../merge-async/<uuid> answers what came of it. That is
# pending for the first looks that $TMP/gh-stacks/<repo>.async says, 1 when
# it says none, then what its second word says: merged, the default, which
# marks the pull request MERGED in every answer of its repo, and every open
# one below it in its stack too; enqueued, which leaves it open, as a merge
# queue does; or failed, with the words after it (gh_merge_async). A head
# commit that is not the one given fails it, as a push since does.
#
# The watch's query asks for each pull request's mergeStateStatus too: the
# answer's own (pr_merge_state), else DIRTY for one in conflict and CLEAN
# for any other, so that a pull request is behind its default branch only
# where the case says BEHIND.
#
# PUT repos/<owner>/<repo>/pulls/<number>/update-branch is GitHub's Update
# branch: on the repo's bare origin, $HOME/Dev/<repo>.origin.git, the pull
# request's base branch is merged into its head branch, its headRefName,
# with a merge commit, as GitHub makes one, and pushed; it answers 202 with
# GitHub's message, and from then on every answer of its repo gives the pull
# request the mergeStateStatus BLOCKED, as while its checks run again. It is
# refused with 422 when the expected_head_sha given is not the branch's
# commit on the origin, for a merge that conflicts, for a pull request that
# is not open, and with what $TMP/gh/<repo>/update.err says while that file
# is there (gh_update_refused).
#
# A query that asks for squashMergeAllowed, or for viewerDefaultMergeMethod
# as `task answer` asked before LAB-578, is the one `task answer` makes
# before it merges, as ocnus's watch does in a space with auto merge on. It
# is answered the same way, and logged as graphql mergeable, then its repos.
# Each pull request then has an id, PR_<repo>_<number>, from its URL; its
# mergeStateStatus, the answer's own (pr_merge_state), else DIRTY for one in
# conflict and CLEAN for any other; and its headRefOid, the answer's own,
# else head-of-<id>; and, when the query asks for them, its baseRefName, the
# answer's own (pr_base), else the repo's default branch, and what its checks
# came to, as for the watch's query above. Each repo has its
# viewerDefaultMergeMethod, when the query asks for it: what
# $TMP/gh/<repo>/method says (gh_method), or MERGE; and its squashMergeAllowed,
# when the query asks for it: false with $TMP/gh/<repo>/no-squash
# (gh_no_squash), or true.
#
# A mergePullRequest mutation merges one pull request, named by that id, and
# is logged as: graphql merge <id> <method> <head commit>. From then on,
# every answer of its repo shows it as MERGED. It is refused, as GitHub
# refuses one, with gh exiting 1, when the head commit given is not the pull
# request's, when the pull request is not open, or with what
# $TMP/gh/<repo>/merge.err says while that file is there (gh_merge_refused).
# With $TMP/gh/<repo>/merge.queued, GitHub takes the merge and the pull
# request stays open, as in a repo with a merge queue. With
# $TMP/gh/<repo>/merge.head, the pull request's head commit is what that file
# says by the time of the merge, as after a push since GitHub was asked
# (gh_head_moved). The text of every query and mutation goes on a line of
# gh-queries.log.
stub_gh() {
  mkdir -p "$TMP/gh"
  { printf '#!/usr/bin/env bash\nTMP=%q\n' "$TMP"; cat <<'EOF'
# The number of this call that names the repo $1, counted in its folder.
next_call() {
  local d=$TMP/gh/$1 n
  mkdir -p "$d"
  n=$(( $(cat "$d/count" 2>/dev/null || echo 0) + 1 ))
  echo "$n" > "$d/count"
  echo "$n"
}
# Fail as gh does when the case says the repo $1's call $2 fails.
fail_at() {
  local d=$TMP/gh/$1
  [ -f "$d/$2.exit" ] || return 0
  if [ -f "$d/$2.err" ]; then cat "$d/$2.err" >&2; else echo 'error connecting to api.github.com' >&2; fi
  exit "$(cat "$d/$2.exit")"
}
# The repo $1's answer at its call $2, or [].
answer_at() {
  local d=$TMP/gh/$1 n=$2
  while [ ! -f "$d/$n.json" ] && [ "$n" -gt 1 ]; do n=$((n - 1)); done
  if [ -f "$d/$n.json" ]; then cat "$d/$n.json"; else echo '[]'; fi
}

# The pull requests of the repo $1 now: its latest answer, as `gh api` has it.
latest() { answer_at "$1" "$(cat "$TMP/gh/$1/count" 2>/dev/null || echo 1)"; }
# Change every answer of the repo $1 by the jq program $2, given its
# arguments after it, or start its first answer from [] when it has none.
change() {
  local repo=$1 prog=$2 f
  shift 2
  mkdir -p "$TMP/gh/$repo"
  [ -n "$(ls "$TMP/gh/$repo"/*.json 2>/dev/null)" ] || echo '[]' > "$TMP/gh/$repo/1.json"
  for f in "$TMP/gh/$repo"/*.json; do
    jq -c "$@" "$prog" "$f" > "$f.new" && mv "$f.new" "$f"
  done
}
# The repo of a pull request's URL, by its name.
repo_of() { local r=${1%/pull/*}; printf '%s' "${r##*/}"; }

# gh auth status: signed in, unless the case said gh is signed out.
if [ "${1:-} ${2:-}" = 'auth status' ]; then
  printf '%s\n' "$*" >> "$TMP/gh-calls.log"
  if [ -f "$TMP/gh/signed-out" ]; then
    echo 'You are not logged into any GitHub hosts. To log in, run: gh auth login' >&2
    exit 1
  fi
  printf '%s\n' github.com '  Logged in to github.com account acme (keyring)'
  exit 0
fi

# gh repo view <owner>/<name> --json defaultBranchRef --jq .defaultBranchRef.name
if [ "${1:-} ${2:-}" = 'repo view' ] && [ "$#" = 7 ] && [ "$4 $5 $6" = '--json defaultBranchRef --jq' ]; then
  printf '%s\n' "$*" >> "$TMP/gh-calls.log"
  repo=${3##*/}
  if [ -f "$TMP/gh/$repo/unknown" ]; then
    echo "GraphQL: Could not resolve to a Repository with the name '$3'. (repository)" >&2
    exit 1
  fi
  cat "$TMP/gh/$repo/default" 2>/dev/null || echo main
  exit 0
fi

# gh pr list --repo <owner>/<name> --head <branch> --state all|open --limit 1
# --json url --jq '.[0].url // empty': the newest from that branch.
if [ "${1:-} ${2:-}" = 'pr list' ] && [ "$#" = 14 ] && [ "$3 $5 $7 $9 ${11} ${13}" = '--repo --head --state --limit --json --jq' ]; then
  printf '%s\n' "$*" >> "$TMP/gh-calls.log"
  latest "${4##*/}" | jq -r --arg b "$6" --arg s "$8" '[.[] | select((.headRefName // $b) == $b)
      | select($s == "all" or .state == "OPEN")] | sort_by(.createdAt // "") | reverse | .[0].url // empty'
  exit 0
fi

# gh pr create --repo <owner>/<name> --base <branch> --head <branch> --title
# <title> --body-file <file>: a new open pull request, the repo's next number.
if [ "${1:-} ${2:-}" = 'pr create' ]; then
  printf '%s\n' "$*" >> "$TMP/gh-calls.log"
  shift 2
  owner='' repo='' base='' head='' title='' body=''
  while [ $# -gt 0 ]; do
    case $1 in
      --repo) owner=${2%%/*} repo=${2##*/} ;;
      --base) base=$2 ;;
      --head) head=$2 ;;
      --title) title=$2 ;;
      --body-file) body=$(cat "$2") || exit 1 ;;
      *) echo "gh stand-in: pr create cannot read $1" >&2; exit 2 ;;
    esac
    shift 2
  done
  if [ -f "$TMP/gh/$repo/create.err" ]; then cat "$TMP/gh/$repo/create.err" >&2; exit 1; fi
  n=$(latest "$repo" | jq '[.[].url | capture("/pull/(?<n>[0-9]+)$").n | tonumber] | (max // 0) + 1')
  url=https://github.com/$owner/$repo/pull/$n
  change "$repo" '. + [{url: $u, state: "OPEN", mergeable: "MERGEABLE", createdAt: (now | todate),
      baseRefName: $b, headRefName: $h, title: $t, body: $d}]' \
    --arg u "$url" --arg b "$base" --arg h "$head" --arg t "$title" --arg d "$body"
  printf '%s\n' "$url"
  exit 0
fi

# gh pr edit <URL> [--title <title>] [--body-file <file>] [--base <branch>]:
# the pull request of that URL gets each that is given. With
# $TMP/gh/<repo>/edit.err, it fails, saying what that file says.
if [ "${1:-} ${2:-}" = 'pr edit' ] && [ "$#" -ge 5 ]; then
  printf '%s\n' "$*" >> "$TMP/gh-calls.log"
  url=$3
  shift 3
  set_to='{}'
  while [ $# -gt 0 ]; do
    case $1 in
      --base) set_to=$(jq -c --arg v "$2" '. + {baseRefName: $v}' <<< "$set_to") ;;
      --title) set_to=$(jq -c --arg v "$2" '. + {title: $v}' <<< "$set_to") ;;
      --body-file) set_to=$(jq -c --arg v "$(cat "$2")" '. + {body: $v}' <<< "$set_to") ;;
      *) echo "gh stand-in: pr edit cannot read $1" >&2; exit 2 ;;
    esac
    shift 2
  done
  repo=$(repo_of "$url")
  if [ -f "$TMP/gh/$repo/edit.err" ]; then cat "$TMP/gh/$repo/edit.err" >&2; exit 1; fi
  for f in "$TMP/gh/$repo"/*.json; do
    [ -f "$f" ] || continue
    jq -c --arg u "$url" --argjson s "$set_to" 'map(if .url == $u then . + $s else . end)' "$f" > "$f.new" &&
      mv "$f.new" "$f"
  done
  printf '%s\n' "$url"
  exit 0
fi

# gh pr view <URL> --json <fields>: the fields asked for of the pull request
# of that URL, from the repo's latest answer.
if [ "${1:-} ${2:-}" = 'pr view' ] && [ "$#" = 5 ] && [ "$4" = --json ]; then
  printf '%s\n' "$*" >> "$TMP/gh-calls.log"
  repo=$(repo_of "$3")
  pr=$(latest "$repo" | jq -c --arg u "$3" 'first(.[] | select(.url == $u)) // empty')
  if [ -z "$pr" ]; then
    echo "GraphQL: Could not resolve to a PullRequest with the number of ${3##*/}. (repository.pullRequest)" >&2
    exit 1
  fi
  default=$(cat "$TMP/gh/$repo/default" 2>/dev/null || echo main)
  jq -c --arg d "$default" --arg id "PR_${repo}_${3##*/}" --arg want "$5" \
    '{url, title: (.title // ""), body: (.body // ""), baseRefName: (.baseRefName // $d),
      headRefName: (.headRefName // ""), state, mergeable: (.mergeable // "MERGEABLE"),
      commits: (.commits // [.headRefOid // ("head-of-" + $id)] | map({oid: .}))}
    | with_entries(select(.key as $k | $want | split(",") | index($k)))' <<< "$pr"
  exit 0
fi

# gh run view --job <job> --log-failed -R <owner>/<name>: the log of the
# job's steps that failed.
if [ "${1:-} ${2:-}" = 'run view' ] && [ "$#" = 7 ] && [ "$3 $5 $6" = '--job --log-failed -R' ]; then
  printf '%s\n' "$*" >> "$TMP/gh-calls.log"
  f=$TMP/gh/${7##*/}/job-$4.log
  [ -f "$f" ] || { echo "failed to get run log: HTTP 404: Not Found" >&2; exit 1; }
  cat "$f"
  exit 0
fi

# gh pr diff <URL>: what $TMP/gh/<repo>/<number>.diff says.
if [ "${1:-} ${2:-}" = 'pr diff' ] && [ "$#" = 3 ]; then
  printf '%s\n' "$*" >> "$TMP/gh-calls.log"
  f=$TMP/gh/$(repo_of "$3")/${3##*/}.diff
  if [ ! -f "$f" ]; then
    echo "GraphQL: Could not resolve to a PullRequest with the number of ${3##*/}. (repository.pullRequest)" >&2
    exit 1
  fi
  cat "$f"
  exit 0
fi

# gh pr close <URL>: the pull request is closed without merging, and its
# branch is kept.
if [ "${1:-} ${2:-}" = 'pr close' ] && [ "$#" = 3 ]; then
  printf '%s\n' "$*" >> "$TMP/gh-calls.log"
  url=$3
  repo=${url%/pull/*} repo=${repo##*/}
  d=$TMP/gh/$repo
  for f in "$d"/*.json; do
    [ -f "$f" ] || continue
    jq -c --arg u "$url" 'map(if .url == $u and .state == "OPEN" then .state = "CLOSED" else . end)' "$f" > "$f.new" &&
      mv "$f.new" "$f"
  done
  exit 0
fi

# gh api <path>, with --method, -H and --input -: GitHub's REST API.
if [ "${1:-}" = api ] && [ "${2:-}" != graphql ]; then
  shift
  method=GET path='' input='' version='' body=''
  while [ $# -gt 0 ]; do
    case $1 in
      --method | -X) method=$2; shift 2 ;;
      -H | --header)
        case $2 in 'X-GitHub-Api-Version: '*) version=${2#*: } ;; esac
        shift 2
        ;;
      --input) input=$2; shift 2 ;;
      -*) echo "gh stand-in: cannot read $1" >&2; exit 2 ;;
      *) path=$1; shift ;;
    esac
  done
  [ "$input" != - ] || body=$(cat)
  printf 'rest %s %s%s\n' "$method" "$path" "${body:+ $body}" >> "$TMP/gh-calls.log"
  # Fail as gh does when GitHub answers with an error: GitHub's answer, then
  # its message and the status on stderr, and exit 1.
  rest_error() {
    jq -cn --arg m "$2" --arg s "$1" '{message: $m, status: $s}'
    printf 'gh: %s (HTTP %s)\n' "$2" "$1" >&2
    exit 1
  }
  [ "$version" = 2026-03-10 ] || rest_error 404 'Not Found'
  re='^repos/([^/]+)/([^/?]+)/(.*)$'
  [[ $path =~ $re ]] || rest_error 404 'Not Found'
  owner=${BASH_REMATCH[1]} repo=${BASH_REMATCH[2]} rest=${BASH_REMATCH[3]}
  d=$TMP/gh/$repo stacks=$TMP/gh-stacks/$repo.json
  default=$(cat "$d/default" 2>/dev/null || echo main)
  prs=$(answer_at "$repo" "$(cat "$d/count" 2>/dev/null || echo 1)")
  all='[]'
  [ ! -f "$stacks" ] || all=$(cat "$stacks")
  # A pull request of the answer as GitHub's REST API gives it.
  rest_pr='def rest:
    (.url | capture("/pull/(?<n>[0-9]+)$").n | tonumber) as $n
    | ([$all[] | select(any(.pulls[]; . == $n))] | first) as $s
    | {number: $n, html_url: .url, state: (if .state == "OPEN" then "open" else "closed" end),
       merged_at: (if .state == "MERGED" then (.createdAt // "2026-01-01T00:00:00Z") else null end),
       draft: false, base: {ref: (.baseRefName // $default)}, merge_commit_sha: (.mergeCommitOid // null),
       head: {ref: (.headRefName // ""), sha: (.headRefOid // "head-of-PR_\($repo)_\($n)")}}
      + (if $s == null then {} else
          {stack: {id: (1000 + $s.number), number: $s.number, size: ($s.pulls | length),
            position: (($s.pulls | index($n)) + 1), base: {ref: $s.base, sha: "-"}}} end);
    def pr($n): first($prs[] | select(.url | endswith("/pull/\($n)"))) // null;'
  # Mark the pull requests numbered in the JSON list given MERGED, in every
  # answer of the repo.
  merged() {
    local f
    for f in "$d"/*.json; do
      [ -f "$f" ] || continue
      jq -c --argjson ns "$1" 'map(. as $pr
          | if any($ns[]; . as $n | $pr.url | endswith("/pull/\($n)")) then .state = "MERGED" else . end)' \
        "$f" > "$f.new" && mv "$f.new" "$f"
    done
  }
  jqr() {
    jq -cn --argjson prs "$prs" --argjson all "$all" --arg default "$default" --arg repo "$repo" "$@"
  }
  re_pull='^pulls/([0-9]+)$' re_list='^pulls[?](.*)$' re_stack='^stacks(/([0-9]+)/add)?$'
  re_unstack='^stacks/([0-9]+)/unstack$'
  re_async='^pulls/([0-9]+)/merge-async$' re_result='^pulls/([0-9]+)/merge-async/([^/]+)$'
  re_update='^pulls/([0-9]+)/update-branch$'
  if [ "$method" = PUT ] && [[ $rest =~ $re_update ]]; then
    n=${BASH_REMATCH[1]}
    pr=$(jqr --argjson n "$n" "$rest_pr pr(\$n) | if . == null then empty else rest end")
    [ -n "$pr" ] || rest_error 404 'Not Found'
    [ "$(printf '%s' "$pr" | jq -r .state)" = open ] || rest_error 422 'Validation Failed: the pull request is closed'
    [ ! -f "$d/update.err" ] || rest_error 422 "$(cat "$d/update.err")"
    b=${body:-'{}'}
    sha=$(printf '%s' "$b" | jq -r '.expected_head_sha // empty')
    branch=$(printf '%s' "$pr" | jq -r .head.ref) base=$(printf '%s' "$pr" | jq -r .base.ref)
    origin=$HOME/Dev/$repo.origin.git
    head=$(git --git-dir="$origin" rev-parse -q --verify "refs/heads/$branch^{commit}" 2>/dev/null) ||
      rest_error 422 "Validation Failed: there is no branch $branch"
    [ -z "$sha" ] || [ "$sha" = "$head" ] || rest_error 422 "expected head sha didn't match current head ref."
    work=$TMP/gh-update
    rm -rf "$work"
    git clone -q "$origin" "$work" && git -C "$work" checkout -q "$branch" || rest_error 500 'Server Error'
    if ! git -C "$work" -c user.name=GitHub -c user.email=noreply@github.com \
      merge -q --no-ff -m "Merge branch '$base' into $branch" "origin/$base" >/dev/null 2>&1; then
      rm -rf "$work"
      rest_error 422 'merge conflict between base and head'
    fi
    git -C "$work" push -q origin "$branch" 2>/dev/null || rest_error 500 'Server Error'
    rm -rf "$work"
    url=$(printf '%s' "$pr" | jq -r .html_url)
    for f in "$d"/*.json; do
      [ -f "$f" ] || continue
      jq -c --arg u "$url" 'map(if .url == $u then .mergeStateStatus = "BLOCKED" else . end)' "$f" > "$f.new" &&
        mv "$f.new" "$f"
    done
    jq -cn --arg u "$url" '{message: "Updating pull request branch.", url: $u}'
    exit 0
  fi
  if [ "$method" = GET ] && [[ $rest =~ $re_pull ]]; then
    out=$(jqr --argjson n "${BASH_REMATCH[1]}" "$rest_pr pr(\$n) | if . == null then empty else rest end")
    [ -n "$out" ] || rest_error 404 'Not Found'
    printf '%s\n' "$out"
    exit 0
  fi
  if [ "$method" = GET ] && [[ $rest =~ $re_list ]]; then
    head='' state=open per=30
    IFS='&' read -r -a params <<< "${BASH_REMATCH[1]}"
    for p in "${params[@]}"; do
      case $p in
        head=*) head=${p#head=} ;;
        state=*) state=${p#state=} ;;
        per_page=*) per=${p#per_page=} ;;
      esac
    done
    jqr --arg b "${head#*:}" --arg state "$state" --argjson per "$per" "$rest_pr"'
      [$prs[] | select(($b == "" or (.headRefName // $b) == $b)
          and ($state == "all" or ($state == "open") == (.state == "OPEN")))]
      | sort_by(.createdAt) | reverse | .[:$per] | map(rest)'
    exit 0
  fi
  if [ "$method" = POST ] && [[ $rest =~ $re_stack ]]; then
    s=${BASH_REMATCH[2]:-null} top=null
    [ -f "$stacks" ] || rest_error 422 'Stacked pull requests are not enabled for this repository'
    if [ -f "$TMP/gh-stacks/$repo.busy" ]; then
      rm -f "$TMP/gh-stacks/$repo.busy"
      rest_error 409 'The stack is being modified by another request'
    fi
    ns=$(printf '%s' "$body" | jq -c '.pull_requests // empty' 2>/dev/null) || ns=''
    [ -n "$ns" ] || rest_error 422 'Validation Failed'
    if [ "$s" != null ]; then
      top=$(jqr --argjson s "$s" 'first($all[] | select(.number == $s) | .pulls[-1]) // empty')
      [ -n "$top" ] || rest_error 404 'Not Found'
    fi
    # Why GitHub would refuse it, or nothing.
    why=$(jqr --argjson ns "$ns" --argjson top "$top" "$rest_pr"'
      ([if $top == null then empty else $top end] + $ns) as $chain
      | if ($top == null and ($ns | length) < 2) then "Validation Failed: a stack needs two pull requests or more"
        elif any($ns[]; pr(.) == null) then "Validation Failed: a pull request does not exist"
        elif any($ns[]; pr(.).state != "OPEN") then "Validation Failed: a pull request is not open"
        elif any($ns[]; . as $n | any($all[]; any(.pulls[]; . == $n))) then "Validation Failed: a pull request is in a stack already"
        elif any(range(1; $chain | length); (pr($chain[.]) | rest | .base.ref) != (pr($chain[. - 1]) | rest | .head.ref))
          then "Validation Failed: each pull request must go into the branch of the one below it"
        else empty end')
    [ -z "$why" ] || rest_error 422 "$why"
    if [ "$s" = null ]; then
      all=$(jqr --argjson ns "$ns" "$rest_pr"'
        $all + [{number: (([$all[].number] | max // 0) + 1), base: (pr($ns[0]) | rest | .base.ref), pulls: $ns}]')
      s=$(printf '%s' "$all" | jq '.[-1].number')
    else
      all=$(jqr --argjson ns "$ns" --argjson s "$s" '$all | map(if .number == $s then .pulls += $ns else . end)')
    fi
    printf '%s\n' "$all" > "$stacks"
    jqr --argjson s "$s" "$rest_pr"'
      first($all[] | select(.number == $s)) as $st
      | {id: (1000 + $s), number: $s, node_id: "S_\($s)", base: {ref: $st.base}, open: true,
         pull_requests: [$st.pulls[] | pr(.) | rest | {number, html_url, state, merged_at, draft, head, base}]}'
    exit 0
  fi
  if [ "$method" = POST ] && [[ $rest =~ $re_unstack ]]; then
    s=${BASH_REMATCH[1]}
    [ -f "$stacks" ] || rest_error 422 'Stacked pull requests are not enabled for this repository'
    if [ -f "$TMP/gh-stacks/$repo.busy" ]; then
      rm -f "$TMP/gh-stacks/$repo.busy"
      rest_error 409 'The stack is being modified by another request'
    fi
    [ -n "$(jqr --argjson s "$s" 'first($all[] | select(.number == $s)) // empty')" ] || rest_error 404 'Not Found'
    # Only a pull request that has merged stays, and a stack with none is gone.
    all=$(jqr --argjson s "$s" "$rest_pr"'
      [$all[] | if .number != $s then .
        else .pulls |= map(select(. as $n | pr($n) != null and pr($n).state == "MERGED")) end
        | select((.pulls | length) > 0)]')
    printf '%s\n' "$all" > "$stacks"
    jqr --argjson s "$s" "$rest_pr"'
      first($all[] | select(.number == $s)) // empty
      | . as $st
      | {id: (1000 + $s), number: $s, node_id: "S_\($s)", base: {ref: $st.base}, open: true,
         pull_requests: [$st.pulls[] | pr(.) | rest | {number, html_url, state, merged_at, draft, head, base}]}'
    exit 0
  fi
  if [ "$method" = PUT ] && [[ $rest =~ $re_async ]]; then
    n=${BASH_REMATCH[1]}
    pr=$(jqr --argjson n "$n" "$rest_pr pr(\$n) | if . == null then empty else rest end")
    [ -n "$pr" ] || rest_error 404 'Not Found'
    [ "$(printf '%s' "$pr" | jq -r .state)" = open ] || rest_error 400 'Pull request is not mergeable: it is closed'
    b=${body:-'{}'}
    sha=$(printf '%s' "$b" | jq -r '.sha // empty')
    mkdir -p "$TMP/gh-async"
    uuid=uuid-$repo-$n
    printf '%s %s %s %s\n' "$repo" "$n" "${sha:--}" "$(printf '%s' "$pr" | jq -r .head.sha)" > "$TMP/gh-async/$uuid"
    jq -cn --arg u "$uuid" --arg sha "$sha" --argjson b "$b" \
      '{status: "pending", details: {message: "The merge was requested", uuid: $u,
        merge_method: ($b.merge_method // "default"), merge_action: ($b.merge_action // "default"), expected_head_sha: $sha}}'
    exit 0
  fi
  if [ "$method" = GET ] && [[ $rest =~ $re_result ]]; then
    uuid=${BASH_REMATCH[2]}
    [ -f "$TMP/gh-async/$uuid" ] || rest_error 404 'Not Found'
    read -r _ n sha head < "$TMP/gh-async/$uuid"
    looks=1 result=merged words=''
    [ ! -f "$TMP/gh-stacks/$repo.async" ] || read -r looks result words < "$TMP/gh-stacks/$repo.async"
    seen=$(( $(cat "$TMP/gh-async/$uuid.looks" 2>/dev/null || echo 0) + 1 ))
    echo "$seen" > "$TMP/gh-async/$uuid.looks"
    if [ "$seen" -le "${looks:-1}" ]; then
      jq -cn --arg u "$uuid" '{status: "pending", details: {message: "The merge is under way", uuid: $u}}'
      exit 0
    fi
    if [ "$sha" != - ] && [ "$sha" != "$head" ]; then
      result=failed words='Head branch was modified. Review and try the merge again.'
    fi
    case ${result:-merged} in
      merged)
        # It, and every open pull request below it in its stack.
        merged "$(jqr --argjson n "$n" "$rest_pr"'
          (first($all[] | select(any(.pulls[]; . == $n)) | .pulls) // [$n]) as $pulls
          | [$pulls[:($pulls | index($n)) + 1][] | select(pr(.) != null and pr(.).state == "OPEN")]')"
        jq -cn --arg n "$n" '{status: "merged", details: {message: "The pull request was merged", sha: ("merge-of-" + $n)}}'
        ;;
      enqueued) jq -cn '{status: "enqueued", details: {message: "The pull request was added to the merge queue"}}' ;;
      *) jq -cn --arg m "$words" '{status: "failed", details: {message: $m}}' ;;
    esac
    exit 0
  fi
  rest_error 404 'Not Found'
fi

if [ "${1:-} ${2:-}" != 'api graphql' ]; then
  printf '%s\n' "$*" >> "$TMP/gh-calls.log"
  echo "gh stand-in: answers only gh api, auth status, repo view and the pr commands above, not: $*" >&2
  exit 2
fi

# gh api graphql -f query=<query> -f <variable>=<value>... -F <variable>=<number>...
shift 2
query=''
while [ $# -gt 0 ]; do
  { [ "$1" = -f ] || [ "$1" = -F ]; } && [ $# -ge 2 ] || { echo "gh stand-in: cannot read $*" >&2; exit 2; }
  k=${2%%=*} v=${2#*=}
  shift 2
  if [ "$k" = query ]; then query=$v; continue; fi
  [[ $k =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]] || { echo "gh stand-in: bad variable $k" >&2; exit 2; }
  printf -v "var_$k" '%s' "$v"
done
printf '%s\n' "$query" >> "$TMP/gh-queries.log"
# A merge of one pull request, whose id, method and head commit are variables.
re='mergePullRequest\(input: \{pullRequestId: \$([A-Za-z0-9_]+), mergeMethod: \$([A-Za-z0-9_]+), expectedHeadOid: \$([A-Za-z0-9_]+)\}\)'
if [[ $query =~ $re ]]; then
  iv=var_${BASH_REMATCH[1]} mv=var_${BASH_REMATCH[2]} ov=var_${BASH_REMATCH[3]}
  id=${!iv-} method=${!mv-} oid=${!ov-}
  printf 'graphql merge %s %s %s\n' "$id" "$method" "$oid" >> "$TMP/gh-calls.log"
  repo=${id#PR_} number=${id##*_}
  repo=${repo%_*}
  d=$TMP/gh/$repo
  # Refuse the merge with GitHub's words, as gh does: the answer, then exit 1.
  refuse() {
    jq -cn --arg m "$1" '{data: {mergePullRequest: null},
      errors: [{type: "UNPROCESSABLE", path: ["mergePullRequest"], message: $m}]}'
    echo "gh: $1" >&2
    exit 1
  }
  [ ! -f "$d/merge.err" ] || refuse "$(cat "$d/merge.err")"
  pr=$(answer_at "$repo" "$(cat "$d/count" 2>/dev/null || echo 1)" |
    jq -c --arg n "$number" 'first(.[] | select(.url | endswith("/pull/" + $n))) // empty')
  [ -n "$pr" ] || refuse "Could not resolve to a node with the global id of '$id'"
  [ "$(printf '%s' "$pr" | jq -r '.state')" = OPEN ] || refuse 'Pull Request is not mergeable'
  head=$(cat "$d/merge.head" 2>/dev/null) ||
    head=$(printf '%s' "$pr" | jq -r --arg id "$id" '.headRefOid // ("head-of-" + $id)')
  [ "$oid" = "$head" ] || refuse 'Head branch was modified. Review and try the merge again.'
  state=OPEN
  if [ ! -f "$d/merge.queued" ]; then
    state=MERGED
    for f in "$d"/*.json; do
      jq -c --arg n "$number" 'map(if (.url | endswith("/pull/" + $n)) then .state = "MERGED" else . end)' "$f" > "$f.new" &&
        mv "$f.new" "$f"
    done
  fi
  printf '%s' "$pr" | jq -c --arg s "$state" '{data: {mergePullRequest: {pullRequest: {url: .url, state: $s}}}}'
  exit 0
fi

# The checks on one pull request's head, as `ocnus pr checks` asks for them.
re='pullRequest\(number: \$([A-Za-z0-9_]+)\)'
if [[ $query =~ $re ]]; then
  pv=var_${BASH_REMATCH[1]}
  number=${!pv-}
  re='repository\(owner: \$([A-Za-z0-9_]+), name: \$([A-Za-z0-9_]+)\)'
  [[ $query =~ $re ]] || { echo "gh stand-in: cannot answer: $query" >&2; exit 2; }
  ov=var_${BASH_REMATCH[1]} nv=var_${BASH_REMATCH[2]}
  owner=${!ov-} repo=${!nv-}
  printf 'graphql checks %s/%s#%s\n' "$owner" "$repo" "$number" >> "$TMP/gh-calls.log"
  pr=$(latest "$repo" | jq -c --arg n "$number" 'first(.[] | select(.url | endswith("/pull/" + $n))) // empty')
  if [ -z "$pr" ]; then
    jq -cn --arg n "$number" '{data: {repository: {pullRequest: null}},
      errors: [{type: "NOT_FOUND", path: ["repository", "pullRequest"],
        message: "Could not resolve to a PullRequest with the number of \($n)."}]}'
    echo "GraphQL: Could not resolve to a PullRequest with the number of $number. (repository.pullRequest)" >&2
    exit 1
  fi
  jq -c --arg id "PR_${repo}_$number" '{data: {repository: {pullRequest: {url, headRefOid: (.headRefOid // ("head-of-" + $id)),
      statusCheckRollup: (if has("statusCheckRollup") and .statusCheckRollup == null then null
        else {contexts: {nodes: (.checks // [])}} end)}}}}' <<< "$pr"
  exit 0
fi

# Whether the query asks what a merge needs, as `task answer` does, or each
# pull request's mergeStateStatus, as the watch does too.
mergeable=0 states=false defaults_method=false squash_allowed=false
case $query in *viewerDefaultMergeMethod*) mergeable=1 defaults_method=true ;; esac
case $query in *squashMergeAllowed*) mergeable=1 squash_allowed=true ;; esac
case $query in *mergeStateStatus*) states=true ;; esac
first=null order=''
re='first: ([0-9]+)'
[[ $query =~ $re ]] && first=${BASH_REMATCH[1]}
re='orderBy: \{field: CREATED_AT, direction: (ASC|DESC)\}'
[[ $query =~ $re ]] && order=${BASH_REMATCH[1]}
rollup=false contexts=false
re='statusCheckRollup \{ state'
[[ $query =~ $re ]] && rollup=true
case $query in *'statusCheckRollup { state contexts('*) contexts=true ;; esac
# Whether it asks for each pull request's base and head, and for the repo's
# default branch, as ocnus's watch does.
bases=false defaults=false
case $query in *baseRefName*) bases=true ;; esac
case $query in *'defaultBranchRef { name }'*) defaults=true ;; esac
re='([A-Za-z0-9_]+): repository\(owner: \$([A-Za-z0-9_]+), name: \$([A-Za-z0-9_]+)\) \{ pullRequests\(headRefName: \$([A-Za-z0-9_]+)'
aliases=() owners=() names=() branches=() rest=$query
while [[ $rest =~ $re ]]; do
  ov=var_${BASH_REMATCH[2]} nv=var_${BASH_REMATCH[3]} bv=var_${BASH_REMATCH[4]}
  aliases+=("${BASH_REMATCH[1]}") owners+=("${!ov}") names+=("${!nv}") branches+=("${!bv}")
  rest=${rest#*"${BASH_REMATCH[0]}"}
done
log=graphql
[ "$mergeable" = 0 ] || log='graphql mergeable'
for ((i = 0; i < ${#aliases[@]}; i++)); do log="$log ${owners[i]}/${names[i]}:${branches[i]}"; done
printf '%s\n' "$log" >> "$TMP/gh-calls.log"
# Each repo named counts this call once; then any of them may fail it.
repos=() calls=()
for name in "${names[@]}"; do
  case " ${repos[*]-} " in *" $name "*) continue ;; esac
  repos+=("$name") calls+=("$(next_call "$name")")
done
for ((i = 0; i < ${#repos[@]}; i++)); do fail_at "${repos[i]}" "${calls[i]}"; done
entries=()
for ((i = 0; i < ${#aliases[@]}; i++)); do
  for ((j = 0; j < ${#repos[@]}; j++)); do [ "${repos[j]}" != "${names[i]}" ] || n=${calls[j]}; done
  if [ -f "$TMP/gh/${names[i]}/$n.missing" ]; then
    entries+=("$(jq -cn --arg a "${aliases[i]}" --arg r "${owners[i]}/${names[i]}" \
      '{alias: $a, data: null,
        error: {type: "NOT_FOUND", path: [$a], message: "Could not resolve to a Repository with the name \u0027\($r)\u0027."}}')")
    continue
  fi
  method=$(cat "$TMP/gh/${names[i]}/method" 2>/dev/null || echo MERGE)
  squash=true
  [ ! -f "$TMP/gh/${names[i]}/no-squash" ] || squash=false
  default=$(cat "$TMP/gh/${names[i]}/default" 2>/dev/null || echo main)
  entries+=("$(answer_at "${names[i]}" "$n" |
    jq -c --arg a "${aliases[i]}" --arg b "${branches[i]}" --arg order "$order" --argjson first "$first" \
      --argjson mergeable "$mergeable" --arg method "$method" --argjson rollup "$rollup" \
      --argjson squash "$squash" --argjson asks_method "$defaults_method" --argjson asks_squash "$squash_allowed" \
      --argjson bases "$bases" --argjson defaults "$defaults" --arg default "$default" --argjson states "$states" \
      --argjson contexts "$contexts" \
      '(map(select((.headRefName // $b) == $b))
        | (if $order == "" then . else sort_by(.createdAt) | (if $order == "DESC" then reverse else . end) end)
        | (if $first == null then . else .[:$first] end)) as $prs
      | {alias: $a, data: ({pullRequests: {nodes: ($prs
          | map(. as $pr | if $mergeable == 0 then
                {url, state, mergeable: (.mergeable // "MERGEABLE")}
                + (if $states | not then {} else
                    {mergeStateStatus: (.mergeStateStatus // (if .mergeable == "CONFLICTING" then "DIRTY" else "CLEAN" end))} end)
                + (if $bases | not then {} else
                    {baseRefName: (.baseRefName // $default),
                     headRefOid: (.headRefOid // ("head-of-PR_" + (.url | capture("/(?<r>[^/]+)/pull/(?<n>[0-9]+)$")
                       | "\(.r)_\(.n)")))} end)
                + (if $rollup | not then {}
                   elif has("checksError") then {statusCheckRollup: null}
                   elif has("statusCheckRollup") then {statusCheckRollup}
                   else {statusCheckRollup: {state: "PENDING"}} end
                  | if $contexts and .statusCheckRollup != null
                    then .statusCheckRollup.contexts = {nodes: ($pr.checks // [])} else . end)
              else ("PR_" + (.url | capture("/(?<r>[^/]+)/pull/(?<n>[0-9]+)$") | "\(.r)_\(.n)")) as $id
                | {id: $id, url, state,
                   mergeStateStatus: (.mergeStateStatus // (if .mergeable == "CONFLICTING" then "DIRTY" else "CLEAN" end)),
                   headRefOid: (.headRefOid // ("head-of-" + $id))}
                + (if $bases | not then {} else {baseRefName: (.baseRefName // $default)} end)
                + (if $rollup | not then {}
                   elif has("checksError") then {statusCheckRollup: null}
                   elif has("statusCheckRollup") then {statusCheckRollup}
                   else {statusCheckRollup: {state: "PENDING"}} end)
              end))}}
          + (if $asks_method then {viewerDefaultMergeMethod: $method} else {} end)
          + (if $asks_squash then {squashMergeAllowed: $squash} else {} end)
          + (if $defaults then {defaultBranchRef: {name: $default}} else {} end))}
        + (if $rollup | not then {} else
            ([$prs | to_entries[] | select(.value | has("checksError"))
              | {type: "FORBIDDEN", path: [$a, "pullRequests", "nodes", .key, "statusCheckRollup"],
                 message: .value.checksError}]
             | if length > 0 then {error: .[0]} else {} end) end)')")
done
body=$(printf '%s\n' "${entries[@]}" |
  jq -cs '{data: (map({(.alias): .data}) | add)} + (map(.error // empty) | if length > 0 then {errors: .} else {} end)')
printf '%s\n' "$body"
msg=$(printf '%s' "$body" | jq -r '.errors[0].message // empty')
[ -z "$msg" ] || { echo "gh: $msg" >&2; exit 1; }
EOF
  } | stand_in "$TMP/bin/gh"
}

# What GitHub answers for the repo $1: one argument for each check, in order.
gh_answers() {
  local repo=$1 n=0 answer
  shift
  mkdir -p "$TMP/gh/$repo"
  for answer in "$@"; do n=$((n + 1)); printf '%s\n' "$answer" > "$TMP/gh/$repo/$n.json"; done
}

# The Nth check of the repo $1 fails: gh_fails_at <repo> <N>.
gh_fails_at() { mkdir -p "$TMP/gh/$1"; echo 1 > "$TMP/gh/$1/$2.exit"; }

# At the Nth check of the repo $1, gh is signed out: it exits 4, its code for
# a command that needs signing in, saying so as gh does.
gh_signed_out_at() {
  mkdir -p "$TMP/gh/$1"
  echo 4 > "$TMP/gh/$1/$2.exit"
  printf '%s\n' 'To get started with GitHub CLI, please run:  gh auth login' \
    'Alternatively, populate the GH_TOKEN environment variable with a GitHub API authentication token.' \
    > "$TMP/gh/$1/$2.err"
}

# At the Nth check of the repo $1, GitHub refuses gh's token: gh exits 1,
# naming HTTP 401, as it does for a token that has expired or been revoked.
gh_refused_at() {
  mkdir -p "$TMP/gh/$1"
  echo 1 > "$TMP/gh/$1/$2.exit"
  printf '%s\n' 'HTTP 401: Bad credentials (https://api.github.com/graphql)' \
    'Try authenticating with:  gh auth login' > "$TMP/gh/$1/$2.err"
}

# What GitHub answers for the repo $1 from its Nth check on, until the next
# answer given: gh_answer_at <repo> <N> <answer>.
gh_answer_at() { mkdir -p "$TMP/gh/$1"; printf '%s\n' "$3" > "$TMP/gh/$1/$2.json"; }

# At the Nth call that names the repo $1, GitHub cannot find it, as for a
# repo that is not there or that gh's token cannot see: for `gh api graphql`,
# that repo's part of the answer is null, with an error, and gh exits 1.
gh_no_repo_at() { mkdir -p "$TMP/gh/$1"; : > "$TMP/gh/$1/$2.missing"; }

# gh is signed out: `gh auth status` fails, as with no account signed in.
gh_signed_out() { mkdir -p "$TMP/gh"; : > "$TMP/gh/signed-out"; }

# GitHub cannot find the repo $1 when `gh repo view` asks for it.
gh_repo_unknown() { mkdir -p "$TMP/gh/$1"; : > "$TMP/gh/$1/unknown"; }

# Forget every call to gh and to sleep, and every answer given so far, for a
# second pass in the same case.
gh_reset() {
  rm -rf "$TMP/gh" "$TMP/gh-stacks" "$TMP/gh-async" "$TMP/gh-update" "$TMP/gh-calls.log" "$TMP/gh-queries.log" "$TMP/sleep-calls.log"
  mkdir -p "$TMP/gh"
}

# GitHub's answer for one pull request: state $1 (OPEN, MERGED or
# CLOSED), URL $2, opened $3 seconds ago, whether it can be merged, $4
# (MERGEABLE when left out or empty, CONFLICTING, or UNKNOWN while GitHub
# works it out), and what its checks came to, $5, as GitHub's
# statusCheckRollup says it: PENDING when left out, so that the pull request
# is open and not yet ready to merge, SUCCESS, FAILURE, ERROR or EXPECTED,
# none for a pull request with no checks, whose statusCheckRollup is null, or
# forbidden for one whose checks GitHub will not give gh's token.
pr_answer() {
  jq -cn --arg state "$1" --arg url "$2" --argjson ago "$3" --arg mergeable "${4:-MERGEABLE}" \
    --arg checks "${5:-PENDING}" \
    '[{url: $url, state: $state, mergeable: $mergeable, createdAt: ((now | floor) - $ago | todate)}
      + (if $checks == "forbidden" then {checksError: "Resource not accessible by personal access token"}
         elif $checks == "none" then {statusCheckRollup: null}
         else {statusCheckRollup: {state: $checks}} end)]'
}

# The answer $2, as pr_answer makes it, on the branch $1 alone: the stand-in
# answers `gh api graphql` for another branch of the repo without it.
#   pr_on <branch> <answer>
pr_on() { printf '%s' "$2" | jq -c --arg b "$1" 'map(. + {headRefName: $b})'; }
# The answers given, as pr_answer and pr_on make them, as one answer.
pr_all() { printf '%s\n' "$@" | jq -cs 'add'; }
# The answer $2, as pr_answer makes it, into the base branch $1, and with the
# commit $3 at its head when one is given, as GitHub says of a pull request
# into another branch than the default branch.
#   pr_base <base branch> <answer> [<head commit>]
pr_base() {
  printf '%s' "$2" | jq -c --arg b "$1" --arg o "${3:-}" \
    'map(. + {baseRefName: $b} + (if $o == "" then {} else {headRefOid: $o} end))'
}

# One check on a pull request's head commit, as a node of GitHub's
# statusCheckRollup's contexts: a check run named $1, with its status $2,
# such as COMPLETED, IN_PROGRESS or QUEUED, its conclusion $3 once it has
# completed, such as SUCCESS, FAILURE, CANCELLED or SKIPPED, or - for none,
# started $4 seconds ago, or not yet when it is - or left out, and the job
# $5 of a GitHub Actions run of the repo acme/<repo> $6, whose page is its
# link, or the page of another app's check when $5 is left out, with what
# that app says of it, a title and a summary.
#   check_run <name> <status> [<conclusion|->] [<age|->] [<job>] [<repo>]
check_run() {
  jq -cn --arg name "$1" --arg status "$2" --arg c "${3:--}" --arg ago "${4:--}" --arg job "${5:-}" \
    --arg repo "${6:-api}" \
    '{__typename: "CheckRun", name: $name, status: $status, conclusion: (if $c == "-" then null else $c end),
      startedAt: (if $ago == "-" then null else (now | floor) - ($ago | tonumber) | todate end)}
     + (if $job == "" then {detailsUrl: "https://checks.example.com/\($name)", title: "\($name) said no",
          summary: "Another app found a problem."}
        else {detailsUrl: "https://github.com/acme/\($repo)/actions/runs/9\($job)/job/\($job)", title: null, summary: null} end)'
}
# One commit status, as a node of the same contexts: its context $1 and its
# state $2, such as SUCCESS, PENDING, FAILURE or ERROR.
#   check_status <context> <state>
check_status() {
  jq -cn --arg c "$1" --arg s "$2" '{__typename: "StatusContext", context: $c, state: $s,
    targetUrl: "https://ci.example.com/\($c)", description: "\($c) is \($s | ascii_downcase)"}'
}
# The answer $1, as pr_answer makes it, with the checks given, as check_run
# and check_status make them, on the head commit of each pull request in it,
# and that commit $2, or the stand-in's own when it is - .
#   pr_with_checks <answer> <head commit|-> <check>...
pr_with_checks() {
  local answer=$1 head=$2
  shift 2
  printf '%s' "$answer" | jq -c --argjson c "$(printf '%s\n' "$@" | jq -cs .)" --arg o "$head" \
    'map(. + {checks: $c} + (if $o == "-" then {} else {headRefOid: $o} end))'
}
# What `gh run view --log-failed` gives for the job $2 of the repo $1: the
# lines after them.
#   gh_job_log <repo> <job> <line>...
gh_job_log() {
  local repo=$1 job=$2
  shift 2
  mkdir -p "$TMP/gh/$repo"
  printf '%s\n' "$@" > "$TMP/gh/$repo/job-$job.log"
}

# The answer $1, as pr_answer makes it, with what GitHub says of merging it:
# its mergeStateStatus $2, such as CLEAN, UNSTABLE, DIRTY or BLOCKED, and its
# head commit $3, when one is given.
#   pr_merge_state <answer> <mergeStateStatus> [<head commit>]
pr_merge_state() {
  printf '%s' "$1" | jq -c --arg s "$2" --arg o "${3:-}" \
    'map(. + {mergeStateStatus: $s} + (if $o == "" then {} else {headRefOid: $o} end))'
}
# The answer $1, as pr_answer makes it, with $2 the commit that merged it,
# which GitHub's REST API gives as its merge_commit_sha.
#   pr_merge_commit <answer> <commit>
pr_merge_commit() { printf '%s' "$1" | jq -c --arg o "$2" 'map(. + {mergeCommitOid: $o})'; }
# The method GitHub's merge button would use for the human in the repo $1:
# MERGE, SQUASH or REBASE, which ocnus does not go by, since it always
# merges by squash.
#   gh_method <repo> <method>
gh_method() { mkdir -p "$TMP/gh/$1"; printf '%s\n' "$2" > "$TMP/gh/$1/method"; }
# The repo $1 does not allow squash merging: GitHub says its
# squashMergeAllowed is false.
#   gh_no_squash <repo>
gh_no_squash() { mkdir -p "$TMP/gh/$1"; : > "$TMP/gh/$1/no-squash"; }
# GitHub refuses every merge in the repo $1, with the words $2.
#   gh_merge_refused <repo> <GitHub's words>
gh_merge_refused() { mkdir -p "$TMP/gh/$1"; printf '%s\n' "$2" > "$TMP/gh/$1/merge.err"; }
# GitHub refuses to bring any pull request of the repo $1 up to date with its
# base branch, with 422 and the words $2.
#   gh_update_refused <repo> <GitHub's words>
gh_update_refused() { mkdir -p "$TMP/gh/$1"; printf '%s\n' "$2" > "$TMP/gh/$1/update.err"; }
# The calls that asked GitHub to bring a pull request up to date, a line
# each: its path, then the body.
gh_updates() { gh_rest | sed -n 's/^PUT \(.*\/update-branch.*\)$/\1/p'; }
# A push reaches the repo $1's pull request after GitHub is asked about it
# and before it is merged: its head commit is $2 by then.
#   gh_head_moved <repo> <head commit>
gh_head_moved() { mkdir -p "$TMP/gh/$1"; printf '%s\n' "$2" > "$TMP/gh/$1/merge.head"; }
# The merges asked of GitHub, a line each: its pull request's id, the method
# and the head commit.
gh_merges() { gh_calls | sed -n 's/^graphql merge //p'; }

# Every call made to gh, one line each, and how many there were.
gh_calls() { cat "$TMP/gh-calls.log" 2>/dev/null; }
gh_count() { gh_calls | grep -c '' || true; }
# The calls made to GitHub's REST API, a line each: the method, the path,
# then the body, if any.
gh_rest() { gh_calls | sed -n 's/^rest //p'; }

# GitHub stacks pull requests in the repo $1, as where stacks are turned on
# for it: the stand-in answers its stack calls, and it has no stack yet.
# Without it, the stand-in refuses them, as GitHub does where stacks are off.
gh_stacks_on() { mkdir -p "$TMP/gh-stacks"; [ -e "$TMP/gh-stacks/$1.json" ] || echo '[]' > "$TMP/gh-stacks/$1.json"; }
# The stacks GitHub has in the repo $1, a line each: its number, then the
# numbers of its pull requests, bottom first.
gh_stacks() { jq -r '.[] | "\(.number) \(.pulls | map(tostring) | join(" "))"' "$TMP/gh-stacks/$1.json" 2>/dev/null || true; }
# A stack GitHub has in the repo $1 already, of the pull requests numbered
# after it, bottom first, into the branch $2: as one made on GitHub.
#   gh_stack_made <repo> <base branch> <number>...
gh_stack_made() {
  local repo=$1 base=$2
  shift 2
  gh_stacks_on "$repo"
  jq -c --arg base "$base" --argjson ns "$(printf '%s\n' "$@" | jq -cs .)" \
    '. + [{number: (([.[].number] | max // 0) + 1), base: $base, pulls: $ns}]' "$TMP/gh-stacks/$repo.json" \
    > "$TMP/gh-stacks/$repo.json.new" && mv "$TMP/gh-stacks/$repo.json.new" "$TMP/gh-stacks/$repo.json"
}
# What GitHub's asynchronous merge of a pull request in the repo $1 comes to:
# pending at its first $2 looks, then merged, enqueued, or failed with the
# words $4.
#   gh_merge_async <repo> <looks> <merged|enqueued|failed> [<words>]
gh_merge_async() { mkdir -p "$TMP/gh-stacks"; printf '%s %s %s\n' "$2" "$3" "${4:-}" > "$TMP/gh-stacks/$1.async"; }
# GitHub merges the pull request numbered $2 of the repo $1, as the human's
# click on its merge button does: with its asynchronous merge, which merges
# every open pull request below it in its stack with it, each keeping the
# base it had. The calls it makes of the stand-in are not left in
# gh-calls.log, as they are not ocnus's. It fails unless GitHub says merged.
#   gh_merges_on_github <repo> <number>
gh_merges_on_github() {
  local log=$TMP/gh-calls.log n=0 status=pending looks=0
  [ ! -f "$log" ] || n=$(grep -c '' "$log")
  printf '{}' | "$TMP/bin/gh" api --method PUT -H 'X-GitHub-Api-Version: 2026-03-10' \
    "repos/acme/$1/pulls/$2/merge-async" --input - >/dev/null || return 1
  while [ "$status" = pending ] && [ "$looks" -lt 10 ]; do
    looks=$((looks + 1))
    status=$("$TMP/bin/gh" api --method GET -H 'X-GitHub-Api-Version: 2026-03-10' \
      "repos/acme/$1/pulls/$2/merge-async/uuid-$1-$2" | jq -r .status) || return 1
  done
  head -n "$n" "$log" > "$log.new" && mv "$log.new" "$log"
  [ "$status" = merged ]
}
# GitHub's own rebase of a branch, as it makes once a pull request below one
# in a stack merges: on the origin of the repo $1, the commits of the branch
# $2 after the commit $4 go onto the branch $3, and the branch is pushed with
# force.
#   gh_rebases <repo> <branch> <onto> <the commit it sat on>
gh_rebases() {
  local d=$TMP/gh-rebase
  rm -rf "$d"
  git clone -q "$(git -C "$1" remote get-url origin)" "$d"
  git -C "$d" checkout -q "$2"
  git -C "$d" rebase -q --onto "origin/$3" "$4" >/dev/null 2>&1 || {
    git -C "$d" rebase --abort >/dev/null 2>&1
    return 1
  }
  git -C "$d" push -q --force origin "$2"
}

# What ocnus's watch on the merges leaves for `task log`, as `task
# merges` writes it. merges_file: its pass $3 seconds ago saw, for the card
# $2 of the space $1, what $4 says: ready, open, merged, closed <urls>,
# conflict <urls>, failed <gh's error> or none.
#   merges_file <space> <card> <age> <what>
merges_file() {
  mkdir -p "$HOME/.config/ocnus/merges/$1"
  printf '%s %s\n' "$(($(date +%s) - $3))" "$4" > "$HOME/.config/ocnus/merges/$1/$2"
}
# The pull requests ocnus's watch last saw for the card $2 of the space
# $1, as a pass leaves them in the card's .pulls file: a line each, its state,
# open, conflict, merged or closed, then its URL.
#   merges_pulls_file <space> <card> <line>...
merges_pulls_file() {
  local space=$1 card=$2
  shift 2
  mkdir -p "$HOME/.config/ocnus/merges/$space"
  printf '%s\n' "$@" > "$HOME/.config/ocnus/merges/$space/$card.pulls"
}
# The watch last began a pass $1 seconds ago.
#   merges_alive <age>
merges_alive() {
  mkdir -p "$HOME/.config/ocnus/merges"
  printf '%s\n' "$(($(date +%s) - $1))" > "$HOME/.config/ocnus/merges/.alive"
}
# The watch's pass $1 seconds ago could not ask GitHub: $2 is sign-in when gh
# needs signing in, else failed, and $3 is gh's words, as a pass leaves them
# in merges/.gh for `status`, with $4, when it is given, on the line after:
# the command that signs the forge's tool in, as for a GitLab of your own.
#   merges_gh <age> <sign-in|failed> <gh's words> [<the command that signs it in>]
merges_gh() {
  mkdir -p "$HOME/.config/ocnus/merges"
  {
    printf '%s %s %s\n' "$(($(date +%s) - $1))" "$2" "$3"
    if [ -n "${4:-}" ]; then printf '%s\n' "$4"; fi
  } > "$HOME/.config/ocnus/merges/.gh"
}
