---
name: mod-check
description: Check a change to a Herdr mod in the ocnus repo before it merges, by diffing the element tree that `herdr-app check <mod> --print-spec` builds for the worktree's copy of each changed mod against origin/main's copy, taking a `herdr-app shot` of the changed mod in a second Herdr window on the worktree's mods for what that diff cannot show, and judging from the diff and the picture each Done when item about what a mod shows. Use this in the build step and the review step of an ocnus card that changes a file under `herdr/mods/`, and whenever asked to check what a changed mod draws before it merges. A card that changes no file under `herdr/mods/` doesn't use it.
paths: "herdr/mods/**"
---

# Check a mod change

The running Herdr loads the live copy's mods, which `~/.config/herdr-app/mods` links to, not a task's worktree's. So nothing on screen shows what a card's change to a mod draws until it has merged. What `herdr-app check <mod> --print-spec` prints is the closest thing to it before then: the element tree the mod's view builds, each element with its styles, its id and its text, as in:

```
h_flex .size_full .px[Number(14.0)] .gap[Number(12.0)] .items_center .bg[Str("#101114")]
  div .text_size[Number(11.0)] .text_color[Str("#98999b")]
    text "CPU"
```

Diffing that tree for the worktree's copy against origin/main's copy shows what the change does to what the mod draws, before anything is pushed. check loads the mod in a hidden window of its own, and closes it, but it does no layout or paint. So for what the tree cannot show, such as whether text is cut off, the skill starts a second Herdr window on the worktree's mods, beside the human's own, and takes a picture of it. That window is the one app the build step and the review step may start, and only on a card that changes a mod, as the repo's `CLAUDE.md` says. This skill is for work on the ocnus repo alone, in a task's worktree of it.

## When to use it

- **The build step**, on a card that changes a file under `herdr/mods/`: once each change to a mod is made, and before the whole test suite runs, so that the hand-off can say what the diff shows.
- **The review step** of such a card: for each Done when item about what a mod shows, beside the Plan's tests for it.

A card that changes no file under `herdr/mods/` doesn't use it. `git diff --name-only origin/main...HEAD -- herdr/mods/` lists what the branch has committed there, and `git status --short herdr/mods/` what it has not.

## 1. Diff the specs

Run `git fetch origin` first, so that origin/main is as it is on GitHub. Then, from the worktree's root:

```sh
.claude/skills/mod-check/spec-diff.sh             # each mod the worktree changes, committed or not
.claude/skills/mod-check/spec-diff.sh test-runs   # only the mods named
```

With no mod named, it diffs each mod under `herdr/mods/` that the worktree changes against where its branch left origin/main: committed, changed but not committed, or new and not yet added. For each mod, it prints a line that starts `== herdr/mods/<mod>:`, then one of:

- `the spec changed`, then the `diff -u` of origin/main's spec, its lines marked `-`, against the worktree's, marked `+`.
- `the spec is the same`: the change does not change what the mod draws under check.
- `new: origin/main has no herdr/mods/<mod>`: a mod origin/main does not have yet is diffed against an empty spec, so its whole spec shows as added.
- `gone: the worktree has no herdr/mods/<mod>`: origin/main's whole spec, as removed.

Each copy's folder shows as `herdr/mods/<mod>` in its spec, so neither shows in the diff. When a check fails, on either copy, the script says so on stderr, naming the mod and the copy, with what check said, goes on with the other mods, and exits 1. A check that fails on the worktree's copy is the change's to fix before anything else. It exits 2, having checked nothing, when there is no origin/main or no `herdr-app` on `PATH`.

When origin/main has changed the mod since the task's branch was cut, which `git log --oneline HEAD..origin/main -- herdr/mods/<mod>` shows, the diff has those changes too, reversed: tell them apart from the card's own before you judge an item from it.

## 2. Judge each Done when item

Take each Done when item about what a mod shows: what it draws, says or colours, which faces it has, or which ids and tooltips they carry. For each mod the change touches, judge each such item from its diff as one of three:

- **Met**: the diff shows it true. Name the lines that do, such as `+ text "3 runs"` under `test-runs-count`.
- **Not met**: the diff shows it is not true, or what it names is not in the spec. Say what is missing or wrong.
- **The spec cannot show it**: it is about layout or paint, such as whether a row fits, overlaps or is cut off, or about a click, a hover, a timer, or what the mod shows once a command it runs answers, none of which check does (see the gotchas). Judge it from a picture of the mod, as section 3 says.

Where an item is about a face the spec does not have, draw that face under `checking()` first, as the first gotcha says, then diff again.

## 3. Shoot what the spec cannot show

For each item the spec cannot show, take a picture of the changed mod in a second Herdr window that `window.sh` starts on this worktree's mods, from the worktree's root:

```sh
.claude/skills/mod-check/window.sh start ~/.config/ocnus/spaces/ocnus   # the window, with a space open in that folder
.claude/skills/mod-check/window.sh shot "$(mktemp -d)/showcase.png"      # a picture of it, whose path it prints
.claude/skills/mod-check/window.sh stop                                  # end it
```

- **start** gives the window a home of its own, in `/tmp`: its `mods/` links each of the worktree's mods, so that a mod reloads as you change it, and its `layouts/` has a copy of each of the worktree's layouts, so a change to a layout needs a stop and a start. It runs a herdr-core of its own, so none of the human's spaces, tabs or terminals is in it, and the human's window, its home and the live copy's mods are left as they were. The worktree's `cli/` is first on its `PATH`, so its mods run the worktree's `ocnus`, which the guard lets run only the commands that read: a click on Start, or an answer, is refused. It shows `showcase`, which has a block for every mod, so the changed mod is in the picture. With a folder, it opens a space there: give an ocnus space's folder, as `ocnus space ls` names it, for a mod that shows the shown space's cards, steps or questions, since without one such a mod says the space is not an ocnus space. The window opens on the screen, beside the human's, until `stop`, and a worktree has one at a time.
- **shot** saves the window's frame as a PNG, even while it is covered, and prints its path. Look at the picture with the Read tool. A mod that reads ocnus or Linear says Loading or Reading at first, and reads only while the window is not fully covered: wait a little and shoot again, until it shows what it reads.
- **stop** ends the app and its core, and removes its home. Run it once you have the pictures, and before the step hands off, whatever the shots showed. It stops no core but the window's own, whose state is in its folder, and says so when the window's session reaches another.

Judge each such item from the picture: **Met** when it shows the item true, saying what in the picture does; **Not met** when it shows it is not, such as clipping that cuts text off, a text width that overruns its row, or a position out of place; or **For the human** when the picture cannot show it either, such as a click, a hover, a timer, or a face that needs data the window does not have, saying what to look at once it merges and what they should see.

When `start` fails, it says why, and leaves no app or core running. Say in `flags` what stopped it, and judge each item the spec cannot show as for the human: clipping, text width and position are then left to the human after the merge.

## 4. Write what you found

Write what sections 2 and 3 found where the step says:

- **In the build step's hand-off**: in its `summary`, a sentence for each mod and item, as `herdr/mods/test-runs, item 2: met, the diff adds the line for how many more runs there are.` or `herdr/mods/test-runs, item 3: met, the shot shows the count whole beside the queue.` An item not met is work for the build step, not something to hand off. An item neither the spec nor the shot can show goes in `flags`, with what the human should look at.
- **In the Review**: each item about what a mod shows is **Met.** or **Not met.** as its spec diff or its shot shows, with its tests, or **For the human.** when neither can show it, saying what to look at once it merges and what they should see.

## Gotchas

- **check draws only what the view draws under `checking()`.** It renders the view once, with `checking()` true, so a face the mod shows only with data, in an error, or after a click is not in the spec. When the change adds a face that the mod does not draw under `checking()`, draw it there, as `herdr/mods/test-runs/main.js` does: its `render()` returns `this.checked(t)` while checking, and `checked()` stacks each face of the section once, on sample data, so that each face is in the spec and a mistake in any of them fails the check. Add the new face there, from sample data in the mod, never from a command it runs.
- **`init()` runs for real under check.** A mod starts no timer, command or file write while `checking()` is true, with `if (checking()) return;`. `exec` still runs under check, and warns.
- **check does no layout or paint.** It builds the element description and makes its eager native elements in a hidden window, but it does not check layout, paint, deferred slots, nested view renders, or later interaction and asynchronous states (`herdr-app check --help`). So the spec shows a style as the number it was set to, such as `.w[Number(132.0)]`, not whether the element fits or how it looks: that part of an item is one the spec cannot show, for a shot to show.
- **check writes `jsconfig.json` and `.d.ts` files into each mod folder it checks.** They are git-ignored, by `herdr/.gitignore`, and the `justfile`'s `made-by-setup` names them, so that `ocnus task finish` removes them with the worktree. They are never work to commit, and `git status` does not show them. The script checks origin/main's copy in a `mktemp -d` folder that it removes, so it writes nothing else. The second window writes the same files into each mod it loads, through the links in its home, and nothing else in the worktree.
