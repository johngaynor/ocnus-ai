# Tasks: a card an agent writes up, then a worktree of each repo on one
# branch. Sourced by cli/ocnus.

# A task is one piece of work in a space, usually a Linear card. Two
# commands make it, in this order:
#   task new    an agent writes the card up, in a tab in the space
#   task start  a worktree of each repo on the card's branch, in a tab of its
#               own, which runs `task build` to start the agent that builds
#               the card. The write-up agent runs it as soon as the card is
#               approved. It makes nothing for a card that a card not done
#               yet blocks, and puts its write-up session away: the chain
#               starts it once that is done (chain.sh).
#   task ready  `task start` for every card of the space's Linear teams that
#               waits and is ready, which the watch runs each half hour
# The agent runs `task handoff` as each step ends, and `task log` shows what
# it recorded. Both are in handoff.sh. While the pull requests wait on the
# human, `task merges`, ocnus's watch on the merges, watches them on
# GitHub; it is in merges.sh. Once the work has merged, it records the merge
# and runs `task finish`, which removes the task; that is in finish.sh.

# A card ID is a team key and a number, like ABC-122.
CARD_RE='^[A-Za-z][A-Za-z0-9]*-[0-9]+$'
# The skills the agent writes a card up with, in the order it uses them.
CARD_SKILLS='sdlc-define sdlc-plan sdlc-breakdown'
# The agent's first message. {card} and {space} are filled in.
CARD_PROMPT=$REPO/prompts/task-new.md
# A card started with --research, or with the research label of the Flow
# group, or still typed research, is researched before it is written up: the research step answers the question on the
# card and asks the human which of the things it found to do, then the same
# session goes on to define, plan and breakdown, from the approved list. Its
# first message is this one, filled in the same way.
RESEARCH_SKILLS='sdlc-research sdlc-define sdlc-plan sdlc-breakdown'
RESEARCH_PROMPT=$REPO/prompts/task-research.md
# A card started with --quick is written up on the quick path: one step,
# quick, whose skill writes a short Specification and Plan in place of
# define, plan and breakdown, and asks the human to approve the card. The
# agent falls back to the full write-up, with the three skills of a card
# started without it, when the card fails a quick test or the human asks for
# it, so all four are checked. Its first message is this one, filled in the
# same way.
QUICK_SKILLS='sdlc-quick sdlc-define sdlc-plan sdlc-breakdown'
QUICK_PROMPT=$REPO/prompts/task-quick.md
# The skills the agent builds a card with, in the order it uses them: the
# refresh step, which checks the card's Plan against what has merged since it
# was written, then the build step, then the review step, which sends what it
# finds not met back to the build step, then the pr step, which waits for the
# human to merge the pull requests.
BUILD_SKILLS='sdlc-refresh sdlc-build sdlc-review sdlc-pr'
# The build agent's first message. {card} and {space} are filled in.
BUILD_PROMPT=$REPO/prompts/task-build.md
# The harness a task's agent runs in: one word, a command on PATH. claude
# unless OCNUS_HARNESS names another.
HARNESS=${OCNUS_HARNESS:-claude}
# The profiles claude starts with: Claude Code agent definitions in agents/,
# linked into Claude Code's agents folder. Each gives the session only the
# tools its steps use. The write-up's is for `task new`, the build's for
# `task build`, whose one session also reviews the build. Each runs on the
# model and effort the settings file names for it, under the name after it
# (settings.sh). A researched card's session is a write-up session, from its
# research step to its approval, so it runs on the write-up's.
CARD_PROFILE=ocnus-write-up CARD_SETTINGS=write-up
BUILD_PROFILE=ocnus-build BUILD_SETTINGS=build
# The MCP servers a profile's session has, and no others: Linear's own, under
# the name the profiles' tools are given with.
PROFILE_MCP=$REPO/agents/linear-mcp.json

# The flags that start claude with a profile, in PROFILE_ARGS, or stop when
# the profile is not linked or the settings file is not valid settings.
# Another harness is started as it is, with none, and the settings file is
# not read. Each flag holds its value after an =, because --mcp-config takes
# several values and would take the first message as one of them. --model=
# and --effort= beat the profile's own model and the human's own Claude Code
# settings; only CLAUDE_CODE_EFFORT_LEVEL beats --effort=.
#
# One --settings= holds everything else claude is given, as one object. It
# always has the hook behind the agent's permission prompts (ask_hooks, in
# asks.sh), which lets the human see a prompt with `task asks` and answer it
# with `task answer`, and, on a machine with perl, the rules hook
# (rule_hooks, in rules.sh), which denies merging, turning on auto-merge and
# reading ocnus's env file, the turn hooks (turn_hooks, in turns.sh), which
# tell `task close` when the agent's turn has ended, and the subagent hooks
# (subagent_hooks, in subagents.sh), which tell `task log` when the agent
# has ended its turn to wait on a subagent it runs in the background. While
# recording is on, it has the hooks that mark the time of the agent of that
# card's phase too (host_hooks, in host.sh), the permission, rules, turn and
# subagent hooks beside theirs; when they cannot be given, the agent starts
# without them. They are put together with jq, which those hooks need
# anyway; the rest needs no jq, so an agent starts on a machine that has
# none (hooks_join).
#
# The object also puts the session on the account billing names, and gives it
# the statusLine that goes with it (account_args, below). The profile's model
# and effort hold either way.
#   $1 the profile   $2 its name in the settings file
#   $3 the space     $4 the card   $5 the phase, write-up or build
PROFILE_ARGS=() AGENT_ENV=()
profile_args() {
  local profile=$1 settings=$2 hooks ask rule turn sub more both
  PROFILE_ARGS=() AGENT_ENV=()
  [ "${HARNESS##*/}" = claude ] || return 0
  [ -f "$AGENTS_HOME/$profile.md" ] ||
    die "the $profile agent profile is not in $AGENTS_HOME, so the agent could not start with it. Run: ocnus update"
  settings_check
  PROFILE_ARGS=("--agent=$profile" --strict-mcp-config "--mcp-config=$PROFILE_MCP"
    "--model=$(profile_model "$settings")" "--effort=$(profile_effort "$settings")")
  account_args "$(usage_status_line "$3" "$4" "$5")"
  # Each Linear request the agent's commands send is counted as its card's
  # (linear-usage.sh). env takes it after its -u words, as it must.
  AGENT_ENV+=("OCNUS_CALLER=agent:$4")
  more=$ACCOUNT_SETTINGS
  ask=$(ask_hooks "$3" "$4") || ask=''
  rule=$(rule_hooks) || rule=''
  turn=$(turn_hooks "$3" "$4" "$5") || turn=''
  sub=$(subagent_hooks "$3" "$4" "$5") || sub=''
  hooks=$(host_hooks "$3" "$4" "$5") || hooks=''
  # Each event's hooks go after the ones the recording gives it, in the
  # order ask, rule, turn and sub give them.
  if [ -n "$hooks" ] && both=$(jq -c --argjson ask "${ask:-null}" --argjson rule "${rule:-null}" \
      --argjson turn "${turn:-null}" --argjson sub "${sub:-null}" --argjson more "$more" '
      reduce ($ask, $rule, $turn, $sub | select(. != null) | .hooks | to_entries[]) as $e (.; .hooks[$e.key] += $e.value)
      + $more' <<< "$hooks" 2>/dev/null) && [ -n "$both" ]; then
    hooks=$both
  else
    hooks=$(hooks_join "$ask" "$rule" "$turn" "$sub")
    if [ -n "$hooks" ]; then hooks="{\"hooks\":{$hooks},${more#\{}"; else hooks=$more; fi
  fi
  PROFILE_ARGS+=("--settings=$hooks")
}

# Join the hooks of the objects given, each one line, {"hooks":{...}}, as
# ask_hooks, rule_hooks, turn_hooks and subagent_hooks print them, without
# jq, into what goes inside one hooks object: each event once, in the order
# the objects first give it, with the groups each object gives it one after
# another, as the rules hook's and the turn hooks' PreToolUse. An empty one
# gives nothing.
# It finds where an event's list of groups ends by the `],"` after it, which
# no string in such an object holds, since json_str puts a \ before each "
# in one, and no group either, since each group ends with its list of hooks,
# as in {"matcher":"*","hooks":[...]}.
#   hooks_join <object>...
hooks_join() {
  local one rest piece event groups i n=0 out='' events=() lists=()
  for one in "$@"; do
    [ -n "$one" ] || continue
    rest=${one#'{"hooks":{'}
    rest=${rest%'}}'}
    while [ -n "$rest" ]; do
      case $rest in
        *'],"'*)
          piece=${rest%%'],"'*}
          rest=\"${rest#*'],"'}
          ;;
        *)
          piece=${rest%']'}
          rest=''
          ;;
      esac
      # The event's name, with the quote before it, and its groups.
      event=${piece%%'":['*}
      groups=${piece#*'":['}
      i=0
      while [ "$i" -lt "$n" ] && [ "${events[$i]}" != "$event" ]; do i=$((i + 1)); done
      if [ "$i" -lt "$n" ]; then
        lists[i]="${lists[$i]},$groups"
      else
        events[n]=$event lists[n]=$groups
        n=$((n + 1))
      fi
    done
  done
  i=0
  while [ "$i" -lt "$n" ]; do
    out="${out:+$out,}${events[$i]}\":[${lists[$i]}]"
    i=$((i + 1))
  done
  printf '%s' "$out"
}

# Put a claude session on the account billing names (billing.sh): every agent
# `task new` and `task build` start, and the Brainstorm chat (brainstorm.sh).
# The settings file has been read by now. It leaves in ACCOUNT_SETTINGS the
# part of claude's --settings= object that does it, as one object, and in
# AGENT_ENV the words claude is started after.
#
# On either account, the object gives claude a statusLine: the command
# Claude Code hands a JSON to each time it updates the status line, `ocnus
# usage record`, which $1 is, as usage_status_line gives it (usage.sh). It
# saves the subscription's usage limits for the Usage section, and for an
# agent adds what the session has used to the cost file, as its card's
# (cost.sh). It prints nothing, and overrides a statusLine of the human's
# own, for these sessions alone.
#
# AGENT_ENV's words run claude without ANTHROPIC_API_KEY and
# ANTHROPIC_AUTH_TOKEN, so that the session runs on the Claude subscription
# signed in to with /login: in Claude Code's order of sign-ins either
# variable comes first, and puts claude on the API. They can be exported in
# the terminal `task build` runs in, or by the human's shell profile, which
# the login shell around an argv herdr-core runs reads before it runs the
# argv. So env drops them as claude starts: unsetting them in ocnus's own
# shell would not reach `task new`'s agent.
# CLAUDE_CODE_OAUTH_TOKEN is a subscription token and is left as it is.
#
# With billing on api, the session runs on the Anthropic API key the human
# saved instead: the object also holds an apiKeyHelper, the command claude
# runs to get the key, which comes before the /login sign-in in Claude Code's
# order. The key itself is in no argument and in no environment, and env's
# words still drop the exported variables, which would come before the
# helper. With no key saved it stops, before anything is started. A session
# on the API has no usage limits to read, and an agent's statusLine records
# what its session used all the same, as spend.
#   account_args <the statusLine, as usage_status_line gives it>
ACCOUNT_SETTINGS=''
account_args() {
  AGENT_ENV=(env -u ANTHROPIC_API_KEY -u ANTHROPIC_AUTH_TOKEN)
  ACCOUNT_SETTINGS="{\"statusLine\":$1}"
  if [ "$SET_BILLING" = api ]; then
    [ -n "$SAVED_ANTHROPIC_KEY" ] || die "$BILLING_NO_KEY"
    ACCOUNT_SETTINGS="{\"apiKeyHelper\":\"$(json_str "$(billing_helper)")\",${ACCOUNT_SETTINGS#\{}"
  fi
}

# Stop if Linear has no such card, before an agent is started on it: a
# mistyped ID is caught now, not by the agent after it has looked for the card.
# Only a definite no stops it. With no key saved, Linear is not asked; when it
# cannot be asked, the card starts as before, with a note saying why, which
# it leaves in CARD_NOTE for `task new` to say once nothing else can stop it.
# It leaves the card's type in Linear in CARD_TYPE, which picks the agent
# `task new` starts: nothing when the card has none, or Linear was not asked.
# Its label in the Flow group goes in CARD_FLOW, which, as quick, has `task
# new` take the quick path, and as research start the card at the research
# step: nothing when it has none, or Linear was not asked.
# Its title in Linear goes in CARD_TITLE, which names a researched card's task.
# Why its labels were not read, when Linear was not asked or could not be,
# goes in CARD_UNREAD, which `task new` records on its new row, so that the
# row says why the card's Flow label decided nothing: there is no note on the
# terminal for a key not saved, which is no fault.
CARD_TYPE='' CARD_FLOW='' CARD_TITLE='' CARD_NOTE='' CARD_UNREAD=''
check_card() {
  local card=$1 out rc=0
  CARD_TYPE='' CARD_FLOW='' CARD_TITLE='' CARD_NOTE='' CARD_UNREAD=''
  # Only 0 prints anything on stdout, and only 3 on stderr, so the two
  # together are the card on 0 and why on 3.
  out=$(linear_card_known "$card" 2>&1) || rc=$?
  case $rc in
    0) out=${out##*$'\n'}
       CARD_TYPE=$(printf '%s' "$out" | jq -r '.type // empty' 2>/dev/null) || CARD_TYPE=''
       CARD_FLOW=$(printf '%s' "$out" | jq -r '.flow // empty' 2>/dev/null) || CARD_FLOW=''
       CARD_TITLE=$(printf '%s' "$out" | jq -r '.title // empty' 2>/dev/null) || CARD_TITLE='' ;;
    2) CARD_UNREAD='no Linear key is saved' ;;
    1) die "Linear has no card $card that the saved key can see. Check the ID, then run this again." ;;
    # Only the first sentence of why: the rest of linear_ask's message is
    # advice for a command that stops, such as to run it again, which here
    # would start a second agent on the card.
    *) out=$(first_sentence "$out")
       CARD_UNREAD=${out:-Linear could not be asked}
       CARD_NOTE="  note      could not check $card with Linear${out:+: $out}. Starting it anyway." ;;
  esac
}

# The labels ocnus puts on an agent's terminal in herdr-core, whichever way
# it was opened, so that the terminal can be found by them with the Herdr app
# open or not: the space, the card, and the name of the card's tab. They go in
# AGENT_LABELS.
#   agent_labels <space> <card> <tab name>
AGENT_LABELS=()
agent_labels() {
  AGENT_LABELS=("ocnus.space=$1" "ocnus.card=$2" "ocnus.tab=$3")
}

# Say a note that still needs the human, and keep it in START_NOTES. `task
# start` records the notes it kept as its start row's flags (record_start), so
# that `task log` shows them once the tab that printed them has gone. `task
# new` says its notes the same way, and records none.
START_NOTES=()
start_note() {
  START_NOTES+=("$1")
  say "  note      $1"
}

# Print the herdr.space label of the terminal $1, or fail when it has none.
herdr_space_of() {
  local id
  id=$(hc_cmd get "$1" --json 2>/dev/null | jq -r '.labels["herdr.space"] // empty' 2>/dev/null) || return 1
  [ -n "$id" ] || return 1
  printf '%s\n' "$id"
}

# Whether this runs in a chat ocnus runs: herdr-core names the terminal of
# every command it runs in HC_TERMINAL_ID, and every chat `ocnus brainstorm`
# starts is labelled $BRAINSTORM_LABEL (brainstorm_start, in brainstorm.sh),
# with its space's name or the Dashboard's key, whatever kind of chat it is.
# It fails with no terminal, no answer from hc, or no such label.
in_chat() {
  local chat=''
  [ -n "${HC_TERMINAL_ID:-}" ] || return 1
  chat=$(hc_cmd get "$HC_TERMINAL_ID" --json 2>/dev/null |
    jq -r --arg k "$BRAINSTORM_LABEL" '.labels[$k] // empty' 2>/dev/null) || return 1
  [ -n "$chat" ]
}

# Whether this runs in a card's agent's terminal, as in_chat asks of a chat's:
# every agent's terminal carries the ocnus.card label (agent_labels),
# whatever its phase, as a write-up agent's does when it runs `task start`
# once its card is approved. It fails with no terminal, no answer from hc, or
# no such label, as in a terminal of the human's own.
in_agent() {
  local card=''
  [ -n "${HC_TERMINAL_ID:-}" ] || return 1
  card=$(hc_cmd get "$HC_TERMINAL_ID" --json 2>/dev/null |
    jq -r '.labels["ocnus.card"] // empty' 2>/dev/null) || return 1
  [ -n "$card" ]
}

# Print the id of the Herdr space that a space's new agent terminal goes in,
# for its herdr.space label: the one the space's terminals are already in, so
# that the Herdr app shows them together. It is the herdr.space of a live
# terminal labelled with the space, else of a live terminal whose folder is in
# the space's folder, as one the app opened there has, else a new id, of which
# the app makes a new space. The labels are read with jq; without it the id is
# new.
#   space_herdr_id <space> <space folder>
space_herdr_id() {
  local name=$1 dir=$2 t id
  if command -v jq >/dev/null 2>&1; then
    for t in $(hc_cmd ls --json --label "ocnus.space=$name" 2>/dev/null |
        jq -r '.terminals[]? | .address // empty' 2>/dev/null); do
      if id=$(herdr_space_of "$t"); then printf '%s\n' "$id"; return 0; fi
    done
    for t in $(hc_cmd ls --json 2>/dev/null |
        jq -r --arg dir "$dir" '.terminals[]? | select((.cwd // "") as $c | $c == $dir or ($c | startswith($dir + "/")))
          | .address // empty' 2>/dev/null); do
      if id=$(herdr_space_of "$t"); then printf '%s\n' "$id"; return 0; fi
    done
  fi
  new_herdr_id sp
}

# Print the first string value of the key $1 in the JSON $2, read without jq:
# tab.new's "terminal": "t8", or hc run's "address":"t9".
json_value() {
  printf '%s\n' "$2" | grep -o "\"$1\": *\"[^\"]*\"" | head -n 1 | sed 's/^[^:]*: *"//; s/"$//'
}

# Open an agent's tab: a terminal in herdr-core that runs the agent, and that
# the Herdr app shows as a tab in the space. It is the one way an agent's tab
# is opened. It leaves the terminal's address in AGENT_TERMINAL, or nothing
# when it is not known, and in AGENT_IN_APP whether the app opened it. When no
# tab could be opened it fails, with why in AGENT_ERROR, so that the caller can
# say what it had made by then.
#   open_agent_tab <space> <space folder> <folder> <tab name> <card> <first message> <argv...>
# The argv is what the tab runs, and the first message goes after it: the
# harness and its flags, then the agent's first message, for `task new`; a
# command that takes none, given '' as its first message, for `task start`.
#
# While the app answers, the app opens the tab, as it always has: show_space
# selects or makes the space, tab.new opens the tab there, and hc puts
# ocnus's labels on the terminal tab.new names. With AGENT_FOCUS 0, as
# `task new --no-focus` sets it, Herdr keeps showing what it shows: the
# space is found, or made with focus false (herdr_space_behind, in
# space.sh), and tab.new opens the tab in it, named by its id, with focus
# false too. A tab nobody asked for at that moment opens so: `task start`
# sets it with --no-focus, which the chain gives every start it runs
# (chain_start, in chain.sh), and when run in a card's agent's terminal
# (in_agent), as a write-up agent runs it once its card is approved, and
# `task new` sets it in a chat's (in_chat).
#
# While the app does not answer, herdr-core starts the terminal
# itself, with ocnus's labels and Herdr's own two, herdr.space and
# herdr.tab, which make the app show it as a tab of that space once it is
# opened (see Herdr's AGENTS.md). Its command is the
# wrapper Herdr's tab.new puts around an argv, as `hc get` shows for a tab the
# app opened: the login shell runs the argv, then takes its place, so that the
# tab is left with a shell when the agent ends. --no-parent keeps the agent
# running when the terminal that started it ends, since hc otherwise ends a
# terminal with the one it was started from.
AGENT_TERMINAL='' AGENT_IN_APP=0 AGENT_ERROR='' AGENT_FOCUS=1
open_agent_tab() {
  local name=$1 dir=$2 folder=$3 tab=$4 card=$5 message=$6 out arg argv='' task='' behind='' shell space_id tab_id label
  local run=()
  shift 6
  AGENT_TERMINAL='' AGENT_IN_APP=0 AGENT_ERROR=''
  agent_labels "$name" "$card" "$tab"
  if herdr_running; then
    if [ "$AGENT_FOCUS" = 0 ]; then
      if ! herdr_space_behind "$name" "$dir"; then
        AGENT_ERROR="could not find or make the space for '$name' in Herdr, so no agent was started."
        return 1
      fi
      behind=",\"space\":\"$(json_str "$HERDR_SPACE")\",\"focus\":false"
    elif ! (show_space "$name" "$dir"); then
      AGENT_ERROR="could not show the space for '$name', so no agent was started."
      return 1
    fi
    # No `space` argument but with AGENT_FOCUS 0: the tab goes in the
    # selected space, which show_space has just selected or made. The first
    # message is tab.new's task, which Herdr puts at the end of the argv; with
    # none there is no task.
    for arg in "$@"; do argv=${argv:+$argv,}"\"$(json_str "$arg")\""; done
    [ -z "$message" ] || task=",\"task\":\"$(json_str "$message")\""
    if ! out=$(herdr_app do tab.new "{\"name\":\"$(json_str "$tab")\",\"folder\":\"$(json_str "$folder")\",\"argv\":[$argv]$task$behind}" 2>/dev/null); then
      AGENT_ERROR="could not open a tab for $card. Is Herdr open?"
      return 1
    fi
    AGENT_IN_APP=1
    AGENT_TERMINAL=$(json_value terminal "$out")
    # The agent is running in its tab by now, so a terminal that cannot be
    # labelled is a note, never a failure.
    [ -n "$AGENT_TERMINAL" ] && hc_cmd label "$AGENT_TERMINAL" "${AGENT_LABELS[@]}" >/dev/null 2>&1 ||
      start_note "could not label the tab's terminal in herdr-core; the agent is running in the tab"
    return 0
  fi
  # Each of these says why on its own when it fails.
  AGENT_ERROR="could not start the agent for $card in herdr-core"
  space_id=$(space_herdr_id "$name" "$dir") || return 1
  tab_id=$(new_herdr_id tb) || return 1
  shell=${SHELL:-/bin/sh}
  run=(run --bg --json --keep --no-parent --cwd "$folder")
  for label in "${AGENT_LABELS[@]}" "herdr.space=$space_id" "herdr.tab=$tab_id"; do run+=(--label "$label"); done
  [ -z "$message" ] || set -- "$@" "$message"
  # shellcheck disable=SC2016
  if ! out=$(hc_cmd "${run[@]}" -- "$shell" -lic '"$@"; exec "$0" -li' "$shell" "$@" 2>&1); then
    AGENT_ERROR="$AGENT_ERROR${out:+: $out}"
    return 1
  fi
  AGENT_ERROR=''
  AGENT_TERMINAL=$(json_value address "$out")
}

# Whether the quick path has been taken for a card since its last start: a
# new row with quick next, or a row of the quick step, whatever it said, is
# later than the card's latest start row, when it has one. The quick step's
# rows say it asked, refused the card, or handed it on to the full write-up,
# and a new row with quick next alone says its tab was closed before it
# recorded anything. Whichever, the quick step may have written its
# sections, and refuses a card that has them. The start of the task the
# card's approval makes ends it, as for a build step's hand-back
# (handed_back, in close.sh). Without the store, it has not.
#   quick_ran <space> <card ID, in upper case>
quick_ran() {
  have_sqlite && [ -f "$STORE" ] || return 1
  [ "$(store "$STORE" "select coalesce((select step != 'start'
    from handoffs where space = $(sql_str "$1") and card = $(sql_str "$2")
      and (step in ('quick', 'start') or (step = 'new' and next = 'quick'))
    order by id desc limit 1), 0);" 2>/dev/null)" = 1 ]
}

# Whether a card's research step has handed it on to define since its last
# start: of the card's research rows and start rows, the latest is a
# research row, done with define next. Its Research section has the things
# the human approved then, and define, plan and breakdown write the card up
# from them, so the research label of the Flow group, which no step takes
# off, does not start it at the research step again. A research round that
# has not handed on, as a second one the breakdown approval sent the card
# back to (change research), whose tab was closed as it asked, is the latest
# research row, so the label goes on taking the card there. The start of
# the task the card's approval makes ends it, as quick_ran's. Without the
# store, it has not.
#   research_ran <space> <card ID, in upper case>
research_ran() {
  have_sqlite && [ -f "$STORE" ] || return 1
  [ "$(store "$STORE" "select coalesce((select step = 'research' and status = 'done' and next = 'define'
    from handoffs where space = $(sql_str "$1") and card = $(sql_str "$2")
      and step in ('research', 'start')
    order by id desc limit 1), 0);" 2>/dev/null)" = 1 ]
}

# Refuse the card $2 of the space $1 at task new, since its write-up has
# been approved and its build phase has not started, as $3 says it is known,
# after "approved" and before ", so", or nothing for its latest row here: it
# never returns. It names how to go on, by what one question to Linear says
# of the card's sub-issues (holder_open_subs, in linear-holder.sh). A card
# with none goes on with task start for itself. A card with any, open or
# not, as the chain counts them, was sliced, and is built in its slices,
# each started in a task of its own, as the approval and the chain start
# them, never as itself: task start for it would make a second task for the
# whole card beside its slices. So the refusal names its open slices, and
# task start for a slice, or, when none is open, says that each is done or
# canceled, so that the card has nothing left to start: its own latest row
# stays its approval once its slices have merged, in a team with no map,
# which never records the merge of the whole card (merge_whole, in
# handoff.sh). A slice has no sub-issues of its own, so it is named task
# start for itself. When Linear cannot be asked, as with no key saved, the
# refusal says so, and names task start for the card unless it was sliced,
# and for each slice if it was.
#   refuse_approved <space> <card ID, in upper case> <how it is known, or nothing>
refuse_approved() {
  local name=$1 card=$2 said='' sub='' subs=()
  said="$card's write-up has been approved$3, so it is not written up again, and no agent was started."
  holder_open_subs "$card" ||
    die "$said $HOLDER_WHY. So it is not known whether it was sliced. Unless it was, start it with: ocnus task start $name $card, and if it was, start each of its slices that has not started in its place, with: ocnus task start $name <slice>. Nothing was changed."
  [ "$HOLDER_ALL_SUBS" != '[]' ] ||
    die "$said Its build phase has not started: start it with: ocnus task start $name $card. Nothing was changed."
  if [ "$HOLDER_SUBS" = '[]' ]; then
    while IFS= read -r sub; do subs+=("$sub"); done < <(jq -r '.[]' <<< "$HOLDER_ALL_SUBS")
    die "$said It was sliced, and none of its slices is open, as each is done or canceled in Linear: $(and_list ${subs[@]+"${subs[@]}"}). So it has nothing left to start. Nothing was changed."
  fi
  while IFS= read -r sub; do subs+=("$sub"); done < <(jq -r '.[]' <<< "$HOLDER_SUBS")
  die "$said It was sliced, so it is built in its slices, each in a task of its own, not as itself: $(and_list ${subs[@]+"${subs[@]}"}). Go on with a slice in its tab, or start one that has not started with: ocnus task start $name <slice>. Nothing was changed."
}

# Start writing a card up: a tab in the space, in the space's folder, running
# an agent whose first message names the card and the skills. The tab is a
# terminal in herdr-core, opened by the Herdr app while it is open, and by
# herdr-core itself while it is not (open_agent_tab).
# It makes no branch, worktree or task folder; `task start` does that once the
# card has a type.
#
# A card whose write-up has been approved is not written up again, which
# would start that write-up over from define: it is refused, whatever its
# options or its Flow label, before anything is opened, made or recorded.
# One whose build phase has not started is refused naming task start,
# which starts it: its latest row here is its approval, at breakdown or at
# the quick step, or the chain's question at its start or its answer
# (approved_unstarted, in handover.sh), or, with no row here, as a slice
# has none until it starts, Linear has it held by this machine from its
# approval (holder_unstarted, in linear-holder.sh). A card that was sliced,
# whose own latest row stays its approval while its slices are built, is
# refused naming its open slices instead, since it is built in them, never
# as itself (refuse_approved). One in its build phase,
# whose latest row is at a step from start on (write_up_step, in
# agents.sh), is refused naming task resume, which brings its session
# back. A quick card its build step handed back for the full write-up
# (handed_back) is written up in full, as below. A card whose latest row is
# its handover, which holder_check judges, or whose run has ended, merged
# or closed, which this begins again, is not refused (handover_state).
#
# With --research, for a card with the research label of the Flow group, or
# for a card Linear says is still typed research, the write-up starts at the
# research step: the same agent, in the same tab, on
# the same profile, with the research step's skill before define, plan and
# breakdown, and the research first message. The research step answers the
# card's question on the card and asks the human which of the things it
# found to do, then the session writes the card up from the approved list.
# Its log starts with research next, which is how every command after this
# tells a researched card (close_kind, in close.sh). --research with --quick
# is refused, and a flag wins over the Flow label that asks for the other
# path: --quick takes the quick path on a card with the research label, or
# typed research, which the quick step then gives a type of its own, and
# --research the research step on a card with the quick label. A card typed
# research that has the quick label of the Flow group is refused without
# either of them, since the two ask for different paths. The research label
# picks the research step once the cards handed back for the full write-up
# are taken out, as the quick label picks the quick path, so that the card
# list's Start, which runs a plain `task new`, takes the path the human gave
# the card in Linear.
#
# Once a card's write-up has gone past where its Flow label or a research
# type starts it, the label and the type are set aside until the approval
# at the end of its write-up starts its task: once the quick path has been
# taken for it (quick_ran), or once its research step has handed it on to
# define (research_ran), whichever path took it there. Then a plain `task
# new` writes it up in full, and only --quick or --research takes the path
# again.
#
# A researched card keeps its research task from its research step until
# its approval, and every command after this tells it by its latest new row
# (close_kind and card_researched, in close.sh). So while that task is
# there, `task new` starts no other path for the card, which would record a
# new row without research next and leave the task to stop `task start`: it
# refuses the card, with or without --quick, before anything is made, and
# says to go on in its tab or with `task resume`, which brings its session
# back. With --research, or the label, its research path refuses it for the
# task too.
#
# A researched card's research step runs code in a task of its own, which
# this makes as `task start` makes one, from each repo's latest default
# branch, but with each worktree detached there, so that no branch is made:
# the agent can run code, such as tests that fail, and leave each repo's own
# checkout as it was. Its tab starts in the space's folder, as every
# write-up tab does, and the agent works in the task by its path, so that
# the task can be thrown away under a live session. A card has one task, so
# a card that has one still, where its agent works or was left, is refused
# before anything is made. The task is thrown away once the card is
# approved, as `task handoff` records the approval (handoff.sh), or once the
# card is closed before then (close.sh), and when no tab can be opened for
# it, it is removed at once.
#
# With --quick, the write-up agent starts with the quick path's skill and
# first message, in the same tab, with the same profile, and its log starts
# with quick next. So it does without --quick for a card whose label in the
# Flow group is quick, read from the same answer as its type (check_card), so
# that the card list's Start, which runs a plain `task new`, takes the path
# the human gave the card in Linear.
#
# --quick on a card with no label in the Flow group puts its quick label on
# the card in Linear, with the saved key (linear_flow_mark, in
# linear-write.sh), and --research its research label, so that the card
# shows the path it took, as one labelled by hand does, and no agent ever
# sets the label. It is written once every check that can stop this has
# passed, a researched card's task made, just before the tab is opened. It
# never stops the card: when the label cannot be written, as with no key
# saved, a key that can only read, Linear out of reach or a team with no
# such label in a Flow group, or when the card's labels could not be read, a
# note says why, and the card takes its path anyway.
#
# The new row it records says which path it took and what decided it, as its
# summary: --quick, --research, the card's Flow label, the build step's
# hand-back, the research type, or none of them, and that it put the quick
# or the research label on the card, when it did. Its flags say why the
# card's labels were not read, when they were not, such as no Linear key
# saved, and why the label was not written, when it was not (record_start,
# in handoff.sh).
#
# A quick card whose build step handed it back for the full write-up, its
# latest hand-off being build done with define next (handed_back, in
# close.sh), is written up in full as any card is, whatever its Flow label
# says, in a new write-up tab, and its task is thrown away: once the tab is
# open, `task close --task` is started for it, detached, as `task start`
# starts the put-away of a write-up session (start_close). It waits for the
# turn of the build agent, which ran this, to end. Before anything is
# opened, the task is checked: one that cannot be thrown away, as when its
# branch was pushed, stops this, saying why, with nothing changed
# (discard_task, in finish.sh). Its Flow label stays set aside until the
# approval at the end of that write-up starts a new task, so a `task new`
# run again before then, as when its tab was closed, writes it up in full
# too, though its latest row is then a new one (handed_back without latest).
#
# Once the quick path has been taken for a card, its Flow label is set
# aside until the approval at the end of its write-up starts its task
# (quick_ran): without --quick, the card is written up in full, whatever the
# label says, and so is a card still typed research.
# So a quick label, the human's or the one --quick put on, never sends a
# card back to the quick step, which would refuse it for the sections the
# first quick step or the full write-up has made, and only --quick runs the
# quick step again.
#
# With --no-focus, the card's tab opens without Herdr showing it, nor the
# space it is in, and Herdr keeps showing what it shows (open_agent_tab):
# the card list and the Cards panel start a card so while the Dashboard
# shows, so that it stays. Run in a chat's terminal (in_chat), as a chat
# runs it, the tab opens so with or without --no-focus, so that Herdr keeps
# showing the chat. Run anywhere else, the tab opens without it as before.
TASK_NEW_USAGE='ocnus task new <space> <card> [--quick | --research] [--no-focus]'
task_new() {
  local name=${1:-} card='' quick=0 research=0 dir skill prompt skills=$CARD_SKILLS first=$CARD_PROMPT profile=$CARD_PROFILE kind=''
  local settings=$CARD_SETTINGS folder repos=() repo task tdir='' back=0 why how='' unread='' unmarked='' out='' rc=0 aside='' mark='' path
  dir=$(space_dir "$name")
  [ "$#" -eq 0 ] || shift
  while [ "$#" -gt 0 ]; do
    case $1 in
      --quick) quick=1 ;;
      --research) research=1 ;;
      --no-focus) AGENT_FOCUS=0 ;;
      -*) die "unknown option for task new: $1. Usage: $TASK_NEW_USAGE" ;;
      *) [ -z "$card" ] || die "task new takes one card. Usage: $TASK_NEW_USAGE"
         card=$1 ;;
    esac
    shift
  done
  [ -n "$card" ] ||
    die "which card? Usage: ocnus task new $name <card> [--quick | --research] [--no-focus], like: ocnus task new $name ABC-122"
  # Research comes before the full write-up, which the quick path takes the
  # place of, so a card takes one or the other.
  [ "$quick" = 0 ] || [ "$research" = 0 ] ||
    die "task new takes --quick or --research, not both: the research step comes before the full write-up, whose place the quick path takes. Nothing was changed."
  [[ $card =~ $CARD_RE ]] ||
    die "'$card' is not a card ID like ABC-122. Give the card's ID: once it is written up, ocnus task start $name <card> names its branch."
  card=$(printf '%s' "$card" | tr '[:lower:]' '[:upper:]')
  # A quick card its build step handed back: its task has to be one that can
  # be thrown away, before anything is started or opened for the write-up.
  if handed_back "$name" "$card" latest; then
    back=1
    why=$(discard_task --check "$dir" "$card" 2>&1) || {
      [ -z "$why" ] || printf '%s\n' "$why" >&2
      die "$card's build step handed it back for the full write-up, but its task cannot be thrown away, as said above, so no write-up tab was opened. Look at what is there, then finish that work another way or remove the task yourself (see guide/tasks/task-finish.md), and run this again. Nothing was changed."
    }
  fi
  # The agent runs in a herdr-core terminal, with the Herdr app open or not,
  # so herdr-core has to be running before anything is opened.
  core_ready
  # A chat that starts a card keeps Herdr on the chat, though it left
  # --no-focus out. hc is asked once herdr-core runs.
  if [ "$AGENT_FOCUS" = 1 ] && in_chat; then AGENT_FOCUS=0; fi
  command -v "$HARNESS" >/dev/null 2>&1 ||
    die "'$HARNESS' is not on your PATH, so there is no harness to start the agent in. Install it, or set OCNUS_HARNESS to the one you use."
  # The card's type picks the agent, so Linear is asked before the skills and
  # the profile of the agent are checked.
  check_card "$card"
  # Nor is anything started for a card another machine holds in Linear: one
  # taken from here is recorded as handed over here first, and a run of it
  # that has ended there holds it for no machine (linear-holder.sh).
  holder_check "$name" "$card" --new || die "$HOLDER_WHY Nothing was started."
  # Nor is a card written up again once its write-up has been approved:
  # one whose build phase has not started, by its latest row or, with no
  # row here, by the attachment holder_check read, goes on with task start,
  # or a sliced one with its slices (refuse_approved), and one in its build
  # phase in its task's tab. A quick card handed back, one handed over and
  # one that has ended are left to what follows, as handover_state leaves
  # the last two.
  if handover_state "$name" "$card"; then
    if approved_unstarted "$HANDOVER_STEP" "$HANDOVER_STATUS" "$HANDOVER_NEXT"; then
      refuse_approved "$name" "$card" ''
    elif [ "$back" = 0 ] && ! write_up_step "$HANDOVER_STEP"; then
      die "$card's write-up has been approved and its build phase has started, so it is not written up again, and no agent was started. Go on in its task's tab, or bring its session back with: ocnus task resume $name $card. Nothing was changed."
    fi
  elif [ -z "$HANDOVER_STEP" ] && [ -n "$HOLDER_META" ] && holder_unstarted "$HOLDER_META"; then
    refuse_approved "$name" "$card" ', as Linear has it held by this machine from its approval'
  fi
  # The label or the research type set aside decides nothing, once the
  # write-up has gone past where either starts the card: aside says which
  # path took it there.
  if [ "$CARD_FLOW" = quick ] || [ "$CARD_FLOW" = research ] || [ "$CARD_TYPE" = research ]; then
    if quick_ran "$name" "$card"; then aside=quick
    elif research_ran "$name" "$card"; then aside=research
    fi
  fi
  if [ "$research" = 1 ]; then
    skills=$RESEARCH_SKILLS first=$RESEARCH_PROMPT kind=research
    case $CARD_FLOW in
      research) how="Took the research step first, since task new was given --research and the card's $FLOW_GROUP label is research." ;;
      quick) how="Took the research step first, since task new was given --research, which wins over the card's $FLOW_GROUP label, quick." ;;
      *) how="Took the research step first, since task new was given --research." ;;
    esac
  elif [ "$quick" = 0 ] && [ "$CARD_TYPE" = research ] && [ -z "$aside" ]; then
    [ "$CARD_FLOW" != quick ] ||
      die "$card is typed research, which starts it at the research step, but it has the quick label of the $FLOW_GROUP group, which starts it on the quick path. Start it with --research for the research step or with --quick for the quick path: ocnus task new $name $card --research. Nothing was changed."
    skills=$RESEARCH_SKILLS first=$RESEARCH_PROMPT kind=research
    how="Took the research step first, since the card is typed research."
    [ "$CARD_FLOW" != research ] || how="Took the research step first, since the card's $FLOW_GROUP label is research."
  elif [ "$quick" = 1 ]; then
    skills=$QUICK_SKILLS first=$QUICK_PROMPT kind=quick
    case $CARD_FLOW in
      quick) how="Took the quick path, since task new was given --quick and the card's $FLOW_GROUP label is quick." ;;
      research) how="Took the quick path, since task new was given --quick, which wins over the card's $FLOW_GROUP label, research." ;;
      *) how="Took the quick path, since task new was given --quick." ;;
    esac
  elif [ "$back" = 1 ] || handed_back "$name" "$card"; then
    how="Took the full write-up, since its build step handed it back for one."
  elif [ "$aside" = quick ]; then
    how="Took the full write-up, since the quick path was taken for it already, and only --quick takes it again."
  elif [ "$aside" = research ]; then
    how="Took the full write-up, since its research step was taken already, and only --research takes it again."
  elif [ "$CARD_FLOW" = quick ]; then
    skills=$QUICK_SKILLS first=$QUICK_PROMPT kind=quick
    how="Took the quick path, since the card's $FLOW_GROUP label is quick."
  elif [ "$CARD_FLOW" = research ]; then
    skills=$RESEARCH_SKILLS first=$RESEARCH_PROMPT kind=research
    how="Took the research step first, since the card's $FLOW_GROUP label is research."
  else
    how="Took the full write-up, since neither the card's $FLOW_GROUP label nor --quick asked for the quick path."
  fi
  # A researched card's write-up keeps its research task until its
  # approval, so no other path is started while it is there.
  if [ "$kind" != research ] && [ "$(close_kind "$name" "$card")" = research ]; then
    task_folders "$dir" "$card" any
    [ "${#TASK_FOLDERS[@]}" = 0 ] ||
      die "$card was researched, and its write-up keeps its research task, at ${TASK_FOLDERS[0]}, until its approval, so no other agent was started. Go on in its tab, $card, or bring its session back with: ocnus task resume $name $card. Nothing was changed."
  fi
  [ -z "$CARD_UNREAD" ] || unread="Could not read the card's labels in Linear: $CARD_UNREAD."
  for skill in $skills; do
    [ -f "$SKILLS_HOME/$skill/SKILL.md" ] ||
      die "the $skill skill is not in $SKILLS_HOME, so the agent could not use it. Run: ocnus update"
  done
  profile_args "$profile" "$settings" "$name" "$card" write-up
  # claude is told the ID of its session, so that ocnus knows which
  # conversation is this card's write-up agent's (sessions.sh).
  session_new
  [ -f "$first" ] || die "the agent's first message is missing from $first"
  prompt=$(sed -e "s/{card}/$card/g" -e "s/{space}/$name/g" "$first")
  [ -z "$CARD_NOTE" ] || say "$CARD_NOTE"
  # A researched card's task is checked, and its repos fetched, before
  # anything is made. Its name is the one a branch of the card would end in,
  # and anything at one of the card's names in the space's tasks is its task:
  # a folder, a link or a plain file, even a link that leads nowhere
  # (task_folders' any rule, in finish.sh), so that nothing there is in the
  # way of the task made here.
  if [ "$kind" = research ]; then
    task_folders "$dir" "$card" any
    [ "${#TASK_FOLDERS[@]}" = 0 ] ||
      die "$card has a task already, at ${TASK_FOLDERS[0]}, so no second agent was started. Its research step works there, or it was left when the card's session stopped: go on in its tab, $card, or throw the task away and run this again (see guide/tasks/research-cards.md). Nothing was changed."
    while IFS= read -r repo; do repos+=("$repo"); done < <(space_repos "$dir")
    for repo in ${repos[@]+"${repos[@]}"}; do
      is_repo "$repo" || die "$repo is missing or is not a git repo (see: ocnus status)"
    done
    task=$(task_slug "$card" "$CARD_TITLE")
    tdir=$dir/tasks/$task
    task_bases '' ${repos[@]+"${repos[@]}"}
  fi

  sync_links "$dir"
  # `space new` does this too. Here it covers a space made before it did,
  # or on a day Claude Code's file could not be written. It comes before the
  # tab, because the agent meets the trust question the moment it starts.
  trust_space "$name"
  # The tab starts in the space's folder, a researched card's too, whose
  # research step works in its task by the task's path. Until the tab is
  # open, a failure removes the task (task_make).
  folder=$dir
  if [ "$kind" = research ]; then
    say "Making task '$task' for $card in $tdir, on no branch, for its research step: it is thrown away once the card is approved or closed"
    task_make "$tdir" '' ${repos[@]+"${repos[@]}"}
  fi
  # --quick puts the quick label on a card with none in the Flow group, and
  # --research the research label, now that nothing but the tab can stop
  # this, and the card starts whether or not it could. A card whose labels
  # were not read is not asked again.
  [ "$quick" = 0 ] || mark=quick path='takes the quick path'
  [ "$research" = 0 ] || mark=research path='starts at the research step'
  if [ -n "$mark" ] && [ -z "$CARD_FLOW" ]; then
    if [ -n "$CARD_UNREAD" ]; then
      unmarked=$CARD_UNREAD
    else
      rc=0
      out=$(linear_flow_mark "$card" "$mark" 2>&1) || rc=$?
      case $rc in
        0) how="$how Put the $mark label of the $FLOW_GROUP group on the card." ;;
        2) unmarked='no Linear key is saved' ;;
        # Only the first sentence of why, as check_card keeps it.
        *) out=$(first_sentence "$out")
           unmarked=${out:-Linear could not be asked}
           [ "$rc" != 4 ] ||
             unmarked="$unmarked. Make a label group called $FLOW_GROUP with a label called $mark in it, among team ${card%-*}'s labels or the workspace's in Linear's settings" ;;
      esac
    fi
    [ -z "$unmarked" ] ||
      say "  note      did not put the $mark label of the $FLOW_GROUP group on $card in Linear: $unmarked. It $path anyway."
  fi
  # The tab is named after the card. The argv is env's words, the harness
  # and its profile's flags, the session's flag, then the agent's first
  # message.
  open_agent_tab "$name" "$dir" "$folder" "$card" "$card" "$prompt" ${AGENT_ENV[@]+"${AGENT_ENV[@]}"} \
    "$HARNESS" ${PROFILE_ARGS[@]+"${PROFILE_ARGS[@]}"} ${SESSION_ARGS[@]+"${SESSION_ARGS[@]}"} ||
    die "$AGENT_ERROR${tdir:+ The task made for it was removed.}"
  UNDO_DIR=''
  trap - EXIT INT TERM
  # Why the label was not written goes on the row with why the labels were
  # not read, after it.
  [ -z "$unmarked" ] || unread="${unread:+$unread }Did not put the $mark label of the $FLOW_GROUP group on the card: $unmarked."
  record_start "$name" "$card" "${kind:-define}" "$how" "$unread"
  session_record "$name" "$card" write-up "$HARNESS" "$SESSION" "$(profile_hash "$profile")"
  # An agent is open now, so recording, when it is on, starts (host.sh), and
  # ocnus's watch on the merges, while a card waits on one or its catch-up
  # is due (merges.sh).
  host_wake
  merges_wake
  if [ "$AGENT_IN_APP" = 1 ]; then
    say "Started $card in the space for '$name'"
  else
    say "Started $card in herdr-core${AGENT_TERMINAL:+, in terminal $AGENT_TERMINAL}, since the Herdr app is not open. Opening Herdr shows it as a tab."
    [ -z "$AGENT_TERMINAL" ] || say "  attach    to see it here: hc attach $AGENT_TERMINAL"
  fi
  # The write-up tab is open, so the task the build step handed back goes.
  [ "$back" = 0 ] || start_close "$name" "$card" "$dir" task
  case $kind in
    research) say "The agent researches the card's question on the card and asks you which of the things it found to do, then writes the card up from your choice and asks you to approve it." ;;
    quick) say "The agent writes the card up on the quick path, then asks you to approve it." ;;
    *) say "The agent writes the card up, then asks you to approve it." ;;
  esac
}

# `task start` makes a folder in a space's tasks/ folder, named after its
# branch's description, holding one git worktree per repo of the space:
#   tasks/abc-122-short-title/api   a worktree of api on feat/abc-122-short-title
# `task new` makes one the same way for a researched card's research step,
# named as a branch of the card would be, with each worktree detached at its
# repo's default branch, on no branch.

# Branch names follow Conventional Branch 1.1.0 (https://conventionalbranch.org):
# <type>/<description>. Trunk names (main, master, develop) have no type, so
# they do not match.
BRANCH_RE='^(feature|feat|bugfix|fix|hotfix|release|chore|ai|claude|codex|copilot|cursor)/[a-z0-9]+(\.[a-z0-9]+)*(-[a-z0-9]+(\.[a-z0-9]+)*)*$'

valid_branch() { [[ ${1:-} =~ $BRANCH_RE ]]; }

# A task's name is its branch without the type.
task_name() { printf '%s\n' "${1#*/}"; }

# The first four words of a card's title, on stdin, in lowercase and joined
# by hyphens: "Export orders as CSV" is export-orders-as-csv. a, an and the
# are left out, and an apostrophe joins its word ("Ada's" is adas). Anything
# else that is not a plain letter or digit ends a word, because a branch name
# cannot hold it. Every letter is spelled out, as in valid_group, and the
# bytes are read in the C locale, so no locale changes what a letter is.
short_name() {
  local word short='' n=0
  for word in $(LC_ALL=C sed -e "s/'//g" -e "s/’//g" |
      LC_ALL=C tr -c 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789' ' ' |
      LC_ALL=C tr 'ABCDEFGHIJKLMNOPQRSTUVWXYZ' 'abcdefghijklmnopqrstuvwxyz'); do
    case $word in a | an | the) continue ;; esac
    short=${short:+$short-}$word
    n=$((n + 1))
    [ "$n" -lt 4 ] || break
  done
  printf '%s' "$short"
}

# A card's task's name: its ID in lower case, then the short name of its
# title, as in abc-122-export-orders-as-csv, or its ID alone for a title with
# no plain words. A card's branch is its type, a slash, then this, so the
# name of a task `task start` makes is its branch's without the type; a
# researched card's research task, which `task new` makes, has no branch.
#   task_slug <card ID> <title>
task_slug() {
  local short
  short=$(printf '%s' "$2" | short_name)
  printf '%s%s\n' "$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')" "${short:+-$short}"
}

# Name the branch a card's task is on, <type>/<card ID>-<short name>: like
# feat/abc-122-export-orders-as-csv. It leaves the branch in BRANCH, in
# BRANCH_NOTES what `task start` says about where the type and title came
# from and whether the card's blockers were checked, in CARD_PARENT the card
# it was sliced from, as Linear names it, or nothing when it has none or
# Linear was not asked, and in CARD_STATUS the name of the card's status in
# Linear, or nothing. CARD_OPEN is the cards that block it or its parent and
# are not done yet, as a JSON list of {id, status, of} (CARD_SHAPE), or
# nothing when every one is done or Linear was not asked. Done is in a
# completed status, or for a card of a team with a map, its merge recorded
# in any space too, wherever its map has put it (moves_records, in
# moves.sh); when a map or the store cannot be read, a blocker goes by its
# status alone, so that it still holds the card. With stacking on,
# the slice below, once its review step has handed on to pr, is not among
# them, but in STACK_BELOW (stack_below, in stack.sh), which is empty
# otherwise. It runs in the main shell, not in $( ), so that it can leave
# them, and every stop is before anything is made.
#   card_branch <space> <card ID, in upper case> [<type> <title>]
#
# Without a type and title, it asks Linear, and stops when Linear cannot be
# asked, has no such card, or the card has no type. With them, Linear still
# wins when it can be asked: Linear's type and title name the branch, by the
# same checks, with a note for each given one that differs. With no key
# saved, or a Linear that cannot be asked (a rejected key, no network, no
# curl or jq), the given ones name it, with a note on why, and a note that
# the blockers were not checked.
BRANCH='' BRANCH_NOTES=() CARD_PARENT='' CARD_STATUS='' CARD_OPEN=''
card_branch() {
  local name=$1 card=$2 given_type=${3:-} given_title=${4:-} found out rc=0 type title branch parent records
  BRANCH='' BRANCH_NOTES=() CARD_PARENT='' CARD_STATUS='' CARD_OPEN='' STACK_BELOW='' STACK_UNASKED=''
  if [ -z "$given_type" ]; then
    [ -n "${LINEAR_API_KEY:-}" ] ||
      die "no Linear key is saved, so ocnus cannot read $card's type and title in Linear. Save a key with ocnus linear key (make one in $KEY_PLACE), or give the type and title: ocnus task start $name $card --type <type> --title '<title>'"
    found=$(linear_card "$card") || exit 1
  else
    # Only 0 prints anything on stdout, and only 3 on stderr, so the two
    # together are the card on 0 and why on 3.
    out=$(linear_card_known "$card" 2>&1) || rc=$?
    case $rc in
      0) found=${out##*$'\n'} ;;
      1) die "Linear has no card $card that the saved key can see. Check the ID, then run this again." ;;
      2) found=''
         BRANCH_NOTES+=("the branch is named from the type and title given, since no Linear key is saved") ;;
      *) found=''
         # Only the first sentence: the rest is advice for a command that
         # stops, and this one goes on.
         out=$(first_sentence "$out")
         BRANCH_NOTES+=("the branch is named from the type and title given, since Linear could not be asked${out:+: $out}") ;;
    esac
  fi
  if [ -n "$found" ]; then
    type=$(printf '%s' "$found" | jq -r '.type // empty')
    [ -n "$type" ] ||
      die "$card has no type in Linear, so its branch cannot be named. Write the card up first: ocnus task new $name $card"
    title=$(printf '%s' "$found" | jq -r '.title')
    # Only a card ID: it is looked for among the space's tabs.
    parent=$(printf '%s' "$found" | jq -r '.parent // empty')
    [[ ! $parent =~ $CARD_RE ]] || CARD_PARENT=$(printf '%s' "$parent" | tr '[:lower:]' '[:upper:]')
    # Linear's text, made plain, as task ls makes it, for task start to say.
    CARD_STATUS=$(printf '%s' "$found" | jq -r "$PLAIN_DEF"' .status // empty | plain')
    # A blocker not done yet holds the card. One that is done holds nothing.
    records=$(moves_records 2>/dev/null) || records='{"teams":[],"spaces":{}}'
    CARD_OPEN=$(printf '%s' "$found" |
      jq -c --argjson records "$records" "$PLAIN_DEF"'
        def landed: (((.id | strings) // "") | ascii_upcase) as $id | ($id | sub("-[0-9]+$"; "")) as $team
          | any($records.teams[]; . == $team) and any($records.spaces[]?.merged[]?; . == $id);
        [.blockers[]? | select(.type != "completed" and (landed | not))
        | {id: (.id | plain), status: (.status | plain), of: (.of | plain)}] | select(length > 0)')
    # With stacking on, the slice below holds it no more once its review
    # step has handed on to pr.
    stack_below "$name" "$found"
    if [ "$(printf '%s' "$found" | jq -r '.blockersCut')" = true ]; then
      BRANCH_NOTES+=("$card or the card it was sliced from has more relations in Linear than ocnus reads, so a card that blocks it may not have been checked")
    fi
    # The notes are said only once the branch is made, so a type of
    # Linear's that no branch can hold stops below before any is said.
    if [ -n "$given_type" ] && [ "$given_type" != "$type" ]; then
      BRANCH_NOTES+=("the type given is $given_type, but $card's in Linear is $type: the branch is named from Linear's")
    fi
    if [ -n "$given_type" ] && [ "$given_title" != "$title" ]; then
      # Linear's title is anyone's text, so it is made plain, as task ls makes it.
      BRANCH_NOTES+=("the title given is not $card's in Linear, which is '$(printf '%s' "$found" | jq -r "$PLAIN_DEF"' .title | plain')': the branch is named from Linear's")
    fi
  else
    type=$given_type title=$given_title
    # The reason is in the note above: Linear was not asked.
    BRANCH_NOTES+=("$card's blockers were not checked, since Linear was not asked: it starts whether or not a card that blocks it is done")
  fi
  branch=$type/$(task_slug "$card" "$title")
  valid_branch "$branch" ||
    die "$card's type in Linear is '$type', which is not a branch type, so its branch cannot be named. Set its type to feat, fix or chore (see https://conventionalbranch.org)."
  BRANCH=$branch
}

has_origin() { git -C "$1" remote get-url origin >/dev/null 2>&1; }
resolves() { git -C "$1" rev-parse -q --verify "$2^{commit}" >/dev/null 2>&1; }

# Print the ref a repo's new task branch is cut from: the remote's default
# branch, or the local one in a repo with no origin.
base_ref() {
  local repo=$1 ref
  if has_origin "$repo"; then
    ref=$(git -C "$repo" symbolic-ref -q --short refs/remotes/origin/HEAD 2>/dev/null) || ref=
    for ref in ${ref:+"$ref"} origin/main origin/master; do
      if resolves "$repo" "$ref"; then printf '%s\n' "$ref"; return; fi
    done
  fi
  for ref in main master; do
    if resolves "$repo" "refs/heads/$ref"; then printf '%s\n' "$ref"; return; fi
  done
  git -C "$repo" rev-parse --abbrev-ref HEAD
}

# Fetch each repo of a task, then find the ref each one's worktree starts
# from (base_ref), into TASK_BASES, in the order of the repos, or stop before
# anything is made. The fetch comes first, so that the task starts from the
# latest default branch, and so that the check on a branch sees what is on
# the remote: with a branch given, it stops when a repo has it already, here
# or on its remote. A researched card's research task has none.
#   task_bases <branch, or ''> <repo>...
TASK_BASES=()
task_bases() {
  local branch=$1 repo base what=branch
  shift
  [ -n "$branch" ] || what=worktree
  TASK_BASES=()
  for repo in "$@"; do
    has_origin "$repo" || continue
    git -C "$repo" fetch -q origin 2>/dev/null ||
      say "  warning: could not fetch ${repo##*/}; starting from what is local"
  done
  for repo in "$@"; do
    if [ -n "$branch" ] && { resolves "$repo" "refs/heads/$branch" || resolves "$repo" "refs/remotes/origin/$branch"; }; then
      die "branch '$branch' already exists in ${repo##*/}"
    fi
    base=$(base_ref "$repo" 2>/dev/null) && resolves "$repo" "$base" ||
      die "${repo##*/} has no commit to start a $what from"
    TASK_BASES+=("$base")
  done
}

# What the current `task start` is in the middle of making, so that it can be
# removed if the run fails or is interrupted. Empty when nothing is half-made.
# A run that makes several tasks, as task pickup makes one for each slice of
# a stack, keeps each task made before the current one in UNDO_DONE, a line
# each: its folder, its branch and its repos, separated by the unit
# separator.
UNDO_DIR='' UNDO_BRANCH=''
MADE=()   # the repos a worktree has been started in
UNDO_DONE=()

# Remove a half-made task, and each task made before it in the same run
# (UNDO_DONE). The task folder and the branch did not exist before the run
# (task_start and task_new check both, as task_pickup does for each), so
# this never removes someone's work. A researched card's research task has
# no branch to delete.
task_undo() {
  local tdir=$UNDO_DIR branch=$UNDO_BRANCH done line parts
  [ -n "$tdir" ] || return 0
  UNDO_DIR=''
  task_unmake "$tdir" "$branch" ${MADE[@]+"${MADE[@]}"}
  for line in ${UNDO_DONE[@]+"${UNDO_DONE[@]}"}; do
    parts=()
    while IFS= read -r -d $'\x1f' done; do parts+=("$done"); done <<< "$line"$'\x1f'
    task_unmake ${parts[@]+"${parts[@]}"}
  done
  UNDO_DONE=()
}

# Remove one task task_make made: each repo's worktree in it, and the branch
# in each, then the folder.
#   task_unmake <the task's folder> <branch, or ''> <repo>...
task_unmake() {
  local tdir=$1 branch=$2 repo
  shift 2
  for repo in "$@"; do
    git -C "$repo" worktree remove --force "$tdir/${repo##*/}" >/dev/null 2>&1 || true
    [ -z "$branch" ] || git -C "$repo" branch -q -D "$branch" >/dev/null 2>&1 || true
  done
  rm -f "$tdir/CLAUDE.md" "$tdir/AGENTS.md"
  rmdir "$tdir" 2>/dev/null || true
  rmdir "${tdir%/*}" 2>/dev/null || true
  [ ! -e "$tdir" ] || printf 'ocnus: could not remove everything in %s\n' "$tdir" >&2
}

# Make a task's folder, holding a worktree of each repo, from its ref in
# TASK_BASES: the one task_bases found, or for a slice stacked on the slice
# below, that slice's branch (task_start). With several repos, or none, it
# links to the space's doc, since the tab starts in the folder then. Each
# worktree is on the branch given, new from that ref, or with none, detached
# at it, as a researched card's research task is. From here until the caller turns it
# off, with UNDO_DIR='' and `trap - EXIT INT TERM`, any failure or
# interruption removes what was made (task_undo). Called again before then,
# as task pickup does for each slice of a stack, it keeps the task made
# before in UNDO_DONE, so that the undo removes that one too.
#   task_make <the task's folder> <branch, or ''> <repo>...
task_make() {
  local tdir=$1 branch=$2 repo base i=0 line
  shift 2
  if [ -n "$UNDO_DIR" ]; then
    line="$UNDO_DIR"$'\x1f'"$UNDO_BRANCH"
    for repo in ${MADE[@]+"${MADE[@]}"}; do line="$line"$'\x1f'"$repo"; done
    UNDO_DONE+=("$line")
  fi
  MADE=() UNDO_DIR=$tdir UNDO_BRANCH=$branch
  trap task_undo EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM
  mkdir -p "$tdir"
  for repo in "$@"; do
    base=${TASK_BASES[$i]}; i=$((i + 1))
    # Recorded before the attempt: a failed `worktree add` can leave its branch.
    MADE+=("$repo")
    # --no-track: the branch is new work, not a copy of the default branch, so
    # a plain push or pull must not go to or from it.
    # -f: reuse a path git still has registered for a folder deleted by hand.
    if [ -n "$branch" ]; then
      git -C "$repo" worktree add -q -f --no-track -b "$branch" "$tdir/${repo##*/}" "$base" ||
        die "could not make a worktree in ${repo##*/}; the task was not made"
    else
      git -C "$repo" worktree add -q -f --detach "$tdir/${repo##*/}" "$base" ||
        die "could not make a worktree in ${repo##*/}; the task was not made"
    fi
    say "  worktree  ${repo##*/} (from $base)"
  done
  # With several repos, or none, the session starts in the task folder, so
  # the space's doc is linked there for an agent to read.
  if [ "$#" -ne 1 ]; then
    ln -s ../../SPACE.md "$tdir/CLAUDE.md"
    ln -s ../../SPACE.md "$tdir/AGENTS.md"
  fi
}

# The commands that get a new task ready to work in, for the line its tab
# runs: `just setup` for every repo that provides the recipe (see
# recipes.sh). They go in SETUP_LINE, empty when there is nothing to run, and
# the repos they run for in SETUP_READY. Nothing in this step can fail the
# task: by now it exists.
#
# Setup is off unless OCNUS_SETUP is 1, while the local environment each
# task gets is still being worked out: a recipe that starts a whole stack
# should not run for every task in the meantime.
#   $1 the task's folder   $2... the task's repos
SETUP_LINE='' SETUP_READY=()
setup_line() {
  local tdir=$1 repo name count groups i=0
  shift
  count=$#
  SETUP_LINE='' SETUP_READY=()
  if [ "${OCNUS_SETUP:-}" != 1 ]; then
    say "  setup     not run: it is off for now (OCNUS_SETUP=1 turns it on)"
    return 0
  fi
  if ! have_just; then
    say "  setup     skipped: just is not installed (https://just.systems)"
    return 0
  fi
  for repo in "$@"; do
    name=${repo##*/}
    # This repo's groups, if its target named any: handed to its recipe as is.
    groups=${TASK_GROUPS[$i]:-}; i=$((i + 1))
    case $(recipe_state "$tdir/$name" setup) in
      ok)
        SETUP_READY+=("$name${groups:+ $groups}")
        # One repo: the tab is already in its worktree. Several: the tab is in
        # the task folder above them, and they run one after another. The ./
        # keeps the shell's CDPATH, and a name starting with a dash, from
        # sending cd somewhere else. The subshells leave the tab in the task
        # folder for what comes after them.
        if [ "$count" -eq 1 ]; then SETUP_LINE="just setup${groups:+ $groups}"
        else SETUP_LINE=${SETUP_LINE:+$SETUP_LINE && }"(cd ./$(sh_quote "$name") && just setup${groups:+ $groups})"
        fi
        ;;
      no-justfile) say "  setup     $name skipped: no justfile" ;;
      no-recipe) say "  setup     $name skipped: its justfile has no setup recipe" ;;
      *) say "  setup     $name skipped: its justfile could not be read by just" ;;
    esac
  done
}

# Say when Claude Code will ask whether to trust a task's tab. A worktree takes
# the trust of its repo's own checkout, never of a folder above it, and
# ocnus never answers for a repo (see trust.sh), so this only reads.
#   $1 the repo whose worktree the tab is in
repo_trust_note() {
  local repo name=${1##*/}
  repo=$(cd -P "$1" 2>/dev/null && pwd) || return 0
  if [ -e "$CLAUDE_STATE" ] && command -v jq >/dev/null 2>&1; then
    ! trust_recorded "$repo" "$CLAUDE_STATE" || return 0
    start_note "Claude Code will ask once in the tab whether to trust $name. It asks once for each repo."
  else
    start_note "Claude Code may ask once in the tab whether to trust $name."
  fi
}

# A group is a part of a repo, named by the repo itself: a plain word, because
# it goes into the line that /bin/sh runs in the tab. Lowercase letters,
# digits and dashes, not starting with a dash. Every allowed character is
# spelled out: a range like a-z means different things in different locales,
# and in some it lets uppercase letters and shell punctuation through.
valid_group() {
  case ${1:-} in
    '' | -* | *[!abcdefghijklmnopqrstuvwxyz0123456789-]*) return 1 ;;
  esac
}

# What `task start` was asked to work on, from its targets:
#   TARGET_REPOS   the repo each target names
#   TARGET_GROUPS  that target's groups, separated by spaces ('' for the whole repo)
# and, once the task's repos are chosen, in the same order as them:
#   TASK_GROUPS    each repo's groups
TARGET_REPOS=() TARGET_GROUPS=() TASK_GROUPS=()

# Read targets of the form <repo>[:<group>[,<group>...]] into TARGET_REPOS and
# TARGET_GROUPS, or stop. ocnus checks a group's shape only: what a group
# means, and whether it exists, is the repo's business.
#   $1 the space   $2... the space's repos, then --, then the targets
parse_targets() {
  local name=$1 known=() arg repo groups group found r i
  shift
  while [ "$#" -gt 0 ] && [ "$1" != -- ]; do known+=("${1##*/}"); shift; done
  shift
  TARGET_REPOS=() TARGET_GROUPS=()
  for arg in "$@"; do
    repo=${arg%%:*}
    found=0
    for r in "${known[@]}"; do [ "$r" != "$repo" ] || found=1; done
    [ "$found" = 1 ] ||
      die "'$repo' is not a repo in space '$name'. Its repos are: ${known[*]}"
    i=0
    while [ "$i" -lt "${#TARGET_REPOS[@]}" ]; do
      [ "${TARGET_REPOS[$i]}" != "$repo" ] ||
        die "'$repo' is named twice. Give its groups together, separated by a comma, like: $repo:athlete,coach"
      i=$((i + 1))
    done
    groups=''
    case $arg in
      *:*)
        # Split on commas by hand: an empty group (a trailing or doubled
        # comma) has to be caught, not skipped.
        r=${arg#*:},
        while [ -n "$r" ]; do
          group=${r%%,*}; r=${r#*,}
          valid_group "$group" ||
            die "'$group' in '$arg' is not a group name. A group is lowercase letters, digits and dashes, like: $repo:athlete"
          groups=${groups:+$groups }$group
        done
        ;;
    esac
    TARGET_REPOS+=("$repo"); TARGET_GROUPS+=("$groups")
  done
}

# How `task start` starts what it says of a card it holds, after the card's
# ID. The chain tells a card that was held from a start that stopped by it
# (chain_start in chain.sh).
HELD_SAYS='is held: a card that blocks it is not done yet'

# What `task start` says when it holds a card, from CARD_OPEN and
# CARD_STATUS (card_branch): each card that blocks it, or the card it was
# sliced from, and is not done yet, that the card stays where it is, and what
# starts it once they are done: ocnus's watch, with the chain on (chain.sh),
# or the human, with it off or with settings that cannot be read.
#   held_message <card ID>
held_message() {
  local card=$1 where='where it is in Linear' next='Run this again once the cards that block it are done.'
  [ -z "$CARD_STATUS" ] || where="in $CARD_STATUS"
  if settings_load 2>/dev/null; then
    if [ "$SET_CHAIN" = true ]; then
      next="ocnus's watch starts it once the cards that block it are done."
    else
      next="The chain is off, so ocnus's watch will not start it: run this again once the cards that block it are done, or turn the chain on with: ocnus chain on"
    fi
  fi
  printf '%s %s, so no task was made for it.\n' "$card" "$HELD_SAYS"
  printf '%s' "$CARD_OPEN" | jq -r --arg card "$card" '.[]
    | "  blocker   \(.id)\(if .status == "" then "" else ", in \(.status)," end) blocks "
      + (if .of == $card then $card else "\(.of), the card \($card) was sliced from" end)'
  printf '%s stays %s. %s' "$card" "$where" "$next"
}

# The write-up sessions `task start` puts away for a card (close.sh), into
# WRITEUPS: the card's own, and for a sub-issue its parent's, whose tab it
# was written up in (CARD_PARENT, from card_branch). Only one with a tab open
# in the space: a card started with no write-up session starts as before.
#   writeups_open <space> <the space's folder> <card ID>
WRITEUPS=()
writeups_open() {
  local name=$1 dir=$2 card=$3 writeup sep=$'\x1f' name_seen rest
  WRITEUPS=()
  agents_read "$name" "$dir"
  for writeup in "$card" ${CARD_PARENT:+"$CARD_PARENT"}; do
    while IFS=$sep read -r name_seen rest; do
      [ "$name_seen" != "$writeup" ] || { WRITEUPS+=("$writeup"); break; }
    done <<< "$AGENT_TABS"
  done
}

# ocnus task ready <space>: start every card of the space's Linear teams
# that waits and is ready, and say what became of each card that waits
# (ready_cards in chain.sh). It is the catch-up for a start the watch missed
# at a merge, and what the watch itself runs for every space each half hour.
# It starts them whether the chain is on or off, since the human ran it, and
# exits non-zero when a card that was ready could not be started.
task_ready() {
  local name=${1:-} dir
  [ "$#" -le 1 ] || die "usage: ocnus task ready <space>, like: ocnus task ready $name"
  dir=$(space_dir "$name")
  # Each card's agent runs in a herdr-core terminal, so herdr-core has to be
  # running before Linear is asked anything.
  core_ready
  ready_cards "$name" "$dir" named
  [ "$CHAIN_FAILED" = 0 ] || exit 1
}

# What `task start` takes after the card.
START_ARGS='[--type <type> --title <title>] [--no-focus] [<repo>[:<group>[,<group>...]] ...]'

# With --no-focus, the build tab opens without Herdr showing it, nor the
# space it is in, and Herdr keeps showing what it shows (open_agent_tab),
# for a start nobody asked for at that moment: the chain gives it every
# start it runs, at a merge, at the catch-up and above a slice past its
# review step (chain_start, in chain.sh). Run in a card's agent's terminal
# (in_agent), as a write-up agent runs it once its card is approved, from
# the tab, the Dashboard, Needs you or the web page, or by itself with the
# breakdown approval off, the tab opens so with or without --no-focus. Run
# anywhere else, as in a terminal of the human's own, Herdr shows the space
# and the tab as before.
task_start() {
  local name=${1:-} card=${2:-} dir branch task usage given_type='' given_title='' typed=0 titled=0 note
  local targets=()
  dir=$(space_dir "$name")
  usage="ocnus task start $name <card> $START_ARGS"
  [ -n "$card" ] ||
    die "which card? Usage: $usage, like: ocnus task start $name ABC-122"
  case $card in
    */*) die "task start takes the card now, not a branch, and names the branch from the card's type and title in Linear. Give the card's ID, like: ocnus task start $name ABC-122" ;;
  esac
  [[ $card =~ $CARD_RE ]] ||
    die "'$card' is not a card ID like ABC-122. Usage: $usage"
  card=$(printf '%s' "$card" | tr '[:lower:]' '[:upper:]')
  # The card's type and title, for when Linear cannot be asked for them
  # (card_branch), come from anywhere after the card, both or neither. The
  # rest are targets. All of it is checked before Herdr or Linear is asked.
  shift 2
  while [ "$#" -gt 0 ]; do
    case $1 in
      --type | --title)
        case ${2-} in '' | --type | --title) die "$1 needs a value. Usage: $usage" ;; esac
        if [ "$1" = --type ]; then
          [ "$typed" = 0 ] || die "--type is given twice. Usage: $usage"
          given_type=$2 typed=1
        else
          [ "$titled" = 0 ] || die "--title is given twice. Usage: $usage"
          given_title=$2 titled=1
        fi
        shift 2
        ;;
      --no-focus) AGENT_FOCUS=0; shift ;;
      --*) die "unknown option for task start: $1. Usage: $usage" ;;
      *) targets+=("$1"); shift ;;
    esac
  done
  [ "$typed" = "$titled" ] ||
    die "give --type and --title together, or neither to have Linear name the branch. Usage: $usage"
  # The check Linear's type gets, on the card's own branch.
  [ "$typed" = 0 ] || valid_branch "$given_type/$(printf '%s' "$card" | tr '[:upper:]' '[:lower:]')" ||
    die "'$given_type' is not a branch type, so the branch cannot be named. Give --type feat, fix or chore (see https://conventionalbranch.org)."
  # The task's agent runs in a herdr-core terminal, with the Herdr app open
  # or not, so herdr-core has to be running before anything is made.
  core_ready
  # A card's agent that starts the build phase keeps Herdr where it is,
  # though it left --no-focus out. hc is asked once herdr-core runs.
  if [ "$AGENT_FOCUS" = 1 ] && in_agent; then AGENT_FOCUS=0; fi

  # Check everything before making anything.
  local all=() repos=() repo i tdir
  while IFS= read -r repo; do all+=("$repo"); done < <(space_repos "$dir")
  [ "${#all[@]}" -gt 0 ] ||
    die "space '$name' has no repos. Add one with: ocnus space add $name <path>"
  # The task's repos are the ones its targets name, or every repo when there
  # are no targets, always in the order of the space's repos file.
  parse_targets "$name" "${all[@]}" -- ${targets[@]+"${targets[@]}"}
  TASK_GROUPS=()
  for repo in "${all[@]}"; do
    if [ "${#TARGET_REPOS[@]}" -eq 0 ]; then
      repos+=("$repo"); TASK_GROUPS+=('')
      continue
    fi
    i=0
    while [ "$i" -lt "${#TARGET_REPOS[@]}" ]; do
      if [ "${TARGET_REPOS[$i]}" = "${repo##*/}" ]; then
        repos+=("$repo"); TASK_GROUPS+=("${TARGET_GROUPS[$i]}")
      fi
      i=$((i + 1))
    done
  done
  for repo in "${repos[@]}"; do
    is_repo "$repo" || die "$repo is missing or is not a git repo (see: ocnus status)"
  done
  # Linear names the branch, or the type and title given when Linear cannot,
  # once everything here has been checked.
  card_branch "$name" "$card" "$given_type" "$given_title"
  # A card waits until every card that blocks it, or the card it was sliced
  # from, is done, so it is held before anything is fetched or made. All
  # there is to know of a held card is in Linear, its status and its
  # blockers, and the watch opens a new build tab when it starts it, so its
  # write-up session is put away now, as it is once a build tab opens.
  local writeup
  # Not held: Linear could not say whether one of them is its slice below.
  [ -z "$STACK_UNASKED" ] || die "$card was not started: $STACK_UNASKED. Run this again once Linear answers."
  # Nor is a card another machine holds in Linear, before anything is put
  # away, fetched or made: one taken from here is recorded as handed over
  # here first, and a run of it that has ended there holds it for no machine
  # (linear-holder.sh).
  holder_check "$name" "$card" --new || die "$card was not started: $HOLDER_WHY Nothing was made."
  if [ -n "$CARD_OPEN" ]; then
    printf 'ocnus: %s\n' "$(held_message "$card")" >&2
    writeups_open "$name" "$dir" "$card"
    for writeup in ${WRITEUPS[@]+"${WRITEUPS[@]}"}; do start_close "$name" "$writeup" "$dir"; done
    exit 1
  fi
  branch=$BRANCH
  task=$(task_name "$branch")
  tdir=$dir/tasks/$task
  # A researched card's research task has the name its task takes, and is
  # thrown away at its approval: one left there is said for what it is.
  if [ -e "$tdir" ] && research_task_left "$dir" "$card" "$tdir"; then
    die "$card's research task is still at $tdir, where its task would be made: it is thrown away once the card is approved, and was left. Look at what is there, then remove it yourself (see guide/tasks/research-cards.md), and run this again. Nothing was changed."
  fi
  [ ! -e "$tdir" ] || die "task '$task' already exists at $tdir"
  task_bases "$branch" "${repos[@]}"
  # A slice stacked on the slice below starts each repo from the branch of
  # the nearest slice down that has commits of its own in it, as its task's
  # worktree has it, in place of the default branch task_bases found: the
  # slice below's, or one further down's where the slice below has not
  # changed the repo (stack_base_for, in stack.sh). Each such slice opens a
  # pull request from its branch there, so GitHub gets the branch. A repo no
  # slice below has changed starts from the default branch, and is stacked
  # once one changes it (stack_adopt).
  local below_dir='' below_wt below_branch base found slice stack_bases=() stack_shas=() stack_slices=()
  local froms=() from part parts=() said='' k
  if [ -n "$STACK_BELOW" ]; then
    below_dir=$(task_folder "$dir" "$STACK_BELOW" 2>/dev/null) || below_dir=''
  fi
  i=0
  for repo in "${repos[@]}"; do
    base=${TASK_BASES[$i]}
    below_wt=$below_dir/${repo##*/}
    if [ -n "$below_dir" ] && [ -f "$below_wt/.git" ]; then
      below_branch=$(git -C "$below_wt" symbolic-ref -q --short HEAD 2>/dev/null) && resolves "$repo" "refs/heads/$below_branch" ||
        die "$STACK_BELOW's worktree of ${repo##*/}, $below_wt, is not on a branch, as while a rebase or a merge is under way there, so $card cannot start on it. Run this again once it is."
    fi
    found=''
    if [ -n "$STACK_BELOW" ] && found=$(stack_base_for "$name" "$dir" "$STACK_BELOW" "${repo##*/}") &&
      resolves "$repo" "refs/heads/${found#* }"; then
      slice=${found%% *} base=${found#* }
      TASK_BASES[$i]=$base
      stack_bases+=("$base")
      stack_slices+=("$slice")
    else
      slice=''
      stack_bases+=("${base#origin/}")
      stack_slices+=('')
    fi
    stack_shas+=("$(git -C "$repo" rev-parse "$base^{commit}")")
    # Where the repos start, an item for each place: the slice, or nothing
    # for the default branch, a tab, then its repos, in the order they come.
    k=0
    while [ "$k" -lt "${#froms[@]}" ] && [ "${froms[k]%%$'\t'*}" != "$slice" ]; do k=$((k + 1)); done
    if [ "$k" = "${#froms[@]}" ]; then froms+=("$slice"$'\t'"${repo##*/}"); else froms[k]="${froms[k]} ${repo##*/}"; fi
    i=$((i + 1))
  done
  sync_links "$dir"

  say "Making task '$task' for $card on branch $branch, in $tdir"
  if [ -n "$STACK_BELOW" ]; then
    # Where each repo starts: one slice's branch, or the default branch, for
    # every repo, or else each slice's repos, in the order they came, then
    # the default branch's.
    if [ "${#froms[@]}" = 1 ] && [ -n "${froms[0]%%$'\t'*}" ]; then
      said=": each repo's branch starts from ${froms[0]%%$'\t'*}'s branch"
    elif [ "${#froms[@]}" = 1 ]; then
      said=", in no repo yet: each repo's branch starts from the default branch, as no slice below has work of its own there"
    else
      parts=()
      for from in "${froms[@]}"; do
        [ -n "${from%%$'\t'*}" ] || continue
        part=$(and_list ${from#*$'\t'})
        if [ "${#parts[@]}" = 0 ]; then
          case ${from#*$'\t'} in *' '*) part="$part start" ;; *) part="$part starts" ;; esac
        fi
        parts+=("$part from ${from%%$'\t'*}'s branch")
      done
      for from in "${froms[@]}"; do
        [ -z "${from%%$'\t'*}" ] || continue
        parts+=("$(and_list ${from#*$'\t'}) from the default branch, as no slice below has work of its own there")
      done
      said=''
      for k in "${!parts[@]}"; do
        if [ "$k" = 0 ]; then said=": ${parts[k]}"
        elif [ "$k" = $((${#parts[@]} - 1)) ]; then said="$said, and ${parts[k]}"
        else said="$said, ${parts[k]}"
        fi
      done
    fi
    say "  stacked   on $STACK_BELOW, which has passed its review step$said"
  fi
  START_NOTES=()
  for note in ${BRANCH_NOTES[@]+"${BRANCH_NOTES[@]}"}; do start_note "$note"; done
  # Once the worktrees and links are all made, the task is there to keep.
  task_make "$tdir" "$branch" "${repos[@]}"
  UNDO_DIR=''
  trap - EXIT INT TERM
  # Where each repo's branch sits, for `task stack` and `task restack`, and
  # nothing for a card that is not stacked, whatever it was before.
  stack_forget "$name" "$card" ||
    start_note "the stack $card was started on before could not be forgotten, so ocnus task stack may still show it"
  if [ -n "$STACK_BELOW" ]; then
    i=0
    for repo in "${repos[@]}"; do
      stack_record "$name" "$card" "$STACK_BELOW" "${repo##*/}" "${stack_bases[$i]}" "${stack_shas[$i]}" "${stack_slices[$i]}" || {
        start_note "the stack on $STACK_BELOW could not be recorded, so ocnus task stack does not show it, and ocnus task restack cannot bring it up to date"
        break
      }
      i=$((i + 1))
    done
  fi

  # One repo: the tab starts in its worktree, where git and the repo's own
  # docs work as usual. Several: it starts in the task folder above them.
  local folder=$tdir build line ready
  [ "${#repos[@]}" -gt 1 ] || folder=$tdir/${repos[0]##*/}
  # The tab's command is one line: the setup commands, if there are any, then
  # `ocnus task build`, which starts the agent on the card. /bin/sh runs
  # it in the tab, so nothing is typed into a shell, `task start` returns at
  # once, setup is on screen where the work will happen, and the agent cannot
  # start before setup has finished.
  setup_line "$tdir" "${repos[@]}"
  build="ocnus task build $name $card"
  line=${SETUP_LINE:+$SETUP_LINE && }$build
  # The write-up sessions to put away once the build tab is open. They are
  # looked for before the build tab opens, which is the last thing the app is
  # asked to do.
  writeups_open "$name" "$dir" "$card"
  # The task exists now. If no tab can be opened for it, keep it, and say
  # where it is and how to start its agent.
  open_agent_tab "$name" "$dir" "$folder" "$task" "$card" '' /bin/sh -c "$line" ||
    die "made the task at $folder, but $AGENT_ERROR
  To start its agent, run this in a terminal in that folder: $line"
  for ready in ${SETUP_READY[@]+"${SETUP_READY[@]}"}; do say "  setup     $ready (running in the tab)"; done
  say "  agent     starting in the tab: $build"
  if [ "$AGENT_IN_APP" = 0 ]; then
    say "  terminal  ${AGENT_TERMINAL:+$AGENT_TERMINAL }in herdr-core, since the Herdr app is not open. Opening Herdr shows it as a tab."
    [ -z "$AGENT_TERMINAL" ] || say "  attach    to see it here: hc attach $AGENT_TERMINAL"
  fi
  [ "${#repos[@]}" -gt 1 ] || repo_trust_note "${repos[0]}"
  host_wake
  merges_wake
  # The work has started, so the card shows it in Linear, and so does the card
  # it was sliced from, if it is a slice: linear_move says one line for each.
  # The task is made and open by now, so a card that cannot be moved is a
  # note, never a failure. A move Linear refused for its rate limit, or for an
  # error that may pass, is kept for ocnus's watch to make once Linear can be
  # asked, which the note says in its place (kept_try, in linear-kept.sh).
  # The start's row, recorded below, is given to it then (record_start).
  local moved said notes=''
  moved=$(kept_try "$name" "$card" '' move started) || true
  while IFS= read -r said; do
    [ -n "$said" ] || continue
    if [[ $said =~ $NOT_MOVED_RE ]] || [[ $said =~ $KEPT_RE ]]; then start_note "$said"
    else say "  card      $said"
    fi
  done <<< "$moved"
  # The start is recorded last, so that its flags hold every note above that
  # still needs the human, the move's too, joined by "; ".
  for note in ${START_NOTES[@]+"${START_NOTES[@]}"}; do notes=${notes:+$notes; }$note; done
  record_start "$name" "$card" start "$notes"
  # The slice below is in a stack of slices now too, so its attachment in
  # Linear carries the stack's record, as at a hand-off of its own, though
  # its last one came before: a take of either slice on another machine
  # then takes both (holder_sync, in linear-holder.sh, and task_pickup, in
  # handover.sh). It never fails the start. A write Linear refused for a
  # reason that may pass is kept for ocnus's watch to make, for the slice
  # below's latest row (kept_write, in linear-kept.sh).
  [ -z "$STACK_BELOW" ] || kept_write "$name" "$STACK_BELOW" "$(kept_last_row "$name" "$STACK_BELOW")" hold sync
  # The build phase has started, so the write-up sessions found above are put
  # away. This comes last, so that a task start that stops leaves them open.
  for writeup in ${WRITEUPS[@]+"${WRITEUPS[@]}"}; do start_close "$name" "$writeup" "$dir"; done
  say "Opened task '$task' on branch $branch"
}

# Start the build agent on a card, in its task: the task's tab runs this, as
# the command `task start` gives it, after setup when setup runs. The first
# message has the agent check the card's Plan against what has merged since
# it was written, build the card, review it and open its pull request. Run
# it again in the tab to start a new agent when the first one has stopped.
#
# With --continue and a message, it continues the card's build session
# instead, with that message: ocnus's watch on the merges types
# it into the tab's shell to wake an agent that has exited (merges.sh). The
# session comes back with the build profile, model and effort, which a bare
# `claude --continue` would not give it. Only claude has --continue.
#
# A new agent is told the ID of its session, which is recorded as the card's
# newest build session (sessions.sh). --continue continues that one by its
# ID, with --resume=<ID>, while Claude Code keeps its transcript. With none
# recorded, as for an agent started before sessions were, it is claude's
# last session in this folder, with claude's own --continue. Either way it is
# the same conversation, so no session is recorded for it. It starts claude
# as `task resume` does (resume_exec, in resume.sh), which continues a card's
# session in the phase it is in, write-up or build, by its ID.
TASK_BUILD_USAGE='usage: ocnus task build <space> <card> [--continue <message>]'
task_build() {
  local name=${1:-} card=${2:-} dir here low skill prompt again='' resume=--continue newest
  dir=$(space_dir "$name")
  [ -n "$card" ] ||
    die "which card? Usage: ocnus task build $name <card>, like: ocnus task build $name ABC-122"
  [[ $card =~ $CARD_RE ]] || die "'$card' is not a card ID like ABC-122."
  case ${3-} in
    --continue)
      [ "$#" = 4 ] && [ -n "$4" ] || die "$TASK_BUILD_USAGE"
      again=$4
      ;;
    *) [ "$#" -le 2 ] || die "$TASK_BUILD_USAGE" ;;
  esac
  [ -z "$again" ] || [ "${HARNESS##*/}" = claude ] ||
    die "--continue is Claude Code's: it continues the card's build session in claude, and the harness here is '$HARNESS'. Nothing was started."
  card=$(printf '%s' "$card" | tr '[:lower:]' '[:upper:]')
  low=$(printf '%s' "$card" | tr '[:upper:]' '[:lower:]')
  # The agent works in the folder it starts in, so that has to be this card's
  # task: tasks/<card>-<short name>, or tasks/<card> for a title with no plain
  # words, or a worktree inside it. tasks/abc-12-… is not ABC-1's.
  here=$(pwd -P)
  case $here/ in
    "$dir/tasks/$low/"* | "$dir/tasks/$low-"*/*) ;;
    *) die "run this in $card's task, the folder task start made for it in $dir/tasks. To make it: ocnus task start $name $card" ;;
  esac
  command -v "$HARNESS" >/dev/null 2>&1 ||
    die "'$HARNESS' is not on your PATH, so there is no harness to start the agent in. Install it, or set OCNUS_HARNESS to the one you use."
  for skill in $BUILD_SKILLS; do
    [ -f "$SKILLS_HOME/$skill/SKILL.md" ] ||
      die "the $skill skill is not in $SKILLS_HOME, so the agent could not use it. Run: ocnus update"
  done
  if [ -n "$again" ]; then
    # The session ID is the last value of the card's newest build row. The
    # session is continued as `task resume` continues one (resume_exec, in
    # resume.sh): the message goes last, after the profile's flags and
    # --continue or --resume=<ID>.
    newest=$(newest_session "$name" "$card" build 2>/dev/null) || newest=''
    newest=${newest##*"$SESSION_SEP"}
    [ -z "$newest" ] || ! session_transcript "$newest" >/dev/null || resume="--resume=$newest"
    resume_exec "$name" "$card" build "$resume" "$again"
  fi
  profile_args "$BUILD_PROFILE" "$BUILD_SETTINGS" "$name" "$card" build
  [ -f "$BUILD_PROMPT" ] || die "the agent's first message is missing from $BUILD_PROMPT"
  prompt=$(sed -e "s/{card}/$card/g" -e "s/{space}/$name/g" "$BUILD_PROMPT")
  session_new
  # The agent is about to start in this tab, so recording, when it is on,
  # starts too, as it does when the build agent is started again here, and
  # so does ocnus's watch on the merges, while a card waits on one or its
  # catch-up is due.
  host_wake
  merges_wake
  # Every command the agent runs is named its space and card, so that
  # `ocnus tests run` records its test runs as this card's (tests.sh).
  export OCNUS_SPACE=$name OCNUS_CARD=$card
  # The first message goes last, after the profile's flags and the session's.
  # claude starts through env's words, without the variables that would put
  # it on the API (profile_args).
  # Recorded before the agent takes this command's place, since nothing runs
  # after it.
  session_record "$name" "$card" build "$HARNESS" "$SESSION" "$(profile_hash "$BUILD_PROFILE")"
  exec ${AGENT_ENV[@]+"${AGENT_ENV[@]}"} "$HARNESS" ${PROFILE_ARGS[@]+"${PROFILE_ARGS[@]}"} \
    ${SESSION_ARGS[@]+"${SESSION_ARGS[@]}"} "$prompt"
}

# List the open cards of a space's Linear teams, grouped by status: the
# cards `task new` can be given. Linear itself is asked in linear.sh. --json
# prints the list as one line for programs; the cards mod reads it. Only
# --json asks for the detail, where each card stands: its parent and its
# place among the parent's sub-issues, the cards that block it, and whether
# it is held. That costs up to two more questions to Linear, and the plain
# list shows none of it, so the plain list asks for the list alone. --json
# also gives each card its stack, which the card list shows, from what this
# machine has recorded (stack_fields, in stack.sh).
#
# With --all in the space's place, it lists every space at once (ls_all).
# With --by-machine, it lists the open cards under the machine that holds
# each instead of under their statuses (BY_MACHINE_DEF). It reads them from
# the --json list, which gives each card's holder, so it asks Linear what
# --json asks. --by-machine with --json is refused, since --json already
# gives each card's holder.
TASK_LS_USAGE='usage: ocnus task ls <space> [--json | --by-machine], or: ocnus task ls --all [--json | --by-machine]'
task_ls() {
  local name=${1:-} json=0 dir list
  [ "$name" != --all ] || { shift; ls_all "$@"; return; }
  dir=$(space_dir "$name")
  case ${2:-} in
    --json) json=1 ;;
    --by-machine) json=by-machine ;;
    '') ;;
    *) die "unknown option for task ls: $2" ;;
  esac
  [ "$#" -le 2 ] || die "$TASK_LS_USAGE"
  if [ "$json" = by-machine ]; then
    list=$(ls_space "$name" 1 0) || exit 1
    printf '%s' "$list" | jq -r "$PLAIN_DEF$BY_MACHINE_DEF"'. as $list | [.statuses[].cards[]] | by_machine($list.machine)'
    return
  fi
  ls_space "$name" "$json" 0
}

# The open cards under the machine that holds each, as `task ls
# --by-machine` lists them: by_machine($me) takes the cards, in the order
# the plain list gives them, each with its holder as the --json list gives
# it, and prints a group for each machine, under a heading with its count.
# This machine, $me, comes first, marked as this machine, even with no card,
# then the other machines that hold a card, by name, then the cards held by
# no machine: those with no holder, and those a machine has released, whose
# line says by which. A held card's line says the step of its latest
# hand-off. A card with a space, as `task ls --all` gives it, has its line
# start with the space's name. Every control character in Linear's text, and
# in the names, becomes a space, as in the plain list: it is used after
# PLAIN_DEF, which defines plain.
BY_MACHINE_DEF='
  def by_machine($me):
    def held: .holder != null and (.holder.released | not);
    def line: "  \(if .space == null then "" else "\(.space | plain)  " end)\(.id | plain)  \(.title | plain)"
      + (if .holder == null then ""
         elif .holder.released then "  (released by \(.holder.machine | plain) at \(.holder.step | plain))"
         else "  (at \(.holder.step | plain))" end);
    . as $cards
    | ([$me | strings] + ([$cards[] | select(held) | .holder.machine] | unique | map(select(. != $me)))) as $machines
    | ($machines[] as $m
        | [$cards[] | select(held and .holder.machine == $m)] as $mine
        | "\($m | plain)\(if $m == $me then ", this machine" else "" end) (\($mine | length))", ($mine[] | line)),
      ([$cards[] | select(held | not)] as $none
        | "Held by no machine (\($none | length))", ($none[] | line));'

# The open cards of a space, as `task ls <space>` lists them, with --json or
# without, or stop, as die does, saying why. With all 1, as `task ls --all`
# lists the space: under a line that names it, and each card's line starting
# with the space's name.
#   ls_space <space> <json: 1 or 0> <all: 1 or 0>
ls_space() {
  local name=$1 json=$2 all=$3 detail=false dir team keys list stacks
  local -a teams=()
  dir=$(space_dir "$name")
  [ "$json" = 0 ] || detail=true
  # Read first, so that a bad line in the teams file stops it with its own
  # message, not one saying there is no team.
  keys=$(space_teams "$dir") || exit 1
  while IFS= read -r team; do [ -z "$team" ] || teams+=("$team"); done <<< "$keys"
  [ "${#teams[@]}" -gt 0 ] ||
    die "space '$name' has no Linear team, so there are no cards to list. Set it with: ocnus space team $name <team key>, like: ocnus space team $name ABC"
  list=$(linear_open_cards "$name" "$detail" "${teams[@]}") || exit 1
  if [ "$json" = 1 ]; then
    # Each card's stack, from what this machine has recorded of it
    # (stack_fields, in stack.sh), or null for a card in none.
    stacks=$(stack_fields "$name" "$dir" 2>/dev/null) || stacks=''
    printf '%s' "$stacks" | jq -e 'type == "object"' >/dev/null 2>&1 || stacks='{}'
    printf '%s' "$list" | jq -c --argjson stacks "$stacks" '.statuses[].cards[] |= . + {stack: ($stacks[.id] // null)}'
    return
  fi
  [ "$all" = 0 ] || say "Open cards in '$name'"
  # Titles and status names are anyone's text. In the list, a newline would
  # start what looks like another card, and an escape sequence would reach the
  # terminal, so every control character becomes a space (PLAIN_DEF, in
  # linear-read.sh, which `linear read` uses too). --json above keeps the text as
  # it is.
  printf '%s' "$list" |
    jq -r --arg space "$([ "$all" = 0 ] || printf '%s  ' "$name")" "$PLAIN_DEF"'
      .statuses[] | "\(.name | plain) (\(.cards | length))", (.cards[] | "  \($space | plain)\(.id | plain)  \(.title | plain)")'
}

# `task ls --all`: every space's open cards at once, each space in a subshell
# of its own (each_space), in the order `space ls` lists the spaces. A space
# that cannot be listed, such as one with no team, is named with what `task
# ls <space>` says for it, and the rest are listed. With --json, one line,
# {"spaces":[…]}: each space's part is what `task ls <space> --json` prints,
# with "space" put first in each card, or {"space","error"}. With
# --by-machine, every space's cards together under the machine that holds
# each, as `task ls <space> --by-machine` lists them, each card's line
# starting with its space, and after them a line for each space that could
# not be listed, as without it. It exits 0 once it has been through every
# space.
#   ls_all [--json | --by-machine]
ls_all() {
  local json=0 all
  case ${1:-} in
    --json) json=1 ;;
    --by-machine) json=by-machine ;;
    '') ;;
    *) die "$TASK_LS_USAGE" ;;
  esac
  [ "$#" -le 1 ] || die "$TASK_LS_USAGE"
  command -v jq >/dev/null 2>&1 || die "jq is not installed, and ocnus needs it to ask Linear anything. Install it, then run this again."
  if [ -z "$(space_names)" ]; then
    if [ "$json" = 1 ]; then printf '{"spaces":[]}\n'; else say "$NO_SPACES"; fi
    return 0
  fi
  if [ "$json" = by-machine ]; then
    each_space ls_space 1 1
    all=$(each_json '.statuses[].cards |= map({space: $space} + .)')
    # This machine's name is the same in every space's part: the first that
    # was listed gives it.
    printf '%s' "$all" | jq -r "$PLAIN_DEF$BY_MACHINE_DEF"'
      [.spaces[] | select(.error == null)] as $listed
      | ([$listed[].machine | strings] | first) as $me
      | ([$listed[].statuses[].cards[]] | by_machine($me)),
        ([.spaces[] | select(.error != null)] | if length == 0 then empty else "",
          (.[] | "Could not list the cards in \u0027\(.space | plain)\u0027: \(.error | plain)") end)'
    return 0
  fi
  each_space ls_space "$json" 1
  if [ "$json" = 1 ]; then
    each_json '.statuses[].cards |= map({space: $space} + .)'
    return 0
  fi
  each_plain 'Could not list the cards in'
}

cmd_task() {
  case ${1:-} in
    new) shift; task_new "$@" ;;
    ls | list) shift; task_ls "$@" ;;
    start) shift; task_start "$@" ;;
    ready) shift; task_ready "$@" ;;
    build) shift; task_build "$@" ;;
    finish) shift; task_finish "$@" ;;
    close) shift; task_close "$@" ;;
    merges) shift; task_merges "$@" ;;
    merged) shift; task_merged "$@" ;;
    handoff) shift; task_handoff "$@" ;;
    log) shift; task_log "$@" ;;
    report) shift; task_report "$@" ;;
    digest) shift; task_digest "$@" ;;
    findings) shift; task_findings "$@" ;;
    miss) shift; task_miss "$@" ;;
    replay) shift; task_replay "$@" ;;
    flags) shift; task_flags "$@" ;;
    swept) shift; task_swept "$@" ;;
    asks) shift; task_asks "$@" ;;
    answer) shift; task_answer "$@" ;;
    # The hook behind a permission prompt, which Claude Code runs (asks.sh).
    # It decides nothing when anything goes wrong, so it never fails.
    hold) shift; task_hold "$@" || true ;;
    brief) shift; task_brief "$@" ;;
    events) shift; task_events "$@" ;;
    stack) shift; task_stack "$@" ;;
    restack) shift; task_restack "$@" ;;
    take) shift; task_take "$@" ;;
    resume) shift; task_resume "$@" ;;
    restart) shift; task_restart "$@" ;;
    screen) shift; task_screen "$@" ;;
    shells) shift; task_shells "$@" ;;
    tell) shift; task_tell "$@" ;;
    handover) shift; task_handover "$@" ;;
    pickup) shift; task_pickup "$@" ;;
    *) die "usage: ocnus task ls <space> [--json | --by-machine], or: ocnus task ls --all [--json | --by-machine], or: ocnus task new <space> <card> [--quick | --research] [--no-focus], or: ocnus task start <space> <card> $START_ARGS, or: ocnus task ready <space>, or: ocnus task build <space> <card> [--continue <message>], or: ocnus task close <space> <card> [--write-up] [--detach], or: ocnus task close <space> <card> --task, or: ocnus task close <space> <card> [--write-up] --asked <question>, or: ocnus task resume <space> <card> [--no-focus] [--] [<message>], or: ocnus task restart <space> <card>, or: ocnus task screen <space> <card> [--json], or: ocnus task shells <space> <card> [--json], or: ocnus task shells <space> <card> --end <pid>, or: ocnus task tell <space> <card> <text>, or: ocnus task handover <space> <card> [--tell-agent], or: ocnus task handover <space> <card> --check [--json], or: ocnus task handover <space> --check [--json], or: ocnus task handover --all --check [--json], or: ocnus task pickup <space> <card> [--take] [--no-focus], or: ocnus task finish <space> <card>, or: ocnus task merged <space> <card>, or: ocnus task merges [--once | --wake], or: ocnus task handoff <space> <card>, or: ocnus task log <space> [<card>] [--json], or: ocnus task log --all [--json], or: ocnus task report <space> [<period>] [--json], or: ocnus task report --all [<period>] [--json], or: ocnus task digest <space> [<day>] [--json], or: ocnus task digest --all [<day>] [--json], or: ocnus task findings <space> <repo>, or: ocnus task miss <space> <card> --at <repo>/<path>:<line> (--fix <card> | --revert <commit>), or: ocnus task replay <space> [<card>] [--json], or: ocnus task replay --all [<card>] [--json], or: ocnus task flags <space> [--json], or: ocnus task swept <space> <through>, or: ocnus task asks <space> [--json], or: ocnus task asks --all [--json], or: ocnus task answer <space> <card> <question> <answer>, or: ocnus task brief <space> <card> [--json] [--refresh], or: ocnus task events <space> <card> [--step <step>] [--json], or: ocnus task stack <space> <card> [--json], or: ocnus task restack <space> <card> [--onto-default], or: ocnus task take <space> <card> (see: ocnus help)" ;;
  esac
}
