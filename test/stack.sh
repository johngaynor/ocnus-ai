# Tests for stacking slices (cli/lib/stack.sh): a slice that starts on the
# slice below's branch once that slice has passed its review step, `task
# stack`, `task restack`, the slice below that `task log` gives each card,
# and ocnus's watch moving a stacked slice's pull request into the default
# branch once the one below has merged. They run on
# a real git repo whose origin, a bare repo, stands in for GitHub, with
# stand-ins for gh, Linear, Herdr and herdr-core. Sourced by test/run.sh.

# question_cost and sent_body, for the question about what blocks a slice.
. "${BASH_SOURCE[0]%/*}/shared/linear.sh"

# --- the repo, the cards and the watch --------------------------------------

# A real repo at $1 with one commit on main, cloned from a bare origin at
# $1.origin.git, which git reaches as https://github.com/acme/<its folder's
# name>.git, the address GitHub is asked about (url.<base>.insteadOf).
make_repo() {
  local url=https://github.com/acme/${1##*/}.git
  mkdir -p "$(dirname "$1")"
  git init -q -b main "$1.seed"
  git -C "$1.seed" commit -q --allow-empty -m init
  git clone -q --bare "$1.seed" "$1.origin.git"
  git clone -q "$1.origin.git" "$1"
  rm -rf "$1.seed"
  git -C "$1" config "url.$1.origin.git.insteadOf" "$url"
  git -C "$1" remote set-url origin "$url"
}
# Commit the file $2 on the branch of the worktree $1, holding $3, or its own
# name when left out.
commit_in() {
  mkdir -p "$(dirname "$1/$2")"
  printf '%s\n' "${3:-$2}" > "$1/$2"
  git -C "$1" add "$2"
  git -C "$1" commit -q -m "change $2"
}
# The subjects of the commits of the worktree $1 that $2 does not hold,
# newest first, a line each.
own_commits() { git -C "$1" log --format=%s "$2..HEAD"; }
# The commit origin has on the branch $2 of the repo $1, or nothing.
on_origin() { git -C "$1" ls-remote origin "refs/heads/$2" | cut -f1; }
# A clone of the origin of the repo $1, on its branch $2, for a change made
# elsewhere, as GitHub or another machine makes one.
elsewhere() {
  rm -rf "$TMP/elsewhere"
  git clone -q "$(git -C "$1" remote get-url origin)" "$TMP/elsewhere"
  git -C "$TMP/elsewhere" checkout -q "$2"
}
# Merge the branch $2 into the branch $3, main when left out, on the origin
# of the repo $1, with a merge commit, as GitHub merges a pull request.
merge_on_origin() {
  elsewhere "$1" "${3:-main}"
  git -C "$TMP/elsewhere" merge -q --no-ff -m "Merge $2" "origin/$2"
  git -C "$TMP/elsewhere" push -q origin "${3:-main}"
}
# Commit the file $3, holding $4, on the branch $2 of the origin of the repo
# $1, as a push from elsewhere would.
commit_on_origin() {
  elsewhere "$1" "$2"
  commit_in "$TMP/elsewhere" "$3" "$4"
  git -C "$TMP/elsewhere" push -q origin "$2"
}

# Squash the branch $2 into the branch $4, main when left out, on the origin
# of the repo $1, as GitHub or GitLab merges a pull request by squash: one
# commit of its own on $4, which holds none of the branch's. The branch's
# head goes to the ref $3 on origin first, where the forge keeps the pull
# request's head.
#   squash_on_origin <repo> <branch> <ref> [<into>]
squash_on_origin() {
  git -C "$1" push -q origin "$(on_origin "$1" "$2"):$3"
  elsewhere "$1" "${4:-main}"
  git -C "$TMP/elsewhere" merge -q --squash "origin/$2" >/dev/null
  git -C "$TMP/elsewhere" commit -q -m "Squash $2"
  git -C "$TMP/elsewhere" push -q origin "${4:-main}"
}
# Rebase the branch $2 onto the branch $4, main when left out, on the origin
# of the repo $1, and bring $4 up to it, as GitHub's rebase merge and
# GitLab's merge after a rebase merge a pull request: each of the branch's
# commits is made again on $4, by the forge, so that none of the branch's
# own is in $4, even where it could have gone in as it is. The branch's head
# goes to the ref $3 on origin first, where the forge keeps the pull
# request's head.
#   rebase_on_origin <repo> <branch> <ref> [<into>]
rebase_on_origin() {
  git -C "$1" push -q origin "$(on_origin "$1" "$2"):$3"
  elsewhere "$1" "$2"
  git -C "$TMP/elsewhere" -c user.name=forge -c user.email=forge@forge \
    rebase -q --force-rebase "origin/${4:-main}" >/dev/null
  git -C "$TMP/elsewhere" push -q origin "HEAD:refs/heads/${4:-main}"
}
# Merge api's branch $2 into its branch $3 on origin, by $1: squash, merge,
# a merge commit, ff, a fast-forward, or rebase, as the forge merges a pull
# request, its head kept at the ref $4 on origin first; or gl-rebase, as
# GitLab merges one after a rebase: it makes each commit of the branch again
# on $3, pushes them to the branch, keeps that head at the ref, then brings
# $3 up to it, so that the ref holds none of the branch's commits as they
# were. MERGED_AS is then the commit it merged as, the head of $3, which the
# forge gives as the pull request's merge_commit_sha.
#   merge_by <squash|merge|ff|rebase|gl-rebase> <branch> <into> <ref>
MERGED_AS=''
merge_by() {
  # The branch may hold commits made elsewhere, as by an earlier merge_by,
  # which api does not have until it fetches them.
  git -C "$API" fetch -q origin
  case $1 in
    squash) squash_on_origin "$API" "$2" "$4" "$3" ;;
    rebase) rebase_on_origin "$API" "$2" "$4" "$3" ;;
    merge)
      git -C "$API" push -q origin "$(on_origin "$API" "$2"):$4"
      merge_on_origin "$API" "$2" "$3"
      ;;
    ff) git -C "$API" push -q origin "$(on_origin "$API" "$2"):$4" "$(on_origin "$API" "$2"):refs/heads/$3" ;;
    gl-rebase)
      elsewhere "$API" "$2"
      git -C "$TMP/elsewhere" -c user.name=forge -c user.email=forge@forge \
        rebase -q --force-rebase "origin/$3" >/dev/null
      git -C "$TMP/elsewhere" push -q -f origin "HEAD:refs/heads/$2" "HEAD:$4" "HEAD:refs/heads/$3"
      ;;
    *) fail "merge_by takes squash, merge, ff, rebase or gl-rebase, not '$1'" ;;
  esac
  MERGED_AS=$(on_origin "$API" "$3")
}
# Whether the commit $1 is in api's main on origin.
in_main() {
  git -C "$API" fetch -q origin main
  git -C "$API" merge-base --is-ancestor "$1" origin/main
}

# Give the case what the demo $1, such as stacked_demo, makes, afresh, for
# another row of a table-driven case. The first call for a demo runs it and
# keeps what it made in the case's folder, $TMP/afresh.<demo>, with the
# shell variables it set beside it, as stacked_vars gives them; each call
# after it puts that back, as stacked_copy does, so that each row starts
# from the same place.
#   demo_afresh <demo>
demo_afresh() {
  local keep=$TMP/afresh.$1 name
  if [ ! -d "$keep" ]; then
    "$1"
    mkdir "$keep"
    for name in $(ls -A "$TMP"); do
      case $name in afresh.* | repo) continue ;; esac
      cp -pR "$TMP/$name" "$keep/$name" || fail "could not keep what $1 made"
    done
    stacked_vars > "$keep.vars"
  else
    stacked_copy "$keep" "$keep.vars" || fail "could not put back what $1 made"
  fi
}

# How many merges the card $1 has.
merged_rows() { store_q "select count(*) from handoffs where card = '$1' and step = 'pr' and status = 'done' and next = 'merged'"; }
# Record the card $1's hand-off, a line of the block for each argument after.
hand() {
  local card=$1 out
  shift
  out=$(printf '%s\n' "$@" | "$E" task handoff demo "$card" 2>&1) || fail "could not record $card's hand-off: $out"
}
# The card $1's review step hands on to its pull request.
reviewed() { hand "$1" 'step: review' 'status: done' 'next: pr' 'summary: Every Done when item is met.'; }
# The card $1's pull request, $2, waits on the human to merge it.
pr_waits() {
  hand "$1" 'step: pr' 'status: needs-human' "question: Merge $2." 'options: merged | a change you want made | stop here'
}

PR1=https://github.com/acme/api/pull/7
PR2=https://github.com/acme/api/pull/8
PR3=https://github.com/acme/api/pull/9

# What GitHub answers about api from now on: the answers given, as pr_on,
# pr_base and pr_answer make them, as one.
gh_now() { rm -rf "$TMP/gh/api"; gh_answers api "$(pr_all "$@")"; }
# The pull request $2 of the branch $1, in the state $3, into the branch $4,
# main when left out, with the commit $5 at its head when one is given.
pr_of() {
  local answer
  answer=$(pr_answer "$3" "$2" 600)
  [ -z "${4:-}" ] || answer=$(pr_base "$4" "$answer" "${5:-}")
  pr_on "$1" "$answer"
}
# The calls that moved a pull request into another branch, a line each.
retargets() { gh_calls | grep '^pr edit ' || true; }

# What Linear answers next, from its next call on: one argument for each
# call, in order.
linear_next() {
  rm -rf "$TMP/linear" "$TMP/curl-calls.log" "$TMP/curl-stdin.log"
  mkdir -p "$TMP/linear"
  [ "$#" = 0 ] || linear_answers "$@"
}
# A blocker of a slice of ABC-100, as blocked_card_answer and waiting_card
# take it: the card $1, in Lab's status $2, In Progress when left out,
# sliced from $3, ABC-100 when left out.
slice_below() { printf '{"%s":{"status":"%s","parent":"%s"}}' "$1" "${2:-In Progress}" "${3:-ABC-100}"; }
# What Linear answers a `task start` of the card $1, titled $2, of the type
# feat, in Todo, a slice of ABC-100, blocked by the cards $3, as
# blocked_card_answer takes them: the card, then the question and the answer
# of its move to In Progress. They are added to ANSWERS.
ANSWERS=()
start_answers() {
  ANSWERS+=("$(blocked_card_answer "$1" "$2" feat Todo "${3:-}" ABC-100)" "$(move_answer "$1" Todo)"
    "$(moved_answer 'In Progress')")
}
# What Linear answers the stack pass's question about the card $1: the cards
# it blocks, a JSON list of waiting_card's, or none. It is added to ANSWERS.
above_answer() { ANSWERS+=("$(blocks_answer "$1" 'In Progress' "${2:-[]}")"); }
# What Linear answers the watch's record of the card $1's merge: the question
# and the answer of its move to Done, then the chain's question about the
# cards it blocks, which names none that waits. They are added to ANSWERS.
merge_answers() { ANSWERS+=("$(move_answer "$1" 'In Review')" "$(moved_answer Done)" "$(blocks_answer "$1" Done)"); }
# What Linear answers when asked what blocks some slices (stack_needs): $1,
# the cards that block each, as {"ABC-102":["ABC-101"]}, beside a card each
# is related to.
needs_answer() {
  jq -cn --argjson needs "$1" '{data: {issues: {nodes: [$needs | to_entries[]
    | {identifier: .key, inverseRelations: {nodes: ([{type: "related", issue: {identifier: "ABC-999"}}]
        + [.value[] | {type: "blocks", issue: {identifier: .}}])}}]}}}'
}

# The space demo, whose team is ABC, with the real repo api, herdr-core
# running, stand-ins for gh and Linear, a Linear key, git's own name and
# address for the rebases ocnus makes, a catch-up of the watch that has just
# run, and stacking on, unless $1 is off. ABC-100 was sliced into ABC-101,
# ABC-102 and ABC-103, each blocked by the slices of ABC-100 it needs, as
# each case's answers from Linear give them: in most, each slice needs the
# one before it, and in others ABC-103 needs ABC-101 alone, or ABC-101 and
# ABC-102, or a slice needs none.
stack_demo() {
  git config --global user.name t
  git config --global user.email t@t
  space_made demo
  make_repo "$HOME/Dev/api"
  space_repo_made demo "$HOME/Dev/api"
  space_team_made demo ABC
  API=$HOME/Dev/api T=$P/demo/tasks
  export LINEAR_API_KEY=$KEY
  stub_linear
  stub_core
  stub_gh
  stub_sleep
  ready_ran 0
  [ "${1:-on}" = off ] || "$E" stack on >/dev/null || fail "could not turn stacking on"
  B1=feat/abc-101-first-slice B2=feat/abc-102-second-slice B3=feat/abc-103-third-slice
  W1=$T/abc-101-first-slice/api W2=$T/abc-102-second-slice/api W3=$T/abc-103-third-slice/api
}
# Start the slice $1, titled $2, blocked by the cards $3, with task start, as
# the human would.
start_slice() {
  local out
  ANSWERS=()
  start_answers "$1" "$2" "${3:-}"
  linear_next "${ANSWERS[@]}"
  out=$("$E" task start demo "$1" 2>&1) || fail "task start $1 exited non-zero: $out"
}
# Run one pass of ocnus's watch, in a terminal of its own, leaving what it
# said in MERGES_OUT and its exit code in MERGES_CODE, and fail when it
# exits non-zero.
merges_pass() {
  MERGES_CODE=0
  MERGES_OUT=$(HC_TERMINAL_ID=t9 "$E" task merges --once 2>&1) || MERGES_CODE=$?
  [ "$MERGES_CODE" = 0 ] || fail "the watch's pass exited $MERGES_CODE: $MERGES_OUT"
}

# ABC-101 started, with a commit of its own, past its review step, its
# branch pushed and its pull request open, checks pending; then a pass of the
# watch that starts ABC-102 on it, with Linear's answers for both. It takes
# 6 s or so, and over 40 cases start from it, so in a run it is built once,
# by stacked_once, and each case starts from a copy of that (stacked_copy).
# A case with no run's folder, as run.sh --case alone, builds it itself, as
# does one whose run could not build it.
stacked_demo() {
  local run=${TMP%/*} built=''
  case ${run##*/}/${TMP##*/} in
    ocnus-test-run.?*/case.?*) ! stacked_once "$run" || IFS= read -r built < "$run/stacked" || built='' ;;
  esac
  if [ -z "$built" ] || [ "${#built}" != "${#TMP}" ]; then
    stacked_build
  else
    stacked_copy "$built" "$run/stacked.vars" || fail "could not copy the run's stacked demo from $built"
  fi
}
# Build what stacked_demo gives a case, in the case's own folder.
stacked_build() {
  stack_demo
  start_slice ABC-101 'First slice'
  commit_in "$W1" one.txt
  reviewed ABC-101
  git -C "$W1" push -q -u origin "$B1"
  pr_waits ABC-101 "$PR1"
  gh_now "$(pr_of "$B1" "$PR1" OPEN)"
  ANSWERS=()
  above_answer ABC-101 "[$(waiting_card ABC-102 Todo "$(slice_below ABC-101)" both ABC-100)]"
  start_answers ABC-102 'Second slice' "$(slice_below ABC-101)"
  linear_next "${ANSWERS[@]}"
  merges_pass
}
# stacked_once <run's folder>: make sure the run has its one build of
# stacked_demo, and succeed once it has. The first case of the run to get
# here builds it, under the lock folder stacked.lock, which mkdir makes for
# one case alone, and the others wait until it is there. It is built in a
# subshell, set up as a case of its own is, in a folder of the run's made as
# each case's is, case.XXXXXX, so that its path is as long as each case's.
# Then the folder's path goes in <folder>/stacked, and the shell variables
# the build set, which each copy sets too, in <folder>/stacked.vars. What the
# build printed goes in <folder>/stacked.out. Fails, and the case builds it
# itself, when the build fails, or the case building it has gone without
# building it.
stacked_once() {
  local d=$1/stacked pid=''
  [ -f "$d" ] && return 0
  if mkdir "$d.lock" 2>/dev/null; then
    echo "$$" > "$d.lock/pid"
    if (
      failures=0
      OCNUS_TEST_RUN_DIR=$1
      setup
      stacked_build
      [ "$failures" = 0 ] && stacked_vars > "$d.vars" && printf '%s\n' "$TMP" > "$d.tmp"
    ) > "$d.out" 2>&1 && mv "$d.tmp" "$d"; then
      return 0
    fi
    : > "$d.failed"
    return 1
  fi
  until [ -f "$d" ]; do
    [ ! -e "$d.failed" ] || return 1
    [ ! -f "$d.lock/pid" ] || IFS= read -r pid < "$d.lock/pid" || pid=''
    if [ -n "$pid" ] && ! kill -0 "$pid" 2>/dev/null && [ ! -f "$d" ]; then return 1; fi
    /bin/sleep 0.05
  done
}
# The shell variables stacked_build sets, as lines that set them again.
stacked_vars() {
  local v
  for v in API T B1 B2 B3 W1 W2 W3 MERGES_OUT MERGES_CODE; do printf '%s=%q\n' "$v" "${!v}"; done
  printf 'ANSWERS=('
  printf '%q ' ${ANSWERS[@]+"${ANSWERS[@]}"}
  printf ')\n'
}
# stacked_copy <the build's folder> <its variables>: give the case what
# stacked_build left in the folder, and the shell variables it set, with the
# folder's path in them made the case's own. The worktrees' git files, the
# origin's url.<path>.insteadOf, the stand-ins and their logs, Herdr's and
# Claude Code's links and the hand-off store all hold it. The repo is the
# case's own, which setup made as it made the build's, so it is not copied.
stacked_copy() {
  local from=$1 name f
  for name in $(ls -A "$from"); do
    [ "$name" != repo ] || continue
    rm -rf "${TMP:?}/$name" && cp -pR "$from/$name" "$TMP/$name" || return 1
    # Links first, whose targets grep does not read.
    while IFS= read -r f; do
      [ -n "$f" ] || continue
      case $(readlink "$f") in "$from"/*) ln -sfn "$TMP$(readlink "$f" | cut -c"$((${#from} + 1))"-)" "$f" || return 1 ;; esac
    done <<< "$(find "$TMP/$name" -type l)"
    while IFS= read -r f; do
      [ -n "$f" ] || continue
      if [ "$(head -c 15 "$f")" = 'SQLite format 3' ]; then
        stacked_store "$f" "$from" "$TMP" || return 1
      else
        OLD=$from NEW=$TMP perl -0777 -pi -e 's/\Q$ENV{OLD}\E/$ENV{NEW}/g' "$f" || return 1
      fi
    done <<< "$(grep -rlF -- "$from" "$TMP/$name" || true)"
  done
  eval "$(OLD=$from NEW=$TMP perl -pe 's/\Q$ENV{OLD}\E/$ENV{NEW}/g' "$2")" || return 1
  export LINEAR_API_KEY=$KEY
  # The watch's catch-up ran just now, as the build left it.
  ready_ran 0
}
# stacked_store <the store> <old> <new>: put <new> in place of <old> in each
# value of each table of the SQLite file, as in the paths of tasks and
# worktrees.
stacked_store() {
  local sql old=${2//\'/\'\'} new=${3//\'/\'\'}
  sql=$(sqlite3 "$1" "select 'update \"' || m.name || '\" set \"' || p.name || '\" = replace(\"' || p.name || '\", ''$old'', ''$new'')
    where instr(\"' || p.name || '\", ''$old'');' from sqlite_master m, pragma_table_info(m.name) p where m.type = 'table'") &&
    sqlite3 "$1" "$sql"
}

# --- a stack handed over whole ----------------------------------------------

# Run the CLI's own function $1, with the arguments after it, as the case's
# copy of ocnus runs it, printing what it prints and exiting as it exits.
#   lib_call <function> [<argument>...]
lib_call() {
  sed '/^# --- the rest of the CLI/,$d' "$E" > "$REPO/cli/head"
  {
    cat "$REPO/cli/head"
    # shellcheck disable=SC2016
    printf 'for part in "$REPO"/cli/lib/*.sh; do . "$part"; done\n'
    printf '%q ' "$@"
    printf '\n'
  } > "$REPO/cli/call"
  bash "$REPO/cli/call"
}
# Record the card $1's hand-off of demo straight into the store: the step
# $2, the status $3 and what comes next $4.
slice_at() {
  store_q "insert into handoffs (at, space, card, step, status, next)
    values ('2026-12-01T09:00:00Z', 'demo', '$1', '$2', '$3', nullif('${4:-}', ''));" >/dev/null
}

# The slices of a stack, as a handover hands them over whole (stack_group):
# from any slice of it, each card linked to it through a slice below, down
# and up, the bottom first, and slices as high as each other in the order of
# their IDs. A slice that has merged links nothing, so two stacks that met
# at it are two, and one handed over is no part of the stack here. A card in
# no stack, or one that has ended, is a stack of one.
case_stack_group_lists_the_slices_bottom_first() {
  stack_demo
  local out
  printf 'step: define\nstatus: done\nnext: plan\nsummary: Done.\n' | LINEAR_API_KEY='' "$E" task handoff demo ABC-9 >/dev/null ||
    fail "could not make the store"
  slice_at ABC-100 pr done merged
  slice_at ABC-105 handover done
  for out in ABC-99 ABC-101 ABC-102 ABC-103 ABC-104; do slice_at "$out" build done review; done
  stack_recorded demo ABC-101 ABC-100 api main
  stack_recorded demo ABC-99 ABC-100 api main
  stack_recorded demo ABC-103 ABC-102 api feat/abc-102-second-slice
  stack_recorded demo ABC-102 ABC-101 api feat/abc-101-first-slice
  stack_recorded demo ABC-104 ABC-101 api feat/abc-101-first-slice
  stack_recorded demo ABC-105 ABC-103 api feat/abc-103-third-slice
  out=$(lib_call stack_group demo ABC-103 2>&1) || fail "stack_group exited non-zero: $out"
  [ "$out" = $'ABC-101\nABC-102\nABC-104\nABC-103' ] || fail "the stack of ABC-103 is not its slices, the bottom first: $out"
  [ "$(lib_call stack_group demo ABC-101 2>&1)" = "$out" ] || fail "the stack of ABC-101 is not the same: $(lib_call stack_group demo ABC-101 2>&1)"
  [ "$(lib_call stack_group demo ABC-99 2>&1)" = ABC-99 ] || fail "ABC-99 is in a stack with more than itself: $(lib_call stack_group demo ABC-99 2>&1)"
  [ "$(lib_call stack_group demo ABC-7 2>&1)" = ABC-7 ] || fail "a card in no stack is not a stack of one"
  [ "$(lib_call stack_group demo ABC-100 2>&1)" = ABC-100 ] || fail "a card that has merged is not a stack of one"
  true
}

# A slice's part of its stack travels as the handover's attachment carries
# it (stack_export): the slices, the slice's rows, a rebase left to settle
# among them, its pull request in a stack on GitHub, and the merge of its
# slice below, which has merged, as this machine recorded it. Recorded for
# another card (stack_import), on a store that has no record of that merge
# (stack_merged_sql), task stack says the same of it, the rebase left to
# settle is held as it was, and the slice below is known to have merged, so
# that the card waits on no slice below. A record ocnus cannot read, as one
# whose repo is not a folder's name, or whose merge is no merge, records
# nothing.
case_stack_export_and_import_carry_a_slices_stack() {
  stack_demo
  local out want db=$HOME/.config/ocnus/ocnus.db
  printf 'step: define\nstatus: done\nnext: plan\nsummary: Done.\n' | LINEAR_API_KEY='' "$E" task handoff demo ABC-9 >/dev/null ||
    fail "could not make the store"
  slice_at ABC-101 build done review
  slice_at ABC-101 pr done merged
  stack_recorded demo ABC-102 ABC-101 api feat/abc-101-first-slice
  stack_recorded demo ABC-102 ABC-101 web feat/abc-101-first-slice
  store_q "update stacks set onto = 'abc1', lease = 'def2' where card = 'ABC-102' and repo = 'web'" >/dev/null
  lib_call stack_link_record demo ABC-102 api "$PR2" 3 || fail "could not record the link"
  out=$(lib_call stack_export demo ABC-102 $'ABC-101\nABC-102' mac-a 2>&1) || fail "stack_export exited non-zero: $out"
  [ "$(jq -c '[.cards, (.rows | map([.repo, .below, .base, .sha, .onto, .lease])), .links]' <<< "$out" 2>&1)" = \
    "[[\"ABC-101\",\"ABC-102\"],[[\"api\",\"ABC-101\",\"feat/abc-101-first-slice\",\"0000000\",null,null],[\"web\",\"ABC-101\",\"feat/abc-101-first-slice\",\"0000000\",\"abc1\",\"def2\"]],[{\"repo\":\"api\",\"url\":\"$PR2\",\"stack\":3}]]" ] ||
    fail "stack_export does not give the slices, the rows and the link: $out"
  [ "$(jq -c '.merged | map([.card, .row.origin, .row.step, .row.status, .row.next])' <<< "$out" 2>&1)" = '[["ABC-101","mac-a","pr","done","merged"]]' ] ||
    fail "stack_export does not carry the merge of the slice below: $out"
  want=$("$E" task stack demo ABC-102 --json)
  store_q "delete from handoffs where card = 'ABC-101'" >/dev/null
  lib_call stack_import demo ABC-202 "$out" || fail "stack_import exited non-zero"
  lib_call stack_merged_sql demo "$out" mac-b > "$TMP/merged.sql" || fail "stack_merged_sql exited non-zero"
  sqlite3 -bail "$db" < "$TMP/merged.sql" || fail "the merge could not be recorded: $(cat "$TMP/merged.sql")"
  sqlite3 -bail "$db" < "$TMP/merged.sql" || fail "the merge could not be recorded a second time"
  [ "$(store_q "select step || ' ' || status || ' ' || next || ' ' || origin from handoffs where card = 'ABC-101'")" = 'pr done merged mac-a' ] ||
    fail "the slice below's merge is not recorded once, as mac-a recorded it: $(store_q "select * from handoffs where card = 'ABC-101'")"
  [ "$("$E" task stack demo ABC-202 --json)" = "${want/ABC-102/ABC-202}" ] ||
    fail "task stack does not say of the card imported what it says of ABC-102: $("$E" task stack demo ABC-202 --json), not $want"
  lib_call stack_waits_on demo ABC-202 >/dev/null 2>&1 && fail "the card imported waits on its slice below, which has merged"
  [ "$(lib_call stack_below_of demo ABC-202 1 2>&1)" = ABC-101 ] || fail "the card imported does not have its slice below as merged"
  [ "$(store_q "select onto || ' ' || lease from stacks where card = 'ABC-202' and repo = 'web'")" = 'abc1 def2' ] ||
    fail "stack_import did not hold the rebase left to settle"
  lib_call stack_import demo ABC-203 "$(jq -c '.rows[0].repo = "../x"' <<< "$out")" && fail "stack_import took a repo that is not a folder's name"
  [ "$(store_q "select count(*) from stacks where card = 'ABC-203'")" = 0 ] || fail "stack_import recorded a record it could not read"
  lib_call stack_merged_sql demo "$(jq -c '.merged[0].row.next = "review"' <<< "$out")" mac-b >/dev/null &&
    fail "stack_merged_sql took a row that is no merge"
  lib_call stack_merged_sql demo "$(jq -c '.merged[0].card = "x; drop"' <<< "$out")" mac-b >/dev/null &&
    fail "stack_merged_sql took a card that is no card ID"
  true
}

# A stack handed over is another machine's, though its tasks were left
# behind here, as when a handover cannot throw one away: it keeps no stack
# open, so task merges --wake starts no watch for it, and the watch's pass
# brings no change pushed below into the slice above, and pushes nothing.
case_stack_pass_leaves_a_stack_handed_over() {
  stacked_demo
  local head out
  commit_in "$W2" two.txt
  head=$(head_of "$W2")
  record_handover demo ABC-101
  record_handover demo ABC-102
  rm -f "$TMP/hc-runs.jsonl"
  out=$("$E" task merges --wake 2>&1) || fail "--wake exited non-zero: $out"
  [ -z "$(merges_runs)" ] || fail "started the watch for a stack handed over: $(merges_runs)"
  commit_on_origin "$API" "$B1" more.txt more
  linear_next
  merges_pass
  [ "$(head_of "$W2")" = "$head" ] || fail "the pass moved the slice above, which was handed over: $MERGES_OUT"
  [ -z "$(on_origin "$API" "$B2")" ] || fail "the pass pushed the slice above: $MERGES_OUT"
}

# --- stacking off -----------------------------------------------------------

# Stacking is off until the human turns it on. With it off, a slice whose
# slice below has handed off from its review step to its pull request is
# held, as before: task start makes nothing for it, and names the slice
# below as a card that blocks it. The hand-off wakes no watch, and a pass of
# the watch asks Linear nothing.
case_stack_off_holds_the_slice_above() {
  stack_demo off
  local out
  start_slice ABC-101 'First slice'
  commit_in "$W1" one.txt
  rm -f "$TMP/hc-runs.jsonl"
  reviewed ABC-101
  [ -z "$(merges_runs)" ] || fail "with stacking off, the review hand-off woke the watch: $(merges_runs)"
  ANSWERS=()
  start_answers ABC-102 'Second slice' "$(slice_below ABC-101)"
  linear_next "${ANSWERS[@]}"
  out=$("$E" task start demo ABC-102 2>&1) && fail "with stacking off, task start exited zero for the slice above: $out"
  case $out in
    *"ABC-102 is held: a card that blocks it is not done yet"*"  blocker   ABC-101, in In Progress, blocks ABC-102"*) ;;
    *) fail "did not hold the slice above, naming the slice below: $out" ;;
  esac
  [ ! -e "$T/abc-102-second-slice" ] || fail "made a task for the slice above: $(ls "$T")"
  [ -z "$(git -C "$API" branch --list "$B2")" ] || fail "made a branch for the slice above"
  linear_next
  merges_pass
  [ "$(curl_count)" = 0 ] || fail "with stacking off, the pass asked Linear: $(curl_calls)"
  [ "$(start_rows ABC-102)" = 0 ] || fail "recorded a start of the slice above"
  out=$("$E" task stack demo ABC-101 --json 2>&1) || fail "task stack exited non-zero: $out"
  [ "$out" = '{"space":"demo","card":"ABC-101","below":null,"repos":[]}' ] || fail "task stack says a stack: $out"
}

# --- the forge on GitLab ----------------------------------------------------

MR1=https://gitlab.com/acme/sub/api/-/merge_requests/7
MR2=https://gitlab.com/acme/sub/api/-/merge_requests/8

# What GitLab answers about api, acme/sub/api, from now on: the merge
# requests given, as gl_mr makes them, as one list.
gl_now() { rm -rf "$TMP/glab/acme_sub_api"; glab_answers acme_sub_api "$(printf '%s\n' "$@" | jq -cs add)"; }
# The merge request $2 of the branch $1, in GitLab's state $3, into the
# branch $4, main when left out, with the commit $5 at its head when one is
# given.
gl_mr() {
  mr_answer "$3" "$2" 600 | jq -c --arg b "$1" --arg t "${4:-main}" --arg o "${5:-}" \
    'map(. + {sourceBranch: $b, targetBranch: $t} + (if $o == "" then {} else {diffHeadSha: $o} end))'
}
# The calls that moved a merge request into another branch, a line each.
gl_retargets() { glab_calls | grep '^graphql retarget ' || true; }
# The branch GitLab has the merge request $1 going into now.
gl_target() { jq -r --arg u "$1" 'first(.[] | select(.webUrl == $u)) | .targetBranch' "$TMP/glab/acme_sub_api/1.json"; }

# The space demo as stack_demo makes it, with api's origin on gitlab.com, as
# acme/sub/api, the forge on GitLab and the stand-in glab, then stacking
# turned on there; ABC-101 started, with a commit of its own, past its
# review step, its branch pushed and its merge request open; then a pass of
# the watch that starts ABC-102 on it, with Linear's answers for both.
gitlab_stacked_demo() {
  stack_demo off
  gitlab_repos api
  "$E" stack on >/dev/null || fail "stack on was refused on GitLab"
  start_slice ABC-101 'First slice'
  commit_in "$W1" one.txt
  reviewed ABC-101
  git -C "$W1" push -q -u origin "$B1"
  pr_waits ABC-101 "$MR1"
  gl_now "$(gl_mr "$B1" "$MR1" opened)"
  ANSWERS=()
  above_answer ABC-101 "[$(waiting_card ABC-102 Todo "$(slice_below ABC-101)" both ABC-100)]"
  start_answers ABC-102 'Second slice' "$(slice_below ABC-101)"
  linear_next "${ANSWERS[@]}"
  merges_pass
}

# ABC-102, stacked on ABC-101 on GitLab, with a commit of its own, past its
# review step, its branch pushed and its merge request open into ABC-101's
# branch; then ABC-101's merge request merged on GitLab, into main, by $2, a
# merge commit when left out or squash, and ABC-102's still into ABC-101's
# branch, or into $1, as when GitLab has moved it.
#   gitlab_below_merges_demo [<the branch ABC-102's goes into>] [merge|squash]
gitlab_below_merges_demo() {
  gitlab_stacked_demo
  commit_in "$W2" two.txt
  git -C "$W2" push -q -u origin "$B2"
  reviewed ABC-102
  pr_waits ABC-102 "$MR2"
  if [ "${2:-merge}" = squash ]; then squash_on_origin "$API" "$B1" refs/merge-requests/7/head
  else merge_on_origin "$API" "$B1"
  fi
  gl_now "$(gl_mr "$B1" "$MR1" merged)" "$(gl_mr "$B2" "$MR2" opened "${1:-$B1}")"
}

# On GitLab too, a stacked slice's merge request merged into the slice
# below's branch, then the one below merged into main by squash or after a
# rebase, has its merge recorded, and its task finished, in one pass with
# the merge below. Each row is how MR2 merged into ABC-101's branch, then how
# MR1 merged into main: squashed, which GitLab gives as its
# squash_commit_sha, then squashed; fast-forwarded, for which GitLab gives
# neither commit, so its head is the commit it merged as, then merged after
# GitLab's rebase, which makes MR2's commit again in MR1's head; squashed,
# then merged after GitLab's rebase, so that the squash commit is on no
# branch, and is fetched from origin by its hash, as GitLab lets one be.
case_stack_records_a_merge_request_merged_into_a_branch_squashed_below_on_gitlab() {
  local row m2 mr2
  for row in squash:squash ff:gl-rebase squash:gl-rebase; do
    demo_afresh gitlab_stacked_demo
    git --git-dir="$API.origin.git" config uploadpack.allowAnySHA1InWant true
    commit_in "$W2" two.txt
    git -C "$W2" push -q -u origin "$B2"
    reviewed ABC-102
    pr_waits ABC-102 "$MR2"
    merge_by "${row%:*}" "$B2" "$B1" refs/merge-requests/8/head
    m2=$MERGED_AS
    merge_by "${row#*:}" "$B1" main refs/merge-requests/7/head
    ! in_main "$(head_of "$W2")" || fail "$row: ABC-102's head is in main, so the row shows nothing"
    mr2=$(gl_mr "$B2" "$MR2" merged "$B1" "$(head_of "$W2")")
    [ "${row%:*}" != squash ] || mr2=$(mr_squash_commit "$mr2" "$m2")
    gl_now "$(gl_mr "$B1" "$MR1" merged)" "$mr2"
    ANSWERS=()
    above_answer ABC-102
    merge_answers ABC-101
    merge_answers ABC-102
    linear_next "${ANSWERS[@]}"
    merges_pass
    [ "$(merged_rows ABC-101)" = 1 ] || fail "$row: did not record the merge below: $MERGES_OUT"
    [ "$(merged_rows ABC-102)" = 1 ] || fail "$row: did not record the merge of the slice merged into it: $MERGES_OUT"
    [ ! -e "$W2" ] || fail "$row: did not finish ABC-102's task: $MERGES_OUT"
  done
}

# Slices stack on GitLab too. With the forge on GitLab, stack on is taken,
# and stack says how a slice stacks there, naming no stack on GitLab. A pass
# of the watch starts the slice above on the slice below's branch, as on
# GitHub, and task stack names it. Its merge request, opened with pr open
# --base that branch, goes into it. GitLab makes no stacks that ocnus can
# link, so the pass after it asks gh nothing, notes nothing under merges/
# and says nothing of a stack, and the card is in no stack on the forge.
case_stack_on_gitlab_starts_the_slice_above_on_the_slice_below() {
  stack_demo off
  gitlab_repos api
  local out f=$HOME/.config/ocnus/settings.json
  out=$("$E" stack on 2>&1) || fail "stack on was refused on GitLab: $out"
  case $out in "Stacking is on now."*"has its merge request moved into the default branch once the one below has merged."*) ;;
    *) fail "stack on did not say stacking is on, as it works on GitLab: $out" ;; esac
  [ "$(jq -c .stack "$f")" = true ] || fail "stack on did not write \"stack\": true: $(cat "$f")"
  out=$("$E" stack 2>&1) || fail "stack exited non-zero on GitLab: $out"
  case $out in "Stacking is on: "*"Its merge request goes into the slice below's branch, and moves into the default branch once the one below has merged."*) ;;
    *) fail "stack does not say how a slice stacks on GitLab: $out" ;; esac
  case $out in *'do not stack'* | *'in a stack on'*) fail "stack says slices do not stack on GitLab, or that GitLab stacks them: $out" ;; esac
  start_slice ABC-101 'First slice'
  commit_in "$W1" one.txt
  reviewed ABC-101
  git -C "$W1" push -q -u origin "$B1"
  pr_waits ABC-101 "$MR1"
  gl_now "$(gl_mr "$B1" "$MR1" opened)"
  ANSWERS=()
  above_answer ABC-101 "[$(waiting_card ABC-102 Todo "$(slice_below ABC-101)" both ABC-100)]"
  start_answers ABC-102 'Second slice' "$(slice_below ABC-101)"
  linear_next "${ANSWERS[@]}"
  merges_pass
  case $MERGES_OUT in *'ABC-102 was started'*) ;; *) fail "the pass did not start the slice above on GitLab: $MERGES_OUT" ;; esac
  [ "$(branch_of "$W2" 2>&1)" = "$B2" ] || fail "the slice above has no worktree on $B2: $(ls "$T" 2>&1)"
  [ "$(head_of "$W2")" = "$(head_of "$W1")" ] || fail "the slice above's branch was not cut from the slice below's"
  out=$("$E" task stack demo ABC-102 2>&1) || fail "task stack exited non-zero: $out"
  case $out in
    "ABC-102 is stacked on ABC-101. Each repo's branch sits on its base, the branch of the nearest slice down that has work of its own there, or the default branch, and its merge request goes into it:"$'\n'"  api        $B1 at $(head_of "$W1" | cut -c1-12), ABC-101's branch") ;;
    *) fail "task stack does not say where api's branch sits: $out" ;;
  esac
  # Its merge request goes into the slice below's branch.
  commit_in "$W2" two.txt
  git -C "$W2" push -q -u origin "$B2"
  reviewed ABC-102
  printf 'The second slice.\n' > "$TMP/body"
  glab_reset_calls
  out=$("$E" pr open demo ABC-102 api --base "$B1" --title 'Second slice' --body-file "$TMP/body" 2>&1) ||
    fail "pr open exited non-zero: $out"
  [ "$out" = "$MR2" ] || fail "pr open did not print the merge request it opened: $out"
  [ "$(glab_calls | grep '^graphql create ')" = "graphql create acme/sub/api $B2:$B1" ] ||
    fail "pr open did not open the merge request into the slice below's branch: $(glab_calls)"
  [ "$(gl_target "$MR2")" = "$B1" ] || fail "GitLab has the merge request going into $(gl_target "$MR2")"
  # No stack is made, asked for or noted.
  pr_waits ABC-102 "$MR2"
  ANSWERS=()
  above_answer ABC-102
  linear_next "${ANSWERS[@]}"
  rm -f "$TMP/gh-calls.log"
  merges_pass
  [ -z "$(gh_calls)" ] || fail "the pass asked gh on GitLab: $(gh_calls)"
  case $MERGES_OUT in *[Ss]tack*) fail "the pass speaks of a stack on GitLab: $MERGES_OUT" ;; esac
  [ ! -e "$HOME/.config/ocnus/merges/demo/ABC-102.unstacked" ] ||
    fail "noted that GitLab would not stack the merge request: $(cat "$HOME/.config/ocnus/merges/demo/ABC-102.unstacked")"
  [ -z "$(gl_retargets)" ] || fail "moved the merge request while the one below is open: $(gl_retargets)"
  [ "$(gl_target "$MR2")" = "$B1" ] || fail "the merge request goes into $(gl_target "$MR2") now"
  out=$("$E" task stack demo ABC-102 --json 2>&1) || fail "task stack --json exited non-zero: $out"
  [ "$out" = "{\"space\":\"demo\",\"card\":\"ABC-102\",\"below\":\"ABC-101\",\"repos\":[{\"repo\":\"api\",\"base\":\"$B1\",\"slice\":\"ABC-101\",\"commit\":\"$(head_of "$W1")\"}]}" ] ||
    fail "task stack --json does not say ABC-102 sits on ABC-101's branch alone: $out"
  [ "$(stacks_listed | jq -c '."ABC-102"')" = "$(stack_is '"ABC-101"' null false false)" ] ||
    fail "task ls --json does not give ABC-102 a stack in no stack on GitLab: $(stacks_listed)"
}

# Once the merge request below merges on GitLab, ocnus's watch records its
# merge, and in the same pass moves the one above into the default branch:
# it rebases the slice's own commits onto the default branch, pushes its
# branch with lease, and moves its merge request into the default branch
# with mergeRequestUpdate. The next pass leaves it as it is. Once its own
# merge request merges by squash, its merge is recorded and its task
# finished.
case_stack_moves_the_merge_request_on_gitlab_once_the_one_below_merges() {
  gitlab_below_merges_demo
  local before
  before=$(on_origin "$API" "$B2")
  ANSWERS=()
  above_answer ABC-102
  merge_answers ABC-101
  linear_next "${ANSWERS[@]}"
  glab_reset_calls
  merges_pass
  [ "$(merged_rows ABC-101)" = 1 ] || fail "did not record the merge below: $MERGES_OUT"
  [ "$(gl_retargets)" = "graphql retarget acme/sub/api!8 main" ] || fail "did not move the merge request above into main: $(glab_calls)"
  [ "$(gl_target "$MR2")" = main ] || fail "GitLab has the merge request going into $(gl_target "$MR2")"
  git -C "$W2" fetch -q origin
  git -C "$W2" merge-base --is-ancestor origin/main HEAD || fail "did not put the slice above on main: $MERGES_OUT"
  [ "$(own_commits "$W2" origin/main)" = 'change two.txt' ] ||
    fail "the slice above holds other commits than its own on main: $(own_commits "$W2" origin/main)"
  [ "$(on_origin "$API" "$B2")" = "$(head_of "$W2")" ] || fail "did not push the rebased branch"
  [ "$(on_origin "$API" "$B2")" != "$before" ] || fail "the branch on GitLab is as it was"
  case $MERGES_OUT in
    *"ABC-102 in 'demo': ABC-101 has merged, so api: on main at "*", rebased and pushed, and its merge request moved into main"*) ;;
    *) fail "the watch did not say what it did: $MERGES_OUT" ;;
  esac
  [ "$("$E" task stack demo ABC-102 --json | jq -r '.repos[0].base')" = main ] || fail "task stack does not say api is on main"
  [ "$(merged_rows ABC-102)" = 0 ] || fail "recorded the merge of the slice above"
  linear_next
  glab_reset_calls
  merges_pass
  [ -z "$(gl_retargets)" ] || fail "moved the merge request again: $(gl_retargets)"
  squash_on_origin "$API" "$B2" refs/merge-requests/8/head
  gl_now "$(gl_mr "$B2" "$MR2" merged)"
  ANSWERS=()
  merge_answers ABC-102
  linear_next "${ANSWERS[@]}"
  merges_pass
  [ "$(merged_rows ABC-102)" = 1 ] || fail "did not record the squash of the slice above: $MERGES_OUT"
  [ ! -e "$T/abc-102-second-slice" ] || fail "did not finish the task of the slice above: $MERGES_OUT"
}

# GitLab moves the merge requests into the branch of one that merged with
# its source branch deleted itself, into the branch that one went into. Once
# the merge below is recorded, here a squash, the watch rebases the slice's
# branch onto the default branch, with none of the slice below's commits,
# and pushes it with lease, as ever, but leaves its merge request as it is,
# into the default branch, with no mergeRequestUpdate, and records the
# branch on the default branch.
case_stack_leaves_a_merge_request_gitlab_moved() {
  gitlab_below_merges_demo main squash
  ANSWERS=()
  above_answer ABC-102
  merge_answers ABC-101
  linear_next "${ANSWERS[@]}"
  glab_reset_calls
  merges_pass
  [ "$(merged_rows ABC-101)" = 1 ] || fail "did not record the merge below: $MERGES_OUT"
  case $(glab_calls) in *'graphql view acme/sub/api!8'*) ;; *) fail "did not ask GitLab where the merge request goes: $(glab_calls)" ;; esac
  [ -z "$(gl_retargets)" ] || fail "moved a merge request that GitLab moved: $(gl_retargets)"
  git -C "$W2" fetch -q origin
  [ "$(own_commits "$W2" origin/main)" = 'change two.txt' ] ||
    fail "did not rebase the slice above onto main: $(own_commits "$W2" origin/main)"
  [ "$(on_origin "$API" "$B2")" = "$(head_of "$W2")" ] || fail "did not push the rebased branch"
  [ "$("$E" task stack demo ABC-102 --json | jq -r '.repos[0].base')" = main ] || fail "task stack does not say api is on main: $MERGES_OUT"
}

# A move that GitLab refuses, in the payload's errors, is one the watch
# makes again at its next pass, as one GitHub refuses: the branch is on the
# default branch and pushed, the merge request is left as GitLab has it,
# nothing is recorded, and the watch says GitLab's words. It wakes no agent.
# Once GitLab takes it, the next pass moves it and records the branch there.
# A rebase that conflicts wakes the agent once, as on GitHub, in GitLab's
# words.
case_stack_tries_a_move_gitlab_refuses_again() {
  gitlab_below_merges_demo
  echo 'Another open merge request already exists for this source branch: !9' > "$TMP/glab/acme_sub_api/update.err"
  agent_is idle
  ANSWERS=()
  above_answer ABC-102
  merge_answers ABC-101
  linear_next "${ANSWERS[@]}"
  glab_reset_calls
  merges_pass
  [ "$(merged_rows ABC-101)" = 1 ] || fail "did not record the merge below: $MERGES_OUT"
  [ "$(gl_retargets)" = "graphql retarget acme/sub/api!8 main" ] || fail "did not ask GitLab to move the merge request: $(glab_calls)"
  [ "$(gl_target "$MR2")" = "$B1" ] || fail "the merge request goes into $(gl_target "$MR2") though GitLab refused"
  case $MERGES_OUT in
    *"ABC-102 in 'demo': api's $B2 is on main now, but GitLab did not move its merge request, $MR2, there: Another open merge request already exists for this source branch: !9 Trying again at the next pass."*) ;;
    *) fail "the watch did not say GitLab refused the move: $MERGES_OUT" ;;
  esac
  [ "$(on_origin "$API" "$B2")" = "$(head_of "$W2")" ] || fail "did not push the rebased branch"
  [ "$("$E" task stack demo ABC-102 --json | jq -r '.repos[0].base')" = "$B1" ] || fail "recorded api on main, though its merge request was not moved"
  [ -z "$(sends)" ] || fail "woke the agent for a move GitLab refused: $(sends)"
  rm -f "$TMP/glab/acme_sub_api/update.err"
  linear_next
  glab_reset_calls
  merges_pass
  [ "$(gl_retargets)" = "graphql retarget acme/sub/api!8 main" ] || fail "did not move the merge request at the next pass: $(glab_calls)"
  [ "$(gl_target "$MR2")" = main ] || fail "GitLab has the merge request going into $(gl_target "$MR2")"
  [ "$("$E" task stack demo ABC-102 --json | jq -r '.repos[0].base')" = main ] || fail "task stack does not say api is on main: $MERGES_OUT"
  [ -z "$(sends)" ] || fail "woke the agent: $(sends)"
}

# A move that GitLab refuses after the branch was rebased and pushed leaves
# the branch recorded at the commit it sits on now, on the slice below's
# branch still, so that the move is made again from there. Here the merge
# request below merged by squash, so the rebased branch no longer holds the
# commit it sat on, and the default branch moves ahead before the next pass:
# that pass rebases the slice's own commit alone onto it, pushes it and
# moves the merge request, and no agent is woken.
case_stack_moves_a_refused_merge_request_after_a_squash_below() {
  gitlab_stacked_demo
  commit_in "$W2" two.txt
  git -C "$W2" push -q -u origin "$B2"
  reviewed ABC-102
  pr_waits ABC-102 "$MR2"
  elsewhere "$API" main
  git -C "$TMP/elsewhere" merge -q --squash "origin/$B1" >/dev/null
  git -C "$TMP/elsewhere" commit -q -m "Squash $B1"
  git -C "$TMP/elsewhere" push -q origin main
  gl_now "$(gl_mr "$B1" "$MR1" merged)" "$(gl_mr "$B2" "$MR2" opened "$B1")"
  echo 'Another open merge request already exists for this source branch: !9' > "$TMP/glab/acme_sub_api/update.err"
  agent_is idle
  ANSWERS=()
  above_answer ABC-102
  merge_answers ABC-101
  linear_next "${ANSWERS[@]}"
  merges_pass
  [ "$(merged_rows ABC-101)" = 1 ] || fail "did not record the merge below: $MERGES_OUT"
  [ "$(gl_target "$MR2")" = "$B1" ] || fail "the merge request goes into $(gl_target "$MR2") though GitLab refused"
  [ "$(on_origin "$API" "$B2")" = "$(head_of "$W2")" ] || fail "did not push the rebased branch"
  [ "$("$E" task stack demo ABC-102 --json | jq -r '.repos[0] | "\(.base) \(.commit)"')" = "$B1 $(git -C "$W2" rev-parse origin/main)" ] ||
    fail "did not record the branch at the commit it sits on now, on the slice below's branch: $("$E" task stack demo ABC-102 --json)"
  rm -f "$TMP/glab/acme_sub_api/update.err"
  commit_on_origin "$API" main three.txt three
  linear_next
  glab_reset_calls
  merges_pass
  [ "$(gl_retargets)" = "graphql retarget acme/sub/api!8 main" ] || fail "did not move the merge request at the next pass: $MERGES_OUT"
  [ "$(gl_target "$MR2")" = main ] || fail "GitLab has the merge request going into $(gl_target "$MR2")"
  git -C "$W2" fetch -q origin
  [ "$(own_commits "$W2" origin/main)" = 'change two.txt' ] ||
    fail "the slice above holds other commits than its own on main: $(own_commits "$W2" origin/main)"
  [ "$(on_origin "$API" "$B2")" = "$(head_of "$W2")" ] || fail "did not push the branch rebased onto main's new commit"
  [ "$("$E" task stack demo ABC-102 --json | jq -r '.repos[0].base')" = main ] || fail "task stack does not say api is on main: $MERGES_OUT"
  [ -z "$(sends)" ] || fail "woke the agent: $(sends)"
}

# A rebase onto the default branch that task restack left to settle, once
# settled and pushed, is held no more, though GitLab then refuses the move:
# the lease noted when it began is not what GitLab has once the branch is
# pushed. So once the default branch moves ahead, the watch's next pass
# rebases the slice's own commits onto it, pushes them with what GitLab has
# now as the lease, and moves the merge request.
case_stack_moves_a_refused_merge_request_after_a_settled_rebase() {
  gitlab_below_merges_demo
  commit_on_origin "$API" main two.txt 'not what the slice wrote'
  agent_is idle
  ANSWERS=()
  above_answer ABC-102
  merge_answers ABC-101
  linear_next "${ANSWERS[@]}"
  merges_pass
  local out
  out=$("$E" task restack demo ABC-102 2>&1) && fail "exited zero at a conflict: $out"
  rebasing "$W2" || fail "left no rebase under way: $out"
  printf 'settled\n' > "$W2/two.txt"
  git -C "$W2" add two.txt
  GIT_EDITOR=true git -C "$W2" rebase --continue >/dev/null 2>&1 || fail "could not settle the rebase"
  echo 'Another open merge request already exists for this source branch: !9' > "$TMP/glab/acme_sub_api/update.err"
  out=$("$E" task restack demo ABC-102 2>&1) && fail "exited zero though GitLab refused the move: $out"
  case $out in *"api's $B2 is on main now, but GitLab did not move its merge request, $MR2, there"*) ;;
    *) fail "did not say GitLab refused the move: $out" ;; esac
  [ "$(on_origin "$API" "$B2")" = "$(head_of "$W2")" ] || fail "did not push the settled branch: $out"
  [ "$(store_q "select coalesce(onto, '') || coalesce(lease, '') from stacks where card = 'ABC-102'")" = '' ] ||
    fail "still holds the rebase it pushed: $(store_q "select onto, lease from stacks where card = 'ABC-102'")"
  rm -f "$TMP/glab/acme_sub_api/update.err"
  commit_on_origin "$API" main three.txt three
  linear_next
  glab_reset_calls
  merges_pass
  [ "$(gl_retargets)" = "graphql retarget acme/sub/api!8 main" ] || fail "did not move the merge request at the next pass: $MERGES_OUT"
  [ "$(gl_target "$MR2")" = main ] || fail "GitLab has the merge request going into $(gl_target "$MR2")"
  git -C "$W2" fetch -q origin
  [ "$(own_commits "$W2" origin/main)" = 'change two.txt' ] ||
    fail "the slice above holds other commits than its own on main: $(own_commits "$W2" origin/main)"
  [ "$(cat "$W2/two.txt")" = settled ] || fail "the slice above lost what the agent settled"
  [ "$(on_origin "$API" "$B2")" = "$(head_of "$W2")" ] || fail "did not push the branch rebased onto main's new commit: $MERGES_OUT"
  [ "$("$E" task stack demo ABC-102 --json | jq -r '.repos[0].base')" = main ] || fail "task stack does not say api is on main: $MERGES_OUT"
}

# A rebase onto the default branch that conflicts, once the merge request
# below has merged on GitLab, leaves the worktree as it was and the merge
# request where it goes, and wakes the agent once, in GitLab's words, as on
# GitHub.
case_stack_wakes_the_agent_once_for_a_conflict_on_gitlab() {
  gitlab_below_merges_demo
  commit_on_origin "$API" main two.txt 'not what the slice wrote'
  agent_is idle
  local head before
  head=$(head_of "$W2") before=$(on_origin "$API" "$B2")
  ANSWERS=()
  above_answer ABC-102
  merge_answers ABC-101
  linear_next "${ANSWERS[@]}"
  glab_reset_calls
  merges_pass
  [ "$(merged_rows ABC-101)" = 1 ] || fail "did not record the merge below: $MERGES_OUT"
  [ "$(head_of "$W2")" = "$head" ] || fail "left the worktree on another commit: $MERGES_OUT"
  [ "$(on_origin "$API" "$B2")" = "$before" ] || fail "pushed the branch"
  [ -z "$(gl_retargets)" ] || fail "moved the merge request: $(gl_retargets)"
  case $(sends) in
    "send t1 ocnus-merges: $MR2 could not be moved into its default branch once the merge request below it merged: rebasing api's $B2 onto main conflicts in two.txt, so it was left as it was. Bring it up to date with ocnus task restack demo ABC-102, as sdlc-pr says.") ;;
    *) fail "did not wake the agent once, in GitLab's words: $(sends)" ;;
  esac
  linear_next
  merges_pass
  [ "$(sends | grep -c '')" = 1 ] || fail "woke the agent again: $(sends)"
}

# The forge is not switched while a stack is open: the slices' branches sit
# on the slice below's pull request on GitHub. forge gitlab is refused,
# naming the slice whose stack is open, and the file is left as it was.
case_forge_is_kept_while_a_stack_is_open() {
  stacked_demo
  hand ABC-101 'step: pr' 'status: answered' 'answer: a change you want made'
  local before out f=$HOME/.config/ocnus/settings.json
  before=$(cksum < "$f")
  out=$("$E" forge gitlab 2>&1) && fail "forge gitlab exited zero with a stack open: $out"
  case $out in
    *"the forge is still GitHub, since these cards' pull requests are on GitHub"*"  ABC-102 in 'demo' is stacked on the slice below, and its stack is open"*"Switch once each has merged or been closed, and no stack is open."*) ;;
    *) fail "forge gitlab did not name the slice whose stack is open: $out" ;;
  esac
  case $out in *'ABC-101'*) fail "named a card that does not wait on its merge: $out" ;; esac
  [ "$(cksum < "$f")" = "$before" ] || fail "forge gitlab changed the file with a stack open: $(cat "$f")"
  "$E" forge github >/dev/null || fail "forge github, the forge that is set, was refused with a stack open"
}

# --- starting on the slice below --------------------------------------------

# With stacking on, recording the slice below's review hand-off, done with
# next: pr, wakes ocnus's watch, and its pass starts the slice above: it asks
# Linear once for the cards the slice below blocks, and starts the one that
# is ready, though the slice below's pull request is open and its checks
# are pending. The slice above's branch is cut from the slice below's, as its
# worktree has it. `task stack` names the slice below, and each repo's base
# and commit. The pass after it asks Linear nothing.
case_stack_starts_the_slice_above_on_the_slice_below() {
  stack_demo
  local out want
  start_slice ABC-101 'First slice'
  commit_in "$W1" one.txt
  rm -f "$TMP/hc-runs.jsonl"
  reviewed ABC-101
  [ "$(merges_runs | grep -c '')" = 1 ] || fail "the review hand-off did not wake the watch: $(merges_runs)"
  git -C "$W1" push -q -u origin "$B1"
  pr_waits ABC-101 "$PR1"
  gh_now "$(pr_of "$B1" "$PR1" OPEN)"
  ANSWERS=()
  above_answer ABC-101 "[$(waiting_card ABC-102 Todo "$(slice_below ABC-101)" both ABC-100)]"
  start_answers ABC-102 'Second slice' "$(slice_below ABC-101)"
  linear_next "${ANSWERS[@]}"
  merges_pass
  case $MERGES_OUT in *'ABC-102 was started'*) ;; *) fail "the pass did not start the slice above: $MERGES_OUT" ;; esac
  [ "$(curl_count)" = 4 ] || fail "asked Linear $(curl_count) times, not 4: $(curl_calls)"
  case $(curl_calls | head -n 1) in
    *'"variables":{"team":"ABC","number":101}'*relatedIssue* | *relatedIssue*'"variables":{"team":"ABC","number":101}'*) ;;
    *) fail "did not first ask for the cards ABC-101 blocks: $(curl_calls | head -n 1)" ;;
  esac
  [ "$(branch_of "$W2" 2>&1)" = "$B2" ] || fail "the slice above has no worktree on $B2: $(ls "$T" 2>&1)"
  [ "$(head_of "$W2")" = "$(head_of "$W1")" ] || fail "the slice above's branch was not cut from the slice below's"
  [ "$(start_rows ABC-102)" = 1 ] || fail "the slice above has $(start_rows ABC-102) start rows, not one"
  [ "$(merged_rows ABC-101)" = 0 ] || fail "recorded the merge of the slice below, whose pull request is open"
  want="{\"space\":\"demo\",\"card\":\"ABC-102\",\"below\":\"ABC-101\",\"repos\":[{\"repo\":\"api\",\"base\":\"$B1\",\"slice\":\"ABC-101\",\"commit\":\"$(head_of "$W1")\"}]}"
  out=$("$E" task stack demo ABC-102 --json 2>&1) || fail "task stack --json exited non-zero: $out"
  [ "$out" = "$want" ] || fail "task stack --json says $out, not $want"
  out=$("$E" task stack demo abc-102 2>&1) || fail "task stack exited non-zero: $out"
  case $out in
    "ABC-102 is stacked on ABC-101."*$'\n'"  api        $B1 at $(head_of "$W1" | cut -c1-12), ABC-101's branch") ;;
    *) fail "task stack does not say where api's branch sits: $out" ;;
  esac
  out=$("$E" task stack demo ABC-101 2>&1) || fail "task stack of the slice below exited non-zero: $out"
  case $out in "ABC-101 is not stacked"*) ;; *) fail "task stack does not say the slice below is not stacked: $out" ;; esac
  linear_next
  merges_pass
  [ "$(curl_count)" = 0 ] || fail "the pass after it asked Linear again: $(curl_calls)"
  [ "$(start_rows ABC-102)" = 1 ] || fail "started the slice above again"
}

# On a machine with a name, a stacked start writes in Linear that both
# slices are in a stack, with the stack's record in each attachment's stack
# (stack_export), from which a take of either takes both: the slice above's,
# at the start its own, and the slice below's, which task start brings up to
# date though the slice below's last hand-off came before, so that another
# machine's task pickup --take finds the whole stack from either. Linear's answers to the start
# come between the stand-in's own, which keeps the attachments: the second
# call reads the slice above's attachment, before the move.
case_stack_start_writes_both_slices_in_a_stack_in_linear() {
  stack_demo
  local out
  start_slice ABC-101 'First slice'
  commit_in "$W1" one.txt
  reviewed ABC-101
  machine_named mac-a
  stub_linear_holder
  ANSWERS=()
  start_answers ABC-102 'Second slice' "$(slice_below ABC-101)"
  linear_next
  printf '%s\n' "${ANSWERS[0]}" > "$TMP/linear/1.json"
  printf '%s\n' "${ANSWERS[1]}" > "$TMP/linear/3.json"
  printf '%s\n' "${ANSWERS[2]}" > "$TMP/linear/4.json"
  out=$("$E" task start demo ABC-102 2>&1) || fail "task start exited non-zero: $out"
  [ "$(head_of "$W2" 2>&1)" = "$(head_of "$W1")" ] || fail "ABC-102 was not stacked on ABC-101: $out"
  [ "$(jq -c '[.stack.cards, (.stack.rows | map([.repo, .below, .base]))]' "$TMP/linear/attachment-ABC-102.json" 2>&1)" = \
    '[["ABC-101","ABC-102"],[["api","ABC-101","feat/abc-101-first-slice"]]]' ] ||
    fail "the slice above's attachment does not carry the stack, on ABC-101: $(cat "$TMP/linear/attachment-ABC-102.json" 2>&1)"
  [ "$(jq -c '[.machine, .step, .stack.cards]' "$TMP/linear/attachment-ABC-101.json" 2>&1)" = \
    '["mac-a","review",["ABC-101","ABC-102"]]' ] ||
    fail "the slice below's attachment does not carry the stack with ABC-102 on it: $(cat "$TMP/linear/attachment-ABC-101.json" 2>&1)"
}

# Only the slice below stops holding a slice once it has passed its review
# step. A card under another parent that blocks the slice, past its review
# step too, still holds it, with stacking on, and so does a slice for a card
# that was not sliced from anything: task start holds them, naming the card
# that holds each and not the slice below, and the watch's pass leaves them,
# saying why.
case_stack_leaves_what_another_card_holds() {
  stack_demo
  local out
  start_slice ABC-101 'First slice'
  commit_in "$W1" one.txt
  reviewed ABC-101
  reviewed ABC-90
  local held
  held="$(slice_below ABC-101 | jq -c --argjson other "$(slice_below ABC-90 'In Review' ABC-80)" '. + $other')"
  ANSWERS=()
  above_answer ABC-101 "[$(waiting_card ABC-102 Todo "$held" both ABC-100), $(waiting_card ABC-110 Todo "$(slice_below ABC-101)")]"
  above_answer ABC-90 "[$(waiting_card ABC-102 Todo "$held" both ABC-100)]"
  linear_next "${ANSWERS[@]}"
  merges_pass
  case $MERGES_OUT in
    *'ABC-102 was not started: ABC-90, in In Review, still blocks it'*) ;;
    *) fail "the pass did not leave the slice another card holds: $MERGES_OUT" ;;
  esac
  case $MERGES_OUT in
    *'ABC-110 was not started: ABC-101, in In Progress, still blocks it'*) ;;
    *) fail "the pass did not leave the card that was not sliced: $MERGES_OUT" ;;
  esac
  [ "$(start_rows ABC-102)" = 0 ] && [ "$(start_rows ABC-110)" = 0 ] || fail "recorded a start: $MERGES_OUT"
  ANSWERS=()
  ANSWERS+=("$(blocked_card_answer ABC-102 'Second slice' feat Todo "$held" ABC-100)")
  linear_next "${ANSWERS[@]}"
  out=$("$E" task start demo ABC-102 2>&1) && fail "task start exited zero for a slice another card holds: $out"
  case $out in
    *"ABC-102 is held"*"  blocker   ABC-90, in In Review, blocks ABC-102"*) ;;
    *) fail "did not hold the slice, naming the card under another parent: $out" ;;
  esac
  case $out in *'ABC-101, in'*) fail "named the slice below as a card that holds it: $out" ;; esac
  linear_next "$(blocked_card_answer ABC-110 'Not sliced' feat Todo "$(slice_below ABC-101)")"
  out=$("$E" task start demo ABC-110 2>&1) && fail "task start exited zero for a card that was not sliced: $out"
  case $out in
    *"ABC-110 is held"*"  blocker   ABC-101, in In Progress, blocks ABC-110"*) ;;
    *) fail "did not hold the card that was not sliced: $out" ;;
  esac
  [ ! -e "$T/abc-102-second-slice" ] && [ ! -e "$T/abc-110-not-sliced" ] || fail "made a task: $(ls "$T")"
}

# A canceled card that blocks the slice above, archived, holds it as one that
# is not archived does, though the slice below has passed its review step:
# the watch's pass asks Linear once for the cards ABC-101 blocks, reads
# ABC-4 among ABC-102's blockers, and leaves ABC-102, naming ABC-4. Linear
# leaves an archived card's relations out of a list that does not ask for
# archived ones (linear_hides_archived). Before this change ABC-4 was not
# read, and the pass started ABC-102 on the slice below, with the answers
# given for its start.
case_stack_holds_the_slice_above_on_an_archived_canceled_blocker() {
  stack_demo
  local held
  start_slice ABC-101 'First slice'
  commit_in "$W1" one.txt
  reviewed ABC-101
  held=$(slice_below ABC-101 | jq -c '. + {"ABC-4": "Canceled"}')
  ANSWERS=()
  above_answer ABC-101 "[$(waiting_card ABC-102 Todo "$held" both ABC-100)]"
  start_answers ABC-102 'Second slice' "$held"
  linear_next "$(archived_in "${ANSWERS[0]}" ABC-4)" "$(archived_in "${ANSWERS[1]}" ABC-4)" "${ANSWERS[@]:2}"
  linear_hides_archived
  merges_pass
  case $MERGES_OUT in
    *'ABC-102 was not started: ABC-4, in Canceled, still blocks it'*) ;;
    *) fail "the pass did not leave the slice above for its canceled, archived blocker: $MERGES_OUT" ;;
  esac
  [ "$(start_rows ABC-102)" = 0 ] || fail "recorded a start of the slice above: $MERGES_OUT"
  [ ! -e "$T/abc-102-second-slice" ] || fail "made a task for the slice above: $(ls "$T")"
  [ -z "$(git -C "$API" branch --list "$B2")" ] || fail "made a branch for the slice above"
  [ "$(curl_count)" = 1 ] || fail "asked Linear $(curl_count) times, not once for the cards ABC-101 blocks: $(curl_calls)"
}

# ABC-101 started, with a commit of its own, past its review step, its branch
# pushed and its pull request open; then a pass of the watch that starts
# ABC-102 and ABC-103, two slices that each need ABC-101 alone, so that each
# is blocked by it and by no other slice, with Linear's answers for all
# three.
fork_demo() {
  stack_demo
  start_slice ABC-101 'First slice'
  commit_in "$W1" one.txt
  reviewed ABC-101
  git -C "$W1" push -q -u origin "$B1"
  pr_waits ABC-101 "$PR1"
  gh_now "$(pr_of "$B1" "$PR1" OPEN)"
  ANSWERS=()
  above_answer ABC-101 "[$(waiting_card ABC-102 Todo "$(slice_below ABC-101)" both ABC-100), $(waiting_card ABC-103 Todo "$(slice_below ABC-101)" both ABC-100)]"
  start_answers ABC-102 'Second slice' "$(slice_below ABC-101)"
  start_answers ABC-103 'Third slice' "$(slice_below ABC-101)"
  linear_next "${ANSWERS[@]}"
  merges_pass
}

# A slice's slice below is the one slice of its parent that blocks it, which
# need not be the slice before it: ABC-103, which needs ABC-101 alone, starts
# on ABC-101's branch, as ABC-102 does, once ABC-101 has passed its review
# step. `task stack` names ABC-101 as its slice below, and ABC-101's branch
# as its base, which its pull request goes into, and `task log --json` gives
# ABC-101 as its below, which the card list draws it under.
case_stack_starts_a_slice_on_the_one_slice_that_blocks_it() {
  local out
  fork_demo
  case $MERGES_OUT in *'ABC-102 was started'*'ABC-103 was started'*) ;; *) fail "the pass did not start both slices: $MERGES_OUT" ;; esac
  [ "$(head_of "$W2" 2>&1)" = "$(head_of "$W1")" ] || fail "ABC-102's branch was not cut from ABC-101's: $MERGES_OUT"
  [ "$(head_of "$W3" 2>&1)" = "$(head_of "$W1")" ] || fail "ABC-103's branch was not cut from ABC-101's: $MERGES_OUT"
  out=$("$E" task stack demo ABC-103 --json 2>&1) || fail "task stack --json exited non-zero: $out"
  [ "$(printf '%s' "$out" | jq -c '{below, base: .repos[0].base}')" = "{\"below\":\"ABC-101\",\"base\":\"$B1\"}" ] ||
    fail "task stack does not name ABC-101 as ABC-103's slice below: $out"
  out=$(log_belows)
  [ "$out" = '{"ABC-101":null,"ABC-102":"ABC-101","ABC-103":"ABC-101"}' ] ||
    fail "task log --json does not give ABC-101 as the below of ABC-103, which the card list draws it under: $out"
}

# A slice of a parent that no slice of it blocks, an independent slice,
# stacks on nothing, with stacking on, though another slice of the parent
# has passed its review step: ABC-102, which needs no slice, starts from the
# default branch, not from ABC-101's branch, with no row in the stacks
# table, and `task stack` and `task log --json` name no slice below it.
case_stack_starts_an_independent_slice_from_the_default_branch() {
  stack_demo
  local out
  start_slice ABC-101 'First slice'
  commit_in "$W1" one.txt
  reviewed ABC-101
  start_slice ABC-102 'Second slice'
  [ "$(head_of "$W2" 2>&1)" = "$(on_origin "$API" main)" ] || fail "the independent slice's branch was not cut from main"
  [ "$(head_of "$W2")" != "$(head_of "$W1")" ] || fail "the independent slice's branch was cut from ABC-101's"
  out=$("$E" task stack demo ABC-102 --json 2>&1) || fail "task stack exited non-zero: $out"
  [ "$out" = '{"space":"demo","card":"ABC-102","below":null,"repos":[]}' ] || fail "recorded a stack for the independent slice: $out"
  out=$(log_belows)
  [ "$out" = '{"ABC-101":null,"ABC-102":null}' ] || fail "task log --json gives the independent slice a slice below: $out"
}

# A slice that two slices of its parent block, neither of which needs the
# other, has no slice below, with stacking on, since a branch cut from one of
# them would lack the other's work: ABC-103 needs ABC-101 and ABC-102, and
# ABC-101, which needs nothing, has passed its review step, while ABC-102 has
# merged. Linear is asked what blocks ABC-101, and ABC-101 still holds
# ABC-103: the watch's pass leaves it and task start holds it, each naming
# ABC-101, and nothing is stacked. Once ABC-101 is done too, task start
# starts ABC-103 from the default branch, stacked on nothing.
case_stack_holds_a_slice_two_slices_block_when_neither_needs_the_other() {
  stack_demo
  local out both merged
  start_slice ABC-101 'First slice'
  commit_in "$W1" one.txt
  reviewed ABC-101
  both=$(slice_below ABC-101 | jq -c --argjson merged "$(slice_below ABC-102 Done)" '. + $merged')
  ANSWERS=()
  above_answer ABC-101 "[$(waiting_card ABC-103 Todo "$both" both ABC-100)]"
  ANSWERS+=("$(needs_answer '{"ABC-101":[]}')")
  linear_next "${ANSWERS[@]}"
  rm -f "$TMP/curl-calls.log"
  merges_pass
  grep -q '"number":{"in":\[101\]}' <<< "$(curl_calls)" ||
    fail "the pass did not ask Linear what blocks ABC-101, past its review step: $(curl_calls)"
  case $MERGES_OUT in
    *'ABC-103 was not started: ABC-101, in In Progress, still blocks it'*) ;;
    *) fail "the pass did not leave the slice two slices block: $MERGES_OUT" ;;
  esac
  [ "$(start_rows ABC-103)" = 0 ] || fail "recorded a start of the slice two slices block: $MERGES_OUT"
  linear_next "$(blocked_card_answer ABC-103 'Third slice' feat Todo "$both" ABC-100)" "$(needs_answer '{"ABC-101":[]}')"
  rm -f "$TMP/curl-calls.log"
  out=$("$E" task start demo ABC-103 2>&1) && fail "task start exited zero for a slice two slices block: $out"
  grep -q '"number":{"in":\[101\]}' <<< "$(curl_calls)" ||
    fail "task start did not ask Linear what blocks ABC-101, past its review step: $(curl_calls)"
  case $out in
    *"ABC-103 is held"*"  blocker   ABC-101, in In Progress, blocks ABC-103"*) ;;
    *) fail "did not hold the slice, naming the slice past its review step: $out" ;;
  esac
  [ ! -e "$T/abc-103-third-slice" ] || fail "made a task for the slice two slices block: $(ls "$T")"
  out=$("$E" task stack demo ABC-103 --json 2>&1) || fail "task stack exited non-zero: $out"
  [ "$out" = '{"space":"demo","card":"ABC-103","below":null,"repos":[]}' ] || fail "task stack says a stack: $out"
  # ABC-101 merges, so that both slices ABC-103 needs are done: nothing holds
  # it, and it starts from the default branch, which holds ABC-101's work.
  git -C "$W1" push -q -u origin "$B1"
  merge_on_origin "$API" "$B1"
  merged=$(slice_below ABC-101 Done | jq -c --argjson two "$(slice_below ABC-102 Done)" '. + $two')
  ANSWERS=()
  start_answers ABC-103 'Third slice' "$merged"
  linear_next "${ANSWERS[@]}"
  out=$("$E" task start demo ABC-103 2>&1) || fail "task start exited non-zero once both slices were done: $out"
  [ "$(head_of "$W3" 2>&1)" = "$(on_origin "$API" main)" ] || fail "ABC-103's branch was not cut from main once both slices were done: $out"
  out=$("$E" task stack demo ABC-103 --json 2>&1) || fail "task stack exited non-zero once both slices were done: $out"
  [ "$out" = '{"space":"demo","card":"ABC-103","below":null,"repos":[]}' ] || fail "recorded a stack once both slices were done: $out"
}

# A slice's slice below needs every other slice that the slice needs, so its
# branch holds their work: ABC-103 needs ABC-101 and ABC-102, and ABC-102,
# which needs ABC-101 and is stacked on it, has passed its review step, as
# ABC-101 has. The watch's pass asks Linear what blocks the two, at a cost
# within Linear's cap, and starts ABC-103 on ABC-102's branch, its slice
# below, though ABC-101 has not merged.
case_stack_starts_a_slice_on_the_slice_it_needs_that_needs_the_other() {
  local out both n cost
  stacked_demo
  commit_in "$W2" two.txt
  git -C "$W2" push -q -u origin "$B2"
  both=$(slice_below ABC-101 | jq -c --argjson two "$(slice_below ABC-102)" '. + $two')
  ANSWERS=()
  above_answer ABC-102 "[$(waiting_card ABC-103 Todo "$both" both ABC-100)]"
  ANSWERS+=("$(needs_answer '{"ABC-101":[],"ABC-102":["ABC-101"]}')"
    "$(blocked_card_answer ABC-103 'Third slice' feat Todo "$both" ABC-100)"
    "$(needs_answer '{"ABC-101":[],"ABC-102":["ABC-101"]}')"
    "$(move_answer ABC-103 Todo)" "$(moved_answer 'In Progress')")
  linear_next "${ANSWERS[@]}"
  reviewed ABC-102
  pr_waits ABC-102 "$PR2"
  gh_now "$(pr_of "$B1" "$PR1" OPEN)" "$(pr_of "$B2" "$PR2" OPEN "$B1")"
  rm -f "$TMP/curl-calls.log"
  merges_pass
  case $MERGES_OUT in *'ABC-103 was started'*) ;; *) fail "the pass did not start ABC-103: $MERGES_OUT" ;; esac
  [ "$(head_of "$W3" 2>&1)" = "$(head_of "$W2")" ] || fail "ABC-103's branch was not cut from ABC-102's: $MERGES_OUT"
  out=$("$E" task stack demo ABC-103 --json 2>&1) || fail "task stack --json exited non-zero: $out"
  [ "$(printf '%s' "$out" | jq -c '{below, base: .repos[0].base}')" = "{\"below\":\"ABC-102\",\"base\":\"$B2\"}" ] ||
    fail "task stack does not name ABC-102 as ABC-103's slice below: $out"
  n=$(curl_calls | grep -n 'IssueFilter' | head -1 | cut -d: -f1)
  [ -n "$n" ] || fail "the pass did not ask Linear what blocks ABC-101 and ABC-102: $(curl_calls)"
  grep -q '"number":{"in":\[101,102\]}' <<< "$(curl_calls | sed -n "${n}p")" ||
    fail "the question did not name ABC-101 and ABC-102: $(curl_calls | sed -n "${n}p")"
  cost=$(sent_body "$n" | question_cost 2>&1) || fail "could not count the question's cost: $cost"
  [ "$cost" -le 10000 ] || fail "the question costs $cost, over Linear's cap of 10,000"
}

# A slice's slice below needs every other slice that blocks the slice, done
# or not, and archived or not: ABC-103 needs ABC-101 and ABC-102, ABC-102
# needs ABC-101 and has passed its review step, and ABC-101 is done and
# archived, which archives its relations at both ends. Linear leaves an
# archived relation out of a list that does not ask for archived ones
# (linear_hides_archived), and stack_needs asks for them, so it reads that
# ABC-102 needs ABC-101, as the blockers of ABC-103 have it, and as `task ls`
# does. The watch's pass starts ABC-103 on ABC-102's branch, and the question
# costs no more than Linear lets one cost. Before this change stack_needs read
# that ABC-102 needs nothing, so the pass and `task start` held ABC-103 on
# ABC-102, though `task ls` showed it ready to start.
case_stack_starts_a_slice_on_the_slice_it_needs_when_the_one_it_needs_is_archived() {
  local both n cost
  stacked_demo
  commit_in "$W2" two.txt
  git -C "$W2" push -q -u origin "$B2"
  both=$(slice_below ABC-101 Done | jq -c --argjson two "$(slice_below ABC-102)" '. + $two')
  ANSWERS=()
  above_answer ABC-102 "[$(waiting_card ABC-103 Todo "$both" both ABC-100)]"
  ANSWERS+=("$(needs_answer '{"ABC-102":["ABC-101"]}')"
    "$(blocked_card_answer ABC-103 'Third slice' feat Todo "$both" ABC-100)"
    "$(needs_answer '{"ABC-102":["ABC-101"]}')"
    "$(move_answer ABC-103 Todo)" "$(moved_answer 'In Progress')")
  linear_next "$(archived_in "${ANSWERS[0]}" ABC-101)" "$(archived_in "${ANSWERS[1]}" ABC-101)" \
    "$(archived_in "${ANSWERS[2]}" ABC-101)" "$(archived_in "${ANSWERS[3]}" ABC-101)" "${ANSWERS[@]:4}"
  linear_hides_archived
  reviewed ABC-102
  pr_waits ABC-102 "$PR2"
  gh_now "$(pr_of "$B1" "$PR1" OPEN)" "$(pr_of "$B2" "$PR2" OPEN "$B1")"
  rm -f "$TMP/curl-calls.log"
  merges_pass
  case $MERGES_OUT in *'ABC-103 was started'*) ;; *) fail "the pass did not start ABC-103: $MERGES_OUT" ;; esac
  [ "$(head_of "$W3" 2>&1)" = "$(head_of "$W2")" ] || fail "ABC-103's branch was not cut from ABC-102's: $MERGES_OUT"
  n=$(curl_calls | grep -n 'IssueFilter' | head -1 | cut -d: -f1)
  [ -n "$n" ] || fail "the pass did not ask Linear what blocks ABC-102: $(curl_calls)"
  cost=$(sent_body "$n" | question_cost 2>&1) || fail "could not count the question's cost: $cost"
  [ "$cost" -le 10000 ] || fail "the question costs $cost, over Linear's cap of 10,000"
}

# The question about what blocks some slices gets exactly those slices, as
# Linear reads its filter (linear_reads_filters), however many newer cards
# their teams have: ABC-103 needs ABC-101, ABC-102 and XYZ-105, a slice of
# ABC-100 in another team, each past its review step, and ABC-102 needs the
# other two. Linear has the needs of 25 of ABC's cards, newest first, so
# ABC-101 and ABC-102 are older than its newest 20, and of XYZ-101, XYZ-102
# and XYZ-105, newer still. The watch's pass starts ABC-103 on ABC-102's
# branch, its slice below. What Linear answered holds the three slices
# alone: no other card of ABC, nor ABC-105, whose number is named for XYZ,
# nor XYZ-101 or XYZ-102, whose numbers are named for ABC. The question
# costs no more than Linear lets one cost. Before this change each team's
# key and numbers were one item of the filter's or, which Linear joins with
# or, so it answered with the newest 20 cards of both teams, ABC-102 was
# read as needing nothing, and the pass held ABC-103.
case_stack_asks_linear_for_exactly_the_slices_it_names() {
  local three pool n cost
  stacked_demo
  commit_in "$W2" two.txt
  git -C "$W2" push -q -u origin "$B2"
  three=$(slice_below ABC-101 | jq -c --argjson two "$(slice_below ABC-102)" --argjson x "$(slice_below XYZ-105)" '. + $two + $x')
  pool=$(jq -cn '{"XYZ-105": [], "XYZ-102": [], "XYZ-101": []}
    + ([range(125; 100; -1) | {key: "ABC-\(.)", value: []}] | from_entries)
    | .["ABC-102"] = ["ABC-101", "XYZ-105"]')
  ANSWERS=()
  above_answer ABC-102 "[$(waiting_card ABC-103 Todo "$three" both ABC-100)]"
  ANSWERS+=("$(needs_answer "$pool")"
    "$(blocked_card_answer ABC-103 'Third slice' feat Todo "$three" ABC-100)"
    "$(needs_answer "$pool")"
    "$(move_answer ABC-103 Todo)" "$(moved_answer 'In Progress')")
  above_answer XYZ-105
  linear_next "${ANSWERS[@]}"
  linear_reads_filters
  reviewed ABC-102
  reviewed XYZ-105
  pr_waits ABC-102 "$PR2"
  gh_now "$(pr_of "$B1" "$PR1" OPEN)" "$(pr_of "$B2" "$PR2" OPEN "$B1")"
  rm -f "$TMP/curl-calls.log"
  merges_pass
  case $MERGES_OUT in *'ABC-103 was started'*) ;; *) fail "the pass did not start ABC-103: $MERGES_OUT" ;; esac
  [ "$(head_of "$W3" 2>&1)" = "$(head_of "$W2")" ] || fail "ABC-103's branch was not cut from ABC-102's: $MERGES_OUT"
  n=$(curl_calls | grep -n 'IssueFilter' | head -1 | cut -d: -f1)
  [ -n "$n" ] || fail "the pass did not ask Linear what blocks ABC-101, ABC-102 and XYZ-105: $(curl_calls)"
  [ "$(judged_cards "$n")" = '["ABC-101","ABC-102","XYZ-105"]' ] ||
    fail "Linear did not answer with the three slices alone: $(judged_cards "$n") for $(sent_body "$n" | jq -c .variables)"
  cost=$(sent_body "$n" | question_cost 2>&1) || fail "could not count the question's cost: $cost"
  [ "$cost" -le 10000 ] || fail "the question costs $cost, over Linear's cap of 10,000"
}

# Where Linear cannot say what blocks the slices that may be a slice's slice
# below, the slice is neither started nor told it is held: ABC-103 needs
# ABC-101 and ABC-102, both past their review steps, and Linear answers the
# question about them with an error. The watch's pass says so, starts
# nothing and leaves no note that it looked above ABC-102, and task start
# stops saying so, rather than holding the card. ABC-110, which has no
# parent and which ABC-102 alone blocks, could never be stacked on it, so the
# pass says ABC-102 still blocks it, as ever. The next pass asks again, and
# starts ABC-103 on ABC-102 once Linear answers.
case_stack_asks_again_when_linear_cannot_say_what_blocks_a_slice() {
  local out both two
  stacked_demo
  commit_in "$W2" two.txt
  git -C "$W2" push -q -u origin "$B2"
  both=$(slice_below ABC-101 | jq -c --argjson two "$(slice_below ABC-102)" '. + $two')
  two=$(needs_answer '{"ABC-101":[],"ABC-102":["ABC-101"]}')
  ANSWERS=()
  above_answer ABC-102 "[$(waiting_card ABC-103 Todo "$both" both ABC-100), $(waiting_card ABC-110 Todo "$(slice_below ABC-102)")]"
  linear_next "${ANSWERS[@]}" "$two"
  linear_status_at 2 500
  reviewed ABC-102
  pr_waits ABC-102 "$PR2"
  gh_now "$(pr_of "$B1" "$PR1" OPEN)" "$(pr_of "$B2" "$PR2" OPEN "$B1")"
  merges_pass
  case $MERGES_OUT in
    *'Linear could not be asked what blocks ABC-101 and ABC-102: Linear answered with HTTP status 500'*'ABC-103 was not started: Linear could not be asked what blocks ABC-101 and ABC-102, which tells whether one of them is its slice below'*) ;;
    *) fail "the pass did not say Linear could not be asked: $MERGES_OUT" ;;
  esac
  case $MERGES_OUT in *'ABC-103 was not started: ABC-10'*'still blocks'*) fail "the pass said a slice still blocks ABC-103: $MERGES_OUT" ;; esac
  case $MERGES_OUT in
    *'ABC-110 was not started: ABC-102, in In Progress, still blocks it'*) ;;
    *) fail "the pass did not say ABC-102 still blocks ABC-110, which has no parent: $MERGES_OUT" ;;
  esac
  [ ! -e "$T/abc-103-third-slice" ] || fail "made a task for ABC-103: $MERGES_OUT"
  [ ! -e "$HOME/.config/ocnus/merges/demo/ABC-102.above" ] ||
    fail "noted that the slice above ABC-102 was looked for, so no pass asks again: $MERGES_OUT"
  linear_next "$(blocked_card_answer ABC-103 'Third slice' feat Todo "$both" ABC-100)" "$two"
  linear_status_at 2 500
  out=$("$E" task start demo ABC-103 2>&1) && fail "task start exited zero though Linear could not be asked: $out"
  case $out in
    *'ocnus: ABC-103 was not started: Linear could not be asked what blocks ABC-101 and ABC-102, which tells whether one of them is its slice below: Linear answered with HTTP status 500 and no result. Run this again once Linear answers.'*) ;;
    *) fail "task start did not say Linear could not be asked: $out" ;;
  esac
  case $out in *'is held'*) fail "task start held the card: $out" ;; esac
  [ ! -e "$T/abc-103-third-slice" ] || fail "task start made a task for ABC-103: $out"
  ANSWERS=()
  above_answer ABC-102 "[$(waiting_card ABC-103 Todo "$both" both ABC-100)]"
  ANSWERS+=("$two" "$(blocked_card_answer ABC-103 'Third slice' feat Todo "$both" ABC-100)" "$two"
    "$(move_answer ABC-103 Todo)" "$(moved_answer 'In Progress')")
  linear_next "${ANSWERS[@]}"
  merges_pass
  case $MERGES_OUT in *'ABC-103 was started'*) ;; *) fail "the next pass did not start ABC-103: $MERGES_OUT" ;; esac
  [ "$(head_of "$W3" 2>&1)" = "$(head_of "$W2")" ] || fail "ABC-103's branch was not cut from ABC-102's: $MERGES_OUT"
}

# --- the slice's own commits ------------------------------------------------

# A stacked slice's branch holds the slice below's commits and its own on
# top, so its pull request into the slice below's branch shows its own
# alone. `task restack`, before its first push, puts them on the slice
# below's newest commit on GitHub, by a rebase: still its own alone, and
# nothing is pushed, since GitHub does not have the branch yet.
case_stack_keeps_the_slices_own_commits() {
  stacked_demo
  local out
  commit_in "$W2" two.txt
  [ "$(own_commits "$W2" "$B1")" = 'change two.txt' ] ||
    fail "the slice above holds other commits than its own: $(own_commits "$W2" "$B1")"
  commit_in "$W1" fix.txt
  git -C "$W1" push -q origin "$B1"
  out=$("$E" task restack demo ABC-102 2>&1) || fail "task restack exited non-zero: $out"
  case $out in
    *"ABC-102's branches are up to date:"*"api: on $B1 at $(head_of "$W1" | cut -c1-12), rebased"*) ;;
    *) fail "task restack did not say it rebased api onto the slice below's newest commit: $out" ;;
  esac
  case $out in *pushed*) fail "pushed a branch GitHub does not have: $out" ;; esac
  [ "$(own_commits "$W2" "$B1")" = 'change two.txt' ] ||
    fail "after the restack, the slice above holds other commits than its own: $(own_commits "$W2" "$B1")"
  git -C "$W2" merge-base --is-ancestor "$(head_of "$W1")" HEAD || fail "the slice above is not on the slice below's newest commit"
  [ -z "$(on_origin "$API" "$B2")" ] || fail "pushed the slice above's branch"
  out=$("$E" task stack demo ABC-102 --json | jq -r '.repos[0].commit')
  [ "$out" = "$(head_of "$W1")" ] || fail "task stack does not name the commit it sits on now: $out"
}

# --- into the default branch ------------------------------------------------

# ABC-102, stacked on ABC-101, with a commit of its own, past its review step,
# its branch pushed and its pull request open into ABC-101's branch; then
# ABC-101's pull request merged on GitHub, into main.
below_merges_demo() {
  stacked_demo
  commit_in "$W2" two.txt
  git -C "$W2" push -q -u origin "$B2"
  reviewed ABC-102
  pr_waits ABC-102 "$PR2"
  merge_on_origin "$API" "$B1"
  gh_now "$(pr_of "$B1" "$PR1" MERGED)" "$(pr_of "$B2" "$PR2" OPEN "$B1")"
}

# Once the pull request below merges, ocnus's watch records its merge, and
# in the same pass moves the one above into the default branch: it rebases
# the slice's own commits onto the default branch as GitHub has it, pushes
# its branch with lease, and moves its pull request into the default branch
# with gh pr edit --base. Nothing is recorded of the slice above until its
# own pull request merges, into the default branch, at a later pass.
case_stack_moves_the_pull_request_once_the_one_below_merges() {
  below_merges_demo
  local before
  before=$(on_origin "$API" "$B2")
  ANSWERS=()
  above_answer ABC-102
  merge_answers ABC-101
  linear_next "${ANSWERS[@]}"
  merges_pass
  [ "$(merged_rows ABC-101)" = 1 ] || fail "did not record the merge below: $MERGES_OUT"
  [ "$(retargets)" = "pr edit $PR2 --base main" ] || fail "did not move the pull request above into main: $(gh_calls)"
  git -C "$W2" fetch -q origin
  git -C "$W2" merge-base --is-ancestor origin/main HEAD || fail "did not put the slice above on main: $MERGES_OUT"
  [ "$(own_commits "$W2" origin/main)" = 'change two.txt' ] ||
    fail "the slice above holds other commits than its own on main: $(own_commits "$W2" origin/main)"
  [ "$(on_origin "$API" "$B2")" = "$(head_of "$W2")" ] || fail "did not push the rebased branch"
  [ "$(on_origin "$API" "$B2")" != "$before" ] || fail "the branch on GitHub is as it was"
  [ -z "$(git -C "$W2" status --porcelain)" ] || fail "left the worktree changed: $(git -C "$W2" status --porcelain)"
  case $MERGES_OUT in
    *"ABC-102 in 'demo': ABC-101 has merged, so api: on main at "*", rebased and pushed, and its pull request moved into main"*) ;;
    *) fail "the watch did not say what it did: $MERGES_OUT" ;;
  esac
  [ "$("$E" task stack demo ABC-102 --json | jq -r '.repos[0].base')" = main ] || fail "task stack does not say api is on main"
  [ "$(merged_rows ABC-102)" = 0 ] || fail "recorded the merge of the slice above"
  # The next pass leaves it as it is: it is on main.
  ANSWERS=()
  linear_next
  rm -f "$TMP/gh-calls.log"
  merges_pass
  [ -z "$(retargets)" ] || fail "moved the pull request again: $(retargets)"
  [ "$(merged_rows ABC-102)" = 0 ] || fail "recorded the merge of the slice above, whose pull request is open"
  # Its own pull request merges into main, and its merge is recorded.
  merge_on_origin "$API" "$B2"
  gh_now "$(pr_of "$B2" "$PR2" MERGED)"
  ANSWERS=()
  merge_answers ABC-102
  linear_next "${ANSWERS[@]}"
  merges_pass
  [ "$(merged_rows ABC-102)" = 1 ] || fail "did not record the merge of the slice above: $MERGES_OUT"
}

# Three slices stacked one on another merge one at a time from the bottom:
# each pull request goes into the default branch once the one below it has
# merged, and not before. The first merges with a merge commit, and the
# second and third by squash, so the third goes into the default branch with
# its own commits alone, and each task is finished once its merge is
# recorded.
case_stack_merges_three_slices_from_the_bottom() {
  stacked_demo
  commit_in "$W2" two.txt
  git -C "$W2" push -q -u origin "$B2"
  ANSWERS=()
  above_answer ABC-102 "[$(waiting_card ABC-103 Todo "$(slice_below ABC-102)" both ABC-100)]"
  start_answers ABC-103 'Third slice' "$(slice_below ABC-102)"
  linear_next "${ANSWERS[@]}"
  reviewed ABC-102
  pr_waits ABC-102 "$PR2"
  gh_now "$(pr_of "$B1" "$PR1" OPEN)" "$(pr_of "$B2" "$PR2" OPEN "$B1")"
  merges_pass
  [ "$(head_of "$W3" 2>&1)" = "$(head_of "$W2")" ] || fail "the third slice did not start on the second: $MERGES_OUT"
  commit_in "$W3" three.txt
  git -C "$W3" push -q -u origin "$B3"
  linear_next "$(blocks_answer ABC-103 'In Progress')"
  reviewed ABC-103
  pr_waits ABC-103 "$PR3"
  # The first merges: the second goes into main, and the third stays on the second.
  merge_on_origin "$API" "$B1"
  gh_now "$(pr_of "$B1" "$PR1" MERGED)" "$(pr_of "$B2" "$PR2" OPEN "$B1")" "$(pr_of "$B3" "$PR3" OPEN "$B2")"
  ANSWERS=()
  above_answer ABC-103
  merge_answers ABC-101
  linear_next "${ANSWERS[@]}"
  merges_pass
  [ "$(retargets)" = "pr edit $PR2 --base main" ] || fail "at the first merge, moved $(retargets), not the second alone: $MERGES_OUT"
  [ "$("$E" task stack demo ABC-103 --json | jq -r '.repos[0].base')" = "$B2" ] || fail "moved the third slice off the second"
  # The second merges by squash: the third goes into main, holding none of
  # the second's commits a second time.
  squash_on_origin "$API" "$B2" refs/pull/8/head
  gh_now "$(pr_of "$B2" "$PR2" MERGED)" "$(pr_of "$B3" "$PR3" OPEN "$B2")"
  rm -f "$TMP/gh-calls.log"
  ANSWERS=()
  merge_answers ABC-102
  linear_next "${ANSWERS[@]}"
  merges_pass
  [ "$(merged_rows ABC-102)" = 1 ] || fail "did not record the second merge: $MERGES_OUT"
  [ "$(retargets)" = "pr edit $PR3 --base main" ] || fail "at the second merge, moved $(retargets), not the third alone: $MERGES_OUT"
  git -C "$W3" fetch -q origin
  [ "$(own_commits "$W3" origin/main)" = 'change three.txt' ] ||
    fail "the third slice holds other commits than its own on main: $(own_commits "$W3" origin/main)"
  # The third merges by squash too.
  squash_on_origin "$API" "$B3" refs/pull/9/head
  gh_now "$(pr_of "$B3" "$PR3" MERGED)"
  ANSWERS=()
  merge_answers ABC-103
  linear_next "${ANSWERS[@]}"
  merges_pass
  [ "$(merged_rows ABC-103)" = 1 ] || fail "did not record the third merge: $MERGES_OUT"
  for card in ABC-101 ABC-102 ABC-103; do
    [ "$(merged_rows "$card")" = 1 ] || fail "$card's merge is recorded $(merged_rows "$card") times, not once"
  done
  for card in abc-101-first-slice abc-102-second-slice abc-103-third-slice; do
    [ ! -e "$T/$card" ] || fail "did not finish $card's task: $MERGES_OUT"
  done
}

# A pull request merged into the slice below's branch with a merge commit
# is in the default branch once the pull request below merges into the
# default branch with it, as the commit at its head is: the pass records the
# merges of both. One whose pull request below has not merged stays waiting,
# as case_stack_leaves_a_slice_whose_work_missed_the_default_branch shows.
case_stack_records_a_merge_only_in_the_default_branch() {
  stacked_demo
  commit_in "$W2" two.txt
  git -C "$W2" push -q -u origin "$B2"
  reviewed ABC-102
  pr_waits ABC-102 "$PR2"
  merge_on_origin "$API" "$B2" "$B1"
  merge_on_origin "$API" "$B1"
  gh_now "$(pr_of "$B1" "$PR1" MERGED)" "$(pr_of "$B2" "$PR2" MERGED "$B1" "$(head_of "$W2")")"
  ANSWERS=()
  above_answer ABC-102
  merge_answers ABC-101
  merge_answers ABC-102
  linear_next "${ANSWERS[@]}"
  merges_pass
  [ "$(merged_rows ABC-101)" = 1 ] || fail "did not record the merge below: $MERGES_OUT"
  [ "$(merged_rows ABC-102)" = 1 ] || fail "did not record the merge once its head is in main: $MERGES_OUT"
}

# ABC-102's pull request merged into ABC-101's branch, by $1, then ABC-101's
# into main, by $2, each as merge_by merges, as on LAB-622: so the commit at
# the head of ABC-102's pull request is not in main when either is a squash
# or a rebase. GitHub says each has merged, ABC-102's into ABC-101's branch,
# with the commit it merged as there. It fails when ABC-102's head is in main
# all the same, as no such row is.
#   merged_through_below <squash|merge|ff> <squash|rebase>
merged_through_below() {
  local m2
  commit_in "$W2" two.txt
  git -C "$W2" push -q -u origin "$B2"
  reviewed ABC-102
  pr_waits ABC-102 "$PR2"
  merge_by "$1" "$B2" "$B1" refs/pull/8/head
  m2=$MERGED_AS
  merge_by "$2" "$B1" main refs/pull/7/head
  ! in_main "$(head_of "$W2")" || fail "ABC-102's head is in main after $1 then $2, so the row shows nothing"
  gh_now "$(pr_of "$B1" "$PR1" MERGED)" "$(pr_merge_commit "$(pr_of "$B2" "$PR2" MERGED "$B1" "$(head_of "$W2")")" "$m2")"
}

# A stacked slice's pull request merged into the slice below's branch, then
# the one below merged into main by squash or rebase, as ocnus merges by
# squash (LAB-578): no commit of the slice's head is in main, yet its work
# is, through the pull request below. One pass records the merges of both,
# moves both cards to Done and finishes ABC-102's task. Each row is how
# ABC-102's merged into ABC-101's branch, then how ABC-101's merged into
# main: the first is LAB-622's.
case_stack_records_a_slice_merged_into_a_branch_squashed_below() {
  local row
  for row in squash:squash merge:squash squash:rebase; do
    demo_afresh stacked_demo
    merged_through_below "${row%:*}" "${row#*:}"
    ANSWERS=()
    above_answer ABC-102
    merge_answers ABC-101
    merge_answers ABC-102
    linear_next "${ANSWERS[@]}"
    merges_pass
    [ "$(merged_rows ABC-101)" = 1 ] || fail "$row: did not record the merge below: $MERGES_OUT"
    [ "$(merged_rows ABC-102)" = 1 ] || fail "$row: did not record the merge of the slice merged into it: $MERGES_OUT"
    [ "$(changes_sent | grep -c '')" = 2 ] || fail "$row: did not move both cards to Done: $(changes_sent)"
    [ ! -e "$W2" ] || fail "$row: did not finish ABC-102's task: $MERGES_OUT"
  done
}

# Three slices, each stacked on the one before it, as
# case_stack_merges_three_slices_from_the_bottom starts them, with no agent
# in a tab, so that nothing holds a task; then each slice's pull request
# merged into the branch of the one below by squash, from the top, and
# ABC-101's into main by squash. One pass follows each down to main, records
# all three merges and finishes the tasks of ABC-102 and ABC-103.
case_stack_records_a_chain_squashed_from_the_bottom() {
  stacked_demo
  local m2 m3
  commit_in "$W2" two.txt
  git -C "$W2" push -q -u origin "$B2"
  ANSWERS=()
  above_answer ABC-102 "[$(waiting_card ABC-103 Todo "$(slice_below ABC-102)" both ABC-100)]"
  start_answers ABC-103 'Third slice' "$(slice_below ABC-102)"
  linear_next "${ANSWERS[@]}"
  reviewed ABC-102
  pr_waits ABC-102 "$PR2"
  gh_now "$(pr_of "$B1" "$PR1" OPEN)" "$(pr_of "$B2" "$PR2" OPEN "$B1")"
  merges_pass
  [ "$(head_of "$W3" 2>&1)" = "$(head_of "$W2")" ] || fail "the third slice did not start on the second: $MERGES_OUT"
  commit_in "$W3" three.txt
  git -C "$W3" push -q -u origin "$B3"
  linear_next "$(blocks_answer ABC-103 'In Progress')"
  reviewed ABC-103
  pr_waits ABC-103 "$PR3"
  merge_by squash "$B3" "$B2" refs/pull/9/head
  m3=$MERGED_AS
  merge_by squash "$B2" "$B1" refs/pull/8/head
  m2=$MERGED_AS
  merge_by squash "$B1" main refs/pull/7/head
  gh_now "$(pr_of "$B1" "$PR1" MERGED)" \
    "$(pr_merge_commit "$(pr_of "$B2" "$PR2" MERGED "$B1" "$(head_of "$W2")")" "$m2")" \
    "$(pr_merge_commit "$(pr_of "$B3" "$PR3" MERGED "$B2" "$(head_of "$W3")")" "$m3")"
  ANSWERS=()
  above_answer ABC-103
  merge_answers ABC-101
  merge_answers ABC-102
  merge_answers ABC-103
  linear_next "${ANSWERS[@]}"
  merges_pass
  local card
  for card in ABC-101 ABC-102 ABC-103; do
    [ "$(merged_rows "$card")" = 1 ] || fail "did not record $card's merge: $MERGES_OUT"
  done
  [ ! -e "$W2" ] || fail "did not finish ABC-102's task: $(store_q "select flags from handoffs where card = 'ABC-102' and next = 'merged'")"
  [ ! -e "$W3" ] || fail "did not finish ABC-103's task: $(store_q "select flags from handoffs where card = 'ABC-103' and next = 'merged'")"
}

# ABC-102's pull request merged into ABC-101's branch, but its work never
# reached main, so its merge is not recorded, its task stays and nothing
# moves in Linear for it. Rows: ABC-101's pull request is still open, or was
# closed without merging; ABC-101's merged into main by squash before
# ABC-102's merged into its branch, so main holds none of ABC-102's work.
case_stack_leaves_a_slice_whose_work_missed_the_default_branch() {
  local row m2 moved
  for row in open closed squashed-first; do
    demo_afresh stacked_demo
    commit_in "$W2" two.txt
    git -C "$W2" push -q -u origin "$B2"
    reviewed ABC-102
    pr_waits ABC-102 "$PR2"
    ANSWERS=()
    above_answer ABC-102
    if [ "$row" != squashed-first ]; then
      merge_by squash "$B2" "$B1" refs/pull/8/head
      m2=$MERGED_AS
      gh_now "$(pr_of "$B1" "$PR1" "$(printf '%s' "$row" | tr '[:lower:]' '[:upper:]')")" "$(pr_merge_commit "$(pr_of "$B2" "$PR2" MERGED "$B1" "$(head_of "$W2")")" "$m2")"
      moved=0
    else
      merge_by squash "$B1" main refs/pull/7/head
      merge_by squash "$B2" "$B1" refs/pull/8/head
      m2=$MERGED_AS
      gh_now "$(pr_of "$B1" "$PR1" MERGED)" "$(pr_merge_commit "$(pr_of "$B2" "$PR2" MERGED "$B1" "$(head_of "$W2")")" "$m2")"
      merge_answers ABC-101
      moved=1
    fi
    linear_next "${ANSWERS[@]}"
    merges_pass
    [ "$(merged_rows ABC-102)" = 0 ] || fail "$row: recorded the merge of a slice whose work missed main: $MERGES_OUT"
    [ -d "$W2" ] || fail "$row: finished the task of a slice whose work missed main"
    [ "$(changes_sent | grep -c '')" = "$moved" ] || fail "$row: moved a card for ABC-102 in Linear: $(changes_sent)"
  done
}

# On GitLab, where a commit in the head below that makes the same change as
# the one a merge request merged as counts too (forge_holds with patch), a
# merge request merged into ABC-101's branch after ABC-101's had merged into
# main by squash, and so after GitLab kept its head, still never reached
# main: its merge is not recorded and its task stays. The merge below is.
# Rows: MR2 squashed into ABC-101's branch, or fast-forwarded into it.
case_stack_leaves_a_merge_request_whose_work_missed_the_default_branch_on_gitlab() {
  local row mr2
  for row in squash ff; do
    demo_afresh gitlab_stacked_demo
    commit_in "$W2" two.txt
    git -C "$W2" push -q -u origin "$B2"
    reviewed ABC-102
    pr_waits ABC-102 "$MR2"
    merge_by squash "$B1" main refs/merge-requests/7/head
    merge_by "$row" "$B2" "$B1" refs/merge-requests/8/head
    mr2=$(gl_mr "$B2" "$MR2" merged "$B1" "$(head_of "$W2")")
    [ "$row" != squash ] || mr2=$(mr_squash_commit "$mr2" "$MERGED_AS")
    gl_now "$(gl_mr "$B1" "$MR1" merged)" "$mr2"
    ANSWERS=()
    above_answer ABC-102
    merge_answers ABC-101
    linear_next "${ANSWERS[@]}"
    merges_pass
    [ "$(merged_rows ABC-101)" = 1 ] || fail "$row: did not record the merge below: $MERGES_OUT"
    [ "$(merged_rows ABC-102)" = 0 ] || fail "$row: recorded the merge of a merge request whose work missed main: $MERGES_OUT"
    [ -d "$W2" ] || fail "$row: finished the task of a merge request whose work missed main"
  done
}

# Work pushed to ABC-102's branch after its pull request merged into
# ABC-101's is not in main, though the rest of its work is. The watch
# records the merge, but leaves the task, naming the commit on the merge's
# flags, and task finish refuses it, naming the commit too. Once the
# worktree no longer holds that commit, task finish, run by hand, finishes
# the task: the rest of its work reached main through the pull request
# below.
case_stack_keeps_work_pushed_after_a_merge_into_the_branch_below() {
  stacked_demo
  local m2 h2 late out
  commit_in "$W2" two.txt
  git -C "$W2" push -q -u origin "$B2"
  reviewed ABC-102
  pr_waits ABC-102 "$PR2"
  merge_by squash "$B2" "$B1" refs/pull/8/head
  m2=$MERGED_AS h2=$(head_of "$W2")
  commit_in "$W2" late.txt
  git -C "$W2" push -q origin "$B2"
  late=$(git -C "$W2" rev-parse --short HEAD)
  merge_by squash "$B1" main refs/pull/7/head
  gh_now "$(pr_of "$B1" "$PR1" MERGED)" "$(pr_merge_commit "$(pr_of "$B2" "$PR2" MERGED "$B1" "$h2")" "$m2")"
  ANSWERS=()
  above_answer ABC-102
  merge_answers ABC-101
  merge_answers ABC-102
  linear_next "${ANSWERS[@]}"
  merges_pass
  [ "$(merged_rows ABC-102)" = 1 ] || fail "did not record the merge: $MERGES_OUT"
  [ -d "$W2" ] || fail "finished a task with work pushed after its merge"
  case $(store_q "select flags from handoffs where card = 'ABC-102' and next = 'merged'") in
    *'task not finished'*"$late change late.txt"*) ;;
    *) fail "the merge's flags do not name the work kept: $(store_q "select flags from handoffs where card = 'ABC-102' and next = 'merged'")" ;;
  esac
  out=$("$E" task finish demo ABC-102 2>&1) && fail "task finish finished a task with work pushed after its merge: $out"
  case $out in *"$late change late.txt"*) ;; *) fail "task finish did not name the work kept: $out" ;; esac
  git -C "$W2" reset -q --hard "$h2"
  out=$("$E" task finish demo ABC-102 2>&1) || fail "task finish refused the task once the late work was dropped: $out"
  [ ! -e "$W2" ] || fail "task finish left ABC-102's worktree: $out"
  case $out in *"Finished task 'abc-102-second-slice'"*) ;; *) fail "task finish did not say it finished: $out" ;; esac
}

# --- never under an agent at work, and forced only with lease ---------------

# ABC-102's agent in its task's tab, in t1, with its status $1 as hc_term
# takes it.
agent_is() {
  core_terminals abc-102-second-slice:t1
  hc_term t1 "$1"
}

# While the agent works in the slice's worktree, the pass leaves it as it
# is, its HEAD, its files and its branch on GitHub, and moves nothing; it
# moves the pull request at a pass after the agent's turn has ended.
case_stack_waits_for_a_working_agent() {
  below_merges_demo
  agent_is working
  local head files before
  printf 'not yet\n' > "$W2/scratch.txt"
  head=$(head_of "$W2") files=$(ls -a "$W2") before=$(on_origin "$API" "$B2")
  ANSWERS=()
  above_answer ABC-102
  merge_answers ABC-101
  linear_next "${ANSWERS[@]}"
  merges_pass
  [ "$(merged_rows ABC-101)" = 1 ] || fail "did not record the merge below: $MERGES_OUT"
  [ "$(head_of "$W2")" = "$head" ] || fail "changed the worktree's HEAD while its agent works"
  [ "$(ls -a "$W2")" = "$files" ] || fail "changed the worktree's files while its agent works"
  [ "$(cat "$W2/scratch.txt")" = 'not yet' ] || fail "changed a file the agent was writing"
  [ "$(on_origin "$API" "$B2")" = "$before" ] || fail "pushed the branch while its agent works"
  [ -z "$(retargets)" ] || fail "moved the pull request while its agent works: $(retargets)"
  case $MERGES_OUT in *'its agent is at work'*) ;; *) fail "did not say it waits for the agent: $MERGES_OUT" ;; esac
  rm -f "$W2/scratch.txt"
  agent_is idle
  linear_next
  merges_pass
  [ "$(retargets)" = "pr edit $PR2 --base main" ] || fail "did not move the pull request once the agent's turn ended: $MERGES_OUT"
}

# Whether a rebase is under way in the worktree $1.
rebasing() {
  [ -e "$(git -C "$1" rev-parse --git-path rebase-merge)" ] || [ -e "$(git -C "$1" rev-parse --git-path rebase-apply)" ]
}

# A rebase onto the default branch that conflicts is aborted: the worktree
# is left as it was, with no rebase under way, its branch on GitHub too, and
# the pull request is not moved. The agent is woken once, told why and to
# bring it up to date with `task restack`, as sdlc-pr says; the next pass
# leaves it to the agent. Its `task restack` stops at the conflict, the
# rebase left under way for it to settle, which the passes leave alone; once
# it is settled, `task restack` again pushes the branch with lease and moves
# its pull request into main.
case_stack_leaves_a_conflict_to_the_agent() {
  below_merges_demo
  commit_on_origin "$API" main two.txt 'not what the slice wrote'
  agent_is idle
  local head before
  head=$(head_of "$W2") before=$(on_origin "$API" "$B2")
  ANSWERS=()
  above_answer ABC-102
  merge_answers ABC-101
  linear_next "${ANSWERS[@]}"
  merges_pass
  [ "$(merged_rows ABC-101)" = 1 ] || fail "did not record the merge below: $MERGES_OUT"
  [ "$(head_of "$W2")" = "$head" ] || fail "left the worktree on another commit: $MERGES_OUT"
  [ -z "$(git -C "$W2" status --porcelain)" ] || fail "left the worktree changed: $(git -C "$W2" status --porcelain)"
  ! rebasing "$W2" || fail "left a rebase under way"
  [ "$(on_origin "$API" "$B2")" = "$before" ] || fail "pushed the branch"
  [ -z "$(retargets)" ] || fail "moved the pull request: $(retargets)"
  [ "$(sends | grep -c '')" = 1 ] || fail "did not wake the agent once: $(sends)"
  case $(sends) in
    "send t1 ocnus-merges: $PR2 could not be moved into its default branch once the pull request below it merged: rebasing api's $B2 onto main conflicts in two.txt, so it was left as it was. Bring it up to date with ocnus task restack demo ABC-102, as sdlc-pr says.") ;;
    *) fail "did not tell the agent why: $(sends)" ;;
  esac
  linear_next
  merges_pass
  [ "$(sends | grep -c '')" = 1 ] || fail "woke the agent again: $(sends)"
  [ "$(head_of "$W2")" = "$head" ] || fail "the next pass changed the worktree"

  # The agent's restack stops at the conflict, and leaves it to settle.
  local out main
  out=$("$E" task restack demo ABC-102 2>&1) && fail "task restack exited zero at a conflict: $out"
  case $out in
    *"rebasing api's $B2 onto main stopped at a conflict in two.txt, and is left under way in $W2 for you to settle"*"then run ocnus task restack demo ABC-102 again"*) ;;
    *) fail "task restack did not say the rebase is left to settle: $out" ;;
  esac
  rebasing "$W2" || fail "task restack did not leave the rebase under way"
  [ "$(on_origin "$API" "$B2")" = "$before" ] || fail "pushed the branch at a conflict"
  out=$("$E" task restack demo ABC-102 2>&1) && fail "task restack exited zero with the rebase still under way: $out"
  case $out in *"the rebase of api's branch onto "*" is still under way in $W2"*) ;; *) fail "did not say the rebase is still under way: $out" ;; esac
  # The passes leave it to the agent, under way, and wake it no more.
  linear_next
  merges_pass
  rebasing "$W2" || fail "a pass touched the rebase left to settle: $MERGES_OUT"
  [ "$(sends | grep -c '')" = 1 ] || fail "woke the agent again: $(sends)"
  [ -z "$(retargets)" ] || fail "moved the pull request while the rebase is left to settle: $(retargets)"
  # Settled, the next restack pushes it with lease and moves its pull request.
  printf 'what the slice wrote, on main\n' > "$W2/two.txt"
  git -C "$W2" add two.txt
  GIT_EDITOR=true git -C "$W2" rebase --continue >/dev/null 2>&1 || fail "could not settle the rebase"
  main=$(git -C "$W2" rev-parse origin/main)
  out=$("$E" task restack demo ABC-102 2>&1) || fail "task restack exited non-zero once the rebase was settled: $out"
  case $out in
    *"api: on main at $(printf '%s' "$main" | cut -c1-12), rebased and pushed, and its pull request moved into main"*) ;;
    *) fail "task restack did not push and move the settled branch: $out" ;;
  esac
  [ "$(on_origin "$API" "$B2")" = "$(head_of "$W2")" ] || fail "did not push the settled branch"
  [ "$(own_commits "$W2" origin/main)" = 'change two.txt' ] || fail "the settled branch holds other commits than its own: $(own_commits "$W2" origin/main)"
  [ "$(retargets)" = "pr edit $PR2 --base main" ] || fail "did not move the pull request into main: $(retargets)"
  [ "$(store_q "select coalesce(onto, '') || '|' || coalesce(lease, '') from stacks where card = 'ABC-102'")" = '|' ] ||
    fail "kept the rebase left to settle: $(store_q 'select * from stacks')"
  [ "$("$E" task stack demo ABC-102 --json | jq -r '.repos[0].base + " " + .repos[0].commit')" = "main $main" ] ||
    fail "task stack does not say api is on main: $("$E" task stack demo ABC-102 2>&1)"
}

# A rebase that `task restack` left to settle is pushed with the lease noted
# when it began, since the branch no longer holds what GitHub has: when the
# branch moved on GitHub while it was settled, GitHub refuses the push, and
# the commit pushed from elsewhere stays, even once this machine has fetched
# it.
case_stack_settles_with_the_lease_it_began_with() {
  stacked_demo
  local out pushed settled
  commit_in "$W2" two.txt
  git -C "$W2" push -q -u origin "$B2"
  commit_in "$W1" two.txt 'not what the slice above wrote'
  git -C "$W1" push -q origin "$B1"
  out=$("$E" task restack demo ABC-102 2>&1) && fail "task restack exited zero at a conflict: $out"
  rebasing "$W2" || fail "task restack did not leave the rebase under way: $out"
  printf 'both\n' > "$W2/two.txt"
  git -C "$W2" add two.txt
  GIT_EDITOR=true git -C "$W2" rebase --continue >/dev/null 2>&1 || fail "could not settle the rebase"
  commit_on_origin "$API" "$B2" elsewhere.txt 'pushed from elsewhere'
  git -C "$W2" fetch -q origin
  pushed=$(on_origin "$API" "$B2") settled=$(head_of "$W2")
  out=$("$E" task restack demo ABC-102 2>&1) && fail "task restack exited zero when GitHub refused the push: $out"
  case $out in *"GitHub refused the push of api's $B2"*) ;; *) fail "did not say GitHub refused the push: $out" ;; esac
  [ "$(on_origin "$API" "$B2")" = "$pushed" ] || fail "pushed over the commit pushed from elsewhere"
  [ "$(head_of "$W2")" = "$settled" ] || fail "did not leave the settled branch as it was"
  ! rebasing "$W2" || fail "left a rebase under way"
}

# A rebase that `task restack` left to settle is pushed by itself, as task
# handover pushes it (stack_push_settled), only once it is settled: while
# it is under way, nothing is pushed and it is still held. Settled, it is
# pushed with the lease noted when it began, not rebased again onto a newer
# commit of the slice below, and the repo is recorded at the commit it was
# rebased onto, held no more. When the branch has moved on GitHub since the
# rebase began, GitHub refuses the push, and the commit pushed from
# elsewhere stays, with the rebase still held.
case_stack_pushes_a_settled_rebase_by_itself() {
  stacked_demo
  local out before onto settled
  commit_in "$W2" two.txt
  git -C "$W2" push -q -u origin "$B2"
  commit_in "$W1" two.txt 'not what the slice above wrote'
  git -C "$W1" push -q origin "$B1"
  before=$(on_origin "$API" "$B2") onto=$(head_of "$W1")
  out=$("$E" task restack demo ABC-102 2>&1) && fail "task restack exited zero at a conflict: $out"
  rebasing "$W2" || fail "task restack did not leave the rebase under way: $out"
  lib_call stack_push_settled demo ABC-102 api "$W2" && fail "stack_push_settled pushed a rebase still under way"
  [ "$(on_origin "$API" "$B2")" = "$before" ] || fail "pushed a rebase still under way"
  printf 'both\n' > "$W2/two.txt"
  git -C "$W2" add two.txt
  GIT_EDITOR=true git -C "$W2" rebase --continue >/dev/null 2>&1 || fail "could not settle the rebase"
  settled=$(head_of "$W2")
  # The slice below moves on meanwhile, which the push leaves for task restack.
  commit_in "$W1" more.txt 'more of the slice below'
  git -C "$W1" push -q origin "$B1"
  lib_call stack_push_settled demo ABC-102 api "$W2" || fail "stack_push_settled exited non-zero once the rebase was settled"
  [ "$(on_origin "$API" "$B2")" = "$settled" ] || fail "did not push the settled branch"
  [ "$(head_of "$W2")" = "$settled" ] || fail "did not leave the settled branch as it was"
  [ "$(store_q "select base || '|' || sha || '|' || coalesce(onto, '') || '|' || coalesce(lease, '') from stacks where card = 'ABC-102' and repo = 'api'")" = "$B1|$onto||" ] ||
    fail "did not record the repo at the commit it was rebased onto, held no more: $(store_q "select * from stacks where card = 'ABC-102'")"
  lib_call stack_push_settled demo ABC-102 api "$W2" && fail "stack_push_settled pushed a repo it holds no rebase of"

  # Held again, at a lease GitHub's branch has moved past.
  store_q "update stacks set onto = '$onto', lease = '$settled' where card = 'ABC-102' and repo = 'api'" >/dev/null
  commit_on_origin "$API" "$B2" elsewhere.txt 'pushed from elsewhere'
  before=$(on_origin "$API" "$B2")
  lib_call stack_push_settled demo ABC-102 api "$W2" && fail "stack_push_settled pushed over a branch that moved on GitHub"
  [ "$(on_origin "$API" "$B2")" = "$before" ] || fail "pushed over the commit pushed from elsewhere"
  [ "$(store_q "select coalesce(onto, '') || '|' || coalesce(lease, '') from stacks where card = 'ABC-102' and repo = 'api'")" = "$onto|$settled" ] ||
    fail "no longer holds the rebase it could not push: $(store_q "select * from stacks where card = 'ABC-102'")"
}

# A rebase that `task restack` left to settle onto the default branch, once
# the slice below has merged, is recorded there and has its pull request
# moved by task restack alone: settled, it is not one that is pushed by
# itself (stack_settled_below), so task handover refuses it
# (handover_unpushed), and stack_push_settled pushes, records and moves
# nothing.
case_stack_leaves_a_settled_rebase_onto_main_to_task_restack() {
  below_merges_demo
  commit_on_origin "$API" main two.txt 'not what the slice wrote'
  agent_is idle
  local out held before
  ANSWERS=()
  above_answer ABC-102
  merge_answers ABC-101
  linear_next "${ANSWERS[@]}"
  merges_pass
  out=$("$E" task restack demo ABC-102 2>&1) && fail "task restack exited zero at a conflict: $out"
  rebasing "$W2" || fail "task restack did not leave the rebase under way: $out"
  printf 'what the slice wrote, on main\n' > "$W2/two.txt"
  git -C "$W2" add two.txt
  GIT_EDITOR=true git -C "$W2" rebase --continue >/dev/null 2>&1 || fail "could not settle the rebase"
  held=$(store_q "select base || '|' || sha || '|' || coalesce(onto, '') || '|' || coalesce(lease, '') from stacks where card = 'ABC-102'")
  before=$(on_origin "$API" "$B2")
  lib_call handover_unpushed demo ABC-102 "$T/abc-102-second-slice" || fail "task handover would push a rebase onto main"
  lib_call stack_push_settled demo ABC-102 api "$W2" && fail "stack_push_settled pushed a rebase onto main"
  [ "$(on_origin "$API" "$B2")" = "$before" ] || fail "pushed the rebase onto main"
  [ "$(store_q "select base || '|' || sha || '|' || coalesce(onto, '') || '|' || coalesce(lease, '') from stacks where card = 'ABC-102'")" = "$held" ] ||
    fail "changed the record of the rebase: $(store_q "select * from stacks where card = 'ABC-102'")"
  [ -z "$(retargets)" ] || fail "moved the pull request: $(retargets)"
}

# A rebase that `task restack` left to settle as it took a branch GitHub
# rewrote in a stack is onto a commit of the card's own branch, which task
# restack records otherwise: settled, it is not one that is pushed by itself
# (stack_settled_below), so task handover refuses it (handover_unpushed),
# and stack_push_settled pushes and records nothing, so no later restack
# takes the card's earlier commits for the slice below's.
case_stack_leaves_a_settled_rebase_of_a_rewritten_branch_to_task_restack() {
  github_stack_demo
  local out old1 held before
  old1=$(head_of "$W1")
  commit_in "$W2" x.txt 'what the slice above wrote'
  commit_in "$W1" x.txt 'what the slice below wrote'
  git -C "$W1" push -q origin "$B1"
  gh_rebases "$API" "$B2" "$B1" "$old1" || fail "could not rewrite $B2 as GitHub does"
  out=$("$E" task restack demo ABC-102 2>&1) && fail "task restack exited zero at a conflict: $out"
  rebasing "$W2" || fail "task restack did not leave the rebase under way: $out"
  printf 'both\n' > "$W2/x.txt"
  git -C "$W2" add x.txt
  GIT_EDITOR=true git -C "$W2" rebase --continue >/dev/null 2>&1 || fail "could not settle the rebase"
  held=$(store_q "select base || '|' || sha || '|' || coalesce(onto, '') || '|' || coalesce(lease, '') from stacks where card = 'ABC-102'")
  before=$(on_origin "$API" "$B2")
  lib_call handover_unpushed demo ABC-102 "$T/abc-102-second-slice" || fail "task handover would push a rebase onto the card's own branch"
  lib_call stack_push_settled demo ABC-102 api "$W2" && fail "stack_push_settled pushed a rebase onto the card's own branch"
  [ "$(on_origin "$API" "$B2")" = "$before" ] || fail "pushed the rebase onto the card's own branch"
  [ "$(store_q "select base || '|' || sha || '|' || coalesce(onto, '') || '|' || coalesce(lease, '') from stacks where card = 'ABC-102'")" = "$held" ] ||
    fail "changed the record of the rebase: $(store_q "select * from stacks where card = 'ABC-102'")"
}

# A branch that has moved on GitHub since this machine last saw it is never
# pushed over by the watch: the commit pushed from elsewhere stays on GitHub,
# the worktree is left as it was, and the agent is woken. Here the watch has
# fetched it already, finishing the task below, so it does not push at all;
# had it not, GitHub would refuse the push with lease, as the next case has
# it.
case_stack_never_pushes_over_a_moved_branch() {
  below_merges_demo
  commit_on_origin "$API" "$B2" elsewhere.txt 'pushed from elsewhere'
  agent_is idle
  local head pushed
  head=$(head_of "$W2") pushed=$(on_origin "$API" "$B2")
  ANSWERS=()
  above_answer ABC-102
  merge_answers ABC-101
  linear_next "${ANSWERS[@]}"
  merges_pass
  [ "$(on_origin "$API" "$B2")" = "$pushed" ] || fail "pushed over the commit pushed from elsewhere: $MERGES_OUT"
  [ "$(head_of "$W2")" = "$head" ] || fail "left the worktree on another commit: $MERGES_OUT"
  [ -z "$(git -C "$W2" status --porcelain)" ] || fail "left the worktree changed"
  [ -z "$(retargets)" ] || fail "moved the pull request: $(retargets)"
  case $(sends) in
    *"send t1 ocnus-merges: $PR2 could not be moved into its default branch"*"GitHub refused the push of api's $B2"* | \
      *"send t1 ocnus-merges: $PR2 could not be moved into its default branch"*"$B2 on GitHub has a commit that the worktree"*) ;;
    *) fail "did not wake the agent, saying the branch moved on GitHub: $(sends) $MERGES_OUT" ;;
  esac
}

# The push of a rebased branch is with lease, against the commit this
# machine last saw on GitHub: when the branch has moved there since, GitHub
# refuses it, the commit pushed from elsewhere stays, and the branch is put
# back where it was. `task restack` stops, saying so.
case_stack_pushes_with_lease() {
  stacked_demo
  local out head pushed
  commit_in "$W2" two.txt
  git -C "$W2" push -q -u origin "$B2"
  commit_in "$W1" fix.txt
  git -C "$W1" push -q origin "$B1"
  commit_on_origin "$API" "$B2" elsewhere.txt 'pushed from elsewhere'
  head=$(head_of "$W2") pushed=$(on_origin "$API" "$B2")
  out=$("$E" task restack demo ABC-102 2>&1) && fail "task restack exited zero when GitHub refused the push: $out"
  case $out in
    *"GitHub refused the push of api's $B2, since it has moved there since this machine last saw it at $(printf '%s' "$head" | cut -c1-12)"*) ;;
    *) fail "did not say GitHub refused the push: $out" ;;
  esac
  [ "$(on_origin "$API" "$B2")" = "$pushed" ] || fail "pushed over the commit pushed from elsewhere"
  [ "$(head_of "$W2")" = "$head" ] || fail "did not put the branch back where it was"
  [ -z "$(git -C "$W2" status --porcelain)" ] || fail "left the worktree changed"
  [ "$("$E" task stack demo ABC-102 --json | jq -r '.repos[0].commit')" != "$(head_of "$W1")" ] ||
    fail "recorded the branch on the slice below's newest commit, though it was put back"
}

# --- a change below ---------------------------------------------------------

# The agents of ABC-102 and ABC-103 in their tasks' tabs, in t1 and t2, with
# the statuses $1 and $2 as hc_term takes them.
agents_are() {
  core_terminals abc-102-second-slice:t1 abc-103-third-slice:t2
  hc_term t1 "$1"
  hc_term t2 "$2"
}

# ABC-102, stacked on ABC-101, with a commit of its own, past its review
# step, its branch pushed and its pull request open into ABC-101's branch,
# waiting on its merge as ABC-101's does, and its agent in its task's tab,
# its turn over. Linear has the answer to the stack pass's question about
# ABC-102, which blocks nothing.
two_waiting_demo() {
  stacked_demo
  commit_in "$W2" two.txt
  git -C "$W2" push -q -u origin "$B2"
  reviewed ABC-102
  pr_waits ABC-102 "$PR2"
  gh_now "$(pr_of "$B1" "$PR1" OPEN)" "$(pr_of "$B2" "$PR2" OPEN "$B1")"
  agent_is idle
  ANSWERS=()
  above_answer ABC-102
  linear_next "${ANSWERS[@]}"
}

# Three slices, each stacked on the one before it: ABC-102 as
# two_waiting_demo has it, and ABC-103 on it, with a commit of its own, in its
# build step, its branch not pushed yet. The agents of ABC-102 and ABC-103
# are in their tasks' tabs, their turns over.
three_slices_demo() {
  stacked_demo
  commit_in "$W2" two.txt
  git -C "$W2" push -q -u origin "$B2"
  ANSWERS=()
  above_answer ABC-102 "[$(waiting_card ABC-103 Todo "$(slice_below ABC-102)" both ABC-100)]"
  start_answers ABC-103 'Third slice' "$(slice_below ABC-102)"
  linear_next "${ANSWERS[@]}"
  reviewed ABC-102
  pr_waits ABC-102 "$PR2"
  gh_now "$(pr_of "$B1" "$PR1" OPEN)" "$(pr_of "$B2" "$PR2" OPEN "$B1")"
  merges_pass
  [ "$(head_of "$W3" 2>&1)" = "$(head_of "$W2")" ] || fail "the third slice did not start on the second: $MERGES_OUT"
  commit_in "$W3" three.txt
  hand ABC-103 'step: refresh' 'status: done' 'next: build' 'summary: The Plan needs no change.'
  agents_are idle done
  linear_next
}

# A change pushed to a slice's branch after the slices above it started,
# as one the human asked for in its tab, reaches every slice above it at the
# watch's next pass, whatever step each is in, with no one running anything:
# each is rebased onto the newest commit of the slice below it, the slice
# below first, so that each holds its own commits alone on top of it, and a
# branch GitHub has is pushed, with lease. No agent is sent anything, since
# nothing conflicts, no pull request is moved, and the pass after it finds
# nothing more to move.
case_stack_moves_a_change_below_into_every_slice_above() {
  three_slices_demo
  local fix w heads
  commit_in "$W1" fix.txt
  git -C "$W1" push -q origin "$B1"
  fix=$(head_of "$W1")
  merges_pass
  git -C "$W2" merge-base --is-ancestor "$fix" HEAD || fail "the second slice does not hold the change below: $MERGES_OUT"
  [ "$(own_commits "$W2" "$B1")" = 'change two.txt' ] ||
    fail "the second slice holds other commits than its own on the first: $(own_commits "$W2" "$B1")"
  [ "$(on_origin "$API" "$B2")" = "$(head_of "$W2")" ] || fail "did not push the second slice's rebased branch: $MERGES_OUT"
  git -C "$W3" merge-base --is-ancestor "$(head_of "$W2")" HEAD ||
    fail "the third slice is not on the second slice's rebased branch: $MERGES_OUT"
  [ "$(own_commits "$W3" "$B2")" = 'change three.txt' ] ||
    fail "the third slice holds other commits than its own on the second: $(own_commits "$W3" "$B2")"
  [ -z "$(on_origin "$API" "$B3")" ] || fail "pushed the third slice's branch, which GitHub did not have"
  for w in "$W2" "$W3"; do
    [ -z "$(git -C "$w" status --porcelain)" ] || fail "left $w changed: $(git -C "$w" status --porcelain)"
  done
  case $MERGES_OUT in
    *"ABC-102 in 'demo': ABC-101's branch has moved, so api: on $B1 at $(printf '%s' "$fix" | cut -c1-12), rebased and pushed"*) ;;
    *) fail "the watch did not say it moved the second slice: $MERGES_OUT" ;;
  esac
  case $MERGES_OUT in
    *"ABC-103 in 'demo': ABC-102's branch has moved, so api: on $B2 at $(head_of "$W2" | cut -c1-12), rebased"*) ;;
    *) fail "the watch did not say it moved the third slice: $MERGES_OUT" ;;
  esac
  [ "$("$E" task stack demo ABC-102 --json | jq -r '.repos[0].commit')" = "$fix" ] ||
    fail "task stack does not name the commit the second slice sits on now"
  [ "$("$E" task stack demo ABC-103 --json | jq -r '.repos[0].commit')" = "$(head_of "$W2")" ] ||
    fail "task stack does not name the commit the third slice sits on now"
  [ -z "$(sends)" ] || fail "sent an agent something for a change below with no conflict: $(sends)"
  [ -z "$(retargets)" ] || fail "moved a pull request: $(retargets)"
  [ "$(merged_rows ABC-101)" = 0 ] && [ "$(merged_rows ABC-102)" = 0 ] || fail "recorded a merge: $MERGES_OUT"
  heads="$(head_of "$W2") $(head_of "$W3") $(on_origin "$API" "$B2")"
  merges_pass
  [ "$(head_of "$W2") $(head_of "$W3") $(on_origin "$API" "$B2")" = "$heads" ] || fail "the pass after it moved a slice again: $MERGES_OUT"
}

# While a slice's agent is at work in its worktree, a change below leaves
# the worktree as it is, its HEAD and its files, saying why, as does the
# slice above it; the agent takes the change in its own turn, with `task
# restack`, which the sdlc skills begin with for a stacked task.
case_stack_leaves_a_change_below_to_a_working_agent() {
  three_slices_demo
  agents_are working idle
  local head2 head3 files pushed fix out
  printf 'not yet\n' > "$W2/scratch.txt"
  head2=$(head_of "$W2") head3=$(head_of "$W3") files=$(ls -a "$W2") pushed=$(on_origin "$API" "$B2")
  commit_on_origin "$API" "$B1" fix.txt 'from a suggestion on GitHub'
  fix=$(on_origin "$API" "$B1")
  merges_pass
  [ "$(head_of "$W2")" = "$head2" ] || fail "changed the worktree's HEAD while its agent works: $MERGES_OUT"
  [ "$(ls -a "$W2")" = "$files" ] || fail "changed the worktree's files while its agent works"
  [ "$(cat "$W2/scratch.txt")" = 'not yet' ] || fail "changed a file the agent was writing"
  [ "$(on_origin "$API" "$B2")" = "$pushed" ] || fail "pushed the branch while its agent works"
  [ "$(head_of "$W3")" = "$head3" ] || fail "moved the slice above one that did not move: $MERGES_OUT"
  case $MERGES_OUT in
    *"ABC-102 in 'demo': ABC-101's branch has moved, but its agent is at work"*) ;;
    *) fail "the watch did not say it leaves the change to the agent at work: $MERGES_OUT" ;;
  esac
  [ -z "$(sends)" ] || fail "sent the agent at work something: $(sends)"
  rm -f "$W2/scratch.txt"
  out=$("$E" task restack demo ABC-102 2>&1) || fail "task restack exited non-zero: $out"
  git -C "$W2" merge-base --is-ancestor "$fix" HEAD || fail "task restack did not take the change below: $out"
  [ "$(own_commits "$W2" "$fix")" = 'change two.txt' ] ||
    fail "after task restack, the slice holds other commits than its own: $(own_commits "$W2" "$fix")"
  [ "$(on_origin "$API" "$B2")" = "$(head_of "$W2")" ] || fail "task restack did not push the branch with lease: $out"
}

# What GitHub answers about api's PR2, open on B2 into the branch $3, B1
# when left out, with the checks $1 on its head commit $2, beside PR1, open
# on B1, when the branch is B1, or merged when it is main:
#   running  shard 1 still runs
#   passed   shard 1 passed
#   failed   shard 1 failed
#   pr2_checks <running|passed|failed> <head commit> [<base>]
pr2_checks() {
  local state=PENDING check below
  case $1 in
    running) check=$(check_run 'shard 1' IN_PROGRESS - 300 11 api) ;;
    passed) state=SUCCESS check=$(check_run 'shard 1' COMPLETED SUCCESS 300 11 api) ;;
    *) state=FAILURE check=$(check_run 'shard 1' COMPLETED FAILURE 300 11 api) ;;
  esac
  below=$(pr_of "$B1" "$PR1" OPEN)
  [ "${3:-$B1}" = "$B1" ] || below=$(pr_of "$B1" "$PR1" MERGED)
  gh_now "$below" "$(pr_on "$B2" "$(pr_base "${3:-$B1}" "$(pr_with_checks "$(pr_answer OPEN "$PR2" 600 '' "$state")" "$2" "$check")")")"
}
# ABC-102's latest hand-off, as its step and its status.
latest_102() { store_q "select step || ' ' || status from handoffs where card = 'ABC-102' order by id desc limit 1"; }

# A slice whose pr step waits on its checks, on the branch of a slice below
# whose pull request is still open, is the stack pass's, as any slice there
# is, yet the watch asks the human to merge it once every check on its pull
# request has passed, and not while one runs, as for a card on its default
# branch, and a check that failed wakes its agent. A change pushed below,
# which the pass's follow brings into the slice at the end of the pass, holds
# the question until a pass sees the checks of the slice's new head. Before
# LAB-553's fix the stack pass's return left it waiting for ever.
case_stack_asks_for_the_merge_of_a_slice_once_its_checks_pass() {
  two_waiting_demo
  hand ABC-102 'step: pr' 'status: checking' 'summary: Opened the pull request into the slice below.'
  local head how
  head=$(on_origin "$API" "$B2")
  for how in running failed; do
    pr2_checks "$how" "$head"
    rm -f "$TMP/hc-calls.log"
    ANSWERS=()
    above_answer ABC-102
    linear_next "${ANSWERS[@]}"
    merges_pass
    [ "$(latest_102)" = 'pr checking' ] || fail "asked for the merge while a check $how: $(latest_102) $MERGES_OUT"
  done
  case $(sends) in *"has a check that failed on its commit"*) ;;
    *) fail "did not wake the agent for the check that failed: $(sends) $MERGES_OUT" ;; esac
  # A change pushed below, not yet in the slice: the pass moves the slice,
  # and asks nothing on its old head's checks.
  commit_on_origin "$API" "$B1" fix.txt 'from a suggestion on GitHub'
  pr2_checks passed "$head"
  rm -f "$TMP/hc-calls.log"
  ANSWERS=()
  above_answer ABC-102
  linear_next "${ANSWERS[@]}"
  merges_pass
  [ "$(latest_102)" = 'pr checking' ] || fail "asked for the merge on the checks of the head a change below replaced: $(latest_102) $MERGES_OUT"
  head=$(on_origin "$API" "$B2")
  git -C "$W2" merge-base --is-ancestor "$(on_origin "$API" "$B1")" "$head" || fail "the pass did not bring the change below in: $MERGES_OUT"
  pr2_checks passed "$head"
  ANSWERS=()
  above_answer ABC-102
  linear_next "${ANSWERS[@]}"
  merges_pass
  [ "$(latest_102)" = 'pr needs-human' ] || fail "did not ask for the merge of the slice once its checks passed: $(latest_102) $MERGES_OUT"
  [ "$(store_q "select question from handoffs where card = 'ABC-102' and status = 'needs-human' order by id desc limit 1")" = \
    "Merge $PR2. ocnus's watch sees the merge on GitHub and records it; tell me here if you want a change instead." ] ||
    fail "the question is not sdlc-pr's: $(store_q "select question from handoffs where card = 'ABC-102' order by id desc limit 1")"
  [ -z "$(sends)" ] || fail "woke the agent to ask for the merge: $(sends)"
  [ -z "$(retargets)" ] || fail "moved a pull request: $(retargets)"
}

# A slice waiting on its checks at the top of a stack of three, every check
# on its pull request passed, is not asked about in a pass whose follow
# carries a change pushed to the bottom slice's branch up the stack, though
# its own base had not moved when its turn came: the question is held till
# the follow is done, and dropped once its branch has moved. It is asked once
# every check on its new head has passed. Nor is it asked in a pass whose
# follow moves the slice below onto a change that conflicts with its work,
# which leaves it on its old head and wakes its agent.
case_stack_asks_for_the_merge_of_a_slice_only_once_the_follow_leaves_it() {
  three_slices_demo
  local head passed
  passed=$(check_run 'shard 1' COMPLETED SUCCESS 300 11 api)
  git -C "$W3" push -q -u origin "$B3"
  reviewed ABC-103
  hand ABC-103 'step: pr' 'status: checking' 'summary: Opened the pull request into the slice below.'
  agents_are idle idle
  head=$(on_origin "$API" "$B3")
  gh_now "$(pr_of "$B1" "$PR1" OPEN)" "$(pr_of "$B2" "$PR2" OPEN "$B1")" \
    "$(pr_on "$B3" "$(pr_base "$B2" "$(pr_with_checks "$(pr_answer OPEN "$PR3" 600 '' SUCCESS)" "$head" "$passed")")")"
  commit_in "$W1" fix.txt
  git -C "$W1" push -q origin "$B1"
  merges_pass
  [ "$(on_origin "$API" "$B3")" != "$head" ] || fail "the follow did not carry the change below up to ABC-103: $MERGES_OUT"
  [ "$(store_q "select step || ' ' || status from handoffs where card = 'ABC-103' order by id desc limit 1")" = 'pr checking' ] ||
    fail "asked for the merge on the checks of the head the follow replaced: $MERGES_OUT"
  case $MERGES_OUT in *"ABC-103 in 'demo': a branch of its pull requests, or one it sits on, moved in this pass"*) ;;
    *) fail "did not say why it held the question: $MERGES_OUT" ;; esac
  [ ! -e "$HOME/.config/ocnus/merges/demo/ABC-103.held" ] || fail "left the held question behind"
  head=$(on_origin "$API" "$B3")
  gh_now "$(pr_of "$B1" "$PR1" OPEN)" "$(pr_of "$B2" "$PR2" OPEN "$B1")" \
    "$(pr_on "$B3" "$(pr_base "$B2" "$(pr_with_checks "$(pr_answer OPEN "$PR3" 600 '' SUCCESS)" "$head" "$passed")")")"
  merges_pass
  [ "$(store_q "select step || ' ' || status from handoffs where card = 'ABC-103' order by id desc limit 1")" = 'pr needs-human' ] ||
    fail "did not ask for the merge once the checks on the new head passed: $MERGES_OUT"
  # Waiting on its checks again, every one passed, a change pushed below that
  # conflicts with its work: the follow moves ABC-102 but not ABC-103, and
  # wakes its agent, and the human is not asked on ABC-103's old head.
  hand ABC-103 'step: pr' 'status: answered' 'answer: a change you want made'
  hand ABC-103 'step: pr' 'status: checking' 'summary: Pushed the change.'
  agents_are idle idle
  commit_on_origin "$API" "$B1" three.txt 'not what the slice above wrote'
  rm -f "$TMP/hc-calls.log"
  merges_pass
  [ "$(on_origin "$API" "$B3")" = "$head" ] || fail "moved ABC-103's branch over a conflict: $MERGES_OUT"
  case $(sends) in *"conflicts with ABC-103's work"*) ;;
    *) fail "did not wake ABC-103's agent for the change below that conflicts: $(sends) $MERGES_OUT" ;; esac
  [ "$(store_q "select step || ' ' || status from handoffs where card = 'ABC-103' order by id desc limit 1")" = 'pr checking' ] ||
    fail "asked for the merge on the head whose base the same pass moved: $MERGES_OUT"
}

# A slice waiting on its checks that the stack pass moves into the default
# branch, once the slice below has merged, rebased and pushed, is not asked
# about in that pass, on the checks of the head it replaced, but in a later
# one, once every check on its new head has passed.
case_stack_asks_for_the_merge_of_a_moved_slice_on_its_new_head() {
  below_merges_demo
  hand ABC-102 'step: pr' 'status: checking' 'summary: Opened the pull request into the slice below.'
  agent_is idle
  gh_now "$(pr_of "$B1" "$PR1" MERGED)" "$(pr_on "$B2" "$(pr_base "$B1" "$(pr_with_checks "$(pr_answer OPEN "$PR2" 600 '' SUCCESS)" \
    "$(on_origin "$API" "$B2")" "$(check_run 'shard 1' COMPLETED SUCCESS 300 11 api)")")")"
  ANSWERS=()
  above_answer ABC-102
  merge_answers ABC-101
  linear_next "${ANSWERS[@]}"
  merges_pass
  [ "$(retargets)" = "pr edit $PR2 --base main" ] || fail "did not move the pull request above into main: $MERGES_OUT"
  [ "$(latest_102)" = 'pr checking' ] || fail "asked for the merge on the checks of the head the move replaced: $(latest_102) $MERGES_OUT"
  pr2_checks passed "$(on_origin "$API" "$B2")" main
  linear_next
  merges_pass
  [ "$(latest_102)" = 'pr needs-human' ] || fail "did not ask for the merge once the checks on the new head passed: $(latest_102) $MERGES_OUT"
}

# A change below that conflicts with a slice's work leaves the worktree as
# it was, with no rebase under way, and its branch on GitHub too, and wakes
# its agent once, telling it why and to bring it up to date with `task
# restack`, as the sdlc skills say. The conflict GitHub then shows wakes it
# no more: the watch's check of the pull request sends nothing of its own.
# The passes leave the rebase `task restack` began to the agent, and once it
# is settled, a later change below that conflicts wakes it again.
case_stack_wakes_an_agent_once_for_a_change_below_that_conflicts() {
  two_waiting_demo
  local head pushed want out
  commit_in "$W1" two.txt 'not what the slice above wrote'
  git -C "$W1" push -q origin "$B1"
  gh_now "$(pr_of "$B1" "$PR1" OPEN)" "$(pr_on "$B2" "$(pr_base "$B1" "$(pr_answer OPEN "$PR2" 600 CONFLICTING)")")"
  head=$(head_of "$W2") pushed=$(on_origin "$API" "$B2")
  merges_pass
  [ "$(head_of "$W2")" = "$head" ] || fail "left the worktree on another commit: $MERGES_OUT"
  [ -z "$(git -C "$W2" status --porcelain)" ] || fail "left the worktree changed: $(git -C "$W2" status --porcelain)"
  ! rebasing "$W2" || fail "left a rebase under way"
  [ "$(on_origin "$API" "$B2")" = "$pushed" ] || fail "pushed the branch"
  want="send t1 ocnus-merges: a change pushed to the branch of ABC-101, the slice below ABC-102, conflicts with ABC-102's work: rebasing api's $B2 onto $B1 conflicts in two.txt, so it was left as it was. Bring it up to date with ocnus task restack demo ABC-102, as the sdlc skills say for a change below that conflicts."
  [ "$(sends)" = "$want" ] || fail "did not wake the agent once, telling it why: $(sends)"
  linear_next
  merges_pass
  [ "$(sends)" = "$want" ] || fail "the next pass woke the agent again: $(sends)"
  [ "$(head_of "$W2")" = "$head" ] || fail "the next pass changed the worktree"

  # The agent's restack stops at the conflict, which the passes leave to it.
  out=$("$E" task restack demo ABC-102 2>&1) && fail "task restack exited zero at a conflict: $out"
  rebasing "$W2" || fail "task restack did not leave the rebase under way: $out"
  merges_pass
  rebasing "$W2" || fail "a pass touched the rebase left to settle: $MERGES_OUT"
  [ "$(sends)" = "$want" ] || fail "woke the agent while it settles the conflict: $(sends)"
  printf 'both\n' > "$W2/two.txt"
  git -C "$W2" add two.txt
  GIT_EDITOR=true git -C "$W2" rebase --continue >/dev/null 2>&1 || fail "could not settle the rebase"
  out=$("$E" task restack demo ABC-102 2>&1) || fail "task restack exited non-zero once the rebase was settled: $out"
  [ "$(on_origin "$API" "$B2")" = "$(head_of "$W2")" ] || fail "task restack did not push the settled branch: $out"

  # A later change below that conflicts is a new conflict.
  commit_in "$W1" two.txt 'changed again below'
  git -C "$W1" push -q origin "$B1"
  merges_pass
  [ "$(sends | grep -c '')" = 2 ] || fail "did not wake the agent for a later conflict: $(sends)"
}

# The watch's push of a slice it rebased onto a change below is with lease,
# against the commit this machine last saw of the slice's own branch on
# GitHub: when the branch has moved there since, GitHub refuses it, the
# commit pushed from elsewhere stays, and the worktree is put back as it was.
# That is no conflict with the slice's work, so its agent is sent nothing.
case_stack_moves_a_change_below_only_with_lease() {
  two_waiting_demo
  local head pushed
  commit_on_origin "$API" "$B2" elsewhere.txt 'pushed from elsewhere'
  pushed=$(on_origin "$API" "$B2")
  commit_on_origin "$API" "$B1" fix.txt 'from a suggestion on GitHub'
  head=$(head_of "$W2")
  merges_pass
  [ "$(on_origin "$API" "$B2")" = "$pushed" ] || fail "pushed over the commit pushed from elsewhere: $MERGES_OUT"
  [ "$(head_of "$W2")" = "$head" ] || fail "did not put the branch back where it was: $MERGES_OUT"
  [ -z "$(git -C "$W2" status --porcelain)" ] || fail "left the worktree changed"
  ! rebasing "$W2" || fail "left a rebase under way"
  case $MERGES_OUT in
    *"ABC-102 in 'demo': ABC-101's branch has moved, but GitHub refused the push of api's $B2, since it has moved there since this machine last saw it"*) ;;
    *) fail "the watch did not say GitHub refused its push: $MERGES_OUT" ;;
  esac
  [ -z "$(sends)" ] || fail "woke the agent for a branch that moved on GitHub, which is no conflict: $(sends)"
  linear_next
  merges_pass
  [ "$(on_origin "$API" "$B2")" = "$pushed" ] || fail "the next pass pushed over the commit pushed from elsewhere: $MERGES_OUT"
  [ "$(head_of "$W2")" = "$head" ] || fail "the next pass changed the worktree: $MERGES_OUT"
}

# The watch runs while a stack is open, though no card waits on its merge,
# as while the slice below makes a change asked for in its tab: a wake
# starts it, and a pass sleeps a minute and runs again rather than ending.
# Once the slice below has merged, nothing is open, and with no card
# waiting a wake starts nothing and a pass ends.
case_stack_keeps_the_watch_running_while_a_stack_is_open() {
  stacked_demo
  local out
  hand ABC-101 'step: pr' 'status: answered' 'answer: a change to the first slice'
  linear_next
  rm -f "$TMP/hc-runs.jsonl"
  out=$("$E" task merges --wake 2>&1) || fail "the wake exited non-zero: $out"
  [ "$(merges_runs | grep -c '')" = 1 ] || fail "the wake did not start the watch for an open stack: $(merges_runs)"
  stub_sleep_ends_at 1
  out=$(HC_TERMINAL_ID=t9 "$E" task merges 2>&1) || fail "the watch exited non-zero: $out"
  [ "$(sleeps)" = 60 ] || fail "the watch ended after its pass, with a stack open: slept '$(sleeps)': $out"
  [ -e "$HOME/.config/ocnus/merges/.alive" ] || fail "the pass left no .alive for status"
  store_q "insert into handoffs (at, space, card, step, status, next, summary)
    values (strftime('%Y-%m-%dT%H:%M:%SZ', 'now'), 'demo', 'ABC-101', 'pr', 'done', 'merged', 'Merged.');" >/dev/null
  rm -f "$TMP/hc-runs.jsonl" "$TMP/sleep-calls.log"
  out=$("$E" task merges --wake 2>&1) || fail "the wake exited non-zero once the slice below merged: $out"
  [ -z "$(merges_runs)" ] || fail "the wake started the watch with no stack open: $(merges_runs)"
  out=$(HC_TERMINAL_ID=t9 "$E" task merges 2>&1) || fail "the watch exited non-zero once the slice below merged: $out"
  [ -z "$(sleeps)" ] || fail "the watch slept with no card waiting and no stack open: $(sleeps)"
}

# --- the slice below, in the log --------------------------------------------

# What demo's list gives each of the three slices as the card it is built
# on, from `task log demo --json`: one line of JSON, the slices in order,
# like {"ABC-101":null,"ABC-102":"ABC-101","ABC-103":"ABC-102"}. A card whose
# JSON has no below is left out.
log_belows() {
  "$E" task log demo --json | jq -cS '[.cards[] | select(has("below")) | {(.card): .below}] | add' 2>&1
}

# `task log <space> --json` gives each card its below: the slice below it, as
# `task stack` names it, for a card stacked on another, and null for a card
# built on none, so that the card list can draw a stacked slice under the
# slice below. It is kept once the slice below has merged and the slice has
# moved onto the default branch, though the slice below is running no more:
# the card list then notes it on the slice's own row.
case_log_names_the_slice_below() {
  three_slices_demo
  local out card
  out=$(log_belows)
  [ "$out" = '{"ABC-101":null,"ABC-102":"ABC-101","ABC-103":"ABC-102"}' ] ||
    fail "task log --json does not give each slice the slice below it, and none to the first: $out"
  for card in ABC-101 ABC-102 ABC-103; do
    [ "$(printf '%s' "$out" | jq -c --arg c "$card" '.[$c]')" = "$("$E" task stack demo "$card" --json | jq -c .below)" ] ||
      fail "task log --json gives $card another slice below than task stack does: $out, and $("$E" task stack demo "$card" --json)"
  done
  # The first merges: the second moves onto main, and is still built on it.
  merge_on_origin "$API" "$B1"
  gh_now "$(pr_of "$B1" "$PR1" MERGED)" "$(pr_of "$B2" "$PR2" OPEN "$B1")"
  ANSWERS=()
  merge_answers ABC-101
  linear_next "${ANSWERS[@]}"
  merges_pass
  [ "$(merged_rows ABC-101)" = 1 ] || fail "did not record the merge below: $MERGES_OUT"
  [ "$("$E" task stack demo ABC-102 --json | jq -r '.repos[0].base')" = main ] || fail "the second slice did not move onto main: $MERGES_OUT"
  out=$("$E" task log demo --json) || fail "task log --json exited non-zero once the slice below merged: $out"
  [ "$(printf '%s' "$out" | jq -c '[.cards[] | select(.card == "ABC-102") | .below, .running]')" = '["ABC-101",true]' ] ||
    fail "once the slice below merged, the running slice above no longer has it as its below: $out"
  [ "$(printf '%s' "$out" | jq -c '[.cards[] | select(.card == "ABC-101") | .below, .running, .state]')" = '[null,false,"merged"]' ] ||
    fail "the merged slice below is not a card built on none that is running no more: $out"
}

# --- a stack on GitHub ------------------------------------------------------

# Where GitHub lets the repo stack pull requests, a stacked slice's pull
# request goes into a stack on GitHub with the one below it, at the first
# pass that sees it open, with the version of GitHub's REST API that has
# stacks: a new stack of the two, when the one below goes into the default
# branch, or on top of the stack of the one below, when that is in one.
# `task stack` says so of each, and of the slice at the bottom, which sits on
# the default branch, with no slice below. A pull request linked is asked
# about no more.
case_stack_links_the_pull_requests_into_a_stack_on_github() {
  gh_stacks_on api
  three_slices_demo
  [ "$(gh_stacks api)" = '1 7 8' ] || fail "did not put the second slice's pull request in a stack with the first's: '$(gh_stacks api)' $(gh_rest)"
  case $(gh_rest) in
    *'POST repos/acme/api/stacks {"pull_requests":[7,8]}'*) ;;
    *) fail "did not ask GitHub for a stack of 7 and 8: $(gh_rest)" ;;
  esac
  case $MERGES_OUT in
    *"ABC-102 in 'demo': $PR2 is in a stack on GitHub now, on $PR1"*) ;;
    *) fail "the pass did not say it put the pull request in a stack: $MERGES_OUT" ;;
  esac
  [ "$("$E" task stack demo ABC-102 --json | jq -c '.repos[0].stack')" = 1 ] ||
    fail "task stack does not say the second slice is in stack 1: $("$E" task stack demo ABC-102 --json)"
  [ "$("$E" task stack demo ABC-101 --json | jq -c '{below, base: .repos[0].base, stack: .repos[0].stack}')" = '{"below":null,"base":"main","stack":1}' ] ||
    fail "task stack does not say the first slice is at the bottom of stack 1, on main: $("$E" task stack demo ABC-101 --json)"
  case $("$E" task stack demo ABC-101) in
    "ABC-101's pull request is at the bottom of a stack on GitHub"*$'\n'"  api        main at "*", in a stack on GitHub") ;;
    *) fail "task stack does not say the first slice is at the bottom of a stack on GitHub: $("$E" task stack demo ABC-101)" ;;
  esac
  # The slice at the bottom has a row in the stacks table that names no slice
  # below, so the log gives it none, as it does a card with no row.
  [ "$(log_belows)" = '{"ABC-101":null,"ABC-102":"ABC-101","ABC-103":"ABC-102"}' ] ||
    fail "task log --json does not give the slice at the bottom of a stack on GitHub a null below: $(log_belows)"
  # The third slice's pull request opens: it goes on top of the stack.
  git -C "$W3" push -q -u origin "$B3"
  linear_next "$(blocks_answer ABC-103 'In Progress')"
  reviewed ABC-103
  pr_waits ABC-103 "$PR3"
  gh_now "$(pr_of "$B1" "$PR1" OPEN)" "$(pr_of "$B2" "$PR2" OPEN "$B1")" "$(pr_of "$B3" "$PR3" OPEN "$B2")"
  rm -f "$TMP/gh-calls.log"
  merges_pass
  [ "$(gh_stacks api)" = '1 7 8 9' ] || fail "did not put the third slice's pull request on top of the stack: '$(gh_stacks api)' $MERGES_OUT"
  [ "$(gh_rest | grep '^POST')" = 'POST repos/acme/api/stacks/1/add {"pull_requests":[9]}' ] ||
    fail "did not add the third slice's pull request alone to stack 1: $(gh_rest)"
  case $("$E" task stack demo ABC-103) in
    "ABC-103 is stacked on ABC-102."*$'\n'"  api        $B2 at "*", ABC-102's branch, in a stack on GitHub") ;;
    *) fail "task stack does not say the third slice is in a stack on GitHub: $("$E" task stack demo ABC-103)" ;;
  esac
  # The next pass asks GitHub nothing of the stack.
  rm -f "$TMP/gh-calls.log"
  linear_next
  merges_pass
  [ -z "$(gh_rest)" ] || fail "asked GitHub about the stack again: $(gh_rest)"
}

# A stack on GitHub is one line of pull requests, each into the branch of
# the one below it, so two slices on one slice below cannot both be in its
# stack: ABC-102 and ABC-103 each need ABC-101 alone. ABC-102's pull request
# opens first and goes in a stack with ABC-101's. ABC-103's opens next, and
# GitHub refuses it a place on top of ABC-102's: the pass says it goes into
# ABC-101's branch as it is, notes why under merges/, and asks GitHub about
# it no more.
case_stack_puts_one_slice_on_a_slice_below_in_its_stack_on_github() {
  gh_stacks_on api
  fork_demo
  commit_in "$W2" two.txt
  git -C "$W2" push -q -u origin "$B2"
  reviewed ABC-102
  pr_waits ABC-102 "$PR2"
  gh_now "$(pr_of "$B1" "$PR1" OPEN)" "$(pr_of "$B2" "$PR2" OPEN "$B1")"
  linear_next "$(blocks_answer ABC-102 'In Progress')"
  merges_pass
  [ "$(gh_stacks api)" = '1 7 8' ] || fail "did not put ABC-102's pull request in a stack with ABC-101's: '$(gh_stacks api)' $MERGES_OUT"
  commit_in "$W3" three.txt
  git -C "$W3" push -q -u origin "$B3"
  reviewed ABC-103
  pr_waits ABC-103 "$PR3"
  gh_now "$(pr_of "$B1" "$PR1" OPEN)" "$(pr_of "$B2" "$PR2" OPEN "$B1")" "$(pr_of "$B3" "$PR3" OPEN "$B1")"
  linear_next "$(blocks_answer ABC-103 'In Progress')"
  rm -f "$TMP/gh-calls.log"
  merges_pass
  [ "$(gh_stacks api)" = '1 7 8' ] || fail "put ABC-103's pull request in the stack too: '$(gh_stacks api)' $(gh_rest)"
  case $MERGES_OUT in
    *"ABC-103 in 'demo': $PR3 was not put in a stack on GitHub: GitHub would not stack it on $PR1: "*"It goes into $B1 as it is."*) ;;
    *) fail "the pass did not say why ABC-103's pull request is in no stack: $MERGES_OUT" ;;
  esac
  grep -q '^api GitHub would not stack it on ' "$HOME/.config/ocnus/merges/demo/ABC-103.unstacked" 2>/dev/null ||
    fail "did not note under merges/ why ABC-103's pull request is in no stack: $(cat "$HOME/.config/ocnus/merges/demo/ABC-103.unstacked" 2>&1)"
  rm -f "$TMP/gh-calls.log"
  linear_next
  merges_pass
  [ -z "$(gh_rest)" ] || fail "asked GitHub about a stack for ABC-103 again: $(gh_rest)"
}

# Where GitHub does not let the repo stack pull requests, as where stacks
# are not turned on for it, it refuses the stack: the pass says so, notes
# why under merges/, and asks it no more, and the pull request goes into the
# slice below's branch as it is. Once the one below merges, ocnus's watch
# moves it into the default branch itself, as with no stack on GitHub.
case_stack_leaves_a_plain_pull_request_where_github_refuses_a_stack() {
  two_waiting_demo
  merges_pass
  case $(gh_rest) in
    *'POST repos/acme/api/stacks {"pull_requests":[7,8]}'*) ;;
    *) fail "did not ask GitHub for a stack: $(gh_rest)" ;;
  esac
  case $MERGES_OUT in
    *"ABC-102 in 'demo': $PR2 was not put in a stack on GitHub: GitHub would not stack it on $PR1: Stacked pull requests are not enabled for this repository. It goes into $B1 as it is."*) ;;
    *) fail "the pass did not say GitHub refused the stack: $MERGES_OUT" ;;
  esac
  grep -q '^api GitHub would not stack it on ' "$HOME/.config/ocnus/merges/demo/ABC-102.unstacked" 2>/dev/null ||
    fail "did not note under merges/ that GitHub refused it: $(cat "$HOME/.config/ocnus/merges/demo/ABC-102.unstacked" 2>&1)"
  [ "$("$E" task stack demo ABC-102 --json | jq -c '.repos[0] | has("stack")')" = false ] ||
    fail "task stack says the pull request is in a stack: $("$E" task stack demo ABC-102 --json)"
  [ "$("$E" task stack demo ABC-101 --json)" = '{"space":"demo","card":"ABC-101","below":null,"repos":[]}' ] ||
    fail "task stack says the slice below is in a stack: $("$E" task stack demo ABC-101 --json)"
  rm -f "$TMP/gh-calls.log"
  linear_next
  merges_pass
  [ -z "$(gh_rest)" ] || fail "asked GitHub for a stack again: $(gh_rest)"
  merge_on_origin "$API" "$B1"
  gh_now "$(pr_of "$B1" "$PR1" MERGED)" "$(pr_of "$B2" "$PR2" OPEN "$B1")"
  ANSWERS=()
  merge_answers ABC-101
  linear_next "${ANSWERS[@]}"
  merges_pass
  [ "$(retargets)" = "pr edit $PR2 --base main" ] || fail "did not move the pull request into main itself: $MERGES_OUT"
  [ "$(on_origin "$API" "$B2")" = "$(head_of "$W2")" ] || fail "did not push the rebased branch: $MERGES_OUT"
}

# A pull request already in a stack on GitHub with the one below it, as one
# put there with GitHub's own tools, is recorded as it is: the pass asks
# GitHub to make no stack, and `task stack` says so of both slices.
case_stack_records_a_stack_made_on_github() {
  two_waiting_demo
  gh_stack_made api main 7 8
  merges_pass
  [ -z "$(gh_rest | grep '^POST' || true)" ] || fail "asked GitHub for a stack that was made already: $(gh_rest)"
  case $MERGES_OUT in
    *"ABC-102 in 'demo': $PR2 is in a stack on GitHub"*) ;;
    *) fail "the pass did not say the pull request is in a stack on GitHub: $MERGES_OUT" ;;
  esac
  [ "$("$E" task stack demo ABC-102 --json | jq -c '.repos[0].stack')" = 1 ] ||
    fail "task stack does not say the second slice is in stack 1: $("$E" task stack demo ABC-102 --json)"
  [ "$("$E" task stack demo ABC-101 --json | jq -c '{below, base: .repos[0].base, stack: .repos[0].stack}')" = '{"below":null,"base":"main","stack":1}' ] ||
    fail "task stack does not say the first slice is at the bottom of stack 1, on main: $("$E" task stack demo ABC-101 --json)"
}

# ABC-102 and ABC-101 as two_waiting_demo has them, with stacks on for api on
# GitHub, and a pass of the watch that puts their pull requests in a stack
# there.
github_stack_demo() {
  gh_stacks_on api
  two_waiting_demo
  merges_pass
  [ "$(gh_stacks api)" = '1 7 8' ] || fail "the pull requests are not in a stack on GitHub: '$(gh_stacks api)' $MERGES_OUT"
}

# Once the pull request below merges, GitHub rebases the branch of the one
# above onto the default branch, pushing it with force, and moves its pull
# request there itself. ocnus's watch records the merge below, then takes
# the branch as GitHub pushed it into the worktree above, and records it on
# the default branch, with no rebase, push or move of its own. The pass
# after it leaves it as it is.
case_stack_takes_what_github_pushed_once_the_one_below_merges() {
  github_stack_demo
  local below pushed
  below=$(head_of "$W1")
  merge_on_origin "$API" "$B1"
  gh_rebases "$API" "$B2" main "$below" || fail "could not rebase the branch above as GitHub does"
  pushed=$(on_origin "$API" "$B2")
  gh_now "$(pr_of "$B1" "$PR1" MERGED)" "$(pr_of "$B2" "$PR2" OPEN main)"
  rm -f "$TMP/gh-calls.log"
  ANSWERS=()
  merge_answers ABC-101
  linear_next "${ANSWERS[@]}"
  merges_pass
  [ "$(merged_rows ABC-101)" = 1 ] || fail "did not record the merge below: $MERGES_OUT"
  [ -z "$(retargets)" ] || fail "moved a pull request that GitHub moves: $(retargets)"
  [ "$(head_of "$W2")" = "$pushed" ] || fail "the worktree above is not on what GitHub pushed: $MERGES_OUT"
  [ "$(on_origin "$API" "$B2")" = "$pushed" ] || fail "pushed the branch above over GitHub's: $MERGES_OUT"
  [ -z "$(git -C "$W2" status --porcelain)" ] || fail "left the worktree changed: $(git -C "$W2" status --porcelain)"
  [ "$("$E" task stack demo ABC-102 --json | jq -r '.repos[0].base')" = main ] || fail "task stack does not say api is on main"
  case $MERGES_OUT in
    *"ABC-102 in 'demo': ABC-101 has merged, so api: on main at "*", where GitHub moved its pull request in its stack, taken as GitHub rebased it"*) ;;
    *) fail "the watch did not say it took what GitHub pushed: $MERGES_OUT" ;;
  esac
  [ -z "$(sends)" ] || fail "woke the agent: $(sends)"
  rm -f "$TMP/gh-calls.log"
  linear_next
  merges_pass
  [ "$(head_of "$W2")" = "$pushed" ] || fail "the next pass changed the worktree: $MERGES_OUT"
  [ -z "$(gh_calls | grep -v '^graphql ')" ] || fail "the next pass asked GitHub more than the pass's one call: $(gh_calls)"
}

# Till GitHub has rebased the branch above and moved its pull request, the
# watch waits for it, and moves nothing itself.
case_stack_waits_for_github_to_move_the_one_above() {
  github_stack_demo
  local head before
  head=$(head_of "$W2") before=$(on_origin "$API" "$B2")
  merge_on_origin "$API" "$B1"
  gh_now "$(pr_of "$B1" "$PR1" MERGED)" "$(pr_of "$B2" "$PR2" OPEN "$B1")"
  ANSWERS=()
  merge_answers ABC-101
  linear_next "${ANSWERS[@]}"
  merges_pass
  [ "$(merged_rows ABC-101)" = 1 ] || fail "did not record the merge below: $MERGES_OUT"
  [ "$(head_of "$W2")" = "$head" ] || fail "changed the worktree above before GitHub moved it: $MERGES_OUT"
  [ "$(on_origin "$API" "$B2")" = "$before" ] || fail "pushed the branch above: $MERGES_OUT"
  [ -z "$(retargets)" ] || fail "moved the pull request above: $(retargets)"
  [ "$("$E" task stack demo ABC-102 --json | jq -r '.repos[0].base')" = "$B1" ] || fail "recorded the branch above on main"
  case $MERGES_OUT in
    *"ABC-102 in 'demo': ABC-101 has merged, and api's pull request is in a stack on GitHub, which moves it into the default branch, rebased there, as it has not yet"*) ;;
    *) fail "the watch did not say it waits for GitHub: $MERGES_OUT" ;;
  esac
}

# Once the slice above's pull request merges too, its task is finished,
# though GitHub rebased its branch while its agent worked, so that the pass
# could not take it before: the worktree is moved to the head GitHub merged,
# which it holds nothing beyond, and then removed.
case_stack_finishes_a_slice_github_rebased() {
  github_stack_demo
  local below
  below=$(head_of "$W1")
  merge_on_origin "$API" "$B1"
  gh_rebases "$API" "$B2" main "$below" || fail "could not rebase the branch above as GitHub does"
  gh_now "$(pr_of "$B1" "$PR1" MERGED)" "$(pr_of "$B2" "$PR2" OPEN main)"
  agent_is working
  ANSWERS=()
  merge_answers ABC-101
  linear_next "${ANSWERS[@]}"
  merges_pass
  [ "$(merged_rows ABC-101)" = 1 ] || fail "did not record the merge below: $MERGES_OUT"
  git -C "$W2" merge-base --is-ancestor "$(on_origin "$API" "$B2")" HEAD && fail "took GitHub's branch while its agent works"
  merge_on_origin "$API" "$B2"
  gh_now "$(pr_of "$B2" "$PR2" MERGED)"
  core_terminals
  ANSWERS=()
  merge_answers ABC-102
  linear_next "${ANSWERS[@]}"
  merges_pass
  [ "$(merged_rows ABC-102)" = 1 ] || fail "did not record the merge above: $MERGES_OUT"
  [ ! -e "$T/abc-102-second-slice" ] || fail "did not finish the task above: $MERGES_OUT $("$E" task log demo ABC-102 2>&1 | tail -n 3)"
  case $MERGES_OUT in
    *"  stack     api's worktree was moved to "*", the head of $PR2 as GitHub merged it"*) ;;
    *) fail "did not say it moved the worktree to what GitHub merged: $MERGES_OUT" ;;
  esac
}

# The three slices, each with its pull request open in a stack on GitHub,
# 7, 8 and 9, the two above the bottom one into the branch below, with the
# commit at its head.
three_in_a_github_stack() {
  gh_stacks_on api
  three_slices_demo
  git -C "$W3" push -q -u origin "$B3"
  linear_next "$(blocks_answer ABC-103 'In Progress')"
  reviewed ABC-103
  pr_waits ABC-103 "$PR3"
  gh_now "$(pr_of "$B1" "$PR1" OPEN)" "$(pr_of "$B2" "$PR2" OPEN "$B1" "$(head_of "$W2")")" \
    "$(pr_of "$B3" "$PR3" OPEN "$B2" "$(head_of "$W3")")"
  merges_pass
  [ "$(gh_stacks api)" = '1 7 8 9' ] || fail "the three are not in a stack on GitHub: '$(gh_stacks api)' $MERGES_OUT"
}

# Merging the top pull request of a stack on GitHub merges each one below it
# too, from the bottom, as GitHub does, each keeping its base: GitHub shows
# the two above the bottom one merged into the branch below. By a merge
# commit, as here, each head reaches the default branch. The watch's next
# pass records each of the three, moves each card to Done, and finishes each
# task.
case_stack_records_each_slice_one_merge_brings_in() {
  three_in_a_github_stack
  local card
  merge_on_origin "$API" "$B1"
  merge_on_origin "$API" "$B2"
  merge_on_origin "$API" "$B3"
  gh_merges_on_github api 9 || fail "GitHub did not merge the top pull request"
  core_terminals
  ANSWERS=()
  merge_answers ABC-101
  merge_answers ABC-102
  merge_answers ABC-103
  linear_next "${ANSWERS[@]}"
  merges_pass
  for card in ABC-101 ABC-102 ABC-103; do
    [ "$(merged_rows "$card")" = 1 ] || fail "did not record $card's merge in the pass: $MERGES_OUT"
  done
  [ "$(changes_sent | grep -c '')" = 3 ] || fail "did not move each of the three to Done: $(changes_sent)"
  [ ! -e "$T/abc-101-first-slice" ] && [ ! -e "$T/abc-102-second-slice" ] && [ ! -e "$T/abc-103-third-slice" ] ||
    fail "did not finish each task: $(ls "$T") $MERGES_OUT"
}

# Answering merge in ocnus for the top slice of a stack on GitHub merges its
# pull request alone, with GitHub's asynchronous merge, which merges each one
# below it in the stack too. By squash, as here, no slice's head reaches the
# default branch, so the watch asks GitHub of each pull request above the
# bottom one, and goes by its word that it merged in a stack on the default
# branch: its next pass records each of the three and moves each to Done,
# and finishes each task, since each slice's commits are in the head GitHub
# keeps for its pull request, as for any merge by squash.
case_stack_records_each_slice_a_merge_in_ocnus_brings_in() {
  three_in_a_github_stack
  local card out q head
  gh_method api SQUASH
  head=$(head_of "$W3")
  git -C "$API" push -q origin "$(head_of "$W1"):refs/pull/7/head" "$(head_of "$W2"):refs/pull/8/head" \
    "$head:refs/pull/9/head" || fail "could not give origin the pull requests' refs"
  q=$(store_q "select id from handoffs where space = 'demo' and card = 'ABC-103' order by id desc limit 1")
  rm -f "$TMP/gh-calls.log"
  out=$("$E" task answer demo ABC-103 "$q" merge 2>&1) || fail "answering the top slice's merge exited non-zero: $out"
  case $out in
    *"merged   $PR3 by squash, with each open pull request below it in its stack on GitHub"*) ;;
    *) fail "did not say it merged the top pull request with those below it: $out" ;;
  esac
  [ "$(gh_rest | grep '^PUT')" = "PUT repos/acme/api/pulls/9/merge-async {\"sha\":\"$head\",\"merge_method\":\"squash\",\"merge_action\":\"default\"}" ] ||
    fail "did not merge the top pull request alone, with the asynchronous merge, by squash at its head: $(gh_rest)"
  [ -z "$(gh_merges)" ] || fail "merged with the mutation too: $(gh_merges)"
  core_terminals
  ANSWERS=()
  merge_answers ABC-101
  merge_answers ABC-102
  merge_answers ABC-103
  linear_next "${ANSWERS[@]}"
  rm -f "$TMP/gh-calls.log"
  merges_pass
  for card in ABC-101 ABC-102 ABC-103; do
    [ "$(merged_rows "$card")" = 1 ] || fail "did not record $card's merge in the pass: $MERGES_OUT"
  done
  [ "$(changes_sent | grep -c '')" = 3 ] || fail "did not move each of the three to Done: $(changes_sent)"
  grep -qx 'GET repos/acme/api/pulls/8' <<<"$(gh_rest)" && grep -qx 'GET repos/acme/api/pulls/9' <<<"$(gh_rest)" ||
    fail "did not ask GitHub whether the pull requests above the bottom one merged in a stack: $(gh_rest)"
  for card in abc-101-first-slice abc-102-second-slice abc-103-third-slice; do
    [ ! -e "$T/$card" ] || fail "did not finish $card's task, merged by squash: $MERGES_OUT"
  done
  case $(store_q "select coalesce(flags, '') from handoffs where next = 'merged'") in
    *'task not finished'*) fail "the merges' flags say a task was left: $(store_q "select flags from handoffs where next = 'merged'")" ;;
  esac
}

# A stack on GitHub merges only while each branch in it sits on the newest
# commit of the one below. Once the default branch moves ahead, the watch
# rebases the bottom slice onto it and pushes its branch with lease, then in
# the same pass rebases the slice above onto that and pushes it, the bottom
# slice first: each holds its own commits alone, and no agent is woken.
case_stack_brings_a_stack_on_github_up_to_date_with_main() {
  github_stack_demo
  local main
  commit_on_origin "$API" main other.txt 'from another card'
  main=$(on_origin "$API" main)
  linear_next
  merges_pass
  git -C "$W1" merge-base --is-ancestor "$main" HEAD || fail "the bottom slice is not on main's newest commit: $MERGES_OUT"
  [ "$(own_commits "$W1" "$main")" = 'change one.txt' ] || fail "the bottom slice holds other commits than its own: $(own_commits "$W1" "$main")"
  [ "$(on_origin "$API" "$B1")" = "$(head_of "$W1")" ] || fail "did not push the bottom slice: $MERGES_OUT"
  git -C "$W2" merge-base --is-ancestor "$(head_of "$W1")" HEAD || fail "the slice above is not on the bottom slice's new branch: $MERGES_OUT"
  [ "$(own_commits "$W2" "$(head_of "$W1")")" = 'change two.txt' ] || fail "the slice above holds other commits than its own"
  [ "$(on_origin "$API" "$B2")" = "$(head_of "$W2")" ] || fail "did not push the slice above: $MERGES_OUT"
  [ -z "$(retargets)" ] || fail "moved a pull request: $(retargets)"
  [ -z "$(sends)" ] || fail "woke an agent: $(sends)"
  case $MERGES_OUT in
    *"ABC-101 in 'demo': its default branch has moved ahead, so api: on main at "*", rebased and pushed"*"ABC-102 in 'demo': ABC-101's branch has moved, so api: on $B1 at "*", rebased and pushed"*) ;;
    *) fail "the watch did not bring the bottom slice up to date first, then the one above: $MERGES_OUT" ;;
  esac
  [ "$("$E" task stack demo ABC-101 --json | jq -r '.repos[0].commit')" = "$main" ] || fail "task stack does not say the bottom slice sits on main's newest commit"
}

# A stack not on GitHub, as where stacks are off for the repo: the bottom
# slice's pull request goes into main, so once main moves ahead and GitHub
# calls it BEHIND, the watch has GitHub bring it up to date by a merge, as
# any pull request into main, and the bottom slice's worktree takes it. In
# the same pass the slice above is rebased onto the bottom slice's branch as
# GitHub's merge left it, and pushed with lease, holding its own commits
# alone. No agent is woken, and no pull request is moved.
case_stack_updates_the_bottom_of_a_stack_not_on_github() {
  two_waiting_demo
  merges_pass
  [ -z "$(gh_stacks api)" ] || fail "made a stack on GitHub where stacks are off: $(gh_stacks api)"
  commit_on_origin "$API" main other.txt 'from another card'
  gh_now "$(pr_merge_state "$(pr_of "$B1" "$PR1" OPEN)" BEHIND)" "$(pr_of "$B2" "$PR2" OPEN "$B1")"
  rm -f "$TMP/gh-calls.log"
  linear_next
  merges_pass
  [ "$(gh_updates | grep -c '')" = 1 ] && [ "$(gh_updates | cut -d' ' -f1)" = repos/acme/api/pulls/7/update-branch ] ||
    fail "did not ask GitHub to update the bottom slice's pull request alone: $(gh_updates)"
  git -C "$W1" merge-base --is-ancestor "$(on_origin "$API" main)" HEAD || fail "the bottom slice does not hold main: $MERGES_OUT"
  [ "$(head_of "$W1")" = "$(on_origin "$API" "$B1")" ] || fail "the bottom slice's worktree did not take GitHub's merge: $MERGES_OUT"
  git -C "$W2" merge-base --is-ancestor "$(head_of "$W1")" HEAD || fail "the slice above is not on the bottom slice's new branch: $MERGES_OUT"
  [ "$(own_commits "$W2" "$(head_of "$W1")")" = 'change two.txt' ] ||
    fail "the slice above holds other commits than its own: $(own_commits "$W2" "$(head_of "$W1")")"
  [ "$(on_origin "$API" "$B2")" = "$(head_of "$W2")" ] || fail "did not push the slice above: $MERGES_OUT"
  [ -z "$(sends)" ] || fail "woke an agent: $(sends)"
  [ -z "$(retargets)" ] || fail "moved a pull request: $(retargets)"
}

# The bottom slice of a stack on GitHub that GitHub calls BEHIND is the
# stack pass's: it gets no update, which would put a merge under the slices
# above it, and is rebased onto main and pushed with lease as before, with
# the slice above on it.
case_stack_leaves_a_stack_on_github_to_its_rebase() {
  github_stack_demo
  local main
  commit_on_origin "$API" main other.txt 'from another card'
  main=$(on_origin "$API" main)
  gh_now "$(pr_merge_state "$(pr_of "$B1" "$PR1" OPEN)" BEHIND)" "$(pr_of "$B2" "$PR2" OPEN "$B1")"
  rm -f "$TMP/gh-calls.log"
  linear_next
  merges_pass
  [ -z "$(gh_updates)" ] || fail "asked GitHub to update a pull request in a stack on GitHub: $(gh_updates)"
  [ "$(own_commits "$W1" "$main")" = 'change one.txt' ] || fail "the bottom slice was not rebased onto main: $(own_commits "$W1" "$main")"
  [ "$(on_origin "$API" "$B1")" = "$(head_of "$W1")" ] || fail "did not push the bottom slice: $MERGES_OUT"
  git -C "$W2" merge-base --is-ancestor "$(head_of "$W1")" HEAD || fail "the slice above is not on the bottom slice's new branch: $MERGES_OUT"
}

# A stacked slice's pull request into the slice below's branch is never
# brought up to date by GitHub, even when GitHub calls it BEHIND that
# branch: the stack pass brings a change below into it.
case_stack_leaves_a_pull_request_into_the_slice_below_alone() {
  two_waiting_demo
  merges_pass
  local head
  head=$(on_origin "$API" "$B2")
  gh_now "$(pr_of "$B1" "$PR1" OPEN)" "$(pr_merge_state "$(pr_of "$B2" "$PR2" OPEN "$B1")" BEHIND)"
  rm -f "$TMP/gh-calls.log"
  linear_next
  merges_pass
  [ -z "$(gh_updates)" ] || fail "asked GitHub to update a pull request into the slice below's branch: $(gh_updates)"
  [ "$(on_origin "$API" "$B2")" = "$head" ] || fail "changed the slice's branch on origin: $MERGES_OUT"
}

# The bottom slice's agents in their tasks' tabs: ABC-101's in t2, with the
# status $1, and ABC-102's in t1, its turn over.
bottom_agent_is() {
  core_terminals abc-101-first-slice:t2 abc-102-second-slice:t1
  hc_term t1 idle
  hc_term t2 "$1"
}

# The bottom slice's branch is pushed with lease, against the commit this
# machine last saw on GitHub: when it has moved there since, as with a
# commit pushed from elsewhere, GitHub refuses the push, the commit stays
# there, the worktree is left as it was, and the agent is woken once.
case_stack_rebases_the_bottom_slice_only_with_lease() {
  github_stack_demo
  bottom_agent_is idle
  local head pushed
  commit_on_origin "$API" main other.txt 'from another card'
  commit_on_origin "$API" "$B1" elsewhere.txt 'pushed from elsewhere'
  head=$(head_of "$W1") pushed=$(on_origin "$API" "$B1")
  linear_next
  merges_pass
  [ "$(on_origin "$API" "$B1")" = "$pushed" ] || fail "pushed over the commit pushed from elsewhere: $MERGES_OUT"
  [ "$(head_of "$W1")" = "$head" ] || fail "left the worktree on another commit: $MERGES_OUT"
  [ -z "$(git -C "$W1" status --porcelain)" ] || fail "left the worktree changed"
  case $(sends) in
    *"send t2 ocnus-merges: $PR1 is at the bottom of a stack on GitHub"*"GitHub refused the push of api's $B1"*) ;;
    *) fail "did not wake the agent, saying GitHub refused the push: $(sends) $MERGES_OUT" ;;
  esac
  linear_next
  merges_pass
  [ "$(sends | grep -c 't2 ')" = 1 ] || fail "woke the agent again: $(sends)"
  [ "$(on_origin "$API" "$B1")" = "$pushed" ] || fail "the next pass pushed over the commit pushed from elsewhere"
}

# While the bottom slice's agent works in its worktree, the pass leaves it
# as it is when the default branch moves ahead, its HEAD, its files and its
# branch on GitHub, and brings it up to date at a pass after its turn ends.
case_stack_leaves_the_bottom_slice_to_a_working_agent() {
  github_stack_demo
  bottom_agent_is working
  local head files before
  commit_on_origin "$API" main other.txt 'from another card'
  printf 'not yet\n' > "$W1/scratch.txt"
  head=$(head_of "$W1") files=$(ls -a "$W1") before=$(on_origin "$API" "$B1")
  linear_next
  merges_pass
  [ "$(head_of "$W1")" = "$head" ] || fail "changed the worktree's HEAD while its agent works"
  [ "$(ls -a "$W1")" = "$files" ] || fail "changed the worktree's files while its agent works"
  [ "$(cat "$W1/scratch.txt")" = 'not yet' ] || fail "changed a file the agent was writing"
  [ "$(on_origin "$API" "$B1")" = "$before" ] || fail "pushed the branch while its agent works"
  case $MERGES_OUT in *"ABC-101 in 'demo': its default branch has moved ahead, but its agent is at work"*) ;; *) fail "did not say it waits for the agent: $MERGES_OUT" ;; esac
  rm -f "$W1/scratch.txt"
  bottom_agent_is idle
  linear_next
  merges_pass
  git -C "$W1" merge-base --is-ancestor "$(on_origin "$API" main)" HEAD || fail "did not bring it up to date once its agent's turn ended: $MERGES_OUT"
  [ "$(on_origin "$API" "$B1")" = "$(head_of "$W1")" ] || fail "did not push it once its agent's turn ended"
}

# `task restack` brings the bottom slice of a stack on GitHub up to date
# with the default branch too, by the same rebase, pushed with lease.
case_stack_restacks_the_bottom_slice() {
  github_stack_demo
  local out main
  commit_on_origin "$API" main other.txt 'from another card'
  out=$("$E" task restack demo ABC-101 2>&1) || fail "task restack exited non-zero: $out"
  main=$(git -C "$W1" rev-parse origin/main)
  case $out in
    *"ABC-101's branches are up to date:"*"api: on main at $(printf '%s' "$main" | cut -c1-12), rebased and pushed"*) ;;
    *) fail "task restack did not rebase the bottom slice onto main and push it: $out" ;;
  esac
  [ "$(own_commits "$W1" origin/main)" = 'change one.txt' ] || fail "the bottom slice holds other commits than its own"
  [ "$(on_origin "$API" "$B1")" = "$(head_of "$W1")" ] || fail "did not push the bottom slice"
}

# --- a pull request below closed without merging ----------------------------

# The human closes the pull request $1 on GitHub without merging it, as an
# agent they had cancel a slice does too: its branch stays. The stand-in's
# own call is not left in gh-calls.log, as it is not ocnus's.
closes() {
  local log=$TMP/gh-calls.log n=0
  [ ! -f "$log" ] || n=$(grep -c '' "$log")
  "$TMP/bin/gh" pr close "$1" || fail "the stand-in could not close $1"
  head -n "$n" "$log" > "$log.new" && mv "$log.new" "$log"
}

# Closing a slice's pull request without merging keeps its branch, on GitHub
# and in its task, and at the watch's next pass the agent of each slice above
# it is told to stop and ask the human whether to rebuild its slice or to
# cancel it: the slice right above the closed one, which waits on its merge,
# and the one above that, in its build step, which is told that the closed
# slice is further below it. Each is told once: the pass after it sends
# nothing. No branch is rebased or pushed, and no pull request moved, before
# the human answers.
case_stack_asks_each_slice_above_a_closed_pull_request() {
  three_slices_demo
  local kept heads want2 want3
  kept=$(on_origin "$API" "$B1")
  heads="$(head_of "$W1") $(head_of "$W2") $(head_of "$W3") $(on_origin "$API" "$B2")"
  closes "$PR1"
  merges_pass
  [ "$(on_origin "$API" "$B1")" = "$kept" ] || fail "the closed slice's branch is not on GitHub as it was: $MERGES_OUT"
  [ "$(branch_of "$W1" 2>&1)" = "$B1" ] || fail "the closed slice's task does not have its branch: $(ls "$T")"
  want2="send t1 ocnus-merges: $PR1, the pull request of ABC-101, the slice below ABC-102, was closed without merging. Stop where you are and ask the human whether to rebuild ABC-102 on the default branch, without ABC-101's work, or to cancel it, as this session's first message says."
  want3="send t2 ocnus-merges: $PR1, the pull request of ABC-101, a slice further below ABC-103, was closed without merging. Stop where you are and ask the human whether to rebuild ABC-103 without ABC-101's work, or to cancel it, as this session's first message says."
  [ "$(sends)" = "$want2"$'\n'"$want3" ] || fail "did not tell each slice above to stop and ask, once: $(sends) $MERGES_OUT"
  case $MERGES_OUT in
    *"ABC-102 in 'demo': $PR1, the pull request of ABC-101 below it, was closed without merging, so its agent is told in t1"*"ABC-103 in 'demo': $PR1, the pull request of ABC-101 below it, was closed without merging, so its agent is told in t2"*) ;;
    *) fail "the watch did not say whom it told: $MERGES_OUT" ;;
  esac
  grep -qxF "$PR1" "$HOME/.config/ocnus/merges/demo/ABC-102.closed" 2>/dev/null ||
    fail "did not note under merges/ that ABC-102's agent was told: $(ls "$HOME/.config/ocnus/merges/demo" 2>&1)"
  linear_next
  merges_pass
  [ "$(sends)" = "$want2"$'\n'"$want3" ] || fail "the pass after it told an agent again: $(sends)"
  [ "$(head_of "$W1") $(head_of "$W2") $(head_of "$W3") $(on_origin "$API" "$B2")" = "$heads" ] ||
    fail "moved a branch before the human answered: $MERGES_OUT"
  [ -z "$(retargets)" ] || fail "moved a pull request before the human answered: $(retargets)"
  [ "$(on_origin "$API" "$B1")" = "$kept" ] || fail "the closed slice's branch did not stay on GitHub: $MERGES_OUT"
}

# While the agent of the slice above is at work, the pass sends it nothing,
# saying why, and tells it at a pass after its turn has ended, once.
case_stack_asks_a_slice_above_once_its_agent_is_not_at_work() {
  two_waiting_demo
  agent_is working
  closes "$PR1"
  merges_pass
  [ -z "$(sends)" ] || fail "sent an agent at work something: $(sends)"
  case $MERGES_OUT in
    *"ABC-102 in 'demo': $PR1, the pull request of ABC-101 below it, was closed without merging, but its agent is at work, so it is told at a later pass"*) ;;
    *) fail "the watch did not say it leaves it for a later pass: $MERGES_OUT" ;;
  esac
  [ ! -e "$HOME/.config/ocnus/merges/demo/ABC-102.closed" ] || fail "noted an agent it did not tell"
  linear_next
  merges_pass
  [ -z "$(sends)" ] || fail "the next pass sent the agent at work something: $(sends)"
  agent_is idle
  linear_next
  merges_pass
  [ "$(sends)" = "send t1 ocnus-merges: $PR1, the pull request of ABC-101, the slice below ABC-102, was closed without merging. Stop where you are and ask the human whether to rebuild ABC-102 on the default branch, without ABC-101's work, or to cancel it, as this session's first message says." ] ||
    fail "did not tell the agent once its turn had ended: $(sends) $MERGES_OUT"
  linear_next
  merges_pass
  [ "$(sends | grep -c '')" = 1 ] || fail "told the agent again: $(sends)"
}

# A slice the human cancels has its pull request closed too, and its agent's
# last hand-off is failed, so it waits on no merge. The watch still sees its
# pull request closed, and tells the slice above it again, now as the one
# right above a closed pull request, once. A pull request that is open again
# is forgotten, so that closing it again tells the agent again.
case_stack_asks_again_above_a_slice_that_is_cancelled() {
  three_slices_demo
  local want
  closes "$PR1"
  merges_pass
  [ "$(sends | grep -c '')" = 2 ] || fail "did not tell both slices above the closed one: $(sends)"
  closes "$PR2"
  hand ABC-102 'step: pr' 'status: answered' 'answer: cancel'
  hand ABC-102 'step: pr' 'status: failed' "reason: Cancelled, as the human said: $PR1 was closed without merging."
  linear_next
  merges_pass
  want="send t2 ocnus-merges: $PR2, the pull request of ABC-102, the slice below ABC-103, was closed without merging. Stop where you are and ask the human whether to rebuild ABC-103 on the default branch, without ABC-102's work, or to cancel it, as this session's first message says."
  [ "$(sends | grep -c '')" = 3 ] && [ "$(sends | tail -n 1)" = "$want" ] ||
    fail "did not tell the slice above the cancelled one again, as the one right above it: $(sends) $MERGES_OUT"
  linear_next
  merges_pass
  [ "$(sends | grep -c '')" = 3 ] || fail "told the slice above the cancelled one more than once: $(sends)"
  # Open again, then closed again.
  gh_now "$(pr_of "$B1" "$PR1" CLOSED)" "$(pr_of "$B2" "$PR2" OPEN "$B1")"
  linear_next
  merges_pass
  [ "$(sends | grep -c '')" = 3 ] || fail "told an agent of a pull request that is open again: $(sends)"
  closes "$PR2"
  linear_next
  merges_pass
  [ "$(sends | grep -c '')" = 4 ] && [ "$(sends | tail -n 1)" = "$want" ] ||
    fail "did not tell the agent of a pull request closed again: $(sends) $MERGES_OUT"
}

# --- a slice that waits for the pull request below to open -----------------

# ABC-101 past its review step, its branch pushed but no pull request opened
# for it yet, and ABC-102 started on it by a pass of the watch, with a commit
# of its own and past its review step. Linear has the answer to the stack
# pass's question about ABC-102, which blocks nothing.
waiting_demo() {
  stack_demo
  start_slice ABC-101 'First slice'
  commit_in "$W1" one.txt
  reviewed ABC-101
  git -C "$W1" push -q -u origin "$B1"
  gh_now '[]'
  ANSWERS=()
  above_answer ABC-101 "[$(waiting_card ABC-102 Todo "$(slice_below ABC-101)" both ABC-100)]"
  start_answers ABC-102 'Second slice' "$(slice_below ABC-101)"
  linear_next "${ANSWERS[@]}"
  merges_pass
  [ "$(head_of "$W2" 2>&1)" = "$(head_of "$W1")" ] || fail "the second slice did not start on the first: $MERGES_OUT"
  commit_in "$W2" two.txt
  reviewed ABC-102
  ANSWERS=()
  above_answer ABC-102
  linear_next "${ANSWERS[@]}"
}
# ABC-102's pr step finds ABC-101's pull request not open, and waits for it.
waits_below() {
  hand ABC-102 'step: pr' 'status: waiting' \
    'summary: The pull request of ABC-101, the slice below, is not open yet, so nothing was pushed.'
}
# What the watch tells ABC-102's agent once ABC-101's pull request is open.
OPENED_BELOW="ocnus-merges: $PR1, the pull request of ABC-101, the slice below ABC-102, is open. Run the pr step from the top, as sdlc-pr says."
# What it tells it once ABC-101's merge is recorded, which closes ABC-102's
# stack, so that the pass's call asks about no branch below it.
MERGED_BELOW="ocnus-merges: ABC-101, the slice below ABC-102, has merged. Run the pr step from the top, as sdlc-pr says."
# What it tells it once ABC-101's pull request was closed without merging,
# as for any slice above a closed one.
CLOSED_BELOW="ocnus-merges: $PR1, the pull request of ABC-101, the slice below ABC-102, was closed without merging. Stop where you are and ask the human whether to rebuild ABC-102 on the default branch, without ABC-101's work, or to cancel it, as this session's first message says."
# The session ID of ABC-102's build agent, as `task build` would have chosen
# it.
SLICE_BUILD=77777777-7777-4777-8777-777777777777
# ABC-102's build session recorded, with the transcript Claude Code keeps of
# it in its worktree, where its agent runs, so that the wait parks the card,
# and no tab open for it. The build profile is linked (claude_links_made),
# and claude is on the PATH.
slice_session_kept() {
  claude_links_made
  stub claude
  session_at ABC-102 build "$SLICE_BUILD" 10:00:00
  write_transcript "$SLICE_BUILD" "$W2" >/dev/null
  rm -f "$TMP/hc-ls.json"
}
# The messages ABC-102's agent was resumed with, a line each: each tab the
# Herdr app was asked to open for its task, which resumes it with the
# message as its task, and, with the app closed, the last word of each run
# herdr-core was asked for of `task resume demo ABC-102 --in-tab`.
resumed_with() {
  grep '^do tab\.new ' "$TMP/herdr-calls.log" 2>/dev/null | sed 's/^do tab\.new //' |
    jq -r 'select(.name == "abc-102-second-slice") | .task' || true
  [ ! -s "$TMP/hc-runs.jsonl" ] ||
    jq -r 'select(index("resume") != null and index("ABC-102") != null) | .[-1]' "$TMP/hc-runs.jsonl"
}

# A slice whose pr step waits for the pull request below to open asks the
# human nothing, and wakes the watch. A pass that sees no pull request below
# tells its agent nothing. Once the pull request below is open, the next
# pass tells its agent idle in its tab, once, to run the pr step from the
# top, and notes it; the pass after it tells it nothing. A wait recorded
# again, as when the step ran from the top too soon, is told again, but not
# while the agent is at work: once its turn has ended.
case_stack_tells_a_waiting_slice_once_the_pull_request_below_opens() {
  waiting_demo
  agent_is idle
  rm -f "$TMP/hc-runs.jsonl"
  waits_below
  [ "$(merges_runs | grep -c '')" = 1 ] || fail "the wait did not wake the watch: $(merges_runs)"
  merges_pass
  [ -z "$(sends)" ] || fail "told the agent before the pull request below was open: $(sends) $MERGES_OUT"
  gh_now "$(pr_of "$B1" "$PR1" OPEN)"
  linear_next
  merges_pass
  [ "$(sends)" = "send t1 $OPENED_BELOW" ] || fail "did not tell the agent once that the pull request below is open: $(sends) $MERGES_OUT"
  case $MERGES_OUT in
    *"ABC-102 in 'demo': $PR1, the pull request of ABC-101 below it, is open, so its agent is told in t1"*) ;;
    *) fail "the watch did not say whom it told: $MERGES_OUT" ;;
  esac
  grep -qxF "$(store_q "select max(id) from handoffs where card = 'ABC-102'")" "$HOME/.config/ocnus/merges/demo/ABC-102.opened" 2>/dev/null ||
    fail "did not note under merges/ the wait it told the agent of: $(ls "$HOME/.config/ocnus/merges/demo" 2>&1)"
  linear_next
  merges_pass
  [ "$(sends | grep -c '')" = 1 ] || fail "the pass after it told the agent again: $(sends)"
  hand ABC-102 'step: pr' 'status: answered' "answer: open below, seen by ocnus's watch, $PR1"
  waits_below
  agent_is working
  linear_next
  merges_pass
  [ "$(sends | grep -c '')" = 1 ] || fail "told an agent at work: $(sends)"
  case $MERGES_OUT in
    *"ABC-102 in 'demo': $PR1, the pull request of ABC-101 below it, is open, but its agent is at work, so it is told at a later pass"*) ;;
    *) fail "the watch did not say it leaves it for a later pass: $MERGES_OUT" ;;
  esac
  agent_is idle
  linear_next
  merges_pass
  [ "$(sends | grep -c '')" = 2 ] && [ "$(sends | tail -n 1)" = "send t1 $OPENED_BELOW" ] ||
    fail "did not tell the agent of the second wait once its turn had ended: $(sends) $MERGES_OUT"
}

# A slice whose pr step waits for the pull request below is parked once its
# turn has ended, its tab closed. Once the pull request below is open, the
# watch resumes it once, opening its task's tab again with its message, and
# types into no terminal; the pass after it resumes nothing.
case_stack_resumes_a_parked_slice_once_the_pull_request_below_opens() {
  waiting_demo
  slice_session_kept
  waits_below
  rm -f "$TMP/hc-runs.jsonl" "$TMP/hc-calls.log" "$TMP/herdr-calls.log"
  merges_pass
  [ -z "$(resumed_with)" ] || fail "resumed the card before the pull request below was open: $(resumed_with)"
  gh_now "$(pr_of "$B1" "$PR1" OPEN)"
  linear_next
  merges_pass
  [ "$(resumed_with)" = "$OPENED_BELOW" ] || fail "did not resume the parked slice once with the watch's message: $(resumed_with) $MERGES_OUT"
  [ -z "$(sends)" ] || fail "typed into a terminal: $(sends)"
  case $MERGES_OUT in
    *"ABC-102 in 'demo': $PR1, the pull request of ABC-101 below it, is open, so its agent is resumed"*) ;;
    *) fail "the watch did not say it resumed the agent: $MERGES_OUT" ;;
  esac
  linear_next
  merges_pass
  [ "$(resumed_with | grep -c '')" = 1 ] || fail "the pass after it resumed the card again: $(resumed_with)"
}

# A slice that waits for the pull request below, closed without merging, gets
# the question any slice above a closed one gets: its agent idle in its tab
# is told to stop and ask the human whether to rebuild it or to cancel it,
# and not that the pull request below is open. A parked one, its tab closed,
# is resumed with that message, which before this change waited until its
# tab was open.
case_stack_asks_a_waiting_slice_when_the_pull_request_below_closes() {
  waiting_demo
  agent_is idle
  waits_below
  gh_now "$(pr_of "$B1" "$PR1" CLOSED)"
  linear_next
  merges_pass
  [ "$(sends)" = "send t1 $CLOSED_BELOW" ] || fail "did not tell the waiting agent once to ask the human: $(sends) $MERGES_OUT"
  # The same wait, parked, and told of nothing yet.
  rm -rf "$HOME/.config/ocnus/merges/demo/ABC-102.closed"
  slice_session_kept
  rm -f "$TMP/hc-runs.jsonl" "$TMP/hc-calls.log" "$TMP/herdr-calls.log"
  linear_next
  merges_pass
  [ "$(resumed_with)" = "$CLOSED_BELOW" ] || fail "did not resume the parked slice once to ask the human: $(resumed_with) $MERGES_OUT"
  [ -z "$(sends)" ] || fail "typed into a terminal: $(sends)"
  linear_next
  merges_pass
  [ "$(resumed_with | grep -c '')" = 1 ] || fail "the pass after it resumed the card again: $(resumed_with)"
}

# A parked slice whose pr step waits for the pull request below, past the
# pass that asked Linear what it blocks, with the pull request below in the
# state given; then Linear's answers emptied for the next pass, so that the
# question the case asks next is that pass's first.
#   waiting_parked <OPEN|CLOSED>
waiting_parked() {
  waiting_demo
  slice_session_kept
  waits_below
  merges_pass
  gh_now "$(pr_of "$B1" "$PR1" "$1")"
  linear_next
  rm -f "$TMP/hc-runs.jsonl" "$TMP/hc-calls.log" "$TMP/herdr-calls.log"
}

# A parked slice that waits for the pull request below, which mac-b has
# taken since with task pickup --take, is mac-b's: once the pull request
# below is open, a pass asks Linear once who holds it, records it as handed
# over here and says so, and resumes it neither then nor at the pass after.
case_stack_leaves_a_waiting_slice_another_machine_took() {
  waiting_parked OPEN
  taken_by_b ABC-102
  merges_pass
  [ "$(curl_count)" = 1 ] || fail "did not ask Linear once: $(curl_calls)"
  [ -z "$(resumed_with)" ] || fail "resumed a slice mac-b took: $(resumed_with) $MERGES_OUT"
  [ -z "$(sends)" ] || fail "typed into a terminal: $(sends)"
  [ "$(store_q "select step from handoffs where card = 'ABC-102' order by id desc limit 1")" = handover ] ||
    fail "did not record ABC-102 as handed over: $(store_q "select step || ' ' || status from handoffs where card = 'ABC-102'")"
  case $MERGES_OUT in *"$(taken_says ABC-102)"*) ;; *) fail "the pass did not say mac-b took ABC-102: $MERGES_OUT" ;; esac
  merges_pass
  [ -z "$(resumed_with)" ] || fail "the pass after it resumed a slice mac-b took: $(resumed_with) $MERGES_OUT"
}

# The same, with the pull request below closed without merging: the slice
# mac-b took is not resumed to ask the human whether to rebuild it or to
# cancel it.
case_stack_asks_nothing_of_a_waiting_slice_another_machine_took() {
  waiting_parked CLOSED
  taken_by_b ABC-102
  merges_pass
  [ -z "$(resumed_with)" ] || fail "resumed a slice mac-b took: $(resumed_with) $MERGES_OUT"
  [ "$(store_q "select step from handoffs where card = 'ABC-102' order by id desc limit 1")" = handover ] ||
    fail "did not record ABC-102 as handed over: $MERGES_OUT"
}

# A parked slice that waits for the pull request below, which mac-b holds
# in Linear though it took nothing from here, is left alone with a note and
# nothing recorded, whether the pull request below is open or closed. Once
# mac-b's run of it has ended, it holds the card for no machine, and the
# next pass resumes it here.
case_stack_leaves_a_waiting_slice_held_elsewhere() {
  waiting_parked OPEN
  held_by_b ABC-102
  local rows
  rows=$(store_q "select count(*) from handoffs where card = 'ABC-102'")
  merges_pass
  [ -z "$(resumed_with)" ] || fail "resumed a slice mac-b holds: $(resumed_with) $MERGES_OUT"
  case $MERGES_OUT in *"$(held_says ABC-102)"*) ;; *) fail "the pass did not say mac-b holds ABC-102: $MERGES_OUT" ;; esac
  [ "$(store_q "select count(*) from handoffs where card = 'ABC-102'")" = "$rows" ] ||
    fail "recorded something of a slice mac-b holds: $(store_q "select step || ' ' || status from handoffs where card = 'ABC-102'")"
  gh_now "$(pr_of "$B1" "$PR1" CLOSED)"
  merges_pass
  [ -z "$(resumed_with)" ] || fail "resumed a slice mac-b holds once the pull request below closed: $(resumed_with) $MERGES_OUT"
  gh_now "$(pr_of "$B1" "$PR1" OPEN)"
  b_attachment ended > "$TMP/linear/attachment-ABC-102.json"
  merges_pass
  [ "$(resumed_with)" = "$OPENED_BELOW" ] || fail "did not resume the slice once mac-b's run of it had ended: $(resumed_with) $MERGES_OUT"
}

# A parked slice that waits for the pull request below, which mac-b holds
# in Linear though it took nothing from here, is left alone by the stack
# pass's follow too: a change pushed below it that conflicts with its work
# neither moves its worktree here nor resumes it to settle the conflict.
# Once mac-b's run of it has ended, the next pass resumes it to settle it.
case_stack_follows_nothing_of_a_waiting_slice_held_elsewhere() {
  waiting_demo
  slice_session_kept
  waits_below
  merges_pass
  linear_next
  rm -f "$TMP/hc-runs.jsonl" "$TMP/hc-calls.log" "$TMP/herdr-calls.log"
  held_by_b ABC-102
  local head
  head=$(head_of "$W2")
  commit_in "$W1" two.txt 'not what the slice above wrote'
  git -C "$W1" push -q origin "$B1"
  merges_pass
  [ -z "$(resumed_with)" ] || fail "resumed a slice mac-b holds for a change below: $(resumed_with) $MERGES_OUT"
  [ "$(head_of "$W2")" = "$head" ] || fail "moved the worktree of a slice mac-b holds: $MERGES_OUT"
  ! rebasing "$W2" || fail "left a rebase under way in the worktree of a slice mac-b holds"
  case $MERGES_OUT in *"$(held_says ABC-102)"*) ;; *) fail "the pass did not say mac-b holds ABC-102: $MERGES_OUT" ;; esac
  b_attachment ended > "$TMP/linear/attachment-ABC-102.json"
  merges_pass
  case $(resumed_with) in
    "ocnus-merges: a change pushed to the branch of ABC-101, the slice below ABC-102, conflicts with ABC-102's work: "*) ;;
    *) fail "did not resume the slice for the change below once mac-b's run of it had ended: $(resumed_with) $MERGES_OUT" ;;
  esac
}

# A slice that waits for the pull request below, its agent idle in its tab,
# past the pass that asked Linear what it blocks, which mac-b then takes
# with task pickup --take, with Linear's answers emptied for the next pass.
waiting_taken() {
  waiting_demo
  agent_is idle
  waits_below
  merges_pass
  linear_next
  taken_by_b ABC-102
}

# The stack pass leaves a slice taken from here alone once its watch has
# recorded it as handed over, though it no longer reads as waiting: a change
# pushed below it is not brought into its worktree, and one that conflicts
# with its work is not told to its agent idle in its tab, at the pass that
# records the take or at a later one.
case_stack_follows_nothing_of_a_slice_another_machine_took() {
  waiting_taken
  local head
  head=$(head_of "$W2")
  commit_in "$W1" more.txt
  git -C "$W1" push -q origin "$B1"
  merges_pass
  [ "$(store_q "select step from handoffs where card = 'ABC-102' order by id desc limit 1")" = handover ] ||
    fail "did not record ABC-102 as handed over: $MERGES_OUT"
  [ "$(head_of "$W2")" = "$head" ] || fail "brought a change below into a slice mac-b took: $MERGES_OUT"
  commit_in "$W1" two.txt 'not what the slice above wrote'
  git -C "$W1" push -q origin "$B1"
  merges_pass
  [ "$(head_of "$W2")" = "$head" ] || fail "the pass after it moved the worktree of a slice mac-b took: $MERGES_OUT"
  ! rebasing "$W2" || fail "left a rebase under way in the worktree of a slice mac-b took"
  [ -z "$(sends)" ] || fail "told the agent of a slice mac-b took of a change below: $(sends) $MERGES_OUT"
}

# Nor is the agent of a slice taken from here, idle in its tab, told to ask
# the human whether to rebuild it or to cancel it once the pull request
# below is closed without merging.
case_stack_tells_nothing_of_a_closed_pull_request_below_to_a_slice_another_machine_took() {
  waiting_taken
  gh_now "$(pr_of "$B1" "$PR1" CLOSED)"
  merges_pass
  [ "$(store_q "select step from handoffs where card = 'ABC-102' order by id desc limit 1")" = handover ] ||
    fail "did not record ABC-102 as handed over: $MERGES_OUT"
  [ -z "$(sends)" ] || fail "told the agent of a slice mac-b took that the pull request below closed: $(sends) $MERGES_OUT"
  merges_pass
  [ -z "$(sends)" ] || fail "the pass after it told the agent of a slice mac-b took: $(sends) $MERGES_OUT"
}

# The space demo as stack_demo makes it, with a second real repo, web,
# beside api: ABC-101 started, with a commit of its own in api alone, past
# its review step, its branch pushed in api; then a pass of the watch that
# starts ABC-102 on it. WEB is web's repo, and WEB1 and WEB2 the two slices'
# worktrees of it. PRW is ABC-102's pull request in web.
PRW=https://github.com/acme/web/pull/11
web_demo() {
  stack_demo
  make_repo "$HOME/Dev/web"
  space_repo_made demo "$HOME/Dev/web"
  WEB=$HOME/Dev/web WEB1=$T/abc-101-first-slice/web WEB2=$T/abc-102-second-slice/web
  start_slice ABC-101 'First slice'
  [ -f "$WEB1/.git" ] || fail "ABC-101 got no worktree of web: $(ls -A "$T/abc-101-first-slice" 2>&1)"
  commit_in "$W1" one.txt
  reviewed ABC-101
  git -C "$W1" push -q -u origin "$B1"
  gh_now '[]'
  ANSWERS=()
  above_answer ABC-101 "[$(waiting_card ABC-102 Todo "$(slice_below ABC-101)" both ABC-100)]"
  start_answers ABC-102 'Second slice' "$(slice_below ABC-101)"
  linear_next "${ANSWERS[@]}"
  merges_pass
  [ -f "$WEB2/.git" ] || fail "ABC-102 got no worktree of web: $MERGES_OUT"
}
# ABC-102's base in the repo $1, as `task stack --json` names it.
base_of() { "$E" task stack demo ABC-102 --json | jq -r --arg r "$1" '.repos[] | select(.repo == $r) | .base'; }

# A space of two repos, api and web, where the slice below changed api
# alone: `task start` stacks the slice above on it in api, and starts web
# from the default branch, since no slice below has commits of its own in
# web, so no pull request of theirs gives GitHub a branch there to stack on.
# `task stack` names main as web's base and the slice below's branch as
# api's, `pr check` takes web as not stacked, and each pull request of the
# slice's, opened as its pr step opens it, into the base `task stack` names,
# goes into a branch GitHub has.
case_stack_starts_a_repo_no_slice_below_changed_on_the_default_branch() {
  web_demo
  local out repo base
  [ "$("$E" task stack demo ABC-102 --json | jq -c '[.below, (.repos[] | [.repo, .base])]')" = "[\"ABC-101\",[\"api\",\"$B1\"],[\"web\",\"main\"]]" ] ||
    fail "ABC-102 is not stacked on ABC-101 in api alone: $("$E" task stack demo ABC-102 --json)"
  [ "$(head_of "$WEB2")" = "$(head_of "$WEB" origin/main)" ] || fail "ABC-102's web did not start from the default branch"
  [ "$(head_of "$W2")" = "$(head_of "$W1")" ] || fail "ABC-102's api did not start on ABC-101's branch"
  case $MERGES_OUT in
    *"stacked   on ABC-101, which has passed its review step: api starts from ABC-101's branch, and web from the default branch, as no slice below has work of its own there"*) ;;
    *) fail "task start did not say which repos it stacked: $MERGES_OUT" ;;
  esac
  out=$("$E" pr check demo ABC-102 2>&1) || fail "pr check exited non-zero: $out"
  grep -qxF 'web        acme/web, default branch main' <<< "$out" || fail "pr check took web as stacked: $out"
  grep -qxF "api        acme/api, default branch main, stacked on $B1: no pull request yet" <<< "$out" ||
    fail "pr check did not take api as stacked on ABC-101: $out"
  commit_in "$W2" two.txt
  commit_in "$WEB2" two-web.txt
  printf 'The second slice.\n' > "$TMP/body.md"
  : > "$TMP/gh-calls.log"
  for repo in api web; do
    base=$(base_of "$repo")
    [ -n "$(on_origin "$HOME/Dev/$repo" "$base")" ] || fail "GitHub does not have $base, the base of $repo's pull request"
    git -C "$T/abc-102-second-slice/$repo" push -q -u origin "$B2"
    out=$("$E" pr open demo ABC-102 "$repo" --base "$base" --title 'Second slice' --body-file "$TMP/body.md" 2>&1) ||
      fail "pr open of $repo into $base exited non-zero: $out"
  done
  grep -qF "pr create --repo acme/api --base $B1 --head $B2 " <<< "$(gh_calls)" || fail "did not open api's pull request into $B1: $(gh_calls)"
  grep -qF "pr create --repo acme/web --base main --head $B2 " <<< "$(gh_calls)" || fail "did not open web's pull request into main: $(gh_calls)"
}

# A slice stacked in two repos, api and web, whose slice below changed api
# alone: `task start` starts web from the default branch, so `pr check`
# takes web as not stacked, without asking GitHub about the slice below's
# branch there. A task started before `task start` did so has web stacked on
# the slice below's branch: the slice below opens no pull request in web, so
# `pr check` says there is none to wait for there, again without asking
# GitHub, and the watch tells the slice's agent once the one pull request
# below, in api, is open.
case_stack_waits_only_where_the_slice_below_has_work_of_its_own() {
  web_demo
  [ "$(base_of web)" = main ] || fail "ABC-102's web was stacked though no slice below changed it: $("$E" task stack demo ABC-102 --json)"
  commit_in "$W2" two.txt
  reviewed ABC-102
  ANSWERS=()
  above_answer ABC-102
  linear_next "${ANSWERS[@]}"
  agent_is idle
  local out
  : > "$TMP/gh-calls.log"
  out=$("$E" pr check demo ABC-102 2>&1) || fail "pr check exited non-zero: $out"
  grep -qxF 'web        acme/web, default branch main' <<< "$out" || fail "pr check took web as stacked: $out"
  ! grep -qF 'pr list --repo acme/web' <<< "$(gh_calls)" || fail "pr check asked GitHub about web's branch below: $(gh_calls)"
  # As a task started before task start left such a repo on the default branch has it.
  stack_recorded demo ABC-102 ABC-101 web "$B1"
  : > "$TMP/gh-calls.log"
  out=$("$E" pr check demo ABC-102 2>&1) || fail "pr check exited non-zero: $out"
  grep -qxF "web        acme/web, default branch main, stacked on $B1: no pull request to wait for, as ABC-101 has no commits of its own there" <<< "$out" ||
    fail "pr check did not say there is no pull request to wait for in web: $out"
  grep -qxF "api        acme/api, default branch main, stacked on $B1: no pull request yet" <<< "$out" ||
    fail "pr check did not say api has no pull request below yet: $out"
  ! grep -qF 'pr list --repo acme/web' <<< "$(gh_calls)" || fail "pr check asked GitHub about web's branch below: $(gh_calls)"
  waits_below
  merges_pass
  [ -z "$(sends)" ] || fail "told the agent before the pull request below was open: $(sends) $MERGES_OUT"
  gh_now "$(pr_of "$B1" "$PR1" OPEN)"
  linear_next
  merges_pass
  [ "$(sends)" = "send t1 $OPENED_BELOW" ] ||
    fail "did not tell the agent once the one pull request ABC-101 opens is open: $(sends) $MERGES_OUT"
}

# What GitHub answers about web from now on: the answers given, as pr_on,
# pr_base and pr_answer make them, as one.
gh_web() { rm -rf "$TMP/gh/web"; gh_answers web "$(pr_all "$@")"; }

# web_demo, with ABC-102's own commit in web pushed and its pull request
# there open into main, as its pr step opens it into the default branch.
web_open_demo() {
  web_demo
  commit_in "$WEB2" two-web.txt
  git -C "$WEB2" push -q -u origin "$B2"
  gh_web "$(pr_of "$B2" "$PRW" OPEN)"
}

# What a slice above shows once a change below in web, $1, has been taken:
# ABC-102's web holds it with its own commit on top, alone, and its branch
# on GitHub is its worktree's, pushed with lease; `task stack` names ABC-101's
# branch as web's base, at the change; its pull request was moved into that
# branch, once; and the card list says no change is on its way up any more.
web_adopted() {
  git -C "$WEB2" merge-base --is-ancestor "$1" HEAD || fail "ABC-102's web does not hold ABC-101's change"
  [ "$(own_commits "$WEB2" "$1")" = 'change two-web.txt' ] ||
    fail "ABC-102's web holds other commits than its own on ABC-101's: $(own_commits "$WEB2" "$1")"
  [ "$(on_origin "$WEB" "$B2")" = "$(head_of "$WEB2")" ] || fail "did not push ABC-102's web"
  [ "$("$E" task stack demo ABC-102 --json | jq -r '.repos[] | select(.repo == "web") | .base + " " + .commit')" = "$B1 $1" ] ||
    fail "task stack does not name ABC-101's branch as web's base, at its change: $("$E" task stack demo ABC-102 --json)"
  [ "$(retargets)" = "pr edit $PRW --base $B1" ] || fail "did not move web's pull request into $B1 once: $(retargets)"
  [ "$(stacks_listed | jq -c '."ABC-102".changeComing')" = false ] || fail "the card list still says a change is on its way up"
  [ -z "$(sends)" ] || fail "sent the agent something: $(sends)"
}

# A space of two repos, api and web, where ABC-102 started web on the
# default branch, as ABC-101 had changed api alone, and has its pull request
# there open into main. ABC-101 then commits a change in web and pushes it,
# as one the human asked for in its tab: while ABC-102's agent is at work,
# the card list says a change is on its way up, and the watch leaves web as
# it is. Once the agent is idle, the next pass stacks ABC-102's web on
# ABC-101's branch: its own commit rebased onto the change, its branch pushed
# with lease, its pull request moved into ABC-101's branch, and the stack
# recorded. The pass after it does nothing more.
case_stack_stacks_a_repo_once_the_slice_below_changes_it() {
  web_open_demo
  local fix head
  commit_in "$WEB1" one-web.txt
  git -C "$WEB1" push -q -u origin "$B1"
  fix=$(head_of "$WEB1") head=$(head_of "$WEB2")
  agent_is working
  [ "$(stacks_listed | jq -c '."ABC-102".changeComing')" = true ] ||
    fail "the card list does not say a change is on its way up to ABC-102: $(stacks_listed)"
  merges_pass
  [ "$(head_of "$WEB2")" = "$head" ] || fail "moved web while ABC-102's agent works: $MERGES_OUT"
  case $MERGES_OUT in
    *"ABC-102 in 'demo': ABC-101's branch has moved, but its agent is at work"*) ;;
    *) fail "the watch did not say it leaves the change to the agent at work: $MERGES_OUT" ;;
  esac
  [ -z "$(retargets)" ] || fail "moved web's pull request while ABC-102's agent works: $(retargets)"
  agent_is idle
  linear_next
  merges_pass
  case $MERGES_OUT in
    *"ABC-102 in 'demo': ABC-101's branch has moved, so web: stacked on $B1 at $(printf '%s' "$fix" | cut -c1-12), now that ABC-101 has changed it, rebased and pushed, and its pull request moved into $B1"*) ;;
    *) fail "the watch did not say it stacked ABC-102's web: $MERGES_OUT" ;;
  esac
  web_adopted "$fix"
  [ "$(base_of api)" = "$B1" ] || fail "moved api off ABC-101's branch"
  head="$(head_of "$WEB2") $(on_origin "$WEB" "$B2")"
  linear_next
  merges_pass
  [ "$(head_of "$WEB2") $(on_origin "$WEB" "$B2")" = "$head" ] || fail "the pass after it moved web again: $MERGES_OUT"
  [ "$(retargets | grep -c '')" = 1 ] || fail "the pass after it moved web's pull request again: $(retargets)"
}

# A slice waiting on its checks, with a repo on its default branch that the
# slice below then comes to change, is not asked about in the pass whose
# follow stacks that repo on the slice below's branch, on the checks of the
# head the follow replaces, but once every check on its new head has passed.
# First, while its work leaves web unchanged, with no branch or pull request
# there, it is asked once every check on its pull request in api has passed:
# a repo with no pull request holds nothing back.
case_stack_asks_for_the_merge_of_a_slice_once_a_repo_the_slice_below_changed_is_stacked() {
  web_demo
  local api web passed fix
  passed=$(check_run 'shard 1' COMPLETED SUCCESS 300 11 api)
  commit_in "$W2" two.txt
  git -C "$W2" push -q -u origin "$B2"
  reviewed ABC-102
  hand ABC-102 'step: pr' 'status: checking' 'summary: Opened the pull request in api.'
  agent_is idle
  api=$(pr_on "$B2" "$(pr_base "$B1" "$(pr_with_checks "$(pr_answer OPEN "$PR2" 600 '' SUCCESS)" "$(on_origin "$API" "$B2")" "$passed")")")
  gh_now "$(pr_of "$B1" "$PR1" OPEN)" "$api"
  ANSWERS=()
  above_answer ABC-102
  linear_next "${ANSWERS[@]}"
  merges_pass
  [ "$(latest_102)" = 'pr needs-human' ] ||
    fail "did not ask for the merge of a slice whose work left web unchanged: $(latest_102) $MERGES_OUT"
  # A change in web, asked for in the tab, and its pull request there.
  hand ABC-102 'step: pr' 'status: answered' 'answer: a change you want made'
  commit_in "$WEB2" two-web.txt
  git -C "$WEB2" push -q -u origin "$B2"
  hand ABC-102 'step: pr' 'status: checking' 'summary: Opened the pull requests.'
  gh_web "$(pr_on "$B2" "$(pr_with_checks "$(pr_answer OPEN "$PRW" 600 '' SUCCESS)" "$(on_origin "$WEB" "$B2")" "$passed")")"
  commit_in "$WEB1" one-web.txt
  git -C "$WEB1" push -q -u origin "$B1"
  fix=$(head_of "$WEB1")
  ANSWERS=()
  above_answer ABC-102
  linear_next "${ANSWERS[@]}"
  merges_pass
  [ "$(retargets)" = "pr edit $PRW --base $B1" ] || fail "did not stack web on ABC-101's branch: $(retargets) $MERGES_OUT"
  git -C "$WEB2" merge-base --is-ancestor "$fix" HEAD || fail "ABC-102's web does not hold ABC-101's change"
  [ "$(latest_102)" = 'pr checking' ] ||
    fail "asked for the merge on the checks of web's head the follow replaced: $(latest_102) $MERGES_OUT"
  web=$(on_origin "$WEB" "$B2")
  gh_web "$(pr_on "$B2" "$(pr_base "$B1" "$(pr_with_checks "$(pr_answer OPEN "$PRW" 600 '' SUCCESS)" "$web" "$passed")")")"
  ANSWERS=()
  above_answer ABC-102
  linear_next "${ANSWERS[@]}"
  merges_pass
  [ "$(latest_102)" = 'pr needs-human' ] ||
    fail "did not ask for the merge once the checks on web's new head passed: $(latest_102) $MERGES_OUT"
}

# The same, through `task restack`, as the build step, the review step and
# the pr step begin with: while GitHub does not have ABC-101's branch in web,
# though GitHub has ABC-102's, web waits, saying so, with nothing changed;
# once it has, `task restack` stacks web on it, as the watch does.
case_stack_restack_stacks_a_repo_once_the_slice_below_changes_it() {
  web_open_demo
  local fix head out
  commit_in "$WEB1" one-web.txt
  fix=$(head_of "$WEB1") head=$(head_of "$WEB2")
  out=$("$E" task restack demo ABC-102 2>&1) || fail "task restack exited non-zero: $out"
  case $out in
    *"web: on main, though ABC-101 has changed it, since GitHub does not have ABC-101's branch, $B1, yet: it is stacked there once GitHub has"*) ;;
    *) fail "task restack did not say web waits for GitHub to have ABC-101's branch: $out" ;;
  esac
  [ "$(head_of "$WEB2")" = "$head" ] && [ "$(on_origin "$WEB" "$B2")" = "$head" ] || fail "changed web before GitHub had ABC-101's branch"
  [ "$(base_of web)" = main ] || fail "recorded web on ABC-101's branch before GitHub had it"
  [ -z "$(retargets)" ] || fail "moved web's pull request before GitHub had ABC-101's branch: $(retargets)"
  git -C "$WEB1" push -q -u origin "$B1"
  out=$("$E" task restack demo ABC-102 2>&1) || fail "task restack exited non-zero: $out"
  case $out in
    *"web: stacked on $B1 at $(printf '%s' "$fix" | cut -c1-12), now that ABC-101 has changed it, rebased and pushed, and its pull request moved into $B1"*) ;;
    *) fail "task restack did not say it stacked web: $out" ;;
  esac
  web_adopted "$fix"
}

# Once ABC-102's pull request in web has merged into main, $1 says how: by
# merge, a merge commit, or by squash, a commit of its own on main that
# GitHub alone says is the pull request's. A change ABC-101 then pushes in
# web leaves ABC-102's web as it is, in its worktree and on GitHub, at the
# watch's pass and at `task restack`, and its pull request is not moved.
web_merged_left() {
  web_open_demo
  local head pushed out
  if [ "$1" = merge ]; then
    merge_on_origin "$WEB" "$B2"
  else
    elsewhere "$WEB" main
    git -C "$TMP/elsewhere" merge -q --squash "origin/$B2" >/dev/null
    git -C "$TMP/elsewhere" commit -q -m 'Second slice (#11)'
    git -C "$TMP/elsewhere" push -q origin main
  fi
  gh_web "$(pr_of "$B2" "$PRW" MERGED)"
  commit_in "$WEB1" one-web.txt
  git -C "$WEB1" push -q -u origin "$B1"
  head=$(head_of "$WEB2") pushed=$(on_origin "$WEB" "$B2")
  agent_is idle
  linear_next
  merges_pass
  [ "$(head_of "$WEB2") $(on_origin "$WEB" "$B2")" = "$head $pushed" ] || fail "the watch moved web, whose pull request has merged: $MERGES_OUT"
  [ "$(base_of web)" = main ] || fail "the watch stacked web, whose pull request has merged: $MERGES_OUT"
  out=$("$E" task restack demo ABC-102 2>&1) || fail "task restack exited non-zero: $out"
  [ "$(head_of "$WEB2") $(on_origin "$WEB" "$B2")" = "$head $pushed" ] || fail "task restack moved web, whose pull request has merged: $out"
  [ "$(base_of web)" = main ] || fail "task restack stacked web, whose pull request has merged: $out"
  [ -z "$(retargets)" ] || fail "moved web's pull request, which has merged: $(retargets)"
  [ "$1" = merge ] || case $out in
    *"web: on main, where its pull request has merged, $PRW, so left as it is"*) ;;
    *) fail "task restack did not say web's pull request has merged: $out" ;;
  esac
}
case_stack_leaves_a_repo_whose_pull_request_merged() { web_merged_left merge; }
case_stack_leaves_a_repo_whose_pull_request_merged_by_squash() { web_merged_left squash; }

# ABC-102, started by web_demo, with $1 committed in api alone, its branch
# pushed there, past its review step; then a pass of the watch that starts
# ABC-103 on it. WEB3 is ABC-103's worktree of web.
web_third_demo() {
  WEB3=$T/abc-103-third-slice/web
  commit_in "$W2" two.txt
  git -C "$W2" push -q -u origin "$B2"
  reviewed ABC-102
  ANSWERS=()
  above_answer ABC-102 "[$(waiting_card ABC-103 Todo "$(slice_below ABC-102)" both ABC-100)]"
  start_answers ABC-103 'Third slice' "$(slice_below ABC-102)"
  linear_next "${ANSWERS[@]}"
  merges_pass
  [ -f "$WEB3/.git" ] || fail "ABC-103 got no worktree of web: $MERGES_OUT"
}
# ABC-103's base in the repo $1, as `task stack --json` names it.
third_base_of() { "$E" task stack demo ABC-103 --json | jq -r --arg r "$1" '.repos[] | select(.repo == $r) | .base'; }

# A stack of three, as web_third_demo makes it, where the bottom slice,
# ABC-101, changed both api and web, and the slice right below ABC-103,
# ABC-102, changed api alone: ABC-102 starts web on ABC-101's branch, then
# ABC-103's start, at the pass after ABC-102's review step. WEB3 is ABC-103's
# worktree of web, and PRW1 and PRW3 ABC-101's and ABC-103's pull requests
# there.
PRW1=https://github.com/acme/web/pull/10 PRW3=https://github.com/acme/web/pull/12
further_down_demo() {
  stack_demo
  make_repo "$HOME/Dev/web"
  space_repo_made demo "$HOME/Dev/web"
  WEB=$HOME/Dev/web WEB1=$T/abc-101-first-slice/web WEB2=$T/abc-102-second-slice/web
  start_slice ABC-101 'First slice'
  commit_in "$W1" one.txt
  commit_in "$WEB1" one-web.txt
  reviewed ABC-101
  git -C "$W1" push -q -u origin "$B1"
  git -C "$WEB1" push -q -u origin "$B1"
  gh_now '[]'
  ANSWERS=()
  above_answer ABC-101 "[$(waiting_card ABC-102 Todo "$(slice_below ABC-101)" both ABC-100)]"
  start_answers ABC-102 'Second slice' "$(slice_below ABC-101)"
  linear_next "${ANSWERS[@]}"
  merges_pass
  [ "$(base_of web)" = "$B1" ] || fail "ABC-102's web is not stacked on ABC-101, which changed it: $("$E" task stack demo ABC-102 --json)"
  web_third_demo
}

# A stack of three, where the slice right below ABC-103, ABC-102, changed
# api alone, so it opens no pull request in web, and GitHub never gets its
# branch there, and the bottom slice, ABC-101, changed api and web. ABC-103
# starts api from ABC-102's branch and web from ABC-101's, the nearest slice
# down that changed it, which GitHub has, saying so. `task stack` names
# ABC-102 as its slice below, and each repo's base and the slice whose branch
# it is; `pr check` names ABC-101's pull request in web as the one below
# there; and ABC-103's pull request in web, opened into the base `task stack`
# names, goes into ABC-101's branch. Once ABC-101's merge is recorded, the
# watch's pass moves ABC-103's web onto the default branch, its own commit
# rebased onto it and pushed, and its pull request into the default branch,
# while api stays on ABC-102's branch, whose merge is not recorded.
case_stack_starts_a_repo_on_the_nearest_slice_down_that_changed_it() {
  further_down_demo
  local out repo base one
  one=$(head_of "$WEB1")
  [ "$("$E" task stack demo ABC-103 --json | jq -c '[.below, (.repos[] | [.repo, .base, .slice])]')" = "[\"ABC-102\",[\"api\",\"$B2\",\"ABC-102\"],[\"web\",\"$B1\",\"ABC-101\"]]" ] ||
    fail "ABC-103 is not stacked on ABC-102 in api and on ABC-101 in web: $("$E" task stack demo ABC-103 --json)"
  [ "$(head_of "$WEB3")" = "$one" ] || fail "ABC-103's web did not start from ABC-101's branch"
  [ "$(head_of "$W3")" = "$(head_of "$W2")" ] || fail "ABC-103's api did not start from ABC-102's branch"
  [ -z "$(on_origin "$WEB" "$B2")" ] || fail "GitHub has ABC-102's branch in web, which it never pushes"
  case $MERGES_OUT in
    *"stacked   on ABC-102, which has passed its review step: api starts from ABC-102's branch, and web from ABC-101's branch"*) ;;
    *) fail "task start did not say where each repo starts: $MERGES_OUT" ;;
  esac
  case $("$E" task stack demo ABC-103) in
    *"  web        $B1 at $(printf '%s' "$one" | cut -c1-12), ABC-101's branch"*) ;;
    *) fail "task stack does not name ABC-101's branch as web's base: $("$E" task stack demo ABC-103)" ;;
  esac
  gh_web "$(pr_of "$B1" "$PRW1" OPEN)"
  out=$("$E" pr check demo ABC-103 2>&1) || fail "pr check exited non-zero: $out"
  grep -qxF "web        acme/web, default branch main, stacked on $B1: $PRW1" <<< "$out" ||
    fail "pr check does not name ABC-101's pull request below web: $out"
  # ABC-103's pull requests, opened as its pr step opens them, into the base
  # task stack names.
  commit_in "$W3" three.txt
  commit_in "$WEB3" three-web.txt
  printf 'The third slice.\n' > "$TMP/body.md"
  : > "$TMP/gh-calls.log"
  for repo in api web; do
    base=$(third_base_of "$repo")
    [ -n "$(on_origin "$HOME/Dev/$repo" "$base")" ] || fail "GitHub does not have $base, the base of $repo's pull request"
    git -C "$T/abc-103-third-slice/$repo" push -q -u origin "$B3"
    out=$("$E" pr open demo ABC-103 "$repo" --base "$base" --title 'Third slice' --body-file "$TMP/body.md" 2>&1) ||
      fail "pr open of $repo into $base exited non-zero: $out"
  done
  grep -qF "pr create --repo acme/api --base $B2 --head $B3 " <<< "$(gh_calls)" || fail "did not open api's pull request into $B2: $(gh_calls)"
  grep -qF "pr create --repo acme/web --base $B1 --head $B3 " <<< "$(gh_calls)" || fail "did not open web's pull request into $B1: $(gh_calls)"
  # ABC-103 waits on its merge, and ABC-101 merges.
  reviewed ABC-103
  hand ABC-103 'step: pr' 'status: needs-human' "question: Merge $PR3 and $PRW3." 'options: merged | a change you want made | stop here'
  merge_on_origin "$API" "$B1"
  merge_on_origin "$WEB" "$B1"
  store_q "insert into handoffs (at, space, card, step, status, next, summary)
    values (strftime('%Y-%m-%dT%H:%M:%SZ', 'now'), 'demo', 'ABC-101', 'pr', 'done', 'merged', 'Merged.');" >/dev/null
  gh_now "$(pr_of "$B1" "$PR1" MERGED)" "$(pr_of "$B2" "$PR2" OPEN "$B1")" "$(pr_of "$B3" "$PR3" OPEN "$B2")"
  gh_web "$(pr_of "$B1" "$PRW1" MERGED)" "$(pr_of "$B3" "$PRW3" OPEN "$B1")"
  agents_are idle idle
  ANSWERS=()
  above_answer ABC-103
  linear_next "${ANSWERS[@]}"
  rm -f "$TMP/gh-calls.log"
  merges_pass
  [ "$(retargets)" = "pr edit $PRW3 --base main" ] || fail "did not move ABC-103's web pull request alone into main: $(retargets) $MERGES_OUT"
  [ "$(third_base_of web) $(third_base_of api)" = "main $B2" ] ||
    fail "did not move web alone onto main: $("$E" task stack demo ABC-103 --json) $MERGES_OUT"
  git -C "$WEB3" fetch -q origin
  [ "$(own_commits "$WEB3" origin/main)" = 'change three-web.txt' ] ||
    fail "ABC-103's web holds other commits than its own on main: $(own_commits "$WEB3" origin/main)"
  [ "$(on_origin "$WEB" "$B3")" = "$(head_of "$WEB3")" ] || fail "did not push ABC-103's web: $MERGES_OUT"
  case $MERGES_OUT in
    *"ABC-103 in 'demo': ABC-101 has merged, so web: on main at "*", rebased and pushed, and its pull request moved into main"*) ;;
    *) fail "the watch did not say it moved web: $MERGES_OUT" ;;
  esac
}

# A stack of three, all started with web untouched, where ABC-103 has pushed
# web, its pull request there open into main. ABC-101 then pushes a change
# in web, as one the human asked for in its tab: the pass stacks ABC-102's
# web on ABC-101's branch, then ABC-103's web there too, never on ABC-102's,
# since ABC-102 has no commits of its own in web, and so no branch there on
# GitHub: ABC-103's own commit is rebased onto the change and pushed, and its
# pull request moved into ABC-101's branch. `task stack` names ABC-101's
# branch as web's base for both, `pr check` names ABC-101's pull request in
# web as the one below ABC-103 there, the card list says no change is on its
# way up to ABC-103, and the pass after it changes nothing.
case_stack_stacks_a_repo_on_the_nearest_slice_down_once_it_changes_it() {
  web_demo
  web_third_demo
  local fix out pushed
  [ "$(third_base_of web)" = main ] || fail "ABC-103's web was stacked though no slice below changed it"
  commit_in "$WEB3" three-web.txt
  git -C "$WEB3" push -q -u origin "$B3"
  gh_web "$(pr_of "$B3" "$PRW3" OPEN)"
  commit_in "$WEB1" one-web.txt
  git -C "$WEB1" push -q -u origin "$B1"
  fix=$(head_of "$WEB1")
  [ "$(stacks_listed | jq -c '."ABC-103".changeComing')" = true ] ||
    fail "the card list does not say a change is on its way up to ABC-103: $(stacks_listed)"
  agents_are idle idle
  linear_next
  merges_pass
  [ "$(base_of web) $(third_base_of web)" = "$B1 $B1" ] ||
    fail "did not stack both slices' web on ABC-101's branch: $("$E" task stack demo ABC-103 --json) $MERGES_OUT"
  [ "$("$E" task stack demo ABC-103 --json | jq -r '.repos[] | select(.repo == "web") | .slice')" = ABC-101 ] ||
    fail "task stack does not name ABC-101 as the slice ABC-103's web sits on: $("$E" task stack demo ABC-103 --json)"
  [ "$(head_of "$WEB2")" = "$fix" ] || fail "ABC-102's web is not at ABC-101's change: $MERGES_OUT"
  git -C "$WEB3" merge-base --is-ancestor "$fix" HEAD || fail "ABC-103's web does not hold ABC-101's change: $MERGES_OUT"
  [ "$(own_commits "$WEB3" "$fix")" = 'change three-web.txt' ] ||
    fail "ABC-103's web holds other commits than its own on ABC-101's: $(own_commits "$WEB3" "$fix")"
  [ "$(on_origin "$WEB" "$B3")" = "$(head_of "$WEB3")" ] || fail "did not push ABC-103's web: $MERGES_OUT"
  [ "$(retargets)" = "pr edit $PRW3 --base $B1" ] || fail "did not move ABC-103's web pull request into $B1 once: $(retargets)"
  case $MERGES_OUT in
    *"ABC-103 in 'demo': ABC-101's branch has moved, so web: stacked on $B1 at $(printf '%s' "$fix" | cut -c1-12), now that ABC-101 has changed it, rebased and pushed, and its pull request moved into $B1"*) ;;
    *) fail "the watch did not say it stacked ABC-103's web on ABC-101's branch: $MERGES_OUT" ;;
  esac
  [ "$(stacks_listed | jq -c '."ABC-103".changeComing')" = false ] || fail "the card list still says a change is on its way up to ABC-103"
  gh_web "$(pr_of "$B3" "$PRW3" OPEN "$B1")" "$(pr_of "$B1" "$PRW1" OPEN)"
  out=$("$E" pr check demo ABC-103 2>&1) || fail "pr check exited non-zero: $out"
  grep -qxF "web        acme/web, default branch main, stacked on $B1: $PRW1" <<< "$out" ||
    fail "pr check does not name ABC-101's pull request below ABC-103's web: $out"
  pushed="$(head_of "$WEB2") $(head_of "$WEB3") $(on_origin "$WEB" "$B3")"
  linear_next
  merges_pass
  case $MERGES_OUT in
    *"ABC-102 in 'demo'"* | *"ABC-103 in 'demo'"*) fail "the pass after it did more: $MERGES_OUT" ;;
  esac
  [ "$(head_of "$WEB2") $(head_of "$WEB3") $(on_origin "$WEB" "$B3")" = "$pushed" ] || fail "the pass after it moved web: $MERGES_OUT"
  [ "$(retargets | grep -c '')" = 1 ] || fail "the pass after it moved a pull request again: $(retargets)"
}

# The stack of three of further_down_demo, where ABC-103 sits on ABC-101's
# branch in web and on ABC-102's in api, and ABC-101's pull request in web is
# closed without merging, while its pull request in api is open: `task
# restack --onto-default` rebuilds ABC-103's web on the default branch,
# without ABC-101's work there, its own commit rebased, pushed with lease, and
# its pull request moved into the default branch, and leaves api on
# ABC-102's branch, with that slice's work. ABC-103 stays stacked on
# ABC-102, and a pass of the watch then never stacks web on ABC-101's branch
# again, though ABC-101's branch still has its work.
case_stack_rebuilds_only_a_repo_on_a_closed_slice() {
  further_down_demo
  local out api
  commit_in "$WEB3" three-web.txt
  git -C "$WEB3" push -q -u origin "$B3"
  gh_now "$(pr_of "$B1" "$PR1" OPEN)" "$(pr_of "$B2" "$PR2" OPEN "$B1")"
  gh_web "$(pr_of "$B1" "$PRW1" CLOSED)" "$(pr_of "$B3" "$PRW3" OPEN "$B1")"
  api=$(head_of "$W3")
  rm -f "$TMP/gh-calls.log"
  out=$("$E" task restack demo ABC-103 --onto-default 2>&1) || fail "task restack --onto-default exited non-zero: $out"
  case $out in
    *"ABC-103 is rebuilt on its default branch in each repo that sat on a slice whose pull request was closed without merging, and stays on the slice it sits on in each other repo:"*"api: on $B2 at"*"web: on main at "*", rebased and pushed, and its pull request moved into main"*) ;;
    *) fail "did not say it rebuilt web alone: $out" ;;
  esac
  [ "$(third_base_of web) $(third_base_of api)" = "main $B2" ] ||
    fail "did not rebuild web alone on main: $("$E" task stack demo ABC-103 --json)"
  [ "$("$E" task stack demo ABC-103 --json | jq -r .below)" = ABC-102 ] || fail "ABC-103 is no longer stacked on ABC-102"
  git -C "$WEB3" fetch -q origin
  [ "$(own_commits "$WEB3" origin/main)" = 'change three-web.txt' ] ||
    fail "ABC-103's web holds other commits than its own on main: $(own_commits "$WEB3" origin/main)"
  [ ! -e "$WEB3/one-web.txt" ] || fail "ABC-103's web still holds ABC-101's work there"
  [ "$(on_origin "$WEB" "$B3")" = "$(head_of "$WEB3")" ] || fail "did not push ABC-103's rebuilt web"
  [ "$(head_of "$W3")" = "$api" ] || fail "moved ABC-103's api, which sits on ABC-102's open pull request"
  [ "$(retargets)" = "pr edit $PRW3 --base main" ] || fail "did not move web's pull request alone into main: $(retargets)"
  agents_are idle idle
  linear_next
  merges_pass
  [ "$(third_base_of web)" = main ] || fail "a pass stacked web on ABC-101's branch again: $MERGES_OUT"
  [ "$(on_origin "$WEB" "$B3")" = "$(head_of "$WEB3")" ] && [ ! -e "$WEB3/one-web.txt" ] ||
    fail "a pass brought ABC-101's work back into web: $MERGES_OUT"
  [ "$(retargets)" = "pr edit $PRW3 --base main" ] || fail "a pass moved web's pull request again: $(retargets)"
}

# The stack of three of further_down_demo, where ABC-103 sits on ABC-101's
# branch in web, as ABC-102 had not changed web when it started, and ABC-103
# has pushed web, its pull request there open into ABC-101's branch, PRW3.
# ABC-102 then commits the file $1 in web, two-web.txt when left out, holding
# $2, or its name, and pushes it, as a change the human asked for in its tab.
# TWO is that commit.
nearer_demo() {
  further_down_demo
  commit_in "$WEB3" three-web.txt
  git -C "$WEB3" push -q -u origin "$B3"
  gh_now "$(pr_of "$B1" "$PR1" OPEN)" "$(pr_of "$B2" "$PR2" OPEN "$B1")"
  gh_web "$(pr_of "$B1" "$PRW1" OPEN)" "$(pr_of "$B3" "$PRW3" OPEN "$B1")"
  commit_in "$WEB2" "${1:-two-web.txt}" "${2:-${1:-two-web.txt}}"
  git -C "$WEB2" push -q -u origin "$B2"
  TWO=$(head_of "$WEB2")
}

# The stack of three of nearer_demo: the card list says a change is on its
# way up to ABC-103, and the watch's pass moves ABC-103's web onto
# ABC-102's branch, the nearest slice down that changed it now, its own
# commit rebased onto ABC-102's and pushed, and its pull request moved into
# ABC-102's branch. `task stack` names ABC-102's branch as web's base, and
# the pass after it changes nothing.
case_stack_moves_a_repo_onto_a_nearer_slice_once_it_changes_it() {
  nearer_demo
  local two=$TWO pushed
  [ "$(stacks_listed | jq -c '."ABC-103".changeComing')" = true ] ||
    fail "the card list does not say a change is on its way up to ABC-103: $(stacks_listed)"
  agents_are idle idle
  linear_next
  rm -f "$TMP/gh-calls.log"
  merges_pass
  [ "$(third_base_of web) $(third_base_of api)" = "$B2 $B2" ] ||
    fail "did not move ABC-103's web onto ABC-102's branch: $("$E" task stack demo ABC-103 --json) $MERGES_OUT"
  [ "$("$E" task stack demo ABC-103 --json | jq -r '.repos[] | select(.repo == "web") | .slice')" = ABC-102 ] ||
    fail "task stack does not name ABC-102 as the slice ABC-103's web sits on: $("$E" task stack demo ABC-103 --json)"
  git -C "$WEB3" merge-base --is-ancestor "$two" HEAD || fail "ABC-103's web does not hold ABC-102's change: $MERGES_OUT"
  [ "$(own_commits "$WEB3" "$two")" = 'change three-web.txt' ] ||
    fail "ABC-103's web holds other commits than its own on ABC-102's: $(own_commits "$WEB3" "$two")"
  [ "$(on_origin "$WEB" "$B3")" = "$(head_of "$WEB3")" ] || fail "did not push ABC-103's web: $MERGES_OUT"
  [ "$(retargets)" = "pr edit $PRW3 --base $B2" ] || fail "did not move ABC-103's web pull request into $B2 once: $(retargets)"
  case $MERGES_OUT in
    *"ABC-103 in 'demo': ABC-102's branch has moved, so web: stacked on $B2 at $(printf '%s' "$two" | cut -c1-12), now that ABC-102 has changed it, rebased and pushed, and its pull request moved into $B2"*) ;;
    *) fail "the watch did not say it moved ABC-103's web onto ABC-102's branch: $MERGES_OUT" ;;
  esac
  [ "$(stacks_listed | jq -c '."ABC-103".changeComing')" = false ] || fail "the card list still says a change is on its way up to ABC-103"
  pushed="$(head_of "$WEB3") $(on_origin "$WEB" "$B3")"
  linear_next
  merges_pass
  case $MERGES_OUT in
    *"ABC-103 in 'demo'"*) fail "the pass after it did more: $MERGES_OUT" ;;
  esac
  [ "$(head_of "$WEB3") $(on_origin "$WEB" "$B3")" = "$pushed" ] || fail "the pass after it moved web: $MERGES_OUT"
  [ "$(retargets | grep -c '')" = 1 ] || fail "the pass after it moved a pull request again: $(retargets)"
}

# The merge of the card $1 recorded, as the watch records it.
slice_merged() {
  store_q "insert into handoffs (at, space, card, step, status, next, summary)
    values (strftime('%Y-%m-%dT%H:%M:%SZ', 'now'), 'demo', '$1', 'pr', 'done', 'merged', 'Merged.');" >/dev/null
}

# The stack of three of further_down_demo, with stacks on for web on GitHub,
# where ABC-103's pull request in web, into ABC-101's branch, is in a stack
# there with ABC-101's, which a pass records. ABC-102 then commits and pushes
# a change in web, and opens its pull request there into ABC-101's branch:
# the next pass holds ABC-102's pull request back from that stack, since
# GitHub has room for one pull request alone on ABC-101's, and moves
# ABC-103's web onto ABC-102's branch, pushing it there, but GitHub refuses
# to take the stack apart that time, so the stack stays as it was and the
# pull request where it was. The pass after it takes the stack apart and
# moves the pull request into ABC-102's branch, with no rebase or push. The
# passes after it put the three pull requests in one stack, ABC-101's,
# ABC-102's and ABC-103's, and neither card is noted as one GitHub would not
# stack in web.
case_stack_moves_a_repo_up_into_the_nearer_slice_s_stack_on_github() {
  gh_stacks_on web
  further_down_demo
  local prw2=https://github.com/acme/web/pull/11 notes=$HOME/.config/ocnus/merges/demo pushed
  commit_in "$WEB3" three-web.txt
  git -C "$WEB3" push -q -u origin "$B3"
  gh_stack_made web main 10 12
  gh_now "$(pr_of "$B1" "$PR1" OPEN)" "$(pr_of "$B2" "$PR2" OPEN "$B1")"
  gh_web "$(pr_of "$B1" "$PRW1" OPEN)" "$(pr_of "$B3" "$PRW3" OPEN "$B1")"
  reviewed ABC-103
  pr_waits ABC-103 "$PRW3"
  agents_are idle idle
  linear_next "$(blocks_answer ABC-103 'In Progress')"
  merges_pass
  [ "$("$E" task stack demo ABC-103 --json | jq -r '.repos[] | select(.repo == "web") | .stack')" = 1 ] ||
    fail "did not record ABC-103's web pull request in its stack on GitHub: $("$E" task stack demo ABC-103 --json) $MERGES_OUT"
  # ABC-102 changes web, and its pull request there opens.
  commit_in "$WEB2" two-web.txt
  git -C "$WEB2" push -q -u origin "$B2"
  pr_waits ABC-102 "$PR2 and $prw2"
  gh_web "$(pr_of "$B1" "$PRW1" OPEN)" "$(pr_of "$B2" "$prw2" OPEN "$B1")" "$(pr_of "$B3" "$PRW3" OPEN "$B1")"
  touch "$TMP/gh-stacks/web.busy"
  linear_next
  rm -f "$TMP/gh-calls.log"
  merges_pass
  [ "$(gh_stacks web)" = '1 10 12' ] || fail "the stack is not as it was once GitHub refused to take it apart: '$(gh_stacks web)' $MERGES_OUT"
  [ "$("$E" task stack demo ABC-103 --json | jq -r '.repos[] | select(.repo == "web") | [.base, .stack] | join(" ")')" = "$B1 1" ] ||
    fail "ABC-103's web is not on ABC-101's branch in its stack once GitHub refused to take it apart: $("$E" task stack demo ABC-103 --json) $MERGES_OUT"
  [ -z "$(retargets)" ] || fail "moved ABC-103's web pull request though its stack is as it was: $(retargets)"
  [ "$(on_origin "$WEB" "$B3")" = "$(head_of "$WEB3")" ] && git -C "$WEB3" merge-base --is-ancestor "$(head_of "$WEB2")" HEAD ||
    fail "did not push ABC-103's web onto ABC-102's change before taking the stack apart: $MERGES_OUT"
  pushed=$(head_of "$WEB3")
  linear_next
  rm -f "$TMP/gh-calls.log"
  merges_pass
  [ "$(head_of "$WEB3") $(on_origin "$WEB" "$B3")" = "$pushed $pushed" ] || fail "the pass after it rebased or pushed ABC-103's web again: $MERGES_OUT"
  [ "$(third_base_of web)" = "$B2" ] ||
    fail "did not move ABC-103's web onto ABC-102's branch: $("$E" task stack demo ABC-103 --json) $MERGES_OUT"
  [ -z "$(gh_stacks web)" ] || fail "did not take the stack apart, or put ABC-102's pull request in it: '$(gh_stacks web)' $MERGES_OUT"
  [ "$(retargets)" = "pr edit $PRW3 --base $B2" ] || fail "did not move ABC-103's web pull request into $B2 once: $(retargets) $MERGES_OUT"
  [ "$(on_origin "$WEB" "$B3")" = "$(head_of "$WEB3")" ] || fail "did not push ABC-103's web: $MERGES_OUT"
  [ -z "$("$E" task stack demo ABC-103 --json | jq -r '.repos[] | select(.repo == "web") | .stack // empty')" ] ||
    fail "task stack still says ABC-103's web pull request is in a stack: $("$E" task stack demo ABC-103 --json)"
  # GitHub has ABC-103's pull request in ABC-102's branch now.
  gh_web "$(pr_of "$B1" "$PRW1" OPEN)" "$(pr_of "$B2" "$prw2" OPEN "$B1")" "$(pr_of "$B3" "$PRW3" OPEN "$B2")"
  linear_next
  merges_pass
  linear_next
  merges_pass
  [ "$(gh_stacks web | grep -c '')" = 1 ] && [ "$(gh_stacks web | cut -d ' ' -f 2-)" = '10 11 12' ] ||
    fail "did not put the pull requests of ABC-101, ABC-102 and ABC-103 in web in one stack: '$(gh_stacks web)' $MERGES_OUT"
  ! grep -q '^web ' "$notes/ABC-102.unstacked" "$notes/ABC-103.unstacked" 2>/dev/null ||
    fail "noted a pull request in web as one GitHub would not stack: $(cat "$notes"/*.unstacked 2>&1)"
}

# The stack of three of the case above, where ABC-103's pull request in web
# is in a stack on GitHub with ABC-101's, and ABC-102 pushes a change in web.
# GitHub then merges ABC-101's pull request in web, which merges none in api,
# so ABC-101's merge is not recorded, and rebases ABC-103's branch onto main
# and moves its pull request there, as its stack rebase does. The passes
# leave ABC-103's web in its stack, on ABC-101's branch, never moved onto
# ABC-102's, take the branch as GitHub rewrote it, and never try to push over
# it; `task restack` says so, and goes through.
case_stack_leaves_a_repo_github_rewrote_in_its_stack() {
  gh_stacks_on web
  further_down_demo
  local one out
  commit_in "$WEB3" three-web.txt
  git -C "$WEB3" push -q -u origin "$B3"
  gh_stack_made web main 10 12
  gh_now "$(pr_of "$B1" "$PR1" OPEN)" "$(pr_of "$B2" "$PR2" OPEN "$B1")"
  gh_web "$(pr_of "$B1" "$PRW1" OPEN)" "$(pr_of "$B3" "$PRW3" OPEN "$B1")"
  reviewed ABC-103
  pr_waits ABC-103 "$PRW3"
  agents_are idle idle
  linear_next "$(blocks_answer ABC-103 'In Progress')"
  merges_pass
  commit_in "$WEB2" two-web.txt
  git -C "$WEB2" push -q -u origin "$B2"
  one=$(head_of "$WEB1")
  merge_on_origin "$WEB" "$B1"
  gh_rebases "$WEB" "$B3" main "$one" || fail "could not rebase ABC-103's web on GitHub"
  echo '[{"number":1,"base":"main","pulls":[10,12]}]' > "$TMP/gh-stacks/web.json"
  gh_web "$(pr_of "$B1" "$PRW1" MERGED)" "$(pr_of "$B3" "$PRW3" OPEN main)"
  rm -f "$TMP/gh-calls.log"
  linear_next
  merges_pass
  linear_next
  merges_pass
  case $MERGES_OUT in
    *'a push would lose it'* | *'refused the push'*) fail "tried to push over the branch GitHub rewrote: $MERGES_OUT" ;;
  esac
  ! grep -q '/unstack' <<< "$(gh_rest)" || fail "took ABC-103's web pull request off its stack: $(gh_rest)"
  [ "$(gh_stacks web)" = '1 10 12' ] || fail "changed the stack GitHub has: '$(gh_stacks web)'"
  [ "$("$E" task stack demo ABC-103 --json | jq -r '.repos[] | select(.repo == "web") | [.base, .stack] | join(" ")')" = "$B1 1" ] ||
    fail "ABC-103's web left ABC-101's branch or its stack: $("$E" task stack demo ABC-103 --json)"
  [ -z "$(retargets)" ] || fail "moved ABC-103's web pull request, which GitHub moves: $(retargets)"
  [ "$(head_of "$WEB3")" = "$(on_origin "$WEB" "$B3")" ] || fail "did not take ABC-103's web as GitHub rewrote it: $MERGES_OUT"
  out=$("$E" task restack demo ABC-103 2>&1) || fail "task restack exited non-zero: $out"
  case $out in
    *"web: on $B1, ABC-101's branch, though ABC-102 has changed it since, since GitHub does not have its pull request, $PRW3, going into $B1"*) ;;
    *) fail "task restack did not say web is left to its stack: $out" ;;
  esac
}

# The stack of three of further_down_demo, where ABC-103's agent is at work
# when ABC-102 commits in web: while GitHub does not have ABC-102's branch
# there, `task restack` says web waits for it and changes nothing. Once
# ABC-102 has pushed it, the pass leaves ABC-103's web, its branch on GitHub
# and its pull request as they were, as its agent is at work, and the `task
# restack` its next step begins with moves web onto ABC-102's branch, saying
# so.
case_stack_restack_moves_a_repo_onto_a_nearer_slice() {
  further_down_demo
  local out head pushed
  commit_in "$WEB3" three-web.txt
  git -C "$WEB3" push -q -u origin "$B3"
  gh_now "$(pr_of "$B1" "$PR1" OPEN)" "$(pr_of "$B2" "$PR2" OPEN "$B1")"
  gh_web "$(pr_of "$B1" "$PRW1" OPEN)" "$(pr_of "$B3" "$PRW3" OPEN "$B1")"
  commit_in "$WEB2" two-web.txt
  head=$(head_of "$WEB3") pushed=$(on_origin "$WEB" "$B3")
  rm -f "$TMP/gh-calls.log"
  out=$("$E" task restack demo ABC-103 2>&1) || fail "task restack exited non-zero: $out"
  case $out in
    *"web: on $B1, ABC-101's branch, though ABC-102 has changed it since, since GitHub does not have ABC-102's branch, $B2, yet: it moves there once GitHub has"*) ;;
    *) fail "task restack did not say web waits for GitHub to have ABC-102's branch: $out" ;;
  esac
  [ "$(third_base_of web) $(head_of "$WEB3") $(on_origin "$WEB" "$B3")" = "$B1 $head $pushed" ] ||
    fail "task restack moved web before GitHub had ABC-102's branch: $out"
  git -C "$WEB2" push -q -u origin "$B2"
  agents_are idle working
  linear_next
  merges_pass
  [ "$(third_base_of web) $(head_of "$WEB3") $(on_origin "$WEB" "$B3")" = "$B1 $head $pushed" ] ||
    fail "the pass moved web while ABC-103's agent is at work: $MERGES_OUT"
  [ -z "$(retargets)" ] || fail "the pass moved web's pull request while ABC-103's agent is at work: $(retargets)"
  out=$("$E" task restack demo ABC-103 2>&1) || fail "task restack exited non-zero: $out"
  case $out in
    *"web: stacked on $B2 at $(head_of "$WEB2" | cut -c1-12), now that ABC-102 has changed it, rebased and pushed, and its pull request moved into $B2"*) ;;
    *) fail "task restack did not say it moved web onto ABC-102's branch: $out" ;;
  esac
  [ "$(third_base_of web)" = "$B2" ] || fail "task restack did not move web onto ABC-102's branch: $out"
  [ "$(own_commits "$WEB3" "$(head_of "$WEB2")")" = 'change three-web.txt' ] ||
    fail "ABC-103's web holds other commits than its own on ABC-102's: $(own_commits "$WEB3" "$(head_of "$WEB2")")"
  [ "$(on_origin "$WEB" "$B3")" = "$(head_of "$WEB3")" ] || fail "task restack did not push ABC-103's web: $out"
  [ "$(retargets)" = "pr edit $PRW3 --base $B2" ] || fail "task restack did not move web's pull request into $B2 once: $(retargets)"
}

# The stack of three of nearer_demo, once the pass has moved ABC-103's web
# onto ABC-102's branch. A change ABC-101 then pushes in web reaches
# ABC-103 through ABC-102's branch, and its web stays there, never moved
# further down. Once ABC-101's merge is recorded, ABC-103's web stays on
# ABC-102's branch, its pull request moved nowhere; once ABC-102's merge is
# recorded, it moves onto the default branch, and its pull request there.
case_stack_keeps_a_repo_moved_up_on_the_nearer_slice_till_it_merges() {
  nearer_demo
  local one
  reviewed ABC-103
  pr_waits ABC-103 "$PRW3"
  agents_are idle idle
  linear_next "$(blocks_answer ABC-103 'In Progress')"
  merges_pass
  [ "$(third_base_of web)" = "$B2" ] || fail "did not move ABC-103's web onto ABC-102's branch: $MERGES_OUT"
  gh_web "$(pr_of "$B1" "$PRW1" OPEN)" "$(pr_of "$B3" "$PRW3" OPEN "$B2")"
  # A change below ABC-102 reaches ABC-103 through ABC-102's branch.
  commit_in "$WEB1" one-again.txt
  git -C "$WEB1" push -q origin "$B1"
  one=$(head_of "$WEB1")
  linear_next
  merges_pass
  git -C "$WEB2" merge-base --is-ancestor "$one" HEAD || fail "ABC-102's web does not hold ABC-101's change: $MERGES_OUT"
  git -C "$WEB3" merge-base --is-ancestor "$(head_of "$WEB2")" HEAD ||
    fail "ABC-103's web does not hold ABC-102's branch with ABC-101's change: $MERGES_OUT"
  [ "$(third_base_of web) $(base_of web)" = "$B2 $B1" ] ||
    fail "a change on ABC-101's branch moved ABC-103's web off ABC-102's: $("$E" task stack demo ABC-103 --json) $MERGES_OUT"
  [ "$(own_commits "$WEB3" "$(head_of "$WEB2")")" = 'change three-web.txt' ] ||
    fail "ABC-103's web holds other commits than its own on ABC-102's: $(own_commits "$WEB3" "$(head_of "$WEB2")")"
  # ABC-101 merges: web stays on ABC-102's branch.
  merge_on_origin "$API" "$B1"
  merge_on_origin "$WEB" "$B1"
  slice_merged ABC-101
  gh_now "$(pr_of "$B1" "$PR1" MERGED)" "$(pr_of "$B2" "$PR2" OPEN "$B1")"
  gh_web "$(pr_of "$B1" "$PRW1" MERGED)" "$(pr_of "$B3" "$PRW3" OPEN "$B2")"
  rm -f "$TMP/gh-calls.log"
  linear_next
  merges_pass
  [ "$(third_base_of web)" = "$B2" ] || fail "ABC-101's merge moved ABC-103's web off ABC-102's branch: $MERGES_OUT"
  ! grep -qF "pr edit $PRW3 " <<< "$(retargets)" || fail "ABC-101's merge moved ABC-103's web pull request: $(retargets)"
  # ABC-102 merges: web goes onto main, and its pull request into main.
  git -C "$WEB" fetch -q origin
  merge_on_origin "$API" "$B2"
  merge_on_origin "$WEB" "$B2"
  slice_merged ABC-102
  gh_now "$(pr_of "$B1" "$PR1" MERGED)" "$(pr_of "$B2" "$PR2" MERGED)"
  gh_web "$(pr_of "$B1" "$PRW1" MERGED)" "$(pr_of "$B3" "$PRW3" OPEN "$B2")"
  linear_next
  merges_pass
  [ "$(third_base_of web)" = main ] || fail "ABC-102's merge did not move ABC-103's web onto main: $("$E" task stack demo ABC-103 --json) $MERGES_OUT"
  grep -qxF "pr edit $PRW3 --base main" <<< "$(retargets)" || fail "did not move ABC-103's web pull request into main: $(retargets) $MERGES_OUT"
}

# The stack of three of nearer_demo, where ABC-102's change in web conflicts
# with ABC-103's own commit there: the pass leaves ABC-103's web as it was,
# on ABC-101's branch, there and on GitHub, and wakes its agent once, as a
# conflicting change below does. The `task restack` it runs stops with the
# rebase under way, and once that is settled, `task restack` puts web on
# ABC-102's branch.
case_stack_wakes_an_agent_once_for_a_move_up_that_conflicts() {
  nearer_demo three-web.txt 'not what ABC-103 wrote'
  local head pushed out
  head=$(head_of "$WEB3") pushed=$(on_origin "$WEB" "$B3")
  agents_are idle idle
  linear_next
  rm -f "$TMP/gh-calls.log"
  merges_pass
  [ "$(head_of "$WEB3")" = "$head" ] || fail "left ABC-103's web on another commit: $MERGES_OUT"
  [ -z "$(git -C "$WEB3" status --porcelain)" ] || fail "left ABC-103's web changed: $(git -C "$WEB3" status --porcelain)"
  ! rebasing "$WEB3" || fail "left a rebase under way"
  [ "$(on_origin "$WEB" "$B3") $(third_base_of web)" = "$pushed $B1" ] || fail "moved ABC-103's web: $MERGES_OUT"
  [ -z "$(retargets)" ] || fail "moved ABC-103's web pull request: $(retargets)"
  [ "$(sends | grep -c '')" = 1 ] || fail "did not wake ABC-103's agent once: $(sends)"
  case $(sends) in
    "send t2 ocnus-merges: a change pushed to the branch of ABC-102, the slice below ABC-103, conflicts with ABC-103's work: rebasing web's $B3 onto $B2 conflicts in three-web.txt, so it was left as it was."*) ;;
    *) fail "did not tell ABC-103's agent why it was woken: $(sends)" ;;
  esac
  linear_next
  merges_pass
  [ "$(sends | grep -c '')" = 1 ] || fail "the next pass woke ABC-103's agent again: $(sends)"
  out=$("$E" task restack demo ABC-103 2>&1) && fail "task restack exited zero at a conflict: $out"
  rebasing "$WEB3" || fail "task restack did not leave the rebase under way: $out"
  printf 'both\n' > "$WEB3/three-web.txt"
  git -C "$WEB3" add three-web.txt
  GIT_EDITOR=true git -C "$WEB3" rebase --continue >/dev/null 2>&1 || fail "could not settle the rebase"
  out=$("$E" task restack demo ABC-103 2>&1) || fail "task restack exited non-zero once the rebase was settled: $out"
  [ "$(third_base_of web)" = "$B2" ] || fail "task restack did not put web on ABC-102's branch once settled: $out"
  [ "$(on_origin "$WEB" "$B3")" = "$(head_of "$WEB3")" ] || fail "task restack did not push the settled branch: $out"
  [ "$(retargets)" = "pr edit $PRW3 --base $B2" ] || fail "did not move web's pull request into $B2 once: $(retargets)"
}

# The stack of three of further_down_demo, where ABC-103 sits on ABC-101's
# branch in web and on ABC-102's in api. ABC-102 has merged, and ABC-101's
# pull request in web is then closed without merging: `task restack
# --onto-default` rebuilds ABC-103's web on the default branch, without
# ABC-101's work there, though its slice below has merged, since ABC-101,
# the slice web sits on, has not; api goes onto the default branch with
# ABC-102's work, and ABC-103 is stacked no more.
case_stack_rebuilds_a_repo_on_a_closed_slice_once_the_slice_below_merged() {
  further_down_demo
  local out
  commit_in "$WEB3" three-web.txt
  git -C "$WEB3" push -q -u origin "$B3"
  merge_on_origin "$API" "$B2"
  store_q "insert into handoffs (at, space, card, step, status, next, summary)
    values (strftime('%Y-%m-%dT%H:%M:%SZ', 'now'), 'demo', 'ABC-102', 'pr', 'done', 'merged', 'Merged.');" >/dev/null
  gh_now "$(pr_of "$B1" "$PR1" OPEN)" "$(pr_of "$B2" "$PR2" MERGED)"
  gh_web "$(pr_of "$B1" "$PRW1" CLOSED)" "$(pr_of "$B3" "$PRW3" OPEN "$B1")"
  rm -f "$TMP/gh-calls.log"
  out=$("$E" task restack demo ABC-103 --onto-default 2>&1) || fail "task restack --onto-default exited non-zero: $out"
  case $out in
    *"web: on main at "*", rebased and pushed, and its pull request moved into main"*) ;;
    *) fail "did not say it rebuilt web on main: $out" ;;
  esac
  [ "$("$E" task stack demo ABC-103 --json | jq -c .repos)" = '[]' ] ||
    fail "ABC-103 is still stacked once web was rebuilt and api went onto main with ABC-102: $("$E" task stack demo ABC-103 --json)"
  git -C "$WEB3" fetch -q origin
  [ "$(own_commits "$WEB3" origin/main)" = 'change three-web.txt' ] ||
    fail "ABC-103's web holds other commits than its own on main: $(own_commits "$WEB3" origin/main)"
  [ ! -e "$WEB3/one-web.txt" ] || fail "ABC-103's web still holds ABC-101's work there"
  grep -qxF "pr edit $PRW3 --base main" <<< "$(retargets)" || fail "did not move web's pull request into main: $(retargets)"
}

# A stack of three, all started with web untouched, where ABC-101 then
# pushes a change in web: ABC-102, which never changed web, is stacked there
# on ABC-101's change, and ABC-103's web, with a commit of its own, is still
# on main, as its agent is at work at that pass. ABC-101's task is then
# finished, as `task finish` does once its merge is recorded, deleting its
# branch here,
# while ABC-102's stacks row still names that branch as web's base: ABC-102
# has no commits of its own in web, counted from origin's copy of ABC-101's
# branch, so `task restack` leaves ABC-103's web on main, and the card list
# says no change is on its way up to it. Once ABC-101's branch is deleted
# on origin too, as GitHub does once a pull request merges where the repo
# says to, git cannot tell, and ABC-103's web is left on main still, never
# stacked on ABC-102's branch, which GitHub does not have there.
case_stack_stacks_a_repo_on_no_slice_whose_work_git_cannot_tell() {
  web_demo
  web_third_demo
  local out
  commit_in "$WEB3" three-web.txt
  commit_in "$WEB1" one-web.txt
  git -C "$WEB1" push -q -u origin "$B1"
  agents_are idle working
  linear_next
  merges_pass
  [ "$(base_of web) $(third_base_of web)" = "$B1 main" ] ||
    fail "did not stack ABC-102's web alone on ABC-101's change, with ABC-103's agent at work: $MERGES_OUT"
  git -C "$WEB" worktree remove --force "$WEB1"
  git -C "$WEB" branch -q -D "$B1"
  git -C "$API" worktree remove --force "$W1"
  git -C "$API" branch -q -D "$B1"
  out=$("$E" task restack demo ABC-103 2>&1) || fail "task restack exited non-zero: $out"
  [ "$(third_base_of web)" = main ] || fail "stacked ABC-103's web on ABC-102's branch, counted from origin's copy of ABC-101's: $out"
  [ "$(stacks_listed | jq -c '."ABC-103".changeComing')" = false ] || fail "the card list says a change is on its way up to ABC-103"
  git -C "$WEB" push -q origin --delete "$B1"
  out=$("$E" task restack demo ABC-103 2>&1) || fail "task restack exited non-zero once origin's copy was gone: $out"
  ! git -C "$WEB" rev-parse -q --verify "refs/remotes/origin/$B1" >/dev/null || fail "task restack fetched ABC-101's branch, deleted on origin, back"
  grep -qxF "  web: on main, its default branch, so left as it is: its pull request is brought up to date by merging main in" <<< "$out" ||
    fail "task restack did not leave ABC-103's web on main once git could not tell ABC-102's work there: $out"
  [ "$(third_base_of web)" = main ] || fail "stacked ABC-103's web on ABC-102's branch once git could not tell its work: $out"
}

# The case above, ABC-103's agent at work as ABC-102's web is stacked, but
# where ABC-102 has a commit of its own in web, which it has pushed, as its
# pr step pushes a repo it changed, before ABC-101's
# branch is deleted here and on origin. Git cannot tell ABC-102's own work
# from ABC-101's then, but GitHub has ABC-102's branch, so `task restack`
# stacks ABC-103's web on it, with ABC-102's commit, rather than leave it on
# main without that work.
case_stack_stacks_a_repo_on_a_slice_below_whose_work_git_cannot_tell_but_github_has() {
  web_demo
  web_third_demo
  local out two
  commit_in "$WEB3" three-web.txt
  commit_in "$WEB1" one-web.txt
  git -C "$WEB1" push -q -u origin "$B1"
  agents_are idle working
  linear_next
  merges_pass
  [ "$(base_of web) $(third_base_of web)" = "$B1 main" ] ||
    fail "did not stack ABC-102's web alone on ABC-101's change, with ABC-103's agent at work: $MERGES_OUT"
  commit_in "$WEB2" two-web.txt
  git -C "$WEB2" push -q -u origin "$B2"
  two=$(head_of "$WEB2")
  git -C "$WEB" worktree remove --force "$WEB1"
  git -C "$WEB" branch -q -D "$B1"
  git -C "$API" worktree remove --force "$W1"
  git -C "$API" branch -q -D "$B1"
  git -C "$WEB" push -q origin --delete "$B1"
  out=$("$E" task restack demo ABC-103 2>&1) || fail "task restack exited non-zero: $out"
  [ "$(third_base_of web)" = "$B2" ] || fail "did not stack ABC-103's web on ABC-102's branch, which has work of its own on GitHub: $out"
  git -C "$WEB3" merge-base --is-ancestor "$two" HEAD || fail "ABC-103's web does not hold ABC-102's commit: $out"
}

# ABC-101 pushes a change in web that conflicts with ABC-102's pushed web.
# `task restack` stops at the conflict, the rebase onto ABC-101's branch left
# under way, with nothing pushed; it is settled; and ABC-101's merge is
# recorded. The next `task restack` pushes web, with the lease noted when the
# rebase began, though the slice below has merged since: GitHub's branch is
# the settled head, recorded on the default branch, with no rebase held.
case_stack_settles_a_stacking_held_at_a_conflict() {
  web_demo
  local out pushed settled
  commit_in "$WEB2" both.txt 'what the slice above wrote'
  git -C "$WEB2" push -q -u origin "$B2"
  commit_in "$WEB1" both.txt 'what the slice below wrote'
  git -C "$WEB1" push -q -u origin "$B1"
  pushed=$(on_origin "$WEB" "$B2")
  out=$("$E" task restack demo ABC-102 2>&1) && fail "task restack exited zero at a conflict: $out"
  case $out in
    *"rebasing web's $B2 onto $B1 stopped at a conflict in both.txt, and is left under way in $WEB2 for you to settle"*) ;;
    *) fail "task restack did not say the rebase is left to settle: $out" ;;
  esac
  rebasing "$WEB2" || fail "task restack did not leave the rebase under way: $out"
  [ "$(on_origin "$WEB" "$B2")" = "$pushed" ] || fail "pushed web at a conflict"
  [ "$(store_q "select base || ' ' || coalesce(lease, '') from stacks where card = 'ABC-102' and repo = 'web'")" = "main $pushed" ] ||
    fail "did not hold the rebase on the default branch, with the lease: $(store_q "select * from stacks where repo = 'web'")"
  printf 'both\n' > "$WEB2/both.txt"
  git -C "$WEB2" add both.txt
  GIT_EDITOR=true git -C "$WEB2" rebase --continue >/dev/null 2>&1 || fail "could not settle the rebase"
  settled=$(head_of "$WEB2")
  store_q "insert into handoffs (at, space, card, step, status, next, summary)
    values (strftime('%Y-%m-%dT%H:%M:%SZ', 'now'), 'demo', 'ABC-101', 'pr', 'done', 'merged', 'Merged.');" >/dev/null
  out=$("$E" task restack demo ABC-102 2>&1) || fail "task restack exited non-zero once the rebase was settled: $out"
  case $out in
    *"web: on main at "*", rebased and pushed"*) ;;
    *) fail "task restack did not push the settled branch: $out" ;;
  esac
  [ "$(head_of "$WEB2")" = "$settled" ] || fail "did not leave the settled branch as it was"
  [ "$(on_origin "$WEB" "$B2")" = "$settled" ] || fail "did not push the settled branch: $out"
  [ "$(store_q "select base || '|' || coalesce(onto, '') || '|' || coalesce(lease, '') from stacks where card = 'ABC-102' and repo = 'web'")" = 'main||' ] ||
    fail "kept the rebase left to settle: $(store_q "select * from stacks where repo = 'web'")"
}

# ABC-101 pushes a change in web that conflicts with ABC-102's pushed web, and
# `task restack` holds the stacking at the conflict, the row naming ABC-101 as
# the slice web is being stacked on. The rebase is aborted, and ABC-101's
# merge is recorded: the next `task restack` leaves web on the default
# branch, and its row names no slice, so that nothing reads ABC-102 as
# sitting on ABC-101 there.
case_stack_names_no_slice_once_a_held_stacking_is_aborted() {
  web_demo
  local out
  commit_in "$WEB2" both.txt 'what the slice above wrote'
  git -C "$WEB2" push -q -u origin "$B2"
  commit_in "$WEB1" both.txt 'what the slice below wrote'
  git -C "$WEB1" push -q -u origin "$B1"
  out=$("$E" task restack demo ABC-102 2>&1) && fail "task restack exited zero at a conflict: $out"
  [ "$(store_q "select base || ' ' || coalesce(base_slice, '') from stacks where card = 'ABC-102' and repo = 'web'")" = 'main ABC-101' ] ||
    fail "did not hold the stacking on ABC-101: $(store_q "select * from stacks where repo = 'web'")"
  git -C "$WEB2" rebase --abort || fail "could not abort the rebase"
  store_q "insert into handoffs (at, space, card, step, status, next, summary)
    values (strftime('%Y-%m-%dT%H:%M:%SZ', 'now'), 'demo', 'ABC-101', 'pr', 'done', 'merged', 'Merged.');" >/dev/null
  out=$("$E" task restack demo ABC-102 2>&1) || fail "task restack exited non-zero once the rebase was aborted: $out"
  [ "$(store_q "select base || '|' || coalesce(onto, '') || '|' || coalesce(base_slice, '') from stacks where card = 'ABC-102' and repo = 'web'")" = 'main||' ] ||
    fail "the row still names a slice once the stacking was aborted: $(store_q "select * from stacks where repo = 'web'") $out"
}

# A slice that waits for the pull request below, whose agent is at work at
# the pass that records the merge below, which closes its stack: the pass
# puts the wake off, `task merges --wake` still starts the watch for it, and
# the next pass, its agent idle, tells it once that the slice below has
# merged, though the call asks about no branch below it. The pass after
# that keeps the note of the wake, while the card's latest hand-off is still
# the wait, and tells it nothing more.
case_stack_wakes_a_waiting_slice_once_the_merge_below_is_recorded() {
  waiting_demo
  pr_waits ABC-101 "$PR1"
  agent_is working
  waits_below
  gh_now "$(pr_of "$B1" "$PR1" MERGED)"
  ANSWERS=()
  merge_answers ABC-101
  linear_next "${ANSWERS[@]}"
  merges_pass
  [ "$(merged_rows ABC-101)" = 1 ] || { fail "the merge of ABC-101 was not recorded: $MERGES_OUT"; return; }
  [ -z "$(sends)" ] || fail "told an agent at work: $(sends)"
  case $MERGES_OUT in
    *"ABC-102 in 'demo': ABC-101 below it has merged, but its agent is at work, so it is told at a later pass"*) ;;
    *) fail "the watch did not say it leaves it for a later pass: $MERGES_OUT" ;;
  esac
  rm -f "$TMP/hc-runs.jsonl"
  "$E" task merges --wake || fail "task merges --wake exited non-zero"
  [ "$(merges_runs | grep -c '')" = 1 ] || fail "the watch was not started again for the wait it put off: $(merges_runs)"
  agent_is idle
  linear_next
  merges_pass
  [ "$(sends)" = "send t1 $MERGED_BELOW" ] || fail "did not tell the agent once that the slice below has merged: $(sends) $MERGES_OUT"
  case $MERGES_OUT in
    *"ABC-102 in 'demo': ABC-101 below it has merged, so its agent is told in t1"*) ;;
    *) fail "the watch did not say whom it told: $MERGES_OUT" ;;
  esac
  linear_next
  merges_pass
  [ "$(sends | grep -c '')" = 1 ] || fail "the pass after it told the agent again: $(sends) $MERGES_OUT"
  grep -qxF "$(store_q "select max(id) from handoffs where card = 'ABC-102'")" "$HOME/.config/ocnus/merges/demo/ABC-102.opened" 2>/dev/null ||
    fail "removed the note of the wake while the card still waits: $(ls -A "$HOME/.config/ocnus/merges/demo" 2>&1)"
}

# What the watch tells ABC-102's agent once ABC-101, the slice below, $1,
# has failed or has no task on this machine, while ABC-102 waits for its
# pull request to open, which may never open then.
stuck_below() {
  printf 'ocnus-merges: ABC-101, the slice below ABC-102, %s, so its pull request may never open. Ask the human what to do, as sdlc-pr says.' "$1"
}

# A slice that waits for the pull request below, whose slice below records
# failed before it has opened its pull request: a pass before that tells its
# agent nothing, and the pass after it tells its agent, idle in its tab,
# once, to ask the human, naming the slice below and that it has failed, and
# not to run the pr step from the top. The wake is noted as a wake for the
# pull request below is, so the pass after it tells the agent nothing.
case_stack_asks_a_waiting_slice_once_the_slice_below_fails() {
  waiting_demo
  agent_is idle
  waits_below
  merges_pass
  [ -z "$(sends)" ] || fail "told the agent while the slice below could still open its pull request: $(sends) $MERGES_OUT"
  hand ABC-101 'step: pr' 'status: failed' 'reason: GitHub refused the push, so nothing was opened.'
  linear_next
  merges_pass
  [ "$(sends)" = "send t1 $(stuck_below 'has failed')" ] ||
    fail "did not tell the agent once to ask the human: $(sends) $MERGES_OUT"
  case $MERGES_OUT in
    *"ABC-102 in 'demo': ABC-101 below it has failed, so its agent is told in t1"*) ;;
    *) fail "the watch did not say whom it told: $MERGES_OUT" ;;
  esac
  grep -qxF "$(store_q "select max(id) from handoffs where card = 'ABC-102'")" "$HOME/.config/ocnus/merges/demo/ABC-102.opened" 2>/dev/null ||
    fail "did not note under merges/ the wait it told the agent of: $(ls -A "$HOME/.config/ocnus/merges/demo" 2>&1)"
  linear_next
  merges_pass
  [ "$(sends | grep -c '')" = 1 ] || fail "the pass after it told the agent again: $(sends) $MERGES_OUT"
}

# A slice that waits for the pull request below, parked once its turn has
# ended, whose slice below's task then goes from this machine before it has
# opened its pull request: the next pass resumes the slice once, with the
# message to ask the human, naming the slice below and that it has no task
# on this machine, and types into no terminal; the pass after it resumes
# nothing.
case_stack_asks_a_waiting_slice_once_the_slice_below_has_no_task() {
  waiting_demo
  slice_session_kept
  waits_below
  rm -f "$TMP/hc-runs.jsonl" "$TMP/hc-calls.log" "$TMP/herdr-calls.log"
  merges_pass
  [ -z "$(resumed_with)" ] || fail "resumed the card while the slice below had its task: $(resumed_with)"
  git -C "$API" worktree remove --force "$W1" || fail "could not remove ABC-101's worktree"
  rm -rf "$T/abc-101-first-slice"
  linear_next
  merges_pass
  [ "$(resumed_with)" = "$(stuck_below 'has no task on this machine')" ] ||
    fail "did not resume the parked slice once to ask the human: $(resumed_with) $MERGES_OUT"
  [ -z "$(sends)" ] || fail "typed into a terminal: $(sends)"
  case $MERGES_OUT in
    *"ABC-102 in 'demo': ABC-101 below it has no task on this machine, so its agent is resumed"*) ;;
    *) fail "the watch did not say it resumed the agent: $MERGES_OUT" ;;
  esac
  linear_next
  merges_pass
  [ "$(resumed_with | grep -c '')" = 1 ] || fail "the pass after it resumed the card again: $(resumed_with)"
}

# The human answers rebuild for the slice right above the closed one, and its
# agent runs `task restack --onto-default`. Where its pull request is in a
# stack on GitHub, it is taken off the stack first, which GitHub would not do
# while another request changes the stack: nothing is changed then. Else the
# slice's own commits go onto the default branch, without the closed slice's;
# its own branch is pushed, with lease, and no other; its pull request is
# moved into the default branch; and its stack record is gone, from both
# tables, with the closed slice's place at the bottom of the stack that is no
# more. The pass after it tells no one anything.
case_stack_rebuilds_a_slice_on_the_default_branch() {
  github_stack_demo
  local out main kept before
  closes "$PR1"
  linear_next
  merges_pass
  [ "$(sends | grep -c 'the slice below ABC-102, was closed without merging')" = 1 ] || fail "did not tell the slice above: $(sends)"
  kept=$(on_origin "$API" "$B1") main=$(on_origin "$API" main) before="$(head_of "$W2") $(on_origin "$API" "$B2")"
  : > "$TMP/gh-stacks/api.busy"
  out=$("$E" task restack demo ABC-102 --onto-default 2>&1) && fail "exited zero though GitHub would not take it off its stack: $out"
  case $out in
    *"$PR2 could not be taken off its stack on GitHub: The stack is being modified by another request"*) ;;
    *) fail "did not say GitHub would not take it off its stack: $out" ;;
  esac
  [ "$(head_of "$W2") $(on_origin "$API" "$B2")" = "$before" ] || fail "changed the branch though GitHub kept it in its stack"
  [ "$(gh_stacks api)" = '1 7 8' ] || fail "the stack on GitHub is not as it was: $(gh_stacks api)"
  [ "$("$E" task stack demo ABC-102 --json | jq -c '[.below, .repos[0].base, .repos[0].stack]')" = "[\"ABC-101\",\"$B1\",1]" ] ||
    fail "changed the stack record though nothing was rebuilt: $("$E" task stack demo ABC-102 --json)"
  rm -f "$TMP/gh-calls.log"
  out=$("$E" task restack demo ABC-102 --onto-default 2>&1) || fail "task restack --onto-default exited non-zero: $out"
  case $out in
    *"ABC-102 is rebuilt on its default branch, without ABC-101's work, and is stacked no more:"*"api: on main at $(printf '%s' "$main" | cut -c1-12), rebased and pushed, and its pull request moved into main"*) ;;
    *) fail "did not say it rebuilt the slice on main: $out" ;;
  esac
  git -C "$W2" fetch -q origin
  [ "$(own_commits "$W2" origin/main)" = 'change two.txt' ] ||
    fail "the rebuilt slice holds other commits than its own on main: $(own_commits "$W2" origin/main)"
  [ ! -e "$W2/one.txt" ] || fail "the rebuilt slice still holds the closed slice's work"
  [ "$(on_origin "$API" "$B2")" = "$(head_of "$W2")" ] || fail "did not push the rebuilt branch: $out"
  [ "$(on_origin "$API" "$B1")" = "$kept" ] || fail "the closed slice's branch is not on GitHub as it was"
  [ "$(on_origin "$API" main)" = "$main" ] || fail "pushed the default branch"
  [ "$(gh_calls | grep -v '^graphql ')" = "rest GET repos/acme/api/pulls/8
rest POST repos/acme/api/stacks/1/unstack
pr edit $PR2 --base main" ] || fail "did not take the pull request off its stack, then move it into main: $(gh_calls)"
  [ -z "$(gh_stacks api)" ] || fail "GitHub still has the stack: $(gh_stacks api)"
  [ "$("$E" task stack demo ABC-102 --json)" = '{"space":"demo","card":"ABC-102","below":null,"repos":[]}' ] ||
    fail "task stack still says the rebuilt slice is stacked: $("$E" task stack demo ABC-102 --json)"
  case $("$E" task stack demo ABC-102) in "ABC-102 is not stacked"*) ;; *) fail "task stack does not say the rebuilt slice is not stacked: $("$E" task stack demo ABC-102)" ;; esac
  [ "$(store_q "select count(*) from stacks where card = 'ABC-102'")" = 0 ] || fail "kept the slice's rows in stacks: $(store_q 'select * from stacks')"
  [ "$(store_q 'select count(*) from github_stacks')" = 0 ] || fail "kept a link GitHub no longer has: $(store_q 'select card, url, stack from github_stacks')"
  [ "$("$E" task stack demo ABC-101 --json)" = '{"space":"demo","card":"ABC-101","below":null,"repos":[]}' ] ||
    fail "the closed slice is still said to be at the bottom of a stack on GitHub: $("$E" task stack demo ABC-101 --json)"
  [ ! -e "$HOME/.config/ocnus/merges/demo/ABC-102.closed" ] || fail "kept the note of the pull request it was told of"
  rm -f "$TMP/gh-calls.log"
  linear_next
  merges_pass
  [ "$(sends | grep -c '')" = 1 ] || fail "the pass after the rebuild told an agent something: $(sends)"
  [ -z "$(gh_calls | grep -v '^graphql ')" ] || fail "the pass after the rebuild changed something on GitHub: $(gh_calls)"
  [ "$(on_origin "$API" "$B2")" = "$(head_of "$W2")" ] || fail "the pass after the rebuild moved the branch: $MERGES_OUT"
}

# Rebuilding a slice in a stack on GitHub of three takes every pull request
# that has not merged off it, as GitHub's unstack does, so ocnus forgets the
# link of each. The slice above the rebuilt one stays stacked on it: at the
# watch's next pass it follows the rebuilt branch, as any change below, so it
# loses the closed slice's work too, and its pull request goes into a new
# stack on GitHub with the rebuilt slice's, which is at the bottom of it now.
case_stack_keeps_the_slice_above_a_rebuilt_slice_on_it() {
  three_in_a_github_stack
  local out
  closes "$PR1"
  linear_next
  merges_pass
  [ "$(sends | grep -c '')" = 2 ] || fail "did not tell both slices above the closed one: $(sends)"
  out=$("$E" task restack demo ABC-102 --onto-default 2>&1) || fail "task restack --onto-default exited non-zero: $out"
  [ -z "$(gh_stacks api)" ] || fail "GitHub still has the stack: $(gh_stacks api)"
  [ "$(store_q 'select count(*) from github_stacks')" = 0 ] ||
    fail "kept a link of a stack GitHub no longer has: $(store_q 'select card, url, stack from github_stacks')"
  [ "$("$E" task stack demo ABC-103 --json | jq -c '[.below, .repos[0].base]')" = "[\"ABC-102\",\"$B2\"]" ] ||
    fail "the slice above is not stacked on the rebuilt slice any more: $("$E" task stack demo ABC-103 --json)"
  [ -e "$W3/one.txt" ] || fail "the slice above lost the closed slice's work before the watch's pass"
  rm -f "$TMP/gh-calls.log"
  linear_next
  merges_pass
  git -C "$W3" merge-base --is-ancestor "$(head_of "$W2")" HEAD || fail "the slice above is not on the rebuilt branch: $MERGES_OUT"
  [ "$(own_commits "$W3" "$(head_of "$W2")")" = 'change three.txt' ] ||
    fail "the slice above holds other commits than its own on the rebuilt slice: $(own_commits "$W3" "$(head_of "$W2")")"
  [ ! -e "$W3/one.txt" ] || fail "the slice above still holds the closed slice's work: $MERGES_OUT"
  [ "$(on_origin "$API" "$B3")" = "$(head_of "$W3")" ] || fail "did not push the slice above's branch: $MERGES_OUT"
  [ "$(gh_stacks api)" = '1 8 9' ] || fail "did not stack again what is still stacked: '$(gh_stacks api)' $MERGES_OUT"
  [ -z "$(retargets)" ] || fail "moved the pull request of the slice above, which stays on the rebuilt slice: $(retargets)"
  case $("$E" task stack demo ABC-102) in
    "ABC-102's pull request is at the bottom of a stack on GitHub"*) ;;
    *) fail "task stack does not say the rebuilt slice is at the bottom of the new stack: $("$E" task stack demo ABC-102)" ;;
  esac
  [ "$(sends | grep -c '')" = 2 ] || fail "told an agent again: $(sends)"
}

# The rebuild's push is of the slice's own branch, with lease, against the
# commit this machine last saw on GitHub: when the branch has moved there
# since, GitHub refuses it, the commit pushed from elsewhere stays, the
# branch is put back where it was, here, and its pull request is not moved.
# Once the worktree holds what GitHub has, the same command rebuilds it, with
# that commit on top.
case_stack_rebuilds_only_with_lease() {
  two_waiting_demo
  local out head pushed kept
  closes "$PR1"
  commit_on_origin "$API" "$B2" elsewhere.txt 'pushed from elsewhere'
  head=$(head_of "$W2") pushed=$(on_origin "$API" "$B2") kept="$(on_origin "$API" "$B1") $(on_origin "$API" main)"
  out=$("$E" task restack demo ABC-102 --onto-default 2>&1) && fail "exited zero when GitHub refused the push: $out"
  case $out in
    *"GitHub refused the push of api's $B2, since it has moved there since this machine last saw it at $(printf '%s' "$head" | cut -c1-12)"*) ;;
    *) fail "did not say GitHub refused the push: $out" ;;
  esac
  [ "$(on_origin "$API" "$B2")" = "$pushed" ] || fail "pushed over the commit pushed from elsewhere"
  [ "$(head_of "$W2")" = "$head" ] || fail "did not put the branch back where it was"
  [ -z "$(git -C "$W2" status --porcelain)" ] || fail "left the worktree changed"
  [ "$(on_origin "$API" "$B1") $(on_origin "$API" main)" = "$kept" ] || fail "pushed another branch than the slice's own"
  [ -z "$(retargets)" ] || fail "moved the pull request though its branch was not pushed: $(retargets)"
  git -C "$W2" merge -q --ff-only "origin/$B2" || fail "could not take the commit pushed from elsewhere"
  out=$("$E" task restack demo ABC-102 --onto-default 2>&1) || fail "exited non-zero once the worktree held what GitHub has: $out"
  [ "$(own_commits "$W2" origin/main)" = 'change elsewhere.txt
change two.txt' ] || fail "the rebuilt slice does not hold its own commits alone: $(own_commits "$W2" origin/main)"
  [ "$(on_origin "$API" "$B2")" = "$(head_of "$W2")" ] || fail "did not push the rebuilt branch: $out"
  [ "$(on_origin "$API" "$B1") $(on_origin "$API" main)" = "$kept" ] || fail "the rebuild pushed another branch than the slice's own"
  [ "$(retargets)" = "pr edit $PR2 --base main" ] || fail "did not move the pull request into main: $(retargets)"
}

# A rebuild whose rebase conflicts, as when the slice changed a file the
# closed slice made, stops there, under way, for the agent to settle, with
# nothing pushed and no pull request moved. The watch's passes leave it to
# the agent, and tell it nothing more. Once it is settled, `task restack`,
# with or without --onto-default, pushes the branch with lease, moves its
# pull request into the default branch and drops the stack record.
case_stack_leaves_a_rebuild_that_conflicts_to_settle() {
  two_waiting_demo
  local out pushed told
  commit_in "$W2" one.txt 'what the slice above made of it'
  git -C "$W2" push -q origin "$B2"
  closes "$PR1"
  merges_pass
  told=$(sends | grep -c '')
  pushed=$(on_origin "$API" "$B2")
  out=$("$E" task restack demo ABC-102 --onto-default 2>&1) && fail "task restack --onto-default exited zero at a conflict: $out"
  case $out in
    *"rebasing api's $B2 onto main stopped at a conflict in one.txt, and is left under way in $W2 for you to settle"*"then run ocnus task restack demo ABC-102 again"*) ;;
    *) fail "did not say the rebase is left to settle: $out" ;;
  esac
  rebasing "$W2" || fail "did not leave the rebase under way"
  [ "$(on_origin "$API" "$B2")" = "$pushed" ] || fail "pushed the branch at a conflict"
  [ -z "$(retargets)" ] || fail "moved the pull request at a conflict: $(retargets)"
  out=$("$E" task restack demo ABC-102 --onto-default 2>&1) && fail "exited zero with the rebase still under way: $out"
  case $out in *"the rebase of api's branch onto "*" is still under way in $W2"*) ;; *) fail "did not say the rebase is still under way: $out" ;; esac
  linear_next
  merges_pass
  rebasing "$W2" || fail "a pass touched the rebase left to settle: $MERGES_OUT"
  [ "$(sends | grep -c '')" = "$told" ] || fail "a pass told the agent something while it settles the rebuild: $(sends)"
  printf 'kept by the slice above\n' > "$W2/one.txt"
  git -C "$W2" add one.txt
  GIT_EDITOR=true git -C "$W2" rebase --continue >/dev/null 2>&1 || fail "could not settle the rebase"
  out=$("$E" task restack demo ABC-102 2>&1) || fail "task restack exited non-zero once the rebuild was settled: $out"
  case $out in
    *"ABC-102 is rebuilt on its default branch, without ABC-101's work, and is stacked no more:"*"api: on main at "*", rebased and pushed, and its pull request moved into main"*) ;;
    *) fail "task restack did not finish the rebuild once it was settled: $out" ;;
  esac
  [ "$(on_origin "$API" "$B2")" = "$(head_of "$W2")" ] || fail "did not push the settled branch"
  [ "$(own_commits "$W2" origin/main)" = 'change one.txt
change two.txt' ] || fail "the rebuilt slice does not hold its own commits alone: $(own_commits "$W2" origin/main)"
  [ "$(cat "$W2/one.txt")" = 'kept by the slice above' ] || fail "the rebuilt slice does not hold what the agent settled"
  [ "$(retargets)" = "pr edit $PR2 --base main" ] || fail "did not move the pull request into main: $(retargets)"
  [ "$(store_q "select count(*) from stacks where card = 'ABC-102'")" = 0 ] || fail "kept the stack record: $(store_q 'select * from stacks')"
}

# A rebuild that was settled and pushed, but whose pull request GitHub then
# would not move, is held no more and is still being rebuilt: once the
# default branch moves ahead, the next task restack rebases its own commits
# onto it, pushes them with what GitHub has now as the lease, moves the pull
# request into the default branch and drops the stack record.
case_stack_moves_a_refused_rebuild_once_it_is_settled() {
  two_waiting_demo
  local out
  commit_in "$W2" one.txt 'what the slice above made of it'
  git -C "$W2" push -q origin "$B2"
  closes "$PR1"
  merges_pass
  out=$("$E" task restack demo ABC-102 --onto-default 2>&1) && fail "task restack --onto-default exited zero at a conflict: $out"
  rebasing "$W2" || fail "did not leave the rebase under way: $out"
  printf 'kept by the slice above\n' > "$W2/one.txt"
  git -C "$W2" add one.txt
  GIT_EDITOR=true git -C "$W2" rebase --continue >/dev/null 2>&1 || fail "could not settle the rebase"
  echo 'GraphQL: Head sha can not be updated' > "$TMP/gh/api/edit.err"
  out=$("$E" task restack demo ABC-102 2>&1) && fail "exited zero though GitHub would not move the pull request: $out"
  case $out in *"api's $B2 is on main now, but GitHub did not move its pull request, $PR2, there"*) ;;
    *) fail "did not say GitHub would not move the pull request: $out" ;; esac
  [ "$(on_origin "$API" "$B2")" = "$(head_of "$W2")" ] || fail "did not push the settled branch: $out"
  [ "$(store_q "select coalesce(onto, '') || coalesce(lease, '') from stacks where card = 'ABC-102'")" = '' ] ||
    fail "still holds the rebase it pushed: $(store_q "select onto, lease from stacks where card = 'ABC-102'")"
  rm -f "$TMP/gh/api/edit.err" "$TMP/gh-calls.log"
  commit_on_origin "$API" main three.txt three
  out=$("$E" task restack demo ABC-102 2>&1) || fail "task restack exited non-zero once GitHub would move the pull request: $out"
  case $out in
    *"ABC-102 is rebuilt on its default branch, without ABC-101's work, and is stacked no more:"*"api: on main at "*", rebased and pushed, and its pull request moved into main"*) ;;
    *) fail "task restack did not finish the rebuild: $out" ;;
  esac
  git -C "$W2" fetch -q origin
  [ "$(own_commits "$W2" origin/main)" = 'change one.txt
change two.txt' ] || fail "the rebuilt slice does not hold its own commits alone: $(own_commits "$W2" origin/main)"
  [ "$(cat "$W2/one.txt")" = 'kept by the slice above' ] || fail "the rebuilt slice does not hold what the agent settled"
  [ "$(on_origin "$API" "$B2")" = "$(head_of "$W2")" ] || fail "did not push the branch rebased onto main's new commit: $out"
  [ "$(retargets)" = "pr edit $PR2 --base main" ] || fail "did not move the pull request into main: $(retargets)"
  [ "$(store_q "select count(*) from stacks where card = 'ABC-102'")" = 0 ] || fail "kept the stack record: $(store_q 'select * from stacks')"
}

# Only a slice stacked on a slice below is rebuilt: the bottom slice of a
# stack on GitHub sits on its default branch already, a slice whose slice
# below has merged goes onto the default branch with that slice's work, as
# any does, and a card that is not stacked has nothing below it. Each is
# refused, with nothing changed, as is an option it does not know.
case_stack_rebuilds_only_a_slice_on_a_slice_below() {
  github_stack_demo
  local out before
  before="$(head_of "$W1") $(head_of "$W2") $(gh_stacks api)"
  out=$("$E" task restack demo ABC-101 --onto-default 2>&1) && fail "rebuilt the bottom slice of a stack on GitHub: $out"
  case $out in *"ABC-101 is not stacked on a slice below"*) ;; *) fail "did not say the bottom slice has no slice below: $out" ;; esac
  out=$("$E" task restack demo ABC-102 --onto-main 2>&1) && fail "took an option it does not know: $out"
  case $out in *"unknown option for task restack: --onto-main"*) ;; *) fail "did not name the option it does not know: $out" ;; esac
  out=$("$E" task restack demo ABC-102 --onto-default more 2>&1) && fail "took an argument too many: $out"
  out=$("$E" task restack demo ABC-110 --onto-default 2>&1) && fail "rebuilt a card that is not stacked: $out"
  case $out in *"ABC-110 is not stacked in 'demo'"*) ;; *) fail "did not say the card is not stacked: $out" ;; esac
  store_q "insert into handoffs (at, space, card, step, status, next, summary)
    values (strftime('%Y-%m-%dT%H:%M:%SZ', 'now'), 'demo', 'ABC-101', 'pr', 'done', 'merged', 'Merged.');" >/dev/null
  out=$("$E" task restack demo ABC-102 --onto-default 2>&1) && fail "rebuilt a slice whose slice below has merged: $out"
  case $out in
    *"ABC-101 has merged, so ABC-102 is not rebuilt without its work"*"ocnus task restack demo ABC-102"*) ;;
    *) fail "did not say the slice below has merged: $out" ;;
  esac
  [ "$(head_of "$W1") $(head_of "$W2") $(gh_stacks api)" = "$before" ] || fail "changed something for a rebuild it refused"
  [ "$("$E" task stack demo ABC-102 --json | jq -c '[.below, .repos[0].base, .repos[0].stack]')" = "[\"ABC-101\",\"$B1\",1]" ] ||
    fail "changed the stack record for a rebuild it refused: $("$E" task stack demo ABC-102 --json)"
}

# --- the card list ----------------------------------------------------------

# What Linear answers `task ls`: ABC-100 to ABC-103, each In Progress, with
# no parent or related card named, so that it asks Linear nothing more.
listed_slices() {
  jq -cn '{data: {teams: {nodes: [{key: "ABC"}]},
    workflowStates: {nodes: [{name: "In Progress", type: "started", position: 1, team: {key: "ABC"}}]},
    issues: {nodes: [range(100; 104) | "ABC-\(.)" as $id
        | {identifier: $id, title: ("Card " + $id), url: ("https://linear.app/x/issue/" + $id),
           updatedAt: "2024-01-01T00:00:00.000Z", state: {name: "In Progress", type: "started"}}],
      pageInfo: {hasNextPage: false, endCursor: null}}}}'
}
# What `task ls demo --json` gives as each card's stack, as one line of
# JSON keyed by card: {"ABC-100":null,"ABC-101":{...},...}. Linear has no
# answer left after it.
stacks_listed() {
  local out
  linear_next "$(listed_slices)"
  out=$("$E" task ls demo --json 2>&1) || { fail "task ls --json exited non-zero: $out"; return; }
  printf '%s' "$out" | jq -c '[.statuses[].cards[] | {key: .id, value: .stack}] | from_entries' 2>&1
  linear_next
}
# A card's stack as task ls --json gives it: the slice below it, or null,
# then whether its pull request is in a stack on GitHub, whether a change
# below is on its way up, and whether it can be merged now.
stack_is() { printf '{"below":%s,"inGitHubStack":%s,"changeComing":%s,"canMerge":%s}' "$1" "$2" "$3" "$4"; }

# `task ls --json` gives each card its stack. With three slices, each on the
# one below, the bottom two's pull requests in a stack on GitHub: ABC-101,
# at the bottom, has no slice below, and its pull request, the lowest open
# one, can be merged now, and no other; ABC-102 is built on ABC-101, in the
# stack on GitHub; ABC-103, built on ABC-102, has no pull request yet, so
# whether it is in a stack on GitHub is not known; their parent, ABC-100, is
# in no stack. A change pushed to ABC-101's branch is on its way up to
# ABC-102 until the watch brings it there, and then to ABC-103, while its
# agent is at work, until a pass after its turn has ended.
case_stack_shows_each_stack_in_task_ls() {
  three_in_a_github_stack_but_the_top
  local got want
  got=$(stacks_listed)
  want="{\"ABC-100\":null,\"ABC-101\":$(stack_is null true false true),\"ABC-102\":$(stack_is '"ABC-101"' true false false),\"ABC-103\":$(stack_is '"ABC-102"' null false false)}"
  [ "$got" = "$want" ] || fail "task ls --json does not give each card its stack: $got"
  commit_in "$W1" fix.txt
  git -C "$W1" push -q origin "$B1"
  got=$(stacks_listed)
  [ "$(printf '%s' "$got" | jq -c '[.[] | values | .changeComing]')" = '[false,true,false]' ] ||
    fail "a change pushed below is not on its way up to ABC-102 alone: $got"
  agents_are idle working
  merges_pass
  git -C "$W2" merge-base --is-ancestor "$(head_of "$W1")" HEAD || fail "the pass did not bring the change to ABC-102: $MERGES_OUT"
  got=$(stacks_listed)
  [ "$(printf '%s' "$got" | jq -c '[.[] | values | .changeComing]')" = '[false,false,true]' ] ||
    fail "the change is not on its way up to ABC-103 alone, which its agent's work holds back: $got"
  agents_are idle done
  merges_pass
  got=$(stacks_listed)
  [ "$got" = "$want" ] || fail "once the change is in every slice, task ls --json does not give each its stack as before: $got"
}

# Three slices as three_in_a_github_stack has them, the third with no pull
# request yet: ABC-101's and ABC-102's pull requests, 7 and 8, are in stack 1
# on GitHub.
three_in_a_github_stack_but_the_top() {
  gh_stacks_on api
  three_slices_demo
  [ "$(gh_stacks api)" = '1 7 8' ] || fail "the two pull requests are not in a stack on GitHub: '$(gh_stacks api)' $MERGES_OUT"
}

# Where GitHub would not stack the pull request, `task ls --json` says it is
# in no stack on GitHub. Once the slice below has merged, the slice above is
# built on no slice, and the change is on its way up while its agent is at
# work, as the slice is still to move into the default branch; once the
# watch has moved it there, its pull request, the lowest open one now, can
# be merged.
case_stack_shows_in_task_ls_a_slice_github_would_not_stack() {
  two_waiting_demo
  local got
  merges_pass
  [ -s "$HOME/.config/ocnus/merges/demo/ABC-102.unstacked" ] || fail "GitHub did not refuse the stack: $MERGES_OUT"
  got=$(stacks_listed)
  [ "$got" = "{\"ABC-100\":null,\"ABC-101\":$(stack_is null null false true),\"ABC-102\":$(stack_is '"ABC-101"' false false false),\"ABC-103\":null}" ] ||
    fail "task ls --json does not say the pull request GitHub would not stack is in none: $got"
  merge_on_origin "$API" "$B1"
  gh_now "$(pr_of "$B1" "$PR1" MERGED)" "$(pr_of "$B2" "$PR2" OPEN "$B1")"
  agent_is working
  ANSWERS=()
  merge_answers ABC-101
  linear_next "${ANSWERS[@]}"
  merges_pass
  [ "$(merged_rows ABC-101)" = 1 ] || fail "did not record the merge below: $MERGES_OUT"
  got=$(stacks_listed)
  [ "$got" = "{\"ABC-100\":null,\"ABC-101\":null,\"ABC-102\":$(stack_is null false true false),\"ABC-103\":null}" ] ||
    fail "task ls --json does not say the slice is still to move into the default branch: $got"
  agent_is idle
  merges_pass
  [ "$(retargets)" = "pr edit $PR2 --base main" ] || fail "did not move the pull request into main: $MERGES_OUT"
  got=$(stacks_listed)
  [ "$got" = "{\"ABC-100\":null,\"ABC-101\":null,\"ABC-102\":$(stack_is null false false true),\"ABC-103\":null}" ] ||
    fail "task ls --json does not say the slice's pull request can be merged now: $got"
}

# A pull request closed without merging is not one that can be merged now,
# though its card still waits on its merge, and neither is the one above it,
# which goes into the closed slice's branch: no slice of the stack can be.
case_stack_shows_in_task_ls_that_no_closed_pull_request_can_be_merged() {
  two_waiting_demo
  local got
  merges_pass
  closes "$PR1"
  linear_next
  merges_pass
  case $(cat "$HOME/.config/ocnus/merges/demo/ABC-101" 2>&1) in
    *" closed $PR1") ;;
    *) fail "the watch did not see the pull request below closed: $MERGES_OUT" ;;
  esac
  got=$(stacks_listed)
  [ "$got" = "{\"ABC-100\":null,\"ABC-101\":$(stack_is null null false false),\"ABC-102\":$(stack_is '"ABC-101"' false false false),\"ABC-103\":null}" ] ||
    fail "task ls --json says a slice of a stack whose bottom pull request was closed can be merged: $got"
}

# A slice whose card waits on its merge before GitHub has its pull request,
# as when its pr step asks the human something before its first push, has
# no pull request that can be merged now: the watch has seen none open. Once
# the watch sees it open, it can be merged now.
case_stack_shows_in_task_ls_that_a_slice_with_no_pull_request_cannot_be_merged() {
  two_waiting_demo
  local got
  gh_now "$(pr_of "$B2" "$PR2" OPEN "$B1")"
  merges_pass
  case $(cat "$HOME/.config/ocnus/merges/demo/ABC-101" 2>&1) in
    *" none") ;;
    *) fail "the watch did not see that ABC-101 has no pull request: $(cat "$HOME/.config/ocnus/merges/demo/ABC-101" 2>&1) $MERGES_OUT" ;;
  esac
  got=$(stacks_listed)
  [ "$(printf '%s' "$got" | jq -c '."ABC-101"')" = "$(stack_is null null false false)" ] ||
    fail "task ls --json says a slice with no pull request can be merged now: $got"
  gh_now "$(pr_of "$B1" "$PR1" OPEN)" "$(pr_of "$B2" "$PR2" OPEN "$B1")"
  merges_pass
  got=$(stacks_listed)
  [ "$(printf '%s' "$got" | jq -c '."ABC-101"')" = "$(stack_is null null false true)" ] ||
    fail "task ls --json does not say the slice can be merged now once the watch has seen its pull request open: $got"
}

# In ocnus's own code, --force is only ever given to git with lease: to push
# a stacked slice's own branch, once, in stack.sh, and to push a card's
# work to its refs/ocnus/wip/<branch> on origin, and delete it from there,
# in handover.sh, once each (wip_push and wip_drop), both past the repo's
# pre-push hook, with --no-verify, beside five worktree
# remove --force: task.sh's, which it had before it, for a half-made task,
# finish.sh's two, which throw a research card's task away, and the task
# of a quick card that its build step handed back for the full write-up,
# review.sh's, which throws away the worktree `task replay` made at a miss's
# merge, whatever the defect pass left in it, and uninstall.sh's, which
# `ocnus uninstall --purge --force` asks for. The rest of uninstall.sh's
# lines with --force are that option's own, and give git nothing. No push
# names a + refspec or -f.
case_stack_forces_only_with_lease() {
  local hits own
  hits=$(cd "$ROOT" && grep -n -- '--force' cli/lib/*.sh | grep -vE '^[^:]+:[0-9]+:[[:space:]]*#')
  own=$(printf '%s\n' "$hits" | grep '^cli/lib/uninstall\.sh:' | grep -E '(^|[^[:alnum:]])git ' || true)
  [ "$(printf '%s\n' "$own" | grep -c '')" = 1 ] &&
    grep -q '^cli/lib/uninstall\.sh:[0-9]*:.*git -C "\$repo" worktree remove --force "\$wt"' <<<"$own" ||
    fail "uninstall.sh gives --force to git other than in its one worktree remove --force: $own"
  hits=$(printf '%s\n' "$hits" | grep -v '^cli/lib/uninstall\.sh:' || true)
  [ "$(printf '%s\n' "$hits" | grep -c '')" = 7 ] || fail "--force is in more or fewer places than seven: $hits"
  grep -q '^cli/lib/stack\.sh:[0-9]*:.*git -C "\$wt" push -q --force-with-lease="\$branch:\$lease" origin "\$branch"' <<<"$hits" ||
    fail "stack.sh does not push with lease, against the commit it last saw: $hits"
  grep -q '^cli/lib/handover\.sh:[0-9]*:.*git -C "\$1" push -q --no-verify --force-with-lease="refs/ocnus/wip/\$2:\$3" origin "\$4:refs/ocnus/wip/\$2"' <<<"$hits" ||
    fail "handover.sh does not push the wip ref with lease, against the commit it last saw: $hits"
  grep -q '^cli/lib/handover\.sh:[0-9]*:.*git -C "\$1" push -q --no-verify --force-with-lease="refs/ocnus/wip/\$2:\$3" origin ":refs/ocnus/wip/\$2"' <<<"$hits" ||
    fail "handover.sh does not delete the wip ref with lease, against the commit it last saw: $hits"
  grep -q '^cli/lib/task\.sh:[0-9]*:.*git -C "\$repo" worktree remove --force ' <<<"$hits" ||
    fail "task.sh's worktree remove --force is not one of the others: $hits"
  [ "$(printf '%s\n' "$hits" | grep -c '^cli/lib/finish\.sh:[0-9]*:.*git -C "\$repo" worktree remove --force ')" = 2 ] ||
    fail "finish.sh's two worktree remove --force, which throw away a research card's task and the task of a quick card handed back, are not two of the others: $hits"
  grep -q '^cli/lib/review\.sh:[0-9]*:.*git -C "\$REPLAY_REPO" worktree remove --force "\$REPLAY_WT"' <<<"$hits" ||
    fail "review.sh's worktree remove --force, which throws away a replay's worktree, is not one of the others: $hits"
  hits=$(cd "$ROOT" && grep -nE 'git( -C [^ ]+)? push' cli/lib/*.sh | grep -vE '^[^:]+:[0-9]+:[[:space:]]*#')
  printf '%s\n' "$hits" | grep -E -- ' -f( |$)|origin \+|\+refs/' && fail "a push is forced without lease: $hits"
  return 0
}
