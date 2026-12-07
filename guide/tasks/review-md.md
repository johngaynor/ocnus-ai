# Tasks: a repo's `REVIEW.md`

A repo's `REVIEW.md`, at its root, tells the review step how much care a change to that repo calls for, and how its defect pass judges what it finds there.
It lists the repo's sensitive paths, which set each change's risk tier, what counts as a failure in the repo, which paths to ignore and what not to nitpick.

## The risk tier

Each round, the review step sets the change's risk tier from the files its whole diff touches, never from the card or from what the build step says of it:

- **High** when a file matches a path the repo's `REVIEW.md` lists under `## Sensitive paths`.
- **Low** when every file is documentation, a file nothing runs or loads, such as a README, a `docs/` page or a changelog, and not a skill, a prompt or a template.
- **Normal** otherwise.

A card with pull requests in several repos takes the highest tier of its repos.
The review step reads `REVIEW.md` from the repo's default branch, never from the branch under review, so a change cannot lower its own tier by changing the list, and a change to the list counts only once it has merged.
A repo with no `REVIEW.md` on its default branch has no sensitive path, so none of its changes is high.

## What the tier changes

- **The Review.**
  Its **Risk:** line names the tier and the paths that set it.
- **A second defect pass.**
  A high-tier change gets a second defect pass on its sensitive files alone, whose findings the Review lists under **Findings on sensitive files:**, graded and sent back as the first pass's are.
  A normal or a low one gets the usual defect pass alone, which every round runs.
- **The pull request.**
  Its description has a **Risk:** line, which on a high-tier change names the sensitive files and asks you to read their diff in full, and a **How to revert:** line, which says what a revert of its merge does not undo, such as a release published.
- **The hand-off and the report.**
  The review step's `done` hand-off records the tier on a `risk:` line, and `ocnus task report` gives each merged card's tier (see [Tasks: `task report`](task-report.md)).

## Writing the list

The list goes under a `## Sensitive paths` heading, one path a line, each in a code span, from the repo's root:

```markdown
## Sensitive paths

- `.github/`
- `cli/lib/guard.sh`
```

Each path matches as a prefix: a folder, ending in `/`, matches every file under it.
List the code where a bug reaches past the repo, such as what decides what is published, what writes to another service, or what guards a machine.
ocnus's own is [`REVIEW.md`](../../REVIEW.md), which lists the guard, the trust file's code, the release code, the code that writes to Linear and the CI workflows.

## How the defect pass judges a finding

Three more parts of `REVIEW.md` tell the defect pass how to judge what it finds in the repo, each a list under its heading:

- **`## Failures`**, what counts as a failure in the repo, such as a rule of its docs that is easy to break.
  A finding of a kind listed there is graded at least Important, as a broken rule, so it goes back to the build step even where it harms nothing yet.
- **`## Ignore`**, the paths the defect pass reports nothing in, such as generated files or images.
  Each is one path a line, in a code span, from the repo's root, and matches as a prefix, as a sensitive path does.
- **`## Don't nitpick`**, what the defect pass leaves out of its report, whatever grade it would have.

The review step gives the defect pass each of these parts the default branch's `REVIEW.md` has, as it is written there, on both passes of a high-tier change.
So a change cannot loosen the rules it is judged by, and a change to them counts only once it has merged.
A repo with none of them has its findings judged by the grades alone.

```markdown
## Failures

- A script that needs more than bash 3.2.

## Ignore

- `assets/`

## Don't nitpick

- How a comment is written, so long as what it says is true.
```

ocnus's own lists as failures the rules of its `CLAUDE.md` a change most easily breaks, such as a script that needs more than bash 3.2 or a doc not written one sentence per line, ignores its banner's images and leaves out wording that follows its glossary.

## When a finding comes back

A finding may be of a kind an earlier card in the repo had too.
The review step looks the earlier cards' findings up with [`task findings`](task-findings.md), and gives such a finding a line under **Seen before:**, in the Review and in its hand-off's flags.
The line names the earlier card and suggests what would catch the finding's kind from now on: a line for `## Failures`, a lint rule or a test.
The review step adds none of them itself, since it changes no code: you add the one you want, and a line you add to `## Failures` counts once it has merged.
