# Recording the host: each agent's share, and its work

- **Each agent's share, and its work.**
  With each reading go the shares of the terminals labelled with one of your spaces, one each: the CPU and memory of every process under that terminal, the agent and every command it started, such as a test run, included.
  A process is under the first terminal that reaches it, so none counts toward two, and the shares add up to the reading's `cpu_agents` and `mem_agents_mb`.
  A tab that holds its shell alone has a share too, marked as not open.
  Each share names its terminal's work, from what herdr-core and the hand-offs say:
  - **its card**, the terminal's `ocnus.card` label, which `task new` and `task start` give it, when that is a card ID;
  - **its phase**, the write-up phase when its tab, its `ocnus.tab` label, is named after the card, as `task new` names it, and the build phase otherwise, as `task start` names the tab after the task;
  - **the step that card is in**, from its latest hand-off in its space: the step it names as next when it is done, and its own step otherwise.
    It is left empty when it is not one of the phase's steps, as for a write-up tab still open once `task start` has started the build phase.

  hc is asked for a terminal's labels once, with its process.
  The step is read once a reading, with one `sqlite3` that opens `ocnus.db` read-only, so the recorder never changes a hand-off, and never makes the store when there is none.
