# Tests for the Layout dropdown, the layout-switch mod
# (herdr/mods/layout-switch): which layouts it offers, what it draws and
# switches to, and what its docs say. Which layouts it offers is worked out in
# shown.js, which imports nothing, so node runs it here. What main.js draws
# is read from its source, since only Herdr can run it. That install, update
# and status link it is in test/install.sh. Sourced by test/run.sh.

LAYOUT_SWITCH=$ROOT/herdr/mods/layout-switch

# node, which runs shown.js: the binary of the one on the PATH the run starts
# with, as test/memory.sh finds it. setup narrows the PATH to /usr/bin and
# /bin, where node rarely is. Empty when there is no node.
NODE=$(node -p 'process.execPath' 2>/dev/null) || NODE=

# shown_js <checks>: what node prints for the checks, which are JavaScript
# run after shown.js as one module, so they call what it exports by name.
# Fails, saying why, when there is no node or no shown.js.
shown_js() {
  [ -n "$NODE" ] ||
    { echo "there is no node on the PATH the tests started with, and it takes one to run shown.js"; return 1; }
  [ -f "$LAYOUT_SWITCH/shown.js" ] || { echo "there is no herdr/mods/layout-switch/shown.js"; return 1; }
  { cat "$LAYOUT_SWITCH/shown.js"; printf '\n%s\n' "$1"; } | "$NODE" --input-type=module 2>&1
}

# The mod's code in the files named, without the lines that are comments.
layout_switch_code() {
  local f
  for f in "$@"; do grep -v '^ *//' "$LAYOUT_SWITCH/$f"; done
}

# --- the layouts it offers --------------------------------------------------

# The dropdown offers every layout Herdr knows but Herdr's stock win98
# ("Herdr 98"), which is not part of ocnus: Herdr's own main and terminals,
# ocnus's default, showcase and vibe, and any layout the human makes, such as
# mine, in the order layouts() gives them. win98 is left out wherever it
# comes in that order, and only win98: a name that merely holds it stays. A
# list it is not given gives no layouts.
case_layout_switch_offers_every_layout_but_win98() {
  local out want
  out=$(shown_js '
    console.log(JSON.stringify(HIDDEN));
    for (const names of [
      ["main", "terminals", "default", "showcase", "vibe", "win98"],
      ["win98", "main", "terminals", "default", "showcase", "vibe"],
      ["main", "win98", "terminals", "default", "showcase", "vibe", "mine"],
      ["vibe", "showcase", "default", "terminals", "main"],
      ["win98"],
      ["win98-mine", "Win98", "mine"],
      [],
    ]) console.log(JSON.stringify(shown(names)));
    console.log([undefined, null, "win98", {}].map((x) => JSON.stringify(shown(x))).join(" "), JSON.stringify(shown()));') ||
    { fail "$out"; return; }
  want='["win98"]
["main","terminals","default","showcase","vibe"]
["main","terminals","default","showcase","vibe"]
["main","terminals","default","showcase","vibe","mine"]
["vibe","showcase","default","terminals","main"]
[]
["win98-mine","Win98","mine"]
[]
[] [] [] [] []'
  [ "$out" = "$want" ] || fail "shown.js does not offer the layouts it should (< is wanted, > is what it gave):
$(diff <(printf '%s\n' "$want") <(printf '%s\n' "$out"))"
}

# --- what it draws ----------------------------------------------------------

# main.js draws the menu's rows, and sizes the popup it opens, from one list,
# shown(layouts()): a row for each layout it offers, each 28px tall, and
# 10px for the padding round them, so the menu is just tall enough for its
# rows, with none left empty where win98 was. No layouts() call is left that
# shown() does not wrap. shown.js imports nothing, and reads nothing of the
# process it runs in, so node runs it as Herdr does.
case_layout_switch_draws_and_sizes_the_menu_from_the_layouts_it_offers() {
  local f=$LAYOUT_SWITCH/main.js code menu from all wrapped
  [ -f "$f" ] || { fail "there is no herdr/mods/layout-switch/main.js"; return; }
  [ -f "$LAYOUT_SWITCH/shown.js" ] || { fail "there is no herdr/mods/layout-switch/shown.js"; return; }
  code=$(layout_switch_code main.js)
  grep -qF 'const ROW = 28;' <<<"$code" || fail "main.js does not have: const ROW = 28;"
  grep -qF 'height: shown(layouts()).length * ROW + 10,' <<<"$code" ||
    fail "the popup's height in main.js is not shown(layouts()).length * ROW + 10, from the list the menu draws"
  menu=$(awk '/^  menu\(\) \{/{ on = 1 } on { print } on && /^  }/{ exit }' <<<"$code")
  [ -n "$menu" ] || { fail "main.js has no menu()"; return; }
  grep -qF 'shown(layouts()).map((name) =>' <<<"$menu" ||
    fail "menu() does not draw a row for each layout in shown(layouts()): $menu"
  all=$(grep -oF 'layouts()' <<<"$code" | wc -l | tr -d ' ')
  wrapped=$(grep -oF 'shown(layouts())' <<<"$code" | wc -l | tr -d ' ')
  [ "$all" = "$wrapped" ] ||
    fail "main.js calls layouts() $all times, and only $wrapped of them through shown(), so win98 is offered or counted somewhere"
  from=$(sed -n 's/^import .* from "\(.*\)";$/\1/p' <<<"$code" | LC_ALL=C sort | tr '\n' ' ')
  [ "$from" = './shown.js gpui-base gpui-kit herdr ' ] ||
    fail "main.js imports from something other than Herdr's modules and shown.js: $from"
  grep -qE '^import \{ shown \} from "\./shown\.js";$' <<<"$code" ||
    fail "main.js does not import shown from ./shown.js"
  ! grep -qE '^import |require\(|process\.' <<<"$(layout_switch_code shown.js)" ||
    fail "shown.js imports something, or reads the process it runs in, so node cannot run it as Herdr does"
}

# The button names the current layout as Herdr shares it, whichever it is,
# with nothing left out, so a current win98, picked from Herdr's own palette,
# still shows as win98. A row picked in the menu closes it and switches to
# its layout whenever it is not the current one, so the menu switches away
# from win98 as from any other layout.
case_layout_switch_shows_a_current_win98_and_switches_away_from_it() {
  local code button menu
  [ -f "$LAYOUT_SWITCH/main.js" ] || { fail "there is no herdr/mods/layout-switch/main.js"; return; }
  code=$(layout_switch_code main.js)
  button=$(awk '/^  button\(\) \{/{ on = 1 } on { print } on && /^  }/{ exit }' <<<"$code")
  menu=$(awk '/^  menu\(\) \{/{ on = 1 } on { print } on && /^  }/{ exit }' <<<"$code")
  [ -n "$button" ] || { fail "main.js has no button()"; return; }
  [ -n "$menu" ] || { fail "main.js has no menu()"; return; }
  grep -qF 'const current = shared("layout") ?? "main";' <<<"$button" ||
    fail "button() does not take the current layout from shared(\"layout\"): $button"
  grep -qF '.child(String(current))' <<<"$button" ||
    fail "button() does not name the current layout as it is: $button"
  ! grep -qE 'shown|HIDDEN' <<<"$(grep -F 'current' <<<"$button")" ||
    fail "button() passes the current layout through shown.js, so a current win98 would not show: $button"
  grep -qF 'const current = shared("layout") ?? "main";' <<<"$menu" ||
    fail "menu() does not take the current layout from shared(\"layout\"): $menu"
  grep -qF 'if (name !== current) run("layout.switch", { name });' <<<"$menu" ||
    fail "a row picked in menu() does not switch to its layout whenever it is not the current one: $menu"
}

# --- the docs ---------------------------------------------------------------

# The mod's docs file says the dropdown leaves out Herdr's stock win98, Herdr
# 98, and why: it is hidden, not deleted, since Herdr writes it again on every
# start. It says a current win98 still shows on the button and can be
# switched away from, and that Herdr's own command palette and settings still
# offer it. A sentence may wrap onto the next line, so the file is read as
# one.
case_layout_switch_docs_say_win98_is_left_out() {
  local f=$ROOT/herdr/guide/mods/layout-switch.md text want
  [ -f "$f" ] || { fail "there is no herdr/guide/mods/layout-switch.md"; return; }
  text=$(tr '\n' ' ' < "$f")
  for want in '`win98`' 'Herdr 98' 'leaves out' 'not part of ocnus' 'hidden, not deleted' 'every start' \
    'button still says so' 'switches away from it' 'command palette' 'settings' '`shown.js`'; do
    case $text in *"$want"*) ;; *) fail "herdr/guide/mods/layout-switch.md does not say: $want" ;; esac
  done
}
