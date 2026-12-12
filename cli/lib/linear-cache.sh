# The short-lived cache of Linear's answers. Sourced by cli/ocnus.

# The views ask Linear the same questions on their own timers: the Herdr card
# list, the Dashboard, Needs you and the web page each run `task ls`, and
# the Shipped section asks for the titles of the day's cards (digest_titles,
# in digest.sh). Each answer would cost one of the saved key's requests. So
# the questions they repeat are asked through linear_ask_cached, which keeps
# Linear's answer on the machine for LINEAR_CACHE_LIFE seconds, or
# OCNUS_LINEAR_CACHE's, and serves it to every command that asks the same
# question until then. A process that finds no answer takes a lock for the
# question and asks, and the others that ask meanwhile wait for its answer,
# so that `task ls --all`, which lists the spaces side by side, asks once
# for a team two spaces share.
#
# An answer is never older than a change ocnus made: linear_post (linear.sh)
# empties the cache before and after it sends any mutation, and an answer
# whose question was sent before such a change is not kept. `linear read`,
# `linear section`'s read-back and every read made before a change ask
# linear_ask, which never reads the cache.

# How long an answer is served, in seconds, when OCNUS_LINEAR_CACHE does not
# say. A change made in Linear itself shows in the views within this, their
# longest refresh (60 seconds) and LINEAR_WAIT: two minutes in all, which
# test/linear-limit.sh checks.
LINEAR_CACHE_LIFE=40
# How often, in seconds, a process waiting on another's answer looks for it.
LINEAR_CACHE_LOOK=0.1

# How long, in minutes, an answer no command has asked for again stays in
# the folder before it is removed.
LINEAR_CACHE_KEEP=60

# The cache's folder: an answer to each question, a lock for each question
# being asked, and the generation, which each clearing changes.
#   linear_cache_dir
linear_cache_dir() { printf '%s' "$ENT_HOME/linear/cache"; }

# How long an answer is served, in seconds: OCNUS_LINEAR_CACHE, when it is
# a number, else LINEAR_CACHE_LIFE. 0 asks Linear every time.
#   linear_cache_life
linear_cache_life() {
  local life=${OCNUS_LINEAR_CACHE:-}
  case $life in
    '' | *[!0123456789]* | ??????*) printf '%s' "$LINEAR_CACHE_LIFE" ;;
    *) printf '%s' $((10#$life)) ;;
  esac
}

# The cache's generation: a word each clearing writes anew, or nothing before
# the first. An answer is kept only when the generation is the same once it
# comes as when its question was sent.
#   linear_cache_generation
linear_cache_generation() {
  local word=''
  { IFS= read -r word < "$(linear_cache_dir)/generation"; } 2>/dev/null || word=''
  printf '%s' "$word"
}

# Empty the cache, as linear_post does before and after it sends a mutation:
# write a new generation, so that no answer to a question sent before it is
# kept, then remove every answer. A cache that cannot be changed stops
# nothing. A worktree's copy that may only read (GUARDED, in guard.sh)
# leaves it as it is, as it leaves the rest of the machine. It always
# returns 0.
#   linear_cache_clear
linear_cache_clear() {
  local dir new=''
  [ "${GUARDED:-0}" != 1 ] || return 0
  dir=$(linear_cache_dir)
  # Made when it is not there yet, so that a question being asked as it is
  # made finds the generation changed.
  mkdir -p "$dir" 2>/dev/null || return 0
  # The word is the name mktemp makes, which no other file has as it is
  # made: $$ and $RANDOM are the same in two subshells of one process under
  # bash 3.2, so two clearings could write the same word.
  if new=$(mktemp "$dir/generation.XXXXXXXX" 2>/dev/null); then
    { printf '%s\n' "${new##*/}" > "$new" && mv -f "$new" "$dir/generation"; } 2>/dev/null ||
      rm -f "$new" 2>/dev/null || true
  fi
  rm -f "$dir"/*.answer 2>/dev/null || true
}

# Print the answer kept in the file given when it is still served: its first
# line is when its question was sent, in seconds since the epoch, and the
# rest is Linear's data. Fail, printing nothing, for an answer as old as the
# life given or older, one from a time still to come, or none.
#   linear_cache_served <the answer's file> <life, in seconds>
linear_cache_served() {
  local file=$1 life=$2 sent='' data='' now
  { IFS= read -r sent && IFS= read -r data; } 2>/dev/null < "$file" || return 1
  case $sent in '' | *[!0123456789]*) return 1 ;; esac
  [ -n "$data" ] || return 1
  now=$(date +%s)
  [ "$sent" -le "$now" ] && [ $((now - sent)) -lt "$life" ] || return 1
  printf '%s' "$data"
}

# Ask Linear as linear_ask does, and keep its answer for the question in the
# file given, unless the cache was cleared while it was being asked: the
# generation is read before the question is sent, and the answer is kept
# only while it is the same, read again once the answer is in place, so that
# a clearing that comes between the two still removes it.
#   linear_cache_ask <the answer's file> <key> <query> [<variables>]
linear_cache_ask() {
  local file=$1 before='' sent='' data='' new=''
  shift
  before=$(linear_cache_generation)
  sent=$(date +%s)
  data=$(linear_ask "$@") || exit 1
  # Written beside the answer, under a name of its own, then moved into
  # place whole, so that a reader never finds half an answer.
  if [ "$(linear_cache_generation)" = "$before" ] && new=$(mktemp "$file.XXXXXXXX" 2>/dev/null) &&
    { printf '%s\n%s\n' "$sent" "$data" > "$new" && mv -f "$new" "$file"; } 2>/dev/null; then
    [ "$(linear_cache_generation)" = "$before" ] || rm -f "$file" 2>/dev/null || true
    # Answers to questions no command has asked again for a while, such as
    # a page of a list that has since grown, and any file a process that
    # ended as it wrote one left behind.
    find "${file%/*}" \( -name '*.answer*' -o -name 'generation.*' \) -mmin +"$LINEAR_CACHE_KEEP" \
      -exec rm -f {} + 2>/dev/null || true
  else
    [ -z "$new" ] || rm -f "$new" 2>/dev/null || true
  fi
  printf '%s' "$data"
}

# Ask Linear one thing, as linear_ask does, through the cache: print the
# answer kept for the same question, with the same key and variables, while
# it is younger than linear_cache_life, or else ask Linear and keep its
# answer. Only one process asks each question at a time: it holds the
# question's lock, a link that names when it was taken, while it asks, and
# the others wait for its answer, up to LINEAR_WAIT, then ask themselves. A
# lock older than LINEAR_WAIT, which curl has given up on by then, is taken
# as left behind.
# With a life of 0, in a worktree's copy that may only read (GUARDED, in
# guard.sh), or with no cache folder, it asks as linear_ask does.
#   linear_ask_cached <key> <query> [<the query's variables, as JSON>]
linear_ask_cached() {
  local key=$1 query=$2 vars=${3:-} life dir id file lock at='' start now code=0
  [ -n "$vars" ] || vars='{}'
  life=$(linear_cache_life)
  dir=$(linear_cache_dir)
  if [ "$life" = 0 ] || [ "${GUARDED:-0}" = 1 ] || ! mkdir -p "$dir" 2>/dev/null; then
    linear_ask "$@"
    return
  fi
  # The key is in the question's name, so that another key never gets its
  # answer, and is hashed with the rest, so that it is never written.
  id=$(printf '%s\n%s\n%s' "$key" "$query" "$vars" | shasum -a 256 2>/dev/null) || id=''
  id=${id%% *}
  case $id in
    ????????????????????????????????????????????????????????????????) ;;
    *) linear_ask "$@"; return ;;
  esac
  file=$dir/$id.answer
  lock=$dir/$id.lock
  start=$(date +%s)
  while :; do
    ! linear_cache_served "$file" "$life" || return 0
    # A symbolic link is made whole or not at all, and names the time it was
    # taken, so that a lock is never seen without it.
    now=$(date +%s)
    if ln -s "$now" "$lock" 2>/dev/null; then
      # The lock goes however the asking ends, a Ctrl-C or a kill while it
      # waits on Linear too: the EXIT trap is its subshell's own, and bash
      # runs it when a signal ends the subshell, as linear_post's does for
      # its headers file. A lock left behind would hold every other ask of
      # the question for LINEAR_WAIT.
      # shellcheck disable=SC2064
      (trap "rm -f $(sh_quote "$lock")" EXIT; linear_cache_ask "$file" "$@") || code=$?
      rm -f "$lock" 2>/dev/null || true
      return "$code"
    fi
    # No lock there, though none could be made: the folder cannot be
    # written, something else is in the lock's place, or the lock was let go
    # just now, when its answer is in place. Else ask without it, rather
    # than try again with no end.
    if ! at=$(readlink "$lock" 2>/dev/null); then
      ! linear_cache_served "$file" "$life" || return 0
      break
    fi
    # Left behind by a process that ended while it asked. Every way round
    # the loop that does not end it waits below, until LINEAR_WAIT has
    # passed, so that a lock that cannot be removed never spins it.
    case $at in '' | *[!0123456789]*) at=0 ;; esac
    [ $((now - at)) -le "$LINEAR_WAIT" ] || rm -f "$lock" 2>/dev/null || true
    [ $((now - start)) -lt "$LINEAR_WAIT" ] || break
    sleep "$LINEAR_CACHE_LOOK"
  done
  linear_cache_ask "$file" "$@"
}
