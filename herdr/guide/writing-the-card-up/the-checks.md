# Writing the card up: the checks

- **`task new` checks first.**
  An unknown space, something that is not a card ID, Herdr not installed, herdr-core not running and not starting (see [Writing the card up: the tab and its terminal](the-tab-and-its-terminal.md)), no harness on your `PATH`, the skills not linked into `~/.claude/skills`, or, for `claude`, the write-up phase profile not linked into `~/.claude/agents` stops it before anything is opened.
  Run `ocnus update` to link them.
  So does a settings file that is not valid settings, for `claude`, saying what in it is wrong.
  For a research card, the skill and the phase profile it checks are `sdlc-research` and the research one, once Linear has said the card's type (see [Tasks: research cards](../../../guide/tasks/research-cards.md)).
- **With a Linear key saved, it checks that Linear has the card**, so a mistyped ID stops it before an agent starts.
  It looks the card up by its team's key and number, so it does not check that the card is one of the space's teams.
  Only a definite no stops it: with no key saved, Linear is not asked, and when Linear cannot be asked (the network, a rejected key, no `curl` or `jq`), the card starts as before, with a note saying why.
  The same answer gives the card's type, which picks the agent: a card typed `research` gets the research agent (see [Tasks: research cards](../../../guide/tasks/research-cards.md)), and any other card, or one whose type Linear did not give, is written up.
