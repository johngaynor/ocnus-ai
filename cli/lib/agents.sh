# The agent on each card's current step, as Herdr sees it: waiting on a
# person in its tab, hit an error, stopped without handing off, not running,
# not to be read, or waiting on subagents it runs in the background. `task
# log` reads it each time it runs and stores none of it, with the Herdr app
# open or closed. Sourced by cli/ocnus.
#
# A card's agent is the one running its current phase. That is the write-up
# phase, in the tab `task new` names after the card, until the work starts,
# then the build phase, in the tab `task start` names after the task's
# folder, tasks/<card>-... The card's latest hand-off says which. A tab is
# found by its name among the space's tabs, which come from two places:
#   - herdr-core, which runs every terminal whether or not the app is open.
#     Each live terminal labelled with the space is in the tab its
#     ocnus.tab label names, as `task new` and `task start` label it.
#   - The app, while it answers: its tabs in the Herdr space whose folder is
#     the space's, as `task finish` finds the task's tab. This is how a tab
#     opened before ocnus labelled its terminals is still found.
# A tab of the same name in both is one tab, and a terminal listed both ways
# counts once in it.
#
# For each terminal in that tab, hc says what its program last reported: its
# status (idle, working, done, blocked or error), the kind of a blocked one
# (permission, question or auth) and when the status last changed. A program
# that reports nothing has no status, and hc clears it when the terminal's own
# shell comes back to the foreground, as when the agent exits. When a tab has
# several terminals with a status, the most urgent counts: blocked, then
# error, working, done, idle.
#
# The rules:
#   - A card ocnus's watch asked the human about, since a canceled card holds
#     it (chain.sh), has no agent: its latest hand-off is start needs-human,
#     which only the watch records. Its state is asked, labelled with the
#     question, whatever Herdr says, and with Herdr's tabs read or not, so
#     that the Cards panel marks it, until the card starts or the human
#     answers. The answer, start answered, is no step under way: no agent
#     takes it (`task answer`, in asks.sh).
#   - Blocked or error always shows.
#   - An agent in error is named by its error, which the turn hooks keep
#     beside the turn file of its phase (fail, in turns.sh), as "agent hit
#     an error: billing", when the error was written from the terminal hc
#     says is in error. While ocnus's watch has a retry of it to come
#     (retry_state, in retry.sh), it is retrying, not in error, labelled
#     with the retry that is next and when it falls due, as "agent hit an
#     error: a server error, retry 2 of 3 in 4m 00s", or "due now", so that
#     its card is not Stuck. Once the retries are spent it is in error,
#     labelled with how many were made, as "agent hit an error: a server
#     error, retried 3 times". With no error kept, as for an agent started
#     before the turn hooks kept it, it is plain "agent hit an error".
#   - While a card waits on its agent's question, or on the pull request
#     below (pr waiting), an agent whose turn has ended since, as the turn
#     file of the card's phase says (turn_over, in turns.sh), is idle,
#     though hc says it is working, as it does while a background shell its
#     session started runs (card_seen).
#   - While a step is under way, an agent whose turn has ended (done or idle)
#     has stopped without handing off. A step is under way when the latest
#     hand-off is an answer, but for an answer to the watch's question, or
#     done with a step an agent runs next: not start (or setup, its old
#     name), which the human runs, nor merged.
#   - While a step is under way, an agent hc says is working, whose own turn
#     has ended while subagents it started run on in the background, is
#     delegating, labelled with their types, as "running ocnus-defects", for
#     as long as the first of them has run (subagents_seen, in
#     subagents.sh). Claude Code tells hc that the terminal is working while
#     a background subagent runs, so without the subagent hooks such a card
#     reads as working, as it did before them.
#   - Such an agent is overdue once the first of those subagents has run for
#     30 minutes or more (AGENT_DELEGATE_LIMIT), as when one has hung,
#     labelled "subagent running for over 30 minutes: ocnus-defects", and
#     timed as delegating is. It is not delegating, so its card is Stuck,
#     and the stall shows.
#   - While a step is under way, an agent hc says is working, neither
#     delegating nor overdue, looks hung once its call to the model has
#     stopped: its turn goes on, with no tool, subagent, command or test run
#     of the card's that it waits on, and with no sign of work for 10
#     minutes (hang_state, in retry.sh). It is timed from its last sign of
#     work. While ocnus's watch has a try of it to come, Esc then continue,
#     it is retrying, not hung, labelled with the try that is next and when
#     it falls due, as "agent looks hung, retry 1 of 3 in 45s", or "due
#     now", so that its card is not Stuck while the watch sees to it. Once
#     the tries it shares with the error retries are spent it is hung,
#     labelled with how many were made, as "agent looks hung, retried 3
#     times", and with the space's retries off it is hung at once, labelled
#     "agent looks hung". A hung card is Stuck, as for overdue, so the stall
#     shows.
#   - An agent whose question the human dismissed, its latest hand-off an
#     answer that is ASK_DISMISS (ask_dismissed, in asks.sh), waits for them
#     to type in its chat, its turn over: done or idle is dismissed then, in
#     place of stopped, until it works again, as once the human types there,
#     or records another hand-off.
#   - While a step is under way, a tab that is closed, or whose terminals all
#     have their own shell in the foreground and no status, has no agent
#     running: it has exited, or never started.
#   - A program other than the shell that reports no status, or a terminal hc
#     cannot answer for: what it is doing is not known. But a card's own
#     Claude Code that reports no status reads as idle once its turn hooks
#     say it is at rest: its command line carries the card's turn hooks for
#     the phase, and its turn file says stop or start, written from that
#     terminal since the card's latest hand-off (turn_rest, in turns.sh). A
#     stop counts only while the card waits on its agent's question or on the
#     pull request below, as for an agent hc says is working; a start counts
#     whatever the step. Otherwise, while a step is under way, or the card
#     waits on its agent's question (needs-human, but for
#     the pr step's wait for the merge, which is the human's alone), its
#     agent can't be read, as unread, labelled with what the human can do:
#     answer the question in its tab, or look there, or end what runs there,
#     so that the card can be resumed. Otherwise it says nothing.
#   - For the first 15 seconds after `task new` or `task start` records its
#     start, the agent is still starting, so it is neither stopped, not
#     running nor unread yet.
#   - While a card waits on its agent's question (its latest hand-off is
#     needs-human, but for the watch's), a tab that has read as working for
#     10 minutes or more since the question was recorded, and since hc says
#     its status last changed, is busy, whatever keeps it so, such as a
#     shell left running by a session with no turn file to say its turn has
#     ended, so that the stall shows. Its time
#     counts from the question, and it shows before what can see the pull
#     requests of a card whose pull requests wait on the human.
#   - While a card's pull requests wait on the human (its latest hand-off is
#     pr needs-human), what can see them shows (merges_seen in merges.sh),
#     unless its agent is blocked or hit an error:
#       - closed or conflict: ocnus's watch is running and saw one closed
#         without merging or in conflict, and no agent runs to be woken for
#         it: the tab is closed, or its own shell is in the foreground. So
#         a parked card shows it too, until the watch has resumed it.
#       - failing: ocnus's watch is running and saw a check of an open one
#         failed, once none of them runs, and no agent runs to be woken for
#         it, as for conflict.
#       - checking: ocnus's watch is running and saw the checks of an open
#         one still running, whatever the agent in the tab is doing, when
#         nothing else is to be said of it. It is no stall: the card keeps
#         its mark of a wait on the human (counts_sql in handoff.sh).
#       - unwatched: nothing can watch them: hc is not installed, herdr-core
#         is not running, ocnus's watch is not running, or gh could not
#         ask GitHub. That holds whatever the agent in the tab is doing.
#       - behind: ocnus's watch is running and saw one behind its default
#         branch that GitHub would not bring up to date (behind.sh), with
#         GitHub's words. That holds whatever the agent in the tab is
#         doing too.
#     Otherwise, with ocnus's watch watching, the card shows as it does
#     with no agent state. Such a card is noted as ready to merge when the
#     watch's last pass saw every pull request of the card open and ready
#     (MERGES_READY). That is not an agent state: the log says nothing of
#     it, and only the counts in the list's JSON show it, as the mark
#     ready (counts_sql in handoff.sh).
#   - No card gets an agent state when jq is missing. None but those whose
#     pull requests wait on the human get one when hc is missing, or when
#     neither place can list the space's tabs: herdr-core cannot list its
#     terminals, and the app is not running or `herdr-app ls` fails. With no
#     tab to look in, no agent is running then.
#   - What was seen in the card's tab is kept beside its agent state, as
#     seen, whether or not the agent has anything to say: closed when the
#     tab is not open, or when it was not looked for, as with no tab to look
#     in. It is not an agent state either: the list's JSON reads it to say
#     whether the card is running, as the card list in Herdr shows it
#     (cards_sql in handoff.sh).
#   - So is whether the card is parked, as parked: it waits on the human
#     with no agent running, its tab closed or holding only its own shell,
#     and a session ocnus can continue (card_parked, in resume.sh). A parked
#     card has no agent state but for its pull requests, as for any card
#     with no agent running, and is not running: the card list's click
#     resumes it (`task resume`).
#   - So is whether a `task close` waits in herdr-core for the turn of the
#     card's agent to end, as closing: while a live terminal has the name
#     start_close gives the close of the session of the card's phase
#     (close.sh), ocnus-close-<the card in lower case> until the work starts,
#     then ocnus-close-build-<the card in lower case>, or one that parks the
#     card, named after its question (closes_read). The list's JSON reads it
#     to say that a Close in the card list is under way.
#   - So is whether the card's agent is out of date, as outdated: an agent
#     is in its tab, working, blocked, idle, done or with an error, the
#     session of the card's phase started on its phase's profile as it was
#     before it last changed (session_outdated, in sessions.sh), and `task
#     restart` would start it afresh: the card has not ended, and has its
#     task where its phase needs one (restart_ready, in restart.sh). The
#     list and the log of one card mark it, naming `ocnus task restart`.

# The seconds after a start row in which the agent is still starting.
AGENT_START_GRACE=15
# The seconds after its agent's question from which a card whose tab still
# reads as working is busy.
AGENT_ASKED_BUSY=600
# The seconds the first of the subagents an agent waits on may run before
# the agent is overdue, no longer delegating, as when one has hung.
AGENT_DELEGATE_LIMIT=1800

# The space's tabs, read once per run by agents_read from herdr-core and from
# the Herdr app: one line per tab, its name and its terminals, separated by
# the unit separator. AGENTS_ON is 1 once either has been read. AGENTS_SPACE
# is the name of the space they were read for, whose turn files card_seen
# reads (turns.sh).
AGENTS_ON=0
AGENT_TABS=''
AGENTS_SPACE=''

# Read the space's tabs: herdr-core's live terminals labelled with the space,
# each in the tab its ocnus.tab label names, and the app's tabs in the
# space's folder while it answers. Each tab is one line, and each terminal
# counts once in it.
#   agents_read <space> <the space's folder>
agents_read() {
  local name=$1 dir=$2 out t terms gets='' core='' app='' got=0
  AGENTS_ON=0 AGENT_TABS='' AGENT_CLOSING_READ=0 AGENTS_SPACE=$1
  command -v jq >/dev/null 2>&1 || return 0
  have_hc || return 0

  # hc ls shows no labels, so each terminal's tab is read with hc get. A
  # terminal hc cannot answer for has ended since it was listed. Each answer
  # goes on one line, as a string in JSON holds no newline, so that one jq
  # reads them all and passes over one it cannot read.
  if out=$(hc_cmd ls --json --label "ocnus.space=$name" 2>/dev/null) &&
    terms=$(printf '%s' "$out" |
      jq -r '.terminals[]? | select((.state // "live") == "live") | .address | strings' 2>/dev/null); then
    got=1
    for t in $terms; do
      out=$(hc_cmd get "$t" --json 2>/dev/null) && [ -n "$out" ] || continue
      gets="$gets{\"t\":\"$(json_str "$t")\",\"hc\":${out//$'\n'/ }}"$'\n'
    done
    [ -z "$gets" ] || core=$(printf '%s' "$gets" | jq -nrR '
      inputs | fromjson? | [(.hc.labels? | objects | .["ocnus.tab"] | strings), .t]
      | select(length == 2) | join("\u001f")' 2>/dev/null) || core=''
  fi

  # The app's tabs, for a tab opened before ocnus labelled its terminals.
  if herdr_running && out=$(herdr_app ls 2>/dev/null) && [ -n "$out" ] &&
    app=$(printf '%s' "$out" | jq -r --arg dir "$dir" '
      .spaces[]? | select(.folder == $dir) | .tabs[]? | select(.name | type == "string")
      | [.name, ([.terminals[]?.terminal | strings] | join(" "))] | join("\u001f")' 2>/dev/null); then
    got=1
  else
    app=''
  fi
  [ "$got" = 1 ] || return 0

  # herdr-core's tabs first, then the app's, each name once.
  local sep=$'\x1f' tab i n=0 names=() lists=()
  while IFS=$sep read -r tab terms; do
    [ -n "$tab" ] || continue
    i=0
    while [ "$i" -lt "$n" ] && [ "${names[$i]}" != "$tab" ]; do i=$((i + 1)); done
    [ "$i" -lt "$n" ] || { names[$n]=$tab; lists[$n]=''; n=$((n + 1)); }
    for t in $terms; do
      case " ${lists[$i]} " in *" $t "*) ;; *) lists[$i]=${lists[$i]:+${lists[$i]} }$t ;; esac
    done
  done <<< "$core"$'\n'"$app"
  i=0
  while [ "$i" -lt "$n" ]; do
    AGENT_TABS=$AGENT_TABS${AGENT_TABS:+$'\n'}${names[$i]}$sep${lists[$i]}
    i=$((i + 1))
  done
  AGENTS_ON=1
}

# Whether a card whose latest hand-off's step is $1 has its agent in its
# write-up tab, the one `task new` named after the card: at new, which starts
# the write-up phase, at its steps, define, plan and breakdown, at research,
# which a researched card's write-up starts with, and at a quick card's
# quick, in their place. At any later step, from start on, the work has started, and its
# agent is in its task's tab. The tab the agent is looked for in goes by it
# (card_seen), and so do the close that waits for the card (agents_table)
# and the session `task close` puts away (close_kind, in close.sh).
#   write_up_step <step>
write_up_step() {
  case $1 in new | define | plan | breakdown | research | quick) return 0 ;; esac
  return 1
}

# Set TOOK to a number of seconds as text, as sql_took words it: 50s,
# 1m 44s, 1h 02m, 3d 04h.
took_text() {
  local s=$1
  if [ "$s" -lt 60 ]; then printf -v TOOK '%ss' "$s"
  elif [ "$s" -lt 3600 ]; then printf -v TOOK '%dm %02ds' $((s / 60)) $((s % 60))
  elif [ "$s" -lt 86400 ]; then printf -v TOOK '%dh %02dm' $((s / 3600)) $((s % 3600 / 60))
  else printf -v TOOK '%dd %02dh' $((s / 86400)) $((s % 86400 / 3600))
  fi
}

# Set AGENT_TRY to the words for the retry of ocnus's watch that is next, the
# $1th of RETRY_WAITS, which falls due at $2, in seconds since 1970, as
# retry_state and hang_state give them: "retry 2 of 3 in 4m 00s" while it is
# waiting, or "retry 1 of 3 due now" once $3 says it is due.
#   agent_try <nth> <due> <waiting | due>
AGENT_TRY=''
agent_try() {
  local left=0
  if [ "$3" = due ]; then
    AGENT_TRY="retry $1 of ${#RETRY_WAITS[@]} due now"
    return 0
  fi
  left=$(($2 - $(date +%s)))
  [ "$left" -gt 0 ] || left=0
  took_text "$left"
  AGENT_TRY="retry $1 of ${#RETRY_WAITS[@]} in $TOOK"
}

# jq: from what `hc get --json` said of each terminal of a card's tabs, one
# object a line as card_seen wraps it, {tab, t, hc}, two lines. The first is
# each terminal hc says is working, as <address>=<when its status last
# changed, in milliseconds, or nothing>, joined by spaces, so that card_seen
# can ask whether its agent's turn has ended. The second is the pick, with
# the unit separator between its words: what the most urgent terminal says,
# the kind of a blocked one, when its status changed, the tab it is in and
# its address; or, with none reporting a status, unknown or none and the
# address of the first live one. Each terminal $ended names, the addresses
# joined by spaces, is idle where hc says working, and each $rest names is
# idle where hc reports no status, the card's own agent at rest there.
CARD_SEEN_PICK='
  {blocked: 0, error: 1, working: 2, done: 3, idle: 4} as $rank
  | ($ended | split(" ")) as $over
  | ($rest | split(" ")) as $at_rest
  | [.[] | .tab as $tab | .t as $address | .hc
    | ((.state // "live") == "live") as $live
    | (.status | if type == "object" then .state else null end) as $s
    | (if $s == "working" and any($over[]; . == $address) then "idle" else $s end) as $s
    | if .state == "finished" then {w: "none"}
      elif .status == null then
        (if (.foreground.pid? // null) != null and .foreground.pid != .pid
         then (if any($at_rest[]; . == $address) then {w: "idle", r: $rank.idle, tab: $tab}
           else {w: "unknown"} end)
         else {w: "none"} end)
      elif ($s | type) == "string" and ($rank | has($s))
      then {w: $s, r: $rank[$s], kind: .status.kind, ms: .status_ms, tab: $tab}
      else {w: "unknown"} end
    | . + {address: $address, live: $live}] as $t
  | ([$t[] | select(.w == "working")
      | "\(.address)=\(.ms | if type == "number" and . >= 0 then floor | tostring else "" end)"]
      | join(" ")),
    (([$t[] | select(.r != null)] | sort_by(.r) | first)
      // ((if any($t[]; .w == "unknown") then {w: "unknown"} else {w: "none"} end)
        + {address: ([$t[] | select(.live) | .address] | first)})
      | [.w, (.kind // "" | tostring), (.ms // "" | tostring), (.tab // "" | tostring), (.address // "" | tostring)]
      | join("\u001f"))'

# What the agent in a card's tab is doing, from the tabs agents_read found:
# AGENT_SEEN is one word, and AGENT_TAB the tab it was seen in. The tab is the
# write-up phase's, named after the card, until the work starts, then the
# task's, named after its folder, as the step says. AGENT_SEEN is:
#   closed     no such tab is open
#   none       a terminal with its own shell in the foreground and no status,
#              or one that has finished: no agent runs there
#   unknown    a program that reports no status, or a terminal hc cannot
#              answer for
#   blocked, error, working, done or idle
#              what the program last reported: of several terminals with a
#              status, the most urgent, blocked first, then error, working,
#              done and idle. While the card's latest hand-off is its
#              agent's question, needs-human, or the pr step's wait for the
#              pull request below, pr waiting, a terminal hc says is working
#              is idle once its agent has ended its turn since then, as the
#              turn file of the card's phase says for it (turn_over, in
#              turns.sh), the phase going by the step as the tab does: a
#              background shell its session started keeps Claude Code saying
#              working after its turn. So ocnus's watch records the merge of
#              such a card, and every reader of a card's tab sees the same.
#              A card under way on a step is read as hc says: its agent may
#              have ended its turn to wait for a command it started in the
#              background, which begins its next turn once it ends.
#              A terminal that reports no status is idle when the card's
#              own agent is at rest there, as the turn hooks of the card's
#              phase say (turn_rest, in turns.sh), in the space agents_read
#              read the tabs for: a stop only while the card waits so, as
#              for one hc says is working, and a start whatever the step,
#              since that session has taken no prompt since it began. With
#              AGENT_REST_ANY_STEP at 1, as `task restart` sets it, a stop
#              counts whatever the step too, as `task close` reads one
#              (close_doing, in close.sh).
# AGENT_KIND is the kind of a blocked one, and AGENT_MS when the status last
# changed, in milliseconds, or empty. AGENT_TERMINAL is the address of the
# terminal Herdr shows the agent in: the one it took the status from, or,
# when none of the tab's terminals reports one, its first live terminal, and
# empty when no tab is open or none of them is live. So it is the write-up
# phase's tab's until `task start` records its start, then the task's.
# It sets these rather than printing them, which would take a subshell, and
# starts no program when no tab is open. `task log` reads it for each card
# (card_agent), and ocnus's watch on the merges for each card whose pull
# requests have merged (merges.sh).
#   card_seen <card> <the card in lower case> <step>
AGENT_SEEN=closed AGENT_KIND='' AGENT_MS='' AGENT_TAB='' AGENT_TERMINAL=''
AGENT_REST_ANY_STEP=0
card_seen() {
  local card=$1 low=$2 step=$3
  AGENT_SEEN=closed AGENT_KIND='' AGENT_MS='' AGENT_TAB='' AGENT_TERMINAL=''

  # The write-up phase's tab until the work starts, then the task's, named
  # after its folder: the card in lower case, alone or before a dash. A
  # researched card's research step is in the write-up phase, and its agent
  # in that tab, as is a quick card's step, quick (write_up_step).
  local writeup=0 sep=$'\x1f' name terms tabs=() termlists=()
  ! write_up_step "$step" || writeup=1
  while IFS=$sep read -r name terms; do
    [ -n "$name" ] || continue
    if [ "$writeup" = 1 ]; then
      [ "$name" = "$card" ] || continue
    else
      case $name in "$low" | "$low"-*) ;; *) continue ;; esac
    fi
    tabs+=("$name")
    termlists+=("$terms")
  done <<< "$AGENT_TABS"
  [ "${#tabs[@]}" -gt 0 ] || return 0

  # The most urgent of the tabs' terminals: what it says, the kind of a
  # blocked one, when its status changed, the tab it is in and its address;
  # or, with none reporting a status, the address of the first live one.
  # The card's own agent at rest in a terminal that reports no status, as
  # its turn hooks say, a stop counting only while the card waits on a
  # question or on the pull request below, as for turn_over below (turn_rest,
  # with waits), or whatever the step with AGENT_REST_ANY_STEP at 1: those
  # terminals, a space before and after each.
  local seen kind='' ms='' tab=${tabs[0]} i=0 t out wrapped='' failed=0 term='' phase=build rest=' ' waits=waits
  [ "$writeup" = 0 ] || phase=write-up
  [ "$AGENT_REST_ANY_STEP" != 1 ] || waits=''
  while [ "$i" -lt "${#tabs[@]}" ]; do
    for t in ${termlists[$i]}; do
      if out=$(hc_cmd get "$t" --json 2>/dev/null) && [ -n "$out" ]; then
        wrapped="$wrapped{\"tab\":$i,\"t\":\"$(json_str "$t")\",\"hc\":$out}"$'\n'
        ! turn_rest "$AGENTS_SPACE" "$card" "$phase" "$t" "$out" "$waits" || rest="$rest$t "
      else
        failed=1
      fi
    done
    i=$((i + 1))
  done
  local picked='' working='' ended='' w=''
  if picked=$(printf '%s' "$wrapped" | jq -rs --arg ended '' --arg rest "$rest" "$CARD_SEEN_PICK" 2>/dev/null); then
    working=${picked%%$'\n'*} seen=${picked#*$'\n'}
  else
    seen=unknown
  fi
  # While the card waits on its agent's question or on the pull request
  # below, a terminal hc says is working whose agent has ended its turn since
  # that hand-off, as the turn file of the card's phase says for that
  # terminal, no earlier than hc says its status last changed (turn_over,
  # with waits, in turns.sh), is idle: Claude Code says working for as long
  # as a background shell its session started runs, even once its turn has
  # ended, as `task close` reads it (close_doing_in, in close.sh). The pick
  # is made again with each such terminal idle. turn_over reads the store
  # only for a terminal its file names with a stop, so a tab whose agent
  # wrote none, or works, costs no more than before.
  if [ -n "$working" ] && [ -n "$AGENTS_SPACE" ]; then
    for w in $working; do
      ! turn_over "$AGENTS_SPACE" "$card" "$phase" "${w%%=*}" "${w#*=}" waits || ended=$ended${ended:+ }${w%%=*}
    done
    if [ -n "$ended" ]; then
      if picked=$(printf '%s' "$wrapped" | jq -rs --arg ended "$ended" --arg rest "$rest" "$CARD_SEEN_PICK" 2>/dev/null); then
        seen=${picked#*$'\n'}
      else
        seen=unknown
      fi
    fi
  fi
  IFS=$sep read -r seen kind ms i term <<< "$seen"
  case $i in '' | *[!0-9]*) ;; *) [ "$i" -ge "${#tabs[@]}" ] || tab=${tabs[$i]} ;; esac
  [ "$seen" != none ] || [ "$failed" = 0 ] || seen=unknown
  AGENT_SEEN=${seen:-unknown} AGENT_KIND=$kind AGENT_MS=$ms AGENT_TAB=$tab AGENT_TERMINAL=$term
}

# Work out a card's agent from its latest hand-off, as AGENT_JSON: null when
# there is nothing to say, or one line of JSON, {state, kind, tab, label,
# for, seconds, pulls}. state is blocked, error, stopped, dismissed, not
# running, unread, busy, closed, conflict, failing, checking, unwatched,
# behind, asked, delegating, overdue, hung or retrying; kind is permission, question, auth or null; tab is the tab's name,
# or null when it is closed or there is no agent; pulls are the URLs of the
# pull requests the label names, a list that is empty for any state but
# closed, conflict, failing, checking and behind. for and seconds count from when hc says the status
# last changed, or from the hand-off when it gives no time, and always from
# the hand-off for closed, conflict, failing, checking, unwatched and behind, which are about the pull
# requests, for busy, which is about the question, and for asked, the
# watch's question. For delegating they count from when the first of the
# subagents it waits on started, which its label names, as "running
# ocnus-defects", and so they do for overdue, once that first one has run
# for AGENT_DELEGATE_LIMIT seconds, as "subagent running for over 30
# minutes: ocnus-defects". For hung, "agent looks hung", and for retrying
# when the agent looks hung, as "agent looks hung, retry 1 of 3 due now",
# they count from the agent's last sign of work (HANG_QUIET, from
# hang_state in retry.sh).
# AGENT_LABEL and AGENT_FOR are the label and for as they are, for the card's
# own log. It runs for every card in the log, so it starts no
# program for a card with no tab open whose pull requests do not wait on the
# human, and sets AGENT_JSON rather than printing it, which would take a
# subshell. With Herdr's tabs not read (AGENTS_ON 0), only a card whose pull
# requests wait on the human has anything to say: with no tab to look in, no
# agent is running.
#
# AGENT_READY is 1 for a card ready to merge: its pull requests wait on the
# human, it has no agent state, and ocnus's watch says they are ready
# (merges_seen). It is 0 for any other card, and AGENT_JSON is null with it.
# AGENT_SEEN and AGENT_TERMINAL are left as card_seen saw the card's tab, and
# are closed and empty when it did not look, whatever AGENT_JSON is.
#
# AGENT_PARKED is 1 for a parked card: its latest hand-off is a question of
# its agent's, or the pr step's wait for the pull request below (pr
# waiting), card_seen found its tab closed or holding only its own shell,
# and its session can be continued (card_parked, in resume.sh), which is
# asked only with the space's folder given. Its agent has no state then but
# for its pull requests, as for any card with no agent running: nothing can
# watch them, or one is closed or in conflict, until ocnus's watch has
# resumed the card for it. It is 0 for any other card.
#   card_agent <card> <the card in lower case> <step> <status> <next>
#              <seconds since the hand-off> <space> [<the hand-off's question>]
#              [<the space's folder>] [<the hand-off's answer>]
AGENT_JSON=null AGENT_LABEL='' AGENT_FOR='' AGENT_READY=0 AGENT_PARKED=0
card_agent() {
  local card=$1 low=$2 step=$3 status=$4 next=$5 since=$6 space=$7 question=${8:-} dir=${9:-} answer=${10:-}
  AGENT_JSON=null AGENT_LABEL='' AGENT_FOR='' AGENT_READY=0 AGENT_PARKED=0 AGENT_SEEN=closed AGENT_TERMINAL=''
  # The watch's question about a card it could not start: the question shows.
  if [ "$step $status" = 'start needs-human' ]; then
    AGENT_LABEL="waiting on the human: $question"
    took_text "$since"
    AGENT_FOR=$TOOK
    printf -v AGENT_JSON '{"state":"asked","kind":null,"tab":null,"label":"%s","for":"%s","seconds":%s,"pulls":[]}' \
      "$(json_str "$AGENT_LABEL")" "$TOOK" "$since"
    return 0
  fi
  # Its pull requests wait on the human, or on their checks (pr checking),
  # whose files of ocnus's watch are read the same way.
  local waits=0
  case "$step $status" in 'pr needs-human' | 'pr checking') waits=1 ;; esac
  [ "$AGENTS_ON" = 1 ] || [ "$waits" = 1 ] || return 0

  local under=0
  case $status in
    # An answer to the watch's question is no agent's to take.
    answered) [ "$step" = start ] || under=1 ;;
    done) case $next in '' | start | setup | merged) ;; *) under=1 ;; esac ;;
  esac

  card_seen "$card" "$low" "$step"
  # A question with no agent running to take it, or a wait for the pull
  # request below or for the checks: the card is parked when ocnus can bring
  # its agent back. card_parked reads only the store and the session's
  # transcript, and leaves what card_seen saw as it was.
  if { [ "$status" = needs-human ] || [ "$step $status" = 'pr waiting' ] || [ "$step $status" = 'pr checking' ]; } &&
    [ -n "$dir" ]; then
    case $AGENT_SEEN in
      closed | none) ! card_parked "$space" "$card" "$dir" || AGENT_PARKED=1 ;;
    esac
  fi
  # With no tab open, only a step under way, or pull requests waiting on the
  # human, have anything to say.
  [ "$AGENT_SEEN" != closed ] || [ "$under" = 1 ] || [ "$waits" = 1 ] || return 0
  local seen=$AGENT_SEEN kind=$AGENT_KIND ms=$AGENT_MS tab=$AGENT_TAB

  local state=''
  case $seen in
    blocked | error) state=$seen ;;
    done | idle) [ "$under" = 0 ] || state=stopped ;;
    none | closed) [ "$under" = 0 ] || state='not running' ;;
    # Nothing ocnus does with the agent can be relied on while it cannot be
    # read, when the card waits on it, or on the human's answer to its
    # question. The pr step's wait for the merge is the human's alone.
    unknown)
      if [ "$under" = 1 ] || { [ "$status" = needs-human ] && [ "$step" != pr ]; }; then
        state=unread
      fi
      ;;
  esac
  # The phase the card's step is in, whose files the turn and subagent hooks
  # write.
  local phase=build
  ! write_up_step "$step" || phase=write-up
  # An agent that hit an error: which error it was, as the turn hooks kept
  # it, and where ocnus's watch's retries of it stand (retry_state, in
  # retry.sh), when the error was written from the terminal hc says is in
  # error. While a retry is to come the agent is retrying, not in error. Any
  # other agent in error is named by its error, with the retries made when
  # they are spent, or is plain "agent hit an error" when no error was kept,
  # as for an agent started before the turn hooks kept it, or when the
  # space's retries are off, as before the retries were.
  local said=''
  if [ "$state" = error ]; then
    retry_state "$space" "$card" "$phase"
    if [ "$RETRY_STATE" != none ] && [ "$RETRY_STATE" != off ] && [ "$RETRY_TERMINAL" = "$AGENT_TERMINAL" ]; then
      retry_words "$RETRY_TYPE"
      said=$RETRY_WORDS
      case $RETRY_STATE in
        spent) said="$said, retried ${#RETRY_WAITS[@]} times" ;;
        waiting | due)
          state=retrying
          agent_try "$RETRY_NTH" "$RETRY_DUE" "$RETRY_STATE"
          said="$said, $AGENT_TRY"
          ;;
      esac
    fi
  fi
  # An agent hc says is working, whose own turn has ended while subagents it
  # started from that terminal run on in the background (subagents.sh), in
  # the folder of the phase its step is in.
  if [ -z "$state" ] && [ "$under" = 1 ] && [ "$seen" = working ]; then
    ! subagents_seen "$space" "$card" "$phase" "$AGENT_TERMINAL" "$ms" || state=delegating
    # The first of them has run too long, as when one has hung.
    [ "$state" != delegating ] || [ "$SUBAGENTS_SECS" -lt "$AGENT_DELEGATE_LIMIT" ] || state=overdue
  fi
  # An agent hc says is working on a step under way, whose turn goes on with
  # nothing of the card's to wait on, and no sign of work for 10 minutes:
  # its call to the model has stopped (hang_state, in retry.sh). While
  # ocnus's watch has a try of it to come, waiting or due, it is retrying,
  # not hung, with the try that is next and when it falls due, so that its
  # card is not Stuck. Once the tries are spent it is hung, with how many
  # were made, and with the space's retries off it is plain hung at once.
  local hang=0
  if [ -z "$state" ] && [ "$under" = 1 ] && [ "$seen" = working ]; then
    hang_state "$space" "$card" "$phase" "$AGENT_TERMINAL" "$ms"
    case $HANG_STATE in
      none) ;;
      waiting | due)
        state=retrying hang=1
        agent_try "$HANG_NTH" "$HANG_DUE" "$HANG_STATE"
        said=$AGENT_TRY
        ;;
      spent) state=hung said="retried ${#RETRY_WAITS[@]} times" ;;
      *) state=hung ;;
    esac
  fi
  # An agent that `task new` or `task start` has only just started.
  case $state in
    stopped | 'not running' | unread)
      case $step in new | start) [ "$since" -ge "$AGENT_START_GRACE" ] || state='' ;; esac
      ;;
  esac
  # An agent whose question the human dismissed waits for them in its chat.
  [ "$state" != stopped ] || [ "$status" != answered ] || ! ask_dismissed "$answer" || state=dismissed
  # An agent that asked the human and whose tab has read as working for
  # long since, whatever keeps it so, before what can see the pull requests.
  # The watch's question has returned above, so the question is the agent's.
  # The tab has read as working since the question or since hc says the
  # status last changed, whichever is later, so that a turn started since,
  # as when `task answer` types the answer in, is not taken for a stall. It
  # counts from the question, not from when hc says the status last changed.
  if [ -z "$state" ] && [ "$status" = needs-human ] && [ "$seen" = working ] &&
    [ "$since" -ge "$AGENT_ASKED_BUSY" ]; then
    local working=$since
    case $ms in '' | *[!0123456789]*) ;; *) working=$(($(date +%s) - ms / 1000)) ;; esac
    [ "$working" -lt "$AGENT_ASKED_BUSY" ] || state=busy ms=''
  fi

  # What can see the pull requests. One closed or in conflict, or whose
  # check failed, counts only with no agent running to wake: the tab closed,
  # or its own shell in the foreground, a parked card's among them, until
  # the watch has resumed it. An agent idle there is ocnus's watch to wake.
  # Checks still running count whatever the agent is doing, as nothing else
  # is to be said of it by then.
  local pulls=() u names=''
  if [ -z "$state" ] && [ "$waits" = 1 ]; then
    merges_seen "$space" "$card"
    case $MERGES_SEEN in
      unwatched | behind | checking) state=$MERGES_SEEN ms='' ;;
      closed | conflict | failing)
        case $seen in none | closed) state=$MERGES_SEEN ms='' ;; esac
        ;;
    esac
    case $state in
      closed | conflict | failing | behind | checking)
        read -r -a pulls <<< "$MERGES_PULLS"
        for u in ${pulls[@]+"${pulls[@]}"}; do
          pull_name "$u"
          names=${names:+$names, }$PULL_NAME
        done
        ;;
      # Nothing to say of its agent or its pull requests: it is ready to
      # merge when the watch says so.
      '') AGENT_READY=$MERGES_READY ;;
    esac
  fi

  local label
  case $state in
    blocked)
      case $kind in
        permission) label='agent waiting on a permission prompt' ;;
        question) label='agent asking a question in its tab' ;;
        auth) label='agent waiting for a sign-in' ;;
        *) kind='' label='agent waiting on you in its tab' ;;
      esac
      ;;
    error) kind='' label="agent hit an error${said:+: $said}" ;;
    retrying)
      kind=''
      if [ "$hang" = 1 ]; then label="agent looks hung, $said"; else label="agent hit an error: $said"; fi
      ;;
    stopped) kind='' label='agent stopped without handing off' ;;
    dismissed) kind='' label='question dismissed: waiting on you in its chat' ;;
    'not running') kind='' label='agent not running' ;;
    unread)
      kind=''
      if [ "$status" = needs-human ]; then
        label="agent can't be read: answer it in its tab, or end what runs there so ocnus can resume it with your answer"
      else
        label="agent can't be read: look in its tab, or end what runs there, then run: ocnus task resume $space $card"
      fi
      ;;
    busy) kind='' label='agent still working since it asked' ;;
    closed) kind='' label="$names closed without merging, no agent running" ;;
    conflict) kind='' label="$names in conflict, no agent running" ;;
    failing) kind='' label="$names: a check failed, no agent running" ;;
    checking) kind='' label="$names: checks running" ;;
    unwatched) kind='' label="nothing watching its pull requests: $MERGES_WHY" ;;
    behind) kind='' label="$names behind its default branch, not brought up to date: $MERGES_WHY" ;;
    delegating) kind='' label="running $SUBAGENTS_TYPES" ;;
    overdue) kind='' label="subagent running for over $((AGENT_DELEGATE_LIMIT / 60)) minutes: $SUBAGENTS_TYPES" ;;
    hung) kind='' label="agent looks hung${said:+, $said}" ;;
    *) return 0 ;;
  esac

  local secs=$since now
  case $ms in
    '' | *[!0-9]*) ;;
    *) now=$(date +%s); secs=$((now - ms / 1000)); [ "$secs" -ge 0 ] || secs=0 ;;
  esac
  case $state in
    delegating | overdue) secs=$SUBAGENTS_SECS ;;
    hung) secs=$HANG_QUIET ;;
    retrying) [ "$hang" = 0 ] || secs=$HANG_QUIET ;;
  esac
  local k=null tb=null list=''
  [ -z "$kind" ] || k="\"$kind\""
  [ "$seen" = closed ] || tb="\"$(json_str "$tab")\""
  for u in ${pulls[@]+"${pulls[@]}"}; do list="$list${list:+,}\"$(json_str "$u")\""; done
  took_text "$secs"
  printf -v AGENT_JSON '{"state":"%s","kind":%s,"tab":%s,"label":"%s","for":"%s","seconds":%s,"pulls":[%s]}' \
    "$state" "$k" "$tb" "$(json_str "$label")" "$TOOK" "$secs" "$list"
  AGENT_LABEL=$label AGENT_FOR=$TOOK
}

# Work out the agent of every card in a view of the log, as AGENTS_SQL: the
# SQL for the table agents (card, agent, ready, seen, terminal, closing,
# parked, outdated) that the log's query joins, with each card whose agent has
# something to say and its JSON, with ready 0; each card ready to merge,
# which has no agent state: its agent is null and its ready 1, for the list's
# counts (counts_sql in handoff.sh); and each other card whose tab is open,
# or that is parked, with its agent null and its ready 0. seen is what
# card_seen saw in the card's tab, closed when it is not open, for whether
# the card is running (cards_sql in handoff.sh), and terminal the address of
# the terminal it saw the agent in, or null, for a card's own JSON. parked is
# 1 for a parked card (AGENT_PARKED, from card_agent), and 0 otherwise, for
# whether it is parked and so not running (cards_sql). A card's question is
# asked about, to tell whether it is parked, only with Herdr's tabs read.
# closing is 1 while a `task close` waits in herdr-core for
# the card's agent (closes_read), and 0 otherwise, for whether the card list
# shows its Close as under way (cards_sql). The close that counts is the one
# of the session of the card's phase, as its step says (write_up_step): the
# close of its write-up or research session until the work starts, then the
# close of its build session. So the close `task start` starts for a card's
# write-up session does not show the card, by then in its build phase, as
# closing. outdated is 1 when an agent is in the card's tab, seen working,
# blocked, idle, done or error, the session of its phase started before the
# phase's profile last changed (session_outdated, in sessions.sh), and `task
# restart` would start it afresh (restart_ready, in restart.sh), and 0
# otherwise. A card with no row has no agent state, its tab is closed, no
# close waits for it, and it is not out of date.
# The space's tabs are read here, once, and the closes that wait. AGENT_NOW
# is the last agent's label and how long it has been so, as the list shows
# them, for the `now:` line of the log of one card, and AGENT_OUTDATED the
# profile of the last card that is out of date, for its `out of date:` line.
# Nothing is worked out without jq, which reads hc's answers, as ocnus's
# watch on the merges needs it to run. With no tabs read, only the cards
# whose pull requests wait on the human or on their checks, and those the
# watch asked the human about, are looked at.
#   agents_table <view> <space> <the space's folder>
AGENTS_SQL='agents (card, agent, ready, seen, terminal, closing, parked, outdated) as (select null, null, null, null, null, null, null, null where 0)'
AGENT_NOW='' AGENT_OUTDATED=''
agents_table() {
  local view=$1 name=$2 dir=$3 rows sep=$'\x1f' card low step status next since question answer values='' only='' term closing waits outdated
  AGENTS_SQL='agents (card, agent, ready, seen, terminal, closing, parked, outdated) as (select null, null, null, null, null, null, null, null where 0)' AGENT_NOW='' AGENT_OUTDATED=''
  # The profiles and sessions as they are now, read afresh for each table.
  PROFILE_HASHES='' SESSION_ROWS='' SESSION_ROWS_READ=''
  [ -n "$view" ] || return 0
  command -v jq >/dev/null 2>&1 || return 0
  agents_read "$name" "$dir"
  closes_read "$name"
  # With no tabs read, only the cards whose pull requests wait on the human
  # or on their checks, and those the watch asked the human about.
  [ "$AGENTS_ON" = 1 ] ||
    only="and ((step in ('pr', 'start') and status = 'needs-human') or (step = 'pr' and status = 'checking'))"
  rows=$(store -separator "$sep" "$STORE" "$view
    select card, lower(card), step, status, coalesce(next, ''),
      max(cast(strftime('%s', 'now') - strftime('%s', at) as integer), 0), coalesce(question, ''),
      case when status = 'answered' then replace(coalesce(answer, ''), char(10), ' ') else '' end
    from shown where after is null $only order by id;") || return 0
  while IFS=$sep read -r card low step status next since question answer; do
    [ -n "$card" ] || continue
    card_agent "$card" "$low" "$step" "$status" "$next" "$since" "$name" "$question" "$dir" "$answer" ||
      AGENT_JSON=null AGENT_READY=0 AGENT_PARKED=0 AGENT_SEEN=closed AGENT_TERMINAL=''
    term=null
    [ -z "$AGENT_TERMINAL" ] || term=$(sql_str "$AGENT_TERMINAL")
    # The close of the session of the card's phase, as start_close names it,
    # or one that parks the card, as closes_read gives it.
    closing=0 waits=ocnus-close-build-$low
    ! write_up_step "$step" || waits=ocnus-close-$low
    case " $AGENT_CLOSING " in *" $waits "* | *" $waits-asked "*) closing=1 ;; esac
    # An agent in its tab that started on the profile as it was, on a card
    # that `task restart` would start afresh, since the mark names it.
    outdated=0
    case $AGENT_SEEN in
      working | blocked | idle | done | error)
        if session_outdated "$name" "$card" "$step" && restart_ready "$name" "$card" "$dir"; then
          outdated=1 AGENT_OUTDATED=$SESSION_PROFILE
        fi
        ;;
    esac
    if [ "$AGENT_JSON" != null ]; then
      values="$values${values:+, }($(sql_str "$card"), $(sql_str "$AGENT_JSON"), 0, $(sql_str "$AGENT_SEEN"), $term, $closing, $AGENT_PARKED, $outdated)"
      AGENT_NOW="$AGENT_LABEL, for $AGENT_FOR"
    elif [ "$AGENT_READY" = 1 ] || [ "$AGENT_SEEN" != closed ] || [ "$AGENT_PARKED" = 1 ]; then
      values="$values${values:+, }($(sql_str "$card"), null, $AGENT_READY, $(sql_str "$AGENT_SEEN"), $term, $closing, $AGENT_PARKED, $outdated)"
    fi
  done <<< "$rows"
  [ -z "$values" ] || AGENTS_SQL="agents (card, agent, ready, seen, terminal, closing, parked, outdated) as (values $values)"
}

# The `task close` runs that wait in herdr-core for an agent's turn to end, as
# AGENT_CLOSING: the names of its live terminals that start_close named
# (close.sh), ocnus-close-<a card in lower case> for the close of a write-up
# or research session and ocnus-close-build-<a card in lower case> for the
# close of a build session, a space between, read with one `hc ls --json`,
# since such a terminal has no labels to find it by. The close that parks a
# card is named after its question alone, ocnus-close-asked-<its id>, or
# ocnus-close-build-asked-<its id> for a build session, since herdr-core
# takes 32 characters at most, and a card's ID may be long: for each one
# whose question is one of the space $1's, in the store, AGENT_CLOSING also
# has ocnus-close-<the card in lower case>-asked, or
# ocnus-close-build-<the card in lower case>-asked. Empty when the space's
# tabs were not read (agents_read), or hc cannot list its terminals.
# AGENT_CLOSING_READ is 1 once they have been read since the space's tabs
# were (agents_read), so that session_closing asks hc once for every card.
#   closes_read <space>
AGENT_CLOSING='' AGENT_CLOSING_READ=0
closes_read() {
  local out n id ids='' rows low sep=$'\x1f'
  AGENT_CLOSING='' AGENT_CLOSING_READ=1
  [ "$AGENTS_ON" = 1 ] || return 0
  out=$(hc_cmd ls --json 2>/dev/null) || return 0
  AGENT_CLOSING=$(printf '%s' "$out" | jq -r '[.terminals[]? | select((.state // "live") == "live")
    | .name | strings | select(startswith("ocnus-close-"))] | join(" ")' 2>/dev/null) || AGENT_CLOSING=''
  for n in $AGENT_CLOSING; do
    case $n in ocnus-close-asked-* | ocnus-close-build-asked-*) ;; *) continue ;; esac
    id=${n##*-}
    # The id goes into SQL: its digits are spelt out, as a range lets other
    # characters through in some locales.
    case $id in '' | *[!0123456789]*) continue ;; esac
    ids="$ids${ids:+, }$id"
  done
  [ -n "$ids" ] && [ -n "${1:-}" ] && have_sqlite && [ -f "$STORE" ] || return 0
  rows=$(store -separator "$sep" "$STORE" "select id, lower(card) from handoffs
    where space = $(sql_str "$1") and id in ($ids);" 2>/dev/null) || return 0
  while IFS=$sep read -r id low; do
    [ -n "$id" ] || continue
    case " $AGENT_CLOSING " in
      *" ocnus-close-build-asked-$id "*) AGENT_CLOSING="$AGENT_CLOSING ocnus-close-build-$low-asked" ;;
      *) AGENT_CLOSING="$AGENT_CLOSING ocnus-close-$low-asked" ;;
    esac
  done <<< "$rows"
}

# Whether a `task close` waits in herdr-core to put away the session of the
# phase a card is in, as start_close names it: ocnus-close-build-<the card
# in lower case> for its build session, and ocnus-close-<the card in lower
# case> for its write-up or research session, as close_kind picks the
# session, or one that parks the card for a question of its, as
# closes_read gives it. Until it has ended, the session is closing: it may yet get /exit,
# and its tab may yet close, so nothing should type into it or resume it,
# and a card whose agent asked the human is not parked yet (card_parked, in
# resume.sh). The closes are read once after the space's tabs (closes_read),
# or afresh with fresh as $4. Without the tabs read, none is known.
#   session_closing <space> <card ID, in upper case> <the card in lower case> [fresh]
session_closing() {
  local want=ocnus-close-$3
  [ "$(close_kind "$1" "$2")" != build ] || want=ocnus-close-build-$3
  [ "${4:-}" != fresh ] && [ "$AGENT_CLOSING_READ" = 1 ] || closes_read "$1"
  case " $AGENT_CLOSING " in *" $want "* | *" $want-asked "*) return 0 ;; esac
  return 1
}
