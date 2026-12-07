# A Claude Code session that ocnus is run from, Claude Code's own file, and
# the claude that ocnus runs. Sourced by test/run.sh.

# --- run from inside a Claude Code session ----------------------------------

# The variables a Claude Code session gives the commands run in it, such as
# ocnus when an agent runs it, with ANTHROPIC_BASE_URL, which is not
# Claude Code's own, and a CLAUDE_CONFIG_DIR in the case's folder. Run it
# before the case's install, which links the skills into CLAUDE_CONFIG_DIR.
in_claude_session() {
  export CLAUDECODE=1 CLAUDE_CODE_CHILD_SESSION=1 CLAUDE_CODE_SESSION_ID=0b7e6c1e-session
  export CLAUDE_PID=4242 CLAUDE_EFFORT=xhigh
  export ANTHROPIC_BASE_URL=https://gateway.example/anthropic CLAUDE_CONFIG_DIR=$TMP/claude-config
}

# The stand-ins for hc and herdr-app log the environment each call sees, in
# $TMP/hc-env.log and $TMP/herdr-env.log: a line `@@ <its first two
# arguments>`, then its variables, as env prints them. Each is named here by
# its log, hc or herdr. These are the calls the stand-in $1 logged.
env_calls() { sed -n 's/^@@ //p' "$TMP/$1-env.log" 2>/dev/null; }
# The variables whose names start with CLAUDE that the stand-in $1 saw, as
# NAME=value, once each.
claude_seen() { grep -h '^CLAUDE[A-Za-z0-9_]*=' "$TMP/$1-env.log" 2>/dev/null | sort -u; }
# Start the logs of both stand-ins afresh.
env_logs_afresh() { rm -f "$TMP/hc-env.log" "$TMP/herdr-env.log"; }

# Fail unless every call the stand-in $1 logged saw none of a Claude Code
# session's variables, but saw CLAUDE_CONFIG_DIR, PATH, HOME and
# ANTHROPIC_BASE_URL with the values the case has. $2 says which run it was.
saw_no_session() {
  local who=$1 calls name want n leaked
  calls=$(env_calls "$who" | grep -c .) || true
  [ "$calls" -gt 0 ] || { fail "nothing called the $who stand-in ($2)"; return; }
  leaked=$(claude_seen "$who" | grep -v '^CLAUDE_CONFIG_DIR=') || true
  [ -z "$leaked" ] || fail "the $who stand-in saw the session's variables ($2): $(printf '%s' "$leaked" | tr '\n' ' ')"
  for name in CLAUDE_CONFIG_DIR PATH HOME ANTHROPIC_BASE_URL; do
    want="$name=${!name}"
    n=$(grep -cxF "$want" "$TMP/$who-env.log") || true
    [ "$n" = "$calls" ] || fail "the $who stand-in saw $want in $n of its $calls calls ($2)"
  done
}

# --- Claude Code's own file -------------------------------------------------

# Claude Code's own file in the throwaway HOME, holding the given JSON ({} when
# none is given), with the permissions Claude Code gives it.
claude_state() {
  local json=${1:-}
  [ -n "$json" ] || json='{}'
  printf '%s\n' "$json" > "$HOME/.claude.json"
  chmod 600 "$HOME/.claude.json"
}

# Whether Claude Code would start in a folder without asking. $2 is the state
# file, when it is not the one in HOME.
is_trusted() {
  jq -e --arg d "$1" '.projects[$d].hasTrustDialogAccepted == true' "${2:-$HOME/.claude.json}" >/dev/null 2>&1
}

# Fail if a run left a temp file or a lock beside the state file. $1 is the
# folder the state file is in, when it is not HOME.
no_trust_litter() {
  local f
  for f in "${1:-$HOME}"/.claude.json.*; do
    [ -e "$f" ] || [ -L "$f" ] || continue
    fail "left behind: $f"
  done
}

# --- the claude ocnus runs --------------------------------------------------

# A version 4 UUID in lower case, as `claude --session-id` takes one: the
# form of the session ID ocnus gives each claude it starts.
UUID4='^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$'

# A stand-in for `claude`, for tests of `task brief`, which runs it with -p
# on a copy of an agent's session. Run with -p, it keeps what it was given,
# each run's in place of the last's: its arguments, as a JSON list, in
# brief-argv.json, its stdin, the prompt, in brief-prompt, its environment,
# as env prints it, in brief-environ, and the folder it ran in, in
# brief-folder. It adds a line to brief-runs for each run. Then it answers as
# --output-format=json does, with one line of JSON whose result is what
# $TMP/brief-answer holds, and whose is_error is false, or true while
# $TMP/brief-is-error exists. While $TMP/brief-exit holds a number, it
# prints what $TMP/brief-stderr holds on stderr instead, and exits with it.
# Run with -p and --agent ocnus-defects, as `task replay` runs the review
# step's defect pass, it keeps what each run was given in a folder of its
# own, $TMP/defects/<N> for the Nth run: argv.json, prompt, environ and
# folder, as above, and head, the commit checked out in the folder it ran
# in. It answers in the same JSON, with what $TMP/defects-answer holds, or,
# while $TMP/defects-exit holds a number, prints what $TMP/defects-stderr
# holds on stderr and exits with it.
# Run without -p, as `task build` starts an agent, it adds its arguments to
# claude-calls.log, a call a line, as `stub claude` does, and as a JSON list
# to agent-calls.jsonl, and exits zero.
stub_brief_claude() {
  { printf '#!/usr/bin/env bash\nT=%q\n' "$TMP"; cat <<'EOF'; } > "$TMP/bin/claude"
print=0 agent='' prev=''
for a in "$@"; do
  case $a in
    -p | --print) print=1 ;;
    --agent=*) agent=${a#--agent=} ;;
  esac
  [ "$prev" != --agent ] || agent=$a
  prev=$a
done
if [ "$print" = 0 ]; then
  echo "$*" >> "$T/claude-calls.log"
  printf '%s\0' "$@" | jq -Rsc 'split("\u0000") | .[:-1]' >> "$T/agent-calls.jsonl"
  exit 0
fi
if [ "$agent" = ocnus-defects ]; then
  n=$(( $(cat "$T/defects-count" 2>/dev/null || echo 0) + 1 ))
  echo "$n" > "$T/defects-count"
  d=$T/defects/$n
  mkdir -p "$d"
  printf '%s\0' "$@" | jq -Rsc 'split("\u0000") | .[:-1]' > "$d/argv.json"
  cat > "$d/prompt"
  env > "$d/environ"
  pwd -P > "$d/folder"
  git rev-parse HEAD > "$d/head" 2>/dev/null || true
  if [ -f "$T/defects-exit" ]; then
    cat "$T/defects-stderr" >&2 2>/dev/null
    exit "$(cat "$T/defects-exit")"
  fi
  jq -cn --rawfile result "$T/defects-answer" \
    '{type: "result", subtype: "success", is_error: false, result: ($result | rtrimstr("\n")), num_turns: 1}'
  exit 0
fi
printf '%s\0' "$@" | jq -Rsc 'split("\u0000") | .[:-1]' > "$T/brief-argv.json"
cat > "$T/brief-prompt"
env > "$T/brief-environ"
pwd -P > "$T/brief-folder"
echo run >> "$T/brief-runs"
if [ -f "$T/brief-exit" ]; then
  cat "$T/brief-stderr" >&2 2>/dev/null
  exit "$(cat "$T/brief-exit")"
fi
error=false
[ ! -e "$T/brief-is-error" ] || error=true
jq -cn --rawfile result "$T/brief-answer" --argjson error "$error" \
  '{type: "result", subtype: (if $error then "error_during_execution" else "success" end), is_error: $error,
    result: ($result | rtrimstr("\n")), session_id: "5d0c4a8e-0000-4000-8000-00000000f0c4", num_turns: 1}'
EOF
  chmod +x "$TMP/bin/claude"
}
# How many times the stand-in claude ran the defect pass.
defects_runs() { cat "$TMP/defects-count" 2>/dev/null || echo 0; }
# How many times the stand-in claude was run with -p: the briefs it made.
brief_runs() {
  if [ -f "$TMP/brief-runs" ]; then grep -c '' "$TMP/brief-runs" || true; else echo 0; fi
}
