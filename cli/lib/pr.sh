# ocnus pr: open, read and close the pull requests of a card's task on the
# forge, through the forge layer (forge.sh), so that no skill or prompt runs
# the forge's own tool, such as gh. Sourced by cli/ocnus.
#
#   ocnus pr check <space> <card>
#   ocnus pr open <space> <card> <repo> --base <branch> --title <title> --body-file <file>
#   ocnus pr view <URL> [--json]
#   ocnus pr checks <URL> [--json]
#   ocnus pr diff <URL>
#   ocnus pr close <URL>
#
# Merging stays the human's: there is no `ocnus pr merge`. A usage error, a
# repo the task has no worktree of, or a file that cannot be read is refused
# before the forge is asked anything. check, view, checks and diff only read, so a
# worktree's copy runs them, as it runs the other reads, and the guard
# refuses open and close there, which change a pull request (guard.sh).

PR_USAGE='usage: ocnus pr check <space> <card>
       ocnus pr open <space> <card> <repo> --base <branch> --title <title> --body-file <file>
       ocnus pr view <url> [--json]
       ocnus pr checks <url> [--json]
       ocnus pr diff <url>
       ocnus pr close <url>'

cmd_pr() {
  local sub=${1:-}
  [ "$#" -eq 0 ] || shift
  case $sub in
    check) pr_check "$@" ;;
    open) pr_open "$@" ;;
    view) pr_view "$@" ;;
    checks) pr_checks "$@" ;;
    diff) pr_diff "$@" ;;
    close) pr_close "$@" ;;
    *) die "$PR_USAGE" ;;
  esac
}

# Stop unless the forge's tool is on the PATH. The commands but check leave
# whether it is signed in to the forge to say, as why its call failed.
pr_cli() {
  forge_cli ||
    die "$FORGE_CLI is not installed, so $FORGE_NAME cannot be asked about ${FORGE_PULL}s. Install it ($FORGE_CLI_URL), then sign in with: $FORGE_LOGIN"
}

# The card's ID in upper case, from a space and a card that are both there,
# with its task's folder in PR_TASK and the space's in PR_DIR, or stop.
#   pr_task <space> <card> <usage>
PR_DIR='' PR_TASK='' PR_CARD=''
pr_task() {
  local name=$1 card=$2
  PR_DIR=$(space_dir "$name") || exit 1
  [[ $card =~ $CARD_RE ]] || die "'$card' is not a card ID like ABC-122. $3"
  PR_CARD=$(printf '%s' "$card" | tr '[:lower:]' '[:upper:]')
  PR_TASK=$(task_folder "$PR_DIR" "$PR_CARD") || exit 1
}

# Stop unless the text is a link to a pull request on the forge.
#   pr_url <text> <usage>
pr_url() {
  forge_pull "$1" || die "'$1' is not a link to a $FORGE_PULL on $FORGE_NAME. $2"
}

# ocnus pr check <space> <card>: whether the forge's tool is signed in, for
# the card's worktrees, which on GitLab is to the host of each one's origin,
# then for each worktree of the card's task its repo on the forge and its
# default branch there, and for a repo stacked on another branch
# (stack_rows) the newest pull request from that branch, that of the slice
# the repo sits on, the slice below or one further down:
#   forge      GitHub, gh is signed in
#   api        acme/api, default branch main, stacked on feat/abc-121-x: <URL>
# or, where that slice has no work of its own on that branch, and so opens
# no pull request from it (stack_below_works), that there is none to wait
# for, without asking the forge.
# It stops at the first thing that fails, exiting 1, saying what to run, as
# for a GitLab of your own older than ocnus needs (forge_auth).
pr_check() {
  local usage='Usage: ocnus pr check <space> <card>' rows sep=$'\x1f' j wt folder line repo base r u b s below code=0
  [ "$#" -eq 2 ] || die "$usage"
  pr_task "$1" "$2" "$usage"
  task_worktrees "$PR_DIR" "$PR_TASK" "$PR_CARD" || die "$TASK_WHY"
  rows=$(stack_rows "$1" "$PR_CARD" 2>/dev/null) || rows=''
  pr_cli
  FORGE_SIGN_IN_WITH=''
  forge_auth ${TASK_WTS[@]+"${TASK_WTS[@]}"} || code=$?
  case $code in
    0) ;;
    2) die "$FORGE_WHY" ;;
    *) die "$FORGE_CLI is not signed in to $FORGE_NAME: $FORGE_WHY. Sign in with: ${FORGE_SIGN_IN_WITH:-$FORGE_LOGIN}" ;;
  esac
  printf '%-10s %s\n' forge "$FORGE_NAME, $FORGE_CLI is signed in"
  for ((j = 0; j < ${#TASK_WTS[@]}; j++)); do
    wt=${TASK_WTS[j]} folder=${TASK_WTS[j]##*/}
    forge_repo "$wt" || die "$folder: $FORGE_WHY. Give it an origin on $FORGE_NAME with: git -C $wt remote add origin <the repo's URL>"
    repo=$FORGE_REPO
    forge_default "$wt" || die "$folder: $FORGE_NAME could not give the default branch of $repo: $FORGE_WHY"
    line="$repo, default branch $FORGE_DEFAULT"
    base='' below=''
    while IFS=$sep read -r r u b _ _ _ _ s; do
      [ "$r" != "$folder" ] || base=$b below=${s:-$u}
    done <<< "$rows"
    if [ -n "$base" ] && [ "$base" != "$FORGE_DEFAULT" ] && [ -n "$below" ] &&
      ! stack_below_works "$1" "$below" "$folder" "$wt" "$base"; then
      line="$line, stacked on $base: no $FORGE_PULL to wait for, as $below has no commits of its own there"
    elif [ -n "$base" ] && [ "$base" != "$FORGE_DEFAULT" ]; then
      forge_newest "$wt" "$base" ||
        die "$folder: $FORGE_NAME could not give the $FORGE_PULL of $base, the branch it is stacked on: $FORGE_WHY"
      line="$line, stacked on $base: ${FORGE_URL:-no $FORGE_PULL yet}"
    fi
    printf '%-10s %s\n' "$folder" "$line"
  done
}

# ocnus pr open <space> <card> <repo> --base <branch> --title <title>
# --body-file <file>: open a pull request from the branch of the task's
# worktree <repo>, its folder in the task, into the base given, or update the
# one open on that branch (forge_open), and print its URL.
pr_open() {
  local usage='Usage: ocnus pr open <space> <card> <repo> --base <branch> --title <title> --body-file <file>'
  local name=${1:-} card=${2:-} repo=${3:-} base='' title='' body='' wt head names f
  [ "$#" -ge 3 ] || die "$usage"
  shift 3
  while [ "$#" -gt 0 ]; do
    case $1 in
      --base | --title | --body-file)
        [ "$#" -ge 2 ] && [ -n "$2" ] || die "$1 needs a value. $usage"
        case $1 in
          --base) base=$2 ;;
          --title) title=$2 ;;
          --body-file) body=$2 ;;
        esac
        shift 2
        ;;
      *) die "unknown option for pr open: $1. $usage" ;;
    esac
  done
  [ -n "$base" ] && [ -n "$title" ] && [ -n "$body" ] || die "pr open needs --base, --title and --body-file. $usage"
  pr_task "$name" "$card" "$usage"
  wt=$PR_TASK/$repo
  case $repo in '' | . | .. | */*) wt='' ;; esac
  if [ -z "$wt" ] || [ ! -f "$wt/.git" ] || [ -L "$wt" ]; then
    names=''
    for f in "$PR_TASK"/*; do
      [ -f "$f/.git" ] && [ ! -L "$f" ] || continue
      names="$names${names:+, }${f##*/}"
    done
    die "$PR_CARD's task has no worktree called '$repo'. Its worktrees: ${names:-none}. Nothing was opened."
  fi
  head=$(git -C "$wt" symbolic-ref -q --short HEAD 2>/dev/null) ||
    die "the worktree $repo is not on a branch, so it has no $FORGE_PULL to open. Nothing was opened."
  [ -f "$body" ] && [ -r "$body" ] || die "cannot read the description in $body. Nothing was opened."
  pr_cli
  forge_open "$wt" "$base" "$head" "$title" "$body" || die "$repo: $FORGE_WHY"
  say "$FORGE_URL"
}

# ocnus pr view <URL> [--json]: a pull request. --json prints forge_view's
# line, for programs and agents. Plain, it prints its URL and title, then a
# line each for its state, its branches, whether it is in conflict and how
# many commits it has, then its description.
pr_view() {
  local usage='Usage: ocnus pr view <url> [--json]' json=0 out
  [ "$#" -ge 1 ] && [ "$#" -le 2 ] || die "$usage"
  case ${2:-} in
    '') ;;
    --json) json=1 ;;
    *) die "unknown option for pr view: $2. $usage" ;;
  esac
  pr_url "$1" "$usage"
  command -v jq >/dev/null 2>&1 || die "jq is not installed, so ${FORGE_NAME}'s answer cannot be read."
  pr_cli
  if [ "$json" = 1 ]; then
    forge_view "$1" || die "$FORGE_WHY"
    return 0
  fi
  out=$(mktemp) || die "could not make a file for ${FORGE_NAME}'s answer."
  if ! forge_view "$1" > "$out"; then
    rm -f "$out"
    die "$FORGE_WHY"
  fi
  jq -r '"\(.url)\n\(.title // "")\n"
    + "state     \(.state)\n"
    + "branches  \(.base) <- \(.head)\n"
    + "conflict  \(if .conflict then "yes" else "no" end)\n"
    + "commits   \(.commits | length)\n"
    + (if (.body // "") == "" then "" else "\n\(.body)" end)' "$out"
  rm -f "$out"
}

# ocnus pr checks <URL> [--json]: the checks on a pull request's newest
# commit (forge_checks), for an agent woken for one that failed. --json
# prints forge_checks's line. Plain, it prints the pull request's URL, the
# commit at its head, a line for each check, its state, its name and its
# link, then the log of each that failed, under its name.
pr_checks() {
  local usage='Usage: ocnus pr checks <url> [--json]' json=0 out
  [ "$#" -ge 1 ] && [ "$#" -le 2 ] || die "$usage"
  case ${2:-} in
    '') ;;
    --json) json=1 ;;
    *) die "unknown option for pr checks: $2. $usage" ;;
  esac
  pr_url "$1" "$usage"
  command -v jq >/dev/null 2>&1 || die "jq is not installed, so ${FORGE_NAME}'s answer cannot be read."
  pr_cli
  out=$(mktemp) || die "could not make a file for ${FORGE_NAME}'s answer."
  if ! forge_checks "$1" > "$out"; then
    rm -f "$out"
    die "$FORGE_WHY"
  fi
  if [ "$json" = 1 ]; then
    cat "$out"
  else
    jq -r '"\(.url)\nhead      \(if .head == "" then "-" else .head end)\n"
      + (if (.checks | length) == 0 then "\nno checks on its newest commit\n"
         else "\n" + (.checks | map("\(.state | . + (" " * (9 - length)))\(.name)\(if .link == "" then "" else "  \(.link)" end)\n") | add) end)
      + ([.checks[] | select(.state == "failed" and .log != "") | "\n\(.name) failed:\n\(.log)\n"] | add // "")' "$out"
  fi
  rm -f "$out"
}

# ocnus pr diff <URL>: a pull request's diff (forge_diff).
pr_diff() {
  local usage='Usage: ocnus pr diff <url>'
  [ "$#" -eq 1 ] || die "$usage"
  pr_url "$1" "$usage"
  pr_cli
  forge_diff "$1" || die "$FORGE_WHY"
}

# ocnus pr close <URL>: close a pull request without merging it, keeping its
# branch (forge_close).
pr_close() {
  local usage='Usage: ocnus pr close <url>'
  [ "$#" -eq 1 ] || die "$usage"
  pr_url "$1" "$usage"
  pr_cli
  forge_close "$1" || die "$FORGE_WHY"
  say "Closed $1 without merging it. Its branch is kept."
}
