# `ocnus web`: the page that lists the questions that wait on the human in
# every space, served to the devices on their tailnet, such as a phone, while
# the command runs. Sourced by cli/ocnus.
#
# It serves nothing until it has found what it needs: the name `ocnus
# install` gave this machine (machine.sh), which the page shows at its top
# and in its title, so that pages from two machines are not taken for each
# other; Tailscale, running and signed in, with a name for this machine on
# the tailnet; and node. Then it starts web/server.mjs, bound to 127.0.0.1
# alone, so that no other machine on the local network can reach it, and
# `tailscale serve` in the foreground as its child, which puts the server at
# https://<this machine's name on the tailnet>/ for the tailnet's devices
# alone, so that two machines on one tailnet each serve at their own name. A
# foreground serve's config is Tailscale's for as long as the serve runs, so
# once it ends the address serves nothing. Ctrl-C, or the end of either
# process, ends both. The page itself, and what the server runs, are in web/
# (see web/server.mjs).
#
# A worktree's copy refuses it, as it does any command that changes the
# machine (guard.sh): it starts a server and changes what the tailnet serves.

WEB_USAGE='usage: ocnus web [--port <port>]'
# The port the server listens on, on 127.0.0.1, when --port gives none.
WEB_PORT=4317
# Where the macOS app keeps Tailscale's command, which it does not put on the
# PATH. OCNUS_TAILSCALE_APP names another place, as the tests do.
WEB_TAILSCALE_APP=/Applications/Tailscale.app/Contents/MacOS/Tailscale
# How long the server has to say it listens, in whole seconds, as bash 3.2's
# read -t takes them.
WEB_START_S=10

# What cmd_web has started, for web_stop: the server's process, the serve's,
# the scratch folder that holds the pipe the server answers on, and the
# address once it has been given.
WEB_SERVER=''
WEB_SERVE=''
WEB_SCRATCH=''
WEB_URL=''

# web_tailscale: the path of Tailscale's command, `tailscale` on the PATH or
# else the macOS app's, or fail when there is neither.
web_tailscale() {
  local app=${OCNUS_TAILSCALE_APP:-$WEB_TAILSCALE_APP}
  if command -v tailscale >/dev/null 2>&1; then command -v tailscale; return 0; fi
  [ -f "$app" ] && [ -x "$app" ] || return 1
  printf '%s\n' "$app"
}

# web_name <tailscale>: this machine's name on the tailnet, without the dot
# that ends it, as the page's address needs it, or stop, saying which of
# Tailscale's states keeps it from serving: not running, not signed in, or
# with no name. What `tailscale status --json` says is read whatever its exit
# code, since it prints the state and exits non-zero when stopped or signed
# out, and nothing it can read when its daemon is not running at all.
web_name() {
  local ts=$1 status='' state='' name=''
  status=$("$ts" status --json 2>/dev/null) || true
  state=$(jq -r 'if type == "object" then .BackendState // "" else "" end' <<< "$status" 2>/dev/null) || state=''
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
  web_end "$WEB_SERVE"
  web_end "$WEB_SERVER"
  [ -z "$WEB_SCRATCH" ] || rm -rf "$WEB_SCRATCH"
  [ -z "$WEB_URL" ] || say "Stopped: $WEB_URL no longer serves the page."
}

# ocnus web [--port <port>]: serve the page on 127.0.0.1:<port>, 4317 when
# none is given, or any free port for 0, and at this machine's address on the
# tailnet, which it prints, until Ctrl-C.
cmd_web() {
  local port=$WEB_PORT machine='' ts='' name='' node='' line='' url=''
  while [ "$#" -gt 0 ]; do
    case $1 in
      --port)
        [ "$#" -ge 2 ] || die "$WEB_USAGE"
        port=$2
        shift 2
        ;;
      *) die "$WEB_USAGE" ;;
    esac
  done
  case $port in
    '' | *[!0123456789]*) die "the port has to be a number from 0 to 65535, not '$port'. $WEB_USAGE" ;;
  esac
  [ "${#port}" -le 5 ] && [ "$port" -le 65535 ] ||
    die "the port has to be a number from 0 to 65535, not '$port'. $WEB_USAGE"
  # Before Tailscale is asked anything: with no name, nothing is served.
  machine=$(machine_name) ||
    die "this machine has no name yet, and the page names the machine that serves it, so ocnus web served nothing. Run ocnus install in a terminal to give it one, then run ocnus web again."
  command -v jq >/dev/null 2>&1 || die "jq is not installed, and ocnus web needs it to read what Tailscale says. Install it, then run ocnus web again."
  ts=$(web_tailscale) ||
    die "Tailscale is not installed: there is no tailscale command on the PATH, and none at ${OCNUS_TAILSCALE_APP:-$WEB_TAILSCALE_APP}, so ocnus web served nothing. Install it from https://tailscale.com/download, sign in, then run ocnus web again."
  name=$(web_name "$ts") || exit 1
  node=$(command -v node) ||
    die "node is not installed, and ocnus web needs it to serve the page, so it served nothing. Install Node, then run ocnus web again."
  [ -f "$REPO/web/server.mjs" ] ||
    die "this copy of ocnus has no web/server.mjs, so ocnus web served nothing. Run: ocnus update"
  url="https://$name/"

  trap web_stop EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM
  WEB_SCRATCH=$(mktemp -d)
  mkfifo "$WEB_SCRATCH/said"
  # The server says on its first line that it listens, and on which port, or
  # why it could not. It writes nothing more there, and the pipe is kept
  # open until the end, so that it never writes to a closed one.
  "$node" "$REPO/web/server.mjs" --port "$port" --ocnus "$REPO/cli/ocnus" --host "$name" --machine "$machine" > "$WEB_SCRATCH/said" &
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
  "$ts" serve --https=443 "http://127.0.0.1:$port" &
  WEB_SERVE=$!
  WEB_URL=$url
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
