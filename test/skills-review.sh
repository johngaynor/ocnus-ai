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

# One of sdlc-review's numbered sections, such as "## 4.", from its heading
# to the next second-level heading.
review_section() {
  awk -v want="## $1. " '/^## / { if (on) exit } index($0, want) == 1 { on = 1 } on' \
    "$REPO/skills/sdlc-review/SKILL.md"
}

# Each round runs a defect pass: the ocnus-defects subagent, started with
# the Agent tool, reads the round's range fresh, with none of the build
# session's context, and the Review lists what it found, each finding with
# its grade, file and line, class of bug and a concrete scenario.
case_review_runs_a_defect_pass_each_round() {
  local fourth sixth want
  fourth=$(review_section 4)
  case $fourth in
    '## 4. Look for defects'*) ;;
    *) fail "sdlc-review's section 4 is not 'Look for defects'"; return ;;
  esac
  for want in 'Every round runs a defect pass' 'with the Agent tool' '`subagent_type` `ocnus-defects`' \
      'none of the build session' 'in any space' '`origin/<branch>..HEAD`' \
      'for a stacked slice' 'Critical' 'Important' 'Minor' \
      '- **<Grade>** `<path>:<line>` <class of bug>: <scenario>'; do
    case $fourth in *"$want"*) ;; *) fail "sdlc-review's section 4 does not say: $want" ;; esac
  done
  sixth=$(review_section 6)
  case $sixth in
    '## 6. Write the Review on the card'*) ;;
    *) fail "sdlc-review's section 6 is not 'Write the Review on the card'"; return ;;
  esac
  for want in '**Findings:**' '- **<Grade>** `<path>:<line>` <class of bug>: <scenario>' \
      'Confirmed by <a run, or reading>.' '**Findings:** none.'; do
    case $sixth in *"$want"*) ;; *) fail "sdlc-review's Review form does not have: $want" ;; esac
  done
  grep -qF 'defect pass' "$REPO/skills/sdlc-review/SKILL.md" &&
    profile_field "$REPO/skills/sdlc-review/SKILL.md" description | grep -qF 'defect pass' ||
    fail "sdlc-review's description does not mention the defect pass"
}

# A Critical or Important finding sends the work back to the build step, as
# a Done when item not met does, and the hand-off names it. A Minor one is
# listed in the Review and sends nothing back.
case_review_sends_back_a_critical_or_important_finding() {
  local seventh want
  seventh=$(review_section 7)
  case $seventh in
    '## 7. Hand off'*) ;;
    *) fail "sdlc-review's section 7 is not 'Hand off'"; return ;;
  esac
  for want in 'and no finding sent back is still not fixed' \
      'When a Done when item is not met, the tests fail, a finding of this round is Critical or Important, or one an earlier round sent back is not fixed, the work goes back to the build step.' \
      'A Minor finding is listed in the Review and sends nothing back.' \
      '<each Done when item that is not met and why, each test that fails, and each finding sent back, with its grade, file and line, and class of bug>'; do
    case $seventh in *"$want"*) ;; *) fail "sdlc-review's section 7 does not say: $want" ;; esac
  done
}

# A round after the first reads only what changed since the last one: the
# defect pass gets the range from the last round's commit, which the Review's
# round line names, and the earlier findings, to say whether each one sent
# back is fixed and to report none of them again. The Review carries the
# earlier findings over, marked with their round. Only the items the last
# round found not met are checked again, but after a merge of the default
# branch or a rebase, when each is, and a rebase, which leaves the last
# round's commit off the branch, gives the first round's range.
case_a_later_round_checks_only_what_changed() {
  local third fourth sixth want
  third=$(review_section 3)
  for want in 'On a round after the work was sent back to the build step, check only the items the last Review found not met' \
      'On a round after the default branch was merged in, or the branch was rebased onto its base, check each item again'; do
    case $third in *"$want"*) ;; *) fail "sdlc-review's section 3 does not say: $want" ;; esac
  done
  fourth=$(review_section 4)
  for want in "\`<last round's commit>..HEAD\`" "from the last Review's round line" \
      'whether it is now fixed' 'and to report none of them again as a new finding' 'git merge-base --is-ancestor' 'git show --remerge-diff'; do
    case $fourth in *"$want"*) ;; *) fail "sdlc-review's section 4 does not say: $want" ;; esac
  done
  sixth=$(review_section 6)
  for want in 'Carry the findings of earlier rounds over as they were' \
      'Round <n>, sent back, fixed in round <n>.' 'never as a new finding'; do
    case $sixth in *"$want"*) ;; *) fail "sdlc-review's section 6 does not say: $want" ;; esac
  done
}

# Each finding names its class of bug, in the line it opens with, in the
# subagent's report and in the Review, so that the build step it is sent back
# to can fix every instance of it, not only the line named.
case_each_finding_names_its_class_of_bug() {
  local want='- **<Grade>** `<path>:<line>` <class of bug>: <scenario>' f
  for f in "$REPO/skills/sdlc-review/SKILL.md" "$REPO/agents/ocnus-defects.md"; do
    grep -qF -- "$want" "$f" || fail "${f#"$REPO"/} does not give a finding's line with its class of bug"
  done
  grep -qF 'every place its class of bug occurs' "$REPO/skills/sdlc-review/SKILL.md" ||
    fail "sdlc-review does not say a finding sent back is fixed wherever its class occurs"
}
