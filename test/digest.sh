# Tests for the Shipped section (herdr/mods/digest), which shows a day's
# digest of what shipped, from `ocnus task digest --all --json`, and steps
# between the days. Which day comes before and after another, and how each
# is labelled, is worked out in days.js, which imports nothing, so node runs
# it here. What main.js runs and draws is read from its source, since only
# Herdr can run it. The digest itself is `task digest`'s, in
# test/task-digest.sh. Sourced by test/run.sh.

DIGEST_MOD=$ROOT/herdr/mods/digest

# node, which runs days.js: the binary of the one on the PATH the run starts
# with, as test/memory.sh finds it. setup narrows the PATH to /usr/bin and
# /bin, where node rarely is. Empty when there is no node.
NODE=$(node -p 'process.execPath' 2>/dev/null) || NODE=

# days_js <checks>: what node prints for the checks, which are JavaScript
# run after days.js as one module, so they call what it exports by name.
# Fails, saying why, when there is no node or no days.js.
days_js() {
  [ -n "$NODE" ] ||
    { echo "there is no node on the PATH the tests started with, and it takes one to run days.js"; return 1; }
  [ -f "$DIGEST_MOD/days.js" ] || { echo "there is no herdr/mods/digest/days.js"; return 1; }
  { cat "$DIGEST_MOD/days.js"; printf '\n%s\n' "$1"; } | "$NODE" --input-type=module 2>&1
}

# The mod's code in the files named, without the lines that are comments.
digest_code() {
  local f
  for f in "$@"; do grep -v '^ *//' "$DIGEST_MOD/$f"; done
}

# The function of the code $1 whose first line holds $2, up to the line
# that closes it at the same indent. The code comes from a here-string, since
# awk stops reading at that line.
digest_function() {
  awk -v m="$2" '
    !on && index($0, m) { on = 1; match($0, /^ */); end = substr($0, 1, RLENGTH) "}" }
    on { print }
    on && $0 == end { exit }' <<< "$1"
}

# --- the days -----------------------------------------------------------------

# The popup opens on today and steps a day at a time: the day before and
# after a date, across a month's end, February's in a leap year and not,
# and a year's end, each way. › stops at today: forward() gives the day
# after a past day, today's after yesterday, and nothing at today or after
# it. A day is labelled Today, Yesterday, or its date. What is not a day,
# such as a date with no such day in its month, gives nothing to step to.
case_digest_days_step_a_day_at_a_time() {
  local out want
  out=$(days_js '
    for (const d of ["2026-12-08", "2026-12-01", "2026-03-01", "2024-03-01", "2027-01-01", "2026-12-31", "2026-02-28", "2024-02-28"])
      console.log(d, before(d), after(d));
    const today = "2026-12-08";
    console.log(forward("2026-12-06", today), forward("2026-12-07", today), forward(today, today), forward("2026-12-09", today));
    console.log(forward("2026-12-31", "2027-01-01"), forward("2027-01-01", "2027-01-01"));
    console.log(label(today, today), label("2026-12-07", today), label("2026-12-06", today), label("2026-12-31", "2027-01-01"));
    console.log(isToday(today, today), isToday("2026-12-07", today), isToday("x", "x"));
    console.log([before("2026-02-30"), after("2026-13-01"), before("26-12-08"), after(""), before(null), forward("x", today), forward(today, null)].join(","));
    console.log(isDay("2024-02-29"), isDay("2026-02-29"), isDay("2026-12-8"), isDay(" 2026-12-08"), isDay(20261208));') ||
    { fail "$out"; return; }
  want='2026-12-08 2026-12-07 2026-12-09
2026-12-01 2026-11-30 2026-12-02
2026-03-01 2026-02-28 2026-03-02
2024-03-01 2024-02-29 2024-03-02
2027-01-01 2026-12-31 2027-01-02
2026-12-31 2026-12-30 2027-01-01
2026-02-28 2026-02-27 2026-03-01
2024-02-28 2024-02-27 2024-02-29
2026-12-07 2026-12-08 null null
2027-01-01 null
Today Yesterday 2026-12-06 Yesterday
true false false
,,,,,,
true false false false false'
  [ "$out" = "$want" ] || fail "days.js did not step and label the days as it should. It gave:
$out
and not:
$want"
  ! grep -qE '^import |require\(|process\.' <<< "$(digest_code days.js)" ||
    fail "days.js imports something, or reads the process it runs in, so node cannot run it as Herdr does"
}

# --- the section --------------------------------------------------------------

# The section sits in the sidebar of default and vibe right under Test runs:
# in the one block of each layout that names the mod, the sidebar's own
# child right after test-runs', and shown, one line tall as Test runs is
# with no run going. The showcase places it in its sidebar right under Test
# runs too. Its mod.json leaves placing it to the layouts, and titles it
# Shipped. Its line draws the line above it that the Usage section's does,
# as Test runs' does.
case_digest_section_sits_under_test_runs() {
  local layout want
  for layout in default vibe showcase; do
    jq -e '
      def nodes: ., (.children[]? | nodes);
      ([nodes | select(.content.mod? == "digest")] | length) == 1
        and ([nodes | select(.id? == "sidebar")][0].children as $side
          | ($side | map(.content.mod? // "") | index("test-runs")) as $runs
          | $runs != null and ($side[$runs + 1] | .id == "digest" and .type == "block"
              and .content == {mod: "digest"} and .size == {px: 27} and (.hidden | not))
            and $side[$runs].size == {px: 27})' \
      "$ROOT/herdr/layouts/$layout.json" >/dev/null 2>&1 ||
      fail "$layout.json does not place the digest mod once, in a shown block of 27px, one line as test-runs is, that is the sidebar's child right after test-runs: $(jq -c '[.. | objects | select(.id? == "sidebar")][0].children | map([.id, .size])' "$ROOT/herdr/layouts/$layout.json")"
  done
  [ "$(jq '.place == "none" and .title == "Shipped"' "$DIGEST_MOD/mod.json" 2>/dev/null)" = true ] ||
    fail "herdr/mods/digest/mod.json is not titled Shipped and placed by the layouts alone: $(cat "$DIGEST_MOD/mod.json" 2>&1)"
  [ -f "$DIGEST_MOD/main.js" ] || { fail "there is no herdr/mods/digest/main.js"; return; }
  want='.text_size(11).bg(t.chrome).border_t(1).border_color(t.border)'
  grep -qF -- "$want" "$ROOT/herdr/mods/test-runs/main.js" || fail "the Test runs section's root no longer has: $want"
  grep -qF -- "$want" "$DIGEST_MOD/main.js" ||
    fail "main.js's line does not draw the line above it that the Test runs section's does: $want"
}

# The section draws what `ocnus task digest --all --json` gives, today's
# for its line, once a minute while the window can be seen, and a day's
# for the popup, and works nothing out about what shipped: it runs ocnus,
# or the copy it is linked from, and nothing else, and names nothing of the
# store, Linear or the settings file. A click on its line opens the popup,
# the same mod again with props { popup: true }, and it opens no other
# overlay. When ocnus cannot read the digest, the line and the popup show
# what it said, and an ocnus from before `task digest`, which answers with
# the usage of `task`, or its help, as one too old for the section.
case_digest_mod_asks_ocnus() {
  local f=$DIGEST_MOD/main.js code runner rest runs want from
  [ -f "$f" ] || { fail "there is no herdr/mods/digest/main.js"; return; }
  [ -f "$DIGEST_MOD/days.js" ] || { fail "there is no herdr/mods/digest/days.js"; return; }
  for want in '["task", "digest", "--all", ...(day ? [day] : []), "--json"]' 'const READ_MS = 60000;' \
    'cx.timer.every(LOOK_MS, ' 'if (this.busy || window()?.visible === false) return;' \
    'if (Date.now() - this.readAt < READ_MS) return;' 'if (checking()) return;' \
    'const LINKED_AT = "/herdr/mods/digest";' 'const MOD = "digest";' \
    'openOverlay({ mod: MOD, kind: "popup", width: WIDTH, height: HEIGHT, props: { popup: true } });' \
    '.on_click(() => this.open())' 'this.popup = Boolean(given.popup);'; do
    grep -qF -- "$want" "$f" || fail "main.js does not have: $want"
  done
  # Its code, without comments or the samples `herdr-app check` draws.
  code=$(awk '/^const SAMPLE[A-Z_]* = \{/{ skip = 1 } !skip && !/^ *\/\//{ print } skip && /^};/{ skip = 0 }' "$f")
  code="$code
$(digest_code days.js)"
  [ "$(printf '%s\n' "$code" | grep -c 'openOverlay(')" = 1 ] ||
    fail "main.js opens other than the one popup: $(printf '%s\n' "$code" | grep -F 'openOverlay(')"
  for want in store.db sqlite linear.app api.linear settings.json readTextFile writeTextFile watchFolder; do
    case $code in *"$want"*) fail "the section names $want outside its samples: that is ocnus's to read" ;; esac
  done
  runner=$(digest_function "$code" '  async ocnus(args) {')
  [ -n "$runner" ] || { fail "main.js has no ocnus(args)"; return; }
  rest=$(printf '%s\n' "$code" | awk '/^  async ocnus\(args\) \{/{ on = 1 } !on { print } on && /^  }/{ on = 0 }')
  case $rest in *'exec('*) fail "the section runs a command outside ocnus(): $(printf '%s\n' "$rest" | grep -F 'exec(')" ;; esac
  runs=$(printf '%s\n' "$runner" | grep -o 'exec([^,]*' | grep -vx 'exec(ENV' | grep -vx 'exec("readlink"')
  [ -z "$runs" ] || fail "ocnus() runs something other than ocnus: $runs"
  # It runs ocnus through env, naming itself as the caller of the Linear
  # requests ocnus sends, which `linear usage` counts them under, and takes
  # env's word that it could not run ocnus as exec's own, to try the linked
  # copy.
  for want in 'const ENV = "/usr/bin/env";' \
    'const CALLER = MOD;'; do
    grep -qF -- "$want" "$f" || fail "main.js does not have: $want"
  done
  for want in 'const r = await exec(ENV, [`OCNUS_CALLER=${CALLER}`, cmd, ...args]' \
    'if ((r.code === 126 || r.code === 127) && r.stderr.startsWith("env: ")) throw new Error(r.stderr.trim());' \
    'return viaEnv(this.cmd);'; do
    case $runner in *"$want"*) ;; *) fail "ocnus() does not have: $want" ;; esac
  done
  from=$(digest_code main.js | sed -n 's/^import .* from "\(.*\)";$/\1/p' | LC_ALL=C sort | tr '\n' ' ')
  [ "$from" = './days.js gpui-base gpui-kit herdr ' ] ||
    fail "main.js imports from something other than Herdr's modules and days.js: $from"
  for want in 'const OLD_CLI = "This ocnus is too old for Shipped. Run: ocnus update";' \
    'if (text.startsWith("set up and maintain")) return OLD_CLI;' \
    'if (text.startsWith("usage:") && !text.includes("task digest")) return OLD_CLI;' \
    'return { view: null, error: r.code === 0 ? OLD_CLI : failure(r) };' \
    '.text_color(t.blocked).truncate().tooltip(s.error).child(s.error)'; do
    grep -qF -- "$want" "$f" || fail "main.js does not have: $want"
  done
}

# The popup opens on today: its first read asks for no day, which the
# command answers with today's, and that day is today from then on. ‹ steps
# to the day before the one shown, and › to the day after it, by days.js,
# which gives none at today, so › does nothing there. Each step reads that
# day, and only the latest read is drawn. A day with no card shipped says
# so, naming the day.
case_digest_popup_steps_and_says_when_nothing_shipped() {
  local f=$DIGEST_MOD/main.js code body want
  [ -f "$f" ] || { fail "there is no herdr/mods/digest/main.js"; return; }
  code=$(digest_code main.js)
  body=$(digest_function "$code" '    if (this.popup) {')
  case $body in *'this.read(null, cx);'*) ;; *) fail "the popup does not read today's digest as it opens: $body" ;; esac
  body=$(digest_function "$code" '  read(day, cx) {')
  for want in 'const seq = ++this.seq;' 'if (seq !== this.seq) return;' 'this.day = got.view.day;' \
    'if (day === null) this.today = got.view.day;'; do
    case $body in *"$want"*) ;; *) fail "read() does not have: $want" ;; esac
  done
  body=$(digest_function "$code" '  sheet(s, key) {')
  for want in 'const back = day ? before(day) : null;' 'const next = forward(day, s.today);' \
    'this.arrow(`${key}-back`, "‹", back, ' 'this.arrow(`${key}-forward`, "›", next, ' \
    'const name = day ? label(day, s.today) : "Today";' \
    '.child(`Nothing shipped on ${s.view.day}.`)' '} else if (!cards.length) {' \
    'cards.forEach((c, i) => items.push(this.card(c, i, key, t)));' \
    '.child(`Titles are not shown: ${s.view.titles}.`)'; do
    case $body in *"$want"*) ;; *) fail "sheet() does not have: $want" ;; esac
  done
  body=$(digest_function "$code" '  arrow(id, glyph, to, tip, t) {')
  for want in '.when(Boolean(to), ' '.on_click((_e, cx) => this.step(to, cx)))' '.when(!to, '; do
    case $body in *"$want"*) ;; *) fail "arrow() does not have: $want" ;; esac
  done
  [ "$(printf '%s\n' "$body" | grep -c 'on_click')" = 1 ] || fail "arrow() steps other than inside .when(Boolean(to), …): $body"
}

# A click on a pull request's link opens that pull request: the link's one
# click hands its own URL to the system, and runs no command, and no other
# part of the mod opens a URL. Each card's pull requests are a link each,
# named by its repo and number, as Needs you names them: acme/api#7 on
# GitHub, acme/sub/api!12 for a merge request on GitLab, and any other link
# whole.
case_digest_pull_link_opens_its_pull_request() {
  local code body out want
  [ -f "$DIGEST_MOD/main.js" ] || { fail "there is no herdr/mods/digest/main.js"; return; }
  code=$(digest_code main.js)
  body=$(digest_function "$code" 'function pullLink(')
  [ -n "$body" ] || { fail "main.js has no pullLink"; return; }
  for want in '.on_click((_e, cx) => {' 'cx.open_url(url);' '.child(`${pullName(url)} ↗`);'; do
    case $body in *"$want"*) ;; *) fail "a pull request's link does not have: $want" ;; esac
  done
  case $body in *'exec('*|*'run('*) fail "a pull request's link runs a command: $body" ;; esac
  [ "$(printf '%s\n' "$code" | grep -c 'open_url(')" = 1 ] ||
    fail "main.js opens a URL other than in a pull request's link: $(printf '%s\n' "$code" | grep -F 'open_url(')"
  case $code in *'pulls.map((url, j) => pullLink(`${key}-pull-${i}-${j}`, url, t))'*) ;;
    *) fail "a card does not show a link for each of its pull requests" ;; esac
  [ -n "$NODE" ] || { fail "there is no node on the PATH the tests started with, and it takes one to run pullName"; return; }
  body=$(digest_function "$code" 'function pullName(')
  [ -n "$body" ] || { fail "main.js has no pullName"; return; }
  out=$({
    printf '%s\n' "$body"
    printf '%s\n' 'for (const u of ["https://github.com/acme/api/pull/7", "https://gitlab.com/acme/sub/api/-/merge_requests/12",' \
      '  "https://example.com/acme/api"]) console.log(pullName(u));'
  } | "$NODE" --input-type=module 2>&1)
  [ "$out" = 'acme/api#7
acme/sub/api!12
https://example.com/acme/api' ] || fail "pullName gave: $out"
}

# herdr/README.md's What's here has a row for the mod, which links to its
# docs file. That file points to The Shipped section, which it holds, and
# which says what the line and the popup show, how the popup steps, what a
# day with nothing shipped says, and that a link opens its pull request. The
# docs files of the default, vibe and showcase layouts name the section
# right under Test runs, and so does the sentence on the default layout in
# guide/setting-up/install.md. A sentence may wrap onto the next line, so
# each is read as one.
case_readmes_describe_the_shipped_section() {
  local f=$ROOT/herdr/guide/mods/digest.md part text want layout
  grep -qF '| [`mods/digest/`](guide/mods/digest.md) |' "$ROOT/herdr/README.md" ||
    fail "herdr/README.md's What's here has no row for mods/digest/ that links to its docs file"
  [ -f "$f" ] || { fail "there is no herdr/guide/mods/digest.md"; return; }
  grep -qF '[The Shipped section](#the-shipped-section)' "$f" ||
    fail "herdr/guide/mods/digest.md does not point to The Shipped section"
  for layout in default vibe showcase; do
    text=$(tr '\n' ' ' < "$ROOT/herdr/guide/layouts/$layout.md")
    case $text in *'the Shipped section right under Test runs'*) ;;
      *) fail "herdr/guide/layouts/$layout.md does not name the Shipped section right under Test runs" ;; esac
  done
  part=$(awk '/^#+ / { on = ($0 == "## The Shipped section") } on' "$f")
  [ -n "$part" ] || { fail "herdr/guide/mods/digest.md has no The Shipped section"; return; }
  text=$(printf '%s' "$part" | tr '\n' ' ')
  for want in '`Shipped today · 3`' 'ocnus task digest --all --json' 'once a minute' '`Today`' '`Yesterday`' \
    '`‹` steps back a day and `›` forward a day, and `›` stops at today' '`Nothing shipped on 2026-12-05.`' \
    'A click on a link opens that pull request' '`acme/api#212 ↗`' '`its last slice merged:`' 'Titles are not shown:' \
    '../../../guide/tasks/task-digest.md'; do
    case $text in *"$want"*) ;; *) fail "herdr/guide/mods/digest.md's The Shipped section does not say: $want" ;; esac
  done
  text=$(tr '\n' ' ' < "$ROOT/guide/setting-up/install.md")
  grep -qE 'the Shipped section +right +under +Test runs' <<< "$text" ||
    fail "guide/setting-up/install.md does not name the Shipped section right under Test runs"
}
