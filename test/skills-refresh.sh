# Tests for what sdlc-refresh says, which checks a card's Plan against what
# has merged since it was written, and for what each pull request says when
# it rewrote the Plan.
# No agent runs here: these only read the text. Sourced by test/run.sh.

# What the skills areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/skills.sh"

# --- the refresh step -------------------------------------------------------

# Each hand-off sdlc-refresh shows for its own step, one to a line: the lines
# of the block after the command, each followed by "|".
refresh_blocks() {
  awk '/^ocnus task handoff <space> <card ID> <<.EOF.$/ { on = 1; b = ""; next }
    on && /^EOF$/ { if (b ~ /^step: refresh\|/) print b; on = 0; next }
    on { b = b $0 "|" }' "$REPO/skills/sdlc-refresh/SKILL.md"
}

# A card's Plan is written long before the card starts, so the refresh step
# checks it against what has merged since, looking hardest at the cards that
# blocked it: their merged pull requests, which the merge row in each one's
# log names, or else the merges on the default branch that name it. The Plan
# was written at the card's plan hand-off, its parent's for a slice, a quick
# card's first quick hand-off, the question its quick step asked once it had
# written the Plan, or else at the card's approval. Everything else merged
# into each default branch since then is read too, not the blockers' pull
# requests alone, since cards built side by side merge there as well.
case_refresh_reads_what_merged_since_the_plan() {
  local skill=$REPO/skills/sdlc-refresh/SKILL.md want
  [ -f "$skill" ] || { fail "there is no skills/sdlc-refresh/SKILL.md"; return; }
  for want in '`Blocked by:`' 'ocnus task log <space> <blocker ID>' '`Merged on GitHub: <each pull request>.`' \
      "git log --first-parent -i -E --grep='<blocker ID>([^0-9]|\$)'" 'gh pr diff <pull request>' \
      'last `plan` hand-off that is `done`' 'ocnus task log <space> <parent ID>' \
      'the `breakdown` hand-off that is `done` with `next: start`' \
      'A quick card, approved in the quick step, has no `plan` hand-off: take its first `quick` hand-off' \
      '**Everything else merged since.**' "git log --first-parent --since=<the Plan's time>"; do
    grep -qF -- "$want" "$skill" || fail "sdlc-refresh does not say: $want"
  done
}

# When nothing that has merged touches the Plan, the refresh step hands off
# done with build next, as it does straight away when nothing has merged at
# all. When only the Plan is touched, it rewrites the Plan on the card with
# --replace first, and its done hand-off says so in flags, for sdlc-pr.
# Either way the build step goes on, and the task-build prompt starts with
# the refresh step.
case_refresh_goes_on_or_rewrites_the_plan() {
  local skill=$REPO/skills/sdlc-refresh/SKILL.md prompt=$REPO/prompts/task-build.md done
  [ -f "$skill" ] || { fail "there is no skills/sdlc-refresh/SKILL.md"; return; }
  done=$(refresh_blocks | grep -E '^step: refresh\|status: done\|') || true
  printf '%s\n' "$done" | grep -vF 'Rewrote the Plan:' | grep -qF '|next: build|' ||
    fail "sdlc-refresh shows no done hand-off with next: build for when nothing touches the Plan: $done"
  printf '%s\n' "$done" | grep -F '|next: build|' | grep -qF '|flags: Rewrote the Plan: ' ||
    fail "sdlc-refresh shows no done hand-off with next: build that says it rewrote the Plan: $done"
  ! printf '%s\n' "$done" | grep -qvF '|next: build|' ||
    fail "a done hand-off of sdlc-refresh hands on to another step than build: $done"
  grep -qF "ocnus linear section <card ID> Plan --replace <<'EOF'" "$skill" ||
    fail "sdlc-refresh does not show the command that rewrites the Plan"
  grep -qF 'hand off as `done` straight away' "$skill" ||
    fail "sdlc-refresh does not go on straight away when nothing has merged since the Plan was written"
  grep -qF 'Start with the sdlc-refresh skill' "$prompt" || fail "the task-build prompt does not start with sdlc-refresh"
  ! grep -qF 'Start with the sdlc-build skill' "$prompt" || fail "the task-build prompt still starts with sdlc-build"
  grep -qF '`build` is the sdlc-build skill, which comes after the sdlc-refresh skill' "$prompt" ||
    fail "the task-build prompt does not say that the build step comes after the refresh step"
}

# When what has merged means a Done when item would have to change, the
# refresh step asks the human, and changes nothing on the card until they
# answer: the Specification is theirs.
case_refresh_asks_when_a_done_when_item_would_change() {
  local skill=$REPO/skills/sdlc-refresh/SKILL.md asks want
  [ -f "$skill" ] || { fail "there is no skills/sdlc-refresh/SKILL.md"; return; }
  asks=$(refresh_blocks | grep -E '^step: refresh\|status: needs-human\|') || true
  case $asks in
    *'|question: '*'would have to change'*'|options: '*) ;;
    *) fail "sdlc-refresh shows no needs-human hand-off that asks about a Done when item that would have to change: $asks" ;;
  esac
  for want in 'a Done when item would have to change' 'change nothing on the card until they answer' \
      'The Specification is the human'"'"'s'; do
    grep -qF -- "$want" "$skill" || fail "sdlc-refresh does not say: $want"
  done
}

# When the refresh step rewrote the Plan, each pull request says so, and what
# changed in it, from the flags of the refresh step's done hand-off, so that
# the human does not review the code against a Plan they never saw.
case_pr_says_when_the_plan_was_refreshed() {
  local section want
  section=$(awk '/^## / { if (on) exit } /^## [0-9]+\. Push the branch/ { on = 1 } on' "$REPO/skills/sdlc-pr/SKILL.md")
  [ -n "$section" ] || { fail "sdlc-pr has no section that pushes the branch and opens the pull request"; return; }
  for want in 'ocnus task log <space> <card ID>' '`refresh` hand-off' '`Rewrote the Plan:`' \
      '**Plan refreshed:**' 'a Plan they never saw'; do
    case $section in *"$want"*) ;; *) fail "sdlc-pr's description of the pull request does not say: $want" ;; esac
  done
}
