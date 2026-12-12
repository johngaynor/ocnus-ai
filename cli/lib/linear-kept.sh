# Moves Linear refused, kept on this machine and made once Linear can be
# asked. Sourced by cli/ocnus.
#
# ocnus moves a card's status at a hand-off, at `task start` and when its
# watch records a merge (linear-move.sh), and goes on whatever Linear says,
# since the work those record is done by then. When Linear refuses such a
# move for its rate limit, or for an error that may pass, as when it is out
# of reach, answers at HTTP status 5xx or answers nothing (linear_refused,
# in linear.sh), the move is kept in the store's linear_writes table, not
# only noted on the row's flags (kept_try), and ocnus's watch makes it once
# Linear can be asked (kept_pass): at the limit's reset, or after growing
# waits after another error. One refused for good, such as for a card
# Linear does not have, is noted as before and never kept. `linear move`,
# which a person or an agent runs, is never kept: it fails in front of
# whoever ran it.
#
# A kept move is made by running its move again (kept_run), which reads the
# card in Linear before it moves it and only ever moves a card forward, so
# that running it twice is safe. Before that, one question reads the card's
# history (kept_overtaken): a change of its status since the move was kept,
# as when the human moved the card, overtakes it, and it is dropped, which
# the flags of the row it was kept for say. A change a kept move of the same
# card made before it is ocnus's own, and overtakes nothing. The moves are
# made in the order they were kept, and the watch runs on while one is kept
# (kept_left), sleeping only until the next is due when that comes sooner
# than its minute (kept_next). The table outlives the command that kept a
# move and a restart of the watch, which the launchd agent's wake brings
# back. `task log` shows each kept write of a card among its rows, and what
# is still to be written on a line after what the card has used in all,
# before any line on what its agent is doing (task_log, in handoff.sh), and
# `ocnus status` how many wait on the machine (kept_count, kept_due, in
# cmd_status): both only read the table, and only when it is there, since a
# worktree's copy runs them with the store open read-only.

# How long after a refusal that may pass, other than the rate limit, a move
# is first due again, in seconds: a minute.
KEPT_FIRST_WAIT=60
# How long after each later try that Linear refused so a move is due again,
# in seconds: 5, 15 and then 60 minutes, and every hour after that.
KEPT_WAITS=(300 900 3600)
# What kept_try says of a write it kept, in place of "<card> was not moved in
# Linear": the card's ID, the kind of write and what it takes, then why and
# when ocnus's watch makes it, as "ABC-122's move (merged) is kept: Linear's
# rate limit was reached; ocnus's watch makes it at 14:05". A line said of a
# card that moved, stayed or was not moved never matches.
KEPT_RE="^([A-Z][A-Z0-9]*-[0-9]+)'s ([a-z]+) \\(([a-z-]+)\\) is kept: (.*)$"
# The question for a card's history, newest first, which kept_overtaken asks
# before it makes a kept write: when each change was made, and the status it
# took the card to, if it changed its status.
KEPT_HISTORY_QUERY='query($team: String!, $number: Float!) {
  issues(first: 1, filter: {team: {key: {eq: $team}}, number: {eq: $number}}) {
    nodes { identifier history(first: 50) { nodes { createdAt toStateId } } }
  }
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
# (merged)" for a move, the one kind kept today, and any kind kept later.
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

# Make a write of the kind given, saying what the command that makes it says:
# for a move, linear_move_note, given the space, so that the merge of a
# sliced card's last open slice is recorded there (linear_move). It returns
# 1 when a card was not moved.
#   kept_run <space> <card ID, in upper case> <kind> <what it takes>
kept_run() {
  case $3 in
    move) linear_move_note "$2" "$4" "$1" ;;
    *) say "$2 was not moved in Linear: ocnus makes no write of the kind $3"; return 1 ;;
  esac
}

# Whether a newer change in Linear has overtaken a kept write of the card: a
# change of its status after the time given, in seconds since the epoch, in
# the newest 50 changes of its history, which hold every change since unless
# the card has changed 50 times since. It prints overtaken or not, or stops,
# as die does, saying why, when Linear cannot be asked, has no such card, or
# answers with what ocnus cannot read. A change made in the second of the
# time given counts as made before it.
#   kept_overtaken <card ID, in upper case> <time>
kept_overtaken() {
  local card=$1 since=$2 key vars data found
  linear_tools
  key=$(linear_saved_key) || exit 1
  vars=$(jq -cn --arg team "${card%-*}" --arg number "${card##*-}" \
    '{team: $team, number: ($number | tonumber)}' 2>/dev/null) ||
    die "'$card' is not a card ID like ABC-122."
  data=$(linear_ask "$key" "$KEPT_HISTORY_QUERY" "$vars") || exit 1
  found=$(printf '%s' "$data" | jq -r --argjson since "$since" '
    if (.issues.nodes | type) != "array" then error("no list of cards")
    elif (.issues.nodes | length) == 0 then "none"
    else [.issues.nodes[0].history.nodes[] | select(.toStateId != null)
        | .createdAt | sub("\\.[0-9]+Z$"; "Z") | fromdateiso8601 | select(. > $since)]
      | if length > 0 then "overtaken" else "not" end
    end' 2>/dev/null) || found=''
  case $found in
    overtaken | not) printf '%s\n' "$found" ;;
    none) die "Linear has no card $card that the saved key can see." ;;
    *) die "Linear's answer was not one ocnus can read. Something between this machine and Linear may be answering for it." ;;
  esac
}

# Make a write (kept_run), or for a kept write made later, first ask the
# question for the card's history (kept_overtaken), with OCNUS_LINEAR_REFUSED
# naming a file of its own, so that a request Linear refused for a reason that
# may pass notes it there (linear_refused). It says what kept_run said, then
# a last line: what came of it, done, not, when a card was not moved, or
# overtaken, and what the file noted, or nothing for a refusal for good. It
# is only ever run in a command substitution, so the EXIT trap that removes
# the file is its subshell's own, and runs however that ends.
#   kept_attempt <space> <card ID, in upper case> <kind> <what it takes> [<time it was kept, in seconds since the epoch>]
kept_attempt() {
  local end=done why='' found=''
  OCNUS_LINEAR_REFUSED=$(mktemp "${TMPDIR:-/tmp}/ocnus-refused.XXXXXX" 2>/dev/null) || OCNUS_LINEAR_REFUSED=''
  # shellcheck disable=SC2064
  [ -z "$OCNUS_LINEAR_REFUSED" ] || trap "rm -f $(sh_quote "$OCNUS_LINEAR_REFUSED")" EXIT
  if [ -n "${5:-}" ] && ! found=$(kept_overtaken "$2" "$5" 2>&1); then
    say "$2 was not moved in Linear: $(first_sentence "$found")"
    end=not
  elif [ "$found" = overtaken ]; then
    end=overtaken
  else
    kept_run "$1" "$2" "$3" "$4" || end=not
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

# Make a write as a hand-off, `task start` or ocnus's watch makes it, and keep
# it when Linear refused it for a reason that may pass (linear_refused). It
# says what kept_run said, one line for each card, but for a write
# it kept: then, in place of each "<card> was not moved in Linear" line, it
# says one line that KEPT_RE matches, which says why and when ocnus's watch
# makes it, and wakes the watch (merges_wake). A write is kept when a card was
# not moved and Linear refused a request for a reason that may pass: its rate
# limit, when it is due at the reset, or another, when it is due
# KEPT_FIRST_WAIT on. One refused for good, or that cannot be kept, as with
# no store, is said as kept_run said it. The row is the id of the hand-off
# row it is kept for, whose flags the caller adds the line to (kept_notes),
# or empty at `task start`, which records its row after the move and gives
# it to the card's kept writes then (kept_claim). It returns 1 when a card
# was not moved and the write is not kept.
#   kept_try <space> <card ID, in upper case> <row id, or empty> move <where to>
kept_try() {
  local space=$1 card=$2 row=$3 kind=$4 arg=$5 why due said='' line rowsql=NULL
  kept_parse "$(kept_attempt "$space" "$card" "$kind" "$arg")"
  why=$KEPT_WHY
  if [ "$KEPT_END" = done ] || [ -z "$why" ]; then
    [ -z "$KEPT_SAID" ] || printf '%s\n' "$KEPT_SAID"
    [ "$KEPT_END" != done ] || return 0
    return 1
  fi
  due=$(( $(date +%s) + KEPT_FIRST_WAIT ))
  case $why in
    'limit '*)
      said="Linear's rate limit was reached"
      case ${why#limit } in '' | *[!0123456789]*) ;; *) due=${why#limit } ;; esac ;;
    *)
      while IFS= read -r line; do
        [[ $line =~ $NOT_MOVED_RE ]] || continue
        said=${BASH_REMATCH[3]:-Linear could not be asked}
        [ "${BASH_REMATCH[1]}" = "$card" ] || said="${BASH_REMATCH[1]} was not moved: $said"
        break
      done <<< "$KEPT_SAID" ;;
  esac
  [ -n "$said" ] || said='Linear could not be asked'
  case $row in '' | *[!0123456789]*) ;; *) rowsql=$row ;; esac
  if ! { have_sqlite && kept_ready &&
      store "$STORE" "insert into linear_writes (at, space, card, row, kind, arg, why, tries, due, state, said)
        values ($(sql_str "$(date -u +%Y-%m-%dT%H:%M:%SZ)"), $(sql_str "$space"), $(sql_str "$card"), $rowsql,
          $(sql_str "$kind"), $(sql_str "$arg"), $(sql_str "${why%% *}"), 1, $due, 'kept', $(sql_str "$said"));"; }; then
    [ -z "$KEPT_SAID" ] || printf '%s\n' "$KEPT_SAID"
    return 1
  fi
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    [[ $line =~ $NOT_MOVED_RE ]] || say "$line"
  done <<< "$KEPT_SAID"
  say "$(kept_what "$card" "$kind" "$arg") is kept: $said; ocnus's watch makes it at $(kept_clock "$due")"
  merges_wake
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

# Make one kept write that is due, as kept_pass does: the question for the
# card's history, then the write again (kept_attempt), and record what came of
# it. A newer change overtook it: it is dropped, and the flags of the row it
# was kept for name it so. Made: it is marked made. Refused again for a
# reason that may pass: it is due again after the next of KEPT_WAITS, and
# for the rate limit at its reset, when it fails, so that the pass stops.
# Not made for any other reason: it failed for good, it is marked failed,
# never tried again, and the flags of its row name why.
#   kept_make <id> <space> <card> <row> <kind> <what it takes> <tries so far> <the time a newer change counts from>
kept_make() {
  local id=$1 space=$2 card=$3 row=$4 kind=$5 arg=$6 tries=$7 since=$8 what due wait said
  what="$card's kept $kind ($arg)"
  kept_parse "$(kept_attempt "$space" "$card" "$kind" "$arg" "$since")"
  case $KEPT_END in
    overtaken)
      said="dropped: $what, since its status changed in Linear after it was kept"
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
        said="failed: $what: $(kept_notes "$KEPT_SAID")"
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
      said=$(kept_notes "$KEPT_SAID")
      store "$STORE" "update linear_writes set tries = tries + 1, due = $due, why = $(sql_str "${KEPT_WHY%% *}"),
        said = coalesce($(sql_str "$said"), said) where id = $id;" ||
        say "  note      $what could not be put off in $STORE, so ocnus's watch tries it again at its next pass"
      say "ocnus: $what is kept still: ${said:-Linear could not be asked}; ocnus's watch tries it again at $(kept_clock "$due")"
      case $KEPT_WHY in 'limit '*) return 1 ;; esac
      ;;
  esac
}

# The time a newer change of the card counts from, for the kept write $1, in
# seconds since the epoch: when it was kept, or once a kept write of the same
# card that came before it was made, which is ocnus's own change, whichever
# is later. It reads the store as it is when asked, so that a write of the
# same card made earlier in the same pass counts.
#   kept_since <id>
kept_since() {
  store "$STORE" "select max(cast(strftime('%s', w.at) as integer), coalesce((select max(cast(strftime('%s', m.ended) as integer))
      from linear_writes m where m.card = w.card and m.state = 'made' and m.id < w.id), 0))
    from linear_writes w where w.id = $1;"
}

# ocnus's watch's pass on the kept writes: make each that is due, in the order
# they were kept (kept_make), and stop at a refusal for the rate limit, since
# Linear refuses every request until it resets. It asks Linear nothing while
# the limit holds. A newer change counts from when a write was kept, or once
# a kept write of the same card that came before it was made, whichever is
# later (kept_since), read as each write comes, so that two writes of one
# card due in the same pass are both made.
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
