// The web page's own code. Before anything else, it reads the name of the
// machine that serves it, which `ocnus install` gave it, from /api/machine,
// and reads it again every ASKS_MS until it has it, then shows it at the top
// of the page, above every view alike, and in the page's title (view.js's
// pageTitle), so that pages from two machines are not taken for each other.
//
// Under the top, a main pane shows one view at a time: the questions, at the
// page's bare address, which the page opens on; the cards, at #cards; the
// machine's strip, at #machine; and a card's view, at the card's own
// address (show). Beside it, the sidebar (view.js's sideHtml) holds an
// entry for the questions, Needs you, with how many wait, one for the cards
// and one named for the machine, the one the main pane shows marked. A tap
// on Cards or the machine's entry opens its view at its address, pushed onto
// the browser's history, so that its back goes back to what showed before,
// and one on Needs you goes back to the questions (back). In a window from
// 1024 pixels, view.js's WIDE, which style.css's @media block lays out as a
// grid, the sidebar always shows beside the main pane, each scrolling on its
// own. Below it, as on a phone, the sidebar is a drawer, off the screen and
// inert until the menu button at the top opens it, or a swipe right from
// just in from the left edge, over a scrim; a tap on the scrim or on an
// entry closes it, and so do a swipe left and the window crossing WIDE
// (drawDrawer). A window with no matchMedia counts as narrow.
//
// The machine's view is its strip, from /api/host: its CPU and memory,
// which view.js writes with the CPU and Memory mods' reading.js, served as
// /cpu.js and /memory.js, as Herdr writes them, and one line of its test
// runs, which a tap opens to a row for each run and a second tap folds
// (view.js's hostStrip). It is read every HOST_MS from when the last read
// started, as the questions are, and at once when the page shows again, and
// what was opened stays open across the reads. A read that fails says so in
// the strip's place, for the CPU, the memory and the test runs alike, and
// leaves the rest of the page alone.
//
// /cpu.js and /memory.js are imported once the page runs, not with its own
// code: a server that `ocnus web start` began before `ocnus update` brought
// them still serves this page from disk, but not them, and an import of
// them with the page's code would stop all of it. Without them the strip
// says the CPU and the memory could not be read, and to restart ocnus web,
// and each read of the strip tries them again until they load.
//
// Beside the name, a button for each other machine whose ocnus page has
// been found on the tailnet, from /api/machines (view.js's machineLinks),
// which goes to that page in the same tab, or, while that page does not
// serve, shows the machine dimmed and goes nowhere. It is read as the page
// starts, every MACHINES_MS from when the last read started, and at once
// when the page shows again. A read that fails, or no other machine, shows
// no buttons, and leaves the rest of the page alone.
//
// Its questions and its cards are every machine's: from what /api/machines
// gives, the page reads each other machine whose page serves and shares its
// work as this page reads it (view.js's readable), and keeps each one's
// questions, cards and log, from /api/asks, /api/cards and /api/log with
// ?machine=<name>, which the page's server relays to that machine's own
// server (server.mjs). It reads them only while its own server's
// /api/machine gives the shares this page reads with, which it reads again
// with each read of /api/machines while it does not, and it takes another
// machine's answer only when its server marks it as relayed for that
// machine, with the shares this page reads with, so that a server restarted
// under the open page that shares another way is found at its next answer:
// a server started before ocnus update serves this page from disk, but
// relays nothing, and would answer each read with this machine's own, so
// each other machine has a line saying to restart ocnus web, and once that
// server is restarted, the next read of /api/machines finds it relays, and
// reads them, with no reload. It draws
// them merged with its own (view.js's merged) into one list of questions,
// each naming its machine, and one list of cards under each space's name,
// each row naming the machine that holds its card, and a card no machine
// holds listed once. Another machine's question is answered, and its row
// started, resumed or closed, as the page's own are, each sent with its
// machine, which the page's server passes on to that machine's own server,
// so that it runs on the machine that holds the card. Each
// machine's questions and cards of a card another machine holds, by that
// machine's own cards, are left out, so a card comes from the machine that
// holds it alone. A machine found that is not read, as one whose page does
// not serve or whose ocnus is too old to share its work, and one whose read
// failed, has a line at the top of the list and of the cards
// (view.js's offLines). A read that answers "reach": false, as for a machine
// out of reach, drops that machine's questions, cards and log until a later
// read of it ends well, so that its line shows in their place. When a read
// of /api/machines changes the machines read, each is read again at once.
//
// A card that another machine holds in Linear, or has released there, as
// /api/cards says, is that machine's. A tap on its row, which names that
// machine, opens its view as that machine has it, at the address
// #card/<machine>/<space>/<card>: its text, its log and its events and its
// brief, Refresh among them, are read from that machine, with ?machine=, which
// the page's server relays to that machine's own server, as soon as the page
// reads that machine, and its terminal is never read, since it shows on that
// machine's own page alone, as the view says. Opened without its machine, as
// at an address from before, a card's view of one says only which machine
// holds it (view.js's awayOf), and reads nothing of it, as an open card no
// machine holds that only other machines list does, saying which list it,
// and so does the view at an address naming a machine the page does not
// read, saying so. One held by a machine the page does not read has no row,
// and its questions are left out. Where ocnus
// refused an answer, a start, a resume or a close because another machine
// has taken the card since the page last read it, what it said stays on the
// page in the card's place.
//
// It reads the questions from the server every ASKS_MS, where the cards
// stand every LOG_MS and the cards' titles every CARDS_MS, the page's own
// and each other machine's side by side, each machine's read of each one at
// a time, so that a machine slow to answer holds no other's back, and draws
// them with view.js, drawing the cards again with the questions, which say
// where the agent of a card that waits is.
// Each read starts ASKS_MS after the last one started, or at once when it
// took longer, and at once when the page shows again, as when the phone is
// woken, so a question asked or answered anywhere shows within 10 seconds.
// A read that fails leaves the list as it was, and says why above it.
//
// A click on a question's button or row, or Send under its own words, posts
// the answer to the server, which runs `ocnus task answer` (server.mjs), as
// the Needs you mod runs it. Each question has its own state, by keyOf:
// from the click it shows the choice as sending and takes no second answer;
// once ocnus has taken it, ✓ Sent and the choice, until ocnus no longer
// lists the question; and when ocnus refused it, or it could not be sent,
// as to a machine that has gone out of reach since, what was said, with its
// buttons, rows or box back. Each answer is sent with the question's
// machine, when it has one, so that another machine's runs on that machine.
// Every machine's questions are read again as soon as an answer has ended.
//
// Merge and allow from now on are hard to take back, so their buttons send
// nothing: each opens a confirm in place of the question's buttons, which
// names what it covers (view.js). Confirm there sends the answer with
// "confirmed": true, which the server needs for either, and Cancel puts the
// buttons back and sends nothing.
//
// In the cards' view, every space's open cards, which view.js orders with
// the card list's order.js, served as /order.js: where each stands is read
// from the log every LOG_MS, as the questions are, so that a card's move to
// another step shows within 10 seconds, and the open cards with the titles.
// Above them, List and Board show the cards as a list, one row each under
// its space's name, or as a board (view.js's cardBoard), with a column for
// each part of ocnus's flow and each card in the column of the step it
// stands on, with a pill for each space above it, which picks the spaces
// whose cards it shows, or every space's while none is picked. The board
// holds the same cards as the list, each naming its machine as its row
// does, and offers the same Start, Resume and Close, keeping up as the list
// does; it moves no card. Until List or Board is tapped, the cards show as
// the window's width says: a board in a window from 1024 pixels, view.js's
// WIDE, and a list below it, switching as the window crosses it. What was
// tapped, and the pills picked, last for the page's life, and nothing keeps
// them across a reload.
// A tap on a card opens its view in the main pane, in a wide window as in a
// narrow one, as a chat app opens a conversation, at the card's address in
// the page, #card/<space>/<card>, or for another machine's card
// #card/<machine>/<space>/<card>, so that the browser's back goes back to
// the cards, and its forward, or the address opened, shows the card again.
// The view reads /api/card, the card's text from Linear, its log and its
// events, and /api/brief, its brief, as the opened agent does: once as it
// opens, and again on Refresh, which asks for a new brief, a model call.
// ← Needs you goes back to the questions, past each view the page opened
// since them (back). The page is drawn again as the window crosses WIDE, so
// that it switches layouts with no reload, and the view open stays open, at
// its address.
//
// The view also shows what the card's agent's terminal shows, from
// /api/screen (view.js's screenOf): read as the card opens, every SCREEN_MS
// from when the last read started while its view is open, and at once when
// the page shows again, so that a change in the agent's tab shows within 10
// seconds. What comes for a card no longer open is dropped. A read that
// fails keeps the screen read last, under what was said; one the server
// refused, as it does for a device that is not the Mac's own, shows why, with
// no screen. A read puts nothing in the page but the terminal's box, and in
// it only the part that changed, and nothing puts the box in again while its
// card is open, since the view's other parts are put in alone as they change
// (drawCards). So the <pre> of the screen stays where it was scrolled
// sideways, and a tap or a selection in a part that did not change is not
// lost to a redraw.
//
// Under the terminal, while it shows a screen, a form sends the agent the
// human's message (view.js's TELL_FORM): Send posts it to /api/tell, which
// types it into the agent's tab as if typed there, for the Mac's own login
// alone, and the screen is read again once it has ended. The form says it
// is being sent, then that it was sent, with its text, or what was said
// when it was not, the message staying in the box to send again. What is
// typed in it is kept for each card until it is sent, as a question's own
// words are (drafts), so that the form keeps it when the view is drawn anew.
// The form shows no more than the terminal does: not while no agent runs,
// nor on a device the server refuses the screen to. While the screen says
// the agent stopped on an error, Retry shows in the form too: a tap on it
// sends continue the same way, which says it is being sent, with Retry and
// Send taking no tap, then that it was sent or why not, and leaves what is
// typed in the box as it is. The screen read again then shows the agent
// working, and Retry goes.
//
// Beside a card's row, Start, Resume and Close, where the card list offers
// them (view.js's actsOf), post the card to /api/start, /api/resume or
// /api/close, which run `ocnus task new`, `task resume` and `task close` as
// the card list does on the Dashboard (server.mjs), with the machine its
// button carries, when it has one, so that another machine's runs on that
// machine. One runs at a time: from the tap, its button says it is under
// way, and no button takes a tap, until a read of that machine's log that
// began after it ended has ended, so that its button does not come back
// before the log shows what it did. When ocnus refused it or could not do
// it, as on a machine that has gone out of reach since, the row shows what
// was said, with its button back. Every machine's log and cards are read
// again as soon as one has ended.
//
// With more than one machine read, the Start of a card no machine holds
// (view.js's pickable) posts nothing: a tap on it opens its pick in place of
// its row's buttons (view.js's pickOf), which asks which of the machines
// that list it to start it on, the page's own first, and a tap on a
// machine's button posts the start with that machine and the space it lists
// the card under, kept by the row's key, so that it is held as any other
// start is; Cancel closes the pick, and so does the start's end. With the
// page's own machine alone, Start starts the card at once, as above.
import * as order from "./order.js";
import { ASKS_MS, CARDS_MS, SHARES, gone, heading, list, merged, readable } from "./view.js";
import { LOG_MS, cardList, cardParts, cardsBySpace, hashOf, partsView, targetOf } from "./view.js";
import { cardBoard, cardsToggle, spacePills } from "./view.js";
import { SCREEN_MS, screenOf, tellOf } from "./view.js";
import { ACTS, actKey, goneActs, pickable } from "./view.js";
import { pageTitle } from "./view.js";
import { awayOf, heldAway, holdersOf, holdsHere } from "./view.js";
import { HOST_MS, hostStrip } from "./view.js";
import { MACHINES_MS, machineLinks } from "./view.js";
import { WIDE, sessions, sideHtml, swipeOf, waiting } from "./view.js";

// Every request to /api/ carries it, or the server refuses it (server.mjs).
const HEADERS = { "X-Ocnus-Web": "1" };

// The page's own machine's questions, as /api/asks gave them last, or null.
let asks = null;
// The machine's name, once /api/machine gives it, or null, and how the
// page's own server shares the machine's work, the shares it gave last with
// the name (sharesOf), or null until then, or those an answer for another
// machine gave since, with the relay's mark, or 0 for one without it, until
// /api/machine is read again.
let machine = null;
let shares = null;
let machineTried = false; // a read of /api/machine has ended, with a name or none
// The shares a read of /api/machine gave, `said`, or 0 when it gave none, as
// a server started before ocnus update does.
const sharesOf = (said) => (Number.isFinite(said?.shares) ? said.shares : 0);
let problem = null;
let readAt = null;
let timer = null;
let busy = false;
let again = false; // read again once the read under way ends
let shown = null; // the list's HTML as it was last put in the page
// What became of each answer given, by keyOf: {state: "sending" | "sent" |
// "failed", label, said, cardsAfter, elsewhere}, the last two for one ocnus
// refused, as for a start, a resume or a close it refused (acting), with
// the machine it was sent to when that is not the page's own (elsewhereOf).
const given = new Map();
// The own words typed in each question's box and not sent yet, by keyOf, so
// that a redraw keeps them.
const drafts = new Map();
// The answer whose confirm is open for each question, by keyOf: merge or
// allow from now on, until it is confirmed or cancelled.
const confirming = new Map();

// The cards: what /api/log gave last, for where each stands, and what
// /api/cards gave, for the open cards and their titles, each null until it
// is read; what the last read of the log met when it failed; and the card
// list's HTML as it was last put in the page.
let log = null;
let cards = null;
let logProblem = null;
let logTimer = null;
let logBusy = false;
let logAgain = false; // read the log again once the read under way ends
let cardsTimer = null;
let cardsShown = null;
// How many reads of the cards have begun, and the number of the latest one
// begun that has ended with the cards, so that an answer, a start, a resume
// or a close ocnus refused is kept until a read of the cards that began after
// it has said whether another machine holds its card.
let cardsBegun = 0;
let cardsRead = 0;
let cardsTried = false; // a read of the page's own cards has ended, well or not
// How many reads of the log have begun, and how many have ended, which go
// one at a time, so that the read that began after a start, a resume or a
// close ended is known by its number.
let logsBegun = 0;
let logsEnded = 0;
// What became of the last start, resume or close tapped of each card, by
// view.js's actKey: {act, state: "running" | "failed", said, after,
// cardsAfter, machine, elsewhere}. One that ocnus has done stays running,
// with after the number of the reads of the log begun as it ended, of the
// page's own machine, or of another machine's, `machine`, as others keeps
// them, until a read of that log that began after it has ended. One ocnus
// refused has cardsAfter, the number of the reads of the cards begun as it
// ended, and is kept until a later one has ended, and elsewhere, the
// machine it was sent to when that is not the page's own (elsewhereOf), so
// that what was said of it stays beside its row when that machine holds the
// card (view.js's heldAway).
const acting = new Map();
// The row whose pick of the machine to start its card on is open, by
// view.js's actKey, or null: one at a time, from a tap on its Start until
// Cancel, until its start has ended, or until its row no longer offers it.
let picking = null;
// The machine's strip: what /api/host gave last, or null until it is read,
// what the last read of it met when it failed, whether its test runs are
// opened, and the strip's HTML as it was last put in the page.
let host = null;
let hostProblem = null;
let hostTimer = null;
let hostBusy = false;
let hostAgain = false; // read the strip again once the read under way ends
let hostOpen = false;
let hostShown = null;
// The CPU and Memory mods' reading.js, {cpu, memory}, once they are loaded,
// or null; why they could not be, once a try has failed; the try under way;
// and how many tries there have been.
let figures = null;
let figuresProblem = null;
let figuresLoading = null;
let figuresTries = 0;
// What the strip says of the CPU and the memory while their code cannot be
// loaded.
const NO_FIGURES = "the page could not load the code that writes them, which a server started before ocnus update does not give: restart ocnus web.";
// The buttons to the other machines' pages: what /api/machines gave last, or
// null until it is read or when the last read failed, and the buttons' HTML
// as it was last put in the page. machinesRead is what the last read of it
// that ended well gave, which the machines read follow (follow).
let machines = null;
let machinesRead = null;
let machinesTimer = null;
let machinesBusy = false;
let machinesAgain = false; // read them again once the read under way ends
let machinesShown = null;
let machinesTried = false; // a read of /api/machines has ended, well or not
// The other machines whose questions the page reads, and those it does not,
// as view.js's readable gave them from the last read of /api/machines that
// ended well, once the machine's name and its server's shares are read
// (follow): {read, off}.
let reading = { read: [], off: [] };
// Each other machine the page reads, by its name: what its last reads of
// /api/asks, /api/cards and /api/log gave, each null until it is read, or
// once a read found the machine out of reach; what the last read of each met
// when it failed, {error, reach}, or null; which of the three are under
// way; and how many reads of its log have begun and ended, as logsBegun and
// logsEnded count the page's own.
const others = new Map();

// The card whose view is open, {space, card}, with machine for one opened
// with another machine, {machine, space, card}, or null, and what was read
// for it, its text, log and events and its brief, each {state, data, error},
// as view.js's cardParts takes them, and the view's HTML as it was last put
// in the page, with its parts, as cardParts gave them.
let open = null;
let detail = null;
let brief = null;
// The other machine the view of `at` is read from: the machine it was opened
// with, unless that is the page's own, or null.
const fromOf = (at) => (at && typeof at.machine === "string" && at.machine !== "" && at.machine !== machine ? at.machine : null);
let viewShown = null;
let partsShown = null;
// What /api/screen gave for the open card, as view.js's screenOf takes it,
// {state: "read" | "failed" | "refused", data, at, error}, or null until
// its first read has ended, and the reads of it, one at a time.
let screen = null;
let screenTimer = null;
let screenBusy = false;
let screenAgain = false; // read it again once the read under way ends
// Whether the open card's view says only whose it is, as the cards were last
// drawn: opened without its machine, one another machine holds, or has
// released (awayOf, or merged's held), or an open card no machine holds that
// only other machines list; or opened with a machine the page does not read
// (fromOf). Its view says so, and nothing of it is read, as its text, its
// brief and its terminal on this machine's server are this machine's alone
// (readView).
let openAway = false;
// Whether the open card's view waits to be read: from when it opens until
// the page knows it is this machine's (holderKnown), or, for one opened
// with another machine (fromOf), until the page reads that machine, as on a
// page that
// loads at a card's address, which knows no holder yet, and again while it
// is another machine's, so that it is read once it comes to be this
// machine's while it is open (drawCards). Nothing of a view that waits is
// read, its terminal neither (readScreen).
let viewWaits = false;
// Whether the page has known who holds the cards once: its first reads of
// who holds them have ended, the machine's name, which says which other
// machines are read (follow), the other machines, the page's own cards, and
// each other machine read's first read of its cards and of its log, each
// well or not, whether a view was open or not (drawCards, holderKnown).
let holdersKnown = false;
// What the terminal's box shows, as screenOf gave it: the HTML above the
// screen, and the screen's text or null, each undefined until it is put in
// the box the view drew last.
let screenSaid;
let screenText;
// What became of the human's message to the open card's agent, as view.js's
// tellOf takes it, {state: "sending" | "sent" | "failed", text, error}, or
// null before one is sent; what the form under its terminal says of it, as
// tellOf gave it, undefined until it is put in the form the view drew last;
// and that form's textarea, which is given the card's unsent message once it
// is new.
let told = null;
let tellSaid;
let tellBox = null;
// The message typed in each card's form and not sent yet, by "<space>/<card
// ID>", the ID in capitals, so that a form drawn anew gets it back, as drafts
// keeps a question's own words.
const messages = new Map();
const messageKey = (at) => `${at.space}/${at.card.toUpperCase()}`;

// What the main pane shows, one at a time: "asks", the questions, at the
// page's bare address; "cards", the cards, at #cards; "machine", this
// machine's strip, at #machine; or "card", the view of the card open, at its
// own address (show).
let view = "asks";
// Whether the drawer is open, in a narrow window, where the sidebar is a
// drawer, from a tap on the menu button, or a swipe that opens it, until a
// tap on the scrim behind it, on one of its entries, or on the menu button
// again, a swipe that closes it, or until the window crosses WIDE
// (drawDrawer).
let drawer = false;
// The sidebar's HTML as it was last put in the page.
let sideShown = null;
// The sessions the sidebar lists, every card with an agent running or
// parked, by machine, as view.js's sessions gives them at each draw of the
// cards, or null until the page's own log is read.
let sideSessions = null;

// Whether the window is wide, from view.js's WIDE, where the sidebar always
// shows beside the main pane, or null in a window with no matchMedia, which
// counts as narrow. As it changes, the drawer closes, and the cards are
// drawn again, as a board or a list as the width says until List or Board
// is tapped (isBoard).
const wide = window.matchMedia?.(WIDE) ?? null;
wide?.addEventListener?.("change", () => {
  drawer = false;
  drawDrawer();
  drawCards();
});
const isWide = () => Boolean(wide?.matches);
// How the cards show: "board" or "list", as the toggle above them was last
// tapped to, or null until it is tapped, while they show as the window's
// width says, a board in a wide window and a list in a narrow one, so that
// a window that crosses WIDE switches them with it (isBoard). The spaces
// whose pills are picked, whose cards alone the board shows, or every
// space's while none of them is on the page (view.js's cardBoard). A space
// that leaves the page, as when the machine that has it goes out of reach,
// stays picked, so that it is shown picked again once it is back. Both last
// for the page's life, and a reload forgets them.
let mode = null;
const picked = new Set();
const isBoard = () => (mode ?? (isWide() ? "board" : "list")) === "board";
// Whether `at` {space, card}, or {machine, space, card}, is the card whose
// view is open, from the same machine.
const isOpen = (at) => Boolean(open && at && open.space === at.space && open.card === at.card && fromOf(open) === fromOf(at));

// What the server answers at path, as JSON, or an Error with what it said,
// the status it answered with as its status, and its "reach" as its reach,
// which is false for a machine the relay could not reach. For a read of
// another machine, `from`, an answer that carries the relay's mark naming
// that machine, X-Ocnus-Relay, has to give SHARES as its server's shares,
// X-Ocnus-Shares, and one that ends well has to carry the mark: otherwise it
// is an Error whose shares are the server's, or 0 for one with no mark, as a
// server from before the relay answers, with its own machine's. One refused
// with 400 and no mark is that of a server started before ocnus update that
// does not pass this read on, as LAB-610's refuses /api/card and /api/brief
// for another machine while it relays the questions, the cards and the log
// with the same shares: an Error that says to restart ocnus web, since the
// page reads another machine only from a name its server's /api/machines
// gave, which the server's own refusal of a bad name never meets. Any other
// answer that failed with no mark, as a proxy gives while the server
// restarts, is a read that failed, as any other. A fetch that throws, as
// with the Mac out of reach, or ocnus web stopped, is an Error that says the
// machine is out of reach, by its name once /api/machine has given it, so
// that the questions', the cards' and the strip's lines say so.
async function read(path, init = {}, from = null) {
  let r;
  try {
    r = await fetch(path, { ...init, headers: { ...HEADERS, ...init.headers }, cache: "no-store" });
  } catch (e) {
    throw new Error(`${machine ?? "the Mac that serves this page"} is out of reach: ${e?.message ?? e}`);
  }
  const marked = from !== null && r.headers?.get?.("X-Ocnus-Relay") === from;
  if (from !== null && (marked || r.ok)) {
    const theirs = marked ? Number(r.headers.get("X-Ocnus-Shares")) : 0;
    if (theirs !== SHARES) {
      const e = new Error(`this page's server does not pass the read on to ${from} as this page reads it.`);
      e.shares = Number.isFinite(theirs) ? theirs : 0;
      throw e;
    }
  }
  if (from !== null && !marked && r.status === 400) {
    const e = new Error(`this page's server was started before ocnus update, so it does not pass this read on to ${from}: restart ocnus web on ${machine ?? "this machine"} to see it here.`);
    e.status = r.status;
    throw e;
  }
  const body = await r.json().catch(() => null);
  if (!r.ok) {
    const e = new Error(body?.error ?? `the server answered ${r.status}.`);
    e.status = r.status;
    e.reach = body?.reach;
    throw e;
  }
  return body;
}

// The machine's name, at the top of the page and in its title, once
// /api/machine gives it, or read again ASKS_MS later, and its server's
// shares, which say whether it relays the reads of the other machines as
// this page makes them (follow).
async function readMachine() {
  let said = null;
  try {
    said = await read("/api/machine");
  } catch {
    // Read again, below.
  }
  const name = said?.machine;
  if (typeof name !== "string" || !name) {
    if (!machineTried) {
      machineTried = true;
      drawCards();
    }
    setTimeout(readMachine, ASKS_MS);
    return;
  }
  const el = document.getElementById("machine");
  el.textContent = name;
  el.hidden = false;
  document.title = pageTitle(name);
  machine = name;
  shares = sharesOf(said);
  follow();
  machineTried = true;
  draw();
  drawCards();
  drawHost();
  drawMachines();
}

// The buttons to the other machines' pages, put in the page only when they
// have changed, and hidden while there are none.
function drawMachines() {
  const html = machines ? machineLinks(machines, machine) : "";
  const el = document.getElementById("machines");
  if (html !== machinesShown) {
    el.innerHTML = html;
    machinesShown = html;
  }
  el.hidden = html === "";
}

// The other machines whose questions the page reads, from what the last read
// of /api/machines that ended well gave, even while a later one fails, as
// while ocnus web restarts, once the machine's name and its server's shares
// are read too
// (view.js's readable): none while the page's own server does not relay the
// reads as this page makes them, as one started before ocnus update does not,
// which would answer each with this machine's own. One no longer read is
// dropped, and the questions, the cards and the log of one read anew are
// read at once, whatever read of the page's own is under way, so that a
// machine whose page serves again shows its questions and its cards with no
// wait.
function follow() {
  if (!machinesRead || machine === null || shares === null) return;
  reading = readable(machinesRead, machine, shares);
  for (const name of [...others.keys()]) if (!reading.read.includes(name)) others.delete(name);
  for (const name of reading.read) {
    if (others.has(name)) continue;
    others.set(name, { asks: null, cards: null, log: null, failed: { asks: null, cards: null, log: null },
      busy: { asks: false, cards: false, log: false }, tried: { asks: false, cards: false, log: false }, logsBegun: 0, logsEnded: 0 });
    readOther(name, "asks");
    readOther(name, "cards");
    readOther(name, "log");
  }
}

// The other machines, every MACHINES_MS from when the last read started, or
// at once when it took longer, or when it was asked for while it ran. While a
// machine found serves but is not read because it, or the page's own
// server, shares another way than this page reads, the page's server's
// shares are read again after them, so that once ocnus web is restarted, or
// ocnus updated and ocnus web restarted, as the machine's line says, the
// page finds it with no reload; otherwise /api/machine is not read again. A
// read that ends well gives the machines whose questions are read (follow).
// A read that fails leaves the machines read as they were, as their own
// reads say whether each is in reach.
async function readMachines() {
  if (machinesBusy) {
    machinesAgain = true;
    return;
  }
  machinesBusy = true;
  clearTimeout(machinesTimer);
  const start = Date.now();
  try {
    machines = (await read("/api/machines")) ?? null;
    if (machines) machinesRead = machines;
    if (machines && machine !== null && shares !== null && readable(machines, machine, shares).off.some((o) => o.reach !== false)) {
      const said = await read("/api/machine").catch(() => null);
      if (said?.machine === machine) shares = sharesOf(said);
    }
  } catch {
    machines = null;
  } finally {
    machinesBusy = false;
    machinesTried = true;
  }
  drawMachines();
  if (machines) {
    follow();
    draw();
  }
  drawCards();
  if (machinesAgain) {
    machinesAgain = false;
    machinesTimer = setTimeout(readMachines, 0);
  } else {
    machinesTimer = setTimeout(readMachines, Math.max(0, MACHINES_MS - (Date.now() - start)));
  }
}

// The code that writes the CPU and memory figures, /cpu.js and /memory.js,
// unless it is loaded or a try is under way. A try after one that failed
// asks for them under a new query, so that the browser does not give back
// the failure it met before; the server serves them whatever the query.
// The strip is drawn again once the try has ended.
function loadFigures() {
  if (figures || figuresLoading) return;
  const n = figuresTries++;
  const at = (name) => `./${name}.js${n ? `?${n}` : ""}`;
  figuresLoading = Promise.all([import(at("cpu")), import(at("memory"))])
    .then(([cpu, memory]) => {
      figures = { cpu, memory };
      figuresProblem = null;
    }, () => {
      figuresProblem = NO_FIGURES;
    })
    .finally(() => {
      figuresLoading = null;
      drawHost();
    });
}

// The machine's strip, in its view, which shows it alone (drawCards): what
// /api/host gave, or when the last read failed, that the CPU, the memory
// and the test runs could not be read, and why, or until a read of it has
// ended, that it is being read. Until the code that writes the figures has
// loaded, they are left out, and once a try to load it has failed, the CPU
// and the memory say so.
// It is put in the page only when it has changed, so that a tap is not lost
// to a redraw.
function drawHost() {
  const el = document.getElementById("host");
  if (!host && !hostProblem) {
    const wait = '<p class="part-status">Reading…</p>';
    if (hostShown !== wait) el.innerHTML = hostShown = wait;
    return;
  }
  const failed = { error: hostProblem };
  let reading = hostProblem ? { machine: host?.machine ?? null, cpu: failed, memory: failed, tests: failed } : host;
  if (!hostProblem && !figures) {
    const { cpu: _cpu, memory: _memory, ...rest } = reading;
    const unread = { error: figuresProblem };
    reading = figuresProblem ? { ...rest, cpu: unread, memory: unread } : rest;
  }
  const html = hostStrip(reading, machine, hostOpen, figures?.cpu, figures?.memory);
  if (html !== hostShown) {
    el.innerHTML = html;
    hostShown = html;
  }
}

// The machine's strip, every HOST_MS from when the last read started, or at
// once when it took longer, or when it was asked for while it ran.
async function readHost() {
  if (hostBusy) {
    hostAgain = true;
    return;
  }
  loadFigures();
  hostBusy = true;
  clearTimeout(hostTimer);
  const start = Date.now();
  try {
    host = (await read("/api/host")) ?? {};
    hostProblem = null;
  } catch (e) {
    hostProblem = e?.message ?? String(e);
  } finally {
    hostBusy = false;
  }
  drawHost();
  if (hostAgain) {
    hostAgain = false;
    hostTimer = setTimeout(readHost, 0);
  } else {
    hostTimer = setTimeout(readHost, Math.max(0, HOST_MS - (Date.now() - start)));
  }
}

// The machine an answer, a start, a resume or a close was sent to, `on`,
// when that is not the page's own, or null.
const elsewhereOf = (on) => (on && on !== machine ? on : null);

// The machine a start, a resume or a close was sent to, `on`, as the
// counts of reads of its log are kept by: null for the page's own, as one
// with no machine, or one naming the page's own, is.
const otherOf = (on) => (on && on !== machine && others.has(on) ? on : null);

// Let go each start, resume or close that ocnus has done on `on`, the
// page's own machine, null, or another, once a read of that machine's log
// that began after it ended has ended, `ended` being how many have.
function settled(on, ended) {
  for (const [key, a] of acting) if (a.after !== undefined && otherOf(a.machine) === on && ended > a.after) acting.delete(key);
}

// The cards another machine holds, as the last read of /api/cards gives
// them, for this page's machine (view.js's awayOf).
const away = () => awayOf(cards, machine);

// The key of a question's article in the page, as keyOf gives it.
const keyOfArticle = (a) => `${a.dataset.space}/${a.dataset.card}/${a.dataset.question}`;

// Each machine's part of the list and of the cards, for view.js's merged:
// the page's own, then each other machine read, with what its last read
// that failed met, the one that found it out of reach first.
function parts() {
  return [{ machine, asks, cards, log }, ...[...others].map(([name, o]) => {
    const failed = [o.failed.asks, o.failed.cards, o.failed.log];
    const f = failed.find((x) => x?.reach === false) ?? failed.find(Boolean) ?? null;
    return { machine: name, asks: o.asks, cards: o.cards, log: o.log, error: f?.error ?? null, reach: f ? f.reach : true };
  })];
}

// The list, every machine's questions in one (merged), with a line for each
// machine not read or whose read failed, put in the page only when it has
// changed, so that a box being typed in is left alone. When it has, each box
// gets its own words back, and the one being typed in its caret.
function drawList(all) {
  const html = list(all.asks, all.titles, given, confirming, away(), [...reading.off, ...all.off], holdersOf(away(), all));
  if (html === shown) return;
  const el = document.getElementById("list");
  const active = document.activeElement;
  const typing = active instanceof HTMLTextAreaElement && el.contains(active)
    ? { key: keyOfArticle(active.closest("article")), start: active.selectionStart, end: active.selectionEnd } : null;
  el.innerHTML = html;
  shown = html;
  for (const box of el.querySelectorAll("textarea")) {
    const key = keyOfArticle(box.closest("article"));
    box.value = drafts.get(key) ?? "";
    if (typing?.key === key) {
      box.focus();
      box.setSelectionRange(typing.start, typing.end);
    }
  }
}

// The heading, the line under it and the list, once the page's own
// questions have been read, with every machine's merged (view.js's merged),
// and the sidebar, whose Needs you counts them.
function draw() {
  const all = asks ? merged(parts(), machine) : null;
  document.getElementById("heading").textContent = all ? heading(all.asks, away()) : "Needs you";
  document.getElementById("status").textContent = problem
    ? `Could not read the questions: ${problem}`
    : readAt ? `Read at ${readAt.toLocaleTimeString()}` : "Reading…";
  document.getElementById("status").className = problem ? "problem" : "";
  if (all) drawList(all);
  drawSide(all);
}

// The sidebar's entries (view.js's sideHtml), with the view the main pane
// shows marked, how many questions wait on every machine read, `all` as
// merged gives them, or no count until the page's own are read, the
// sessions under each machine's heading (sideSessions), with the open
// card's marked while its view shows, and the machine's name. It is put in
// the page only when it has changed.
function drawSide(all) {
  const html = sideHtml(view, all ? waiting(all.asks, away()) : null, machine, sideSessions, view === "card" ? open : null);
  if (html === sideShown) return;
  byId("side").innerHTML = html;
  sideShown = html;
}

// The drawer, in a narrow window: open, with the scrim behind it, the menu
// button saying so, and its entries taking taps, or closed, off the screen,
// where nothing in it takes the focus or a tap (inert). In a wide window the
// sidebar always shows, and is never inert.
function drawDrawer() {
  const opened = drawer && !isWide();
  byId("side").className = opened ? "open" : "";
  byId("side").inert = !opened && !isWide();
  byId("scrim").hidden = !opened;
  byId("menu").setAttribute("aria-expanded", String(opened));
}

// A question ocnus no longer lists, in a space whose questions it read, on
// any machine read, takes what became of its answer, and its own words,
// with it (view.js's gone), each card's holder known as every machine read
// says (view.js's holdersOf). One
// still being sent keeps it until its answer has ended, and so does each
// question of a space ocnus could not list this time, which may still wait,
// and an answer ocnus refused for a card another machine holds, since what
// it said shows in the card's place (view.js's heldAway).
function forget() {
  const m = merged(parts(), machine);
  const far = holdersOf(away(), m);
  const all = m.asks;
  for (const key of gone(all, given.keys())) {
    const st = given.get(key);
    if (st.state !== "sending" && !(st.state === "failed" && (heldAway(key, st, far) || cardsRead <= st.cardsAfter))) given.delete(key);
  }
  for (const key of gone(all, drafts.keys())) drafts.delete(key);
  for (const key of gone(all, confirming.keys())) confirming.delete(key);
}

// Another machine's questions, cards or log, `what`, "asks", "cards" or
// "log", relayed by the page's server, one read of each at a time, so that
// one still under way is not asked again: kept once it ends well, or what it
// met kept when it failed, and that machine's questions, cards and log
// dropped when it answered "reach": false, until a later read of it ends
// well. A read of its questions or its log that ends well while its cards
// are dropped reads them at once too, so that its questions and its log rows
// of a card another machine holds are left out.
// An answer that ends well without the relay's mark, as a server started
// before ocnus update gives, is taken as that server's own, and one whose
// mark gives other shares than this page's as that of a server that shares
// another way: the page reads no other machine until /api/machine says its
// server shares as this page reads (readMachines). The list and the cards
// are drawn again as it ends, unless the machine is no longer read.
async function readOther(name, what) {
  const o = others.get(name);
  if (!o || o.busy[what]) return;
  o.busy[what] = true;
  if (what === "log") o.logsBegun += 1;
  let theirs;
  try {
    o[what] = await read(`/api/${what}?machine=${encodeURIComponent(name)}`, {}, name);
    o.failed[what] = null;
  } catch (e) {
    theirs = e?.shares;
    o.failed[what] = { error: e?.message ?? String(e), reach: e?.reach !== false };
    if (e?.reach === false) {
      o.asks = null;
      o.cards = null;
      o.log = null;
    }
  } finally {
    o.busy[what] = false;
    o.tried[what] = true;
    if (what === "log") o.logsEnded += 1;
  }
  if (others.get(name) !== o) return;
  if (what === "log") settled(name, o.logsEnded);
  if (theirs !== undefined) {
    shares = theirs;
    follow();
  } else if (what !== "cards" && !o.failed[what] && o.cards === null) readOther(name, "cards");
  draw();
  drawCards();
}

// The questions, the page's own and each other machine's side by side, every
// ASKS_MS from when the last read of its own started, or at once when it
// took longer, or when it was asked for while it ran.
async function readAsks() {
  if (busy) {
    again = true;
    return;
  }
  busy = true;
  clearTimeout(timer);
  const start = Date.now();
  for (const name of others.keys()) readOther(name, "asks");
  try {
    asks = await read("/api/asks");
    problem = null;
    readAt = new Date();
    forget();
  } catch (e) {
    problem = e?.message ?? String(e);
  } finally {
    busy = false;
  }
  draw();
  drawCards();
  if (again) {
    again = false;
    timer = setTimeout(readAsks, 0);
  } else {
    timer = setTimeout(readAsks, Math.max(0, ASKS_MS - (Date.now() - start)));
  }
}

// The cards' titles and the open cards, the page's own and each other
// machine's side by side, every CARDS_MS from when the last read ended, and
// at once after a start, a resume or a close, with one timer for the next
// read however many are under way.
async function readTitles() {
  clearTimeout(cardsTimer);
  const n = ++cardsBegun;
  for (const name of others.keys()) readOther(name, "cards");
  try {
    cards = await read("/api/cards");
    cardsRead = Math.max(cardsRead, n);
    cardsTried = true;
    if (asks) forget();
    draw();
    drawCards();
  } catch {
    // The list shows without titles, or with the last ones read, and the
    // cards with the last ones read, or as the log has them.
    cardsTried = true;
    drawCards();
  }
  clearTimeout(cardsTimer);
  cardsTimer = setTimeout(readTitles, CARDS_MS);
}

const byId = (id) => document.getElementById(id);

// The cards, under the toggle that shows them as a list or a board
// (isBoard), as a list or, with the space pills above it, as a board, the
// same cards either way, with the open card marked, and the card's view
// while one is open; and the one view of the main pane that shows, `view`,
// with the others hidden, and the sidebar that marks it. The cards and this
// machine's strip are drawn whether their view shows or not, so that each
// shows as it is read as soon as it is opened. The board scrolls sideways
// within itself where its columns do not fit, and a board put in anew
// starts at its left, so it takes where
// the board it replaces was scrolled, and stays where it was scrolled as the
// cards keep up. Each is put in the page only when it has changed, so
// that a tap is not lost to a redraw: of the view, only the parts that
// changed, each in its own element (view.js's partsView), while the same
// card's view has the same parts, as its head does at each read of the log
// while its agent works. So the terminal's box is never put in again while
// its card is open, and its <pre> stays scrolled sideways as far as it was.
// The whole view is put in for another card, or for other parts, as when
// another machine comes to hold the card.
function drawCards() {
  if (!holdersKnown) {
    holdersKnown = machineTried && machinesTried && cardsTried && [...others.values()].every((o) => o.tried.cards && o.tried.log);
  }
  const far = away();
  const all = merged(parts(), machine);
  const spaces = cardsBySpace(all.log, all.cards, order, all.away, all.asks);
  const held = holdersOf(far, all);
  for (const key of goneActs(spaces, acting, held)) if (cardsRead > (acting.get(key).cardsAfter ?? -1)) acting.delete(key);
  if (picking !== null && !spaces.some((s) => s.rows.some((r) => actKey(r.space, r.id) === picking && pickable(r)))) picking = null;
  const status = byId("cards-status");
  status.textContent = logProblem ? `Could not read where the cards stand: ${logProblem}` : log || cards ? "" : "Reading…";
  status.className = logProblem ? "part-status problem" : "part-status";
  const off = [...reading.off, ...all.off];
  const board = isBoard();
  const html = !(log || cards) ? ""
    : board ? [cardsToggle(true), spacePills(spaces, picked), cardBoard(spaces, acting, held, picked, open, off, picking)].join("\n")
      : [cardsToggle(false), cardList(spaces, acting, held, open, off, picking)].join("\n");
  if (html !== cardsShown) {
    const across = byId("card-list").querySelector?.(".board")?.scrollLeft ?? 0;
    byId("card-list").innerHTML = html;
    cardsShown = html;
    const boardEl = byId("card-list").querySelector?.(".board");
    if (boardEl) boardEl.scrollLeft = across;
  }
  const from = fromOf(open);
  const fromRead = from !== null && others.has(from);
  if (open) {
    const id = open.card.toUpperCase();
    const key = `${open.space}/${id}`;
    const row = spaces.find((p) => p.space === open.space)?.rows.find((r) => r.id.toUpperCase() === id) ?? null;
    const notHere = new Map([...held, ...all.held]);
    if (from !== null) {
      // Opened with another machine: read from there once the page reads it,
      // and said to be that machine's alone once the page knows it does not.
      openAway = !fromRead && machineTried && machinesTried;
      if (openAway && !notHere.has(key)) notHere.set(key, { machine: from, unread: true });
    } else openAway = notHere.has(key);
    const at = from !== null && !openAway ? { machine: from, space: open.space, card: open.card } : { space: open.space, card: open.card };
    const parts = cardParts(at, row, detail, brief, Date.now(), notHere);
    if (openAway) viewWaits = true;
    const view = partsView(parts);
    if (view !== viewShown) {
      const was = partsShown?.at === open && partsShown.parts.length === parts.length &&
        parts.every(([name], i) => name === partsShown.parts[i][0]) ? partsShown.parts : null;
      const boxes = was ? parts.map(([name]) => byId(`view-${name}`)) : [];
      if (was && boxes.every(Boolean)) {
        parts.forEach(([, html], i) => {
          if (html !== was[i][1]) boxes[i].innerHTML = html;
        });
      } else {
        byId("card").innerHTML = view;
        screenSaid = undefined;
        screenText = undefined;
      }
      viewShown = view;
      partsShown = { at: open, parts };
    }
    drawScreen();
  }
  sideSessions = log ? sessions(spaces, order, machine) : null;
  for (const id of ["heading", "status", "list"]) byId(id).hidden = view !== "asks";
  byId("cards").hidden = view !== "cards";
  byId("host").hidden = view !== "machine";
  byId("card").hidden = view !== "card";
  drawSide(asks ? all : null);
  if (!open) {
    openAway = false;
    viewWaits = false;
  } else if (viewWaits && !openAway && (from !== null ? fromRead : holderKnown())) {
    viewWaits = false;
    readView();
  }
}

// Whether the page knows which machine holds the open card well enough to
// read its view from this machine's server: its own cards say this machine
// holds it in Linear, so that no other does, or the page has known who holds
// the cards once (holdersKnown), which drawCards marks as soon as its first
// reads of them have ended, whether a view was open then or not. From then
// on, the page knows each card's holder as its rows do, and a view waits for
// no read: not for one of a machine that has come to be out of reach, whose
// cards are left out, nor for the first reads of a machine read anew, whose
// cards come in as they do for the list. A card it knows another machine
// holds is not read (openAway).
function holderKnown() {
  return holdersKnown || holdsHere(cards, machine, open);
}

// What the open card's agent's terminal shows, in the box of it that the
// card's view drew (view.js's SCREEN_BOX): what is said of it, and the
// screen, as text, in its <pre>, shown once there is one. Each is put there
// only when it has changed, and nothing else in the view is drawn again, so
// the <pre> stays the same element, scrolled sideways as far as it was.
// Retry shows only while there is a screen and it says the agent stopped on
// an error. A view with no such box, as a card another machine holds has,
// takes nothing.
function drawScreen() {
  const said = byId("screen-said");
  const pre = byId("screen-text");
  if (!open || !said || !pre) return;
  const shown = screenOf(screen, Date.now());
  if (shown.said !== screenSaid) {
    said.innerHTML = shown.said;
    screenSaid = shown.said;
  }
  const form = byId("tell");
  if (shown.text !== screenText) {
    pre.textContent = shown.text ?? "";
    pre.hidden = shown.text === null;
    if (form) form.hidden = shown.text === null;
    screenText = shown.text;
  }
  const retry = byId("retry");
  if (retry) retry.hidden = shown.text === null || screen?.data?.seen !== "error";
  drawTell();
}

// What the form under the open card's terminal says of the message sent
// last (view.js's tellOf), put in #tell-said only when it has changed, with
// Send and Retry taking no tap while one is being sent. A form drawn anew, as when
// the whole view is put in the page again, gets the card's unsent message
// back in its textarea.
function drawTell() {
  const box = byId("tell-text");
  const send = byId("tell-send");
  const said = byId("tell-said");
  if (!open || !box || !send || !said) return;
  if (box !== tellBox) {
    box.value = messages.get(messageKey(open)) ?? "";
    tellBox = box;
    tellSaid = undefined;
  }
  const shown = tellOf(told);
  if (shown.said !== tellSaid) {
    said.innerHTML = shown.said;
    tellSaid = shown.said;
  }
  send.disabled = shown.sending;
  const retry = byId("retry");
  if (retry) retry.disabled = shown.sending;
}

// Send the open card's agent the message in the form under its terminal, by
// posting it to /api/tell, which types it into the agent's tab as if typed
// there, one at a time. The form says it is being sent, and Send takes no
// tap, until the server has answered: then it says it was sent, with its
// text, and the box is emptied, unless what is in it has changed since; or
// it says what ocnus or the server said, and the message stays in the box
// to send again. The screen is read again once it has ended, to show the
// agent taking it. What ends for a card no longer open is dropped, but for
// its message, which is no longer kept once it was sent. Given `given`, as
// Retry gives continue, it sends that in place of what is in the box, and
// leaves the box, and the message kept for the card, as they are.
async function tell(given) {
  const box = byId("tell-text");
  if (!open || fromOf(open) || !box || told?.state === "sending") return;
  const at = open;
  const typed = given === undefined;
  const text = String(typed ? box.value ?? "" : given).trim();
  if (!text) return;
  told = { state: "sending", text, error: null };
  drawTell();
  let next;
  try {
    await read("/api/tell", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ space: at.space, card: at.card, text }),
    });
    next = { state: "sent", text, error: null };
    if (typed) {
      const key = messageKey(at);
      if (String(messages.get(key) ?? "").trim() === text) messages.delete(key);
      const now = open === at ? byId("tell-text") : null;
      if (now && String(now.value ?? "").trim() === text) now.value = "";
    }
  } catch (e) {
    next = { state: "failed", text, error: e?.message ?? String(e) };
  }
  if (open !== at) return;
  told = next;
  drawTell();
  readScreen();
}

// Where the cards stand, the page's own and each other machine's side by
// side, every LOG_MS, from when the last read of its own started, or at once
// when it took longer, or when it was asked for while it ran. A read of its
// own that fails leaves the cards as they were, and says why above them. A
// start, a resume or a close done before it began is let go once it ends.
async function readLog() {
  if (logBusy) {
    logAgain = true;
    return;
  }
  logBusy = true;
  clearTimeout(logTimer);
  const start = Date.now();
  logsBegun += 1;
  for (const name of others.keys()) readOther(name, "log");
  try {
    log = await read("/api/log");
    logProblem = null;
  } catch (e) {
    logProblem = e?.message ?? String(e);
  } finally {
    logBusy = false;
    logsEnded += 1;
  }
  settled(null, logsEnded);
  drawCards();
  if (logAgain) {
    logAgain = false;
    logTimer = setTimeout(readLog, 0);
  } else {
    logTimer = setTimeout(readLog, Math.max(0, LOG_MS - (Date.now() - start)));
  }
}

// Start, resume or close the card, `act`, by posting its space and ID to
// the route of that name, with the machine it runs on, `on`, when its
// button carries one, while none is under way. Its button says it is under
// way from the tap. Once ocnus has done it, it stays so until a read of
// that machine's log that begins now has ended; when ocnus refused it or
// could not do it, as when that machine has gone out of reach since, the row
// shows what was said, with its button back. Either way every machine's log
// and cards are read again at once. It is kept by `key`, the card's row's
// (view.js's actKey), which a pick's button carries, since the space it
// posts is the one the machine picked lists the card under; and once it has
// ended, its row's pick, when open, closes.
async function act(kind, space, card, on = null, key = actKey(space, card)) {
  if (!ACTS.has(kind) || [...acting.values()].some((a) => a.state === "running")) return;
  acting.set(key, { act: kind, state: "running", machine: on });
  drawCards();
  try {
    await read(`/api/${kind}`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ space, card, ...(on ? { machine: on } : {}) }),
    });
    const other = otherOf(on);
    acting.set(key, { act: kind, state: "running", machine: on, after: other ? others.get(other).logsBegun : logsBegun });
  } catch (e) {
    acting.set(key, { act: kind, state: "failed", machine: on, said: e?.message ?? String(e), cardsAfter: cardsBegun, elsewhere: elsewhereOf(on) });
  }
  if (picking === key) picking = null;
  drawCards();
  readLog();
  readTitles();
}

const query = (at) => `space=${encodeURIComponent(at.space)}&card=${encodeURIComponent(at.card)}`;
// The query of a read of the view of `at`, naming the other machine it is
// read from (fromOf), which the page's server relays it to.
const viewQuery = (at) => `${query(at)}${fromOf(at) ? `&machine=${encodeURIComponent(fromOf(at))}` : ""}`;

// What the open card's view shows from /api/card: its text, its log and its
// events, from the machine it was opened with (fromOf). What comes for a
// card no longer open is dropped.
async function readCard() {
  const at = open;
  detail = { state: "reading", data: detail?.data ?? null, error: null };
  drawCards();
  let next;
  try {
    next = { state: "read", data: await read(`/api/card?${viewQuery(at)}`, {}, fromOf(at)), error: null };
  } catch (e) {
    next = { state: "failed", data: null, error: e?.message ?? String(e) };
  }
  if (open !== at) return;
  detail = next;
  drawCards();
}

// The open card's brief, from /api/brief, with refresh=1 for a new one, one
// at a time, from the machine it was opened with (fromOf), which makes a new
// one there. A brief that could not be given keeps the last one under what
// was said.
async function readBrief(refresh) {
  const at = open;
  if (brief?.state === "reading") return;
  brief = { state: "reading", refresh, data: brief?.data ?? null, error: null };
  drawCards();
  let next;
  try {
    next = { state: "read", data: await read(`/api/brief?${viewQuery(at)}${refresh ? "&refresh=1" : ""}`, {}, fromOf(at)), error: null };
  } catch (e) {
    next = { state: "failed", data: brief?.data ?? null, error: e?.message ?? String(e) };
  }
  if (open !== at) return;
  brief = next;
  drawCards();
}

// What the open card's agent's terminal shows, from /api/screen, every
// SCREEN_MS from when the last read started, or at once when it took longer,
// or when it was asked for while it ran, for as long as a card's view is
// open, but never while its view waits or is another machine's (viewWaits,
// openAway), nor for a card opened with another machine (fromOf), whose
// terminal shows on that machine's own page alone. What comes for a card no
// longer open is dropped, and the open
// one is read at once. A read that failed keeps the screen read last, and
// the 403 of a request the server refused takes its why, with no screen.
async function readScreen() {
  if (!open || openAway || viewWaits || fromOf(open)) return;
  if (screenBusy) {
    screenAgain = true;
    return;
  }
  screenBusy = true;
  clearTimeout(screenTimer);
  const at = open;
  const start = Date.now();
  let next;
  try {
    next = { state: "read", data: await read(`/api/screen?${query(at)}`), at: new Date().toISOString(), error: null };
  } catch (e) {
    next = e?.status === 403 ? { state: "refused", data: null, at: null, error: e.message }
      : { state: "failed", data: screen?.data ?? null, at: screen?.at ?? null, error: e?.message ?? String(e) };
  } finally {
    screenBusy = false;
  }
  const again = screenAgain || open !== at;
  screenAgain = false;
  if (open === at) {
    screen = next;
    drawScreen();
  }
  if (!open || openAway || viewWaits || fromOf(open)) return;
  clearTimeout(screenTimer);
  screenTimer = setTimeout(readScreen, again ? 0 : Math.max(0, SCREEN_MS - (Date.now() - start)));
}

// The open card's view, read: its text, its brief and its agent's terminal,
// again and again while it is open, unless it says only whose it is
// (openAway), whose view reads nothing. One opened with another machine
// (fromOf) reads its text and its brief from there, and no terminal
// (readScreen). drawCards reads it once the page knows the card is this
// machine's, or reads the machine it was opened with (viewWaits).
function readView() {
  if (!open || openAway) return;
  readCard();
  readBrief(false);
  readScreen();
}

// Show in the main pane what an address names, as view.js's targetOf gives
// it, `target`: a card's view, {space, card}, or {machine, space, card} for a
// card another machine has; the cards or this machine's strip, {view}; or
// the questions, for null. A view opened anew starts at the top, in the
// window and, where the main pane scrolls on its own, in the pane, and a
// card's view is read once the page knows the card is this machine's, or
// reads the machine it was opened with (viewWaits).
function show(target) {
  const at = target && !target.view ? target : null;
  const next = target?.view ?? (at ? "card" : "asks");
  const same = isOpen(at);
  const moved = next !== view || (at !== null && !same);
  view = next;
  if (!same) {
    open = at;
    openAway = false;
    viewWaits = Boolean(at);
    detail = null;
    brief = null;
    screen = null;
    told = null;
    viewShown = null;
    partsShown = null;
    clearTimeout(screenTimer);
  }
  drawCards();
  if (moved) {
    window.scrollTo(0, 0);
    byId("pane").scrollTop = 0;
  }
}

// How many entries back in the browser's history the questions are, from
// the address of a view the page put there: its state's `back`, which is 1
// for a view opened from the questions, one more for each view opened since,
// and 0 for views opened from an address the page did not put there, which
// have no questions behind them. A card's state from before `back` was kept
// counts as 1, as the page then put a card's address only over the list. 0
// for any other entry, as the questions' own.
const listBehind = () => (history.state?.card || history.state?.view ? (history.state.back ?? 1) : 0);

// The state the page puts with the address of a view it opens: one entry
// further from the questions than the entry it opens it from, or 1 from the
// questions themselves.
const viewState = () => {
  const behind = view === "asks" ? 0 : listBehind();
  return { view: true, back: view === "asks" ? 1 : behind ? behind + 1 : 0 };
};

// Open what an address names, `target` (show), at its address (view.js's
// hashOf), pushed onto the browser's history, so that its back goes back to
// what showed before.
function go(target) {
  history.pushState(viewState(), "", hashOf(target));
  show(target);
}

// Back to the questions: as the browser's back does, past each view's
// address the page put there since the questions, or else in place of the
// address it was opened at.
function back() {
  const behind = listBehind();
  if (behind === 1) history.back();
  else if (behind > 1) history.go(-behind);
  else {
    history.replaceState(null, "", `${location.pathname}${location.search}`);
    show(null);
  }
}

// Answer the question of the article with the answer, shown as label, by
// posting it to /api/answer, with "confirmed": true when it comes from a
// confirm, and with its machine, when the article carries one, so that
// another machine's question is answered on that machine. A question being
// sent, or sent, takes no second answer.
async function answer(article, value, label, confirmed = false) {
  const key = keyOfArticle(article);
  const was = given.get(key)?.state;
  if (was === "sending" || was === "sent") return;
  confirming.delete(key);
  given.set(key, { state: "sending", label });
  draw();
  try {
    await read("/api/answer", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        space: article.dataset.space, card: article.dataset.card, question: article.dataset.question, answer: value,
        ...(confirmed ? { confirmed: true } : {}), ...(article.dataset.machine ? { machine: article.dataset.machine } : {}),
      }),
    });
    given.set(key, { state: "sent", label });
    drafts.delete(key);
  } catch (e) {
    given.set(key, { state: "failed", label, said: e?.message ?? String(e), cardsAfter: cardsBegun,
      elsewhere: elsewhereOf(article.dataset.machine ?? null) });
    readTitles();
  }
  draw();
  readAsks();
}

const listEl = document.getElementById("list");
// A button that answers sends its answer, and one of a confirm's Confirm
// sends it confirmed. Merge and Allow from now on open their confirm, and
// Cancel closes it, each sending nothing.
listEl.addEventListener("click", (e) => {
  const button = e.target.closest("button[data-answer], button[data-confirm], button[data-cancel]");
  const article = button?.closest("article");
  if (!article) return;
  if (button.dataset.confirm !== undefined) {
    confirming.set(keyOfArticle(article), button.dataset.confirm);
    draw();
  } else if (button.dataset.cancel !== undefined) {
    confirming.delete(keyOfArticle(article));
    draw();
  } else {
    answer(article, button.dataset.answer, button.dataset.label, button.dataset.confirmed === "true");
  }
});
listEl.addEventListener("submit", (e) => {
  e.preventDefault();
  const article = e.target.closest("article");
  const words = String(e.target.elements.words?.value ?? "").trim();
  if (article && words) answer(article, words, words);
});
listEl.addEventListener("input", (e) => {
  const article = e.target.closest("article");
  if (e.target instanceof HTMLTextAreaElement && article) drafts.set(keyOfArticle(article), e.target.value);
});

// The card a card's button names, in the cards, on the board or in the
// sidebar's sessions, {space, card}, with the machine it carries when that
// is another machine, {machine, space, card}, whose view is read from there.
function cardAt(button) {
  const on = button.dataset.machine;
  const at = { space: button.dataset.space, card: button.dataset.card };
  if (typeof on === "string" && on !== "" && on !== machine) at.machine = on;
  return at;
}

// A tap on a card opens its view in the main pane, at its address, with the
// machine its row or its card on the board names when that is another
// machine, and one on Start, Resume or Close beside it does that to the
// card, in the list and on the board alike, but for a Start that asks which
// machine to start the card on (data-pick), which opens that pick, while
// nothing is under way, and its Cancel (data-unpick), which closes it, each
// posting nothing. A tap on List or Board shows the
// cards that way from then on, and one on a space's pill picks the space,
// or unpicks it, each drawing the cards again with no read. In the view,
// ← Needs you goes back to the questions, and Refresh reads the card again
// and asks for a new brief, while no brief is being read or made.
byId("card-list").addEventListener("click", (e) => {
  const button = e.target.closest("button[data-view], button[data-pill], button[data-act], button[data-card], button[data-unpick]");
  if (!button) return;
  if (button.dataset.view !== undefined) {
    mode = button.dataset.view === "board" ? "board" : "list";
    drawCards();
    return;
  }
  if (button.dataset.pill !== undefined) {
    if (!picked.delete(button.dataset.pill)) picked.add(button.dataset.pill);
    drawCards();
    return;
  }
  if (button.dataset.unpick !== undefined) {
    picking = null;
    drawCards();
    return;
  }
  if (button.dataset.pick !== undefined) {
    if ([...acting.values()].some((a) => a.state === "running")) return;
    picking = actKey(button.dataset.space, button.dataset.card);
    drawCards();
    return;
  }
  if (button.dataset.act !== undefined) {
    act(button.dataset.act, button.dataset.space, button.dataset.card, button.dataset.machine ?? null, button.dataset.key || undefined);
    return;
  }
  go(cardAt(button));
});
// Retry, under the terminal of an agent that hit an error, sends it continue.
byId("card").addEventListener("click", (e) => {
  const button = e.target.closest("button[data-back], button[data-refresh], button#retry");
  if (!button || !open) return;
  if (button.id === "retry") tell("continue");
  else if (button.dataset.back !== undefined) back();
  else if (brief?.state !== "reading" && !openAway && !viewWaits) {
    readCard();
    readBrief(true);
  }
});
// The form under the terminal sends its message, and what is typed in it is
// kept for its card until it is sent.
byId("card").addEventListener("submit", (e) => {
  if (e.target?.id !== "tell") return;
  e.preventDefault();
  tell();
});
byId("card").addEventListener("input", (e) => {
  if (open && e.target?.id === "tell-text") messages.set(messageKey(open), e.target.value);
});
window.addEventListener("popstate", () => show(targetOf(location.hash)));

// A tap on a sidebar entry opens its view in the main pane, at its address,
// and closes the drawer: Needs you goes back to the questions, as ← Needs
// you does, and Cards and the machine's entry each push their view. A tap on
// a session opens its card's view, as a tap on a card does (cardAt). A tap
// on the entry or the session of the view that shows opens nothing more.
byId("side").addEventListener("click", (e) => {
  const button = e.target.closest("button[data-go], button[data-card]");
  if (!button) return;
  drawer = false;
  drawDrawer();
  if (button.dataset.card !== undefined) {
    const at = cardAt(button);
    if (view !== "card" || !isOpen(at)) go(at);
    return;
  }
  const to = button.dataset.go;
  if (to === view) return;
  if (to === "asks") back();
  else if (to === "cards" || to === "machine") go({ view: to });
});
// The menu button opens the drawer, or closes it when it is open, and a tap
// on the scrim behind it closes it.
byId("menu").addEventListener("click", () => {
  drawer = !drawer;
  drawDrawer();
});
byId("scrim").addEventListener("click", () => {
  drawer = false;
  drawDrawer();
});

// In a narrow window, a swipe right that starts just in from the left edge
// opens the drawer, and a swipe left closes it (view.js's swipeOf), as the
// menu button and the scrim do. The listeners are passive and never call
// preventDefault, so the browser keeps its own swipe from the very edge,
// which is back, and its scrolling. A touch that starts in what scrolls
// sideways, the board or an agent's terminal, is left to it, and so is one
// of two fingers or more. From WIDE up, where the sidebar always shows, a
// touch opens and closes nothing. `swiping` is where the touch started,
// {x, y}, until it opens or closes the drawer, or null.
let swiping = null;
document.addEventListener("touchstart", (e) => {
  const t = e.touches?.[0];
  swiping = t && e.touches.length === 1 && !isWide() && !e.target?.closest?.(".board, #screen-text")
    ? { x: t.clientX, y: t.clientY } : null;
}, { passive: true });
document.addEventListener("touchmove", (e) => {
  const t = e.touches?.[0];
  if (!swiping || !t || isWide()) return;
  const did = swipeOf(swiping, { x: t.clientX, y: t.clientY }, drawer);
  if (!did) return;
  swiping = null;
  drawer = did === "open";
  drawDrawer();
}, { passive: true });

// A tap on the tests line opens its runs, and a second folds them.
byId("host").addEventListener("click", (e) => {
  if (!e.target.closest("button[data-tests]")) return;
  hostOpen = !hostOpen;
  drawHost();
});

document.addEventListener("visibilitychange", () => {
  if (document.visibilityState === "visible") {
    readAsks();
    readLog();
    readHost();
    readMachines();
    readScreen();
  }
});

// The service worker, sw.js, which keeps the page's own files, so that the
// page added to a phone's home screen opens with the Mac out of reach and
// shows its frame. It answers nothing under /api/. Node, which runs this
// file in the tests, has none, and nor has a page that is not served over
// HTTPS or from localhost.
globalThis.navigator?.serviceWorker?.register("/sw.js").catch(() => {});

drawDrawer();
drawHost();
readMachine();
readHost();
readMachines();
readAsks();
readTitles();
readLog();
show(targetOf(location.hash));
