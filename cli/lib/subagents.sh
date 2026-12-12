# The subagent hooks: how ocnus tells that a card's agent has ended its turn
# to wait on a subagent it runs in the background, such as the review step's
# defect pass, and which subagents run. Sourced by cli/ocnus.
#
# Claude Code tells hc that its terminal is working for as long as a
# background subagent its session started still runs, even once the agent
# has ended its turn, so the card reads as Working, and nothing says that it
# only waits. The turn file (turns.sh) cannot tell either: a background
# subagent's tool calls fire the session's PreToolUse hook too, which writes
# go there.
#
# So every claude that `task new`, `task build`, `task resume` and `task
# restart` start gets Claude Code hooks that run cli/agent-mark, given with
# --settings= by profile_args (task.sh), beside the turn hooks, always on.
# They write the card's folder for its phase, subagents/<space>/<card>.<phase>
# in ocnus's folder, the phase being write-up or build as profile_args gets
# it, a research card's session being a write-up one:
#   SessionStart, as a session starts or is continued: clear, which removes
#       every record of a subagent, since none of an earlier session runs on,
#       then go
#   UserPromptSubmit: go, in the folder's turn file
#   Stop and StopFailure: stop, in the turn file
#   SubagentStart: start, which writes agent.<id>, one line, "<type> <time>
#       <terminal>", the subagent's type, such as ocnus-defects
#   SubagentStop: end, which removes agent.<id>
# The turn file is one line, "<mark> <time> <terminal>", as turn-mark's is,
# but marks the agent's own turn alone: Claude Code fires no UserPromptSubmit
# or Stop for a subagent. Each time is in whole seconds since 1970, and each
# terminal the herdr-core terminal the agent runs in, from HC_TERMINAL_ID.
#
# The agent in a terminal of the card's tab waits on its subagents when the
# folder's turn file says its turn has ended, as turn_file_over reads it
# (turns.sh): stop, written from that terminal, at or after the card's
# latest hand-off and no earlier than hc says the terminal's status last
# changed; and the folder holds a record of a subagent started from that
# terminal. `task log` then gives the card the state delegating (card_agent,
# in agents.sh) while hc says the agent is working. A session started before
# the hooks were given, or with another harness, writes no folder, so its
# card shows as it did, and so does one with no record left: Working while
# hc says working, and Stuck once its turn has ended.

SUBAGENTS_DIR=$ENT_HOME/subagents

# The settings, as one line of JSON for claude's --settings=, that give the
# agent of the card $2 of the space $1 in the phase $3 the subagent hooks:
# each runs cli/agent-mark with its mark and the card's folder for that
# phase, each path quoted for the shell that runs it. The folder is made
# here, as agent-mark makes none. It is put together without jq, as
# turn_hooks is (turns.sh). It fails for a space or a card that could not be
# part of a command, for a phase that is neither write-up nor build, when
# perl, which runs the hook, is not there, and when the folder cannot be
# made.
#   subagent_hooks <space> <card ID, in upper case> <write-up | build>
subagent_hooks() {
  local space=$1 card=$2 phase=$3 dir mark clear go stop start end
  valid_name "$space" && [[ $card =~ $CARD_RE ]] || return 1
  case $phase in write-up | build) ;; *) return 1 ;; esac
  command -v perl >/dev/null 2>&1 || return 1
  dir=$SUBAGENTS_DIR/$space/$card.$phase
  mkdir -p "$dir" 2>/dev/null || return 1
  mark=$(sh_quote "$REPO/cli/agent-mark") dir=$(sh_quote "$dir")
  clear=$(json_str "$mark clear $dir") go=$(json_str "$mark go $dir") stop=$(json_str "$mark stop $dir")
  start=$(json_str "$mark start $dir") end=$(json_str "$mark end $dir")
  printf '{"hooks":{"SessionStart":[{"matcher":"startup|resume","hooks":[{"type":"command","command":"%s"},{"type":"command","command":"%s"}]}],"UserPromptSubmit":[{"hooks":[{"type":"command","command":"%s"}]}],"Stop":[{"hooks":[{"type":"command","command":"%s"}]}],"StopFailure":[{"hooks":[{"type":"command","command":"%s"}]}],"SubagentStart":[{"hooks":[{"type":"command","command":"%s"}]}],"SubagentStop":[{"hooks":[{"type":"command","command":"%s"}]}]}}' \
    "$clear" "$go" "$go" "$stop" "$stop" "$start" "$end"
}

# Whether the agent in the terminal $4 of the card $2 of the space $1, in the
# phase $3, has ended its turn to wait on subagents it runs: the card's
# folder has a record of a subagent started from that terminal, and its turn
# file says the turn has ended, as turn_file_over reads it (turns.sh), given
# $5, when hc says the terminal's status last changed, in milliseconds since
# 1970. SUBAGENTS_TYPES is then the types of those subagents, each once, in
# the order they started, with ×<count> after one that runs more than once,
# a comma between, as "ocnus-defects ×2, general-purpose", and SUBAGENTS_SECS
# the seconds since the first of them started. A record that is not a type
# and a time is passed over. The records are read before the turn file,
# which asks the store, so that a card with none asks nothing more.
#   subagents_seen <space> <card ID, in upper case> <write-up | build> <terminal> [<ms>]
SUBAGENTS_TYPES='' SUBAGENTS_SECS=0
subagents_seen() {
  local dir f type at term rest first='' n=0 i now types=() counts=() lines=''
  SUBAGENTS_TYPES='' SUBAGENTS_SECS=0
  valid_name "$1" && [[ $2 =~ $CARD_RE ]] && [ -n "$4" ] || return 1
  case $3 in write-up | build) ;; *) return 1 ;; esac
  dir=$SUBAGENTS_DIR/$1/$2.$3
  [ -d "$dir" ] || return 1
  # Each record from that terminal, as "<time> <type>", to be put in the
  # order they started.
  for f in "$dir"/agent.*; do
    [ -f "$f" ] || continue
    type='' at='' term='' rest=''
    read -r type at term rest 2>/dev/null < "$f" || [ -n "$type" ] || continue
    [ "$term" = "$4" ] && [ -n "$type" ] || continue
    case $at in '' | *[!0123456789]*) continue ;; esac
    lines="$lines$at $type"$'\n'
  done
  [ -n "$lines" ] || return 1
  turn_file_over "$dir/turn" "$1" "$2" "$4" "${5:-}" || return 1
  while read -r at type; do
    [ -n "$type" ] || continue
    [ -n "$first" ] || first=$at
    i=0
    while [ "$i" -lt "$n" ] && [ "${types[$i]}" != "$type" ]; do i=$((i + 1)); done
    if [ "$i" -lt "$n" ]; then
      counts[i]=$((counts[i] + 1))
    else
      types[n]=$type counts[n]=1
      n=$((n + 1))
    fi
  done <<< "$(printf '%s' "$lines" | LC_ALL=C sort -n -k1,1 -k2,2)"
  i=0
  while [ "$i" -lt "$n" ]; do
    SUBAGENTS_TYPES=$SUBAGENTS_TYPES${SUBAGENTS_TYPES:+, }${types[$i]}
    [ "${counts[$i]}" = 1 ] || SUBAGENTS_TYPES="$SUBAGENTS_TYPES ×${counts[$i]}"
    i=$((i + 1))
  done
  now=$(date +%s)
  SUBAGENTS_SECS=$((now - first))
  [ "$SUBAGENTS_SECS" -ge 0 ] || SUBAGENTS_SECS=0
}

# Whether the agent in the terminal $4 of the card $2 of the space $1, in the
# phase $3, is overdue: it has ended its turn to wait on subagents it runs,
# as subagents_seen reads it, given $5 as there, and the first of them has
# run for AGENT_DELEGATE_LIMIT seconds or more, as when one has hung
# (card_agent, in agents.sh). A close takes such an agent's turn for ended
# (close_doing_in, in close.sh), though hc says it is working, and the
# subagent's tool calls keep the turn hooks' file at go, for as long as it
# hangs.
#   subagents_overdue <space> <card ID, in upper case> <write-up | build> <terminal> [<ms>]
subagents_overdue() {
  subagents_seen "$@" && [ "$SUBAGENTS_SECS" -ge "$AGENT_DELEGATE_LIMIT" ]
}

# Whether a subagent the agent in the terminal $4 of the card $2 of the
# space $1 started, in the phase $3, runs, whatever its turn file says: the
# card's folder holds a record of a subagent started from that terminal,
# one the agent waits on in the foreground, within its turn, or in the
# background. An agent that waits on one is never hung (hang_state, in
# retry.sh), however long it runs.
#   subagents_running <space> <card ID, in upper case> <write-up | build> <terminal>
subagents_running() {
  local f type='' at='' term='' rest=''
  valid_name "$1" && [[ $2 =~ $CARD_RE ]] && [ -n "$4" ] || return 1
  case $3 in write-up | build) ;; *) return 1 ;; esac
  for f in "$SUBAGENTS_DIR/$1/$2.$3"/agent.*; do
    [ -f "$f" ] || continue
    type='' at='' term='' rest=''
    read -r type at term rest 2>/dev/null < "$f" || [ -n "$type" ] || continue
    [ "$term" != "$4" ] || return 0
  done
  return 1
}
