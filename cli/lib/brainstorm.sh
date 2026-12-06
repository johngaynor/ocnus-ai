# The Brainstorm chats: Claude chats of a space's own, outside the card flow,
# where the human thinks out loud and has ideas made into Linear cards. A
# space has one or more, each its own conversation. Sourced by cli/ocnus.
#
# `ocnus brainstorm <space>` finds the space's chats in herdr-core, or starts
# one there when none is running, and says which terminal each is, in the
# order of their tabs. --new starts another beside them, and --close <chat>
# ends one. The brainstorm mod runs them with --json, on a layout with a
# block for the chat, draws the chats as a row of tabs, and has that block
# show the one picked (herdr/mods/brainstorm). So a chat starts the first
# time the space is shown, and again once the last one has ended.
#
# Each chat runs in a tab of the space, since Herdr's agent block shows
# only a terminal the Herdr app shows. Its terminal has Herdr's own labels,
# herdr.space and herdr.tab, which make the app show a terminal it did not
# start as a tab of that space, as an agent started with the app closed is
# shown (open_agent_tab, in task.sh), and ocnus.tab=brainstorm: new, which
# has the names mod name the tab as a new chat is named. The space is the
# open Herdr space whose folder is the space's, or else the one
# space_herdr_id picks, and the tab is new, so each chat has a tab of its
# own. The brainstorm mod then keeps each chat's tab named as the chat is,
# which Herdr's tab bar shows, and Herdr mobile under the space's name.
#
# The record. ocnus keeps a row for each open chat in the brainstorm table
# of the hand-off store (handoff.sh): the chat's ID, its space, its number,
# the Claude session it was started with, when it started, and whether it is
# being closed. The rows are in the order the chats started, which is the
# order of their tabs. Each chat's terminal has the label
# ocnus.brainstorm.chat=<ID>, which ties it to its row. A chat's number is
# the lowest no other open chat of the space has, and its terminal is named
# brainstorm-<space> for chat 1, as the one chat's was, and
# brainstorm-<space>-<n> after that, so hc still refuses to start one chat
# twice.
#
# A chat's name starts with brainstorm:, which no card's agent's tab does,
# and once the chat has been written to, what it is about follows: Claude
# Code titles its terminal Claude Code, then after the chat's topic, and
# brainstorm_find reads that title, which hc get gives. Until then, and
# always for a chat another harness runs, whose title may be anything, it is
# named brainstorm: new (brainstorm_chat_name). The name holds no number, and
# is not recorded: each run reads the titles again, so a chat takes its
# topic's name at the first run after Claude Code gives it one.
#
# A terminal is started before its row is written, and a live terminal with
# a chat label but no row is recorded from its label. So a row with no live
# terminal always means that chat has ended, by /exit, by --close or with its
# Herdr tab closed, and the row is dropped. A chat with no chat label, as the
# one chat an ocnus from before several chats started, is labelled with a new
# ID and recorded with no session. While hc cannot say which chat a live
# terminal of the space is, no row is dropped. --close marks the row as
# closing first, so that no run lists or records that chat again while it
# ends, and drops the row once it has.
#
# The chats are no task and no agent. Of ocnus's labels each has
# ocnus.brainstorm=<space>, ocnus.brainstorm.chat and ocnus.tab, and not
# ocnus.space or ocnus.card, which an agent's has. Everything that lists or
# counts agents asks herdr-core for ocnus.space (agents.sh, host.sh,
# finish.sh), or finds a card's tab among the space's by the card's ID,
# which Brainstorm never is, so none of it sees the chats. They have no
# card, record no hand-off and no start, and wake neither the recorder nor
# ocnus's watch on the merges.
#
# Each is the harness alone, in the space's folder, with no profile and no
# first message: claude on the human's own model, effort, tools and MCP
# servers, less the tools that change files, and on the account billing
# names, as the agents are (account_args, in task.sh), with a session ID of
# its own. What it is told is prompts/brainstorm.md, added to its system
# prompt.
#
# It runs in the human's login shell, which takes its place (exec), so the
# terminal ends when the chat does. It has no --keep either, so a restart
# brings no bare shell back under a chat's label: a live terminal with the
# label is always a chat. Herdr turns core keep on for a terminal it takes
# into a tab, so each time a chat is found, keep is turned off again, and a
# chat that runs in no tab, as one started before the chat had a tab, is
# moved into one, keeping its conversation (brainstorm_settle). A chat that
# has ended is gone with its conversation, and one started in its place is
# new.

# What each chat is told. {space}, {repos} and {teams} are filled in.
BRAINSTORM_PROMPT=$REPO/prompts/brainstorm.md
# The label of each chat's terminal, with the space's name as its value.
BRAINSTORM_LABEL=ocnus.brainstorm
# The label that ties a chat's terminal to its row, with the chat's ID as its
# value.
BRAINSTORM_CHAT_LABEL=ocnus.brainstorm.chat
# The name of a chat that has no topic yet, and the ocnus.tab label each
# chat's terminal is given, so that the names mod names a new chat's tab so.
BRAINSTORM_NEW='brainstorm: new'
# The title Claude Code gives a chat's terminal until the chat has a topic,
# which is no name for it.
BRAINSTORM_UNTITLED='Claude Code'
# The tools of claude's own that change files, which a chat has not got.
BRAINSTORM_NO_TOOLS=Edit,Write,NotebookEdit
BRAINSTORM_USAGE='usage: ocnus brainstorm <space> [--new | --close <chat>] [--json]'
# The seconds --close gives an idle chat to exit from when it starts sending
# it /exit, however long hc holds the send back, checking every second,
# before it kills it.
BRAINSTORM_EXIT_WAIT=5
# What goes between the values on a line that brainstorm_find or
# brainstorm_rows prints: the unit separator, which no value can hold, and
# which lets `read` keep an empty value, as a tab does not.
BRAINSTORM_SEP=$'\x1f'

# The chats a run lists, in the order of their tabs, which brainstorm_sync
# and brainstorm_start leave for brainstorm_say: each one's ID, terminal,
# number and title, which is empty when its terminal has none or hc cannot
# say, and in BS_NEW the IDs of those this run started. BRAINSTORM_LIVE is
# how many live terminals herdr-core labels as the space's chats, those
# being closed and those hc cannot say more of too.
BS_IDS=() BS_TERMS=() BS_NUMS=() BS_TITLES=() BS_NEW=()
BRAINSTORM_LIVE=0

# The name of the space's chat number n in herdr-core: brainstorm-<space> for
# Chat 1, and brainstorm-<space>-<n> after that. hc lets one live terminal
# hold a name, so two runs at once start one chat between them, and
# `hc attach <name>` shows it. hc takes 32 characters at most, so the name of
# a long space is cut, and ends with a checksum of the whole name, which
# keeps two such spaces apart, then with the number.
#   brainstorm_name <space> [<n>]
brainstorm_name() {
  local suffix='' name sum
  [ "${2:-1}" = 1 ] || suffix="-$2"
  name="brainstorm-$1$suffix"
  if [ "${#name}" -le 32 ]; then
    printf '%s\n' "$name"
    return
  fi
  sum=$(printf '%s' "$1" | cksum | cut -d ' ' -f 1)
  printf 'brainstorm-%s-%s%s\n' "${1:0:$((20 - ${#sum} - ${#suffix}))}" "$sum" "$suffix"
}

# --- the record ---------------------------------------------------------------

# Make the record on its first use, in a store that has the hand-offs' table
# too (store_ready), as sessions_ready makes the sessions table. A number is
# the space's own, so two runs at once cannot give one number twice.
brainstorm_ready() {
  store_ready &&
    store "$STORE" 'create table if not exists brainstorm (
      id text primary key, space text not null, number integer not null,
      session text, at text not null, closing integer not null default 0,
      unique (space, number));'
}

# Print the space's rows, in the order of their tabs, a line each: the
# chat's ID, its number, 1 while it is being closed or else 0, and its
# session, empty when it has none, with BRAINSTORM_SEP between. Fails when
# the store cannot be read.
#   brainstorm_rows <space>
brainstorm_rows() {
  store -separator "$BRAINSTORM_SEP" "$STORE" "select id, number, closing, coalesce(session, '') from brainstorm
    where space = $(sql_str "$1") order by rowid;"
}

# Print the lowest number above <above>, 0 when left out, that no row of the
# space has. Fails when the store cannot be read.
#   brainstorm_free <space> [<above>]
brainstorm_free() {
  local space above=${2:-0}
  space=$(sql_str "$1")
  store "$STORE" "select min(n) from (select $above + 1 as n union all
      select number + 1 from brainstorm where space = $space)
    where n > $above and n not in (select number from brainstorm where space = $space);"
}

# Record a chat that runs, timed now in UTC, with its session when it has
# one, and print its number: n when the chat was started as Chat n and no
# row has taken n since, or else the lowest number free. A chat recorded
# already, as by a run that found it from its label while it was being
# started, keeps its row and is given the session. Fails, printing nothing,
# when the store cannot be written.
#   brainstorm_record <space> <ID> <n, or 0 for the lowest free> [<session>]
brainstorm_record() {
  local space id n=$3 at
  space=$(sql_str "$1") id=$(sql_str "$2")
  at=$(sql_str "$(date -u +%Y-%m-%dT%H:%M:%SZ)")
  store "$STORE" "begin immediate;
    insert into brainstorm (id, space, number, session, at)
      select $id, $space,
        case when $n > 0 and not exists (select 1 from brainstorm where space = $space and number = $n) then $n
        else (select min(k) from (select 1 as k union all select number + 1 from brainstorm where space = $space)
          where k not in (select number from brainstorm where space = $space)) end,
        $(sql_str "${4:-}"), $at
      where true
      on conflict (id) do update set session = coalesce(excluded.session, session);
    select number from brainstorm where id = $id;
    commit;"
}

# Forget the space's chats with these IDs.
#   brainstorm_drop <space> <ID>...
brainstorm_drop() {
  local space=$1 ids='' id
  shift
  [ "$#" -gt 0 ] || return 0
  for id in "$@"; do ids="$ids${ids:+, }$(sql_str "$id")"; done
  store "$STORE" "delete from brainstorm where space = $(sql_str "$space") and id in ($ids);"
}

# Mark the space's chat as being closed, with 1, or as not, with 0.
#   brainstorm_closing <space> <ID> <1|0>
brainstorm_closing() {
  store "$STORE" "update brainstorm set closing = $3 where space = $(sql_str "$1") and id = $(sql_str "$2");"
}

# --- the chats in herdr-core --------------------------------------------------

# Print each live terminal herdr-core labels as a chat of the space, in the
# order hc lists them, a line each, with BRAINSTORM_SEP between its values:
# its address; known, or unknown when hc cannot say more of it; its chat ID,
# empty for a terminal with no chat label; for brainstorm_settle, whether it
# is in a tab, with a herdr.space label, and whether its keep is on, each
# true or false; and its title, which names the chat (brainstorm_chat_name),
# empty when it has none. A title is the program's text, so each control
# character in it becomes a space (PLAIN_DEF, in linear.sh), which keeps it
# on its line and out of the terminal's control, and a title of spaces alone
# is none. Fails when herdr-core cannot be asked, or its answer cannot be
# read.
#   brainstorm_find <space>
brainstorm_find() {
  local out t got
  out=$(hc_cmd ls --json --label "$BRAINSTORM_LABEL=$1" 2>/dev/null) || return 1
  out=$(printf '%s' "$out" |
    jq -r '.terminals[]? | select((.state // "live") == "live") | .address | strings' 2>/dev/null) || return 1
  for t in $out; do
    if got=$(hc_cmd get "$t" --json 2>/dev/null) &&
      got=$(printf '%s' "$got" | jq -r --arg k "$BRAINSTORM_CHAT_LABEL" --arg sep "$BRAINSTORM_SEP" "$PLAIN_DEF"'
        [((.labels | objects | .[$k] | strings) // ""),
          ((.labels | objects | .["herdr.space"] | strings | length > 0) // false | tostring),
          (.keep == true | tostring),
          ((.title | strings | plain | select(explode | any(. != 32))) // "")] | join($sep)' 2>/dev/null) &&
      [ -n "$got" ]; then
      printf '%s%sknown%s%s\n' "$t" "$BRAINSTORM_SEP" "$BRAINSTORM_SEP" "$got"
    else
      printf '%s%sunknown%s%s%s%s\n' "$t" "$BRAINSTORM_SEP" "$BRAINSTORM_SEP" "$BRAINSTORM_SEP" "$BRAINSTORM_SEP" \
        "$BRAINSTORM_SEP"
    fi
  done
}

# Print the address of the live terminal labelled as the chat with this ID,
# or nothing when there is none. Fails when herdr-core cannot be asked.
#   brainstorm_terminal <ID>
brainstorm_terminal() {
  local out
  out=$(hc_cmd ls --json --label "$BRAINSTORM_CHAT_LABEL=$1" 2>/dev/null) || return 1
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

# Put a chat that was found in a tab of the space, tie it to its row, and
# keep it from coming back as a bare shell after a restart. A chat in no tab,
# as one started before the chat had a tab, gets the labels of a new tab,
# named brainstorm: new, which the app then shows it in, with its
# conversation. A chat given an ID gets it as its chat label, in the same hc
# label. A chat whose keep is on, as Herdr turns it on when it takes the
# terminal into a tab, has it turned off. When hc will not set the labels,
# nothing else is changed, and it fails.
#   brainstorm_settle <space> <its folder> <terminal> <in a tab: true|false> <keep on: true|false> [<chat ID>]
brainstorm_settle() {
  local name=$1 dir=$2 chat=$3 intab=$4 keep=$5 id=${6:-} space tab
  local -a labels=()
  if [ "$intab" != true ]; then
    space=$(brainstorm_herdr_space "$name" "$dir" 2>/dev/null) && tab=$(new_herdr_id tb 2>/dev/null) || return 1
    labels=("herdr.space=$space" "herdr.tab=$tab" "ocnus.tab=$BRAINSTORM_NEW")
  fi
  [ -z "$id" ] || labels+=("$BRAINSTORM_CHAT_LABEL=$id")
  if [ "${#labels[@]}" -gt 0 ]; then
    hc_cmd label "$chat" "${labels[@]}" >/dev/null 2>&1 || return 1
  fi
  [ "$keep" != true ] || hc_cmd keep "$chat" --off >/dev/null 2>&1 || true
}

# Whether the chat with this ID, in this terminal, has ended: hc says the
# terminal is no longer live, or cannot say, and lists no live terminal with
# the chat's label.
#   brainstorm_ended <ID> <terminal>
brainstorm_ended() {
  local out state
  if out=$(hc_cmd get "$2" --json 2>/dev/null) &&
    state=$(printf '%s' "$out" | jq -r '.state // "live"' 2>/dev/null) && [ -n "$state" ]; then
    [ "$state" != live ]
    return
  fi
  out=$(brainstorm_terminal "$1") || return 1
  [ -z "$out" ]
}

# --- keeping the record up to date --------------------------------------------

# Bring the record of the space's chats up to date with what herdr-core runs,
# and leave the chats to list in BS_*, each with its terminal's title. Each
# live terminal with a chat label but no row is recorded from its label, and
# each with none is labelled with a new ID and recorded with no session. Each
# chat that is not being closed is settled (brainstorm_settle). Each row
# whose chat no live terminal runs is dropped, before any chat is recorded,
# so that a chat recorded now takes the number of one that ended, unless hc
# cannot say more of a live terminal of the space, which may be its; that row
# is then listed with that terminal, and no title. A chat hc will not label
# is listed this once, with a number no row has, and is not recorded. It
# writes only what changed, and dies when herdr-core or the record cannot be
# read.
#   brainstorm_sync <space> <its folder>
brainstorm_sync() {
  local name=$1 dir=$2 rows found t state id intab keep title number closing session i k u=0 changed=0 live=' '
  local -a r_id=() r_num=() r_closing=() f_id=() f_t=() f_title=() unknown=() gone=() new_id=() new_t=()
  local -a t_id=() t_t=() t_title=()
  BS_IDS=() BS_TERMS=() BS_NUMS=() BS_TITLES=() BS_NEW=()
  BRAINSTORM_LIVE=0
  # The record is read before herdr-core is asked, so that a row another run
  # writes in between is not dropped: its terminal may have started after
  # herdr-core answered.
  rows=$(brainstorm_rows "$name") || die "could not read the record of the Brainstorm chats in $STORE."
  found=$(brainstorm_find "$name") ||
    die "could not ask herdr-core for the Brainstorm chats of '$name'. Check it with: hc server status, then run this again."
  while IFS=$BRAINSTORM_SEP read -r id number closing session; do
    [ -n "$id" ] || continue
    r_id+=("$id")
    r_num+=("$number")
    r_closing+=("$closing")
  done <<< "$rows"
  # On a descriptor of its own, so that nothing the loop runs reads the list.
  while IFS=$BRAINSTORM_SEP read -r t state id intab keep title <&3; do
    [ -n "$t" ] || continue
    BRAINSTORM_LIVE=$((BRAINSTORM_LIVE + 1))
    if [ "$state" != known ]; then
      unknown+=("$t")
      continue
    fi
    if [ -z "$id" ]; then
      # A chat with no chat label: it is given one, and recorded with it.
      id=$(new_herdr_id ch) || exit 1
      if ! brainstorm_settle "$name" "$dir" "$t" "$intab" "$keep" "$id"; then
        t_id+=("$id")
        t_t+=("$t")
        t_title+=("$title")
        continue
      fi
      new_id+=("$id")
      new_t+=("$t")
    else
      k=''
      i=0
      while [ "$i" -lt "${#r_id[@]}" ]; do
        if [ "${r_id[$i]}" = "$id" ]; then k=$i; break; fi
        i=$((i + 1))
      done
      if [ -z "$k" ]; then
        brainstorm_settle "$name" "$dir" "$t" "$intab" "$keep" || true
        new_id+=("$id")
        new_t+=("$t")
      elif [ "${r_closing[$k]}" != 1 ]; then
        brainstorm_settle "$name" "$dir" "$t" "$intab" "$keep" || true
      fi
    fi
    live="$live$id "
    f_id+=("$id")
    f_t+=("$t")
    f_title+=("$title")
  done 3<<< "$found"
  if [ "${#unknown[@]}" = 0 ]; then
    i=0
    while [ "$i" -lt "${#r_id[@]}" ]; do
      case $live in *" ${r_id[$i]} "*) ;; *) gone+=("${r_id[$i]}") ;; esac
      i=$((i + 1))
    done
    if [ "${#gone[@]}" -gt 0 ]; then
      brainstorm_drop "$name" "${gone[@]}" || die "could not forget the Brainstorm chats that ended in $STORE."
      changed=1
    fi
  fi
  i=0
  while [ "$i" -lt "${#new_id[@]}" ]; do
    brainstorm_record "$name" "${new_id[$i]}" 0 >/dev/null ||
      die "could not record the Brainstorm chat in ${new_t[$i]} in $STORE."
    changed=1
    i=$((i + 1))
  done
  if [ "$changed" = 1 ]; then
    rows=$(brainstorm_rows "$name") || die "could not read the record of the Brainstorm chats in $STORE."
    r_id=() r_num=() r_closing=()
    while IFS=$BRAINSTORM_SEP read -r id number closing session; do
      [ -n "$id" ] || continue
      r_id+=("$id")
      r_num+=("$number")
      r_closing+=("$closing")
    done <<< "$rows"
  fi
  # Each row not being closed, in order, with its live terminal and its
  # title, or with a terminal hc cannot say more of, which may be its.
  i=0
  while [ "$i" -lt "${#r_id[@]}" ]; do
    if [ "${r_closing[$i]}" != 1 ]; then
      t='' title=''
      k=0
      while [ "$k" -lt "${#f_id[@]}" ]; do
        if [ "${f_id[$k]}" = "${r_id[$i]}" ]; then
          t=${f_t[$k]} title=${f_title[$k]}
          break
        fi
        k=$((k + 1))
      done
      if [ -z "$t" ] && [ "$u" -lt "${#unknown[@]}" ]; then
        t=${unknown[$u]}
        u=$((u + 1))
      fi
      if [ -n "$t" ]; then
        BS_IDS+=("${r_id[$i]}")
        BS_TERMS+=("$t")
        BS_NUMS+=("${r_num[$i]}")
        BS_TITLES+=("$title")
      fi
    fi
    i=$((i + 1))
  done
  # Then each chat hc would not label, with the lowest numbers free.
  number=0
  i=0
  while [ "$i" -lt "${#t_id[@]}" ]; do
    number=$(brainstorm_free "$name" "$number") && [ -n "$number" ] ||
      die "could not read the record of the Brainstorm chats in $STORE."
    BS_IDS+=("${t_id[$i]}")
    BS_TERMS+=("${t_t[$i]}")
    BS_NUMS+=("$number")
    BS_TITLES+=("${t_title[$i]}")
    i=$((i + 1))
  done
}

# --- starting a chat ----------------------------------------------------------

# Get ready to start a chat, once in a run: the harness is on PATH and its
# flags are made, and, as task new does for an agent, the space's folder has
# the links to its repos and is trusted, which a chat meets the moment it
# starts. Neither of those stops for what it notes, such as a repo that is
# not on this machine, which the chat's prompt names anyway, so with --json
# their notes are not said.
#   brainstorm_prepare <space> <its folder> <1 for --json>
BRAINSTORM_PREPARED=0
brainstorm_prepare() {
  local name=$1 dir=$2 json=$3
  [ "$BRAINSTORM_PREPARED" = 0 ] || return 0
  command -v "$HARNESS" >/dev/null 2>&1 ||
    die "'$HARNESS' is not on your PATH, so there is no harness to start the Brainstorm chat in. Install it, or set OCNUS_HARNESS to the one you use."
  brainstorm_args "$name" "$dir"
  if [ "$json" = 1 ]; then
    (sync_links "$dir" && trust_space "$name") >/dev/null 2>&1 ||
      die "could not link the repos of space '$name' in $dir/links, so the Brainstorm chat was not started. Check that folder, then run this again."
  else
    sync_links "$dir"
    trust_space "$name"
  fi
  BRAINSTORM_PREPARED=1
}

# Start the space's chat number n in herdr-core, in a new tab of the space,
# named brainstorm: new, with a new ID as its chat label and, for claude, a
# new session ID; record it, and list it last in BS_*, with no title, since
# nobody has written to it yet. It runs in the background, as no terminal's
# child, with no --keep, in the human's login shell, which exec hands it
# over to. When hc will not run it, it fails, leaving what hc said in
# BRAINSTORM_WHY, and in BRAINSTORM_HELD 1 when hc said a live terminal
# holds the chat's name.
#   brainstorm_start <space> <its folder> <n>
BRAINSTORM_WHY='' BRAINSTORM_HELD=0
brainstorm_start() {
  local name=$1 dir=$2 n=$3 id space tab shell out chat number
  local -a run=()
  BRAINSTORM_WHY='' BRAINSTORM_HELD=0
  id=$(new_herdr_id ch) || exit 1
  session_new
  # A tab of the space, new, named as a new chat is. Each of these says why
  # on its own when it fails.
  space=$(brainstorm_herdr_space "$name" "$dir") || exit 1
  tab=$(new_herdr_id tb) || exit 1
  shell=${SHELL:-/bin/sh}
  run=(run --bg --json --no-parent --name "$(brainstorm_name "$name" "$n")" --cwd "$dir"
    --label "$BRAINSTORM_LABEL=$name" --label "$BRAINSTORM_CHAT_LABEL=$id"
    --label "herdr.space=$space" --label "herdr.tab=$tab" --label "ocnus.tab=$BRAINSTORM_NEW")
  # shellcheck disable=SC2016
  if ! out=$(hc_cmd "${run[@]}" -- "$shell" -lic 'exec "$@"' "$shell" ${AGENT_ENV[@]+"${AGENT_ENV[@]}"} \
      "$HARNESS" ${BRAINSTORM_ARGS[@]+"${BRAINSTORM_ARGS[@]}"} ${SESSION_ARGS[@]+"${SESSION_ARGS[@]}"} 2>&1); then
    # What hc said: its error's message, or else all it printed, on one line.
    BRAINSTORM_WHY=$(json_value message "$out")
    [ -n "$BRAINSTORM_WHY" ] || BRAINSTORM_WHY=$(printf '%s' "$out" | tr -s '\n' ' ')
    BRAINSTORM_WHY=${BRAINSTORM_WHY% }
    [ "$(json_value kind "$out")" != conflict ] || BRAINSTORM_HELD=1
    return 1
  fi
  chat=$(json_value address "$out")
  [ -n "$chat" ] || chat=$(brainstorm_terminal "$id") || chat=''
  [ -n "$chat" ] ||
    die "herdr-core started Chat $n of '$name', but did not say which terminal it is in. Run this again to find it."
  number=$(brainstorm_record "$name" "$id" "$n" "$SESSION") && [ -n "$number" ] ||
    die "started Chat $n of '$name' in terminal $chat, but could not record it in $STORE. Run this again to record it."
  BS_IDS+=("$id")
  BS_TERMS+=("$chat")
  BS_NUMS+=("$number")
  BS_TITLES+=('')
  BS_NEW+=("$id")
}

# Start a chat, as brainstorm_start does, with the lowest number free. When
# hc will not run it, the record is brought up to date again (brainstorm_sync),
# since hc lets one live terminal hold a name and another run may have just
# started that chat. Then with plain, as a plain run starts a chat only
# where none runs, a chat that runs now is the answer. Otherwise, when a
# live terminal holds the name, the next number free is tried, three in all.
# When hc will not run it for another reason, it says what hc said, and
# exits.
#   brainstorm_new <space> <its folder> <plain|new> <1 for --json>
brainstorm_new() {
  local name=$1 dir=$2 how=$3 json=$4 n=0 tries=0
  brainstorm_prepare "$name" "$dir" "$json"
  while :; do
    n=$(brainstorm_free "$name" "$n") && [ -n "$n" ] ||
      die "could not read the record of the Brainstorm chats in $STORE."
    brainstorm_start "$name" "$dir" "$n" && return 0
    tries=$((tries + 1))
    brainstorm_sync "$name" "$dir"
    if [ "$how" = plain ] && [ "$BRAINSTORM_LIVE" -gt 0 ]; then return 0; fi
    [ "$BRAINSTORM_HELD" = 1 ] && [ "$tries" -lt 3 ] ||
      die "could not start the Brainstorm chat of '$name' in herdr-core${BRAINSTORM_WHY:+: $BRAINSTORM_WHY}"
  done
}

# --- ending a chat ------------------------------------------------------------

# Send the chat in terminal $1 /exit, as hc_cmd would, but as hc itself and
# not a shell that runs it, so that $! names the hc that waits, and stopping
# that stops the send. It takes this shell's place (exec), so it is only for
# the background: brainstorm_send_exit <terminal> &
brainstorm_send_exit() {
  without_claude_session
  if command -v hc >/dev/null 2>&1; then exec hc send "$1" /exit; fi
  exec "$BIN_DIR/hc" send "$1" /exit
}

# End the space's chat with this ID at once and for good, then forget it.
# It is marked as being closed first, so that no run lists or records it
# again while it ends. An idle chat is sent /exit, which puts its session
# away as Claude Code exits, and is killed when it still runs
# BRAINSTORM_EXIT_WAIT seconds later, or at once when the send fails. hc
# holds a send back while the human has a draft in the chat's input, as long
# as a minute after their last key, so the send runs in the background, and
# a send still held back once the chat has ended, or hc has been asked to
# kill it, is stopped, so that it never types into the chat. A busy chat, or
# one that reports no status, is killed. It leaves the chat's name in
# BRAINSTORM_CLOSED. It refuses a chat that is not the space's, changing
# nothing, and when the chat will not end, it marks it as not being closed
# again, so that it is listed again, and says why.
#   brainstorm_close <space> <ID>
BRAINSTORM_CLOSED=''
brainstorm_close() {
  local name=$1 id=$2 rows rid number closing session found='' t why='' n=0 sender='' sent ended=0
  rows=$(brainstorm_rows "$name") || die "could not read the record of the Brainstorm chats in $STORE."
  while IFS=$BRAINSTORM_SEP read -r rid number closing session; do
    if [ "$rid" = "$id" ]; then
      found=$number
      break
    fi
  done <<< "$rows"
  [ -n "$found" ] ||
    die "'$id' is not a Brainstorm chat of '$name'. Its chats are listed by: ocnus brainstorm $name"
  BRAINSTORM_CLOSED="Chat $found"
  brainstorm_closing "$name" "$id" 1 || die "could not mark $BRAINSTORM_CLOSED of '$name' as being closed in $STORE."
  if ! t=$(brainstorm_terminal "$id"); then
    brainstorm_closing "$name" "$id" 0 || true
    die "could not ask herdr-core for $BRAINSTORM_CLOSED of '$name'. Check it with: hc server status, then run this again."
  fi
  if [ -n "$t" ]; then
    case $(terminal_doing "$t") in
      idle | done)
        brainstorm_send_exit "$t" >/dev/null 2>&1 &
        sender=$!
        while ! brainstorm_ended "$id" "$t" && [ "$n" -lt "$BRAINSTORM_EXIT_WAIT" ]; do
          if [ -n "$sender" ] && ! kill -0 "$sender" 2>/dev/null; then
            sent=0
            wait "$sender" || sent=$?
            sender=''
            [ "$sent" = 0 ] || break
          fi
          sleep 1
          n=$((n + 1))
        done ;;
    esac
    if brainstorm_ended "$id" "$t"; then ended=1; fi
    if [ "$ended" = 0 ] && why=$(hc_cmd kill "$t" 2>&1 >/dev/null); then why=''; fi
    # Bash says a job it killed was terminated on stderr: not this one.
    if [ -n "$sender" ]; then
      { kill "$sender" || true; wait "$sender" || true; } 2>/dev/null
    fi
    if [ "$ended" = 0 ] && ! brainstorm_ended "$id" "$t"; then
      brainstorm_closing "$name" "$id" 0 || true
      [ -z "$why" ] || why=$(json_value message "$why")
      die "could not end $BRAINSTORM_CLOSED of '$name', in terminal $t${why:+: $why}. It is listed again."
    fi
  fi
  brainstorm_drop "$name" "$id" ||
    die "ended $BRAINSTORM_CLOSED of '$name', but could not forget it in $STORE. Run this again to forget it."
}

# --- what each chat is told ---------------------------------------------------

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

# --- the answer ---------------------------------------------------------------

# Print a chat's name, which starts with brainstorm:, as no card's agent's
# tab does: once it has been written to, brainstorm: and what it is about,
# the title Claude Code gives its terminal; until then, while Claude Code
# titles it Claude Code or it has no title, brainstorm: new. A chat another
# harness runs is always brainstorm: new, since its title may be anything,
# such as a folder.
#   brainstorm_chat_name <title>
brainstorm_chat_name() {
  if [ "${HARNESS##*/}" = claude ] && [ -n "$1" ] && [ "$1" != "$BRAINSTORM_UNTITLED" ]; then
    printf 'brainstorm: %s\n' "$1"
  else
    printf '%s\n' "$BRAINSTORM_NEW"
  fi
}

# Say which chats the space has, from BS_*, in the order of their tabs, each
# by its name (brainstorm_chat_name): as one line of JSON with --json, for
# the brainstorm mod, as
#   {"space":"demo","chats":[{"id":"ch…","terminal":"t9","name":"brainstorm: new"}]}
# or as a line for each chat, with its name and terminal, and how to see it,
# after a line saying what --close ended.
#   brainstorm_say <space> <1 for --json>
brainstorm_say() {
  local name=$1 json=$2 i=0 out='' word
  if [ "$json" = 1 ]; then
    while [ "$i" -lt "${#BS_IDS[@]}" ]; do
      out="$out${out:+,}{\"id\":\"$(json_str "${BS_IDS[$i]}")\",\"terminal\":\"$(json_str "${BS_TERMS[$i]}")\""
      out="$out,\"name\":\"$(json_str "$(brainstorm_chat_name "${BS_TITLES[$i]}")")\"}"
      i=$((i + 1))
    done
    printf '{"space":"%s","chats":[%s]}\n' "$(json_str "$name")" "$out"
    return
  fi
  [ -z "$BRAINSTORM_CLOSED" ] || say "Closed $BRAINSTORM_CLOSED of '$name'."
  if [ "${#BS_IDS[@]}" = 0 ]; then
    say "No Brainstorm chat of '$name' can be listed now: herdr-core runs one that is being closed, or that it cannot say more of. Run this again in a few seconds."
    return
  fi
  say "The Brainstorm chats of '$name', each in a tab of the space named after it, which the vibe layout shows as tabs:"
  while [ "$i" -lt "${#BS_IDS[@]}" ]; do
    word=''
    case " ${BS_NEW[*]-} " in *" ${BS_IDS[$i]} "*) word='Started ' ;; esac
    say "  ${word}$(brainstorm_chat_name "${BS_TITLES[$i]}"), in terminal ${BS_TERMS[$i]}. To see it here: hc attach ${BS_TERMS[$i]}"
    i=$((i + 1))
  done
}

# --- the command --------------------------------------------------------------

# Find the space's chats, or start one when none is running, and say which
# terminal each is. --new starts another, and --close ends one. Run again
# while a chat runs, it starts nothing. With --json it prints only that line
# on stdout, so that a program never reads words as JSON, and says nothing
# on the way. When it cannot do what it was asked it says why in one line,
# on stderr, and exits non-zero.
#   ocnus brainstorm <space> [--new | --close <chat>] [--json]
cmd_brainstorm() {
  local name=${1:-} json=0 action='' chat='' dir
  [ "$#" -ge 1 ] || die "$BRAINSTORM_USAGE"
  shift
  while [ "$#" -gt 0 ]; do
    case $1 in
      --json) json=1 ;;
      --new | --close)
        [ -z "$action" ] || die "brainstorm does one of --new and --close at a time. $BRAINSTORM_USAGE"
        action=${1#--}
        if [ "$action" = close ]; then
          [ "$#" -ge 2 ] && [ -n "$2" ] && [ "${2#--}" = "$2" ] ||
            die "which chat? $BRAINSTORM_USAGE. The space's chats, each with its ID, are listed by: ocnus brainstorm $name --json"
          chat=$2
          shift
        fi ;;
      *) die "unknown option for brainstorm: $1. $BRAINSTORM_USAGE" ;;
    esac
    shift
  done
  dir=$(space_dir "$name")
  command -v jq >/dev/null 2>&1 ||
    die "jq is not installed, and ocnus reads herdr-core's list of terminals with it to find the Brainstorm chats. Install it, then run this again."
  have_sqlite ||
    die "$SQLITE is not installed, and ocnus keeps its record of the Brainstorm chats with it. Install it, then run this again."
  # The chats run in herdr-core terminals, with the Herdr app open or not.
  # With --json, nothing but why it stopped goes on stderr.
  if [ "$json" = 1 ]; then core_ready >/dev/null; else core_ready; fi
  brainstorm_ready || die "could not make the record of the Brainstorm chats in $STORE. It may not be ocnus's store."
  [ "$action" != close ] || brainstorm_close "$name" "$chat"
  brainstorm_sync "$name" "$dir"
  if [ "$action" = new ]; then
    brainstorm_new "$name" "$dir" new "$json"
  elif [ "$BRAINSTORM_LIVE" = 0 ]; then
    brainstorm_new "$name" "$dir" plain "$json"
  fi
  brainstorm_say "$name" "$json"
}
