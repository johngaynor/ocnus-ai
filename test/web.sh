# Tests for `ocnus web` (cli/lib/web.sh): what it needs before it serves
# anything, the server it starts on 127.0.0.1 and the tailscale serve in
# front of it, and that Ctrl-C ends both; the server's routes
# (web/server.mjs); and what the page shows (web/page/). What the page shows
# is worked out in view.js, which imports nothing, so node runs it here. No
# case reaches Tailscale: a stand-in tailscale answers status from a file,
# and its serve logs its arguments and runs until it is killed. The whole
# suite runs with no tailscale on its PATH, so the other areas show that
# every other command works without it. Sourced by test/run.sh.

WEB=$ROOT/web

# node, which runs the server and view.js: the binary of the one on the PATH
# the run starts with, as test/handoff-cards.sh finds it, since setup narrows
# the PATH to /usr/bin and /bin. Empty when there is no node.
NODE=$(node -p 'process.execPath' 2>/dev/null) || NODE=

# The ocnus web a case started, and the port of the server a case started on
# its own.
WEB_PID=''
SERVER_PORT=''

# web_repo: the case's repo with web/ and the repo's package.json, as a clone
# has them, so that node reads the server as it does there, the real node on
# the case's PATH, and OCNUS_TAILSCALE_APP at a place in the case's folder
# with nothing there, so that no case finds the Tailscale app of the machine
# the tests run on. Fails the case, saying why, when there is no node.
web_repo() {
  [ -n "$NODE" ] ||
    { fail "there is no node on the PATH the tests started with, and it takes one to run ocnus web's server"; return 1; }
  cp -R "$WEB" "$REPO/web"
  cp "$ROOT/package.json" "$REPO/package.json"
  ln -s "$NODE" "$TMP/bin/node"
  export OCNUS_TAILSCALE_APP=$TMP/no-app/Tailscale
}

# stub_tailscale <state> [<name>] [<path>]: a stand-in for tailscale, at
# $TMP/bin/tailscale or the path given. Its status --json gives the state as
# BackendState and the name as Self's DNSName, which Tailscale ends with a
# dot; with the state -, it fails as tailscale does when its daemon is not
# running. Its serve writes its process to $TMP/serve.pid and runs until it
# is killed. Each call's arguments are logged, a line each, in
# $TMP/tailscale-calls.log.
stub_tailscale() {
  local at=${3:-$TMP/bin/tailscale}
  if [ "$1" = - ]; then
    rm -f "$TMP/tailscale-status.json"
  else
    jq -n --arg s "$1" --arg n "${2:-}" \
      '{BackendState: $s, Self: (if $n == "" then {} else {DNSName: $n} end)}' > "$TMP/tailscale-status.json"
  fi
  mkdir -p "$(dirname "$at")"
  { printf '#!/usr/bin/env bash\nT=%q\n' "$TMP"; cat <<'EOF'; } > "$at"
printf '%s\n' "$*" >> "$T/tailscale-calls.log"
case ${1:-} in
  status)
    if [ -f "$T/tailscale-status.json" ]; then cat "$T/tailscale-status.json"; exit 0; fi
    echo 'failed to connect to local Tailscale service; is Tailscale running?' >&2
    exit 1 ;;
  serve)
    echo "$$" > "$T/serve.pid"
    exec sleep 600 ;;
esac
exit 1
EOF
  chmod +x "$at"
}
tailscale_calls() { cat "$TMP/tailscale-calls.log" 2>/dev/null; }

# stub_node: a stand-in for node in $TMP/bin, in the real one's place, which
# logs its arguments in $TMP/node-calls.log, says it listens on the port it
# was given, as the server does, and runs until it is killed, so that a case
# sees what ocnus web gives the server with nothing listening.
stub_node() {
  rm -f "$TMP/bin/node"
  { printf '#!/usr/bin/env bash\nT=%q\n' "$TMP"; cat <<'EOF'; } > "$TMP/bin/node"
printf '%s\n' "$*" >> "$T/node-calls.log"
port=''
while [ "$#" -gt 0 ]; do [ "$1" != --port ] || port=$2; shift; done
echo "listening 127.0.0.1 $port"
exec sleep 600
EOF
  chmod +x "$TMP/bin/node"
}
node_calls() { cat "$TMP/node-calls.log" 2>/dev/null; }

# start_web <arg>...: start the case's ocnus web in the background, as from a
# terminal: in a process group of its own, with Ctrl-C not ignored, which
# bash cannot undo for what it starts, so perl does, as start_suite in
# test/runner.sh does. Its output, errors included, goes to $TMP/web.out, and
# $WEB_PID is its process.
start_web() {
  local as_from_a_terminal='setpgrp(0, 0); $SIG{INT} = "DEFAULT"; exec @ARGV or die "$!\n"'
  perl -e "$as_from_a_terminal" "$E" web "$@" > "$TMP/web.out" 2>&1 &
  WEB_PID=$!
}

# stop_web: Ctrl-C to the ocnus web start_web started, as the terminal sends
# it, to its whole group. Fails the case when it is still going 10 seconds
# later. Its exit code is then in $code.
stop_web() {
  kill -INT -- "-$WEB_PID" 2>/dev/null
  web_waits 100 web_gone "$WEB_PID" || fail "ocnus web was still going 10s after Ctrl-C: $(cat "$TMP/web.out")"
  wait "$WEB_PID" 2>/dev/null
  code=$?
}

# web_cleanup: kill whatever a case started and left going, so that no case
# leaves a process behind: ocnus web's whole group, the stand-in serve and a
# server started on its own.
web_cleanup() {
  local pid
  [ -z "$WEB_PID" ] || kill -9 -- "-$WEB_PID" 2>/dev/null
  for pid in $(cat "$TMP/serve.pid" "$TMP/server.pid" 2>/dev/null); do kill -9 "$pid" 2>/dev/null; done
  return 0
}

# web_waits <tenths> <command>...: run the command every tenth of a second
# until it succeeds, for at most <tenths> tenths. Fails if it never does.
web_waits() {
  local n=$1
  shift
  until "$@"; do
    n=$((n - 1))
    [ "$n" -gt 0 ] || return 1
    sleep 0.1
  done
}

# web_said <text>: what ocnus web printed has the text.
web_said() { grep -qF -- "$1" "$TMP/web.out" 2>/dev/null; }

# web_gone <process>: it has ended.
web_gone() { ! kill -0 "$1" 2>/dev/null; }

# web_ask <method> <port> <path> [<header>...]: send the request to
# 127.0.0.1:<port> as node's http sends it, the path as it is, with each
# header given as `Name: value`, a Host among them taking the place of the
# one node would send. Prints the status on a line, then the answer's
# headers as JSON on a line, then its body; or refused, when nothing listens
# there.
web_ask() {
  "$NODE" -e '
    const http = require("node:http");
    const [method, port, path, ...given] = process.argv.slice(1);
    const headers = {};
    for (const h of given) headers[h.slice(0, h.indexOf(":")).trim()] = h.slice(h.indexOf(":") + 1).trim();
    const req = http.request({ host: "127.0.0.1", port: Number(port), path, method, headers }, (res) => {
      let body = "";
      res.setEncoding("utf8");
      res.on("data", (d) => (body += d));
      res.on("end", () => process.stdout.write(`${res.statusCode}\n${JSON.stringify(res.headers)}\n${body}`));
    });
    req.on("error", (e) => console.log(e.code === "ECONNREFUSED" ? "refused" : `error ${e.code}`));
    req.end();' "$@"
}
# The status, the headers and the body of what web_ask printed.
answer_status() { sed -n 1p <<< "$1"; }
answer_headers() { sed -n 2p <<< "$1"; }
answer_body() { sed -n '3,$p' <<< "$1"; }

# web_elsewhere <port>: each address of this machine but its loopback ones,
# as node's os.networkInterfaces() gives them, with what a connection to the
# port there met, a line each: connected, refused, or what else went wrong.
web_elsewhere() {
  "$NODE" -e '
    const net = require("node:net");
    const os = require("node:os");
    const port = Number(process.argv[1]);
    const tries = [];
    for (const [name, list] of Object.entries(os.networkInterfaces())) {
      for (const a of list ?? []) {
        if (a.internal) continue;
        const host = a.family === "IPv6" && a.address.startsWith("fe80") ? `${a.address}%${name}` : a.address;
        tries.push(new Promise((done) => {
          const s = net.connect({ host, port, timeout: 2000 });
          s.on("connect", () => { s.destroy(); done(`${host} connected`); });
          s.on("timeout", () => { s.destroy(); done(`${host} timeout`); });
          s.on("error", (e) => done(`${host} ${e.code === "ECONNREFUSED" ? "refused" : e.code}`));
        }));
      }
    }
    Promise.all(tries).then((lines) => lines.forEach((l) => console.log(l)));' "$1"
}

# stub_ocnus_for_web: a stand-in for cli/ocnus, at $TMP/bin/ocnus-for-web,
# for a server started on its own: it logs its arguments, a line each call, in
# $TMP/ocnus-calls.log, and prints $TMP/ocnus-says, or, while $TMP/ocnus-fails
# exists, prints that file on stderr and exits 1.
stub_ocnus_for_web() {
  { printf '#!/usr/bin/env bash\nT=%q\n' "$TMP"; cat <<'EOF'; } > "$TMP/bin/ocnus-for-web"
printf '%s\n' "$*" >> "$T/ocnus-calls.log"
if [ -f "$T/ocnus-fails" ]; then cat "$T/ocnus-fails" >&2; exit 1; fi
cat "$T/ocnus-says"
EOF
  chmod +x "$TMP/bin/ocnus-for-web"
}
ocnus_calls() { cat "$TMP/ocnus-calls.log" 2>/dev/null; }

# start_server: web/server.mjs, started on its own on any free port, running the
# stand-in ocnus, for the tailnet name mac.example.ts.net. Its process is in
# $TMP/server.pid and its port in $SERVER_PORT. Fails the case, saying why,
# when it does not say it listens within 10 seconds. Not in a subshell: the
# server ends once the process that started it has, as it does once ocnus
# web has.
start_server() {
  "$NODE" "$REPO/web/server.mjs" --port 0 --ocnus "$TMP/bin/ocnus-for-web" --host mac.example.ts.net \
    > "$TMP/server.out" 2> "$TMP/server.err" &
  echo "$!" > "$TMP/server.pid"
  web_waits 100 grep -q '^listening ' "$TMP/server.out" ||
    { fail "the server did not say it listens: $(cat "$TMP/server.out" "$TMP/server.err")"; return 1; }
  SERVER_PORT=$(sed -n 's/^listening 127\.0\.0\.1 \([0-9][0-9]*\)$/\1/p' "$TMP/server.out")
  [ -n "$SERVER_PORT" ] || { fail "the server did not say where it listens: $(cat "$TMP/server.out")"; return 1; }
}

# view_js <checks>: what node prints for the checks, which are JavaScript run
# after view.js as one module, so they call what it exports by name, as
# order_js in test/handoff-cards.sh runs them after order.js. Fails, saying
# why, when there is no node or no view.js.
view_js() {
  [ -n "$NODE" ] ||
    { echo "there is no node on the PATH the tests started with, and it takes one to run view.js"; return 1; }
  [ -f "$WEB/page/view.js" ] || { echo "there is no web/page/view.js"; return 1; }
  { cat "$WEB/page/view.js"; printf '\n%s\n' "$1"; } | "$NODE" --input-type=module 2>&1
}

# What `task asks --all --json` gives for three spaces: shop with a merge
# and an approval, site with a permission prompt whose text has HTML in it
# and a merge, and notes, whose questions could not be listed; and what
# `task ls --all --json` gives for their titles.
VIEW_SAMPLE='
const asks = { spaces: [
  { space: "shop", questions: [
    { id: "41", space: "shop", card: "ABC-1", kind: "merge", step: "pr", seconds: 7300,
      text: "Merge https://github.com/acme/api/pull/7.", summary: null, options: ["merge", "a change you want made", "stop here"] },
    { id: "43", space: "shop", card: "ABC-3", kind: "approval", step: "breakdown", seconds: 200,
      text: "Approve ABC-3 as specified?", summary: "Sliced in two.", options: ["approve", "change plan"] } ] },
  { space: "site", questions: [
    { id: "pa1b2c3d4", space: "site", card: "WEB-7", kind: "permission", step: "build", seconds: 90000,
      text: "Allow Bash to run: <script>alert(1)</script> & more", summary: null, options: ["allow", "refuse"] },
    { id: "50", space: "site", card: "WEB-9", kind: "merge", step: "pr", seconds: 9000,
      text: "Merge it.", summary: null, options: ["merge"] } ] },
  { space: "notes", error: "space '"'"'notes'"'"' has no Linear team, so there are no cards to list." } ] };
const cards = { spaces: [
  { space: "shop", statuses: [{ name: "In Progress", cards: [
    { space: "shop", id: "ABC-1", title: "Export orders" }, { space: "shop", id: "ABC-3", title: "Notes <b>bold</b>" }] }] },
  { space: "site", statuses: [{ name: "Todo", cards: [{ space: "site", id: "WEB-7", title: "Dark mode" }] }] } ] };
'

# --- what ocnus web serves, and where ------------------------------------------

# ocnus web prints the address Tailscale gives this machine, without the
# dot that ends the name, and has tailscale serve put the server's port on
# 127.0.0.1 on the tailnet, at 443. The server answers there, with the page,
# and nowhere else: a connection to any other address of the machine is
# refused, so no other machine on the local network reaches it. An /api/
# request without the page's header is refused. Node starts the server, from
# a clone's layout, with no warning. Ctrl-C ends ocnus web, the serve and the
# server, so that the address serves the page no more, and says so.
case_web_serves_the_page_at_the_tailnet_address_until_stopped() {
  local port out line
  web_repo || return
  stub_tailscale Running mac.example.ts.net.
  start_web --port 0
  web_waits 100 web_said 'https://mac.example.ts.net/' ||
    { fail "did not print the tailnet address: $(cat "$TMP/web.out")"; web_cleanup; return; }
  web_said 'https://mac.example.ts.net./' && fail "printed the name with its last dot: $(cat "$TMP/web.out")"
  port=$(sed -n 's|^serve --https=443 http://127\.0\.0\.1:\([0-9][0-9]*\)$|\1|p' "$TMP/tailscale-calls.log")
  [ -n "$port" ] && [ "$port" != 0 ] ||
    { fail "tailscale serve was not given the server's port on 127.0.0.1: $(tailscale_calls)"; web_cleanup; return; }
  [ "$(grep -c '^serve' "$TMP/tailscale-calls.log")" = 1 ] || fail "ran serve other than once: $(tailscale_calls)"
  grep -qx 'status --json' "$TMP/tailscale-calls.log" || fail "did not ask tailscale for its status: $(tailscale_calls)"
  web_said "127.0.0.1:$port" || fail "did not say where on this machine it serves: $(cat "$TMP/web.out")"
  ! web_said Warning || fail "node warned as it started the server: $(cat "$TMP/web.out")"

  out=$(web_ask GET "$port" /)
  [ "$(answer_status "$out")" = 200 ] || fail "the page did not answer on 127.0.0.1:$port: $out"
  case $out in *'name="viewport"'*) ;; *) fail "/ did not give the page: $out" ;; esac
  out=$(web_ask GET "$port" / "Host: mac.example.ts.net")
  [ "$(answer_status "$out")" = 200 ] || fail "the page did not answer to the tailnet name: $out"
  out=$(web_ask GET "$port" /api/asks)
  [ "$(answer_status "$out")" = 403 ] || fail "an /api/ request without the header was not refused: $out"

  out=$(web_elsewhere "$port")
  while IFS= read -r line; do
    case $line in *' connected') fail "the server answered on an address that is not loopback: $line" ;; esac
  done <<< "$out"

  stop_web
  [ "$code" = 130 ] || fail "exited $code after Ctrl-C, not 130: $(cat "$TMP/web.out")"
  web_gone "$(cat "$TMP/serve.pid")" || fail "tailscale serve was still going after Ctrl-C"
  [ "$(web_ask GET "$port" /)" = refused ] || fail "the server still answered after Ctrl-C"
  web_said 'Stopped: https://mac.example.ts.net/ no longer serves the page.' ||
    fail "did not say the address serves the page no more: $(cat "$TMP/web.out")"
  web_cleanup
}

# With no --port, the server listens on 4317, which tailscale serve is given,
# and --port gives another. A port that is not a number from 0 to 65535, or
# anything else on the line, is refused, and nothing is started. Each server
# is given the path of the cli/ocnus that started it, to run for the page,
# and the tailnet name, which its requests have to name.
case_web_runs_the_server_on_the_port_it_is_given() {
  local port args
  web_repo || return
  stub_node
  stub_tailscale Running mac.example.ts.net.
  for port in 4317 4318; do
    : > "$TMP/node-calls.log"
    : > "$TMP/tailscale-calls.log"
    rm -f "$TMP/serve.pid"
    if [ "$port" = 4317 ]; then start_web; else start_web --port "$port"; fi
    web_waits 100 web_said 'https://mac.example.ts.net/' ||
      { fail "did not print the address for $port: $(cat "$TMP/web.out")"; web_cleanup; return; }
    [ "$(node_calls)" = "$REPO/web/server.mjs --port $port --ocnus $REPO/cli/ocnus --host mac.example.ts.net" ] ||
      fail "did not start the server with port $port, its ocnus and the tailnet name: $(node_calls)"
    grep -qx "serve --https=443 http://127.0.0.1:$port" "$TMP/tailscale-calls.log" ||
      fail "tailscale serve was not given port $port: $(tailscale_calls)"
    stop_web
    web_cleanup
  done
  rm -f "$TMP/node-calls.log" "$TMP/tailscale-calls.log"
  for args in '--port abc' '--port 65536' '--port 123456' '--port -1' '--port' '--nonsense' 'now'; do
    # shellcheck disable=SC2086
    "$E" web $args > "$TMP/out" 2> "$TMP/err" && fail "web $args exited zero"
    case $(cat "$TMP/err") in *'usage: ocnus web [--port <port>]'*) ;; *) fail "web $args did not give the usage: $(cat "$TMP/err")" ;; esac
  done
  [ -z "$(node_calls)$(tailscale_calls)" ] || fail "a refused line started something: $(node_calls) $(tailscale_calls)"
}

# --- what the server answers ---------------------------------------------------

# /api/asks runs `ocnus task asks --all --json` and /api/cards `ocnus task ls
# --all --json`, on the ocnus it was given, and each gives what ocnus printed
# as it is. A request without the header X-Ocnus-Web: 1, one that names
# another server in its Host, and one that is not a GET, are refused and run
# nothing, and no answer has a CORS header. When ocnus fails, or prints what
# is not JSON, the answer is 502 with what it said, as JSON. Only the files
# of web/page/ are served. The server, beside the repo's package.json as on
# a clone, prints nothing on stderr, such as node's warning on how it read it.
case_web_server_runs_ocnus_for_the_page_alone() {
  local out want='{"spaces":[{"space":"shop","questions":[]}]}' path h
  web_repo || return
  stub_ocnus_for_web
  printf '%s\n' "$want" > "$TMP/ocnus-says"
  start_server || { web_cleanup; return; }

  out=$(web_ask GET "$SERVER_PORT" /api/asks 'X-Ocnus-Web: 1')
  [ "$(answer_status "$out")" = 200 ] || fail "/api/asks did not answer 200: $out"
  [ "$(answer_body "$out")" = "$want" ] || fail "/api/asks did not give what ocnus printed: $out"
  [ "$(ocnus_calls)" = 'task asks --all --json' ] || fail "/api/asks did not run task asks --all --json: $(ocnus_calls)"
  case $(answer_headers "$out") in *'"application/json'*) ;; *) fail "/api/asks is not JSON: $out" ;; esac
  out=$(web_ask GET "$SERVER_PORT" /api/cards 'X-Ocnus-Web: 1' "Host: mac.example.ts.net")
  [ "$(answer_status "$out")" = 200 ] && [ "$(answer_body "$out")" = "$want" ] || fail "/api/cards did not give what ocnus printed: $out"
  [ "$(ocnus_calls | sed -n 2p)" = 'task ls --all --json' ] || fail "/api/cards did not run task ls --all --json: $(ocnus_calls)"

  : > "$TMP/ocnus-calls.log"
  for h in '' 'X-Ocnus-Web: 0' 'X-Ocnus-Web: yes'; do
    if [ -z "$h" ]; then out=$(web_ask GET "$SERVER_PORT" /api/asks); else out=$(web_ask GET "$SERVER_PORT" /api/asks "$h"); fi
    [ "$(answer_status "$out")" = 403 ] || fail "a request with '${h:-no header}' was not refused: $out"
    case $(answer_body "$out") in *X-Ocnus-Web*) ;; *) fail "the refusal does not name the header: $out" ;; esac
  done
  out=$(web_ask GET "$SERVER_PORT" /api/asks 'X-Ocnus-Web: 1' 'Host: evil.example')
  [ "$(answer_status "$out")" = 403 ] || fail "a request for another name was not refused: $out"
  out=$(web_ask GET "$SERVER_PORT" /api/asks 'X-Ocnus-Web: 1' 'Host: mac.example.ts.net.evil.example')
  [ "$(answer_status "$out")" = 403 ] || fail "a request for a name that starts as the tailnet's was not refused: $out"
  for h in POST PUT DELETE OPTIONS; do
    out=$(web_ask "$h" "$SERVER_PORT" /api/asks 'X-Ocnus-Web: 1' 'Origin: https://evil.example')
    [ "$(answer_status "$out")" = 405 ] || fail "$h /api/asks was not refused with 405: $out"
    case $(answer_headers "$out") in *access-control*) fail "$h /api/asks has a CORS header: $out" ;; esac
  done
  out=$(web_ask GET "$SERVER_PORT" /api/nothing 'X-Ocnus-Web: 1')
  [ "$(answer_status "$out")" = 404 ] || fail "an /api/ path with no route did not get 404: $out"
  [ -z "$(ocnus_calls)" ] || fail "a refused request ran ocnus: $(ocnus_calls)"
  out=$(web_ask GET "$SERVER_PORT" /api/asks 'X-Ocnus-Web: 1' 'Origin: https://evil.example')
  case $(answer_headers "$out") in *access-control*) fail "an answer has a CORS header: $out" ;; esac

  printf 'ocnus: no space could be read\n' > "$TMP/ocnus-fails"
  out=$(web_ask GET "$SERVER_PORT" /api/asks 'X-Ocnus-Web: 1')
  [ "$(answer_status "$out")" = 502 ] || fail "a failed ocnus did not give 502: $out"
  [ "$(answer_body "$out" | jq -r .error)" = 'no space could be read' ] || fail "the 502 does not say what ocnus said: $out"
  rm -f "$TMP/ocnus-fails"
  printf 'not JSON\n' > "$TMP/ocnus-says"
  out=$(web_ask GET "$SERVER_PORT" /api/asks 'X-Ocnus-Web: 1')
  [ "$(answer_status "$out")" = 502 ] || fail "an answer that is not JSON did not give 502: $out"
  [ "$(answer_body "$out" | jq -r .error)" = 'ocnus did not answer with JSON.' ] || fail "the 502 does not say why: $out"

  for path in /index.html /view.js /app.js /style.css; do
    out=$(web_ask GET "$SERVER_PORT" "$path")
    [ "$(answer_status "$out")" = 200 ] || { fail "$path did not answer 200: $out"; continue; }
    [ "$(answer_body "$out")" = "$(cat "$WEB/page${path}")" ] || fail "$path is not web/page$path"
  done
  case $(answer_headers "$(web_ask GET "$SERVER_PORT" /view.js)") in
    *'"text/javascript'*) ;; *) fail "view.js is not served as JavaScript" ;;
  esac
  for path in /server.mjs /server.js /../server.mjs /%2e%2e/server.mjs /page/view.js /web/server.mjs /..%2fserver.js /Index.html /.hidden.js; do
    out=$(web_ask GET "$SERVER_PORT" "$path")
    [ "$(answer_status "$out")" = 404 ] || fail "$path did not get 404: $out"
  done
  [ ! -s "$TMP/server.err" ] || fail "the server printed on stderr: $(cat "$TMP/server.err")"
  web_cleanup
}

# --- what it needs ---------------------------------------------------------------

# With no tailscale on the PATH, and none where the macOS app keeps it, ocnus
# web says Tailscale is not installed, exits non-zero, and starts nothing. The
# app's, where OCNUS_TAILSCALE_APP says it is, is found with none on the PATH.
case_web_says_tailscale_is_not_installed() {
  local code=0
  web_repo || return
  stub_node
  ! command -v tailscale >/dev/null 2>&1 || hide_cmd tailscale
  "$E" web > "$TMP/out" 2> "$TMP/err" || code=$?
  [ "$code" != 0 ] || fail "exited zero with no Tailscale"
  case $(cat "$TMP/err") in
    *'Tailscale is not installed'*"$TMP/no-app/Tailscale"*'served nothing'*) ;;
    *) fail "did not say Tailscale is not installed, and where it looked: $(cat "$TMP/err")" ;;
  esac
  [ -z "$(node_calls)" ] || fail "started the server with no Tailscale: $(node_calls)"
  stub_tailscale Running mac.example.ts.net. "$TMP/app/Tailscale"
  export OCNUS_TAILSCALE_APP=$TMP/app/Tailscale
  start_web
  web_waits 100 web_said 'https://mac.example.ts.net/' ||
    { fail "did not use the app's tailscale: $(cat "$TMP/web.out")"; web_cleanup; return; }
  grep -qx 'serve --https=443 http://127.0.0.1:4317' "$TMP/tailscale-calls.log" ||
    fail "the app's tailscale did not serve: $(tailscale_calls)"
  stop_web
  web_cleanup
}

# With Tailscale's daemon not running, or Tailscale stopped, ocnus web says
# Tailscale is not running; signed out, that it is not signed in; and with no
# name for this machine on the tailnet, that it has none. Each exits
# non-zero, and starts no server and no serve.
case_web_says_why_tailscale_cannot_serve() {
  local state want code
  web_repo || return
  stub_node
  for state in '-|Tailscale is not running' 'Stopped|Tailscale is not running' \
    'NeedsLogin|Tailscale is not signed in' 'NoState|Tailscale is not running yet' \
    'Running|no name on the tailnet'; do
    want=${state#*|}
    state=${state%%|*}
    stub_tailscale "$state"
    : > "$TMP/tailscale-calls.log"
    code=0
    "$E" web > "$TMP/out" 2> "$TMP/err" || code=$?
    [ "$code" != 0 ] || fail "exited zero with Tailscale $state"
    case $(cat "$TMP/err") in
      *"$want"*'served nothing'*) ;;
      *) fail "with Tailscale $state, did not say '$want': $(cat "$TMP/err")" ;;
    esac
    [ "$(tailscale_calls)" = 'status --json' ] || fail "with Tailscale $state, asked tailscale more than its status: $(tailscale_calls)"
  done
  [ -z "$(node_calls)" ] || fail "started the server: $(node_calls)"
}

# With no node, ocnus web says so, exits non-zero, and runs no serve.
case_web_needs_node() {
  local code=0
  web_repo || return
  rm -f "$TMP/bin/node"
  ! command -v node >/dev/null 2>&1 || hide_cmd node
  stub_tailscale Running mac.example.ts.net.
  "$E" web > "$TMP/out" 2> "$TMP/err" || code=$?
  [ "$code" != 0 ] || fail "exited zero with no node"
  case $(cat "$TMP/err") in *'node is not installed'*) ;; *) fail "did not say node is not installed: $(cat "$TMP/err")" ;; esac
  ! grep -q '^serve' "$TMP/tailscale-calls.log" || fail "ran tailscale serve with no node: $(tailscale_calls)"
}

# --- what the page shows -------------------------------------------------------

# Each question shows its space, its card's ID and title, its kind in the
# Needs you mod's word, its step, how long it has waited, its text, its
# summary when it has one, and its options, each as text, HTML in any of
# them shown as text. A question of every space is in the one list, under a
# heading that counts them all, and a space whose questions could not be
# listed shows what ocnus said for it.
case_web_page_shows_each_question_with_its_fields() {
  local out
  out=$(view_js "$VIEW_SAMPLE"'
    const html = list(asks, titlesOf(cards));
    console.log(heading(asks));
    console.log(entry(questionsOf(asks).find((q) => q.card === "ABC-3"), titlesOf(cards).get("shop/ABC-3")));
    console.log(entry(questionsOf(asks).find((q) => q.card === "WEB-7"), null));
    console.log(["shop", "site"].every((s) => html.includes(`<span class="space">${s}</span>`)));
    console.log(html.includes("<script>"), html.includes("<b>"));
    console.log(html.split("\n")[0]);
    console.log(titlesOf(cards).get("shop/ABC-1"), titlesOf(cards).get("site/WEB-7"), titlesOf(cards).get("shop/WEB-7"));') ||
    { fail "$out"; return; }
  [ "$(sed -n 1p <<< "$out")" = '4 questions wait on you' ] || fail "the heading does not count every space's questions: $out"
  [ "$(sed -n 2p <<< "$out")" = '<article class="ask approval"><p class="where"><span class="space">shop</span> <span class="card">ABC-3</span> <span class="title">Notes &#60;b&#62;bold&#60;/b&#62;</span></p><p class="meta"><span class="kind">Approve?</span> <span class="step">breakdown</span> <span class="waited">waited 3m</span></p><p class="text">Approve ABC-3 as specified?</p><p class="summary">Sliced in two.</p><ul class="options"><li>approve</li><li>change plan</li></ul></article>' ] ||
    fail "an approval does not show each of its fields: $(sed -n 2p <<< "$out")"
  [ "$(sed -n 3p <<< "$out")" = '<article class="ask permission"><p class="where"><span class="space">site</span> <span class="card">WEB-7</span></p><p class="meta"><span class="kind">Permission</span> <span class="step">build</span> <span class="waited">waited 1d</span></p><p class="text">Allow Bash to run: &#60;script&#62;alert(1)&#60;/script&#62; &#38; more</p><ul class="options"><li>allow</li><li>refuse</li></ul></article>' ] ||
    fail "a permission prompt with no title or summary does not show as it should: $(sed -n 3p <<< "$out")"
  [ "$(sed -n 4p <<< "$out")" = true ] || fail "the list does not have a question of each space: $out"
  [ "$(sed -n 5p <<< "$out")" = 'false false' ] || fail "the list has HTML from a question or a title: $out"
  [ "$(sed -n 6p <<< "$out")" = '<p class="error"><span class="space">notes</span> space &#39;notes&#39; has no Linear team, so there are no cards to list.</p>' ] ||
    fail "a space that could not be listed does not show what ocnus said: $(sed -n 6p <<< "$out")"
  [ "$(sed -n 7p <<< "$out")" = 'Export orders Dark mode undefined' ] || fail "the titles are not each space's own: $(sed -n 7p <<< "$out")"
  out=$(view_js 'console.log(heading({ spaces: [] }), "|", list({ spaces: [{ space: "a", questions: [] }] }, new Map()));
    console.log(heading({ spaces: [{ space: "a", questions: [{ card: "A-1", kind: "choice", seconds: 5, text: "x" }] }] }));') ||
    { fail "$out"; return; }
  [ "$out" = 'Nothing needs you | <p class="nothing">Nothing needs you.</p>
1 question waits on you' ] || fail "nothing waiting, or one question, does not show as it should: $out"
}

# Most urgent first, as the Needs you mod has them: every question but the
# merges, then the merges, each group oldest first across every space, and
# two that waited as long in the order ocnus gives them.
case_web_page_orders_merges_last_oldest_first() {
  local out
  out=$(view_js "$VIEW_SAMPLE"'
    console.log(ordered(questionsOf(asks)).map((q) => q.card).join(" "));
    const tie = [{ card: "A", kind: "choice", seconds: 10 }, { card: "B", kind: "merge", seconds: 10 },
      { card: "C", kind: "choice", seconds: 10 }, { card: "D", kind: "merge", seconds: 10 }];
    console.log(ordered(tie).map((q) => q.card).join(" "));
    const html = list(asks, new Map());
    console.log(["WEB-7", "ABC-3", "WEB-9", "ABC-1"].map((c) => html.indexOf(`>${c}<`)).every((at, i, all) => at > 0 && (i === 0 || at > all[i - 1])));') ||
    { fail "$out"; return; }
  [ "$out" = 'WEB-7 ABC-3 WEB-9 ABC-1
A C B D
true' ] || fail "the questions are not in the order of need: $out"
}

# How long a question has waited: under a minute, then whole minutes, hours
# and days, as the Needs you mod says it.
case_web_page_says_how_long_a_question_waited() {
  local out
  out=$(view_js 'console.log([0, 59, 60, 359, 3599, 3600, 7300, 86399, 86400, 259205, -5, "x", null].map(waited).join(" "));') ||
    { fail "$out"; return; }
  [ "$out" = '<1m <1m 1m 5m 59m 1h 2h 23h 1d 3d <1m <1m <1m' ] || fail "the waits do not read as they should: $out"
}

# The page reads the questions again every 5 seconds, so that one asked or
# answered anywhere shows within 10, and the titles every minute, each from
# its route with the page's header.
case_web_page_reads_the_questions_every_5_seconds() {
  local out app
  out=$(view_js 'console.log(ASKS_MS <= 5000, CARDS_MS);') || { fail "$out"; return; }
  [ "$out" = 'true 60000' ] || fail "the questions are not read every 5 seconds or less, and the titles every minute: $out"
  app=$(cat "$WEB/page/app.js")
  for want in 'from "./view.js"' 'setTimeout(readAsks, Math.max(0, ASKS_MS - (Date.now() - start)))' \
    'setTimeout(readTitles, CARDS_MS)' 'read("/api/asks")' 'read("/api/cards")' '"X-Ocnus-Web": "1"' visibilitychange; do
    case $app in *"$want"*) ;; *) fail "app.js does not have: $want" ;; esac
  done
}

# The page fits a phone 390 pixels wide: its viewport is the device's width
# at a scale of 1, so it is drawn at that width rather than shrunk, nothing
# in it is given a width or a least width above nothing, and long words wrap.
case_web_page_fits_a_phone() {
  local html css
  html=$(cat "$WEB/page/index.html")
  case $html in
    *'<meta name="viewport" content="width=device-width, initial-scale=1">'*) ;;
    *) fail "index.html has no viewport at the device's width: $html" ;;
  esac
  for want in '<link rel="stylesheet" href="style.css">' '<script type="module" src="app.js"></script>' 'id="list"'; do
    case $html in *"$want"*) ;; *) fail "index.html does not have: $want" ;; esac
  done
  css=$(grep -nE '(^|[^-])(min-)?width: *[1-9]' "$WEB/page/style.css")
  [ -z "$css" ] || fail "style.css gives something a width: $css"
  grep -q 'overflow-wrap: anywhere' "$WEB/page/style.css" || fail "style.css does not wrap long words"
}

# The npm package has web/, which ocnus web serves from on an install from
# npm as on a clone.
case_web_ships_in_the_npm_package() {
  jq -e '.files | index("web/") != null' "$ROOT/package.json" >/dev/null 2>&1 ||
    fail "the files in package.json do not cover web/: $(jq -c .files "$ROOT/package.json")"
}
