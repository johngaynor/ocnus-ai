---
name: gotchas
description: The traps that fix commits paid for in ocnus's bash, git, jq, Linear and hc code, each with what goes wrong, what to do instead and the commit that paid for it. Use this whenever you write or change code or tests under cli/ or test/ in the ocnus repo, and when a commit fixes a bug that one of these traps, or one like them, caused.
paths:
  - cli/**
  - test/**
---

# Gotchas in ocnus's shell code

The CLI in `cli/` and the tests in `test/` are bash, run under `set -euo pipefail`.
They run on macOS's `/bin/bash`, which is bash 3.2, and on every newer bash, such as the bash 5 of CI's Linux machine.
Each trap below is a bug that reached `main` or CI, because the code worked where it was written and failed somewhere else.
Each says what goes wrong, what to do instead, and the commit that paid for it, which `git show <commit>` shows whole.

## Bash

- **A character range in a pattern, such as `[a-z]`, lets other characters through in some locales.**
  What a range holds depends on the locale's collation: in some, `[a-z]` takes uppercase letters too, and in a few, shell punctuation, so a check meant to keep a name safe let them through to a line typed into a tab.
  Spell out every allowed character, as `valid_group` in `cli/lib/task.sh` does with `*[!abcdefghijklmnopqrstuvwxyz0123456789-]*`.
  (85bc7c4)

- **A `local` declared without a value is unset under bash 5, so `set -u` stops on it.**
  Bash 3.2 reads such a `local` as empty, so the code and its tests pass on a Mac, and the same code stops with "unbound variable" on bash 5, as `task log` did on a machine with no store yet.
  Give a `local` a value whenever it may be read before it is set, as in `local view=''`.
  (d33cbbb)

- **A signal whose trap calls `exit` ends the shell part-way through an EXIT trap's clean-up.**
  With `trap clean_up EXIT` and `trap 'exit 0' TERM`, a TERM that comes while the clean-up runs a command is trapped once that command ends, and its `exit` ends the shell there, so the rest of the clean-up never runs.
  It fails only now and then, when the signal comes just as the shell ends: `task hold`'s hook, sent a TERM while it removed its question, left the emptied folders of questions behind, and `case_asks_lists_a_permission_prompt` failed on CI in some runs and passed in the others.
  Ignore the signals as the clean-up's first act, as `hold_done` in `cli/lib/asks.sh` does with `trap '' HUP INT TERM`.
  `case_hold_tidies_its_folders_when_stopped_as_it_ends` in `test/asks.sh` forces that timing with a stand-in for `rm` that sends the hook a TERM.
  (afe5a2f)

- **A top-level name that two files of `cli/lib` each set is one variable, which holds whichever was set last.**
  Every file of `cli/lib/` is sourced into one shell, so a name one file sets, as it loads or in a function, is the same variable as that name in every other file.
  `HANDOVER_GROUP` was the Handover label group in `cli/lib/linear.sh` and the list of the cards a handover takes together in `cli/lib/handover.sh`.
  `task_handover` filled the list before it called `handover_label_off`, which then looked for the before build label in a group named for a card, found none, and left the label on in Linear with no note.
  Before you add a top-level name, `git grep -nw` it in `cli/`, and give it a word that says what it is for in its own file, as `HANDOVER_LABEL_GROUP` in `cli/lib/linear.sh` does.
  (97fbb5b)

- **Bash 3.2 has no `declare -A`, `mapfile` or `${x,,}`, and stops on `"${arr[@]}"` of an empty array under `set -u`.**
  These are the bash 3.2 rules of `.claude/profiles/ocnus-reviewer.md`, the reviewer's profile.
  Code that uses them passes on bash 5 and fails on a Mac's `/bin/bash`.
  Keep pairs in indexed arrays side by side, as `cli/lib/brainstorm.sh` keeps `BS_IDS` and `BS_TERMS`, read lines with `while IFS= read -r`, lower a word with `tr '[:upper:]' '[:lower:]'`, and write an array that may be empty as `${arr[@]+"${arr[@]}"}`, as `cli/lib/task.sh` does.

- **`grep -q` cuts the pipe that feeds it, and `pipefail` then fails the command.**
  `grep -q` stops reading at its first match, so the command writing into the pipe, such as `printf`, is killed as it writes the rest, and under `pipefail` the whole pipe fails though the line was there.
  It fails only now and then, when the writer is still writing as grep exits: 12 of 2000 runs of one test case did.
  Even a few lines are cut, since bash writes a builtin's output a line at a time: a 4-line answer was cut 3 times in 3000 runs.
  An awk that exits before the end of its input does the same (aa9fbff), and so does `head`.
  Give such a command its text from a here-string, as in `grep -q x <<< "$text"`, or from a file, never from a pipe.
  `test/gotchas.sh` fails on each pipe into `grep -q` in the shell code, naming its file and line.
  (c66ac07, fce0697, 66255e0, fc4bfb9, 4613ae2, 32fe825)

## Git

- **A push runs the repo's pre-push hook, a push to a ref of ocnus's own too.**
  A repo's pre-push hook, such as one that runs its tests or lint, runs for every push and every delete, whatever the ref, so it refused the build hand-off's push of the task's commits to `refs/ocnus/wip/<branch>` while the build step's work was part-done and its tests failed, with only a note, and a take then made the task without them.
  Give each push and delete of a ref of ocnus's own `--no-verify`, as `wip_push` and `wip_drop` in `cli/lib/handover.sh` do, but never a push of a branch the human's pull request comes from, which the hook is there for.
  But do what such a hook does that the push needs: Git LFS's pre-push hook is how the objects of the commits pushed reach its server, so `wip_push` uploads them first, with `git lfs push`, in `wip_lfs`.
  `failing_pre_push`, in `test/helpers/git.sh`, gives a case's repo a hook that refuses every push.
  (30e424c, 297d28d)

## jq

- **jq 1.6's `-e` exits 0 on an empty file.**
  jq 1.6, which Debian 12 and Ubuntu 22.04 ship, prints nothing for an empty file and exits 0 even with `-e`, so a check on its exit code takes an empty file for a yes.
  Read the answer from what jq prints, and count only a single `true`, as `trust_recorded` in `cli/lib/trust.sh` does: `[ "$(jq … "$file" 2>/dev/null)" = true ]`.
  That also takes a file holding two JSON values where there should be one for a no.
  (ce1734d)

## Linear

- **Linear joins the fields of one item of an `or` filter with `or` too.**
  A question that names cards by their team and number in one item, as `{or: [{team: {key: {eq: "ABC"}}, number: {in: [1, 2]}}]}`, gets every card of the team, and every card of another team with one of the numbers, so with its `first:` it gets the team's newest cards, not the ones it names.
  It works while the cards named are among the newest, as they are in a small team: `stack_needs` read a slice outside its team's newest 20 as blocked by nothing, the watch's holder read, `holder_read_many`, read a card another machine holds as held by no machine, and the question for the cards that wait in a team with a map got open cards it did not name.
  Give each team's key and numbers an `and` of their own inside the `or`, as `{or: [{and: [{team: {key: {eq: "ABC"}}}, {number: {in: [1, 2]}}]}]}`, which `CARDS_NAMED_DEF` in `cli/lib/linear.sh` builds from card IDs for each question that names cards.
  `linear_reads_filters`, in `test/helpers/linear.sh`, has the stand-in for Linear read a question's `$filter` as Linear does, and `judged_cards` gives the cards it answered with.
  (64e940d)

- **Linear leaves archived cards and their relations out of a list unless that list asks for them.**
  A list such as `issues`, `relations` or `inverseRelations` gives no archived card or relation without `includeArchived: true`, and archiving a card archives its relations with it, at both ends.
  So a question that works on an open card finds nothing once the card is archived: with archiving on, the chain asked for a merged card after the merge had archived it, found no card and started nothing, and a canceled blocker that was archived held nothing.
  Give `includeArchived: true` to each list that may hold an archived card or relation, the card's own list and each list of relations, as `BLOCKS_QUERY` in `cli/lib/linear-waiting.sh` does, and to every other list of the same cards, so that two commands do not disagree, as `task start` and `task ls` did, and as `stack_needs` and `task ls` did on a slice whose needed slice was archived.
  A card in Linear's trash has been deleted, and is archived too, so such a list gives it back: ask for `trashed` on each card it returns and leave out one that is, as `CHAIN_DEFS`' `live` does.
  `linear_hides_archived`, in `test/helpers/linear.sh`, has the stand-in for Linear leave them out as Linear does, `archived_in` marks what is archived, and `trashed_in` what is in the trash.
  (9890f84, 42e6e29, b432196)

- **Linear refuses a question that costs more than 10,000 points.**
  Linear counts a question's cost before it answers: 0.1 a field, 1 an object, and a list's contents once for each item its `first:` asks for, or 50 times when it gives none, however few the list holds.
  Over 10,000, it refuses the question with "Query too complex", whatever the answer would have been: `linear new` asked for a team with no `first:`, which cost about 17,600 points, and no card could be made.
  Give each list in a question a `first:` no bigger than the answer needs, as `teams(first: 1, …)` does for a team by its key.
  `question_cost`, in `test/shared/linear.sh`, counts what a sent question costs, as in `sent_body 1 | question_cost`.
  It checks only some of the questions in `cli/lib`: those of `linear new`, in `test/linear-new.sh`, and of `linear place`, in `test/linear-slices.sh`.
  So a question added or changed in `cli/lib` gets a test case that checks its cost the same way.
  (ae81dcb, 4788730)

## hc

- **hc holds a send back while the human has a draft in the chat's input.**
  `hc send` waits as long as a minute after the human's last key before it types, so code that waits for the send in the foreground waits that long, and what it sends lands after the draft.
  Never wait on an `hc send` in the foreground where time matters.
  Send it in the background, give it a time limit, and stop a send still held back once it is no longer wanted, as `brainstorm_close` in `cli/lib/brainstorm.sh` does with `brainstorm_send_exit`.
  A command held back so is typed after whatever the human sends, so an `/exit` sent to an agent at the end of its turn would end the session that took their answer: `end_agent` in `cli/lib/close.sh` looks at the agent every second while hc holds it, and stops it once the agent starts a turn, for the close that parks a card.
  (aa9fbff, f911e74, f380bd6)

- **hc marks text sent from an agent's terminal as a message from that terminal.**
  hc names the sender of `hc send` by `HC_TERMINAL_ID`, so text sent from a terminal that runs an agent, such as a Brainstorm chat's, reaches a Claude Code session as `<hc from="t6">/exit</hc>`, which it takes for words.
  `task close` run from a chat never ended the session it closed: the agent answered that it could not end its own session, and the close waited 30 seconds for nothing.
  It works from a plain herdr-core terminal, as the close that `task start` starts runs, so it passes until an agent runs it.
  `task answer` run from an Orchestrate chat, or from a shell tab, gave the agent the human's answer as another terminal's message, not as typed in its tab.
  Send text that has to arrive as typed, such as `/exit`, a line typed into a tab's shell or the human's answer, with `hc_send_command` in `cli/lib/common.sh`, which drops `HC_TERMINAL_ID`, and keep `hc_cmd send` for a message in words from ocnus itself.
  (ef9df1b, 8b40605)

- **hc reads text that starts with a dash as its options.**
  `hc send <terminal> <text>` takes a text that starts with `-` for options: it refuses `- fix the test` as an option it does not know, and takes `--help` for its own, printing its help, typing nothing and exiting 0.
  `task tell` refused a message written as a list, and said that a message of `--help` was typed though nothing was, and `task answer` refused an answer written as a list.
  It passes while the words are plain, and the hc stand-in in `test/helpers/herdr.sh` reads no options, so no case saw it.
  Send the human's own words after `--`, as `task_tell` in `cli/lib/tell.sh` and `answer_send` in `cli/lib/asks.sh` do with `hc_send_command "$t" -- <words>`, and a case checks that the `--` is there, as `case_task_tell_types_the_words_as_typed` in `test/task-tell.sh` does.
  (67bb8c0)

- **hc says a Claude Code agent is working for as long as a background shell its session started still runs.**
  Claude Code reports working to hc until that shell ends, even once the agent has ended its turn, so code that waits on hc for the turn to end waits as long as the shell runs, which may be for ever.
  The close that parks a card waited with `hc wait` on an agent that had asked the human and ended its turn: LAB-448 read as working for over two hours, and was never parked.
  ocnus's watch on the merges left a merged card alone the same way, while it read the agent as working.
  Tell that the turn has ended from the turn hooks instead, as `close_doing` in `cli/lib/close.sh` does with `turn_over` from `cli/lib/turns.sh`, which reads the stop that Claude Code's Stop hook wrote after the card's latest hand-off.
  Read a card's tab with `card_seen` in `cli/lib/agents.sh`, which does so while the card waits on its agent's question or on the pull request below.
  `hc send`'s `started` is true then too, and while Claude Code's "Background work is running" exit dialog is up, so `task restart` read an agent that took `/exit` as the command as one that took it as a message, and started no fresh session.
  Tell a turn begun on a send from a `go` its hooks wrote since it was sent, in place of the line the file held before, from the subagent hooks' turn file where there is one, as `close_went` and `close_prompts` in `cli/lib/close.sh` do, and answer that dialog only by its text on the screen, as `close_confirm_exit` there does.
  (eabaad5, 0635178, d7027a0, c2c0fc2)

- **hc takes a terminal's name of 32 characters at most.**
  `hc run --name` refuses a longer name, or one with other characters than a-z, 0-9, `-`, `_` and `.`, so a name built from a card's ID or a space's name works for a short one and fails for a long one, and what it was to start never starts.
  Build a name that fits whatever goes into it: after an id of bounded length, as `start_close` in `cli/lib/close.sh` names the close that parks a card after its question, or cut to fit and ended with a checksum, as `brainstorm_name` in `cli/lib/brainstorm.sh` does.
  The hc stand-in in `test/helpers/herdr.sh` refuses such a name as hc does, so a case that starts one fails.
  (ed79baf)

## Tests

- **A date from `date -u`, given to a command that reads a local day, is a day that has not started yet for hours each night west of UTC.**
  `task digest` and `task report` read a day in local time, so between midnight UTC and local midnight west of UTC, UTC's date is tomorrow there, and the command refuses it.
  `case_pickup_of_a_slice_picks_up_the_whole_stack` gave `task digest` the date from `date -u`: it passed on CI's runner, whose clock is in UTC, and on a Mac in UTC−5 by day, and failed there each evening from 7pm, with "'2026-12-10' has not started yet".
  Give such a command the local date, `date +%Y-%m-%d`, and have the case set a zone of its own, so that it runs the same at any hour: that case sets `TZ=ZZZ+24`, a day behind UTC, and reads the day again under `TZ=ZZZ-24`, a day ahead, as `noon_zone` in `test/usage.sh` sets a zone of its own.
  (decbf9d)

- **A line a stand-in logs in two writes lets another call's line in between them.**
  `{ printf '[%s]' "$@"; printf '\n'; } >> log` writes the arguments, then the newline, so when the code under test runs the stand-in from several processes at once, one call's arguments can land between another's and its newline.
  It fails only now and then: `/api/card` in `web/server.mjs` runs three commands side by side, and `case_web_server_reads_the_cards_and_a_card` failed on CI with `[task][events][shop][ABC-3][--json][linear][read][ABC-3][--json]` on one line.
  Build the line first and write it in one write, as `stub_ocnus_for_web` in `test/web.sh` does with `printf -v args '[%s]' "$@"`, then `printf '%s\n' "$args" >> log`.
  (8900195)

- **A stand-in a command starts with `&` may not have run yet when the command prints its next line.**
  A case that waits for what the command prints, then reads what the stand-in logged, reads it before the stand-in has written anything, on a machine slower than the one the case was written on.
  `ocnus web` starts `tailscale serve` with `&` just before it prints its address, so `case_web_says_tailscale_is_not_installed` found no serve line in `tailscale-calls.log` on CI in some runs, and the line was there by the time the failure was printed.
  Wait, with a time limit, for what the stand-in writes itself, as `tailscale_serving` in `test/web.sh` waits for the serve line and `serve.pid`.
  (8900195)

- **A stand-in `sleep` that returns at once lets what a case means to fall seconds apart fall in one second.**
  `stub_sleep` makes every `sleep` on the case's PATH return at once, a `sleep 1` in a background shell of another stand-in too, so what that shell was to write a second later is written at once, and on a fast machine in the same second as what came before it.
  A turn file's stop written in the second of the stop before it is the same line, which `turn_moved` in `cli/lib/turns.sh` reads as no turn at all, so `case_handover_tell_agent_waits_on_an_agent_that_reports_no_status` passed on a Mac and failed now and then on CI's runner, the handover seeing neither go nor stop.
  Have the `sleep` stand-in write what is to come later at the call it stands for, stamped with the second that wait would end in, as `agent_turns go-stop` in `test/task-handover.sh` does, and hold the clock with `clock_held` there, so that the case runs with the fast machine's timing every time.
  (e6e0274)

- **A stand-in that logs a call before it counts it lets a case act between the two, and the next call is counted as the one before it.**
  `stub_linear` in `test/helpers/linear.sh` logs each call to `curl-calls.log` first, then writes its number to `$TMP/linear/count`, and only then holds back the answer `linear_waits_at` names for that number.
  `case_a_question_killed_as_it_waits_leaves_no_lock` in `test/linear-limit.sh` killed `task ls` once `curl_count` saw its call, so on CI's runner the kill could land before the count, and the next `task ls` was counted as the first call and held back 30 seconds, as the first was: the case passed on a Mac and failed on CI.
  Wait for what the stand-in writes last before the case acts, as that case and `case_an_answer_asked_before_a_change_is_not_kept` wait for `$TMP/linear/count` to read 1.
  (00bd00a2)

- **`mktemp` with no template ignores `$TMPDIR` on a Mac, so a case that looks in `$TMPDIR` for a file a command left sees nothing there.**
  macOS's `mktemp` makes its file in the user's own temp folder under `/var/folders`, whatever `$TMPDIR` holds, while Linux's makes it in `$TMPDIR`.
  `linear_post` saved Linear's headers in a `mktemp` file, which a Ctrl-C while curl waited left behind: `case_ctrl_c_stops_status_and_leaves_the_terminal_usable` in `test/progress.sh` passed on a Mac and failed on CI's runner, finding it in the case's `$TMPDIR`.
  Give `mktemp` a template in `$TMPDIR`, as `linear_post` does with `"${TMPDIR:-/tmp}/ocnus-linear.XXXXXX"`, so that a case sees the file on every machine, and remove it in an EXIT trap where a signal may end the shell first.
  (035aa60)

- **Removing a stand-in from `$TMP/bin` leaves a real command of that name in `/usr/bin` or `/bin` on the case's PATH.**
  A case's PATH is `$TMP/bin:/usr/bin:/bin`, so `rm -f "$TMP/bin/gh"` means that gh is not installed only on a machine with no `gh` there.
  On a Mac, `gh` is in `/opt/homebrew/bin`, off that PATH, so `case_pr_check_says_what_to_run_when_github_cannot_be_asked` passed there.
  CI's `ubuntu-latest` runner has a real, signed-out `gh` in `/usr/bin`, so `pr check` found it and said gh was not signed in, the test job failed, and no merge build was published.
  A stand-in removed for a tool the runner does not ship yet, as `glab` is today, passes only until it does.
  Hide the command with `hide_cmd` from `test/helpers/tools.sh`, which leaves it off the PATH even when it is in `/usr/bin` or `/bin`, and put the PATH back to `$TMP/bin:/usr/bin:/bin` before a stand-in of that name comes back, as that case in `test/pr.sh` does.
  (21a5a3c)

- **`stat -f` gives a format on a Mac and the file system's status on Linux, so a file's mode read with it is right on one alone.**
  macOS's `stat -f %Lp <file>` prints the file's mode, but GNU `stat` takes `-f` for the file system and `%Lp` for a file, so it prints the file system's status and fails, and a `|| stat -c %a` after it only adds the mode to that.
  `case_tests_host_add_makes_copies_names_and_prints` read the key's mode so: it passed on a Mac, and failed on CI's runner, saying a key of mode 600 was not.
  Read a file's mode with perl, one of the real tools the tests use, as that case in `test/tests-away.sh` does with `perl -e 'printf "%o\n", (stat $ARGV[0])[2] & 07777' <file>`.
  (1cfe409a)

## Adding a trap

A commit that fixes a bug caused by a trap of this kind adds the trap here, with its commit: a bug in code that works on one bash, jq, locale or machine and fails on another, or that `pipefail`, Linear's cap or hc turns into a failure.
A commit cannot name its own hash, so the line goes in the next commit on the same branch, naming the fix commit's short hash, which the pull request's merge commit keeps on `main`.
Check the hash with `git cat-file -e <hash>^{commit}` before you write it.
A trap already here gets the new commit beside its own.
A new trap goes under the heading of its tool, or a new heading when none fits, as an item of its own between blank lines, at its sorted place by its bold lead, in lower case and without backticks.
Its lead says the trap in one sentence, and the sentences after it, each on a line of its own, say what goes wrong, what to do instead, and then the commit in parentheses.
`case_gotchas_skill_names_each_trap_and_its_commit` in `test/skills-profiles.sh` checks that each trap and its commit are here, so a new trap gets its words and its hash added there too.
