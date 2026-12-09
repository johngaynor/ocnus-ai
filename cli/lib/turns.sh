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
# <time> <terminal>", with the time in whole seconds since 1970 and the
# herdr-core terminal the agent runs in, from the HC_TERMINAL_ID that Claude
# Code's hooks see as the agent does:
#   go    SessionStart, UserPromptSubmit and PreToolUse: a session starts, a
#         prompt starts a turn, or a tool is called in one, as a turn that
#         starts without a prompt does
#   stop  Stop and StopFailure: the turn has ended, or ended on an error
# Claude Code fires Stop as the turn ends, whatever shell is left running:
# LAB-448's host marks have it 9 seconds after the agent's question.
#
# The turn of the agent in a terminal of the card's tab has ended when the
# file says stop, written from that terminal, at or after the time of the
# card's latest hand-off in the store, and no earlier than hc says that
# terminal's status last changed: that agent ended a turn after it recorded
# where the card is, and has taken no prompt and called no tool since, and no
# other program has started in the terminal since. The merge ocnus's watch
# records is not counted as that hand-off: no turn of the agent's follows it,
# and the watch records it before it ends the agent. `task close` then reads
# that terminal, which hc says is working, as idle (close_doing, in close.sh),
# so the close that parks a card goes on to its /exit as it does once hc says
# idle. So does every reader of a card's tab (card_seen, in agents.sh) while
# the card waits on its agent's question or on the pull request below, as a
# parked card does: ocnus's watch on the merges records the merge of such a
# card and finishes its task, ending the agent with /exit (merges.sh), and
# `task log`, the card list, the stack pass, `task answer`, `task resume` and
# `task restart` read it as idle too. A card under way on a step is read as hc
# says, since its agent may have ended its turn to wait for a command it
# started in the background, and Claude Code begins its next turn once that
# command ends. The file speaks for the one terminal it names, so another
# agent in the same tab, which wrote no stop of its own, is waited for, and so
# is a session started in that terminal since without the hooks, as with a
# plain `claude --resume`, which changes the terminal's status after the stop.
# A session started before the hooks were given, or with another harness, has
# no file, so it is waited for as before, and so is one whose file says go,
# whose stop is older than that hand-off, or that cannot be read.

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

# Whether the agent in the terminal $4 of the card $2 of the space $1, in the
# phase $3, has ended its turn since the card's latest hand-off, but for the
# merge ocnus's watch recorded: its turn file says stop, written from that
# terminal, at or after the time of that hand-off in the store, and, given
# $5, when hc says the terminal's status last changed, in milliseconds since
# 1970, at or after that second too. The times in the file and the store are
# whole seconds, the hand-off's cut to the second it was recorded in, so a
# stop in that same second counts. It has not without the store, a hand-off
# or the file, with a file that names no terminal or another one, or with
# one that says anything else. With waits as $6, it has only while that
# hand-off is a wait, as the hand-offs that park a card are (handoff_park,
# in handoff.sh): a question, needs-human, or the pr step's wait for the
# pull request below, pr waiting. card_seen asks so (agents.sh): an agent
# under way on a step may end its turn while a command it started in the
# background runs, and Claude Code begins its next turn once that command
# ends, so its turn has not ended for good.
#   turn_over <space> <card ID, in upper case> <write-up | build> <terminal> [<ms>] [waits]
turn_over() {
  local file mark='' at='' term='' since ms=${5:-}
  valid_name "$1" && [[ $2 =~ $CARD_RE ]] && [ -n "$4" ] || return 1
  case $3 in write-up | build) ;; *) return 1 ;; esac
  file=$TURNS_DIR/$1/$2.$3
  [ -f "$file" ] || return 1
  read -r mark at term 2>/dev/null < "$file" || [ -n "$mark" ] || return 1
  [ "$mark" = stop ] && [ "$term" = "$4" ] || return 1
  case $at in '' | *[!0123456789]*) return 1 ;; esac
  case $ms in
    '') ;;
    *[!0123456789]*) return 1 ;;
    *) [ "$at" -ge "$((ms / 1000))" ] || return 1 ;;
  esac
  have_sqlite && [ -f "$STORE" ] || return 1
  # The card's latest hand-off, but for the merge ocnus's watch recorded:
  # pr done with merged next, and the human's answer it recorded just before
  # it, in the same statement (merge_record, in merges.sh).
  # With waits, whether that hand-off is a wait, 1 or 0, after its time.
  since=$(store "$STORE" "select cast(strftime('%s', h.at) as integer)
      || ' ' || (h.status = 'needs-human' or (h.step = 'pr' and h.status = 'waiting')) from handoffs h
    where h.space = $(sql_str "$1") and h.card = $(sql_str "$2")
      and not exists (select 1 from handoffs m where m.space = h.space and m.card = h.card
        and m.step = 'pr' and m.status = 'done' and m.next = 'merged' and m.at = h.at
        and (m.id = h.id or (m.id = h.id + 1 and h.step = 'pr' and h.status = 'answered')))
    order by h.id desc limit 1;") || return 1
  [ "${6:-}" != waits ] || [ "${since#* }" = 1 ] || return 1
  since=${since%% *}
  case $since in '' | *[!0123456789]*) return 1 ;; esac
  [ "$at" -ge "$since" ]
}
