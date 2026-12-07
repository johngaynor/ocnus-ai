# `task flags` and `task swept`: the flags of a space's hand-offs since its
# last sweep, and the record of a sweep. Sourced by cli/ocnus.
#
# The sweep-flags skill, which only the human starts, reads with `task flags`
# the flags of the hand-offs a space recorded since its last sweep, proposes
# cards for the work they name outside their own card, asks the human once,
# makes the cards they approve, then records the sweep with `task swept`, so
# that the next sweep reads only later hand-offs.
#
# A sweep is a row of the table sweeps, in the hand-off store: when it was
# recorded, its space, and through, the id of the space's newest hand-off
# when `task flags` read them. The next `task flags` starts after that id,
# not after the sweep's time, so that a hand-off recorded while the human
# read the proposals is read by the next sweep. `task swept` makes the table
# on the first sweep. A store without it has had no sweep, and `task flags`
# never makes it, since it reads a store it cannot write too: a worktree's
# copy opens the store read-only (guard.sh).

FLAGS_USAGE='usage: ocnus task flags <space> [--json]'
SWEPT_USAGE='usage: ocnus task swept <space> <through>, with <through> the hand-off `ocnus task flags <space>` gave'

# Whether the store has the table sweeps: 1 when it has not, or when there
# is no store, and 2 when the store cannot be read.
store_has_sweeps() {
  local n
  [ -e "$STORE" ] || return 1
  n=$(store "$STORE" "select count(*) from sqlite_master where type = 'table' and name = 'sweeps';") || return 2
  [ "$n" = 1 ]
}

# SQL that starts a query on the space $1's flags since its last sweep, with
# $2 1 when the store has the table sweeps:
#   - last, the space's last sweep, through and at, or no row when it has
#     never been swept;
#   - newest, through, the id of the space's newest hand-off, or the last
#     sweep's, or 0 with neither;
#   - flagged, each hand-off of the space after the last sweep that has
#     flags, with its id, at, card, step, status, next, summary and flags.
#   flags_sql <space> <sweeps: 1 or 0>
flags_sql() {
  local space last='select null as through, null as at where 0'
  space=$(sql_str "$1")
  [ "$2" = 0 ] || last="select through, at from sweeps where space = $space order by id desc limit 1"
  printf '%s' "with last as ($last),
    after as (select coalesce((select through from last), 0) as id),
    newest as (select max(coalesce((select max(id) from handoffs where space = $space), 0),
      (select id from after)) as through),
    flagged as (
      select id, at, card, step, status, next, summary, flags from handoffs
      where space = $space and id > (select id from after) and coalesce(flags, '') <> '')"
}

# `task flags <space> [--json]`: every hand-off of the space that has flags
# and was recorded after the space's last sweep, or every one on its first,
# oldest first, then through, the id of the space's newest hand-off, which
# `task swept` records the sweep through once the human has answered. With
# no such hand-off it says so, and still gives through, since a sweep with
# nothing to propose is recorded too. With --json, one line for programs:
#   {"space","since":{"through","at"} or null,"through",
#    "flags":[{"id","at","card","step","status","next","summary","flags"}]}
# It only reads the store, so a worktree's copy runs it.
task_flags() {
  local name='' json=0 a
  for a in "$@"; do
    case $a in
      --json) json=1 ;;
      -*) die "$FLAGS_USAGE" ;;
      *) [ -z "$name" ] || die "$FLAGS_USAGE"; name=$a ;;
    esac
  done
  [ -n "$name" ] || die "$FLAGS_USAGE"
  space_named "$name" || die "there is no ocnus space called '$name'. See: ocnus space ls"
  have_sqlite || die "$SQLITE is not installed, so no hand-offs have been recorded on this machine."

  local sweeps=0 rc=0 sql
  store_has_sweeps || rc=$?
  case $rc in
    0) sweeps=1 ;;
    2) die "could not read the hand-offs in $STORE. It may not be ocnus's store." ;;
  esac
  if [ ! -e "$STORE" ]; then
    if [ "$json" = 1 ]; then
      printf '{"space":"%s","since":null,"through":0,"flags":[]}\n' "$(json_str "$name")"
    else
      flags_words "$name" '' '' 0 ''
    fi
    return
  fi
  sql=$(flags_sql "$name" "$sweeps")
  if [ "$json" = 1 ]; then
    store "$STORE" "$sql
      select json_object('space', $(sql_str "$name"),
        'since', json((select json_object('through', through, 'at', at) from last)),
        'through', (select through from newest),
        'flags', json((select json_group_array(json_object('id', id, 'at', at, 'card', card, 'step', step,
            'status', status, 'next', next, 'summary', summary, 'flags', flags))
          from (select * from flagged order by id))));" ||
      die "could not read the hand-offs in $STORE. It may not be ocnus's store."
    return
  fi

  # The unit separator: no value can hold it, and unlike a tab it does not
  # let `read` run two empty fields together. One select reads it all, so
  # that through and the rows are of the same moment: the first line is the
  # last sweep's through and time, and through, and each line after it a
  # hand-off.
  local sep=$'\x1f' found head rows since_through since_at through
  found=$(store -separator "$sep" "$STORE" "$sql
    select part, a, b, c, d, e, f from (
      select 0 as part, 0 as n, coalesce((select through from last), '') as a,
        coalesce((select strftime('%Y-%m-%d %H:%M', at, 'localtime') from last), '') as b,
        (select through from newest) as c, '' as d, '' as e, '' as f
      union all
      select 1, id, id, strftime('%Y-%m-%d %H:%M', at, 'localtime'), card, step, status, flags from flagged)
    order by part, n;") ||
    die "could not read the hand-offs in $STORE. It may not be ocnus's store."
  head=${found%%$'\n'*}
  rows=''
  [ "$head" = "$found" ] || rows=${found#*$'\n'}
  IFS=$sep read -r _ since_through since_at through _ <<< "$head"
  flags_words "$name" "$since_through" "$since_at" "$through" "$rows"
}

# `task flags` in words: a line that says since when, then each hand-off,
# with its id, its time, its card, its step and how it ended, and its flags
# under it, then how many there are and the command that records the sweep.
# Or a line that says there is nothing to propose, with that command.
#   flags_words <space> <the last sweep's through> <its time> <through> <the rows>
flags_words() {
  local name=$1 since=", from every hand-off, since it has never been swept"
  local sep=$'\x1f' count=0 id at card step status flags
  [ -z "$2" ] || since=" since its last sweep, through hand-off $2 on $3"
  while IFS=$sep read -r _ id at card step status flags; do
    [ -n "$id" ] || continue
    [ "$count" -gt 0 ] || say "Flags in '$name'$since, oldest first:"
    count=$((count + 1))
    printf '  #%s  %s  %s  %s %s\n' "$id" "$at" "$card" "$step" "$status"
    printf '    flags: %s\n' "$(plain_note "$flags")"
  done <<< "$5"
  if [ "$count" = 0 ]; then
    say "No flags in '$name'$since: nothing to propose. Record the sweep, through hand-off $4, with: ocnus task swept $name $4"
    return
  fi
  local many='hand-offs'
  [ "$count" != 1 ] || many='hand-off'
  say "$count $many with flags, through hand-off $4. Once the human has answered, record the sweep with: ocnus task swept $name $4"
}

# `task swept <space> <through>`: record that the space was swept through the
# hand-off <through>, the id `task flags` gave, once the human has answered
# the sweep's question, so that the next `task flags` lists only the
# hand-offs after it. A through below the last sweep's would sweep again what
# was swept, and one above the space's newest hand-off would skip what is not
# recorded yet, so both are refused, and so is anything but a number. The
# same through as the last sweep's, when nothing was recorded since, is a
# sweep too. The checks are in the insert as well, so that two sweeps at once
# cannot get past them.
task_swept() {
  local name=${1:-} through=${2:-} space found last newest last_through newest_id added
  [ -n "$name" ] || die "$SWEPT_USAGE"
  space_named "$name" || die "there is no ocnus space called '$name'. See: ocnus space ls"
  [ "$#" -eq 2 ] || die "$SWEPT_USAGE"
  [[ $through =~ ^[0-9]{1,18}$ ]] || die "'$through' is not the number of a hand-off, so no sweep was recorded. $SWEPT_USAGE"
  through=$((10#$through))
  have_sqlite || die "$SQLITE is not installed, so no hand-offs have been recorded on this machine."
  store_ready && store "$STORE" 'create table if not exists sweeps (
    id integer primary key, at text not null, space text not null, through integer not null);' ||
    die "could not make the table of sweeps in $STORE."
  space=$(sql_str "$name")
  last="coalesce((select through from sweeps where space = $space order by id desc limit 1), 0)"
  newest="coalesce((select max(id) from handoffs where space = $space), 0)"
  found=$(store -separator ' ' "$STORE" "select $last, $newest;") ||
    die "could not read the hand-offs in $STORE. It may not be ocnus's store."
  read -r last_through newest_id <<< "$found"
  [ "$through" -ge "$last_through" ] ||
    die "'$name' was swept through hand-off $last_through already, so a sweep through $through, below it, was not recorded. Run: ocnus task flags $name"
  [ "$through" -le "$newest_id" ] ||
    die "the newest hand-off of '$name' is $newest_id, so a sweep through $through, above it, was not recorded. Run: ocnus task flags $name"
  added=$(store "$STORE" "insert into sweeps (at, space, through)
    select $(sql_str "$(date -u +%Y-%m-%dT%H:%M:%SZ)"), $space, $through
    where $through >= $last and $through <= $newest;
    select changes();") || die "could not record the sweep in $STORE."
  [ "$added" = 1 ] ||
    die "another sweep of '$name' was recorded at the same time, so this one was not. Run: ocnus task flags $name"
  say "Recorded the sweep of '$name' through hand-off $through: the next \`ocnus task flags $name\` lists only the hand-offs recorded after it."
}
