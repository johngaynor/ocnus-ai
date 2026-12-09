# Reviewing a change to ocnus

This file tells the review step how much care a change to this repo calls for, and how to judge what its defect pass finds.
The review step reads it from `main`, never from the branch under review, so a change cannot lower its own tier, or loosen these rules, by changing it.
[Tasks: a repo's `REVIEW.md`](guide/tasks/review-md.md) says how the review step uses it.

## Sensitive paths

- `.github/`
- `cli/lib/channel.sh`
- `cli/lib/guard.sh`
- `cli/lib/linear-block.sh`
- `cli/lib/linear-comment.sh`
- `cli/lib/linear-edit.sh`
- `cli/lib/linear-move.sh`
- `cli/lib/linear-new.sh`
- `cli/lib/linear-place.sh`
- `cli/lib/linear-read.sh`
- `cli/lib/linear-waiting.sh`
- `cli/lib/linear-write.sh`
- `cli/lib/linear.sh`
- `cli/lib/moves.sh`
- `cli/lib/trust.sh`
- `package.json`

A change that touches one of these paths is high-tier: the review step gives it a second defect pass on these files alone, and its pull request asks you to read their diff in full.
Each item is one path from the repo's root, and matches as a prefix: a folder, ending in `/`, matches every file under it.
A bug in any of them reaches past this repo: it lets a worktree's copy change the machine, changes Claude Code's trust file, writes to Linear, or changes what is published and what every machine installs.
A new path goes at its sorted place in the list, one a line.

## Failures

- A script that needs more than bash 3.2, such as `declare -A`, `mapfile` or `${var,,}`, or that breaks under `set -euo pipefail`, such as by reading a variable that may be unset with no default.
- A new command that only reads, missing from the commands a worktree's copy may run, in `cli/lib/guard.sh` and in the docs that list them.
- A change to `"version"` in `package.json`, which only a release makes.
- A doc that `CLAUDE.md` says is written one sentence per line, with two sentences on one line or one sentence over two.
- A test that reaches the real Herdr or Linear, rather than the stand-ins each case has.
- A new test case that repeats another case, new or already there, either by taking the same path and differing only in an input, such as a step name, a command or a bad value, rather than being a row of one table-driven case, or because it checks only what another case already checks.

The defect pass grades a finding of one of these kinds at least Important, even where it harms nothing yet, since each breaks a rule of this repo's docs.

## Ignore

- `herdr/mods/ocnus-banner/banner-dark.gif`
- `herdr/mods/ocnus-banner/banner-light.gif`

The defect pass reports nothing in these paths, the banner's images.
Each item is one path from the repo's root, and matches as a prefix, as a sensitive path does.
A new path goes at its sorted place in the list, one a line.

## Don't nitpick

- Wording that follows `GLOSSARY.md`, even where another word would read better.
- How a comment is written, so long as what it says is true.

The defect pass leaves these out of its report.
