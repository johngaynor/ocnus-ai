# Stacking slices: a slice starts on the slice below's pull request, rather
# than waiting for its merge. Sourced by cli/ocnus.
#
# sdlc-breakdown cuts a card into slices, each a sub-issue of the card, and
# `linear slices` has each slice blocked by the slices of the card it needs.
# Of the slices of its parent that block a slice, done or not, the one that
# itself needs each other one is its slice below, as the one that blocks it
# alone is. A slice waits for the slices that block it to merge, as a card
# waits for every card that blocks it (task.sh, chain.sh). With stacking on,
# the slice below stops holding it once the store has the slice below's
# review hand-off done with next: pr, in the same space: its work has passed
# the review step, and its pull request is about to open, and its branch
# holds the work of each slice it needs, which it waited for or was stacked
# on. Only that blocker stops holding it, when it is not done yet and is past
# its review step. A slice that two or more slices of its parent block, none
# of which needs all the others, has no slice below, since a branch cut from
# one would lack another's work: it waits for them all, with stacking on or
# off. Nor does a slice of its parent that the slice below needs and that is
# past its review step hold it, since the slice below's branch holds its work.
# Any other blocker still holds it. card_branch (task.sh), CHAIN_VERDICTS
# (chain.sh) and LIST_SHAPE (linear.sh) all judge it so, by STACK_BELOW_DEF,
# from the cards stack_past lists.
#
# A slice that starts so is stacked: `task start` cuts each repo's branch
# from the branch of the nearest slice down that has commits of its own in
# the repo, as its task's worktree has it (stack_base_for): the slice
# below's, or, where the slice below has not changed the repo, one further
# down's. A slice opens a pull request only in a repo it changed, so GitHub
# gets the branch of each slice found so, and never that of a slice that did
# not change the repo. A repo no slice below has changed starts from the
# default branch. It records the stack in the stacks table, beside the
# hand-offs: the slice, the slice below, and for each repo the branch its
# branch sits on, its base, the slice whose branch that is, its base slice,
# and the commit it sits on (stack_record), the default branch, on no slice,
# for a repo it started there. So in each repo a slice sits on a slice of its
# own, which may be further down than its slice below, while the card has
# one slice below, which `task stack`, the card list and the chain name.
# Everything that depends on a repo's base, whether that slice has merged,
# the move into the default branch, the link into a stack on GitHub, the
# pull request below that the pr step waits for and one closed below, takes
# the repo's slice. `task stack` reads it, and the list's JSON of `task log`
# gives each card the slice below it from it (stack_below_sql), which the
# card list in Herdr draws the card under. A repo started on the default
# branch is stacked on the branch of the nearest slice down that has come to
# change it, the slice below or one further down, as when the human asks
# that slice for a change in it (stack_adopt): stack_restack takes it, from
# `task restack` or the stack pass's follow, as it takes a change pushed
# below.
#
# Recording the slice below's review hand-off wakes ocnus's watch
# (handoff.sh), which runs while a stacked start is due (stack_due), and
# while a stack is open, whether or not a card waits on its merge
# (stack_open). Each pass
# runs the stack pass (merges.sh): for each card past its review step that it
# has not asked about yet, it asks Linear once for the cards that card blocks,
# notes under merges/ that it asked, and starts each one that is ready through
# chain_start, whether or not the chain is on (stack_starts).
#
# A stacked slice's pull request goes into its base (sdlc-pr), and `task
# restack` brings its branches up to date by a rebase, never a merge
# (stack_restack): its own commits, those after the commit its branch sits
# on, go on top of the newest commit of its base. That is the default branch
# once the merge of the slice the repo sits on is recorded, the slice below
# or one further down, else that slice's branch on GitHub, else its branch
# here. A branch GitHub has already is pushed with
# --force-with-lease, against the commit this machine last saw there, and only
# when that commit is in the branch: the one forced push in ocnus. A pull
# request moved onto the default branch is moved there on the forge too,
# with `gh pr edit --base` on GitHub, or mergeRequestUpdate on GitLab
# (forge_retarget). A repo whose base is the default branch is left alone:
# its pull request is brought up to date as any is, by merging the default
# branch in; but one that a slice below has come
# to change, the slice below or one further down, is stacked on the nearest
# such slice's branch, by the same rebase, of its own commits, and its pull
# request moved there, unless its pull request has merged (stack_adopt). So
# is one on the branch of a slice further down than the slice below, onto the
# branch of a nearer slice once that slice has come to change it, so that a
# repo only ever moves up; its pull request, where it is in a stack on GitHub,
# is taken off that stack once its branch is pushed there (stack_unlink),
# while GitHub has it going into the branch it sits on. A
# rebase that conflicts stops there, under
# way, for whoever ran `task restack` to settle, and the stacks table holds
# what it was rebasing onto and the lease (stack_hold): once it is settled,
# `task restack` again pushes it with that lease and records it.
#
# Once the merge of a slice a repo sits on is recorded, the slice below or one
# further down, the stack pass does the same for each stacked card that waits
# on its merge (stack_move), each repo on that slice's branch, but only in clean
# worktrees whose agent is not at work, and never in one whose rebase is left
# to settle. A rebase that conflicts there, or a push GitHub refuses, leaves
# the worktree as it was and wakes the agent once.
#
# Until a slice has merged, the stack pass brings each change pushed to its
# branch into every slice above it that sits on it in that repo, at the end
# of each pass, the slice below first, whatever step each is in, and stacks
# each repo started on the default branch that a slice below has come to
# change (stack_follow): by the same rebase, in clean worktrees whose agent is not
# at work, and never in one whose rebase is left to settle. An agent at work
# takes the change with the
# `task restack` its step begins with (the sdlc skills). A rebase that
# conflicts leaves the worktree as it was and wakes the agent once, and the
# conflict GitHub then shows wakes it no more (stack_move); a branch GitHub
# has a commit of that the worktree has not, or a push GitHub refuses, leaves
# it as it was and wakes no agent, as it is no conflict with the card's work.
#
# Where the repo lets GitHub stack pull requests, a stacked slice's pull
# request is in a stack on GitHub with the one below it, which GitHub's REST
# API makes (forge_stacks, in forge.sh): while the slice below has not
# merged, the stack pass links each open pull request of a stacked card with
# the one below it, the pull request of the slice its repo sits on, in a new
# stack of the two when that goes into the default branch, or on top of the
# stack that one is in (stack_link). The
# github_stacks table, beside the stacks table, holds each pull request
# linked, of the slice and of the slice below, with its stack's number, and
# the slice at the bottom, whose pull request goes into the default branch,
# gets a row of its own in the stacks table, on the default branch with no
# slice below. Where GitHub refuses, as where stacks are not turned on for the
# repo, a note under merges/ says why (stack_unstacked), and the pull request
# goes into the slice below's branch as with no stack on GitHub. GitHub stacks
# one pull request on each, so a slice's pull request is held back from the
# stack of the one below while a slice above it holds the place, to move off
# it onto that slice's branch (stack_above_moving): it is linked once the
# move has taken that stack apart. Once the pull
# request below merges, GitHub rebases the branch of the one above onto the
# default branch and moves its pull request there itself: the stack pass, and
# `task restack`, take the branch as GitHub pushed it, and record it on the
# default branch, with no rebase, push or `gh pr edit` of their own. A stack
# on GitHub merges only while each branch in it sits on the newest commit of
# the one below, so once the default branch moves ahead, the stack pass
# brings the bottom slice up to date with it by a rebase, pushed with lease,
# as a stacked slice is brought onto its base (stack_move), and each slice
# above follows at the end of the same pass (stack_follow). A merge of a pull
# request higher in the stack merges each one below it too: the watch records
# each card it brought in, and its task is finished once its worktree is in
# line with the head GitHub merged (stack_finish).
#
# GitLab makes no stacks of merge requests that ocnus can link
# (FORGE_STACKS, in forge.sh), so on GitLab every stacked slice's merge
# request goes into the slice below's branch as one in no stack on GitHub
# does: no merge request is linked, and no note says why (stack_link), a
# rebuild takes none off a stack (stack_unlink), and no merge is a stack's
# (stack_finish). Once the slice below's merge is recorded, the stack pass
# rebases the slice's branch onto the default branch, pushes it with lease
# and moves its merge request there with mergeRequestUpdate, unless GitLab
# has moved it there already, as GitLab moves the merge requests into the
# branch of one that merged with its source branch deleted
# (gitlab_retarget, in gitlab.sh). So `task answer`'s merge merges a slice's
# own merge requests alone, never the ones below them.
#
# A pull request closed without merging keeps its slice's branch, and each
# slice built on it asks the human what to do with it. So that the pass's one
# call to GitHub says what became of the pull request below each open stack,
# the stack pass adds the branch each stacked card sits on in each repo, and
# each slice below it sits on there, to the branches that call asks about
# (stack_asks). At the
# end of the pass, the agent of each card with a pull request below it closed
# without merging is woken, once for that pull request and only while it is
# not at work, to stop and ask the human whether to rebuild its slice or to
# cancel it, as the build phase's first message says (stack_closed). The
# closed slice need not wait on its merge for that, as it does not once its
# own agent has stopped. For a slice with a repo right above the closed one,
# rebuild is `task restack --onto-default` (stack_restack): in each repo on a
# slice whose pull request the forge shows closed without merging, its pull
# request is taken off its stack on GitHub, where it is in one
# (stack_unlink), its own commits go onto the default branch, without the
# closed slice's, its branch is pushed, with lease, by the same one forced
# push, and its pull request is moved into the default branch; a repo on a
# slice whose pull request is open keeps that slice's work. Once no repo is
# on a slice's branch, its stack record is dropped, so that it is stacked no
# more. A slice further up stays on the slice below it, and loses
# the closed slice's work once that slice is rebuilt, as any change pushed
# below reaches it (stack_follow). Cancel is the agent's: it closes the
# slice's pull request, keeping its branch, and moves the card to Canceled
# (`linear move <card> canceled`).
#
# A stack goes to another machine as one (handover.sh): a handover of any
# slice hands over every slice of the stack that has not ended (stack_group),
# each with its rows of the stacks tables in its attachment (stack_export),
# which the pickup of any slice records on the other machine
# (stack_import), so that its watch keeps the stack lined up there. This
# machine's watch leaves a stack handed over alone (stack_cards).
#
# Stacking is off unless the settings file says "stack": true (settings.sh),
# which `ocnus stack on` writes. Off, none of it runs: a slice waits for the
# slice below to merge, and the watch starts and moves nothing for a stack.
# `task stack` and `task restack` still read and bring up to date a slice that
# started stacked.

# What `stack` takes after it.
TAKES_STACK='on or off, or nothing to say whether stacking is on (--json for programs)'

# --- the setting ------------------------------------------------------------

# ocnus stack [on|off|--json]: say whether stacking is on, or turn it on or
# off. --json prints it as one line for programs, with the file it is kept
# in, for a Herdr mod. on and off write "stack" into the settings file with
# settings_write (settings.sh): everything is checked before the file is
# touched, and the new file is checked before it takes the old one's place,
# so a refusal or a failure leaves the file as it was.
cmd_stack() {
  local usage="usage: ocnus stack [on|off|--json]: it takes $TAKES_STACK"
  case $# in
    0) stack_show plain ;;
    1)
      case $1 in
        --json) stack_show json ;;
        on) stack_set true ;;
        off) stack_set false ;;
        *) die "'$1' is not on or off. ocnus stack takes $TAKES_STACK." ;;
      esac
      ;;
    *) die "$usage" ;;
  esac
}

# Say whether stacking is on: plain, for a person, or json, for programs.
stack_show() {
  local where=''
  need_jq
  settings_check
  [ "$FORGE_STACKS" != 1 ] || where=", in a stack on $FORGE_NAME with the one below where the repo lets it"
  if [ "$1" = json ]; then
    printf '{"file":"%s","stack":%s}\n' "$(json_str "$SETTINGS")" "$SET_STACK"
  elif [ "$SET_STACK" = true ]; then
    say "Stacking is on: a slice starts once the slice below it has passed its review step, on a branch cut from that slice's branch, without waiting for its merge. Its $FORGE_PULL goes into the slice below's branch$where, and moves into the default branch once the one below has merged."
    say "Turn it off with: ocnus stack off"
  else
    say "Stacking is off: a slice waits for the slice below it to merge, as a card waits for every card that blocks it."
    say "Turn it on with: ocnus stack on"
  fi
}

# Write "stack": true or false into the settings file. With no file yet, the
# new one starts from the defaults, so that it names every profile.
stack_set() {
  local want=$1
  settings_write "$want" '.stack = $on' --argjson on "$want" -- settings_value SET_STACK
  if [ "$want" = true ] && [ "$FORGE_STACKS" = 1 ]; then
    say "Stacking is on now. Once a slice's review step hands on to its $FORGE_PULL, ocnus's watch starts the slice above it, on a branch cut from the slice's branch, puts its $FORGE_PULL in a stack on $FORGE_NAME with the one below where the repo lets it, and has it moved into the default branch once the one below has merged."
  elif [ "$want" = true ]; then
    say "Stacking is on now. Once a slice's review step hands on to its $FORGE_PULL, ocnus's watch starts the slice above it, on a branch cut from the slice's branch, and has its $FORGE_PULL moved into the default branch once the one below has merged."
  else
    say "Stacking is off now. A slice waits for the slice below it to merge. A slice already started on the slice below's branch stays there: bring it up to date with: ocnus task restack <space> <card>"
  fi
}

# --- which blocker is the slice below ---------------------------------------

# The cards past their review step, as one line of JSON: for each space, the
# cards whose review hand-off there is done with next: pr, like
# {"demo":["ABC-101"]}. With stacking off, settings that cannot be read, or
# no store, there are none: {}. So nothing stacks then.
stack_past() {
  local rows
  if ! settings_load 2>/dev/null || [ "$SET_STACK" != true ] || ! have_sqlite || [ ! -e "$STORE" ]; then
    printf '{}\n'
    return 0
  fi
  rows=$(store -separator $'\t' "$STORE" "select distinct space, card from handoffs
    where step = 'review' and status = 'done' and next = 'pr' order by space, card;") || rows=''
  printf '%s\n' "$rows" |
    jq -Rcn '[inputs | select(length > 0) | split("\t") | select(length == 2)]
      | reduce .[] as $r ({}; .[$r[0]] += [$r[1]])' 2>/dev/null || printf '{}\n'
}

# The slice below a slice, by one rule for card_branch, CHAIN_VERDICTS and
# LIST_SHAPE, each of which adds it to its own jq. Given the slices of its
# parent that block the slice, done or not, each as {id, done}, it is the one
# of them that is not done, is one of $past, the cards past their review step,
# and needs each other one, as $needs has the cards that block each card,
# {"ABC-102":["ABC-101"]}. A card $needs does not have is taken to need none.
# It is null when no one of them is that, or more than one is. freed is the
# slices that hold the slice no more: the slice below, and each of them that
# the slice below needs and that is past its review step too, whose work its
# branch holds; none when it has no slice below.
#   [{"id":"ABC-101","done":true},{"id":"ABC-102","done":false}] | below($past; $needs)
STACK_BELOW_DEF='
  def below($past; $needs):
    . as $sib
    | [$sib[] | . as $a
       | select(($a.done | not) and any($past[]; . == $a.id)
           and all($sib[] | select(.id != $a.id); .id as $b | any(($needs[$a.id] // [])[]; . == $b)))
       | .id]
    | if length == 1 then .[0] else null end;
  def freed($past; $needs):
    . as $sib
    | below($past; $needs) as $below
    | if $below == null then []
      else [$below] + [$sib[] | .id as $b
        | select($b != $below and any($past[]; . == $b) and any(($needs[$below] // [])[]; . == $b)) | $b]
      end;'

# Some card IDs, as a JSON list, in words: "ABC-101", or "ABC-101 and ABC-102".
#   stack_ids_said <the card IDs, as a JSON list>
stack_ids_said() {
  jq -r 'if length > 1 then (.[:-1] | join(", ")) + " and " + .[-1] else join("") end' <<< "$1" 2>/dev/null
}

# How many of a card's relations stack_needs reads, and of how many cards.
# A card with more relations than that is taken to need only those read, so
# that a slice it needs among the rest holds the slice above it, as the
# slices beyond the cards read do. The relations are read archived or not,
# as the blockers STACK_BELOW_DEF is given are (CARD_BLOCKERS_READ,
# CHAIN_BLOCKERS_READ and LIST_BLOCKERS_QUERY), since archiving a card
# archives its relations at both ends: a slice that needs a done slice that
# was archived still needs it. A card in Linear's trash is archived too, so
# such a list gives it back, and it is left out, as a card that blocks
# nothing.
STACK_NEEDS_RELATIONS=50
STACK_NEEDS_CARDS=20
STACK_NEEDS_QUERY='query($filter: IssueFilter, $first: Int) {
  issues(first: $first, filter: $filter) {
    nodes { identifier
      inverseRelations(first: '$STACK_NEEDS_RELATIONS', includeArchived: true) { nodes { type issue { identifier trashed } } } }
  }
}'
# The cards that block each of some cards, as $needs is for STACK_BELOW_DEF,
# or a failure, saying why on stderr, when Linear cannot be asked or its
# answer read. It asks Linear once, for no more than STACK_NEEDS_CARDS of
# them, by their IDs (CARDS_NAMED_DEF, in linear.sh), and leaves out an ID
# that is not a card ID.
#   stack_needs <the card IDs, as a JSON list>
stack_needs() {
  local key vars data
  key=$(linear_saved_key) || return 1
  vars=$(jq -c --argjson first "$STACK_NEEDS_CARDS" "$CARDS_NAMED_DEF"'
    [.[] | strings | ascii_upcase | select(test("^[A-Z][A-Z0-9]*-[0-9]+$"))] | unique | .[:$first]
    | select(length > 0)
    | {first: $first, filter: cards_named}' <<< "$1" 2>/dev/null) || return 1
  [ -n "$vars" ] || { printf '{}\n'; return 0; }
  data=$(linear_ask "$key" "$STACK_NEEDS_QUERY" "$vars") || return 1
  printf '%s' "$data" | jq -ce '
    [.issues.nodes[] | select(.identifier | type == "string")
     | {key: .identifier,
        value: [.inverseRelations.nodes[]? | select(.type? == "blocks") | .issue
          | select(type == "object" and .trashed != true) | .identifier | strings]}]
    | from_entries' 2>/dev/null
}

# The slice below of the card card_branch has read, as STACK_BELOW, with it
# taken out of CARD_OPEN with the slices of its parent that the slice below
# needs and that are past their review step, as STACK_BELOW_DEF judges it,
# from the cards that block the card itself and are sub-issues of its parent,
# and the cards past their review step in the space (stack_past). When two or
# more of them block it, Linear is asked what blocks each of those past their
# review step (stack_needs). Nothing when stacking is off, when no blocker is
# open, or when none of them is the slice below: the card is held as before
# then. When Linear cannot be asked, and nothing but the slices it was asked
# about holds the card, STACK_UNASKED says so, for `task start` to stop with
# rather than hold the card, since one of them may be its slice below.
#   stack_below <space> <the card, as linear_card prints it>
STACK_BELOW='' STACK_UNASKED=''
stack_below() {
  local name=$1 found=$2 past freed ask needs='{}' out
  STACK_BELOW='' STACK_UNASKED=''
  [ -n "$CARD_OPEN" ] || return 0
  past=$(stack_past)
  [ "$past" != '{}' ] || return 0
  ask=$(printf '%s' "$found" | jq -c --arg space "$name" --argjson past "$past" '
    ($past[$space] // []) as $done
    | .id as $id | .parent as $parent
    | [if $parent == null then empty else .blockers[]? | select(.of == $id and .parent == $parent) end]
    | if length > 1
      then [.[] | select(.type != "completed" and (.id as $b | any($done[]; . == $b))) | .id]
      else [] end' 2>/dev/null) || ask='[]'
  if [ "$ask" != '[]' ]; then
    if out=$(stack_needs "$ask" 2>&1); then
      needs=${out##*$'\n'}
    elif [ -z "$(printf '%s' "$CARD_OPEN" | jq -c --argjson ask "$ask" \
        '[.[] | select(.id as $id | any($ask[]; . == $id) | not)] | select(length > 0)' 2>/dev/null)" ]; then
      out=$(first_sentence "$out")
      STACK_UNASKED="Linear could not be asked what blocks $(stack_ids_said "$ask"), which tells whether one of them is its slice below${out:+: $out}"
      return 0
    fi
  fi
  freed=$(printf '%s' "$found" | jq -r --arg space "$name" --argjson past "$past" --argjson needs "$needs" \
    "$STACK_BELOW_DEF"'
    ($past[$space] // []) as $done
    | .id as $id | .parent as $parent
    | if $parent == null then empty
      else [.blockers[]? | select(.of == $id and .parent == $parent) | {id, done: (.type == "completed")}]
        | freed($done; $needs) | select(length > 0) | join(" ")
      end' 2>/dev/null) || freed=''
  # The slice below first, then the slices it needs that hold the card no more.
  [[ ${freed%% *} =~ $CARD_RE ]] || return 0
  STACK_BELOW=$(printf '%s' "${freed%% *}" | tr '[:lower:]' '[:upper:]')
  CARD_OPEN=$(printf '%s' "$CARD_OPEN" | jq -c --arg freed "$freed" '
    ($freed | ascii_upcase | split(" ")) as $freed
    | [.[] | select(.id as $id | any($freed[]; . == $id) | not)] | select(length > 0)')
}

# --- the record -------------------------------------------------------------

# Make the stacks table on its first use, in a store that has the hand-offs'
# table too (store_ready). A row is one repo of a stacked slice: the repo, by
# its worktree's folder in the task, the slice below, the base its branch sits
# on, by name, as a pull request names its base, the slice whose branch that
# is, base_slice, and the commit it sits on. The base is the branch of the
# nearest slice down that has commits of its own in the repo (stack_base_for),
# which may be further down than the slice below, or the default branch, where
# base_slice is empty. While a rebase that `task restack` began stops at a
# conflict, for whoever ran it to settle, the row also has the commit it was
# rebasing onto, onto, and the commit GitHub had of the branch then, lease, or
# none when GitHub did not have it (stack_hold). A store made before
# base_slice is given the column, as store_ready gives the hand-offs' table
# one: two at once may both find it missing, and when adding it fails, it is
# there all the same if the other added it. A row from before it has none,
# and is read as sitting on the slice below (stack_slice_sql).
stack_table() {
  store_ready &&
    store "$STORE" 'create table if not exists stacks (
      space text not null, card text not null, repo text not null,
      below text not null, base text not null, sha text not null, at text not null,
      onto text, lease text, base_slice text,
      primary key (space, card, repo));' || return 1
  stack_has_slice && return 0
  store "$STORE" 'alter table stacks add column base_slice text;' && return 0
  stack_has_slice
}

# Whether the stacks table has the base_slice column, which a store made
# before it has not until a stack is recorded in it (stack_table).
stack_has_slice() {
  [ "$(store "$STORE" "select count(*) from pragma_table_info('stacks') where name = 'base_slice';" 2>/dev/null)" = 1 ]
}

# SQL for the slice a row of the stacks table sits on, its base_slice, read
# from the row's columns with the prefix given, such as s., or none: for a
# row from before the column, which has none, the slice below. That is the
# slice its base is wherever its base is not the default branch, as no row
# sat on any other then, and its readers take the slice only there, or for a
# rebase held (stack_slice_of). It is the slice below alone in a store that
# has no base_slice column yet, as one that only reads never adds it.
#   stack_slice_sql [<prefix>]
stack_slice_sql() {
  if stack_has_slice; then
    printf 'coalesce(%sbase_slice, %sbelow)' "${1:-}" "${1:-}"
  else
    printf '%sbelow' "${1:-}"
  fi
}

# SQL for whether the merge of a slice of a space is recorded, 1 or 0: its
# latest hand-off is done with merged next. The slice is given as SQL, such
# as a column of the query it goes in. The hand-offs' table is named with its
# schema, main, so that it reads the same in `task log`, which attaches a
# cost file beside the store. stack_below_of leaves such a slice out of
# those a card waits on, and stack_waits_sql out of the text that names them.
#   stack_merged_slice_sql <space> <the SQL for the slice>
stack_merged_slice_sql() {
  printf "coalesce((select h.status = 'done' and h.next = 'merged' from main.handoffs h
        where h.space = %s and h.card = %s order by h.id desc limit 1), 0)" "$(sql_str "$1")" "$2"
}

# Whether the store has the stacks table, which only a stacked start makes.
stack_has_table() {
  have_sqlite && [ -e "$STORE" ] &&
    [ "$(store "$STORE" "select count(*) from sqlite_master where type = 'table' and name = 'stacks';")" = 1 ]
}

# Make the github_stacks table on its first use, beside the stacks table: a
# row is one repo of a card whose pull request is in a stack on GitHub, as
# the stack pass linked it or found it there (stack_link): the pull
# request's URL, and the number GitHub gives the stack.
stack_links_table() {
  store_ready &&
    store "$STORE" 'create table if not exists github_stacks (
      space text not null, card text not null, repo text not null,
      url text not null, stack integer not null, at text not null,
      primary key (space, card, repo));'
}

# Whether the store has the github_stacks table, which only a link makes.
stack_has_links() {
  have_sqlite && [ -e "$STORE" ] &&
    [ "$(store "$STORE" "select count(*) from sqlite_master where type = 'table' and name = 'github_stacks';")" = 1 ]
}

# Forget the stack of a card, as `task start` does before it records a new
# one, so that a card started again is stacked only as it starts then, and
# its pull requests are in no stack on GitHub that ocnus knows of, with the
# note of the slices it was rebuilt without (stack_dropped).
#   stack_forget <space> <card>
stack_forget() {
  rm -f "$(stack_dropped "$1" "$2")"
  if stack_has_table; then
    store "$STORE" "delete from stacks where space = $(sql_str "$1") and card = $(sql_str "$2");" || return 1
  fi
  if stack_has_links; then
    store "$STORE" "delete from github_stacks where space = $(sql_str "$1") and card = $(sql_str "$2");" || return 1
  fi
  return 0
}

# Record that the pull request of one repo of a card is in a stack on
# GitHub, the stack of the number given, timed now in UTC.
#   stack_link_record <space> <card> <repo> <the pull request's URL> <the stack's number>
stack_link_record() {
  local re='^[0-9]+$'
  [[ $5 =~ $re ]] || return 1
  have_sqlite && stack_links_table &&
    store "$STORE" "insert or replace into github_stacks (space, card, repo, url, stack, at)
      values ($(sql_str "$1"), $(sql_str "$2"), $(sql_str "$3"), $(sql_str "$4"), $5,
        $(sql_str "$(date -u +%Y-%m-%dT%H:%M:%SZ)"));"
}

# The repos of a card whose pull requests are in a stack on GitHub, a line
# each, by name: the repo, the pull request's URL and the stack's number,
# separated by the unit separator. Nothing for a card with none.
#   stack_links <space> <card>
stack_links() {
  stack_has_links || return 0
  store -separator $'\x1f' "$STORE" "select repo, url, stack from github_stacks
    where space = $(sql_str "$1") and card = $(sql_str "$2") order by repo;"
}

# The number of the stack on GitHub that a repo's pull request is in, from
# a card's lines of stack_links, or nothing.
#   stack_link_of <the card's lines of stack_links> <repo>
stack_link_of() { printf '%s\n' "$1" | awk -F $'\x1f' -v r="$2" '$1 == r { print $3; exit }'; }

# The URL of the pull request of a card's repo, while it is in a stack on
# GitHub, else nothing.
#   stack_linked <space> <card> <repo>
stack_linked() {
  stack_has_links || return 0
  store "$STORE" "select url from github_stacks where space = $(sql_str "$1") and card = $(sql_str "$2")
    and repo = $(sql_str "$3");"
}

# Record where one repo's branch of a stacked slice sits, timed now in UTC,
# in place of what was recorded for it before, a rebase left to settle
# included: its base, the slice whose branch that is, empty on the default
# branch, and the commit. The bottom slice of a stack on GitHub has no slice
# below: its below is empty. A row recorded with no base slice given has none,
# and is read as one from before the column (stack_slice_sql).
#   stack_record <space> <card> <the slice below, or nothing> <repo> <base> <commit> [<the base slice, or nothing>]
stack_record() {
  local below="''" slice=NULL
  [ -z "$3" ] || below=$(sql_str "$3")
  [ "$#" -lt 7 ] || slice="'$(printf '%s' "$7" | LC_ALL=C sed "s/'/''/g")'"
  have_sqlite && stack_table &&
    store "$STORE" "insert or replace into stacks (space, card, repo, below, base, sha, at, base_slice)
      values ($(sql_str "$1"), $(sql_str "$2"), $(sql_str "$4"), $below, $(sql_str "$5"),
        $(sql_str "$6"), $(sql_str "$(date -u +%Y-%m-%dT%H:%M:%SZ)"), $slice);"
}

# The stack of a card, a line for each repo, by name: the repo, the slice
# below, the base, the commit, when it was recorded, the onto and lease of a
# rebase left to settle, or nothing for them, and the slice the repo sits on
# (stack_slice_sql), separated by the unit separator. Nothing for a card that
# is not stacked. A reader takes the slice only as stack_slice_of says.
#   stack_rows <space> <card>
stack_rows() {
  stack_has_table || return 0
  store -separator $'\x1f' "$STORE" "select repo, below, base, sha, at, coalesce(onto, ''), coalesce(lease, ''),
      coalesce($(stack_slice_sql), '')
    from stacks where space = $(sql_str "$1") and card = $(sql_str "$2") order by repo;"
}

# The slice a repo of a stacked card sits on, from its stacks row, printed:
# the row's slice, where its base is not the default branch, or where a
# rebase held there is the start of its stacking on that slice (stack_adopt);
# else nothing, as for a repo on its default branch, whose row may still name
# a slice from before the column (stack_slice_sql).
#   stack_slice_of <default branch> <base> <onto> <the row's slice>
stack_slice_of() {
  if [ "$2" != "$1" ] || [ -n "$3" ]; then printf '%s\n' "$4"; fi
}

# The slices of the stack a card is in, one ID per line, the bottom first:
# the card, and each card the stacks table links to it through a slice
# below or a slice a repo sits on (stack_slice_sql), down and up, in turn,
# whose run here has not ended, done with
# merged next, nor been handed over, as the card's latest row says. A slice
# that has ended links nothing, so two stacks that once met at a slice that
# has merged since are two stacks. Each comes after the slice below it, and
# slices as high as each other in the order of their IDs. The bottom slice
# of a stack on GitHub has a row of its own, with no slice below, and one
# that is not on GitHub has none, as it is only the slice below another. A
# card in no stack is a stack of one: it prints the card alone, as it does
# for a card that has ended or was handed over. It fails when the store
# cannot be read. Task handover hands such a stack over as one, and task
# pickup picks it up as one (handover.sh).
#   stack_group <space> <card ID, in upper case>
stack_group() {
  local name=$1 card=$2 s c out=''
  if stack_has_table; then
    s=$(sql_str "$name") c=$(sql_str "$card")
    out=$(store "$STORE" "with recursive
        latest as (
          select card, step, status, coalesce(next, '') as next from (
            select card, step, status, next,
              row_number() over (partition by card order by id desc) as nth
            from handoffs where space = $s)
          where nth = 1),
        gone as (
          select card from latest where step = 'handover' or (status = 'done' and next = 'merged')),
        edges as (
          select distinct card, below from stacks where space = $s and below <> ''
          union
          select card, $(stack_slice_sql) from stacks where space = $s and $(stack_slice_sql) <> ''),
        links (a, b) as (
          select card, below from edges union select below, card from edges),
        grp (card) as (
          select $c where $c not in (select card from gone)
          union
          select l.b from links l join grp g on l.a = g.card where l.b not in (select card from gone)),
        depth (card, n) as (
          select g.card, 0 from grp g
          where not exists (select 1 from edges e join grp h on h.card = e.below where e.card = g.card)
          union
          select e.card, d.n + 1 from edges e join depth d on e.below = d.card join grp g on g.card = e.card
          where d.n < 50)
      select card from depth group by card order by max(n), card;") || return 1
  fi
  if [ -n "$out" ]; then printf '%s\n' "$out"; else printf '%s\n' "$card"; fi
}

# A card's part of the stack it is in, as one line of JSON, for the
# attachment a handover writes (handover.sh), and each hand-off of a slice
# (holder_sync, in linear-holder.sh): cards, the IDs of the slices
# given, the stack as stack_group lists it, which the pickup picks up as
# one; rows, the card's rows of the stacks table, each as {repo, below,
# base, sha, at, onto, lease, base_slice}, onto and lease null but while a
# rebase is left to settle, and base_slice the slice the repo sits on, null
# for a row from before the column, and left out by a store that has none;
# links, its rows of the github_stacks table, each as {repo, url, stack};
# and merged, for each slice below or slice sat on that a row names whose
# merge is recorded here, {card, row}, that merge as log_export gives it
# (linear-holder.sh), for this machine, named $4. A row keeps naming its
# slice below once that has merged, and the stack pass, task stack and the
# card list tell a merged slice below by its merge in the store
# (chain_merged), so the pickup records it there too (stack_merged_sql), or
# the machine it goes to would take the slice for one still below the card.
# It fails when the store cannot be read.
#   stack_export <space> <card ID, in upper case> <the slices of its stack, one ID per line> <this machine's name>
stack_export() {
  local s c rows='[]' links='[]' merged='[]' b='' row='' slice=''
  s=$(sql_str "$1") c=$(sql_str "$2")
  if stack_has_table; then
    ! stack_has_slice || slice=", 'base_slice', base_slice"
    rows=$(store "$STORE" "select coalesce(json_group_array(json_object('repo', repo, 'below', below,
        'base', base, 'sha', sha, 'at', at, 'onto', onto, 'lease', lease$slice)), '[]')
      from (select * from stacks where space = $s and card = $c order by repo);") || return 1
    while IFS= read -r b; do
      [ -n "$b" ] && chain_merged "$1" "$b" || continue
      row=$(log_export "$1" "$b" "$4" | jq -c 'last // empty') && [ -n "$row" ] || return 1
      merged=$(jq -c --arg b "$b" --argjson row "$row" '. + [{card: $b, row: $row}]' <<< "$merged") || return 1
    done < <(jq -r '[.[] | .below, .base_slice | select(. != null and . != "")] | unique | .[]' <<< "${rows:-[]}")
  fi
  if stack_has_links; then
    links=$(store "$STORE" "select coalesce(json_group_array(json_object('repo', repo, 'url', url, 'stack', stack)), '[]')
      from (select * from github_stacks where space = $s and card = $c order by repo);") || return 1
  fi
  jq -Rsc --argjson rows "${rows:-[]}" --argjson links "${links:-[]}" --argjson merged "$merged" \
    '{cards: (split("\n") | map(select(length > 0))), rows: $rows, links: $links, merged: $merged}' <<< "$3"
}

# The statements that record here the merge of each slice below that a
# card's part of a stack carries (stack_export's merged), as log_import_sql
# adds a card's rows (linear-holder.sh), each once, with --lacking, since
# each is a part of its slice's log, for this machine, named
# $3: task pickup runs them in the transaction that adds the slices' logs
# (handover.sh). It prints nothing for a part with none, and fails, having
# printed nothing, when one is not a merge ocnus can read: a card that is
# no card ID, or a row that is not done with merged next, or does not say
# where it was first recorded.
#   stack_merged_sql <space> <the card's part of the stack, as JSON> <this machine's name>
stack_merged_sql() {
  local name=$1 part=$2 me=$3 items='' item='' b='' row='' sql=''
  items=$(jq -c '.merged // [] | if type == "array" then .[] else error("not a list") end
    | if type == "object" and (.card | type) == "string" and (.row | type) == "object"
        and .row.status == "done" and .row.next == "merged"
        and (.row.origin | type) == "string" and (.row.origin | length) > 0 and (.row.id | type) == "number"
      then [.card, (.row | tojson)] else error("not a merge") end' <<< "$part" 2>/dev/null) || return 1
  while IFS= read -r item; do
    [ -n "$item" ] || continue
    b=$(jq -r '.[0]' <<< "$item") row=$(jq -r '.[1]' <<< "$item")
    [[ $b =~ $CARD_RE ]] && [ "$b" = "$(printf '%s' "$b" | tr '[:lower:]' '[:upper:]')" ] || return 1
    sql=$sql$(log_import_sql "$name" "$b" "[$row]" "$me" --lacking)$'\n'
  done <<< "$items"
  printf '%s' "$sql"
}

# Record a card's part of a stack, as a handover's attachment carries it
# (stack_export), in place of any record of the card's stack here
# (stack_forget): each row as a stacked start records it (stack_record),
# with a rebase left to settle (stack_hold), and each pull request in a
# stack on GitHub (stack_link_record), so that ocnus's watch here keeps the
# stack lined up from then on (stack_follow), and task stack shows it as the
# machine it came from did. Task pickup records it once the card is held
# here (handover.sh). It fails, having recorded nothing, when the record is
# not one ocnus can read, as one whose repo is not a folder's name or
# whose base is no branch's, and
# when the store cannot be written.
#   stack_import <space> <card ID, in upper case> <the card's part of the stack, as JSON>
STACK_HEX_RE='^[0123456789abcdef]+$'
stack_import() {
  local name=$1 card=$2 part=$3 sep=$'\x1f' rows links repo below base sha onto lease slice url num
  # A row with no base_slice, from before the column, gives - for it, which
  # no card ID is, so that it is recorded with none and read as before.
  rows=$(jq -r '.rows | if type == "array" then .[] else error("not a list") end
    | [.repo, .below, .base, .sha, (.onto // ""), (.lease // ""), (.base_slice // "-")]
    | map(. // "" | tostring) | join("\u001f")' \
    <<< "$part" 2>/dev/null) || return 1
  links=$(jq -r '.links // [] | if type == "array" then .[] else error("not a list") end
    | [.repo, .url, .stack] | map(. // "" | tostring) | join("\u001f")' <<< "$part" 2>/dev/null) || return 1
  # All of it is read before anything is recorded.
  while IFS=$sep read -r repo below base sha onto lease slice; do
    [ -n "$repo" ] || continue
    case $repo in . | .. | */*) return 1 ;; esac
    case $base in -*) return 1 ;; esac
    { [ -z "$below" ] || [[ $below =~ $CARD_RE ]]; } && [[ $sha =~ $STACK_HEX_RE ]] &&
      { [ -z "$slice" ] || [ "$slice" = - ] || [[ $slice =~ $CARD_RE ]]; } &&
      git check-ref-format "refs/heads/$base" 2>/dev/null || return 1
    { [ -z "$onto" ] || [[ $onto =~ $STACK_HEX_RE ]]; } && { [ -z "$lease" ] || [[ $lease =~ $STACK_HEX_RE ]]; } || return 1
  done <<< "$rows"
  while IFS=$sep read -r repo url num; do
    [ -n "$repo" ] || continue
    case $repo in . | .. | */*) return 1 ;; esac
    [ -n "$url" ] && [[ $num =~ ^[0123456789]+$ ]] || return 1
  done <<< "$links"
  stack_table || return 1
  stack_forget "$name" "$card" || return 1
  while IFS=$sep read -r repo below base sha onto lease slice; do
    [ -n "$repo" ] || continue
    if [ "$slice" = - ]; then
      stack_record "$name" "$card" "$below" "$repo" "$base" "$sha" || return 1
    else
      stack_record "$name" "$card" "$below" "$repo" "$base" "$sha" "$slice" || return 1
    fi
    [ -z "$onto" ] || stack_hold "$name" "$card" "$repo" "$onto" "$lease" || return 1
  done <<< "$rows"
  while IFS=$sep read -r repo url num; do
    [ -n "$repo" ] || continue
    stack_link_record "$name" "$card" "$repo" "$url" "$num" || return 1
  done <<< "$links"
}

# SQL for the slice below of a card of a space, which the list's JSON of
# `task log` gives each card as its below (log_cards, in handoff.sh), so that
# the card list in Herdr can draw a card under the card it is built on: the
# below of the card's rows that name one, as `task stack` says it, else null,
# for a card that is not stacked and for the bottom slice of a stack on
# GitHub, whose rows name none. It is plain null when the store has no stacks
# table, since the log never makes a table: it reads a store it cannot write
# too. The table is named with its schema, main, as the log names the
# sessions table, beside the cost file it attaches.
#   stack_below_sql <space> <the SQL for the card>
stack_below_sql() {
  if stack_has_table; then
    printf "(select nullif(max(below), '') from main.stacks where space = %s and card = %s)" "$(sql_str "$1")" "$2"
  else
    printf 'null'
  fi
}

# SQL for the pull requests a stacked slice's pr step waits for, as the log
# names them (log_view, in handoff.sh) and gives the card list a Waiting
# card's waits (cards_sql): the slice each repo of the card sits on
# (stack_slice_sql), leaving out a repo on its default branch, whose slice is
# empty, and one whose slice's merge is recorded (stack_merged_slice_sql), as
# stack_below_of leaves it out. Where every repo left sits on one slice, it
# is that slice's pull request, as ABC-102's pull request; else each repo's,
# in the order of the repos' names, as ABC-102's pull request in api and
# ABC-101's in web, or ABC-102's pull request in api, ABC-102's in docs and
# ABC-101's in web. A card with no repo left, as once the slices below have
# merged and its repos moved to the default branch, names the slice below
# instead (stack_below_sql), as stack_below_of always keeps it, so that a
# wait that has ended keeps the name it had. It is null when the stacks
# table names no slice below either, and plain null when the store has no
# stacks table, as stack_below_sql is.
#   stack_waits_sql <space> <the SQL for the card>
stack_waits_sql() {
  local slice='' merged=''
  if stack_has_table; then
    slice=$(stack_slice_sql s.)
    merged=$(stack_merged_slice_sql "$1" "$slice")
    printf "coalesce((select case when count(distinct slice) = 1 then max(slice) || '''s pull request'
          else max(case when n = total then said end) end
        from (select slice, n, total,
            group_concat(case when n = 1 then slice || '''s pull request in '
                when n = total then ' and ' || slice || '''s in '
                else ', ' || slice || '''s in ' end || repo, '')
              over (order by n rows between unbounded preceding and current row) as said
          from (select repo, slice, row_number() over (order by repo) as n, count(*) over () as total
            from (select s.repo as repo, %s as slice from main.stacks s
              where s.space = %s and s.card = %s and %s <> '' and %s = 0)))),
        %s || '''s pull request')" \
      "$slice" "$(sql_str "$1")" "$2" "$slice" "$merged" "$(stack_below_sql "$1" "$2")"
  else
    printf 'null'
  fi
}

# Note that the rebase of one repo of a stacked slice stopped at a conflict,
# left for whoever ran `task restack` to settle: the commit it rebases onto,
# and the commit GitHub had of the branch before it, or none. With no commit
# to rebase onto, the note is taken away. With a slice given, as for a repo
# on its default branch being stacked on that slice's branch (stack_adopt),
# the row names that slice too, while its base stays the default branch. With
# - for the slice, the row names none any more, as once such an adoption is
# aborted and the repo is on its default branch alone again.
#   stack_hold <space> <card> <repo> <onto> <lease> [<slice>, or -]
stack_hold() {
  local slice=''
  [ -z "${6:-}" ] || slice=", base_slice = $(sql_str "$6")"
  [ "${6:-}" != - ] || slice=', base_slice = null'
  store "$STORE" "update stacks set onto = nullif($(sql_str "$4"), ''), lease = nullif($(sql_str "$5"), '')$slice
    where space = $(sql_str "$1") and card = $(sql_str "$2") and repo = $(sql_str "$3");"
}

# Record that one repo of a card is to sit on its default branch, at the
# commit it was recorded on, with no rebase left to settle: how its rebuild
# begins (stack_restack). The row still names the slice it sat on, which it
# is being rebuilt without, until the rebuild is recorded.
#   stack_onto_default <space> <card> <repo> <default branch>
stack_onto_default() {
  store "$STORE" "update stacks set base = $(sql_str "$4"), onto = null, lease = null
    where space = $(sql_str "$1") and card = $(sql_str "$2") and repo = $(sql_str "$3");"
}

# Whether a repo of a card is being rebuilt on its default branch, as `task
# restack --onto-default` leaves it until its branch is rebased, pushed and
# recorded there: it has a slice below, is recorded on its default branch,
# with its pull request in no stack on GitHub, at a commit the default branch
# does not hold, the commit of the slice below's branch it sat on. A repo that
# moved onto the default branch once the slice below merged, or that was cut
# from it, is recorded at a commit of the default branch.
#   stack_rebuilding <worktree> <default branch> <the slice below> <base> <commit> <its pull request in a stack on GitHub, or nothing>
stack_rebuilding() {
  local ref=refs/remotes/origin/$2
  [ -n "$3" ] && [ "$4" = "$2" ] && [ -z "$6" ] || return 1
  git -C "$1" cat-file -e "$5^{commit}" 2>/dev/null || return 1
  resolves "$1" "$ref" || ref=refs/heads/$2
  ! git -C "$1" merge-base --is-ancestor "$5" "$ref" 2>/dev/null
}

# The default branch of a worktree's repo, by name, as a pull request names
# its base: main where base_ref finds origin/main.
#   stack_default <worktree>
stack_default() {
  local ref
  ref=$(base_ref "$1" 2>/dev/null) || ref=''
  printf '%s\n' "${ref#origin/}"
}

# ocnus task stack <space> <card> [--json]: what the stack of a card's task
# is, from the stacks table: the slice below, and for each repo the base its
# branch sits on, the slice whose branch that is, and the commit. A repo sits
# on the nearest slice down that has commits of its own there, which may be
# further down than the slice below, or on its default branch, on no slice,
# where its JSON's slice is null. A repo whose pull request is in a stack on
# GitHub says so, and has its stack's number in its JSON. The slice at the
# bottom of a stack on GitHub has no slice below, its base is the default
# branch, and its JSON's below is null. A card that is not stacked says so,
# and its JSON has no slice below and no repos:
#   {"space":"demo","card":"ABC-103","below":"ABC-102",
#    "repos":[{"repo":"api","base":"feat/abc-102-second-slice","slice":"ABC-102","commit":"<sha>","stack":3},
#             {"repo":"web","base":"feat/abc-101-first-slice","slice":"ABC-101","commit":"<sha>"}]}
# It reads, and changes nothing.
task_stack() {
  local name=${1:-} card=${2:-} json=0 rows sep=$'\x1f' repo below base sha at onto held slice items='' under='' links stack
  local dir tdir='' default lines=() said
  local usage='usage: ocnus task stack <space> <card> [--json]'
  [ "$#" -ge 2 ] && [ "$#" -le 3 ] || die "$usage"
  case ${3:-} in
    '') ;;
    --json) json=1 ;;
    *) die "unknown option for task stack: $3. Usage: ocnus task stack $name $card [--json]" ;;
  esac
  dir=$(space_dir "$name")
  [[ $card =~ $CARD_RE ]] || die "'$card' is not a card ID like ABC-122. Usage: ocnus task stack $name <card> [--json]"
  card=$(printf '%s' "$card" | tr '[:lower:]' '[:upper:]')
  have_sqlite || die "$SQLITE is not installed, so no stack is recorded on this machine."
  rows=$(stack_rows "$name" "$card") || die "could not read the stacks in $STORE. It may not be ocnus's store."
  # A forge that makes no stacks, as GitLab, has none to name.
  links=''
  if [ "$FORGE_STACKS" = 1 ]; then
    links=$(stack_links "$name" "$card") || die "could not read the stacks on $FORGE_NAME in $STORE. It may not be ocnus's store."
  fi
  # The task's worktrees tell a repo on its default branch, whose row may
  # still name a slice from before the column; with no task here, the row's
  # slice is taken as it is.
  [ -z "$rows" ] || tdir=$(task_folder "$dir" "$card" 2>/dev/null) || tdir=''
  # The slice below, kept apart: read empties its variables at the end.
  while IFS=$sep read -r repo below base sha at onto held slice; do
    [ -n "$repo" ] || continue
    under=$below
    if [ -n "$tdir" ] && [ -e "$tdir/$repo/.git" ]; then
      default=$(stack_default "$tdir/$repo")
      slice=$(stack_slice_of "$default" "$base" '' "$slice")
    fi
    stack=$(stack_link_of "$links" "$repo")
    items="$items${items:+,}{\"repo\":\"$(json_str "$repo")\",\"base\":\"$(json_str "$base")\",\"slice\":$(if [ -n "$slice" ]; then printf '"%s"' "$(json_str "$slice")"; else printf null; fi),\"commit\":\"$(json_str "$sha")\"${stack:+,\"stack\":$stack}}"
    said=''
    [ -z "$slice" ] || said=", $slice's branch"
    lines+=("$(printf '  %-10s %s at %s%s%s' "$repo" "$base" "${sha:0:12}" "$said" "${stack:+, in a stack on $FORGE_NAME}")")
  done <<< "$rows"
  if [ "$json" = 1 ]; then
    printf '{"space":"%s","card":"%s","below":%s,"repos":[%s]}\n' "$(json_str "$name")" "$card" \
      "$(if [ -n "$items" ] && [ -n "$under" ]; then printf '"%s"' "$(json_str "$under")"; else printf null; fi)" "$items"
    return 0
  fi
  if [ -z "$items" ]; then
    say "$card is not stacked: each repo's branch was cut from its default branch, so its ${FORGE_PULL}s go into the default branch."
    return 0
  fi
  if [ -n "$under" ]; then
    say "$card is stacked on $under. Each repo's branch sits on its base, the branch of the nearest slice down that has work of its own there, or the default branch, and its $FORGE_PULL goes into it:"
  else
    say "$card's $FORGE_PULL is at the bottom of a stack on $FORGE_NAME: its branch sits on its default branch, and is brought up to date with it by a rebase, as a stack on $FORGE_NAME merges only once each branch in it sits on the newest commit of the one below:"
  fi
  for said in ${lines[@]+"${lines[@]}"}; do printf '%s\n' "$said"; done
}

# --- the card list ----------------------------------------------------------

# How each card of a space stands in its stack, for `task ls --json`
# (task.sh), which the card list shows, as one line of JSON keyed by card:
#   {"ABC-102":{"below":"ABC-101","inGitHubStack":true,"changeComing":false,"canMerge":false}}
# A card is in a stack while it has a row in the stacks table, or is the
# slice below a card that has, and its merge is not recorded. Each says:
#   - below: the slice it is built on, while that slice's merge is not
#     recorded, else null, as for the slice at the bottom of a stack.
#   - inGitHubStack: true while github_stacks has its pull request
#     (stack_link), false once GitHub would not stack it, as its .unstacked
#     note says (stack_unstacked), and null while neither is known, as before
#     it has a pull request, and always on a forge that makes no stacks, as
#     GitLab (FORGE_STACKS).
#   - changeComing: true while a change below has not reached it yet: in a
#     repo still on a slice's branch, the slice below's or one further down,
#     that branch, as stack_restack takes it, on GitHub as last fetched or
#     else here, has a commit the commit recorded does not hold; or that
#     slice has merged, and the repo is still to move onto its default
#     branch; or, in a repo on its default branch, a slice below, the slice
#     below or one further down, has come to change it, so that it is to be
#     stacked on that slice's branch (stack_adopt), or its rebase there is
#     left to settle, while the card is not being rebuilt.
#   - canMerge: true for the lowest open pull request of its stack: the card
#     waits on its merge (merges_waiting), has no slice below whose merge is
#     not recorded, and each repo's pull request goes into its default
#     branch, as the record says, and ocnus's watch last saw its pull
#     requests open, ready to merge or not, and none closed without merging.
#     A card with no pull request yet, as when its pr step asks the human
#     something before its first push, is not one, nor is a slice above one
#     whose pull request was closed without merging, as it is on that
#     slice's branch until it is rebuilt.
# It reads, and changes nothing. With no stacks table, or a store it cannot
# read, it prints {}.
#   stack_fields <space> <the space's folder>
stack_fields() {
  local name=$1 dir=$2 sep=$'\x1f' rows latest cards card repo below base sha line under unmerged
  local members=() tdir wt default tip at seen coming ondefault can github onto building slice out='' open
  if ! stack_has_table; then
    printf '{}\n'
    return 0
  fi
  rows=$(store -separator "$sep" "$STORE" "select card, repo, below, base, sha, coalesce(onto, ''),
      coalesce($(stack_slice_sql), '') from stacks
    where space = $(sql_str "$name") order by card, repo;") || { printf '{}\n'; return 0; }
  # Each card's latest hand-off in the space: the card, its step, its status
  # and its next.
  latest=$(store -separator "$sep" "$STORE" "select card, step, status, coalesce(next, '') from (
      select card, step, status, next, row_number() over (partition by card order by id desc) as nth
      from handoffs where space = $(sql_str "$name"))
    where nth = 1;") || latest=''
  # The cards in a stack: each with a row, the slice below each, and each
  # slice a repo of one sits on.
  cards=$(printf '%s\n' "$rows" | awk -F "$sep" 'NF >= 3 { print $1; if ($3 != "") print $3; if ($7 != "") print $7 }' | sort -u)
  while IFS= read -r card; do
    [ -n "$card" ] || continue
    stack_fields_merged "$latest" "$card" || members+=("$card")
  done <<< "$cards"
  for card in ${members[@]+"${members[@]}"}; do
    under=$(printf '%s\n' "$rows" | awk -F "$sep" -v c="$card" '$1 == c && $3 != "" { print $3; exit }')
    unmerged=0
    [ -z "$under" ] || stack_fields_merged "$latest" "$under" || unmerged=1
    # Whether the card's stack is open, as stack_cards tells it: its slice
    # below, or a slice a repo of it sits on, has not merged.
    open=$unmerged
    if [ "$open" = 0 ]; then
      while IFS=$sep read -r at repo below base sha onto slice; do
        [ "$at" = "$card" ] && [ -n "$slice" ] || continue
        stack_fields_merged "$latest" "$slice" || { open=1; break; }
      done <<< "$rows"
    fi
    github=null
    if [ "$FORGE_STACKS" = 1 ] && [ -n "$(stack_links "$name" "$card" 2>/dev/null)" ]; then
      github=true
    elif [ "$FORGE_STACKS" = 1 ] && [ -s "$(stack_unstacked "$name" "$card")" ]; then
      github=false
    fi
    tdir=$(task_folder "$dir" "$card" 2>/dev/null) || tdir=''
    coming=false ondefault=1 building=0
    [ -z "$tdir" ] || ! stack_rebuilds "$name" "$card" "$tdir" "$(stack_rows "$name" "$card" 2>/dev/null)" || building=1
    while IFS=$sep read -r at repo below base sha onto slice; do
      [ "$at" = "$card" ] || continue
      wt=$tdir/$repo
      if [ -z "$tdir" ] || [ ! -e "$wt/.git" ]; then
        ondefault=0
        continue
      fi
      default=$(stack_default "$wt")
      if [ "$base" = "$default" ]; then
        # A repo on its default branch that a slice below has come to change
        # is to be stacked on that slice's branch, or is being so.
        if [ "$open" = 1 ] && [ "$building" = 0 ] && [ -n "$below" ] &&
          [ -z "$(stack_linked "$name" "$card" "$repo" 2>/dev/null)" ] &&
          { [ -n "$onto" ] || stack_adopt "$name" "$dir" "$below" "$repo" "$wt" "$sha" "$card" >/dev/null; }; then
          coming=true
        fi
        continue
      fi
      ondefault=0
      [ -n "$below" ] && [ -n "$slice" ] || continue
      # Whether the slice the repo sits on has merged, the slice below or
      # one further down.
      if stack_fields_merged "$latest" "$slice"; then
        coming=true
        continue
      fi
      # One on the branch of a slice further down than the slice below,
      # which a nearer slice has come to change, is to move onto that
      # slice's branch, off its stack on GitHub where it is in one.
      if [ "$slice" != "$below" ] && [ "$building" = 0 ] && [ -z "$onto" ] &&
        stack_adopt "$name" "$dir" "$below" "$repo" "$wt" "$sha" "$card" "$slice" >/dev/null; then
        coming=true
        continue
      fi
      tip=$(git -C "$wt" rev-parse -q --verify "refs/remotes/origin/$base^{commit}" 2>/dev/null) ||
        tip=$(git -C "$wt" rev-parse -q --verify "refs/heads/$base^{commit}" 2>/dev/null) || continue
      [ "$tip" = "$sha" ] || git -C "$wt" merge-base --is-ancestor "$tip" "$sha" 2>/dev/null || coming=true
    done <<< "$rows"
    # What ocnus's watch last saw of the card's pull requests, as it writes
    # it for each card that waits on its merge (merges_saw): a time, then
    # ready, open, conflict, failing or checking while one is open and none
    # closed, or else closed, failed, behind, merged or none, as for a card
    # with no pull request.
    at='' seen=''
    { read -r at seen _ < "$ENT_HOME/merges/$name/$card"; } 2>/dev/null || true
    can=false
    if [ "$unmerged" = 0 ] && [ "$ondefault" = 1 ] &&
      case $seen in ready | open | conflict | failing | checking) true ;; *) false ;; esac &&
      printf '%s\n' "$latest" | awk -F "$sep" -v c="$card" '$1 == c && $2 == "pr" && $3 == "needs-human" { found = 1 } END { exit !found }'; then
      can=true
    fi
    line="\"$(json_str "$card")\":{\"below\":"
    if [ "$unmerged" = 1 ]; then line="$line\"$(json_str "$under")\""; else line="${line}null"; fi
    out="$out${out:+,}$line,\"inGitHubStack\":$github,\"changeComing\":$coming,\"canMerge\":$can}"
  done
  printf '{%s}\n' "$out"
}

# Whether the latest hand-off of a card, among stack_fields's, records its
# merge, as chain_merged reads it.
#   stack_fields_merged <the latest hand-offs> <card>
stack_fields_merged() {
  printf '%s\n' "$1" | awk -F $'\x1f' -v c="$2" '$1 == c && $3 == "done" && $4 == "merged" { found = 1 } END { exit !found }'
}

# --- bringing a stack up to date --------------------------------------------

# The newest pull request of each branch of a task's worktrees, as
# forge_pulls finds it, into the file given: a line each, the repo, its
# state, then its URL or why the forge could not be asked.
#   stack_pulls <the task's folder> <file>
stack_pulls() {
  local tdir=$1 file=$2 sep=$'\x1f' f branch scratch
  scratch=$(mktemp -d) || return 1
  : > "$scratch/branches"
  for f in "$tdir"/*; do
    [ -f "$f/.git" ] && [ ! -L "$f" ] || continue
    case ${f##*/} in *[[:space:]]*) continue ;; esac
    branch=$(git -C "$f" symbolic-ref -q --short HEAD 2>/dev/null) || continue
    printf '%s\n' "${f##*/}$sep$f$sep$branch" >> "$scratch/branches"
  done
  forge_pulls "$scratch" < "$scratch/branches" > "$file"
  rm -rf "$scratch"
}

# What the last stack_restack did: STACK_SAID, a line for each repo it
# brought up to date, or why it stopped, STACK_WHY, and how, STACK_HOW: busy
# for a worktree with changes, conflict for a rebase that met a conflict,
# moved for a branch GitHub has commits of that the worktree has not, or that
# GitHub refused, tried for one the stack pass left as it was, since it tried
# it at this base before, held for a rebase left to settle, which the stack
# pass leaves to whoever ran `task restack`, and empty for anything else.
# STACK_REPO is the repo it stopped at, and STACK_TIP the commit it would
# have put it on. STACK_WAIT lists each repo whose pull request is in a stack
# on GitHub that it left for GitHub to move into the default branch.
# STACK_REBUILT is the slice below that the card was rebuilt without, once
# its last repo is on its default branch and its stack record is dropped, and
# empty otherwise.
STACK_SAID=() STACK_WHY='' STACK_HOW='' STACK_REPO='' STACK_TIP='' STACK_WAIT=() STACK_REBUILT=''
# Whether the last stack_move took the card in hand: the slice below has
# merged, a repo is still on its branch, and an agent may be in the task's
# tab, so that the stack pass moves its pull requests into the default
# branch, or wakes its agent to, and the pass leaves them be: 1 when it did.
# So it is for the bottom slice of a stack on GitHub that it brings up to
# date with the default branch, or would.
STACK_TOOK=0
# Whether the last stack_move took the card only to link its open pull
# requests with the ones below them, the slice below and every slice it sits
# on still unmerged, having moved, pushed and woken nothing: 1 when it did.
STACK_LINKED=0

# Bring a stacked card's branches up to date by a rebase onto the newest
# commit of each one's base, as the header says, one repo at a time. Every
# worktree is checked first: none may have changes not committed, or be off
# its branch. A repo whose base is its default branch is left as it is: it
# is not stacked, or not any more, and its pull request is brought up to
# date by merging the default branch in, as any is; but for one whose pull
# request is in a stack on GitHub, as the bottom slice of one is, which is
# rebased onto the default branch, as one stacked on the slice below is onto
# its branch; and for one the slice below has come to change, which is adopted,
# as below. For each other repo: fetch; take the newest commit of its base,
# which is the default branch once the merge of the slice below is
# recorded; leave the repo as it is when GitHub has a commit of the branch
# that the branch does not hold, since a push would lose it; rebase the
# commits after the recorded one onto the base, unless the branch holds it
# already; push a rebased branch that GitHub has, with --force-with-lease
# against the commit this machine last saw there; move its pull request into
# the default branch when the base moves there; and record the base and the
# commit. It stops at the first repo it cannot bring up to date, with
# STACK_WHY saying why, and returns 1; a repo it brought up to date before
# stays so.
#
# A repo whose pull request is in a stack on GitHub differs in three ways.
# GitHub rewrites its branch itself, as its rebase of the stack does once a
# pull request below it merges: a branch GitHub has that neither holds the
# worktree's nor is held by it is taken, with what the worktree holds that
# GitHub's does not rebased onto it, and git drops the commits GitHub has
# already, before anything else. Once the slice below has merged, GitHub
# moves its pull request into the default branch, rebased there: it is left
# for GitHub, in STACK_WAIT, until it has, as GitHub's branch or its pull
# request's base says, and then recorded on the default branch, with no
# rebase and no push of its own. And its pull request is never moved with
# `gh pr edit`.
#
# A repo task_start left on its default branch, as no slice below had
# changed it, is adopted once one has (stack_adopt), while the repo is in no
# stack on GitHub and no repo of the card is being rebuilt (stack_rebuilds):
# it is stacked on the branch of the nearest slice down that has, whose
# merge is not recorded, whether or not the slice below's is. A repo on the
# branch of a slice further down than the slice below moves so onto the
# branch of a nearer slice, once that slice has changed it, from the commit
# recorded, off its stack on GitHub where it is in one, while GitHub has its
# pull request going into the branch it sits on. Its own
# commits, those after where it meets the default branch, or the slice
# below's branch where it sits on that already, go onto the newest commit of
# that branch; it is pushed with lease, but only once GitHub has the slice
# below's branch, where GitHub has the card's own, and waits till then,
# saying so; its open pull request is moved into that branch; and then it is
# recorded there. A repo whose pull request has merged is never adopted: the
# default branch holds its own commits (stack_adopt), or the forge says so
# (stack_pulls), which is asked only when there is a change to adopt and
# GitHub has the card's branch. A rebase that conflicts is held as any is,
# with the row still on the default branch, which is how a row with a rebase
# held and in no stack on GitHub, not being rebuilt, reads as an adoption
# under way; once it is settled, the next `task restack` takes it up onto the
# slice below's branch, or onto the default branch once that slice's merge is
# recorded, and pushes it with the lease noted when it began.
#
# A rebase that conflicts is left under way for whoever ran `task restack`
# (command), noted in the stacks table (stack_hold); in the stack pass
# (watch), it is aborted, so the worktree is left as it was. A push GitHub
# refuses puts the branch back where this run found it. Once the rebase is
# settled, the branch holds the commit it was rebasing onto: the next `task
# restack` takes up from there, and pushes with the lease noted when the
# rebase began, since the branch no longer holds what GitHub has. A rebase
# that was aborted instead is begun again. The stack pass returns 2, saying
# nothing, for a card with a rebase left to settle, and for a repo it tried
# at the same base commit before, which waits for the agent. In watch mode it
# says nothing of a repo it left as it was.
#
# With rebuild, as `task restack --onto-default` gives it, the card is
# rebuilt on its default branch without the work of the slice below it, whose
# pull request was closed without merging. It is refused for a card with no
# slice below, for one whose slice below has merged while no repo of it sits
# on a slice that has not, which goes onto the default branch with that
# work, and for one with an adoption whose rebase is settled but not pushed
# yet. Only each repo on a slice whose pull request the forge shows closed is
# rebuilt: it is first taken off its stack on GitHub, where it is in one
# (stack_unlink), then recorded on its default branch, at the commit of that
# slice's branch it sat on (stack_onto_default). From then on the
# record itself says that the repo is being rebuilt (stack_rebuilding), and
# it is brought up to date as any repo is, by whichever `task restack` comes
# next, with or without --onto-default, as one takes up a rebase left to
# settle: the commits after the recorded one go onto the newest commit of the
# default branch, so that the slice below's are dropped; the branch is pushed
# with lease; its pull request is moved into the default branch; and the
# commit it sits on is recorded. Once every repo of the card is on its
# default branch, its stack record is dropped from both tables (stack_forget)
# with its notes under merges/, and STACK_REBUILT names the slice below it
# was rebuilt without. The stack pass leaves a card that is being rebuilt to
# its agent, returning 2.
#   stack_restack <space> <the space's folder> <card> <command|rebuild|watch> [<the task's pull requests, as stack_pulls writes them>]
stack_restack() {
  local rc=0
  STACK_SCRATCH=''
  stack_restack_run "$@" || rc=$?
  [ -z "$STACK_SCRATCH" ] || rm -rf "$STACK_SCRATCH"
  STACK_SCRATCH=''
  return "$rc"
}
# The folder that holds the forge's answers about the task's pull requests,
# once stack_restack_run has asked for them, which stack_restack removes
# before it returns, whatever it returns.
STACK_SCRATCH=''
# Make STACK_SCRATCH, unless it is made already, or fail, saying why in
# STACK_WHY.
stack_scratch() {
  [ -z "$STACK_SCRATCH" ] || return 0
  STACK_SCRATCH=$(mktemp -d) && return 0
  STACK_SCRATCH='' STACK_WHY="could not make a folder for ${FORGE_NAME}'s answers."
  return 1
}
# The work of stack_restack, which takes the same arguments.
stack_restack_run() {
  local name=$1 dir=$2 card=$3 mode=$4 pulls=${5:-} rows tdir sep=$'\x1f' repo below base sha at onto held branch line under=''
  local wt default newbase tipref tip lease old files merged=0 rebased settled err state url list=()
  local link remote from followed mainsha rebuild=0 pending drop finished=0 stacked=0 fresh=()
  local building=0 adopting adopt defref mb slice rowslice rmerged newslice aslice closed rb without='' nearer hslice
  local unlink
  STACK_SAID=() STACK_WHY='' STACK_HOW='' STACK_REPO='' STACK_TIP='' STACK_WAIT=() STACK_REBUILT=''
  if [ "$mode" = rebuild ]; then rebuild=1 mode=command; fi
  rows=$(stack_rows "$name" "$card") || rows=''
  if [ -z "$rows" ]; then
    STACK_WHY="$card is not stacked in '$name': its branches were cut from their default branches, so there is nothing to restack. Its ${FORGE_PULL}s go into the default branch, and are brought up to date by merging it in."
    return 1
  fi
  if ! tdir=$(task_folder "$dir" "$card" 2>&1); then
    STACK_WHY=${tdir#ocnus: }
    return 1
  fi
  # Every worktree is checked before any is changed. The slice below is
  # kept apart: read empties its variables at the end.
  while IFS=$sep read -r repo below base sha at onto held slice; do
    [ -n "$repo" ] || continue
    wt=$tdir/$repo
    if [ ! -e "$wt/.git" ]; then
      STACK_WHY="$card's task has no worktree of $repo at $wt, so its stack cannot be brought up to date. Nothing was changed."
      return 1
    fi
    # A rebase left to settle is for whoever ran `task restack`, and so is a
    # repo that is being rebuilt on its default branch.
    if [ "$mode" = watch ] && { [ -n "$onto" ] || stack_rebuilding "$wt" "$(stack_default "$wt")" "$below" "$base" "$sha" \
        "$(stack_linked "$name" "$card" "$repo" 2>/dev/null)"; }; then
      STACK_HOW=held STACK_REPO=$repo
      return 2
    fi
    if ! branch=$(git -C "$wt" symbolic-ref -q --short HEAD 2>/dev/null); then
      if [ -n "$onto" ]; then
        STACK_HOW=conflict
        STACK_WHY="the rebase of $repo's branch onto ${onto:0:12} is still under way in $wt, so nothing was changed. Settle each file in conflict, git add it and run GIT_EDITOR=true git rebase --continue until git says it is done, then run this again. To leave the branch as it was instead: git rebase --abort"
      else
        STACK_WHY="the worktree $wt is not on a branch, as while a rebase or a merge is under way there, so nothing was changed. Finish it or abort it first."
      fi
      return 1
    fi
    if [ -n "$(git -C "$wt" status --porcelain --untracked-files=no 2>/dev/null)" ]; then
      STACK_HOW=busy
      STACK_WHY="the worktree $wt has changes that are not committed, so nothing was changed. Commit them first."
      return 1
    fi
    under=$below
    list+=("$repo$sep$below$sep$base$sep$sha$sep$branch$sep$onto$sep$held$sep$slice")
  done <<< "$rows"
  ! chain_merged "$name" "$under" || merged=1
  if [ "$rebuild" = 1 ]; then
    if [ -z "$under" ]; then
      STACK_WHY="$card is not stacked on a slice below in '$name': its branches sit on their default branches, so there is no slice to rebuild it without. Nothing was changed."
      return 1
    fi
    # Refused only when every slice a repo of the card sits on has merged:
    # the card goes onto the default branch with their work then. A repo on
    # a slice further down than the slice below may sit on one that has not,
    # though the slice below has.
    if [ "$merged" = 1 ]; then
      closed=''
      for line in "${list[@]}"; do
        IFS=$sep read -r repo below base sha branch onto held slice <<< "$line"
        [ "$base" != "$(stack_default "$tdir/$repo")" ] || continue
        ! chain_merged "$name" "${slice:-$below}" || continue
        closed=1
        break
      done
      if [ -z "$closed" ]; then
        STACK_WHY="$under has merged, so $card is not rebuilt without its work: its branches go onto the default branch with it, as any stacked slice's do. Run ocnus task restack $name $card. Nothing was changed."
        return 1
      fi
    fi
    # Every repo is checked before GitHub is asked for anything: a rebase
    # that `task restack` left to settle, and that is settled, is pushed
    # first, since its branch no longer holds what GitHub has. So is an
    # adoption's, on the default branch, which would put the slice below's
    # work in the branch; but not a rebuild's, which this takes up.
    for line in "${list[@]}"; do
      IFS=$sep read -r repo below base sha branch onto held slice <<< "$line"
      wt=$tdir/$repo
      [ -n "$onto" ] || continue
      default=$(stack_default "$wt")
      if [ "$base" = "$default" ]; then
        link=$(stack_linked "$name" "$card" "$repo" 2>/dev/null) || link=''
        [ -z "$link" ] && ! stack_rebuilding "$wt" "$default" "$below" "$base" "$sha" '' || continue
      fi
      if git -C "$wt" merge-base --is-ancestor "$onto" HEAD 2>/dev/null; then
        STACK_REPO=$repo
        STACK_WHY="the rebase of $repo's $branch onto ${onto:0:12}, which task restack left for you to settle, is settled but not pushed yet, so nothing was changed. Run ocnus task restack $name $card first, then this again."
        return 1
      fi
    done
    # Which repos sit on a slice whose pull request the forge shows closed
    # without merging, the slice below or one further down: each repo on a
    # slice's branch is asked about, in one call (forge_pulls), as the stack
    # pass asks. Only those are rebuilt: a repo on a slice whose pull request
    # was not closed keeps that slice's work.
    stack_scratch || return 1
    rb=$STACK_SCRATCH/rebuild
    if ! mkdir -p "$rb"; then
      STACK_WHY="could not make a folder for ${FORGE_NAME}'s answers."
      return 1
    fi
    : > "$rb/bases"
    for line in "${list[@]}"; do
      IFS=$sep read -r repo below base sha branch onto held slice <<< "$line"
      wt=$tdir/$repo
      [ "$base" != "$(stack_default "$wt")" ] || continue
      case $repo in *[[:space:]]*) continue ;; esac
      printf '%s\n' "$repo$sep$wt$sep$base" >> "$rb/bases"
    done
    : > "$rb/closed"
    [ ! -s "$rb/bases" ] || forge_pulls "$rb" < "$rb/bases" > "$rb/closed"
    closed=''
    for line in "${list[@]}"; do
      IFS=$sep read -r repo below base sha branch onto held slice <<< "$line"
      wt=$tdir/$repo
      [ "$base" != "$(stack_default "$wt")" ] || continue
      state='' url=''
      read -r state url < <(awk -v r="$repo" '$1 == r { $1 = ""; sub(/^ /, ""); print; exit }' "$rb/closed") || true
      case $state in
        closed) closed="$closed$repo"$'\n' ;;
        merged | below | ready | open | conflict | none) ;;
        *)
          STACK_REPO=$repo
          STACK_WHY="$FORGE_NAME could not be asked whether the $FORGE_PULL of ${slice:-$below}, whose branch $repo's $branch sits on, was closed without merging${url:+: ${url#*: }}. Nothing was changed."
          return 1
          ;;
      esac
    done
    if [ -s "$rb/bases" ] && [ -z "$closed" ] && ! stack_rebuilds "$name" "$card" "$tdir" "$rows"; then
      STACK_WHY="$FORGE_NAME shows no $FORGE_PULL closed without merging on a branch $card sits on, so it is not rebuilt: each repo keeps the work of the slice it sits on. Nothing was changed."
      return 1
    fi
    # Each repo on such a slice's branch: off its stack on GitHub, then
    # recorded on its default branch, at the commit it sat on, still naming
    # that slice, which it is rebuilt without, and noted so that it is never
    # stacked on that slice's branch again (stack_dropped).
    for line in "${list[@]}"; do
      IFS=$sep read -r repo below base sha branch onto held slice <<< "$line"
      wt=$tdir/$repo
      default=$(stack_default "$wt")
      if [ "$base" != "$default" ]; then
        case $'\n'$closed in
          *$'\n'"$repo"$'\n'*) ;;
          *)
            fresh+=("$line")
            continue
            ;;
        esac
        STACK_REPO=$repo
        stack_unlink "$name" "$card" "$repo" || return 1
        if ! stack_onto_default "$name" "$card" "$repo" "$default"; then
          STACK_WHY="could not record in $STORE that $repo's $branch is being rebuilt on $default, so it was left as it was."
          return 1
        fi
        stack_drop_note "$name" "$card" "$repo" "${slice:-$below}" || true
        base=$default onto='' held=''
      fi
      fresh+=("$repo$sep$below$sep$base$sep$sha$sep$branch$sep$onto$sep$held$sep$slice")
    done
    list=("${fresh[@]}")
  fi
  # No repo is adopted onto the slice below's branch while the card is being
  # rebuilt without that slice's work.
  [ "$rebuild" = 1 ] || ! stack_rebuilds "$name" "$card" "$tdir" "$rows" || building=1
  for line in "${list[@]}"; do
    IFS=$sep read -r repo below base sha branch onto held rowslice <<< "$line"
    wt=$tdir/$repo
    STACK_REPO=$repo STACK_TIP=''
    default=$(stack_default "$wt")
    link=$(stack_linked "$name" "$card" "$repo" 2>/dev/null) || link=''
    # The slice the repo sits on, the slice below or one further down, or
    # none on its default branch, and whether its merge is recorded: once it
    # is, the repo goes onto its default branch, with that slice's work.
    slice=$(stack_slice_of "$default" "$base" "$onto" "$rowslice")
    rmerged=0
    [ -z "$slice" ] || ! chain_merged "$name" "$slice" || rmerged=1
    # A repo that is being rebuilt on its default branch is brought up to
    # date as below, from the commit recorded: drop is 1 while its branch
    # still holds that commit, and with it the work of the slice below. One
    # on its default branch, in no stack on GitHub, may be adopted onto the
    # slice below's branch, which is told once it is fetched, or has its
    # adoption held at a conflict: adopting is 1 for it.
    pending=0 drop=0 adopting=0 adopt='' aslice=''
    if stack_rebuilding "$wt" "$default" "$below" "$base" "$sha" "$link"; then
      pending=1
      ! git -C "$wt" merge-base --is-ancestor "$sha" HEAD 2>/dev/null || drop=1
    elif [ "$base" = "$default" ] && [ -z "$link" ]; then
      if [ -n "$onto" ] || { [ "$rebuild" = 0 ] && [ "$building" = 0 ] && [ -n "$below" ]; }; then
        adopting=1
      else
        [ "$mode" = watch ] ||
          STACK_SAID+=("$repo: on $default, its default branch, so left as it is: its $FORGE_PULL is brought up to date by merging $default in")
        continue
      fi
    fi
    # What this machine last saw of the branch on GitHub, read before the
    # fetch can change it, or else what the fetch finds there. With neither,
    # GitHub does not have it yet.
    lease=$(git -C "$wt" rev-parse -q --verify "refs/remotes/origin/$branch^{commit}" 2>/dev/null) || lease=''
    if has_origin "$wt" && ! git -C "$wt" fetch -q origin 2>/dev/null; then
      STACK_WHY="could not fetch $repo, so its branch was left as it was."
      return 1
    fi
    [ -n "$lease" ] ||
      lease=$(git -C "$wt" rev-parse -q --verify "refs/remotes/origin/$branch^{commit}" 2>/dev/null) || lease=''
    # A rebase left to settle: settled once the branch holds the commit it
    # was rebasing onto, which it sits on now, to be pushed with the lease
    # noted when it began. Else it was aborted, and is begun again. A rebuild
    # is settled only once its branch no longer holds the commit recorded,
    # since the default branch's newest commit may be in it from the start.
    settled=0
    if [ -n "$onto" ]; then
      if [ "$drop" = 0 ] && git -C "$wt" merge-base --is-ancestor "$onto" HEAD 2>/dev/null; then
        settled=1 sha=$onto
        [ -z "$held" ] || lease=$held
      else
        # An adoption's, aborted, leaves the repo on its default branch
        # alone, naming no slice; a rebuild's still names the slice it is
        # rebuilt without.
        hslice=''
        [ "$adopting" = 0 ] || hslice=-
        if ! stack_hold "$name" "$card" "$repo" '' '' "$hslice"; then
          STACK_WHY="the rebase of $repo's $branch was aborted, but that could not be recorded in $STORE, so it was left as it was."
          return 1
        fi
        onto=''
      fi
    fi
    # An adoption held at a conflict and settled goes onto the branch of the
    # slice it was held for, which the row names, or onto the default branch
    # once that slice's merge is recorded. Else, one aborted included, the
    # repo is adopted only when a slice below has changed it, the slice below
    # or one further down, onto the nearest such slice's branch (stack_adopt),
    # once GitHub has that branch where GitHub has the card's, and while its
    # pull request has not merged.
    if [ "$adopting" = 1 ] && [ "$settled" = 1 ]; then
      aslice=${slice:-$below}
      if [ "$rmerged" = 0 ] && ! adopt=$(stack_branch "$dir" "$aslice" "$repo"); then
        STACK_WHY="the rebase of $repo's $branch onto ${onto:0:12} is settled, but $aslice's task has no worktree of $repo on a branch, the branch it was to be stacked on, so it was left as it was."
        return 1
      fi
    elif [ "$adopting" = 1 ]; then
      if [ "$rebuild" = 1 ] || [ "$building" = 1 ] ||
        ! adopt=$(stack_adopt "$name" "$dir" "$below" "$repo" "$wt" "$sha" "$card"); then
        [ "$mode" = watch ] ||
          STACK_SAID+=("$repo: on $default, its default branch, so left as it is: its $FORGE_PULL is brought up to date by merging $default in")
        continue
      fi
      aslice=${adopt%% *} adopt=${adopt#* }
      if [ -n "$lease" ] && has_origin "$wt" && ! resolves "$wt" "refs/remotes/origin/$adopt"; then
        [ "$mode" = watch ] ||
          STACK_SAID+=("$repo: on $default, though $aslice has changed it, since $FORGE_NAME does not have $aslice's branch, $adopt, yet: it is stacked there once $FORGE_NAME has")
        continue
      fi
      if [ -n "$lease" ]; then
        if [ -z "$pulls" ]; then
          stack_scratch || return 1
          pulls=$STACK_SCRATCH/stack_pulls
          stack_pulls "$tdir" "$pulls"
        fi
        state='' url=''
        read -r state url < <(awk -v r="$repo" '$1 == r { $1 = ""; sub(/^ /, ""); print; exit }' "$pulls") || true
        case $state in
          merged | below)
            [ "$mode" = watch ] ||
              STACK_SAID+=("$repo: on $default, where its $FORGE_PULL has merged, $url, so left as it is, though $aslice has changed it since")
            continue
            ;;
          failed)
            [ "$mode" = watch ] ||
              STACK_SAID+=("$repo: on $default, though $aslice has changed it, since $FORGE_NAME could not be asked whether its $FORGE_PULL has merged: ${url#*: }")
            continue
            ;;
        esac
      fi
    fi
    # A repo on the branch of a slice further down than the slice below
    # moves onto the branch of a nearer slice, once that slice has come to
    # change it (stack_adopt, given the slice it sits on), so that in each
    # repo it sits on the nearest slice down that changed it. Its own
    # commits, those after the commit recorded, go onto that branch, as for
    # any move of its base, once GitHub has that branch where GitHub has the
    # card's, and while its pull request has not merged; till then it is
    # brought up to date on the branch it sits on. One in a stack on GitHub
    # moves only while GitHub has its pull request going into the branch it
    # sits on (stack_pull_into): once the one below it in its stack has
    # merged, GitHub moves it and rewrites its branch itself, which is taken
    # as for any repo in a stack. It is taken off its stack once its branch
    # is pushed onto the nearer slice's (unlink), so that a rebase that
    # conflicts, or a push GitHub refuses, leaves the stack as it was, and is
    # handled as one in no stack from then on: its pull request is moved into
    # that branch, and the stack pass links it with the nearer slice's
    # (stack_link).
    nearer=0 unlink=0
    if [ "$adopting" = 0 ] && [ "$pending" = 0 ] && [ "$rebuild" = 0 ] && [ "$building" = 0 ] &&
      [ -n "$slice" ] && [ "$slice" != "$below" ] && [ "$rmerged" = 0 ] &&
      { [ -z "$onto" ] || [ "$settled" = 1 ]; } &&
      adopt=$(stack_adopt "$name" "$dir" "$below" "$repo" "$wt" "$sha" "$card" "$slice"); then
      aslice=${adopt%% *} adopt=${adopt#* } nearer=1
      if [ -n "$lease" ] && has_origin "$wt" && ! resolves "$wt" "refs/remotes/origin/$adopt"; then
        [ "$mode" = watch ] ||
          STACK_SAID+=("$repo: on $base, $slice's branch, though $aslice has changed it since, since $FORGE_NAME does not have $aslice's branch, $adopt, yet: it moves there once $FORGE_NAME has")
        nearer=0
      elif [ -n "$lease" ]; then
        if [ -z "$pulls" ]; then
          stack_scratch || return 1
          pulls=$STACK_SCRATCH/stack_pulls
          stack_pulls "$tdir" "$pulls"
        fi
        state='' url=''
        read -r state url < <(awk -v r="$repo" '$1 == r { $1 = ""; sub(/^ /, ""); print; exit }' "$pulls") || true
        case $state in
          merged | below)
            [ "$mode" = watch ] ||
              STACK_SAID+=("$repo: on $base, where its $FORGE_PULL has merged, $url, so left as it is, though $aslice has changed it since")
            nearer=0
            ;;
          failed)
            [ "$mode" = watch ] ||
              STACK_SAID+=("$repo: on $base, $slice's branch, though $aslice has changed it since, since $FORGE_NAME could not be asked whether its $FORGE_PULL has merged: ${url#*: }")
            nearer=0
            ;;
        esac
      fi
      if [ "$nearer" = 1 ] && [ -n "$link" ] && ! stack_pull_into "$link" "$base"; then
        [ "$mode" = watch ] ||
          STACK_SAID+=("$repo: on $base, $slice's branch, though $aslice has changed it since, since $FORGE_NAME does not have its $FORGE_PULL, $link, going into $base, as once the one below it in its stack has merged, or could not be asked: it is left to its stack")
        nearer=0
      fi
      [ "$nearer" = 1 ] || adopt='' aslice=''
      [ "$nearer" = 0 ] || [ -z "$link" ] || unlink=1
    fi
    newbase=$base newslice=$slice
    [ "$rmerged" = 0 ] || newbase=$default newslice=''
    [ -z "$adopt" ] || newbase=$adopt newslice=$aslice
    [ "$pending" = 0 ] || newslice=''

    # A repo still on a slice's branch keeps the card stacked.
    [ "$newbase" = "$default" ] && { [ -z "$link" ] || [ "$base" = "$default" ]; } || stacked=1
    old=$(git -C "$wt" rev-parse HEAD)
    # A branch in a stack on GitHub that GitHub rewrote, as its rebase of the
    # stack does: what the worktree holds that GitHub's does not goes on top
    # of GitHub's, and the commits GitHub has already are dropped. Its own
    # commits are those after the commit it sits on: the one recorded, or
    # where it meets the default branch, for one on it.
    followed=0
    remote=$(git -C "$wt" rev-parse -q --verify "refs/remotes/origin/$branch^{commit}" 2>/dev/null) || remote=''
    if [ -n "$link" ] && [ "$settled" = 0 ] && [ -n "$remote" ] &&
      ! git -C "$wt" merge-base --is-ancestor "$remote" HEAD 2>/dev/null &&
      ! git -C "$wt" merge-base --is-ancestor HEAD "$remote" 2>/dev/null; then
      from=$sha
      if [ "$base" = "$default" ]; then
        from=$(git -C "$wt" merge-base HEAD "refs/remotes/origin/$default" 2>/dev/null) || from=''
      fi
      if [ -z "$from" ] || ! git -C "$wt" merge-base --is-ancestor "$from" HEAD 2>/dev/null; then
        STACK_WHY="$FORGE_NAME has rewritten $repo's $branch, as its rebase of a stack does, but the worktree's branch no longer holds the commit it was recorded on, ${sha:0:12}, so its own commits cannot be told apart, and it was left as it was."
        return 1
      fi
      STACK_TIP=$remote
      if [ "$mode" = watch ] && stack_tried "$name" "$card" "$repo" "$remote"; then
        STACK_HOW=tried
        return 2
      fi
      if ! err=$(git -C "$wt" rebase -q --onto "$remote" "$from" 2>&1); then
        files=$(git -C "$wt" diff --name-only --diff-filter=U 2>/dev/null | tr '\n' ' ')
        if [ -n "$files" ] && [ "$mode" = command ] && stack_hold "$name" "$card" "$repo" "$remote" "$remote"; then
          STACK_HOW=conflict
          STACK_WHY="taking $repo's $branch as $FORGE_NAME rewrote it, as its rebase of a stack does, with what the worktree holds that ${FORGE_NAME}'s does not on top, stopped at a conflict in ${files% }, and is left under way in $wt for you to settle: resolve each file, git add it and run GIT_EDITOR=true git rebase --continue until git says it is done, then run ocnus task restack $name $card again. To leave the branch as it was instead: git rebase --abort"
          return 1
        fi
        git -C "$wt" rebase --abort >/dev/null 2>&1 || true
        [ "$(git -C "$wt" rev-parse HEAD 2>/dev/null)" = "$old" ] || git -C "$wt" reset -q --hard "$old" 2>/dev/null || true
        if [ -n "$files" ]; then
          STACK_HOW=conflict
          STACK_WHY="taking $repo's $branch as $FORGE_NAME rewrote it, as its rebase of a stack does, with what the worktree holds that ${FORGE_NAME}'s does not on top, conflicts in ${files% }, so it was left as it was."
        else
          STACK_WHY="could not take $repo's $branch as $FORGE_NAME rewrote it, so it was left as it was: $(printf '%s' "$err" | sed -n '/[^[:space:]]/{p;q;}')"
        fi
        return 1
      fi
      followed=1 lease=$remote
      # A move off its stack onto a nearer slice waits for a later pass,
      # which counts its own commits from the branch as taken.
      if [ "$unlink" = 1 ]; then
        unlink=0 adopt='' aslice='' newbase=$base newslice=$slice
      fi
    fi
    # Once the slice below has merged, GitHub moves a pull request in a stack
    # into the default branch itself, rebased there: it is recorded there once
    # GitHub has, and left for GitHub till then.
    if [ -n "$link" ] && [ "$base" != "$default" ] && [ "$rmerged" = 1 ]; then
      if [ "$followed" = 0 ] && [ "$settled" = 0 ] && ! stack_pull_into "$link" "$default"; then
        STACK_WAIT+=("$repo")
        [ "$mode" = watch ] ||
          STACK_SAID+=("$repo: its $FORGE_PULL is in a stack on $FORGE_NAME, which moves it into $default, rebased there, once the one below has merged, and has not yet")
        continue
      fi
      mainsha=$(git -C "$wt" merge-base HEAD "refs/remotes/origin/$default" 2>/dev/null) || mainsha=''
      if [ -z "$mainsha" ] || ! stack_record "$name" "$card" "$below" "$repo" "$default" "$mainsha" ''; then
        STACK_WHY="$FORGE_NAME moved $repo's $FORGE_PULL into $default, but that could not be recorded in $STORE."
        return 1
      fi
      line="$repo: on $default at ${mainsha:0:12}, where $FORGE_NAME moved its $FORGE_PULL in its stack"
      [ "$followed" = 0 ] || line="$line, taken as $FORGE_NAME rebased it"
      STACK_SAID+=("$line")
      continue
    fi
    if [ "$newbase" = "$default" ]; then
      tipref=$default
      ! resolves "$wt" "refs/remotes/origin/$default" || tipref=refs/remotes/origin/$default
    elif resolves "$wt" "refs/remotes/origin/$newbase"; then
      tipref=refs/remotes/origin/$newbase
    elif resolves "$wt" "refs/heads/$newbase"; then
      tipref=refs/heads/$newbase
    else
      STACK_WHY="the branch of ${newslice:-$below} that $repo's branch sits on, $newbase, is neither on $FORGE_NAME nor on this machine, so $repo's branch was left as it was."
      return 1
    fi
    if ! tip=$(git -C "$wt" rev-parse -q --verify "$tipref^{commit}" 2>/dev/null); then
      STACK_WHY="$newbase has no commit in $repo to put its branch on, so it was left as it was."
      return 1
    fi
    STACK_TIP=$tip
    if [ "$mode" = watch ] && stack_tried "$name" "$card" "$repo" "$tip"; then
      STACK_HOW=tried
      return 2
    fi
    # A settled rebase no longer holds what GitHub had when it began: the
    # lease noted then guards its push instead.
    if [ -n "$lease" ] && { [ "$settled" = 0 ] || [ -z "$held" ]; } &&
      ! git -C "$wt" merge-base --is-ancestor "$lease" HEAD 2>/dev/null; then
      STACK_HOW=moved
      STACK_WHY="$branch on $FORGE_NAME has a commit that the worktree $wt does not, ${lease:0:12}, so it was left as it was: a push would lose it."
      return 1
    fi
    rebased=$settled
    if [ "$drop" = 1 ] || ! git -C "$wt" merge-base --is-ancestor "$tip" HEAD 2>/dev/null; then
      # Its own commits: those after the commit recorded, or for one on the
      # default branch, after where it meets it. One that is being rebuilt
      # is rebased from the commit recorded though the newest commit of the
      # default branch is in it already: that drops the slice below's work.
      # One being adopted, after where it meets the default branch, or the
      # slice below's branch where it sits on that already, as once a push
      # went through and the move of its pull request did not; once its
      # rebase was held and settled, after the commit it was rebased onto.
      from=$sha
      if [ "$adopting" = 1 ] && [ "$settled" = 0 ]; then
        defref=refs/remotes/origin/$default
        resolves "$wt" "$defref" || defref=$default
        from=$(git -C "$wt" merge-base HEAD "$defref" 2>/dev/null) || from=''
        mb=$(git -C "$wt" merge-base HEAD "$tip" 2>/dev/null) || mb=''
        if [ -n "$mb" ] && { [ -z "$from" ] || git -C "$wt" merge-base --is-ancestor "$from" "$mb" 2>/dev/null; }; then
          from=$mb
        fi
        if [ -z "$from" ]; then
          STACK_WHY="$repo's $branch has no commit in common with $default, so it was left as it was."
          return 1
        fi
      elif [ "$adopting" = 0 ] && [ "$base" = "$default" ] && [ "$drop" = 0 ]; then
        from=$(git -C "$wt" merge-base HEAD "$tip" 2>/dev/null) || from=''
        if [ -z "$from" ]; then
          STACK_WHY="$repo's $branch has no commit in common with $default, so it was left as it was."
          return 1
        fi
      elif ! git -C "$wt" merge-base --is-ancestor "$sha" HEAD 2>/dev/null; then
        STACK_WHY="$repo's $branch no longer holds the commit it was recorded on, ${sha:0:12}, so its own commits cannot be told from ${slice:-$below}'s, and it was left as it was."
        return 1
      fi
      if ! err=$(git -C "$wt" rebase -q --onto "$tip" "$from" 2>&1); then
        files=$(git -C "$wt" diff --name-only --diff-filter=U 2>/dev/null | tr '\n' ' ')
        # A held move onto a nearer slice keeps naming the slice it sits on,
        # until it is settled and moved.
        hslice=''
        [ "$adopting" = 0 ] || hslice=$aslice
        if [ -n "$files" ] && [ "$mode" = command ] && stack_hold "$name" "$card" "$repo" "$tip" "$lease" "$hslice"; then
          STACK_HOW=conflict
          STACK_WHY="rebasing $repo's $branch onto $newbase stopped at a conflict in ${files% }, and is left under way in $wt for you to settle: resolve each file, git add it and run GIT_EDITOR=true git rebase --continue until git says it is done, then run ocnus task restack $name $card again, which pushes the branch where $FORGE_NAME has it, with lease, and records it. To leave the branch as it was instead: git rebase --abort"
          return 1
        fi
        git -C "$wt" rebase --abort >/dev/null 2>&1 || true
        [ "$(git -C "$wt" rev-parse HEAD 2>/dev/null)" = "$old" ] || git -C "$wt" reset -q --hard "$old" 2>/dev/null || true
        if [ -n "$files" ]; then
          STACK_HOW=conflict
          STACK_WHY="rebasing $repo's $branch onto $newbase conflicts in ${files% }, so it was left as it was."
        else
          STACK_WHY="could not rebase $repo's $branch onto $newbase, so it was left as it was: $(printf '%s' "$err" | sed -n '/[^[:space:]]/{p;q;}')"
        fi
        return 1
      fi
      rebased=1
    fi
    # A stacked slice's own branch, rebased, pushed with lease.
    if [ "$rebased" = 1 ] && [ -n "$lease" ] && ! stack_lease_push "$wt" "$branch" "$lease"; then
      err=$STACK_PUSH_ERR
      git -C "$wt" reset -q --hard "$old" 2>/dev/null || true
      case $err in
        *'stale info'* | *rejected*)
          STACK_HOW=moved
          STACK_WHY="$FORGE_NAME refused the push of $repo's $branch, since it has moved there since this machine last saw it at ${lease:0:12}, so the branch was left as it was, there and here."
          ;;
        *)
          STACK_WHY="could not push $repo's $branch, so it was left as it was: $(printf '%s' "$err" | sed -n '/[^[:space:]]/{p;q;}')"
          ;;
      esac
      return 1
    fi
    # What is recorded of a branch is made true before its pull request is
    # moved, so that a move that fails below, or a forge that cannot be
    # asked, leaves it to be moved at the next try, which rebases only its
    # own commits and pushes them with what the forge has now as the lease.
    # One on the default branch now, rebased and pushed, or holding its
    # newest commit already, is recorded at that commit, still on its base:
    # once the slice below merged by squash, the branch no longer holds the
    # commit it sat on. A rebase left to settle, settled, is held no more,
    # since the lease noted when it began is stale once the branch is
    # pushed; one that is being rebuilt keeps the commit recorded, which
    # marks it as being rebuilt until it is moved. One being adopted keeps
    # its record on the default branch, at the commit it was started on,
    # until its pull request is moved: a record there at the slice below's
    # commit would read as a rebuild, and the next try adopts it again.
    if [ "$adopting" = 0 ] && [ "$newbase" != "$base" ] && { [ "$tip" != "$sha" ] || [ "$settled" = 1 ]; }; then
      if ! stack_record "$name" "$card" "$below" "$repo" "$base" "$tip" "$rowslice"; then
        STACK_WHY="$repo's $branch is on $newbase now, but that could not be recorded in $STORE."
        return 1
      fi
    elif [ "$settled" = 1 ] && ! stack_hold "$name" "$card" "$repo" '' ''; then
      STACK_WHY="$repo's $branch is on $newbase now, but that its rebase is settled could not be recorded in $STORE."
      return 1
    fi
    # A repo moving off its stack on GitHub onto a nearer slice's branch is
    # taken off it once its branch is pushed there, and before its pull
    # request is moved (stack_unlink), so that nothing before it that fails
    # leaves the stack taken apart. When GitHub cannot be asked, or keeps it
    # in the stack, it stays as recorded above, and the next try takes it
    # off and moves it then, with no rebase or push.
    if [ "$unlink" = 1 ]; then
      stack_unlink "$name" "$card" "$repo" || return 1
      link=''
    fi
    # A pull request moved onto the default branch moves there on GitHub too,
    # but for one in a stack on GitHub, which GitHub moves. So does that of a
    # repo that is being rebuilt, which is recorded on the default branch
    # before its branch is.
    url=''
    if { [ "$newbase" != "$base" ] || [ "$pending" = 1 ]; } && [ -n "$lease" ] && [ -z "$link" ]; then
      if [ -z "$pulls" ]; then
        stack_scratch || return 1
        pulls=$STACK_SCRATCH/stack_pulls
        stack_pulls "$tdir" "$pulls"
      fi
      state='' url=''
      read -r state url < <(awk -v r="$repo" '$1 == r { $1 = ""; sub(/^ /, ""); print; exit }' "$pulls") || true
      case $state in
        open | ready | conflict)
          if ! forge_retarget "$url" "$newbase"; then
            STACK_WHY="$repo's $branch is on $newbase now, but $FORGE_NAME did not move its $FORGE_PULL, $url, there: $FORGE_RETARGET_WHY"
            return 1
          fi
          ;;
        failed)
          STACK_WHY="$repo's $branch is on $newbase now, but $FORGE_NAME could not be asked for its $FORGE_PULL: ${url#*: }"
          return 1
          ;;
        *) url='' ;;
      esac
    fi
    if [ "$rebased" = 0 ] && [ "$followed" = 0 ] && [ "$newbase" = "$base" ] && [ "$tip" = "$sha" ]; then
      [ "$mode" = watch ] || STACK_SAID+=("$repo: on $base at ${tip:0:12} already")
      continue
    fi
    if ! stack_record "$name" "$card" "$below" "$repo" "$newbase" "$tip" "$newslice"; then
      STACK_WHY="$repo's $branch is on $newbase now, but that could not be recorded in $STORE."
      return 1
    fi
    line="$repo: on $newbase at ${tip:0:12}"
    [ -z "$adopt" ] || line="$repo: stacked on $newbase at ${tip:0:12}, now that $aslice has changed it"
    [ "$followed" = 0 ] || line="$line, taken as $FORGE_NAME rewrote it"
    [ "$rebased" = 0 ] || line="$line, rebased"
    [ "$rebased" = 0 ] || [ -z "$lease" ] || line="$line and pushed"
    [ -z "$url" ] || line="$line, and its $FORGE_PULL moved into $newbase"
    STACK_SAID+=("$line")
    if [ "$pending" = 1 ]; then
      finished=1
      # The slice it was rebuilt without, as the row names it.
      case " $without " in *" ${rowslice:-$under} "*) ;; *) without="$without${without:+ }${rowslice:-$under}" ;; esac
    fi
  done
  # A card whose last repo was rebuilt on its default branch is stacked no
  # more: its record goes, and the stack pass's notes of it.
  if [ "$finished" = 1 ] && [ "$stacked" = 0 ]; then
    if ! stack_forget "$name" "$card"; then
      STACK_WHY="$card is rebuilt on its default branch, but its stack record could not be dropped from $STORE, so ocnus task stack still names it."
      return 1
    fi
    rm -f "$(stack_tries "$name" "$card")" "$(stack_unstacked "$name" "$card")" "$(stack_told "$name" "$card")"
    STACK_REBUILT=$(stack_ids_said "$(printf '%s\n' $without | jq -Rcs 'split("\n") | map(select(length > 0))')")
    [ -n "$STACK_REBUILT" ] || STACK_REBUILT=$under
  fi
  return 0
}

# The one forced push in ocnus: a stacked slice's own branch $2, rebased in
# the worktree $1, pushed to origin with lease, against the commit $3 that
# GitHub had of it, which GitHub refuses when the branch has moved there
# since. What git said goes in STACK_PUSH_ERR, and it fails as git does.
# Task restack pushes so (stack_restack_run), and task handover, through
# stack_push_settled.
#   stack_lease_push <worktree> <branch> <lease>
STACK_PUSH_ERR=''
stack_lease_push() {
  local wt=$1 branch=$2 lease=$3
  STACK_PUSH_ERR=$(git -C "$wt" push -q --force-with-lease="$branch:$lease" origin "$branch" 2>&1)
}

# Whether a rebase of one repo of a card that task restack left to settle
# (stack_hold), in the worktree $2, is one onto the branch of the slice the
# repo sits on that is settled, so that pushing it and recording it at the
# commit it was rebased onto is what task restack would do with it
# (stack_restack_run): that slice, $3, the slice below or one further down,
# as its stacks row names it (stack_rows), has not merged here; its base,
# $4, that slice's branch, is not the default branch; the commit it rebased
# onto, $5, is a commit of that branch, as this machine last saw it there or
# here; GitHub
# had the card's own branch when it began, at the lease $6; and it is
# settled, the worktree on its branch, holding that commit. Task restack
# holds other rebases too, which it records otherwise: one onto the default
# branch, as once the slice below has merged, one onto a commit of the
# card's own branch, as when it takes a branch GitHub rewrote in a stack,
# and one being adopted or rebuilt on the default branch. It fails for
# them, and for one still under way.
#   stack_settled_below <space> <worktree> <the slice the repo sits on> <base> <onto> <lease>
stack_settled_below() {
  local name=$1 wt=$2 slice=$3 base=$4 onto=$5 lease=$6
  [ -n "$onto" ] && [ -n "$lease" ] && [ -n "$slice" ] && [ "$base" != "$(stack_default "$wt")" ] || return 1
  ! chain_merged "$name" "$slice" || return 1
  git -C "$wt" symbolic-ref -q HEAD >/dev/null 2>&1 || return 1
  git -C "$wt" merge-base --is-ancestor "$onto" HEAD 2>/dev/null || return 1
  git -C "$wt" merge-base --is-ancestor "$onto" "refs/remotes/origin/$base" 2>/dev/null ||
    git -C "$wt" merge-base --is-ancestor "$onto" "refs/heads/$base" 2>/dev/null
}

# Push a rebase of one repo of a stacked slice onto the slice below's
# branch that task restack left to settle (stack_hold), once it is settled,
# as task restack pushes it (stack_restack_run), but without bringing it up
# to date with a newer commit of the slice below: with lease, against the
# commit GitHub had of the branch when the rebase began, and then recorded
# at the commit it was rebased onto, which holds it no more (stack_record).
# Task handover pushes one so before it hands the slice over (handover.sh).
# It fails, saying why in STACK_WHY, having changed nothing, when the repo
# holds no such rebase, one onto the slice below's branch whose branch
# GitHub had, settled (stack_settled_below), and when the push fails, with STACK_HOW moved when GitHub refused
# it as the branch moved there since; and when the push went through but
# could not be recorded.
#   stack_push_settled <space> <card> <repo> <the repo's worktree in the card's task>
stack_push_settled() {
  local name=$1 card=$2 repo=$3 wt=$4 sep=$'\x1f' rows='' r='' below='' base='' sha='' at='' onto='' lease=''
  local slice='' found=0 branch='' err=''
  STACK_WHY='' STACK_HOW=''
  rows=$(stack_rows "$name" "$card") || rows=''
  while IFS=$sep read -r r below base sha at onto lease slice; do
    [ "$r" = "$repo" ] || continue
    found=1
    break
  done <<< "$rows"
  if [ "$found" = 0 ] || [ -z "$onto" ]; then
    STACK_WHY="$card has no rebase of $repo's branch that task restack left to settle, so nothing was pushed."
    return 1
  fi
  if ! stack_settled_below "$name" "$wt" "$slice" "$base" "$onto" "$lease" ||
      ! branch=$(git -C "$wt" symbolic-ref -q --short HEAD 2>/dev/null); then
    STACK_WHY="$card's rebase of $repo's branch onto ${onto:0:12}, which task restack left to settle, is not a settled rebase onto the slice below's branch $base whose branch $FORGE_NAME has, so nothing was pushed: settle it, and push it with: ocnus task restack $name $card"
    return 1
  fi
  if ! stack_lease_push "$wt" "$branch" "$lease"; then
    err=$STACK_PUSH_ERR
    case $err in
      *'stale info'* | *rejected*)
        STACK_HOW=moved
        STACK_WHY="$FORGE_NAME refused the push of $repo's $branch, since it has moved there since task restack began its rebase, when it was at ${lease:0:12}, so the branch was left as it was, there and here."
        ;;
      *)
        STACK_WHY="could not push $repo's $branch, so it was left as it was: $(printf '%s' "$err" | sed -n '/[^[:space:]]/{p;q;}')"
        ;;
    esac
    return 1
  fi
  if ! stack_record "$name" "$card" "$below" "$repo" "$base" "$onto" "$slice"; then
    STACK_WHY="$repo's $branch is pushed, rebased onto ${onto:0:12}, but that could not be recorded in $STORE."
    return 1
  fi
}

# Take the pull request of one repo of a card off its stack on GitHub, where
# ocnus has it in one (stack_linked), so that it can go into the default
# branch alone, before the repo is rebuilt there (stack_restack). GitHub is
# asked for the pull request first, as the stack may have changed there since
# it was recorded: one in no stack any more only has its link forgotten. Else
# GitHub takes every pull request that has not merged off the stack
# (forge_stacks unstack), as it has no call for one alone. The link of each
# one it took off is forgotten, whatever card it is of, and so is the row in
# the stacks table of a card that was at the bottom of that stack, which is
# at the bottom of none now. A slice above stays stacked on the slice below it,
# and the stack pass links its pull request again, into a new stack
# (stack_link). It fails, with why in STACK_WHY, when GitHub cannot be asked
# or refuses, with nothing changed, and when GitHub leaves the pull request
# in the stack, as it does one queued to merge. On a forge that makes no
# stacks, as GitLab (FORGE_STACKS), there is none to take it off.
#   stack_unlink <space> <card> <repo>
stack_unlink() {
  local name=$1 card=$2 repo=$3 url f stack='' kept='' k s r c mine not=''
  [ "$FORGE_STACKS" = 1 ] || return 0
  url=$(stack_linked "$name" "$card" "$repo" 2>/dev/null) || url=''
  [ -n "$url" ] || return 0
  if ! forge_pull "$url"; then
    STACK_WHY="$url, which is recorded as $repo's $FORGE_PULL in a stack on $FORGE_NAME, is not a ${FORGE_PULL}'s address, so nothing was changed."
    return 1
  fi
  if ! f=$(mktemp); then
    STACK_WHY="could not make a file for ${FORGE_NAME}'s answer."
    return 1
  fi
  if ! forge_stacks of "$f" "$url"; then
    rm -f "$f"
    STACK_WHY="$FORGE_NAME could not be asked whether $url is still in a stack: $FORGE_STACK_WHY, so nothing was changed."
    return 1
  fi
  stack=$FORGE_STACK
  case $stack in *[!0-9]*) stack='' ;; esac
  if [ -n "$stack" ]; then
    if ! forge_stacks unstack "$f" "$url" "$stack"; then
      rm -f "$f"
      STACK_WHY="$url could not be taken off its stack on $FORGE_NAME: $FORGE_STACK_WHY, so nothing was changed."
      return 1
    fi
    # The pull requests GitHub left in the stack, when it left any.
    kept=$FORGE_STACK_KEPT
  fi
  rm -f "$f"
  while IFS= read -r k; do
    [ -z "$k" ] || not="$not${not:+, }$(sql_str "$k")"
  done <<< "$kept"
  s=$(sql_str "$name") r=$(sql_str "$repo") c=$(sql_str "$card")
  mine="space = $s and repo = $r and (card = $c${stack:+ or stack = $stack})${not:+ and url not in ($not)}"
  if ! store -bail "$STORE" "begin immediate;
      delete from stacks where space = $s and repo = $r and below = ''
        and card in (select card from github_stacks where $mine);
      delete from github_stacks where $mine;
      commit;"; then
    STACK_WHY="$url is off its stack on $FORGE_NAME, but that could not be recorded in $STORE."
    return 1
  fi
  case $'\n'$kept$'\n' in
    *$'\n'"$url"$'\n'*)
      STACK_WHY="$FORGE_NAME left $url in its stack, as it does a $FORGE_PULL that is queued to merge, so $repo's branch was left as it was."
      return 1
      ;;
  esac
  return 0
}

# Whether GitHub has the pull request of the URL given going into the branch
# given, as it says (forge_stacks of). On a forge that makes no stacks, as
# GitLab (FORGE_STACKS), none is asked, and it fails.
#   stack_pull_into <the pull request's URL> <branch>
stack_pull_into() {
  local f ok=1
  [ "$FORGE_STACKS" = 1 ] || return 1
  forge_pull "$1" || return 1
  f=$(mktemp) || return 1
  if forge_stacks of "$f" "$1" && [ "$FORGE_BASE" = "$2" ]; then
    ok=0
  fi
  rm -f "$f"
  return "$ok"
}

# ocnus task restack <space> <card> [--onto-default]: bring a stacked card's
# branches up to date (stack_restack), and say what came of each repo. With
# --onto-default, the card is rebuilt on its default branch instead, without
# the work of the slice below it, whose pull request was closed without
# merging, and is stacked no more: what its agent runs when the human has it
# rebuild the slice (prompts/task-build.md). It stops, as die does, when a
# repo cannot be brought up to date, saying why.
task_restack() {
  local name=${1:-} card=${2:-} dir said mode=command
  [ "$#" -ge 2 ] && [ "$#" -le 3 ] || die "usage: ocnus task restack <space> <card> [--onto-default]"
  case ${3:-} in
    '') ;;
    --onto-default) mode=rebuild ;;
    *) die "unknown option for task restack: $3. Usage: ocnus task restack $name $card [--onto-default]" ;;
  esac
  dir=$(space_dir "$name")
  [[ $card =~ $CARD_RE ]] || die "'$card' is not a card ID like ABC-122. Usage: ocnus task restack $name <card> [--onto-default]"
  card=$(printf '%s' "$card" | tr '[:lower:]' '[:upper:]')
  have_sqlite || die "$SQLITE is not installed, so no stack is recorded on this machine."
  if ! stack_restack "$name" "$dir" "$card" "$mode"; then
    for said in ${STACK_SAID[@]+"${STACK_SAID[@]}"}; do say "  $said"; done
    die "$STACK_WHY"
  fi
  if [ -n "$STACK_REBUILT" ]; then
    say "$card is rebuilt on its default branch, without $STACK_REBUILT's work, and is stacked no more:"
  elif [ "$mode" = rebuild ]; then
    say "$card is rebuilt on its default branch in each repo that sat on a slice whose $FORGE_PULL was closed without merging, and stays on the slice it sits on in each other repo:"
  else
    say "$card's branches are up to date:"
  fi
  for said in ${STACK_SAID[@]+"${STACK_SAID[@]}"}; do say "  $said"; done
}

# --- the stack pass ---------------------------------------------------------

# The note the stack pass leaves once it has asked Linear for the cards a
# card blocks, and the one it keeps of each repo of a card it could not move
# into the default branch, a line each: the repo, then the commit it tried
# to put it on.
stack_note() { printf '%s/merges/%s/%s.above' "$ENT_HOME" "$1" "$2"; }
stack_tries() { printf '%s/merges/%s/%s.restack' "$ENT_HOME" "$1" "$2"; }
# The note it keeps of each pull request below a card, closed without
# merging, that it told the card's agent of, a line each: its URL
# (stack_closed).
stack_told() { printf '%s/merges/%s/%s.closed' "$ENT_HOME" "$1" "$2"; }
# The note it keeps of the wait for the pull request below that it woke a
# card's agent for, once that one opened, the slice below merged, or the
# slice below could no longer open it: the id of the card's pr waiting
# hand-off (stack_waits).
stack_opened() { printf '%s/merges/%s/%s.opened' "$ENT_HOME" "$1" "$2"; }
# The note of each repo of a card that `task restack --onto-default` rebuilt
# on its default branch without the work of the slice it sat on, whose pull
# request was closed without merging, a line each: the repo, then that slice.
# A repo noted is never stacked on that slice's branch again (stack_adopt),
# though the card stays stacked in another repo, on a slice whose pull
# request is open.
stack_dropped() { printf '%s/merges/%s/%s.rebuilt' "$ENT_HOME" "$1" "$2"; }

# Note that a repo of a card is rebuilt without a slice's work (stack_dropped).
# It fails, saying so, when the note cannot be written.
#   stack_drop_note <space> <card> <repo> <the slice>
stack_drop_note() {
  local note
  note=$(stack_dropped "$1" "$2")
  mkdir -p "${note%/*}" && printf '%s %s\n' "$3" "$4" >> "$note" && return 0
  say "could not note in $note that $2's $3 is rebuilt without $4's work, so it may be stacked on $4's branch again"
  return 1
}

# Whether the stack pass tried a repo of a card at this commit before.
#   stack_tried <space> <card> <repo> <commit>
stack_tried() { grep -qxF "$3 $4" "$(stack_tries "$1" "$2")" 2>/dev/null; }

# Whether a card's .restack note has a line for the repo: the stack pass has
# tried it, and woken its agent for it, or found no pull request to wake it
# for.
#   stack_woke <the card's .restack note> <repo>
stack_woke() { awk -v r="$2" '$1 == r { found = 1 } END { exit !found }' "$1" 2>/dev/null; }

# Note in a card's .restack note that the stack pass tried the repo at the
# commit, in place of any line the repo had. It fails, saying so, when the
# note cannot be written.
#   stack_try_note <the card's .restack note> <repo> <commit> <card>
stack_try_note() {
  mkdir -p "${1%/*}" &&
    { awk -v r="$2" '$1 != r' "$1" 2>/dev/null || true; printf '%s %s\n' "$2" "$3"; } > "$1.new" &&
    mv -f "$1.new" "$1" && return 0
  say "could not note in $1 that $4's $2 was tried"
  return 1
}

# Drop each line of a card's .restack note whose commit its repo's branch
# holds now, as once its agent has settled the conflict it was woken for:
# a later change below that conflicts is a new conflict, and wakes it again.
# The note goes once it has no line left.
#   stack_settled <the card's .restack note> <the task's folder>
stack_settled() {
  local tries=$1 tdir=$2 repo tip kept='' dropped=0
  [ -f "$tries" ] || return 0
  while read -r repo tip; do
    [ -n "$tip" ] || continue
    if git -C "$tdir/$repo" merge-base --is-ancestor "$tip" HEAD 2>/dev/null; then
      dropped=1
      continue
    fi
    kept="$kept$repo $tip"$'\n'
  done < "$tries"
  [ "$dropped" = 1 ] || return 0
  if [ -n "$kept" ]; then printf '%s' "$kept" > "$tries"; else rm -f "$tries"; fi
}

# Each card past its review step, in every space, that the stack pass has
# not asked Linear about yet: its space, the unit separator, then the card, a
# line each. A card whose merge is the last thing recorded of it is past all
# that: the chain starts what its merge frees.
stack_pending() {
  local rows sep=$'\x1f' space card
  [ -e "$STORE" ] || return 0
  rows=$(store -separator "$sep" "$STORE" "select space, card from (
      select space, card, step, status, next,
        row_number() over (partition by space, card order by id desc) as nth
      from handoffs) as h
    where nth = 1 and not (step = 'pr' and status = 'done' and coalesce(next, '') = 'merged')
      and exists (select 1 from handoffs r where r.space = h.space and r.card = h.card
        and r.step = 'review' and r.status = 'done' and r.next = 'pr')
    order by space, card;") || return 1
  while IFS=$sep read -r space card; do
    [ -n "$card" ] || continue
    [ -e "$(stack_note "$space" "$card")" ] || printf '%s%s%s\n' "$space" "$sep" "$card"
  done <<< "$rows"
}

# Whether a stacked start is due, for merges_wake and task_merges: stacking
# is on, a Linear key is saved, the forge's tool (forge_cli) and jq are
# there, as the watch needs both, and a card past its review step waits for
# the stack pass.
stack_due() {
  have_sqlite || return 1
  [ -n "${LINEAR_API_KEY:-}" ] || return 1
  forge_cli && command -v jq >/dev/null 2>&1 || return 1
  settings_load 2>/dev/null && [ "$SET_STACK" = true ] || return 1
  [ -n "$(stack_pending 2>/dev/null)" ]
}

# The stacked cards whose stack is open, in every space: the space, the unit
# separator, then the card, a line each, each card after the slice below it
# and after each slice a repo of it sits on, so that a slice the stack pass
# moves onto a change below is a moved base for the slice above it in the
# same pass. A card's stack is open while its task is on this machine, its
# merge is not recorded, and the merge of its slice below, or of a slice a
# repo of it sits on, is not recorded: its branches sit on those slices'
# branches, and a change pushed there is for it to take (stack_follow). A card whose latest
# hand-off is failed is left out, as its work is left as it is for the
# human, until its agent records another, and so is one whose latest row is
# its handover (handover.sh): its stack is another machine's now, and a task
# a handover left behind here keeps no stack open. Its task is a folder, or
# a link to one, as task_folder finds it (task_folders' folder rule, in
# finish.sh).
stack_cards() {
  local rows sep=$'\x1f' space card
  stack_has_table || return 0
  rows=$(store -separator "$sep" "$STORE" "with recursive
      latest as (
        select space, card, step, status, coalesce(next, '') as next from (
          select space, card, step, status, next,
            row_number() over (partition by space, card order by id desc) as nth
          from handoffs)
        where nth = 1),
      sits as (
        select space, card, below as slice from stacks
        union
        select space, card, $(stack_slice_sql) from stacks where $(stack_slice_sql) <> ''),
      open as (
        select distinct s.space, s.card, s.slice from sits s
        where not exists (select 1 from latest l where l.space = s.space and l.card = s.card
            and (l.status = 'failed' or l.step = 'handover' or (l.status = 'done' and l.next = 'merged')))
          and not exists (select 1 from latest l where l.space = s.space and l.card = s.slice
            and l.status = 'done' and l.next = 'merged')),
      depth (space, card, n) as (
        select space, card, 0 from open
        union all
        select o.space, o.card, d.n + 1 from open o join depth d on o.space = d.space and o.slice = d.card
        where d.n < 50)
    select space, card from depth group by space, card order by max(n), space, card;") || return 1
  while IFS=$sep read -r space card; do
    [ -n "$card" ] || continue
    task_folders "$SPACES/$space" "$card" folder
    [ "${#TASK_FOLDERS[@]}" = 0 ] || printf '%s%s%s\n' "$space" "$sep" "$card"
  done <<< "$rows"
}

# Whether a stack is open, for merges_wake and task_merges, so that the
# watch runs while one is, whether or not a card waits on its merge:
# stacking is on, the forge's tool (forge_cli) and jq are there, as the
# watch needs both, and stack_cards lists a card.
stack_open() {
  have_sqlite || return 1
  forge_cli && command -v jq >/dev/null 2>&1 || return 1
  settings_load 2>/dev/null && [ "$SET_STACK" = true ] || return 1
  [ -n "$(stack_cards 2>/dev/null)" ]
}

# The stack pass's starts: for each card stack_pending lists, ask Linear once
# for the cards it blocks, and start each one that is ready through
# chain_start, whatever the chain is set to. With stacking on, the slice
# above a card past its review step is ready once every other card that
# blocks it is done, and starts on the card's branches (task_start). The
# note goes under merges/ once Linear has answered and every card that was
# ready has started; a card whose question Linear could not answer, or one of
# whose cards could not be started, gets none, so the next pass asks again.
# What became of each card is said, a line each, and nothing is recorded: a
# card that starts records its own start.
stack_starts() {
  local pending sep=$'\x1f' space card found
  settings_load 2>/dev/null && [ "$SET_STACK" = true ] || return 0
  [ -n "${LINEAR_API_KEY:-}" ] || return 0
  pending=$(stack_pending) || return 0
  while IFS=$sep read -r space card; do
    [ -n "$card" ] || continue
    say "Looking for the slice above $card in '$space', which has passed its review step"
    # Only the last line is the answer: anything before it was said on stderr.
    if ! found=$(linear_blocks "$card" 2>&1); then
      say "the cards $card blocks were not looked for: $(first_sentence "$found")"
      continue
    fi
    found=${found##*$'\n'}
    [ "$(printf '%s' "$found" | jq -r '.cut' 2>/dev/null)" != true ] ||
      say "$card blocks more cards in Linear than ocnus reads at once, so some were not looked at"
    chain_start "$found" "$space"
    [ "$CHAIN_FAILED" = 0 ] || continue
    merges_write "$space/$card.above" "$(date +%s)"
  done <<< "$pending"
}

# Whether nothing of a stacked card is to be brought up to date onto a change
# below, as the stack pass's follow would at the end of this pass
# (stack_moves), each base fetched now: no repo's base has a commit its
# branch does not hold, and no repo is to be stacked on a slice below that
# has come to change it, or on a nearer slice. The watch asks the human to
# merge such a card's pull requests only then (merges_checking), so that it
# never asks on the checks of a head the follow replaces. It fails for a card
# with a rebase left to settle, or a repo whose worktree is gone.
#   stack_current <space> <the space's folder> <card>
stack_current() {
  local name=$1 dir=$2 card=$3 sep=$'\x1f' rows tdir repo onto
  rows=$(stack_rows "$name" "$card") || return 1
  tdir=$(task_folder "$dir" "$card" 2>/dev/null) || return 1
  while IFS=$sep read -r repo _ _ _ _ onto _ _; do
    [ -n "$repo" ] || continue
    [ -z "$onto" ] && [ -e "$tdir/$repo/.git" ] || return 1
  done <<< "$rows"
  ! stack_moves "$name" "$dir" "$card" "$tdir" "$rows"
}

# The stack pass's move of a card that waits on its merge, in merges_check:
# once the merge of a slice a repo of the card sits on is recorded, the slice
# below or one further down, each repo of the card still on that slice's
# branch is brought up to date onto the default branch, and its pull request
# moved there (stack_restack), but only while no agent
# is at work in the task's tab, closed, none, idle or done (card_seen), and
# in worktrees with no changes. Else it waits for a later pass. A rebase that
# conflicts, or a push GitHub refuses, wakes the agent once for that pull
# request (agent_wake), and the repo is tried again only once its base has a
# new commit. A card with a rebase left to settle is left to whoever ran
# `task restack`. A card whose repos are all on the branches of slices that
# have not merged is taken too, though nothing is moved: its open pull requests are
# linked into a stack on GitHub with the ones below them (stack_link), and a
# conflict GitHub shows for its pull request comes of a change pushed below,
# which stack_follow brings in, or wakes its agent for, so that the pass
# sends no wake of its own for it.
#
# A pull request in a stack on GitHub is moved into the default branch by
# GitHub once the one below has merged: the pass takes its branch as GitHub
# rebased it, and records it on the default branch once GitHub has moved it,
# with neither a rebase nor a push of its own. Till then the card is not
# taken, so that a conflict GitHub shows wakes its agent as any does. The
# bottom slice of a stack on GitHub is taken when the default branch has
# moved ahead of it: GitHub merges a stack only while each branch in it
# sits on the newest commit of the one below, so it is rebased onto the
# default branch and pushed with lease, as above, and stack_follow brings
# each slice above it onto it at the end of the same pass. With stacking off
# it does nothing.
#   stack_move <space> <the space's folder> <card> <the card's lines of forge_pulls>
stack_move() {
  local name=$1 dir=$2 card=$3 lines=$4 rows tdir sep=$'\x1f' repo below base sha at stacked=0 low under=
  local j=0 key state rest file rc=0 said url msg tries links bottom=0 behind=0 wt default tip why r slice gone=''
  STACK_TOOK=0 STACK_LINKED=0
  settings_load 2>/dev/null && [ "$SET_STACK" = true ] || return 0
  rows=$(stack_rows "$name" "$card") || return 0
  [ -n "$rows" ] || return 0
  tdir=$(task_folder "$dir" "$card" 2>/dev/null) || return 0
  links=$(stack_links "$name" "$card" 2>/dev/null) || links=''
  # Each repo on a slice's branch, and the first slice of them whose merge
  # is recorded, which the card's repos on its branch move off.
  while IFS=$sep read -r repo below base sha at _ _ slice; do
    [ -n "$repo" ] && [ -e "$tdir/$repo/.git" ] || continue
    under=$below
    if [ "$base" != "$(stack_default "$tdir/$repo")" ]; then
      stacked=1
      [ -n "$gone" ] || [ -z "$slice" ] || ! chain_merged "$name" "$slice" || gone=$slice
    elif [ -n "$(stack_link_of "$links" "$repo")" ]; then
      bottom=1
    fi
  done <<< "$rows"
  [ "$stacked" = 1 ] || [ "$bottom" = 1 ] || return 0
  # Each worktree's pull request, as this pass saw it: the card's lines of
  # forge_pulls are in the order of its worktrees.
  task_worktrees "$dir" "$tdir" "$card" || return 0
  file=$(mktemp) || return 0
  while read -r key state rest; do
    [ "$j" -lt "${#TASK_WTS[@]}" ] || break
    printf '%s %s %s\n' "${TASK_WTS[j]##*/}" "$state" "$rest" >> "$file"
    j=$((j + 1))
  done < "$lines"
  if [ "$stacked" = 1 ] && [ -z "$gone" ]; then
    STACK_TOOK=1 STACK_LINKED=1
    stack_link "$name" "$dir" "$card" "$tdir" "$rows" "$file"
    rm -f "$file"
    return 0
  fi
  [ -z "$gone" ] || under=$gone
  # The bottom slice of a stack on GitHub is taken only once the default
  # branch has a commit that a repo's branch does not hold. Only the default
  # branch is fetched, so that what this machine last saw of the slice's own
  # branch on GitHub is still the lease its push is made with.
  why="$under has merged"
  if [ "$stacked" = 0 ]; then
    while IFS=$sep read -r repo below base sha at _; do
      [ -n "$repo" ] || continue
      wt=$tdir/$repo
      [ -e "$wt/.git" ] && [ -n "$(stack_link_of "$links" "$repo")" ] || continue
      default=$(stack_default "$wt")
      ! has_origin "$wt" || git -C "$wt" fetch -q origin "$default" </dev/null 2>/dev/null || true
      tip=$(git -C "$wt" rev-parse -q --verify "refs/remotes/origin/$default^{commit}" 2>/dev/null) || continue
      git -C "$wt" merge-base --is-ancestor "$tip" HEAD 2>/dev/null || behind=1
    done <<< "$rows"
    if [ "$behind" = 0 ]; then
      rm -f "$file"
      return 0
    fi
    why='its default branch has moved ahead'
  fi
  [ "$AGENTS_ON" = 1 ] || { rm -f "$file"; return 0; }
  STACK_TOOK=1
  low=$(printf '%s' "$card" | tr '[:upper:]' '[:lower:]')
  card_seen "$card" "$low" pr
  case $AGENT_SEEN in
    closed | none | idle | done) ;;
    *)
      if [ "$stacked" = 1 ]; then
        say "$card in '$name': $under has merged, but its agent is at work, so its ${FORGE_PULL}s move into the default branch at a later pass"
      else
        say "$card in '$name': its default branch has moved ahead, but its agent is at work, so its stack on $FORGE_NAME is brought up to date with it at a later pass"
      fi
      rm -f "$file"
      return 0
      ;;
  esac
  stack_restack "$name" "$dir" "$card" watch "$file" || rc=$?
  url=$(awk -v r="$STACK_REPO" '$1 == r && ($2 == "open" || $2 == "ready" || $2 == "conflict") { print $3; exit }' "$file")
  rm -f "$file"
  for said in ${STACK_SAID[@]+"${STACK_SAID[@]}"}; do say "$card in '$name': $why, so $said"; done
  for r in ${STACK_WAIT[@]+"${STACK_WAIT[@]}"}; do
    say "$card in '$name': $under has merged, and $r's $FORGE_PULL is in a stack on $FORGE_NAME, which moves it into the default branch, rebased there, as it has not yet"
  done
  tries=$(stack_tries "$name" "$card")
  case $rc in
    0)
      rm -f "$tries"
      # A card that waits on GitHub alone is not the pass's: a conflict
      # GitHub shows for it wakes its agent as any does.
      [ "${#STACK_SAID[@]}" -gt 0 ] || [ "${#STACK_WAIT[@]}" = 0 ] || STACK_TOOK=0
      return 0
      ;;
    2) return 0 ;;
  esac
  case $STACK_HOW in
    conflict | moved) ;;
    *) say "$card in '$name': $STACK_WHY Trying again at the next pass."; return 0 ;;
  esac
  # The agent is woken once for the pull request, the first time a repo of
  # it could not be moved; while it cannot be woken, as with its tab closed
  # and no session to resume (agent_wake, in merges.sh), the next pass tries
  # the repo again. Once woken, the repo is noted as tried
  # at this commit, so that the next pass leaves it for the agent.
  say "$card in '$name': $STACK_WHY"
  if ! stack_woke "$tries" "$STACK_REPO" && [ -n "$url" ]; then
    if [ "$stacked" = 1 ]; then
      msg="ocnus-merges: $url could not be moved into its default branch once the $FORGE_PULL below it merged: $STACK_WHY Bring it up to date with ocnus task restack $name $card, as sdlc-pr says."
    else
      msg="ocnus-merges: $url is at the bottom of a stack on $FORGE_NAME, which merges only once it is up to date with its default branch, and that has moved ahead, but it could not be brought up to date: $STACK_WHY Bring it up to date with ocnus task restack $name $card, as sdlc-pr says."
    fi
    agent_wake "$name" "$card" "$low" "$msg" || return 0
    say "$card in '$name': $url could not be moved, so its agent is $WAKE_HOW"
  fi
  stack_try_note "$tries" "$STACK_REPO" "$STACK_TIP" "$card" || true
}

# The note the stack pass keeps of each repo of a card whose pull request it
# did not link into a stack on GitHub for good, a line each: the repo, then
# why, as GitHub said it. The pull request stays into the slice below's
# branch, as with stacks off, and the pass asks GitHub about it no more.
stack_unstacked() { printf '%s/merges/%s/%s.unstacked' "$ENT_HOME" "$1" "$2"; }

# Whether a note of the stack pass has a line for the repo.
#   stack_noted <the note> <repo>
stack_noted() { awk -v r="$2" '$1 == r { found = 1 } END { exit !found }' "$1" 2>/dev/null; }

# Note in a card's .unstacked note that a repo's pull request was not linked
# into a stack on GitHub, and why, and say so. It fails, saying so, when the
# note cannot be written.
#   stack_unstack <space> <card> <repo> <the pull request's URL> <why> <the branch it goes into>
stack_unstack() {
  local note
  note=$(stack_unstacked "$1" "$2")
  say "$2 in '$1': $4 was not put in a stack on $FORGE_NAME: $5. It goes into $6 as it is."
  mkdir -p "${note%/*}" && printf '%s %s\n' "$3" "$5" >> "$note" && return 0
  say "could not note in $note that $2's $3 is in no stack on $FORGE_NAME, so $FORGE_NAME is asked again at the next pass"
  return 1
}

# The stack pass's link of a stacked card's open pull requests into a stack
# on GitHub, with the pull request below each, while no slice it sits on has
# merged (stack_move): for each repo still on a slice's branch, the slice
# below's or one further down's, whose
# pull request the pass saw open, that is not linked yet, nor noted as one
# that GitHub would not link (stack_unstacked). It asks GitHub for the pull
# request's stack, and for the newest pull request of the branch it goes
# into, the one below (forge_stacks of and below). One in a stack already, as
# one made on GitHub, is only recorded. Else it goes on top of the stack of
# the one below, when that is in one, or in a new stack with it, when that
# goes into the default branch itself (forge_stacks add). Then both are
# recorded (stack_link_record), and the one below, once it is at the bottom
# of a stack, gets a row of its own in the stacks table, on the default
# branch, so that it is brought up to date with it (stack_move). A pull
# request below that is not in a stack waits for it to be linked first, at
# its own card's turn, unless it was noted as one GitHub would not link: then
# this one is noted too. When GitHub refuses, as where stacks are not turned
# on for the repo, or the pull request below was closed
# (FORGE_STACK_REFUSED), it is noted with why, and its pull request stays as
# it is, into the slice below's branch. A call that fails, or a stack that
# another change holds, is made again at the next pass. What came of each is
# said. On a forge that makes no stacks, as GitLab (FORGE_STACKS), it does
# nothing: each pull request stays into the slice below's branch, and no note
# is written.
#   stack_link <space> <the space's folder> <card> <the task's folder> <the card's stack_rows> <the pull requests, a line each: the repo, its state, its URL>
stack_link() {
  local name=$1 dir=$2 card=$3 tdir=$4 rows=$5 file=$6 sep=$'\x1f' repo below base sha at wt default slice
  local note state url scratch stack bn burl bstate bmerged bbase bstack
  [ "$FORGE_STACKS" = 1 ] || return 0
  note=$(stack_unstacked "$name" "$card")
  scratch=$(mktemp -d) || return 0
  while IFS=$sep read -r repo below base sha at _ _ slice; do
    [ -n "$repo" ] || continue
    wt=$tdir/$repo
    [ -e "$wt/.git" ] || continue
    default=$(stack_default "$wt")
    [ "$base" != "$default" ] || continue
    # The slice whose pull request is below this one: the slice the repo
    # sits on, the slice below or one further down.
    slice=${slice:-$below}
    [ -z "$(stack_linked "$name" "$card" "$repo" 2>/dev/null)" ] || continue
    ! stack_noted "$note" "$repo" || continue
    state='' url=''
    read -r state url < <(awk -v r="$repo" '$1 == r { $1 = ""; sub(/^ /, ""); print; exit }' "$file") || true
    case $state in open | ready | conflict) ;; *) continue ;; esac
    forge_pull "$url" || continue
    if ! forge_stacks of "$scratch/own" "$url" ||
      ! forge_stacks below "$scratch/below" "$url" "$base"; then
      say "$card in '$name': $FORGE_NAME could not be asked whether $url is in a stack: $FORGE_STACK_WHY. Trying again at the next pass."
      continue
    fi
    stack=$FORGE_STACK
    bn='' burl='' bstate='' bmerged='' bbase='' bstack=''
    read -r bn burl bstate bmerged bbase bstack <<< "$FORGE_BELOW" || true
    # In a stack already: recorded, with the one below when it is in the
    # same stack.
    if [ -n "$stack" ]; then
      stack_link_record "$name" "$card" "$repo" "$url" "$stack" || continue
      [ "$bstack" != "$stack" ] || stack_link_below "$name" "$dir" "$slice" "$repo" "$burl" "$stack" "$bbase"
      say "$card in '$name': $url is in a stack on $FORGE_NAME"
      continue
    fi
    case $bstate in
      '') continue ;;
      closed)
        # One merged into the default branch is recorded at its own turn.
        if [ "$bmerged" = - ]; then
          stack_unstack "$name" "$card" "$repo" "$url" "the $FORGE_PULL below it, $burl, was closed without merging" "$base" || true
        elif [ "$bbase" != "$default" ]; then
          stack_unstack "$name" "$card" "$repo" "$url" "the $FORGE_PULL below it, $burl, has merged into $bbase" "$base" || true
        fi
        continue
        ;;
    esac
    # One below in no stack, that goes into another slice's branch, waits to
    # be linked at its own card's turn, unless GitHub would not link it.
    if [ "$bstack" = - ] && [ "$bbase" != "$default" ]; then
      if stack_noted "$(stack_unstacked "$name" "$slice")" "$repo"; then
        stack_unstack "$name" "$card" "$repo" "$url" "the $FORGE_PULL below it, $burl, is in no stack on $FORGE_NAME" "$base" || true
      fi
      continue
    fi
    # A slice above this one whose pull request is in the stack of the one
    # below, and is to move off it onto this card's branch, holds the place
    # this one would take there, which GitHub gives one pull request alone:
    # this one waits for it to move (stack_above_moving), so that GitHub
    # never refuses it a place it is about to have.
    if [ "$bstack" != - ] && stack_above_moving "$name" "$dir" "$card" "$repo" "$bstack"; then
      say "$card in '$name': $url waits to be put in a stack on $FORGE_NAME until the $FORGE_PULL of a slice above it moves off the stack of $burl"
      continue
    fi
    if ! forge_stacks add "$scratch/stack" "$url" "$bn" "$bstack"; then
      if [ "$FORGE_STACK_REFUSED" = 1 ]; then
        stack_unstack "$name" "$card" "$repo" "$url" "$FORGE_NAME would not stack it on $burl: $FORGE_STACK_WHY" "$base" || true
      else
        say "$card in '$name': $url could not be put in a stack on $FORGE_NAME yet: $FORGE_STACK_WHY. Trying again at the next pass."
      fi
      continue
    fi
    stack=$FORGE_STACK
    if ! stack_link_record "$name" "$card" "$repo" "$url" "$stack"; then
      say "$card in '$name': $url is in a stack on $FORGE_NAME now, but that could not be recorded in $STORE"
      continue
    fi
    stack_link_below "$name" "$dir" "$slice" "$repo" "$burl" "$stack" "$bbase"
    say "$card in '$name': $url is in a stack on $FORGE_NAME now, on $burl"
  done <<< "$rows"
  rm -rf "$scratch"
}

# Whether the stack on GitHub of the number given, in a repo, holds the pull
# request of another card that is to move off it onto the branch of the card
# given (stack_moving_onto), as a slice above that card does once that card
# has come to change the repo, while it sits on a slice further down. Its
# pull request is taken off the stack as it moves (stack_restack), and only
# then has the card's pull request a place in a stack on the one below
# (stack_link).
#   stack_above_moving <space> <the space's folder> <card> <repo> <the stack's number>
stack_above_moving() {
  local re='^[0-9]+$' other=''
  [[ $5 =~ $re ]] && stack_has_links || return 1
  while IFS= read -r other; do
    [ -n "$other" ] || continue
    ! stack_moving_onto "$1" "$2" "$other" "$4" "$3" || return 0
  done < <(store "$STORE" "select card from github_stacks where space = $(sql_str "$1") and repo = $(sql_str "$4")
    and stack = $5 and card <> $(sql_str "$3") order by card;" 2>/dev/null)
  return 1
}

# Whether a card's repo, on the branch of a slice further down than its
# slice below, is to move onto the branch of the slice given, a nearer slice
# that has come to change it (stack_adopt, given the slice it sits on), as
# stack_restack moves it: not while the card is being rebuilt, nor once the
# slice it sits on has merged. One whose rebase there is left to settle
# counts while the slice given is nearer than the one it sits on
# (stack_further), as it may move there once settled.
#   stack_moving_onto <space> <the space's folder> <card> <repo> <the slice>
stack_moving_onto() {
  local space=$1 dir=$2 card=$3 repo=$4 want=$5 sep=$'\x1f' rows='' tdir='' r='' below='' base='' sha='' onto='' slice=''
  local wt='' found=''
  rows=$(stack_rows "$space" "$card" 2>/dev/null) && [ -n "$rows" ] || return 1
  tdir=$(task_folder "$dir" "$card" 2>/dev/null) || return 1
  ! stack_rebuilds "$space" "$card" "$tdir" "$rows" || return 1
  while IFS=$sep read -r r below base sha _ onto _ slice; do
    [ "$r" = "$repo" ] || continue
    wt=$tdir/$repo
    [ -e "$wt/.git" ] && [ -n "$below" ] && [ "$base" != "$(stack_default "$wt")" ] || return 1
    slice=${slice:-$below}
    [ "$slice" != "$below" ] && [ "$slice" != "$want" ] && ! chain_merged "$space" "$slice" || return 1
    if [ -n "$onto" ]; then
      stack_further "$space" "$want" "$slice"
      return
    fi
    found=$(stack_adopt "$space" "$dir" "$below" "$repo" "$wt" "$sha" "$card" "$slice") || return 1
    [ "${found%% *}" = "$want" ]
    return
  done <<< "$rows"
  return 1
}

# Record the pull request below one that stack_link put in a stack on GitHub,
# of the slice the repo sits on, the slice below or one further down, in the
# same stack. When it goes into the default
# branch, so that it is at the bottom of the stack, and its task here has no
# row in the stacks table for the repo, it gets one: on the default branch,
# at the commit where its branch meets it, with no slice below.
#   stack_link_below <space> <the space's folder> <the slice the repo sits on> <repo> <its pull request's URL> <the stack's number> <the branch it goes into>
stack_link_below() {
  local name=$1 dir=$2 below=$3 repo=$4 url=$5 stack=$6 into=$7 bdir bwt default mb
  [ -n "$url" ] && [ -n "$below" ] || return 0
  stack_link_record "$name" "$below" "$repo" "$url" "$stack" || return 0
  bdir=$(task_folder "$dir" "$below" 2>/dev/null) || return 0
  bwt=$bdir/$repo
  [ -e "$bwt/.git" ] || return 0
  default=$(stack_default "$bwt")
  [ "$into" = "$default" ] || return 0
  [ -z "$(stack_rows "$name" "$below" 2>/dev/null | awk -F $'\x1f' -v r="$repo" '$1 == r')" ] || return 0
  mb=$(git -C "$bwt" merge-base HEAD "refs/remotes/origin/$default" 2>/dev/null) || return 0
  stack_record "$name" "$below" '' "$repo" "$default" "$mb" ||
    say "$below in '$name': could not record in $STORE that its $repo is at the bottom of a stack on $FORGE_NAME, so it is not brought up to date with $default"
}

# Bring each worktree of a card whose pull request is in a stack on GitHub
# in line with the head of that pull request, as GitHub merged it, before the
# card's task is finished (merge_finish, in merges.sh): GitHub's own rebase of
# the stack may have rewritten its branch after the worktree last took it,
# and `task finish` removes only a worktree whose commits are all in the
# default branch or in that head (finish_landed, in finish.sh). The head is fetched from GitHub's ref for the pull request
# (forge_head_ref), or else from its branch. A worktree is moved to it only
# when it has no changes, and holds no commit of its own that GitHub's head
# lacks, as git cherry tells by what each commit changes: so nothing is lost.
# Else it is left, and `task finish` says what is in the way. What it moved
# is said. On a forge that makes no stacks, as GitLab (FORGE_STACKS), no
# merge is a stack's, and it does nothing.
#   stack_finish <space> <card>
stack_finish() {
  local name=$1 card=$2 dir tdir links sep=$'\x1f' repo url stack wt branch head default from ref=''
  [ "$FORGE_STACKS" = 1 ] || return 0
  links=$(stack_links "$name" "$card" 2>/dev/null) || return 0
  [ -n "$links" ] && [ -d "$SPACES/$name" ] || return 0
  dir=$(cd -P "$SPACES/$name" && pwd) || return 0
  tdir=$(task_folder "$dir" "$card" 2>/dev/null) || return 0
  while IFS=$sep read -r repo url stack; do
    [ -n "$repo" ] || continue
    wt=$tdir/$repo
    [ -e "$wt/.git" ] && ref=$(forge_head_ref "$url") || continue
    [ -z "$(git -C "$wt" status --porcelain --untracked-files=no 2>/dev/null)" ] || continue
    branch=$(git -C "$wt" symbolic-ref -q --short HEAD 2>/dev/null) || continue
    git -C "$wt" fetch -q origin "$ref" </dev/null 2>/dev/null ||
      git -C "$wt" fetch -q origin "$branch" </dev/null 2>/dev/null || continue
    head=$(git -C "$wt" rev-parse -q --verify 'FETCH_HEAD^{commit}' 2>/dev/null) || continue
    [ "$head" != "$(git -C "$wt" rev-parse HEAD 2>/dev/null)" ] || continue
    ! git -C "$wt" merge-base --is-ancestor "$head" HEAD 2>/dev/null || continue
    default=$(stack_default "$wt")
    from=$(git -C "$wt" merge-base HEAD "refs/remotes/origin/$default" 2>/dev/null) || continue
    [ -z "$(git -C "$wt" cherry "$head" HEAD "$from" 2>/dev/null | grep '^+' || true)" ] || continue
    git -C "$wt" reset -q --hard "$head" 2>/dev/null || continue
    say "  stack     $repo's worktree was moved to ${head:0:12}, the head of $url as $FORGE_NAME merged it"
  done <<< "$links"
}

# Whether a stacked card's branches are to be brought up to date onto a
# change below, as the stack pass's follow does (stack_follow), fetching each
# base: a repo whose base has a commit its branch does not hold. Only the
# base is fetched, so that what this machine last saw of the slice's own
# branch on GitHub is still the lease its push is made with. A repo on its
# default branch that a slice below has come to change, to be stacked on the
# nearest such slice's branch (stack_adopt), counts as one whose base moved,
# but while the card is being rebuilt, and so does one on the branch of a
# slice further down than the slice below, once a nearer slice has come to
# change it (stack_adopt, given the slice it sits on), whether or not its
# pull request is in a stack on GitHub, which it is taken off then
# (stack_restack). A repo with a rebase left to settle is not counted. It
# succeeds when one is to move, with STACK_MOVES_UNDER the slice whose
# branch moved, the first such, as the pass says it, and leaves in
# STACK_MOVES_BELOW the slice below the card, either way.
#   stack_moves <space> <the space's folder> <card> <the task's folder> <the card's lines of stack_rows>
STACK_MOVES_UNDER='' STACK_MOVES_BELOW=''
stack_moves() {
  local space=$1 dir=$2 card=$3 tdir=$4 rows=$5 sep=$'\x1f' repo below base sha at onto held slice wt
  local tipref tip found moved=0 under='' building=0 cbelow=''
  ! stack_rebuilds "$space" "$card" "$tdir" "$rows" || building=1
  while IFS=$sep read -r repo below base sha at onto held slice; do
    [ -n "$repo" ] || continue
    [ -z "$below" ] || cbelow=$below
    wt=$tdir/$repo
    [ -e "$wt/.git" ] && [ -z "$onto" ] || continue
    if [ "$base" = "$(stack_default "$wt")" ]; then
      [ "$building" = 0 ] && [ -z "$(stack_linked "$space" "$card" "$repo" 2>/dev/null)" ] &&
        slice=$(stack_adopt "$space" "$dir" "$below" "$repo" "$wt" "$sha" "$card") || continue
      [ "$moved" = 1 ] || under=${slice%% *}
      moved=1
      continue
    fi
    slice=${slice:-$below}
    if [ "$building" = 0 ] && [ "$slice" != "$below" ] && ! chain_merged "$space" "$slice" &&
      found=$(stack_adopt "$space" "$dir" "$below" "$repo" "$wt" "$sha" "$card" "$slice"); then
      [ "$moved" = 1 ] || under=${found%% *}
      moved=1
      continue
    fi
    ! has_origin "$wt" || git -C "$wt" fetch -q origin "$base" </dev/null 2>/dev/null || true
    tipref=refs/remotes/origin/$base
    resolves "$wt" "$tipref" || tipref=refs/heads/$base
    tip=$(git -C "$wt" rev-parse -q --verify "$tipref^{commit}" 2>/dev/null) || continue
    ! git -C "$wt" merge-base --is-ancestor "$tip" HEAD 2>/dev/null || continue
    [ "$(git -C "$wt" rev-parse HEAD 2>/dev/null)" = "$sha" ] ||
      ! git -C "$wt" merge-base --is-ancestor HEAD "$tip" 2>/dev/null || continue
    [ "$moved" = 1 ] || under=$slice
    moved=1
  done <<< "$rows"
  STACK_MOVES_UNDER=$under STACK_MOVES_BELOW=$cbelow
  [ "$moved" = 1 ]
}

# The stack pass's follow, at the end of each pass: each card whose stack is
# open (stack_cards), each slice it sits on first, whose base has a commit
# that its branch does not hold, a change pushed below it: in a repo, the
# branch of the slice it sits on, the slice below or one further down, on
# GitHub, once fetched, or here before its first push; or with a repo on its
# default branch that a slice below has come to change, the slice below or
# one further down, which is to be stacked on the nearest such slice's
# branch (stack_adopt). Its
# branches are brought up to date onto it (stack_restack), whatever step the
# card is in, but only while no agent is at work in the task's tab, closed,
# none, idle or done (card_seen), and in worktrees with no changes. Else it
# waits for a later pass, or for the `task restack` the agent's step begins
# with. A slice that moves is a moved base for the slice above it, which
# follows it in the same pass. A slice whose own commits are in its base
# already, as once its pull request has merged into the slice below's
# branch, is left as it is, and a card with a rebase left to settle is left
# to whoever ran `task restack`.
#
# A rebase that conflicts is aborted, and wakes the agent once (agent_wake):
# the repo is noted in the card's .restack note with the commit it tried, so
# that the passes leave it to the agent, until its branch holds that commit,
# as once the agent has settled it (stack_settled). While the agent cannot be
# woken, as with its tab closed and no session to resume (agent_wake, in
# merges.sh), the next pass tries the repo again. A
# branch GitHub has a commit of that the worktree has not, or a push GitHub
# refuses, leaves the worktree as it was, saying so, and wakes no agent: it
# is no conflict with the card's work. A card that another machine holds
# now is that machine's, and nothing of it is moved or woken here: one
# recorded as handed over (handed_over, in handover.sh), as holder_watch, in
# task_merges, records one taken from here, and one whose pr step waits for
# the pull request below (stack_waiting) that is not one of the waits given,
# those that holder_watch kept. Nothing is asked of GitHub but by git, but
# whether the pull request of a repo to be stacked so has merged, where GitHub
# has its branch (stack_restack), and with stacking off it does nothing.
#   stack_follow <the waits kept, as task_merges has them>
stack_follow() {
  local waits=${1:-} cards sep=$'\x1f' space card last='' dir='' tdir rows repo below base sha at onto held under wt
  local tipref tip moved low rc said tries msg line list=() building slice found cbelow role
  settings_load 2>/dev/null && [ "$SET_STACK" = true ] || return 0
  cards=$(stack_cards 2>/dev/null) || return 0
  # Read first, so that nothing a card's turn runs reads the next cards.
  while IFS= read -r line; do [ -z "$line" ] || list+=("$line"); done <<< "$cards"
  for line in ${list[@]+"${list[@]}"}; do
    IFS=$sep read -r space card <<< "$line"
    ! handed_over "$space" "$card" || continue
    ! stack_waiting "$space" "$card" || stack_kept "$waits" "$space" "$card" || continue
    # The space's tabs, read once for its cards.
    if [ "$space" != "$last" ]; then
      last=$space dir=''
      [ ! -d "$SPACES/$space" ] || dir=$(cd -P "$SPACES/$space" && pwd) || dir=''
      [ -z "$dir" ] || agents_read "$space" "$dir"
    fi
    [ -n "$dir" ] && [ "$AGENTS_ON" = 1 ] || continue
    tdir=$(task_folder "$dir" "$card" 2>/dev/null) || continue
    rows=$(stack_rows "$space" "$card") || continue
    tries=$(stack_tries "$space" "$card")
    stack_settled "$tries" "$tdir"
    # Whether a repo's base has a commit its branch does not hold, and the
    # slice whose branch moved (stack_moves).
    moved=0 under='' cbelow=''
    if stack_moves "$space" "$dir" "$card" "$tdir" "$rows"; then
      moved=1 under=$STACK_MOVES_UNDER
    fi
    cbelow=$STACK_MOVES_BELOW
    [ "$moved" = 1 ] || continue
    low=$(printf '%s' "$card" | tr '[:upper:]' '[:lower:]')
    card_seen "$card" "$low" build
    case $AGENT_SEEN in
      closed | none | idle | done) ;;
      *)
        say "$card in '$space': $under's branch has moved, but its agent is at work, so it takes the change at a later pass, or with the task restack its step begins with"
        continue
        ;;
    esac
    rc=0
    stack_restack "$space" "$dir" "$card" watch || rc=$?
    for said in ${STACK_SAID[@]+"${STACK_SAID[@]}"}; do say "$card in '$space': $under's branch has moved, so $said"; done
    case $rc in
      0) rm -f "$tries"; continue ;;
      2) continue ;;
    esac
    if [ "$STACK_HOW" != conflict ]; then
      say "$card in '$space': $under's branch has moved, but $STACK_WHY Trying again at the next pass."
      continue
    fi
    # The agent is woken once for a conflict, the first time a repo meets
    # it: a repo the note has a line for is one it was woken for already.
    say "$card in '$space': $STACK_WHY"
    if ! stack_woke "$tries" "$STACK_REPO"; then
      role="the slice below $card"
      [ "$under" = "$cbelow" ] || role="a slice further below $card, which it sits on"
      msg="ocnus-merges: a change pushed to the branch of $under, $role, conflicts with $card's work: $STACK_WHY Bring it up to date with ocnus task restack $space $card, as the sdlc skills say for a change below that conflicts."
      agent_wake "$space" "$card" "$low" "$msg" || continue
      say "$card in '$space': a change below conflicts with its work, so its agent is $WAKE_HOW"
    fi
    stack_try_note "$tries" "$STACK_REPO" "$STACK_TIP" "$card" || true
  done
  return 0
}

# The stack pass's part of the pass's one call to GitHub (forge_pulls, in
# task_merges): for each card whose stack is open (stack_cards), repo by
# repo, the branch the repo sits on, then the branch the slice whose branch
# that is sits on there in turn, down to the default branch. Each is the
# branch of a slice below the card, and its newest pull request says what
# became of that slice. It prints forge_pulls's line for each such branch,
# once, with the card's own worktree of that repo, keyed b0, b1 and so on, as
# no card's lines are: a card that waits is keyed by a number. Into the file
# given goes a line for each branch of each card: the space, the card, how
# many slices lie between them in that repo, none for the slice the repo
# sits on, the slice below or one further down, the slice whose branch it
# is, the key, and the repo, with the unit separator between them, each
# card's lines together, the nearest first. With stacking off it prints
# nothing, and a repo that is being rebuilt on its default branch has no
# branch below it to ask about.
#   stack_asks <a file for the branches each card asked about>
stack_asks() {
  local map=$1 cards sep=$'\x1f' space card last='' dir='' tdir rows repo below base sha onto slice wt
  local cur level id i key line list=() ids=() repos mine found r
  : > "$map" || return 0
  settings_load 2>/dev/null && [ "$SET_STACK" = true ] || return 0
  cards=$(stack_cards 2>/dev/null) || return 0
  while IFS= read -r line; do [ -z "$line" ] || list+=("$line"); done <<< "$cards"
  for line in ${list[@]+"${list[@]}"}; do
    IFS=$sep read -r space card <<< "$line"
    if [ "$space" != "$last" ]; then
      last=$space dir=''
      [ ! -d "$SPACES/$space" ] || dir=$(cd -P "$SPACES/$space" && pwd) || dir=''
    fi
    [ -n "$dir" ] || continue
    tdir=$(task_folder "$dir" "$card" 2>/dev/null) || continue
    repos=$(stack_rows "$space" "$card" 2>/dev/null | cut -d "$sep" -f 1) || continue
    mine=''
    while IFS= read -r repo; do
      [ -n "$repo" ] || continue
      case $repo in *[[:space:]]*) continue ;; esac
      wt=$tdir/$repo
      [ -e "$wt/.git" ] || continue
      cur=$card level=0
      while [ -n "$cur" ] && [ "$level" -lt 50 ]; do
        rows=$(stack_rows "$space" "$cur" 2>/dev/null) || break
        found=''
        while IFS=$sep read -r r below base sha _ onto _ slice; do
          [ "$r" = "$repo" ] || continue
          [ -n "$below" ] || break
          [ "$base" != "$(stack_default "$wt")" ] || break
          found=${slice:-$below}$sep$base
          break
        done <<< "$rows"
        [ -n "$found" ] || break
        base=${found#*"$sep"} slice=${found%%"$sep"*}
        id=$space$sep$repo$sep$base i=0
        while [ "$i" -lt "${#ids[@]}" ] && [ "${ids[i]}" != "$id" ]; do i=$((i + 1)); done
        key=b$i
        if [ "$i" = "${#ids[@]}" ]; then
          ids+=("$id")
          printf '%s\n' "$key$sep$wt$sep$base"
        fi
        mine="$mine$space$sep$card$sep$level$sep$slice$sep$key$sep$repo"$'\n'
        cur=$slice level=$((level + 1))
      done
    done <<< "$repos"
    # The card's lines, the nearest first, each repo's in the order walked.
    [ -z "$mine" ] || printf '%s' "$mine" | sort -s -t "$sep" -k3,3n >> "$map"
  done
  return 0
}

# The stack pass's wake of each card with a pull request below it closed
# without merging, after the cards' turns, from what the pass's call said of
# the branches stack_asks asked about. Closing a pull request deletes no
# branch, and the watch deletes none: the closed slice keeps its own. A card
# is told of the nearest slice below it whose pull request is closed, in
# the repos it sits on a slice in: the slice a repo sits on, the slice below
# or one further down, or else one further down from that. Its agent is woken
# (agent_wake) to stop where it is, in whatever step, and ask the human
# whether to rebuild its slice without that slice's work or to cancel it, as
# the build phase's first message says (prompts/task-build.md); but only
# while it is not at work in the task's tab, idle, done or none (card_seen).
# Else it is told at a later pass. It is told once for a pull request, which
# is noted in the card's .closed note once the wake is taken (stack_told),
# with every other pull request of that slice closed then. A line of the note
# goes once its pull request is not seen closed any more, as when it was
# opened again, or when the slice in between was rebuilt on its default
# branch, so that closing it again tells the agent again; the note is kept
# as it is while GitHub could not be asked about a branch below the card.
# A slice with a repo right above a closed one, on its branch, is the one
# `task restack --onto-default` rebuilds, in each repo on a closed slice's
# branch. It is told that the closed slice is the slice below it, or, where
# that is one further down, the slice it sits on in that repo. One further
# up is told that the closed slice is
# further below it: it stays on the slice below it, and loses the closed
# slice's work once that slice is rebuilt (stack_follow), or is asked again
# once that slice is cancelled, as its pull request is closed then. An agent
# whose tab is closed is told once it is open, but for a card whose pr step
# waits for the pull request below to open (stack_waiting), which is parked
# once its turn has ended, and is resumed with the message (agent_wake). Such
# a card is told only when it is one of the waits given, those that no other
# machine holds now (holder_watch, in task_merges), and no card recorded as
# handed over is told (handed_over, in handover.sh), as holder_watch records
# one taken from here: a card another machine holds is that machine's to
# tell. With stacking off the file is empty, and it does nothing.
#   stack_closed <stack_asks's file> <forge_pulls's lines> <the waits kept, as task_merges has them>
stack_closed() {
  local map=$1 pulls=$2 waits=${3:-} sep=$'\x1f' space card level under key state url last='' dir='' line list=()
  local at=0 now shut near nearunder nearlevel nearrepo failed note target u kept low msg repo cbelow
  [ -s "$map" ] || return 0
  while IFS= read -r line; do [ -z "$line" ] || list+=("$line"); done < "$map"
  while [ "$at" -lt "${#list[@]}" ]; do
    IFS=$sep read -r space card _ <<< "${list[at]}"
    now=$space$sep$card$sep
    # What the call said of each branch below this card: every pull request
    # closed, and those of the nearest slice that has one closed.
    shut='' near='' nearunder='' nearlevel='' nearrepo='' failed=0
    while [ "$at" -lt "${#list[@]}" ]; do
      case ${list[at]} in "$now"*) ;; *) break ;; esac
      IFS=$sep read -r _ _ level under key repo <<< "${list[at]}"
      at=$((at + 1))
      state='' url=''
      read -r state url < <(awk -v k="$key" '$1 == k { $1 = ""; sub(/^ /, ""); print; exit }' "$pulls" 2>/dev/null) || true
      case $state in
        closed)
          [ -n "$url" ] || continue
          shut="$shut$url"$'\n'
          [ -n "$nearlevel" ] || nearlevel=$level nearunder=$under nearrepo=$repo
          [ "$level" != "$nearlevel" ] || [ "$under" != "$nearunder" ] || near="$near$url"$'\n'
          ;;
        merged | below | ready | open | conflict | none) ;;
        *) failed=1 ;;
      esac
    done
    note=$(stack_told "$space" "$card")
    # A pull request no longer seen closed is forgotten.
    if [ -f "$note" ] && [ "$failed" = 0 ]; then
      kept=''
      while IFS= read -r u; do
        [ -n "$u" ] || continue
        case $'\n'$shut in *$'\n'"$u"$'\n'*) kept="$kept$u"$'\n' ;; esac
      done < "$note"
      if [ -n "$kept" ]; then printf '%s' "$kept" > "$note"; else rm -f "$note"; fi
    fi
    # The first one of the nearest slice that the agent was not told of.
    target=''
    while IFS= read -r u; do
      [ -n "$u" ] || continue
      grep -qxF "$u" "$note" 2>/dev/null || { target=$u; break; }
    done <<< "$near"
    [ -n "$target" ] || continue
    ! handed_over "$space" "$card" || continue
    ! stack_waiting "$space" "$card" || stack_kept "$waits" "$space" "$card" || continue
    # The space's tabs, read once for its cards.
    if [ "$space" != "$last" ]; then
      last=$space dir=''
      [ ! -d "$SPACES/$space" ] || dir=$(cd -P "$SPACES/$space" && pwd) || dir=''
      [ -z "$dir" ] || agents_read "$space" "$dir"
    fi
    [ -n "$dir" ] && [ "$AGENTS_ON" = 1 ] || continue
    low=$(printf '%s' "$card" | tr '[:upper:]' '[:lower:]')
    card_seen "$card" "$low" build
    case $AGENT_SEEN in
      idle | done | none) ;;
      closed) stack_waiting "$space" "$card" || continue ;;
      *)
        say "$card in '$space': $target, the $FORGE_PULL of $nearunder below it, was closed without merging, but its agent is at work, so it is told at a later pass"
        continue
        ;;
    esac
    # The card's slice below, which a repo on a slice further down does not
    # sit on.
    cbelow=$(stack_rows "$space" "$card" 2>/dev/null) || cbelow=''
    cbelow=$(awk -F "$sep" '$2 != "" { print $2; exit }' <<< "$cbelow")
    if [ "$nearlevel" = 0 ] && [ "$nearunder" = "$cbelow" ]; then
      msg="ocnus-merges: $target, the $FORGE_PULL of $nearunder, the slice below $card, was closed without merging. Stop where you are and ask the human whether to rebuild $card on the default branch, without $nearunder's work, or to cancel it, as this session's first message says."
    elif [ "$nearlevel" = 0 ]; then
      msg="ocnus-merges: $target, the $FORGE_PULL of $nearunder, the slice $card sits on in $nearrepo, further down than the slice below it, was closed without merging. Stop where you are and ask the human whether to rebuild $card on the default branch, without $nearunder's work, or to cancel it, as this session's first message says."
    else
      msg="ocnus-merges: $target, the $FORGE_PULL of $nearunder, a slice further below $card, was closed without merging. Stop where you are and ask the human whether to rebuild $card without $nearunder's work, or to cancel it, as this session's first message says."
    fi
    agent_wake "$space" "$card" "$low" "$msg" || continue
    say "$card in '$space': $target, the $FORGE_PULL of $nearunder below it, was closed without merging, so its agent is $WAKE_HOW"
    # Every pull request of that slice closed now is noted with it, so that
    # two closed together wake the agent once.
    kept=''
    while IFS= read -r u; do
      [ -n "$u" ] || continue
      grep -qxF "$u" "$note" 2>/dev/null || kept="$kept$u"$'\n'
    done <<< "$near"
    mkdir -p "${note%/*}" && printf '%s' "$kept" >> "$note" ||
      say "could not note in $note that $card's agent was told of $target, so it is told again at the next pass"
  done
  return 0
}

# The slices a card's stack sits on, its slice below and each slice a repo of
# it sits on, a line each, the slice below first: with 1, the slice below,
# once its merge is recorded and so is the merge of every slice a repo of the
# card sits on, as once the card waits for no pull request below any more;
# with 0, each of them whose merge is not recorded. It fails when the card is
# not stacked, or none of them is as asked, as for one rebuilt on its default
# branch, whose stack is dropped. A row on its default branch may still name
# a slice from before the column (stack_slice_sql), the slice below, which is
# one of them anyway.
#   stack_below_of <space> <card ID, in upper case> <1 or 0>
stack_below_of() {
  local out='' sits merged
  stack_has_table || return 1
  sits="select below as slice, 0 as n from stacks where space = $(sql_str "$1") and card = $(sql_str "$2") and below <> ''
    union select $(stack_slice_sql), 1 from stacks where space = $(sql_str "$1") and card = $(sql_str "$2")
      and $(stack_slice_sql) <> ''"
  merged=$(stack_merged_slice_sql "$1" s.slice)
  if [ "$3" = 1 ]; then
    out=$(store "$STORE" "select slice from ($sits) s where n = 0
      and not exists (select 1 from ($sits) s where $merged = 0) limit 1;") || return 1
  else
    out=$(store "$STORE" "select slice from ($sits) s where $merged = 0
      group by slice order by min(n), slice;") || return 1
  fi
  [ -n "$out" ] || return 1
  printf '%s\n' "$out"
}

# The slices that a card's pr step may wait for the pull requests of, for
# task_handoff and stack_waits: each slice the card's stack sits on whose
# merge is not recorded, the slice below first, printed a line each. It fails
# for a card that is not stacked, or whose slices have all merged.
#   stack_waits_on <space> <card ID, in upper case>
stack_waits_on() { stack_below_of "$1" "$2" 0; }

# Whether the slice below of a card can no longer open its pull request, so
# that a wait for it might never end: its merge is not recorded, and either
# its latest hand-off is failed, or it has no task on this machine, no
# folder for it in the space's tasks/ (task_folders' folder rule, as
# stack_cards counts a task). It prints which, as the words that follow the
# slice below's name, `has failed` or `has no task on this machine`, the
# failed hand-off first when both are so. It fails when the slice below can
# still open its pull request, when the store cannot be read, and once its
# merge is recorded, which ends the wait another way (stack_waits_on,
# stack_waits) and after which `task finish` removes its task, so that the
# task's going is not taken for one lost. task_handoff refuses a wait then,
# and stack_waits wakes a card that waits already, so that its pr step asks
# the human what to do.
#   stack_below_stuck <space> <the slice below, in upper case>
stack_below_stuck() {
  local last=''
  have_sqlite && [ -e "$STORE" ] || return 1
  last=$(store "$STORE" "select status || ' ' || coalesce(next, '') from handoffs
    where space = $(sql_str "$1") and card = $(sql_str "$2") order by id desc limit 1;" 2>/dev/null) || return 1
  [ "$last" != 'done merged' ] || return 1
  if [ "${last%% *}" = failed ]; then
    printf 'has failed\n'
    return 0
  fi
  task_folders "$SPACES/$1" "$2" folder
  [ "${#TASK_FOLDERS[@]}" = 0 ] || return 1
  printf 'has no task on this machine\n'
}

# Whether the slice below has work of its own on the branch <base> that a
# card's worktree <wt> of the repo <repo> is stacked on: a commit there that
# its own base lacks, the base of its stacks row for that repo when that is
# not the default branch, or else the default branch (base_ref). Only then
# does its pr step open a pull request from that branch, as sdlc-pr opens
# none in a repo with no work of its own, so only then is there one for the
# card's pr step to wait for (pr_check, stack_waits). It is taken to have
# some when git cannot tell, as when the branch is not here, so that the pr
# step waits rather than opens too soon; but with `strict`, as
# stack_base_for asks, so that a repo is stacked only on a branch GitHub
# gets, it is taken to have some then only where GitHub has that branch, as
# last fetched (stack_works_unknown). A base of its own that is a slice's
# branch no longer here, as once `task finish` has deleted it after that
# slice's merge, is counted from origin's copy of it, where there is one.
#   stack_below_works <space> <the slice below> <repo> <worktree> <base> [strict]
stack_below_works() {
  local space=$1 below=$2 repo=$3 wt=$4 base=$5 strict=${6:-} sep=$'\x1f' rows='' r='' b='' own='' n=''
  git -C "$wt" rev-parse -q --verify "refs/heads/$base^{commit}" >/dev/null 2>&1 ||
    { stack_works_unknown "$strict" "$wt" "$base"; return; }
  rows=$(stack_rows "$space" "$below" 2>/dev/null) || rows=''
  while IFS=$sep read -r r _ b _; do
    [ "$r" != "$repo" ] || own=$b
  done <<< "$rows"
  if [ -n "$own" ] && [ "$own" != "$(stack_default "$wt")" ]; then
    if git -C "$wt" rev-parse -q --verify "refs/heads/$own^{commit}" >/dev/null 2>&1; then
      own=refs/heads/$own
    else
      own=refs/remotes/origin/$own
    fi
  else
    own=$(base_ref "$wt" 2>/dev/null) || { stack_works_unknown "$strict" "$wt" "$base"; return; }
  fi
  git -C "$wt" rev-parse -q --verify "$own^{commit}" >/dev/null 2>&1 ||
    { stack_works_unknown "$strict" "$wt" "$base"; return; }
  n=$(git -C "$wt" rev-list --count "$own..refs/heads/$base" 2>/dev/null) ||
    { stack_works_unknown "$strict" "$wt" "$base"; return; }
  [ "$n" != 0 ]
}

# What stack_below_works answers when git cannot tell whether a slice has
# work of its own on its branch <base> in the worktree <wt>: that it has,
# but with `strict`, only where GitHub has that branch, as last fetched. A
# slice's branch reaches GitHub in a repo only by its pr step's push, which
# it makes only where it has work of its own there, or by the push of a
# rebase onto a change below, which needs GitHub to have it already. So a
# slice whose own base is gone here and from GitHub, as after that slice's
# merge, still counts as having work where it pushed its own, and one that
# never had any, and so never pushed, counts as having none.
#   stack_works_unknown <strict or empty> <worktree> <base>
stack_works_unknown() {
  [ "$1" = strict ] || return 0
  git -C "$2" rev-parse -q --verify "refs/remotes/origin/$3^{commit}" >/dev/null 2>&1
}

# The branch of a card's task's worktree of a repo, printed. It fails when
# the card has no task here, or its task no worktree of the repo, or that
# worktree is not on a branch, as while a rebase is under way there.
#   stack_branch <the space's folder> <card> <repo>
stack_branch() {
  local tdir=''
  tdir=$(task_folder "$1" "$2" 2>/dev/null) || return 1
  [ -e "$tdir/$3/.git" ] || return 1
  git -C "$tdir/$3" symbolic-ref -q --short HEAD 2>/dev/null
}

# The nearest slice down from the slice below <below> that has work of its
# own in the repo <repo>, with its branch, printed as one line: the slice, a
# space, then its branch. It walks down from the slice below, from each
# slice to the slice below it in the stacks table, and skips a slice whose
# task here has no worktree of the repo on a branch, or whose branch there
# holds no commit of its own, counted against its own base as
# stack_below_works counts them: the base of its stacks row for the repo,
# or else the default branch. A slice whose work there git cannot tell, as
# when its own base is gone here and from origin, counts as having some only
# where GitHub has its branch (stack_works_unknown), since a slice's branch
# reaches GitHub in a repo only once it has work of its own there. A slice
# whose merge is recorded (chain_merged) is never picked, but the walk goes
# on below it, since the slice a repo sits on may be further down, and open
# still. It fails once none is left: no slice below that has not merged has
# changed the repo then. task_start cuts the repo's
# branch from the branch it finds, and stack_adopt stacks a repo on it, so
# that in each repo a slice sits on the nearest slice down that changed it,
# the slice below or one further down, and never on a branch GitHub does not
# get.
#   stack_base_for <space> <the space's folder> <the slice below> <repo>
stack_base_for() {
  local space=$1 dir=$2 cur=$3 repo=$4 n=0 tdir='' branch='' rows='' sep=$'\x1f' r='' b=''
  while [ -n "$cur" ] && [ "$n" -lt 50 ]; do
    if ! chain_merged "$space" "$cur" && branch=$(stack_branch "$dir" "$cur" "$repo") && tdir=$(task_folder "$dir" "$cur" 2>/dev/null) &&
      stack_below_works "$space" "$cur" "$repo" "$tdir/$repo" "$branch" strict; then
      printf '%s %s\n' "$cur" "$branch"
      return 0
    fi
    # The slice below this one, from its rows that name one.
    rows=$(stack_rows "$space" "$cur" 2>/dev/null) || rows=''
    cur=''
    while IFS=$sep read -r r b _; do
      [ -n "$r" ] && [ -n "$b" ] || continue
      cur=$b
      break
    done <<< "$rows"
    n=$((n + 1))
  done
  return 1
}

# The slice that a card's repo on its default branch is to be stacked on now,
# with its branch, printed as stack_base_for prints them: the nearest slice
# down from the slice below that has work of its own in the repo, the slice
# below or one further down, as when the human has asked it for a change
# there in its tab after the card started. That slice's task has a worktree
# of the repo on that branch, and its merge is not recorded, whether or not
# the slice below's is. With the slice the repo sits on given, for a repo on
# a slice's branch, it prints only a slice nearer than that one, which has
# come to change the repo since (stack_further): the repo is to move onto
# that slice's branch. It fails while no slice below has changed the repo,
# or none nearer than the one it sits on, when the card's repo was rebuilt
# without the work of the slice it finds (stack_dropped), and once the
# default branch, as last fetched, holds the card's own commits there, those
# after the commit it was recorded at, as once its pull request has merged
# with a merge commit: a repo whose pull request merged is left as it is.
# One merged by squash, which git cannot tell, stack_restack finds from the
# forge. Its callers ask it of a repo on its default branch only while it is
# in no stack on GitHub, and of any repo only with no rebase left to settle,
# or one settled, of a card that is not being rebuilt (stack_rebuilds).
#   stack_adopt <space> <the space's folder> <the slice below> <repo> <the card's worktree of it> <the commit recorded> [<card>] [<the slice it sits on>]
stack_adopt() {
  local space=$1 dir=$2 below=$3 repo=$4 wt=$5 sha=$6 card=${7:-} on=${8:-} found='' branch='' ref=''
  [ -n "$below" ] || return 1
  found=$(stack_base_for "$space" "$dir" "$below" "$repo") || return 1
  if [ -n "$on" ]; then
    [ "${found%% *}" != "$on" ] && stack_further "$space" "${found%% *}" "$on" || return 1
  fi
  branch=${found#* }
  git -C "$wt" rev-parse -q --verify "refs/heads/$branch^{commit}" >/dev/null 2>&1 || return 1
  if [ -n "$card" ] && awk -v r="$repo" -v s="${found%% *}" '$1 == r && $2 == s { found = 1 } END { exit !found }' \
      "$(stack_dropped "$space" "$card")" 2>/dev/null; then
    return 1
  fi
  if git -C "$wt" cat-file -e "$sha^{commit}" 2>/dev/null &&
    ! git -C "$wt" merge-base --is-ancestor HEAD "$sha" 2>/dev/null &&
    ref=$(base_ref "$wt" 2>/dev/null) && git -C "$wt" merge-base --is-ancestor HEAD "$ref" 2>/dev/null; then
    return 1
  fi
  printf '%s\n' "$found"
}

# Whether <slice> is further down a stack than <upper>: the slice below
# <upper>, or the slice below that, and so on, as the stacks table names
# each slice's slice below. stack_adopt moves a repo onto a nearer slice
# only, never onto one further down than the slice it sits on, as when git
# cannot tell that slice's work and stack_base_for walks past it.
#   stack_further <space> <upper> <slice>
stack_further() {
  local space=$1 cur=$2 want=$3 n=0 rows='' sep=$'\x1f' r='' b=''
  while [ -n "$cur" ] && [ "$n" -lt 50 ]; do
    rows=$(stack_rows "$space" "$cur" 2>/dev/null) || rows=''
    cur=''
    while IFS=$sep read -r r b _; do
      [ -n "$r" ] && [ -n "$b" ] || continue
      cur=$b
      break
    done <<< "$rows"
    [ -z "$cur" ] || [ "$cur" != "$want" ] || return 0
    n=$((n + 1))
  done
  return 1
}

# Whether a repo of a card is being rebuilt on its default branch
# (stack_rebuilding), from the card's lines of stack_rows: no repo of it is
# stacked on a slice's branch then (stack_adopt).
#   stack_rebuilds <space> <card> <the task's folder> <the card's lines of stack_rows>
stack_rebuilds() {
  local space=$1 card=$2 tdir=$3 rows=$4 sep=$'\x1f' repo='' below='' base='' sha='' wt=''
  while IFS=$sep read -r repo below base sha _; do
    [ -n "$repo" ] || continue
    wt=$tdir/$repo
    [ -e "$wt/.git" ] || continue
    if stack_rebuilding "$wt" "$(stack_default "$wt")" "$below" "$base" "$sha" \
        "$(stack_linked "$space" "$card" "$repo" 2>/dev/null)"; then
      return 0
    fi
  done <<< "$rows"
  return 1
}

# Whether a card's pr step waits for the pull request of the slice below to
# open: its latest hand-off is pr waiting (task_handoff).
#   stack_waiting <space> <card ID, in upper case>
stack_waiting() {
  have_sqlite && [ -e "$STORE" ] || return 1
  [ "$(store "$STORE" "select step || ' ' || status from handoffs
    where space = $(sql_str "$1") and card = $(sql_str "$2") order by id desc limit 1;" 2>/dev/null)" = 'pr waiting' ]
}

# The latest hand-off of each card whose pr step waits for the pull request
# below to open, pr waiting (task_handoff), a line each: its space, its card
# and the hand-off's id. It fails when the store cannot be read.
stack_waits_rows() {
  have_sqlite && [ -e "$STORE" ] || return 1
  store -separator $'\x1f' "$STORE" "select space, card, id from (
      select space, card, step, status, id,
        row_number() over (partition by space, card order by id desc) as nth
      from handoffs)
    where nth = 1 and step = 'pr' and status = 'waiting' order by space, card;" 2>/dev/null
}

# Whether the card is one of the cards given, a line each, its space and its
# card, as merges_waiting prints them.
#   stack_kept <the cards> <space> <card ID, in upper case>
stack_kept() {
  case $'\n'$1$'\n' in *$'\n'"$2"$'\x1f'"$3"$'\n'*) return 0 ;; esac
  return 1
}

# Whether a card whose task is here waits for the pull request below with a
# wait its agent has not been woken for yet (stack_waits), so that the watch
# runs on until it is (task_merges, merges_wake, in merges.sh), even once no
# card waits on its merge and no stack is open (stack_open): as when the pass
# that recorded the merge below, which closed the card's stack, found its
# agent at work, or could not wake it. With the waits given, as task_merges
# has them once it has left out each that another machine holds now
# (holder_watch), only those count.
#   stack_waits_left [<the waits kept>]
stack_waits_left() {
  local rows='' sep=$'\x1f' space='' card='' id='' dir='' tdir='' some=0
  [ "$#" = 0 ] || some=1
  rows=$(stack_waits_rows) || return 1
  while IFS=$sep read -r space card id; do
    [ -n "$id" ] || continue
    [ "$some" = 0 ] || stack_kept "${1:-}" "$space" "$card" || continue
    ! grep -qxF "$id" "$(stack_opened "$space" "$card")" 2>/dev/null || continue
    [ -d "$SPACES/$space" ] || continue
    dir=$(cd -P "$SPACES/$space" && pwd) || continue
    # task_folder stops the command when there is no task, so it runs apart.
    tdir=$(task_folder "$dir" "$card" 2>/dev/null) || continue
    [ -z "$tdir" ] || return 0
  done <<< "$rows"
  return 1
}

# The stack pass's wake of each card whose pr step waits for the pull
# request of the slice below to open, as it records with pr waiting
# (task_handoff): after stack_closed, from what the pass's call said of the
# branches stack_asks asked about, or from the store once the merge below is
# recorded. A card's stack is open while it waits and the merge below is not
# recorded (stack_cards), so stack_asks asks about the branch it sits on in
# each stacked repo, that of the slice the repo sits on, the slice below or
# one further down. Once each of them has a pull request open, ready, in
# conflict, below or merged, the card's agent is woken (agent_wake) and told
# so, naming the slice of the one it names, and to run its pr step from the
# top, as sdlc-pr says: `task restack`, the push, and each pull request into
# the branch its repo sits on, which links the one below. A repo where the
# slice it sits on has no work of its own (stack_below_works), which its pr
# step opens no pull request in, counts for nothing, as `pr check` says of it
# too. A
# card with a pull request closed below it, at any slice, is stack_closed's,
# which has its agent ask the human whether to rebuild it or to cancel it,
# and one whose branch below has no pull request yet, or that GitHub could
# not be asked about, is looked at again at the next pass. But while the
# pull request below is not open, and GitHub could be asked about each
# branch below the card, or none was asked about, as with stacking off, a
# slice below that can no longer open its pull request, as one whose latest
# hand-off is failed or that has no task on this machine (stack_below_stuck),
# the slice below or any slice the card sits on that has not merged
# (stack_waits_on), would keep the card waiting for ever: its agent is woken
# and told so, and
# to ask the human what to do, as sdlc-pr says, and not to run its pr step
# from the top. Once the merge of
# the slice below is recorded, its stack is closed, and the call asks about
# no branch below it: the card's agent is woken and told that the slice below
# has merged, by the store. An agent idle or done in its tab is told; a
# parked card, as a wait parks it once its turn has ended (handoff_park, in
# handoff.sh), is resumed with the message; an agent at work, or one that
# could not be woken, is woken at a later pass, as the watch runs on while a
# wait has not woken its agent (stack_waits_left). A wait wakes the agent
# once, which is noted in the card's .opened note, by the wait's id, once
# the wake is taken, so that a later wait of the card's wakes it again. Only
# the waits given are woken, those that no other machine holds now
# (holder_watch, in task_merges): one that another machine holds is that
# machine's to wake. With stacking off the map is empty, and only a merge
# below, or a slice below that can no longer open its pull request, wakes a
# card.
#   stack_waits <stack_asks's file> <forge_pulls's lines> <the pass's branches, stack_asks's among them> <the waits kept, as task_merges has them>
stack_waits() {
  local map=$1 pulls=$2 branches=$3 waits=${4:-} sep=$'\x1f' rows='' space='' card='' id='' note='' line='' level=''
  local under='' key='' state='' url='' wt='' base='' below='' shut=0 ready=1 target='' tstate='' last=''
  local dir='' low='' msg='' seen='' asked=1 stuck='' repo='' tbelow='' slices='' s='' role='' cbelow=''
  rows=$(stack_waits_rows) || return 0
  [ -f "$map" ] || map=/dev/null
  while IFS=$sep read -r space card id; do
    [ -n "$id" ] || continue
    stack_kept "$waits" "$space" "$card" || continue
    note=$(stack_opened "$space" "$card")
    ! grep -qxF "$id" "$note" 2>/dev/null || continue
    below='' shut=0 ready=1 target='' tstate='' asked=1 stuck='' tbelow=''
    if below=$(stack_below_of "$space" "$card" 1 2>/dev/null); then
      # The merge below is recorded: the wait is over, whatever the call said.
      tstate=gone
    else
      below=''
      # What the call said of each branch below the card: in each repo, that
      # of the slice the repo sits on, where it has work of its own, has a
      # pull request that is not closed, and none below the card is closed.
      while IFS= read -r line; do
        case $line in "$space$sep$card$sep"*) ;; *) continue ;; esac
        IFS=$sep read -r _ _ level under key repo <<< "$line"
        state='' url=''
        read -r state url < <(awk -v k="$key" '$1 == k { $1 = ""; sub(/^ /, ""); print; exit }' "$pulls" 2>/dev/null) || true
        [ "$state" != closed ] || shut=1
        [ "$level" = 0 ] || continue
        below=$under
        wt='' base=''
        IFS=$sep read -r _ wt base < <(awk -F "$sep" -v k="$key" '$1 == k { print; exit }' "$branches" 2>/dev/null) || true
        if [ -n "$wt" ] && [ -n "$base" ] && ! stack_below_works "$space" "$under" "${wt##*/}" "$wt" "$base"; then
          continue
        fi
        case $state in
          open | ready | conflict | below)
            [ -n "$url" ] || { ready=0; continue; }
            [ "$tstate" = open ] || target=$url tstate=open tbelow=$under
            ;;
          merged)
            [ -n "$url" ] || { ready=0; continue; }
            [ -n "$target" ] || target=$url tstate=merged tbelow=$under
            ;;
          none) ready=0 ;;
          *) ready=0 asked=0 ;;
        esac
      done < "$map"
      if ! { [ -n "$below" ] && [ "$shut" = 0 ] && [ "$ready" = 1 ] && [ -n "$target" ]; }; then
        # The pull request below is not open. One closed below the card is
        # stack_closed's, and a branch GitHub could not be asked about is
        # looked at again at the next pass, as its pull request may be open.
        # Else a slice below that can no longer open its pull request would
        # keep the card waiting for ever, so its agent asks the human. The
        # slice below is the store's, as the call asks about no branch below
        # the card with stacking off.
        [ "$shut" = 0 ] && [ "$asked" = 1 ] || continue
        slices=$(stack_waits_on "$space" "$card" 2>/dev/null) || continue
        below=''
        while IFS= read -r s; do
          [ -n "$s" ] || continue
          stuck=$(stack_below_stuck "$space" "$s") || continue
          below=$s
          break
        done <<< "$slices"
        [ -n "$below" ] || continue
        tstate=stuck
      fi
    fi
    # The slice of the pull request named, which a repo of the card sits on,
    # and what it is to the card: its slice below, or one further down.
    [ -z "$tbelow" ] || below=$tbelow
    role="the slice below $card"
    cbelow=$(stack_rows "$space" "$card" 2>/dev/null) || cbelow=''
    cbelow=$(awk -F "$sep" '$2 != "" { print $2; exit }' <<< "$cbelow")
    [ -z "$cbelow" ] || [ "$below" = "$cbelow" ] || role="a slice further below $card, which it sits on"
    case $tstate in
      open)
        seen="$target, the $FORGE_PULL of $below below it, is open"
        msg="ocnus-merges: $target, the $FORGE_PULL of $below, $role, is open."
        ;;
      merged)
        seen="$target, the $FORGE_PULL of $below below it, has merged"
        msg="ocnus-merges: $target, the $FORGE_PULL of $below, $role, has merged."
        ;;
      stuck)
        seen="$below below it $stuck"
        msg="ocnus-merges: $below, $role, $stuck, so its $FORGE_PULL may never open. Ask the human what to do, as sdlc-pr says."
        ;;
      *)
        seen="$below below it has merged"
        msg="ocnus-merges: $below, $role, has merged."
        ;;
    esac
    # A wait that is over runs the pr step again; one that may never end asks.
    [ "$tstate" = stuck ] || msg="$msg Run the pr step from the top, as sdlc-pr says."
    # The space's tabs, read once for its cards.
    if [ "$space" != "$last" ]; then
      last=$space dir=''
      [ ! -d "$SPACES/$space" ] || dir=$(cd -P "$SPACES/$space" && pwd) || dir=''
      [ -z "$dir" ] || agents_read "$space" "$dir"
    fi
    [ -n "$dir" ] && [ "$AGENTS_ON" = 1 ] || continue
    low=$(printf '%s' "$card" | tr '[:upper:]' '[:lower:]')
    card_seen "$card" "$low" pr
    case $AGENT_SEEN in
      idle | done | none | closed) ;;
      *)
        say "$card in '$space': $seen, but its agent is at work, so it is told at a later pass"
        continue
        ;;
    esac
    agent_wake "$space" "$card" "$low" "$msg" || continue
    say "$card in '$space': $seen, so its agent is $WAKE_HOW"
    mkdir -p "${note%/*}" && printf '%s\n' "$id" > "$note" ||
      say "could not note in $note that $card's agent was woken, so it is woken again at the next pass"
  done <<< "$rows"
  return 0
}

# Remove the notes of the stack pass that are of no more use: a card's
# .above note once its merge is recorded, and its .restack, .unstacked,
# .closed, .opened and .rebuilt notes once it neither waits on its merge nor has its
# stack open (stack_cards), but an .opened note while the card's pr step
# still waits for the pull request below (stack_waits_rows), whose stack
# closes once the merge below is recorded, before its agent has taken the
# wake up, so that it is not woken twice. While the open stacks or the
# waits cannot be read, every .restack, .unstacked, .closed, .opened and
# .rebuilt note stays.
#   stack_tidy <the cards that wait, as merges_waiting prints them>
stack_tidy() {
  local waiting=$1 f space card sep=$'\x1f' open='' waits='' keep='' got=0
  for f in "$ENT_HOME"/merges/*/*.above "$ENT_HOME"/merges/*/*.restack "$ENT_HOME"/merges/*/*.unstacked \
    "$ENT_HOME"/merges/*/*.closed "$ENT_HOME"/merges/*/*.opened "$ENT_HOME"/merges/*/*.rebuilt; do
    [ -f "$f" ] || continue
    card=${f##*/} card=${card%.*}
    space=${f%/*} space=${space##*/}
    case $f in
      *.restack | *.unstacked | *.closed | *.opened | *.rebuilt)
        if [ "$got" = 0 ]; then
          got=2
          if open=$(stack_cards 2>/dev/null); then
            if [ ! -e "$STORE" ]; then
              got=1
            elif waits=$(stack_waits_rows); then
              waits=$(cut -d "$sep" -f 1,2 <<< "$waits") && got=1
            fi
          fi
        fi
        [ "$got" = 1 ] || continue
        keep=$open
        case $f in *.opened) keep=$open$'\n'$waits ;; esac
        case $'\n'$waiting$'\n'$keep$'\n' in *$'\n'"$space$sep$card"$'\n'*) ;; *) rm -f "$f" ;; esac
        ;;
      *)
        ! chain_merged "$space" "$card" || rm -f "$f"
        ;;
    esac
  done
  rmdir "$ENT_HOME"/merges/*/ "$ENT_HOME/merges" 2>/dev/null || true
}
