# Questions: what waits on the human in a space, and answering one with no
# one typing in the agent's tab. Sourced by cli/ocnus.
#
# An agent stops for the human in two ways. It records a needs-human hand-off
# (handoff.sh), with its question and the answers it expects, and ends its
# turn. Or Claude Code stops it at a permission prompt, before a tool runs.
# `task asks` lists both for a space, and `task answer` answers one. A
# question has one of four kinds:
#   approval    sdlc-breakdown asking to approve the card, or sdlc-quick
#               asking to approve a quick card: a needs-human hand-off whose
#               step is breakdown or quick and whose first option starts
#               with approve
#   merge       sdlc-pr's wait for the human to merge the card's pull
#               requests: a needs-human hand-off whose step is pr and whose
#               first option is merged. It is listed with merge in that
#               option's place, and with the links of its open pull
#               requests. --json gives it what its card's agents have used
#               in all too, as `task log` gives the card's total (asks_used)
#   choice      any other needs-human hand-off: the agent's own list of
#               options. --json gives it dismiss too, ASK_DISMISS, the row
#               Needs you draws last under them, which turns down every
#               option, but for the watch's question (below), which has no
#               agent to wait for the human
#   permission  Claude Code asking to allow a tool. It is listed with the
#               rules that allowing it from now on would add, as text, from
#               the suggestions Claude Code made with it (ASK_RULES_DEF)
#
# An approval, a choice or a merge is a card's latest hand-off, for as long as
# that is needs-human, read from the store as `task log` reads it. The row's
# id is the question's id. So an answer the agent has recorded, in the tab or
# after an earlier `task answer`, or a newer question, makes the id stale, and
# an answer to it is refused. The option, or the human's own words, goes to
# the card's agent with `hc send`, as if typed in its tab: to the terminal of
# its tab whose turn has ended, found as ocnus's watch on the merges finds
# one (card_seen, in agents.sh), the card's own Claude Code at rest there
# among them though Herdr reports no status for it, as its turn hooks say
# (turn_rest, in turns.sh). An agent still ending its turn is waited for,
# ANSWER_TURN_WAIT seconds. The answer counts as taken once hc has sent it
# and the terminal says the agent is working, or at a prompt it has come to
# since, or once the agent's turn file says go, written from that terminal
# since the answer was sent (turn_went), as it does when the agent takes
# the answer while reporting no status.
#
# A parked card, whose tab is closed or holds only its shell, with a session
# that can be continued (card_parked, in resume.sh), is resumed with the
# answer as its message, as `task resume --no-focus` resumes one
# (resume_card): its agent takes it as if typed in its tab. The answer counts
# as taken once the terminal the session continues in says the agent is
# working, or at a prompt, within ANSWER_RESUME_WAIT seconds, since claude
# has to start first. A card whose agent is not running and that cannot be
# resumed takes no answer, and the command says why.
#
# A question ocnus's watch on the merges asked about a card it could not
# start, as a canceled card holds it (chain.sh), has no agent: it is a start
# needs-human hand-off, which only the watch records, and the card has no
# task yet. So it counts as running, and `task answer` sends it nothing: it
# records the answer as the card's start answered, which ends the wait, and
# what the answer says, such as removing a relation in Linear and starting
# the card, is the human's to do.
#
# A merge answered with merge is not sent to the agent: it merges each of the
# card's open pull requests on the forge (forge.sh), by squash, whatever
# method the forge's own merge button would use for the human in that repo,
# and only when the forge would merge every one of them as it stands, in a
# repo that allows squash merging. Then ocnus's watch on the
# merges (merges.sh) records the merge and finishes the task, as it does when
# the human merges on GitHub. Nothing is ever forced, and no auto-merge is
# turned on.
#
# A permission prompt is seen through a hook. Every claude that `task new`
# and `task build` start gets a PermissionRequest hook (ask_hooks, given with
# --settings= by profile_args, in task.sh): `ocnus task hold <space>
# <card>`. Claude Code runs it beside the prompt, with the tool and its
# input on stdin, and the decision it prints closes the prompt. The hook
# writes the question to asks/<space>/<card>/<id>.json in ocnus's folder,
# and waits. `task answer` leaves the option beside that file, as
# <id>.answer, put there whole and only when no answer is there. The hook
# reads it, takes it by renaming it <id>.taken, which only one of the two can
# do, and prints the decision: allow, allow with the prompt's own suggestions
# as updatedPermissions, or deny with a message that the human refused it,
# and no interrupt. An option the hook has not taken in ANSWER_HOOK_WAIT
# seconds is withdrawn, by renaming it too, so an answer is either taken or
# withdrawn, never both. While it waits it asks hc about its terminal, and
# once that is no longer blocked it ends with no decision: the prompt was
# answered in the tab, or the agent has gone. The list shows a prompt only
# while its file is there, its hook is alive and hc says its terminal is
# blocked. The hook leaves AskUserQuestion and ExitPlanMode alone, which only
# the person in the tab can answer, and any other Claude Code prompt, such as
# a sign-in, runs no such hook. Pressing keys in the tab with `hc keys` would
# answer whatever prompt is there by then, so nothing here does.
#
# Only the human answers: run from inside the session of an agent ocnus
# started, `task answer` sends nothing and merges nothing.

ASKS_DIR=$ENT_HOME/asks
ASKS_USAGE='usage: ocnus task asks <space> [--json], or: ocnus task asks --all [--json]'
ANSWER_USAGE='usage: ocnus task answer <space> <card> <question> <answer>'
# The options of a permission prompt. The last is there only when the prompt
# came with suggestions for allowing it from now on.
ASK_ALLOW='allow' ASK_REFUSE='refuse' ASK_ALWAYS='allow from now on'
# What the agent is told when the human refuses a permission prompt.
ASK_REFUSED='The human refused this, with ocnus task answer.'
# The last row Needs you draws under an agent's own list of options, as
# `task asks --json` gives it in dismiss: it turns down every option, for the
# human to say what they want in the agent's chat. `task answer` sends it as
# it sends any option, the run prompts have the agent record it as its answer
# and then wait for the human to type, and while it waits `task log` gives
# the agent the state dismissed (card_agent, in agents.sh, with
# ask_dismissed).
ASK_DISMISS='Something else / dismiss'
# Seconds between a hook's looks at its terminal and for an answer. A look
# costs a few milliseconds, and the sooner a hook sees that its prompt was
# answered in the tab, the less often the agent's next prompt finds it still
# listed.
HOLD_EVERY=1
# How many looks in a row a hook lets pass with its terminal not known to be
# blocked, before it has seen it blocked or while hc cannot answer for it.
HOLD_GRACE=10
# Seconds Claude Code lets the hook wait before it ends it: a week.
HOLD_TIMEOUT=604800
# Seconds an answer waits for an agent that is still ending its turn, for the
# agent to start on what it was sent, for a parked card's agent to start
# with it, claude first, and for a hook to take an option.
ANSWER_TURN_WAIT=30
ANSWER_START_WAIT=15
ANSWER_RESUME_WAIT=60
ANSWER_HOOK_WAIT=15
# Seconds an answer waits for a `task close` that puts the agent's session
# away to end first, as the one that parks a card once its agent asks: it
# waits for the turn to end, then sends /exit, which the agent takes at
# once, and closes the tab (close.sh). They count by the clock as well as by
# passes, each a second's sleep and a look at the tabs, so that this wait
# and the longest after it, ANSWER_RESUME_WAIT, fit in the 2 minutes Herdr's
# Needs you gives the command (ANSWER_TIMEOUT_MS, in its main.js).
ANSWER_CLOSE_WAIT=30

# --- the hook behind a permission prompt ------------------------------------

# The settings, as one line of JSON for claude's --settings=, that give the
# agent of a card the hook behind its permission prompts: a command that runs
# this copy of ocnus, told where ocnus's folder is, as billing_helper's
# is, with each path quoted for the shell that runs it. Claude Code ends a
# hook after its timeout, in seconds, so it is HOLD_TIMEOUT. It is put
# together without jq, so that an agent starts with it on a machine that has
# none. It fails for a space or a card that could not be part of a command.
#   ask_hooks <space> <card>
ask_hooks() {
  local space=$1 card=$2 cmd
  valid_name "$space" && [[ $card =~ $CARD_RE ]] || return 1
  cmd="OCNUS_HOME=$(sh_quote "$ENT_HOME") $(sh_quote "$REPO/cli/ocnus") task hold $space $card"
  printf '{"hooks":{"PermissionRequest":[{"matcher":"*","hooks":[{"type":"command","command":"%s","timeout":%s}]}]}}' \
    "$(json_str "$cmd")" "$HOLD_TIMEOUT"
}

# jq: what a permission prompt asks, from the hook's input: the tool, and
# what it would do.
ASK_TEXT_DEF='def ask_text:
  (.tool_name | if type == "string" and . != "" then . else "a tool" end) as $tool
  | (.tool_input | if type == "object" then . else {} end) as $in
  | if $tool == "Bash" and ($in.command | type) == "string" then "Allow Bash to run: \($in.command)"
    elif ($in.file_path | type) == "string" then "Allow \($tool) on the file: \($in.file_path)"
    elif ($in.notebook_path | type) == "string" then "Allow \($tool) on the notebook: \($in.notebook_path)"
    elif ($in.url | type) == "string" then "Allow \($tool) to fetch: \($in.url)"
    elif ($in | length) == 0 then "Allow \($tool)"
    else ($in | tojson) as $json
      | "Allow \($tool) with: \(if ($json | length) > 2000 then $json[0:2000] + " ..." else $json end)"
    end;'

# jq: what allowing a permission prompt from now on would add, from the
# hook's input: its permission_suggestions, the updatedPermissions that
# hold_decide gives back, as a list of text, for a confirm to show. A rule is
# its tool and what it covers, as Bash(npm test:*), or its tool alone, with
# deny or ask first when it is not to allow; a mode is `mode <mode>`, and a
# folder `folder <path>`. A suggestion of any other kind is its kind, then
# each rule or folder it names, so that none is left out of what is shown.
ASK_RULES_DEF='def ask_rules:
  def rule: select(type == "object" and (.toolName | type) == "string" and .toolName != "")
    | if (.ruleContent | type) == "string" and .ruleContent != "" then "\(.toolName)(\(.ruleContent))" else .toolName end;
  [.permission_suggestions | if type == "array" then .[] else empty end | select(type == "object")
   | (.behavior | if type == "string" and . != "allow" then "\(.) " else "" end) as $how
   | if .type == "addRules" then .rules | arrays | .[] | rule | $how + .
     elif .type == "setMode" then .mode | strings | "mode \(.)"
     elif .type == "addDirectories" then .directories | arrays | .[] | strings | "folder \(.)"
     else (.type | if type == "string" and . != "" then . else "a suggestion" end) as $type
       | [(.rules | arrays | .[] | rule), (.directories | arrays | .[] | strings), (.mode | strings)]
       | if length == 0 then $type else .[] | "\($type) \(.)" end
     end];'

# Print what became of the hook of a permission prompt, from its pid: alive,
# while its process is there and is `task hold`; gone, when there is no such
# process, or it is another program that has been given the pid since;
# unknown, when ps does not say. -ww has ps print the whole command line,
# whatever width a terminal or COLUMNS gives it: the words come after the
# path of this copy of ocnus.
#   hold_state <pid>
hold_state() {
  local args
  case ${1:-} in '' | *[!0-9]*) printf 'gone\n'; return 0 ;; esac
  kill -0 "$1" 2>/dev/null || { printf 'gone\n'; return 0; }
  args=$(ps -ww -p "$1" -o args= 2>/dev/null) || args=''
  case $args in
    *'task hold '*) printf 'alive\n' ;;
    '') printf 'unknown\n' ;;
    *) printf 'gone\n' ;;
  esac
}

# Whether the hook of a permission prompt still waits. A question is listed
# and answered only while it does.
#   ask_alive <pid>
ask_alive() { [ "$(hold_state "${1:-}")" = alive ]; }

# Remove an emptied folder of questions, and the folders above it once they
# hold nothing.
#   asks_tidy <the card's folder under asks/>
asks_tidy() { rmdir "$1" "${1%/*}" "$ASKS_DIR" 2>/dev/null || true; }

# The question file of the hook that is running, for hold_done.
HOLD_FILE=''
# Remove the hook's question as it ends, however it ends. An option it took
# stays, as <id>.taken, for the answer that left it to see. It ignores the
# signals first: one that came while it runs would run the hook's trap, whose
# exit would end the hook there, before the folders were tidied.
hold_done() {
  trap '' HUP INT TERM
  [ -n "$HOLD_FILE" ] || return 0
  rm -f "$HOLD_FILE" "$HOLD_FILE.new" 2>/dev/null || true
  asks_tidy "${HOLD_FILE%/*}"
  HOLD_FILE=''
}

# Print the decision for an option, as Claude Code reads one from a
# PermissionRequest hook. From now on gives the prompt's own suggestions back
# as the permissions to add, and a refusal does not interrupt the agent.
# Anything else prints nothing, which decides nothing.
#   hold_decide <option> <the hook's input>
hold_decide() {
  case $1 in
    "$ASK_ALLOW")
      printf '%s\n' '{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"allow"}}}'
      ;;
    "$ASK_ALWAYS")
      printf '%s' "$2" | jq -c '{hookSpecificOutput: {hookEventName: "PermissionRequest",
        decision: ({behavior: "allow"}
          + ((.permission_suggestions | if type == "array" and length > 0 then {updatedPermissions: .} else {} end)))}}' \
        2>/dev/null || true
      ;;
    "$ASK_REFUSE")
      printf '{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"deny","message":"%s"}}}\n' \
        "$(json_str "$ASK_REFUSED")"
      ;;
  esac
}

# The hook: `task hold <space> <card>`, which Claude Code runs beside a
# permission prompt of that card's agent, with the prompt on stdin. It writes
# the question, then waits for an answer or for the prompt to go, looking
# every HOLD_EVERY seconds. It takes an answer only while hc says its
# terminal is blocked, so that one left as the prompt was answered in the tab
# is not taken. Whatever is missing or goes wrong, it prints nothing and
# exits zero, which decides nothing and leaves the prompt in the tab as it
# was: an error would show in the agent's tab, and anything else it printed
# would be read as its decision. It has no terminal to ask hc about outside
# herdr-core, so there it ends at once.
task_hold() {
  local space=${1:-} card=${2:-} term=${HC_TERMINAL_ID:-} input tool id dir file old
  [ "$#" = 2 ] && valid_name "$space" && [[ $card =~ $CARD_RE ]] || return 0
  [ ! -t 0 ] || return 0
  input=$(cat) || return 0
  [ -n "$term" ] && have_hc && command -v jq >/dev/null 2>&1 || return 0
  tool=$(printf '%s' "$input" | jq -r 'if type == "object"
    and (.hook_event_name // "PermissionRequest") == "PermissionRequest"
    then (.tool_name | strings) else empty end' 2>/dev/null) || return 0
  case $tool in '' | AskUserQuestion | ExitPlanMode) return 0 ;; esac
  card=$(printf '%s' "$card" | tr '[:lower:]' '[:upper:]')
  dir=$ASKS_DIR/$space/$card
  # The question copies what the tool would run, which may hold a secret, so
  # the folders and the file this makes are the human's alone.
  umask 077
  mkdir -p "$dir" 2>/dev/null || return 0
  # What an earlier hook or answer of this card left when it was stopped
  # part-way: the question of a hook that has gone, and an option or a mark
  # older than any answer waits. A question whose hook ps cannot answer for
  # is left, since the hook may be waiting.
  for old in "$dir"/p*.json; do
    [ -f "$old" ] || continue
    [ "$(hold_state "$(jq -r '.pid // empty' "$old" 2>/dev/null)")" != gone ] || rm -f "$old" 2>/dev/null || true
  done
  find "$dir" -type f \( -name 'p*.answer' -o -name 'p*.answer.*' -o -name 'p*.taken' -o -name 'p*.json.new' \) \
    -mmin +5 -exec rm -f {} + 2>/dev/null || true

  id=$(LC_ALL=C od -A n -t x1 -N 4 /dev/urandom 2>/dev/null | LC_ALL=C tr -d ' \n') || id=''
  [ "${#id}" = 8 ] || id=$(printf '%08x' "$(( ($(date +%s) * 31 + $$) % 4294967296 ))")
  id=p$id
  file=$dir/$id.json
  HOLD_FILE=$file
  trap hold_done EXIT
  trap 'exit 0' HUP INT TERM
  printf '%s' "$input" | jq -c --arg id "$id" --arg space "$space" --arg card "$card" --arg terminal "$term" \
    --argjson pid "$$" --argjson asked "$(date +%s)" "$ASK_TEXT_DEF$ASK_RULES_DEF"'
    {id: $id, space: $space, card: $card, at: ($asked | todate), asked: $asked, pid: $pid,
     terminal: $terminal, tool: .tool_name, text: ask_text,
     always: (.permission_suggestions | type == "array" and length > 0), rules: ask_rules}' > "$file.new" 2>/dev/null &&
    mv -f "$file.new" "$file" 2>/dev/null || return 0

  local seen=0 misses=0 option
  while :; do
    case $(terminal_doing "$term") in
      blocked)
        seen=1 misses=0
        # Read first, then take it: the rename fails when the answer was
        # withdrawn meanwhile, and nothing is decided then.
        option=''
        if [ -f "$dir/$id.answer" ] && { IFS= read -r option < "$dir/$id.answer"; } 2>/dev/null &&
          mv "$dir/$id.answer" "$dir/$id.taken" 2>/dev/null; then
          hold_decide "$option" "$input"
          return 0
        fi
        ;;
      unknown)
        misses=$((misses + 1))
        [ "$misses" -lt "$HOLD_GRACE" ] || return 0
        ;;
      *)
        # The prompt is gone: answered in the tab, or the agent has gone on.
        [ "$seen" = 0 ] || return 0
        misses=$((misses + 1))
        [ "$misses" -lt "$HOLD_GRACE" ] || return 0
        ;;
    esac
    sleep "$HOLD_EVERY" || return 0
  done
}

# --- the list ---------------------------------------------------------------

# The kind of a needs-human hand-off, as ASK_KIND, from its step and its
# options: the option lines sdlc-breakdown, sdlc-quick and sdlc-pr record
# are pinned in test/skills-breakdown.sh, test/skills-quick.sh and
# test/skills-pr.sh.
#   ask_kind <step> <options>
ASK_KIND=choice
ask_kind() {
  local step=$1 first=${2%% | *}
  first=${first#"${first%%[![:space:]]*}"}
  first=${first%"${first##*[![:space:]]}"}
  ASK_KIND=choice
  case $step in
    pr) [ "$first" != merged ] || ASK_KIND=merge ;;
    breakdown | quick) case $first in approve*) ASK_KIND=approval ;; esac ;;
  esac
}

# Whether an answer an agent recorded is ASK_DISMISS: in any case, and with
# spaces around it.
#   ask_dismissed <answer>
ask_dismissed() {
  local a=$1
  a=${a#"${a%%[![:space:]]*}"}
  a=${a%"${a##*[![:space:]]}"}
  [ "${#a}" = "${#ASK_DISMISS}" ] || return 1
  [ "$(tr '[:upper:]' '[:lower:]' <<< "$a")" = "$(tr '[:upper:]' '[:lower:]' <<< "$ASK_DISMISS")" ]
}

# The same kind as SQL, for the list's JSON (cards_sql, in handoff.sh): merge,
# approval or choice, from the columns that hold the hand-off's step and its
# options. The first option is the text before the first " | ", without the
# spaces around it, as ask_kind takes it, and GLOB, unlike LIKE, minds the
# case, as `case` does. A change to one is a change to both.
#   ask_kind_sql <step column> <options column>
ask_kind_sql() {
  local first="trim(substr($2, 1, instr($2 || ' | ', ' | ') - 1))"
  printf "case when %s = 'pr' and %s = 'merged' then 'merge'
    when %s in ('breakdown', 'quick') and %s glob 'approve*' then 'approval' else 'choice' end" \
    "$1" "$first" "$1" "$first"
}

# The links of the open pull requests of a card that waits on its merge, a
# line each: the ones ocnus's watch on the merges last saw open, one in
# conflict among them, from the card's .pulls file (merges_check, in
# merges.sh), or before its first pass the links in the question's own text,
# those that FORGE_PULL_RE matches (forge.sh).
#   ask_pulls <space> <card> <the question>
ask_pulls() {
  local file=$ENT_HOME/merges/$1/$2.pulls text=$3 state url
  if [ -f "$file" ]; then
    while read -r state url; do
      case $state in open | conflict) [ -z "$url" ] || printf '%s\n' "$url" ;; esac
    done < "$file"
    return 0
  fi
  while [[ $text =~ $FORGE_PULL_RE ]]; do
    printf '%s\n' "${BASH_REMATCH[0]}"
    text=${text#*"${BASH_REMATCH[0]}"}
  done
}

# What the agents of a card that waits on its merge have used in all, as one
# JSON object, {tokens, cost, partial, text}: the card's row of the table told
# (cost_view, in cost.sh), read on the card's own view of the log as `task
# log` reads it (log_read, in handoff.sh), so that the two never disagree.
# tokens, cost and partial are what `task log <space> --json` gives the card,
# and text is its total in words, as the list of cards gives it (total_text).
# It prints null when nothing of the card is recorded, when what is recorded
# adds up to no tokens, and when it cannot be read: a merge with no figures
# shows no cost, never a 0, and a cost that cannot be read never stops the
# list.
#   asks_used <space> <card>
asks_used() {
  local out
  out=$(log_read "$1" "$(log_view "$1" "$2")" "
    select json_object('tokens', json(tokens), 'cost', json(cost),
      'partial', json(case when missing > 0 then 'true' else 'false' end), 'text', total_text)
    from told where part = 2 and card = $(sql_str "$2") and recorded and total > 0 limit 1;") || out=''
  printf '%s\n' "${out:-null}"
}

# The step each card of a space stands on, as one JSON object by card, for
# the permission prompts: the step that comes next when the card's latest
# hand-off is done, and that hand-off's own step otherwise, as the Step
# counts section places a card (stand_sql, in handoff.sh). A card with no
# hand-off is not in it.
#   asks_stands <space>
asks_stands() {
  local out=''
  if [ -e "$STORE" ]; then
    out=$(store "$STORE" "select json_group_object(card, stand) from (
        select card, $(stand_sql) as stand
        from (select *, row_number() over (partition by card order by id desc) as nth
          from handoffs where space = $(sql_str "$1"))
        where nth = 1);") ||
      die "could not read the hand-offs in $STORE. It may not be ocnus's store."
  fi
  [ -n "$out" ] || out='{}'
  printf '%s\n' "$out"
}

# Every question that waits on the human in a space, a line of JSON each, as
# `task asks --json` gives one, and with it what `task answer` needs: asked,
# the time it was asked in seconds since 1970, and its terminal and pid for
# a permission prompt. Each has its step: the step of its hand-off, or for a
# permission prompt the step its card stands on (asks_stands), null for a
# card with no hand-off. A choice has dismiss, ASK_DISMISS, but for the
# watch's question, and every other question has it null. A merge has its
# open pull requests (ask_pulls), checks, an object from the link of each of
# them whose checks the watch last saw still running or failed to running or
# failed, from the card's .checks file (merges_check, in merges.sh), {} with
# none, and what its card's agents have used in
# all (asks_used), which is read for a merge alone. It reads the store, the
# cost file, the watch's files, the hooks' files and hc, and changes
# nothing. The space's tabs are read only when an agent's hand-off waits,
# and a hand-off's agent counts as not running when its tab is closed or
# holds its own shell alone, as it is with no tab to look in. Such a
# question is parked when its card can be resumed with the answer
# (card_parked, in resume.sh). The watch's question has no agent, and counts
# as running: `task answer` records its answer.
#   asks_collect <space> <the space's folder>
asks_collect() {
  local space=$1 dir=$2 sep=$'\x1f' rows='' tabs=0 now
  local id card step at asked seconds text options summary running parked pulls used dismiss checks
  if [ -e "$STORE" ]; then
    rows=$(store -separator "$sep" "$STORE" "select id, card, step, at,
        coalesce(cast(strftime('%s', at) as integer), 0),
        coalesce(max(cast(strftime('%s', 'now') - strftime('%s', at) as integer), 0), 0),
        coalesce(question, ''), coalesce(options, ''), coalesce(summary, '')
      from (select *, row_number() over (partition by card order by id desc) as nth
        from handoffs where space = $(sql_str "$space"))
      where nth = 1 and status = 'needs-human' order by id;") ||
      die "could not read the hand-offs in $STORE. It may not be ocnus's store."
  fi
  while IFS=$sep read -r id card step at asked seconds text options summary; do
    [ -n "$id" ] || continue
    running=true parked=false
    if [ "$step" != start ]; then
      [ "$tabs" = 1 ] || { agents_read "$space" "$dir"; tabs=1; }
      card_seen "$card" "$(printf '%s' "$card" | tr '[:upper:]' '[:lower:]')" "$step"
      case $AGENT_SEEN in closed | none) running=false ;; esac
      [ "$running" = true ] || ! card_parked "$space" "$card" "$dir" || parked=true
    fi
    ask_kind "$step" "$options"
    pulls='' used=null checks=''
    if [ "$ASK_KIND" = merge ]; then
      pulls=$(ask_pulls "$space" "$card" "$text")
      used=$(asks_used "$space" "$card")
      # The watch's lines of the checks that run or failed (merges_check).
      { checks=$(cat "$ENT_HOME/merges/$space/$card.checks"); } 2>/dev/null || checks=''
    fi
    # An agent's own list of options ends with the dismiss row, but for the
    # watch's question, which no agent waits on.
    dismiss=''
    [ "$ASK_KIND" != choice ] || [ "$step" = start ] || dismiss=$ASK_DISMISS
    # used is taken as text and read here, so that what is not one JSON
    # object is null and never stops the list.
    jq -cn --arg id "$id" --arg card "$card" --arg kind "$ASK_KIND" --arg step "$step" --arg text "$text" \
      --arg options "$options" --arg at "$at" --argjson asked "$asked" --argjson seconds "$seconds" \
      --arg summary "$summary" --argjson running "$running" --argjson parked "$parked" --arg pulls "$pulls" --arg used "$used" \
      --arg dismiss "$dismiss" --arg checks "$checks" '
      {id: $id, card: $card, kind: $kind, text: $text,
       options: ($options | split(" | ") | map(gsub("^\\s+|\\s+$"; "")) | map(select(. != ""))
         | if $kind == "merge" and length > 0 then .[0] = "merge" else . end),
       dismiss: (if $dismiss == "" then null else $dismiss end),
       at: $at, seconds: $seconds, summary: (if $summary == "" then null else $summary end),
       words: true, running: $running, parked: $parked}
      + (if $kind == "merge" then ($pulls | split("\n") | map(select(. != ""))) as $links
          | {pulls: $links,
          checks: ($checks | split("\n") | map(split(" ") | select(length >= 2 and (.[0] == "running" or .[0] == "failed"))
            | select(.[1] as $u | $links | index([$u])) | {key: .[1], value: .[0]}) | from_entries),
          used: ($used | try fromjson catch null | if type == "object" then . else null end)} else {} end)
      + {asked: $asked, step: $step}' ||
      die "could not put $card's question together with jq."
  done <<< "$rows"

  local f q pid term stands=''
  now=$(date +%s)
  for f in "$ASKS_DIR/$space"/*/p*.json; do
    [ -f "$f" ] || continue
    q=$(jq -c 'select(type == "object" and (.id | type) == "string" and (.card | type) == "string")' "$f" 2>/dev/null) &&
      [ -n "$q" ] || continue
    pid=$(printf '%s' "$q" | jq -r '.pid // empty') term=$(printf '%s' "$q" | jq -r '.terminal // empty')
    ask_alive "$pid" && [ -n "$term" ] && [ "$(terminal_doing "$term")" = blocked ] || continue
    [ -n "$stands" ] || stands=$(asks_stands "$space") || exit 1
    printf '%s' "$q" | jq -c --argjson now "$now" --arg allow "$ASK_ALLOW" --arg refuse "$ASK_REFUSE" \
      --arg always "$ASK_ALWAYS" --argjson stands "$stands" '
      (.asked | if type == "number" then . else $now end) as $asked
      | {id, card, kind: "permission", text: (.text | if type == "string" then . else "" end),
         options: ([$allow, $refuse] + (if .always == true then [$always] else [] end)), dismiss: null,
         at: (.at | if type == "string" then . else ($asked | todate) end),
         seconds: ([$now - $asked, 0] | max), summary: null, words: false, running: true, parked: false,
         tool: (.tool | if type == "string" then . else null end),
         rules: (.rules | if type == "array" then map(strings) else [] end), step: ($stands[.card] // null),
         asked: $asked, terminal, pid}' || true
  done
}

# jq: a question as `task asks --json` gives it, without what only `task
# answer` reads.
ASK_PUBLIC='del(.asked, .terminal, .pid)'

# List the questions that wait on the human in a space, oldest first: each
# with its card, its kind, its id, when it was asked, its text, any summary,
# its options, for a merge its open pull requests, each followed by (checks
# running) or (a check failed) when the watch saw so, and for a permission
# prompt the rules allowing it from now on would add. One whose agent is not
# running says so, and one that is parked says that an answer resumes it.
# With --json, the same as one line of JSON, for programs, and for a merge
# what its card's agents have used in all too. With --all in the space's
# place, it lists every space's questions at once (asks_all).
task_asks() {
  local json=0 all=0 a
  local args=()
  for a in "$@"; do
    case $a in
      --json) json=1 ;;
      --all) all=1 ;;
      -*) die "$ASKS_USAGE" ;;
      *) args+=("$a") ;;
    esac
  done
  set -- ${args[@]+"${args[@]}"}
  if [ "$all" = 1 ]; then
    [ "$#" = 0 ] || die "$ASKS_USAGE"
    asks_all "$json"
    return
  fi
  local name=${1:-}
  [ -n "$name" ] && [ "$#" = 1 ] || die "$ASKS_USAGE"
  space_named "$name" || die "there is no ocnus space called '$name'. See: ocnus space ls"
  asks_tools
  asks_space "$name" "$json" 0
}

# Stop unless the two programs that the questions are listed with are here.
asks_tools() {
  have_sqlite || die "$SQLITE is not installed, so no hand-offs have been recorded on this machine."
  command -v jq >/dev/null 2>&1 || die "jq is not installed, so the questions cannot be listed. Install it."
}

# The questions that wait on the human in a space, as `task asks <space>`
# lists them, with --json or without, or stop, as die does, saying why. With
# all 1, as `task asks --all` lists the space: each question's line starts
# with the space's name, and the line that says how to answer one is left to
# asks_all, as is the line that says none waits, so that a space with none
# prints nothing.
#   asks_space <space> <json: 1 or 0> <all: 1 or 0>
asks_space() {
  local name=$1 json=$2 all=$3 dir list
  dir=$(cd -P "$SPACES/$name" && pwd)
  list=$(asks_collect "$name" "$dir") || exit 1
  list=$(printf '%s' "$list" | jq -cs --arg space "$name" \
    "{space: \$space, questions: (sort_by(.asked, .id) | map($ASK_PUBLIC))}") ||
    die "could not put the questions together with jq."
  if [ "$json" = 1 ]; then
    printf '%s\n' "$list"
    return 0
  fi

  # Text is anyone's: a newline in a command would start what looks like
  # another line of the list, and an escape sequence would reach the
  # terminal, so each control character becomes a space (PLAIN_DEF, in
  # linear-read.sh). --json keeps the text as it is.
  local sep=$'\x1f' rows count=0 card kind id at seconds running parked text summary options pulls rules line lead=''
  [ "$all" = 0 ] || lead="$name  "
  rows=$(printf '%s' "$list" | jq -r "$PLAIN_DEF"'
    .questions[] | [(.card | plain), .kind, (.id | plain), (.at | plain), (.seconds | tostring),
      (.running | tostring), (.parked | tostring), (.text | plain), (.summary // "" | plain),
      (.options | join(" | ") | plain),
      ((.checks // {}) as $c | (.pulls // []) | map(. + ({failed: " (a check failed)", running: " (checks running)"}[$c[.] // ""] // ""))
        | join(" ") | plain),
      ((.rules // []) | join(", ") | plain)]
    | join("\u001f")') || die "could not put the questions together with jq."
  while IFS=$sep read -r card kind id at seconds running parked text summary options pulls rules; do
    [ -n "$card" ] || continue
    [ "$count" -gt 0 ] || say "Questions waiting on you in '$name', oldest first"
    count=$((count + 1))
    took_text "$seconds"
    line="$lead$card  $kind  $id  asked $at, $TOOK ago"
    # A parked card's agent is not running either, but an answer resumes it.
    if [ "$parked" = true ]; then
      line="$line, parked: an answer resumes it"
    elif [ "$running" = false ]; then
      line="$line, agent not running"
    fi
    say "$line"
    say "    $text"
    [ -z "$summary" ] || say "    summary: $summary"
    [ -z "$pulls" ] || say "    ${FORGE_PULL}s: $pulls"
    say "    options: $options"
    [ -z "$rules" ] || say "    from now on: $rules"
  done <<< "$rows"
  [ "$all" = 0 ] || return 0
  if [ "$count" = 0 ]; then
    say "No questions waiting on you in '$name'."
    return 0
  fi
  say "Answer one with: ocnus task answer $name <card> <question> <answer>, where <question> is the id after its kind, and <answer> is one of its options, or your own words for any kind but a permission prompt."
}

# `task asks --all`: the questions that wait on the human in every space at
# once, each space in a subshell of its own (each_space), in the order `space
# ls` lists the spaces. The plain list leaves out a space with none, says so
# in one line when none waits in any space, and ends with how to answer one.
# With --json, one line, {"spaces":[…]}: each space's part is what `task asks
# <space> --json` prints, with "space" put first in each question, or
# {"space","error"} for a space whose questions could not be listed. It exits
# 0 once it has been through every space.
#   asks_all <json: 1 or 0>
asks_all() {
  local json=$1
  asks_tools
  if [ -z "$(space_names)" ]; then
    if [ "$json" = 1 ]; then printf '{"spaces":[]}\n'; else say "$NO_SPACES"; fi
    return 0
  fi
  each_space asks_space "$json" 1
  if [ "$json" = 1 ]; then
    each_json '.questions |= map({space: $space} + .)'
    return 0
  fi
  each_plain 'Could not list the questions in'
  if [ "$EACH_LISTED" = 0 ]; then
    each_none 'No questions waiting on you'
    return 0
  fi
  say ''
  say "Answer one with: ocnus task answer <space> <card> <question> <answer>, where <space> and <card> start its line, <question> is the id after its kind, and <answer> is one of its options, or your own words for any kind but a permission prompt."
}

# --- answering --------------------------------------------------------------

# Whether this runs inside the session of an agent ocnus started: claude
# with one of its profiles, which Claude Code names to what the agent runs as
# CLAUDE_CODE_AGENT, or any harness `task build` started, which it names the
# space and the card. The env file can set none of the three (load_env, in
# cli/ocnus).
answer_from_agent() {
  case ${CLAUDE_CODE_AGENT:-} in "$CARD_PROFILE" | "$BUILD_PROFILE") return 0 ;; esac
  [ -n "${OCNUS_CARD:-}" ] || [ -n "${OCNUS_SPACE:-}" ]
}

# What an answer in progress leaves to be removed as it ends: its lock, and a
# folder for GitHub's answers.
ANSWER_LOCK='' ANSWER_SCRATCH=''
answer_done() {
  [ -z "$ANSWER_SCRATCH" ] || rm -rf "$ANSWER_SCRATCH" 2>/dev/null || true
  [ -n "$ANSWER_LOCK" ] || return 0
  rm -f "$ANSWER_LOCK" 2>/dev/null || true
  asks_tidy "${ANSWER_LOCK%/*}"
  ANSWER_LOCK=''
}

# Take the lock on a hand-off's question, so that two answers given at once
# are not both sent: a file holding this run's pid, made only when there is
# none. One left by an answer that was stopped part-way, whose process has
# gone, is replaced. It fails while another answer holds it.
#   answer_lock <space> <card> <question>
answer_lock() {
  local lock=$ASKS_DIR/$1/$2/$3.lock pid=''
  mkdir -p "${lock%/*}" 2>/dev/null || return 1
  if ! (set -o noclobber; printf '%s\n' "$$" > "$lock") 2>/dev/null; then
    { read -r pid < "$lock"; } 2>/dev/null || pid=''
    case $pid in '' | *[!0-9]*) pid='' ;; esac
    if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then return 1; fi
    rm -f "$lock" 2>/dev/null || true
    (set -o noclobber; printf '%s\n' "$$" > "$lock") 2>/dev/null || return 1
  fi
  ANSWER_LOCK=$lock
}

# Stop unless the hand-off question still waits: it is the card's latest
# hand-off, and that is needs-human. ASK_STEP and ASK_OPTIONS are its step
# and its options. An id that was a question of the card's says why it no
# longer waits.
#   answer_waits <space> <card> <question>
ASK_STEP='' ASK_OPTIONS=''
answer_waits() {
  local name=$1 card=$2 id=$3 s c sep=$'\x1f' row='' last='' last_status='' status=''
  ASK_STEP='' ASK_OPTIONS=''
  s=$(sql_str "$name") c=$(sql_str "$card")
  if [ -e "$STORE" ]; then
    row=$(store -separator "$sep" "$STORE" "select
        coalesce((select id from handoffs where space = $s and card = $c order by id desc limit 1), ''),
        coalesce((select status from handoffs where space = $s and card = $c order by id desc limit 1), ''),
        coalesce((select status from handoffs where space = $s and card = $c and id = $id), ''),
        coalesce((select step from handoffs where space = $s and card = $c and id = $id), ''),
        coalesce((select options from handoffs where space = $s and card = $c and id = $id), '');") ||
      die "could not read the hand-offs in $STORE. It may not be ocnus's store."
  fi
  IFS=$sep read -r last last_status status ASK_STEP ASK_OPTIONS <<< "$row"
  [ "$status" = needs-human ] ||
    die "$card has no question $id in '$name', so nothing was sent or merged. See what waits with: ocnus task asks $name"
  [ "$last" != "$id" ] || return 0
  # A card handed over waits on the machine that picks it up (handover.sh).
  ! handed_over "$name" "$card" ||
    die "$card's question $id no longer waits here: $(handed_over_why "$name" "$card") Nothing was sent or merged."
  [ "$last_status" != needs-human ] ||
    die "$card's question $id no longer waits: its agent has asked another since, question $last. Nothing was sent or merged. See it with: ocnus task asks $name"
  die "$card's question $id no longer waits: it was answered already, in the tab or by an earlier answer. Nothing was sent or merged."
}

# The first terminal of the card's tab whose turn has ended, as close_doing
# reads it (close.sh), as card_seen reads it: idle or done as hc says, or as
# the turn file of the card's phase says once hc says working, or the card's
# own agent at rest there, as the turn hooks of the card's phase say, though
# hc reports no status for it. The tab is the write-up phase's, named after
# the card, until the work starts, then the task's, as card_seen picks it. A
# researched card's agent is in the write-up phase's tab from its research
# step on, and so is a quick card's, until the work starts (write_up_step, in
# agents.sh).
#   answer_terminal <space> <card> <the card in lower case> <step>
answer_terminal() {
  local space=$1 card=$2 low=$3 step=$4 sep=$'\x1f' name terms t writeup=0 phase=build
  ! write_up_step "$step" || { writeup=1 phase=write-up; }
  while IFS=$sep read -r name terms; do
    [ -n "$name" ] || continue
    if [ "$writeup" = 1 ]; then
      [ "$name" = "$card" ] || continue
    else
      case $name in "$low" | "$low"-*) ;; *) continue ;; esac
    fi
    for t in $terms; do
      case $(close_doing "$t" "$space" "$card" "$phase") in idle | done) printf '%s\n' "$t"; return 0 ;; esac
    done
  done <<< "$AGENT_TABS"
  return 1
}

# Send an answer to the agent of a hand-off's question, as if typed in its
# tab, and stop unless the agent starts on it. It goes only to a terminal
# whose turn has ended, as hc or the turn file says (answer_terminal), so the
# answer counts as taken once that terminal says the agent is working, or
# blocked, as one that has come to a prompt in the turn the answer began,
# and the turn file no longer says the turn has ended (close_doing, in
# close.sh), or once its turn file says go, written from that terminal since
# the second the answer was sent (turn_went), for an agent that reports no
# status. An agent that is not running is resumed with the
# answer, when its card is parked (answer_resume). While a `task close`
# waits to put the agent's session away, as the one that parks a card once
# its agent asks (session_closing, in agents.sh), nothing is typed or
# resumed: the answer waits up to ANSWER_CLOSE_WAIT seconds for it to end,
# then goes to the agent it left, or resumes the card it parked.
#   answer_send <space> <the space's folder> <card> <question> <step> <answer>
answer_send() {
  local name=$1 dir=$2 card=$3 id=$4 step=$5 answer=$6 low t='' n=0 c=0 since=0 why phase=build sent=0
  low=$(printf '%s' "$card" | tr '[:upper:]' '[:lower:]')
  command -v jq >/dev/null 2>&1 ||
    die "jq is not installed, so $card's agent could not be found. Nothing was sent."
  have_hc || die "Herdr's hc is not installed, so $card's agent could not be found. Nothing was sent."
  answer_lock "$name" "$card" "$id" ||
    die "another answer to $card's question $id is being given now. Nothing was sent."
  agents_read "$name" "$dir"
  while :; do
    if session_closing "$name" "$card" "$low" fresh; then
      [ "$c" -gt 0 ] || since=$SECONDS
      [ "$c" -lt "$ANSWER_CLOSE_WAIT" ] && [ $((SECONDS - since)) -lt "$ANSWER_CLOSE_WAIT" ] ||
        die "$(resume_closing_why "$card" "$(close_kind "$name" "$card")") It has not ended after $ANSWER_CLOSE_WAIT seconds, so nothing was sent."
      [ "$c" -gt 0 ] || say "$card's session is being put away: waiting up to $ANSWER_CLOSE_WAIT seconds for that to end"
      sleep 1 || die "stopped while waiting for $card's session to be put away. Nothing was sent."
      c=$((c + 1))
      agents_read "$name" "$dir"
      continue
    fi
    card_seen "$card" "$low" "$step"
    case $AGENT_SEEN in
      idle | done)
        t=$(answer_terminal "$name" "$card" "$low" "$step") && break
        ;;
      working) ;;
      closed | none)
        # The agent may have recorded an answer, or asked again, before it
        # exited.
        [ "$n" = 0 ] && [ "$c" = 0 ] || answer_waits "$name" "$card" "$id"
        answer_resume "$name" "$dir" "$card" "$answer"
        return 0
        ;;
      blocked)
        die "$card's agent waits on a prompt in its tab, so it cannot take the answer yet, and nothing was sent. Answer that prompt first: ocnus task asks $name"
        ;;
      error)
        die "$card's agent hit an error in its tab, so nothing was sent. Look in its tab."
        ;;
      *)
        die "what $card's agent is doing is not known: its tab $AGENT_TAB runs a program that reports no status, or hc cannot answer for it. Nothing was sent. Type the answer in that tab yourself, or end what runs there and run this again, which then resumes the card with the answer."
        ;;
    esac
    [ "$n" -lt "$ANSWER_TURN_WAIT" ] ||
      die "$card's agent is still working after $ANSWER_TURN_WAIT seconds, so nothing was sent. It may have taken an earlier answer. Try again once its turn has ended."
    [ "$n" -gt 0 ] || say "$card's agent is still ending its turn: waiting up to $ANSWER_TURN_WAIT seconds for it"
    sleep 1 || die "stopped while waiting for $card's agent. Nothing was sent."
    n=$((n + 1))
  done
  # The agent may have recorded an answer, or asked again, while its turn
  # ended, or before the close left it as it was.
  [ "$n" = 0 ] && [ "$c" = 0 ] || answer_waits "$name" "$card" "$id"

  # The answer goes as typed in the agent's tab, without the terminal this
  # runs in, such as an Orchestrate chat's, which hc would name as its
  # sender, so that the agent takes it for the human's own answer and not
  # for a message from that terminal (hc_send_command, in common.sh), and
  # after --, so that hc never takes words that start with a dash for its
  # options.
  sent=$(date +%s)
  why=$(hc_send_command "$t" -- "$answer" 2>&1 >/dev/null) || {
    why=$(printf '%s' "$why" | tr -s '\n' ' ')
    die "hc did not send the answer to $card's agent in $t${why:+ (${why% })}. Nothing was sent."
  }
  # Taken once the agent's turn has begun on it: hc says working or blocked,
  # and the turn file no longer says its turn has ended, as it does while hc
  # says working because a background shell runs (close_doing), or, for an
  # agent hc reports no status for, the turn file says go, written from that
  # terminal since the answer was sent (turn_went).
  n=0
  ! write_up_step "$step" || phase=write-up
  while :; do
    case $(close_doing "$t" "$name" "$card" "$phase") in working | blocked) break ;; esac
    ! turn_went "$name" "$card" "$phase" "$t" "$sent" || break
    [ "$n" -lt "$ANSWER_START_WAIT" ] ||
      die "the answer was sent to $card's agent in $t, but the agent has not started on it after $ANSWER_START_WAIT seconds. Look in its tab: the answer may still be in its prompt box."
    sleep 1 || die "stopped while waiting for $card's agent to start on the answer. Look in its tab."
    n=$((n + 1))
  done
  say "$card's agent, in $t, took the answer: $answer"
}

# Answer a card whose agent is not running, as answer_send found it, by
# resuming it with the answer when it is parked (card_parked and resume_card,
# in resume.sh), and stop unless its agent starts on it: the terminal the
# session continues in says the agent is working, or at a prompt, or the
# card's turn file says go, written from that terminal since the resume
# began (turn_went, in turns.sh), as for an agent that reports no status,
# within ANSWER_RESUME_WAIT seconds, since claude starts first. A card that is not
# parked takes no answer, and the command says why, with nothing sent.
#   answer_resume <space> <the space's folder> <card> <answer>
answer_resume() {
  local name=$1 dir=$2 card=$3 answer=$4 t n=0 how sent=0
  card_parked "$name" "$card" "$dir" ||
    die "$card's agent is not running: its tab is closed, or holds its own shell alone, and it cannot be resumed with the answer: $RESUME_WHY Nothing was sent."
  sent=$(date +%s)
  resume_card "$name" "$card" "$dir" "$answer" ||
    die "$card's agent is not running, and its session could not be resumed with the answer: $RESUME_WHY Nothing was sent."
  how="$card's agent was not running, so its $RESUME_KIND session was resumed with the answer, $RESUME_HOW"
  t=$RESUME_TERMINAL
  [ -n "$t" ] ||
    die "$how, but which terminal it runs in is not known, so whether the agent started on it could not be told. Look in its tab."
  while :; do
    case $(terminal_doing "$t") in working | blocked) break ;; esac
    ! turn_went "$name" "$card" "$(close_phase "$RESUME_KIND")" "$t" "$sent" || break
    [ "$n" -lt "$ANSWER_RESUME_WAIT" ] ||
      die "$how, but the agent has not started on it after $ANSWER_RESUME_WAIT seconds. Look in its tab."
    [ "$n" -gt 0 ] || say "$how: waiting up to $ANSWER_RESUME_WAIT seconds for it to start on it"
    sleep 1 || die "stopped while waiting for $card's resumed agent to start on the answer. Look in its tab."
    n=$((n + 1))
  done
  say "$how, and the agent took it: $answer"
}

# Merge each open pull request of a card's task on the forge, for the
# worktrees that task_worktrees found (TASK_WTS and TASK_BRANCHES), as
# `task answer` merges them for the human (answer_merge) and ocnus's watch
# merges them in a space with auto merge on (automerge_card, in
# automerge.sh). One call asks what the merge of each branch's newest pull
# request needs (forge_pulls with merge). Only when the forge would merge
# every open one as it stands, clean, or with checks that are not required
# still to pass, is each merged, by squash, whatever method the forge's merge
# button would use for the human in its repo, and at the commit that call
# saw (forge_merge). On GitLab, the project's own merge method decides
# whether a merge commit comes beside the squash commit. One in a repo that
# does not allow squash merging, one into the slice below's branch in no
# stack on the forge, as every stacked slice's on GitLab, closed without
# merging, in conflict, blocked, behind, a draft, or not worked out yet
# stops it with none merged, naming it and why: for squash, the setting that
# allows it (FORGE_SQUASH_ON), and for the slice below's branch, to merge the
# slice below first. With auto, so does one with no check on its newest
# commit, a check there pending or failed, or one that goes into another
# branch than its repo's default branch, as a stacked slice's does until the
# slice below has merged, in a stack on the forge too.
# One in a stack on the forge (stack_linked, in stack.sh) is merged as a
# stacked one instead, which merges every open one below it in the stack with
# it, waiting for the forge to say it merged (forge_merge with stacked).
# It says each it merged, as `merged   <URL> <how>`, and names them in
# MERGE_DONE, a space before each. It succeeds once every open one has
# merged. Else it fails with MERGE_HOW, and nothing is forced and no
# auto-merge is turned on:
#   refused  the forge would not merge every one as it stands, or auto would
#            not: MERGE_WHY is a line for each, "  <URL>: <why>", and none
#            was merged
#   merged   every one has merged already, and none was merged
#   none     the task's branches have none
#   failed   the forge did not merge one: MERGE_WHY says which and why, and
#            MERGE_DONE names those merged before it
# The forge's answers go into the folder given.
#   merge_open <space> <card> <a folder for the forge's answers> [auto]
MERGE_HOW='' MERGE_WHY='' MERGE_DONE=''
merge_open() {
  local name=$1 card=$2 scratch=$3 auto=0 sep=$'\x1f' j
  [ "${4:-}" != auto ] || auto=1
  MERGE_HOW='' MERGE_WHY='' MERGE_DONE=''
  : > "$scratch/branches"
  for ((j = 0; j < ${#TASK_WTS[@]}; j++)); do
    printf '%s\n' "$j$sep${TASK_WTS[j]}$sep${TASK_BRANCHES[j]}" >> "$scratch/branches"
  done
  FORGE_SIGN_IN=0 FORGE_CALL_WHY='' FORGE_SIGN_IN_WITH=''
  forge_pulls "$scratch" merge < "$scratch/branches" > "$scratch/pulls"

  # What the forge said of each worktree's branch: the open pull requests it
  # would merge as they stand, and what stands in the way of any other.
  local key state rest status method base pull oid checks url why merged=0 problems=''
  local ids=() oids=() urls=() repos=()
  while read -r key state rest; do
    why='' url=$rest
    case $state in
      none | '') ;;
      merged) merged=$((merged + 1)) ;;
      closed) why='it was closed without merging' ;;
      open)
        read -r status method base pull oid checks url <<< "$rest"
        # A repo that does not allow squash merging, the one way ocnus
        # merges, is named first, whatever else stands in the way. Then one
        # into the slice below's branch, unless it is in a stack on the
        # forge, which merges into the default branch with the stack: squashed
        # there, its commits would never reach the default branch, nor its
        # task finish.
        if [ "$method" != squash ]; then
          status=no-squash
        elif [ "$base" != - ] &&
          [ -z "$(stack_linked "$name" "$card" "${TASK_WTS[key]##*/}" 2>/dev/null)" ]; then
          status=into-slice
        fi
        case $status in
          clean) ;;
          no-squash)
            forge_pull "$url" || FORGE_PULL_REPO=${TASK_WTS[key]##*/}
            why="its repo, $FORGE_PULL_REPO, does not allow squash merging, the one way ocnus merges: $FORGE_SQUASH_ON"
            ;;
          into-slice)
            why="it goes into the slice below's branch, $base, where a squash would keep its commits from the default branch: merge the slice below first, and ocnus's watch moves it into the default branch"
            ;;
          dirty) why='it is in conflict with its base branch' ;;
          blocked) why="$FORGE_NAME blocks its merge, as with a required check not passed or a required review missing" ;;
          behind) why='it is behind its base branch, and its repo wants it up to date first' ;;
          draft) why='it is a draft' ;;
          *) why="$FORGE_NAME has not worked out yet whether it can be merged; try again in a moment" ;;
        esac
        if [ -z "$why" ] && [ "$auto" = 1 ]; then
          case $checks in
            passed) ;;
            none) why='it has no check on its newest commit, and auto merge needs at least one, passed' ;;
            *) why='a check on its newest commit is pending or failed' ;;
          esac
          [ -n "$why" ] || [ "$base" = - ] ||
            why="it goes into another branch than its repo's default branch, $base"
        fi
        [ -n "$why" ] ||
          ids+=("$pull") oids+=("$oid") urls+=("$url") repos+=("${TASK_WTS[key]##*/}")
        ;;
      *)
        # failed <the worktree's folder>: <why>
        url="the $FORGE_PULL of ${rest%%: *}" why="$FORGE_NAME could not be asked about it (${rest#*: })"
        ;;
    esac
    [ -z "$why" ] || problems="$problems"$'\n'"  $url: $why"
  done < "$scratch/pulls"
  [ "$FORGE_SIGN_IN" = 0 ] ||
    problems="$problems"$'\n'"  $FORGE_CLI needs signing in to $FORGE_NAME: it is signed out, or $FORGE_NAME refused its token. Sign in with: ${FORGE_SIGN_IN_WITH:-$FORGE_LOGIN}"
  if [ -n "$problems" ]; then
    MERGE_HOW=refused MERGE_WHY=$problems
    return 1
  fi
  if [ "${#ids[@]}" = 0 ]; then
    MERGE_HOW=none
    [ "$merged" = 0 ] || MERGE_HOW=merged
    return 1
  fi

  local link
  for ((j = 0; j < ${#ids[@]}; j++)); do
    link=$(stack_linked "$name" "$card" "${repos[j]}" 2>/dev/null) || link=''
    if [ -n "$link" ]; then
      if ! forge_merge "$scratch" "${ids[j]}" "${urls[j]}" squash "${oids[j]}" stacked; then
        MERGE_HOW=failed MERGE_WHY="$FORGE_NAME did not merge ${urls[j]}: $FORGE_MERGE_WHY"
        return 1
      fi
      say "merged   ${urls[j]} by squash, with each open $FORGE_PULL below it in its stack on $FORGE_NAME"
    else
      if ! forge_merge "$scratch" "${ids[j]}" "${urls[j]}" squash "${oids[j]}"; then
        MERGE_HOW=failed MERGE_WHY="$FORGE_NAME did not merge ${urls[j]}: $FORGE_MERGE_WHY"
        return 1
      fi
      say "merged   ${urls[j]} by squash"
    fi
    MERGE_DONE="$MERGE_DONE ${urls[j]}"
  done
}

# Answer a merge with merge: merge each open pull request of the card's task
# on the forge (merge_open), as the human would on the forge's own page. What
# stands in the way stops it, naming each pull request and why, or the one
# the forge did not merge and those merged before it. Then the watch is
# woken to record the merge, of each card the merge brought in. It merges
# whatever the agent is doing, running or not: the merge is the human's own.
#   answer_merge <space> <the space's folder> <card>
answer_merge() {
  local name=$1 dir=$2 card=$3 tdir
  forge_cli ||
    die "$FORGE_CLI is not installed, so $card's ${FORGE_PULL}s could not be merged. Install it ($FORGE_CLI_URL), sign in with: $FORGE_LOGIN. Nothing was merged."
  command -v jq >/dev/null 2>&1 || die "jq is not installed, so ${FORGE_NAME}'s answers cannot be read. Nothing was merged."
  tdir=$(task_folder "$dir" "$card") || exit 1
  task_worktrees "$dir" "$tdir" "$card" || die "$TASK_WHY Nothing was merged."
  ANSWER_SCRATCH=$(mktemp -d) || die "could not make a folder for ${FORGE_NAME}'s answers. Nothing was merged."
  if ! merge_open "$name" "$card" "$ANSWER_SCRATCH"; then
    case $MERGE_HOW in
      refused)
        die "$card's ${FORGE_PULL}s were not merged, since $FORGE_NAME would not merge every one of them as it stands:$MERGE_WHY
None was merged, nothing was forced and no auto-merge was turned on."
        ;;
      merged)
        merges_wake
        die "$card's ${FORGE_PULL}s have merged already, so nothing was merged. ocnus's watch records the merge within a minute."
        ;;
      none) die "$card has no $FORGE_PULL to merge: $FORGE_NAME has none on its task's branch. Nothing was merged." ;;
      *) die "$MERGE_WHY${MERGE_DONE:+. Merged before it:$MERGE_DONE}. Nothing was forced, and no auto-merge was turned on." ;;
    esac
  fi
  merges_wake
  say "Every open $FORGE_PULL of $card has merged. ocnus's watch records the merge and finishes the task, within a minute."
}

# Answer a permission prompt with one of its options: leave the option beside
# the hook's question, only when no answer is there, and wait for the hook to
# take it. An option the hook does not take within ANSWER_HOOK_WAIT seconds,
# as when the prompt was answered in the tab meanwhile, is withdrawn, so that
# nothing is allowed or refused later.
#   answer_permission <space> <card> <question> <answer>
answer_permission() {
  local name=$1 card=$2 id=$3 answer=$4 dir=$ASKS_DIR/$1/$2 q pid term options n=0 gone
  gone="$card has no permission prompt $id waiting: it was answered already, in the tab or by an earlier answer, or its agent has gone on. Nothing was sent. See what waits with: ocnus task asks $name"
  command -v jq >/dev/null 2>&1 || die "jq is not installed, so the prompt cannot be read. Nothing was sent."
  have_hc || die "Herdr's hc is not installed, so the prompt's terminal cannot be asked about. Nothing was sent."
  [[ $id =~ ^p[0-9a-f]+$ ]] && [ -f "$dir/$id.json" ] || die "$gone"
  q=$(jq -c 'select(type == "object")' "$dir/$id.json" 2>/dev/null) && [ -n "$q" ] || die "$gone"
  pid=$(printf '%s' "$q" | jq -r '.pid // empty') term=$(printf '%s' "$q" | jq -r '.terminal // empty')
  ask_alive "$pid" && [ -n "$term" ] || die "$gone"
  [ "$(terminal_doing "$term")" = blocked ] ||
    die "$card's permission prompt $id no longer waits: its terminal, $term, is no longer at a prompt, so it was answered in the tab. Nothing was sent."
  options="$ASK_ALLOW | $ASK_REFUSE"
  [ "$(printf '%s' "$q" | jq -r '.always == true')" != true ] || options="$options | $ASK_ALWAYS"
  case " | $options | " in
    *" | $answer | "*) ;;
    *) die "a permission prompt takes only one of its options, not your own words: $options. Nothing was sent." ;;
  esac
  # The option is written whole beside the question, then linked into place,
  # which fails when an answer is there: the hook never reads half of one,
  # and two answers given at once are not both left.
  printf '%s\n' "$answer" > "$dir/$id.answer.$$" 2>/dev/null ||
    die "could not write the answer in $dir. Nothing was sent."
  if ! ln "$dir/$id.answer.$$" "$dir/$id.answer" 2>/dev/null; then
    rm -f "$dir/$id.answer.$$" 2>/dev/null || true
    die "$card's permission prompt $id has an answer already, which its hook is taking. Nothing was sent."
  fi
  rm -f "$dir/$id.answer.$$" 2>/dev/null || true
  while [ ! -e "$dir/$id.taken" ]; do
    if [ ! -e "$dir/$id.json" ] || [ "$n" -ge "$ANSWER_HOOK_WAIT" ]; then
      # Withdrawn by renaming it, which fails when the hook took it first.
      if mv "$dir/$id.answer" "$dir/$id.answer.$$" 2>/dev/null; then
        rm -f "$dir/$id.answer.$$" 2>/dev/null || true
        asks_tidy "$dir"
        [ -e "$dir/$id.json" ] ||
          die "$card's permission prompt $id no longer waits: it was answered in the tab, or its agent has gone on, before its hook took the answer. Nothing was allowed or refused."
        die "the hook of $card's permission prompt $id did not take the answer within $ANSWER_HOOK_WAIT seconds, so the answer was withdrawn: nothing was allowed or refused. The prompt still waits in its tab."
      fi
      break
    fi
    sleep 1 || true
    n=$((n + 1))
  done
  rm -f "$dir/$id.taken" 2>/dev/null || true
  asks_tidy "$dir"
  say "Claude Code was given the answer to $card's permission prompt: $answer"
}

# Record the human's answer to the question ocnus's watch asked about a card
# it could not start, as the card's start answered, since no agent runs to
# take it. It is recorded only while that question is the card's latest
# hand-off, checked in the same statement, so that nothing recorded since,
# such as the card's start, is ever followed by it. The answer is made one
# plain line, cut to fit HANDOFF_LINE_MAX, as the watch cuts its notes.
#   answer_record <space> <card> <question> <answer>
answer_record() {
  local name=$1 card=$2 id=$3 answer s c row
  answer=$(plain_note "$4")
  [ "${#answer}" -le "$HANDOFF_LINE_MAX" ] || answer="${answer:0:$((HANDOFF_LINE_MAX - 3))}..."
  s=$(sql_str "$name") c=$(sql_str "$card")
  row=$(store -bail "$STORE" "begin immediate;
    insert into handoffs (at, space, card, step, status, answer)
      select $(sql_str "$(date -u +%Y-%m-%dT%H:%M:%SZ)"), $s, $c, 'start', 'answered', $(sql_str "$answer")
      where (select id from handoffs where space = $s and card = $c order by id desc limit 1) = $id;
    select changes();
    commit;") || die "could not record the answer to $card's question $id in $STORE. Nothing was recorded."
  [ "$row" = 1 ] ||
    die "$card's question $id no longer waits: it was answered already, or the card has started since. Nothing was recorded."
  say "Recorded your answer to $card's question: $answer"
  say "No agent takes it, since $card has not started: what it says is yours to do, in Linear or with ocnus task start $name $card. task log no longer shows $card waiting on you."
}

# Answer one question, the one `task asks` listed under that id, with one of
# its options or, for any kind but a permission prompt, the human's own
# words. Words after the first are joined to it, so the answer need not be
# quoted. It exits zero only once the agent has taken the answer, the hook
# has, or the pull requests have merged, or, for the question of ocnus's
# watch, once the answer is recorded.
task_answer() {
  local name=${1:-} card=${2:-} id=${3:-} answer plain dir
  [ "$#" -ge 4 ] && [ -n "$name" ] && [ -n "$id" ] || die "$ANSWER_USAGE"
  shift 3
  answer=$*
  ! answer_from_agent ||
    die "this runs inside the session of an agent ocnus started, and only the human answers a question. Nothing was sent and nothing was merged."
  space_named "$name" || die "there is no ocnus space called '$name'. See: ocnus space ls"
  dir=$(cd -P "$SPACES/$name" && pwd)
  card=$(handoff_card "$name" "$card" answer) || exit 1
  answer=${answer#"${answer%%[![:space:]]*}"}
  answer=${answer%"${answer##*[![:space:]]}"}
  [ -n "$answer" ] || die "the answer is empty. $ANSWER_USAGE"
  # A line break is the human's own, in their own words. Any other control
  # character, such as an escape, would be typed into the agent's terminal.
  plain=${answer//$'\n'/}
  plain=${plain//$'\t'/}
  case $plain in
    *[[:cntrl:]]*) die "the answer has a control character in it. Give plain text. Nothing was sent." ;;
  esac
  trap answer_done EXIT
  case $id in
    p*) answer_permission "$name" "$card" "$id" "$answer" ;;
    *[!0-9]*)
      die "'$id' is not a question's id. See the questions and their ids with: ocnus task asks $name"
      ;;
    *)
      have_sqlite || die "$SQLITE is not installed, so no hand-offs are recorded on this machine."
      answer_waits "$name" "$card" "$id"
      # A card another machine has taken since waits there, not here: it is
      # recorded as handed over here, and nothing is sent, recorded or
      # merged (linear-holder.sh).
      holder_check "$name" "$card" ||
        die "$card's question $id no longer waits here: $HOLDER_WHY Nothing was sent or merged."
      ask_kind "$ASK_STEP" "$ASK_OPTIONS"
      if [ "$ASK_STEP" = start ]; then
        answer_record "$name" "$card" "$id" "$answer"
      elif [ "$ASK_KIND" = merge ] && [ "$answer" = merge ]; then
        answer_merge "$name" "$dir" "$card"
      else
        answer_send "$name" "$dir" "$card" "$id" "$ASK_STEP" "$answer"
      fi
      ;;
  esac
}
