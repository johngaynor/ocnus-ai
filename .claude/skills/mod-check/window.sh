#!/usr/bin/env bash
# window.sh start [<folder>] | shot [<file.png>] | stop
#
# A second Herdr window, beside the human's own, that runs this worktree's
# mods and layouts, for `herdr-app shot` pictures of a changed mod before it
# merges. It leaves the human's window, its home (~/.config/herdr-app), the
# live copy's mods and the human's herdr-core and its terminals as they were:
#   - its home, HERDR_APP_HOME, is a folder of its own whose mods/ links the
#     worktree's herdr/mods/<mod>, each that has a mod.json, so that a mod
#     reloads as the worktree's changes, and whose layouts/ has a copy of each
#     file in herdr/layouts/, since Herdr rewrites a shown layout when it
#     places a mod in it; with the welcome skipped, the layout showcase, this
#     version's update notes seen, and sounds and telemetry off;
#   - it runs a herdr-core of its own: HC_SESSION names a session whose state,
#     socket included, is in the same folder (XDG_STATE_HOME), so its spaces
#     and terminals are its own, and it never asks the human's core;
#   - this worktree's cli/ is first on its PATH, so its mods run the
#     worktree's ocnus, which runs only the commands that read
#     (cli/lib/guard.sh);
#   - it gets none of this session's own HC_*, HERDR_*, CLAUDE* variables,
#     OCNUS_LIVE, OCNUS_SPACE, OCNUS_CARD or XDG_RUNTIME_DIR, which name the
#     human's core, the agent's terminal and its card.
#
# start [<folder>]   starts the window and shows showcase, and with a folder
#                    opens a space there, such as an ocnus space's folder from
#                    `ocnus space ls`, for the mods that read the shown space.
#                    It prints the window's folder. One window per worktree:
#                    it refuses while this worktree's is up.
# shot [<file.png>]  saves the window's frame as a PNG, by default shot.png in
#                    a new mktemp -d folder, and prints the file's path.
# stop               ends the app start started, then its core, once it has
#                    checked that the core is the one whose state is in the
#                    window's folder, and removes the folder.
#
# The worktree keeps where its window is in the file ocnus-window in its own
# git folder (git rev-parse --absolute-git-dir), which goes with the worktree
# and shows in no git status. The window's folder is made in OCNUS_WINDOW_TMP,
# /tmp unless set: macOS takes a socket path of no more than 103 bytes, and
# the core's under the usual $TMPDIR would be longer. start waits
# OCNUS_WINDOW_WAIT seconds, 30 unless set, for the window to answer, and
# stops it when it has not.
set -uo pipefail

ME=window
WAIT=${OCNUS_WINDOW_WAIT:-30}
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)
ROOT=$(git -C "$HERE" rev-parse --show-toplevel 2>/dev/null) || {
  echo "$ME: $HERE is not in a git worktree" >&2
  exit 2
}
ROOT=$(cd "$ROOT" && pwd -P)
POINTER=$(git -C "$ROOT" rev-parse --absolute-git-dir)/ocnus-window || exit 2

say() { echo "$ME: $*" >&2; }

# The folder of this worktree's window, from the pointer, if there is one.
window_dir() {
  local dir=
  [ -f "$POINTER" ] || return 1
  IFS= read -r dir < "$POINTER" || [ -n "$dir" ] || return 1
  [ -n "$dir" ] && printf '%s\n' "$dir"
}

# The core session of the window in the folder $1: w and the folder's suffix,
# short, so that its socket path is too.
session_of() { local base=${1##*/}; printf 'w%s\n' "${base##*.}"; }

# window_env <folder>: set WENV to the env command that runs a command as the
# window's, with its home, its core's session and state, and this worktree's
# cli/ first on PATH.
window_env() {
  local dir=$1 name drop=()
  for name in $(env | sed -n 's/^\([A-Za-z_][A-Za-z0-9_]*\)=.*/\1/p'); do
    case $name in
      HC_* | HERDR_* | CLAUDE* | OCNUS_LIVE | OCNUS_SPACE | OCNUS_CARD | XDG_RUNTIME_DIR) drop+=(-u "$name") ;;
    esac
  done
  WENV=(env ${drop[@]+"${drop[@]}"} HERDR_APP_HOME="$dir/home" HC_SESSION="$(session_of "$dir")"
    XDG_STATE_HOME="$dir/state" TMPDIR="$dir/tmp/" HERDR_TELEMETRY=0 DO_NOT_TRACK=1
    PATH="$ROOT/cli:$PATH")
}

# in_window <folder> <seconds> <command>...: run the command as the window's,
# ended by SIGALRM if it is still going after that many seconds, as a call to
# a window that does not answer would be.
in_window() {
  local dir=$1 secs=$2
  shift 2
  window_env "$dir"
  "${WENV[@]}" perl -e '$s = shift; alarm $s; exec @ARGV or die "$ARGV[0]: $!\n"' "$secs" "$@"
}

# The id of the window's own core, from the state its session keeps in the
# window's folder, once that core has started.
own_core() {
  sed -n 's/.*"id": *"\([^"]*\)".*/\1/p' "$1/state/herdr-core/$(session_of "$1")/core.json" 2>/dev/null | head -1
}

# The id and the pid of the core the window's session reaches, if one answers.
core_status() { in_window "$1" 20 hc server status --json 2>/dev/null; }

# Whether the pid in the file $1 is a herdr-app still running, and not some
# other process that has its number now. It and answers read what the
# command printed whole before grep looks at it: piped into grep -q, the
# command would be cut off as it wrote once grep had found its line, and
# under pipefail a window that is up would seem not to be.
app_alive() {
  local pid='' cmd=''
  pid=$(cat "$1" 2>/dev/null) && [ -n "$pid" ] || return 1
  kill -0 "$pid" 2>/dev/null || return 1
  cmd=$(ps -o command= -p "$pid" 2>/dev/null) && grep -q 'herdr-app\|Herdr\.app' <<<"$cmd"
}

# The window answers, with a layout shown.
answers() {
  local status=''
  status=$(in_window "$1" 5 herdr-app status 2>/dev/null) && grep -q '"layout": *"' <<<"$status"
}

start() {
  local folder=${1:-} dir home m l version i ours id
  if dir=$(window_dir); then
    if app_alive "$dir/app.pid"; then
      say "this worktree's window is up already, in $dir: run window.sh stop first"
      return 1
    fi
    say "a window that is no longer up left $dir: removing it first"
    stop || return 1
  fi
  if [ -n "$folder" ]; then
    [ -d "$folder" ] || { say "there is no folder $folder"; return 2; }
    folder=$(cd "$folder" && pwd -P) || return 2
  fi
  command -v herdr-app >/dev/null || { say "there is no herdr-app on PATH"; return 2; }
  command -v hc >/dev/null || { say "there is no hc on PATH"; return 2; }
  dir=$(mktemp -d "${OCNUS_WINDOW_TMP:-/tmp}/ocnus-window.XXXXXX") || return 2
  printf '%s\n' "$dir" > "$POINTER"
  home=$dir/home
  mkdir -p "$home/mods" "$home/layouts" "$dir/state" "$dir/tmp"
  for m in "$ROOT"/herdr/mods/*/; do
    m=${m%/}
    [ -f "$m/mod.json" ] && ln -s "$m" "$home/mods/${m##*/}"
  done
  for l in "$ROOT"/herdr/layouts/*; do
    [ -f "$l" ] && cp "$l" "$home/layouts/${l##*/}"
  done
  version=$(herdr-app --version 2>/dev/null | awk '{ print $2 }')
  printf '{"layout": "showcase", "frame.welcomed": "skipped"}\n' > "$home/shared.json"
  printf '{"sounds": {"enabled": false}, "telemetry": false}\n' > "$home/settings.json"
  printf '{"last_run": "%s", "presented": []}\n' "$version" > "$home/update-notes.json"

  window_env "$dir"
  "${WENV[@]}" nohup herdr-app < /dev/null > "$dir/app.log" 2>&1 &
  echo $! > "$dir/app.pid"
  for i in $(seq 1 "$WAIT"); do
    answers "$dir" && break
    if ! app_alive "$dir/app.pid"; then
      say "the window ended as it started; what it said:"
      tail -20 "$dir/app.log" >&2
      stop
      return 1
    fi
    sleep 1
  done
  if ! answers "$dir"; then
    say "the window did not answer in ${WAIT}s; what it said:"
    tail -20 "$dir/app.log" >&2
    stop
    return 1
  fi
  ours=$(own_core "$dir")
  id=$(core_status "$dir" | jq -r '.core.id // empty' 2>/dev/null)
  if [ -z "$ours" ] || [ "$id" != "$ours" ]; then
    say "the window's core is not one of its own, with its state in $dir/state (it is ${id:-not answering}): stopping the window, and no core"
    stop
    return 1
  fi
  if ! in_window "$dir" 20 herdr-app do layout.switch --name showcase > /dev/null; then
    say "the window would not show showcase"
    stop
    return 1
  fi
  if [ -n "$folder" ] && ! in_window "$dir" 20 herdr-app do space.new --name "${folder##*/}" --folder "$folder" > /dev/null; then
    say "the window would not open a space in $folder"
    stop
    return 1
  fi
  echo "$dir"
}

shot() {
  local dir file=${1:-}
  dir=$(window_dir) && app_alive "$dir/app.pid" || {
    say "this worktree has no window up: run window.sh start first"
    return 1
  }
  if [ -z "$file" ]; then
    file=$(mktemp -d)/shot.png || return 2
  fi
  case $file in
    *.png) ;;
    *) say "a shot is a PNG: name a file that ends in .png"; return 2 ;;
  esac
  case $file in /*) ;; *) file=$PWD/$file ;; esac
  in_window "$dir" 20 herdr-app shot "$file"
}

stop() {
  local dir pid i status id ours cpid
  dir=$(window_dir) || { say "this worktree has no window"; return 0; }
  if app_alive "$dir/app.pid"; then
    pid=$(cat "$dir/app.pid")
    kill "$pid" 2>/dev/null
    for i in $(seq 1 15); do
      app_alive "$dir/app.pid" || break
      sleep 1
    done
    app_alive "$dir/app.pid" && kill -9 "$pid" 2>/dev/null
  fi
  # Only the core whose state is in the window's folder is stopped: any
  # other, such as one a socket in herdr-core's config.toml names for every
  # session, is left as it is.
  ours=$(own_core "$dir")
  if [ -n "$ours" ]; then
    status=$(core_status "$dir")
    id=$(printf '%s' "$status" | jq -r '.core.id // empty' 2>/dev/null)
    cpid=$(printf '%s' "$status" | jq -r '.pid // empty' 2>/dev/null)
    if [ -n "$id" ] && [ "$id" != "$ours" ]; then
      say "the window's session reaches the core $id, not its own, $ours: left that core running, and $dir as it is"
      return 1
    fi
    if [ -n "$id" ] && [ -n "$cpid" ]; then
      in_window "$dir" 20 hc server stop > /dev/null 2>&1
      for i in $(seq 1 15); do
        kill -0 "$cpid" 2>/dev/null || break
        sleep 1
      done
      if kill -0 "$cpid" 2>/dev/null; then
        say "the window's core, $cpid, is still running: left $dir as it is"
        return 1
      fi
    fi
  fi
  if app_alive "$dir/app.pid"; then
    say "the window's app, $(cat "$dir/app.pid"), is still running: left $dir as it is"
    return 1
  fi
  rm -rf "$dir"
  rm -f "$POINTER"
  echo "stopped: removed $dir"
}

case ${1:-} in
  start) shift; start "$@" ;;
  shot) shift; shot "$@" ;;
  stop) stop ;;
  *)
    echo "usage: window.sh start [<folder>] | shot [<file.png>] | stop" >&2
    exit 2
    ;;
esac
