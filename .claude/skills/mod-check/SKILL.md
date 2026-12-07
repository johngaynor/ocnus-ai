---
name: mod-check
description: Check a change to a Herdr mod in the ocnus repo before it merges, by diffing the element tree that `herdr-app check <mod> --print-spec` builds for the worktree's copy of each changed mod against origin/main's copy, and judging from that diff each Done when item about what a mod shows. Use this in the build step and the review step of an ocnus card that changes a file under `herdr/mods/`, and whenever asked to check what a changed mod draws before it merges. A card that changes no file under `herdr/mods/` doesn't use it.
paths: "herdr/mods/**"
---

# Check a mod change

The running Herdr loads the live copy's mods, which `~/.config/herdr-app/mods` links to, not a task's worktree's. So nothing on screen shows what a card's change to a mod draws until it has merged. What `herdr-app check <mod> --print-spec` prints is the closest thing to it before then: the element tree the mod's view builds, each element with its styles, its id and its text, as in:

```
h_flex .size_full .px[Number(14.0)] .gap[Number(12.0)] .items_center .bg[Str("#101114")]
  div .text_size[Number(11.0)] .text_color[Str("#98999b")]
    text "CPU"
```

Diffing that tree for the worktree's copy against origin/main's copy shows what the change does to what the mod draws, before anything is pushed. This skill is for work on the ocnus repo alone, in a task's worktree of it. It starts no app: check loads the mod in a hidden window of its own, and closes it.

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
- **The spec cannot show it**: it is about layout or paint, such as whether a row fits, overlaps or is cut off, or about a click, a hover, a timer, or what the mod shows once a command it runs answers, none of which check does (see the gotchas). Say what the human should look at once it merges, and what they should see.

Where an item is about a face the spec does not have, draw that face under `checking()` first, as the first gotcha says, then diff again.

Then write what you found where the step says:

- **In the build step's hand-off**: in its `summary`, a sentence for each mod and item, as `herdr/mods/test-runs, item 2: met, the diff adds the line for how many more runs there are.` An item not met is work for the build step, not something to hand off. An item the spec cannot show goes in `flags`, with what the human should look at.
- **In the Review**: each item about what a mod shows is **Met.** or **Not met.** as its spec diff shows, with its tests, or **For the human.** when the spec cannot show it, saying what to look at once it merges and what they should see.

## Gotchas

- **check draws only what the view draws under `checking()`.** It renders the view once, with `checking()` true, so a face the mod shows only with data, in an error, or after a click is not in the spec. When the change adds a face that the mod does not draw under `checking()`, draw it there, as `herdr/mods/test-runs/main.js` does: its `render()` returns `this.checked(t)` while checking, and `checked()` stacks each face of the section once, on sample data, so that each face is in the spec and a mistake in any of them fails the check. Add the new face there, from sample data in the mod, never from a command it runs.
- **`init()` runs for real under check.** A mod starts no timer, command or file write while `checking()` is true, with `if (checking()) return;`. `exec` still runs under check, and warns.
- **check does no layout or paint.** It builds the element description and makes its eager native elements in a hidden window, but it does not check layout, paint, deferred slots, nested view renders, or later interaction and asynchronous states (`herdr-app check --help`). So the spec shows a style as the number it was set to, such as `.w[Number(132.0)]`, not whether the element fits or how it looks: that part of an item is one the spec cannot show.
- **check writes `jsconfig.json` and `.d.ts` files into each mod folder it checks.** They are git-ignored, by `herdr/.gitignore`, and the `justfile`'s `made-by-setup` names them, so that `ocnus task finish` removes them with the worktree. They are never work to commit, and `git status` does not show them. The script checks origin/main's copy in a `mktemp -d` folder that it removes, so it writes nothing else.
