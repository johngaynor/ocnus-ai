# Linear's rate limit. Sourced by cli/ocnus.

# Linear allows the saved key so many requests an hour, and refuses every
# request once they are used up, until the hour resets. Every command,
# view and agent on the machine asks with the one key, so once Linear
# refuses one, it refuses them all. linear_post (linear.sh) notes until when
# in the limit file, says that the limit was reached and when it resets, and
# sends Linear nothing more until then, so that each command says the same
# at once rather than asking again for another refusal. Once the time has
# passed, the next command asks Linear again, so the views and ocnus's watch,
# which ask on their own timers, carry on by themselves.

# The file that notes until when Linear limits the key: one line, that time
# in seconds since the epoch.
#   linear_limit_file
linear_limit_file() { printf '%s' "$ENT_HOME/linear/limited"; }

# How long to hold, in seconds, when Linear's answer gives no time it resets:
# a minute.
LINEAR_LIMIT_WAIT=60
# The longest hold, in seconds, that a time Linear gives, or a note, is taken
# for: two hours. Linear's window is an hour, so a time further away, as from
# a clock set back since the note was made, is no time to wait for.
LINEAR_LIMIT_MOST=7200

# Print until when Linear limits the key, in seconds since the epoch, while
# that time is still to come. Print nothing once it has passed, with no
# note, or with a note that cannot be read or is further away than
# LINEAR_LIMIT_MOST. It always returns 0.
#   linear_limited_until
linear_limited_until() {
  local at='' now
  { read -r at < "$(linear_limit_file)"; } 2>/dev/null || at=''
  case $at in '' | *[!0-9]* | 0* | ????????????*) return 0 ;; esac
  now=$(date +%s)
  [ "$at" -le "$now" ] || [ "$at" -gt $((now + LINEAR_LIMIT_MOST)) ] || printf '%s' "$at"
}

# What ocnus says while Linear limits the key until the time given, in
# seconds since the epoch: that time in the machine's own zone, as HH:MM,
# rounded up to the minute, so that it is never said to have reset before it
# has. jq turns it into local time, as it does on macOS and Linux alike.
#   linear_limit_said <time>
linear_limit_said() {
  local shown
  shown=$(jq -nr --argjson t "$1" '(($t + 59) / 60 | floor) * 60 | localtime | strftime("%H:%M")' 2>/dev/null) || shown=''
  printf "Linear's rate limit was reached, and it resets at %s." "${shown:-a time ocnus could not work out}"
}

# Whether Linear's answer is its refusal for the rate limit: HTTP status 429,
# or an error whose code is RATELIMITED, at any status.
#   linear_limit_answer <HTTP status> <the answer>
linear_limit_answer() {
  [ "$1" != 429 ] || return 0
  case $2 in *RATELIMITED*) ;; *) return 1 ;; esac
  [ "$(printf '%s' "$2" | jq -r 'any(.errors[]?; (.extensions? // {} | .code?) == "RATELIMITED")' 2>/dev/null)" = true ]
}

# A time Linear's headers give, in milliseconds since the epoch, as its
# X-RateLimit-*-Reset do, or in seconds, in seconds, rounded up.
#   linear_limit_seconds <time>
linear_limit_seconds() {
  if [ "$1" -gt 100000000000 ]; then printf '%s' $(( ($1 + 999) / 1000 )); else printf '%s' "$1"; fi
}

# Note that Linear limits the key, until the time its headers give, and
# print that time, in seconds since the epoch. The time is the first of
# these that applies: X-RateLimit-Requests-Reset when no request remains,
# X-RateLimit-Complexity-Reset when no complexity remains, now and
# Retry-After's seconds, else now and LINEAR_LIMIT_WAIT. A time that has
# passed, or that is further away than LINEAR_LIMIT_MOST, is taken as none.
# The headers are as curl's --dump-header saved them, in a file that may be
# empty or gone. A note that cannot be written still gives the time.
#   linear_limit_hold <the headers' file>
linear_limit_hold() {
  local file=$1 now line name value at='' f
  local requests_left='' requests_reset='' complexity_left='' complexity_reset='' retry=''
  now=$(date +%s)
  # The names in lower case, as HTTP/2 sends them and HTTP/1.1 need not.
  while IFS= read -r line || [ -n "$line" ]; do
    line=${line%$'\r'}
    case $line in *:*) ;; *) continue ;; esac
    name=${line%%:*}
    value=${line#*:}
    value=${value//[[:space:]]/}
    case $value in '' | *[!0-9]* | ????????????????*) continue ;; esac
    case $name in
      x-ratelimit-requests-remaining) requests_left=$value ;;
      x-ratelimit-requests-reset) requests_reset=$value ;;
      x-ratelimit-complexity-remaining) complexity_left=$value ;;
      x-ratelimit-complexity-reset) complexity_reset=$value ;;
      retry-after) retry=$value ;;
    esac
  done < <(tr '[:upper:]' '[:lower:]' < "$file" 2>/dev/null || true)
  if [ "$requests_left" = 0 ] && [ -n "$requests_reset" ]; then at=$(linear_limit_seconds "$requests_reset")
  elif [ "$complexity_left" = 0 ] && [ -n "$complexity_reset" ]; then at=$(linear_limit_seconds "$complexity_reset")
  elif [ -n "$retry" ]; then at=$((now + retry))
  fi
  if [ -z "$at" ] || [ "$at" -le "$now" ] || [ "$at" -gt $((now + LINEAR_LIMIT_MOST)) ]; then
    at=$((now + LINEAR_LIMIT_WAIT))
  fi
  f=$(linear_limit_file)
  { mkdir -p "${f%/*}" && printf '%s\n' "$at" > "$f.new.$$" && mv -f "$f.new.$$" "$f"; } 2>/dev/null ||
    rm -f "$f.new.$$" 2>/dev/null || true
  printf '%s' "$at"
}
