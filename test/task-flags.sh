# Tests for `ocnus task flags` and `ocnus task swept` (cli/lib/sweep.sh):
# the flags of a space's hand-offs since its last sweep, which the
# sweep-flags skill proposes cards from, and the record of a sweep, which the
# next `task flags` starts after. Sourced by test/run.sh.

# What the task areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/task.sh"

# --- tasks: the flags since the last sweep ----------------------------------

# The spaces demo and web, and a store, made by recording a hand-off of
# ABC-100 in demo, which has no flags. Times are in UTC.
flags_spaces() {
  export TZ=UTC
  "$E" space new demo >/dev/null || fail "could not make the space demo"
  "$E" space new web >/dev/null || fail "could not make the space web"
  "$E" task handoff demo ABC-100 >/dev/null <<< 'step: define
status: done
next: plan
summary: Set the type to feat.' || fail "could not make the store"
}

# Put a hand-off straight into the store, at a set time, with the flags
# given, or none, and print its id.
#   flag_row <space> <card> <time> <step> [<flags>]
flag_row() {
  sqlite3 "$HOME/.config/ocnus/ocnus.db" "insert into handoffs (at, space, card, step, status, next, summary, flags)
    values ('$3', '$1', '$2', '$4', 'done', 'review', 'Did the $4 of $2.', nullif('${5:-}', ''));
    select last_insert_rowid();" || fail "could not put $2's $4 row at $3"
}

# The rows of the cases: in demo, ABC-1's build with a flag, ABC-2's review
# with none, then ABC-3's build with a flag; in web, ABC-9's build with a
# flag. The ids are kept: ONE, TWO, THREE and NINE.
flags_rows() {
  ONE=$(flag_row demo ABC-1 2026-12-01T09:00:00Z build 'The clock test fails as the hour turns.')
  TWO=$(flag_row demo ABC-2 2026-12-01T10:00:00Z review)
  NINE=$(flag_row web ABC-9 2026-12-01T11:00:00Z build 'vibe.svg is stale.')
  THREE=$(flag_row demo ABC-3 2026-12-01T12:00:00Z build 'NO_WRITE_WHY names a command that is gone.')
}

# Run `task flags` or `task swept`, as the first argument says, with the
# rest after it, and keep what it printed in out; fail when it exits
# non-zero or says anything on stderr.
flags_run() {
  local code=0 err what=$1
  shift
  out=$("$E" task "$what" "$@" 2>"$TMP/flags-err") || code=$?
  err=$(cat "$TMP/flags-err")
  [ "$code" = 0 ] || fail "task $what $* exited $code: $err"
  [ -z "$err" ] || fail "task $what $* said on stderr: $err"
}

# Fail unless the JSON in out holds, by the jq test before the last
# argument, with any jq options before it, saying the last argument.
#   flags_hold [<jq option>...] <the jq test> <what to say>
flags_hold() { jq -e "${@:1:$#-1}" <<< "$out" >/dev/null 2>&1 || fail "${*: -1}: $out"; }

# The ids of the hand-offs the JSON in out lists, on one line.
flags_ids() { jq -r '[.flags[].id] | map(tostring) | join(" ")' <<< "$out"; }

# Run `task swept` with the arguments given, and keep what it said on
# stderr in out; fail when it exits zero or says nothing about $1.
#   swept_refused <what it must say> <the arguments>
swept_refused() {
  local want=$1
  shift
  if out=$("$E" task swept "$@" 2>&1); then fail "task swept $* exited zero: $out"; return; fi
  case $out in *"$want"*) ;; *) fail "task swept $* did not say '$want': $out" ;; esac
}

# The sweeps recorded in the store, a line each: the space and its through.
sweeps_of() { sqlite3 "$HOME/.config/ocnus/ocnus.db" "select space || ' ' || through from sweeps order by id;" 2>/dev/null; }

# The first sweep reads every flagged hand-off of the space, oldest first,
# and none of another space's, nor one with no flags, and gives through, the
# id of the space's newest hand-off, which an unflagged one can be.
case_first_flags_lists_every_flagged_handoff_oldest_first() {
  flags_spaces
  flags_rows
  local last
  last=$(flag_row demo ABC-4 2026-12-01T13:00:00Z review)
  flags_run flags demo --json
  [ "$(flags_ids)" = "$ONE $THREE" ] || fail "task flags listed $(flags_ids), not $ONE $THREE: $out"
  flags_hold --argjson t "$last" '.space == "demo" and .since == null and .through == $t' "the first sweep does not start at the first hand-off and run through $last"
  flags_hold '.flags[0] | .card == "ABC-1" and .step == "build" and .status == "done" and .next == "review"
    and .at == "2026-12-01T09:00:00Z" and .summary == "Did the build of ABC-1."
    and .flags == "The clock test fails as the hour turns."' "ABC-1's hand-off is not given whole"
  flags_run flags demo
  [ "$out" = "Flags in 'demo', from every hand-off, since it has never been swept, oldest first:
  #$ONE  2026-12-01 09:00  ABC-1  build done
    flags: The clock test fails as the hour turns.
  #$THREE  2026-12-01 12:00  ABC-3  build done
    flags: NO_WRITE_WHY names a command that is gone.
2 hand-offs with flags, through hand-off $last. Once the human has answered, record the sweep with: ocnus task swept demo $last" ] ||
    fail "the plain list is not as it should be: $out"
  flags_run flags web --json
  [ "$(flags_ids)" = "$NINE" ] || fail "web's flags are $(flags_ids), not $NINE: $out"
}

# Once a sweep is recorded through an id, the next `task flags` lists only
# the space's flagged hand-offs after it, and says since which sweep.
# Another space's sweep changes nothing for it.
case_swept_has_the_next_flags_list_only_later_ones() {
  flags_spaces
  flags_rows
  flags_run swept demo "$THREE"
  [ "$out" = "Recorded the sweep of 'demo' through hand-off $THREE: the next \`ocnus task flags demo\` lists only the hand-offs recorded after it." ] ||
    fail "task swept did not say it recorded the sweep: $out"
  [ "$(sweeps_of)" = "demo $THREE" ] || fail "the store's sweeps are not demo's through $THREE: $(sweeps_of)"
  local four
  four=$(flag_row demo ABC-4 2026-12-02T09:00:00Z build 'The README index skips a guide file.')
  flags_run flags demo --json
  [ "$(flags_ids)" = "$four" ] || fail "after the sweep, task flags listed $(flags_ids), not $four: $out"
  flags_hold --argjson t "$THREE" '.since.through == $t and (.since.at | test("^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]{8}Z$"))' "it does not say since which sweep"
  flags_run flags demo
  case $out in "Flags in 'demo' since its last sweep, through hand-off $THREE on "*", oldest first:"$'\n'"  #$four  2026-12-02 09:00  ABC-4  build done"*) ;;
    *) fail "the plain list does not start after the sweep: $out" ;;
  esac
  flags_run flags web --json
  [ "$(flags_ids)" = "$NINE" ] || fail "demo's sweep changed web's flags to $(flags_ids): $out"
}

# A hand-off recorded after `task flags` read the flags, while the human
# read the proposals, is not swept by the sweep recorded once they answered:
# the next `task flags` lists it.
case_a_handoff_recorded_while_the_human_reads_is_listed_next_time() {
  flags_spaces
  flags_rows
  flags_run flags demo --json
  local through late
  through=$(jq -r .through <<< "$out")
  late=$(flag_row demo ABC-5 2026-12-01T14:00:00Z build 'The banner test leaves a file behind.')
  flags_run swept demo "$through"
  flags_run flags demo --json
  [ "$(flags_ids)" = "$late" ] || fail "the hand-off recorded while the human read is not listed next time: $out"
}

# A sweep cannot go back: a through below the last sweep's is refused, and
# so is one above the space's newest hand-off, or one that is not a number,
# and nothing is recorded. The same through again, with nothing new since,
# is a sweep too.
case_swept_refuses_a_through_out_of_range() {
  flags_spaces
  flags_rows
  flags_run swept demo "$THREE"
  swept_refused "'demo' was swept through hand-off $THREE already" demo "$ONE"
  swept_refused "the newest hand-off of 'demo' is $THREE" demo "$((NINE + 100))"
  swept_refused 'is not the number of a hand-off' demo latest
  swept_refused 'usage: ocnus task swept' demo
  swept_refused "there is no ocnus space called 'nope'" nope 1
  [ "$(sweeps_of)" = "demo $THREE" ] || fail "a refused sweep was recorded: $(sweeps_of)"
  flags_run swept demo "$THREE"
  [ "$(sweeps_of)" = "demo $THREE
demo $THREE" ] || fail "a second sweep through the same hand-off was not recorded: $(sweeps_of)"
}

# With no new flags, `task flags` says so and still gives through, so that
# the sweep is recorded all the same.
case_flags_with_nothing_new_says_so_and_gives_through() {
  flags_spaces
  flags_rows
  flags_run swept demo "$THREE"
  local five
  five=$(flag_row demo ABC-5 2026-12-02T09:00:00Z review)
  flags_run flags demo --json
  flags_hold --argjson t "$five" '.flags == [] and .through == $t' "with no new flags, it does not give an empty list and through $five"
  flags_run flags demo
  case $out in "No flags in 'demo' since its last sweep, through hand-off $THREE on "*": nothing to propose. Record the sweep, through hand-off $five, with: ocnus task swept demo $five") ;;
    *) fail "with no new flags, it does not say so: $out" ;;
  esac
  flags_run flags web
  case $out in "Flags in 'web', from every hand-off, since it has never been swept, oldest first:"*) ;;
    *) fail "web has its own sweeps: $out" ;;
  esac
}

# A machine with no hand-offs has nothing to sweep: `task flags` says so,
# with through 0, and `task swept` records that.
case_flags_with_no_store_has_nothing_to_sweep() {
  "$E" space new demo >/dev/null || fail "could not make the space demo"
  flags_run flags demo --json
  flags_hold '.flags == [] and .through == 0 and .since == null' "with no store, it does not give nothing through 0"
  flags_run flags demo
  [ "$out" = "No flags in 'demo', from every hand-off, since it has never been swept: nothing to propose. Record the sweep, through hand-off 0, with: ocnus task swept demo 0" ] ||
    fail "with no store, it does not say there is nothing: $out"
  flags_run swept demo 0
  [ "$(sweeps_of)" = "demo 0" ] || fail "the sweep with no hand-offs was not recorded: $(sweeps_of)"
}

# A store with no table of sweeps has had no sweep, and `task flags` reads
# it without making the table, as a worktree's copy, which opens the store
# read-only, has to.
case_flags_leaves_a_store_without_sweeps_as_it_was() {
  flags_spaces
  flags_rows
  cp "$HOME/.config/ocnus/ocnus.db" "$TMP/before.db"
  flags_run flags demo
  flags_run flags demo --json
  cmp -s "$HOME/.config/ocnus/ocnus.db" "$TMP/before.db" || fail "task flags changed the store"
  [ -z "$(sweeps_of)" ] || fail "task flags made a sweep: $(sweeps_of)"
}

# A space that is not there, or words it does not take, are refused.
case_flags_refuses_what_it_does_not_take() {
  flags_spaces
  out=$("$E" task flags nope 2>&1) && fail "task flags for no space exited zero: $out"
  case $out in *"there is no ocnus space called 'nope'"*) ;; *) fail "it did not say there is no such space: $out" ;; esac
  out=$("$E" task flags 2>&1) && fail "task flags with no space exited zero: $out"
  case $out in *'usage: ocnus task flags <space> [--json]'*) ;; *) fail "it did not give its usage: $out" ;; esac
  out=$("$E" task flags demo --all 2>&1) && fail "task flags with --all exited zero: $out"
  case $out in *'usage: ocnus task flags <space> [--json]'*) ;; *) fail "it did not give its usage for --all: $out" ;; esac
}
