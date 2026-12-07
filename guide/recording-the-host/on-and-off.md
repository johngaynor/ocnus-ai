# Recording the host: on and off

- **On and off.**
  `host on` makes `~/.config/ocnus/host/`, with the readings in `readings.db` there, and recording is on while that folder is there.
  It checks first that the machine is a Mac, and that `sqlite3`, `jq` and Herdr's `hc` are installed.
  `host off` stops the recorder and deletes the folder, every reading with it, each agent's share and the work it names, the test runs and their shares, and the marks of the agents' time, their splits and the waits on the model, included.
  The hand-offs are kept elsewhere, in `ocnus.db`, so `host off` never touches one.
  Each says so when recording is already on or off.
- **From the settings button.**
  The settings button's Host recording row has the values on and off, and a click on one does the same as `host on` or `host off` (see [The `agent-settings` mod](../../herdr/guide/mods/agent-settings.md)).
  Its hint says that turning it off deletes every reading, and one click on off does so, with nothing to confirm.
  When `host on` refuses, as on a machine that is not a Mac, the popup shows what it said, and the row still shows off.
- **For programs**, `host --json` says which, as one line: `{"host":"on"}` while the folder is there, and `{"host":"off"}` while it is not.
  The settings button reads it to mark the row.
