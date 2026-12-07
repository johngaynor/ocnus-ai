# Recording the host: only while an agent is open

- **Only while an agent is open.**
  Before each reading the recorder asks herdr-core for the terminals labelled with one of your spaces, and counts an agent open while its terminal's shell has a child: once the agent ends, its tab holds a login shell alone.
  With none open, it exits without a reading.
  It also exits when the host folder has gone, and when `hc kill` hangs it up.
