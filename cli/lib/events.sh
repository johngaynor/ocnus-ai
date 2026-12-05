# What a card's agents did, step by step: `ocnus task events`. Sourced by
# cli/ocnus.

# The list is read from three places, and nothing is written to any of them:
#   - the card's steps, from the hand-off store through log_view
#     (handoff.sh), so that they cannot disagree with `task log`. A step is
#     each time the card was in it, as `host report --card` has it
#     (host_card, in host.sh), so that the Trace's layers line up: hand-offs
#     of one step in a row, from the hand-off before the first to the last.
#     The step under way is open and runs to now. `new` and `start` have no
#     entry.
#   - the card's sessions, which `task new` and `task build` record as they
#     start its agents (card_sessions, in sessions.sh): when each started,
#     its phase and its session ID.
#   - each session's transcript, <session ID>.jsonl, which Claude Code keeps
#     (session_transcript), read by EVENTS_READ.
# An entry of a write-up session, a line of its transcript, goes in define,
# plan or breakdown, and one of a build session in build, review or pr, of
# the run the session started in: the first of those steps that ends at or
# after the entry's second, else the last. So the command that records a
# hand-off is in the step it ends, the write-up agent's `task start` is
# under breakdown, and nothing a session wrote lands in the other phase's
# steps. A step is recorded when a transcript has an entry in it, and so is
# the step under way once the newest session of its phase has a transcript,
# so that a step that has just started is not taken for one whose agent was
# not recorded. Any other step is not recorded: its events are null, never a
# list with nothing in it.
#
# What makes an event, in the main conversation, a subagent's left out:
#   edit      an Edit or Write call that worked. Calls with no other event
#             between them, in one step, are one event, which names each file
#             once: from the folder the session started in, or by its whole
#             path outside it.
#   test run  a Bash call whose command, with its heredocs' bodies taken out,
#             runs `ocnus tests run`. Its totals are the last line it printed
#             with "<n> passed", and "<n> failed" from that line when it is
#             there: the form of ocnus's own runner, jest, vitest, pytest and
#             cargo. A run whose output went to a file, or that ran in the
#             background, takes them from the first command after it that
#             names the file and printed such a line, up to a test run that
#             writes the file again. With no result, or in the background
#             with neither totals nor Claude Code's notice that it ended, it
#             is running; with no such line it has no totals.
#   commit    a Bash call that worked, runs `git commit` and printed the new
#             commit: git's own "[<branch> <hash>] <subject>" line, or a
#             `git log --oneline` line whose subject is the first line of the
#             message the command gave, or the first such line when it gave
#             none, as `git commit --no-edit` does. One that printed neither
#             is a command.
#   question  an `ocnus task handoff` call that worked and whose block says
#             status: needs-human: its question line.
#   answer    a prompt the human typed: not the first prompt of a transcript,
#             which is ocnus's first message, not one from ocnus's watch,
#             which starts ocnus-merges:, and not brief or /brief.
#   command   any other Bash call: what it was for, as the agent described it
#             when it ran it, or the program it ran when it gave no
#             description.
# Every text is one line of at most EVENTS_TEXT_MAX characters. Of what a
# command printed, only a test run's totals and a commit's hash and subject
# are given, and nothing of a file's contents or a diff is.

EVENTS_USAGE='usage: ocnus task events <space> <card> [--step <step>] [--json]'
# The most characters a text holds. A longer one is cut, and ends with ...
EVENTS_TEXT_MAX=200

# What every jq program here starts with. one makes a text one line of at
# most $max characters: control characters, newlines among them, become
# spaces, and runs of spaces one.
# shellcheck disable=SC2016
EVENTS_DEFS='
def one: gsub("[[:cntrl:]]"; " ") | gsub(" {2,}"; " ") | ltrimstr(" ") | rtrimstr(" ")
  | if length > $max then .[0:$max - 3] + "..." else . end;
'

# The jq that reads one session's transcript, as raw lines on stdin, and
# prints the session as one line of JSON for EVENTS_JOIN: when it started
# and its phase, $at and $phase, read true, entries, the second of each line
# of the main conversation, and events, each with its second, the number of
# its line and of its block in the line, its kind, its text and what its
# kind has (an edit has the one file it changed, which EVENTS_JOIN joins).
# A line that is not whole JSON, such as the one Claude Code is writing, is
# passed over, and so is one with no time. Each line is made small as it is
# read, so that a long transcript is never held whole:
#   nohd      a command with its heredocs' bodies taken out, so that what an
#             agent writes into a file or a hand-off is never taken for a
#             command it ran
#   words     a command's words, without quotes, for finding a file it names
#   targets   the files a command sends its output to, as > or >> name them
#   program   the program a command runs: past assignments and cd
#   asked     a hand-off block's question, when its status is needs-human
#   message   the first line of the message a `git commit` gives, with -m or
#             --message, in quotes or a heredoc
#   result    what a call's result holds: whether it failed, and for a
#             command's, whether it went to the background and the file it
#             writes, its totals, git's line for a commit, and the first
#             `git log --oneline` lines
#   said      what a prompt the human typed says, or null when it is not an
#             answer
# A command's result is read from what Claude Code kept of it: stdout and
# stderr, or for one that failed, its text, which starts with its exit code.
# \u0027 is a single quote.
# shellcheck disable=SC2016
EVENTS_READ='
def stamp: if type == "string" and test("^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}")
  then (try (.[0:19] + "Z" | fromdateiso8601) catch null) else null end;
def text_of: if type == "string" then .
  elif type == "array" then [.[] | objects | select(.type == "text") | .text | strings] | join("\n")
  else "" end;
def plain: gsub("\u001b\\[[0-9;?]*[ -/]*[@-~]"; "");
def bare: gsub("[\"\u0027]"; "");
def nohd:
  reduce (split("\n")[] | rtrimstr("\r")) as $l ({out: [], wait: []};
    if (.wait | length) > 0 then
      (if .wait[0].dash then ($l | sub("^\t+"; "")) else $l end) as $c
      | if $c == .wait[0].word then .wait |= .[1:] else . end
    else
      .out += [$l]
      | .wait = [$l | match("(?<!<)<<(?!<)(-?)[ \t]*\\\\?([\"\u0027]?)([A-Za-z0-9_.-]+)\\2"; "g")
          | {dash: (.captures[0].string == "-"), word: .captures[2].string}]
    end)
  | .out | join("\n");
def words: [splits("[\\s;&|()<>]+") | bare | select(length > 0)];
def targets: [match("(?<![0-9<>&])(?:&|1)?>>?(?!&)[ \t]*(\"[^\"]*\"|\u0027[^\u0027]*\u0027|[^\\s;&|()<>]+)"; "g")
  | .captures[0].string | bare | select(length > 0 and (startswith("/dev/") | not))];
def runs($re): test("(^|[\\s;&|(!{])([^\\s;&|(){}<>]*/)?" + $re + "(\\s|$)");
def program:
  [splits("&&|\\|\\||[;|&\n]")
   | [splits("[\\s()]+") | select(length > 0)]
   | until(length == 0 or (.[0] | test("^([A-Za-z_][A-Za-z0-9_]*=.*|!|\\{|\\}|then|do|else|time)$") | not); .[1:])
   | select(length > 0 and .[0] != "cd" and .[0] != "pushd" and (.[0] | startswith("#") | not))
   | .[0] | bare | sub(".*/"; "") | select(length > 0)]
  | .[0] // "";
def asked:
  [split("\n")[] | rtrimstr("\r")] as $ls
  | if any($ls[]; test("^[ \t]*status:[ \t]*needs-human[ \t]*$"))
    then [$ls[] | capture("^[ \t]*question:[ \t]*(?<q>.*[^ \t])[ \t]*$") | .q] | .[0]
    else null end;
def commit_re: "(^|[\\s;&|(!{])git(\\s+-[Cc]\\s+\\S+|\\s+--?[A-Za-z]\\S*)*\\s+commit(\\s|$)";
def message:
  ([match(commit_re)] | .[0]) as $m
  | if $m == null then null
    else .[$m.offset + $m.length - 1:]
      | ([capture("(?:^|\\s)(?:-[A-Za-z]*m|--message)(?:[ \t]+|=)?(?:\"\\$\\(cat[ \t]+<<-?[ \t]*\\\\?[\"\u0027]?[A-Za-z0-9_.-]+[\"\u0027]?[ \t]*\n(?<hb>[^\n]*)|\u0027(?<sq>[^\u0027]*)\u0027|\"(?<dq>(?:[^\"\\\\]|\\\\.)*)\"|(?<w>[^\\s;&|()<>\"\u0027]+))")] | .[0])
      | if . == null then null
        elif .hb != null then .hb
        elif .sq != null then .sq
        elif .dq != null then .dq | gsub("\\\\(?<c>[\"\\\\$`])"; .c)
        else .w end
      | if . == null then null else split("\n")[0] | one end
    end;
def bash_call:
  (.command | if type == "string" then . else "" end) as $cmd
  | ($cmd | nohd) as $run
  | ($run | test(commit_re)) as $commit
  | {test: ($run | runs("ocnus\\s+tests\\s+run")),
     question: (if $run | runs("ocnus\\s+task\\s+handoff") then $cmd | asked else null end),
     commit: $commit,
     message: (if $commit then $cmd | message else null end),
     desc: (.description | if type == "string" then one else "" end),
     targets: ($run | targets),
     words: ($run | words),
     program: ($run | program)};
def result($t; $b):
  (.content | text_of) as $text
  | (($t | type) == "string" or (($t | type) == "object" and ($t | has("stdout"))) or $t == null) as $shell
  | {k: "result", b: $b, id: .tool_use_id, err: (.is_error == true)}
  + (if $shell | not then {}
     else
       ((if ($t | type) == "object" and ($t.stdout | type) == "string"
         then $t.stdout + "\n" + ($t.stderr | if type == "string" then . else "" end)
         else $text end) | plain | split("\n")) as $out
       | {bg: ((($t | type) == "object" and $t.backgroundTaskId != null)
               or ($text | startswith("Command running in background"))),
          bgfile: (if ($t | type) == "object" and ($t.backgroundOutputPath | type) == "string"
                   then $t.backgroundOutputPath
                   else [$text | capture("Output is being written to: (?<f>\\S+?)\\.?(\\s|$)") | .f] | .[0] end),
          totals: ([$out[] | select(test("[0-9]+ passed"))] | last
                   | if . == null then null
                     else {passed: (capture("(?<n>[0-9]+) passed") | .n | tonumber),
                           failed: ([capture("(?<n>[0-9]+) failed") | .n | tonumber] | .[0])} end),
          git: ([$out[] | capture("^\\[[^\\]]* (?<hash>[0-9a-f]{7,40})\\] (?<subject>.+)$")] | .[0]),
          onelines: [limit(50; $out[] | capture("^(?<hash>[0-9a-f]{7,40}) (?:\\([^)]*\\) )?(?<subject>.+)$"))]}
     end);
def from_assistant:
  (.message | if type == "object" then .content else null end)
  | if type == "array" then to_entries[] else empty end
  | .key as $b | .value | objects
  | select(.type == "tool_use" and (.id | type) == "string")
  | (.input | if type == "object" then . else {} end) as $in
  | if .name == "Bash" then {k: "call", b: $b, id, name: "Bash"} + ($in | bash_call)
    elif .name == "Edit" or .name == "Write" then {k: "call", b: $b, id, name: "Edit", file: ($in.file_path | strings)}
    else empty end;
def from_user:
  (.message | if type == "object" then .content else null end) as $c
  | [$c | if type == "array" then .[] else empty end | objects | select(.type == "tool_result")] as $rs
  | if ($rs | length) > 0 then
      .toolUseResult as $tur
      | $rs | to_entries[] | .key as $b | .value
      | result(if ($rs | length) == 1 then $tur else null end; $b)
    elif .isMeta == true or .isCompactSummary == true then empty
    else
      ($c | text_of) as $text
      | (.origin | if type == "object" then .kind else null end) as $origin
      | if $origin == "task-notification" or ($text | test("^\\s*<task-notification>")) then
          [$text | capture("<tool-use-id>(?<id>[^<]+)</tool-use-id>") | {k: "ended", id}] | .[0] // empty
        else {k: "prompt", human: ($origin == "human"), text: $text} end
    end;
def said:
  (if test("<command-name>") then
     ([capture("<command-name>(?<n>[^<]*)</command-name>") | .n] | .[0] // "")
     + ([capture("<command-args>(?<a>[^<]*)</command-args>") | .a] | .[0] // "" | if length > 0 then " " + . else "" end)
   else . end | one) as $t
  | if $t == "" or ($t | ascii_downcase | . == "brief" or . == "/brief")
       or ($t | startswith("ocnus-merges:")) or ($t | startswith("[Request interrupted"))
       or test("^\\s*<(local-command-|bash-|system-reminder|task-notification)")
    then null else $t end;
[inputs | (try fromjson catch null) | objects
 | select((.type == "user" or .type == "assistant") and .isSidechain != true)
 | (.timestamp | stamp) as $sec | select($sec != null)
 | {sec: $sec, cwd: (.cwd | if type == "string" then . else null end),
    items: [if .type == "assistant" then from_assistant else from_user end]}]
| . as $lines
| (first($lines[] | .cwd | strings) // null) as $cwd
| [range(0; $lines | length) as $i | $lines[$i] | .sec as $sec | .items[] | . + {i: $i, sec: $sec}] as $items
| [$items[] | select(.k == "call" and .name == "Bash")] as $bash
| (reduce range(0; $bash | length) as $x ({}; .[$bash[$x].id] = $x)) as $pos
| (reduce ($items[] | select(.k == "result" and (.id | type) == "string")) as $r ({};
    if has($r.id) then . else .[$r.id] = $r end)) as $res
| (reduce ($items[] | select(.k == "ended")) as $e ({}; .[$e.id] = true)) as $ended
| ([$items[] | select(.k == "prompt")] | if length > 0 then .[0].i else -1 end) as $first
| def set: map({(.): true}) | add // {};
  def later($j; $files):
    reduce range($j + 1; $bash | length) as $x ({done: false, totals: null};
      if .done then .
      else $bash[$x] as $c
        | if $c.test and any($c.targets[]; $files[.] == true) then .done = true
          elif any($c.words[]; $files[.] == true) and $res[$c.id].totals != null
          then {done: true, totals: $res[$c.id].totals}
          else . end
      end)
    | .totals;
  def where: if $cwd != null and startswith($cwd + "/") then .[($cwd | length) + 1:] else . end;
  def commit_of($c; $r):
    (if $r.git != null then $r.git
     elif $c.message != null then first(($r.onelines // [])[] | select((.subject | one) == $c.message)) // null
     else ($r.onelines // [])[0] end)
    | if . == null then null else {hash, subject: (.subject | one)} end;
  [$items[] | {sec, i, b} as $here
   | if .k == "call" and .name == "Edit" then
       select(($res[.id] // {err: true}).err | not) | $here + {kind: "edit", file: (.file | where)}
     elif .k == "call" then
       . as $c | $res[$c.id] as $r
       | if $c.test then
           (if $r == null then {totals: null, running: true}
            elif $r.bg == true then
              later($pos[$c.id]; $c.targets + [$r.bgfile // empty] | set) as $totals
              | {totals: $totals, running: ($totals == null and $ended[$c.id] != true)}
            elif $r.totals != null then {totals: $r.totals, running: false}
            elif ($c.targets | length) > 0 then {totals: later($pos[$c.id]; $c.targets | set), running: false}
            else {totals: null, running: false} end) as $how
           | $here + {kind: "test run",
               text: (if $how.totals != null
                      then "Ran the tests: \($how.totals.passed) passed"
                        + (if $how.totals.failed != null then ", \($how.totals.failed) failed" else "" end)
                      elif $how.running then "Running the tests"
                      else "Ran the tests, no totals" end),
               passed: $how.totals.passed, failed: $how.totals.failed, running: $how.running}
         elif $c.question != null and $r != null and ($r.err | not) then
           $here + {kind: "question", text: ("Asked you: " + $c.question | one)}
         elif $c.commit and $r != null and ($r.err | not) and commit_of($c; $r) != null then
           commit_of($c; $r) as $m
           | $here + {kind: "commit", text: ("Committed \($m.hash) \"\($m.subject)\"" | one),
               hash: $m.hash, subject: $m.subject}
         else
           $here + {kind: "command",
             text: (if $c.desc != "" then $c.desc
                    elif $c.program != "" then "Ran " + $c.program | one
                    else "Ran a command" end)}
         end
     elif .k == "prompt" and .human and .i != $first then
       (.text | said) as $t | select($t != null) | $here + {kind: "answer", text: ("You said: " + $t | one)}
     else empty end] as $events
| {at: $at, phase: $phase, read: true, entries: ([$lines[].sec] | unique), events: $events}
'

# The jq that puts each session's events under the card's steps and prints
# the list as one line of JSON: $base is the card's steps and when each of
# its runs began, from events_base, and stdin each session as EVENTS_READ
# prints it, oldest first, or as one whose transcript was not read, with
# read false. $only, when it is not empty, is the one step to list, and
# $writeup and $building the steps of each phase. Edits made one after
# another in one step are joined here, into one event that names each file
# once.
# shellcheck disable=SC2016
EVENTS_JOIN='
($writeup | split(" ")) as $w
| ($building | split(" ")) as $bl
| def phase_of($s): if ($w | index([$s])) != null then "write-up" elif ($bl | index([$s])) != null then "build" else null end;
  def run_of($t): [$base.news[] | select(. <= $t)] | length;
  def join_edits:
    reduce .[] as $e ([];
      if $e.kind == "edit" and length > 0 and .[length - 1].kind == "edit" and .[length - 1].n == $e.n
      then .[length - 1].files |= (if index([$e.file]) == null then . + [$e.file] else . end)
      else . + [if $e.kind == "edit" then $e + {files: [$e.file]} else $e end] end);
  def shape:
    {at: (.sec | todate), clock: (.sec | strflocaltime("%H:%M")), kind,
     text: (if .kind != "edit" then .text
            elif (.files | length) == 1 then "Edited 1 file: " + .files[0] | one
            else "Edited \(.files | length) files: " + (.files | join(", ")) | one end)}
    + (if .kind == "edit" then {files, count: (.files | length)}
       elif .kind == "test run" then {passed, failed, running}
       elif .kind == "commit" then {hash, subject}
       else {} end);
  [to_entries[] | .key as $k | .value | objects
   | . + {k: $k, run: run_of(.at | try fromdateiso8601 catch 0)}] as $sessions
| [$sessions[] | . as $s
   | [$base.steps[] | select(.run == $s.run and phase_of(.step) == $s.phase)] as $c
   | def place($t): if ($c | length) == 0 then null
       else first(($c[] | select(.e >= $t) | .n), $c[-1].n) end;
     {run, phase, read,
      hit: [(.entries // [])[] | place(.) | select(. != null)],
      events: ([(.events // [])[] | . + {n: place(.sec), k: $s.k} | select(.n != null)] | join_edits)}] as $placed
| ([$placed[].hit[] | tostring] | map({(.): true}) | add // {}) as $hit
| {space: $space, card: $card,
   steps: [$base.steps[] | select($only == "" or .step == $only) | . as $st
     | ($hit[$st.n | tostring] == true
        or ($st.open and ([$placed[] | select(.run == $st.run and .phase == phase_of($st.step))] | last | .read) == true)) as $rec
     | {run, step, start: (.s | todate), end: (.e | todate), open, recorded: $rec,
        events: (if $rec then [$placed[].events[] | select(.n == $st.n)] | sort_by([.sec, .k, .i, .b]) | map(shape)
                 else null end)}]}
'

# The jq that prints the list in words: the card, then each step with its
# start, then a line an event with its time, its kind and its text, or not
# recorded. $rows is how many hand-offs the card has, and $only the step
# asked for.
# shellcheck disable=SC2016
EVENTS_WORDS='
if (.steps | length) == 0 then
  if $rows == 0 then "No hand-offs recorded for \(.card) in \u0027\(.space)\u0027."
  elif $only != "" then "\(.card) in \u0027\(.space)\u0027 has not been in \($only)."
  else "\(.card) in \u0027\(.space)\u0027 has not been in a step yet." end
else
  "\(.card) in \u0027\(.space)\u0027",
  (.steps[]
   | "\(.step + "          " | .[0:10]) \(.start)\(if .open then ", under way" else "" end)",
     (if .events == null then "  not recorded"
      elif (.events | length) == 0 then "  nothing to list"
      else .events[] | "  \(.clock)  \(.kind + "         " | .[0:9]) \(.text)" end))
end
'

# ocnus task events <space> <card> [--step <step>] [--json]: list what the
# card's agents did, step by step, oldest first, in words or, with --json,
# as one line for programs. --step lists one step alone, each time the card
# was in it. It only reads.
task_events() {
  local json=0 only='' asked=0 args=()
  while [ "$#" -gt 0 ]; do
    case $1 in
      --json) json=1 ;;
      --step)
        [ "$asked" = 0 ] || die "--step is given once: $EVENTS_USAGE"
        [ "$#" -ge 2 ] && case $2 in --*) false ;; *) true ;; esac ||
          die "--step takes the step to list, one of $HOST_WRITE_UP_STEPS $HOST_BUILD_STEPS: $EVENTS_USAGE"
        asked=1 only=$2
        shift
        ;;
      -*) die "$EVENTS_USAGE" ;;
      *) args+=("$1") ;;
    esac
    shift
  done
  set -- ${args[@]+"${args[@]}"}
  local name=${1:-} card=${2:-}
  [ -n "$name" ] || die "$EVENTS_USAGE"
  space_named "$name" || die "there is no ocnus space called '$name'. See: ocnus space ls"
  [ "$#" -le 2 ] || die "$EVENTS_USAGE"
  card=$(handoff_card "$name" "$card" events) || exit 1
  [ "$asked" = 0 ] || in_list "$only" "$HOST_WRITE_UP_STEPS $HOST_BUILD_STEPS" ||
    die "'$only' is not a step an agent runs. Ask for one of: $HOST_WRITE_UP_STEPS $HOST_BUILD_STEPS"
  have_sqlite || die "$SQLITE is not installed, so no hand-offs have been recorded on this machine."
  command -v jq >/dev/null 2>&1 ||
    die "jq is not installed, so the transcripts of the card's agents cannot be read. Install it, then run this again."

  local base rows sessions out
  base=$(events_base "$name" "$card") && [ -n "$base" ] ||
    die "could not read the hand-offs in $STORE. It may not be ocnus's store."
  rows=$(jq -r '.rows' <<< "$base") || die "could not read the hand-offs in $STORE. It may not be ocnus's store."
  sessions=''
  [ "$rows" = 0 ] || sessions=$(events_sessions "$name" "$card" "$only") ||
    die "could not read the hand-offs in $STORE. It may not be ocnus's store."
  out=$(printf '%s' "$sessions" | jq -s -c --argjson base "$base" --arg only "$only" --arg space "$name" \
    --arg card "$card" --arg writeup "$HOST_WRITE_UP_STEPS" --arg building "$HOST_BUILD_STEPS" \
    --argjson max "$EVENTS_TEXT_MAX" "$EVENTS_DEFS$EVENTS_JOIN") && [ -n "$out" ] ||
    die "could not put what $card's agents did under its steps."
  if [ "$json" = 1 ]; then
    printf '%s\n' "$out"
  else
    jq -r --argjson rows "$rows" --arg only "$only" "$EVENTS_WORDS" <<< "$out"
  fi
}

# Print the card's steps for EVENTS_JOIN, as one line of JSON: rows, how
# many hand-offs it has; news, the second of each `new` row, which begins a
# run; and steps, each with its number n, its run, the step, the seconds it
# started and ended, s and e, and whether it is open. With no store it has
# none. The steps are worked out as host_card works them out, from the same
# view, so that a step here is the step there: the start step is no step,
# so neither is the question ocnus's watch asks about a card it could not
# start, nor the human's answer to it.
#   events_base <space> <card>
events_base() {
  local now
  if [ ! -e "$STORE" ]; then
    printf '{"rows":0,"news":[],"steps":[]}\n'
    return 0
  fi
  now=$(date +%s)
  store "$STORE" "$(log_view "$1" "$2"),
    flagged(id, run, step, kind, status, next, after, t, prev_t, first) as (
      select id, run, step, kind, status, next, after,
        cast(strftime('%s', at) as integer), cast(strftime('%s', prev_at) as integer),
        case when lag(step) over (order by id) is step then 0 else 1 end
      from shown),
    grouped(id, run, step, kind, status, next, after, t, prev_t, g) as (
      select id, run, step, kind, status, next, after, t, prev_t,
        sum(first) over (order by id rows between unbounded preceding and current row)
      from flagged),
    spans(g, first_id, last_id) as (
      select g, min(id), max(id) from grouped where kind != 'start' and step != 'start' group by g),
    latest(run, step, t, under) as (
      select run, step, t, case when step = 'start' and status <> 'done' then null
        when status in ('answered', 'needs-human') then step
        when status = 'done' and coalesce(next, '') not in ('', 'start', 'setup', 'merged') then next end
      from grouped where after is null),
    ended(o, run, step, s, e, open) as (
      select sp.g, l.run, l.step, coalesce(f.prev_t, f.t), l.t, l.after is null and l.step is u.under
      from spans sp join grouped f on f.id = sp.first_id join grouped l on l.id = sp.last_id left join latest u on 1
      union all
      select (select max(g) from grouped) + 1, run, under, t, t, 1 from latest
      where under is not null and under is not step),
    steps(n, run, step, s, e, open) as (
      select row_number() over (order by o), run, step, s, case when open then max($now, e) else e end, open from ended)
    select json_object('rows', (select count(*) from shown),
      'news', json((select json_group_array(cast(strftime('%s', at) as integer)) from shown where step = 'new')),
      'steps', json((select json_group_array(json(entry)) from (
        select json_object('n', n, 'run', run, 'step', step, 's', s, 'e', e,
          'open', json(case when open then 'true' else 'false' end)) as entry
        from steps order by n))));"
}

# Print each of the card's sessions, oldest first, as a line of JSON for
# EVENTS_JOIN: what EVENTS_READ makes of its transcript, or, for one with no
# session ID, as an agent in another harness has, or whose transcript Claude
# Code no longer keeps or that could not be read, when it started and its
# phase, with read false. A session recorded twice is read once. With a step
# asked for, only the sessions of that step's phase are read. It fails only
# when the store cannot be read.
#   events_sessions <space> <card> [<step>]
events_sessions() {
  local rows at phase harness session file one want='' seen=' '
  if [ -n "${3:-}" ]; then
    want=build
    ! in_list "$3" "$HOST_WRITE_UP_STEPS" || want=write-up
  fi
  rows=$(card_sessions "$1" "$2") || return 1
  while IFS=$SESSION_SEP read -r at phase harness session; do
    [ -n "$at" ] || continue
    [ -z "$want" ] || [ "$phase" = "$want" ] || continue
    one=''
    if [ -n "$session" ] && file=$(session_transcript "$session"); then
      case $seen in
        *" $session "*) one="{\"at\":\"$(json_str "$at")\",\"phase\":\"$(json_str "$phase")\",\"read\":true}" ;;
        *)
          seen="$seen$session "
          one=$(jq -R -n -c --arg at "$at" --arg phase "$phase" --argjson max "$EVENTS_TEXT_MAX" \
            "$EVENTS_DEFS$EVENTS_READ" < "$file" 2>/dev/null) || one=''
          ;;
      esac
    fi
    [ -n "$one" ] || one="{\"at\":\"$(json_str "$at")\",\"phase\":\"$(json_str "$phase")\",\"read\":false}"
    printf '%s\n' "$one"
  done <<< "$rows"
}
