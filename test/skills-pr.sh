# Tests for what sdlc-pr says: what it checks before it pushes, the pull
# requests it opens and the card it moves, its wait for the merge, which
# ocnus's watch records, a change asked for in the tab, and bringing a
# branch up to date, before its first push and once it is in conflict. No
# agent merges a pull request, nor runs a failed check again.
# No agent runs here: these only read the text. Sourced by test/run.sh.

# What the skills areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/skills.sh"

# The pull request goes up only for work the review passed, from the Review
# the review wrote on the card. The skill says so in its first section,
# before any step that pushes.
case_pr_opens_nothing_unless_the_review_met_every_item() {
  local first
  first=$(awk '/^## / { if (on) exit; on = 1 } on' "$REPO/skills/sdlc-pr/SKILL.md")
  case $first in
    '## Before you push anything'*) ;;
    *) fail "sdlc-pr's first section is not 'Before you push anything'" ;;
  esac
  case $first in
    *'Open nothing unless the Review'*) ;;
    *) fail "sdlc-pr's first section does not say to open nothing unless the Review passed the work" ;;
  esac
  case $first in
    *'**Not met.**'*'`failed`'*) ;;
    *) fail "sdlc-pr's first section does not hand a Review with an item not met off as failed" ;;
  esac
}

# Only the repos the work changed get a pull request: the worktrees whose
# branch has commits the default branch does not.
case_pr_pushes_only_the_worktrees_with_commits() {
  local skill=$REPO/skills/sdlc-pr/SKILL.md
  grep -qF 'commits ahead of the default branch' "$skill" ||
    fail "sdlc-pr does not find the worktrees with commits ahead of the default branch"
  grep -qF 'and no other' "$skill" || fail "sdlc-pr does not say to push those worktrees and no other"
  grep -qF 'git log --oneline origin/' "$skill" || fail "sdlc-pr does not say how to find the commits"
}

# A pull request follows the repo's own rules, and says, for each Done when
# item, how the review step showed it.
case_pr_follows_the_repos_rules_for_pull_requests() {
  local skill=$REPO/skills/sdlc-pr/SKILL.md want
  for want in 'CLAUDE.md' 'CONTRIBUTING' '.github/pull_request_template.md' \
      'links the card' 'each Done when item' 'how the review step showed it' 'left to the human'; do
    grep -qF -- "$want" "$skill" || fail "sdlc-pr does not mention $want"
  done
  # A description written on the command line would have its backticks run
  # by the shell, so it goes in a file.
  grep -qF -- '--body-file' "$skill" || fail "sdlc-pr does not give the description as a file"
}

# Every description has a Risk line, with the tier and the paths that set
# it from the Review, which on a high-tier change names the sensitive files
# and asks the human to read their diff in full, and a How to revert line,
# with the revert and what a revert alone does not undo, such as a release
# published. The example's description has both.
case_pr_gives_the_risk_and_how_to_revert() {
  local item want example
  item=$(pr_section 4 | grep -E '^3\. Write the description')
  [ -n "$item" ] || { fail "sdlc-pr's section 4 has no item 3 that writes the description"; return; }
  for want in 'Every description has two lines more' \
      "**Risk:** gives the tier and the paths that set it, from the Review's **Risk:** line" \
      'On a high-tier change, it names each sensitive file and asks the human to read their diff in full' \
      "**How to revert:** gives the revert, reverting the pull request's merge" \
      'anything a revert alone does not undo, worked out from the diff' 'such as a release published' \
      'or that the revert undoes it all'; do
    case $item in *"$want"*) ;; *) fail "sdlc-pr's section 4, item 3, does not say: $want" ;; esac
  done
  example=$(awk '/^\*\*The description of the pull request in api\*\*$/ { on = 1 } on && /^\*\*The hand-offs\*\*$/ { exit } on' \
    "$REPO/skills/sdlc-pr/SKILL.md")
  case $example in *'**Risk:** normal, from '*'**How to revert:** '*) ;;
    *) fail "sdlc-pr's example description has no Risk and How to revert lines" ;; esac
}

# Every description opens with a Try it walkthrough of the whole card,
# straight after the card link and above the Done when items, the same in
# every repo's pull request: a start state, then numbered steps, each with
# the exact command or click, what the human should see, and whether the
# agent ran it or wrote it from the code. A change with nothing to see says
# so in one line. Section 3 finds how a person gets a merged change, for the
# start state. The example's description has the section, and each summary
# the merge is asked for with carries its short form. Before this change
# the description opened with the Done when items.
case_pr_opens_each_description_with_try_it() {
  local skill=$REPO/skills/sdlc-pr/SKILL.md item want example asks
  item=$(pr_section 4 | grep -E '^3\. Write the description')
  [ -n "$item" ] || { fail "sdlc-pr's section 4 has no item 3 that writes the description"; return; }
  for want in 'Straight after the card link, and above the Done when items, it has a **Try it:** section' \
      'the whole card, end to end in one pass' 'Write it from the diff and the Review' \
      "every repo's pull request the same whole walkthrough" 'It opens with a start state' \
      'after the merge' "on the task's branch before it" 'anything to set up first' \
      'Then come numbered steps, each with the exact command or click and what the human should see after it' \
      'Each step starts with its mark: **Ran.**' 'ran that exact command or click on the card'"'"'s work and saw that result' \
      '**From the code.** otherwise' 'A test that covers the step never makes it **Ran.**' \
      'runs nothing new for the walkthrough' 'A change with nothing to see, such as a refactor or a chore' \
      '`**Try it:** nothing to see; <what should behave the same as before>.`' 'no invented steps' \
      "inside the template's description"; do
    case $item in *"$want"*) ;; *) fail "sdlc-pr's section 4, item 3, does not say: $want" ;; esac
  done
  case $item in *'It links the card'*'**Try it:**'*'It lists each Done when item'*) ;;
    *) fail "sdlc-pr's section 4, item 3, does not put Try it between the card link and the Done when items" ;; esac
  # Back from the review step, a merge, a fix or a rebase that alters a step
  # of Try it rewrites it in every open pull request of the card, whether or
  # not a branch moved, as after a rebase `task restack` pushed already.
  # Section 9's rebase that conflicts points there.
  case $(pr_section 4) in
    *"**Back from the review step.**"*"**Try it, back from the review step.**"*"whether or not any branch moved now"*"rewrite that step in the Try it of every open pull request of the card"*) ;;
    *) fail "sdlc-pr's Back from the review step leaves Try it as it was after a change that alters a step" ;;
  esac
  # One write for each pull request: a description this step writes anyway,
  # as for a branch that moved, takes the rewritten step in that same body,
  # so that a body read before the rewrite never writes it back as it was.
  case $(pr_section 4) in
    *"**Try it, back from the review step.**"*"Make it one write for each pull request"*"put the rewritten step into that same body"*) ;;
    *) fail "sdlc-pr's Back from the review step may write a description twice, the second from a body read before the Try it rewrite" ;;
  esac
  case $(pr_section 9) in
    *'**A rebase that conflicts.**'*'its Try it is rewritten in every open pull request of the card, as **Try it, back from the review step** in section 4 says'*) ;;
    *) fail "sdlc-pr's section 9 leaves Try it as it was after a rebase that conflicts" ;;
  esac
  case $(pr_section 3) in *'**How a person gets a merged change and runs it.**'*'start state'*) ;;
    *) fail "sdlc-pr's section 3 does not look for how a person gets a merged change, for Try it's start state" ;; esac
  case $(sed -n '2,/^---$/p' "$skill") in *'opens with a Try it walkthrough'*) ;;
    *) fail "sdlc-pr's description does not say each pull request opens with a Try it walkthrough" ;; esac
  example=$(awk '/^\*\*The description of the pull request in api\*\*$/ { on = 1 } on && /^\*\*The hand-offs\*\*$/ { exit } on' "$skill")
  case $example in *'Builds [ABC-122]'*'**Try it:**'*'**Done when:**'*) ;;
    *) fail "sdlc-pr's example description has no Try it between the card link and the Done when items" ;; esac
  for want in 'Start:' '1. **' '2. **' '**Ran.**' '**From the code.**'; do
    case $example in *"$want"*) ;; *) fail "sdlc-pr's example Try it has no $want" ;; esac
  done
  # In the example, each checking summary, and each summary the merge is
  # asked for with, ends with Try it in short form.
  asks=$(awk '/^## Example$/ { on = 1 } on' "$skill" | awk '
    /^status: / { st = $2 }
    /^summary: / { s = $0; if (st == "checking" && s !~ /Try it: /) print "checking: " s }
    /^question: Merge / && s !~ /Try it: / { print "merge: " s }')
  [ -z "$asks" ] || fail "sdlc-pr's example has summaries without Try it: $asks"
  [ "$(awk '/^## Example$/ { on = 1 } on' "$skill" | grep -c '^summary: .*Try it: ')" -ge 3 ] ||
    fail "sdlc-pr's example has fewer than 3 summaries with Try it"
}

# While the pull requests wait, the agent runs no watch of its own:
# ocnus's watch on the merges is the only one. The wait hands off
# needs-human with the links, saying that ocnus's watch records the
# merge, and runs nothing in the background. Told "merged", the agent records
# the answer, hands off needs-human again, saying ocnus's watch records
# the merge within a minute, and does nothing more: it checks nothing on
# GitHub, records no merge and runs no `task finish`. Nothing in the skill
# names `task watch`, which is gone.
case_pr_waits_without_a_watch_of_its_own() {
  local skill=$REPO/skills/sdlc-pr/SKILL.md wait merged
  wait=$(pr_wait_section)
  [ -n "$wait" ] || { fail "sdlc-pr has no section that waits for the merge"; return; }
  [ "$(grep -A2 -F "ocnus task handoff <space> <card ID> <<'EOF'" <<<"$wait" | sed -n 3p)" = 'status: checking' ] ||
    fail "sdlc-pr's wait does not start with its hand-off that waits for the checks"
  grep -qx 'status: needs-human' <<<"$(grep -A3 -F "ocnus task handoff <space> <card ID> <<'EOF'" <<<"$wait")" ||
    fail "sdlc-pr does not show its needs-human hand-off with the links"
  grep -qF "ocnus's watch" <<<"$(grep -E '^question: Merge ' <<<"$wait")" ||
    fail "sdlc-pr's question does not say that ocnus's watch records the merge"
  grep -qx 'options: merged | a change you want made | stop here' <<<"$wait" ||
    fail "sdlc-pr's wait does not take merged, a change or stop"
  case $wait in *'`ocnus task merges`'*) ;; *) fail "sdlc-pr's wait does not name ocnus's watch, ocnus task merges" ;; esac
  case $wait in *'run nothing in the background'*) ;; *) fail "sdlc-pr's wait does not say to run nothing in the background" ;; esac
  ! grep -qF 'task watch' "$skill" || fail "sdlc-pr still names task watch: $(grep -nF 'task watch' "$skill")"
  ! grep -qF 'run_in_background' "$skill" || fail "sdlc-pr still runs something in the background"
  merged=$(printf '%s\n' "$wait" | awk '/^- \*\*They say it has merged/ { on = 1; print; next } on && /^- \*\*/ { exit } on')
  [ -n "$merged" ] || { fail "sdlc-pr does not say what to do when the human says it has merged"; return; }
  case $wait in
    *'When the human answers in the tab, record the answer first'*'They say it has merged'*) ;;
    *) fail "sdlc-pr does not record the human's answer before it hands off again" ;;
  esac
  case $merged in *'`needs-human` again'*) ;; *) fail "sdlc-pr does not hand off needs-human again when told it has merged" ;; esac
  case $merged in
    *"ocnus's watch records the merge within a minute"*) ;;
    *) fail "sdlc-pr does not say that ocnus's watch records the merge within a minute" ;;
  esac
  case $merged in
    *'record no merge and run no `task finish`'*) ;;
    *) fail "sdlc-pr does not say to record no merge and run no task finish when told it has merged" ;;
  esac
  case $merged in *'--once'* | *'ocnus pr view'*) fail "sdlc-pr still checks GitHub when told it has merged: $merged" ;; esac
  grep -qF '`needs-human` again' <<<"$(grep -E '^\| The human says it has merged' "$skill")" ||
    fail "sdlc-pr's 'If something goes wrong' has no row that hands off needs-human again when told it has merged"
}

# When ocnus's watch wakes the agent for a pull request closed without
# merging, the agent records that, then asks the human whether to stop. Such
# a card never reaches section 7, so the task stays: it runs no `task finish`.
case_pr_asks_when_a_pull_request_is_closed() {
  local wait closed
  wait=$(pr_wait_section)
  case $wait in
    *'status: answered'*"\`closed on <forge>, seen by ocnus's watch, <its link>\`"*) ;;
    *) fail "sdlc-pr does not record answered, closed on the forge, when ocnus's watch wakes it for a closed one" ;;
  esac
  # What to do for it, from its bullet to the next one or the paragraph after.
  closed=$(printf '%s\n' "$wait" | awk '/^- \*\*A pull request closed without merging/ { on = 1; print; next }
    on && (/^- \*\*/ || /^$/) { exit } on')
  [ -n "$closed" ] || { fail "sdlc-pr does not say what to do for a pull request closed without merging"; return; }
  case $closed in
    *'whether to stop'*'`needs-human`'* | *'`needs-human`'*'whether to stop'*) ;;
    *) fail "sdlc-pr does not ask the human whether to stop when a pull request was closed" ;;
  esac
  case $closed in
    *'no `task finish`'*) ;;
    *) fail "sdlc-pr does not say it runs no task finish for a pull request closed without merging" ;;
  esac
  grep -qF 'no `task finish`' <<<"$(grep -E '^\| A pull request was closed without merging' "$REPO/skills/sdlc-pr/SKILL.md")" ||
    fail "sdlc-pr's 'If something goes wrong' row for a closed pull request does not say it runs no task finish"
}

# ocnus's watch records the merge, and once it has, `task handoff`
# refuses the agent's blocks. The agent knows that refusal: the merge is
# recorded, so it records nothing more and runs no `task finish`, both in
# section 7 and in its table of what goes wrong.
case_pr_knows_a_merge_ocnus_recorded() {
  local section row
  case $(pr_wait_section) in
    *'`ocnus task merges`'*) ;;
    *) fail "sdlc-pr's wait does not say that ocnus's watch records the merge" ;;
  esac
  section=$(pr_section 7)
  case $section in
    *'`ocnus task handoff` refuses a block, saying that the card'\''s merge is recorded already'*'ecord nothing more for the card, and run no `task finish`'*) ;;
    *) fail "sdlc-pr's section 7 does not say what to do when task handoff says the merge is recorded already" ;;
  esac
  row=$(grep -E '^\| `ocnus task handoff` refuses a block, saying that the card'\''s merge is recorded already' "$REPO/skills/sdlc-pr/SKILL.md")
  [ -n "$row" ] || { fail "sdlc-pr's 'If something goes wrong' has no row for a merge recorded already"; return; }
  case $row in
    *'Record nothing more for the card, and run no `task finish`'*) ;;
    *) fail "sdlc-pr's row for a merge recorded already does not say to record nothing more and run no task finish: $row" ;;
  esac
  # What the skill says the refusal reads like is what `task handoff` says.
  grep -qF "merge is recorded already, so this hand-off was not recorded" "$REPO/cli/lib/handoff.sh" ||
    fail "task handoff does not say that the merge is recorded already, as sdlc-pr expects"
}

# ocnus's watch wakes the agent when a pull request comes into conflict
# or is closed without merging: a message in the tab that starts with
# ocnus-merges:, or for a session that had exited, `task build
# --continue` with it, or for a parked one, `task resume` with it, in its
# tab, opened again when it was closed. The agent records the answer, seen
# by ocnus's watch, then takes it up, starting no watch: it brings one in
# conflict up to date as section 8 says, or asks the human whether to stop
# for a closed one.
# So say its wait and its table of what goes wrong, and the message is the
# one ocnus's watch sends, which starts no watch either.
case_pr_takes_a_wake_from_ocnus_watch() {
  local skill=$REPO/skills/sdlc-pr/SKILL.md wait wake want row
  wait=$(pr_wait_section)
  for want in '`ocnus-merges:`' 'ocnus task build <space> <card ID> --continue' \
    'When this session was parked' 'ocnus task resume <space> <card ID> --in-tab' \
    'not the human'\''s answer' 'status: answered' \
    "answer: in conflict on <forge>, seen by ocnus's watch, <its link>" \
    "\`closed on <forge>, seen by ocnus's watch, <its link>\`" \
    'Then take it up, starting no watch' \
    '- **A pull request in conflict.** Bring it up to date as section 8' \
    '- **A pull request closed without merging.** Ask the human whether to stop'; do
    case $wait in *"$want"*) ;; *) fail "sdlc-pr's wait does not say: $want" ;; esac
  done
  # From where the wake is told of to the end of the wait: no watch, and
  # nothing in the background.
  wake=$(printf '%s\n' "$wait" | awk '/ocnus'\''s watch wakes you/ { on = 1 } on')
  [ -n "$wake" ] || fail "sdlc-pr's wait does not say that ocnus's watch wakes it"
  case $wake in *'background'* | *'watch again'*) fail "sdlc-pr still starts a watch when woken: $wake" ;; esac
  row=$(grep -E '^\| A message from `ocnus-merges` in the tab' "$skill")
  [ -n "$row" ] || { fail "sdlc-pr's 'If something goes wrong' has no row for a message from ocnus-merges"; return; }
  for want in "\`in conflict on <forge>, seen by ocnus's watch, <its link>\`" \
    "\`closed on <forge>, seen by ocnus's watch, <its link>\`" \
    'section 8' 'ask the human whether to stop' 'Start no watch'; do
    case $row in *"$want"*) ;; *) fail "sdlc-pr's row for a message from ocnus-merges does not say: $want" ;; esac
  done
  case $row in *'Start the watch again'* | *'background'*) fail "sdlc-pr's row for a message from ocnus-merges still starts a watch: $row" ;; esac
  # The message the skill names is the one ocnus's watch sends, and the
  # answers it records are the ones that keep the watch from waking it again.
  grep -qF 'msg="ocnus-merges: $target ' "$REPO/cli/lib/merges.sh" ||
    fail "ocnus's watch does not send a message that starts with ocnus-merges:, as sdlc-pr expects"
  ! grep -qF 'watch' <<<"$(grep -F 'msg="ocnus-merges: ' "$REPO/cli/lib/merges.sh")" ||
    fail "ocnus's watch sends a message that names a watch: $(grep -F 'msg="ocnus-merges: ' "$REPO/cli/lib/merges.sh")"
  # Each names the forge, as the skill's <forge> does: the name forge.sh
  # gives it, which `ocnus pr check` prints on its forge line.
  grep -qF 'said="in conflict on $FORGE_NAME"' "$REPO/cli/lib/merges.sh" &&
    grep -qF 'said="closed on $FORGE_NAME"' "$REPO/cli/lib/merges.sh" ||
    fail "ocnus's watch does not know the answers sdlc-pr records for what it was woken for"
  grep -qF 'printf '"'"'%-10s %s\n'"'"' forge "$FORGE_NAME, $FORGE_CLI is signed in"' "$REPO/cli/lib/pr.sh" ||
    fail "ocnus pr check does not name the forge on its first line, as sdlc-pr reads <forge> from it"
}

# The human merges. No agent does, by any command or by auto-merge, and
# there is no `ocnus pr merge` for one to run.
case_no_agent_merges_a_pull_request() {
  local skill=$REPO/skills/sdlc-pr/SKILL.md line
  grep -qF 'Never merge a pull request yourself, by any command, and never turn on auto-merge' "$skill" ||
    fail "sdlc-pr does not say never to merge a pull request by any command, nor to turn on auto-merge"
  grep -qF 'Never merge a pull request yourself, by any command, never turn on auto-merge' "$skill" ||
    fail "sdlc-pr's wait for the merge does not say never to merge a pull request by any command"
  # Any line that names a merge command says never to run it.
  while IFS= read -r line; do
    case $line in *[Nn]ever*) ;; *) fail "sdlc-pr names a merge command without saying never: $line" ;; esac
  done < <(grep -E 'pr merge|mr merge' "$skill")
  ! grep -qE '^ +merge\)' "$REPO/cli/lib/pr.sh" || fail "ocnus pr has a merge command"
  case $(grep -E '^  ocnus pr ' "$REPO/cli/ocnus") in *'pr merge'*) fail "ocnus help lists an ocnus pr merge" ;; esac
}

# A failed check is fixed, never run again to get past it: not by any
# command, nor by an edit, an empty commit or closing and reopening the pull
# request, each of which runs it again. The skill says so where it says never
# to merge, in its opening and in its wait for the merge, and no line of it
# names a command that runs a check again without saying never.
case_no_agent_runs_a_check_again() {
  local skill=$REPO/skills/sdlc-pr/SKILL.md line part
  local never='Never run a failed check again to get past it, by any command, by an edit made for it, by an empty commit, or by closing and reopening its pull request'
  part=$(sed -n '1,/^## Before you push anything/p' "$skill")
  grep -qF "$never" <<< "$part" || fail "sdlc-pr's opening does not say never to run a failed check again"
  part=$(sed -n '/^## 5\. /,/^## 6\. /p' "$skill")
  grep -qF "$never" <<< "$part" || fail "sdlc-pr's wait for the merge does not say never to run a failed check again"
  grep -qF 'a flaky test is fixed on a card of its own' "$skill" ||
    fail "sdlc-pr does not say a flaky test is fixed rather than run again"
  while IFS= read -r line; do
    case $line in *[Nn]ever*) ;; *) fail "sdlc-pr names a command that runs a check again without saying never: $line" ;; esac
  done < <(grep -E 'run rerun|ci retry|ci run|/rerun|/retry|rerequest' "$skill")
}

# While the pull requests wait to be merged, the human can ask in the tab for a
# change instead. It goes into the same pull request: made on the task's
# branch with its test, the test areas its files map to run, committed,
# pushed, added to the description, and then the agent waits again. That no push is forced is checked for the whole skill
# in case_pr_checks_it_can_push_before_pushing.
case_pr_makes_a_change_asked_for_in_the_tab() {
  local skill=$REPO/skills/sdlc-pr/SKILL.md section want
  # The wait names a change as one of its answers.
  grep -q 'change' <<<"$(grep -A5 -F "ocnus task handoff <space> <card ID> <<'EOF'" "$skill" | grep -E '^options: merged \|')" ||
    fail "sdlc-pr's wait for the merge does not name a change as an answer"
  # The section that makes a change, from its heading to the next one.
  section=$(awk '/^## / { if (on) exit } /^## [0-9]+\. Make a change/ { on = 1 } on' "$skill")
  [ -n "$section" ] || fail "sdlc-pr has no section that makes a change asked for in the tab"
  for want in "task's branch" 'Run the test areas the files it changed map to' 'git commit' 'git push' \
      'ocnus pr open' '--body-file' 'ocnus pr view <url> --json' 'Ask first' 'Done when item' 'new dependency'; do
    case $section in
      *"$want"*) ;;
      *) fail "sdlc-pr's section that makes a change does not mention $want" ;;
    esac
  done
  # Once the change is pushed, the agent waits for the checks on it again.
  case $section in
    *'`checking` again'*) ;;
    *) fail "sdlc-pr does not hand off checking again once the change is pushed" ;;
  esac
  # A change that alters a step of Try it rewrites that step, and the next
  # merge question shows the walkthrough as it is after the change.
  case $section in
    *"When the change alters what a step of Try it tells the human to do or see, rewrite that step in the description's Try it"*) ;;
    *) fail "sdlc-pr's section that makes a change does not keep Try it up to date" ;;
  esac
  grep -qE '^summary: .*Try it' <<<"$(grep -A1 -xF 'status: checking' <<<"$section")" ||
    fail "sdlc-pr's checking hand-off after a change does not end with Try it"
  # Every pull request of the card has the same walkthrough, so the step is
  # rewritten in each open one, not only in the one the change went into.
  case $section in
    *'and rewrite it the same way in every other open pull request of the card, though its branch has no new commit'*) ;;
    *) fail "sdlc-pr's section that makes a change rewrites Try it only in the pull request the change went into" ;;
  esac
  grep -qF 'acme/api#141 and acme/web#88 both have step 3 of Try it as it is now' <<<"$(awk '/^## Example$/ { on = 1 } on' "$skill")" ||
    fail "sdlc-pr's example rewrites Try it in only one of the card's pull requests after a change"
}

# Woken to make a change asked for in the tab, or to settle a conflict,
# right after ocnus's watch had GitHub bring a pull request up to date, the
# agent takes GitHub's merge into the worktree with `task take` before it
# changes anything, so that its push goes through without a force. Sections
# 6 and 8 each open with it, and a refused push runs it once before the
# agent hands off as failed. Before this change, a push refused for a merge
# GitHub made ended the step as failed.
case_pr_takes_the_watchs_update_before_it_changes_anything() {
  local skill=$REPO/skills/sdlc-pr/SKILL.md n first row
  for n in 6 8; do
    first=$(awk -v n="$n" '/^## / { if (on) exit } $0 ~ "^## " n "\\. " { on = 1; next } on && NF { print; exit }' "$skill")
    case $first in
      'Before you change anything, run `ocnus task take <space> <card ID>`'*) ;;
      *) fail "sdlc-pr's section $n does not open with ocnus task take: $first" ;;
    esac
  done
  row=$(grep -F '| The push is refused |' "$skill")
  case $row in
    *'`ocnus task take <space> <card ID>` once'*'only when it took a commit'*'Otherwise hand off as `failed`'*) ;;
    *) fail "sdlc-pr's row for a refused push does not run task take once before it hands off as failed: $row" ;;
  esac
}

# Once every pull request has merged, ocnus's watch records the merge,
# done with merged next, and finishes the task with `task finish`, which
# closes the agent's tab: the agent records no merge and runs no `task
# finish`, whatever happens. Section 7 says so, and shows what the watch
# records, and the task-build prompt leaves both to the watch too. Before
# this change, the agent recorded the merge its own watch saw, then ran
# `task finish` as its last command.
case_pr_leaves_the_merge_to_ocnus_watch() {
  local skill=$REPO/skills/sdlc-pr/SKILL.md section prompt=$REPO/prompts/task-build.md
  section=$(pr_section 7)
  [ -n "$section" ] || { fail "sdlc-pr has no section 7"; return; }
  case $section in
    *'Record no merge, and run no `task finish`: ocnus'\''s watch does both'*) ;;
    *) fail "sdlc-pr's section 7 does not leave the merge and task finish to ocnus's watch" ;;
  esac
  grep -qx 'next: merged' <<<"$(grep -A1 -x 'status: done' <<<"$section")" ||
    fail "sdlc-pr's section 7 does not show the watch's done hand-off with next: merged"
  case $section in
    *"merged on <forge>, seen by ocnus's watch"*) ;;
    *) fail "sdlc-pr's section 7 does not name the answer ocnus's watch records" ;;
  esac
  grep -qF "merges_answer() { printf \"merged on %s, seen by ocnus's watch\" \"\$FORGE_NAME\"; }" "$REPO/cli/lib/merges.sh" ||
    fail "ocnus's watch does not record the answer sdlc-pr names"
  case $section in
    *'the watch finishes the task, with `ocnus task finish <space> <card ID>`'*) ;;
    *) fail "sdlc-pr's section 7 does not say that ocnus's watch finishes the task" ;;
  esac
  case $section in
    *"ocnus task handoff <space> <card ID> <<'EOF'"*) fail "sdlc-pr's section 7 still has the agent record a hand-off" ;;
  esac
  ! grep -qx 'ocnus task finish <space> <card ID>' "$skill" || fail "sdlc-pr still runs ocnus task finish"
  ! grep -qF 'answer: merged on GitHub, seen by the watch' "$skill" || fail "sdlc-pr still records the merge itself"
  case $(profile_field "$skill" description) in
    *'recording the merge once GitHub shows it'*) fail "sdlc-pr's description still says it records the merge" ;;
    *"ocnus's watch"*) ;;
    *) fail "sdlc-pr's description does not say that ocnus's watch records the merge" ;;
  esac
  # The prompt leaves the merge and the task to ocnus's watch.
  grep -qF "ocnus's watch" <<<"$(grep -F 'next: merged' "$prompt")" ||
    fail "the task-build prompt does not say that ocnus's watch records the merge"
  grep -qF 'ocnus task finish {space} {card}' "$prompt" ||
    fail "the task-build prompt does not name the task finish that ends the run"
  ! grep -qF 'Then finish the task with' "$prompt" || fail "the task-build prompt still has the agent finish the task"
  grep -qF 'run no `task finish`' "$prompt" || fail "the task-build prompt does not say to run no task finish"
}

# When finishing the task would lose work, `task finish` removes nothing and
# names it, and ocnus's watch leaves the task, with all it named on the
# merge's flags. The agent records no other hand-off for it, and changes
# nothing more: what to keep is the human's call.
case_pr_says_what_finish_would_lose() {
  local section want
  section=$(pr_section 7)
  for want in 'removes nothing' 'everything it named'; do
    case $section in
      *"$want"*) ;;
      *) fail "sdlc-pr's section 7 does not say, for a task finish that refuses: $want" ;;
    esac
  done
  case $section in
    *[Cc]'hange nothing more'*) ;;
    *) fail "sdlc-pr's section 7 does not say to change nothing more when task finish refuses" ;;
  esac
  # It records no hand-off for it: the merge is recorded already.
  case $section in
    *'no other hand-off'*) ;;
    *) fail "sdlc-pr's section 7 does not say to record no other hand-off when task finish refuses" ;;
  esac
  grep -qF 'everything it named' <<<"$(grep -E '^\| `task finish` ' "$REPO/skills/sdlc-pr/SKILL.md")" ||
    fail "sdlc-pr's 'If something goes wrong' has no row for a task finish that refuses"
}

# When ocnus's watch wakes the agent for a pull request in conflict with
# its default branch, the agent records that as the answer and brings it up
# to date without asking: it merges the default branch in, never by a rebase,
# which would need a forced push, runs the test areas the card's files map
# to and commits the merge, pushing nothing, then hands off done with review
# next. The review checks the merge again and says so on its round line.
# Back in pr, the pull request is open already: it pushes only a branch that
# moved, keeps the description's added lines, adds one under Brought up to
# date:, and waits again.
case_pr_brings_a_conflicting_branch_up_to_date() {
  local skill=$REPO/skills/sdlc-pr/SKILL.md wait ended section open want
  wait=$(pr_wait_section)
  ended=$(printf '%s\n' "$wait" | awk '/^- \*\*A pull request in conflict/ { on = 1; print; next } on && (/^- \*\*/ || /^$/) { exit } on')
  [ -n "$ended" ] || fail "sdlc-pr does not say what to do when ocnus's watch wakes it for a conflict"
  case $wait in
    *'status: answered'*'answer: in conflict on <forge>'*'- **A pull request in conflict.**'*'Bring a pull request up to date'*) ;;
    *) fail "sdlc-pr does not record a conflict ocnus's watch sees as the answer, then bring the pull request up to date" ;;
  esac
  case $ended in *'without asking the human'*) ;; *) fail "sdlc-pr asks the human before it brings a pull request up to date" ;; esac
  case $(pr_section 8) in *'waits for the checks on the merge, then for the merge, again'*) ;; *) fail "sdlc-pr does not wait again once the pull request is brought up to date" ;; esac

  section=$(pr_up_to_date_section)
  [ -n "$section" ] || { fail "sdlc-pr has no section that brings a pull request up to date"; return; }
  for want in 'without asking the human' 'no conflict gets no push' 'git fetch origin' \
      'git merge origin/<default branch>' 'never a rebase' "Run the test areas the card's files map to on the merge" 'git commit' 'Push nothing'; do
    case $section in
      *"$want"*) ;;
      *) fail "sdlc-pr's section that brings a pull request up to date does not mention $want" ;;
    esac
  done
  case $section in *'git rebase'* | *'git push'*) fail "sdlc-pr's section that brings a pull request up to date rebases or pushes" ;; esac
  grep -qx 'next: review' <<<"$(grep -A3 -F "ocnus task handoff <space> <card ID> <<'EOF'" <<<"$section" |
    grep -A1 -x 'status: done')" ||
    fail "sdlc-pr's section that brings a pull request up to date does not hand off done with review next"
  grep -q 'what the fix changed' <<<"$(grep -A4 -F "ocnus task handoff <space> <card ID> <<'EOF'" <<<"$section" |
    grep -E '^summary: ' | grep 'files that conflicted')" ||
    fail "sdlc-pr's done hand-off for a merge does not name the files that conflicted and what the fix changed"

  # The areas run once on the merge: the review step relies on this run, and
  # runs the tests itself where this step ran none.
  case $section in
    *'relies on this run, so the areas run once on the merge'*'runs the tests itself, as its section 2 says, where this step ran none'*) ;;
    *) fail "sdlc-pr's section that brings a pull request up to date does not say the review step relies on its run" ;;
  esac

  # The review it hands on to checks the merge, and says so.
  grep -qF 'default branch was merged in' "$REPO/skills/sdlc-review/SKILL.md" ||
    fail "sdlc-review does not say on its round line that the default branch was merged in"
  grep -qF 'from sdlc-pr' <<<"$(grep -F '`review` is the sdlc-review skill' "$REPO/prompts/task-build.md")" ||
    fail "the task-build prompt does not say review may come next from sdlc-pr"

  # Back in pr, with the pull request open already.
  open=$(pr_section 4)
  for want in 'already has an open pull request' 'origin/<branch>..HEAD' 'push nothing in that worktree' \
      '**Changes asked for:**' '**Brought up to date:**' 'files that conflicted' 'what the fix changed'; do
    case $open in
      *"$want"*) ;;
      *) fail "sdlc-pr's section 4 does not mention, for a pull request already open: $want" ;;
    esac
  done
}

# The agent asks the human about a conflict only when it cannot settle it:
# the tests cannot be made to pass, or a resolution would change what a Done
# when item says. It names the pull request and the files in conflict, and
# commits and pushes nothing until they answer.
case_pr_asks_only_when_a_conflict_cannot_be_settled() {
  local skill=$REPO/skills/sdlc-pr/SKILL.md section want row
  section=$(pr_up_to_date_section)
  [ -n "$section" ] || { fail "sdlc-pr has no section that brings a pull request up to date"; return; }
  case $section in
    *'Ask the human only when'*'cannot be made to pass'*'what a Done when item says'*) ;;
    *) fail "sdlc-pr does not name the two times it asks the human about a conflict" ;;
  esac
  grep -qx 'status: needs-human' <<<"$(grep -A3 -F "ocnus task handoff <space> <card ID> <<'EOF'" <<<"$section")" ||
    fail "sdlc-pr's section that brings a pull request up to date does not show its needs-human hand-off"
  grep -q '<the files in conflict>' <<<"$(grep -A4 -F "ocnus task handoff <space> <card ID> <<'EOF'" <<<"$section" |
    grep -E '^question: ' | grep '<the pull request>')" ||
    fail "sdlc-pr's question about a conflict does not name the pull request and the files in conflict"
  for want in 'Until they answer, commit and push nothing' 'record the answer first' '`failed`'; do
    case $section in
      *"$want"*) ;;
      *) fail "sdlc-pr's question about a conflict does not say: $want" ;;
    esac
  done
  row=$(grep -E '^\| A pull request is in conflict' "$skill")
  [ -n "$row" ] || { fail "sdlc-pr's 'If something goes wrong' has no row for a conflict it cannot settle"; return; }
  case $row in
    *'`needs-human`'*'files in conflict'*'push nothing'*) ;;
    *) fail "sdlc-pr's row for a conflict does not ask as needs-human, with the files, pushing nothing: $row" ;;
  esac
}

# Before it first pushes a task's branch, the pr step takes in what other
# cards merged since the task started, so that each pull request opens with
# no conflict. In each worktree with commits whose branch GitHub does not
# have yet, it fetches, and when the default branch has commits the branch
# lacks, merges them in, never by a rebase, as section 8's items 1 to 4 say:
# they settle each conflict, keeping both sides, run the test areas the
# card's files map to on the merge and commit it. Nothing is pushed while a
# test fails, but for one the human let stand. A branch that holds
# everything already gets no merge commit and runs no tests: the review
# step's run on that tree stands. The pr step never runs the whole suite:
# its runs take the build step's section 3 pick for the card's files,
# through ocnus tests run, noting the tree, and where that pick would be the
# whole suite they run nothing, in every repo, leaving it to the pull
# request's checks. All of it comes before the first push. The wait's
# summary names each merge, what ran and its tree, and a pull request opened
# after a merge with conflicts says, under Brought up to date:, which files
# conflicted and what the fix changed.
case_pr_brings_the_branch_up_to_date_before_the_first_push() {
  local section part want merge push item nothing lists areas
  section=$(pr_section 4)
  [ -n "$section" ] || { fail "sdlc-pr has no section 4"; return; }
  part=$(pr_before_the_first_push_part)
  [ -n "$part" ] || { fail "sdlc-pr's section 4 has no part that brings the branch up to date before the first push"; return; }
  for want in 'whose branch GitHub does not have yet' 'git ls-remote origin refs/heads/<branch>' \
      'git fetch origin' 'git log --oneline HEAD..origin/<default branch>' \
      'git merge origin/<default branch>' 'never a rebase' \
      "section 8's items 1 to 4" '`ocnus tests run`' \
      'Push nothing while a test fails, other than one the human let stand.'; do
    case $part in
      *"$want"*) ;;
      *) fail "sdlc-pr's part that brings the branch up to date before the first push does not say: $want" ;;
    esac
  done
  case $part in
    *'git rebase'* | *'git push'*) fail "sdlc-pr's part that brings the branch up to date before the first push rebases or pushes" ;;
  esac
  # A branch that holds everything already gets no merge and no tests.
  nothing=$(printf '%s\n' "$part" | grep -F '**It shows nothing.**')
  [ -n "$nothing" ] || { fail "sdlc-pr's part before the first push has no item for a branch that holds everything already"; return; }
  for want in 'Make no merge commit, and run no tests' "the review step's run on this tree stands" \
      "the pull request's checks run the whole suite. Go on to the push."; do
    case $nothing in
      *"$want"*) ;;
      *) fail "sdlc-pr's item for a branch that holds everything already does not say: $want" ;;
    esac
  done
  case $nothing in
    *'ocnus tests run'* | *'Run the whole suite'*) fail "sdlc-pr's item for a branch that holds everything already still runs tests: $nothing" ;;
  esac
  # A merge runs the areas, noting the tree.
  lists=$(printf '%s\n' "$part" | grep -F '**It lists commits.**')
  for want in 'run the areas on the merge through `ocnus tests run`' 'noting the tree it tests' \
      "find out why and fix it, as section 8's item 3 says" 'run the areas again' \
      'Commit the fix on the task'"'"'s branch'; do
    case $lists in
      *"$want"*) ;;
      *) fail "sdlc-pr's item for a merge before the first push does not say: $want" ;;
    esac
  done
  # Which areas: the build step's pick for the card's files, never the whole
  # suite, and nothing where the pick would be the whole suite. Where the
  # repo's docs name a command that prints the areas, the pick is that
  # command run with the base.
  areas=$(printf '%s\n' "$part" | grep -F '**Which areas to run.**')
  [ -n "$areas" ] || { fail "sdlc-pr's part before the first push does not say which areas to run"; return; }
  for want in 'The pr step never runs the whole suite itself' "the pull request's checks run it on GitHub" \
      "the build step's section 3 picks, by its **Which areas to run.** rule" \
      'on a merge or a rebase that brings a pull request up to date in sections 8 and 9' \
      'on a change asked for in the tab in section 6' \
      'git add -A && git diff --cached --name-only <the base>' 'the card'"'"'s files' \
      'Where the repo'"'"'s docs name a command that prints the areas the changes since a commit need, as ocnus'"'"'s names `scripts/test-areas <commit>`, run it with the commit the list would be taken against in place of listing and mapping the files, `<the base>` on a merge or a rebase' \
      'where it prints `all`, that rule picks the whole suite' \
      '`No tests ran on tree <t>: scripts/test-areas found no area the change needs.`' \
      'run their union in one command through `ocnus tests run`' 'git add -A && git write-tree' \
      'Where that rule would run the whole suite' 'run nothing, in every repo, one with no checks on its pull requests too' \
      '`The areas <areas> passed on tree <t>.`' \
      "\`No tests ran on tree <t>: the build step's rule picks the whole suite, which the pull request's checks run.\`"; do
    case $areas in
      *"$want"*) ;;
      *) fail "sdlc-pr's part on which areas to run does not say: $want" ;;
    esac
  done
  # No part of sdlc-pr runs the whole suite.
  ! grep -nE "Run the whole suite|whole test suite|run the whole suite (again|on)|whole suite through" "$REPO/skills/sdlc-pr/SKILL.md" ||
    fail "sdlc-pr still runs the whole suite somewhere"
  ! grep -nF 'The whole suite passed on tree' "$REPO/skills/sdlc-pr/SKILL.md" ||
    fail "sdlc-pr still says the whole suite passed on a tree"
  # Section 8's item 2, which the part follows, keeps both sides of a conflict.
  grep -qF "keeping both what the card's work does and what the default branch has done since" <<<"$(pr_up_to_date_section | grep -E '^2\. ')" ||
    fail "sdlc-pr's section 8, item 2, does not keep both what the card's work does and what the default branch has done since"
  # The merge comes before the first push.
  merge=$(printf '%s\n' "$section" | grep -nF 'git merge origin/<default branch>' | head -n1 | cut -d: -f1)
  push=$(printf '%s\n' "$section" | grep -nF 'git push -u origin <branch>' | head -n1 | cut -d: -f1)
  if [ -z "$merge" ] || [ -z "$push" ]; then
    fail "sdlc-pr's section 4 does not both merge with git merge origin/<default branch> and push with git push -u origin <branch>"
  elif [ "$merge" -ge "$push" ]; then
    fail "sdlc-pr's section 4 pushes before it brings the branch up to date"
  fi
  # The wait names each merge made before the push, and what its tests ran
  # on, and that a repo with no merge stands on the review step's run.
  grep -qF 'in each repo with no merge that the review step'"'"'s run on its tree stands' <<<"$(pr_wait_section |
    grep -A5 -F "ocnus task handoff <space> <card ID> <<'EOF'" | grep -E '^summary: ' |
    grep -F 'each merge of the default branch made before the push and the areas and the tree its tests passed on')" ||
    fail "sdlc-pr's hand-off that waits does not name each merge made before the push and the areas and tree its tests passed on, and the review step's run in each repo with no merge"
  # The description of a pull request opened after a merge with conflicts.
  item=$(printf '%s\n' "$section" | grep -E '^3\. Write the description')
  [ -n "$item" ] || { fail "sdlc-pr's section 4 has no item 3 that writes the description"; return; }
  for want in 'with conflicts before the first push' '**Brought up to date:**' 'files that conflicted' \
      'what the fix changed' 'ocnus task log <space> <card ID>'; do
    case $item in
      *"$want"*) ;;
      *) fail "sdlc-pr's section 4, item 3, does not say, for a merge with conflicts before the first push: $want" ;;
    esac
  done
}

# Before the first push, of the merges, only one with conflicts goes to the
# review step, and so does a fix a merge's run of the areas needed: the part
# hands off done with review next, naming the merge or the fix, what ran and
# the tree, and pushes nothing in any repo, while a merge git made itself
# whose run passed goes on to the push. Back from the review
# step, a branch GitHub does not have yet goes through the push list as on a
# first pass, and one it has is section 8's, as before. A conflict the part
# cannot settle is a needs-human question naming the repo and the files in
# conflict, with nothing pushed in any repo until the human answers, and a
# row in the table. sdlc-review says it follows such a merge or fix too, and
# the task-build prompt that review may come next from sdlc-pr, before the
# first push, for either. Neither speaks of a whole run before the first push
# any more.
case_pr_sends_only_a_merge_with_conflicts_to_review() {
  local skill=$REPO/skills/sdlc-pr/SKILL.md section part clean back want row opening summary line
  section=$(pr_section 4)
  part=$(pr_before_the_first_push_part)
  [ -n "$part" ] || { fail "sdlc-pr's section 4 has no part that brings the branch up to date before the first push"; return; }
  # A merge with conflicts, or a merge's fixed run: done with review next,
  # pushing nothing.
  grep -qx 'next: review' <<<"$(grep -A3 -F "ocnus task handoff <space> <card ID> <<'EOF'" <<<"$part" |
    grep -A1 -x 'status: done')" ||
    fail "sdlc-pr's part before the first push does not hand a merge with conflicts off done with review next"
  summary=$(grep -A4 -F "ocnus task handoff <space> <card ID> <<'EOF'" <<<"$part" | grep -E '^summary: ' |
    grep -F 'files that conflicted' || true)
  for want in 'what the fix changed' 'what ran and the tree the tests passed on' \
      "each fix a merge's run needed" 'the test that failed' 'the commit that fixed it' \
      '`The areas <areas> passed on tree <t>.`' '`No tests ran on tree <t>:'; do
    case $summary in
      *"$want"*) ;;
      *) fail "sdlc-pr's done hand-off for a merge with conflicts or a merge's fixed run before the first push does not say: $want" ;;
    esac
  done
  case $part in
    *'**A merge had conflicts.** Push nothing yet, in any repo'*) ;;
    *) fail "sdlc-pr's part before the first push does not push nothing, in any repo, after a merge with conflicts" ;;
  esac
  case $part in
    *"**A merge's run needed a fix.** Push nothing yet, in any repo"*) ;;
    *) fail "sdlc-pr's part before the first push does not push nothing, in any repo, after a merge's run that needed a fix" ;;
  esac
  case $part in
    *'**A merge had conflicts.**'*"**A merge's run needed a fix.**"*"For either, record the hand-off:"*) ;;
    *) fail "sdlc-pr's part before the first push does not record the same hand-off for a merge with conflicts and for a merge's fixed run" ;;
  esac
  # The fix is committed, and a run that cannot be made to pass is a failed
  # hand-off, with nothing committed or pushed.
  line=$(printf '%s\n' "$part" | grep -F '**It lists commits.**')
  for want in 'Commit the fix on the task'"'"'s branch' 'When the tests cannot be made to pass, commit and push nothing, in any repo' \
      'hand off as `failed`'; do
    case $line in
      *"$want"*) ;;
      *) fail "sdlc-pr's item for a merge before the first push does not say: $want" ;;
    esac
  done
  # A merge with none goes on to the push, without the review step, but not
  # a merge whose run needed a fix.
  clean=$(printf '%s\n' "$part" | grep -F "**No merge had conflicts, and no merge's run needed a fix.**")
  case $clean in
    *'without the review step'*) ;;
    *) fail "sdlc-pr's part before the first push does not send a merge with no conflict and no fix on to the push without the review step: $clean" ;;
  esac
  # A conflict it cannot settle.
  grep -qx 'status: needs-human' <<<"$(grep -A3 -F "ocnus task handoff <space> <card ID> <<'EOF'" <<<"$part")" ||
    fail "sdlc-pr's part before the first push does not show its needs-human hand-off"
  grep -qF '<the files in conflict>' <<<"$(grep -A4 -F "ocnus task handoff <space> <card ID> <<'EOF'" <<<"$part" |
    grep -E '^question: ' | grep -F '<the repo>')" ||
    fail "sdlc-pr's question about a conflict before the first push does not name the repo and the files in conflict"
  for want in 'Ask the human only when' 'cannot be made to pass' 'what a Done when item says' \
      'Until they answer, commit and push nothing, in any repo.' 'record the answer first' '`failed`'; do
    case $part in
      *"$want"*) ;;
      *) fail "sdlc-pr's question about a conflict before the first push does not say: $want" ;;
    esac
  done
  row=$(grep -E '^\| The task'"'"'s branch is in conflict with its default branch before the first push' "$skill")
  case $row in
    '') fail "sdlc-pr's 'If something goes wrong' has no row for a conflict before the first push that it cannot settle" ;;
    *'`needs-human`'*'files in conflict'*'push nothing, in any repo'*) ;;
    *) fail "sdlc-pr's row for a conflict before the first push does not ask as needs-human, with the files, pushing nothing in any repo: $row" ;;
  esac
  # Back from the review step, by whether GitHub has the branch.
  back=$(printf '%s\n' "$section" | awk '/^\*\*Back from the review step\.\*\*/ { on = 1 }
    on && /^For each worktree with commits, and no other:/ { exit } on')
  [ -n "$back" ] || fail "sdlc-pr's section 4 does not say what to do back from the review step"
  for want in 'GitHub does not have yet' 'as on a first pass' 'section 8' \
      'origin/<branch>..HEAD' 'push nothing in that worktree' \
      "otherwise found that it shows nothing, and ran no tests, since the review step's run on that tree stands"; do
    case $back in
      *"$want"*) ;;
      *) fail "sdlc-pr's section 4, back from the review step, does not say: $want" ;;
    esac
  done
  case $section in *'**Back from section 8.**'*) fail "sdlc-pr's section 4 still comes back from section 8 alone" ;; esac
  # The review step says it follows such a merge or fix, and the prompt that
  # review may come next from sdlc-pr, before the first push, for either.
  opening=$(awk '/^# / { on = 1; next } on && NF { said = 1; print; next } on && said { exit }' \
    "$REPO/skills/sdlc-review/SKILL.md")
  case $opening in
    *'after a merge with conflicts before the first push, after a fix to a test that failed in its run of the areas on a merge before the first push'*) ;;
    *) fail "sdlc-review's opening paragraph does not say it follows sdlc-pr's merge with conflicts, or a merge's fixed run, before the first push: $opening" ;;
  esac
  grep -qF 'once it has merged the default branch in with conflicts, or fixed a test that failed in its run of the areas on a merge, before the first push' \
    <<<"$(grep -F '`review` is the sdlc-review skill' "$REPO/prompts/task-build.md" | grep -F 'from sdlc-pr')" ||
    fail "the task-build prompt does not say review may come next from sdlc-pr, after a merge with conflicts or a merge's fixed run before the first push"
}

# A stacked branch gets no merge before its first push, since `task restack`
# put it on its base already, and no tests either: section 9's bullet takes
# it as section 4's branch that shows nothing, where the review step's run on
# that tree stands. Only when `task restack` brought in a change below since
# that run, giving another tree, does it run the areas, with a fix it needed
# sent to the review step, and section 4's part before the first push leaves
# a stacked repo out of the merge.
case_pr_runs_no_tests_on_a_stacked_branch_before_its_first_push() {
  local bullet want
  bullet=$(pr_section 9 | grep -F '**No merge before the first push')
  [ -n "$bullet" ] || { fail "sdlc-pr's section 9 has no bullet for its first push"; return; }
  for want in '**No merge before the first push, and no tests.**' 'makes no merge in it' \
      'as `task restack` left it' "section 4's item for a branch that shows nothing" \
      "no tests run, since the review step's run on that tree stands" \
      'git rev-parse --short HEAD^{tree}' "another tree than the Review's round line names" \
      "run the areas the card's files map to instead, as section 4's **Which areas to run** says" \
      'nothing pushed while a test fails, other than one the human let stand' \
      'sent to the review step before anything is pushed'; do
    case $bullet in
      *"$want"*) ;;
      *) fail "sdlc-pr's section 9 bullet for the first push does not say: $want" ;;
    esac
  done
  case $bullet in *'whole'*) fail "sdlc-pr's section 9 bullet for the first push still speaks of a whole run: $bullet" ;; esac
  case $(pr_before_the_first_push_part) in
    *'A stacked repo is left out too, from the merge'*'is taken as a branch that shows nothing, as section 9 says'*) ;;
    *) fail "sdlc-pr's part before the first push does not take a stacked repo as a branch that shows nothing" ;;
  esac
}

# A test that fails in a run of the areas before the first push, and that
# neither the card's work nor the merge explains, may have been broken before
# the card.
# The pr step checks it on the default branch, as the build step's section 3
# does, in a throwaway worktree, and when it fails there the same way, fixes
# nothing for it in the card and asks the human whether to let it stand, as
# needs-human, pushing nothing until they answer. The run on a merge before
# the first push and the one through section 8's item 3 take it that way,
# and the pr step's guide says so.
case_pr_asks_before_fixing_a_test_broken_before_the_card() {
  local part para want lists item3 block
  part=$(pr_before_the_first_push_part)
  para=$(printf '%s\n' "$part" | awk '/^\*\*A test that fails that the card did not cause\.\*\*/ { on = 1 }
    on && /^Ask the human only when you cannot settle a conflict/ { exit } on')
  [ -n "$para" ] || { fail "sdlc-pr's part before the first push says nothing of a test that fails that the card did not cause"; return; }
  for want in 'neither the card'"'"'s work nor what the merge brought in explains' \
      'fails on the default branch too, as the build step'"'"'s section 3 says' 'never in the task'"'"'s worktree' \
      'git merge-base HEAD origin/<default branch>' 'it was broken before this card' 'fix nothing for it' \
      'push nothing in any repo' 'record the answer first' 'a test the human let stand from then on' \
      'hand off as `failed`, with the repo and the test in `reason`' 'the card'"'"'s work or the merge broke it'; do
    case $para in
      *"$want"*) ;;
      *) fail "sdlc-pr's part on a test that fails that the card did not cause does not say: $want" ;;
    esac
  done
  block=$(grep -A5 -F "ocnus task handoff <space> <card ID> <<'EOF'" <<<"$para")
  grep -qx 'status: needs-human' <<<"$block" ||
    fail "sdlc-pr's part on a test that fails that the card did not cause does not ask as needs-human"
  grep -qF 'Let it stand and go on, or stop here?' <<<"$(grep -E '^question: ' <<<"$block" | grep -F '<the repo>' |
    grep -F 'the same way on <the default branch>')" ||
    fail "sdlc-pr's question on a test broken before the card does not name the repo and the default branch, and ask whether to let it stand"
  grep -qx 'options: let it stand | stop here' <<<"$block" ||
    fail "sdlc-pr's question on a test broken before the card does not offer to let it stand or stop"
  # The run on a merge before the first push, and section 8's item 3, take
  # such a test that way.
  lists=$(printf '%s\n' "$part" | grep -F '**It lists commits.**')
  case $lists in
    *'as **A test that fails that the card did not cause** says below'*) ;;
    *) fail "sdlc-pr's item for a merge before the first push does not send a test the card did not cause below" ;;
  esac
  item3=$(pr_up_to_date_section | grep -E '^3\. ')
  case $item3 in
    *"as section 4's **A test that fails that the card did not cause** says"*) ;;
    *) fail "sdlc-pr's section 8, item 3, does not check a test the card did not cause on the default branch first: $item3" ;;
  esac
  # So does the run after a change asked for in the tab, the first run after
  # a rebase ocnus's watch made below, which runs no tests.
  case $(pr_section 6 | grep -E '^2\. ') in
    *"as section 4's **A test that fails that the card did not cause** says"*) ;;
    *) fail "sdlc-pr's section 6, item 2, does not check a test the card did not cause on the default branch first" ;;
  esac
  # The guides say so, of every run that fixes what the tests find.
  grep -qF 'whether to let it stand' <<<"$(grep -F 'broken before the card' "$ROOT/guide/tasks/pr-step.md")" ||
    fail "guide/tasks/pr-step.md does not say the pr step asks whether to let a test broken before the card stand"
  grep -qF 'but for a test that fails the same way on the default branch' <<<"$(grep -F 'fixes what they then find' "$ROOT/guide/tasks/pr-step.md")" ||
    fail "guide/tasks/pr-step.md still says the pr step fixes whatever the tests find in a pull request in conflict"
  grep -qF 'whether to let it stand' <<<"$(grep -F 'broken before the card' "$ROOT/herdr/guide/hand-offs/overview.md")" ||
    fail "herdr/guide/hand-offs/overview.md does not say the pr step asks whether to let a test broken before the card stand"
  grep -qF 'runs no tests on the branch as it is' "$ROOT/herdr/guide/hand-offs/overview.md" ||
    fail "herdr/guide/hand-offs/overview.md does not say the pr step runs no tests on a branch with no merge"
  grep -qF 'It never runs the whole suite' "$ROOT/herdr/guide/hand-offs/overview.md" ||
    fail "herdr/guide/hand-offs/overview.md does not say the pr step never runs the whole suite"
  grep -qF 'The pr step never runs the whole suite' "$ROOT/guide/tasks/pr-step.md" ||
    fail "guide/tasks/pr-step.md does not say the pr step never runs the whole suite"
  ! grep -qF 'fixes what the tests find, commits' "$ROOT/herdr/guide/hand-offs/overview.md" ||
    fail "herdr/guide/hand-offs/overview.md still says the pr step fixes whatever the tests find"
}

# What can stop the push is checked before anything is pushed, and a check
# that fails is a failed hand-off with the reason, not a push that half works.
# No push in the skill is ever forced: the first one, a change asked for in
# the tab, or a branch brought up to date.
case_pr_checks_it_can_push_before_pushing() {
  local skill=$REPO/skills/sdlc-pr/SKILL.md auth remote push
  auth=$(grep -nF 'ocnus pr check <space> <card ID>' "$skill" | head -n1 | cut -d: -f1)
  remote=$(grep -nF 'git remote get-url origin' "$skill" | head -n1 | cut -d: -f1)
  push=$(grep -nF 'git push' "$skill" | head -n1 | cut -d: -f1)
  if [ -z "$auth" ] || [ -z "$remote" ]; then
    fail "sdlc-pr does not check with ocnus pr check and git remote get-url origin"
  elif [ -z "$push" ]; then
    fail "sdlc-pr does not say how to push the branch"
  elif [ "$auth" -ge "$push" ] || [ "$remote" -ge "$push" ]; then
    fail "sdlc-pr pushes before it checks that it can"
  fi
  # The section that checks says to hand off as failed, and pushes nothing.
  local checks
  checks=$(awk '/^## / { if (s ~ /ocnus pr check/) exit; s = "" } { s = s $0 "\n" } END { printf "%s", s }' "$skill")
  case $checks in
    *'ocnus pr check'*'`failed`'* | *'`failed`'*'ocnus pr check'*) ;;
    *) fail "sdlc-pr's checks before the push do not hand off as failed when one fails" ;;
  esac
  case $checks in *'git push'*) fail "sdlc-pr pushes in the section that checks it can" ;; esac
  grep -qF 'never forced' "$skill" || fail "sdlc-pr does not say the push is never forced"
  ! grep -qE -- 'git push[^`]*--force' "$skill" || fail "sdlc-pr shows a forced push"
}

# Once every pull request for the card is open and read back, sdlc-pr moves
# the card to In Review with one run of linear move: after the read-back, and
# after the steps it takes for each repo, so a card with pull requests in
# several repos does not move before the last one is open.
case_pr_moves_the_card_to_review_once_every_pull_request_is_open() {
  local skill=$REPO/skills/sdlc-pr/SKILL.md section readback last_step move
  section=$(awk '/^## / { if (on) exit } /^## [0-9]+\. Push the branch/ { on = 1 } on' "$skill")
  [ -n "$section" ] || { fail "sdlc-pr has no section that pushes the branch and opens the pull requests"; return; }
  readback=$(printf '%s\n' "$section" | grep -nF 'Read each pull request back with `ocnus pr view <url> --json`' | head -n1 | cut -d: -f1)
  last_step=$(printf '%s\n' "$section" | grep -nE '^[0-9]+\. ' | tail -n1 | cut -d: -f1)
  move=$(printf '%s\n' "$section" | grep -nF 'ocnus linear move <card ID> review' | head -n1 | cut -d: -f1)
  if [ -z "$move" ]; then
    fail "sdlc-pr's section that opens the pull requests does not run ocnus linear move <card ID> review"
    return
  elif [ -z "$readback" ] || [ "$move" -le "$readback" ]; then
    fail "sdlc-pr moves the card before it reads every pull request back"
  elif [ "$move" -le "$last_step" ]; then
    fail "sdlc-pr moves the card in the steps it takes for each repo"
  fi
  # The move comes before the wait for the merge.
  [ "$(grep -nF 'ocnus linear move' "$skill" | head -n1 | cut -d: -f1)" -lt \
    "$(grep -nE '^## [0-9]+\. Wait for the merge' "$skill" | cut -d: -f1)" ] ||
    fail "sdlc-pr moves the card after it waits for the merge"
}

# A move that fails does not stop the step: sdlc-pr says that the card was not
# moved, and why, in the summary of the hand-off that waits, and goes on to
# wait for the merge. The hand-off that ends the card is ocnus's watch's,
# so the agent has no done hand-off of its own to flag it in.
case_pr_goes_on_when_the_card_cannot_be_moved() {
  local skill=$REPO/skills/sdlc-pr/SKILL.md section row
  section=$(awk '/^## / { if (on) exit } /^## [0-9]+\. Push the branch/ { on = 1 } on' "$skill")
  case $section in
    *'exits non-zero'*'not moved'*'wait for the merge'*'summary of the hand-off that waits'*) ;;
    *) fail "sdlc-pr does not say to go on to wait for the merge, with the move in the summary of the hand-off that waits, when the card is not moved" ;;
  esac
  row=$(grep -F '| `ocnus linear move` exits non-zero |' "$skill")
  [ -n "$row" ] || fail "sdlc-pr's table of what goes wrong has no row for a move that fails"
  case $row in
    *'summary of the hand-off that waits'*'wait for the merge'*) ;;
    *) fail "sdlc-pr's row for a move that fails does not say to put it in the summary and wait for the merge: $row" ;;
  esac
  # The hand-off that waits for the checks has room for it, which ocnus's
  # watch puts on the merge question.
  grep -q 'not moved' <<<"$(grep -A5 -F "ocnus task handoff <space> <card ID> <<'EOF'" "$skill" | grep -A3 -x 'status: checking' |
    grep -E '^summary: ')" ||
    fail "sdlc-pr's hand-off that waits does not say a card that was not moved goes in its summary"
}

# sdlc-pr's section on a check that failed, from its heading to the next.
pr_check_failed_section() {
  awk '/^## / { if (on) exit } /^## [0-9]+\. A check that failed/ { on = 1 } on' "$REPO/skills/sdlc-pr/SKILL.md"
}

# Woken by ocnus's watch for a check that failed, the agent records what it
# saw as the answer, reads the failed job with `ocnus pr checks`, and runs the
# failed cases' areas on the task's branch and on the default branch, in a
# throwaway worktree. A failure the card's change caused it fixes in the same
# pull request: committed, with nothing pushed until the review step has
# checked it, then pushed, never forced, with a line under **Fixed after a
# failed check:** in the description. The message the skill takes is the one
# ocnus's watch sends, and the answer it records the one that keeps the watch
# from waking it again.
case_pr_fixes_a_check_its_change_broke() {
  local skill=$REPO/skills/sdlc-pr/SKILL.md section wait fixed want row
  section=$(pr_check_failed_section)
  [ -n "$section" ] || { fail "sdlc-pr has no section on a check that failed"; return; }
  for want in "answer: check failed on <forge>, seen by ocnus's watch, <its link> at <its commit>" 'status: answered' \
    'ocnus task take <space> <card ID>' 'ocnus pr checks <its link>' 'ocnus tests run' \
    'once in the task'"'"'s worktree, on the task'"'"'s branch, and once on the default branch' \
    'git worktree add --detach' 'never in the task'"'"'s worktree'; do
    case $section in *"$want"*) ;; *) fail "sdlc-pr's section on a check that failed does not say: $want" ;; esac
  done
  fixed=$(printf '%s\n' "$section" | awk '/^- \*\*The change explains the failure\.\*\*/ { on = 1; print; next }
    on && /^- \*\*/ { exit } on')
  [ -n "$fixed" ] || { fail "sdlc-pr does not say what to do when the change explains the failure"; return; }
  for want in 'fails on the task'"'"'s branch and not on the default branch' 'in the same pull request' \
    "section 8's item 3" 'Push nothing yet' '**Fixed after a failed check:**' 'never forced' 'section 5 waits for the checks on the fix'; do
    case $fixed in *"$want"*) ;; *) fail "sdlc-pr's fix for a check its change broke does not say: $want" ;; esac
  done
  grep -qx 'next: review' <<<"$(grep -A3 -F "ocnus task handoff <space> <card ID> <<'EOF'" <<<"$fixed" | grep -A1 -x '  status: done' | sed 's/^  //')" ||
    fail "sdlc-pr's fix for a check its change broke does not hand off done with review next"
  case $(pr_section 4) in *'**Fixed after a failed check:**'*'section 10'*) ;;
    *) fail "sdlc-pr's section 4 does not add the fix for a failed check to the description, back from the review step" ;; esac
  wait=$(pr_wait_section)
  case $wait in *'- **A check that failed.** Read the failed job, then fix it or tell the human, as section 10'*) ;;
    *) fail "sdlc-pr's wait does not send a check that failed to section 10" ;; esac
  case $wait in *"\`check failed on <forge>, seen by ocnus's watch, <its link> at <its commit>\`"*) ;;
    *) fail "sdlc-pr's wait does not name the answer for a check that failed" ;; esac
  row=$(grep -E '^\| A message from `ocnus-merges` in the tab says a pull request has a check that failed' "$skill")
  case $row in *"\`check failed on <forge>, seen by ocnus's watch, <its link> at <its commit>\`"*'ocnus pr checks'*'section 10'*'Start no watch'*) ;;
    *) fail "sdlc-pr's 'If something goes wrong' has no row for a check that failed: $row" ;; esac
  case $(sed -n '/^description: /p' "$skill") in *'a check that failed'*) ;;
    *) fail "sdlc-pr's description does not say it sees to a check that failed" ;; esac
  # The message the skill takes is the one ocnus's watch sends, and the
  # answer it records is the one the watch knows.
  grep -qF 'msg="ocnus-merges: $target has a check that failed${at:+ on its commit $at}${failed:+: ${failed//,/, }}. Read the failed job, then fix it or tell the human, as sdlc-pr says."' \
    "$REPO/cli/lib/merges.sh" || fail "ocnus's watch does not send the message for a check that failed that sdlc-pr takes"
  grep -qF 'said="check failed on $FORGE_NAME"' "$REPO/cli/lib/merges.sh" ||
    fail "ocnus's watch does not know the answer sdlc-pr records for a check that failed"
  grep -qF 'once it has fixed a check that failed on one' <<<"$(grep -F '`review` is the sdlc-review skill' "$REPO/prompts/task-build.md")" ||
    fail "the task-build prompt does not say review may come next from sdlc-pr after a fix for a check that failed"
}

# A failure the card's change does not explain, such as a flaky case, is the
# human's: the agent changes and pushes nothing for it, and asks as
# needs-human, naming the case, the job it failed in and why the change does
# not explain it, with the options to wait for the check to pass or to stop.
# A flaky case is fixed on a card of its own, never in the card's pull
# request, and one it cannot tell about it asks the same way.
case_pr_tells_the_human_of_a_check_its_change_does_not_explain() {
  local section part block want
  section=$(pr_check_failed_section)
  part=$(printf '%s\n' "$section" | awk '/^- \*\*It does not\.\*\*/ { on = 1; print; next } on && /^- \*\*/ { exit } on')
  [ -n "$part" ] || { fail "sdlc-pr does not say what to do when the change does not explain the failure"; return; }
  for want in 'fails the same way on the default branch' 'change nothing and push nothing for it, in any repo' \
    'naming the case, the job it failed in and why the change does not explain it' \
    'A flaky case is fixed on a card of its own, never in this card'"'"'s pull request' 'record the answer first' \
    'hand off as `checking` again' 'hand off as `failed`'; do
    case $part in *"$want"*) ;; *) fail "sdlc-pr's part on a failure the change does not explain does not say: $want" ;; esac
  done
  block=$(grep -A6 -F "ocnus task handoff <space> <card ID> <<'EOF'" <<<"$part" | sed 's/^  //')
  grep -qx 'status: needs-human' <<<"$block" || fail "sdlc-pr does not ask about a failure the change does not explain as needs-human"
  grep -qF 'question: <the case> failed in <the job> on <its link>, and the card'"'"'s change does not explain it: <why>.' <<<"$block" ||
    fail "sdlc-pr's question does not name the case, the job and why: $block"
  grep -qx 'options: wait for the check to pass | stop here' <<<"$block" ||
    fail "sdlc-pr's question does not offer to wait for the check to pass or to stop: $block"
  case $section in *'- **It cannot tell.** Ask the human the same way, changing and pushing nothing, saying in the question why'*) ;;
    *) fail "sdlc-pr does not ask the same way when it cannot tell" ;; esac
}

# The pr step waits for the checks before the human is asked to merge: each
# place that pushes, once the pull requests open in section 5, after a change
# asked for in section 6, after a restack with no conflict in section 9, and
# when the human says to wait for a check that failed to pass in section 10,
# records checking, with a summary alone, and asks nothing. A fix for a check,
# back from the review step, goes to section 5's wait too, through section 4.
# The question the skill shows is the one ocnus's watch records once every
# check has passed, with the same options. Where no check runs, the agent
# records what the watch saw, adds the **No whole run:** line to each
# description, then asks for the merge itself, with that question, as the
# watch's message tells it to. The task-build prompt says what checking is.
# Before this change the pr step asked for the merge as soon as its pull
# requests were open.
case_pr_waits_for_the_checks_before_asking_for_the_merge() {
  local skill=$REPO/skills/sdlc-pr/SKILL.md merges=$REPO/cli/lib/merges.sh wait n part want
  wait=$(pr_wait_section)
  grep -qxF 'summary: <the summary of your checking hand-off>' <<<"$wait" ||
    fail "sdlc-pr's wait does not show the merge question ocnus's watch records with the checking summary"
  for n in 6 9 10; do
    part=$(pr_section "$n")
    case $part in *'`checking` again'*) ;; *) fail "sdlc-pr's section $n does not hand off checking again after its push" ;; esac
  done
  case $(pr_section 4) in *'Then section 5 waits for the checks again, on the new commit'*) ;;
    *) fail "sdlc-pr's section 4 does not send a fix for a failed check, back from the review step, to the wait for the checks" ;; esac
  case $wait in
    *'Only the pr step records `checking`, with a `summary` and no other line but its step and its status'*) ;;
    *) fail "sdlc-pr does not say what a checking hand-off holds" ;;
  esac
  # Every checking summary ends with Try it in short form, which ocnus's
  # watch puts on the merge question.
  grep -qE '^summary: .*Try it in short form, as `Try it: ' <<<"$(grep -A1 -xF 'status: checking' <<<"$wait" | sed -n 2p)" ||
    fail "sdlc-pr's checking hand-off does not end its summary with Try it in short form"
  for want in 'Every `checking` summary, here and in sections 6, 9 and 10, ends with Try it in short form, on one line, as the description has it now' \
      '`Try it: nothing to see; <what behaves the same>.`' \
      'so the human sees the walkthrough where they approve the merge'; do
    case $wait in *"$want"*) ;; *) fail "sdlc-pr's wait does not say: $want" ;; esac
  done
  # The question and options are the ones the watch records.
  grep -qxF "question: Merge <the link of each pull request>. ocnus's watch sees the merge on <forge> and records it; tell me here if you want a change instead." <<<"$wait" ||
    fail "sdlc-pr's wait does not show the merge question"
  grep -qF 'question="Merge $(merges_links $urls). ocnus'"'"'s watch sees the merge on $FORGE_NAME and records it; tell me here if you want a change instead."' "$merges" ||
    fail "ocnus's watch does not record the merge question sdlc-pr shows"
  local options='merged | a change you want made | stop here'
  grep -qxF "MERGES_ASK_OPTIONS='$options'" "$merges" || fail "ocnus's watch does not record the options sdlc-pr shows"
  grep -qxF "options: $options" <<<"$wait" || fail "sdlc-pr's wait does not show the options"
  # Where no check runs.
  for want in "\`no check ran on <forge>, seen by ocnus's watch, <its link>\`" '**No whole run:**' \
    'the whole suite was not run on its work' 'ocnus pr view <url> --json' '--body-file <file>'; do
    case $wait in *"$want"*) ;; *) fail "sdlc-pr's wait for a pull request with no check does not say: $want" ;; esac
  done
  grep -qF 'Say in its description that the whole suite was not run on its work, then ask the human to merge, as sdlc-pr says."' "$merges" ||
    fail "ocnus's watch does not send the message for a pull request with no check that sdlc-pr takes"
  grep -qF "no check ran on <forge>, seen by ocnus's watch, <its link>" <<<"$(grep -E '^\| A message from `ocnus-merges` in the tab says no check has run' "$skill")" ||
    fail "sdlc-pr's 'If something goes wrong' has no row for a pull request with no check"
  grep -qE '^- `checking`: only the sdlc-pr skill records it' "$REPO/prompts/task-build.md" ||
    fail "the task-build prompt does not say what checking is"
}
