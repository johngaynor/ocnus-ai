# The Claude Code sessions of the agents ocnus starts. Sourced by cli/ocnus.

# `task new` and `task build` choose the session ID of the claude they start
# and give it to claude with --session-id=, so ocnus knows which conversation
# is a card's agent's without asking Claude Code. `task build --continue`
# continues the card's newest build session by that ID, and `task brief`
# (brief.sh) makes a copy of the card's newest session to brief the human
# from. Each start is a row of the sessions table, in the hand-off store
# (handoff.sh): when, the space, the card, the phase (write-up or build), the
# harness, the session ID, which is null for a harness other than claude,
# whose sessions ocnus cannot name, and the profile, the hash of the phase
# profile the agent started on (profile_hash). A session ocnus did not start
# has no row.
#
# A session gets its tools from its profile as claude starts, and keeps them
# while that claude runs, so once the profile has changed, as after an
# `ocnus update` that changed what a phase's skills need, its agent runs on
# the profile as it was until claude starts again: `task log` marks its card
# out of date (session_outdated), and `task restart` starts it afresh.
# `task resume` and `task build --continue` start claude again, continuing
# the session on the profile as it is now, so they set its row's profile to
# that one (session_profile_set). A row recorded before profiles were, with
# none, is never marked.

# Where Claude Code keeps its transcripts: a folder for each folder a session
# was started in, holding <session ID>.jsonl for each session there.
TRANSCRIPTS=${CLAUDE_CONFIG_DIR:-$HOME/.claude}/projects
# What card_sessions puts between a row's values: the unit separator, which no
# value can hold, and which lets `read` keep an empty value, as a tab does not.
SESSION_SEP=$'\x1f'

# Print a new session ID: a version 4 UUID in lower case, which is what
# `claude --session-id` takes. It is read from /dev/urandom, as new_herdr_id
# reads its ids. The 13th digit is the version, 4, and the 17th the variant,
# one of 8, 9, a and b.
session_id() {
  local hex
  hex=$(LC_ALL=C od -A n -t x1 -N 16 /dev/urandom | LC_ALL=C tr -d ' \n')
  [ "${#hex}" = 32 ] || die "could not read /dev/urandom to make a session ID for Claude Code"
  printf '%s-%s-4%s-%x%s-%s\n' "${hex:0:8}" "${hex:8:4}" "${hex:13:3}" \
    "$(( (0x${hex:16:1} & 3) | 8 ))" "${hex:17:3}" "${hex:20:12}"
}

# Choose the session of a claude that is about to start: its ID in SESSION,
# and the flag that gives it to claude in SESSION_ARGS, which goes after the
# profile's flags, last before the first message. --session-id= is Claude
# Code's, so another harness (HARNESS, in task.sh) is given none, and both
# are left empty. Call it in the shell that starts the agent, not in a
# subshell: it sets them, and stops when no ID could be made.
SESSION='' SESSION_ARGS=()
session_new() {
  SESSION='' SESSION_ARGS=()
  [ "${HARNESS##*/}" = claude ] || return 0
  SESSION=$(session_id) || exit 1
  SESSION_ARGS=("--session-id=$SESSION")
}

# Whether the store's sessions table has the profile column, which a table
# made before profiles were recorded has not, as one word: 1 or 0.
sessions_have_profile() {
  store "$STORE" "select count(*) from pragma_table_info('sessions') where name = 'profile';"
}

# Make the sessions table on its first use, in a store that has the
# hand-offs' table too (store_ready), which `task log` reads in any store,
# and give a table made before profiles were recorded the profile column, as
# store_ready gives the hand-offs' table a column. Two starts at once may
# both find it missing: when adding it fails, it is there all the same if
# the other added it.
sessions_ready() {
  store_ready &&
    store "$STORE" 'create table if not exists sessions (
      id integer primary key, at text not null, space text not null,
      card text not null, phase text not null, harness text not null,
      session text, profile text);' || return 1
  [ "$(sessions_have_profile)" = 1 ] && return 0
  store "$STORE" 'alter table sessions add column profile text;' && return 0
  [ "$(sessions_have_profile)" = 1 ]
}

# Print the hash of the phase profile $1 as it is now: the SHA-256 of its
# file in Claude Code's agents folder, which claude reads as it starts with
# --agent=$1, from /usr/bin/shasum, as `ocnus tests run` hashes a command
# (tests.sh). Its content, not its time, since npm writes every file again
# at each `ocnus update`. Nothing for another harness, which starts with no
# profile (profile_args, in task.sh), or when the file or shasum is not
# there, so that such a session is never marked out of date.
#   profile_hash <profile>
profile_hash() {
  local out
  [ "${HARNESS##*/}" = claude ] && [ -f "$AGENTS_HOME/$1.md" ] || return 0
  out=$(/usr/bin/shasum -a 256 < "$AGENTS_HOME/$1.md" 2>/dev/null) || return 0
  printf '%s\n' "${out%% *}"
}

# Note the session of an agent that is about to start, or has just started,
# timed now in UTC as a hand-off is, with the hash of the profile it starts
# on (profile_hash). An empty session ID or hash is recorded as null. Like
# record_start, it never fails the command that starts the agent: it only
# says when it could not record.
#   session_record <space> <card> <phase> <harness> <session ID, or empty> <profile hash, or empty>
session_record() {
  local at values='' v
  if ! have_sqlite; then
    say "  note      $SQLITE is not installed, so the agent's session is not recorded"
    return 0
  fi
  at=$(date -u +%Y-%m-%dT%H:%M:%SZ)
  for v in "$at" "$1" "$2" "$3" "$4" "${5:-}" "${6:-}"; do values="$values${values:+, }$(sql_str "$v")"; done
  { sessions_ready &&
    store "$STORE" "insert into sessions (at, space, card, phase, harness, session, profile) values ($values);"; } ||
    say "  note      could not record the agent's session in $STORE"
}

# Set the profile of a card's session that is about to be continued, as
# `task resume` and `task build --continue` continue one (resume_exec, in
# resume.sh): claude starts on the profile as it is now, whose hash is $4,
# so its agent is out of date no more. Nothing is set without a session ID
# or a hash, and, like session_record, it never fails the command: it only
# says when it could not set it.
#   session_profile_set <space> <card> <session ID> <profile hash>
session_profile_set() {
  [ -n "$3" ] && [ -n "$4" ] && have_sqlite && [ -f "$STORE" ] || return 0
  { sessions_ready &&
    store "$STORE" "update sessions set profile = $(sql_str "$4")
      where space = $(sql_str "$1") and card = $(sql_str "$2") and session = $(sql_str "$3");"; } ||
    say "  note      could not record the profile of the agent's session in $STORE"
}

# The hash of each phase profile as it is now, name=hash with a space
# between, worked out once a run (profile_now), and the newest session of
# each phase of the space's cards that has a profile, read once a run
# (session_outdated).
PROFILE_HASHES='' SESSION_ROWS='' SESSION_ROWS_READ=''

# Set PROFILE_NOW to the hash of the profile $1 as it is now (profile_hash),
# worked out once a run, however many cards' agents run on it.
#   profile_now <profile>
PROFILE_NOW=''
profile_now() {
  local entry
  for entry in $PROFILE_HASHES; do
    [ "${entry%%=*}" = "$1" ] || continue
    PROFILE_NOW=${entry#*=}
    return 0
  done
  PROFILE_NOW=$(profile_hash "$1")
  PROFILE_HASHES="$PROFILE_HASHES $1=$PROFILE_NOW"
}

# Whether the agent of a card's phase started before the phase's profile
# last changed: the newest session of the phase the card is in, as its step
# says (write_up_step, in agents.sh), its write-up session until the work
# starts and then its build session, holds the hash of a profile other than
# the one there now. The profile is the build's for a build session, and for
# a write-up session the research step's for a researched card, whose latest
# new row names research next, until its approval, as close_kind tells it
# (close.sh), which is the write-up's (task.sh), and the write-up's for any other. SESSION_PROFILE is that profile when it is
# out of date, and empty when not. A row with no profile, recorded before
# profiles were, is never out of date, nor is one when the profile cannot
# be hashed now, and a store whose sessions table has no profile column,
# which reading never adds, has none. The space's rows are read once a run,
# for every card `task log` asks about.
#   session_outdated <space> <card> <step>
SESSION_PROFILE=''
session_outdated() {
  local name=$1 card=$2 phase=build sep=$'\x1f' c p kind hash
  SESSION_PROFILE=''
  ! write_up_step "$3" || phase=write-up
  if [ "$SESSION_ROWS_READ" != "$name" ]; then
    SESSION_ROWS='' SESSION_ROWS_READ=$name
    if have_sqlite && [ -f "$STORE" ]; then
      SESSION_ROWS=$(store -separator "$sep" "$STORE" "select s.card, s.phase,
          case when s.phase = 'build' then 'build'
            when (select h.next || case when exists (select 1 from handoffs a
                  where a.space = h.space and a.card = h.card and a.id > h.id
                    and a.step = 'breakdown' and a.status = 'done' and a.next = 'start') then ' approved' else '' end
                from handoffs h where h.space = s.space and h.card = s.card and h.step = 'new'
                order by h.id desc limit 1) = 'research' then 'research'
            else 'write-up' end,
          s.profile
        from sessions s where s.space = $(sql_str "$name") and s.profile is not null
          and s.id = (select max(n.id) from sessions n
            where n.space = s.space and n.card = s.card and n.phase = s.phase);") || SESSION_ROWS=''
    fi
  fi
  while IFS=$sep read -r c p kind hash; do
    [ "$c" = "$card" ] && [ "$p" = "$phase" ] && [ -n "$hash" ] || continue
    case $kind in
      build) kind=$BUILD_PROFILE ;;
      research) kind=$RESEARCH_PROFILE ;;
      *) kind=$CARD_PROFILE ;;
    esac
    profile_now "$kind"
    [ -n "$PROFILE_NOW" ] && [ "$PROFILE_NOW" != "$hash" ] || return 1
    SESSION_PROFILE=$kind
    return 0
  done <<< "$SESSION_ROWS"
  return 1
}

# Whether the store has the sessions table. A store made before sessions were
# recorded has none until an agent is started, and reading never makes it. It
# fails with 2 when the store cannot be read at all.
store_has_sessions() {
  local n
  [ -e "$STORE" ] || return 1
  n=$(store "$STORE" "select count(*) from sqlite_master where type = 'table' and name = 'sessions';") || return 2
  [ "$n" = 1 ]
}

# Print a card's sessions, oldest first, a line each: when it was started,
# its phase, its harness and its session ID, which is empty for a harness
# other than claude, with SESSION_SEP between them. It prints nothing for a
# card with none, with no store, and for a store with no sessions table, and
# it makes neither. It fails only when the store cannot be read.
#   card_sessions <space> <card>
card_sessions() {
  local rc=0
  have_sqlite || return 0
  store_has_sessions || rc=$?
  case $rc in
    0) ;;
    1) return 0 ;;
    *) return 1 ;;
  esac
  store -separator "$SESSION_SEP" "$STORE" "select at, phase, harness, coalesce(session, '') from sessions
    where space = $(sql_str "$1") and card = $(sql_str "$2") order by id;"
}

# Print the newest of a card's sessions, as card_sessions prints it, or the
# newest of one phase when $3 names it: the build agent started last, or the
# write-up agent. Nothing for a card with none, and it fails as card_sessions
# does.
#   newest_session <space> <card> [<phase>]
newest_session() {
  local rows at phase harness session found=''
  rows=$(card_sessions "$1" "$2") || return 1
  while IFS=$SESSION_SEP read -r at phase harness session; do
    [ -n "$at" ] || continue
    [ -z "${3:-}" ] || [ "$phase" = "$3" ] || continue
    found=$at$SESSION_SEP$phase$SESSION_SEP$harness$SESSION_SEP$session
  done <<< "$rows"
  [ -z "$found" ] || printf '%s\n' "$found"
}

# Print the path of a session's transcript, <session ID>.jsonl in one of the
# folders under TRANSCRIPTS, or fail when Claude Code keeps none. Those
# folders' names start with a -, so each is looked in by its whole path.
#   session_transcript <session ID>
session_transcript() {
  local f
  [ -n "${1:-}" ] || return 1
  for f in "$TRANSCRIPTS"/*/"$1.jsonl"; do
    [ -f "$f" ] || continue
    printf '%s\n' "$f"
    return 0
  done
  return 1
}
