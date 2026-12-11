# `ocnus web`: the page that lists the questions that wait on the human in
# every space, served to the devices on their tailnet, such as a phone, while
# the command runs. Sourced by cli/ocnus.
#
# It serves nothing until it has found what it needs: the name `ocnus
# install` gave this machine (machine.sh), which the page shows at its top
# and in its title, so that pages from two machines are not taken for each
# other; Tailscale, running and signed in, with a name for this machine on
# the tailnet; and node. Then it starts web/server.mjs, bound to 127.0.0.1
# alone, so that no other machine on the local network can reach it, with
# the login the Mac is signed in to Tailscale with, the one login whose
# devices the server shows an agent's terminal, and
# `tailscale serve` in the foreground as its child, which puts the server at
# https://<this machine's name on the tailnet>/ for the tailnet's devices
# alone, so that two machines on one tailnet each serve at their own name. A
# foreground serve's config is Tailscale's for as long as the serve runs, so
# once it ends the address serves nothing. Ctrl-C, or the end of either
# process, ends both. The page itself, and what the server runs, are in web/
# (see web/server.mjs).
#
# While it serves, it keeps a record of itself in web.json in ocnus's folder:
# its own process, when that process started, the port and the address. So
# `ocnus web status` says from anywhere whether the page is serving, `ocnus
# web stop` ends it from anywhere, as Ctrl-C in its terminal would, and a
# second `ocnus web` starts no second page. A record whose process has ended,
# or whose process started at another time, as when the run was killed with
# -9 and its process number given to another, is off, and is removed.
#
# `ocnus web start` runs the same checks, then starts plain `ocnus web` in a
# session of its own, with no terminal and none of the pipes of whatever
# started it, its output in web.log in ocnus's folder, and returns once that
# run has recorded itself and its serve has held for a moment. So the page
# serves with no terminal held, until `ocnus web stop` or a restart. It is no
# launchd agent itself: `ocnus web login on` writes one, which runs `ocnus
# web start --at-login` at each login, so that the page starts with the Mac
# (web-login.sh).
#
# `ocnus web machines` lists the other machines whose ocnus page is on the
# tailnet, for the buttons at the top of the page that go to each one's
# (web-machines.sh).
#
# A worktree's copy refuses `ocnus web`, `ocnus web start`, `ocnus web stop`,
# `ocnus web login` and `ocnus web machines`, as it does any command that
# changes the machine (guard.sh): the first two start a server and change
# what the tailnet serves, the third ends them, the fourth writes or removes
# a launchd agent, and the last writes the machines it remembers. `ocnus web status` only reads, and there it leaves a record
# that is off as it is.

WEB_USAGE='usage: ocnus web [--port <port>] | ocnus web start [--port <port>] | ocnus web status [--json] | ocnus web stop | ocnus web login on|off | ocnus web machines [--json]'
# The port the server listens on, on 127.0.0.1, when --port gives none.
WEB_PORT=4317
# Where the macOS app keeps Tailscale's command, which it does not put on the
# PATH. OCNUS_TAILSCALE_APP names another place, as the tests do.
WEB_TAILSCALE_APP=/Applications/Tailscale.app/Contents/MacOS/Tailscale
# How long the server has to say it listens, in whole seconds, as bash 3.2's
# read -t takes them.
WEB_START_S=10
# How long `ocnus web stop` waits for the page to stop, in tenths of a second.
WEB_STOP_TENTHS=100
# How long `ocnus web start` waits for the run it starts to record itself, in
# tenths of a second: the server's WEB_START_S, and Tailscale's answer, with
# time to spare.
WEB_UP_TENTHS=200
# How long the serve has to hold once the run has recorded itself, in tenths
# of a second, before `ocnus web start` says the page serves: a serve already
# on port 443 ends Tailscale's at once, and the run within a second of it.
WEB_HOLD_TENTHS=20

# What web_args read: the port, as given or WEB_PORT, and, for `web start`,
# whether launchd runs it at login, with --at-login (web-login.sh): 1 or 0.
WEB_ARG_PORT=''
WEB_ARG_AT_LOGIN=0

# What web_ready found: this machine's name, Tailscale's command, this
# machine's name on the tailnet, the login it is signed in to Tailscale with,
# or empty, and node.
WEB_MACHINE=''
WEB_TS=''
WEB_NAME=''
WEB_LOGIN=''
WEB_NODE=''

# What cmd_web has started, for web_stop: the server's process, the serve's,
# the scratch folder that holds the pipe the server answers on, and the
# address and the port once they have been given.
WEB_SERVER=''
WEB_SERVE=''
WEB_SCRATCH=''
WEB_URL=''
WEB_PORT_ON=''

# What web_serving read from the record of the page that serves: its
# process, the port and the address.
WEB_ON_PID=''
WEB_ON_PORT=''
WEB_ON_URL=''

# web_record: the path of the record of the page that serves.
web_record() { printf '%s\n' "$ENT_HOME/web.json"; }

# web_started <process>: when the process started, as ps gives it, in the C
# locale so that every run reads it the same way, or fail when there is no
# such process. A process that has ended, but that its parent has not waited
# for yet, is a zombie, which ps still lists: it has ended all the same.
web_started() {
  local line stat
  line=$(LC_ALL=C ps -o stat= -o lstart= -p "$1" 2>/dev/null) || return 1
  line=$(printf '%s' "$line" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')
  stat=${line%%[[:space:]]*}
  case $stat in '' | Z*) return 1 ;; esac
  line=${line#"$stat"}
  line=$(printf '%s' "$line" | sed -e 's/^[[:space:]]*//')
  [ -n "$line" ] || return 1
  printf '%s\n' "$line"
}

# web_record_mine: write the record of this run's page, as it serves it, in
# one rename, so that no reader sees half of it.
web_record_mine() {
  local file tmp started
  file=$(web_record)
  started=$(web_started "$$") || started=''
  mkdir -p "$ENT_HOME"
  tmp=$(mktemp "$file.XXXXXX") || return 0
  if jq -n --argjson pid "$$" --arg started "$started" --argjson port "$WEB_PORT_ON" --arg url "$WEB_URL" \
    '{pid: $pid, started: $started, port: $port, url: $url}' > "$tmp" 2>/dev/null; then
    mv -f "$tmp" "$file"
  else
    rm -f "$tmp"
  fi
}

# web_unrecord_mine: remove the record, when it names this run alone, so
# that a run that ends never removes another's.
web_unrecord_mine() {
  local file pid
  file=$(web_record)
  [ -f "$file" ] || return 0
  pid=$(jq -r '.pid // empty' "$file" 2>/dev/null) || pid=''
  [ "$pid" != "$$" ] || rm -f "$file"
}

# web_serving: whether a page started with `ocnus web` is serving, as its
# record says: the process it names is running, and started when the record
# says it did. Sets WEB_ON_PID, WEB_ON_PORT and WEB_ON_URL from it. A record
# that says otherwise, or that cannot be read, is removed, but in a worktree's
# guarded copy, which changes nothing.
web_serving() {
  local file rec='' pid='' started='' port='' url='' now=''
  WEB_ON_PID='' WEB_ON_PORT='' WEB_ON_URL=''
  file=$(web_record)
  [ -f "$file" ] || return 1
  # With no jq, which writes the record, it cannot be read: left as it is.
  command -v jq >/dev/null 2>&1 || return 1
  # The fields are split at the unit separator, not at a tab, which read
  # would take as one with the tabs next to it, so that an empty field would
  # take the next one's place.
  rec=$(jq -r 'if type == "object" then [(.pid // "" | tostring), (.started // "" | tostring), (.port // "" | tostring), (.url // "" | tostring)] | join("\u001f") else "" end' \
    "$file" 2>/dev/null) || rec=''
  IFS=$'\037' read -r pid started port url <<< "$rec" || true
  case $pid in '' | *[!0123456789]*) pid='' ;; esac
  if [ -n "$pid" ] && [ -n "$started" ] && [ -n "$url" ] && now=$(web_started "$pid") && [ "$now" = "$started" ]; then
    WEB_ON_PID=$pid WEB_ON_PORT=$port WEB_ON_URL=$url
    return 0
  fi
  [ "${GUARDED:-0}" = 1 ] || rm -f "$file"
  return 1
}

# ocnus web status [--json]: whether the page is serving, and where, and,
# on a second line or in "login", whether it starts at login (web-login.sh).
# Exits 0 either way.
web_status() {
  local json=0 login=false
  case $# in
    0) ;;
    1) [ "$1" = --json ] || die "$WEB_USAGE"; json=1 ;;
    *) die "$WEB_USAGE" ;;
  esac
  ! web_at_login_is_on || login=true
  if web_serving; then
    if [ "$json" = 1 ]; then
      jq -cn --arg url "$WEB_ON_URL" --arg port "$WEB_ON_PORT" --argjson login "$login" \
        '{serving: true, url: $url, port: ($port | tonumber? // null), login: $login}'
    else
      say "ocnus web is serving the page at $WEB_ON_URL, from 127.0.0.1:$WEB_ON_PORT. To stop it, run: ocnus web stop"
    fi
  elif [ "$json" = 1 ]; then
    printf '{"serving":false,"url":null,"port":null,"login":%s}\n' "$login"
  else
    say "ocnus web is not serving the page. To serve it, run: ocnus web"
  fi
  [ "$json" = 1 ] && return 0
  if [ "$login" = true ]; then
    say "The page starts at each login. To turn that off, run: ocnus web login off"
  else
    say "The page does not start at login. To have it start at each login, run: ocnus web login on"
  fi
}

# ocnus web stop: end the page ocnus web serves, with TERM to its run, as
# Ctrl-C in its terminal would, and wait for the run to end. With no page
# serving, say so and change nothing.
web_stop_page() {
  local pid started url n=$WEB_STOP_TENTHS now
  [ "$#" -eq 0 ] || die "$WEB_USAGE"
  if ! web_serving; then
    say "ocnus web is not serving the page, so there is nothing to stop."
    return 0
  fi
  pid=$WEB_ON_PID
  url=$WEB_ON_URL
  started=$(web_started "$pid") || started=''
  kill -TERM "$pid" 2>/dev/null || true
  while now=$(web_started "$pid") && [ "$now" = "$started" ] && [ "$n" -gt 0 ]; do
    n=$((n - 1))
    sleep 0.1
  done
  if now=$(web_started "$pid") && [ "$now" = "$started" ]; then
    die "ocnus web, process $pid, was still running $((WEB_STOP_TENTHS / 10))s after it was told to stop, so $url may still serve the page."
  fi
  # The run removes its record as it ends: one that did not, such as one
  # ended before it could, is off now, and web_serving removes it.
  web_serving || true
  say "Stopped: $url no longer serves the page."
}

# web_tailscale: the path of Tailscale's command, `tailscale` on the PATH or
# else the macOS app's, or fail when there is neither.
web_tailscale() {
  local app=${OCNUS_TAILSCALE_APP:-$WEB_TAILSCALE_APP}
  if command -v tailscale >/dev/null 2>&1; then command -v tailscale; return 0; fi
  [ -f "$app" ] && [ -x "$app" ] || return 1
  printf '%s\n' "$app"
}

# web_ts_state <status>: Tailscale's state, its BackendState in what
# `tailscale status --json` printed, such as Running, or nothing when it
# gives none, as when its daemon is not running at all. web_name reads it for
# its messages, and the run at login waits on it (web-login.sh).
web_ts_state() {
  local state=''
  state=$(jq -r 'if type == "object" then .BackendState // "" else "" end' <<< "$1" 2>/dev/null) || state=''
  printf '%s\n' "$state"
}

# web_name <tailscale> <status>: this machine's name on the tailnet, without
# the dot that ends it, as the page's address needs it, or stop, saying which
# of Tailscale's states keeps it from serving: not running, not signed in, or
# with no name. <status> is what `tailscale status --json` printed, read
# whatever its exit code, since it prints the state and exits non-zero when
# stopped or signed out, and nothing it can read when its daemon is not
# running at all.
web_name() {
  local ts=$1 status=$2 state='' name=''
  state=$(web_ts_state "$status")
  case $state in
    Running) ;;
    NeedsLogin)
      die "Tailscale is not signed in, so ocnus web served nothing. Sign in to Tailscale, then run ocnus web again." ;;
    NeedsMachineAuth)
      die "Tailscale is signed in, but this machine waits for an admin of the tailnet to approve it, so ocnus web served nothing. Once it is approved, run ocnus web again." ;;
    Stopped)
      die "Tailscale is not running: it is installed but stopped, so ocnus web served nothing. Turn Tailscale on, then run ocnus web again." ;;
    '')
      die "Tailscale is not running: $ts status --json gave no state, so ocnus web served nothing. Open Tailscale, then run ocnus web again." ;;
    *)
      die "Tailscale is not running yet: its state is $state, so ocnus web served nothing. Once Tailscale is connected, run ocnus web again." ;;
  esac
  name=$(jq -r '.Self.DNSName? // "" | strings' <<< "$status" 2>/dev/null) || name=''
  name=${name%.}
  case $name in
    '' | *[!abcdefghijklmnopqrstuvwxyz0123456789.-]* | .* | *..*)
      die "Tailscale is running, but gives this machine no name on the tailnet that an address can use, so ocnus web served nothing. Turn on MagicDNS for the tailnet, then run ocnus web again." ;;
  esac
  printf '%s\n' "$name"
}

# web_login <status>: the login this machine is signed in to Tailscale with,
# as its user's LoginName in what `tailscale status --json` printed, the
# status web_name read, or nothing when it gives none. tailscale serve gives
# the same login in the header Tailscale-User-Login of each request from a
# device signed in with it, which is how the server tells the Mac's own
# devices (web/server.mjs).
web_login() {
  jq -r '(.User? // {})[(.Self.UserID? // "" | tostring)].LoginName? // "" | strings' <<< "$1" 2>/dev/null || true
}

# web_end <process>: end it, with TERM, and wait for it, for 5 seconds at most
# before it is killed. A process already gone is left as it is.
web_end() {
  local pid=$1 n=50
  [ -n "$pid" ] || return 0
  kill "$pid" 2>/dev/null || return 0
  while kill -0 "$pid" 2>/dev/null && [ "$n" -gt 0 ]; do
    n=$((n - 1))
    sleep 0.1
  done
  kill -9 "$pid" 2>/dev/null || true
  wait "$pid" 2>/dev/null || true
}

# web_stop: end the serve, then the server, and remove the scratch folder,
# whichever of them were started. Run once, at the exit trap, however
# cmd_web ends: Ctrl-C, a TERM, one of the two ending, or a check that stops
# it.
web_stop() {
  trap - EXIT INT TERM
  web_unrecord_mine
  web_end "$WEB_SERVE"
  web_end "$WEB_SERVER"
  [ -z "$WEB_SCRATCH" ] || rm -rf "$WEB_SCRATCH"
  [ -z "$WEB_URL" ] || say "Stopped: $WEB_URL no longer serves the page."
}

# web_args <web|start> [--port <port>] [--at-login]: read the port, into
# WEB_ARG_PORT, and for start alone --at-login, into WEB_ARG_AT_LOGIN, or
# stop on anything else, or on a port that is not a number from 0 to 65535.
web_args() {
  local port=$WEB_PORT for=$1
  shift
  WEB_ARG_AT_LOGIN=0
  while [ "$#" -gt 0 ]; do
    case $1 in
      --port)
        [ "$#" -ge 2 ] || die "$WEB_USAGE"
        port=$2
        shift 2
        ;;
      --at-login)
        [ "$for" = start ] || die "$WEB_USAGE"
        WEB_ARG_AT_LOGIN=1
        shift
        ;;
      *) die "$WEB_USAGE" ;;
    esac
  done
  case $port in
    '' | *[!0123456789]*) die "the port has to be a number from 0 to 65535, not '$port'. $WEB_USAGE" ;;
  esac
  [ "${#port}" -le 5 ] && [ "$port" -le 65535 ] ||
    die "the port has to be a number from 0 to 65535, not '$port'. $WEB_USAGE"
  WEB_ARG_PORT=$port
}

# web_needs <what was not done> <the command to run again>: the checks of
# web_ready that a wait cannot fix, which come before Tailscale's state, into
# WEB_MACHINE, WEB_TS and WEB_NODE, or stop, saying what is missing, what was
# not done for it, and to run the command again once it is there: the
# machine's name, jq, Tailscale installed, node, and web/server.mjs. `ocnus
# web login on` runs them alone (web-login.sh).
web_needs() {
  # Before Tailscale is asked anything: with no name, nothing is served.
  WEB_MACHINE=$(machine_name) ||
    die "this machine has no name yet, and the page names the machine that serves it, so $1. Run ocnus install in a terminal to give it one, then run $2 again."
  command -v jq >/dev/null 2>&1 || die "jq is not installed, and ocnus web needs it to read what Tailscale says, so $1. Install it, then run $2 again."
  WEB_TS=$(web_tailscale) ||
    die "Tailscale is not installed: there is no tailscale command on the PATH, and none at ${OCNUS_TAILSCALE_APP:-$WEB_TAILSCALE_APP}, so $1. Install it from https://tailscale.com/download, sign in, then run $2 again."
  WEB_NODE=$(command -v node) ||
    die "node is not installed, and ocnus web needs it to serve the page, so $1. Install Node, then run $2 again."
  [ -f "$REPO/web/server.mjs" ] ||
    die "this copy of ocnus has no web/server.mjs, so $1. Run: ocnus update"
}

# web_ready: find what the page needs before anything is served, into
# WEB_MACHINE, WEB_TS, WEB_NODE, WEB_NAME and WEB_LOGIN, or stop, saying what
# is missing: what web_needs checks, then Tailscale running, with a name for
# this machine. `ocnus web` and `ocnus web start` both run it. Tailscale's
# status is read once, for the name and the login.
web_ready() {
  local status=''
  web_needs 'ocnus web served nothing' 'ocnus web'
  status=$("$WEB_TS" status --json 2>/dev/null) || true
  WEB_NAME=$(web_name "$WEB_TS" "$status") || exit 1
  WEB_LOGIN=$(web_login "$status")
}

# web_log: the path of the file that `ocnus web start` gives its run's
# output.
web_log() { printf '%s\n' "$ENT_HOME/web.log"; }

# web_start_failed <process> <why>: stop `ocnus web start`, with what its run
# said, from web.log, then why it serves nothing.
web_start_failed() {
  local log
  log=$(web_log)
  [ ! -s "$log" ] || cat "$log" >&2
  die "ocnus web start started ocnus web, process $1, but $2, so nothing is served. What it said, in $log, is above."
}

# ocnus web start [--port <port>] [--at-login]: serve the page as `ocnus
# web` does, in the background, with no terminal held, and return once it
# serves. With a page serving already, however it was started, say so and
# start none. With --at-login, as launchd runs it at login, it writes a
# dated line first, and a line with its exit code last, and waits for
# Tailscale to connect before it starts the page, unless a page serves by
# then (web-login.sh).
web_start() {
  local log pid n now started
  web_args start "$@"
  [ "$WEB_ARG_AT_LOGIN" = 0 ] || web_at_login_began
  [ "$WEB_ARG_AT_LOGIN" = 0 ] || web_serving || web_at_login_wait
  if web_serving; then
    say "ocnus web is serving the page already, at $WEB_ON_URL, from 127.0.0.1:$WEB_ON_PORT, so it started no second page. To stop it, run: ocnus web stop"
    return 0
  fi
  web_ready
  log=$(web_log)
  mkdir -p "$ENT_HOME"
  # A session of its own, so that no terminal and no process group of
  # whatever started it, such as a Herdr mod's exec, reaches it, and no
  # pipe of it either: input from /dev/null and output to the log. INT and
  # TERM as they are by default, so that the run's traps take them though
  # what started it ignored them, as nohup does HUP.
  pid=$(perl -MPOSIX=setsid -e '
    my $log = shift;
    defined(my $pid = fork) or die "could not start ocnus web: $!\n";
    if ($pid) { print "$pid\n"; exit 0 }
    setsid() or die "could not start ocnus web in a session of its own: $!\n";
    open(STDIN, "<", "/dev/null") or die "/dev/null: $!\n";
    open(STDOUT, ">", $log) or die "$log: $!\n";
    open(STDERR, ">&", \*STDOUT) or die "$log: $!\n";
    $SIG{$_} = "DEFAULT" for qw(HUP INT TERM);
    exec(@ARGV) or die "could not run ocnus web: $!\n";' \
    "$log" "$REPO/cli/ocnus" web --port "$WEB_ARG_PORT") ||
    die "could not start ocnus web in the background, so nothing is served."
  case $pid in '' | *[!0123456789]*) die "could not start ocnus web in the background, so nothing is served." ;; esac

  # Until the run records itself: it has started the server, and asked
  # Tailscale to serve it, and printed the address in the log.
  n=$WEB_UP_TENTHS
  until web_serving && [ "$WEB_ON_PID" = "$pid" ]; do
    web_started "$pid" >/dev/null || web_start_failed "$pid" 'it ended before it served the page'
    if [ "$n" -le 0 ]; then
      kill -TERM "$pid" 2>/dev/null || true
      web_start_failed "$pid" "it had not served the page $((WEB_UP_TENTHS / 10))s later, and was told to stop"
    fi
    n=$((n - 1))
    sleep 0.1
  done
  # Then until the serve has held: one that Tailscale refuses ends the run.
  started=$(web_started "$pid") || started=''
  n=$WEB_HOLD_TENTHS
  while [ "$n" -gt 0 ]; do
    now=$(web_started "$pid") && [ "$now" = "$started" ] ||
      web_start_failed "$pid" 'it ended as Tailscale began to serve the page'
    n=$((n - 1))
    sleep 0.1
  done
  web_serving && [ "$WEB_ON_PID" = "$pid" ] ||
    web_start_failed "$pid" 'it ended as Tailscale began to serve the page'
  say "Serving the questions that wait on you at $WEB_ON_URL, for the devices on your tailnet, from 127.0.0.1:$WEB_ON_PORT, in the background, with its output in $log. ocnus web stop stops it."
}

# ocnus web [--port <port>]: serve the page on 127.0.0.1:<port>, 4317 when
# none is given, or any free port for 0, and at this machine's address on the
# tailnet, which it prints, until Ctrl-C.
cmd_web() {
  local port='' line='' url=''
  case ${1:-} in
    start) shift; web_start "$@"; return ;;
    status) shift; web_status "$@"; return ;;
    stop) shift; web_stop_page "$@"; return ;;
    login) shift; web_at_login "$@"; return ;;
    machines) shift; web_machines "$@"; return ;;
  esac
  web_args web "$@"
  port=$WEB_ARG_PORT
  # One page at a time: a second run would only fight the first for the
  # tailnet's address.
  ! web_serving ||
    die "ocnus web is serving the page already, at $WEB_ON_URL, from 127.0.0.1:$WEB_ON_PORT, so it started no second page. To stop it, run: ocnus web stop"
  web_ready
  url="https://$WEB_NAME/"

  trap web_stop EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM
  WEB_SCRATCH=$(mktemp -d)
  mkfifo "$WEB_SCRATCH/said"
  # The server says on its first line that it listens, and on which port, or
  # why it could not. It writes nothing more there, and the pipe is kept
  # open until the end, so that it never writes to a closed one.
  "$WEB_NODE" "$REPO/web/server.mjs" --port "$port" --ocnus "$REPO/cli/ocnus" --host "$WEB_NAME" --machine "$WEB_MACHINE" \
    --login "$WEB_LOGIN" > "$WEB_SCRATCH/said" &
  WEB_SERVER=$!
  exec 3< "$WEB_SCRATCH/said"
  IFS= read -r -t "$WEB_START_S" line <&3 || true
  case $line in
    'listening 127.0.0.1 '*) port=${line#listening 127.0.0.1 } ;;
    'failed '*) die "the page's server could not start: ${line#failed }. Nothing was served." ;;
    *)
      kill -0 "$WEB_SERVER" 2>/dev/null ||
        die "the page's server ended before it listened, so nothing was served. What it said is above."
      die "the page's server did not say it was listening within ${WEB_START_S}s, so nothing was served."
      ;;
  esac
  case $port in
    '' | *[!0123456789]*) die "the page's server said it listens on '$port', which is not a port, so nothing was served." ;;
  esac

  # In the foreground, Tailscale keeps what it serves for as long as this
  # runs. Started with &, it has no terminal input, and Ctrl-C reaches this
  # shell's trap, which ends it.
  "$WEB_TS" serve --https=443 "http://127.0.0.1:$port" &
  WEB_SERVE=$!
  WEB_URL=$url
  WEB_PORT_ON=$port
  web_record_mine
  say "Serving the questions that wait on you at $url, for the devices on your tailnet, from 127.0.0.1:$port. Ctrl-C stops it."

  # Until one of the two ends. The wait on a sleep started with & lets a
  # signal's trap run at once, which a sleep in the foreground would hold
  # back until it ended.
  while kill -0 "$WEB_SERVE" 2>/dev/null && kill -0 "$WEB_SERVER" 2>/dev/null; do
    sleep 1 &
    wait "$!" 2>/dev/null || true
  done
  kill -0 "$WEB_SERVE" 2>/dev/null || die "tailscale serve ended. What it said is above."
  die "the page's server ended. What it said is above."
}
