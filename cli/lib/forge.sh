# The code host that ocnus asks about pull requests and merges them on, its
# forge, and `ocnus forge`, which chooses it. Sourced by cli/ocnus.
#
# The code that watches and merges pull requests (merges.sh and asks.sh),
# records misses and replays them (review.sh), reads the log's pull request
# links (trace.sh), stacks a slice's pull request on the one below it
# (stack.sh), and the `ocnus pr` commands that the skills and prompts open,
# read and close pull requests and read their checks with (pr.sh) ask the forge through the
# operations here, never the host itself. Each operation is a line that
# calls the back end of the forge FORGE names, <forge>_<operation>, which
# sets the operation's FORGE_* results. There are two back ends, each a file
# of its own with a <forge>_<operation> for each: GitHub's, github.sh, on gh,
# and GitLab's, gitlab.sh, on glab, which works on gitlab.com and on a
# GitLab of your own, each repo's at the host in its origin. No caller asks
# which forge it is on, and the stack pass asks only whether the forge makes
# stacks of pull requests (FORGE_STACKS).
#
# ocnus uses one forge for the whole install, never both at once: "forge" in
# the settings file, github or gitlab, and github when the file leaves it out
# (settings.sh). forge_pick reads it once a run, as cli/ocnus starts. A
# switch is refused while a card waits on its merge or a stack is open,
# since ocnus's watch would then ask one forge about the other's pull
# requests (forge_set).
#
# This file sets only variables as it loads, by forge_words, so that it loads
# alone, before its back ends do (case_each_lib_loads_alone, in
# test/install.sh).

# The forge, github until forge_pick reads the settings: the back end every
# operation calls.
FORGE=github

# The forge's words, for the messages that name it, its pull requests, its
# command line tool and how to sign in, so that on GitHub each reads as it
# always has, and on GitLab in GitLab's words:
#   FORGE_NAME       the host, as in "merged on GitHub"
#   FORGE_PULL       what it calls a pull request: a merge request on GitLab
#   FORGE_PULL_MARK  what goes between a repo and a number in a pull
#                    request's short name: acme/api#7, group/project!12
#   FORGE_LOGIN      the command that signs its tool in
#   FORGE_UPDATE_BY  how it brings a pull request behind its default branch
#                    up to date (forge_update): merge on GitHub, which
#                    merges the default branch in, and rebase on GitLab,
#                    which rebases the branch onto it
#   FORGE_UPDATE_OF  what its update is of a pull request, as in "GitHub's
#                    merge into acme/api#7" or "GitLab's rebase of
#                    acme/api!7"
#   FORGE_CLI        its command line tool
#   FORGE_CLI_URL    where that tool is to be had
#   FORGE_PULL_RE    an extended regular expression that a link to one of its
#                    pull requests matches in any text, for bash's =~ and
#                    jq's match: the links `task asks` and `task log` take
#                    from a hand-off's text (ask_pulls, in asks.sh, and
#                    TRACE_PULLS, in trace.sh). A GitLab project's path may
#                    hold subgroups, and its merge requests are under /-/.
#   FORGE_STACKS     1 where the forge makes stacks of pull requests that
#                    ocnus can link (forge_stacks), as GitHub does, and 0
#                    where it makes none, as on GitLab: there the stack pass
#                    takes every stacked slice's pull request as one in no
#                    stack, which goes into the slice below's branch and is
#                    moved into the default branch by ocnus (stack.sh)
#   FORGE_SQUASH_ON  how to let a repo merge by squash, the one way ocnus
#                    merges, in its settings on the forge: GitHub's "Allow
#                    squash merging", and GitLab's "Squash commits when
#                    merging" set to anything but "Do not allow"
#   forge_words
forge_words() {
  case "$FORGE" in
    gitlab)
      FORGE_NAME=GitLab
      FORGE_PULL='merge request'
      FORGE_PULL_MARK='!'
      FORGE_LOGIN='glab auth login'
      FORGE_UPDATE_BY=rebase
      FORGE_UPDATE_OF='rebase of'
      FORGE_CLI=glab
      FORGE_CLI_URL=https://gitlab.com/gitlab-org/cli
      FORGE_PULL_RE='https?://[A-Za-z0-9.-]+(:[0-9]+)?(/[A-Za-z0-9._~-]+)+/-/merge_requests/[0-9]+'
      FORGE_STACKS=0
      FORGE_SQUASH_ON='set "Squash commits when merging" to anything but "Do not allow" in its settings on GitLab, under Merge requests'
      ;;
    *)
      FORGE_NAME=GitHub
      FORGE_PULL='pull request'
      FORGE_PULL_MARK='#'
      FORGE_LOGIN='gh auth login'
      FORGE_UPDATE_BY=merge
      FORGE_UPDATE_OF='merge into'
      FORGE_CLI=gh
      FORGE_CLI_URL=https://cli.github.com
      FORGE_PULL_RE='https?://[A-Za-z0-9.-]+(/[A-Za-z0-9._~-]+)+/pull/[0-9]+'
      FORGE_STACKS=1
      FORGE_SQUASH_ON='turn on "Allow squash merging" in its settings on GitHub, under Pull Requests'
      ;;
  esac
}
forge_words

# The forge the settings file names (settings.sh), as FORGE, with its words:
# github when the file leaves it out, and when it cannot be read, as with no
# jq or a file that is not valid settings. cli/ocnus runs it once, before it
# runs the command. With the forge left on github so, a worktree whose origin
# is on GitLab fails its own line in the watch's call, since its origin is
# not on GitHub, and is never taken for merged or closed.
#   forge_pick
forge_pick() {
  FORGE=github
  if settings_load 2>/dev/null; then FORGE=$SET_FORGE; fi
  forge_words
}

# What the operations set, each one's results as its contract says.
FORGE_REPO='' FORGE_WHY='' FORGE_SIGN_IN=0 FORGE_CALL_WHY='' FORGE_SIGN_IN_WITH='' FORGE_MERGE_WHY=''
FORGE_RETARGET_WHY='' FORGE_PULL_REPO='' FORGE_PULL_NUMBER='' FORGE_MERGE_COMMIT=''
FORGE_STACK='' FORGE_BASE='' FORGE_BELOW='' FORGE_STACK_KEPT='' FORGE_STACK_WHY=''
FORGE_STACK_REFUSED=0 FORGE_DEFAULT='' FORGE_URL='' FORGE_UPDATE_REFUSED=0

# Whether the forge's tool, FORGE_CLI, is on the PATH, so that the forge can
# be asked anything.
#   forge_cli
forge_cli() { "${FORGE}_cli" "$@"; }

# A worktree's repo on the forge, from its origin: it sets FORGE_REPO to
# its path there, <owner>/<name> on GitHub, or a project's full path on
# GitLab, which may hold subgroups, as group/sub/project, or fails with why in FORGE_WHY, as for a worktree with no
# origin, or one whose origin is not on the forge.
#   forge_repo <worktree>
forge_repo() { "${FORGE}_repo" "$@"; }

# Ask the forge for the newest pull request of each branch given, in one call
# however many are given, or as few as it allows. Each line on stdin is a key,
# which holds no space, the worktree, and its branch, with the unit separator
# between them. It prints a line for each, in the same order:
#   <key> merged|ready|open|closed|conflict|below <the pull request's URL>
#   <key> none                       the branch has no pull request
#   <key> failed <the worktree's folder>: <why>
# ready is an open pull request that can be merged and whose checks passed,
# conflict an open one in conflict with its base branch, and below one merged
# into another branch than the default branch, whose head is not in it yet.
# Without merge, an open pull request into the default branch that the forge
# says is behind it, with no conflict, as where the default branch takes a
# pull request only once it is up to date, or a GitLab project that merges
# by fast-forward or semi-linear history only once it is rebased, is open on
# its line, and its line goes into the file behind, in the folder given,
# too, which the call empties first: <key> <the pull request's URL>. ocnus's
# watch brings each up to date (forge_update, by behind.sh). The checks on
# each open pull request's newest commit go into the file checks, in the
# same folder, which the call empties first too, a line each:
#   <the pull request's URL> <checks> <head commit> <the names of those that failed>
# The checks are running while one has not ended, as on GitLab a pipeline
# created, waiting, preparing, pending, running, scheduled or manual; failed
# when none runs and one ended as failure, timed out, cancelled, startup
# failure or action required, or a status says error or failure, as on
# GitLab a pipeline failed or canceled; passed when none runs and none
# failed, with at least one check; and none with no check on that commit.
# Only the newest run of each check counts, so that one cancelled by a
# later run on the same commit does not. The names are those of the checks
# that failed, or on GitLab of the pipeline's jobs that failed, by a comma,
# and only for failed; they may be none, as for a GitLab pipeline canceled.
# ocnus's watch wakes the card's agent for a check that failed (merges.sh).
# A pull request whose checks the forge did not give, as for a token that
# may not read them, has no line. With merge, it
# asks what the merge of each needs instead, and an open pull request's line
# is:
#   <key> open <status> <method> <base> <id> <head commit> <checks> <URL>
# The status says whether the forge would merge it as it stands: clean, or why
# not, dirty for a conflict, blocked, as for a required check or review,
# behind its base branch, draft, or unknown while the forge works it out. The
# method is squash, the one way ocnus merges, or none where its repo does not
# allow squash merging: on GitHub, where the repo's squashMergeAllowed is
# false, and on GitLab, where the project's squashReadOnly is true and the
# merge request's squashOnMerge false, as for "Do not allow". The base is -
# for a pull request into its repo's default branch, and the branch it goes
# into otherwise, as a stacked slice's goes into the slice below's. The id
# and the head commit are what forge_merge takes. The checks are passed when
# there is at least one check on its newest commit and every one passed,
# none when there is none, and pending otherwise, a failed one too, or when
# the forge would not say: auto merge (automerge.sh) merges only passed. A
# call that fails as a whole fails every line it asked about, with why in
# FORGE_CALL_WHY, and FORGE_SIGN_IN is 1 then when the forge's tool needs
# signing in. FORGE_SIGN_IN_WITH is the command that signs it in then, when
# that is not FORGE_LOGIN, as for a GitLab of your own, which glab signs in
# to by its host, and is empty otherwise: callers name
# ${FORGE_SIGN_IN_WITH:-$FORGE_LOGIN}. A repo the forge answers with an error
# fails only its own lines, and a worktree whose origin is not on the forge
# is not asked about.
#   forge_pulls <a folder for the forge's answers> [merge]
forge_pulls() { "${FORGE}_pulls" "$@"; }

# Merge one open pull request, as forge_pulls with merge saw it: by the method
# given, squash, and only while the commit at its head is still the one
# given, so that a push since is not merged unseen. With stacked, it is a
# pull request in a stack on the forge, merged with every open one below it
# in the stack. It succeeds only once the forge says it has
# merged, and fails with why in FORGE_MERGE_WHY. Nothing is forced past what
# protects the branch, and no auto-merge is turned on.
#   forge_merge <a folder for the forge's answers> <id> <URL> squash <head commit> [stacked]
forge_merge() { "${FORGE}_merge" "$@"; }

# Bring an open pull request up to date with its base branch, as
# FORGE_UPDATE_BY says: on GitHub by a merge GitHub makes on its branch, as
# its Update branch button does, only while the commit at its head is still
# the one given, so that a push since is not merged over unseen; on GitLab
# by a rebase GitLab makes of its branch, as its Rebase button does, which
# rewrites the branch, and which GitLab cannot be told to make only at a
# head given. ocnus's watch asks for it for each pull request forge_pulls
# saw behind its default branch (behind.sh). It succeeds once the forge has
# taken it, which on GitHub may make the merge a moment later, and fails
# with why in FORGE_WHY. FORGE_UPDATE_REFUSED is 1 when the forge refused
# it, as for a head that has moved or a conflict, and 0 when it failed
# otherwise, as when the forge could not be reached.
#   forge_update <URL> <head commit>
forge_update() { "${FORGE}_update" "$@"; }

# Move a pull request into another base branch, as the stack pass moves a
# stacked slice's into its default branch once the slice below has merged
# (stack.sh). It fails with why in FORGE_RETARGET_WHY.
#   forge_retarget <URL> <the base branch>
forge_retarget() { "${FORGE}_retarget" "$@"; }

# A link to a pull request on the forge, whole: it sets FORGE_PULL_REPO to
# its repo's path, as forge_repo gives it, and FORGE_PULL_NUMBER to its
# number, and fails for any other text.
#   forge_pull <URL>
forge_pull() { "${FORGE}_pull" "$@"; }

# The commit a pull request merged as: it sets FORGE_MERGE_COMMIT to it, to
# open when the pull request has not merged, or to empty when the forge gives
# none. The forge's answer goes into the file given. It fails with why in
# FORGE_WHY when the forge cannot be asked, or the URL is not a pull request
# on it.
#   forge_merge_commit <a file for the forge's answer> <URL>
forge_merge_commit() { "${FORGE}_merge_commit" "$@"; }

# The ref where the forge keeps the head of a pull request, as it merged it,
# for a fetch from the repo's origin: stack_finish (stack.sh) brings a
# worktree in line with it, finish_landed (finish.sh) keeps the commits it
# holds, and the walk down to the pull request below a stacked one
# (github_below_landed, gitlab_below_landed) looks in it. It prints the ref, and fails for any text that is
# not a link to a pull request on the forge.
#   forge_head_ref <URL>
forge_head_ref() { "${FORGE}_head_ref" "$@"; }

# The most pull requests below a stacked one that github_below_landed and
# gitlab_below_landed follow it down through, so that a chain of slices
# merged into each other is followed to the default branch, but a loop of
# branches, each going into the next, cannot hold a pass.
FORGE_BELOW_MOST=10
# The most commits of the head below that forge_holds with patch compares
# the commit with, newest first: those of a branch the forge has just
# rebased onto the default branch are the newest there.
FORGE_PATCH_MOST=200

# Whether the head of a pull request, as it merged, which a fetch of the
# ref given takes from the worktree's origin (forge_head_ref), holds the
# commit given: a pull request above it merged into its branch as that
# commit, so its work went where the head went. With patch, as on GitLab,
# whose merge after a rebase makes each commit of the branch again before
# the head is kept, so that the ref holds copies of them, it also holds the
# commit when one of its newest FORGE_PATCH_MOST commits since it and the
# commit met makes the same change, by git patch-id: the commit is fetched
# from origin by its hash when the worktree does not have it, as a squash
# commit made on the branch before the rebase. A merge commit makes no patch
# of its own, so it is never taken so. It fails when the ref or the commit
# cannot be fetched.
#   forge_holds <worktree> <ref> <commit> [patch]
forge_holds() {
  local wt=$1 commit=$3 re='^[0123456789abcdef]{7,64}$' head='' own='' base='' ids=''
  [[ $commit =~ $re ]] || return 1
  git -C "$wt" fetch -q origin "$2" </dev/null 2>/dev/null || return 1
  head=$(git -C "$wt" rev-parse -q --verify 'FETCH_HEAD^{commit}' 2>/dev/null) || return 1
  ! git -C "$wt" merge-base --is-ancestor "$commit" "$head" 2>/dev/null || return 0
  [ "${4:-}" = patch ] || return 1
  git -C "$wt" cat-file -e "$commit^{commit}" 2>/dev/null ||
    git -C "$wt" fetch -q origin "$commit" </dev/null 2>/dev/null || return 1
  own=$(git -C "$wt" diff-tree -p "$commit" 2>/dev/null | git -C "$wt" patch-id --stable 2>/dev/null) || own=''
  own=${own%% *}
  [ -n "$own" ] || return 1
  base=$(git -C "$wt" merge-base "$commit" "$head" 2>/dev/null) || base=''
  ids=$(git -C "$wt" log -p --no-merges --max-count="$FORGE_PATCH_MOST" --format='commit %H' "$head" \
    ${base:+--not "$base"} 2>/dev/null | git -C "$wt" patch-id --stable 2>/dev/null) || ids=''
  awk -v id="$own" '$1 == id { found = 1 } END { exit !found }' <<< "$ids"
}

# The forge's stacks of pull requests, in which each goes into the branch of
# the one below it, and the forge moves each into the default branch as the
# one below it merges (stack.sh). Only a forge whose FORGE_STACKS is 1 is
# asked: GitLab makes none, and refuses each way. The pull request is the
# URL's, and the forge's answer goes into the file given. Each way first
# empties the results it sets and FORGE_STACK_WHY, and fails with why in
# FORGE_STACK_WHY, as when the URL is not a pull request on the forge, or
# the forge cannot be asked or answers with an error:
#   of       FORGE_STACK is the number of the stack the pull request is in, as
#            the forge gives it, or empty when it is in none, and FORGE_BASE
#            the branch it goes into.
#   below    the newest pull request from the branch given, in any state, in
#            the pull request's repo: the one below it. FORGE_BELOW is a line
#            of its number, its URL, its state, open or closed, when it
#            merged, or - while it has not, the branch it goes into, and its
#            stack's number, or - when it is in none, a space between each,
#            or empty when the branch has none.
#   add      the pull request goes on top of the stack of the one below, given
#            by its number and its stack's, or in a new stack with it when
#            that one's stack is -. FORGE_STACK is the stack's number, as the
#            forge gives it, else the one given. FORGE_STACK_REFUSED is 1
#            when the forge would not stack it, as where stacks are not turned
#            on for the repo, or the one below was closed, and 0 when it
#            failed otherwise, as when the forge could not be asked.
#   unstack  every pull request that has not merged is taken off the stack
#            given, as the forge has no call for one alone. FORGE_STACK_KEPT
#            is the link of each it left in the stack, a line each, as one
#            queued to merge, or empty.
#   forge_stacks of <a file for the forge's answer> <URL>
#   forge_stacks below <a file for the forge's answer> <URL> <branch>
#   forge_stacks add <a file for the forge's answer> <URL> <the number of the one below> <its stack's number, or ->
#   forge_stacks unstack <a file for the forge's answer> <URL> <the stack's number>
forge_stacks() { "${FORGE}_stacks" "$@"; }

# Whether the forge's tool, FORGE_CLI, is signed in to the forge, for the
# worktrees given: on GitHub, to GitHub, whatever they are, and on GitLab, to
# each host their origins name. It fails with 1 when it is not, with why in
# FORGE_WHY, in the tool's own words, and the command that signs it in in
# FORGE_SIGN_IN_WITH, when that is not FORGE_LOGIN, as forge_pulls says. It
# fails with 2 when the tool is signed in but the forge is of no use to
# ocnus, with why in FORGE_WHY, as a GitLab of your own older than ocnus
# needs.
#   forge_auth [<worktree>...]
forge_auth() { "${FORGE}_auth" "$@"; }

# The default branch of a worktree's repo on the forge (forge_repo first): it
# sets FORGE_DEFAULT to it, or fails with why in FORGE_WHY, as for a repo the
# forge does not know.
#   forge_default <worktree>
forge_default() { "${FORGE}_default" "$@"; }

# The newest pull request from a branch of a worktree's repo on the forge, in
# any state, or with open only an open one: it sets FORGE_URL to its URL, or
# to empty when the branch has none, and fails with why in FORGE_WHY.
#   forge_newest <worktree> <branch> [open]
forge_newest() { "${FORGE}_newest" "$@"; }

# Open a pull request from a branch of a worktree's repo into the base branch
# given, with the title given and the description in the file given, never as
# a draft. When the branch has an open pull request already (forge_newest with
# open), it updates that one's title, description and base instead, so that a
# branch never has two. It sets FORGE_URL to the pull request's URL, or fails
# with why in FORGE_WHY, in the forge's tool's own words.
#   forge_open <worktree> <base> <head> <title> <a file with the description>
forge_open() { "${FORGE}_open" "$@"; }

# A pull request as one line of JSON on stdout, the same shape on every forge:
#   {"url":"<URL>","title":"<title>","body":"<description>","base":"<branch>",
#    "head":"<branch>","state":"open|merged|closed","conflict":true|false,
#    "commits":["<sha>",...]}
# conflict is true for an open one the forge says is in conflict with its
# base, and commits are its commits, oldest first. It prints nothing and fails
# with why in FORGE_WHY, as for a URL that is not a pull request on the forge.
#   forge_view <URL>
forge_view() { "${FORGE}_view" "$@"; }

# A pull request's diff, on stdout, or it fails with why in FORGE_WHY.
#   forge_diff <URL>
forge_diff() { "${FORGE}_diff" "$@"; }

# The most lines of a failed check's log that forge_checks gives: its last.
FORGE_LOG_LINES=200

# The checks on a pull request's newest commit, as one line of JSON on
# stdout, the same shape on every forge:
#   {"url":"<URL>","head":"<commit>","checks":[{"name":"<name>",
#    "state":"passed|running|failed|skipped","link":"<URL>","log":"<text>"},...]}
# Each is the newest of its name, as forge_pulls counts them, sorted by name:
# on GitHub each check run and status, and on GitLab each job of the head
# pipeline. link is its page, and log, for one that failed, the last
# FORGE_LOG_LINES lines of its log, or what the forge says of it when it has
# no log there, as a check of another app's on GitHub, and empty for any
# other. A pull request with no check on its newest commit has none. It
# prints nothing and fails with why in FORGE_WHY, as for a URL that is not a
# pull request on the forge.
#   forge_checks <URL>
forge_checks() { "${FORGE}_checks" "$@"; }

# Close a pull request without merging it, and never delete its branch. It
# fails with why in FORGE_WHY.
#   forge_close <URL>
forge_close() { "${FORGE}_close" "$@"; }

# --- ocnus forge --------------------------------------------------------------

# What `ocnus forge` takes after it.
TAKES_FORGE='github or gitlab, or nothing to say which is set (--json for programs)'
FORGE_USAGE="usage: ocnus forge [--json | github | gitlab]: it takes $TAKES_FORGE"

# ocnus forge [--json | github | gitlab]: say which forge ocnus works on, or
# choose it. --json prints it as one line for programs, with the file it is
# kept in. github and gitlab write "forge" into the settings file with
# settings_write (settings.sh), which leaves the file as it was on a refusal
# or a failure.
cmd_forge() {
  case $# in
    0) forge_show plain ;;
    1)
      case $1 in
        --json) forge_show json ;;
        github | gitlab) forge_set "$1" ;;
        *) die "'$1' is not github or gitlab. ocnus forge takes $TAKES_FORGE." ;;
      esac
      ;;
    *) die "$FORGE_USAGE" ;;
  esac
}

# What a forge is, in a line: the host, what ocnus opens there, and the tool
# it asks with.
#   forge_said <github|gitlab>
forge_said() {
  if [ "$1" = gitlab ]; then
    printf '%s' "ocnus opens and watches merge requests on GitLab, on gitlab.com or a GitLab of your own, with glab, and records each merge you make on GitLab's own page"
  else
    printf '%s' "ocnus opens and watches pull requests on github.com with gh, and records each merge you make there"
  fi
}

# Say which forge ocnus works on: plain, for a person, or json, for programs,
# as {"file":…,"forge":"github"}.
forge_show() {
  need_jq
  settings_check
  if [ "$1" = json ]; then
    printf '{"file":"%s","forge":"%s"}\n' "$(json_str "$SETTINGS")" "$SET_FORGE"
  elif [ "$SET_FORGE" = gitlab ]; then
    say "The forge is GitLab: $(forge_said gitlab). Sign glab in with: glab auth login, and for a GitLab of your own: glab auth login --hostname <its host>"
    say "Go back to GitHub with: ocnus forge github"
  else
    say "The forge is GitHub: $(forge_said github)."
    say "Switch to GitLab, on gitlab.com or a GitLab of your own, with: ocnus forge gitlab"
  fi
}

# The cards that hold the forge where it is, a line each, as "<card> in
# '<space>' <why>": each that waits on its merge (merges_waiting, in
# merges.sh), whose pull requests ocnus's watch asks the forge about, and
# each whose stack is open (stack_cards, in stack.sh), whose branches sit on
# the slice below's pull request there. It fails when the hand-offs cannot be
# read.
forge_held() {
  local sep=$'\x1f' rows space card
  rows=$(merges_waiting) || return 1
  while IFS=$sep read -r space card; do
    [ -n "$card" ] || continue
    printf "%s in '%s' waits on its merge\n" "$card" "$space"
  done <<< "$rows"
  rows=$(stack_cards) || return 1
  while IFS=$sep read -r space card; do
    [ -n "$card" ] || continue
    printf "%s in '%s' is stacked on the slice below, and its stack is open\n" "$card" "$space"
  done <<< "$rows"
}

# Write "forge": "github" or "gitlab" into the settings file, leaving the rest
# of it as it is. A switch is refused, and the file left as it was, while
# forge_held names a card: the watch would ask the new forge about the old
# one's pull requests. Choosing the forge that is set already is no switch.
# With no file yet, the new one starts from the defaults, so that it names
# every profile.
forge_set() {
  local want=$1 held name
  need_jq
  settings_check
  if [ "$want" != "$SET_FORGE" ]; then
    name=$FORGE_NAME
    held=$(forge_held) ||
      die "could not read the hand-offs in $STORE, so the forge is still $name: a switch waits until no card waits on its merge and no stack is open."
    [ -z "$held" ] || die "the forge is still $name, since these cards' ${FORGE_PULL}s are on $name, and ocnus's watch would ask the other forge about them:
$(printf '%s\n' "$held" | sed 's/^/  /')
Switch once each has merged or been closed, and no stack is open."
  fi
  settings_write "$want" '.forge = $v' --arg v "$want" -- settings_value SET_FORGE
  if [ "$want" = gitlab ]; then
    say "The forge is GitLab now: $(forge_said gitlab). Sign glab in with: glab auth login, and for a GitLab of your own: glab auth login --hostname <its host>"
  else
    say "The forge is GitHub now: $(forge_said github)."
  fi
}
