# The `gym` mod

The gym floor: every agent running in Herdr, in any space, as a pixel-art lifter on one open gym floor, showing which agents need you, which are done and which card each is on.
The `gym` layout shows it alone (see [The `gym` layout](../layouts/gym.md)), and `showcase` places it in a row of its own.

## Where it comes from

It is ported from the Agent Gym in gaynor-agent/agent-gym, `mods/agent-gym` at commit `1af39a2`: its 3D floor, `floor3d.js`, as `floor.js`, its geometry, `gym3d-data.js`, unchanged, its colours and its text helper, from `kit.js`, the sprites the floor draws, in `sprites3d/`, with the two bubbles from its `sprites/`, and its two pixel fonts, Pixelify Sans and Press Start 2P, in `fonts/`, each with its SIL Open Font License beside it.
It takes only the sprites for the neutral shirt, and for the purple one on the turfs, whose only art it is, since agent-gym's other shirts stand for loops ocnus does not have: 498 of agent-gym's 1,614.
Nothing else of agent-gym's is in it.

## Who is on the floor

- **Every agent Herdr lists is a lifter**, as Herdr's `agents()` gives them: agents on cards, Brainstorm and Orchestrate chats, and agents started by hand, in every space.
- **A lifter lifts while Herdr says its agent is working**, and stands at its machine otherwise: blocked, done or idle.
- **A lifter on a card has the card's ID on a tag under it**, from the `ocnus.card` label of its terminal, as Herdr's `terminals()` gives it.
  A chat or an agent started by hand has no tag.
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

## Who needs you and who is done

Each lifter has a state, which the floor shows within 5 seconds of a change:

| State | It shows | An agent on a card | An agent with no card |
|---|---|---|---|
| Waiting on you | agent-gym's amber "needs a spot" bubble above it, standing | `ocnus task asks` lists a question for its card | Herdr says it is blocked, as on a permission prompt |
| Working | It lifts | Herdr says it is working, and no question waits | Herdr says it is working |
| Done | agent-gym's green check above it, standing | Herdr says it is done or idle, and no question waits | Herdr says it is done or idle |
| Standing | Nothing above it | Herdr says it is blocked, and no question waits | Never |

- **Who waits on you comes from ocnus's own sources**: for an agent on a card, the questions `ocnus task asks --all --json` lists, matched by the `ocnus.space` and `ocnus.card` labels of its terminal, and for one with no card, Herdr's status.
  None of it needs agent-gym's hooks.
- **The questions are read every 3 seconds**, and at once when an agent's status changes, but only while the window is shown.
  It runs the `ocnus` on Herdr's `PATH`, or the copy this mod is linked from when that one cannot start, as the Needs you mod does.
- **When a read fails, the floor keeps its last read** and says what ocnus said on one line at its foot, until a read works again.
  Until the first read works, no agent on a card shows as waiting.
- **The billboard counts the floor**: `N working · N waiting on you`, of every lifter, those in the lobby and outside too.
  With no agent running, the floor is empty and both numbers read 0.

Who lifts, who waits on you, who is done and where each lifter stands is worked out in `lifters.js`, which imports nothing, so that the tests run it with node (`test/gym.sh`).

## Look only

- **Clicking a lifter or the floor does nothing.**
  It has none of agent-gym's Coach panel, quick replies, `+` buttons, folder picker, sample toggle, loop controls, 2D view, or CPU and Usage cards.
- **It reads Herdr's `agents()` and `terminals()`**, runs no command but `ocnus task asks --all --json`, and writes nothing.
  Nothing outside ocnus is installed or written for it: no Claude Code hooks, status line, launch agent, `gym-toast`, control files or Entourage `state.json`.
- **It redraws only when the floor changes**: when a working lifter's lift turns to its other frame, five times a second while an agent arrives, when Herdr's list of agents changes, and when a read of the questions changes what it read.
  A floor where nobody lifts or arrives is not redrawn by the clock, and nothing is redrawn by it while the window is hidden.
- **Under `herdr-app check` it draws a sample**: a lifter in each state, on a card and on none, every machine taken, every lobby seat taken, three more waiting outside, the billboard's numbers and the line a failed read shows.
