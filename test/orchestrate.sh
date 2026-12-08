# Tests for the Orchestrate chats: `ocnus orchestrate`, which keeps a space's
# Orchestrate chats with the code that keeps its Brainstorm chats
# (cli/lib/brainstorm.sh), each of the other kind: its name, its labels, its
# record, which kind's pill is picked, and what it is told
# (prompts/orchestrate.md). What the brainstorm mod draws of both kinds is in
# test/brainstorm.sh. chat_core stands in for hc, and no case starts a real
# claude. Sourced by test/run.sh.

. "${BASH_SOURCE[0]%/*}/shared/chats.sh"

# `orchestrate <space> --json`, which must exit zero, and print one line.
orch_json() {
  local out
  out=$("$E" orchestrate "$1" --json 2>"$TMP/err") || fail "orchestrate $1 --json exited non-zero: $(cat "$TMP/err")"
  printf '%s' "$out"
}

# The terminals named, of those chats set up, labelled as Orchestrate chats,
# as `ocnus orchestrate` labels each it starts: in what hc ls lists and in
# what hc get says of each.
as_orchestrate() {
  local t
  for t in "$@"; do
    jq -c --arg t "$t" '.terminals |= map(if .address == $t then .labels["ocnus.brainstorm.kind"] = "orchestrate" else . end)' \
      "$TMP/hc-ls.json" > "$TMP/hc-ls.next"
    mv "$TMP/hc-ls.next" "$TMP/hc-ls.json"
    if [ -f "$TMP/hc-get-$t.json" ]; then
      jq -c '.labels["ocnus.brainstorm.kind"] = "orchestrate" | .labels["ocnus.tab"] = "orchestrate: new"' \
        "$TMP/hc-get-$t.json" > "$TMP/hc-get-$t.next"
      mv "$TMP/hc-get-$t.next" "$TMP/hc-get-$t.json"
    fi
  done
}

# The record of the chats of demo, of both kinds, a line each, in the order
# of their tabs: ID, kind and number, with a | between.
kind_rows() {
  sqlite3 "$HOME/.config/ocnus/ocnus.db" "select id, kind, number from brainstorm where space = 'demo' order by rowid;" 2>&1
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
# Orchestrate chats.
case_orchestrate_starts_a_chat_beside_the_brainstorm_chat() {
  chat_demo
  chats t4:demo:live:chA
  local out id label
  chat_json demo >/dev/null
  rm -f "$TMP/hc-calls.log"
  out=$(orch_json demo)
  id=$(jq -r '.chats[0].id' <<< "$out" 2>&1)
  grep -Eqx 'ch[0-9a-f]{32}' <<< "$id" &&
    [ "$out" = "{\"space\":\"demo\",\"kind\":\"orchestrate\",\"picked\":null,\"showing\":\"$id\",\"chats\":[{\"id\":\"$id\",\"terminal\":\"t9\",\"name\":\"orchestrate: new\"}]}" ] ||
    fail "did not start an Orchestrate chat named orchestrate: new in t9, alone, as the one that shows: $out"
  [ "$(hc_calls | grep -v '^server ' | head -n 1)" = 'ls --json --label ocnus.brainstorm=demo --label ocnus.brainstorm.kind=orchestrate' ] ||
    fail "did not ask herdr-core for the space's Orchestrate chats alone: $(hc_calls)"
  [ "$(hc_runs)" = 1 ] || fail "expected one hc run, got $(hc_runs): $(hc_calls)"
  [ "$(run_opt --name)" = orchestrate-demo ] || fail "the chat is not named orchestrate-demo: $(hc_run_opts)"
  [ "$(run_opt --cwd)" = "$P/demo" ] || fail "the chat is not in the space's folder: $(hc_run_opts)"
  [ "$(hc_run_label ocnus.brainstorm)" = demo ] && [ "$(hc_run_label ocnus.brainstorm.chat)" = "$id" ] &&
    [ "$(hc_run_label ocnus.brainstorm.kind)" = orchestrate ] && [ "$(hc_run_label ocnus.tab)" = 'orchestrate: new' ] &&
    grep -Eqx 'tb[0-9a-f]{32}' <<< "$(hc_run_label herdr.tab)" && [ -n "$(hc_run_label herdr.space)" ] ||
    fail "the chat is not labelled as demo's Orchestrate chat, in a new tab named orchestrate: new: $(hc_run_opts)"
  for label in ocnus.space ocnus.card; do
    [ -z "$(hc_run_label "$label")" ] || fail "the chat has the label $label: $(hc_run_opts)"
  done
  [ "$(jq '[.[:index("--")][] | select(. == "--label")] | length' "$TMP/hc-run.json")" = 6 ] ||
    fail "the chat has labels besides its own, its kind's and its tab's: $(hc_run_opts)"
  [ "$(kind_rows)" = "chA|brainstorm|1
$id|orchestrate|1" ] || fail "did not record the chat as Orchestrate chat 1 beside Brainstorm chat 1: $(kind_rows)"
  [ "$(sqlite3 "$HOME/.config/ocnus/ocnus.db" "select coalesce(shown, 'none') from brainstorm where id = '$id';" 2>&1)" = none ] ||
    fail "a chat that started by itself was recorded as the pill picked"
  # Both run: neither command lists the other's, nor starts one.
  chats t4:demo:live:chA "t9:demo:live:$id"
  as_orchestrate t9
  [ "$(listed "$(chat_json demo)")" = '[["chA","t4","brainstorm: new"]]' ] ||
    fail "brainstorm listed an Orchestrate chat: $(chat_json demo)"
  [ "$(listed "$(orch_json demo)")" = "[[\"$id\",\"t9\",\"orchestrate: new\"]]" ] ||
    fail "orchestrate did not list its chat alone: $(orch_json demo)"
  [ "$(hc_runs)" = 1 ] || fail "started a chat where one of its kind runs: $(hc_calls)"
  out=$("$E" orchestrate demo 2>&1) || fail "orchestrate exited non-zero: $out"
  case $out in "The Orchestrate chats of 'demo', each in a tab of the space named after it"*'  orchestrate: new, in terminal t9. To see it here: hc attach t9'*) ;;
    *) fail "did not name the Orchestrate chats in the words: $out" ;; esac
}

# An Orchestrate chat is named as a Brainstorm chat is, with orchestrate: in
# place of brainstorm:: orchestrate: new until it has been written to, then
# orchestrate: and its topic, which Claude Code titles its terminal with, and
# which its row records, so it keeps that name while its terminal's title
# gives it none.
case_orchestrate_names_each_chat_by_its_topic() {
  chat_demo
  chats 't4:demo:live:chO:Claude Code' t5:demo:live:chP
  as_orchestrate t4 t5
  local out
  out=$(orch_json demo)
  [ "$(listed "$out")" = '[["chO","t4","orchestrate: new"],["chP","t5","orchestrate: new"]]' ] ||
    fail "did not name the chats nobody has written to orchestrate: new: $out"
  chats "t4:demo:live:chO:What is stuck" t5:demo:live:chP
  as_orchestrate t4 t5
  out=$(orch_json demo)
  [ "$(listed "$out")" = '[["chO","t4","orchestrate: What is stuck"],["chP","t5","orchestrate: new"]]' ] ||
    fail "did not name chat 1 orchestrate: and its topic: $out"
  chats "t4:demo:live:chO:Claude Code" t5:demo:live:chP
  as_orchestrate t4 t5
  [ "$(listed "$(orch_json demo)" | jq -c '.[0]')" = '["chO","t4","orchestrate: What is stuck"]' ] ||
    fail "did not name the chat after the topic its row recorded: $(orch_json demo)"
  [ "$(hc_runs)" = 0 ] || fail "started a chat with two running: $(hc_calls)"
}

# A live terminal of the space that hc cannot say more of is a chat of the
# kind it is listed as: `ocnus brainstorm` asks herdr-core whether it is an
# Orchestrate chat, and leaves it out when it is, so it neither lists it nor
# takes it for a Brainstorm chat that runs, and starts one; while
# `ocnus orchestrate` lists it as its own, with the row it may be.
case_orchestrate_keeps_a_chat_hc_cannot_say_more_of_apart() {
  chat_demo
  chats t5:demo:live:chO
  as_orchestrate t5
  orch_json demo >/dev/null
  rm "$TMP/hc-get-t5.json"
  local out
  out=$(chat_json demo)
  [ "$(listed "$out" | jq -c 'map(.[1:])')" = '[["t9","brainstorm: new"]]' ] ||
    fail "brainstorm took an Orchestrate chat hc cannot say more of for its own: $out"
  [ "$(hc_runs)" = 1 ] || fail "did not start a Brainstorm chat beside the Orchestrate chat: $(hc_calls)"
  grep -qx 'ls --json --label ocnus.brainstorm=demo --label ocnus.brainstorm.kind=orchestrate' <<< "$(hc_calls)" ||
    fail "did not ask herdr-core which chats are Orchestrate chats: $(hc_calls)"
  out=$(orch_json demo)
  [ "$(listed "$out")" = '[["chO","t5","orchestrate: new"]]' ] || fail "orchestrate did not list its chat hc cannot say more of: $out"
  [ "$(kind_rows | grep -c '|orchestrate|')" = 1 ] || fail "forgot the Orchestrate chat hc cannot say more of: $(kind_rows)"
}

# --- several chats ----------------------------------------------------------

# --new starts another Orchestrate chat, chat 2 of its kind, named
# orchestrate-demo-2, which is listed last, shows, and picks its pill. --close
# ends one, as for a Brainstorm chat, and refuses a Brainstorm chat, as
# `ocnus brainstorm` refuses an Orchestrate chat, each changing nothing.
# Closing the last starts a new chat 1 in its place, which keeps the pill
# picked when it was: when the Brainstorm pill was picked, it still is.
case_orchestrate_new_and_close() {
  chat_demo
  stub_sleep
  chats t4:demo:live:chA t5:demo:live:chO
  as_orchestrate t5
  chat_doing t5 working
  local out id
  orch_json demo >/dev/null
  chat_json demo >/dev/null
  out=$("$E" orchestrate demo --new --json 2>"$TMP/err") || fail "orchestrate --new exited non-zero: $(cat "$TMP/err")"
  id=$(jq -r '.chats[1].id' <<< "$out")
  [ "$(listed "$out" | jq -c 'map(.[1:])')" = '[["t5","orchestrate: new"],["t9","orchestrate: new"]]' ] &&
    [ "$(jq -r .showing <<< "$out")" = "$id" ] && [ "$(pill_of "$out")" = '["orchestrate","orchestrate"]' ] ||
    fail "did not list the new chat last, showing, with its pill picked: $out"
  [ "$(run_opt --name)" = orchestrate-demo-2 ] && [ "$(hc_run_label ocnus.brainstorm.kind)" = orchestrate ] ||
    fail "the new chat is not Orchestrate chat 2: $(hc_run_opts)"
  [ "$(pill_of "$(chat_json demo)")" = '["brainstorm","orchestrate"]' ] ||
    fail "brainstorm's answer does not say the Orchestrate pill is picked: $(chat_json demo)"
  # Each refuses the other's chat.
  rm -f "$TMP/hc-calls.log" "$TMP/hc-run.json"
  "$E" orchestrate demo --close chA --json >"$TMP/out" 2>"$TMP/err" && fail "orchestrate closed a Brainstorm chat"
  said_why "'chA' is not an Orchestrate chat of 'demo'. Its chats are listed by: ocnus orchestrate demo" "--close of a Brainstorm chat"
  "$E" orchestrate demo --show chA --json >"$TMP/out" 2>"$TMP/err" && fail "orchestrate showed a Brainstorm chat"
  said_why "'chA' is not an Orchestrate chat of 'demo'" "--show of a Brainstorm chat"
  "$E" brainstorm demo --close chO --json >"$TMP/out" 2>"$TMP/err" && fail "brainstorm closed an Orchestrate chat"
  said_why "'chO' is not a Brainstorm chat of 'demo'. Its chats are listed by: ocnus brainstorm demo" "--close of an Orchestrate chat"
  ! grep -Eq '^(kill|send) ' <<< "$(hc_calls)" || fail "ended a chat it was refused: $(hc_calls)"
  # --close ends one.
  chats t4:demo:live:chA t5:demo:live:chO "t9:demo:live:$id"
  as_orchestrate t5 t9
  chat_doing t9 working
  out=$("$E" orchestrate demo --close "$id" --json 2>"$TMP/err") || fail "orchestrate --close exited non-zero: $(cat "$TMP/err")"
  grep -qx 'kill t9' <<< "$(hc_calls)" || fail "did not end the chat it closed: $(hc_calls)"
  [ "$(listed "$out")" = '[["chO","t5","orchestrate: new"]]' ] && [ "$(pill_of "$out")" = '["orchestrate","orchestrate"]' ] ||
    fail "did not answer with the chat left, showing, with its pill still picked: $out"
  # Closing the last starts a new one, and the pill stays.
  chats t4:demo:live:chA t5:demo:live:chO
  as_orchestrate t5
  chat_doing t5 working
  out=$("$E" orchestrate demo --close chO --json 2>"$TMP/err") || fail "orchestrate --close exited non-zero: $(cat "$TMP/err")"
  [ "$(listed "$out" | jq -c 'map(.[1:])')" = '[["t9","orchestrate: new"]]' ] && [ "$(pill_of "$out")" = '["orchestrate","orchestrate"]' ] ||
    fail "closing the last did not start a new one, with its pill still picked: $out"
  [ "$(run_opt --name)" = orchestrate-demo ] || fail "the new chat is not Orchestrate chat 1: $(hc_run_opts)"
  [ "$(pill_of "$(chat_json demo)")" = '["brainstorm","orchestrate"]' ] ||
    fail "brainstorm's answer does not say the Orchestrate pill is picked: $(chat_json demo)"
  # With the Brainstorm pill picked, closing the last Orchestrate chat leaves it so.
  id=$(jq -r '.chats[0].id' <<< "$out")
  "$E" brainstorm demo --show chA --json >/dev/null 2>"$TMP/err" || fail "brainstorm --show exited non-zero: $(cat "$TMP/err")"
  chats t4:demo:live:chA "t9:demo:live:$id"
  as_orchestrate t9
  chat_doing t9 working
  out=$("$E" orchestrate demo --close "$id" --json 2>"$TMP/err") || fail "orchestrate --close exited non-zero: $(cat "$TMP/err")"
  [ "$(listed "$out" | jq -c 'map(.[1:])')" = '[["t9","orchestrate: new"]]' ] && [ "$(pill_of "$out")" = '["orchestrate","brainstorm"]' ] ||
    fail "closing the last Orchestrate chat with the Brainstorm pill picked moved the pill: $out"
  [ "$(pill_of "$(chat_json demo)")" = '["brainstorm","brainstorm"]' ] || fail "the Brainstorm pill is no longer picked: $(chat_json demo)"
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
# name and the same chat showing, and with the pill as it was.
case_orchestrate_brings_back_each_chat_after_a_restart() {
  chat_demo
  hc_numbers_runs
  chats t4:demo:live:chA 't5:demo:live:chO:What is stuck' t6:demo:live:chP
  as_orchestrate t5 t6
  chat_json demo >/dev/null
  orch_json demo >/dev/null
  chat_session chA sA kept
  chat_session chO sO kept
  chat_session chP sP kept
  "$E" orchestrate demo --show chP --json >/dev/null 2>"$TMP/err" || fail "orchestrate --show exited non-zero: $(cat "$TMP/err")"
  restart
  rm -f "$TMP/hc-runs.jsonl"
  local out got
  out=$(orch_json demo)
  [ "$out" = '{"space":"demo","kind":"orchestrate","picked":"orchestrate","showing":"chP","chats":[{"id":"chO","terminal":"t11","name":"orchestrate: What is stuck"},{"id":"chP","terminal":"t12","name":"orchestrate: new"}]}' ] ||
    fail "did not bring back the two Orchestrate chats, in order, with their names, chat 2 showing and the pill picked: $out"
  got=$(jq -c '.[:index("--")] as $o | .[(index("--") + 1):] as $c
    | [$o[($o | index("--name")) + 1], ($o | map(select(startswith("ocnus.brainstorm."))) ),
      ($c | map(select(startswith("--resume=") or startswith("--session-id="))))]' "$TMP/hc-runs.jsonl" 2>&1)
  [ "$got" = '["orchestrate-demo",["ocnus.brainstorm.chat=chO","ocnus.brainstorm.kind=orchestrate"],["--resume=sO"]]
["orchestrate-demo-2",["ocnus.brainstorm.chat=chP","ocnus.brainstorm.kind=orchestrate"],["--resume=sP"]]' ] ||
    fail "did not start each Orchestrate chat again under its name and labels, carrying its session on: $got"
  out=$(chat_json demo)
  [ "$(listed "$out" | jq -c 'map(.[:1])')" = '[["chA"]]' ] && [ "$(pill_of "$out")" = '["brainstorm","orchestrate"]' ] ||
    fail "did not bring back the Brainstorm chat, with the pill left as it was: $out"
}

# --- what the chat is told --------------------------------------------------

# claude is told prompts/orchestrate.md, with the space's name, its repos and
# its teams filled in, may read each repo that is on this machine, has none
# of its tools that change files, and runs on the account billing names, as
# a Brainstorm chat does.
case_orchestrate_tells_the_chat_its_space() {
  chat_demo
  SHELL=/bin/zsh "$E" orchestrate demo --json >/dev/null 2>"$TMP/err" || fail "orchestrate exited non-zero: $(cat "$TMP/err")"
  local prompt want
  prompt=$(chat_prompt)
  [ -n "$prompt" ] || { fail "claude was given no --append-system-prompt=: $(hc_run_argv)"; return; }
  for want in "Orchestrate chat of the ocnus space \`demo\`" "- api: $HOME/Dev/api" "- gone: $HOME/Dev/gone (not on this machine)" \
      "The space's Linear teams: ABC." 'ocnus task log demo' 'ocnus task asks demo' "ocnus linear new demo 'Export orders as CSV'"; do
    case $prompt in *"$want"*) ;; *) fail "the prompt does not have '$want': $prompt" ;; esac
  done
  case $prompt in *'{space}'* | *'{repos}'* | *'{teams}'*) fail "the prompt has a mark not filled in: $prompt" ;; esac
  want=$(jq -cn --arg prompt "--append-system-prompt=$prompt" --arg api "--add-dir=$HOME/Dev/api" \
    --arg web "--add-dir=$HOME/Dev/web" --arg set "--settings={\"statusLine\":{\"type\":\"command\",\"command\":\"$(CHAT_LINE | sed 's/"/\\"/g')\"}}" '
    ["/bin/zsh", "-lic", "exec \"$@\"", "/bin/zsh", "env", "-u", "ANTHROPIC_API_KEY", "-u", "ANTHROPIC_AUTH_TOKEN",
     "claude", $prompt, $api, $web, "--disallowedTools=Edit,Write,NotebookEdit", $set]')
  [ "$(hc_run_argv)" = "$want" ] || fail "the chat's command is not as wanted: $(hc_run_argv)"
}

# The prompt says what the chat is: the space's Orchestrate chat, which says
# what is stuck and why, from `ocnus task log` and `ocnus task asks`, and the
# open pull requests the merge questions list, naming each card that waits
# on the human, has failed, has no agent running or has a pull request in
# conflict; which reads the repos and never changes them; which is not a
# card's agent; and which makes and changes cards as a Brainstorm chat does,
# with `ocnus linear new`, `ocnus linear type` and `ocnus linear edit`, only
# when the human asks. It answers no agent and starts no session, which
# later cards bring, and starts no card.
case_orchestrate_prompt_says_what_the_chat_is() {
  local f=$ROOT/prompts/orchestrate.md text want
  [ -f "$f" ] || { fail "there is no prompts/orchestrate.md"; return; }
  text=$(tr '\n' ' ' < "$f")
  for want in 'Orchestrate chat of the ocnus space `{space}`' 'tell them what is stuck and why' '{repos}' \
      'Never change them' 'no commits' "The space's Linear teams: {teams}" "You are not a card's agent" \
      'you record no hand-off with `ocnus task handoff`' 'you run no `sdlc-` skill' \
      'you never run `ocnus task start` or any step of the build phase' \
      'read the space as it is now, every time' 'ocnus task log {space}' 'ocnus task asks {space}' \
      '`pull requests:` line' 'gh pr view <link> --json state,mergeable' \
      'a card that waits on the human' 'a card that has failed' 'a card with no agent running' \
      'a card with a pull request in conflict' 'answer no agent'"'"'s question yourself' \
      'start, close, restart or resume no session' \
      'Make a card only when the human asks for one' 'ocnus linear new {space}' '--team <key>' \
      'Change a card only when the human asks, and only a card they name' 'ocnus linear read <card ID>' \
      'ocnus linear type <card ID> ' 'ocnus linear edit <card ID> --title ' \
      'the command keeps the sections as they are' 'try no other way to change the card: no Linear tools' \
      'You start no card' '`ocnus space ls` and `ocnus space team {space}`'; do
    case $text in *"$want"*) ;; *) fail "prompts/orchestrate.md does not say '$want'" ;; esac
  done
  case $text in *'ocnus task new'*) fail "prompts/orchestrate.md names ocnus task new, but the Orchestrate chat starts no card" ;; esac
}

# --- what it says no to -----------------------------------------------------

# The Dashboard has no Orchestrate chat yet: --dashboard says so, naming the
# Dashboard's Brainstorm chats, and starts nothing. No space, an unknown
# option, and two actions at once each say why, in one line, as for
# `ocnus brainstorm`, naming orchestrate.
case_orchestrate_says_why_it_cannot() {
  chat_demo
  "$E" orchestrate --dashboard --json >"$TMP/out" 2>"$TMP/err" && fail "orchestrate --dashboard exited zero"
  said_why "the Dashboard has no Orchestrate chat yet: its Brainstorm chats are listed by: ocnus brainstorm --dashboard" "--dashboard"
  "$E" orchestrate demo --dashboard >"$TMP/out" 2>"$TMP/err" && fail "orchestrate demo --dashboard exited zero"
  said_why "the Dashboard has no Orchestrate chat yet" "a space and --dashboard"
  "$E" orchestrate >"$TMP/out" 2>"$TMP/err" && fail "orchestrate with no space exited zero"
  said_why "usage: ocnus orchestrate <space> [--new | --close <chat> | --show <chat>] [--json]" "no space given"
  "$E" orchestrate demo --jsn >"$TMP/out" 2>"$TMP/err" && fail "orchestrate took an unknown option"
  said_why "unknown option for orchestrate: --jsn" "an unknown option"
  "$E" orchestrate demo --new --close chA --json >"$TMP/out" 2>"$TMP/err" && fail "orchestrate took --new and --close at once"
  said_why "orchestrate does one of --new, --close and --show at a time" "--new and --close at once"
  "$E" orchestrate nope --json >"$TMP/out" 2>"$TMP/err" && fail "found a chat for a space that does not exist"
  said_why "nope" "no such space"
  case $("$E" help) in *'  ocnus orchestrate <space> [--new | --close <chat> | --show <chat>] [--json]'*) ;;
    *) fail "ocnus help does not list ocnus orchestrate" ;; esac
}
