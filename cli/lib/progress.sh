# The picture install and status show while they work, in a terminal that
# can show all of it: the banner at the top, moving, a bar under it that
# fills as each of the command's steps finishes, and under the bar one line
# that says what is happening now. Sourced by cli/ocnus.
#
# The command calls progress_begin once, saying how many steps it has,
# progress_next as each step starts, and progress_end once the last one has
# finished. The picture shows only where stdout is a terminal of at least 79
# columns and 25 rows, the banner's 23 with the bar and the line, whose TERM
# is not dumb, and where NO_COLOR is not set. Anywhere else, progress_begin
# gives install the banner (banner.sh) and status nothing, the other calls do
# nothing, and both commands print what they always have.
#
# One process draws all of it, the frames, the bar and the line, so that no
# second writer can cut into a frame: progress_draw, in the background, with
# the terminal as its stdout. The command goes on in the main shell, as it
# does without the picture, so that set -e, die and Ctrl-C act on it as they
# always have. What it prints is held back meanwhile: its stdout, and its
# stderr when that is the terminal, go to a file in the picture's folder,
# which mktemp makes in TMPDIR. As each step starts, the command writes how
# many steps have finished and the step's line to another file there, which
# the drawing process reads before each frame. bash has what it starts in the
# background ignore Ctrl-C, so the drawing process is never ended by a
# signal: the command tells it, through that file, to end or to stop, and
# waits for it before it prints anything itself.
#
# At the end the bar is full, the line's row is empty, and the command
# prints from that row: status all it held back, then its closing lines,
# and install only its notes, the lines `note` prints, then its "Done"
# line. On an error, or Ctrl-C, the picture stops where it is, the bar and
# the line showing the step that was running, and all that was held back is
# printed below it, the error with it.

# The rows the picture takes: the banner's 23, the bar, on the row where the
# cursor waits under the banner, and the line under the bar.
PROGRESS_ROWS=$((BANNER_ROWS + 1))

# The colours of the bar: the share of the steps that have finished in the
# rope's, and the rest in the drawing's grey.
PROGRESS_DONE='38;5;179' PROGRESS_LEFT='38;5;243'

# While the picture shows: its folder, the drawing process, the command
# (install or status), how many steps it has and how many have started, and
# what the bar and the line should show now: how many steps have finished,
# a space, and the line. PROGRESS_STOPPED is 1 once the picture was told to
# stop. Once progress_finish is putting the picture away, PROGRESS_ENDING is
# 1, and a signal that comes then is kept in PROGRESS_GOT, for it to end
# ocnus as that signal would once it is done.
PROGRESS_DIR='' PROGRESS_PID='' PROGRESS_WHAT='' PROGRESS_STEPS=0 PROGRESS_AT=0
PROGRESS_SHOWS='' PROGRESS_STOPPED='' PROGRESS_ENDING='' PROGRESS_GOT=''

# Whether stdout is a terminal that can show the whole picture.
progress_fits() {
  [ -z "${NO_COLOR:-}" ] && [ "${TERM:-}" != dumb ] || return 1
  banner_size || return 1
  [ "$TTY_COLS" -ge "$BANNER_COLS" ] && [ "$TTY_ROWS" -ge "$PROGRESS_ROWS" ]
}

# Show the picture, for a command with this many steps, or where it cannot
# show, give install the banner and status nothing. As with the banner,
# nothing here can stop or fail the command: where the folder cannot be
# made, it is as if the terminal could not show the picture.
#
# The folder is made in TMPDIR, or /tmp where that is not set, from a
# template that names it: given no template, macOS's mktemp makes it in a
# folder of its own choosing whatever TMPDIR says, and Linux's in TMPDIR.
#
# The drawing process starts with the terminal as its stdout, and the
# terminal is then kept on 8 and 9, as bash 3.2 has no {fd}> to pick free
# ones, for progress_finish to give stdout and stderr back. The traps are set,
# and cleared, as task_start sets its own (task.sh): EXIT for an error, such
# as die or a command that fails under set -e, and INT and TERM for Ctrl-C and
# a kill.
#   progress_begin <install|status> <steps>
progress_begin() {
  local what=$1 steps=$2 dir tmp=${TMPDIR:-/tmp}
  [ -z "$PROGRESS_DIR" ] || return 0
  [ "$steps" -ge 1 ] 2>/dev/null || steps=1
  if ! progress_fits || ! dir=$(mktemp -d "${tmp%/}/ocnus-progress.XXXXXX" 2>/dev/null) || [ ! -d "$dir" ]; then
    [ "$what" != install ] || banner
    return 0
  fi
  if ! { printf '0 \n' > "$dir/state"; } 2>/dev/null; then
    rm -rf "$dir" 2>/dev/null || true
    [ "$what" != install ] || banner
    return 0
  fi
  PROGRESS_DIR=$dir PROGRESS_WHAT=$what PROGRESS_STEPS=$steps PROGRESS_AT=0
  PROGRESS_SHOWS='0 ' PROGRESS_STOPPED='' PROGRESS_ENDING='' PROGRESS_GOT=''
  progress_draw "$dir" "$what" "$steps" 2>/dev/null &
  PROGRESS_PID=$!
  exec 8>&1 9>&2
  exec > "$dir/out"
  [ ! -t 9 ] || exec 2>&1
  trap progress_stop EXIT
  trap 'progress_signal INT' INT
  trap 'progress_signal TERM' TERM
}

# The step before has finished, and this one starts: the bar takes in the
# one that finished, and the line becomes this one's. A line has no path in
# it, so that none can be too long for the row.
#   progress_next <line>
progress_next() {
  [ -n "$PROGRESS_DIR" ] || return 0
  PROGRESS_AT=$((PROGRESS_AT + 1))
  PROGRESS_SHOWS="$((PROGRESS_AT - 1)) $1"
  progress_say "$PROGRESS_SHOWS"
}

# The last step has finished: the bar fills, the line empties, the banner
# comes to rest, and what was held back is printed below the picture.
progress_end() {
  [ -n "$PROGRESS_DIR" ] || return 0
  PROGRESS_SHOWS="$PROGRESS_STEPS "
  progress_say end
  progress_finish
}

# Write what the drawing process reads before each frame, one line in its
# own file: how many steps have finished and the line of the one running;
# end once the last one has finished; or stop, with what the bar and the line
# show then, so that a step that fails before the drawing process has drawn
# it is still the one the picture stops on. Only the command writes it. It
# is written in one go, and a line caught half written has no newline yet,
# which the drawing process reads as nothing new.
#   progress_say <what>
progress_say() {
  { printf '%s\n' "$1" > "$PROGRESS_DIR/state"; } 2>/dev/null || true
}

# The EXIT trap: the command is ending with an error, before progress_end.
# Nothing in a trap on EXIT may fail under set -e, or ocnus would exit with
# that failure's status rather than with the error's own.
progress_stop() {
  set +e
  [ -n "$PROGRESS_DIR" ] || return 0
  PROGRESS_STOPPED=1
  progress_say "stop $PROGRESS_SHOWS"
  progress_finish
}

# The INT and TERM traps: stop the picture where it is, print what was held
# back, then end as that signal would have ended ocnus, as banner_play does,
# so that whatever ran ocnus sees it end the same way. A signal that comes
# while the picture is being put away already only stops the drawing, and
# progress_finish ends ocnus with it once it is done.
#   progress_signal <INT|TERM>
progress_signal() {
  PROGRESS_GOT=$1
  [ -n "$PROGRESS_DIR" ] || { trap - "$1"; kill -"$1" $$; }
  PROGRESS_STOPPED=1
  progress_say "stop $PROGRESS_SHOWS"
  [ -n "$PROGRESS_ENDING" ] || progress_finish
}

# Put the picture away: wait for the drawing process to end or stop, give
# stdout and stderr back to the terminal, show the cursor, whatever became of
# the drawing process, and print what was held back. That is all of it for
# status, and after a stop; for install it is only the notes. Then remove the
# folder and clear the traps. A signal cuts a wait short, so it waits again
# until the drawing process is gone. What was held back is printed by the
# shell itself, with no program that Ctrl-C could stop half way.
progress_finish() {
  local dir=$PROGRESS_DIR pid=$PROGRESS_PID held line=''
  PROGRESS_ENDING=1
  while kill -0 "$pid" 2>/dev/null; do wait "$pid" 2>/dev/null || true; done
  { exec 1>&8 2>&9; } 2>/dev/null || true
  printf '\033[?25h' 2>/dev/null || true
  held=$dir/out
  [ -n "$PROGRESS_STOPPED" ] || [ "$PROGRESS_WHAT" != install ] || held=$dir/notes
  if [ -f "$held" ]; then
    { while IFS= read -r line; do printf '%s\n' "$line"; done
      [ -z "$line" ] || printf '%s' "$line"; } < "$held" 2>/dev/null || true
  fi
  rm -rf "$dir" 2>/dev/null || true
  { exec 8>&- 9>&-; } 2>/dev/null || true
  PROGRESS_DIR='' PROGRESS_PID='' PROGRESS_STOPPED='' PROGRESS_ENDING=''
  trap - EXIT INT TERM
  [ -z "$PROGRESS_GOT" ] || kill -"$PROGRESS_GOT" $$
}

# Print a line the way say does, and while the picture shows, keep it for
# after the picture too: install prints its notes there, the lines that say
# something was skipped, is waiting, could not be done or is left for the
# human to do. Without the picture it is say.
#   note <line>
note() {
  say "$@"
  [ -z "$PROGRESS_DIR" ] || { printf '%s\n' "$*" >> "$PROGRESS_DIR/notes"; } 2>/dev/null || true
}

# --- the drawing process ----------------------------------------------------

# Draw the bar on the cursor's row, which is the bar's, and go back to the
# start of the row: 79 ━, the finished share in the rope's colour and the
# rest in the drawing's grey. A share is a whole number of steps. The braces
# matter: bash 3.2 reads the first byte of ━ after a bare $name as part of
# the name.
#   progress_bar <finished> <steps>
progress_bar() {
  local fill i=0 got='' left='' n=$1
  case $n in '' | *[!0-9]*) n=0 ;; esac
  [ "$n" -le "$2" ] || n=$2
  fill=$((BANNER_COLS * n / $2))
  while [ "$i" -lt "$BANNER_COLS" ]; do
    if [ "$i" -lt "$fill" ]; then got="${got}━"; else left="${left}━"; fi
    i=$((i + 1))
  done
  [ -z "$got" ] || printf '\033[%sm%s' "$PROGRESS_DONE" "$got"
  [ -z "$left" ] || printf '\033[%sm%s' "$PROGRESS_LEFT" "$left"
  printf '\033[0m\r'
}

# Write the line under the bar, in place of what was there, from the bar's
# row, and go back to the start of the bar's row.
#   progress_line <line>
progress_line() { printf '\033[1B\033[2K%s\r\033[1A' "$1"; }

# Draw the still banner again over a moving one, from the bar's row: go up
# to its first row, then print each line after clearing its row. The cursor
# ends back on the bar's row.
progress_redraw() {
  local line
  printf '\033[%sA' "$((BANNER_ROWS - 1))"
  while IFS= read -r line; do printf '\033[2K%b\n' "$line"; done < <(banner_art)
}

# The drawing process, in the background, with the terminal as its stdout
# and nothing on its stderr. It hides the cursor and prints the still
# banner, then makes the line's row below the bar's, clears it, and draws the
# empty bar. The cursor then waits at the start of the bar's row, where each
# frame starts and ends. Then, before each frame, it reads what the command
# wrote, and draws the bar and the line again when what they should show has
# changed: the bar first, then the line.
#
# The banner moves as banner_frames has it move, and after their 28th frame
# goes on with banner_loop's, then round from banner_frames' second, for as
# long as the command works. Once the command says the end, it draws the bar
# full and the line empty. Then status has the still banner drawn again at
# once, within a frame's 0.11 seconds, with no frame after the full bar.
# install plays on to banner_frames' closing frame, which leaves the still
# banner, so that its banner moves for about three seconds, as it does
# without the picture, or, once the play is over, has the still banner drawn
# again. Either way the cursor then goes down to the line's row, where the
# command prints.
#
# Told to stop, or once the command's process is gone, it stops after the
# frame it is on, with the bar and the line of the step that was running,
# puts the colour back, and goes down below the line. It shows the cursor
# itself only when the command is gone, which would have shown it. INT is
# ignored in what bash starts in the background, and TERM is ignored here,
# so that a kill of the whole process group stops it only through the
# command.
#   progress_draw <folder> <install|status> <steps>
progress_draw() {
  local dir=$1 what=$2 steps=$3 frames=() closing line play state want shown='0 ' ending='' stopping=''
  local i=0 played=0
  set +eu
  trap '' TERM
  printf '\033[?25l'
  banner_still 1
  printf '\n\033[2K\033[1A'
  progress_bar 0 "$steps"
  while IFS= read -r line; do frames[${#frames[@]}]=$line; done < <(banner_frames)
  play=$((${#frames[@]} - 1))
  closing=${frames[$play]}
  unset "frames[$play]"
  while IFS= read -r line; do frames[${#frames[@]}]=$line; done < <(banner_loop)
  while :; do
    want=$shown
    if IFS= read -r state < "$dir/state"; then
      case $state in
        end) ending=1 want="$steps " ;;
        stop\ *) stopping=1 want=${state#stop } ;;
        *) want=$state ;;
      esac
    fi
    kill -0 $$ 2>/dev/null || stopping=1
    if [ "$want" != "$shown" ]; then
      shown=$want
      progress_bar "${want%% *}" "$steps"
      progress_line "${want#* }"
    fi
    [ -z "$stopping" ] || break
    if [ -n "$ending" ] && { [ "$what" != install ] || [ "$played" -ge "$play" ]; }; then
      if [ "$what" = install ] && [ "$played" = "$play" ]; then printf '%b' "${closing#* }"
      else progress_redraw
      fi
      printf '\n'
      return 0
    fi
    line=${frames[$i]}
    printf '%b' "${line#* }"
    sleep "${line%% *}"
    played=$((played + 1)) i=$((i + 1))
    [ "$i" -lt "${#frames[@]}" ] || i=1
  done
  printf '\033[0m\n\n'
  kill -0 $$ 2>/dev/null || printf '\033[?25h'
}
