// The pills of a space's chat place: Brainstorm, Orchestrate and Admin, one
// for each kind of chat the space always runs, which take the place of its
// title, and the line beside them, or on a layout with no block for the
// chat, the line that says where the chat shows. It is apart from main.js, and imports
// nothing, so that the tests can run it with node (test/brainstorm.sh). So it
// uses only what any JavaScript has: nothing of Herdr's, and nothing of
// node's.

// The kinds of chat, in the order their pills are drawn, each the command
// that lists its chats: `ocnus brainstorm`, `ocnus orchestrate` and
// `ocnus admin`.
export const KINDS = ["brainstorm", "orchestrate", "admin"];

// What each pill says.
export const LABELS = { brainstorm: "Brainstorm", orchestrate: "Orchestrate", admin: "Admin" };

// What the line beside the pills says the picked kind may do, after the
// space's name.
export const ABOUT = {
  brainstorm: "Claude · thinks out loud, makes, changes and starts cards",
  orchestrate: "Claude · says what is stuck and why, makes and changes cards",
  admin: "Claude · every tool, no permission prompts, asks first before anything it cannot undo",
};

// Which pill is picked, from what each kind's answer says, as
// { brainstorm: answer, orchestrate: answer, admin: answer }, each an answer
// of its command, or null when there is none: the kind each answer says is
// picked, which is the kind of the chat shown last in the space. When they
// say different kinds, as answers read a moment apart may, it is the one
// read last, that of the last kind of KINDS that says one, Admin's. When
// none says one, as before any chat has shown, it is the one picked now, or
// else Brainstorm.
export function picked(answers, now = null) {
  const says = KINDS.map((k) => answers?.[k]?.picked).filter((p) => KINDS.includes(p));
  if (says.length > 0) return says[says.length - 1];
  return KINDS.includes(now) ? now : KINDS[0];
}

// The pills to draw, in order, from each kind's chats, as
// { brainstorm: [...], orchestrate: [...], admin: [...] }, and the kind
// picked: each with its kind, what it says, how many of its chats are open,
// and whether it is the one picked. A kind whose chats are not known, as before they have
// been read or on a layout that does not read them, has no count, null,
// rather than none.
export function pills(chats, kind) {
  return KINDS.map((k) => ({
    kind: k,
    label: LABELS[k],
    count: Array.isArray(chats?.[k]) ? chats[k].length : null,
    on: k === kind,
  }));
}

// The line beside the pills: the space's name, then what the picked kind
// may do.
export function about(space, kind) {
  return `${space} · ${ABOUT[KINDS.includes(kind) ? kind : KINDS[0]]}`;
}

// The line the header draws on a layout with no block for the chat, from the
// names of Herdr's layouts, as layouts() gives them: that the chat shows on
// each of the vibe and hive layouts that is one of them, and that this
// layout has no place for the chat where neither is, as on a machine whose
// install left both out, so that it never names a layout the machine does
// not have. A name matches only as it is, and anything that is not a list of
// names has neither in it. Each line is whole, so that it reads as a sentence.
export function elsewhere(names) {
  const has = (n) => Array.isArray(names) && names.includes(n);
  if (has("vibe") && has("hive")) return "The chat shows on the vibe and hive layouts.";
  if (has("vibe")) return "The chat shows on the vibe layout.";
  if (has("hive")) return "The chat shows on the hive layout.";
  return "This layout has no place for the chat.";
}
