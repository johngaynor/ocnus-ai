// The server behind `ocnus web` (cli/lib/web.sh): the page in web/page/, and
// what the page reads, which is what the ocnus command prints with --json, as
// the Herdr mods read it. It holds no rules about questions or cards. It is
// bound to 127.0.0.1 alone, so no other machine on the local network reaches
// it, and `tailscale serve` puts it on the tailnet. It uses Node's own
// modules alone, so it needs nothing installed, and Node 16 or later. It is
// an .mjs file, so that Node loads it as an ES module whatever the
// package.json above it says, or none: a .js file with import in it fails on
// a Node before 20.19 or 22.7 and warns on a later one, from a clone, whose
// package.json has no "type".
//
//   node web/server.mjs --port <port> --ocnus <path of cli/ocnus> --host <this machine's name on the tailnet>
//
// Port 0 takes any free port. Its first line of output is
// `listening 127.0.0.1 <port>` once it listens, or `failed <why>` when it
// cannot, and it writes nothing more there: what goes wrong later goes to
// stderr.
//
// What it answers:
//   - GET /api/asks: what `ocnus task asks --all --json` prints, as it is.
//   - GET /api/cards: what `ocnus task ls --all --json` prints, for the
//     cards' titles.
//     Each runs the copy of cli/ocnus that --ocnus names, with no shell, and
//     one run answers every request for its route that comes while it runs.
//     When ocnus fails, the answer is 502 and {"error": "<what it said>"}.
//   - GET /, and /<name>.html, .js or .css: that file of web/page/, and no
//     file anywhere else.
//
// The tailnet is the only gate, so the server keeps any other site out:
//   - Every /api/ request has to carry the header X-Ocnus-Web: 1, and the
//     server sends no CORS headers, so a page of another site that a device
//     on the tailnet has open cannot send one. One without it gets 403 and
//     runs nothing.
//   - A request has to name this server in its Host: the tailnet name it was
//     given, or 127.0.0.1 or localhost at its port. Another name gets 403,
//     so that a site whose name is made to lead to 127.0.0.1 cannot reach it.

import http from "node:http";
import { execFile } from "node:child_process";
import { readFile } from "node:fs/promises";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const HOST = "127.0.0.1";
const PAGE = join(dirname(fileURLToPath(import.meta.url)), "page");
// A file of the page: a name of plain letters, digits and dashes, so that
// nothing outside web/page/ can be named.
const FILE = /^\/([a-z0-9-]+)\.(html|js|css)$/;
const TYPES = new Map([
  ["html", "text/html; charset=utf-8"],
  ["js", "text/javascript; charset=utf-8"],
  ["css", "text/css; charset=utf-8"],
]);
// What each route runs, after the path of cli/ocnus.
const ROUTES = new Map([
  ["/api/asks", ["task", "asks", "--all", "--json"]],
  ["/api/cards", ["task", "ls", "--all", "--json"]],
]);
// The header every /api/ request carries, as Node names it, and its value.
const HEADER = "x-ocnus-web";
const RUN_TIMEOUT_MS = 30000; // task ls waits up to 20s on Linear
const MAX_BYTES = 16 * 1024 * 1024;
// How often to see whether `ocnus web` is still there, to end with it.
const PARENT_MS = 2000;
// Sent with every answer: nothing is kept, sniffed, framed or loaded from
// anywhere but here.
const SAFE = {
  "Cache-Control": "no-store",
  "Content-Security-Policy": "default-src 'self'; frame-ancestors 'none'",
  "Referrer-Policy": "no-referrer",
  "X-Content-Type-Options": "nosniff",
};

// The value given after `name` on the command line, or undefined.
function given(name) {
  const i = process.argv.indexOf(name);
  return i > 1 ? process.argv[i + 1] : undefined;
}

const PORT = /^[0-9]{1,5}$/.test(given("--port") ?? "") ? Number(given("--port")) : NaN;
const OCNUS = given("--ocnus");
const NAME = String(given("--host") ?? "").toLowerCase();

// The first line of output, then the exit code, once it is written: a pipe's
// output is written later on macOS, and an exit at once would lose it.
function first(line, code) {
  process.stdout.write(`${line}\n`, () => {
    if (code !== undefined) process.exit(code);
  });
}

if (!Number.isInteger(PORT) || PORT < 0 || PORT > 65535 || !OCNUS || !NAME) {
  first("failed usage: node web/server.mjs --port <port> --ocnus <path of cli/ocnus> --host <name>", 2);
} else {
  serve();
}

function serve() {
  const running = new Map();
  const server = http.createServer((req, res) => {
    handle(req, res, server.address().port, running).catch((e) => {
      process.stderr.write(`ocnus web: ${e?.stack ?? e}\n`);
      if (!res.headersSent) json(res, 500, { error: "the page's server failed. What it said is in the terminal that runs ocnus web." });
      else res.end();
    });
  });
  let listening = false;
  server.on("error", (e) => {
    if (listening) {
      process.stderr.write(`ocnus web: ${e.message}\n`);
      return;
    }
    first(`failed ${e.code === "EADDRINUSE" ? `port ${PORT} is in use already` : e.message}`, 1);
  });
  server.listen(PORT, HOST, () => {
    listening = true;
    first(`listening ${HOST} ${server.address().port}`);
  });
  // `ocnus web` ends the server as it ends. Should it be killed with no
  // chance to, the server ends too, once it has another parent.
  const parent = process.ppid;
  setInterval(() => {
    if (process.ppid !== parent) process.exit(0);
  }, PARENT_MS).unref();
}

// Whether the Host a request names is this server's.
function ours(host, port) {
  return [NAME, `${NAME}:443`, `${HOST}:${port}`, `localhost:${port}`].includes(host);
}

async function handle(req, res, port, running) {
  const host = String(req.headers.host ?? "").toLowerCase();
  if (!ours(host, port)) return json(res, 403, { error: `this server answers to ${NAME} alone, not to ${host || "no name"}.` });
  const path = String(req.url ?? "").split("?")[0];
  if (path.startsWith("/api/")) {
    if (req.headers[HEADER] !== "1") return json(res, 403, { error: "a request to /api/ has to carry the header X-Ocnus-Web: 1." });
    if (!ROUTES.has(path)) return json(res, 404, { error: `there is no ${path}.` });
    if (req.method !== "GET") return json(res, 405, { error: `${path} answers GET alone.` }, { Allow: "GET" });
    const { status, body } = await ocnus(path, running);
    res.writeHead(status, { ...SAFE, "Content-Type": "application/json; charset=utf-8" });
    return res.end(body);
  }
  if (req.method !== "GET" && req.method !== "HEAD") return json(res, 405, { error: `${path} answers GET alone.` }, { Allow: "GET, HEAD" });
  const file = FILE.exec(path === "/" ? "/index.html" : path);
  let data = null;
  if (file) data = await readFile(join(PAGE, `${file[1]}.${file[2]}`)).catch(() => null);
  if (!data) return json(res, 404, { error: `there is no ${path}.` });
  res.writeHead(200, { ...SAFE, "Content-Type": TYPES.get(file[2]) });
  return res.end(data);
}

function json(res, status, value, more = {}) {
  res.writeHead(status, { ...SAFE, ...more, "Content-Type": "application/json; charset=utf-8" });
  res.end(`${JSON.stringify(value)}\n`);
}

// What the route's command answers: {status, body}. A run under way answers
// every request for the route that comes before it ends.
function ocnus(route, running) {
  if (!running.has(route)) {
    running.set(route, new Promise((resolve) => {
      execFile(OCNUS, ROUTES.get(route), { timeout: RUN_TIMEOUT_MS, maxBuffer: MAX_BYTES, encoding: "utf8" },
        (err, stdout, stderr) => {
          running.delete(route);
          resolve(answer(err, stdout, stderr));
        });
    }));
  }
  return running.get(route);
}

// ocnus's output as it is, when it ended well with JSON, or what it said.
function answer(err, stdout, stderr) {
  if (!err) {
    try {
      JSON.parse(stdout);
      return { status: 200, body: stdout };
    } catch {
      return failed("ocnus did not answer with JSON.");
    }
  }
  if (err.code === "ERR_CHILD_PROCESS_STDIO_MAXBUFFER") return failed(`ocnus answered with more than ${MAX_BYTES / 1024 / 1024} MB.`);
  if (err.killed) return failed(`ocnus did not answer within ${RUN_TIMEOUT_MS / 1000}s.`);
  const said = String(stderr ?? "").trim().replace(/^ocnus: /, "");
  return failed(said || `ocnus could not be run: ${err.message}`);
}

const failed = (error) => ({ status: 502, body: `${JSON.stringify({ error })}\n` });
