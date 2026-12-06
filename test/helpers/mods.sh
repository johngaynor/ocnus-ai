# What the mods in herdr/mods do, read from their code, since no case can
# run a mod: a card's space, shown from the Dashboard. Sourced by
# test/run.sh.

# On the Dashboard, a click that opens a card's agent in the mod $1 of
# herdr/mods, the card list or Needs you, shows the card's space as the Ocnus
# spaces panel's pick() shows a space (test/space.sh), from the mod's own
# copy of show.js: commands() for the Herdr space at the space's folder, or,
# when Herdr has none, `ocnus space open`, one at a time, and, once it has
# answered with no error, what opened() gives, after DRAWN_MS, which is a
# tenth of a second or more and less than a second. The mod imports opened
# as $2. When the command fails, a notification shows what ocnus said. The
# mod runs Herdr's commands in runAll() alone, each list in order with
# nothing awaited between two, and only lists show.js gives, and it names no
# command that selects a space or hides a block: those are show.js's to
# give. Each failure names the mod.
dashboard_shows_a_space() {
  local mod=$1 opened=$2 f code import shower part runs
  f=$ROOT/herdr/mods/$mod/main.js
  [ -f "$f" ] || { fail "there is no herdr/mods/$mod/main.js"; return; }
  code=$(grep -v '^ *//' "$f")
  import="import { commands, opened } from \"./show.js\";"
  [ "$opened" = opened ] || import="import { commands, opened as $opened } from \"./show.js\";"
  grep -qxF "$import" <<<"$code" || fail "the $mod mod does not have: $import"
  shower=$(awk '/^function runAll\(list\) \{/{ on = 1 } on { print } on && /^}/{ exit }' <<<"$code")
  [ "$(tr -d ' \n' <<<"$shower")" = 'functionrunAll(list){for(const[name,args]oflist)run(name,args);}' ] ||
    fail "runAll() in the $mod mod does not run each command of a list in order, and nothing else: $shower"
  part=$(awk '/^  showSpace\(name, cx\) \{/{ on = 1 } on { print } on && /^  }$/{ exit }' <<<"$code")
  [ -n "$part" ] || { fail "the $mod mod has no showSpace(name, cx)"; return; }
  for want in 'const open = folder === null ? null : spaces().find((s) => !s.machine && s.folder === folder);' \
    'if (this.opening) return;' 'this.opening = name;' 'this.opening = null;'; do
    grep -qF -- "$want" <<<"$part" || fail "showSpace() in the $mod mod does not have: $want"
  done
  grep -qxF '      runAll(commands(layout(), open));' <<<"$part" ||
    fail "showSpace() in the $mod mod does not run the commands show.js gives for a space that is open: $part"
  awk -v want="      else cx.timer.after(DRAWN_MS, () => runAll($opened(layout(), spaces(), folder)));" '
    /await this\.ocnus\(\["space", "open", name\]\)/ { answered = NR }
    /^      if \(failed !== null\) notify\(\{ title: `Could not open \$\{name\}`, body: failed, level: "error" \}\);$/ {
      if (answered) said = NR
    }
    $0 == want { if (said && NR == said + 1) shown = 1 }
    END { exit !shown }' <<<"$part" ||
    fail "showSpace() in the $mod mod does not run space open, then the commands show.js gives for the space DRAWN_MS after it has answered with no error, or a notification when it fails: $part"
  grep -qxE 'const DRAWN_MS = [1-9][0-9]{2};' <<<"$code" ||
    fail "the $mod mod does not wait a tenth of a second or more, and less than a second, for Herdr to draw: $(grep -F 'DRAWN_MS =' <<<"$code")"
  runs=$(grep -n 'run(' <<<"$code" | grep -vF 'run(name, args)' || true)
  [ -z "$runs" ] || fail "the $mod mod runs a Herdr command outside runAll(): $runs"
  runs=$(grep -o 'runAll([A-Za-z]*(' <<<"$code" | grep -vxF 'runAll(commands(' | grep -vxF "runAll($opened(" || true)
  [ -z "$runs" ] || fail "the $mod mod runs a list that show.js did not give: $runs"
  runs=$(grep -nE '"(space\.(select|next|prev)|tab\.(select|next|prev)|pane\.(focus|go)|agent\.(focus|select|next|prev)|layout\.(hide|show|toggle))"' <<<"$code" || true)
  [ -z "$runs" ] || fail "the $mod mod names a command that selects a space or hides a block, which is show.js's to give: $runs"
}
