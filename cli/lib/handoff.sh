# Hand-offs: how each step of a task ended, recorded on this machine. Sourced
# by cli/ocnus.

# A step of the lifecycle ends with a handoff block: which step it was, how it
# ended and what comes next. An agent runs `task handoff` with the block on
# stdin each time a step ends or pauses. The rules for a block are here, once;
# the skills only say to run the command.

# The store: one SQLite file beside the spaces, so it is never published and
# an npm reinstall does not delete it.
STORE=$ENT_HOME/ocnus.db
# The command that reads and writes it: one word, a command on PATH.
SQLITE=${OCNUS_SQLITE:-sqlite3}

# The lines a block can have, in the order they are printed. approved is on
# breakdown's done block with start next, as `approved: setting`, when the
# setting approved the card with the breakdown approval off, and on the
# review step's done block with build next, when the setting sent the work
# back to the build step a second or a third time with the rebuild approval
# off (approval.sh), and on no other block, so that the log can tell it from
# the human's approval, which is their answered row. closed is on the end of
# a card the human closed before it was built, done with merged next at one
# of CLOSED_STEPS, as `closed: done`
# when they said the card is done or `closed: canceled` when they said to
# cancel it: the card moves to Done, as with no closed line, or to Canceled
# (task_handoff). risk is on the review step's done block alone, as high,
# normal or low: the tier the review step set from the files the change
# touches and the sensitive paths of the repo's REVIEW.md (sdlc-review),
# which `task report` gives for each card (review.sh). findings is on the
# review step's done block alone too: each finding its defect passes
# reported that round, as <Grade> <repo>: <class of bug>, separated by |,
# which `task findings` lists for the cards after it (review.sh), so that
# the review step can tell a finding seen on an earlier card.
HANDOFF_KEYS='step status next summary flags approved closed risk findings question options answer reason'
# The steps a block can name as its step or as what comes next. start is the
# step after breakdown: `ocnus task start`, which records its own row as
# start (record_start). Breakdown hands on to it once the human approves the
# card, or the setting does, but it is only ever what comes next in a block, since it is a command
# that records its own row, not a skill: the write-up agent runs it, or the
# chain does once it has held a card for a card that blocks it (chain.sh).
# refresh is the first step of the build phase, which start's row names as
# next: it checks the card's Plan against what has merged since the Plan was
# written, and hands on to build. A review step that finds the work done
# hands on to pr, the step that pushes the task's branch, opens its pull
# requests and waits for the human to merge them. merged is where a card
# ends: pr hands on to it once every pull request has merged. It too is only
# ever what comes next, since nothing runs after it.
# research is the first step of a researched card's write-up, which `task
# new` starts there for a card given --research, with the research label of
# the Flow group, or still typed research (record_start): it answers the card's question on the card and asks the
# human which of the things it found to do. Once they have answered, it
# hands on to define, which writes the card up from the approved list, or,
# when they approve none of them, to merged, where the card ends, with
# nothing merged. No step hands a card on to research, and a card not
# started there records no research hand-off, so no agent chooses research
# mid-run (task_handoff). define, plan and breakdown hand on to merged too,
# when the human says the card is done before it is built, as when other
# cards have built what it asks. The log says closed for such an end
# (log_view), where it says merged for pr's.
# quick is the step of a card that takes the quick path, by its quick label
# in the Flow group or `task new --quick`, both set before its run starts, in
# the write-up phase's place too (record_start): it writes a short
# Specification and Plan and asks the human to approve the card, and hands on
# to start once they have, as breakdown does, or to define, for the full
# write-up, when the card fails a quick test or the human asks for it. The
# card keeps its label then. Only the human approves a quick card: quick
# hands on to start only right after their answer to its question, and the
# setting's approval is breakdown's alone. No step hands a card on to quick,
# so no agent chooses the quick path mid-run: define done with quick next is
# refused (task_handoff).
# build hands on to review. For a quick card alone, it may hand on to define
# instead: the change outgrew the card's short Plan, and the human had the
# card written up in full, so its task is thrown away and a new write-up
# session starts at define (`task new`, in task.sh, and close.sh).
HANDOFF_STEPS='define plan breakdown research quick start refresh build review pr merged'
# The steps whose done hand-off with merged next ends the card with nothing
# merged, once the human has closed it: the write-up phase's, when the human
# says the card is done, research among them. The card is closed then, not
# merged, and its session is put away (task_handoff). CLOSED_STEPS_SQL is the
# same list for SQL's in.
CLOSED_STEPS='define plan breakdown research'
CLOSED_STEPS_SQL="'define', 'plan', 'breakdown', 'research'"
# A block is a summary. A line longer than this is not one, and a very long
# line is slow to check and too big to hand to sqlite3 as an argument.
HANDOFF_LINE_MAX=2000

HANDOFF_USAGE="Usage: ocnus task handoff <space> <card>, with the block on stdin:

ocnus task handoff <space> <card> <<'EOF'
step: define
status: done
next: plan
summary: One to three sentences on what was done.
EOF

status is done (needs next and summary, may have flags), needs-human (needs
question and options, may have summary), waiting (needs summary: the pr step
of a stacked slice waits for the pull request of the slice below to open,
and ocnus's watch resumes it then), checking (needs summary: the pr step
waits for the checks of its pull requests, and ocnus's watch asks the human
to merge once every check has passed), answered (needs answer: what the
human replied to a needs-human hand-off) or failed (needs reason). step and next
are one of: $HANDOFF_STEPS.
start and merged are only ever next: \`ocnus task start\` records start,
and merged is where a card ends. No step names next: research, and only a
card task new started at research records a research block. research done
names next: define, once the human has chosen which things to do, or next:
merged, when they chose none, which ends the card there, as closed, and
comes only right after their answer, recorded as research answered.
define, plan or breakdown done names next: merged once the human closes the
card as done, which ends it there too, as closed. Such an end takes
closed: done, which moves
the card to Done, as with no closed line, or closed: canceled, when the human
said to cancel the card, which moves it to Canceled, never to Done; no other
block takes the line. define done never names next: quick, since a card
takes the quick path only by its quick label or task new --quick. quick done
needs next: start, right
after the human's answer approved the card, recorded as quick answered, or
next: define, for the full write-up. build done takes next: define for a
quick card alone, whose change outgrew its short Plan and which the human
had written up fully. approved: setting goes on breakdown's done
block with next: start, when the setting approved the card, and is refused
while the breakdown approval is on: the human approves the card then. It
also goes on review's done block with next: build, when the setting sent the
work back to the build step a second or a third time. It is refused there
while the rebuild approval is on, since the human is asked before each
send-back after the first then, on a first send-back, which needs no
approval, and on one after the third, which the human is asked about
whatever the setting says. No other block takes the line.
risk: goes on review's done block alone, as high, normal or low: the tier the
review step set from the files the change touches. findings: goes on review's
done block alone too: each finding of the round, as <Grade> <repo>: <class of
bug>, its grade Critical, Important or Minor, separated by ' | ', as in
'findings: Important ocnus: unquoted variable | Minor web: typo'.
Every value goes on one line."

have_sqlite() { command -v "$SQLITE" >/dev/null 2>&1; }

# Run one statement against the store.
# -init /dev/null: a person's own ~/.sqliterc must not change how answers are
# printed. .timeout: wait for another task's write to finish, not fail at once.
# -readonly in a worktree's copy that was not asked to act on the machine
# (guard.sh), so that nothing it runs can change the store, by mistake or not.
store() {
  local ro=()
  [ "$GUARDED" != 1 ] || ro=(-readonly)
  "$SQLITE" -init /dev/null -batch -cmd '.timeout 5000' ${ro[@]+"${ro[@]}"} "$@" 2>/dev/null
}

# Print a value as an SQL string literal, or NULL when it is empty. Doubling
# the quote is SQLite's only escape, so nothing in a value can end the
# literal. A value with a line break in it, as a message's text may have
# (tell.sh), goes only in SQL given to store as an argument, which sqlite3
# runs as SQL whole, never in SQL on its stdin, where a line of the value
# that starts with a dot would be read as a sqlite3 dot-command.
# LC_ALL=C: sed must not give up on text that is not valid in this locale.
sql_str() {
  [ -n "$1" ] || { printf 'NULL'; return; }
  printf "'%s'" "$(printf '%s' "$1" | LC_ALL=C sed "s/'/''/g")"
}

# The lines that came after the store was first made, each with a column of
# its own: a store made before a line has no column for it until a hand-off
# is recorded in it. Two more are no lines of a block but say where a row
# came from, for a card handed over from another machine (handover.sh):
# origin, the name of the machine the row was first recorded on, and
# origin_id, its id there. A row recorded here leaves both empty, which
# means this machine and the row's own id.
STORE_ADDED='approved closed risk findings origin origin_id'

# Which of STORE_ADDED the store's table has, on one line, in one call.
store_added() {
  local in='' column
  for column in $STORE_ADDED; do in="$in${in:+, }'$column'"; done
  store "$STORE" "select group_concat(name, ' ') from pragma_table_info('handoffs') where name in ($in);"
}

# Make the store if this is its first use, and give a store made before the
# approved line, the closed line, the risk line, the findings line or the
# origin of a row the column for it. Two hand-offs at once may both find one
# missing: when adding it fails, it is there all the same if the other
# added it.
store_ready() {
  local column have
  mkdir -p "$ENT_HOME"
  store "$STORE" 'create table if not exists handoffs (
    id integer primary key, at text not null, space text not null,
    card text not null, step text not null, status text not null,
    next text, summary text, flags text, question text, options text,
    answer text, reason text, approved text, closed text, risk text, findings text,
    origin text, origin_id text);' || return 1
  have=$(store_added) || have=''
  for column in $STORE_ADDED; do
    case " $have " in *" $column "*) continue ;; esac
    store "$STORE" "alter table handoffs add column $column text;" && continue
    case " $(store_added) " in *" $column "*) ;; *) return 1 ;; esac
  done
}

# Record one hand-off, timed now in UTC, and print the new row's id, read in
# the same call so that it is this row's and not another task's. With
# --unless-merged, as `task handoff` records a block, nothing is recorded
# when the card's latest row is its merge, done with merged next, and it
# prints merged in place of an id. The check is in the insert itself, so
# nothing can record between them. `task new` and `task start` record their
# rows without it: `task new` starts a new run of the card.
#   store_handoff [--unless-merged] <space> <card> <step> <status> <next> <summary> <flags> <question> <options> <answer> <reason> <approved> <closed> <risk> <findings>
store_handoff() {
  local at values='' v guard=1
  if [ "$1" = --unless-merged ]; then
    shift
    guard="coalesce((select status = 'done' and next = 'merged' from handoffs
      where space = $(sql_str "$1") and card = $(sql_str "$2") order by id desc limit 1), 0) = 0"
  fi
  at=$(date -u +%Y-%m-%dT%H:%M:%SZ)
  for v in "$at" "$@"; do values="$values${values:+, }$(sql_str "$v")"; done
  store "$STORE" "insert into handoffs
    (at, space, card, step, status, next, summary, flags, question, options, answer, reason, approved, closed, risk, findings)
    select $values where $guard;
    select case when changes() = 1 then last_insert_rowid() else 'merged' end;"
}

# A note made one plain line for the store. The log reads a row a line at a
# time and prints it to a terminal, so each control character in it, such as
# a newline or an escape from Linear's text, becomes a space.
plain_note() { printf '%s' "${1//[[:cntrl:]]/ }"; }

# Note that work on a card has begun, so the first step's length can be read
# from the store. `task new` records a `new` row, which starts a run of the
# card, with define, the first step of the write-up phase, next, or research
# for a researched card, whose research step comes before define, or quick
# for a card that takes the quick path, whose step takes the write-up
# phase's place. Its summary
# says which path it took and what decided it, and its flags why the card's
# labels were not read, when they were not (task_new, in task.sh). `task
# start` records a `start` row, with refresh, the first step of the build
# phase, next: it starts no run, so the write-up phase and the build phase
# are one run of the card. Its flags are the notes it printed that still need
# the human. Either way `task log` shows them under the row; a row with none
# has no summary or no flags. A start's row is given to the card's moves kept
# with no row, as its move, which comes before it, is (kept_claim, in
# linear-kept.sh). Then the card's attachment in Linear is
# brought up to date with it, as at any hand-off (holder_sync, in
# linear-holder.sh), on stderr, as a row that begins a run of the card, which
# holds it from a run that has ended on another machine (--new): a write
# Linear refused for a reason that may pass is kept for ocnus's watch to
# make, as a hold that takes new, which the row's flags say (kept_write).
# Neither command is ever failed by it: it only says when it could not record.
#   record_start <space> <card> [start [<flags>] | define|research|quick [<summary> [<flags>]]]
record_start() {
  local step=new next=define summary=${4:-} flags=${5:-} id=''
  case ${3:-} in
    start) step=start next=refresh summary='' flags=${4:-} ;;
    research | quick) next=$3 ;;
  esac
  if ! have_sqlite; then
    say "  note      $SQLITE is not installed, so hand-offs are not recorded"
    return 0
  fi
  if { store_ready && id=$(store_handoff "$1" "$2" "$step" done "$next" "$(plain_note "$summary")" "$(plain_note "$flags")" '' '' '' '' '' '' '' ''); }; then
    [ "$step" != start ] || kept_claim "$1" "$2" "$id"
    kept_write "$1" "$2" "$id" hold new
  else
    say "  note      could not record the start in $STORE"
  fi
}

# Is $1 one of the words in $2? A value with a space in it never is, so
# "define plan" does not pass as a step.
in_list() {
  case $1 in '' | *[[:space:]]*) return 1 ;; esac
  case " $2 " in *" $1 "*) return 0 ;; *) return 1 ;; esac
}

# Is there a space folder with exactly this name? On a Mac the folder demo
# also answers to Demo, and a hand-off recorded as Demo would never show in
# demo's log.
space_named() {
  local d
  for d in "$SPACES"/*/; do
    d=${d%/}
    [ "${d##*/}" != "$1" ] || return 0
  done
  return 1
}

# Check a card ID as the task commands take it, and print it in its usual
# upper-case form.
handoff_card() {
  local name=$1 card=$2 what=$3
  [ -n "$card" ] || die "which card? Usage: ocnus task $what $name <card>, like: ocnus task $what $name ABC-122"
  [[ $card =~ $CARD_RE ]] || die "'$card' is not a card ID like ABC-122."
  printf '%s' "$card" | tr '[:lower:]' '[:upper:]'
}

# Read a handoff block on stdin, refuse one that breaks the rules, record it
# and print it back with its lines in the usual order.
task_handoff() {
  local name=${1:-} card=${2:-}
  [ -n "$name" ] || die "$HANDOFF_USAGE"
  # Not space_dir: its advice is to make the space, which is not for an
  # agent to do in the middle of a step.
  space_named "$name" ||
    die "there is no ocnus space called '$name', so the hand-off was not recorded. Write the block in your message instead."
  card=$(handoff_card "$name" "$card" handoff) || exit 1
  [ "$#" -le 2 ] || die "$HANDOFF_USAGE"
  [ ! -t 0 ] || die "$HANDOFF_USAGE"

  local step='' status='' next='' summary='' flags='' approved='' closed='' risk='' findings='' question='' options='' answer='' reason=''
  local line key value n=0 seen=' '
  local re='^[[:space:]]*([a-z]+):[[:space:]]*(.*)$' blank='^[[:space:]]*$' hint='^<.*>$'
  while IFS= read -r line || [ -n "$line" ]; do
    n=$((n + 1))
    [ "${#line}" -le "$HANDOFF_LINE_MAX" ] ||
      die "line $n of the block is ${#line} characters long. A block is a summary: keep each line under $HANDOFF_LINE_MAX characters."
    line=${line%$'\r'}
    [[ $line =~ $blank ]] && continue
    [[ $line =~ $re ]] ||
      die "line $n of the block is not 'key: value'. Every value goes on one line."
    key=${BASH_REMATCH[1]} value=${BASH_REMATCH[2]}
    # Drop spaces after the value.
    value=${value%"${value##*[![:space:]]}"}
    # The line was called phase before it was called step.
    [ "$key" != phase ] ||
      die "a block names its step in a 'step:' line, not 'phase:': write 'step:' in its place."
    in_list "$key" "$HANDOFF_KEYS" ||
      die "a handoff block has no '$key:' line. Its lines are: $HANDOFF_KEYS."
    ! in_list "$key" "$seen" || die "the block has '$key:' twice."
    seen="$seen$key "
    [ -n "$value" ] || die "'$key:' is empty. Leave the line out when there is nothing to say."
    case $value in *[[:cntrl:]]*) die "'$key:' has a tab or another control character in it. Use plain text on one line." ;; esac
    ! [[ $value =~ $hint ]] ||
      die "'$key:' still holds a placeholder in angle brackets. Write what happened, or leave the line out."
    printf -v "$key" '%s' "$value"
  done
  [ "$seen" != ' ' ] || die "there is no block on stdin. $HANDOFF_USAGE"

  [ -n "$step" ] || die "the block has no 'step:' line, the step that is handing off."
  in_list "$step" "$HANDOFF_STEPS" || die "'$step' is not a step. The steps are: $HANDOFF_STEPS."
  [ "$step" != merged ] ||
    die "'merged' is where a card ends, so it can only come next. The steps that hand on to it are pr and, for a card closed before it was built, define, plan, breakdown and research."
  [ "$step" != start ] ||
    die "'start' is recorded by \`ocnus task start\`, so it can only come next. The steps that hand on to it are breakdown and, for a quick card, quick."
  [ -n "$status" ] || die "the block has no 'status:' line. Use done, needs-human, waiting, checking, answered or failed."
  local need allow
  case $status in
    done) need='next summary' allow='flags' ;;
    needs-human) need='question options' allow='summary' ;;
    waiting | checking) need='summary' allow='' ;;
    answered) need='answer' allow='' ;;
    failed) need='reason' allow='' ;;
    *) die "'$status' is not a status. Use done, needs-human, waiting, checking, answered or failed." ;;
  esac
  for key in $need; do
    [ -n "${!key}" ] || die "a hand-off with status $status needs a '$key:' line."
  done
  for key in next summary flags question options answer reason; do
    [ -z "${!key}" ] || in_list "$key" "$need $allow" ||
      die "a hand-off with status $status has no '$key:' line. Take it out."
  done
  [ -z "$next" ] || in_list "$next" "$HANDOFF_STEPS" ||
    die "'$next' is not a step that can come next. The steps are: $HANDOFF_STEPS."
  # A wait is no question: only the pr step of a stacked slice records one,
  # once it finds the pull request of the slice below not open yet, and
  # ocnus's watch resumes it once that one opens (stack_waits, in stack.sh).
  [ "$status" != waiting ] || [ "$step" = pr ] ||
    die "waiting is for the pr step alone, which waits for the pull request of the slice below to open: write 'step: pr', or another status for the $step step. Nothing was recorded."
  # Nor is a wait for the checks: only the pr step records one, once its pull
  # requests are open and pushed, and ocnus's watch asks the human to merge
  # them once every check on them has passed (merges_ask, in merges.sh).
  [ "$status" != checking ] || [ "$step" = pr ] ||
    die "checking is for the pr step alone, which waits for the checks of its pull requests: write 'step: pr', or another status for the $step step. Nothing was recorded."
  # A card is researched only when `task new` starts it so, before its run
  # starts, so no step hands a card on to research.
  [ "$next" != research ] ||
    die "no step hands a card on to research: a card is researched only when ocnus task new starts it with --research, before its run starts. Write the step that comes next. Nothing was recorded."
  # The research step goes on to the write-up, or ends the card when the
  # human approved none of what it found.
  [ "$step $status" != 'research done' ] || [ "$next" = define ] || [ "$next" = merged ] ||
    die "research hands on to define, once the human has chosen which things to do, or to merged, when they chose none: write 'next: define' or 'next: merged', not 'next: $next'. Nothing was recorded."
  # A card takes the quick path only by its quick label in the Flow group or
  # by `task new --quick`, both set before its run starts, so define hands no
  # card on to it.
  [ "$step $status $next" != 'define done quick' ] ||
    die "define hands no card on to quick: a card takes the quick path only by its quick label in the $FLOW_GROUP group or by \`ocnus task new --quick\`, both set before its run starts. Write 'next: plan' once the Specification is on the card. Nothing was recorded."
  # A quick card goes on to its build phase once the human approves it, or to
  # the full write-up.
  [ "$step $status" != 'quick done' ] || [ "$next" = start ] || [ "$next" = define ] ||
    die "quick hands on to start, once the human has approved the card, or to define, for the full write-up: write 'next: start' or 'next: define', not 'next: $next'. Nothing was recorded."
  # The setting approves only two things: a card at breakdown's approval,
  # while the breakdown approval is off, and the review step's send-back to
  # the build step, while the rebuild approval is off, as the settings file
  # says now. When the file cannot be read the approval may be on, so it is
  # refused then too. Which send-backs the setting approves, the second and
  # the third, is read from the store below, once sqlite3 is known to be
  # there.
  if [ -n "$approved" ]; then
    case "$step $status $next" in
      'breakdown done start' | 'review done build') ;;
      *) die "'approved:' goes only on breakdown's done block with next: start, when the setting approved the card, or on the review step's done block with next: build, when the setting sent the work back to the build step a second or a third time. The setting approves nothing else: anywhere else, the human approves, and their answer is the approval. Take the line out. Nothing was recorded." ;;
    esac
    [ "$approved" = setting ] ||
      die "'approved:' can only be 'setting', for a card the setting approved with the breakdown approval off, or a send-back it approved with the rebuild approval off. When the human approves, their answer is the approval: take the line out. Nothing was recorded."
    if [ "$step" = breakdown ]; then
      settings_load ||
        die "the breakdown approval cannot be read, so the setting cannot approve the card: the human approves the card then. Ask them, with the 'approved:' line out. Nothing was recorded. $SETTINGS_WHY"
      [ "$SET_APPROVAL_BREAKDOWN" = false ] ||
        die "the breakdown approval is on, so the setting cannot approve the card: the human approves the card then. Ask them, with the 'approved:' line out. Nothing was recorded."
    else
      settings_load ||
        die "the rebuild approval cannot be read, so the setting cannot send the work back to the build step: the human is asked then. Ask them, with the 'approved:' line out. Nothing was recorded. $SETTINGS_WHY"
      [ "$SET_APPROVAL_REBUILD" = false ] ||
        die "the rebuild approval is on, so the setting cannot send the work back to the build step: the human is asked then. Ask them, with the 'approved:' line out. Nothing was recorded."
    fi
  fi
  # How the human closed a card before it was built: done or canceled. Only
  # the block that ends such a card says so, done with merged next at one of
  # CLOSED_STEPS; pr's merge never does, since its card is done once it has
  # merged.
  if [ -n "$closed" ]; then
    [ "$status $next" = 'done merged' ] && in_list "$step" "$CLOSED_STEPS" ||
      die "'closed:' goes only on the done block with next: merged of define, plan, breakdown or research, which ends a card the human closed before it was built: closed: done when they said the card is done, or closed: canceled when they said to cancel it. Take the line out. Nothing was recorded."
    [ "$closed" = done ] || [ "$closed" = canceled ] ||
      die "'closed:' can only be 'done' or 'canceled': done when the human said the card is done, which moves it to Done, or canceled when they said to cancel it, which moves it to Canceled. Nothing was recorded."
  fi
  # The risk tier the review step set from the files the change touches
  # (sdlc-review): only its done block says it, with pr next or build next.
  if [ -n "$risk" ]; then
    [ "$step $status" = 'review done' ] ||
      die "'risk:' goes only on the review step's done block, with the tier it set from the files the change touches: take the line out. Nothing was recorded."
    case $risk in
      high | normal | low) ;;
      *) die "'risk:' can only be high, normal or low: the tier the review step set from the files the change touches. The paths that set it go on the Review's Risk line, not here. Nothing was recorded." ;;
    esac
  fi
  # The findings of the review step's round (sdlc-review): only its done
  # block gives them, each as <Grade> <repo>: <class of bug>, separated by
  # |, so that `task findings` can tell each one's grade, repo and class. A
  # repo is a folder's name, with no space, colon or slash in it.
  if [ -n "$findings" ]; then
    [ "$step $status" = 'review done' ] ||
      die "'findings:' goes only on the review step's done block, with the findings of its round: take the line out. Nothing was recorded."
    local item rest="$findings|" finding_re='^(Critical|Important|Minor) [A-Za-z0-9._-]+: [^[:space:]]'
    while [ -n "$rest" ]; do
      item=${rest%%|*} rest=${rest#*|}
      item=${item#"${item%%[![:space:]]*}"} item=${item%"${item##*[![:space:]]}"}
      [[ $item =~ $finding_re ]] ||
        die "'findings:' has an item that is not a finding: '$item'. Each is a finding's grade, Critical, Important or Minor, then its repo's name, a colon and its class of bug, as in 'Important ocnus: unquoted variable', and the items are separated by ' | '. Its file and line go in the Review, not here. Nothing was recorded."
    done
  fi

  have_sqlite ||
    die "$SQLITE is not installed, so the hand-off was not recorded. Write the block in your message instead."
  # The setting sends the work back to the build step only the second and
  # the third time, counted from the review step's earlier done rows with
  # build next for the card, whoever approved them: the review step sends it
  # back the first time without asking, and asks the human before a fourth
  # and each one after, so that a card whose work never comes right still
  # stops. A store with no handoffs table yet, as one that other tables made
  # first, holds none.
  if [ "$step $status $next $approved" = 'review done build setting' ]; then
    local sent=0 tables
    if [ -f "$STORE" ]; then
      tables=$(store "$STORE" "select count(*) from sqlite_master where type = 'table' and name = 'handoffs';") || tables=''
      case $tables in
        0) ;;
        1) sent=$(store "$STORE" "select count(*) from handoffs
             where space = $(sql_str "$name") and card = $(sql_str "$card") and step = 'review' and status = 'done' and next = 'build';") ||
             sent='' ;;
        *) sent='' ;;
      esac
    fi
    case $sent in
      1 | 2) ;;
      0) die "the review step sends the work back to the build step the first time without asking, so no approval goes with a first send-back: take the 'approved:' line out. Nothing was recorded." ;;
      '' | *[!0123456789]*) die "could not read from $STORE how many times $card was sent back to the build step, so the setting cannot send it back: the human is asked then. Ask them, with the 'approved:' line out. Nothing was recorded." ;;
      *) die "$card has been sent back to the build step $sent times already, and the setting sends the work back only the second and the third time: the human is asked before a fourth and each one after. Ask them, with the 'approved:' line out. Nothing was recorded." ;;
    esac
  fi
  # Only a card `task new` started at research has a research step: its
  # latest new row names research next (record_start).
  if [ "$step" = research ]; then
    [ -f "$STORE" ] && [ "$(store "$STORE" "select next from handoffs
        where space = $(sql_str "$name") and card = $(sql_str "$card") and step = 'new' order by id desc limit 1;")" = research ] ||
      die "$card was not started at the research step, so it has no research hand-off: a card is researched only when ocnus task new starts it with --research (see: ocnus task log $name $card). Nothing was recorded."
  fi
  # The research step always asks the human which of the things it found
  # to do, whatever the breakdown approval says, so it goes on only right
  # after their answer, which the agent records as research answered. A
  # card whose run has ended is refused below, as closed already.
  if [ "$step $status" = 'research done' ]; then
    case $(store "$STORE" "select step || ' ' || status || ' ' || coalesce(next, '') from handoffs
        where space = $(sql_str "$name") and card = $(sql_str "$card") order by id desc limit 1;") in
      'research answered ' | *' done merged') ;;
      *) die "the research step always asks the human which of the things it found to do, so it hands on only right after their answer. Ask them, record their answer as research answered, then record this block again. Nothing was recorded." ;;
    esac
  fi
  # Only the human approves a quick card, whatever the breakdown approval
  # says: quick hands on to start only right after their answer to its
  # question, which the agent records as quick answered before this block.
  if [ "$step $status $next" = 'quick done start' ]; then
    [ -f "$STORE" ] && [ "$(store "$STORE" "select step || ' ' || status from handoffs
        where space = $(sql_str "$name") and card = $(sql_str "$card") order by id desc limit 1;")" = 'quick answered' ] ||
      die "only the human approves a quick card, so quick hands on to start only right after their answer to its question. Ask them, record their answer as quick answered, then record this block again. No setting approves a quick card. Nothing was recorded."
  fi
  # Build hands on to define only for a quick card, whose change outgrew its
  # short Plan and which the human had written up in full (sdlc-build): the
  # card's latest approval, its last done row with start next, is the quick
  # step's. A card approved at breakdown has its full Plan already, and its
  # task is not one to throw away.
  if [ "$step $status $next" = 'build done define' ]; then
    [ -f "$STORE" ] && [ "$(store "$STORE" "select step from handoffs
        where space = $(sql_str "$name") and card = $(sql_str "$card") and status = 'done' and next = 'start'
        order by id desc limit 1;")" = quick ] ||
      die "build hands on to define only for a quick card, whose change outgrew its short Plan and which the human had written up fully. $card was not approved on the quick path (see: ocnus task log $name $card), so its build step hands on to review: write 'next: review' once the work is done, or ask the human. Nothing was recorded."
  fi
  # Only a slice stacked on a slice whose merge is not recorded waits for its
  # pull request: a card that is not stacked, or whose slice below and each
  # slice a repo of it sits on have merged, opens its own into the default
  # branch with nothing to wait for (stack_waits_on, in stack.sh). Nor does
  # one that waits on a slice that has failed, or has no task on this
  # machine, whose pull request may never open, so that the wait might never
  # end: its pr step asks the human what to do instead (stack_below_stuck, in
  # stack.sh).
  if [ "$status" = waiting ]; then
    local below='' stuck='' slices='' role='' rows='' cbelow=''
    slices=$(stack_waits_on "$name" "$card") ||
      die "$card is not stacked on a slice below whose merge is not recorded, so its pr step has no pull request below to wait for (see: ocnus task stack $name $card). Open its pull request into the default branch, as sdlc-pr says. Nothing was recorded."
    # The card's slice below, which may have merged though a slice further
    # down that a repo of it sits on has not.
    rows=$(stack_rows "$name" "$card" 2>/dev/null) || rows=''
    cbelow=$(awk -F $'\x1f' '$2 != "" { print $2; exit }' <<< "$rows")
    while IFS= read -r below; do
      [ -n "$below" ] || continue
      stuck=$(stack_below_stuck "$name" "$below") || continue
      [ "$stuck" != 'has failed' ] || stuck="has failed (see: ocnus task log $name $below)"
      role='the slice below it'
      [ "$below" = "$cbelow" ] || role='a slice further below it, which it sits on'
      die "$card does not wait for the pull request below: $below, $role, $stuck, so its pull request may never open. Ask the human what to do instead, as sdlc-pr says. Nothing was recorded."
    done <<< "$slices"
  fi
  local id
  { store_ready && id=$(store_handoff --unless-merged "$name" "$card" "$step" "$status" "$next" "$summary" "$flags" "$question" "$options" "$answer" "$reason" "$approved" "$closed" "$risk" "$findings"); } ||
    die "the hand-off was not recorded: could not write to $STORE. Write the block in your message instead."
  # Once every pull request for the card has merged and that is recorded, by
  # ocnus's watch on the merges (merges.sh) or by a hand-off, the card's
  # run is over: a second record of the merge, or anything after it, would
  # make the log say it twice.
  # A card the human closed before it was built has nothing merged: it is
  # told by the step that ended it, or by this block's when the store cannot
  # say.
  if [ "$id" = merged ]; then
    local ended
    ended=$(store "$STORE" "select step from handoffs where space = $(sql_str "$name") and card = $(sql_str "$card")
      order by id desc limit 1;") || ended=''
    [ -n "$ended" ] || ended=$step
    ! in_list "$ended" "$CLOSED_STEPS" ||
      die "$card is closed already, so this hand-off was not recorded. Its run ended at $ended once the human closed it, and task log shows $card as closed, so there is nothing more to record for it."
    die "$card's merge is recorded already, so this hand-off was not recorded. Every pull request for $card has merged, and task log shows $card as merged, so there is nothing more to record for it."
  fi
  for key in $HANDOFF_KEYS; do
    [ -z "${!key}" ] || printf '%s: %s\n' "$key" "${!key}"
  done
  # The card moves in Linear at six hand-offs. The hand-off is recorded by
  # now, so a card that cannot be moved is a note, never a failure. It goes to
  # stderr, so that stdout is the block as it was recorded. A move Linear
  # refused for its rate limit, or for an error that may pass, is kept, for
  # ocnus's watch to make once Linear can be asked, which the note says in
  # place of the card that was not moved (kept_try, in linear-kept.sh).
  #   - The write-up phase asks the human to approve the card: a needs-human
  #     hand-off whose kind is an approval, breakdown's or the quick step's
  #     (ask_kind, in asks.sh). That is written-up, which only a team's map
  #     moves a card at (moves.sh), as at built and reviewed below: the card
  #     alone, since its sub-issues are made once it is approved.
  #   - The human has approved the card, and its sub-issues exist when it was
  #     sliced: sdlc-breakdown records this only then. The card, and each of
  #     its sub-issues, moves to its team's first not-started status. Each
  #     card that was not moved is added to the row's flags too, after any the
  #     agent gave, so that `task log` shows it under the row once the tab
  #     that said so has gone (handoff_move). sdlc-quick's approval of a
  #     quick card, quick done with start next, moves it the same way: it has
  #     no sub-issues. Each card goes by its own team's map for approved,
  #     when it has one, and to the status above when it has none. Before
  #     breakdown's moves, each open sub-issue is held for this machine in
  #     Linear (holder_approve, in linear-holder.sh), so that none is in Todo
  #     with no machine holding it; the card itself is held at the end, as at
  #     any hand-off. Each sub-issue left without that hold is added to the
  #     row's flags as a card not moved is, before them.
  #   - The build step has handed off done, or the review step has handed on
  #     to pr: built and reviewed. Only a team's map moves a card then
  #     (moves.sh), so the card moves only when its team maps the move, and
  #     Linear is asked nothing when it does not. A card that was not moved,
  #     such as for a name its team no longer has, is kept on the row's flags
  #     as the approval's are.
  #   - Every pull request for the card has merged, so its work is finished.
  #     Whatever records the merge, ocnus's watch on the merges or a
  #     hand-off, moves the card to Done, or where its team's map puts it at
  #     merged, and a slice's parent once its slices are closed, and
  #     archives what is closed (merge_linear). A move kept for ocnus's
  #     watch to make is added to the row's flags (kept_try).
  #   - The human has closed the card before it was built: define, plan,
  #     breakdown or research done with merged next, once the human said
  #     the card is done, approved none of what its research found, or said
  #     to cancel it (CLOSED_STEPS). It moves the card to Done
  #     the same way, whatever its team's map says for merged, since nothing
  #     merged, or, with closed: canceled, to its team's first canceled
  #     status, and never to Done then, not even when that move fails. It
  #     keeps each card that was not moved on the row's flags, as the
  #     approval does (handoff_move), and archives what is closed. Nothing
  #     merged, so there is no task to finish: its session, which recorded
  #     the end, is put away once its turn ends, as `task start` puts a
  #     write-up session away, in the tab named after the card (start_close
  #     and task_close, in close.sh). A researched card's research task is
  #     thrown away before its tab closes; any other card closed during its
  #     write-up has none.
  # A researched card's research task goes at its approval too, breakdown
  # done with start next, before the agent runs `task start`, which makes
  # the card's task under the same name: the research step that worked in
  # it is over (card_researched, in close.sh, since close_kind names the card's
  # session write-up once this row is recorded). One that cannot be thrown
  # away is a note: `task start` says what is left there.
  # Any needs-human hand-off of an agent's parks its card, besides any move
  # (handoff_park): its session is put away once the turn that asked ends,
  # with the card's task left as it is, and an answer brings it back. So
  # does the pr step's wait for the pull request below, which ocnus's watch
  # brings back once that one opens, and its wait for the checks, whose
  # merge question ocnus's watch records, and an answer to it brings back.
  if [ "$status" = done ] && [ "$next" = start ] && { [ "$step" = breakdown ] || [ "$step" = quick ]; }; then
    if [ "$step" = breakdown ]; then
      # The sub-issues' holds, kept for ocnus's watch to make when Linear
      # refused them for a reason that may pass (kept_try, in linear-kept.sh).
      local subs
      subs=$(kept_try "$name" "$card" "$id" subs approved) || true
      [ -z "$subs" ] || printf '%s\n' "$subs" >&2
      handoff_keep "$id" "$(holder_unheld_notes "$subs")" 'which sub-issues were not held for this machine'
      handoff_keep "$id" "$(kept_notes "$subs" kept)" 'which writes were kept'
    fi
    handoff_move "$name" "$card" approved "$id"
    if [ "$step" = breakdown ] && card_researched "$name" "$card"; then
      throw_task_away "$(cd -P "$SPACES/$name" && pwd)" "$card" >&2 ||
        printf "  note      %s's research task was left, as said above. Look at what is there, then remove it yourself (see guide/tasks/research-cards.md): ocnus task start makes the card's task under the same name.\n" "$card" >&2
    fi
  elif [ "$status" = done ] && [ "$next" = merged ] && in_list "$step" "$CLOSED_STEPS"; then
    local session='' to=completed
    # The tab's session: a researched card's, whose research task goes with
    # it, or the write-up's.
    session=$(close_kind "$name" "$card")
    [ "$closed" != canceled ] || to=canceled
    handoff_move "$name" "$card" "$to" "$id"
    linear_archive_note "$name" "$card" >&2 || true
    start_close "$name" "$card" "$(cd -P "$SPACES/$name" && pwd)" "$session" >&2
  elif [ "$status" = done ] && [ "$next" = merged ]; then
    local merged
    merged=$(merge_linear "$name" "$card" "$id" 2>&1)
    [ -z "$merged" ] || printf '%s\n' "$merged" >&2
    handoff_keep "$id" "$(kept_notes "$merged" kept)" 'which moves were kept'
  elif [ "$step $status $next" = 'build done review' ]; then
    ! moves_mapped "$card" built || handoff_move "$name" "$card" built "$id"
  elif [ "$step $status $next" = 'review done pr' ]; then
    ! moves_mapped "$card" reviewed || handoff_move "$name" "$card" reviewed "$id"
  elif [ "$status" = needs-human ]; then
    ask_kind "$step" "$options"
    [ "$ASK_KIND" != approval ] || ! moves_mapped "$card" written-up || handoff_move "$name" "$card" written-up "$id"
    handoff_park "$name" "$card" "$id"
  elif [ "$status" = waiting ] || [ "$status" = checking ]; then
    handoff_park "$name" "$card" "$id"
  fi
  # The pull requests wait on the human now, so ocnus's watch on the
  # merges runs, to record their merge, or to wake the agent for one closed
  # or in conflict. With stacking on, a review step that hands on to pr has
  # it run too, to start the slice above on this one (stack.sh). A wait for
  # the pull request below has it run, to resume the card once that one
  # opens (stack_waits). A wait for the checks has it run, to ask the human
  # to merge once every check has passed (merges_ask).
  if [ "$step $status" = 'pr needs-human' ] || [ "$status" = waiting ] || [ "$status" = checking ]; then
    merges_wake
  elif [ "$step $status $next" = 'review done pr' ] && settings_load 2>/dev/null && [ "$SET_STACK" = true ]; then
    merges_wake
  fi
  # The card's attachment in Linear, held by this machine with this row in
  # its log, and in the build phase its commits on origin, so that another
  # machine can take the card should this one be lost (holder_sync, in
  # linear-holder.sh). Last, as it asks Linear and origin, and on stderr, so
  # that stdout is the block as it was recorded. It never fails the hand-off.
  # A write Linear refused for a reason that may pass is kept for ocnus's
  # watch to make, which the row's flags say (kept_write, in linear-kept.sh).
  kept_write "$name" "$card" "$id" hold sync
}

# Park a card once its agent has asked the human, from task_handoff once it
# has recorded a needs-human hand-off, or the pr step's wait for the pull
# request below, which is no question but parks the card the same way, with
# the wait's id in the question's place: start `task close` for the session of
# the phase the card is in, detached in herdr-core, as `task start` starts it
# for a write-up session (start_close, in close.sh), with the kind close_kind
# gives, write-up, research or build, and with the question's id, after
# --asked. It waits for the turn that asked to end, ends the session with
# /exit, waits for the tab's shell and closes the tab, or ends its terminals
# with the app closed. It does so only while the card still waits on that
# question once the turn has ended, so that a session that took an answer
# typed in its tab meanwhile is left as it is, and stops its /exit while hc
# holds it back for someone writing in the tab (end_agent, in close.sh).
# While it waits, the card is not parked yet, so that nothing resumes it or
# types into its tab (card_parked and resume_open, in resume.sh, answer_send
# in asks.sh and agent_wake in merges.sh). It leaves the task, its
# worktrees and its branch as they are, records nothing, and never kills an
# agent that does not exit: its tab stays open. The card is parked then,
# and `task answer`, `task resume`, ocnus's watch or Herdr brings the
# session back (resume.sh), which is not put away again until it asks
# again: an answered or done hand-off parks nothing.
# Only a session ocnus can continue is put away (resume_find, in resume.sh):
# a Claude Code session recorded for the phase, whose transcript Claude Code
# keeps, with claude as the harness here and on the PATH, as card_parked
# asks of a parked card. card_parked itself would refuse it, since the agent
# is still in its tab as it records the hand-off. Any other agent stays open
# in its tab, as does any agent with no hc to put it away. What start_close
# says goes to stderr, so that stdout is the block as it was recorded.
#   handoff_park <space> <card ID, in upper case> <the question's id>
handoff_park() {
  local name=$1 card=$2 asked=$3 dir
  # The id is this row's, from sqlite3 itself; anything else parks nothing.
  case $asked in '' | *[!0123456789]*) return 0 ;; esac
  have_hc || return 0
  dir=$(cd -P "$SPACES/$name" 2>/dev/null && pwd) || return 0
  resume_find "$name" "$card" "$dir" || return 0
  command -v "$HARNESS" >/dev/null 2>&1 || return 0
  start_close "$name" "$card" "$dir" "$RESUME_KIND" '' "$asked" >&2
}

# Move the card in Linear as a hand-off is recorded, as linear_move_note
# does, and keep the move for ocnus's watch when Linear refused it for a
# reason that may pass (kept_try, in linear-kept.sh), saying on stderr what
# happened to each card, and add each card that was not moved, and each move
# kept, to the row's flags, after any the agent gave, so that `task log`
# shows it under the row once the tab that said so has gone.
#   handoff_move <space> <card ID, in upper case> <written-up|approved|built|reviewed|completed|canceled> <the row's id>
handoff_move() {
  local space=$1 card=$2 to=$3 id=$4 moves
  moves=$(kept_try "$space" "$card" "$id" move "$to") || true
  [ -z "$moves" ] || printf '%s\n' "$moves" >&2
  handoff_keep "$id" "$(kept_notes "$moves")" 'which cards were not moved'
}

# Add the text $2 to the flags of the row whose id is $1, after any there,
# `; ` between them, so that `task log` shows it under the row once the tab
# that said it has gone, or say on stderr that it could not, naming what the
# text says as $3. Nothing, when the text is empty.
#   handoff_keep <the row's id> <the text> <what it says>
handoff_keep() {
  local id=$1 kept=$2
  # The id is this row's, from sqlite3 itself; anything else is not used.
  case $id in '' | *[!0-9]*) return 0 ;; esac
  [ -z "$kept" ] ||
    store "$STORE" "update handoffs set flags = coalesce(flags || '; ', '') || $(sql_str "$kept") where id = $id;" ||
    printf 'could not add to the hand-off %s, so task log does not show them\n' "$3" >&2
}

# Once every pull request for a card has merged and that is recorded, by
# ocnus's watch on the merges or by a hand-off, its work is
# finished: move the card to its team's first completed status, or where its
# team's map puts it at merged, and for a slice, the card it was sliced from
# too, by its own team's map, once every one of that card's sub-issues is
# closed; while any is open, the note names them. For a sliced card of a
# team with a map, a slice whose merge is recorded counts as closed, and once
# none is open the sliced card's own merge is recorded in the space too
# (linear_move). A move Linear refused for a reason that may pass is kept
# for ocnus's watch to make, for the row given, whose flags the caller adds
# that to (kept_try, in linear-kept.sh). A card the human closed merged
# nothing, so it is moved by completed instead (handoff_move, in
# task_handoff), to the first completed status, whatever the map says. Then, with archiving on, archive the card, and every other closed card of
# the space's teams (archive.sh); with it off, Linear is asked nothing more.
# A card with a parent or sub-issues is archived with its family, the parent
# and its slices, once all of them are closed. The moves come first, so the
# merge of a parent's last open slice finds the family closed, and archives
# all of it. It says one line for each thing done or not done. A card that
# cannot be moved or archived is a note, never a failure, since the merge is
# recorded by now.
#   merge_linear <space> <card ID, in upper case> [<the merge's row id>]
merge_linear() {
  kept_try "$1" "$2" "${3:-}" move merged || true
  linear_archive_note "$1" "$2" || true
}

# Record the merge of a sliced card of a team with a map once the merge of
# its last open slice is recorded, in the space that merge was recorded in:
# a row of the card's own, whose step is merged, done with merged next, as a
# merge is, and naming that slice. No step recorded it and no time went into
# it, so the log gives it none (log_view). Nothing is recorded when the
# card's merge is its latest row already. It says what became of it, and
# never stops: the slice's merge is recorded by now.
#   merge_whole <space> <the sliced card> <its slice whose merge was recorded>
merge_whole() {
  local space=$1 card=$2 slice=$3 id=''
  if have_sqlite && store_ready; then
    id=$(store_handoff --unless-merged "$space" "$card" merged done merged \
      "$slice, the last of $card's slices that was open, has merged, so $card counts as merged. Recorded by ocnus." \
      '' '' '' '' '' '' '' '' '') || id=''
  fi
  case $id in
    merged) ;;
    '' | *[!0-9]*) say "$card's merge could not be recorded in '$space', though none of its slices is open" ;;
    *) say "$card's merge is recorded in '$space': none of its slices is open" ;;
  esac
}

# --- the log ----------------------------------------------------------------

# One query works out a card's view: each hand-off with its label, how long it
# took, whether it is a wait, and where the card stood after it. The plain log
# and the JSON both read it, so they cannot disagree, and a Herdr mod that
# draws the JSON formats nothing. With no card it works out the view of every
# card in the space at once, and the list of cards is each one's latest row.
#
# Nothing about time is stored beyond each row's own. A step's time is from
# the row before it to its own row. The time from a needs-human row to its
# answered row is waiting on the human and belongs to no step. A needs-human
# row with nothing after it is still waiting, measured to now. A `new` row
# starts a run, so it has no time, however long ago the run before it ended.
# A `start` row, from `task start`, shows as a `new` row does but starts no
# run: the time before it was the human's, and the build phase's first step,
# refresh, is timed from it.
# A card whose row is done with merged next stands at merged: its pull
# requests have merged, and nothing comes after. A card the human closed
# before it was built ends with the same row from research, define, plan or
# breakdown (CLOSED_STEPS), with nothing merged, so it is told as closed: in
# what, in state, and as the card's word in its own JSON, Closed. A sliced
# card of a team with a map has a merge of its own once its last open slice
# has merged, a row whose step is merged (merge_whole): ocnus recorded it,
# no step, so like a start row it has no time, and it reads as merged, its
# what saying its last slice merged.
#
# What Herdr says about each card's agent (agents.sh) is read for each run of
# the log and never stored: it is joined onto the view, as the table agents,
# after the view has worked out every step and its time, so no row and no
# step's time depends on it. So is what ocnus's watch on the merges last
# saw of a card whose pull requests wait on the human (merges_seen): files in
# the merges folder beside the store, merges/.alive, the time its latest pass
# began, and merges/<space>/<card>, the time and what that pass saw of the
# card's pull requests. They are never rows in the store, and nothing in the
# log reads them but the agent, and the counts in the list's JSON, which mark
# each card from the same table (counts_sql).
#
# What each step's agents used, in tokens and in dollars, is not in the store
# either: it is in the cost file, which the agents' status lines add to
# (cost.sh). The log attaches it read-only for each run, when there is one,
# and reads each row's figures beside the row (cost_view): those of the turns
# that follow the row before it. With no cost file, or one that cannot be
# read, every row is not recorded, and the rest of the log is as it was.

# SQL for a number of seconds as text: 50s, 1m 44s, 1h 02m, 3d 04h. @ stands
# for the column that holds the seconds.
sql_took() {
  local t="case when @ < 60 then @ || 's'
    when @ < 3600 then (@ / 60) || 'm ' || printf('%02d', @ % 60) || 's'
    when @ < 86400 then (@ / 3600) || 'h ' || printf('%02d', @ % 3600 / 60) || 'm'
    else (@ / 86400) || 'd ' || printf('%02d', @ % 86400 / 3600) || 'h' end"
  printf '%s' "${t//@/$1}"
}

# SQL that starts a query on one card's view, or on every card's in the
# space, as the table `shown`. Each card's rows are worked out on their own.
# prev is the id of the row before each row, which the row's figures are
# read by (cost_view, in cost.sh), and after the id of the row after it.
# A card handed over to another machine has a row of its own here, its step
# handover, done with no next (handover.sh): it is no step's work, so it has
# no time, and it reads as handed over, where the card stands on no step.
# A start row, of `task new` or `task start`, is no step's work, so it has no
# time and reads as started. The question ocnus's watch asks about a card it
# could not start (chain.sh), start needs-human, is no work either, so it has
# no time, and reads as a question; the human's answer to it is timed as the
# wait on them it ends.
# The pr step of a stacked slice that waits for the pull request of the
# slice below to open, pr waiting (task_handoff), waits on that slice, not on
# the human: it reads as waiting on the pull requests of the slices its
# repos sit on, as the stacks table names them (stack_waits_sql, in
# stack.sh), as ABC-102's pull request, or ABC-102's pull request in api and
# ABC-101's in web where its repos sit on different slices, or on the pull
# request below once that table names none, and how long it has waited
# is its waiting_below, never its waiting, which is for a wait on the human
# alone, as the mods that draw the view read it. The row after it, once
# ocnus's watch has resumed the card, is timed as that wait, its kind below,
# never wait, and the Trace gives it no room (trace.sh).
# The pr step's wait for the checks of its pull requests, pr checking
# (task_handoff), is no wait on the human either: it reads as pr waits for
# its checks, the card stands waiting on its checks, and how long it has
# waited is its waiting_below, as for the pull request below. The row after
# it, the merge question ocnus's watch records once every check has passed
# (merges_ask, in merges.sh), or the agent's answer to what the watch woke
# it for, is timed as that wait, waited 4m 10s for its checks, its kind
# checks, and the Trace gives it no room either.
# A store made before the approved line, the closed line, the risk line or
# the findings line has no column for it until a hand-off is recorded in it,
# and the log never adds one,
# since it reads a store it cannot write too: its rows are read with that
# line null.
#   log_view <space> <card, or empty for all>
log_view() {
  local cards='' added='' column have
  [ -z "$2" ] || cards="and card = $(sql_str "$2")"
  have=$(store_added) || have=''
  for column in $STORE_ADDED; do
    case " $have " in *" $column "*) added="$added, $column" ;; *) added="$added, null as $column" ;; esac
  done
  printf "with base as (
      select id, at, card, step, status, next, summary, flags, question, options,
        answer, reason%s,
        lag(at) over w as prev_at, lag(status) over w as before, lead(id) over w as after,
        lag(id) over w as prev,
        sum(case when step = 'new' then 1 else 0 end) over w as run
      from handoffs where space = %s %s
      window w as (partition by card order by id)),
    timed as (
      select *,
        case when step in ('new', 'merged', 'handover') or (step = 'start' and status <> 'answered') or prev_at is null then null
          else max(cast(strftime('%%s', at) - strftime('%%s', prev_at) as integer), 0) end as seconds,
        case when after is null and status in ('needs-human', 'waiting', 'checking')
          then max(cast(strftime('%%s', 'now') - strftime('%%s', at) as integer), 0) end as open_seconds,
        case when status = 'checking' or before = 'checking' then 'its checks'
          when status = 'waiting' or before = 'waiting'
          then coalesce(%s, 'the pull request below') end as pull
      from base),
    labeled as (
      select *,
        case when step = 'new' or (step = 'start' and status = 'done') then 'start'
          when status = 'answered' and before = 'needs-human' then 'wait'
          when before = 'waiting' then 'below'
          when before = 'checking' then 'checks'
          else 'step' end as kind,
        case when step = 'merged' then 'its last slice merged'
          when step = 'handover' then 'handed over'
          else status || case when next is null then ''
            when step in ($CLOSED_STEPS_SQL) and status = 'done' and next = 'merged' then ', then closed'
            else ', then ' || next end end as what,
        case when step = 'new' or (step = 'start' and status = 'done') then 'started'
          when step = 'merged' then 'merged'
          when step = 'handover' then 'handed over'
          when status = 'done' then step || ' done'
          when status = 'needs-human' then step || ' asked a question'
          when status = 'answered' then 'answered'
          when status = 'failed' then step || ' failed'
          when status in ('waiting', 'checking') then step || ' waits for ' || pull
          else step || ' ' || status end as label,
        case when seconds is null then '' else (%s) end as short,
        case when seconds is null then ''
          when status = 'answered' and before = 'needs-human' then 'waited ' || (%s)
          when before in ('waiting', 'checking') then 'waited ' || (%s) || ' for ' || pull
          when before = 'needs-human' then (%s) || ', includes waiting on the human'
          else (%s) end as took,
        case when open_seconds is null or status in ('waiting', 'checking') then ''
          else 'waiting on the human for ' || (%s) end as waiting,
        case when open_seconds is null or status not in ('waiting', 'checking') then ''
          else 'waiting on ' || pull || ' for ' || (%s) end as waiting_below
      from timed),
    shown as (
      select *,
        case when status = 'needs-human' then 'waiting on the human'
          when status in ('waiting', 'checking') then 'waiting on ' || pull
          when step = 'new' or (step = 'start' and status = 'done') then 'started'
          when step = 'handover' then 'handed over'
          when step in ($CLOSED_STEPS_SQL) and status = 'done' and next = 'merged' then 'closed'
          when status = 'done' and next = 'merged' then 'merged'
          else label || substr(what, length(status) + 1) end as state
      from labeled)" \
    "$added" "$(sql_str "$1")" "$cards" "$(stack_waits_sql "$1" base.card)" \
    "$(sql_took seconds)" "$(sql_took seconds)" "$(sql_took seconds)" "$(sql_took seconds)" "$(sql_took seconds)" \
    "$(sql_took open_seconds)" "$(sql_took open_seconds)"
}

# SQL that starts a query on one card's view (log_view) and goes on to the
# card's steps, as the table `steps`: each with its number n, its run, the
# step, the seconds it started and ended, s and e, and whether it is open.
# `task events` (events_base, in events.sh) and `host report --card`
# (host_card, in host.sh) both read their steps from it, so that a step in
# one is the step in the other, and their times are the log's, as `task log`
# shows them.
# A step is each time the card was in it: hand-offs of one step in a row,
# from the hand-off before the first to the last, so the time it waited on
# the human is inside it. A `new` or a `start` row has no time in the view,
# so it has no step, and nor has the row of a card handed over. Nor has the start step at all: no agent runs it, so the
# question ocnus's watch asks about a card it could not start, and the
# human's answer to it, are no step's time either. The step under way runs
# to <now> and is open: the one the log counts as under way (card_agent in
# agents.sh), one whose question still waits, or the pr step while it
# waits for the pull request of the slice below to open (pr waiting), or for
# the checks of its pull requests (pr checking).
# Each table is worked out once, whatever the card's length:
#   flagged, grouped  the card's rows, numbered by the time it was in a step
#   spans, latest     each of those times' first and last row, and the
#                     card's latest row with the step under way, if any
#   ended, steps      the steps, in order, the one under way running to <now>
# It ends after `steps`, so the caller goes on with its own tables or its
# select. The tables are printed as they are, not as a format, so that
# strftime's %s is not read as one.
#   log_steps <space> <card> <now, in seconds>
log_steps() {
  log_view "$1" "$2"
  printf '%s' ",
    flagged(id, run, step, kind, status, next, after, t, prev_t, first) as (
      select id, run, step, kind, status, next, after,
        cast(strftime('%s', at) as integer), cast(strftime('%s', prev_at) as integer),
        case when lag(step) over (order by id) is step then 0 else 1 end
      from shown),
    grouped(id, run, step, kind, status, next, after, t, prev_t, g) as (
      select id, run, step, kind, status, next, after, t, prev_t,
        sum(first) over (order by id rows between unbounded preceding and current row)
      from flagged),
    spans(g, first_id, last_id) as (
      select g, min(id), max(id) from grouped where kind != 'start' and step not in ('start', 'handover') group by g),
    latest(run, step, t, under) as (
      select run, step, t, case when step = 'start' and status <> 'done' then null
        when status in ('answered', 'needs-human', 'waiting', 'checking') then step
        when status = 'done' and coalesce(next, '') not in ('', 'start', 'setup', 'merged') then next end
      from grouped where after is null),
    ended(o, run, step, s, e, open) as (
      select sp.g, l.run, l.step, coalesce(f.prev_t, f.t), l.t, l.after is null and l.step is u.under
      from spans sp join grouped f on f.id = sp.first_id join grouped l on l.id = sp.last_id left join latest u on 1
      union all
      select (select max(g) from grouped) + 1, run, under, t, t, 1 from latest
      where under is not null and under is not step),
    steps(n, run, step, s, e, open) as (
      select row_number() over (order by o), run, step, s, case when open then max($3, e) else e end, open from ended)"
}

LOG_USAGE='usage: ocnus task log <space> [<card>] [--json], or: ocnus task log --all [--json]'

# Run one select on the log's view with what the agents used beside it, as
# the table told (cost_view, in cost.sh), and print its answer. The cost file
# is attached read-only when there is one. When it cannot be read, the select
# is run again without it, as with no cost file, so that a cost file that is
# not one never hides the hand-offs. It fails only when the store cannot be
# read.
#   log_read <space> <the view's SQL> <the select> [<sqlite3 flag>...]
log_read() {
  local space=$1 view=$2 select=$3 out
  shift 3
  if [ -f "$COST_DB" ] &&
    out=$(store ${@+"$@"} "$STORE" "$(cost_attach "$COST_DB" c) $view$(cost_view "$space" 1) $select"); then
    printf '%s\n' "$out"
    return 0
  fi
  store ${@+"$@"} "$STORE" "$view$(cost_view "$space" 0) $select"
}

# The steps a card can stand on, in the order a card goes through them: the
# nine that the Step counts section in Herdr lists, and the card list draws
# a box for, research first, in front of define, since a card that is
# researched is researched before it is defined. merged is not one of them:
# a card whose pull requests have merged stands on no step.
COUNT_STEPS='research define plan breakdown start refresh build review pr'

# SQL for the step a card stands on, from the columns of its latest hand-off:
# the step that comes next when that hand-off is done, with setup, start's
# old name, counted as start, and that hand-off's own step otherwise: the
# step that asked, was answered or failed. A card whose next step is merged
# stands on no step, and this is null for it, as it is for a card handed
# over to another machine, whose latest row here is handover (handover.sh). The counts and the card list
# both place a card by it, as the column stand of the table latest
# (log_cards), so a card's dot in the Step counts section and its row in the
# card list are on the same step. `task asks` gives a permission prompt
# the step its card stands on by it too (asks_stands, in asks.sh).
stand_sql() {
  printf '%s' "case when step = 'handover' then null when status = 'done'
      then case next when 'setup' then 'start' when 'merged' then null else next end
    else step end"
}

# How many of the space's cards stand on each of COUNT_STEPS, and how each
# card's agent is doing, for the list's JSON: its counts, which the Step
# counts section in Herdr draws, holding no rules of its own. It prints the
# SQL for the table counted (step, nth, count, marks), a row for each step,
# with nth its place among them. It reads the tables latest, each card's
# latest row with the step it stands on (stand_sql), and agents, what Herdr
# and ocnus's watch say of each card (agents.sh), so it follows them in the
# query. A card whose next step is merged stands on no step.
#
# count is how many cards stand on the step, and marks is a JSON list with a
# mark for each of them. A card's mark is the first of these that holds:
#   - none, at start: the card is held, approved with its work not started,
#     whatever the agent of its write-up phase is doing
#   - needs-human  its agent is blocked on a prompt in its tab
#   - stuck        its agent has any state but blocked, delegating, an agent
#                  that waits on subagents it runs in the background, and
#                  retrying, one that hit an error, or looks hung, that
#                  ocnus's watch has a retry of to come (agents.sh), as the
#                  log says it: it hit an error, stopped without handing
#                  off, had its question dismissed, is not running, can't be
#                  read, is still working 10 minutes after it asked, waits
#                  on a subagent that has run for 30 minutes (overdue, in
#                  agents.sh) or looks hung with its tries spent or the
#                  space's retries off (hung, in agents.sh), or a
#                  pull request of the card's is closed, in conflict, has
#                  a check that failed, is unwatched, or is behind its
#                  default branch and not brought up to date; or its step
#                  failed. Checks still running (checking), delegating
#                  and retrying are no state here, so such a card is
#                  marked as the marks below say, in the order the card
#                  list's word takes (cards_sql): stuck when its step
#                  failed, needs-human or ready when it waits on the
#                  human, and working otherwise
#   - ready        it waits on the human at pr, and ocnus's watch says its
#                  pull requests are ready to merge (the agents table's ready)
#   - needs-human  it waits on the human
#   - working      anything else: its step is under way, its agent
#                  delegating or retrying among them, or its pr step
#                  waits for the pull request of the slice below (pr
#                  waiting), or for the checks of its pull requests (pr
#                  checking), neither of which is a wait on the human
# A step's marks come most urgent first: stuck, needs-human, ready, working.
counts_sql() {
  local s n=0 steps=''
  for s in $COUNT_STEPS; do
    n=$((n + 1))
    steps="$steps${steps:+, }('$s', $n)"
  done
  printf "steps (step, nth) as (values %s),
    placed as (
      select status, json_extract(agent, '\$.state') as doing, coalesce(ready, 0) as ready, stand
      from latest left join agents using (card)),
    marked as (
      select stand,
        case when stand = 'start' then null
          when doing = 'blocked' then 'needs-human'
          when (doing is not null and doing not in ('delegating', 'retrying', 'checking')) or status = 'failed' then 'stuck'
          when status = 'needs-human' and stand = 'pr' and ready = 1 then 'ready'
          when status = 'needs-human' then 'needs-human'
          else 'working' end as mark
      from placed),
    counted as (
      select steps.step, nth, (select count(*) from marked where stand = steps.step) as count,
        (select json_group_array(mark) from (
          select mark from marked where stand = steps.step and mark is not null
          order by case mark when 'stuck' then 1 when 'needs-human' then 2 when 'ready' then 3 else 4 end)) as marks
      from steps)" "$steps"
}

# SQL for the table latest: each card's latest row, the one with nothing
# after it, with since, how many seconds ago it was recorded, and stand, the
# step the card stands on (stand_sql). The list and a card's own JSON both
# read where a card stands, and what the card list shows of it (cards_sql),
# from it.
latest_sql() {
  printf "latest as (
      select *, max(cast(strftime('%%s', 'now') - strftime('%%s', at) as integer), 0) as since,
        %s as stand
      from shown where after is null)" "$(stand_sql)"
}

# The counts of a space with no card on any step, as the list's JSON gives
# them, for a machine with no store yet: every step with 0 and no marks. A
# step's text is its count, and start's how many cards are held.
counts_none() {
  local s text out=''
  for s in $COUNT_STEPS; do
    text=0
    [ "$s" != start ] || text='0 held'
    out="$out${out:+,}{\"step\":\"$s\",\"count\":0,\"marks\":[],\"text\":\"$text\"}"
  done
  printf '[%s]' "$out"
}

# What the card list in Herdr shows of each card, for the list's JSON: SQL
# for the table shows (card, stand, running, parked, word, label, mark, need,
# waits, close, closing), a row for each card of the space <space>. It reads
# the tables latest and agents, as counts_sql does, and the card list draws
# it, holding no rules of its own.
#
# stand is the step the card stands on (stand_sql). running is 1 while a tab
# ocnus opened for the card is open for the phase going on: the tab its
# agent is looked for in (card_seen, in agents.sh), the write-up tab until
# the work starts and then the task's tab, is open (the agents table's seen
# is not closed), and the card stands on a step, so not once it has merged.
# At start the card is approved, and its write-up agent's turn there is over
# but for the `task start` it runs, so only an agent working, blocked or with
# an error counts there. A parked card is not running, though its tab may
# hold its own shell.
#
# parked is 1 for a card that waits on the human with no agent running and a
# session ocnus can continue (the agents table's parked, from card_parked in
# resume.sh): its word is its question's, and the card list keeps its row in
# Agents, whose click resumes it with `task resume`.
#
# word is the card's status in the list, the first of these that holds, with
# its mark, the colour the counts give it, and its need, its place in the
# order of need, from 0, the most urgent:
#   Stuck       stuck        0  its agent has any state but blocked, asked,
#                               delegating, retrying or checking, checks still
#                               running, as the log says it, one that
#                               can't be read, overdue, a subagent that
#                               has run for 30 minutes, and hung, an agent
#                               that looks hung with no try of ocnus's
#                               watch's to come (agents.sh), among
#                               them, or its step failed
#   Permission  needs-human  1  its agent is blocked on a permission prompt
#   Approve?    needs-human  1  breakdown, or quick for a quick card, asks
#                               the human to approve the card
#   Asking      needs-human  1  its agent is blocked otherwise, or it asks
#                               any other question but for the merge, as
#                               ocnus's watch asks about a card a canceled
#                               card holds (asked, in agents.sh)
#   Merge?      needs-human  2  its pull requests wait on the human to merge
#               or ready           them: ready once ocnus's watch says they
#                               are ready (the agents table's ready)
#   Waiting     working      3  its pr step waits for the pull request of
#                               the slice below to open (pr waiting), or
#                               for the checks of its pull requests (pr
#                               checking), which is no question to the
#                               human, whether it is parked, as a wait
#                               parks it, or running
#   Delegating  working      3  it is running, and its agent has ended its
#                               turn to wait on subagents it runs in the
#                               background (delegating, in agents.sh)
#   Retrying    working      3  it is running, and its agent hit an error,
#                               or looks hung, that ocnus's watch has a
#                               retry of to come (retrying, in agents.sh,
#                               and retry.sh)
#   Working     working      3  it is running
# A card none of these holds for is not running, and its word, mark and need
# are null. waits is the pull requests a Waiting card waits on, as the log
# names them, as ABC-102's pull request in api and ABC-101's in web
# (stack_waits_sql, in stack.sh), or its checks for a card at pr checking,
# or null for a card whose stacks rows name none and for any other card,
# so that the card list says waiting on its checks. An approval and a merge are told as `task asks` tells them
# (ask_kind_sql, in asks.sh).
#
# label is what the card list shows first under the card's title: its
# agent's label while it is Delegating, naming the subagents it waits on, as
# "running ocnus-defects", whose time is the agent's for, or while it is
# Retrying, naming the error, or the hang, and the retry to come, as "agent
# hit an error: a server error, retry 2 of 3 in 4m 00s" or "agent looks
# hung, retry 1 of 3 due now", and null for any other word.
#
# close is 1 when the card list offers Close on the card's row, which puts
# its agent's session away (`task close --detach`, in close.sh): the card is
# running, in its write-up phase, for research or in its build phase, its
# agent looked for in the tab its step says (card_seen, in agents.sh), and it
# is Stuck, but for an agent that can't be read, which ocnus cannot tell is
# safe to end, or its agent's turn has ended there, idle or done, as while its
# pull requests wait on the human to merge them, or no agent runs there, or a
# close already waits for it. A Delegating card has no Close, as a Working
# one has none, since hc says its agent is working. A Retrying card has
# Close, as a Stuck one has, since its agent's turn has ended on the error,
# or, for a hang, would never end, so that the close presses Esc to end it
# (end_agent, in close.sh).
# closing is 1 while such
# a close waits in herdr-core for the agent's turn to end (the agents
# table's closing), when the card list's Close reads Closing….
#   cards_sql <space>
cards_sql() {
  printf "shows as (
      select card, stand, running, parked, word,
        case when word in ('Delegating', 'Retrying') then said end as label,
        case when word is null then null when word = 'Stuck' then 'stuck'
          when word in ('Working', 'Waiting', 'Delegating', 'Retrying') then 'working' when word = 'Merge?' and ready = 1 then 'ready'
          else 'needs-human' end as mark,
        case word when 'Stuck' then 0 when 'Permission' then 1 when 'Approve?' then 1
          when 'Asking' then 1 when 'Merge?' then 2 when 'Waiting' then 3 when 'Delegating' then 3 when 'Retrying' then 3
          when 'Working' then 3 end as need,
        case when word = 'Waiting' then waits end as waits,
        coalesce(running and ((word in ('Stuck', 'Retrying') and coalesce(doing, '') <> 'unread')
          or seen in ('idle', 'done', 'none') or closing), 0) as close,
        closing
      from (
        select *,
          case when (doing is not null and doing not in ('blocked', 'asked', 'delegating', 'retrying', 'checking')) or status = 'failed' then 'Stuck'
            when doing = 'blocked' and prompt = 'permission' then 'Permission'
            when asked = 'approval' then 'Approve?'
            when doing = 'blocked' or asked = 'choice' then 'Asking'
            when asked = 'merge' then 'Merge?'
            when status in ('waiting', 'checking') then 'Waiting'
            when doing = 'delegating' and running then 'Delegating'
            when doing = 'retrying' and running then 'Retrying'
            when running then 'Working' end as word
        from (
          select latest.card as card, stand, status, coalesce(ready, 0) as ready,
            json_extract(agent, '\$.state') as doing, json_extract(agent, '\$.kind') as prompt,
            json_extract(agent, '\$.label') as said,
            case when status = 'needs-human' then %s end as asked,
            case when status = 'waiting' then %s when status = 'checking' then 'its checks' end as waits,
            coalesce(seen, 'closed') as seen, coalesce(closing, 0) <> 0 as closing,
            coalesce(parked, 0) <> 0 as parked,
            coalesce(parked, 0) = 0 and coalesce(seen, 'closed') <> 'closed' and stand is not null
              and (stand <> 'start' or seen in ('working', 'blocked', 'error')) as running
          from latest left join agents using (card))))" "$(ask_kind_sql step options)" "$(stack_waits_sql "$1" latest.card)"
}

# The space's cards that have hand-offs, newest first by their latest row:
# where each stands and how long it has stood there, or what its agent is
# doing when Herdr says it is stuck or has stopped, then what the card's
# agents have used in all, or that it is not recorded. With --json, the same
# as one line of JSON, with the agent beside where the card stands, and the
# card's total as tokens and cost, each null when nothing is recorded, and
# partial, true when a step of the card is not recorded; what the card list
# in Herdr shows of it, its stand, running, parked, word, mark and need, the
# label under its title, the pull requests a Waiting card waits on, waits, and
# whether its row has Close and a close waits for it, close and closing
# (cards_sql);
# whether its agent is out of date, outdated, true when an agent in its tab
# started before its phase's profile last changed (agents_table), which the
# plain list says after where the card stands, as `, out of date`;
# the label of its agent when it can't be read, unread, null for any other
# card, which the card list shows under the card's title;
# the card it is built on, below, the slice below a stacked slice and null
# for any other card (stack_below_sql, in stack.sh), which the card list
# draws its row under; and then counts: the nine steps in order, each with
# how many cards stand on it, a mark for each card and its text (counts_sql).
# With all 1, as `task log --all` lists the space: each card's line starts
# with the space's name, and with no card it prints nothing.
#   log_cards <space> <json: 1 or 0> <view> [<all: 1 or 0>]
log_cards() {
  local name=$1 json=$2 all=${4:-0} list
  list="$3, $(latest_sql), $AGENTS_SQL"
  if [ "$json" = 1 ]; then
    if [ ! -e "$STORE" ]; then
      printf '{"space":"%s","cards":[],"counts":%s}\n' "$(json_str "$name")" "$(counts_none)"
      return
    fi
    log_read "$name" "$list, $(counts_sql), $(cards_sql "$name")" "
      select json_object('space', $(sql_str "$name"),
        'cards', (select json_group_array(json(c)) from (
          select json_object('card', latest.card, 'at', at, 'state', state,
            'waiting', nullif(waiting, ''), 'waiting_below', nullif(waiting_below, ''),
            'for', $(sql_took since), 'seconds', since,
            'run', run, 'step', latest.step, 'status', status, 'next', next,
            'agent', json(agent), 'tokens', json(t.tokens), 'cost', json(t.cost),
            'partial', json(case when t.missing > 0 then 'true' else 'false' end),
            'stand', s.stand, 'running', json(case when s.running then 'true' else 'false' end),
            'parked', json(case when s.parked then 'true' else 'false' end),
            'word', s.word, 'mark', s.mark, 'need', s.need, 'label', s.label, 'waits', s.waits,
            'below', $(stack_below_sql "$name" latest.card),
            'close', json(case when s.close then 'true' else 'false' end),
            'closing', json(case when s.closing then 'true' else 'false' end),
            'outdated', json(case when coalesce(agents.outdated, 0) <> 0 then 'true' else 'false' end),
            'unread', case when json_extract(agent, '\$.state') = 'unread' then json_extract(agent, '\$.label') end) as c
          from latest left join agents using (card) join told t on t.part = 2 and t.card = latest.card
            join shows s on s.card = latest.card
          order by at desc, latest.id desc)),
        'counts', (select json_group_array(json(c)) from (
          select json_object('step', step, 'count', count, 'marks', json(marks),
            'text', case when step = 'start' then count || ' held' else '' || count end) as c
          from counted order by nth)));" ||
      die "could not read the hand-offs in $STORE. It may not be ocnus's store."
    return
  fi

  local sep=$'\x1f' found='' count=0 card state for total
  if [ -e "$STORE" ]; then
    found=$(log_read "$name" "$list" "
      select latest.card, coalesce(json_extract(agent, '\$.label'), state)
          || case when coalesce(agents.outdated, 0) <> 0 then ', out of date' else '' end,
        coalesce(json_extract(agent, '\$.for'), $(sql_took since)),
        coalesce(t.total_text, 'tokens not recorded')
      from latest left join agents using (card) join told t on t.part = 2 and t.card = latest.card
      order by at desc, latest.id desc;" -separator "$sep") ||
      die "could not read the hand-offs in $STORE. It may not be ocnus's store."
  fi
  local lead=''
  [ "$all" = 0 ] || lead="$name  "
  while IFS=$sep read -r card state for total; do
    [ -n "$card" ] || continue
    [ "$count" -gt 0 ] || say "Cards in '$name' with hand-offs, newest first"
    count=$((count + 1))
    printf '%s%-10s %-28s for %s, %s\n' "$lead" "$card" "$state" "$for" "$total"
  done <<< "$found"
  [ "$count" -gt 0 ] || [ "$all" = 1 ] || say "No hand-offs recorded in '$name'."
}

# The space's cards that have hand-offs, as `task log <space>` lists them,
# with --json or without, with what Herdr says each card's agent is doing
# beside them (agents_table). With all 1, as `task log --all` lists the
# space (log_cards).
#   log_space <space> <json: 1 or 0> <all: 1 or 0>
log_space() {
  local name=$1 view=''
  [ ! -e "$STORE" ] || view=$(log_view "$name" '')
  agents_table "$view" "$name" "$(cd -P "$SPACES/$name" && pwd)"
  log_cards "$name" "$2" "$view" "$3"
}

# `task log --all`: every space's cards that have hand-offs at once, each
# space in a subshell of its own (each_space), in the order `space ls` lists
# the spaces. The plain list leaves out a space with none, and says so in one
# line when no space has any. With --json, one line, {"spaces":[…]}: each
# space's part is what `task log <space> --json` prints, with "space" put
# first in each card, or {"space","error"} for a space that could not be
# read. It exits 0 once it has been through every space.
#   log_all <json: 1 or 0>
log_all() {
  local json=$1
  have_sqlite || die "$SQLITE is not installed, so no hand-offs have been recorded on this machine."
  [ "$json" = 0 ] || command -v jq >/dev/null 2>&1 ||
    die "jq is not installed, so the spaces' lists cannot be put together. Install it."
  if [ -z "$(space_names)" ]; then
    if [ "$json" = 1 ]; then printf '{"spaces":[]}\n'; else say "$NO_SPACES"; fi
    return 0
  fi
  each_space log_space "$json" 1
  if [ "$json" = 1 ]; then
    each_json '.cards |= map({space: $space} + .)'
    return 0
  fi
  each_plain 'Could not read the hand-offs in'
  [ "$EACH_LISTED" -gt 0 ] || each_none 'No hand-offs recorded'
}

# List a card's hand-offs, oldest first, with how long each step took and
# what its agents used: a tokens line under each row, then what the step the
# card is in has used so far, and the card in all, which says when it is not
# the whole card's, then what its agent is doing, and, when its agent is out
# of date, a line naming its profile and `ocnus task restart` (agents_table).
# Each message `task tell` sent the card's agent shows at its time among the
# rows, with its text. A card with nothing recorded says so once. With no
# card, list the space's cards instead. With --json, the same view as one
# line of JSON: each of steps has tokens and cost, each null when not
# recorded; current is the step the card is in and what it has used since
# the latest row, null once the card has merged; spent is the rows' figures
# and current's added, null when none is recorded, with partial true when a
# row or current is not recorded; sessions lists its agents' Claude Code
# sessions; and messages lists the messages sent its agent.
#
# With --all in the space's place, it lists every space's cards at once
# (log_all), and takes no card.
task_log() {
  local json=0 all=0 a
  local args=()
  for a in "$@"; do
    case $a in
      --json) json=1 ;;
      --all) all=1 ;;
      -*) die "$LOG_USAGE" ;;
      *) args+=("$a") ;;
    esac
  done
  set -- ${args[@]+"${args[@]}"}
  if [ "$all" = 1 ]; then
    [ "$#" = 0 ] || die "$LOG_USAGE"
    log_all "$json"
    return
  fi
  local name=${1:-} card=${2:-}
  [ -n "$name" ] || die "$LOG_USAGE"
  space_named "$name" || die "there is no ocnus space called '$name'. See: ocnus space ls"
  [ "$#" -le 2 ] || die "$LOG_USAGE"
  [ -z "$card" ] || card=$(handoff_card "$name" "$card" log) || exit 1
  have_sqlite || die "$SQLITE is not installed, so no hand-offs have been recorded on this machine."

  if [ -z "$card" ]; then
    log_space "$name" "$json" 0
    return
  fi
  local view='' found=''
  [ ! -e "$STORE" ] || view=$(log_view "$name" "$card")
  # What each card's agent is doing, from Herdr, as the table agents.
  agents_table "$view" "$name" "$(cd -P "$SPACES/$name" && pwd)"

  if [ "$json" = 1 ]; then
    if [ ! -e "$STORE" ]; then
      printf '{"space":"%s","card":"%s","state":null,"waiting":null,"waiting_below":null,"run":null,"agent":null,"stand":null,"word":null,"mark":null,"terminal":null,"steps":[],"current":null,"spent":null,"sessions":[],"messages":[],"trace":null,"pulls":[]}\n' \
        "$(json_str "$name")" "$(json_str "$card")"
      return
    fi
    # The Claude Code sessions of the agents ocnus started on the card
    # (sessions.sh), oldest first: the ones that have a session ID, each with
    # its phase and when it started. A store made before sessions were
    # recorded has no table for them, and the log never makes one, since it
    # reads a store it cannot write too: the card has none then. The table is
    # named with its schema, main, since the cost file log_read attaches has a
    # sessions table of its own.
    local sessions='json_array()'
    ! store_has_sessions || sessions="(select json_group_array(json(entry)) from (
        select json_object('session', session, 'phase', phase, 'at', at) as entry
        from main.sessions where space = $(sql_str "$name") and card = $(sql_str "$card") and session is not null
        order by id))"
    # The messages `task tell` recorded for the card (tell.sh), oldest first,
    # each with its time, its clock as a row has it, its text as it was sent,
    # and who sent it: null for the human, or ocnus's watch and which retry
    # it was (retry.sh). A store made before messages were recorded has no
    # table for them, and the log never makes one: the card has none then.
    # One made before the sender was kept has no column for it, and every
    # message in it is the human's.
    local messages='json_array()' sender=null
    ! messages_have_sender || sender=sender
    ! store_has_messages || messages="(select json_group_array(json(entry)) from (
        select json_object('at', at, 'clock', strftime('%H:%M', at, 'localtime'), 'text', text, 'sender', $sender) as entry
        from main.messages where space = $(sql_str "$name") and card = $(sql_str "$card")
        order by id))"
    # SQLite builds the JSON, so no value is escaped by hand. A store that
    # cannot be read is an error, not an empty history. Each hand-off's
    # entry, as steps gives it, is worked out once, as the table entries,
    # after what the agents used (cost_view), which it reads, and the Trace
    # gives the same entries (trace.sh). Where the card stands, and its word
    # and mark, are what the card list shows of it, from the same SQL as the
    # list's (latest_sql, cards_sql), but for the word of a card whose merge
    # is recorded, which is Merged, or Closed for the end of a card the human
    # closed before it was built (CLOSED_STEPS). Its
    # terminal is the one Herdr shows its agent in (card_seen, in agents.sh),
    # and none once it has merged.
    local out
    out=$(log_read "$name" "$view, $(latest_sql), $AGENTS_SQL, $(cards_sql "$name")" ",
      entries as (
        select shown.id as id, json_object('run', run, 'at', at, 'clock', strftime('%H:%M', at, 'localtime'),
          'step', shown.step, 'status', status, 'next', next, 'kind', kind, 'label', label,
          'took', took, 'short', shown.short, 'seconds', seconds, 'waiting', nullif(waiting, ''),
          'waiting_below', nullif(waiting_below, ''),
          'summary', summary, 'flags', flags, 'approved', approved, 'closed', closed, 'risk', risk,
          'findings', findings,
          'question', question, 'options', options,
          'answer', answer, 'reason', reason,
          'tokens', json(t.tokens), 'cost', json(t.cost)) as entry
        from shown join told t on t.part = 0 and t.id = shown.id),
      $(trace_sql)
      select json_object('space', $(sql_str "$name"), 'card', $(sql_str "$card"),
        'state', (select state from shown order by id desc limit 1),
        'waiting', (select nullif(waiting, '') from shown order by id desc limit 1),
        'waiting_below', (select nullif(waiting_below, '') from shown order by id desc limit 1),
        'run', (select max(run) from shown),
        'agent', json((select agent from agents limit 1)),
        'stand', (select stand from latest),
        'word', (select case when l.status = 'done' and l.next = 'merged'
            then case when l.step in ($CLOSED_STEPS_SQL) then 'Closed' else 'Merged' end else s.word end
          from latest l left join shows s using (card)),
        'mark', (select mark from shows),
        'terminal', (select a.terminal from latest l join agents a using (card) where l.stand is not null),
        'steps', (select json_group_array(json(entry)) from (select entry from entries order by id)),
        'current', json((select json_object('step', step, 'tokens', json(tokens), 'cost', json(cost))
          from told where part = 1)),
        'spent', json((select case when recorded then json_object('tokens', json(tokens), 'cost', json(cost),
            'partial', json(case when missing > 0 then 'true' else 'false' end)) end
          from told where part = 2)),
        'sessions', $sessions,
        'messages', $messages,
        'trace', json($(trace_json)),
        'pulls', json_array());") ||
      die "could not read the hand-offs in $STORE. It may not be ocnus's store."
    # The links of the run's pull requests are read with jq, as hc's answers
    # are (agents.sh): with no jq, there are none.
    if command -v jq >/dev/null 2>&1 && printf '%s\n' "$out" | jq -c --arg pull_re "$FORGE_PULL_RE" "$TRACE_PULLS" 2>/dev/null; then
      return 0
    fi
    printf '%s\n' "$out"
    return
  fi

  # The unit separator: no value can hold it, and unlike a tab it does not let
  # `read` run two empty fields together.
  local sep=$'\x1f' count=0 key
  local at step what took summary flags approved closed risk findings question options answer reason waiting
  # What the agents used: tokens is each row's line, sofar that of the step
  # the card is in, with the step, and inall the card's. sofar is empty once
  # the card has merged, and inall when nothing is recorded for the card.
  local tokens sofar inall so_far='' in_all='' row text said='' sent=0
  # The card's writes Linear refused that ocnus keeps (linear-kept.sh): the
  # SQL for their lines, how many lines were printed, and what is still to be
  # written, in words, with how many writes that is.
  local kept='' wrote=0 waits='' nwaits=0 fields='' line=''
  local w_card='' w_kind='' w_arg='' w_why='' w_due='' w_state='' w_said='' w_what=''
  if [ -e "$STORE" ]; then
    # The messages `task tell` recorded for the card (tell.sh) go among its
    # rows, each after the last hand-off recorded at or before its second,
    # or before the first hand-off when none was, as a row of its own whose
    # text is made one line: a line break or a tab in it is a space. A
    # message ocnus's watch sent says so, and which retry it was, as "sent
    # to the agent by ocnus's watch, retry 1 of 3" (retry.sh). A store made
    # before messages were recorded has no table for them, and the log never
    # makes one, since it reads a store it cannot write too: the card has
    # none then. One made before the sender was kept has no column for it.
    local by="''"
    ! messages_have_sender || by="coalesce(' by ' || m.sender, '')"
    ! store_has_messages || said="
        union all
        select 'message', coalesce((select max(id) from shown where shown.at <= m.at), 0), 1, m.id,
          m.at, 'message', 'sent to the agent' || $by, '', '', '', '', '', '', '', '', '', '', '', '', '', '', '',
          replace(replace(replace(m.text, char(13), ' '), char(10), ' '), char(9), ' ')
        from main.messages m where m.space = $(sql_str "$name") and m.card = $(sql_str "$card")"
    # Each write Linear refused that ocnus keeps for the card, for its watch
    # to make (linear-kept.sh), goes among its rows too, as rows of its own:
    # one at when it was kept, after the row it was kept for, or, when it
    # names none, after the last hand-off recorded at or before its second,
    # as a message goes, and once it has ended, made, dropped or failed, one
    # more at when it ended, placed the same way. A start's move is kept
    # before the start's row is recorded, which is then given to it
    # (kept_claim), so its row places it, not its time. Rows placed after
    # the same hand-off go in the order of their times. Each one's text is
    # its own columns, each after a space, since none but the last can hold
    # one, nor a control character, which sqlite3 prints as ^ and a letter:
    # its card, its kind and what it takes, why Linear last refused it, or -
    # for none, when it is next due, its state, and last what was last said
    # of it, made one line. A store with no table for them, which only a
    # write kept makes, has none, and the log never makes one
    # (kept_has_table).
    fields="w.card || ' ' || w.kind || ' ' || w.arg || ' ' || coalesce(nullif(w.why, ''), '-')
          || ' ' || w.due || ' ' || w.state || ' '
          || replace(replace(replace(coalesce(w.said, ''), char(13), ' '), char(10), ' '), char(9), ' ')"
    ! kept_has_table || kept="
        union all
        select 'kept', coalesce((select id from shown where shown.id = w.row),
            (select max(id) from shown where shown.at <= w.at), 0), 1, w.id,
          w.at, 'linear', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', $fields
        from main.linear_writes w where w.space = $(sql_str "$name") and w.card = $(sql_str "$card")
        union all
        select 'ended', coalesce((select max(id) from shown where shown.at <= w.ended), 0), 1, w.id,
          w.ended, 'linear', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', '', $fields
        from main.linear_writes w where w.space = $(sql_str "$name") and w.card = $(sql_str "$card")
          and w.state <> 'kept' and w.ended is not null"
    found=$(log_read "$name" "$view" ",
      lined(row, place, sub, id, at, step, what, took, summary, flags, approved, closed, risk, findings,
        question, options, answer, reason, waiting, tokens, sofar, inall, text) as (
        select 'handoff', shown.id, 0, shown.id,
          shown.at, shown.step, what, took, coalesce(summary, ''), coalesce(flags, ''),
          coalesce(approved, ''), coalesce(closed, ''), coalesce(risk, ''), coalesce(findings, ''),
          coalesce(question, ''), coalesce(options, ''),
          coalesce(answer, ''), coalesce(reason, ''), waiting || waiting_below, t.line,
          coalesce((select 'so far in ' || step || ': ' || line from told where part = 1), ''),
          coalesce((select case when recorded then line || case when missing = 0 then ''
              else ', not the whole card: ' || missing || case when missing = 1 then ' step' else ' steps' end
                || ' not recorded' end end
            from told where part = 2), ''), ''
        from shown join told t on t.part = 0 and t.id = shown.id$said$kept)
      select row, at, step, what, took, summary, flags, approved, closed, risk, findings,
        question, options, answer, reason, waiting, tokens, sofar, inall, text
      from lined order by place, sub, at, id;" -separator "$sep") ||
      die "could not read the hand-offs in $STORE. It may not be ocnus's store."
  fi
  while IFS=$sep read -r row at step what took summary flags approved closed risk findings question options answer reason waiting tokens sofar inall text; do
    [ -n "$at" ] || continue
    [ "$count" -gt 0 ] || [ "$sent" -gt 0 ] || [ "$wrote" -gt 0 ] || say "$card in '$name'"
    # A message is no hand-off: it has no time, nothing used, and no part in
    # where the card stands.
    if [ "$row" = message ]; then
      sent=$((sent + 1))
      printf '%s  %-10s %s\n' "$at" message "$what"
      printf '    text: %s\n' "$(plain_note "$text")"
      continue
    fi
    # Nor is a kept write. At when it was kept, its line says what it is, why
    # Linear last refused it and when ocnus's watch makes it: when it is next
    # due, or was last due once it has ended. At when it ended, it says it
    # was written, or what was said as it was dropped or failed, which the
    # flags of the row it was kept for say too (kept_make, in
    # linear-kept.sh). One still kept is named again near the end, on the
    # line of what is still to be written. Like a message, it is no
    # hand-off, so the log's last hand-off row is still the card's latest
    # hand-off, which the brief skill reads for a merge.
    if [ "$row" = kept ] || [ "$row" = ended ]; then
      wrote=$((wrote + 1))
      read -r w_card w_kind w_arg w_why w_due w_state w_said <<< "$text"
      w_what=$(kept_what "$w_card" "$w_kind" "$w_arg")
      if [ "$row" = kept ]; then
        line="kept: $w_what, $(kept_reason "$w_why"); ocnus's watch makes it at $(kept_clock "${w_due:-0}")"
        if [ "$w_state" = kept ]; then
          waits=${waits:+$waits, }$w_what
          nwaits=$((nwaits + 1))
        fi
      elif [ "$w_state" = made ]; then
        line="written: $w_what"
      else
        case $w_said in "$w_state: "*) line=$w_said ;; *) line="$w_state: $w_what" ;; esac
      fi
      printf '%s  %-10s %s\n' "$at" linear "$(plain_note "$line")"
      continue
    fi
    so_far=$sofar in_all=$inall
    count=$((count + 1))
    if [ -n "$took" ]; then printf '%s  %-10s %-22s %s\n' "$at" "$step" "$what" "$took"
    else printf '%s  %-10s %s\n' "$at" "$step" "$what"
    fi
    # The setting's approval, so that it is not taken for the human's: of
    # the card, on breakdown's row, or of a send-back to the build step, on
    # the review step's.
    if [ "$approved" = setting ]; then
      if [ "$step" = review ]; then
        approved='by the setting (ocnus approval --rebuild off), not the human'
      else
        approved='by the setting (ocnus approval --breakdown off), not the human'
      fi
    fi
    for key in summary flags approved closed risk findings question options answer reason; do
      [ -z "${!key}" ] || printf '    %s: %s\n' "$key" "${!key}"
    done
    # With nothing recorded for the card, that is said once, below.
    [ -z "$inall" ] || printf '    tokens: %s\n' "$tokens"
    [ -z "$waiting" ] || printf '    %s\n' "$waiting"
  done <<< "$found"
  [ "$count" -gt 0 ] || say "No hand-offs recorded for $card in '$name'."
  if [ "$count" -gt 0 ]; then
    if [ -z "$in_all" ]; then
      printf '    tokens: not recorded for this card\n'
    else
      [ -z "$so_far" ] || printf '    %s\n' "$so_far"
      printf '    in all: %s\n' "$in_all"
    fi
  fi
  # Then, while a write of the card is still kept, what is still to be
  # written, and when ocnus's watch makes the next: when it is due, or the
  # rate limit's reset when that comes later (kept_due, in linear-kept.sh).
  # It comes before what the card's agent is doing, so that the log still
  # ends with that, which the brief skill and the docs read as its last
  # line.
  if [ "$nwaits" -gt 0 ]; then
    line="waiting for Linear: $waits"
    if w_due=$(kept_due "$name" "$card"); then
      if [ "$nwaits" = 1 ]; then line="$line; ocnus's watch makes it at $(kept_clock "$w_due")"
      else line="$line; ocnus's watch makes the next at $(kept_clock "$w_due")"
      fi
    fi
    printf '    %s\n' "$(plain_note "$line")"
  fi
  # Last, what the card's agent is doing, when Herdr says it is stuck or has
  # stopped, or what can see its pull requests, as the list says it
  # (agents_table). An agent is only ever worked out with jq to hand.
  if [ "$count" -gt 0 ] && [ -n "$AGENT_NOW" ]; then
    printf '    now: %s\n' "$AGENT_NOW"
  fi
  # And whether its agent started on its phase's profile as it was before it
  # last changed, with the command that starts it afresh on the profile now.
  if [ "$count" -gt 0 ] && [ -n "$AGENT_OUTDATED" ]; then
    printf '    out of date: its agent started before the %s profile last changed. For a fresh session on it, run: ocnus task restart %s %s\n' \
      "$AGENT_OUTDATED" "$name" "$card"
  fi
}
