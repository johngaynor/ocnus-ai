# Tests for the gym: the gym mod (herdr/mods/gym), every agent in Herdr as a
# lifter on one open gym floor, who waits on you, who is done and which card
# each is on, and the gym layout (herdr/layouts/gym.json) that shows it. Who lifts and where each lifter stands is worked out in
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
# one, and anything that is not a list gives none. A lifter whose terminal
# has an ocnus.card label, as terminals() gives it, is labelled with its card
# ID, and the others, the chats, the agent by hand and one whose card label
# is empty, have none. main.js takes its lifters from agents() through
# liftersOf, with the labels from terminals(), and floor.js lifts while
# working and stands otherwise.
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
    const labels = labelsOf([
      { address: "w1:p1:t1", labels: { "ocnus.space": "ocnus", "ocnus.card": "LAB-1", "ocnus.tab": "LAB-1 a card" } },
      { address: "w2:p1:t1", labels: { "ocnus.space": "physiq", "ocnus.card": "PHY-9" } },
      { address: "w1:p2:t1", labels: { "ocnus.brainstorm": "ocnus", "ocnus.tab": "Brainstorm" } },
      { address: "w1:p3:t1", labels: { "ocnus.space": "ocnus", "ocnus.card": "" } },
      { address: "w3:p1:t1" },
      null,
    ]);
    const lifters = liftersOf(agents, labels);
    for (const l of lifters) console.log(l.address, l.working ? "lifts" : "stands", l.card ?? "no label");
    const state = newState();
    const outside = seat(state, lifters, META.stations.length, META.seats.length);
    console.log(lifters.map((l) => { const s = state.slots.get(l.address); return !s ? "none" : s.lobby ? "lobby" : "machine " + s.i; }).join(", "), "outside", outside.length);
    console.log([undefined, null, "x", {}].map((x) => JSON.stringify(liftersOf(x))).join(" "), JSON.stringify(liftersOf()));') ||
    { fail "$out"; return; }
  want='w1:p1:t1 lifts LAB-1
w2:p1:t1 stands PHY-9
w1:p2:t1 stands no label
w1:p3:t1 stands no label
w3:p1:t1 lifts no label
machine 0, machine 1, machine 2, machine 3, machine 4 outside 0
[] [] [] [] []'
  gym_wants "$want" "$out" "lifters.js does not make every agent a lifter that lifts only while working, labelled with its card"
  [ -f "$GYM/main.js" ] && [ -f "$GYM/floor.js" ] || { fail "there is no herdr/mods/gym/main.js or floor.js"; return; }
  code=$(grep -v '^ *//' "$GYM/main.js")
  grep -qF 'liftersOf(agents(), labelsOf(terminals()), this.waiting)' <<<"$code" ||
    fail "main.js does not take its lifters from agents() through liftersOf, with the labels from terminals()"
  grep -qF 'if (!l.card) return null;' "$GYM/floor.js" && grep -qF '.child(t(l.card, ' "$GYM/floor.js" ||
    fail "floor.js does not tag a lifter with its card ID, and only a lifter on a card"
  grep -qF 'const pose = l.working ? `w${liftFrame(l.address, now)}` : "i";' "$GYM/floor.js" ||
    fail "floor.js does not lift while working and stand otherwise"
}

# Where each lifter's state comes from, a row for each agent: on a card or
# on none, each of Herdr's statuses, and its card listed by task asks or not.
# An agent on a card waits on you while task asks lists a question for its
# card, in its space, and Herdr's status alone never makes it wait: it lifts
# while working, shows the check while done or idle, and stands with no mark
# while blocked. An agent with no card waits on you while Herdr says it is
# blocked, whatever task asks lists. Only a lifter that lifts is working.
# waitingOf takes the cards from task asks --all --json, as space/card,
# leaving out a space it could not list, and gives null, so that the floor
# keeps its last read, for anything that is not that answer.
case_gym_lifter_state_comes_from_task_asks_or_herdr() {
  local out want
  out=$(gym_js '
    const labels = labelsOf([
      { address: "card", labels: { "ocnus.space": "ocnus", "ocnus.card": "LAB-7" } },
      { address: "other-space", labels: { "ocnus.space": "physiq", "ocnus.card": "LAB-7" } },
      { address: "none", labels: { "ocnus.brainstorm": "ocnus" } },
    ]);
    const asks = (listed) => waitingOf({ spaces: [
      { space: "ocnus", questions: listed ? [{ card: "LAB-7", kind: "choice" }] : [] },
      { space: "physiq", error: "could not list" },
    ] });
    for (const address of ["card", "none"])
      for (const status of ["working", "blocked", "done", "idle"])
        for (const listed of [false, true]) {
          const l = lifterOf({ address, status }, labels, asks(listed));
          console.log(address, status, listed ? "listed" : "not listed", l.state, l.working ? "working" : "not working");
        }
    console.log("other space", lifterOf({ address: "other-space", status: "working" }, labels, asks(true)).state);
    const got = waitingOf({ spaces: [
      { space: "ocnus", questions: [{ card: "LAB-1" }, { card: "LAB-2", kind: "permission" }, { card: "" }, null] },
      { space: "physiq", questions: [{ card: "PHY-3" }] },
      { space: "demo", error: "not an ocnus space" },
      null,
    ] });
    console.log([...got].sort().join(" "));
    console.log([null, {}, { spaces: "x" }, "x"].map((x) => String(waitingOf(x))).join(" "));') ||
    { fail "$out"; return; }
  want='card working not listed working working
card working listed waiting not working
card blocked not listed standing not working
card blocked listed waiting not working
card done not listed done not working
card done listed waiting not working
card idle not listed done not working
card idle listed waiting not working
none working not listed working working
none working listed working working
none blocked not listed waiting not working
none blocked listed waiting not working
none done not listed done not working
none done listed done not working
none idle not listed done not working
none idle listed done not working
other space working
ocnus/LAB-1 ocnus/LAB-2 physiq/PHY-3
null null null null'
  gym_wants "$want" "$out" "lifters.js does not take each lifter's state from task asks for a card and from Herdr otherwise"
}

# The billboard counts the floor: how many lifters work and how many wait on
# you, of every lifter, those in the lobby and outside too, and 0 and 0 on an
# empty floor. floor.js writes the two numbers inside the billboard's box.
case_gym_billboard_counts_the_floor() {
  local out
  out=$(gym_js '
    const floor = [
      { state: "working" }, { state: "working" }, { state: "waiting" },
      { state: "done" }, { state: "standing" }, { state: "waiting" }, { state: "working" },
    ];
    console.log(JSON.stringify(counts(floor)), JSON.stringify(counts([])), JSON.stringify(counts()));') ||
    { fail "$out"; return; }
  gym_wants '{"working":3,"waiting":2} {"working":0,"waiting":0} {"working":0,"waiting":0}' "$out" \
    "counts does not count the lifters working and waiting on you"
  [ -f "$GYM/floor.js" ] || { fail "there is no herdr/mods/gym/floor.js"; return; }
  grep -qF '.child(t(`${n.working} working · ${n.waiting} waiting on you`' "$GYM/floor.js" ||
    fail "floor.js does not write the billboard's two numbers"
  grep -qF 'const bb = META.billboard;' "$GYM/floor.js" && grep -qF 'counts(lifters)' "$GYM/floor.js" ||
    fail "floor.js does not put the counts of the floor's lifters in META.billboard's box"
}

# The mod ships each sprite the floor can draw, as artNames names them, and
# nothing else in sprites3d/: the building, the car, the doors, each machine
# empty and with a lifter in the neutral shirt, or the purple one on the
# turfs, walking in each, sitting in the lobby, and agent-gym's two bubbles,
# 500 in all. The gym's data has the offsets of each but the bubbles, which
# floor.js draws 7 x 8 at the bubble mark of a lifter's spot. Each font in fonts/ has its OFL licence
# beside it.
case_gym_has_every_sprite_it_draws() {
  local out names files f lic
  out=$(gym_js '
    const names = artNames(META);
    console.log(names.length, names.filter((n) => !SPR[n]).join(" ") || "every one has offsets", JSON.stringify(BUBBLES));
    for (const n of names) console.log(n);') || { fail "$out"; return; }
  gym_wants '500 bubble-blocked bubble-done {"waiting":"bubble-blocked","done":"bubble-done"}' "$(head -n 1 <<<"$out")" \
    "artNames does not name the 500 sprites, each with its offsets in gym3d-data.js but the two bubbles"
  names=$(tail -n +2 <<<"$out" | LC_ALL=C sort)
  files=$(ls "$GYM/sprites3d" 2>/dev/null | sed 's/\.svg$//' | LC_ALL=C sort)
  [ "$names" = "$files" ] || fail "herdr/mods/gym/sprites3d does not hold the sprites artNames names, and only those (< named, not there; > there, not named):
$(diff <(printf '%s\n' "$names") <(printf '%s\n' "$files"))"
  grep -qF 'const ART = new Set(artNames(META));' "$GYM/floor.js" || fail "floor.js does not draw from the sprites artNames names"
  grep -qF 'const marks = s.lobby ? META.seat : META.kinds[`${spot.t}${spot.face}`];' "$GYM/floor.js" &&
    grep -qF 'if (BUBBLES[l.state]) over.push(bubble(S, BUBBLES[l.state], ax + marks.bubble[0], ay + marks.bubble[1]));' "$GYM/floor.js" ||
    fail "floor.js does not draw a waiting or done lifter's bubble at its spot's bubble mark"
  for f in bubble-blocked.svg bubble-done.svg; do
    grep -qF '<svg xmlns="http://www.w3.org/2000/svg" width="7" height="8" viewBox="0 0 7 8"' "$GYM/sprites3d/$f" 2>/dev/null ||
      fail "herdr/mods/gym/sprites3d/$f is not agent-gym's bubble, 7 x 8"
  done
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
# lifters, at the sooner turn. main.js's clock notifies only once that time
# has come, which floor.js sets from nextChange as it draws, and its only
# other notify is after a read of the questions that changed what it read.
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
  [ "$(grep -c 'notify()' <<<"$code")" = 3 ] && grep -qF 'if (Date.now() >= this.g3.next) cx.notify();' <<<"$code" &&
    grep -qF 'if (changed) cx.notify();' <<<"$code" ||
    fail "main.js does not notify only once the floor's next change has come, or once a read changed what it read"
  grep -qF 'st.next = o.sample ? Infinity : nextChange(drawn, now);' "$GYM/floor.js" ||
    fail "floor.js does not set when the floor next changes from nextChange"
}

# --- the questions ----------------------------------------------------------

# main.js reads the questions that wait on you with `ocnus task asks --all
# --json`, and no file of the mod reads agent-gym's hooks: no agent-gym.*
# label, and none of its state file. It reads again at most 3 s apart, at
# once when an agent's status changes, on the clock's tick, and only while
# the window is shown. A read that fails keeps the last read and shows what
# ocnus said at the floor's foot.
case_gym_reads_often_enough_and_no_hooks() {
  local code f ms tick hooks
  [ -f "$GYM/main.js" ] && [ -f "$GYM/floor.js" ] || { fail "there is no herdr/mods/gym/main.js or floor.js"; return; }
  code=$(grep -v '^ *//' "$GYM/main.js")
  grep -qF 'await this.ocnus(["task", "asks", "--all", "--json"]);' <<<"$code" ||
    fail "main.js does not read the questions with ocnus task asks --all --json"
  ms=$(sed -nE 's/^const READ_MS = ([0-9]+);$/\1/p' <<<"$code")
  [ -n "$ms" ] && [ "$ms" -le 3000 ] || fail "main.js does not read the questions again at most 3 s apart: READ_MS is ${ms:-not set}"
  grep -qF 'if (statuses === this.statuses && Date.now() - this.readAt < READ_MS) return;' <<<"$code" &&
    grep -qF 'const statuses = statusesOf(agents());' <<<"$code" ||
    fail "main.js does not read again once READ_MS has passed or an agent's status has changed"
  grep -qF 'if (this.busy || appWindow()?.visible === false) return;' <<<"$code" ||
    fail "main.js reads the questions while the window is hidden"
  tick=$(grep -A3 'cx.timer.every(TICK_MS' <<<"$code")
  grep -qF 'this.look(cx);' <<<"$tick" ||
    fail "main.js does not look on each tick of its clock, to read at once when a status changes"
  grep -qF 'let waiting = this.waiting;' <<<"$code" && grep -qF 'if (got) waiting = got;' <<<"$code" ||
    fail "main.js does not keep the last read when one fails"
  grep -qF 'error: sample ? SAMPLE_ERROR : this.error' <<<"$code" && grep -qF '.when(!!o.error, (e) => e.child(foot(o.error)))' "$GYM/floor.js" ||
    fail "the floor does not say at its foot what ocnus said when a read failed"
  for f in "$GYM"/*.js; do
    hooks=$(grep -v '^ *//' "$f" | grep -E 'agent-gym\.|state\.json|entourage')
    [ -z "$hooks" ] || fail "herdr/mods/gym/${f##*/} reads agent-gym's hooks: $(head -n 1 <<<"$hooks")"
  done
}

# --- look only --------------------------------------------------------------

# The gym is look only: no file of the mod handles a click or a press, runs
# a command but ocnus, and readlink for the PATH fallback, opens an overlay,
# shares or writes anything or picks a folder, and only main.js takes
# anything from Herdr: agents(), terminals() for their labels, exec and
# appHome to read the questions, and what it needs to draw. Its folder has
# none of agent-gym's hooks, sample, panels, lists, meters, 2D floor or 2D
# sprites, and the layout has no toast.
case_gym_is_look_only() {
  local f code bad calls
  [ -f "$GYM/main.js" ] || { fail "there is no herdr/mods/gym/main.js"; return; }
  for f in "$GYM"/*.js; do
    code=$(grep -v '^ *//' "$f")
    for bad in on_click on_mouse_down on_mouse_up on_scroll hc\( openOverlay setShared pickFolder writeTextFile setAgentOrder; do
      ! grep -qF "$bad" <<<"$code" || fail "herdr/mods/gym/${f##*/} has $bad, so the gym is not look only"
    done
    ! grep -qE '(^|[^A-Za-z0-9_.])run\(' <<<"$code" || fail "herdr/mods/gym/${f##*/} runs a command with run("
    # Every exec runs this.cmd, which is ocnus, or readlink, and only in main.js.
    calls=$(grep -oE '(^|[^A-Za-z0-9_.])exec\([^,)]*' <<<"$code" | sed -E 's/^[^e]*exec\(//' | sort -u)
    if [ "${f##*/}" = main.js ]; then
      [ "$calls" = "$(printf '"readlink"\nthis.cmd')" ] ||
        fail "main.js runs with exec more than ocnus, as this.cmd, and readlink: $(tr '\n' ' ' <<<"$calls")"
    else
      [ -z "$calls" ] || fail "herdr/mods/gym/${f##*/} runs a command with exec"
    fi
  done
  grep -qE '^ *this\.cmd = "ocnus";' "$GYM/main.js" && grep -qF 'this.cmd = `${at.slice(0, -LINKED_AT.length)}/cli/ocnus`;' "$GYM/main.js" &&
    [ "$(grep -c 'this\.cmd = ' "$GYM/main.js")" = 2 ] ||
    fail "main.js's this.cmd is something other than ocnus on the PATH or the linked copy's cli/ocnus"
  [ "$(grep -h 'from "herdr"' "$GYM"/*.js)" = 'import { agents, appHome, checking, exec, terminals, window as appWindow } from "herdr";' ] ||
    fail "the mod takes from Herdr more than agents, appHome, checking, exec, terminals and window, or not in main.js alone: $(grep -h 'from "herdr"' "$GYM"/*.js)"
  for f in hooks sprites sample.json cpu.js usage.js panel.js list.js models.js data.js floor3d.js; do
    [ ! -e "$GYM/$f" ] || fail "herdr/mods/gym has agent-gym's $f"
  done
  ! jq -e 'has("toast")' "$ROOT/herdr/layouts/gym.json" >/dev/null 2>&1 || fail "gym.json has a toast"
}
