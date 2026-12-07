# Recording the host: the recorder

- **The recorder** is one terminal in herdr-core, called `ocnus-host`, running `ocnus host record`.
  `hc attach ocnus-host` shows it.
  `host on`, `task new`, `task start` and `task build` start it while recording is on, so it starts with the first agent.
  hc lets one live terminal hold a name, so there is never a second one.
  An agent never waits on it: when it cannot start, the agent starts anyway, and nothing is said.
  Its terminal has no `herdr.space` label, so the Herdr app never shows it as a tab, and no parent, so it goes on when the tab that started it closes.
