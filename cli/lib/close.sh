# Putting a card's write-up session away once its build phase has started,
# and a research card's session once it has ended. Sourced by cli/ocnus.

# Once `task start` has opened a card's build tab, the write-up agent, in the
# tab `task new` named after the card, has nothing left to do. Nor has it
# once `task start` has held the card for a card that blocks it: the card
# waits in Linear, and the chain opens its build tab later (chain.sh). `task
# start` starts `task close` for it (start_close), detached in herdr-core, so that it
# outlives the turn of the agent that ran `task start`. `task close` waits for
# that turn to end, ends the agent's Claude session with /exit, waits for the
# tab's own shell to come back, then closes the tab, as `task finish` closes a
# task's.
#
# A research card's agent, in a tab of the same name, has nothing left to do
# once the human has closed the card: `task handoff` starts `task close` for
# it the same way once it has recorded the card's end, research done with
# merged next (handoff.sh), and `task close` calls it the research session.
# Once its agent has exited, and before its tab closes, `task close` throws
# away the task `task new` made for it to run code in (throw_task_away, in
# finish.sh), or at once when no tab of the card's is open.
#
# The clean exit is what puts the session away in the Claude app too. With
# Remote Control on, Claude Code archives its session in the app's list as it
# exits, when it tears its bridge down. `hc kill` hangs up and then
# escalates, which can skip that, so a live agent is never killed: the tab is
# closed only once every agent in it has exited. The transcript is not
# touched, so the session can still be opened with `claude --resume`.
#
# The human puts such a session away themselves with Close, on the card's row
# in the card list's Agents view, once the card is stuck or its agent's turn
# has ended (the list's close, cards_sql in handoff.sh). Close runs
# `task close --detach`, since Herdr gives a mod's command 10 minutes at most
# and a turn can last longer. It makes the same checks, then puts the session
# away at once when no agent's turn goes on, so that what goes wrong comes
# back to the card list in ocnus's words, or else starts `task close`
# detached, as `task start` does, and returns. While that waits, the list
# says the card is closing (agents_table, in agents.sh).
#
# Only the tab named after the card, in the space, is put away. Each of its
# terminals counts by what hc says it is doing (agents.sh reads it the same
# way):
#   - working, blocked or error: its turn goes on, or waits on a person, so
#     task close waits for it to end, however long that takes;
#   - idle or done: its turn has ended, so it gets /exit;
#   - its own shell in the foreground with no status, or finished: no agent
#     runs there, so there is nothing to end;
#   - a program that reports no status, or a terminal hc cannot answer for:
#     what it is doing is not known, so the tab is left open.

# The seconds task close waits for an agent to exit once it has sent /exit,
# checking every second.
CLOSE_EXIT_WAIT=30
# The seconds between checks on an agent that waits on a person, blocked or
# hit an error, since `hc wait` comes back at once for it.
CLOSE_EVERY=5

# Print what a terminal is doing, as one word: working, blocked, error, idle
# or done, as its program last reported; none for its own shell in the
# foreground with no status, or a finished terminal; unknown for a program
# that reports no status, or a terminal hc cannot answer for.
#   terminal_doing <terminal>
terminal_doing() {
  local out
  if ! out=$(hc_cmd get "$1" --json 2>/dev/null) || [ -z "$out" ]; then
    printf 'unknown\n'
    return 0
  fi
  printf '%s' "$out" | jq -r '
    (.status | if type == "object" then .state else null end) as $s
    | if .state == "finished" then "none"
      elif .status == null then
        (if (.foreground.pid? // null) != null and .foreground.pid != .pid then "unknown" else "none" end)
      elif ($s | type) == "string" and ({working: 1, blocked: 1, error: 1, idle: 1, done: 1} | has($s)) then $s
      else "unknown" end' 2>/dev/null || printf 'unknown\n'
}

# End the agent in a terminal of the write-up tab once its turn has ended:
# wait while it works, or waits on a person, then send /exit and wait for its
# shell. It returns 0 once no agent runs there, 2 when what the terminal runs
# is not known, and 1 when the agent did not exit. With nowait, an agent
# whose turn goes on is not waited for: it returns 1 at once, and the agent
# is left running. ocnus's watch on the merges passes it (merges.sh), so
# that a pass never waits on a turn, and so does `task close --detach`, which
# leaves such a turn to herdr-core; `task close` alone passes nothing.
#   end_agent <terminal> [nowait]
end_agent() {
  local t=$1 nowait=${2:-} doing said=0 n=0
  while :; do
    doing=$(terminal_doing "$t")
    case $doing in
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
        say "  agent     $t runs a program that reports no status, or that hc cannot answer for, so it is left running"
        return 2
        ;;
    esac
  done
  say "  agent     ending the session in $t with /exit"
  if ! hc_cmd send "$t" /exit >/dev/null 2>&1; then
    say "  agent     could not send /exit to $t, so it is left running"
    return 1
  fi
  while :; do
    [ "$(terminal_doing "$t")" != none ] || return 0
    if [ "$n" -ge "$CLOSE_EXIT_WAIT" ]; then
      say "  agent     $t did not exit within $CLOSE_EXIT_WAIT seconds of /exit, so it is left running"
      return 1
    fi
    sleep 1
    n=$((n + 1))
  done
}

# Which session of a card `task close` puts away, as one word: research for a
# research card, whose latest start, the new row `task new` recorded, names
# research next, and write-up for any other card, or when the store cannot
# be read.
#   close_kind <space> <card ID, in upper case>
close_kind() {
  local next=''
  if have_sqlite && [ -f "$STORE" ]; then
    next=$(store "$STORE" "select next from handoffs where space = $(sql_str "$1") and card = $(sql_str "$2")
      and step = 'new' order by id desc limit 1;") || next=''
  fi
  if [ "$next" = research ]; then printf 'research\n'; else printf 'write-up\n'; fi
}

# Whether a research card has ended: its latest hand-off is research done,
# with merged next, which the agent records once the human has closed the
# card, and after which nothing more is recorded of it (store_handoff).
# Without the store, it has not.
#   research_ended <space> <card ID, in upper case>
research_ended() {
  have_sqlite && [ -f "$STORE" ] || return 1
  [ "$(store "$STORE" "select coalesce((select step = 'research' and status = 'done' and next = 'merged'
    from handoffs where space = $(sql_str "$1") and card = $(sql_str "$2") order by id desc limit 1), 0);" 2>/dev/null)" = 1 ]
}

# Put a card's write-up session away, once its build phase has started, or a
# research card's session, once it has ended: end the agent in each terminal
# of the tab named after the card, as end_agent does, then close the tab.
# `task start` runs it detached, so it waits for the turn of the agent that
# ran `task start`, and `task handoff` does the same at a research card's
# end. It refuses to run in one of the tab's own terminals, which would wait
# on its own turn. A research card that has ended has its task thrown away
# once no agent runs in the tab, before the tab closes, or at once when no
# tab is open. When the task cannot be thrown away, the tab still closes, and
# this fails, saying why.
# With --detach, as the card list's Close runs it, it waits for nothing:
# after the same checks, it starts itself detached (start_close) when an
# agent in the tab is working, blocked or has hit an error, and returns,
# failing only when herdr-core cannot start it; otherwise it ends each agent
# at once (end_agent with nowait), failing when one has begun a turn since.
task_close() {
  local detach=0 a args=()
  for a in "$@"; do
    case $a in
      --detach) detach=1 ;;
      -*) die "$CLOSE_USAGE" ;;
      *) args+=("$a") ;;
    esac
  done
  set -- ${args[@]+"${args[@]}"}
  local name=${1:-} card=${2:-} dir sep=$'\x1f' tab terms='' found=0 t rc left=0 kind ended=0 thrown=0 busy=0 nowait=''
  dir=$(space_dir "$name")
  [ -n "$card" ] ||
    die "which card? Usage: ocnus task close $name <card>, like: ocnus task close $name ABC-122"
  [[ $card =~ $CARD_RE ]] || die "'$card' is not a card ID like ABC-122."
  [ "$#" -le 2 ] || die "$CLOSE_USAGE"
  card=$(printf '%s' "$card" | tr '[:lower:]' '[:upper:]')
  kind=$(close_kind "$name" "$card")
  if research_ended "$name" "$card"; then ended=1; fi
  command -v jq >/dev/null 2>&1 ||
    die "jq is not installed, so $card's $kind tab could not be found. Nothing was changed."
  have_hc || die "Herdr's hc is not installed, so $card's $kind tab could not be found. Nothing was changed."

  agents_read "$name" "$dir"
  [ "$AGENTS_ON" = 1 ] ||
    die "neither herdr-core nor the Herdr app could list the tabs of the space for '$name', so $card's $kind tab could not be found. Nothing was changed."
  while IFS=$sep read -r tab t; do
    [ "$tab" = "$card" ] || continue
    found=1 terms=$t
  done <<< "$AGENT_TABS"
  if [ "$found" = 0 ]; then
    say "Nothing to put away: no $kind tab named $card is open in the space for '$name'"
    [ "$ended" = 0 ] || throw_task_away "$dir" "$card" || die "$THROW_LEFT"
    return 0
  fi
  for t in $terms; do
    [ "$t" != "${HC_TERMINAL_ID:-}" ] ||
      die "this runs in $card's $kind tab, in $t, so it would wait on its own turn. Run it in another terminal. Nothing was changed."
  done
  # Before any agent is ended: a tab that cannot be closed is left whole.
  for t in $terms; do
    case $(terminal_doing "$t") in
      unknown)
        die "$t, in $card's $kind tab, runs a program that reports no status, or hc cannot answer for it, so the tab is left open. Close the tab $card yourself once it is done with. Nothing was changed."
        ;;
      working | blocked | error) busy=1 ;;
    esac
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
  for t in $terms; do
    rc=0
    end_agent "$t" "$nowait" || rc=$?
    [ "$rc" = 0 ] || left=1
  done
  [ "$left" = 0 ] ||
    die "left $card's $kind tab open, since what runs there has not ended. Close the tab $card yourself once it has."
  # No agent runs in the tab now, so nothing works in the task any more.
  [ "$ended" = 0 ] || throw_task_away "$dir" "$card" || thrown=1
  # The app's tab first, then whatever herdr-core still has labelled for it,
  # which covers a tab the app shows under another name.
  if herdr_running; then
    close_task_tab "$name" "$dir" "$card"
    end_task_terminals "$name" "$card" quiet
  else
    end_task_terminals "$name" "$card"
  fi
  say "Put away $card's $kind session"
  [ "$thrown" = 0 ] || die "$THROW_LEFT"
}

# What `task close` says when a research card's task was not thrown away
# whole, after throw_task_away has said why.
THROW_LEFT='the task was left as said above. Look at what is there, then remove it yourself (see herdr/guide/research-cards.md).'

CLOSE_USAGE='usage: ocnus task close <space> <card> [--detach]'

# Start `task close` for a card's write-up session, from `task start` once the
# build tab is open, or once it has held the card, or for a research card's
# session, from `task handoff` once it has recorded the card's end, which
# gives research as $4: detached in herdr-core, so that it outlives the turn of
# the agent that ran the command, and in the space's folder, which stays. Its
# terminal has none of ocnus's or Herdr's labels, so the Herdr app does
# not show it and `host` does not count it as an agent; no parent, so it goes
# on when the tab that started it closes; no --keep, so nothing brings it back
# after a restart; and --rm, so it is gone once it has ended. hc lets one live
# terminal hold a name, so a second `task start` for the card finds one
# already waiting. `task close --detach` starts it too, for a turn that goes
# on, and gives detach as $5: when herdr-core cannot start it, that fails,
# saying why, where the others go on with a note.
#   start_close <space> <card> <the space's folder> [research | write-up] [detach]
start_close() {
  local name=$1 card=$2 dir=$3 kind=${4:-write-up} detach=${5:-} low out state tag why
  low=$(printf '%s' "$card" | tr '[:upper:]' '[:lower:]')
  tag=$(printf '%-8s' "$kind")
  if out=$(hc_cmd run --bg --no-parent --rm --name "ocnus-close-$low" --cwd "$dir" \
      -- "$REPO/cli/ocnus" task close "$name" "$card" </dev/null 2>&1); then
    say "  $tag  $card's $kind session is put away once its agent's turn ends"
    return 0
  fi
  state=$(hc_cmd get "ocnus-close-$low" --json 2>/dev/null) || state=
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
