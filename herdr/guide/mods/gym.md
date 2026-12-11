# The `gym` mod

The gym floor: every agent running in Herdr, in any space, as a pixel-art lifter on one open gym floor.
The `gym` layout shows it alone (see [The `gym` layout](../layouts/gym.md)), and `showcase` places it in a row of its own.

## Where it comes from

It is ported from the Agent Gym in gaynor-agent/agent-gym, `mods/agent-gym` at commit `1af39a2`: its 3D floor, `floor3d.js`, as `floor.js`, its geometry, `gym3d-data.js`, unchanged, its colours and its text helper, from `kit.js`, the sprites the floor draws, in `sprites3d/`, and its two pixel fonts, Pixelify Sans and Press Start 2P, in `fonts/`, each with its SIL Open Font License beside it.
It takes only the sprites for the neutral shirt, and for the purple one on the turfs, whose only art it is, since agent-gym's other shirts stand for loops ocnus does not have: 498 of agent-gym's 1,614.
Nothing else of agent-gym's is in it.

## Who is on the floor

- **Every agent Herdr lists is a lifter**, as Herdr's `agents()` gives them: agents on cards, Brainstorm and Orchestrate chats, and agents started by hand, in every space.
- **A lifter lifts while Herdr says its agent is working**, and stands at its machine otherwise: blocked, done or idle.
- **A new agent arrives by car** and walks in through the front door to its spot, as on agent-gym's floor.
  The agents already running when the floor first draws are at their spots already.

## One open floor

- **The floor has no areas by loop, space or task.**
  A new agent takes the first free machine of the 32, in the order the gym's data lists them, whatever its space or card.
- **It keeps that machine for as long as its session lives**, while Herdr lists its terminal, and the machine is free again once its agent exits or its tab closes.
- **When every machine is taken, the next agents wait in the lobby**, which has eight seats, and any the lobby has no seat for are counted on the floor, as `+N waiting outside`.
  A lifter in the lobby takes a machine as soon as one is free, before any that came after it.
- **Every lifter wears the neutral shirt**, but on the turfs in the middle of the floor, the push-ups, the kettlebells and the pull-ups, whose only art is agent-gym's purple shirt.
  The machine a lifter walks to says where it stands on the floor, and nothing of what the agent is doing.

Who lifts and where each lifter stands is worked out in `lifters.js`, which imports nothing, so that the tests run it with node (`test/gym.sh`).

## Look only

- **Clicking a lifter or the floor does nothing.**
  It has none of agent-gym's Coach panel, quick replies, `+` buttons, folder picker, sample toggle, loop controls, 2D view, or CPU and Usage cards.
- **It reads `agents()` alone**, runs no command and writes nothing.
  Nothing outside ocnus is installed or written for it: no Claude Code hooks, status line, launch agent, `gym-toast`, control files or Entourage `state.json`.
- **It redraws only when the floor changes**: when a working lifter's lift turns to its other frame, five times a second while an agent arrives, and when Herdr's list of agents changes.
  A floor where nobody lifts or arrives is not redrawn by the clock, and nothing is redrawn by it while the window is hidden.
- **Under `herdr-app check` it draws a sample**: lifters working and standing, every machine taken, every lobby seat taken, and three more waiting outside.
