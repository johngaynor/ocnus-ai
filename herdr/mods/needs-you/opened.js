// The opened agent: one card of the ocnus space that is showing, drawn by the
// Needs you mod in the right column of the vibe layout in place of its list,
// while Herdr's shared value ocnus.open names the card. The card list's click
// on a running card sets it, and so do an entry's "Brief me & open →", and
// Something else on a question with no dismiss row, as the one ocnus's
// watch asks, and each of them on a parked card once `task resume` has
// resumed it. The dismiss row opens nothing: it answers the question.
//
// Its header has the card's ID and title, its word in its mark's colour, a
// link to each of its pull requests and the nine steps. Under it are the
// card's brief, with where the card sits among slices under it, then three
// tabs: Conversation, the agent's own terminal, Trace, the card's latest
// run on one timeline (trace.js), and Terminal, the same terminal over the
// whole tab, with no question box over it, whatever waits. The brief, and
// Conversation's question box, can each be minimized to one line, which
// gives the terminal the room. While the card's questions wait and its agent
// is not running, the terminal has no agent in it, so Conversation is the
// question box alone, which takes the whole tab and has no Minimize, until
// the agent runs again. Terminal shows the tab's own shell then, while the
// tab is open, and the slot's line once it is closed.
//
// What it draws arrives from the ocnus command, which main.js runs: the card's
// JSON from `ocnus task log <space> <card> --json`, with where the card
// stands, its word and mark as the card list shows them, its pull requests,
// the terminal Herdr shows its agent in and its Trace; its brief from
// `ocnus task brief <space> <card> --json`; and where it sits among slices
// from `ocnus linear place <card> --json`. It holds no rules about steps,
// agents or hand-offs, runs no command, and shows a question only through the
// entry the list draws for it (entry() in main.js), whose buttons and rows do
// what they do in the list.
//
// Conversation is not a copy of the terminal: it is the terminal itself, in a
// Herdr window with no frame, whose layout is one block with the agent's
// terminal in it, laid over the part of Conversation left empty for it, the
// slot. Terminal is that slot alone, the same element, so the one window
// goes over whichever of the two shows. Herdr gives such a window what the opened agent needs: it does not
// take the keyboard when it opens, Esc goes to its terminal once the keyboard
// is there, and it closes itself when its terminal ends.
import { div } from "gpui-kit";
import { v_flex, h_flex, Scrollbar } from "gpui-base";
import { openOverlay, closeOverlay, settings, shared } from "herdr";
import { trace } from "./trace.js";

// The lines the opened agent shows in place of what it has none of.
export const NO_PR = "No PR yet";
export const MAKING = "Making a brief…";
export const ENDED = "Session ended: the card merged and ocnus's watch finished its task.";
export const CLOSED_ENDED = "Session ended: the card was closed, and ocnus put its tab away.";
export const NO_AGENT = "No agent is running for this card.";
const READING = "Reading…";
const OPENING = "Opening the agent's terminal…";
// The word a card whose merge is recorded has, and a card's that the human
// closed before it was built, a research card or one closed during its
// write-up, once its end is recorded (task log's word).
const MERGED = "Merged";
const CLOSED = "Closed";

// A word's colour, by its mark, as the card list colours it.
const marks = (t) => ({ stuck: t.ansi1, "needs-human": t.ansi3, ready: t.ansi2, working: t.ansi4 });

// A pull request by its repo and number, as acme/api#7, or a merge request
// on GitLab by its project's full path and number, as group/sub/project!12.
// Each link says which host it is on, so no setting is read.
export function pullName(url) {
  const gl = url.match(/^https?:\/\/[^/]+\/(.+?)\/-\/merge_requests\/(\d+)/);
  if (gl) return `${gl[1]}!${gl[2]}`;
  const m = url.match(/^https?:\/\/[^/]+\/(.+?)\/pull\/(\d+)/);
  return m ? `${m[1]}#${m[2]}` : url;
}

// The card of the entry after the open card's, in the order Needs you lists
// them, going round from the last to the first: the first entry's when the
// open card has none. Null when no other card is listed.
export function nextCard(questions, card) {
  const cards = [];
  for (const q of questions) {
    const c = String(q.card ?? "");
    if (c && !cards.includes(c)) cards.push(c);
  }
  const at = cards.indexOf(card);
  if (cards.length === 0 || (cards.length === 1 && at === 0)) return null;
  return at < 0 ? cards[0] : cards[(at + 1) % cards.length];
}

// How long ago a time ocnus gives in UTC was: just now, then in whole
// minutes, hours or days.
function ago(at) {
  const ms = Date.parse(String(at ?? ""));
  if (!Number.isFinite(ms)) return "";
  const s = Math.max(0, Math.floor((Date.now() - ms) / 1000));
  if (s < 60) return "just now";
  if (s < 3600) return `${Math.floor(s / 60)}m ago`;
  if (s < 86400) return `${Math.floor(s / 3600)}h ago`;
  return `${Math.floor(s / 86400)}d ago`;
}

const has = (v) => typeof v === "string" && v.trim() !== "";

// The opened agent, from what main.js read of the open card, `o`:
//   space, card, title   the card, and the title the list had for it
//   log, error           its JSON from task log, null before the first read,
//                        and what task log said when it could not read it
//   brief, why, making   its brief or why there is none, and whether one is
//                        being made now
//   slices, slicesWhy    where it sits among slices, from linear place, null
//                        before the first read, and what linear place said
//                        when it could not say
//   entries              its questions, as the list draws them
//   folded, line         whether its question box is minimized, and the one
//                        line it is then, drawn by entryLine() in main.js
//   alone                whether its questions stand alone in Conversation,
//                        in place of the terminal, as standsAlone() in
//                        fold.js says
//   briefFolded          whether its brief is minimized to its heading
//   next                 the card Next needing you opens, or null
//   tab, chosen          the tab showing, "conversation", "trace" or
//                        "terminal", and the step chosen in the Trace
//   measure              whether to measure the slot for the terminal's
//                        window: not in the sample `herdr-app check` draws
export function opened(view, o, t) {
  let body;
  if (o.tab === "trace") {
    body = v_flex().id("opened-trace").flex_1().min_h(0).px(20).py(14).overflow_y_scrollbar().mode("always")
      .child(trace(view, o, t));
  } else if (o.tab === "terminal") body = slot(view, o, t);
  else body = conversation(view, o, t);
  return v_flex().size_full().min_h(0)
    .child(header(view, o, t))
    .child(briefOf(view, o, t))
    .child(tabs(view, o, t))
    .child(body);
}

// "← Needs you", which goes back, as Esc does; the card's ID and title and
// its word; its pull requests; and the nine steps by name, told apart by
// their state.
function header(view, o, t) {
  const log = o.log;
  const color = marks(t)[log?.mark] ?? t.muted;
  const pulls = Array.isArray(log?.pulls) ? log.pulls.filter((u) => typeof u === "string") : [];
  const steps = Array.isArray(log?.trace?.steps) ? log.trace.steps : [];
  return v_flex().flex_none().px(20).pt(10).pb(12).gap(10).border_b(1).border_color(t.border)
    .child(h_flex().gap(8).items_center()
      .child(link("opened-back", "← Needs you", t.muted, (_e, cx) => view.back(cx)))
      .child(div().flex_none().text_size(10.5).text_color(t.dim).child("Esc")))
    .child(h_flex().gap(8).items_center()
      .child(div().flex_none().text_size(11.5).text_color(t.dim).child(o.card))
      .child(div().id("opened-title").flex_1().min_w(0).truncate().text_size(14).font_semibold()
        .tooltip(o.title ?? "").child(o.title ?? ""))
      .when(has(log?.word), (el) => el.child(div().flex_none().text_size(11.5).font_semibold().text_color(color)
        .child(log.word))))
    .child(h_flex().flex_wrap().gap(10).items_center()
      .children(pulls.length
        ? pulls.map((url, i) => pullLink(`opened-pull-${i}`, url, t))
        : [div().text_size(12).text_color(t.dim).child(NO_PR)]))
    .when(steps.length > 0, (el) => el.child(h_flex().gap(4).children(steps.map((s) => step(s, color, t)))));
}

// A pull request's link, named as an entry's Open PR button names it. It
// opens the pull request in the browser and runs no command.
function pullLink(id, url, t) {
  return link(id, `${pullName(url)} ↗`, t.foreground, (_e, cx) => {
    try {
      cx.open_url(url);
    } catch {
      // Not a link the system opens.
    }
  });
}

// One of the nine steps, by its state as task log gives it: the step the
// card is at in its word's colour, the steps done in grey, and the steps to
// come, and those its log has nothing for, dim.
function step(s, color, t) {
  const looks = {
    now: [t.foreground, color],
    done: [t.muted, t.muted],
    "not logged": [t.dim, t.border],
  };
  const [text, bar] = looks[s.state] ?? [t.dim, t.raised];
  return v_flex().flex_1().min_w(0).gap(4)
    .child(div().h(3).w_full().rounded(2).bg(bar))
    .child(div().truncate().text_size(10.5).text_color(text).child(String(s.step ?? "")));
}

// The brief: Task, So far and Now, with how long ago it was made, and
// Refresh, which makes a new one. While one is being made it says so, and
// with none it says why in a line. Where the card sits among slices comes
// last, outside both, so that it shows whether or not there is a brief, and
// while one is being made. Minimize, at the end of its heading, leaves the
// heading alone, with Refresh, which still works, and Expand in its place.
function briefOf(view, o, t) {
  const b = o.brief;
  let note = "";
  if (o.making) note = MAKING;
  else if (b) note = `from a copy of the session · the agent keeps going · made ${ago(b.at)}`;
  const parts = [["Task", b?.task], ["So far", b?.so_far], ["Now", b?.now]];
  const block = v_flex().flex_none().px(20).py(12).gap(6).border_b(1).border_color(t.border)
    .child(h_flex().gap(8).items_center()
      .child(div().flex_none().text_size(11).font_semibold().text_color(t.muted).child("Brief"))
      .child(div().flex_1().min_w(0).truncate().text_size(11).text_color(t.dim).child(note))
      .child(link("opened-refresh", "Refresh", o.making ? t.dim : t.muted,
        (_e, cx) => { if (!o.making) view.refreshBrief(cx); }))
      .child(link("opened-brief-fold", o.briefFolded ? "Expand" : "Minimize", t.muted,
        (_e, cx) => view.foldBrief(!o.briefFolded, cx))));
  if (o.briefFolded) return block;
  return block
    .when(Boolean(b) && !o.making, (el) => el.children(parts.map(([label, text]) =>
      div().text_size(12.5).whitespace_normal().text_color(t.foreground).child(`${label}: ${text ?? ""}`))))
    .when(!b && !o.making && has(o.why), (el) => el.child(div().text_size(12).whitespace_normal()
      .text_color(t.dim).child(o.why)))
    .children(slicesOf(o, t));
}

// Where the card sits among slices, as `linear place` gives it: each list's
// line, such as Slice 2 of 3 of ABC-100 Orders, then a row for each slice.
// When linear place could not say, what it said, in a dim line in their
// place. Nothing for a card with neither a parent nor slices of its own, or
// before the first read.
function slicesOf(o, t) {
  if (has(o.slicesWhy)) return [div().text_size(12).whitespace_normal().text_color(t.dim).child(o.slicesWhy)];
  const lists = Array.isArray(o.slices?.lists) ? o.slices.lists : [];
  return lists.map((list, i) => v_flex().pt(4).gap(2)
    .child(div().text_size(12.5).font_medium().whitespace_normal().text_color(t.foreground)
      .child(String(list?.line ?? "")))
    .children((Array.isArray(list?.slices) ? list.slices : [])
      .map((s, j) => sliceRow(`opened-slice-${i}-${j}`, s, t))));
}

// One slice's row: its ID, its status in Linear and its title, cut short to
// fit, with the whole title on hover. The open card's row is bright and
// marked →.
function sliceRow(id, s, t) {
  const on = s?.current === true;
  return h_flex().gap(8).items_center().text_size(12)
    .child(div().w(12).flex_none().text_color(t.foreground).child(on ? "→" : ""))
    .child(div().flex_none().text_color(on ? t.foreground : t.dim).child(String(s?.id ?? "")))
    .child(div().flex_none().text_color(on ? t.foreground : t.muted).child(String(s?.status?.name ?? "")))
    .child(div().id(id).flex_1().min_w(0).truncate().text_color(on ? t.foreground : t.muted)
      .tooltip(String(s?.title ?? "")).child(String(s?.title ?? "")));
}

// Conversation, Trace and Terminal, in that order, the one showing lit, and
// "Next needing you →", which cannot be pressed with no other card listed.
function tabs(view, o, t) {
  const tab = (id, label, lit, name) => div().id(id).flex_none().py(10).text_size(12.5).font_medium()
    .text_color(lit ? t.foreground : t.muted).border_b(2).border_color(lit ? t.foreground : t.background)
    .cursor_pointer().on_click((_e, cx) => view.show(name, cx)).child(label);
  const on = o.tab === "trace" || o.tab === "terminal" ? o.tab : "conversation";
  return h_flex().flex_none().px(20).gap(18).items_center().border_b(1).border_color(t.border)
    .child(tab("opened-tab-conversation", "Conversation", on === "conversation", "conversation"))
    .child(tab("opened-tab-trace", "Trace", on === "trace", "trace"))
    .child(tab("opened-tab-terminal", "Terminal", on === "terminal", "terminal"))
    .child(div().flex_1())
    .child(o.next
      ? link("opened-next", "Next needing you →", t.foreground, (_e, cx) => view.openNext(o.next, cx))
      : div().flex_none().text_size(12).text_color(t.dim).opacity(0.6).child("Next needing you →"));
}

// The card's entries, while it asks, then the slot that the terminal's
// window goes over. The entries show in a box as tall as they are, up to
// 320 px, which scrolls the rest, with a bar laid over it that shows while
// there is more to see. As Herdr's own mods draw a capped list, the box
// holds a plain scroll area, round a column that keeps the entries' height:
// overflow_y_scrollbar() wraps the element it is called on, so a cap there
// never reaches the layout, and a long question was cut off with nothing to
// scroll. Minimized, the box holds the one line main.js gives in place of
// the scroll area. The slot reaches the right and bottom edges of the block,
// and so of the app window, and takes what the box leaves, so the terminal's
// window follows the box as it grows and shrinks. While the questions stand
// alone, the box is the whole tab: it takes what the slot would have, with
// no cap, and scrolls only what the tab cannot hold, and there is no slot, so
// neither the terminal's window nor its line shows.
function conversation(view, o, t) {
  if (o.alone) {
    return v_flex().flex_1().min_h(0)
      .child(div().relative().flex_1().min_h(0)
        .child(v_flex().id("opened-entries").size_full().overflow_y_scroll()
          .child(v_flex().flex_none().px(20).py(12).gap(10).children(o.entries)))
        .child(Scrollbar.vertical("opened-entries").mode("always").absolute().inset_0()));
  }
  return v_flex().flex_1().min_h(0)
    .when(o.entries.length > 0, (el) => el.child(div().relative().flex_none().border_b(1).border_color(t.border)
      .when(o.folded, (box) => box.child(o.line))
      .when(!o.folded, (box) => box
        .child(v_flex().id("opened-entries").max_h(320).overflow_y_scroll()
          .child(v_flex().flex_none().px(20).py(12).gap(10).children(o.entries)))
        .child(Scrollbar.vertical("opened-entries").mode("always").absolute().inset_0()))))
    .child(slot(view, o, t));
}

// The slot that the terminal's window goes over, which Conversation draws
// under its question box and Terminal over its whole tab. It is one element,
// with one id, so Herdr reports its size as it is laid out on either tab, and
// the window follows it, as when the brief is minimized or expanded. Under
// the window it holds a line: that the terminal is opening, that the log is
// being read or what task log said, and with no terminal, that no agent is
// running or that the session ended, by the card's word.
function slot(view, o, t) {
  const log = o.log;
  const terminal = has(log?.terminal) ? log.terminal : null;
  let line = OPENING;
  if (!log) line = o.error ?? READING;
  else if (terminal === null) line = log.word === MERGED ? ENDED : log.word === CLOSED ? CLOSED_ENDED : NO_AGENT;
  return v_flex().id("opened-slot").flex_1().min_h(0).w_full().px(20).py(14)
    .when(o.measure, (el) => el.on_size_change((size, cx) => view.slotSized(size, cx)))
    .child(div().text_size(12.5).text_color(t.dim).whitespace_normal().child(line));
}

function link(id, label, color, action) {
  return div().id(id).flex_none().text_size(12).text_color(color).cursor_pointer()
    .hover((s) => s.opacity(0.8)).on_click(action).child(label);
}

// --- the terminal's window ----------------------------------------------------

// Where the terminal's window goes: over the slot, which ends at the right
// and bottom edges of the app window, as the vibe layout's right column does.
// Its place is in window px, the app window's size less the slot's, and its
// size in the px a mod writes, the slot's over the zoom. Null for no window:
// no slot measured in the layout showing, or no terminal to show. Undefined
// when the app window's size cannot be read now, which changes nothing.
function spot(view) {
  const slot = view.slot;
  const terminal = view.terminal();
  if (!slot || !terminal || slot.layout !== shared("layout")) return null;
  let size;
  try {
    size = window.viewport_size();
  } catch {
    return undefined;
  }
  const zoom = Number(settings().zoom) || 1;
  return {
    terminal,
    x: Math.max(0, Math.round(size.width - slot.width)),
    y: Math.max(0, Math.round(size.height - slot.height)),
    width: Math.round((slot.width / zoom) * 100) / 100,
    height: Math.round((slot.height / zoom) * 100) / 100,
  };
}

// Opens the terminal's window where it goes, or opens it again when its
// place, its size or its terminal has changed, and closes it when there is
// no window to show. Its layout is the terminal's block alone.
export function place(view) {
  const want = spot(view);
  if (want === undefined) return;
  const key = want ? JSON.stringify(want) : null;
  if (key === view.windowKey) return;
  shut(view);
  if (!want) return;
  try {
    view.windowId = openOverlay({
      kind: "window",
      frame: "none",
      at: { x: want.x, y: want.y },
      width: want.width,
      height: want.height,
      layout: { type: "block", content: { terminal: want.terminal } },
    });
    view.windowKey = key;
  } catch {
    // Herdr would not open it: the slot's line shows instead.
  }
}

// Closes the terminal's window, when one is open.
export function shut(view) {
  if (view.windowId !== null) {
    try {
      closeOverlay(view.windowId);
    } catch {
      // Closed already, as when its terminal ended.
    }
  }
  view.windowId = null;
  view.windowKey = null;
}
