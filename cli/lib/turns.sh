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
#   start SessionStart as a session starts, is resumed or is cleared: it has
#         taken no prompt and called no tool yet
#   go    UserPromptSubmit, and SessionStart as a session is compacted,
#         which may be in the middle of a turn: a prompt starts a turn
#   pre   PreToolUse: a tool is called in a turn, as a turn that starts
#         without a prompt does. turn-mark writes the file go, as for a
#         prompt, so every reader here reads it so, and adds a line to
#         <file>.tools beside it, "pre <time> <terminal>"
#   post  PostToolUse and PostToolUseFailure: a tool has ended, or failed.
#         turn-mark adds "post <time> <terminal>" to <file>.tools, and
#         leaves the turn file as it was
#   batch PostToolBatch: every tool call of a batch has ended, failed or
#         been denied, and the model is called again. turn-mark writes the
#         file go, as for pre, and adds "batch <time> <terminal>" to
#         <file>.tools, but for a subagent's batch, since the main thread's
#         tools may still run then
#   stop  Stop: the turn has ended
#   fail  StopFailure: the turn has ended on an API error. turn-mark writes
#         the file stop, as for Stop, so every reader here reads it so, and
#         beside it <file>.error, the error's type, its time and the
#         terminal, which ocnus's watch reads to retry the agent (retry.sh).
#         A stop removes it, and the count of retries, <file>.retries.
# Claude Code fires Stop as the turn ends, whatever shell is left running:
# LAB-448's host marks have it 9 seconds after the agent's question.
# start, go, stop and fail remove <file>.tools: no tool of the session's runs
# as it starts, as it takes a prompt, or once its turn has ended. A tool of a
# terminal runs while that terminal's pre lines there outnumber its post lines,
# counted in order and never below none, as the host marks count them
# (HOST_MARKS_AWK, in host.sh), so that tools called side by side count each,
# whichever ends first. A batch line of the terminal's sets its count back to
# none, since a call that a hook, a rule or the human denies gets no post. That
# tells an agent waiting on a long command, a test run or a subagent in the
# foreground from one whose call to the model has stopped, which `task log`
# shows as hung (hang_state, in retry.sh).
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
#
# Herdr may report no status at all for such an agent, as LAB-467's did once
# its session was resumed in its tab with no prompt: its tab showed Claude
# Code idle, but hc said nothing, so it read as a program whose doing is not
# known, and `task answer`, `task restart` and `task close` refused it. So
# the agent in a terminal of the card's tab is at rest (turn_rest) when hc
# reports no status for that terminal, a program other than its shell is in
# its foreground, that program's command line, as hc gives it, carries the
# card's turn hooks for the phase, its Stop hook writing the card's turn
# file, and that file says stop or start, written from that terminal at or
# after the time of the card's latest hand-off. card_seen (agents.sh) and
# close_doing (close.sh) read such a terminal as idle, so the card is
# answered, restarted and closed as one whose agent reports idle. card_seen
# counts a stop only while the card waits on its agent's question or on the
# pull request below, as it reads an agent hc says is working, since a card
# under way on a step may have ended its turn to wait for a background
# command; a start, a session that has taken no prompt since it began, it
# counts whatever the step. Anything
# else stays not known: a program whose command line lacks those hooks, as
# an editor or a command the human runs in the tab, a claude given another
# card's or the other phase's, or a file that says go, or whose mark is
# older than that hand-off. An answer typed into such an agent counts as
# taken once its file says go, written from that terminal since it was sent
# (turn_went), since hc says nothing of its turn either.

TURNS_DIR=$ENT_HOME/turns

# The settings, as one line of JSON for claude's --settings=, that give the
# agent of the card $2 of the space $1 in the phase $3 the turn hooks: each
# runs cli/turn-mark with its mark and the card's turn file for that phase,
# each path quoted for the shell that runs it. SessionStart has two, by Claude
# Code's matcher for why the session starts: start as it starts, is resumed or
# is cleared, and go as it is compacted. PreToolUse runs pre, and PostToolUse
# and PostToolUseFailure post, each on every tool, matcher *, as the host marks
# have them (host_hooks, in host.sh), and PostToolBatch, on every batch, batch.
# Stop runs stop, and StopFailure, a turn that ended on an API error, fail,
# with no matcher, so that every type of error Claude Code has, or adds later,
# runs it. The space's folder of turn files is made here, as turn-mark makes
# none. It is put together without jq, as ask_hooks is (asks.sh). It fails for
# a space or a card that could not be part of a command, for a phase that is
# neither write-up nor build, when perl, which runs the hook, is not there, and
# when the folder cannot be made.
#   turn_hooks <space> <card ID, in upper case> <write-up | build>
turn_hooks() {
  local space=$1 card=$2 phase=$3 dir start go pre post batch stop fail
  valid_name "$space" && [[ $card =~ $CARD_RE ]] || return 1
  case $phase in write-up | build) ;; *) return 1 ;; esac
  command -v perl >/dev/null 2>&1 || return 1
  dir=$TURNS_DIR/$space
  mkdir -p "$dir" 2>/dev/null || return 1
  start=$(json_str "$(sh_quote "$REPO/cli/turn-mark") start $(sh_quote "$dir/$card.$phase")")
  go=$(json_str "$(sh_quote "$REPO/cli/turn-mark") go $(sh_quote "$dir/$card.$phase")")
  pre=$(json_str "$(sh_quote "$REPO/cli/turn-mark") pre $(sh_quote "$dir/$card.$phase")")
  post=$(json_str "$(sh_quote "$REPO/cli/turn-mark") post $(sh_quote "$dir/$card.$phase")")
  batch=$(json_str "$(sh_quote "$REPO/cli/turn-mark") batch $(sh_quote "$dir/$card.$phase")")
  stop=$(json_str "$(sh_quote "$REPO/cli/turn-mark") stop $(sh_quote "$dir/$card.$phase")")
  fail=$(json_str "$(sh_quote "$REPO/cli/turn-mark") fail $(sh_quote "$dir/$card.$phase")")
  printf '{"hooks":{"SessionStart":[{"matcher":"startup|resume|clear","hooks":[{"type":"command","command":"%s"}]},{"matcher":"compact","hooks":[{"type":"command","command":"%s"}]}],"UserPromptSubmit":[{"hooks":[{"type":"command","command":"%s"}]}],"PreToolUse":[{"matcher":"*","hooks":[{"type":"command","command":"%s"}]}],"PostToolUse":[{"matcher":"*","hooks":[{"type":"command","command":"%s"}]}],"PostToolUseFailure":[{"matcher":"*","hooks":[{"type":"command","command":"%s"}]}],"PostToolBatch":[{"hooks":[{"type":"command","command":"%s"}]}],"Stop":[{"hooks":[{"type":"command","command":"%s"}]}],"StopFailure":[{"hooks":[{"type":"command","command":"%s"}]}]}}' \
    "$start" "$go" "$go" "$pre" "$post" "$post" "$batch" "$stop" "$fail"
}

# Whether the agent in the terminal $4 of the card $2 of the space $1, in the
# phase $3, has ended its turn since the card's latest hand-off, but for the
# merge ocnus's watch recorded: its turn file says so, as turn_file_over
# reads it. With waits as $6, it has only while that hand-off is a wait, as
# the hand-offs that park a card are (handoff_park, in handoff.sh): a
# question, needs-human, or the pr step's wait for the pull request below,
# pr waiting, or for its checks, pr checking. card_seen asks so (agents.sh): an agent under way on a step
# may end its turn while a command it started in the background runs, and
# Claude Code begins its next turn once that command ends, so its turn has
# not ended for good.
#   turn_over <space> <card ID, in upper case> <write-up | build> <terminal> [<ms>] [waits]
turn_over() {
  valid_name "$1" && [[ $2 =~ $CARD_RE ]] && [ -n "$4" ] || return 1
  case $3 in write-up | build) ;; *) return 1 ;; esac
  turn_file_over "$TURNS_DIR/$1/$2.$3" "$1" "$2" "$4" "${5:-}" "${6:-}"
}

# Whether the turn file $1, of the card $3 of the space $2, says that the
# agent in the terminal $4 has ended its turn since the card's latest
# hand-off, but for the merge ocnus's watch recorded: it says stop, written
# from that terminal, at or after the time of that hand-off in the store
# (turn_handed),
# and, given $5, when hc says the terminal's status last changed, in
# milliseconds since 1970, at or after that second too. The times in the
# file and the store are whole seconds, the hand-off's cut to the second it
# was recorded in, so a stop in that same second counts. It has not without
# the store, a hand-off or the file, with a file that names no terminal or
# another one, or with one that says anything else. With waits as $6, it
# has only while that hand-off is a wait (turn_over). turn_over reads the
# turn file of turn-mark, and subagents_seen the one agent-mark writes
# (subagents.sh), each one line, "<mark> <time> <terminal>".
#   turn_file_over <file> <space> <card ID, in upper case> <terminal> [<ms>] [waits]
turn_file_over() {
  local file=$1 mark='' at='' term='' ms=${5:-}
  [ -n "$4" ] && [ -f "$file" ] || return 1
  read -r mark at term 2>/dev/null < "$file" || [ -n "$mark" ] || return 1
  [ "$mark" = stop ] && [ "$term" = "$4" ] || return 1
  case $at in '' | *[!0123456789]*) return 1 ;; esac
  case $ms in
    '') ;;
    *[!0123456789]*) return 1 ;;
    *) [ "$at" -ge "$((ms / 1000))" ] || return 1 ;;
  esac
  turn_handed "$2" "$3" "$at" "${6:-}"
}

# Whether the time $3, in whole seconds since 1970, is at or after the time
# of the latest hand-off of the card $2 of the space $1 in the store, cut to
# the second it was recorded in, but for the merge ocnus's watch recorded:
# pr done with merged next, and the human's answer it recorded just before
# it, in the same statement (merge_record, in merges.sh), or the merge
# question it recorded once every check passed, the pr needs-human that comes
# right after the agent's pr checking (merges_ask), whose time is the pr
# checking's then. No turn of the agent's follows those rows, and the watch
# records them while the agent's turn is over. It is not without the store or a hand-off. With waits as $4, it is
# only while that hand-off is a wait, as turn_over says.
#   turn_handed <space> <card ID, in upper case> <seconds> [waits]
turn_handed() {
  local since=''
  have_sqlite && [ -f "$STORE" ] || return 1
  # With waits, whether that hand-off is a wait, 1 or 0, after its time.
  since=$(store "$STORE" "select cast(strftime('%s', h.at) as integer)
      || ' ' || (h.status = 'needs-human' or (h.step = 'pr' and h.status in ('waiting', 'checking'))) from handoffs h
    where h.space = $(sql_str "$1") and h.card = $(sql_str "$2")
      and not exists (select 1 from handoffs m where m.space = h.space and m.card = h.card
        and m.step = 'pr' and m.status = 'done' and m.next = 'merged' and m.at = h.at
        and (m.id = h.id or (m.id = h.id + 1 and h.step = 'pr' and h.status = 'answered')))
      and not (h.step = 'pr' and h.status = 'needs-human' and coalesce((select p.step || ' ' || p.status
        from handoffs p where p.space = h.space and p.card = h.card and p.id < h.id
        order by p.id desc limit 1), '') = 'pr checking')
    order by h.id desc limit 1;") || return 1
  [ "${4:-}" != waits ] || [ "${since#* }" = 1 ] || return 1
  since=${since%% *}
  case $since in '' | *[!0123456789]*) return 1 ;; esac
  [ "$3" -ge "$since" ]
}

# Whether the agent in the terminal $4 of the card $2 of the space $1, in
# the phase $3, is at rest though hc reports no status for it, as the head
# of this file says, from what `hc get --json` said of that terminal, $5:
# hc reports no status, a program other than the terminal's shell is in its
# foreground, one of that program's arguments is a --settings= whose Stop
# hook runs turn-mark with the card's turn file for that phase, and the file
# says stop or start, written from that terminal at or after the time of the
# card's latest hand-off. The hook is looked for as turn_hooks writes it into
# the JSON of --settings=, by the end of turn-mark's path, so that a session
# that another copy of ocnus started counts too. It is not at rest without
# the store, a hand-off, the file, jq or hc's answer. With waits as $6, a
# stop counts only while that hand-off is a wait, as turn_over says: card_seen
# asks so, since an agent under way on a step may end its turn to wait for a
# command it started in the background. A start counts whatever the hand-off
# is: the session has taken no prompt and called no tool since it began.
#   turn_rest <space> <card ID, in upper case> <write-up | build> <terminal> <hc get's answer> [waits]
turn_rest() {
  local file mark='' at='' term='' hook waits=${6:-}
  valid_name "$1" && [[ $2 =~ $CARD_RE ]] && [ -n "$4" ] && [ -n "$5" ] || return 1
  case $3 in write-up | build) ;; *) return 1 ;; esac
  file=$TURNS_DIR/$1/$2.$3
  [ -f "$file" ] || return 1
  read -r mark at term 2>/dev/null < "$file" || [ -n "$mark" ] || return 1
  case $mark in start | stop) ;; *) return 1 ;; esac
  [ "$term" = "$4" ] || return 1
  case $at in '' | *[!0123456789]*) return 1 ;; esac
  [ "$mark" = stop ] || waits=''
  turn_handed "$1" "$2" "$at" "$waits" || return 1
  hook=$(json_str "/cli/turn-mark' stop $(sh_quote "$file")")
  [ "$(printf '%s' "$5" | jq -r --arg hook "$hook" '
    .status == null
    and (.foreground.pid? // null) != null and .foreground.pid != .pid
    and any(.foreground.argv[]? | strings; startswith("--settings=") and contains($hook))' 2>/dev/null)" = true ]
}

# Whether the agent in the terminal $4 of the card $2 of the space $1, in
# the phase $3, has started a turn at or after the time $5, in whole seconds
# since 1970: its turn file says go, written from that terminal then or
# since, as once it takes a prompt typed into it.
#   turn_went <space> <card ID, in upper case> <write-up | build> <terminal> <seconds>
turn_went() {
  local file mark='' at='' term=''
  valid_name "$1" && [[ $2 =~ $CARD_RE ]] && [ -n "$4" ] || return 1
  case $3 in write-up | build) ;; *) return 1 ;; esac
  case $5 in '' | *[!0123456789]*) return 1 ;; esac
  file=$TURNS_DIR/$1/$2.$3
  [ -f "$file" ] || return 1
  read -r mark at term 2>/dev/null < "$file" || [ -n "$mark" ] || return 1
  [ "$mark" = go ] && [ "$term" = "$4" ] || return 1
  case $at in '' | *[!0123456789]*) return 1 ;; esac
  [ "$at" -ge "$5" ]
}

# The line the turn file of the card $2 of the space $1 in the phase $3
# holds now, or nothing when it has none, for turn_moved to tell a mark
# written since from the one there before.
#   turn_line <space> <card ID, in upper case> <write-up | build>
turn_line() {
  local line=''
  valid_name "$1" && [[ $2 =~ $CARD_RE ]] || return 0
  case $3 in write-up | build) ;; *) return 0 ;; esac
  [ -f "$TURNS_DIR/$1/$2.$3" ] || return 0
  read -r line 2>/dev/null < "$TURNS_DIR/$1/$2.$3" || true
  printf '%s' "$line"
}

# Whether the turn file of the card $2 of the space $1 in the phase $3 says
# one of the marks $7 and after, written from the terminal $4 at or after
# the time $5, in whole seconds since 1970, and is no longer the line $6
# that turn_line read before then: go once the agent there has started a
# turn since, and stop once such a turn has ended, even when it started and
# ended between two looks at it. The line before tells a turn that ended in
# the same second as $5, before it, from one that ended since.
#   turn_moved <space> <card ID, in upper case> <write-up | build> <terminal> <seconds> <the line before> <go | stop>...
turn_moved() {
  local line mark='' at='' term='' m
  valid_name "$1" && [[ $2 =~ $CARD_RE ]] && [ -n "$4" ] || return 1
  case $3 in write-up | build) ;; *) return 1 ;; esac
  case $5 in '' | *[!0123456789]*) return 1 ;; esac
  line=$(turn_line "$1" "$2" "$3")
  [ -n "$line" ] && [ "$line" != "$6" ] || return 1
  read -r mark at term <<< "$line"
  [ "$term" = "$4" ] || return 1
  case $at in '' | *[!0123456789]*) return 1 ;; esac
  [ "$at" -ge "$5" ] || return 1
  for m in "${@:7}"; do
    [ "$mark" != "$m" ] || return 0
  done
  return 1
}
