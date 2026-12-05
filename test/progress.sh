# Tests for the picture install and status show while they work
# (cli/lib/progress.sh): the banner moving at the top, the bar under it and
# the line under the bar, in a terminal that can show all of it; what each
# command prints below it; a step that fails; Ctrl-C; an npm install; and the
# terminals that do not show it. A case runs ocnus in a terminal with
# in_terminal, unless it says piped. Sourced by test/run.sh.

# The byte that every code for a colour, the cursor or a movement starts with.
ESC=$'\033'

# What Linear answers when asked who a key belongs to.
KEY_OWNER='{"data":{"viewer":{"id":"u-1","name":"Ada Lovelace"}}}'

# The line install says last, below the picture as without it.
DONE_LINE="Done. Switch Herdr to the default layout: pick it from the Layout dropdown, or press ctrl-shift-l until it shows, as you must from Herdr's own layout, which has no dropdown."

# What the picture is made of, from the banner's own functions, as the
# drawing process prints them, for a case to read a terminal's output by:
#   $TMP/art      the still banner
#   $TMP/loop     the frames of the loop, a line each: banner_frames' frames
#                 but their closing one, then banner_loop's
#   $TMP/closing  banner_frames' closing frame
#   $TMP/play     what banner_play prints after the still banner: the code
#                 that hides the cursor, every frame of banner_frames in
#                 order, and the code that shows the cursor again
picture_parts() {
  (
    # shellcheck source=/dev/null
    . "$REPO/cli/lib/banner.sh" || exit 1
    banner_art | while IFS= read -r line; do printf '%b\n' "$line"; done > "$TMP/art"
    { banner_frames | LC_ALL=C sed '$d'; banner_loop; } |
      while IFS= read -r line; do printf '%b\n' "${line#* }"; done > "$TMP/loop"
    banner_frames | LC_ALL=C sed -n '$p' | while IFS= read -r line; do printf '%b' "${line#* }"; done > "$TMP/closing"
    {
      printf '\033[?25l'
      banner_frames | while IFS= read -r line; do printf '%b' "${line#* }"; done
      printf '\033[?25h'
    } > "$TMP/play"
  ) || fail "could not read the banner from cli/lib/banner.sh"
}

# Each case: the picture's folder in the case's own folder, and the parts
# the picture is made of.
picture_case() { picture_tmp; picture_parts; }

# Read a terminal's output as what the drawing process and the command
# printed, from its start until the code that shows the cursor again, as one
# event a line:
#   hide, show    the codes that hide and show the cursor
#   art           the still banner
#   open          the line's row made below the bar's and cleared
#   bar <n>       the bar, n of its 79 ━ in the rope's colour and the rest
#                 in the drawing's grey
#   line [<text>] the line under the bar, empty or with that text
#   frame <n>     the nth frame since the banner began to move, which has to
#                 be the loop's frame the drawing process plays then: its 73
#                 in order, then round from its second
#   closing       banner_frames' closing frame
#   redraw        the still banner drawn again over the moving one
#   stop          the colour put back and the cursor taken below the line
#   nl            a newline
# Anything else ends the reading with "unknown at byte <n>: <what is
# there>". What follows the code that shows the cursor is left in the file
# the last argument names.
#   perl -e "$PICTURE_EVENTS" <terminal> <art> <loop> <closing> <rest>
PICTURE_EVENTS='use strict; use warnings;
my ($term, $artf, $loopf, $closingf, $restf) = @ARGV;
sub slurp { my ($f) = @_; open(my $h, "<:raw", $f) or die "$f: $!\n"; local $/; my $s = <$h>; close $h; return defined $s ? $s : "" }
my $s = slurp($term);
my $art = slurp($artf);
my @loop = split /\n/, slurp($loopf);
my $closing = slurp($closingf);
my @lines = split /\n/, $art;
my $redraw = "\e[" . scalar(@lines) . "A" . join("", map { "\e[2K$_\n" } @lines);
my @fixed = (["hide", "\e[?25l"], ["art", $art], ["open", "\n\e[2K\e[1A"], ["closing", $closing],
  ["redraw", $redraw], ["stop", "\e[0m\n\n"], ["nl", "\n"]);
my ($p, $k, $n) = (0, 0, length $s);
my @out;
ITEM: while ($p < $n) {
  if (substr($s, $p, 6) eq "\e[?25h") { push @out, "show"; $p += 6; last }
  pos($s) = $p;
  if ($s =~ /\G(?:\e\[38;5;179m((?:\xe2\x94\x81)+))?(?:\e\[38;5;243m((?:\xe2\x94\x81)+))?\e\[0m\r/gc && (defined $1 || defined $2)) {
    my $g = defined $1 ? length($1) / 3 : 0;
    my $r = defined $2 ? length($2) / 3 : 0;
    push @out, $g + $r == 79 ? "bar $g" : "unknown at byte $p: a bar of $g and $r, not 79";
    $p = pos($s);
    next;
  }
  pos($s) = $p;
  if ($s =~ /\G\e\[1B\e\[2K([^\e\r\n]*)\r\e\[1A/gc) { push @out, length $1 ? "line $1" : "line"; $p = pos($s); next }
  my $f = $loop[$k < @loop ? $k : 1 + ($k - 1) % (@loop - 1)];
  if (substr($s, $p, length $f) eq $f) { $k++; push @out, "frame $k"; $p += length $f; next }
  for my $x (@fixed) {
    my ($name, $bytes) = @$x;
    next unless length $bytes;
    if (substr($s, $p, length $bytes) eq $bytes) { push @out, $name; $p += length $bytes; next ITEM }
  }
  my $at = substr($s, $p, 40);
  $at =~ s/\e/\\033/g; $at =~ s/\r/\\r/g; $at =~ s/\n/\\n/g;
  push @out, "unknown at byte $p: $at";
  last;
}
open(my $h, ">:raw", $restf) or die "$restf: $!\n";
print $h substr($s, $p);
close $h;
print "$_\n" for @out;'

# Read the terminal's output into $TMP/events, a line each, and what
# follows the picture into $TMP/rest, and fail when anything in the picture
# is not the banner, a frame, a bar or a line. $1 says which run it was.
picture_events() {
  : > "$TMP/events"
  : > "$TMP/rest"
  perl -e "$PICTURE_EVENTS" "$TMP/terminal" "$TMP/art" "$TMP/loop" "$TMP/closing" "$TMP/rest" \
    > "$TMP/events" 2> "$TMP/events.err" || { fail "$1: could not read the terminal's output: $(cat "$TMP/events.err")"; return; }
  ! grep -q '^unknown' "$TMP/events" ||
    fail "$1: the picture holds more than the banner, its frames, the bar and the line: $(grep '^unknown' "$TMP/events")"
}

# The events, on one line, for a failure to show.
events_shown() { tr '\n' ',' < "$TMP/events" | sed 's/,$//' | cut -c 1-600; }

# The picture has to open as the drawing process opens it: the cursor
# hidden, the still banner whole, the line's row made, and an empty bar.
opens_with_the_picture() {
  [ "$(head -n 4 "$TMP/events" | tr '\n' ,)" = 'hide,art,open,bar 0,' ] ||
    fail "$1 did not open with the cursor hidden, the still banner, the line's row and an empty bar: $(events_shown)"
}

# While a step ran, the bar showed $2 of its 79 in the rope's colour, and
# the line under it, drawn right after it, said $3. $1 says which run it was.
#   held_at <run> <of 79> <line>
held_at() {
  awk -v bar="bar $2" -v line="line $3" 'last == bar && $0 == line { found = 1 } { last = $0 } END { exit !found }' "$TMP/events" ||
    fail "$1 did not show the bar at $2 of 79 with the line \"$3\" under it: $(events_shown)"
}

# The bars come in whole steps: each shows the share of $2 steps that some
# number of them makes, and none is shorter than the one before.
#   whole_steps <run> <steps>
whole_steps() {
  local bad
  bad=$(awk -v steps="$2" '
    $1 == "bar" {
      ok = 0
      for (k = 0; k <= steps; k++) if (int(79 * k / steps) == $2 + 0) ok = 1
      if (!ok) { print "a bar of " $2 ", which is no whole number of steps"; exit }
      if ($2 + 0 < last) { print "a bar of " $2 " after one of " last; exit }
      last = $2 + 0
    }' "$TMP/events")
  [ -z "$bad" ] || fail "$1: $bad: $(events_shown)"
}

# The last events are exactly the ones given, in order.
#   ends_with <run> <event>...
ends_with() {
  local run=$1 want got
  shift
  want=$(printf '%s,' "$@")
  got=$(tail -n "$#" "$TMP/events" | tr '\n' ,)
  [ "$got" = "$want" ] || fail "$run did not end its picture with ${want%,}: $(events_shown)"
}

# The frames the banner showed, in order, on one line: frame <n> and
# closing events.
frames_shown() { grep '^frame \|^closing$' "$TMP/events" | tr '\n' ' ' | sed 's/ $//'; }

# Once the run is over: no process from the case's folder still runs, the
# picture's folder is gone, and the last code for the cursor that the
# terminal was sent is the one that shows it.
nothing_left() {
  local last
  ps -A -ww -o args= > "$TMP/ps" 2>/dev/null || fail "ps could not list the processes"
  ! grep -qF "$TMP" "$TMP/ps" || fail "$1 left a process from the case's folder running: $(grep -F "$TMP" "$TMP/ps" | head -n 3)"
  [ -z "$(ls -A "$TMPDIR" 2>/dev/null)" ] || fail "$1 left the picture's folder: $(ls -A "$TMPDIR")"
  last=$(LC_ALL=C grep -o "$ESC\\[?25[hl]" "$TMP/terminal" | tail -n 1)
  [ "$last" = "$ESC[?25h" ] || fail "$1 did not leave the cursor shown: the last code for it was ${last#"$ESC"}"
}

# A machine set up, with herdr-core running and a Linear key that works and
# can change cards, so that status finds everything in order, and asks
# Linear twice.
machine_in_order() {
  stub_core
  "$E" install >/dev/null || fail "install exited non-zero"
  stub_linear
  saved_key
  linear_answers "$KEY_OWNER" "$NO_SUCH_CARD"
}
# Linear answers the next status as it answered the first: from its first
# answer again.
linear_afresh() { rm -f "$TMP/linear/count"; }

# --- the picture ------------------------------------------------------------

# In a terminal of 79 columns by 25 rows, status and install open with the
# cursor hidden, the still banner whole and an empty bar. While status asks
# Linear about the key, which is held here, the bar shows 6 of its 8 steps
# and the line says so; while install loads the launchd agent, 4 of its 6.
status_and_install_show_the_picture() {
  picture_case
  stub_sleep_briefly
  machine_in_order
  hold_tool curl 4
  in_terminal 79 25 "$E" status || fail "status exited $? in a terminal of 79 25"
  picture_events status
  opens_with_the_picture status
  held_at status "$((79 * 6 / 8))" "Checking the Linear key"
  [ -e "$TMP/curl-held" ] || fail "status did not ask Linear about the key"
  hold_tool launchctl 4
  in_terminal 79 25 "$E" install || fail "install exited $? in a terminal of 79 25"
  picture_events install
  opens_with_the_picture install
  held_at install "$((79 * 4 / 6))" "Loading the launchd agent"
}

# While a step outlasts the banner's loop, the banner goes round it: with
# Linear held for 80 of the drawing process's pauses, the frames are the
# loop's 73 in order, then its second frame on, as picture_events reads them.
the_banner_goes_round_its_loop() {
  local n
  picture_case
  stub_sleep_briefly
  [ "$(grep -c '' "$TMP/loop")" = 73 ] || fail "the loop is $(grep -c '' "$TMP/loop") frames, not 73"
  machine_in_order
  hold_tool curl 80
  in_terminal 79 25 "$E" status || fail "status exited $? in a terminal of 79 25"
  picture_events status
  n=$(grep -c '^frame ' "$TMP/events")
  [ "$n" -ge 80 ] || fail "the banner showed $n frames while Linear was held for 80 pauses, not 80 or more"
  ends_with status 'bar 79' line redraw nl show
}

# A machine that installed ocnus through npm shows the picture as a clone
# does. The case's copy with no .git stands in for one, as in
# test/install.sh. It has fewer steps: status 7, with the bar at 5 of them
# while it asks Linear about the key, and install 4, at 2 while it loads the
# launchd agent. The package npm publishes holds the picture: its files cover
# cli/lib/, where progress.sh is.
an_npm_install_shows_the_picture_too() {
  picture_case
  stub_sleep_briefly
  rmdir "$REPO/.git"
  machine_in_order
  hold_tool curl 4
  in_terminal 79 25 "$E" status || fail "status exited $? in a terminal from an npm install"
  picture_events "status from an npm install"
  opens_with_the_picture "status from an npm install"
  whole_steps "status from an npm install" 7
  held_at "status from an npm install" "$((79 * 5 / 7))" "Checking the Linear key"
  hold_tool launchctl 4
  in_terminal 79 25 "$E" install || fail "install exited $? in a terminal from an npm install"
  picture_events "install from an npm install"
  opens_with_the_picture "install from an npm install"
  whole_steps "install from an npm install" 4
  held_at "install from an npm install" "$((79 * 2 / 4))" "Loading the launchd agent"
  [ ! -e "$HOME/.local/bin/ocnus" ] || fail "the case's copy was not an npm install: it linked itself onto PATH"
  jq -e '.files | index("cli/lib/") != null' "$ROOT/package.json" >/dev/null 2>&1 ||
    fail "the files in package.json do not cover cli/lib/, where progress.sh is"
  [ -f "$ROOT/cli/lib/progress.sh" ] || fail "there is no cli/lib/progress.sh for npm to publish"
}

# --- status -----------------------------------------------------------------

# status's bar moves in whole steps, 8 on a clone, never back, and is full
# once its last check has finished. Then come the empty line, the still
# banner drawn again at once, with no frame after the full bar, and the
# cursor shown, and below the picture exactly what status prints piped. It
# exits as it does piped: 0 with everything in order, 1 with a problem.
status_fills_the_bar_then_prints_its_report() {
  local code got
  picture_case
  stub_sleep_briefly
  machine_in_order
  "$E" status > "$TMP/piped" 2>&1 && code=0 || code=$?
  [ "$code" = 0 ] || fail "status exited $code piped with everything in order: $(cat "$TMP/piped")"
  linear_afresh
  hold_tool curl 4
  in_terminal 79 25 "$E" status && got=0 || got=$?
  [ "$got" = "$code" ] || fail "status exited $got in a terminal, and $code piped"
  picture_events status
  whole_steps status 8
  held_at status "$((79 * 6 / 8))" "Checking the Linear key"
  ends_with status 'bar 79' line redraw nl show
  [ "$(grep -c '^bar 79$' "$TMP/events")" = 1 ] || fail "status drew the full bar before its last check had finished: $(events_shown)"
  cmp -s "$TMP/rest" "$TMP/piped" ||
    fail "status did not print below the picture exactly what it prints piped: $(diff "$TMP/piped" "$TMP/rest" | head -n 6)"
  nothing_left status
  # A skill whose link is missing is a problem.
  rm "$SK/sdlc-plan"
  linear_afresh
  "$E" status > "$TMP/piped" 2>&1 && code=0 || code=$?
  [ "$code" = 1 ] || fail "status exited $code piped with a link missing, not 1"
  linear_afresh
  in_terminal 79 25 "$E" status && got=0 || got=$?
  [ "$got" = "$code" ] || fail "status exited $got in a terminal with a link missing, and $code piped"
  picture_events "status with a problem"
  ends_with "status with a problem" 'bar 79' line redraw nl show
  cmp -s "$TMP/rest" "$TMP/piped" ||
    fail "status with a problem did not print below the picture exactly what it prints piped: $(diff "$TMP/piped" "$TMP/rest" | head -n 6)"
  nothing_left "status with a problem"
}

# --- install ----------------------------------------------------------------

# install's banner moves for the one play the banner has: with every step
# run during its first pause, the frames are banner_frames' 29, over 28
# pauses of about three seconds in all, and the bar is full, with the line
# empty, before the second frame. Below the picture come the notes, here the
# one that the case's PATH has no ~/.local/bin, and the closing line.
install_plays_the_banner_once_while_it_works() {
  local want='' i=1 n ms
  picture_case
  stub_sleep_waits_for_the_end
  in_terminal 79 25 "$E" install || fail "install exited $? in a terminal of 79 25"
  picture_events install
  opens_with_the_picture install
  while [ "$i" -le 28 ]; do want="${want}frame $i "; i=$((i + 1)); done
  [ "$(frames_shown)" = "${want}closing" ] || fail "install's banner did not show banner_frames' 29 frames: $(frames_shown)"
  awk '$0 == "bar 79" { full = NR } $0 == "frame 2" { second = NR } END { exit !(full && second && full < second) }' "$TMP/events" ||
    fail "install did not draw the full bar before the banner's second frame: $(events_shown)"
  awk 'last == "bar 79" && $0 == "line" { found = 1 } { last = $0 } END { exit !found }' "$TMP/events" ||
    fail "install did not empty the line once its last step had finished: $(events_shown)"
  ends_with install closing nl show
  n=$(pauses)
  [ "$n" = 28 ] || fail "install's banner paused $n times, not 28: $(sleeps)"
  ms=$(awk '{ s += $1 } END { printf "%d", s * 1000 + 0.5 }' "$TMP/sleep-calls.log" 2>/dev/null) || ms=
  [ "${ms:-0}" -ge 2500 ] && [ "${ms:-0}" -le 3500 ] ||
    fail "install's banner paused for ${ms:-0} ms in all, not about three seconds: $(sleeps)"
  printf '%s\n' "  note: $HOME/.local/bin is not on your PATH; add it to run 'ocnus' from anywhere" "$DONE_LINE" > "$TMP/want"
  cmp -s "$TMP/rest" "$TMP/want" || fail "install did not print its note and its closing line below the picture: $(cat "$TMP/rest")"
  nothing_left install
}

# While a step outlasts the banner's play, the banner goes on round its
# loop, and once the step is over the still banner is drawn again: with
# launchctl held for 40 pauses, the frames go on past the play's 28. Held
# there, the bar is at 4 of install's 6 steps, and before Herdr's first run,
# with no Herdr to refresh, at 4 of 5.
install_goes_round_the_loop_while_a_step_runs() {
  local n
  picture_case
  stub_sleep_briefly
  hold_tool launchctl 40
  in_terminal 79 25 "$E" install || fail "install exited $? in a terminal of 79 25"
  picture_events install
  whole_steps install 6
  held_at install "$((79 * 4 / 6))" "Loading the launchd agent"
  n=$(grep -c '^frame ' "$TMP/events")
  [ "$n" -gt 28 ] || fail "install's banner showed $n frames while launchctl was held for 40 pauses, not more than its play's 28"
  ! grep -qx closing "$TMP/events" || fail "install's banner played banner_frames' closing frame after going round its loop: $(events_shown)"
  ends_with install 'bar 79' line redraw nl show
  nothing_left install
  rm -rf "$APP"
  hold_tool launchctl 4
  in_terminal 79 25 "$E" install || fail "install exited $? in a terminal before Herdr's first run"
  picture_events "install before Herdr's first run"
  whole_steps "install before Herdr's first run" 5
  held_at "install before Herdr's first run" "$((79 * 4 / 5))" "Loading the launchd agent"
}

# Below the picture, install prints its notes, exactly as the piped run words
# them and in its order, then its closing line, and nothing else: here a
# skill link skipped for a real file in its way, the case's PATH without
# ~/.local/bin, and no launchctl. No line that only says what install did,
# no heading, and no "nothing new to link".
install_prints_its_notes_below_the_picture() {
  local note
  picture_case
  stub_sleep_briefly
  mkdir -p "$SK"
  echo mine > "$SK/sdlc-plan"
  hide_cmd launchctl
  in_terminal 79 25 "$E" install || fail "install exited $? in a terminal of 79 25"
  picture_events install
  "$E" install > "$TMP/piped" 2>&1 || fail "install exited non-zero piped: $(cat "$TMP/piped")"
  : > "$TMP/want"
  while IFS= read -r note; do
    case $note in
      "  skipped  skills/sdlc-plan (a real file is in the way; move it aside to use ours)" | \
        "  note: $HOME/.local/bin is not on your PATH; add it to run 'ocnus' from anywhere" | \
        "  skipped  launchctl is not on this machine, so ocnus's watch on the merges does not come back after a restart on its own")
        printf '%s\n' "$note" >> "$TMP/want" ;;
    esac
  done < "$TMP/piped"
  [ "$(grep -c '' "$TMP/want")" = 3 ] || fail "the piped run did not print the three notes: $(cat "$TMP/piped")"
  printf '%s\n' "$DONE_LINE" >> "$TMP/want"
  cmp -s "$TMP/rest" "$TMP/want" ||
    fail "install did not print below the picture its three notes and its closing line alone: $(cat "$TMP/rest")"
  ! grep -q '^Linking\|linked\|nothing new to link\|^Putting\|^Loading\|^Refreshing' "$TMP/rest" ||
    fail "install printed below the picture a line that only says what it did"
}

# --- a step that fails, and Ctrl-C ------------------------------------------

# A step that fails stops the picture where it is, with the bar and the line
# of that step: here the linking, where a stand-in ln fails. Then the colour
# is put back, the cursor goes below the line and is shown, and below that
# comes exactly what install prints piped, stdout and stderr together, the
# error with it. It exits as it does piped. Before that, the terminal was sent
# nothing but the banner, its frames, the bar and the line.
a_step_that_fails_stops_the_picture() {
  local code got
  picture_case
  stub_sleep_briefly
  printf '#!/usr/bin/env bash\necho "ln: $*: Operation not permitted" >&2\nexit 1\n' > "$TMP/bin/ln"
  chmod +x "$TMP/bin/ln"
  "$E" install > "$TMP/piped" 2>&1 && code=0 || code=$?
  [ "$code" != 0 ] || fail "install exited zero piped with ln failing"
  grep -q '^ln: ' "$TMP/piped" || fail "install, piped, did not print what ln said: $(cat "$TMP/piped")"
  in_terminal 79 25 "$E" install && got=0 || got=$?
  [ "$got" = "$code" ] || fail "install exited $got in a terminal with ln failing, and $code piped"
  picture_events "install with ln failing"
  opens_with_the_picture "install with ln failing"
  grep '^bar \|^line' "$TMP/events" | tail -n 2 > "$TMP/last"
  printf '%s\n' 'bar 0' 'line Linking the mods, layouts, skills and agent profiles' | cmp -s - "$TMP/last" ||
    fail "install with ln failing did not stop with the bar and the line of its linking step: $(events_shown)"
  ends_with "install with ln failing" stop show
  cmp -s "$TMP/rest" "$TMP/piped" ||
    fail "install with ln failing did not print below the picture exactly what it prints piped: $(diff "$TMP/piped" "$TMP/rest" | head -n 6)"
  nothing_left "install with ln failing"
}

# Ctrl-C while the bar shows stops ocnus, which exits 130 as a command that
# Ctrl-C stopped does. Typed while install loads the launchd agent, held
# here, the picture stops there, the colour is put back, the cursor goes below
# the line and is shown, and below it comes what install had printed. No
# process is left, nor the picture's folder, and the cursor shows.
ctrl_c_stops_install_and_leaves_the_terminal_usable() {
  local code
  picture_case
  stub_sleep_holds_once_held launchctl
  hold_tool launchctl 100000
  ctrl_c_once_held | in_terminal 79 25 "$E" install
  code=${PIPESTATUS[1]}
  [ -e "$TMP/sleep-holding" ] || fail "the banner never paused while launchctl was held, so Ctrl-C was typed at another time"
  [ "$code" = 130 ] || fail "install exited $code, not 130 as a command that Ctrl-C stopped does"
  picture_events "install stopped by Ctrl-C"
  held_at "install stopped by Ctrl-C" "$((79 * 4 / 6))" "Loading the launchd agent"
  ends_with "install stopped by Ctrl-C" stop show
  [ "$(head -n 1 "$TMP/rest")" = "Linking mods and layouts into $APP, skills into $SK, and agent profiles into $AG" ] ||
    fail "install stopped by Ctrl-C did not print below the picture what it had printed: $(head -n 3 "$TMP/rest")"
  [ "$(tail -n 1 "$TMP/rest")" = "Loading the launchd agent that wakes ocnus's watch on the merges after a restart" ] ||
    fail "install stopped by Ctrl-C did not end with the step it was on: $(tail -n 3 "$TMP/rest")"
  ! grep -qF "$DONE_LINE" "$TMP/rest" || fail "install went on after Ctrl-C"
  nothing_left "install stopped by Ctrl-C"
}

# The same for status, typed while it asks Linear about the key.
ctrl_c_stops_status_and_leaves_the_terminal_usable() {
  local code
  picture_case
  machine_in_order
  stub_sleep_holds_once_held curl
  hold_tool curl 100000
  ctrl_c_once_held | in_terminal 79 25 "$E" status
  code=${PIPESTATUS[1]}
  [ -e "$TMP/sleep-holding" ] || fail "the banner never paused while Linear was held, so Ctrl-C was typed at another time"
  [ "$code" = 130 ] || fail "status exited $code, not 130 as a command that Ctrl-C stopped does"
  picture_events "status stopped by Ctrl-C"
  held_at "status stopped by Ctrl-C" "$((79 * 6 / 8))" "Checking the Linear key"
  ends_with "status stopped by Ctrl-C" stop show
  [ "$(head -n 1 "$TMP/rest")" = "Repo:  $REPO" ] ||
    fail "status stopped by Ctrl-C did not print below the picture what it had printed: $(head -n 3 "$TMP/rest")"
  [ "$(tail -n 1 "$TMP/rest")" = "Linear key: $HOME/.config/ocnus/.env" ] ||
    fail "status stopped by Ctrl-C did not end with the check it was on: $(tail -n 3 "$TMP/rest")"
  nothing_left "status stopped by Ctrl-C"
}

# --- no picture -------------------------------------------------------------

# Where the picture cannot show, both commands print exactly what they print
# without it: a terminal a row too short, which one 24 rows tall is, a column
# too narrow, NO_COLOR set, and a dumb terminal. There status prints what it
# prints piped, and install the banner LAB-221's terminal gives it, then what
# it prints piped: the banner moving once at 79 by 24, the letters at 78
# by 40, the still banner with no colour with NO_COLOR, and the letters with
# no colour in a dumb terminal. No picture's folder is made.
a_terminal_that_cannot_show_it_gets_no_picture() {
  local run size code got
  picture_case
  stub_sleep
  machine_in_order
  "$E" install > "$TMP/install-piped" 2>&1 || fail "install exited non-zero piped"
  linear_afresh
  "$E" status > "$TMP/status-piped" 2>&1 && code=0 || code=$?
  (
    # shellcheck source=/dev/null
    . "$REPO/cli/lib/banner.sh" || exit 1
    banner_letters 1 > "$TMP/letters"
    banner_letters 0 > "$TMP/plain-letters"
    banner_still 0 > "$TMP/plain-art"
  ) || fail "could not read the banner from cli/lib/banner.sh"
  # Read on 3: in_terminal types into the terminal a stdin that is a pipe,
  # which a here-document is in later versions of bash.
  while read -r run size <&3; do
    case $run in
      no-color) export NO_COLOR=1 ;;
      dumb) export TERM=dumb ;;
    esac
    linear_afresh
    # shellcheck disable=SC2086
    in_terminal $size "$E" status && got=0 || got=$?
    [ "$got" = "$code" ] || fail "status exited $got in a terminal of $size ($run), and $code piped"
    cmp -s "$TMP/terminal" "$TMP/status-piped" ||
      fail "status did not print in a terminal of $size ($run) exactly what it prints piped: $(diff "$TMP/status-piped" "$TMP/terminal" | head -n 4)"
    case $run in
      short) cat "$TMP/art" "$TMP/play" ;;
      narrow) cat "$TMP/letters" ;;
      no-color) cat "$TMP/plain-art" ;;
      dumb) cat "$TMP/plain-letters" ;;
    esac > "$TMP/want"
    cat "$TMP/install-piped" >> "$TMP/want"
    # shellcheck disable=SC2086
    in_terminal $size "$E" install || fail "install exited $? in a terminal of $size ($run)"
    cmp -s "$TMP/terminal" "$TMP/want" ||
      fail "install did not print in a terminal of $size ($run) the banner it had there, then what it prints piped: $(cmp "$TMP/terminal" "$TMP/want" 2>&1)"
    unset NO_COLOR TERM
  done 3<<'RUNS'
short 79 24
narrow 78 40
no-color 100 40
dumb 100 40
RUNS
  [ -z "$(ls -A "$TMPDIR")" ] || fail "a terminal that cannot show the picture had its folder made: $(ls -A "$TMPDIR")"
}

CASES="status_and_install_show_the_picture the_banner_goes_round_its_loop an_npm_install_shows_the_picture_too
status_fills_the_bar_then_prints_its_report install_plays_the_banner_once_while_it_works
install_goes_round_the_loop_while_a_step_runs install_prints_its_notes_below_the_picture
a_step_that_fails_stops_the_picture ctrl_c_stops_install_and_leaves_the_terminal_usable
ctrl_c_stops_status_and_leaves_the_terminal_usable a_terminal_that_cannot_show_it_gets_no_picture"
