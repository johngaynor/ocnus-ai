# Writes Linear refused, kept on this machine and made once Linear can be
# asked. Sourced by cli/ocnus.
#
# ocnus moves a card's status at a hand-off, at `task start` and when its
# watch records a merge (linear-move.sh), and writes the card's attachment
# and its Machine label, which say which machine holds it, at a hand-off,
# at `task start`, at `task pickup` and in its watch (linear-holder.sh,
# linear-machine.sh), and goes on whatever Linear says, since the work
# those record is done by then. When Linear refuses such a write for its
# rate limit, or for an error that may pass, as when it is out of reach,
# answers at HTTP status 5xx or answers nothing (linear_refused, in
# linear.sh), the write is kept in the store's linear_writes table, not
# only noted (kept_try), and ocnus's watch makes it once Linear can be
# asked (kept_pass): at the limit's reset, or after growing waits after
# another error. One refused for good, such as for a card Linear does not
# have, is noted as before and never kept. `linear move`, which a person or
# an agent runs, is never kept: it fails in front of whoever ran it.
# Before a write is kept for an error that may pass, other than the rate
# limit, the command tries it again twice, a few seconds apart
# (KEPT_QUICK), since such an error, as one answer at HTTP status 503 or a
# time-out, often passes within seconds, and the write is made then.
#
# A write is one of four kinds, each a step that reads the card in Linear
# before it writes, so that running it twice is safe, and it is made by
# running that step again (kept_run): a move, of the card's status, which
# only ever moves a card forward; a hold, of the card's attachment and then
# its Machine label (holder_sync), as at a hand-off, or as a row that begins
# a run of the card, new; subs, the holds of the card's open sub-issues at
# its approval (holder_approve); and a label, this machine's Machine label
# on the card or every one off it (holder_label). Keeping a hold or a label
# replaces an earlier one of the same kind kept for the same card, since
# each works the whole state out again, so that only the latest is made, and
# any write that leaves the card's Machine label as it should be replaces a
# label kept for it before (kept_label_done).
# Before a move or a label is made, one question reads the card's history
# (kept_overtaken): a change of its status since a move was kept, as when
# the human moved the card, or of its Machine label since a label was kept,
# overtakes it, and it is dropped, which the flags of the row it was kept
# for say. A hold or subs is dropped the same way when its step leaves the
# card as it is, as when another machine has taken the card's hold since,
# or each open sub-issue has an attachment. A change of what a move or a
# label reads that a kept write of the same card made before it is ocnus's
# own, and overtakes nothing: a move's before a move, and a label's or a
# hold's before a label (kept_since). The writes are made in the order they
# were kept, and the watch runs on while
# one is kept (kept_left), sleeping only until the next is due when that
# comes sooner than its minute (kept_next). The table outlives the command
# that kept a write and a restart of the watch, which the launchd agent's
# wake brings back. `task log` shows each kept write of a card among its
# rows, and what is still to be written on a line after what the card has
# used in all, before any line on what its agent is doing (task_log, in
# handoff.sh), and `ocnus status` how many wait on the machine (kept_count,
# kept_due, in cmd_status): both only read the table, and only when it is
# there, since a worktree's copy runs them with the store open read-only.

# How long after a refusal that may pass, other than the rate limit, a move
# is first due again, in seconds: a minute.
KEPT_FIRST_WAIT=60
# How long after each later try that Linear refused so a move is due again,
# in seconds: 5, 15 and then 60 minutes, and every hour after that.
KEPT_WAITS=(300 900 3600)
# How long kept_try waits before each quick retry of a write Linear refused
# for an error that may pass, other than the rate limit, before it keeps it,
# in seconds: about 1, then about 3, each with up to a second of jitter, so
# that commands refused together do not ask again together (kept_pause).
KEPT_QUICK=(1 3)
# The card a line of what a move said is about, when it starts with one, as
# "ABC-122 moved to Done in Linear (it was In Review)" does.
KEPT_CARD_RE='^([A-Z][A-Z0-9]*-[0-9]+) '
# What kept_try says of a write it kept, in place of "<card> was not moved in
# Linear", or of the note that says why a hold or a label was not written:
# the card's ID, the kind of write and what it takes, then why and when
# ocnus's watch makes it, as "ABC-122's move (merged) is kept: Linear's rate
# limit was reached; ocnus's watch makes it at 14:05". A line said of a card
# that moved, stayed or was not moved never matches.
KEPT_RE="^([A-Z][A-Z0-9]*-[0-9]+)'s ([a-z]+) \\(([a-z-]+)\\) is kept: (.*)$"
# A note that a hold, subs or a label was not written (holder_note, in
# linear-holder.sh), for a refusal Linear may give for a reason that may
# pass, as linear_post and linear_ask say it: the reason is the last group.
# The note of a write kept says this, in place of that note. A refusal for
# good that is said the same way, as Linear's own error is, matches too, but
# is kept only along with one that may pass.
KEPT_REFUSED_RE="^  note      .*: ((could not reach Linear|Linear's answer was empty|Linear answered with an error|Linear answered with HTTP status|something between this machine and Linear|Linear's rate limit was reached).*)$"
# A note, as holder_note in linear-holder.sh says it: what it says is the
# group.
KEPT_NOTE_RE='^  note      (.*)$'
# The question for a card's history, newest first, which kept_overtaken asks
# before it makes a kept move or label: when each change was made, the
# status it took the card to, if it changed its status, and the IDs of the
# labels it added to the card and took off it; and the IDs of the labels of
# the Machine group, of every team and the workspace, which tell those
# labels from others. The labels are asked for by ID, which costs Linear a
# tenth of what each label with its group would, 50 times over.
KEPT_HISTORY_QUERY='query($team: String!, $number: Float!, $group: String!) {
  issues(first: 1, filter: {team: {key: {eq: $team}}, number: {eq: $number}}) {
    nodes { identifier history(first: 50) { nodes { createdAt toStateId addedLabelIds removedLabelIds } } }
  }
  machineLabels: issueLabels(first: 20, filter: {parent: {name: {eq: $group}}}) { nodes { id } }
}'

# Make the linear_writes table on its first use, which only a write kept
# makes, in a store that has the hand-offs' table too (store_ready). Reading
# never makes it. A row is one write Linear refused: when it was kept, in
# UTC, as store_handoff times a hand-off; the space and the card; row, the id
# of the hand-off row it was kept for, whose flags say what became of it, or
# none; its kind, move, and what it takes, arg, where the card moves to; why
# Linear last refused it, limit or passing; how many times it has been
# tried, the first among them; when it is next due, in seconds since the
# epoch; its state, kept, made, dropped or failed; when it ended, in UTC;
# and what was last said of it.
kept_ready() {
  store_ready &&
    store "$STORE" "create table if not exists linear_writes (
      id integer primary key, at text not null, space text not null, card text not null,
      row integer, kind text not null, arg text not null, why text,
      tries integer not null default 1, due integer not null,
      state text not null default 'kept', ended text, said text);"
}

# Whether the store has the linear_writes table, which only a write kept
# makes.
kept_has_table() {
  have_sqlite && [ -e "$STORE" ] &&
    [ "$(store "$STORE" "select count(*) from sqlite_master where type = 'table' and name = 'linear_writes';" 2>/dev/null)" = 1 ]
}

# The words for a write, as ocnus names it in the line on a row's flags that
# says it is kept (kept_try), in `task log`'s lines for it and in the line
# there that names what is still to be written (task_log, in handoff.sh): the
# card's ID, the kind of write and what it takes, as "ABC-122's move
# (merged)" for a move, "ABC-122's hold (sync)" for a hold, and any kind the
# same way.
#   kept_what <card ID> <kind> <what it takes>
kept_what() { printf "%s's %s (%s)" "$1" "$2" "$3"; }

# Why Linear last refused a kept write, in words, from its why in the table:
# limit, for its rate limit, or passing, for an error that may pass, which
# the row's flags name in full.
#   kept_reason <limit|passing>
kept_reason() {
  case $1 in
    limit) printf '%s' "Linear's rate limit was reached" ;;
    *) printf '%s' 'Linear could not be asked' ;;
  esac
}

# How many writes are kept on this machine, waiting for Linear, in every
# space, for `ocnus status`: 0 with none, and with no linear_writes table,
# which reading never makes (kept_has_table), or a store that cannot be read.
kept_count() {
  local n=0
  if kept_has_table; then
    n=$(store "$STORE" "select count(*) from linear_writes where state = 'kept';" 2>/dev/null) || n=0
  fi
  case $n in '' | *[!0123456789]*) n=0 ;; esac
  printf '%s\n' "$n"
}

# The time the next kept write falls due, in seconds since the epoch, or the
# rate limit's reset when that comes later, since nothing is asked until
# then: of the card given, in the space given, or of every kept write on this
# machine. A time that has passed is printed too. It fails when none is
# kept. It reads the store alone.
#   kept_due [<space> <card ID, in upper case>]
kept_due() {
  local next reset which=''
  kept_has_table || return 1
  [ "$#" -lt 2 ] || which=" and space = $(sql_str "$1") and card = $(sql_str "$2")"
  next=$(store "$STORE" "select min(due) from linear_writes where state = 'kept'$which;" 2>/dev/null) || return 1
  case $next in '' | *[!0123456789]*) return 1 ;; esac
  reset=$(linear_limited_until)
  [ -z "$reset" ] || [ "$next" -ge "$reset" ] || next=$reset
  printf '%s\n' "$next"
}

# A time, in seconds since the epoch, as ocnus says it: HH:MM in the
# machine's own zone, rounded up to the minute, as linear_limit_said says
# the limit's reset (linear-limit.sh).
#   kept_clock <time>
kept_clock() {
  local shown
  shown=$(jq -nr --argjson t "$1" '(($t + 59) / 60 | floor) * 60 | localtime | strftime("%H:%M")' 2>/dev/null) || shown=''
  printf '%s' "${shown:-a time ocnus could not work out}"
}

# Make a write of the kind given, saying on stdout what the command that
# makes it says, its notes too: for a move, linear_move_note, given the
# space, so that the merge of a sliced card's last open slice is recorded
# there (linear_move); for a hold, holder_sync, with --new for a hold that
# takes new, as a row that begins a run of the card does (record_start, in
# handoff.sh); for subs, holder_approve; and for a label, holder_label, on
# or off. It returns 1 when a card was not moved or a write was not made,
# and 2 when a hold's or subs' step left the card as it is on purpose
# (HOLDER_SYNCED, HOLDER_APPROVED), which drops a kept one (kept_make).
#   kept_run <space> <card ID, in upper case> <move|hold|subs|label> <what it takes>
kept_run() {
  case $3 in
    move) linear_move_note "$2" "$4" "$1" ;;
    hold)
      if [ "$4" = new ]; then holder_sync "$1" "$2" --new 2>&1; else holder_sync "$1" "$2" 2>&1; fi
      kept_outcome "$HOLDER_SYNCED" ;;
    subs)
      holder_approve "$2" 2>&1
      kept_outcome "$HOLDER_APPROVED" ;;
    label)
      holder_label "$2" "$4" 2>&1
      [ "$HOLDER_LABELLED" = done ] ;;
    *) say "$2 was not moved in Linear: ocnus makes no write of the kind $3"; return 1 ;;
  esac
}

# What kept_run returns for a hold's or subs' step that ended as $1 says:
# 0 for wrote, 2 for left, and 1 for anything else.
#   kept_outcome <wrote|left|failed>
kept_outcome() {
  case $1 in
    wrote) return 0 ;;
    left) return 2 ;;
    *) return 1 ;;
  esac
}

# Whether a newer change in Linear has overtaken a kept write of the card: a
# change after the time given, in seconds since the epoch, in the newest 50
# changes of its history, which hold every change since unless the card has
# changed 50 times since. For a move, a change of its status counts, and for
# a label, a label of the Machine group added or taken off (MACHINE_GROUP,
# in linear-machine.sh), of the first 20 that group has. It prints overtaken or not, or stops, as die does,
# saying why, when Linear cannot be asked, has no such card, or answers with
# what ocnus cannot read. A change made in the second of the time given
# counts as made before it.
#   kept_overtaken <card ID, in upper case> <time> [move|label]
kept_overtaken() {
  local card=$1 since=$2 kind=${3:-move} key vars data found
  linear_tools
  key=$(linear_saved_key) || exit 1
  vars=$(jq -cn --arg team "${card%-*}" --arg number "${card##*-}" --arg group "$MACHINE_GROUP" \
    '{team: $team, number: ($number | tonumber), group: $group}' 2>/dev/null) ||
    die "'$card' is not a card ID like ABC-122."
  data=$(linear_ask "$key" "$KEPT_HISTORY_QUERY" "$vars") || exit 1
  found=$(printf '%s' "$data" | jq -r --argjson since "$since" --arg kind "$kind" '
    if (.issues.nodes | type) != "array" then error("no list of cards")
    elif $kind == "label" and (.machineLabels.nodes | type) != "array" then error("no list of labels")
    elif (.issues.nodes | length) == 0 then "none"
    else [.machineLabels.nodes[]? | .id?] as $machine
      | [.issues.nodes[0].history.nodes[]
        | select(if $kind == "label"
            then [(.addedLabelIds // [])[], (.removedLabelIds // [])[]] as $ids | ($ids - ($ids - $machine)) | length > 0
            else .toStateId != null end)
        | .createdAt | sub("\\.[0-9]+Z$"; "Z") | fromdateiso8601 | select(. > $since)]
      | if length > 0 then "overtaken" else "not" end
    end' 2>/dev/null) || found=''
  case $found in
    overtaken | not) printf '%s\n' "$found" ;;
    none) die "Linear has no card $card that the saved key can see." ;;
    *) die "Linear's answer was not one ocnus can read. Something between this machine and Linear may be answering for it." ;;
  esac
}

# Make a write (kept_run), or for a kept move or label made later, first ask
# the question for the card's history (kept_overtaken), with
# OCNUS_LINEAR_REFUSED naming a file of its own, so that a request Linear
# refused for a reason that may pass notes it there (linear_refused). A kept
# hold or subs asks no such question: its step's own reads decide. It says
# what kept_run said, then a last line: what came of it, done, not, when a
# card was not moved or a write not made, left, when a hold's or subs' step
# left the card as it is on purpose, or overtaken, and what the file noted,
# or nothing for a refusal for good. It is only ever run in a command
# substitution, so the EXIT trap that removes the file is its subshell's
# own, and runs however that ends.
#   kept_attempt <space> <card ID, in upper case> <kind> <what it takes> [<time it was kept, in seconds since the epoch>]
kept_attempt() {
  local end=done why='' found=''
  OCNUS_LINEAR_REFUSED=$(mktemp "${TMPDIR:-/tmp}/ocnus-refused.XXXXXX" 2>/dev/null) || OCNUS_LINEAR_REFUSED=''
  # shellcheck disable=SC2064
  [ -z "$OCNUS_LINEAR_REFUSED" ] || trap "rm -f $(sh_quote "$OCNUS_LINEAR_REFUSED")" EXIT
  if [ -n "${5:-}" ] && { [ "$3" = move ] || [ "$3" = label ]; } && ! found=$(kept_overtaken "$2" "$5" "$3" 2>&1); then
    if [ "$3" = move ]; then
      say "$2 was not moved in Linear: $(first_sentence "$found")"
    else
      holder_note "could not ask Linear for $2's history, so its $3 ($4) was not made: $(first_sentence "$found")." 2>&1
    fi
    end=not
  elif [ "$found" = overtaken ]; then
    end=overtaken
  else
    kept_run "$1" "$2" "$3" "$4" || case $? in 2) end=left ;; *) end=not ;; esac
  fi
  [ -z "$OCNUS_LINEAR_REFUSED" ] || { read -r why < "$OCNUS_LINEAR_REFUSED"; } 2>/dev/null || why=''
  printf '%s %s\n' "$end" "$why"
}

# Split what kept_attempt printed, $1, into what kept_run said, KEPT_SAID, what
# came of it, KEPT_END, and why Linear refused, KEPT_WHY.
#   kept_parse <what kept_attempt printed>
KEPT_SAID='' KEPT_END='' KEPT_WHY=''
kept_parse() {
  local last=${1##*$'\n'}
  KEPT_SAID=''
  case $1 in *$'\n'*) KEPT_SAID=${1%$'\n'*} ;; esac
  KEPT_END=${last%% *} KEPT_WHY=${last#"$KEPT_END"}
  KEPT_WHY=${KEPT_WHY# }
}

# Wait before a quick retry: the seconds given, with up to a second of jitter
# from $RANDOM, all times OCNUS_KEPT_WAIT, a whole number, 1 when it is not
# set or is not one. At 0 it waits nothing, as the tests have it, so that no
# case waits.
#   kept_pause <seconds>
kept_pause() {
  local scale=${OCNUS_KEPT_WAIT:-1} ms
  case $scale in '' | *[!0123456789]*) scale=1 ;; esac
  ms=$(( ($1 * 1000 + RANDOM % 1000) * 10#$scale ))
  [ "$ms" -gt 0 ] || return 0
  sleep "$((ms / 1000)).$(printf '%03d' $((ms % 1000)))" 2>/dev/null || true
}

# Make a write as a hand-off, `task start`, `task pickup` or ocnus's watch
# makes it, and keep it when Linear refused it for a reason that may pass
# (linear_refused). It says what kept_run said, one line for each card and
# each note, but for a write it kept: then, in place of each "<card> was not
# moved in Linear" line of a move, or each note of a hold, subs or a label
# that says why it was not written (KEPT_REFUSED_RE), it says one line that
# KEPT_RE matches, which says why and when ocnus's watch makes it, and wakes
# the watch (merges_wake). A write is kept when it was not made and Linear
# refused a request for a reason that may pass: its rate limit, at once,
# when it is due at the reset, or another, once two quick retries after the
# waits of KEPT_QUICK were refused too, when it is due KEPT_FIRST_WAIT on.
# A retry runs the whole write again, whose step reads the card before it
# writes, so a card a try before it moved is not moved twice. The retries
# stop at a refusal for good, or for the rate limit, but a write that one of
# its tries saw refused for a reason that may pass is kept, as it would have
# been with no retry, by the latest such reason, so that a retry never loses
# a write. It says one line for each card and for each hold, subs or label
# a note says was not written, from the tries together: the first line that
# says where the card is, as "ABC-122 moved to Done in Linear" does, or else
# the latest that says it was not moved, or the latest such note, so that a
# card a later try did not reach, as when its read of the card failed first,
# is still named, and a line that says where a card is is never followed by
# one that says it was not moved, nor by "ABC-122 is in Done already". A note
# a move's step says after a card's line, as that the card's Machine label
# was left on, is said from the latest try that reached that card, whose
# step ran again. Once a try makes the write, or its step leaves the card as
# it is on purpose, no line an earlier try said that it was not made is
# said, and every line that try said is. One refused for good alone, or that
# cannot be kept, as with no store, is said as kept_run said it, and so is a
# hold or subs whose step left the card as it is on purpose. A hold or a
# label kept, or made, replaces any of the same
# kind kept for the same card before it, which is never made, and a hold,
# subs or a label made replaces a label kept for each card whose Machine
# label it left as it should be (kept_label_done), and a hold tried while
# one that takes new is kept takes new too, since it is of the same run.
# The row is
# the id of the hand-off row it is kept for, whose flags the caller adds the
# line to (kept_notes), or empty at `task start`, which records its row
# after the move and gives it to the card's kept writes then (kept_claim).
# It returns 1 when a write was not made and is not kept.
#   kept_try <space> <card ID, in upper case> <row id, or empty> <move|hold|subs|label> <what it takes>
kept_try() {
  local space=$1 card=$2 row=$3 kind=$4 arg=$5 why='' due said='' line rowsql=NULL replace='' same='' try=0
  local key='' fin=1 own='' cur='' i=0 n=0
  # What the tries said, in the order first said, an entry for each card, for
  # each hold, subs or label a note says was not written, and for each other
  # line: its key, the card, the note up to its reason, or nothing; the line,
  # or nothing once a later try took it back; 1 once it says where the card
  # is, or 0 while it says the card was not moved or the write not made; the
  # try that said it; and the card whose line a move's note came after.
  local -a keys=() lines=() ends=() tries=() owners=()
  case $kind in
    hold | label)
      same="where space = $(sql_str "$space") and card = $(sql_str "$card") and kind = $(sql_str "$kind") and state = 'kept'"
      replace="update linear_writes set state = 'replaced', ended = $(sql_str "$(date -u +%Y-%m-%dT%H:%M:%SZ)") $same"
      [ "$kind $arg" != 'hold sync' ] || ! kept_has_table ||
        [ "$(store "$STORE" "select count(*) from linear_writes $same and arg = 'new';" 2>/dev/null)" = 0 ] ||
        arg=new ;;
  esac
  while :; do
    kept_parse "$(kept_attempt "$space" "$card" "$kind" "$arg")"
    [ -z "$KEPT_WHY" ] || why=$KEPT_WHY
    cur=''
    while IFS= read -r line; do
      [ -n "$line" ] || continue
      key='' fin=1 own=''
      if [[ $line =~ $NOT_MOVED_RE ]]; then
        key=${BASH_REMATCH[1]} fin=0
      elif [ "$kind" != move ] && [[ $line =~ $KEPT_REFUSED_RE ]]; then
        key=${line%"${BASH_REMATCH[1]}"} fin=0
      elif [[ $line =~ $KEPT_CARD_RE ]]; then
        key=${BASH_REMATCH[1]}
      elif [ "$kind" = move ] && [[ $line =~ $KEPT_NOTE_RE ]]; then
        own=$cur
      fi
      # A move's try that reaches a card runs that card's step again, so the
      # notes an earlier try said after the card give way to this try's.
      if [ "$kind" = move ] && [ -n "$key" ] && [ "$key" != "$cur" ]; then
        cur=$key i=0
        while [ "$i" -lt "${#lines[@]}" ]; do
          if [ "${owners[i]}" = "$cur" ] && [ "${tries[i]}" -lt "$try" ]; then lines[i]=''; fi
          i=$((i + 1))
        done
      fi
      i=0 n=${#lines[@]}
      while [ "$i" -lt "$n" ]; do
        if [ -n "$key" ]; then
          if [ "${keys[i]}" = "$key" ]; then break; fi
        elif [ -z "${keys[i]}" ] && [ "${owners[i]}" = "$own" ] && [ "${lines[i]}" = "$line" ]; then
          break
        fi
        i=$((i + 1))
      done
      if [ "$i" = "$n" ]; then
        keys[n]=$key lines[n]=$line ends[n]=$fin tries[n]=$try owners[n]=$own
      elif [ "${ends[i]}" = 0 ]; then
        lines[i]=$line ends[i]=$fin tries[i]=$try
      fi
    done <<< "$KEPT_SAID"
    if [ "$KEPT_END" = done ] || [ "$KEPT_END" = left ] || [ "$KEPT_WHY" != passing ] || [ "$try" -ge "${#KEPT_QUICK[@]}" ]; then break; fi
    kept_pause "${KEPT_QUICK[try]}"
    try=$((try + 1))
  done
  # Once the write is made, or its step left the card as it is, no line an
  # earlier try said that it was not made is said, and every line the last
  # try said is.
  KEPT_SAID='' i=0
  while [ "$i" -lt "${#lines[@]}" ]; do
    if [ -n "${lines[i]}" ] && { [ "${ends[i]}" = 1 ] || [ "${tries[i]}" = "$try" ] ||
        { [ "$KEPT_END" != done ] && [ "$KEPT_END" != left ]; }; }; then
      KEPT_SAID=${KEPT_SAID:+$KEPT_SAID$'\n'}${lines[i]}
    fi
    i=$((i + 1))
  done
  if [ "$KEPT_END" = done ] || [ "$KEPT_END" = left ] || [ -z "$why" ]; then
    [ -z "$KEPT_SAID" ] || printf '%s\n' "$KEPT_SAID"
    # A hold or a label made replaces any of its kind kept before it.
    [ "$KEPT_END" != done ] || [ -z "$replace" ] || ! kept_has_table || store "$STORE" "$replace;" >/dev/null 2>&1 || true
    [ "$KEPT_END" != done ] && [ "$KEPT_END" != left ] || return 0
    return 1
  fi
  due=$(( $(date +%s) + KEPT_FIRST_WAIT ))
  case $why in
    'limit '*)
      said="Linear's rate limit was reached"
      case ${why#limit } in '' | *[!0123456789]*) ;; *) due=${why#limit } ;; esac ;;
    *) said=$(kept_why "$card" "$kind" "$KEPT_SAID") ;;
  esac
  [ -n "$said" ] || said='Linear could not be asked'
  case $row in '' | *[!0123456789]*) ;; *) rowsql=$row ;; esac
  [ -z "$replace" ] || replace="$replace and id < last_insert_rowid();"
  if ! { have_sqlite && kept_ready &&
      store "$STORE" "insert into linear_writes (at, space, card, row, kind, arg, why, tries, due, state, said)
        values ($(sql_str "$(date -u +%Y-%m-%dT%H:%M:%SZ)"), $(sql_str "$space"), $(sql_str "$card"), $rowsql,
          $(sql_str "$kind"), $(sql_str "$arg"), $(sql_str "${why%% *}"), 1, $due, 'kept', $(sql_str "$said")); $replace"; }; then
    [ -z "$KEPT_SAID" ] || printf '%s\n' "$KEPT_SAID"
    return 1
  fi
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    if [ "$kind" = move ]; then
      [[ $line =~ $NOT_MOVED_RE ]] || say "$line"
    else
      [[ $line =~ $KEPT_REFUSED_RE ]] || say "$line"
    fi
  done <<< "$KEPT_SAID"
  say "$(kept_what "$card" "$kind" "$arg") is kept: $said; ocnus's watch makes it at $(kept_clock "$due")"
  merges_wake
}

# Why Linear refused a write of the card $1 of the kind $2, for a reason
# that may pass other than its rate limit, from what the write said, $3:
# for a move, the first card that was not moved, and why, as NOT_MOVED_RE
# matches it, with the card named when it is not $1, as a parent can be;
# for a hold, subs or a label, the reason of the first note that says why
# it was not written, as KEPT_REFUSED_RE matches it. Nothing, when none
# says.
#   kept_why <card ID, in upper case> <kind> <what the write said>
kept_why() {
  local card=$1 kind=$2 line said=''
  while IFS= read -r line; do
    if [ "$kind" = move ]; then
      [[ $line =~ $NOT_MOVED_RE ]] || continue
      said=${BASH_REMATCH[3]:-Linear could not be asked}
      [ "${BASH_REMATCH[1]}" = "$card" ] || said="${BASH_REMATCH[1]} was not moved: $said"
    else
      [[ $line =~ $KEPT_REFUSED_RE ]] || continue
      said=${BASH_REMATCH[1]%.}
    fi
    break
  done <<< "$3"
  printf '%s' "$said"
}

# The lines of what a move said, $1, that a row's flags keep, each made one
# plain line, joined by "; ": each that says a write is kept, as KEPT_RE
# matches it, and unless $2 is kept, each that says a card was not moved, as
# NOT_MOVED_RE matches it.
#   kept_notes <what the move said> [kept]
kept_notes() {
  local line notes=''
  while IFS= read -r line; do
    [[ $line =~ $KEPT_RE ]] || { [ "${2:-}" != kept ] && [[ $line =~ $NOT_MOVED_RE ]]; } || continue
    notes=${notes:+$notes; }$(plain_note "$line")
  done <<< "$1"
  printf '%s' "$notes"
}

# Make a write as kept_try does, saying on stderr what it said, and add each
# line of it that says a write is kept to the flags of the row given, as a
# hold at a hand-off and in ocnus's watch, and a label at `task pickup` and
# `task handover`, are made. With no row, as at a pickup before its rows are
# recorded, the caller gives the row later (kept_claim). It never fails.
#   kept_write <space> <card ID, in upper case> <row id, or empty> <hold|label> <what it takes>
kept_write() {
  local said
  said=$(kept_try "$@") || true
  [ -z "$said" ] || printf '%s\n' "$said" >&2
  handoff_keep "$3" "$(kept_notes "$said" kept)" 'which writes were kept'
}

# The id of the card $2's latest row in the space $1 but a handover row,
# which is the row holder_sync writes the card's attachment at, or nothing.
#   kept_last_row <space> <card ID, in upper case>
kept_last_row() {
  have_sqlite && [ -f "$STORE" ] || return 0
  store "$STORE" "select coalesce(max(id), '') from handoffs where space = $(sql_str "$1") and card = $(sql_str "$2")
    and step <> 'handover';" 2>/dev/null || true
}

# Give the row id $3 to the kept writes of the card $2 in the space $1 that
# name no row, as `task start` does once it has recorded its start row, which
# it records after its move (record_start). Nothing, with none.
#   kept_claim <space> <card ID, in upper case> <row id>
kept_claim() {
  case $3 in '' | *[!0123456789]*) return 0 ;; esac
  kept_has_table || return 0
  store "$STORE" "update linear_writes set row = $3
    where space = $(sql_str "$1") and card = $(sql_str "$2") and row is null and state = 'kept';" || true
}

# Whether a write is kept, for ocnus's watch to run on, and for merges_wake to
# start it. It reads the store alone.
kept_left() {
  kept_has_table || return 1
  case $(store "$STORE" "select count(*) from linear_writes where state = 'kept';" 2>/dev/null) in
    '' | 0 | *[!0123456789]*) return 1 ;;
  esac
}

# Whether a hold of the card $2 in the space $1 is kept, for ocnus's watch to
# make once it is due (kept_pass), as holder_watch asks before it writes the
# card's attachment, so that each pass does not keep it again.
#   kept_hold_waits <space> <card ID, in upper case>
kept_hold_waits() {
  kept_has_table || return 1
  case $(store "$STORE" "select count(*) from linear_writes where space = $(sql_str "$1") and card = $(sql_str "$2")
      and kind = 'hold' and state = 'kept';" 2>/dev/null) in
    '' | 0 | *[!0123456789]*) return 1 ;;
  esac
}

# The time the next kept write falls due, in seconds since the epoch, for the
# watch to sleep no longer than till then, or the rate limit's reset when that
# comes later, since nothing is asked until then (kept_due). It fails when
# none waits: none is kept, or the next is due already, which the pass has
# tried, and the next pass, a minute on, tries again.
kept_next() {
  local next
  next=$(kept_due) || return 1
  [ "$next" -gt "$(date +%s)" ] || return 1
  printf '%s\n' "$next"
}

# Record what became of the kept write $1: its state $2, made, dropped or
# failed, ended now, and what was said of it, $3, or say that it could not,
# naming the write as $4 does.
#   kept_end <id> <made|dropped|failed> <what was said> <the write, in words>
kept_end() {
  store "$STORE" "update linear_writes set state = $(sql_str "$2"),
    ended = $(sql_str "$(date -u +%Y-%m-%dT%H:%M:%SZ)"), said = coalesce($(sql_str "$3"), said) where id = $1;" ||
    say "  note      what became of $4 could not be recorded in $STORE, so ocnus's watch may try it again"
}

# Make one kept write that is due, as kept_pass does: for a move or a label,
# the question for the card's history, then the write again (kept_attempt),
# and record what came of it. A newer change overtook it, or a hold's or
# subs' step left the card as it is: it is dropped, and the flags of the row
# it was kept for name it so. Made: it is marked made. Refused again for a
# reason that may pass: it is due again after the next of KEPT_WAITS, and
# for the rate limit at its reset, when it fails, so that the pass stops.
# Not made for any other reason: it failed for good, it is marked failed,
# never tried again, and the flags of its row name why.
#   kept_make <id> <space> <card> <row> <kind> <what it takes> <tries so far> <the time a newer change counts from>
kept_make() {
  local id=$1 space=$2 card=$3 row=$4 kind=$5 arg=$6 tries=$7 since=$8 what due wait said
  what="$card's kept $kind ($arg)"
  kept_parse "$(KEPT_MAKING=$id kept_attempt "$space" "$card" "$kind" "$arg" "$since")"
  case $KEPT_END in
    overtaken | left)
      case $kind in
        move) said="dropped: $what, since its status changed in Linear after it was kept" ;;
        label) said="dropped: $what, since its $MACHINE_GROUP label changed in Linear after it was kept" ;;
        subs) said="dropped: $what, since another machine holds or released each of its open sub-issues in Linear now, so they were left as they are" ;;
        *) said="dropped: $what, since its hold in Linear changed after it was kept, so it was left as it is" ;;
      esac
      [ -z "$KEPT_SAID" ] || printf '%s\n' "$KEPT_SAID"
      kept_end "$id" dropped "$said" "$what"
      say "ocnus: $said"
      handoff_keep "$row" "$said" 'that a kept write was dropped'
      ;;
    done)
      [ -z "$KEPT_SAID" ] || printf '%s\n' "$KEPT_SAID"
      kept_end "$id" made '' "$what"
      say "ocnus: made $what"
      ;;
    *)
      if [ -z "$KEPT_WHY" ]; then
        said="failed: $what: $(kept_failed "$kind" "$KEPT_SAID")"
        [ "$said" != "failed: $what: " ] || said="failed: $what"
        kept_end "$id" failed "$said" "$what"
        say "ocnus: $said"
        handoff_keep "$row" "$said" 'why a kept write failed'
        return 0
      fi
      wait=$((tries - 1))
      [ "$wait" -lt "${#KEPT_WAITS[@]}" ] || wait=$((${#KEPT_WAITS[@]} - 1))
      due=$(( $(date +%s) + KEPT_WAITS[wait] ))
      case $KEPT_WHY in 'limit '*) due=${KEPT_WHY#limit } ;; esac
      case $due in '' | *[!0123456789]*) due=$(( $(date +%s) + KEPT_WAITS[wait] )) ;; esac
      if [ "$kind" = move ]; then said=$(kept_notes "$KEPT_SAID")
      else said=$(kept_why "$card" "$kind" "$KEPT_SAID")
      fi
      store "$STORE" "update linear_writes set tries = tries + 1, due = $due, why = $(sql_str "${KEPT_WHY%% *}"),
        said = coalesce($(sql_str "$said"), said) where id = $id;" ||
        say "  note      $what could not be put off in $STORE, so ocnus's watch tries it again at its next pass"
      say "ocnus: $what is kept still: ${said:-Linear could not be asked}; ocnus's watch tries it again at $(kept_clock "$due")"
      case $KEPT_WHY in 'limit '*) return 1 ;; esac
      ;;
  esac
}

# Mark each label kept for the card $1 replaced, never to be made, once a
# write has asked Linear and left the card's Machine label as it should be
# (holder_label, in linear-machine.sh), as a hold, subs or a label does,
# made at once or by ocnus's watch, and a pickup's label for a sub-issue it
# released: the label kept before it would undo the later write, and when
# that write found the label as it wanted it, Linear's history shows no
# change, so kept_overtaken could not drop it. While ocnus's watch makes a
# kept write, KEPT_MAKING names it, and only a label kept before it is
# replaced, since one kept after it is the later, and is made after it. It
# asks nothing of a store with no table for kept writes.
#   kept_label_done <card ID, in upper case>
kept_label_done() {
  kept_has_table || return 0
  store "$STORE" "update linear_writes set state = 'replaced', ended = $(sql_str "$(date -u +%Y-%m-%dT%H:%M:%SZ)")
    where card = $(sql_str "$1") and kind = 'label' and state = 'kept'${KEPT_MAKING:+ and id < $KEPT_MAKING};" 2>/dev/null || true
}

# The time a newer change of the card counts from, for the kept write $1, in
# seconds since the epoch: when it was kept, or once a kept write of the same
# card that came before it was made, whose change of what this write reads
# in the card's history is ocnus's own, whichever is later. A move reads the
# card's status, which only a move changes, and a label reads its Machine
# label, which a label or a hold changes, so only an earlier move counts for
# a move, and an earlier label or hold for a label. Subs, which writes the
# card's sub-issues alone, never counts, and nor does a write of another kind,
# since its own change of the card is not what this write reads, and a newer
# change of that would be hidden. It reads the store as it is when asked, so
# that a write of the same card made earlier in the same pass counts.
#   kept_since <id>
kept_since() {
  store "$STORE" "select max(cast(strftime('%s', w.at) as integer), coalesce((select max(cast(strftime('%s', m.ended) as integer))
      from linear_writes m where m.card = w.card and m.state = 'made' and m.id < w.id
        and (m.kind = w.kind or (w.kind = 'label' and m.kind = 'hold'))), 0))
    from linear_writes w where w.id = $1;"
}

# Why a kept write of the kind $1 failed for good, from what it said, $2, as
# one line, "; " between its parts: for a move, each card that was not
# moved, and why (kept_notes), and for a hold, subs or a label, each note
# its step gave (holder_note, in linear-holder.sh).
#   kept_failed <kind> <what the write said>
kept_failed() {
  local line notes=''
  if [ "$1" = move ]; then
    kept_notes "$2"
    return 0
  fi
  while IFS= read -r line; do
    [[ $line =~ $KEPT_NOTE_RE ]] || continue
    notes=${notes:+$notes; }$(plain_note "${BASH_REMATCH[1]}")
  done <<< "$2"
  printf '%s' "$notes"
}

# ocnus's watch's pass on the kept writes: make each that is due, in the order
# they were kept (kept_make), and stop at a refusal for the rate limit, since
# Linear refuses every request until it resets. It asks Linear nothing while
# the limit holds. A newer change counts from when a write was kept, or once
# a kept write of the same card that came before it, and changes what it
# reads, was made, whichever is later (kept_since), read as each write comes,
# so that two writes of one card due in the same pass are both made.
kept_pass() {
  local rows id space card row kind arg tries since
  kept_has_table || return 0
  [ -z "$(linear_limited_until)" ] || return 0
  rows=$(store -separator $'\x1f' "$STORE" "select id, space, card, coalesce(row, ''), kind, arg, tries
    from linear_writes where state = 'kept' and due <= $(date +%s) order by id;") || return 0
  # The rows go in on a descriptor of their own, so that nothing the writes
  # run reads them.
  while IFS=$'\x1f' read -r -u 3 id space card row kind arg tries; do
    [ -n "$id" ] || continue
    since=$(kept_since "$id") && [ -n "$since" ] || break
    kept_make "$id" "$space" "$card" "$row" "$kind" "$arg" "$tries" "$since" || break
  done 3<<< "$rows"
}
