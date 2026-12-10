# Tests for what sdlc-review says: that it pushes nothing and changes no
# code, runs the suite unless a step saw it pass on the same tree, writes
# what it found on the card, and sends what is not met back to the build
# step, once, before it asks the human, or up to three times with the
# rebuild approval off.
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

# The review step runs the tests unless a step saw them pass on exactly what
# the worktree holds now: the build step's last run, of the areas or of the
# whole suite, or the pr step's after a merge or a rebase it sent here, in
# any session, but for a pr step's hand-off that says no tests ran. The
# hand-off names the tree the run passed on, and the review step compares it
# with the tree of HEAD, so a file changed after the run, by a fix or a
# commit hook, means it runs again.
# When it runs them itself, it finds the areas by the build step's section 3,
# and runs the whole suite only where that says to, or, where the repo's docs
# name a command that prints the areas, runs that command with the commit the
# task started from, and what it prints. A round after the pr
# step's merge is one more than the last, and its round line says why, with
# no round of its own for a whole run the pr step no longer makes. A later
# round keeps the items met by the tests in section 2, not by the whole suite.
case_review_runs_the_suite_unless_the_tree_passed() {
  local second want
  second=$(awk '/^## / { if (on) exit } /^## 2\. Run the tests/ { on = 1 } on' "$REPO/skills/sdlc-review/SKILL.md")
  [ -n "$second" ] || { fail "sdlc-review has no section 2 that runs the tests"; return; }
  for want in "Run the tests each worktree with commits needs, unless a step has already seen them pass on exactly what that worktree holds now: the test areas the build step's section 3 picks, or the repo's whole test suite where it says to." \
      '`The areas task-close and handoff passed on tree 4b825dc.`' \
      'When that hand-off names areas, its run was those areas, not the whole suite, and it counts in the same way' \
      'When you run the tests yourself, find what to run as the build step'"'"'s section 3 says' \
      'map each to its areas by the repo'"'"'s docs, and run their union in one command, or the whole suite only where that section says to' \
      'Where the repo'"'"'s docs name a command that prints the areas the changes since a commit need, as ocnus'"'"'s names `scripts/test-areas <commit>`, run it with the commit the task started from in place of listing and mapping the files' \
      'the whole suite where it prints `all`, and nothing where it prints nothing, which the round line says' \
      'take the last `done` hand-off from the build step, or from the pr step after a merge or a rebase it sent here.' \
      "A pr step's hand-off that says no tests ran, where the build step's rule picks the whole suite, names no run, so run them yourself." \
      "so that the whole run does not move here: the pull request's checks run the whole suite on the card's final work, not a step." \
      'git rev-parse --short HEAD^{tree}' 'whichever session ran the tests' \
      'by a fix or by a commit hook, gives another tree and means the run no longer counts' \
      '`git status` shows no changes.' \
      "Then don't run it again, and say so on the Review's round line" \
      "When no hand-off names a tree, when the trees differ, or when you can't tell, run it yourself: the review step is what shows it." \
      'every file the task'"'"'s commits change is documentation and the repo'"'"'s docs give no way to map files to areas' \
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
  case $(review_section 3) in
    *'keep the others as the last Review has them: the tests, in section 2, and the defect pass'*) ;;
    *) fail "sdlc-review's section 3 does not keep a later round's other items by the tests in section 2" ;;
  esac
  case $(awk '/^## / { if (on) exit } /^## 6\. / { on = 1 } on' "$REPO/skills/sdlc-review/SKILL.md") in
    *'after the default branch was merged in, with conflicts or with a fix its run of the areas needed, the round is one more than the last as well'*'`Round <n>, on <the commit each worktree was at>, after the default branch was merged in.`'*) ;;
    *) fail "sdlc-review's section 6 does not give a round after the pr step's merge its own round line" ;;
  esac
  ! grep -nF 'whole run' "$REPO/skills/sdlc-review/SKILL.md" | grep -F 'pr step' ||
    fail "sdlc-review still speaks of the pr step's whole run"
}

# A review that finds every Done when item met hands on to the pull request.
# One that finds an item not met, or the tests failing, sends the work back to
# build.
case_review_sends_what_is_not_met_back_to_build() {
  local skill=$REPO/skills/sdlc-review/SKILL.md next
  for next in pr build; do
    grep -qx "next: $next" <<<"$(grep -A3 -F "ocnus task handoff <space> <card ID> <<'EOF'" "$skill")" ||
      fail "sdlc-review does not show its done hand-off with next: $next"
  done
}

# Whether sdlc-review's section 7, Hand off, says each of its arguments.
hand_off_says() {
  local section want
  section=$(awk '/^## / { if (on) exit } /^## 7\. Hand off$/ { on = 1 } on' "$REPO/skills/sdlc-review/SKILL.md")
  [ -n "$section" ] || { fail "sdlc-review has no section 7 that hands off"; return; }
  for want in "$@"; do
    case $section in *"$want"*) ;; *) fail "sdlc-review's section 7 does not say: $want" ;; esac
  done
}

# The build step and the review step must not send the work back and forth
# with no one watching. The review step counts the send-backs in the card's
# log: the first goes without asking, and after one the review step asks the
# human, unless the rebuild approval is off.
case_review_asks_the_human_after_one_send_back() {
  local skill=$REPO/skills/sdlc-review/SKILL.md
  hand_off_says 'First run `ocnus task log <space> <card ID>`, and count the hand-offs it already shows from the review step with `next: build` for this card' \
    'whether the human or the setting approved it' \
    '- **None.** Send the work back, without asking, with the block below.'
  grep -qx 'status: needs-human' <<<"$(grep -A3 -F "ocnus task handoff <space> <card ID> <<'EOF'" "$skill")" ||
    fail "sdlc-review does not show the needs-human hand-off it makes after a send-back"
}

# The review step reads the rebuild approval with `ocnus approval --json`
# when it gets to the ask, after one or two send-backs. With it on, which is
# what nothing set gives, it asks the human "Build again, or stop here?" as
# it always has.
case_review_asks_while_the_rebuild_approval_is_on() {
  hand_off_says '- **One or two.** Read the rebuild approval, as **The rebuild approval** below says.' \
    '**The rebuild approval.** After one or two send-backs, read the rebuild approval, with `ocnus approval --json`.' \
    'Read it when you get here, not before' 'the setting as it is now is the one that counts' \
    '`{"file":"…/settings.json","approval":{"breakdown":true,"rebuild":true}}`' \
    '- **`"rebuild": true`**: ask the human, as below.' \
    'With nothing set, no setting in the file or no file, it is `true`.' \
    'When the work has been sent back to the build step before, and the setting does not send it back, ask the human whether it should go round again' \
    'question: <the items and findings still open, in a few words>. Build again, or stop here?' \
    'options: build again | stop here'
}

# With the rebuild approval off, the setting sends the work back the second
# and the third time without asking: the summary says so and which time it
# is, and the block ends with `approved: setting`, which task handoff
# refuses where the setting may not send it back. After three send-backs the
# review step asks the human whatever the setting says.
case_review_sends_back_by_the_setting_when_it_is_off() {
  local block
  hand_off_says "- **\`\"rebuild\": false\`**: don't ask. The setting sends the work back to the build step, as the human's \`build again\` would." \
    'Start the summary with `Sent back by the setting, with the rebuild approval off, the second time of 3.` after one send-back, or `the third time of 3.` after two' \
    'end the block with the line `approved: setting`, so that `ocnus task log` shows that the setting sent the work back, not the human' \
    'When it refuses the line, saying the human is asked then, ask the human, as below, with the line out.' \
    '- **Three or more.** Ask the human, as below, whatever the rebuild approval says.' \
    'The setting sends the work back only the second and the third time'
  block=$(awk '/^  summary: Sent back by the setting, with the rebuild approval off/ { on = 1 } on && /^  EOF$/ { exit } on' "$REPO/skills/sdlc-review/SKILL.md")
  [ -n "$block" ] || { fail "sdlc-review does not show the setting's send-back block"; return; }
  [ "$(printf '%s\n' "$block" | tail -n 1)" = '  approved: setting' ] ||
    fail "the setting's send-back block does not end with approved: setting: $block"
  grep -qx '  risk: <high, normal or low: the tier section 4 set>' <<<"$block" ||
    fail "the setting's send-back block has no risk line: $block"
}

# When the rebuild approval cannot be read, the review step asks the human as
# it always has, and says why in the summary.
case_review_asks_when_it_cannot_read_the_rebuild_approval() {
  hand_off_says '- **The command fails, or prints anything else**, such as when the settings file is not valid settings: ask the human, as below, and say in the summary that the rebuild approval could not be read, and why.'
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
    grep -qF 'defect pass' <<<"$(profile_field "$REPO/skills/sdlc-review/SKILL.md" description)" ||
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

# On a round after a send-back, the build step ran only the areas its round's
# changes map to, on top of the tests at the commit the last Review checked.
# The review step counts that run together with the one it builds on, and runs
# no tests itself, only when that commit is the last Review's, the tests
# passed there but for those it found failing, and the build step's rule finds
# no area the run left out, which, where the repo's docs name a command that
# prints the areas, is that command run with that commit. Otherwise it runs what it would on a first round,
# so the whole run does not move to it.
case_review_counts_a_later_rounds_narrower_run() {
  local second part='' want
  second=$(review_section 2)
  part=$(awk '/^\*\*A round after a send-back\.\*\*/ { on = 1 } on && /^If a test fails/ { exit } on' <<<"$second")
  [ -n "$part" ] || { fail "sdlc-review's section 2 has no paragraph for a round after a send-back"; return; }
  for want in '`Round 2: the areas handoff and task-close passed on tree 4b825dc, on top of the tests at a1b2c3d.`' \
      'it counts together with the run it builds on only when all of these hold too' \
      '- The commit it names is the one the last Review'"'"'s round line names for this worktree.' \
      '- The last Review'"'"'s round line says the tests passed on that commit, but for the tests it found failing' \
      'applied to `git diff --name-only <that commit> HEAD` with the areas of each test the last Review found failing, gives no area the run left out' \
      'and no file that needs the whole suite or maps to no area that can be told, in a repo whose docs map a changed file to its areas and that can run less than the whole suite' \
      'Where the repo'"'"'s docs name a command that prints the areas, that rule is the command run with that commit, as `scripts/test-areas <that commit>` in ocnus'"'"'s repo: it prints no area the run left out, and not `all`.' \
      '`The tests pass, in the build step'"'"'s run of the areas handoff and task-close on tree 4b825dc, on top of round 1'"'"'s at a1b2c3d.`' \
      'When any of them does not hold, run the tests yourself as on a first round' \
      'so that the whole run does not move here'; do
    case $part in *"$want"*) ;; *) fail "sdlc-review's paragraph for a round after a send-back does not say: $want" ;; esac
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

# Section 4 sets the change's risk tier first, every round, from the files
# the whole change touches, never from the card: high on a path the default
# branch's REVIEW.md lists as sensitive, read from there so that a change
# cannot lower its own tier, low on docs alone, by the build step's rule, and
# normal otherwise, with the highest of its repos for a card with several.
# The Review names the tier and the paths that set it, and each done
# hand-off records the tier on its risk: line.
case_review_sets_the_risk_tier_from_the_diff() {
  local fourth sixth seventh want
  fourth=$(review_section 4)
  for want in '**First, set the risk tier.**' 'never from the card' \
      'from the whole change, not from this round' '`git diff --name-only <start>...HEAD`' \
      '`## Sensitive paths`' '`git show origin/<branch>:REVIEW.md`' 'cannot lower its own tier' \
      'matches as a prefix' '- **High**' '- **Low**' '- **Normal**' "as the build step's section 3 says" \
      'no file is sensitive' 'A card with several repos takes the highest tier of its repos.'; do
    case $fourth in *"$want"*) ;; *) fail "sdlc-review's section 4 does not say: $want" ;; esac
  done
  case $fourth in
    *'**First, set the risk tier.**'*'Every round runs a defect pass'*) ;;
    *) fail "sdlc-review's section 4 does not set the tier before the defect pass" ;;
  esac
  sixth=$(review_section 6)
  for want in '**Risk:** <high, normal or low>, from <the paths that set it>' \
      'each file that matches a sensitive path' 'has no `REVIEW.md`'; do
    case $sixth in *"$want"*) ;; *) fail "sdlc-review's section 6 does not say: $want" ;; esac
  done
  seventh=$(review_section 7)
  [ "$(printf '%s\n' "$seventh" | grep -cxF 'risk: <high, normal or low: the tier section 4 set>')" = 2 ] ||
    fail "sdlc-review's two done blocks do not each give the tier on a risk: line"
  case $seventh in *'Every `done` hand-off of this step gives the tier'*) ;;
    *) fail "sdlc-review's section 7 does not say every done hand-off gives the tier" ;; esac
}

# A high-tier change gets a second defect pass, on its sensitive files alone,
# whose findings the Review lists apart from the first pass's. A normal or
# low one gets the usual pass alone, which every round runs.
case_review_gives_a_high_tier_change_a_second_pass() {
  local fourth sixth want
  fourth=$(review_section 4)
  for want in '**A second pass on a high-tier change.**' 'start `ocnus-defects` a second time' \
      'on the sensitive files alone' '`git diff <range> -- <the sensitive files>`' \
      '**Findings on sensitive files:**' 'when it touches none' \
      'A normal or low tier gets no second pass' 'A low-tier change still gets the usual defect pass'; do
    case $fourth in *"$want"*) ;; *) fail "sdlc-review's section 4 does not say: $want" ;; esac
  done
  sixth=$(review_section 6)
  for want in '**Findings on sensitive files:**' '**Findings on sensitive files:** none.'; do
    case $sixth in *"$want"*) ;; *) fail "sdlc-review's Review form does not have: $want" ;; esac
  done
  case $sixth in
    *'**Findings:**'*'**Findings on sensitive files:**'*'**Commits:**'*) ;;
    *) fail "sdlc-review's Review form does not list the second pass's findings after the first's" ;;
  esac
}

# ocnus's own REVIEW.md lists as sensitive the guard, the trust file's code,
# the release code and the code that writes to Linear, and the CI workflow
# files: one path a line, each a code span, sorted, and each a path the repo
# has, so that none matches nothing.
case_review_md_lists_ocnus_sensitive_paths() {
  local f=$ROOT/REVIEW.md list want path
  [ -f "$f" ] || { fail "there is no REVIEW.md"; return; }
  list=$(awk '/^## / { on = ($0 == "## Sensitive paths"); next } on && /^- `/' "$f")
  [ -n "$list" ] || { fail "REVIEW.md has no list under ## Sensitive paths"; return; }
  for want in .github/ cli/lib/channel.sh cli/lib/guard.sh cli/lib/linear.sh cli/lib/trust.sh; do
    grep -qxF -- "- \`$want\`" <<<"$list" || fail "REVIEW.md's sensitive paths do not list $want"
  done
  while IFS= read -r path; do
    path=${path#'- `'} path=${path%%'`'*}
    case $path in
      */) [ -d "$ROOT/$path" ] || fail "REVIEW.md lists the folder $path, which the repo does not have" ;;
      *) [ -f "$ROOT/$path" ] || fail "REVIEW.md lists $path, which the repo does not have" ;;
    esac
  done <<< "$list"
}

# Section 4 gives the defect pass the repo's own rules from its REVIEW.md,
# read from the default branch as the tier's list is, so that a change
# cannot loosen them: what counts as a failure there, the paths to report
# nothing in and what not to nitpick. The second pass on a high-tier change
# gets them too.
case_review_passes_the_repos_rules_to_the_defect_pass() {
  local fourth item want
  fourth=$(review_section 4)
  item=$(printf '%s\n' "$fourth" | grep -F -- "- **The repo's rules.**")
  [ -n "$item" ] || { fail "sdlc-review's section 4 gives the defect pass no item for the repo's rules"; return; }
  for want in '`git show origin/<branch>:REVIEW.md`' 'never from the worktree' '`## Failures`' '`## Ignore`' \
      "\`## Don't nitpick\`" 'as it is written there' "say when a repo has none"; do
    case $item in *"$want"*) ;; *) fail "sdlc-review's item for the repo's rules does not say: $want" ;; esac
  done
  case $fourth in *"Give it the same worktrees, range and repo's rules as the first pass"*) ;;
    *) fail "sdlc-review's second pass is not given the repo's rules" ;; esac
}

# Once the passes have reported, section 4 looks up the findings of earlier
# cards in each repo with `task findings`, and a finding of the same kind as
# one of them gets a Seen before line in the Review and in the done
# hand-off's flags, naming the earlier card and the REVIEW.md line, lint
# rule or test that would catch it, which the review step adds none of.
# Each done hand-off records the round's findings on its findings: line.
case_review_flags_findings_seen_before() {
  local fourth sixth seventh want
  fourth=$(review_section 4)
  for want in '**Findings seen before.**' '`ocnus task findings <space> <repo>`' "Leave out this card's own lines" \
      'from either pass' 'the same kind of mistake' "a line for the repo's \`REVIEW.md\` under \`## Failures\`" \
      'a lint rule' 'adds none of them itself'; do
    case $fourth in *"$want"*) ;; *) fail "sdlc-review's section 4 does not say: $want" ;; esac
  done
  sixth=$(review_section 6)
  for want in '**Seen before:**' \
      '- <the finding, in a few words>, as on <the earlier card>: <the `REVIEW.md` line, lint rule or test that would catch it>'; do
    case $sixth in *"$want"*) ;; *) fail "sdlc-review's Review form does not have: $want" ;; esac
  done
  case $sixth in
    *'**Findings on sensitive files:**'*'**Seen before:**'*'**Commits:**'*) ;;
    *) fail "sdlc-review's Review form does not put Seen before after the findings and before the commits" ;;
  esac
  seventh=$(review_section 7)
  [ "$(printf '%s\n' "$seventh" | grep -cxF 'findings: <Grade> <repo>: <class of bug> | <Grade> <repo>: <class of bug>')" = 2 ] ||
    fail "sdlc-review's two done blocks do not each give the findings on a findings: line"
  [ "$(printf '%s\n' "$seventh" | grep -c '^flags: <.*each finding seen before')" = 2 ] ||
    fail "sdlc-review's two done blocks do not each flag a finding seen before"
  for want in 'on its `findings:` line' 'Critical, Important or Minor' 'Leave the line out'; do
    case $seventh in *"$want"*) ;; *) fail "sdlc-review's section 7 does not say: $want" ;; esac
  done
  grep -qF 'REVIEW.md rules' <<<"$(profile_field "$REPO/skills/sdlc-review/SKILL.md" description)" ||
    fail "sdlc-review's description does not mention the repo's REVIEW.md rules"
  grep -qF 'recurs' <<<"$(profile_field "$REPO/skills/sdlc-review/SKILL.md" description)" ||
    fail "sdlc-review's description does not mention a finding that recurs"
}

# ocnus's own REVIEW.md says what counts as a failure in ocnus, from its
# CLAUDE.md, which paths to report nothing in, each a path the repo has,
# and what not to nitpick, each under its heading. A new test case that
# repeats another is a failure there, so the defect pass grades it at least
# Important and the review step sends it back (LAB-544).
case_review_md_has_ocnus_review_rules() {
  local f=$ROOT/REVIEW.md part want path
  [ -f "$f" ] || { fail "there is no REVIEW.md"; return; }
  for part in '## Failures' '## Ignore' "## Don't nitpick"; do
    [ -n "$(awk -v h="$part" '/^## / { on = ($0 == h); next } on && /^- /' "$f")" ] ||
      fail "REVIEW.md has no list under $part"
  done
  part=$(awk '/^## / { on = ($0 == "## Failures"); next } on && /^- /' "$f")
  for want in 'bash 3.2' 'set -euo pipefail' '`cli/lib/guard.sh`' '`"version"`' 'one sentence per line' 'Herdr' 'Linear' \
      'A new test case that repeats another case, new or already there' 'a row of one table-driven case' \
      'checks only what another case already checks'; do
    case $part in *"$want"*) ;; *) fail "REVIEW.md's failures do not say: $want" ;; esac
  done
  part=$(awk '/^## / { on = ($0 == "## Ignore"); next } on && /^- `/' "$f")
  for want in herdr/mods/ocnus-banner/banner-dark.gif herdr/mods/ocnus-banner/banner-light.gif; do
    grep -qxF -- "- \`$want\`" <<<"$part" || fail "REVIEW.md does not ignore $want"
  done
  while IFS= read -r path; do
    path=${path#'- `'} path=${path%%'`'*}
    case $path in
      */) [ -d "$ROOT/$path" ] || fail "REVIEW.md ignores the folder $path, which the repo does not have" ;;
      *) [ -f "$ROOT/$path" ] || fail "REVIEW.md ignores $path, which the repo does not have" ;;
    esac
  done <<< "$part"
  part=$(awk '/^## / { on = ($0 == "## Don'"'"'t nitpick"); next } on && /^- /' "$f")
  for want in '`GLOSSARY.md`' 'comment'; do
    case $part in *"$want"*) ;; *) fail "REVIEW.md's don't-nitpick list does not say: $want" ;; esac
  done
}

# A card's new test cases do not repeat each other (LAB-544). Cases that take
# the same path and differ only in an input are one table-driven case: the
# plan and quick steps name one in the Plan, each new case with what it checks
# that no case in the repo does, the build step adds a row to a case already
# there, or no case at all, rather than a case of its own, and in any repo the
# review step's defect pass reports a case that repeats another, naming it.
# Each row is a file and what it says. The file's lines are joined, since the
# profile wraps its lines and a sentence may span two of them.
case_each_step_keeps_a_cards_new_cases_from_repeating() {
  local file want text
  while IFS='|' read -r file want; do
    [ -f "$REPO/$file" ] || { fail "there is no $file"; continue; }
    text=$(tr -s '\n ' '  ' < "$REPO/$file")
    case $text in *"$want"*) ;; *) fail "$file does not say: $want" ;; esac
  done <<'EOF'
skills/sdlc-plan/SKILL.md|Read the cases in the file a new case would go in
skills/sdlc-plan/SKILL.md|differ only in an input, such as a step name, a command or a bad value, are one table-driven case with a row for each input
skills/sdlc-plan/SKILL.md|Where a case already takes that path, they are new rows of that case.
skills/sdlc-plan/SKILL.md|Each new case says, after its file, what it checks that no case already in the repo checks.
skills/sdlc-plan/SKILL.md|one table-driven API case in `test_orders_export.py` with a row for each role that is not manager
skills/sdlc-quick/SKILL.md|A new case says what it checks that no case already in the repo checks.
skills/sdlc-quick/SKILL.md|the Tests line names a row of that case, not a case of its own
skills/sdlc-quick/SKILL.md|the first case there that renders the page with no orders
skills/sdlc-build/SKILL.md|**Before you add a test case, read the cases in its file.**
skills/sdlc-build/SKILL.md|add the new input as a row of that case, making the case table-driven if it is not yet
skills/sdlc-build/SKILL.md|When one already checks all that the new case would, add no case.
skills/sdlc-build/SKILL.md|or to add a row for a new input to a case, as section 2 says
skills/sdlc-review/SKILL.md|a new test case that repeats another case, new or already there
skills/sdlc-review/SKILL.md|as a finding that names the case it repeats
skills/sdlc-review/SKILL.md|Minor, or at least Important where the repo's `REVIEW.md` lists it under `## Failures`
agents/ocnus-defects.md|## A test case that repeats another
agents/ocnus-defects.md|against the cases already in its file and the range's other new cases
agents/ocnus-defects.md|differs only in an input
agents/ocnus-defects.md|checks only what another case already checks
agents/ocnus-defects.md|its class of bug is `repeated test case`
agents/ocnus-defects.md|its scenario names the case it repeats
agents/ocnus-defects.md|Grade it **Minor**, or at least **Important** where the repo's `## Failures` lists it.
agents/ocnus-defects.md|Report it though it fails nothing
EOF
  grep -qF 'test case that repeats another' <<<"$(profile_field "$REPO/agents/ocnus-defects.md" description)" ||
    fail "ocnus-defects.md's description does not say it reports a test case that repeats another"
}

# The part of sdlc-review's Before you check anything that comes before its
# first numbered item: the check that the session can start ocnus-defects.
review_session_check() {
  awk '/^## / { if (on) exit } /^## Before you check anything$/ { on = 1; next } on && /^1\. / { exit } on' \
    "$REPO/skills/sdlc-review/SKILL.md"
}

# The hand-off block in the text $1 whose reason: line holds $2, from its
# command line to its EOF, or nothing when no block's reason holds it.
review_block_with_reason() {
  awk -v want="$2" '
    /^ocnus task handoff / { on = 1; hit = 0; block = "" }
    on && /^reason: / && index($0, want) { hit = 1 }
    on { block = block $0 "\n" }
    on && /^EOF$/ { on = 0; if (hit) printf "%s", block }
  ' <<< "$1"
}

# A review round first checks that its session can start ocnus-defects, in
# Before you check anything, ahead of its first numbered item and so ahead of
# the tests and the Done when list. A session whose tools give it the
# subagent goes on as it does today. One whose tools do not changes nothing
# and hands off failed, as LAB-336 and LAB-343 needed it to before they ran
# their tests.
case_review_checks_its_session_can_start_ocnus_defects_first() {
  local skill=$REPO/skills/sdlc-review/SKILL.md check want lead item1 tests done_when
  check=$(review_session_check)
  case $check in
    *'**First, check that this session can start `ocnus-defects`.**'*) ;;
    *) fail "sdlc-review does not check that its session can start ocnus-defects before its first numbered item"; return ;;
  esac
  lead=$(grep -nF '**First, check that this session can start `ocnus-defects`.**' "$skill" | head -n 1)
  item1=$(grep -n '^1\. Get the card' "$skill" | head -n 1)
  tests=$(grep -n '^## 2\. Run the tests' "$skill" | head -n 1)
  done_when=$(grep -n '^## 3\. ' "$skill" | head -n 1)
  [ "${lead%%:*}" -lt "${item1%%:*}" ] && [ "${item1%%:*}" -lt "${tests%%:*}" ] &&
    [ "${tests%%:*}" -lt "${done_when%%:*}" ] ||
    fail "sdlc-review's check does not come before item 1, the tests and the Done when list"
  for want in 'before anything else in the round' 'before item 1 reads the card' \
      'When you have the Agent tool and it lists `ocnus-defects` among the agent types it can start, go on to item 1.' \
      'change nothing on the card' 'run neither the tests nor the Done when list' 'hand off as `failed`'; do
    case $check in *"$want"*) ;; *) fail "sdlc-review's check does not say: $want" ;; esac
  done
  [ "$(grep -cx 'status: failed' <<< "$check")" = 2 ] ||
    fail "sdlc-review's check does not give two failed hand-off blocks"
}

# An out-of-date session's stop says so, and names the one thing that helps:
# task restart, with the card's own space and ID, which starts a fresh
# session on the profile as it is now. It names neither ocnus status nor
# ocnus update, which cannot help a session whose subagent is linked. It
# stays failed, so that the restarted session runs the round from its start.
case_an_out_of_date_session_names_task_restart() {
  local check block reason want
  check=$(review_session_check)
  block=$(review_block_with_reason "$check" 'ocnus task restart <space> <card ID>')
  [ -n "$block" ] || { fail "sdlc-review's check has no failed block whose reason names ocnus task restart <space> <card ID>"; return; }
  for want in 'step: review' 'status: failed'; do
    grep -qxF "$want" <<< "$block" || fail "sdlc-review's out-of-date block does not have: $want"
  done
  reason=$(grep '^reason: ' <<< "$block")
  for want in 'This session is out of date' 'Agent(ocnus-defects)' 'from another terminal' 'from its start'; do
    case $reason in *"$want"*) ;; *) fail "sdlc-review's out-of-date reason does not say: $want" ;; esac
  done
  for want in 'ocnus status' 'ocnus update'; do
    case $reason in *"$want"*) fail "sdlc-review's out-of-date reason names $want" ;; esac
  done
  case $check in *"with the card's own space and ID"*) ;;
    *) fail "sdlc-review's check does not say to name the card's own space and ID" ;; esac
}

# When the Agent tool fails to start ocnus-defects later in a round, the row
# in If something goes wrong checks why the same way, and an out-of-date
# session hands off the check's reason word for word. A subagent that started
# but ended without a report keeps its own row, which names no restart.
case_a_later_failed_start_gives_the_same_words() {
  local skill=$REPO/skills/sdlc-review/SKILL.md check reason row
  check=$(review_session_check)
  reason=$(review_block_with_reason "$check" 'ocnus task restart <space> <card ID>' | grep '^reason: ')
  reason=${reason#reason: }
  [ -n "$reason" ] || { fail "sdlc-review's check has no out-of-date reason"; return; }
  row=$(grep -F '| The Agent tool cannot start `ocnus-defects` |' "$skill")
  [ -n "$row" ] || { fail "sdlc-review has no row for the Agent tool failing to start ocnus-defects"; return; }
  case $row in *"$reason"*) ;; *) fail "sdlc-review's row for a failed start does not give the out-of-date reason word for word" ;; esac
  row=$(grep -F '| `ocnus-defects` ends without a report |' "$skill")
  [ -n "$row" ] || { fail "sdlc-review has no row of its own for ocnus-defects ending without a report"; return; }
  case $row in *'with what the Agent tool said in `reason`'*) ;;
    *) fail "sdlc-review's row for a missing report does not hand off what the Agent tool said" ;; esac
  case $row in *'ocnus task restart'*) fail "sdlc-review's row for a missing report names ocnus task restart" ;; esac
}

# On a machine that has not linked ocnus-defects, or whose ocnus-build
# profile does not give it, a fresh session could not start it either, so the
# review step points at ocnus status and ocnus update, as it did before, and
# not at task restart. The two files in the agents folder tell the cases
# apart, in the check and in the row for a failed start.
case_an_unlinked_ocnus_defects_still_points_at_ocnus_update() {
  local skill=$REPO/skills/sdlc-review/SKILL.md check block want row
  check=$(review_session_check)
  for want in '${CLAUDE_CONFIG_DIR:-$HOME/.claude}/agents' 'ocnus-defects.md' 'ocnus-build.md' \
      'the `tools:` line of `ocnus-build.md` names `Agent(ocnus-defects)`' 'When either file is missing'; do
    case $check in *"$want"*) ;; *) fail "sdlc-review's check does not say: $want" ;; esac
  done
  block=$(review_block_with_reason "$check" '`ocnus update`')
  [ -n "$block" ] || { fail "sdlc-review's check has no failed block whose reason names ocnus update"; return; }
  grep -qxF 'status: failed' <<< "$block" || fail "sdlc-review's unlinked block is not failed"
  case $block in *'`ocnus status`'*) ;; *) fail "sdlc-review's unlinked block does not name ocnus status" ;; esac
  case $block in *'ocnus task restart'*) fail "sdlc-review's unlinked block names ocnus task restart" ;; esac
  row=$(grep -F '| The Agent tool cannot start `ocnus-defects` |' "$skill")
  for want in '`ocnus status`' '`ocnus update`' 'ocnus-defects.md' 'ocnus-build.md'; do
    case $row in *"$want"*) ;; *) fail "sdlc-review's row for a failed start does not say: $want" ;; esac
  done
}
