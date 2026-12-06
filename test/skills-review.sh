# Tests for what sdlc-review says: that it pushes nothing and changes no
# code, runs the suite unless a step saw it pass on the same tree, writes
# what it found on the card, and sends what is not met back to the build
# step, once, before it asks the human.
# No agent runs here: these only read the text. Sourced by test/run.sh.

# What the skills areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/skills.sh"

# The review checks the build before anything is pushed. It changes no code:
# what falls short goes back to build, and pushing and the pull request come
# after it.
case_review_pushes_nothing() {
  local skill=$REPO/skills/sdlc-review/SKILL.md
  grep -qF 'Push nothing and open no pull request' "$skill" ||
    fail "sdlc-review does not say to push nothing and open no pull request"
  grep -qF 'changes no code' "$skill" || fail "sdlc-review does not say it changes no code"
}

# The review step runs the whole suite unless a step saw it pass on exactly
# what the worktree holds now: the build step's last run, or the pr step's
# after a conflict merge, in any session. The hand-off names the tree the run
# passed on, and the review step compares it with the tree of HEAD, so a file
# changed after the run, by a fix or a commit hook, means it runs again.
case_review_runs_the_suite_unless_the_tree_passed() {
  local second want
  second=$(awk '/^## / { if (on) exit } /^## 2\. Run the tests/ { on = 1 } on' "$REPO/skills/sdlc-review/SKILL.md")
  [ -n "$second" ] || { fail "sdlc-review has no section 2 that runs the tests"; return; }
  for want in "Run the repo's whole test suite in each worktree with commits, unless a step has already seen it pass on exactly what that worktree holds now." \
      'take the last `done` hand-off from the build step, or from the pr step after a conflict merge' \
      'git rev-parse --short HEAD^{tree}' 'whichever session ran the tests' \
      'by a fix or by a commit hook, gives another tree and means the run no longer counts' \
      '`git status` shows no changes.' \
      "Then don't run it again, and say so on the Review's round line" \
      "When no hand-off names a tree, when the trees differ, or when you can't tell, run it yourself: the review step is what shows it." \
      'every file the task'"'"'s commits change is documentation' \
      'When you run it, run it once, and keep what it prints'; do
    case $second in
      *"$want"*) ;;
      *) fail "sdlc-review's section 2 does not say: $want" ;;
    esac
  done
  case $second in
    *'though the build step said it passed'*) fail "sdlc-review's section 2 still runs the suite whatever its session saw" ;;
    *'This session ran the build step'*) fail "sdlc-review's section 2 still trusts only its own session's run" ;;
  esac
}

# A review that finds every Done when item met hands on to the pull request.
# One that finds an item not met, or the tests failing, sends the work back to
# build.
case_review_sends_what_is_not_met_back_to_build() {
  local skill=$REPO/skills/sdlc-review/SKILL.md next
  for next in pr build; do
    grep -A3 -F "ocnus task handoff <space> <card ID> <<'EOF'" "$skill" | grep -qx "next: $next" ||
      fail "sdlc-review does not show its done hand-off with next: $next"
  done
}

# The build step and the review step must not send the work back and forth
# with no one watching. After one send-back, the review step asks the human
# instead.
case_review_asks_the_human_after_one_send_back() {
  local skill=$REPO/skills/sdlc-review/SKILL.md
  grep -qF 'already shows a hand-off from the review step with `next: build`' "$skill" ||
    fail "sdlc-review does not look in the log for a hand-off from the review step that sent the work back"
  grep -qF 'ocnus task log <space> <card ID>' "$skill" ||
    fail "sdlc-review does not say how to read the card's log"
  grep -A3 -F "ocnus task handoff <space> <card ID> <<'EOF'" "$skill" | grep -qx 'status: needs-human' ||
    fail "sdlc-review does not show the needs-human hand-off it makes after a send-back"
}

# What the review found goes on the card, so the build it sends back to, and
# the pull request after it, can read it from a fresh session.
case_review_writes_what_it_found_on_the_card() {
  local skill=$REPO/skills/sdlc-review/SKILL.md
  grep -qF "ocnus linear section <card ID> Review <<'EOF'" "$skill" ||
    fail "sdlc-review does not show the command that writes its Review"
  grep -qF "ocnus linear section <card ID> Review --replace <<'EOF'" "$skill" ||
    fail "sdlc-review does not revise its Review with --replace on a later round"
  grep -qF 'after the Breakdown' "$skill" || fail "sdlc-review does not say where the Review goes"
  grep -qF 'revise it in place' "$skill" || fail "sdlc-review does not revise its Review on a later round"
}
