# Tests for `ocnus web` (cli/lib/web.sh): what it needs before it serves
# anything, the server it starts on 127.0.0.1 and the tailscale serve in
# front of it, and that Ctrl-C ends both; `ocnus web login on|off`
# (cli/lib/web-login.sh), the launchd agent that starts the page at login,
# whose run each case plays launchd's part in; the server's routes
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

# The ocnus web a case started last, every one it started, the port of the
# server a case started on its own last, and the port of mac-b's server
# beside mac-a's (two_servers).
WEB_PID=''
WEB_PIDS=''
SERVER_PORT=''
MAC_B_PORT=''

# web_repo: the case's repo with web/, the card list's order.js, which the
# server serves as /order.js, the CPU and Memory mods' reading.js, which it
# serves as /cpu.js and /memory.js and works this machine's readings out
# with, and the repo's package.json, as a clone has them, so that node reads the server as it does there, the real node on
# the case's PATH, the case's machine named mac-a, as `ocnus install` names
# it, which ocnus web needs, and OCNUS_TAILSCALE_APP at a place in the
# case's folder with nothing there, so that no case finds the Tailscale app
# of the machine the tests run on. Fails the case, saying why, when there is
# no node.
web_repo() {
  [ -n "$NODE" ] ||
    { fail "there is no node on the PATH the tests started with, and it takes one to run ocnus web's server"; return 1; }
  machine_named mac-a
  cp -R "$WEB" "$REPO/web"
  mkdir -p "$REPO/herdr/mods/card-list" "$REPO/herdr/mods/cpu" "$REPO/herdr/mods/memory"
  cp "$ROOT/herdr/mods/card-list/order.js" "$REPO/herdr/mods/card-list/order.js"
  cp "$ROOT/herdr/mods/cpu/reading.js" "$REPO/herdr/mods/cpu/reading.js"
  cp "$ROOT/herdr/mods/memory/reading.js" "$REPO/herdr/mods/memory/reading.js"
  cp "$ROOT/package.json" "$REPO/package.json"
  ln -s "$NODE" "$TMP/bin/node"
  export OCNUS_TAILSCALE_APP=$TMP/no-app/Tailscale
}

# stub_tailscale <state> [<name>] [<path>] [<folder>]: a stand-in for
# tailscale, at $TMP/bin/tailscale or the path given, whose files are in the
# folder given, or $TMP, as another machine's would be. Its status --json
# gives the state as BackendState and the name as Self's DNSName, which
# Tailscale ends with a dot, and the login the machine is signed in with,
# owner@example.com, as the LoginName of the user that Self's UserID names in
# User, as Tailscale gives them; with the state -, it fails as tailscale does
# when its daemon is not running. Its serve writes its process to serve.pid
# in its folder and runs until it is killed, or, while serve-fails in its
# folder holds a message, prints it and exits 1, as Tailscale's serve does
# with a serve already on port 443. Each call's arguments are
# logged, a line each, in tailscale-calls.log in its folder.
stub_tailscale() {
  local at=${3:-$TMP/bin/tailscale} dir=${4:-$TMP}
  mkdir -p "$dir"
  tailscale_state "$1" "${2:-}" "$dir"
  mkdir -p "$(dirname "$at")"
  { printf '#!/usr/bin/env bash\nT=%q\n' "$dir"; cat <<'EOF'; } | stand_in "$at"
printf '%s\n' "$*" >> "$T/tailscale-calls.log"
case ${1:-} in
  status)
    if [ -f "$T/tailscale-status.json" ]; then cat "$T/tailscale-status.json"; exit 0; fi
    echo 'failed to connect to local Tailscale service; is Tailscale running?' >&2
    exit 1 ;;
  serve)
    if [ -s "$T/serve-fails" ]; then cat "$T/serve-fails" >&2; exit 1; fi
    echo "$$" > "$T/serve.pid"
    exec sleep 600 ;;
esac
exit 1
EOF
}
tailscale_calls() { cat "$TMP/tailscale-calls.log" 2>/dev/null; }

# tailscale_state <state> [<name>] [<folder>]: give the stand-in tailscale
# whose files are in the folder, or $TMP, the state and the name, as
# stub_tailscale says, without writing the stand-in again: in one rename, so
# that a run that reads its status meanwhile, as the run at login does while
# it waits, reads the state before or the state after, never half of one.
tailscale_state() {
  local dir=${3:-$TMP}
  if [ "$1" = - ]; then
    rm -f "$dir/tailscale-status.json"
    return 0
  fi
  jq -n --arg s "$1" --arg n "${2:-}" \
    '{BackendState: $s, Self: ((if $n == "" then {} else {DNSName: $n} end) + {UserID: 7001}),
      User: {"7001": {ID: 7001, LoginName: "owner@example.com", DisplayName: "Owner"}}}' > "$dir/tailscale-status.json.new"
  mv -f "$dir/tailscale-status.json.new" "$dir/tailscale-status.json"
}

# tailscale_peers <folder> <peer>...: give the stand-in tailscale whose files
# are in the folder the peers, in status --json's Peer, as Tailscale gives
# them, each by its name on the tailnet, which Tailscale ends with a dot, and
# online, or offline for a name followed by :offline. Each call gives the
# peers anew; with none, there are none.
tailscale_peers() {
  local dir=$1 peer name on peers='[]'
  shift
  for peer in "$@"; do
    name=${peer%:offline}
    if [ "$name" = "$peer" ]; then on=true; else on=false; fi
    peers=$(jq -c --arg n "$name" --argjson on "$on" '. + [{DNSName: $n, Online: $on, OS: "macOS"}]' <<< "$peers")
  done
  jq --argjson p "$peers" '.Peer = ([range($p | length)] | map({key: "nodekey:\(.)", value: $p[.]}) | from_entries)' \
    "$dir/tailscale-status.json" > "$dir/tailscale-status.json.new"
  mv -f "$dir/tailscale-status.json.new" "$dir/tailscale-status.json"
}

# stub_peer_curl: a stand-in for curl, at $TMP/bin/curl, for what `ocnus web
# machines` asks each peer on the tailnet, at https://<its name>/<path>.
# Each call's arguments are logged on a line of $TMP/curl-calls.log, each in
# square brackets. A peer that peer_serves gave a port is asked there, on
# 127.0.0.1, by node, with its name as the Host, and the page's header when
# curl was given it, as tailscale serve passes the request on. Any other
# peer answers as peer_answers gave it, or refuses the connection, as a
# phone does, with curl's exit code for each: 22 for 400 or more, which -f
# asks for, and 7 for a connection refused.
stub_peer_curl() {
  mkdir -p "$TMP/peers"
  rm -f "$TMP/bin/curl"
  { printf '#!/usr/bin/env bash\nT=%q\nNODE=%q\n' "$TMP" "$NODE"; cat <<'EOF'; } | stand_in "$TMP/bin/curl"
printf -v args '[%s]' "$@"
printf '%s\n' "$args" >> "$T/curl-calls.log"
url=${!#}
name=${url#https://}
name=${name%%/*}
path=${url#https://"$name"}
header=''
case $args in *'[-H][X-Ocnus-Web: 1]'*) header=1 ;; esac
if [ -f "$T/peers/$name.port" ]; then
  exec "$NODE" -e '
    const http = require("node:http");
    const [port, path, host, header] = process.argv.slice(1);
    const headers = { Host: host, ...(header ? { "X-Ocnus-Web": header } : {}) };
    const req = http.request({ host: "127.0.0.1", port: Number(port), path, headers }, (res) => {
      let body = "";
      res.setEncoding("utf8");
      res.on("data", (d) => (body += d));
      res.on("end", () => {
        if (res.statusCode >= 400) {
          process.stderr.write(`curl: (22) The requested URL returned error: ${res.statusCode}\n`);
          process.exit(22);
        }
        process.stdout.write(body);
      });
    });
    req.on("error", () => { process.stderr.write("curl: (7) Failed to connect\n"); process.exit(7); });
    req.end();' "$(cat "$T/peers/$name.port")" "$path" "$name" "$header"
fi
if [ ! -f "$T/peers/$name.status" ]; then
  echo "curl: (7) Failed to connect to $name port 443" >&2
  exit 7
fi
status=$(cat "$T/peers/$name.status")
if [ "$status" -ge 400 ]; then
  echo "curl: (22) The requested URL returned error: $status" >&2
  exit 22
fi
cat "$T/peers/$name.body"
EOF
}
curl_peer_calls() { cat "$TMP/curl-calls.log" 2>/dev/null; }

# peer_answers <name> <status> [<body>]: what the peer of that name on the
# tailnet answers the stand-in curl, from stub_peer_curl, or with the status
# refused, that it refuses the connection.
peer_answers() {
  mkdir -p "$TMP/peers"
  rm -f "$TMP/peers/$1.status" "$TMP/peers/$1.body" "$TMP/peers/$1.port"
  [ "$2" = refused ] && return 0
  printf '%s\n' "$2" > "$TMP/peers/$1.status"
  printf '%s\n' "${3:-}" > "$TMP/peers/$1.body"
}

# peer_serves <name> <port>: the peer of that name on the tailnet is the
# server listening on 127.0.0.1 at the port, for the stand-in curl.
peer_serves() {
  peer_answers "$1" refused
  printf '%s\n' "$2" > "$TMP/peers/$1.port"
}

# tailscale_serving [<folder>]: wait, for 10 seconds at most, until the
# stand-in tailscale whose files are in the folder, or $TMP, has logged its
# serve and written serve.pid. ocnus web starts tailscale serve with & just
# before it prints its address, so the address alone does not say the serve
# has logged anything yet. Fails if it never does.
tailscale_serving() { web_waits 100 tailscale_served "${1:-$TMP}"; }
tailscale_served() { grep -q '^serve ' "$1/tailscale-calls.log" 2>/dev/null && [ -s "$1/serve.pid" ]; }

# stub_node: a stand-in for node in $TMP/bin, in the real one's place, which
# logs its arguments in $TMP/node-calls.log, says it listens on the port it
# was given, as the server does, and runs until it is killed, so that a case
# sees what ocnus web gives the server with nothing listening.
stub_node() {
  rm -f "$TMP/bin/node"
  { printf '#!/usr/bin/env bash\nT=%q\n' "$TMP"; cat <<'EOF'; } | stand_in "$TMP/bin/node"
printf '%s\n' "$*" >> "$T/node-calls.log"
port=''
while [ "$#" -gt 0 ]; do [ "$1" != --port ] || port=$2; shift; done
echo "listening 127.0.0.1 $port"
exec sleep 600
EOF
}
node_calls() { cat "$TMP/node-calls.log" 2>/dev/null; }

# start_web <arg>...: start the case's ocnus web in the background, as from a
# terminal: in a process group of its own, with Ctrl-C not ignored, which
# bash cannot undo for what it starts, so perl does, as start_suite in
# test/runner.sh does. Its output, errors included, goes to $TMP/web.out, and
# $WEB_PID is its process.
start_web() { start_web_to "$TMP/web.out" "$@"; }

# start_web_to <file> <arg>...: start_web, with the output in the file given,
# as for a second machine's ocnus web, which the environment the function is
# called with gives its own ocnus folder and tailscale. Each one started is
# in $WEB_PIDS, for web_cleanup.
start_web_to() {
  local out=$1 as_from_a_terminal='setpgrp(0, 0); $SIG{INT} = "DEFAULT"; exec @ARGV or die "$!\n"'
  shift
  perl -e "$as_from_a_terminal" "$E" web "$@" > "$out" 2>&1 &
  WEB_PID=$!
  WEB_PIDS="$WEB_PIDS $WEB_PID"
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
# leaves a process behind: each ocnus web's whole group, the one `web start`
# started, by the process its record names, which leads a session and a
# group of its own, each stand-in serve, another machine's in a folder of
# $TMP, and each server started on its own, another machine's in a folder
# of $TMP too.
web_cleanup() {
  local pid
  pid=$(jq -r '.pid // empty' "$HOME/.config/ocnus/web.json" 2>/dev/null) || pid=''
  case $pid in '' | *[!0123456789]*) ;; *) kill -9 -- "-$pid" 2>/dev/null ;; esac
  for pid in $WEB_PIDS; do kill -9 -- "-$pid" 2>/dev/null; done
  for pid in $(cat "$TMP/serve.pid" "$TMP"/*/serve.pid "$TMP/server.pid" "$TMP"/*/server.pid 2>/dev/null); do kill -9 "$pid" 2>/dev/null; done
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

# web_body_sum <port> <path>: the SHA-1 of what a GET of <path> at
# 127.0.0.1:<port> answers, byte for byte, as shasum prints it, so that an
# image is compared with its file as text is.
web_body_sum() {
  "$NODE" -e '
    const http = require("node:http");
    const { createHash } = require("node:crypto");
    const [port, path] = process.argv.slice(1);
    http.get({ host: "127.0.0.1", port: Number(port), path }, (res) => {
      const hash = createHash("sha1");
      res.on("data", (d) => hash.update(d));
      res.on("end", () => console.log(hash.digest("hex")));
    }).on("error", (e) => console.log(`error ${e.code}`));' "$@"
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

# stub_ocnus_for_web [<folder>]: a stand-in for cli/ocnus, at
# <folder>/bin/ocnus-for-web, for a server started on its own, whose files
# are in the folder given, or $TMP, as another machine's would be. It logs
# its arguments, a line each call, in ocnus-calls.log there, and again in
# ocnus-args.log, each in square brackets, so that one argument with spaces
# in it is told from several, as [task][answer][shop][ABC-3][43][my own
# words], and the caller it was run as, OCNUS_CALLER, or unset, a line
# each call, in ocnus-callers.log. It prints ocnus-says.<its first two
# arguments joined by a dash>,
# such as ocnus-says.space-ls, when there is one, and ocnus-says otherwise;
# or, while ocnus-fails.<the same> or ocnus-fails exists, prints that file on
# stderr and exits 1. While ocnus-exits.<the same> exists, it prints what it
# prints otherwise, then exits 1, as `task brief --json` does when there is
# no brief to give. While ocnus-sleeps.<the same> exists, it sleeps the
# seconds that file holds first, once it has logged its arguments, as a
# `task new` that takes its time does. Each log's line is written in one
# write, since the server runs some commands side by side, such as
# /api/card's three: a line written in two, its arguments and then its
# newline, let another call's arguments in between them, as
# [task][events][shop][ABC-3][--json][linear][read][ABC-3][--json].
stub_ocnus_for_web() {
  local dir=${1:-$TMP}
  mkdir -p "$dir/bin"
  { printf '#!/usr/bin/env bash\nT=%q\n' "$dir"; cat <<'EOF'; } | stand_in "$dir/bin/ocnus-for-web"
printf '%s\n' "$*" >> "$T/ocnus-calls.log"
printf -v args '[%s]' "$@"
printf '%s\n' "$args" >> "$T/ocnus-args.log"
printf '%s\n' "${OCNUS_CALLER-unset}" >> "$T/ocnus-callers.log"
k=${1:-}-${2:-}
[ ! -f "$T/ocnus-sleeps.$k" ] || sleep "$(cat "$T/ocnus-sleeps.$k")"
for f in "$T/ocnus-fails.$k" "$T/ocnus-fails"; do
  if [ -f "$f" ]; then cat "$f" >&2; exit 1; fi
done
if [ -f "$T/ocnus-says.$k" ]; then cat "$T/ocnus-says.$k"; else cat "$T/ocnus-says"; fi
[ ! -f "$T/ocnus-exits.$k" ] || exit 1
EOF
}
ocnus_calls() { cat "$TMP/ocnus-calls.log" 2>/dev/null; }
ocnus_args() { cat "$TMP/ocnus-args.log" 2>/dev/null; }

# What `space ls --json` gives for the spaces shop and site, which the
# stand-in ocnus prints for it, and what it prints for `task answer` and
# `task tell`.
answer_spaces() {
  printf '%s\n' '{"spaces":[{"name":"shop","folder":"/s/shop","repos":["api"]},{"name":"site","folder":"/s/site","repos":[]}],"dashboard":{"folder":"/s/dashboard"}}' \
    > "$TMP/ocnus-says.space-ls"
  printf 'Sent your answer to the agent.\n' > "$TMP/ocnus-says.task-answer"
  printf "ABC-3's agent's terminal, t4 in the tab abc-3-notes, took the message.\n" > "$TMP/ocnus-says.task-tell"
}

# start_server [<login>] [<folder> <tailnet name> <machine>]: web/server.mjs,
# started on its own on any free port, running the stand-in ocnus in the
# folder given, or $TMP (stub_ocnus_for_web), for the tailnet name and the
# machine given, or mac.example.ts.net and mac-a, and the Mac's Tailscale
# login, owner@example.com, or the one given, which may be empty. Its
# process is in server.pid in the folder, what it printed in server.out and
# server.err there, and its port in $SERVER_PORT. Fails the case, saying
# why, when it does not say it listens within 10 seconds. Not in a
# subshell: the server ends once the process that started it has, as it
# does once ocnus web has.
start_server() {
  local dir=${2:-$TMP}
  # Emptied here, not by the redirections below alone: the background child
  # empties them only once it runs, and on a busy machine the wait can run
  # first and find the last server's listening line in this folder.
  : > "$dir/server.out"
  : > "$dir/server.err"
  "$NODE" "$REPO/web/server.mjs" --port 0 --ocnus "$dir/bin/ocnus-for-web" --host "${3:-mac.example.ts.net}" --machine "${4:-mac-a}" \
    --login "${1-owner@example.com}" > "$dir/server.out" 2> "$dir/server.err" &
  echo "$!" > "$dir/server.pid"
  web_waits 100 grep -q '^listening ' "$dir/server.out" ||
    { fail "the server did not say it listens: $(cat "$dir/server.out" "$dir/server.err")"; return 1; }
  SERVER_PORT=$(sed -n 's/^listening 127\.0\.0\.1 \([0-9][0-9]*\)$/\1/p' "$dir/server.out")
  [ -n "$SERVER_PORT" ] || { fail "the server did not say where it listens: $(cat "$dir/server.out")"; return 1; }
}

# two_servers: mac-b's server, with a stand-in ocnus of its own in
# $TMP/mac-b, as another machine's, on 127.0.0.1 at $MAC_B_PORT, and beside
# it mac-a's, the case's own, whose stand-in ocnus gives mac-b at
# http://127.0.0.1:<that port>/, serving and sharing, for web machines
# --json, as the relay takes a server on the Mac; $SERVER_PORT is mac-a's.
# Fails the case, saying why, when either does not start.
two_servers() {
  stub_ocnus_for_web "$TMP/mac-b"
  start_server owner@example.com "$TMP/mac-b" mac-b.example.ts.net mac-b || return 1
  MAC_B_PORT=$SERVER_PORT
  stub_ocnus_for_web
  printf '{"machines":[{"machine":"mac-b","url":"http://127.0.0.1:%s/","serving":true,"shares":2}]}\n' "$MAC_B_PORT" \
    > "$TMP/ocnus-says.web-machines"
  start_server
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

# view_order_js <checks>: what view_js prints for the checks, with order the
# card list's order.js, as app.js imports it and gives it to view.js. It is
# imported as a copy that ends in .mjs, which every node reads as a module,
# with no warning that the repo's package.json says no type.
view_order_js() {
  local at
  cp "$ROOT/herdr/mods/card-list/order.js" "$TMP/order.mjs" || { echo "there is no herdr/mods/card-list/order.js"; return 1; }
  at=$(jq -rn --arg p "$TMP/order.mjs" '$p | @json')
  view_js "const order = await import((await import(\"node:url\")).pathToFileURL($at).href);
$1"
}

# view_host_js <checks>: what view_js prints for the checks, with cpu and
# memory the CPU and Memory mods' reading.js, as app.js imports them, served
# as /cpu.js and /memory.js, and gives them to view.js. Each is imported as
# a copy that ends in .mjs, as view_order_js imports order.js.
view_host_js() {
  local mod at
  for mod in cpu memory; do
    cp "$ROOT/herdr/mods/$mod/reading.js" "$TMP/$mod.mjs" || { echo "there is no herdr/mods/$mod/reading.js"; return 1; }
  done
  at=$(jq -rn --arg c "$TMP/cpu.mjs" --arg m "$TMP/memory.mjs" '[$c, $m] | @json')
  view_js "const [cpu, memory] = await Promise.all($at.map(async (p) => import((await import(\"node:url\")).pathToFileURL(p).href)));
$1"
}

# page_code: a copy of the page's code in $TMP/page, for a case that runs
# app.js in node, with what it imports: view.js, the card list's order.js,
# and the CPU and Memory mods' reading.js, which the server serves as
# /cpu.js and /memory.js. node reads them as the browser does, as modules,
# with no warning that the repo's package.json says no type.
page_code() {
  mkdir -p "$TMP/page"
  cp "$WEB/page/app.js" "$WEB/page/view.js" "$ROOT/herdr/mods/card-list/order.js" "$TMP/page/"
  cp "$ROOT/herdr/mods/cpu/reading.js" "$TMP/page/cpu.js"
  cp "$ROOT/herdr/mods/memory/reading.js" "$TMP/page/memory.js"
  printf '{"type": "module"}\n' > "$TMP/page/package.json"
}

# What `task log --all --json` gives for two spaces, and `task ls --all
# --json` for three: in shop, ABC-9 stuck, ABC-2 parked and asking, ABC-4
# waiting on its merge with its agent in its tab, and ABC-5 working, built
# on ABC-4; ABC-6, asking with no agent running; ABC-1, which stands on plan
# with no agent running; ABC-12 and ABC-3, which have no hand-offs; and
# ABC-0, which has merged, and is not open. ABC-3 is a parent, of ABC-4 and
# ABC-5, with one of its three slices done, and ABC-9 is one, of ABC-12,
# with none of its two done. site's hand-offs could not be read, and notes
# has no Linear team. And what `task asks --all --json` gives for the cards
# that wait: ABC-2's question, parked, ABC-4's merge, with its agent in its
# tab, and ABC-6's question, with no agent running.
CARDS_SAMPLE='
const log = { spaces: [
  { space: "shop", cards: [
    { card: "ABC-5", status: "done", stand: "build", running: true, parked: false, word: "Working", mark: "working", need: 3, for: "12m",
      agent: null, below: "ABC-4" },
    { card: "ABC-4", status: "needs-human", stand: "pr", running: true, parked: false, word: "Merge?", mark: "ready", need: 2, for: "2h 5m",
      agent: null, below: null },
    { card: "ABC-2", status: "needs-human", stand: "review", running: false, parked: true, word: "Asking", mark: "needs-human", need: 1, for: "3m",
      agent: { label: "asking", for: "40s" }, below: null },
    { card: "ABC-6", status: "needs-human", stand: "review", running: false, parked: false, word: "Asking", mark: "needs-human", need: 1, for: "1h",
      agent: null, below: null },
    { card: "ABC-9", status: "done", stand: "build", running: true, parked: false, word: "Stuck", mark: "stuck", need: 0, for: "1h",
      agent: { label: "stopped", for: "5m" }, below: null },
    { card: "ABC-1", status: "done", stand: "plan", running: false, parked: false, word: null, mark: null, need: null, for: "2d 3h",
      agent: null, below: null },
    { card: "ABC-0", status: "done", stand: null, running: false, parked: false, word: null, mark: null, need: null, for: "5d",
      agent: null, below: null } ] },
  { space: "site", error: "could not read the hand-offs <here>" } ] };
const cards = { spaces: [
  { space: "shop", statuses: [
    { name: "Todo", type: "unstarted", cards: [
      { space: "shop", id: "ABC-1", title: "Plan <it>", parent: null },
      { space: "shop", id: "ABC-12", title: "Twelve", parent: { id: "ABC-9", title: "Nine", subIssues: 2, done: 0 } }] },
    { name: "In Progress", type: "started", cards: [
      { space: "shop", id: "ABC-5", title: "Five", parent: { id: "ABC-3", title: "Three", subIssues: 3, done: 1 } },
      { space: "shop", id: "ABC-4", title: "Four", parent: { id: "ABC-3", title: "Three", subIssues: 3, done: 1 } },
      { space: "shop", id: "ABC-2", title: "Two" }, { space: "shop", id: "ABC-6", title: "Six" },
      { space: "shop", id: "ABC-9", title: "Nine" }, { space: "shop", id: "ABC-3", title: "Three" }] }] },
  { space: "site", statuses: [{ name: "Backlog", type: "backlog", cards: [{ space: "site", id: "WEB-7", title: "Dark mode" }] }] },
  { space: "notes", error: "space '"'"'notes'"'"' has no Linear team" } ] };
const asks = { spaces: [
  { space: "shop", questions: [
    { id: "21", space: "shop", card: "ABC-2", kind: "choice", step: "review", seconds: 40, text: "Which?", options: ["a", "b"],
      running: false, parked: true },
    { id: "22", space: "shop", card: "ABC-4", kind: "merge", step: "pr", seconds: 7500, text: "Merge it.", options: ["merge"],
      running: true, parked: false },
    { id: "23", space: "shop", card: "ABC-6", kind: "choice", step: "review", seconds: 3600, text: "Which?", options: ["a", "b"],
      running: false, parked: false }] },
  { space: "site", questions: [] } ] };
'

# What /api/card gives for ABC-5, and /api/brief: its hand-offs, its events
# in an unrecorded plan, a refresh, and a build under way, in which it asked
# a question and was answered, and its text, with HTML in it, from Linear.
CARD_SAMPLE='
const card = {
  log: { space: "shop", card: "ABC-5", steps: [
    { run: 1, at: "2026-12-08T10:00:00Z", clock: "10:00", step: "breakdown", status: "done", label: "breakdown done", summary: "Approved." },
    { run: 1, at: "2026-12-08T10:01:00Z", clock: "10:01", step: "start", status: "done", label: "started", summary: "Started." },
    { run: 1, at: "2026-12-08T10:05:00Z", clock: "10:05", step: "refresh", status: "done", label: "refresh done", summary: "Nothing merged." },
    { run: 1, at: "2026-12-08T10:30:00Z", clock: "10:30", step: "build", status: "needs-human", label: "build asked a question",
      summary: "Most of it.", question: "Build on <it>?" },
    { run: 1, at: "2026-12-08T10:40:00Z", clock: "10:40", step: "build", status: "answered", label: "answered", answer: "yes" }] },
  events: { space: "shop", card: "ABC-5", steps: [
    { run: 1, step: "plan", start: "2026-12-08T09:00:00Z", end: "2026-12-08T09:30:00Z", open: false, recorded: false, events: null },
    { run: 1, step: "refresh", start: "2026-12-08T10:01:00Z", end: "2026-12-08T10:05:00Z", open: false, recorded: true, events: [
      { at: "2026-12-08T10:02:00Z", clock: "10:02", kind: "command", text: "Fetch origin" }] },
    { run: 1, step: "build", start: "2026-12-08T10:05:00Z", end: "2026-12-08T10:50:00Z", open: true, recorded: true, events: [
      { at: "2026-12-08T10:10:00Z", clock: "10:10", kind: "edit", text: "web/server.mjs", files: ["web/server.mjs"], count: 1 },
      { at: "2026-12-08T10:35:00Z", clock: "10:35", kind: "test run", text: "npm test -- web: 40 passed", passed: 40, failed: 0, running: false },
      { at: "2026-12-08T10:45:00Z", clock: "10:45", kind: "commit", text: "abc1234 feat: <x>", hash: "abc1234", subject: "feat: <x>" }] }] },
  linear: { id: "ABC-5", title: "Five <b>", url: "https://linear.app/acme/issue/ABC-5", status: { name: "In Progress", type: "started" },
    type: "feat", parent: { id: "ABC-3", title: "Three" }, description: "Line one\n\n**Done when:** <x> & more",
    comments: [{ author: "Ann", createdAt: "2026-12-08T09:00:00.000Z", body: "Looks <good>" }] } };
const brief = { space: "shop", card: "ABC-5", phase: "build", at: "2026-12-08T10:41:00Z", kept: true,
  task: "Build ABC-5 <now>.", so_far: "Built the server.", now: "Running the tests." };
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
  tailscale_serving || { fail "tailscale serve was not started: $(tailscale_calls)"; web_cleanup; return; }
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
# the tailnet name, which its requests have to name, the machine's name,
# which the page shows, and the login the Mac is signed in to Tailscale with,
# as its status gives it, the one login the server shows an agent's terminal,
# which is empty when the status gives none.
case_web_runs_the_server_on_the_port_it_is_given() {
  local port args login
  web_repo || return
  stub_node
  stub_tailscale Running mac.example.ts.net.
  for port in 4317 4318; do
    : > "$TMP/node-calls.log"
    : > "$TMP/tailscale-calls.log"
    rm -f "$TMP/serve.pid"
    login=owner@example.com
    if [ "$port" = 4317 ]; then
      start_web
    else
      jq 'del(.User)' "$TMP/tailscale-status.json" > "$TMP/status.new" && mv "$TMP/status.new" "$TMP/tailscale-status.json"
      login=''
      start_web --port "$port"
    fi
    web_waits 100 web_said 'https://mac.example.ts.net/' ||
      { fail "did not print the address for $port: $(cat "$TMP/web.out")"; web_cleanup; return; }
    tailscale_serving || { fail "tailscale serve was not started for $port: $(tailscale_calls)"; web_cleanup; return; }
    [ "$(node_calls)" = "$REPO/web/server.mjs --port $port --ocnus $REPO/cli/ocnus --host mac.example.ts.net --machine mac-a --login $login" ] ||
      fail "did not start the server with port $port, its ocnus, the tailnet name, the machine's name and the login '$login': $(node_calls)"
    [ "$(grep -c '^status --json$' "$TMP/tailscale-calls.log")" = 1 ] || fail "did not read Tailscale's status once: $(tailscale_calls)"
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

# Two machines on one tailnet, each with its own ocnus folder, machine name
# and tailscale, which gives each its own name on the tailnet, each run ocnus
# web at once. Each prints its own address, both pages are served at once,
# each server gives its own machine's name at /api/machine and refuses the
# other's name in its Host, each one's /api/machines finds the other's
# page, with nothing set up, and Ctrl-C to one leaves the other's page
# served.
case_web_serves_two_machines_at_once() {
  local a b port_a port_b out
  web_repo || return
  stub_tailscale Running mac-a.example.ts.net.
  stub_tailscale Running mac-b.example.ts.net. "$TMP/b/bin/tailscale" "$TMP/b"
  machine_named mac-b "$TMP/b/ocnus"
  start_web --port 0
  a=$WEB_PID
  OCNUS_HOME=$TMP/b/ocnus PATH=$TMP/b/bin:$PATH start_web_to "$TMP/b/web.out" --port 0
  b=$WEB_PID
  web_waits 100 web_said 'https://mac-a.example.ts.net/' ||
    { fail "machine A did not print its address: $(cat "$TMP/web.out")"; web_cleanup; return; }
  web_waits 100 grep -qF 'https://mac-b.example.ts.net/' "$TMP/b/web.out" ||
    { fail "machine B did not print its address: $(cat "$TMP/b/web.out")"; web_cleanup; return; }
  ! web_said 'mac-b.example.ts.net' || fail "machine A printed machine B's address: $(cat "$TMP/web.out")"
  ! grep -qF 'mac-a.example.ts.net' "$TMP/b/web.out" || fail "machine B printed machine A's address: $(cat "$TMP/b/web.out")"
  tailscale_serving || { fail "machine A's tailscale serve was not started: $(tailscale_calls)"; web_cleanup; return; }
  tailscale_serving "$TMP/b" ||
    { fail "machine B's tailscale serve was not started: $(cat "$TMP/b/tailscale-calls.log")"; web_cleanup; return; }
  port_a=$(sed -n 's|^serve --https=443 http://127\.0\.0\.1:\([0-9][0-9]*\)$|\1|p' "$TMP/tailscale-calls.log")
  port_b=$(sed -n 's|^serve --https=443 http://127\.0\.0\.1:\([0-9][0-9]*\)$|\1|p' "$TMP/b/tailscale-calls.log")
  [ -n "$port_a" ] && [ -n "$port_b" ] && [ "$port_a" != "$port_b" ] ||
    { fail "the two did not each serve a port of their own: '$port_a' '$port_b'"; web_cleanup; return; }

  for out in "$port_a mac-a" "$port_b mac-b"; do
    [ "$(answer_status "$(web_ask GET "${out% *}" / "Host: ${out#* }.example.ts.net")")" = 200 ] ||
      fail "${out#* }'s page was not served while the other's was"
  done
  out=$(web_ask GET "$port_a" /api/machine 'X-Ocnus-Web: 1' 'Host: mac-a.example.ts.net')
  [ "$(answer_body "$out")" = '{"machine":"mac-a","shares":2}' ] || fail "machine A's server did not give its name: $out"
  out=$(web_ask GET "$port_b" /api/machine 'X-Ocnus-Web: 1' 'Host: mac-b.example.ts.net')
  [ "$(answer_body "$out")" = '{"machine":"mac-b","shares":2}' ] || fail "machine B's server did not give its name: $out"
  out=$(web_ask GET "$port_a" /api/machine 'X-Ocnus-Web: 1' 'Host: mac-b.example.ts.net')
  [ "$(answer_status "$out")" = 403 ] || fail "machine A's server answered to machine B's name: $out"
  out=$(web_ask GET "$port_b" / 'Host: mac-a.example.ts.net')
  [ "$(answer_status "$out")" = 403 ] || fail "machine B's server answered to machine A's name: $out"

  # Each finds the other's page on the tailnet, with nothing set up, through
  # its own tailscale's peers and the stand-in curl, which asks each real
  # server as tailscale serve would.
  stub_peer_curl
  tailscale_peers "$TMP" mac-b.example.ts.net.
  tailscale_peers "$TMP/b" mac-a.example.ts.net.
  peer_serves mac-a.example.ts.net "$port_a"
  peer_serves mac-b.example.ts.net "$port_b"
  out=$(web_ask GET "$port_a" /api/machines 'X-Ocnus-Web: 1' 'Host: mac-a.example.ts.net')
  [ "$(answer_body "$out")" = '{"machines":[{"machine":"mac-b","url":"https://mac-b.example.ts.net/","serving":true,"shares":2}]}' ] ||
    fail "machine A's page did not find machine B's: $out"
  out=$(web_ask GET "$port_b" /api/machines 'X-Ocnus-Web: 1' 'Host: mac-b.example.ts.net')
  [ "$(answer_body "$out")" = '{"machines":[{"machine":"mac-a","url":"https://mac-a.example.ts.net/","serving":true,"shares":2}]}' ] ||
    fail "machine B's page did not find machine A's: $out"

  WEB_PID=$a
  stop_web
  [ "$(web_ask GET "$port_a" /)" = refused ] || fail "machine A's server still answered after Ctrl-C"
  out=$(web_ask GET "$port_b" /api/machine 'X-Ocnus-Web: 1' 'Host: mac-b.example.ts.net')
  [ "$(answer_body "$out")" = '{"machine":"mac-b","shares":2}' ] || fail "machine B's page was not served once machine A's stopped: $out"
  kill -0 "$(cat "$TMP/b/serve.pid")" 2>/dev/null || fail "machine B's tailscale serve ended with machine A's"
  ! grep -q 'Stopped' "$TMP/b/web.out" || fail "machine B stopped with machine A: $(cat "$TMP/b/web.out")"
  WEB_PID=$b
  stop_web
  web_cleanup
}

# --- whether the page is serving, and stopping it -----------------------------

# web_record_file: the record ocnus web keeps of the page while it serves.
web_record_file() { printf '%s\n' "$HOME/.config/ocnus/web.json"; }

# Whether web_status_is expects the page to start at login: off, as on a
# machine where web login on never ran, or on, which a case sets once it has
# turned it on.
WEB_LOGIN_IS=off

# web_status_is <off|serving> [<port>]: `web status` alone and with --json
# say the page is off, or serving at the tailnet address from the port, and
# on a second line, or in "login", whether it starts at login, as
# WEB_LOGIN_IS says. Fails the case, saying what each said, when one does
# not.
web_status_is() {
  local out json login
  out=$("$E" web status 2>&1) || fail "web status exited non-zero: $out"
  json=$("$E" web status --json 2>&1) || fail "web status --json exited non-zero: $json"
  if [ "$WEB_LOGIN_IS" = on ]; then
    login='The page starts at each login. To turn that off, run: ocnus web login off'
  else
    login='The page does not start at login. To have it start at each login, run: ocnus web login on'
  fi
  [ "$(sed -n 2p <<< "$out")" = "$login" ] && [ "$(wc -l <<< "$out" | tr -d ' ')" = 2 ] ||
    fail "web status did not say on its second line that the page starts at login $WEB_LOGIN_IS: $out"
  out=$(sed -n 1p <<< "$out")
  if [ "$1" = off ]; then
    [ "$out" = 'ocnus web is not serving the page. To serve it, run: ocnus web' ] ||
      fail "web status did not say the page is off: $out"
    jq -e --argjson login "$([ "$WEB_LOGIN_IS" = on ] && echo true || echo false)" \
      '. == {serving: false, url: null, port: null, login: $login}' <<< "$json" >/dev/null 2>&1 ||
      fail "web status --json did not say the page is off, and starts at login $WEB_LOGIN_IS: $json"
  else
    case $out in *"serving the page at https://mac.example.ts.net/, from 127.0.0.1:$2."*'ocnus web stop'*) ;;
      *) fail "web status did not say the page serves at its address and port $2: $out" ;;
    esac
    jq -e --argjson port "$2" --argjson login "$([ "$WEB_LOGIN_IS" = on ] && echo true || echo false)" \
      '. == {serving: true, url: "https://mac.example.ts.net/", port: $port, login: $login}' <<< "$json" >/dev/null 2>&1 ||
      fail "web status --json did not say the page serves at its address and port $2, and starts at login $WEB_LOGIN_IS: $json"
  fi
}

# web_serves_on [<port>]: start_web, with the port given, and wait until it
# has printed its address and its stand-in serve has started. Fails the case
# when it does not.
web_serves_on() {
  start_web ${1:+--port "$1"}
  web_waits 100 web_said 'Serving the questions' && tailscale_serving ||
    { fail "ocnus web did not serve: $(cat "$TMP/web.out") $(tailscale_calls)"; return 1; }
}

# web status says off before ocnus web runs, and serving, with the tailnet
# address and the port, while it serves, alone and with --json. It says off
# once the page has stopped, however it stopped: after web stop, after
# Ctrl-C, after the run is killed with -9, which leaves its record behind,
# and with a record that names another process, or a process that is
# running but started at another time; and it removes each record that is
# off. A worktree's copy, which changes nothing, says off and leaves such a
# record as it is.
case_web_status_says_whether_the_page_serves() {
  local out other
  web_repo || return
  stub_node
  stub_tailscale Running mac.example.ts.net.
  web_status_is off
  [ ! -e "$(web_record_file)" ] || fail "web status wrote a record: $(cat "$(web_record_file)")"

  web_serves_on 4318 || { web_cleanup; return; }
  web_status_is serving 4318
  out=$("$E" web stop 2>&1) || fail "web stop exited non-zero: $out"
  wait "$WEB_PID" 2>/dev/null
  web_status_is off
  [ ! -e "$(web_record_file)" ] || fail "the record was left after web stop: $(cat "$(web_record_file)")"
  web_cleanup

  rm -f "$TMP/serve.pid" "$TMP/tailscale-calls.log"
  web_serves_on 4318 || { web_cleanup; return; }
  web_status_is serving 4318
  stop_web
  [ ! -e "$(web_record_file)" ] || fail "ocnus web left its record as Ctrl-C ended it: $(cat "$(web_record_file)")"
  web_status_is off
  web_cleanup

  rm -f "$TMP/serve.pid" "$TMP/tailscale-calls.log"
  web_serves_on 4318 || { web_cleanup; return; }
  kill -9 "$WEB_PID"
  web_waits 100 web_gone_or_zombie "$WEB_PID" || fail "ocnus web was still going after kill -9"
  [ -s "$(web_record_file)" ] || fail "kill -9 left no record to tell off from, so the case shows nothing"
  # Not waited for yet, the run killed with -9 is a zombie, which ps still
  # lists: it has ended all the same.
  web_status_is off
  [ ! -e "$(web_record_file)" ] || fail "the record of a run killed with -9 was left: $(cat "$(web_record_file)")"
  wait "$WEB_PID" 2>/dev/null
  web_cleanup

  sleep 600 &
  other=$!
  jq -n --argjson pid "$other" '{pid: $pid, started: "Thu Jan  1 00:00:00 2026", port: 4318, url: "https://mac.example.ts.net/"}' \
    > "$(web_record_file)"
  web_status_is off
  [ ! -e "$(web_record_file)" ] || fail "a record of a process that started at another time was left"
  jq -n --arg pid 999999 '{pid: ($pid | tonumber), started: "Thu Jan  1 00:00:00 2026", port: 4318, url: "https://mac.example.ts.net/"}' \
    > "$(web_record_file)"
  web_status_is off
  [ ! -e "$(web_record_file)" ] || fail "a record of a process that is not running was left"
  printf 'not json\n' > "$(web_record_file)"
  web_status_is off
  [ ! -e "$(web_record_file)" ] || fail "a record that cannot be read was left"
  kill -0 "$other" 2>/dev/null || fail "web status ended the process another record named"

  jq -n --argjson pid "$other" '{pid: $pid, started: "Thu Jan  1 00:00:00 2026", port: 4318, url: "https://mac.example.ts.net/"}' \
    > "$(web_record_file)"
  as_worktree
  web_status_is off
  [ -s "$(web_record_file)" ] || fail "a worktree's copy removed a record that is off"
  kill "$other" 2>/dev/null
  wait "$other" 2>/dev/null
}

# web stop ends a page started with ocnus web in a terminal as Ctrl-C would:
# the run exits 143, as a TERM ends it, and says Stopped:, its serve and its
# server end, so that the port refuses, and web stop says so too. With
# nothing serving, web stop says so, exits 0 and ends nothing, not even a
# process an old record names.
case_web_stop_ends_a_page_started_in_a_terminal() {
  local port out code other
  web_repo || return
  stub_tailscale Running mac.example.ts.net.
  web_serves_on 0 || { web_cleanup; return; }
  port=$(sed -n 's|^serve --https=443 http://127\.0\.0\.1:\([0-9][0-9]*\)$|\1|p' "$TMP/tailscale-calls.log")
  [ "$(answer_status "$(web_ask GET "$port" /)")" = 200 ] || fail "the page did not answer on 127.0.0.1:$port before web stop"
  code=0
  out=$("$E" web stop 2>&1) || code=$?
  [ "$code" = 0 ] || fail "web stop exited $code: $out"
  [ "$out" = 'Stopped: https://mac.example.ts.net/ no longer serves the page.' ] ||
    fail "web stop did not say the address serves the page no more: $out"
  web_gone_or_zombie "$WEB_PID" || fail "ocnus web was still going once web stop had ended: $(cat "$TMP/web.out")"
  wait "$WEB_PID" 2>/dev/null
  code=$?
  [ "$code" = 143 ] || fail "ocnus web exited $code after web stop, not 143, as a TERM ends it: $(cat "$TMP/web.out")"
  web_said 'Stopped: https://mac.example.ts.net/ no longer serves the page.' ||
    fail "ocnus web did not say Stopped: in its terminal: $(cat "$TMP/web.out")"
  web_gone "$(cat "$TMP/serve.pid")" || fail "tailscale serve was still going after web stop"
  [ "$(web_ask GET "$port" /)" = refused ] || fail "the server still answered after web stop"
  web_cleanup

  : > "$TMP/tailscale-calls.log"
  code=0
  out=$("$E" web stop 2>&1) || code=$?
  [ "$code" = 0 ] || fail "web stop with nothing serving exited $code: $out"
  [ "$out" = 'ocnus web is not serving the page, so there is nothing to stop.' ] ||
    fail "web stop with nothing serving did not say so: $out"
  sleep 600 &
  other=$!
  jq -n --argjson pid "$other" '{pid: $pid, started: "Thu Jan  1 00:00:00 2026", port: 4318, url: "https://mac.example.ts.net/"}' \
    > "$(web_record_file)"
  out=$("$E" web stop 2>&1) || fail "web stop with an old record exited non-zero: $out"
  [ "$out" = 'ocnus web is not serving the page, so there is nothing to stop.' ] ||
    fail "web stop with an old record did not say nothing is serving: $out"
  kill -0 "$other" 2>/dev/null || fail "web stop ended the process an old record named"
  [ -z "$(tailscale_calls)" ] || fail "web stop asked tailscale something: $(tailscale_calls)"
  kill "$other" 2>/dev/null
  wait "$other" 2>/dev/null
}

# web_gone_or_zombie <process>: it has ended, though the case has not waited
# for it yet, so that ps lists it as a zombie.
web_gone_or_zombie() {
  local stat
  stat=$(ps -o stat= -p "$1" 2>/dev/null) || return 0
  case $stat in *Z*) return 0 ;; esac
  [ -z "$stat" ]
}

# With a page serving, a second ocnus web starts no second page: it exits
# non-zero, saying the page serves and at what address, and how to stop it,
# before it asks Tailscale anything, so that tailscale was asked for its
# status and ran serve once, for the first, and the server was started
# once. The first still serves.
case_web_starts_no_second_page() {
  local code=0
  web_repo || return
  stub_node
  stub_tailscale Running mac.example.ts.net.
  web_serves_on || { web_cleanup; return; }
  "$E" web --port 4318 > "$TMP/out" 2> "$TMP/err" || code=$?
  [ "$code" != 0 ] || fail "a second ocnus web exited zero: $(cat "$TMP/out")"
  case $(cat "$TMP/err") in
    *'serving the page already, at https://mac.example.ts.net/, from 127.0.0.1:4317'*'started no second page'*'ocnus web stop'*) ;;
    *) fail "a second ocnus web did not say the page serves, and where: $(cat "$TMP/err")" ;;
  esac
  [ "$(grep -c '^serve' "$TMP/tailscale-calls.log")" = 1 ] || fail "tailscale serve ran other than once: $(tailscale_calls)"
  [ "$(grep -c '^status' "$TMP/tailscale-calls.log")" = 1 ] || fail "the second ocnus web asked tailscale: $(tailscale_calls)"
  [ "$(node_calls | wc -l | tr -d ' ')" = 1 ] || fail "the server was started other than once: $(node_calls)"
  web_status_is serving 4317
  stop_web
  web_cleanup
}

# --- serving the page in the background --------------------------------------

# web_started_by <file>: the process `web start` started, from what it said
# in the file when it could not serve, added to $WEB_PIDS for web_cleanup.
web_started_by() {
  local pid
  pid=$(sed -n 's/.*started ocnus web, process \([0-9][0-9]*\),.*/\1/p' "$1" | head -n 1)
  [ -z "$pid" ] || WEB_PIDS="$WEB_PIDS $pid"
  printf '%s\n' "$pid"
}

# web_group_of <process>: the processes still in the group it leads, a line
# each.
web_group_of() { ps -axo pid=,pgid=,stat= | awk -v g="$1" '$2 == g && $3 !~ /Z/ { print $1 }'; }

# web start, run as from a terminal, in a process group of its own, and
# captured with $(…), which returns only once nothing holds the pipe it
# reads, returns once the page serves, exits 0 and prints the tailnet
# address. The page keeps serving with no terminal held: its run leads a
# session and a group of its own, so that once the group web start ran in
# has had HUP, as a terminal that closes sends it, and been killed, the page
# still answers on 127.0.0.1, the stand-in serve still runs, and web status
# says serving. No launchd agent was asked for or written, so it does not
# start with the Mac. Its output is in web.log. web stop ends it, its serve
# and its server.
case_web_start_serves_in_the_background() {
  local out code pid port pgid
  web_repo || return
  stub_tailscale Running mac.example.ts.net.
  (
    out=$(perl -e 'setpgrp(0, 0); open(my $f, ">", shift) or die "$!\n"; print $f "$$\n"; close $f; exec @ARGV or die "$!\n"' \
      "$TMP/start.pgid" "$E" web start --port 0 2>&1) && code=0 || code=$?
    printf '%s' "$out" > "$TMP/start.out"
    printf '%s\n' "$code" > "$TMP/start.code"
  ) &
  web_waits 300 test -s "$TMP/start.code" ||
    { fail "web start had not returned 30s later, so what it started holds its pipe: $(cat "$HOME/.config/ocnus/web.log" 2>/dev/null)"; web_cleanup; return; }
  out=$(cat "$TMP/start.out")
  [ "$(cat "$TMP/start.code")" = 0 ] || { fail "web start exited $(cat "$TMP/start.code"): $out"; web_cleanup; return; }
  case $out in *'Serving the questions'*'at https://mac.example.ts.net/,'*'in the background'*'ocnus web stop stops it'*) ;;
    *) fail "web start did not print the tailnet address: $out" ;;
  esac
  pid=$(jq -r '.pid' "$(web_record_file)" 2>/dev/null) || pid=''
  port=$(jq -r '.port' "$(web_record_file)" 2>/dev/null) || port=''
  [ -n "$pid" ] && [ -n "$port" ] && [ "$port" != 0 ] ||
    { fail "web start left no record of the page: $(cat "$(web_record_file)" 2>/dev/null)"; web_cleanup; return; }
  WEB_PIDS="$WEB_PIDS $pid"
  case $out in *"from 127.0.0.1:$port,"*) ;; *) fail "web start did not say the port it serves from, $port: $out" ;; esac
  pgid=$(cat "$TMP/start.pgid")
  [ "$(ps -o pgid= -p "$pid" | tr -d ' ')" = "$pid" ] || fail "the page's run does not lead a group of its own"
  kill -HUP -- "-$pgid" 2>/dev/null
  kill -9 -- "-$pgid" 2>/dev/null
  wait 2>/dev/null
  sleep 0.5
  [ "$(answer_status "$(web_ask GET "$port" /)")" = 200 ] ||
    fail "the page did not answer on 127.0.0.1:$port once web start's group was gone: $(cat "$HOME/.config/ocnus/web.log")"
  ! web_gone "$(cat "$TMP/serve.pid")" || fail "tailscale serve ended with web start's group"
  web_status_is serving "$port"
  [ -z "$(launchctl_calls)" ] || fail "web start asked launchctl: $(launchctl_calls)"
  [ -z "$(ls -A "$HOME/Library/LaunchAgents" 2>/dev/null)" ] ||
    fail "web start wrote a launch agent: $(ls -A "$HOME/Library/LaunchAgents")"
  grep -q 'Serving the questions' "$HOME/.config/ocnus/web.log" ||
    fail "the run's output was not in web.log: $(cat "$HOME/.config/ocnus/web.log")"

  out=$("$E" web stop 2>&1) || fail "web stop exited non-zero: $out"
  web_waits 100 web_gone "$pid" || fail "the page's run was still going after web stop"
  web_gone "$(cat "$TMP/serve.pid")" || fail "tailscale serve was still going after web stop"
  [ "$(web_ask GET "$port" /)" = refused ] || fail "the server still answered after web stop"
  web_status_is off
  web_cleanup
}

# When the page cannot serve, web start says why and exits 1: with no name
# for the machine, and with Tailscale stopped, before it starts anything;
# and with Tailscale's serve failing, as with a serve already on port 443,
# with what Tailscale said, once the run it started has ended. Each time it
# leaves no record, and no process of what it started.
case_web_start_says_why_it_cannot_serve() {
  local code pid
  web_repo || return
  stub_node
  stub_tailscale Running mac.example.ts.net.
  rm -f "$HOME/.config/ocnus/machine"
  code=0
  "$E" web start > "$TMP/out" 2> "$TMP/err" || code=$?
  [ "$code" = 1 ] || fail "web start exited $code with no name for the machine"
  case $(cat "$TMP/err") in *'this machine has no name yet'*'Run ocnus install'*) ;;
    *) fail "web start did not say the machine has no name: $(cat "$TMP/err")" ;;
  esac
  [ -z "$(tailscale_calls)" ] || fail "web start asked tailscale with no name for the machine: $(tailscale_calls)"
  machine_named mac-a

  stub_tailscale Stopped
  code=0
  "$E" web start > "$TMP/out" 2> "$TMP/err" || code=$?
  [ "$code" = 1 ] || fail "web start exited $code with Tailscale stopped"
  case $(cat "$TMP/err") in *'Tailscale is not running'*) ;;
    *) fail "web start did not say Tailscale is not running: $(cat "$TMP/err")" ;;
  esac
  [ "$(tailscale_calls)" = 'status --json' ] || fail "with Tailscale stopped, web start asked more than its status: $(tailscale_calls)"
  [ -z "$(node_calls)" ] || fail "web start started the server before it could serve: $(node_calls)"
  [ ! -e "$HOME/.config/ocnus/web.log" ] || fail "web start started a run before it could serve: $(cat "$HOME/.config/ocnus/web.log")"

  stub_tailscale Running mac.example.ts.net.
  printf 'listener already exists for port 443\n' > "$TMP/serve-fails"
  code=0
  "$E" web start > "$TMP/out" 2> "$TMP/err" || code=$?
  pid=$(web_started_by "$TMP/err")
  [ "$code" = 1 ] || fail "web start exited $code with Tailscale's serve failing: $(cat "$TMP/out")"
  case $(cat "$TMP/err") in *'listener already exists for port 443'*'tailscale serve ended'*'nothing is served'*) ;;
    *) fail "web start did not say what Tailscale said: $(cat "$TMP/err")" ;;
  esac
  [ -n "$pid" ] || fail "web start did not name the run it started: $(cat "$TMP/err")"
  [ -z "$(cat "$TMP/out")" ] || fail "web start printed on stdout though nothing serves: $(cat "$TMP/out")"
  [ -n "$pid" ] && web_waits 50 web_gone "$pid" || fail "the run web start started was still going"
  [ -z "$pid" ] || web_waits 50 test -z "$(web_group_of "$pid")" ||
    fail "processes of the run web start started were left: $(web_group_of "$pid")"
  [ ! -e "$(web_record_file)" ] || fail "web start left a record: $(cat "$(web_record_file)")"
  web_cleanup
}

# With a page serving, started by web start, and again with one started in a
# terminal, web start starts no second page: it says that the page is
# serving and at what address, and exits 0, so that tailscale ran serve
# once, and the server was started once, for each.
case_web_start_starts_no_second_page() {
  local out code pid want
  web_repo || return
  stub_node
  stub_tailscale Running mac.example.ts.net.
  want='ocnus web is serving the page already, at https://mac.example.ts.net/, from 127.0.0.1:4317, so it started no second page. To stop it, run: ocnus web stop'
  out=$("$E" web start 2>&1) || { fail "web start exited non-zero: $out"; web_cleanup; return; }
  pid=$(jq -r '.pid' "$(web_record_file)")
  WEB_PIDS="$WEB_PIDS $pid"
  code=0
  out=$("$E" web start --port 4318 2>&1) || code=$?
  [ "$code" = 0 ] || fail "a second web start exited $code: $out"
  [ "$out" = "$want" ] || fail "a second web start did not say the page serves, and where: $out"
  [ "$(grep -c '^serve' "$TMP/tailscale-calls.log")" = 1 ] || fail "tailscale serve ran other than once: $(tailscale_calls)"
  [ "$(node_calls | wc -l | tr -d ' ')" = 1 ] || fail "the server was started other than once: $(node_calls)"
  "$E" web stop > /dev/null 2>&1 || fail "web stop exited non-zero"
  web_waits 100 web_gone "$pid" || fail "the page's run was still going after web stop"

  rm -f "$TMP/serve.pid" "$TMP/node-calls.log"
  : > "$TMP/tailscale-calls.log"
  web_serves_on || { web_cleanup; return; }
  code=0
  out=$("$E" web start 2>&1) || code=$?
  [ "$code" = 0 ] || fail "web start, with a page started in a terminal, exited $code: $out"
  [ "$out" = "$want" ] || fail "web start, with a page started in a terminal, did not say the page serves, and where: $out"
  [ "$(grep -c '^serve' "$TMP/tailscale-calls.log")" = 1 ] || fail "tailscale serve ran other than once: $(tailscale_calls)"
  [ "$(node_calls | wc -l | tr -d ' ')" = 1 ] || fail "the server was started other than once: $(node_calls)"
  web_status_is serving 4317
  stop_web
  web_cleanup
}

# --- starting the page at login ------------------------------------------------

# The label of the launchd agent web login on writes, which the helpers of
# test/helpers/launchd.sh read.
LAUNCHD_LABEL=com.johngaynor.ocnus.web

# web_login_log: the file launchd gives the agent's output.
web_login_log() { printf '%s\n' "$HOME/.config/ocnus/web-login.log"; }

# web_bootstraps: how many times launchctl has been asked to load an agent.
web_bootstraps() {
  local n=''
  n=$(grep -c '^bootstrap ' "$TMP/launchctl-calls.log" 2>/dev/null) || true
  printf '%s\n' "${n:-0}"
}

# web_login_loaded <bootstraps> <process>: launchctl has been asked to load
# an agent more than <bootstraps> times, and has loaded the page's, or the
# process, web login on, has ended.
web_login_loaded() {
  web_gone "$2" && return 0
  [ "$(web_bootstraps)" -gt "$1" ] && [ -f "$TMP/launchctl-print.$LAUNCHD_LABEL" ]
}

# web_login_on: run `web login on` in the background, as from a terminal,
# and play launchd's part: once it has loaded the agent, run the agent's
# command as launchd runs one with RunAtLoad, at once, with
# web_at_login_runs, in the background, since a run that waits for Tailscale
# does not end. Then wait for web login on to end, with what it printed in
# $TMP/login.out and its exit code in $code. Fails the case when it has not
# ended 40s later.
web_login_on() {
  local pid before
  before=$(web_bootstraps)
  "$E" web login on > "$TMP/login.out" 2>&1 &
  pid=$!
  web_waits 100 web_login_loaded "$before" "$pid" || true
  if [ "$(web_bootstraps)" -gt "$before" ] && [ -f "$TMP/launchctl-print.$LAUNCHD_LABEL" ]; then
    web_at_login_runs
  fi
  web_waits 400 web_gone "$pid" || { fail "web login on had not ended 40s later: $(cat "$TMP/login.out")"; kill "$pid" 2>/dev/null; }
  code=0
  wait "$pid" 2>/dev/null || code=$?
}

# The run web_at_login_runs started last.
WEB_AT_LOGIN_RUN=''

# web_at_login_runs: run the agent's command as launchd runs it at a login,
# with launchd_run, in the background, and in a process group of its own, as
# launchd runs each agent, so that web_at_login_ends, and web_cleanup, end a
# run that waits for Tailscale, and the sleep it waits in, as booting the
# agent out would. Its process is $WEB_AT_LOGIN_RUN, and is in $WEB_PIDS.
web_at_login_runs() {
  perl -e 'setpgrp(0, 0); exec @ARGV or die "$!\n"' "$BASH" -c \
    "$(declare -f launchd_run launchd_plist launchd_value launchd_env launchd_argv)
LAUNCHD_LABEL=$LAUNCHD_LABEL
launchd_run" &
  WEB_AT_LOGIN_RUN=$!
  WEB_PIDS="$WEB_PIDS $WEB_AT_LOGIN_RUN"
}

# web_at_login_ends: end the run web_at_login_runs started last, and all of
# its group, as booting the agent out would, and wait for it.
web_at_login_ends() {
  kill -9 -- "-$WEB_AT_LOGIN_RUN" 2>/dev/null || true
  web_waits 50 web_gone "$WEB_AT_LOGIN_RUN" || fail "the run at login was still going once it was killed"
  wait "$WEB_AT_LOGIN_RUN" 2>/dev/null || true
}

# web_login_since <bytes>: what web-login.log holds past its first <bytes>,
# what the runs since then wrote.
web_login_since() { tail -c +"$(($1 + 1))" "$(web_login_log)" 2>/dev/null || true; }

# web_login_size: how many bytes web-login.log holds, 0 with none.
web_login_size() {
  local n=0
  [ ! -f "$(web_login_log)" ] || n=$(wc -c < "$(web_login_log)" | tr -d ' ')
  printf '%s\n' "$n"
}

# web_login_has <bytes> <text>: what the runs wrote in web-login.log past its
# first <bytes> has the text.
web_login_has() {
  local said
  said=$(web_login_since "$1")
  grep -qF -- "$2" <<< "$said"
}

# web_login_exit <bytes>: the exit code the line that ends a run gives, of
# the lines written in web-login.log past its first <bytes>, or nothing
# while no run has ended there.
web_login_exit() {
  local said
  said=$(web_login_since "$1")
  sed -n 's/^.*  ocnus web start --at-login: ended, exit \([0-9][0-9]*\)$/\1/p' <<< "$said" | tail -n 1
}
web_login_ended() { [ -n "$(web_login_exit "$1")" ]; }

# stub_sleep_short: a stand-in for sleep in $TMP/bin, on the PATH that the
# agent's plist gives the run at login, which logs each sleep of 5 seconds,
# the run's wait between two reads of Tailscale's state, in
# $TMP/sleep-calls.log, a line each, and sleeps a fifth of a second for it,
# so that a case sees each check without waiting 5 seconds for it. Any other
# sleep is the real one's.
stub_sleep_short() {
  { printf '#!/usr/bin/env bash\nT=%q\n' "$TMP"; cat <<'EOF'; } | stand_in "$TMP/bin/sleep"
if [ "$*" = 5 ]; then
  echo 5 >> "$T/sleep-calls.log"
  exec /bin/sleep 0.2
fi
exec /bin/sleep "$@"
EOF
}

# web_checks: how many times the run at login has waited between two reads
# of Tailscale's state, as stub_sleep_short logs them.
web_checks() {
  local n=''
  n=$(grep -c '' "$TMP/sleep-calls.log" 2>/dev/null) || true
  printf '%s\n' "${n:-0}"
}
web_checked() { [ "$(web_checks)" -ge "$1" ]; }

# web login on writes the launchd agent that starts the page at each login,
# and loads it into the user's own domain. launchd runs it once it is
# loaded, as at each login, and never again until the next one, since it has
# no KeepAlive and no StartInterval, and ends nothing the run started once
# the run exits (AbandonProcessGroup). It runs `ocnus web start --at-login`
# through sh, naming its own plist and service, so that it can remove
# itself, with the PATH web login on ran with, and its output in
# web-login.log. Run as launchd runs it, it writes a dated line there, and
# serves the page at the tailnet address, as an ordinary page started in the
# background: web login on prints the address, and web status says serving,
# and that the page starts at login. web stop ends it, and nothing starts it
# again until web start does. Once the ocnus it names is gone, its command
# removes its plist and boots it out of launchd.
case_web_login_on_serves_the_page_at_each_login() {
  local plist log out code pid want
  web_repo || return
  stub_node
  stub_tailscale Running mac.example.ts.net.
  plist=$(launchd_plist)
  log=$(web_login_log)
  web_login_on
  out=$(cat "$TMP/login.out")
  [ "$code" = 0 ] || { fail "web login on exited $code: $out $(cat "$log" 2>/dev/null)"; web_cleanup; return; }
  [ -f "$plist" ] || { fail "web login on wrote no launchd agent: $out"; web_cleanup; return; }
  launchd_lint "web login on"
  [ "$(launchd_value Label)" = "$LAUNCHD_LABEL" ] || fail "the agent's label is '$(launchd_value Label)'"
  [ "$(grep -A1 -F '<key>RunAtLoad</key>' "$plist" | tail -n 1 | tr -d '[:space:]')" = '<true/>' ] ||
    fail "launchd does not run it once loaded: $(cat "$plist")"
  [ "$(grep -A1 -F '<key>AbandonProcessGroup</key>' "$plist" | tail -n 1 | tr -d '[:space:]')" = '<true/>' ] ||
    fail "launchd would end what the run started once it exits: $(cat "$plist")"
  ! grep -qE '<key>(KeepAlive|StartInterval)</key>' "$plist" ||
    fail "launchd would run it again, not once a login: $(cat "$plist")"
  [ "$(launchd_env PATH)" = "$PATH" ] || fail "the agent's PATH is '$(launchd_env PATH)', not web login on's: $PATH"
  [ -z "$(launchd_env OCNUS_HOME)" ] || fail "gave the agent an OCNUS_HOME that was not set: $(launchd_env OCNUS_HOME)"
  [ "$(launchd_value StandardOutPath)" = "$log" ] && [ "$(launchd_value StandardErrorPath)" = "$log" ] ||
    fail "the agent's output does not go to $log: $(cat "$plist")"
  want="/bin/sh
-c
$(launchd_argv | sed -n 3p)
$REPO/cli/ocnus
$plist
$(launchd_service)"
  [ "$(launchd_argv)" = "$want" ] || fail "the agent does not run sh with ocnus, its plist and its service: $(launchd_argv)"
  case $(launchd_argv | sed -n 3p) in
    *'exec "$0" web start --at-login'*) ;;
    *) fail "the agent does not run web start --at-login: $(launchd_argv | sed -n 3p)" ;;
  esac
  [ "$(launchctl_calls)" = "print $(launchd_service)
bootstrap gui/$(id -u) $plist" ] || fail "did not load the agent into the user's domain: $(launchctl_calls)"
  case $out in *'Serving the questions'*'at https://mac.example.ts.net/,'*'in the background'*) ;;
    *) fail "web login on did not print the tailnet address: $out" ;;
  esac
  case $out in *"The page starts at each login, with the output of each start in $log. To turn that off, run: ocnus web login off"*) ;;
    *) fail "web login on did not say the page starts at each login: $out" ;;
  esac
  grep -qE '^[0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2}:[0-9]{2} [-+][0-9]{4}  ocnus web start --at-login: starting the page at login$' "$log" ||
    fail "the run wrote no dated line in web-login.log: $(cat "$log")"
  grep -q 'Serving the questions' "$log" || fail "the run's output was not in web-login.log: $(cat "$log")"
  pid=$(jq -r '.pid // empty' "$(web_record_file)" 2>/dev/null) || pid=''
  [ -n "$pid" ] || { fail "the run left no record of the page"; web_cleanup; return; }
  WEB_PIDS="$WEB_PIDS $pid"
  [ "$(ps -o pgid= -p "$pid" | tr -d ' ')" = "$pid" ] || fail "the page's run does not lead a group of its own"
  WEB_LOGIN_IS=on
  web_status_is serving 4317

  # web stop ends it, and it stays off: nothing runs the agent again.
  : > "$TMP/launchctl-calls.log"
  out=$("$E" web stop 2>&1) || fail "web stop exited non-zero: $out"
  web_waits 100 web_gone "$pid" || fail "the page's run was still going after web stop"
  web_status_is off
  [ -z "$(launchctl_calls)" ] || fail "web stop asked launchctl: $(launchctl_calls)"
  [ -f "$plist" ] || fail "web stop removed the agent, so the page does not start at the next login"
  out=$("$E" web start 2>&1) || fail "web start exited non-zero once the page was stopped: $out"
  pid=$(jq -r '.pid // empty' "$(web_record_file)" 2>/dev/null) || pid=''
  WEB_PIDS="$WEB_PIDS $pid"
  web_status_is serving 4317
  "$E" web stop >/dev/null 2>&1 || fail "the second web stop exited non-zero"
  [ -z "$pid" ] || web_waits 100 web_gone "$pid" || fail "the page's run was still going after the second web stop"
  web_cleanup

  rm "$REPO/cli/ocnus"
  out=$(launchd_run) || fail "the agent's command exited non-zero with ocnus gone: $out $(cat "$log")"
  [ ! -e "$plist" ] || fail "the agent left its plist with ocnus gone"
  [ "$(launchctl_calls)" = "bootout $(launchd_service)" ] || fail "the agent did not boot itself out: $(launchctl_calls)"
}

# web login off boots the page's launchd agent out of launchd and removes
# its plist, so that nothing starts the page at the next login, and leaves a
# page that serves as it is, and the agent that wakes ocnus's watch on the
# merges loaded. Run again, with nothing left to turn off, it says so and
# exits 0.
case_web_login_off_leaves_nothing_to_start() {
  local plist out code pid
  web_repo || return
  stub_node
  stub_tailscale Running mac.example.ts.net.
  plist=$(launchd_plist)
  : > "$TMP/launchctl-print"
  web_login_on
  [ "$code" = 0 ] || { fail "web login on exited $code: $(cat "$TMP/login.out")"; web_cleanup; return; }
  pid=$(jq -r '.pid // empty' "$(web_record_file)" 2>/dev/null) || pid=''
  WEB_PIDS="$WEB_PIDS $pid"
  : > "$TMP/launchctl-calls.log"
  out=$("$E" web login off 2>&1) || fail "web login off exited non-zero: $out"
  [ "$(launchctl_calls)" = "bootout $(launchd_service)" ] || fail "did not boot the agent out, and only that: $(launchctl_calls)"
  [ ! -f "$TMP/launchctl-print.$LAUNCHD_LABEL" ] || fail "the page's agent is still loaded"
  [ ! -e "$plist" ] || fail "the page's agent's plist is left, so it starts at the next login"
  [ -f "$TMP/launchctl-print" ] || fail "web login off booted out the agent that wakes ocnus's watch on the merges"
  case $out in *"booted out $(launchd_service)"*"removed  $plist"*'The page no longer starts at login.'*'ocnus web stop'*) ;;
    *) fail "web login off did not say it booted out the agent, removed its plist, and left the page serving: $out" ;;
  esac
  web_status_is serving 4317

  : > "$TMP/launchctl-calls.log"
  out=$("$E" web login off 2>&1) || fail "a second web login off exited non-zero: $out"
  case $out in *"no launchd agent at $plist"*'The page no longer starts at login.'*) ;;
    *) fail "a second web login off did not say there was nothing to turn off: $out" ;;
  esac
  case $out in *'booted out'*) fail "a second web login off said it booted something out: $out" ;; esac
  "$E" web stop >/dev/null 2>&1 || fail "web stop exited non-zero"
  [ -z "$pid" ] || web_waits 100 web_gone "$pid" || fail "the page's run was still going after web stop"
  web_cleanup
}

# web login on refuses, writing no agent and asking launchctl and Tailscale
# nothing, when a wait cannot fix what is missing: a name for the machine,
# or launchctl, with no launchd to start the page. When launchctl refuses to
# load the agent, it removes the plist it wrote and says why. With Tailscale
# stopped, which a wait can fix, the run of web start waits for it, and web
# login on says so and exits 0, with the agent kept and the run left
# waiting. When the page cannot serve now, as with Tailscale's serve
# failing, the agent stays, and web login on exits 1 with what the run of
# web start said, and that the page starts at login all the same.
case_web_login_on_refuses_what_a_wait_cannot_fix() {
  local plist out code
  web_repo || return
  stub_node
  stub_tailscale Running mac.example.ts.net.
  plist=$(launchd_plist)
  rm -f "$HOME/.config/ocnus/machine"
  code=0
  "$E" web login on > "$TMP/out" 2> "$TMP/err" || code=$?
  [ "$code" = 1 ] || fail "web login on exited $code with no name for the machine"
  case $(cat "$TMP/err") in *'this machine has no name yet'*'starting the page at login was not turned on'*'then run ocnus web login on again'*) ;;
    *) fail "web login on did not say the machine has no name: $(cat "$TMP/err")" ;;
  esac
  [ ! -e "$plist" ] || fail "web login on wrote the agent with no name for the machine"
  [ -z "$(launchctl_calls)" ] || fail "web login on asked launchctl with no name for the machine: $(launchctl_calls)"
  [ -z "$(tailscale_calls)" ] || fail "web login on asked tailscale with no name for the machine: $(tailscale_calls)"
  machine_named mac-a

  : > "$TMP/launchctl-fails"
  code=0
  "$E" web login on > "$TMP/out" 2> "$TMP/err" || code=$?
  [ "$code" = 1 ] || fail "web login on exited $code with launchctl refusing to load the agent"
  case $(cat "$TMP/err") in *"launchctl could not load $plist (Bootstrap failed: 5: Input/output error)"*'starting the page at login was not turned on'*) ;;
    *) fail "web login on did not say launchctl refused: $(cat "$TMP/err")" ;;
  esac
  [ ! -e "$plist" ] || fail "web login on left a plist launchctl refused, which launchd loads at the next login"
  rm -f "$TMP/launchctl-fails"

  stub_tailscale Stopped
  web_login_on
  out=$(cat "$TMP/login.out")
  [ "$code" = 0 ] || fail "web login on exited $code with Tailscale stopped: $out"
  case $out in *'The page does not serve yet: it waits for Tailscale to connect, as its state is Stopped, and starts once Tailscale has.'*'The page starts at each login'*) ;;
    *) fail "web login on did not say the page waits for Tailscale, and starts at each login: $out" ;;
  esac
  case $out in *'Tailscale is not running'*) fail "web login on said what a start that gives up says: $out" ;; esac
  ! web_gone "$WEB_AT_LOGIN_RUN" || fail "the run at login ended rather than wait for Tailscale: $(cat "$(web_login_log)")"
  [ -f "$plist" ] || fail "web login on removed the agent though only Tailscale was not running"
  WEB_LOGIN_IS=on
  web_status_is off
  web_at_login_ends
  "$E" web login off >/dev/null 2>&1 || fail "web login off exited non-zero"
  WEB_LOGIN_IS=off

  tailscale_state Running mac.example.ts.net.
  printf 'listener already exists for port 443\n' > "$TMP/serve-fails"
  web_login_on
  out=$(cat "$TMP/login.out")
  [ "$code" = 1 ] || fail "web login on exited $code with Tailscale's serve failing: $out"
  case $out in *'listener already exists for port 443'*"the page starts at each login all the same, but it did not serve now"*) ;;
    *) fail "web login on did not say what web start said, and that the page starts at login all the same: $out" ;;
  esac
  [ -f "$plist" ] || fail "web login on removed the agent though only Tailscale's serve failed"
  rm -f "$TMP/serve-fails"
  "$E" web login off >/dev/null 2>&1 || fail "web login off exited non-zero"

  : > "$TMP/launchctl-calls.log"
  hide_cmd launchctl
  code=0
  "$E" web login on > "$TMP/out" 2> "$TMP/err" || code=$?
  [ "$code" = 1 ] || fail "web login on exited $code with no launchctl"
  case $(cat "$TMP/err") in *'launchctl is not on this machine'*'starting the page at login was not turned on'*) ;;
    *) fail "web login on did not say there is no launchctl: $(cat "$TMP/err")" ;;
  esac
  [ ! -e "$plist" ] || fail "web login on wrote the agent with no launchctl"
  [ -z "$(launchctl_calls)" ] || fail "called a launchctl that is not there: $(launchctl_calls)"
  web_cleanup
}

# The run launchd starts at login, `web start --at-login`, waits for
# Tailscale to connect rather than giving up, as after a power cut that took
# the router down with the Mac. At a login with Tailscale's daemon not
# answering yet, then Starting, it serves nothing and asks for no serve: it
# reads Tailscale's state every 5 seconds, and writes a dated line in
# web-login.log as it begins to wait, and again as the state changes. Once
# Tailscale is Running, the page serves within one more check, as an
# ordinary page in the background, with no one at the Mac. A page started
# with web start while the run waits ends the wait, with nothing more
# started. With no name for the machine, or no node, which no wait fixes,
# the run ends at once, saying why, and asks Tailscale nothing.
case_web_start_at_login_waits_for_tailscale() {
  local from=0 n=0 pid='' row='' what='' want='' said=''
  web_repo || return
  # node only in $TMP/bin, so that taking it away there takes it away from
  # the PATH the agent's plist gives the run.
  hide_cmd node
  stub_node
  stub_sleep_short
  stub_tailscale Running mac.example.ts.net.
  web_login_on
  [ "$code" = 0 ] || { fail "web login on exited $code: $(cat "$TMP/login.out")"; web_cleanup; return; }
  pid=$(jq -r '.pid // empty' "$(web_record_file)" 2>/dev/null) || pid=''
  WEB_PIDS="$WEB_PIDS $pid"
  "$E" web stop >/dev/null 2>&1 || fail "web stop exited non-zero"
  [ -z "$pid" ] || web_waits 100 web_gone "$pid" || fail "the page's run was still going after web stop"
  WEB_LOGIN_IS=on

  # The next login, with Tailscale's daemon not answering yet, then Starting.
  tailscale_state -
  rm -f "$TMP/tailscale-calls.log" "$TMP/node-calls.log" "$TMP/sleep-calls.log"
  from=$(web_login_size)
  web_at_login_runs
  web_waits 100 web_login_has "$from" 'waiting for Tailscale to connect, as '"$TMP/bin/tailscale"' status --json gave no state' ||
    { fail "the run did not say it waits for Tailscale's daemon: $(web_login_since "$from")"; web_cleanup; return; }
  web_waits 100 web_checked 2 || fail "the run did not read Tailscale's state again: $(tailscale_calls)"
  tailscale_state Starting
  web_waits 100 web_login_has "$from" 'waiting for Tailscale to connect, as its state is Starting' ||
    fail "the run did not say Tailscale is Starting: $(web_login_since "$from")"
  web_waits 100 web_checked "$(($(web_checks) + 2))" || fail "the run did not read Tailscale's state again once it was Starting"
  ! web_gone "$WEB_AT_LOGIN_RUN" || fail "the run ended before Tailscale connected: $(web_login_since "$from")"
  [ -z "$(grep -vx 'status --json' "$TMP/tailscale-calls.log")" ] ||
    fail "the run asked tailscale more than its status before it connected: $(tailscale_calls)"
  [ -z "$(node_calls)" ] || fail "the run started the server before Tailscale connected: $(node_calls)"
  ! web_login_ended "$from" || fail "the run ended before Tailscale connected: $(web_login_since "$from")"
  web_status_is off

  # Tailscale connects: the page serves within one more check.
  n=$(web_checks)
  tailscale_state Running mac.example.ts.net.
  web_waits 150 web_login_ended "$from" ||
    { fail "the run had not ended 15s after Tailscale connected: $(web_login_since "$from")"; web_cleanup; return; }
  [ "$(web_login_exit "$from")" = 0 ] || fail "the run exited $(web_login_exit "$from") once Tailscale connected: $(web_login_since "$from")"
  [ "$(web_checks)" -le $((n + 1)) ] || fail "the run waited $(($(web_checks) - n)) checks once Tailscale was Running, not one at most"
  said=$(web_login_since "$from")
  case $said in *'Tailscale is connected, so starting the page'*'Serving the questions'*'at https://mac.example.ts.net/,'*) ;;
    *) fail "the run did not say Tailscale connected, then serve the page at the tailnet address: $said" ;;
  esac
  pid=$(jq -r '.pid // empty' "$(web_record_file)" 2>/dev/null) || pid=''
  WEB_PIDS="$WEB_PIDS $pid"
  [ "$(grep -c '^serve' "$TMP/tailscale-calls.log")" = 1 ] || fail "tailscale serve ran other than once: $(tailscale_calls)"
  web_status_is serving 4317
  "$E" web stop >/dev/null 2>&1 || fail "web stop exited non-zero"
  [ -z "$pid" ] || web_waits 100 web_gone "$pid" || fail "the page's run was still going after web stop"

  # A page started with web start while the run waits ends the wait: here
  # with its own tailscale, connected, while the run's is stopped.
  tailscale_state Stopped
  stub_tailscale Running mac.example.ts.net. "$TMP/b/bin/tailscale" "$TMP/b"
  rm -f "$TMP/tailscale-calls.log" "$TMP/node-calls.log"
  from=$(web_login_size)
  web_at_login_runs
  web_waits 100 web_login_has "$from" 'waiting for Tailscale to connect, as its state is Stopped' ||
    { fail "the run did not say it waits for Tailscale: $(web_login_since "$from")"; web_cleanup; return; }
  PATH="$TMP/b/bin:$PATH" "$E" web start > "$TMP/out" 2>&1 || fail "web start exited non-zero: $(cat "$TMP/out")"
  pid=$(jq -r '.pid // empty' "$(web_record_file)" 2>/dev/null) || pid=''
  WEB_PIDS="$WEB_PIDS $pid"
  web_waits 100 web_login_ended "$from" ||
    { fail "the run had not ended 10s after web start served the page: $(web_login_since "$from")"; web_cleanup; return; }
  [ "$(web_login_exit "$from")" = 0 ] || fail "the run exited $(web_login_exit "$from") once a page served: $(web_login_since "$from")"
  case $(web_login_since "$from") in *'serving the page already'*'so it started no second page'*) ;;
    *) fail "the run did not say a page serves already: $(web_login_since "$from")" ;;
  esac
  [ "$(grep -c '' "$TMP/node-calls.log")" = 1 ] || fail "the server was started other than once, by web start: $(node_calls)"
  [ -z "$(grep -vx 'status --json' "$TMP/tailscale-calls.log")" ] || fail "the run asked its tailscale more than its status: $(tailscale_calls)"
  [ "$(grep -c '^serve' "$TMP/b/tailscale-calls.log")" = 1 ] || fail "tailscale serve ran other than once: $(cat "$TMP/b/tailscale-calls.log")"
  "$E" web stop >/dev/null 2>&1 || fail "web stop exited non-zero"
  [ -z "$pid" ] || web_waits 100 web_gone "$pid" || fail "the page's run was still going after web stop"

  # What no wait fixes ends the run at once, saying why.
  for row in 'machine|this machine has no name yet' 'node|node is not installed'; do
    IFS='|' read -r what want <<< "$row"
    case $what in
      machine) rm -f "$HOME/.config/ocnus/machine" ;;
      node) rm -f "$TMP/bin/node" ;;
    esac
    rm -f "$TMP/tailscale-calls.log" "$TMP/sleep-calls.log"
    from=$(web_login_size)
    web_at_login_runs
    web_waits 50 web_login_ended "$from" || fail "with no $what, the run had not ended 5s later: $(web_login_since "$from")"
    [ "$(web_login_exit "$from")" = 1 ] || fail "with no $what, the run exited $(web_login_exit "$from")"
    case $(web_login_since "$from") in *"$want"*'so the page did not start at this login'*'then run ocnus web login on again'*) ;;
      *) fail "with no $what, the run did not say why: $(web_login_since "$from")" ;;
    esac
    [ -z "$(tailscale_calls)" ] || fail "with no $what, the run asked tailscale: $(tailscale_calls)"
    [ "$(web_checks)" = 0 ] || fail "with no $what, the run waited"
    web_at_login_ends
    case $what in
      machine) machine_named mac-a ;;
      node) stub_node ;;
    esac
  done
  web_cleanup
}

# The run at login, ocnus web start --at-login, makes sure herdr-core runs
# before anything else, as task new and task resume do, and never opens the
# Herdr app, so that Start and Resume on the page open the card's tab, and
# ocnus's watch on the merges, which waits for herdr-core, comes back. With
# herdr-core stopped, it starts it with hc server start, then serves the
# page. When herdr-core does not start, as at the next login here, it says
# why in web-login.log, and serves the page all the same.
case_web_start_at_login_starts_herdr_core() {
  local log out code pid from said
  web_repo || return
  stub_node
  stub_tailscale Running mac.example.ts.net.
  stub_core
  log=$(web_login_log)
  : > "$TMP/core-stopped"
  web_login_on
  out=$(cat "$TMP/login.out")
  [ "$code" = 0 ] || { fail "web login on exited $code with herdr-core stopped: $out $(cat "$log" 2>/dev/null)"; web_cleanup; return; }
  pid=$(jq -r '.pid // empty' "$(web_record_file)" 2>/dev/null) || pid=''
  WEB_PIDS="$WEB_PIDS $pid"
  grep -qx 'server start' "$TMP/hc-calls.log" 2>/dev/null || fail "the run at login did not start herdr-core: $(hc_calls)"
  [ ! -e "$TMP/core-stopped" ] || fail "herdr-core was still stopped after the run at login: $(cat "$log")"
  [ ! -s "$TMP/herdr-calls.log" ] || fail "the run at login called the Herdr app: $(cat "$TMP/herdr-calls.log")"
  awk '/^Started herdr-core$/ && !h { h = NR } /Serving the questions/ && !s { s = NR } END { exit !(h && s && h < s) }' "$log" ||
    fail "the run at login did not start herdr-core before it served the page: $(cat "$log")"
  WEB_LOGIN_IS=on
  web_status_is serving 4317
  "$E" web stop >/dev/null 2>&1 || fail "web stop exited non-zero"
  [ -z "$pid" ] || web_waits 100 web_gone "$pid" || fail "the page's run was still going after web stop"

  : > "$TMP/core-stopped"
  : > "$TMP/core-wont-start"
  from=$(wc -c < "$log" | tr -d ' ')
  out=$(launchd_run) || fail "the run at login exited non-zero with herdr-core not starting: $out $(cat "$log")"
  said=$(tail -c +"$((from + 1))" "$log")
  pid=$(jq -r '.pid // empty' "$(web_record_file)" 2>/dev/null) || pid=''
  WEB_PIDS="$WEB_PIDS $pid"
  case $said in *'herdr-core did not start: address already in use'*'herdr-core is not running, so the page starts without it.'*'Serving the questions'*'ended, exit 0') ;;
    *) fail "the run at login did not say why herdr-core did not start, then serve the page: $said" ;;
  esac
  [ ! -s "$TMP/herdr-calls.log" ] || fail "the run at login called the Herdr app: $(cat "$TMP/herdr-calls.log")"
  web_status_is serving 4317
  "$E" web stop >/dev/null 2>&1 || fail "the second web stop exited non-zero"
  [ -z "$pid" ] || web_waits 100 web_gone "$pid" || fail "the page's run was still going after the second web stop"
  web_cleanup
}

# --- the Web section in Herdr --------------------------------------------------

# The Web section, herdr/mods/web, draws what `ocnus web status --json`
# gives, every 5 seconds while the window can be seen, and nothing it works
# out itself: it runs ocnus, or the copy it is linked from, and nothing else,
# reads no file and no space, so it is the same in every space and on the
# Dashboard. Start runs `ocnus web start` and Stop `ocnus web stop`, and one
# that fails shows what ocnus said, with its button back. Open hands the
# address the status gave to the browser, and Copy link puts it on the
# clipboard.
case_web_mod_asks_ocnus() {
  local f=$ROOT/herdr/mods/web/main.js code runner rest runs want act
  [ -f "$f" ] || { fail "there is no herdr/mods/web/main.js"; return; }
  # Its code, without comments or the samples `herdr-app check` draws.
  code=$(awk '/^const SAMPLE[A-Z_]* = /{ skip = 1 } !skip && !/^ *\/\//{ print } skip && /;$/{ skip = 0 }' "$f")
  grep -qF '["web", "status", "--json"]' <<<"$code" || fail "main.js does not run web status --json"
  grep -qF '["web", "start"]' <<<"$code" || fail "main.js does not run web start"
  grep -qF '["web", "stop"]' <<<"$code" || fail "main.js does not run web stop"
  grep -qE '^const READ_MS = 5000;' <<<"$code" || fail "main.js does not read every 5 seconds"
  grep -qF 'cx.timer.every(READ_MS' <<<"$code" || fail "main.js does not read on a timer of READ_MS"
  grep -qF 'window()?.visible === false' <<<"$code" || fail "main.js reads while the window cannot be seen"
  grep -qF 'const LINKED_AT = "/herdr/mods/web";' <<<"$code" || fail "main.js does not find the copy it is linked from"
  for want in web.json readTextFile writeTextFile watchFolder spaces shownSpace space folder Date; do
    case $code in *"$want"*) fail "main.js names $want outside its samples: that is ocnus's to say, and the section is no space's" ;; esac
  done
  runner=$(awk '/^  async ocnus\(args, timeout = TIMEOUT_MS\) \{/{ on = 1 } on { print } on && /^  }/{ exit }' <<<"$code")
  [ -n "$runner" ] || { fail "main.js has no ocnus(args, timeout)"; return; }
  rest=$(awk '/^  async ocnus\(args, timeout = TIMEOUT_MS\) \{/{ on = 1 } !on { print } on && /^  }/{ on = 0 }' <<<"$code")
  case $rest in *'exec('*) fail "main.js runs a command outside ocnus(): $(grep -F 'exec(' <<<"$rest")" ;; esac
  runs=$(grep -o 'exec([^,]*' <<<"$runner" | grep -vx 'exec(tried' | grep -vx 'exec(this\.cmd' | grep -vx 'exec("readlink"' || true)
  [ -z "$runs" ] || fail "ocnus() runs something other than ocnus: $runs"
  # Start and Stop: act() runs the command and, when it fails, keeps what
  # ocnus said, then reads at once.
  act=$(awk '/^  act\(command, cx\) \{/{ on = 1 } on { print } on && /^  }/{ exit }' <<<"$code")
  [ -n "$act" ] || { fail "main.js has no act(command, cx)"; return; }
  grep -qF 'if (r.code !== 0) failed = failure(r, command);' <<<"$act" || fail "act() does not keep what ocnus said when the command fails"
  grep -qF 'this.look(cx, true);' <<<"$act" || fail "act() does not read again once the command ends"
  grep -qF 'const text = said(r);' <<<"$code" || fail "a failure is not what ocnus said"
  grep -qF 'click((_e, cx) => this.act("start", cx))' <<<"$code" || fail "Start does not run act(\"start\")"
  grep -qF 'click((_e, cx) => this.act("stop", cx))' <<<"$code" || fail "Stop does not run act(\"stop\")"
  # Start stays while the page is off, a failure with it: its button is drawn
  # whenever the status says the page does not serve.
  grep -qF ': [this.button(`${key}-start`' <<<"$code" || fail "Start is not drawn whenever the page is off"
  # Open and Copy link take the address the status gave.
  grep -qF 'const url = serving && typeof s.view.url === "string" ? s.view.url : null;' <<<"$code" ||
    fail "the address shown is not the status's url"
  grep -qF 'cx.open_url(url);' <<<"$code" || fail "Open does not hand the address to cx.open_url"
  grep -qF 'cx.write_to_clipboard(url);' <<<"$code" || fail "Copy link does not put the address on the clipboard"
  grep -qF 'click(this.open(url))' <<<"$code" || fail "Open is not drawn with the status's url"
  grep -qF 'click(this.copy(url))' <<<"$code" || fail "Copy link is not drawn with the status's url"
  jq -e '.place == "none" and .title == "Web"' "$ROOT/herdr/mods/web/mod.json" >/dev/null 2>&1 ||
    fail "herdr/mods/web/mod.json is not titled Web and placed by the layouts alone"
}

# --- what the server answers ---------------------------------------------------

# /api/asks runs `ocnus task asks --all --json` and /api/cards `ocnus task ls
# --all --json`, on the ocnus it was given, and each gives what ocnus printed
# as it is. A request without the header X-Ocnus-Web: 1, one that names
# another server in its Host, and one that is not a GET, are refused and run
# nothing, and no answer has a CORS header. When ocnus fails, or prints what
# is not JSON, the answer is 502 with what it said, as JSON. Each run of
# ocnus is named web, OCNUS_CALLER, which `linear usage` counts its Linear
# requests under, whatever caller the server itself was started as. Only the files
# of web/page/ are served. The server, beside the repo's package.json as on
# a clone, prints nothing on stderr, such as node's warning on how it read it.
case_web_server_runs_ocnus_for_the_page_alone() {
  local out want='{"spaces":[{"space":"shop","questions":[]}]}' path h row
  web_repo || return
  stub_ocnus_for_web
  printf '%s\n' "$want" > "$TMP/ocnus-says"
  OCNUS_CALLER=agent:ABC-1 start_server || { web_cleanup; return; }

  out=$(web_ask GET "$SERVER_PORT" /api/asks 'X-Ocnus-Web: 1')
  [ "$(answer_status "$out")" = 200 ] || fail "/api/asks did not answer 200: $out"
  [ "$(answer_body "$out")" = "$want" ] || fail "/api/asks did not give what ocnus printed: $out"
  [ "$(ocnus_calls)" = 'task asks --all --json' ] || fail "/api/asks did not run task asks --all --json: $(ocnus_calls)"
  case $(answer_headers "$out") in *'"application/json'*) ;; *) fail "/api/asks is not JSON: $out" ;; esac
  out=$(web_ask GET "$SERVER_PORT" /api/cards 'X-Ocnus-Web: 1' "Host: mac.example.ts.net")
  [ "$(answer_status "$out")" = 200 ] && [ "$(answer_body "$out")" = "$want" ] || fail "/api/cards did not give what ocnus printed: $out"
  [ "$(ocnus_calls | sed -n 2p)" = 'task ls --all --json' ] || fail "/api/cards did not run task ls --all --json: $(ocnus_calls)"
  [ "$(cat "$TMP/ocnus-callers.log" 2>/dev/null)" = $'web\nweb' ] ||
    fail "/api/asks and /api/cards did not run ocnus as the caller web: $(cat "$TMP/ocnus-callers.log" 2>/dev/null)"
  printf '%s\n' '{"machines":[{"machine":"mac-b","url":"https://mac-b.example.ts.net/","serving":true}]}' > "$TMP/ocnus-says.web-machines"
  out=$(web_ask GET "$SERVER_PORT" /api/machines 'X-Ocnus-Web: 1')
  [ "$(answer_status "$out")" = 200 ] && [ "$(answer_body "$out")" = "$(cat "$TMP/ocnus-says.web-machines")" ] ||
    fail "/api/machines did not give what ocnus printed: $out"
  [ "$(ocnus_calls | sed -n 3p)" = 'web machines --json' ] || fail "/api/machines did not run web machines --json: $(ocnus_calls)"
  printf 'ocnus: Tailscale is not connected: its state is Stopped\n' > "$TMP/ocnus-fails.web-machines"
  out=$(web_ask GET "$SERVER_PORT" /api/machines 'X-Ocnus-Web: 1')
  [ "$(answer_status "$out")" = 502 ] && [ "$(answer_body "$out" | jq -r .error)" = 'Tailscale is not connected: its state is Stopped' ] ||
    fail "/api/machines did not give 502 and what ocnus said when web machines failed: $out"
  rm -f "$TMP/ocnus-fails.web-machines"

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

  for row in '/index.html text/html' '/view.js text/javascript' '/app.js text/javascript' '/style.css text/css' \
    '/sw.js text/javascript' '/manifest.webmanifest application/manifest+json' \
    '/icon-180.png image/png' '/icon-192.png image/png' '/icon-512.png image/png'; do
    path=${row%% *}
    out=$(web_ask GET "$SERVER_PORT" "$path")
    [ "$(answer_status "$out")" = 200 ] || { fail "$path did not answer 200: $out"; continue; }
    case $(answer_headers "$out") in *"\"${row#* }"*) ;; *) fail "$path is not served as ${row#* }: $(answer_headers "$out")" ;; esac
    [ "$(web_body_sum "$SERVER_PORT" "$path")" = "$(shasum < "$WEB/page${path}" | cut -d' ' -f1)" ] || fail "$path is not web/page$path"
  done
  for path in /server.mjs /server.js /host.mjs /host.js /../server.mjs /%2e%2e/server.mjs /page/view.js /web/server.mjs /..%2fserver.js /Index.html /.hidden.js \
    /manifest.json /icon-180.PNG /../banner-light.gif /%2e%2e/icon-180.png /banner-light.gif; do
    out=$(web_ask GET "$SERVER_PORT" "$path")
    [ "$(answer_status "$out")" = 404 ] || fail "$path did not get 404: $out"
  done
  [ ! -s "$TMP/server.err" ] || fail "the server printed on stderr: $(cat "$TMP/server.err")"
  web_cleanup
}

# GET /api/machine gives the name ocnus web gave the server, the one `ocnus
# install` gave the machine, as JSON, with the server's shares, 2, which
# says it relays its work to another machine's page, and runs no ocnus. Like every /api/
# route, it is refused without the page's header, for a Host that names
# another server, and for any method but GET. A server given no name, or one
# that a machine may not have, does not start, and says how it is run.
case_web_server_gives_its_machines_name() {
  local out name pid code
  web_repo || return
  stub_ocnus_for_web
  start_server || { web_cleanup; return; }
  out=$(web_ask GET "$SERVER_PORT" /api/machine 'X-Ocnus-Web: 1')
  [ "$(answer_status "$out")" = 200 ] || fail "/api/machine did not answer 200: $out"
  [ "$(answer_body "$out")" = '{"machine":"mac-a","shares":2}' ] || fail "/api/machine did not give the machine's name and its shares: $out"
  case $(answer_headers "$out") in *'"application/json'*) ;; *) fail "/api/machine is not JSON: $out" ;; esac
  out=$(web_ask GET "$SERVER_PORT" /api/machine 'X-Ocnus-Web: 1' 'Host: mac.example.ts.net')
  [ "$(answer_body "$out")" = '{"machine":"mac-a","shares":2}' ] || fail "/api/machine did not answer at the tailnet name: $out"
  out=$(web_ask GET "$SERVER_PORT" /api/machine)
  [ "$(answer_status "$out")" = 403 ] || fail "/api/machine without the header was not refused: $out"
  out=$(web_ask GET "$SERVER_PORT" /api/machine 'X-Ocnus-Web: 1' 'Host: evil.example')
  [ "$(answer_status "$out")" = 403 ] || fail "/api/machine for another name was not refused: $out"
  out=$(web_ask POST "$SERVER_PORT" /api/machine 'X-Ocnus-Web: 1')
  [ "$(answer_status "$out")" = 405 ] || fail "POST /api/machine was not refused with 405: $out"
  [ -z "$(ocnus_calls)" ] || fail "/api/machine ran ocnus: $(ocnus_calls)"
  web_cleanup

  for name in - '' 'two words' 'a/b' "$(printf '%041d' 0 | tr 0 a)"; do
    if [ "$name" = - ]; then
      "$NODE" "$REPO/web/server.mjs" --port 0 --ocnus "$TMP/bin/ocnus-for-web" --host mac.example.ts.net > "$TMP/server.out" 2>&1 &
    else
      "$NODE" "$REPO/web/server.mjs" --port 0 --ocnus "$TMP/bin/ocnus-for-web" --host mac.example.ts.net --machine "$name" \
        > "$TMP/server.out" 2>&1 &
    fi
    pid=$!
    web_waits 100 web_gone "$pid" ||
      { kill -9 "$pid" 2>/dev/null; fail "the server started with the machine's name '$name': $(cat "$TMP/server.out")"; continue; }
    wait "$pid" 2>/dev/null
    code=$?
    [ "$code" = 2 ] || fail "the server exited $code, not 2, with the machine's name '$name'"
    case $(sed -n 1p "$TMP/server.out") in
      'failed usage: '*'--machine <'*) ;;
      *) fail "the server did not say how it is run, with the machine's name '$name': $(cat "$TMP/server.out")" ;;
    esac
  done
}

# GET /api/host gives the machine's readings for the strip under its name:
# {"machine", "cpu", "memory", "tests"}, the name ocnus web gave the server,
# its CPU and its memory, each a reading or {"error"}, as web/host.mjs reads
# them from macOS's tools, which the page reads again every 5 seconds, and
# what `ocnus tests ls --json` printed, as it is. It runs the real tools, so
# on a machine that is not a Mac each part is an error, and the page still
# shows the rest. When tests ls fails, or does not answer with JSON, it
# still answers 200, with what was wrong as tests's error, as /api/card
# gives a part that failed, so that the page shows the rest. Like every
# /api/ route, it is refused without the page's header, and for any method
# but GET, running nothing.
case_web_server_reads_the_host() {
  local out want='{"file":"/u/settings.json","tests":"queue","cpus":10,"note":null,"runs":[{"number":1,"pid":101,"name":"LAB-248","card":"LAB-248","folder":"/t/lab-248","state":"turn","doing":"its turn","mark":null,"tip":null,"age":"4m 10s","slots":10,"holds":"10/10"}]}'
  web_repo || return
  stub_ocnus_for_web
  printf '%s\n' "$want" > "$TMP/ocnus-says.tests-ls"
  start_server || { web_cleanup; return; }

  out=$(web_ask GET "$SERVER_PORT" /api/host 'X-Ocnus-Web: 1')
  [ "$(answer_status "$out")" = 200 ] || fail "/api/host did not answer 200: $out"
  [ "$(answer_body "$out" | jq -r .machine)" = mac-a ] || fail "/api/host did not give the machine's name: $out"
  [ "$(answer_body "$out" | jq -c .tests)" = "$want" ] || fail "/api/host did not give what tests ls --json printed, as it is: $out"
  [ "$(answer_body "$out" | jq -c keys_unsorted)" = '["machine","cpu","memory","tests"]' ] ||
    fail "/api/host does not give the machine, its CPU, its memory and its test runs: $out"
  [ "$(answer_body "$out" | jq '
    def problem: (keys == ["error"]) and (.error | type == "string" and length > 0);
    (.cpu | problem or ((keys == ["sys", "user"]) and (.user | type == "number") and (.sys | type == "number"))) and
    (.memory | problem or ((.total | type == "number") and .total > 0 and (.used | type == "number")))')" = true ] ||
    fail "/api/host does not give the CPU and the memory each as a reading or as why it could not be read: $out"
  [ "$(ocnus_args)" = '[tests][ls][--json]' ] || fail "/api/host did not run tests ls --json: $(ocnus_args)"
  case $(answer_headers "$out") in *'"application/json'*) ;; *) fail "/api/host is not JSON: $out" ;; esac

  : > "$TMP/ocnus-args.log"
  out=$(web_ask GET "$SERVER_PORT" /api/host)
  [ "$(answer_status "$out")" = 403 ] || fail "/api/host without the header was not refused: $out"
  out=$(web_ask POST "$SERVER_PORT" /api/host 'X-Ocnus-Web: 1')
  [ "$(answer_status "$out")" = 405 ] || fail "POST /api/host was not refused with 405: $out"
  [ -z "$(ocnus_args)" ] || fail "a refused /api/host ran ocnus: $(ocnus_args)"

  printf 'ocnus: cannot read the test runs going in /x: check its owner and permissions.\n' > "$TMP/ocnus-fails.tests-ls"
  out=$(web_ask GET "$SERVER_PORT" /api/host 'X-Ocnus-Web: 1')
  [ "$(answer_status "$out")" = 200 ] &&
    [ "$(answer_body "$out" | jq -c '{machine, tests}')" = '{"machine":"mac-a","tests":{"error":"cannot read the test runs going in /x: check its owner and permissions."}}' ] ||
    fail "a tests ls that failed does not give the machine, with what ocnus said as the test runs' error: $out"
  rm -f "$TMP/ocnus-fails.tests-ls"
  printf 'not JSON\n' > "$TMP/ocnus-says.tests-ls"
  out=$(web_ask GET "$SERVER_PORT" /api/host 'X-Ocnus-Web: 1')
  [ "$(answer_status "$out")" = 200 ] &&
    [ "$(answer_body "$out" | jq -c .tests)" = '{"error":"ocnus did not answer with JSON."}' ] ||
    fail "a tests ls that did not answer with JSON does not say so as the test runs' error: $out"
  [ ! -s "$TMP/server.err" ] || fail "the server printed on stderr: $(cat "$TMP/server.err")"
  web_cleanup
}

# web/host.mjs reads this machine's CPU and memory as Herdr's CPU and Memory
# sections do: it runs the tools their main.js runs, by the same full paths,
# with the same arguments, each with a 10 s timeout, and perl only for the
# claude pids ps lists, and works the reading out with their own reading.js.
# So, given the same output, it gives what cpuUsage and reading() give for
# it. A tool it cannot run counts as one that printed nothing, as in the
# Memory mod, but top, which counts as the CPU mod counts it. A part that
# gives no reading is {error} with why, and the other part is still read. It
# does not read fseventsd.
case_web_host_reads_as_the_cpu_and_memory_mods_do() {
  local out mod want ps
  [ -n "$NODE" ] || { fail "there is no node on the PATH the tests started with, and it takes one to run web/host.mjs"; return; }
  [ -f "$WEB/host.mjs" ] || { fail "there is no web/host.mjs"; return; }
  for mod in cpu memory; do cp "$ROOT/herdr/mods/$mod/reading.js" "$TMP/$mod.mjs"; done
  ps=$(printf '    1 launchd\n  501 claude\n  505 node\n  506 claude\n  507 fseventsd')
  out=$(HOST_TOP=$(printf 'Processes: 512 total\nCPU usage: 5.0%% user, 3.0%% sys, 92.0%% idle\nProcesses: 512 total\nCPU usage: 12.5%% user, 8.25%% sys, 79.25%% idle') \
    HOST_SYSCTL=$(printf 'hw.memsize: 17179869184\nkern.memorystatus_vm_pressure_level: 2\nvm.swapusage: total = 2048.00M  used = 1536.00M  free = 512.00M  (encrypted)') \
    HOST_VM=$(vm_stat_out 100000 4000 50000 10048 1012 503) HOST_PS=$ps HOST_FOOT=$(printf '501 734003200\n506 943718400') \
    "$NODE" --input-type=module -e '
    import { pathToFileURL } from "node:url";
    const [readHost, cpu, memory] = await Promise.all(process.argv.slice(1).map((p) => import(pathToFileURL(p).href)))
      .then(([h, c, m]) => [h.readHost, c, m]);
    const e = process.env;
    const said = { "/usr/bin/top": e.HOST_TOP, "/usr/sbin/sysctl": e.HOST_SYSCTL, "/usr/bin/vm_stat": e.HOST_VM, "/bin/ps": e.HOST_PS, "/usr/bin/perl": e.HOST_FOOT };
    let calls = [];
    const runner = (over = {}) => async (path, args, opts) => {
      calls.push([path, args, opts]);
      const v = path in over ? over[path] : said[path];
      if (v instanceof Error) throw v;
      return v;
    };
    const same = (a, b) => JSON.stringify(a) === JSON.stringify(b);
    let h = await readHost(runner());
    console.log(same(h.cpu, cpu.cpuUsage(e.HOST_TOP)), same(h.memory, memory.reading(e.HOST_SYSCTL, e.HOST_VM, e.HOST_PS, e.HOST_FOOT)));
    console.log(JSON.stringify(h));
    console.log(calls.map(([p]) => p).sort().join(" "), calls.every(([, , o]) => o?.timeout === 10000));
    const perl = calls.find(([p]) => p === "/usr/bin/perl");
    console.log(same(perl?.[1], ["-e", memory.FOOTPRINT, "501", "506"]));
    calls = [];
    h = await readHost(runner({ "/bin/ps": "    1 launchd\n  505 node", "/usr/bin/perl": new Error("perl ran") }));
    console.log(calls.some(([p]) => p === "/usr/bin/perl"), h.memory.claude);
    h = await readHost(runner({ "/usr/sbin/sysctl": "" }));
    console.log(JSON.stringify(h.memory), same(h.cpu, { user: 12.5, sys: 8.25 }));
    h = await readHost(runner({ "/usr/sbin/sysctl": new Error("there is no /usr/sbin/sysctl"), "/usr/bin/top": "" }));
    console.log(JSON.stringify(h));
    h = await readHost(runner({ "/usr/bin/top": new Error("/usr/bin/top did not answer within 10s") }));
    console.log(JSON.stringify(h.cpu), typeof h.memory.used);' "$WEB/host.mjs" "$TMP/cpu.mjs" "$TMP/memory.mjs" 2>&1) ||
    { fail "web/host.mjs did not run: $out"; return; }
  [ "$(sed -n 1p <<< "$out")" = 'true true' ] || fail "readHost does not give what the CPU and Memory mods' reading.js give for the same output: $out"
  [ "$(sed -n 2p <<< "$out")" = '{"cpu":{"user":12.5,"sys":8.25},"memory":{"total":17179869184,"used":2556690432,"pressure":"warning","swap":1610612736,"claude":1677721600}}' ] ||
    fail "readHost does not read the CPU from top's last line, and the memory from sysctl, vm_stat, ps and perl: $(sed -n 2p <<< "$out")"
  [ "$(sed -n 3p <<< "$out")" = '/bin/ps /usr/bin/perl /usr/bin/top /usr/bin/vm_stat /usr/sbin/sysctl true' ] ||
    fail "readHost does not run top, sysctl, vm_stat, ps and perl once each, with a 10 s timeout: $(sed -n 3p <<< "$out")"
  [ "$(sed -n 4p <<< "$out")" = true ] || fail "readHost does not run the Memory mod's perl for the claude pids alone: $out"
  [ "$(sed -n 5p <<< "$out")" = 'false 0' ] || fail "readHost runs perl with no claude process, or does not count none as 0: $(sed -n 5p <<< "$out")"
  [ "$(sed -n 6p <<< "$out")" = '{"error":"no reading from sysctl"} true' ] ||
    fail "a sysctl that printed nothing does not give the memory as an error, with the CPU still read: $(sed -n 6p <<< "$out")"
  [ "$(sed -n 7p <<< "$out")" = '{"cpu":{"error":"no CPU reading from top"},"memory":{"error":"no reading from sysctl"}}' ] ||
    fail "a sysctl that could not be run, and a top that printed no CPU line, do not say so as the CPU mod and the Memory mod say it: $(sed -n 7p <<< "$out")"
  [ "$(sed -n 8p <<< "$out")" = '{"error":"/usr/bin/top did not answer within 10s"} number' ] ||
    fail "a top that could not be run does not give the CPU as what it said, with the memory still read: $(sed -n 8p <<< "$out")"
  # The same tools, paths and arguments as the mods' main.js, but the top
  # that reads fseventsd.
  for mod in cpu memory; do
    while IFS= read -r want; do
      case $want in ''|*'"-pid"'*) continue ;; esac
      grep -qF -- "run(${want#exec(}" "$WEB/host.mjs" || fail "web/host.mjs does not run, as herdr/mods/$mod/main.js does: $want"
    done <<< "$(grep -o 'exec("[^"]*", \[[^]]*\]' "$ROOT/herdr/mods/$mod/main.js")"
  done
  [ "$(grep -o 'run("[^"]*"' "$WEB/host.mjs" | LC_ALL=C sort | tr '\n' ' ')" = 'run("/bin/ps" run("/usr/bin/perl" run("/usr/bin/top" run("/usr/bin/vm_stat" run("/usr/sbin/sysctl" ' ] ||
    fail "web/host.mjs runs other tools than top, sysctl, vm_stat, ps and perl, once each: $(grep -o 'run("[^"]*"' "$WEB/host.mjs")"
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

# POST /api/answer and POST /api/tell refuse, with what was wrong, and run
# no task answer or task tell, a request: without the page's header; from
# another site's page, whose Origin names another server, or none, or
# another server than the Host the request names; not sent as JSON; of 70
# KB; that is not JSON, or does not give what the route takes, each as text;
# whose card is not a card's ID, or question not a question's id; or whose
# answer or message is empty or has a control character in it. None of
# these runs ocnus at all. A space ocnus does not list is refused too, once
# `space ls` has said so. Any method but POST gets 405, and no refusal has a
# CORS header. Each request comes with the Mac's own login, without which a
# message is refused before any of this is read.
case_web_server_refuses_an_answer_or_a_message_it_cannot_take() {
  local out route path ok what nothing row body want h
  local mac=('Host: mac.example.ts.net' 'Tailscale-User-Login: owner@example.com' 'X-Forwarded-For: 100.64.0.7')
  web_repo || return
  stub_ocnus_for_web
  answer_spaces
  start_server || { web_cleanup; return; }

  # Each route, a request it takes, what it calls one, and what its refusals
  # end with.
  for route in '/api/answer|{"space":"shop","card":"ABC-3","question":"43","answer":"approve"}|an answer|Nothing was sent.' \
    '/api/tell|{"space":"shop","card":"ABC-3","text":"Go on."}|a message|Nothing was typed.'; do
    IFS='|' read -r path ok what nothing <<< "$route"
    : > "$TMP/ocnus-calls.log"
    : > "$TMP/ocnus-args.log"
    for h in '' 'X-Ocnus-Web: 0'; do
      out=$(web_post "$SERVER_PORT" "$path" "$ok" 'Content-Type: application/json' "${mac[@]}" ${h:+"$h"})
      [ "$(answer_status "$out")" = 403 ] || fail "$what with '${h:-no header}' was not refused: $out"
    done
    for h in 'https://evil.example' 'https://mac.example.ts.net.evil.example' 'null' 'http://mac.example.ts.net' \
      "http://127.0.0.1:$((SERVER_PORT + 1))" "http://127.0.0.1:$SERVER_PORT" 'not a url'; do
      out=$(web_post "$SERVER_PORT" "$path" "$ok" 'X-Ocnus-Web: 1' 'Content-Type: application/json' "${mac[@]}" "Origin: $h")
      [ "$(answer_status "$out")" = 403 ] || fail "$what from the Origin $h was not refused: $out"
      [ "$(answer_body "$out" | jq -r .error)" = "$what from another site's page is refused. $nothing" ] ||
        fail "the refusal of $what from the Origin $h does not say why: $out"
      case $(answer_headers "$out") in *access-control*) fail "the refusal of $what from $h has a CORS header: $out" ;; esac
    done
    for h in '' 'Content-Type: text/plain' 'Content-Type: application/x-www-form-urlencoded'; do
      out=$(web_post "$SERVER_PORT" "$path" "$ok" 'X-Ocnus-Web: 1' "${mac[@]}" ${h:+"$h"})
      [ "$(answer_status "$out")" = 415 ] || fail "$what sent with '${h:-no Content-Type}' was not refused with 415: $out"
    done

    # The bodies each route refuses with 400: its path, the body, and what
    # the refusal says before what was not done.
    while IFS='|' read -r row body want; do
      [ "$row" = "$path" ] || continue
      out=$(web_post "$SERVER_PORT" "$path" "$body" 'X-Ocnus-Web: 1' 'Content-Type: application/json' "${mac[@]}")
      [ "$(answer_status "$out")" = 400 ] || { fail "$body was not refused with 400: $out"; continue; }
      case $(answer_body "$out" | jq -r .error) in
        *"$want"*" $nothing") ;;
        *) fail "the refusal of $body does not say '$want' and '$nothing': $out" ;;
      esac
    done <<'EOF'
/api/answer|not json|is not JSON
/api/answer|["shop","ABC-3","43","approve"]|"space", "card", "question" and "answer"
/api/answer|{"space":"shop","card":"ABC-3","question":"43"}|"space", "card", "question" and "answer"
/api/answer|{"space":"shop","card":"ABC-3","question":43,"answer":"approve"}|"space", "card", "question" and "answer"
/api/answer|{"space":"shop","card":"ABC","question":"43","answer":"approve"}|'ABC' is not a card ID
/api/answer|{"space":"shop","card":"-ABC-3","question":"43","answer":"approve"}|is not a card ID
/api/answer|{"space":"shop","card":"ABC-3 ABC-4","question":"43","answer":"approve"}|is not a card ID
/api/answer|{"space":"shop","card":"../ABC-3","question":"43","answer":"approve"}|is not a card ID
/api/answer|{"space":"shop","card":"ABC-3","question":"--json","answer":"approve"}|is not a question's id
/api/answer|{"space":"shop","card":"ABC-3","question":"","answer":"approve"}|is not a question's id
/api/answer|{"space":"shop","card":"ABC-3","question":"43","answer":"   "}|the answer is empty
/api/answer|{"space":"shop","card":"ABC-3","question":"43","answer":"ok\u001b[2J"}|control character
/api/answer|{"space":"shop","card":"ABC-3","question":"43","answer":"ok\u0000"}|control character
/api/tell|not json|what was sent is not JSON.
/api/tell|["shop","ABC-3","Go on."]|a message gives "space", "card" and "text", each as text.
/api/tell|{"space":"shop","card":"ABC-3"}|a message gives "space", "card" and "text", each as text.
/api/tell|{"space":"shop","card":"ABC-3","text":7}|a message gives "space", "card" and "text", each as text.
/api/tell|{"space":"shop","card":"ABC","text":"Go on."}|'ABC' is not a card ID like ABC-122.
/api/tell|{"space":"shop","card":"../ABC-3","text":"Go on."}|'../ABC-3' is not a card ID like ABC-122.
/api/tell|{"space":"shop","card":"ABC-3","text":" \n\t "}|the message is empty.
/api/tell|{"space":"shop","card":"ABC-3","text":"ok\u001b[2J"}|the message has a control character in it. Give plain text.
/api/tell|{"space":"shop","card":"ABC-3","text":"ok\r\nthen"}|the message has a control character in it. Give plain text.
/api/tell|{"space":"shop","card":"ABC-3","text":"ok\u0000"}|the message has a control character in it. Give plain text.
EOF

    out=$(web_post "$SERVER_PORT" "$path" "$(printf '{"pad":"%070000d"}' 0)" 'X-Ocnus-Web: 1' 'Content-Type: application/json' "${mac[@]}")
    [ "$(answer_status "$out")" = 413 ] && [ "$(answer_body "$out" | jq -r .error)" = "$what holds 64 KB at most. $nothing" ] ||
      fail "$what of 70 KB was not refused with 413, saying so: $(answer_status "$out")"
    for h in GET PUT DELETE; do
      out=$(web_ask "$h" "$SERVER_PORT" "$path" 'X-Ocnus-Web: 1' "${mac[@]}")
      [ "$(answer_status "$out")" = 405 ] || fail "$h $path was not refused with 405: $out"
      case $(answer_headers "$out") in *'"allow":"POST"'*) ;; *) fail "the 405 to $h $path does not say POST is allowed: $out" ;; esac
    done
    [ -z "$(ocnus_calls)" ] || fail "a refused $what ran ocnus: $(ocnus_calls)"

    out=$(web_post "$SERVER_PORT" "$path" "${ok/shop/garden}" 'X-Ocnus-Web: 1' 'Content-Type: application/json' "${mac[@]}")
    [ "$(answer_status "$out")" = 400 ] && [ "$(answer_body "$out" | jq -r .error)" = "there is no ocnus space called 'garden'. $nothing" ] ||
      fail "$what to a space ocnus does not list was not refused with 400, saying so: $out"
    [ "$(ocnus_args)" = '[space][ls][--json]' ] || fail "$what to a space ocnus does not list ran more than space ls: $(ocnus_args)"
  done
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

# When ocnus on this machine refuses an answer, a start, a resume or a close
# because another machine holds the card in Linear, as task answer, task
# new, task resume and task close --detach do once Linear says so, each
# route answers 502 with what ocnus said, which names that machine, so that
# the page shows it, and runs nothing more.
case_web_server_says_which_machine_holds_a_card_it_was_refused() {
  local out item path key card body said
  web_repo || return
  stub_ocnus_for_web
  answer_spaces
  act_log
  start_server || { web_cleanup; return; }

  for item in '/api/answer:task-answer:ABC-3:Nothing was sent or merged.' '/api/start:task-new:ABC-3:Nothing was started.' \
    '/api/resume:task-resume:WEB-7:Nothing was resumed.' '/api/close:task-close:ABC-5:Nothing was closed.'; do
    IFS=: read -r path key card said <<< "$item"
    said="$(held_says "$card") $said"
    [ "$path" != /api/answer ] || said="$card's question 43 no longer waits here: $said"
    printf 'ocnus: %s\n' "$said" > "$TMP/ocnus-fails.$key"
    body="{\"space\":\"shop\",\"card\":\"$card\"}"
    [ "$path" != /api/answer ] || body="{\"space\":\"shop\",\"card\":\"$card\",\"question\":\"43\",\"answer\":\"approve\"}"
    : > "$TMP/ocnus-args.log"
    if [ "$path" = /api/answer ]; then out=$(post_answer "$body"); else out=$(post_act "$path" "$body"); fi
    [ "$(answer_status "$out")" = 502 ] && [ "$(answer_body "$out" | jq -r .error)" = "$said" ] ||
      fail "$path does not say what ocnus said of a card mac-b holds: $out"
    case $(answer_body "$out" | jq -r .error) in *'held by mac-b'*) ;; *) fail "$path does not name the machine that holds $card: $out" ;; esac
    [ "$(ocnus_args | grep -c "^\[task\]\[${key#task-}\]")" = 1 ] || fail "$path ran $key other than once: $(ocnus_args)"
    rm -f "$TMP/ocnus-fails.$key"
  done
  [ ! -s "$TMP/server.err" ] || fail "the server printed on stderr: $(cat "$TMP/server.err")"
  web_cleanup
}

# GET /api/log runs `ocnus task log --all --json`, and gives what it printed
# as it is. GET /api/card, for a space `space ls --json` lists and a card's
# ID, runs `task log <space> <card> --json`, `task events <space> <card>
# --json` and `linear read <card> --json`, and gives what each printed, as
# log, events and linear, or for one that failed {"error"} with what ocnus
# said, so that the page shows the rest. GET /api/brief runs `task brief
# <space> <card> --json`, adding --refresh for refresh=1 alone, and gives
# what it printed, or 502 with what ocnus said. A command that exits
# non-zero with its answer on stdout as JSON, as task brief --json does with
# why there is no brief, gave that answer, which is passed through as it is,
# not taken for what went wrong. /order.js is the card list's order.js, and
# /cpu.js and /memory.js the CPU and Memory mods' reading.js, byte for byte,
# as JavaScript, and no other file of herdr/ is served.
case_web_server_reads_the_cards_and_a_card() {
  local out item path
  web_repo || return
  stub_ocnus_for_web
  answer_spaces
  printf '%s\n' '{"spaces":[{"space":"shop","cards":[]}]}' > "$TMP/ocnus-says.task-log"
  start_server || { web_cleanup; return; }

  out=$(web_ask GET "$SERVER_PORT" /api/log 'X-Ocnus-Web: 1')
  [ "$(answer_status "$out")" = 200 ] && [ "$(answer_body "$out")" = '{"spaces":[{"space":"shop","cards":[]}]}' ] ||
    fail "/api/log did not give what ocnus printed: $out"
  [ "$(ocnus_args)" = '[task][log][--all][--json]' ] || fail "/api/log did not run task log --all --json: $(ocnus_args)"

  printf '%s\n' '{"space":"shop","card":"ABC-3","stand":"build","steps":[]}' > "$TMP/ocnus-says.task-log"
  printf '%s\n' '{"space":"shop","card":"ABC-3","steps":[{"step":"build","events":[]}]}' > "$TMP/ocnus-says.task-events"
  printf '%s\n' '{"id":"ABC-3","title":"Notes <b>","description":"Some text"}' > "$TMP/ocnus-says.linear-read"
  : > "$TMP/ocnus-args.log"
  out=$(web_ask GET "$SERVER_PORT" '/api/card?space=shop&card=ABC-3' 'X-Ocnus-Web: 1')
  [ "$(answer_status "$out")" = 200 ] || fail "/api/card did not answer 200: $out"
  [ "$(answer_body "$out" | jq -c '[.log.stand, .events.steps[0].step, .linear.title]')" = '["build","build","Notes <b>"]' ] ||
    fail "/api/card did not give what each command printed: $out"
  case $(answer_headers "$out") in *'"application/json'*) ;; *) fail "/api/card is not JSON: $out" ;; esac
  [ "$(ocnus_args | sed -n 1p)" = '[space][ls][--json]' ] &&
    [ "$(ocnus_args | sed -n '2,$p' | sort)" = '[linear][read][ABC-3][--json]
[task][events][shop][ABC-3][--json]
[task][log][shop][ABC-3][--json]' ] ||
    fail "/api/card did not run task log, task events and linear read for the card, once ocnus listed its space: $(ocnus_args)"
  printf 'ocnus: no Linear key is saved. Run: ocnus linear key\n' > "$TMP/ocnus-fails.linear-read"
  out=$(web_ask GET "$SERVER_PORT" '/api/card?space=shop&card=ABC-3' 'X-Ocnus-Web: 1')
  [ "$(answer_status "$out")" = 200 ] &&
    [ "$(answer_body "$out" | jq -c '[.log.stand, .events.steps[0].step, .linear]')" = '["build","build",{"error":"no Linear key is saved. Run: ocnus linear key"}]' ] ||
    fail "a card whose Linear text could not be read does not give the rest, with what ocnus said: $out"
  rm -f "$TMP/ocnus-fails.linear-read"

  printf '%s\n' '{"space":"shop","card":"ABC-3","task":"Notes.","so_far":"Built.","now":"Testing.","kept":true}' > "$TMP/ocnus-says.task-brief"
  for item in '|' '&refresh=1|[--refresh]' '&refresh=0|' '&refresh=true|' '&refresh=|'; do
    : > "$TMP/ocnus-args.log"
    out=$(web_ask GET "$SERVER_PORT" "/api/brief?space=shop&card=ABC-3${item%%|*}" 'X-Ocnus-Web: 1')
    [ "$(answer_status "$out")" = 200 ] && [ "$(answer_body "$out" | jq -r .now)" = Testing. ] ||
      fail "/api/brief${item%%|*} did not give what ocnus printed: $out"
    [ "$(ocnus_args)" = "[space][ls][--json]
[task][brief][shop][ABC-3][--json]${item#*|}" ] || fail "/api/brief${item%%|*} did not run task brief${item#*|}: $(ocnus_args)"
  done
  printf '%s\n' '{"space":"shop","card":"ABC-3","phase":null,"session":null,"at":null,"kept":false,"task":null,"so_far":null,"now":null,"why":"ocnus has recorded no Claude Code session of ABC-3'"'"'s agent."}' \
    > "$TMP/ocnus-says.task-brief"
  : > "$TMP/ocnus-exits.task-brief"
  out=$(web_ask GET "$SERVER_PORT" '/api/brief?space=shop&card=ABC-3' 'X-Ocnus-Web: 1')
  [ "$(answer_status "$out")" = 200 ] && [ "$(answer_body "$out" | jq -c '[.task, .why]')" = "[null,\"ocnus has recorded no Claude Code session of ABC-3's agent.\"]" ] ||
    fail "why there is no brief, which task brief --json gives with exit 1, is not passed through: $out"
  printf '%s\n' '{"space":"shop","card":"ABC-3","steps":[]}' > "$TMP/ocnus-says.task-events"
  : > "$TMP/ocnus-exits.task-events"
  out=$(web_ask GET "$SERVER_PORT" '/api/card?space=shop&card=ABC-3' 'X-Ocnus-Web: 1')
  [ "$(answer_status "$out")" = 200 ] && [ "$(answer_body "$out" | jq -c '.events')" = '{"space":"shop","card":"ABC-3","steps":[]}' ] ||
    fail "a part of /api/card whose command gave JSON with exit 1 is not passed through: $out"
  rm -f "$TMP/ocnus-exits.task-brief" "$TMP/ocnus-exits.task-events"
  printf "ocnus: There is no session of ABC-3's agents to brief.\n" > "$TMP/ocnus-fails.task-brief"
  out=$(web_ask GET "$SERVER_PORT" '/api/brief?space=shop&card=ABC-3' 'X-Ocnus-Web: 1')
  [ "$(answer_status "$out")" = 502 ] && [ "$(answer_body "$out" | jq -r .error)" = "There is no session of ABC-3's agents to brief." ] ||
    fail "a brief ocnus could not give does not say what ocnus said: $out"
  printf 'not JSON\n' > "$TMP/ocnus-says.task-log"
  : > "$TMP/ocnus-exits.task-log"
  out=$(web_ask GET "$SERVER_PORT" '/api/log' 'X-Ocnus-Web: 1')
  [ "$(answer_status "$out")" = 502 ] && [ "$(answer_body "$out" | jq -r .error)" = 'not JSON' ] ||
    fail "a command that failed with what is not JSON on stdout does not say what it printed: $out"
  rm -f "$TMP/ocnus-exits.task-log"

  for path in /order.js:card-list/order.js /cpu.js:cpu/reading.js /memory.js:memory/reading.js; do
    out=$(web_ask GET "$SERVER_PORT" "${path%%:*}")
    [ "$(answer_status "$out")" = 200 ] && [ "$(answer_body "$out")" = "$(cat "$ROOT/herdr/mods/${path#*:}")" ] ||
      fail "${path%%:*} is not herdr/mods/${path#*:}: $(answer_status "$out")"
    case $(answer_headers "$out") in *'"text/javascript'*) ;; *) fail "${path%%:*} is not served as JavaScript: $out" ;; esac
  done
  for path in /main.js /show.js /herdr/mods/card-list/order.js /card-list/order.js /order.json /Order.js /reading.js /cpu/reading.js /herdr/mods/memory/reading.js; do
    out=$(web_ask GET "$SERVER_PORT" "$path")
    [ "$(answer_status "$out")" = 404 ] || fail "$path did not get 404: $out"
  done
  [ ! -s "$TMP/server.err" ] || fail "the server printed on stderr: $(cat "$TMP/server.err")"
  web_cleanup
}

# GET /api/card, /api/brief and /api/screen refuse, with what was wrong, a
# card that is not a card's ID, which runs nothing, and a space `space ls
# --json` does not list, which runs nothing but that space ls. Without the
# page's header, or as anything but a GET, they are refused and run nothing.
# When space ls fails, they say what it said, and run nothing more. Each
# request is made on the Mac itself, which /api/screen answers.
case_web_server_refuses_a_card_it_cannot_read() {
  local out path q h
  web_repo || return
  stub_ocnus_for_web
  answer_spaces
  start_server || { web_cleanup; return; }

  for path in /api/card /api/brief /api/screen; do
    for q in '?space=shop' '?space=shop&card=' '?space=shop&card=ABC' '?space=shop&card=ABC-3%3Brm' '?space=shop&card=-3' \
      '?space=shop&card=ABC-3x' '?space=shop&card=%C3%84BC-3'; do
      : > "$TMP/ocnus-args.log"
      out=$(web_ask GET "$SERVER_PORT" "$path$q" 'X-Ocnus-Web: 1')
      [ "$(answer_status "$out")" = 400 ] || fail "$path$q was not refused with 400: $out"
      case $(answer_body "$out") in *'is not a card ID'*) ;; *) fail "$path$q does not say the card is not a card ID: $out" ;; esac
      [ -z "$(ocnus_args)" ] || fail "$path$q ran ocnus: $(ocnus_args)"
    done
    for q in '?space=nowhere&card=ABC-3|nowhere' '?card=ABC-3|' '?space=shop%2F..&card=ABC-3|shop/..'; do
      : > "$TMP/ocnus-args.log"
      out=$(web_ask GET "$SERVER_PORT" "$path${q%%|*}" 'X-Ocnus-Web: 1')
      [ "$(answer_status "$out")" = 400 ] && [ "$(answer_body "$out" | jq -r .error)" = "there is no ocnus space called '${q#*|}'." ] ||
        fail "$path${q%%|*} was not refused for its space: $out"
      [ "$(ocnus_args)" = '[space][ls][--json]' ] || fail "$path${q%%|*} ran more than space ls: $(ocnus_args)"
    done
    : > "$TMP/ocnus-args.log"
    out=$(web_ask GET "$SERVER_PORT" "$path?space=shop&card=ABC-3")
    [ "$(answer_status "$out")" = 403 ] || fail "$path without the page's header was not refused: $out"
    for h in POST PUT DELETE; do
      out=$(web_ask "$h" "$SERVER_PORT" "$path?space=shop&card=ABC-3" 'X-Ocnus-Web: 1')
      [ "$(answer_status "$out")" = 405 ] || fail "$h $path was not refused with 405: $out"
    done
    [ -z "$(ocnus_args)" ] || fail "a refused request to $path ran ocnus: $(ocnus_args)"
    printf 'ocnus: could not read the spaces\n' > "$TMP/ocnus-fails.space-ls"
    out=$(web_ask GET "$SERVER_PORT" "$path?space=shop&card=ABC-3" 'X-Ocnus-Web: 1')
    [ "$(answer_status "$out")" = 502 ] && [ "$(answer_body "$out" | jq -r .error)" = 'could not read the spaces' ] ||
      fail "$path does not say what a failed space ls said: $out"
    [ "$(ocnus_args)" = '[space][ls][--json]' ] || fail "$path ran more than space ls once it failed: $(ocnus_args)"
    rm -f "$TMP/ocnus-fails.space-ls"
  done
  [ ! -s "$TMP/server.err" ] || fail "the server printed on stderr: $(cat "$TMP/server.err")"
  web_cleanup
}

# What `task screen <space> <card> --json` gives for ABC-3's agent, which the
# stand-in ocnus prints for it.
SCREEN_JSON='{"space":"shop","card":"ABC-3","tab":"abc-3-notes","terminal":"t4","seen":"working","text":"✻ Running the tests…\n❯ "}'

# GET /api/screen runs `task screen <space> <card> --json` once `space ls
# --json` lists the space, and gives what it printed, for a request that is
# the Mac's own: one tailscale serve passed on from a device signed in to the
# tailnet with the Mac's own login, which the server was given, at the
# tailnet's name, with the address serve forwards for, and one made on the
# Mac itself, at 127.0.0.1 or localhost and the port, with neither the header
# of a login nor X-Forwarded-For. When task screen fails, the answer is 502
# with what it said.
case_web_server_reads_a_cards_screen() {
  local out row headers
  web_repo || return
  stub_ocnus_for_web
  answer_spaces
  printf '%s\n' "$SCREEN_JSON" > "$TMP/ocnus-says.task-screen"
  start_server || { web_cleanup; return; }
  for row in 'the tailnet, with the Mac'"'"'s login|Host: mac.example.ts.net|Tailscale-User-Login: owner@example.com|X-Forwarded-For: 100.64.0.7' \
    'the Mac itself, at 127.0.0.1' "the Mac itself, at localhost|Host: localhost:$SERVER_PORT"; do
    headers=()
    [ "${row#*|}" = "$row" ] || IFS='|' read -ra headers <<< "${row#*|}"
    : > "$TMP/ocnus-args.log"
    out=$(web_ask GET "$SERVER_PORT" '/api/screen?space=shop&card=ABC-3' 'X-Ocnus-Web: 1' ${headers[@]+"${headers[@]}"})
    [ "$(answer_status "$out")" = 200 ] && [ "$(answer_body "$out")" = "$SCREEN_JSON" ] ||
      fail "/api/screen from ${row%%|*} did not give what task screen printed: $out"
    case $(answer_headers "$out") in *'"application/json'*) ;; *) fail "/api/screen is not JSON: $out" ;; esac
    [ "$(ocnus_args)" = '[space][ls][--json]
[task][screen][shop][ABC-3][--json]' ] ||
      fail "/api/screen from ${row%%|*} did not run task screen for the card once ocnus listed its space: $(ocnus_args)"
  done
  printf "ocnus: Herdr's hc could not read the screen of t4\n" > "$TMP/ocnus-fails.task-screen"
  out=$(web_ask GET "$SERVER_PORT" '/api/screen?space=shop&card=ABC-3' 'X-Ocnus-Web: 1')
  [ "$(answer_status "$out")" = 502 ] && [ "$(answer_body "$out" | jq -r .error)" = "Herdr's hc could not read the screen of t4" ] ||
    fail "a screen ocnus could not read does not give 502 and what it said: $out"
  [ ! -s "$TMP/server.err" ] || fail "the server printed on stderr: $(cat "$TMP/server.err")"
  web_cleanup
}

# GET /api/screen gives the terminal, and POST /api/tell takes a message,
# for the Mac's own login alone: a request from another login, with an empty
# one, through the tailnet with no login, as tailscale serve sends one from a
# tagged device, at 127.0.0.1 as its Host, at the tailnet's name with neither
# header, at 127.0.0.1 with another login, and, from a server given no
# login, as when Tailscale gave ocnus web none, at the tailnet's name with
# any login, gets 403 with why, and runs no ocnus, not even space ls. A
# message is refused so before anything else of it is read, and its refusal
# says that nothing was typed.
case_web_server_gives_the_screen_and_takes_a_message_from_the_macs_own_login_alone() {
  local out row headers why route what does after started=- ok='{"space":"shop","card":"ABC-3","text":"Go on."}'
  web_repo || return
  stub_ocnus_for_web
  answer_spaces
  printf '%s\n' "$SCREEN_JSON" > "$TMP/ocnus-says.task-screen"
  for row in 'owner@example.com|another login|this device is signed in to the tailnet as someone@example.com|Host: mac.example.ts.net|Tailscale-User-Login: someone@example.com|X-Forwarded-For: 100.64.0.8' \
    'owner@example.com|an empty login|this request came through the tailnet with no login, as from a tagged device|Host: mac.example.ts.net|Tailscale-User-Login: |X-Forwarded-For: 100.64.0.8' \
    'owner@example.com|a tagged device, at 127.0.0.1|this request came through the tailnet with no login, as from a tagged device|X-Forwarded-For: 100.64.0.9' \
    'owner@example.com|the tailnet name with neither header|this request came with no login|Host: mac.example.ts.net' \
    'owner@example.com|127.0.0.1 with another login|this device is signed in to the tailnet as someone@example.com|Tailscale-User-Login: someone@example.com' \
    '|no login given to the server|Tailscale gave ocnus web no login for the Mac, and this device is signed in as owner@example.com|Host: mac.example.ts.net|Tailscale-User-Login: owner@example.com|X-Forwarded-For: 100.64.0.7' \
    '|no login given to the server, and an empty one|this request came with no login|Host: mac.example.ts.net|Tailscale-User-Login: '; do
    IFS='|' read -ra headers <<< "$row"
    why=${headers[2]}
    # A server for each login, started as the rows come to it.
    if [ "$started" != "${headers[0]}" ]; then
      web_cleanup
      started=${headers[0]}
      start_server "$started" || { web_cleanup; return; }
    fi
    headers=("${headers[@]:3}")
    # Each route, what its refusal says only the Mac's own login does, and
    # what it says after why.
    for route in "/api/screen|sees the agent's terminal|" "/api/tell|sends a card's agent a message| Nothing was typed."; do
      IFS='|' read -r what does after <<< "$route"
      : > "$TMP/ocnus-args.log"
      if [ "$what" = /api/tell ]; then
        out=$(web_post "$SERVER_PORT" /api/tell "$ok" 'X-Ocnus-Web: 1' 'Content-Type: application/json' ${headers[@]+"${headers[@]}"})
      else
        out=$(web_ask GET "$SERVER_PORT" '/api/screen?space=shop&card=ABC-3' 'X-Ocnus-Web: 1' ${headers[@]+"${headers[@]}"})
      fi
      [ "$(answer_status "$out")" = 403 ] || fail "$what from $(cut -d'|' -f2 <<< "$row") was not refused: $out"
      [ "$(answer_body "$out" | jq -r .error)" = "only the Mac, or a device signed in to the tailnet with the Mac's own Tailscale login, $does, and $why.$after" ] ||
        fail "$what from $(cut -d'|' -f2 <<< "$row") did not say why it was refused: $out"
      [ -z "$(ocnus_args)" ] || fail "$what from $(cut -d'|' -f2 <<< "$row") ran ocnus: $(ocnus_args)"
    done
  done
  [ ! -s "$TMP/server.err" ] || fail "the server printed on stderr: $(cat "$TMP/server.err")"
  web_cleanup
}

# post_tell <body> [<header>...]: the body as the page posts a message, to
# /api/tell of the server start_server started, with the page's header and
# as JSON, as tailscale serve passes it on from a device signed in to the
# tailnet with the Mac's own login, owner@example.com, at the tailnet's
# name, and any other header given, which takes the place of one of those
# when it has its name.
post_tell() {
  local body=$1
  shift
  web_post "$SERVER_PORT" /api/tell "$body" 'X-Ocnus-Web: 1' 'Content-Type: application/json' 'Host: mac.example.ts.net' \
    'Tailscale-User-Login: owner@example.com' 'X-Forwarded-For: 100.64.0.7' "$@"
}

# POST /api/tell runs `task tell <space> <card> <text>` once `space ls
# --json` lists the space, with the text as one argument, line breaks and
# all, without the spaces and line breaks around it, and answers 200 with
# what ocnus said, for a request that is the Mac's own: one tailscale serve
# passed on from a device signed in to the tailnet with the Mac's own login,
# from the server's own page at the tailnet's name, and one made on the Mac
# itself, at 127.0.0.1 and the port. When task tell types nothing, as while
# the agent waits on a prompt in its tab, the answer is 502 with what it
# said, without the name it starts its errors with, so that the page shows
# it.
case_web_server_tells_a_cards_agent() {
  local out
  web_repo || return
  stub_ocnus_for_web
  answer_spaces
  start_server || { web_cleanup; return; }

  : > "$TMP/ocnus-args.log"
  out=$(post_tell '{"space":"shop","card":"ABC-3","text":"  Run the tests again,\nthen stop.  \n"}' 'Origin: https://mac.example.ts.net')
  [ "$(answer_status "$out")" = 200 ] || fail "a message from the Mac's own login was not taken: $out"
  [ "$(answer_body "$out" | jq -r .said)" = "ABC-3's agent's terminal, t4 in the tab abc-3-notes, took the message." ] ||
    fail "a message did not give what ocnus said: $out"
  case $(answer_headers "$out") in *'"application/json'*) ;; *) fail "the answer to a message is not JSON: $out" ;; esac
  [ "$(ocnus_args)" = '[space][ls][--json]
[task][tell][shop][ABC-3][Run the tests again,
then stop.]' ] || fail "a message did not run task tell with its text as one argument, line break and all, once ocnus listed its space: $(ocnus_args)"

  : > "$TMP/ocnus-args.log"
  out=$(web_post "$SERVER_PORT" /api/tell '{"space":"site","card":"web-9","text":"Go on."}' 'X-Ocnus-Web: 1' 'Content-Type: application/json' \
    "Origin: http://127.0.0.1:$SERVER_PORT")
  [ "$(answer_status "$out")" = 200 ] || fail "a message made on the Mac itself was not taken: $out"
  [ "$(ocnus_args | sed -n '2,$p')" = '[task][tell][site][web-9][Go on.]' ] ||
    fail "a message made on the Mac itself did not run task tell: $(ocnus_args)"

  printf "ocnus: ABC-3's agent waits on a prompt or a dialog in its tab: answer that first. Nothing was typed.\n" > "$TMP/ocnus-fails.task-tell"
  out=$(post_tell '{"space":"shop","card":"ABC-3","text":"Go on."}')
  [ "$(answer_status "$out")" = 502 ] &&
    [ "$(answer_body "$out" | jq -r .error)" = "ABC-3's agent waits on a prompt or a dialog in its tab: answer that first. Nothing was typed." ] ||
    fail "a message task tell could not type does not give 502 and what ocnus said: $out"
  [ ! -s "$TMP/server.err" ] || fail "the server printed on stderr: $(cat "$TMP/server.err")"
  web_cleanup
}

# act_log: what `task log <space> --json` gives, which the stand-in ocnus
# prints for it, for every space: ABC-5 running, which can be closed, WEB-7
# parked, ABC-6 running, whose close waits, ABC-8 running, which cannot be
# closed yet, and ABC-9, which stands on plan with no agent. ABC-3 has no
# hand-offs.
act_log() {
  printf '%s\n' '{"space":"shop","cards":[
    {"card":"ABC-5","stand":"build","running":true,"parked":false,"close":true,"closing":false},
    {"card":"WEB-7","stand":"review","running":false,"parked":true,"close":false,"closing":false},
    {"card":"ABC-6","stand":"build","running":true,"parked":false,"close":true,"closing":true},
    {"card":"ABC-8","stand":"build","running":true,"parked":false,"close":false,"closing":false},
    {"card":"ABC-9","stand":"plan","running":false,"parked":false,"close":false,"closing":false}],"counts":[]}' \
    > "$TMP/ocnus-says.task-log"
}

# post_act <path> <body> [<header>...]: the body as the page posts a start, a
# resume or a close, to the path of the server start_server started, with
# the page's header and as JSON, and any other header given.
post_act() {
  local path=$1 body=$2
  shift 2
  web_post "$SERVER_PORT" "$path" "$body" 'X-Ocnus-Web: 1' 'Content-Type: application/json' "$@"
}

# POST /api/start, /api/resume and /api/close run the card list's commands
# for the card on the ocnus the server was given, once `space ls --json`
# lists its space and `task log <space> --json` says the card list offers
# it, as the card list runs them on the Dashboard, so that what the Mac
# shows is left alone: `task new <space> <card> --no-focus` for a card with
# no hand-offs or none running or parked, `task resume <space> <card>
# --no-focus` for a parked card and `task close <space> <card> --detach`
# for one the log gives Close. Each answers 200 with what ocnus said. An
# Origin, as a browser sends with every POST, is let through when it names
# the server the request names in its Host.
case_web_server_starts_resumes_and_closes_a_card() {
  local out item path body log want said h
  web_repo || return
  stub_ocnus_for_web
  answer_spaces
  act_log
  printf 'Started ABC-3.\n' > "$TMP/ocnus-says.task-new"
  printf 'Resumed WEB-7.\n' > "$TMP/ocnus-says.task-resume"
  printf 'Closed ABC-5.\n' > "$TMP/ocnus-says.task-close"
  start_server || { web_cleanup; return; }

  for item in \
    '/api/start|{"space":"shop","card":"ABC-3"}|[task][log][shop][--json]|[task][new][shop][ABC-3][--no-focus]|Started ABC-3.' \
    '/api/start|{"space":"shop","card":"abc-9"}|[task][log][shop][--json]|[task][new][shop][abc-9][--no-focus]|Started ABC-3.' \
    '/api/resume|{"space":"site","card":"web-7"}|[task][log][site][--json]|[task][resume][site][web-7][--no-focus]|Resumed WEB-7.' \
    '/api/close|{"space":"shop","card":"ABC-5","more":1}|[task][log][shop][--json]|[task][close][shop][ABC-5][--detach]|Closed ABC-5.'; do
    IFS='|' read -r path body log want said <<< "$item"
    : > "$TMP/ocnus-args.log"
    out=$(post_act "$path" "$body")
    [ "$(answer_status "$out")" = 200 ] || { fail "$path $body was not answered with 200: $out"; continue; }
    [ "$(answer_body "$out" | jq -r .said)" = "$said" ] || fail "$path $body did not give what ocnus said: $out"
    case $(answer_headers "$out") in *'"application/json'*) ;; *) fail "the answer to $path is not JSON: $out" ;; esac
    [ "$(ocnus_args)" = "[space][ls][--json]
$log
$want" ] || fail "$path $body did not run $want, once ocnus listed its space and its log: $(ocnus_args)"
  done

  for h in "https://mac.example.ts.net|Host: mac.example.ts.net" "http://127.0.0.1:$SERVER_PORT|Host: 127.0.0.1:$SERVER_PORT" \
    "http://localhost:$SERVER_PORT|Host: localhost:$SERVER_PORT"; do
    for item in '/api/start|ABC-3' '/api/resume|WEB-7' '/api/close|ABC-5'; do
      out=$(post_act "${item%%|*}" "{\"space\":\"shop\",\"card\":\"${item#*|}\"}" "Origin: ${h%%|*}" "${h#*|}")
      [ "$(answer_status "$out")" = 200 ] || fail "${item%%|*} from the server's own Origin ${h%%|*} was refused: $out"
    done
  done
  [ ! -s "$TMP/server.err" ] || fail "the server printed on stderr: $(cat "$TMP/server.err")"
  web_cleanup
}

# POST /api/start, /api/resume and /api/close refuse, with what was wrong,
# and run nothing, a request: without the page's header; from another
# site's page, whose Origin names another server; not sent as JSON, or of
# more than 64 KB; whose body is not JSON, or does not give the space and the
# card, each as text; or whose card is not a card's ID. None of these runs
# ocnus at all. A space ocnus does not list is refused too, once `space ls`
# has said so, and nothing more runs. Any method but POST gets 405, and no
# answer has a CORS header.
case_web_server_refuses_a_start_resume_or_close_it_cannot_take() {
  local out item path body want h ok='{"space":"shop","card":"ABC-3"}'
  web_repo || return
  stub_ocnus_for_web
  answer_spaces
  start_server || { web_cleanup; return; }

  for path in /api/start /api/resume /api/close; do
    out=$(web_post "$SERVER_PORT" "$path" "$ok" 'Content-Type: application/json')
    [ "$(answer_status "$out")" = 403 ] || fail "$path without the page's header was not refused: $out"
    for h in 'https://evil.example' 'null' 'http://mac.example.ts.net' "http://127.0.0.1:$SERVER_PORT"; do
      out=$(post_act "$path" "$ok" "Origin: $h" 'Host: mac.example.ts.net')
      [ "$(answer_status "$out")" = 403 ] || fail "$path from the Origin $h was not refused: $out"
      case $(answer_body "$out" | jq -r .error) in *'another site'*'Nothing was run.') ;; *) fail "the refusal of $path from $h does not say why: $out" ;; esac
      case $(answer_headers "$out") in *access-control*) fail "the refusal of $path from $h has a CORS header: $out" ;; esac
    done
    out=$(web_post "$SERVER_PORT" "$path" "$ok" 'X-Ocnus-Web: 1' 'Content-Type: application/x-www-form-urlencoded')
    [ "$(answer_status "$out")" = 415 ] || fail "$path sent as a form was not refused with 415: $out"
    out=$(post_act "$path" "$(printf '{"space":"shop","card":"ABC-3","more":"%070000d"}' 0)")
    [ "$(answer_status "$out")" = 413 ] || fail "$path of 70 KB was not refused with 413: $(answer_status "$out")"
    for item in \
      'not json|is not JSON' \
      '["shop","ABC-3"]|"space" and "card"' \
      '{"space":"shop"}|"space" and "card"' \
      '{"space":"shop","card":3}|"space" and "card"' \
      '{"card":"ABC-3"}|"space" and "card"' \
      '{"space":"shop","card":"ABC"}|'"'ABC' is not a card ID" \
      '{"space":"shop","card":"--json"}|is not a card ID' \
      '{"space":"shop","card":"ABC-3 --task"}|is not a card ID' \
      '{"space":"shop","card":"../ABC-3"}|is not a card ID'; do
      body=${item%%|*}
      want=${item#*|}
      out=$(post_act "$path" "$body")
      [ "$(answer_status "$out")" = 400 ] || { fail "$path $body was not refused with 400: $out"; continue; }
      case $(answer_body "$out" | jq -r .error) in
        *"$want"*'Nothing was run.') ;;
        *) fail "the refusal of $path $body does not say '$want' and that nothing was run: $out" ;;
      esac
    done
    for h in GET PUT DELETE; do
      out=$(web_ask "$h" "$SERVER_PORT" "$path" 'X-Ocnus-Web: 1')
      [ "$(answer_status "$out")" = 405 ] || fail "$h $path was not refused with 405: $out"
      case $(answer_headers "$out") in *'"allow":"POST"'*) ;; *) fail "the 405 to $h $path does not say POST is allowed: $out" ;; esac
    done
  done
  [ -z "$(ocnus_calls)" ] || fail "a refused start, resume or close ran ocnus: $(ocnus_calls)"

  for path in /api/start /api/resume /api/close; do
    : > "$TMP/ocnus-args.log"
    out=$(post_act "$path" '{"space":"garden","card":"ABC-3"}')
    [ "$(answer_status "$out")" = 400 ] && [ "$(answer_body "$out" | jq -r .error)" = "there is no ocnus space called 'garden'. Nothing was run." ] ||
      fail "$path for a space ocnus does not list was not refused, saying so: $out"
    [ "$(ocnus_args)" = '[space][ls][--json]' ] || fail "$path for a space ocnus does not list ran more than space ls: $(ocnus_args)"
  done
  [ ! -s "$TMP/server.err" ] || fail "the server printed on stderr: $(cat "$TMP/server.err")"
  web_cleanup
}

# When task new, task resume or task close refuses or cannot do what it was
# asked, as when Herdr is not running, its route answers 502 with what ocnus
# said, without the name it starts its errors with, so the page shows it.
# When space ls fails, it answers so with what that said, and runs nothing
# more.
case_web_server_says_what_ocnus_said_when_a_start_resume_or_close_fails() {
  local out item path key card
  web_repo || return
  stub_ocnus_for_web
  answer_spaces
  act_log
  start_server || { web_cleanup; return; }

  for item in /api/start:task-new:ABC-3 /api/resume:task-resume:WEB-7 /api/close:task-close:ABC-5; do
    IFS=: read -r path key card <<< "$item"
    printf 'ocnus: herdr-core is not running, so %s could not be %s.\n' "$card" "$key" > "$TMP/ocnus-fails.$key"
    out=$(post_act "$path" "{\"space\":\"shop\",\"card\":\"$card\"}")
    [ "$(answer_status "$out")" = 502 ] && [ "$(answer_body "$out" | jq -r .error)" = "herdr-core is not running, so $card could not be $key." ] ||
      fail "$path does not say what ocnus said when $key failed: $out"
    rm -f "$TMP/ocnus-fails.$key"
    : > "$TMP/ocnus-args.log"
    printf 'ocnus: could not read the spaces\n' > "$TMP/ocnus-fails.space-ls"
    out=$(post_act "$path" "{\"space\":\"shop\",\"card\":\"$card\"}")
    [ "$(answer_status "$out")" = 502 ] && [ "$(answer_body "$out" | jq -r .error)" = 'could not read the spaces' ] ||
      fail "$path does not say what a failed space ls said: $out"
    [ "$(ocnus_args)" = '[space][ls][--json]' ] || fail "$path ran more than space ls once it failed: $(ocnus_args)"
    rm -f "$TMP/ocnus-fails.space-ls"
    : > "$TMP/ocnus-args.log"
    printf 'ocnus: could not read the hand-offs\n' > "$TMP/ocnus-fails.task-log"
    out=$(post_act "$path" "{\"space\":\"shop\",\"card\":\"$card\"}")
    [ "$(answer_status "$out")" = 502 ] && [ "$(answer_body "$out" | jq -r .error)" = 'could not read the hand-offs' ] ||
      fail "$path does not say what a failed task log said: $out"
    [ "$(ocnus_args)" = '[space][ls][--json]
[task][log][shop][--json]' ] || fail "$path ran more than space ls and task log once task log failed: $(ocnus_args)"
    rm -f "$TMP/ocnus-fails.task-log"
  done
  [ ! -s "$TMP/server.err" ] || fail "the server printed on stderr: $(cat "$TMP/server.err")"
  web_cleanup
}

# POST /api/start, /api/resume and /api/close run nothing for a card where
# `task log <space> --json`, read just before, says the card list would not
# offer it, as a page that has not read the log since another page started
# the card would: a start of a card running or parked, a resume of a card
# not parked, and a close of a card the log gives no Close, or whose close
# waits already. Each is refused with 409, and why.
case_web_server_starts_resumes_or_closes_only_as_the_log_allows() {
  local out item path card want
  web_repo || return
  stub_ocnus_for_web
  answer_spaces
  act_log
  start_server || { web_cleanup; return; }

  for item in \
    "/api/start|abc-5|abc-5 is started already: its agent is running. Nothing was run." \
    "/api/start|WEB-7|WEB-7 is started already: it is parked, and Resume continues it. Nothing was run." \
    "/api/resume|ABC-5|ABC-5 is not parked, so there is no session of it to resume: its agent is running. Nothing was run." \
    "/api/resume|ABC-3|ABC-3 is not parked, so there is no session of it to resume. Nothing was run." \
    "/api/close|ABC-8|ABC-8 has no session to close now: the log gives it no Close. Nothing was run." \
    "/api/close|ABC-3|ABC-3 has no session to close now: the log gives it no Close. Nothing was run." \
    "/api/close|ABC-6|a close waits for ABC-6 already. Nothing was run."; do
    IFS='|' read -r path card want <<< "$item"
    : > "$TMP/ocnus-args.log"
    out=$(post_act "$path" "{\"space\":\"shop\",\"card\":\"$card\"}")
    [ "$(answer_status "$out")" = 409 ] && [ "$(answer_body "$out" | jq -r .error)" = "$want" ] ||
      fail "$path of $card was not refused with 409, saying why: $out"
    [ "$(ocnus_args)" = '[space][ls][--json]
[task][log][shop][--json]' ] || fail "$path of $card ran more than space ls and task log: $(ocnus_args)"
  done
  printf 'not JSON\n' > "$TMP/ocnus-says.task-log"
  out=$(post_act /api/start '{"space":"shop","card":"ABC-3"}')
  [ "$(answer_status "$out")" = 502 ] && [ "$(answer_body "$out" | jq -r .error)" = "ocnus did not give the space's hand-offs as JSON. Nothing was run." ] ||
    fail "a log that is not JSON did not stop the start, saying so: $out"
  case $(ocnus_calls) in *'task new'*) fail "a refused start ran task new: $(ocnus_calls)" ;; esac
  [ ! -s "$TMP/server.err" ] || fail "the server printed on stderr: $(cat "$TMP/server.err")"
  web_cleanup
}

# One start, resume or close runs at a time for a card, from every page that
# asks: while `task new` runs for ABC-3, another start of it, in any case,
# and a close of it are refused with 409, saying a start of it is under way,
# and run nothing, while a start of another card runs. Once it has ended, a
# start of ABC-3 runs again.
case_web_server_runs_one_start_resume_or_close_of_a_card_at_a_time() {
  local out item first
  web_repo || return
  stub_ocnus_for_web
  answer_spaces
  act_log
  printf 'Started.\n' > "$TMP/ocnus-says.task-new"
  printf '2\n' > "$TMP/ocnus-sleeps.task-new"
  start_server || { web_cleanup; return; }

  post_act /api/start '{"space":"shop","card":"ABC-3"}' > "$TMP/first.out" &
  first=$!
  web_waits 50 grep -q '^task new shop ABC-3' "$TMP/ocnus-calls.log" || fail "the first start did not run task new: $(ocnus_calls)"
  for item in '/api/start|{"space":"shop","card":"abc-3"}' '/api/close|{"space":"shop","card":"ABC-3"}'; do
    out=$(post_act "${item%%|*}" "${item#*|}")
    [ "$(answer_status "$out")" = 409 ] || fail "${item%%|*} of ABC-3 was not refused while a start of it ran: $out"
    case $(answer_body "$out" | jq -r .error) in
      'a start of '*' is under way already, from this page or another. Nothing was run.') ;;
      *) fail "the refusal of ${item%%|*} does not say a start of the card is under way: $out" ;;
    esac
  done
  out=$(post_act /api/start '{"space":"shop","card":"ABC-4"}')
  [ "$(answer_status "$out")" = 200 ] || fail "a start of another card was held up: $out"
  wait "$first"
  [ "$(answer_status "$(cat "$TMP/first.out")")" = 200 ] || fail "the first start did not end well: $(cat "$TMP/first.out")"
  [ "$(grep -c '^task new' "$TMP/ocnus-calls.log")" = 2 ] || fail "task new did not run once for each card: $(ocnus_calls)"
  rm -f "$TMP/ocnus-sleeps.task-new"
  out=$(post_act /api/start '{"space":"shop","card":"ABC-3"}')
  [ "$(answer_status "$out")" = 200 ] || fail "a start of ABC-3 was refused once the first had ended: $out"
  [ ! -s "$TMP/server.err" ] || fail "the server printed on stderr: $(cat "$TMP/server.err")"
  web_cleanup
}

# An answer takes its card as a start, a resume and a close do, since an
# answer of a parked card's question resumes its session: while `task
# resume` runs for WEB-7, an answer of WEB-7's question is refused with 409,
# saying a resume of it is under way, and runs no task answer, while an
# answer of another card's question runs. While `task answer` runs for
# WEB-7, a resume of it, a start, a close and another answer of it are
# refused, saying an answer of it is under way. A message to WEB-7's agent
# takes the card the same way: it is refused while the resume runs, and
# while `task tell` runs for WEB-7, a resume and an answer of it are
# refused, saying a message of it is under way. Once each has ended, WEB-7
# can be resumed again.
case_web_server_runs_an_answer_and_a_resume_of_a_card_one_at_a_time() {
  local out item first answer='{"space":"site","card":"web-7","question":"43","answer":"approve"}'
  web_repo || return
  stub_ocnus_for_web
  answer_spaces
  act_log
  printf 'Resumed.\n' > "$TMP/ocnus-says.task-resume"
  printf '2\n' > "$TMP/ocnus-sleeps.task-resume"
  start_server || { web_cleanup; return; }

  post_act /api/resume '{"space":"site","card":"WEB-7"}' > "$TMP/first.out" &
  first=$!
  web_waits 50 grep -q '^task resume site WEB-7' "$TMP/ocnus-calls.log" || fail "the resume did not run task resume: $(ocnus_calls)"
  out=$(post_answer "$answer")
  [ "$(answer_status "$out")" = 409 ] &&
    [ "$(answer_body "$out" | jq -r .error)" = 'a resume of web-7 is under way already, from this page or another. Nothing was sent.' ] ||
    fail "an answer of WEB-7 was not refused while a resume of it ran, saying so: $out"
  out=$(post_tell '{"space":"site","card":"WEB-7","text":"Go on."}')
  [ "$(answer_status "$out")" = 409 ] &&
    [ "$(answer_body "$out" | jq -r .error)" = 'a resume of WEB-7 is under way already, from this page or another. Nothing was typed.' ] ||
    fail "a message to WEB-7 was not refused while a resume of it ran, saying so: $out"
  out=$(post_answer '{"space":"site","card":"WEB-9","question":"50","answer":"approve"}')
  [ "$(answer_status "$out")" = 200 ] || fail "an answer of another card was held up by the resume: $out"
  wait "$first"
  [ "$(answer_status "$(cat "$TMP/first.out")")" = 200 ] || fail "the resume did not end well: $(cat "$TMP/first.out")"
  [ "$(grep -c '^task answer site' "$TMP/ocnus-calls.log")" = 1 ] || fail "task answer did not run for WEB-9 alone: $(ocnus_calls)"
  rm -f "$TMP/ocnus-sleeps.task-resume"

  : > "$TMP/ocnus-calls.log"
  printf '2\n' > "$TMP/ocnus-sleeps.task-answer"
  post_answer "$answer" > "$TMP/first.out" &
  first=$!
  web_waits 50 grep -q '^task answer site web-7' "$TMP/ocnus-calls.log" || fail "the answer did not run task answer: $(ocnus_calls)"
  for item in '/api/resume|{"space":"site","card":"WEB-7"}' '/api/start|{"space":"site","card":"WEB-7"}' '/api/close|{"space":"site","card":"WEB-7"}'; do
    out=$(post_act "${item%%|*}" "${item#*|}")
    [ "$(answer_status "$out")" = 409 ] &&
      [ "$(answer_body "$out" | jq -r .error)" = 'an answer of WEB-7 is under way already, from this page or another. Nothing was run.' ] ||
      fail "${item%%|*} of WEB-7 was not refused while an answer of it ran, saying so: $out"
  done
  out=$(post_answer '{"space":"site","card":"WEB-7","question":"44","answer":"approve"}')
  [ "$(answer_status "$out")" = 409 ] || fail "a second answer of WEB-7 was not refused while the first ran: $out"
  wait "$first"
  [ "$(answer_status "$(cat "$TMP/first.out")")" = 200 ] || fail "the answer did not end well: $(cat "$TMP/first.out")"
  case $(ocnus_calls) in *'task resume'* | *'task new'* | *'task close'*) fail "a refused request ran ocnus: $(ocnus_calls)" ;; esac
  [ "$(grep -c '^task answer' "$TMP/ocnus-calls.log")" = 1 ] || fail "task answer ran more than once: $(ocnus_calls)"
  rm -f "$TMP/ocnus-sleeps.task-answer"

  : > "$TMP/ocnus-calls.log"
  printf '2\n' > "$TMP/ocnus-sleeps.task-tell"
  post_tell '{"space":"site","card":"web-7","text":"Go on."}' > "$TMP/first.out" &
  first=$!
  web_waits 50 grep -q '^task tell site web-7' "$TMP/ocnus-calls.log" || fail "the message did not run task tell: $(ocnus_calls)"
  out=$(post_act /api/resume '{"space":"site","card":"WEB-7"}')
  [ "$(answer_status "$out")" = 409 ] &&
    [ "$(answer_body "$out" | jq -r .error)" = 'a message of WEB-7 is under way already, from this page or another. Nothing was run.' ] ||
    fail "a resume of WEB-7 was not refused while a message to it ran, saying so: $out"
  out=$(post_answer '{"space":"site","card":"WEB-7","question":"44","answer":"approve"}')
  [ "$(answer_status "$out")" = 409 ] &&
    [ "$(answer_body "$out" | jq -r .error)" = 'a message of WEB-7 is under way already, from this page or another. Nothing was sent.' ] ||
    fail "an answer of WEB-7 was not refused while a message to it ran, saying so: $out"
  wait "$first"
  [ "$(answer_status "$(cat "$TMP/first.out")")" = 200 ] || fail "the message did not end well: $(cat "$TMP/first.out")"
  case $(ocnus_calls) in *'task resume'* | *'task answer'*) fail "a request refused while a message ran ran ocnus: $(ocnus_calls)" ;; esac
  rm -f "$TMP/ocnus-sleeps.task-tell"
  out=$(post_act /api/resume '{"space":"site","card":"WEB-7"}')
  [ "$(answer_status "$out")" = 200 ] || fail "a resume of WEB-7 was refused once the answer had ended: $out"
  [ ! -s "$TMP/server.err" ] || fail "the server printed on stderr: $(cat "$TMP/server.err")"
  web_cleanup
}

# --- another machine's questions and cards, through the relay ----------------------

# GET /api/asks, /api/cards and /api/log on mac-a's server, with
# machine=mac-b, ask mac-b's own server, at the address mac-a's `ocnus web
# machines --json` gives it, and answer what mac-b answered, as it is: mac-b's
# stand-in ocnus runs the route's command, and mac-a's runs none of it, only
# the one web machines that finds mac-b, for every route. machine=mac-a runs
# mac-a's own, as with no machine. A row each. GET /api/card and /api/brief,
# with and without refresh=1, pass their space, card and refresh on to
# mac-b's server, whose ocnus runs what its own page's would, a row each, and
# two briefs of two cards asked at once are each asked of mac-b. A command
# that fails on mac-b gives its 502 and what mac-b's ocnus said, as mac-b
# answered them.
case_web_server_relays_a_read_to_another_machine() {
  local row path cmd out body first
  web_repo || return
  two_servers || { web_cleanup; return; }
  for row in '/api/asks|task asks --all --json' '/api/cards|task ls --all --json' '/api/log|task log --all --json'; do
    path=${row%%|*} cmd=${row#*|}
    printf '{"from":"mac-b","route":"%s"}\n' "$path" > "$TMP/mac-b/ocnus-says"
    printf '{"from":"mac-a","route":"%s"}\n' "$path" > "$TMP/ocnus-says"
    : > "$TMP/mac-b/ocnus-calls.log"
    out=$(web_ask GET "$SERVER_PORT" "$path?machine=mac-b" 'X-Ocnus-Web: 1')
    [ "$(answer_status "$out")" = 200 ] && [ "$(answer_body "$out")" = "$(cat "$TMP/mac-b/ocnus-says")" ] ||
      fail "$path with machine=mac-b did not give what mac-b's ocnus printed: $out"
    case $(answer_headers "$out") in *'"application/json'*) ;; *) fail "$path from mac-b is not JSON: $out" ;; esac
    [ "$(answer_headers "$out" | jq -r '[."x-ocnus-relay", ."x-ocnus-shares"] | map(. // "none") | join(" ")')" = 'mac-b 2' ] || fail "$path from mac-b does not carry the relay's mark for mac-b: $out"
    [ "$(cat "$TMP/mac-b/ocnus-calls.log")" = "$cmd" ] || fail "mac-b's ocnus did not run $cmd alone for $path: $(cat "$TMP/mac-b/ocnus-calls.log")"
    ! grep -qxF -- "$cmd" "$TMP/ocnus-calls.log" || fail "mac-a's ocnus ran $cmd for $path of mac-b: $(ocnus_calls)"
    out=$(web_ask GET "$SERVER_PORT" "$path?machine=mac-a" 'X-Ocnus-Web: 1')
    [ "$(answer_status "$out")" = 200 ] && [ "$(answer_body "$out")" = "$(cat "$TMP/ocnus-says")" ] ||
      fail "$path with machine=mac-a did not give what mac-a's own ocnus printed: $out"
    [ "$(tail -n 1 "$TMP/ocnus-calls.log")" = "$cmd" ] || fail "$path with machine=mac-a did not run $cmd on mac-a: $(ocnus_calls)"
    [ "$(answer_headers "$out" | jq -r '[."x-ocnus-relay", ."x-ocnus-shares"] | map(. // "none") | join(" ")')" = 'none none' ] || fail "$path with machine=mac-a carries the relay's mark: $out"
    [ "$(cat "$TMP/mac-b/ocnus-calls.log")" = "$cmd" ] || fail "$path with machine=mac-a ran something on mac-b: $(cat "$TMP/mac-b/ocnus-calls.log")"
  done
  [ "$(grep -c '^web machines --json$' "$TMP/ocnus-calls.log")" = 1 ] ||
    fail "mac-a's ocnus did not run web machines once, for every route: $(ocnus_calls)"
  printf '%s\n' '{"spaces":[{"name":"shop","folder":"/s/shop","repos":["api"]}],"dashboard":{"folder":"/s/dashboard"}}' \
    > "$TMP/mac-b/ocnus-says.space-ls"
  printf '{"from":"mac-b"}\n' > "$TMP/mac-b/ocnus-says"
  : > "$TMP/ocnus-calls.log"
  while IFS='|' read -r path cmd body; do
    : > "$TMP/mac-b/ocnus-calls.log"
    out=$(web_ask GET "$SERVER_PORT" "$path&machine=mac-b" 'X-Ocnus-Web: 1')
    [ "$(answer_status "$out")" = 200 ] && [ "$(answer_body "$out")" = "$body" ] ||
      fail "$path with machine=mac-b did not give what mac-b's server gives for it: $out"
    [ "$(answer_headers "$out" | jq -r '[."x-ocnus-relay", ."x-ocnus-shares"] | map(. // "none") | join(" ")')" = 'mac-b 2' ] || fail "$path from mac-b does not carry the relay's mark for mac-b: $out"
    [ "$(grep -v '^space ls' "$TMP/mac-b/ocnus-calls.log" | sort | paste -sd ';' -)" = "$cmd" ] ||
      fail "mac-b's ocnus did not run $cmd for $path: $(cat "$TMP/mac-b/ocnus-calls.log")"
  done <<'ROWS'
/api/card?space=shop&card=ABC-3|linear read ABC-3 --json;task events shop ABC-3 --json;task log shop ABC-3 --json|{"log":{"from":"mac-b"},"events":{"from":"mac-b"},"linear":{"from":"mac-b"}}
/api/brief?space=shop&card=ABC-3|task brief shop ABC-3 --json|{"from":"mac-b"}
/api/brief?space=shop&card=ABC-3&refresh=1|task brief shop ABC-3 --json --refresh|{"from":"mac-b"}
ROWS
  [ -z "$(ocnus_calls)" ] || fail "a relayed card's view or brief ran ocnus on mac-a: $(ocnus_calls)"
  : > "$TMP/mac-b/ocnus-calls.log"
  printf '1\n' > "$TMP/mac-b/ocnus-sleeps.task-brief"
  web_ask GET "$SERVER_PORT" '/api/brief?space=shop&card=ABC-3&machine=mac-b' 'X-Ocnus-Web: 1' > "$TMP/first.out" &
  first=$!
  out=$(web_ask GET "$SERVER_PORT" '/api/brief?space=shop&card=ABC-4&machine=mac-b' 'X-Ocnus-Web: 1')
  wait "$first"
  [ "$(answer_status "$out")" = 200 ] && [ "$(answer_status "$(cat "$TMP/first.out")")" = 200 ] ||
    fail "two briefs asked of mac-b at once did not both end well: $out $(cat "$TMP/first.out")"
  [ "$(grep '^task brief' "$TMP/mac-b/ocnus-calls.log" | sort | paste -sd ';' -)" = 'task brief shop ABC-3 --json;task brief shop ABC-4 --json' ] ||
    fail "two briefs of two cards asked at once were not each asked of mac-b: $(cat "$TMP/mac-b/ocnus-calls.log")"
  rm -f "$TMP/mac-b/ocnus-sleeps.task-brief"
  printf 'ocnus: no space could be read\n' > "$TMP/mac-b/ocnus-fails"
  : > "$TMP/ocnus-calls.log"
  out=$(web_ask GET "$SERVER_PORT" '/api/asks?machine=mac-b' 'X-Ocnus-Web: 1')
  [ "$(answer_status "$out")" = 502 ] && [ "$(answer_body "$out")" = '{"error":"no space could be read"}' ] &&
    [ "$(answer_headers "$out" | jq -r '[."x-ocnus-relay", ."x-ocnus-shares"] | map(. // "none") | join(" ")')" = 'mac-b 2' ] ||
    fail "a command that failed on mac-b did not give mac-b's 502 and what its ocnus said, as it is, with the relay's mark: $out"
  [ -z "$(ocnus_calls)" ] || fail "a relay ran ocnus on mac-a once web machines had found mac-b: $(ocnus_calls)"
  [ ! -s "$TMP/server.err" ] && [ ! -s "$TMP/mac-b/server.err" ] ||
    fail "a server printed on stderr: $(cat "$TMP/server.err" "$TMP/mac-b/server.err")"
  web_cleanup
}

# POST /api/answer, /api/start, /api/resume and /api/close on mac-a's
# server, with "machine":"mac-b" in the body, pass the body on to mac-b's
# own server, which runs `task answer`, `task new --no-focus`, `task resume
# --no-focus` or `task close --detach` on mac-b's stand-in ocnus alone, with
# the arguments as they came, once its own space ls and log say so; mac-a
# answers what mac-b answered, with the relay's mark, and its own ocnus runs
# nothing but the web machines that finds mac-b. A row each.
# "machine":"mac-a" runs the answer on mac-a, as with no machine. Where
# mac-b's task answer refuses the answer, saying mac-c holds the card, mac-a
# answers mac-b's 502 with those words, and neither stand-in runs anything
# more. A POST that mac-b's server gets passed on from another machine, which
# names yet another, is refused there with 400, and nothing runs, so that a
# POST is passed on once at most.
case_web_server_relays_an_answer_start_resume_and_close() {
  local item path body log want said out f held ran
  web_repo || return
  two_servers || { web_cleanup; return; }
  answer_spaces
  act_log
  printf 'Started ABC-3.\n' > "$TMP/ocnus-says.task-new"
  printf 'Resumed WEB-7.\n' > "$TMP/ocnus-says.task-resume"
  printf 'Closed ABC-5.\n' > "$TMP/ocnus-says.task-close"
  for f in space-ls task-answer task-log task-new task-resume task-close; do cp "$TMP/ocnus-says.$f" "$TMP/mac-b/ocnus-says.$f"; done
  for item in \
    '/api/answer|{"space":"shop","card":"ABC-3","question":"43","answer":"my own words","machine":"mac-b"}||[task][answer][shop][ABC-3][43][my own words]|Sent your answer to the agent.' \
    '/api/start|{"space":"shop","card":"ABC-3","machine":"mac-b"}|[task][log][shop][--json]|[task][new][shop][ABC-3][--no-focus]|Started ABC-3.' \
    '/api/resume|{"space":"site","card":"WEB-7","machine":"mac-b"}|[task][log][site][--json]|[task][resume][site][WEB-7][--no-focus]|Resumed WEB-7.' \
    '/api/close|{"space":"shop","card":"ABC-5","machine":"mac-b"}|[task][log][shop][--json]|[task][close][shop][ABC-5][--detach]|Closed ABC-5.'; do
    IFS='|' read -r path body log want said <<< "$item"
    : > "$TMP/ocnus-args.log"
    : > "$TMP/mac-b/ocnus-args.log"
    out=$(post_act "$path" "$body")
    [ "$(answer_status "$out")" = 200 ] && [ "$(answer_body "$out" | jq -r .said)" = "$said" ] ||
      { fail "$path naming mac-b did not give what mac-b's ocnus said: $out"; continue; }
    [ "$(answer_headers "$out" | jq -r '[."x-ocnus-relay", ."x-ocnus-shares"] | map(. // "none") | join(" ")')" = 'mac-b 2' ] ||
      fail "$path naming mac-b does not carry the relay's mark for mac-b: $out"
    ran='[space][ls][--json]'
    [ -z "$log" ] || ran+=$'\n'"$log"
    ran+=$'\n'"$want"
    [ "$(cat "$TMP/mac-b/ocnus-args.log")" = "$ran" ] ||
      fail "$path naming mac-b did not run $want on mac-b alone, once its space and its log said so: $(cat "$TMP/mac-b/ocnus-args.log")"
    [ -z "$(grep -vxF '[web][machines][--json]' "$TMP/ocnus-args.log")" ] || fail "$path naming mac-b ran ocnus on mac-a: $(ocnus_args)"
  done
  : > "$TMP/ocnus-args.log"
  : > "$TMP/mac-b/ocnus-args.log"
  out=$(post_answer '{"space":"shop","card":"ABC-3","question":"43","answer":"approve","machine":"mac-a"}')
  [ "$(answer_status "$out")" = 200 ] && [ "$(ocnus_args)" = '[space][ls][--json]
[task][answer][shop][ABC-3][43][approve]' ] || fail "an answer naming mac-a did not run on mac-a: $out $(ocnus_args)"
  [ ! -s "$TMP/mac-b/ocnus-args.log" ] || fail "an answer naming mac-a ran ocnus on mac-b: $(cat "$TMP/mac-b/ocnus-args.log")"
  held="$(held_says ABC-3 | sed 's/mac-b/mac-c/g') Nothing was sent or merged."
  printf 'ocnus: %s\n' "$held" > "$TMP/mac-b/ocnus-fails.task-answer"
  : > "$TMP/ocnus-args.log"
  : > "$TMP/mac-b/ocnus-args.log"
  out=$(post_answer '{"space":"shop","card":"ABC-3","question":"43","answer":"approve","machine":"mac-b"}')
  [ "$(answer_status "$out")" = 502 ] && [ "$(answer_body "$out" | jq -r .error)" = "$held" ] ||
    fail "an answer naming mac-b of a card mac-c has taken does not give mac-b's 502 and what its ocnus said: $out"
  [ "$(cat "$TMP/mac-b/ocnus-args.log")" = '[space][ls][--json]
[task][answer][shop][ABC-3][43][approve]' ] || fail "mac-b ran more than the task answer it refused: $(cat "$TMP/mac-b/ocnus-args.log")"
  [ -z "$(ocnus_args)" ] || fail "an answer of a card mac-c has taken ran ocnus on mac-a: $(ocnus_args)"
  : > "$TMP/mac-b/ocnus-args.log"
  out=$(web_post "$MAC_B_PORT" /api/start '{"space":"shop","card":"ABC-3","machine":"mac-c"}' 'X-Ocnus-Web: 1' \
    'Content-Type: application/json' 'X-Ocnus-Relayed-By: mac-a')
  [ "$(answer_status "$out")" = 400 ] || fail "a start passed on to mac-b naming mac-c was not refused with 400: $out"
  case $(answer_body "$out" | jq -r .error) in
    *'passed on once at most'*) ;;
    *) fail "a start passed on to mac-b naming mac-c does not say a POST is passed on once at most: $out" ;;
  esac
  [ ! -s "$TMP/mac-b/ocnus-args.log" ] && [ -z "$(ocnus_args)" ] ||
    fail "a start passed on twice ran ocnus: $(cat "$TMP/mac-b/ocnus-args.log") $(ocnus_args)"
  [ ! -s "$TMP/server.err" ] && [ ! -s "$TMP/mac-b/server.err" ] ||
    fail "a server printed on stderr: $(cat "$TMP/server.err" "$TMP/mac-b/server.err")"
  web_cleanup
}

# A read naming mac-b, once mac-b's server has stopped, answers 504 within 5
# seconds, with "reach": false and an error that says mac-b is out of reach,
# and the relay's mark, and runs nothing on mac-a but the web machines that
# finds mac-b. So does an answer naming mac-b, whose error says too that
# nothing was sent, and runs nothing on mac-a.
case_web_server_says_a_machine_is_out_of_reach() {
  local out pid start
  web_repo || return
  two_servers || { web_cleanup; return; }
  pid=$(cat "$TMP/mac-b/server.pid")
  kill "$pid"
  wait "$pid" 2>/dev/null
  start=$SECONDS
  out=$(web_ask GET "$SERVER_PORT" '/api/asks?machine=mac-b' 'X-Ocnus-Web: 1')
  [ $((SECONDS - start)) -le 5 ] || fail "a read of mac-b out of reach took $((SECONDS - start))s, more than 5"
  [ "$(answer_status "$out")" = 504 ] || fail "a read of mac-b out of reach did not answer 504: $out"
  [ "$(answer_body "$out" | jq -c .reach)" = false ] || fail "a read of mac-b out of reach did not say reach false: $out"
  [ "$(answer_headers "$out" | jq -r '[."x-ocnus-relay", ."x-ocnus-shares"] | map(. // "none") | join(" ")')" = 'mac-b 2' ] || fail "a read of mac-b out of reach does not carry the relay's mark: $out"
  case $(answer_body "$out" | jq -r .error) in
    'mac-b is out of reach: '*) ;;
    *) fail "a read of mac-b out of reach did not say mac-b is out of reach: $out" ;;
  esac
  [ "$(ocnus_calls)" = 'web machines --json' ] || fail "mac-a's ocnus ran more than the web machines that finds mac-b: $(ocnus_calls)"
  : > "$TMP/ocnus-calls.log"
  start=$SECONDS
  out=$(web_post "$SERVER_PORT" /api/answer '{"space":"shop","card":"ABC-3","question":"43","answer":"approve","machine":"mac-b"}' \
    'X-Ocnus-Web: 1' 'Content-Type: application/json')
  [ $((SECONDS - start)) -le 5 ] || fail "an answer to mac-b out of reach took $((SECONDS - start))s, more than 5"
  [ "$(answer_status "$out")" = 504 ] && [ "$(answer_body "$out" | jq -c .reach)" = false ] ||
    fail "an answer to mac-b out of reach did not answer 504 with reach false: $out"
  case $(answer_body "$out" | jq -r .error) in
    'mac-b is out of reach: '*' Nothing was sent.') ;;
    *) fail "an answer to mac-b out of reach did not say mac-b is out of reach and nothing was sent: $out" ;;
  esac
  [ -z "$(ocnus_calls)" ] || fail "an answer to mac-b out of reach ran ocnus on mac-a: $(ocnus_calls)"
  web_cleanup
}

# mac-a's server relays only a read of the questions, the cards, the log, a
# card's view or its brief, and an answer, a start, a resume or a close, of
# a machine web machines found, for a request that carries the page's header
# and, for a POST, that passes every check a POST of the page's own does: a
# read naming a machine web machines does not list, a name no machine may
# have, two machines, the agent's terminal and the host's readings naming
# mac-b, an answer naming mac-b in its query, a message naming mac-b in its
# body, an answer naming mac-b in its body from another site's page, not
# sent as JSON, or of more than 64 KB, an answer naming a machine web
# machines does not list, or a name no machine may have, in its body, and a
# read naming mac-b without the page's header, are each refused with a 4xx
# and why, a row each, and none runs anything on mac-b, nor on mac-a but the web
# machines that looks the machine up. The page's own requests, which name no
# machine, are refused as before by the cases above.
case_web_server_relays_nothing_it_would_refuse() {
  local method path body want why out
  web_repo || return
  two_servers || { web_cleanup; return; }
  answer_spaces
  while IFS='|' read -r method path body want why; do
    : > "$TMP/ocnus-calls.log"
    case $method in
      GET) out=$(web_ask GET "$SERVER_PORT" "$path" 'X-Ocnus-Web: 1') ;;
      BARE) out=$(web_ask GET "$SERVER_PORT" "$path") ;;
      POST) out=$(web_post "$SERVER_PORT" "$path" "$body" 'X-Ocnus-Web: 1' 'Content-Type: application/json') ;;
      SITE) out=$(web_post "$SERVER_PORT" "$path" "$body" 'X-Ocnus-Web: 1' 'Content-Type: application/json' 'Origin: https://evil.example') ;;
      TEXT) out=$(web_post "$SERVER_PORT" "$path" "$body" 'X-Ocnus-Web: 1' 'Content-Type: text/plain') ;;
      BIG)
        body=$(printf '{"space":"shop","card":"ABC-3","question":"43","answer":"%s","machine":"mac-b"}' "$(head -c 70000 /dev/zero | tr '\0' a)")
        out=$(web_post "$SERVER_PORT" "$path" "$body" 'X-Ocnus-Web: 1' 'Content-Type: application/json') ;;
    esac
    [ "$(answer_status "$out")" = "$want" ] || { fail "$method $path ${body:0:200} did not get $want: $out"; continue; }
    case $(answer_body "$out" | jq -r .error) in
      *"$why"*) ;;
      *) fail "$method $path ${body:0:200} did not say why: $out" ;;
    esac
    case "$path $body" in
      *mac-z*) [ "$(ocnus_calls)" = 'web machines --json' ] || fail "$method $path ran more than web machines on mac-a: $(ocnus_calls)" ;;
      *) [ -z "$(ocnus_calls)" ] || fail "$method $path ${body:0:200} ran ocnus on mac-a: $(ocnus_calls)" ;;
    esac
  done <<'ROWS'
GET|/api/asks?machine=mac-z||400|no machine called mac-z has been found on the tailnet
GET|/api/asks?machine=two%20words||400|'two words' is not a machine's name
GET|/api/asks?machine=mac-b&machine=mac-a||400|one machine at most
GET|/api/screen?space=shop&card=ABC-3&machine=mac-b||400|GET /api/screen for mac-b is refused
GET|/api/host?machine=mac-b||400|GET /api/host for mac-b is refused
POST|/api/answer?machine=mac-b|{"space":"shop","card":"ABC-3","question":"43","answer":"yes"}|400|POST /api/answer for mac-b is refused
POST|/api/tell|{"space":"shop","card":"ABC-3","text":"go on","machine":"mac-b"}|400|runs a message on mac-a alone, and this one names mac-b
SITE|/api/answer|{"space":"shop","card":"ABC-3","question":"43","answer":"yes","machine":"mac-b"}|403|from another site's page is refused
SITE|/api/close|{"space":"shop","card":"ABC-5","machine":"mac-b"}|403|from another site's page is refused
TEXT|/api/answer|{"space":"shop","card":"ABC-3","question":"43","answer":"yes","machine":"mac-b"}|415|takes JSON alone
BIG|/api/answer||413|holds 64 KB at most
POST|/api/answer|{"space":"shop","card":"ABC-3","question":"43","answer":"yes","machine":"mac-z"}|400|no machine called mac-z has been found on the tailnet
POST|/api/start|{"space":"shop","card":"ABC-3","machine":"two words"}|400|'two words' is not a machine's name
BARE|/api/asks?machine=mac-b||403|X-Ocnus-Web
ROWS
  [ ! -s "$TMP/mac-b/ocnus-calls.log" ] || fail "a refused request ran ocnus on mac-b: $(cat "$TMP/mac-b/ocnus-calls.log")"
  web_cleanup
}

# --- what it needs ---------------------------------------------------------------

# On a machine that `ocnus install` gave no name, or whose file holds no name
# a machine may have, ocnus web says to run ocnus install to name it, exits
# non-zero and serves nothing: it asks Tailscale nothing and starts no
# server.
case_web_needs_the_machines_name() {
  local name code
  web_repo || return
  stub_node
  stub_tailscale Running mac.example.ts.net.
  for name in - '' 'two words'; do
    if [ "$name" = - ]; then rm -f "$HOME/.config/ocnus/machine"; else machine_named "$name"; fi
    code=0
    "$E" web > "$TMP/out" 2> "$TMP/err" || code=$?
    [ "$code" != 0 ] || fail "exited zero with the machine's name '$name'"
    case $(cat "$TMP/err") in
      *'this machine has no name yet'*'served nothing'*'Run ocnus install in a terminal to give it one'*) ;;
      *) fail "with the machine's name '$name', did not say to run ocnus install to name it: $(cat "$TMP/err")" ;;
    esac
  done
  [ -z "$(tailscale_calls)" ] || fail "asked tailscale with no name for the machine: $(tailscale_calls)"
  [ -z "$(node_calls)" ] || fail "started the server with no name for the machine: $(node_calls)"
}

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
  tailscale_serving || { fail "the app's tailscale did not serve: $(tailscale_calls)"; web_cleanup; return; }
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

# The page names the machine that serves it: its title starts with the name
# `ocnus install` gave the machine, so that two machines' pages show
# different names in a browser's tabs, and is the page's own until the name
# is read. index.html has a #machine line in header.top, after the menu
# button, with #machines beside it, above the main pane, which holds the
# questions, the cards and a card's view alike. app.js reads
# /api/machine before anything else, and again within 5 seconds while it
# does not have the name; then it shows the name in #machine and the title,
# and keeps them while a card's view is open.
case_web_page_names_its_machine() {
  local out html
  out=$(view_js 'console.log([pageTitle("mac-a"), pageTitle("mac-b"), pageTitle(null), pageTitle("")].join(" | "));') ||
    { fail "$out"; return; }
  [ "$out" = 'mac-a · ocnus | mac-b · ocnus | ocnus: Needs you | ocnus: Needs you' ] ||
    fail "the title does not start with the machine's name, or is not the page's own without one: $out"
  html=$(cat "$WEB/page/index.html")
  case $html in
    *'<title>ocnus: Needs you</title>'*'<header class="top">
<button type="button" id="menu" '*'</button>
<div class="machine-row">
<p id="machine" hidden></p>
<nav id="machines" aria-label="Other machines" hidden></nav>
</div>
</header>
<div class="panes">'*'<main id="pane">
<h1 id="heading">'*'<div id="list" class="column"></div>'*'<section id="card" class="column" hidden></section>
</main>'*) ;;
    *) fail "index.html has no #machine line, with #machines beside it, in header.top, above the main pane's list and card's view: $html" ;;
  esac
  case $(awk '/^#machine \{/,/^\}/' "$WEB/page/style.css") in
    *'overflow-wrap: anywhere;'*) ;;
    *) fail "a long machine name does not wrap" ;;
  esac
  [ -n "$NODE" ] || { fail "there is no node on the PATH the tests started with, and it takes one to run app.js"; return; }
  page_code
  out=$("$NODE" --input-type=module -e '
    import { pathToFileURL } from "node:url";
    const reads = [];
    const machine = [{ ok: false, status: 502, body: { error: "could not reach it" } }, { ok: true, status: 200, body: { machine: "mac-a" } }];
    globalThis.fetch = async (path) => {
      reads.push(path);
      if (path === "/api/machine") {
        const a = machine.shift();
        return { ok: a.ok, status: a.status, json: async () => a.body };
      }
      const body = path === "/api/asks" || path === "/api/cards" || path === "/api/log" ? { spaces: [] } : {};
      return { ok: true, status: 200, json: async () => body };
    };
    const timers = [];
    globalThis.setTimeout = (f, ms) => { timers.push([f, ms]); return timers.length; };
    globalThis.clearTimeout = () => {};
    globalThis.HTMLTextAreaElement = class {};
    const on = {};
    const el = (id) => ({ textContent: "", className: "", innerHTML: "", hidden: false, setAttribute(n, v) { this[n] = String(v); }, contains: () => false, querySelectorAll: () => [],
      addEventListener: (type, f) => { on[`${id} ${type}`] = f; } });
    const els = Object.fromEntries(["machine", "machines", "host", "heading", "status", "list", "cards", "cards-status", "card-list", "card", "side", "menu", "scrim", "pane"].map((id) => [id, el(id)]));
    els.machine.hidden = true;
    els.card.hidden = true;
    globalThis.document = { title: "ocnus: Needs you", getElementById: (id) => els[id], activeElement: null, visibilityState: "visible",
      addEventListener: () => {} };
    globalThis.window = { addEventListener: () => {}, scrollTo: () => {} };
    globalThis.location = { hash: "", pathname: "/", search: "" };
    globalThis.history = { state: null, pushState: (s) => { history.state = s; }, replaceState: () => {}, back: () => {} };
    const settle = async () => { for (let i = 0; i < 20; i++) await new Promise((r) => setImmediate(r)); };
    const shows = () => [els.machine.textContent || "-", els.machine.hidden, document.title, els.list.hidden, els.card.hidden].join(" ");
    const again = () => timers.filter(([f]) => f.name === "readMachine");
    await import(pathToFileURL(process.argv[1]).href);
    await settle();
    console.log(reads[0], shows());
    console.log(again().length, again().every(([, ms]) => ms <= 5000));
    await again()[0][0]();
    await settle();
    console.log(shows());
    const b = { dataset: { space: "shop", card: "ABC-5" } };
    b.closest = () => b;
    on["card-list click"]({ target: b });
    await settle();
    console.log(shows());
    console.log(again().length, reads.filter((p) => p === "/api/machine").length);' "$TMP/page/app.js" 2>&1) ||
    { fail "app.js did not run: $out"; return; }
  [ "$(sed -n 1p <<< "$out")" = '/api/machine - true ocnus: Needs you false true' ] ||
    fail "the page does not read /api/machine first, or shows a name before it has one: $out"
  [ "$(sed -n 2p <<< "$out")" = '1 true' ] || fail "the page does not read /api/machine again within 5 seconds when it fails: $out"
  [ "$(sed -n 3p <<< "$out")" = 'mac-a false mac-a · ocnus false true' ] ||
    fail "the page does not show the machine's name at its top and in its title above the list: $out"
  [ "$(sed -n 4p <<< "$out")" = 'mac-a false mac-a · ocnus true false' ] ||
    fail "the page does not keep the machine's name at its top and in its title above a card's view: $out"
  [ "$(sed -n 5p <<< "$out")" = '1 2' ] || fail "the page read /api/machine again once it had the name: $out"
}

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
  page_code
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
      const body = path === "/api/asks" ? asks : path === "/api/cards" || path === "/api/log" ? { spaces: [] } : { said: "Sent." };
      return { ok: true, status: 200, json: async () => body };
    };
    globalThis.setTimeout = () => 0;
    globalThis.clearTimeout = () => {};
    globalThis.HTMLTextAreaElement = class {};
    const on = {};
    const docOn = {};
    const el = (id) => ({ textContent: "", className: "", innerHTML: "", hidden: false, setAttribute(n, v) { this[n] = String(v); }, contains: () => false, querySelectorAll: () => [],
      addEventListener: (type, f) => { if (id === "list") on[type] = f; } });
    const els = Object.fromEntries(["machine", "machines", "host", "heading", "status", "list", "cards", "cards-status", "card-list", "card", "side", "menu", "scrim", "pane"].map((id) => [id, el(id)]));
    globalThis.document = { getElementById: (id) => els[id], activeElement: null, visibilityState: "visible",
      addEventListener: (type, f) => { docOn[type] = f; } };
    globalThis.window = { addEventListener: () => {}, scrollTo: () => {} };
    globalThis.location = { hash: "", pathname: "/", search: "" };
    globalThis.history = { state: null, pushState: () => {}, replaceState: () => {}, back: () => {} };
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
# keyOf, with the words typed in each box, until no machine read lists the
# question. The questions are read again as
# soon as an answer has ended, and once a read under way has ended when one
# is.
case_web_page_posts_an_answer_and_reads_again() {
  local app want
  app=$(cat "$WEB/page/app.js")
  for want in 'gone, heading, list, merged, readable } from "./view.js"' 'read("/api/answer", {' 'method: "POST"' \
    'headers: { "Content-Type": "application/json" }' 'headers: { ...HEADERS, ...init.headers }' \
    'space: article.dataset.space, card: article.dataset.card, question: article.dataset.question, answer: value' \
    'if (was === "sending" || was === "sent") return;' 'given.set(key, { state: "sending", label });' \
    'given.set(key, { state: "sent", label });' \
    'given.set(key, { state: "failed", label, said: e?.message ?? String(e), cardsAfter: cardsBegun,' \
    'list(all.asks, all.titles, given, confirming, away(), [...reading.off, ...all.off], holdersOf(away(), all))' 'button[data-answer]' 'addEventListener("submit"' 'e.preventDefault();' \
    'drafts.set(keyOfArticle(article), e.target.value)' 'timer = setTimeout(readAsks, 0);' \
    'const far = holdersOf(away(), m);' 'for (const key of gone(all, given.keys())) {' \
    'if (st.state !== "sending" && !(st.state === "failed" && (heldAway(key, st, far) || cardsRead <= st.cardsAfter))) given.delete(key);' \
    'for (const key of gone(all, drafts.keys())) drafts.delete(key);'; do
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
# the box for the human's own words, and at least 44 pixels high, to tap, and
# so is a card's row, a card on the board, List and Board, a space's pill,
# and a button to another machine's page, and those buttons wrap onto more
# lines, as a card on the board wraps its long words. The board's six
# columns are each at least so wide, and scroll sideways within the board,
# so that the page does not. The agent's terminal in a card's view keeps
# each of its lines, of 110 columns as of fewer, and scrolls sideways within
# itself, in a box that grows no wider than the page, so that the page does
# not scroll sideways. Under it, the box that sends the agent a message is a
# question's box for the human's own words, a column as wide as the box, its
# text 16 pixels, with Send at least 44 pixels high, and a message sent
# wraps its long words. The cards and a card's view are columns of their own,
# below the questions, and a part the page hides shows nothing, whatever its
# rule says.
case_web_page_fits_a_phone() {
  local html css rule out
  html=$(cat "$WEB/page/index.html")
  case $html in
    *'<meta name="viewport" content="width=device-width, initial-scale=1">'*) ;;
    *) fail "index.html has no viewport at the device's width: $html" ;;
  esac
  for want in '<link rel="stylesheet" href="style.css">' '<script type="module" src="app.js"></script>' 'id="list"' \
    '<section id="cards" class="column"' '<div id="card-list" class="space-list"></div>' '<section id="card" class="column" hidden></section>'; do
    case $html in *"$want"*) ;; *) fail "index.html does not have: $want" ;; esac
  done
  rule=$(awk '/^\.card-row \{/,/^\}/' "$WEB/page/style.css")
  case $rule in
    *'font-size: 16px;'*'min-height: 44px;'*) ;;
    *) fail "a card's row is not 16 pixels, and 44 pixels high at least: $rule" ;;
  esac
  rule=$(awk '/^\.board-card \{/,/^\}/' "$WEB/page/style.css")
  case $rule in
    *'font-size: 16px;'*'min-height: 44px;'*'overflow-wrap: anywhere;'*) ;;
    *) fail "a card on the board is not 16 pixels, 44 pixels high at least, and wrapping: $rule" ;;
  esac
  rule=$(awk '/^\.toggle,$/,/^\}/' "$WEB/page/style.css")
  case $rule in
    *'.pill {'*'font-size: 16px;'*'min-height: 44px;'*) ;;
    *) fail "List, Board and a space's pill are not 16 pixels, and 44 pixels high at least: $rule" ;;
  esac
  case $(awk '/^\.view-toggle,$/,/^\}/' "$WEB/page/style.css") in
    *'.pills {'*'flex-wrap: wrap;'*) ;;
    *) fail "List and Board, and the space pills, do not wrap onto more lines" ;;
  esac
  rule=$(awk '/^\.board \{/,/^\}/' "$WEB/page/style.css")
  case $rule in
    *'grid-template-columns: repeat(6, minmax('*'overflow-x: auto;'*) ;;
    *) fail "the board's six columns do not scroll sideways within it: $rule" ;;
  esac
  rule=$(awk '/^\.tests-line \{/,/^\}/' "$WEB/page/style.css")
  case $rule in
    *'font-size: 16px;'*'min-height: 44px;'*) ;;
    *) fail "the tests line is not 16 pixels, and 44 pixels high at least: $rule" ;;
  esac
  rule=$(awk '/^\.machine-link \{/,/^\}/' "$WEB/page/style.css")
  case $rule in
    *'font-size: 16px;'*'min-height: 44px;'*'overflow-wrap: anywhere;'*) ;;
    *) fail "a button to another machine's page is not 16 pixels, 44 pixels high at least, and wrapping: $rule" ;;
  esac
  for rule in '\.machine-row' '#machines'; do
    case $(awk "/^$rule \\{/,/^\\}/" "$WEB/page/style.css") in
      *'flex-wrap: wrap;'*) ;;
      *) fail "$rule does not wrap the buttons to the other machines' pages onto more lines" ;;
    esac
  done
  rule=$(awk '/^\.screen \{/,/^\}/' "$WEB/page/style.css")
  case $rule in
    *'overflow-x: auto;'*'white-space: pre;'*) ;;
    *) fail "the agent's screen does not scroll sideways within itself, its lines as they are: $rule" ;;
  esac
  case $(awk '/^\.ask,$/,/^\}/' "$WEB/page/style.css") in
    *'.box {'*'min-width: 0;'*) ;;
    *) fail "a box, the agent's terminal's among them, may grow wider than the page" ;;
  esac
  out=$(view_js '
    const line = "x".repeat(110);
    const { text } = screenOf({ state: "read", data: { seen: "idle", text: `${line}\n${line}` }, at: null });
    const view = cardView({ space: "shop", card: "ABC-5" }, null, null, null);
    console.log(text === `${line}\n${line}`, view.includes("<pre class=\"screen\" id=\"screen-text\" hidden></pre>"),
      view.includes("<form class=\"words tell\" id=\"tell\" hidden>"));') || { fail "$out"; return; }
  [ "$out" = 'true true true' ] ||
    fail "a terminal 110 columns wide is not drawn as it is, in the <pre> that scrolls sideways, over a question's box for a message: $out"
  rule=$(awk '/^\.tell textarea \{/,/^\}/' "$WEB/page/style.css")
  case $rule in *'font-size: 16px;'*) ;; *) fail "the box that sends the agent a message is not 16 pixels: $rule" ;; esac
  rule=$(awk '/^\.tell \.answer \{/,/^\}/' "$WEB/page/style.css")
  case $rule in *'min-height: 44px;'*) ;; *) fail "Send under the agent's terminal is not 44 pixels high at least: $rule" ;; esac
  rule=$(awk '/^\.tell \.sent \{/,/^\}/' "$WEB/page/style.css")
  case $rule in *'overflow-wrap: anywhere;'*) ;; *) fail "a message sent does not wrap its long words: $rule" ;; esac
  rule=$(awk '/^\.test-run \{/,/^\}/' "$WEB/page/style.css")
  case $rule in
    *'flex-wrap: wrap;'*'overflow-wrap: anywhere;'*) ;;
    *) fail "a test run's row does not wrap: $rule" ;;
  esac
  rule=$(awk '/^\.host-figures \{/,/^\}/' "$WEB/page/style.css")
  case $rule in
    *'flex-wrap: wrap;'*) ;;
    *) fail "the CPU and memory figures do not wrap between each other: $rule" ;;
  esac
  rule=$(awk '/^\.figure \{/,/^\}/' "$WEB/page/style.css")
  case $rule in
    *'white-space: nowrap;'*) ;;
    *) fail "a CPU or memory figure may wrap inside itself: $rule" ;;
  esac
  # A media query, such as the sidebar's from 1024 pixels, gives no part a
  # width.
  css=$(grep -nE '(^|[^-])(min-)?width: *[1-9]' "$WEB/page/style.css" | grep -vE '^[0-9]+:@media ')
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
  case $css in
    *'[hidden] {
  display: none !important;'*) ;;
    *) fail "a part the page hides is not hidden whatever its rule says" ;;
  esac
}

# png_header <file>: a PNG's width, height and colour type, from its IHDR,
# as "<width> <height> <type>", where type 2 is RGB with no alpha, or
# "not a PNG".
png_header() {
  perl -e 'open(my $f, "<:raw", shift) or die "$!\n"; read($f, my $b, 26) == 26 or do { print "not a PNG\n"; exit };
    my ($sig, $type, $w, $h, $depth, $colour) = unpack("a8 x4 a4 N N C C", $b);
    print $sig eq "\x89PNG\r\n\x1a\n" && $type eq "IHDR" ? "$w $h $colour\n" : "not a PNG\n"' "$1"
}

# The page installs on a phone as an app called ocnus (LAB-685). index.html
# links the manifest and the 180-pixel icon iOS takes for the home screen,
# names the app ocnus for iOS, which would otherwise take the title app.js
# sets, opens it full screen with the default status bar, and does not
# reach under the clock and the notch, since its viewport has no
# viewport-fit=cover. It gives a theme colour for light and for dark,
# style.css's --bg in each. The manifest names the app ocnus, opens / as a
# standalone app, scoped to /, and gives a 192 and a 512 icon, the 512 again
# as maskable. Each icon is a PNG of the size the manifest gives it, and
# the 180 one too, with no alpha, since iOS fills what is clear with black.
case_web_page_installs_as_an_app() {
  local html manifest want got size path
  html=$(cat "$WEB/page/index.html")
  for want in '<link rel="manifest" href="manifest.webmanifest">' '<link rel="apple-touch-icon" href="icon-180.png">' \
    '<meta name="apple-mobile-web-app-capable" content="yes">' '<meta name="mobile-web-app-capable" content="yes">' \
    '<meta name="apple-mobile-web-app-title" content="ocnus">' '<meta name="apple-mobile-web-app-status-bar-style" content="default">' \
    '<meta name="theme-color" content="#ffffff" media="(prefers-color-scheme: light)">' \
    '<meta name="theme-color" content="#0d1117" media="(prefers-color-scheme: dark)">'; do
    case $html in *"$want"*) ;; *) fail "index.html does not have: $want" ;; esac
  done
  case $html in *viewport-fit*) fail "index.html reaches under the clock and the notch: $html" ;; esac
  grep -q -- '--bg: #ffffff;' "$WEB/page/style.css" && grep -q -- '--bg: #0d1117;' "$WEB/page/style.css" ||
    fail "the theme colours are not style.css's --bg in light and dark"

  manifest="$WEB/page/manifest.webmanifest"
  got=$(jq -c '[.name, .short_name, .id, .start_url, .scope, .display]' "$manifest" 2>&1)
  [ "$got" = '["ocnus","ocnus","/","/","/","standalone"]' ] || fail "the manifest does not open / as a standalone app called ocnus: $got"
  got=$(jq -c '[.icons[] | [.src, .sizes, .type, (.purpose // "any")]]' "$manifest" 2>&1)
  [ "$got" = '[["icon-192.png","192x192","image/png","any"],["icon-512.png","512x512","image/png","any"],["icon-512.png","512x512","image/png","maskable"]]' ] ||
    fail "the manifest does not give a 192 and a 512 icon, and the 512 as maskable: $got"
  for path in icon-180.png icon-192.png icon-512.png; do
    size=${path#icon-}
    size=${size%.png}
    got=$(png_header "$WEB/page/$path")
    [ "$got" = "$size $size 2" ] || fail "$path is not a $size-pixel PNG with no alpha: $got"
  done
}

# The page's service worker, sw.js, run in node with a stand-in self, caches
# and fetch, keeps the page's own files and nothing else (LAB-685). On
# install it keeps each file of the page, each asked for alone, so that one
# an older server does not serve, as /cpu.js here, fails alone, then takes
# over at once; on activate it deletes the caches of its older copies, and
# no other site's, and claims the open pages. Each file is asked of the
# network first, and what it answers is given and kept, so that a newer
# /app.js takes the place of the one kept, as after an update of ocnus.
# When the network fails, answers with an error, or gives nothing for 3
# seconds, the kept copy is given, and a load of the page, whatever its
# path, is given the kept /. A request under /api/, a POST, and a GET of
# another site are left to the network, unanswered by the worker, which
# keeps nothing of them.
case_web_sw_keeps_the_pages_files() {
  local out
  [ -n "$NODE" ] || { fail "there is no node on the PATH the tests started with, and it takes one to run sw.js"; return; }
  out=$("$NODE" -e '
    const vm = require("node:vm");
    const fs = require("node:fs");
    const ORIGIN = "https://mac-a.example.ts.net";
    const net = new Map([["/", "page 1"], ["/app.js", "app 1"], ["/view.js", "view"], ["/style.css", "css"], ["/order.js", "order"],
      ["/memory.js", "memory"], ["/manifest.webmanifest", "manifest"], ["/icon-180.png", "180"], ["/icon-192.png", "192"], ["/icon-512.png", "512"]]);
    let mode = "up";
    let asked = [];
    const answer = (body, status = 200) => ({ ok: status >= 200 && status < 300, status, body, clone: () => answer(body, status) });
    const fetch = async (path) => {
      asked.push(String(path));
      if (mode === "silent") return new Promise(() => {});
      if (mode === "down") throw new TypeError("Load failed");
      if (mode === "502") return answer("bad gateway", 502);
      return net.has(path) ? answer(net.get(path)) : answer("none", 404);
    };
    const stores = new Map([["ocnus-page-0", new Map([["/", answer("page 0")]])], ["another-app", new Map()]]);
    const store = (name) => {
      if (!stores.has(name)) stores.set(name, new Map());
      const m = stores.get(name);
      return { put: async (key, r) => { m.set(String(key), r); }, match: async (key) => m.get(String(key)) };
    };
    const caches = { open: async (name) => store(name), keys: async () => [...stores.keys()], delete: async (name) => stores.delete(name) };
    const on = {};
    const did = [];
    const self = { location: { origin: ORIGIN }, addEventListener: (type, f) => { on[type] = f; },
      skipWaiting: async () => { did.push("skipWaiting"); }, clients: { claim: async () => { did.push("claim"); } } };
    const timers = [];
    const setTimeout = (f, ms) => { timers.push([f, ms]); return timers.length; };
    vm.runInNewContext(fs.readFileSync(process.argv[1], "utf8"), { self, caches, fetch, URL, setTimeout, clearTimeout: () => {} });
    const settle = async () => { for (let i = 0; i < 50; i++) await new Promise((r) => setImmediate(r)); };
    const lifecycle = async (type) => {
      const waits = [];
      on[type]({ waitUntil: (p) => waits.push(p) });
      await Promise.all(waits);
    };
    const kept = () => [...stores].filter(([name]) => name !== "another-app" && name !== "ocnus-page-0").map(([, m]) => m)[0] ?? new Map();
    const keptNames = () => [...kept().keys()].sort().join(",");
    // What the worker answers a request with: its body, "left" when it leaves
    // it to the network, or "pending" when it has not answered once settled.
    const get = async (path, { method = "GET", reqMode = "cors", origin = ORIGIN, fire = false } = {}) => {
      let given = null;
      on.fetch({ request: { url: origin + path, method, mode: reqMode }, respondWith: (p) => { given = p; }, waitUntil: () => {} });
      if (!given) return "left";
      let body = "pending";
      given.then((r) => { body = r.body; }, (e) => { body = `error ${e.message}`; });
      await settle();
      if (fire) for (const [f, ms] of timers.splice(0)) if (ms === 3000) f();
      await settle();
      return body;
    };
    (async () => {
      await lifecycle("install");
      console.log(keptNames(), did.join(","));
      await lifecycle("activate");
      console.log([...stores.keys()].filter((n) => n !== "ocnus-page-0").length, stores.has("ocnus-page-0"), stores.has("another-app"), did.join(","));
      net.set("/app.js", "app 2");
      net.set("/", "page 2");
      console.log(await get("/app.js"), kept().get("/app.js").body);
      console.log(await get("/", { reqMode: "navigate" }), await get("/index.html", { reqMode: "navigate" }), await get("/?x=1", { reqMode: "navigate" }));
      mode = "down";
      console.log(await get("/", { reqMode: "navigate" }), await get("/app.js"), await get("/style.css"));
      mode = "502";
      console.log(await get("/", { reqMode: "navigate" }), await get("/view.js"));
      mode = "silent";
      timers.length = 0;
      console.log(await get("/", { reqMode: "navigate" }), await get("/", { reqMode: "navigate", fire: true }), await get("/app.js", { fire: true }));
      mode = "up";
      const before = keptNames();
      asked = [];
      for (const [path, opts] of [["/api/asks", {}], ["/api/card?space=shop&card=ABC-5", {}], ["/api/answer", { method: "POST" }],
        ["/api", {}], ["/", { method: "POST", reqMode: "navigate" }], ["/app.js", { origin: "https://evil.example" }]]) {
        console.log(path, opts.method ?? "GET", await get(path, opts));
      }
      console.log(asked.length, keptNames() === before);
    })().catch((e) => console.log("failed", e));' "$WEB/page/sw.js" 2>&1) ||
    { fail "sw.js did not run: $out"; return; }
  [ "$(sed -n 1p <<< "$out")" = '/,/app.js,/icon-180.png,/icon-192.png,/icon-512.png,/manifest.webmanifest,/memory.js,/order.js,/style.css,/view.js skipWaiting' ] ||
    fail "install does not keep each of the page's files, each alone, then take over at once: $out"
  [ "$(sed -n 2p <<< "$out")" = '2 false true skipWaiting,claim' ] ||
    fail "activate does not delete the older copy's cache, and no other, and claim the open pages: $out"
  [ "$(sed -n 3p <<< "$out")" = 'app 2 app 2' ] || fail "a newer file from the network is not given and kept in place of the one kept: $out"
  [ "$(sed -n 4p <<< "$out")" = 'page 2 page 2 page 2' ] || fail "a load of the page, whatever its path, is not given /: $out"
  [ "$(sed -n 5p <<< "$out")" = 'page 2 app 2 css' ] || fail "with the network down, the kept copies are not given: $out"
  [ "$(sed -n 6p <<< "$out")" = 'page 2 view' ] || fail "when the network answers with an error, the kept copies are not given: $out"
  [ "$(sed -n 7p <<< "$out")" = 'pending page 2 app 2' ] ||
    fail "when the network gives nothing, the kept copy is not given at 3 seconds, or before them: $out"
  for want in '/api/asks GET left' '/api/card?space=shop&card=ABC-5 GET left' '/api/answer POST left' '/api GET left' '/ POST left' '/app.js GET left'; do
    grep -qxF -- "$want" <<< "$out" || fail "the worker does not leave it to the network: $want: $out"
  done
  [ "$(sed -n 14p <<< "$out")" = '0 true' ] || fail "the worker asked for or kept something of what it left to the network: $out"
}

# --- the cards, and a card's view ----------------------------------------------

# Each space's open cards, under its name, in the card list's order: the
# running and parked cards first, in agentOrder's order of need, a card
# built on another such card under it, then every other open card that
# `task ls` lists, highest ID first. Each shows its ID, its title, the step it
# stands on, its status in the colour of its mark and how long it has been
# so, as the log gives them, its agent's time first; or its status in Linear
# when the log has no word for it, with no time when the log has no row for
# it. A card the log has that is not open, as one merged, has no row. A space
# whose hand-offs or cards could not be read says what ocnus said, and the
# rest of what was read shows.
case_web_page_lists_each_spaces_cards_in_the_card_lists_order() {
  local out
  out=$(view_order_js "$CARDS_SAMPLE"'
    const spaces = cardsBySpace(log, cards, order, new Map(), asks);
    console.log(spaces.map((s) => `${s.space}: ${s.rows.map((r) => r.id).join(" ")}`).join(" | "));
    console.log(JSON.stringify(spaces.map((s) => s.errors)));
    console.log(spaces[0].rows.map((r) => [r.id, r.stand ?? "-", r.word, r.mark ?? "-", r.time ?? "-", r.depth].join(",")).join(" | "));
    const html = cardList(spaces);
    console.log(html.split("\n")[0]);
    console.log(html.split("\n")[1]);
    console.log(html.split("\n")[2]);
    const on = cardsBySpace({ spaces: [{ space: "a", cards: [{ card: "A-2", stand: "build", running: true, word: "Working", mark: "working",
      need: 3, for: "1m", below: "A-1" }, { card: "A-3", stand: "build", running: true, word: "Odd", mark: "x\" onclick=\"y", need: 3, for: "1m" }] }] },
      null, order);
    console.log(cardList(on));
    console.log(cardsBySpace(null, cards, order).map((s) => `${s.space}: ${s.rows.map((r) => r.id).join(" ")}`).join(" | "));
    console.log(cardList(cardsBySpace(null, null, order)), cardList(cardsBySpace({ spaces: [{ space: "a", cards: [] }] }, null, order)));') ||
    { fail "$out"; return; }
  [ "$(sed -n 1p <<< "$out")" = 'shop: ABC-9 ABC-2 ABC-4 ABC-5 ABC-12 ABC-6 ABC-3 ABC-1 | site: WEB-7 | notes: ' ] ||
    fail "each space's cards are not its open ones, in the card list's order: $(sed -n 1p <<< "$out")"
  [ "$(sed -n 2p <<< "$out")" = "[[],[\"could not read the hand-offs <here>\"],[\"space 'notes' has no Linear team\"]]" ] ||
    fail "a space that could not be read does not say what ocnus said: $(sed -n 2p <<< "$out")"
  [ "$(sed -n 3p <<< "$out")" = 'ABC-9,build,Stuck,stuck,5m,0 | ABC-2,review,Asking,needs-human,40s,0 | ABC-4,pr,Merge?,ready,2h 5m,0 | ABC-5,build,Working,working,12m,1 | ABC-12,-,Todo,-,-,0 | ABC-6,review,Asking,needs-human,1h,0 | ABC-3,-,,-,-,0 | ABC-1,plan,Todo,-,2d 3h,0' ] ||
    fail "a card's step, status, mark and time are not the log's, or its status in Linear: $(sed -n 3p <<< "$out")"
  [ "$(sed -n 4p <<< "$out")" = '<section class="space-cards"><h3 class="space-name">shop</h3><ul class="cards"><li><button type="button" class="card-row" data-space="shop" data-card="ABC-9"><span class="card-name"><span class="id">ABC-9</span> <span class="title">Nine</span></span><span class="line"><span class="stand">build</span> <span class="word stuck">Stuck</span> <span class="for">5m</span> <span class="slices">parent · 0 of 2 done</span></span></button></li><li><button type="button" class="card-row" data-space="shop" data-card="ABC-2"><span class="card-name"><span class="id">ABC-2</span> <span class="title">Two</span></span><span class="line"><span class="stand">review</span> <span class="word needs-human">Asking</span> <span class="agent">parked</span> <span class="for">40s</span></span></button><div class="acts"><div class="buttons"><button type="button" class="answer" data-act="resume" data-space="shop" data-card="ABC-2">Resume</button></div></div></li><li><button type="button" class="card-row" data-space="shop" data-card="ABC-4"><span class="card-name"><span class="id">ABC-4</span> <span class="title">Four</span></span><span class="line"><span class="stand">pr</span> <span class="word ready">Merge?</span> <span class="agent">agent in its tab</span> <span class="for">2h 5m</span></span></button></li><li><button type="button" class="card-row under" data-space="shop" data-card="ABC-5"><span class="card-name"><span class="id">ABC-5</span> <span class="title">Five</span></span><span class="line"><span class="stand">build</span> <span class="word working">Working</span> <span class="for">12m</span></span></button></li><li><button type="button" class="card-row" data-space="shop" data-card="ABC-12"><span class="card-name"><span class="id">ABC-12</span> <span class="title">Twelve</span></span><span class="line"><span class="word">Todo</span></span></button></li><li><button type="button" class="card-row" data-space="shop" data-card="ABC-6"><span class="card-name"><span class="id">ABC-6</span> <span class="title">Six</span></span><span class="line"><span class="stand">review</span> <span class="word needs-human">Asking</span> <span class="agent">no agent</span> <span class="for">1h</span></span></button></li><li><button type="button" class="card-row" data-space="shop" data-card="ABC-3"><span class="card-name"><span class="id">ABC-3</span> <span class="title">Three</span></span><span class="line"><span class="slices">parent · 1 of 3 done</span></span></button></li><li><button type="button" class="card-row" data-space="shop" data-card="ABC-1"><span class="card-name"><span class="id">ABC-1</span> <span class="title">Plan &#60;it&#62;</span></span><span class="line"><span class="stand">plan</span> <span class="word">Todo</span> <span class="for">2d 3h</span></span></button></li></ul></section>' ] ||
    fail "shop's cards do not show as they should: $(sed -n 4p <<< "$out")"
  [ "$(sed -n 5p <<< "$out")" = '<section class="space-cards"><h3 class="space-name">site</h3><p class="error">could not read the hand-offs &#60;here&#62;</p><ul class="cards"><li><button type="button" class="card-row" data-space="site" data-card="WEB-7"><span class="card-name"><span class="id">WEB-7</span> <span class="title">Dark mode</span></span><span class="line"><span class="word">Backlog</span></span></button><div class="acts"><div class="buttons"><button type="button" class="answer" data-act="start" data-space="site" data-card="WEB-7">Start</button></div></div></li></ul></section>' ] ||
    fail "a space whose hand-offs could not be read does not show its cards with what ocnus said: $(sed -n 5p <<< "$out")"
  [ "$(sed -n 6p <<< "$out")" = '<section class="space-cards"><h3 class="space-name">notes</h3><p class="error">space &#39;notes&#39; has no Linear team</p></section>' ] ||
    fail "a space whose cards could not be listed does not say why: $(sed -n 6p <<< "$out")"
  [ "$(sed -n 7p <<< "$out")" = '<section class="space-cards"><h3 class="space-name">a</h3><ul class="cards"><li><button type="button" class="card-row" data-space="a" data-card="A-2"><span class="card-name"><span class="id">A-2</span></span><span class="line"><span class="stand">build</span> <span class="word working">Working</span> <span class="for">1m</span> <span class="on">on A-1</span></span></button></li><li><button type="button" class="card-row" data-space="a" data-card="A-3"><span class="card-name"><span class="id">A-3</span></span><span class="line"><span class="stand">build</span> <span class="word">Odd</span> <span class="for">1m</span></span></button></li></ul></section>' ] ||
    fail "a card built on one with no row does not name it, or a mark that is no mark is a class: $(sed -n 7p <<< "$out")"
  [ "$(sed -n 8p <<< "$out")" = 'shop: ABC-12 ABC-9 ABC-6 ABC-5 ABC-4 ABC-3 ABC-2 ABC-1 | site: WEB-7 | notes: ' ] ||
    fail "the open cards do not show, highest ID first, before the log is read: $(sed -n 8p <<< "$out")"
  [ "$(sed -n 9p <<< "$out")" = '<p class="nothing">No open cards.</p> <section class="space-cards"><h3 class="space-name">a</h3><p class="nothing">No open cards.</p></section>' ] ||
    fail "no cards do not say so: $(sed -n 9p <<< "$out")"
}

# The line of a card's row in a card list's HTML, as a node helper for the
# checks, and the line of a card's view, each "none" when there is none.
LINE_OF='
const line = (html, id) => (html.match(new RegExp(`data-card="${id}"><span class="card-name">.*?<span class="line">(.*?)</span></button>`)) ?? [])[1] ?? "none";
const viewLine = (html) => (html.match(/<p class="line">(.*?)<\/p>/) ?? [])[1] ?? "none";
'

# A card that waits on the human, on its question or on its pull requests,
# says on its row, after its status, whether it is parked, with no agent
# until it is answered, has its agent in its tab to take the answer, or has
# no agent running, and its view says the same. It takes that from its
# question, as `task asks` gives it, since the log's running says only that
# its tab is open, as it is when the tab holds its own shell alone. With no
# question for it, it says what the log can tell: parked, no agent while its
# tab is closed, and its agent in its tab while the agent is blocked there.
# A card that does not wait, one that waits on the question ocnus's watch
# asks, which no agent takes, and one whose log and question do not say
# whether its agent runs, say none of them.
case_web_page_says_whether_a_waiting_card_is_parked() {
  local out
  out=$(view_order_js "$CARDS_SAMPLE$LINE_OF"'
    const spaces = cardsBySpace(log, cards, order, new Map(), asks);
    const html = cardList(spaces);
    for (const id of ["ABC-2", "ABC-4", "ABC-6"]) console.log(line(html, id));
    const row = (id) => spaces[0].rows.find((r) => r.id === id);
    for (const id of ["ABC-2", "ABC-4", "ABC-6"]) console.log(viewLine(cardView({ space: "shop", card: id }, row(id), null, null)));
    console.log(["ABC-5", "ABC-9", "ABC-1", "ABC-3"].some((id) => line(html, id).includes("agent")));
    const logA = { spaces: [{ space: "a", cards: [
      { card: "A-1", step: "start", status: "needs-human", stand: "start", running: false, parked: false, word: "Asking", mark: "needs-human",
        need: 1, for: "2m" },
      { card: "A-2", step: "build", status: "done", stand: "build", running: true, parked: false, word: "Permission", mark: "needs-human",
        need: 1, for: "1m", agent: { state: "blocked", kind: "permission", for: "1m" } },
      { card: "A-3", step: "review", status: "needs-human", stand: "review", word: "Asking", mark: "needs-human", need: 1, for: "1m" },
      { card: "A-4", step: "review", status: "needs-human", stand: "review", running: true, parked: false, word: "Asking", mark: "needs-human",
        need: 1, for: "3m" },
      { card: "A-5", step: "plan", status: "needs-human", stand: "plan", running: true, parked: false, word: "Asking", mark: "needs-human",
        need: 1, for: "4m" }] }] };
    const asksA = { spaces: [{ space: "a", questions: [
      { id: "1", card: "A-1", kind: "choice", step: "start", seconds: 120, text: "Start?", options: ["a"], running: true, parked: false },
      { id: "4", card: "A-4", kind: "choice", step: "review", seconds: 180, text: "Which?", options: ["a"], running: false, parked: false }] }] };
    const spacesA = cardsBySpace(logA, { spaces: [{ space: "a", statuses: [{ name: "In Progress", cards: [{ id: "A-1" }, { id: "A-3" }] }] }] },
      order, new Map(), asksA);
    const other = cardList(spacesA);
    for (const id of ["A-1", "A-2", "A-3", "A-4", "A-5"]) console.log(line(other, id));
    console.log(viewLine(cardView({ space: "a", card: "A-4" }, spacesA[0].rows.find((r) => r.id === "A-4"), null, null)));
    const unread = cardList(cardsBySpace(log, cards, order));
    for (const id of ["ABC-2", "ABC-4", "ABC-6"]) console.log(line(unread, id));') || { fail "$out"; return; }
  [ "$(sed -n 1p <<< "$out")" = '<span class="stand">review</span> <span class="word needs-human">Asking</span> <span class="agent">parked</span> <span class="for">40s</span>' ] ||
    fail "a parked card's row does not say it is parked: $(sed -n 1p <<< "$out")"
  [ "$(sed -n 2p <<< "$out")" = '<span class="stand">pr</span> <span class="word ready">Merge?</span> <span class="agent">agent in its tab</span> <span class="for">2h 5m</span>' ] ||
    fail "a waiting card with its agent in its tab does not say so: $(sed -n 2p <<< "$out")"
  [ "$(sed -n 3p <<< "$out")" = '<span class="stand">review</span> <span class="word needs-human">Asking</span> <span class="agent">no agent</span> <span class="for">1h</span>' ] ||
    fail "a waiting card with no agent running that is not parked does not say so: $(sed -n 3p <<< "$out")"
  [ "$(sed -n 4p <<< "$out")" = "$(sed -n 1p <<< "$out")" ] && [ "$(sed -n 5p <<< "$out")" = "$(sed -n 2p <<< "$out")" ] &&
    [ "$(sed -n 6p <<< "$out")" = "$(sed -n 3p <<< "$out")" ] ||
    fail "a waiting card's view does not say what its row says: $(sed -n 4,6p <<< "$out")"
  [ "$(sed -n 7p <<< "$out")" = false ] || fail "a card that does not wait says where its agent is: $out"
  [ "$(sed -n 8p <<< "$out")" = '<span class="stand">start</span> <span class="word needs-human">Asking</span> <span class="for">2m</span>' ] ||
    fail "a card that waits on the watch's question says where its agent is: $(sed -n 8p <<< "$out")"
  [ "$(sed -n 9p <<< "$out")" = '<span class="stand">build</span> <span class="word needs-human">Permission</span> <span class="agent">agent in its tab</span> <span class="for">1m</span>' ] ||
    fail "a card blocked on a permission prompt does not say its agent is in its tab: $(sed -n 9p <<< "$out")"
  [ "$(sed -n 10p <<< "$out")" = '<span class="stand">review</span> <span class="word needs-human">Asking</span> <span class="for">1m</span>' ] ||
    fail "a card whose log does not say whether its agent runs says where it is: $(sed -n 10p <<< "$out")"
  [ "$(sed -n 11p <<< "$out")" = '<span class="stand">review</span> <span class="word needs-human">Asking</span> <span class="agent">no agent</span> <span class="for">3m</span>' ] ||
    fail "a waiting card whose tab holds only its shell, as its question says, does not say no agent runs: $(sed -n 11p <<< "$out")"
  [ "$(sed -n 12p <<< "$out")" = '<span class="stand">plan</span> <span class="word needs-human">Asking</span> <span class="for">4m</span>' ] ||
    fail "a waiting card whose tab is open, with no question to say whether an agent is in it, says where its agent is: $(sed -n 12p <<< "$out")"
  [ "$(sed -n 13p <<< "$out")" = "$(sed -n 11p <<< "$out")" ] ||
    fail "the view of a waiting card whose tab holds only its shell does not say what its row says: $(sed -n 13p <<< "$out")"
  [ "$(sed -n 14p <<< "$out")" = "$(sed -n 1p <<< "$out")" ] &&
    [ "$(sed -n 15p <<< "$out")" = '<span class="stand">pr</span> <span class="word ready">Merge?</span> <span class="for">2h 5m</span>' ] &&
    [ "$(sed -n 16p <<< "$out")" = "$(sed -n 3p <<< "$out")" ] ||
    fail "before the questions are read, a waiting card does not say only what the log can tell: $(sed -n 14,16p <<< "$out")"
}

# Each question says, after how long it has waited, whether its card is
# parked, so that an answer resumes it, has its agent in its tab to take
# the answer, or has no agent running, as `task asks` says it. The question
# ocnus's watch asks, which no agent takes, and one that does not say
# whether its agent runs, say none of them.
case_web_page_says_whether_a_questions_card_is_parked() {
  local out
  out=$(view_js '
    const q = { id: "44", space: "shop", card: "ABC-2", kind: "choice", step: "review", seconds: 200, text: "Which?", options: ["a", "b"] };
    const meta = (html) => (html.match(/<p class="meta">(.*?)<\/p>/) ?? [])[1] ?? "none";
    console.log(meta(entry({ ...q, running: false, parked: true }, null)));
    console.log(meta(entry({ ...q, running: true, parked: false }, null)));
    console.log(meta(entry({ ...q, running: false, parked: false }, null)));
    console.log(meta(entry({ ...q, step: "start", running: true, parked: false }, null)));
    console.log(meta(entry(q, null)));
    const html = list({ spaces: [{ space: "shop", questions: [{ ...q, running: false, parked: true },
      { ...q, id: "45", card: "ABC-6", running: false, parked: false }] }] }, new Map());
    console.log(html.includes("parked: an answer resumes it"), html.includes("agent not running"));') || { fail "$out"; return; }
  [ "$(sed -n 1p <<< "$out")" = '<span class="kind">Asking</span> <span class="step">review</span> <span class="waited">waited 3m</span> <span class="agent">parked: an answer resumes it</span>' ] ||
    fail "a parked card's question does not say an answer resumes it: $(sed -n 1p <<< "$out")"
  [ "$(sed -n 2p <<< "$out")" = '<span class="kind">Asking</span> <span class="step">review</span> <span class="waited">waited 3m</span> <span class="agent">agent in its tab</span>' ] ||
    fail "a question whose agent is in its tab does not say so: $(sed -n 2p <<< "$out")"
  [ "$(sed -n 3p <<< "$out")" = '<span class="kind">Asking</span> <span class="step">review</span> <span class="waited">waited 3m</span> <span class="agent">agent not running</span>' ] ||
    fail "a question whose agent is not running, and is not parked, does not say so: $(sed -n 3p <<< "$out")"
  [ "$(sed -n 4p <<< "$out")" = '<span class="kind">Asking</span> <span class="step">start</span> <span class="waited">waited 3m</span>' ] ||
    fail "the watch's question says where an agent is: $(sed -n 4p <<< "$out")"
  [ "$(sed -n 5p <<< "$out")" = '<span class="kind">Asking</span> <span class="step">review</span> <span class="waited">waited 3m</span>' ] ||
    fail "a question that does not say whether its agent runs says where it is: $(sed -n 5p <<< "$out")"
  [ "$(sed -n 6p <<< "$out")" = 'true true' ] || fail "the list of questions does not say where each card's agent is: $(sed -n 6p <<< "$out")"
}

# A parent card, one `task ls` names as the parent of an open slice, says on
# its row, and in its view, that it is a parent and how many of its slices
# are done, as `task ls` counts them for each slice. With no status from the
# log, that takes the place of its status in Linear; with its own agent
# running or parked, its step, status and time stay, and the count comes
# after them. A card that is no parent, a slice among them, shows no count,
# and nor does a parent whose counts are not numbers.
case_web_page_shows_a_parents_slices_done() {
  local out
  out=$(view_order_js "$CARDS_SAMPLE$LINE_OF"'
    const spaces = cardsBySpace(log, cards, order);
    const html = cardList(spaces);
    for (const id of ["ABC-3", "ABC-9"]) console.log(line(html, id));
    const row = (id) => spaces[0].rows.find((r) => r.id === id);
    for (const id of ["ABC-3", "ABC-9"]) console.log(viewLine(cardView({ space: "shop", card: id }, row(id), null, null)));
    console.log(["ABC-5", "ABC-4", "ABC-12", "ABC-2", "ABC-1"].some((id) => line(html, id).includes("slices")), html.includes("In Progress"));
    const other = cardList(cardsBySpace({ spaces: [{ space: "a", cards: [
      { card: "A-1", status: "needs-human", stand: "breakdown", running: false, parked: true, word: "Asking", mark: "needs-human",
        need: 1, for: "4m" },
      { card: "A-2", status: "done", stand: "plan", running: false, parked: false, word: null, mark: null, need: null, for: "1d" }] }] },
      { spaces: [{ space: "a", statuses: [{ name: "In Progress", cards: [{ id: "A-1" }, { id: "A-2" },
        { id: "A-4", parent: { id: "a-1", subIssues: 4, done: 3 } }, { id: "A-5", parent: { id: "A-2", subIssues: 2, done: 2 } },
        { id: "A-6", parent: { id: "A-7", subIssues: "3", done: 1 } }, { id: "A-7" }] }] }] }, order));
    for (const id of ["A-1", "A-2", "A-7"]) console.log(line(other, id));') || { fail "$out"; return; }
  [ "$(sed -n 1p <<< "$out")" = '<span class="slices">parent · 1 of 3 done</span>' ] ||
    fail "a parent with no status from the log does not say how many of its slices are done, in place of its status in Linear: $(sed -n 1p <<< "$out")"
  [ "$(sed -n 2p <<< "$out")" = '<span class="stand">build</span> <span class="word stuck">Stuck</span> <span class="for">5m</span> <span class="slices">parent · 0 of 2 done</span>' ] ||
    fail "a parent whose agent is running does not keep its step and status beside its count: $(sed -n 2p <<< "$out")"
  [ "$(sed -n 3p <<< "$out")" = "$(sed -n 1p <<< "$out")" ] && [ "$(sed -n 4p <<< "$out")" = "$(sed -n 2p <<< "$out")" ] ||
    fail "a parent's view does not say what its row says: $(sed -n 3,4p <<< "$out")"
  [ "$(sed -n 5p <<< "$out")" = 'false false' ] || fail "a card that is no parent shows a count, or a parent its status in Linear: $(sed -n 5p <<< "$out")"
  [ "$(sed -n 6p <<< "$out")" = '<span class="stand">breakdown</span> <span class="word needs-human">Asking</span> <span class="agent">parked</span> <span class="for">4m</span> <span class="slices">parent · 3 of 4 done</span>' ] ||
    fail "a parked parent does not keep its step and status beside its count: $(sed -n 6p <<< "$out")"
  [ "$(sed -n 7p <<< "$out")" = '<span class="stand">plan</span> <span class="for">1d</span> <span class="slices">parent · 2 of 2 done</span>' ] ||
    fail "a parent the log has no status for does not show its count in place of its status in Linear: $(sed -n 7p <<< "$out")"
  [ "$(sed -n 8p <<< "$out")" = '<span class="word">In Progress</span>' ] ||
    fail "a parent whose counts are not numbers shows a count: $(sed -n 8p <<< "$out")"
}

# A card's view: Cards, which goes back to the list; the card's space, ID and
# title, with its row's step, status and time; its brief, Task, So far and
# Now, with how long ago it was made and Refresh; what its agent did, step by
# step, oldest first, each step's events and the hand-offs it recorded in it
# in the order they came, a step whose events were not recorded saying so;
# and its text from Linear, its status, type and parent, its description and
# its comments, with a link to it. Everything ocnus gives shows as text. A
# part still being read, one ocnus could not give and a brief being made say
# so, and Refresh takes no tap while a brief is being made.
case_web_page_shows_a_cards_text_brief_and_what_its_agent_did() {
  local out
  out=$(view_order_js "$CARDS_SAMPLE$CARD_SAMPLE"'
    const now = Date.parse("2026-12-08T10:50:00Z");
    const row = cardsBySpace(log, cards, order)[0].rows.find((r) => r.id === "ABC-5");
    const at = { space: "shop", card: "ABC-5" };
    const html = cardView(at, row, { state: "read", data: card }, { state: "read", data: brief }, now);
    const part = (cls) => html.slice(html.indexOf(`<section class="box ${cls}">`), html.indexOf("</section>", html.indexOf(`<section class="box ${cls}">`)) + 10);
    console.log(html.slice(0, html.indexOf("<section")));
    console.log(part("brief"));
    console.log(html.slice(html.indexOf("<section class=\"box did\">"), html.indexOf("<section class=\"box linear\">")));
    console.log(html.slice(html.indexOf("<section class=\"box linear\">")));
    const reading = cardView(at, null, null, null, now);
    console.log(reading.includes("<p class=\"note\">Reading the brief…</p>"), (reading.match(/<p class="note">Reading…<\/p>/g) || []).length,
      reading.includes("data-refresh=\"\" disabled>"), reading.includes("<h2"));
    const making = cardView(at, row, { state: "reading", data: card }, { state: "reading", refresh: true, data: brief }, now);
    console.log(making.includes("<p class=\"note\">Making a brief…</p>"), making.includes("Running the tests."), making.includes("Fetch origin"),
      making.includes("data-refresh=\"\" disabled>"));
    const failed = cardView(at, row, { state: "read", data: { ...card, linear: { error: "no <key>" }, events: { error: "no store" } } },
      { state: "failed", error: "There is no session of ABC-5&#39;s agents.", data: null }, now);
    console.log(failed.includes("<p class=\"said\">no &#60;key&#62;</p>"), failed.includes("<p class=\"said\">no store</p>"),
      failed.includes("<p class=\"said\">There is no session of ABC-5&#38;#39;s agents.</p>"), failed.includes("data-refresh=\"\">"));
    const lost = cardView(at, row, { state: "failed", error: "the server answered 502.", data: null }, { state: "read", data: { why: "No session." } }, now);
    console.log((lost.match(/<p class="said">the server answered 502.<\/p>/g) || []).length, lost.includes("<p class=\"said\">No session.</p>"));
    const none = cardView(at, row, { state: "read", data: { ...card, events: { steps: [] }, linear: { ...card.linear, url: "javascript:x" } } }, null, now);
    console.log(none.includes("<p class=\"nothing\">No step has started.</p>"), none.includes("javascript"));
    console.log(targetOf(hashOf(at)).card, targetOf("#card/a%2Fb/X-1").space, targetOf("#x"), targetOf("#card/%E0%A4%A/X-1"), hashOf({ space: "a/b", card: "X-1" }));') ||
    { fail "$out"; return; }
  [ "$(sed -n 1p <<< "$out")" = '<div class="opened"><div class="view-part" id="view-back"><button type="button" class="answer back" data-back="">← Needs you</button></div><div class="view-part" id="view-head"><header class="card-head"><p class="where"><span class="space">shop</span> <span class="id">ABC-5</span></p><h2 class="card-title">Five &#60;b&#62;</h2><p class="line"><span class="stand">build</span> <span class="word working">Working</span> <span class="for">12m</span></p></header></div><div class="view-part" id="view-screen">' ] ||
    fail "a card's view does not open with ← Needs you, the card and where it stands: $(sed -n 1p <<< "$out")"
  [ "$(sed -n 2p <<< "$out")" = '<section class="box brief"><div class="box-head"><h3>Brief</h3><button type="button" class="answer" data-refresh="">Refresh</button></div><p class="note">made 9m ago</p><p><span class="label">Task:</span> Build ABC-5 &#60;now&#62;.</p><p><span class="label">So far:</span> Built the server.</p><p><span class="label">Now:</span> Running the tests.</p></section>' ] ||
    fail "a card's brief does not show as it should: $(sed -n 2p <<< "$out")"
  [ "$(sed -n 3p <<< "$out")" = '<section class="box did"><h3>What its agent did</h3><section class="step-group"><h4>plan</h4><p class="nothing">Not recorded.</p></section><section class="step-group"><h4>refresh</h4><ol class="events"><li><span class="clock">10:02</span> <span class="kind">command</span> <span class="what">Fetch origin</span></li><li class="handoff"><span class="clock">10:05</span> <span class="kind">refresh done</span> <span class="what">Nothing merged.</span></li></ol></section><section class="step-group"><h4>build <span class="under-way">under way</span></h4><ol class="events"><li><span class="clock">10:10</span> <span class="kind">edit</span> <span class="what">web/server.mjs</span></li><li class="handoff"><span class="clock">10:30</span> <span class="kind">build asked a question</span> <span class="what">Build on &#60;it&#62;?</span></li><li><span class="clock">10:35</span> <span class="kind">test run</span> <span class="what">npm test -- web: 40 passed</span></li><li class="handoff"><span class="clock">10:40</span> <span class="kind">answered</span> <span class="what">yes</span></li><li><span class="clock">10:45</span> <span class="kind">commit</span> <span class="what">abc1234 feat: &#60;x&#62;</span></li></ol></section></section></div><div class="view-part" id="view-linear">' ] ||
    fail "what a card's agent did is not grouped by step, oldest first, with its hand-offs: $(sed -n 3p <<< "$out")"
  [ "$(sed -n '4,$p' <<< "$out" | sed -n 1,3p)" = '<section class="box linear"><div class="box-head"><h3>In Linear</h3><a class="answer" href="https://linear.app/acme/issue/ABC-5" target="_blank" rel="noopener noreferrer">Open</a></div><p class="line">In Progress · feat · sub-issue of ABC-3 Three</p><div class="body">Line one

**Done when:** &#60;x&#62; &#38; more</div><h4>Comments</h4><ol class="comments"><li><p class="by">Ann · 2026-12-08 09:00 UTC</p><div class="body">Looks &#60;good&#62;</div></li></ol></section></div></div>' ] ||
    fail "a card's text from Linear does not show as it should: $(sed -n '4,6p' <<< "$out")"
  [ "$(sed -n 7p <<< "$out")" = 'true 2 true false' ] || fail "a card still being read does not say so in each part: $out"
  [ "$(sed -n 8p <<< "$out")" = 'true false true true' ] || fail "a brief being made does not say so, in place of the last, or Refresh takes a tap: $out"
  [ "$(sed -n 9p <<< "$out")" = 'true true true true' ] || fail "a part ocnus could not give does not say what it said: $out"
  [ "$(sed -n 10p <<< "$out")" = '2 true' ] || fail "a card that could not be read, or a brief with none, does not say why: $out"
  [ "$(sed -n 11p <<< "$out")" = 'true false' ] || fail "a card with no steps does not say so, or a link that is not a web address is one: $out"
  [ "$(sed -n 12p <<< "$out")" = 'ABC-5 a/b null null #card/a%2Fb/X-1' ] || fail "a card's address in the page is not its space and ID: $(sed -n 12p <<< "$out")"
}

# The page reads the log every 5 seconds or less, so that a card's move to
# another step, or its being parked or resumed, shows within 10, with no
# reload, and orders the cards with the card list's order.js, which it
# imports from the server. It reads the questions every 5 seconds or less
# too, and gives them to the cards, drawing the cards again with them, so
# that a card's being parked or resumed shows within 10 on its question and
# on its row, which takes where its agent is from its question. It reads the
# open cards every minute or less, drawing the cards again with them, so
# that a slice's move to Done shows in its parent's count within 2 minutes.
case_web_page_reads_the_cards_every_5_seconds() {
  local out app want titles questions
  out=$(view_js 'console.log(LOG_MS <= 5000, ASKS_MS <= 5000, CARDS_MS <= 60000);') || { fail "$out"; return; }
  [ "$out" = 'true true true' ] ||
    fail "the log and the questions are not read every 5 seconds or less, and the open cards every minute or less: $out"
  app=$(cat "$WEB/page/app.js")
  for want in 'import * as order from "./order.js";' 'read("/api/log")' \
    'logTimer = setTimeout(readLog, Math.max(0, LOG_MS - (Date.now() - start)));' 'cardsBySpace(all.log, all.cards, order, all.away, all.asks)'; do
    case $app in *"$want"*) ;; *) fail "app.js does not have: $want" ;; esac
  done
  questions=$(awk '/^async function readAsks\(\) \{/,/^\}/' "$WEB/page/app.js")
  case $questions in
    *'asks = await read("/api/asks");'*'drawCards();'*'setTimeout(readAsks, '*) ;;
    *) fail "the cards are not drawn again each time the questions are read: $questions" ;;
  esac
  titles=$(awk '/^async function readTitles\(\) \{/,/^\}/' "$WEB/page/app.js")
  case $titles in
    *'cards = await read("/api/cards");'*'drawCards();'*'setTimeout(readTitles, CARDS_MS);'*) ;;
    *) fail "the open cards are not drawn again each time they are read: $titles" ;;
  esac
}

# The page's app.js, run in node on a stand-in page and server, opened at
# #cards, the cards' view: it lists the cards from /api/log and /api/cards,
# and reads the log again within 5 seconds, so that a card's move to another
# step shows; a tap on a card reads /api/card, /api/brief and /api/screen for
# it, puts its address in the page's history and shows its view alone in the
# main pane; Refresh reads the card again and asks for a new brief, with
# refresh=1; ← Needs you goes to the questions, in place of the address, as
# the page was opened at #cards; and the browser's going forward to a card's
# address opens it.
case_web_page_opens_a_card_and_goes_back() {
  local out
  [ -n "$NODE" ] || { fail "there is no node on the PATH the tests started with, and it takes one to run app.js"; return; }
  page_code
  out=$("$NODE" --input-type=module -e "$CARDS_SAMPLE$CARD_SAMPLE"'
    import { pathToFileURL } from "node:url";
    const reads = [];
    let shown = log;
    globalThis.fetch = async (path) => {
      reads.push(path);
      const body = path === "/api/asks" ? { spaces: [] } : path === "/api/cards" ? cards : path === "/api/log" ? shown
        : path.startsWith("/api/card?") ? card : path.startsWith("/api/brief?") ? brief : null;
      return { ok: true, status: 200, json: async () => body };
    };
    const timers = [];
    globalThis.setTimeout = (f, ms) => { timers.push([f, ms]); return timers.length; };
    globalThis.clearTimeout = () => {};
    globalThis.HTMLTextAreaElement = class {};
    const on = {};
    const el = (id) => ({ textContent: "", className: "", innerHTML: "", hidden: false, setAttribute(n, v) { this[n] = String(v); }, contains: () => false, querySelectorAll: () => [],
      addEventListener: (type, f) => { on[`${id} ${type}`] = f; } });
    const els = Object.fromEntries(["machine", "machines", "host", "heading", "status", "list", "cards", "cards-status", "card-list", "card", "side", "menu", "scrim", "pane"].map((id) => [id, el(id)]));
    els.card.hidden = true;
    globalThis.document = { getElementById: (id) => els[id], activeElement: null, visibilityState: "visible", addEventListener: () => {} };
    const winOn = {};
    globalThis.window = { addEventListener: (type, f) => { winOn[type] = f; }, scrollTo: () => {} };
    globalThis.location = { hash: "#cards", pathname: "/", search: "" };
    const pushed = [];
    globalThis.history = { state: null,
      pushState: (s, _t, url) => { pushed.push(url); history.state = s; location.hash = url; },
      replaceState: (s, _t, url) => { history.state = s; location.hash = String(url).startsWith("#") ? url : ""; },
      back: () => { history.state = null; location.hash = ""; winOn.popstate({}); } };
    const settle = async () => { for (let i = 0; i < 20; i++) await new Promise((r) => setImmediate(r)); };
    const click = async (id, data) => {
      const b = { dataset: data };
      b.closest = () => b;
      on[`${id} click`]({ target: b });
      await settle();
    };
    await import(pathToFileURL(process.argv[1]).href);
    await settle();
    console.log(reads.filter((p) => p !== "/api/asks" && p !== "/api/machine" && p !== "/api/host" && p !== "/api/machines").sort().join(" "));
    const logTimer = timers.find(([f]) => f.name === "readLog");
    console.log(Boolean(logTimer) && logTimer[1] <= 5000, els["card-list"].innerHTML.includes("data-card=\"ABC-5\""),
      els.card.hidden, els.list.hidden, els.cards.hidden);
    shown = { spaces: [{ ...log.spaces[0], cards: log.spaces[0].cards.map((c) => (c.card === "ABC-5" ? { ...c, stand: "review", for: "1s" } : c)) }] };
    await logTimer[0]();
    await settle();
    console.log(els["card-list"].innerHTML.includes("data-card=\"ABC-5\"><span class=\"card-name\"><span class=\"id\">ABC-5</span> <span class=\"title\">Five</span></span><span class=\"line\"><span class=\"stand\">review</span>"));
    reads.length = 0;
    await click("card-list", { space: "shop", card: "ABC-5" });
    console.log(reads.sort().join(" "));
    console.log(pushed.join(" "), els.card.hidden, els.list.hidden, els.cards.hidden);
    console.log(["Running the tests.", "Fetch origin", "Line one", "Looks &#60;good&#62;", "data-back", "<span class=\"stand\">review</span>"]
      .every((t) => els.card.innerHTML.includes(t)));
    reads.length = 0;
    await click("card", { refresh: "" });
    console.log(reads.sort().join(" "));
    reads.length = 0;
    await click("card", { back: "" });
    console.log(els.card.hidden, els.list.hidden, els.cards.hidden, location.hash === "", reads.length);
    location.hash = "#card/shop/ABC-2";
    winOn.popstate({});
    await settle();
    console.log(reads.sort().join(" "), els.card.hidden);' "$TMP/page/app.js" 2>&1) || { fail "app.js did not run: $out"; return; }
  [ "$(sed -n 1p <<< "$out")" = '/api/cards /api/log' ] || fail "the page does not read the log and the cards: $out"
  [ "$(sed -n 2p <<< "$out")" = 'true true true true false' ] || fail "the page does not list the cards, or read the log again within 5 seconds: $out"
  [ "$(sed -n 3p <<< "$out")" = true ] || fail "a card's move to another step does not show at the next read of the log: $out"
  [ "$(sed -n 4p <<< "$out")" = '/api/brief?space=shop&card=ABC-5 /api/card?space=shop&card=ABC-5 /api/screen?space=shop&card=ABC-5' ] ||
    fail "a tap on a card does not read its view: $out"
  [ "$(sed -n 5p <<< "$out")" = '#card/shop/ABC-5 false true true' ] || fail "a tap on a card does not show its view alone, at its address: $out"
  [ "$(sed -n 6p <<< "$out")" = true ] || fail "the card's view does not show its brief, events, text and where it stands: $out"
  [ "$(sed -n 7p <<< "$out")" = '/api/brief?space=shop&card=ABC-5&refresh=1 /api/card?space=shop&card=ABC-5' ] ||
    fail "Refresh does not read the card again and ask for a new brief: $out"
  [ "$(sed -n 8p <<< "$out")" = 'true false true true 0' ] || fail "← Needs you does not go to the questions: $out"
  [ "$(sed -n 9p <<< "$out")" = '/api/brief?space=shop&card=ABC-2 /api/card?space=shop&card=ABC-2 /api/screen?space=shop&card=ABC-2 false' ] ||
    fail "going forward to a card's address does not open it: $out"
}

# What a card's view shows of its agent's terminal (view.js's screenOf), in a
# box under the card's head and above its brief, which the card's view draws
# empty, whatever the screen: the screen as `task screen` gives it, as text
# for the box's <pre>, under what the agent is doing and how long ago it was
# read; that its agent is not running, with no screen and the form that
# sends it a message hidden, for a card with no agent in its tab; the
# server's why alone, with no screen and that form hidden, when it refused
# the screen with 403; and what was said when a read failed, over the screen
# read last. The page's app.js, run in node on a stand-in page and server,
# whose card element makes the box anew each time the view is put in it, as
# a browser does, reads /api/screen as the card opens, again SCREEN_MS later,
# which is 5 seconds or less, and at once when the page shows again, and
# puts each screen it reads in the box's <pre> as text, so that a change in
# the agent's tab shows within 10 seconds with no reload. A read puts
# nothing else in the page: the view is not put in it again, and the <pre>
# stays the same element, scrolled sideways as far as it was. Nor does a
# change to another part of the view put the terminal's box in again: a new
# brief, on Refresh, puts in the brief's part alone, and a read of the log
# whose time for the card has moved on, as it does every second while its
# agent works, the head's alone. It passes a 403's why to the box, drops what
# comes for a card no longer open, shows a new card's box filled, and reads
# no screen once the view is closed.
case_web_page_shows_the_agents_screen_and_reads_it_every_5_seconds() {
  local out
  [ -n "$NODE" ] || { fail "there is no node on the PATH the tests started with, and it takes one to run app.js"; return; }
  out=$(view_js '
    const now = Date.parse("2026-12-08T10:50:00Z");
    const data = { space: "shop", card: "ABC-5", tab: "abc-5-five", terminal: "t4", seen: "working", text: "✻ <b>Running</b> & \"tests\"\n❯ " };
    const shown = (screen) => console.log(JSON.stringify(screenOf(screen, now)));
    console.log(SCREEN_MS <= 5000);
    shown({ state: "read", data, at: "2026-12-08T10:49:58Z" });
    shown({ state: "read", data: { ...data, tab: null, terminal: null, seen: "none", text: null }, at: "2026-12-08T10:49:58Z" });
    shown({ state: "refused", data: null, error: "only the Mac sees <it>." });
    shown({ state: "failed", data: { ...data, seen: "blocked" }, at: "2026-12-08T10:48:00Z", error: "could not <read>" });
    shown({ state: "failed", data: null, at: null, error: "the server answered 502." });
    shown(null);
    const html = cardView({ space: "shop", card: "ABC-5" }, null, null, null, now);
    const box = html.indexOf("<section class=\"box terminal\">");
    console.log(html.indexOf("</header>") < box, box < html.indexOf("<section class=\"box brief\">"));
    console.log(html.slice(box, html.indexOf("</section>", box) + 10));') || { fail "$out"; return; }
  [ "$(sed -n 1p <<< "$out")" = true ] || fail "the screen is not read every 5 seconds or less: $out"
  [ "$(sed -n 2p <<< "$out")" = '{"said":"<p class=\"note\">Its agent is working · read just now</p>","text":"✻ <b>Running</b> & \"tests\"\n❯ "}' ] ||
    fail "the agent's screen does not show as it is, as text, with what it is doing: $(sed -n 2p <<< "$out")"
  [ "$(sed -n 3p <<< "$out")" = '{"said":"<p class=\"note\">Its agent is not running, so it has no terminal to show.</p>","text":null}' ] ||
    fail "a card with no agent running does not say so, with no terminal: $(sed -n 3p <<< "$out")"
  [ "$(sed -n 4p <<< "$out")" = '{"said":"<p class=\"said\">only the Mac sees &#60;it&#62;.</p>","text":null}' ] ||
    fail "a screen the server refused does not show why alone: $(sed -n 4p <<< "$out")"
  [ "$(sed -n 5p <<< "$out")" = '{"said":"<p class=\"said\">could not &#60;read&#62;</p><p class=\"note\">Its agent is blocked, waiting on you · read 2m ago</p>","text":"✻ <b>Running</b> & \"tests\"\n❯ "}' ] ||
    fail "a read that failed does not say so over the screen read last: $(sed -n 5p <<< "$out")"
  [ "$(sed -n 6p <<< "$out")" = '{"said":"<p class=\"said\">the server answered 502.</p>","text":null}' ] ||
    fail "a first read that failed does not say what was said: $(sed -n 6p <<< "$out")"
  [ "$(sed -n 7p <<< "$out")" = '{"said":"<p class=\"note\">Reading its terminal…</p>","text":null}' ] ||
    fail "a screen not read yet does not say it is being read: $(sed -n 7p <<< "$out")"
  [ "$(sed -n 8p <<< "$out")" = 'true true' ] || fail "the terminal is not under the card's head and above its brief: $out"
  [ "$(sed -n 9p <<< "$out")" = '<section class="box terminal"><h3>Its terminal</h3><div id="screen-said"></div><pre class="screen" id="screen-text" hidden></pre><form class="words tell" id="tell" hidden><textarea name="message" id="tell-text" rows="2" aria-label="A message to its agent" placeholder="A message to its agent, as if typed in its tab"></textarea><button type="submit" class="answer" id="tell-send">Send</button><button type="button" class="answer" id="retry" hidden>Retry</button><div id="tell-said"></div></form></section>' ] ||
    fail "the card's view does not draw the terminal's box empty, with the form that sends a message and Retry hidden, for the page to fill: $(sed -n 9p <<< "$out")"

  page_code
  out=$("$NODE" --input-type=module -e "$CARDS_SAMPLE$CARD_SAMPLE"'
    import { pathToFileURL } from "node:url";
    const reads = [];
    let text = "first screen";
    let answer = null;
    let held = null;
    globalThis.fetch = async (path) => {
      reads.push(path);
      if (path.startsWith("/api/screen?")) {
        if (held) await held;
        if (answer) return answer;
        const card = new URLSearchParams(path.split("?")[1]).get("card");
        const body = { space: "shop", card, tab: "t", terminal: "t4", seen: "working", text: `${card}: ${text}` };
        return { ok: true, status: 200, json: async () => body };
      }
      const body = path === "/api/asks" ? { spaces: [] } : path === "/api/cards" ? cards : path === "/api/log" ? log
        : path.startsWith("/api/card?") ? card : path.startsWith("/api/brief?") ? brief : null;
      return { ok: true, status: 200, json: async () => body };
    };
    const timers = [];
    globalThis.setTimeout = (f, ms) => { timers.push([f, ms]); return timers.length; };
    globalThis.clearTimeout = () => {};
    globalThis.HTMLTextAreaElement = class {};
    const on = {};
    const el = (id) => ({ textContent: "", className: "", innerHTML: "", hidden: false, setAttribute(n, v) { this[n] = String(v); }, contains: () => false, querySelectorAll: () => [],
      addEventListener: (type, f) => { on[`${id} ${type}`] = f; } });
    const els = Object.fromEntries(["machine", "machines", "host", "heading", "status", "list", "cards", "cards-status", "card-list", "card", "side", "menu", "scrim", "pane"].map((id) => [id, el(id)]));
    els.card.hidden = true;
    // The card element, and each element put in it, as a browser has them:
    // each time HTML is put in one, each element the HTML gives an id is made
    // anew, empty, hidden when the HTML says so and not scrolled, and the
    // writes of each element are counted by its id.
    const writes = new Map();
    const count = (id) => writes.get(id) ?? 0;
    const holds = (target, id) => {
      let inner = "";
      Object.defineProperty(target, "innerHTML", { get: () => inner, set: (v) => {
        inner = v;
        writes.set(id, count(id) + 1);
        for (const [, inside] of v.matchAll(/id="([^"]+)"/g)) {
          els[inside] = holds({ textContent: "", hidden: v.includes(`id="${inside}" hidden`), scrollLeft: 0 }, inside);
        }
      } });
      return target;
    };
    holds(els.card, "card");
    const docOn = {};
    globalThis.document = { getElementById: (id) => els[id], activeElement: null, visibilityState: "visible",
      addEventListener: (type, f) => { docOn[type] = f; } };
    const winOn = {};
    globalThis.window = { addEventListener: (type, f) => { winOn[type] = f; }, scrollTo: () => {} };
    globalThis.location = { hash: "", pathname: "/", search: "" };
    globalThis.history = { state: null,
      pushState: (s, _t, url) => { history.state = s; location.hash = url; },
      replaceState: (s, _t, url) => { history.state = s; location.hash = String(url).startsWith("#") ? url : ""; },
      back: () => { history.state = null; location.hash = ""; winOn.popstate({}); } };
    const settle = async () => { for (let i = 0; i < 20; i++) await new Promise((r) => setImmediate(r)); };
    const click = async (id, data) => {
      const b = { dataset: data };
      b.closest = () => b;
      on[`${id} click`]({ target: b });
      await settle();
    };
    const screens = () => reads.filter((p) => p.startsWith("/api/screen?"));
    const shownScreen = () => !els["screen-text"] || els["screen-text"].hidden ? "none" : els["screen-text"].textContent;
    const said = () => els["screen-said"]?.innerHTML ?? "";
    const lastTimer = () => timers.filter(([f]) => f.name === "readScreen").pop();
    const logTimer = () => timers.filter(([f]) => f.name === "readLog").pop();
    await import(pathToFileURL(process.argv[1]).href);
    await settle();
    console.log(screens().length, lastTimer() === undefined);
    await click("card-list", { space: "shop", card: "ABC-5" });
    console.log(screens().join(" "), shownScreen(), els.card.innerHTML.indexOf("box terminal") < els.card.innerHTML.indexOf("box brief"));
    const timer = lastTimer();
    console.log(timer[1] > 0 && timer[1] <= 5000);
    text = "<b>second</b> screen";
    const pre = els["screen-text"];
    pre.scrollLeft = 240;
    const cardWrites = count("card");
    await timer[0]();
    await settle();
    console.log(screens().length, shownScreen(), els["screen-text"] === pre, pre.scrollLeft, count("screen-text"), count("card") - cardWrites);
    const briefWrites = count("view-brief");
    await click("card", { refresh: "" });
    console.log(count("card") - cardWrites, count("view-brief") > briefWrites, count("view-screen"), els["screen-text"] === pre, pre.scrollLeft,
      shownScreen(), said());
    const row = log.spaces[0].cards.find((c) => c.card === "ABC-5");
    row.for = "12m 05s";
    if (row.agent) row.agent.for = "12m 05s";
    const headWrites = count("view-head");
    await logTimer()[0]();
    await settle();
    console.log(count("card") - cardWrites, count("view-head") - headWrites, els["view-head"].innerHTML.includes(">12m 05s<"),
      els["screen-text"] === pre, pre.scrollLeft);
    text = "third screen";
    docOn.visibilitychange();
    await settle();
    console.log(screens().length, shownScreen(), els["screen-text"] === pre, count("card") - cardWrites);
    answer = { ok: false, status: 403, json: async () => ({ error: "only the Mac, or a device signed in to the tailnet with the Mac&#39;s own login, sees it." }) };
    await lastTimer()[0]();
    await settle();
    console.log(shownScreen(), said() === "<p class=\"said\">only the Mac, or a device signed in to the tailnet with the Mac&#38;#39;s own login, sees it.</p>",
      els.tell.hidden);
    answer = { ok: true, status: 200, json: async () => ({ space: "shop", card: "ABC-5", tab: null, terminal: null, seen: "none", text: null }) };
    await lastTimer()[0]();
    await settle();
    console.log(shownScreen(), said().includes("Its agent is not running"), count("card") - cardWrites, els.tell.hidden);
    answer = null;
    let release;
    held = new Promise((r) => { release = r; });
    lastTimer()[0]();
    await settle();
    await click("card", { back: "" });
    location.hash = "#card/shop/ABC-2";
    winOn.popstate({});
    await settle();
    held = null;
    release();
    await settle();
    const now = lastTimer();
    console.log(shownScreen(), said(), now[1]);
    await now[0]();
    await settle();
    console.log(screens().slice(-2).join(" "), shownScreen());
    await click("card", { back: "" });
    const before = screens().length;
    await lastTimer()[0]();
    docOn.visibilitychange();
    await settle();
    console.log(screens().length - before, els.card.hidden);' "$TMP/page/app.js" 2>&1) || { fail "app.js did not run: $out"; return; }
  [ "$(sed -n 1p <<< "$out")" = '0 true' ] || fail "the page read a screen with no card open: $out"
  [ "$(sed -n 2p <<< "$out")" = '/api/screen?space=shop&card=ABC-5 ABC-5: first screen true' ] ||
    fail "a card's view does not read its agent's screen as it opens, and show it above its brief: $out"
  [ "$(sed -n 3p <<< "$out")" = true ] || fail "the screen is not read again within 5 seconds: $out"
  [ "$(sed -n 4p <<< "$out")" = '2 ABC-5: <b>second</b> screen true 240 0 0' ] ||
    fail "a change in the agent's tab does not show at the next read, as text, in the same <pre>, scrolled as it was, with nothing else put in the page: $out"
  [ "$(sed -n 5p <<< "$out")" = '0 true 0 true 240 ABC-5: <b>second</b> screen <p class="note">Its agent is working · read just now</p>' ] ||
    fail "a new brief, on Refresh, put more of the view in the page than the brief, or moved the terminal: $out"
  [ "$(sed -n 6p <<< "$out")" = '0 1 true true 240' ] ||
    fail "a read of the log whose time for the card moved on put more of the view in the page than its head, or moved the terminal: $out"
  [ "$(sed -n 7p <<< "$out")" = '3 ABC-5: third screen true 0' ] || fail "the screen is not read at once when the page shows again: $out"
  [ "$(sed -n 8p <<< "$out")" = 'none true true' ] ||
    fail "a screen the server refused does not show why, with no terminal and no box to send a message: $out"
  [ "$(sed -n 9p <<< "$out")" = 'none true 0 true' ] ||
    fail "a card with no agent running does not say so, with no terminal and no box to send a message: $out"
  [ "$(sed -n 10p <<< "$out")" = 'none <p class="note">Reading its terminal…</p> 0' ] ||
    fail "what came for a card no longer open was not dropped, the new card's box not filled, or the open one not read at once: $out"
  [ "$(sed -n 11p <<< "$out")" = '/api/screen?space=shop&card=ABC-5 /api/screen?space=shop&card=ABC-2 ABC-2: third screen' ] ||
    fail "the card opened while a read for another ran does not show its own screen: $out"
  [ "$(sed -n 12p <<< "$out")" = '0 true' ] || fail "the page read a screen once the card's view was closed: $out"
}

# The form under a card's terminal sends its agent the human's message. The
# page's app.js, run in node on a stand-in page and server, whose card
# element makes each element of the HTML put in it anew, as a browser does:
# once ABC-5's view shows its agent's screen, the form shows. Send posts the
# message to /api/tell, as JSON, with the page's header and the card's space
# and ID, without the spaces and line breaks around it, line breaks and all
# inside it, and the form says it is being sent, with Send taking no tap and
# a second Send posting nothing, until the server has answered. When the
# server answers 502, the form says what ocnus said, with the message still
# in the box and Send back. What is typed in the box is kept for its card,
# so that the form drawn anew for it, once another card was opened and ABC-5
# again, has it back. When the server takes it, the form says it was sent,
# with its text, and empties the box. The screen is read again as each
# message has ended.
case_web_page_sends_a_message_from_a_cards_view() {
  local out
  [ -n "$NODE" ] || { fail "there is no node on the PATH the tests started with, and it takes one to run app.js"; return; }
  page_code
  out=$("$NODE" --input-type=module -e "$CARDS_SAMPLE$CARD_SAMPLE"'
    import { pathToFileURL } from "node:url";
    const reads = [];
    const posts = [];
    let told = null;
    let held = null;
    globalThis.fetch = async (path, init = {}) => {
      reads.push(path);
      if (path === "/api/tell") {
        posts.push({ method: init.method, headers: init.headers, body: init.body });
        if (held) await held;
        return { ok: told.status === 200, status: told.status, json: async () => told.body };
      }
      if (path.startsWith("/api/screen?")) {
        const card = new URLSearchParams(path.split("?")[1]).get("card");
        const body = { space: "shop", card, tab: "t", terminal: "t4", seen: "idle", text: `${card}: its screen` };
        return { ok: true, status: 200, json: async () => body };
      }
      const body = path === "/api/asks" ? { spaces: [] } : path === "/api/cards" ? cards : path === "/api/log" ? log
        : path.startsWith("/api/card?") ? card : path.startsWith("/api/brief?") ? brief : null;
      return { ok: true, status: 200, json: async () => body };
    };
    globalThis.setTimeout = () => 0;
    globalThis.clearTimeout = () => {};
    globalThis.HTMLTextAreaElement = class {};
    const on = {};
    const el = (id) => ({ textContent: "", className: "", innerHTML: "", hidden: false, setAttribute(n, v) { this[n] = String(v); }, contains: () => false, querySelectorAll: () => [],
      addEventListener: (type, f) => { on[`${id} ${type}`] = f; } });
    const els = Object.fromEntries(["machine", "machines", "host", "heading", "status", "list", "cards", "cards-status", "card-list", "card", "side", "menu", "scrim", "pane"].map((id) => [id, el(id)]));
    els.card.hidden = true;
    const holds = (target) => {
      let inner = "";
      Object.defineProperty(target, "innerHTML", { get: () => inner, set: (v) => {
        inner = v;
        for (const [, inside] of v.matchAll(/id="([^"]+)"/g)) {
          els[inside] = holds({ id: inside, textContent: "", hidden: v.includes(`id="${inside}" hidden`), value: "", disabled: false });
        }
      } });
      return target;
    };
    holds(els.card);
    globalThis.document = { getElementById: (id) => els[id], activeElement: null, visibilityState: "visible", addEventListener: () => {} };
    const winOn = {};
    globalThis.window = { addEventListener: (type, f) => { winOn[type] = f; }, scrollTo: () => {} };
    globalThis.location = { hash: "", pathname: "/", search: "" };
    globalThis.history = { state: null,
      pushState: (s, _t, url) => { history.state = s; location.hash = url; },
      replaceState: (s, _t, url) => { history.state = s; location.hash = String(url).startsWith("#") ? url : ""; },
      back: () => { history.state = null; location.hash = ""; winOn.popstate({}); } };
    const settle = async () => { for (let i = 0; i < 20; i++) await new Promise((r) => setImmediate(r)); };
    const click = async (id, data) => {
      const b = { dataset: data };
      b.closest = () => b;
      on[`${id} click`]({ target: b });
      await settle();
    };
    const type = (text) => {
      els["tell-text"].value = text;
      on["card input"]({ target: els["tell-text"] });
    };
    let prevented = 0;
    const send = () => on["card submit"]({ target: els.tell, preventDefault: () => { prevented += 1; } });
    const screens = () => reads.filter((p) => p.startsWith("/api/screen?")).length;
    const form = () => [els.tell.hidden, els["tell-said"].innerHTML, els["tell-send"].disabled, JSON.stringify(els["tell-text"].value)].join(" ");
    await import(pathToFileURL(process.argv[1]).href);
    await settle();
    await click("card-list", { space: "shop", card: "ABC-5" });
    console.log(els["screen-text"].textContent, els.tell.hidden);

    told = { status: 502, body: { error: "ABC-5&#39;s agent waits on a prompt or a dialog in its tab: answer that first. Nothing was typed." } };
    let release;
    held = new Promise((r) => { release = r; });
    type("  Run the tests again,\nthen stop. \n");
    const before = screens();
    send();
    await settle();
    send();
    await settle();
    console.log(form(), posts.length, prevented);
    held = null;
    release();
    await settle();
    const [first] = posts;
    console.log(first.method, first.headers["Content-Type"], first.headers["X-Ocnus-Web"], first.body);
    console.log(form(), screens() - before);

    await click("card", { back: "" });
    await click("card-list", { space: "shop", card: "ABC-2" });
    console.log(JSON.stringify(els["tell-text"].value));
    await click("card", { back: "" });
    await click("card-list", { space: "shop", card: "ABC-5" });
    console.log(form());

    told = { status: 200, body: { said: "ABC-5&#39;s agent&#39;s terminal, t4 in the tab t, took the message." } };
    const again = screens();
    send();
    await settle();
    console.log(posts.length, posts[1].body === first.body, form(), screens() - again);' "$TMP/page/app.js" 2>&1) || { fail "app.js did not run: $out"; return; }
  [ "$(sed -n 1p <<< "$out")" = 'ABC-5: its screen false' ] || fail "a card's view showing its agent's screen does not show the form: $out"
  [ "$(sed -n 2p <<< "$out")" = 'false <p class="note">Sending…</p> true "  Run the tests again,\nthen stop. \n" 1 2' ] ||
    fail "a message being sent does not say so, with Send taking no tap, or a second Send posted it again: $out"
  [ "$(sed -n 3p <<< "$out")" = 'POST application/json 1 {"space":"shop","card":"ABC-5","text":"Run the tests again,\nthen stop."}' ] ||
    fail "Send does not post the card and the message, without the spaces around it, line break and all, as JSON: $out"
  [ "$(sed -n 4p <<< "$out")" = "false <p class=\"said\">ABC-5&#38;#39;s agent waits on a prompt or a dialog in its tab: answer that first. Nothing was typed.</p> false \"  Run the tests again,\\nthen stop. \\n\" 1" ] ||
    fail "a message the server refused does not say what ocnus said, with the message kept in the box, Send back and the screen read again: $out"
  [ "$(sed -n 5p <<< "$out")" = '""' ] || fail "another card's form has ABC-5's message: $out"
  [ "$(sed -n 6p <<< "$out")" = 'false  false "  Run the tests again,\nthen stop. \n"' ] ||
    fail "the form drawn anew for ABC-5 does not have the message typed in it back: $out"
  [ "$(sed -n '7,$p' <<< "$out")" = '2 true false <p class="note sent">✓ Sent: Run the tests again,
then stop.</p> false "" 1' ] ||
    fail "a message the server took does not say it was sent, with its text, empty the box and read the screen again: $out"
}

# Retry in a card's view, for an agent that hit an error. The page's app.js,
# run in node on a stand-in page and server, as in
# case_web_page_sends_a_message_from_a_cards_view: while ABC-5's screen says
# its agent is idle, Retry is hidden, and once a read of it says error,
# Retry shows by the form, which shows too, and Send types a message into
# that agent as into an idle one. A tap on Retry posts continue to
# /api/tell for the card, leaving what is typed in the box as it is, and
# says it is being sent, with Retry and Send taking no tap and a second tap
# posting nothing, until the server has answered. When the server answers
# 502, the form says what ocnus said, with Retry back. When it takes it,
# the form says continue was sent, the screen is read again, and once it
# says the agent is working, Retry goes. A screen the server refused, as it
# does a device that is not the Mac's own, shows no Retry, whatever the
# screen said before.
case_web_page_retries_an_agent_that_hit_an_error_from_its_view() {
  local out
  [ -n "$NODE" ] || { fail "there is no node on the PATH the tests started with, and it takes one to run app.js"; return; }
  page_code
  out=$("$NODE" --input-type=module -e "$CARDS_SAMPLE$CARD_SAMPLE"'
    import { pathToFileURL } from "node:url";
    const reads = [];
    const posts = [];
    let told = null;
    let held = null;
    let seen = "idle";
    let refused = false;
    globalThis.fetch = async (path, init = {}) => {
      reads.push(path);
      if (path === "/api/tell") {
        posts.push(init.body);
        if (held) await held;
        return { ok: told.status === 200, status: told.status, json: async () => told.body };
      }
      if (path.startsWith("/api/screen?")) {
        if (refused) return { ok: false, status: 403, json: async () => ({ error: "only the Mac sees it." }) };
        const card = new URLSearchParams(path.split("?")[1]).get("card");
        const body = { space: "shop", card, tab: "t", terminal: "t4", seen, text: `${card}: its screen, ${seen}` };
        return { ok: true, status: 200, json: async () => body };
      }
      const body = path === "/api/asks" ? { spaces: [] } : path === "/api/cards" ? cards : path === "/api/log" ? log
        : path.startsWith("/api/card?") ? card : path.startsWith("/api/brief?") ? brief : null;
      return { ok: true, status: 200, json: async () => body };
    };
    const timers = [];
    globalThis.setTimeout = (f, ms) => { timers.push([f, ms]); return timers.length; };
    globalThis.clearTimeout = () => {};
    globalThis.HTMLTextAreaElement = class {};
    const on = {};
    const el = (id) => ({ textContent: "", className: "", innerHTML: "", hidden: false, setAttribute(n, v) { this[n] = String(v); }, scrollTop: 0, contains: () => false,
      querySelectorAll: () => [], addEventListener: (type, f) => { on[`${id} ${type}`] = f; } });
    const els = Object.fromEntries(["machine", "machines", "host", "heading", "status", "list", "cards", "cards-status", "card-list", "card", "side", "menu", "scrim", "pane"].map((id) => [id, el(id)]));
    els.card.hidden = true;
    const holds = (target) => {
      let inner = "";
      Object.defineProperty(target, "innerHTML", { get: () => inner, set: (v) => {
        inner = v;
        for (const [, inside] of v.matchAll(/id="([^"]+)"/g)) {
          els[inside] = holds({ id: inside, textContent: "", hidden: v.includes(`id="${inside}" hidden`), value: "", disabled: false });
        }
      } });
      return target;
    };
    holds(els.card);
    globalThis.document = { getElementById: (id) => els[id], activeElement: null, visibilityState: "visible", addEventListener: () => {} };
    const winOn = {};
    globalThis.window = { addEventListener: (type, f) => { winOn[type] = f; }, scrollTo: () => {} };
    globalThis.location = { hash: "", pathname: "/", search: "" };
    globalThis.history = { state: null,
      pushState: (s, _t, url) => { history.state = s; location.hash = url; },
      replaceState: (s, _t, url) => { history.state = s; location.hash = String(url).startsWith("#") ? url : ""; },
      back: () => { history.state = null; location.hash = ""; winOn.popstate({}); } };
    const settle = async () => { for (let i = 0; i < 20; i++) await new Promise((r) => setImmediate(r)); };
    const lastTimer = () => timers.filter(([f]) => f.name === "readScreen").pop();
    const reread = async () => { await lastTimer()[0](); await settle(); };
    const retry = async () => {
      const b = els.retry;
      b.closest = () => b;
      on["card click"]({ target: b });
      await settle();
    };
    const type = (text) => {
      els["tell-text"].value = text;
      on["card input"]({ target: els["tell-text"] });
    };
    const send = () => on["card submit"]({ target: els.tell, preventDefault: () => {} });
    const screens = () => reads.filter((p) => p.startsWith("/api/screen?")).length;
    const shown = () => [els.retry.hidden, els.retry.disabled, els.tell.hidden, els["tell-said"].innerHTML, els["tell-send"].disabled,
      JSON.stringify(els["tell-text"].value)].join(" ");
    await import(pathToFileURL(process.argv[1]).href);
    await settle();
    on["card-list click"]({ target: { dataset: { space: "shop", card: "ABC-5" }, closest() { return this; } } });
    await settle();
    console.log(els["screen-text"].textContent, shown());

    seen = "error";
    await reread();
    console.log(els["screen-text"].textContent, els["screen-said"].innerHTML.includes("stopped on an error"), shown());

    told = { status: 200, body: { said: "ABC-5&#39;s agent&#39;s terminal, t4 in the tab t, took the message." } };
    type("Go on.");
    send();
    await settle();
    console.log(posts.length, posts[0], shown());

    told = { status: 502, body: { error: "ABC-5&#39;s agent is not running: its tab t holds its own shell alone. Nothing was typed." } };
    let release;
    held = new Promise((r) => { release = r; });
    type("half typed");
    const before = screens();
    await retry();
    await retry();
    console.log(posts.length, shown());
    held = null;
    release();
    await settle();
    console.log(posts[1], shown(), screens() - before);

    told = { status: 200, body: { said: "ABC-5&#39;s agent&#39;s terminal, t4 in the tab t, took the message." } };
    seen = "working";
    const again = screens();
    await retry();
    console.log(posts.length, posts[2], shown(), screens() - again, els["screen-said"].innerHTML.includes("Its agent is working"));

    seen = "error";
    await reread();
    const was = els.retry.hidden;
    refused = true;
    await reread();
    console.log(was, els.retry.hidden, els.tell.hidden);' "$TMP/page/app.js" 2>&1) || { fail "app.js did not run: $out"; return; }
  [ "$(sed -n 1p <<< "$out")" = 'ABC-5: its screen, idle true false false  false ""' ] ||
    fail "the view of a card whose agent is idle shows Retry, or no form: $out"
  [ "$(sed -n 2p <<< "$out")" = 'ABC-5: its screen, error true false false false  false ""' ] ||
    fail "the view of a card whose agent hit an error does not show Retry and the form: $out"
  [ "$(sed -n 3p <<< "$out")" = '1 {"space":"shop","card":"ABC-5","text":"Go on."} false false false <p class="note sent">✓ Sent: Go on.</p> false ""' ] ||
    fail "Send does not post a message for an agent that hit an error to /api/tell, as for an idle one: $out"
  [ "$(sed -n 4p <<< "$out")" = '2 false true false <p class="note">Sending…</p> true "half typed"' ] ||
    fail "Retry being sent does not say so, with Retry and Send taking no tap, or a second tap posted again: $out"
  [ "$(sed -n 5p <<< "$out")" = '{"space":"shop","card":"ABC-5","text":"continue"} false false false <p class="said">ABC-5&#38;#39;s agent is not running: its tab t holds its own shell alone. Nothing was typed.</p> false "half typed" 1' ] ||
    fail "Retry does not post continue for the card, or one the server refused does not say why, with Retry back, the box as typed and the screen read again: $out"
  [ "$(sed -n 6p <<< "$out")" = '3 {"space":"shop","card":"ABC-5","text":"continue"} true false false <p class="note sent">✓ Sent: continue</p> false "half typed" 1 true' ] ||
    fail "Retry the server took does not say continue was sent, read the screen again and go once the agent works, with the box as typed: $out"
  [ "$(sed -n 7p <<< "$out")" = 'false true true' ] ||
    fail "a screen the server refused shows Retry: $out"
}

# page_js <wide|narrow> <address> <checks>: what node prints for the checks,
# JavaScript run once the page's app.js has run and settled in node, on a
# stand-in page and server, as in case_web_page_opens_a_card_and_goes_back,
# in a window as wide as view.js's WIDE, or in a narrow one, with no
# matchMedia, opened at <address>, as #card/shop/ABC-5, or none. The
# server gives the questions, the cards and the log of CARDS_SAMPLE,
# CARD_SAMPLE's view for any card, and "Done." for a post. The checks have:
# reads and posts, the paths read and the posts made, each with its body;
# questions and shown, what /api/asks and /api/log give from then on;
# timers, each [f, ms] app.js set; els, the page's parts by ID; queries, the
# media queries app.js asked for; resize(matches), which has a wide window
# cross WIDE, as its change event says; history, which keeps a stack, with
# pushed, the addresses pushed; click(id, data), a tap on a button of that
# part with that data, as click("side", { go: "cards" }) for the sidebar's
# Cards; row(id), the button of a card's row or of its card on the board,
# and li(id), its whole item; settle(); and view.js's WIDE. Each part takes
# setAttribute, which sets the property of that name, as the menu button's
# aria-expanded. docOn has each listener app.js put on the document, by its
# type, each [f, options]; touch(type, x, y, inside) sends each listener of
# that type, as "touchstart", a touch of one finger at x, y, on a part
# inside the one a selector names, as ".board", or inside none, null; and
# prevented has the type of each touch whose preventDefault was called.
# Fails, saying why, when there is no node.
page_js() {
  [ -n "$NODE" ] || { echo "there is no node on the PATH the tests started with, and it takes one to run app.js"; return 1; }
  page_code
  "$NODE" --input-type=module -e "$CARDS_SAMPLE$CARD_SAMPLE"'
    import { pathToFileURL } from "node:url";
    const [app, layout, start] = process.argv.slice(1);
    const { WIDE } = await import(pathToFileURL(app.replace(/app\.js$/, "view.js")).href);
    const reads = [];
    const posts = [];
    let questions = asks;
    let shown = log;
    globalThis.fetch = async (path, init = {}) => {
      reads.push(path);
      if (init.method === "POST") posts.push(`${path} ${init.body}`);
      const body = init.method === "POST" ? { said: "Done." } : path === "/api/asks" ? questions : path === "/api/cards" ? cards
        : path === "/api/log" ? shown : path.startsWith("/api/card?") ? card : path.startsWith("/api/brief?") ? brief : null;
      return { ok: true, status: 200, json: async () => body };
    };
    const timers = [];
    globalThis.setTimeout = (f, ms) => { timers.push([f, ms]); return timers.length; };
    globalThis.clearTimeout = () => {};
    globalThis.HTMLTextAreaElement = class {};
    const on = {};
    const el = (id) => ({ textContent: "", className: "", innerHTML: "", hidden: false, setAttribute(n, v) { this[n] = String(v); }, scrollTop: 0, contains: () => false,
      querySelectorAll: () => [], addEventListener: (type, f) => { on[`${id} ${type}`] = f; } });
    const els = Object.fromEntries(["machine", "machines", "host", "heading", "status", "list", "cards", "cards-status", "card-list", "card", "side", "menu", "scrim", "pane"]
      .map((id) => [id, el(id)]));
    els.card.hidden = true;
    const docOn = {};
    globalThis.document = { getElementById: (id) => els[id], activeElement: null, visibilityState: "visible",
      addEventListener: (type, f, opts) => { (docOn[type] ??= []).push([f, opts]); } };
    const winOn = {};
    const queries = [];
    const media = { matches: true, on: [] };
    globalThis.window = { addEventListener: (type, f) => { winOn[type] = f; }, scrollTo: () => {},
      ...(layout === "wide" ? { matchMedia: (q) => {
        queries.push(q);
        return { media: q, get matches() { return q === WIDE && media.matches; },
          addEventListener: (type, f) => { if (type === "change") media.on.push(f); } };
      } } : {}) };
    globalThis.location = { hash: start, pathname: "/", search: "" };
    const pushed = [];
    const stack = [{ state: null, hash: start }];
    let at = 0;
    globalThis.history = {
      get state() { return stack[at].state; },
      pushState: (s, _t, url) => { stack.splice(at + 1, stack.length, { state: s, hash: url }); at += 1; pushed.push(url); location.hash = url; },
      replaceState: (s, _t, url) => { stack[at] = { state: s, hash: String(url).startsWith("#") ? url : "" }; location.hash = stack[at].hash; },
      go: (n) => {
        if (!n || at + n < 0 || at + n >= stack.length) return;
        at += n;
        location.hash = stack[at].hash;
        winOn.popstate({});
      },
      back: () => history.go(-1) };
    const settle = async () => { for (let i = 0; i < 20; i++) await new Promise((r) => setImmediate(r)); };
    const resize = async (matches) => {
      media.matches = matches;
      media.on.forEach((f) => f({ matches }));
      await settle();
    };
    const click = async (id, data) => {
      const b = { dataset: data };
      b.closest = () => b;
      on[`${id} click`]({ target: b });
      await settle();
    };
    const prevented = [];
    const touch = async (type, x, y, inside = null) => {
      const target = { closest: (sel) => (inside && sel.split(",").map((s) => s.trim()).includes(inside) ? target : null) };
      const e = { target, touches: [{ clientX: x, clientY: y }], preventDefault: () => prevented.push(type) };
      (docOn[type] ?? []).forEach(([f]) => f(e));
      await settle();
    };
    const li = (id) => els["card-list"].innerHTML.split("<li>").find((p) => p.includes(`data-card="${id}">`)) ?? "";
    const row = (id) => (li(id).match(/^<button[^>]*>/) ?? [""])[0];
    await import(pathToFileURL(app).href);
    await settle();
'"$3" "$TMP/page/app.js" "$1" "$2" 2>&1
}

# wide_page_js <address> <checks>: what page_js prints for the checks, in a
# window as wide as view.js's WIDE.
wide_page_js() {
  page_js wide "$@"
}

# The page's app.js, run in node in a narrow window and in a wide one
# (page_js), opened at the bare address: the main pane shows the questions,
# their heading and the line under it, and nothing else, the cards, the
# machine's strip and a card's view hidden, though the cards are drawn, so
# that they show as soon as Cards is tapped. The sidebar holds Needs you,
# marked, with how many questions wait, the sessions, Cards, and This
# machine, until the machine's name is read.
case_web_page_shows_the_questions_alone() {
  local out layout
  for layout in narrow wide; do
    out=$(page_js "$layout" "" '
      console.log(els.heading.hidden, els.status.hidden, els.list.hidden, els.cards.hidden, els.host.hidden, els.card.hidden);
      console.log(els.list.innerHTML.includes("data-question=\"21\""), els["card-list"].innerHTML.includes("data-card=\"ABC-5\""));
      console.log(els.side.innerHTML.replace(/<li class="sessions">.*?<\/section><\/li>/s, ""), els.side.innerHTML.includes("<li class=\"sessions\">"));') || { fail "app.js did not run in a $layout window: $out"; return; }
    [ "$(sed -n 1p <<< "$out")" = 'false false false true true true' ] ||
      fail "a $layout window at the bare address does not show the questions alone: $out"
    [ "$(sed -n 2p <<< "$out")" = 'true true' ] || fail "a $layout window does not draw the questions, or the cards behind them: $out"
    [ "$(sed -n 3p <<< "$out")" = '<ul class="side-list"><li><button type="button" class="side-entry" data-go="asks" aria-current="page">Needs you <span class="count">3</span></button></li><li><button type="button" class="side-entry" data-go="cards">Cards</button></li><li><button type="button" class="side-entry" data-go="machine">This machine</button></li></ul> true' ] ||
      fail "a $layout window's sidebar does not hold Needs you, marked, with its count, the sessions, Cards and This machine: $out"
  done
}

# The sidebar's entries (view.js's sideHtml): Needs you with how many
# questions wait, or no count before they are read, Cards, and the
# machine's name, as text, the view shown marked, and none marked for a
# card's view. #cards and #machine are the addresses of the cards' view and
# the machine's (targetOf, hashOf), and any other address but a card's is
# the questions. The page's app.js, run in node in a narrow window
# (page_js): a tap on Cards shows the cards' view alone at #cards, marked in
# the sidebar, as a list, List pressed, whose Start posts the card. A tap
# on the machine's entry shows its strip alone at #machine, with its CPU
# figure and its tests line, as /api/host gives them. A tap on the entry
# of the view shown pushes nothing. The browser's back goes back to the
# cards, and Needs you goes back to the questions, past the views opened
# since.
case_web_page_opens_the_cards_and_the_machine_from_the_sidebar() {
  local out
  out=$(view_js '
    console.log(sideHtml("cards", null, "<m>"));
    console.log(sideHtml("card", 0, "mac-a").includes("aria-current"), sideHtml("machine", 2, "mac-a").includes("data-go=\"machine\" aria-current=\"page\""));
    console.log(JSON.stringify([targetOf("#cards"), targetOf("#machine"), targetOf("#host"), targetOf(""), targetOf("cards")]),
      hashOf({ view: "cards" }), hashOf({ view: "machine" }));') || { fail "$out"; return; }
  [ "$(sed -n 1p <<< "$out")" = '<ul class="side-list"><li><button type="button" class="side-entry" data-go="asks">Needs you</button></li><li><button type="button" class="side-entry" data-go="cards" aria-current="page">Cards</button></li><li><button type="button" class="side-entry" data-go="machine"><span class="machine">&#60;m&#62;</span></button></li></ul>' ] ||
    fail "the sidebar does not mark Cards, or name the machine as text, or counts the questions before they are read: $out"
  [ "$(sed -n 2p <<< "$out")" = 'false true' ] || fail "the sidebar marks an entry for a card's view, or does not mark the machine's: $out"
  [ "$(sed -n 3p <<< "$out")" = '[{"view":"cards"},{"view":"machine"},null,null,null] #cards #machine' ] ||
    fail "#cards and #machine are not the addresses of the cards' view and the machine's: $out"
  out=$(page_js narrow "" '
    const views = () => [location.hash || "-", els.list.hidden, els.cards.hidden, els.host.hidden, els.card.hidden].join(" ");
    await click("side", { go: "cards" });
    console.log(views(), els.side.innerHTML.includes("data-go=\"cards\" aria-current=\"page\""), els.side.innerHTML.includes("data-go=\"asks\" aria-current"));
    console.log(els["card-list"].innerHTML.includes("data-view=\"list\" aria-pressed=\"true\""), li("WEB-7").includes("data-act=\"start\""));
    await click("card-list", { act: "start", space: "site", card: "WEB-7" });
    console.log(posts.join(" | "));
    await click("side", { go: "cards" });
    console.log(pushed.join(" "));
    const base = globalThis.fetch;
    const GB = 1024 ** 3;
    globalThis.fetch = async (path, init) => (path === "/api/host" ? { ok: true, status: 200, json: async () => ({ machine: null,
      cpu: { user: 15.2, sys: 7.6 }, memory: { total: 16 * GB, used: 9.4 * GB, pressure: "normal", swap: 0, claude: 3.3 * GB },
      tests: { tests: "share", note: "No test runs going", runs: [] } }) } : base(path, init));
    await click("side", { go: "machine" });
    await timers.filter(([f]) => f.name === "readHost").at(-1)[0]();
    for (let i = 0; i < 1000 && !els.host.innerHTML.includes("CPU"); i++) await new Promise((r) => setImmediate(r));
    console.log(views(), els.side.innerHTML.includes("data-go=\"machine\" aria-current=\"page\""));
    console.log(els.host.innerHTML.includes("<span class=\"what\">CPU</span> 23%"), els.host.innerHTML.includes("No test runs going · share</button>"));
    history.back();
    await settle();
    console.log(views());
    await click("side", { go: "machine" });
    await click("side", { go: "asks" });
    console.log(views(), els.side.innerHTML.includes("data-go=\"asks\" aria-current=\"page\""));') || { fail "app.js did not run: $out"; return; }
  [ "$(sed -n 1p <<< "$out")" = '#cards true false true true true false' ] ||
    fail "a tap on Cards does not show the cards alone at #cards, marked in the sidebar: $out"
  [ "$(sed -n 2p <<< "$out")" = 'true true' ] || fail "the cards' view does not show the list, List pressed, with WEB-7 offered Start: $out"
  [ "$(sed -n 3p <<< "$out")" = '/api/start {"space":"site","card":"WEB-7"}' ] || fail "Start in the cards' view does not post the card: $out"
  [ "$(sed -n 4p <<< "$out")" = '#cards' ] || fail "a tap on the entry of the view shown pushes an address: $out"
  [ "$(sed -n 5p <<< "$out")" = '#machine true true false true true' ] ||
    fail "a tap on the machine's entry does not show its strip alone at #machine, marked in the sidebar: $out"
  [ "$(sed -n 6p <<< "$out")" = 'true true' ] || fail "the machine's view does not show its CPU and its tests line: $out"
  [ "$(sed -n 7p <<< "$out")" = '#cards true false true true' ] || fail "the browser's back from the machine's view does not show the cards: $out"
  [ "$(sed -n 8p <<< "$out")" = '- false true true true true' ] ||
    fail "Needs you does not go back to the questions past the views opened since, marked in the sidebar: $out"
}

# The sessions in the sidebar (view.js's sessions, stateOf and sideHtml), as
# mac-a's page draws them over CARDS_SAMPLE merged with mac-b's cards: every
# card with an agent running or parked, under a heading for its machine, the
# page's own first, between Needs you and Cards. Each machine's sessions come
# in order of need, then by ID, across its spaces. Each shows its ID, its
# title and its space, and an icon for its state, with the state's name, and
# the row's word, in words on hover and for a screen reader: a row for each
# state, ABC-9 stuck, ABC-2 parked, ABC-4 waiting on you, marked as the open
# card's, and ABC-5 working, and mac-b's ABC-21, parked while its pr step
# waits on its checks, as working, as the card list colours it, since it
# waits on nothing of yours. ABC-6, asking with no agent running, and ABC-1,
# with none, have no session. With mac-a alone, before its name is read, its
# sessions are under This machine. With no session, the sidebar says so, and
# before the log is read it shows no sessions at all.
case_web_page_lists_the_sessions_by_machine() {
  local out row id want
  out=$(view_order_js "$CARDS_SAMPLE"'
    const B = {
      asks: { spaces: [{ space: "site", questions: [] }] },
      log: { spaces: [
        { space: "shop", cards: [{ card: "ABC-20", status: "done", stand: "build", running: true, parked: false, word: "Working",
          mark: "working", need: 3, for: "1m", agent: null, below: null }, { card: "ABC-21", status: "waiting", stand: "pr",
          running: false, parked: true, word: "Waiting", mark: "working", need: 3, for: "2m", agent: null, below: null }] },
        { space: "site", cards: [{ card: "WEB-2", status: "needs-human", stand: "breakdown", running: true, parked: false,
          word: "Approve?", mark: "needs-human", need: 1, for: "5m", agent: null, below: null }] }] },
      cards: { spaces: [
        { space: "shop", statuses: [{ name: "In Progress", type: "started", cards: [{ space: "shop", id: "ABC-20", title: "Twenty" },
          { space: "shop", id: "ABC-21", title: "Twenty-one" }] }] },
        { space: "site", statuses: [{ name: "Todo", type: "unstarted", cards: [{ space: "site", id: "WEB-2", title: "Two <b>" }] }] }] } };
    const m = merged([{ machine: "mac-a", log, cards, asks }, { machine: "mac-b", ...B }], "mac-a");
    const groups = sessions(cardsBySpace(m.log, m.cards, order, m.away, m.asks), order, "mac-a");
    console.log(groups.map((g) => `${g.machine}: ${g.rows.map((r) => `${r.space}/${r.id}:${stateOf(r)}`).join(" ")}`).join(" | "));
    const html = sideHtml("card", 3, "mac-a", groups, { space: "shop", card: "ABC-4" });
    const li = (id) => (html.split("<li>").find((p) => p.includes(`data-card="${id}"`)) ?? "").split("</li>")[0];
    for (const id of ["ABC-9", "ABC-2", "ABC-4", "ABC-5", "WEB-2", "ABC-21"]) console.log(li(id));
    const headings = (h) => [...h.matchAll(/<h2 class="side-heading">(.*?)<\/h2>/g)].map((x) => x[1]).join(" | ");
    console.log(headings(html), html.indexOf("data-go=\"asks\"") < html.indexOf("class=\"sessions\"") &&
      html.indexOf("class=\"sessions\"") < html.indexOf("data-go=\"cards\""), html.includes("data-card=\"ABC-6\""), html.includes("data-card=\"ABC-1\""));
    const alone = merged([{ log, cards, asks }], null);
    const mine = sideHtml("asks", 3, null, sessions(cardsBySpace(alone.log, alone.cards, order, alone.away, alone.asks), order, null));
    console.log(headings(mine), (mine.match(/class="session"/g) ?? []).length);
    const none = sideHtml("asks", 0, "mac-a", sessions(cardsBySpace({ spaces: [] }, cards, order), order, "mac-a"));
    console.log(none.includes("<p class=\"note\">No sessions running or parked.</p>"), sideHtml("asks", 0, "mac-a", null) === sideHtml("asks", 0, "mac-a"),
      sideHtml("asks", 0, "mac-a").includes("sessions"));') || { fail "$out"; return; }
  [ "$(sed -n 1p <<< "$out")" = 'mac-a: shop/ABC-9:stuck shop/ABC-2:parked shop/ABC-4:waiting shop/ABC-5:working | mac-b: site/WEB-2:waiting shop/ABC-20:working shop/ABC-21:working' ] ||
    fail "the sessions are not each machine's running and parked cards, the page's own first, in order of need, then by ID, across spaces: $out"
  row=2
  # Each is a session's ID, then its button: the icon for its state, with
  # the state's name in words, then its ID, its title and its space.
  for want in \
    'ABC-9|<button type="button" class="session" data-space="shop" data-card="ABC-9" data-machine="mac-a"><span class="state stuck" role="img" title="Stuck" aria-label="Stuck">!</span> <span class="id">ABC-9</span> <span class="title">Nine</span> <span class="space">shop</span></button>' \
    'ABC-2|<button type="button" class="session" data-space="shop" data-card="ABC-2" data-machine="mac-a"><span class="state parked" role="img" title="Parked: Asking" aria-label="Parked: Asking">‖</span> <span class="id">ABC-2</span> <span class="title">Two</span> <span class="space">shop</span></button>' \
    'ABC-4|<button type="button" class="session" aria-current="true" data-space="shop" data-card="ABC-4" data-machine="mac-a"><span class="state waiting" role="img" title="Waiting on you: Merge?" aria-label="Waiting on you: Merge?">?</span> <span class="id">ABC-4</span> <span class="title">Four</span> <span class="space">shop</span></button>' \
    'ABC-5|<button type="button" class="session" data-space="shop" data-card="ABC-5" data-machine="mac-a"><span class="state working" role="img" title="Working" aria-label="Working">●</span> <span class="id">ABC-5</span> <span class="title">Five</span> <span class="space">shop</span></button>' \
    'WEB-2|<button type="button" class="session" data-space="site" data-card="WEB-2" data-machine="mac-b"><span class="state waiting" role="img" title="Waiting on you: Approve?" aria-label="Waiting on you: Approve?">?</span> <span class="id">WEB-2</span> <span class="title">Two &#60;b&#62;</span> <span class="space">site</span></button>' \
    'ABC-21|<button type="button" class="session" data-space="shop" data-card="ABC-21" data-machine="mac-b"><span class="state working" role="img" title="Working: Waiting" aria-label="Working: Waiting">●</span> <span class="id">ABC-21</span> <span class="title">Twenty-one</span> <span class="space">shop</span></button>'; do
    id=${want%%|*}
    [ "$(sed -n "${row}p" <<< "$out")" = "${want#*|}" ] || fail "$id's session does not show its state's icon and name, its ID, title and space: $(sed -n "${row}p" <<< "$out")"
    row=$((row + 1))
  done
  [ "$(sed -n 8p <<< "$out")" = '<span class="machine">mac-a</span> | <span class="machine">mac-b</span> true false false' ] ||
    fail "the sessions are not under a heading for each machine between Needs you and Cards, or a card with no agent has one: $(sed -n 8p <<< "$out")"
  [ "$(sed -n 9p <<< "$out")" = 'This machine 4' ] || fail "the page's own sessions are not under This machine before its name is read: $(sed -n 9p <<< "$out")"
  [ "$(sed -n 10p <<< "$out")" = 'true true false' ] ||
    fail "the sidebar does not say there is no session, or shows sessions before the log is read: $(sed -n 10p <<< "$out")"
}

# The page's app.js, run in node in a window as wide as view.js's WIDE
# (wide_page_js), opened at ABC-5's address: the log is read every 5
# seconds or less, and after its next read, the sidebar shows ABC-1, which
# started running, as working, ABC-2, parked and resumed, as working, and
# ABC-9, whose session ended, no more, with ABC-5's session marked and its
# view left as it was, with no reload.
case_web_page_keeps_the_sidebar_up() {
  local out
  out=$(wide_page_js "#card/shop/ABC-5" '
    const timer = (name) => timers.filter(([f]) => f.name === name).at(-1);
    const state = (id) => ((els.side.innerHTML.split("<li>").find((p) => p.includes(`data-card="${id}"`)) ?? "").match(/class="state ([a-z]+)"/) ?? [, "none"])[1];
    const states = () => ["ABC-1", "ABC-2", "ABC-9", "ABC-5"].map((id) => `${id}:${state(id)}`).join(" ");
    console.log(timer("readLog")[1] <= 5000, states());
    const view = els.card.innerHTML;
    shown = { spaces: [{ ...log.spaces[0], cards: log.spaces[0].cards.map((c) => (c.card === "ABC-1"
      ? { ...c, stand: "build", running: true, word: "Working", mark: "working", need: 3, for: "1s" }
      : c.card === "ABC-2" ? { ...c, status: "answered", running: true, parked: false, word: "Working", mark: "working", need: 3 }
        : c.card === "ABC-9" ? { ...c, running: false, word: null, mark: null, need: null } : c)) }] };
    await timer("readLog")[0]();
    await settle();
    console.log(states(), els.side.innerHTML.includes("aria-current=\"true\" data-space=\"shop\" data-card=\"ABC-5\""),
      els.card.hidden, els.card.innerHTML === view);') || { fail "app.js did not run: $out"; return; }
  [ "$(sed -n 1p <<< "$out")" = 'true ABC-1:none ABC-2:parked ABC-9:stuck ABC-5:working' ] ||
    fail "the log is not read every 5 seconds or less, or the sidebar does not show the sessions as the log has them: $out"
  [ "$(sed -n 2p <<< "$out")" = 'ABC-1:working ABC-2:working ABC-9:none ABC-5:working true false true' ] ||
    fail "the sidebar does not keep up with a card that starts, one resumed and one that ends, or the open view does not stay as it was: $out"
}

# The page's app.js, run in node in a narrow window and in a wide one
# (page_js): a tap on ABC-5's session in the sidebar, with the drawer open in
# the narrow window, reads its view and its agent's terminal, pushes
# #card/shop/ABC-5 and shows its view alone in the main pane, as a tap on a
# card does, with its session marked; the drawer closes in the narrow
# window, and the sidebar stays beside the pane in the wide one. A second
# tap on the session of the view that shows pushes nothing.
case_web_page_opens_a_session() {
  local out layout want
  for layout in narrow wide; do
    out=$(page_js "$layout" "" '
      const drawer = () => [els.side.className || "-", els.side.inert, els.scrim.hidden, els.menu["aria-expanded"]].join(" ");
      if ("'"$layout"'" === "narrow") await click("menu", {});
      reads.length = 0;
      await click("side", { space: "shop", card: "ABC-5" });
      console.log(reads.sort().join(" "));
      console.log(pushed.join(" "), els.list.hidden, els.card.hidden, els.card.innerHTML.includes("Running the tests."),
        els.side.innerHTML.includes("aria-current=\"true\" data-space=\"shop\" data-card=\"ABC-5\""), drawer());
      await click("side", { space: "shop", card: "ABC-5" });
      console.log(pushed.join(" "));') || { fail "app.js did not run in a $layout window: $out"; return; }
    [ "$(sed -n 1p <<< "$out")" = '/api/brief?space=shop&card=ABC-5 /api/card?space=shop&card=ABC-5 /api/screen?space=shop&card=ABC-5' ] ||
      fail "a tap on a session in a $layout window does not read its card's view and its agent's terminal: $out"
    case $layout in
      narrow) want='#card/shop/ABC-5 true false true true - true true false' ;;
      wide) want='#card/shop/ABC-5 true false true true - false true false' ;;
    esac
    [ "$(sed -n 2p <<< "$out")" = "$want" ] ||
      fail "a tap on a session in a $layout window does not open its view alone at its address, marked, with the drawer closed: $out"
    [ "$(sed -n 3p <<< "$out")" = '#card/shop/ABC-5' ] || fail "a tap on the session of the view that shows in a $layout window pushes an address: $out"
  done
}

# The page's app.js, run in node in a narrow window and in a wide one
# (page_js): from the cards' view, a tap on ABC-5 reads its view, its agent's
# terminal with it, pushes its address and shows its view alone in the main
# pane, from its top, with ← Needs you and no entry of the sidebar marked.
# ← Needs you goes back to the questions, past the cards' view. The
# browser's back from a card's view opened from the cards shows the cards
# again.
case_web_page_opens_a_card_in_the_main_pane_alone() {
  local out layout
  for layout in narrow wide; do
    out=$(page_js "$layout" "" '
      await click("side", { go: "cards" });
      reads.length = 0;
      els.pane.scrollTop = 300;
      await click("card-list", { space: "shop", card: "ABC-5" });
      console.log(reads.sort().join(" "));
      console.log(pushed.join(" "), els.list.hidden, els.cards.hidden, els.host.hidden, els.card.hidden, els.pane.scrollTop,
        els.card.innerHTML.includes("Running the tests."), els.card.innerHTML.includes("data-back=\"\">← Needs you</button>"),
        els.side.innerHTML.includes("aria-current=\"page\""));
      await click("card", { back: "" });
      console.log(JSON.stringify(location.hash), els.list.hidden, els.cards.hidden, els.card.hidden);
      await click("side", { go: "cards" });
      await click("card-list", { space: "shop", card: "ABC-2" });
      history.back();
      await settle();
      console.log(location.hash, els.cards.hidden, els.card.hidden);') || { fail "app.js did not run in a $layout window: $out"; return; }
    [ "$(sed -n 1p <<< "$out")" = '/api/brief?space=shop&card=ABC-5 /api/card?space=shop&card=ABC-5 /api/screen?space=shop&card=ABC-5' ] ||
      fail "a tap on a card in a $layout window does not read its view and its agent's terminal: $out"
    [ "$(sed -n 2p <<< "$out")" = '#cards #card/shop/ABC-5 true true true false 0 true true false' ] ||
      fail "a tap on a card in a $layout window does not show its view alone, from its top, at its address, with ← Needs you: $out"
    [ "$(sed -n 3p <<< "$out")" = '"" false true true' ] || fail "← Needs you in a $layout window does not go back to the questions: $out"
    [ "$(sed -n 4p <<< "$out")" = '#cards false true' ] || fail "the browser's back from a card's view in a $layout window does not show the cards: $out"
  done
}

# The page's app.js, run in node in a window as wide as view.js's WIDE
# (wide_page_js), opened at ABC-5's address: while the view shows, the
# questions and the log are read every 5 seconds or less, and a question
# asked since adds to Needs you's count in the sidebar, with the view left
# as it was. ← Needs you, from an address the page did not put there, shows
# the questions in place of it, with that question; a tap on its answer
# posts it, and Cards, as a list, shows ABC-2 moved to another step, and
# WEB-7's Start posts that card.
case_web_page_keeps_the_questions_and_the_cards_reading_while_a_card_is_open() {
  local out
  out=$(wide_page_js "#card/shop/ABC-5" '
    const timer = (name) => timers.filter(([f]) => f.name === name).at(-1);
    console.log(timer("readAsks")[1] <= 5000, timer("readLog")[1] <= 5000, els.list.hidden, els.cards.hidden, els.card.hidden,
      els.side.innerHTML.includes("<span class=\"count\">3</span>"));
    const view = els.card.innerHTML;
    questions = { spaces: [{ space: "shop", questions: [...asks.spaces[0].questions,
      { id: "24", space: "shop", card: "ABC-9", kind: "choice", step: "build", seconds: 5, text: "Go on?", options: ["yes", "no"],
        running: true, parked: false }] }] };
    shown = { spaces: [{ ...log.spaces[0], cards: log.spaces[0].cards.map((c) => (c.card === "ABC-2" ? { ...c, stand: "pr", for: "1s" } : c)) }] };
    await timer("readAsks")[0]();
    await timer("readLog")[0]();
    await settle();
    console.log(els.card.hidden, els.card.innerHTML === view, els.side.innerHTML.includes("<span class=\"count\">4</span>"));
    await click("card", { back: "" });
    console.log(JSON.stringify(location.hash), els.list.hidden, els.card.hidden, els.list.innerHTML.includes("Go on?"));
    await click("list", { space: "shop", card: "ABC-9", question: "24", answer: "yes", label: "yes" });
    await click("side", { go: "cards" });
    await click("card-list", { view: "list" });
    console.log(li("ABC-2").includes("<span class=\"stand\">pr</span>"), li("WEB-7").includes("data-act=\"start\""));
    await click("card-list", { act: "start", space: "site", card: "WEB-7" });
    console.log(posts.join(" | "));') || { fail "app.js did not run: $out"; return; }
  [ "$(sed -n 1p <<< "$out")" = 'true true true true false true' ] ||
    fail "the questions and the log are not read every 5 seconds or less while a card's view shows alone: $out"
  [ "$(sed -n 2p <<< "$out")" = 'false true true' ] ||
    fail "a question asked while a card's view shows does not add to Needs you's count, or the view does not stay as it was: $out"
  [ "$(sed -n 3p <<< "$out")" = '"" false true true' ] || fail "← Needs you does not show the questions, with the one asked since: $out"
  [ "$(sed -n 4p <<< "$out")" = 'true true' ] || fail "Cards does not show ABC-2 moved to another step, or WEB-7 offered Start: $out"
  [ "$(sed -n 5p <<< "$out")" = '/api/answer {"space":"shop","card":"ABC-9","question":"24","answer":"yes"} | /api/start {"space":"site","card":"WEB-7"}' ] ||
    fail "an answer or a start tapped after a card's view is not posted: $out"
}

# The page's app.js, run in node in a window as wide as view.js's WIDE
# (wide_page_js), opened at a card's address, at #cards and at #machine: as
# the window narrows past WIDE and widens again, the main pane keeps the
# view open, alone, at its address, and reads nothing again.
case_web_page_switches_layout_as_the_window_crosses_1024_pixels() {
  local out start
  for start in "#card/shop/ABC-5" "#cards" "#machine"; do
    out=$(wide_page_js "$start" '
      const shows = () => [location.hash, els.list.hidden, els.cards.hidden, els.host.hidden, els.card.hidden].join(" ");
      reads.length = 0;
      const before = shows();
      await resize(false);
      const narrow = shows();
      await resize(true);
      console.log(before === narrow && narrow === shows(), shows(), reads.length,
        els.card.innerHTML.includes("Running the tests."), els["card-list"].innerHTML.includes("<div class=\"board\">"));') ||
      { fail "app.js did not run at $start: $out"; return; }
    case $start in
      '#card/'*) [ "$out" = "true $start true true true false 0 true true" ] || fail "crossing 1024 pixels does not keep the card's view open alone, or reads it again: $out" ;;
      '#cards') [ "$out" = "true $start true false true true 0 false true" ] || fail "crossing 1024 pixels does not keep the cards' view open alone: $out" ;;
      '#machine') [ "$out" = "true $start true true false true 0 false true" ] || fail "crossing 1024 pixels does not keep the machine's view open alone: $out" ;;
    esac
  done
}

# The page's app.js, run in node (page_js). In a narrow window the sidebar
# is a drawer, closed, inert, with the scrim hidden and the menu button's
# aria-expanded false. A tap on the menu button opens it, marked .open, not
# inert, over the scrim, with aria-expanded true; a tap on the scrim closes
# it, a second tap on the menu button closes it, and so does a tap on an
# entry, which opens that entry's view. In a wide window the sidebar always
# shows and is never inert, and the menu button opens no drawer; once the
# window narrows, the drawer is closed, and an open drawer closes as the
# window widens past WIDE, and stays closed as it narrows again.
case_web_page_opens_and_closes_the_drawer() {
  local out
  out=$(page_js narrow "" '
    const drawer = () => [els.side.className || "-", els.side.inert, els.scrim.hidden, els.menu["aria-expanded"]].join(" ");
    console.log(drawer());
    await click("menu", {});
    console.log(drawer());
    await click("scrim", {});
    console.log(drawer());
    await click("menu", {});
    await click("menu", {});
    console.log(drawer());
    await click("menu", {});
    await click("side", { go: "cards" });
    console.log(drawer(), location.hash, els.cards.hidden);') || { fail "app.js did not run: $out"; return; }
  [ "$(sed -n 1p <<< "$out")" = '- true true false' ] || fail "a narrow window does not open with the drawer closed and inert: $out"
  [ "$(sed -n 2p <<< "$out")" = 'open false false true' ] || fail "the menu button does not open the drawer over the scrim: $out"
  [ "$(sed -n 3p <<< "$out")" = '- true true false' ] || fail "a tap on the scrim does not close the drawer: $out"
  [ "$(sed -n 4p <<< "$out")" = '- true true false' ] || fail "a second tap on the menu button does not close the drawer: $out"
  [ "$(sed -n 5p <<< "$out")" = '- true true false #cards false' ] || fail "a tap on an entry does not close the drawer and open its view: $out"
  out=$(wide_page_js "" '
    const drawer = () => [els.side.className || "-", els.side.inert, els.scrim.hidden, els.menu["aria-expanded"]].join(" ");
    console.log(drawer());
    await click("menu", {});
    console.log(drawer());
    await resize(false);
    console.log(drawer());
    await click("menu", {});
    console.log(drawer());
    await resize(true);
    console.log(drawer());
    await resize(false);
    console.log(drawer());') || { fail "app.js did not run: $out"; return; }
  [ "$out" = '- false true false
- false true false
- true true false
open false false true
- false true false
- true true false' ] || fail "the sidebar is not always shown in a wide window, or the drawer does not close as the window crosses WIDE: $out"
}

# view.js's swipeOf, row by row: from where a touch started and where it is
# now, x,y each, with the drawer open or closed, whether it opens the drawer,
# closes it, or neither (-). It opens a closed drawer only from a touch that
# started 24 to 80 pixels in from the left edge, leaving the very edge to
# the browser's back, and moved at least 60 right; it closes an open one
# from a touch that moved at least 60 left; and either moves more across
# than down (LAB-694).
case_web_page_tells_a_swipe_that_opens_or_closes_the_drawer() {
  local rows out
  rows='10,300 90,300 closed -
23,300 90,300 closed -
24,300 84,300 closed open
30,300 90,300 closed open
80,300 140,300 closed open
81,300 160,300 closed -
100,300 180,300 closed -
30,300 70,300 closed -
30,300 100,400 closed -
30,300 90,300 open -
200,300 140,300 open close
200,300 150,300 open -
200,300 140,380 open -
200,300 140,300 closed -'
  out=$(view_js "const rows = $(jq -Rs . <<< "$rows");"'
    console.log(SWIPE.from, SWIPE.to, SWIPE.far);
    for (const r of rows.trim().split("\n")) {
      const [s, n, open] = r.split(" ");
      const [sx, sy] = s.split(",").map(Number);
      const [nx, ny] = n.split(",").map(Number);
      console.log(`${s} ${n} ${open} ${swipeOf({ x: sx, y: sy }, { x: nx, y: ny }, open === "open") ?? "-"}`);
    }') || { fail "$out"; return; }
  [ "$out" = "24 80 60
$rows" ] || fail "swipeOf does not tell the swipes that open and close the drawer: $out"
}

# The page's app.js, run in node (page_js). In a narrow window, a touch that
# starts 30 pixels in and moves 70 right opens the drawer, as the menu button
# does, and one on the open drawer that moves 70 left closes it. One that
# starts in the board or in an agent's terminal, which scroll sideways, or
# at the very edge, which is the browser's back, opens nothing. Every touch
# listener app.js puts on the document is passive, and none calls
# preventDefault, so the browser keeps its edge swipe. In a wide window a
# swipe opens nothing: once the window is narrow, the menu button still
# opens the drawer, as it would not had the swipe opened it (LAB-694).
case_web_page_swipes_the_drawer() {
  local out
  out=$(page_js narrow "" '
    const drawer = () => [els.side.className || "-", els.side.inert, els.scrim.hidden, els.menu["aria-expanded"]].join(" ");
    const swipe = async (x, y, x2, y2, inside = null) => { await touch("touchstart", x, y, inside); await touch("touchmove", x2, y2, inside); };
    await swipe(30, 300, 100, 300);
    console.log(drawer());
    await swipe(200, 300, 130, 300);
    console.log(drawer());
    await swipe(30, 300, 100, 300, ".board");
    console.log(drawer());
    await swipe(30, 300, 100, 300, "#screen-text");
    console.log(drawer());
    await swipe(10, 300, 80, 300);
    console.log(drawer());
    const touches = Object.entries(docOn).filter(([type]) => type.startsWith("touch"));
    console.log(touches.map(([type]) => type).sort().join(" "), touches.every(([, fs]) => fs.every(([, o]) => o?.passive === true)), prevented.length);') ||
    { fail "app.js did not run: $out"; return; }
  [ "$(sed -n 1p <<< "$out")" = 'open false false true' ] || fail "a swipe right from 30 pixels in does not open the drawer: $out"
  [ "$(sed -n 2p <<< "$out")" = '- true true false' ] || fail "a swipe left on the open drawer does not close it: $out"
  [ "$(sed -n 3p <<< "$out")" = '- true true false' ] || fail "a swipe that starts in the board opens the drawer: $out"
  [ "$(sed -n 4p <<< "$out")" = '- true true false' ] || fail "a swipe that starts in an agent's terminal opens the drawer: $out"
  [ "$(sed -n 5p <<< "$out")" = '- true true false' ] || fail "a swipe from the very edge, the browser's back, opens the drawer: $out"
  [ "$(sed -n 6p <<< "$out")" = 'touchmove touchstart true 0' ] || fail "the touch listeners are not all passive, or one calls preventDefault: $out"
  out=$(wide_page_js "" '
    const drawer = () => [els.side.className || "-", els.side.inert, els.scrim.hidden, els.menu["aria-expanded"]].join(" ");
    await touch("touchstart", 30, 300);
    await touch("touchmove", 100, 300);
    console.log(drawer());
    media.matches = false;
    await click("menu", {});
    console.log(drawer());') || { fail "app.js did not run: $out"; return; }
  [ "$out" = '- false true false
open false false true' ] || fail "a swipe in a wide window opens the drawer: $out"
}

# From view.js's WIDE, 1024 pixels, style.css lays out the sidebar beside
# the main pane: index.html puts the sidebar, the scrim and the main pane in
# .panes, under the top; in the @media block, the body is the window's
# height, under which .panes is a grid of the sidebar's column and the main
# pane's, each scrolling on its own, the drawer's slide goes, the menu
# button and the scrim are hidden, and the 640-pixel cap is lifted. Below
# it, #side is a drawer fixed at the left, off the screen until .open, over
# a fixed scrim, its slide turned off under prefers-reduced-motion. The
# menu button, the sidebar's entries and its sessions are 44 pixels high at
# least to tap, and each state of a session's icon has its colour. Nothing
# of the two sides of before is left.
case_web_page_lays_out_the_sidebar_beside_the_main_pane_when_wide() {
  local wide html block want rule css
  wide=$(view_js 'console.log(WIDE);') || { fail "$wide"; return; }
  [ "$wide" = '(min-width: 1024px)' ] || fail "the sidebar does not show beside the main pane from 1024 pixels wide: $wide"
  html=$(cat "$WEB/page/index.html")
  case $html in
    *'</header>
<div class="panes">
<nav id="side" aria-label="Views"></nav>
<div id="scrim" hidden></div>
<main id="pane">'*'</main>
</div>
</body>'*) ;;
    *) fail "index.html does not put the sidebar, the scrim and the main pane in .panes under the top: $html" ;;
  esac
  case $html in
    *'<button type="button" id="menu" class="menu" aria-controls="side" aria-expanded="false" aria-label="Menu">'*) ;;
    *) fail "index.html has no menu button for the drawer, saying it is closed: $html" ;;
  esac
  block=$(awk -v q="@media $wide {" '$0 == q { on = 1 } on { print } on && /^\}/ { exit }' "$WEB/page/style.css")
  [ -n "$block" ] || { fail "style.css has no block for @media $wide"; return; }
  # Each is the first line of a rule in the block, then what the rule gives.
  for want in '  body {|display: flex;' '  body {|flex-direction: column;' '  body {|height: 100dvh;' \
    '  .panes {|display: grid;' '  .panes {|grid-template-columns: 16rem minmax(0, 1fr);' '  .panes {|min-height: 0;' \
    '  #side,|overflow-y: auto;' '  #side,|min-height: 0;' '  #side {|position: static;' '  #side {|transform: none;' \
    '  #menu,|display: none;' '  .column,|max-width: none;'; do
    rule=$(awk -v s="${want%%|*}" '$0 == s { on = 1 } on { print } on && /^  \}/ { on = 0 }' <<< "$block")
    case $rule in
      *"${want#*|}"*) ;;
      *) fail "style.css's block for @media $wide does not give ${want%%|*} ${want#*|}: $rule" ;;
    esac
  done
  case $block in *'  #side,
  #pane {'*) ;; *) fail "style.css's block for @media $wide does not let the sidebar and the main pane each scroll on its own: $block" ;; esac
  case $block in *'  #menu,
  #scrim {'*) ;; *) fail "style.css's block for @media $wide does not hide the menu button and the scrim: $block" ;; esac
  for want in '#side|position: fixed;' '#side|transform: translateX(-100%);' '#side\.open|transform: none;' '#scrim|position: fixed;' \
    '\.menu|min-height: 44px;' '\.side-entry|font-size: 16px;' '\.side-entry|min-height: 44px;' '\.session|min-height: 44px;' \
    '\.state\.stuck|color: var(--problem);' '\.state\.parked|color: var(--muted);' '\.state\.waiting|color: var(--blocked);' \
    '\.state\.working|color: var(--working);'; do
    rule=$(awk "/^${want%%|*} \\{/,/^\\}/" "$WEB/page/style.css")
    case $rule in
      *"${want#*|}"*) ;;
      *) fail "style.css does not give ${want%%|*} ${want#*|}: $rule" ;;
    esac
  done
  css=$(cat "$WEB/page/style.css")
  case $css in
    *'@media (prefers-reduced-motion: reduce) {
  #side {
    transition: none;'*) ;;
    *) fail "the drawer still slides for those who ask for less motion" ;;
  esac
  for want in '.panes:has(' '#card .back' 'border-left: 1px solid var(--border);' '.side,'; do
    case $css in *"$want"*) fail "style.css still has the two sides of before: $want" ;; esac
  done
}

# --- starting, resuming and closing a card -------------------------------------

# What `task log --all --json` and `task ls --all --json` give for shop: A-1
# running, which can be closed, in Backlog; A-2 parked; A-3 stuck, whose
# close waits; A-4 working, which cannot be closed yet; A-5, on plan with no
# agent, in Backlog and approved; and the open cards with no hand-offs: A-6
# in Backlog, A-7 in Backlog and approved, A-8 in Backlog and held, A-9 in
# Triage and A-10 in Todo.
ACTS_SAMPLE='
const log = { spaces: [{ space: "shop", cards: [
  { card: "A-1", stand: "build", running: true, parked: false, word: "Working", mark: "working", need: 3, for: "1m", close: true, closing: false },
  { card: "A-2", stand: "review", running: false, parked: true, word: "Asking", mark: "needs-human", need: 1, for: "2m", close: false, closing: false },
  { card: "A-3", stand: "build", running: true, parked: false, word: "Stuck", mark: "stuck", need: 0, for: "3m", close: true, closing: true },
  { card: "A-4", stand: "build", running: true, parked: false, word: "Working", mark: "working", need: 3, for: "4m", close: false, closing: false },
  { card: "A-5", stand: "plan", running: false, parked: false, word: null, mark: null, need: null, for: "1d", close: false, closing: false } ] }] };
const cards = { spaces: [{ space: "shop", statuses: [
  { name: "Triage", type: "triage", cards: [{ space: "shop", id: "A-9", title: "Nine" }] },
  { name: "Backlog", type: "backlog", cards: [
    { space: "shop", id: "A-1", title: "One" }, { space: "shop", id: "A-5", title: "Five", waits: true },
    { space: "shop", id: "A-6", title: "Six" }, { space: "shop", id: "A-7", title: "Seven", waits: true },
    { space: "shop", id: "A-8", title: "Eight", held: true, waitsOn: [{ id: "A-1" }] }] },
  { name: "Todo", type: "unstarted", cards: [{ space: "shop", id: "A-10", title: "Ten" }] },
  { name: "In Progress", type: "started", cards: [
    { space: "shop", id: "A-2", title: "Two" }, { space: "shop", id: "A-3", title: "Three" }, { space: "shop", id: "A-4", title: "Four" }] }] }] };
'

# Beside a card's row, under it, the page offers what the card list offers
# it, by the card list's rules: Start for a card neither running nor parked,
# whose status in Linear is of the type triage or backlog, that nothing
# holds and that its waits does not say is approved; Resume for a parked
# card; and Close where the log says the card can be closed, which reads
# Closing… and takes no tap while the log says a close waits for it. A row
# with none of them has nothing beside it, and the buttons of a card built
# on another's row are as far in as it. While one is under way, its button
# says so, and no button takes a tap.
case_web_page_offers_start_resume_and_close_where_the_card_list_does() {
  local out
  out=$(view_order_js "$ACTS_SAMPLE"'
    const spaces = cardsBySpace(log, cards, order);
    console.log(spaces[0].rows.map((r) => `${r.id}:${actsOf(r).join("+") || "-"}`).join(" "));
    const html = cardList(spaces);
    const li = (h, id) => (h.split("<li>").find((p) => p.includes(`data-card="${id}">`)) ?? "").replace(/<\/li>.*$/s, "");
    const acts = (h, id) => li(h, id).slice(li(h, id).indexOf("</button>") + 9);
    console.log(acts(html, "A-6"));
    console.log(acts(html, "A-2"));
    console.log(acts(html, "A-3"));
    console.log(["A-4", "A-5", "A-7", "A-8", "A-10"].map((id) => acts(html, id) === "").join(" "));
    const busy = cardList(spaces, new Map([["shop/A-6", { act: "start", state: "running" }]]));
    console.log(acts(busy, "A-6"));
    console.log(acts(busy, "A-9"), acts(busy, "A-1"));
    const under = cardsBySpace({ spaces: [{ space: "b", cards: [
      { card: "B-1", stand: "pr", running: true, word: "Merge?", mark: "ready", need: 2, for: "1m", close: true },
      { card: "B-2", stand: "build", running: true, word: "Working", mark: "working", need: 3, for: "1m", close: true, below: "B-1" }] }] }, null, order);
    console.log(acts(cardList(under), "B-2"));') ||
    { fail "$out"; return; }
  [ "$(sed -n 1p <<< "$out")" = 'A-3:close A-2:resume A-1:close A-4:- A-10:- A-9:start A-8:- A-7:- A-6:start A-5:-' ] ||
    fail "the rows do not offer what the card list offers: $(sed -n 1p <<< "$out")"
  [ "$(sed -n 2p <<< "$out")" = '<div class="acts"><div class="buttons"><button type="button" class="answer" data-act="start" data-space="shop" data-card="A-6">Start</button></div></div>' ] ||
    fail "a card not started does not have Start beside its row: $(sed -n 2p <<< "$out")"
  [ "$(sed -n 3p <<< "$out")" = '<div class="acts"><div class="buttons"><button type="button" class="answer" data-act="resume" data-space="shop" data-card="A-2">Resume</button></div></div>' ] ||
    fail "a parked card does not have Resume beside its row: $(sed -n 3p <<< "$out")"
  [ "$(sed -n 4p <<< "$out")" = '<div class="acts"><div class="buttons"><button type="button" class="answer going" data-act="close" data-space="shop" data-card="A-3" disabled>Closing…</button></div></div>' ] ||
    fail "a card whose close waits does not read Closing…, with no tap: $(sed -n 4p <<< "$out")"
  [ "$(sed -n 5p <<< "$out")" = 'true true true true true' ] || fail "a card the card list offers nothing has something beside its row: $out"
  [ "$(sed -n 6p <<< "$out")" = '<div class="acts"><div class="buttons"><button type="button" class="answer going" data-act="start" data-space="shop" data-card="A-6" disabled>Starting…</button></div></div>' ] ||
    fail "a start under way does not say so, with no tap: $(sed -n 6p <<< "$out")"
  [ "$(sed -n 7p <<< "$out")" = '<div class="acts"><div class="buttons"><button type="button" class="answer" data-act="start" data-space="shop" data-card="A-9" disabled>Start</button></div></div> <div class="acts"><div class="buttons"><button type="button" class="answer" data-act="close" data-space="shop" data-card="A-1" disabled>Close</button></div></div>' ] ||
    fail "another button takes a tap while one is under way: $(sed -n 7p <<< "$out")"
  [ "$(sed -n 8p <<< "$out")" = '<div class="acts under"><div class="buttons"><button type="button" class="answer" data-act="close" data-space="b" data-card="B-2">Close</button></div></div>' ] ||
    fail "the buttons of a card built on another's row are not as far in as it: $(sed -n 8p <<< "$out")"
}

# When ocnus refused a start, a resume or a close, or it could not be done,
# the card's row shows what was said, as text, above its button, back so it
# can be tapped again. What was said of one the row no longer offers is not
# shown, and is let go (goneActs), and so is nothing under way.
case_web_page_shows_what_ocnus_said_of_a_start_resume_or_close() {
  local out
  out=$(view_order_js "$ACTS_SAMPLE"'
    const spaces = cardsBySpace(log, cards, order);
    const acting = new Map([["shop/A-2", { act: "resume", state: "failed", said: "herdr-core is not <running>" }],
      ["shop/A-1", { act: "start", state: "failed", said: "old" }], ["shop/A-6", { act: "start", state: "failed", said: "Linear <b>" }],
      ["shop/A-9", { act: "start", state: "running", after: 3 }]]);
    const html = cardList(spaces, acting);
    const li = (h, id) => (h.split("<li>").find((p) => p.includes(`data-card="${id}">`)) ?? "").replace(/<\/li>.*$/s, "");
    const acts = (h, id) => li(h, id).slice(li(h, id).indexOf("</button>") + 9);
    console.log(acts(cardList(spaces, new Map([...acting].filter(([k]) => k !== "shop/A-9"))), "A-2"));
    console.log(acts(html, "A-1").includes("said"), acts(html, "A-6").includes("<p class=\"said\">Linear &#60;b&#62;</p>"));
    console.log(`${goneActs(spaces, acting).join(" ")} | ${actKey("shop", "a-2")}`);') ||
    { fail "$out"; return; }
  [ "$(sed -n 1p <<< "$out")" = '<div class="acts"><p class="said">herdr-core is not &#60;running&#62;</p><div class="buttons"><button type="button" class="answer" data-act="resume" data-space="shop" data-card="A-2">Resume</button></div></div>' ] ||
    fail "a resume that failed does not show what ocnus said, with Resume back: $(sed -n 1p <<< "$out")"
  [ "$(sed -n 2p <<< "$out")" = 'false true' ] || fail "what was said shows on a row that no longer offers it, or not on one that does: $out"
  [ "$(sed -n 3p <<< "$out")" = 'shop/A-1 | shop/A-2' ] ||
    fail "what was said of a start, resume or close the row no longer offers is not let go alone, or a card's key is not its space and ID: $(sed -n 3p <<< "$out")"
}

# --- another machine's cards ---------------------------------------------------

# What `task asks --all --json`, `task log --all --json` and `task ls --all
# --json` give on mac-a for shop, whose cards say which machine holds each
# in Linear, as task ls gives their holder: H-1, held by mac-b, running and
# asking here, as before mac-b took it; H-2, released by mac-b, parked and
# asking here; H-3, held by mac-a, this machine, running and asking; H-4 in
# Backlog and H-5 in Todo, with no holder; and H-6 in Backlog, held by
# mac-b, never run here.
HOLDER_SAMPLE='
const asks = { spaces: [{ space: "shop", questions: [
  { id: "1", space: "shop", card: "H-1", kind: "choice", step: "build", seconds: 50, text: "Which one?", options: ["a", "b"] },
  { id: "2", space: "shop", card: "h-2", kind: "approval", step: "breakdown", seconds: 40, text: "Approve H-2?", options: ["approve"] },
  { id: "3", space: "shop", card: "H-3", kind: "approval", step: "breakdown", seconds: 30, text: "Approve H-3?", options: ["approve"] } ] }] };
const log = { spaces: [{ space: "shop", cards: [
  { card: "H-1", stand: "build", running: true, parked: false, word: "Asking", mark: "needs-human", need: 1, for: "1m", close: true, closing: false },
  { card: "H-2", stand: "breakdown", running: false, parked: true, word: "Approve?", mark: "needs-human", need: 1, for: "2m", close: false, closing: false },
  { card: "H-3", stand: "breakdown", running: true, parked: false, word: "Approve?", mark: "needs-human", need: 1, for: "3m", close: true, closing: false } ] }] };
const holder = (machine, released) => ({ machine, released, at: "2026-12-08T10:00:00.000Z", step: "build" });
const cards = { spaces: [{ space: "shop", teams: ["H"], machine: "mac-a", statuses: [
  { name: "Backlog", type: "backlog", cards: [
    { space: "shop", id: "H-4", title: "Four", holder: null }, { space: "shop", id: "H-6", title: "Six", holder: holder("mac-b", false) }] },
  { name: "Todo", type: "unstarted", cards: [{ space: "shop", id: "H-5", title: "Five", holder: null }] },
  { name: "In Progress", type: "started", cards: [
    { space: "shop", id: "H-1", title: "One", holder: holder("mac-b", false) }, { space: "shop", id: "H-2", title: "Two", holder: holder("mac-b", true) },
    { space: "shop", id: "H-3", title: "Three", holder: holder("mac-a", false) }] }] }] };
'

# The page shows this machine's work alone. A card another machine holds in
# Linear, or has released there, as task ls gives its holder, is away
# (awayOf): its questions are not in the list, nor counted in the heading,
# and it has no row, whether this machine's log has it running or parked or
# not, so nothing offers to start, resume or close it. A card this machine
# holds, and an open card no machine holds, as one in Backlog, show, and
# the one in Backlog keeps Start. The page's machine is the one /api/machine
# gives, or until it is read, the one task ls names for the space; on a
# machine with no name, no card is away. A card's view of an away card says
# which machine holds it, or released it, and nothing more.
case_web_page_leaves_out_the_cards_another_machine_holds() {
  local out
  out=$(view_order_js "$HOLDER_SAMPLE"'
    const away = awayOf(cards, "mac-a");
    console.log(JSON.stringify([...away]));
    console.log([...awayOf(cards, null).keys()].join(" "), "|", [...awayOf(cards, "mac-b").keys()].join(" "), "|",
      awayOf({ spaces: [{ ...cards.spaces[0], machine: null }] }, null).size, awayOf(null, "mac-a").size);
    console.log(heading(asks, away), "|", heading(asks));
    const html = list(asks, titlesOf(cards), new Map(), new Map(), away);
    console.log(["H-1", "h-2", "H-3"].map((c) => html.includes(`data-card="${c}"`)).join(" "));
    const spaces = cardsBySpace(log, cards, order, away);
    console.log(spaces[0].rows.map((r) => `${r.id}:${actsOf(r).join("+") || "-"}`).join(" "));
    const rows = cardList(spaces, new Map(), away);
    console.log(["H-1", "H-2", "H-6"].some((c) => rows.includes(`data-card="${c}"`)));
    console.log(cardsBySpace(log, cards, order).map((s) => s.rows.map((r) => r.id).join(" ")).join(""));
    const view = (card) => cardView({ space: "shop", card }, null, { state: "read", data: { linear: { title: "Secret" } } },
      { state: "read", data: { task: "Secret brief" } }, Date.now(), away);
    console.log(view("H-1"));
    console.log(view("h-2"));
    console.log(view("H-3").includes("Secret"), view("H-6").includes("Secret"));') ||
    { fail "$out"; return; }
  [ "$(sed -n 1p <<< "$out")" = '[["shop/H-6",{"machine":"mac-b","released":false}],["shop/H-1",{"machine":"mac-b","released":false}],["shop/H-2",{"machine":"mac-b","released":true}]]' ] ||
    fail "the cards away are not those another machine holds or released: $(sed -n 1p <<< "$out")"
  [ "$(sed -n 2p <<< "$out")" = 'shop/H-6 shop/H-1 shop/H-2 | shop/H-3 | 0 0' ] ||
    fail "the page's machine is not /api/machine's, or task ls's until it is read, or a machine with no name leaves a card out: $(sed -n 2p <<< "$out")"
  [ "$(sed -n 3p <<< "$out")" = '1 question waits on you | 3 questions wait on you' ] ||
    fail "the heading counts the questions of a card another machine holds: $(sed -n 3p <<< "$out")"
  [ "$(sed -n 4p <<< "$out")" = 'false false true' ] || fail "the list has a question of a card another machine holds, or not this machine's: $(sed -n 4p <<< "$out")"
  [ "$(sed -n 5p <<< "$out")" = 'H-3:close H-5:- H-4:start' ] ||
    fail "the rows are not this machine's cards and those no machine holds, with Start for the one in Backlog: $(sed -n 5p <<< "$out")"
  [ "$(sed -n 6p <<< "$out")" = false ] || fail "the card list has a row of a card another machine holds: $out"
  [ "$(sed -n 7p <<< "$out")" = 'H-1 H-2 H-3 H-6 H-5 H-4' ] || fail "with no card away, a card is left out: $(sed -n 7p <<< "$out")"
  [ "$(sed -n 8p <<< "$out")" = '<div class="opened"><div class="view-part" id="view-back"><button type="button" class="answer back" data-back="">← Needs you</button></div><div class="view-part" id="view-head"><header class="card-head"><p class="where"><span class="space">shop</span> <span class="id">H-1</span></p></header></div><div class="view-part" id="view-away"><p class="note away">mac-b holds H-1 in Linear, so this machine leaves it alone.</p></div></div>' ] ||
    fail "the view of a card mac-b holds does not say so alone: $(sed -n 8p <<< "$out")"
  [ "$(sed -n 9p <<< "$out")" = '<div class="opened"><div class="view-part" id="view-back"><button type="button" class="answer back" data-back="">← Needs you</button></div><div class="view-part" id="view-head"><header class="card-head"><p class="where"><span class="space">shop</span> <span class="id">h-2</span></p></header></div><div class="view-part" id="view-away"><p class="note away">mac-b has released H-2 in Linear, and it has not been picked up here, so this machine leaves it alone.</p></div></div>' ] ||
    fail "the view of a card mac-b released does not say so alone: $(sed -n 9p <<< "$out")"
  [ "$(sed -n 10p <<< "$out")" = 'true false' ] || fail "the view of this machine's card does not show it, or one held elsewhere does: $(sed -n 10p <<< "$out")"
}

# When ocnus refused an answer, a start, a resume or a close because another
# machine took the card after the page last read it, the card is away once
# the cards are read again, and has no question or row; but what ocnus said,
# which names that machine, shows in the card's place, as text: with the
# space and the card above the questions, and with the card under its
# space's name above the cards. It is not let go while the card is away
# (goneActs), and what was said of a card that is not away shows only beside
# its own row or question, as before.
case_web_page_says_which_machine_holds_a_card_it_was_refused() {
  local out
  out=$(view_order_js "$HOLDER_SAMPLE"'
    const away = awayOf(cards, "mac-a");
    const told = "H-1 is held by mac-b in Linear <b>. Nothing was resumed.";
    const given = new Map([["shop/H-1/1", { state: "failed", label: "a", said: told }], ["shop/H-3/3", { state: "failed", label: "Approve", said: "busy" }]]);
    const html = list(asks, titlesOf(cards), given, new Map(), away);
    console.log(html.split("\n")[0]);
    console.log(html.includes("<p class=\"said\">busy</p>"), html.split("\n").length);
    console.log(list({ spaces: [{ space: "shop", questions: [] }] }, new Map(), given, new Map(), away));
    const acting = new Map([["shop/H-2", { act: "resume", state: "failed", said: told }], ["shop/H-4", { act: "close", state: "failed", said: "old" }]]);
    const spaces = cardsBySpace(log, cards, order, away);
    console.log(cardList(spaces, acting, away).split("<ul")[0]);
    console.log(goneActs(spaces, acting, away).join(" "), "|", goneActs(spaces, acting).join(" "));') ||
    { fail "$out"; return; }
  [ "$(sed -n 1p <<< "$out")" = '<p class="said away"><span class="space">shop</span> <span class="card">H-1</span> H-1 is held by mac-b in Linear &#60;b&#62;. Nothing was resumed.</p>' ] ||
    fail "what ocnus said of an answer to a card mac-b holds does not show in its place: $(sed -n 1p <<< "$out")"
  [ "$(sed -n 2p <<< "$out")" = 'true 2' ] || fail "what was said of a card not away does not show at its question alone: $out"
  [ "$(sed -n 3p <<< "$out")" = '<p class="said away"><span class="space">shop</span> <span class="card">H-1</span> H-1 is held by mac-b in Linear &#60;b&#62;. Nothing was resumed.</p>' ] ||
    fail "what was said of a card mac-b holds does not show once ocnus no longer lists its question: $(sed -n 3p <<< "$out")"
  [ "$(sed -n 4p <<< "$out")" = '<section class="space-cards"><h3 class="space-name">shop</h3><p class="said away"><span class="id">H-2</span> H-1 is held by mac-b in Linear &#60;b&#62;. Nothing was resumed.</p>' ] ||
    fail "what ocnus said of a resume of a card mac-b holds does not show under the space's name: $(sed -n 4p <<< "$out")"
  [ "$(sed -n 5p <<< "$out")" = 'shop/H-4 | shop/H-2 shop/H-4' ] ||
    fail "what was said of a card mac-b holds is let go, or what the row no longer offers is kept: $(sed -n 5p <<< "$out")"
}

# The page's app.js, run in node on a stand-in page and server: a tap on
# Start posts the card's space and ID to /api/start, as JSON with the page's
# header, and from the tap its button reads Starting… and no button takes a
# tap, so a second tap posts nothing. Once ocnus has started it, the log and
# the cards are read again at once, and the button stays so until that read
# of the log has ended, which shows the card running. A close that ocnus
# refused shows what it said beside the card's row, with Close back.
case_web_page_starts_a_card_one_at_a_time_and_reads_again() {
  local out
  [ -n "$NODE" ] || { fail "there is no node on the PATH the tests started with, and it takes one to run app.js"; return; }
  page_code
  out=$("$NODE" --input-type=module -e "$ACTS_SAMPLE"'
    import { pathToFileURL } from "node:url";
    const reads = [];
    const posts = [];
    const held = new Map();
    let shown = log;
    globalThis.fetch = (path, init = {}) => {
      reads.push(path);
      if (init.method === "POST") posts.push(`${path} ${init.body} ${init.headers["Content-Type"]} ${init.headers["X-Ocnus-Web"]}`);
      const answer = () => {
        if (path === "/api/close") return { ok: false, status: 502, json: async () => ({ error: "herdr-core is not <running>" }) };
        const body = path === "/api/asks" ? { spaces: [] } : path === "/api/cards" ? cards : path === "/api/log" ? shown : { said: "Done." };
        return { ok: true, status: 200, json: async () => body };
      };
      if (held.has(path)) return new Promise((resolve) => held.get(path).push(() => resolve(answer())));
      return Promise.resolve(answer());
    };
    const hold = (path) => held.set(path, []);
    const release = (path) => {
      const waiting = held.get(path) ?? [];
      held.delete(path);
      waiting.forEach((f) => f());
    };
    globalThis.setTimeout = () => 0;
    globalThis.clearTimeout = () => {};
    globalThis.HTMLTextAreaElement = class {};
    const on = {};
    const el = (id) => ({ textContent: "", className: "", innerHTML: "", hidden: false, setAttribute(n, v) { this[n] = String(v); }, contains: () => false, querySelectorAll: () => [],
      addEventListener: (type, f) => { on[`${id} ${type}`] = f; } });
    const els = Object.fromEntries(["machine", "machines", "host", "heading", "status", "list", "cards", "cards-status", "card-list", "card", "side", "menu", "scrim", "pane"].map((id) => [id, el(id)]));
    globalThis.document = { getElementById: (id) => els[id], activeElement: null, visibilityState: "visible", addEventListener: () => {} };
    globalThis.window = { addEventListener: () => {}, scrollTo: () => {} };
    globalThis.location = { hash: "", pathname: "/", search: "" };
    globalThis.history = { state: null, pushState: () => {}, replaceState: () => {}, back: () => {} };
    const settle = async () => { for (let i = 0; i < 20; i++) await new Promise((r) => setImmediate(r)); };
    const tap = async (data) => {
      const b = { dataset: data };
      b.closest = () => b;
      on["card-list click"]({ target: b });
      await settle();
    };
    const li = (id) => (els["card-list"].innerHTML.split("<li>").find((p) => p.includes(`data-card="${id}">`)) ?? "").replace(/<\/li>.*$/s, "");
    const acts = (id) => li(id).slice(li(id).indexOf("</button>") + 9);
    await import(pathToFileURL(process.argv[1]).href);
    await settle();
    console.log(acts("A-6"));
    hold("/api/start");
    await tap({ act: "start", space: "shop", card: "A-6" });
    console.log(acts("A-6"), acts("A-9").includes(" disabled>Start<"));
    await tap({ act: "start", space: "shop", card: "A-9" });
    console.log(posts.join(" | "));
    hold("/api/log");
    reads.length = 0;
    release("/api/start");
    await settle();
    console.log(reads.sort().join(" "), acts("A-6").includes("disabled>Starting…<"));
    shown = { spaces: [{ space: "shop", cards: [...log.spaces[0].cards,
      { card: "A-6", stand: "define", running: true, parked: false, word: "Working", mark: "working", need: 3, for: "1s", close: false, closing: false }] }] };
    release("/api/log");
    await settle();
    console.log(JSON.stringify(acts("A-6")), acts("A-9").includes("disabled"), acts("A-2").includes("disabled"));
    reads.length = 0;
    await tap({ act: "close", space: "shop", card: "A-1" });
    console.log(acts("A-1"));
    console.log(reads.sort().join(" "), posts.length);' "$TMP/page/app.js" 2>&1) || { fail "app.js did not run: $out"; return; }
  [ "$(sed -n 1p <<< "$out")" = '<div class="acts"><div class="buttons"><button type="button" class="answer" data-act="start" data-space="shop" data-card="A-6">Start</button></div></div>' ] ||
    fail "the page does not offer Start beside a card not started: $out"
  [ "$(sed -n 2p <<< "$out")" = '<div class="acts"><div class="buttons"><button type="button" class="answer going" data-act="start" data-space="shop" data-card="A-6" disabled>Starting…</button></div></div> true' ] ||
    fail "a tap on Start does not say it is under way, or leaves another button to tap: $out"
  [ "$(sed -n 3p <<< "$out")" = '/api/start {"space":"shop","card":"A-6"} application/json 1' ] ||
    fail "Start does not post the card as JSON with the page's header, once, while one is under way: $out"
  [ "$(sed -n 4p <<< "$out")" = '/api/cards /api/log true' ] || fail "the log and the cards are not read again once a start has ended, or Start is back before the log shows it: $out"
  [ "$(sed -n 5p <<< "$out")" = '"" false false' ] || fail "the read of the log after a start does not show the card started, with the buttons back: $out"
  [ "$(sed -n 6p <<< "$out")" = '<div class="acts"><p class="said">herdr-core is not &#60;running&#62;</p><div class="buttons"><button type="button" class="answer" data-act="close" data-space="shop" data-card="A-1">Close</button></div></div>' ] ||
    fail "a close ocnus refused does not show what it said, with Close back: $out"
  [ "$(sed -n 7p <<< "$out")" = '/api/cards /api/close /api/log 2' ] || fail "a close that failed did not post once and read the log and the cards again: $out"
}

# The page's app.js, run in node on a stand-in page and server, on mac-a: a
# close and an answer of H-1, which the page last read as this machine's,
# that ocnus refuses since mac-b has taken it: what ocnus said, which names
# mac-b, is kept while the log and the questions, read again first, no
# longer have H-1, and once the cards, read again at once, say mac-b holds
# it, it shows in H-1's place, with no row or question of H-1's left.
case_web_page_keeps_what_ocnus_said_of_a_card_another_machine_took() {
  local out
  [ -n "$NODE" ] || { fail "there is no node on the PATH the tests started with, and it takes one to run app.js"; return; }
  page_code
  out=$("$NODE" --input-type=module -e "$HOLDER_SAMPLE"'
    import { pathToFileURL } from "node:url";
    const took = "H-1 was taken by mac-b at 2026-12-08T10:00:00Z, and Linear has it held by mac-b now.";
    const before = { spaces: [{ ...cards.spaces[0], statuses: cards.spaces[0].statuses.map((st) => ({ ...st,
      cards: st.cards.map((c) => (c.id === "H-1" ? { ...c, holder: null } : c)) })) }] };
    let shownCards = before;
    let shownLog = log;
    let shownAsks = asks;
    const held = new Map();
    globalThis.fetch = (path, init = {}) => {
      const answer = () => {
        if (path === "/api/close" || path === "/api/answer") return { ok: false, status: 502, json: async () => ({ error: took }) };
        const body = path === "/api/machine" ? { machine: "mac-a" } : path === "/api/asks" ? shownAsks : path === "/api/cards" ? shownCards
          : path === "/api/log" ? shownLog : {};
        return { ok: true, status: 200, json: async () => body };
      };
      if (held.has(path)) return new Promise((resolve) => held.get(path).push(() => resolve(answer())));
      return Promise.resolve(answer());
    };
    const hold = (path) => held.set(path, []);
    const release = (path) => {
      const waiting = held.get(path) ?? [];
      held.delete(path);
      waiting.forEach((f) => f());
    };
    globalThis.setTimeout = () => 0;
    globalThis.clearTimeout = () => {};
    globalThis.HTMLTextAreaElement = class {};
    const on = {};
    const el = (id) => ({ textContent: "", className: "", innerHTML: "", hidden: false, setAttribute(n, v) { this[n] = String(v); }, contains: () => false, querySelectorAll: () => [],
      addEventListener: (type, f) => { on[`${id} ${type}`] = f; } });
    const els = Object.fromEntries(["machine", "machines", "host", "heading", "status", "list", "cards", "cards-status", "card-list", "card", "side", "menu", "scrim", "pane"].map((id) => [id, el(id)]));
    globalThis.document = { getElementById: (id) => els[id], activeElement: null, visibilityState: "visible", addEventListener: () => {} };
    globalThis.window = { addEventListener: () => {}, scrollTo: () => {} };
    globalThis.location = { hash: "", pathname: "/", search: "" };
    globalThis.history = { state: null, pushState: () => {}, replaceState: () => {}, back: () => {} };
    const settle = async () => { for (let i = 0; i < 20; i++) await new Promise((r) => setImmediate(r)); };
    const said = (id) => els[id].innerHTML.includes("mac-b at 2026-12-08T10:00:00Z");
    await import(pathToFileURL(process.argv[1]).href);
    await settle();
    console.log(els["card-list"].innerHTML.includes("data-card=\"H-1\""), els.list.innerHTML.includes("data-card=\"H-1\""), els.heading.textContent);
    hold("/api/cards");
    shownLog = { spaces: [{ space: "shop", cards: log.spaces[0].cards.filter((c) => c.card !== "H-1") }] };
    shownAsks = { spaces: [{ space: "shop", questions: asks.spaces[0].questions.filter((q) => q.card !== "H-1") }] };
    const b = { dataset: { act: "close", space: "shop", card: "H-1" } };
    b.closest = () => b;
    on["card-list click"]({ target: b });
    await settle();
    const article = { dataset: { space: "shop", card: "H-1", question: "1" } };
    const a = { dataset: { answer: "a", label: "A" }, closest: (sel) => (sel === "article" ? article : a) };
    on["list click"]({ target: a });
    await settle();
    console.log(said("card-list"), said("list"));
    shownCards = cards;
    release("/api/cards");
    await settle();
    console.log(said("card-list"), said("list"), els["card-list"].innerHTML.includes("data-card=\"H-1\""), els.list.innerHTML.includes("data-question=\"1\""));
    console.log(els["card-list"].innerHTML.split("<ul")[0].split("\n").at(-1));
    console.log(els.list.innerHTML.split("\n")[0]);' "$TMP/page/app.js" 2>&1) || { fail "app.js did not run: $out"; return; }
  [ "$(sed -n 1p <<< "$out")" = 'true true 2 questions wait on you' ] ||
    fail "the page does not show a card no machine holds, with its question: $out"
  [ "$(sed -n 2p <<< "$out")" = 'false false' ] &&
    [ "$(sed -n 3p <<< "$out")" = 'true true false false' ] ||
    fail "what ocnus said of a card mac-b took does not show in its place once the cards say mac-b holds it: $out"
  [ "$(sed -n 4p <<< "$out")" = '<section class="space-cards"><h3 class="space-name">shop</h3><p class="said away"><span class="id">H-1</span> H-1 was taken by mac-b at 2026-12-08T10:00:00Z, and Linear has it held by mac-b now.</p>' ] ||
    fail "what ocnus said of a close of a card mac-b took does not show under its space: $(sed -n 4p <<< "$out")"
  [ "$(sed -n 5p <<< "$out")" = '<p class="said away"><span class="space">shop</span> <span class="card">H-1</span> H-1 was taken by mac-b at 2026-12-08T10:00:00Z, and Linear has it held by mac-b now.</p>' ] ||
    fail "what ocnus said of an answer to a card mac-b took does not show above the questions: $(sed -n 5p <<< "$out")"
}

# --- this machine's test runs ---------------------------------------------------

# What /api/host gives on mac-a: queue set, LAB-248's run with its turn, and
# two runs that wait for theirs, one in a folder with HTML in its name, as
# `tests ls --json` gives them, in the order they started.
HOST_SAMPLE='
const host = { machine: "mac-a", tests: { file: "/u/settings.json", tests: "queue", cpus: 10, note: null, runs: [
  { number: 1, pid: 101, name: "LAB-248", card: "LAB-248", folder: "/t/lab-248", state: "turn", doing: "its turn", mark: null, tip: null,
    age: "4m 10s", slots: 10, holds: "10/10" },
  { number: 2, pid: 102, name: "<b>ocnus", card: null, folder: "/c/<b>ocnus", state: "wait", doing: "waiting", mark: null, tip: null,
    age: "1m 05s", slots: 0, holds: "0/10" },
  { number: 3, pid: 103, name: "LAB-12", card: "LAB-12", folder: "/t/lab-12", state: "wait", doing: "waiting", mark: null, tip: null,
    age: "12s", slots: 0, holds: "0/10" }] } };
'

# Under the machine's name, the strip gives one line of this machine's test
# runs: how many are going, how many wait for a turn, and how `ocnus tests`
# is set, or tests ls's note when none is going, which takes no tap. Only a
# run whose state is wait is waiting: share, jobs, turn and fast are going.
# The line is a button, which shows no row while folded; opened, it shows a
# row for each run in tests ls's order, with its name, what it is doing and
# its mark, how long ago it started and the processors it holds, and what
# the mark means as the row's title, each as text. The strip names a
# reading's machine only when it is not the page's, which the top of the
# page names already. When the test runs could not be read, the line says
# so and why, in place of the button. It is read every 5 seconds, and is a
# view of the main pane in index.html, hidden until it is opened.
case_web_page_shows_the_test_runs() {
  local out html
  out=$(view_js "$HOST_SAMPLE"'
    console.log(HOST_MS);
    console.log(hostStrip(host, "mac-a", false));
    const open = hostStrip(host, "mac-a", true);
    console.log(open.slice(open.indexOf("<ol")));
    const each = (state) => ({ name: state, state, doing: state, age: "1s", holds: "1/10" });
    console.log(hostStrip({ machine: "mac-a", tests: { tests: "share", runs: ["share", "jobs", "turn", "fast", "away", "wait"].map(each) } }, "mac-a"));
    const old = { number: 4, pid: 104, name: "LAB-7", state: "share", doing: "sharing", mark: "old mode",
      tip: "Started before the switch to queue, so it still shares the processors", age: "3m 02s", holds: "2/10" };
    const marked = hostStrip({ machine: "mac-a", tests: { tests: "queue", note: null, runs: [old] } }, "mac-a", true);
    console.log(marked.slice(marked.indexOf("<ol")));
    console.log(hostStrip({ machine: "mac-a", tests: { tests: "share", cpus: 8, note: "No test runs going", runs: [] } }, "mac-a", true));
    console.log(hostStrip({ ...host, machine: "mac-b" }, "mac-a").split("<button")[0]);
    console.log(hostStrip(host, null).includes("host-name"), hostStrip(host, "mac-a").includes("host-name"));
    console.log(hostStrip({ machine: "mac-a", tests: { error: "cannot read the test runs going in <x>." } }, "mac-a", true));
    console.log(hostStrip({ machine: "mac-a", said: "Sent." }, "mac-a"));') || { fail "$out"; return; }
  [ "$(sed -n 1p <<< "$out")" = 5000 ] || fail "the strip is not read every 5 seconds: $out"
  [ "$(sed -n 2p <<< "$out")" = '<button type="button" class="tests-line" data-tests="" aria-expanded="false">Tests: 1 going, 2 waiting · queue</button>' ] ||
    fail "the folded strip is not one line of the test runs going and waiting, and the setting: $(sed -n 2p <<< "$out")"
  [ "$(sed -n 3p <<< "$out")" = '<ol class="test-runs"><li class="test-run"><span class="name">LAB-248</span> <span class="doing">its turn</span> <span class="age">4m 10s ago</span> <span class="holds">10/10 processors</span></li><li class="test-run"><span class="name">&#60;b&#62;ocnus</span> <span class="doing">waiting</span> <span class="age">1m 05s ago</span> <span class="holds">0/10 processors</span></li><li class="test-run"><span class="name">LAB-12</span> <span class="doing">waiting</span> <span class="age">12s ago</span> <span class="holds">0/10 processors</span></li></ol>' ] ||
    fail "the opened strip does not give a row for each run, in tests ls's order: $(sed -n 3p <<< "$out")"
  [ "$(sed -n 4p <<< "$out")" = '<button type="button" class="tests-line" data-tests="" aria-expanded="false">Tests: 5 going, 1 waiting · share</button>' ] ||
    fail "a run sharing, on OCNUS_TEST_JOBS, with its turn, on the fast track or on another machine is not counted as going: $(sed -n 4p <<< "$out")"
  [ "$(sed -n 5p <<< "$out")" = '<ol class="test-runs"><li class="test-run" title="Started before the switch to queue, so it still shares the processors"><span class="name">LAB-7</span> <span class="doing">sharing</span> <span class="mark">old mode</span> <span class="age">3m 02s ago</span> <span class="holds">2/10 processors</span></li></ol>' ] ||
    fail "a run's row does not give its mark, with what it means as its title: $(sed -n 5p <<< "$out")"
  [ "$(sed -n 6p <<< "$out")" = '<button type="button" class="tests-line" data-tests="" aria-expanded="false" disabled>No test runs going · share</button>' ] ||
    fail "with no run going, the line does not give tests ls's note and the setting, with nothing to open: $(sed -n 6p <<< "$out")"
  [ "$(sed -n 7p <<< "$out")" = '<p class="host-name">mac-b</p>' ] || fail "the strip of another machine does not name it: $(sed -n 7p <<< "$out")"
  [ "$(sed -n 8p <<< "$out")" = 'false false' ] || fail "the strip names the page's own machine, or one before the page's is known: $out"
  [ "$(sed -n 9p <<< "$out")" = '<p class="tests-problem">Could not read the test runs: cannot read the test runs going in &#60;x&#62;.</p>' ] ||
    fail "test runs that could not be read do not say so, and why: $(sed -n 9p <<< "$out")"
  [ "$(sed -n 10p <<< "$out")" = '<p class="tests-problem">Could not read the test runs: ocnus did not give them.</p>' ] ||
    fail "a reading with no test runs in it does not say they could not be read: $(sed -n 10p <<< "$out")"
  html=$(cat "$WEB/page/index.html")
  case $html in
    *'<main id="pane">'*'<section id="host" class="column" aria-label="This machine" hidden></section>'*'</main>'*) ;;
    *) fail "index.html has no #host, hidden, among the main pane's views: $html" ;;
  esac
}

# Above the tests line, the strip gives this machine's CPU in use and its
# memory, as figures, with no history, in the words Herdr's CPU and Memory
# sections say them in, from their own reading.js, which app.js gives
# view.js: CPU and the share in use, MEM and memory used out of the Mac's
# total, claude and what the claude processes hold, and swap and the swap in
# use, each in GB to one decimal. MEM is coloured by macOS's memory
# pressure, as Herdr colours it: green, yellow and red for normal, warning
# and critical, and muted for a pressure it cannot name. A part that could
# not be read says so, and why, in its place, once for both when the two
# could not be read for the same reason, and the other part and the tests
# line still show. A reading with neither part, as slice 1's server gave,
# shows no figures.
case_web_page_shows_the_hosts_cpu_and_memory() {
  local out pressure rule
  out=$(view_host_js "$HOST_SAMPLE"'
    const GB = 1024 ** 3;
    const read = { cpu: { user: 15.2, sys: 7.6 },
      memory: { total: 16 * GB, used: 9.4 * GB, pressure: "normal", swap: 0, claude: 3.3 * GB } };
    const strip = (more, machine = "mac-a") => hostStrip({ ...host, ...read, ...more }, machine, false, cpu, memory);
    const figures = (html) => { const at = html.indexOf("<p class=\"host-figures\">"); return at < 0 ? "-" : html.slice(at, html.indexOf("</p>", at) + 4); };
    console.log(strip({}));
    for (const [pressure, swap, claude] of [["warning", 1.5 * GB, 4.2 * GB], ["critical", 6 * GB, null], [null, null, 0], ["high", 0, 0]])
      console.log(figures(strip({ memory: { ...read.memory, pressure, swap, claude } })));
    console.log(strip({ machine: "mac-b" }).split("<button")[0]);
    console.log(figures(strip({ cpu: { error: "no CPU reading from top" } })));
    console.log(figures(strip({ memory: { error: "no reading from <vm_stat>" } })));
    console.log(figures(strip({ cpu: { error: "could not reach it." }, memory: { error: "could not reach it." } })));
    console.log(figures(strip({ cpu: null })));
    console.log(figures(strip({ memory: { pressure: "normal" } })));
    console.log(strip({ cpu: { error: "x" }, memory: { error: "y" } }).includes("Tests: 1 going, 2 waiting · queue</button>"));
    console.log(figures(hostStrip(host, "mac-a", false, cpu, memory)));') || { fail "$out"; return; }
  local cpu='<span class="figure"><span class="what">CPU</span> 23%</span>'
  local mem='<span class="figure pressure-normal"><span class="what">MEM</span> 9.4 / 16 GB</span>'
  local rest='<span class="figure"><span class="what">claude</span> 3.3</span> <span class="figure"><span class="what">swap</span> 0</span>'
  [ "$(sed -n 1p <<< "$out")" = "<p class=\"host-figures\">$cpu $mem $rest</p><button type=\"button\" class=\"tests-line\" data-tests=\"\" aria-expanded=\"false\">Tests: 1 going, 2 waiting · queue</button>" ] ||
    fail "the strip does not give the CPU in use, memory used out of the total, claude and swap, above the tests line: $(sed -n 1p <<< "$out")"
  [ "$(sed -n 2p <<< "$out")" = "<p class=\"host-figures\">$cpu <span class=\"figure pressure-warning\"><span class=\"what\">MEM</span> 9.4 / 16 GB</span> <span class=\"figure\"><span class=\"what\">claude</span> 4.2</span> <span class=\"figure\"><span class=\"what\">swap</span> 1.5</span></p>" ] ||
    fail "memory at warning pressure, with swap in use, does not read so: $(sed -n 2p <<< "$out")"
  [ "$(sed -n 3p <<< "$out")" = "<p class=\"host-figures\">$cpu <span class=\"figure pressure-critical\"><span class=\"what\">MEM</span> 9.4 / 16 GB</span> <span class=\"figure\"><span class=\"what\">claude</span> –</span> <span class=\"figure\"><span class=\"what\">swap</span> 6.0</span></p>" ] ||
    fail "memory at critical pressure, with what claude holds not known, does not read so: $(sed -n 3p <<< "$out")"
  for pressure in 4 5; do
    case $(sed -n "${pressure}p" <<< "$out") in
      *'<span class="figure pressure-unknown"><span class="what">MEM</span> 9.4 / 16 GB</span>'*) ;;
      *) fail "a pressure Herdr cannot name is not muted: $(sed -n "${pressure}p" <<< "$out")" ;;
    esac
  done
  [ "$(sed -n 6p <<< "$out")" = "<p class=\"host-name\">mac-b</p><p class=\"host-figures\">$cpu $mem $rest</p>" ] ||
    fail "the strip of another machine does not name it above its figures: $(sed -n 6p <<< "$out")"
  [ "$(sed -n 7p <<< "$out")" = "<p class=\"host-figures\"><span class=\"figure-problem\">Could not read the CPU: no CPU reading from top</span> $mem $rest</p>" ] ||
    fail "a CPU that could not be read does not say so, and why, with the memory still shown: $(sed -n 7p <<< "$out")"
  [ "$(sed -n 8p <<< "$out")" = "<p class=\"host-figures\">$cpu <span class=\"figure-problem\">Could not read the memory: no reading from &#60;vm_stat&#62;</span></p>" ] ||
    fail "memory that could not be read does not say so, and why, with the CPU still shown: $(sed -n 8p <<< "$out")"
  [ "$(sed -n 9p <<< "$out")" = '<p class="host-figures"><span class="figure-problem">Could not read the CPU or the memory: could not reach it.</span></p>' ] ||
    fail "a CPU and memory that could not be read for one reason do not say so once: $(sed -n 9p <<< "$out")"
  [ "$(sed -n 10p <<< "$out")" = "<p class=\"host-figures\"><span class=\"figure-problem\">Could not read the CPU: the page&#39;s server did not give it.</span> $mem $rest</p>" ] ||
    fail "a CPU part that is no reading does not say it could not be read: $(sed -n 10p <<< "$out")"
  [ "$(sed -n 11p <<< "$out")" = "<p class=\"host-figures\">$cpu <span class=\"figure-problem\">Could not read the memory: the page&#39;s server did not give it.</span></p>" ] ||
    fail "a memory part that is no reading does not say it could not be read: $(sed -n 11p <<< "$out")"
  [ "$(sed -n 12p <<< "$out")" = true ] || fail "the tests line does not show while the CPU and memory cannot be read: $out"
  [ "$(sed -n 13p <<< "$out")" = - ] || fail "a reading with no CPU or memory part shows figures: $(sed -n 13p <<< "$out")"
  for pressure in normal:done warning:blocked critical:problem unknown:muted; do
    rule=$(awk "/^\\.pressure-${pressure%%:*} \\{/,/^\\}/" "$WEB/page/style.css")
    case $rule in
      *"color: var(--${pressure#*:});"*) ;;
      *) fail "memory at ${pressure%%:*} pressure is not coloured --${pressure#*:}: $rule" ;;
    esac
  done
}

# The page's app.js, run in node on a stand-in page and server, opened at
# #machine, the machine's view: it reads /api/host with the page, and shows
# the strip once it has, the CPU and memory figures with it. A tap on the tests line opens a row for each run,
# and a second tap folds them. It reads /api/host again within 5 seconds of
# the last read's start, and at once when the page shows again: the figures
# it gives then show, a run that starts or ends shows or goes at that read,
# and rows that were opened stay open. A read that fails shows that the CPU,
# the memory and the test runs could not be read, and why, which for a read
# that could not reach the server is that the machine is out of reach, by
# its name, and the questions still show. Once no read reaches the server,
# as with the Mac out of reach, the questions' line and the cards' line say
# so too (LAB-685).
case_web_page_opens_and_folds_the_test_runs() {
  local out
  [ -n "$NODE" ] || { fail "there is no node on the PATH the tests started with, and it takes one to run app.js"; return; }
  page_code
  out=$("$NODE" --input-type=module -e "$HOST_SAMPLE"'
    import { pathToFileURL } from "node:url";
    const reads = [];
    const GB = 1024 ** 3;
    let shown = { ...host, cpu: { user: 15.2, sys: 7.6 },
      memory: { total: 16 * GB, used: 9.4 * GB, pressure: "normal", swap: 0, claude: 3.3 * GB } };
    let down = false;
    let away = false;
    const asks = { spaces: [{ space: "shop", questions: [{ id: "1", card: "ABC-1", kind: "choice", seconds: 5, text: "Which?", options: ["a"] }] }] };
    globalThis.fetch = async (path) => {
      reads.push(path);
      if ((path === "/api/host" && down) || away) throw new TypeError("Load failed");
      const body = path === "/api/machine" ? { machine: "mac-a" } : path === "/api/host" ? shown : path === "/api/asks" ? asks : { spaces: [] };
      return { ok: true, status: 200, json: async () => body };
    };
    const timers = [];
    globalThis.setTimeout = (f, ms) => { timers.push([f, ms]); return timers.length; };
    globalThis.clearTimeout = () => {};
    globalThis.HTMLTextAreaElement = class {};
    const on = {};
    const docOn = {};
    const el = (id) => ({ textContent: "", className: "", innerHTML: "", hidden: false, setAttribute(n, v) { this[n] = String(v); }, contains: () => false, querySelectorAll: () => [],
      addEventListener: (type, f) => { on[`${id} ${type}`] = f; } });
    const els = Object.fromEntries(["machine", "machines", "host", "heading", "status", "list", "cards", "cards-status", "card-list", "card", "side", "menu", "scrim", "pane"].map((id) => [id, el(id)]));
    els.host.hidden = true;
    globalThis.document = { title: "ocnus: Needs you", getElementById: (id) => els[id], activeElement: null, visibilityState: "visible",
      addEventListener: (type, f) => { docOn[type] = f; } };
    globalThis.window = { addEventListener: () => {}, scrollTo: () => {} };
    globalThis.location = { hash: "#machine", pathname: "/", search: "" };
    globalThis.history = { state: null, pushState: () => {}, replaceState: () => {}, back: () => {} };
    const settle = async () => { for (let i = 0; i < 20; i++) await new Promise((r) => setImmediate(r)); };
    const tap = async () => {
      const b = { dataset: { tests: "" } };
      b.closest = (s) => (s.includes("data-tests") ? b : null);
      on["host click"]({ target: b });
      await settle();
    };
    const strip = () => els.host.innerHTML;
    const names = () => [...strip().matchAll(/<span class="name">([^<]*)<\/span>/g)].map((m) => m[1]).join(",") || "-";
    const figures = () => [...strip().matchAll(/<span class="figure[^"]*"><span class="what">([^<]*)<\/span> ([^<]*)<\/span>/g)]
      .map((m) => `${m[1]} ${m[2]}`).join(",") || "-";
    const line = () => (strip().match(/data-tests="" aria-expanded="(true|false)"[^>]*>([^<]*)</) ?? []).slice(1).join(" ");
    await import(pathToFileURL(process.argv[1]).href);
    await settle();
    // The code that writes the figures is imported apart from app.js, so it
    // may load after the first read of the strip has ended.
    for (let i = 0; i < 1000 && figures() === "-"; i++) await new Promise((r) => setImmediate(r));
    console.log(reads.includes("/api/host"), els.host.hidden, line(), names());
    const shownFirst = figures();
    await tap();
    console.log(line(), names());
    const again = timers.filter(([f]) => f.name === "readHost");
    console.log(again.length, again.every(([, ms]) => ms <= 5000));
    const [first, , last] = host.tests.runs;
    shown = { ...shown, cpu: { user: 40, sys: 10.4 }, memory: { ...shown.memory, used: 12.4 * GB, pressure: "warning" },
      tests: { ...host.tests, runs: [first, last, { ...first, number: 4, pid: 104, name: "LAB-9" }] } };
    await again[0][0]();
    await settle();
    const shownNext = figures();
    console.log(line(), names());
    await tap();
    console.log(line(), names());
    reads.length = 0;
    docOn.visibilitychange();
    await settle();
    console.log(reads.filter((p) => p === "/api/host").length);
    down = true;
    await timers.filter(([f]) => f.name === "readHost").pop()[0]();
    await settle();
    console.log(strip());
    console.log(els.list.innerHTML.includes("data-card=\"ABC-1\""), els.heading.textContent);
    console.log(shownFirst);
    console.log(shownNext);
    away = true;
    for (const name of ["readAsks", "readLog"]) await timers.filter(([f]) => f.name === name).pop()[0]();
    await settle();
    console.log(`${els.status.textContent} | ${els["cards-status"].textContent}`);' "$TMP/page/app.js" 2>&1) ||
    { fail "app.js did not run: $out"; return; }
  [ "$(sed -n 1p <<< "$out")" = 'true false false Tests: 1 going, 2 waiting · queue -' ] ||
    fail "the page does not read /api/host and show its tests line, folded: $out"
  [ "$(sed -n 2p <<< "$out")" = 'true Tests: 1 going, 2 waiting · queue LAB-248,&#60;b&#62;ocnus,LAB-12' ] ||
    fail "a tap on the tests line does not open a row for each run, in order: $out"
  [ "$(sed -n 3p <<< "$out")" = '1 true' ] || fail "the page does not read /api/host again within 5 seconds: $out"
  [ "$(sed -n 4p <<< "$out")" = 'true Tests: 2 going, 1 waiting · queue LAB-248,LAB-12,LAB-9' ] ||
    fail "a read again does not show a run that started, or still shows one that ended, or does not keep the rows open: $out"
  [ "$(sed -n 5p <<< "$out")" = 'false Tests: 2 going, 1 waiting · queue -' ] || fail "a second tap does not fold the rows away: $out"
  [ "$(sed -n 6p <<< "$out")" = 1 ] || fail "the page does not read /api/host at once when it shows again: $out"
  [ "$(sed -n 7p <<< "$out")" = '<p class="host-figures"><span class="figure-problem">Could not read the CPU or the memory: mac-a is out of reach: Load failed</span></p><p class="tests-problem">Could not read the test runs: mac-a is out of reach: Load failed</p>' ] ||
    fail "a read of /api/host that failed does not say the CPU, the memory and the test runs could not be read, and that mac-a is out of reach: $out"
  [ "$(sed -n 8p <<< "$out")" = 'true 1 question waits on you' ] || fail "the questions do not show while the test runs cannot be read: $out"
  [ "$(sed -n 9p <<< "$out")" = 'CPU 23%,MEM 9.4 / 16 GB,claude 3.3,swap 0' ] || fail "the page does not show the CPU and memory /api/host gave: $out"
  [ "$(sed -n 10p <<< "$out")" = 'CPU 50%,MEM 12.4 / 16 GB,claude 3.3,swap 0' ] ||
    fail "a read again does not show the CPU and memory it gave: $out"
  [ "$(sed -n 11p <<< "$out")" = 'Could not read the questions: mac-a is out of reach: Load failed | Could not read where the cards stand: mac-a is out of reach: Load failed' ] ||
    fail "with no read reaching the server, the questions' and the cards' lines do not say mac-a is out of reach: $out"
}

# A server that `ocnus web start` began before `ocnus update` brought this
# change serves the new app.js from disk, but not /cpu.js or /memory.js, and
# its /api/host gives no cpu or memory. Its /api/machine gives no shares,
# and it passes on no read to another machine, answering /api/asks with
# ?machine=mac-b with this machine's own, while its /api/machines, which runs
# the new ocnus, gives mac-b serving and sharing. The page still runs on it:
# it shows the questions and the tests line, and the strip says the CPU and
# the memory could not be read, and to restart ocnus web. It reads no other
# machine's questions, so this machine's question shows once, and mac-b's
# line says to restart ocnus web on mac-a. Once the server serves /cpu.js
# and /memory.js, as after that restart, the next read of the strip shows
# the figures, with no reload, and once it gives shares 2 and relays,
# marking each answer for mac-b as relayed, with its shares, the next read of
# the other machines shows mac-b's question in place of its line, with no
# reload. A read of mac-b the tailnet's proxy fails with no mark, as while
# ocnus web restarts, keeps mac-b's question under what was said. When ocnus
# web restarts under the open page onto a server that marks its answers
# with shares 3, while the read of the other machines failed as it
# restarted, the next read of the questions shows the line to reload the
# page in place of mac-b's question, and once the server shares 2 again,
# the next read of the other machines shows it again. When it restarts onto
# a server from before, the next read of the questions takes its unmarked
# answer for mac-b as its own and shows the line to restart ocnus web at
# once, with this machine's question once, and the page asks it nothing
# more for mac-b. Once it shares 2 again while mac-b shares 3, mac-b's line
# says to update ocnus on mac-a, and once that is done and mac-a's server
# shares 3, the next read of the other machines shows the line to reload the
# page.
case_web_page_runs_on_a_server_from_before_the_update() {
  local out
  [ -n "$NODE" ] || { fail "there is no node on the PATH the tests started with, and it takes one to run app.js"; return; }
  page_code
  mkdir "$TMP/away"
  mv "$TMP/page/cpu.js" "$TMP/page/memory.js" "$TMP/away/"
  out=$(AWAY=$TMP/away "$NODE" --input-type=module -e "$HOST_SAMPLE"'
    import { pathToFileURL } from "node:url";
    import { rename } from "node:fs/promises";
    import { dirname, join } from "node:path";
    const GB = 1024 ** 3;
    let shown = host;
    const asks = { spaces: [{ space: "shop", questions: [{ id: "1", card: "ABC-1", kind: "choice", seconds: 5, text: "Which?", options: ["a"] }] }] };
    const reads = [];
    // The server: one from before ("old"), one that relays and shares 2
    // ("new") or 3 ("newer"), or the proxy failing a read of mac-b ("proxy"),
    // or every read ("down"); and what mac-b shares, as web machines gives it.
    let server = "old";
    let bShares = 2;
    const relays = { new: 2, newer: 3 };
    const bAsks = { spaces: [{ space: "shop", questions: [{ id: "7", card: "XYZ-7", kind: "choice", seconds: 600, text: "B?", options: ["a"] }] }] };
    globalThis.fetch = async (url) => {
      reads.push(url);
      const path = url.split("?")[0];
      const forB = url.endsWith("?machine=mac-b");
      if ((server === "proxy" && forB) || server === "down") {
        return { ok: false, status: 502, headers: { get: () => null }, json: async () => { throw new Error("no JSON"); } };
      }
      const shares = relays[server];
      const body = path === "/api/machine" ? { machine: "mac-a", ...(shares ? { shares } : {}) } : path === "/api/host" ? shown
        : path === "/api/asks" ? (shares && forB ? bAsks : asks)
          : path === "/api/machines" ? { machines: [{ machine: "mac-b", url: "https://mac-b.example.ts.net/", serving: true, shares: bShares }] }
            : { spaces: [] };
      const mark = shares && forB ? { "x-ocnus-relay": "mac-b", "x-ocnus-shares": String(shares) } : {};
      return { ok: true, status: 200, headers: { get: (h) => mark[h.toLowerCase()] ?? null }, json: async () => body };
    };
    const timers = [];
    globalThis.setTimeout = (f, ms) => { timers.push([f, ms]); return timers.length; };
    globalThis.clearTimeout = () => {};
    globalThis.HTMLTextAreaElement = class {};
    const el = (id) => ({ textContent: "", className: "", innerHTML: "", hidden: false, setAttribute(n, v) { this[n] = String(v); }, contains: () => false, querySelectorAll: () => [],
      addEventListener: () => {} });
    const els = Object.fromEntries(["machine", "machines", "host", "heading", "status", "list", "cards", "cards-status", "card-list", "card", "side", "menu", "scrim", "pane"].map((id) => [id, el(id)]));
    globalThis.document = { title: "ocnus: Needs you", getElementById: (id) => els[id], activeElement: null, visibilityState: "visible",
      addEventListener: () => {} };
    globalThis.window = { addEventListener: () => {}, scrollTo: () => {} };
    globalThis.location = { hash: "", pathname: "/", search: "" };
    globalThis.history = { state: null, pushState: () => {}, replaceState: () => {}, back: () => {} };
    const until = async (done) => { for (let i = 0; i < 1000 && !done(); i++) await new Promise((r) => setImmediate(r)); };
    const strip = () => els.host.innerHTML;
    await import(pathToFileURL(process.argv[1]).href);
    await until(() => strip().includes("figure-problem") && els.list.innerHTML.includes("data-card") && els.list.innerHTML.includes("unread"));
    console.log(strip());
    console.log(els.list.innerHTML.includes("data-card=\"ABC-1\""), els.heading.textContent);
    console.log(reads.some((p) => p.includes("?machine=")), els.list.innerHTML.split("data-card=\"ABC-1\"").length - 1, els.list.innerHTML.split("\n")[0]);
    for (const name of ["cpu.js", "memory.js"]) await rename(join(process.env.AWAY, name), join(dirname(process.argv[1]), name));
    shown = { ...host, cpu: { user: 15.2, sys: 7.6 },
      memory: { total: 16 * GB, used: 9.4 * GB, pressure: "normal", swap: 0, claude: 3.3 * GB } };
    await timers.filter(([f]) => f.name === "readHost").pop()[0]();
    await until(() => strip().includes("pressure-"));
    console.log([...strip().matchAll(/<span class="figure[^"]*"><span class="what">([^<]*)<\/span> ([^<]*)<\/span>/g)]
      .map((m) => `${m[1]} ${m[2]}`).join(",") || "-", strip().includes("figure-problem"));
    const timer = (name) => timers.filter(([f]) => f.name === name).pop()[0];
    const order = () => [...els.list.innerHTML.matchAll(/<article [^>]*data-card="([^"]+)"[^>]*data-machine="([^"]+)"/g)]
      .map((x) => `${x[2]}/${x[1]}`).join(" ");
    const first = () => els.list.innerHTML.split("\n")[0];
    server = "new";
    await timer("readMachines")();
    await until(() => els.list.innerHTML.includes("XYZ-7"));
    console.log(order(), els.list.innerHTML.includes("unread"), els.heading.textContent);
    server = "proxy";
    await timer("readAsks")();
    await until(() => els.list.innerHTML.includes("unread"));
    console.log(order(), first());
    server = "down";
    await timer("readMachines")();
    server = "newer";
    await timer("readAsks")();
    await until(() => els.list.innerHTML.includes("reload"));
    console.log(els.list.innerHTML.includes("XYZ-7"), first());
    server = "new";
    await timer("readMachines")();
    await until(() => els.list.innerHTML.includes("XYZ-7") && !els.list.innerHTML.includes("unread"));
    console.log(order());
    server = "old";
    await timer("readAsks")();
    await until(() => els.list.innerHTML.includes("unread"));
    console.log(els.list.innerHTML.split("data-card=\"ABC-1\"").length - 1, els.list.innerHTML.includes("XYZ-7"), els.list.innerHTML.split("\n")[0]);
    const asked = reads.filter((p) => p.includes("?machine=")).length;
    await timer("readAsks")();
    await until(() => false);
    console.log(reads.filter((p) => p.includes("?machine=")).length === asked);
    server = "new";
    bShares = 3;
    await timer("readMachines")();
    await until(() => els.list.innerHTML.includes("newer way"));
    console.log(first());
    server = "newer";
    await timer("readMachines")();
    await until(() => els.list.innerHTML.includes("reload"));
    console.log(first());' "$TMP/page/app.js" 2>&1) ||
    { fail "app.js did not run without /cpu.js and /memory.js: $out"; return; }
  [ "$(sed -n 1p <<< "$out")" = '<p class="host-figures"><span class="figure-problem">Could not read the CPU or the memory: the page could not load the code that writes them, which a server started before ocnus update does not give: restart ocnus web.</span></p><button type="button" class="tests-line" data-tests="" aria-expanded="false">Tests: 1 going, 2 waiting · queue</button>' ] ||
    fail "on a server from before the update, the strip does not say the CPU and the memory could not be read, and to restart ocnus web, above the tests line: $(sed -n 1p <<< "$out")"
  [ "$(sed -n 2p <<< "$out")" = 'true 1 question waits on you' ] || fail "the questions do not show on a server from before the update: $out"
  [ "$(sed -n 3p <<< "$out")" = 'false 1 <p class="unread" data-machine="mac-b">Could not read mac-b&#39;s questions and cards: this page&#39;s server was started before ocnus update, so restart ocnus web on mac-a to see them here.</p>' ] ||
    fail "on a server from before the update, the page reads another machine through it, lists this machine's question twice, or does not say to restart ocnus web: $(sed -n 3p <<< "$out")"
  [ "$(sed -n 4p <<< "$out")" = 'CPU 23%,MEM 9.4 / 16 GB,claude 3.3,swap 0 false' ] ||
    fail "once the server serves /cpu.js and /memory.js, the next read does not show the figures: $(sed -n 4p <<< "$out")"
  [ "$(sed -n 5p <<< "$out")" = 'mac-b/XYZ-7 mac-a/ABC-1 false 2 questions wait on you' ] ||
    fail "once ocnus web is restarted onto a server that relays, the next read of the other machines does not show mac-b's question in place of its line: $(sed -n 5p <<< "$out")"
  [ "$(sed -n 6p <<< "$out")" = 'mac-b/XYZ-7 mac-a/ABC-1 <p class="unread" data-machine="mac-b">Could not read mac-b&#39;s questions and cards: the server answered 502.</p>' ] ||
    fail "a read of mac-b the proxy failed with no mark does not keep mac-b's question under what was said: $(sed -n 6p <<< "$out")"
  [ "$(sed -n 7p <<< "$out")" = 'false <p class="unread" data-machine="mac-b">Could not read mac-b&#39;s questions and cards: this page&#39;s server is newer than the page, so reload the page to see them here, or restart ocnus web on mac-a if it is still so.</p>' ] ||
    fail "once ocnus web restarts under the open page onto a server sharing 3, the next read of the questions does not show the line to reload the page in place of mac-b's question: $(sed -n 7p <<< "$out")"
  [ "$(sed -n 8p <<< "$out")" = 'mac-b/XYZ-7 mac-a/ABC-1' ] ||
    fail "once the server shares 2 again, the next read of the other machines does not show mac-b's question again: $(sed -n 8p <<< "$out")"
  [ "$(sed -n 9p <<< "$out")" = '1 false <p class="unread" data-machine="mac-b">Could not read mac-b&#39;s questions and cards: this page&#39;s server was started before ocnus update, so restart ocnus web on mac-a to see them here.</p>' ] ||
    fail "once ocnus web restarts onto a server from before under the open page, the next read of the questions does not take its answer for mac-b as its own and show the line: $(sed -n 9p <<< "$out")"
  [ "$(sed -n 10p <<< "$out")" = true ] || fail "the page goes on asking a server from before for mac-b's questions: $out"
  [ "$(sed -n 11p <<< "$out")" = '<p class="unread" data-machine="mac-b">mac-b&#39;s ocnus shares its questions and cards in a newer way than this page reads: update ocnus on mac-a and restart its ocnus web to see them here.</p>' ] ||
    fail "once mac-a's server shares 2 again while mac-b shares 3, mac-b's line does not say to update ocnus on mac-a: $(sed -n 11p <<< "$out")"
  [ "$(sed -n 12p <<< "$out")" = '<p class="unread" data-machine="mac-b">Could not read mac-b&#39;s questions and cards: this page&#39;s server is newer than the page, so reload the page to see them here, or restart ocnus web on mac-a if it is still so.</p>' ] ||
    fail "once mac-a's server shares 3 too, the next read of the other machines does not show the line to reload the page: $(sed -n 12p <<< "$out")"
}

# --- the other machines' pages -----------------------------------------------

# machines_case: the case's machine named mac-a, with a stand-in tailscale
# that runs, at the name mac-a.example.ts.net, and the stand-in curl for its
# peers, and no Tailscale app found.
machines_case() {
  machine_named mac-a
  export OCNUS_TAILSCALE_APP=$TMP/no-app/Tailscale
  stub_tailscale Running mac-a.example.ts.net.
  stub_peer_curl
}

# web_machines_file: what `ocnus web machines` remembers.
web_machines_file() { printf '%s\n' "$HOME/.config/ocnus/web-machines.json"; }

# `ocnus web machines` asks each online peer on the tailnet for its ocnus
# page's /api/machine, with the page's header and a limit of 3 seconds, and
# lists the peers that answer with a machine's name, by that name, at their
# address on the tailnet, with the shares the answer gives, or 0 when it
# gives none or no whole number: one row per kind of peer. A phone that refuses the
# connection, a Mac that answers 404, one that answers something that is not
# JSON, one whose name a machine may not have, and one that names this
# machine are not listed; an offline peer, or one whose name an address
# cannot use, is never asked. With no peers it lists none, and says so
# without --json. When Tailscale cannot be read, it exits non-zero, saying
# why, and anything else on the line gives the usage.
case_web_machines_finds_the_pages_on_the_tailnet() {
  local out row name want
  machines_case
  out=$("$E" web machines --json 2>&1) || fail "web machines --json failed with no peers: $out"
  [ "$out" = '{"machines":[]}' ] || fail "web machines --json did not list none with no peers: $out"
  out=$("$E" web machines 2>&1) || fail "web machines failed with no peers: $out"
  [ "$out" = "No other machine's ocnus page has been found on the tailnet." ] || fail "web machines did not say it found none: $out"
  [ ! -e "$(web_machines_file)" ] || fail "web machines remembered something with nothing found: $(cat "$(web_machines_file)")"

  tailscale_peers "$TMP" mac-b.example.ts.net. phone.example.ts.net. nas.example.ts.net. html.example.ts.net. \
    odd.example.ts.net. self.example.ts.net. share.example.ts.net. junk.example.ts.net. gone.example.ts.net.:offline \
    'bad/name.example.ts.net.'
  while IFS='|' read -r name row; do
    case $row in
      refused) peer_answers "$name" refused ;;
      *) peer_answers "$name" "${row%% *}" "${row#* }" ;;
    esac
  done <<'ROWS'
mac-b.example.ts.net|200 {"machine":"mac-b"}
phone.example.ts.net|refused
nas.example.ts.net|404 {"error":"there is no /api/machine."}
html.example.ts.net|200 <html>Hello</html>
odd.example.ts.net|200 {"machine":"bad name!"}
self.example.ts.net|200 {"machine":"mac-a"}
share.example.ts.net|200 {"machine":"mac-s","shares":1}
junk.example.ts.net|200 {"machine":"mac-j","shares":"all"}
gone.example.ts.net|200 {"machine":"mac-g"}
ROWS
  : > "$TMP/curl-calls.log"
  out=$("$E" web machines --json 2>&1) || fail "web machines --json failed: $out"
  [ "$out" = '{"machines":[{"machine":"mac-b","url":"https://mac-b.example.ts.net/","serving":true,"shares":0},{"machine":"mac-j","url":"https://junk.example.ts.net/","serving":true,"shares":0},{"machine":"mac-s","url":"https://share.example.ts.net/","serving":true,"shares":1}]}' ] ||
    fail "web machines --json did not list the pages of mac-b, mac-j and mac-s alone, each with its shares: $out"
  [ "$(jq -c . "$(web_machines_file)" 2>&1)" = '{"machines":[{"machine":"mac-b","url":"https://mac-b.example.ts.net/"},{"machine":"mac-j","url":"https://junk.example.ts.net/"},{"machine":"mac-s","url":"https://share.example.ts.net/"}]}' ] ||
    fail "web machines remembered more than each machine's name and address: $(cat "$(web_machines_file)")"
  for name in mac-b phone nas html odd self share junk; do
    want="[-q][-sS][-f][--max-time][3][-H][X-Ocnus-Web: 1][https://$name.example.ts.net/api/machine]"
    grep -qxF -- "$want" "$TMP/curl-calls.log" || fail "web machines did not ask $name for its page's machine as it should: $(curl_peer_calls)"
  done
  ! grep -q 'gone\.' "$TMP/curl-calls.log" || fail "web machines asked an offline peer: $(curl_peer_calls)"
  ! grep -q 'bad/name' "$TMP/curl-calls.log" || fail "web machines asked a peer whose name an address cannot use: $(curl_peer_calls)"
  [ "$(wc -l < "$TMP/curl-calls.log" | tr -d ' ')" = 8 ] || fail "web machines did not ask each online peer once: $(curl_peer_calls)"
  out=$("$E" web machines 2>&1) || fail "web machines failed: $out"
  [ "$out" = 'mac-b  https://mac-b.example.ts.net/  serving
mac-j  https://junk.example.ts.net/  serving
mac-s  https://share.example.ts.net/  serving' ] || fail "web machines did not give a line for each machine: $out"

  for row in 'Stopped|Tailscale is not connected: its state is Stopped' '-|Tailscale is not running' \
    'NeedsLogin|Tailscale is not connected: its state is NeedsLogin' 'none|Tailscale is not installed'; do
    if [ "${row%%|*}" = none ]; then rm -f "$TMP/bin/tailscale"; else stub_tailscale "${row%%|*}" mac-a.example.ts.net.; fi
    "$E" web machines --json > "$TMP/out" 2> "$TMP/err" && fail "web machines exited zero with Tailscale ${row%%|*}: $(cat "$TMP/out")"
    grep -qF -- "${row#*|}" "$TMP/err" || fail "web machines did not say why with Tailscale ${row%%|*}: $(cat "$TMP/err")"
    [ ! -s "$TMP/out" ] || fail "web machines printed a list with Tailscale ${row%%|*}: $(cat "$TMP/out")"
  done
  for row in '--nonsense' '--json --json' 'now'; do
    # shellcheck disable=SC2086
    "$E" web machines $row > "$TMP/out" 2> "$TMP/err" && fail "web machines $row exited zero"
    grep -qF 'usage: ocnus web machines [--json]' "$TMP/err" || fail "web machines $row did not give the usage: $(cat "$TMP/err")"
  done
}

# `ocnus web machines` remembers each machine it has found, in
# web-machines.json in ocnus's folder, so that each run, a new process as
# after a restart of ocnus web, still lists a machine found before, as not
# serving, while its page refuses the connection or it is offline, with the
# address it was found at, and as serving again once its page answers. It
# asks every online peer at each run, and writes the file only when what it
# remembers changes, which is never the shares a machine gave, so a machine
# not serving has shares 0 until it serves again. A file it cannot read is
# taken for none.
case_web_machines_remembers_a_machine_found_before() {
  local out both inode
  machines_case
  tailscale_peers "$TMP" mac-c.example.ts.net. mac-b.example.ts.net.
  peer_answers mac-b.example.ts.net 200 '{"machine":"mac-b","shares":1}'
  peer_answers mac-c.example.ts.net 200 '{"machine":"mac-c"}'
  both='{"machines":[{"machine":"mac-b","url":"https://mac-b.example.ts.net/","serving":true,"shares":1},{"machine":"mac-c","url":"https://mac-c.example.ts.net/","serving":true,"shares":0}]}'
  out=$("$E" web machines --json 2>&1)
  [ "$out" = "$both" ] || fail "web machines did not list both pages, by name: $out"
  [ "$(jq -c . "$(web_machines_file)" 2>&1)" = '{"machines":[{"machine":"mac-b","url":"https://mac-b.example.ts.net/"},{"machine":"mac-c","url":"https://mac-c.example.ts.net/"}]}' ] ||
    fail "web machines did not remember both machines: $(cat "$(web_machines_file)")"
  inode=$(ls -i "$(web_machines_file)" | awk '{print $1}')
  out=$("$E" web machines --json 2>&1)
  [ "$out" = "$both" ] || fail "a second run did not list both pages: $out"
  [ "$(ls -i "$(web_machines_file)" | awk '{print $1}')" = "$inode" ] || fail "web machines wrote what it remembers though nothing changed"

  peer_answers mac-b.example.ts.net refused
  : > "$TMP/curl-calls.log"
  out=$("$E" web machines --json 2>&1)
  [ "$out" = '{"machines":[{"machine":"mac-b","url":"https://mac-b.example.ts.net/","serving":false,"shares":0},{"machine":"mac-c","url":"https://mac-c.example.ts.net/","serving":true,"shares":0}]}' ] ||
    fail "a machine found before whose page refuses the connection is not listed as not serving, with shares 0: $out"
  grep -qF 'https://mac-b.example.ts.net/api/machine' "$TMP/curl-calls.log" || fail "web machines did not ask mac-b again: $(curl_peer_calls)"
  tailscale_peers "$TMP" mac-c.example.ts.net. mac-b.example.ts.net.:offline
  out=$("$E" web machines 2>&1)
  [ "$out" = 'mac-b  https://mac-b.example.ts.net/  not serving
mac-c  https://mac-c.example.ts.net/  serving' ] || fail "an offline machine found before is not listed as not serving: $out"

  tailscale_peers "$TMP" mac-c.example.ts.net. mac-b.example.ts.net.
  peer_answers mac-b.example.ts.net 200 '{"machine":"mac-b","shares":1}'
  out=$("$E" web machines --json 2>&1)
  [ "$out" = "$both" ] || fail "a machine whose page serves again is not listed as serving, with its shares: $out"

  printf 'not JSON\n' > "$(web_machines_file)"
  peer_answers mac-b.example.ts.net refused
  out=$("$E" web machines --json 2>&1)
  [ "$out" = '{"machines":[{"machine":"mac-c","url":"https://mac-c.example.ts.net/","serving":true,"shares":0}]}' ] ||
    fail "a file that cannot be read was not taken for none: $out"
}

# Beside the machine's name, a button for each other machine, ordered by
# name, and none for the page's own. A machine whose page serves is a link
# to its address on the tailnet, in the same tab; one whose page does not is
# its name, dimmed, with not serving under it, and no link. Only an address
# https://<tailnet name>/ becomes a link, and a name with HTML in it shows
# as text. With no machine, or no answer, there is no button.
case_web_page_shows_a_button_for_each_other_machine() {
  local out
  out=$(view_js '
    const at = (m) => `https://${m}.example.ts.net/`;
    console.log(MACHINES_MS);
    console.log(machineLinks({ machines: [
      { machine: "mac-c", url: at("mac-c"), serving: true }, { machine: "mac-a", url: at("mac-a"), serving: true },
      { machine: "mac-b", url: at("mac-b"), serving: true }] }, "mac-a"));
    console.log(machineLinks({ machines: [{ machine: "mac-d", url: at("mac-d"), serving: false }] }, "mac-a"));
    console.log(machineLinks({ machines: [{ machine: "<b>x", url: at("x"), serving: true },
      { machine: "js", url: "javascript:alert(1)", serving: true }, { machine: "plain", url: "http://plain.example.ts.net/", serving: true },
      { machine: "q", url: "https://q.example.ts.net/\"x", serving: true }] }, "mac-a"));
    console.log(JSON.stringify([machineLinks({ machines: [] }, "mac-a"), machineLinks(null, "mac-a"), machineLinks({ error: "x" }, null),
      machineLinks({ machines: [{ machine: "mac-a", url: at("mac-a"), serving: true }] }, "mac-a")]));') || { fail "$out"; return; }
  [ "$(sed -n 1p <<< "$out")" = 30000 ] || fail "the other machines are not read every 30 seconds: $out"
  [ "$(sed -n 2p <<< "$out")" = '<a class="machine-link" href="https://mac-b.example.ts.net/"><span class="machine-name">mac-b</span></a><a class="machine-link" href="https://mac-c.example.ts.net/"><span class="machine-name">mac-c</span></a>' ] ||
    fail "the buttons are not links to each other machine's page, by name, without the page's own: $(sed -n 2p <<< "$out")"
  case $(sed -n 2p <<< "$out") in *target*) fail "a button opens its page in another tab: $out" ;; esac
  [ "$(sed -n 3p <<< "$out")" = '<span class="machine-link off"><span class="machine-name">mac-d</span><span class="machine-off">not serving</span></span>' ] ||
    fail "a machine whose page is not serving is not dimmed, with not serving and no link: $(sed -n 3p <<< "$out")"
  [ "$(sed -n 4p <<< "$out")" = '<a class="machine-link" href="https://x.example.ts.net/"><span class="machine-name">&#60;b&#62;x</span></a><span class="machine-link"><span class="machine-name">js</span></span><span class="machine-link"><span class="machine-name">plain</span></span><span class="machine-link"><span class="machine-name">q</span></span>' ] ||
    fail "a name is not shown as text, or an address that is not https://<tailnet name>/ became a link: $(sed -n 4p <<< "$out")"
  [ "$(sed -n 5p <<< "$out")" = '["","","",""]' ] || fail "the page shows a button with no other machine: $(sed -n 5p <<< "$out")"
}

# The page's app.js, run in node on a stand-in page and server: it reads
# /api/machines with the page and puts the buttons beside the name, reads it
# again within 30 seconds of the last read's start, and at once when the
# page shows again, so that a machine whose page stops serving turns to not
# serving, and back, with no reload. A read that fails, or no other machine,
# leaves #machines hidden, the name shown, and the questions read.
case_web_page_reads_the_other_machines_every_30_seconds() {
  local out
  [ -n "$NODE" ] || { fail "there is no node on the PATH the tests started with, and it takes one to run app.js"; return; }
  page_code
  out=$("$NODE" --input-type=module -e '
    import { pathToFileURL } from "node:url";
    const reads = [];
    const at = (m) => `https://${m}.example.ts.net/`;
    let shown = { machines: [{ machine: "mac-b", url: at("mac-b"), serving: true }] };
    let down = false;
    let away = false;
    const asks = { spaces: [{ space: "shop", questions: [{ id: "1", card: "ABC-1", kind: "choice", seconds: 5, text: "Which?", options: ["a"] }] }] };
    globalThis.fetch = async (path) => {
      reads.push(path);
      if (path === "/api/machines" && down) return { ok: false, status: 502, json: async () => ({ error: "Tailscale is not connected" }) };
      const body = path === "/api/machine" ? { machine: "mac-a" } : path === "/api/machines" ? shown : path === "/api/asks" ? asks : { spaces: [] };
      return { ok: true, status: 200, json: async () => body };
    };
    const timers = [];
    globalThis.setTimeout = (f, ms) => { timers.push([f, ms]); return timers.length; };
    globalThis.clearTimeout = () => {};
    globalThis.HTMLTextAreaElement = class {};
    const docOn = {};
    const el = (id) => ({ textContent: "", className: "", innerHTML: "", hidden: false, setAttribute(n, v) { this[n] = String(v); }, contains: () => false, querySelectorAll: () => [],
      addEventListener: () => {} });
    const els = Object.fromEntries(["machine", "machines", "host", "heading", "status", "list", "cards", "cards-status", "card-list", "card", "side", "menu", "scrim", "pane"].map((id) => [id, el(id)]));
    els.machine.hidden = true;
    els.machines.hidden = true;
    globalThis.document = { title: "ocnus: Needs you", getElementById: (id) => els[id], activeElement: null, visibilityState: "visible",
      addEventListener: (type, f) => { docOn[type] = f; } };
    globalThis.window = { addEventListener: () => {}, scrollTo: () => {} };
    globalThis.location = { hash: "", pathname: "/", search: "" };
    globalThis.history = { state: null, pushState: () => {}, replaceState: () => {}, back: () => {} };
    const settle = async () => { for (let i = 0; i < 20; i++) await new Promise((r) => setImmediate(r)); };
    const buttons = () => (els.machines.hidden ? "hidden" : els.machines.innerHTML.replace(/<span class="machine-name">([^<]*)<\/span>/g, "$1"));
    const again = () => timers.filter(([f]) => f.name === "readMachines");
    await import(pathToFileURL(process.argv[1]).href);
    await settle();
    console.log(reads.includes("/api/machines"), buttons());
    console.log(again().length, again().every(([, ms]) => ms <= 30000));
    shown = { machines: [{ machine: "mac-b", url: at("mac-b"), serving: false }] };
    await again().pop()[0]();
    await settle();
    console.log(buttons());
    shown = { machines: [{ machine: "mac-b", url: at("mac-b"), serving: true }] };
    reads.length = 0;
    docOn.visibilitychange();
    await settle();
    console.log(reads.filter((p) => p === "/api/machines").length, buttons());
    down = true;
    await again().pop()[0]();
    await settle();
    console.log(buttons(), els.machine.textContent, els.machine.hidden, els.list.innerHTML.includes("data-card=\"ABC-1\""));
    down = false;
    shown = { machines: [] };
    await again().pop()[0]();
    await settle();
    console.log(buttons());' "$TMP/page/app.js" 2>&1) ||
    { fail "app.js did not run: $out"; return; }
  [ "$(sed -n 1p <<< "$out")" = 'true <a class="machine-link" href="https://mac-b.example.ts.net/">mac-b</a>' ] ||
    fail "the page does not read /api/machines and show a button to mac-b's page: $out"
  [ "$(sed -n 2p <<< "$out")" = '1 true' ] || fail "the page does not read /api/machines again within 30 seconds: $out"
  [ "$(sed -n 3p <<< "$out")" = '<span class="machine-link off">mac-b<span class="machine-off">not serving</span></span>' ] ||
    fail "a read again does not turn the button of a page that stopped to not serving: $out"
  [ "$(sed -n 4p <<< "$out")" = '1 <a class="machine-link" href="https://mac-b.example.ts.net/">mac-b</a>' ] ||
    fail "the page does not read /api/machines at once when it shows again, or the button does not come back: $out"
  [ "$(sed -n 5p <<< "$out")" = 'hidden mac-a false true' ] ||
    fail "a read of /api/machines that failed does not hide the buttons alone, leaving the name and the questions: $out"
  [ "$(sed -n 6p <<< "$out")" = hidden ] || fail "the page shows the buttons with no other machine: $out"
}

# What mac-a's and mac-b's /api/asks and /api/cards give, A and B, and what
# mac-a's /api/machines gives, `found`: on mac-a, ABC-1's question and
# ABC-2's merge, both of cards mac-a holds; on mac-b, ABC-5's approval, of a
# card mac-b holds, with HTML in its title, which mac-a's cards do not list,
# and an old question of ABC-1, which mac-b's cards say mac-a holds, and a
# space, notes, that could not be listed. Beside mac-b, found gives mac-c,
# whose page does not serve, mac-d, whose ocnus gives no shares, as one from
# before, and mac-e, whose ocnus shares in a newer way.
MERGE_SAMPLE='
const holder = (machine) => ({ machine, released: false, at: "2026-12-08T10:00:00.000Z", step: "build" });
const A = {
  asks: { spaces: [{ space: "shop", questions: [
    { id: "1", space: "shop", card: "ABC-1", kind: "choice", step: "build", seconds: 300, text: "A one?", options: ["a", "b"], words: true,
      running: true, parked: false },
    { id: "2", space: "shop", card: "ABC-2", kind: "merge", step: "pr", seconds: 9000, text: "Merge A two.", options: ["merge"],
      pulls: ["https://github.com/acme/api/pull/2"] }] }] },
  cards: { spaces: [{ space: "shop", machine: "mac-a", statuses: [{ name: "In Progress", type: "started", cards: [
    { space: "shop", id: "ABC-1", title: "One", holder: holder("mac-a") }, { space: "shop", id: "ABC-2", title: "Two", holder: holder("mac-a") }] }] }] } };
const B = {
  asks: { spaces: [
    { space: "shop", questions: [
      { id: "5", space: "shop", card: "ABC-5", kind: "approval", step: "breakdown", seconds: 600, text: "Approve B five?",
        options: ["approve", "change plan"], words: true, running: false, parked: true },
      { id: "6", space: "shop", card: "ABC-1", kind: "choice", step: "build", seconds: 900, text: "Old B one?", options: ["a"] }] },
    { space: "notes", error: "space notes has no Linear team" }] },
  cards: { spaces: [{ space: "shop", machine: "mac-b", statuses: [{ name: "In Progress", type: "started", cards: [
    { space: "shop", id: "ABC-5", title: "Five <b>", holder: holder("mac-b") }, { space: "shop", id: "ABC-1", title: "One", holder: holder("mac-a") }] }] }] } };
const at = (m) => `https://${m}.example.ts.net/`;
const found = { machines: [
  { machine: "mac-e", url: at("mac-e"), serving: true, shares: 3 }, { machine: "mac-b", url: at("mac-b"), serving: true, shares: 2 },
  { machine: "mac-c", url: at("mac-c"), serving: false, shares: 0 }, { machine: "mac-d", url: at("mac-d"), serving: true, shares: 0 }] };
'

# Every machine's questions in one list (view.js's merged and list), as
# mac-a's page draws them: mac-a's and mac-b's, most urgent first, the
# merges last, each naming its machine, and mac-b's with its title from
# mac-b's own cards. mac-b's question of a card mac-b's cards say mac-a
# holds is left out, mac-b's space that could not be listed names mac-b, and
# the heading counts both machines' questions. mac-b's question takes what
# the page keeps of an answer, as mac-a's does, showing it sent in place of
# what answers it, and with nothing kept, has its buttons, as mac-a's keeps
# its buttons and its box. The machines found that are not read have a line
# each at the top, by name, with none of their questions: mac-c out of
# reach, mac-d and mac-e saying which machine's ocnus to update and its ocnus
# web to restart (readable). While mac-a's own server gives no shares, as one
# started before ocnus update, which relays nothing, the page reads no
# machine, and mac-b's line says to restart ocnus web on mac-a, or, while
# that server gives more than the page, to reload the page, or restart ocnus
# web if that does not do, with mac-c still out of reach. A read of mac-b that found it out of reach drops its
# questions for its line, and one that failed otherwise keeps them under what
# was said. With mac-a alone, the list and the heading are as they were,
# naming no machine.
case_web_page_merges_every_machines_questions() {
  local out
  out=$(view_js "$MERGE_SAMPLE"'
    const r = readable(found, "mac-a");
    console.log(SHARES, JSON.stringify(r.read));
    const away = awayOf(A.cards, "mac-a");
    const given = new Map([["shop/ABC-5/5", { state: "sent", label: "Approve" }]]);
    const m = merged([{ machine: "mac-a", ...A }, { machine: "mac-b", ...B }], "mac-a");
    const html = list(m.asks, m.titles, given, new Map([["shop/ABC-5/5", "merge"]]), away, [...r.off, ...m.off]);
    const order = (h) => [...h.matchAll(/<article [^>]*data-card="([^"]+)"[^>]*data-machine="([^"]+)"/g)].map((x) => `${x[2]}/${x[1]}`).join(" ");
    console.log(order(html), "|", heading(m.asks, away));
    const article = (h, card) => h.split("<article ").find((p) => p.includes(`data-card="${card}"`)) ?? "";
    const b5 = article(html, "ABC-5");
    console.log(b5.match(/<p class="where">.*?<\/p>/)[0]);
    console.log(["data-answer", "data-confirm", "class=\"row\"", "<textarea", "Sent"].map((x) => b5.includes(x)).join(" "),
      article(list(m.asks, m.titles, new Map(), new Map(), away, []), "ABC-5").includes("data-answer"));
    console.log(["data-answer", "<textarea"].map((x) => article(html, "ABC-1").includes(x)).join(" "), html.includes("Old B one?"));
    console.log(html.split("\n").slice(0, 4).join("\n"));
    const outOf = merged([{ machine: "mac-a", ...A }, { machine: "mac-b", asks: null, cards: null,
      error: "mac-b is out of reach: its page refused the connection.", reach: false }], "mac-a");
    const outHtml = list(outOf.asks, outOf.titles, new Map(), new Map(), away, outOf.off);
    console.log(order(outHtml), "|", outHtml.split("\n")[0]);
    const failed = merged([{ machine: "mac-a", ...A }, { machine: "mac-b", ...B, error: "ocnus did not answer with JSON.", reach: true }], "mac-a");
    const failedHtml = list(failed.asks, failed.titles, new Map(), new Map(), away, failed.off);
    console.log(order(failedHtml), "|", failedHtml.split("\n")[0]);
    const mine = new Map([["shop/ABC-1/1", { state: "failed", label: "a", said: "busy" }]]);
    const confirming = new Map([["shop/ABC-2/2", "merge"]]);
    const alone = merged([{ machine: "mac-a", ...A }], "mac-a");
    console.log(list(alone.asks, alone.titles, mine, confirming, away) === list(A.asks, titlesOf(A.cards), mine, confirming, away),
      heading(alone.asks, away) === heading(A.asks, away), list(alone.asks, alone.titles, mine, confirming, away).includes("machine"));
    for (const own of [0, 3]) {
      const r = readable(found, "mac-a", own);
      const said = (name) => r.off.find((o) => o.machine === name)?.error;
      console.log(JSON.stringify(r.read), r.off.length, "|", said("mac-b"), "|", said("mac-c"));
    }') ||
    { fail "$out"; return; }
  [ "$(sed -n 1p <<< "$out")" = '2 ["mac-b"]' ] || fail "the page does not read mac-b alone, the one machine serving and sharing as it reads: $out"
  [ "$(sed -n 2p <<< "$out")" = 'mac-b/ABC-5 mac-a/ABC-1 mac-a/ABC-2 | 3 questions wait on you' ] ||
    fail "the list does not hold both machines' questions, most urgent first, each naming its machine, counted together: $(sed -n 2p <<< "$out")"
  [ "$(sed -n 3p <<< "$out")" = '<p class="where"><span class="machine">mac-b</span> <span class="space">shop</span> <span class="card">ABC-5</span> <span class="title">Five &#60;b&#62;</span></p>' ] ||
    fail "mac-b's question does not name mac-b, with its title from mac-b's cards: $(sed -n 3p <<< "$out")"
  [ "$(sed -n 4p <<< "$out")" = 'false false false false true true' ] ||
    fail "mac-b's question does not show its answer sent, or has no buttons with nothing kept: $(sed -n 4p <<< "$out")"
  [ "$(sed -n 5p <<< "$out")" = 'true true false' ] ||
    fail "mac-a's question has lost what answers it, or mac-b's question of a card mac-a holds is listed: $(sed -n 5p <<< "$out")"
  [ "$(sed -n 6,9p <<< "$out")" = "<p class=\"unread away\" data-machine=\"mac-c\">mac-c is out of reach: its page is not serving.</p>
<p class=\"unread\" data-machine=\"mac-d\">mac-d&#39;s ocnus is too old to share its questions and cards with this page: update ocnus on mac-d and restart its ocnus web to see them here.</p>
<p class=\"unread\" data-machine=\"mac-e\">mac-e&#39;s ocnus shares its questions and cards in a newer way than this page reads: update ocnus on mac-a and restart its ocnus web to see them here.</p>
<p class=\"error\"><span class=\"machine\">mac-b</span> <span class=\"space\">notes</span> space notes has no Linear team</p>" ] ||
    fail "the machines not read do not each have a line at the top, by name, before mac-b's space that could not be listed: $(sed -n 6,9p <<< "$out")"
  [ "$(sed -n 10p <<< "$out")" = 'mac-a/ABC-1 mac-a/ABC-2 | <p class="unread away" data-machine="mac-b">mac-b is out of reach: its page refused the connection.</p>' ] ||
    fail "a read that found mac-b out of reach does not drop its questions for its line: $(sed -n 10p <<< "$out")"
  [ "$(sed -n 11p <<< "$out")" = "mac-b/ABC-5 mac-a/ABC-1 mac-a/ABC-2 | <p class=\"unread\" data-machine=\"mac-b\">Could not read mac-b&#39;s questions and cards: ocnus did not answer with JSON.</p>" ] ||
    fail "a read of mac-b that failed otherwise does not keep its questions under what was said: $(sed -n 11p <<< "$out")"
  [ "$(sed -n 12p <<< "$out")" = 'true true false' ] || fail "with mac-a alone, the list or the heading is not as it was, or names a machine: $(sed -n 12p <<< "$out")"
  [ "$(sed -n 13p <<< "$out")" = "[] 4 | Could not read mac-b's questions and cards: this page's server was started before ocnus update, so restart ocnus web on mac-a to see them here. | mac-c is out of reach: its page is not serving." ] ||
    fail "while mac-a's server gives no shares, the page reads a machine, or mac-b's line does not say to restart ocnus web on mac-a: $(sed -n 13p <<< "$out")"
  [ "$(sed -n 14p <<< "$out")" = "[] 4 | Could not read mac-b's questions and cards: this page's server is newer than the page, so reload the page to see them here, or restart ocnus web on mac-a if it is still so. | mac-c is out of reach: its page is not serving." ] ||
    fail "while mac-a's server gives more shares than the page, the page reads a machine, or mac-b's line does not say to reload it, or to restart ocnus web: $(sed -n 14p <<< "$out")"
}

# The page's app.js, run in node on a stand-in page and server, where
# /api/machines gives mac-b, serving and sharing: it reads /api/asks and
# /api/cards, its own and mac-b's, with machine=mac-b, side by side, and
# lists both machines' questions, each naming its machine. A question that
# mac-b's next read of its questions adds shows once the 5-second timer
# runs, with no reload. A read of mac-b that answers reach false drops
# mac-b's questions for its line, while mac-a's question still answers;
# once /api/machines is read again and mac-b's next reads end well, mac-b's
# questions are back, with no reload. It runs in a narrow window and in one
# as wide as view.js's WIDE, and the list is alike in both.
case_web_page_reads_every_machines_questions_every_5_seconds() {
  local out wide
  [ -n "$NODE" ] || { fail "there is no node on the PATH the tests started with, and it takes one to run app.js"; return; }
  page_code
  for wide in narrow wide; do
    out=$("$NODE" --input-type=module -e "$MERGE_SAMPLE"'
      import { pathToFileURL } from "node:url";
      const [app, layout] = process.argv.slice(1);
      const { WIDE } = await import(pathToFileURL(app.replace(/app\.js$/, "view.js")).href);
      const reads = [];
      const posts = [];
      let bAsks = B.asks;
      let down = false;
      globalThis.fetch = async (path, init = {}) => {
        reads.push(path);
        if (init.method === "POST") {
          posts.push(`${path} ${init.body}`);
          return { ok: true, status: 200, json: async () => ({ said: "Sent." }) };
        }
        const mark = { "x-ocnus-relay": "mac-b", "x-ocnus-shares": "2" };
        const headers = { get: (h) => (path.endsWith("?machine=mac-b") ? mark[h.toLowerCase()] ?? null : null) };
        if (down && path.endsWith("?machine=mac-b")) {
          return { ok: false, status: 504, headers, json: async () => ({ error: "mac-b is out of reach: its page refused the connection.", reach: false }) };
        }
        const body = path === "/api/machine" ? { machine: "mac-a", shares: 2 }
          : path === "/api/machines" ? { machines: [{ machine: "mac-b", url: at("mac-b"), serving: true, shares: 2 }] }
            : path === "/api/asks" ? A.asks : path === "/api/cards" ? A.cards
              : path === "/api/asks?machine=mac-b" ? bAsks : path === "/api/cards?machine=mac-b" ? B.cards : { spaces: [] };
        return { ok: true, status: 200, headers, json: async () => body };
      };
      const timers = [];
      globalThis.setTimeout = (f, ms) => { timers.push([f, ms]); return timers.length; };
      globalThis.clearTimeout = () => {};
      globalThis.HTMLTextAreaElement = class {};
      const on = {};
      const el = (id) => ({ textContent: "", className: "", innerHTML: "", hidden: false, setAttribute(n, v) { this[n] = String(v); }, scrollTop: 0, contains: () => false,
        querySelectorAll: () => [], addEventListener: (type, f) => { on[`${id} ${type}`] = f; } });
      const els = Object.fromEntries(["machine", "machines", "host", "heading", "status", "list", "cards", "cards-status", "card-list", "card", "side", "menu", "scrim", "pane"]
        .map((id) => [id, el(id)]));
      globalThis.document = { title: "ocnus: Needs you", getElementById: (id) => els[id], activeElement: null, visibilityState: "visible",
        addEventListener: () => {} };
      globalThis.window = { addEventListener: () => {}, scrollTo: () => {},
        ...(layout === "wide" ? { matchMedia: (q) => ({ media: q, matches: q === WIDE, addEventListener: () => {} }) } : {}) };
      globalThis.location = { hash: "", pathname: "/", search: "" };
      globalThis.history = { state: null, pushState: () => {}, replaceState: () => {}, back: () => {} };
      const settle = async () => { for (let i = 0; i < 40; i++) await new Promise((r) => setImmediate(r)); };
      const timer = (name) => timers.filter(([f]) => f.name === name).at(-1);
      const order = () => [...els.list.innerHTML.matchAll(/<article [^>]*data-card="([^"]+)"[^>]*data-machine="([^"]+)"/g)]
        .map((x) => `${x[2]}/${x[1]}`).join(" ");
      await import(pathToFileURL(app).href);
      await settle();
      console.log(["/api/asks", "/api/cards", "/api/asks?machine=mac-b", "/api/cards?machine=mac-b"].every((p) => reads.includes(p)),
        timer("readAsks")[1] <= 5000);
      console.log(order(), "|", els.heading.textContent);
      bAsks = { spaces: [{ space: "shop", questions: [...B.asks.spaces[0].questions,
        { id: "7", space: "shop", card: "ABC-8", kind: "choice", step: "plan", seconds: 5, text: "Asked on B since?", options: ["a"] }] }] };
      await timer("readAsks")[0]();
      await settle();
      console.log(order(), "|", els.list.innerHTML.includes("Asked on B since?"));
      down = true;
      await timer("readAsks")[0]();
      await settle();
      console.log(order(), "|", els.list.innerHTML.split("\n")[0]);
      const b = { dataset: { space: "shop", card: "ABC-1", question: "1", answer: "a", label: "a" } };
      b.closest = () => b;
      on["list click"]({ target: b });
      await settle();
      console.log(posts.join(" | "));
      down = false;
      await timer("readMachines")[0]();
      await timer("readAsks")[0]();
      await settle();
      console.log(order(), "|", els.list.innerHTML.includes("unread"), els.heading.textContent);
      console.log(els.list.innerHTML.length > 0 ? "list drawn" : "no list");' "$TMP/page/app.js" "$wide" 2>&1) ||
      { fail "app.js did not run in a $wide window: $out"; return; }
    printf '%s\n' "$out" > "$TMP/$wide.out"
  done
  out=$(cat "$TMP/narrow.out")
  [ "$out" = "$(cat "$TMP/wide.out")" ] || fail "the list is not alike in a narrow window and a wide one: $out | $(cat "$TMP/wide.out")"
  [ "$(sed -n 1p <<< "$out")" = 'true true' ] ||
    fail "the page does not read its own and mac-b's questions and cards, or not every 5 seconds: $out"
  [ "$(sed -n 2p <<< "$out")" = 'mac-b/ABC-5 mac-a/ABC-1 mac-a/ABC-2 | 3 questions wait on you' ] ||
    fail "the page does not list both machines' questions, each naming its machine: $out"
  [ "$(sed -n 3p <<< "$out")" = 'mac-b/ABC-5 mac-a/ABC-1 mac-b/ABC-8 mac-a/ABC-2 | true' ] ||
    fail "a question mac-b's next read adds does not show once the 5-second timer runs: $out"
  [ "$(sed -n 4p <<< "$out")" = 'mac-a/ABC-1 mac-a/ABC-2 | <p class="unread away" data-machine="mac-b">mac-b is out of reach: its page refused the connection.</p>' ] ||
    fail "a read of mac-b that answers reach false does not drop mac-b's questions for its line: $out"
  [ "$(sed -n 5p <<< "$out")" = '/api/answer {"space":"shop","card":"ABC-1","question":"1","answer":"a"}' ] ||
    fail "mac-a's question does not answer while mac-b is out of reach: $out"
  [ "$(sed -n 6p <<< "$out")" = 'mac-b/ABC-5 mac-a/ABC-1 mac-b/ABC-8 mac-a/ABC-2 | false 4 questions wait on you' ] ||
    fail "mac-b's questions are not back once /api/machines is read again and its reads end well: $out"
}

# What mac-a's and mac-b's /api/log, /api/cards and /api/asks give, A and B,
# and what mac-a's /api/machines gives, `found`. In shop, mac-a holds ABC-1,
# working, and mac-b ABC-5, working, and ABC-3, parked and asking; each
# machine's log has an old row of a card the other holds. ABC-7, in Backlog,
# both list and no machine holds; ABC-8, in Backlog, mac-b alone lists; and
# ABC-9, which mac-a lists, mac-c holds. mac-b's hand-offs of site could not
# be read. Beside mac-b, serving and sharing, found gives mac-c, whose page
# does not serve, and mac-d, whose ocnus shares 1, as one from before the
# relay read the log.
MERGE_CARDS_SAMPLE='
const holder = (machine) => ({ machine, released: false, at: "2026-12-08T10:00:00.000Z", step: "build" });
const live = (card, stand, word, mark, need, time, more = {}) => ({ card, status: "done", stand, running: true, parked: false, word, mark,
  need, for: time, agent: null, below: null, ...more });
const still = (card, stand, time) => ({ card, status: "done", stand, running: false, parked: false, word: null, mark: null, need: null,
  for: time, agent: null, below: null });
const A = {
  asks: { spaces: [{ space: "shop", questions: [] }] },
  log: { spaces: [{ space: "shop", cards: [live("ABC-1", "build", "Working", "working", 3, "4m"), still("ABC-5", "plan", "2d")] }] },
  cards: { spaces: [{ space: "shop", machine: "mac-a", statuses: [
    { name: "Backlog", type: "backlog", cards: [
      { space: "shop", id: "ABC-7", title: "Seven", holder: null }, { space: "shop", id: "ABC-9", title: "Nine", holder: holder("mac-c") }] },
    { name: "In Progress", type: "started", cards: [
      { space: "shop", id: "ABC-1", title: "One", holder: holder("mac-a") }, { space: "shop", id: "ABC-5", title: "Five", holder: holder("mac-b") },
      { space: "shop", id: "ABC-3", title: "Three", holder: holder("mac-b") }] }] }] } };
const B = {
  asks: { spaces: [{ space: "shop", questions: [{ id: "3", space: "shop", card: "ABC-3", kind: "choice", step: "review", seconds: 40,
    text: "Which?", options: ["a", "b"], running: false, parked: true }] }] },
  log: { spaces: [
    { space: "shop", cards: [
      live("ABC-3", "review", "Asking", "needs-human", 1, "3m", { status: "needs-human", running: false, parked: true }),
      live("ABC-5", "build", "Working", "working", 3, "12m"), still("ABC-1", "review", "1d")] },
    { space: "site", error: "could not read the hand-offs" }] },
  cards: { spaces: [{ space: "shop", machine: "mac-b", statuses: [
    { name: "Backlog", type: "backlog", cards: [
      { space: "shop", id: "ABC-7", title: "Seven", holder: null }, { space: "shop", id: "ABC-8", title: "Eight", holder: null }] },
    { name: "In Progress", type: "started", cards: [
      { space: "shop", id: "ABC-5", title: "Five", holder: holder("mac-b") }, { space: "shop", id: "ABC-3", title: "Three", holder: holder("mac-b") },
      { space: "shop", id: "ABC-1", title: "One", holder: holder("mac-a") }] }] }] } };
const at = (m) => `https://${m}.example.ts.net/`;
const found = { machines: [
  { machine: "mac-b", url: at("mac-b"), serving: true, shares: 2 }, { machine: "mac-c", url: at("mac-c"), serving: false, shares: 0 },
  { machine: "mac-d", url: at("mac-d"), serving: true, shares: 1 }] };
const rowsOf = (spaces) => spaces.map((s) => `${s.space}: ${s.rows.map((r) => `${r.machine ?? "-"}/${r.id}:${actsOf(r).join("+") || "-"}`).join(" ")}`)
  .join(" | ");
'

# Every machine's cards under each space's name (view.js's merged,
# cardsBySpace and cardList), as mac-a's page draws them: shop's cards of
# both machines under one heading, mac-a's and mac-b's running and parked
# cards in the card list's order, each naming the machine that holds it, a
# card each machine's log has but the other holds once, as its holder's,
# with its holder's log row. mac-b's rows offer what the card list offers
# them, ABC-3, parked, its Resume, carrying mac-b. ABC-7, which both list and no machine holds, shows once,
# naming no machine, with a Start that asks which machine to start it on,
# and lists both machines; ABC-8, which mac-b alone lists, shows with such a
# Start too; and ABC-9, which mac-c holds, has no
# row. mac-b's space that could not be read names mac-b. The machines not
# read have a line each at the top of the cards: mac-c out of reach, and
# mac-d, which shares 1, saying to update ocnus on it, with none of its
# cards; and while mac-a's own server shares 1, as one from before the relay
# read the log, the page reads no machine, and mac-b's line says to restart
# ocnus web on mac-a. A read of mac-b that found it out of reach leaves out
# every mac-b row for its line. With mac-a alone, the cards are as they were,
# naming no machine.
case_web_page_merges_every_machines_cards() {
  local out
  out=$(view_order_js "$MERGE_CARDS_SAMPLE"'
    const r = readable(found, "mac-a");
    console.log(SHARES, JSON.stringify(r.read));
    const away = awayOf(A.cards, "mac-a");
    const m = merged([{ machine: "mac-a", ...A }, { machine: "mac-b", ...B }], "mac-a");
    const spaces = cardsBySpace(m.log, m.cards, order, m.away, m.asks);
    console.log(rowsOf(spaces));
    const html = cardList(spaces, new Map(), away, null, [...r.off, ...m.off]);
    const li = (id) => (html.split("<li>").find((p) => p.includes(`data-card="${id}"`)) ?? "").split("</li>")[0];
    console.log(li("ABC-5"));
    console.log(li("ABC-3").includes("<span class=\"agent\">parked</span>"), li("ABC-1").includes(">4m<"),
      ["ABC-1", "ABC-5"].map((id) => html.split(`data-card="${id}"`).length - 1).join(" "));
    console.log((li("ABC-3").match(/<button type="button" class="answer"[^>]*>/g) ?? []).join(" "), html.split("data-act=").length - 1);
    console.log(li("ABC-7"));
    console.log(JSON.stringify(spaces[0].rows.filter((r) => r.listed).map((r) => [r.id, r.listed])));
    console.log(html.split("\n").slice(0, 2).join("\n"));
    console.log(html.split("\n")[3]);
    const own1 = readable(found, "mac-a", 1);
    console.log(JSON.stringify(own1.read), own1.off.find((o) => o.machine === "mac-b")?.error);
    const outOf = merged([{ machine: "mac-a", ...A }, { machine: "mac-b", log: null, cards: null, asks: null,
      error: "mac-b is out of reach: its page refused the connection.", reach: false }], "mac-a");
    const outSpaces = cardsBySpace(outOf.log, outOf.cards, order, outOf.away, outOf.asks);
    console.log(rowsOf(outSpaces), "|", cardList(outSpaces, new Map(), away, null, outOf.off).split("\n")[0]);
    const alone = merged([{ machine: "mac-a", ...A }], "mac-a");
    const aloneHtml = cardList(cardsBySpace(alone.log, alone.cards, order, alone.away, alone.asks), new Map(), away);
    console.log(aloneHtml === cardList(cardsBySpace(A.log, A.cards, order, away, A.asks), new Map(), away), aloneHtml.includes("machine"));') ||
    { fail "$out"; return; }
  [ "$(sed -n 1p <<< "$out")" = '2 ["mac-b"]' ] || fail "the page does not read mac-b alone, the one machine serving and sharing 2: $out"
  [ "$(sed -n 2p <<< "$out")" = 'shop: mac-b/ABC-3:resume mac-a/ABC-1:- mac-b/ABC-5:- -/ABC-8:start -/ABC-7:start | site: ' ] ||
    fail "shop does not hold both machines' cards in the card list's order, each from the machine that holds it, with Resume for ABC-3 and Start for ABC-7 and ABC-8 alone: $(sed -n 2p <<< "$out")"
  [ "$(sed -n 3p <<< "$out")" = '<button type="button" class="card-row" data-space="shop" data-card="ABC-5" data-machine="mac-b"><span class="card-name"><span class="machine">mac-b</span> <span class="id">ABC-5</span> <span class="title">Five</span></span><span class="line"><span class="stand">build</span> <span class="word working">Working</span> <span class="for">12m</span></span></button>' ] ||
    fail "mac-b's card that mac-a lists does not show as mac-b's, naming mac-b, with mac-b's log row: $(sed -n 3p <<< "$out")"
  [ "$(sed -n 4p <<< "$out")" = 'true true 1 1' ] ||
    fail "a card shows more than once, or not with the log row and questions of the machine that holds it: $(sed -n 4p <<< "$out")"
  [ "$(sed -n 5p <<< "$out")" = '<button type="button" class="answer" data-act="resume" data-space="shop" data-card="ABC-3" data-machine="mac-b"> 3' ] ||
    fail "mac-b's parked ABC-3 does not offer Resume carrying mac-b, or another row than ABC-7 and ABC-8 offers more: $(sed -n 5p <<< "$out")"
  [ "$(sed -n 6p <<< "$out")" = '<button type="button" class="card-row" data-space="shop" data-card="ABC-7"><span class="card-name"><span class="id">ABC-7</span> <span class="title">Seven</span></span><span class="line"><span class="word">Backlog</span></span></button><div class="acts"><div class="buttons"><button type="button" class="answer" data-act="start" data-space="shop" data-card="ABC-7" data-pick="">Start</button></div></div>' ] ||
    fail "the card no machine holds does not show once, naming no machine, with a Start that asks which machine: $(sed -n 6p <<< "$out")"
  [ "$(sed -n 7p <<< "$out")" = '[["ABC-8",[{"machine":"mac-b","space":"shop"}]],["ABC-7",[{"machine":"mac-a","space":"shop"},{"machine":"mac-b","space":"shop"}]]]' ] ||
    fail "a card no machine holds does not list the machines that list it, the page's own first: $(sed -n 7p <<< "$out")"
  [ "$(sed -n 8,9p <<< "$out")" = "<p class=\"unread away\" data-machine=\"mac-c\">mac-c is out of reach: its page is not serving.</p>
<p class=\"unread\" data-machine=\"mac-d\">mac-d&#39;s ocnus is too old to share its questions and cards with this page: update ocnus on mac-d and restart its ocnus web to see them here.</p>" ] ||
    fail "the machines not read do not each have a line at the top of the cards: $(sed -n 8,9p <<< "$out")"
  [ "$(sed -n 10p <<< "$out")" = '<section class="space-cards"><h3 class="space-name">site</h3><p class="error"><span class="machine">mac-b</span> could not read the hand-offs</p></section>' ] ||
    fail "mac-b's space whose hand-offs could not be read does not name mac-b: $(sed -n 10p <<< "$out")"
  [ "$(sed -n 11p <<< "$out")" = "[] Could not read mac-b's questions and cards: this page's server was started before ocnus update, so restart ocnus web on mac-a to see them here." ] ||
    fail "while mac-a's server shares 1, the page reads a machine, or mac-b's line does not say to restart ocnus web on mac-a: $(sed -n 11p <<< "$out")"
  [ "$(sed -n 12p <<< "$out")" = 'shop: mac-a/ABC-1:- -/ABC-7:start | <p class="unread away" data-machine="mac-b">mac-b is out of reach: its page refused the connection.</p>' ] ||
    fail "a read that found mac-b out of reach does not leave out every mac-b row for its line: $(sed -n 12p <<< "$out")"
  [ "$(sed -n 13p <<< "$out")" = 'true false' ] || fail "with mac-a alone, the cards are not as they were, or name a machine: $(sed -n 13p <<< "$out")"
}

# The pick of the machine to start a card no machine holds on (view.js's
# pickOf), as mac-a's page draws it from mac-a's and mac-b's merged cards,
# with ABC-6 in Backlog too, which mac-a lists under shop and mac-b under
# store. ABC-7, in Backlog, which both list and neither holds, has a Start
# with data-pick and no machine. Its pick, open, takes the Start's place,
# and offers mac-a, then mac-b, each with shop, the space it lists it under,
# then Cancel. ABC-6's offers mac-a with shop and mac-b with store, each
# carrying the row's key, shop/ABC-6, and ABC-8's, which mac-b alone lists,
# offers mac-b alone. While mac-b's start of ABC-7 runs, its button reads
# Starting…, and no button takes a tap. With mac-a alone, ABC-7's Start
# carries no data-pick, and starts at once.
case_web_page_offers_the_machines_a_card_can_start_on() {
  local out
  out=$(view_order_js "$MERGE_CARDS_SAMPLE"'
    const A2 = { ...A, cards: { spaces: [{ ...A.cards.spaces[0], statuses: A.cards.spaces[0].statuses.map((st) => (st.type === "backlog"
      ? { ...st, cards: [...st.cards, { space: "shop", id: "ABC-6", title: "Six", holder: null }] } : st)) }] } };
    const B2 = { ...B, cards: { spaces: [...B.cards.spaces, { space: "store", machine: "mac-b", statuses: [{ name: "Backlog", type: "backlog",
      cards: [{ space: "store", id: "ABC-6", title: "Six", holder: null }] }] }] } };
    const away = awayOf(A2.cards, "mac-a");
    const m = merged([{ machine: "mac-a", ...A2 }, { machine: "mac-b", ...B2 }], "mac-a");
    const spaces = cardsBySpace(m.log, m.cards, order, m.away, m.asks);
    const acts = (html, id) => ((html.split("<li>").find((p) => p.includes(`data-card="${id}"`)) ?? "").split("</li>")[0]
      .match(/<div class="acts">.*<\/div>/) ?? ["none"])[0];
    console.log(acts(cardList(spaces, new Map(), away), "ABC-7"));
    console.log(acts(cardList(spaces, new Map(), away, null, [], "shop/ABC-7"), "ABC-7"));
    console.log(acts(cardList(spaces, new Map(), away, null, [], "shop/ABC-6"), "ABC-6"));
    console.log(acts(cardList(spaces, new Map(), away, null, [], "shop/ABC-8"), "ABC-8"));
    const running = new Map([["shop/ABC-7", { act: "start", state: "running", machine: "mac-b" }]]);
    console.log(acts(cardList(spaces, running, away, null, [], "shop/ABC-7"), "ABC-7"));
    const alone = merged([{ machine: "mac-a", ...A2 }], "mac-a");
    console.log(acts(cardList(cardsBySpace(alone.log, alone.cards, order, alone.away, alone.asks), new Map(), away, null, [], "shop/ABC-7"), "ABC-7"));') ||
    { fail "$out"; return; }
  [ "$(sed -n 1p <<< "$out")" = '<div class="acts"><div class="buttons"><button type="button" class="answer" data-act="start" data-space="shop" data-card="ABC-7" data-pick="">Start</button></div></div>' ] ||
    fail "the Start of a card both machines list and neither holds does not carry data-pick, with no machine: $(sed -n 1p <<< "$out")"
  [ "$(sed -n 2p <<< "$out")" = '<div class="acts"><div class="pick"><p class="picking">Start ABC-7 on:</p><div class="buttons"><button type="button" class="answer" data-act="start" data-space="shop" data-card="ABC-7" data-machine="mac-a" data-key="shop/ABC-7">mac-a</button><button type="button" class="answer" data-act="start" data-space="shop" data-card="ABC-7" data-machine="mac-b" data-key="shop/ABC-7">mac-b</button><button type="button" class="answer" data-unpick="">Cancel</button></div></div></div>' ] ||
    fail "the pick of ABC-7 does not offer mac-a, then mac-b, each with shop, then Cancel, in place of the Start: $(sed -n 2p <<< "$out")"
  [ "$(sed -n 3p <<< "$out")" = '<div class="acts"><div class="pick"><p class="picking">Start ABC-6 on:</p><div class="buttons"><button type="button" class="answer" data-act="start" data-space="shop" data-card="ABC-6" data-machine="mac-a" data-key="shop/ABC-6">mac-a</button><button type="button" class="answer" data-act="start" data-space="store" data-card="ABC-6" data-machine="mac-b" data-key="shop/ABC-6">mac-b</button><button type="button" class="answer" data-unpick="">Cancel</button></div></div></div>' ] ||
    fail "the pick of ABC-6 does not offer each machine with the space it lists it under, and the row'\''s key: $(sed -n 3p <<< "$out")"
  [ "$(sed -n 4p <<< "$out")" = '<div class="acts"><div class="pick"><p class="picking">Start ABC-8 on:</p><div class="buttons"><button type="button" class="answer" data-act="start" data-space="shop" data-card="ABC-8" data-machine="mac-b" data-key="shop/ABC-8">mac-b</button><button type="button" class="answer" data-unpick="">Cancel</button></div></div></div>' ] ||
    fail "the pick of ABC-8, which mac-b alone lists, does not offer mac-b alone: $(sed -n 4p <<< "$out")"
  [ "$(sed -n 5p <<< "$out")" = '<div class="acts"><div class="pick"><p class="picking">Start ABC-7 on:</p><div class="buttons"><button type="button" class="answer" data-act="start" data-space="shop" data-card="ABC-7" data-machine="mac-a" data-key="shop/ABC-7" disabled>mac-a</button><button type="button" class="answer going" data-act="start" data-space="shop" data-card="ABC-7" data-machine="mac-b" data-key="shop/ABC-7" disabled>Starting…</button><button type="button" class="answer" data-unpick="" disabled>Cancel</button></div></div></div>' ] ||
    fail "while mac-b'\''s start of ABC-7 runs, its button does not read Starting…, or a button takes a tap: $(sed -n 5p <<< "$out")"
  [ "$(sed -n 6p <<< "$out")" = '<div class="acts"><div class="buttons"><button type="button" class="answer" data-act="start" data-space="shop" data-card="ABC-7">Start</button></div></div>' ] ||
    fail "with mac-a alone, ABC-7'\''s Start does not start it at once: $(sed -n 6p <<< "$out")"
}

# The page's app.js, run in node on a stand-in page and server, where
# /api/machines gives mac-b, serving and sharing. Loaded at the address of
# ABC-8, which no machine holds and mac-b alone lists, its view waits while
# mac-b's first reads are under way, the page showing again meanwhile, and
# then says so, and reads nothing of the card from mac-a's server. It reads /api/log, its own
# and mac-b's, with machine=mac-b, as soon as mac-b is read, and every 5
# seconds, and draws both machines' cards under shop, each row naming the
# machine that holds its card. A card that mac-b's next log moves to another
# step shows so once the 5-second timer runs, with no reload. Once
# /api/machines finds mac-b not serving, then serving again, a tap on ABC-7,
# which mac-a lists and no machine holds, reads its view at once, while
# mac-b's first reads are under way again. A tap on ABC-5 that carries no
# machine, as an address from before names none, where mac-b's row carries
# mac-b (case_web_page_opens_another_machines_card), opens the view that
# says mac-b holds the card, and a tap on ABC-8, which no machine holds and
# mac-b alone lists, the view that says so, and neither reads the card's
# view, its brief or its terminal from mac-a's server. Once mac-a lists ABC-8 too, its open view is read. Once a
# read finds mac-b out of reach, a tap on ABC-7, which mac-a lists and no
# machine holds, reads its view at once.
case_web_page_reads_every_machines_cards_every_5_seconds() {
  local out
  [ -n "$NODE" ] || { fail "there is no node on the PATH the tests started with, and it takes one to run app.js"; return; }
  page_code
  out=$("$NODE" --input-type=module -e "$MERGE_CARDS_SAMPLE"'
    import { pathToFileURL } from "node:url";
    const reads = [];
    let bLog = B.log;
    let aCards = A.cards;
    let bDown = false;
    let bServing = true;
    let release;
    let gate;
    const hold = () => { gate = new Promise((r) => { release = r; }); };
    hold();
    globalThis.fetch = async (path) => {
      reads.push(path);
      const mark = { "x-ocnus-relay": "mac-b", "x-ocnus-shares": "2" };
      const headers = { get: (h) => (path.endsWith("?machine=mac-b") ? mark[h.toLowerCase()] ?? null : null) };
      if (path.endsWith("?machine=mac-b")) await gate;
      if (bDown && path.endsWith("?machine=mac-b")) {
        return { ok: false, status: 504, headers, json: async () => ({ error: "mac-b is out of reach: its page refused the connection.", reach: false }) };
      }
      const body = path === "/api/machine" ? { machine: "mac-a", shares: 2 }
        : path === "/api/machines" ? { machines: [{ machine: "mac-b", url: at("mac-b"), serving: bServing, shares: bServing ? 2 : 0 }] }
          : path === "/api/asks" ? A.asks : path === "/api/cards" ? aCards : path === "/api/log" ? A.log
            : path === "/api/asks?machine=mac-b" ? B.asks : path === "/api/cards?machine=mac-b" ? B.cards
              : path === "/api/log?machine=mac-b" ? bLog : path.startsWith("/api/screen?") ? { text: null } : {};
      return { ok: true, status: 200, headers, json: async () => body };
    };
    const timers = [];
    globalThis.setTimeout = (f, ms) => { timers.push([f, ms]); return timers.length; };
    globalThis.clearTimeout = () => {};
    globalThis.HTMLTextAreaElement = class {};
    const on = {};
    const el = (id) => ({ textContent: "", className: "", innerHTML: "", hidden: false, setAttribute(n, v) { this[n] = String(v); }, scrollTop: 0, contains: () => false,
      querySelectorAll: () => [], addEventListener: (type, f) => { on[`${id} ${type}`] = f; } });
    const els = Object.fromEntries(["machine", "machines", "host", "heading", "status", "list", "cards", "cards-status", "card-list", "card", "side", "menu", "scrim", "pane"]
      .map((id) => [id, el(id)]));
    els.card.hidden = true;
    globalThis.document = { title: "ocnus: Needs you", getElementById: (id) => els[id], activeElement: null, visibilityState: "visible",
      addEventListener: (type, f) => { on[`document ${type}`] = f; } };
    globalThis.window = { addEventListener: () => {}, scrollTo: () => {} };
    globalThis.location = { hash: "#card/shop/ABC-8", pathname: "/", search: "" };
    globalThis.history = { state: null, pushState: (s) => { history.state = s; }, replaceState: () => {}, back: () => {} };
    const settle = async () => { for (let i = 0; i < 40; i++) await new Promise((r) => setImmediate(r)); };
    const timer = (name) => timers.filter(([f]) => f.name === name).at(-1);
    const rows = () => [...els["card-list"].innerHTML.matchAll(/<button type="button" class="card-row[^"]*" data-space="shop" data-card="([^"]+)"(?: data-machine="([^"]+)")?/g)]
      .map((x) => `${x[2] ?? "-"}/${x[1]}`).join(" ");
    const line = (id) => (els["card-list"].innerHTML.match(new RegExp(`data-card="${id}"[^>]*>.*?<span class="line">(.*?)</span></button>`)) ?? [])[1] ?? "none";
    const note = () => (els.card.innerHTML.match(/<p class="note away">(.*?)<\/p>/) ?? [])[1] ?? "none";
    let from = 0;
    let timed = 0;
    const viewed = () => [reads.slice(from).filter((p) => /^\/api\/(card|brief|screen)\?/.test(p)).join(" ") || "none",
      timers.slice(timed).some(([f]) => f.name === "readScreen")].join(" ");
    await import(pathToFileURL(process.argv[1]).href);
    await settle();
    on["document visibilitychange"]();
    await settle();
    const waiting = [note(), viewed()].join(" ");
    release();
    await settle();
    console.log(waiting, "|", els.card.hidden, note(), "|", viewed());
    const cards = { dataset: { back: "" } };
    cards.closest = () => cards;
    on["card click"]({ target: cards });
    await settle();
    console.log(["/api/log", "/api/log?machine=mac-b"].every((p) => reads.includes(p)), timer("readLog")[1] <= 5000);
    console.log(rows());
    bLog = { spaces: [{ ...B.log.spaces[0], cards: B.log.spaces[0].cards.map((c) => (c.card === "ABC-5" ? { ...c, stand: "review", for: "1s" } : c)) }] };
    const before = reads.filter((p) => p === "/api/log?machine=mac-b").length;
    await timer("readLog")[0]();
    await settle();
    console.log(reads.filter((p) => p === "/api/log?machine=mac-b").length - before, line("ABC-5"));
    bServing = false;
    await timer("readMachines")[0]();
    await settle();
    bServing = true;
    hold();
    await timer("readMachines")[0]();
    await settle();
    const seven = { dataset: { space: "shop", card: "ABC-7" } };
    seven.closest = () => seven;
    [from, timed] = [reads.length, timers.length];
    on["card-list click"]({ target: seven });
    await settle();
    console.log(viewed());
    release();
    await settle();
    for (const card of ["ABC-5", "ABC-8"]) {
      const b = { dataset: { space: "shop", card } };
      b.closest = () => b;
      [from, timed] = [reads.length, timers.length];
      on["card-list click"]({ target: b });
      await settle();
      console.log(els.card.hidden, note(), "|", viewed());
    }
    aCards = { spaces: [{ ...A.cards.spaces[0], statuses: A.cards.spaces[0].statuses.map((st) => (st.name === "Backlog"
      ? { ...st, cards: [...st.cards, { space: "shop", id: "ABC-8", title: "Eight", holder: null }] } : st)) }] };
    [from, timed] = [reads.length, timers.length];
    await timer("readTitles")[0]();
    await settle();
    console.log(note(), "|", viewed());
    bDown = true;
    await timer("readLog")[0]();
    await settle();
    [from, timed] = [reads.length, timers.length];
    on["card-list click"]({ target: seven });
    await settle();
    console.log(viewed());' "$TMP/page/app.js" 2>&1) ||
    { fail "app.js did not run: $out"; return; }
  [ "$(sed -n 1p <<< "$out")" = 'none none false | false No machine holds ABC-8, and only mac-b lists it, so this machine leaves it alone. | none false' ] ||
    fail "the page loaded at the address of a card mac-b alone lists does not wait for mac-b's reads and then say so, or reads its view from mac-a's server: $out"
  [ "$(sed -n 2p <<< "$out")" = 'true true' ] || fail "the page does not read its own and mac-b's log, or not every 5 seconds: $out"
  [ "$(sed -n 3p <<< "$out")" = 'mac-b/ABC-3 mac-a/ABC-1 mac-b/ABC-5 -/ABC-8 -/ABC-7' ] ||
    fail "the page does not draw both machines' cards under shop, each naming the machine that holds it: $out"
  [ "$(sed -n 4p <<< "$out")" = '1 <span class="stand">review</span> <span class="word working">Working</span> <span class="for">1s</span>' ] ||
    fail "a step mac-b's next log moves ABC-5 to does not show once the 5-second timer runs: $out"
  [ "$(sed -n 5p <<< "$out")" = '/api/card?space=shop&card=ABC-7 /api/brief?space=shop&card=ABC-7 /api/screen?space=shop&card=ABC-7 true' ] ||
    fail "while mac-b's first reads are under way again, a tap on ABC-7, which mac-a lists, does not read its view at once: $out"
  [ "$(sed -n 6p <<< "$out")" = 'false mac-b holds ABC-5 in Linear, so this machine leaves it alone. | none false' ] ||
    fail "a tap on mac-b's row does not open the view that says mac-b holds the card, or reads its view from mac-a's server: $out"
  [ "$(sed -n 7p <<< "$out")" = 'false No machine holds ABC-8, and only mac-b lists it, so this machine leaves it alone. | none false' ] ||
    fail "a tap on a card no machine holds that mac-b alone lists does not say so, or reads its view from mac-a's server: $out"
  [ "$(sed -n 8p <<< "$out")" = 'none | /api/card?space=shop&card=ABC-8 /api/brief?space=shop&card=ABC-8 /api/screen?space=shop&card=ABC-8 true' ] ||
    fail "once mac-a lists ABC-8 too, its open view is not read from mac-a's server: $out"
  [ "$(sed -n 9p <<< "$out")" = '/api/card?space=shop&card=ABC-7 /api/brief?space=shop&card=ABC-7 /api/screen?space=shop&card=ABC-7 true' ] ||
    fail "once a read finds mac-b out of reach, a tap on ABC-7, which mac-a lists, does not read its view at once: $out"
}

# The page's app.js, run in node on a stand-in page and server, where
# /api/machines gives mac-b, serving and sharing: mac-b's question ABC-3 has
# its buttons, carrying mac-b, and a tap on its answer posts it with
# "machine":"mac-b", then reads mac-b's questions again. Close under mac-b's
# row of ABC-5, which mac-b's log gives Close, carries mac-b, and a tap on it
# posts the close with "machine":"mac-b", then reads mac-b's log and cards
# again; it reads Closing… until that read of mac-b's log has ended, however
# soon the page's own log is read. An answer to mac-b's question ABC-5 that
# comes back 504 with "reach": false, as from a machine gone out of reach
# since, shows what was said, with the question's buttons back, once, in the
# question alone, though the page's own cards say mac-b holds ABC-5, and it
# goes once mac-b no longer lists the question. An answer to mac-b's
# question of ABC-9, which the page's own cards say mac-c holds, that mac-b
# refuses, saying so, shows what was said once, in the card's place at the
# top, and keeps it while mac-c holds the card. A close of ABC-5 that mac-b
# refuses shows what was said once, beside its row, and it goes once the row
# no longer offers Close. Start under mac-b's row of site/WEB-7, of a space
# only mac-b has, carries mac-b; once mac-b refuses it, saying mac-c has
# taken the card, and mac-b's next cards say so, the row is gone, and what
# was said shows under site's name, and stays.
case_web_page_acts_on_another_machines_card() {
  local out
  [ -n "$NODE" ] || { fail "there is no node on the PATH the tests started with, and it takes one to run app.js"; return; }
  page_code
  out=$("$NODE" --input-type=module -e "$MERGE_CARDS_SAMPLE"'
    import { pathToFileURL } from "node:url";
    const reads = [];
    const posts = [];
    const ask = (id, card) => ({ id, space: "shop", card, kind: "choice", step: "build", seconds: 20, text: `${card}?`, options: ["c", "d"] });
    let bAsks = { spaces: [{ space: "shop", questions: [...B.asks.spaces[0].questions, ask("4", "ABC-5"), ask("9", "ABC-9")] }] };
    const logOf = (close) => ({ spaces: [{ ...B.log.spaces[0], cards: B.log.spaces[0].cards.map((c) => (c.card === "ABC-5" ? { ...c, close } : c)) }] });
    let bLog = logOf(true);
    let closeFails = false;
    const site = (machine) => ({ space: "site", machine: "mac-b", statuses: [{ name: "Backlog", type: "backlog", cards: [
      { space: "site", id: "WEB-7", title: "Dark mode", holder: holder(machine) }] }] });
    let bCards = B.cards;
    let release = () => {};
    let gate = null;
    const fails = (status, error, more = {}) => ({ ok: false, status, headers: { get: () => null }, json: async () => ({ error, ...more }) });
    globalThis.fetch = async (path, init = {}) => {
      if (init.method === "POST") {
        posts.push(`${path} ${init.body}`);
        const { card } = JSON.parse(init.body);
        if (card === "ABC-5" && path === "/api/answer") {
          return fails(504, "mac-b is out of reach: its page refused the connection. Nothing was sent.", { reach: false });
        }
        if (card === "ABC-9") return fails(502, "ABC-9 is held by mac-c in Linear, so this machine leaves it alone.");
        if (closeFails && path === "/api/close") return fails(502, "ABC-5 has no session to close on mac-b.");
        if (card === "WEB-7") return fails(502, "WEB-7 is held by mac-c in Linear, so this machine leaves it alone.");
        return { ok: true, status: 200, headers: { get: () => null }, json: async () => ({ said: "Done." }) };
      }
      reads.push(path);
      const mark = { "x-ocnus-relay": "mac-b", "x-ocnus-shares": "2" };
      const headers = { get: (h) => (path.endsWith("?machine=mac-b") ? mark[h.toLowerCase()] ?? null : null) };
      if (gate && path === "/api/log?machine=mac-b") await gate;
      const body = path === "/api/machine" ? { machine: "mac-a", shares: 2 }
        : path === "/api/machines" ? { machines: [{ machine: "mac-b", url: at("mac-b"), serving: true, shares: 2 }] }
          : path === "/api/asks" ? A.asks : path === "/api/cards" ? A.cards : path === "/api/log" ? A.log
            : path === "/api/asks?machine=mac-b" ? bAsks : path === "/api/cards?machine=mac-b" ? bCards
              : path === "/api/log?machine=mac-b" ? bLog : {};
      return { ok: true, status: 200, headers, json: async () => body };
    };
    const timers = [];
    globalThis.setTimeout = (f, ms) => { timers.push([f, ms]); return timers.length; };
    globalThis.clearTimeout = () => {};
    globalThis.HTMLTextAreaElement = class {};
    const on = {};
    const el = (id) => ({ textContent: "", className: "", innerHTML: "", hidden: false, setAttribute(n, v) { this[n] = String(v); }, scrollTop: 0, contains: () => false,
      querySelectorAll: () => [], addEventListener: (type, f) => { on[`${id} ${type}`] = f; } });
    const els = Object.fromEntries(["machine", "machines", "host", "heading", "status", "list", "cards", "cards-status", "card-list", "card", "side", "menu", "scrim", "pane"]
      .map((id) => [id, el(id)]));
    globalThis.document = { title: "ocnus: Needs you", getElementById: (id) => els[id], activeElement: null, visibilityState: "visible",
      addEventListener: () => {} };
    globalThis.window = { addEventListener: () => {}, scrollTo: () => {} };
    globalThis.location = { hash: "", pathname: "/", search: "" };
    globalThis.history = { state: null, pushState: () => {}, replaceState: () => {}, back: () => {} };
    const settle = async () => { for (let i = 0; i < 40; i++) await new Promise((r) => setImmediate(r)); };
    const timer = (name) => timers.filter(([f]) => f.name === name).at(-1);
    const times = (html, words) => html.split(words).length - 1;
    const count = (p) => reads.filter((r) => r === p).length;
    const article = (card) => els.list.innerHTML.split("<article ").find((x) => x.includes(`data-card="${card}"`)) ?? "";
    const close = () => (els["card-list"].innerHTML.match(/<button type="button" class="answer[^"]*" data-act="close" data-space="shop" data-card="ABC-5"[^>]*>[^<]*<\/button>/) ?? ["none"])[0];
    const tap = (where, dataset) => {
      const b = { dataset };
      b.closest = () => b;
      on[`${where} click`]({ target: b });
    };
    await import(pathToFileURL(process.argv[1]).href);
    await settle();
    const a3 = article("ABC-3");
    console.log(a3.includes("data-machine=\"mac-b\""), a3.includes("data-answer=\"a\""), close());
    let before = count("/api/asks?machine=mac-b");
    tap("list", { space: "shop", card: "ABC-3", question: "3", machine: "mac-b", answer: "a", label: "a" });
    await settle();
    console.log(posts.at(-1), "|", count("/api/asks?machine=mac-b") - before, article("ABC-3").includes("Sent: a"));
    gate = new Promise((r) => { release = r; });
    before = [count("/api/log?machine=mac-b"), count("/api/cards?machine=mac-b")];
    tap("card-list", { act: "close", space: "shop", card: "ABC-5", machine: "mac-b" });
    await settle();
    console.log(posts.at(-1), "|", count("/api/log?machine=mac-b") - before[0], count("/api/cards?machine=mac-b") - before[1], close());
    gate = null;
    release();
    await settle();
    console.log(close());
    tap("list", { space: "shop", card: "ABC-5", question: "4", machine: "mac-b", answer: "c", label: "c" });
    await settle();
    const a5 = article("ABC-5");
    console.log(posts.at(-1), "|", (a5.match(/<p class="said">.*?<\/p>/) ?? ["none"])[0], a5.includes("data-answer=\"c\""));
    console.log(times(els.list.innerHTML, "mac-b is out of reach"), els.list.innerHTML.includes("said away"));
    tap("list", { space: "shop", card: "ABC-9", question: "9", machine: "mac-b", answer: "c", label: "c" });
    await settle();
    console.log(els.list.innerHTML.split("\n")[0], "|", times(els.list.innerHTML, "held by mac-c"), article("ABC-9").includes("data-answer=\"c\""));
    bAsks = { spaces: [{ space: "shop", questions: [...B.asks.spaces[0].questions, ask("9", "ABC-9")] }] };
    await timer("readTitles")[0]();
    await timer("readAsks")[0]();
    await settle();
    console.log(times(els.list.innerHTML, "mac-b is out of reach"), times(els.list.innerHTML, "held by mac-c"));
    closeFails = true;
    tap("card-list", { act: "close", space: "shop", card: "ABC-5", machine: "mac-b" });
    await settle();
    console.log(times(els["card-list"].innerHTML, "no session to close"), els["card-list"].innerHTML.includes("said away"), close());
    bLog = logOf(false);
    await timer("readLog")[0]();
    await timer("readTitles")[0]();
    await settle();
    console.log(times(els["card-list"].innerHTML, "no session to close"), close());
    bCards = { spaces: [...B.cards.spaces, site("mac-b")] };
    await timer("readTitles")[0]();
    await settle();
    console.log((els["card-list"].innerHTML.match(/<button type="button" class="answer[^"]*" data-act="start" data-space="site" data-card="WEB-7"[^>]*>/) ?? ["none"])[0]);
    tap("card-list", { act: "start", space: "site", card: "WEB-7", machine: "mac-b" });
    await settle();
    bCards = { spaces: [...B.cards.spaces, site("mac-c")] };
    await timer("readTitles")[0]();
    await timer("readLog")[0]();
    await settle();
    await timer("readTitles")[0]();
    await settle();
    const cardsHtml = els["card-list"].innerHTML;
    console.log(posts.at(-1), "|", (cardsHtml.match(/<p class="said away">.*?<\/p>/) ?? ["none"])[0], times(cardsHtml, "held by mac-c"),
      cardsHtml.includes("data-card=\"WEB-7\" data-machine"));' "$TMP/page/app.js" 2>&1) ||
    { fail "app.js did not run: $out"; return; }
  [ "$(sed -n 1p <<< "$out")" = 'true true <button type="button" class="answer" data-act="close" data-space="shop" data-card="ABC-5" data-machine="mac-b">Close</button>' ] ||
    fail "mac-b's question has no buttons carrying mac-b, or mac-b's row of ABC-5 no Close carrying mac-b: $out"
  [ "$(sed -n 2p <<< "$out")" = '/api/answer {"space":"shop","card":"ABC-3","question":"3","answer":"a","machine":"mac-b"} | 1 true' ] ||
    fail "a tap on mac-b's answer does not post it with mac-b, or does not read mac-b's questions again: $out"
  [ "$(sed -n 3p <<< "$out")" = '/api/close {"space":"shop","card":"ABC-5","machine":"mac-b"} | 1 1 <button type="button" class="answer going" data-act="close" data-space="shop" data-card="ABC-5" data-machine="mac-b" disabled>Closing…</button>' ] ||
    fail "a tap on Close under mac-b's row does not post it with mac-b, read mac-b's log and cards again, or hold Closing… while mac-b's log is read: $out"
  [ "$(sed -n 4p <<< "$out")" = '<button type="button" class="answer" data-act="close" data-space="shop" data-card="ABC-5" data-machine="mac-b">Close</button>' ] ||
    fail "Close does not come back once mac-b's log has been read again: $out"
  [ "$(sed -n 5p <<< "$out")" = '/api/answer {"space":"shop","card":"ABC-5","question":"4","answer":"c","machine":"mac-b"} | <p class="said">mac-b is out of reach: its page refused the connection. Nothing was sent.</p> true' ] ||
    fail "an answer to mac-b gone out of reach does not say so, with the question's buttons back: $out"
  [ "$(sed -n 6p <<< "$out")" = '1 false' ] ||
    fail "what was said of an answer to mac-b's card does not show once, in the question alone: $out"
  [ "$(sed -n 7p <<< "$out")" = '<p class="said away"><span class="space">shop</span> <span class="card">ABC-9</span> ABC-9 is held by mac-c in Linear, so this machine leaves it alone.</p> | 1 true' ] ||
    fail "what mac-b said of an answer to a card mac-c holds does not show once, in the card's place at the top: $out"
  [ "$(sed -n 8p <<< "$out")" = '0 1' ] ||
    fail "what was said of an answer to mac-b's card does not go once mac-b no longer lists the question, or what was said of mac-c's card does not stay: $out"
  [ "$(sed -n 9p <<< "$out")" = '1 false <button type="button" class="answer" data-act="close" data-space="shop" data-card="ABC-5" data-machine="mac-b">Close</button>' ] ||
    fail "what mac-b said of a close it refused does not show once, beside its row, with Close back: $out"
  [ "$(sed -n 10p <<< "$out")" = '0 none' ] ||
    fail "what mac-b said of a close it refused does not go once the row no longer offers Close: $out"
  [ "$(sed -n 11p <<< "$out")" = '<button type="button" class="answer" data-act="start" data-space="site" data-card="WEB-7" data-machine="mac-b">' ] ||
    fail "mac-b's row of a card of a space only mac-b has does not offer Start carrying mac-b: $out"
  [ "$(sed -n 12p <<< "$out")" = '/api/start {"space":"site","card":"WEB-7","machine":"mac-b"} | <p class="said away"><span class="id">WEB-7</span> WEB-7 is held by mac-c in Linear, so this machine leaves it alone.</p> 1 false' ] ||
    fail "what mac-b said of a start of a card mac-c took, in a space only mac-b has, does not stay under the space's name once the row is gone: $out"
}

# mac-a's page, reading mac-b, run in node: a tap on mac-b's row of ABC-5,
# which carries mac-b, puts #card/mac-b/shop/ABC-5 in the page's history and
# reads ABC-5's text, log and events and its brief with machine=mac-b, which
# the page's server relays to mac-b, and never its terminal, from either
# server. Its view shows what mac-b gave, its brief and its text from
# Linear, names mac-b in its head, and says that its terminal and the box
# that messages its agent show on mac-b's own page, with neither in it.
# Refresh asks for a new brief with machine=mac-b, refresh=1 and the card
# again, and the browser's back goes to the list. The page opened at
# #card/mac-b/shop/ABC-5 reads and shows the same, and at the address of a
# machine it does not read, mac-z, of ABC-7, which no machine holds, it says
# so and reads nothing of the card. Under a page's server started before
# ocnus update, which relays the questions, the cards and the log with the
# same shares but refuses a card's view and its brief for mac-b with 400 and
# no mark, the view says to restart ocnus web on mac-a, in place of what the
# server said.
case_web_page_opens_another_machines_card() {
  local out code
  [ -n "$NODE" ] || { fail "there is no node on the PATH the tests started with, and it takes one to run app.js"; return; }
  page_code
  code="$MERGE_CARDS_SAMPLE$CARD_SAMPLE"'
    import { pathToFileURL } from "node:url";
    const reads = [];
    globalThis.fetch = async (path) => {
      reads.push(path);
      const fromB = /[?&]machine=mac-b(&|$)/.test(path);
      const refused = process.argv[3] === "old" && fromB && /^\/api\/(card|brief)\?/.test(path);
      const mark = { "x-ocnus-relay": "mac-b", "x-ocnus-shares": "2" };
      const headers = { get: (h) => (fromB && !refused ? mark[h.toLowerCase()] ?? null : null) };
      if (refused) {
        return { ok: false, status: 400, headers,
          json: async () => ({ error: "only GET /api/asks, /api/cards and /api/log are read for another machine, so GET /api/card for mac-b is refused." }) };
      }
      const body = path === "/api/machine" ? { machine: "mac-a", shares: 2 }
        : path === "/api/machines" ? { machines: [{ machine: "mac-b", url: at("mac-b"), serving: true, shares: 2 }] }
          : path === "/api/asks" ? A.asks : path === "/api/cards" ? A.cards : path === "/api/log" ? A.log
            : path === "/api/asks?machine=mac-b" ? B.asks : path === "/api/cards?machine=mac-b" ? B.cards
              : path === "/api/log?machine=mac-b" ? B.log
                : fromB && path.startsWith("/api/card?") ? card : fromB && path.startsWith("/api/brief?") ? brief : {};
      return { ok: true, status: 200, headers, json: async () => body };
    };
    const timers = [];
    globalThis.setTimeout = (f, ms) => { timers.push([f, ms]); return timers.length; };
    globalThis.clearTimeout = () => {};
    globalThis.HTMLTextAreaElement = class {};
    const on = {};
    const el = (id) => ({ textContent: "", className: "", innerHTML: "", hidden: false, setAttribute(n, v) { this[n] = String(v); }, scrollTop: 0, contains: () => false,
      querySelectorAll: () => [], addEventListener: (type, f) => { on[`${id} ${type}`] = f; } });
    const els = Object.fromEntries(["machine", "machines", "host", "heading", "status", "list", "cards", "cards-status", "card-list", "card", "side", "menu", "scrim", "pane"]
      .map((id) => [id, el(id)]));
    els.card.hidden = true;
    globalThis.document = { title: "ocnus: Needs you", getElementById: (id) => els[id], activeElement: null, visibilityState: "visible",
      addEventListener: (type, f) => { on[`document ${type}`] = f; } };
    const winOn = {};
    globalThis.window = { addEventListener: (type, f) => { winOn[type] = f; }, scrollTo: () => {} };
    globalThis.location = { hash: process.argv[2], pathname: "/", search: "" };
    const pushed = [];
    globalThis.history = { state: null,
      pushState: (s, _t, url) => { pushed.push(url); history.state = s; location.hash = url; },
      replaceState: (s, _t, url) => { history.state = s; location.hash = String(url).startsWith("#") ? url : ""; },
      back: () => { history.state = null; location.hash = ""; winOn.popstate({}); } };
    const settle = async () => { for (let i = 0; i < 40; i++) await new Promise((r) => setImmediate(r)); };
    const click = async (id, data) => {
      const b = { dataset: data };
      b.closest = () => b;
      on[`${id} click`]({ target: b });
      await settle();
    };
    let from = 0;
    let timed = 0;
    const mark = () => { [from, timed] = [reads.length, timers.length]; };
    const viewed = () => [reads.slice(from).filter((p) => /^\/api\/(card|brief|screen)\?/.test(p)).sort().join(" ") || "none",
      timers.slice(timed).some(([f]) => f.name === "readScreen")].join(" ");
    const view = () => els.card.innerHTML;
    const shows = () => [view().includes("<span class=\"machine\">mac-b</span> <span class=\"space\">shop</span>"),
      ["Running the tests.", "Line one", "Looks &#60;good&#62;", "Fetch origin"].every((t) => view().includes(t)),
      (view().match(/<p class="note elsewhere">(.*?)<\/p>/) ?? [])[1] ?? "none",
      view().includes("screen-text") || view().includes("tell-text")].join(" | ");
    const note = () => (view().match(/<p class="note away">(.*?)<\/p>/) ?? [])[1] ?? "none";
    await import(pathToFileURL(process.argv[1]).href);
    await settle();
    if (process.argv[2] === "") {
      mark();
      await click("card-list", { space: "shop", card: "ABC-5", machine: "mac-b" });
      console.log(pushed.join(" "), els.card.hidden, "|", viewed());
      console.log(shows());
      mark();
      await click("card", { refresh: "" });
      console.log(viewed());
      mark();
      await click("card", { back: "" });
      console.log(els.card.hidden, els.list.hidden, location.hash === "", viewed());
    } else if (process.argv[3] === "old") {
      const said = [...view().matchAll(/restart ocnus web on mac-a to see it here\./g)].length;
      console.log(viewed(), "|", said, view().includes("only GET /api/asks"));
    } else {
      console.log(els.card.hidden, "|", viewed());
      console.log(shows(), "|", note());
    }'
  out=$("$NODE" --input-type=module -e "$code" "$TMP/page/app.js" "" 2>&1) || { fail "app.js did not run: $out"; return; }
  [ "$(sed -n 1p <<< "$out")" = '#card/mac-b/shop/ABC-5 false | /api/brief?space=shop&card=ABC-5&machine=mac-b /api/card?space=shop&card=ABC-5&machine=mac-b false' ] ||
    fail "a tap on mac-b's row does not open its view at its address with mac-b, read from mac-b, or reads its terminal: $out"
  [ "$(sed -n 2p <<< "$out")" = "true | true | Its terminal, the box that messages its agent and Retry show on mac-b's own page. | false" ] ||
    fail "the view of mac-b's card does not name mac-b and show what mac-b gave, or does not say its terminal and box are on mac-b's page: $out"
  [ "$(sed -n 3p <<< "$out")" = '/api/brief?space=shop&card=ABC-5&machine=mac-b&refresh=1 /api/card?space=shop&card=ABC-5&machine=mac-b false' ] ||
    fail "Refresh does not ask mac-b for a new brief and the card again: $out"
  [ "$(sed -n 4p <<< "$out")" = 'true false true none false' ] || fail "the browser's back does not go to the list from mac-b's card: $out"
  out=$("$NODE" --input-type=module -e "$code" "$TMP/page/app.js" '#card/mac-b/shop/ABC-5' 2>&1) || { fail "app.js did not run: $out"; return; }
  [ "$(sed -n 1p <<< "$out")" = 'false | /api/brief?space=shop&card=ABC-5&machine=mac-b /api/card?space=shop&card=ABC-5&machine=mac-b false' ] ||
    fail "the page opened at #card/mac-b/shop/ABC-5 does not read its view from mac-b, or reads its terminal: $out"
  [ "$(sed -n 2p <<< "$out")" = "true | true | Its terminal, the box that messages its agent and Retry show on mac-b's own page. | false | none" ] ||
    fail "the page opened at #card/mac-b/shop/ABC-5 does not show mac-b's view of it: $out"
  out=$("$NODE" --input-type=module -e "$code" "$TMP/page/app.js" '#card/mac-z/shop/ABC-7' 2>&1) || { fail "app.js did not run: $out"; return; }
  [ "$(sed -n 1p <<< "$out")" = 'false | none false' ] || fail "the page opened at the address of a machine it does not read reads the card: $out"
  [ "$(sed -n 2p <<< "$out")" = "false | false | none | false | This page does not read mac-z, so ABC-7&#39;s view shows on mac-z&#39;s own page." ] ||
    fail "the page opened at the address of a machine it does not read does not say so: $out"
  out=$("$NODE" --input-type=module -e "$code" "$TMP/page/app.js" '#card/mac-b/shop/ABC-5' old 2>&1) || { fail "app.js did not run: $out"; return; }
  [ "$out" = '/api/brief?space=shop&card=ABC-5&machine=mac-b /api/card?space=shop&card=ABC-5&machine=mac-b false | 3 false' ] ||
    fail "under a server from before ocnus update that refuses mac-b's card, the view does not say to restart ocnus web on mac-a: $out"
}

# The page's app.js, run in node on a stand-in page and server, where
# /api/machines gives mac-b, serving and sharing, and ABC-6, in Backlog,
# which no machine holds, mac-a lists under shop and mac-b under store. A
# tap on ABC-6's Start opens its pick and posts nothing, and Cancel closes
# it. A tap on mac-b's button posts /api/start with "machine":"mac-b" and
# store, mac-b's space; while it runs, the pick shows mac-b's button
# Starting…, and once it has ended the pick is closed, and the row's Start
# reads Starting… until mac-b's log has been read again. Once mac-b's cards
# and log give ABC-6 as mac-b's, the card shows as mac-b's, under store,
# with no pick and no Start.
case_web_page_asks_which_machine_starts_a_card() {
  local out
  [ -n "$NODE" ] || { fail "there is no node on the PATH the tests started with, and it takes one to run app.js"; return; }
  page_code
  out=$("$NODE" --input-type=module -e "$MERGE_CARDS_SAMPLE"'
    import { pathToFileURL } from "node:url";
    const posts = [];
    const six = (space, machine) => ({ space, id: "ABC-6", title: "Six", holder: machine ? holder(machine) : null });
    const backlog = (cards, more) => ({ ...cards, spaces: cards.spaces.map((p, i) => (i ? p : { ...p, statuses: p.statuses.map((st) =>
      (st.type === "backlog" ? { ...st, cards: [...st.cards, ...more] } : st)) })) });
    let aCards = backlog(A.cards, [six("shop", null)]);
    const store = (machine) => ({ space: "store", machine: "mac-b", statuses: [{ name: machine ? "In Progress" : "Backlog",
      type: machine ? "started" : "backlog", cards: [six("store", machine)] }] });
    let bCards = { spaces: [...B.cards.spaces, store(null)] };
    let bLog = B.log;
    let postGate = null;
    globalThis.fetch = async (path, init = {}) => {
      if (init.method === "POST") {
        posts.push(`${path} ${init.body}`);
        if (postGate) await postGate;
        return { ok: true, status: 200, headers: { get: () => null }, json: async () => ({ said: "Done." }) };
      }
      const mark = { "x-ocnus-relay": "mac-b", "x-ocnus-shares": "2" };
      const headers = { get: (h) => (path.endsWith("?machine=mac-b") ? mark[h.toLowerCase()] ?? null : null) };
      const body = path === "/api/machine" ? { machine: "mac-a", shares: 2 }
        : path === "/api/machines" ? { machines: [{ machine: "mac-b", url: at("mac-b"), serving: true, shares: 2 }] }
          : path === "/api/asks" ? A.asks : path === "/api/cards" ? aCards : path === "/api/log" ? A.log
            : path === "/api/asks?machine=mac-b" ? B.asks : path === "/api/cards?machine=mac-b" ? bCards
              : path === "/api/log?machine=mac-b" ? bLog : {};
      return { ok: true, status: 200, headers, json: async () => body };
    };
    const timers = [];
    globalThis.setTimeout = (f, ms) => { timers.push([f, ms]); return timers.length; };
    globalThis.clearTimeout = () => {};
    globalThis.HTMLTextAreaElement = class {};
    const on = {};
    const el = (id) => ({ textContent: "", className: "", innerHTML: "", hidden: false, setAttribute(n, v) { this[n] = String(v); }, scrollTop: 0, contains: () => false,
      querySelectorAll: () => [], addEventListener: (type, f) => { on[`${id} ${type}`] = f; } });
    const els = Object.fromEntries(["machine", "machines", "host", "heading", "status", "list", "cards", "cards-status", "card-list", "card", "side", "menu", "scrim", "pane"]
      .map((id) => [id, el(id)]));
    globalThis.document = { title: "ocnus: Needs you", getElementById: (id) => els[id], activeElement: null, visibilityState: "visible",
      addEventListener: () => {} };
    globalThis.window = { addEventListener: () => {}, scrollTo: () => {} };
    globalThis.location = { hash: "", pathname: "/", search: "" };
    globalThis.history = { state: null, pushState: () => {}, replaceState: () => {}, back: () => {} };
    const settle = async () => { for (let i = 0; i < 40; i++) await new Promise((r) => setImmediate(r)); };
    const timer = (name) => timers.filter(([f]) => f.name === name).at(-1);
    const row = () => (els["card-list"].innerHTML.split("<li>").find((p) => p.includes("data-card=\"ABC-6\"")) ?? "none").split("</li>")[0];
    const acts = () => (row().match(/<div class="acts">.*<\/div>/) ?? ["none"])[0];
    const tap = (dataset) => {
      const b = { dataset };
      b.closest = () => b;
      on["card-list click"]({ target: b });
    };
    await import(pathToFileURL(process.argv[1]).href);
    await settle();
    console.log(acts());
    tap({ act: "start", space: "shop", card: "ABC-6", pick: "" });
    await settle();
    console.log(posts.length, acts().includes("<p class=\"picking\">Start ABC-6 on:</p>"));
    tap({ unpick: "" });
    await settle();
    console.log(posts.length, acts().includes("class=\"pick\""), acts().includes("data-pick=\"\""));
    tap({ act: "start", space: "shop", card: "ABC-6", pick: "" });
    await settle();
    let release = () => {};
    postGate = new Promise((r) => { release = r; });
    tap({ act: "start", space: "store", card: "ABC-6", machine: "mac-b", key: "shop/ABC-6" });
    await settle();
    console.log(posts.at(-1), "|", (acts().match(/<button[^>]*data-machine="mac-b"[^>]*>[^<]*<\/button>/) ?? ["none"])[0]);
    postGate = null;
    release();
    await settle();
    console.log(acts());
    console.log(acts().includes("class=\"pick\""), acts().includes(">Start<"));
    aCards = backlog(A.cards, [six("shop", "mac-b")]);
    bCards = { spaces: [...B.cards.spaces, store("mac-b")] };
    bLog = { spaces: [...B.log.spaces, { space: "store", cards: [{ card: "ABC-6", status: "done", stand: "define", running: true, parked: false,
      word: "Working", mark: "working", need: 3, for: "1m", agent: null, below: null }] }] };
    await timer("readTitles")[0]();
    await timer("readLog")[0]();
    await settle();
    const html = els["card-list"].innerHTML;
    console.log(row().includes("data-space=\"store\" data-card=\"ABC-6\" data-machine=\"mac-b\""), html.split("data-card=\"ABC-6\"").length - 1,
      html.includes("class=\"pick\""), html.includes("data-act=\"start\" data-space=\"shop\" data-card=\"ABC-6\""));' "$TMP/page/app.js" 2>&1) ||
    { fail "app.js did not run: $out"; return; }
  [ "$(sed -n 1p <<< "$out")" = '<div class="acts"><div class="buttons"><button type="button" class="answer" data-act="start" data-space="shop" data-card="ABC-6" data-pick="">Start</button></div></div>' ] ||
    fail "ABC-6, which no machine holds, has no Start that asks which machine: $out"
  [ "$(sed -n 2p <<< "$out")" = '0 true' ] || fail "a tap on Start posts something, or does not open the pick: $out"
  [ "$(sed -n 3p <<< "$out")" = '0 false true' ] || fail "Cancel does not close the pick, with the Start back, or posts something: $out"
  [ "$(sed -n 4p <<< "$out")" = '/api/start {"space":"store","card":"ABC-6","machine":"mac-b"} | <button type="button" class="answer going" data-act="start" data-space="store" data-card="ABC-6" data-machine="mac-b" data-key="shop/ABC-6" disabled>Starting…</button>' ] ||
    fail "mac-b'\''s button does not post the start with mac-b and store, or does not read Starting… while it runs: $out"
  [ "$(sed -n 5p <<< "$out")" = '<div class="acts"><div class="buttons"><button type="button" class="answer" data-act="start" data-space="shop" data-card="ABC-6" data-pick="">Start</button></div></div>' ] ||
    fail "the pick does not close once its start has ended, and mac-b'\''s log has been read again: $out"
  [ "$(sed -n 6p <<< "$out")" = 'false true' ] || fail "the pick is still open once its start has ended: $out"
  [ "$(sed -n 7p <<< "$out")" = 'true 1 false false' ] ||
    fail "once mac-b'\''s cards and log give ABC-6 as mac-b'\''s, the card does not show once, as mac-b'\''s, with no pick and no Start: $out"
}

# --- the board -----------------------------------------------------------------

# The board (view.js's cardBoard), from the cards as cardsBySpace gives them:
# six columns, in order, Not started, Write-up, Approved, waiting, Build,
# Review and Pull request, each with how many cards it holds, and one with
# none still shows. A card is in the column of the step it stands on, a row
# each, and one with no hand-off is in Not started. On every machine's cards
# (merged), the board holds the same cards as the list, each once: mac-b's
# ABC-5 in Build and ABC-3 in Review, ABC-7, which no machine holds, once in
# Not started, and ABC-9, which mac-c holds, nowhere; with the same lines
# above it as the list, for the machines not read and for mac-b's space that
# could not be read. A card shows its ID, title, space and status word, in
# its mark's colour, with what is under it as in the list; its step only in
# Write-up and Build; a parent's slices done; and the machine that holds it,
# as its row does, which no card names with one machine alone. Nothing on
# the board can be dragged, and it offers the same Start, Resume and Close
# as the list, on mac-b's cards too, each carrying the machine the list's
# does; and with the pick of the machine to start ABC-7 on open, which both
# machines list, the board's card shows the same pick as its row.
case_web_page_shows_the_cards_as_a_board() {
  local out want
  out=$(view_order_js "$CARDS_SAMPLE$MERGE_CARDS_SAMPLE"'
    const columnsOf = (h) => h.split("<section class=\"board-column\">").slice(1);
    const where = (h, id) => columnsOf(h).filter((c) => c.includes(`data-card="${id}"`))
      .map((c) => c.match(/board-heading">([^<]*) </)[1]).join("+") || "none";
    const card = (h, id) => (h.split("<li>").find((p) => p.includes(`data-card="${id}"`)) ?? "").split("</li>")[0];
    const spaces = cardsBySpace(log, cards, order, new Map(), asks);
    const html = cardBoard(spaces);
    console.log(columnsOf(html).map((c) => c.match(/board-heading">([^<]*) <span class="count">(\d+)<\/span>/).slice(1).join(":")).join(" | "));
    const one = (stand) => cardsBySpace({ spaces: [{ space: "s", cards: stand ? [{ card: "S-1", status: "done", stand, running: false,
      parked: false, word: null, mark: null, need: null, for: "1m", agent: null, below: null }] : [] }] },
    { spaces: [{ space: "s", statuses: [{ name: "In Progress", type: "started", cards: [{ space: "s", id: "S-1", title: "One" }] }] }] }, order);
    console.log(["research", "define", "plan", "breakdown", "quick", "start", "refresh", "build", "review", "pr", null]
      .map((stand) => `${stand ?? "none"}:${where(cardBoard(one(stand)), "S-1")}`).join(" "));
    const r = readable(found, "mac-a");
    const m = merged([{ machine: "mac-a", ...A }, { machine: "mac-b", ...B }], "mac-a");
    const mine = cardsBySpace(m.log, m.cards, order, m.away, m.asks);
    const off = [...r.off, ...m.off];
    const board = cardBoard(mine, new Map(), m.away, new Set(), null, off);
    const listed = cardList(mine, new Map(), m.away, null, off);
    const ids = (h, cls) => [...h.matchAll(new RegExp(`class="${cls}[^"]*"[^>]*data-card="([^"]+)"`, "g"))].map((x) => x[1]).sort().join(" ");
    console.log(ids(board, "board-card"), "|", ids(listed, "card-row"));
    console.log(["ABC-5", "ABC-3", "ABC-7", "ABC-9"].map((id) => `${id}:${where(board, id)}`).join(" "));
    console.log(board.split("<div class=\"board\">")[0] === listed.split("<section class=\"space-cards\">")[0] +
      "<section class=\"space-cards\"><h3 class=\"space-name\">site</h3><p class=\"error\"><span class=\"machine\">mac-b</span> could not read the hand-offs</p></section>\n");
    console.log(card(html, "ABC-2"));
    console.log(card(html, "ABC-1").includes("<span class=\"stand\">plan</span>"), card(html, "ABC-4").includes("class=\"stand\""),
      card(html, "ABC-3").includes("<span class=\"slices\">parent · 1 of 3 done</span>"), html.includes("class=\"machine\""));
    console.log(card(board, "ABC-5").match(/^<button[^>]*>/)[0]);
    console.log(card(board, "ABC-5").includes("<span class=\"card-name\"><span class=\"machine\">mac-b</span> <span class=\"id\">ABC-5</span>"),
      card(board, "ABC-7").includes("class=\"machine\""));
    const actsOn = (h) => [...h.matchAll(/data-act="([^"]+)" data-space="[^"]+" data-card="([^"]+)"(?: data-machine="([^"]+)")?/g)]
      .map((x) => `${x[2]}:${x[1]}${x[3] ? `@${x[3]}` : ""}`).sort().join(" ");
    console.log(actsOn(board) === actsOn(listed), actsOn(board));
    const actsOf7 = (h) => (card(h, "ABC-7").match(/<div class="acts">.*<\/div>/) ?? ["none"])[0];
    const pickBoard = actsOf7(cardBoard(mine, new Map(), m.away, new Set(), null, off, "shop/ABC-7"));
    console.log(pickBoard === actsOf7(cardList(mine, new Map(), m.away, null, off, "shop/ABC-7")), pickBoard.includes("<p class=\"picking\">Start ABC-7 on:</p>"));') || { fail "$out"; return; }
  [ "$(sed -n 1p <<< "$out")" = 'Not started:3 | Write-up:1 | Approved, waiting:0 | Build:2 | Review:2 | Pull request:1' ] ||
    fail "the board does not have its six columns in order, each with its count, an empty one too: $(sed -n 1p <<< "$out")"
  want='research:Write-up define:Write-up plan:Write-up breakdown:Write-up quick:Write-up start:Approved, waiting refresh:Build build:Build review:Review pr:Pull request none:Not started'
  [ "$(sed -n 2p <<< "$out")" = "$want" ] || fail "a card is not in the column of the step it stands on: $(sed -n 2p <<< "$out")"
  [ "$(sed -n 3p <<< "$out")" = 'ABC-1 ABC-3 ABC-5 ABC-7 ABC-8 | ABC-1 ABC-3 ABC-5 ABC-7 ABC-8' ] ||
    fail "the board does not hold the same cards as the list, each once: $(sed -n 3p <<< "$out")"
  [ "$(sed -n 4p <<< "$out")" = 'ABC-5:Build ABC-3:Review ABC-7:Not started ABC-9:none' ] ||
    fail "every machine's cards are not each in their step's column, or a card another machine not read holds is on the board: $(sed -n 4p <<< "$out")"
  [ "$(sed -n 5p <<< "$out")" = true ] ||
    fail "the board does not show the lines of the machines not read, and of a space that could not be read, as the list does: $out"
  want='<button type="button" class="board-card" data-space="shop" data-card="ABC-2"><span class="card-name"><span class="id">ABC-2</span> <span class="title">Two</span></span><span class="board-space">shop</span><span class="line"><span class="word needs-human">Asking</span> <span class="agent">parked</span> <span class="for">40s</span></span></button><div class="acts"><div class="buttons"><button type="button" class="answer" data-act="resume" data-space="shop" data-card="ABC-2">Resume</button></div></div>'
  [ "$(sed -n 6p <<< "$out")" = "$want" ] ||
    fail "a card on the board does not show its ID, title, space and status word in its colour, without its step in Review: $(sed -n 6p <<< "$out")"
  [ "$(sed -n 7p <<< "$out")" = 'true false true false' ] ||
    fail "a card in Write-up does not show its step, one in Pull request does, a parent does not show its slices done, or a card names a machine with one machine alone: $(sed -n 7p <<< "$out")"
  [ "$(sed -n 8p <<< "$out")" = '<button type="button" class="board-card" data-space="shop" data-card="ABC-5" data-machine="mac-b">' ] ||
    fail "mac-b's card on the board does not carry its machine: $(sed -n 8p <<< "$out")"
  [ "$(sed -n 9p <<< "$out")" = 'true false' ] ||
    fail "a card on the board does not name the machine that holds it as its row does, or one no machine holds names one: $(sed -n 9p <<< "$out")"
  [ "$(sed -n 10p <<< "$out")" = 'true ABC-3:resume@mac-b ABC-7:start ABC-8:start' ] ||
    fail "on every machine's cards, the board does not offer the Start, Resume and Close the list does, each carrying its machine: $(sed -n 10p <<< "$out")"
  [ "$(sed -n 11p <<< "$out")" = 'true true' ] ||
    fail "with the pick of the machine to start ABC-7 on open, the board's card does not show the pick its row does: $(sed -n 11p <<< "$out")"
  out=$(view_order_js "$ACTS_SAMPLE"'
    const spaces = cardsBySpace(log, cards, order);
    const acts = (h) => [...h.matchAll(/data-act="([^"]+)" data-space="[^"]+" data-card="([^"]+)"/g)].map((x) => `${x[2]}:${x[1]}`).sort().join(" ");
    const board = cardBoard(spaces);
    console.log(board.includes("draggable"), acts(board) === acts(cardList(spaces)), acts(board));') || { fail "$out"; return; }
  [ "$out" = 'false true A-1:close A-2:resume A-3:close A-6:start A-9:start' ] ||
    fail "a card on the board can be dragged, or the board does not offer the Start, Resume and Close the list does: $out"
}

# Above the board, a pill for each space, in the spaces' order, each pressed
# while it is picked (view.js's spacePills). With no pill picked, the board
# shows every space's cards; with shop picked, only shop's, and not what is
# said of another space; and with shop and site picked, both spaces' cards.
# A picked space the page no longer has, as one only a machine out of reach
# has, counts for nothing, with no pill pressed for it: picked alone, the
# board shows every space's cards, as with none picked, and picked with
# shop, shop's alone.
case_web_page_filters_the_board_by_space() {
  local out
  out=$(view_order_js "$CARDS_SAMPLE"'
    const spaces = cardsBySpace(log, cards, order, new Map(), asks);
    const pills = (picked) => [...spacePills(spaces, picked).matchAll(/data-pill="([^"]+)" aria-pressed="(true|false)"/g)]
      .map((x) => `${x[1]}:${x[2]}`).join(" ");
    const shown = (picked) => [...cardBoard(spaces, new Map(), new Map(), picked).matchAll(/class="board-card[^"]*" data-space="([^"]+)" data-card="([^"]+)"/g)]
      .map((x) => `${x[1]}/${x[2]}`).sort().join(" ");
    for (const picked of [new Set(), new Set(["shop"]), new Set(["shop", "site"]), new Set(["lab"]), new Set(["shop", "lab"])]) {
      console.log(`${pills(picked)} | ${shown(picked)}`);
    }
    console.log(cardBoard(spaces).includes("could not read the hand-offs"), cardBoard(spaces, new Map(), new Map(), new Set(["shop"])).includes("could not read the hand-offs"));') ||
    { fail "$out"; return; }
  [ "$(sed -n 1p <<< "$out")" = 'shop:false site:false notes:false | shop/ABC-1 shop/ABC-12 shop/ABC-2 shop/ABC-3 shop/ABC-4 shop/ABC-5 shop/ABC-6 shop/ABC-9 site/WEB-7' ] ||
    fail "with no pill picked, there is not a pill for each space, or the board does not show every space's cards: $(sed -n 1p <<< "$out")"
  [ "$(sed -n 2p <<< "$out")" = 'shop:true site:false notes:false | shop/ABC-1 shop/ABC-12 shop/ABC-2 shop/ABC-3 shop/ABC-4 shop/ABC-5 shop/ABC-6 shop/ABC-9' ] ||
    fail "with shop picked, its pill is not pressed, or the board shows other spaces' cards: $(sed -n 2p <<< "$out")"
  [ "$(sed -n 3p <<< "$out")" = 'shop:true site:true notes:false | shop/ABC-1 shop/ABC-12 shop/ABC-2 shop/ABC-3 shop/ABC-4 shop/ABC-5 shop/ABC-6 shop/ABC-9 site/WEB-7' ] ||
    fail "with shop and site picked, their pills are not pressed, or the board does not show both spaces' cards: $(sed -n 3p <<< "$out")"
  [ "$(sed -n 4p <<< "$out")" = "$(sed -n 1p <<< "$out")" ] ||
    fail "with only a space the page no longer has picked, the board does not show every space's cards, with no pill pressed: $(sed -n 4p <<< "$out")"
  [ "$(sed -n 5p <<< "$out")" = "$(sed -n 2p <<< "$out")" ] ||
    fail "with shop and a space the page no longer has picked, the board does not show shop's cards alone: $(sed -n 5p <<< "$out")"
  [ "$(sed -n 6p <<< "$out")" = 'true false' ] || fail "what is said of a space that is not picked shows on the board: $(sed -n 6p <<< "$out")"
}

# The page's app.js, run in node in a narrow window (page_js), opens on the
# list, with List pressed, and asks no media query it would need for the
# board. A tap on Board puts the board in the cards' place, with Board
# pressed and the questions still showing above it, reading neither the log
# nor the cards; and a tap on List puts the list back, reading neither. On
# the board, the log's next read moves ABC-5 from Build to Review, and the
# board it puts in, as a browser makes a new one, starts where the one it
# replaces was scrolled sideways, so that the board stays where it was
# scrolled as the cards keep up. Start on
# WEB-7 posts it to /api/start, a tap on shop's pill shows shop's cards
# alone, and a second tap shows every space's again, and a tap on a card
# reads its view and pushes its address, as from the list.
case_web_page_switches_the_cards_between_the_list_and_the_board() {
  local out
  out=$(page_js narrow "#cards" '
    const html = () => els["card-list"].innerHTML;
    const board = () => html().includes("<div class=\"board\">");
    const column = (id) => html().split("<section class=\"board-column\">").slice(1).filter((c) => c.includes(`data-card="${id}"`))
      .map((c) => c.match(/board-heading">([^<]*) </)[1]).join("+") || "none";
    const cardReads = () => reads.filter((p) => p === "/api/log" || p === "/api/cards").length;
    let put = els["card-list"].innerHTML;
    let boardEl = null;
    Object.defineProperty(els["card-list"], "innerHTML", { get: () => put,
      set: (v) => { put = v; boardEl = v.includes("<div class=\"board\">") ? { scrollLeft: 0 } : null; } });
    els["card-list"].querySelector = (sel) => (sel === ".board" ? boardEl : null);
    console.log(queries.length, board(), html().includes("class=\"card-row"), html().includes("data-view=\"list\" aria-pressed=\"true\""));
    reads.length = 0;
    await click("card-list", { view: "board" });
    console.log(board(), html().includes("class=\"card-row"), html().includes("data-view=\"board\" aria-pressed=\"true\""), cardReads(),
      els.list.hidden, els.cards.hidden, els.card.hidden, column("ABC-5"));
    shown = { spaces: [{ ...log.spaces[0], cards: log.spaces[0].cards.map((c) => (c.card === "ABC-5" ? { ...c, stand: "review", for: "1s" } : c)) }] };
    const before = boardEl;
    before.scrollLeft = 300;
    await timers.filter(([f]) => f.name === "readLog").at(-1)[0]();
    await settle();
    console.log(board(), column("ABC-5"), boardEl !== before, boardEl.scrollLeft);
    await click("card-list", { act: "start", space: "site", card: "WEB-7" });
    console.log(posts.join(" | "));
    await click("card-list", { pill: "shop" });
    console.log(column("WEB-7"), column("ABC-5"), html().includes("data-pill=\"shop\" aria-pressed=\"true\""));
    await click("card-list", { pill: "shop" });
    console.log(column("WEB-7"), html().includes("data-pill=\"shop\" aria-pressed=\"false\""));
    reads.length = 0;
    await click("card-list", { space: "shop", card: "ABC-5" });
    console.log(reads.filter((p) => /^\/api\/(card|brief)\?/.test(p)).sort().join(" "), pushed.join(" "), els.card.hidden, els.list.hidden);
    await click("card", { back: "" });
    await click("side", { go: "cards" });
    reads.length = 0;
    await click("card-list", { view: "list" });
    console.log(board(), html().includes("class=\"card-row"), cardReads(), els.cards.hidden, els.card.hidden);') ||
    { fail "app.js did not run: $out"; return; }
  [ "$(sed -n 1p <<< "$out")" = '0 false true true' ] || fail "a narrow window does not open on the list, with List pressed: $out"
  [ "$(sed -n 2p <<< "$out")" = 'true false true 0 true false true Build' ] ||
    fail "a tap on Board does not show the board in the cards' view alone, with Board pressed, without a read: $out"
  [ "$(sed -n 3p <<< "$out")" = 'true Review true 300' ] ||
    fail "a card's move to another step does not move it to its column at the next read of the log, or the board put in does not stay where the last one was scrolled sideways: $out"
  [ "$(sed -n 4p <<< "$out")" = '/api/start {"space":"site","card":"WEB-7"}' ] || fail "Start on the board does not post the card to /api/start: $out"
  [ "$(sed -n 5p <<< "$out")" = 'none Review true' ] || fail "a tap on shop's pill does not show shop's cards alone, with the pill pressed: $out"
  [ "$(sed -n 6p <<< "$out")" = 'Not started true' ] || fail "a second tap on shop's pill does not show every space's cards again: $out"
  [ "$(sed -n 7p <<< "$out")" = '/api/brief?space=shop&card=ABC-5 /api/card?space=shop&card=ABC-5 #card/shop/ABC-5 false true' ] ||
    fail "a tap on a card on the board does not read its view and show it at its address: $out"
  [ "$(sed -n 8p <<< "$out")" = 'false true 0 false true' ] ||
    fail "a tap on List, in the cards' view opened again from the sidebar, does not put the list back without a read: $out"
}

# The page's app.js, run in node in a window as wide as view.js's WIDE
# (wide_page_js), opened at #cards, shows the cards' view alone, as a board,
# Board pressed. A tap on a card shows its view in the main pane alone, its
# card marked, and back shows the board again. Until List or Board is
# tapped, the cards follow the window's width, a list once it narrows past
# WIDE and the board once it widens again; once List is tapped, the list
# stays as the window crosses WIDE both ways.
case_web_page_opens_on_the_board_when_wide() {
  local out
  out=$(wide_page_js "#cards" '
    const board = () => els["card-list"].innerHTML.includes("<div class=\"board\">");
    console.log(board(), els["card-list"].innerHTML.includes("data-view=\"board\" aria-pressed=\"true\""), els.card.hidden, els.list.hidden,
      els.cards.hidden);
    await click("card-list", { space: "shop", card: "ABC-5" });
    console.log(board(), els.card.hidden, els.list.hidden, els.cards.hidden, els.card.innerHTML.includes("Running the tests."));
    console.log(row("ABC-5"));
    history.back();
    await settle();
    console.log(location.hash, els.card.hidden, els.cards.hidden, board());
    await resize(false);
    console.log(board(), els.cards.hidden);
    await resize(true);
    console.log(board(), els.cards.hidden);
    await click("card-list", { view: "list" });
    await resize(false);
    await resize(true);
    console.log(board(), els.cards.hidden);') || { fail "app.js did not run: $out"; return; }
  [ "$(sed -n 1p <<< "$out")" = 'true true true true false' ] ||
    fail "a wide window opened at #cards does not show the board alone, Board pressed: $out"
  [ "$(sed -n 2p <<< "$out")" = 'true false true true true' ] ||
    fail "a tap on a card on the board does not show its view alone in the main pane: $out"
  [ "$(sed -n 3p <<< "$out")" = '<button type="button" class="board-card open" aria-current="true" data-space="shop" data-card="ABC-5">' ] ||
    fail "the open card is not marked on the board: $out"
  [ "$(sed -n 4p <<< "$out")" = '#cards true false true' ] || fail "back from a card's view does not show the board again: $out"
  [ "$(sed -n 5p <<< "$out")" = 'false false' ] || fail "the cards do not show as a list once the window narrows past WIDE, before a tap: $out"
  [ "$(sed -n 6p <<< "$out")" = 'true false' ] || fail "the cards do not show as a board again once the window widens past WIDE, before a tap: $out"
  [ "$(sed -n 7p <<< "$out")" = 'false false' ] || fail "once List is tapped, the list does not stay as the window crosses WIDE: $out"
}

# The npm package has web/, which ocnus web serves from on an install from
# npm as on a clone, herdr/, whose card list's order.js it serves, and
# cli/take-run, which the guide to test runs on another machine says to copy
# from it (test/tests-away.sh).
case_web_ships_in_the_npm_package() {
  local dir
  for dir in web/ herdr/ cli/take-run; do
    [ "$(jq --arg d "$dir" '.files | index($d) != null' "$ROOT/package.json" 2>/dev/null)" = true ] ||
      fail "the files in package.json do not cover $dir: $(jq -c .files "$ROOT/package.json")"
  done
}
