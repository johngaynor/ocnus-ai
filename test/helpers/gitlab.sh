# GitLab: a stand-in glab that answers from the files a case writes, those
# answers, and the forge set to GitLab. Sourced by test/run.sh.

# A stand-in for `glab`, for the tests of ocnus with the forge on GitLab
# (cli/lib/gitlab.sh), built as stub_gh is in test/helpers/github.sh. It
# answers from the files the case writes for each project, by its key: its
# full path with / as _, as acme_sub_api for acme/sub/api on gitlab.com, and
# for a project on a GitLab of your own the host, then _, then that, as
# gitlab.example.com_team_sub_api. The project's Nth call gets
# $TMP/glab/<key>/N.json, or the last answer there is, and a project with no
# answers gets []. An answer is a list of merge requests in GitLab's shape
# (mr_answer). Every call must name its host, with --hostname <host>, or
# name its project by a URL there: one that names none is refused, as no
# case means it. What a host says of itself is in $TMP/glab/hosts/<host>:
# whether it refuses glab's token (glab_signed_out), its version
# (glab_version_at), whether it is too old for the fields ocnus asks for
# (glab_old_at), and whether it serves its pages over http, so that each
# merge request's webUrl starts http:// (glab_http_at).
#
# `glab api --hostname <host> graphql -f query=<query>` with each
# variable as -f <name>=<text>, or -F <name>=@<file> to read one from a
# file, as glab takes them, answers these questions, and nothing else. A
# variable that names a project, as a project()'s fullPath or a mutation's
# projectPath, must be declared ID!, as GitLab's schema has it, or the call
# is refused with GitLab's words for the mismatch.
#   - The watch's: a project() each, p0, p1 and so on, as gitlab_ask makes
#     it, each with its branch's newest merge request, newest first by its
#     createdAt, and the project's repository { rootRef }. Each merge request
#     on that branch counts, or on any branch when it names none (mr_on).
#     Each has the fields the query asks for of webUrl, state, conflicts,
#     mergeStatusEnum, detailedMergeStatus, diffHeadSha, targetBranch and
#     headPipeline { status }: the answer's own, else false, CAN_BE_MERGED,
#     CONFLICT for one that conflicts and MERGEABLE for any other, null, the
#     project's default branch and a RUNNING pipeline, so that a merge
#     request is behind its target branch only where the case says
#     NEED_REBASE (mr_merge_status). When the query asks for the head
#     pipeline's jobs(statuses: [FAILED]), the pipeline has the names of
#     those of the answer's own jobs that failed (mr_jobs). rootRef is what
#     $TMP/glab/<key>/default says, or main. A call counts once for each
#     project it names. With $TMP/glab/<key>/N.missing, the project's part of
#     its Nth call is null, with no error, as GitLab answers for a project it
#     cannot find or glab's sign-in cannot see (glab_no_project_at); with
#     N.error, it is null with an error at its alias, saying what the file
#     says, and glab exits 1 once it has printed the answer. With N.exit,
#     the whole call fails with that code, saying what N.err says, or that
#     glab could not reach the host; with N.signed-out, GitLab refuses
#     glab's token, and glab says "Invalid token" (glab_signed_out_at).
#   - `task answer`'s, before it merges: the same, but asking of each merge
#     request what its merge needs, and squashOnMerge, as gitlab_ask
#     makes it with merge, which the watch's never asks for. Each then has its iid, from its webUrl; its
#     detailedMergeStatus, the answer's own (mr_merge_status), else CONFLICT
#     for one that conflicts and MERGEABLE for any other; its diffHeadSha,
#     the answer's own, else head-of-<key>-<iid>; and its squashOnMerge, the
#     answer's own, else false. Its project's squashReadOnly, when the query
#     asks for it, is true with $TMP/glab/<key>/squash.never, as in a project
#     set not to allow squash (glab_squash_never), and false otherwise. Its
#     targetBranch (mr_into) and the project's rootRef are answered as for
#     the watch's.
#   - A project's default branch: project { repository { rootRef } }.
#   - A branch's newest merge request: project { mergeRequests(...) { nodes
#     { webUrl } } }, an opened one alone with state: opened.
#   - One merge request: project { mergeRequest(iid:) {...} }, with its
#     webUrl, title, description, targetBranch, sourceBranch, state,
#     conflicts, and its commits { nodes { sha } }, newest first, as GitLab
#     gives them: the answer's own commits, a list oldest first, else its
#     diffHeadSha, else head-of-<key>-<iid>.
# Each of these three answers null for the project while
# $TMP/glab/<key>/unknown is there (glab_unknown).
#   - mergeRequestCreate adds an opened merge request to every answer of the
#     project, numbered one after its highest, with the source and target
#     branches, title and description given, and answers its webUrl; with
#     $TMP/glab/<key>/create.err, GitLab answers with that file's words in
#     the payload's errors.
#   - mergeRequestUpdate gives the merge request of that iid the title,
#     targetBranch and description given, or with state: CLOSED closes it,
#     keeping its branch, in every answer of the project. One that gives a
#     targetBranch and no title moves it into that branch, as the stack
#     pass does. With $TMP/glab/<key>/update.err, GitLab refuses an update
#     that does not close one, with that file's words in the payload's
#     errors, and changes nothing.
#   - mergeRequestAccept merges the merge request of that iid, marking it
#     merged in every answer of the project, and answers its state, merged,
#     and its mergeError, null, as GitLab before 16.5 merges, within the
#     mutation. GitLab refuses it, in the payload's errors and in GitLab's
#     words, when the merge request is not opened, or when the sha given is
#     not the commit at its head: its diffHeadSha, else
#     head-of-<key>-<iid>, or what $TMP/glab/<key>/merge.head says, as after
#     a push since GitLab was asked (glab_head_moved). With
#     $TMP/glab/<key>/merge.async, GitLab takes the merge and answers the
#     merge request opened, as GitLab from 16.5 does, merging it in the
#     background: the first N looks at it after, N being what that file
#     says, see it locked, and the one after that sees it merged
#     (glab_merge_async). With $TMP/glab/<key>/merge.fails, the merge fails
#     inside GitLab, once it is made: the merge request stays opened, with
#     that file's words as its mergeError (glab_merge_fails). With
#     $TMP/glab/<key>/merge.train, GitLab takes the merge and leaves the
#     merge request opened, with no mergeError, however often it is looked
#     at, as in a project that merges through a merge train
#     (glab_merge_train).
#   - A look at one merge request's state and mergeError, as after its
#     merge: project { mergeRequest(iid:) { state mergeError } }.
#   - The checks of one merge request, as `ocnus pr checks` asks for them:
#     project { mergeRequest(iid:) { webUrl diffHeadSha headPipeline { jobs
#     } } }, with its diffHeadSha, the answer's own, else
#     head-of-<key>-<iid>, and its head pipeline's jobs, the answer's own
#     (mr_jobs), each with its id as gid://gitlab/Ci::Build/<id>, its name,
#     its status and its webPath, /<path>/-/jobs/<id>; or null for one with
#     no pipeline. It is logged as graphql checks <path>!<iid>.
# A call to a host that refuses glab's token fails with "Invalid token", and
# one to a host too old fails with GitLab's error for a field it does not
# have, each once it is logged. Each call goes on a line of glab-calls.log,
# after --hostname <host> for a host but gitlab.com: graphql, then
# <path>:<branch> for each project() of the watch's query, in its order, or
# graphql mergeable, then the same, for `task answer`'s; graphql default
# <path>; graphql newest <path>:<branch>, with :opened for an open one;
# graphql view <path>!<iid>; graphql create <path> <source>:<target>;
# graphql update <path>!<iid>; graphql retarget <path>!<iid> <target>, for
# an update that moves one; graphql close <path>!<iid>; graphql accept
# <path>!<iid> <sha> <squash>, the squash the mutation gives, true or false;
# graphql state <path>!<iid>. The text of every query and mutation goes on a
# line of glab-queries.log.
#
# `glab api --hostname <host> user` answers the signed-in user, and `glab
# api --hostname <host> version` the host's version, 17.0.0 unless
# glab_version_at says otherwise, or, for a host that refuses glab's token
# (glab_signed_out), each fails as GitLab refuses a call with no token: 401
# Unauthorized (HTTP 401). `glab api --hostname <host>
# projects/<path>/merge_requests/<iid>`, REST, as `task replay` asks, with
# the project's full path URL-encoded, its slashes as %2F, answers the merge
# request of that iid from the project's latest answer, in REST's shape: its
# iid, web_url and state, its merge_commit_sha and squash_commit_sha, the
# answer's own (mr_merge_commit, mr_squash_commit), else null, its
# target_branch, its targetBranch, else the project's default branch, and
# its sha, its diffHeadSha, else null. `glab api --hostname <host>
# projects/<path, URL-encoded>/merge_requests?source_branch=<branch,
# URL-encoded>&state=<state>&per_page=<n>`, with any other parameters, as
# gitlab_below_landed asks, answers the merge requests of that branch in
# that state, or in any for all, newest first, per_page of them at most,
# each in the same shape. It fails as
# GitLab does, with its message, then glab's (HTTP <code>), for a merge
# request the answer does not have, 404 Not found, and for a host that
# refuses glab's token, 401 Unauthorized, and is refused for a path that is
# not URL-encoded. It is logged as it is, with the path as it was sent.
# `glab api --hostname <host> projects/<path, URL-encoded>/jobs/<id>/trace`
# answers the log of the job of that id, what $TMP/glab/<key>/job-<id>.log
# says (glab_job_log), or fails 404 without it.
# With ?include_rebase_in_progress=true after it, as gitlab_update looks at a
# merge request after its rebase, it answers its rebase_in_progress, false,
# its merge_error, what came of the last rebase, else null, its
# source_branch, its sourceBranch, and its sha: the head its branch had
# before the last rebase, as GitLab's sha lags a rebase until it has
# refreshed the merge request, which the stand-in never does, else the
# commit at the head of its branch on the case's bare origin of the repo
# the project's last part names, $HOME/Dev/<repo>.origin.git, else its
# diffHeadSha, else null. `glab api --hostname <host> projects/<path,
# URL-encoded>/repository/branches/<branch, URL-encoded>` answers that
# branch on that origin, its name and its commit's id, or fails 404 for one
# the origin does not have.
# `glab api --hostname <host> --method PUT projects/<path, URL-encoded>/
# merge_requests/<iid>/rebase` is GitLab's Rebase: on that origin, the merge
# request's branch is rebased onto its target branch, its targetBranch,
# else the project's default branch, and pushed with a force, as GitLab
# rewrites it, and from then on every answer of its project gives the merge
# request the detailedMergeStatus CI_MUST_PASS, as while its pipeline runs
# again. It answers 202's
# {"rebase_in_progress": true}. A rebase that conflicts changes nothing,
# and leaves GitLab's words for it as the merge request's merge_error. With
# $TMP/glab/<key>/rebase.err, GitLab refuses it with 403 and that file's
# words, and changes nothing (glab_rebase_refused). It is logged as it is,
# after the method.
# `glab mr diff <iid> --repo https://<host>/<path> --raw`, or an http://
# URL, prints what $TMP/glab/<key>/<iid>.diff says, and fails without it.
# Any other command is logged as it is, and fails.
stub_glab() {
  mkdir -p "$TMP/glab"
  { printf '#!/usr/bin/env bash\nTMP=%q\n' "$TMP"; cat <<'EOF'
# The key of a project's full path, $2, at the host $1.
key_of() {
  if [ "$1" = gitlab.com ]; then printf '%s' "${2//\//_}"; else printf '%s_%s' "$1" "${2//\//_}"; fi
}
# The number of this call that names the project of the key $1.
next_call() {
  local d=$TMP/glab/$1 n
  mkdir -p "$d"
  n=$(( $(cat "$d/count" 2>/dev/null || echo 0) + 1 ))
  echo "$n" > "$d/count"
  echo "$n"
}
# The project's answer at its call $2, or [].
answer_at() {
  local d=$TMP/glab/$1 n=$2
  while [ ! -f "$d/$n.json" ] && [ "$n" -gt 1 ]; do n=$((n - 1)); done
  if [ -f "$d/$n.json" ]; then cat "$d/$n.json"; else echo '[]'; fi
}
# The project's merge requests now: its latest answer.
latest() { answer_at "$1" "$(cat "$TMP/glab/$1/count" 2>/dev/null || echo 1)"; }
# Change every answer of the project by the jq program $2, given its
# arguments after it, or start its first answer from [] when it has none.
change() {
  local key=$1 prog=$2 f
  shift 2
  mkdir -p "$TMP/glab/$key"
  [ -n "$(ls "$TMP/glab/$key"/*.json 2>/dev/null)" ] || echo '[]' > "$TMP/glab/$key/1.json"
  for f in "$TMP/glab/$key"/*.json; do
    jq -c "$@" "$prog" "$f" > "$f.new" && mv "$f.new" "$f"
  done
}
# Fail as glab does when GitLab answers with an error: GitLab's answer, then
# its words on stderr, and exit 1.
gl_error() {
  jq -cn --arg m "$1" '{errors: [{message: $m}]}'
  printf 'glab: %s\n' "$1" >&2
  exit 1
}
default_of() { cat "$TMP/glab/$1/default" 2>/dev/null || echo main; }
# The merge of the merge request $2 of the project of the key $1, whose URL
# is $3, as GitLab makes it: it fails with the words of merge.fails, as its
# mergeError, or marks the merge request merged in every answer.
merge_done() {
  if [ -f "$TMP/glab/$1/merge.fails" ]; then
    cp "$TMP/glab/$1/merge.fails" "$TMP/glab/$1/$2.error"
  else
    change "$1" 'map(if .webUrl == $u then .state = "merged" else . end)' --arg u "$3"
  fi
}

host='' args=()
while [ $# -gt 0 ]; do
  case $1 in
    --hostname) host=$2; shift 2 ;;
    *) args+=("$1"); shift ;;
  esac
done
set -- "${args[@]+"${args[@]}"}"

# glab mr diff <iid> --repo https://<host>/<path> --raw, whose line names
# its host in its URL.
if [ "${1:-} ${2:-}" = 'mr diff' ] && [ "$#" = 6 ] && [ "$4 $6" = '--repo --raw' ]; then
  printf '%s\n' "$*" >> "$TMP/glab-calls.log"
  case $5 in
    https://*/* | http://*/*) ;;
    *) echo "glab stand-in: mr diff names no project by its URL: $5" >&2; exit 2 ;;
  esac
  where=${5#*://}
  f=$TMP/glab/$(key_of "${where%%/*}" "${where#*/}")/$3.diff
  [ -f "$f" ] || { echo 'glab: 404 Not found' >&2; exit 1; }
  cat "$f"
  exit 0
fi

[ -n "$host" ] || { echo "glab stand-in: no --hostname in: $*" >&2; exit 2; }
# What the host says of itself, and what goes before each line of the log
# for a host but gitlab.com.
at=$TMP/glab/hosts/$host on='' web=https
[ "$host" = gitlab.com ] || on="--hostname $host "
# How the host's links start: https://, or http:// for one that serves its
# pages so.
[ ! -f "$at/http" ] || web=http
logged() { printf '%s%s\n' "$on" "$*" >> "$TMP/glab-calls.log"; }
# Fail as GitLab does when the host refuses glab's token, or is too old for a
# field the query names.
host_refuses() {
  [ ! -f "$at/signed-out" ] || gl_error 'Invalid token'
  [ ! -f "$at/old" ] || gl_error "Field 'mergeStatusEnum' doesn't exist on type 'MergeRequest'"
}

# glab api user: the signed-in user; glab api version: the host's version;
# each 401 with no token.
if [ "$*" = 'api user' ] || [ "$*" = 'api version' ]; then
  logged "$*"
  if [ -f "$at/signed-out" ]; then
    echo '{"message":"401 Unauthorized"}'
    echo 'glab: 401 Unauthorized (HTTP 401)' >&2
    exit 1
  fi
  if [ "$2" = version ]; then
    jq -cn --arg v "$(cat "$at/version" 2>/dev/null || echo 17.0.0)" '{version: $v, revision: "0123abcd"}'
  else
    echo '{"id":1,"username":"acme"}'
  fi
  exit 0
fi

# glab api projects/<path, URL-encoded>/merge_requests?source_branch=<branch,
# URL-encoded>&state=<state>&...&per_page=<n>: the project's merge requests
# from that branch, from its latest answer, in the state asked for, opened,
# closed, merged or all, newest first, per_page of them at most, each in
# REST's shape, as one merge request is below; 401 with no token.
re='^projects/([^/?]+)/merge_requests[?](.*)$'
if [ "$#" = 2 ] && [ "$1" = api ] && [[ $2 =~ $re ]]; then
  enc=${BASH_REMATCH[1]} query=${BASH_REMATCH[2]} slash=%2F
  logged "$*"
  path=${enc//$slash//}
  [ "$(jq -rn --arg p "$path" '$p | @uri')" = "$enc" ] ||
    { echo "glab stand-in: the project's path is not URL-encoded: $2" >&2; exit 2; }
  if [ -f "$at/signed-out" ]; then
    echo '{"message":"401 Unauthorized"}'
    echo 'glab: 401 Unauthorized (HTTP 401)' >&2
    exit 1
  fi
  benc='' state=opened per=20
  IFS='&' read -r -a params <<< "$query"
  for p in ${params[@]+"${params[@]}"}; do
    case $p in
      source_branch=*) benc=${p#source_branch=} ;;
      state=*) state=${p#state=} ;;
      per_page=*) per=${p#per_page=} ;;
    esac
  done
  branch=${benc//$slash//}
  [ "$(jq -rn --arg b "$branch" '$b | @uri')" = "$benc" ] ||
    { echo "glab stand-in: the branch is not URL-encoded: $2" >&2; exit 2; }
  key=$(key_of "$host" "$path")
  latest "$key" | jq -c --arg b "$branch" --arg s "$state" --argjson per "$per" --arg default "$(default_of "$key")" \
    '[.[] | select((.sourceBranch // $b) == $b and ($s == "all" or .state == $s))]
     | sort_by(.createdAt // "") | reverse | .[:$per]
     | map({iid: (.webUrl | capture("/merge_requests/(?<n>[0-9]+)$").n | tonumber), web_url: .webUrl, state,
         merge_commit_sha: (.mergeCommitSha // null), squash_commit_sha: (.squashCommitSha // null),
         target_branch: (.targetBranch // $default), sha: (.diffHeadSha // null)})'
  exit 0
fi

# glab api projects/<path, URL-encoded>/merge_requests/<iid>: one merge
# request in REST's shape, from the project's latest answer; 404 for one it
# does not have, and 401 with no token. With ?include_rebase_in_progress=true,
# what came of its rebase too; with --method PUT and /rebase, its rebase.
re='^projects/([^/]+)/merge_requests/([0123456789]+)(/rebase|[?]include_rebase_in_progress=true)?$'
method=GET
if [ "$#" = 4 ] && [ "$1 $2" = 'api --method' ]; then method=$3; set -- api "$4"; fi
if [ "$#" = 2 ] && [ "$1" = api ] && [[ $2 =~ $re ]]; then
  enc=${BASH_REMATCH[1]} iid=${BASH_REMATCH[2]} what=${BASH_REMATCH[3]} slash=%2F
  if [ "$method" = GET ]; then logged "$*"; else logged "api --method $method $2"; fi
  case "$method $what" in
    'GET ' | 'GET ?include_rebase_in_progress=true' | 'PUT /rebase') ;;
    *) echo "glab stand-in: cannot $method $2" >&2; exit 2 ;;
  esac
  path=${enc//$slash//}
  [ "$(jq -rn --arg p "$path" '$p | @uri')" = "$enc" ] ||
    { echo "glab stand-in: the project's path is not URL-encoded: $2" >&2; exit 2; }
  if [ -f "$at/signed-out" ]; then
    echo '{"message":"401 Unauthorized"}'
    echo 'glab: 401 Unauthorized (HTTP 401)' >&2
    exit 1
  fi
  key=$(key_of "$host" "$path") url=$web://$host/$path/-/merge_requests/$iid
  mr=$(latest "$key" | jq -c --arg u "$url" 'first(.[] | select(.webUrl == $u)) // empty')
  if [ -z "$mr" ]; then
    echo '{"message":"404 Not found"}'
    echo 'glab: 404 Not found (HTTP 404)' >&2
    exit 1
  fi
  origin=$HOME/Dev/${path##*/}.origin.git
  branch=$(jq -r '.sourceBranch // empty' <<< "$mr")
  if [ "$method" = PUT ]; then
    if [ -f "$TMP/glab/$key/rebase.err" ]; then
      jq -cn --arg m "$(cat "$TMP/glab/$key/rebase.err")" '{message: $m}'
      echo "glab: $(cat "$TMP/glab/$key/rebase.err") (HTTP 403)" >&2
      exit 1
    fi
    target=$(jq -r --arg d "$(default_of "$key")" '.targetBranch // $d' <<< "$mr")
    work=$TMP/glab-rebase
    rm -rf "$work" "$TMP/glab/$key/$iid.rebase-error"
    # The head GitLab's diff of the merge request knows, which a rebase does
    # not move until GitLab has refreshed the merge request after its push:
    # the stand-in never does, so its sha lags for the rest of the case.
    git --git-dir="$origin" rev-parse -q --verify "refs/heads/$branch^{commit}" > "$TMP/glab/$key/$iid.sha" 2>/dev/null ||
      rm -f "$TMP/glab/$key/$iid.sha"
    git clone -q "$origin" "$work" 2>/dev/null && git -C "$work" checkout -q "$branch" 2>/dev/null ||
      { echo '{"message":"500 Internal Server Error"}'; echo 'glab: 500 Internal Server Error (HTTP 500)' >&2; exit 1; }
    if git -C "$work" -c user.name=GitLab -c user.email=noreply@gitlab.com rebase -q "origin/$target" >/dev/null 2>&1; then
      git -C "$work" push -q -f origin "$branch" 2>/dev/null ||
        { echo '{"message":"500 Internal Server Error"}'; echo 'glab: 500 Internal Server Error (HTTP 500)' >&2; exit 1; }
      change "$key" 'map(if .webUrl == $u then .detailedMergeStatus = "CI_MUST_PASS" else . end)' --arg u "$url"
    else
      git -C "$work" rebase --abort >/dev/null 2>&1 || true
      echo 'Rebase failed: Rebase locally, resolve all conflicts, then push the branch.' > "$TMP/glab/$key/$iid.rebase-error"
    fi
    rm -rf "$work"
    echo '{"rebase_in_progress":true}'
    exit 0
  fi
  sha=$(cat "$TMP/glab/$key/$iid.sha" 2>/dev/null) || sha=''
  [ -n "$sha" ] || [ -z "$branch" ] ||
    sha=$(git --git-dir="$origin" rev-parse -q --verify "refs/heads/$branch^{commit}" 2>/dev/null) || sha=''
  jq -c --argjson iid "$iid" --arg sha "$sha" --arg e "$(cat "$TMP/glab/$key/$iid.rebase-error" 2>/dev/null)" \
    --argjson rebase "$([ -z "$what" ] && echo false || echo true)" --arg default "$(default_of "$key")" \
    '{iid: $iid, web_url: .webUrl, state, merge_commit_sha: (.mergeCommitSha // null),
      squash_commit_sha: (.squashCommitSha // null), target_branch: (.targetBranch // $default),
      sha: (.diffHeadSha // null)}
     + (if $rebase then {rebase_in_progress: false, merge_error: (if $e == "" then null else $e end),
          source_branch: (.sourceBranch // null),
          sha: (if $sha != "" then $sha else (.diffHeadSha // null) end)} else {} end)' <<< "$mr"
  exit 0
fi

# glab api projects/<path, URL-encoded>/jobs/<id>/trace: the job's log.
re='^projects/([^/]+)/jobs/([0123456789]+)/trace$'
if [ "$#" = 2 ] && [ "$1" = api ] && [[ $2 =~ $re ]]; then
  enc=${BASH_REMATCH[1]} id=${BASH_REMATCH[2]} slash=%2F
  logged "$*"
  path=${enc//$slash//}
  [ "$(jq -rn --arg p "$path" '$p | @uri')" = "$enc" ] ||
    { echo "glab stand-in: the project's path is not URL-encoded: $2" >&2; exit 2; }
  f=$TMP/glab/$(key_of "$host" "$path")/job-$id.log
  if [ ! -f "$f" ]; then
    echo '{"message":"404 Not found"}'
    echo 'glab: 404 Not found (HTTP 404)' >&2
    exit 1
  fi
  cat "$f"
  exit 0
fi

# glab api projects/<path, URL-encoded>/repository/branches/<branch,
# URL-encoded>: the branch on the case's bare origin of the repo the
# project's last part names, with the commit at its head, read from the
# repository itself, as GitLab gives it at once after a push; 404 for a
# branch it does not have.
re='^projects/([^/]+)/repository/branches/([^/]+)$'
if [ "$#" = 2 ] && [ "$1" = api ] && [[ $2 =~ $re ]]; then
  enc=${BASH_REMATCH[1]} benc=${BASH_REMATCH[2]} slash=%2F
  logged "$*"
  path=${enc//$slash//} branch=${benc//$slash//}
  [ "$(jq -rn --arg p "$path" '$p | @uri')" = "$enc" ] && [ "$(jq -rn --arg b "$branch" '$b | @uri')" = "$benc" ] ||
    { echo "glab stand-in: the project's path or the branch is not URL-encoded: $2" >&2; exit 2; }
  if [ -f "$at/signed-out" ]; then
    echo '{"message":"401 Unauthorized"}'
    echo 'glab: 401 Unauthorized (HTTP 401)' >&2
    exit 1
  fi
  head=$(git --git-dir="$HOME/Dev/${path##*/}.origin.git" rev-parse -q --verify "refs/heads/$branch^{commit}" 2>/dev/null) || {
    echo '{"message":"404 Branch Not Found"}'
    echo 'glab: 404 Branch Not Found (HTTP 404)' >&2
    exit 1
  }
  jq -cn --arg b "$branch" --arg h "$head" '{name: $b, commit: {id: $h}}'
  exit 0
fi

if [ "${1:-} ${2:-}" != 'api graphql' ]; then
  logged "$*"
  echo "glab stand-in: answers only glab api graphql, glab api user, glab api version, glab api projects/<path>/merge_requests/<iid>, its rebase, glab api projects/<path>/merge_requests?source_branch=<branch>, glab api projects/<path>/repository/branches/<branch> and glab mr diff, not: $*" >&2
  exit 2
fi

# glab api graphql -f query=<query> -f <variable>=<text> -F <variable>=@<file>...
shift 2
query=''
while [ $# -gt 0 ]; do
  [ $# -ge 2 ] || { echo "glab stand-in: cannot read $*" >&2; exit 2; }
  k=${2%%=*} v=${2#*=}
  case $1 in
    -f) ;;
    -F)
      case $v in
        # The file's text exactly, its last newline too, as glab sends it.
        @*) v=$(cat "${v#@}" && printf x) || { echo "glab: open ${v#@}: no such file or directory" >&2; exit 1; }; v=${v%x} ;;
        *) echo "glab stand-in: -F takes only @<file> here: $2" >&2; exit 2 ;;
      esac
      ;;
    *) echo "glab stand-in: cannot read $*" >&2; exit 2 ;;
  esac
  shift 2
  if [ "$k" = query ]; then query=$v; continue; fi
  [[ $k =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]] || { echo "glab stand-in: bad variable $k" >&2; exit 2; }
  printf -v "var_$k" '%s' "$v"
done
printf '%s\n' "$query" >> "$TMP/glab-queries.log"

# Each variable that names a project is declared ID!, as GitLab's schema has
# fullPath and projectPath.
rest=$query
re='(fullPath|projectPath): \$([A-Za-z0-9_]+)'
while [[ $rest =~ $re ]]; do
  arg=${BASH_REMATCH[1]} name=${BASH_REMATCH[2]}
  rest=${rest#*"${BASH_REMATCH[0]}"}
  decl=$(sed -n "s/.*\\\$$name: \\([A-Za-z!]*\\).*/\\1/p" <<< "${query%%\{*}")
  [ "$decl" = 'ID!' ] || gl_error "Type mismatch on variable \$$name and argument $arg (${decl:-none} / ID!)"
done
# The value of the variable a part of the query names, as $<name>.
var_named() {
  local re="$1: \\\$([A-Za-z0-9_]+)" v
  [[ $query =~ $re ]] || return 1
  v=var_${BASH_REMATCH[1]}
  printf '%s' "${!v-}"
}
# The same, put in the variable named $2, whole: a $(var_named) would drop
# its last newline, which a description read from a file has.
var_into() {
  local re="$1: \\\$([A-Za-z0-9_]+)" from
  [[ $query =~ $re ]] || return 1
  from=var_${BASH_REMATCH[1]}
  printf -v "$2" '%s' "${!from-}"
}

# A mutation: open one, update one, or close one.
case $query in
  *mergeRequestCreate*)
    path=$(var_named projectPath) source=$(var_named sourceBranch) target=$(var_named targetBranch)
    title=$(var_named title) body=''
    var_into description body || true
    logged "graphql create $path $source:$target"
    host_refuses
    key=$(key_of "$host" "$path")
    if [ -f "$TMP/glab/$key/create.err" ]; then
      jq -cn --arg m "$(cat "$TMP/glab/$key/create.err")" '{data: {mergeRequestCreate: {mergeRequest: null, errors: [$m]}}}'
      exit 0
    fi
    n=$(latest "$key" | jq '[.[].webUrl | capture("/merge_requests/(?<n>[0-9]+)$").n | tonumber] | (max // 0) + 1')
    url=$web://$host/$path/-/merge_requests/$n
    change "$key" '. + [{webUrl: $u, state: "opened", createdAt: (now | todate), sourceBranch: $s,
        targetBranch: $t, title: $title, description: $d}]' \
      --arg u "$url" --arg s "$source" --arg t "$target" --arg title "$title" --arg d "$body"
    jq -cn --arg u "$url" '{data: {mergeRequestCreate: {mergeRequest: {webUrl: $u}, errors: []}}}'
    exit 0
    ;;
  *mergeRequestUpdate*)
    path=$(var_named projectPath) iid=$(var_named iid)
    key=$(key_of "$host" "$path") url=$web://$host/$path/-/merge_requests/$iid
    case $query in
      *'state: CLOSED'*)
        logged "graphql close $path!$iid"
        host_refuses
        change "$key" 'map(if .webUrl == $u and .state == "opened" then .state = "closed" else . end)' --arg u "$url"
        jq -cn '{data: {mergeRequestUpdate: {mergeRequest: {state: "closed"}, errors: []}}}'
        exit 0
        ;;
    esac
    # One that gives a target branch and no title moves the merge request
    # into that branch, as the stack pass does.
    title='' target=''
    var_into title title || true
    if [ -z "$title" ] && var_into targetBranch target; then
      logged "graphql retarget $path!$iid $target"
    else
      logged "graphql update $path!$iid"
    fi
    host_refuses
    if [ -f "$TMP/glab/$key/update.err" ]; then
      jq -cn --arg m "$(cat "$TMP/glab/$key/update.err")" '{data: {mergeRequestUpdate: {mergeRequest: null, errors: [$m]}}}'
      exit 0
    fi
    set_to='{}'
    for f in title targetBranch description; do
      var_into "$f" v || continue
      set_to=$(jq -c --arg k "$f" --arg v "$v" '. + {($k): $v}' <<< "$set_to")
    done
    change "$key" 'map(if .webUrl == $u then . + $s else . end)' --arg u "$url" --argjson s "$set_to"
    jq -cn --arg u "$url" '{data: {mergeRequestUpdate: {mergeRequest: {webUrl: $u}, errors: []}}}'
    exit 0
    ;;
  *mergeRequestAccept*)
    path=$(var_named projectPath) iid=$(var_named iid) sha=$(var_named sha)
    squash=$(sed -n 's/.*squash: \([a-z]*\).*/\1/p' <<< "$query")
    logged "graphql accept $path!$iid $sha ${squash:-none}"
    host_refuses
    key=$(key_of "$host" "$path") url=$web://$host/$path/-/merge_requests/$iid
    mr=$(latest "$key" | jq -c --arg u "$url" 'first(.[] | select(.webUrl == $u)) // empty')
    [ -n "$mr" ] ||
      gl_error "The resource that you are attempting to access does not exist or you don't have permission to perform this action"
    state=$(jq -r '.state' <<< "$mr")
    # GitLab refuses the merge in the payload's errors, in its own words.
    refuse() {
      jq -cn --arg m "$1" --arg s "$state" '{data: {mergeRequestAccept: {mergeRequest: {state: $s}, errors: [$m]}}}'
      exit 0
    }
    [ "$state" = opened ] || refuse 'This branch cannot be merged'
    head=$(cat "$TMP/glab/$key/merge.head" 2>/dev/null) ||
      head=$(jq -r --arg id "head-of-$key-$iid" '.diffHeadSha // $id' <<< "$mr")
    [ "$sha" = "$head" ] || refuse 'The merge-head is not at the anticipated SHA'
    d=$TMP/glab/$key
    rm -f "$d/$iid.error"
    if [ -f "$d/merge.train" ]; then
      :
    elif [ -f "$d/merge.async" ]; then
      cp "$d/merge.async" "$d/$iid.merging"
    else
      merge_done "$key" "$iid" "$url"
    fi
    state=$(latest "$key" | jq -r --arg u "$url" 'first(.[] | select(.webUrl == $u)) | .state')
    jq -cn --arg s "$state" --arg e "$(cat "$d/$iid.error" 2>/dev/null)" \
      '{data: {mergeRequestAccept: {mergeRequest: {state: $s, mergeError: (if $e == "" then null else $e end)}, errors: []}}}'
    exit 0
    ;;
esac

# The watch's question: a project() for each branch, p0, p1 and so on.
re='([A-Za-z0-9_]+): project\(fullPath: \$([A-Za-z0-9_]+)\) \{ mergeRequests\(sourceBranches: \[\$([A-Za-z0-9_]+)\], sort: CREATED_DESC, first: 1\)'
aliases=() paths=() branches=() rest=$query
while [[ $rest =~ $re ]]; do
  pv=var_${BASH_REMATCH[2]} bv=var_${BASH_REMATCH[3]}
  aliases+=("${BASH_REMATCH[1]}") paths+=("${!pv}") branches+=("${!bv}")
  rest=${rest#*"${BASH_REMATCH[0]}"}
done
if [ "${#aliases[@]}" -gt 0 ]; then
  # `task answer`'s question, before it merges, asks what GitLab says of
  # merging each merge request, and whether GitLab squashes it: the watch's
  # asks for its detailedMergeStatus too, but never for squashOnMerge.
  merging=false log=graphql
  case $query in *squashOnMerge*) merging=true log='graphql mergeable' ;; esac
  for ((i = 0; i < ${#aliases[@]}; i++)); do log="$log ${paths[i]}:${branches[i]}"; done
  logged "$log"
  host_refuses
  # The fields the query asks for of each merge request.
  asked='[]'
  for f in iid webUrl state conflicts mergeStatusEnum detailedMergeStatus diffHeadSha targetBranch squashOnMerge \
    'headPipeline { status'; do
    case $query in *"$f"*) asked=$(jq -c --arg f "${f%% *}" '. + [$f]' <<< "$asked") ;; esac
  done
  roots=false failed=false squash_ro=false
  case $query in *'repository { rootRef }'*) roots=true ;; esac
  case $query in *squashReadOnly*) squash_ro=true ;; esac
  case $query in *'jobs(statuses: [FAILED]'*) failed=true ;; esac
  # Each project named counts this call once; then any of them may fail it.
  keys=() calls=()
  for path in "${paths[@]}"; do
    key=$(key_of "$host" "$path")
    case " ${keys[*]-} " in *" $key "*) continue ;; esac
    keys+=("$key") calls+=("$(next_call "$key")")
  done
  for ((i = 0; i < ${#keys[@]}; i++)); do
    d=$TMP/glab/${keys[i]} n=${calls[i]}
    if [ -f "$d/$n.exit" ]; then
      if [ -f "$d/$n.err" ]; then cat "$d/$n.err" >&2; else
        echo "glab: Post \"https://$host/api/graphql\": dial tcp: lookup $host: no such host" >&2
      fi
      exit "$(cat "$d/$n.exit")"
    fi
    [ ! -f "$d/$n.signed-out" ] || gl_error 'Invalid token'
  done
  entries=()
  for ((i = 0; i < ${#aliases[@]}; i++)); do
    key=$(key_of "$host" "${paths[i]}")
    for ((j = 0; j < ${#keys[@]}; j++)); do [ "${keys[j]}" != "$key" ] || n=${calls[j]}; done
    if [ -f "$TMP/glab/$key/$n.missing" ]; then
      entries+=("$(jq -cn --arg a "${aliases[i]}" '{alias: $a, data: null}')")
      continue
    fi
    if [ -f "$TMP/glab/$key/$n.error" ]; then
      entries+=("$(jq -cn --arg a "${aliases[i]}" --arg m "$(cat "$TMP/glab/$key/$n.error")" \
        '{alias: $a, data: null, error: {message: $m, path: [$a, "mergeRequests"]}}')")
      continue
    fi
    never=false
    [ ! -f "$TMP/glab/$key/squash.never" ] || never=true
    entries+=("$(answer_at "$key" "$n" |
      jq -c --arg a "${aliases[i]}" --arg b "${branches[i]}" --arg default "$(default_of "$key")" \
        --argjson asked "$asked" --argjson roots "$roots" --argjson merging "$merging" --arg key "$key" \
        --argjson failed "$failed" --argjson squash_ro "$squash_ro" --argjson never "$never" \
        '[.[] | select((.sourceBranch // $b) == $b)] | sort_by(.createdAt // "") | reverse | .[:1]
        | map(([.webUrl // "" | capture("/merge_requests/(?<n>[0-9]+)$") | .n] | .[0]) as $iid
              | {iid: $iid, webUrl, state, conflicts: (.conflicts // false),
               mergeStatusEnum: (.mergeStatusEnum // "CAN_BE_MERGED"),
               detailedMergeStatus: (.detailedMergeStatus // (if (.conflicts // false) then "CONFLICT" else "MERGEABLE" end)),
               diffHeadSha: (.diffHeadSha // (if $merging then "head-of-\($key)-\($iid)" else null end)),
               targetBranch: (.targetBranch // $default), squashOnMerge: (.squashOnMerge // false),
               headPipeline: (if has("headPipeline") then .headPipeline else {status: "RUNNING"} end
                 | if . == null then null else {status}
                     + (if $failed then {jobs: {nodes: [.jobs[]? | select(.status == "FAILED") | {name}]}} else {} end) end)}
              | with_entries(select(.key as $k | $asked | index($k))))
        | {alias: $a, data: ({mergeRequests: {nodes: .}}
            + (if $roots then {repository: {rootRef: $default}} else {} end)
            + (if $squash_ro then {squashReadOnly: $never} else {} end))}')")
  done
  body=$(printf '%s\n' "${entries[@]}" |
    jq -cs '{data: (map({(.alias): .data}) | add)} + (map(.error // empty) | if length > 0 then {errors: .} else {} end)')
  printf '%s\n' "$body"
  msg=$(jq -r '.errors[0].message // empty' <<< "$body")
  [ -z "$msg" ] || { echo "glab: $msg" >&2; exit 1; }
  exit 0
fi

# One project's question: its default branch, a branch's newest merge
# request, or one merge request.
path=$(var_named 'project\(fullPath') || { echo "glab stand-in: cannot answer: $query" >&2; exit 2; }
key=$(key_of "$host" "$path")
unknown=false
[ ! -f "$TMP/glab/$key/unknown" ] || unknown=true
case $query in
  *'mergeRequest(iid:'*'headPipeline { jobs'*)
    iid=$(var_named 'mergeRequest\(iid')
    logged "graphql checks $path!$iid"
    host_refuses
    latest "$key" | jq -c --arg u "$web://$host/$path/-/merge_requests/$iid" --arg id "head-of-$key-$iid" \
      --arg path "$path" --argjson unknown "$unknown" \
      'if $unknown then {data: {project: null}} else
        {data: {project: {mergeRequest: (first(.[] | select(.webUrl == $u)) // null
          | if . == null then null else
              {webUrl, diffHeadSha: (.diffHeadSha // $id),
               headPipeline: (if has("headPipeline") and .headPipeline == null then null
                 else {jobs: {nodes: [.headPipeline.jobs[]? | {id: "gid://gitlab/Ci::Build/\(.id)", name, status,
                   webPath: "/\($path)/-/jobs/\(.id)"}]}} end)} end)}}} end'
    ;;
  *'mergeRequest(iid:'*'mergeError'*)
    iid=$(var_named 'mergeRequest\(iid')
    logged "graphql state $path!$iid"
    host_refuses
    d=$TMP/glab/$key url=$web://$host/$path/-/merge_requests/$iid state=''
    if [ -f "$d/$iid.merging" ]; then
      n=$(cat "$d/$iid.merging")
      if [ "$n" -gt 0 ]; then
        echo $((n - 1)) > "$d/$iid.merging"
        state=locked
      else
        rm -f "$d/$iid.merging"
        merge_done "$key" "$iid" "$url"
      fi
    fi
    latest "$key" | jq -c --arg u "$url" --arg s "$state" --arg e "$(cat "$d/$iid.error" 2>/dev/null)" \
      '{data: {project: {mergeRequest: (first(.[] | select(.webUrl == $u)) // null
        | if . == null then null else
            {state: (if $s == "" then .state else $s end), mergeError: (if $e == "" then null else $e end)} end)}}}'
    ;;
  *'mergeRequest(iid:'*)
    iid=$(var_named 'mergeRequest\(iid')
    logged "graphql view $path!$iid"
    host_refuses
    latest "$key" | jq -c --arg u "$web://$host/$path/-/merge_requests/$iid" --arg id "head-of-$key-$iid" \
      --argjson unknown "$unknown" \
      'if $unknown then {data: {project: null}} else
        {data: {project: {mergeRequest: (first(.[] | select(.webUrl == $u)) // null
          | if . == null then null else
              {webUrl, title: (.title // ""), description: (.description // null), targetBranch: (.targetBranch // "main"),
               sourceBranch: (.sourceBranch // ""), state, conflicts: (.conflicts // false),
               commits: {nodes: ((.commits // [.diffHeadSha // $id]) | reverse | map({sha: .}))}} end)}}} end'
    ;;
  *'mergeRequests('*)
    branch=''
    re='sourceBranches: \[\$([A-Za-z0-9_]+)\]'
    if [[ $query =~ $re ]]; then bv=var_${BASH_REMATCH[1]}; branch=${!bv-}; fi
    state=all
    case $query in *'state: opened'*) state=opened ;; esac
    logged "graphql newest $path:$branch$([ "$state" = all ] || printf ':opened')"
    host_refuses
    latest "$key" | jq -c --arg b "$branch" --arg s "$state" --argjson unknown "$unknown" \
      'if $unknown then {data: {project: null}} else
        {data: {project: {mergeRequests: {nodes: ([.[] | select((.sourceBranch // $b) == $b)
          | select($s == "all" or .state == "opened")] | sort_by(.createdAt // "") | reverse | .[:1]
          | map({webUrl}))}}}} end'
    ;;
  *'repository { rootRef }'*)
    logged "graphql default $path"
    host_refuses
    jq -cn --arg d "$(default_of "$key")" --argjson unknown "$unknown" \
      'if $unknown then {data: {project: null}} else {data: {project: {repository: {rootRef: $d}}}} end'
    ;;
  *) echo "glab stand-in: cannot answer: $query" >&2; exit 2 ;;
esac
EOF
  } | stand_in "$TMP/bin/glab"
}

# The forge is GitLab: "forge": "gitlab" in the case's settings file, which
# keeps whatever else it holds.
glab_forge() {
  local f=$HOME/.config/ocnus/settings.json
  mkdir -p "${f%/*}"
  if [ -f "$f" ]; then
    jq '.forge = "gitlab"' "$f" > "$f.new" && mv "$f.new" "$f"
  else
    echo '{"forge":"gitlab"}' > "$f"
  fi
}

# Give the repo $1, made by make_git_repo, the origin $2, or
# https://gitlab.com/acme/sub/<its folder's name>.git, a project in a
# subgroup, when it is left out, which is what GitLab is asked about. git
# turns it into the repo's local origin, $1.origin.git
# (url.<base>.insteadOf), so that it still pushes to and fetches from there.
#   on_gitlab <repo> [<origin>]
on_gitlab() {
  local url=${2:-https://gitlab.com/acme/sub/${1##*/}.git}
  git -C "$1" config "url.$1.origin.git.insteadOf" "$url"
  git -C "$1" remote set-url origin "$url"
}

# The repos named, under $HOME/Dev, on gitlab.com (on_gitlab), with the forge
# on GitLab (glab_forge) and the stand-in glab, asked nothing yet.
#   gitlab_repos <repo>...
gitlab_repos() {
  local r
  for r in "$@"; do on_gitlab "$HOME/Dev/$r"; done
  stub_glab
  glab_forge
}

# What GitLab answers for the project of the key $1: one argument for each
# call, in order.
#   glab_answers <key> <answer>...
glab_answers() {
  local key=$1 n=0 answer
  shift
  mkdir -p "$TMP/glab/$key"
  for answer in "$@"; do n=$((n + 1)); printf '%s\n' "$answer" > "$TMP/glab/$key/$n.json"; done
}

# The Nth call that names the project of the key $1 fails as a whole, as
# when glab cannot reach its host.
glab_fails_at() { mkdir -p "$TMP/glab/$1"; echo 1 > "$TMP/glab/$1/$2.exit"; }

# At the Nth call that names the project of the key $1, GitLab refuses
# glab's token, answering 401, which glab says as "Invalid token".
glab_signed_out_at() { mkdir -p "$TMP/glab/$1"; : > "$TMP/glab/$1/$2.signed-out"; }

# At the Nth call that names the project of the key $1, GitLab answers null
# for it, with no error, as for a project it cannot find or glab's sign-in
# cannot see.
glab_no_project_at() { mkdir -p "$TMP/glab/$1"; : > "$TMP/glab/$1/$2.missing"; }

# The GitLab at the host $1, gitlab.com when it is left out, refuses glab's
# token, as with none for it: `glab api user` and `glab api version` fail
# with 401 Unauthorized, and every GraphQL call with "Invalid token".
#   glab_signed_out [<host>]
glab_signed_out() { mkdir -p "$TMP/glab/hosts/${1:-gitlab.com}"; : > "$TMP/glab/hosts/${1:-gitlab.com}/signed-out"; }

# The GitLab at the host $1 is the version $2, as `glab api version` gives
# it, as 13.12.0 or 16.11.2-ee.
#   glab_version_at <host> <version>
glab_version_at() { mkdir -p "$TMP/glab/hosts/$1"; printf '%s\n' "$2" > "$TMP/glab/hosts/$1/version"; }

# The GitLab at the host $1 is too old for the fields ocnus asks for: every
# GraphQL call to it fails with GitLab's error for a field its schema does
# not have, once it is logged.
#   glab_old_at <host>
glab_old_at() { mkdir -p "$TMP/glab/hosts/$1"; : > "$TMP/glab/hosts/$1/old"; }

# The GitLab at the host $1 serves its pages over plain http, so that each
# merge request it makes or gives has a webUrl that starts http://.
#   glab_http_at <host>
glab_http_at() { mkdir -p "$TMP/glab/hosts/$1"; : > "$TMP/glab/hosts/$1/http"; }

# GitLab cannot find the project of the key $1 when asked for its default
# branch, a branch's newest merge request, or one merge request.
glab_unknown() { mkdir -p "$TMP/glab/$1"; : > "$TMP/glab/$1/unknown"; }

# Every call made to glab, one line each, and how many there were.
glab_calls() { cat "$TMP/glab-calls.log" 2>/dev/null; }
glab_count() { glab_calls | grep -c '' || true; }

# Forget every call to glab, but not what it answers.
glab_reset_calls() { rm -f "$TMP/glab-calls.log" "$TMP/glab-queries.log"; }

# Forget every call to glab, and every answer given so far, for another pass
# in the same case.
glab_reset() {
  rm -rf "$TMP/glab" "$TMP/glab-rebase" "$TMP/glab-calls.log" "$TMP/glab-queries.log"
  mkdir -p "$TMP/glab"
}

# GitLab's answer for one merge request: state $1 (opened, merged, closed or
# locked), URL $2, opened $3 seconds ago, whether it conflicts, $4 (false
# when left out or empty, or true), what its head pipeline came to, $5, as
# GitLab's headPipeline { status } says it: RUNNING when left out, so that
# it is open and not yet ready to merge, SUCCESS, FAILED or another, or none
# for one with no pipeline, whose headPipeline is null; and whether GitLab
# says it can be merged, $6: CAN_BE_MERGED when left out, or another of its
# MergeStatus, as CANNOT_BE_MERGED or CHECKING.
#   mr_answer <state> <URL> <age> [<conflicts>] [<pipeline>] [<mergeStatusEnum>]
mr_answer() {
  jq -cn --arg state "$1" --arg url "$2" --argjson ago "$3" --argjson conflicts "${4:-false}" \
    --arg pipeline "${5:-RUNNING}" --arg status "${6:-CAN_BE_MERGED}" \
    '[{webUrl: $url, state: $state, conflicts: $conflicts, mergeStatusEnum: $status,
       createdAt: ((now | floor) - $ago | todate),
       headPipeline: (if $pipeline == "none" then null else {status: $pipeline} end)}]'
}

# The answer $1, as mr_answer makes it, with the jobs given in its head
# pipeline, each <id>:<name>:<status>, as 11:test:FAILED, and the commit $2
# at its head, or the stand-in's own when it is - .
#   mr_jobs <answer> <head commit|-> <job>...
mr_jobs() {
  local answer=$1 head=$2
  shift 2
  printf '%s' "$answer" | jq -c --arg o "$head" --argjson j "$(printf '%s\n' "$@" |
    jq -Rcs 'split("\n") | map(select(length > 0) | split(":") | {id: (.[0] | tonumber), name: .[1], status: .[2]})')" \
    'map((.headPipeline = ((.headPipeline // {status: "RUNNING"}) + {jobs: $j}))
      + (if $o == "-" then {} else {diffHeadSha: $o} end))'
}
# What GitLab gives as the log of the job $2 of the project of the key $1,
# its trace: the lines after them.
#   glab_job_log <key> <job> <line>...
glab_job_log() {
  local key=$1 job=$2
  shift 2
  mkdir -p "$TMP/glab/$key"
  printf '%s\n' "$@" > "$TMP/glab/$key/job-$job.log"
}

# The answer $1, as mr_answer makes it, with what GitLab says of merging it:
# its detailedMergeStatus $2, such as MERGEABLE, CONFLICT or CI_MUST_PASS,
# the commit at its head $3, when one is given, and whether GitLab squashes
# it when it merges, its squashOnMerge $4: false when left out, or true.
#   mr_merge_status <answer> <detailedMergeStatus> [<head commit>] [<squashOnMerge>]
mr_merge_status() {
  printf '%s' "$1" | jq -c --arg s "$2" --arg o "${3:-}" --argjson q "${4:-false}" \
    'map(. + {detailedMergeStatus: $s, squashOnMerge: $q} + (if $o == "" then {} else {diffHeadSha: $o} end))'
}

# The answer $1, as mr_answer makes it, merged as the commit $2: the merge
# commit GitLab's REST answer gives as its merge_commit_sha.
#   mr_merge_commit <answer> <commit>
mr_merge_commit() { printf '%s' "$1" | jq -c --arg c "$2" 'map(. + {mergeCommitSha: $c})'; }

# The answer $1, as mr_answer makes it, squashed as the commit $2: the
# squash commit GitLab's REST answer gives as its squash_commit_sha.
#   mr_squash_commit <answer> <commit>
mr_squash_commit() { printf '%s' "$1" | jq -c --arg c "$2" 'map(. + {squashCommitSha: $c})'; }

# The project of the key $1 does not allow squash merging, its "Squash
# commits when merging" set to "Do not allow": GitLab says its
# squashReadOnly is true, and each merge request's squashOnMerge false.
#   glab_squash_never <key>
glab_squash_never() { mkdir -p "$TMP/glab/$1"; : > "$TMP/glab/$1/squash.never"; }

# GitLab takes each merge in the project of the key $1 and leaves the merge
# request opened, as in a project that merges through a merge train.
#   glab_merge_train <key>
glab_merge_train() { mkdir -p "$TMP/glab/$1"; : > "$TMP/glab/$1/merge.train"; }

# GitLab merges in the background in the project of the key $1, as from
# 16.5: mergeRequestAccept answers the merge request opened, the first $2
# looks at it after see it locked, 1 when it is left out, and the one after
# that sees what came of the merge.
#   glab_merge_async <key> [<looks>]
glab_merge_async() { mkdir -p "$TMP/glab/$1"; printf '%s\n' "${2:-1}" > "$TMP/glab/$1/merge.async"; }

# Each merge in the project of the key $1 fails inside GitLab, once GitLab
# makes it: the merge request stays opened, with the words $2 as its
# mergeError.
#   glab_merge_fails <key> <GitLab's words>
glab_merge_fails() { mkdir -p "$TMP/glab/$1"; printf '%s\n' "$2" > "$TMP/glab/$1/merge.fails"; }

# GitLab refuses to rebase any merge request of the project of the key $1,
# with 403 and the words $2, as for a token that may not push to its branch.
#   glab_rebase_refused <key> <GitLab's words>
glab_rebase_refused() { mkdir -p "$TMP/glab/$1"; printf '%s\n' "$2" > "$TMP/glab/$1/rebase.err"; }
# The rebases asked of GitLab, a line each: the call's path.
glab_rebases() { glab_calls | sed -n 's/^.*api --method PUT \(.*\/rebase\)$/\1/p'; }

# A push reaches the merge request of the project of the key $1 after GitLab
# is asked about it and before it is merged: its head commit is $2 by then.
#   glab_head_moved <key> <head commit>
glab_head_moved() { mkdir -p "$TMP/glab/$1"; printf '%s\n' "$2" > "$TMP/glab/$1/merge.head"; }

# The merges asked of GitLab, a line each, after --hostname <host> for a
# host but gitlab.com: the merge request, as <path>!<iid>, the head commit
# and whether to squash it.
glab_merges() { glab_calls | sed -n 's/graphql accept //p'; }

# The answer $2, as mr_answer makes it, on the branch $1 alone: the stand-in
# answers for another branch of the project without it.
#   mr_on <branch> <answer>
mr_on() { printf '%s' "$2" | jq -c --arg b "$1" 'map(. + {sourceBranch: $b})'; }

# The answer $2, as mr_answer makes it, into the target branch $1, with the
# commit $3 at its head, as GitLab says of a merge request into another
# branch than the default branch.
#   mr_into <target branch> <answer> <head commit>
mr_into() { printf '%s' "$2" | jq -c --arg b "$1" --arg o "$3" 'map(. + {targetBranch: $b, diffHeadSha: $o})'; }
