# Tests for `task take`: taking into a card's task's worktrees the merge
# ocnus's watch had GitHub make to bring a pull request up to date, so that
# the agent's next push goes through without a force (cli/lib/behind.sh).
# Sourced by test/run.sh.

# What the task areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/task.sh"

# ABC-1's task on api, as behind_demo makes it, with its agent at work in
# the task's tab, as when sdlc-pr runs `task take`, and the card's .update
# file noting that the watch had GitHub bring acme/api#7 up to date while
# its head was the worktree's HEAD, which TAKE_HEAD holds.
TAKE_HEAD=''
take_demo() {
  behind_demo
  core_terminals abc-1-x:t1
  hc_term t1 working
  TAKE_HEAD=$(git -C "$T/abc-1-x/api" rev-parse HEAD)
  mkdir -p "$HOME/.config/ocnus/merges/demo"
  printf 'made %s api %s\n' "$API_PR" "$TAKE_HEAD" > "$(take_note)"
}
# The card's .update file.
take_note() { printf '%s' "$HOME/.config/ocnus/merges/demo/ABC-1.update"; }
# Run `task take demo ABC-1`, leaving what it said in TAKE_OUT and its exit
# code in TAKE_CODE.
take() {
  TAKE_CODE=0
  TAKE_OUT=$("$E" task take demo ABC-1 2>&1) || TAKE_CODE=$?
}

# The worktree takes the merge GitHub made, though the agent is at work in
# the tab: its HEAD becomes GitHub's head, and the line leaves the note.
# Before this change, only the watch took it, and only while the agent was
# not at work.
case_task_take_takes_the_watchs_update() {
  take_demo
  local wt=$T/abc-1-x/api
  elsewhere_merge api feat/abc-1-x
  take
  [ "$TAKE_CODE" = 0 ] || fail "exited $TAKE_CODE: $TAKE_OUT"
  [ "$(git -C "$wt" rev-parse HEAD)" = "$(origin_at api feat/abc-1-x)" ] ||
    fail "the worktree is not at GitHub's merge: $TAKE_OUT"
  [ ! -e "$(take_note)" ] || fail "kept the note once the worktree took the merge: $(cat "$(take_note)")"
  case $TAKE_OUT in
    *"the worktree $wt took GitHub's merge into acme/api#7"*"so a push from them goes through without a force"*) ;;
    *) fail "did not say what it took: $TAKE_OUT" ;;
  esac
}

# A merge GitHub has not made yet, as straight after the watch asked for it,
# is waited for: here GitHub makes it while the take has paused once, and
# the take takes it after its second pause.
case_task_take_waits_for_an_update_not_made_yet() {
  take_demo
  local wt=$T/abc-1-x/api
  cat > "$TMP/bin/sleep" <<EOF
#!/usr/bin/env bash
echo "\$*" >> "$TMP/sleep-calls.log"
[ "\$(grep -c '' "$TMP/sleep-calls.log")" = 2 ] || exit 0
d=$TMP/forge-merge
rm -rf "\$d"
git clone -q "$HOME/Dev/api.origin.git" "\$d" &&
  git -C "\$d" checkout -q feat/abc-1-x &&
  git -C "\$d" merge -q --no-ff -m "Merge branch 'main' into feat/abc-1-x" origin/main >/dev/null &&
  git -C "\$d" push -q origin feat/abc-1-x 2>/dev/null
EOF
  chmod +x "$TMP/bin/sleep"
  take
  [ "$TAKE_CODE" = 0 ] || fail "exited $TAKE_CODE: $TAKE_OUT"
  [ "$(sleeps)" = '1 1' ] || fail "did not wait for GitHub's merge as expected, sleeping: $(sleeps)"
  [ "$(git -C "$wt" rev-parse HEAD)" != "$TAKE_HEAD" ] &&
    [ "$(git -C "$wt" rev-parse HEAD)" = "$(origin_at api feat/abc-1-x)" ] ||
    fail "the worktree is not at the merge GitHub made while it waited: $TAKE_OUT"
}

# With nothing noted, or nothing the worktree lacks, it says so, and leaves
# the worktree as it was.
case_task_take_says_there_is_nothing_to_take() {
  behind_demo
  local wt=$T/abc-1-x/api head
  head=$(git -C "$wt" rev-parse HEAD)
  take
  [ "$TAKE_CODE" = 0 ] || fail "exited $TAKE_CODE: $TAKE_OUT"
  case $TAKE_OUT in
    "Nothing to take: ABC-1's worktrees hold every commit ocnus's watch had GitHub make.") ;;
    *) fail "did not say there was nothing to take: $TAKE_OUT" ;;
  esac
  [ "$(git -C "$wt" rev-parse HEAD)" = "$head" ] || fail "moved the worktree with nothing to take"
  # A merge the worktree holds already.
  mkdir -p "$HOME/.config/ocnus/merges/demo"
  printf 'made %s api %s\n' "$API_PR" "$head" > "$(take_note)"
  elsewhere_merge api feat/abc-1-x
  git -C "$wt" pull -q --ff-only origin feat/abc-1-x 2>/dev/null || fail "could not take the merge by hand"
  head=$(git -C "$wt" rev-parse HEAD)
  take
  [ "$TAKE_CODE" = 0 ] || fail "with the merge held, exited $TAKE_CODE: $TAKE_OUT"
  case $TAKE_OUT in
    *'Nothing to take'*) ;;
    *) fail "with the merge held, did not say there was nothing to take: $TAKE_OUT" ;;
  esac
  [ "$(git -C "$wt" rev-parse HEAD)" = "$head" ] || fail "moved a worktree that held the merge"
  [ ! -e "$(take_note)" ] || fail "kept the note of a merge the worktree holds: $(cat "$(take_note)")"
  # A merge GitHub never made, though the watch asked: the take waits for it,
  # then exits zero, as a push from the worktree goes through without it, and
  # keeps the note for a later take, in case GitHub makes it after all.
  stub_sleep
  printf 'made %s api %s\n' "$API_PR" "$head" > "$(take_note)"
  take
  [ "$TAKE_CODE" = 0 ] || fail "with a merge GitHub never made, exited $TAKE_CODE: $TAKE_OUT"
  case $TAKE_OUT in
    *"GitHub has not made its merge into acme/api#7 yet"*'Nothing to take'*) ;;
    *) fail "with a merge GitHub never made, did not say there was nothing to take: $TAKE_OUT" ;;
  esac
  [ -n "$(sleeps)" ] || fail "did not wait for the merge GitHub had not made"
  grep -q "^made $API_PR api $head\$" "$(take_note)" 2>/dev/null ||
    fail "dropped the note of a merge GitHub may still make: $(cat "$(take_note)" 2>/dev/null)"
  [ "$(git -C "$wt" rev-parse HEAD)" = "$head" ] || fail "moved the worktree with no merge made"
}

# A worktree with changes that are not committed is left as it was, and the
# take stops, saying why and that a push may be refused, keeping the note
# for a take once they are committed.
case_task_take_stops_for_a_worktree_with_changes() {
  take_demo
  local wt=$T/abc-1-x/api
  elsewhere_merge api feat/abc-1-x
  printf 'not yet\n' >> "$wt/orders.csv"
  take
  [ "$TAKE_CODE" != 0 ] || fail "exited zero with changes not committed: $TAKE_OUT"
  case $TAKE_OUT in
    *"it has no changes that are not committed"*"a push from them may be refused"*) ;;
    *) fail "did not say why it stopped: $TAKE_OUT" ;;
  esac
  [ "$(git -C "$wt" rev-parse HEAD)" = "$TAKE_HEAD" ] || fail "moved a worktree with changes not committed"
  grep -q 'not yet' "$wt/orders.csv" || fail "lost the change not committed"
  [ -s "$(take_note)" ] || fail "dropped the note of the merge it did not take"
  # Once the change is committed, it takes the merge, with that commit on top.
  git -C "$wt" -c user.name=t -c user.email=t@t commit -q -am 'not yet' || fail "could not commit the change"
  take
  [ "$TAKE_CODE" = 0 ] || fail "with the change committed, exited $TAKE_CODE: $TAKE_OUT"
  [ "$(git -C "$wt" rev-parse HEAD^)" = "$(origin_at api feat/abc-1-x)" ] ||
    fail "the committed change is not on top of GitHub's merge: $TAKE_OUT"
}

# A commit of the agent's that conflicts with GitHub's merge stops the take,
# which keeps the note, so that running it again stops the same way rather
# than saying there is nothing to take; once the agent has settled it, by
# taking GitHub's merge in itself, the take goes through and drops the note,
# and a plain push goes through. Before this change, the first take dropped
# the note, and the second said there was nothing to take while the push
# was still refused.
case_task_take_takes_up_again_after_a_conflict() {
  take_demo
  local wt=$T/abc-1-x/api d=$TMP/elsewhere out
  rm -rf "$d"
  git clone -q "$HOME/Dev/api.origin.git" "$d"
  printf 'main\n' > "$d/clash.txt"
  git -C "$d" add clash.txt
  git -C "$d" commit -q -m 'clash on main'
  git -C "$d" push -q origin main 2>/dev/null || fail "could not land clash.txt on main"
  elsewhere_merge api feat/abc-1-x
  printf 'mine\n' > "$wt/clash.txt"
  git -C "$wt" add clash.txt
  git -C "$wt" commit -q -m 'clash of mine'
  local n
  for n in 1 2; do
    take
    [ "$TAKE_CODE" != 0 ] || fail "take $n exited zero with a commit that conflicts: $TAKE_OUT"
    case $TAKE_OUT in
      *'conflicts in clash.txt'*'a push from them may be refused'*) ;;
      *) fail "take $n did not say why it stopped: $TAKE_OUT" ;;
    esac
    [ "$(git -C "$wt" log -1 --format=%s)" = 'clash of mine' ] || fail "take $n moved the worktree"
    [ -s "$(take_note)" ] || fail "take $n dropped the note of the merge it did not take"
  done
  git -C "$wt" merge -q -X ours -m 'settled' origin/feat/abc-1-x >/dev/null 2>&1 || fail "could not settle the conflict"
  take
  [ "$TAKE_CODE" = 0 ] || fail "once settled, exited $TAKE_CODE: $TAKE_OUT"
  [ ! -e "$(take_note)" ] || fail "kept the note once settled: $(cat "$(take_note)")"
  out=$(git -C "$wt" push -q 2>&1) || fail "a plain git push once settled failed: $out"
}

# After an update the worktree had not taken, a commit on top of the old
# head is refused by a plain git push; once `task take` has run, the same
# plain push goes through, with no force.
case_task_take_lets_a_plain_push_through() {
  take_demo
  local wt=$T/abc-1-x/api out
  elsewhere_merge api feat/abc-1-x
  commit_in "$wt" mine.txt
  out=$(git -C "$wt" push -q 2>&1) && fail "a push from a worktree without GitHub's merge went through: $out"
  take
  [ "$TAKE_CODE" = 0 ] || fail "exited $TAKE_CODE: $TAKE_OUT"
  out=$(git -C "$wt" push -q 2>&1) || fail "a plain git push after the take failed: $out"
  [ "$(origin_at api feat/abc-1-x)" = "$(git -C "$wt" rev-parse HEAD)" ] || fail "the push did not reach origin"
  [ "$(git -C "$wt" log -1 --format=%s)" = 'add mine.txt' ] || fail "the agent's commit is not the newest"
}
