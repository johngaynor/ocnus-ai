// When the opened agent's question box stays minimized, and when it takes the
// whole of Conversation. A click on Minimize keeps the IDs of the questions
// the box held then, and the box stays one line only while every question
// listed for the card now was among them: a new question opens it again, so
// a minimized box never hides a question the human has not seen. While the
// card's questions wait and its agent is not running, the box stands alone:
// no terminal shows under it, since there is no agent in it, and the box
// fills the tab, with no Minimize. main.js draws the box by these, and opens
// it for good once the first no longer holds. Which terminal each of the
// opened agent's tabs shows is here too: Terminal shows the card's terminal
// whatever its questions, with no box over it. It imports nothing, so node
// runs it in the tests (test/handoff-opened.sh), as Herdr does.

// Whether the box stays minimized: `seen` is the IDs it held when it was
// minimized, or null while it is open, and `ids` the IDs of the card's
// questions listed now.
export function stillFolded(seen, ids) {
  return Array.isArray(seen) && Array.isArray(ids) && ids.every((id) => seen.includes(id));
}

// Whether the box stands alone, in place of the terminal: `questions` are the
// card's questions as `task asks` lists them, and at least one waits and none
// has an agent running, parked or not. False for a question with no
// `running`, as from an ocnus before it, so the terminal shows as it did.
export function standsAlone(questions) {
  return Array.isArray(questions) && questions.length > 0 && questions.every((q) => q?.running === false);
}

// The terminal the opened agent's tab `tab` shows, or null for none: `tab` is
// "conversation", "trace" or "terminal", `terminal` the one task log gives,
// and `questions` the card's, as standsAlone() takes them. Trace shows none.
// Conversation shows none while its questions stand alone, and otherwise the
// terminal. Terminal shows the terminal whatever the questions: a running
// agent's while a question waits, and the tab's own shell while no agent
// runs and the tab is open. Null for an empty or missing terminal, as once
// the card's tab is closed.
export function tabTerminal(tab, terminal, questions) {
  if (typeof terminal !== "string" || terminal === "") return null;
  if (tab === "terminal") return terminal;
  if (tab === "conversation" && !standsAlone(questions)) return terminal;
  return null;
}
