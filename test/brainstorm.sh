# Tests for the Brainstorm chat: `ocnus brainstorm`, which finds a space's
# chat in herdr-core or starts it there (cli/lib/brainstorm.sh), what the
# chat is told (prompts/brainstorm.md), and the brainstorm mod that shows it
# on the vibe layout (herdr/mods/brainstorm). stub_core stands in for hc, and
# no case starts a real claude. Sourced by test/run.sh.

# The space demo, with two repos on this machine and one that is not, and
# the Linear team ABC, on a machine set up by install, with the harness and
# herdr-core stood in for and the Herdr app closed. Every call to them so far
# is forgotten.
chat_demo() {
  mkdir -p "$HOME/Dev/api/.git" "$HOME/Dev/web/.git"
  "$E" install >/dev/null || fail "install exited non-zero"
  "$E" space new demo "$HOME/Dev/api" "$HOME/Dev/web" >/dev/null 2>&1 || fail "space new exited non-zero"
  printf '%s\n' '~/Dev/gone' >> "$P/demo/repos"
  "$E" space team demo ABC >/dev/null || fail "space team exited non-zero"
  stub claude
  stub_core
  herdr_as closed
  rm -f "$TMP/hc-calls.log" "$TMP/herdr-calls.log" "$TMP/hc-env.log" "$TMP/herdr-env.log"
}

# How many terminals herdr-core was asked to start.
hc_runs() { hc_calls | grep -c '^run ' || true; }

# The terminals herdr-core lists, one argument each, as
# <address>:<space>:<state>: a terminal labelled as the Brainstorm chat of
# that space, live or not. With none, it lists no terminals.
chats() {
  local spec t space state terms='[]'
  for spec in "$@"; do
    IFS=: read -r t space state <<< "$spec"
    terms=$(jq -c --arg t "$t" --arg space "$space" --arg state "$state" \
      '. + [{address: $t, agent: "claude-code", state: $state, labels: {"ocnus.brainstorm": $space}}]' <<< "$terms")
  done
  jq -n --argjson terms "$terms" '{terminals: $terms}' > "$TMP/hc-ls.json"
}

# `brainstorm <space> --json`, which must exit zero, and print one line.
chat_json() {
  local out
  out=$("$E" brainstorm "$1" --json 2>"$TMP/err") || fail "brainstorm $1 --json exited non-zero: $(cat "$TMP/err")"
  printf '%s' "$out"
}

# The --name the last hc run gave, and its option $1's value.
run_opt() { jq -r --arg o "$1" '.[:index("--")] as $a | ($a | index($o)) as $i | if $i == null then "" else $a[$i + 1] end' "$TMP/hc-run.json"; }

# The prompt the chat's claude was given, from the last hc run.
chat_prompt() {
  jq -r '.[(index("--") + 1):][] | select(startswith("--append-system-prompt=")) | ltrimstr("--append-system-prompt=")' \
    "$TMP/hc-run.json"
}

# The statusLine command of the --settings= the last hc run gave claude.
settings_of_run() {
  jq -r '.[(index("--") + 1):][] | select(startswith("--settings=")) | ltrimstr("--settings=")' "$TMP/hc-run.json"
}

# What the chat's statusLine runs: the case's copy of ocnus, told where its
# folder is, with `usage record` and nothing after it.
CHAT_LINE() { printf "OCNUS_HOME='%s' '%s' usage record" "$HOME/.config/ocnus" "$REPO/cli/ocnus"; }

# --- starting the chat ------------------------------------------------------

# A space with no chat running gets one: herdr-core is asked for the chat
# first, then runs one terminal, in the space's folder, with the chat's name
# and label and the labels of its tab, in a new Herdr space here, as no
# agent is in one, in the background, as no terminal's child, and with no
# --keep, so the terminal ends with the chat. It has neither ocnus.space nor
# ocnus.card. It runs the harness in the human's login shell, which exec
# hands it over to. The command says which terminal it is, as one line of
# JSON with --json, or as a line to read.
brainstorm_starts_a_chat_in_a_space_with_none() {
  chat_demo
  local out want got
  out=$(SHELL=/bin/zsh "$E" brainstorm demo --json 2>"$TMP/err") || fail "brainstorm exited non-zero: $(cat "$TMP/err")"
  [ "$out" = '{"space":"demo","terminal":"t9","started":true}' ] || fail "did not say it started the chat in t9: $out"
  [ "$(hc_runs)" = 1 ] || fail "expected one hc run, got $(hc_runs): $(hc_calls)"
  [ "$(hc_calls | grep -v '^server ' | head -n 1)" = 'ls --json --label ocnus.brainstorm=demo' ] ||
    fail "did not look for the space's chat before it started one: $(hc_calls)"
  want=$(jq -cn --arg dir "$P/demo" \
    '["--bg", "--json", "--no-parent", "--name", "brainstorm-demo", "--cwd", $dir, "--label", "ocnus.brainstorm=demo",
      "--label", "herdr.space=<new id>", "--label", "herdr.tab=<new id>", "--label", "ocnus.tab=Brainstorm"]')
  # The ids are new at each start.
  got=$(hc_run_opts | jq -c 'map(sub("^herdr\\.space=sp[0-9a-f]{32}$"; "herdr.space=<new id>")
    | sub("^herdr\\.tab=tb[0-9a-f]{32}$"; "herdr.tab=<new id>"))')
  [ "$got" = "$want" ] || fail "hc run's options are not the chat's: $(hc_run_opts)"
  case $(hc_run_opts) in *--keep*) fail "the chat's terminal comes back after a restart: $(hc_run_opts)" ;; esac
  # shellcheck disable=SC2016
  jq -e '.[:4] == ["/bin/zsh", "-lic", "exec \"$@\"", "/bin/zsh"] and index("claude") != null' \
    <<< "$(hc_run_argv)" >/dev/null || fail "does not run the harness in the login shell, by exec: $(hc_run_argv)"
  [ -z "$(cat "$TMP/claude-calls.log" 2>/dev/null)" ] || fail "ran claude itself, not in herdr-core"
  out=$("$E" brainstorm demo 2>&1) || fail "brainstorm exited non-zero: $out"
  case $out in *"Started the Brainstorm chat of 'demo' in the space's Brainstorm tab"*'terminal t9'*'hc attach t9'*) ;;
    *) fail "did not say it started the chat, where, and how to see it: $out" ;; esac
}

# The chat runs in a tab of the space, named Brainstorm, so that the Herdr
# app shows it, and its agent block can: its terminal has Herdr's own
# labels, herdr.space and herdr.tab, which make the app show a terminal it
# did not start as a tab of that space, and ocnus.tab, which has the names
# mod name the tab. The tab is new at each start. While the app is open, the
# space is the open one on this computer whose folder is the space's, and
# not another machine's of the same folder. Otherwise it is the one the
# space's agents are in, as for an agent started with the app closed, or a
# new one when they are in none.
brainstorm_starts_the_chat_in_a_tab_of_the_space() {
  chat_demo
  local out tab
  out=$(chat_json demo)
  [ "$out" = '{"space":"demo","terminal":"t9","started":true}' ] || fail "did not start the chat: $out"
  [ "$(hc_run_label ocnus.tab)" = Brainstorm ] || fail "the chat's tab is not named Brainstorm: $(hc_run_opts)"
  hc_run_label herdr.space | grep -Eqx 'sp[0-9a-f]{32}' ||
    fail "the chat is not in a new Herdr space, with no agent in one: $(hc_run_opts)"
  tab=$(hc_run_label herdr.tab)
  printf '%s\n' "$tab" | grep -Eqx 'tb[0-9a-f]{32}' || fail "the chat is not in a tab of its own: $(hc_run_opts)"
  case $(hc_run_opts) in *--keep*) fail "the chat's terminal comes back after a restart: $(hc_run_opts)" ;; esac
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
  [ "$(hc_run_label ocnus.tab)" = Brainstorm ] || fail "the chat's tab is not named Brainstorm: $(hc_run_opts)"
  # The app is open, with no space in demo's folder.
  jq '.spaces |= map(select(.id != "sp-demo" and .id != "vps/sp-far"))' "$TMP/herdr-ls.json" > "$TMP/herdr-ls.next"
  mv "$TMP/herdr-ls.next" "$TMP/herdr-ls.json"
  chat_json demo >/dev/null
  [ "$(hc_run_label herdr.space)" = sp0123456789abcdef0123456789abcdef ] ||
    fail "with no space of demo's folder open, the chat is not where the space's agents are: $(hc_run_opts)"
  [ "$(hc_runs)" = 4 ] || fail "expected four hc runs, got $(hc_runs): $(hc_calls)"
}

# Once the chat has ended, such as when the human exits it, herdr-core
# lists no live terminal with its label, and a new one is started. A chat
# hc lists as ended, as with --all, is not the chat either.
brainstorm_starts_one_again_after_the_chat_ended() {
  chat_demo
  local out
  out=$(chat_json demo)
  [ "$(jq -r .started <<< "$out")" = true ] || fail "did not start the first chat: $out"
  chats t9:demo:live
  out=$(chat_json demo)
  [ "$out" = '{"space":"demo","terminal":"t9","started":false}' ] || fail "did not find the chat running: $out"
  [ "$(hc_runs)" = 1 ] || fail "started a chat with one running: $(hc_calls)"
  chats t9:demo:exited
  out=$(chat_json demo)
  [ "$out" = '{"space":"demo","terminal":"t9","started":true}' ] || fail "did not start a chat in place of the ended one: $out"
  [ "$(hc_runs)" = 2 ] || fail "expected a second hc run, got $(hc_runs): $(hc_calls)"
  rm "$TMP/hc-ls.json"
  out=$(chat_json demo)
  [ "$(jq -r .started <<< "$out")" = true ] || fail "did not start a chat once herdr-core listed none: $out"
  [ "$(hc_runs)" = 3 ] || fail "expected a third hc run, got $(hc_runs): $(hc_calls)"
}

# --- one chat for each space ------------------------------------------------

# A chat that runs is found, and nothing is started.
brainstorm_finds_the_chat_that_is_running() {
  chat_demo
  chats t4:demo:live
  local out
  out=$(chat_json demo)
  [ "$out" = '{"space":"demo","terminal":"t4","started":false}' ] || fail "did not give the chat that runs: $out"
  [ "$(chat_json demo)" = "$out" ] || fail "a second call gave another answer"
  [ "$(hc_runs)" = 0 ] || fail "started a chat with one running: $(hc_calls)"
  out=$("$E" brainstorm demo 2>&1) || fail "brainstorm exited non-zero: $out"
  case $out in *"Brainstorm chat of 'demo' is running in the space's Brainstorm tab"*'terminal t4'*'hc attach t4'*) ;;
    *) fail "did not say the chat runs, where, and how to see it: $out" ;; esac
  [ "$(hc_runs)" = 0 ] || fail "started a chat with one running: $(hc_calls)"
}

# What `hc get` says of the chat t4: its labels, as a JSON object, and
# whether its keep is on.
chat_get() {
  printf '{"address":"t4","pid":4300,"state":"live","keep":%s,"labels":%s}\n' "$2" "$1" > "$TMP/hc-get-t4.json"
}
# The labels of a chat in its Brainstorm tab, in demo's Herdr space.
CHAT_IN_TAB='{"ocnus.brainstorm":"demo","ocnus.tab":"Brainstorm","herdr.space":"sp-demo","herdr.tab":"tb-Brainstorm"}'

# A chat that runs in no tab, as one an ocnus from before the chat had a tab
# started, is moved into one, which keeps its conversation: herdr-core gives
# it the labels of a new Brainstorm tab, in the open space of demo's folder,
# and nothing is started. A chat in a tab already keeps its labels. When hc
# cannot say what the chat's labels are, or will not set them, the chat is
# left as it is, and is still given as the chat.
brainstorm_moves_a_chat_in_no_tab_into_one() {
  chat_demo
  chats t4:demo:live
  chat_get '{"ocnus.brainstorm":"demo"}' false
  herdr_tabs ABC-122:t1
  herdr_as running
  local out
  out=$(chat_json demo)
  [ "$out" = '{"space":"demo","terminal":"t4","started":false}' ] || fail "did not give the chat that runs: $out"
  [ "$(hc_calls | grep -c '^label ')" = 1 ] || fail "expected one hc label, got: $(hc_calls)"
  hc_calls | grep -Eqx 'label t4 herdr\.space=sp-demo herdr\.tab=tb[0-9a-f]{32} ocnus\.tab=Brainstorm' ||
    fail "did not move the chat into a Brainstorm tab of demo's open space: $(hc_calls)"
  ! hc_calls | grep -q '^keep ' || fail "changed the keep of a chat that had it off: $(hc_calls)"
  [ "$(hc_runs)" = 0 ] || fail "started a chat with one running: $(hc_calls)"
  # In a tab already.
  chat_get "$CHAT_IN_TAB" false
  rm -f "$TMP/hc-calls.log"
  out=$(chat_json demo)
  [ "$out" = '{"space":"demo","terminal":"t4","started":false}' ] || fail "did not give the chat in its tab: $out"
  ! hc_calls | grep -Eq '^(label|keep|run) ' || fail "changed a chat in its tab: $(hc_calls)"
  # hc cannot say what the chat is.
  rm -f "$TMP/hc-get-t4.json" "$TMP/hc-calls.log"
  out=$(chat_json demo)
  [ "$out" = '{"space":"demo","terminal":"t4","started":false}' ] || fail "did not give the chat hc cannot say: $out"
  ! hc_calls | grep -Eq '^(label|keep|run) ' || fail "changed a chat hc cannot say: $(hc_calls)"
  # hc will not label it, nor turn its keep off.
  chat_get '{"ocnus.brainstorm":"demo"}' true
  mv "$TMP/bin/hc" "$TMP/hc-core"
  { printf '#!/usr/bin/env bash\nT=%q\n' "$TMP"; cat <<'EOF'; } > "$TMP/bin/hc"
if [ "$1" = label ] || [ "$1" = keep ]; then
  printf '%s\n' "$*" >> "$T/hc-calls.log"
  echo '{"error":{"kind":"not_found","message":"no such terminal"}}' >&2
  exit 3
fi
exec "$T/hc-core" "$@"
EOF
  chmod +x "$TMP/bin/hc"
  rm -f "$TMP/hc-calls.log"
  out=$("$E" brainstorm demo --json 2>"$TMP/err") || fail "brainstorm exited non-zero when hc would not label the chat"
  [ "$out" = '{"space":"demo","terminal":"t4","started":false}' ] || fail "did not give the chat hc would not label: $out"
  [ ! -s "$TMP/err" ] || fail "said something on stderr: $(cat "$TMP/err")"
  ! hc_calls | grep -q '^keep ' || fail "went on to its keep once hc would not label the chat: $(hc_calls)"
  [ "$(hc_runs)" = 0 ] || fail "started a chat with one running: $(hc_calls)"
}

# Herdr turns core keep on for a terminal it takes into a tab, which would
# bring a bare shell back under the chat's label after a restart. Each time
# the chat is found with keep on, it is turned off again, and with it off it
# is left alone. A chat moved into a tab has its keep turned off too. One
# whose keep hc will not turn off is still given as the chat.
brainstorm_turns_off_the_keep_herdr_turns_on() {
  chat_demo
  chats t4:demo:live
  chat_get "$CHAT_IN_TAB" true
  local out
  out=$(chat_json demo)
  [ "$out" = '{"space":"demo","terminal":"t4","started":false}' ] || fail "did not give the chat that runs: $out"
  [ "$(hc_calls | grep -c '^keep ')" = 1 ] && hc_calls | grep -qx 'keep t4 --off' ||
    fail "did not turn the chat's keep off: $(hc_calls)"
  ! hc_calls | grep -q '^label ' || fail "labelled a chat in its tab: $(hc_calls)"
  chat_get "$CHAT_IN_TAB" false
  rm -f "$TMP/hc-calls.log"
  chat_json demo >/dev/null
  ! hc_calls | grep -q '^keep ' || fail "changed the keep of a chat that had it off: $(hc_calls)"
  # In no tab, with keep on.
  chat_get '{"ocnus.brainstorm":"demo"}' true
  rm -f "$TMP/hc-calls.log"
  chat_json demo >/dev/null
  hc_calls | grep -Eq '^label t4 herdr\.space=sp[0-9a-f]{32} ' || fail "did not move the chat into a tab: $(hc_calls)"
  hc_calls | grep -qx 'keep t4 --off' || fail "did not turn the keep off of a chat it moved: $(hc_calls)"
  # hc will not turn it off.
  chat_get "$CHAT_IN_TAB" true
  mv "$TMP/bin/hc" "$TMP/hc-core"
  { printf '#!/usr/bin/env bash\nT=%q\n' "$TMP"; cat <<'EOF'; } > "$TMP/bin/hc"
if [ "$1" = keep ]; then echo '{"error":{"kind":"busy","message":"try again"}}' >&2; exit 1; fi
exec "$T/hc-core" "$@"
EOF
  chmod +x "$TMP/bin/hc"
  out=$("$E" brainstorm demo --json 2>"$TMP/err") || fail "brainstorm exited non-zero when hc would not turn the keep off"
  [ "$out" = '{"space":"demo","terminal":"t4","started":false}' ] || fail "did not give the chat: $out"
  [ ! -s "$TMP/err" ] || fail "said something on stderr: $(cat "$TMP/err")"
  [ "$(hc_runs)" = 0 ] || fail "started a chat with one running: $(hc_calls)"
}

# Another space's chat is not this one's: each space's has its own name and
# label. A long name is cut to the 32 characters hc takes, and two spaces
# whose names start alike still get names of their own.
brainstorm_keeps_each_spaces_chat_apart() {
  chat_demo
  "$E" space new other >/dev/null || fail "space new other exited non-zero"
  chats t5:other:live
  local out a b
  out=$(chat_json demo)
  [ "$out" = '{"space":"demo","terminal":"t9","started":true}' ] || fail "took another space's chat for demo's: $out"
  [ "$(run_opt --name)" = brainstorm-demo ] || fail "the chat is not named for demo: $(hc_run_opts)"
  [ "$(hc_run_label ocnus.brainstorm)" = demo ] || fail "the chat is not labelled as demo's: $(hc_run_opts)"
  out=$(chat_json other)
  [ "$out" = '{"space":"other","terminal":"t5","started":false}' ] || fail "did not find other's chat: $out"
  [ "$(hc_runs)" = 1 ] || fail "started a chat for other, which has one: $(hc_calls)"
  "$E" space new a-space-with-a-very-long-name-one >/dev/null || fail "space new exited non-zero"
  "$E" space new a-space-with-a-very-long-name-two >/dev/null || fail "space new exited non-zero"
  chat_json a-space-with-a-very-long-name-one >/dev/null
  a=$(run_opt --name)
  chat_json a-space-with-a-very-long-name-two >/dev/null
  b=$(run_opt --name)
  for out in "$a" "$b"; do
    printf '%s' "$out" | grep -Eqx '[a-z0-9_-]{1,32}' || fail "'$out' is not a name hc takes"
    case $out in brainstorm-a-space-*) ;; *) fail "'$out' does not start with the space's name" ;; esac
  done
  [ "$a" != "$b" ] || fail "two spaces got the same name: $a"
}

# hc lets one live terminal hold a name. When it refuses the chat's, a run
# started the chat since this one looked for it, and that chat is given: no
# second chat is started. As any chat that is found, it is moved into a tab
# when it is in none, as one an ocnus from before the chat had a tab started.
brainstorm_never_starts_a_second_chat() {
  chat_demo
  # The stand-in hc, put behind one that has the other run's chat listed
  # by the time this run is refused.
  mv "$TMP/bin/hc" "$TMP/hc-core"
  { printf '#!/usr/bin/env bash\nT=%q\n' "$TMP"; cat <<'EOF'; } > "$TMP/bin/hc"
if [ "$1" = run ] && [ -f "$T/hc-ls.after-run.json" ]; then mv "$T/hc-ls.after-run.json" "$T/hc-ls.json"; fi
exec "$T/hc-core" "$@"
EOF
  chmod +x "$TMP/bin/hc"
  touch "$TMP/hc-live-brainstorm-demo"
  chats t7:demo:live
  mv "$TMP/hc-ls.json" "$TMP/hc-ls.after-run.json"
  printf '%s\n' '{"address":"t7","pid":4300,"state":"live","keep":false,"labels":{"ocnus.brainstorm":"demo"}}' \
    > "$TMP/hc-get-t7.json"
  local out
  out=$(chat_json demo)
  [ "$out" = '{"space":"demo","terminal":"t7","started":false}' ] || fail "did not give the chat that holds the name: $out"
  [ ! -e "$TMP/hc-run.json" ] || fail "herdr-core started a terminal: $(cat "$TMP/hc-run.json")"
  [ "$(hc_calls | grep -c '^ls --json --label ocnus.brainstorm=demo$')" = 2 ] ||
    fail "did not look for the chat again once refused: $(hc_calls)"
  hc_calls | grep -Eqx 'label t7 herdr\.space=sp[0-9a-f]{32} herdr\.tab=tb[0-9a-f]{32} ocnus\.tab=Brainstorm' ||
    fail "did not move the chat it was refused for into a tab: $(hc_calls)"
}

# --- what the chat is told --------------------------------------------------

# claude is told what the chat is, with the space's name, each repo's path,
# naming the one that is not on this machine, and each team's key, may read
# each repo that is on this machine, has none of its tools that change files,
# and runs on the account billing names, with env's words before it. It
# starts in the space's folder.
brainstorm_tells_the_chat_its_space() {
  chat_demo
  "$E" space team demo ABC XYZ >/dev/null || fail "space team exited non-zero"
  SHELL=/bin/zsh "$E" brainstorm demo --json >/dev/null 2>"$TMP/err" || fail "brainstorm exited non-zero: $(cat "$TMP/err")"
  local prompt want
  prompt=$(chat_prompt)
  [ -n "$prompt" ] || { fail "claude was given no --append-system-prompt=: $(hc_run_argv)"; return; }
  for want in "Brainstorm chat of the ocnus space \`demo\`" "- api: $HOME/Dev/api" "- web: $HOME/Dev/web" \
      "- gone: $HOME/Dev/gone (not on this machine)" "The space's Linear teams: ABC, XYZ." \
      "ocnus linear new demo 'Export orders as CSV'" "ocnus space team demo"; do
    case $prompt in *"$want"*) ;; *) fail "the prompt does not have '$want': $prompt" ;; esac
  done
  case $prompt in *'{space}'* | *'{repos}'* | *'{teams}'*) fail "the prompt has a mark not filled in: $prompt" ;; esac
  [ "$(run_opt --cwd)" = "$P/demo" ] || fail "the chat is not in the space's folder: $(hc_run_opts)"
  want=$(jq -cn --arg prompt "--append-system-prompt=$prompt" --arg api "--add-dir=$HOME/Dev/api" \
    --arg web "--add-dir=$HOME/Dev/web" --arg set "--settings={\"statusLine\":{\"type\":\"command\",\"command\":\"$(CHAT_LINE | sed 's/"/\\"/g')\"}}" '
    ["/bin/zsh", "-lic", "exec \"$@\"", "/bin/zsh", "env", "-u", "ANTHROPIC_API_KEY", "-u", "ANTHROPIC_AUTH_TOKEN",
     "claude", $prompt, $api, $web, "--disallowedTools=Edit,Write,NotebookEdit", $set]')
  [ "$(hc_run_argv)" = "$want" ] || fail "the chat's command is not as wanted: $(hc_run_argv)"
}

# The chat's statusLine saves the usage limits, as an agent's does, and
# records nothing in the cost file, since it has no card. With billing on
# api, it runs on the saved key, through an apiKeyHelper, and the key is in
# no argument hc is given. The settings file is read, so a broken one stops
# it, and says so, before anything is started.
brainstorm_runs_on_the_account_billing_names() {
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
brainstorm_gives_another_harness_no_flags() {
  chat_demo
  stub codex
  printf 'not json\n' > "$HOME/.config/ocnus/settings.json"
  OCNUS_HARNESS=codex SHELL=/bin/zsh "$E" brainstorm demo --json >/dev/null 2>"$TMP/err" ||
    fail "brainstorm exited non-zero with another harness: $(cat "$TMP/err")"
  # shellcheck disable=SC2016
  [ "$(hc_run_argv)" = '["/bin/zsh","-lic","exec \"$@\"","/bin/zsh","codex"]' ] ||
    fail "another harness was given flags: $(hc_run_argv)"
}

# The prompt says what the chat is, what it may and may not do, and how it
# makes a card.
brainstorm_prompt_says_what_the_chat_is() {
  local f=$ROOT/prompts/brainstorm.md text want
  [ -f "$f" ] || { fail "there is no prompts/brainstorm.md"; return; }
  text=$(tr '\n' ' ' < "$f")
  for want in 'Brainstorm chat of the ocnus space `{space}`' 'thinks out loud' '{repos}' 'Never change them' \
      'The space'"'"'s Linear teams: {teams}' "You are not a card's agent" 'You have no card' \
      'you record no hand-off with `ocnus task handoff`' 'you run no `sdlc-` skill' \
      'Make a card only when the human asks for one' 'ocnus linear new {space}' '--team <key>' \
      'the team the human names' 'tell the human the card'"'"'s ID and link' \
      'When the command fails, tell the human what it said' 'try no other way' \
      '`ocnus space ls` and `ocnus space team {space}`'; do
    case $text in *"$want"*) ;; *) fail "prompts/brainstorm.md does not say '$want'" ;; esac
  done
}

# --- not a task, not an agent -----------------------------------------------

# The chat's terminal has ocnus's label for the chat and the labels of its
# tab, Brainstorm, and neither of the two that make an agent's: ocnus.space,
# which everything that lists or counts agents asks herdr-core for, and
# ocnus.card. Starting it records no hand-off, no start and no merge watch:
# one terminal is run, the chat's.
brainstorm_labels_the_chat_as_no_agent() {
  chat_demo
  chat_json demo >/dev/null
  local label
  [ "$(hc_run_label ocnus.brainstorm)" = demo ] || fail "the chat has no ocnus.brainstorm label: $(hc_run_opts)"
  [ "$(hc_run_label ocnus.tab)" = Brainstorm ] || fail "the chat's tab is not named Brainstorm: $(hc_run_opts)"
  for label in herdr.space herdr.tab; do
    [ -n "$(hc_run_label "$label")" ] || fail "the chat has no $label label: $(hc_run_opts)"
  done
  for label in ocnus.space ocnus.card; do
    [ -z "$(hc_run_label "$label")" ] || fail "the chat has the label $label: $(hc_run_opts)"
  done
  [ "$(jq '[.[:index("--")][] | select(. == "--label")] | length' "$TMP/hc-run.json")" = 4 ] ||
    fail "the chat has labels besides its own and its tab's: $(hc_run_opts)"
  [ "$(hc_runs)" = 1 ] || fail "ran something besides the chat: $(hc_calls)"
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

# With the chat running, the log of the space and of each card reads as it
# does without it, with the app closed and with it open: herdr-core lists it
# under no space's label, and the app lists its tab, Brainstorm, which is no
# card's.
task_log_reads_the_same_with_a_chat_running() {
  chat_demo
  printf 'step: define\nstatus: done\nnext: plan\nsummary: Wrote the Specification.\n' |
    "$E" task handoff demo ABC-122 >/dev/null || fail "could not record a hand-off"
  local without with
  without=$(log_view) || fail "task log exited non-zero"
  chats t7:demo:live
  printf '%s\n' '{"address":"t7","pid":4300,"state":"live","keep":false,"labels":{"ocnus.brainstorm":"demo","ocnus.tab":"Brainstorm","herdr.space":"sp-demo","herdr.tab":"tb-Brainstorm"},"foreground":{"pid":4301,"name":"2.1.332"},"status":{"app":"claude-code","state":"working"},"status_ms":null,"reported":true}' \
    > "$TMP/hc-get-t7.json"
  with=$(log_view) || fail "task log exited non-zero with the chat running"
  [ "$with" = "$without" ] || fail "the log changed with the chat running: $(diff <(printf '%s\n' "$without") <(printf '%s\n' "$with"))"
  herdr_tabs Brainstorm:t7
  herdr_as running
  with=$(log_view) || fail "task log exited non-zero with the app open"
  [ "$with" = "$without" ] || fail "the log changed with the app open: $(diff <(printf '%s\n' "$without") <(printf '%s\n' "$with"))"
  ! hc_calls | grep -q 'get t7' || fail "task log asked about the chat's terminal: $(hc_calls)"
}

# --- when there is no chat --------------------------------------------------

# Fail unless the last run exited non-zero, printed nothing on stdout, said
# why on one line that has $1, and started nothing. $2 says which run it was.
said_why() {
  [ ! -s "$TMP/out" ] || fail "printed on stdout ($2): $(cat "$TMP/out")"
  [ "$(grep -c '' "$TMP/err")" = 1 ] || fail "did not say why on one line ($2): $(cat "$TMP/err")"
  grep -qF -- "$1" "$TMP/err" || fail "did not say '$1' ($2): $(cat "$TMP/err")"
  [ ! -e "$TMP/hc-run.json" ] || fail "started a terminal ($2): $(cat "$TMP/hc-run.json")"
}

# No such space, a herdr-core that will not start, a harness that is not on
# PATH, and a herdr-core that will not run the chat, each exit non-zero with
# one line saying why, run nothing, and print nothing on stdout with --json.
brainstorm_says_why_it_cannot_start() {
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
  { printf '#!/usr/bin/env bash\nT=%q\n' "$TMP"; cat <<'EOF'; } > "$TMP/bin/hc"
if [ "$1" = run ]; then
  echo '{"error":{"kind":"spawn","message":"could not start the shell"}}' >&2
  echo 'see: hc run --help' >&2
  exit 1
fi
exec "$T/hc-core" "$@"
EOF
  chmod +x "$TMP/bin/hc"
  "$E" brainstorm demo --json >"$TMP/out" 2>"$TMP/err" && fail "said it started a chat herdr-core did not run"
  said_why "could not start the shell" "herdr-core would not run it"
  "$E" brainstorm >"$TMP/out" 2>"$TMP/err" && fail "brainstorm with no space exited zero"
  said_why "usage: ocnus brainstorm <space> [--json]" "no space given"
  "$E" brainstorm demo --jsn >"$TMP/out" 2>"$TMP/err" && fail "brainstorm took an unknown option"
  said_why "unknown option" "an unknown option"
}

# --- the mod ----------------------------------------------------------------

# The mod asks `ocnus brainstorm <space> --json` for the chat, has the agent
# block show it with agent.focus, and shows and hides the brainstorm-chat
# block. It looks for that block in the layout before it runs anything, and
# runs no command of the machine's but ocnus, from ocnus(). Why there is no
# chat is drawn in the header: a space that is not ocnus's, or the
# command's words, through failure. The header draws the space's line only
# while the agent block shows the chat. Until then it says the chat is
# opening, and once 6 seconds have passed without it, why, naming the
# terminal and how to see it: Herdr has put it in no tab, as no pane holds
# it, or its agent block does not show it. Each look redraws the header
# when its line has changed, as it does then with no change of Herdr's.
brainstorm_mod_asks_ocnus_and_shows_the_chat() {
  local f=$ROOT/herdr/mods/brainstorm/main.js code runner rest runs
  [ -f "$f" ] || { fail "there is no herdr/mods/brainstorm/main.js"; return; }
  grep -qF '"brainstorm", space, "--json"]' "$f" || fail "main.js does not run brainstorm <space> --json"
  grep -qF 'const CHAT = "brainstorm-chat";' "$f" || fail "main.js does not name the brainstorm-chat block"
  grep -qF 'this.ask("agent.focus", { terminal: chat })' "$f" || fail "main.js does not show the chat with agent.focus"
  grep -qF 'this.ask("layout.show", { id: CHAT })' "$f" || fail "main.js does not show the block"
  grep -qF 'this.ask("layout.hide", { id: CHAT })' "$f" || fail "main.js does not hide the block"
  grep -qF '"This space is not an ocnus space."' "$f" || fail "main.js does not say when a space is not ocnus's"
  grep -qF ': failure(r, "ocnus brainstorm")' "$f" || fail "main.js does not draw the command's words through failure"
  grep -qE '^const REREAD_MS = 6000;' "$f" || fail "main.js does not ask again every 6 seconds"
  grep -qF 'const LINKED_AT = "/herdr/mods/brainstorm";' "$f" || fail "main.js does not find the copy it is linked from"
  grep -qF 'The chat shows on the vibe layout.' "$f" || fail "main.js does not say where the chat shows"
  grep -qF 'const OPENING = "Opening the chat…";' "$f" || fail "main.js does not say the chat is opening"
  # shellcheck disable=SC2016
  grep -qF 'const NO_TAB = (t) => `Herdr has not put the chat, ${t}, in a tab of this space. To see it: hc attach ${t}`;' "$f" ||
    fail "main.js does not say when Herdr has put the chat in no tab"
  # shellcheck disable=SC2016
  grep -qF 'const NOT_SHOWN = (t) => `Herdr'"'"'s agent block does not show the chat, ${t}. To see it: hc attach ${t}`;' "$f" ||
    fail "main.js does not say when the agent block does not show the chat"
  # Its code, without comments or the sample `herdr-app check` draws.
  code=$(awk '/^const SAMPLE = /{ skip = 1 } !skip && !/^ *\/\//{ print } skip && /;$/{ skip = 0 }' "$f")
  # The space's line is drawn in one place, while the agent block shows the
  # chat; until then the chat is opening, and once REREAD_MS has passed, a
  # pane holding the chat tells which reason is drawn.
  # shellcheck disable=SC2016
  [ "$(printf '%s\n' "$code" | grep -cF '`${this.space} · ${ABOUT}`')" = 1 ] &&
    printf '%s\n' "$code" | grep -qxF '    if (this.shows()) return [`${this.space} · ${ABOUT}`, false];' &&
    printf '%s\n' "$code" | grep -qxF '    return chat !== null && herdrSees(chat) && focused()?.agent === chat;' ||
    fail "main.js draws the space's line while the agent block does not show the chat"
  printf '%s\n' "$code" | grep -qxF '    if (this.waiting === null || Date.now() - this.waiting < REREAD_MS) return [OPENING, false];' ||
    fail "main.js does not say the chat is opening until 6 seconds have passed without it"
  printf '%s\n' "$code" | grep -qxF '    if (!panes().some((p) => p.terminal === this.chat)) return [NO_TAB(this.chat), true];' &&
    printf '%s\n' "$code" | grep -qxF '    return [NOT_SHOWN(this.chat), true];' ||
    fail "main.js does not tell a chat in no tab from one the agent block does not show"
  # Each look redraws the header when its line has changed.
  printf '%s\n' "$code" | awk '/^  look\(cx\) \{/{ on = 1 } on { print } on && /^  }/{ exit }' | grep -qxF '    this.redraw(cx);' &&
    printf '%s\n' "$code" | grep -qxF '    if (JSON.stringify(this.line()) !== this.drawn) cx.notify();' ||
    fail "main.js does not redraw the header at a look when its line has changed"
  runner=$(printf '%s\n' "$code" | awk '/^  async ocnus\(args\) \{/{ on = 1 } on { print } on && /^  }/{ exit }')
  [ -n "$runner" ] || { fail "main.js has no ocnus(args)"; return; }
  rest=$(printf '%s\n' "$code" | awk '/^  async ocnus\(args\) \{/{ on = 1 } !on { print } on && /^  }/{ on = 0 }')
  case $rest in *'exec('*) fail "main.js runs a command outside ocnus(): $(printf '%s\n' "$rest" | grep -F 'exec(')" ;; esac
  runs=$(printf '%s\n' "$runner" | grep -o 'exec([^,]*' | grep -vx 'exec(this\.cmd' | grep -vx 'exec("readlink"')
  [ -z "$runs" ] || fail "ocnus() runs something other than ocnus: $runs"
  # Herdr's commands are run through ask() alone, and the block is looked
  # for before anything is run.
  runs=$(printf '%s\n' "$code" | grep -n 'run(' | grep -v 'run(command, args)' || true)
  [ -z "$runs" ] || fail "main.js runs a Herdr command outside ask(): $runs"
  # In each of look() and sync(), nothing is run before the block is found.
  printf '%s\n' "$code" | awk '
    /^  (look\(cx\)|sync\(\)) \{/ { on = 1; found = 0; n++; next }
    on && /find\(layout\(\), CHAT\)/ { found = 1 }
    on && /this\.(ask|ocnus|sync)\(|cx\.spawn\(/ { if (!found) bad = 1 }
    on && /^  }/ { on = 0; if (!found) bad = 1 }
    END { exit (bad || n != 2) }' || fail "look() and sync() do not look for the block before they run anything"
  jq -e '.place == "none" and .title == "Brainstorm"' "$ROOT/herdr/mods/brainstorm/mod.json" >/dev/null 2>&1 ||
    fail "herdr/mods/brainstorm/mod.json is not titled Brainstorm and placed by the layouts alone"
}

CASES="brainstorm_starts_a_chat_in_a_space_with_none brainstorm_starts_the_chat_in_a_tab_of_the_space
  brainstorm_starts_one_again_after_the_chat_ended
  brainstorm_finds_the_chat_that_is_running brainstorm_moves_a_chat_in_no_tab_into_one
  brainstorm_turns_off_the_keep_herdr_turns_on brainstorm_keeps_each_spaces_chat_apart
  brainstorm_never_starts_a_second_chat brainstorm_tells_the_chat_its_space
  brainstorm_runs_on_the_account_billing_names brainstorm_gives_another_harness_no_flags
  brainstorm_prompt_says_what_the_chat_is brainstorm_labels_the_chat_as_no_agent
  task_log_reads_the_same_with_a_chat_running brainstorm_says_why_it_cannot_start
  brainstorm_mod_asks_ocnus_and_shows_the_chat"
