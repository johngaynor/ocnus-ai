# Tasks: a repo's `REVIEW.md`

A repo's `REVIEW.md`, at its root, tells the review step how much care a change to that repo calls for.
It lists the repo's sensitive paths, which set each change's risk tier.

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
