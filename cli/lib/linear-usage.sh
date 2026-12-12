# The count of Linear's requests. Sourced by cli/ocnus.

# Several things ask Linear with the one saved key at once: the views on
# their timers, ocnus's watch, the chats and each card's agent. Linear
# allows the key so many requests an hour, so linear_post (linear.sh) adds
# a line to the request log for each request it sends, naming who sent it
# and with which command, and `linear usage` adds up the last hour of it.
#
# Who sent it is OCNUS_CALLER, which each caller names itself with:
# agent:<card> for a card's agent (profile_args, in task.sh), chat:<kind>
# for a chat (brainstorm_args, in brainstorm.sh) and watch for ocnus's watch
# (task_merges, in merges.sh), or other when it is not set. The command is
# OCNUS_COMMAND, the first two words of the ocnus command line, which
# cli/ocnus sets before it runs the command.

# The request log: a line for each request sent to Linear, its values
# between tabs: when, in seconds since the epoch, the caller, the command,
# the HTTP status, and the requests Linear's headers said were left and when
# they reset, in seconds since the epoch, each empty when the headers did
# not say.
#   linear_requests_file
linear_requests_file() { printf '%s' "$ENT_HOME/linear/requests"; }

# How many lines the log may pass before it is trimmed, and what a trim
# keeps: the lines of the last day, and of those the newest
# LINEAR_REQUESTS_KEPT. Linear allows a key 2500 requests an hour, so the
# lines kept always hold the last hour, and the next trim is some 2000
# requests away, however busy the day.
LINEAR_REQUESTS_MOST=5000
LINEAR_REQUESTS_KEPT=3000
LINEAR_REQUESTS_DAY=86400
# The longest a caller or a command is written, in characters, so that each
# line is short enough to go on whole with one write.
LINEAR_REQUESTS_WORD=64
# The hour `linear usage` adds up, in seconds.
LINEAR_USAGE_HOUR=3600
LINEAR_USAGE_USAGE='usage: ocnus linear usage [--json]'

# A caller or a command as the log writes it: tabs, line ends and other
# control characters as spaces, and cut to LINEAR_REQUESTS_WORD characters,
# or other when it is empty.
#   linear_request_word <word>
linear_request_word() {
  local word=${1//[[:cntrl:]]/ }
  word=${word:0:$LINEAR_REQUESTS_WORD}
  printf '%s' "${word:-other}"
}

# Add a line to the request log for a request Linear answered, with the
# HTTP status it gave and its headers, as curl's --dump-header saved them,
# in a file that may be empty or gone. The line goes on with one write to a
# file opened to append, so two processes cannot mix their lines. A log that
# cannot be written loses the line and stops nothing. It always returns 0.
#   linear_request_log <HTTP status> <the headers' file>
linear_request_log() {
  local status=$1 file=$2 caller='' command='' line='' name='' value='' left='' reset='' f=''
  case $status in '' | *[!0-9]*) status=- ;; esac
  caller=$(linear_request_word "${OCNUS_CALLER:-}")
  command=$(linear_request_word "${OCNUS_COMMAND:-}")
  # The names in lower case, as HTTP/2 sends them and HTTP/1.1 need not.
  while IFS= read -r line || [ -n "$line" ]; do
    line=${line%$'\r'}
    case $line in *:*) ;; *) continue ;; esac
    name=${line%%:*}
    value=${line#*:}
    value=${value//[[:space:]]/}
    case $value in '' | *[!0-9]* | ????????????????*) continue ;; esac
    case $name in
      x-ratelimit-requests-remaining) left=$value ;;
      x-ratelimit-requests-reset) reset=$(linear_limit_seconds "$value") ;;
    esac
  done < <(tr '[:upper:]' '[:lower:]' < "$file" 2>/dev/null || true)
  f=$(linear_requests_file)
  printf -v line '%s\t%s\t%s\t%s\t%s\t%s\n' "$(date +%s)" "$caller" "$command" "$status" "$left" "$reset"
  { mkdir -p "${f%/*}" && printf '%s' "$line" >> "$f"; } 2>/dev/null || return 0
  linear_requests_trim
  return 0
}

# Trim the request log once it has passed LINEAR_REQUESTS_MOST lines, to
# what LINEAR_REQUESTS_KEPT says, under a lock, a folder beside it, which
# one process at a time can make: another that finds it there leaves the
# trim to the one that made it. A lock left over a minute, as by a process
# killed while it trimmed, is taken for gone. A line another process adds
# while the trim runs may be lost, which costs the count one request.
#   linear_requests_trim
linear_requests_trim() {
  local f='' n='' lock='' cut=''
  f=$(linear_requests_file)
  n=$(wc -l < "$f" 2>/dev/null) || return 0
  n=${n//[[:space:]]/}
  [ "${n:-0}" -gt "$LINEAR_REQUESTS_MOST" ] || return 0
  lock=$f.lock
  [ -z "$(find "$lock" -maxdepth 0 -mmin +1 2>/dev/null)" ] || rmdir "$lock" 2>/dev/null || true
  mkdir "$lock" 2>/dev/null || return 0
  cut=$(( $(date +%s) - LINEAR_REQUESTS_DAY ))
  { awk -F '\t' -v cut="$cut" '$1 + 0 >= cut' "$f" | tail -n "$LINEAR_REQUESTS_KEPT" > "$f.new.$$" &&
    mv -f "$f.new.$$" "$f"; } 2>/dev/null || rm -f "$f.new.$$" 2>/dev/null || true
  rmdir "$lock" 2>/dev/null || true
}

# A time, in seconds since the epoch, in the machine's own zone, as HH:MM,
# rounded up to the minute, as linear_limit_said says the reset.
#   linear_usage_clock <time>
linear_usage_clock() {
  jq -nr --argjson t "$1" '(($t + 59) / 60 | floor) * 60 | localtime | strftime("%H:%M")' 2>/dev/null
}

# `linear usage [--json]`: how many requests ocnus sent Linear with the
# saved key over the last hour, by caller and by command, each list with the
# most first, the total, the requests left and when they reset, as the
# newest line that says so gives them, and when Linear's rate limit holds
# ocnus until, while it does (linear_limited_until, in linear-limit.sh). It
# reads the request log alone, asks Linear nothing and changes nothing, so
# a worktree's copy runs it (guard.sh).
#   linear_usage [--json]
linear_usage() {
  local json=0 now='' since='' held='' f='' out='' total='' left='' reset='' n='' name=''
  case $# in
    0) ;;
    1) [ "$1" = --json ] || die "$LINEAR_USAGE_USAGE"; json=1 ;;
    *) die "$LINEAR_USAGE_USAGE" ;;
  esac
  command -v jq >/dev/null 2>&1 || die "jq is not installed, and ocnus needs it to add up the Linear requests. Install it, then run this again."
  now=$(date +%s)
  since=$((now - LINEAR_USAGE_HOUR))
  held=$(linear_limited_until)
  f=$(linear_requests_file)
  [ -f "$f" ] || f=/dev/null
  # A line that is not of the log's form is left out, as one cut short.
  out=$(jq -Rn --argjson since "$since" --argjson held "${held:-null}" '
    def num: if . == null or . == "" then null else (tonumber? // null) end;
    [inputs | split("\t") | select(length >= 4)
      | {at: (.[0] | num), caller: .[1], command: .[2], left: (.[4] | num), reset: (.[5] | num)}
      | select(.at != null and .at > $since)] as $lines
    | ([$lines[] | select(.left != null)] | last) as $newest
    | {since: $since, total: ($lines | length),
       callers: ($lines | group_by(.caller) | map({caller: .[0].caller, requests: length})
         | sort_by(-.requests, .caller)),
       commands: ($lines | group_by(.command) | map({command: .[0].command, requests: length})
         | sort_by(-.requests, .command)),
       remaining: ($newest.left // null), resets: ($newest.reset // null),
       limited_until: $held}' < "$f") ||
    die "could not read the Linear request log, $(linear_requests_file)."
  if [ "$json" = 1 ]; then
    printf '%s\n' "$out"
    return 0
  fi
  total=$(jq -r '.total' <<< "$out")
  if [ "$total" = 0 ]; then
    say "No Linear requests in the last hour, with the saved key."
  else
    say "$total Linear request$([ "$total" = 1 ] || printf s) in the last hour, with the saved key."
    say ""
    say "By caller:"
    jq -r '.callers[] | "\(.requests)\t\(.caller)"' <<< "$out" | while IFS=$'\t' read -r n name; do
      printf '  %6s  %s\n' "$n" "$name"
    done
    say ""
    say "By command:"
    jq -r '.commands[] | "\(.requests)\t\(.command)"' <<< "$out" | while IFS=$'\t' read -r n name; do
      printf '  %6s  %s\n' "$n" "$name"
    done
  fi
  left=$(jq -r '.remaining // empty' <<< "$out")
  reset=$(jq -r '.resets // empty' <<< "$out")
  if [ -n "$left" ]; then
    say ""
    if [ -n "$reset" ] && [ "$reset" -gt "$now" ]; then
      say "Linear said $left were left at the last request, until $(linear_usage_clock "$reset")."
    else
      say "Linear said $left were left at the last request."
    fi
  fi
  if [ -n "$held" ]; then
    say ""
    say "$(linear_limit_said "$held")"
  fi
}
