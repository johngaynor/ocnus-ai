# GitLab: a stand-in glab that answers from the files a case writes, those
# answers, and the forge set to GitLab. Sourced by test/run.sh.

# A stand-in for `glab`, for the tests of ocnus with the forge on GitLab
# (cli/lib/gitlab.sh), built as stub_gh is in test/helpers/github.sh. It
# answers from the files the case writes for each project, by its key, its
# full path with / as _, as acme_sub_api for acme/sub/api: the project's Nth
# call gets $TMP/glab/<key>/N.json, or the last answer there is, and a
# project with no answers gets []. An answer is a list of merge requests in
# GitLab's shape (mr_answer). Every call must go to gitlab.com, with
# --hostname gitlab.com, or name its project by a URL there: any other is
# refused, as no case means it.
#
# `glab api --hostname gitlab.com graphql -f query=<query>` with each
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
#     mergeStatusEnum, diffHeadSha, targetBranch and headPipeline { status }:
#     the answer's own, else false, CAN_BE_MERGED, null, the project's
#     default branch and a RUNNING pipeline. rootRef is what
#     $TMP/glab/<key>/default says, or main. A call counts once for each
#     project it names. With $TMP/glab/<key>/N.missing, the project's part of
#     its Nth call is null, with no error, as GitLab answers for a project it
#     cannot find or glab's sign-in cannot see (glab_no_project_at); with
#     N.error, it is null with an error at its alias, saying what the file
#     says, and glab exits 1 once it has printed the answer. With N.exit,
#     the whole call fails with that code, saying what N.err says, or that
#     glab could not reach gitlab.com; with N.signed-out, GitLab refuses
#     glab's token, and glab says "Invalid token" (glab_signed_out_at).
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
#     keeping its branch, in every answer of the project.
# Each call goes on a line of glab-calls.log: graphql, then
# <path>:<branch> for each project() of the watch's query, in its order;
# graphql default <path>; graphql newest <path>:<branch>, with :opened for
# an open one; graphql view <path>!<iid>; graphql create <path>
# <source>:<target>; graphql update <path>!<iid>; graphql close
# <path>!<iid>. The text of every query and mutation goes on a line of
# glab-queries.log.
#
# `glab api --hostname gitlab.com user` answers the signed-in user, or, once
# $TMP/glab/signed-out is there (glab_signed_out), fails as GitLab refuses a
# call with no token: 401 Unauthorized (HTTP 401). `glab mr diff <iid>
# --repo https://gitlab.com/<path> --raw` prints what
# $TMP/glab/<key>/<iid>.diff says, and fails without it. Any other command is
# logged as it is, and fails.
stub_glab() {
  mkdir -p "$TMP/glab"
  { printf '#!/usr/bin/env bash\nTMP=%q\n' "$TMP"; cat <<'EOF'
# The key of a project's full path.
key_of() { printf '%s' "${1//\//_}"; }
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

host='' args=()
while [ $# -gt 0 ]; do
  case $1 in
    --hostname) host=$2; shift 2 ;;
    *) args+=("$1"); shift ;;
  esac
done
set -- "${args[@]+"${args[@]}"}"

# glab mr diff <iid> --repo https://gitlab.com/<path> --raw
if [ "${1:-} ${2:-}" = 'mr diff' ] && [ "$#" = 6 ] && [ "$4 $6" = '--repo --raw' ]; then
  printf '%s\n' "$*" >> "$TMP/glab-calls.log"
  case $5 in
    https://gitlab.com/*) ;;
    *) echo "glab stand-in: mr diff names no project on gitlab.com: $5" >&2; exit 2 ;;
  esac
  f=$TMP/glab/$(key_of "${5#https://gitlab.com/}")/$3.diff
  [ -f "$f" ] || { echo 'glab: 404 Not found' >&2; exit 1; }
  cat "$f"
  exit 0
fi

[ "$host" = gitlab.com ] || { echo "glab stand-in: no --hostname gitlab.com in: $*" >&2; exit 2; }

# glab api user: the signed-in user, or 401 with no token.
if [ "$*" = 'api user' ]; then
  printf '%s\n' "$*" >> "$TMP/glab-calls.log"
  if [ -f "$TMP/glab/signed-out" ]; then
    echo '{"message":"401 Unauthorized"}'
    echo 'glab: 401 Unauthorized (HTTP 401)' >&2
    exit 1
  fi
  echo '{"id":1,"username":"acme"}'
  exit 0
fi

if [ "${1:-} ${2:-}" != 'api graphql' ]; then
  printf '%s\n' "$*" >> "$TMP/glab-calls.log"
  echo "glab stand-in: answers only glab api graphql, glab api user and glab mr diff, not: $*" >&2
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
    printf 'graphql create %s %s:%s\n' "$path" "$source" "$target" >> "$TMP/glab-calls.log"
    key=$(key_of "$path")
    if [ -f "$TMP/glab/$key/create.err" ]; then
      jq -cn --arg m "$(cat "$TMP/glab/$key/create.err")" '{data: {mergeRequestCreate: {mergeRequest: null, errors: [$m]}}}'
      exit 0
    fi
    n=$(latest "$key" | jq '[.[].webUrl | capture("/merge_requests/(?<n>[0-9]+)$").n | tonumber] | (max // 0) + 1')
    url=https://gitlab.com/$path/-/merge_requests/$n
    change "$key" '. + [{webUrl: $u, state: "opened", createdAt: (now | todate), sourceBranch: $s,
        targetBranch: $t, title: $title, description: $d}]' \
      --arg u "$url" --arg s "$source" --arg t "$target" --arg title "$title" --arg d "$body"
    jq -cn --arg u "$url" '{data: {mergeRequestCreate: {mergeRequest: {webUrl: $u}, errors: []}}}'
    exit 0
    ;;
  *mergeRequestUpdate*)
    path=$(var_named projectPath) iid=$(var_named iid)
    key=$(key_of "$path") url=https://gitlab.com/$path/-/merge_requests/$iid
    case $query in
      *'state: CLOSED'*)
        printf 'graphql close %s!%s\n' "$path" "$iid" >> "$TMP/glab-calls.log"
        change "$key" 'map(if .webUrl == $u and .state == "opened" then .state = "closed" else . end)' --arg u "$url"
        jq -cn '{data: {mergeRequestUpdate: {mergeRequest: {state: "closed"}, errors: []}}}'
        exit 0
        ;;
    esac
    printf 'graphql update %s!%s\n' "$path" "$iid" >> "$TMP/glab-calls.log"
    set_to='{}'
    for f in title targetBranch description; do
      var_into "$f" v || continue
      set_to=$(jq -c --arg k "$f" --arg v "$v" '. + {($k): $v}' <<< "$set_to")
    done
    change "$key" 'map(if .webUrl == $u then . + $s else . end)' --arg u "$url" --argjson s "$set_to"
    jq -cn --arg u "$url" '{data: {mergeRequestUpdate: {mergeRequest: {webUrl: $u}, errors: []}}}'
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
  log=graphql
  for ((i = 0; i < ${#aliases[@]}; i++)); do log="$log ${paths[i]}:${branches[i]}"; done
  printf '%s\n' "$log" >> "$TMP/glab-calls.log"
  # The fields the query asks for of each merge request.
  asked='[]'
  for f in webUrl state conflicts mergeStatusEnum diffHeadSha targetBranch 'headPipeline { status }'; do
    case $query in *"$f"*) asked=$(jq -c --arg f "${f%% *}" '. + [$f]' <<< "$asked") ;; esac
  done
  roots=false
  case $query in *'repository { rootRef }'*) roots=true ;; esac
  # Each project named counts this call once; then any of them may fail it.
  keys=() calls=()
  for path in "${paths[@]}"; do
    key=$(key_of "$path")
    case " ${keys[*]-} " in *" $key "*) continue ;; esac
    keys+=("$key") calls+=("$(next_call "$key")")
  done
  for ((i = 0; i < ${#keys[@]}; i++)); do
    d=$TMP/glab/${keys[i]} n=${calls[i]}
    if [ -f "$d/$n.exit" ]; then
      if [ -f "$d/$n.err" ]; then cat "$d/$n.err" >&2; else
        echo 'glab: Post "https://gitlab.com/api/graphql": dial tcp: lookup gitlab.com: no such host' >&2
      fi
      exit "$(cat "$d/$n.exit")"
    fi
    [ ! -f "$d/$n.signed-out" ] || gl_error 'Invalid token'
  done
  entries=()
  for ((i = 0; i < ${#aliases[@]}; i++)); do
    key=$(key_of "${paths[i]}")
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
    entries+=("$(answer_at "$key" "$n" |
      jq -c --arg a "${aliases[i]}" --arg b "${branches[i]}" --arg default "$(default_of "$key")" \
        --argjson asked "$asked" --argjson roots "$roots" \
        '[.[] | select((.sourceBranch // $b) == $b)] | sort_by(.createdAt // "") | reverse | .[:1]
        | map({webUrl, state, conflicts: (.conflicts // false), mergeStatusEnum: (.mergeStatusEnum // "CAN_BE_MERGED"),
               diffHeadSha: (.diffHeadSha // null), targetBranch: (.targetBranch // $default),
               headPipeline: (if has("headPipeline") then .headPipeline else {status: "RUNNING"} end)}
              | with_entries(select(.key as $k | $asked | index($k))))
        | {alias: $a, data: ({mergeRequests: {nodes: .}}
            + (if $roots then {repository: {rootRef: $default}} else {} end))}')")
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
key=$(key_of "$path")
unknown=false
[ ! -f "$TMP/glab/$key/unknown" ] || unknown=true
case $query in
  *'mergeRequest(iid:'*)
    iid=$(var_named 'mergeRequest\(iid')
    printf 'graphql view %s!%s\n' "$path" "$iid" >> "$TMP/glab-calls.log"
    latest "$key" | jq -c --arg u "https://gitlab.com/$path/-/merge_requests/$iid" --arg id "head-of-$key-$iid" \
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
    printf 'graphql newest %s:%s%s\n' "$path" "$branch" "$([ "$state" = all ] || printf ':opened')" >> "$TMP/glab-calls.log"
    latest "$key" | jq -c --arg b "$branch" --arg s "$state" --argjson unknown "$unknown" \
      'if $unknown then {data: {project: null}} else
        {data: {project: {mergeRequests: {nodes: ([.[] | select((.sourceBranch // $b) == $b)
          | select($s == "all" or .state == "opened")] | sort_by(.createdAt // "") | reverse | .[:1]
          | map({webUrl}))}}}} end'
    ;;
  *'repository { rootRef }'*)
    printf 'graphql default %s\n' "$path" >> "$TMP/glab-calls.log"
    jq -cn --arg d "$(default_of "$key")" --argjson unknown "$unknown" \
      'if $unknown then {data: {project: null}} else {data: {project: {repository: {rootRef: $d}}}} end'
    ;;
  *) echo "glab stand-in: cannot answer: $query" >&2; exit 2 ;;
esac
EOF
  } > "$TMP/bin/glab"
  chmod +x "$TMP/bin/glab"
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

# Give the repo $1, made by make_git_repo, the origin
# https://gitlab.com/acme/sub/<its folder's name>.git, a project in a
# subgroup, which is what GitLab is asked about. git turns it into the repo's
# local origin, $1.origin.git (url.<base>.insteadOf), so that it still
# pushes to and fetches from there.
on_gitlab() {
  local url=https://gitlab.com/acme/sub/${1##*/}.git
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
# when glab cannot reach gitlab.com.
glab_fails_at() { mkdir -p "$TMP/glab/$1"; echo 1 > "$TMP/glab/$1/$2.exit"; }

# At the Nth call that names the project of the key $1, GitLab refuses
# glab's token, answering 401, which glab says as "Invalid token".
glab_signed_out_at() { mkdir -p "$TMP/glab/$1"; : > "$TMP/glab/$1/$2.signed-out"; }

# At the Nth call that names the project of the key $1, GitLab answers null
# for it, with no error, as for a project it cannot find or glab's sign-in
# cannot see.
glab_no_project_at() { mkdir -p "$TMP/glab/$1"; : > "$TMP/glab/$1/$2.missing"; }

# glab has no token: `glab api user` fails with 401 Unauthorized.
glab_signed_out() { mkdir -p "$TMP/glab"; : > "$TMP/glab/signed-out"; }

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
  rm -rf "$TMP/glab" "$TMP/glab-calls.log" "$TMP/glab-queries.log"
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

# The answer $2, as mr_answer makes it, on the branch $1 alone: the stand-in
# answers for another branch of the project without it.
#   mr_on <branch> <answer>
mr_on() { printf '%s' "$2" | jq -c --arg b "$1" 'map(. + {sourceBranch: $b})'; }

# The answer $2, as mr_answer makes it, into the target branch $1, with the
# commit $3 at its head, as GitLab says of a merge request into another
# branch than the default branch.
#   mr_into <target branch> <answer> <head commit>
mr_into() { printf '%s' "$2" | jq -c --arg b "$1" --arg o "$3" 'map(. + {targetBranch: $b, diffHeadSha: $o})'; }
