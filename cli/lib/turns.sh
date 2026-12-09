# The turn hooks: how ocnus tells that an agent's turn has ended, whatever
# hc says. Sourced by cli/ocnus.
#
# Claude Code tells hc that its terminal is working for as long as a
# background shell its session started still runs, even once the agent has
# ended its turn. So a card whose agent asked the human, then ended its turn
# with such a shell left running, read as working for good, and the close
# that parks it waited for that turn for ever (close.sh).
#
# So every claude that `task new`, `task build`, `task resume` and `task
# restart` start gets Claude Code hooks that write where its turn is, given
# with --settings= by profile_args (task.sh), beside the permission and
# rules hooks, always on. The hook is cli/turn-mark, a perl script, as
# cli/host-mark is, since one runs before each tool call. It writes the turn
# file of the card's phase, turns/<space>/<card>.<phase> in ocnus's folder,
# the phase being write-up or build as profile_args gets it, a research
# card's session being a write-up one. The file is one line, "<mark>
# <time>", with the time in whole seconds since 1970:
#   go    SessionStart, UserPromptSubmit and PreToolUse: a session starts, a
#         prompt starts a turn, or a tool is called in one, as a turn that
#         starts without a prompt does
#   stop  Stop and StopFailure: the turn has ended, or ended on an error
# Claude Code fires Stop as the turn ends, whatever shell is left running:
# LAB-448's host marks have it 9 seconds after the agent's question.
#
# The turn has ended when the file says stop at or after the time of the
# card's latest hand-off in the store: the agent ended a turn after it
# recorded where the card is, and has taken no prompt and called no tool
# since. `task close` then reads a terminal that hc says is working as idle
# (close_doing, in close.sh), so the close that parks a card goes on to its
# /exit as it does once hc says idle. A session started before the hooks
# were given, or with another harness, has no file, so it is waited for as
# before, and so is one whose file says go, whose stop is older than that
# hand-off, or that cannot be read.

TURNS_DIR=$ENT_HOME/turns

# The settings, as one line of JSON for claude's --settings=, that give the
# agent of the card $2 of the space $1 in the phase $3 the turn hooks: each
# runs cli/turn-mark with its mark and the card's turn file for that phase,
# each path quoted for the shell that runs it. The space's folder of turn
# files is made here, as turn-mark makes none. It is put together without
# jq, as ask_hooks is (asks.sh). It fails for a space or a card that could
# not be part of a command, for a phase that is neither write-up nor build,
# when perl, which runs the hook, is not there, and when the folder cannot
# be made.
#   turn_hooks <space> <card ID, in upper case> <write-up | build>
turn_hooks() {
  local space=$1 card=$2 phase=$3 dir go stop
  valid_name "$space" && [[ $card =~ $CARD_RE ]] || return 1
  case $phase in write-up | build) ;; *) return 1 ;; esac
  command -v perl >/dev/null 2>&1 || return 1
  dir=$TURNS_DIR/$space
  mkdir -p "$dir" 2>/dev/null || return 1
  go=$(json_str "$(sh_quote "$REPO/cli/turn-mark") go $(sh_quote "$dir/$card.$phase")")
  stop=$(json_str "$(sh_quote "$REPO/cli/turn-mark") stop $(sh_quote "$dir/$card.$phase")")
  printf '{"hooks":{"SessionStart":[{"hooks":[{"type":"command","command":"%s"}]}],"UserPromptSubmit":[{"hooks":[{"type":"command","command":"%s"}]}],"PreToolUse":[{"matcher":"*","hooks":[{"type":"command","command":"%s"}]}],"Stop":[{"hooks":[{"type":"command","command":"%s"}]}],"StopFailure":[{"hooks":[{"type":"command","command":"%s"}]}]}}' \
    "$go" "$go" "$go" "$stop" "$stop"
}

# Whether the agent of the card $2 of the space $1 in the phase $3 has ended
# its turn since the card's latest hand-off: its turn file says stop, at or
# after the time of that hand-off in the store. Both times are in whole
# seconds, and the hand-off's is cut to the second it was recorded in, so a
# stop in that same second counts. It has not without the store, a hand-off
# or the file, or with a file that says anything else.
#   turn_over <space> <card ID, in upper case> <write-up | build>
turn_over() {
  local file mark='' at='' since
  valid_name "$1" && [[ $2 =~ $CARD_RE ]] || return 1
  case $3 in write-up | build) ;; *) return 1 ;; esac
  file=$TURNS_DIR/$1/$2.$3
  [ -f "$file" ] || return 1
  read -r mark at 2>/dev/null < "$file" || [ -n "$mark" ] || return 1
  [ "$mark" = stop ] || return 1
  case $at in '' | *[!0123456789]*) return 1 ;; esac
  have_sqlite && [ -f "$STORE" ] || return 1
  since=$(store "$STORE" "select cast(strftime('%s', at) as integer) from handoffs
    where space = $(sql_str "$1") and card = $(sql_str "$2") order by id desc limit 1;") || return 1
  case $since in '' | *[!0123456789]*) return 1 ;; esac
  [ "$at" -ge "$since" ]
}
