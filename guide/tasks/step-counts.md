# Tasks: the Step counts section

On the `default` layout, the Step counts section, right above Usage in the sidebar, shows where every card of the space that is showing stands, at a glance: the eight steps, from `define` to `pr`, each with a dot for every card that stands on it, and how many there are.
A dot is amber when its card needs you, waiting on you or with its agent blocked on a prompt in its tab; blue while its agent is working; green, at `pr`, once the card is ready to merge, with its pull requests all open, none in conflict and every check on them passed; and red when `task log` says its agent is stuck or has stopped, or that a pull request of the card's is closed, in conflict or unwatched.
`start` has no dots: it says how many approved cards are held, their work not yet started.
The section draws what `task log <space> --json` counts, and updates on its own.
See [herdr/guide/mods/step-counts.md](../../herdr/guide/mods/step-counts.md#the-step-counts-section).
