# Tests for `ocnus web` (cli/lib/web.sh): what it needs before it serves
# anything, the server it starts on 127.0.0.1 and the tailscale serve in
# front of it, and that Ctrl-C ends both; the server's routes
# (web/server.mjs); and what the page shows (web/page/). What the page shows
# is worked out in view.js, which imports nothing, so node runs it here, and
# app.js, which opens a confirm and sends an answer, runs in node on a
# stand-in page and server. No case reaches Tailscale: a stand-in tailscale answers status from a file,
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

# web_post <port> <path> <body> [<header>...]: send the body as a POST to
# 127.0.0.1:<port>, as web_ask sends a request, with only the headers given.
# Prints what web_ask prints.
web_post() {
  "$NODE" -e '
    const http = require("node:http");
    const [port, path, body, ...given] = process.argv.slice(1);
    const headers = {};
    for (const h of given) headers[h.slice(0, h.indexOf(":")).trim()] = h.slice(h.indexOf(":") + 1).trim();
    const req = http.request({ host: "127.0.0.1", port: Number(port), path, method: "POST", headers }, (res) => {
      let text = "";
      res.setEncoding("utf8");
      res.on("data", (d) => (text += d));
      res.on("end", () => process.stdout.write(`${res.statusCode}\n${JSON.stringify(res.headers)}\n${text}`));
    });
    req.on("error", (e) => console.log(e.code === "ECONNREFUSED" ? "refused" : `error ${e.code}`));
    req.end(body);' "$@"
}

# post_answer <body> [<header>...]: the body as the page posts an answer, to
# /api/answer of the server start_server started, with the page's header and
# as JSON, and any other header given.
post_answer() {
  local body=$1
  shift
  web_post "$SERVER_PORT" /api/answer "$body" 'X-Ocnus-Web: 1' 'Content-Type: application/json' "$@"
}

# stub_ocnus_for_web: a stand-in for cli/ocnus, at $TMP/bin/ocnus-for-web,
# for a server started on its own. It logs its arguments, a line each call,
# in $TMP/ocnus-calls.log, and again in $TMP/ocnus-args.log, each in square
# brackets, so that one argument with spaces in it is told from several, as
# [task][answer][shop][ABC-3][43][my own words]. It prints
# $TMP/ocnus-says.<its first two arguments joined by a dash>, such as
# ocnus-says.space-ls, when there is one, and $TMP/ocnus-says otherwise; or,
# while $TMP/ocnus-fails.<the same> or $TMP/ocnus-fails exists, prints that
# file on stderr and exits 1.
stub_ocnus_for_web() {
  { printf '#!/usr/bin/env bash\nT=%q\n' "$TMP"; cat <<'EOF'; } > "$TMP/bin/ocnus-for-web"
printf '%s\n' "$*" >> "$T/ocnus-calls.log"
{ printf '[%s]' "$@"; printf '\n'; } >> "$T/ocnus-args.log"
k=${1:-}-${2:-}
for f in "$T/ocnus-fails.$k" "$T/ocnus-fails"; do
  if [ -f "$f" ]; then cat "$f" >&2; exit 1; fi
done
if [ -f "$T/ocnus-says.$k" ]; then cat "$T/ocnus-says.$k"; else cat "$T/ocnus-says"; fi
EOF
  chmod +x "$TMP/bin/ocnus-for-web"
}
ocnus_calls() { cat "$TMP/ocnus-calls.log" 2>/dev/null; }
ocnus_args() { cat "$TMP/ocnus-args.log" 2>/dev/null; }

# What `space ls --json` gives for the spaces shop and site, which the
# stand-in ocnus prints for it, and what it prints for `task answer`.
answer_spaces() {
  printf '%s\n' '{"spaces":[{"name":"shop","folder":"/s/shop","repos":["api"]},{"name":"site","folder":"/s/site","repos":[]}],"dashboard":{"folder":"/s/dashboard"}}' \
    > "$TMP/ocnus-says.space-ls"
  printf 'Sent your answer to the agent.\n' > "$TMP/ocnus-says.task-answer"
}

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
      text: "Approve ABC-3 as specified?", summary: "Sliced in two.", options: ["approve", "change plan"], words: true } ] },
  { space: "site", questions: [
    { id: "pa1b2c3d4", space: "site", card: "WEB-7", kind: "permission", step: "build", seconds: 90000,
      text: "Allow Bash to run: <script>alert(1)</script> & more", summary: null, options: ["allow", "refuse"], words: false },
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

# POST /api/answer runs `ocnus task answer <space> <card> <question>
# <answer>` on the ocnus it was given, once `space ls --json` lists the space,
# with the answer as one argument, whatever spaces or line breaks are in it,
# and the spaces around it left out. It answers 200 with what ocnus said. So
# the page answers an approval, an agent's choice, the human's own words and
# a permission prompt's allow or refuse, as task answer does. An Origin, as a
# browser sends with every POST, is let through when it names the server the
# request names in its Host: the tailnet name at https, or 127.0.0.1 at its
# port.
case_web_server_answers_a_question_with_task_answer() {
  local out item body want
  web_repo || return
  stub_ocnus_for_web
  answer_spaces
  start_server || { web_cleanup; return; }

  for item in \
    '{"space":"shop","card":"ABC-3","question":"43","answer":"approve"}|[shop][ABC-3][43][approve]' \
    '{"space":"shop","card":"abc-4","question":"44","answer":"keep the old export"}|[shop][abc-4][44][keep the old export]' \
    '{"space":"site","card":"WEB-9","question":"50","answer":"  call it Orders, not Sales  "}|[site][WEB-9][50][call it Orders, not Sales]' \
    '{"space":"site","card":"WEB-7","question":"pa1b2c3d4","answer":"allow"}|[site][WEB-7][pa1b2c3d4][allow]' \
    '{"space":"site","card":"WEB-7","question":"pa1b2c3d4","answer":"refuse","more":1}|[site][WEB-7][pa1b2c3d4][refuse]'; do
    body=${item%%|*}
    want=${item#*|}
    : > "$TMP/ocnus-args.log"
    out=$(post_answer "$body")
    [ "$(answer_status "$out")" = 200 ] || { fail "$body was not answered with 200: $out"; continue; }
    [ "$(answer_body "$out" | jq -r .said)" = 'Sent your answer to the agent.' ] || fail "$body did not give what ocnus said: $out"
    case $(answer_headers "$out") in *'"application/json'*) ;; *) fail "the answer to $body is not JSON: $out" ;; esac
    [ "$(ocnus_args)" = "[space][ls][--json]
[task][answer]$want" ] || fail "$body did not run task answer with $want, once ocnus listed its space: $(ocnus_args)"
  done

  : > "$TMP/ocnus-args.log"
  out=$(post_answer '{"space":"shop","card":"ABC-3","question":"43","answer":"rename it\nand ship it"}')
  [ "$(answer_status "$out")" = 200 ] || fail "words with a line break in them were not answered: $out"
  [ "$(ocnus_args | sed -n '2,$p')" = '[task][answer][shop][ABC-3][43][rename it
and ship it]' ] || fail "words with a line break did not go as one argument: $(ocnus_args)"

  for want in "https://mac.example.ts.net|Host: mac.example.ts.net" "https://mac.example.ts.net|Host: mac.example.ts.net:443" \
    "http://127.0.0.1:$SERVER_PORT|" "http://localhost:$SERVER_PORT|Host: localhost:$SERVER_PORT"; do
    if [ -n "${want#*|}" ]; then
      out=$(post_answer '{"space":"shop","card":"ABC-3","question":"43","answer":"approve"}' "Origin: ${want%%|*}" "${want#*|}")
    else
      out=$(post_answer '{"space":"shop","card":"ABC-3","question":"43","answer":"approve"}' "Origin: ${want%%|*}")
    fi
    [ "$(answer_status "$out")" = 200 ] || fail "the server's own Origin ${want%%|*} (${want#*|}) was refused: $out"
  done
  [ ! -s "$TMP/server.err" ] || fail "the server printed on stderr: $(cat "$TMP/server.err")"
  web_cleanup
}

# POST /api/answer refuses, with what was wrong, and runs no task answer, a
# request: without the page's header; from another site's page, whose Origin
# names another server, or none; that is not JSON, or does not give the
# space, the card, the question and the answer, each as text; whose card is
# not a card's ID, or question not a question's id; or whose answer is empty
# or has a control character in it. None of these runs ocnus at all. A space ocnus does not list is refused too,
# once `space ls` has said so. Any method but POST gets 405, and no answer
# has a CORS header.
case_web_server_refuses_an_answer_it_cannot_take() {
  local out item body want h ok='{"space":"shop","card":"ABC-3","question":"43","answer":"approve"}'
  web_repo || return
  stub_ocnus_for_web
  answer_spaces
  start_server || { web_cleanup; return; }

  for h in '' 'X-Ocnus-Web: 0'; do
    if [ -z "$h" ]; then
      out=$(web_post "$SERVER_PORT" /api/answer "$ok" 'Content-Type: application/json')
    else
      out=$(web_post "$SERVER_PORT" /api/answer "$ok" 'Content-Type: application/json' "$h")
    fi
    [ "$(answer_status "$out")" = 403 ] || fail "an answer with '${h:-no header}' was not refused: $out"
  done
  for h in 'https://evil.example' 'https://mac.example.ts.net.evil.example' 'null' 'http://mac.example.ts.net' \
    "http://127.0.0.1:$((SERVER_PORT + 1))" 'not a url'; do
    out=$(post_answer "$ok" "Origin: $h" 'Host: mac.example.ts.net')
    [ "$(answer_status "$out")" = 403 ] || fail "an answer from the Origin $h was not refused: $out"
    case $(answer_body "$out" | jq -r .error) in *'another site'*'Nothing was sent.'*) ;; *) fail "the refusal of the Origin $h does not say why: $out" ;; esac
    case $(answer_headers "$out") in *access-control*) fail "the refusal of $h has a CORS header: $out" ;; esac
  done
  out=$(post_answer "$ok" "Origin: http://127.0.0.1:$SERVER_PORT" 'Host: mac.example.ts.net')
  [ "$(answer_status "$out")" = 403 ] || fail "an Origin that is not the Host the request names was not refused: $out"
  for h in '' 'Content-Type: text/plain' 'Content-Type: application/x-www-form-urlencoded'; do
    if [ -z "$h" ]; then
      out=$(web_post "$SERVER_PORT" /api/answer "$ok" 'X-Ocnus-Web: 1')
    else
      out=$(web_post "$SERVER_PORT" /api/answer "$ok" 'X-Ocnus-Web: 1' "$h")
    fi
    [ "$(answer_status "$out")" = 415 ] || fail "an answer sent with '${h:-no Content-Type}' was not refused with 415: $out"
  done

  for item in \
    'not json|is not JSON' \
    '["shop","ABC-3","43","approve"]|"space", "card", "question" and "answer"' \
    '{"space":"shop","card":"ABC-3","question":"43"}|"space", "card", "question" and "answer"' \
    '{"space":"shop","card":"ABC-3","question":43,"answer":"approve"}|"space", "card", "question" and "answer"' \
    '{"space":"shop","card":"ABC","question":"43","answer":"approve"}|'"'ABC' is not a card ID" \
    '{"space":"shop","card":"-ABC-3","question":"43","answer":"approve"}|is not a card ID' \
    '{"space":"shop","card":"ABC-3 ABC-4","question":"43","answer":"approve"}|is not a card ID' \
    '{"space":"shop","card":"../ABC-3","question":"43","answer":"approve"}|is not a card ID' \
    '{"space":"shop","card":"ABC-3","question":"--json","answer":"approve"}|is not a question'"'"'s id' \
    '{"space":"shop","card":"ABC-3","question":"","answer":"approve"}|is not a question'"'"'s id' \
    '{"space":"shop","card":"ABC-3","question":"43","answer":"   "}|the answer is empty' \
    '{"space":"shop","card":"ABC-3","question":"43","answer":"ok\u001b[2J"}|control character' \
    '{"space":"shop","card":"ABC-3","question":"43","answer":"ok\u0000"}|control character'; do
    body=${item%%|*}
    want=${item#*|}
    out=$(post_answer "$body")
    [ "$(answer_status "$out")" = 400 ] || { fail "$body was not refused with 400: $out"; continue; }
    case $(answer_body "$out" | jq -r .error) in
      *"$want"*'Nothing was sent.') ;;
      *) fail "the refusal of $body does not say '$want' and that nothing was sent: $out" ;;
    esac
  done
  out=$(web_post "$SERVER_PORT" /api/answer "$(printf '{"space":"shop","card":"ABC-3","question":"43","answer":"%070000d"}' 0)" \
    'X-Ocnus-Web: 1' 'Content-Type: application/json')
  [ "$(answer_status "$out")" = 413 ] || fail "an answer of 70 KB was not refused with 413: $(answer_status "$out")"
  for h in GET PUT DELETE; do
    out=$(web_ask "$h" "$SERVER_PORT" /api/answer 'X-Ocnus-Web: 1')
    [ "$(answer_status "$out")" = 405 ] || fail "$h /api/answer was not refused with 405: $out"
    case $(answer_headers "$out") in *'"allow":"POST"'*) ;; *) fail "the 405 to $h does not say POST is allowed: $out" ;; esac
  done
  [ -z "$(ocnus_calls)" ] || fail "a refused answer ran ocnus: $(ocnus_calls)"

  out=$(post_answer '{"space":"garden","card":"ABC-3","question":"43","answer":"approve"}')
  [ "$(answer_status "$out")" = 400 ] || fail "a space ocnus does not list was not refused with 400: $out"
  [ "$(answer_body "$out" | jq -r .error)" = "there is no ocnus space called 'garden'. Nothing was sent." ] ||
    fail "the refusal of a space ocnus does not list does not say so: $out"
  [ "$(ocnus_args)" = '[space][ls][--json]' ] || fail "a space ocnus does not list ran more than space ls: $(ocnus_args)"
  [ ! -s "$TMP/server.err" ] || fail "the server printed on stderr: $(cat "$TMP/server.err")"
  web_cleanup
}

# Merge and allow from now on, which are hard to take back, are taken only
# with "confirmed": true, which the page sends once the human has confirmed
# what each covers: then POST /api/answer runs `ocnus task answer <space>
# <card> <question> merge`, or allow from now on, as task answer has them,
# however the answer is spaced or capitalized. Without it, or with anything
# but true, it refuses either answer with 400, saying it was not confirmed
# and that nothing was sent, and runs no ocnus at all. Any other answer
# goes as it did, with "confirmed" or without it.
case_web_server_answers_merge_and_allow_from_now_on_once_confirmed() {
  local out item body want
  web_repo || return
  stub_ocnus_for_web
  answer_spaces
  start_server || { web_cleanup; return; }

  for body in \
    '{"space":"shop","card":"ABC-1","question":"41","answer":"merge"}' \
    '{"space":"shop","card":"ABC-1","question":"41","answer":" Merge "}' \
    '{"space":"shop","card":"ABC-1","question":"41","answer":"merge","confirmed":false}' \
    '{"space":"shop","card":"ABC-1","question":"41","answer":"merge","confirmed":"true"}' \
    '{"space":"shop","card":"ABC-1","question":"41","answer":"merge","confirmed":1}' \
    '{"space":"site","card":"WEB-7","question":"pa1b2c3d4","answer":"allow from now on"}' \
    '{"space":"site","card":"WEB-7","question":"pa1b2c3d4","answer":"Allow  from now   on","confirmed":null}' \
    '{"space":"site","card":"WEB-7","question":"pa1b2c3d4","answer":"allow from now on","confirmed":[true]}'; do
    out=$(post_answer "$body")
    [ "$(answer_status "$out")" = 400 ] || { fail "$body was not refused with 400: $out"; continue; }
    case $(answer_body "$out" | jq -r .error) in
      *'only once it is confirmed'*'Nothing was sent.') ;;
      *) fail "the refusal of $body does not say it was not confirmed and that nothing was sent: $out" ;;
    esac
  done
  [ -z "$(ocnus_calls)" ] || fail "an answer not confirmed ran ocnus: $(ocnus_calls)"

  for item in \
    '{"space":"shop","card":"ABC-1","question":"41","answer":"merge","confirmed":true}|[shop][ABC-1][41][merge]' \
    '{"space":"shop","card":"ABC-1","question":"41","answer":" Merge ","confirmed":true}|[shop][ABC-1][41][merge]' \
    '{"space":"site","card":"WEB-7","question":"pa1b2c3d4","answer":"allow from now on","confirmed":true}|[site][WEB-7][pa1b2c3d4][allow from now on]' \
    '{"space":"site","card":"WEB-7","question":"pa1b2c3d4","answer":"Allow  from now   on","confirmed":true}|[site][WEB-7][pa1b2c3d4][allow from now on]' \
    '{"space":"site","card":"WEB-7","question":"pa1b2c3d4","answer":"allow","confirmed":true}|[site][WEB-7][pa1b2c3d4][allow]' \
    '{"space":"shop","card":"ABC-1","question":"41","answer":"merge it after lunch","confirmed":false}|[shop][ABC-1][41][merge it after lunch]'; do
    body=${item%%|*}
    want=${item#*|}
    : > "$TMP/ocnus-args.log"
    out=$(post_answer "$body")
    [ "$(answer_status "$out")" = 200 ] || { fail "$body was not answered with 200: $out"; continue; }
    [ "$(answer_body "$out" | jq -r .said)" = 'Sent your answer to the agent.' ] || fail "$body did not give what ocnus said: $out"
    [ "$(ocnus_args)" = "[space][ls][--json]
[task][answer]$want" ] || fail "$body did not run task answer with $want, once ocnus listed its space: $(ocnus_args)"
  done
  [ ! -s "$TMP/server.err" ] || fail "the server printed on stderr: $(cat "$TMP/server.err")"
  web_cleanup
}

# When task answer fails, as when the question no longer waits or Herdr is
# not running, /api/answer answers 502 with what ocnus said, without the name
# it starts its errors with, so the page shows it. When space ls fails, it
# answers so with what that said, and runs no task answer.
case_web_server_says_what_ocnus_said_when_an_answer_fails() {
  local out ok='{"space":"shop","card":"ABC-3","question":"43","answer":"approve"}'
  web_repo || return
  stub_ocnus_for_web
  answer_spaces
  start_server || { web_cleanup; return; }

  printf "ocnus: ABC-3's question 43 no longer waits: it was answered already. Nothing was sent.\n" > "$TMP/ocnus-fails.task-answer"
  out=$(post_answer "$ok")
  [ "$(answer_status "$out")" = 502 ] || fail "a refused task answer did not give 502: $out"
  [ "$(answer_body "$out" | jq -r .error)" = "ABC-3's question 43 no longer waits: it was answered already. Nothing was sent." ] ||
    fail "the 502 does not say what ocnus said: $out"
  printf 'ocnus: herdr-core is not running, so nothing could be sent to the agent.\n' > "$TMP/ocnus-fails.task-answer"
  out=$(post_answer "$ok")
  [ "$(answer_status "$out")" = 502 ] && [ "$(answer_body "$out" | jq -r .error)" = 'herdr-core is not running, so nothing could be sent to the agent.' ] ||
    fail "an answer that could not be delivered does not say what ocnus said: $out"

  rm -f "$TMP/ocnus-fails.task-answer"
  : > "$TMP/ocnus-args.log"
  printf 'ocnus: could not read the spaces\n' > "$TMP/ocnus-fails.space-ls"
  out=$(post_answer "$ok")
  [ "$(answer_status "$out")" = 502 ] && [ "$(answer_body "$out" | jq -r .error)" = 'could not read the spaces' ] ||
    fail "a failed space ls does not give what it said: $out"
  [ "$(ocnus_args)" = '[space][ls][--json]' ] || fail "ran task answer when space ls failed: $(ocnus_args)"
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
# summary when it has one, and what answers it, each as text, HTML in any of
# them shown as text, and its article carries its space, card and id. A
# question of every space is in the one list, under a heading that counts
# them all, and a space whose questions could not be listed shows what ocnus
# said for it.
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
  [ "$(sed -n 2p <<< "$out")" = '<article class="ask approval" data-space="shop" data-card="ABC-3" data-question="43"><p class="where"><span class="space">shop</span> <span class="card">ABC-3</span> <span class="title">Notes &#60;b&#62;bold&#60;/b&#62;</span></p><p class="meta"><span class="kind">Approve?</span> <span class="step">breakdown</span> <span class="waited">waited 3m</span></p><p class="text">Approve ABC-3 as specified?</p><p class="summary">Sliced in two.</p><div class="buttons"><button type="button" class="answer primary" data-answer="approve" data-label="Approve">Approve</button><button type="button" class="answer" data-answer="change plan" data-label="Change plan">Change plan</button></div><form class="words"><textarea name="words" rows="2" aria-label="Your own words" placeholder="Or in your own words"></textarea><button type="submit" class="answer">Send</button></form></article>' ] ||
    fail "an approval does not show each of its fields: $(sed -n 2p <<< "$out")"
  [ "$(sed -n 3p <<< "$out")" = '<article class="ask permission" data-space="site" data-card="WEB-7" data-question="pa1b2c3d4"><p class="where"><span class="space">site</span> <span class="card">WEB-7</span></p><p class="meta"><span class="kind">Permission</span> <span class="step">build</span> <span class="waited">waited 1d</span></p><p class="text">Allow Bash to run: &#60;script&#62;alert(1)&#60;/script&#62; &#38; more</p><div class="buttons"><button type="button" class="answer primary" data-answer="allow" data-label="Yes">Yes</button><button type="button" class="answer" data-answer="refuse" data-label="No">No</button></div></article>' ] ||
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

# Each kind is answered as the Needs you mod answers it: an approval's
# options as buttons, with a capital, the first standing out; a permission
# prompt's allow and refuse as Yes and No; an agent's own options as numbered
# rows, without an own last option that reads Something else, in any case.
# The box for the human's own words shows where the question's words is
# true, and nowhere else. A merge's merge and a permission prompt's allow
# from now on answer nothing: each is a button that opens its confirm, Merge
# or Allow from now on, after the others, when ocnus says what it covers,
# and with nothing for the confirm to name, has no button and says to answer
# it at the Mac. A merge has the options it has no button for as text, and
# its box.
case_web_page_answers_each_kind_as_needs_you_does() {
  local out
  out=$(view_js '
    const qs = [
      { id: "43", space: "shop", card: "ABC-3", kind: "approval", options: ["approve", "change plan"], words: true },
      { id: "pa1", space: "site", card: "WEB-7", kind: "permission", options: ["allow", "refuse", "allow from now on"], words: false,
        rules: ["Bash(npm test:*)"] },
      { id: "44", space: "shop", card: "ABC-4", kind: "choice", options: ["keep it", "drop \"it\"", "Something Else"], words: true },
      { id: "45", space: "shop", card: "ABC-5", kind: "choice", options: ["one", "two"] },
      { id: "41", space: "shop", card: "ABC-1", kind: "merge", options: ["merge", "a change you want made", "stop here"], words: true,
        pulls: ["https://github.com/acme/api/pull/7"] },
      { id: "pa2", space: "site", card: "WEB-8", kind: "permission", options: ["allow", "refuse", "allow from now on"], words: false, rules: [] },
      { id: "42", space: "shop", card: "ABC-2", kind: "merge", options: ["merge", "stop here"], words: true, pulls: [] },
    ];
    for (const q of qs) console.log(JSON.stringify(controls(q)));
    console.log(qs.map((q) => entry(q, null).includes("<textarea")).join(" "));
    console.log(qs.some((q) => /data-answer="(merge|allow from now on)"/.test(entry(q, null))));
    for (const i of [2, 4, 1, 5, 6]) console.log(entry(qs[i], null).replace(/^.*<p class="text">[^<]*<\/p>/, ""));') ||
    { fail "$out"; return; }
  [ "$(sed -n 1,7p <<< "$out")" = '{"buttons":[["Approve","approve"],["Change plan","change plan"]],"confirms":[],"rows":[],"words":true}
{"buttons":[["Yes","allow"],["No","refuse"]],"confirms":[["Allow from now on","allow from now on"]],"rows":[],"words":false}
{"buttons":[],"confirms":[],"rows":["keep it","drop \"it\""],"words":true}
{"buttons":[],"confirms":[],"rows":["one","two"],"words":false}
{"buttons":[],"confirms":[["Merge","merge"]],"rows":[],"words":true}
{"buttons":[["Yes","allow"],["No","refuse"]],"confirms":[],"rows":[],"words":false}
{"buttons":[],"confirms":[],"rows":[],"words":true}' ] || fail "the kinds do not get the buttons, confirms, rows and box they should: $(sed -n 1,7p <<< "$out")"
  [ "$(sed -n 8p <<< "$out")" = 'true false true false true false true' ] || fail "the box does not show where words is true alone: $(sed -n 8p <<< "$out")"
  [ "$(sed -n 9p <<< "$out")" = false ] || fail "merge or allow from now on has a button or a row that answers"
  [ "$(sed -n 10p <<< "$out")" = '<ol class="rows"><li><button type="button" class="row" data-answer="keep it" data-label="keep it"><span class="n">1</span><span class="option">keep it</span></button></li><li><button type="button" class="row" data-answer="drop &#34;it&#34;" data-label="drop &#34;it&#34;"><span class="n">2</span><span class="option">drop &#34;it&#34;</span></button></li></ol><form class="words"><textarea name="words" rows="2" aria-label="Your own words" placeholder="Or in your own words"></textarea><button type="submit" class="answer">Send</button></form></article>' ] ||
    fail "an agent's choice does not show its numbered rows and the box: $(sed -n 10p <<< "$out")"
  [ "$(sed -n 11p <<< "$out")" = '<div class="buttons"><button type="button" class="answer primary" data-confirm="merge" data-label="Merge">Merge</button></div><ul class="options"><li>a change you want made</li><li>stop here</li></ul><form class="words"><textarea name="words" rows="2" aria-label="Your own words" placeholder="Or in your own words"></textarea><button type="submit" class="answer">Send</button></form></article>' ] ||
    fail "a merge does not show its Merge button, its other options as text and its box: $(sed -n 11p <<< "$out")"
  [ "$(sed -n 12p <<< "$out")" = '<div class="buttons"><button type="button" class="answer primary" data-answer="allow" data-label="Yes">Yes</button><button type="button" class="answer" data-answer="refuse" data-label="No">No</button><button type="button" class="answer" data-confirm="allow from now on" data-label="Allow from now on">Allow from now on</button></div></article>' ] ||
    fail "a permission prompt does not show Yes, No and Allow from now on: $(sed -n 12p <<< "$out")"
  [ "$(sed -n 13p <<< "$out")" = '<div class="buttons"><button type="button" class="answer primary" data-answer="allow" data-label="Yes">Yes</button><button type="button" class="answer" data-answer="refuse" data-label="No">No</button></div><p class="later">Answer “allow from now on” at the Mac, in Herdr or with ocnus task answer: ocnus did not say what it covers, so the page cannot confirm it.</p></article>' ] ||
    fail "a permission prompt with no rules has Allow from now on, or does not say where to answer it: $(sed -n 13p <<< "$out")"
  [ "$(sed -n 14p <<< "$out")" = '<ul class="options"><li>merge</li><li>stop here</li></ul><form class="words"><textarea name="words" rows="2" aria-label="Your own words" placeholder="Or in your own words"></textarea><button type="submit" class="answer">Send</button></form><p class="later">Answer “merge” at the Mac, in Herdr or with ocnus task answer: ocnus did not say what it covers, so the page cannot confirm it.</p></article>' ] ||
    fail "a merge with no pull requests has Merge, or does not say where to merge: $(sed -n 14p <<< "$out")"
}

# The confirm of a merge names each of its pull requests, by its repo and
# number, linking to it, or as it is when it is not a web address, and the
# confirm of allow from now on each rule, as ocnus gives it, HTML in either
# shown as text. It shows in place of the question's buttons, confirms, rows
# and box, with Confirm, which answers with data-confirmed, and Cancel, which
# answers nothing. A confirm the question has no button for does not open,
# nor does one for a question whose answer is being sent or was sent, and
# each question's confirm is its own.
case_web_page_confirms_a_merge_and_allow_from_now_on() {
  local out
  out=$(view_js '
    const merge = { id: "41", space: "shop", card: "ABC-1", kind: "merge", options: ["merge", "a change you want made", "stop here"],
      words: true, pulls: ["https://github.com/acme/api/pull/7", "https://github.com/acme/web/pull/3", "javascript:alert(1)"] };
    const prompt = { id: "pa1", space: "site", card: "WEB-7", kind: "permission", options: ["allow", "refuse", "allow from now on"],
      words: false, rules: ["Bash(npm test:*)", "Bash(cat <x> | grep \"y\")"] };
    const after = (html) => html.replace(/^.*<p class="text">[^<]*<\/p>/, "");
    console.log(after(entry(merge, null, null, "merge")));
    console.log(after(entry(prompt, null, null, "allow from now on")));
    console.log(after(entry({ ...merge, pulls: [merge.pulls[0]] }, null, null, "merge")).replace(/<\/p>.*/, ""));
    console.log(after(entry({ ...prompt, rules: ["WebFetch"] }, null, null, "allow from now on")).replace(/<\/p>.*/, ""));
    console.log(entry(prompt, null, null, null) === entry(prompt, null), entry(merge, null, null, null) === entry(merge, null));
    console.log(entry(prompt, null, null, "merge") === entry(prompt, null), entry({ ...prompt, rules: [] }, null, null, "allow from now on") === entry({ ...prompt, rules: [] }, null));
    console.log(entry(merge, null, { state: "sending", label: "Merge" }, "merge").includes("class=\"confirm\""),
      entry(merge, null, { state: "failed", label: "Merge", said: "no" }, "merge").includes("<p class=\"said\">no</p><div class=\"confirm\">"));
    const asks = { spaces: [{ space: "shop", questions: [merge, { ...merge, id: "42", card: "ABC-2" }] }] };
    const html = list(asks, new Map(), new Map(), new Map([["shop/ABC-2/42", "merge"]]));
    console.log((html.match(/class="confirm"/g) || []).length, html.indexOf("class=\"confirm\"") > html.indexOf(">ABC-2<"));
    console.log(covers(merge, "allow from now on").length, covers(prompt, "merge").length, pullName("https://gitlab.example/a/b"));') ||
    { fail "$out"; return; }
  [ "$(sed -n 1p <<< "$out")" = '<div class="confirm"><p class="confirming">Merge these 3 pull requests?</p><ul class="covers"><li><a href="https://github.com/acme/api/pull/7" target="_blank" rel="noopener noreferrer">acme/api#7</a></li><li><a href="https://github.com/acme/web/pull/3" target="_blank" rel="noopener noreferrer">acme/web#3</a></li><li>javascript:alert(1)</li></ul><div class="buttons"><button type="button" class="answer primary" data-answer="merge" data-label="Merge" data-confirmed="true">Confirm</button><button type="button" class="answer" data-cancel="merge">Cancel</button></div></div></article>' ] ||
    fail "a merge's confirm does not name each of its pull requests, in place of its buttons and box: $(sed -n 1p <<< "$out")"
  [ "$(sed -n 2p <<< "$out")" = '<div class="confirm"><p class="confirming">Allow it from now on, adding these 2 rules?</p><ul class="covers"><li><code>Bash(npm test:*)</code></li><li><code>Bash(cat &#60;x&#62; | grep &#34;y&#34;)</code></li></ul><div class="buttons"><button type="button" class="answer primary" data-answer="allow from now on" data-label="Allow from now on" data-confirmed="true">Confirm</button><button type="button" class="answer" data-cancel="allow from now on">Cancel</button></div></div></article>' ] ||
    fail "allow from now on's confirm does not show each of its rules, in place of its buttons: $(sed -n 2p <<< "$out")"
  [ "$(sed -n 3p <<< "$out")" = '<div class="confirm"><p class="confirming">Merge this pull request?' ] || fail "one pull request does not read as one: $(sed -n 3p <<< "$out")"
  [ "$(sed -n 4p <<< "$out")" = '<div class="confirm"><p class="confirming">Allow it from now on, adding this rule?' ] || fail "one rule does not read as one: $(sed -n 4p <<< "$out")"
  [ "$(sed -n 5p <<< "$out")" = 'true true' ] || fail "with no confirm open, the question's buttons do not show as they do with none: $out"
  [ "$(sed -n 6p <<< "$out")" = 'true true' ] || fail "a confirm the question has no button for opens: $out"
  [ "$(sed -n 7p <<< "$out")" = 'false true' ] || fail "a confirm opens over an answer being sent, or hides what ocnus said of a refused one: $out"
  [ "$(sed -n 8p <<< "$out")" = '1 true' ] || fail "a confirm opens for another question than its own: $out"
  [ "$(sed -n 9p <<< "$out")" = '0 0 https://gitlab.example/a/b' ] || fail "an answer covers what is not its own, or a link not a pull request is named otherwise: $out"
}

# The page's app.js, run in node on a stand-in page and server: Merge and
# Allow from now on each open their confirm, which names what it covers, and
# send nothing; the confirm stays open while the questions are read again;
# Cancel puts the buttons back as they were and sends nothing; Confirm sends
# the answer with "confirmed": true; and any other button sends its answer
# with no "confirmed".
case_web_page_sends_merge_and_allow_from_now_on_only_once_confirmed() {
  local out
  [ -n "$NODE" ] || { fail "there is no node on the PATH the tests started with, and it takes one to run app.js"; return; }
  # A copy of the page's code, which node reads as the browser does, as
  # modules, with no warning that the repo's package.json says no type.
  mkdir -p "$TMP/page"
  cp "$WEB/page/app.js" "$WEB/page/view.js" "$TMP/page/"
  printf '{"type": "module"}\n' > "$TMP/page/package.json"
  out=$("$NODE" --input-type=module -e '
    import { pathToFileURL } from "node:url";
    const pulls = ["https://github.com/acme/api/pull/7", "https://github.com/acme/web/pull/3"];
    const asks = { spaces: [{ space: "shop", questions: [
      { id: "41", card: "ABC-1", kind: "merge", seconds: 300, text: "Merge it.", options: ["merge", "stop here"], words: true, pulls },
      { id: "pa1", card: "ABC-2", kind: "permission", seconds: 200, text: "Allow Bash to run: npm test", words: false,
        options: ["allow", "refuse", "allow from now on"], rules: ["Bash(npm test:*)"] },
      { id: "pa2", card: "ABC-3", kind: "permission", seconds: 100, text: "Allow Bash to run: ls", words: false,
        options: ["allow", "refuse", "allow from now on"], rules: ["Bash(ls:*)"] } ] }] };
    const posts = [];
    globalThis.fetch = async (path, init = {}) => {
      if (path === "/api/answer") posts.push(JSON.parse(init.body));
      const body = path === "/api/asks" ? asks : path === "/api/cards" ? { spaces: [] } : { said: "Sent." };
      return { ok: true, status: 200, json: async () => body };
    };
    globalThis.setTimeout = () => 0;
    globalThis.clearTimeout = () => {};
    globalThis.HTMLTextAreaElement = class {};
    const on = {};
    const docOn = {};
    const el = () => ({ textContent: "", className: "", innerHTML: "", contains: () => false, querySelectorAll: () => [],
      addEventListener: (type, f) => { on[type] = f; } });
    const els = { heading: el(), status: el(), list: el() };
    globalThis.document = { getElementById: (id) => els[id], activeElement: null, visibilityState: "visible",
      addEventListener: (type, f) => { docOn[type] = f; } };
    const settle = async () => { for (let i = 0; i < 20; i++) await new Promise((r) => setImmediate(r)); };
    const article = (card, question) => {
      const a = { dataset: { space: "shop", card, question } };
      a.closest = (s) => (s === "article" ? a : null);
      return a;
    };
    const click = async (a, data) => {
      const b = { dataset: data };
      b.closest = (s) => (s === "article" ? a : b);
      on.click({ target: b });
      await settle();
    };
    const html = () => els.list.innerHTML;
    const of = (card) => html().split("<article").find((p) => p.includes(`data-card="${card}"`)) ?? "";
    await import(pathToFileURL(process.argv[1]).href);
    await settle();
    const merge = article("ABC-1", "41");
    const prompt = article("ABC-2", "pa1");
    const other = article("ABC-3", "pa2");
    const first = html();
    console.log(first.includes("data-confirm=\"merge\""), first.includes("data-confirm=\"allow from now on\""), first.includes("class=\"confirm\""));
    await click(merge, { confirm: "merge", label: "Merge" });
    console.log(of("ABC-1").includes("<p class=\"confirming\">Merge these 2 pull requests?</p>"), of("ABC-1").includes(">acme/api#7</a>"),
      of("ABC-1").includes(">acme/web#3</a>"), of("ABC-2").includes("class=\"confirm\""), posts.length);
    docOn.visibilitychange();
    await settle();
    console.log(of("ABC-1").includes("class=\"confirm\""), posts.length);
    await click(merge, { cancel: "merge" });
    console.log(html() === first, posts.length);
    await click(merge, { confirm: "merge", label: "Merge" });
    await click(merge, { answer: "merge", label: "Merge", confirmed: "true" });
    console.log(JSON.stringify(posts), of("ABC-1").includes("✓ Sent: Merge"));
    await click(prompt, { confirm: "allow from now on", label: "Allow from now on" });
    console.log(of("ABC-2").includes("<li><code>Bash(npm test:*)</code></li>"), posts.length);
    await click(prompt, { cancel: "allow from now on" });
    console.log(of("ABC-2").includes("class=\"confirm\""), of("ABC-2").includes("data-confirm=\"allow from now on\""), posts.length);
    await click(prompt, { confirm: "allow from now on", label: "Allow from now on" });
    await click(prompt, { answer: "allow from now on", label: "Allow from now on", confirmed: "true" });
    await click(other, { answer: "allow", label: "Yes" });
    console.log(JSON.stringify(posts.slice(1)));' "$TMP/page/app.js" 2>&1) || { fail "app.js did not run: $out"; return; }
  [ "$(sed -n 1p <<< "$out")" = 'true true false' ] || fail "the page does not open with Merge and Allow from now on, and no confirm: $out"
  [ "$(sed -n 2p <<< "$out")" = 'true true true false 0' ] || fail "Merge does not open its confirm alone, naming each pull request, with nothing sent: $out"
  [ "$(sed -n 3p <<< "$out")" = 'true 0' ] || fail "the confirm does not stay open while the questions are read again: $out"
  [ "$(sed -n 4p <<< "$out")" = 'true 0' ] || fail "Cancel does not put the buttons back as they were, or sent something: $out"
  [ "$(sed -n 5p <<< "$out")" = '[{"space":"shop","card":"ABC-1","question":"41","answer":"merge","confirmed":true}] true' ] ||
    fail "Confirm does not send the merge confirmed: $out"
  [ "$(sed -n 6p <<< "$out")" = 'true 1' ] || fail "Allow from now on does not open its confirm with its rule, with nothing sent: $out"
  [ "$(sed -n 7p <<< "$out")" = 'false true 1' ] || fail "Cancel does not put Allow from now on back, or sent something: $out"
  [ "$(sed -n 8p <<< "$out")" = '[{"space":"shop","card":"ABC-2","question":"pa1","answer":"allow from now on","confirmed":true},{"space":"shop","card":"ABC-3","question":"pa2","answer":"allow"}]' ] ||
    fail "Confirm does not send allow from now on confirmed, or another answer is sent confirmed: $out"
}

# What became of an answer, by the question's space, card and id: while it is
# sent, the choice as sending, and once ocnus has taken it, ✓ Sent and the
# choice, each in place of what answers the question, so it takes no second
# answer. When ocnus refused it, or it could not be sent, what was said shows
# above the question's buttons, rows or box, back so it can be answered
# again. Another question's answer has no part in it.
case_web_page_shows_what_became_of_an_answer() {
  local out
  out=$(view_js "$VIEW_SAMPLE"'
    const q = questionsOf(asks).find((q) => q.card === "ABC-3");
    console.log(keyOf(q));
    const sending = entry(q, null, { state: "sending", label: "Approve" });
    console.log(sending.includes("<p class=\"status sending\">Sending: Approve</p></article>"), /<button|<textarea/.test(sending));
    const sent = entry(q, null, { state: "sent", label: "Approve" });
    console.log(sent.includes("<p class=\"status sent\">✓ Sent: Approve</p></article>"), /<button|<textarea/.test(sent));
    const failed = entry(q, null, { state: "failed", label: "Approve", said: "ABC-3'"'"'s question 43 no longer waits <b>" });
    console.log(failed.includes("<p class=\"summary\">Sliced in two.</p><p class=\"said\">ABC-3&#39;s question 43 no longer waits &#60;b&#62;</p><div class=\"buttons\">"),
      failed.includes("<textarea"), failed.includes("Sent"));
    const html = list(asks, new Map(), new Map([["shop/ABC-3/43", { state: "sent", label: "Approve" }], ["site/ABC-3/43", { state: "sending", label: "x" }]]));
    console.log((html.match(/✓ Sent: Approve/g) || []).length, html.includes("Sending"), html.includes("data-answer=\"allow\""));') ||
    { fail "$out"; return; }
  [ "$(sed -n 1p <<< "$out")" = 'shop/ABC-3/43' ] || fail "a question's key is not its space, card and id: $out"
  [ "$(sed -n 2p <<< "$out")" = 'true false' ] || fail "an answer being sent does not show as sending in place of the buttons: $out"
  [ "$(sed -n 3p <<< "$out")" = 'true false' ] || fail "an answer taken does not show ✓ Sent in place of the buttons: $out"
  [ "$(sed -n 4p <<< "$out")" = 'true true false' ] || fail "a refused answer does not show what ocnus said with the buttons and the box back: $out"
  [ "$(sed -n 5p <<< "$out")" = '1 false true' ] || fail "the list does not show each question's own answer alone: $out"
}

# What became of an answer, and the words typed in a box, are forgotten once
# ocnus no longer lists the question, in a space whose questions it read. A
# space it could not list this time, as when its store is busy, keeps its
# questions' keys, since they may still wait: so a question answered shows
# ✓ Sent still, and its words are kept, when the next read lists it again.
case_web_page_keeps_an_answer_while_its_space_cannot_be_listed() {
  local out
  out=$(view_js "$VIEW_SAMPLE"'
    const keys = ["shop/ABC-3/43", "shop/ABC-9/90", "notes/N-1/5", "site/WEB-7/pa1b2c3d4", "site/WEB-7/pold", "elsewhere/E-1/1"];
    console.log(gone(asks, keys).join(" "));
    console.log(gone(asks, new Map(keys.map((k) => [k, 1])).keys()).join(" "));
    console.log(gone({ spaces: [{ space: "notes", questions: [] }] }, ["notes/N-1/5"]).join(" "));
    console.log(gone({ spaces: [{ space: "notes", error: "busy" }] }, ["notes/N-1/5"]).length);') ||
    { fail "$out"; return; }
  [ "$out" = 'shop/ABC-9/90 site/WEB-7/pold elsewhere/E-1/1
shop/ABC-9/90 site/WEB-7/pold elsewhere/E-1/1
notes/N-1/5
0' ] || fail "the questions gone are not those of a space read and no longer listed: $out"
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

# A click on a button or a row, or Send under the box, posts the answer to
# /api/answer as JSON, with the page's header, and the question's space, card
# and id, which its article carries. A question being sent, or sent, takes
# no second answer, and what became of it is kept by question, from view.js's
# keyOf, with the words typed in each box. The questions are read again as
# soon as an answer has ended, and once a read under way has ended when one
# is.
case_web_page_posts_an_answer_and_reads_again() {
  local app want
  app=$(cat "$WEB/page/app.js")
  for want in 'gone, heading, list, titlesOf } from "./view.js"' 'read("/api/answer", {' 'method: "POST"' \
    'headers: { "Content-Type": "application/json" }' 'headers: { ...HEADERS, ...init.headers }' \
    'space: article.dataset.space, card: article.dataset.card, question: article.dataset.question, answer: value' \
    'if (was === "sending" || was === "sent") return;' 'given.set(key, { state: "sending", label });' \
    'given.set(key, { state: "sent", label });' 'given.set(key, { state: "failed", label, said: e?.message ?? String(e) });' \
    'list(asks, titles, given, confirming)' 'button[data-answer]' 'addEventListener("submit"' 'e.preventDefault();' \
    'drafts.set(keyOfArticle(article), e.target.value)' 'timer = setTimeout(readAsks, 0);' \
    'for (const key of gone(asks, given.keys())) if (given.get(key).state !== "sending") given.delete(key);' \
    'for (const key of gone(asks, drafts.keys())) drafts.delete(key);'; do
    case $app in *"$want"*) ;; *) fail "app.js does not have: $want" ;; esac
  done
  case $app in
    *'given.set(key, { state: "failed"'*'draw();'*'readAsks();'*'const listEl'*) ;;
    *) fail "app.js does not read the questions again once an answer has ended" ;;
  esac
}

# The page fits a phone 390 pixels wide: its viewport is the device's width
# at a scale of 1, so it is drawn at that width rather than shrunk, nothing
# in it is given a width or a least width above nothing, and long words wrap.
# What answers a question is 16 pixels, so that a phone does not zoom in on
# the box for the human's own words, and at least 44 pixels high, to tap.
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
  css=$(cat "$WEB/page/style.css")
  case $css in
    *'.answer,
.row,
.words textarea {
  font: inherit;
  font-size: 16px;'*) ;;
    *) fail "the buttons, the rows and the box are not 16 pixels" ;;
  esac
  case $css in
    *'.answer,
.row {
  min-height: 44px;'*) ;;
    *) fail "the buttons and the rows are not 44 pixels high at least" ;;
  esac
}

# The npm package has web/, which ocnus web serves from on an install from
# npm as on a clone.
case_web_ships_in_the_npm_package() {
  jq -e '.files | index("web/") != null' "$ROOT/package.json" >/dev/null 2>&1 ||
    fail "the files in package.json do not cover web/: $(jq -c .files "$ROOT/package.json")"
}
