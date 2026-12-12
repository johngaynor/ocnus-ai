# Recording the host: what a reading never holds

- **What a reading never holds**: another app's name, a command line, a file's contents, a window title, a prompt or a reply, and no address, host or site reached, or the network's name: the Wi-Fi is never asked which network it has joined.
  The agents' processes are known by number alone, and a process outside their terminals counts only in the rest: not even its number is written down, and the recorder never asks for its time.
  `nettop` lists every process with its bytes; their names are dropped as they are read, and their numbers and bytes are kept in the recorder's memory until the next reading, never in a file.
  Whatever else a tool prints is never kept.
  Every column is a number but the card, phase and step of a share, a split and a wait on the model, and a test run's card, repo and machine, and those hold only the values ocnus gives them: a card ID, `write-up` or `build`, one of that phase's steps, the name of one of the space's repos, and, for a run sent to another machine, the name `"tests_hosts"` in the settings file gives that machine.
  Any other value, such as a label that is not a card ID, is left empty.
  The space's name and the tab's are never kept, and nothing of a test run's command line but its fingerprint, nor its folder or its branch: time's file holds numbers, and goes with the run.
  A marks file holds a mark and a time a line, and nothing of what the agent was given or did; its space and card are only in its path.
