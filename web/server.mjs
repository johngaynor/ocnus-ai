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
//   node web/server.mjs --port <port> --ocnus <path of cli/ocnus> --host <this machine's name on the tailnet> --machine <this machine's name> --login <the Mac's Tailscale login>
//
// Port 0 takes any free port. The machine's name is the one `ocnus install`
// gave it (cli/lib/machine.sh), which the page shows, so that pages from two
// machines are not taken for each other. The login is the one the Mac is
// signed in to Tailscale with, as `tailscale status --json` gives it, which
// ocnus web reads (web_login, in cli/lib/web.sh), and may be empty, or not
// given, when Tailscale gives none: then only the Mac itself sees an agent's
// terminal (/api/screen, below). Its first line of output is
// `listening 127.0.0.1 <port>` once it listens, or `failed <why>` when it
// cannot, and it writes nothing more there: what goes wrong later goes to
// stderr.
//
// What it answers:
//   - GET /api/machine: {"machine": "<name>", "shares": SHARES}, the name
//     --machine gave, for the page to show at its top and in its title, and
//     how this server shares this machine's work with another machine's
//     page (the relay, below), which `ocnus web machines` passes on, so that
//     a page can tell a machine whose ocnus is too old to share it. It runs
//     no ocnus.
//   - GET /api/host: {"machine", "cpu", "memory", "tests"}, this machine's
//     readings for the strip under its name: the name --machine gave, its CPU
//     and its memory, as host.mjs reads them from macOS's tools, as Herdr's
//     CPU and Memory sections do, and what `ocnus tests ls --json` prints, as
//     it is. A part that could not be read is {"error": "<why>"}, which
//     still answers 200, as /api/card does with a part that failed, so that
//     the page shows the rest.
//     One run answers every request for it that comes while it runs.
//   - GET /api/asks: what `ocnus task asks --all --json` prints, as it is.
//   - GET /api/cards: what `ocnus task ls --all --json` prints, for the
//     cards' titles and the open cards.
//   - GET /api/log: what `ocnus task log --all --json` prints, for where
//     each card stands.
//   - GET /api/machines: what `ocnus web machines --json` prints, the other
//     machines whose ocnus page is on the tailnet, for the buttons beside
//     this machine's name that go to each one's page.
//     Each runs the copy of cli/ocnus that --ocnus names, with no shell, and
//     one run answers every request for its route that comes while it runs.
//     When ocnus fails, the answer is 502 and {"error": "<what it said>"}.
//   - GET /api/card?space=<space>&card=<card>: runs `ocnus task log <space>
//     <card> --json`, `ocnus task events <space> <card> --json` and `ocnus
//     linear read <card> --json` on the same copy, side by side, and answers
//     {"log", "events", "linear"}, each what its command printed, or
//     {"error": "<what it said>"} for one that failed, so that the page
//     shows the rest.
//   - GET /api/brief?space=<space>&card=<card>: what `ocnus task brief
//     <space> <card> --json` prints, with --refresh only for refresh=1, which
//     makes a new brief, a model call, and waits for it up to 3 minutes, as
//     the Needs you mod does. When ocnus fails, 502 and what it said.
//     A command that exits non-zero with its answer on stdout as a JSON
//     object, as task brief --json does with why there is no brief, gave
//     that answer, which is passed through, here and in /api/card's parts.
//   - GET /api/screen?space=<space>&card=<card>: what `ocnus task screen
//     <space> <card> --json` prints, what the card's agent's terminal shows
//     now, for the card's view. It answers the Mac's own login alone
//     (macOwn): a request that tailscale serve passed on from a device signed
//     in to the tailnet with the login --login gave, or one made on the Mac
//     itself. Any other gets 403 and why, having run nothing, since a
//     terminal can show what the page shows nowhere else, such as a file's
//     contents. When ocnus fails, 502 and what it said.
//     All three take only a space that `ocnus space ls --json` lists and a
//     card that is a card's ID, and refuse anything else with a 4xx and why,
//     having run nothing but that space ls. One run of each, for a card and
//     for a refresh or not, answers every request for it that comes while it
//     runs.
//   - POST /api/answer, with the JSON {space, card, question, answer}, and
//     "confirmed": true for an answer the page asks to confirm: runs
//     `ocnus task answer <space> <card> <question> <answer>` on the same
//     copy, with no shell and the answer as one argument, and waits for it
//     as the Needs you mod does, up to 2 minutes. It answers 200 and
//     {"said": "<what ocnus said>"} once ocnus has taken the answer, and 502
//     with what it said when ocnus refused it or could not deliver it. It
//     takes only a space that `ocnus space ls --json` lists and a card that
//     is a card's ID, and merge and allow from now on, which are hard to
//     take back, only with "confirmed": true, which the page sends once the
//     human has confirmed what each covers. It refuses anything else wrong
//     with a 4xx and why, having run no task answer. An answer of a parked
//     card's question resumes its session, as a resume does, so an answer
//     takes its card as a start, a resume and a close do, below: while one of
//     them or another answer runs for the card, it is refused with 409, and
//     while it runs, they are. With "machine": "<name>" naming another
//     machine, it is passed on to that machine's server, which runs it
//     there (the relay, below).
//   - POST /api/tell, with the JSON {space, card, text}: runs `ocnus task
//     tell <space> <card> <text>` on the same copy, with no shell and the
//     text as one argument, line breaks and all, which types the human's
//     message into the card's agent's tab, as if typed there. It answers the
//     Mac's own login alone (macOwn), as /api/screen does, since a message
//     can make an agent do anything it is allowed to: any other request gets
//     403 and why, having run nothing. It refuses as /api/answer does a
//     request from another site's page, one that is not JSON, one over 64
//     KB, a card that is no card's ID, an empty text and one holding a
//     control character, with a 4xx and why, having run no task tell. It
//     waits for task tell as /api/answer waits for task answer, up to 2
//     minutes, as hc holds a send back for up to a minute while someone has
//     a draft in the agent's tab, and answers 200 and {"said": "<what ocnus
//     said>"} once the agent's terminal took the message, and 502 with what
//     it said when it took none, as while the agent waits on a prompt in its
//     tab. It takes its card as an answer does, so that while a start, a
//     resume, a close or an answer runs for the card, it is refused with
//     409, and while it runs, they are.
//   - POST /api/start, /api/resume and /api/close, each with the JSON
//     {space, card}: run the card list's commands on the same copy, as the
//     card list runs them on the Dashboard, with no shell: `ocnus task new
//     <space> <card> --no-focus`, `ocnus task resume <space> <card>
//     --no-focus` and `ocnus task close <space> <card> --detach`. --no-focus
//     leaves what Herdr shows on the Mac as it is. Each answers 200 and
//     {"said": "<what ocnus said>"} once ocnus has done it, and 502 with what
//     it said when it exits non-zero. It takes only a space that `ocnus space
//     ls --json` lists and a card that is a card's ID, and refuses anything
//     else wrong with a 4xx and why, having run none of them.
//     Nothing stops ocnus from running one of them twice for a card, or a
//     resume beside an answer that resumes it, which would open a second
//     tab, so the server runs one at a time for a card, answers with them,
//     from every page that asks: while one runs for it, another for it is
//     refused with 409. The card list on the Dashboard and ocnus's watch run
//     ocnus themselves, so this holds for this server's pages alone. And it
//     runs one only where `ocnus task log <space>
//     --json`, read just before, says the card list offers it: a start of a
//     card neither running nor parked, a resume of a parked card, and a close
//     of a card the log gives Close and no close waiting, so that a page that
//     has not read where the card stands since another started it cannot
//     start it again. Anything else is refused with 409, and why. It answers
//     once ocnus has ended, or after 60 seconds for a start or a resume and 2
//     minutes for a close, as the card list waits, with 504 and that it may
//     still be going; ocnus is left to end, for up to 10 minutes, and the
//     card stays taken until it has. With "machine": "<name>" naming another
//     machine, each is passed on to that machine's server, which runs it
//     there by these same rules (the relay, below).
//   - GET /api/asks?machine=<name>, /api/cards?machine=<name> and
//     /api/log?machine=<name>: another machine's questions, cards or log, for
//     the page's one list of every machine's questions and its one list of
//     every machine's cards; and GET /api/card and /api/brief with
//     machine=<name>, the view of a card that machine has, for the page's
//     view of it (the relay). A machine that is missing, or names
//     this one, is read here, as above. Another is looked up in what `ocnus
//     web machines --json` gave last, or, when that names no such machine,
//     in what a run of it gives now, and its address is only ever taken from
//     there, never from the request: https://<its name on the tailnet>/, as
//     web machines writes it, or http://127.0.0.1:<port>/, a server on this
//     Mac, as the tests give one. The same route is asked of that address
//     with the page's header, with no query, or for /api/card and
//     /api/brief, only their space and card, and refresh=1 for a new brief,
//     so that a relay is never relayed again, and what that machine answered
//     is answered as it is, its status and its body. A machine web machines does not list gets 400 and why,
//     with nothing asked of anyone. One that cannot be connected to within
//     3s, as web machines gives a peer, gets 504 and {"error": "<machine> is
//     out of reach: <why>.", "reach": false}, and one connected to that has
//     not answered within RUN_TIMEOUT_MS and 10s more, or for /api/brief,
//     BRIEF_TIMEOUT_MS and 10s more, gets 504 and that it did not answer in
//     time. One relay of a route, with its query, to a machine answers every
//     request for it that comes while it runs. Each of these answers
//     carries the header X-Ocnus-Relay: <machine>, so that the page can tell
//     it from what a server from before the relay gives, which reads the
//     route here, as though there were no query, and X-Ocnus-Shares: <the
//     shares /api/machine gives>, so that a page open while ocnus web was
//     restarted onto a server that shares another way finds it at once.
//   - POST /api/answer, /api/start, /api/resume and /api/close with
//     "machine": "<name>" in the body naming another machine, once the POST
//     has passed every check above that is not the card's: its Origin, its
//     JSON, its size and its fields. The machine is looked up as a read's
//     is, and the body is POSTed, as it came, to the same route at that
//     machine's address, with the page's header, as JSON, and with
//     X-Ocnus-Relayed-By: <this machine>, so that the answer, the start, the
//     resume or the close runs on the machine that holds the card, whose
//     server takes its own name as its own and whose ocnus refuses a card
//     another machine has taken since. What that machine answered is
//     answered as it is, its status and its body, with the relay's mark. It
//     waits for it as long as that machine's server waits for its ocnus, and
//     10s more. A machine web machines does not list gets 400 and why, and
//     one that cannot be connected to within 3s gets 504 and {"error":
//     "<machine> is out of reach: <why>. Nothing was sent.", "reach": false},
//     with nothing sent to anyone. A POST that came with X-Ocnus-Relayed-By
//     and names yet another machine gets 400 and why, so that a POST is
//     passed on once at most. Each POST is passed on by itself, never joined
//     to another as reads are.
//     No other route takes another machine: /api/screen and /api/tell answer
//     the Mac's own login alone (macOwn), and a relay would carry this Mac's
//     login in place of the device's, so a card's terminal, and the box that
//     messages its agent, show on its machine's own page alone. So a request
//     whose query names another machine on any other route, a POST whose
//     query does, and a message whose body does, gets 400 and why, with
//     nothing run or asked of anyone.
//   - GET /, and /<name>.html, .js, .css, .png or .webmanifest: that file
//     of web/page/, such as the service worker, sw.js, the manifest,
//     manifest.webmanifest, and the icons, icon-<size>.png, which make the
//     page an app a phone can add to its home screen, and no file anywhere
//     else, but for /order.js: the card list's order.js, in
//     herdr/mods/card-list/, so that the page orders the running and parked
//     cards as the card list does, with the same code; and /cpu.js and
//     /memory.js: the CPU and Memory mods' reading.js, in herdr/mods/cpu/
//     and herdr/mods/memory/, so that the page writes this machine's figures
//     as Herdr writes them, with the same code.
//
// The tailnet is the gate, so the server keeps any other site out:
//   - Every /api/ request has to carry the header X-Ocnus-Web: 1, and the
//     server sends no CORS headers, so a page of another site that a device
//     on the tailnet has open cannot send one. One without it gets 403 and
//     runs nothing.
//   - A request has to name this server in its Host: the tailnet name it was
//     given, or 127.0.0.1 or localhost at its port. Another name gets 403,
//     so that a site whose name is made to lead to 127.0.0.1 cannot reach it.
//   - A POST, an answer, a message, a start, a resume or a close, has to be
//     sent as JSON, which no form of another site can send, and its Origin,
//     when it has one, as a browser gives every POST, has to be this server
//     at the name its Host gives: https at the tailnet name, or http at
//     127.0.0.1 or localhost and the port. Another Origin gets 403 and runs
//     nothing.
//
// Only the agent's terminal, /api/screen, and a message to the agent,
// /api/tell, have a gate of their own: the Mac's own login (macOwn).
// tailscale serve adds the header Tailscale-User-Login, the login of the
// user whose device sent the request, to each request it passes on, having
// dropped any copy the device sent, and sends none for a tagged device. It
// sets X-Forwarded-For to the device's address on the tailnet whatever the
// device sent, so a request it passed on always has it, though its Host may
// be whatever the device gave, 127.0.0.1 among them. So a request made on
// the Mac itself is one to 127.0.0.1 or localhost at the port with neither
// header.

import http from "node:http";
import https from "node:https";
import { execFile } from "node:child_process";
import { readFile } from "node:fs/promises";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { CPU_FILE, MEMORY_FILE, readHost, runTool } from "./host.mjs";

const HOST = "127.0.0.1";
const HERE = dirname(fileURLToPath(import.meta.url));
const PAGE = join(HERE, "page");
// The card list's order.js, which the page imports as /order.js.
const ORDER = "/order.js";
const ORDER_FILE = join(HERE, "..", "herdr", "mods", "card-list", "order.js");
// The files of herdr/ the page imports, by the path it imports each at: the
// card list's order.js, and the CPU and Memory mods' reading.js.
const MOD_FILES = new Map([
  [ORDER, ORDER_FILE],
  ["/cpu.js", CPU_FILE],
  ["/memory.js", MEMORY_FILE],
]);
// A file of the page: a name of plain letters, digits and dashes, so that
// nothing outside web/page/ can be named.
const FILE = /^\/([a-z0-9-]+)\.(html|js|css|png|webmanifest)$/;
const TYPES = new Map([
  ["html", "text/html; charset=utf-8"],
  ["js", "text/javascript; charset=utf-8"],
  ["css", "text/css; charset=utf-8"],
  ["png", "image/png"],
  ["webmanifest", "application/manifest+json"],
]);
// What each route runs, after the path of cli/ocnus.
const ROUTES = new Map([
  ["/api/asks", ["task", "asks", "--all", "--json"]],
  ["/api/cards", ["task", "ls", "--all", "--json"]],
  ["/api/log", ["task", "log", "--all", "--json"]],
  ["/api/machines", ["web", "machines", "--json"]],
]);
// The route that gives this machine's name, which runs no ocnus.
const MACHINE_ROUTE = "/api/machine";
// The route that gives the other machines, which the relay looks a machine
// up in.
const MACHINES_ROUTE = "/api/machines";
// How this server shares this machine's work with another machine's page,
// which /api/machine gives: 2, its questions, its cards and its log, by the
// relay (relayRoute), where 1 was its questions and its cards alone. view.js
// has it too, and reads only a machine that gives the same.
const SHARES = 2;
// The routes the relay reads for another machine, which the request names in
// its query's machine: its questions, its cards and its log, and the view of
// one of its cards, its text, log and events and its brief, which take the
// query relayQuery passes on.
const RELAYED = new Set(["/api/asks", "/api/cards", "/api/log", "/api/card", "/api/brief"]);
// The headers each answer of the relay carries: the machine it was for,
// which a server from before the relay never sends, and SHARES.
const RELAY_HEADER = "X-Ocnus-Relay";
const SHARES_HEADER = "X-Ocnus-Shares";
// The header an answer, a start, a resume or a close the relay passes on to
// another machine carries, naming this machine, as Node names it: a server
// that gets one naming yet another machine in its body refuses it, so that
// a POST is passed on once at most (relayPost).
const RELAYED_BY = "x-ocnus-relayed-by";
// The addresses the relay asks another machine at, as `ocnus web machines`
// gives them: https at its name on the tailnet, and nothing after the slash,
// or a server on this Mac, at 127.0.0.1 and a port, as the tests give one.
const TAILNET_PAGE = /^https:\/\/[a-z0-9-]+(\.[a-z0-9-]+)*\/$/;
const MAC_PAGE = /^http:\/\/127\.0\.0\.1:[0-9]{1,5}\/$/;
// How long the relay waits to connect to another machine, as web machines
// gives a peer to answer, before it is out of reach.
const CONNECT_MS = 3000;
// The route that gives this machine's readings, for the strip under its name.
const HOST_ROUTE = "/api/host";
// The route that answers a question, with `ocnus task answer`.
const ANSWER = "/api/answer";
// The route that types the human's message into a card's agent's tab, with
// `ocnus task tell`, which answers the Mac's own login alone (macOwn).
const TELL = "/api/tell";
// The routes of one card, which name its space and its card in the query:
// what the card's view reads, its brief, and what its agent's terminal shows,
// which answers the Mac's own login alone (macOwn).
const CARD_ROUTE = "/api/card";
const BRIEF = "/api/brief";
const SCREEN = "/api/screen";
// The header every /api/ request carries, as Node names it, and its value.
const HEADER = "x-ocnus-web";
// The headers tailscale serve adds to each request it passes on, as Node
// names them: the login of the user whose device sent it, which it sends no
// copy of for a tagged device, and the device's address on the tailnet.
const LOGIN_HEADER = "tailscale-user-login";
const FORWARDED = "x-forwarded-for";
const RUN_TIMEOUT_MS = 30000; // task ls waits up to 20s on Linear
const ANSWER_TIMEOUT_MS = 120000; // as the Needs you mod gives task answer
const BRIEF_TIMEOUT_MS = 180000; // as the Needs you mod gives task brief, a model call
// How long the relay waits, once it has connected, for another machine to
// answer: as long as that machine's server waits for its ocnus, and 10s more,
// for a brief as long as it waits for task brief.
const RELAY_MS = RUN_TIMEOUT_MS + 10000;
const BRIEF_RELAY_MS = BRIEF_TIMEOUT_MS + 10000;
const START_TIMEOUT_MS = 60000; // as the card list gives task new and task resume, which open a tab
const CLOSE_TIMEOUT_MS = 120000; // as the card list gives task close --detach, which gives an agent 30s to exit
// How long a start, a resume or a close may run, after its answer, before it
// is stopped: as long as Herdr gives a mod's command.
const ACTION_LIMIT_MS = 600000;
const MAX_BYTES = 16 * 1024 * 1024;
// The most a POST's request may hold.
const MAX_BODY = 64 * 1024;
// The routes that start, resume and close a card, as the card list's Start,
// a click on a parked card's row and Close do on the Dashboard: what each
// runs for a space and a card, how long it waits for it, what each is
// called in what it says, and why the log does not let it run for the card,
// as the card list offers it (herdr/mods/card-list/main.js), or null when it
// does. `c` is the card as `task log <space> --json` gives it, or undefined
// for a card with no hand-offs.
const ACTIONS = new Map([
  ["/api/start", {
    args: (space, card) => ["task", "new", space, card, "--no-focus"], timeout: START_TIMEOUT_MS, what: "a start", doing: "starting",
    refuses: (c, card) => (c?.parked === true ? `${card} is started already: it is parked, and Resume continues it.`
      : c?.running === true ? `${card} is started already: its agent is running.` : null),
  }],
  ["/api/resume", {
    args: (space, card) => ["task", "resume", space, card, "--no-focus"], timeout: START_TIMEOUT_MS, what: "a resume", doing: "resuming",
    refuses: (c, card) => (c?.parked === true ? null
      : `${card} is not parked, so there is no session of it to resume${c?.running === true ? ": its agent is running" : ""}.`),
  }],
  ["/api/close", {
    args: (space, card) => ["task", "close", space, card, "--detach"], timeout: CLOSE_TIMEOUT_MS, what: "a close", doing: "closing",
    refuses: (c, card) => (c?.closing === true ? `a close waits for ${card} already.`
      : c?.close === true ? null : `${card} has no session to close now: the log gives it no Close.`),
  }],
]);
// The cards a start, a resume, a close, an answer or a message runs for now,
// by "<space>/<card ID>", the ID in capitals, each with what runs, as "a
// start" or "an answer": from the request that took it until its ocnus has
// ended, however long after its answer that is.
const acting = new Map();
// A card's ID, as CARD_RE in cli/lib/task.sh has it, and a question's id, as
// `task asks` gives it: digits, or p and letters and digits for a permission
// prompt. The letters are spelled out, so that no locale lets more through.
const CARD = /^[A-Za-z][A-Za-z0-9]*-[0-9]+$/;
const QUESTION = /^[A-Za-z0-9]+$/;
// A machine's name, as machine_valid in cli/lib/machine.sh takes it:
// letters, digits, ., _ and -, at most 40 of them.
const MACHINE_NAME = /^[A-Za-z0-9._-]{1,40}$/;
// The answers taken only with "confirmed": true, which the page sends once
// the human has confirmed what each covers: a merge, which merges each of
// the card's open pull requests, and a permission prompt's allow from now
// on, which adds the rules its suggestions name. view.js has them too.
const CONFIRM = new Set(["merge", "allow from now on"]);
// A control character `task answer` and `task tell` refuse: any but a tab or
// a line break.
const CONTROL = /[\u0000-\u0008\u000b-\u001f\u007f]/;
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
const MACHINE = MACHINE_NAME.test(given("--machine") ?? "") ? given("--machine") : "";
// The Mac's own Tailscale login, or empty, when ocnus web gave none.
const LOGIN = String(given("--login") ?? "");
// The other machines, as the last `ocnus web machines --json` that ended
// well gave them, each {machine, url}, or null before one has
// (machinesKnown): where the relay looks a machine up.
let known = null;

// The first line of output, then the exit code, once it is written: a pipe's
// output is written later on macOS, and an exit at once would lose it.
function first(line, code) {
  process.stdout.write(`${line}\n`, () => {
    if (code !== undefined) process.exit(code);
  });
}

if (!Number.isInteger(PORT) || PORT < 0 || PORT > 65535 || !OCNUS || !NAME || !MACHINE) {
  first("failed usage: node web/server.mjs --port <port> --ocnus <path of cli/ocnus> --host <name> --machine <this machine's name>", 2);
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

// Whether a request is the Mac's own, as its Host, `host`, and its headers
// say: one tailscale serve passed on from a device signed in to the tailnet
// with the Mac's own login, LOGIN, when ocnus web gave one; or one made on the
// Mac itself, to 127.0.0.1 or localhost at the port, with neither the header
// of a login nor X-Forwarded-For, which tailscale serve sets on every request
// it passes on.
function macOwn(req, host, port) {
  const login = req.headers[LOGIN_HEADER];
  if (LOGIN !== "" && login === LOGIN) return true;
  return [`${HOST}:${port}`, `localhost:${port}`].includes(host) && login === undefined && req.headers[FORWARDED] === undefined;
}

// Why a request that is not the Mac's own (macOwn) is refused what only the
// Mac's own login does, `does`, as "sees the agent's terminal", as the
// card's view shows it.
function notMacOwn(req, does) {
  const login = req.headers[LOGIN_HEADER];
  const why = typeof login === "string" && login !== ""
    ? (LOGIN === "" ? `Tailscale gave ocnus web no login for the Mac, and this device is signed in as ${login}`
      : `this device is signed in to the tailnet as ${login}`)
    : req.headers[FORWARDED] !== undefined ? "this request came through the tailnet with no login, as from a tagged device"
      : "this request came with no login";
  return `only the Mac, or a device signed in to the tailnet with the Mac's own Tailscale login, ${does}, and ${why}.`;
}

async function handle(req, res, port, running) {
  const host = String(req.headers.host ?? "").toLowerCase();
  if (!ours(host, port)) return json(res, 403, { error: `this server answers to ${NAME} alone, not to ${host || "no name"}.` });
  const path = String(req.url ?? "").split("?")[0];
  if (path.startsWith("/api/")) {
    if (req.headers[HEADER] !== "1") return json(res, 403, { error: "a request to /api/ has to carry the header X-Ocnus-Web: 1." });
    const other = otherMachine(req);
    if (other !== null) {
      if (typeof other !== "string") return json(res, 400, other);
      if (req.method !== "GET" || !RELAYED.has(path)) {
        return json(res, 400, { error: `only GET /api/asks, /api/cards, /api/log, /api/card and /api/brief are read for another machine, so ${req.method} ${path} for ${other} is refused. Nothing was run.` });
      }
      return relayRoute(req, res, path, other, running);
    }
    if (path === ANSWER) return answerRoute(req, res, host, running);
    if (path === TELL) return tellRoute(req, res, host, port);
    if (ACTIONS.has(path)) return actionRoute(req, res, host, path, running);
    if (!ROUTES.has(path) && ![CARD_ROUTE, BRIEF, SCREEN, MACHINE_ROUTE, HOST_ROUTE].includes(path)) return json(res, 404, { error: `there is no ${path}.` });
    if (req.method !== "GET") return json(res, 405, { error: `${path} answers GET alone.` }, { Allow: "GET" });
    if (path === MACHINE_ROUTE) return json(res, 200, { machine: MACHINE, shares: SHARES });
    if (path === SCREEN && !macOwn(req, host, port)) return json(res, 403, { error: notMacOwn(req, "sees the agent's terminal") });
    if (path === CARD_ROUTE || path === BRIEF || path === SCREEN) return cardRoute(req, res, path, running);
    const work = path === HOST_ROUTE ? readings : path === MACHINES_ROUTE ? listMachines : () => run(ROUTES.get(path), RUN_TIMEOUT_MS).then(jsonOf);
    const { status, body } = await once(path, running, work);
    res.writeHead(status, { ...SAFE, "Content-Type": "application/json; charset=utf-8" });
    return res.end(body);
  }
  if (req.method !== "GET" && req.method !== "HEAD") return json(res, 405, { error: `${path} answers GET alone.` }, { Allow: "GET, HEAD" });
  let at = null;
  let type = null;
  if (MOD_FILES.has(path)) [at, type] = [MOD_FILES.get(path), "js"];
  else {
    const file = FILE.exec(path === "/" ? "/index.html" : path);
    if (file) [at, type] = [join(PAGE, `${file[1]}.${file[2]}`), file[2]];
  }
  const data = at ? await readFile(at).catch(() => null) : null;
  if (!data) return json(res, 404, { error: `there is no ${path}.` });
  res.writeHead(200, { ...SAFE, "Content-Type": TYPES.get(type) });
  return res.end(data);
}

function json(res, status, value, more = {}) {
  res.writeHead(status, { ...SAFE, ...more, "Content-Type": "application/json; charset=utf-8" });
  res.end(`${JSON.stringify(value)}\n`);
}

// What `work` answers, as {status, body}, run once for every request with
// the same key that comes before it ends: a route's, a card's view's, or a
// relayed read's, "<route> <machine>".
function once(key, running, work) {
  if (!running.has(key)) {
    running.set(key, work().then((r) => {
      running.delete(key);
      return r;
    }));
  }
  return running.get(key);
}

// ocnus's output as it is, when it ended well with JSON, or what it said.
// A command that exits non-zero with its answer on stdout as a JSON object,
// as `task brief --json` does with why there is no brief, gave that answer,
// which is passed through as it is, as the Needs you mod reads it, and not
// taken for what went wrong.
function jsonOf(r) {
  if (r.error !== undefined) return r.answer !== undefined ? { status: 200, body: r.answer } : failed(r.error);
  try {
    JSON.parse(r.stdout);
    return { status: 200, body: r.stdout };
  } catch {
    return failed("ocnus did not answer with JSON.");
  }
}

const failed = (error) => ({ status: 502, body: `${JSON.stringify({ error })}\n` });

// Run the copy of cli/ocnus with the arguments, with no shell, for at most
// `timeout` ms: {stdout} when it ends well, or {error} with what it said,
// without the name it starts its errors with, and answer, its stdout, when
// that is a JSON object all the same (objectOf). Each run is named web, as
// OCNUS_CALLER, which `ocnus linear usage` counts its Linear requests under
// (see guide/linear-requests.md), whoever started the server. A relay to
// another machine is counted by that machine's own server.
function run(args, timeout) {
  const env = { ...process.env, OCNUS_CALLER: "web" };
  return new Promise((resolve) => {
    try {
      execFile(OCNUS, args, { timeout, maxBuffer: MAX_BYTES, encoding: "utf8", env }, (err, stdout, stderr) => {
        if (!err) return resolve({ stdout });
        if (err.code === "ERR_CHILD_PROCESS_STDIO_MAXBUFFER") return resolve({ error: `ocnus answered with more than ${MAX_BYTES / 1024 / 1024} MB.` });
        if (err.killed) return resolve({ error: `ocnus did not answer within ${timeout / 1000}s.` });
        const said = (String(stderr ?? "").trim() || String(stdout ?? "").trim()).replace(/^ocnus: /, "");
        const answer = objectOf(stdout) ? String(stdout) : undefined;
        return resolve({ error: said || `ocnus could not be run: ${err.message}`, answer });
      });
    } catch (e) {
      resolve({ error: `ocnus could not be run: ${e?.message ?? e}` });
    }
  });
}

// Whether ocnus's output is one JSON object, as a command's answer with
// --json is.
function objectOf(text) {
  try {
    const v = JSON.parse(String(text ?? ""));
    return Boolean(v) && typeof v === "object" && !Array.isArray(v);
  } catch {
    return false;
  }
}

// The body of a POST to `path`, as text, once it has passed the checks every
// POST has: that it is a POST, from this server's own page, as its Origin
// says, sent as JSON and no bigger than MAX_BODY; and, unless the route
// `relays` it to the machine it names, as an answer, a start, a resume and a
// close are (relayPost), naming no other machine (bodyMachine), since what
// it runs is run on this machine alone, as a message is. Else null, once it
// has answered with why not, calling the request `what`, and ending with
// `nothing`, which says that nothing was done.
async function posted(req, res, host, path, what, nothing, relays = false) {
  let refused = null;
  if (req.method !== "POST") refused = [405, `${path} answers POST alone.`, { Allow: "POST" }];
  else if (!sameSite(req.headers.origin, host)) refused = [403, `${what} from another site's page is refused. ${nothing}`];
  else if (String(req.headers["content-type"] ?? "").split(";")[0].trim().toLowerCase() !== "application/json") {
    refused = [415, `${path} takes JSON alone. ${nothing}`];
  }
  if (refused) {
    json(res, refused[0], { error: refused[1] }, refused[2]);
    return null;
  }
  const text = await bodyOf(req);
  if (text === null) {
    json(res, 413, { error: `${what} holds ${MAX_BODY / 1024} KB at most. ${nothing}` });
    return null;
  }
  const other = relays ? null : bodyMachine(text);
  if (other !== null) {
    json(res, 400, { error: `this page's server runs ${what} on ${MACHINE} alone, and this one names ${other}: make it on that machine's own page. ${nothing}` });
    return null;
  }
  return text;
}

// The machine a POST's body names in its "machine", when that is not this
// one, as text, or null when it names none or this one, or the body is not a
// JSON object, which each route refuses itself.
function bodyMachine(text) {
  let v;
  try {
    v = JSON.parse(text);
  } catch {
    return null;
  }
  if (!v || typeof v !== "object" || Array.isArray(v) || !Object.prototype.hasOwnProperty.call(v, "machine") || v.machine === MACHINE) return null;
  return typeof v.machine === "string" ? v.machine : JSON.stringify(v.machine);
}

// The machine a request's query names in its machine, when that is not this
// one: its name, or null when it names none or this one, or {error} with why
// when it names more than one, or one no machine may have.
function otherMachine(req) {
  const named = new URLSearchParams(String(req.url ?? "").split("?").slice(1).join("?")).getAll("machine");
  if (!named.length) return null;
  if (named.length > 1) return { error: "a request names one machine at most. Nothing was run." };
  if (!MACHINE_NAME.test(named[0])) return { error: `'${named[0]}' is not a machine's name. Nothing was run.` };
  return named[0] === MACHINE ? null : named[0];
}

// GET /api/machines's work: what `ocnus web machines --json` printed, as
// {status, body}, kept as the machines the relay knows (known) when it
// ended well with them.
function listMachines() {
  return run(ROUTES.get(MACHINES_ROUTE), RUN_TIMEOUT_MS).then(jsonOf).then((r) => {
    if (r.status === 200) {
      try {
        const list = JSON.parse(r.body)?.machines;
        if (Array.isArray(list)) {
          known = list.filter((m) => m && typeof m === "object" && typeof m.machine === "string" && typeof m.url === "string")
            .map((m) => ({ machine: m.machine, url: m.url }));
        }
      } catch {
        // jsonOf answered 200 for JSON alone.
      }
    }
    return r;
  });
}

// Where the other machine `name` is, {machine, url}, as the last `ocnus web
// machines --json` gave it, or as a run of it gives it now, through once,
// with any read of /api/machines under way, when that one did not name it;
// else {status, error}: 400 when web machines does not list it, or 502 with
// what ocnus said when it failed.
async function machinesKnown(name, running) {
  const find = () => known?.find((m) => m.machine === name) ?? null;
  let listed = null;
  if (!find()) listed = await once(MACHINES_ROUTE, running, listMachines);
  const found = find();
  if (found) return found;
  if (listed && listed.status !== 200) {
    let said = "";
    try {
      said = JSON.parse(listed.body).error;
    } catch {
      said = "ocnus did not answer with JSON.";
    }
    return { status: 502, error: `the machines on the tailnet could not be listed, so nothing was asked of ${name}: ${said}` };
  }
  return { status: 400, error: `no machine called ${name} has been found on the tailnet, so nothing was asked of it.` };
}

// What a relayed read of `path` asks the other machine with after the path:
// for /api/card and /api/brief, the request's space and card, and for
// /api/brief refresh=1 when it asked for a new brief, as "?<query>", which
// that machine's server checks as it checks its own page's; for any other
// route, nothing. Its machine is never passed on, so that a relay is never
// relayed again.
function relayQuery(req, path) {
  if (path !== CARD_ROUTE && path !== BRIEF) return "";
  const asked = new URLSearchParams(String(req.url ?? "").split("?").slice(1).join("?"));
  const query = new URLSearchParams({ space: asked.get("space") ?? "", card: asked.get("card") ?? "" });
  if (path === BRIEF && asked.get("refresh") === "1") query.set("refresh", "1");
  return `?${query}`;
}

// GET /api/asks, /api/cards, /api/log, /api/card or /api/brief for another
// machine, `name`: what that machine answered at the address web machines
// gives it, as it is, its status and its body, through once, keyed by the
// route, the query passed on (relayQuery) and the machine, so that two
// cards' views read of one machine are never taken for each other.
async function relayRoute(req, res, path, name, running) {
  const mark = { [RELAY_HEADER]: name, [SHARES_HEADER]: String(SHARES) };
  const found = await addressOf(name, running);
  if (found.error !== undefined) return json(res, found.status, { error: found.error }, mark);
  const asked = `${path}${relayQuery(req, path)}`;
  const wait = path === BRIEF ? BRIEF_RELAY_MS : RELAY_MS;
  const { status, body } = await once(`${asked} ${name}`, running, () => relay(found.url, asked, name, wait));
  res.writeHead(status, { ...SAFE, ...mark, "Content-Type": "application/json; charset=utf-8" });
  return res.end(body);
}

// Where the other machine `name` is, {machine, url}, as machinesKnown finds
// it, at an address the relay takes, TAILNET_PAGE or MAC_PAGE, or else
// {status, error}, which ends with what was asked of it: nothing.
async function addressOf(name, running) {
  const found = await machinesKnown(name, running);
  if (found.error !== undefined) return found;
  if (!TAILNET_PAGE.test(found.url) && !MAC_PAGE.test(found.url)) {
    return { status: 502, error: `ocnus web machines gave ${name} an address the page's server does not take, ${found.url}, so nothing was asked of it.` };
  }
  return found;
}

// POST `path`, an answer, a start, a resume or a close, whose body, `text`,
// names another machine, `other`, as bodyMachine gives it: the body passed
// on, as it came, to that machine's own server, at the address web machines
// gives it (addressOf), with the page's header and RELAYED_BY, and what that
// machine answered answered as it is, its status and its body, so that what
// it runs is run on that machine, which holds the card, and its ocnus
// refuses a card another machine has taken. It waits for that machine as
// long as that machine's server waits for its ocnus, `wait`, and 10s more.
// A name no machine may have, a machine web machines does not list, and a
// POST passed on here already, which names a machine this one is not, are
// refused with 400 and why, with nothing sent to anyone. Each is a request
// of its own, never one run once (once) for several, as a read is.
async function relayPost(req, res, path, other, text, wait, running) {
  const mark = { [RELAY_HEADER]: other, [SHARES_HEADER]: String(SHARES) };
  if (!MACHINE_NAME.test(other)) return json(res, 400, { error: `'${other}' is not a machine's name. Nothing was sent.` }, mark);
  if (req.headers[RELAYED_BY] !== undefined) {
    const by = String(req.headers[RELAYED_BY]);
    return json(res, 400, { error: `${by}'s page passed this on to ${MACHINE} for ${other}, which ${MACHINE} is not, and it is passed on once at most. Nothing was sent.` }, mark);
  }
  const found = await addressOf(other, running);
  if (found.error !== undefined) return json(res, found.status, { error: found.error }, mark);
  const { status, body } = await relay(found.url, path, other, wait + 10000, text);
  res.writeHead(status, { ...SAFE, ...mark, "Content-Type": "application/json; charset=utf-8" });
  return res.end(body);
}

// Why a connection to another machine failed, from the error Node gave it.
function unreached(e) {
  const code = e?.code ?? "";
  if (code === "ECONNREFUSED") return "its page refused the connection";
  if (code === "ENOTFOUND" || code === "EAI_AGAIN") return "its name on the tailnet could not be found";
  if (code === "EHOSTUNREACH" || code === "ENETUNREACH" || code === "EHOSTDOWN") return "its address could not be reached";
  if (code === "ECONNRESET") return "the connection was cut";
  return String(e?.message ?? e);
}

// Ask another machine, `name`, at its address, `base`, for `path`, with the
// page's header and the query relayQuery gave, naming no machine, so that
// what it answers is its own: {status, body}, what it answered, as it is. A
// fresh connection each time, so that one left open from before is never
// taken for one made now. 504 and "reach": false when it does not connect
// within CONNECT_MS, or cannot; 504 when it has connected but not answered
// within `wait` ms, or the connection ends before its answer has; 502 for an
// answer over MAX_BYTES. With `sent`, a body, it is a POST of that body, as
// JSON, with RELAYED_BY naming this machine; "reach": false then says that
// nothing was sent, and an answer that does not come, that what was sent
// may have been done all the same.
function relay(base, path, name, wait, sent = null) {
  const post = sent !== null;
  return new Promise((resolve) => {
    let ended = false;
    let connected = false;
    let req = null;
    const timers = [];
    const end = (status, value) => {
      if (ended) return;
      ended = true;
      timers.forEach(clearTimeout);
      req?.destroy();
      resolve({ status, body: typeof value === "string" ? value : `${JSON.stringify(value)}\n` });
    };
    const out = (why) => end(504, { error: `${name} is out of reach: ${why}.${post ? " Nothing was sent." : ""}`, reach: false });
    const late = (why) => end(504, {
      error: `${name} did not answer${why ? `: ${why}` : ` within ${wait / 1000}s`}.${post ? " What was sent may have been done there all the same." : ""}`,
    });
    try {
      const target = new URL(path, base);
      const client = target.protocol === "https:" ? https : http;
      const headers = post
        ? { "X-Ocnus-Web": "1", "Content-Type": "application/json", "Content-Length": Buffer.byteLength(sent), [RELAYED_BY]: MACHINE }
        : { "X-Ocnus-Web": "1" };
      req = client.request(target, { method: post ? "POST" : "GET", headers, agent: false }, (r) => {
        const chunks = [];
        let size = 0;
        r.on("data", (chunk) => {
          size += chunk.length;
          if (size > MAX_BYTES) end(502, { error: `${name} answered with more than ${MAX_BYTES / 1024 / 1024} MB.` });
          else chunks.push(chunk);
        });
        r.on("end", () => end(r.statusCode ?? 502, Buffer.concat(chunks).toString("utf8")));
        r.on("error", (e) => late(unreached(e)));
        r.on("aborted", () => late("the connection was cut"));
      });
      req.on("socket", (s) => {
        const on = () => {
          connected = true;
        };
        s.once("connect", on);
        s.once("secureConnect", on);
      });
      req.on("error", (e) => (connected ? late(unreached(e)) : out(unreached(e))));
      timers.push(setTimeout(() => {
        if (!connected) out(`it did not connect within ${CONNECT_MS / 1000}s`);
      }, CONNECT_MS));
      timers.push(setTimeout(() => late(""), wait));
      req.end(post ? sent : undefined);
    } catch (e) {
      out(String(e?.message ?? e));
    }
  });
}

// POST /api/answer: answer a question with `ocnus task answer`, once the
// request has passed every check, while nothing else runs for the card, and
// say what ocnus said. The card is taken as soon as the request is read, as
// actionRoute takes it, since an answer may resume the card's session, and
// let go once task answer has ended, which run() sees to within
// ANSWER_TIMEOUT_MS. An answer whose body names another machine is passed on
// to that machine's server (relayPost), which runs it there.
async function answerRoute(req, res, host, running) {
  const text = await posted(req, res, host, ANSWER, "an answer", "Nothing was sent.", true);
  if (text === null) return;
  const asked = questionOf(text);
  if (typeof asked === "string") return json(res, 400, { error: asked });
  const other = bodyMachine(text);
  if (other !== null) return relayPost(req, res, ANSWER, other, text, ANSWER_TIMEOUT_MS, running);
  const key = take(asked.space, asked.card, "an answer");
  if (typeof key !== "string") return json(res, 409, { error: `${key.error} Nothing was sent.` });
  try {
    const unknown = await unknownSpace(asked.space, " Nothing was sent.");
    if (unknown) return json(res, unknown.status, { error: unknown.error });
    const r = await run(["task", "answer", asked.space, asked.card, asked.question, asked.answer], ANSWER_TIMEOUT_MS);
    if (r.error !== undefined) return json(res, 502, { error: r.error });
    return json(res, 200, { said: r.stdout.trim() });
  } finally {
    acting.delete(key);
  }
}

// POST /api/tell: type the human's message into the card's agent's tab with
// `ocnus task tell`, for the Mac's own login alone (macOwn), checked before
// anything else of the request is read, once the request has passed every
// check an answer passes, while nothing else runs for the card, and say what
// ocnus said. The card is taken as an answer takes it, and let go once task
// tell has ended, which run() sees to within ANSWER_TIMEOUT_MS.
async function tellRoute(req, res, host, port) {
  if (!macOwn(req, host, port)) return json(res, 403, { error: `${notMacOwn(req, "sends a card's agent a message")} Nothing was typed.` });
  const text = await posted(req, res, host, TELL, "a message", "Nothing was typed.");
  if (text === null) return;
  const told = messageOf(text);
  if (typeof told === "string") return json(res, 400, { error: told });
  const key = take(told.space, told.card, "a message");
  if (typeof key !== "string") return json(res, 409, { error: `${key.error} Nothing was typed.` });
  try {
    const unknown = await unknownSpace(told.space, " Nothing was typed.");
    if (unknown) return json(res, unknown.status, { error: unknown.error });
    const r = await run(["task", "tell", told.space, told.card, told.text], ANSWER_TIMEOUT_MS);
    if (r.error !== undefined) return json(res, 502, { error: r.error });
    return json(res, 200, { said: r.stdout.trim() });
  } finally {
    acting.delete(key);
  }
}

// Take the card for what is about to run for it, `what`, such as "a start"
// or "an answer", and give its key in `acting`, or {error} saying what runs
// for it already. Nothing is waited for, so that of two requests for one
// card, only the first takes it.
function take(space, card, what) {
  const key = `${space}/${card.toUpperCase()}`;
  if (acting.has(key)) return { error: `${acting.get(key)} of ${card} is under way already, from this page or another.` };
  acting.set(key, what);
  return key;
}

// POST /api/start, /api/resume and /api/close: run what the route runs for
// the card, once the request has passed every check, while nothing else runs
// for the card, an answer among them, and once the log says the card list offers it, and say what
// ocnus said. The card is taken as soon as its request is read, before
// anything is waited for, so that two requests for it cannot both pass, and
// let go once what runs for it has ended. One whose body names another
// machine is passed on to that machine's server (relayPost), which runs it
// there, by these same rules.
async function actionRoute(req, res, host, path, running) {
  const action = ACTIONS.get(path);
  const text = await posted(req, res, host, path, action.what, "Nothing was run.", true);
  if (text === null) return;
  const target = targetOf(text);
  if (typeof target === "string") return json(res, 400, { error: target });
  const other = bodyMachine(text);
  if (other !== null) return relayPost(req, res, path, other, text, action.timeout, running);
  const key = take(target.space, target.card, action.what);
  if (typeof key !== "string") return json(res, 409, { error: `${key.error} Nothing was run.` });
  let ended = Promise.resolve();
  try {
    const unknown = await unknownSpace(target.space, " Nothing was run.");
    if (unknown) return json(res, unknown.status, { error: unknown.error });
    const log = await run(["task", "log", target.space, "--json"], RUN_TIMEOUT_MS);
    if (log.error !== undefined) return json(res, 502, { error: log.error });
    const c = loggedCard(log.stdout, target.card);
    if (c === null) return json(res, 502, { error: "ocnus did not give the space's hand-offs as JSON. Nothing was run." });
    const refused = action.refuses(c, target.card);
    if (refused) return json(res, 409, { error: `${refused} Nothing was run.` });
    const going = runOn(action.args(target.space, target.card), action.timeout);
    ended = going.ended;
    const r = await going.result;
    if (r.going) {
      return json(res, 504, { error: `ocnus has not ended within ${action.timeout / 1000}s, so it may still be ${action.doing} ${target.card}. Another start, resume or close of ${target.card} is refused until it has ended.` });
    }
    if (r.error !== undefined) return json(res, 502, { error: r.error });
    return json(res, 200, { said: r.stdout.trim() });
  } finally {
    ended.then(() => acting.delete(key));
  }
}

// The card as `task log <space> --json` gives it, by its ID in any case, or
// undefined when the space's log has no hand-offs of it; null when what ocnus
// printed is not the space's log.
function loggedCard(text, card) {
  let v;
  try {
    v = JSON.parse(text);
  } catch {
    return null;
  }
  if (!v || typeof v !== "object" || !Array.isArray(v.cards)) return null;
  const id = card.toUpperCase();
  return v.cards.find((c) => typeof c?.card === "string" && c.card.toUpperCase() === id);
}

// Run the copy of cli/ocnus with the arguments, as run() does, for up to
// ACTION_LIMIT_MS, and answer after `timeout` all the same: result is what
// run() gives, or {going: true} once `timeout` has passed with ocnus still
// running, and ended settles once it has ended, however long after that.
function runOn(args, timeout) {
  const ended = run(args, ACTION_LIMIT_MS);
  const result = new Promise((resolve) => {
    const timer = setTimeout(() => resolve({ going: true }), timeout);
    ended.then((r) => {
      clearTimeout(timer);
      resolve(r);
    });
  });
  return { result, ended };
}

// The space and the card a start's, a resume's or a close's body gives,
// {space, card}, or what is wrong with it, as text.
function targetOf(text) {
  let v;
  try {
    v = JSON.parse(text);
  } catch {
    return "what was sent is not JSON. Nothing was run.";
  }
  if (!v || typeof v !== "object" || Array.isArray(v) || typeof v.space !== "string" || typeof v.card !== "string") {
    return 'a start, a resume or a close gives "space" and "card", each as text. Nothing was run.';
  }
  if (!CARD.test(v.card)) return `'${v.card}' is not a card ID like ABC-122. Nothing was run.`;
  return { space: v.space, card: v.card };
}

// Whether `ocnus space ls --json` lists the space: null when it does, else
// {status, error} with why not, which ends with `after`.
async function unknownSpace(space, after = "") {
  const spaces = await run(["space", "ls", "--json"], RUN_TIMEOUT_MS);
  if (spaces.error !== undefined) return { status: 502, error: spaces.error };
  let names;
  try {
    names = JSON.parse(spaces.stdout).spaces.map((p) => p?.name);
  } catch {
    return { status: 502, error: `ocnus did not list its spaces as JSON.${after}` };
  }
  if (!names.includes(space)) return { status: 400, error: `there is no ocnus space called '${space}'.${after}` };
  return null;
}

// GET /api/host's answer, as {status, body}: 200, with the machine's name,
// its CPU and its memory, as host.mjs reads them, each with why in place of
// a reading it could not give, and what `tests ls --json` printed, or what
// it said when it failed. The readings and tests ls run side by side.
function readings() {
  const host = readHost(runTool).catch((e) => {
    const error = `the readings failed: ${e?.message ?? e}`;
    return { cpu: { error }, memory: { error } };
  });
  return Promise.all([host, run(["tests", "ls", "--json"], RUN_TIMEOUT_MS)]).then(([h, r]) => ({
    status: 200,
    body: `{"machine":${JSON.stringify(MACHINE)},"cpu":${JSON.stringify(h.cpu)},"memory":${JSON.stringify(h.memory)},"tests":${jsonOf(r).body.trim()}}\n`,
  }));
}

// GET /api/card, /api/brief and /api/screen: what the card's view reads,
// its brief, or what its agent's terminal shows, once the card is a card's
// ID and `space ls` lists the space. /api/card answers 200 with each
// command's output, or what it said, by its name. handle has let only the
// Mac's own request through to /api/screen (macOwn).
async function cardRoute(req, res, path, running) {
  const query = new URLSearchParams(String(req.url ?? "").split("?").slice(1).join("?"));
  const space = query.get("space") ?? "";
  const card = query.get("card") ?? "";
  if (!CARD.test(card)) return json(res, 400, { error: `'${card}' is not a card ID like ABC-122.` });
  const unknown = await unknownSpace(space);
  if (unknown) return json(res, unknown.status, { error: unknown.error });
  let key;
  let work;
  if (path === BRIEF) {
    const refresh = query.get("refresh") === "1";
    key = `${path} ${space} ${card}${refresh ? " refresh" : ""}`;
    const args = ["task", "brief", space, card, "--json", ...(refresh ? ["--refresh"] : [])];
    work = () => run(args, BRIEF_TIMEOUT_MS).then(jsonOf);
  } else if (path === SCREEN) {
    key = `${path} ${space} ${card}`;
    work = () => run(["task", "screen", space, card, "--json"], RUN_TIMEOUT_MS).then(jsonOf);
  } else {
    key = `${path} ${space} ${card}`;
    work = () => Promise.all([
      run(["task", "log", space, card, "--json"], RUN_TIMEOUT_MS),
      run(["task", "events", space, card, "--json"], RUN_TIMEOUT_MS),
      run(["linear", "read", card, "--json"], RUN_TIMEOUT_MS),
    ]).then((parts) => {
      const [log, events, linear] = parts.map((r) => jsonOf(r).body.trim());
      return { status: 200, body: `{"log":${log},"events":${events},"linear":${linear}}\n` };
    });
  }
  const { status, body } = await once(key, running, work);
  res.writeHead(status, { ...SAFE, "Content-Type": "application/json; charset=utf-8" });
  return res.end(body);
}

// Whether a request's Origin, when it has one, is this server at the name
// its Host gives, as the page's own is: https at the tailnet name, which
// tailscale serve answers at, or http at 127.0.0.1 or localhost and the
// port. "null" and anything that is not a URL are not.
function sameSite(origin, host) {
  if (origin === undefined) return true;
  const own = host === NAME || host === `${NAME}:443` ? `https://${NAME}` : `http://${host}`;
  try {
    return new URL(String(origin)).origin === own;
  } catch {
    return false;
  }
}

// The request's body as text, or null when it holds more than MAX_BODY,
// which is read to its end and dropped.
function bodyOf(req) {
  return new Promise((resolve, reject) => {
    const chunks = [];
    let size = 0;
    req.on("data", (chunk) => {
      size += chunk.length;
      if (size <= MAX_BODY) chunks.push(chunk);
    });
    req.on("end", () => resolve(size > MAX_BODY ? null : Buffer.concat(chunks).toString("utf8")));
    req.on("error", reject);
  });
}

// The question and the answer a request's body gives,
// {space, card, question, answer}, with the spaces around the answer left
// out, or what is wrong with it, as text. An answer of CONFIRM, however it is
// spaced or capitalized, is taken only with "confirmed": true, and goes to
// task answer as CONFIRM has it.
function questionOf(text) {
  let v;
  try {
    v = JSON.parse(text);
  } catch {
    return "what was sent is not JSON. Nothing was sent.";
  }
  const fields = ["space", "card", "question", "answer"];
  if (!v || typeof v !== "object" || Array.isArray(v) || !fields.every((f) => typeof v[f] === "string")) {
    return 'an answer gives "space", "card", "question" and "answer", each as text. Nothing was sent.';
  }
  if (!CARD.test(v.card)) return `'${v.card}' is not a card ID like ABC-122. Nothing was sent.`;
  if (!QUESTION.test(v.question)) return `'${v.question}' is not a question's id. Nothing was sent.`;
  let answer = v.answer.trim();
  if (!answer) return "the answer is empty. Nothing was sent.";
  if (CONTROL.test(answer)) return "the answer has a control character in it. Give plain text. Nothing was sent.";
  const plain = answer.replace(/\s+/g, " ").toLowerCase();
  if (CONFIRM.has(plain)) {
    if (v.confirmed !== true) {
      return `${answer} is taken only once it is confirmed, with "confirmed": true, as the page sends it once you confirm what it covers. Nothing was sent.`;
    }
    answer = plain;
  }
  return { space: v.space, card: v.card, question: v.question, answer };
}

// The space, the card and the message a message's body gives, {space, card,
// text}, the text without the spaces and line breaks around it, or what is
// wrong with it, as text.
function messageOf(body) {
  let v;
  try {
    v = JSON.parse(body);
  } catch {
    return "what was sent is not JSON. Nothing was typed.";
  }
  if (!v || typeof v !== "object" || Array.isArray(v) || !["space", "card", "text"].every((f) => typeof v[f] === "string")) {
    return 'a message gives "space", "card" and "text", each as text. Nothing was typed.';
  }
  if (!CARD.test(v.card)) return `'${v.card}' is not a card ID like ABC-122. Nothing was typed.`;
  const text = v.text.trim();
  if (!text) return "the message is empty. Nothing was typed.";
  if (CONTROL.test(text)) return "the message has a control character in it. Give plain text. Nothing was typed.";
  return { space: v.space, card: v.card, text };
}
