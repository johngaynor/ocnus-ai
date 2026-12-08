# What a card's agents did and used: the transcripts Claude Code keeps, the
# sessions ocnus records, and the usage and the cost `usage record` saves.
# Sourced by test/run.sh.

# A jq filter for a card's JSON, as `task log <space> <card> --json` gives it,
# that leaves out every time of its Trace, and of the hand-offs in it: while
# something is going on, its open stretch counts on to now, and so does the
# wait of a question still waiting. A case that reads the JSON twice
# compares what is left.
# shellcheck disable=SC2034
TRACE_UNTIMED='.trace |= (if . == null then . else
  del(.seconds, .took, .waited, .waited_for)
  | .steps |= map(del(.seconds, .took, .waited, .waited_for)
    | .passes |= map(del(.seconds, .took, .waited, .waited_for, .end)
      | .stretches |= map(del(.seconds))
      | .handoffs |= map(del(.took, .short, .seconds, .waiting)))) end)'

# --- Claude Code's transcripts ----------------------------------------------

# The transcript Claude Code keeps of the session $1, in the throwaway HOME
# or in CLAUDE_CONFIG_DIR: <session ID>.jsonl, in a folder named after the
# folder the session was started in, $2, with a - for each character that is
# not a letter or a digit, so that its name starts with a -, as Claude Code
# names it. It prints the file's path. A real one holds the conversation, a
# line of JSON for each message; this one holds a first message.
write_transcript() {
  local dir
  dir=${CLAUDE_CONFIG_DIR:-$HOME/.claude}/projects/$(printf '%s' "${2:-/tmp/demo}" | LC_ALL=C tr -c 'A-Za-z0-9' '-')
  mkdir -p "$dir"
  printf '{"type":"user","sessionId":"%s","message":{"role":"user","content":"Build the card."}}\n' "$1" > "$dir/$1.jsonl"
  printf '%s\n' "$dir/$1.jsonl"
}

# --- what a card's agents did -----------------------------------------------

# The day the cases that write transcripts work on. A time given to these
# helpers is HH:MM:SS on it, or else a whole time in UTC, as a hand-off's is.
TX_DAY=2026-11-29
# A time as a hand-off has one, in UTC to the second, and the same to the
# millisecond, as Claude Code times a line of a transcript.
tx_second() { case $1 in *T*) printf '%s' "$1" ;; *) printf '%sT%sZ' "$TX_DAY" "$1" ;; esac; }
tx_time() { local s; s=$(tx_second "$1"); printf '%s.250Z' "${s%Z}"; }

# Record the session $3 of the card $1 of demo, in the phase $2, started at
# $4, as `task new` and `task build` record one (cli/lib/sessions.sh): a row
# of the sessions table in the case's hand-off store, which it makes when it
# is not there, as a store made before profiles were recorded has it, with
# no profile column. An empty $3 is an agent started in another harness,
# whose row has no session. With $5, the hash of the profile the agent
# started on, as profile_sum gives it, the table gets the profile column,
# as ocnus gives it one, and the row that hash.
#   session_at <card> <phase> <session ID, or empty> <time> [<profile hash>]
session_at() {
  local harness=claude db=$HOME/.config/ocnus/ocnus.db
  [ -n "$3" ] || harness=codex
  mkdir -p "$HOME/.config/ocnus"
  sqlite3 -init /dev/null -batch "$db" "create table if not exists sessions (
      id integer primary key, at text not null, space text not null,
      card text not null, phase text not null, harness text not null,
      session text);
    insert into sessions (at, space, card, phase, harness, session)
      values ('$(tx_second "$4")', 'demo', '$1', '$2', '$harness', nullif('$3', ''));" >/dev/null ||
    fail "could not record the session $3 of $1"
  [ -n "${5:-}" ] || return 0
  [ "$(sqlite3 -init /dev/null -batch "$db" "select count(*) from pragma_table_info('sessions') where name = 'profile'")" = 1 ] ||
    sqlite3 -init /dev/null -batch "$db" 'alter table sessions add column profile text;' >/dev/null ||
    fail "could not give the sessions table its profile column"
  sqlite3 -init /dev/null -batch "$db" "update sessions set profile = '$5' where id = (select max(id) from sessions);" >/dev/null ||
    fail "could not record the profile of the session $3 of $1"
}

# Write the phase profile $1 into Claude Code's agents folder in the
# throwaway HOME, as `ocnus update` leaves it, holding the text $2, in place
# of a link ocnus made there.
#   profile_is <profile> <text>
profile_is() {
  mkdir -p "$HOME/.claude/agents"
  rm -f "$HOME/.claude/agents/$1.md"
  printf '%s\n' "$2" > "$HOME/.claude/agents/$1.md"
}

# The hash ocnus records of the phase profile $1 as it is now, in Claude
# Code's agents folder in the throwaway HOME (profile_hash, in
# cli/lib/sessions.sh): its SHA-256, from the real shasum.
profile_sum() { /usr/bin/shasum -a 256 < "$HOME/.claude/agents/$1.md" | cut -d' ' -f1; }

# The profiles of the sessions recorded for the card $1 of demo, oldest
# first, a line each: the phase and the hash, or - for a row with none.
# Nothing when the store, or its sessions table, is not there.
profiles_of() {
  local db=$HOME/.config/ocnus/ocnus.db
  [ -e "$db" ] || return 0
  sqlite3 -init /dev/null -batch "$db" \
    "select phase || ' ' || coalesce(profile, '-') from sessions where card = '$1' order by id" 2>/dev/null
}

# Start the transcript Claude Code keeps of the session $1, which runs in the
# folder $2: <session ID>.jsonl, in a folder named after $2 as
# write_transcript names it, in the throwaway HOME or CLAUDE_CONFIG_DIR. Its
# first line is ocnus's first message to the agent, at $3, or the message $4.
#   tx_new <session> <folder> <time> [<first message>]
tx_new() {
  local dir
  dir=${CLAUDE_CONFIG_DIR:-$HOME/.claude}/projects/$(printf '%s' "$2" | LC_ALL=C tr -c 'A-Za-z0-9' '-')
  mkdir -p "$dir" "$TMP/tx"
  : > "$dir/$1.jsonl"
  printf '%s\n' "$dir/$1.jsonl" > "$TMP/tx/$1.file"
  printf '%s\n' "$2" > "$TMP/tx/$1.cwd"
  tx_say "$1" "$3" "${4:-Build Linear card ABC-122, which is approved and has its task started.}"
}
# The file of the transcript tx_new started.
tx_file() { cat "$TMP/tx/$1.file"; }

# Add a line to the transcript of the session $1, at $2: the JSON object $3,
# with what Claude Code puts on every line of the main conversation.
#   tx_line <session> <time> <JSON object>
tx_line() {
  jq -cn --arg s "$1" --arg at "$(tx_time "$2")" --arg cwd "$(cat "$TMP/tx/$1.cwd")" --argjson line "$3" '
    {parentUuid: null, isSidechain: false, userType: "external", cwd: $cwd, sessionId: $s,
     version: "2.1.337", gitBranch: "feat/abc-122-export-orders-as-csv"}
    + $line + {uuid: ($s + "-" + $at), timestamp: $at}' >> "$(tx_file "$1")" ||
    fail "could not add a line to the transcript of $1"
}

# A prompt in the session $1 at $2, $3: what the human typed in the agent's
# tab, or with $4 a prompt of another origin, as task-notification.
#   tx_say <session> <time> <text> [<origin>]
tx_say() {
  tx_line "$1" "$2" "$(jq -cn --arg t "$3" --arg o "${4:-human}" '
    {type: "user", message: {role: "user", content: $t}, origin: {kind: $o},
     promptSource: (if $o == "human" then "typed" else "system" end)}')"
}

# What the agent wrote at $2: its reply $3, or with $4 thinking, its thinking.
#   tx_reply <session> <time> <text> [thinking]
tx_reply() {
  tx_line "$1" "$2" "$(jq -cn --arg t "$3" --arg kind "${4:-text}" '
    {type: "assistant", message: {id: "msg_reply", type: "message", role: "assistant", model: "claude-opus-5-5",
      content: [if $kind == "thinking" then {type: "thinking", thinking: $t, signature: "sig"} else {type: "text", text: $t} end],
      stop_reason: null, usage: {input_tokens: 1, output_tokens: 1}}}')"
}

# A call the agent made at $3 to the tool $4, with the input $5, a JSON
# object, under the id toolu_$2.
#   tx_call <session> <id> <time> <tool> <input>
tx_call() {
  tx_line "$1" "$3" "$(jq -cn --arg id "toolu_$2" --arg tool "$4" --argjson input "$5" '
    {type: "assistant", requestId: ("req_" + $id),
     message: {id: ("msg_" + $id), type: "message", role: "assistant", model: "claude-opus-5-5",
       content: [{type: "tool_use", id: $id, name: $tool, input: $input}],
       stop_reason: null, usage: {input_tokens: 1, output_tokens: 1}}}')"
}

# A Bash call at $3 that runs the command $4, described as $5 when it is
# given, in the background with $6 background.
#   tx_bash <session> <id> <time> <command> [<description> [background]]
tx_bash() {
  tx_call "$1" "$2" "$3" Bash "$(jq -cn --arg c "$4" --arg d "${5:-}" --arg bg "${6:-}" '
    {command: $c} + (if $d == "" then {} else {description: $d} end)
    + (if $bg == "background" then {run_in_background: true} else {} end)')"
}

# The result of the call toolu_$2, at $3, for a command that exited zero and
# printed $4, as Claude Code records it.
#   tx_out <session> <id> <time> <output>
tx_out() {
  tx_line "$1" "$3" "$(jq -cn --arg id "toolu_$2" --arg out "$4" '
    {type: "user", message: {role: "user", content: [{tool_use_id: $id, type: "tool_result", content: $out, is_error: false}]},
     toolUseResult: {stdout: $out, stderr: "", interrupted: false, isImage: false, noOutputExpected: false},
     sourceToolAssistantUUID: ("u-" + $id)}')"
}

# The same for a command that printed $4 and exited $5, or 1: Claude Code
# records it as an error, with the exit code first.
#   tx_fail <session> <id> <time> <output> [<exit code>]
tx_fail() {
  tx_line "$1" "$3" "$(jq -cn --arg id "toolu_$2" --arg out "Exit code ${5:-1}"$'\n'"$4" '
    {type: "user", message: {role: "user", content: [{type: "tool_result", content: $out, is_error: true, tool_use_id: $id}]},
     toolUseResult: ("Error: " + $out), sourceToolAssistantUUID: ("u-" + $id)}')"
}

# The result, at $3, of the call toolu_$2 run in the background: Claude Code
# says where it writes what the command prints, the file $4, and goes on.
#   tx_bg <session> <id> <time> <output file>
tx_bg() {
  tx_line "$1" "$3" "$(jq -cn --arg id "toolu_$2" --arg task "b$2" --arg file "$4" '
    {type: "user", message: {role: "user", content: [{tool_use_id: $id, type: "tool_result",
       content: ("Command running in background with ID: " + $task + ". Output is being written to: " + $file
         + ". You will be notified when it completes."), is_error: false}]},
     toolUseResult: {stdout: "", stderr: "", interrupted: false, isImage: false, noOutputExpected: false,
       backgroundTaskId: $task, backgroundOutputPath: $file},
     sourceToolAssistantUUID: ("u-" + $id)}')"
}

# Claude Code's notice, at $3, that the command run in the background as the
# call toolu_$2 has ended.
#   tx_ended <session> <id> <time>
tx_ended() {
  tx_say "$1" "$3" "<task-notification>
<task-id>b$2</task-id>
<tool-use-id>toolu_$2</tool-use-id>
<output-file>/tmp/b$2.output</output-file>
<status>completed</status>
<summary>Background command \"Run the tests\" completed (exit code 0)</summary>
</task-notification>" task-notification
}

# An Edit at $3 of the file $4 that puts $6 in place of $5, and its result:
# it worked, or with $7 failed, Claude Code refused it. Both hold the text,
# as Claude Code's do.
#   tx_edit <session> <id> <time> <file> <old text> <new text> [failed]
tx_edit() {
  tx_call "$1" "$2" "$3" Edit "$(jq -cn --arg f "$4" --arg o "$5" --arg n "$6" \
    '{file_path: $f, old_string: $o, new_string: $n, replace_all: false}')"
  if [ "${7:-}" = failed ]; then
    tx_refused "$1" "$2" "$3"
    return
  fi
  tx_line "$1" "$3" "$(jq -cn --arg id "toolu_$2" --arg f "$4" --arg o "$5" --arg n "$6" '
    {type: "user", message: {role: "user", content: [{tool_use_id: $id, type: "tool_result",
       content: ("The file " + $f + " has been updated successfully.")}]},
     toolUseResult: {filePath: $f, oldString: $o, newString: $n, originalFile: ($o + "\n"),
       structuredPatch: [{oldStart: 1, oldLines: 1, newStart: 1, newLines: 1, lines: [("-" + $o), ("+" + $n)]}],
       userModified: false, replaceAll: false},
     sourceToolAssistantUUID: ("u-" + $id)}')"
}

# A Write at $3 of the file $4 whose content is $5, and its result: it
# worked, or with $6 failed, Claude Code refused it.
#   tx_write <session> <id> <time> <file> <content> [failed]
tx_write() {
  tx_call "$1" "$2" "$3" Write "$(jq -cn --arg f "$4" --arg c "$5" '{file_path: $f, content: $c}')"
  if [ "${6:-}" = failed ]; then
    tx_refused "$1" "$2" "$3"
    return
  fi
  tx_line "$1" "$3" "$(jq -cn --arg id "toolu_$2" --arg f "$4" --arg c "$5" '
    {type: "user", message: {role: "user", content: [{tool_use_id: $id, type: "tool_result",
       content: ("File created successfully at: " + $f)}]},
     toolUseResult: {type: "create", filePath: $f, content: $c, structuredPatch: [], originalFile: null, userModified: false},
     sourceToolAssistantUUID: ("u-" + $id)}')"
}

# Claude Code's refusal, at $3, of the call toolu_$2 to edit a file.
tx_refused() {
  tx_line "$1" "$3" "$(jq -cn --arg id "toolu_$2" '
    {type: "user", message: {role: "user", content: [{type: "tool_result", is_error: true, tool_use_id: $id,
       content: "<tool_use_error>File has not been read yet. Read it first before writing to it.</tool_use_error>"}]},
     toolUseResult: "Error: File has not been read yet. Read it first before writing to it.",
     sourceToolAssistantUUID: ("u-" + $id)}')"
}

# A Read at $3 of the file $4, which holds $5, and its result.
#   tx_read <session> <id> <time> <file> <content>
tx_read() {
  tx_call "$1" "$2" "$3" Read "$(jq -cn --arg f "$4" '{file_path: $f}')"
  tx_line "$1" "$3" "$(jq -cn --arg id "toolu_$2" --arg f "$4" --arg c "$5" '
    {type: "user", message: {role: "user", content: [{tool_use_id: $id, type: "tool_result", content: ("1\t" + $c)}]},
     toolUseResult: {type: "text", file: {filePath: $f, content: $c, numLines: 1, startLine: 1, totalLines: 1}},
     sourceToolAssistantUUID: ("u-" + $id)}')"
}

# --- what a card's agents used ----------------------------------------------

# A status line JSON, on one line, as Claude Code hands one to a statusLine
# command on the subscription: the five-hour limit $1% used and resetting at
# $2, and the weekly one $3% used and resetting at $4, in seconds since 1970,
# among the rest of what it hands over.
status_json() {
  jq -cn --argjson f "$1" --argjson fr "$2" --argjson w "$3" --argjson wr "$4" '{
    session_id: "0b1c2d3e", transcript_path: "/tmp/t.jsonl", cwd: "/tmp",
    model: {id: "claude-opus-5-5", display_name: "Opus"},
    workspace: {current_dir: "/tmp", project_dir: "/tmp"}, version: "2.1.337",
    cost: {total_cost_usd: 0.42, total_duration_ms: 1000},
    rate_limits: {five_hour: {used_percentage: $f, resets_at: $fr},
                  seven_day: {used_percentage: $w, resets_at: $wr}}}'
}
# The usage reading `usage record` saves, in the case's ocnus folder.
usage_file() { printf '%s' "$HOME/.config/ocnus/usage.json"; }

# The cost file `usage record` adds to, in the case's ocnus folder.
cost_file() { printf '%s' "$HOME/.config/ocnus/cost.db"; }
# One statement against it, and its answer.
cost_q() { sqlite3 -init /dev/null -batch "$(cost_file)" "$1" 2>&1; }

# The transcript Claude Code keeps of the session $1, in the case's folder,
# and that of the subagent $2 the session started.
transcript() { printf '%s' "$TMP/claude/$1.jsonl"; }
subagent() { printf '%s' "$TMP/claude/$1/subagents/agent-$2.jsonl"; }

# One line of a model turn, added to the transcript file $1 as Claude Code
# writes it: the message $2, written at $3, a time in UTC as a hand-off's is,
# with what the turn used: $4 input tokens, $5 output tokens, $6 read from the
# cache and $7 written to it. Claude Code writes a line for each part of a
# message, all with the same usage, so a message of three parts is this three
# times over.
#   turn_line <file> <message ID> <time> <input> <output> <cache read> <cache write>
turn_line() {
  mkdir -p "${1%/*}"
  jq -cn --arg id "$2" --arg at "${3%Z}.250Z" --argjson i "$4" --argjson o "$5" --argjson r "$6" --argjson w "$7" '{
    parentUuid: null, isSidechain: false, type: "assistant", timestamp: $at, sessionId: "0b1c2d3e",
    message: {id: $id, type: "message", role: "assistant", model: "claude-opus-5-5",
      content: [{type: "text", text: "Done."}], stop_reason: "end_turn",
      usage: {input_tokens: $i, output_tokens: $o, cache_read_input_tokens: $r,
        cache_creation_input_tokens: $w, service_tier: "standard"}}}' >> "$1"
}

# A status line JSON, on one line, as Claude Code hands one to a statusLine
# command: the session $1, whose transcript is the file $2 and which has cost
# $3 dollars so far at API prices. It has no usage limits in it.
session_json() {
  jq -cn --arg s "$1" --arg t "$2" --argjson c "$3" '{
    session_id: $s, transcript_path: $t, cwd: "/tmp",
    model: {id: "claude-opus-5-5", display_name: "Opus"},
    workspace: {current_dir: "/tmp", project_dir: "/tmp"}, version: "2.1.337",
    cost: {total_cost_usd: $c, total_duration_ms: 1000}}'
}

# One reading of an agent's session, as its status line runs it: the agent of
# the card $1 of demo, in the phase $2, on the account $3, whose session $4
# has cost $5 dollars so far. Its transcript is transcript's file for the
# session. It must exit zero and print nothing.
#   reading <card> <phase> <account> <session> <cost so far>
reading() {
  local out
  out=$(session_json "$4" "$(transcript "$4")" "$5" | "$E" usage record demo "$1" "$2" "$3" 2>&1) ||
    fail "usage record exited non-zero for the session $4: $out"
  [ -z "$out" ] || fail "usage record printed something for the session $4, which would show in the agent's status line: $out"
}
# Date the first reading of the session $1 at $2, a time in UTC as a
# hand-off's is. A case puts its hand-offs in at set times in the past, and a
# row's figures are recorded only when a session of its agent was first read
# in the row's run and no later than the row, so the case says when that was.
first_read() { cost_q "update sessions set first_at = '$2' where id = '$1';" >/dev/null; }
