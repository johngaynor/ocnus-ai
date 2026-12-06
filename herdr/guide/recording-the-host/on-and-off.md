# Recording the host: on and off

- **On and off.**
  `host on` makes `~/.config/ocnus/host/`, with the readings in `readings.db` there, and recording is on while that folder is there.
  It checks first that the machine is a Mac, and that `sqlite3`, `jq` and Herdr's `hc` are installed.
  `host off` stops the recorder and deletes the folder, every reading with it, each agent's share and the work it names, the test runs and their shares, and the marks of the agents' time, their splits and the waits on the model, included.
  The hand-offs are kept elsewhere, in `ocnus.db`, so `host off` never touches one.
  Each says so when recording is already on or off.
