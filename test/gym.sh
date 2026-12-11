# Tests for the gym: the gym mod (herdr/mods/gym), every agent in Herdr as a
# lifter on one open gym floor, and the gym layout (herdr/layouts/gym.json)
# that shows it. Who lifts and where each lifter stands is worked out in
# lifters.js, which imports nothing, so node runs it here, with the gym's data
# beside it. What main.js and floor.js draw is read from their source, since
# only Herdr can run them. That install, update and status link the layout is
# in test/install.sh, and that showcase places the mod is
# case_showcase_places_every_mod there. Sourced by test/run.sh.

GYM=$ROOT/herdr/mods/gym

# node, which runs lifters.js: the binary of the one on the PATH the run
# starts with, as test/layout-switch.sh finds it. setup narrows the PATH to
# /usr/bin and /bin, where node rarely is. Empty when there is no node.
NODE=$(node -p 'process.execPath' 2>/dev/null) || NODE=

# gym_js <checks>: what node prints for the checks, which are JavaScript run
# after lifters.js and gym3d-data.js as one module, so they call what those
# export by name, META among it. Fails, saying why, when there is no node, no
# lifters.js or no gym3d-data.js.
gym_js() {
  local f
  [ -n "$NODE" ] ||
    { echo "there is no node on the PATH the tests started with, and it takes one to run lifters.js"; return 1; }
  for f in lifters.js gym3d-data.js; do
    [ -f "$GYM/$f" ] || { echo "there is no herdr/mods/gym/$f"; return 1; }
  done
  { cat "$GYM/lifters.js" "$GYM/gym3d-data.js"; printf '\n%s\n' "$1"; } | "$NODE" --input-type=module 2>&1
}

# Fail, with the diff, unless $2, what node printed, is $1.
gym_wants() {
  [ "$2" = "$1" ] || fail "$3 (< is wanted, > is what it gave):
$(diff <(printf '%s\n' "$1") <(printf '%s\n' "$2"))"
}

# --- the layout -------------------------------------------------------------

# gym is the floor alone: a row of one shown block of the gym mod, which
# drags the window and has no props, beside the names mod in a block 1px
# wide, as on vibe, and nothing else, with no toast. It keeps agent-gym's
# look, with no titlebar and its pixel font, and its picture for Herdr's
# Settings is gym.svg beside it.
case_gym_layout_places_the_floor() {
  local layout=$ROOT/herdr/layouts/gym.json svg=$ROOT/herdr/layouts/gym.svg
  [ -f "$layout" ] || { fail "there is no herdr/layouts/gym.json"; return; }
  jq -e 'type == "object"' "$layout" >/dev/null 2>&1 || { fail "herdr/layouts/gym.json is not a JSON object"; return; }
  jq -e '.type == "row" and ([.children[]? | [.id, .type, .content, (.hidden // false), (.window_drag // false), .size]]
      == [["gym", "block", {mod: "gym"}, false, true, {weight: 1}], ["names", "block", {mod: "names"}, false, false, {px: 1}]])' \
    "$layout" >/dev/null ||
    fail "gym.json's root is not a row of a shown block of the gym mod, with no props, weight 1, that drags the window, then the names mod in a block 1px wide: $(jq -c '[.type, [.children[]?]]' "$layout")"
  [ "$(jq -c '[.. | objects | .mod? | strings]' "$layout")" = '["gym","names"]' ] ||
    fail "gym.json places mods other than gym and names, once each: $(jq -c '[.. | objects | .mod? | strings]' "$layout")"
  ! jq -e 'has("toast")' "$layout" >/dev/null || fail "gym.json has a toast: $(jq -c '.toast' "$layout")"
  [ "$(jq -c '[.titlebar, .ui_font]' "$layout")" = '["none","Pixelify Sans"]' ] ||
    fail "gym.json does not have no titlebar and Pixelify Sans as its ui_font: $(jq -c '[.titlebar, .ui_font]' "$layout")"
  [ "$(jq -r '.preview' "$layout")" = layouts/gym.svg ] || fail "gym.json's preview is not layouts/gym.svg: $(jq -c '.preview' "$layout")"
  [ -f "$svg" ] || { fail "there is no herdr/layouts/gym.svg"; return; }
  case $(head -c 4 "$svg") in '<svg') ;; *) fail "herdr/layouts/gym.svg does not open with <svg: $(head -c 40 "$svg")" ;; esac
}

# --- the lifters ------------------------------------------------------------

# Every agent agents() lists is a lifter on the floor, whatever it is: agents
# on cards in two spaces, a Brainstorm chat, an Orchestrate chat and an agent
# started by hand, with no tab name or title, each with one of Herdr's
# statuses. Only the working ones lift; the rest stand. Each one gets a
# machine. An entry with no address is no lifter, an address listed twice is
# one, and anything that is not a list gives none. main.js takes its lifters
# from agents() through liftersOf, and floor.js lifts while working and
# stands otherwise.
case_gym_puts_every_agent_on_the_floor() {
  local out want code
  out=$(gym_js '
    const agents = [
      { address: "w1:p1:t1", space: "s1", space_name: "ocnus", tab_name: "LAB-1 a card", title: "build", status: "working" },
      { address: "w2:p1:t1", space: "s2", space_name: "physiq", tab_name: "PHY-9 a card", title: "review", status: "blocked" },
      { address: "w1:p2:t1", space: "s1", space_name: "ocnus", tab_name: "Brainstorm", title: "chat", status: "done" },
      { address: "w1:p3:t1", space: "s1", space_name: "ocnus", tab_name: "Orchestrate", title: "chat", status: "idle" },
      { address: "w3:p1:t1", space: "s3", space_name: "", tab_name: "", title: "", status: "working" },
      { space: "s1", status: "working" },
      { address: "w1:p1:t1", status: "working" },
    ];
    const lifters = liftersOf(agents);
    for (const l of lifters) console.log(l.address, l.working ? "lifts" : "stands");
    const state = newState();
    const outside = seat(state, lifters, META.stations.length, META.seats.length);
    console.log(lifters.map((l) => { const s = state.slots.get(l.address); return !s ? "none" : s.lobby ? "lobby" : "machine " + s.i; }).join(", "), "outside", outside.length);
    console.log([undefined, null, "x", {}].map((x) => JSON.stringify(liftersOf(x))).join(" "), JSON.stringify(liftersOf()));') ||
    { fail "$out"; return; }
  want='w1:p1:t1 lifts
w2:p1:t1 stands
w1:p2:t1 stands
w1:p3:t1 stands
w3:p1:t1 lifts
machine 0, machine 1, machine 2, machine 3, machine 4 outside 0
[] [] [] [] []'
  gym_wants "$want" "$out" "lifters.js does not make every agent a lifter that lifts only while working"
  [ -f "$GYM/main.js" ] && [ -f "$GYM/floor.js" ] || { fail "there is no herdr/mods/gym/main.js or floor.js"; return; }
  code=$(grep -v '^ *//' "$GYM/main.js")
  grep -qF 'liftersOf(agents())' <<<"$code" || fail "main.js does not take its lifters from agents() through liftersOf"
  grep -qF 'const pose = l.working ? `w${liftFrame(l.address, now)}` : "i";' "$GYM/floor.js" ||
    fail "floor.js does not lift while working and stand otherwise"
}

# The mod ships each sprite the floor can draw, as artNames names them, and
# nothing else in sprites3d/: the building, the car, the doors, each machine
# empty and with a lifter in the neutral shirt, or the purple one on the
# turfs, walking in each, and sitting in the lobby, 498 in all. The gym's
# data has the offsets of each. Each font in fonts/ has its OFL licence
# beside it.
case_gym_has_every_sprite_it_draws() {
  local out names files f lic
  out=$(gym_js '
    const names = artNames(META);
    console.log(names.length, names.filter((n) => !SPR[n]).join(" ") || "every one has offsets");
    for (const n of names) console.log(n);') || { fail "$out"; return; }
  gym_wants '498 every one has offsets' "$(head -n 1 <<<"$out")" "artNames does not name the 498 sprites, each with its offsets in gym3d-data.js"
  names=$(tail -n +2 <<<"$out" | LC_ALL=C sort)
  files=$(ls "$GYM/sprites3d" 2>/dev/null | sed 's/\.svg$//' | LC_ALL=C sort)
  [ "$names" = "$files" ] || fail "herdr/mods/gym/sprites3d does not hold the sprites artNames names, and only those (< named, not there; > there, not named):
$(diff <(printf '%s\n' "$names") <(printf '%s\n' "$files"))"
  grep -qF 'const ART = new Set(artNames(META));' "$GYM/floor.js" || fail "floor.js does not draw from the sprites artNames names"
  for f in PixelifySans-Regular.ttf PixelifySans-Bold.ttf PressStart2P-Regular.ttf; do
    [ -f "$GYM/fonts/$f" ] || fail "there is no herdr/mods/gym/fonts/$f"
    lic=$GYM/fonts/OFL-${f%%-*}.txt
    grep -qF 'SIL OPEN FONT LICENSE' "$lic" 2>/dev/null || fail "fonts/$f has no OFL licence beside it, fonts/${lic##*/}"
  done
}

# One open floor, a row each: lifters from different spaces and cards take
# the first free machines; a lifter keeps its machine while others come and
# go, and the machine is free again once its lifter has gone, for the next
# one; with every machine taken, the 33rd to 40th go to the lobby's seats and
# the rest are counted outside; and once a machine is free again, the first
# lifter in the lobby takes it, and the first one outside its seat. Each row
# goes on from the row before.
case_gym_seats_each_agent_on_one_open_floor() {
  local out want
  out=$(gym_js '
    const st = newState();
    const L = (names) => names.map((n) => ({ address: n, working: true }));
    const where = (names) => names.map((n) => { const s = st.slots.get(n); return n + "=" + (!s ? "out" : (s.lobby ? "l" : "m") + s.i); }).join(" ");
    const row = (names) => { const out = seat(st, L(names), META.stations.length, META.seats.length); return where(names) + " | outside " + out.length; };
    console.log(META.stations.length, META.seats.length);
    console.log(row(["ocnus-a", "physiq-b", "brainstorm-c"]));
    console.log(row(["ocnus-a", "brainstorm-c", "hand-d"]));
    console.log(row(["hand-d", "ocnus-a", "brainstorm-c", "late-e"]));
    const many = Array.from({ length: 45 }, (_, i) => "n" + (i + 1));
    st.slots.clear();
    seat(st, L(many), META.stations.length, META.seats.length);
    console.log(where(["n1", "n32", "n33", "n40", "n41", "n45"]), "| outside", seat(st, L(many), META.stations.length, META.seats.length).length);
    const out = seat(st, L(many.filter((n) => n !== "n5")), META.stations.length, META.seats.length);
    console.log(where(["n4", "n6", "n33", "n34", "n41", "n42"]), "| outside", out.length);') ||
    { fail "$out"; return; }
  want='32 8
ocnus-a=m0 physiq-b=m1 brainstorm-c=m2 | outside 0
ocnus-a=m0 brainstorm-c=m2 hand-d=m1 | outside 0
hand-d=m1 ocnus-a=m0 brainstorm-c=m2 late-e=m3 | outside 0
n1=m0 n32=m31 n33=l0 n40=l7 n41=out n45=out | outside 5
n4=m3 n6=m5 n33=m4 n34=l1 n41=l0 n42=out | outside 4'
  gym_wants "$want" "$out" "lifters.js does not seat the lifters on one open floor"
}

# --- redraws ----------------------------------------------------------------

# The floor is redrawn by the clock only when it changes by itself, since
# every redraw of a mod redraws the whole window. A row each, of what is
# drawn: nobody, or lifters who all stand, are never redrawn by it (never);
# a lifter arriving is redrawn at once (now); a working lifter is redrawn
# when its lift turns to its other frame, and not before; and of two working
# lifters, at the sooner turn. main.js notifies only once that time has come,
# which floor.js sets from nextChange as it draws.
case_gym_redraws_only_when_the_floor_changes() {
  local out want code
  out=$(gym_js '
    const now = 1000000;
    const at = (drawn) => { const t = nextChange(drawn, now); return t === Infinity ? "never" : t === now ? "now" : "later"; };
    const turns = (a) => { const t = nextChange([{ address: a, working: true }], now);
      return t > now && liftFrame(a, t) !== liftFrame(a, now) && liftFrame(a, t - 1) === liftFrame(a, now) ? "turns then" : "wrong turn at " + t; };
    console.log(at([]));
    console.log(at([{ address: "a", working: false }, { address: "b", working: false }]));
    console.log(at([{ address: "a", working: false, arriving: true }]));
    console.log(at([{ address: "a", working: true }]), turns("a"), turns("w1:p1:t1"), turns("w2:p3:t1"));
    const two = nextChange([{ address: "a", working: true }, { address: "w2:p3:t1", working: true }], now);
    console.log(two === Math.min(nextChange([{ address: "a", working: true }], now), nextChange([{ address: "w2:p3:t1", working: true }], now)) ? "the sooner" : "not the sooner");') ||
    { fail "$out"; return; }
  want='never
never
now
later turns then turns then turns then
the sooner'
  gym_wants "$want" "$out" "lifters.js does not say the floor changes by itself only while a lifter works or arrives"
  [ -f "$GYM/main.js" ] && [ -f "$GYM/floor.js" ] || { fail "there is no herdr/mods/gym/main.js or floor.js"; return; }
  code=$(grep -v '^ *//' "$GYM/main.js")
  [ "$(grep -c 'notify()' <<<"$code")" = 2 ] && grep -qF 'if (Date.now() >= this.g3.next) cx.notify();' <<<"$code" ||
    fail "main.js's clock does not notify only once the floor's next change has come"
  grep -qF 'st.next = o.sample ? Infinity : nextChange(drawn, now);' "$GYM/floor.js" ||
    fail "floor.js does not set when the floor next changes from nextChange"
}

# --- look only --------------------------------------------------------------

# The gym is look only: no file of the mod handles a click or a press, runs
# a command, opens an overlay, shares or writes anything or picks a folder,
# and only main.js takes anything from Herdr, agents() and what it needs to
# draw. Its folder has none of agent-gym's hooks, sample, panels, lists,
# meters or 2D floor, and the layout has no toast.
case_gym_is_look_only() {
  local f code bad
  [ -f "$GYM/main.js" ] || { fail "there is no herdr/mods/gym/main.js"; return; }
  for f in "$GYM"/*.js; do
    code=$(grep -v '^ *//' "$f")
    for bad in on_click on_mouse_down on_mouse_up on_scroll exec\( hc\( openOverlay setShared pickFolder writeTextFile setAgentOrder; do
      ! grep -qF "$bad" <<<"$code" || fail "herdr/mods/gym/${f##*/} has $bad, so the gym is not look only"
    done
    ! grep -qE '(^|[^A-Za-z0-9_.])run\(' <<<"$code" || fail "herdr/mods/gym/${f##*/} runs a command with run("
  done
  [ "$(grep -h 'from "herdr"' "$GYM"/*.js)" = 'import { agents, checking, window as appWindow } from "herdr";' ] ||
    fail "the mod takes from Herdr more than agents, checking and window, or not in main.js alone: $(grep -h 'from "herdr"' "$GYM"/*.js)"
  for f in hooks sprites sample.json cpu.js usage.js panel.js list.js models.js data.js floor3d.js; do
    [ ! -e "$GYM/$f" ] || fail "herdr/mods/gym has agent-gym's $f"
  done
  ! jq -e 'has("toast")' "$ROOT/herdr/layouts/gym.json" >/dev/null 2>&1 || fail "gym.json has a toast"
}
