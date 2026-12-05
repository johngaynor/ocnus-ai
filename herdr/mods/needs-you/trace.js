// Trace: the open card's latest run on one timeline, a row for each of the
// seven steps, as `ocnus task log <space> <card> --json` gives it in trace
// (cli/lib/trace.sh). Each row has a bar for each stretch of the step's time,
// grey while the agent worked and amber while it waited on the human, at the
// stretch's offset in the run and as long as its time beside the others, and
// says how long the step took and how long it waited. Under the rows is what
// the chosen step recorded, the latest one until a row is clicked.
//
// Every state, time and text arrives from the command: this draws them, and
// works out nothing but where each bar goes, from its offset and seconds over
// the run's.
import { div } from "gpui-kit";
import { v_flex, h_flex } from "gpui-base";

// The least width of a bar, so that a step of seconds still shows beside a
// wait of hours.
const LEAST_PX = 3;
const READING = "Reading…";

const has = (v) => typeof v === "string" && v.trim() !== "";
const list = (v) => (Array.isArray(v) ? v.filter((x) => x !== null && typeof x === "object") : []);

// The Trace of the open card `o`, as opened.js has it: what the command said
// in place of the rows when the log could not be read, and a line for a card
// with no hand-off yet.
export function trace(view, o, t) {
  const tr = o.log?.trace;
  if (o.error) return line(o.error, t.blocked);
  if (!o.log) return line(READING, t.dim);
  if (!tr || typeof tr !== "object") return line(`No hand-offs recorded for ${o.card} yet.`, t.dim);
  const steps = list(tr.steps);
  const total = Math.max(Number(tr.seconds) || 0, 1);
  const chosen = steps.find((s) => s.step === o.chosen) ?? latest(steps);
  return v_flex().gap(8)
    .child(h_flex().gap(14).items_center().text_size(12)
      .child(div().flex_none().text_color(t.foreground).child(`total ${tr.took ?? ""}`))
      .child(div().flex_none().text_color(Number(tr.waited) > 0 ? t.ansi3 : t.muted)
        .child(`waited on you ${tr.waited_for ?? ""}`))
      .child(div().flex_1())
      .child(key("agent working", t.muted, t))
      .child(key("waiting on you", t.ansi3, t)))
    .child(v_flex().gap(2).children(steps.map((s) => row(view, s, s === chosen, total, t))))
    .when(Boolean(chosen), (el) => el.child(detail(chosen, t)));
}

function line(text, color) {
  return div().py(4).text_size(12.5).text_color(color).whitespace_normal().child(text);
}

// A colour of the bars, and what it means.
function key(text, color, t) {
  return h_flex().flex_none().gap(5).items_center()
    .child(div().size(8).rounded(2).bg(color))
    .child(div().text_size(11).text_color(t.dim).child(text));
}

// The step whose time came last: the one with the latest pass, the later
// step when two began together, as the step under way begins when the one
// before it ends. With no pass at all, the step the card stands on.
function latest(steps) {
  let found = null;
  let at = "";
  for (const s of steps) {
    for (const p of list(s.passes)) {
      if (String(p.start ?? "") >= at) {
        found = s;
        at = String(p.start ?? "");
      }
    }
  }
  return found ?? steps.find((s) => s.state === "now") ?? null;
}

// A step's row: its name, its bars, the flag mark when one of its hand-offs
// has flags, and its times, with "now" on the step still going on. A step
// with no pass shows its state in place of bars, as not reached or not
// logged. A click shows what it recorded.
function row(view, s, chosen, total, t) {
  const passes = list(s.passes);
  const open = passes.some((p) => p.open === true);
  let times = String(s.state ?? "");
  if (passes.length) {
    times = String(s.took ?? "");
    if (Number(s.waited) > 0) times += ` · waited ${s.waited_for ?? ""}`;
    if (open) times += " · now";
  }
  const bars = [];
  for (const p of passes) {
    const stretches = list(p.stretches);
    // A pass with no time, as start's, is a mark at its place.
    if (stretches.length === 0) bars.push(bar({ kind: "work", seconds: 0, offset: p.offset, open: false }, total, t));
    for (const x of stretches) bars.push(bar(x, total, t));
  }
  return h_flex().id(`trace-${s.step}`).gap(8).items_center().px(6).py(5).rounded(6)
    .bg(chosen ? t.raised : t.background).cursor_pointer().hover((st) => st.bg(t.hover))
    .on_click((_e, cx) => view.choose(s.step, cx))
    .child(div().w(72).flex_none().truncate().text_size(12)
      .text_color(passes.length ? t.foreground : t.dim).child(String(s.step ?? "")))
    .child(passes.length
      ? div().flex_1().min_w(0).h(10).relative().children(bars)
      : div().flex_1().min_w(0).text_size(11.5).text_color(t.dim).child(String(s.state ?? "")))
    .child(div().w(12).flex_none().text_size(12).text_color(t.ansi3).child(s.flags === true ? "⚑" : ""))
    .child(div().w(132).flex_none().truncate().text_right().text_size(11.5)
      .text_color(open ? t.foreground : t.muted).child(passes.length ? times : ""));
}

// A stretch's bar: at its offset over the run's seconds, as long as its own
// seconds, never under LEAST_PX wide; amber for a wait and grey for work. The
// stretch still going on has a bright edge where it reaches now.
function bar(x, total, t) {
  const left = Math.min(100, Math.max(0, ((Number(x.offset) || 0) / total) * 100));
  const width = Math.min(100 - left, Math.max(0, ((Number(x.seconds) || 0) / total) * 100));
  return div().absolute().top(0).h_full().left(`${left.toFixed(3)}%`).w(`${width.toFixed(3)}%`)
    .min_w(LEAST_PX).rounded(2).bg(x.kind === "wait" ? t.ansi3 : t.muted)
    .when(x.open === true, (el) => el.border_r(2).border_color(t.foreground));
}

// What the chosen step recorded: each time the card was in it, with its
// clock and times, then each of its hand-offs, with when it happened, its
// summary, its flags, and any question with its options and the human's
// answer.
function detail(s, t) {
  const passes = list(s.passes);
  const lines = {
    "not reached": "The card has not reached this step.",
    "not logged": "The card went past this step, and its log has nothing for it.",
  };
  return v_flex().gap(10).mt(6).pt(10).border_t(1).border_color(t.border)
    .child(h_flex().gap(8).items_center()
      .child(div().flex_none().font_semibold().child(String(s.step ?? "")))
      .child(div().flex_1().min_w(0).truncate().text_size(11.5).text_color(t.muted)
        .child(passes.length ? `${s.took ?? ""}${Number(s.waited) > 0 ? ` · waited ${s.waited_for ?? ""}` : ""}` : "")))
    .when(passes.length === 0, (el) => el.child(line(lines[s.state] ?? "Nothing is recorded for this step yet.", t.dim)))
    .children(passes.map((p, i) => pass(p, i, passes.length, t)));
}

function pass(p, i, n, t) {
  const head = [n > 1 ? `Time ${i + 1} of ${n}` : "", p.clock ?? "", p.took ?? "",
    Number(p.waited) > 0 ? `waited ${p.waited_for ?? ""}` : "", p.open === true ? "now" : ""].filter(Boolean).join(" · ");
  const handoffs = list(p.handoffs);
  return v_flex().gap(6)
    .child(div().text_size(11.5).text_color(t.muted).child(head))
    .when(handoffs.length === 0, (el) => el.child(div().text_size(12).text_color(t.dim).child("Nothing recorded yet.")))
    .children(handoffs.map((h) => handoff(h, t)));
}

function handoff(h, t) {
  const asked = has(h.question) || has(h.answer);
  const text = (s, color) => div().text_size(12.5).whitespace_normal().text_color(color).child(s);
  return v_flex().gap(3).pl(8).border_l(2).border_color(asked ? t.ansi3 : t.border)
    .child(h_flex().gap(8)
      .child(div().w(38).flex_none().text_size(11.5).text_color(t.dim).child(String(h.clock ?? "")))
      .child(div().flex_1().min_w(0).truncate().text_size(12.5).child(String(h.label ?? ""))))
    .when(has(h.summary), (el) => el.child(text(h.summary, t.foreground)))
    .when(has(h.flags), (el) => el.child(text(`⚑ ${h.flags}`, t.ansi3)))
    .when(has(h.question), (el) => el.child(text(`Asked you: ${h.question}`, t.foreground)))
    .when(has(h.options), (el) => el.child(text(`Options: ${h.options}`, t.muted)))
    .when(has(h.answer), (el) => el.child(text(`You answered: ${h.answer}`, t.foreground)))
    .when(has(h.reason), (el) => el.child(text(h.reason, t.blocked)));
}
