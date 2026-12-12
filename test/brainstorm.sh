# Tests for the Brainstorm chats: `ocnus brainstorm`, which keeps a record of
# a space's chats, or with --dashboard of the Dashboard's, finds them in
# herdr-core, starts one there and ends one (cli/lib/brainstorm.sh), what
# each chat is told (prompts/brainstorm.md, and for the Dashboard's
# prompts/brainstorm-dashboard.md), the brainstorm mod that shows them as
# tabs on the vibe layout (herdr/mods/brainstorm), and what the docs say of
# a chat starting a card. chat_core stands in for hc, and no case starts a
# real claude. Sourced by test/run.sh.

. "${BASH_SOURCE[0]%/*}/shared/chats.sh"

# --- starting the chat ------------------------------------------------------

# A space with no chat running gets one, chat 1, named brainstorm: new:
# herdr-core is asked for the space's chats first, then runs one terminal,
# in the space's folder, with the chat's name and label, its chat label with
# a new ID, and the labels of its tab, named brainstorm: new as the chat is,
# in a new Herdr space here, as no agent is in one, in the background, as no
# terminal's child, and with no --keep, so the terminal ends with the chat.
# It has neither ocnus.space nor ocnus.card. It runs the harness in the
# human's login shell, which exec hands it over to, with a Claude session ID
# of its own, which is recorded with the chat, with the machine's boot, and
# not as shown in the space: a chat that starts by itself picks no pill, so
# none is picked yet. The command lists the chat, as the one that shows, as
# one line of JSON with --json, or as lines to read.
case_brainstorm_starts_a_chat_in_a_space_with_none() {
  chat_demo
  local out want got id
  out=$(SHELL=/bin/zsh "$E" brainstorm demo --json 2>"$TMP/err") || fail "brainstorm exited non-zero: $(cat "$TMP/err")"
  id=$(jq -r '.chats[0].id' <<< "$out" 2>&1)
  grep -Eqx 'ch[0-9a-f]{32}' <<<"$id" &&
    [ "$out" = "{\"space\":\"demo\",\"kind\":\"brainstorm\",\"picked\":null,\"showing\":\"$id\",\"chats\":[{\"id\":\"$id\",\"terminal\":\"t9\",\"name\":\"brainstorm: new\"}]}" ] ||
    fail "did not say it started a chat named brainstorm: new in t9, with a new ID, as the one that shows: $out"
  [ "$(hc_runs)" = 1 ] || fail "expected one hc run, got $(hc_runs): $(hc_calls)"
  [ "$(hc_calls | grep -v '^server ' | head -n 1)" = 'ls --json --label ocnus.brainstorm=demo' ] ||
    fail "did not look for the space's chats before it started one: $(hc_calls)"
  want=$(jq -cn --arg dir "$P/demo" --arg chat "ocnus.brainstorm.chat=$id" \
    '["--bg", "--json", "--no-parent", "--name", "brainstorm-demo", "--cwd", $dir, "--label", "ocnus.brainstorm=demo",
      "--label", $chat, "--label", "herdr.space=<new id>", "--label", "herdr.tab=<new id>", "--label", "ocnus.tab=brainstorm: new"]')
  # The ids are new at each start.
  got=$(hc_run_opts | jq -c 'map(sub("^herdr\\.space=sp[0-9a-f]{32}$"; "herdr.space=<new id>")
    | sub("^herdr\\.tab=tb[0-9a-f]{32}$"; "herdr.tab=<new id>"))')
  [ "$got" = "$want" ] || fail "hc run's options are not the chat's: $(hc_run_opts)"
  case $(hc_run_opts) in *--keep*) fail "hc keeps the chat's terminal, which a restart brings back as a bare shell: $(hc_run_opts)" ;; esac
  # shellcheck disable=SC2016
  jq -e '.[:4] == ["/bin/zsh", "-lic", "exec \"$@\"", "/bin/zsh"] and index("claude") != null' \
    <<< "$(hc_run_argv)" >/dev/null || fail "does not run the harness in the login shell, by exec: $(hc_run_argv)"
  grep -Eqx '[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}' "$TMP/hc-session" ||
    fail "claude was not given a session ID of its own: $(jq -c . "$TMP/hc-run.json")"
  [ "$(chat_rows)" = "$id|1|0|$(cat "$TMP/hc-session")" ] || fail "did not record chat 1 with its session: $(chat_rows)"
  [ "$(sqlite3 "$HOME/.config/ocnus/ocnus.db" 'select boot, shown from brainstorm;' 2>&1)" = 'boot-1|' ] ||
    fail "did not record chat 1 under the machine's boot, and not as shown in the space: $(chat_rows)"
  [ -z "$(cat "$TMP/claude-calls.log" 2>/dev/null)" ] || fail "ran claude itself, not in herdr-core"
  out=$("$E" brainstorm demo 2>&1) || fail "brainstorm exited non-zero: $out"
  case $out in
    *"Brainstorm chats of 'demo', each in a tab of the space named after it"*'Started brainstorm: new, in terminal t9'*'hc attach t9'*) ;;
    *) fail "did not say it started the chat, where, and how to see it: $out" ;; esac
  [ "$(printf '%s\n' "$out" | tail -n 1)" = 'The one that shows: brainstorm: new, in terminal t9.' ] ||
    fail "did not end by saying which chat shows, and its terminal: $out"
}

# The chat runs in a tab of the space, named brainstorm: new as the chat is,
# so that the Herdr app shows it, and its agent block can: its terminal has
# Herdr's own labels, herdr.space and herdr.tab, which make the app show a
# terminal it did not start as a tab of that space, and ocnus.tab, which has
# the names mod name the tab. The tab is new at each start. While the app is
# open, the space is the open one on this computer whose folder is the
# space's, and not another machine's of the same folder. Otherwise it is the
# one the space's agents are in, as for an agent started with the app
# closed, or a new one when they are in none.
case_brainstorm_starts_the_chat_in_a_tab_of_the_space() {
  chat_demo
  local out tab
  out=$(chat_json demo)
  [ "$(listed "$out" | jq -c 'map(.[1:])')" = '[["t9","brainstorm: new"]]' ] || fail "did not start the chat: $out"
  [ "$(hc_run_label ocnus.tab)" = 'brainstorm: new' ] || fail "the chat's tab is not named brainstorm: new: $(hc_run_opts)"
  grep -Eqx 'sp[0-9a-f]{32}' <<<"$(hc_run_label herdr.space)" ||
    fail "the chat is not in a new Herdr space, with no agent in one: $(hc_run_opts)"
  tab=$(hc_run_label herdr.tab)
  grep -Eqx 'tb[0-9a-f]{32}' <<<"$tab" || fail "the chat is not in a tab of its own: $(hc_run_opts)"
  case $(hc_run_opts) in *--keep*) fail "hc keeps the chat's terminal, which a restart brings back as a bare shell: $(hc_run_opts)" ;; esac
  # The space's agents are in a Herdr space already.
  core_terminals ABC-122:t1
  hc_term t1 working
  jq -c '.labels["herdr.space"] = "sp0123456789abcdef0123456789abcdef"' "$TMP/hc-get-t1.json" > "$TMP/hc-get-t1.next"
  mv "$TMP/hc-get-t1.next" "$TMP/hc-get-t1.json"
  chat_json demo >/dev/null
  [ "$(hc_run_label herdr.space)" = sp0123456789abcdef0123456789abcdef ] ||
    fail "the chat is not in the Herdr space of the space's agents: $(hc_run_opts)"
  [ "$(hc_run_label herdr.tab)" != "$tab" ] || fail "a second chat went in the first one's tab: $(hc_run_opts)"
  # The app is open, with a space in demo's folder, and another machine's
  # space of that folder listed first.
  herdr_tabs ABC-122:t1
  jq --arg dir "$(cd -P "$P/demo" && pwd)" \
    '.spaces = [{id: "vps/sp-far", name: "demo", folder: $dir, machine: "vps", tabs: []}] + .spaces' \
    "$TMP/herdr-ls.json" > "$TMP/herdr-ls.next"
  mv "$TMP/herdr-ls.next" "$TMP/herdr-ls.json"
  herdr_as running
  chat_json demo >/dev/null
  [ "$(hc_run_label herdr.space)" = sp-demo ] || fail "the chat is not in the open space of demo's folder: $(hc_run_opts)"
  [ "$(hc_run_label ocnus.tab)" = 'brainstorm: new' ] || fail "the chat's tab is not named brainstorm: new: $(hc_run_opts)"
  # The app is open, with no space in demo's folder.
  jq '.spaces |= map(select(.id != "sp-demo" and .id != "vps/sp-far"))' "$TMP/herdr-ls.json" > "$TMP/herdr-ls.next"
  mv "$TMP/herdr-ls.next" "$TMP/herdr-ls.json"
  chat_json demo >/dev/null
  [ "$(hc_run_label herdr.space)" = sp0123456789abcdef0123456789abcdef ] ||
    fail "with no space of demo's folder open, the chat is not where the space's agents are: $(hc_run_opts)"
  [ "$(hc_runs)" = 4 ] || fail "expected four hc runs, got $(hc_runs): $(hc_calls)"
}

# Once the chat has ended, such as when the human exits it, herdr-core
# lists no live terminal with its label, and a new one is started, with a
# new ID. A chat hc lists as ended, as with --all, is not the chat either.
case_brainstorm_starts_one_again_after_the_chat_ended() {
  chat_demo
  local out id
  out=$(chat_json demo)
  id=$(jq -r '.chats[0].id' <<< "$out")
  [ "$(listed "$out" | jq -c 'map(.[1:])')" = '[["t9","brainstorm: new"]]' ] && [ "$(hc_runs)" = 1 ] ||
    fail "did not start the first chat: $out"
  chats "t9:demo:live:$id"
  out=$(chat_json demo)
  [ "$(listed "$out")" = "[[\"$id\",\"t9\",\"brainstorm: new\"]]" ] || fail "did not find the chat running: $out"
  [ "$(hc_runs)" = 1 ] || fail "started a chat with one running: $(hc_calls)"
  chats "t9:demo:exited:$id"
  out=$(chat_json demo)
  [ "$(listed "$out" | jq -c 'map(.[1:])')" = '[["t9","brainstorm: new"]]' ] && [ "$(jq -r '.chats[0].id' <<< "$out")" != "$id" ] ||
    fail "did not start a new chat in place of the ended one: $out"
  [ "$(hc_runs)" = 2 ] || fail "expected a second hc run, got $(hc_runs): $(hc_calls)"
  rm "$TMP/hc-ls.json"
  out=$(chat_json demo)
  [ "$(listed "$out" | jq -c 'map(.[1:])')" = '[["t9","brainstorm: new"]]' ] || fail "did not start a chat once herdr-core listed none: $out"
  [ "$(hc_runs)" = 3 ] || fail "expected a third hc run, got $(hc_runs): $(hc_calls)"
}

# --- finding the chats that run ---------------------------------------------

# A chat that runs is found, and nothing is started. One started before
# chats were named brainstorm:, in a tab named Brainstorm, as the stand-in
# chats are, is listed by its new name, brainstorm: new, then brainstorm: and
# its topic once it has one, in the same terminal and with its labels as they
# were, so its conversation is kept.
case_brainstorm_finds_the_chat_that_is_running() {
  chat_demo
  chats t4:demo:live:chA
  local out
  out=$(chat_json demo)
  [ "$out" = '{"space":"demo","kind":"brainstorm","picked":null,"showing":"chA","chats":[{"id":"chA","terminal":"t4","name":"brainstorm: new"}]}' ] ||
    fail "did not give the chat that runs: $out"
  [ "$(chat_json demo)" = "$out" ] || fail "a second call gave another answer"
  [ "$(hc_runs)" = 0 ] || fail "started a chat with one running: $(hc_calls)"
  out=$("$E" brainstorm demo 2>&1) || fail "brainstorm exited non-zero: $out"
  case $out in *"Brainstorm chats of 'demo'"*'  brainstorm: new, in terminal t4'*'hc attach t4'*) ;;
    *) fail "did not say the chat runs, where, and how to see it: $out" ;; esac
  case $out in *Started*) fail "said it started the chat that runs: $out" ;; esac
  # Once it has a topic.
  chats 't4:demo:live:chA:Card naming'
  out=$(chat_json demo)
  [ "$out" = '{"space":"demo","kind":"brainstorm","picked":null,"showing":"chA","chats":[{"id":"chA","terminal":"t4","name":"brainstorm: Card naming"}]}' ] ||
    fail "did not give the chat that runs by brainstorm: and its topic: $out"
  [ "$(hc_runs)" = 0 ] || fail "started a chat with one running: $(hc_calls)"
  ! grep -Eq '^(label|keep|kill|send) ' <<<"$(hc_calls)" || fail "changed the chat that runs: $(hc_calls)"
}

# What `hc get` says of the chat t4: its labels, as a JSON object, and
# whether its keep is on.
chat_get() {
  printf '{"address":"t4","pid":4300,"state":"live","keep":%s,"labels":%s}\n' "$2" "$1" > "$TMP/hc-get-t4.json"
}
# The labels of a chat in its tab, in demo's Herdr space, named Brainstorm,
# as a chat started before chats were named brainstorm: has.
CHAT_IN_TAB='{"ocnus.brainstorm":"demo","ocnus.brainstorm.chat":"chA","ocnus.tab":"Brainstorm","herdr.space":"sp-demo","herdr.tab":"tb-Brainstorm"}'

# A chat that runs in no tab, as one an ocnus from before the chat had a tab
# started, is moved into one, which keeps its conversation: herdr-core gives
# it the labels of a new tab, named brainstorm: new, in the open space of
# demo's folder, and nothing is started. One with no chat label, as an ocnus
# from before several chats started, is given one with a new ID, in the same
# hc label, and recorded with no session. Found again, in its tab and with
# its ID, it keeps its labels and its number. When hc cannot say what the
# chat's labels are, it is left as it is, and is still given as the chat.
# When hc will not set them, it is listed this once, and not recorded.
case_brainstorm_moves_a_chat_in_no_tab_into_one() {
  chat_demo
  chats t4:demo:live
  chat_get '{"ocnus.brainstorm":"demo"}' false
  herdr_tabs ABC-122:t1
  herdr_as running
  local out id
  out=$(chat_json demo)
  id=$(jq -r '.chats[0].id' <<< "$out")
  grep -Eqx 'ch[0-9a-f]{32}' <<<"$id" && [ "$(listed "$out")" = "[[\"$id\",\"t4\",\"brainstorm: new\"]]" ] ||
    fail "did not give the chat that runs, with a new ID: $out"
  [ "$(hc_calls | grep -c '^label ')" = 1 ] || fail "expected one hc label, got: $(hc_calls)"
  grep -qx "label t4 herdr\.space=sp-demo herdr\.tab=tb[0-9a-f]\{32\} ocnus\.tab=brainstorm: new ocnus\.brainstorm\.chat=$id" <<<"$(hc_calls)" ||
    fail "did not move the chat into a tab of demo's open space, named brainstorm: new, with its new ID: $(hc_calls)"
  [ "$(chat_rows)" = "$id|1|0|" ] || fail "did not record the chat with its new ID and no session: $(chat_rows)"
  ! grep -q '^keep ' <<<"$(hc_calls)" || fail "changed the keep of a chat that had it off: $(hc_calls)"
  [ "$(hc_runs)" = 0 ] || fail "started a chat with one running: $(hc_calls)"
  # Found again, in its tab and with its ID: what hc label gave it.
  rm -f "$TMP/hc-calls.log"
  out=$(chat_json demo)
  [ "$(listed "$out")" = "[[\"$id\",\"t4\",\"brainstorm: new\"]]" ] || fail "did not give the chat in its tab as it was: $out"
  ! grep -Eq '^(label|keep|run) ' <<<"$(hc_calls)" || fail "changed a chat in its tab: $(hc_calls)"
  # hc cannot say what the chat is.
  rm -f "$TMP/hc-get-t4.json" "$TMP/hc-calls.log"
  out=$(chat_json demo)
  [ "$(listed "$out")" = "[[\"$id\",\"t4\",\"brainstorm: new\"]]" ] || fail "did not give the chat hc cannot say: $out"
  ! grep -Eq '^(label|keep|run) ' <<<"$(hc_calls)" || fail "changed a chat hc cannot say: $(hc_calls)"
  [ "$(chat_rows)" = "$id|1|0|" ] || fail "forgot the chat hc cannot say: $(chat_rows)"
  # hc will not label it, nor turn its keep off.
  chat_get '{"ocnus.brainstorm":"demo"}' true
  mv "$TMP/bin/hc" "$TMP/hc-core"
  { printf '#!/usr/bin/env bash\nT=%q\n' "$TMP"; cat <<'EOF'; } | stand_in "$TMP/bin/hc"
if [ "$1" = label ] || [ "$1" = keep ]; then
  printf '%s\n' "$*" >> "$T/hc-calls.log"
  echo '{"error":{"kind":"not_found","message":"no such terminal"}}' >&2
  exit 3
fi
exec "$T/hc-core" "$@"
EOF
  rm -f "$TMP/hc-calls.log"
  out=$("$E" brainstorm demo --json 2>"$TMP/err") || fail "brainstorm exited non-zero when hc would not label the chat"
  [ "$(listed "$out" | jq -c 'map(.[1:])')" = '[["t4","brainstorm: new"]]' ] || fail "did not give the chat hc would not label: $out"
  [ ! -s "$TMP/err" ] || fail "said something on stderr: $(cat "$TMP/err")"
  [ -z "$(chat_rows)" ] || fail "recorded a chat hc would not label: $(chat_rows)"
  ! grep -q '^keep ' <<<"$(hc_calls)" || fail "went on to its keep once hc would not label the chat: $(hc_calls)"
  [ "$(hc_runs)" = 0 ] || fail "started a chat with one running: $(hc_calls)"
}

# Herdr turns core keep on for a terminal it takes into a tab, which would
# bring a bare shell back under the chat's label after a restart. Each time
# the chat is found with keep on, it is turned off again, and with it off it
# is left alone. A chat moved into a tab has its keep turned off too. One
# whose keep hc will not turn off is still given as the chat.
case_brainstorm_turns_off_the_keep_herdr_turns_on() {
  chat_demo
  chats t4:demo:live:chA
  chat_get "$CHAT_IN_TAB" true
  local out
  out=$(chat_json demo)
  [ "$(listed "$out")" = '[["chA","t4","brainstorm: new"]]' ] || fail "did not give the chat that runs: $out"
  [ "$(hc_calls | grep -c '^keep ')" = 1 ] && grep -qx 'keep t4 --off' <<<"$(hc_calls)" ||
    fail "did not turn the chat's keep off: $(hc_calls)"
  ! grep -q '^label ' <<<"$(hc_calls)" || fail "labelled a chat in its tab: $(hc_calls)"
  chat_get "$CHAT_IN_TAB" false
  rm -f "$TMP/hc-calls.log"
  chat_json demo >/dev/null
  ! grep -q '^keep ' <<<"$(hc_calls)" || fail "changed the keep of a chat that had it off: $(hc_calls)"
  # In no tab, with keep on.
  chat_get '{"ocnus.brainstorm":"demo"}' true
  rm -f "$TMP/hc-calls.log"
  chat_json demo >/dev/null
  grep -Eq '^label t4 herdr\.space=sp[0-9a-f]{32} ' <<<"$(hc_calls)" || fail "did not move the chat into a tab: $(hc_calls)"
  grep -qx 'keep t4 --off' <<<"$(hc_calls)" || fail "did not turn the keep off of a chat it moved: $(hc_calls)"
  # hc will not turn it off.
  chat_get "$CHAT_IN_TAB" true
  mv "$TMP/bin/hc" "$TMP/hc-core"
  { printf '#!/usr/bin/env bash\nT=%q\n' "$TMP"; cat <<'EOF'; } | stand_in "$TMP/bin/hc"
if [ "$1" = keep ]; then echo '{"error":{"kind":"busy","message":"try again"}}' >&2; exit 1; fi
exec "$T/hc-core" "$@"
EOF
  out=$("$E" brainstorm demo --json 2>"$TMP/err") || fail "brainstorm exited non-zero when hc would not turn the keep off"
  [ "$(listed "$out")" = '[["chA","t4","brainstorm: new"]]' ] || fail "did not give the chat: $out"
  [ ! -s "$TMP/err" ] || fail "said something on stderr: $(cat "$TMP/err")"
  [ "$(hc_runs)" = 0 ] || fail "started a chat with one running: $(hc_calls)"
}

# Another space's chat is not this one's: each space's has its own name and
# label. A long name is cut to the 32 characters hc takes, and two spaces
# whose names start alike still get names of their own.
case_brainstorm_keeps_each_spaces_chat_apart() {
  chat_demo
  space_made other
  chats t5:other:live:chO
  local out a b
  out=$(chat_json demo)
  [ "$(listed "$out" | jq -c 'map(.[1:])')" = '[["t9","brainstorm: new"]]' ] || fail "took another space's chat for demo's: $out"
  [ "$(run_opt --name)" = brainstorm-demo ] || fail "the chat is not named for demo: $(hc_run_opts)"
  [ "$(hc_run_label ocnus.brainstorm)" = demo ] || fail "the chat is not labelled as demo's: $(hc_run_opts)"
  out=$(chat_json other)
  [ "$out" = '{"space":"other","kind":"brainstorm","picked":null,"showing":"chO","chats":[{"id":"chO","terminal":"t5","name":"brainstorm: new"}]}' ] || fail "did not find other's chat: $out"
  [ "$(hc_runs)" = 1 ] || fail "started a chat for other, which has one: $(hc_calls)"
  space_made a-space-with-a-very-long-name-one
  space_made a-space-with-a-very-long-name-two
  chat_json a-space-with-a-very-long-name-one >/dev/null
  a=$(run_opt --name)
  chat_json a-space-with-a-very-long-name-two >/dev/null
  b=$(run_opt --name)
  for out in "$a" "$b"; do
    grep -Eqx '[a-z0-9_-]{1,32}' <<<"$out" || fail "'$out' is not a name hc takes"
    case $out in brainstorm-a-space-*) ;; *) fail "'$out' does not start with the space's name" ;; esac
  done
  [ "$a" != "$b" ] || fail "two spaces got the same name: $a"
}

# The Dashboard has chats of its own, which `brainstorm --dashboard` finds
# and starts as `brainstorm <space>` does a space's: one when none runs,
# chat 1, named brainstorm-_dashboard in herdr-core and labelled
# ocnus.brainstorm=_dashboard, a key no space can have, in the Dashboard's
# folder, which it makes, and in a new tab, named brainstorm: new, of the
# open Herdr space at that folder, and with neither ocnus.space nor
# ocnus.card; and none when one runs. --new starts another, and --close ends
# one. Its answer has "dashboard":true in place of a space, and its words say
# whose chats they are.
case_brainstorm_dashboard_has_chats_of_its_own() {
  chat_demo
  dashboard_open
  local dash=$HOME/.config/ocnus/dashboard out first second label
  [ ! -e "$dash" ] || fail "the Dashboard's folder is there before anything made it"
  out=$(chat_json --dashboard)
  [ "$(jq -c '[.dashboard, has("space"), (.chats | length)]' <<< "$out" 2>&1)" = '[true,false,1]' ] ||
    fail "did not answer with one chat of the Dashboard's: $out"
  first=$(jq -r '.chats[0].id' <<< "$out")
  grep -Eqx 'ch[0-9a-f]{32}' <<<"$first" || fail "the chat's ID is not a new one: $out"
  [ "$(jq -r .showing <<< "$out")" = "$first" ] || fail "the chat it started does not show: $out"
  [ "$(hc_runs)" = 1 ] || fail "expected one hc run, got $(hc_runs): $(hc_calls)"
  [ -d "$dash" ] || fail "did not make the Dashboard's folder"
  [ "$(run_opt --cwd)" = "$dash" ] || fail "the chat is not in the Dashboard's folder: $(hc_run_opts)"
  [ "$(run_opt --name)" = brainstorm-_dashboard ] || fail "the chat is not named brainstorm-_dashboard: $(hc_run_opts)"
  [ "$(hc_run_label ocnus.brainstorm)" = _dashboard ] || fail "the chat is not labelled as the Dashboard's: $(hc_run_opts)"
  [ "$(hc_run_label ocnus.brainstorm.chat)" = "$first" ] || fail "the chat's terminal is not labelled with its ID: $(hc_run_opts)"
  [ "$(hc_run_label herdr.space)" = sp-dash ] || fail "the chat is not in a tab of the Dashboard's Herdr space: $(hc_run_opts)"
  [ "$(hc_run_label ocnus.tab)" = 'brainstorm: new' ] && grep -Eqx 'tb[0-9a-f]{32}' <<<"$(hc_run_label herdr.tab)" ||
    fail "the chat is not in a new tab named brainstorm: new: $(hc_run_opts)"
  for label in ocnus.space ocnus.card; do
    [ -z "$(hc_run_label "$label")" ] || fail "the chat has the label $label: $(hc_run_opts)"
  done
  [ "$(chat_rows _dashboard | cut -d '|' -f 1-3)" = "$first|1|0" ] || fail "did not record the chat as the Dashboard's: $(chat_rows _dashboard)"
  # A chat runs: none is started.
  chats "t9:_dashboard:live:$first"
  out=$(chat_json --dashboard)
  [ "$(listed "$out" | jq -c 'map(.[1:])')" = '[["t9","brainstorm: new"]]' ] || fail "did not find the chat that runs: $out"
  [ "$(hc_runs)" = 1 ] || fail "started a second chat while one runs: $(hc_calls)"
  # --new starts another, which shows.
  out=$("$E" brainstorm --dashboard --new --json 2>"$TMP/err") || fail "brainstorm --dashboard --new exited non-zero: $(cat "$TMP/err")"
  [ "$(hc_runs)" = 2 ] || fail "--new did not start one chat: $(hc_calls)"
  [ "$(run_opt --name)" = brainstorm-_dashboard-2 ] || fail "the new chat is not named brainstorm-_dashboard-2: $(hc_run_opts)"
  second=$(jq -r '.chats[1].id' <<< "$out")
  [ "$(jq -c '[.dashboard, [.chats[].id] == ["'"$first"'", "'"$second"'"], .showing == "'"$second"'"]' <<< "$out" 2>&1)" = '[true,true,true]' ] ||
    fail "did not list the new chat last, showing, beside the one running: $out"
  # --close ends one, for good.
  chats "t9:_dashboard:live:$first" "t10:_dashboard:live:$second"
  out=$("$E" brainstorm --dashboard --close "$second" --json 2>"$TMP/err") ||
    fail "brainstorm --dashboard --close exited non-zero: $(cat "$TMP/err")"
  grep -qx 'kill t10' <<<"$(hc_calls)" || fail "did not end the chat it closed: $(hc_calls)"
  [ "$(listed "$out" | jq -c 'map(.[:2])')" = "[[\"$first\",\"t9\"]]" ] || fail "did not answer with the chat left: $out"
  [ "$(chat_rows _dashboard | cut -d '|' -f 1)" = "$first" ] || fail "did not forget the chat it closed: $(chat_rows _dashboard)"
  # The words.
  out=$("$E" brainstorm --dashboard 2>&1) || fail "brainstorm --dashboard exited non-zero: $out"
  case $out in "The Brainstorm chats of the Dashboard, each in a tab of the Dashboard named after it, which the vibe layout shows as tabs:"*'brainstorm: new, in terminal t9'*'The one that shows: brainstorm: new, in terminal t9.') ;;
    *) fail "did not say which chats are the Dashboard's: $out" ;; esac
}

# The Dashboard's chats are no space's, and a space's are not the Dashboard's:
# `brainstorm demo` lists none of the Dashboard's and `brainstorm --dashboard`
# none of demo's, nor starts one when only the other's runs, and neither
# closes or shows the other's. Each space's own chats are as they were left,
# with the same one showing, however the Dashboard's change. --dashboard
# takes the place of the space, and no space is called by the Dashboard's
# key.
case_brainstorm_keeps_the_dashboards_chats_apart() {
  chat_demo
  local out
  chats t4:demo:live:chA t5:demo:live:chB t6:_dashboard:live:chD
  out=$(chat_json demo)
  [ "$(listed "$out" | jq -c 'map(.[:2])')" = '[["chA","t4"],["chB","t5"]]' ] || fail "brainstorm demo listed another's chat: $out"
  "$E" brainstorm demo --show chB --json >/dev/null 2>"$TMP/err" || fail "brainstorm demo --show exited non-zero: $(cat "$TMP/err")"
  out=$(chat_json --dashboard)
  [ "$out" = '{"dashboard":true,"kind":"brainstorm","picked":null,"showing":"chD","chats":[{"id":"chD","terminal":"t6","name":"brainstorm: new"}]}' ] ||
    fail "brainstorm --dashboard did not list its own chat alone: $out"
  [ "$(hc_runs)" = 0 ] || fail "started a chat where one runs: $(hc_calls)"
  "$E" brainstorm --dashboard --new --json >/dev/null 2>"$TMP/err" || fail "brainstorm --dashboard --new exited non-zero: $(cat "$TMP/err")"
  [ "$(chat_rows | cut -d '|' -f 1 | tr '\n' ' ')" = 'chA chB ' ] || fail "the Dashboard's chats changed demo's record: $(chat_rows)"
  [ "$(showing demo)" = chB ] || fail "demo's chat that shows is not the one left showing: $(showing demo)"
  # Neither closes nor shows the other's.
  rm -f "$TMP/hc-calls.log" "$TMP/hc-run.json"
  "$E" brainstorm --dashboard --close chA --json >"$TMP/out" 2>"$TMP/err" && fail "the Dashboard closed demo's chat"
  said_why "'chA' is not a Brainstorm chat of the Dashboard. Its chats are listed by: ocnus brainstorm --dashboard" "--close of demo's chat"
  "$E" brainstorm --dashboard --show chA --json >"$TMP/out" 2>"$TMP/err" && fail "the Dashboard showed demo's chat"
  said_why "'chA' is not a Brainstorm chat of the Dashboard" "--show of demo's chat"
  "$E" brainstorm demo --close chD --json >"$TMP/out" 2>"$TMP/err" && fail "demo closed the Dashboard's chat"
  said_why "'chD' is not a Brainstorm chat of 'demo'. Its chats are listed by: ocnus brainstorm demo" "--close of the Dashboard's chat"
  ! grep -Eq '^(kill|send) ' <<<"$(hc_calls)" || fail "ended a chat it was refused: $(hc_calls)"
  # The Dashboard's key is no space, and --dashboard is not a space beside one.
  "$E" brainstorm _dashboard --json >"$TMP/out" 2>"$TMP/err" && fail "took the Dashboard's key for a space"
  said_why "no space called '_dashboard'" "the Dashboard's key as a space"
  "$E" brainstorm demo --dashboard --json >"$TMP/out" 2>"$TMP/err" && fail "took a space and --dashboard at once"
  said_why "brainstorm takes one space, or --dashboard in its place" "a space and --dashboard"
  "$E" brainstorm --dashboard --close --json >"$TMP/out" 2>"$TMP/err" && fail "brainstorm --dashboard --close took no chat"
  said_why "The Dashboard's chats, each with its ID, are listed by: ocnus brainstorm --dashboard --json" "--close with no chat"
  "$E" brainstorm >"$TMP/out" 2>"$TMP/err" && fail "brainstorm with no space exited zero"
  said_why "or: ocnus brainstorm --dashboard [--new | --close <chat> | --show <chat>] [--json]" "no space given"
}

# hc lets one live terminal hold a name. When it refuses chat 1's, a run
# started the chat since this one looked for it, and that chat is given: no
# second chat is started. As any chat that is found, it is moved into a tab
# when it is in none, as one an ocnus from before the chat had a tab started,
# and given a chat label when it has none.
case_brainstorm_never_starts_a_second_chat() {
  chat_demo
  # The stand-in hc, put behind one that has the other run's chat listed
  # by the time this run is refused.
  mv "$TMP/bin/hc" "$TMP/hc-core"
  { printf '#!/usr/bin/env bash\nT=%q\n' "$TMP"; cat <<'EOF'; } | stand_in "$TMP/bin/hc"
if [ "$1" = run ] && [ -f "$T/hc-ls.after-run.json" ]; then mv "$T/hc-ls.after-run.json" "$T/hc-ls.json"; fi
exec "$T/hc-core" "$@"
EOF
  touch "$TMP/hc-live-brainstorm-demo"
  chats t7:demo:live
  mv "$TMP/hc-ls.json" "$TMP/hc-ls.after-run.json"
  printf '%s\n' '{"address":"t7","pid":4300,"state":"live","keep":false,"labels":{"ocnus.brainstorm":"demo"}}' \
    > "$TMP/hc-get-t7.json"
  local out
  out=$(chat_json demo)
  [ "$(listed "$out" | jq -c 'map(.[1:])')" = '[["t7","brainstorm: new"]]' ] || fail "did not give the chat that holds the name: $out"
  [ ! -e "$TMP/hc-run.json" ] || fail "herdr-core started a terminal: $(cat "$TMP/hc-run.json")"
  [ "$(hc_calls | grep -c '^ls --json --label ocnus.brainstorm=demo$')" = 2 ] ||
    fail "did not look for the chat again once refused: $(hc_calls)"
  grep -Eqx 'label t7 herdr\.space=sp[0-9a-f]{32} herdr\.tab=tb[0-9a-f]{32} ocnus\.tab=brainstorm: new ocnus\.brainstorm\.chat=ch[0-9a-f]{32}' <<<"$(hc_calls)" ||
    fail "did not move the chat it was refused for into a tab, with a chat label: $(hc_calls)"
}

# --- several chats ----------------------------------------------------------

# Each chat of the space is listed, in the order the chats started, which is
# the order of their tabs, with its ID, its terminal and its name,
# brainstorm: new until it has a topic. A live terminal with a chat label and
# no row is recorded from its label, in the order herdr-core lists it, so the
# first two are numbered 1 and 2. With none of them shown yet, the first is
# the one that shows. Another space's chat is not listed. A second run gives
# the same answer, whatever order herdr-core lists them in, and starts
# nothing. The words list each chat with its name and terminal, and how to
# see it.
case_brainstorm_lists_each_chat_of_the_space() {
  chat_demo
  space_made other
  chats t4:demo:live:chA t5:demo:live:chB t6:other:live:chO
  local out want='{"space":"demo","kind":"brainstorm","picked":null,"showing":"chA","chats":[{"id":"chA","terminal":"t4","name":"brainstorm: new"},{"id":"chB","terminal":"t5","name":"brainstorm: new"}]}'
  out=$(chat_json demo)
  [ "$out" = "$want" ] || fail "did not list demo's two chats, in order: $out"
  [ "$(chat_rows)" = 'chA|1|0|
chB|2|0|' ] || fail "did not record the two chats, in order, with no session: $(chat_rows)"
  chats t5:demo:live:chB t6:other:live:chO t4:demo:live:chA
  [ "$(chat_json demo)" = "$want" ] || fail "a second call gave another answer: $(chat_json demo)"
  [ "$(hc_runs)" = 0 ] || fail "started a chat with two running: $(hc_calls)"
  out=$("$E" brainstorm demo 2>&1) || fail "brainstorm exited non-zero: $out"
  case $out in
    *"Brainstorm chats of 'demo'"*'brainstorm: new, in terminal t4'*'hc attach t4'*'brainstorm: new, in terminal t5'*'hc attach t5'*) ;;
    *) fail "did not list each chat with its name and terminal, and how to see it: $out" ;; esac
  case $out in *t6*) fail "listed another space's chat: $out" ;; esac
}

# A chat has the lowest number no other open chat of the space has, which
# the record keeps, so the chat started beside chats 1 and 3 is chat 2, and
# its terminal is named brainstorm-<space>-2, as chat 1's is
# brainstorm-<space>. Its name holds no number: each is brainstorm: new
# until it has a topic. A long space's names are cut to the 32 characters hc
# takes, its second chat's as its first's, and stay its own.
case_brainstorm_numbers_each_chat() {
  chat_demo
  chats t4:demo:live:chA t5:demo:live:chB t6:demo:live:chC
  chat_json demo >/dev/null
  chats t4:demo:live:chA t6:demo:live:chC
  local out first second long=a-space-with-a-very-long-name-one
  out=$(chat_json demo)
  [ "$(listed "$out")" = '[["chA","t4","brainstorm: new"],["chC","t6","brainstorm: new"]]' ] ||
    fail "did not list the two chats left once chat 2 ended: $out"
  [ "$(chat_rows | cut -d '|' -f 1,2 | tr '\n' ' ')" = 'chA|1 chC|3 ' ] ||
    fail "did not keep each chat's number once chat 2 ended: $(chat_rows)"
  out=$("$E" brainstorm demo --new --json 2>"$TMP/err") || fail "brainstorm --new exited non-zero: $(cat "$TMP/err")"
  [ "$(listed "$out" | jq -c 'map(.[1:])')" = '[["t4","brainstorm: new"],["t6","brainstorm: new"],["t9","brainstorm: new"]]' ] ||
    fail "did not list the chat started beside chats 1 and 3 last: $out"
  [ "$(chat_rows | cut -d '|' -f 2 | tr '\n' ' ')" = '1 3 2 ' ] ||
    fail "the chat started beside chats 1 and 3 is not number 2: $(chat_rows)"
  [ "$(run_opt --name)" = brainstorm-demo-2 ] || fail "chat 2 is not named brainstorm-demo-2: $(hc_run_opts)"
  space_made "$long"
  out=$(chat_json "$long")
  first=$(run_opt --name)
  chats "t7:$long:live:$(jq -r '.chats[0].id' <<< "$out")"
  out=$("$E" brainstorm "$long" --new --json 2>"$TMP/err") || fail "brainstorm --new exited non-zero: $(cat "$TMP/err")"
  [ "$(jq -r '.chats[-1].name' <<< "$out")" = 'brainstorm: new' ] &&
    [ "$(chat_rows "$long" | cut -d '|' -f 2 | tr '\n' ' ')" = '1 2 ' ] ||
    fail "the long space's second chat is not chat 2, named brainstorm: new: $out $(chat_rows "$long")"
  second=$(run_opt --name)
  for out in "$first" "$second"; do
    grep -Eqx '[a-z0-9_-]{1,32}' <<<"$out" || fail "'$out' is not a name hc takes"
    case $out in brainstorm-a-space-*) ;; *) fail "'$out' does not start with the space's name" ;; esac
  done
  [ "$first" != "$second" ] || fail "the long space's two chats got the same name: $first"
  case $second in *-2) ;; *) fail "the long space's second chat's name does not end with its number: $second" ;; esac
}

# Each chat's name starts with brainstorm:, which no card agent's tab does.
# Once a chat has been written to, the topic follows it: the title Claude
# Code gives its terminal, which `hc get` says. Until then Claude Code titles
# it Claude Code, and hc gives a terminal no program has titled an empty
# title, and either way the chat is named brainstorm: new, as a chat hc
# cannot say more of is. A chat takes its topic's name at the first run that
# finds it, in the same terminal and with the same ID, and keeps its number,
# so the chat --new starts beside three is number 4, and named brainstorm:
# new until it has a topic. A title is anyone's text: each control character
# in it becomes a space, so the answer stays one line, and a quote or a
# backslash is kept. The words name each chat as the JSON does. Its row
# records the topic's title, which names the chat once its terminal's title
# gives it no name again: while hc cannot say more of it, or Claude Code
# titles it Claude Code, as a chat it has just started again after a
# restart, or nothing has titled it. Another harness, set with
# OCNUS_HARNESS, may title its terminal with anything, so its chats stay
# brainstorm: new.
case_brainstorm_names_each_chat_by_its_topic() {
  chat_demo
  chats 't4:demo:live:chA:Claude Code' 't5:demo:live:chB' 't6:demo:live:chC:Claude Code'
  local out
  out=$(chat_json demo)
  [ "$(listed "$out")" = '[["chA","t4","brainstorm: new"],["chB","t5","brainstorm: new"],["chC","t6","brainstorm: new"]]' ] ||
    fail "did not name the chats nobody has written to brainstorm: new: $out"
  # Chat 1 has been written to, and Claude Code has titled its terminal with
  # its topic: the same chat, in the same terminal, takes its new name.
  chats 't4:demo:live:chA:Linear research bots' 't5:demo:live:chB' 't6:demo:live:chC:Claude Code'
  out=$(chat_json demo)
  [ "$(listed "$out")" = '[["chA","t4","brainstorm: Linear research bots"],["chB","t5","brainstorm: new"],["chC","t6","brainstorm: new"]]' ] ||
    fail "did not name chat 1 brainstorm: and its topic, in the same terminal, and leave the others their names: $out"
  [ "$(chat_rows | cut -d '|' -f 1,2 | tr '\n' ' ')" = 'chA|1 chB|2 chC|3 ' ] ||
    fail "a chat's topic changed the numbers: $(chat_rows)"
  out=$("$E" brainstorm demo 2>&1) || fail "brainstorm exited non-zero: $out"
  case $out in
    *'  brainstorm: Linear research bots, in terminal t4. To see it here: hc attach t4'*'  brainstorm: new, in terminal t5.'*) ;;
    *) fail "did not name each chat in the words as the JSON does: $out" ;; esac
  # A title with control characters, quotes and a backslash.
  jq -c --arg title $'The "CSV"\texport\nplan\x1fin\\out' '.title = $title' "$TMP/hc-get-t5.json" > "$TMP/hc-get-t5.next"
  mv "$TMP/hc-get-t5.next" "$TMP/hc-get-t5.json"
  out=$(chat_json demo)
  [ "$(grep -c '' <<< "$out")" = 1 ] || fail "a title broke the answer over more than one line: $out"
  [ "$(jq -r '.chats[1].name' <<< "$out" 2>&1)" = 'brainstorm: The "CSV" export plan in\out' ] ||
    fail "did not give the title with each control character as a space, and the rest as it is: $out"
  # --new: number 4, beside the three, whatever their names.
  out=$("$E" brainstorm demo --new --json 2>"$TMP/err") || fail "brainstorm --new exited non-zero: $(cat "$TMP/err")"
  [ "$(listed "$out" | jq -c 'map(.[1:])')" = '[["t4","brainstorm: Linear research bots"],["t5","brainstorm: The \"CSV\" export plan in\\out"],["t6","brainstorm: new"],["t9","brainstorm: new"]]' ] ||
    fail "the chat started beside three is not named brainstorm: new, listed last: $out"
  [ "$(chat_rows | cut -d '|' -f 2 | tr '\n' ' ')" = '1 2 3 4 ' ] || fail "the chat started beside three is not number 4: $(chat_rows)"
  # hc cannot say more of chat 1's terminal: it keeps its topic's name.
  rm "$TMP/hc-get-t4.json"
  out=$(chat_json demo)
  [ "$(listed "$out" | jq -c '.[0]')" = '["chA","t4","brainstorm: Linear research bots"]' ] ||
    fail "did not name a chat hc cannot say more of after the topic its row recorded: $out"
  # Claude Code titles chat 1 Claude Code, and nothing titles chat 2.
  chats 't4:demo:live:chA:Claude Code' 't5:demo:live:chB' 't6:demo:live:chC:Claude Code'
  out=$(chat_json demo)
  [ "$(listed "$out")" = '[["chA","t4","brainstorm: Linear research bots"],["chB","t5","brainstorm: The \"CSV\" export plan in\\out"],["chC","t6","brainstorm: new"]]' ] ||
    fail "did not name each chat whose title gives no name after the topic its row recorded: $out"
  # Another harness.
  stub codex
  chats 't4:demo:live:chA:Linear research bots' 't5:demo:live:chB:Orders' 't6:demo:live:chC:~/Dev/api'
  out=$(OCNUS_HARNESS=codex "$E" brainstorm demo --json 2>"$TMP/err") ||
    fail "brainstorm exited non-zero with another harness: $(cat "$TMP/err")"
  [ "$(listed "$out")" = '[["chA","t4","brainstorm: new"],["chB","t5","brainstorm: new"],["chC","t6","brainstorm: new"]]' ] ||
    fail "named another harness's chats after their titles: $out"
  [ "$(hc_runs)" = 1 ] || fail "started a chat but for --new: $(hc_calls)"
}

# --new starts another chat beside the ones running: one hc run, with the
# name for its number, its own chat label and Claude session ID, in a new
# tab of the space, named brainstorm: new as the chat is. The chats running
# are left as they are, and the new chat is listed last and recorded with
# its session. With no chat running, it starts the one chat, not two. The
# words say which chat it started.
case_brainstorm_new_starts_another_chat() {
  chat_demo
  chats t4:demo:live:chA
  local out id session
  out=$("$E" brainstorm demo --new --json 2>"$TMP/err") || fail "brainstorm --new exited non-zero: $(cat "$TMP/err")"
  [ "$(hc_runs)" = 1 ] || fail "expected one hc run, got $(hc_runs): $(hc_calls)"
  [ "$(listed "$out" | jq -c 'map(.[1:])')" = '[["t4","brainstorm: new"],["t9","brainstorm: new"]]' ] ||
    fail "did not list the new chat last, beside the one running: $out"
  [ "$(jq -r '.chats[0].id' <<< "$out")" = chA ] || fail "the chat running is not listed as it was: $out"
  id=$(jq -r '.chats[1].id' <<< "$out")
  grep -Eqx 'ch[0-9a-f]{32}' <<<"$id" || fail "the new chat's ID is not a new one: $id"
  [ "$(hc_run_label ocnus.brainstorm.chat)" = "$id" ] || fail "the new chat's terminal is not labelled with its ID: $(hc_run_opts)"
  [ "$(hc_run_label ocnus.brainstorm)" = demo ] || fail "the new chat is not labelled as demo's: $(hc_run_opts)"
  [ "$(run_opt --name)" = brainstorm-demo-2 ] || fail "the new chat is not named brainstorm-demo-2: $(hc_run_opts)"
  [ "$(hc_run_label ocnus.tab)" = 'brainstorm: new' ] && grep -Eqx 'tb[0-9a-f]{32}' <<<"$(hc_run_label herdr.tab)" ||
    fail "the new chat is not in a new tab named brainstorm: new: $(hc_run_opts)"
  hc_run_argv >/dev/null
  session=$(cat "$TMP/hc-session")
  grep -Eqx '[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}' <<<"$session" ||
    fail "claude was not given a session ID of its own: $(jq -c . "$TMP/hc-run.json")"
  [ "$(chat_rows)" = "chA|1|0|
$id|2|0|$session" ] || fail "did not record the new chat with its session: $(chat_rows)"
  ! grep -Eq '^(label|keep|kill|send) t4( |$)' <<<"$(hc_calls)" || fail "changed the chat that runs: $(hc_calls)"
  # The words.
  chats t4:demo:live:chA "t9:demo:live:$id"
  out=$("$E" brainstorm demo --new 2>&1) || fail "brainstorm --new exited non-zero: $out"
  case $out in *'Started brainstorm: new, in terminal t9'*'hc attach t9'*) ;;
    *) fail "did not say which chat it started, where, and how to see it: $out" ;; esac
  [ "$(run_opt --name)" = brainstorm-demo-3 ] || fail "the third chat is not named brainstorm-demo-3: $(hc_run_opts)"
  # No chat running.
  rm -f "$TMP/hc-ls.json" "$TMP/hc-calls.log"
  out=$("$E" brainstorm demo --new --json 2>"$TMP/err") || fail "brainstorm --new exited non-zero: $(cat "$TMP/err")"
  [ "$(hc_runs)" = 1 ] || fail "started $(hc_runs) chats in a space with none, not one: $(hc_calls)"
  [ "$(listed "$out" | jq -c 'map(.[1:])')" = '[["t9","brainstorm: new"]]' ] || fail "did not start one chat alone: $out"
}

# --close ends a chat at once and for good, and forgets it: an idle chat is
# sent /exit, and killed only when it is still running 5 seconds later, a
# busy one is killed. It answers with the chats left, and once the last is
# closed, with the new chat 1 it starts in its place. While a chat is being
# closed, no run lists it or records it again. A chat that is not the
# space's is refused, and nothing is changed; so is a chat that will not
# end, which is listed again. A restart of the machine brings back none of
# the chats closed, though Claude Code keeps each one's conversation: only
# the chat that ran when the machine restarted.
case_brainstorm_close_ends_a_chat_for_good() {
  chat_demo
  stub_sleep
  space_made other
  chats t4:demo:live:chA t5:demo:live:chB t6:demo:live:chC t7:other:live:chO
  chat_doing t4 idle
  chat_doing t5 working
  chat_doing t6 done
  chat_json demo >/dev/null
  chat_json other >/dev/null
  chat_session chA sA kept
  chat_session chB sB kept
  chat_session chC sC kept
  local out
  rm -f "$TMP/hc-calls.log"
  # Not the space's: refused, and nothing changes.
  for out in chO chX; do
    "$E" brainstorm demo --close "$out" --json >"$TMP/out" 2>"$TMP/err" && fail "closed $out, which is not demo's chat"
    [ ! -s "$TMP/out" ] && [ "$(grep -c '' "$TMP/err")" = 1 ] && grep -qF "$out" "$TMP/err" ||
      fail "did not say in one line that $out is not demo's chat: $(cat "$TMP/out" "$TMP/err")"
  done
  ! grep -Eq '^(label|keep|kill|send|run) ' <<<"$(hc_calls)" || fail "changed something for a chat that is not demo's: $(hc_calls)"
  [ "$(chat_rows other)" = 'chO|1|0|' ] || fail "changed other's record: $(chat_rows other)"
  # While a chat is being closed, a run neither lists it nor records it again.
  sqlite3 "$HOME/.config/ocnus/ocnus.db" "update brainstorm set closing = 1 where id = 'chB';"
  [ "$(listed "$(chat_json demo)")" = '[["chA","t4","brainstorm: new"],["chC","t6","brainstorm: new"]]' ] ||
    fail "listed a chat being closed: $(chat_json demo)"
  [ "$(chat_rows | grep -c chB)" = 1 ] || fail "recorded a chat being closed again: $(chat_rows)"
  ! grep -Eq '^(label|keep) t5( |$)' <<<"$(hc_calls)" || fail "changed a chat being closed: $(hc_calls)"
  sqlite3 "$HOME/.config/ocnus/ocnus.db" "update brainstorm set closing = 0 where id = 'chB';"
  # Idle: /exit, and no kill. Run from another chat, t6, /exit goes without
  # that chat's identity, which hc would mark it with as a message from t6.
  sleep_until hc-sent-t4
  callers_afresh
  out=$(HC_TERMINAL_ID=t6 "$E" brainstorm demo --close chA --json 2>"$TMP/err") || fail "brainstorm --close exited non-zero: $(cat "$TMP/err")"
  grep -qx 'send t4 /exit' <<<"$(hc_calls)" || fail "did not send the idle chat /exit: $(hc_calls)"
  [ "$(send_callers)" = 'send t4 -' ] || fail "sent /exit with the identity of the chat it ran in: $(send_callers)"
  ! grep -q '^kill t4' <<<"$(hc_calls)" || fail "killed an idle chat that exited: $(hc_calls)"
  [ "$(listed "$out")" = '[["chB","t5","brainstorm: new"],["chC","t6","brainstorm: new"]]' ] || fail "did not answer with the chats left: $out"
  [ "$(chat_rows | cut -d '|' -f 1 | tr '\n' ' ')" = 'chB chC ' ] || fail "did not forget the chat it closed: $(chat_rows)"
  [ "$(listed "$(chat_json demo)")" = '[["chB","t5","brainstorm: new"],["chC","t6","brainstorm: new"]]' ] ||
    fail "a later run listed the chat it closed: $(chat_json demo)"
  # Busy: killed, with no /exit.
  stub_sleep
  rm -f "$TMP/sleep-calls.log"
  out=$("$E" brainstorm demo --close chB --json 2>"$TMP/err") || fail "brainstorm --close exited non-zero: $(cat "$TMP/err")"
  grep -qx 'kill t5' <<<"$(hc_calls)" || fail "did not kill the busy chat: $(hc_calls)"
  ! grep -q '^send t5' <<<"$(hc_calls)" || fail "sent the busy chat something: $(hc_calls)"
  [ -z "$(sleeps)" ] || fail "waited for a chat it killed: $(sleeps)"
  # One that will not end is listed again, and the command says why.
  mv "$TMP/bin/hc" "$TMP/hc-core"
  { printf '#!/usr/bin/env bash\nT=%q\n' "$TMP"; cat <<'EOF'; } | stand_in "$TMP/bin/hc"
if [ "$1" = kill ] || [ "$1" = send ]; then
  printf '%s\n' "$*" >> "$T/hc-calls.log"
  echo '{"error":{"kind":"busy","message":"the terminal would not end"}}' >&2
  exit 1
fi
exec "$T/hc-core" "$@"
EOF
  "$E" brainstorm demo --close chC --json >"$TMP/out" 2>"$TMP/err" && fail "said it closed a chat that would not end"
  [ ! -s "$TMP/out" ] && [ "$(grep -c '' "$TMP/err")" = 1 ] && grep -qF 'would not end' "$TMP/err" ||
    fail "did not say in one line why the chat is not closed: $(cat "$TMP/out" "$TMP/err")"
  [ "$(chat_rows)" = 'chC|3|0|sC' ] || fail "the chat that would not end is not listed again: $(chat_rows)"
  mv "$TMP/hc-core" "$TMP/bin/hc"
  # Still running 5 seconds after /exit: killed. It was the last, so a new
  # chat 1 starts in its place.
  touch "$TMP/hc-ignores-exit-t6"
  rm -f "$TMP/hc-calls.log" "$TMP/sleep-calls.log"
  sleep_until hc-sent-t6
  out=$("$E" brainstorm demo --close chC --json 2>"$TMP/err") || fail "brainstorm --close exited non-zero: $(cat "$TMP/err")"
  grep -qx 'send t6 /exit' <<<"$(hc_calls)" && grep -qx 'kill t6' <<<"$(hc_calls)" ||
    fail "did not kill the chat still running after /exit: $(hc_calls)"
  [ "$(sleeps)" = '1 1 1 1 1' ] || fail "did not give the chat 5 seconds to exit: $(sleeps)"
  [ "$(hc_runs)" = 1 ] || fail "did not start a chat once the last was closed: $(hc_calls)"
  [ "$(listed "$out" | jq -c 'map(.[1:])')" = '[["t9","brainstorm: new"]]' ] && [ "$(chat_rows | cut -d '|' -f 2)" = 1 ] ||
    fail "did not answer with the new chat 1: $out $(chat_rows)"
  [ "$(chat_rows other)" = 'chO|1|0|' ] || fail "changed other's record: $(chat_rows other)"
  # The machine restarts: the new chat 1 comes back, with its conversation,
  # and none of the chats closed does.
  chat_session "$(jq -r '.chats[0].id' <<< "$out")" sN kept
  restart
  rm -f "$TMP/hc-runs.jsonl"
  out=$(chat_json demo)
  [ "$(listed "$out" | jq -c 'map(.[1:])')" = '[["t9","brainstorm: new"]]' ] || fail "did not bring back the chat that ran: $out"
  [ "$(jq -sc 'map(.[] | select(startswith("--resume=")))' "$TMP/hc-runs.jsonl" 2>&1)" = '["--resume=sN"]' ] ||
    fail "did not bring back the chat that ran, and it alone: $(cat "$TMP/hc-runs.jsonl")"
}

# hc holds a send back while the human has a draft in the chat's input, as
# long as a minute after their last key. --close still ends an idle chat
# with a draft 5 seconds after it starts sending it /exit, by killing it,
# and stops the send hc holds back, so that it never types /exit after the
# draft.
case_brainstorm_close_ends_a_chat_with_a_draft() {
  chat_demo
  chats t4:demo:live:chA t5:demo:live:chB
  chat_doing t4 idle
  chat_json demo >/dev/null
  # A send waits for the draft to be sent, which it never is, for a minute
  # at most, then types.
  mv "$TMP/bin/hc" "$TMP/hc-core"
  { printf '#!/usr/bin/env bash\nT=%q\n' "$TMP"; cat <<'EOF'; } | stand_in "$TMP/bin/hc"
if [ "$1" = send ]; then
  printf '%s\n' "$*" >> "$T/hc-calls.log"
  printf '%s\n' "$$" > "$T/send-held"
  n=0
  while [ ! -e "$T/draft-sent" ] && [ "$n" -lt 1200 ]; do
    PATH=/usr/bin:/bin sleep 0.05
    n=$((n + 1))
  done
  : > "$T/send-typed"
fi
exec "$T/hc-core" "$@"
EOF
  sleep_until send-held
  rm -f "$TMP/hc-calls.log"
  local out
  out=$("$E" brainstorm demo --close chA --json 2>"$TMP/err") || fail "brainstorm --close exited non-zero: $(cat "$TMP/err")"
  grep -qx 'send t4 /exit' <<<"$(hc_calls)" || fail "did not send the idle chat /exit: $(hc_calls)"
  grep -qx 'kill t4' <<<"$(hc_calls)" || fail "did not kill the chat whose /exit was held back: $(hc_calls)"
  [ "$(sleeps)" = '1 1 1 1 1' ] || fail "did not give the chat 5 seconds to exit: $(sleeps)"
  [ ! -e "$TMP/send-typed" ] || fail "waited for the send held back"
  ! kill -0 "$(cat "$TMP/send-held")" 2>/dev/null || fail "left the send held back running"
  [ ! -s "$TMP/err" ] || fail "said something on stderr: $(cat "$TMP/err")"
  [ "$(listed "$out")" = '[["chB","t5","brainstorm: new"]]' ] || fail "did not answer with the chat left: $out"
  [ "$(chat_rows | cut -d '|' -f 1 | tr '\n' ' ')" = 'chB ' ] || fail "did not forget the chat it closed: $(chat_rows)"
}

# A chat that has ended, by /exit or with its Herdr tab closed, is no
# longer listed live by herdr-core: a run forgets it, and lists the chats
# left, each with its number. It ended under the machine's boot it ran
# under, so it is not started again, though Claude Code keeps its
# conversation. While herdr-core cannot say which chat a live terminal of
# the space is, no chat is forgotten: the chat that terminal may be is listed
# with it.
case_brainstorm_forgets_a_chat_that_ended() {
  chat_demo
  chats t4:demo:live:chA t5:demo:live:chB
  chat_json demo >/dev/null
  chat_session chA sA kept
  chats t4:demo:exited:chA t5:demo:live:chB
  local out
  out=$(chat_json demo)
  [ "$(listed "$out")" = '[["chB","t5","brainstorm: new"]]' ] || fail "did not forget the chat that ended: $out"
  [ "$(chat_rows)" = 'chB|2|0|' ] || fail "kept the record of the chat that ended: $(chat_rows)"
  [ "$(hc_runs)" = 0 ] || fail "started a chat with one running: $(hc_calls)"
  # A live terminal hc cannot say more of.
  chats t6:demo:live:chB
  rm "$TMP/hc-get-t6.json"
  out=$(chat_json demo)
  [ "$(chat_rows)" = 'chB|2|0|' ] || fail "forgot a chat while hc could not say what a live terminal is: $(chat_rows)"
  [ "$(listed "$out")" = '[["chB","t6","brainstorm: new"]]' ] || fail "did not list the chat the terminal may be: $out"
  [ "$(hc_runs)" = 0 ] || fail "started a chat beside a live terminal hc could not say more of: $(hc_calls)"
}

# --- which chat shows -------------------------------------------------------

# Which chat shows is the space's own, and the answer says which: with none
# shown yet, the first; the chat --show names, from then on, in each run
# after it; and the chat --new starts. Once the chat that shows has ended,
# the one beside it shows, to its right, or else, when it was the last, to
# its left: by --close, and by /exit or with its tab closed, which a run
# finds. --show changes nothing in herdr-core, and refuses a chat that is not
# the space's, in one line, changing nothing. The words end with the chat
# that shows, and its terminal, since each chat with no topic yet is named
# brainstorm: new.
case_brainstorm_shows_the_chat_it_is_told_to() {
  chat_demo
  stub_sleep
  space_made other
  chats t4:demo:live:chA t5:demo:live:chB t6:demo:live:chC t7:other:live:chO
  local out c id
  [ "$(showing demo)" = chA ] || fail "with no chat shown yet, the first does not show: $(chat_json demo)"
  rm -f "$TMP/hc-calls.log"
  out=$("$E" brainstorm demo --show chB --json 2>"$TMP/err") || fail "brainstorm --show exited non-zero: $(cat "$TMP/err")"
  [ "$(jq -r .showing <<< "$out" 2>&1)" = chB ] &&
    [ "$(listed "$out")" = '[["chA","t4","brainstorm: new"],["chB","t5","brainstorm: new"],["chC","t6","brainstorm: new"]]' ] ||
    fail "did not answer with the chats, and chat 2 showing: $out"
  ! grep -Eq '^(run|label|keep|kill|send) ' <<<"$(hc_calls)" || fail "changed something in herdr-core to show a chat: $(hc_calls)"
  [ "$(showing demo)" = chB ] || fail "a run after --show did not keep chat 2 showing: $(chat_json demo)"
  [ "$(showing other)" = chO ] && [ "$(showing demo)" = chB ] ||
    fail "the chat that shows is not each space's own: $(chat_json other) $(chat_json demo)"
  # Not the space's chat: refused, in one line, and nothing changes.
  for c in chO chX; do
    "$E" brainstorm demo --show "$c" --json >"$TMP/out" 2>"$TMP/err" && fail "showed $c, which is not demo's chat"
    [ ! -s "$TMP/out" ] && [ "$(grep -c '' "$TMP/err")" = 1 ] &&
      grep -qF "'$c' is not a Brainstorm chat of 'demo'" "$TMP/err" ||
      fail "did not say in one line that $c is not demo's chat: $(cat "$TMP/out" "$TMP/err")"
  done
  [ "$(showing demo)" = chB ] && [ "$(showing other)" = chO ] || fail "a refused --show changed which chat shows"
  # The words.
  out=$("$E" brainstorm demo --show chC 2>&1) || fail "brainstorm --show exited non-zero: $out"
  case $out in *"Brainstorm chats of 'demo'"*'  brainstorm: new, in terminal t4.'*'  brainstorm: new, in terminal t6.'*) ;;
    *) fail "did not list the chats in the words: $out" ;; esac
  [ "$(printf '%s\n' "$out" | tail -n 1)" = 'The one that shows: brainstorm: new, in terminal t6.' ] ||
    fail "did not end by saying chat 3 shows, in t6: $out"
  # Chat 3, the last, ends with /exit: the chat to its left shows.
  chats t4:demo:live:chA t5:demo:live:chB t7:other:live:chO
  [ "$(showing demo)" = chB ] || fail "once chat 3, the last, ended, the chat to its left does not show: $(chat_json demo)"
  [ "$(showing demo)" = chB ] || fail "a second run did not keep the chat to its left showing: $(chat_json demo)"
  # --new: the chat it starts shows.
  out=$("$E" brainstorm demo --new --json 2>"$TMP/err") || fail "brainstorm --new exited non-zero: $(cat "$TMP/err")"
  id=$(jq -r '.chats[-1].id' <<< "$out")
  [ "$(jq -r .showing <<< "$out" 2>&1)" = "$id" ] || fail "--new did not show the chat it started: $out"
  chats t4:demo:live:chA t5:demo:live:chB "t9:demo:live:$id" t7:other:live:chO
  [ "$(showing demo)" = "$id" ] || fail "a run after --new did not keep the new chat showing: $(chat_json demo)"
  # Chat 1 shows, and is closed: the chat to its right shows.
  "$E" brainstorm demo --show chA --json >/dev/null 2>"$TMP/err" || fail "brainstorm --show exited non-zero: $(cat "$TMP/err")"
  chat_doing t4 working
  out=$("$E" brainstorm demo --close chA --json 2>"$TMP/err") || fail "brainstorm --close exited non-zero: $(cat "$TMP/err")"
  [ "$(jq -r .showing <<< "$out" 2>&1)" = chB ] || fail "once chat 1 was closed, the chat to its right does not show: $out"
  [ "$(showing demo)" = chB ] || fail "a run after --close did not keep the chat to its right showing: $(chat_json demo)"
}

# --- after a restart --------------------------------------------------------

# A restart of the machine ends every chat's terminal, as herdr-core runs
# none with --keep. The first run after it brings back each chat that ran
# when the machine restarted, with its conversation: it starts the chat
# again, with --resume= and the session its row recorded in place of a new
# session, in a new tab of the space, labelled to be named brainstorm: new
# as each chat's is, under its own chat label, number and terminal name, in
# the order of the tabs, and named brainstorm: and its topic, as its row
# recorded. The chat that showed shows again. A chat whose conversation
# Claude Code no longer keeps, or whose session ocnus never recorded, as one
# started before it recorded them, is dropped, and so was a chat that ended
# before the restart, as with /exit, once a run found it ended. Each comes
# back once: the next run finds it running, and starts nothing. The words
# say which chats it brought back, and which one shows. A space with no chat
# to bring back gets a new one, as a space with none.
case_brainstorm_brings_back_each_chat_after_a_restart() {
  chat_demo
  hc_numbers_runs
  chats 't4:demo:live:chA:Linear research bots' 't5:demo:live:chB:Orders export' t6:demo:live:chC \
    t7:demo:live:chD t8:demo:live:chE
  chat_json demo >/dev/null
  chat_session chA sA kept
  chat_session chB sB kept
  chat_session chC sC
  chat_session chE sE kept
  "$E" brainstorm demo --show chB --json >/dev/null 2>"$TMP/err" || fail "brainstorm --show exited non-zero: $(cat "$TMP/err")"
  # Chat 5 ends with /exit, and a run finds it ended.
  chats 't4:demo:live:chA:Linear research bots' 't5:demo:live:chB:Orders export' t6:demo:live:chC t7:demo:live:chD
  chat_json demo >/dev/null
  restart
  rm -f "$TMP/hc-calls.log" "$TMP/hc-runs.jsonl"
  local out want got
  want='{"space":"demo","kind":"brainstorm","picked":"brainstorm","showing":"chB","chats":[{"id":"chA","terminal":"t11","name":"brainstorm: Linear research bots"},{"id":"chB","terminal":"t12","name":"brainstorm: Orders export"}]}'
  out=$(chat_json demo)
  [ "$out" = "$want" ] || fail "did not bring back the two chats it can, in order, with their names, and chat 2 showing: $out"
  got=$(jq -c '.[:index("--")] as $o | .[(index("--") + 1):] as $c
    | [$o[($o | index("--name")) + 1], ($o | map(select(startswith("ocnus.brainstorm.chat="))) | first),
      ($c | map(select(startswith("--resume=") or startswith("--session-id="))))]' "$TMP/hc-runs.jsonl" 2>&1)
  [ "$got" = '["brainstorm-demo","ocnus.brainstorm.chat=chA",["--resume=sA"]]
["brainstorm-demo-2","ocnus.brainstorm.chat=chB",["--resume=sB"]]' ] ||
    fail "did not start each chat again under its own name and chat label, carrying its session on: $got"
  [ "$(jq -r '.[:index("--")][] | select(startswith("herdr.tab=tb"))' "$TMP/hc-runs.jsonl" | sort -u | grep -c '')" = 2 ] &&
    [ "$(jq -r '.[:index("--")][] | select(. == "ocnus.tab=brainstorm: new")' "$TMP/hc-runs.jsonl" | grep -c '')" = 2 ] ||
    fail "did not bring back each chat in a new tab of its own, labelled as each chat's is: $(cat "$TMP/hc-runs.jsonl")"
  [ "$(chat_rows)" = 'chA|1|0|sA
chB|2|0|sB' ] || fail "did not keep the rows of the chats it brought back, and those alone: $(chat_rows)"
  # The next run finds them running, as Claude Code titles a chat it has just
  # started again, and starts nothing.
  chats 't11:demo:live:chA:Claude Code' t12:demo:live:chB
  [ "$(chat_json demo)" = "$want" ] || fail "did not find the chats it brought back as they were: $(chat_json demo)"
  [ "$(hc_runs)" = 2 ] || fail "started a chat with the chats running: $(hc_calls)"
  # The words.
  restart
  out=$("$E" brainstorm demo 2>&1) || fail "brainstorm exited non-zero: $out"
  case $out in
    *'  Brought back brainstorm: Linear research bots, in terminal t13. To see it here: hc attach t13'*'  Brought back brainstorm: Orders export, in terminal t14.'*) ;;
    *) fail "did not say which chats it brought back, where, and how to see them: $out" ;; esac
  [ "$(printf '%s\n' "$out" | tail -n 1)" = 'The one that shows: brainstorm: Orders export, in terminal t14.' ] ||
    fail "did not end by saying which chat shows: $out"
  # Claude Code keeps neither conversation now: a new chat starts.
  rm "$HOME/.claude/projects/-Users-me-demo/sA.jsonl" "$HOME/.claude/projects/-Users-me-demo/sB.jsonl"
  restart
  out=$(chat_json demo)
  [ "$(listed "$out" | jq -c 'map(.[1:])')" = '[["t15","brainstorm: new"]]' ] && [ "$(jq -r '.chats[0].id' <<< "$out")" != chA ] ||
    fail "did not start a new chat with none to bring back: $out"
  hc_run_argv >/dev/null
  [ -s "$TMP/hc-session" ] || fail "the new chat was not given a session of its own: $(jq -c . "$TMP/hc-run.json")"
}

# --- what the chat is told --------------------------------------------------

# claude is told what the chat is, with the space's name, each repo's path,
# naming the one that is not on this machine, and each team's key, may read
# each repo that is on this machine, has none of its tools that change files,
# nor the commands that close, resume or restart a card's session or answer
# its agent, which are the Orchestrate chat's, and runs on the account
# billing names, with env's words before it, which leave out the variables
# of an agent. It starts in the space's folder.
case_brainstorm_tells_the_chat_its_space() {
  chat_demo
  space_team_made demo ABC XYZ
  SHELL=/bin/zsh "$E" brainstorm demo --json >/dev/null 2>"$TMP/err" || fail "brainstorm exited non-zero: $(cat "$TMP/err")"
  local prompt want
  prompt=$(chat_prompt)
  [ -n "$prompt" ] || { fail "claude was given no --append-system-prompt=: $(hc_run_argv)"; return; }
  for want in "Brainstorm chat of the ocnus space \`demo\`" "- api: $HOME/Dev/api" "- web: $HOME/Dev/web" \
      "- gone: $HOME/Dev/gone (not on this machine)" "The space's Linear teams: ABC, XYZ." \
      "ocnus linear new demo 'Export orders as CSV'" "ocnus task new demo" "ocnus space team demo"; do
    case $prompt in *"$want"*) ;; *) fail "the prompt does not have '$want': $prompt" ;; esac
  done
  case $prompt in *'{space}'* | *'{repos}'* | *'{teams}'*) fail "the prompt has a mark not filled in: $prompt" ;; esac
  [ "$(run_opt --cwd)" = "$P/demo" ] || fail "the chat is not in the space's folder: $(hc_run_opts)"
  want=$(jq -cn --arg prompt "--append-system-prompt=$prompt" --arg api "--add-dir=$HOME/Dev/api" \
    --arg web "--add-dir=$HOME/Dev/web" --arg set "--settings={\"statusLine\":{\"type\":\"command\",\"command\":\"$(CHAT_LINE | sed 's/"/\\"/g')\"}}" '
    ["/bin/zsh", "-lic", "exec \"$@\"", "/bin/zsh", "env", "-u", "ANTHROPIC_API_KEY", "-u", "ANTHROPIC_AUTH_TOKEN",
     "-u", "CLAUDE_CODE_AGENT", "-u", "OCNUS_CARD", "-u", "OCNUS_SPACE", "OCNUS_CALLER=chat:brainstorm", "claude", $prompt, $api, $web,
     "--disallowedTools=Edit,Write,NotebookEdit,Bash(ocnus task close:*),Bash(ocnus task resume:*),Bash(ocnus task restart:*),Bash(ocnus task answer:*),Bash(ocnus task shells:*),Bash(ocnus task tell:*)", $set]')
  [ "$(hc_run_argv)" = "$want" ] || fail "the chat's command is not as wanted: $(hc_run_argv)"
}

# Each of the Dashboard's chats is told what it is and, for every space, in
# the order `space ls` lists them, its name, its repos with their paths,
# naming one that is not on this machine, and its teams, or that it has none
# yet: a space whose teams file cannot be read is named all the same, saying
# why, and keeps no other space from the chat. It may read each repo of every
# space that is on this machine, once, though two spaces share one, has none
# of claude's tools that change files, nor the commands that manage a card's
# session, and runs on the account billing names. It starts in the
# Dashboard's folder, which is trusted, since ocnus made it.
case_brainstorm_tells_the_dashboards_chat_every_space() {
  chat_demo
  claude_state
  space_team_made demo ABC XYZ
  mkdir -p "$HOME/Dev/ops/.git"
  space_made other "$HOME/Dev/ops" "$HOME/Dev/api"
  space_team_made other OPS
  space_made bare
  space_made broken
  printf '%s\n' 'not a key!' > "$P/broken/teams"
  SHELL=/bin/zsh "$E" brainstorm --dashboard --json >/dev/null 2>"$TMP/err" || fail "brainstorm --dashboard exited non-zero: $(cat "$TMP/err")"
  local dash=$HOME/.config/ocnus/dashboard prompt want at last=-1
  prompt=$(chat_prompt)
  [ -n "$prompt" ] || { fail "claude was given no --append-system-prompt=: $(hc_run_argv)"; return; }
  for want in "You are the Dashboard's Brainstorm chat" \
      "The space \`bare\`."$'\n'"Its repos: none yet. Add one with: ocnus space add bare <path>"$'\n'"Its Linear teams: none yet, so no card can be made in it until one is set, with: ocnus space team bare <team key>." \
      "The space \`broken\`."$'\n'"Its repos: none yet. Add one with: ocnus space add broken <path>"$'\n'"Its Linear teams: not known, so no card can be made in it until its teams file is put right: line 1 of $P/broken/teams is 'not a key!', which is not a Linear team key." \
      "The space \`demo\`."$'\n'"Its repos:"$'\n'"- api: $HOME/Dev/api"$'\n'"- web: $HOME/Dev/web"$'\n'"- gone: $HOME/Dev/gone (not on this machine)"$'\n'"Its Linear teams: ABC, XYZ." \
      "The space \`other\`."$'\n'"Its repos:"$'\n'"- ops: $HOME/Dev/ops"$'\n'"- api: $HOME/Dev/api"$'\n'"Its Linear teams: OPS." \
      'ocnus space team <space>'; do
    case $prompt in *"$want"*) ;; *) fail "the prompt does not have '$want': $prompt" ;; esac
  done
  # The spaces in the order space ls lists them.
  for want in bare broken demo other; do
    at=$(awk -v w="The space \`$want\`." 'index($0, w) == 1 { print NR; exit }' <<< "$prompt")
    [ -n "$at" ] && [ "$at" -gt "$last" ] || fail "the prompt does not name $want after the spaces before it: $prompt"
    last=${at:-$last}
  done
  case $prompt in *'{spaces}'* | *'{space}'* | *'{repos}'* | *'{teams}'*) fail "the prompt has a mark not filled in: $prompt" ;; esac
  [ "$(run_opt --cwd)" = "$dash" ] || fail "the chat is not in the Dashboard's folder: $(hc_run_opts)"
  jq -e --arg d "$dash" '.projects[$d].hasTrustDialogAccepted == true' "$HOME/.claude.json" >/dev/null 2>&1 ||
    fail "the Dashboard's folder was not trusted: $(cat "$HOME/.claude.json")"
  want=$(jq -cn --arg prompt "--append-system-prompt=$prompt" --arg api "--add-dir=$HOME/Dev/api" \
    --arg web "--add-dir=$HOME/Dev/web" --arg ops "--add-dir=$HOME/Dev/ops" \
    --arg set "--settings={\"statusLine\":{\"type\":\"command\",\"command\":\"$(CHAT_LINE | sed 's/"/\\"/g')\"}}" '
    ["/bin/zsh", "-lic", "exec \"$@\"", "/bin/zsh", "env", "-u", "ANTHROPIC_API_KEY", "-u", "ANTHROPIC_AUTH_TOKEN",
     "-u", "CLAUDE_CODE_AGENT", "-u", "OCNUS_CARD", "-u", "OCNUS_SPACE", "OCNUS_CALLER=chat:brainstorm", "claude", $prompt, $api, $web, $ops,
     "--disallowedTools=Edit,Write,NotebookEdit,Bash(ocnus task close:*),Bash(ocnus task resume:*),Bash(ocnus task restart:*),Bash(ocnus task answer:*),Bash(ocnus task shells:*),Bash(ocnus task tell:*)", $set]')
  [ "$(hc_run_argv)" = "$want" ] || fail "the chat's command is not as wanted: $(hc_run_argv)"
  # With no space, it says how to make one.
  rm -rf "$P"/* "$TMP/hc-run.json"
  "$E" brainstorm --dashboard --new --json >/dev/null 2>"$TMP/err" || fail "brainstorm --dashboard exited non-zero with no space: $(cat "$TMP/err")"
  case $(chat_prompt) in *$'\n\n''none yet. Make one with: ocnus space new <name>'$'\n\n'*) ;;
    *) fail "with no space, the prompt does not say how to make one: $(chat_prompt)" ;; esac
}

# The chat's statusLine saves the usage limits, as an agent's does, and
# records nothing in the cost file, since it has no card. With billing on
# api, it runs on the saved key, through an apiKeyHelper, and the key is in
# no argument hc is given. The settings file is read, so a broken one stops
# it, and says so, before anything is started.
case_brainstorm_runs_on_the_account_billing_names() {
  chat_demo
  chat_json demo >/dev/null
  local set line out now
  set=$(settings_of_run)
  line=$(jq -r '.statusLine.command' <<< "$set")
  [ "$line" = "$(CHAT_LINE)" ] || fail "the statusLine is not usage record alone: $set"
  now=$(date +%s)
  out=$(printf '{"session_id":"chat1","cost":{"total_cost_usd":1.5},"rate_limits":{"five_hour":{"used_percentage":37,"resets_at":%s},"seven_day":{"used_percentage":64,"resets_at":%s}}}' \
    $((now + 3600)) $((now + 86400)) | (cd / && env -u OCNUS_HOME sh -c "$line") 2>&1) || fail "the statusLine exited non-zero: $out"
  [ -z "$out" ] || fail "the statusLine printed something: $out"
  jq -e '.five_hour.used == 37 and .seven_day.used == 64' <<< "$("$E" usage --json 2>&1)" >/dev/null ||
    fail "the statusLine did not save the usage: $("$E" usage --json 2>&1)"
  [ ! -e "$HOME/.config/ocnus/cost.db" ] || [ "$(sqlite3 "$HOME/.config/ocnus/cost.db" 'select count(*) from sessions;' 2>&1)" = 0 ] ||
    fail "the chat's session was recorded as a card's"
  printf '%s\n' sk-ant-api03-Saved0123456789_abc | "$E" billing key >/dev/null || fail "could not save an Anthropic key"
  "$E" billing api >/dev/null || fail "billing api exited non-zero"
  chat_json demo >/dev/null
  set=$(settings_of_run)
  jq -e --arg line "$(CHAT_LINE)" 'keys == ["apiKeyHelper", "statusLine"] and .statusLine.command == $line' <<< "$set" >/dev/null ||
    fail "the --settings= is not the apiKeyHelper and the statusLine: $set"
  out=$(sh -c "$(jq -r .apiKeyHelper <<< "$set")" 2>&1)
  [ "$out" = sk-ant-api03-Saved0123456789_abc ] || fail "the apiKeyHelper did not print the saved key: $out"
  ! grep -qF sk-ant-api03-Saved0123456789_abc "$TMP/hc-runs.jsonl" "$TMP/hc-calls.log" ||
    fail "the saved key is in what hc was given"
  printf 'not json\n' > "$HOME/.config/ocnus/settings.json"
  rm -f "$TMP/hc-run.json"
  "$E" brainstorm demo --json >"$TMP/out" 2>"$TMP/err" && fail "started a chat with a broken settings file"
  grep -q settings.json "$TMP/err" || fail "did not say the settings file is broken: $(cat "$TMP/err")"
  [ ! -e "$TMP/hc-run.json" ] || fail "started a chat with a broken settings file"
}

# Another harness is started as it is, with no flags and no env words, and
# the settings file is not read.
case_brainstorm_gives_another_harness_no_flags() {
  chat_demo
  stub codex
  printf 'not json\n' > "$HOME/.config/ocnus/settings.json"
  OCNUS_HARNESS=codex SHELL=/bin/zsh "$E" brainstorm demo --json >/dev/null 2>"$TMP/err" ||
    fail "brainstorm exited non-zero with another harness: $(cat "$TMP/err")"
  # shellcheck disable=SC2016
  [ "$(hc_run_argv)" = '["/bin/zsh","-lic","exec \"$@\"","/bin/zsh","codex"]' ] ||
    fail "another harness was given flags: $(hc_run_argv)"
}

# The prompt says what the chat is, what it may and may not do, how it makes
# a card, and how it starts one: only when the human tells it to, and never
# by itself, with `ocnus task new` for its space, always with --no-focus,
# so that Herdr keeps showing the chat, and --quick beside it only when
# asked; straight after making the card when the human asked for both, with
# --no-focus too, and not at all when they asked only for a card. It tells
# the human what the command printed, and tries no other way when it fails.
# It never runs `ocnus task start` or a step of the build phase, and it does
# not say that the human starts the work on a card from the card list, as it
# did before the chat could start one. Each part of the rule on starting a
# card is wanted in words the rule on making one does not hold, and the
# other way round, so that neither rule passes for the other.
case_brainstorm_prompt_says_what_the_chat_is() {
  local f=$ROOT/prompts/brainstorm.md text want
  [ -f "$f" ] || { fail "there is no prompts/brainstorm.md"; return; }
  text=$(tr '\n' ' ' < "$f")
  for want in 'Brainstorm chat of the ocnus space `{space}`' 'thinks out loud' '{repos}' 'Never change them' \
      'The space'"'"'s Linear teams: {teams}' "You are not a card's agent" 'You have no card' \
      'you record no hand-off with `ocnus task handoff`' 'you run no `sdlc-` skill' \
      'you never run `ocnus task start` or any step of the build phase' \
      'Make a card only when the human asks for one' 'ocnus linear new {space}' '--team <key>' \
      'the team the human names' 'tell the human the card'"'"'s ID and link' \
      'When the command fails, tell the human what it said' 'try no other way to make the card' \
      'Start a card only when the human tells you to' 'never by yourself' 'ocnus task new {space}' \
      'and always with `--no-focus`' 'ocnus task new {space} <card ID> --no-focus ' \
      'Herdr keeps showing this chat' \
      'Add `--quick` only when the human asks for the quick path' 'keep `--no-focus` beside it' \
      'ocnus task new {space} <card ID> --no-focus --quick' \
      'run `ocnus task new` straight after `ocnus linear new`, with the ID that command printed, and with `--no-focus`' \
      'When they asked only for a card, start nothing' 'tell the human what `ocnus task new` printed' \
      'When `ocnus task new` fails, tell the human what it said' 'try no other way to start the card' \
      '`ocnus space ls` and `ocnus space team {space}`'; do
    case $text in *"$want"*) ;; *) fail "prompts/brainstorm.md does not say '$want'" ;; esac
  done
  case $text in *'The human starts the work on a card from the card list'*)
    fail "prompts/brainstorm.md still says the human starts the work on a card from the card list" ;; esac
}

# The Dashboard's prompt says what its chat is, no one space's, with every
# space filled in, what it may and may not do, and how it makes a card: only
# when the human asks for one, in the space it belongs to, which it asks the
# human for when they have not said, before it runs `ocnus linear new` for
# that space, with --team in a space with several teams, and then tells the
# human the card's ID and link; when the command fails, it tells them what it
# said, and tries no other way. It starts no card: it names no `task new`,
# and none of the marks a space's prompt has.
case_brainstorm_dashboards_prompt_says_what_the_chat_is() {
  local f=$ROOT/prompts/brainstorm-dashboard.md text want first
  [ -f "$f" ] || { fail "there is no prompts/brainstorm-dashboard.md"; return; }
  text=$(cat "$f")
  for want in "You are the Dashboard's Brainstorm chat" "You are no one space's chat" '{spaces}' 'Never change them' \
      "You are not a card's agent" 'You have no card' 'you record no hand-off with `ocnus task handoff`' \
      'you run no `sdlc-` skill' 'you never run `ocnus task start` or any step of the build phase' 'You start no card' \
      'Make a card only when the human asks for one' 'First settle which space it belongs to' \
      'When they have not said, ask them which space' 'never pick a space yourself' \
      'Then run `ocnus linear new` for that space' 'ocnus linear new <space>' '--team <key>' 'the team the human names' \
      'tell the human the card'"'"'s ID and link' 'When the command fails, tell the human what it said' \
      'try no other way to make the card' '`ocnus space ls` and `ocnus space team <space>`'; do
    case $text in *"$want"*) ;; *) fail "prompts/brainstorm-dashboard.md does not say '$want'" ;; esac
  done
  # Which space comes before the command that makes the card.
  first=${text%%'Then run `ocnus linear new`'*}
  case $first in *'ask them which space'*) ;; *) fail "prompts/brainstorm-dashboard.md does not ask which space before it makes the card" ;; esac
  case $text in *'task new'*) fail "prompts/brainstorm-dashboard.md names task new, but the Dashboard's chat starts no card" ;; esac
  case $text in *'{space}'* | *'{repos}'* | *'{teams}'*) fail "prompts/brainstorm-dashboard.md has a mark of a space's prompt" ;; esac
}

# The docs say that the chat starts a card: the Brainstorm chat's one file,
# guide/tasks/the-brainstorm-chat.md, that it does so only when you tell it
# to, with `ocnus task new` and --no-focus, so that Herdr keeps showing the
# chat, as ocnus keeps it should the chat leave the option out, and with
# --quick beside it when you ask for the quick path, and the glossary's
# Brainstorm chat entry, that it does so only when the human tells it to,
# with `ocnus task new`, and that the card opens without Herdr showing it. The case's copy of the repo
# has no docs, so they are read where the tests are, each as one line, since
# a phrase may wrap onto the next.
case_brainstorm_docs_say_the_chat_starts_a_card() {
  local doc=guide/tasks/the-brainstorm-chat.md text want glossary
  if [ -f "$ROOT/$doc" ]; then
    text=$(tr '\n' ' ' < "$ROOT/$doc")
    for want in 'starts a card only when you tell it to' '`ocnus task new <space> <card> --no-focus`' \
        'Herdr keeps showing the chat' 'ocnus keeps Herdr on the chat all the same' \
        '`--quick` beside `--no-focus` when you ask for the quick path'; do
      case $text in *"$want"*) ;; *) fail "$doc does not say '$want'" ;; esac
    done
  else
    fail "there is no $doc"
  fi
  glossary=$(awk '/^## / { on = ($0 == "## Brainstorm chat") } on' "$ROOT/GLOSSARY.md" | tr '\n' ' ')
  [ -n "$glossary" ] || { fail "the glossary has no Brainstorm chat entry"; return; }
  for want in 'starts a card only when the human tells it to' '`ocnus task new`' \
      'A card a chat starts opens in its space without Herdr showing it'; do
    case $glossary in *"$want"*) ;; *) fail "the glossary's Brainstorm chat does not say '$want': $glossary" ;; esac
  done
}

# Each chat's prompt, a space's and the Dashboard's, says in its rule on
# making a card to add --flow quick to `ocnus linear new` when the human asks
# for the quick path, and only then, with the command as it runs then, and
# that the card has the quick label of the Flow group, so that it takes the
# quick path when it is started. When the command makes no card for want of
# a quick label in a Flow group, the chat tells the human what it said and
# asks whether to make the card without the label, and makes it so only when
# they say yes: the quick path never leaves the human with no card for want
# of a label group ocnus does not make. The Dashboard's prompt says Start in
# the card list then writes such a card up in full. A space's prompt still
# says, in its rule on starting a card, to add --quick beside --no-focus when
# the human asks for the quick path, for a card it made with --flow quick
# too, so that the card takes the quick path even when `task new` cannot read
# its labels, and no longer that --flow quick alone is enough.
case_brainstorm_prompts_say_to_make_a_quick_card_with_flow_quick() {
  local prompt f text rule want command
  for prompt in brainstorm brainstorm-dashboard; do
    f=$ROOT/prompts/$prompt.md
    [ -f "$f" ] || { fail "there is no prompts/$prompt.md"; continue; }
    text=$(tr '\n' ' ' < "$f")
    case $text in *'Make a card only when the human asks for one'*) ;;
      *) fail "prompts/$prompt.md does not say 'Make a card only when the human asks for one'"; continue ;; esac
    # The rule on making a card, up to the one on changing a card.
    rule=${text#*'Make a card only when the human asks for one'}
    rule=${rule%%'Change a card only when the human asks'*}
    command='ocnus linear new {space} --flow quick '
    [ "$prompt" = brainstorm ] || command='ocnus linear new <space> --flow quick '
    for want in 'When the human asks for the quick path for the card' 'add `--flow quick`' 'and only then' \
        'the `quick` label of the `Flow` group' 'takes the quick path when it is started' "$command" \
        'When `--flow quick` makes no card because neither the team nor the workspace has a `quick` label in a label group called `Flow`' \
        'ask them whether to make the card without the label' \
        'Only when they say yes, run `ocnus linear new` again without `--flow quick`'; do
      case $rule in *"$want"*) ;; *) fail "prompts/$prompt.md does not say, in how it makes a card, '$want'" ;; esac
    done
  done
  text=$(tr '\n' ' ' < "$ROOT/prompts/brainstorm-dashboard.md")
  case $text in *'Start in the card list then writes it up in full'*) ;;
    *) fail "prompts/brainstorm-dashboard.md does not say Start writes a card made without the label up in full" ;; esac
  text=$(tr '\n' ' ' < "$ROOT/prompts/brainstorm.md")
  rule=${text#*'Start a card only when the human tells you to'}
  for want in 'Add `--quick` only when the human asks for the quick path' 'keep `--no-focus` beside it' \
      'Add it for a card you made with `--flow quick` too' 'even when `ocnus task new` cannot read its labels'; do
    case $rule in *"$want"*) ;; *) fail "prompts/brainstorm.md does not say, in how it starts a card, '$want'" ;; esac
  done
  case $rule in *'takes the quick path without it'* | *'is enough'*)
    fail "prompts/brainstorm.md still says a card made with --flow quick needs no --quick" ;; esac
}

# Each chat's prompt, a space's and the Dashboard's, offers research as the
# research label of the Flow group, not as a type: its types are `feat`,
# `fix` and `chore`, it says research is not a type, it adds --flow research
# to `ocnus linear new` when the human asks for the card to be researched
# first, and only then, with the command as it runs then, and when that
# makes no card for want of the label, it asks whether to make the card
# without it. A space's chat starts such a card with --research, beside
# --no-focus, which puts the label on a card with none, for a card it made
# with --flow research too.
case_brainstorm_prompts_offer_research_as_a_flow_label() {
  local prompt f text rule want space
  for prompt in brainstorm brainstorm-dashboard; do
    f=$ROOT/prompts/$prompt.md
    [ -f "$f" ] || { fail "there is no prompts/$prompt.md"; continue; }
    text=$(tr '\n' ' ' < "$f")
    space='{space}'
    [ "$prompt" = brainstorm ] || space='<space>'
    rule=${text#*'Make a card only when the human asks for one'}
    rule=${rule%%'Change a card only when the human asks'*}
    for want in 'When the human asks for the card to be researched before it is written up' 'add `--flow research` in its place, and only then' \
        "ocnus linear new $space --flow research " 'the `research` label of the `Flow` group' \
        'starts at the research step when it is started' \
        'When `--flow research` makes no card because neither the team nor the workspace has a `research` label in a label group called `Flow`' \
        'run `ocnus linear new` again without `--flow research`'; do
      case $rule in *"$want"*) ;; *) fail "prompts/$prompt.md does not say, in how it makes a card, '$want'" ;; esac
    done
    for want in 'one of `feat`, `fix` or `chore`' 'Research is not a type' 'when it has the `research` label of the `Flow` group'; do
      case $text in *"$want"*) ;; *) fail "prompts/$prompt.md does not say '$want'" ;; esac
    done
    case $text in *'`chore` or `research`'*) fail "prompts/$prompt.md still offers research as a type" ;; esac
  done
  text=$(tr '\n' ' ' < "$ROOT/prompts/brainstorm.md")
  rule=${text#*'Start a card only when the human tells you to'}
  for want in 'Add `--research` in its place only when the human asks for the card to be researched before it is written up' \
      'ocnus task new {space} <card ID> --no-focus --research' \
      'It puts the `research` label of the `Flow` group on a card that has no label of that group' \
      'Add it for a card you made with `--flow research` too'; do
    case $rule in *"$want"*) ;; *) fail "prompts/brainstorm.md does not say, in how it starts a card, '$want'" ;; esac
  done
}

# The docs say the chat makes a quick card so: the Brainstorm chat's one
# file, guide/tasks/the-brainstorm-chat.md, gives linear new's usage with
# --flow quick, and says the chat adds it when you ask for the quick path,
# a space's chat and the Dashboard's, asks you before it makes the card
# without the label when the team has no Flow group, and still adds --quick
# when it starts a card it made so; and the quick cards' file,
# guide/tasks/quick-cards.md, says a card can be made with the label by
# `ocnus linear new --flow quick`, and that the chat does so when asked. The
# case's copy of the repo has no docs, so they are read where the tests
# are, each as one line, since a phrase may wrap onto the next.
case_brainstorm_docs_say_the_chat_makes_a_quick_card_with_flow_quick() {
  local doc text want
  doc=guide/tasks/the-brainstorm-chat.md
  if [ -f "$ROOT/$doc" ]; then
    text=$(tr '\n' ' ' < "$ROOT/$doc")
    for want in 'ocnus linear new <space> [--team <team>] [--flow quick|research] [--json] <title>' \
        'It adds `--flow quick` when you ask for the quick path for the card' \
        'adds `--flow quick` when you ask for the quick path, as a space'"'"'s chat does' \
        'asks you whether to make the card without the label, and makes it so only when you say yes' \
        'It adds `--quick` for a card it made with `--flow quick` too'; do
      case $text in *"$want"*) ;; *) fail "$doc does not say '$want'" ;; esac
    done
    case $text in *'A card it made with `--flow quick` takes the quick path without it'*)
      fail "$doc still says a card made with --flow quick needs no --quick" ;; esac
  else
    fail "there is no $doc"
  fi
  doc=guide/tasks/quick-cards.md
  if [ -f "$ROOT/$doc" ]; then
    text=$(tr '\n' ' ' < "$ROOT/$doc")
    for want in '`ocnus linear new <space> --flow quick`' 'the Brainstorm chat makes a card so when you ask for the quick path'; do
      case $text in *"$want"*) ;; *) fail "$doc does not say '$want'" ;; esac
    done
  else
    fail "there is no $doc"
  fi
}

# Each chat's prompt, a space's and the Dashboard's, says how it changes a
# card, in a rule that comes after the one on making a card, and in a
# space's prompt before the one on starting a card: only when the human asks,
# only a card they name, never one on its own, not even one it has just
# made, and only what they asked to change: its type, title or description,
# a comment or its relations, whose own commands
# case_brainstorm_prompts_comment_relate_and_search checks. It changes any
# card that is not in flight, whether or not it has been written up, which
# case_brainstorm_prompts_leave_cards_in_flight_to_the_orchestrate_chat
# checks, so it no longer refuses one that has left Backlog or has a
# Specification. It reads the card first with `ocnus linear read`, sets its type with `ocnus
# linear type`, and changes its title or its description with `ocnus linear
# edit`, with --title, with --description or with both. A new description is
# the text above the card's sections alone, which the command keeps, and
# never a section or its heading; a section the human asks to change is left
# to the card's agent. It tells the human the card's ID, its link and what
# changed, and when a command fails, any of the four, says what it said and
# tries no other way: no Linear tools.
case_brainstorm_prompts_say_how_the_chat_changes_a_card() {
  local prompt f text rule before want
  for prompt in brainstorm brainstorm-dashboard; do
    f=$ROOT/prompts/$prompt.md
    [ -f "$f" ] || { fail "there is no prompts/$prompt.md"; continue; }
    text=$(tr '\n' ' ' < "$f")
    case $text in *'Change a card only when the human asks'*) ;;
      *) fail "prompts/$prompt.md does not say 'Change a card only when the human asks'"; continue ;; esac
    # The rule, from its first line to the end of the prompt.
    rule='Change a card only when the human asks'${text#*'Change a card only when the human asks'}
    case ${text%%'Change a card only when the human asks'*} in *'Make a card only when the human asks for one'*) ;;
      *) fail "prompts/$prompt.md does not say how to change a card after how to make one" ;; esac
    case $rule in *'Make a card only when'*) fail "prompts/$prompt.md says how to change a card before how to make one" ;; esac
    if [ "$prompt" = brainstorm ]; then
      case $rule in *'Start a card only when the human tells you to'*) ;;
        *) fail "prompts/$prompt.md does not say how to change a card before how to start one" ;; esac
      rule=${rule%%'Start a card only when'*}
    fi
    for want in 'only a card they name' 'Never change one on your own, not even one you have just made' \
        'You may change any card that is not in flight, whether or not it has been written up' \
        'set its type, change its title or its description, comment on it, or relate it to other cards, or more than one of these, and nothing else' \
        'Change only what the human asked you to change, and leave the rest of the card as it is' \
        'ocnus linear read <card ID>' 'ocnus linear type <card ID> ' '`feat`, `fix` or `chore`' \
        'ocnus linear edit <card ID> --title ' ' --description <<' '`--title` with the new title as one argument' \
        '`--description` with the new description on stdin' 'leaving out what the human did not ask to change' \
        'takes the place of that text alone, above the sections' 'the command keeps the sections as they are' \
        "never a section or a section's heading" 'A card with no sections has its whole description replaced' \
        "When the human asks you to change one of a card's sections, change nothing" \
        "suggest they tell that card's agent instead" "tell the human the card's ID and link" 'and what changed' \
        'When `ocnus linear type`, `ocnus linear edit`, `ocnus linear comment` or `ocnus linear relate` fails, tell the human what it said' \
        'try no other way to change the card: no Linear tools'; do
      case $rule in *"$want"*) ;; *) fail "prompts/$prompt.md does not say, in how it changes a card, '$want'" ;; esac
    done
    # It no longer keeps away from a card that has been written up, nor has
    # a description take the place of the whole of one.
    for want in 'has left Backlog' 'has a Specification, change nothing' 'takes the place of the whole of the one there'; do
      case $rule in *"$want"*) fail "prompts/$prompt.md still says, in how it changes a card, '$want'" ;; esac
    done
    # The card is read before it is changed.
    for want in 'ocnus linear type' 'ocnus linear edit'; do
      before=${rule%%"$want"*}
      case $before in *'ocnus linear read'*) ;; *) fail "prompts/$prompt.md does not name ocnus linear read before $want" ;; esac
    done
  done
  text=$(tr '\n' ' ' < "$ROOT/prompts/brainstorm-dashboard.md")
  for want in 'ocnus linear type' 'ocnus linear edit'; do
    case $text in *"run \`$want\` with the card's ID, which needs no space"*) ;;
      *) fail "prompts/brainstorm-dashboard.md does not say $want needs no space" ;; esac
  done
}

# The docs say that the chat changes a card: the Brainstorm chat's one file,
# guide/tasks/the-brainstorm-chat.md, that it does so only when you ask, on
# any card that is not in flight, whether or not it has been written up,
# with `ocnus linear type <card> <type>` and `ocnus linear edit <card>`,
# which keeps a card's sections, and no longer that it keeps away from a card
# that has left Backlog or has a Specification, nor that it changes any card
# whatever its status, for a space's chat and for the Dashboard's, with each
# command's usage, and that a worktree's copy refuses `linear edit` and
# `linear type`. It says what a card in flight is, read from `ocnus task
# log`, that the chat changes nothing on one and names the Orchestrate chat
# for it, and what it still changes, a space's chat and the Dashboard's,
# which reads `ocnus task log --all`; and the Orchestrate chat's file says
# that changes to a card in flight are its own. The glossary's Brainstorm
# chat entry says that it does so only when the human asks, with both
# commands, on a card not in flight, and no longer whatever the card's
# status. The case's copy of the repo has no docs, so they are read where
# the tests are, each as one line, since a phrase may wrap onto the next.
case_brainstorm_docs_say_the_chat_changes_a_card() {
  local doc=guide/tasks/the-brainstorm-chat.md text want glossary
  if [ -f "$ROOT/$doc" ]; then
    text=$(tr '\n' ' ' < "$ROOT/$doc")
    for want in 'changes a card only when you ask it to' 'but any card that is not in flight, whether or not it has been written up' \
        '`ocnus linear type <card> <feat|fix|chore>`' '`ocnus linear edit <card>`' \
        '`ocnus linear edit` keeps the sections as they are' "suggests you tell that card's agent instead" \
        '**It leaves changes to a card in flight to the Orchestrate chat**' \
        'A card is in flight from when it is started until it is done or canceled' \
        '`ocnus task log <space>` lists it as neither merged nor closed' \
        'shows it in a started status, such as In Progress or In Review' \
        'for a card in flight it changes nothing and tells you that the Orchestrate chat beside it' \
        'It still changes a card that has not been started' \
        'still comments on a card that is done or canceled and relates it to others' \
        'It relates a card it has made to a card in flight when you ask'; do
      case $text in *"$want"*) ;; *) fail "$doc does not say '$want'" ;; esac
    done
    case $text in *'a card that has left Backlog or has a Specification'*)
      fail "$doc still says the chat changes nothing on a card that has left Backlog or has a Specification" ;; esac
    case $text in *'any card, whatever its status'*) fail "$doc still says the chat changes any card, whatever its status" ;; esac
    # What it says of the Dashboard's chats.
    case $text in *'`ocnus linear type <card> <type>` and `ocnus linear edit <card>`, which need no space'*) ;;
      *) fail "$doc does not say the Dashboard's chat changes a card with ocnus linear type and ocnus linear edit, which need no space" ;; esac
    for want in "as a space's chat does, any card that is not in flight" \
        "It leaves changes to a card in flight to the Dashboard's Orchestrate chat beside it" '`ocnus task log --all`'; do
      case ${text#*"## The Dashboard's chats"} in *"$want"*) ;; *) fail "$doc does not say of the Dashboard's chat '$want'" ;; esac
    done
    for want in 'ocnus linear edit <card> [--title <title>] [--description]' 'ocnus linear type <card> <feat|fix|chore>'; do
      case $text in *"$want"*) ;; *) fail "$doc does not give the usage '$want'" ;; esac
    done
    for want in '`linear edit` changes one' '`linear type` sets one'"'"'s type'; do
      case $text in *"$want"*) ;; *) fail "$doc does not say a worktree's copy refuses it: '$want'" ;; esac
    done
  else
    fail "there is no $doc"
  fi
  glossary=$(awk '/^## / { on = ($0 == "## Brainstorm chat") } on' "$ROOT/GLOSSARY.md" | tr '\n' ' ')
  [ -n "$glossary" ] || { fail "the glossary has no Brainstorm chat entry"; return; }
  for want in 'changes a card'"'"'s type, title or description only when the human asks' \
      'only a card they name that is not in flight, one started and not yet done or canceled' \
      "whose changes are the Orchestrate chat's" '`ocnus linear type`' '`ocnus linear edit`'; do
    case $glossary in *"$want"*) ;; *) fail "the glossary's Brainstorm chat does not say '$want': $glossary" ;; esac
  done
  case $glossary in *'still in Backlog'*) fail "the glossary's Brainstorm chat still keeps it to a card in Backlog: $glossary" ;; esac
  case $glossary in *'whatever its status'*) fail "the glossary's Brainstorm chat still changes a card whatever its status: $glossary" ;; esac
  doc=guide/tasks/the-orchestrate-chat.md
  if [ -f "$ROOT/$doc" ]; then
    text=$(tr '\n' ' ' < "$ROOT/$doc")
    case $text in *'Changes to a card in flight, one that has been started and is not yet done or canceled, are its own'*) ;;
      *) fail "$doc does not say that changes to a card in flight are the Orchestrate chat's own" ;; esac
  else
    fail "there is no $doc"
  fi
}

# --- cards in flight are the Orchestrate chat's -----------------------------

# Each Brainstorm prompt, a space's and the Dashboard's, says in its rule on
# changing a card, up to a space's rule on starting one, what a card in
# flight is: one started and not yet done or canceled, which `ocnus task
# log` lists as neither merged nor closed, a space's with {space} and the
# Dashboard's with --all, whose lines name each card's space, or which
# `ocnus linear read` shows in a started status. It reads `ocnus task log`
# before it sets a type, edits, comments or relates, and for a card in
# flight changes nothing and says the Orchestrate chat beside it makes that
# change. It still changes a card not started, comments on and relates a
# card done or canceled, and relates a card it has made to a card in flight,
# and no longer says it may change any card whatever its status. Each
# Orchestrate prompt says, in its own rule on changing a card, that changes
# to a card in flight are its own, which the Brainstorm chat sends it.
case_brainstorm_prompts_leave_cards_in_flight_to_the_orchestrate_chat() {
  local prompt f text rule log other want cmd before
  for prompt in brainstorm brainstorm-dashboard; do
    f=$ROOT/prompts/$prompt.md
    [ -f "$f" ] || { fail "there is no prompts/$prompt.md"; continue; }
    text=$(tr '\n' ' ' < "$f")
    case $text in *'Change a card only when the human asks'*) ;;
      *) fail "prompts/$prompt.md does not say 'Change a card only when the human asks'"; continue ;; esac
    rule='Change a card only when the human asks'${text#*'Change a card only when the human asks'}
    rule=${rule%%'Start a card only when'*}
    log='ocnus task log {space}' other='ocnus task log --all'
    if [ "$prompt" = brainstorm-dashboard ]; then
      log='ocnus task log --all' other='ocnus task log {space}'
    fi
    for want in 'You may change any card that is not in flight, whether or not it has been written up' \
        'A card is in flight from when it is started until it is done or canceled' \
        "before you change a card, read \`$log\` too" 'lists it as neither merged nor closed' \
        'shows it in a started status, such as In Progress or In Review' \
        'unless `ocnus linear read` shows it in a done or canceled status' \
        'For a card in flight, change nothing' \
        'Orchestrate chat beside you, under the Orchestrate pill over this chat, makes that change' \
        'A card that has not been started' 'you change as this rule says' \
        'A card that is done or canceled is not in flight: you may comment on it and relate it to other cards' \
        'relate a card you have made in this chat to a card in flight' \
        'ocnus linear relate <the card you made> <the card in flight>' 'since the change is to the card you made'; do
      case $rule in *"$want"*) ;; *) fail "prompts/$prompt.md does not say, in how it changes a card, '$want'" ;; esac
    done
    case $rule in *"$other"*) fail "prompts/$prompt.md reads $other, not $log" ;; esac
    case $rule in *'You may change any card, whatever its status'*)
      fail "prompts/$prompt.md still says it may change any card, whatever its status" ;; esac
    # Where the card stands is read before any command that changes it.
    for cmd in 'ocnus linear type' 'ocnus linear edit' 'ocnus linear comment' 'ocnus linear relate'; do
      case $rule in *"$cmd"*) ;; *) fail "prompts/$prompt.md does not name $cmd in how it changes a card"; continue ;; esac
      before=${rule%%"$cmd"*}
      case $before in *"$log"*) ;; *) fail "prompts/$prompt.md does not read $log before $cmd" ;; esac
    done
  done
  case $(tr '\n' ' ' < "$ROOT/prompts/brainstorm-dashboard.md") in
    *"each line starting with its space's name"*) ;;
    *) fail "prompts/brainstorm-dashboard.md does not say ocnus task log --all names each card's space" ;; esac
  for prompt in orchestrate orchestrate-dashboard; do
    f=$ROOT/prompts/$prompt.md
    [ -f "$f" ] || { fail "there is no prompts/$prompt.md"; continue; }
    text=$(tr '\n' ' ' < "$f")
    rule='Change a card only when the human asks'${text#*'Change a card only when the human asks'}
    rule=${rule%%'To set its type'*}
    for want in 'You may change any card, whatever its status' \
        'Changes to a card in flight, one that has been started and is not yet done or canceled, are yours' \
        'the Brainstorm chat beside you makes none, and sends the human here for them'; do
      case $rule in *"$want"*) ;; *) fail "prompts/$prompt.md does not say, in how it changes a card, '$want'" ;; esac
    done
  done
}

# --- comments, relations and the search -------------------------------------

# Each Brainstorm prompt, a space's and the Dashboard's, says how the chat
# comments on a card, relates it to other cards and searches every card, as
# comment_relate_search_said checks: a space's chat searches its space's
# cards, and the Dashboard's every space's.
case_brainstorm_prompts_comment_relate_and_search() {
  comment_relate_search_said brainstorm '{space}'
  comment_relate_search_said brainstorm-dashboard --all
}

# The docs say so too: the Brainstorm chat's one file, that it searches
# every card, done ones too, when you ask, and comments on a card and
# relates it to others only when you ask, a comment never in the card's
# description, with each command's usage and a link to what the commands
# do; that a worktree's copy refuses comment and relate but runs the
# search, which only reads; and that the Dashboard's chat searches every
# space and comments and relates with no space. The glossary's Brainstorm
# chat entry says the same of either chat. Each is read as one line, since
# a phrase may wrap onto the next.
case_brainstorm_docs_say_the_chat_comments_relates_and_searches() {
  local doc=guide/tasks/the-brainstorm-chat.md text want glossary
  if [ -f "$ROOT/$doc" ]; then
    text=$(tr '\n' ' ' < "$ROOT/$doc")
    for want in 'ocnus linear comment <card>' 'ocnus linear relate <card> <other>...' \
        'ocnus linear search <space> <word>...' 'ocnus linear search --all <word>...' \
        '**It searches every card when you ask**' 'whatever its status, done, canceled and archived ones too' \
        '**It comments on a card and relates it to other cards only when you ask**' 'never in its description' \
        '[Tasks: cards from the command line](cards-from-the-command-line.md)' \
        '`linear comment` comments on one, and `linear relate` relates one to others' 'It runs `linear search`, which only reads' \
        "\`ocnus linear search --all <word>...\`, which names each card's space" \
        '`ocnus linear comment <card>` and `ocnus linear relate <card> <other>...`, which need no space'; do
      case $text in *"$want"*) ;; *) fail "$doc does not say '$want'" ;; esac
    done
  else
    fail "there is no $doc"
  fi
  glossary=$(awk '/^## / { on = ($0 == "## Brainstorm chat") } on' "$ROOT/GLOSSARY.md" | tr '\n' ' ')
  [ -n "$glossary" ] || { fail "the glossary has no Brainstorm chat entry"; return; }
  for want in 'Either chat comments on a card and relates it to other cards only when the human asks' \
      '`ocnus linear comment`' '`ocnus linear relate`' 'searches every card, done ones too, with `ocnus linear search`'; do
    case $glossary in *"$want"*) ;; *) fail "the glossary's Brainstorm chat does not say '$want': $glossary" ;; esac
  done
}

# --- sessions are the Orchestrate chat's ------------------------------------

# Only an Orchestrate or Admin chat manages a card's session: a Brainstorm
# chat's claude, a space's and the Dashboard's, is denied the commands that
# close, resume or restart a card's session, answer its agent, send it a
# message or end a shell it left running, as rules of its Bash tool beside
# the tools that change files, and an Orchestrate chat's, a space's and the
# Dashboard's, the tools that change files alone. Neither runs with
# permission prompts off. An Admin chat's, a space's and the Dashboard's, is
# denied nothing, and runs with --permission-mode=bypassPermissions, so that
# no permission prompt shows.
case_brainstorm_denies_the_session_commands_to_brainstorm_alone() {
  chat_demo
  local kind whose got want mode
  for kind in brainstorm orchestrate admin; do
    for whose in demo --dashboard; do
      rm -f "$TMP/hc-run.json"
      "$E" "$kind" "$whose" --new --json >/dev/null 2>"$TMP/err" ||
        { fail "$kind $whose --new exited non-zero: $(cat "$TMP/err")"; continue; }
      got=$(jq -r '.[(index("--") + 1):][] | select(startswith("--disallowedTools="))' "$TMP/hc-run.json" 2>&1)
      mode=$(jq -r '.[(index("--") + 1):][] | select(startswith("--permission-mode") or startswith("--dangerously"))' \
        "$TMP/hc-run.json" 2>&1)
      case $kind in
        admin) want='' ;;
        orchestrate) want='--disallowedTools=Edit,Write,NotebookEdit' ;;
        *) want='--disallowedTools=Edit,Write,NotebookEdit,Bash(ocnus task close:*),Bash(ocnus task resume:*),Bash(ocnus task restart:*),Bash(ocnus task answer:*),Bash(ocnus task shells:*),Bash(ocnus task tell:*)' ;;
      esac
      [ "$got" = "$want" ] || fail "the $kind chat for $whose is denied '$got', not '$want'"
      want=''
      [ "$kind" != admin ] || want='--permission-mode=bypassPermissions'
      [ "$mode" = "$want" ] || fail "the $kind chat for $whose runs with '$mode', not '$want'"
    done
  done
}

# Each Brainstorm prompt, a space's and the Dashboard's, says the chat
# closes no card's session, resumes or restarts none, and answers no agent,
# even when the human tells it to, and that the Orchestrate chat beside it
# does; that it sends no card's agent a message, which the human sends from
# the card's view on the web page; and names none of those commands but to
# say it runs none of them. A space's chat still starts a card with
# `ocnus task new`, and the Dashboard's starts none, but has the Orchestrate
# chat start it.
case_brainstorm_prompts_leave_sessions_to_the_orchestrate_chat() {
  local prompt f text rest want cmd
  local rule="You close no card's session, resume or restart none, end no shell its agent left running, and answer no agent's question, even when the human tells you to"
  local none='run none of `ocnus task close`, `ocnus task resume`, `ocnus task restart`, `ocnus task shells` or `ocnus task answer`'
  local tell="You send no card's agent a message either, even when the human tells you to: the human sends one from the card's view on the web page"
  local no_tell='run no `ocnus task tell`'
  for prompt in brainstorm brainstorm-dashboard; do
    f=$ROOT/prompts/$prompt.md
    [ -f "$f" ] || { fail "there is no prompts/$prompt.md"; continue; }
    text=$(tr '\n' ' ' < "$f")
    for want in "$rule" 'Orchestrate chat beside you does, under the Orchestrate pill over this chat' \
        'When the human asks you for one of them, tell them so' "$none" "$tell" "$no_tell"; do
      case $text in *"$want"*) ;; *) fail "prompts/$prompt.md does not say '$want'" ;; esac
    done
    rest=${text/"$none"/}
    rest=${rest/"$no_tell"/}
    for cmd in close resume restart shells answer tell; do
      case $rest in *"ocnus task $cmd"*) fail "prompts/$prompt.md names ocnus task $cmd but to say it runs none" ;; esac
    done
  done
  case $(tr '\n' ' ' < "$ROOT/prompts/brainstorm.md") in *'ocnus task new {space} <card ID>'*) ;;
    *) fail "prompts/brainstorm.md no longer starts a card with ocnus task new" ;; esac
  case $(tr '\n' ' ' < "$ROOT/prompts/brainstorm-dashboard.md") in
    *'You start no card either: the human starts one from the card list, or has the Orchestrate chat beside you start it'*) ;;
    *) fail "prompts/brainstorm-dashboard.md does not send the human to the Orchestrate chat to start a card" ;; esac
}

# The docs say the same: the Brainstorm chat's one file, for a space's chat
# and the Dashboard's, that it closes, resumes, restarts and answers nothing,
# that the Orchestrate chat does, that it sends no card's agent a message,
# and the rules Claude Code is given for it;
# and the glossary's Brainstorm chat entry, that neither chat does, and that
# the Orchestrate chat does.
case_brainstorm_docs_leave_sessions_to_the_orchestrate_chat() {
  local doc=guide/tasks/the-brainstorm-chat.md text want glossary
  if [ -f "$ROOT/$doc" ]; then
    text=$(tr '\n' ' ' < "$ROOT/$doc")
    for want in '**It closes, resumes, restarts and answers nothing**, even when you tell it to' \
        "are the Orchestrate chat's, under the pill beside it" \
        'Claude Code refuses it `ocnus task close`, `ocnus task resume`, `ocnus task restart`, `ocnus task answer` and `ocnus task shells`' \
        "Nor does it send a card's agent a message, which you send from the card's view on the web page" \
        'Claude Code refuses it `ocnus task tell` too' \
        '`--disallowedTools=Edit,Write,NotebookEdit,Bash(ocnus task close:*),Bash(ocnus task resume:*),Bash(ocnus task restart:*),Bash(ocnus task answer:*),Bash(ocnus task shells:*),Bash(ocnus task tell:*)`' \
        "**It closes, resumes, restarts and answers nothing either**, as a space's Brainstorm chat: the Dashboard's Orchestrate chat does"; do
      case $text in *"$want"*) ;; *) fail "$doc does not say '$want'" ;; esac
    done
  else
    fail "there is no $doc"
  fi
  glossary=$(awk '/^## / { on = ($0 == "## Brainstorm chat") } on' "$ROOT/GLOSSARY.md" | tr '\n' ' ')
  case $glossary in *"Neither closes, resumes or restarts a card's session, nor answers an agent: the Orchestrate chat beside it does."*) ;;
    *) fail "the glossary's Brainstorm chat does not leave sessions to the Orchestrate chat: $glossary" ;; esac
}

# --- not a task, not an agent -----------------------------------------------

# Each chat's terminal has ocnus's two labels for the chat, the space's and
# its own ID, and the labels of its tab, named brainstorm: new as the chat
# is, and neither of the two that make an agent's: ocnus.space, which
# everything that lists or counts agents asks herdr-core for, and
# ocnus.card. Starting two records no hand-off, no start and no merge watch:
# two terminals are run, the chats'.
case_brainstorm_labels_the_chat_as_no_agent() {
  chat_demo
  local label run out
  out=$(chat_json demo)
  chats "t9:demo:live:$(jq -r '.chats[0].id' <<< "$out")"
  "$E" brainstorm demo --new --json >/dev/null 2>"$TMP/err" || fail "brainstorm --new exited non-zero: $(cat "$TMP/err")"
  [ "$(grep -c '' "$TMP/hc-runs.jsonl")" = 2 ] || fail "did not start two chats: $(hc_calls)"
  for run in 1 2; do
    sed -n "${run}p" "$TMP/hc-runs.jsonl" > "$TMP/hc-run.json"
    [ "$(hc_run_label ocnus.brainstorm)" = demo ] || fail "chat $run has no ocnus.brainstorm label: $(hc_run_opts)"
    grep -Eqx 'ch[0-9a-f]{32}' <<<"$(hc_run_label ocnus.brainstorm.chat)" || fail "chat $run has no chat label: $(hc_run_opts)"
    [ "$(hc_run_label ocnus.tab)" = 'brainstorm: new' ] || fail "chat $run's tab is not named brainstorm: new: $(hc_run_opts)"
    for label in herdr.space herdr.tab; do
      [ -n "$(hc_run_label "$label")" ] || fail "chat $run has no $label label: $(hc_run_opts)"
    done
    for label in ocnus.space ocnus.card; do
      [ -z "$(hc_run_label "$label")" ] || fail "chat $run has the label $label: $(hc_run_opts)"
    done
    [ "$(jq '[.[:index("--")][] | select(. == "--label")] | length' "$TMP/hc-run.json")" = 5 ] ||
      fail "chat $run has labels besides its own and its tab's: $(hc_run_opts)"
  done
  [ "$(hc_runs)" = 2 ] || fail "ran something besides the two chats: $(hc_calls)"
  [ ! -e "$HOME/.config/ocnus/ocnus.db" ] ||
    [ "$(sqlite3 "$HOME/.config/ocnus/ocnus.db" 'select count(*) from handoffs;' 2>&1)" = 0 ] ||
    fail "recorded a hand-off: $(sqlite3 "$HOME/.config/ocnus/ocnus.db" 'select * from handoffs;' 2>&1)"
  [ -z "$("$E" task log demo --json 2>/dev/null | jq -c '.cards[]?')" ] || fail "task log lists a card: $("$E" task log demo --json)"
}

# A hand-off, and the log of the space and of its card, which must exit zero,
# each with how long it has stood where it is taken out, as it ticks on, and
# the times of the card's Trace, whose step under way runs to now.
log_view() {
  "$E" task log demo --json | jq -cS 'walk(if type == "object" then del(.for, .seconds, .waiting, .since) else . end)'
  "$E" task log demo ABC-122 --json |
    jq -cS 'walk(if type == "object" then del(.for, .seconds, .waiting, .since) else . end)'" | $TRACE_UNTIMED"
  "$E" task log demo | sed -E 's/ for [0-9][0-9dhms ]*(, |$)/ for (time)\1/'
  "$E" task log demo ABC-122 | sed -E 's/ for [0-9][0-9dhms ]*(, |$)/ for (time)\1/'
}

# With two chats running, the log of the space and of each card reads as it
# does without them, with the app closed and with it open: herdr-core lists
# them under no space's label, and the app lists their tabs, each named as
# its chat is, brainstorm: and its topic, which is no card's tab, even when
# the topic names the card.
case_task_log_reads_the_same_with_a_chat_running() {
  chat_demo
  printf 'step: define\nstatus: done\nnext: plan\nsummary: Wrote the Specification.\n' |
    "$E" task handoff demo ABC-122 >/dev/null || fail "could not record a hand-off"
  local without with t
  without=$(log_view) || fail "task log exited non-zero"
  chats t7:demo:live:chA t8:demo:live:chB
  for t in t7 t8; do
    jq -cn --arg t "$t" --arg id "$([ "$t" = t7 ] && echo chA || echo chB)" \
      '{address: $t, pid: 4300, state: "live", keep: false,
        labels: {"ocnus.brainstorm": "demo", "ocnus.brainstorm.chat": $id, "ocnus.tab": "Brainstorm",
          "herdr.space": "sp-demo", "herdr.tab": ("tb-Brainstorm-" + $t)},
        foreground: {pid: 4301, name: "2.1.332"}, status: {app: "claude-code", state: "working"},
        status_ms: null, reported: true}' > "$TMP/hc-get-$t.json"
  done
  with=$(log_view) || fail "task log exited non-zero with the chats running"
  [ "$with" = "$without" ] || fail "the log changed with the chats running: $(diff <(printf '%s\n' "$without") <(printf '%s\n' "$with"))"
  # The brainstorm mod has named the chats' tabs: one chat has no topic yet,
  # and the other's names the card.
  herdr_tabs Brainstorm:t7 Brainstorm:t8
  jq '(.spaces[] | select(.id == "sp-demo") | .tabs) |=
      [.[0] + {name: "brainstorm: new"}, .[1] + {name: "brainstorm: ABC-122 export columns"}]' \
    "$TMP/herdr-ls.json" > "$TMP/herdr-ls.next"
  mv "$TMP/herdr-ls.next" "$TMP/herdr-ls.json"
  herdr_as running
  with=$(log_view) || fail "task log exited non-zero with the app open"
  [ "$with" = "$without" ] || fail "the log changed with the app open: $(diff <(printf '%s\n' "$without") <(printf '%s\n' "$with"))"
  ! grep -Eq 'get t[78]' <<<"$(hc_calls)" || fail "task log asked about a chat's terminal: $(hc_calls)"
}

# What the Dashboard's panels read of every space at once, which must exit
# zero: `task log --all` and `task asks --all`, each as JSON and as words,
# with how long each card has stood where it is, or each question has
# waited, taken out, as it ticks on.
all_view() {
  "$E" task log --all --json | jq -cS 'walk(if type == "object" then del(.for, .seconds, .waiting, .since) else . end)'
  "$E" task asks --all --json | jq -cS 'walk(if type == "object" then del(.seconds) else . end)'
  "$E" task log --all | sed -E 's/ for [0-9][0-9dhms ]*(, |$)/ for (time)\1/'
  "$E" task asks --all | sed -E 's/, [0-9][0-9dhms ]* ago/, (time) ago/'
}

# With two of the Dashboard's chats running, every space at once reads as it
# does without them, with the app closed and with it open: herdr-core lists
# them under no space's label, and the app lists their tabs in the
# Dashboard's Herdr space, which is no space's, each named as its chat is,
# even when the topic names a card. So they are in no list of cards, agents
# or questions.
case_every_space_reads_the_same_with_a_dashboard_chat_running() {
  chat_demo
  space_made other
  printf 'step: define\nstatus: done\nnext: plan\nsummary: Wrote the Specification.\n' |
    "$E" task handoff demo ABC-122 >/dev/null || fail "could not record a hand-off"
  printf 'step: plan\nstatus: needs-human\nquestion: Which export format?\noptions: CSV | JSON\n' |
    "$E" task handoff demo ABC-123 >/dev/null || fail "could not record a question"
  local without with t
  without=$(all_view) || fail "the --all forms exited non-zero"
  for t in ABC-122 'Which export format?'; do
    case $without in *"$t"*) ;; *) fail "every space at once does not have '$t' to begin with: $without" ;; esac
  done
  chats t7:_dashboard:live:chA t8:_dashboard:live:chB
  for t in t7 t8; do
    jq -cn --arg t "$t" --arg id "$([ "$t" = t7 ] && echo chA || echo chB)" \
      '{address: $t, pid: 4300, state: "live", keep: false,
        labels: {"ocnus.brainstorm": "_dashboard", "ocnus.brainstorm.chat": $id, "ocnus.tab": "brainstorm: new",
          "herdr.space": "sp-dash", "herdr.tab": ("tb-" + $t)},
        foreground: {pid: 4301, name: "2.1.332"}, status: {app: "claude-code", state: "blocked", kind: "question"},
        status_ms: null, reported: true}' > "$TMP/hc-get-$t.json"
  done
  with=$(all_view) || fail "the --all forms exited non-zero with the chats running"
  [ "$with" = "$without" ] || fail "every space read otherwise with the chats running: $(diff <(printf '%s\n' "$without") <(printf '%s\n' "$with"))"
  # The app shows the Dashboard, whose two tabs are the chats': one has no
  # topic yet, and the other's names a card.
  herdr_tabs
  jq --arg dash "$HOME/.config/ocnus/dashboard" '.spaces += [{id: "sp-dash", name: "Dashboard", folder: $dash, tabs: [
      {id: "tb-t7", name: "brainstorm: new", terminals: [{terminal: "t7", status: "blocked"}]},
      {id: "tb-t8", name: "brainstorm: ABC-123 export format", terminals: [{terminal: "t8", status: "blocked"}]}]}]' \
    "$TMP/herdr-ls.json" > "$TMP/herdr-ls.next"
  mv "$TMP/herdr-ls.next" "$TMP/herdr-ls.json"
  herdr_as running
  with=$(all_view) || fail "the --all forms exited non-zero with the app open"
  [ "$with" = "$without" ] || fail "every space read otherwise with the app open: $(diff <(printf '%s\n' "$without") <(printf '%s\n' "$with"))"
  ! grep -Eq 'get t[78]' <<<"$(hc_calls)" || fail "an --all form asked about a chat's terminal: $(hc_calls)"
}

# --- when there is no chat --------------------------------------------------

# No such space, a herdr-core that will not start, a harness that is not on
# PATH, and a herdr-core that will not run the chat, each exit non-zero with
# one line saying why, run nothing, and print nothing on stdout with --json.
case_brainstorm_says_why_it_cannot_start() {
  chat_demo
  "$E" brainstorm nope --json >"$TMP/out" 2>"$TMP/err" && fail "found a chat for a space that does not exist"
  said_why "nope" "no such space"
  : > "$TMP/core-stopped"
  : > "$TMP/core-wont-start"
  "$E" brainstorm demo --json >"$TMP/out" 2>"$TMP/err" && fail "found a chat with herdr-core stopped"
  said_why "herdr-core is not running" "herdr-core stopped"
  rm -f "$TMP/core-stopped" "$TMP/core-wont-start"
  rm "$TMP/bin/claude"
  "$E" brainstorm demo --json >"$TMP/out" 2>"$TMP/err" && fail "started a chat with no harness"
  said_why "'claude' is not on your PATH" "no harness"
  stub claude
  mv "$TMP/bin/hc" "$TMP/hc-core"
  { printf '#!/usr/bin/env bash\nT=%q\n' "$TMP"; cat <<'EOF'; } | stand_in "$TMP/bin/hc"
if [ "$1" = run ]; then
  echo '{"error":{"kind":"spawn","message":"could not start the shell"}}' >&2
  echo 'see: hc run --help' >&2
  exit 1
fi
exec "$T/hc-core" "$@"
EOF
  "$E" brainstorm demo --json >"$TMP/out" 2>"$TMP/err" && fail "said it started a chat herdr-core did not run"
  said_why "could not start the shell" "herdr-core would not run it"
  "$E" brainstorm >"$TMP/out" 2>"$TMP/err" && fail "brainstorm with no space exited zero"
  said_why "usage: ocnus brainstorm <space> [--new | --close <chat> | --show <chat>] [--json]" "no space given"
  "$E" brainstorm demo --jsn >"$TMP/out" 2>"$TMP/err" && fail "brainstorm took an unknown option"
  said_why "unknown option" "an unknown option"
  "$E" brainstorm demo --close --json >"$TMP/out" 2>"$TMP/err" && fail "brainstorm --close took no chat"
  said_why "which chat?" "--close with no chat"
  "$E" brainstorm demo --show --json >"$TMP/out" 2>"$TMP/err" && fail "brainstorm --show took no chat"
  said_why "which chat?" "--show with no chat"
  "$E" brainstorm demo --new --close chA --json >"$TMP/out" 2>"$TMP/err" && fail "brainstorm took --new and --close at once"
  said_why "one of --new, --close and --show at a time" "--new and --close at once"
  "$E" brainstorm demo --close chA --show chB --json >"$TMP/out" 2>"$TMP/err" &&
    fail "brainstorm took --close and --show at once"
  said_why "one of --new, --close and --show at a time" "--close and --show at once"
}

# --- the mod ----------------------------------------------------------------

# The brainstorm mod's folder, and node, which runs its pills.js: the binary
# of the one on the PATH the run starts with, as test/layout-switch.sh finds
# it. setup narrows the PATH to /usr/bin and /bin, where node rarely is.
# Empty when there is no node.
BRAINSTORM_MOD=$ROOT/herdr/mods/brainstorm
NODE=$(node -p 'process.execPath' 2>/dev/null) || NODE=

# pills_js <checks>: what node prints for the checks, which are JavaScript
# run after pills.js as one module, so they call what it exports by name.
# Fails, saying why, when there is no node or no pills.js.
pills_js() {
  [ -n "$NODE" ] ||
    { echo "there is no node on the PATH the tests started with, and it takes one to run pills.js"; return 1; }
  [ -f "$BRAINSTORM_MOD/pills.js" ] || { echo "there is no herdr/mods/brainstorm/pills.js"; return 1; }
  { cat "$BRAINSTORM_MOD/pills.js"; printf '\n%s\n' "$1"; } | "$NODE" --input-type=module 2>&1
}

# The pills, as pills.js works them out: three kinds, Brainstorm,
# Orchestrate and Admin. Which is picked, from the kinds' answers: the kind
# they say is picked, or the one that says one when the others are missing
# or say none; when they say different kinds, as answers read a moment
# apart may, that of the one read last, the last kind that says one, Admin's
# when it says one; and when none says one, as before any chat has shown,
# the one picked now, or else Brainstorm, a kind it does not know being
# none. Each pill, Brainstorm, Orchestrate then Admin, says its kind's name,
# counts its kind's open chats, with no count, null, for a kind whose chats
# are not known, and is on when its kind is picked. The line beside them is
# the space's name, then what the picked kind may do: a Brainstorm chat
# thinks out loud and makes, changes and starts cards, an Orchestrate chat
# says what is stuck and why, and makes and changes cards, and an Admin chat
# has every tool and no permission prompts, and asks first before anything
# it cannot undo.
case_brainstorm_pills_pick_count_and_say() {
  local out want
  out=$(pills_js '
    const b = (p) => ({ kind: "brainstorm", picked: p, chats: [] });
    const o = (p) => ({ kind: "orchestrate", picked: p, chats: [] });
    const a = (p) => ({ kind: "admin", picked: p, chats: [] });
    console.log(JSON.stringify(KINDS));
    for (const [answers, now] of [
      [{ brainstorm: b("orchestrate"), orchestrate: o("orchestrate") }, null],
      [{ brainstorm: b("brainstorm"), orchestrate: o("brainstorm") }, "orchestrate"],
      [{ brainstorm: b(null), orchestrate: o(null) }, null],
      [{ brainstorm: b(null), orchestrate: o(null) }, "orchestrate"],
      [{ brainstorm: b("brainstorm"), orchestrate: o("orchestrate") }, "brainstorm"],
      [{ brainstorm: b("orchestrate"), orchestrate: o("brainstorm") }, "orchestrate"],
      [{ brainstorm: null, orchestrate: o("orchestrate") }, null],
      [{ brainstorm: b("orchestrate") }, null],
      [{ brainstorm: b("brainstorm"), orchestrate: o(null) }, "orchestrate"],
      [{ brainstorm: b("nonsense"), orchestrate: o(null) }, "orchestrate"],
      [{}, "nonsense"],
      [null, null],
      [{ brainstorm: b("admin"), orchestrate: o("admin"), admin: a("admin") }, null],
      [{ brainstorm: b("brainstorm"), orchestrate: o("orchestrate"), admin: a("admin") }, "brainstorm"],
      [{ brainstorm: b("orchestrate"), orchestrate: o("orchestrate"), admin: a("orchestrate") }, "admin"],
      [{ brainstorm: b(null), orchestrate: o(null), admin: a(null) }, "admin"],
      [{ brainstorm: b("brainstorm"), orchestrate: o(null), admin: null }, "admin"],
    ]) console.log(picked(answers, now));
    const two = [{ id: "ch1" }, { id: "ch2" }];
    console.log(JSON.stringify(pills({ brainstorm: two, orchestrate: [{ id: "ch3" }] }, "brainstorm")));
    console.log(JSON.stringify(pills({ brainstorm: two }, "orchestrate")));
    console.log(JSON.stringify(pills({ brainstorm: two, orchestrate: [], admin: [{ id: "ch4" }, { id: "ch5" }, { id: "ch6" }] }, "admin")));
    console.log(JSON.stringify(pills({}, "brainstorm").map((p) => [p.count, p.on])));
    console.log(JSON.stringify(pills({ brainstorm: [], orchestrate: [] }, "brainstorm").map((p) => [p.count, p.on])));
    console.log(about("demo", "brainstorm"));
    console.log(about("demo", "orchestrate"));
    console.log(about("demo", "admin"));
    console.log(about("demo", "nonsense"));') || { fail "$out"; return; }
  want='["brainstorm","orchestrate","admin"]
orchestrate
brainstorm
brainstorm
orchestrate
orchestrate
brainstorm
orchestrate
orchestrate
brainstorm
orchestrate
brainstorm
brainstorm
admin
admin
orchestrate
admin
brainstorm
[{"kind":"brainstorm","label":"Brainstorm","count":2,"on":true},{"kind":"orchestrate","label":"Orchestrate","count":1,"on":false},{"kind":"admin","label":"Admin","count":null,"on":false}]
[{"kind":"brainstorm","label":"Brainstorm","count":2,"on":false},{"kind":"orchestrate","label":"Orchestrate","count":null,"on":true},{"kind":"admin","label":"Admin","count":null,"on":false}]
[{"kind":"brainstorm","label":"Brainstorm","count":2,"on":false},{"kind":"orchestrate","label":"Orchestrate","count":0,"on":false},{"kind":"admin","label":"Admin","count":3,"on":true}]
[[null,true],[null,false],[null,false]]
[[0,true],[0,false],[null,false]]
demo · Claude · thinks out loud, makes, changes and starts cards
demo · Claude · says what is stuck and why, makes and changes cards
demo · Claude · every tool, no permission prompts, asks first before anything it cannot undo
demo · Claude · thinks out loud, makes, changes and starts cards'
  [ "$out" = "$want" ] || fail "pills.js did not pick, count and say as wanted (< wanted, > got):
$(diff <(printf '%s\n' "$want") <(printf '%s\n' "$out"))"
  ! grep -Eq '^import |require\(' "$BRAINSTORM_MOD/pills.js" || fail "pills.js imports something, so node cannot run it alone"
  grep -qxF 'import { KINDS, picked, pills, about, elsewhere } from "./pills.js";' "$BRAINSTORM_MOD/main.js" ||
    fail "main.js does not take the pills from pills.js"
}

# The line the header draws on a layout with no block for the chat, as
# pills.js works it out from the names of Herdr's layouts, as layouts()
# gives them: that the chat shows on each of the vibe and hive layouts that
# is one of them, and that this layout has no place for the chat where
# neither is, as on a machine whose install left both out, so that it never
# names a layout the machine does not have. A name that only looks like
# vibe's or hive's is not that layout, and anything that is not a list of
# names has neither in it.
case_brainstorm_pills_say_where_the_chat_shows() {
  local out want bad
  out=$(pills_js '
    for (const names of [
      ["main", "default", "vibe"],
      ["vibe"],
      ["main", "default", "hive"],
      ["hive"],
      ["main", "default", "hive", "vibe"],
      ["vibe", "hive"],
      ["main", "default", "showcase"],
      ["main", "vibes", "vibe.json", "Vibe"],
      ["main", "hives", "hive.json", "Hive"],
      ["hive.json", "vibe"],
      ["hives", "vibe.json"],
      [],
      null,
      undefined,
      "vibe",
      "hive",
      { vibe: true, hive: true },
    ]) console.log(elsewhere(names));') || { fail "$out"; return; }
  want='The chat shows on the vibe layout.
The chat shows on the vibe layout.
The chat shows on the hive layout.
The chat shows on the hive layout.
The chat shows on the vibe and hive layouts.
The chat shows on the vibe and hive layouts.
This layout has no place for the chat.
This layout has no place for the chat.
This layout has no place for the chat.
The chat shows on the vibe layout.
This layout has no place for the chat.
This layout has no place for the chat.
This layout has no place for the chat.
This layout has no place for the chat.
This layout has no place for the chat.
This layout has no place for the chat.
This layout has no place for the chat.'
  [ "$out" = "$want" ] || fail "pills.js did not say where the chat shows as wanted (< wanted, > got):
$(diff <(printf '%s\n' "$want") <(printf '%s\n' "$out"))"
  # No line names a layout its names lack.
  bad=$(pills_js '
    const machines = [["main", "default", "showcase"], ["vibe"], ["hive"], ["hive.json", "vibe"], ["hives", "Vibe"], [], null];
    for (const names of machines) {
      const line = elsewhere(names);
      for (const n of ["vibe", "hive"])
        if (line.includes(n) && !(Array.isArray(names) && names.includes(n))) console.log(`${JSON.stringify(names)}: ${line}`);
    }') || { fail "$bad"; return; }
  [ -z "$bad" ] || fail "pills.js names a layout the machine does not have: $bad"
}

# The mod asks `ocnus brainstorm <space> --json`, `ocnus orchestrate
# <space> --json` and `ocnus admin <space> --json` for the chats of each
# kind, at each look, but only the
# first for the Dashboard, has the agent block show the picked kind's chat
# that shows with agent.focus, and shows and hides the brainstorm-chat
# block. It looks for that block in the layout before it runs anything, and
# runs no command of the machine's but ocnus, from ocnus(). Why there is no
# chat is drawn in the header: a space that is not ocnus's, or the picked
# kind's command's words, through failure. The header draws the space's line
# only while the agent block shows the chat. Until then it says the chat is
# opening, and once 6 seconds have passed without it, why, naming the
# terminal and how to see it: Herdr has put it in no tab, as no pane holds
# it, or its agent block does not show it. Each look redraws the header when
# what it draws has changed, its line, a pill's count, or the name of a chat
# in its row, as it does then with no change of Herdr's, and asks again at
# once when one of the chats' terminals, of any kind, is no longer live.
#
# The header line has three pills, Brainstorm, Orchestrate and Admin, from pills.js,
# in place of its title, each a click that runs choose(): its kind's row
# shows at once, at its chat that showed last, and `<kind> <space> --show
# <chat>` runs in the background. The line beside them says what the picked
# kind may do. The pill picked is the one the answers say, through picked(),
# unless they were asked for before a click.
#
# Under the header line, the picked kind's chats are a row of tabs 36 pixels
# high, the block 80 on vibe: a strip that scrolls across, of a tab for each
# chat, its name cut short and an ×, the one showing marked as the opened
# agent's Conversation tab is, then +. A click on a tab shows its chat at
# once; + and ×, and a click, run the picked kind's --new, --close <chat> and
# --show <chat> through ocnus(), in the background, each once the one
# clicked before it has answered. The chat that shows is the one the
# command's answer says, which is the new one after +, and the tab beside
# it, to its right or else to its left, once it has ended; otherwise the one
# the mod picked, or the first. An answer asked for before + or × is not
# taken, a closed tab is not drawn again, and no chat is asked for until
# ocnus has answered each click, nor is which chat shows taken from an
# answer asked for before a click. `herdr-app check` draws the header with
# each pill picked in turn, over two Brainstorm chats, brainstorm: card
# naming and brainstorm: new, an Orchestrate chat and an Admin chat, then
# the Dashboard's
# header, with its Orchestrate pill picked, then the header line alone on a
# machine with vibe and hive, on one with each alone and on one with
# neither. A layout with no block for the chat gets the header line alone,
# whose line pills.js gives from the names of Herdr's layouts.
#
# While the Dashboard shows, the place has its own chats of every kind,
# under the same three pills: the mod keeps the folder `space ls --json` gives
# under dashboard, takes the shown folder for the Dashboard's when it is
# that one, keeps which chat of each kind shows, and which pill is picked,
# under the Dashboard's key, DASHBOARD, which no space's name can be, runs
# each of `ocnus brainstorm`, `ocnus orchestrate` and `ocnus admin` for it,
# as for a space, and
# runs every command through whose(), which gives --dashboard for it, so
# with --new, --close and --show too. A click on a pill picks it there as in
# a space. The header names it Dashboard, where it names a space, then says
# what its chats are, whichever pill is picked.
#
# Each chat's Herdr tab, of any kind, which Herdr's tab bar shows, and
# Herdr mobile under the space's name, is named as the chat is: sync()
# renames, through ask(), the tab of each chat of the space that shows, the
# one its terminal's herdr.tab label names, whenever its name is not the
# chat's, and not once per tab as the names mod does, so the tab follows
# the chat's name as it changes, and a name given by hand is put back. A
# tab that holds two chats is named after the first.
case_brainstorm_mod_asks_ocnus_and_shows_the_chat() {
  local f=$BRAINSTORM_MOD/main.js code runner rest runs want row look draw pick body spawn sync sample choose
  [ -f "$f" ] || { fail "there is no herdr/mods/brainstorm/main.js"; return; }
  grep -qF 'answers[kind] = answerOf(await this.ocnus([kind, whose(space), "--json"]), `ocnus ${kind}`);' "$f" ||
    fail "main.js does not run <kind> <space> --json"
  grep -qxF '        for (const kind of !error && space ? KINDS : []) {' "$f" ||
    fail "main.js does not run each kind of the space, or of the Dashboard, at each look"
  ! grep -q 'kindsOf' "$f" || fail "main.js still runs some kinds alone for the Dashboard, through kindsOf"
  grep -qF '[kind, whose(space), "--new", "--json"]' "$f" || fail "main.js does not run <kind> <space> --new --json"
  grep -qF '[kind, whose(space), "--close", id, "--json"]' "$f" ||
    fail "main.js does not run <kind> <space> --close <chat> --json"
  [ "$(grep -cF '[kind, whose(space), "--show", id, "--json"]' "$f")" = 2 ] ||
    fail "main.js does not run <kind> <space> --show <chat> --json for a tab and for a pill"
  grep -qxF 'const DASHBOARD = "Dashboard";' "$f" || fail "main.js does not name the Dashboard's key Dashboard"
  grep -qxF 'const whose = (space) => (space === DASHBOARD ? "--dashboard" : space);' "$f" ||
    fail "main.js does not run each kind with --dashboard for the Dashboard's chats"
  grep -qF 'const CHAT = "brainstorm-chat";' "$f" || fail "main.js does not name the brainstorm-chat block"
  grep -qF 'this.ask("agent.focus", { terminal: chat })' "$f" || fail "main.js does not show the chat with agent.focus"
  grep -qF 'this.ask("layout.show", { id: CHAT })' "$f" || fail "main.js does not show the block"
  grep -qF 'this.ask("layout.hide", { id: CHAT })' "$f" || fail "main.js does not hide the block"
  grep -qF '"This space is not an ocnus space."' "$f" || fail "main.js does not say when a space is not ocnus's"
  grep -qF ': failure(r, what)' "$f" || fail "main.js does not draw the command's words through failure"
  grep -qE '^const REREAD_MS = 6000;' "$f" || fail "main.js does not ask again every 6 seconds"
  grep -qF 'const LINKED_AT = "/herdr/mods/brainstorm";' "$f" || fail "main.js does not find the copy it is linked from"
  grep -qF 'The chat shows on the vibe layout.' "$BRAINSTORM_MOD/pills.js" || fail "pills.js does not say where the chat shows"
  grep -qF 'const OPENING = "Opening the chat…";' "$f" || fail "main.js does not say the chat is opening"
  # shellcheck disable=SC2016
  grep -qF 'const NO_TAB = (t) => `Herdr has not put the chat, ${t}, in a tab of this space. To see it: hc attach ${t}`;' "$f" ||
    fail "main.js does not say when Herdr has put the chat in no tab"
  # shellcheck disable=SC2016
  grep -qF 'const NOT_SHOWN = (t) => `Herdr'"'"'s agent block does not show the chat, ${t}. To see it: hc attach ${t}`;' "$f" ||
    fail "main.js does not say when the agent block does not show the chat"
  # Its code, without comments or the sample `herdr-app check` draws.
  code=$(awk '/^const SAMPLE = /{ skip = 1 } !skip && !/^ *\/\//{ print } skip && /^};$/{ skip = 0 }' "$f")
  # Each run says whose chats through whose(), and the Dashboard shows when
  # the shown folder is the one space ls gave under dashboard.
  ! grep -E '"(brainstorm|orchestrate|admin)", space' <<< "$code" || fail "main.js runs a command for a space without whose()"
  grep -qxF '            this.dashboard = typeof got.dashboard?.folder === "string" ? got.dashboard.folder : null;' <<< "$code" ||
    fail "main.js does not keep the Dashboard's folder from space ls --json"
  grep -qxF ' space = folder !== null && folder === this.dashboard ? DASHBOARD : (this.listed ?? []).find((s) => s.folder === folder)?.name ?? null;' \
    <<< "$(grep -A2 -xF '        space = folder !== null && folder === this.dashboard' <<< "$code" | tr -d '\n' | tr -s ' ')" ||
    fail "main.js does not take the Dashboard's folder for the Dashboard's chats, and any other for its space's"
  # The space's line is drawn in one place, while the agent block shows the
  # chat; until then the chat is opening, and once REREAD_MS has passed, a
  # pane holding the chat tells which reason is drawn. Why the picked kind
  # has no chats is drawn while its pill is picked.
  grep -qxF '    if (this.shows()) return [this.about(), false];' <<< "$code" &&
    grep -qxF '    return this.space === DASHBOARD ? `${this.space} · ${ABOUT}` : about(this.space, this.kind);' <<< "$code" &&
    grep -qxF '    return chat !== null && herdrSees(chat) && focused()?.agent === chat;' <<< "$code" ||
    fail "main.js draws the space's line while the agent block does not show the chat"
  grep -qxF '    if (this.errors[this.kind]) return [this.errors[this.kind], true];' <<< "$code" ||
    fail "main.js does not draw why the picked kind has no chats"
  grep -qxF '    if (this.waiting === null || Date.now() - this.waiting < REREAD_MS) return [OPENING, false];' <<< "$code" ||
    fail "main.js does not say the chat is opening until 6 seconds have passed without it"
  grep -qxF '    if (!panes().some((p) => p.terminal === this.chat)) return [NO_TAB(this.chat), true];' <<< "$code" &&
    grep -qxF '    return [NOT_SHOWN(this.chat), true];' <<< "$code" ||
    fail "main.js does not tell a chat in no tab from one the agent block does not show"
  # Each look redraws the header when what it draws has changed: its line, a
  # pill, or a chat in its row, as when a chat takes its topic's name.
  look=$(awk '/^  look\(cx\) \{/{ on = 1 } on { print } on && /^  }/{ exit }' <<< "$code")
  draw=$(awk '/^  render\(\) \{/{ on = 1 } on { print } on && /^  }/{ exit }' <<< "$code")
  grep -qxF '    this.redraw(cx);' <<< "$look" &&
    grep -qxF '    if (JSON.stringify(this.drawing()) !== this.drawn) cx.notify();' <<< "$code" &&
    grep -qxF '    return [...this.line(), this.pills(), this.here() ? this.chats.map((c) => [c.id, c.name]) : []];' <<< "$code" &&
    grep -qxF '    const drawing = this.drawing();' <<< "$draw" &&
    grep -qxF '    this.drawn = JSON.stringify(drawing);' <<< "$draw" ||
    fail "main.js does not redraw the header at a look when its line, a pill, or a chat's name, has changed"
  runner=$(awk '/^  async ocnus\(args\) \{/{ on = 1 } on { print } on && /^  }/{ exit }' <<< "$code")
  [ -n "$runner" ] || { fail "main.js has no ocnus(args)"; return; }
  rest=$(awk '/^  async ocnus\(args\) \{/{ on = 1 } !on { print } on && /^  }/{ on = 0 }' <<< "$code")
  case $rest in *'exec('*) fail "main.js runs a command outside ocnus(): $(printf '%s\n' "$rest" | grep -F 'exec(')" ;; esac
  runs=$(grep -o 'exec([^,]*' <<< "$runner" | grep -vx 'exec(this\.cmd' | grep -vx 'exec("readlink"')
  [ -z "$runs" ] || fail "ocnus() runs something other than ocnus: $runs"
  # Herdr's commands are run through ask() alone, and the block is looked
  # for before anything is run.
  runs=$(grep -n 'run(' <<< "$code" | grep -v 'run(command, args)' || true)
  [ -z "$runs" ] || fail "main.js runs a Herdr command outside ask(): $runs"
  # In each of look() and sync(), nothing is run before the block is found.
  awk '
    /^  (look\(cx\)|sync\(\)) \{/ { on = 1; found = 0; n++; next }
    on && /find\(layout\(\), CHAT\)/ { found = 1 }
    on && /this\.(ask|ocnus|sync)\(|cx\.spawn\(/ { if (!found) bad = 1 }
    on && /^  }/ { on = 0; if (!found) bad = 1 }
    END { exit (bad || n != 2) }' <<< "$code" || fail "look() and sync() do not look for the block before they run anything"
  # sync() names each chat's Herdr tab, of any kind, as the chat is,
  # whenever they differ, and a tab that holds two chats after the first, so
  # that the two never rename it in turn.
  sync=$(awk '/^  sync\(\) \{/{ on = 1 } on { print } on && /^  }/{ exit }' <<< "$code")
  grep -qxF '    for (const c of here ? this.all() : []) {' <<< "$sync" &&
    grep -qxF '    return KINDS.flatMap((k) => this.lists[k]);' <<< "$code" &&
    grep -qxF '      const tab = tabOf(c.terminal);' <<< "$sync" &&
    grep -qxF '      if (!tab || named.has(tab.id)) continue;' <<< "$sync" &&
    grep -qxF '      named.add(tab.id);' <<< "$sync" &&
    grep -qxF '      if (tab.name !== c.name) this.ask("tab.rename", { id: tab.id, name: c.name });' <<< "$sync" ||
    fail "sync() in main.js does not rename each chat's Herdr tab to the chat's name whenever they differ"
  grep -qxF '  const id = terminals().find((t) => t.address === terminal)?.labels?.["herdr.tab"];' <<< "$code" ||
    fail "main.js does not find a chat's Herdr tab by its terminal's herdr.tab label"
  jq -e '.place == "none" and .title == "Brainstorm"' "$BRAINSTORM_MOD/mod.json" >/dev/null 2>&1 ||
    fail "herdr/mods/brainstorm/mod.json is not titled Brainstorm and placed by the layouts alone"
  # A look asks again at once when one of the chats' terminals is gone.
  grep -qxF '    const gone = this.all().some((c) => this.seen.has(c.terminal) && !herdrSees(c.terminal));' <<< "$look" ||
    fail "main.js does not ask again when one of the chats' terminals is gone"
  # The pills: one for each kind, from pills.js, each with its count once
  # its kind's chats are known, and a click that runs choose(), in place of
  # the title, in a space and on the Dashboard alike; the pill picked, the
  # space's or the Dashboard's, taken from the answers only when they were
  # asked for after the last click; and a click on one shows its kind's row
  # at once, then runs --show with the chat of that kind that showed last.
  for want in '    return pills(this.here() ? this.lists : {}, this.kind);' \
      '      .cursor_pointer().on_click((_e, cx) => this.choose(p.kind, cx))' \
      '      .when(p.count !== null, (el) => el.child(div().font_medium().opacity(0.6).child(String(p.count))));' \
      '        .child(this.pillRow(t, shown))' \
      '      const pill = !space ? KINDS[0] : n > this.clicked' \
      '        ? picked(Object.fromEntries(KINDS.map((k) => [k, answers[k]?.got])), now)' \
      '        : now ?? KINDS[0];' '      if (space) this.pill.set(space, pill);'; do
    grep -qxF -- "$want" <<< "$code" || fail "main.js does not have the line '$want'"
  done
  for want in pills choose header; do
    body=$(awk -v m="$want" '$0 ~ "^  " m "\\(" { on = 1 } on { print } on && /^  }/{ exit }' <<< "$code")
    [ -n "$body" ] || { fail "main.js has no $want()"; continue; }
    case $body in *DASHBOARD* | *'"Brainstorm"'*) fail "$want() in main.js draws or picks no pill on the Dashboard: $body" ;; esac
  done
  choose=$(awk '/^  choose\(kind, cx\) \{/{ on = 1 } on { print } on && /^  }/{ exit }' <<< "$code" | tr -d ' \n')
  grep -qF 'constn=this.click(false);this.pill.set(space,kind);this.kind=kind;this.settle();this.sync();cx.notify();constid=this.picked.get(at(kind,space));' <<< "$choose" &&
    grep -qF 'awaitthis.act([kind,whose(space),"--show",id,"--json"]' <<< "$choose" ||
    fail "a click on a pill in main.js does not show its kind's row at once, then run --show with its chat"
  # The row of tabs: a strip that scrolls across, of a tab for each chat, each
  # with its name cut short and an × that is not a click on its tab, the one
  # showing marked as opened.js marks its tab, then + after the strip.
  grep -qxF 'const TABS_PX = 36;' "$f" || fail "main.js does not draw its row of tabs 36 pixels high"
  row=$(awk '/^  tabs\(t, chats, on, adds\) \{/{ on = 1 } on { print } on && /^  }/{ exit }' <<< "$code")
  for want in '.border_b(2).border_color(c.id === on ? t.foreground : CLEAR)' \
      '.cursor_pointer().on_click((_e, cx) => this.pick(c.id, cx))' '.child(div().max_w(NAME_PX).truncate().child(c.name))' \
      'cx.stop_propagation();' 'this.close(c.id, cx);' '.child("×"));' \
      '.child(h_flex().id("brainstorm-tabs").flex_1().min_w(0).h_full().gap(18).items_center()' \
      '.overflow_x_scroll().children(chats.map(tab)))' '.on_click((_e, cx) => this.add(cx)).child("+")));'; do
    grep -qF -- "$want" <<< "$row" || fail "the row of tabs in main.js does not have '$want'"
  done
  awk '/overflow_x_scroll\(\)/{ strip = NR } /child\("\+"\)/{ plus = NR } END { exit !(strip && plus > strip) }' <<< "$row" ||
    fail "main.js does not draw + after the strip of tabs"
  # Which chat shows: the one the answer says, unless the answer was asked
  # for before a click; once it has ended, the tab beside it, to its right or
  # else to its left; or else the first. A click on a tab shows its chat at
  # once. No chat is asked for until ocnus has answered each click, which
  # runs once the one before it has answered.
  for want in '    const was = list.some((c) => c.id === showing) ? showing : this.picked.get(key);' \
      '        if (got?.chats) this.take(kind, space, got.chats, n > this.clicked ? got.showing : null);' \
      '      this.take(kind, space, got.chats ?? before, n === this.clicked ? got.showing : null);' \
      '      id = (before.slice(i + 1).find(listed) ?? before.slice(0, i).reverse().find(listed))?.id ?? null;' \
      '    id ??= list[0]?.id ?? null;' '    const list = chats.filter((c) => !this.closed.has(c.id));' \
      '      if (n < this.acted) return;' '    if (n >= this.acted && space === this.space) {' \
      '    if (this.busy || this.acting > 0 || this.told < this.clicked || window()?.visible === false) return;' \
      '    this.told = Math.max(this.told, n);' '      await before;'; do
    grep -qxF -- "$want" <<< "$code" || fail "main.js does not have the line '$want'"
  done
  pick=$(awk '/^  pick\(id, cx\) \{/{ on = 1 } on { print } on && /^  }/{ exit }' <<< "$code" | tr -d ' \n')
  grep -qF 'this.picked.set(at(kind,space),id);this.take(kind,space,this.chats);this.settle();this.sync();cx.notify();' <<< "$pick" ||
    fail "a click on a tab in main.js does not show its chat at once"
  # +, × and a click run ocnus in the background, for the picked kind, and +
  # is not run again while it runs.
  for want in add close pick; do
    body=$(awk -v m="$want" '$0 ~ "^  " m "\\((id, )?cx\\) \\{" { on = 1 } on { print } on && /^  }/{ exit }' <<< "$code")
    grep -qxF '    const kind = this.kind;' <<< "$body" || fail "$want() in main.js does not act on the picked kind"
    spawn=$(grep -A1 -F 'cx.spawn(async (cx) => {' <<< "$body")
    grep -qF 'await this.act([kind, whose(space),' <<< "$spawn" ||
      fail "$want() in main.js does not run ocnus in the background"
  done
  grep -qxF '    if (!this.here() || this.adding) return;' <<< "$code" || fail "main.js runs + again while it runs"
  # A click on a pill, a tab, + or × acts only while the chats on hand are
  # the shown space's: one made while another space's chats are being read
  # acts on nothing, never on the space shown before.
  grep -qxF '    return this.space !== null && this.folder === selected();' <<< "$code" ||
    fail "main.js does not tell when the chats on hand are the shown space's"
  for want in choose pick add close; do
    body=$(awk -v m="$want" '$0 ~ "^  " m "\\(((id|kind), )?cx\\) \\{" { on = 1 } on { print } on && /^  }/{ exit }' <<< "$code")
    [ "$(grep -m1 -E '^    if \(' <<< "$body")" = "$(grep -m1 -E '^    if \(!this\.here\(\)' <<< "$body")" ] &&
      grep -qE '^    if \(!this\.here\(\)' <<< "$body" ||
      fail "$want() in main.js acts on a click while another space's chats are being read: $(grep -m1 -E '^    if \(' <<< "$body")"
  done
  # `herdr-app check` draws the header with each pill picked in turn, over
  # two Brainstorm chats, one with a topic and one with none, an
  # Orchestrate chat and an Admin chat; then the header line alone, as with no block for the
  # chat, where the line is the one pills.js gives for the names of Herdr's
  # layouts, as layouts() gives them, on a machine with both vibe and hive,
  # on one with vibe alone, on one with hive alone and on one with neither.
  sample=$(awk '/^const SAMPLE = /{ on = 1 } on { print } on && /^};$/{ exit }' "$f")
  [ "$(grep -cE '\{ id: "ch[0-9]+", terminal: "t[0-9]+", name: "(brainstorm|orchestrate|admin): [^"]+" \}' <<< "$sample")" = 4 ] &&
    grep -qF 'name: "brainstorm: card naming" }' <<< "$sample" && grep -qF 'name: "brainstorm: new" }' <<< "$sample" &&
    grep -qF 'name: "orchestrate: what is stuck" }' <<< "$sample" && grep -qF 'name: "admin: new" }' <<< "$sample" ||
    fail "the sample herdr-app check draws does not hold two Brainstorm chats, an Orchestrate chat and an Admin chat"
  grep -qxF '    if (checking()) return this.checked(t);' <<< "$draw" &&
    grep -qxF '      .children(KINDS.map((kind) => face(about(SAMPLE.space, kind), kind)))' <<< "$code" ||
    fail "main.js does not draw the header with each pill picked in turn under herdr-app check"
  # shellcheck disable=SC2016
  grep -qxF '      .child(face(`${DASHBOARD} · ${ABOUT}`, "orchestrate"))' <<< "$code" ||
    fail "main.js does not draw the Dashboard's header, with its pills, under herdr-app check"
  grep -qxF '  layouts: [["main", "default", "hive", "vibe"], ["main", "default", "vibe"], ["main", "default", "hive"], ["main", "default", "showcase"]],' <<< "$sample" &&
    grep -qxF '      .children(SAMPLE.layouts.map((names) => this.header(t, elsewhere(names), false, pills({}, KINDS[0]))));' <<< "$code" ||
    fail "main.js does not draw the header alone, on machines with vibe and hive, with each alone and with neither, under herdr-app check"
  grep -qxF '    if (!find(layout(), CHAT)) return block;' <<< "$code" ||
    fail "main.js does not draw its header alone on a layout with no block for the chat"
  grep -qxF '    if (!find(layout(), CHAT)) return [elsewhere(layouts()), false];' <<< "$code" ||
    fail "main.js does not say where the chat shows, from the names of Herdr's layouts, on a layout with no block for it"
}
