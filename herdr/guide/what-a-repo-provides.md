# What a repo provides

ocnus knows nothing about how a repo is built or run.
A repo says so itself, in a [justfile](https://just.systems) at its root, with recipes that have the same names in every repo.
ocnus only knows the names.

| Recipe | What it must do | Used by |
|---|---|---|
| `setup` | Make a fresh checkout ready to work in: install dependencies and anything else a new worktree lacks. | `ocnus task start`, when `OCNUS_SETUP=1` |
| `made-by-setup` | Print what `setup` makes again, as patterns like `.gitignore`'s, one per line, such as `node_modules/`. | `ocnus task finish`, which removes the git-ignored files these match with the worktree, and stops for any other ignored file |

- `setup`: Safe to run twice.
  Called with group names (`just setup athlete coach`), make ready only what those groups need, and fail with a clear message for a group the repo does not have.
- `made-by-setup`: Print nothing else, and change nothing.

```just
setup:
    npm install

# What setup makes again, so a task can throw it away.
made-by-setup:
    @echo node_modules/
    @echo dist/
```

- **`made-by-setup` says which ignored files are not work.**
  A task's worktree is checked out from the branch, so the recipe is the branch's own.
  It runs in the worktree, and its `@` keeps `just` from printing each line before it runs.
  A pattern that matches a folder matches everything in it; a folder it matches only part of is checked file by file.
  A repo without the recipe can still finish a task with no ignored files in it.

- **Only a justfile at the repo's own root counts**: `justfile`, `Justfile` or `.justfile`.
  One in a folder above is never used.
- **A repo with several codebases names its own groups**, such as `athlete` for a web app with the API and database it needs.
  A target like `app:athlete` reaches the recipe as `just setup athlete`.
  A repo with one codebase needs none: its `setup` takes no arguments.
- **`ocnus status` notes** each repo with no justfile or no `setup` recipe.
  A note is not a problem: tasks in that space still start, without setup.
- **`just` has to be installed** on the machine.
  Without it, tasks start without setup and `ocnus status` says so.
- **Say in the repo's docs how a fresh checkout is made ready.**
  While setup is off, the `sdlc-build` skill reads the repo's `CLAUDE.md`, `AGENTS.md` or `README` to learn what to install before it runs the tests, and installs that into the task's worktree.
  It installs only: it starts no app, server or database, and asks you when the tests need one running or a tool installed on the machine.
