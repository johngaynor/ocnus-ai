# Tests for the Orchestrate chats: `ocnus orchestrate`, which keeps a space's
# Orchestrate chats with the code that keeps its Brainstorm chats
# (cli/lib/brainstorm.sh), each of the other kind: its name, its labels, its
# record, which kind's pill is picked, and what it is told
# (prompts/orchestrate.md), and with --dashboard the Dashboard's own
# Orchestrate chats, told prompts/orchestrate-dashboard.md. The cases that
# start, name, close and bring back a chat loop over the Admin chats too,
# which `ocnus admin` keeps with the same code, and what is the Admin
# chats' alone is in test/admin.sh. What the brainstorm mod draws of every
# kind is in test/brainstorm.sh. chat_core stands in for hc, and no case
# starts a real claude. Sourced by test/run.sh.

. "${BASH_SOURCE[0]%/*}/shared/chats.sh"

# `orchestrate <space> --json`, which must exit zero, and print one line.
orch_json() { kind_json orchestrate "$1"; }

# `<kind> <space> --json`, for a kind of chat other than Brainstorm,
# orchestrate or admin, which must exit zero, and print one line.
kind_json() {
  local out
  out=$("$E" "$1" "$2" --json 2>"$TMP/err") || fail "$1 $2 --json exited non-zero: $(cat "$TMP/err")"
  printf '%s' "$out"
}

# The terminals named, of those chats set up, labelled as Orchestrate chats,
# as `ocnus orchestrate` labels each it starts: in what hc ls lists and in
# what hc get says of each.
as_orchestrate() { as_kind orchestrate "$@"; }

# The terminals named after the kind $1, of those chats set up, labelled as
# chats of that kind, orchestrate or admin, as `ocnus orchestrate` and
# `ocnus admin` label each they start.
as_kind() {
  local t kind=$1
  shift
  for t in "$@"; do
    jq -c --arg t "$t" --arg kind "$kind" \
      '.terminals |= map(if .address == $t then .labels["ocnus.brainstorm.kind"] = $kind else . end)' \
      "$TMP/hc-ls.json" > "$TMP/hc-ls.next"
    mv "$TMP/hc-ls.next" "$TMP/hc-ls.json"
    if [ -f "$TMP/hc-get-$t.json" ]; then
      jq -c --arg kind "$kind" '.labels["ocnus.brainstorm.kind"] = $kind | .labels["ocnus.tab"] = ($kind + ": new")' \
        "$TMP/hc-get-$t.json" > "$TMP/hc-get-$t.next"
      mv "$TMP/hc-get-$t.next" "$TMP/hc-get-$t.json"
    fi
  done
}

# The word for the kind $1 in what a run says: Orchestrate or Admin.
kind_word() {
  case $1 in
    admin) printf 'Admin\n' ;;
    *) printf 'Orchestrate\n' ;;
  esac
}

# Forget every chat the case has, of every kind, and the Dashboard's folder:
# herdr-core runs no terminal, the record has no row, and every call to hc
# so far is forgotten, so that a case that loops over the kinds starts each
# one as chat_demo left it.
chats_forgotten() {
  rm -rf "$TMP"/hc-get-*.json "$TMP/hc-ls.json" "$TMP/hc-calls.log" "$TMP/hc-run.json" "$TMP/hc-runs.jsonl" \
    "$TMP"/hc-sent-* "$TMP/hc-run-number" "$HOME/.config/ocnus/dashboard"
  [ ! -f "$HOME/.config/ocnus/ocnus.db" ] || sqlite3 "$HOME/.config/ocnus/ocnus.db" 'delete from brainstorm;' 2>/dev/null || true
}

# The record of the chats of space $1 (demo when left out), of both kinds, a
# line each, in the order of their tabs: ID, kind and number, with a |
# between.
kind_rows() {
  sqlite3 "$HOME/.config/ocnus/ocnus.db" \
    "select id, kind, number from brainstorm where space = '${1:-demo}' order by rowid;" 2>&1
}

# What an answer says of the pill: its kind and picked, on one line.
pill_of() { jq -c '[.kind, .picked]' <<< "$1" 2>&1; }

# --- starting the chat ------------------------------------------------------

# A space with a Brainstorm chat running gets an Orchestrate chat of its own
# too: `ocnus orchestrate demo` asks herdr-core for the space's Orchestrate
# chats alone, by their kind's label, and runs one terminal, chat 1 of its
# kind, named orchestrate-demo, in the space's folder, labelled
# ocnus.brainstorm=demo as a Brainstorm chat is, and
# ocnus.brainstorm.kind=orchestrate, and in a new tab named orchestrate: new,
# with neither ocnus.space nor ocnus.card. It is recorded as an Orchestrate
# chat, number 1 beside the Brainstorm chat's 1, and as no pill picked. Its
# answer has its kind, and lists no Brainstorm chat. `ocnus brainstorm demo`
# lists no Orchestrate chat in its turn, and starts none. The words name the
# Orchestrate chats. `ocnus admin demo` does all the same for an Admin chat,
# named admin-demo, labelled ocnus.brainstorm.kind=admin, in a tab named
# admin: new.
case_orchestrate_starts_a_chat_beside_the_brainstorm_chat() {
  chat_demo
  local kind word out id label
  for kind in orchestrate admin; do
    chats_forgotten
    word=$(kind_word "$kind")
    chats t4:demo:live:chA
    chat_json demo >/dev/null
    rm -f "$TMP/hc-calls.log"
    out=$(kind_json "$kind" demo)
    id=$(jq -r '.chats[0].id' <<< "$out" 2>&1)
    grep -Eqx 'ch[0-9a-f]{32}' <<< "$id" &&
      [ "$out" = "{\"space\":\"demo\",\"kind\":\"$kind\",\"picked\":null,\"showing\":\"$id\",\"chats\":[{\"id\":\"$id\",\"terminal\":\"t9\",\"name\":\"$kind: new\"}]}" ] ||
      fail "did not start an $word chat named $kind: new in t9, alone, as the one that shows: $out"
    [ "$(hc_calls | grep -v '^server ' | head -n 1)" = "ls --json --label ocnus.brainstorm=demo --label ocnus.brainstorm.kind=$kind" ] ||
      fail "did not ask herdr-core for the space's $word chats alone: $(hc_calls)"
    [ "$(hc_runs)" = 1 ] || fail "expected one hc run for $kind, got $(hc_runs): $(hc_calls)"
    [ "$(run_opt --name)" = "$kind-demo" ] || fail "the chat is not named $kind-demo: $(hc_run_opts)"
    [ "$(run_opt --cwd)" = "$P/demo" ] || fail "the $word chat is not in the space's folder: $(hc_run_opts)"
    [ "$(hc_run_label ocnus.brainstorm)" = demo ] && [ "$(hc_run_label ocnus.brainstorm.chat)" = "$id" ] &&
      [ "$(hc_run_label ocnus.brainstorm.kind)" = "$kind" ] && [ "$(hc_run_label ocnus.tab)" = "$kind: new" ] &&
      grep -Eqx 'tb[0-9a-f]{32}' <<< "$(hc_run_label herdr.tab)" && [ -n "$(hc_run_label herdr.space)" ] ||
      fail "the chat is not labelled as demo's $word chat, in a new tab named $kind: new: $(hc_run_opts)"
    for label in ocnus.space ocnus.card; do
      [ -z "$(hc_run_label "$label")" ] || fail "the $word chat has the label $label: $(hc_run_opts)"
    done
    [ "$(jq '[.[:index("--")][] | select(. == "--label")] | length' "$TMP/hc-run.json")" = 6 ] ||
      fail "the $word chat has labels besides its own, its kind's and its tab's: $(hc_run_opts)"
    [ "$(kind_rows)" = "chA|brainstorm|1
$id|$kind|1" ] || fail "did not record the chat as $word chat 1 beside Brainstorm chat 1: $(kind_rows)"
    [ "$(sqlite3 "$HOME/.config/ocnus/ocnus.db" "select coalesce(shown, 'none') from brainstorm where id = '$id';" 2>&1)" = none ] ||
      fail "an $word chat that started by itself was recorded as the pill picked"
    # Both run: neither command lists the other's, nor starts one.
    chats t4:demo:live:chA "t9:demo:live:$id"
    as_kind "$kind" t9
    [ "$(listed "$(chat_json demo)")" = '[["chA","t4","brainstorm: new"]]' ] ||
      fail "brainstorm listed an $word chat: $(chat_json demo)"
    [ "$(listed "$(kind_json "$kind" demo)")" = "[[\"$id\",\"t9\",\"$kind: new\"]]" ] ||
      fail "$kind did not list its chat alone: $(kind_json "$kind" demo)"
    [ "$(hc_runs)" = 1 ] || fail "started a chat where one of its kind runs: $(hc_calls)"
    out=$("$E" "$kind" demo 2>&1) || fail "$kind exited non-zero: $out"
    case $out in "The $word chats of 'demo', each in a tab of the space named after it"*"  $kind: new, in terminal t9. To see it here: hc attach t9"*) ;;
      *) fail "did not name the $word chats in the words: $out" ;; esac
  done
}

# An Orchestrate chat is named as a Brainstorm chat is, with orchestrate: in
# place of brainstorm:: orchestrate: new until it has been written to, then
# orchestrate: and its topic, which Claude Code titles its terminal with, and
# which its row records, so it keeps that name while its terminal's title
# gives it none. An Admin chat is named the same, with admin: in place of
# orchestrate:.
case_orchestrate_names_each_chat_by_its_topic() {
  chat_demo
  local kind out
  for kind in orchestrate admin; do
    chats_forgotten
    chats 't4:demo:live:chO:Claude Code' t5:demo:live:chP
    as_kind "$kind" t4 t5
    out=$(kind_json "$kind" demo)
    [ "$(listed "$out")" = "[[\"chO\",\"t4\",\"$kind: new\"],[\"chP\",\"t5\",\"$kind: new\"]]" ] ||
      fail "did not name the chats nobody has written to $kind: new: $out"
    chats "t4:demo:live:chO:What is stuck" t5:demo:live:chP
    as_kind "$kind" t4 t5
    out=$(kind_json "$kind" demo)
    [ "$(listed "$out")" = "[[\"chO\",\"t4\",\"$kind: What is stuck\"],[\"chP\",\"t5\",\"$kind: new\"]]" ] ||
      fail "did not name chat 1 $kind: and its topic: $out"
    chats "t4:demo:live:chO:Claude Code" t5:demo:live:chP
    as_kind "$kind" t4 t5
    [ "$(listed "$(kind_json "$kind" demo)" | jq -c '.[0]')" = "[\"chO\",\"t4\",\"$kind: What is stuck\"]" ] ||
      fail "did not name the $kind chat after the topic its row recorded: $(kind_json "$kind" demo)"
    [ "$(hc_runs)" = 0 ] || fail "started a $kind chat with two running: $(hc_calls)"
  done
}

# A live terminal of the space that hc cannot say more of is a chat of the
# kind it is listed as: `ocnus brainstorm` asks herdr-core whether it is an
# Orchestrate chat or an Admin chat, and leaves it out when it is, so it
# neither lists it nor takes it for a Brainstorm chat that runs, and starts
# one; while `ocnus orchestrate`, or `ocnus admin` for an Admin chat, lists
# it as its own, with the row it may be.
case_orchestrate_keeps_a_chat_hc_cannot_say_more_of_apart() {
  chat_demo
  local kind word out
  for kind in orchestrate admin; do
    chats_forgotten
    word=$(kind_word "$kind")
    chats t5:demo:live:chO
    as_kind "$kind" t5
    kind_json "$kind" demo >/dev/null
    rm "$TMP/hc-get-t5.json"
    out=$(chat_json demo)
    [ "$(listed "$out" | jq -c 'map(.[1:])')" = '[["t9","brainstorm: new"]]' ] ||
      fail "brainstorm took an $word chat hc cannot say more of for its own: $out"
    [ "$(hc_runs)" = 1 ] || fail "did not start a Brainstorm chat beside the $word chat: $(hc_calls)"
    grep -qx "ls --json --label ocnus.brainstorm=demo --label ocnus.brainstorm.kind=$kind" <<< "$(hc_calls)" ||
      fail "did not ask herdr-core which chats are $word chats: $(hc_calls)"
    out=$(kind_json "$kind" demo)
    [ "$(listed "$out")" = "[[\"chO\",\"t5\",\"$kind: new\"]]" ] || fail "$kind did not list its chat hc cannot say more of: $out"
    [ "$(kind_rows | grep -c "|$kind|")" = 1 ] || fail "forgot the $word chat hc cannot say more of: $(kind_rows)"
  done
}

# --- several chats ----------------------------------------------------------

# --new starts another Orchestrate chat, chat 2 of its kind, named
# orchestrate-demo-2, which is listed last, shows, and picks its pill. --close
# ends one, as for a Brainstorm chat, and refuses a Brainstorm chat, as
# `ocnus brainstorm` refuses an Orchestrate chat, each changing nothing.
# Closing the last starts a new chat 1 in its place, which keeps the pill
# picked when it was: when the Brainstorm pill was picked, it still is.
# `ocnus admin` does all the same for the Admin chats.
case_orchestrate_new_and_close() {
  chat_demo
  stub_sleep
  local kind word out id
  for kind in orchestrate admin; do
    chats_forgotten
    word=$(kind_word "$kind")
    chats t4:demo:live:chA t5:demo:live:chO
    as_kind "$kind" t5
    chat_doing t5 working
    kind_json "$kind" demo >/dev/null
    chat_json demo >/dev/null
    out=$("$E" "$kind" demo --new --json 2>"$TMP/err") || fail "$kind --new exited non-zero: $(cat "$TMP/err")"
    id=$(jq -r '.chats[1].id' <<< "$out")
    [ "$(listed "$out" | jq -c 'map(.[1:])')" = "[[\"t5\",\"$kind: new\"],[\"t9\",\"$kind: new\"]]" ] &&
      [ "$(jq -r .showing <<< "$out")" = "$id" ] && [ "$(pill_of "$out")" = "[\"$kind\",\"$kind\"]" ] ||
      fail "did not list the new $word chat last, showing, with its pill picked: $out"
    [ "$(run_opt --name)" = "$kind-demo-2" ] && [ "$(hc_run_label ocnus.brainstorm.kind)" = "$kind" ] ||
      fail "the new chat is not $word chat 2: $(hc_run_opts)"
    [ "$(pill_of "$(chat_json demo)")" = "[\"brainstorm\",\"$kind\"]" ] ||
      fail "brainstorm's answer does not say the $word pill is picked: $(chat_json demo)"
    # Each refuses the other's chat.
    rm -f "$TMP/hc-calls.log" "$TMP/hc-run.json"
    "$E" "$kind" demo --close chA --json >"$TMP/out" 2>"$TMP/err" && fail "$kind closed a Brainstorm chat"
    said_why "'chA' is not an $word chat of 'demo'. Its chats are listed by: ocnus $kind demo" "--close of a Brainstorm chat"
    "$E" "$kind" demo --show chA --json >"$TMP/out" 2>"$TMP/err" && fail "$kind showed a Brainstorm chat"
    said_why "'chA' is not an $word chat of 'demo'" "--show of a Brainstorm chat"
    "$E" brainstorm demo --close chO --json >"$TMP/out" 2>"$TMP/err" && fail "brainstorm closed an $word chat"
    said_why "'chO' is not a Brainstorm chat of 'demo'. Its chats are listed by: ocnus brainstorm demo" "--close of an $word chat"
    ! grep -Eq '^(kill|send) ' <<< "$(hc_calls)" || fail "ended a chat it was refused: $(hc_calls)"
    # --close ends one.
    chats t4:demo:live:chA t5:demo:live:chO "t9:demo:live:$id"
    as_kind "$kind" t5 t9
    chat_doing t9 working
    out=$("$E" "$kind" demo --close "$id" --json 2>"$TMP/err") || fail "$kind --close exited non-zero: $(cat "$TMP/err")"
    grep -qx 'kill t9' <<< "$(hc_calls)" || fail "did not end the $word chat it closed: $(hc_calls)"
    [ "$(listed "$out")" = "[[\"chO\",\"t5\",\"$kind: new\"]]" ] && [ "$(pill_of "$out")" = "[\"$kind\",\"$kind\"]" ] ||
      fail "did not answer with the $word chat left, showing, with its pill still picked: $out"
    # Closing the last starts a new one, and the pill stays.
    chats t4:demo:live:chA t5:demo:live:chO
    as_kind "$kind" t5
    chat_doing t5 working
    out=$("$E" "$kind" demo --close chO --json 2>"$TMP/err") || fail "$kind --close exited non-zero: $(cat "$TMP/err")"
    [ "$(listed "$out" | jq -c 'map(.[1:])')" = "[[\"t9\",\"$kind: new\"]]" ] && [ "$(pill_of "$out")" = "[\"$kind\",\"$kind\"]" ] ||
      fail "closing the last $word chat did not start a new one, with its pill still picked: $out"
    [ "$(run_opt --name)" = "$kind-demo" ] || fail "the new chat is not $word chat 1: $(hc_run_opts)"
    [ "$(pill_of "$(chat_json demo)")" = "[\"brainstorm\",\"$kind\"]" ] ||
      fail "brainstorm's answer does not say the $word pill is picked: $(chat_json demo)"
    # With the Brainstorm pill picked, closing the last chat of the kind leaves it so.
    id=$(jq -r '.chats[0].id' <<< "$out")
    "$E" brainstorm demo --show chA --json >/dev/null 2>"$TMP/err" || fail "brainstorm --show exited non-zero: $(cat "$TMP/err")"
    chats t4:demo:live:chA "t9:demo:live:$id"
    as_kind "$kind" t9
    chat_doing t9 working
    out=$("$E" "$kind" demo --close "$id" --json 2>"$TMP/err") || fail "$kind --close exited non-zero: $(cat "$TMP/err")"
    [ "$(listed "$out" | jq -c 'map(.[1:])')" = "[[\"t9\",\"$kind: new\"]]" ] && [ "$(pill_of "$out")" = "[\"$kind\",\"brainstorm\"]" ] ||
      fail "closing the last $word chat with the Brainstorm pill picked moved the pill: $out"
    [ "$(pill_of "$(chat_json demo)")" = '["brainstorm","brainstorm"]' ] || fail "the Brainstorm pill is no longer picked: $(chat_json demo)"
  done
}

# --- which pill is picked ---------------------------------------------------

# Which kind's pill is picked is the kind of the chat shown last in the
# space: --show on an Orchestrate chat picks Orchestrate, which both kinds'
# answers say with "picked":"orchestrate", and --show on a Brainstorm chat
# picks Brainstorm back, which both say with "picked":"brainstorm". Each
# kind's own chat that shows stays its own. A chat that ends, by /exit or
# with its tab closed, leaves the pill where it was, though its kind is
# picked: the one beside it shows. With no chat shown yet, no pill is.
case_orchestrate_show_picks_its_pill() {
  chat_demo
  chats t4:demo:live:chA t5:demo:live:chB t6:demo:live:chO t7:demo:live:chP
  as_orchestrate t6 t7
  local out
  [ "$(pill_of "$(chat_json demo)")" = '["brainstorm",null]' ] && [ "$(pill_of "$(orch_json demo)")" = '["orchestrate",null]' ] ||
    fail "a pill is picked with no chat shown yet: $(chat_json demo) $(orch_json demo)"
  "$E" brainstorm demo --show chB --json >/dev/null 2>"$TMP/err" || fail "brainstorm --show exited non-zero: $(cat "$TMP/err")"
  out=$("$E" orchestrate demo --show chP --json 2>"$TMP/err") || fail "orchestrate --show exited non-zero: $(cat "$TMP/err")"
  [ "$(pill_of "$out")" = '["orchestrate","orchestrate"]' ] && [ "$(jq -r .showing <<< "$out")" = chP ] ||
    fail "--show on an Orchestrate chat did not pick its pill and show it: $out"
  [ "$(pill_of "$(chat_json demo)")" = '["brainstorm","orchestrate"]' ] && [ "$(showing demo)" = chB ] ||
    fail "brainstorm's answer does not say the Orchestrate pill is picked, with its own chat showing: $(chat_json demo)"
  # The Orchestrate chat that shows ends: the one beside it shows, and the
  # pill stays.
  chats t4:demo:live:chA t5:demo:live:chB t6:demo:live:chO
  as_orchestrate t6
  out=$(orch_json demo)
  [ "$(pill_of "$out")" = '["orchestrate","orchestrate"]' ] && [ "$(jq -r .showing <<< "$out")" = chO ] ||
    fail "once the chat that showed ended, the one beside it does not show with the pill still picked: $out"
  out=$("$E" brainstorm demo --show chA --json 2>"$TMP/err") || fail "brainstorm --show exited non-zero: $(cat "$TMP/err")"
  [ "$(pill_of "$out")" = '["brainstorm","brainstorm"]' ] || fail "--show on a Brainstorm chat did not pick its pill: $out"
  [ "$(pill_of "$(orch_json demo)")" = '["orchestrate","brainstorm"]' ] && [ "$(jq -r .showing <<< "$(orch_json demo)")" = chO ] ||
    fail "orchestrate's answer does not say the Brainstorm pill is picked, with its own chat showing: $(orch_json demo)"
  # An Orchestrate chat ends while the Brainstorm pill is picked: it stays.
  chats t4:demo:live:chA t5:demo:live:chB
  out=$(orch_json demo)
  [ "$(pill_of "$out")" = '["orchestrate","brainstorm"]' ] && [ "$(pill_of "$(chat_json demo)")" = '["brainstorm","brainstorm"]' ] ||
    fail "an Orchestrate chat that ended, and the one started in its place, moved the pill: $out"
}

# --- the record -------------------------------------------------------------

# A record made before there were kinds, whose numbers are each space's own,
# is made again on first use with a kind for each row, Brainstorm's, and
# numbers that are each kind's own: each row stays where it was, with its
# number, session, boot, title and showing, and the space's Orchestrate chat
# 1 is recorded beside its Brainstorm chat 1.
case_orchestrate_rebuilds_a_record_made_before_kinds() {
  chat_demo
  local db=$HOME/.config/ocnus/ocnus.db out
  "$E" task log demo >/dev/null 2>&1 || true
  sqlite3 "$db" "create table brainstorm (
      id text primary key, space text not null, number integer not null,
      session text, at text not null, closing integer not null default 0,
      boot text, title text, shown integer, unique (space, number));
    insert into brainstorm (id, space, number, session, at, boot, title, shown) values
      ('chB', 'demo', 2, 'sB', '2026-12-01T10:00:00Z', 'boot-1', 'Orders export', 3),
      ('chA', 'demo', 1, 'sA', '2026-12-01T09:00:00Z', 'boot-1', null, 1),
      ('chX', 'other', 1, null, '2026-12-01T09:30:00Z', null, null, null);" ||
    fail "could not make a record as it was before kinds"
  chats t4:demo:live:chB t5:demo:live:chA
  out=$(orch_json demo)
  [ "$(listed "$out" | jq -c 'map(.[1:])')" = '[["t9","orchestrate: new"]]' ] || fail "did not start an Orchestrate chat: $out"
  [ "$(sqlite3 "$db" "select id, space, kind, number, session, at, boot, coalesce(title, '-'), coalesce(shown, '-') from brainstorm
      where kind = 'brainstorm' order by rowid;" 2>&1)" = 'chB|demo|brainstorm|2|sB|2026-12-01T10:00:00Z|boot-1|Orders export|3
chA|demo|brainstorm|1|sA|2026-12-01T09:00:00Z|boot-1|-|1
chX|other|brainstorm|1||2026-12-01T09:30:00Z||-|-' ] || fail "did not keep each row, in its place, as a Brainstorm chat's: $(sqlite3 "$db" 'select * from brainstorm;')"
  [ "$(kind_rows | grep '|orchestrate|' | cut -d '|' -f 2,3)" = 'orchestrate|1' ] ||
    fail "did not record Orchestrate chat 1 beside Brainstorm chat 1: $(kind_rows)"
  grep -qF 'unique (space, kind, number)' <<< "$(sqlite3 "$db" "select sql from sqlite_master where name = 'brainstorm';" | tr -s ' \n' ' ')" ||
    fail "the record's numbers are not each kind's own: $(sqlite3 "$db" "select sql from sqlite_master where name = 'brainstorm';")"
  [ "$(listed "$(chat_json demo)")" = '[["chB","t4","brainstorm: Orders export"],["chA","t5","brainstorm: new"]]' ] &&
    [ "$(showing demo)" = chB ] || fail "the Brainstorm chats are not as they were: $(chat_json demo)"
  [ "$(sqlite3 "$db" "select count(*) from sqlite_master where name like 'brainstorm%' and type = 'table';")" = 1 ] ||
    fail "left a table behind: $(sqlite3 "$db" "select name from sqlite_master;")"
}

# --- after a restart --------------------------------------------------------

# A restart of the machine brings back each Orchestrate chat that ran, as it
# does each Brainstorm chat: under its own name in herdr-core, its chat label
# and its kind's label, carrying its conversation on with --resume=, with its
# name and the same chat showing, and with the pill as it was. It brings back
# each Admin chat the same way.
case_orchestrate_brings_back_each_chat_after_a_restart() {
  chat_demo
  hc_numbers_runs
  local kind out got
  for kind in orchestrate admin; do
    chats_forgotten
    echo boot-1 > "$TMP/boot"
    chats t4:demo:live:chA 't5:demo:live:chO:What is stuck' t6:demo:live:chP
    as_kind "$kind" t5 t6
    chat_json demo >/dev/null
    kind_json "$kind" demo >/dev/null
    chat_session chA sA kept
    chat_session chO sO kept
    chat_session chP sP kept
    "$E" "$kind" demo --show chP --json >/dev/null 2>"$TMP/err" || fail "$kind --show exited non-zero: $(cat "$TMP/err")"
    restart
    rm -f "$TMP/hc-runs.jsonl"
    out=$(kind_json "$kind" demo)
    [ "$out" = "{\"space\":\"demo\",\"kind\":\"$kind\",\"picked\":\"$kind\",\"showing\":\"chP\",\"chats\":[{\"id\":\"chO\",\"terminal\":\"t11\",\"name\":\"$kind: What is stuck\"},{\"id\":\"chP\",\"terminal\":\"t12\",\"name\":\"$kind: new\"}]}" ] ||
      fail "did not bring back the two $kind chats, in order, with their names, chat 2 showing and the pill picked: $out"
    got=$(jq -c '.[:index("--")] as $o | .[(index("--") + 1):] as $c
      | [$o[($o | index("--name")) + 1], ($o | map(select(startswith("ocnus.brainstorm."))) ),
        ($c | map(select(startswith("--resume=") or startswith("--session-id="))))]' "$TMP/hc-runs.jsonl" 2>&1)
    [ "$got" = "[\"$kind-demo\",[\"ocnus.brainstorm.chat=chO\",\"ocnus.brainstorm.kind=$kind\"],[\"--resume=sO\"]]
[\"$kind-demo-2\",[\"ocnus.brainstorm.chat=chP\",\"ocnus.brainstorm.kind=$kind\"],[\"--resume=sP\"]]" ] ||
      fail "did not start each $kind chat again under its name and labels, carrying its session on: $got"
    out=$(chat_json demo)
    [ "$(listed "$out" | jq -c 'map(.[:1])')" = '[["chA"]]' ] && [ "$(pill_of "$out")" = "[\"brainstorm\",\"$kind\"]" ] ||
      fail "did not bring back the Brainstorm chat, with the pill left as it was, beside the $kind chats: $out"
  done
}

# --- what the chat is told --------------------------------------------------

# claude is told prompts/orchestrate.md, with the space's name, its repos and
# its teams filled in, may read each repo that is on this machine, has none
# of its tools that change files, and runs on the account billing names, as
# a Brainstorm chat does. Unlike a Brainstorm chat, it may run the commands
# that manage a card's session: only the tools that change files are denied.
# An Admin chat is told prompts/admin.md, filled in the same way, may work
# in the same repos, and is denied no tool: it starts with
# --permission-mode=bypassPermissions in --disallowedTools' place, so that
# no permission prompt shows.
case_orchestrate_tells_the_chat_its_space() {
  chat_demo
  local kind word flag prompt want
  local -a wants=()
  for kind in orchestrate admin; do
    rm -f "$TMP/hc-run.json"
    word=$(kind_word "$kind")
    SHELL=/bin/zsh "$E" "$kind" demo --json >/dev/null 2>"$TMP/err" ||
      { fail "$kind exited non-zero: $(cat "$TMP/err")"; continue; }
    prompt=$(chat_prompt)
    [ -n "$prompt" ] || { fail "the $word chat's claude was given no --append-system-prompt=: $(hc_run_argv)"; continue; }
    wants=("$word chat of the ocnus space \`demo\`" "- api: $HOME/Dev/api" "- gone: $HOME/Dev/gone (not on this machine)" \
      "The space's Linear teams: ABC.")
    flag=--permission-mode=bypassPermissions
    if [ "$kind" = orchestrate ]; then
      wants+=('ocnus task log demo' 'ocnus task asks demo' "ocnus linear new demo 'Export orders as CSV'")
      flag=--disallowedTools=Edit,Write,NotebookEdit
    fi
    for want in "${wants[@]}"; do
      case $prompt in *"$want"*) ;; *) fail "the $word chat's prompt does not have '$want': $prompt" ;; esac
    done
    case $prompt in *'{space}'* | *'{repos}'* | *'{teams}'*) fail "the $word chat's prompt has a mark not filled in: $prompt" ;; esac
    want=$(jq -cn --arg prompt "--append-system-prompt=$prompt" --arg api "--add-dir=$HOME/Dev/api" \
      --arg web "--add-dir=$HOME/Dev/web" --arg flag "$flag" --arg caller "OCNUS_CALLER=chat:$kind" \
      --arg set "--settings={\"statusLine\":{\"type\":\"command\",\"command\":\"$(CHAT_LINE | sed 's/"/\\"/g')\"}}" '
      ["/bin/zsh", "-lic", "exec \"$@\"", "/bin/zsh", "env", "-u", "ANTHROPIC_API_KEY", "-u", "ANTHROPIC_AUTH_TOKEN",
       "-u", "CLAUDE_CODE_AGENT", "-u", "OCNUS_CARD", "-u", "OCNUS_SPACE", $caller, "claude", $prompt, $api, $web, $flag, $set]')
    [ "$(hc_run_argv)" = "$want" ] || fail "the $word chat's command is not as wanted: $(hc_run_argv)"
  done
}

# The prompt says what the chat is: the space's Orchestrate chat, which says
# what is stuck and why, from `ocnus task log` and `ocnus task asks`, and the
# open pull requests the merge questions list, naming each card that waits
# on the human, has failed, has no agent running or has a pull request in
# conflict; which reads the repos and never changes them; which is not a
# card's agent; and which makes and changes cards as a Brainstorm chat does,
# with `ocnus linear new`, `ocnus linear type` and `ocnus linear edit`, only
# when the human asks. How it starts a card, closes or resumes its session
# and answers its agent is case_orchestrate_prompts_run_sessions_and_answer's
# to check.
case_orchestrate_prompt_says_what_the_chat_is() {
  local f=$ROOT/prompts/orchestrate.md text want
  [ -f "$f" ] || { fail "there is no prompts/orchestrate.md"; return; }
  text=$(tr '\n' ' ' < "$f")
  for want in 'Orchestrate chat of the ocnus space `{space}`' 'tell them what is stuck and why' '{repos}' \
      'Never change them' 'no commits' "The space's Linear teams: {teams}" "You are not a card's agent" \
      'you record no hand-off with `ocnus task handoff`' 'you run no `sdlc-` skill' \
      'you never run `ocnus task start` or any step of the build phase' \
      'read the space as it is now, every time' 'ocnus task log {space}' 'ocnus task asks {space}' \
      '`pull requests:` line' 'ocnus pr view <link> --json' 'its `conflict` is `true`' \
      'a card that waits on the human' 'a card that has failed' 'a card with no agent running' \
      'a card with a pull request in conflict' \
      'Make a card only when the human asks for one' 'ocnus linear new {space}' '--team <key>' \
      'Change a card only when the human asks, and only a card they name' 'ocnus linear read <card ID>' \
      'ocnus linear type <card ID> ' 'ocnus linear edit <card ID> --title ' \
      'the command keeps the sections as they are' 'try no other way to change the card: no Linear tools' \
      '`ocnus space ls` and `ocnus space team {space}`'; do
    case $text in *"$want"*) ;; *) fail "prompts/orchestrate.md does not say '$want'" ;; esac
  done
}

# --- the Dashboard's chats --------------------------------------------------

# The Dashboard has Orchestrate chats of its own, as it has Brainstorm chats:
# `orchestrate --dashboard` asks herdr-core for its Orchestrate chats alone,
# and starts one when none runs, chat 1 of its kind, named
# orchestrate-_dashboard in herdr-core, labelled ocnus.brainstorm=_dashboard
# and ocnus.brainstorm.kind=orchestrate, in the Dashboard's folder, which it
# makes, and in a new tab, named orchestrate: new, of the open Herdr space at
# that folder, with neither ocnus.space nor ocnus.card; and none when one
# runs. --new starts another, which shows and picks its pill, and --close
# ends one. Its answer has "dashboard":true in place of a space, and its
# words say whose chats they are. The Dashboard has Admin chats of its own
# the same way, which `admin --dashboard` runs, named admin-_dashboard.
case_orchestrate_dashboard_has_chats_of_its_own() {
  chat_demo
  dashboard_open
  local kind word dash=$HOME/.config/ocnus/dashboard out first second label
  for kind in orchestrate admin; do
    chats_forgotten
    word=$(kind_word "$kind")
    [ ! -e "$dash" ] || fail "the Dashboard's folder is there before anything made it"
    out=$(kind_json "$kind" --dashboard)
    first=$(jq -r '.chats[0].id' <<< "$out" 2>&1)
    grep -Eqx 'ch[0-9a-f]{32}' <<< "$first" &&
      [ "$out" = "{\"dashboard\":true,\"kind\":\"$kind\",\"picked\":null,\"showing\":\"$first\",\"chats\":[{\"id\":\"$first\",\"terminal\":\"t9\",\"name\":\"$kind: new\"}]}" ] ||
      fail "did not start an $word chat of the Dashboard's named $kind: new in t9, alone, as the one that shows: $out"
    [ "$(hc_calls | grep -v '^server ' | head -n 1)" = "ls --json --label ocnus.brainstorm=_dashboard --label ocnus.brainstorm.kind=$kind" ] ||
      fail "did not ask herdr-core for the Dashboard's $word chats alone: $(hc_calls)"
    [ "$(hc_runs)" = 1 ] || fail "expected one hc run for $kind, got $(hc_runs): $(hc_calls)"
    [ -d "$dash" ] || fail "did not make the Dashboard's folder for its $word chat"
    [ "$(run_opt --cwd)" = "$dash" ] || fail "the $word chat is not in the Dashboard's folder: $(hc_run_opts)"
    [ "$(run_opt --name)" = "$kind-_dashboard" ] || fail "the chat is not named $kind-_dashboard: $(hc_run_opts)"
    [ "$(hc_run_label ocnus.brainstorm)" = _dashboard ] && [ "$(hc_run_label ocnus.brainstorm.chat)" = "$first" ] &&
      [ "$(hc_run_label ocnus.brainstorm.kind)" = "$kind" ] ||
      fail "the chat is not labelled as the Dashboard's $word chat: $(hc_run_opts)"
    [ "$(hc_run_label herdr.space)" = sp-dash ] || fail "the $word chat is not in a tab of the Dashboard's Herdr space: $(hc_run_opts)"
    [ "$(hc_run_label ocnus.tab)" = "$kind: new" ] && grep -Eqx 'tb[0-9a-f]{32}' <<< "$(hc_run_label herdr.tab)" ||
      fail "the chat is not in a new tab named $kind: new: $(hc_run_opts)"
    for label in ocnus.space ocnus.card; do
      [ -z "$(hc_run_label "$label")" ] || fail "the $word chat has the label $label: $(hc_run_opts)"
    done
    [ "$(kind_rows _dashboard)" = "$first|$kind|1" ] ||
      fail "did not record the chat as the Dashboard's $word chat 1: $(kind_rows _dashboard)"
    # A chat runs: none is started.
    chats "t9:_dashboard:live:$first"
    as_kind "$kind" t9
    out=$(kind_json "$kind" --dashboard)
    [ "$(listed "$out")" = "[[\"$first\",\"t9\",\"$kind: new\"]]" ] || fail "did not find the $word chat that runs: $out"
    [ "$(hc_runs)" = 1 ] || fail "started a second $word chat while one runs: $(hc_calls)"
    # --new starts another, which shows and picks its pill.
    out=$("$E" "$kind" --dashboard --new --json 2>"$TMP/err") || fail "$kind --dashboard --new exited non-zero: $(cat "$TMP/err")"
    [ "$(hc_runs)" = 2 ] || fail "--new did not start one $word chat: $(hc_calls)"
    [ "$(run_opt --name)" = "$kind-_dashboard-2" ] && [ "$(hc_run_label ocnus.brainstorm.kind)" = "$kind" ] ||
      fail "the new chat is not the Dashboard's $word chat 2: $(hc_run_opts)"
    second=$(jq -r '.chats[1].id' <<< "$out")
    [ "$(jq -c '[.dashboard, [.chats[].id] == ["'"$first"'", "'"$second"'"], .showing == "'"$second"'"]' <<< "$out" 2>&1)" = '[true,true,true]' ] &&
      [ "$(pill_of "$out")" = "[\"$kind\",\"$kind\"]" ] ||
      fail "did not list the new $word chat last, showing, with its pill picked: $out"
    # --close ends one, for good.
    chats "t9:_dashboard:live:$first" "t10:_dashboard:live:$second"
    as_kind "$kind" t9 t10
    out=$("$E" "$kind" --dashboard --close "$second" --json 2>"$TMP/err") ||
      fail "$kind --dashboard --close exited non-zero: $(cat "$TMP/err")"
    grep -qx 'kill t10' <<< "$(hc_calls)" || fail "did not end the $word chat it closed: $(hc_calls)"
    [ "$(listed "$out" | jq -c 'map(.[:2])')" = "[[\"$first\",\"t9\"]]" ] || fail "did not answer with the $word chat left: $out"
    [ "$(kind_rows _dashboard | cut -d '|' -f 1)" = "$first" ] || fail "did not forget the $word chat it closed: $(kind_rows _dashboard)"
    # The words.
    out=$("$E" "$kind" --dashboard 2>&1) || fail "$kind --dashboard exited non-zero: $out"
    case $out in "The $word chats of the Dashboard, each in a tab of the Dashboard named after it, which the vibe layout shows as tabs:"*"$kind: new, in terminal t9"*"The one that shows: $kind: new, in terminal t9.") ;;
      *) fail "did not say which $word chats are the Dashboard's: $out" ;; esac
  done
}

# The Dashboard's Orchestrate chats are no space's, and not its Brainstorm
# chats: `orchestrate --dashboard` lists none of demo's chats, of either
# kind, nor the Dashboard's Brainstorm chat, and starts none while only those
# run, and none of `orchestrate demo`, `brainstorm demo` and
# `brainstorm --dashboard` lists one of its. --show picks the Dashboard's Orchestrate pill, which both of the
# Dashboard's answers say, and leaves demo's pill where it was. None of the
# three closes or shows a chat of another's, and each refusal changes
# nothing.
case_orchestrate_keeps_the_dashboards_chats_apart() {
  chat_demo
  chats t4:demo:live:chA t5:demo:live:chO t6:_dashboard:live:chD t7:_dashboard:live:chE
  as_orchestrate t5 t7
  local out
  out=$(orch_json --dashboard)
  [ "$out" = '{"dashboard":true,"kind":"orchestrate","picked":null,"showing":"chE","chats":[{"id":"chE","terminal":"t7","name":"orchestrate: new"}]}' ] ||
    fail "orchestrate --dashboard did not list its own chat alone: $out"
  [ "$(listed "$(chat_json --dashboard)")" = '[["chD","t6","brainstorm: new"]]' ] ||
    fail "brainstorm --dashboard did not list its own chat alone: $(chat_json --dashboard)"
  [ "$(listed "$(orch_json demo)")" = '[["chO","t5","orchestrate: new"]]' ] ||
    fail "orchestrate demo did not list its own chat alone: $(orch_json demo)"
  [ "$(listed "$(chat_json demo)")" = '[["chA","t4","brainstorm: new"]]' ] ||
    fail "brainstorm demo did not list its own chat alone: $(chat_json demo)"
  [ "$(hc_runs)" = 0 ] || fail "started a chat where one of its kind runs: $(hc_calls)"
  # demo's Brainstorm pill is picked, then the Dashboard's Orchestrate pill.
  "$E" brainstorm demo --show chA --json >/dev/null 2>"$TMP/err" || fail "brainstorm demo --show exited non-zero: $(cat "$TMP/err")"
  "$E" brainstorm --dashboard --show chD --json >/dev/null 2>"$TMP/err" ||
    fail "brainstorm --dashboard --show exited non-zero: $(cat "$TMP/err")"
  out=$("$E" orchestrate --dashboard --show chE --json 2>"$TMP/err") ||
    fail "orchestrate --dashboard --show exited non-zero: $(cat "$TMP/err")"
  [ "$(pill_of "$out")" = '["orchestrate","orchestrate"]' ] && [ "$(jq -r .showing <<< "$out")" = chE ] ||
    fail "--show on the Dashboard's Orchestrate chat did not pick its pill and show it: $out"
  out=$(chat_json --dashboard)
  [ "$(pill_of "$out")" = '["brainstorm","orchestrate"]' ] && [ "$(jq -r .showing <<< "$out")" = chD ] ||
    fail "brainstorm --dashboard does not say the Orchestrate pill is picked, with its own chat showing: $out"
  [ "$(pill_of "$(chat_json demo)")" = '["brainstorm","brainstorm"]' ] && [ "$(showing demo)" = chA ] ||
    fail "the Dashboard's pill moved demo's: $(chat_json demo)"
  [ "$(kind_rows _dashboard | sort)" = 'chD|brainstorm|1
chE|orchestrate|1' ] || fail "did not record the Dashboard's chats, each as chat 1 of its kind: $(kind_rows _dashboard)"
  [ "$(kind_rows | sort)" = 'chA|brainstorm|1
chO|orchestrate|1' ] || fail "the Dashboard's chats changed demo's record: $(kind_rows)"
  # None closes or shows another's.
  rm -f "$TMP/hc-calls.log" "$TMP/hc-run.json"
  "$E" orchestrate --dashboard --close chO --json >"$TMP/out" 2>"$TMP/err" && fail "the Dashboard closed demo's Orchestrate chat"
  said_why "'chO' is not an Orchestrate chat of the Dashboard. Its chats are listed by: ocnus orchestrate --dashboard" \
    "--close of demo's Orchestrate chat"
  "$E" orchestrate --dashboard --show chD --json >"$TMP/out" 2>"$TMP/err" && fail "orchestrate --dashboard showed a Brainstorm chat"
  said_why "'chD' is not an Orchestrate chat of the Dashboard" "--show of the Dashboard's Brainstorm chat"
  "$E" brainstorm --dashboard --close chE --json >"$TMP/out" 2>"$TMP/err" && fail "brainstorm --dashboard closed an Orchestrate chat"
  said_why "'chE' is not a Brainstorm chat of the Dashboard. Its chats are listed by: ocnus brainstorm --dashboard" \
    "--close of the Dashboard's Orchestrate chat"
  "$E" orchestrate demo --show chE --json >"$TMP/out" 2>"$TMP/err" && fail "demo showed the Dashboard's Orchestrate chat"
  said_why "'chE' is not an Orchestrate chat of 'demo'. Its chats are listed by: ocnus orchestrate demo" \
    "--show of the Dashboard's Orchestrate chat"
  ! grep -Eq '^(kill|send) ' <<< "$(hc_calls)" || fail "ended a chat it was refused: $(hc_calls)"
  [ "$(pill_of "$(orch_json --dashboard)")" = '["orchestrate","orchestrate"]' ] ||
    fail "a refusal moved the Dashboard's pill: $(orch_json --dashboard)"
}

# A restart of the machine brings back each of the Dashboard's Orchestrate
# chats that ran, as it does a space's: in the Dashboard's folder, under its
# own name in herdr-core and its labels, carrying its conversation on with
# --resume=, with its name, the same chat showing and the pill as it was.
# The Dashboard's Brainstorm chat comes back beside them.
case_orchestrate_brings_back_the_dashboards_chats_after_a_restart() {
  chat_demo
  dashboard_open
  hc_numbers_runs
  chats t4:_dashboard:live:chD 't5:_dashboard:live:chO:What is stuck' t6:_dashboard:live:chP
  as_orchestrate t5 t6
  chat_json --dashboard >/dev/null
  orch_json --dashboard >/dev/null
  chat_session chD sD kept
  chat_session chO sO kept
  chat_session chP sP kept
  "$E" orchestrate --dashboard --show chP --json >/dev/null 2>"$TMP/err" ||
    fail "orchestrate --dashboard --show exited non-zero: $(cat "$TMP/err")"
  restart
  rm -f "$TMP/hc-runs.jsonl"
  local out got
  out=$(orch_json --dashboard)
  [ "$out" = '{"dashboard":true,"kind":"orchestrate","picked":"orchestrate","showing":"chP","chats":[{"id":"chO","terminal":"t11","name":"orchestrate: What is stuck"},{"id":"chP","terminal":"t12","name":"orchestrate: new"}]}' ] ||
    fail "did not bring back the Dashboard's two Orchestrate chats, in order, with their names, chat 2 showing and the pill picked: $out"
  got=$(jq -c --arg dash "$HOME/.config/ocnus/dashboard" '.[:index("--")] as $o | .[(index("--") + 1):] as $c
    | [$o[($o | index("--name")) + 1], $o[($o | index("--cwd")) + 1] == $dash,
      ($o | map(select(startswith("ocnus.brainstorm")))),
      ($c | map(select(startswith("--resume=") or startswith("--session-id="))))]' "$TMP/hc-runs.jsonl" 2>&1)
  [ "$got" = '["orchestrate-_dashboard",true,["ocnus.brainstorm=_dashboard","ocnus.brainstorm.chat=chO","ocnus.brainstorm.kind=orchestrate"],["--resume=sO"]]
["orchestrate-_dashboard-2",true,["ocnus.brainstorm=_dashboard","ocnus.brainstorm.chat=chP","ocnus.brainstorm.kind=orchestrate"],["--resume=sP"]]' ] ||
    fail "did not start each of the Dashboard's Orchestrate chats again in its folder, under its name and labels, carrying its session on: $got"
  out=$(chat_json --dashboard)
  [ "$(listed "$out" | jq -c 'map(.[:1])')" = '[["chD"]]' ] && [ "$(pill_of "$out")" = '["brainstorm","orchestrate"]' ] ||
    fail "did not bring back the Dashboard's Brainstorm chat, with the pill left as it was: $out"
}

# Each of the Dashboard's Orchestrate chats is told
# prompts/orchestrate-dashboard.md, with every space filled in, in the order
# `space ls` lists them, as the Dashboard's Brainstorm chat is, and no mark
# left. It may read each repo of every space that is on this machine, once,
# though two spaces share one, has none of claude's tools that change files,
# runs on the account billing names, and starts in the Dashboard's folder.
# Each of the Dashboard's Admin chats is told prompts/admin-dashboard.md,
# filled in the same way, may work in the same repos, and is denied no
# tool, starting with --permission-mode=bypassPermissions instead.
case_orchestrate_tells_the_dashboards_chat_every_space() {
  chat_demo
  mkdir -p "$HOME/Dev/ops/.git"
  space_made other "$HOME/Dev/ops" "$HOME/Dev/api"
  space_team_made other OPS
  local kind word flag prompt want demo other
  local -a wants=()
  demo="The space \`demo\`."$'\n'"Its repos:"$'\n'"- api: $HOME/Dev/api"$'\n'"- web: $HOME/Dev/web"$'\n'"- gone: $HOME/Dev/gone (not on this machine)"$'\n'"Its Linear teams: ABC."
  other="The space \`other\`."$'\n'"Its repos:"$'\n'"- ops: $HOME/Dev/ops"$'\n'"- api: $HOME/Dev/api"$'\n'"Its Linear teams: OPS."
  for kind in orchestrate admin; do
    rm -f "$TMP/hc-run.json"
    word=$(kind_word "$kind")
    SHELL=/bin/zsh "$E" "$kind" --dashboard --json >/dev/null 2>"$TMP/err" ||
      { fail "$kind --dashboard exited non-zero: $(cat "$TMP/err")"; continue; }
    prompt=$(chat_prompt)
    [ -n "$prompt" ] || { fail "the Dashboard's $word chat's claude was given no --append-system-prompt=: $(hc_run_argv)"; continue; }
    case $prompt in *"$demo"$'\n\n'"$other"*) ;;
      *) fail "the $word prompt does not name demo, then other, each with its repos and teams: $prompt" ;; esac
    wants=("You are the Dashboard's $word chat" 'ocnus task log --all' 'ocnus task asks --all')
    flag=--permission-mode=bypassPermissions
    if [ "$kind" = orchestrate ]; then
      wants+=('ocnus linear new <space>' 'ocnus space team <space>')
      flag=--disallowedTools=Edit,Write,NotebookEdit
    fi
    for want in "${wants[@]}"; do
      case $prompt in *"$want"*) ;; *) fail "the Dashboard's $word prompt does not have '$want': $prompt" ;; esac
    done
    case $prompt in *'{spaces}'* | *'{space}'* | *'{repos}'* | *'{teams}'*) fail "the Dashboard's $word prompt has a mark not filled in: $prompt" ;; esac
    [ "$(run_opt --cwd)" = "$HOME/.config/ocnus/dashboard" ] || fail "the $word chat is not in the Dashboard's folder: $(hc_run_opts)"
    want=$(jq -cn --arg prompt "--append-system-prompt=$prompt" --arg api "--add-dir=$HOME/Dev/api" \
      --arg web "--add-dir=$HOME/Dev/web" --arg ops "--add-dir=$HOME/Dev/ops" --arg flag "$flag" --arg caller "OCNUS_CALLER=chat:$kind" \
      --arg set "--settings={\"statusLine\":{\"type\":\"command\",\"command\":\"$(CHAT_LINE | sed 's/"/\\"/g')\"}}" '
      ["/bin/zsh", "-lic", "exec \"$@\"", "/bin/zsh", "env", "-u", "ANTHROPIC_API_KEY", "-u", "ANTHROPIC_AUTH_TOKEN",
       "-u", "CLAUDE_CODE_AGENT", "-u", "OCNUS_CARD", "-u", "OCNUS_SPACE", $caller, "claude", $prompt, $api, $web, $ops, $flag, $set]')
    [ "$(hc_run_argv)" = "$want" ] || fail "the Dashboard's $word chat's command is not as wanted: $(hc_run_argv)"
  done
}

# The Dashboard's Orchestrate prompt says what the chat is: the Dashboard's
# Orchestrate chat, no one space's, which says what is stuck in every space
# and why, from `ocnus task log --all` and `ocnus task asks --all`, whose
# lines start with each card's space, and the open pull requests the merge
# questions list, naming each card that is stuck with its space; which reads
# the repos and never changes them; which is not a card's agent; which makes
# a card only when the human asks, in the space it belongs to, which it asks
# the human for when they have not said, before it runs `ocnus linear new`
# for that space; and which changes a card as the Dashboard's Brainstorm
# chat does, with commands that need no space. It has none of the marks a
# space's prompt has. How it starts a card, closes or resumes its session
# and answers its agent is case_orchestrate_prompts_run_sessions_and_answer's
# to check.
case_orchestrate_dashboards_prompt_says_what_the_chat_is() {
  local f=$ROOT/prompts/orchestrate-dashboard.md text want first
  [ -f "$f" ] || { fail "there is no prompts/orchestrate-dashboard.md"; return; }
  text=$(tr '\n' ' ' < "$f")
  for want in "You are the Dashboard's Orchestrate chat" "You are no one space's chat" '{spaces}' \
      'tell them what is stuck in every space and why' 'Never change them' 'no commits' "You are not a card's agent" \
      'you record no hand-off with `ocnus task handoff`' 'you run no `sdlc-` skill' \
      'you never run `ocnus task start` or any step of the build phase' \
      'read every space as it is now, every time' 'ocnus task log --all' 'ocnus task asks --all' \
      "each card's and each question's line starts with its space's name" 'ocnus task log <space> <card ID>' \
      '`pull requests:` line' 'ocnus pr view <link> --json' 'its `conflict` is `true`' \
      'name each card that is stuck, with its space, its ID and why' \
      'a card that waits on the human' 'a card that has failed' 'a card with no agent running' \
      'a card with a pull request in conflict' \
      'Make a card only when the human asks for one' 'First settle which space it belongs to' \
      'When they have not said, ask them which space' 'never pick a space yourself' \
      'Then run `ocnus linear new` for that space' 'ocnus linear new <space>' '--team <key>' \
      'Change a card only when the human asks, and only a card they name' 'ocnus linear read <card ID>' \
      "run \`ocnus linear type\` with the card's ID, which needs no space" \
      "run \`ocnus linear edit\` with the card's ID, which needs no space" \
      'ocnus linear type <card ID> ' 'ocnus linear edit <card ID> --title ' \
      'the command keeps the sections as they are' 'try no other way to change the card: no Linear tools' \
      '`ocnus space ls` and `ocnus space team <space>`'; do
    case $text in *"$want"*) ;; *) fail "prompts/orchestrate-dashboard.md does not say '$want'" ;; esac
  done
  # Which space comes before the command that makes the card.
  first=${text%%'Then run `ocnus linear new`'*}
  case $first in *'ask them which space'*) ;; *) fail "prompts/orchestrate-dashboard.md does not ask which space before it makes the card" ;; esac
  case $text in *'{space}'* | *'{repos}'* | *'{teams}'*) fail "prompts/orchestrate-dashboard.md has a mark of a space's prompt" ;; esac
}

# Each Orchestrate prompt, a space's and the Dashboard's, offers research as
# the research label of the Flow group, not as a type: its types are `feat`,
# `fix` and `chore`, it says research is not a type, it adds --flow research
# to `ocnus linear new` when the human asks for the card to be researched
# first, and only then, asking before it makes the card without the label
# when the team has none, and it starts such a card with --research, which
# puts the label on a card with none.
case_orchestrate_prompts_offer_research_as_a_flow_label() {
  local prompt f text rule want space
  for prompt in orchestrate orchestrate-dashboard; do
    f=$ROOT/prompts/$prompt.md
    [ -f "$f" ] || { fail "there is no prompts/$prompt.md"; continue; }
    text=$(tr '\n' ' ' < "$f")
    space='{space}'
    [ "$prompt" = orchestrate ] || space='<space>'
    rule=${text#*'Make a card only when the human asks for one'}
    rule=${rule%%'Change a card only when the human asks'*}
    for want in 'When the human asks for the card to be researched before it is written up' 'add `--flow research`, and only then' \
        "ocnus linear new $space --flow research " 'the `research` label of the `Flow` group' \
        'starts at the research step when it is started' \
        'When `--flow research` makes no card because neither the team nor the workspace has a `research` label in a label group called `Flow`' \
        'run `ocnus linear new` again without `--flow research`'; do
      case $rule in *"$want"*) ;; *) fail "prompts/$prompt.md does not say, in how it makes a card, '$want'" ;; esac
    done
    for want in 'one of `feat`, `fix` or `chore`' 'Research is not a type' 'when it has the `research` label of the `Flow` group' \
        'Add `--research` in its place only when the human asks for the card to be researched before it is written up' \
        'which puts the `research` label of the `Flow` group on a card that has no label of that group'; do
      case $text in *"$want"*) ;; *) fail "prompts/$prompt.md does not say '$want'" ;; esac
    done
    case $text in *'`chore` or `research`'*) fail "prompts/$prompt.md still offers research as a type" ;; esac
  done
}

# --- comments, relations and the search -------------------------------------

# Each Orchestrate prompt, a space's and the Dashboard's, says how the chat
# comments on a card, relates it to other cards and searches every card, as
# a Brainstorm chat does and comment_relate_search_said checks: a space's
# chat searches its space's cards, and the Dashboard's every space's.
case_orchestrate_prompts_comment_relate_and_search() {
  comment_relate_search_said orchestrate '{space}'
  comment_relate_search_said orchestrate-dashboard --all
}

# The Orchestrate chat's one file says so too: a space's chat comments on a
# card and relates it to others only when you ask, and searches every card
# of the space, done ones too, as a Brainstorm chat does, and the
# Dashboard's searches every space and comments and relates with no space.
# It is read as one line, since a phrase may wrap onto the next.
case_orchestrate_docs_say_the_chat_comments_relates_and_searches() {
  local doc=guide/tasks/the-orchestrate-chat.md text want
  [ -f "$ROOT/$doc" ] || { fail "there is no $doc"; return; }
  text=$(tr '\n' ' ' < "$ROOT/$doc")
  for want in 'It comments on a card and relates it to other cards only when you ask' \
      'with `ocnus linear comment <card>` and `ocnus linear relate <card> <other>...`' \
      'It searches every card of the space, done ones too, with `ocnus linear search <space> <word>...`' \
      "\`ocnus linear search --all <word>...\`, which names each card's space" \
      '`ocnus linear comment <card>` and `ocnus linear relate <card> <other>...`, which need no space'; do
    case $text in *"$want"*) ;; *) fail "$doc does not say '$want'" ;; esac
  done
}

# --- sessions and answers ---------------------------------------------------

# Each Orchestrate prompt, a space's and the Dashboard's, says how the chat
# starts a card, closes, resumes or restarts its session and answers its
# agent: only when the human tells it to, or says yes to what it offered
# for that card, and never by itself, each with the command a click of the
# human's runs, so that the card goes on as it would then. It starts a card with `ocnus task new`, with --quick only when
# asked; closes its session with `ocnus task close --detach`, as Close in
# the card list does; resumes a parked card with `ocnus task resume`;
# restarts its session fresh with `ocnus task restart`, the command the card
# list names for a card whose agent is out of date, run in the background,
# since it waits for the agent's turn to end however long that takes; and
# answers a question with `ocnus task answer`, the question's ID read from
# `ocnus task asks` there and then. It tells the human what the command
# printed, and when one fails what it said, and tries no other way. The
# Dashboard's names the card's space in each command, settles which space
# first, asking the human when it can't tell, reads the questions of every
# space, and starts and resumes with --no-focus, so that the Dashboard keeps
# showing, as its card list's Start does, but restarts with none, since a
# restart opens no tab. Neither still says that it answers no agent, starts
# no session or no card, or restarts no session afresh, nor that it does
# none of it until the human tells it to, not even for a card it has just
# found stuck, which it now offers to unblock.
case_orchestrate_prompts_run_sessions_and_answer() {
  local prompt f text want space
  for prompt in orchestrate orchestrate-dashboard; do
    f=$ROOT/prompts/$prompt.md
    [ -f "$f" ] || { fail "there is no prompts/$prompt.md"; continue; }
    text=$(tr '\n' ' ' < "$f")
    space='{space}'
    [ "$prompt" = orchestrate ] || space='<space>'
    for want in "Start a card, close, resume or restart its session, or answer its agent's question only when the human tells you to" \
        'or when they say yes to what you offered for that card' 'and never by yourself' \
        'and the card goes on from there as it would then' \
        "ocnus task new $space <card ID>" 'Add `--quick` only when the human asks for the quick path' \
        "ocnus task close $space <card ID> --detach" 'as Close in the card list does' \
        "ocnus task resume $space <card ID>" "ocnus task answer $space <card ID> <question ID> <answer>" \
        "To restart a card's session fresh" "ocnus task restart $space <card ID>" \
        'the command the card list names for a card whose agent is out of date' \
        "It waits for the agent's turn to end, however long that takes" \
        "run it in the background, with the Bash tool's \`run_in_background\`" \
        'read now and never from earlier in this chat' "it is the ID after the question's kind" \
        "or the human's own words for any kind but a permission prompt" 'resumes a parked card with it' \
        'tell the human what the command printed' 'When it fails, tell them what it said, and try no other way to do it'; do
      case $text in *"$want"*) ;; *) fail "prompts/$prompt.md does not say '$want'" ;; esac
    done
    for want in "answer no agent's question yourself" 'start, close, restart or resume no session' 'You start no card' \
        'You restart no session afresh' "tell them you can't yet" \
        "Answer no agent's question, and start, close, resume or restart no session, until the human tells you to" \
        'not even for a card you have just found stuck'; do
      case $text in *"$want"*) fail "prompts/$prompt.md still says '$want'" ;; esac
    done
    # The rule on restarting comes before what the chat tells the human
    # once a command has ended, as the other commands' rules do.
    case ${text%%'Then tell the human what the command printed'*} in *"ocnus task restart $space <card ID>"*) ;;
      *) fail "prompts/$prompt.md does not say how to restart a session among the other commands" ;; esac
  done
  # The rule on answering reads the question's ID before the command that
  # answers it.
  for prompt in orchestrate:'{space}' orchestrate-dashboard:--all; do
    text=$(tr '\n' ' ' < "$ROOT/prompts/${prompt%%:*}.md")
    text=${text#*"To answer a waiting agent's question"}
    case ${text%%'ocnus task answer '*} in *"ocnus task asks ${prompt#*:}"*) ;;
      *) fail "prompts/${prompt%%:*}.md does not read the question's ID with ocnus task asks ${prompt#*:} before it answers" ;; esac
  done
  text=$(tr '\n' ' ' < "$ROOT/prompts/orchestrate-dashboard.md")
  for want in "Each command names the card's space first" "When you can't tell which space, ask the human" \
      'never pick one yourself' 'ocnus task new <space> <card ID> --no-focus' 'ocnus task resume <space> <card ID> --no-focus' \
      'without leaving the Dashboard' 'no other space' 'It needs no `--no-focus`'; do
    case $text in *"$want"*) ;; *) fail "prompts/orchestrate-dashboard.md does not say '$want'" ;; esac
  done
  case $text in *'ocnus task restart <space> <card ID> --'*) fail "prompts/orchestrate-dashboard.md restarts a session with an option" ;; esac
}

# Each Orchestrate prompt, a space's and the Dashboard's, says that `task
# log` says `running <subagent>` for a card whose agent has ended its turn to
# wait on subagents it runs in the background, and that such a card is
# working, and that it says `<pull request>: checks running` while a pull
# request's checks still run, and that such a card waits on its checks: for
# either, the chat never names it as stuck, and offers nothing to unblock
# it. It says so where it says what `task log` tells, before the list of
# what is stuck. Before this change the prompts said nothing of either.
case_orchestrate_prompts_say_a_delegating_card_is_working() {
  local prompt f text said want
  for prompt in orchestrate orchestrate-dashboard; do
    f=$ROOT/prompts/$prompt.md
    [ -f "$f" ] || { fail "there is no prompts/$prompt.md"; continue; }
    text=$(tr '\n' ' ' < "$f")
    said=${text%%'Then name each card that is stuck'*}
    [ "$said" != "$text" ] || { fail "prompts/$prompt.md has no list of what is stuck"; continue; }
    for want in "In place of that it says when a card's agent is stuck" \
        "It says \`running <subagent>\` in place of it too, as \`running ocnus-defects\`" \
        'for a card whose agent has ended its turn to wait on subagents it runs in the background' \
        'that card is working, so never name it as stuck, and offer nothing to unblock it' \
        "or \`acme/api#7: a check failed, no agent running\`" \
        "It says \`<pull request>: checks running\` in place of where the card stands too, as \`acme/api#7: checks running\`" \
        'that card waits on its checks, not on anything you can unblock, so never name it as stuck, and offer nothing to unblock it'; do
      case $said in *"$want"*) ;; *) fail "prompts/$prompt.md does not say, before the list of what is stuck, '$want'" ;; esac
    done
  done
}

# Whenever an Orchestrate chat, a space's or the Dashboard's, names a card
# as stuck, its prompt has it say too what it would do to unblock it, and
# ask the human whether to do it, without their naming the action first.
# The offer comes after the list of what is stuck and before the rest of
# what the chat may do, and names the command that fits, each with the
# card's space, the Dashboard's as <space> and its resume with --no-focus:
# `ocnus task resume` for a parked card, `ocnus task answer` with the answer
# it names, the agent's own first option unless what it has read says
# another fits better, `ocnus task restart` for an agent out of date or
# stopped without handing off, and `ocnus task close --detach`. A plain yes
# covers every offer of the message it answers, a yes that names cards
# only theirs, the chat runs each as the rules after it say and tells the
# human what each command printed, and anything else runs nothing. An
# answer hard to take back, merge, allow from now on or a thrown-away task,
# is never offered among the rest: allow from now on is a question of its
# own, naming the card and the rules it would allow, from the prompt's
# from now on: line, and only a yes to that question runs it.
case_orchestrate_prompts_offer_how_to_unblock_a_card() {
  local prompt f text offer want space='' resume='' lead='Whenever you name a card as stuck, say too what you would do to unblock it'
  for prompt in orchestrate orchestrate-dashboard; do
    f=$ROOT/prompts/$prompt.md
    [ -f "$f" ] || { fail "there is no prompts/$prompt.md"; continue; }
    text=$(tr '\n' ' ' < "$f")
    space='{space}' resume=''
    [ "$prompt" = orchestrate ] || { space='<space>'; resume=' --no-focus'; }
    case $text in *"$lead"*) ;; *) fail "prompts/$prompt.md does not say '$lead'"; continue ;; esac
    case ${text%%"$lead"*} in *'- a card with a pull request in conflict, or with a check that failed, with the pull request'*) ;;
      *) fail "prompts/$prompt.md does not offer how to unblock a card after it lists what is stuck" ;; esac
    case ${text%%'To find whether a card exists already'*} in *"$lead"*) ;;
      *) fail "prompts/$prompt.md does not offer how to unblock a card before the rest of what the chat may do" ;; esac
    offer=$lead${text#*"$lead"}
    offer=${offer%%'To find whether a card exists already'*}
    for want in 'and ask the human whether to do it' 'they need not name the action first' \
        'a parked card' "\`ocnus task resume $space <card ID>$resume\`" \
        "\`ocnus task answer $space <card ID> <question ID> <answer>\` and the answer you name" \
        "the agent's own first option" 'unless what you have read says another fits better' \
        'out of date, or stopped without handing off' "\`ocnus task restart $space <card ID>\`" \
        "\`ocnus task close $space <card ID> --detach\`" 'When none of these would clear what holds a card' \
        'A plain yes' 'covers every offer of the message it answers' \
        "a yes that names cards, such as \"yes to ABC-122\", covers those cards' offers alone" \
        'Run each offer a yes covers, as the rules below say' 'tell the human what each command printed' \
        'When they say anything else, run nothing' \
        "Never offer to answer \`merge\` or \`allow from now on\`, or to throw a card's task away, among other offers" \
        'each is hard to take back' \
        "Offer \`allow from now on\` only as a question of its own, in a message that asks nothing else, naming the card and the rules it would allow from now on" \
        "the prompt's \`from now on:\` line" 'Only a yes to that question runs it'; do
      case $offer in *"$want"*) ;; *) fail "prompts/$prompt.md does not say, in what it offers, '$want'" ;; esac
    done
  done
}

# For a card whose agent is still working 10 minutes after it asked, which
# `ocnus task log` names as busy (agents.sh), each Orchestrate prompt, a
# space's and the Dashboard's, has the chat run `ocnus task shells` for it
# first, say that a leftover background shell holds the card, with the
# shell's command, and offer to end that shell with --end, among its other
# offers, each with the card's space, the Dashboard's as <space>. Its rule
# for ending one comes among the other commands, before what the chat tells
# the human once a command has ended: it reads the list now, ends that
# shell and what runs under it alone, and ends no process another way.
case_orchestrate_prompts_find_and_end_a_leftover_shell() {
  local prompt f text offer want space lead='Whenever you name a card as stuck, say too what you would do to unblock it'
  for prompt in orchestrate orchestrate-dashboard; do
    f=$ROOT/prompts/$prompt.md
    [ -f "$f" ] || { fail "there is no prompts/$prompt.md"; continue; }
    text=$(tr '\n' ' ' < "$f")
    space='{space}'
    [ "$prompt" = orchestrate ] || space='<space>'
    want='or still working 10 minutes after it asked, as `agent still working since it asked`'
    case $text in *"$want"*) ;; *) fail "prompts/$prompt.md does not say '$want'" ;; esac
    offer=$lead${text#*"$lead"}
    offer=${offer%%'To find whether a card exists already'*}
    for want in 'a card whose agent is still working since it asked' "first run \`ocnus task shells $space <card ID>\`" \
        'lists the Bash shells its agent has running' 'says whether its turn has ended' \
        "say that a leftover background shell holds the card, with the shell's command" \
        "offer to end that shell, with \`ocnus task shells $space <card ID> --end <pid>\`" \
        'When it lists none, or says the turn goes on, say so, and offer nothing for it'; do
      case $offer in *"$want"*) ;; *) fail "prompts/$prompt.md does not say, in what it offers, '$want'" ;; esac
    done
    for want in "To end a shell a card's agent left running" "as \`ocnus task shells $space <card ID>\` lists it, read now and never from earlier in this chat" \
        'It ends that shell and what runs under it, and no other process' 'It refuses a pid that the list does not have' \
        "refuses while the agent's turn is known to go on" 'a card that waits on the human is parked' \
        'its merge is recorded once its pull requests have merged' 'Never end a process another way, with `kill` or any other command'; do
      case $text in *"$want"*) ;; *) fail "prompts/$prompt.md does not say '$want'" ;; esac
    done
    case ${text%%'Then tell the human what the command printed'*} in *"ocnus task shells $space <card ID> --end <pid>"*) ;;
      *) fail "prompts/$prompt.md does not say how to end a shell among the other commands" ;; esac
  done
}

# Before the two commands that can't be undone, `ocnus task answer` with
# merge, which merges the card's pull requests, and `ocnus task close` with
# --task, which throws its task away, each Orchestrate prompt has the chat
# ask the human in the chat every time, even when they have just told it
# to, naming the card and what it merges or throws away, and run it only
# once they say yes, and nothing when they say anything else. It offers
# either only as a question of its own, in a message that asks nothing
# else, naming the card and the pull requests or the task, and a yes to
# another question, or to a message of other offers, is not a yes to it.
# The rule comes after the commands it is about.
case_orchestrate_prompts_ask_before_a_merge_or_a_thrown_away_task() {
  local prompt f text rule offer want lead="Two of these can't be undone"
  for prompt in orchestrate orchestrate-dashboard; do
    f=$ROOT/prompts/$prompt.md
    [ -f "$f" ] || { fail "there is no prompts/$prompt.md"; continue; }
    text=$(tr '\n' ' ' < "$f")
    case $text in *"$lead"*) ;; *) fail "prompts/$prompt.md does not say '$lead'"; continue ;; esac
    rule=$lead${text#*"$lead"}
    case ${text%%"$lead"*} in *'ocnus task answer '*'<answer>'*) ;;
      *) fail "prompts/$prompt.md does not say how to answer an agent before what it asks first" ;; esac
    for want in "\`ocnus task answer\` with \`merge\`, which merges the card's open pull requests on GitHub" \
        "\`ocnus task close\` with \`--task\`, which throws away the card's task" \
        'Before either, ask the human in this chat, every time, even when they have just told you to' \
        'the pull requests it merges or the task it throws away' 'ask whether to go ahead' \
        'Run it only once they say yes' 'When they say anything else, run nothing' \
        'Offer either only as a question of its own, in a message that asks nothing else, naming the card' \
        'A yes to another question, or to a message with other offers, is not a yes to it'; do
      case $rule in *"$want"*) ;; *) fail "prompts/$prompt.md does not say, in what it asks first, '$want'" ;; esac
    done
    # The offer names what it merges or throws away in its own sentence.
    offer=${rule#*'Offer either only as a question of its own'}
    case ${offer%%'. '*} in *'the pull requests it merges or the task it throws away'*) ;;
      *) fail "prompts/$prompt.md does not name, in its offer of either, the pull requests it merges or the task it throws away" ;; esac
  done
}

# Each Orchestrate prompt, a space's and the Dashboard's, says how the chat
# hands a card over to the human's other machine: only when the human asks,
# only a card they name and never by itself, telling a step's hand-off from
# a handover and asking once when their words could mean either. It checks
# the card first with `task handover --check --json`, read now, which
# changes nothing, says the result and why, naming each file not
# committed, and runs nothing more for refused, and hands nothing over for
# agent until the human says yes (case_orchestrate_prompts_tell_the_agent_after_a_yes).
# For ready, it says what the other machine
# will owe, from the latest hand-off and `ocnus tests ls --json`, then runs
# `task handover` in the background, with no --check, reads `task log`
# back, says the card is released and gives `task pickup`, which it never
# runs itself. When the handover refuses or stops part way, it says what it
# printed and tries no other way: no hc send, nothing typed into the tab
# and no git. The pushes a handover makes are the one exception to its rule
# of no pushes. The Dashboard's names the card's space in each command.
case_orchestrate_prompts_hand_a_card_over() {
  local prompt f text want space ready
  for prompt in orchestrate orchestrate-dashboard; do
    f=$ROOT/prompts/$prompt.md
    [ -f "$f" ] || { fail "there is no prompts/$prompt.md"; continue; }
    text=$(tr '\n' ' ' < "$f")
    space='{space}'
    [ "$prompt" = orchestrate ] || space='<space>'
    for want in 'A hand-off and a handover are not the same' \
        "A hand-off is the record a card's agent makes with \`ocnus task handoff\`" \
        "A handover moves a card to the human's other machine with \`ocnus task handover\`" \
        'When the human says "hand off" or "hand over" a card and it is not plain which they mean' \
        'ask them once which they mean, and do nothing until they answer' \
        'Hand a card over only when the human asks you to, and only a card they name, never by yourself' \
        'never offer a handover they have not asked for' \
        'as it is now, every time, and never from what you read earlier in this chat' \
        "ocnus task handover $space <card ID> --check --json" 'The check changes nothing and asks Linear nothing' \
        'naming each file `uncommitted` lists' \
        'For `refused`, run nothing more and hand nothing over' 'For `agent`, hand nothing over yet' \
        'say what the agent must do first' \
        'say first what the agent on the other machine will still owe' 'the step in `next`' \
        'the same question again' 'the rest of that step' '`ocnus tests ls --json`' \
        "run the handover in the background, with the Bash tool's \`run_in_background\`" \
        "read the card's log back with \`ocnus task log $space <card ID>\`" 'tell the human the card is released' \
        "ocnus task pickup $space <card ID>" 'Never run `ocnus task pickup` yourself' \
        "When \`ocnus task handover\` refuses the card or stops part way, tell the human what it printed" \
        "try no other way to move the card: no \`hc send\`, nothing typed into the card's tab, no git" \
        'but for `ocnus task handover`' 'are the one push you make'; do
      case $text in *"$want"*) ;; *) fail "prompts/$prompt.md does not say '$want'" ;; esac
    done
    # The check comes before the handover runs, and the handover it runs
    # for ready is the one with no --check.
    case ${text%%'Then run the handover in the background'*} in *"ocnus task handover $space <card ID> --check --json"*) ;;
      *) fail "prompts/$prompt.md does not check the card before it hands it over" ;; esac
    ready=${text#*'For `ready`'}
    ready=${ready%%'Once the handover has ended'*}
    case $ready in *"ocnus task handover $space <card ID> "*) ;;
      *) fail "prompts/$prompt.md does not run the handover for ready" ;; esac
    case $ready in *'--check'*) fail "prompts/$prompt.md runs the check in place of the handover for ready" ;; esac
  done
  case $(tr '\n' ' ' < "$ROOT/prompts/orchestrate-dashboard.md") in
    *'Each command names the card'"'"'s space first, as above, and when you can'"'"'t tell which space, ask the human'*'no git, no other space'*) ;;
    *) fail "prompts/orchestrate-dashboard.md does not hand a card over in its own space" ;;
  esac
}

# Each Orchestrate prompt, a space's and the Dashboard's, says how the chat
# answers what else the other machine could take: it checks every card at
# once with `task handover --check --json` with no card, a space's for its
# space and the Dashboard's with --all, and reads `task ls --json`, or
# --all, for the Backlog cards, read now. It gives four lists, with each
# card's reason: ready, agent, refused, and the Backlog cards with held
# false and no holder. It hands nothing over until the human names a card,
# runs no handover without --check for it and offers none. The Dashboard's
# names each card with its space, and a space it could not read.
case_orchestrate_prompts_list_what_can_go() {
  local prompt f text want check ls part
  for prompt in orchestrate orchestrate-dashboard; do
    f=$ROOT/prompts/$prompt.md
    [ -f "$f" ] || { fail "there is no prompts/$prompt.md"; continue; }
    text=$(tr '\n' ' ' < "$f")
    check='ocnus task handover {space} --check --json' ls='ocnus task ls {space} --json'
    [ "$prompt" = orchestrate ] || check='ocnus task handover --all --check --json' ls='ocnus task ls --all --json'
    part=${text#*'When the human asks what else their other machine could take'}
    [ "$part" != "$text" ] || { fail "prompts/$prompt.md does not say what to do when asked what else the other machine could take"; continue; }
    part=${part%%'are as they were when this chat started'*}
    for want in "$check" "$ls" 'as it is now, every time, and never from what you read earlier in this chat' \
        'with its `result` and `why`' 'and changes nothing' 'give the human four lists' 'its reason' \
        'the cards that can be handed over now, whose `result` is `ready`' \
        'once their agent commits or ends its turn, whose `result` is `agent`' \
        'the cards that are refused, whose `result` is `refused`' \
        'the Backlog cards that can be started there' 'whose `type` is `backlog`, with `held` false and no `holder`' \
        'Say so when a list is empty' 'This hands nothing over' 'run no `ocnus task handover` without `--check`' \
        'offer no handover' 'Hand a card over only once the human names it'; do
      case $part in *"$want"*) ;; *) fail "prompts/$prompt.md does not say, on what the other machine could take, '$want'" ;; esac
    done
  done
  case $(tr '\n' ' ' < "$ROOT/prompts/orchestrate-dashboard.md") in
    *'a space that could not be read has an `error` in place of its cards: name it, with its error'*'each card with its space, its ID and its reason'*) ;;
    *) fail "prompts/orchestrate-dashboard.md does not name each card with its space, and a space it could not read" ;;
  esac
}

# Each Orchestrate prompt, a space's and the Dashboard's, has the chat get a
# card's agent to a clean stop before a handover only once the human says
# yes: for the check's agent result, it says what the agent must do first,
# ending its turn, stopping a test run that `ocnus tests ls --json` lists
# for the card and committing what is not committed, and asks, in a message
# that asks nothing else. Only after a yes does it run `task handover
# --tell-agent`, in the background, which tells the agent with a fixed
# message that the card moves to another machine and that this is no
# step's hand-off. After anything else it tells the agent nothing and hands
# nothing over, and it never tells the agent another way. When the run
# leaves the card here, as when the agent did not commit, it says what the
# run printed. The Dashboard's names the card's space in the command.
case_orchestrate_prompts_tell_the_agent_after_a_yes() {
  local prompt f text want space agent
  for prompt in orchestrate orchestrate-dashboard; do
    f=$ROOT/prompts/$prompt.md
    [ -f "$f" ] || { fail "there is no prompts/$prompt.md"; continue; }
    text=$(tr '\n' ' ' < "$f")
    space='{space}'
    [ "$prompt" = orchestrate ] || space='<space>'
    agent=${text#*'For `agent`'}
    agent=${agent%%'For `ready`'*}
    [ "$agent" != "$text" ] || { fail "prompts/$prompt.md has no rule for the agent result"; continue; }
    for want in 'hand nothing over yet' 'say what the agent must do first' 'end its turn' \
        'stop a test run of the card'"'"'s that `ocnus tests ls --json` lists' 'commit each file `uncommitted` lists' \
        'ask the human whether to tell the agent so and hand the card over once it has, in a message that asks nothing else' \
        'Only a yes to that question tells the agent' \
        'when they say anything else, run nothing, tell the agent nothing and hand nothing over' \
        "with the Bash tool's \`run_in_background\`" "ocnus task handover $space <card ID> --tell-agent" \
        'that the card is moving to another machine' "that this is not a step's hand-off, so that the agent records none" \
        'leaves the card on this machine, saying why, when the agent has not committed' \
        'Never tell the agent this any other way: not with `hc send`, and not in its tab'; do
      case $agent in *"$want"*) ;; *) fail "prompts/$prompt.md's rule for agent does not say '$want'" ;; esac
    done
    # The question comes before the command that tells the agent.
    case ${agent%%"ocnus task handover $space <card ID> --tell-agent"*} in
      *'ask the human whether to tell the agent'*'Only a yes to that question tells the agent'*) ;;
      *) fail "prompts/$prompt.md tells the agent before it asks the human" ;;
    esac
    # When the run leaves the card here, the chat says what it printed.
    case $text in *"When \`ocnus task handover\` refuses the card or stops part way, tell the human what it printed"*) ;;
      *) fail "prompts/$prompt.md does not say what a handover that leaves the card here printed" ;; esac
  done
}

# An Orchestrate chat runs as no agent, so that `task answer` takes its
# answer: whatever the run that starts it has, as one from an agent's tab
# would, the chat's command has env leave CLAUDE_CODE_AGENT, OCNUS_CARD and
# OCNUS_SPACE out of claude's environment, with which `task answer` refuses
# to answer as from an agent ocnus started (answer_from_agent). So `task
# answer` run under those words of env, with all three set, is not refused
# so, where it is without them. A space's chat and the Dashboard's alike.
case_orchestrate_chat_runs_as_no_agent() {
  chat_demo
  local whose word out said='only the human answers a question' words=()
  local -a agent=(CLAUDE_CODE_AGENT=ocnus-build OCNUS_SPACE=demo OCNUS_CARD=ABC-9)
  out=$(env "${agent[@]}" "$E" task answer demo ABC-9 1 approve 2>&1) && fail "task answer exited zero for no question: $out"
  case $out in *"$said"*) ;; *) fail "task answer was not refused as from an agent with the variables set: $out" ;; esac
  for whose in demo --dashboard; do
    rm -f "$TMP/hc-run.json"
    env "${agent[@]}" "$E" orchestrate "$whose" --json >/dev/null 2>"$TMP/err" ||
      { fail "orchestrate $whose exited non-zero with an agent's variables: $(cat "$TMP/err")"; continue; }
    # env's words: from after the login shell's to just before claude.
    words=()
    while IFS= read -r word; do words+=("$word"); done < <(jq -r '.[(index("--") + 1):] | .[4:index("claude")][]' "$TMP/hc-run.json")
    [ "${words[0]:-}" = env ] || { fail "the chat for $whose is not started through env: $(hc_run_argv)"; continue; }
    for word in CLAUDE_CODE_AGENT OCNUS_CARD OCNUS_SPACE; do
      grep -qxF -- "-u $word" <<< "$(printf '%s %s\n' "${words[@]:1}")" ||
        fail "the chat for $whose does not leave $word out: ${words[*]}"
    done
    out=$(env "${agent[@]}" "${words[@]}" "$E" task answer demo ABC-9 1 approve 2>&1) || true
    case $out in *"$said"*) fail "task answer was refused as from an agent under the chat's env words for $whose: $out" ;; esac
  done
}

# --- what it says no to -----------------------------------------------------

# No space, an unknown option, two actions at once, a space with --dashboard
# beside it, the Dashboard's key as a space, and --close with no chat each
# say why, in one line, as for `ocnus brainstorm`, naming orchestrate, and
# start nothing. `ocnus help` lists both forms, and both forms of
# `ocnus admin` too.
case_orchestrate_says_why_it_cannot() {
  chat_demo
  local kind whose
  "$E" orchestrate demo --dashboard >"$TMP/out" 2>"$TMP/err" && fail "orchestrate took a space and --dashboard at once"
  said_why "orchestrate takes one space, or --dashboard in its place" "a space and --dashboard"
  "$E" orchestrate _dashboard --json >"$TMP/out" 2>"$TMP/err" && fail "orchestrate took the Dashboard's key for a space"
  said_why "no space called '_dashboard'" "the Dashboard's key as a space"
  "$E" orchestrate --dashboard --close --json >"$TMP/out" 2>"$TMP/err" && fail "orchestrate --dashboard --close took no chat"
  said_why "The Dashboard's chats, each with its ID, are listed by: ocnus orchestrate --dashboard --json" "--close with no chat"
  "$E" orchestrate >"$TMP/out" 2>"$TMP/err" && fail "orchestrate with no space exited zero"
  said_why "usage: ocnus orchestrate <space> [--new | --close <chat> | --show <chat>] [--json], or: ocnus orchestrate --dashboard [--new | --close <chat> | --show <chat>] [--json]" "no space given"
  "$E" orchestrate demo --jsn >"$TMP/out" 2>"$TMP/err" && fail "orchestrate took an unknown option"
  said_why "unknown option for orchestrate: --jsn" "an unknown option"
  "$E" orchestrate demo --new --close chA --json >"$TMP/out" 2>"$TMP/err" && fail "orchestrate took --new and --close at once"
  said_why "orchestrate does one of --new, --close and --show at a time" "--new and --close at once"
  "$E" orchestrate nope --json >"$TMP/out" 2>"$TMP/err" && fail "found a chat for a space that does not exist"
  said_why "nope" "no such space"
  for kind in orchestrate admin; do
    for whose in '<space>' --dashboard; do
      case $("$E" help) in *"  ocnus $kind $whose [--new | --close <chat> | --show <chat>] [--json]"*) ;;
        *) fail "ocnus help does not list ocnus $kind $whose" ;; esac
    done
  done
}
