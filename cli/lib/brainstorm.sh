# The Brainstorm chat: a Claude chat of a space's own, outside the card flow,
# where the human thinks out loud and has ideas made into Linear cards.
# Sourced by cli/ocnus.
#
# `ocnus brainstorm <space>` finds the space's chat in herdr-core, or starts
# it there when none is running, and says which terminal it is. The
# brainstorm mod runs it with --json, on a layout with a block for the chat,
# and has that block show the terminal (herdr/mods/brainstorm). So the chat
# starts the first time the space is shown, and again once it has ended.
#
# The chat runs in a tab of the space, named Brainstorm, since Herdr's agent
# block shows only a terminal the Herdr app shows. Its terminal has Herdr's
# own labels, herdr.space and herdr.tab, which make the app show a terminal it
# did not start as a tab of that space, as an agent started with the app
# closed is shown (open_agent_tab, in task.sh), and ocnus.tab=Brainstorm,
# which has the names mod name the tab. The space is the open Herdr space
# whose folder is the space's, or else the one space_herdr_id picks, and the
# tab is new.
#
# The chat is no task and no agent. Of ocnus's labels it has
# ocnus.brainstorm=<space> and ocnus.tab, and not ocnus.space or ocnus.card,
# which an agent's has. Everything that lists or counts agents asks
# herdr-core for ocnus.space (agents.sh, host.sh, finish.sh), or finds a
# card's tab among the space's by the card's ID, which Brainstorm never is,
# so none of it sees the chat. It has no card, records no hand-off and no
# start, and wakes neither the recorder nor ocnus's watch on the merges.
#
# It is the harness alone, in the space's folder, with no profile and no
# first message: claude on the human's own model, effort, tools and MCP
# servers, less the tools that change files, and on the account billing names,
# as the agents are (account_args, in task.sh). What it is told is
# prompts/brainstorm.md, added to its system prompt.
#
# It runs in the human's login shell, which takes its place (exec), so the
# terminal ends when the chat does. It has no --keep either, so a restart
# brings no bare shell back under the chat's label: a live terminal with the
# label is always the chat. Herdr turns core keep on for a terminal it takes
# into a tab, so each time the chat is found, keep is turned off again, and a
# chat that runs in no tab, as one started before the chat had a tab, is
# moved into one, keeping its conversation (brainstorm_settle). A chat that
# has ended is gone with its conversation, and the one started in its place
# is new.

# What the chat is told. {space}, {repos} and {teams} are filled in.
BRAINSTORM_PROMPT=$REPO/prompts/brainstorm.md
# The label of the chat's terminal, with the space's name as its value.
BRAINSTORM_LABEL=ocnus.brainstorm
# The name of the chat's tab, which its ocnus.tab label gives it.
BRAINSTORM_TAB=Brainstorm
# The tools of claude's own that change files, which the chat has not got.
BRAINSTORM_NO_TOOLS=Edit,Write,NotebookEdit
BRAINSTORM_USAGE='usage: ocnus brainstorm <space> [--json]'

# The name of the space's chat in herdr-core: brainstorm-<space>. hc lets one
# live terminal hold a name, so two runs at once start one chat between them,
# and `hc attach brainstorm-<space>` shows it. hc takes 32 characters at
# most, so the name of a long space is cut, and ends with a checksum of the
# whole name, which keeps two such spaces apart.
#   brainstorm_name <space>
brainstorm_name() {
  local name="brainstorm-$1" sum
  if [ "${#name}" -le 32 ]; then
    printf '%s\n' "$name"
    return
  fi
  sum=$(printf '%s' "$1" | cksum | cut -d ' ' -f 1)
  printf 'brainstorm-%s-%s\n' "${1:0:$((20 - ${#sum}))}" "$sum"
}

# Print the address of the space's chat, a live terminal herdr-core labels as
# its chat, or nothing when there is none. Fails when herdr-core cannot be
# asked, or its answer cannot be read.
#   brainstorm_find <space>
brainstorm_find() {
  local out
  out=$(hc_cmd ls --json --label "$BRAINSTORM_LABEL=$1" 2>/dev/null) || return 1
  printf '%s' "$out" |
    jq -r 'first(.terminals[]? | select((.state // "live") == "live") | .address | strings) // empty' 2>/dev/null
}

# Print the id of the Herdr space the chat's tab goes in, for its herdr.space
# label. While the app is open, it is the open space on this computer whose
# folder is the space's, as agents_read finds the space's tabs. Otherwise, or
# with no such space open, it is the one an agent started with the app closed
# goes in (space_herdr_id, in task.sh): where the space's terminals are, or a
# new one.
#   brainstorm_herdr_space <space> <its folder>
brainstorm_herdr_space() {
  local name=$1 dir=$2 id=''
  if herdr_running; then
    id=$(herdr_app ls 2>/dev/null | jq -r --arg dir "$dir" '
      first(.spaces[]? | select(.folder == $dir and (.machine // null) == null) | .id | strings) // empty' 2>/dev/null) ||
      id=''
  fi
  if [ -n "$id" ]; then
    printf '%s\n' "$id"
    return 0
  fi
  space_herdr_id "$name" "$dir"
}

# Put a chat that was found in a tab of the space, and keep it from coming
# back as a bare shell after a restart. A chat with no herdr.space label, as
# one started before the chat had a tab, gets the labels of a new Brainstorm
# tab, which the app then shows it in, with its conversation. A chat whose
# keep is on, as Herdr turns it on when it takes the terminal into a tab, has
# it turned off. When hc cannot say what the chat's labels are, or will not
# change them, nothing else is changed, and the chat is still the chat.
#   brainstorm_settle <space> <its folder> <terminal>
brainstorm_settle() {
  local name=$1 dir=$2 chat=$3 got space tab
  got=$(hc_cmd get "$chat" --json 2>/dev/null) || return 0
  # Two words: whether it has a herdr.space label, and whether keep is on.
  got=$(printf '%s' "$got" |
    jq -r '"\((.labels | objects | .["herdr.space"] | strings | length > 0) // false) \(.keep == true)"' 2>/dev/null) ||
    return 0
  case $got in 'true '* | 'false '*) ;; *) return 0 ;; esac
  if [ "${got% *}" = false ]; then
    space=$(brainstorm_herdr_space "$name" "$dir" 2>/dev/null) && tab=$(new_herdr_id tb 2>/dev/null) &&
      hc_cmd label "$chat" "herdr.space=$space" "herdr.tab=$tab" "ocnus.tab=$BRAINSTORM_TAB" >/dev/null 2>&1 ||
      return 0
  fi
  [ "${got#* }" != true ] || hc_cmd keep "$chat" --off >/dev/null 2>&1 || true
}

# What the chat is told: prompts/brainstorm.md, with the space's name, its
# repos, each with its path, and its teams filled in. A repo the repos file
# names that is not on this machine is named as such.
#   brainstorm_prompt <space> <its folder>
brainstorm_prompt() {
  local name=$1 dir=$2 repo repos='' teams
  while IFS= read -r repo; do
    repos+="- ${repo##*/}: $repo"
    is_repo "$repo" || repos+=' (not on this machine)'
    repos+=$'\n'
  done < <(space_repos "$dir")
  [ -n "$repos" ] || repos="none yet. Add one with: ocnus space add $name <path>"
  teams=$(space_teams "$dir") || exit 1
  if [ -n "$teams" ]; then
    teams=${teams//$'\n'/, }
  else
    teams="none yet, so no card can be made in this space until one is set, with: ocnus space team $name <team key>"
  fi
  # One pass, so that nothing filled in is read for a mark again.
  jq -Rrs --arg space "$name" --arg repos "${repos%$'\n'}" --arg teams "$teams" '
    {space: $space, repos: $repos, teams: $teams} as $fill
    | gsub("\\{(?<k>space|repos|teams)\\}"; $fill[.k])' "$BRAINSTORM_PROMPT" ||
    die "could not read what the Brainstorm chat is told, in $BRAINSTORM_PROMPT"
}

# The flags the chat's harness starts with, in BRAINSTORM_ARGS, and env's
# words before it, in AGENT_ENV: claude is told what the chat is, may read
# each of the space's repos that is on this machine, has none of its tools
# that change files, and runs on the account billing names. Its statusLine
# saves the usage limits as an agent's does, and records no cost, since it
# has no card. Each flag holds its value after an =, as profile_args has
# them, since --add-dir and --disallowedTools take several values. Another
# harness gets no flags and no words, and the settings file is not read.
#   brainstorm_args <space> <its folder>
BRAINSTORM_ARGS=()
brainstorm_args() {
  local name=$1 dir=$2 repo prompt
  BRAINSTORM_ARGS=() AGENT_ENV=()
  [ "${HARNESS##*/}" = claude ] || return 0
  settings_check
  [ -f "$BRAINSTORM_PROMPT" ] || die "what the Brainstorm chat is told is missing from $BRAINSTORM_PROMPT"
  prompt=$(brainstorm_prompt "$name" "$dir") || exit 1
  BRAINSTORM_ARGS=("--append-system-prompt=$prompt")
  while IFS= read -r repo; do
    if is_repo "$repo"; then BRAINSTORM_ARGS+=("--add-dir=$repo"); fi
  done < <(space_repos "$dir")
  BRAINSTORM_ARGS+=("--disallowedTools=$BRAINSTORM_NO_TOOLS")
  account_args "$(usage_status_line)"
  BRAINSTORM_ARGS+=("--settings=$ACCOUNT_SETTINGS")
}

# Say which terminal the space's chat is, and whether it was started now: as
# one line of JSON with --json, for the brainstorm mod, as
#   {"space":"demo","terminal":"t9","started":true}
#   brainstorm_say <space> <terminal> <true|false> <1 for --json>
brainstorm_say() {
  local name=$1 chat=$2 started=$3 json=$4
  if [ "$json" = 1 ]; then
    printf '{"space":"%s","terminal":"%s","started":%s}\n' "$(json_str "$name")" "$(json_str "$chat")" "$started"
  elif [ "$started" = true ]; then
    say "Started the Brainstorm chat of '$name' in the space's $BRAINSTORM_TAB tab, in terminal $chat. The vibe layout shows it; to see it here: hc attach $chat"
  else
    say "The Brainstorm chat of '$name' is running in the space's $BRAINSTORM_TAB tab, in terminal $chat. The vibe layout shows it; to see it here: hc attach $chat"
  fi
}

# Find the space's chat, or start it when none is running, and say which
# terminal it is. Run again while the chat runs, it starts nothing. With
# --json it prints only that line on stdout, so that a program never reads
# words as JSON, and says nothing on the way. When it cannot start one it
# says why in one line, on stderr, and exits non-zero.
#   ocnus brainstorm <space> [--json]
cmd_brainstorm() {
  local name=${1:-} json=0 dir chat out why shell space tab
  local -a run=()
  [ "$#" -ge 1 ] && [ "$#" -le 2 ] || die "$BRAINSTORM_USAGE"
  case ${2:-} in
    --json) json=1 ;;
    '') ;;
    *) die "unknown option for brainstorm: $2. $BRAINSTORM_USAGE" ;;
  esac
  dir=$(space_dir "$name")
  command -v jq >/dev/null 2>&1 ||
    die "jq is not installed, and ocnus reads herdr-core's list of terminals with it to find the Brainstorm chat. Install it, then run this again."
  # The chat runs in a herdr-core terminal, with the Herdr app open or not.
  # With --json, nothing but why it stopped goes on stderr.
  if [ "$json" = 1 ]; then core_ready >/dev/null; else core_ready; fi
  chat=$(brainstorm_find "$name") ||
    die "could not ask herdr-core for the Brainstorm chat of '$name'. Check it with: hc server status, then run this again."
  if [ -n "$chat" ]; then
    brainstorm_settle "$name" "$dir" "$chat"
    brainstorm_say "$name" "$chat" false "$json"
    return
  fi
  command -v "$HARNESS" >/dev/null 2>&1 ||
    die "'$HARNESS' is not on your PATH, so there is no harness to start the Brainstorm chat in. Install it, or set OCNUS_HARNESS to the one you use."
  brainstorm_args "$name" "$dir"
  # As task new does for an agent: the links in the space's folder, and its
  # trust, which the chat meets the moment it starts. Neither stops for what
  # it notes, such as a repo that is not on this machine, which the chat's
  # prompt names anyway, so with --json their notes are not said.
  if [ "$json" = 1 ]; then
    (sync_links "$dir" && trust_space "$name") >/dev/null 2>&1 ||
      die "could not link the repos of space '$name' in $dir/links, so the Brainstorm chat was not started. Check that folder, then run this again."
  else
    sync_links "$dir"
    trust_space "$name"
  fi
  # A tab of the space, new, named Brainstorm. Each of these says why on its
  # own when it fails.
  space=$(brainstorm_herdr_space "$name" "$dir") || exit 1
  tab=$(new_herdr_id tb) || exit 1
  shell=${SHELL:-/bin/sh}
  run=(run --bg --json --no-parent --name "$(brainstorm_name "$name")" --cwd "$dir" --label "$BRAINSTORM_LABEL=$name"
    --label "herdr.space=$space" --label "herdr.tab=$tab" --label "ocnus.tab=$BRAINSTORM_TAB")
  # shellcheck disable=SC2016
  if ! out=$(hc_cmd "${run[@]}" -- "$shell" -lic 'exec "$@"' "$shell" ${AGENT_ENV[@]+"${AGENT_ENV[@]}"} \
      "$HARNESS" ${BRAINSTORM_ARGS[@]+"${BRAINSTORM_ARGS[@]}"} 2>&1); then
    # hc lets one live terminal hold a name, so a run that started the chat
    # since it was looked for has it: it is looked for again.
    chat=$(brainstorm_find "$name") || chat=''
    if [ -n "$chat" ]; then
      brainstorm_settle "$name" "$dir" "$chat"
      brainstorm_say "$name" "$chat" false "$json"
      return
    fi
    # What hc said: its error's message, or else all it printed, on one line.
    why=$(json_value message "$out")
    [ -n "$why" ] || why=$(printf '%s' "$out" | tr -s '\n' ' ')
    why=${why% }
    die "could not start the Brainstorm chat of '$name' in herdr-core${why:+: $why}"
  fi
  chat=$(json_value address "$out")
  [ -n "$chat" ] || chat=$(brainstorm_find "$name") || chat=''
  [ -n "$chat" ] ||
    die "herdr-core started the Brainstorm chat of '$name', but did not say which terminal it is in. Run this again to find it."
  brainstorm_say "$name" "$chat" true "$json"
}
