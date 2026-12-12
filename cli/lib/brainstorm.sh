# The Brainstorm chats: Claude chats of a space's own, outside the card flow,
# where the human thinks out loud and has ideas made into Linear cards. A
# space has one or more, each its own conversation. Sourced by cli/ocnus.
#
# `ocnus brainstorm <space>` finds the space's chats in herdr-core, or starts
# one there when none is running, and says which terminal each is, in the
# order of their tabs, and which one shows. --new starts another beside them,
# --close <chat> ends one, and --show <chat> has one show. The brainstorm mod
# runs them with --json, on a layout with a block for the chat, draws the
# chats as a row of tabs, and has that block show the one the answer says
# (herdr/mods/brainstorm). So a chat starts the first time the space is
# shown, and again once the last one has ended.
#
# The Dashboard (dashboard.sh) has chats of its own, which are no space's.
# `ocnus brainstorm --dashboard` does for them all it does for a space's,
# with the key BRAINSTORM_DASHBOARD where a space's name goes and the
# Dashboard's folder where a space's folder goes: wherever a function here
# takes a space, it takes that key too. No space can have the key, so the
# record's rows, the label ocnus.brainstorm and the names in herdr-core keep
# the Dashboard's chats apart from every space's, and a space's command
# never lists them. Each runs in a tab of the Dashboard's Herdr space, in
# its folder: on vibe Herdr keeps showing the space of the terminal its agent
# block shows, so a chat in any other space's tab would leave the Dashboard.
# Each may read every repo of every space that is on this machine, and is
# told every space's repos and teams: a Brainstorm chat of the Dashboard's
# in prompts/brainstorm-dashboard.md, an Orchestrate chat of its own in
# prompts/orchestrate-dashboard.md, and an Admin chat of its own in
# prompts/admin-dashboard.md.
#
# A space has chats of three kinds, each always running: the Brainstorm
# chats; the Orchestrate chats, which say what is stuck in the space and
# make and change cards as a Brainstorm chat does; and the Admin chats,
# which have every tool and no permission prompts, for work outside the
# card flow. `ocnus orchestrate <space>` is this command for the
# Orchestrate chats (cmd_orchestrate), and `ocnus admin <space>` for the
# Admin chats (cmd_admin): each sets the kind (brainstorm_kind), and the
# rest is the same code, so the kinds share the record, the labels, the
# restart and the close. The kind sets each chat's name in herdr-core,
# orchestrate-<space> or admin-<space> where a Brainstorm chat's is
# brainstorm-<space>, its name, orchestrate: new and then orchestrate: and
# its topic, or admin: new and then admin: and its topic, and its prompt,
# prompts/orchestrate.md or prompts/admin.md. Each of its rows has its
# kind, and its number is its kind's own, so the first chat of each kind is
# Chat 1. Its terminal has ocnus.brainstorm=<space>, as a Brainstorm chat's
# has, so everything that leaves the chats out of the agents leaves every
# kind out, and ocnus.brainstorm.kind=orchestrate or admin, which tells the
# kinds apart. A Brainstorm chat's terminal has no kind label, as none had
# before there were kinds. Which chat of each kind shows is the one of that
# kind shown last, and which kind shows, the pill the brainstorm mod has
# picked, is the kind of the chat shown last of the space. The Dashboard
# has chats of every kind, as a space has, which `ocnus brainstorm
# --dashboard`, `ocnus orchestrate --dashboard` and `ocnus admin
# --dashboard` run.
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
# the Claude session it was started with, when it started, whether it is
# being closed, the boot of the machine it last ran under, the title of its
# topic, and when it was last shown, as a count of the space's own. The rows
# are in the order the chats started, which is the order of their tabs. Each
# chat's terminal has the label ocnus.brainstorm.chat=<ID>, which ties it to
# its row. A chat's number is the lowest no other open chat of the space
# has, and its terminal is named brainstorm-<space> for chat 1, as the one
# chat's was, and brainstorm-<space>-<n> after that, so hc still refuses to
# start one chat twice.
#
# A chat's name starts with brainstorm:, which no card's agent's tab does,
# and once the chat has been written to, what it is about follows: Claude
# Code titles its terminal Claude Code, then after the chat's topic, and
# brainstorm_find reads that title, which hc get gives. Until then, and
# always for a chat another harness runs, whose title may be anything, it is
# named brainstorm: new (brainstorm_chat_name). The name holds no number.
# Each run reads the titles again, so a chat takes its topic's name at the
# first run after Claude Code gives it one, and records that title on its
# row: while its terminal's title gives it no name, as after a restart until
# Claude Code titles it again, the chat is named by the title it recorded.
#
# A terminal is started before its row is written, and a live terminal with
# a chat label but no row is recorded from its label. So a row with no live
# terminal always means that chat has ended, and its boot tells how. Under
# the boot the machine runs now, it ended by /exit, by --close or with its
# Herdr tab closed, and the row is dropped. Under an earlier boot, the
# machine's restart ended it, and it is started again, resuming its
# conversation with claude's --resume=, under its ID, number and name, while
# Claude Code keeps its transcript, which `task build --continue` resumes a
# session by too (sessions.sh). Otherwise it is dropped, as one with no
# session is. How claude exited cannot tell the two apart: a shutdown ends a
# chat as /exit does. A chat with no chat label, as the one chat an ocnus
# from before several chats started, is labelled with a new ID and recorded
# with no session. While hc cannot say which chat a live terminal of the
# space is, no row is dropped or started again. --close marks the row as
# closing first, so that no run lists or records that chat again while it
# ends, and drops the row once it has.
#
# Which chat shows is the space's row shown last: --show <chat> shows it, as
# a click on its tab does, and --new the chat it starts. So it shows again
# when the mod is made anew, as when Herdr opens again, the layout is
# switched back, or the machine has restarted. Once the chat that shows has
# ended, the one beside it shows, to its right or else to its left, and the
# answer gives which one as showing.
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
# its own. A Brainstorm chat has not got the commands that manage a card's
# session either, which an Orchestrate chat runs when the human asks. An
# Admin chat has every tool, and runs with no permission prompts
# (--permission-mode=bypassPermissions): what it asks the human before it
# does is its prompt's to say. No kind runs as an agent: it is started
# without the variables that would have `task answer` take it for one. What
# it is told is prompts/brainstorm.md, added to its system prompt, or for
# the Dashboard's, prompts/brainstorm-dashboard.md, for an Orchestrate chat
# prompts/orchestrate.md, or for the Dashboard's
# prompts/orchestrate-dashboard.md, and for an Admin chat prompts/admin.md,
# or for the Dashboard's prompts/admin-dashboard.md.
#
# It runs in the human's login shell, which takes its place (exec), so the
# terminal ends when the chat does. It has no --keep either, so a restart
# brings no bare shell back under a chat's label: a live terminal with the
# label is always a chat. Herdr turns core keep on for a terminal it takes
# into a tab, so each time a chat is found, keep is turned off again, and a
# chat that runs in no tab, as one started before the chat had a tab, is
# moved into one, keeping its conversation (brainstorm_settle). A chat that
# has ended, but by a restart of the machine, is gone with its conversation,
# and one started in its place is new.

# What each chat is told. {space}, {repos} and {teams} are filled in.
BRAINSTORM_PROMPT=$REPO/prompts/brainstorm.md
# What each of the Dashboard's Brainstorm chats is told. {spaces} is filled
# in.
BRAINSTORM_DASHBOARD_PROMPT=$REPO/prompts/brainstorm-dashboard.md
# What each Orchestrate chat is told, filled in as a Brainstorm chat's is.
ORCHESTRATE_PROMPT=$REPO/prompts/orchestrate.md
# What each of the Dashboard's Orchestrate chats is told, filled in as its
# Brainstorm chats' is.
ORCHESTRATE_DASHBOARD_PROMPT=$REPO/prompts/orchestrate-dashboard.md
# What each Admin chat is told, filled in as a Brainstorm chat's is.
ADMIN_PROMPT=$REPO/prompts/admin.md
# What each of the Dashboard's Admin chats is told, filled in as its
# Brainstorm chats' is.
ADMIN_DASHBOARD_PROMPT=$REPO/prompts/admin-dashboard.md
# The key the Dashboard's chats go by where a space's go by the space's
# name. No space can be called it, since a space's name has no underscore
# (valid_name, in space.sh).
BRAINSTORM_DASHBOARD=_dashboard
# The label of each chat's terminal, with the space's name as its value, or
# the Dashboard's key.
BRAINSTORM_LABEL=ocnus.brainstorm
# The label that ties a chat's terminal to its row, with the chat's ID as its
# value.
BRAINSTORM_CHAT_LABEL=ocnus.brainstorm.chat
# The label of an Orchestrate or Admin chat's terminal, with its kind,
# orchestrate or admin, as its value. A Brainstorm chat's has none, as it
# had none before there were kinds.
BRAINSTORM_KIND_LABEL=ocnus.brainstorm.kind
# The kinds of chat, and the kind this run is for (brainstorm_kind):
# brainstorm, orchestrate for `ocnus orchestrate`, or admin for
# `ocnus admin`.
BRAINSTORM_KINDS='brainstorm orchestrate admin'
BRAINSTORM_KIND=brainstorm
# The kind's word in what a run says: Brainstorm, Orchestrate or Admin.
BRAINSTORM_WORD=Brainstorm
# The name of a chat that has no topic yet, and the ocnus.tab label each
# chat's terminal is given, so that the names mod names a new chat's tab so:
# brainstorm: new, orchestrate: new or admin: new.
BRAINSTORM_NEW='brainstorm: new'
# The kind whose chat was shown last in the space when this run began
# (brainstorm_picked), or empty when none of the space's chats has shown.
BRAINSTORM_PICKED_BEFORE=''
# The title Claude Code gives a chat's terminal until the chat has a topic,
# which is no name for it.
BRAINSTORM_UNTITLED='Claude Code'
# The tools of claude's own that change files, which a chat has not got,
# but for an Admin chat.
BRAINSTORM_NO_TOOLS=Edit,Write,NotebookEdit
# The commands that close, resume or restart a card's session, answer its
# agent or end a shell it left running (shells.sh), which only an
# Orchestrate or Admin chat runs, and the one that sends its agent a message
# (tell.sh), which the human sends from the card's view on the web page, so
# a Brainstorm chat has not got them either: claude's rules for its Bash
# tool, each the start of a command line. A chat's run leaves out what
# would have task tell take it for an agent's session (BRAINSTORM_NOT_AGENT),
# so this is what refuses it task tell.
BRAINSTORM_NO_SESSIONS='Bash(ocnus task close:*),Bash(ocnus task resume:*),Bash(ocnus task restart:*),Bash(ocnus task answer:*),Bash(ocnus task shells:*),Bash(ocnus task tell:*)'
# What would have `task answer` take a chat for an agent ocnus started
# (answer_from_agent, in asks.sh), which env leaves out of a chat's run, so
# that an Orchestrate or Admin chat answers an agent however it was
# started.
BRAINSTORM_NOT_AGENT=(-u CLAUDE_CODE_AGENT -u OCNUS_CARD -u OCNUS_SPACE)
BRAINSTORM_USAGE='usage: ocnus brainstorm <space> [--new | --close <chat> | --show <chat>] [--json], or: ocnus brainstorm --dashboard [--new | --close <chat> | --show <chat>] [--json]'
ORCHESTRATE_USAGE='usage: ocnus orchestrate <space> [--new | --close <chat> | --show <chat>] [--json], or: ocnus orchestrate --dashboard [--new | --close <chat> | --show <chat>] [--json]'
ADMIN_USAGE='usage: ocnus admin <space> [--new | --close <chat> | --show <chat>] [--json], or: ocnus admin --dashboard [--new | --close <chat> | --show <chat>] [--json]'
# The flag an Admin chat's claude starts with, which turns off every
# permission prompt.
ADMIN_PERMISSIONS=--permission-mode=bypassPermissions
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
# number, title, which is empty when its terminal has none or hc cannot say,
# and the title its row recorded, empty when it has none; in BS_NEW the IDs
# of those this run started, in BS_BACK those it started again after a
# restart, and in BS_SHOWING the ID of the one that shows, empty when none
# is listed. BRAINSTORM_LIVE is how many live terminals herdr-core labels as
# the space's chats, those being closed and those hc cannot say more of too.
BS_IDS=() BS_TERMS=() BS_NUMS=() BS_TITLES=() BS_SAVED=() BS_NEW=() BS_BACK=() BS_SHOWING=''
BRAINSTORM_LIVE=0
# The boot of the machine this run is under (brainstorm_boot), empty when it
# cannot be read.
BRAINSTORM_BOOT=''

# Set the kind of chat this run is for, and what it sets: the kind's word,
# the name of a new chat of the kind, and the usage that says how to run it.
# Its prompt is brainstorm_args's to pick, and its name in herdr-core
# brainstorm_name's.
#   brainstorm_kind <brainstorm|orchestrate|admin>
brainstorm_kind() {
  BRAINSTORM_KIND=$1
  BRAINSTORM_NEW="$1: new"
  case $1 in
    orchestrate)
      BRAINSTORM_WORD=Orchestrate
      BRAINSTORM_USAGE=$ORCHESTRATE_USAGE ;;
    admin)
      BRAINSTORM_WORD=Admin
      BRAINSTORM_USAGE=$ADMIN_USAGE ;;
    *) BRAINSTORM_WORD=Brainstorm ;;
  esac
}

# The name of the space's chat number n in herdr-core: brainstorm-<space> for
# Chat 1, and brainstorm-<space>-<n> after that, or for an Orchestrate chat
# orchestrate-<space> and orchestrate-<space>-<n>, and for an Admin chat
# admin-<space> and admin-<space>-<n>. hc lets one live terminal
# hold a name, so two runs at once start one chat between them, and
# `hc attach <name>` shows it. hc takes 32 characters at most, so the name of
# a long space is cut, and ends with a checksum of the whole name, which
# keeps two such spaces apart, then with the number.
#   brainstorm_name <space> [<n>]
brainstorm_name() {
  local suffix='' name sum
  [ "${2:-1}" = 1 ] || suffix="-$2"
  name="$BRAINSTORM_KIND-$1$suffix"
  if [ "${#name}" -le 32 ]; then
    printf '%s\n' "$name"
    return
  fi
  sum=$(printf '%s' "$1" | cksum | cut -d ' ' -f 1)
  printf '%s-%s-%s%s\n' "$BRAINSTORM_KIND" "${1:0:$((30 - ${#BRAINSTORM_KIND} - ${#sum} - ${#suffix}))}" "$sum" "$suffix"
}

# Whose chats they are, in the words that say so: 'demo' for a space's, in
# quotes, or the Dashboard.
#   brainstorm_of <space>
brainstorm_of() {
  if [ "$1" = "$BRAINSTORM_DASHBOARD" ]; then printf 'the Dashboard\n'; else printf "'%s'\n" "$1"; fi
}

# The command that lists them: ocnus brainstorm demo, ocnus orchestrate demo,
# ocnus admin demo, or ocnus brainstorm --dashboard.
#   brainstorm_cmd <space>
brainstorm_cmd() {
  if [ "$1" = "$BRAINSTORM_DASHBOARD" ]; then
    printf 'ocnus %s --dashboard\n' "$BRAINSTORM_KIND"
  else
    printf 'ocnus %s %s\n' "$BRAINSTORM_KIND" "$1"
  fi
}

# A chat of this run's kind, in the words that say so: a Brainstorm chat, an
# Orchestrate chat or an Admin chat.
brainstorm_a() {
  case $BRAINSTORM_KIND in
    orchestrate) printf 'an Orchestrate chat\n' ;;
    admin) printf 'an Admin chat\n' ;;
    *) printf 'a Brainstorm chat\n' ;;
  esac
}

# --- the record ---------------------------------------------------------------

# Make the record on its first use, in a store that has the hand-offs' table
# too (store_ready), as sessions_ready makes the sessions table. A number is
# the space's own for each kind, so two runs at once cannot give one number
# twice. A record made before the chats came back after a restart is given
# the columns for it, boot, title and shown, as store_ready gives the
# hand-offs' table its approved column: two runs at once may both find one
# missing, and when adding it fails, it is there all the same if the other
# added it. A record made before there were kinds is given its kind column,
# each row a Brainstorm chat's, and is made again, in one transaction, with
# each row where it was, so that its numbers are each kind's own: SQLite
# cannot change what a table holds unique in place. The column is added
# first, so that of two runs at once, the second fails on it, changing
# nothing, and finds it there.
brainstorm_ready() {
  local have col
  store_ready &&
    store "$STORE" 'create table if not exists brainstorm (
      id text primary key, space text not null, kind text not null default '"'brainstorm'"',
      number integer not null, session text, at text not null, closing integer not null default 0,
      boot text, title text, shown integer, unique (space, kind, number));' || return 1
  have=$(brainstorm_columns) || return 1
  for col in 'boot text' 'title text' 'shown integer'; do
    case " $have " in *" ${col%% *} "*) continue ;; esac
    store "$STORE" "alter table brainstorm add column $col;" && continue
    case " $(brainstorm_columns) " in *" ${col%% *} "*) ;; *) return 1 ;; esac
  done
  case " $have " in *' kind '*) return 0 ;; esac
  store "$STORE" "begin immediate;
    alter table brainstorm add column kind text not null default 'brainstorm';
    create table brainstorm_kinds (
      id text primary key, space text not null, kind text not null default 'brainstorm',
      number integer not null, session text, at text not null, closing integer not null default 0,
      boot text, title text, shown integer, unique (space, kind, number));
    insert into brainstorm_kinds (rowid, id, space, kind, number, session, at, closing, boot, title, shown)
      select rowid, id, space, kind, number, session, at, closing, boot, title, shown from brainstorm;
    drop table brainstorm;
    alter table brainstorm_kinds rename to brainstorm;
    commit;" && return 0
  case " $(brainstorm_columns) " in *' kind '*) ;; *) return 1 ;; esac
}

# Print the names of the record's columns, on one line.
brainstorm_columns() {
  store "$STORE" "select group_concat(name, ' ') from pragma_table_info('brainstorm');"
}

# Print the rows of the space's chats of this run's kind, in the order of
# their tabs, a line each: the chat's ID, its number, 1 while it is being
# closed or else 0, its session and the boot it last ran under, each empty
# when it has none, when it was last shown, 0 when never, and the title of
# its topic, empty when it has none, with BRAINSTORM_SEP between. Fails when
# the store cannot be read.
#   brainstorm_rows <space>
brainstorm_rows() {
  store -separator "$BRAINSTORM_SEP" "$STORE" "select id, number, closing, coalesce(session, ''),
      coalesce(boot, ''), coalesce(shown, 0), coalesce(title, '') from brainstorm
    where space = $(sql_str "$1") and kind = $(sql_str "$BRAINSTORM_KIND") order by rowid;"
}

# Print the kind whose chat was shown last in the space, of any kind, which
# is the pill the brainstorm mod has picked, or nothing when none of the
# space's chats has shown. Fails when the store cannot be read.
#   brainstorm_picked <space>
brainstorm_picked() {
  store "$STORE" "select kind from brainstorm where space = $(sql_str "$1") and shown is not null
    order by shown desc limit 1;"
}

# Read the rows brainstorm_rows printed into the r_* arrays of the function
# that calls this, which has them local: brainstorm_sync.
#   brainstorm_take_rows <rows>
brainstorm_take_rows() {
  local id number closing session boot shown title
  r_id=() r_num=() r_closing=() r_session=() r_boot=() r_shown=() r_title=()
  while IFS=$BRAINSTORM_SEP read -r id number closing session boot shown title; do
    [ -n "$id" ] || continue
    r_id+=("$id")
    r_num+=("$number")
    r_closing+=("$closing")
    r_session+=("$session")
    r_boot+=("$boot")
    r_shown+=("$shown")
    r_title+=("$title")
  done <<< "$1"
}

# Print the lowest number above <above>, 0 when left out, that no row of the
# space's chats of this run's kind has. Fails when the store cannot be read.
#   brainstorm_free <space> [<above>]
brainstorm_free() {
  local space above=${2:-0}
  space="space = $(sql_str "$1") and kind = $(sql_str "$BRAINSTORM_KIND")"
  store "$STORE" "select min(n) from (select $above + 1 as n union all
      select number + 1 from brainstorm where $space)
    where n > $above and n not in (select number from brainstorm where $space);"
}

# Record a chat of this run's kind that runs, timed now in UTC, under this
# run's boot, with its session when it has one, and print its number: n when
# the chat was started as Chat n and no row of its kind has taken n since, or
# else the lowest number free. With show, it is the chat that shows, shown
# after every other of the space, of either kind, so that its kind is the
# pill picked. A chat recorded already, as by a run that found it from its
# label while it was being started, or one started again after a restart,
# keeps its row, and is given the session, the boot and, with show, the
# showing. Fails, printing nothing, when the store cannot be written.
#   brainstorm_record <space> <ID> <n, or 0 for the lowest free> [<session> [show]]
brainstorm_record() {
  local space id n=$3 at shown=NULL kind mine
  space=$(sql_str "$1") id=$(sql_str "$2") kind=$(sql_str "$BRAINSTORM_KIND")
  mine="space = $space and kind = $kind"
  at=$(sql_str "$(date -u +%Y-%m-%dT%H:%M:%SZ)")
  [ "${5:-}" != show ] || shown="(select coalesce(max(shown), 0) + 1 from brainstorm where space = $space)"
  store "$STORE" "begin immediate;
    insert into brainstorm (id, space, kind, number, session, at, boot, shown)
      select $id, $space, $kind,
        case when $n > 0 and not exists (select 1 from brainstorm where $mine and number = $n) then $n
        else (select min(k) from (select 1 as k union all select number + 1 from brainstorm where $mine)
          where k not in (select number from brainstorm where $mine)) end,
        $(sql_str "${4:-}"), $at, $(sql_str "$BRAINSTORM_BOOT"), $shown
      where true
      on conflict (id) do update set session = coalesce(excluded.session, session),
        boot = coalesce(excluded.boot, boot), shown = coalesce(excluded.shown, shown);
    select number from brainstorm where id = $id;
    commit;"
}

# Forget the space's chats of this run's kind with these IDs. When the chat
# of the kind shown last is one of them, the one beside it shows from now
# on: of the kind's chats kept and not being closed, the first after it in
# the order of the tabs, or else the last before it. It takes the place of
# the chat that ended in the order they were shown, so that when that chat's
# kind was the pill picked, it still is, and when it was not, the other kind
# still is. Fails when the store cannot be written.
#   brainstorm_drop <space> <ID>...
brainstorm_drop() {
  local mine ids='' id last shown
  mine="space = $(sql_str "$1") and kind = $(sql_str "$BRAINSTORM_KIND")"
  shift
  [ "$#" -gt 0 ] || return 0
  for id in "$@"; do ids="$ids${ids:+, }$(sql_str "$id")"; done
  # When the kind's chat shown last is one of them, when it was shown and
  # where it is; otherwise null, which no chat is beside.
  shown="(select max(shown) from brainstorm where $mine)"
  last="(select rowid from brainstorm where $mine and id in ($ids) and shown = $shown)"
  store "$STORE" "begin immediate;
    update brainstorm set shown = $shown
      where $mine and id = coalesce(
        (select id from brainstorm where $mine and closing = 0 and id not in ($ids) and rowid > $last
          order by rowid limit 1),
        (select id from brainstorm where $mine and closing = 0 and id not in ($ids) and rowid < $last
          order by rowid desc limit 1));
    delete from brainstorm where $mine and id in ($ids);
    commit;"
}

# Have the space's chat of this run's kind with this ID be the one that
# shows: it is shown after every other of the space, of either kind, so its
# kind is the pill picked. It refuses a chat that is not the space's, or not
# of the kind, changing nothing.
#   brainstorm_show <space> <ID>
brainstorm_show() {
  local space id n
  space=$(sql_str "$1") id=$(sql_str "$2")
  n=$(store "$STORE" "update brainstorm set shown = (select coalesce(max(shown), 0) + 1 from brainstorm where space = $space)
    where space = $space and kind = $(sql_str "$BRAINSTORM_KIND") and id = $id; select changes();") ||
    die "could not record which $BRAINSTORM_WORD chat of $(brainstorm_of "$1") shows in $STORE."
  [ "$n" = 1 ] || die "'$2' is not $(brainstorm_a) of $(brainstorm_of "$1"). Its chats are listed by: $(brainstorm_cmd "$1")"
}

# Print the boot of the machine: what stays the same while it runs, and is
# new each time it starts. On macOS it is the boot's session UUID, which
# sysctl gives, and on one too old to have it, when the machine booted, the
# next best, since macOS moves that when its clock is set. On Linux, where
# sysctl has neither, it is the ID the kernel gives each boot. sysctl is in
# /usr/sbin, which a command Herdr starts may not have on its PATH. Fails,
# printing nothing, when none of them can be read.
brainstorm_boot() {
  local key boot
  for key in kern.bootsessionuuid kern.boottime; do
    boot=$(PATH=$PATH:/usr/sbin:/sbin; sysctl -n "$key" 2>/dev/null) || boot=''
    if [ -n "$boot" ]; then
      printf '%s\n' "$boot"
      return 0
    fi
  done
  boot=$(cat /proc/sys/kernel/random/boot_id 2>/dev/null) || boot=''
  [ -n "$boot" ] || return 1
  printf '%s\n' "$boot"
}

# Whether a chat last ran under a boot of the machine before this run's: both
# boots are known, and they differ.
#   brainstorm_restarted <the boot its row last ran under>
brainstorm_restarted() {
  [ -n "$1" ] && [ -n "$BRAINSTORM_BOOT" ] && [ "$1" != "$BRAINSTORM_BOOT" ]
}

# Whether a chat the machine's restart ended can be started again: claude
# runs the chats, its row has the session it ran, and Claude Code keeps that
# session's transcript (session_transcript, in sessions.sh).
#   brainstorm_resumable <session>
brainstorm_resumable() {
  [ "${HARNESS##*/}" = claude ] && [ -n "$1" ] && session_transcript "$1" >/dev/null
}

# Mark the space's chat as being closed, with 1, or as not, with 0.
#   brainstorm_closing <space> <ID> <1|0>
brainstorm_closing() {
  store "$STORE" "update brainstorm set closing = $3 where space = $(sql_str "$1") and id = $(sql_str "$2");"
}

# --- the chats in herdr-core --------------------------------------------------

# Print the addresses of the live terminals herdr-core lists with every
# label given, as k=v, a line each, in the order hc lists them. Fails when
# herdr-core cannot be asked, or its answer cannot be read.
#   brainstorm_live <k=v>...
brainstorm_live() {
  local out
  local -a labels=()
  while [ "$#" -gt 0 ]; do labels+=(--label "$1"); shift; done
  out=$(hc_cmd ls --json ${labels[@]+"${labels[@]}"} 2>/dev/null) || return 1
  printf '%s' "$out" | jq -r '.terminals[]? | select((.state // "live") == "live") | .address | strings' 2>/dev/null
}

# Print each live terminal herdr-core labels as a chat of the space of this
# run's kind, in the order hc lists them, a line each, with BRAINSTORM_SEP
# between its values: its address; known, or unknown when hc cannot say more
# of it; its chat ID, empty for a terminal with no chat label; for
# brainstorm_settle, whether it is in a tab, with a herdr.space label, and
# whether its keep is on, each true or false; and its title, which names the
# chat (brainstorm_chat_name), empty when it has none. A title is the
# program's text, so each control character in it becomes a space
# (PLAIN_DEF, in linear-read.sh), which keeps it on its line and out of the
# terminal's control, and a title of spaces alone is none. Every chat of the
# space has its label, so the kind tells them apart: hc lists only the
# chats of a kind when asked for that kind's label too, and a Brainstorm
# chat has no kind label, as one had none before there were kinds. So for
# the Brainstorm chats, a terminal whose kind label is another kind's is
# left out, and one hc cannot say more of is left out when hc lists it as
# a chat of any other kind, an Orchestrate or an Admin chat. Fails when
# herdr-core cannot be asked, or its answer cannot be read.
#   brainstorm_find <space>
brainstorm_find() {
  local out t got kind='' others='' other
  local -a labels=("$BRAINSTORM_LABEL=$1")
  [ "$BRAINSTORM_KIND" = brainstorm ] || labels+=("$BRAINSTORM_KIND_LABEL=$BRAINSTORM_KIND")
  out=$(brainstorm_live "${labels[@]}") || return 1
  for t in $out; do
    if got=$(hc_cmd get "$t" --json 2>/dev/null) &&
      got=$(printf '%s' "$got" | jq -r --arg k "$BRAINSTORM_CHAT_LABEL" --arg kind "$BRAINSTORM_KIND_LABEL" \
        --arg sep "$BRAINSTORM_SEP" "$PLAIN_DEF"'
        [((.labels | objects | .[$kind] | strings) // "brainstorm"),
          ((.labels | objects | .[$k] | strings) // ""),
          ((.labels | objects | .["herdr.space"] | strings | length > 0) // false | tostring),
          (.keep == true | tostring),
          ((.title | strings | plain | select(explode | any(. != 32))) // "")] | join($sep)' 2>/dev/null) &&
      [ -n "$got" ]; then
      kind=${got%%"$BRAINSTORM_SEP"*}
      [ "$kind" = "$BRAINSTORM_KIND" ] || continue
      printf '%s%sknown%s%s\n' "$t" "$BRAINSTORM_SEP" "$BRAINSTORM_SEP" "${got#*"$BRAINSTORM_SEP"}"
    else
      if [ "$BRAINSTORM_KIND" = brainstorm ]; then
        if [ -z "$others" ]; then
          others=' '
          for other in $BRAINSTORM_KINDS; do
            [ "$other" != brainstorm ] || continue
            others+="$(brainstorm_live "$BRAINSTORM_LABEL=$1" "$BRAINSTORM_KIND_LABEL=$other" | tr '\n' ' ')" || return 1
          done
        fi
        case $others in *" $t "*) continue ;; esac
      fi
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
# and leave the chats to list in BS_*, each with its terminal's title and the
# title its row recorded, and which one shows. Each live terminal with a chat
# label but no row is recorded from its label, and each with none is
# labelled with a new ID and recorded with no session. Each chat that is not
# being closed is settled (brainstorm_settle). Each row whose chat no live
# terminal runs is dropped, before any chat is recorded, so that a chat
# recorded now takes the number of one that ended; unless the machine's
# restart ended it and it can be started again (brainstorm_resumable), when
# it is started again in its place. While hc cannot say more of a live
# terminal of the space, which may be any row's, no row is dropped or started
# again, and a row with no live terminal is listed with that terminal, and
# no title. A chat hc will not label is listed this once, with a number no
# row has, and is not recorded. Each chat that runs is recorded as running
# under this run's boot, with the title it is named by. The chat that shows
# is the one shown last, while it is listed; or else the one listed beside
# it, to its right or else to its left; or else the first. It writes only
# what changed, and dies when herdr-core or the record cannot be read, or a
# chat cannot be started again.
#   brainstorm_sync <space> <its folder> <1 for --json>
brainstorm_sync() {
  local name=$1 dir=$2 json=$3 rows found t state id intab keep title number i k u=0 changed=0 live=' '
  local last=-1 most=0 sql='' boots=''
  local -a r_id=() r_num=() r_closing=() r_session=() r_boot=() r_shown=() r_title=()
  local -a f_id=() f_t=() f_title=() unknown=() gone=() back=() new_id=() new_t=() t_id=() t_t=() t_title=()
  local -a l_row=()
  BS_IDS=() BS_TERMS=() BS_NUMS=() BS_TITLES=() BS_SAVED=() BS_NEW=() BS_BACK=() BS_SHOWING=''
  BRAINSTORM_LIVE=0
  # The record is read before herdr-core is asked, so that a row another run
  # writes in between is not dropped: its terminal may have started after
  # herdr-core answered.
  rows=$(brainstorm_rows "$name") || die "could not read the record of the $BRAINSTORM_WORD chats in $STORE."
  found=$(brainstorm_find "$name") ||
    die "could not ask herdr-core for the $BRAINSTORM_WORD chats of $(brainstorm_of "$name"). Check it with: hc server status, then run this again."
  brainstorm_take_rows "$rows"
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
  # Each row with no live terminal: its chat ended under this boot, or under
  # an earlier one, when the machine's restart ended it.
  if [ "${#unknown[@]}" = 0 ]; then
    i=0
    while [ "$i" -lt "${#r_id[@]}" ]; do
      case $live in
        *" ${r_id[$i]} "*) ;;
        *)
          if [ "${r_closing[$i]}" != 1 ] && brainstorm_restarted "${r_boot[$i]}" &&
            brainstorm_resumable "${r_session[$i]}"; then
            back+=("${r_id[$i]}")
          else
            gone+=("${r_id[$i]}")
          fi ;;
      esac
      i=$((i + 1))
    done
    if [ "${#gone[@]}" -gt 0 ]; then
      brainstorm_drop "$name" "${gone[@]}" || die "could not forget the $BRAINSTORM_WORD chats that ended in $STORE."
      changed=1
    fi
  fi
  i=0
  while [ "$i" -lt "${#new_id[@]}" ]; do
    brainstorm_record "$name" "${new_id[$i]}" 0 >/dev/null ||
      die "could not record the $BRAINSTORM_WORD chat in ${new_t[$i]} in $STORE."
    changed=1
    i=$((i + 1))
  done
  if [ "$changed" = 1 ]; then
    rows=$(brainstorm_rows "$name") || die "could not read the record of the $BRAINSTORM_WORD chats in $STORE."
    brainstorm_take_rows "$rows"
  fi
  # Each chat the machine's restart ended, started again in its place, as it
  # was, unless its row has gone since. When a live terminal holds its name,
  # another run has just started it again, and that terminal is the chat,
  # once it has the chat's label; until then it is left to a later run.
  for id in ${back[@]+"${back[@]}"}; do
    k=''
    i=0
    while [ "$i" -lt "${#r_id[@]}" ]; do
      if [ "${r_id[$i]}" = "$id" ]; then k=$i; break; fi
      i=$((i + 1))
    done
    [ -n "$k" ] || continue
    brainstorm_prepare "$name" "$dir" "$json"
    if brainstorm_start "$name" "$dir" "${r_num[$k]}" "$id" "${r_session[$k]}"; then
      t=$BRAINSTORM_TERM
      BS_BACK+=("$id")
    elif [ "$BRAINSTORM_HELD" = 1 ]; then
      t=$(brainstorm_terminal "$id") || t=''
      [ -n "$t" ] || continue
    else
      die "could not start Chat ${r_num[$k]} of $(brainstorm_of "$name") again in herdr-core${BRAINSTORM_WHY:+: $BRAINSTORM_WHY}"
    fi
    BRAINSTORM_LIVE=$((BRAINSTORM_LIVE + 1))
    r_boot[$k]=$BRAINSTORM_BOOT
    live="$live$id "
    f_id+=("$id")
    f_t+=("$t")
    f_title+=('')
  done
  # Each chat that runs, recorded as running under this run's boot, and with
  # the title it is named by, where either has changed.
  k=0
  while [ "$k" -lt "${#f_id[@]}" ]; do
    i=0
    while [ "$i" -lt "${#r_id[@]}" ]; do
      if [ "${r_id[$i]}" = "${f_id[$k]}" ]; then
        if [ -n "$BRAINSTORM_BOOT" ] && [ "${r_boot[$i]}" != "$BRAINSTORM_BOOT" ]; then
          boots="$boots${boots:+, }$(sql_str "${r_id[$i]}")"
        fi
        if brainstorm_topic "${f_title[$k]}" && [ "${f_title[$k]}" != "${r_title[$i]}" ]; then
          sql="$sql update brainstorm set title = $(sql_str "${f_title[$k]}")
            where space = $(sql_str "$name") and id = $(sql_str "${r_id[$i]}");"
          r_title[$i]=${f_title[$k]}
        fi
        break
      fi
      i=$((i + 1))
    done
    k=$((k + 1))
  done
  if [ -n "$boots" ]; then
    sql="$sql update brainstorm set boot = $(sql_str "$BRAINSTORM_BOOT")
      where space = $(sql_str "$name") and id in ($boots);"
  fi
  if [ -n "$sql" ]; then
    store "$STORE" "begin immediate;$sql commit;" ||
      die "could not record the $BRAINSTORM_WORD chats of $(brainstorm_of "$name") in $STORE."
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
        BS_SAVED+=("${r_title[$i]}")
        l_row+=("$i")
      fi
    fi
    if [ "${r_shown[$i]}" -gt "$most" ]; then
      most=${r_shown[$i]}
      last=$i
    fi
    i=$((i + 1))
  done
  # Then each chat hc would not label, with the lowest numbers free, after
  # every row.
  number=0
  i=0
  while [ "$i" -lt "${#t_id[@]}" ]; do
    number=$(brainstorm_free "$name" "$number") && [ -n "$number" ] ||
      die "could not read the record of the $BRAINSTORM_WORD chats in $STORE."
    BS_IDS+=("${t_id[$i]}")
    BS_TERMS+=("${t_t[$i]}")
    BS_NUMS+=("$number")
    BS_TITLES+=("${t_title[$i]}")
    BS_SAVED+=('')
    l_row+=("$((${#r_id[@]} + i))")
    i=$((i + 1))
  done
  # The chat that shows: the row shown last, while it is listed; or else the
  # first listed after it, or else the last before it; or else, with no row
  # ever shown, the first.
  if [ "${#BS_IDS[@]}" -gt 0 ]; then
    k=0
    if [ "$last" -ge 0 ]; then
      k=$((${#BS_IDS[@]} - 1))
      i=0
      while [ "$i" -lt "${#BS_IDS[@]}" ]; do
        if [ "${l_row[$i]}" -ge "$last" ]; then k=$i; break; fi
        i=$((i + 1))
      done
    fi
    BS_SHOWING=${BS_IDS[$k]}
  fi
}

# --- starting a chat ----------------------------------------------------------

# Get ready to start a chat, once in a run: the harness is on PATH and its
# flags are made, and, as task new does for an agent, the space's folder has
# the links to its repos and is trusted, which a chat meets the moment it
# starts. Neither of those stops for what it notes, such as a repo that is
# not on this machine, which the chat's prompt names anyway, so with --json
# their notes are not said. The Dashboard's folder has no repos of its own,
# so nothing is linked there: it is made, as `ocnus dashboard` makes it, when
# it is not there yet, and trusted, since ocnus made it.
#   brainstorm_prepare <space> <its folder> <1 for --json>
BRAINSTORM_PREPARED=0
brainstorm_prepare() {
  local name=$1 dir=$2 json=$3
  [ "$BRAINSTORM_PREPARED" = 0 ] || return 0
  command -v "$HARNESS" >/dev/null 2>&1 ||
    die "'$HARNESS' is not on your PATH, so there is no harness to start the $BRAINSTORM_WORD chat in. Install it, or set OCNUS_HARNESS to the one you use."
  brainstorm_args "$name" "$dir"
  if [ "$name" = "$BRAINSTORM_DASHBOARD" ]; then
    mkdir -p "$dir" 2>/dev/null ||
      die "could not make the Dashboard's folder, $dir, so the $BRAINSTORM_WORD chat was not started. Check its parent folder, then run this again."
    if [ "$json" = 1 ]; then trust_folder "$dir" >/dev/null 2>&1; else trust_folder "$dir"; fi
  elif [ "$json" = 1 ]; then
    (sync_links "$dir" && trust_space "$name") >/dev/null 2>&1 ||
      die "could not link the repos of space '$name' in $dir/links, so the $BRAINSTORM_WORD chat was not started. Check that folder, then run this again."
  else
    sync_links "$dir"
    trust_space "$name"
  fi
  BRAINSTORM_PREPARED=1
}

# Start the space's chat number n in herdr-core, in a new tab of the space,
# named brainstorm: new, orchestrate: new or admin: new, with a new ID as its chat
# label and, for claude, a new session ID; record it as the chat of its kind
# that shows, and with BRAINSTORM_SHOW_NEW 1, as the chat of the space that
# shows, so that its kind is the pill picked; and list it last in BS_*, with
# no title, since nobody has written to it yet. Given the ID and
# session of a chat the machine's restart ended, it starts that chat again
# instead, with its ID as its chat label and --resume= in place of
# --session-id=, which carries its conversation on, keeping its row, in
# which brainstorm_sync lists it. Either way it leaves the chat's terminal in
# BRAINSTORM_TERM. It runs in the background, as no terminal's child, with no
# --keep, in the human's login shell, which exec hands it over to. When hc
# will not run it, it fails, leaving what hc said in BRAINSTORM_WHY, and in
# BRAINSTORM_HELD 1 when hc said a live terminal holds the chat's name.
#   brainstorm_start <space> <its folder> <n> [<ID> <session to resume>]
BRAINSTORM_WHY='' BRAINSTORM_HELD=0 BRAINSTORM_TERM='' BRAINSTORM_SHOW_NEW=1
brainstorm_start() {
  local name=$1 dir=$2 n=$3 id=${4:-} resume=${5:-} space tab shell out chat number shows=''
  local -a run=()
  BRAINSTORM_WHY='' BRAINSTORM_HELD=0 BRAINSTORM_TERM=''
  if [ -n "$resume" ]; then
    SESSION=$resume
    SESSION_ARGS=("--resume=$resume")
  else
    id=$(new_herdr_id ch) || exit 1
    session_new
  fi
  # A tab of the space, new, named as a new chat is. Each of these says why
  # on its own when it fails.
  space=$(brainstorm_herdr_space "$name" "$dir") || exit 1
  tab=$(new_herdr_id tb) || exit 1
  shell=${SHELL:-/bin/sh}
  run=(run --bg --json --no-parent --name "$(brainstorm_name "$name" "$n")" --cwd "$dir"
    --label "$BRAINSTORM_LABEL=$name" --label "$BRAINSTORM_CHAT_LABEL=$id")
  [ "$BRAINSTORM_KIND" = brainstorm ] || run+=(--label "$BRAINSTORM_KIND_LABEL=$BRAINSTORM_KIND")
  run+=(--label "herdr.space=$space" --label "herdr.tab=$tab" --label "ocnus.tab=$BRAINSTORM_NEW")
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
    die "herdr-core started Chat $n of $(brainstorm_of "$name"), but did not say which terminal it is in. Run this again to find it."
  BRAINSTORM_TERM=$chat
  if [ -n "$resume" ]; then
    number=$(brainstorm_record "$name" "$id" "$n" "$SESSION") && [ -n "$number" ] ||
      die "started Chat $n of $(brainstorm_of "$name") again in terminal $chat, but could not record it in $STORE. Run this again to record it."
    return 0
  fi
  shows=''
  [ "$BRAINSTORM_SHOW_NEW" != 1 ] || shows=show
  number=$(brainstorm_record "$name" "$id" "$n" "$SESSION" $shows) && [ -n "$number" ] ||
    die "started Chat $n of $(brainstorm_of "$name") in terminal $chat, but could not record it in $STORE. Run this again to record it."
  BS_IDS+=("$id")
  BS_TERMS+=("$chat")
  BS_NUMS+=("$number")
  BS_TITLES+=('')
  BS_SAVED+=('')
  BS_NEW+=("$id")
  BS_SHOWING=$id
}

# Start a chat, as brainstorm_start does, with the lowest number free. With
# new, as + asks for it, it is the chat of the space that shows, and its kind
# the pill picked. With plain, as a run starts one where none of its kind
# runs, it is only when its kind was the pill picked as the run began, as
# when the last chat of that kind has just ended: a chat starting by itself
# never moves the pill. When hc will not run it, the record is brought up to
# date again (brainstorm_sync), since hc lets one live terminal hold a name
# and another run may have just started that chat. Then with plain, as a
# plain run starts a chat only where none runs, a chat that runs now is the
# answer. Otherwise, when a live terminal holds the name, the next number
# free is tried, three in all. When hc will not run it for another reason,
# it says what hc said, and exits.
#   brainstorm_new <space> <its folder> <plain|new> <1 for --json>
brainstorm_new() {
  local name=$1 dir=$2 how=$3 json=$4 n=0 tries=0
  BRAINSTORM_SHOW_NEW=1
  [ "$how" = new ] || [ "$BRAINSTORM_PICKED_BEFORE" = "$BRAINSTORM_KIND" ] || BRAINSTORM_SHOW_NEW=0
  brainstorm_prepare "$name" "$dir" "$json"
  while :; do
    n=$(brainstorm_free "$name" "$n") && [ -n "$n" ] ||
      die "could not read the record of the $BRAINSTORM_WORD chats in $STORE."
    brainstorm_start "$name" "$dir" "$n" && return 0
    tries=$((tries + 1))
    brainstorm_sync "$name" "$dir" "$json"
    if [ "$how" = plain ] && [ "$BRAINSTORM_LIVE" -gt 0 ]; then return 0; fi
    [ "$BRAINSTORM_HELD" = 1 ] && [ "$tries" -lt 3 ] ||
      die "could not start the $BRAINSTORM_WORD chat of $(brainstorm_of "$name") in herdr-core${BRAINSTORM_WHY:+: $BRAINSTORM_WHY}"
  done
}

# --- ending a chat ------------------------------------------------------------

# Send the chat in terminal $1 /exit, as hc_send_command would, as a command,
# without HC_TERMINAL_ID, so that Claude Code reads it as /exit and not as
# a message from the terminal this runs in, such as another chat's. It runs
# hc itself and not a shell that runs it, so that $! names the hc that
# waits, and stopping that stops the send. It takes this shell's place
# (exec), so it is only for the background: brainstorm_send_exit <terminal> &
brainstorm_send_exit() {
  without_claude_session
  unset HC_TERMINAL_ID
  if command -v hc >/dev/null 2>&1; then exec hc send "$1" /exit; fi
  exec "$BIN_DIR/hc" send "$1" /exit
}

# End the space's chat with this ID at once and for good, then forget it, so
# that no restart brings it back, and when it is the chat that shows, the
# one beside it shows (brainstorm_drop). It is marked as being closed
# first, so that no run lists or records it again while it ends. An idle
# chat is sent /exit, which puts its session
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
  local name=$1 id=$2 rows rid number closing session boot shown title found='' t why='' n=0 sender='' sent ended=0
  rows=$(brainstorm_rows "$name") || die "could not read the record of the $BRAINSTORM_WORD chats in $STORE."
  while IFS=$BRAINSTORM_SEP read -r rid number closing session boot shown title; do
    if [ "$rid" = "$id" ]; then
      found=$number
      break
    fi
  done <<< "$rows"
  [ -n "$found" ] ||
    die "'$id' is not $(brainstorm_a) of $(brainstorm_of "$name"). Its chats are listed by: $(brainstorm_cmd "$name")"
  BRAINSTORM_CLOSED="Chat $found"
  brainstorm_closing "$name" "$id" 1 || die "could not mark $BRAINSTORM_CLOSED of $(brainstorm_of "$name") as being closed in $STORE."
  if ! t=$(brainstorm_terminal "$id"); then
    brainstorm_closing "$name" "$id" 0 || true
    die "could not ask herdr-core for $BRAINSTORM_CLOSED of $(brainstorm_of "$name"). Check it with: hc server status, then run this again."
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
      die "could not end $BRAINSTORM_CLOSED of $(brainstorm_of "$name"), in terminal $t${why:+: $why}. It is listed again."
    fi
  fi
  brainstorm_drop "$name" "$id" ||
    die "ended $BRAINSTORM_CLOSED of $(brainstorm_of "$name"), but could not forget it in $STORE. Run this again to forget it."
}

# --- what each chat is told ---------------------------------------------------

# The space's repos, for what a chat is told, a line each: the name of the
# repo's folder and its path, naming one the repos file names that is not on
# this machine as such; or, with none, how to add one.
#   brainstorm_repos <space> <its folder>
brainstorm_repos() {
  local repo repos=''
  while IFS= read -r repo; do
    repos+="- ${repo##*/}: $repo"
    is_repo "$repo" || repos+=' (not on this machine)'
    repos+=$'\n'
  done < <(space_repos "$2")
  [ -n "$repos" ] || repos="none yet. Add one with: ocnus space add $1 <path>"
  printf '%s\n' "${repos%$'\n'}"
}

# The space's teams, for what a chat is told: their keys, with a comma
# between, or, with none, that no card can be made in it until one is set,
# and how, with the words given for the space. Dies, saying why, when its
# teams file cannot be read (space_teams).
#   brainstorm_teams <space> <its folder> <the words for the space: this space, or it>
brainstorm_teams() {
  local teams
  teams=$(space_teams "$2") || exit 1
  if [ -n "$teams" ]; then
    printf '%s\n' "${teams//$'\n'/, }"
  else
    printf 'none yet, so no card can be made in %s until one is set, with: ocnus space team %s <team key>\n' "$3" "$1"
  fi
}

# Every space, for what each of the Dashboard's chats is told, in the order
# `space ls` lists them, with a blank line between: its name, its repos
# (brainstorm_repos) and its teams (brainstorm_teams). A space whose teams
# file cannot be read is named all the same, with why its teams are not
# known, so that it keeps no other space from the chat. With no space, how
# to make one.
brainstorm_spaces() {
  local name dir repos teams out=''
  while IFS= read -r name; do
    [ -n "$name" ] || continue
    dir=$(cd -P "$SPACES/$name" 2>/dev/null && pwd) || continue
    repos=$(brainstorm_repos "$name" "$dir")
    case $repos in '- '*) repos=$'\n'$repos ;; *) repos=" $repos" ;; esac
    if ! teams=$(brainstorm_teams "$name" "$dir" it 2>&1); then
      teams="not known, so no card can be made in it until its teams file is put right: ${teams#ocnus: }"
    fi
    case $teams in *.) ;; *) teams+=. ;; esac
    out+="${out:+$'\n\n'}The space \`$name\`."$'\n'"Its repos:$repos"$'\n'"Its Linear teams: $teams"
  done < <(space_names)
  [ -n "$out" ] || out='none yet. Make one with: ocnus space new <name>'
  printf '%s\n' "$out"
}

# The file that says what the chat is told: prompts/brainstorm.md, for an
# Orchestrate chat prompts/orchestrate.md, or for an Admin chat
# prompts/admin.md, and for the Dashboard's chats
# prompts/brainstorm-dashboard.md, prompts/orchestrate-dashboard.md or
# prompts/admin-dashboard.md.
#   brainstorm_prompt_file <space>
brainstorm_prompt_file() {
  if [ "$1" = "$BRAINSTORM_DASHBOARD" ]; then
    case $BRAINSTORM_KIND in
      orchestrate) printf '%s\n' "$ORCHESTRATE_DASHBOARD_PROMPT" ;;
      admin) printf '%s\n' "$ADMIN_DASHBOARD_PROMPT" ;;
      *) printf '%s\n' "$BRAINSTORM_DASHBOARD_PROMPT" ;;
    esac
    return
  fi
  case $BRAINSTORM_KIND in
    orchestrate) printf '%s\n' "$ORCHESTRATE_PROMPT" ;;
    admin) printf '%s\n' "$ADMIN_PROMPT" ;;
    *) printf '%s\n' "$BRAINSTORM_PROMPT" ;;
  esac
}

# What the chat is told: prompts/brainstorm.md, prompts/orchestrate.md or
# prompts/admin.md, by its kind, with the space's name, its repos, each with
# its path, and its teams filled in. A repo the repos file names that is not
# on this machine is named as such. What each of the Dashboard's chats is
# told is prompts/brainstorm-dashboard.md, prompts/orchestrate-dashboard.md
# or prompts/admin-dashboard.md, with every space filled in
# (brainstorm_spaces).
#   brainstorm_prompt <space> <its folder>
brainstorm_prompt() {
  local name=$1 dir=$2 repos teams spaces file
  file=$(brainstorm_prompt_file "$name")
  if [ "$name" = "$BRAINSTORM_DASHBOARD" ]; then
    spaces=$(brainstorm_spaces) || exit 1
    jq -Rrs --arg spaces "$spaces" 'gsub("\\{spaces\\}"; $spaces)' "$file" ||
      die "could not read what the Dashboard's $BRAINSTORM_WORD chat is told, in $file"
    return
  fi
  repos=$(brainstorm_repos "$name" "$dir")
  teams=$(brainstorm_teams "$name" "$dir" 'this space') || exit 1
  # One pass, so that nothing filled in is read for a mark again.
  jq -Rrs --arg space "$name" --arg repos "$repos" --arg teams "$teams" '
    {space: $space, repos: $repos, teams: $teams} as $fill
    | gsub("\\{(?<k>space|repos|teams)\\}"; $fill[.k])' "$file" ||
    die "could not read what the $BRAINSTORM_WORD chat is told, in $file"
}

# The paths of the repos a chat may read: the space's, or, for the
# Dashboard's, every space's, in the order `space ls` lists the spaces, each
# path once, since two spaces may share a repo.
#   brainstorm_repo_paths <space> <its folder>
brainstorm_repo_paths() {
  local name
  if [ "$1" != "$BRAINSTORM_DASHBOARD" ]; then
    space_repos "$2"
    return
  fi
  while IFS= read -r name; do
    [ -z "$name" ] || space_repos "$SPACES/$name"
  done < <(space_names) | awk '!seen[$0]++'
}

# The flags the chat's harness starts with, in BRAINSTORM_ARGS, and env's
# words before it, in AGENT_ENV: claude is told what the chat is, may read
# each of the space's repos that is on this machine, or for the Dashboard's,
# each repo of every space, has none of its tools that change files, nor for
# a Brainstorm chat the commands that manage a card's session, and runs on
# the account billing names, with none of the variables that make an agent.
# An Admin chat is denied nothing, and runs with no permission prompts
# (ADMIN_PERMISSIONS), so that it may change those repos too.
# Its statusLine saves the usage limits as an agent's does, and records no
# cost, since it has no card. Each flag holds its value after an =, as
# profile_args has them, since --add-dir and --disallowedTools take several
# values. Another harness gets no flags and no
# words, and the settings file is not read.
#   brainstorm_args <space> <its folder>
BRAINSTORM_ARGS=()
brainstorm_args() {
  local name=$1 dir=$2 repo prompt file no=$BRAINSTORM_NO_TOOLS
  BRAINSTORM_ARGS=() AGENT_ENV=()
  [ "${HARNESS##*/}" = claude ] || return 0
  settings_check
  file=$(brainstorm_prompt_file "$name")
  [ -f "$file" ] || die "what the $BRAINSTORM_WORD chat is told is missing from $file"
  prompt=$(brainstorm_prompt "$name" "$dir") || exit 1
  BRAINSTORM_ARGS=("--append-system-prompt=$prompt")
  while IFS= read -r repo; do
    if is_repo "$repo"; then BRAINSTORM_ARGS+=("--add-dir=$repo"); fi
  done < <(brainstorm_repo_paths "$name" "$dir")
  case $BRAINSTORM_KIND in
    admin) BRAINSTORM_ARGS+=("$ADMIN_PERMISSIONS") ;;
    orchestrate) BRAINSTORM_ARGS+=("--disallowedTools=$no") ;;
    *) BRAINSTORM_ARGS+=("--disallowedTools=$no,$BRAINSTORM_NO_SESSIONS") ;;
  esac
  account_args "$(usage_status_line)"
  AGENT_ENV+=("${BRAINSTORM_NOT_AGENT[@]}")
  # Each Linear request the chat's commands send is counted as the chat's,
  # by its kind (linear-usage.sh), after env's -u words, as env needs.
  AGENT_ENV+=("OCNUS_CALLER=chat:$BRAINSTORM_KIND")
  BRAINSTORM_ARGS+=("--settings=$ACCOUNT_SETTINGS")
}

# --- the answer ---------------------------------------------------------------

# Whether a terminal's title names its chat: claude runs the chat, and has
# titled it after the chat's topic, so the title is neither empty nor Claude
# Code.
#   brainstorm_topic <title>
brainstorm_topic() {
  [ "${HARNESS##*/}" = claude ] && [ -n "$1" ] && [ "$1" != "$BRAINSTORM_UNTITLED" ]
}

# Print a chat's name, which starts with its kind, brainstorm:, orchestrate:
# or admin:, as no card's agent's tab does: once it has been written to,
# brainstorm: and what it is about, the title Claude Code gives its terminal
# (brainstorm_topic). While the title gives it no name, as Claude Code
# titles a chat it has just started again Claude Code, or hc cannot say more
# of its terminal, it is brainstorm: and the topic's title its row recorded,
# and until it has one, brainstorm: new. A chat another harness runs is
# always brainstorm: new, since its title may be anything, such as a folder.
# An Orchestrate or Admin chat is named the same, with orchestrate: or
# admin: in place of brainstorm:.
#   brainstorm_chat_name <title> [<the title its row recorded>]
brainstorm_chat_name() {
  if brainstorm_topic "$1"; then
    printf '%s: %s\n' "$BRAINSTORM_KIND" "$1"
  elif brainstorm_topic "${2:-}"; then
    printf '%s: %s\n' "$BRAINSTORM_KIND" "$2"
  else
    printf '%s\n' "$BRAINSTORM_NEW"
  fi
}

# Say which chats of this run's kind the space has, from BS_*, in the order
# of their tabs, each by its name (brainstorm_chat_name), and which one
# shows: as one line of JSON with --json, for the brainstorm mod, as
#   {"space":"demo","kind":"brainstorm","picked":"brainstorm","showing":"ch…","chats":[{"id":"ch…","terminal":"t9","name":"brainstorm: new"}]}
# with the kind, picked the kind of the chat shown last in the space, of
# either kind, which is the pill picked, the same in both kinds' answers, or
# else null (brainstorm_picked), showing null
# when no chat is listed, and for the Dashboard's chats "dashboard":true in
# place of the space; or as a line for each chat, with
# its name and terminal, and how to see it, after a line saying what --close
# ended, and then a line naming the one that shows, with its terminal, since
# several chats may have one name, brainstorm: new.
#   brainstorm_say <space> <1 for --json>
brainstorm_say() {
  local name=$1 json=$2 i=0 out='' word shows='' chat whose where='the space' picked=null kind=''
  if [ "$json" = 1 ]; then
    while [ "$i" -lt "${#BS_IDS[@]}" ]; do
      chat=$(brainstorm_chat_name "${BS_TITLES[$i]}" "${BS_SAVED[$i]}")
      out="$out${out:+,}{\"id\":\"$(json_str "${BS_IDS[$i]}")\",\"terminal\":\"$(json_str "${BS_TERMS[$i]}")\""
      out="$out,\"name\":\"$(json_str "$chat")\"}"
      i=$((i + 1))
    done
    shows=null
    [ -z "$BS_SHOWING" ] || shows="\"$(json_str "$BS_SHOWING")\""
    whose="\"space\":\"$(json_str "$name")\""
    [ "$name" != "$BRAINSTORM_DASHBOARD" ] || whose='"dashboard":true'
    kind=$(brainstorm_picked "$name") || kind=''
    [ -z "$kind" ] || picked="\"$(json_str "$kind")\""
    printf '{%s,"kind":"%s","picked":%s,"showing":%s,"chats":[%s]}\n' "$whose" "$BRAINSTORM_KIND" "$picked" "$shows" "$out"
    return
  fi
  [ -z "$BRAINSTORM_CLOSED" ] || say "Closed $BRAINSTORM_CLOSED of $(brainstorm_of "$name")."
  if [ "${#BS_IDS[@]}" = 0 ]; then
    say "No $BRAINSTORM_WORD chat of $(brainstorm_of "$name") can be listed now: herdr-core runs one that is being closed, or that it cannot say more of. Run this again in a few seconds."
    return
  fi
  [ "$name" != "$BRAINSTORM_DASHBOARD" ] || where='the Dashboard'
  say "The $BRAINSTORM_WORD chats of $(brainstorm_of "$name"), each in a tab of $where named after it, which the vibe layout shows as tabs:"
  while [ "$i" -lt "${#BS_IDS[@]}" ]; do
    word=''
    case " ${BS_NEW[*]-} " in *" ${BS_IDS[$i]} "*) word='Started ' ;; esac
    case " ${BS_BACK[*]-} " in *" ${BS_IDS[$i]} "*) word='Brought back ' ;; esac
    chat=$(brainstorm_chat_name "${BS_TITLES[$i]}" "${BS_SAVED[$i]}")
    say "  $word$chat, in terminal ${BS_TERMS[$i]}. To see it here: hc attach ${BS_TERMS[$i]}"
    [ "${BS_IDS[$i]}" != "$BS_SHOWING" ] || shows="$chat, in terminal ${BS_TERMS[$i]}"
    i=$((i + 1))
  done
  [ -z "$shows" ] || say "The one that shows: $shows."
}

# --- the command --------------------------------------------------------------

# Find the space's chats, or start one when none is running, and say which
# terminal each is, and which one shows. --new starts another, --close ends
# one, and --show has one show. Run again while a chat runs, it starts
# nothing, but for a chat the machine's restart ended, which it starts again.
# With --dashboard in the space's place, it does the same for the
# Dashboard's chats, in the Dashboard's folder (dashboard_dir, in
# dashboard.sh). With --json it prints only that line on stdout, so that a
# program never reads words as JSON, and says nothing on the way. When it
# cannot do what it was asked it says why in one line, on stderr, and exits
# non-zero. It acts on the chats of this run's kind (brainstorm_kind),
# Brainstorm's unless cmd_orchestrate or cmd_admin set it, and notes first which kind's
# chat was shown last in the space, so that a chat it starts by itself
# moves no pill (brainstorm_new).
#   ocnus brainstorm <space> [--new | --close <chat> | --show <chat>] [--json]
#   ocnus brainstorm --dashboard [--new | --close <chat> | --show <chat>] [--json]
cmd_brainstorm() {
  local name=${1:-} json=0 action='' chat='' dir whose="The space's" dashboard=0
  [ "$#" -ge 1 ] || die "$BRAINSTORM_USAGE"
  shift
  # Only --dashboard names the Dashboard's chats: its key given as a space's
  # name is no space, which space_dir says.
  if [ "$name" = --dashboard ]; then
    name=$BRAINSTORM_DASHBOARD
    dashboard=1
    whose="The Dashboard's"
  elif [ "$name" = "$BRAINSTORM_DASHBOARD" ]; then
    space_dir "$name" >/dev/null
  fi
  while [ "$#" -gt 0 ]; do
    case $1 in
      --json) json=1 ;;
      --new | --close | --show)
        [ -z "$action" ] || die "$BRAINSTORM_KIND does one of --new, --close and --show at a time. $BRAINSTORM_USAGE"
        action=${1#--}
        if [ "$action" != new ]; then
          [ "$#" -ge 2 ] && [ -n "$2" ] && [ "${2#--}" = "$2" ] ||
            die "which chat? $BRAINSTORM_USAGE. $whose chats, each with its ID, are listed by: $(brainstorm_cmd "$name") --json"
          chat=$2
          shift
        fi ;;
      --dashboard) die "$BRAINSTORM_KIND takes one space, or --dashboard in its place. $BRAINSTORM_USAGE" ;;
      *) die "unknown option for $BRAINSTORM_KIND: $1. $BRAINSTORM_USAGE" ;;
    esac
    shift
  done
  if [ "$dashboard" = 1 ]; then dir=$(dashboard_dir); else dir=$(space_dir "$name"); fi
  command -v jq >/dev/null 2>&1 ||
    die "jq is not installed, and ocnus reads herdr-core's list of terminals with it to find the $BRAINSTORM_WORD chats. Install it, then run this again."
  have_sqlite ||
    die "$SQLITE is not installed, and ocnus keeps its record of the $BRAINSTORM_WORD chats with it. Install it, then run this again."
  # The chats run in herdr-core terminals, with the Herdr app open or not.
  # With --json, nothing but why it stopped goes on stderr.
  if [ "$json" = 1 ]; then core_ready >/dev/null; else core_ready; fi
  brainstorm_ready || die "could not make the record of the $BRAINSTORM_WORD chats in $STORE. It may not be ocnus's store."
  BRAINSTORM_BOOT=$(brainstorm_boot) || BRAINSTORM_BOOT=''
  BRAINSTORM_PICKED_BEFORE=$(brainstorm_picked "$name") ||
    die "could not read the record of the $BRAINSTORM_WORD chats in $STORE."
  [ "$action" != close ] || brainstorm_close "$name" "$chat"
  [ "$action" != show ] || brainstorm_show "$name" "$chat"
  brainstorm_sync "$name" "$dir" "$json"
  if [ "$action" = new ]; then
    brainstorm_new "$name" "$dir" new "$json"
  elif [ "$BRAINSTORM_LIVE" = 0 ]; then
    brainstorm_new "$name" "$dir" plain "$json"
  fi
  brainstorm_say "$name" "$json"
}

# The space's Orchestrate chats: Claude chats of the space's own, beside its
# Brainstorm chats, that say what is stuck in the space and why, and make and
# change cards as a Brainstorm chat does. Each is a chat of the other kind
# `ocnus brainstorm` runs, so this is that command for that kind: the same
# options, the same record, labels and restart, each chat named
# orchestrate: and told prompts/orchestrate.md. With --dashboard in the
# space's place, it does the same for the Dashboard's Orchestrate chats,
# which say what is stuck in every space, each told
# prompts/orchestrate-dashboard.md.
#   ocnus orchestrate <space> [--new | --close <chat> | --show <chat>] [--json]
#   ocnus orchestrate --dashboard [--new | --close <chat> | --show <chat>] [--json]
cmd_orchestrate() {
  brainstorm_kind orchestrate
  cmd_brainstorm "$@"
}

# The space's Admin chats: Claude chats of the space's own, beside its
# Brainstorm and Orchestrate chats, for work outside the card flow, such as
# fixing ocnus itself, setting a machine up and one-off changes. Each has
# every tool and no permission prompts (brainstorm_args), and its prompt has
# it ask the human first before what can't be undone. Each is a chat of the
# third kind `ocnus brainstorm` runs, so this is that command for that kind:
# the same options, the same record, labels and restart, each chat named
# admin: and told prompts/admin.md. With --dashboard in the space's place,
# it does the same for the Dashboard's Admin chats, which may work in every
# space's repos, each told prompts/admin-dashboard.md.
#   ocnus admin <space> [--new | --close <chat> | --show <chat>] [--json]
#   ocnus admin --dashboard [--new | --close <chat> | --show <chat>] [--json]
cmd_admin() {
  brainstorm_kind admin
  cmd_brainstorm "$@"
}
