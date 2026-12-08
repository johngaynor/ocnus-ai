# Recording the host: working or waiting

- **Working or waiting.**
  Each reading counts the agents open as working or as waiting, and each share says whether its agent was working.
  An agent is working while it takes its turn, and waiting while it is open but its turn has ended, it waits on you in its tab, it hit an error, or it has reported no status.
  That is the status herdr-core gives its terminal, `working` or else `idle`, `done`, `blocked`, `error` or none, read from the same list of each space's terminals the recorder asks hc for before every reading, so it asks hc for nothing more.
  A tab that holds its shell alone is not open, so it is neither, whatever its status.
