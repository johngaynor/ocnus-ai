# The code host that ocnus asks about pull requests and merges them on, its
# forge. Sourced by cli/ocnus.
#
# The code that watches and merges pull requests (merges.sh and asks.sh),
# records misses and replays them (review.sh), reads the log's pull request
# links (trace.sh), stacks a slice's pull request on the one below it
# (stack.sh), and the `ocnus pr` commands that the skills and prompts open,
# read and close pull requests with (pr.sh) ask the forge through the
# operations here, never the host itself. Each operation is a line that calls the back end of the
# forge FORGE names, <forge>_<operation>, which sets the operation's FORGE_*
# results. GitHub's back end, github.sh, is the only one: another host, such
# as GitLab, is a file of its own beside it, with its own <host>_<operation>
# for each, and a case of its own below for its words.
#
# This file sets only variables as it loads, so that it loads alone, before
# its back end does (case_each_lib_loads_alone, in test/install.sh).

# The forge, set once here: the back end every operation calls.
FORGE=github

# The forge's words, for the messages that name it, its pull requests, its
# command line tool and how to sign in, so that on GitHub each reads as it
# always has:
#   FORGE_NAME      the host, as in "merged on GitHub"
#   FORGE_PULL      what it calls a pull request
#   FORGE_LOGIN     the command that signs its tool in
#   FORGE_CLI       its command line tool
#   FORGE_CLI_URL   where that tool is to be had
#   FORGE_PULL_RE   an extended regular expression that a link to one of its
#                   pull requests matches in any text, for bash's =~ and jq's
#                   match: the links `task asks` and `task log` take from a
#                   hand-off's text (ask_pulls, in asks.sh, and TRACE_PULLS,
#                   in trace.sh)
case "$FORGE" in
  github)
    FORGE_NAME=GitHub
    FORGE_PULL='pull request'
    FORGE_LOGIN='gh auth login'
    FORGE_CLI=gh
    FORGE_CLI_URL=https://cli.github.com
    FORGE_PULL_RE='https?://[A-Za-z0-9.-]+(/[A-Za-z0-9._~-]+)+/pull/[0-9]+'
    ;;
esac

# What the operations set, each one's results as its contract says.
FORGE_REPO='' FORGE_WHY='' FORGE_SIGN_IN=0 FORGE_CALL_WHY='' FORGE_MERGE_WHY=''
FORGE_RETARGET_WHY='' FORGE_PULL_REPO='' FORGE_PULL_NUMBER='' FORGE_MERGE_COMMIT=''
FORGE_STACK='' FORGE_BASE='' FORGE_BELOW='' FORGE_STACK_KEPT='' FORGE_STACK_WHY=''
FORGE_STACK_REFUSED=0 FORGE_DEFAULT='' FORGE_URL=''

# Whether the forge's tool, FORGE_CLI, is on the PATH, so that the forge can
# be asked anything.
#   forge_cli
forge_cli() { "${FORGE}_cli" "$@"; }

# A worktree's repo on the forge, from its origin: it sets FORGE_REPO to
# <owner>/<name>, or fails with why in FORGE_WHY, as for a worktree with no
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
# With merge, it asks what the merge of each needs instead, and an open pull
# request's line is:
#   <key> open <status> <method> <id> <head commit> <URL>
# The status says whether the forge would merge it as it stands: clean, or why
# not, dirty for a conflict, blocked, as for a required check or review,
# behind its base branch, draft, or unknown while the forge works it out. The
# method is the one the forge's merge button would use for the human in its
# repo: merge, squash or rebase. The id and the head commit are what
# forge_merge takes. A call that fails as a whole fails every line it asked
# about, with why in FORGE_CALL_WHY, and FORGE_SIGN_IN is 1 then when the
# forge's tool needs signing in. A repo the forge answers with an error fails
# only its own lines, and a worktree whose origin is not on the forge is not
# asked about.
#   forge_pulls <a folder for the forge's answers> [merge]
forge_pulls() { "${FORGE}_pulls" "$@"; }

# Merge one open pull request, as forge_pulls with merge saw it: by the method
# given, merge, squash or rebase, and only while the commit at its head is
# still the one given, so that a push since is not merged unseen. With
# stacked, it is a pull request in a stack on the forge, merged with every
# open one below it in the stack. It succeeds only once the forge says it has
# merged, and fails with why in FORGE_MERGE_WHY. Nothing is forced past what
# protects the branch, and no auto-merge is turned on.
#   forge_merge <a folder for the forge's answers> <id> <URL> <method> <head commit> [stacked]
forge_merge() { "${FORGE}_merge" "$@"; }

# Move a pull request into another base branch, as the stack pass moves a
# stacked slice's into its default branch once the slice below has merged
# (stack.sh). It fails with why in FORGE_RETARGET_WHY.
#   forge_retarget <URL> <the base branch>
forge_retarget() { "${FORGE}_retarget" "$@"; }

# A link to a pull request on the forge, whole: it sets FORGE_PULL_REPO to
# its repo, <owner>/<name>, and FORGE_PULL_NUMBER to its number, and fails
# for any other text.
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
# worktree in line with it. It prints the ref, and fails for any text that is
# not a link to a pull request on the forge.
#   forge_head_ref <URL>
forge_head_ref() { "${FORGE}_head_ref" "$@"; }

# The forge's stacks of pull requests, in which each goes into the branch of
# the one below it, and the forge moves each into the default branch as the
# one below it merges (stack.sh). The pull request is the URL's, and the
# forge's answer goes into the file given. Each way first empties the results
# it sets and FORGE_STACK_WHY, and fails with why in FORGE_STACK_WHY, as when
# the URL is not a pull request on the forge, or the forge cannot be asked or
# answers with an error:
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

# Whether the forge's tool, FORGE_CLI, is signed in to the forge. It fails
# with why in FORGE_WHY, in the tool's own words.
#   forge_auth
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

# Close a pull request without merging it, and never delete its branch. It
# fails with why in FORGE_WHY.
#   forge_close <URL>
forge_close() { "${FORGE}_close" "$@"; }
