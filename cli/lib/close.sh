# Putting a card's session away: its write-up session once its build phase
# has started or once the human has closed the card, the session of
# the phase the card is in once its agent has asked the human, and, when the
# human closes a card from the card list, that session too, its build
# session once the work has started. Sourced by cli/ocnus.

# Once `task start` has opened a card's build tab, the write-up agent, in the
# tab `task new` named after the card, has nothing left to do. Nor has it
# once `task start` has held the card for a card that blocks it: the card
# waits in Linear, and the chain opens its build tab later (chain.sh). `task
# start` starts `task close` for it (start_close), detached in herdr-core, so that it
# outlives the turn of the agent that ran `task start`. `task close` waits for
# that turn to end, ends the agent's Claude session with /exit, waits for the
# tab's own shell to come back, then closes the tab, as `task finish` closes a
# task's. /exit is sent as a command, without the identity of the terminal
# `task close` runs in (hc_send_command, in common.sh), since hc marks what
# is sent from an agent's terminal, such as a Brainstorm chat's, as a message
# from it, which Claude Code answers in words instead of exiting.
#
# `task close` picks the session by the card's latest hand-off, as `task log`
# picks the tab it looks for the card's agent in (close_kind, and card_seen
# in agents.sh). Until the work starts, that is the tab named after the card.
# From then on it is the build session, in the tab `task start` named after
# the task's folder: `task close` ends the build agent and closes that tab
# the same way, and leaves the task as it is. Its folder, its worktrees and
# its branch stay, for `task finish` or the human, and nothing is recorded,
# nor asked of Linear. By the time the close `task start` started runs, the
# start is recorded and the card is in its build phase, so `task start` has
# it run with --write-up, which keeps it to the tab named after the card.
#
# Nor has a write-up agent once the human has closed its card as done at
# define, plan, breakdown or research, as when other cards have built what
# it asks or when they approved none of what its research found, or told it
# to cancel the card: `task handoff` starts `task close` for it the same way
# once it has recorded that end, done with merged next (CLOSED_STEPS, in
# handoff.sh), whatever its closed line says. Those are write-up steps, so
# the session is the one in the tab named after the card. A researched
# card's, whose latest new row names research next, is the research
# session, for its whole write-up (close_kind): once its agent has exited,
# and before its tab closes, `task close` throws away the task `task new`
# made for its research step to run code in (throw_task_away, in
# finish.sh), or at once when no tab of the card's is open. Any other card
# closed during its write-up has no task, and its session is put away with
# --write-up.
#
# A quick card's build agent, in its task's tab, has nothing left to do once
# its build step has handed the card back for the full write-up, build done
# with define next: the change outgrew the card's short Plan, and the human
# had the card written up fully. `task new`, which the build agent then runs
# to open the write-up tab, starts `task close --task` for the card the same
# way (task.sh). It waits for the build agent's turn to end, ends its session
# with /exit, throws the card's task away, with its worktrees, its branch and
# its folder (discard_task, in finish.sh), then closes the task's tab. The
# approval at the end of the full write-up starts a new task.
#
# An agent that has asked the human, in any phase, waits with nothing to do
# until they answer, so its card is parked: `task handoff` starts `task
# close` for it the same way once it has recorded a needs-human hand-off of
# the agent's (handoff_park, in handoff.sh), for the session of the phase
# the card is in, write-up, research or build, as close_kind picks it. That
# is only for a session ocnus can continue (resume_find, in resume.sh), so
# that `task answer`, `task resume`, ocnus's watch or Herdr can bring it
# back. It leaves the card's task, its worktrees and its branch as they are,
# a researched card's research task among them, since the card has not
# ended, and records
# nothing, so the card stays where it is in Linear. A session brought back
# stays open until it asks again: only a needs-human hand-off parks a card.
#
# The clean exit is what puts the session away in the Claude app too. With
# Remote Control on, Claude Code archives its session in the app's list as it
# exits, when it tears its bridge down. `hc kill` hangs up and then
# escalates, which can skip that, so a live agent is never killed: the tab is
# closed only once every agent in it has exited. The transcript is not
# touched, so the session can still be opened with `claude --resume`.
#
# Claude Code may leave background shells its session started running as it
# exits, so a shell that never ends would run on, with no session left to
# end it. So the processes under the agent are noted before /exit, and once
# it has exited, after its clean exit, each of them that still runs is
# stopped, with TERM, then KILL a few seconds later (end_agent). While such
# a shell runs, Claude Code answers /exit with a dialog that asks to confirm
# the exit, Background work is running, and waits there. So while the agent
# has not exited after /exit, its screen is read, and when it ends with that
# dialog, 1 is pressed once, Exit and stop tasks, which ends the session as
# /exit would (close_exit_dialog). Any other screen, such as another prompt
# or dialog, gets no key, since a key pressed there could answer something
# else. hc says the agent started on /exit while background work runs, and
# while that dialog is up, so a turn begun on /exit is told from the hooks
# that mark the agent's prompts instead (close_went).
#
# The human puts a card's session away themselves with Close, on the card's
# row in the card list's Agents view, once the card is stuck or its agent's
# turn has ended (the list's close, cards_sql in handoff.sh), in its write-up
# phase, for research or in its build phase. Close runs
# `task close --detach`, since Herdr gives a mod's command 10 minutes at most
# and a turn can last longer. It makes the same checks, then puts the session
# away at once when no agent's turn goes on, so that what goes wrong comes
# back to the card list in ocnus's words, or else starts `task close`
# detached, as `task start` does, and returns. While that waits, the list
# says the card is closing (agents_table, in agents.sh).
#
# Only the session's own tab, in the space, is put away: the tab named after
# the card, or, for a build session, each tab named after the task's folder,
# the card in lower case, alone or before a dash. Each of its terminals
# counts by what hc says it is doing (agents.sh reads it the same way):
#   - working, blocked or error: its turn goes on, or waits on a person, so
#     task close waits for it to end, however long that takes, but working
#     counts as idle once the agent's turn has ended since the card's latest
#     hand-off, as the turn hooks tell it (close_doing, and turns.sh), since
#     Claude Code says working while a background shell its session started
#     still runs;
#   - working, with an agent that looks hung, its turn going on with nothing
#     of the card's to wait on and no sign of work for 10 minutes
#     (hang_state, in retry.sh): its turn would never end, so Esc is pressed
#     there to end it, and it gets /exit, as an idle one does (end_agent);
#   - idle or done: its turn has ended, so it gets /exit;
#   - its own shell in the foreground with no status, or finished: no agent
#     runs there, so there is nothing to end;
#   - a program that reports no status, or a terminal hc cannot answer for:
#     what it is doing is not known, so the tab is left open. But the card's
#     own Claude Code that reports no status counts as idle once its turn
#     hooks say it is at rest, and gets /exit: its command line carries the
#     card's turn hooks for the phase, and its turn file says stop or start,
#     written from that terminal since the card's latest hand-off
#     (close_doing, and turn_rest in turns.sh).

# The seconds task close waits for an agent to exit once it has sent /exit,
# checking every second.
CLOSE_EXIT_WAIT=30
# The seconds between checks on an agent that waits on a person, blocked or
# hit an error, since `hc wait` comes back at once for it.
CLOSE_EVERY=5
# The seconds a hung agent is given to end its turn once Esc is pressed in
# its terminal, checking every second, before it gets /exit all the same
# (end_agent).
CLOSE_ESC_WAIT=5
# The seconds the close that parks a card gives hc to type /exit, checking
# every second. hc types a send after about 3 seconds of quiet, but holds it
# back while someone has a draft in the tab's input, as long as a minute
# after their last key, and then types it after what they send: a send still
# held back after this long is stopped, since someone is answering there.
# What they send starts the agent's turn within that quiet, which the check
# every second sees first, and stops the send then (end_agent).
CLOSE_SEND_WAIT=10
# The seconds a process the agent left running is given to end once it has
# been sent TERM, checking every second, before it is sent KILL (close_stop).
CLOSE_STOP_WAIT=3

# jq: what a terminal is doing, as one word, from what `hc get --json` says
# of it: working, blocked, error, idle or done, as its program last
# reported; none for its own shell in the foreground with no status, or a
# finished terminal; unknown for a program that reports no status.
TERMINAL_DOING_DEF='def doing:
  (.status | if type == "object" then .state else null end) as $s
  | if .state == "finished" then "none"
    elif .status == null then
      (if (.foreground.pid? // null) != null and .foreground.pid != .pid then "unknown" else "none" end)
    elif ($s | type) == "string" and ({working: 1, blocked: 1, error: 1, idle: 1, done: 1} | has($s)) then $s
    else "unknown" end;'

# Print what a terminal is doing, as one word, as TERMINAL_DOING_DEF says,
# or unknown for a terminal hc cannot answer for.
#   terminal_doing <terminal>
terminal_doing() {
  local out
  if ! out=$(hc_cmd get "$1" --json 2>/dev/null) || [ -z "$out" ]; then
    printf 'unknown\n'
    return 0
  fi
  printf '%s' "$out" | jq -r "$TERMINAL_DOING_DEF"' doing' 2>/dev/null || printf 'unknown\n'
}

# Print what the agent in the terminal $1 of a card's tab is doing, as
# terminal_doing does, but idle where hc says working once that agent's turn
# has ended since the card's latest hand-off, as the turn file of the card
# $3 of the space $2 in the phase $4 says for that terminal, no earlier than
# hc says its status last changed (turn_over, in turns.sh): Claude Code says
# working for as long as a background shell its session started still runs,
# even once the turn that started it has ended. So it is idle too once that
# agent is overdue, its own turn ended while the first subagent it started
# has run for 30 minutes, as when one has hung (subagents_overdue, in
# subagents.sh): Claude Code says working while it runs, and its tool calls
# write go in that turn file. A terminal that reports no status is idle, not
# unknown, when the card's own agent is at rest there, as its turn hooks say
# (turn_rest, in turns.sh), since Herdr may report no status for it. Another
# terminal of the tab, whose agent wrote no stop of its own, is read as hc
# says. With hung as $5, as `task close` and end_agent give it, a terminal
# hc says is working is hung once its agent looks hung, its turn going on
# with nothing of the card's to wait on and no sign of work for 10 minutes
# (hang_state, in retry.sh): that turn never ends, so a close that waited
# for it would wait for ever. Every other caller reads such an agent as
# working, as before agents were told hung.
#   close_doing <terminal> <space> <card ID, in upper case> <write-up | build> [hung]
close_doing() {
  local out=''
  out=$(hc_cmd get "$1" --json 2>/dev/null) || out=''
  close_doing_in "$out" "$@"
}

# The same, from what `hc get --json` said of the terminal $2, $1, which is
# empty when hc could not answer: end_agent asks hc once, and reads the
# answer for what the agent is doing and for the processes under it too
# (close_procs).
#   close_doing_in <hc get's answer> <terminal> <space> <card ID, in upper case> <write-up | build> [hung]
close_doing_in() {
  local got=$1 out='' doing='' ms=''
  if [ -z "$got" ]; then
    printf 'unknown\n'
    return 0
  fi
  out=$(printf '%s' "$got" | jq -r "$TERMINAL_DOING_DEF"'
    "\(doing) \(.status_ms | if type == "number" and . >= 0 then floor | tostring else "" end)"' 2>/dev/null) ||
    out=unknown
  doing=${out%% *} ms=${out#"$doing"} ms=${ms# }
  [ -n "$doing" ] || doing=unknown
  if [ "$doing" = working ]; then
    if turn_over "$3" "$4" "$5" "$2" "$ms" || subagents_overdue "$3" "$4" "$5" "$2" "$ms"; then
      doing=idle
    elif [ "${6:-}" = hung ]; then
      hang_state "$3" "$4" "$5" "$2" "$ms" "$got"
      # Hung wherever ocnus's watch's tries of it stand.
      [ "$HANG_STATE" = none ] || doing=hung
    fi
  fi
  if [ "$doing" = unknown ] && turn_rest "$3" "$4" "$5" "$2" "$got"; then doing=idle; fi
  printf '%s\n' "$doing"
}

# The phase whose turn file tells whether the agent of a session of the
# kind $1, as close_kind gives it, has ended its turn: build for a build
# session, and write-up for any other, as a researched card's agent is started
# in the write-up phase (profile_args, in task.sh).
#   close_phase <research | write-up | build>
close_phase() { if [ "$1" = build ]; then printf 'build\n'; else printf 'write-up\n'; fi; }

# Send /exit to the terminal $1 as hc itself, in place of this shell, so
# that $! names the hc that waits, and stopping that stops the send, as
# brainstorm_send_exit does for a chat. It goes as a command, without the
# terminal this runs in, as hc_send_command sends one (common.sh). It is
# only for the background:
#   close_send_exit <terminal> &
close_send_exit() {
  without_claude_session
  unset HC_TERMINAL_ID
  if command -v hc >/dev/null 2>&1; then exec hc send "$1" /exit; fi
  exec "$BIN_DIR/hc" send "$1" /exit
}

# Whether the screen $1, as `hc read` prints it, ends with Claude Code's
# dialog that asks to confirm an exit while background work still runs in
# its session, which /exit brings up then:
#
#   ▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔
#     Background work is running
#     The following will stop when you exit:
#
#     shell · <what runs>
#
#     ❯ 1. Exit and stop tasks
#       2. Move to background and exit
#       3. Stay
#
#     Enter to confirm · Esc to cancel
#
# as Claude Code 2.1.330 draws it, with no Move to background and exit when
# agent view is off. Each line is read without the frame characters, the
# cursor mark ❯ and the spaces around them, and a line that holds nothing
# else counts as blank, but a line of the mark alone is an empty prompt, as
# in Claude Code's prompt box. The last line that is not blank must be the
# footer, Enter to confirm · Esc to cancel. Above it come only numbered
# choices and blank lines, 1. Exit and stop tasks among them, and above
# those, before a line of frame characters alone, the line Background work
# is running. So the dialog's text quoted in a transcript, with a prompt box
# or a status line below it, does not match, and nor does another dialog
# with the same footer, such as a permission prompt. The characters are
# taken out as whole strings, with index, since awk in the C locale reads
# bytes, and a bracket class would split a character of several.
#   close_exit_dialog <screen>
close_exit_dialog() {
  [ -n "$1" ] || return 1
  LC_ALL=C awk '
    function cut(s, x,    i) {
      while ((i = index(s, x)) > 0) s = substr(s, 1, i - 1) substr(s, i + length(x))
      return s
    }
    {
      s = $0
      sub(/\r$/, "", s)
      had = s !~ /^[ \t]*$/
      s = cut(cut(cut(cut(cut(cut(cut(s, "▔"), "─"), "│"), "╭"), "╮"), "╰"), "╯")
      mark = index(s, "❯") > 0
      s = cut(s, "❯")
      gsub(/^[ \t]+|[ \t]+$/, "", s)
      # A line of the cursor mark alone is an empty prompt, and a line of
      # frame characters alone is the edge of a block.
      if (s == "" && mark) s = "❯"
      line[NR] = s; edge[NR] = had && s == ""
    }
    END {
      n = NR
      while (n > 0 && line[n] == "") n--
      if (n == 0 || line[n] != "Enter to confirm · Esc to cancel") exit 1
      for (n--; n > 0 && (line[n] == "" || line[n] ~ /^[0-9]+\. /); n--)
        if (line[n] == "1. Exit and stop tasks") exits = 1
      if (!exits) exit 1
      for (; n > 0 && !edge[n] && line[n] != "❯"; n--)
        if (line[n] == "Background work is running") exit 0
      exit 1
    }' <<< "$1"
}

# Press 1 in the terminal $1, which picks Exit and stop tasks in Claude
# Code's exit dialog (close_exit_dialog) wherever its cursor is. It is
# pressed without the terminal this runs in, as hc_send_command sends
# /exit, and prints what hc says, on stderr why it refused the key.
#   close_confirm_exit <terminal>
close_confirm_exit() { (unset HC_TERMINAL_ID; hc_cmd keys "$1" 1); }

# Press Esc in the terminal $1, as typed in it, to end the turn of a hung
# agent there (end_agent).
#   close_press_esc <terminal>
close_press_esc() { (unset HC_TERMINAL_ID; hc_cmd keys "$1" esc); }

# Stop the send close_send_exit runs in the background as the process $1,
# and remove the file $2 that keeps what it says.
#   close_send_stop <process> <file>
close_send_stop() {
  # Bash says a job it killed was terminated on stderr: not this one.
  { kill "$1" || true; wait "$1" || true; } 2>/dev/null
  [ "$2" = /dev/null ] || rm -f "$2"
}

# Every process on the machine, a line each, as close_procs and close_left
# read them: its pid, its parent's pid, its state and when it started, in
# the C locale, so that the start reads the same each time.
close_ps() { LC_ALL=C ps -A -o pid=,ppid=,stat=,lstart= 2>/dev/null; }

# awk: read each line of close_ps into there[pid] and kids[ppid], as
# HOST_WALK reads them (host.sh), up[pid], its parent's pid, and start[pid],
# when it started, its words joined by _. A zombie has ended, so it is left
# out, and so is a line that does not start with two numbers.
CLOSE_PS_READ='
!($1 ~ /^[0-9]+$/ && $2 ~ /^[0-9]+$/) || $3 ~ /^Z/ { next }
{
  s = $4
  for (i = 5; i <= NF; i++) s = s "_" $i
  start[$1] = s; up[$1] = $2; there[$1] = 1; kids[$2] = kids[$2] " " $1
}'

# Print the processes under the agent in a terminal, from what `hc get
# --json` said of it, $1, on one line, each as <pid>=<when it started>, as
# CLOSE_PS_READ reads it: the processes under the one in the terminal's
# foreground, the agent, by their parents' pids in one list of ps's, but
# not the agent itself. The start tells a process from another one given
# its pid once it has ended (close_left). It prints nothing when the
# foreground holds the terminal's own process, or one that is not under it,
# as a pid hc no longer holds, or when ps cannot list them.
#   close_procs <hc get's answer>
close_procs() {
  local ids='' root='' fg='' ps=''
  ids=$(printf '%s' "$1" | jq -r '"\(.pid // "") \(.foreground.pid? // "")"' 2>/dev/null) || return 0
  read -r root fg <<< "$ids" || true
  case $root in '' | *[!0123456789]*) return 0 ;; esac
  case $fg in '' | *[!0123456789]*) return 0 ;; esac
  [ "$fg" != "$root" ] || return 0
  ps=$(close_ps) || return 0
  LC_ALL=C awk -v root="$root" -v fg="$fg" "$CLOSE_PS_READ$HOST_WALK"'
    END {
      p = fg
      while (p != root && (p in up) && n++ < 1000) p = up[p]
      if (p != root) exit
      r[1] = fg
      q = walk(1, r)
      for (i = 1; i < q; i++) out = out (out == "" ? "" : " ") procs[i] "=" start[procs[i]]
      if (out != "") print out
    }' <<< "$ps"
}

# Print the processes $1, each as <pid>=<when it started>, as close_procs
# prints them, that still run, each with the same start, so that a process
# given one of their pids since is not among them, on one line the same way.
# With under as $2, every process under one of them is printed too.
#   close_left <processes> [under]
close_left() {
  local ps=''
  [ -n "$1" ] || return 0
  ps=$(close_ps) || return 0
  LC_ALL=C awk -v noted="$1" -v under="${2:-}" "$CLOSE_PS_READ$HOST_WALK"'
    END {
      m = split(noted, l, " ")
      for (i = 1; i <= m; i++) {
        e = index(l[i], "=")
        p = substr(l[i], 1, e - 1)
        if (e > 1 && (p in there) && start[p] == substr(l[i], e + 1)) r[++n] = p
      }
      if (under != "") q = walk(n, r)
      else for (i = 1; i <= n; i++) procs[q++] = r[i]
      for (i = 0; i < q; i++) out = out (out == "" ? "" : " ") procs[i] "=" start[procs[i]]
      if (out != "") print out
    }' <<< "$ps"
}

# The pids of the processes $1, as close_left prints them, on one line.
#   close_pids <processes>
close_pids() {
  local e out=''
  for e in $1; do out="$out${out:+ }${e%%=*}"; done
  printf '%s\n' "$out"
}

# Stop what the agent in the terminal $1 left running once it has exited:
# each process $2, noted under it before /exit (close_procs), that still
# runs with the start it was noted with, and every process under one of
# those now. Claude Code does not end the background shells its session
# started as it exits, so a shell that never ends, as `tail -f /dev/null`,
# would run on with no session to end it. They get TERM, and those that
# still run CLOSE_STOP_WAIT seconds later get KILL. It says what it stopped,
# and what still runs after KILL, and always returns 0, since the agent has
# exited all the same.
#   close_stop <terminal> <processes>
close_stop() { close_end '  agent     ' "what the session in $1 left running" "$2" || true; }

# Stop the processes $3, each as <pid>=<when it started>, as close_procs
# prints them, that still run with that start, and every process under one
# of those now: TERM, then KILL for those that still run CLOSE_STOP_WAIT
# seconds later. Each line it says starts with $1, and the first names what
# it stops, $2, before their pids. It returns 1 when one still runs after
# KILL, and 0 otherwise, as when none of them ran any more. close_stop ends
# what a session left running once its agent has exited, and `task shells
# --end` one shell a card's agent left running (shells.sh).
#   close_end <what each line starts with> <what it stops> <processes>
close_end() {
  local tag=$1 left='' n=0
  left=$(close_left "$3" under) || left=''
  [ -n "$left" ] || return 0
  say "${tag}stopping $2: $(close_pids "$left")"
  # shellcheck disable=SC2046
  kill -TERM $(close_pids "$left") 2>/dev/null || true
  while :; do
    left=$(close_left "$left") || left=''
    [ -n "$left" ] || return 0
    [ "$n" -lt "$CLOSE_STOP_WAIT" ] || break
    sleep 1
    n=$((n + 1))
  done
  say "${tag}killing what still ran $CLOSE_STOP_WAIT seconds after TERM: $(close_pids "$left")"
  # shellcheck disable=SC2046
  kill -KILL $(close_pids "$left") 2>/dev/null || true
  sleep 1
  left=$(close_left "$left") || left=''
  [ -n "$left" ] || return 0
  say "${tag}still running after KILL, so left as it is: $(close_pids "$left")"
  return 1
}

# Whether a card still waits on the question the close that parks it was
# started for: its latest hand-off is that question, by its id, or the end
# of a card the human closed before it was built, done with merged next at
# one of CLOSED_STEPS (handoff.sh), whose session is put away all the same,
# as the close the end started would have put it away had this one not
# held its name. Anything else, such as the agent's answered or done
# hand-off, a question asked again, or a merge, means the session has moved
# on, and it is not. Without the store, it is not.
#   close_asks <space> <card ID, in upper case> <the question's id>
close_asks() {
  have_sqlite && [ -f "$STORE" ] || return 1
  [ "$(store "$STORE" "select coalesce((select id = $3
      or (status = 'done' and next = 'merged' and step in ($CLOSED_STEPS_SQL))
    from handoffs where space = $(sql_str "$1") and card = $(sql_str "$2") order by id desc limit 1), 0);" 2>/dev/null)" = 1 ]
}

# Whether the close that parks a card is to put its session away now: the
# card still waits on its question (close_asks), and no other `task close`
# of the same session waits in herdr-core, by the name $4 that start_close
# gives it without a question, as the one `task start` starts, the card
# list's Close, or the one a closed card's end starts. That one puts the
# session away, so this one gives way to it, rather than send a second /exit
# into the shell the first leaves. Otherwise CLOSE_WHY says why not.
#   close_wanted <space> <card ID, in upper case> <the question's id> <the other close's name>
CLOSE_WHY=''
close_wanted() {
  if ! close_asks "$1" "$2" "$3"; then
    CLOSE_WHY="$2 no longer waits on its question $3"
    return 1
  fi
  case $(hc_cmd get "$4" --json 2>/dev/null) in
    *'"state":"live"'* | *'"state": "live"'*)
      CLOSE_WHY="another task close, $4, puts $2's session away"
      return 1
      ;;
  esac
  CLOSE_WHY=''
}

# End the agent in a terminal of a card's tab once its turn has ended: wait
# while it works, or waits on a person, then send /exit and wait for its
# shell. It returns 0 once no agent runs there, 2 when what the terminal runs
# is not known, and 1 when the agent did not exit: at once, saying why, when
# hc refused /exit or the agent began a turn on it, as one that took it as a
# message does (close_went), and otherwise once it has not exited
# CLOSE_EXIT_WAIT seconds after it. While it has not exited, and once only,
# its screen is read, and when Claude Code asks there to confirm the exit
# since background work runs in its session (close_exit_dialog), 1 is
# pressed, Exit and stop tasks, and it is given CLOSE_EXIT_WAIT seconds
# again from then; it returns 1 at once, saying why, when hc refuses the
# key. The processes under the agent are noted just before /exit
# (close_procs), and once it has exited, those it left running are stopped
# (close_stop), as a background shell its session started. With nowait, an
# agent
# whose turn goes on is not waited for: it returns 1 at once, and the agent
# is left running. ocnus's watch on the merges passes it (merges.sh), so
# that a pass never waits on a turn, and so does `task close --detach`, which
# leaves such a turn to herdr-core; `task close` alone passes nothing.
#
# The close that parks a card gives the card, its question and the name of
# the session's close without a question too, and the session is put away
# only while the card still waits on that question and no such close waits
# (close_wanted), checked once the turn has ended, just before /exit: an
# answer typed in the tab, or any other turn, is waited for first, and the
# session that took it is left as it is. Its /exit is sent in the
# background, and while hc holds it back, as it does while someone writes in
# the tab, the same is checked every second, with the agent still idle or
# done: once what they send starts its turn, or the card moves on, the send
# is stopped, so that it is never typed after their answer, and so is a
# send still held back after CLOSE_SEND_WAIT seconds. Either way it returns
# 3, with the agent left running.
#
# What the agent is doing is what hc says (terminal_doing), but, given the
# card $4 of the space $3 in the phase $5, idle where hc says working once
# its turn has ended since the card's latest hand-off, or where hc reports no
# status while the card's own agent is at rest there, as the turn hooks tell
# it, or once it is overdue, as the subagent hooks tell it (close_doing).
# Without them, working is working, and no status is not known, as for
# ocnus's watch on the merges (merges.sh).
#
# Given the card, an agent that looks hung, working with nothing of the card's
# to wait on and no sign of work for 10 minutes (hang_state, in retry.sh),
# would never end its turn. So Esc is pressed in its terminal, once, to end
# that turn, and the agent is read again: once it is idle or done, or is still
# working CLOSE_ESC_WAIT seconds after Esc, it gets /exit, as an agent whose
# turn has ended does, nowait or not. Working after Esc is the hung agent still
# ending its turn, though it no longer looks hung, since Claude Code writes Esc
# into its transcript, a sign of work: it is not waited for, nor left running,
# and the send of /exit with a question's id goes on while it is working, so
# long as it has taken no prompt and called no tool since /exit was sent. It
# returns 1 at once, saying why, when hc refuses the key.
#   end_agent <terminal> [nowait] [<space> <card ID, in upper case> <write-up | build> [<the question's id> <the other close's name>]]
end_agent() {
  local t=$1 nowait=${2:-} space=${3:-} card=${4:-} phase=${5:-} asked=${6:-} other=${7:-} doing='' said=0 n=0 sender='' sent=0 gone=0 out='' kept=''
  local seen='' noted='' screen='' pressed=0 sent_at='' prompts='' before='' escaped=0 waited=0
  while :; do
    # What hc says of the terminal, read once for what the agent is doing
    # and, once its turn has ended, for the processes under it.
    seen=$(hc_cmd get "$t" --json 2>/dev/null) || seen=''
    doing=$(close_doing_in "$seen" "$t" "$space" "$card" "$phase" hung)
    # Once Esc has been pressed, working is the hung agent still ending its
    # turn: Esc is written into its transcript, so it no longer looks hung.
    [ "$escaped" = 0 ] || [ "$doing" != working ] || doing=hung
    case $doing in
      hung)
        if [ "$escaped" = 0 ]; then
          say "  agent     $t looks hung, its turn going on with no sign of work: pressing Esc to end it"
          if ! out=$(close_press_esc "$t" 2>&1); then
            out=$(hc_reason "$out")
            say "  agent     could not press Esc in $t${out:+ ($out)}, so it is left running"
            return 1
          fi
          escaped=1
          continue
        fi
        # Esc has been pressed: the agent is given a few seconds to end its
        # turn, then put away as one whose turn has ended.
        [ "$waited" -lt "$CLOSE_ESC_WAIT" ] || break
        sleep 1
        waited=$((waited + 1))
        ;;
      working | blocked | error)
        if [ "$nowait" = nowait ]; then
          say "  agent     $t is $doing, so it is left running"
          return 1
        fi
        [ "$said" = 1 ] || say "  agent     $t is $doing: waiting for its turn to end"
        said=1
        # It comes back when the turn ends, and every so often while it goes on.
        hc_cmd wait "$t" >/dev/null 2>&1 || sleep "$CLOSE_EVERY"
        case $doing in blocked | error) sleep "$CLOSE_EVERY" ;; esac
        ;;
      idle | done) break ;;
      none) return 0 ;;
      *)
        say "  agent     $t runs a program that reports no status, or that hc cannot answer for, so it is left running. Look in its tab."
        return 2
        ;;
    esac
  done
  # Before /exit, while the agent still runs, what runs under it, so that
  # what it leaves running once it has exited is stopped (close_stop).
  noted=$(close_procs "$seen") || noted=''
  if [ -n "$asked" ]; then
    close_wanted "$space" "$card" "$asked" "$other" || {
      say "  agent     $CLOSE_WHY, so the session in $t is left as it is"
      return 3
    }
    say "  agent     ending the session in $t with /exit"
    # What hc says of the send, kept in a file, since it runs in the
    # background.
    kept=$(mktemp) || kept=/dev/null
    prompts=$(close_prompts "$space" "$card" "$phase") before=$(close_line "$prompts") sent_at=$(date +%s)
    close_send_exit "$t" >"$kept" 2>&1 &
    sender=$!
    while kill -0 "$sender" 2>/dev/null; do
      if [ "$n" -ge "$CLOSE_SEND_WAIT" ]; then
        close_send_stop "$sender" "$kept"
        say "  agent     hc still held /exit back after $CLOSE_SEND_WAIT seconds, as it does while someone writes in $t, so the session there is left as it is"
        return 3
      fi
      sleep 1
      n=$((n + 1))
      # Once hc's send has ended, /exit is typed.
      kill -0 "$sender" 2>/dev/null || break
      doing=$(close_doing "$t" "$space" "$card" "$phase")
      case $doing in
        none)
          # The agent has exited, so nothing more is to be typed.
          close_send_stop "$sender" "$kept"
          gone=1
          break
          ;;
        idle | done)
          if close_wanted "$space" "$card" "$asked" "$other"; then continue; fi
          close_send_stop "$sender" "$kept"
          say "  agent     $CLOSE_WHY while hc held /exit back, so the session in $t is left as it is"
          return 3
          ;;
        working)
          # The hung agent Esc was pressed for, still ending its turn, so long
          # as its turn hooks have written no go from it since /exit was sent,
          # as an answer it took or a tool it called meanwhile would
          # (close_went).
          if [ "$escaped" = 1 ] && ! close_went "$t" "$prompts" "$before" "$sent_at" ''; then continue; fi
          ;;
      esac
      close_send_stop "$sender" "$kept"
      say "  agent     $t is $doing while hc held /exit back, as once someone sends something there, so the session there is left as it is"
      return 3
    done
    sent=0
    if [ "$gone" = 0 ]; then
      wait "$sender" || sent=$?
      out=$(cat "$kept" 2>/dev/null) || out=''
      [ "$kept" = /dev/null ] || rm -f "$kept"
    fi
    n=0
    if [ "$sent" != 0 ]; then
      out=$(hc_reason "$out")
      say "  agent     could not send /exit to $t${out:+ ($out)}, so it is left running"
      return 1
    fi
  else
    say "  agent     ending the session in $t with /exit"
    # Sent as a command (hc_send_command), so that it is read as one whatever
    # terminal this runs in.
    prompts=$(close_prompts "$space" "$card" "$phase") before=$(close_line "$prompts") sent_at=$(date +%s)
    if ! out=$(hc_send_command "$t" /exit 2>&1); then
      out=$(hc_reason "$out")
      say "  agent     could not send /exit to $t${out:+ ($out)}, so it is left running"
      return 1
    fi
  fi
  # An agent that read /exit as the command exits without a turn, and one
  # that took it as a message answers it, and will not exit however long it
  # is waited for. A turn on /exit is told from the card's file that marks
  # its agent's prompts (close_prompts): go, written from this terminal since
  # /exit was sent, as its hooks write it once the agent takes a prompt
  # (close_went). hc's started is no sign of one when there is such a file:
  # hc says the agent started on /exit while a background shell or subagent
  # its session started still runs, and while Claude Code's "Background work
  # is running" dialog is up, though it read /exit as the command. Without
  # one, as for a session started before the hooks or given no card, started
  # is all there is to go by.
  if close_went "$t" "$prompts" "$before" "$sent_at" "$out"; then
    say "  agent     $t took /exit as a message, not as the command, and began a turn on it, so it is left running"
    return 1
  fi
  while :; do
    if [ "$(terminal_doing "$t")" = none ]; then
      close_stop "$t" "$noted"
      return 0
    fi
    if [ -n "$prompts" ] && close_went "$t" "$prompts" "$before" "$sent_at" ''; then
      say "  agent     $t took /exit as a message, not as the command, and began a turn on it, so it is left running"
      return 1
    fi
    # Claude Code asks to confirm the exit while background work runs in
    # its session: 1 picks Exit and stop tasks, once, and the agent is given
    # its CLOSE_EXIT_WAIT seconds again from then. Any other screen, or one
    # hc cannot read, gets no key.
    if [ "$pressed" = 0 ]; then
      screen=$(hc_cmd read "$t" 2>/dev/null) || screen=''
      if close_exit_dialog "$screen"; then
        say "  agent     $t asks to confirm the exit, as background work still runs there: chose Exit and stop tasks"
        if ! out=$(close_confirm_exit "$t" 2>&1); then
          out=$(hc_reason "$out")
          say "  agent     could not press 1 in $t${out:+ ($out)}, so it is left running"
          return 1
        fi
        pressed=1
        n=0
        continue
      fi
    fi
    if [ "$n" -ge "$CLOSE_EXIT_WAIT" ]; then
      say "  agent     $t did not exit within $CLOSE_EXIT_WAIT seconds of /exit, so it is left running"
      return 1
    fi
    sleep 1
    n=$((n + 1))
  done
}

# The file that marks the prompts of the agent of the card $2 of the space $1
# in the phase $3, or nothing when it has none: the turn file of its
# subagent hooks, which says go only as the agent takes a prompt
# (subagents.sh), when it is there, or else the turn file of its turn hooks,
# which a background subagent's tool calls write go into too (turns.sh). A
# session started before the hooks, or given no card, has neither.
#   close_prompts <space> <card ID, in upper case> <write-up | build>
close_prompts() {
  valid_name "$1" && [[ $2 =~ $CARD_RE ]] || return 0
  case $3 in write-up | build) ;; *) return 0 ;; esac
  if [ -f "$SUBAGENTS_DIR/$1/$2.$3/turn" ]; then
    printf '%s\n' "$SUBAGENTS_DIR/$1/$2.$3/turn"
  elif [ -f "$TURNS_DIR/$1/$2.$3" ]; then
    printf '%s\n' "$TURNS_DIR/$1/$2.$3"
  fi
}

# The line the file $1 holds now, as "<mark> <time> <terminal>", or nothing
# when there is no such file or it is empty.
#   close_line <file>
close_line() {
  local line=''
  [ -n "$1" ] && [ -f "$1" ] || return 0
  { read -r line || true; } < "$1" 2>/dev/null || true
  printf '%s' "$line"
}

# Whether the agent in the terminal $1 began a turn on the /exit sent to it
# in the second $4, in whole seconds since 1970. Given the file $2 that
# marks its prompts (close_prompts), which held the line $3 just before
# /exit was sent: it holds another line now, which says go, written from
# that terminal in that second or since. The line before tells a go written
# since from one written earlier in the same second, as by a turn that ended
# with no stop after its go. Without such a file, what hc said of the send,
# $5, says it started.
#   close_went <terminal> <file> <the line before> <seconds> <what hc said of the send>
close_went() {
  local line='' mark='' at='' term=''
  if [ -n "$2" ]; then
    line=$(close_line "$2")
    [ -n "$line" ] && [ "$line" != "$3" ] || return 1
    read -r mark at term <<< "$line"
    [ "$mark" = go ] && [ "$term" = "$1" ] || return 1
    case $at in '' | *[!0123456789]*) return 1 ;; esac
    [ "$at" -ge "$4" ]
    return
  fi
  case $5 in *'"started":true'* | *'"started": true'*) return 0 ;; esac
  return 1
}

# Which session of a card `task close` puts away, as one word. It is build
# for a card in its build phase: its latest hand-off's step is one that has
# its agent in its task's tab, as `task log` looks for it there (card_seen
# and write_up_step, in agents.sh). Until then, with no hand-off recorded,
# or with write-up as $3, as `task close --write-up` gives it, it is the
# session in the tab named after the card: research for a researched card,
# whose latest start, the new row `task new` recorded, names research next,
# from its research step until its approval, breakdown done with start next,
# which throws its research task away (handoff.sh), and write-up for any
# other card, a researched card once approved among them, or when the store
# cannot be read.
#   close_kind <space> <card ID, in upper case> [write-up]
close_kind() {
  local pin=${3:-} step='' next=''
  if have_sqlite && [ -f "$STORE" ]; then
    if [ "$pin" != write-up ]; then
      step=$(store "$STORE" "select step from handoffs where space = $(sql_str "$1") and card = $(sql_str "$2")
        order by id desc limit 1;") || step=''
      if [ -n "$step" ] && ! write_up_step "$step"; then
        printf 'build\n'
        return 0
      fi
    fi
    next=$(store "$STORE" "select coalesce(n.next, '') || case when exists (select 1 from handoffs a
        where a.space = n.space and a.card = n.card and a.id > n.id
          and a.step = 'breakdown' and a.status = 'done' and a.next = 'start') then ' approved' else '' end
      from handoffs n where n.space = $(sql_str "$1") and n.card = $(sql_str "$2") and n.step = 'new'
      order by n.id desc limit 1;") || next=''
  fi
  if [ "$next" = research ]; then printf 'research\n'; else printf 'write-up\n'; fi
}

# Whether a card is researched: its latest start, the new row `task new`
# recorded, names research next, as at its approval, which throws its
# research task away, though close_kind names its session write-up from
# then on. Without the store, it is not.
#   card_researched <space> <card ID, in upper case>
card_researched() {
  have_sqlite && [ -f "$STORE" ] || return 1
  [ "$(store "$STORE" "select next from handoffs where space = $(sql_str "$1") and card = $(sql_str "$2")
    and step = 'new' order by id desc limit 1;" 2>/dev/null)" = research ]
}

# Whether a card was closed before it was built: its latest hand-off is
# done with merged next at one of CLOSED_STEPS, define, plan, breakdown or
# research, which the agent records once the human has closed the card, and
# after which nothing more is recorded of it (store_handoff). For a
# researched card, that is when its research task goes. Without the store,
# it was not.
#   research_ended <space> <card ID, in upper case>
research_ended() {
  have_sqlite && [ -f "$STORE" ] || return 1
  [ "$(store "$STORE" "select coalesce((select step in ($CLOSED_STEPS_SQL) and status = 'done' and next = 'merged'
    from handoffs where space = $(sql_str "$1") and card = $(sql_str "$2") order by id desc limit 1), 0);" 2>/dev/null)" = 1 ]
}

# Whether a card's build step has handed it back for the full write-up: the
# latest of its build phase's rows, start, refresh, build, review or pr, is
# build done, with define next, which `task handoff` records only for a
# quick card (handoff.sh). The rows of the full write-up that follows, new
# among them, leave it so, and the start of the task its approval makes ends
# it. With latest, the card's latest row of all has to be that one, as when
# `task new` is run right after it. Without the store, it has not.
#   handed_back <space> <card ID, in upper case> [latest]
handed_back() {
  local steps="and step in ('start', 'refresh', 'build', 'review', 'pr')"
  have_sqlite && [ -f "$STORE" ] || return 1
  [ "${3:-}" != latest ] || steps=''
  [ "$(store "$STORE" "select coalesce((select step = 'build' and status = 'done' and next = 'define'
    from handoffs where space = $(sql_str "$1") and card = $(sql_str "$2") $steps order by id desc limit 1), 0);" 2>/dev/null)" = 1 ]
}

# What `task close --task` says when a card's task was not thrown away
# whole, after discard_task has said why.
DISCARD_LEFT='the task was left as said above. Look at what is there, then finish that work another way or remove the task yourself (see guide/tasks/task-finish.md).'

# `task close --task`: put away the build session of a quick card that its
# build step handed back for the full write-up, and throw its task away. It
# is only for such a card (handed_back): any other card's task holds work
# its pull requests are to come from, so it is refused, with nothing changed.
# The task's tab is the one named after the task's folder, as `task start`
# named it. Before any agent is ended, it checks that the task can be thrown
# away (discard_task, with --check), that it does not run in the tab itself,
# where it would wait on its own turn, and that no program in the tab
# reports no status, but the card's own build agent at rest there, as its
# turn hooks say (close_doing): any of these leaves the task and the tab as
# they were, and for such a program it says to close the tab once it is done
# with.
# Then it ends the agent in each terminal of the tab, as end_agent does,
# waiting for its turn to end, throws the task away, and closes the tab.
# With no tab of the task's open, the task is thrown away at once, and a
# card with no task has nothing to throw away. When the task cannot be
# thrown away after all, as when its branch was pushed during the wait, the
# tab still closes, and this fails, saying why.
#   close_task <space> <card ID, in upper case> <the space's folder>
close_task() {
  local name=$1 card=$2 dir=$3 sep=$'\x1f' tdir task tab terms='' found=0 t rc left=0 thrown=0
  handed_back "$name" "$card" ||
    die "$card's build step has not handed it back for the full write-up, so its task is not thrown away. --task is for a quick card whose latest build hand-off is done with define next (see: ocnus task log $name $card). Nothing was changed."
  command -v jq >/dev/null 2>&1 ||
    die "jq is not installed, so the tab of $card's task could not be found. Nothing was changed."
  have_hc || die "Herdr's hc is not installed, so the tab of $card's task could not be found. Nothing was changed."
  # None, or more than one, which discard_task names.
  if ! tdir=$(task_folder "$dir" "$card" 2>/dev/null); then
    discard_task --check "$dir" "$card" ||
      die "remove the ones that are not its task by hand, then run this again. Nothing was changed."
    say "Nothing to throw away: $card has no task on this machine"
    return 0
  fi
  task=${tdir##*/}
  discard_task --check "$dir" "$card" || die "$DISCARD_LEFT Nothing was changed."

  agents_read "$name" "$dir"
  [ "$AGENTS_ON" = 1 ] ||
    die "neither herdr-core nor the Herdr app could list the tabs of the space for '$name', so the tab of $card's task could not be found. Nothing was changed."
  while IFS=$sep read -r tab t; do
    [ "$tab" = "$task" ] || continue
    found=1 terms=$t
  done <<< "$AGENT_TABS"
  if [ "$found" = 0 ]; then
    say "Nothing to put away: no tab named $task is open in the space for '$name'"
    discard_task "$dir" "$card" || die "$DISCARD_LEFT"
    say "Threw away $card's task"
    return 0
  fi
  for t in $terms; do
    [ "$t" != "${HC_TERMINAL_ID:-}" ] ||
      die "this runs in the tab of $card's task, in $t, so it would wait on its own turn. Run it in another terminal. Nothing was changed."
  done
  # Before any agent is ended: a tab that cannot be closed is left whole.
  for t in $terms; do
    [ "$(close_doing "$t" "$name" "$card" build)" != unknown ] ||
      die "$t, in the tab of $card's task, runs a program that reports no status, or hc cannot answer for it, so the task and its tab are left as they are. Close the tab $task yourself once it is done with, then run this again. Nothing was changed."
  done

  say "Putting away $card's build session in the space for '$name'"
  for t in $terms; do
    rc=0
    end_agent "$t" '' "$name" "$card" build || rc=$?
    [ "$rc" = 0 ] || left=1
  done
  [ "$left" = 0 ] ||
    die "left $card's task and its tab $task as they are, since what runs there has not ended. Once it has, run this again: ocnus task close $name $card --task"
  # No agent runs in the tab now, so nothing works in the task any more.
  discard_task "$dir" "$card" || thrown=1
  # The app's tab first, then whatever herdr-core still has labelled for it.
  if herdr_running; then
    close_task_tab "$name" "$dir" "$task"
    end_task_terminals "$name" "$task" quiet
  else
    end_task_terminals "$name" "$task"
  fi
  [ "$thrown" = 0 ] || die "$DISCARD_LEFT"
  say "Threw away $card's task"
}

# Start `task close --task` for a quick card that its build step handed back
# for the full write-up, from `task new` once it has opened the card's
# write-up tab (task.sh), which gives start_close task as $4: detached in
# herdr-core as start_close starts `task close`, so that it outlives the
# turn of the build agent that ran `task new`, but under a name of its own,
# $4 here, so that it never meets the put-away of a write-up session of the
# same card. When herdr-core cannot start it, the task stays, with its tab,
# and it says what to run.
#   start_close_task <space> <card> <the space's folder> <the terminal's name>
start_close_task() {
  local name=$1 card=$2 dir=$3 term=$4 out state
  if out=$(hc_cmd run --bg --no-parent --rm --name "$term" --cwd "$dir" \
      -- "$REPO/cli/ocnus" task close "$name" "$card" --task </dev/null 2>&1); then
    say "  task      $card's task is thrown away once its build agent's turn ends"
    return 0
  fi
  state=$(hc_cmd get "$term" --json 2>/dev/null) || state=
  case $state in
    *'"state":"live"'* | *'"state": "live"'*)
      say "  task      $card's task is already waiting to be thrown away"
      return 0
      ;;
  esac
  out=$(printf '%s' "$out" | tr -s '\n' ' ')
  say "  note      $card's task stays, with its tab: herdr-core could not start what throws it away${out:+ (${out% })}. Once its build agent's turn has ended, run: ocnus task close $name $card --task"
}

# The tabs of a card's session among those agents_read found, and each of
# their terminals once, with the tab it is in: the tab named after the card,
# or, for a build session, each tab named after the task's folder, as
# card_seen finds them (agents.sh). The tabs go in CLOSE_TABS, and the
# terminals side by side with their tabs in CLOSE_TERMS and CLOSE_INTAB.
# task_close puts the agent in each terminal away, and handover_check
# (handover.sh) judges each terminal as task_close does.
#   close_terms <card ID, in upper case> <the card in lower case> <research | write-up | build>
CLOSE_TABS=() CLOSE_TERMS=() CLOSE_INTAB=()
close_terms() {
  local card=$1 low=$2 kind=$3 sep=$'\x1f' tab list t
  CLOSE_TABS=() CLOSE_TERMS=() CLOSE_INTAB=()
  while IFS=$sep read -r tab list; do
    [ -n "$tab" ] || continue
    if [ "$kind" = build ]; then
      case $tab in "$low" | "$low"-*) ;; *) continue ;; esac
    else
      [ "$tab" = "$card" ] || continue
    fi
    CLOSE_TABS+=("$tab")
    for t in $list; do
      case " ${CLOSE_TERMS[*]-} " in *" $t "*) continue ;; esac
      CLOSE_TERMS+=("$t")
      CLOSE_INTAB+=("$tab")
    done
  done <<< "$AGENT_TABS"
}

# Put a card's session away: end the agent in each terminal of its tab, as
# end_agent does, then close the tab. The session is the one of the phase the
# card is in, as its latest hand-off says (close_kind): its write-up session,
# or a researched card's, in the tab named after the card, until the work
# starts, then its build session, in each tab named after the task's folder.
# With --write-up, it is the one in the tab named after the card whatever the
# card's phase: `task start` runs it so, detached, once the card's build
# phase has started, so it waits for the turn of the agent that ran `task
# start` and leaves the build tab alone. `task handoff` runs it detached at
# the end of a card closed before it was built. It refuses to run in one of
# the tab's own terminals, which would wait on its own turn. A researched
# card closed before it was built has its research task thrown away once no
# agent runs in the tab, before the tab closes, or at once when no tab is
# open. When the task cannot be thrown away, the tab
# still closes, and this fails, saying why. Without --task, no other task is
# thrown away: a build session's task stays whole, with its folder, worktrees
# and branch.
# With --detach, as the card list's Close and the web page's run it, it
# first asks Linear who holds the card, as task resume does (holder_check),
# and stops, putting nothing away, when another machine holds it or has
# taken it since. It waits for nothing:
# after the same checks, it starts itself detached (start_close) when an
# agent in the tab is working, as close_doing reads it, blocked or has hit an
# error, and returns, failing only when herdr-core cannot start it;
# otherwise it ends each agent at once (end_agent with nowait), failing when
# one has begun a turn since.
# With --task, it puts away the build session of a quick card that its build
# step handed back for the full write-up, and throws the card's task away
# (close_task). That one waits for the build agent's turn, so the two are
# never given together, and it picks the session itself, the one in the
# task's tab, so it is never given with --write-up either.
# With --asked and the id of a question, it is the close `task handoff`
# starts to park a card once its agent has asked the human (handoff_park, in
# handoff.sh): each agent is put away only while the card still waits on
# that question, and no close of the same session without one waits, and
# its /exit is stopped once the agent takes something sent while hc holds it
# back (end_agent). A session that has moved on is left as it is, its tab
# open, and this says so and returns 0. It waits for the turn that asked, so it is never given
# with --detach, nor with --task.
task_close() {
  local detach=0 task=0 pin='' asked='' args=()
  while [ "$#" -gt 0 ]; do
    case $1 in
      --detach) detach=1 ;;
      --task) task=1 ;;
      --write-up) pin=write-up ;;
      --asked)
        [ "$#" -ge 2 ] && [ -n "$2" ] || die "$CLOSE_USAGE"
        asked=$2
        shift
        ;;
      -*) die "$CLOSE_USAGE" ;;
      *) args+=("$1") ;;
    esac
    shift
  done
  set -- ${args[@]+"${args[@]}"}
  local name=${1:-} card=${2:-} dir low sep=$'\x1f' tab list t i n rc kind phase='' ended=0 thrown=0 busy=0 left=0 kept=0 nowait='' named other=''
  local tabs=() terms=() intab=()
  [ "$task" = 0 ] || { [ "$detach" = 0 ] && [ -z "$pin" ]; } || die "$CLOSE_USAGE"
  # The question's id goes into SQL (close_asks): its digits are spelt out,
  # since a range lets other characters through in some locales.
  case $asked in *[!0123456789]*) die "$CLOSE_USAGE" ;; esac
  [ -z "$asked" ] || { [ "$task" = 0 ] && [ "$detach" = 0 ]; } || die "$CLOSE_USAGE"
  dir=$(space_dir "$name")
  [ -n "$card" ] ||
    die "which card? Usage: ocnus task close $name <card>, like: ocnus task close $name ABC-122"
  [[ $card =~ $CARD_RE ]] || die "'$card' is not a card ID like ABC-122."
  [ "$#" -le 2 ] || die "$CLOSE_USAGE"
  card=$(printf '%s' "$card" | tr '[:lower:]' '[:upper:]')
  # The card list's Close and the web page's: a card another machine holds
  # in Linear, or has taken since, is that machine's, so nothing of it here
  # is put away, as task resume leaves it (linear-holder.sh).
  [ "$detach" = 0 ] || holder_check "$name" "$card" || die "$HOLDER_WHY Nothing was closed."
  if [ "$task" = 1 ]; then
    close_task "$name" "$card" "$dir"
    return 0
  fi
  low=$(printf '%s' "$card" | tr '[:upper:]' '[:lower:]')
  kind=$(close_kind "$name" "$card" "$pin")
  phase=$(close_phase "$kind")
  # Without --task, only a researched card's research task is thrown away,
  # once the card is closed, and a card in its build phase is none.
  if [ "$kind" = research ] && research_ended "$name" "$card"; then ended=1; fi
  command -v jq >/dev/null 2>&1 ||
    die "jq is not installed, so $card's $kind tab could not be found. Nothing was changed."
  have_hc || die "Herdr's hc is not installed, so $card's $kind tab could not be found. Nothing was changed."

  agents_read "$name" "$dir"
  [ "$AGENTS_ON" = 1 ] ||
    die "neither herdr-core nor the Herdr app could list the tabs of the space for '$name', so $card's $kind tab could not be found. Nothing was changed."
  # The session's tabs, and each of their terminals once, with the tab it is
  # in (close_terms).
  close_terms "$card" "$low" "$kind"
  tabs=(${CLOSE_TABS[@]+"${CLOSE_TABS[@]}"})
  terms=(${CLOSE_TERMS[@]+"${CLOSE_TERMS[@]}"})
  intab=(${CLOSE_INTAB[@]+"${CLOSE_INTAB[@]}"})
  if [ "${#tabs[@]}" -eq 0 ]; then
    if [ "$kind" = build ]; then
      say "Nothing to put away: no build tab of $card's, named $low or starting with $low-, is open in the space for '$name'"
    else
      say "Nothing to put away: no $kind tab named $card is open in the space for '$name'"
    fi
    [ "$ended" = 0 ] || throw_task_away "$dir" "$card" || die "$THROW_LEFT"
    return 0
  fi
  n=${#terms[@]}
  i=0
  while [ "$i" -lt "$n" ]; do
    [ "${terms[$i]}" != "${HC_TERMINAL_ID:-}" ] ||
      die "this runs in $card's $kind tab, in ${terms[$i]}, so it would wait on its own turn. Run it in another terminal. Nothing was changed."
    i=$((i + 1))
  done
  # Before any agent is ended: a tab that cannot be closed is left whole. An
  # agent that looks hung would never end its turn, so it is ended at once,
  # Esc first (end_agent), not waited for.
  i=0
  while [ "$i" -lt "$n" ]; do
    case $(close_doing "${terms[$i]}" "$name" "$card" "$phase" hung) in
      unknown)
        die "${terms[$i]}, in $card's $kind tab, runs a program that reports no status, or hc cannot answer for it, so the tab is left open. Close the tab ${intab[$i]} yourself once it is done with. Nothing was changed."
        ;;
      working | blocked | error) busy=1 ;;
    esac
    i=$((i + 1))
  done

  say "Putting away $card's $kind session in the space for '$name'"
  # With --detach, a turn that goes on is waited for in herdr-core, by a
  # `task close` of its own, and an agent is never waited for here.
  if [ "$detach" = 1 ]; then
    if [ "$busy" = 1 ]; then
      start_close "$name" "$card" "$dir" "$kind" detach
      return 0
    fi
    nowait=nowait
  fi
  # The close of the same session without a question, as start_close names
  # it, which the close that parks a card gives way to.
  other=ocnus-close-$low
  [ "$kind" != build ] || other=ocnus-close-build-$low
  i=0
  while [ "$i" -lt "$n" ]; do
    rc=0
    end_agent "${terms[$i]}" "$nowait" "$name" "$card" "$phase" ${asked:+"$asked" "$other"} || rc=$?
    case $rc in
      0) ;;
      3) kept=1 ;;
      *) left=1 ;;
    esac
    i=$((i + 1))
  done
  # The close that parks a card leaves a session that has moved on as it is.
  if [ "$kept" != 0 ]; then
    say "Left $card's $kind session as it is, and its tab open"
    return 0
  fi
  if [ "$left" != 0 ]; then
    # The session's tabs by name, for the human to close: one, as a rule, or
    # each with "and" between.
    named=${tabs[0]}
    i=1
    while [ "$i" -lt "${#tabs[@]}" ]; do
      named="$named and ${tabs[$i]}"
      i=$((i + 1))
    done
    die "left $card's $kind tab open, since what runs there has not ended. Close the tab $named yourself once it has."
  fi
  # No agent runs in the tab now, so nothing works in the task any more. A
  # researched card may have been closed while the turn went on.
  [ "$kind" != research ] || ! research_ended "$name" "$card" || ended=1
  [ "$ended" = 0 ] || throw_task_away "$dir" "$card" || thrown=1
  # The app's tab first, then whatever herdr-core still has labelled for it,
  # which covers a tab the app shows under another name.
  i=0
  while [ "$i" -lt "${#tabs[@]}" ]; do
    if herdr_running; then
      close_task_tab "$name" "$dir" "${tabs[$i]}"
      end_task_terminals "$name" "${tabs[$i]}" quiet
    else
      end_task_terminals "$name" "${tabs[$i]}"
    fi
    i=$((i + 1))
  done
  say "Put away $card's $kind session"
  [ "$thrown" = 0 ] || die "$THROW_LEFT"
}

# What `task close` says when a researched card's research task was not
# thrown away whole, after throw_task_away has said why.
THROW_LEFT='the task was left as said above. Look at what is there, then remove it yourself (see guide/tasks/research-cards.md).'

CLOSE_USAGE='usage: ocnus task close <space> <card> [--write-up] [--detach], or: ocnus task close <space> <card> --task, or: ocnus task close <space> <card> [--write-up] --asked <question>'

# Start `task close` for a card's write-up session, from `task start` once the
# build tab is open, or once it has held the card, or from `task handoff`
# once it has recorded the end of a card closed during its write-up, which
# gives research as $4 for a researched card's session: detached in
# herdr-core, so that it outlives the turn of
# the agent that ran the command, and in the space's folder, which stays. Its
# terminal has none of ocnus's or Herdr's labels, so the Herdr app does
# not show it and `host` does not count it as an agent; no parent, so it goes
# on when the tab that started it closes; no --keep, so nothing brings it back
# after a restart; and --rm, so it is gone once it has ended. hc lets one live
# terminal hold a name, so a second `task start` for the card finds one
# already waiting. `task close --detach` starts it too, for a turn that goes
# on, and gives detach as $5: when herdr-core cannot start it, that fails,
# saying why, where the others go on with a note. `task handoff` starts it
# too once an agent has asked the human, to park the card, for the session
# of the phase the card is in, giving its kind as $4: write-up, research or
# build (handoff_park, in handoff.sh).
# The close of a write-up session is run with --write-up, which keeps it to
# the tab named after the card: by the time it runs, `task start` has
# recorded the start, or may have while it waited, and the card's latest
# hand-off is of its build phase. `task close --detach` gives build as $4 for
# a card's build session. That close runs `task close` alone, which finds the
# card in its build phase still, and has a name of its own,
# ocnus-close-build-<the card in lower case>, so that it is never taken for
# the ocnus-close-<the card in lower case> that `task start` started for the
# card's write-up session, which may still wait. The close that parks a card
# gives its question's id as $6, which its `task close` is run with, after
# --asked, so that it puts the session away only while the card still waits
# on that question (end_agent). It is named after that question alone,
# ocnus-close-asked-<its id>, or ocnus-close-build-asked-<its id> for a build
# session, which herdr-core takes whatever the card's ID, as it takes 32
# characters at most, and which holds no name another close needs: the close
# of a question asked again while it waits, `task start`'s, the card list's
# Close, or the end of a card closed before it was built each start beside
# it, and it then gives
# way (close_wanted). closes_read (agents.sh) finds its card by the id.
#   start_close <space> <card> <the space's folder> [research | write-up | build] [detach] [<the question's id>]
start_close() {
  local name=$1 card=$2 dir=$3 kind=${4:-write-up} detach=${5:-} asked=${6:-} low run out state tag why pin=()
  low=$(printf '%s' "$card" | tr '[:upper:]' '[:lower:]')
  [ "$kind" != task ] || { start_close_task "$name" "$card" "$dir" "ocnus-close-task-$low"; return 0; }
  run=ocnus-close-$low
  case $kind in
    build) run=ocnus-close-build-$low ;;
    write-up) pin=(--write-up) ;;
  esac
  if [ -n "$asked" ]; then
    pin+=(--asked "$asked")
    run=ocnus-close-asked-$asked
    [ "$kind" != build ] || run=ocnus-close-build-asked-$asked
  fi
  tag=$(printf '%-8s' "$kind")
  if out=$(hc_cmd run --bg --no-parent --rm --name "$run" --cwd "$dir" \
      -- "$REPO/cli/ocnus" task close "$name" "$card" ${pin[@]+"${pin[@]}"} </dev/null 2>&1); then
    say "  $tag  $card's $kind session is put away once its agent's turn ends"
    return 0
  fi
  state=$(hc_cmd get "$run" --json 2>/dev/null) || state=
  case $state in
    *'"state":"live"'* | *'"state": "live"'*)
      say "  $tag  $card's $kind session is already waiting to be put away"
      return 0
      ;;
  esac
  out=$(printf '%s' "$out" | tr -s '\n' ' ')
  why="$card's $kind session stays open: herdr-core could not start what puts it away${out:+ (${out% })}. Close its tab yourself once its agent's turn has ended."
  [ "$detach" != detach ] || die "$why"
  say "  note      $why"
}
