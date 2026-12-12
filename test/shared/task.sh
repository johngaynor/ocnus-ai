# The helpers and fixtures that more than one task area uses: the areas
# test/task-*.sh, the tests for tasks. Each of them sources this file as it
# loads, after the helpers every case has, in test/helpers/, which
# test/run.sh sources first. This file is not an area: test/run.sh takes no
# file in a folder for one. A helper that only one task area uses is in that
# area's file.

# --- tasks: writing a card up -----------------------------------------------

# The space "demo" on a machine that is set up: skills linked, an agent on PATH,
# and herdr-core running.
card_demo() {
  claude_links_made
  space_made demo
  stub claude
  stub_core
  : > "$TMP/herdr-calls.log"
}
# 0 too when nothing has asked Herdr anything, so there is no log.
tab_calls() { cat "$TMP/herdr-calls.log" 2>/dev/null | grep -c '^do tab\.new ' || true; }
# The command of the statusLine claude is given, which saves the usage
# limits Claude Code hands it (usage.sh) and records what the session used as
# the card $2's of the space $1, in the phase $3, on the account $4 (cost.sh),
# as the case's copy of ocnus, told where the case's ocnus folder is.
#   usage_line <space> <card> <phase> <account>
usage_line() {
  printf "OCNUS_HOME=%s %s usage record '%s' '%s' '%s' '%s'" "'$HOME/.config/ocnus'" "'$REPO/cli/ocnus'" "$1" "$2" "$3" "$4"
}
# The --settings= claude is given on the subscription while the host is not
# recorded, for the card $2 of the space $1 in the phase $3: the hook behind
# its permission prompts, `task hold` for that card (asks.sh), the rules
# hook, rules_line's (rules.sh), with the turn hooks' PreToolUse after it,
# the rest of the turn hooks, turn_line's for the same card (turns.sh), each
# event with the subagent hooks of it after it, sub_line's for the same card
# (subagents.sh), then the subagent hooks of the events the turn hooks have
# none of, and the statusLine, whose command is usage_line's for the same
# words and the account $4. Each runs the case's copy of ocnus,
# cli/agent-rules, cli/turn-mark or cli/agent-mark, told where the case's
# ocnus folder is.
#   usage_settings <space> <card> <phase> <account>
usage_settings() {
  local start go stop fail pre post batch clear sgo sstop sstart end one='{"type":"command","command":"%s"}'
  start=$(turn_line start "$1" "$2" "$3") go=$(turn_line go "$1" "$2" "$3") stop=$(turn_line stop "$1" "$2" "$3")
  fail=$(turn_line fail "$1" "$2" "$3") pre=$(turn_line pre "$1" "$2" "$3") post=$(turn_line post "$1" "$2" "$3")
  batch=$(turn_line batch "$1" "$2" "$3")
  clear=$(sub_line clear "$1" "$2" "$3") sgo=$(sub_line go "$1" "$2" "$3") sstop=$(sub_line stop "$1" "$2" "$3")
  sstart=$(sub_line start "$1" "$2" "$3") end=$(sub_line end "$1" "$2" "$3")
  printf -- '--settings={"hooks":{"PermissionRequest":[{"matcher":"*","hooks":[{"type":"command","command":"OCNUS_HOME=%s %s task hold %s %s","timeout":604800}]}],"PreToolUse":[{"matcher":"*","hooks":['"$one"']},{"matcher":"*","hooks":['"$one"']}],"SessionStart":[{"matcher":"startup|resume|clear","hooks":['"$one"']},{"matcher":"compact","hooks":['"$one"']},{"matcher":"startup|resume","hooks":['"$one,$one"']}],"UserPromptSubmit":[{"hooks":['"$one"']},{"hooks":['"$one"']}],"PostToolUse":[{"matcher":"*","hooks":['"$one"']}],"PostToolUseFailure":[{"matcher":"*","hooks":['"$one"']}],"PostToolBatch":[{"hooks":['"$one"']}],"Stop":[{"hooks":['"$one"']},{"hooks":['"$one"']}],"StopFailure":[{"hooks":['"$one"']},{"hooks":['"$one"']}],"SubagentStart":[{"hooks":['"$one"']}],"SubagentStop":[{"hooks":['"$one"']}]},"statusLine":{"type":"command","command":"%s"}}' \
    "'$HOME/.config/ocnus'" "'$REPO/cli/ocnus'" "$1" "$2" "$(rules_line)" "$pre" "$start" "$go" "$clear" "$sgo" "$go" "$sgo" \
    "$post" "$post" "$batch" "$stop" "$sstop" "$fail" "$sstop" "$sstart" "$end" "$(usage_line "$@")"
}
# The command of the rules hook every agent is given (rules.sh): the case's
# copy of cli/agent-rules, told where the case's ocnus env file is.
rules_line() { printf "'%s' '%s'" "$REPO/cli/agent-rules" "$HOME/.config/ocnus/.env"; }
# The same, as a string in JSON.
usage_settings_json() { printf '"%s"' "$(usage_settings "$@" | sed 's/"/\\"/g')"; }
# The command of a turn hook every agent is given (turns.sh): the case's copy
# of cli/turn-mark with the mark $1, start, go, pre, post, batch, stop or
# fail, and the turn file of the card $3 of the space $2 in the phase $4.
#   turn_line <start | go | pre | post | batch | stop | fail> <space> <card> <phase>
turn_line() { printf "'%s' %s '%s'" "$REPO/cli/turn-mark" "$1" "$(turn_file "$2" "$3" "$4")"; }
# The command of a subagent hook every agent is given (subagents.sh): the
# case's copy of cli/agent-mark with the mark $1, go, stop, start, end or
# clear, and the folder of the card $3 of the space $2 in the phase $4.
#   sub_line <go | stop | start | end | clear> <space> <card> <phase>
sub_line() { printf "'%s' %s '%s'" "$REPO/cli/agent-mark" "$1" "$(sub_dir "$2" "$3" "$4")"; }
# The folder of the card $2 of the space $1 in the phase $3, which the
# subagent hooks write and `task log` reads (subagents.sh).
#   sub_dir <space> <card> <phase>
sub_dir() { printf '%s' "$HOME/.config/ocnus/subagents/$1/$2.$3"; }

# Herdr has the space demo's Herdr space open, spcmine, listed on several
# lines, as the app lists it.
demo_open_in_herdr() {
  cat > "$TMP/herdr-ls.json" <<EOF
{
  "spaces": [
    {
      "id": "spcmine",
      "name": "demo",
      "folder": "$P/demo",
      "tabs": []
    }
  ],
  "recent": []
}
EOF
}
# Herdr has the space's Herdr space open, spcmine, as demo_open_in_herdr
# lists it, and the stand-in hc says the terminal tc, which HC_TERMINAL_ID
# names to every command run in it, has the labels $1, a JSON object, or
# knows no tc with none. Herdr has been asked nothing yet.
#   from_terminal [<labels>]
from_terminal() {
  demo_open_in_herdr
  rm -f "$TMP/hc-get-tc.json"
  [ -z "${1:-}" ] || printf '{"address":"tc","state":"live","labels":%s}\n' "$1" > "$TMP/hc-get-tc.json"
  : > "$TMP/herdr-calls.log"
}

# --- tasks: writing a card up with the Herdr app closed ---------------------

# The Herdr app with its window closed. herdr-core still runs.
app_closed() { : > "$TMP/herdr-closed"; }
# The first message task new gives the agent for the card $1.
first_message() { sed -e "s/{card}/$1/g" -e "s/{space}/demo/g" "$REPO/prompts/task-new.md"; }
# Whether the card $1's log has the row task new records when it starts.
# The log is read whole first: grep -q stops at the row, and the log goes on
# after it, which a pipe would end with SIGPIPE.
start_logged() { grep -Eq '  new +done, then define$' <<< "$("$E" task log demo "$1" 2>/dev/null)"; }
HEX32='[0-9a-f]{32}'

# The words claude starts after for the card $1, which take
# ANTHROPIC_API_KEY and ANTHROPIC_AUTH_TOKEN out of its environment and name
# the agent the caller of its Linear requests, then claude.
no_anthropic() {
  printf '["env","-u","ANTHROPIC_API_KEY","-u","ANTHROPIC_AUTH_TOKEN","OCNUS_CALLER=agent:%s","claude"]' "$1"
}

# --- tasks: starting the work -----------------------------------------------

# A real repo at $1 with one commit on main, cloned from a bare origin at $1.origin.git.
make_git_repo() {
  mkdir -p "$(dirname "$1")"
  git init -q -b main "$1.seed"
  git -C "$1.seed" -c user.name=t -c user.email=t@t commit -q --allow-empty -m init
  git clone -q --bare "$1.seed" "$1.origin.git"
  git clone -q "$1.origin.git" "$1"
  rm -rf "$1.seed"
}
has_branch() { git -C "$1" show-ref --verify --quiet "refs/heads/$2"; }

# The space "demo" with a real repo for each name given, a Linear that has
# the card ABC-1, titled X, of type feat, whose task is on feat/abc-1-x, and
# herdr-core running.
task_demo() {
  local r
  space_made demo
  for r in "$@"; do
    make_git_repo "$HOME/Dev/$r"
    space_repo_made demo "$HOME/Dev/$r"
  done
  API=$HOME/Dev/api T=$P/demo/tasks
  linear_has_card ABC-1 X feat
  stub_core
}

# The call task start makes of the app for the tab of the task $1, in the
# folder $2: its command is /bin/sh running the line $3, or the one that
# starts ABC-1's agent. Neither may hold a " or a \. Given the id of a Herdr
# space, $4, the tab opens behind what Herdr shows, as with --no-focus: in
# that space, with focus false.
#   start_tab <task> <folder> [<line>] [<Herdr space>]
start_tab() {
  local behind=''
  [ -z "${4:-}" ] || behind=",\"space\":\"$4\",\"focus\":false"
  printf 'do tab.new {"name":"%s","folder":"%s","argv":["/bin/sh","-c","%s"]%s}' \
    "$1" "$2" "${3:-ocnus task build demo ABC-1}" "$behind"
}
# The line that the last tab the app was asked for runs, with /bin/sh -c and
# no first message, or what its argv is instead.
tab_line() {
  grep '^do tab\.new ' "$TMP/herdr-calls.log" 2>/dev/null | tail -n 1 | sed 's/^do tab\.new //' |
    jq -r 'if (.argv | length) == 3 and .argv[0] == "/bin/sh" and .argv[1] == "-c" and (has("task") | not)
      then .argv[2] else "not /bin/sh -c <line> alone: \(.)" end' 2>&1
}
# The labels on the terminal of ABC-1's task, as `hc label` is given them.
TASK_LABELS='ocnus.space=demo ocnus.card=ABC-1 ocnus.tab=abc-1-x'

# --- tasks: the card a task is started from ---------------------------------

# task start must stop before it makes anything, and say what to do: its
# message holds $1. The rest are task start's arguments after the space.
start_refused() {
  local want=$1 out
  shift
  if out=$("$E" task start demo "$@" 2>&1); then fail "task start exited zero: $out"; fi
  case $out in *"$want"*) ;; *) fail "the message does not say '$want': $out" ;; esac
  [ ! -e "$P/demo/tasks" ] || fail "made a tasks folder"
  ! grep -q '^do tab\.new ' "$TMP/herdr-calls.log" 2>/dev/null || fail "asked Herdr for a tab"
}

# --- tasks: starting the work, continued ------------------------------------

# The hc that stub_core makes, except that `hc run` fails as herdr-core does
# when it cannot start a terminal.
core_run_fails() {
  mv "$TMP/bin/hc" "$TMP/bin/hc-core"
  stand_in "$TMP/bin/hc" <<EOF
#!/usr/bin/env bash
if [ "\$1" = run ]; then
  echo "\$*" >> "$TMP/hc-calls.log"
  echo '{"error":{"kind":"unavailable","message":"no room for another terminal"}}' >&2
  exit 1
fi
exec "$TMP/bin/hc-core" "\$@"
EOF
}

# --- tasks: starting the work with the Herdr app closed ---------------------

# What a task start for ABC-1 that stopped before it made anything has left:
# no task folder, no branch, nothing opened in the app or started in
# herdr-core, and no start in the log. $1 says which run it was.
nothing_started() {
  [ ! -e "$T" ] || fail "made a tasks folder ($1)"
  has_branch "$API" feat/abc-1-x && fail "made a branch ($1)"
  [ "$(hc_runs)" = 0 ] || fail "started a terminal in herdr-core ($1): $(hc_calls)"
  ! grep -q '^do ' "$TMP/herdr-calls.log" 2>/dev/null || fail "asked the app to do something ($1): $(cat "$TMP/herdr-calls.log")"
  # Read whole first, as in case_task_start_starts_in_herdr_core: a start row with
  # notes under it would close the pipe on them, and the check would pass.
  local log
  log=$("$E" task log demo ABC-1 2>/dev/null) || true
  ! grep -q 'start      done' <<<"$log" || fail "recorded a start ($1)"
}

# --- tasks: waking the recorder ---------------------------------------------

# Recording on, as `host on` leaves it: the host folder is there.
host_recording_on() { mkdir -p "$HOME/.config/ocnus/host"; }

# --- tasks: marking the agent's time while recording ------------------------

# The hooks of the --settings= argument among the arguments on stdin, one
# argument a line, a line each, as "<event> <matcher, or -> <type>
# <command>", in the order given; nothing when there is none.
hooks_in() {
  sed -n 's/^--settings=//p' | jq -r '.hooks | to_entries[] | .key as $e | .value[]
    | (.matcher // "-") as $m | .hooks[] | "\($e) \($m) \(.type) \(.command)"' 2>&1
}
# The hooks an agent starts with while recording is on, as hooks_in prints
# them: the ones that mark its time in the marks file $1; beside the one that
# marks a tool call's start, the rules hook (rules.sh); beside the one that
# marks a permission prompt, the hook behind the prompt, `task hold` for
# the card the marks file is named after (asks.sh); and after the ones that
# mark a start, a prompt, a tool call's start and end and a stop, the turn
# hook of the same event, for the card and the phase the marks file is named
# after (turns.sh), and after those of a start, a prompt and a stop, the subagent
# hooks of the same event, for the same card and phase, then the turn hook of
# a batch of tool calls that has resolved, which no hook marks the time of,
# with the subagent hooks of a subagent's start and stop last (subagents.sh).
want_hooks() {
  local m="'$REPO/cli/host-mark'" f="'$1'" card=${1##*/} phase=${1##*.} start go stop post sgo sstop
  card=${card%.*}
  start=$(turn_line start demo "$card" "$phase") go=$(turn_line go demo "$card" "$phase") stop=$(turn_line stop demo "$card" "$phase")
  post=$(turn_line post demo "$card" "$phase")
  sgo=$(sub_line go demo "$card" "$phase") sstop=$(sub_line stop demo "$card" "$phase")
  printf '%s\n' "SessionStart startup|resume command $m start $f" "SessionStart startup|resume|clear command $start" \
    "SessionStart compact command $go" \
    "SessionStart startup|resume command $(sub_line clear demo "$card" "$phase")" "SessionStart startup|resume command $sgo" \
    "UserPromptSubmit - command $m prompt $f" "UserPromptSubmit - command $go" "UserPromptSubmit - command $sgo" \
    "PreToolUse * command $m pre $f" "PreToolUse * command $(rules_line)" "PreToolUse * command $(turn_line pre demo "$card" "$phase")" \
    "PostToolUse * command $m post $f" "PostToolUse * command $post" \
    "PostToolUseFailure * command $m post $f" "PostToolUseFailure * command $post" \
    "PermissionRequest * command $m ask $f" \
    "PermissionRequest * command OCNUS_HOME='$HOME/.config/ocnus' '$REPO/cli/ocnus' task hold demo $card" \
    "Stop - command $m stop $f" "Stop - command $stop" "Stop - command $sstop" \
    "StopFailure - command $m stop $f" "StopFailure - command $(turn_line fail demo "$card" "$phase")" "StopFailure - command $sstop" \
    "SessionEnd - command $m stop $f" "PostToolBatch - command $(turn_line batch demo "$card" "$phase")" \
    "SubagentStart - command $(sub_line start demo "$card" "$phase")" "SubagentStop - command $(sub_line end demo "$card" "$phase")"
}
# The marks file of the card $1 of the space demo, in the phase $2.
marks_file() { printf '%s' "$HOME/.config/ocnus/host/marks/demo/$1.$2"; }
# Each argument the build agent was given, a line each.
agent_args() {
  local n
  for n in $(seq 1 "$(cat "$TMP/agent-argc")"); do agent_arg "$n"; echo; done
}

# --- tasks: a research card -------------------------------------------------

# The card $1's log, read whole.
log_of() { "$E" task log demo "$1" 2>&1; }

# The space demo as card_demo sets it up, with a real repo for each name
# given, as task_demo makes them, and a Linear that has the card ABC-1,
# titled How are orders exported and typed research. Its task is RT.
research_demo() {
  local r
  card_demo
  for r in "$@"; do
    make_git_repo "$HOME/Dev/$r"
    space_repo_made demo "$HOME/Dev/$r"
  done
  API=$HOME/Dev/api WEB=$HOME/Dev/web T=$P/demo/tasks RT=$P/demo/tasks/abc-1-how-are-orders-exported
  linear_has_card ABC-1 'How are orders exported' research
  : > "$TMP/herdr-calls.log"
}

# --- tasks: the profile's model and effort ----------------------------------

# The argv of the last tab task new opened, as one line of JSON. The session
# ID it gives claude, as --session-id=<ID>, is new at each start, so it is
# set aside: the ID alone goes in $TMP/tab-session, which is empty when the
# argv had none, and the argv is printed without it.
tab_argv() {
  last_call | sed 's/^do tab\.new //' |
    jq -r '.argv[] | select(startswith("--session-id=")) | ltrimstr("--session-id=")' > "$TMP/tab-session" 2>/dev/null
  last_call | sed 's/^do tab\.new //' | jq -c '.argv | map(select(startswith("--session-id=") | not))' 2>&1
}

# --- tasks: setup -----------------------------------------------------------

# Give a repo made by task_demo a justfile on its default branch, here and on
# its origin. $2 is the justfile's text; the default has a setup recipe.
give_setup() {
  local repo=$HOME/Dev/$1
  printf '%b' "${2:-setup:\n\techo\n}" > "$repo/justfile"
  git -C "$repo" add justfile
  git -C "$repo" -c user.name=t -c user.email=t@t commit -q -m justfile
  git -C "$repo" push -q origin main
}

# Setup is off unless OCNUS_SETUP is 1. The cases about what it does turn
# it on.
setup_on() { export OCNUS_SETUP=1; }

# --- tasks: the agent's turn ------------------------------------------------

# What happens while the agent's turn goes on: once `hc wait` is called,
# the stand-in hc first puts each file given in place from <file>.on-wait,
# such as the list of herdr-core's terminals with a close that started, or
# a store with a hand-off recorded. Only the first wait after it does.
#   on_wait <file>...
on_wait() {
  printf '%s\n' "$@" >> "$TMP/hc-on-wait"
  [ ! -f "$TMP/bin/hc-until-wait" ] || return 0
  mv "$TMP/bin/hc" "$TMP/bin/hc-until-wait"
  stand_in "$TMP/bin/hc" <<EOF
#!/usr/bin/env bash
if [ "\$1" = wait ] && [ -f "$TMP/hc-on-wait" ]; then
  while IFS= read -r f; do [ ! -f "\$f.on-wait" ] || mv "\$f.on-wait" "\$f"; done < "$TMP/hc-on-wait"
  rm -f "$TMP/hc-on-wait"
fi
exec "$TMP/bin/hc-until-wait" "\$@"
EOF
}

# --- tasks: the agent in the task's tab -------------------------------------

# The space "demo" as task start leaves it for the card ABC-1: skills
# linked, the task's folder with a worktree's folder in it, and an agent on
# PATH that notes where it ran and what it was told.
build_demo() {
  claude_links_made
  space_made demo
  agent_stub claude
  WT=$P/demo/tasks/abc-1-x/api
  mkdir -p "$WT"
}
agent_ran() { [ -e "$TMP/agent-folder" ]; }

# An agent on PATH, named $1, that notes where it ran, how many arguments it
# was given, each one in agent-arg.<n>, its last, the first message, in
# agent-message, the space and card it was named, as
# OCNUS_SPACE|OCNUS_CARD, in agent-env, the Anthropic variables
# that would put it on the API, as ANTHROPIC_API_KEY|ANTHROPIC_AUTH_TOKEN, in
# agent-anthropic, and the whole environment it sees, as env prints it, in
# agent-environ.
#
# The session ID claude is given, as --session-id=<ID>, is new at each start,
# so it is set aside: it is not counted or kept among the arguments. The ID
# alone goes in agent-session, and where the flag stood, with how many
# arguments there were with it, in agent-session-at, as `7 8` for the seventh
# of eight. An agent given none leaves neither file.
agent_stub() {
  stand_in "$TMP/bin/$1" <<EOF
#!/usr/bin/env bash
pwd -P > "$TMP/agent-folder"
env > "$TMP/agent-environ"
printf '%s|%s' "\${OCNUS_SPACE-unset}" "\${OCNUS_CARD-unset}" > "$TMP/agent-env"
printf '%s|%s' "\${ANTHROPIC_API_KEY-unset}" "\${ANTHROPIC_AUTH_TOKEN-unset}" > "$TMP/agent-anthropic"
rm -f "$TMP"/agent-arg.* "$TMP/agent-session" "$TMP/agent-session-at"
n=0 i=0
for a in "\$@"; do
  i=\$((i + 1))
  case \$a in
    --session-id=*)
      printf '%s' "\${a#--session-id=}" > "$TMP/agent-session"
      echo "\$i \$#" > "$TMP/agent-session-at"
      continue ;;
  esac
  n=\$((n + 1)); printf '%s' "\$a" > "$TMP/agent-arg.\$n"
done
echo "\$n" > "$TMP/agent-argc"
printf '%s' "\$a" > "$TMP/agent-message"
EOF
}
agent_arg() { cat "$TMP/agent-arg.$1" 2>/dev/null; }

# --- tasks: the agent's Claude Code session ---------------------------------

# The sessions recorded for the card $1 of demo, oldest first, a line each:
# the phase, the harness and the session ID, or - for a row with none.
# Nothing when the store, or its sessions table, is not there.
sessions_of() {
  local db=$HOME/.config/ocnus/ocnus.db
  [ -e "$db" ] || return 0
  sqlite3 -init /dev/null -batch "$db" \
    "select phase || ' ' || harness || ' ' || coalesce(session, '-') from sessions where card = '$1' order by id" 2>/dev/null
}

# --- tasks: finishing -------------------------------------------------------

# Commit a file on the branch of the worktree $1: $2 is the file, $3 the
# commit's message.
commit_in() {
  mkdir -p "$(dirname "$1/$2")"
  echo "$2" > "$1/$2"
  git -C "$1" add "$2"
  git -C "$1" -c user.name=t -c user.email=t@t commit -q -m "${3:-add $2}"
}

worktrees_of() { git -C "$1" worktree list | wc -l | tr -d ' '; }

# Put a thing of the kind $1 at the path $2, in place of what is there, to
# see what a command counts as a card's task folder:
#   folder   a folder
#   link     a link to a folder of the same name in $TMP/elsewhere
#   nowhere  a link to $TMP/nowhere/<the same name>, which is not there
#   file     a plain file
put_at() {
  rm -rf "$2"
  case $1 in
    folder) mkdir -p "$2" ;;
    link) mkdir -p "$TMP/elsewhere/${2##*/}" && ln -s "$TMP/elsewhere/${2##*/}" "$2" ;;
    nowhere) ln -s "$TMP/nowhere/${2##*/}" "$2" ;;
    file) echo x > "$2" ;;
  esac
}

# The space demo with the repos named, and the task for ABC-1 started on them.
finish_demo() {
  task_demo "$@"
  "$E" task start demo ABC-1 >/dev/null || fail "task start exited non-zero"
}

# --- tasks: putting the write-up session away -------------------------------

# What hc says about the terminal $1, labelled as core_terminals labelled it:
# its agent's status $2 (working, done, idle, blocked or error), shell for
# its own shell back in the foreground with no status, as once the agent has
# exited, program for another program that reports none, or
# claude:<card>:<phase> for a claude that reports none, which `task new` or
# `task build` started for that card of demo in that phase, its arguments
# carrying the card's turn hooks (turn_argv, in turns.sh). With $3,
# after-wait or after-send, it is what hc says once `hc wait` or `hc send`
# has been run for the terminal (stub_core). Its pids are ones no machine
# gives, as hc_term's are, so that `task close` finds no process under the
# agent (close_procs), and stops nothing on the machine running the tests.
close_term() {
  local t=$1 state=$2 file=$TMP/hc-get-$1.json status=null fgpid=9904201 labels argv=''
  [ -z "${3:-}" ] || file=$TMP/hc-get-$1.$3.json
  case $state in
    shell) fgpid=9904200 ;;
    program) ;;
    claude:*:*) argv=",\"argv\":$(turn_argv "$(printf '%s' "$state" | cut -d: -f2)" "${state##*:}")" ;;
    *) status="{\"app\":\"claude-code\",\"state\":\"$state\"}" ;;
  esac
  labels=$(jq -c --arg t "$t" 'first(.terminals[]? | select(.address == $t) | .labels) // {}' "$TMP/hc-ls.json")
  printf '{"address":"%s","pid":9904200,"state":"live","argv":["/bin/zsh","-lic","\\"$@\\"; exec \\"$0\\" -li"],"labels":%s,"foreground":{"pid":%s,"name":"2.1.332"%s},"status":%s,"status_ms":null}\n' \
    "$t" "$labels" "$fgpid" "$argv" "$status" > "$file"
}

# Write into the file $1 the screen of a Claude Code session that holds at
# its exit dialog after /exit, since background work still runs there, as
# `hc read` prints it (stub_core): a turn of the transcript, then the dialog
# at the bottom, as Claude Code 2.1.330 draws it, with three choices. With
# two as $2, it has two, as with agent view off, which leaves out Move to
# background and exit.
#   exit_dialog_screen <file> [two]
exit_dialog_screen() {
  local bg='    2. Move to background and exit' stay='    3. Stay'
  [ "${2:-}" != two ] || bg='' stay='    2. Stay'
  {
    printf '%s\n' '⏺ The question is recorded, and the card waits on the human.' ''
    printf '%s\n' '▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔▔' \
      '  Background work is running' '  The following will stop when you exit:' '' \
      '  shell · ocnus tests run npm test' '' '  ❯ 1. Exit and stop tasks'
    [ -z "$bg" ] || printf '%s\n' "$bg"
    printf '%s\n' "$stay" '' '  Enter to confirm · Esc to cancel' ''
  } > "$1"
}

# A real process tree for a terminal of a card's tab, made in the case's
# folder: the terminal's own shell, which runs the agent, a shell whose
# background job is a sleep, as the background shell a Claude Code session
# starts. Their pids go in TERM_PID, AGENT_PID and SHELL_PID. The sleep ends
# by itself after 5 minutes, so that a case that is stopped leaves nothing
# running for long. With $1, the agent runs those lines of sh in place of
# the sleep, with the case's folder as $1, and they write the pid of the
# process that goes in SHELL_PID into $1/shell.pid themselves.
#   agent_tree [<the lines the agent runs>]
agent_tree() {
  local n=0 job='/bin/sleep 300 &
echo $! > "$1/shell.pid"'
  printf '%s\n' 'echo $$ > "$1/agent.pid"' "${1:-$job}" wait > "$TMP/agent.sh"
  printf '%s\n' 'echo $$ > "$1/term.pid"' '/bin/sh "$1/agent.sh" "$1" &' wait > "$TMP/term.sh"
  # Started from a subshell, so that it is no job of the case's shell, which
  # would say so when it is ended.
  (/bin/sh "$TMP/term.sh" "$TMP" </dev/null >/dev/null 2>&1 &)
  while [ ! -s "$TMP/shell.pid" ] && [ "$n" -lt 100 ]; do /bin/sleep 0.05; n=$((n + 1)); done
  TERM_PID=$(cat "$TMP/term.pid" 2>/dev/null) AGENT_PID=$(cat "$TMP/agent.pid" 2>/dev/null)
  SHELL_PID=$(cat "$TMP/shell.pid" 2>/dev/null)
}
TERM_PID='' AGENT_PID='' SHELL_PID=''

# Make what hc says of a terminal, in the file $1 that close_term or hc_term
# wrote, name the process $2 as the terminal's own, and $3 as the one in its
# foreground.
#   term_pids <file> <pid> <foreground pid>
term_pids() {
  jq -c --argjson pid "$2" --argjson fg "$3" '.pid = $pid | .foreground.pid = $fg' "$1" > "$1.new" && mv "$1.new" "$1"
}

# Succeed while the process $1 runs: ps shows it, and not as a zombie.
proc_runs() {
  local st=''
  st=$(ps -o stat= -p "$1" 2>/dev/null | tr -d ' ') || st=''
  case $st in '' | Z*) return 1 ;; *) return 0 ;; esac
}

# Succeed once the process $1 no longer runs, within 5 seconds.
proc_ends() {
  local n=0
  while proc_runs "$1"; do
    [ "$n" -lt 100 ] || return 1
    /bin/sleep 0.05
    n=$((n + 1))
  done
}

# The herdr-app that setup makes, but each call also goes on a line of
# hc-calls.log, as app <arguments>, so that what was asked of herdr-core and
# of the app shows in one order.
app_in_hc_log() {
  mv "$TMP/bin/herdr-app" "$TMP/bin/herdr-app-stub"
  stand_in "$TMP/bin/herdr-app" <<EOF
#!/usr/bin/env bash
echo "app \$*" >> "$TMP/hc-calls.log"
exec "$TMP/bin/herdr-app-stub" "\$@"
EOF
}

# What `task close` asked of the terminal $1, t1 when it is left out, and of
# the app, in order: each hc get, wait, send and kill of that terminal, each
# kill, and each thing the app was asked to do, with a repeated line once.
close_order() {
  local t=${1:-t1}
  grep -E "^(get $t |wait $t|send $t |kill |app do )" "$TMP/hc-calls.log" 2>/dev/null | uniq
}

# The hc run that started `task close` for the card $1, as a JSON list, or
# nothing: the one for its write-up or research session, or, with build as
# $2, the one for its build session, or, with a question's id as $3, the one
# that parks the card for that question (close_name).
close_run() { grep -F "\"$(close_name "$@")\"" "$TMP/hc-runs.jsonl" 2>/dev/null; }

# --- tasks: watching the pull requests --------------------------------------

API_PR=https://github.com/acme/api/pull/7
WEB_PR=https://github.com/acme/web/pull/8

# The space demo with the repos named, the task for ABC-1 started on them,
# and stand-ins for gh and sleep. Each repo's origin is on GitHub (on_github).
watch_demo() {
  local r
  finish_demo "$@"
  for r in "$@"; do on_github "$HOME/Dev/$r"; done
  stub_gh
  stub_sleep
}
# Give the repo $1, made by make_git_repo, the origin
# https://github.com/acme/<its folder's name>.git, which is what GitHub is
# asked about. git turns it into the repo's local origin, $1.origin.git
# (url.<base>.insteadOf), so that it still pushes to and fetches from there.
on_github() {
  local url=https://github.com/acme/${1##*/}.git
  git -C "$1" config "url.$1.origin.git.insteadOf" "$url"
  git -C "$1" remote set-url origin "$url"
}

# --- tasks: ocnus's watch on the merges -------------------------------------

# Every row of ABC-1 in demo, a line each, oldest first.
abc1_rows() { store_q "select step || ' ' || status || ' ' || coalesce(next, '') from handoffs where card = 'ABC-1' order by id"; }

# ABC-1's task on the repos named, its pull requests open, and its agent's
# hand-off ten minutes ago that asks the human to merge them, the card's
# latest. It is put straight into the store, so nothing has woken a watch.
# Its tab is closed, and Linear answers a move of ABC-1 from In Review to
# Done.
merges_demo() {
  MERGES_REPOS="$*"
  watch_demo "$@"
  store_q "update handoffs set at = strftime('%Y-%m-%dT%H:%M:%SZ', 'now', '-1 hour') where card = 'ABC-1';
    insert into handoffs (at, space, card, step, status, question, options)
    values (strftime('%Y-%m-%dT%H:%M:%SZ', 'now', '-10 minutes'), 'demo', 'ABC-1', 'pr', 'needs-human',
      'Merge them.', 'merged | stop here');" >/dev/null
  merges_reset
}
# Forget what a pass recorded, and what it asked of GitHub, Linear and hc, for
# another pass in the same case. A pass that recorded the merge finished the
# task, so the task is put back, as task_back does. Linear answers the move,
# then the chain's question about the cards ABC-1 blocks: none that waits.
merges_reset() {
  store_q "delete from handoffs where card = 'ABC-1' and id > (select max(id) from handoffs
    where card = 'ABC-1' and step = 'pr' and status = 'needs-human');" >/dev/null
  gh_reset
  rm -rf "$TMP/linear" "$TMP/curl-calls.log" "$TMP/curl-stdin.log" "$TMP/hc-calls.log"
  linear_for_moves "$(move_answer ABC-1 'In Review')" "$(moved_answer Done)" "$(blocks_answer ABC-1 Done)"
  task_back
}
# Put ABC-1's task back once a pass has finished it: a worktree of each repo
# merges_demo named, on the task's branch from the default branch, as `task
# start` makes it. It records nothing, so the card still waits on its merge.
task_back() {
  local r
  [ ! -d "$T/abc-1-x" ] || return 0
  for r in $MERGES_REPOS; do
    git -C "$HOME/Dev/$r" worktree add -q --no-track -b feat/abc-1-x "$T/abc-1-x/$r" main ||
      fail "could not put back the task's worktree of $r"
  done
}
# Run ocnus's watch with the arguments given, leaving what it said in
# MERGES_OUT and its exit code in MERGES_CODE. It runs in a terminal of its
# own, none of the task's.
merges() {
  MERGES_CODE=0
  MERGES_OUT=$(HC_TERMINAL_ID=t9 "$E" task merges "$@" 2>&1) || MERGES_CODE=$?
}
# Fail unless ABC-1's merge is recorded, once, as the agent records it: the
# log shows the card as merged, with how long the pull requests waited on the
# human, and Linear was asked to move it to Done. $1 says what the case is,
# and $2 what the wait was for, as the log says it after the time, as " for
# its checks", when it was not the merge question.
#   merge_recorded_once <what the case is> [<what the wait was for>]
merge_recorded_once() {
  local out
  [ "$(abc1_rows | grep -c '^pr done merged$')" = 1 ] ||
    fail "$1: the merge is not recorded once: $(abc1_rows) $MERGES_OUT"
  out=$("$E" task log demo 2>&1)
  grep -Eq '^ABC-1 +merged +for ' <<<"$out" || fail "$1: the log does not show ABC-1 as merged: $out"
  out=$("$E" task log demo ABC-1 2>&1)
  grep -Eq "  pr +answered +waited 10m [0-9]{2}s${2:-}\$" <<<"$out" ||
    fail "$1: the card's log does not show how long the pull requests waited on the human: $out"
  grep -Eq '  pr +done, then merged( |$)' <<<"$out" || fail "$1: the card's log has no merge: $out"
  case $(changes_sent) in
    *'"id":"id-ABC-1"'*'"stateId":"s-done"'*) ;;
    *) fail "$1: did not move the card to Done: $(changes_sent)" ;;
  esac
}
# Fail unless the pass recorded nothing for ABC-1, whose rows were $2 before
# it. $1 says what the case is.
nothing_recorded() {
  [ "$(abc1_rows)" = "$2" ] || fail "$1: recorded something: $(abc1_rows) $MERGES_OUT"
  [ -z "$(changes_sent)" ] || fail "$1: asked Linear to change the card: $(changes_sent)"
}

# The one call that should start ocnus's watch on the merges: detached, with
# no parent, removed once it ends, named, in ocnus's folder, with no labels
# and no --keep, running `ocnus task merges` with the PATH of what woke it.
merges_run_want() {
  jq -cn --arg home "$HOME/.config/ocnus" --arg path "PATH=$PATH" --arg e "$REPO/cli/ocnus" \
    '["--bg", "--no-parent", "--rm", "--name", "ocnus-merges", "--cwd", $home,
      "--", "/usr/bin/env", $path, $e, "task", "merges"]'
}
# Forget every call to hc, and every run it was asked for.
hc_forget() { rm -f "$TMP/hc-calls.log" "$TMP/hc-run.json" "$TMP/hc-runs.jsonl"; }

# --- tasks: ocnus's watch wakes the agent -----------------------------------

# GitHub answers that api's pull request is in the state $1: CONFLICTING, or
# OPEN, CLOSED or MERGED. web's is open.
api_is() {
  if [ "$1" = CONFLICTING ]; then
    gh_answers api "$(pr_answer OPEN "$API_PR" 600 CONFLICTING)"
  else
    gh_answers api "$(pr_answer "$1" "$API_PR" 600)"
  fi
  gh_answers web "$(pr_answer OPEN "$WEB_PR" 600)"
}
# One pass of the watch after merges_reset, with api's pull request in the
# state $1, as api_is takes it.
wake_pass() {
  merges_reset
  api_is "$1"
  merges --once
  [ "$MERGES_CODE" = 0 ] || fail "with api $1, exited $MERGES_CODE: $MERGES_OUT"
}
# The summary of ABC-1's pr step's wait for the checks (abc1_checking).
ABC1_CHECKING='Opened acme/api#7 and acme/web#8, and moved ABC-1 to In Review.'
# ABC-1's pr step waits for the checks of its pull requests, as pr checking
# with the summary ABC1_CHECKING, in place of the question merges_demo
# recorded, ten minutes ago. It is put straight into the store, so nothing
# has woken a watch.
abc1_checking() {
  store_q "update handoffs set status = 'checking', summary = '$ABC1_CHECKING', question = null, options = null
    where card = 'ABC-1' and step = 'pr' and status = 'needs-human';" >/dev/null
}
# Put ABC-1's rows back to its wait for the checks (abc1_checking).
checking_back() {
  store_q "delete from handoffs where card = 'ABC-1' and id > (select max(id) from handoffs
    where card = 'ABC-1' and step = 'pr' and status = 'checking');" >/dev/null
}
# Record a block for ABC-1, given a line each.
abc1_block() { printf '%s\n' "$@" | "$E" task handoff demo ABC-1 >/dev/null || fail "could not record: $*"; }

# --- tasks: a pull request behind its default branch -----------------------

# ABC-1's task on api, waiting on its merge, with git's own name for the
# rebases ocnus makes: its branch has a commit of its own, pushed to origin,
# and another card's commit has landed on main on origin since.
behind_demo() {
  git config --global user.name t
  git config --global user.email t@t
  merges_demo api
  herdr_as stopped
  commit_in "$T/abc-1-x/api" orders.csv
  git -C "$T/abc-1-x/api" push -q -u origin feat/abc-1-x 2>/dev/null || fail "could not push ABC-1's branch"
  main_moves api one
}
# Another card's commit lands on main on the origin of the repo $1, adding
# the file $2.txt.
main_moves() {
  local d=$TMP/elsewhere
  rm -rf "$d"
  git clone -q "$HOME/Dev/$1.origin.git" "$d"
  commit_in "$d" "$2.txt"
  git -C "$d" push -q origin main 2>/dev/null || fail "could not land $2.txt on main"
}
# The commit origin has on the branch $2 of the repo $1, or nothing.
origin_at() { git --git-dir="$HOME/Dev/$1.origin.git" rev-parse -q --verify "refs/heads/$2" 2>/dev/null || true; }
# GitHub's merge of main into the branch $2, on the origin of the repo $1, as
# its Update branch makes it.
elsewhere_merge() {
  local d=$TMP/elsewhere
  rm -rf "$d"
  git clone -q "$HOME/Dev/$1.origin.git" "$d"
  git -C "$d" checkout -q "$2"
  git -C "$d" merge -q --no-ff -m "Merge branch 'main' into $2" origin/main >/dev/null
  git -C "$d" push -q origin "$2" 2>/dev/null || fail "could not push GitHub's merge into $2"
}
