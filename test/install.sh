# Tests for install, update and status, and for how cli/ocnus loads cli/lib/:
# every file there, with no list, or while cli/lib.index is fresh, only the
# files a command reaches. Sourced by test/run.sh.

case_install_links_everything() {
  "$E" install >/dev/null || fail "install exited non-zero"
  is_link_to "$APP/mods/cpu" "$REPO/herdr/mods/cpu" || fail "cpu mod not linked"
  is_link_to "$APP/mods/layout-switch" "$REPO/herdr/mods/layout-switch" || fail "layout-switch not linked"
  is_link_to "$APP/layouts/default.json" "$REPO/herdr/layouts/default.json" || fail "default layout not linked"
  is_link_to "$APP/layouts/test.json" "$REPO/herdr/layouts/test.json" || fail "test layout not linked"
  is_link_to "$HOME/.local/bin/ocnus" "$REPO/cli/ocnus" || fail "ocnus not linked onto PATH"
}

case_install_is_repeatable() {
  "$E" install >/dev/null
  out=$("$E" install) || fail "second install exited non-zero"
  case $out in *"nothing new to link"*) ;; *) fail "second install linked something: $out" ;; esac
}

case_works_through_the_path_link() {
  stub_core
  "$E" install >/dev/null
  "$HOME/.local/bin/ocnus" status >/dev/null || fail "status through the PATH link failed"
}

# A file put in cli/lib/ is loaded by every command, with no change to
# cli/ocnus. This one notes the command it was loaded for.
case_ocnus_loads_a_new_file_in_its_lib() {
  own_copy cli/lib
  local cmd
  stub_core
  printf 'echo "loaded for ${1:-}" >> %q\n' "$TMP/loaded" > "$REPO/cli/lib/made-up.sh"
  for cmd in help status; do
    "$E" "$cmd" > /dev/null 2>&1
    grep -qxF "loaded for $cmd" "$TMP/loaded" 2>/dev/null || fail "$cmd did not load cli/lib/made-up.sh"
  done
  cmp -s "$E" "$ROOT/cli/ocnus" || fail "cli/ocnus was changed"
}

# No file in cli/lib/ runs code as it loads that needs another loaded first,
# so cli/ocnus can load them in any order. Each loads alone after what
# cli/ocnus sets above them, under its set -euo pipefail, and prints nothing.
case_each_lib_loads_alone() {
  local lib out
  grep -q '^# --- the rest of the CLI' "$E" || { fail "cli/ocnus has no line that starts the rest of the CLI"; return; }
  sed '/^# --- the rest of the CLI/,$d' "$E" > "$REPO/cli/head"
  for lib in "$REPO"/cli/lib/*.sh; do
    { cat "$REPO/cli/head"; printf '. %q\n' "$lib"; } > "$REPO/cli/alone"
    out=$(bash "$REPO/cli/alone" 2>&1) || { fail "cli/lib/${lib##*/} does not load alone: $out"; continue; }
    [ -z "$out" ] || fail "cli/lib/${lib##*/} printed as it loaded: $out"
  done
}

# With no files in cli/lib/, or no cli/lib/ at all, as when ocnus was
# installed in part, a command says to reinstall ocnus and exits 1, and so
# it does with cli/lib/ emptied and an index nothing else would make stale.
case_ocnus_says_to_reinstall_with_no_libs() {
  local out code row
  for row in 'cli/lib/ empty and the index fresh' 'cli/lib/ empty' 'no cli/lib/'; do
    case $row in
      'cli/lib/ empty and the index fresh')
        own_lib_indexed || return
        rm -f "$REPO"/cli/lib/*.sh
        touch -t 200101010000 "$REPO/cli/lib" ;;
      'cli/lib/ empty') own_copy cli/lib && rm -f "$REPO"/cli/lib/*.sh ;;
      'no cli/lib/') rm -rf "$REPO/cli/lib" ;;
    esac
    out=$("$E" help 2>&1)
    code=$?
    [ "$code" = 1 ] || fail "with $row, help exited $code, not 1: $out"
    [ "$out" = "ocnus: $REPO/cli/lib is missing or empty; reinstall ocnus" ] || fail "with $row, did not say to reinstall ocnus: $out"
  done
}

# --- the index of cli/lib -----------------------------------------------------

# The case's own copy of cli/lib, with a fresh index of it: the run's, which
# setup linked, or, in a case with no run's copy, one written now. cli/ocnus
# takes it for fresh while nothing it was written from is newer, by the
# second, so the copy is dated before the index, as shared_build dates the
# run's: a file the case writes into it later, in any second, is newer.
# A case with no run's copy has cli/ocnus and cli/lib-index of its own,
# copied as it started, so they are dated so too.
own_lib_indexed() {
  own_copy cli/lib
  touch -t 200101010000 "$REPO/cli/lib" "$REPO"/cli/lib/*.sh
  if [ ! -f "$REPO/cli/lib.index" ]; then
    touch -t 200101010000 "$REPO/cli/ocnus" "$REPO/cli/lib-index"
    "$REPO/cli/lib-index" || { fail "cli/lib-index failed"; return 1; }
    touch -t 200101010001 "$REPO/cli/lib.index"
  fi
}

# Whether the case's cli/lib.index is there and nothing it was written from,
# the folder cli/lib and each file of it, cli/ocnus or cli/lib-index, is
# newer, as cli/ocnus judges it.
index_fresh() {
  local f
  [ -f "$REPO/cli/lib.index" ] || return 1
  for f in "$REPO/cli/lib" "$REPO/cli/ocnus" "$REPO/cli/lib-index" "$REPO"/cli/lib/*.sh; do
    if [ "$f" -nt "$REPO/cli/lib.index" ]; then return 1; fi
  done
}

# With the index fresh, a command loads only the files its functions can
# reach: help and space new work with stack.sh, handover.sh and task.sh
# unreadable, which a start that loads every file cannot read. Each file the
# index is written from, once newer than it, makes it stale, and the start
# loads every file: cli/ocnus too, whose reads decide which variables the
# index sets.
case_ocnus_loads_only_what_its_command_reaches() {
  local out input
  own_lib_indexed || return
  own_copy cli/ocnus
  own_copy cli/lib-index
  touch -t 200101010000 "$REPO/cli/ocnus" "$REPO/cli/lib-index"
  index_fresh || { fail "the index was not fresh to start with"; return; }
  chmod 000 "$REPO/cli/lib/stack.sh" "$REPO/cli/lib/handover.sh" "$REPO/cli/lib/task.sh"
  out=$("$E" help 2>&1) || fail "help failed with the index fresh: $out"
  case $out in *"ocnus task new <space> <card>"*) ;; *) fail "help did not print the usage: $out" ;; esac
  out=$("$E" space new demo 2>&1) || fail "space new failed with the index fresh: $out"
  [ -f "$P/demo/SPACE.md" ] || fail "space new made no SPACE.md: $out"
  for input in cli/lib/common.sh cli/lib cli/ocnus cli/lib-index; do
    touch "$REPO/$input"
    index_fresh && fail "$input newer than the index left it fresh"
    out=$("$E" help 2>&1) && fail "help with $input newer than the index loaded only what it reaches: $out"
    touch -t 200101010000 "$REPO/$input"
  done
  chmod 644 "$REPO/cli/lib/stack.sh" "$REPO/cli/lib/handover.sh" "$REPO/cli/lib/task.sh"
}

# The index alone, after what cli/ocnus sets above it, defines every
# function cli/lib defines, and nothing more but its loader, and each
# variable it sets is one cli/lib sets, to the same value.
case_lib_index_alone_defines_what_cli_lib_does() {
  local v n=0 out
  own_lib_indexed || return
  sed '/^# --- the rest of the CLI/,$d' "$E" > "$REPO/cli/head"
  # What a shell has once it has loaded the head and then $1, into the
  # folder $2: its functions, in fns, and each variable the head does not
  # set, as declare -p prints it, in vars/<name>. What the shell itself
  # changes as it runs is left out.
  cat > "$REPO/cli/defined" <<'EOF'
. "$REPO/cli/head" help
before=" $(compgen -v | tr '\n' ' ') "
LIB=$REPO/cli/lib
eval "$1"
mkdir -p "$2/vars"
compgen -A function > "$2/fns"
for v in $(compgen -v); do
  case $before in *" $v "*) continue ;; esac
  case $v in before | part | FUNCNAME | BASH_* | PIPESTATUS | _) continue ;; esac
  declare -p "$v" > "$2/vars/$v"
done
EOF
  out=$(REPO=$REPO bash "$REPO/cli/defined" 'for part in "$LIB"/*.sh; do . "$part"; done' "$TMP/all" 2>&1) ||
    { fail "loading every file failed: $out"; return; }
  out=$(REPO=$REPO bash "$REPO/cli/defined" '. "$REPO/cli/lib.index"' "$TMP/idx" 2>&1) ||
    { fail "loading the index failed: $out"; return; }
  [ "$(grep -vx '_ocnus_lib' "$TMP/idx/fns")" = "$(cat "$TMP/all/fns")" ] ||
    fail "the index alone defines other functions than cli/lib: $(diff "$TMP/all/fns" "$TMP/idx/fns" | head -20)"
  grep -qx '_ocnus_lib' "$TMP/idx/fns" || fail "the index has no loader"
  for v in "$TMP"/idx/vars/*; do
    case ${v##*/} in _OCNUS_LIB_* | _ocnus_lib_*) continue ;; esac
    n=$((n + 1))
    cmp -s "$v" "$TMP/all/vars/${v##*/}" ||
      fail "the index sets ${v##*/} as cli/lib does not: $(cat "$v")"
  done
  [ "$n" -gt 0 ] || fail "the index sets no variable of cli/lib"
}

# A file changed, or a file added, after the index was written makes it
# stale, so each start loads every file again, and the new function runs.
case_ocnus_runs_a_function_added_after_its_index() {
  local out
  own_lib_indexed || return
  # In a file banner.sh does not reach, called from banner.sh: the index,
  # taken for fresh, would leave it out.
  printf '\nmade_up_said() { echo "made up ran"; }\n' >> "$REPO/cli/lib/common.sh"
  printf '\nbanner() { made_up_said; }\n' >> "$REPO/cli/lib/banner.sh"
  out=$("$E" help 2>&1) || fail "help failed once two files changed: $out"
  case $out in "made up ran"*) ;; *) fail "help did not run the function added to common.sh: $out" ;; esac
  own_lib_indexed || return
  printf 'banner() { made_up_said; }\nmade_up_said() { echo "made up ran"; }\n' > "$REPO/cli/lib/zz-made-up.sh"
  out=$("$E" help 2>&1) || fail "help failed once a file was added: $out"
  case $out in "made up ran"*) ;; *) fail "help did not run the function in the file added: $out" ;; esac
}

# install writes the index when it is missing, and update when a file of
# cli/lib is newer, and each leaves it fresh.
case_install_and_update_leave_a_fresh_index() {
  local out
  own_copy cli/lib
  rm -f "$REPO/cli/lib.index"
  out=$("$E" install 2>&1) || fail "install exited non-zero: $out"
  index_fresh || fail "install left no fresh index: $(ls -l "$REPO/cli")"
  grep -q '^space_new() { _ocnus_lib [0-9]*; space_new "$@"; }$' "$REPO/cli/lib.index" ||
    fail "the index install wrote has no stand-in for space_new"
  # The index is older than a file changed since.
  touch -t 200101010000 "$REPO/cli/lib" "$REPO"/cli/lib/*.sh
  touch -t 200101010001 "$REPO/cli/lib.index"
  printf '\n' >> "$REPO/cli/lib/space.sh"
  index_fresh && { fail "a file changed after the index left it fresh"; return; }
  out=$("$E" update --no-pull 2>&1) || fail "update exited non-zero: $out"
  index_fresh || fail "update left no fresh index: $(ls -l "$REPO/cli")"
}

# What is new in the repo since install is linked by update: a mod, a skill
# and a profile, each with a name no real one has.
case_update_links_what_is_new() {
  own_copy skills
  own_copy agents
  "$E" install >/dev/null
  mkdir "$REPO/herdr/mods/made-up-mod" && echo x > "$REPO/herdr/mods/made-up-mod/main.js"
  echo '{}' > "$REPO/herdr/mods/made-up-mod/mod.json"
  mkdir "$REPO/skills/made-up-skill" && echo x > "$REPO/skills/made-up-skill/SKILL.md"
  echo x > "$REPO/agents/made-up-profile.md"
  "$E" update --no-pull >/dev/null || fail "update exited non-zero"
  is_link_to "$APP/mods/made-up-mod" "$REPO/herdr/mods/made-up-mod" || fail "new mod not linked"
  is_link_to "$SK/made-up-skill" "$REPO/skills/made-up-skill" || fail "new skill not linked"
  is_link_to "$AG/made-up-profile.md" "$REPO/agents/made-up-profile.md" || fail "new profile not linked"
}

case_update_removes_stale_links() {
  "$E" install >/dev/null
  rm -rf "$REPO/herdr/mods/cpu"
  rm "$REPO/herdr/layouts/test.json"
  "$E" update --no-pull >/dev/null || fail "update exited non-zero"
  [ ! -L "$APP/mods/cpu" ] || fail "stale mod link left behind"
  [ ! -L "$APP/layouts/test.json" ] || fail "stale layout link left behind"
  [ -L "$APP/mods/layout-switch" ] || fail "a live link was removed"
}

# On a clone, git leaves a renamed or removed mod's folder behind when it
# still holds the files herdr-app check writes, which herdr/.gitignore
# ignores. update drops the link and leaves the folder.
case_update_drops_a_mod_left_without_mod_json() {
  "$E" install >/dev/null
  rm "$REPO/herdr/mods/cpu/main.js" "$REPO/herdr/mods/cpu/mod.json"
  echo '{}' > "$REPO/herdr/mods/cpu/jsconfig.json"
  echo '// types' > "$REPO/herdr/mods/cpu/gpui-kit.d.ts"
  out=$("$E" update --no-pull) || fail "update exited non-zero: $out"
  [ ! -L "$APP/mods/cpu" ] && [ ! -e "$APP/mods/cpu" ] || fail "the cpu mod's link is still there"
  case $out in *"removed  mods/cpu (herdr/mods/cpu has no mod.json; the folder is left in the repo)"*) ;;
    *) fail "update did not say it removed the cpu mod's link: $out" ;; esac
  [ "$(ls "$REPO/herdr/mods/cpu" | tr '\n' ' ')" = "gpui-kit.d.ts jsconfig.json " ] ||
    fail "the folder left in the repo holds: $(ls "$REPO/herdr/mods/cpu")"
  is_link_to "$APP/mods/layout-switch" "$REPO/herdr/mods/layout-switch" || fail "a live mod's link was removed"
}

# What LAB-134 left on a machine: the projects mod's link, into a folder of
# the repo that holds only a file herdr-app check wrote.
case_status_does_not_call_a_mod_without_mod_json_linked() {
  "$E" install >/dev/null
  mkdir "$REPO/herdr/mods/projects" && echo '{}' > "$REPO/herdr/mods/projects/jsconfig.json"
  ln -s "$REPO/herdr/mods/projects" "$APP/mods/projects"
  out=$("$E" status)
  case $out in *"linked     mods/projects"*) fail "status calls the projects mod linked: $out" ;; esac
  case $out in *"linked     mods/cpu"*) ;; *) fail "status does not call the cpu mod linked: $out" ;; esac
}

# The mod that lists the spaces was called projects, and is ocnus-spaces
# now: Herdr ships a mod of its own called spaces, its sidebar list, as a real
# folder. On a machine set up before, an update drops the link to the old
# folder, links the new one, and leaves Herdr's spaces mod as it is.
case_update_swaps_the_projects_mod_for_ocnus_spaces() {
  [ ! -e "$ROOT/herdr/mods/projects" ] || fail "herdr/mods/projects is still in the repo"
  [ -f "$ROOT/herdr/mods/ocnus-spaces/main.js" ] || { fail "there is no herdr/mods/ocnus-spaces/main.js"; return; }
  cp -R "$ROOT/herdr/mods/ocnus-spaces" "$REPO/herdr/mods/ocnus-spaces"
  # The link the old mod left, into a folder of the repo that is gone.
  ln -s "$REPO/herdr/mods/projects" "$APP/mods/projects"
  rm -rf "$APP/mods/spaces"; mkdir "$APP/mods/spaces"
  echo herdr > "$APP/mods/spaces/main.js"; echo '{"title":"Spaces"}' > "$APP/mods/spaces/mod.json"
  out=$("$E" update --no-pull) || fail "update exited non-zero: $out"
  [ ! -L "$APP/mods/projects" ] && [ ! -e "$APP/mods/projects" ] || fail "the projects mod's link is still there"
  case $out in *"removed  mods/projects"*) ;; *) fail "update did not say it removed the projects mod: $out" ;; esac
  is_link_to "$APP/mods/ocnus-spaces" "$REPO/herdr/mods/ocnus-spaces" || fail "ocnus-spaces is not linked"
  [ -d "$APP/mods/spaces" ] && [ ! -L "$APP/mods/spaces" ] || fail "Herdr's spaces mod is not a real folder any more"
  [ "$(ls "$APP/mods/spaces" | tr '\n' ' ')" = "main.js mod.json " ] || fail "Herdr's spaces mod holds: $(ls "$APP/mods/spaces")"
  [ "$(cat "$APP/mods/spaces/main.js")" = herdr ] || fail "Herdr's spaces mod was changed"
  case $out in *mods/spaces*) fail "update did something with Herdr's spaces mod: $out" ;; esac
}

# The default layout holds ocnus's panels: the Ocnus spaces panel in
# the sidebar, in place of Herdr's own list of spaces, the spaces mod, and
# only a layout places it; the Layout dropdown, Cards, Steps, the Web
# section, the step counts, Usage, Memory and CPU in the sidebar, with the
# Web section right above the step counts, in a block of 64px, as small as
# Usage, the step counts right above Usage, in a block of 86px, room for its
# five rows, Usage right above Memory and Memory right above CPU, all three
# as small, 64px, and the Web section, the step counts, Usage and Memory
# placed by the layouts alone; and the settings button at the end of the
# tab bar, with only the names mod, which draws nothing, after it. Herdr's Agents section, the agents mod, is on it nowhere.
case_default_layout_places_ocnus_panels() {
  local layout=$ROOT/herdr/layouts/default.json
  jq -e '
    def nodes: ., (.children[]? | nodes);
    [nodes | select(.content.mod? == "ocnus-spaces")] as $ours
    | ($ours | length) == 1 and $ours[0].id == "ocnus-spaces" and $ours[0].type == "block"
      and ([nodes | select(.content.mod? == "projects" or .content.mod? == "spaces")] | length) == 0
      and ([nodes | select(.id == "sidebar") | .. | objects | select(.content.mod? == "ocnus-spaces")] | length) == 1' \
    "$layout" >/dev/null ||
    fail "default.json does not place ocnus-spaces in the sidebar, once and with no projects or spaces mod"
  local mod
  for mod in layout-switch cards steps web step-counts usage memory cpu; do
    jq -e --arg mod "$mod" '
      [.. | objects | select(.id? == "sidebar") | .. | objects | select(.content.mod? == $mod)] | length == 1' \
      "$layout" >/dev/null || fail "default.json does not place the $mod mod in the sidebar, once"
    jq -e --arg mod "$mod" '[.. | objects | select(.content.mod? == $mod)] | length == 1' "$layout" >/dev/null ||
      fail "default.json places the $mod mod more than once"
  done
  # Usage is the sidebar's own child right before Memory, so it shows right
  # above it, in a block as small.
  jq -e '
    [.. | objects | select(.id? == "sidebar")][0].children as $side
    | ([$side[].id] | index("memory")) as $memory
    | $memory != null and $memory > 0 and $side[$memory - 1].id == "usage" and $side[$memory - 1].type == "block"
      and $side[$memory - 1].content.mod == "usage" and $side[$memory - 1].size == {px: 64}
      and $side[$memory].size == {px: 64}' \
    "$layout" >/dev/null ||
    fail "default.json does not place the usage mod in a block of 64px, as small as Memory, right above it in the sidebar"
  # The step counts are the sidebar's own child right before Usage, so they
  # show right above it, in a block of 86px, which five rows of 11px text fit.
  jq -e '
    [.. | objects | select(.id? == "sidebar")][0].children as $side
    | ([$side[].id] | index("usage")) as $usage
    | $usage != null and $usage > 0 and $side[$usage - 1].id == "step-counts" and $side[$usage - 1].type == "block"
      and $side[$usage - 1].content.mod == "step-counts" and $side[$usage - 1].size == {px: 86}' \
    "$layout" >/dev/null ||
    fail "default.json does not place the step-counts mod in a block of 86px right above Usage in the sidebar"
  # The Web section is the sidebar's own child right before the step counts,
  # so it shows right above them, in a block as small as Usage.
  jq -e '
    [.. | objects | select(.id? == "sidebar")][0].children as $side
    | ([$side[].id] | index("step-counts")) as $counts
    | $counts != null and $counts > 0 and $side[$counts - 1].id == "web" and $side[$counts - 1].type == "block"
      and $side[$counts - 1].content.mod == "web" and $side[$counts - 1].size == {px: 64}' \
    "$layout" >/dev/null ||
    fail "default.json does not place the web mod in a block of 64px, as small as Usage, right above the step counts in the sidebar"
  jq -e '.place == "none" and .title == "Web"' "$ROOT/herdr/mods/web/mod.json" >/dev/null 2>&1 ||
    fail "herdr/mods/web/mod.json is not titled Web and placed by the layouts alone: $(cat "$ROOT/herdr/mods/web/mod.json" 2>&1)"
  jq -e '.place == "none" and .title == "Step counts"' "$ROOT/herdr/mods/step-counts/mod.json" >/dev/null 2>&1 ||
    fail "herdr/mods/step-counts/mod.json is not titled Step counts and placed by the layouts alone: $(cat "$ROOT/herdr/mods/step-counts/mod.json" 2>&1)"
  [ "$(jq '[.. | objects | select(.content.mod? == "agents" or .id? == "agents")] | length' "$layout")" = 0 ] ||
    fail "default.json still places Herdr's agents mod"
  jq -e '.place == "none" and .title == "Usage"' "$ROOT/herdr/mods/usage/mod.json" >/dev/null 2>&1 ||
    fail "herdr/mods/usage/mod.json is not titled Usage and placed by the layouts alone: $(cat "$ROOT/herdr/mods/usage/mod.json" 2>&1)"
  # Memory is the sidebar's own child right before CPU, so it shows right
  # above it, and both are blocks of 64px.
  jq -e '
    [.. | objects | select(.id? == "sidebar")][0].children as $side
    | ($side | map(.content.mod? // "") | index("memory")) as $at
    | $at != null and $side[$at + 1].content.mod? == "cpu"
      and ([$side[$at], $side[$at + 1]] | map(.type == "block" and .size == {px: 64}) | all)' \
    "$layout" >/dev/null 2>&1 ||
    fail "default.json does not place the memory mod in a block of 64px, as small as CPU, right above it in the sidebar"
  jq -e '.place == "none" and .title == "Memory"' "$ROOT/herdr/mods/memory/mod.json" >/dev/null 2>&1 ||
    fail "herdr/mods/memory/mod.json is not titled Memory and placed by the layouts alone: $(cat "$ROOT/herdr/mods/memory/mod.json" 2>&1)"
  jq -e '
    [.. | objects | select(.id? == "top")] as $top
    | ($top | length) == 1 and $top[0].type == "row"
      and ([$top[0].children[].content.mod?] == ["tabs", "agent-settings", "names"])' \
    "$layout" >/dev/null ||
    fail "default.json's tab bar is not Herdr's tabs, the settings button, then the names mod"
  jq -e '.place == "none" and .title == "Ocnus spaces"' "$ROOT/herdr/mods/ocnus-spaces/mod.json" >/dev/null 2>&1 ||
    fail "herdr/mods/ocnus-spaces/mod.json is not titled Ocnus spaces and placed by the layouts alone: $(cat "$ROOT/herdr/mods/ocnus-spaces/mod.json" 2>&1)"
}

# The vibe layout sets ocnus's mods out in three columns of the root row, so
# each is the window's full height. The left one is the sidebar, as wide as
# default's and with nothing between its children: the brand with the names
# mod beside it, which draws nothing and runs only while a layout places it,
# the Layout dropdown, which is how the human goes back to default, the Ocnus
# spaces panel, and at the bottom the Web section, the step-counts section,
# the Usage section, the Memory mod, the CPU mod, the Test runs section and the Shipped
# section, each the block default gives it, with its px. The Ocnus spaces panel alone has a weight,
# with its min of 90, and every other child of the sidebar a px, so the panel
# alone gives up the room the Test runs section grows into. The middle
# one holds the card list, a shown block of the card-list mod in the place
# card-list, with no size of its own, then Brainstorm: the brainstorm mod's
# header, 80px, its line over the row of the space's chats, over the block
# that shows the chat picked, Herdr's agent block, hidden until the mod
# shows it. The right one starts with the banner strip, a row of 121px whose
# boundaries do not move, nor does the one under it: the ocnus-banner mod's
# block, 190px wide, the banner's width and 8px on each side, rounded up,
# then the settings mod's strip, the agent-settings block that default has in
# its tab bar, with the same content but for props { strip: true }, which
# takes the rest. Under the strip is Needs you, a block of the needs-you
# mod, which turns into the opened agent while one is open, so the strip
# stays above it; the column holds nothing else. So vibe names no mod that
# is not here, which Herdr would count as missing. It has no Files panel, no Changes panel, no
# tab bar and no block for a tab's
# terminals, shown or hidden. Its picture for Herdr's Settings is the .svg
# beside it.
case_vibe_layout_places_ocnus_mods() {
  local layout=$ROOT/herdr/layouts/vibe.json default=$ROOT/herdr/layouts/default.json mod block
  [ -f "$layout" ] || { fail "there is no herdr/layouts/vibe.json"; return; }
  jq -e 'type == "object"' "$layout" >/dev/null 2>&1 || { fail "herdr/layouts/vibe.json is not a JSON object"; return; }
  jq -e '
    .type == "row" and (has("padding") | not) and ([.children[].id] == ["sidebar", "middle", "right"])
      and all(.children[]; .type == "column" and (.hidden | not))' \
    "$layout" >/dev/null ||
    fail "vibe.json's root is not a row, with no padding, of three shown columns, sidebar, middle and right: $(jq -c '[.type, .padding, [.children[]? | [.id, .type]]]' "$layout")"
  jq -e '
    .children[0] | .size == {px: 268} and has("gap") == false and has("padding") == false and has("divider") == false' \
    "$layout" >/dev/null ||
    fail "vibe.json's sidebar is not 268px wide with no gap, padding or divider: $(jq -c '.children[0] | del(.children)' "$layout")"
  [ "$(jq -c '[.children[0].children[-7:][] | .id]' "$layout")" = '["web","step-counts","usage","memory","cpu","test-runs","digest"]' ] ||
    fail "vibe.json's sidebar does not end with web, step-counts, usage, memory, cpu, test-runs and digest: $(jq -c '[.children[0].children[]?.id]' "$layout")"
  for mod in web step-counts usage memory cpu test-runs digest; do
    block=$(jq -c --arg id "$mod" '[.. | objects | select(.id? == $id)][0]' "$default")
    jq -e --arg mod "$mod" --argjson block "$block" '
      [.children[0].children[-7:][] | select(.id == $mod)][0]
      | .type == "block" and .content.mod == $mod and (.hidden | not)
        and $block != null and .content == $block.content
        and ($block.size | has("px")) and .size == $block.size' \
      "$layout" >/dev/null ||
      fail "vibe.json's $mod is not a shown block of the $mod mod with the content and px size of default.json's own, $block: $(jq -c --arg mod "$mod" '[.. | objects | select(.id? == $mod)][0]' "$layout")"
  done
  jq -e '
    .children[0].children[-8]
    | .id == "ocnus-spaces" and .type == "block" and .content.mod == "ocnus-spaces" and (.hidden | not)' \
    "$layout" >/dev/null ||
    fail "vibe.json's sidebar does not have the Ocnus spaces panel, shown, right above web: $(jq -c '[.children[0].children[]?.id]' "$layout")"
  jq -e '
    .children[0].children
    | [.[] | select(.size.weight != null) | .id] == ["ocnus-spaces"]
      and all(.[]; .id == "ocnus-spaces" or (.size.px | type) == "number")
      and ([.[] | select(.id == "ocnus-spaces")][0].min == 90)' \
    "$layout" >/dev/null ||
    fail "vibe.json's sidebar does not give every child a px but ocnus-spaces, which alone has a weight, with its min of 90: $(jq -c '[.children[0].children[]? | [.id, .size, .min]]' "$layout")"
  # Placed once in the whole layout, in a block that shows: neither it nor
  # anything it is in is hidden.
  for mod in ocnus-spaces layout-switch names; do
    jq -e --arg mod "$mod" '
      def nodes: ., (.children[]? | nodes);
      def shown: select(.hidden | not) | ., (.children[]? | shown);
      ([nodes | select(.content.mod? == $mod)] | length) == 1
        and ([.children[0] | shown | select(.type == "block" and .content.mod? == $mod)] | length) == 1' \
      "$layout" >/dev/null || fail "vibe.json does not place the $mod mod once, in a shown block of the sidebar"
  done
  jq -e '
    def nodes: ., (.children[]? | nodes);
    [nodes | select(.content.mod? == "names")][0] | .id == "names" and .size == {px: 1}' \
    "$layout" >/dev/null || fail "vibe.json's names block is not 1px wide, as small as a block can be"
  jq -e '.place == "none"' "$ROOT/herdr/mods/names/mod.json" >/dev/null 2>&1 ||
    fail "herdr/mods/names/mod.json is not placed by the layouts alone: $(cat "$ROOT/herdr/mods/names/mod.json" 2>&1)"
  jq -e '
    (.children[1].children | length) == 2
      and (.children[1].children[0] | .id == "card-list" and .type == "block" and .content == {mod: "card-list"}
        and (.hidden | not) and (has("size") | not))
      and ([.children[1].children[1] | [.id, .type, (.hidden | not)]] == [["brainstorm", "column", true]])
      and .children[1].children[1].children == [
        {id: "brainstorm-head", type: "block", size: {px: 80}, content: {mod: "brainstorm"}},
        {id: "brainstorm-chat", type: "block", content: {agent: "focused"}, size: {weight: 1}, hidden: true}]' \
    "$layout" >/dev/null ||
    fail "vibe.json's middle is not a shown block of the card-list mod, card-list, with no size, then the column brainstorm, with the brainstorm mod's 80px header over a hidden agent block, brainstorm-chat: $(jq -c '.children[1].children' "$layout")"
  jq -e '.place == "none" and .title == "Card list"' "$ROOT/herdr/mods/card-list/mod.json" >/dev/null 2>&1 ||
    fail "herdr/mods/card-list/mod.json is not titled Card list and placed by the layouts alone: $(cat "$ROOT/herdr/mods/card-list/mod.json" 2>&1)"
  jq -e '.place == "none" and .title == "Brainstorm"' "$ROOT/herdr/mods/brainstorm/mod.json" >/dev/null 2>&1 ||
    fail "herdr/mods/brainstorm/mod.json is not titled Brainstorm and placed by the layouts alone: $(cat "$ROOT/herdr/mods/brainstorm/mod.json" 2>&1)"
  jq -e '
    .children[2] | .resizable == false and (.children | length == 2)
      and (.children[0] | .id == "banner-strip" and .type == "row" and .size == {px: 121} and .resizable == false
        and (.hidden | not) and ([.children[] | [.id, .type, .content, .size, (.hidden | not)]] == [
          ["ocnus-banner", "block", {mod: "ocnus-banner"}, {px: 190}, true],
          ["agent-settings", "block", {mod: "agent-settings", props: {strip: true}}, {weight: 1}, true]]))
      and (.children[1] | .id == "needs-you" and .type == "block" and .content == {mod: "needs-you"}
        and .size == {weight: 1} and (.hidden | not))' \
    "$layout" >/dev/null ||
    fail "vibe.json's right is not a column whose boundaries do not move, of the row banner-strip, 121px and its boundaries fixed too, of the ocnus-banner block, 190px, then the agent-settings block, with props { strip: true }, weight 1, over needs-you, a shown block of the needs-you mod, weight 1: $(jq -c '.children[2]' "$layout")"
  # The settings button is default's: the same mod, with the same content,
  # but for the prop that makes it the strip.
  block=$(jq -c '[.. | objects | select(.content.mod? == "agent-settings")][0].content' "$default")
  [ "$block" = '{"mod":"agent-settings"}' ] &&
    [ "$(jq -c '[.. | objects | select(.content.mod? == "agent-settings")] | map(.content | del(.props.strip) | if .props == {} then del(.props) else . end)' "$layout")" = "[$block]" ] ||
    fail "vibe.json does not place the settings button once, with the content default.json gives it, $block, but for props { strip: true }: $(jq -c '[.. | objects | select(.content.mod? == "agent-settings")]' "$layout")"
  jq -e '.place == "none" and .title == "Ocnus banner"' "$ROOT/herdr/mods/ocnus-banner/mod.json" >/dev/null 2>&1 ||
    fail "herdr/mods/ocnus-banner/mod.json is not titled Ocnus banner and placed by the layouts alone: $(cat "$ROOT/herdr/mods/ocnus-banner/mod.json" 2>&1)"
  jq -e '.place == "none" and .title == "Needs you"' "$ROOT/herdr/mods/needs-you/mod.json" >/dev/null 2>&1 ||
    fail "herdr/mods/needs-you/mod.json is not titled Needs you and placed by the layouts alone: $(cat "$ROOT/herdr/mods/needs-you/mod.json" 2>&1)"
  # A mod that is not installed is a missing mod to Herdr, unless its block
  # is hidden. workspace-chrome is Herdr's own.
  for mod in $(jq -r '[.. | objects | select(has("content") and (.hidden | not)) | .content.mod? | strings] | unique[]' "$layout"); do
    [ "$mod" = workspace-chrome ] || [ -f "$ROOT/herdr/mods/$mod/mod.json" ] ||
      fail "vibe.json names the $mod mod in a block that is not hidden, and there is no herdr/mods/$mod/mod.json"
  done
  [ "$(jq -c '[.. | objects | select(has("content")) | select(.content.mod? == "files" or .content.mod? == "changes" or .content.mod? == "tabs" or (.content | objects | has("tab"))) | .id]' "$layout")" = '[]' ] ||
    fail "vibe.json has a Files panel, a Changes panel, a tab bar or a block for a tab's terminals: $(jq -c '[.. | objects | select(has("content")) | {id, content}]' "$layout")"
  [ "$(jq -r '.preview' "$layout")" = layouts/vibe.svg ] ||
    fail "vibe.json's preview is not layouts/vibe.svg: $(jq -c '.preview' "$layout")"
  [ -f "$ROOT/herdr/layouts/vibe.svg" ] || { fail "there is no herdr/layouts/vibe.svg"; return; }
  case $(head -c 4 "$ROOT/herdr/layouts/vibe.svg") in '<svg') ;;
    *) fail "herdr/layouts/vibe.svg does not open with <svg: $(head -c 40 "$ROOT/herdr/layouts/vibe.svg")" ;; esac
}

# hive starts as a copy of vibe: the same columns, blocks, sizes and mods, so
# that later cards can change it while vibe stays as it is. Only its preview
# differs, a picture of its own beside it. The first card that makes hive
# differ from vibe replaces this case.
case_hive_is_vibe_with_its_own_picture() {
  local hive="$ROOT/herdr/layouts/hive.json" vibe="$ROOT/herdr/layouts/vibe.json"
  [ -f "$hive" ] || { fail "there is no herdr/layouts/hive.json"; return; }
  [ "$(jq -S 'del(.preview)' "$hive")" = "$(jq -S 'del(.preview)' "$vibe")" ] ||
    fail "hive.json is not vibe.json but for its preview (< vibe, > hive):
$(diff <(jq -S 'del(.preview)' "$vibe") <(jq -S 'del(.preview)' "$hive"))"
  [ "$(jq -r '.preview' "$hive")" = layouts/hive.svg ] ||
    fail "hive.json's preview is not layouts/hive.svg: $(jq -c '.preview' "$hive")"
  [ -f "$ROOT/herdr/layouts/hive.svg" ] || { fail "there is no herdr/layouts/hive.svg"; return; }
  case $(head -c 4 "$ROOT/herdr/layouts/hive.svg") in '<svg') ;;
    *) fail "herdr/layouts/hive.svg does not open with <svg: $(head -c 40 "$ROOT/herdr/layouts/hive.svg")" ;; esac
}

# ocnus has five layouts: default; gym, with its picture for Herdr's
# Settings; hive, a copy of vibe with its own picture; showcase, which places
# every mod ocnus links; and vibe, with its picture too. The package ships
# herdr/ whole, so what the repo holds is what the package holds, and install
# links those eight files alone. status lists each as linked, as Herdr's
# Layout dropdown lists each layout Herdr holds.
case_the_repo_ships_its_layouts() {
  local want='default.json gym.json gym.svg hive.json hive.svg showcase.json vibe.json vibe.svg ' f out
  [ "$(ls -A "$ROOT/herdr/layouts" | tr '\n' ' ')" = "$want" ] ||
    fail "herdr/layouts does not hold default.json, gym.json, gym.svg, hive.json, hive.svg, showcase.json, vibe.json and vibe.svg alone: $(ls -A "$ROOT/herdr/layouts" | tr '\n' ' ')"
  rm -rf "$REPO/herdr/layouts"
  cp -R "$ROOT/herdr/layouts" "$REPO/herdr/layouts"
  "$E" install >/dev/null || fail "install exited non-zero"
  [ "$(ls -A "$APP/layouts" | tr '\n' ' ')" = "$want" ] ||
    fail "install did not leave default.json, gym.json, gym.svg, hive.json, hive.svg, showcase.json, vibe.json and vibe.svg alone in Herdr's layouts: $(ls -A "$APP/layouts" | tr '\n' ' ')"
  out=$("$E" status 2>&1)
  for f in $want; do
    is_link_to "$APP/layouts/$f" "$REPO/herdr/layouts/$f" || fail "layouts/$f is not linked"
    grep -qx "  linked     layouts/$f" <<<"$out" || fail "status does not list layouts/$f as linked: $out"
  done
}

# A machine installed before the showcase, with default alone, gets its link
# from the next update, as it would any new layout, and keeps default's.
case_update_links_the_showcase() {
  local out
  [ -f "$ROOT/herdr/layouts/showcase.json" ] || { fail "there is no herdr/layouts/showcase.json"; return; }
  rm -rf "$REPO/herdr/layouts"
  mkdir "$REPO/herdr/layouts"
  cp "$ROOT/herdr/layouts/default.json" "$REPO/herdr/layouts/default.json"
  "$E" install >/dev/null || fail "install exited non-zero"
  [ ! -e "$APP/layouts/showcase.json" ] || fail "install linked a showcase the repo did not hold yet"
  # What the update brings.
  cp "$ROOT/herdr/layouts/showcase.json" "$REPO/herdr/layouts/showcase.json"
  out=$("$E" update --no-pull 2>&1) || fail "update exited non-zero: $out"
  is_link_to "$APP/layouts/showcase.json" "$REPO/herdr/layouts/showcase.json" || fail "update did not link the showcase layout: $out"
  case $out in *"  linked   layouts/showcase.json"*) ;; *) fail "update did not say it linked layouts/showcase.json: $out" ;; esac
  is_link_to "$APP/layouts/default.json" "$REPO/herdr/layouts/default.json" || fail "update left default unlinked: $out"
}

# A layout's picture, the .svg its "preview" names, is beside it in
# herdr/layouts, where Herdr looks for it, and is linked as the layout is:
# by install, listed by status, and its link removed by update once the file
# is gone. A file there that is neither a layout nor a picture is not linked.
case_install_links_a_layouts_picture() {
  stub_core
  echo '<svg xmlns="http://www.w3.org/2000/svg"/>' > "$REPO/herdr/layouts/test.svg"
  echo notes > "$REPO/herdr/layouts/notes.txt"
  out=$("$E" install) || fail "install exited non-zero: $out"
  is_link_to "$APP/layouts/test.svg" "$REPO/herdr/layouts/test.svg" || fail "the layout's picture is not linked"
  case $out in *"  linked   layouts/test.svg"*) ;; *) fail "install did not say it linked the picture: $out" ;; esac
  [ ! -e "$APP/layouts/notes.txt" ] && [ ! -L "$APP/layouts/notes.txt" ] ||
    fail "install linked a file that is neither .json nor .svg"
  [ "$(ls -A "$APP/layouts" | tr '\n' ' ')" = 'default.json test.json test.svg ' ] ||
    fail "install did not leave the two layouts and the picture alone in Herdr's layouts: $(ls -A "$APP/layouts" | tr '\n' ' ')"
  out=$("$E" status) || fail "status exited non-zero with the picture linked: $out"
  case $out in *"  linked     layouts/test.svg"*) ;; *) fail "status did not list the picture as linked: $out" ;; esac
  case $out in *notes.txt*) fail "status listed a file that is neither .json nor .svg: $out" ;; esac
  rm "$REPO/herdr/layouts/test.svg"
  out=$("$E" update --no-pull) || fail "update exited non-zero: $out"
  [ ! -L "$APP/layouts/test.svg" ] && [ ! -e "$APP/layouts/test.svg" ] ||
    fail "the picture's link is still there once the file is gone"
  case $out in *"  removed  layouts/test.svg (no longer in the repo)"*) ;;
    *) fail "update did not say it removed the picture's link: $out" ;; esac
  is_link_to "$APP/layouts/test.json" "$REPO/herdr/layouts/test.json" || fail "update removed the link of a layout that is still there"
  out=$("$E" status) || fail "status exited non-zero once the picture was gone: $out"
  case $out in *layouts/test.svg*) fail "status still lists the picture once it is gone: $out" ;; esac
}

# --- leaving layouts out ----------------------------------------------------

# ocnus's own layouts in the case's repo, in place of its default and test:
# default, gym and hive with their pictures, showcase, and vibe with its picture.
ship_layouts() {
  rm -rf "$REPO/herdr/layouts"
  cp -R "$ROOT/herdr/layouts" "$REPO/herdr/layouts"
}

# Fail unless Herdr's layouts folder holds no link and no file named $1.
not_in_herdr() {
  [ ! -e "$APP/layouts/$1" ] && [ ! -L "$APP/layouts/$1" ] || fail "$2: layouts/$1 is in Herdr's layouts folder"
}

# The layouts the settings file leaves out, as jq gives them.
layouts_off() { jq -c '.layouts.off' "$HOME/.config/ocnus/settings.json" 2>&1; }

# What Herdr's layouts folder holds, a line each: the name, and where a link
# points.
herdr_layouts() {
  local f
  for f in "$APP"/layouts/*; do
    [ -e "$f" ] || [ -L "$f" ] || continue
    printf '%s %s\n' "${f##*/}" "$(readlink "$f" || true)"
  done
}

# install --leave-out vibe links default, gym, hive and showcase, and neither vibe's
# layout nor its picture. --leave-out none links them again.
case_install_leaves_a_layout_out() {
  local out f
  ship_layouts
  out=$("$E" install --leave-out vibe < /dev/null 2>&1) || fail "install --leave-out vibe exited non-zero: $out"
  for f in default.json gym.json gym.svg hive.json hive.svg showcase.json; do
    is_link_to "$APP/layouts/$f" "$REPO/herdr/layouts/$f" || fail "install --leave-out vibe did not link layouts/$f: $out"
  done
  not_in_herdr vibe.json "install --leave-out vibe"
  not_in_herdr vibe.svg "install --leave-out vibe"
  case $out in *"  left out vibe"*) ;; *) fail "install --leave-out vibe did not say vibe is left out: $out" ;; esac
  out=$("$E" install --leave-out none < /dev/null 2>&1) || fail "install --leave-out none exited non-zero: $out"
  for f in default.json gym.json gym.svg hive.json hive.svg showcase.json vibe.json vibe.svg; do
    is_link_to "$APP/layouts/$f" "$REPO/herdr/layouts/$f" || fail "install --leave-out none did not link layouts/$f: $out"
  done
  case $out in *"  linked   layouts/vibe.json"*"  linked   layouts/vibe.svg"*) ;;
    *) fail "install --leave-out none did not say it linked vibe and its picture: $out" ;; esac
  case $out in *"left out"*) fail "install --leave-out none said a layout is left out: $out" ;; esac
  [ "$(layouts_off)" = '[]' ] || fail "install --leave-out none did not keep no layout left out: $(layouts_off)"
}

# With vibe linked and showing, install --leave-out vibe removes both its
# links, saying why, and switches Herdr to default, since switching back to
# vibe would fail with its file gone.
case_install_leave_out_removes_a_linked_layout() {
  local out
  ship_layouts
  "$E" install < /dev/null >/dev/null || fail "install exited non-zero"
  is_link_to "$APP/layouts/vibe.json" "$REPO/herdr/layouts/vibe.json" || fail "install did not link vibe to start from"
  sed 's/"layout": "test"/"layout": "vibe"/' "$TMP/bin/herdr-app" > "$TMP/herdr-app"
  stand_in "$TMP/bin/herdr-app" < "$TMP/herdr-app"
  : > "$TMP/herdr-calls.log"
  out=$("$E" install --leave-out vibe < /dev/null 2>&1) || fail "install --leave-out vibe exited non-zero: $out"
  not_in_herdr vibe.json "install --leave-out vibe, with vibe linked"
  not_in_herdr vibe.svg "install --leave-out vibe, with vibe linked"
  case $out in *"  removed  layouts/vibe.json (left out"*"  removed  layouts/vibe.svg (left out"*) ;;
    *) fail "install --leave-out vibe did not say it removed vibe and its picture: $out" ;; esac
  is_link_to "$APP/layouts/showcase.json" "$REPO/herdr/layouts/showcase.json" || fail "install --leave-out vibe removed showcase"
  grep -qxF 'do layout.switch {"name":"default"}' "$TMP/herdr-calls.log" ||
    fail "install did not switch Herdr to default from vibe: $(cat "$TMP/herdr-calls.log")"
  ! grep -qF 'layout.switch {"name":"vibe"}' "$TMP/herdr-calls.log" ||
    fail "install switched Herdr back to vibe, which it left out: $(cat "$TMP/herdr-calls.log")"
  case $out in *"switched Herdr to default"*) ;; *) fail "install did not say it switched Herdr to default: $out" ;; esac
}

# The choice is kept in settings.json as the layouts left out. install with
# no flag keeps it as it is, as update does, and neither links vibe again,
# while a layout that comes later, which the choice does not name, is linked.
case_the_layouts_left_out_are_kept() {
  local out
  ship_layouts
  "$E" install --leave-out vibe < /dev/null >/dev/null || fail "install --leave-out vibe exited non-zero"
  [ "$(layouts_off)" = '["vibe"]' ] || fail "settings.json does not keep vibe as left out: $(layouts_off)"
  jq -e '.profiles.build.model == "opus"' "$HOME/.config/ocnus/settings.json" >/dev/null ||
    fail "the settings file kept no profiles: $(cat "$HOME/.config/ocnus/settings.json")"
  out=$("$E" install < /dev/null 2>&1) || fail "install with no flag exited non-zero: $out"
  [ "$(layouts_off)" = '["vibe"]' ] || fail "install with no flag changed the layouts left out: $(layouts_off)"
  not_in_herdr vibe.json "install with no flag"
  not_in_herdr vibe.svg "install with no flag"
  case $out in *"  left out vibe"*) ;; *) fail "install with no flag did not say vibe is left out: $out" ;; esac
  out=$("$E" update --no-pull 2>&1) || fail "update exited non-zero: $out"
  not_in_herdr vibe.json "update"
  not_in_herdr vibe.svg "update"
  [ "$(layouts_off)" = '["vibe"]' ] || fail "update changed the layouts left out: $(layouts_off)"
  # What a later update brings.
  echo '{}' > "$REPO/herdr/layouts/later.json"
  out=$("$E" update --no-pull 2>&1) || fail "update exited non-zero with a new layout: $out"
  is_link_to "$APP/layouts/later.json" "$REPO/herdr/layouts/later.json" || fail "update did not link a new layout: $out"
  not_in_herdr vibe.json "update with a new layout"
  # Two at once, named in any order, and once each, are kept in the order of
  # their names.
  out=$("$E" install --leave-out vibe,showcase,vibe < /dev/null 2>&1) || fail "install --leave-out vibe,showcase,vibe exited non-zero: $out"
  [ "$(layouts_off)" = '["showcase","vibe"]' ] || fail "settings.json does not keep showcase and vibe as left out: $(layouts_off)"
  not_in_herdr showcase.json "install --leave-out vibe,showcase,vibe"
  not_in_herdr vibe.json "install --leave-out vibe,showcase,vibe"
  is_link_to "$APP/layouts/later.json" "$REPO/herdr/layouts/later.json" || fail "install --leave-out vibe,showcase,vibe removed a layout it did not name"
  case $out in *"  left out showcase and vibe,"*) ;; *) fail "install did not say showcase and vibe are left out: $out" ;; esac
  out=$("$E" update --no-pull 2>&1) || fail "update exited non-zero with two layouts left out: $out"
  not_in_herdr showcase.json "update with two layouts left out"
  not_in_herdr vibe.json "update with two layouts left out"
}

# status lists a layout left out, and its picture, as left out, and counts
# neither as a problem, with Herdr opened and before its first run.
case_status_says_a_layout_is_left_out() {
  local out
  stub_core
  ship_layouts
  "$E" install --leave-out vibe < /dev/null >/dev/null || fail "install --leave-out vibe exited non-zero"
  out=$("$E" status 2>&1) || fail "status exited non-zero with vibe left out: $out"
  grep -qx '  left out   layouts/vibe.json' <<<"$out" || fail "status did not list layouts/vibe.json as left out: $out"
  grep -qx '  left out   layouts/vibe.svg' <<<"$out" || fail "status did not list layouts/vibe.svg as left out: $out"
  grep -qx '  linked     layouts/showcase.json' <<<"$out" || fail "status did not list showcase as linked: $out"
  case $out in *missing*) fail "status said something is missing: $out" ;; esac
  case $out in *"Everything is in order."*) ;; *) fail "status did not say everything is in order: $out" ;; esac
  rm -rf "$APP"
  out=$("$E" status 2>&1) || fail "status exited non-zero before Herdr's first run: $out"
  grep -qx '  left out   layouts/vibe.json' <<<"$out" || fail "status before Herdr's first run did not list vibe as left out: $out"
  grep -qx '  waiting    layouts/showcase.json' <<<"$out" || fail "status before Herdr's first run did not list showcase as waiting: $out"
  case $out in *"waiting    layouts/vibe"*) fail "status before Herdr's first run said vibe waits: $out" ;; esac
  case $out in *"Everything is in order."*) ;; *) fail "status before Herdr's first run did not say everything is in order: $out" ;; esac
}

# --leave-out takes the layouts ocnus ships but default, or none. Anything
# else is refused, naming the layouts that can be left out, and changes
# neither the links nor the settings file. So is any other option.
case_install_refuses_a_layout_it_cannot_leave_out() {
  local out before links args
  ship_layouts
  "$E" install --leave-out showcase < /dev/null >/dev/null || fail "install --leave-out showcase exited non-zero"
  before=$(cksum < "$HOME/.config/ocnus/settings.json")
  links=$(herdr_layouts)
  while IFS= read -r args; do
    # shellcheck disable=SC2086
    if out=$("$E" install $args < /dev/null 2>&1); then fail "install $args exited zero: $out"; continue; fi
    case $out in *"gym, hive, showcase and vibe"*) ;; *) fail "install $args did not name the layouts that can be left out: $out" ;; esac
    [ "$(cksum < "$HOME/.config/ocnus/settings.json")" = "$before" ] || fail "install $args changed settings.json: $(cat "$HOME/.config/ocnus/settings.json")"
    [ "$(herdr_layouts)" = "$links" ] || fail "install $args changed the links: $(herdr_layouts)"
  done <<'EOF'
--leave-out default
--leave-out nope
--leave-out vibe,default
--leave-out vibe,nope
--leave-out vibe,
--leave-out none,vibe
--leave-out
--leave-out vibe --leave-out showcase
--bogus
EOF
  out=$("$E" install --leave-out default < /dev/null 2>&1)
  case $out in *"default"*"panels"*) ;; *) fail "install --leave-out default did not say default holds ocnus's panels: $out" ;; esac
  out=$("$E" install --leave-out nope < /dev/null 2>&1)
  case $out in *"'nope' is not a layout ocnus ships"*) ;; *) fail "install --leave-out nope did not say nope is not a layout ocnus ships: $out" ;; esac
}

# --- the checklist of layouts -----------------------------------------------

# How many times the checklist of layouts has shown in the terminal so far:
# it asks once each time it shows.
checklist_shown() {
  grep -o 'press Enter to link the ticked ones' "$TMP/terminal.raw" 2>/dev/null | wc -l | tr -d ' '
}

# The number of the layout $1 on the checklist, for the layouts in the
# case's repo: default first, then the rest in the order of their names, as
# layout_names lists them.
checklist_number() {
  local f n i=1
  if [ "$1" = default ]; then echo 1; return 0; fi
  for f in "$REPO"/herdr/layouts/*.json; do
    n=${f##*/}
    n=${n%.json}
    [ "$n" != default ] || continue
    i=$((i + 1))
    if [ "$n" = "$1" ]; then echo "$i"; return 0; fi
  done
}

# Run install in a terminal, on a machine with a name so that it asks for
# none, typing each line given into the checklist of layouts, one each time
# the checklist shows, as a person types it: typed sooner, the terminal drops
# it as it is set up (in_terminal). With the checklist not shown within ten
# seconds, the line is typed all the same, and once install has ended, none
# is: the terminal is gone, so typing would fail. Before it types the line
# for the checklist's nth showing, it notes what Herdr's layouts folder holds
# then in $TMP/layouts-at-<n>. The terminal's input then stays open until
# install has ended, or for ten seconds more, as install_answering's does.
install_ticking() {
  local n line shown=0
  machine_named test-mac
  rm -f "$TMP/terminal.raw" "$TMP/terminal.code"
  {
    for line in "$@"; do
      shown=$((shown + 1))
      n=0
      until [ "$(checklist_shown)" -ge "$shown" ] || [ -e "$TMP/terminal.code" ] || [ "$n" -ge 100 ]; do
        /bin/sleep 0.1
        n=$((n + 1))
      done
      [ ! -e "$TMP/terminal.code" ] || break
      herdr_layouts > "$TMP/layouts-at-$shown"
      printf '%s\n' "$line"
    done
    n=0
    until [ -e "$TMP/terminal.code" ] || [ "$n" -ge 100 ]; do
      /bin/sleep 0.1
      n=$((n + 1))
    done
  } | in_terminal 100 40 "$E" install
}

# In a terminal, install with no flag shows a checklist of ocnus's layouts,
# each ticked, with default always installed, and links nothing until it is
# confirmed. default's number is refused, and so is any other answer, each
# saying what the checklist takes, and the checklist shows again as it was.
# Enter links the ticked layouts, and with nothing changed, the settings file
# keeps no choice.
case_install_shows_a_checklist_of_the_layouts() {
  local l i
  stub_sleep
  ship_layouts
  install_ticking "$(checklist_number default)" nope '' || fail "install exited $? in a terminal"
  [ "$(checklist_shown)" = 3 ] || fail "the checklist did not show three times: $(cat "$TMP/terminal")"
  [ "$(grep -cE "^ +$(checklist_number default) \[x\] default \(always installed: it holds ocnus's panels\)$" "$TMP/terminal")" = 3 ] ||
    fail "the checklist did not show default ticked and always installed each time: $(cat "$TMP/terminal")"
  for l in gym hive showcase vibe; do
    [ "$(grep -cE "^ +$(checklist_number "$l") \[x\] $l$" "$TMP/terminal")" = 3 ] ||
      fail "the checklist did not show $l ticked each time: $(cat "$TMP/terminal")"
  done
  for i in 1 2 3; do
    [ ! -s "$TMP/layouts-at-$i" ] || fail "install linked a layout before the checklist was confirmed: $(cat "$TMP/layouts-at-$i")"
  done
  grep -qF "default is always installed, since it holds ocnus's panels, so it cannot be unticked." "$TMP/terminal" ||
    fail "the checklist did not refuse default's number: $(cat "$TMP/terminal")"
  grep -qF "'nope' is not a layout's number. The checklist takes a number from 1 to 5, or Enter." "$TMP/terminal" ||
    fail "the checklist did not refuse an answer that is not a number, saying what it takes: $(cat "$TMP/terminal")"
  for l in default.json gym.json gym.svg hive.json hive.svg showcase.json vibe.json vibe.svg; do
    is_link_to "$APP/layouts/$l" "$REPO/herdr/layouts/$l" || fail "the checklist confirmed did not link layouts/$l: $(cat "$TMP/terminal")"
  done
  [ "$(layouts_off)" = null ] || fail "a checklist confirmed as it showed kept a choice: $(layouts_off)"
}

# Confirming the checklist leaves out the layouts unticked, as --leave-out
# does: with vibe linked by an install before, unticking it removes the
# links of vibe and its picture, and the settings file keeps vibe as left
# out.
case_the_checklist_leaves_out_what_is_unticked() {
  local vibe l
  stub_sleep
  ship_layouts
  "$E" install < /dev/null >/dev/null || fail "install exited non-zero"
  is_link_to "$APP/layouts/vibe.json" "$REPO/herdr/layouts/vibe.json" || fail "install did not link vibe to start from"
  is_link_to "$APP/layouts/vibe.svg" "$REPO/herdr/layouts/vibe.svg" || fail "install did not link vibe's picture to start from"
  vibe=$(checklist_number vibe)
  install_ticking "$vibe" '' || fail "install exited $? in a terminal"
  grep -qE "^ +$vibe \[ \] vibe$" "$TMP/terminal" || fail "the checklist did not show vibe unticked once its number was typed: $(cat "$TMP/terminal")"
  not_in_herdr vibe.json "the checklist with vibe unticked"
  not_in_herdr vibe.svg "the checklist with vibe unticked"
  for l in default.json showcase.json; do
    is_link_to "$APP/layouts/$l" "$REPO/herdr/layouts/$l" || fail "the checklist with vibe unticked did not link layouts/$l"
  done
  [ "$(layouts_off)" = '["vibe"]' ] || fail "the checklist with vibe unticked did not keep vibe as left out: $(layouts_off)"
}

# Run again, install shows the checklist with the kept choice: vibe, left
# out, is unticked. Ticking it links vibe and its picture again, and the
# settings file leaves no layout out.
case_the_checklist_shows_the_kept_choice() {
  local vibe got
  stub_sleep
  ship_layouts
  "$E" install --leave-out vibe < /dev/null >/dev/null || fail "install --leave-out vibe exited non-zero"
  vibe=$(checklist_number vibe)
  install_ticking "$vibe" '' || fail "install exited $? in a terminal"
  got=$(grep -E "^ +$vibe \[[ x]\] vibe$" "$TMP/terminal" | sed 's/^ *//' | tr '\n' '|')
  [ "$got" = "$vibe [ ] vibe|$vibe [x] vibe|" ] ||
    fail "the checklist did not show vibe unticked, then ticked once its number was typed: $(cat "$TMP/terminal")"
  [ "$(grep -cE "^ +$(checklist_number showcase) \[x\] showcase$" "$TMP/terminal")" = 2 ] ||
    fail "the checklist did not show showcase ticked each time: $(cat "$TMP/terminal")"
  is_link_to "$APP/layouts/vibe.json" "$REPO/herdr/layouts/vibe.json" || fail "ticking vibe did not link it again"
  is_link_to "$APP/layouts/vibe.svg" "$REPO/herdr/layouts/vibe.svg" || fail "ticking vibe did not link its picture again"
  [ "$(layouts_off)" = '[]' ] || fail "ticking vibe did not keep no layout left out: $(layouts_off)"
}

# The banner mod is linked as every mod is, its folder whole, so the GIFs it
# draws are where image() reads them, in Herdr's own folder under
# mods/ocnus-banner. On a machine installed before the mod, update links it
# and says so, and install links it too, and says so. Both GIFs read through
# the link as the mod's own, which README.md shows too, and status lists the
# mod as linked.
case_install_and_update_link_the_banner_mod() {
  local out gif
  [ -f "$ROOT/herdr/mods/ocnus-banner/mod.json" ] || { fail "there is no herdr/mods/ocnus-banner/mod.json"; return; }
  "$E" install >/dev/null || fail "install exited non-zero"
  [ ! -e "$APP/mods/ocnus-banner" ] && [ ! -L "$APP/mods/ocnus-banner" ] ||
    fail "install linked a banner mod the repo did not hold yet"
  # What the update brings.
  cp -R "$ROOT/herdr/mods/ocnus-banner" "$REPO/herdr/mods/ocnus-banner"
  out=$("$E" update --no-pull 2>&1) || fail "update exited non-zero: $out"
  is_link_to "$APP/mods/ocnus-banner" "$REPO/herdr/mods/ocnus-banner" || fail "update did not link the banner mod: $out"
  case $out in *"  linked   mods/ocnus-banner"*) ;; *) fail "update did not say it linked mods/ocnus-banner: $out" ;; esac
  rm "$APP/mods/ocnus-banner"
  out=$("$E" install 2>&1) || fail "install exited non-zero: $out"
  is_link_to "$APP/mods/ocnus-banner" "$REPO/herdr/mods/ocnus-banner" || fail "install did not link the banner mod: $out"
  case $out in *"  linked   mods/ocnus-banner"*) ;; *) fail "install did not say it linked mods/ocnus-banner: $out" ;; esac
  for gif in banner-dark.gif banner-light.gif; do
    cmp -s "$APP/mods/ocnus-banner/$gif" "$ROOT/herdr/mods/ocnus-banner/$gif" ||
      fail "mods/ocnus-banner/$gif in Herdr's folder does not read through the link as herdr/mods/ocnus-banner/$gif"
  done
  out=$("$E" status 2>&1)
  grep -qx '  linked     mods/ocnus-banner' <<<"$out" || fail "status does not list mods/ocnus-banner as linked: $out"
}

# install ends by telling the human to switch Herdr to default, and that
# ctrl-shift-l does it from Herdr's own layout, which has no Layout dropdown,
# whether Herdr is running or not.
case_install_says_to_pick_default() {
  local out last
  : >"$TMP/herdr-closed"
  out=$("$E" install) || fail "install exited non-zero with Herdr closed"
  case $out in *"the Herdr app is not open"*) ;; *) fail "install did not see Herdr closed: $out" ;; esac
  last=$(printf '%s\n' "$out" | tail -n 1)
  case $last in *"the default layout"*ctrl-shift-l*"Herdr's own layout"*) ;;
    *) fail "install's last line with Herdr closed does not say to pick default, with ctrl-shift-l from Herdr's own layout: $last" ;; esac
  rm "$TMP/herdr-closed"
  out=$("$E" install) || fail "install exited non-zero with Herdr running"
  case $out in *"refreshed Herdr"*) ;; *) fail "install did not see Herdr running: $out" ;; esac
  last=$(printf '%s\n' "$out" | tail -n 1)
  case $last in *"the default layout"*ctrl-shift-l*"Herdr's own layout"*) ;;
    *) fail "install's last line with Herdr running does not say to pick default, with ctrl-shift-l from Herdr's own layout: $last" ;; esac
}

# The docs describe ocnus's layouts, default, gym, hive, showcase and vibe:
# nothing says ocnus has one layout or three, and nothing names the test
# layout, which is gone. guide/setting-up/layouts.md says ocnus ships five
# and shows gym and hive in its checklist, and hive's docs file says it is a copy of
# vibe.
# The set-up steps of guide/setting-up/install.md send the human to default.
# herdr/README.md's What's here has a row for each layout, which links to its
# docs file: the showcase's says it places every mod, and vibe's names what
# its columns hold: the Ocnus spaces panel, and the places for the card
# list, Brainstorm and Needs you, under the banner strip, which holds the
# settings button. Since the strip, no docs file says a layout has no
# settings button. A phrase may wrap onto the next line, so each file is read
# as one.
case_readmes_name_the_layouts() {
  local f row want text l
  : >"$TMP/wrong-layouts"
  : >"$TMP/no-button"
  for f in $(docs_files); do
    tr '\n' ' ' <"$ROOT/$f" |
      grep -o -i -E '.{0,30}(test\.json|`test` +layout|a +layout +\(a +whole-window|the +layout +we +own|its +own +mods +and +layout([^s]|$)|three +(herdr +)?layouts|three +of +ocnus.s +layouts|other +two +layouts).{0,30}' |
      sed "s#^#$f: #" >>"$TMP/wrong-layouts"
    tr '\n' ' ' <"$ROOT/$f" | grep -o -i -E '.{0,40}no +settings +button.{0,30}' | sed "s#^#$f: #" >>"$TMP/no-button"
  done
  [ ! -s "$TMP/wrong-layouts" ] ||
    fail "these passages name the test layout, or say ocnus has one layout or three:"$'\n'"$(cat "$TMP/wrong-layouts")"
  [ ! -s "$TMP/no-button" ] ||
    fail "these passages say a layout has no settings button, though vibe's banner strip holds one:"$'\n'"$(cat "$TMP/no-button")"
  grep -qF '| [`layouts/showcase.json`](guide/layouts/showcase.md) |' "$ROOT/herdr/README.md" ||
    fail "herdr/README.md's What's here has no row for layouts/showcase.json that links to its docs file"
  text=$(tr '\n' ' ' <"$ROOT/herdr/guide/layouts/showcase.md")
  case $text in *'every mod'*) ;; *) fail "herdr/guide/layouts/showcase.md does not say it places every mod" ;; esac
  text=$(tr '\n' ' ' <"$ROOT/herdr/guide/layouts/hive.md")
  case $text in *'copy of `vibe`'*) ;; *) fail "herdr/guide/layouts/hive.md does not say it is a copy of vibe" ;; esac
  text=$(tr '\n' ' ' <"$ROOT/guide/setting-up/layouts.md")
  case $text in *'ships five Herdr layouts'*) ;; *) fail "guide/setting-up/layouts.md does not say ocnus ships five layouts" ;; esac
  for l in gym hive; do
    grep -qE "^ +[0-9]+ \\[x\\] $l\$" "$ROOT/guide/setting-up/layouts.md" ||
      fail "guide/setting-up/layouts.md's checklist does not show $l"
  done
  # No pipe: grep -q stops at its match, and under pipefail the cut pipe fails the case.
  grep -qF '`default`' "$ROOT/guide/setting-up/install.md" ||
    fail "guide/setting-up/install.md does not name the default layout"
  # A row of a table is one line.
  row=$(awk '/^## / { on = ($0 == "## What'"'"'s here") } on' "$ROOT/herdr/README.md" |
    grep -F '| [`layouts/vibe.json`](guide/layouts/vibe.md) |')
  [ "$(printf '%s' "$row" | grep -c '')" = 1 ] ||
    { fail "herdr/README.md's What's here does not have one row for layouts/vibe.json that links to its docs file: $row"; return; }
  text=$(tr '\n' ' ' <"$ROOT/herdr/guide/layouts/vibe.md")
  for want in 'Ocnus spaces panel' 'card list' 'Brainstorm' 'Needs you' 'banner strip' 'settings button'; do
    case $text in *"$want"*) ;; *) fail "herdr/guide/layouts/vibe.md does not name $want" ;; esac
  done
}

# The value of the attribute $2 in the tag $1, or nothing when the tag has none.
tag_attr() { printf '%s\n' "$1" | sed -n "s/.*[[:space:]]$2=\"\([^\"]*\)\".*/\1/p"; }

# How many frames the GIF $1 holds, counted from its own blocks: the header,
# the screen descriptor and its colour table, then extensions and images, each
# ending in a run of sub-blocks, up to the trailer. For a file that is not a
# whole GIF89a, why it is not.
gif_frames() {
  od -An -v -tu1 "$1" | awk '
    { for (i = 1; i <= NF; i++) b[n++] = $i + 0 }
    END {
      if (b[0] " " b[1] " " b[2] " " b[3] " " b[4] " " b[5] != "71 73 70 56 57 97") {
        print "it does not start with GIF89a"
        exit
      }
      p = 13
      if (b[10] >= 128) p += 3 * 2 ^ (b[10] % 8 + 1)
      while (p < n && b[p] != 59) {
        if (b[p] == 33) p += 2
        else if (b[p] == 44) {
          frames++
          flags = b[p + 9]
          p += 10
          if (flags >= 128) p += 3 * 2 ^ (flags % 8 + 1)
          p++
        } else break
        while (p < n && b[p] > 0) p += b[p] + 1
        p++
      }
      if (p != n - 1 || b[p] != 59) {
        print "its blocks stop making sense at byte " p " of " n
        exit
      }
      print frames + 0
    }'
}

# README.md opens with the banner of Ocnus and his donkey, above its title and
# everything else: a <picture> whose <source>s give GitHub the dark GIF for a
# reader on a dark theme and the light GIF for one on a light theme, each the
# Ocnus banner mod's own, in herdr/mods/ocnus-banner/, the repo's one copy of
# it. Their paths are relative, so GitHub shows the GIFs of the branch it is
# showing. npmjs.com shows the README too, so the <img>, which is what is
# left where the <source>s are dropped, names the light GIF in the mod's
# folder by where GitHub serves it from main. The banner moves, so each GIF
# has more than one frame. The <img>'s alt text is what a screen reader gets
# of the banner, and a reader whose images do not load.
case_readme_opens_with_the_banner() {
  local readme=$ROOT/README.md top tags names theme tag gif frames img repo want
  grep -qx '# ocnus' "$readme" || { fail "README.md has no '# ocnus' title"; return; }
  # All that is above the title, as one line, then its tags, a line each.
  top=$(awk '$0 == "# ocnus" { exit } { print }' "$readme" | tr '\n' ' ')
  tags=$(printf '%s\n' "$top" | grep -o '<[^>]*>')
  names=$(printf '%s\n' "$tags" | sed 's/^<\([^[:space:]>]*\).*/\1/' | tr '\n' ' ' | sed 's/ $//')
  [ "$names" = 'p picture source source img /picture /p' ] ||
    fail "README.md does not open with the banner, a <picture> of two <source>s and an <img> inside a <p>: the tags above its title are '$names'"
  [ -z "$(printf '%s\n' "$top" | sed 's/<[^>]*>//g' | tr -d '[:space:]')" ] ||
    fail "README.md has more than the banner above its title: $top"

  for theme in dark light; do
    tag=$(printf '%s\n' "$tags" | grep '^<source ' | grep -F "media=\"(prefers-color-scheme: $theme)\"")
    [ "$(tag_attr "$tag" srcset)" = "herdr/mods/ocnus-banner/banner-$theme.gif" ] ||
      fail "README.md's banner does not give a reader on a $theme theme herdr/mods/ocnus-banner/banner-$theme.gif, in one <source> of its own: $(printf '%s\n' "$tags" | grep '^<source ' | tr '\n' ' ')"
    gif=$ROOT/herdr/mods/ocnus-banner/banner-$theme.gif
    [ -f "$gif" ] || { fail "there is no herdr/mods/ocnus-banner/banner-$theme.gif"; continue; }
    frames=$(gif_frames "$gif")
    case $frames in
      '' | *[!0-9]*) fail "herdr/mods/ocnus-banner/banner-$theme.gif is not a whole GIF: $frames" ;;
      0 | 1) fail "herdr/mods/ocnus-banner/banner-$theme.gif does not move: it has no second frame" ;;
    esac
  done

  img=$(printf '%s\n' "$tags" | grep '^<img ')
  [ -n "$(tag_attr "$img" alt | tr -d '[:space:]')" ] ||
    fail "README.md's banner has no alt text to say what it shows: $img"
  repo=$(jq -r '.repository.url' "$ROOT/package.json")
  repo=${repo#git+}
  repo=${repo%.git}
  case $repo in
    https://github.com/*/*) ;;
    *) fail "package.json's repository is not a repo on GitHub: $repo"; return ;;
  esac
  want=https://raw.githubusercontent.com/${repo#https://github.com/}/main/herdr/mods/ocnus-banner/banner-light.gif
  [ "$(tag_attr "$img" src)" = "$want" ] ||
    fail "README.md's banner <img> does not name the light GIF in the mod's folder by where GitHub serves it from main, $want, which npmjs.com needs: $img"
}

# The default layout places the names mod, which runs only while a layout
# places it: once, as a block in the tab bar's row beside agent-settings, as
# small as a block can be, since it draws nothing. Only a layout places it.
case_default_layout_places_names() {
  jq -e '
    def nodes: ., (.children[]? | nodes);
    [nodes | select(.content.mod? == "names")] as $ours
    | ($ours | length) == 1
      and ($ours[0] | .id == "names" and .type == "block" and (.hidden | not) and .size.px == 1)
      and ([nodes | select(.type == "row" and ([.children[]? | .content.mod] | index(["agent-settings", "names"])))] | length) == 1' \
    "$ROOT/herdr/layouts/default.json" >/dev/null ||
    fail "default.json does not place the names mod once, in a 1px block beside agent-settings"
  jq -e '.place == "none"' "$ROOT/herdr/mods/names/mod.json" >/dev/null 2>&1 ||
    fail "herdr/mods/names/mod.json is not placed by the layouts alone: $(cat "$ROOT/herdr/mods/names/mod.json" 2>&1)"
  [ -f "$ROOT/herdr/mods/names/main.js" ] || fail "there is no herdr/mods/names/main.js"
}

# --- the showcase layout ----------------------------------------------------

# jq's `shown`: the blocks of a layout that show as it opens, those not
# hidden, under no hidden node, and not under a child of a stack other than
# its active one. A floating block is none of them: it covers what is under
# it, and may peek from its edge.
SHOWN_JQ='
  def shown_from($on):
    ($on and (.hidden | not)) as $on
    | if .type == "block" then select($on)
      elif .type == "stack" then .active as $active | .children[]? | shown_from($on and .id == $active)
      else .children[]? | shown_from($on)
      end;
  def shown: shown_from(true);'

# What the showcase layout of the herdr folder $1 leaves out: each folder
# under $1/mods that holds a mod.json, which is what is_linkable in
# cli/lib/links.sh links, and is not the mod of exactly one shown block of
# $1/layouts/showcase.json. Prints one message that names each such mod and
# says to add a block for it, or nothing when there is none.
showcase_misses() {
  local m placed missing='' why=''
  placed=$(jq -r "$SHOWN_JQ"' [shown | .content.mod? | strings] | group_by(.) | map(select(length == 1) | .[0]) | .[]' \
    "$1/layouts/showcase.json" 2>&1) || { why=", which could not be read ($placed),"; placed=; }
  for m in "$1"/mods/*/; do
    m=${m%/}
    [ -f "$m/mod.json" ] || continue
    grep -qxF "${m##*/}" <<<"$placed" || missing="$missing${missing:+, }${m##*/}"
  done
  [ -z "$missing" ] ||
    printf '%s\n' "herdr/layouts/showcase.json$why does not show these mods, which ocnus install links, each in a block of its own: $missing. Add a block for each to herdr/layouts/showcase.json, one that shows as the layout opens: not hidden, under no hidden node, not behind another child of a stack, and the only one for its mod."
}

# The showcase places every mod ocnus install links, each in a block of its
# own that shows as the layout opens, so a card that adds a mod has to add it
# there too. $1 is the herdr folder to look at: the repo's own when the case
# runs, and a copy when case_showcase_names_a_mod_it_does_not_place runs it.
case_showcase_places_every_mod() {
  local out
  out=$(showcase_misses "${1:-$ROOT/herdr}")
  [ -z "$out" ] || fail "$out"
}

# The mods showcase_misses names in its message $1, sorted, a line each.
showcase_named() {
  sed -n 's/.* each in a block of its own: \(.*\)\. Add a block for each to .*/\1/p' <<<"$1" | tr ',' '\n' | tr -d ' ' | sort
}

# showcase_misses on the copy of herdr in $TMP/herdr, once its showcase is
# $TMP/showcase.json changed by the jq program $2: fails unless it names the
# mods $1, each followed by a space, and no other.
showcase_names_with() {
  local out
  jq "$2" "$TMP/showcase.json" >"$TMP/herdr/layouts/showcase.json" || { fail "could not change the copy with: $2"; return; }
  out=$(showcase_misses "$TMP/herdr")
  [ "$(showcase_named "$out" | tr '\n' ' ')" = "$1" ] ||
    fail "with the copy changed by $2, showcase_misses does not name ${1:-no mod}, and only that: $out"
}

# showcase_misses names each mod the showcase does not show: one it does not
# place, one whose block is hidden or under a hidden node, one behind a
# stack's other child, and one placed twice. It does not name a folder with
# no mod.json, which install does not link, nor a mod in a stack's active
# child. Its one message says to add a block to herdr/layouts/showcase.json,
# and case_showcase_places_every_mod fails with it. It runs on a copy of herdr in
# the case's own folder, its showcase changed in one place at a time.
case_showcase_names_a_mod_it_does_not_place() {
  local h=$TMP/herdr out got
  [ -f "$ROOT/herdr/layouts/showcase.json" ] || { fail "there is no herdr/layouts/showcase.json"; return; }
  mkdir "$h"
  cp -R "$ROOT/herdr/mods" "$ROOT/herdr/layouts" "$h/"
  cp "$h/layouts/showcase.json" "$TMP/showcase.json"
  out=$(showcase_misses "$h")
  [ -z "$out" ] || { fail "the copy of herdr misses a mod before it is changed: $out"; return; }

  mkdir "$h/mods/made-up-mod" "$h/mods/no-mod-json"
  echo x >"$h/mods/made-up-mod/main.js"
  echo '{}' >"$h/mods/made-up-mod/mod.json"
  echo '{}' >"$h/mods/no-mod-json/jsconfig.json"
  out=$(showcase_misses "$h")
  [ "$(showcase_named "$out")" = made-up-mod ] ||
    fail "showcase_misses does not name the made-up mod alone, the folder with no mod.json left out: $out"
  case $out in *'Add a block for each to herdr/layouts/showcase.json'*) ;;
    *) fail "showcase_misses does not say to add a block to herdr/layouts/showcase.json: $out" ;; esac
  [ "$(wc -l <<<"$out" | tr -d ' ')" = 1 ] || fail "showcase_misses printed more than one message: $out"
  got=$(case_name=case_showcase_places_every_mod; case_showcase_places_every_mod "$h")
  [ "$got" = "FAIL: case_showcase_places_every_mod: $out" ] ||
    fail "case_showcase_places_every_mod does not fail with what showcase_misses prints: $got"
  rm -rf "$h/mods/made-up-mod"

  # The cpu mod's block hidden, then under a hidden node.
  showcase_names_with 'cpu ' 'walk(if type == "object" and .content.mod? == "cpu" then . + {hidden: true} else . end)'
  showcase_names_with 'cpu ' 'walk(if type == "object" and .content.mod? == "cpu"
    then {id: "cpu-hider", type: "column", hidden: true, children: [.]} else . end)'
  # The memory mod's block behind a stack's active child, then the active one.
  showcase_names_with 'memory ' 'walk(if type == "object" and .content.mod? == "memory"
    then {id: "memory-stack", type: "stack", active: "memory-front",
      children: [{id: "memory-front", type: "block", content: {mod: "files"}}, .]} else . end)'
  showcase_names_with '' 'walk(if type == "object" and .content.mod? == "memory"
    then {id: "memory-stack", type: "stack", active: "memory",
      children: [{id: "memory-back", type: "block", content: {mod: "files"}}, .]} else . end)'
  # The cpu mod placed twice, in two shown blocks.
  showcase_names_with 'cpu ' 'walk(if type == "object" and (.children | type) == "array" and any(.children[]; .content.mod? == "cpu")
    then .children += [.children[] | select(.content.mod? == "cpu") | .id = "cpu-again"] else . end)'
}

# The showcase is default's look with ocnus's mods themselves on it, each
# running on this machine's data: no block gives one of ocnus's mods props,
# but names its note. Herdr's tabs are on it, and a block of the active tab,
# where a card's Open shows its tab. The Layout dropdown is on it, to go back
# by. Each node has an id of its own, and each mod it names is ocnus's, with
# a mod.json, or one of Herdr's that default places. The sidebar keeps its id
# and default's width, so ocnus's lists, which find it by its id and draw a
# rail when it is narrow, draw what they draw on default.
case_showcase_layout_shows_the_mods_working() {
  local layout=$ROOT/herdr/layouts/showcase.json default=$ROOT/herdr/layouts/default.json out m props
  [ -f "$layout" ] || { fail "there is no herdr/layouts/showcase.json"; return; }
  jq -e 'type == "object"' "$layout" >/dev/null 2>&1 ||
    { fail "herdr/layouts/showcase.json is not a layout: $(jq -c . "$layout" 2>&1 | head -c 300)"; return; }
  jq -n -e --slurpfile s "$layout" --slurpfile d "$default" '
    [$s[0], $d[0]] | map({id, type, background, terminal_padding, divider, titlebar, traffic_lights}) | .[0] == .[1]' >/dev/null ||
    fail "herdr/layouts/showcase.json's root does not look as default.json's does"
  ! jq -e 'has("cloned_from")' "$layout" >/dev/null || fail "herdr/layouts/showcase.json says it is a clone Herdr made"

  out=$(jq -r 'def nodes: ., ((.children[]?, .floating[]?) | nodes);
    [nodes | .id] as $ids
    | ([$ids[] | select(type != "string")] | length) as $none
    | ([$ids[] | strings] | group_by(.) | map(select(length > 1) | .[0])) as $twice
    | (if $none > 0 then ["\($none) with no id"] else [] end) + $twice | join(", ")' "$layout")
  [ -z "$out" ] || fail "herdr/layouts/showcase.json does not give each node an id of its own: $out"

  for m in $(jq -r '[.. | objects | .mod? | strings] | unique | .[]' "$layout"); do
    [ -f "$ROOT/herdr/mods/$m/mod.json" ] || grep -qxF "$m" <<<"$(jq -r '.. | objects | .mod? | strings' "$default")" ||
      fail "herdr/layouts/showcase.json names the mod $m, which is neither ocnus's nor one of Herdr's that default.json places"
  done

  while IFS=$'\t' read -r m props; do
    [ -f "$ROOT/herdr/mods/$m/mod.json" ] || continue
    [ "$m" = names ] && [ "$props" = '{"note":true}' ] && continue
    fail "herdr/layouts/showcase.json gives the $m mod the props $props, though only names is given one, its note"
  done <<<"$(jq -r '.. | objects | select(.content.props? != null) | [.content.mod // "", (.content.props | tojson)] | @tsv' "$layout")"

  jq -e "$SHOWN_JQ"' [shown | select(.content.mod? == "tabs")] | length == 1' "$layout" >/dev/null ||
    fail "herdr/layouts/showcase.json does not place Herdr's tabs once, in a shown block"
  jq -e "$SHOWN_JQ"' [shown | select(.content.tab? == "active")] | length == 1' "$layout" >/dev/null ||
    fail "herdr/layouts/showcase.json has no shown block of the active tab, where a card's Open shows its tab"
  jq -e "$SHOWN_JQ"' [shown | select(.content.mod? == "layout-switch")] | length == 1' "$layout" >/dev/null ||
    fail "herdr/layouts/showcase.json does not place the Layout dropdown once, in a shown block"

  jq -n -e --slurpfile s "$layout" --slurpfile d "$default" '
    [$s[0] | .. | objects | select(.id? == "sidebar")] as $side
    | ($side | length) == 1 and $side[0].type == "column"
      and $side[0].size == ([$d[0] | .. | objects | select(.id? == "sidebar")][0].size)
      and ([$side[0] | .. | objects | .content.mod? | strings] | contains(["ocnus-spaces", "cards", "steps"]))' >/dev/null ||
    fail "herdr/layouts/showcase.json has no sidebar of default.json's width, under the id sidebar, holding the Ocnus spaces, Cards and Steps panels"
}

# Where the showcase places names, which draws nothing on default, it draws a
# note saying so, and what the mod does, in place of a blank block: its block
# is shown, is given the prop note, and is more than 1px. The mod reads its
# props, holds the note's words, and renames before it chooses what to draw,
# so that it names the spaces and tabs on either layout.
case_showcase_says_what_names_does() {
  local layout=$ROOT/herdr/layouts/showcase.json f=$ROOT/herdr/mods/names/main.js code render ran chose
  [ -f "$layout" ] || { fail "there is no herdr/layouts/showcase.json"; return; }
  jq -e "$SHOWN_JQ"' [shown | select(.content.mod? == "names")] as $b
    | ($b | length) == 1 and $b[0].content.props == {note: true} and ($b[0].size.px // 2) > 1' "$layout" >/dev/null 2>&1 ||
    fail "herdr/layouts/showcase.json does not place names once, in a shown block more than 1px that gives it the prop note: $(jq -c '[.. | objects | select(.content.mod? == "names")]' "$layout" 2>&1)"
  [ -f "$f" ] || { fail "there is no herdr/mods/names/main.js"; return; }
  # Its code, without its comments.
  code=$(grep -v '^ *//' "$f")
  case $code in *'props()'*) ;; *) fail "herdr/mods/names/main.js does not read its props" ;; esac
  case $code in *'"Draws nothing. It gives the spaces and tabs the app takes in from herdr-core the names ocnus gave them."'*) ;;
    *) fail "herdr/mods/names/main.js does not hold the note's words" ;; esac
  render=$(awk '/^  render\(\) \{/{ on = 1 } on { print } on && /^  }/{ exit }' <<<"$code")
  [ -n "$render" ] || { fail "herdr/mods/names/main.js has no render()"; return; }
  ran=$(grep -n -m 1 'run(' <<<"$render" | cut -d: -f1)
  chose=$(grep -n -m 1 'props()' <<<"$render" | cut -d: -f1)
  [ -n "$ran" ] && [ -n "$chose" ] && [ "$ran" -lt "$chose" ] ||
    fail "render() in herdr/mods/names/main.js does not rename before it chooses what to draw: $render"
}

case_update_leaves_other_links_alone() {
  mkdir -p "$TMP/elsewhere/mine"
  ln -s "$TMP/elsewhere/mine" "$APP/mods/mine"
  ln -s "$TMP/elsewhere/gone" "$APP/mods/dangling"
  "$E" update --no-pull >/dev/null
  [ -L "$APP/mods/mine" ] || fail "someone else's link was removed"
  [ -L "$APP/mods/dangling" ] || fail "someone else's dangling link was removed"
}

case_real_file_is_never_replaced() {
  rm -rf "$APP/mods/cpu"; mkdir "$APP/mods/cpu"; echo mine > "$APP/mods/cpu/main.js"
  echo mine > "$APP/layouts/default.json"
  out=$("$E" install) || fail "install exited non-zero"
  [ "$(cat "$APP/mods/cpu/main.js")" = mine ] || fail "real mod folder was replaced"
  [ "$(cat "$APP/layouts/default.json")" = mine ] || fail "real layout file was replaced"
  case $out in *"a real file is in the way"*) ;; *) fail "no warning about the real file" ;; esac
}

case_update_refreshes_herdr() {
  "$E" install >/dev/null
  : > "$TMP/herdr-calls.log"
  "$E" update --no-pull >/dev/null
  grep -q 'layout.switch {"name":"main"}' "$TMP/herdr-calls.log" || fail "did not switch away"
  grep -q 'layout.switch {"name":"test"}' "$TMP/herdr-calls.log" || fail "did not switch back to the shown layout"
}

# --- update wakes ocnus's watch on the merges ---------------------------

# The block an agent records once its pull requests are open.
PR_WAITS='step: pr
status: needs-human
question: Merge https://github.com/acme/api/pull/7.
options: merged | stop here'
# Record a block for a card of demo, with no hc on PATH, so that nothing is
# woken: as on a machine where the card waited before ocnus's watch was
# there.
record_unwoken() {
  local hc=$TMP/bin/hc
  [ ! -e "$hc" ] || mv "$hc" "$hc.away"
  printf '%s\n' "$2" | "$E" task handoff demo "$1" >/dev/null || fail "could not record $1's block"
  [ ! -e "$hc.away" ] || mv "$hc.away" "$hc"
}
# The calls to hc that started a terminal.
hc_starts() { hc_calls | grep '^run ' || true; }

# A card that waited on its merge before ocnus's watch was there, with
# nothing ever woken for it: update wakes the watch, in herdr-core, with no
# labels and no --keep, running `ocnus task merges` with update's PATH.
case_update_wakes_the_merges_watch() {
  "$E" install >/dev/null
  space_made demo
  record_unwoken ABC-1 "$PR_WAITS"
  stub_core
  out=$("$E" update --no-pull 2>&1) || fail "update exited non-zero: $out"
  [ "$(hc_starts | grep -c '')" = 1 ] || fail "did not start one terminal: $(hc_calls)"
  [ "$(hc_run_opts)" = "$(jq -cn --arg home "$HOME/.config/ocnus" \
    '["--bg", "--no-parent", "--rm", "--name", "ocnus-merges", "--cwd", $home]')" ] ||
    fail "did not start the watch as it should: $(hc_run_opts)"
  [ "$(hc_run_argv)" = "$(jq -cn --arg path "PATH=$PATH" --arg e "$REPO/cli/ocnus" '["/usr/bin/env", $path, $e, "task", "merges"]')" ] ||
    fail "the watch does not run task merges: $(hc_run_argv)"
  case $out in *ocnus-merges*) fail "update said something of the watch: $out" ;; esac
}

# update never starts herdr-core to wake the watch, and wakes nothing while no
# card waits on its merge: none has hand-offs, or the latest is no question
# from the pr step.
case_update_wakes_nothing_while_no_card_waits() {
  "$E" install >/dev/null
  space_made demo
  stub_core
  "$E" update --no-pull >/dev/null 2>&1 || fail "update exited non-zero with no store"
  [ -z "$(hc_starts)" ] || fail "started a terminal with no store: $(hc_calls)"
  record_unwoken ABC-1 "$PR_WAITS"
  record_unwoken ABC-1 'step: pr
status: answered
answer: merged on GitHub, seen by the watch'
  record_unwoken ABC-2 'step: build
status: needs-human
question: Build on top of it?
options: yes | no'
  "$E" update --no-pull >/dev/null 2>&1 || fail "update exited non-zero"
  [ -z "$(hc_starts)" ] || fail "started a terminal with no card waiting on its merge: $(hc_calls)"
  record_unwoken ABC-3 "$PR_WAITS"
  : > "$TMP/core-stopped"
  : > "$TMP/hc-calls.log"
  "$E" update --no-pull >/dev/null 2>&1 || fail "update exited non-zero with herdr-core stopped"
  [ -z "$(hc_starts)" ] || fail "started a terminal with herdr-core stopped: $(hc_calls)"
  ! grep -q '^server start' <<<"$(hc_calls)" || fail "started herdr-core: $(hc_calls)"
}

# --- the launchd agent that wakes ocnus's watch ---------------------------

# The label of the launchd agent install and update write, which the
# helpers of test/helpers/launchd.sh read.
LAUNCHD_LABEL=com.johngaynor.ocnus.merges

# install writes the launchd agent that wakes ocnus's watch on the
# merges: launchd runs it once it is loaded and every minute after, with the
# PATH install ran with, which has hc and gh, and with no OCNUS_HOME when
# none is set. It runs `ocnus task merges --wake` through sh, naming its
# own plist and service, so that it can remove itself. install loads it into
# the user's own domain. A second install leaves it as it is, loaded.
case_install_writes_the_launchd_agent() {
  local plist
  plist=$(launchd_plist)
  out=$("$E" install) || fail "install exited non-zero: $out"
  [ -f "$plist" ] || { fail "wrote no launchd agent: $out"; return; }
  launchd_lint "install"
  [ "$(launchd_value Label)" = "$LAUNCHD_LABEL" ] || fail "the agent's label is '$(launchd_value Label)'"
  [ "$(grep -A1 -F '<key>RunAtLoad</key>' "$plist" | tail -n 1 | tr -d '[:space:]')" = '<true/>' ] ||
    fail "launchd does not run it once loaded: $(cat "$plist")"
  [ "$(launchd_value StartInterval)" = 60 ] || fail "launchd does not run it every minute: $(cat "$plist")"
  [ "$(launchd_env PATH)" = "$PATH" ] || fail "the agent's PATH is '$(launchd_env PATH)', not install's: $PATH"
  [ -z "$(launchd_env OCNUS_HOME)" ] || fail "gave the agent an OCNUS_HOME that was not set: $(launchd_env OCNUS_HOME)"
  local want
  want="/bin/sh
-c
$(launchd_argv | sed -n 3p)
$REPO/cli/ocnus
$plist
$(launchd_service)"
  [ "$(launchd_argv)" = "$want" ] || fail "the agent does not run sh with ocnus, its plist and its service: $(launchd_argv)"
  case $(launchd_argv | sed -n 3p) in
    *'exec "$0" task merges --wake'*) ;;
    *) fail "the agent does not run task merges --wake: $(launchd_argv | sed -n 3p)" ;;
  esac
  [ "$(launchctl_calls)" = "print $(launchd_service)
bootstrap gui/$(id -u) $plist" ] || fail "did not load the agent into the user's domain: $(launchctl_calls)"
  case $out in *"  loaded   $plist"*) ;; *) fail "install did not say it loaded the agent: $out" ;; esac

  : > "$TMP/launchctl-calls.log"
  local before
  before=$(cksum < "$plist")
  out=$("$E" install) || fail "a second install exited non-zero: $out"
  [ "$(cksum < "$plist")" = "$before" ] || fail "a second install changed the plist"
  [ "$(launchctl_calls)" = "print $(launchd_service)" ] || fail "a second install loaded the agent again: $(launchctl_calls)"
  case $out in *"  already loaded $plist"*) ;; *) fail "a second install did not say the agent is loaded: $out" ;; esac
}

# update loads the agent again only when what it would write has changed:
# here the PATH, and an OCNUS_HOME that is set. It boots the old one out
# first, since launchd keeps what it loaded. An agent booted out by hand,
# its plist unchanged, is loaded again with nothing booted out.
case_update_reloads_a_changed_launchd_agent() {
  local plist more=$TMP/more home=$TMP/elsewhere/ocnus
  plist=$(launchd_plist)
  "$E" install >/dev/null || fail "install exited non-zero"
  : > "$TMP/launchctl-calls.log"
  out=$("$E" update --no-pull) || fail "update exited non-zero: $out"
  [ "$(launchctl_calls)" = "print $(launchd_service)" ] || fail "update loaded an unchanged agent again: $(launchctl_calls)"
  case $out in *"  already loaded $plist"*) ;; *) fail "update did not say the agent is loaded: $out" ;; esac

  mkdir -p "$more" "$home"
  : > "$TMP/launchctl-calls.log"
  out=$(PATH=$more:$PATH OCNUS_HOME=$home "$E" update --no-pull) || fail "update with a new PATH exited non-zero: $out"
  [ "$(launchctl_calls)" = "print $(launchd_service)
bootout $(launchd_service)
bootstrap gui/$(id -u) $plist" ] || fail "did not boot out the old agent, then load the new one: $(launchctl_calls)"
  [ "$(launchd_env PATH)" = "$more:$PATH" ] || fail "the agent's PATH is not update's: $(launchd_env PATH)"
  [ "$(launchd_env OCNUS_HOME)" = "$home" ] || fail "the agent's OCNUS_HOME is not update's: $(launchd_env OCNUS_HOME)"
  launchd_lint "update"
  case $out in *"  reloaded $plist (it had changed)"*) ;; *) fail "update did not say it reloaded the agent: $out" ;; esac

  rm -f "$TMP/launchctl-print"
  : > "$TMP/launchctl-calls.log"
  out=$(PATH=$more:$PATH OCNUS_HOME=$home "$E" update --no-pull) || fail "update with the agent booted out exited non-zero: $out"
  [ "$(launchctl_calls)" = "print $(launchd_service)
bootstrap gui/$(id -u) $plist" ] || fail "did not load the booted out agent, and only that: $(launchctl_calls)"
  case $out in *"  loaded   $plist"*) ;; *) fail "update did not say it loaded the agent: $out" ;; esac

  # launchctl refuses to load it: update says so, and does not stop.
  rm -f "$TMP/launchctl-print"
  : > "$TMP/launchctl-fails"
  out=$(PATH=$more:$PATH OCNUS_HOME=$home "$E" update --no-pull) || fail "update exited non-zero when launchctl refused: $out"
  case $out in *"  problem  launchctl could not load $plist (Bootstrap failed: 5: Input/output error), so ocnus's watch on the merges does not come back after a restart on its own. Run: ocnus update"*) ;;
    *) fail "update did not say launchctl refused: $out" ;; esac
}

# The agent's command, run as launchd runs it, wakes the watch while
# ocnus is there: with a card waiting on its merge and herdr-core
# running, it starts ocnus-merges, with the plist's PATH. Once the
# ocnus it names is gone, as after `npm uninstall`, it removes its plist
# and boots itself out of launchd, and wakes nothing.
case_launchd_agent_removes_itself_once_ocnus_is_gone() {
  local plist
  plist=$(launchd_plist)
  "$E" install >/dev/null || fail "install exited non-zero"
  space_made demo
  record_unwoken ABC-1 "$PR_WAITS"
  stub_core
  : > "$TMP/launchctl-calls.log"
  out=$(launchd_run) || fail "the agent's command exited non-zero: $out"
  [ "$(hc_starts | grep -c '')" = 1 ] || fail "the agent did not start the watch: $(hc_calls) $out"
  [ "$(hc_run_argv)" = "$(jq -cn --arg path "PATH=$PATH" --arg e "$REPO/cli/ocnus" '["/usr/bin/env", $path, $e, "task", "merges"]')" ] ||
    fail "the watch the agent started does not run task merges with its PATH: $(hc_run_argv)"
  [ -f "$plist" ] || fail "the agent removed its plist with ocnus there"
  [ -z "$(launchctl_calls)" ] || fail "the agent called launchctl with ocnus there: $(launchctl_calls)"

  rm "$REPO/cli/ocnus"
  : > "$TMP/hc-calls.log"
  out=$(launchd_run) || fail "the agent's command exited non-zero with ocnus gone: $out"
  [ ! -e "$plist" ] || fail "the agent left its plist with ocnus gone"
  [ "$(launchctl_calls)" = "bootout $(launchd_service)" ] || fail "the agent did not boot itself out: $(launchctl_calls)"
  [ -z "$(hc_starts)" ] || fail "the agent woke something with ocnus gone: $(hc_calls)"
}

# A machine with no launchctl, as one that is not a Mac, has no launchd:
# install and update write no agent, and say that ocnus's watch does not
# come back after a restart on its own.
case_install_without_launchctl_says_so() {
  hide_cmd launchctl
  local said="  skipped  launchctl is not on this machine, so ocnus's watch on the merges does not come back after a restart on its own"
  out=$("$E" install) || fail "install exited non-zero: $out"
  [ ! -e "$(launchd_plist)" ] || fail "install wrote the agent with no launchctl"
  case $out in *"$said"*) ;; *) fail "install did not say why it wrote no agent: $out" ;; esac
  out=$("$E" update --no-pull) || fail "update exited non-zero: $out"
  [ ! -e "$(launchd_plist)" ] || fail "update wrote the agent with no launchctl"
  case $out in *"$said"*) ;; *) fail "update did not say why it wrote no agent: $out" ;; esac
  [ -z "$(launchctl_calls)" ] || fail "called a launchctl that is not there: $(launchctl_calls)"
}

case_fails_without_herdr() {
  hide_cmd herdr-app
  out=$("$E" install 2>&1) && fail "install exited zero without Herdr"
  case $out in *"releases.herdr.dev/app/install.sh"*) ;; *) fail "no install hint" ;; esac
  [ ! -e "$APP/mods/cpu" ] || fail "linked something without Herdr"
}

# Herdr makes its folder on its first start. Before that, install and update
# set up everything else, say once that the mods and layouts wait, and make
# nothing in Herdr's folder, which the app would then find made already.
HERDR_WAITS='  waiting  mods and layouts: Herdr has not been opened yet. Open it once, then run: ocnus update'

# Fail unless what install or update printed, $2, is what it says and does
# before Herdr's first run. $1 names the command.
set_up_before_herdr() {
  local s
  [ ! -e "$APP" ] || fail "$1 made Herdr's folder: $(ls -AR "$APP")"
  for s in sdlc-define sdlc-build sdlc-pr; do
    is_link_to "$SK/$s" "$REPO/skills/$s" || fail "$1 did not link $s"
  done
  is_link_to "$AG/ocnus-build.md" "$REPO/agents/ocnus-build.md" || fail "$1 did not link the build profile"
  is_link_to "$AG/ocnus-write-up.md" "$REPO/agents/ocnus-write-up.md" || fail "$1 did not link the write-up profile"
  settings_are_the_defaults
  [ "$(printf '%s\n' "$2" | grep -cxF "$HERDR_WAITS")" = 1 ] || fail "$1 did not say once that the mods and layouts wait: $2"
  case $2 in *"mods/"* | *"layouts/"*) fail "$1 named a mod or a layout: $2" ;; esac
  # The app picks up nothing when it starts until update has linked it.
  case $2 in *"picks everything up"* | *"refreshed Herdr"*) fail "$1 said Herdr picks the mods up: $2" ;; esac
  ! grep -q layout.switch "$TMP/herdr-calls.log" 2>/dev/null || fail "$1 switched Herdr's layout: $(cat "$TMP/herdr-calls.log")"
}

case_install_before_herdr_first_run() {
  rm -rf "$APP"
  out=$("$E" install 2>&1) || fail "install exited non-zero before Herdr's first run: $out"
  set_up_before_herdr install "$out"
}

case_update_before_herdr_first_run() {
  rm -rf "$APP"
  out=$("$E" update --no-pull 2>&1) || fail "update exited non-zero before Herdr's first run: $out"
  set_up_before_herdr update "$out"
}

# Once Herdr has been opened, its folder is there whether or not the app is
# open now, and update links into it as it always has. With the app closed
# there is nothing to refresh: it reads the links when it starts.
case_update_links_mods_with_the_app_closed() {
  : > "$TMP/herdr-closed"
  out=$("$E" update --no-pull 2>&1) || fail "update exited non-zero with the app closed: $out"
  is_link_to "$APP/mods/cpu" "$REPO/herdr/mods/cpu" || fail "cpu mod not linked"
  is_link_to "$APP/mods/layout-switch" "$REPO/herdr/mods/layout-switch" || fail "layout-switch not linked"
  is_link_to "$APP/layouts/default.json" "$REPO/herdr/layouts/default.json" || fail "default layout not linked"
  case $out in *"  the Herdr app is not open; it picks everything up when it starts"*) ;;
    *) fail "update did not say the Herdr app is not open: $out" ;; esac
  case $out in *waiting*) fail "update said the mods and layouts wait: $out" ;; esac
  ! grep -q layout.switch "$TMP/herdr-calls.log" 2>/dev/null || fail "update switched layouts with the app closed"
}

case_install_links_mods_with_the_app_closed() {
  : > "$TMP/herdr-closed"
  out=$("$E" install 2>&1) || fail "install exited non-zero with the app closed: $out"
  is_link_to "$APP/mods/cpu" "$REPO/herdr/mods/cpu" || fail "cpu mod not linked"
  is_link_to "$APP/mods/layout-switch" "$REPO/herdr/mods/layout-switch" || fail "layout-switch not linked"
  is_link_to "$APP/layouts/default.json" "$REPO/herdr/layouts/default.json" || fail "default layout not linked"
  case $out in *"  the Herdr app is not open; it picks everything up when it starts"*) ;;
    *) fail "install did not say the Herdr app is not open: $out" ;; esac
  case $out in *waiting*) fail "install said the mods and layouts wait: $out" ;; esac
  ! grep -q layout.switch "$TMP/herdr-calls.log" 2>/dev/null || fail "install switched layouts with the app closed"
}

# --- status: Herdr and herdr-core -------------------------------------------

# herdr-core runs each agent's terminal, so status asks it whether it is
# running. Not running is in order, since ocnus starts it when a task
# needs it.
# --- the machine's name -----------------------------------------------------

# A stand-in for scutil, which gives the Mac's own name as $1.
mac_named() {
  printf '#!/usr/bin/env bash\n[ "$*" = "--get ComputerName" ] || exit 1\nprintf "%%s\\n" %q\n' "$1" | stand_in "$TMP/bin/scutil"
}

# Run install in a terminal, typing the line $1 into it once it asks for the
# machine's name, as a person answers it: typed sooner, the terminal drops
# it as it is set up (in_terminal). With nothing asked within ten seconds,
# the line is typed all the same. Once the checklist of layouts shows, it
# presses Enter, which links them as they are ticked, and with no checklist
# within ten seconds, it presses it all the same, unless install has ended,
# as install_ticking types nothing then. The terminal's input then
# stays open until install has ended, or for ten seconds more: macOS's
# script, its input at an end, now and then hands install that end in place
# of the line typed just before it, and install takes the Mac's own name.
install_answering() {
  local n=0
  rm -f "$TMP/terminal.raw" "$TMP/terminal.code"
  {
    until grep -q 'Name this machine' "$TMP/terminal.raw" 2>/dev/null || [ "$n" -ge 100 ]; do
      /bin/sleep 0.1
      n=$((n + 1))
    done
    printf '%s\n' "$1"
    n=0
    until [ "$(checklist_shown)" -ge 1 ] || [ -e "$TMP/terminal.code" ] || [ "$n" -ge 100 ]; do
      /bin/sleep 0.1
      n=$((n + 1))
    done
    [ -e "$TMP/terminal.code" ] || printf '\n'
    n=0
    until [ -e "$TMP/terminal.code" ] || [ "$n" -ge 100 ]; do
      /bin/sleep 0.1
      n=$((n + 1))
    done
  } | in_terminal 100 40 "$E" install
}

# In a terminal, install asks for the machine's name before anything else,
# offering the Mac's own name, made safe, which Enter takes, and keeps it in
# ocnus's folder. Run again, it keeps that name and asks nothing. status says
# the name.
case_install_names_the_machine_in_a_terminal() {
  local out
  stub_core
  stub_sleep
  mac_named "John's MacBook Pro"
  install_answering '' || fail "install exited $? in a terminal"
  grep -q "Name this machine, for the cards handed over to it and from it \[John-s-MacBook-Pro\]: " "$TMP/terminal" ||
    fail "install did not ask for the name, offering the Mac's own: $(head -n 3 "$TMP/terminal")"
  [ "$(machine_file)" = John-s-MacBook-Pro ] || fail "Enter did not take the Mac's own name: $(machine_file)"
  # What it types now is never read: install asks nothing, and with
  # --leave-out, it shows no checklist of layouts.
  printf 'studio\n' | in_terminal 100 40 "$E" install --leave-out none || fail "the second install exited $? in a terminal"
  ! grep -q 'Name this machine' "$TMP/terminal" || fail "the second install asked for a name again"
  [ "$(machine_file)" = John-s-MacBook-Pro ] || fail "the second install did not keep the name: $(machine_file)"
  out=$("$E" status) || fail "status exited non-zero: $out"
  grep -qx 'Machine: John-s-MacBook-Pro' <<< "$out" || fail "status did not say the machine's name: $out"
}

# The name given is made safe: each run of characters that are not letters,
# digits, ., _ or - becomes one -, with none at either end, and it is cut to
# 40 characters.
case_install_makes_the_name_given_safe() {
  stub_sleep
  install_answering '  the studio (upstairs) ' || fail "install exited $? in a terminal"
  [ "$(machine_file)" = the-studio-upstairs ] || fail "the name was not made safe: $(machine_file)"
  rm -f "$HOME/.config/ocnus/machine"
  install_answering "$(printf 'a%.0s' $(seq 1 50))" || fail "install exited $? in a terminal"
  [ "$(machine_file)" = "$(printf 'a%.0s' $(seq 1 40))" ] || fail "the name was not cut to 40 characters: $(machine_file)"
}

# Piped, with no terminal to ask in, install sets no name, and says that the
# machine has none and that install run in a terminal gives it one. So does
# status, which is still in order.
case_install_with_no_terminal_sets_no_name() {
  local out
  stub_core
  out=$(printf 'studio\n' | "$E" install 2>&1) || fail "install exited non-zero: $out"
  [ ! -e "$HOME/.config/ocnus/machine" ] || fail "install set a name with no terminal: $(machine_file)"
  case $out in
    *'this machine has no name yet, which task handover and task pickup need: run ocnus install in a terminal to give it one'*) ;;
    *) fail "install did not say the machine has no name: $out" ;;
  esac
  out=$("$E" status) || fail "status exited non-zero: $out"
  grep -qx 'Machine: no name yet, which task handover and task pickup need: run ocnus install in a terminal to give it one' <<< "$out" ||
    fail "status did not say the machine has no name: $out"
  case $out in *"Everything is in order."*) ;; *) fail "status did not say everything is in order: $out" ;; esac
}

case_status_says_herdr_core_is_running() {
  stub_core
  "$E" install >/dev/null
  out=$("$E" status) || fail "status exited non-zero with herdr-core running: $out"
  grep -qx '  herdr-core running' <<<"$out" || fail "status did not say herdr-core is running: $out"
  case $out in *"Everything is in order."*) ;; *) fail "status did not say everything is in order: $out" ;; esac
  grep -qx 'server status --json' "$TMP/hc-calls.log" || fail "status did not ask herdr-core: $(hc_calls)"
}

case_status_says_herdr_core_is_not_running() {
  stub_core
  "$E" install >/dev/null
  : > "$TMP/core-stopped"
  out=$("$E" status) || fail "status exited non-zero with herdr-core not running: $out"
  grep -qx '  herdr-core not running; ocnus starts it when a task needs it' <<<"$out" ||
    fail "status did not say herdr-core is not running: $out"
  case $out in *"Everything is in order."*) ;; *) fail "status did not say everything is in order: $out" ;; esac
  [ -e "$TMP/core-stopped" ] && ! grep -q 'server start' "$TMP/hc-calls.log" || fail "status started herdr-core: $(hc_calls)"
}

# Run from inside a Claude Code session, status hands hc none of the
# session's variables: any hc command can start herdr-core, which would keep
# them for every terminal it runs, as task new's would
# (case_task_new_and_start_leave_claude_variables_out_of_herdr). status asks
# the app nothing.
case_status_leaves_claude_variables_out_of_herdr() {
  in_claude_session
  stub_core
  "$E" install >/dev/null
  : > "$TMP/core-stopped"; env_logs_afresh
  out=$("$E" status) || fail "status exited non-zero from inside a Claude Code session: $out"
  [ "$(env_calls hc)" = 'server status' ] || fail "status did not ask herdr-core once: $(env_calls hc)"
  saw_no_session hc status
}

# With no hc there is no herdr-core either: Herdr is not installed.
case_status_says_herdr_is_not_installed() {
  "$E" install >/dev/null
  out=$("$E" status) && fail "status exited zero with Herdr not installed: $out"
  case $out in *"  problem    Herdr is not installed. Install it: curl -fsSL https://releases.herdr.dev/app/install.sh | sh"*) ;;
    *) fail "status did not list Herdr not installed as a problem, with the install line: $out" ;; esac
  case $out in *"Everything is in order."*) fail "status said everything is in order: $out" ;; esac
}

# status never asks the app anything, so the app being closed changes nothing.
case_status_in_order_with_the_app_closed() {
  stub_core
  "$E" install >/dev/null
  : > "$TMP/herdr-closed"
  out=$("$E" status) || fail "status exited non-zero with the app closed: $out"
  case $out in *"linked     mods/cpu"*"linked     layouts/default.json"*) ;; *) fail "status did not list the mods and layouts linked: $out" ;; esac
  case $out in *"Everything is in order."*) ;; *) fail "status did not say everything is in order: $out" ;; esac
}

# Before Herdr's first run the mods and layouts wait, which is in order.
case_status_in_order_before_herdr_first_run() {
  stub_core
  rm -rf "$APP"
  "$E" install >/dev/null
  out=$("$E" status) || fail "status exited non-zero before Herdr's first run: $out"
  case $out in *"  waiting    mods/cpu"*"  waiting    layouts/default.json"*) ;;
    *) fail "status did not list the mods and layouts as waiting: $out" ;; esac
  case $out in *"Herdr has not been opened yet, so the mods and layouts wait. Open it once, then run: ocnus update"*) ;;
    *) fail "status did not say why they wait: $out" ;; esac
  case $out in *"missing    mods/"* | *"not linked or not up to date"*) fail "status counted a waiting mod as a problem: $out" ;; esac
  grep -qx '  herdr-core running' <<<"$out" || fail "status did not say herdr-core is running: $out"
  case $out in *"Everything is in order."*) ;; *) fail "status did not say everything is in order: $out" ;; esac
  [ ! -e "$APP" ] || fail "status made Herdr's folder"
}

# --- status: ocnus's watch on the merges --------------------------------

# A machine set up, with herdr-core running and the space demo, and the cards
# given waiting on their merge, recorded with nothing woken. What status asks
# of hc and launchctl is logged afresh from here.
watch_machine() {
  local card
  stub_core
  "$E" install >/dev/null || fail "install exited non-zero"
  space_made demo
  # A space whose doc is still the template is a problem of its own.
  echo "# demo" > "$P/demo/SPACE.md"
  for card in "$@"; do record_unwoken "$card" "$PR_WAITS"; done
  : > "$TMP/hc-calls.log"
  : > "$TMP/launchctl-calls.log"
}
# status's line for the watch, the first after its heading, and for the
# launchd agent, the last before the next heading.
watch_line() { printf '%s\n' "$1" | sed -n '/^Watch on the merges: /{n;p;}'; }
launchd_line() { printf '%s\n' "$1" | sed -n '/^Watch on the merges: /,/^[^ ]/{/^  /p;}' | tail -n 1; }
# Fail unless status started nothing: no terminal in herdr-core, nor
# herdr-core itself, nor the launchd agent. $1 says what the case is.
status_started_nothing() {
  ! grep -Eq '^(run|server start)( |$)' <<<"$(hc_calls)" || fail "$1: status started something in herdr-core: $(hc_calls)"
  ! grep -q '^bootstrap' <<<"$(launchctl_calls)" || fail "$1: status loaded the launchd agent: $(launchctl_calls)"
}

# status shows ocnus's watch on the merges, under a heading of its own,
# and never starts it: running, with when its last pass began and how many
# cards wait on their merge, or not running with no card waiting. Either one
# is in order.
case_status_shows_the_merges_watch() {
  watch_machine
  out=$("$E" status 2>&1) || fail "status exited non-zero with no card waiting: $out"
  case $out in *"Watch on the merges: ocnus-merges, in herdr-core"*) ;; *) fail "status has no heading for the watch: $out" ;; esac
  [ "$(watch_line "$out")" = '  watch      not running; no card waits on its merge, so nothing needs it' ] ||
    fail "did not say the watch is not running and that nothing needs it: $out"
  case $out in *"Everything is in order."*) ;; *) fail "status did not say everything is in order with no card waiting: $out" ;; esac
  status_started_nothing 'no card waiting'

  record_unwoken ABC-1 "$PR_WAITS"
  record_unwoken ABC-2 "$PR_WAITS"
  merges_alive 30
  : > "$TMP/hc-calls.log"
  out=$("$E" status 2>&1) || fail "status exited non-zero with the watch running: $out"
  grep -Eqx '  watch      running: its last pass began 3[0-2]s ago, and 2 cards wait on their merge' <<<"$(watch_line "$out")" ||
    fail "did not say the watch is running, when its last pass began and that 2 cards wait: $out"
  case $out in *"Everything is in order."*) ;; *) fail "status did not say everything is in order with the watch running: $out" ;; esac
  status_started_nothing 'the watch running'

  record_unwoken ABC-2 'step: pr
status: answered
answer: stop here'
  out=$("$E" status 2>&1) || fail "status exited non-zero with one card waiting: $out"
  grep -Eqx '  watch      running: its last pass began 3[0-2]s ago, and 1 card waits on its merge' <<<"$(watch_line "$out")" ||
    fail "did not say that 1 card waits: $out"
}

# While cards wait on their merge, the watch not running is a problem, and
# status exits non-zero naming ocnus update, which wakes it: with no pass
# begun, or the last one begun more than 3 minutes ago. One begun 2 minutes
# ago is in order. With herdr-core stopped, the line says to start it first,
# since an update never starts it. A last pass that found gh signed out is a
# problem naming gh auth login; one that could not reach GitHub is a note,
# since the watch asks again each minute.
case_status_says_when_the_merges_watch_is_a_problem() {
  watch_machine ABC-1 ABC-2
  out=$("$E" status 2>&1) && fail "status exited zero with no watch and 2 cards waiting: $out"
  [ "$(watch_line "$out")" = '  problem    the watch is not running, and 2 cards wait on their merge. Run: ocnus update' ] ||
    fail "did not say the watch is not running, naming ocnus update: $out"
  case $out in *"Everything is in order."*) fail "status said everything is in order with no watch: $out" ;; esac
  status_started_nothing 'no pass begun'

  merges_alive 240
  out=$("$E" status 2>&1) && fail "status exited zero with the last pass begun 4 minutes ago: $out"
  grep -Eqx '  problem    the watch has not begun a pass for 4m 0[0-2]s, and 2 cards wait on their merge. Run: ocnus update' <<<"$(watch_line "$out")" ||
    fail "did not say the watch has not begun a pass for 4 minutes, naming ocnus update: $out"

  merges_alive 120
  out=$("$E" status 2>&1) || fail "status exited non-zero with the last pass begun 2 minutes ago: $out"
  grep -Eqx '  watch      running: its last pass began 2m 0[0-2]s ago, and 2 cards wait on their merge' <<<"$(watch_line "$out")" ||
    fail "did not say the watch is running with its last pass 2 minutes ago: $out"

  : > "$TMP/core-stopped"
  : > "$TMP/hc-calls.log"
  out=$("$E" status 2>&1) && fail "status exited zero with herdr-core stopped and 2 cards waiting: $out"
  [ "$(watch_line "$out")" = '  problem    the watch is not running, and 2 cards wait on their merge. It runs in herdr-core, which is not running, and an update never starts it. Start it with: hc server start, then run: ocnus update' ] ||
    fail "did not say to start herdr-core, then run ocnus update: $out"
  status_started_nothing 'herdr-core stopped'
  rm "$TMP/core-stopped"

  merges_alive 30
  merges_gh 30 sign-in 'To get started with GitHub CLI, please run:  gh auth login'
  out=$("$E" status 2>&1) && fail "status exited zero with gh signed out: $out"
  grep -qxF '  problem    gh needs signing in to GitHub, so the watch cannot see the pull requests of the cards that wait on their merge (To get started with GitHub CLI, please run:  gh auth login). Sign in with: gh auth login' <<<"$out" ||
    fail "did not say gh needs signing in, naming gh auth login: $out"
  grep -q '^  watch      running: ' <<<"$(watch_line "$out")" || fail "did not say the watch is running with gh signed out: $out"

  merges_gh 30 failed 'error connecting to api.github.com'
  out=$("$E" status 2>&1) || fail "status exited non-zero with GitHub out of reach: $out"
  grep -qxF "  note       the watch's last pass could not ask GitHub (error connecting to api.github.com), and it asks again each minute" <<<"$out" ||
    fail "did not note that the last pass could not ask GitHub: $out"

  # What a pass more than 3 minutes ago found is not counted.
  merges_gh 240 sign-in 'To get started with GitHub CLI, please run:  gh auth login'
  out=$("$E" status 2>&1) || fail "status counted gh signed out from a pass 4 minutes ago: $out"
  case $out in *"gh needs signing in"*) fail "status said gh needs signing in from a pass 4 minutes ago: $out" ;; esac

  # Nor is anything once no card waits.
  merges_gh 30 sign-in 'To get started with GitHub CLI, please run:  gh auth login'
  record_unwoken ABC-1 'step: pr
status: answered
answer: stop here'
  record_unwoken ABC-2 'step: pr
status: answered
answer: stop here'
  out=$("$E" status 2>&1) || fail "status exited non-zero with no card waiting: $out"
  case $out in *"gh needs signing in"*) fail "status said gh needs signing in with no card waiting: $out" ;; esac
}

# ocnus's watch left the card $1 of demo, waiting on its merge, $2 seconds
# ago, since mac-b holds it in Linear, as a pass leaves it in the card's
# .holder file: the time, then what it says of the card (held_watch_says).
#   merges_holder <card> <age>
merges_holder() {
  mkdir -p "$HOME/.config/ocnus/merges/demo"
  printf '%s %s\n' "$(($(date +%s) - $2))" "$(held_watch_says "$1")" > "$HOME/.config/ocnus/merges/demo/$1.holder"
}

# A card that waits on its merge, which ocnus's watch left in its last 3
# minutes since mac-b holds it in Linear, as its .holder file says, is a
# problem of its own: status names the card, mac-b and the commands to go
# on, task merged among them. The watch line counts only the other cards
# that wait: with none, the watch not running is in order, and with ABC-2
# waiting too, it is the problem it is for ABC-2 alone. A .holder file
# from a pass more than 3 minutes ago is not counted. Before this change
# status counted ABC-1 as a card the watch should be watching, and said to
# run ocnus update, which could not help, as with LAB-645.
case_status_names_the_machine_that_holds_a_card_the_watch_leaves() {
  watch_machine ABC-1
  local held
  held="  problem    ABC-1 in 'demo': $(held_watch_says ABC-1)"
  merges_holder ABC-1 30
  out=$("$E" status 2>&1) && fail "status exited zero with ABC-1 held by mac-b: $out"
  grep -qxF "$held" <<<"$out" || fail "did not name mac-b and the commands to go on for ABC-1: $out"
  [ "$(watch_line "$out")" = '  watch      not running; no card waits on its merge, besides 1 that another machine holds, so nothing here needs it' ] ||
    fail "did not count ABC-1 apart from the cards the watch is for: $out"
  case $out in *"Run: ocnus update"*) fail "status said to run ocnus update for a card mac-b holds: $out" ;; esac
  status_started_nothing 'ABC-1 held by mac-b'

  record_unwoken ABC-2 "$PR_WAITS"
  out=$("$E" status 2>&1) && fail "status exited zero with ABC-2 waiting and no watch: $out"
  [ "$(watch_line "$out")" = '  problem    the watch is not running, and 1 card waits on its merge, besides 1 that another machine holds. Run: ocnus update' ] ||
    fail "did not count ABC-2 alone for the watch: $out"
  grep -qxF "$held" <<<"$out" || fail "did not name mac-b for ABC-1 with ABC-2 waiting: $out"

  merges_holder ABC-1 240
  out=$("$E" status 2>&1) && fail "status exited zero with 2 cards waiting and no watch: $out"
  [ "$(watch_line "$out")" = '  problem    the watch is not running, and 2 cards wait on their merge. Run: ocnus update' ] ||
    fail "counted ABC-1 as held from a pass 4 minutes ago: $out"
  case $out in *"ABC-1 in 'demo'"*) fail "named mac-b for ABC-1 from a pass 4 minutes ago: $out" ;; esac
}

# With the forge on GitLab, a last pass that found glab's token refused is a
# problem naming glab auth login, in GitLab's words, and one that could not
# reach GitLab is a note.
case_status_names_glab_when_gitlab_refused_its_sign_in() {
  watch_machine ABC-1
  glab_forge
  merges_alive 30
  merges_gh 30 sign-in 'Invalid token'
  out=$("$E" status 2>&1) && fail "status exited zero with glab signed out: $out"
  grep -qxF '  problem    glab needs signing in to GitLab, so the watch cannot see the merge requests of the cards that wait on their merge (Invalid token). Sign in with: glab auth login' <<<"$out" ||
    fail "did not say glab needs signing in, naming glab auth login: $out"
  merges_gh 30 failed 'dial tcp: lookup gitlab.com: no such host'
  out=$("$E" status 2>&1) || fail "status exited non-zero with GitLab out of reach: $out"
  grep -qxF "  note       the watch's last pass could not ask GitLab (dial tcp: lookup gitlab.com: no such host), and it asks again each minute" <<<"$out" ||
    fail "did not note that the last pass could not ask GitLab: $out"
}

# With the forge on GitLab, a last pass that found a GitLab of your own
# refusing glab's token is a problem naming that host and the command that
# signs glab in to it, glab auth login --hostname <host>, which the pass left
# on the second line of what it left for status.
case_status_names_the_sign_in_of_a_gitlab_of_your_own() {
  watch_machine ABC-1
  glab_forge
  merges_alive 30
  merges_gh 30 sign-in "GitLab at gitlab.example.com refused glab's sign-in: Invalid token" 'glab auth login --hostname gitlab.example.com'
  out=$("$E" status 2>&1) && fail "status exited zero with that host signed out: $out"
  grep -qxF "  problem    glab needs signing in to GitLab, so the watch cannot see the merge requests of the cards that wait on their merge (GitLab at gitlab.example.com refused glab's sign-in: Invalid token). Sign in with: glab auth login --hostname gitlab.example.com" <<<"$out" ||
    fail "did not say glab needs signing in to that host, naming glab auth login --hostname gitlab.example.com: $out"
}

# status shows the launchd agent that brings the watch back after a restart:
# written, when its plist is what update would write, with the PATH the
# plist has, whatever PATH status runs with. Missing, or changed in any other
# way, it is a problem naming ocnus update. With no launchctl, the
# machine has no launchd, which a note says. status never loads it.
case_status_says_a_missing_launchd_agent_is_a_problem() {
  local plist
  plist=$(launchd_plist)
  watch_machine
  out=$("$E" status 2>&1) || fail "status exited non-zero with the launchd agent written: $out"
  [ "$(launchd_line "$out")" = "  launchd    written: $plist" ] || fail "did not say the launchd agent is written: $out"
  out=$(PATH=$TMP/elsewhere:$PATH "$E" status 2>&1) || fail "status exited non-zero with another PATH: $out"
  [ "$(launchd_line "$out")" = "  launchd    written: $plist" ] || fail "did not say the launchd agent is written, with another PATH: $out"

  sed 's/<integer>60</<integer>300</' "$plist" > "$TMP/plist" && mv "$TMP/plist" "$plist"
  out=$("$E" status 2>&1) && fail "status exited zero with the launchd agent changed: $out"
  [ "$(launchd_line "$out")" = "  problem    the launchd agent that brings the watch back after a restart is out of date: $plist. Run: ocnus update" ] ||
    fail "did not say the launchd agent is out of date, naming ocnus update: $out"

  rm "$plist"
  out=$("$E" status 2>&1) && fail "status exited zero with the launchd agent missing: $out"
  [ "$(launchd_line "$out")" = "  problem    the launchd agent that brings the watch back after a restart is missing: $plist. Run: ocnus update" ] ||
    fail "did not say the launchd agent is missing, naming ocnus update: $out"
  status_started_nothing 'the launchd agent missing'
  [ ! -e "$plist" ] || fail "status wrote the launchd agent"

  "$E" update --no-pull >/dev/null 2>&1 || fail "update exited non-zero"
  out=$("$E" status 2>&1) || fail "status exited non-zero once update wrote the launchd agent again: $out"
  [ "$(launchd_line "$out")" = "  launchd    written: $plist" ] || fail "did not say the launchd agent is written after update: $out"

  hide_cmd launchctl
  out=$("$E" status 2>&1) || fail "status exited non-zero with no launchctl: $out"
  [ "$(launchd_line "$out")" = "  note       launchctl is not on this machine, so the watch does not come back after a restart on its own" ] ||
    fail "did not note that there is no launchctl: $out"
}

# An npm install has no .git: it must not link itself onto PATH (npm did that).
case_npm_install_skips_path_link() {
  rmdir "$REPO/.git"
  "$E" install >/dev/null || fail "install exited non-zero"
  is_link_to "$APP/mods/cpu" "$REPO/herdr/mods/cpu" || fail "cpu mod not linked"
  [ ! -e "$HOME/.local/bin/ocnus" ] || fail "linked itself onto PATH in an npm install"
}

# An npm install updates through npm, then hands over to the new copy.
case_npm_install_updates_through_npm() {
  rmdir "$REPO/.git"
  stub npm; stub ocnus
  "$E" update >/dev/null || fail "update exited non-zero"
  grep -q 'install -g @johngaynor/ocnus' "$TMP/npm-calls.log" 2>/dev/null || fail "did not reinstall through npm"
  grep -q 'update --no-pull' "$TMP/ocnus-calls.log" 2>/dev/null || fail "did not hand over to the new copy"
}

case_npm_update_failure_changes_nothing() {
  rmdir "$REPO/.git"
  stub npm 1
  out=$("$E" update 2>&1) && fail "update exited zero when npm failed"
  [ ! -e "$APP/mods/cpu" ] || fail "linked after a failed npm install"
}

# --- update: the channel ----------------------------------------------------

# The settings file the channel is kept in.
channel_settings() { printf '%s' "$HOME/.config/ocnus/settings.json"; }

# Run `update` with the arguments given on an npm install, whose npm and
# new copy are stand-ins, and check that npm was asked to install exactly $1
# and nothing else, and that update said what it installs, and why, holding
# $2. The calls are forgotten after.
npm_update_installs() {
  local want=$1 why=$2 out
  shift 2
  rm -f "$TMP/npm-calls.log" "$TMP/ocnus-calls.log"
  out=$("$E" update "$@" 2>&1) || { fail "update $* exited non-zero: $out"; return; }
  [ "$(cat "$TMP/npm-calls.log" 2>&1)" = "install -g $want" ] ||
    fail "update $* did not have npm install exactly $want: $(cat "$TMP/npm-calls.log" 2>&1)"
  case $out in *"Updating ocnus with npm ($want, since $why)"*) ;; *) fail "update $* did not say it installs $want since $why: $out" ;; esac
  [ "$(cat "$TMP/ocnus-calls.log" 2>&1)" = 'update --no-pull' ] || fail "update $* did not hand over to the new copy: $(cat "$TMP/ocnus-calls.log" 2>&1)"
}

# On an npm install, update installs from the channel's npm tag: the latest
# release, by its tag, with no file, with one that has no "channel" and on
# release, so that npm goes back to it from a newer merge build, and the
# latest merge build on next.
case_npm_update_follows_the_channel() {
  rmdir "$REPO/.git"
  stub npm; stub ocnus
  npm_update_installs @johngaynor/ocnus@latest 'the channel is release'
  [ ! -e "$(channel_settings)" ] || fail "update made the settings file before the new copy ran"
  "$E" install >/dev/null || fail "install exited non-zero"
  npm_update_installs @johngaynor/ocnus@latest 'the channel is release'
  "$E" channel next >/dev/null || fail "channel next exited non-zero"
  npm_update_installs @johngaynor/ocnus@next 'the channel is next'
  "$E" channel release >/dev/null || fail "channel release exited non-zero"
  npm_update_installs @johngaynor/ocnus@latest 'the channel is release'
}

# OCNUS_NPM_SPEC, when set, still decides what update installs, whatever
# the channel and with --next too, and `channel` says so. Set but empty, it
# counts as not set.
case_npm_update_takes_ocnus_npm_spec_over_the_channel() {
  rmdir "$REPO/.git"
  stub npm; stub ocnus
  "$E" install >/dev/null || fail "install exited non-zero"
  local ch spec=/tmp/johngaynor-ocnus-0.9.0.tgz
  for ch in release next; do
    "$E" channel "$ch" >/dev/null || fail "channel $ch exited non-zero"
    OCNUS_NPM_SPEC=$spec npm_update_installs "$spec" 'OCNUS_NPM_SPEC is set'
    OCNUS_NPM_SPEC=$spec npm_update_installs "$spec" 'OCNUS_NPM_SPEC is set' --next
    out=$(OCNUS_NPM_SPEC=$spec "$E" channel 2>&1) || fail "channel exited non-zero with OCNUS_NPM_SPEC set: $out"
    case $out in *"OCNUS_NPM_SPEC is set, to $spec, so ocnus update installs that, whatever the channel"*) ;;
      *) fail "channel on $ch did not say OCNUS_NPM_SPEC decides: $out" ;; esac
  done
  OCNUS_NPM_SPEC='' npm_update_installs @johngaynor/ocnus@next 'the channel is next'
  out=$("$E" channel 2>&1)
  case $out in *OCNUS_NPM_SPEC*) fail "channel spoke of OCNUS_NPM_SPEC with none set: $out" ;; esac
}

# A settings file that is not valid settings stops an npm update before npm
# runs, saying what in it is wrong, since update cannot tell which channel
# it is on, and going back to the latest release would quietly undo next.
# OCNUS_NPM_SPEC and --next each name what to install, so with either it
# goes on.
case_npm_update_stops_on_a_broken_channel() {
  rmdir "$REPO/.git"
  stub npm; stub ocnus
  mkdir -p "${HOME}/.config/ocnus"
  echo '{"channel":"beta"}' > "$(channel_settings)"
  out=$("$E" update 2>&1) && fail "update exited zero with a channel it does not take: $out"
  case $out in *"$(channel_settings) is not valid settings: its \"channel\" is \"beta\", which is not release or next"*) ;;
    *) fail "update did not say what is wrong with the file: $out" ;; esac
  [ ! -e "$TMP/npm-calls.log" ] || fail "update ran npm with a broken file: $(cat "$TMP/npm-calls.log")"
  [ ! -e "$TMP/ocnus-calls.log" ] || fail "update handed over with a broken file: $(cat "$TMP/ocnus-calls.log")"
  [ "$(cat "$(channel_settings)")" = '{"channel":"beta"}' ] || fail "update changed the file: $(cat "$(channel_settings)")"
  npm_update_installs @johngaynor/ocnus@next '--next asks for the latest merge build, for this run only' --next
  OCNUS_NPM_SPEC=@johngaynor/ocnus@0.9.0 npm_update_installs @johngaynor/ocnus@0.9.0 'OCNUS_NPM_SPEC is set'
}

# --next installs the latest merge build for that run alone: the settings
# file is not touched, `channel` says what it said before, and a plain update
# follows the channel again. It is taken before or after --no-pull, and
# anything else is refused.
case_npm_update_next_is_for_one_run() {
  rmdir "$REPO/.git"
  stub npm; stub ocnus
  "$E" install >/dev/null || fail "install exited non-zero"
  local before said args
  before=$(cksum < "$(channel_settings)")
  said=$("$E" channel 2>&1)
  npm_update_installs @johngaynor/ocnus@next '--next asks for the latest merge build, for this run only' --next
  [ "$(cksum < "$(channel_settings)")" = "$before" ] || fail "update --next changed the settings file: $(cat "$(channel_settings)")"
  [ "$("$E" channel 2>&1)" = "$said" ] || fail "channel says otherwise after update --next: $("$E" channel 2>&1)"
  npm_update_installs @johngaynor/ocnus@latest 'the channel is release'
  # With no file, --next makes none.
  rm -f "$(channel_settings)"
  npm_update_installs @johngaynor/ocnus@next '--next asks for the latest merge build, for this run only' --next
  [ ! -e "$(channel_settings)" ] || fail "update --next made the settings file"
  for args in '--nxt' 'next' '--next extra' '--no-pull --next --json'; do
    rm -f "$TMP/npm-calls.log"
    # shellcheck disable=SC2086
    out=$("$E" update $args 2>&1) && fail "update $args exited zero: $out"
    case $out in *'unknown option for update'*) ;; *) fail "update $args did not say what it does not take: $out" ;; esac
    [ ! -e "$TMP/npm-calls.log" ] || fail "update $args ran npm: $(cat "$TMP/npm-calls.log")"
  done
}

# A clone updates with git pull, whatever the channel: with the channel on
# next, update and update --next pull, and never call npm, and --next says
# it has no effect there. --no-pull pulls nothing, and --next still says so.
case_clone_update_ignores_the_channel() {
  stub npm; stub git
  "$E" install >/dev/null || fail "install exited non-zero"
  "$E" channel next >/dev/null || fail "channel next exited non-zero"
  local note='--next has no effect on a clone of ocnus, which ocnus update pulls with git, whatever the channel'
  out=$("$E" update 2>&1) || fail "update exited non-zero on a clone: $out"
  case $out in *"Pulling $REPO"*) ;; *) fail "update did not pull the clone: $out" ;; esac
  case $out in *'--next'*) fail "update without --next spoke of it: $out" ;; esac
  grep -qx -- "-C $REPO pull --ff-only" "$TMP/git-calls.log" 2>/dev/null || fail "update did not git pull: $(cat "$TMP/git-calls.log" 2>&1)"
  rm -f "$TMP/git-calls.log"
  out=$("$E" update --next 2>&1) || fail "update --next exited non-zero on a clone: $out"
  case $out in *"$note"*) ;; *) fail "update --next did not say it has no effect on a clone: $out" ;; esac
  case $out in *"Pulling $REPO"*) ;; *) fail "update --next did not pull the clone: $out" ;; esac
  grep -qx -- "-C $REPO pull --ff-only" "$TMP/git-calls.log" 2>/dev/null || fail "update --next did not git pull: $(cat "$TMP/git-calls.log" 2>&1)"
  rm -f "$TMP/git-calls.log"
  out=$("$E" update --no-pull --next 2>&1) || fail "update --no-pull --next exited non-zero on a clone: $out"
  case $out in *"$note"*) ;; *) fail "update --no-pull --next did not say --next has no effect on a clone: $out" ;; esac
  ! grep -q 'pull' "$TMP/git-calls.log" 2>/dev/null || fail "update --no-pull --next pulled: $(cat "$TMP/git-calls.log")"
  [ ! -e "$TMP/npm-calls.log" ] || fail "update on a clone called npm: $(cat "$TMP/npm-calls.log")"
  [ "$(jq -c '.channel' "$(channel_settings)")" = '"next"' ] || fail "update changed the channel: $(cat "$(channel_settings)")"
}

# The help names `ocnus channel` and `update --next`, and the releasing
# guide and CLAUDE.md say to stay on next with the setting, not with
# OCNUS_NPM_SPEC.
case_update_channel_is_in_the_help_and_the_docs() {
  local help f
  help=$("$E" help 2>&1)
  case $help in *'ocnus channel [release|next|--json]'*) ;; *) fail "the help does not name ocnus channel" ;; esac
  case $help in *'ocnus update [--next'*) ;; *) fail "the help does not name ocnus update --next" ;; esac
  for f in guide/releasing.md CLAUDE.md; do
    grep -qF 'ocnus channel next' "$ROOT/$f" || fail "$f does not say to stay on next with: ocnus channel next"
    grep -qF 'ocnus update --next' "$ROOT/$f" || fail "$f does not say to take one merge build with: ocnus update --next"
    ! grep -qF 'OCNUS_NPM_SPEC=@johngaynor/ocnus@next ocnus update' "$ROOT/$f" ||
      fail "$f still holds the OCNUS_NPM_SPEC recipe"
  done
}

case_honors_herdr_app_home() {
  export HERDR_APP_HOME=$TMP/custom
  mkdir -p "$HERDR_APP_HOME"
  "$E" install >/dev/null || fail "install exited non-zero"
  is_link_to "$HERDR_APP_HOME/mods/cpu" "$REPO/herdr/mods/cpu" || fail "did not link into HERDR_APP_HOME"
  [ ! -e "$APP/mods/cpu" ] || fail "linked into the default folder too"
}

# --- skills -----------------------------------------------------------------

case_install_links_skills() {
  "$E" install >/dev/null || fail "install exited non-zero"
  for s in sdlc-define sdlc-plan sdlc-breakdown sdlc-refresh sdlc-build sdlc-review sdlc-pr sdlc-research sdlc-quick brief sweep-flags; do
    is_link_to "$SK/$s" "$REPO/skills/$s" || fail "$s not linked"
    [ -f "$SK/$s/SKILL.md" ] || fail "$s has no SKILL.md through the link"
  done
}

case_status_lists_skills() {
  stub_core
  out=$("$E" status) && fail "status exited zero with no skills linked"
  case $out in *"missing    skills/sdlc-define"*) ;; *) fail "status did not report the missing skill: $out" ;; esac
  "$E" install >/dev/null
  out=$("$E" status) || fail "status exited non-zero after install"
  case $out in *"linked     skills/sdlc-define"*) ;; *) fail "status did not list the linked skill: $out" ;; esac
}

case_update_removes_a_stale_skill_link() {
  own_copy skills
  "$E" install >/dev/null
  rm -rf "$REPO/skills/sdlc-plan"
  "$E" update --no-pull >/dev/null || fail "update exited non-zero"
  [ ! -L "$SK/sdlc-plan" ] || fail "stale skill link left behind"
  [ -L "$SK/sdlc-define" ] || fail "a live skill link was removed"
}

# A skill folder left in the repo with no SKILL.md is not a skill any more:
# update drops its link and leaves the folder.
case_update_drops_a_skill_left_without_skill_file() {
  own_copy skills
  "$E" install >/dev/null
  rm "$REPO/skills/sdlc-plan/SKILL.md"
  echo x > "$REPO/skills/sdlc-plan/notes.md"
  out=$("$E" update --no-pull) || fail "update exited non-zero: $out"
  [ ! -L "$SK/sdlc-plan" ] && [ ! -e "$SK/sdlc-plan" ] || fail "the skill's link is still there"
  case $out in *"removed  skills/sdlc-plan (skills/sdlc-plan has no SKILL.md; the folder is left in the repo)"*) ;;
    *) fail "update did not say it removed the skill's link: $out" ;; esac
  [ -f "$REPO/skills/sdlc-plan/notes.md" ] || fail "the folder left in the repo was changed"
  is_link_to "$SK/sdlc-define" "$REPO/skills/sdlc-define" || fail "a live skill's link was removed"
}

case_a_folder_without_a_skill_file_is_not_linked() {
  own_copy skills
  mkdir "$REPO/skills/notes" && echo x > "$REPO/skills/notes/README.md"
  "$E" install >/dev/null || fail "install exited non-zero"
  [ ! -e "$SK/notes" ] || fail "linked a folder that has no SKILL.md"
}

case_a_mod_folder_without_mod_json_is_not_linked() {
  mkdir "$REPO/herdr/mods/half-made" && echo x > "$REPO/herdr/mods/half-made/main.js"
  "$E" install >/dev/null || fail "install exited non-zero"
  [ ! -L "$APP/mods/half-made" ] && [ ! -e "$APP/mods/half-made" ] || fail "install linked a mod folder that has no mod.json"
  "$E" update --no-pull >/dev/null || fail "update exited non-zero"
  [ ! -L "$APP/mods/half-made" ] && [ ! -e "$APP/mods/half-made" ] || fail "update linked a mod folder that has no mod.json"
}

case_honors_claude_config_dir() {
  export CLAUDE_CONFIG_DIR=$TMP/claude
  "$E" install >/dev/null || fail "install exited non-zero"
  is_link_to "$CLAUDE_CONFIG_DIR/skills/sdlc-define" "$REPO/skills/sdlc-define" || fail "did not link into CLAUDE_CONFIG_DIR"
  [ ! -e "$SK/sdlc-define" ] || fail "linked into the default folder too"
  is_link_to "$CLAUDE_CONFIG_DIR/agents/ocnus-build.md" "$REPO/agents/ocnus-build.md" ||
    fail "did not link the profiles into CLAUDE_CONFIG_DIR"
  [ ! -e "$HOME/.claude/agents/ocnus-build.md" ] || fail "linked a profile into the default folder too"
}

# --- agent profiles ---------------------------------------------------------

# A researched card runs on the write-up profile, so there is no research
# profile to link, and update removes the link an older install made to it.
case_install_links_the_profiles() {
  "$E" install >/dev/null || fail "install exited non-zero"
  for a in ocnus-write-up.md ocnus-build.md ocnus-defects.md; do
    is_link_to "$AG/$a" "$REPO/agents/$a" || fail "$a not linked into $AG"
    [ -f "$AG/$a" ] || fail "$a cannot be read through the link"
  done
  # The MCP config is handed to the agent by its path in the repo, not linked.
  [ ! -e "$AG/linear-mcp.json" ] && [ ! -L "$AG/linear-mcp.json" ] || fail "linked linear-mcp.json"
  [ ! -e "$AG/ocnus-research.md" ] && [ ! -L "$AG/ocnus-research.md" ] || fail "linked a research profile"
  ln -s "$REPO/agents/ocnus-research.md" "$AG/ocnus-research.md"
  out=$("$E" update --no-pull) || fail "update exited non-zero: $out"
  [ ! -L "$AG/ocnus-research.md" ] || fail "left an older install's link to the research profile"
  case $out in *"removed  agents/ocnus-research.md (no longer in the repo)"*) ;; *) fail "did not say the research profile's link was removed: $out" ;; esac
}

case_status_lists_the_profiles() {
  stub_core
  out=$("$E" status) && fail "status exited zero with no profiles linked"
  case $out in *"missing    agents/ocnus-write-up.md"*) ;; *) fail "status did not report the missing profile: $out" ;; esac
  case $out in *"Agents: $HOME/.claude/agents"*) ;; *) fail "status did not say where profiles are linked: $out" ;; esac
  "$E" install >/dev/null
  out=$("$E" status) || fail "status exited non-zero after install"
  case $out in *"linked     agents/ocnus-build.md"*) ;; *) fail "status did not list the linked profile: $out" ;; esac
  case $out in *linear-mcp*) fail "status lists linear-mcp.json: $out" ;; esac
}

case_update_removes_a_stale_profile_link() {
  own_copy agents
  "$E" install >/dev/null
  rm "$REPO/agents/ocnus-build.md"
  out=$("$E" update --no-pull) || fail "update exited non-zero"
  [ ! -L "$AG/ocnus-build.md" ] || fail "stale profile link left behind"
  [ -L "$AG/ocnus-write-up.md" ] || fail "a live profile link was removed"
  case $out in *"removed  agents/ocnus-build.md"*) ;; *) fail "did not say the stale link was removed: $out" ;; esac
}

case_someone_elses_agents_are_left_alone() {
  mkdir -p "$AG" "$TMP/elsewhere"
  echo mine > "$AG/mine.md"
  echo theirs > "$TMP/elsewhere/theirs.md"
  ln -s "$TMP/elsewhere/theirs.md" "$AG/theirs.md"
  ln -s "$TMP/elsewhere/gone.md" "$AG/dangling.md"
  echo mine > "$AG/ocnus-build.md"
  out=$("$E" install) || fail "install exited non-zero"
  "$E" update --no-pull >/dev/null
  [ "$(cat "$AG/mine.md")" = mine ] || fail "someone's own agent was changed"
  [ -L "$AG/theirs.md" ] || fail "someone else's agent link was removed"
  [ -L "$AG/dangling.md" ] || fail "someone else's dangling agent link was removed"
  [ "$(cat "$AG/ocnus-build.md")" = mine ] || fail "a real agent file was replaced"
  case $out in *"agents/ocnus-build.md (a real file is in the way"*) ;; *) fail "no warning about the real agent file: $out" ;; esac
}

# --- the settings file ------------------------------------------------------

# Fail unless the settings file gives every profile Opus at xhigh, and names
# no other profile.
settings_are_the_defaults() {
  local f=$HOME/.config/ocnus/settings.json p
  [ -f "$f" ] || { fail "there is no $f"; return; }
  [ "$(jq -r '.profiles | keys | join(" ")' "$f" 2>&1)" = "build reviewer verifier write-up" ] ||
    fail "the file does not name the four profiles: $(cat "$f")"
  for p in write-up build reviewer verifier; do
    [ "$(jq -r --arg p "$p" '.profiles[$p] | "\(.model) \(.effort)"' "$f" 2>&1)" = "opus xhigh" ] ||
      fail "$p is not on opus at xhigh: $(cat "$f")"
  done
}

case_install_makes_the_settings_file() {
  [ ! -e "$HOME/.config/ocnus/settings.json" ] || fail "the case started with a settings file"
  out=$("$E" install) || fail "install exited non-zero: $out"
  settings_are_the_defaults
  case $out in *"made     $HOME/.config/ocnus/settings.json"*) ;; *) fail "did not say it made the file: $out" ;; esac
}

# A case that only reads or changes the settings file is given it by
# settings_made (test/helpers/space.sh), not by starting install: the file it
# writes is install's, byte for byte and with the same mode, on a machine
# with none, and so it is under OCNUS_HOME.
case_settings_made_matches_install() {
  local row f
  for row in home ocnus-home; do
    if [ "$row" = ocnus-home ]; then export OCNUS_HOME=$TMP/elsewhere; fi
    f=${OCNUS_HOME:-$HOME/.config/ocnus}/settings.json
    "$E" install >/dev/null || fail "with $row, install exited non-zero"
    [ -f "$f" ] || { fail "with $row, install made no $f"; continue; }
    mv "$f" "$TMP/$row.install"
    settings_made
    cmp -s "$TMP/$row.install" "$f" ||
      fail "with $row, settings_made wrote another file than install:"$'\n'"$(diff "$TMP/$row.install" "$f")"
    [ "$(ls -l "$TMP/$row.install" | cut -c1-10)" = "$(ls -l "$f" | cut -c1-10)" ] ||
      fail "with $row, settings_made gave the file another mode than install: $(ls -l "$TMP/$row.install" "$f")"
  done
}

# A case that starts an agent, and checks nothing else install does, is given
# the skills and agent profiles it needs by claude_links_made
# (test/helpers/space.sh), not by starting install: in Claude Code's skills
# and agents folders, it makes each link install makes, to the same target,
# and no other, and so it does under CLAUDE_CONFIG_DIR. A skill folder with
# no SKILL.md is linked by neither.
case_claude_links_made_match_install() {
  local row way dir real=$HOME
  own_copy skills
  mkdir -p "$REPO/skills/no-skill-file"
  for row in home config-dir; do
    for way in install helper; do
      export HOME=$TMP/$row-$way
      if [ "$row" = config-dir ]; then export CLAUDE_CONFIG_DIR=$TMP/$row-$way/config; fi
      dir=${CLAUDE_CONFIG_DIR:-$HOME/.claude}
      if [ "$way" = install ]; then
        "$E" install >/dev/null || fail "with $row, install exited non-zero"
      else
        claude_links_made
      fi
      claude_links "$dir" > "$TMP/$row-$way.links"
    done
    unset CLAUDE_CONFIG_DIR
    grep -q '^agents/ocnus-build.md -> ' "$TMP/$row-install.links" || fail "with $row, install linked no build profile: $(cat "$TMP/$row-install.links")"
    grep -q '^skills/sdlc-build -> ' "$TMP/$row-install.links" || fail "with $row, install linked no sdlc-build skill: $(cat "$TMP/$row-install.links")"
    ! grep -q 'no-skill-file' "$TMP/$row-helper.links" || fail "with $row, claude_links_made linked a folder with no SKILL.md"
    cmp -s "$TMP/$row-install.links" "$TMP/$row-helper.links" ||
      fail "with $row, claude_links_made made other links than install:"$'\n'"$(diff "$TMP/$row-install.links" "$TMP/$row-helper.links")"
  done
  export HOME=$real
}
# Each link in the skills and agents folders of the Claude Code folder $1,
# a line each, sorted: its path in the folder and its target.
claude_links() {
  local f
  (cd "$1" && find skills agents -type l | LC_ALL=C sort | while IFS= read -r f; do printf '%s -> %s\n' "$f" "$(readlink "$f")"; done)
}

case_update_makes_a_missing_settings_file() {
  "$E" install >/dev/null
  rm "$HOME/.config/ocnus/settings.json"
  "$E" update --no-pull >/dev/null || fail "update exited non-zero"
  settings_are_the_defaults
}

# A file that is there is the human's, even one that is not valid settings.
case_install_and_update_leave_the_settings_file_alone() {
  local f=$HOME/.config/ocnus/settings.json before body
  mkdir -p "$HOME/.config/ocnus"
  for body in '{ "profiles" : {"build": {"effort":"high"}},
"mine": 1 }' 'not json at all'; do
    printf '%s' "$body" > "$f"
    before=$(cksum < "$f")
    out=$("$E" install 2>&1) || fail "install exited non-zero with the file '$body': $out"
    "$E" update --no-pull >/dev/null 2>&1 || fail "update exited non-zero with the file '$body'"
    [ "$(cksum < "$f")" = "$before" ] || fail "the file '$body' was changed: $(cat "$f")"
    case $out in *"made     "*settings.json*) fail "said it made a file that was there: $out" ;; esac
  done
}

# --- the review subagents ---------------------------------------------------

# The frontmatter of a profile, without its --- lines, and what comes after it.
front() { awk 'NR == 1 { next } $0 == "---" { exit } { print }' "$1"; }
body() { awk 'h >= 2 { print; next } $0 == "---" { h++ }' "$1"; }

# A clone writes the reviewer and the verifier into Claude Code's agents
# folder: the source in the repo, with the model and effort the settings file
# names for it, and a mark naming the source.
case_install_writes_the_review_profiles() {
  mkdir -p "$HOME/.config/ocnus"
  echo '{"profiles":{"reviewer":{"model":"sonnet","effort":"high"}}}' > "$HOME/.config/ocnus/settings.json"
  out=$("$E" install) || fail "install exited non-zero: $out"
  local spec p model effort src dst fm
  for spec in reviewer:sonnet:high verifier:opus:xhigh; do
    IFS=: read -r p model effort <<< "$spec"
    src=$REPO/.claude/profiles/ocnus-$p.md dst=$AG/ocnus-$p.md
    [ -f "$dst" ] && [ ! -L "$dst" ] || { fail "ocnus-$p.md was not written into $AG"; continue; }
    [ "$(body "$dst")" = "$(body "$src")" ] || fail "ocnus-$p.md does not have its source's instructions"
    [ -n "$(body "$dst")" ] || fail "ocnus-$p.md has no instructions"
    fm=$(front "$dst")
    grep -qx "model: $model" <<<"$fm" || fail "ocnus-$p.md is not on $model: $fm"
    grep -qx "effort: $effort" <<<"$fm" || fail "ocnus-$p.md is not at $effort: $fm"
    grep -qxF "# Written by ocnus from $src" <<<"$fm" || fail "ocnus-$p.md does not name its source: $fm"
    [ "$(printf '%s\n' "$fm" | grep -v -e '^model: ' -e '^effort: ' -e '^#')" = "$(front "$src")" ] ||
      fail "ocnus-$p.md does not keep its source's frontmatter: $fm"
    [ "$(printf '%s\n' "$fm" | grep -A1 '^tools:' | tail -n 1)" = "model: $model" ] || fail "the model does not come after the tools: $fm"
    case $out in *"wrote    agents/ocnus-$p.md ($model, $effort effort)"*) ;; *) fail "did not say it wrote ocnus-$p.md: $out" ;; esac
  done
  # A person's own reviewer has the plain names; ocnus takes neither.
  [ ! -e "$AG/reviewer.md" ] && [ ! -e "$AG/verifier.md" ] || fail "wrote reviewer.md or verifier.md"
  "$E" install >/dev/null || fail "a second install exited non-zero"
  out=$("$E" install) || fail "a third install exited non-zero"
  case $out in *"ocnus-reviewer"*) fail "a second install wrote the reviewer again: $out" ;; esac
}

# A review subagent is stale when the settings or its source have changed
# since it was written. update writes it again, and only it.
case_update_rewrites_a_stale_review_profile() {
  own_copy .claude/profiles
  stub_core
  "$E" install >/dev/null
  local f=$HOME/.config/ocnus/settings.json
  jq '.profiles.reviewer.effort = "high"' "$f" > "$f.new" && mv "$f.new" "$f"
  out=$("$E" status) && fail "status exited zero with a stale reviewer"
  case $out in *"stale      agents/ocnus-reviewer.md"*"written    agents/ocnus-verifier.md"*) ;; *) fail "status did not show the reviewer stale: $out" ;; esac
  out=$("$E" update --no-pull) || fail "update exited non-zero: $out"
  grep -qx 'effort: high' "$AG/ocnus-reviewer.md" || fail "the reviewer was not written at high: $(cat "$AG/ocnus-reviewer.md")"
  case $out in *"wrote    agents/ocnus-reviewer.md (opus, high effort)"*) ;; *) fail "did not say it wrote the reviewer: $out" ;; esac
  case $out in *"ocnus-verifier"*) fail "wrote the verifier, which was not stale: $out" ;; esac
  "$E" status >/dev/null || fail "status exited non-zero after update"
  echo "One more rule." >> "$REPO/.claude/profiles/ocnus-verifier.md"
  "$E" update --no-pull >/dev/null || fail "update exited non-zero"
  [ "$(tail -n 1 "$AG/ocnus-verifier.md")" = "One more rule." ] || fail "the verifier was not written again from its changed source"
}

# A file ocnus did not write is someone's own, and is never changed:
# one with no mark, or a link.
case_a_persons_reviewer_file_is_left_alone() {
  stub_core
  mkdir -p "$AG" "$TMP/elsewhere"
  printf -- '---\nname: ocnus-reviewer\nmodel: haiku\n---\nmine\n' > "$AG/ocnus-reviewer.md"
  echo theirs > "$TMP/elsewhere/verifier.md"
  ln -s "$TMP/elsewhere/verifier.md" "$AG/ocnus-verifier.md"
  echo mine > "$AG/reviewer.md"
  local before
  before=$(machine_snapshot | grep '/\.claude/agents/')
  out=$("$E" install) || fail "install exited non-zero: $out"
  "$E" update --no-pull >/dev/null || fail "update exited non-zero"
  "$E" profile set reviewer effort low >/dev/null || fail "profile set exited non-zero"
  [ "$(machine_snapshot | grep '/\.claude/agents/' | grep -v 'ocnus-build\|ocnus-defects\|ocnus-write-up')" = "$before" ] ||
    fail "a person's file was changed: $(machine_snapshot | grep '/\.claude/agents/')"
  case $out in *"skipped  agents/ocnus-reviewer.md (a file of your own is there"*) ;; *) fail "did not say the reviewer was skipped: $out" ;; esac
  case $out in *"skipped  agents/ocnus-verifier.md (a file of your own is there"*) ;; *) fail "did not say the verifier was skipped: $out" ;; esac
  out=$("$E" status) && fail "status exited zero with the review subagents skipped"
  case $out in *"skipped    agents/ocnus-reviewer.md"*) ;; *) fail "status did not show the reviewer skipped: $out" ;; esac
}

# Only a clone works on ocnus, so an npm install writes neither, and
# status does not list them.
case_npm_install_writes_no_review_profiles() {
  stub_core
  rmdir "$REPO/.git"
  out=$("$E" install) || fail "install exited non-zero: $out"
  [ ! -e "$AG/ocnus-reviewer.md" ] && [ ! -e "$AG/ocnus-verifier.md" ] || fail "an npm install wrote a review subagent"
  out=$("$E" status) || fail "status exited non-zero: $out"
  case $out in *ocnus-reviewer* | *ocnus-verifier*) fail "status lists the review subagents: $out" ;; esac
  "$E" profile set reviewer model sonnet >/dev/null || fail "profile set exited non-zero"
  [ ! -e "$AG/ocnus-reviewer.md" ] || fail "profile set wrote the reviewer on an npm install"
}

case_status_lists_the_review_profiles() {
  stub_core
  out=$("$E" status) && fail "status exited zero with nothing written"
  case $out in *"missing    agents/ocnus-reviewer.md"*"missing    agents/ocnus-verifier.md"*) ;; *) fail "status did not list them as missing: $out" ;; esac
  "$E" install >/dev/null
  out=$("$E" status) || fail "status exited non-zero after install: $out"
  case $out in *"written    agents/ocnus-reviewer.md"*"written    agents/ocnus-verifier.md"*) ;; *) fail "status did not list them as written: $out" ;; esac
}

# One ocnus wrote from a source that has left the repo is removed. One
# written from another clone is that clone's, and is left.
case_update_removes_a_review_profile_whose_source_is_gone() {
  own_copy .claude/profiles
  "$E" install >/dev/null
  printf -- '---\nname: ocnus-other\n# Written by ocnus from %s\n---\n' "$TMP/other/.claude/profiles/ocnus-other.md" > "$AG/ocnus-other.md"
  rm "$REPO/.claude/profiles/ocnus-verifier.md"
  out=$("$E" update --no-pull) || fail "update exited non-zero: $out"
  [ ! -e "$AG/ocnus-verifier.md" ] || fail "the verifier was left behind"
  [ -f "$AG/ocnus-reviewer.md" ] || fail "the reviewer was removed"
  [ -f "$AG/ocnus-other.md" ] || fail "another clone's file was removed"
  case $out in *"removed  agents/ocnus-verifier.md (no longer in the repo)"*) ;; *) fail "did not say the verifier was removed: $out" ;; esac
}

# A file that is not valid settings stops task new and task build, so status
# says so, on an npm install too.
case_status_says_the_settings_file_is_not_valid() {
  stub_core
  rmdir "$REPO/.git"
  "$E" install >/dev/null
  "$E" status >/dev/null || fail "status exited non-zero with valid settings"
  echo '{"profiles":{"build":{"effort":"extreme"}}}' > "$HOME/.config/ocnus/settings.json"
  out=$("$E" status) && fail "status exited zero with a broken settings file: $out"
  case $out in *"problem    $HOME/.config/ocnus/settings.json is not valid settings: the effort of build is \"extreme\""*) ;;
    *) fail "status did not say what is wrong with the file: $out" ;; esac
}

# --- status: billing ----------------------------------------------------------

# An Anthropic API key for these cases. No test reaches Anthropic.
STATUS_ANTHROPIC_KEY=sk-ant-api03-Status0123456789_abc-DEF

# Fail unless status printed the line $2, whole, saying $1 is missing.
status_said() {
  grep -qxF -- "$2" <<<"$out" || fail "status did not say $1: $out"
}

# status says which account the agents run on, below the Linear key, and
# whether an Anthropic API key is saved, never the key itself. Neither the
# subscription, with a key or without, nor the API with a key saved, is a
# problem. With a settings file it cannot read, which is a problem of its
# own, it says nothing of billing.
case_status_shows_billing() {
  local settings=$HOME/.config/ocnus/settings.json env=$HOME/.config/ocnus/.env
  local on_sub='  mode       subscription: every agent task new and task build start runs on the Claude subscription Claude Code is signed in to'
  local on_api='  mode       api: every agent task new and task build start runs on an Anthropic API key'
  local saved="  key        an Anthropic API key is saved in $env"
  stub_core
  "$E" install >/dev/null
  out=$("$E" status) || fail "status exited non-zero on the subscription with no key saved: $out"
  status_said "where billing is set" "Billing: $settings"
  case $out in *$'\n'"Linear key: "*$'\n'"Billing: $settings"$'\n'*) ;; *) fail "status did not say billing below the Linear key: $out" ;; esac
  status_said "it is on the subscription" "$on_sub"
  status_said "no key is saved" '  key        no Anthropic API key is saved, and the subscription needs none'
  case $out in *"Everything is in order."*) ;; *) fail "status did not say everything is in order: $out" ;; esac

  printf '%s\n' "$STATUS_ANTHROPIC_KEY" | "$E" billing key >/dev/null 2>&1 || fail "could not save a key"
  "$E" billing api >/dev/null || fail "could not set billing to api"
  out=$("$E" status) || fail "status exited non-zero on the API with a key saved: $out"
  status_said "it is on the API" "$on_api"
  status_said "the key is saved" "$saved"
  case $out in *"$STATUS_ANTHROPIC_KEY"*) fail "status printed the key: $out" ;; esac
  case $out in *"  problem "*) fail "status listed a problem on the API with a key saved: $out" ;; esac
  case $out in *"Everything is in order."*) ;; *) fail "status did not say everything is in order on the API: $out" ;; esac

  "$E" billing subscription >/dev/null || fail "could not set billing back to the subscription"
  out=$("$E" status) || fail "status exited non-zero on the subscription with a key saved: $out"
  status_said "it is on the subscription again" "$on_sub"
  status_said "the key is still saved" "$saved"

  echo '{"billing":"metered"}' > "$settings"
  out=$("$E" status) && fail "status exited zero with a billing it does not take: $out"
  case $out in *"problem    $settings is not valid settings: its \"billing\" is \"metered\""*) ;;
    *) fail "status did not say what is wrong with the file: $out" ;; esac
  case $out in *"Billing: "* | *"  mode       "*) fail "status said billing from a file it cannot read: $out" ;; esac
}

# On the API with no key saved, task new and task build stop before an agent
# starts, so status lists it as a problem, saying how to save one, and exits
# non-zero. A key exported in the shell is not a saved key.
case_status_says_api_without_a_key_is_a_problem() {
  local problem='  problem    no Anthropic API key is saved, so task new and task build stop before an agent starts. Save one with: ocnus billing key, or go back to the subscription with: ocnus billing subscription'
  stub_core
  "$E" install >/dev/null
  "$E" billing api >/dev/null 2>&1 || fail "could not set billing to api"
  out=$("$E" status) && fail "status exited zero on the API with no key saved: $out"
  status_said "it is on the API" '  mode       api: every agent task new and task build start runs on an Anthropic API key'
  status_said "the missing key is a problem" "$problem"
  [ "$(printf '%s\n' "$out" | grep -c '^  problem ')" = 1 ] || fail "status listed another problem: $out"
  case $out in *"Everything is in order."*) fail "status said everything is in order: $out" ;; esac
  out=$(ANTHROPIC_API_KEY=$STATUS_ANTHROPIC_KEY "$E" status) && fail "status took an exported key for a saved one: $out"
  status_said "the missing key is a problem with one exported" "$problem"
  # Saving one puts it in order.
  printf '%s\n' "$STATUS_ANTHROPIC_KEY" | "$E" billing key >/dev/null 2>&1 || fail "could not save a key"
  out=$("$E" status) || fail "status exited non-zero once a key was saved: $out"
}
