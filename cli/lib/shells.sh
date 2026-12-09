# `task shells`: the Bash shells a card's agent has running, and ending one
# it left running. Sourced by cli/ocnus.
#
# Claude Code tells hc that its terminal is working for as long as a
# background shell its session started still runs, even once the agent has
# ended its turn, so a card whose agent asked the human can read as working
# for hours (the busy state, in agents.sh). `task close` and `task restart`
# both wait for the turn to end, so they wait as long. `task shells` names
# what holds such a card, and `--end` ends it, so that the Orchestrate chat
# can do both on the human's yes (prompts/orchestrate.md), held to the
# card's own shells.
#
# The card's agent is the one card_seen finds in the tab of the phase the
# card is in (agents.sh), as `task close` picks the session (close_kind, in
# close.sh): the program in the foreground of that tab's terminal, as hc
# says. A Bash shell is a process under it whose arguments hold
# /shell-snapshots/snapshot-, as Claude Code starts each command of its Bash
# tool, as in
#   /bin/zsh -c source ~/.claude/shell-snapshots/snapshot-zsh-1.sh … && eval 'sleep 600' < /dev/null && pwd -P >| …
# and that is not under another such shell. Its command is the word after
# its first ` eval `, as a shell would read it. Each is listed with its pid,
# how long it has run, as ps says, and that command.
#
# Whether the agent's turn has ended is read from the turn hooks (turns.sh):
#   ended      turn_over says so: the turn file says stop, written from that
#              terminal since the card's latest hand-off; or the file says
#              start, written from that terminal, as a session that has
#              started and taken no prompt yet, with no turn going on
#   going on   the turn file says go, written from that terminal: the agent
#              took a prompt or called a tool since its last stop
#   not known  anything else, as a session started without the turn hooks
# `--end <pid>` ends one shell the listing has, and every process under it,
# with TERM, then KILL a few seconds later, checking each one's start so
# that a pid given to another process since is never hit (close_end, in
# close.sh). It ends nothing else: not a pid the listing does not have, and
# nothing while the turn is known to go on, when the shell may be the
# command the agent waits on.

SHELLS_USAGE='usage: ocnus task shells <space> <card> [--json], or: ocnus task shells <space> <card> --end <pid>'
# What a Bash shell of Claude Code's has in its arguments.
SHELLS_MARK=/shell-snapshots/snapshot-

# Every process on the machine, a line each: its pid, its parent's pid, its
# state, how long it has run, when it started and its arguments, in the C
# locale, as close_ps (close.sh) gives the first four but for the time.
shells_ps() { LC_ALL=C ps -A -o pid=,ppid=,stat=,etime=,lstart=,args= 2>/dev/null; }

# awk: read each line of shells_ps into there[pid], kids[ppid] and up[pid],
# as CLOSE_PS_READ reads close_ps's (close.sh), start[pid], when it started,
# its 5 words joined by _ as CLOSE_PS_READ joins them, so that close_left
# reads the same start, age[pid], the seconds it has run, from ps's
# [[dd-]hh:]mm:ss, and args[pid], its arguments. A zombie has ended, so it is
# left out, and so is a line that does not start with two numbers.
SHELLS_PS_READ='
function secs(e,   d, i, n, t, s) {
  d = 0
  if ((i = index(e, "-")) > 0) { d = substr(e, 1, i - 1); e = substr(e, i + 1) }
  n = split(e, t, ":")
  s = 0
  for (i = 1; i <= n; i++) s = s * 60 + t[i]
  return d * 86400 + s
}
!($1 ~ /^[0-9]+$/ && $2 ~ /^[0-9]+$/) || $3 ~ /^Z/ || NF < 9 { next }
{
  line = $0
  for (i = 1; i <= 9; i++) sub(/^[ \t]*[^ \t]+/, "", line)
  sub(/^[ \t]+/, "", line)
  start[$1] = $5 "_" $6 "_" $7 "_" $8 "_" $9
  age[$1] = secs($4); args[$1] = line
  up[$1] = $2; there[$1] = 1; kids[$2] = kids[$2] " " $1
}'

# awk: command(a), the command a Bash shell with the arguments a runs: the
# word after its first ` eval `, its quotes read as a shell reads them, as
# '\''…'\'' or '"'"'…'"'"' inside it. Without one, the arguments as they are.
SHELLS_COMMAND='
function command(a,   i, s, c, j, out) {
  if ((i = index(a, " eval ")) == 0) return a
  s = substr(a, i + 6)
  out = ""
  i = 1
  while (i <= length(s)) {
    c = substr(s, i, 1)
    if (c == "\047") {
      j = index(substr(s, i + 1), "\047")
      if (j == 0) { out = out substr(s, i + 1); break }
      out = out substr(s, i + 1, j - 1)
      i += j + 1
    } else if (c == "\"") {
      i++
      while (i <= length(s) && substr(s, i, 1) != "\"") {
        c = substr(s, i, 1)
        if (c == "\\" && index("\"\\$`", substr(s, i + 1, 1)) > 0) { i++; c = substr(s, i, 1) }
        out = out c
        i++
      }
      i++
    } else if (c == "\\") {
      out = out substr(s, i + 1, 1)
      i += 2
    } else if (c == " " || c == "\t") {
      break
    } else {
      out = out c
      i++
    }
  }
  return out == "" ? a : out
}'

# Print the Bash shells under the process $1, the agent, a line each, its
# values separated by the unit separator: its pid, when it started, as
# CLOSE_PS_READ words it, the seconds it has run and its command, oldest
# first. It prints nothing when ps cannot list the processes.
#   shells_under <the agent's pid>
shells_under() {
  local ps=''
  ps=$(shells_ps) || return 0
  LC_ALL=C awk -v fg="$1" -v mark="$SHELLS_MARK" "$SHELLS_PS_READ$HOST_WALK$SHELLS_COMMAND"'
    END {
      r[1] = fg
      q = walk(1, r)
      for (i = 1; i < q; i++) {
        p = procs[i]
        if (index(args[p], mark) == 0 || index(args[up[p]], mark) > 0) continue
        c = command(args[p])
        gsub(/[\001-\037]/, " ", c)
        printf "%s\037%s\037%s\037%s\n", p, start[p], age[p], c
      }
    }' <<< "$ps" | LC_ALL=C sort -t $'\x1f' -k3,3nr
}

# Print where the turn of the agent in the terminal $4 stands, for the card
# $2 of the space $1 in the phase $3, as one of ended, going on or not known,
# as the head of this file says, $5 being when hc says the terminal's status
# last changed, in milliseconds, or empty. A start written from that
# terminal is ended, since no turn goes on before the session's first
# prompt.
#   shells_turn <space> <card ID, in upper case> <write-up | build> <terminal> [<ms>]
shells_turn() {
  local mark='' at='' term='' file=$TURNS_DIR/$1/$2.$3
  if turn_over "$1" "$2" "$3" "$4" "${5:-}"; then
    printf 'ended\n'
    return 0
  fi
  if [ -f "$file" ]; then
    read -r mark at term 2>/dev/null < "$file" || true
    if [ "$mark" = go ] && [ "$term" = "$4" ]; then
      printf 'going on\n'
      return 0
    fi
    if [ "$mark" = start ] && [ "$term" = "$4" ]; then
      printf 'ended\n'
      return 0
    fi
  fi
  printf 'not known\n'
}

task_shells() {
  local json=0 end='' args=()
  while [ "$#" -gt 0 ]; do
    case $1 in
      --json) json=1 ;;
      --end)
        [ "$#" -ge 2 ] && [ -n "$2" ] || die "$SHELLS_USAGE"
        end=$2
        shift
        ;;
      -*) die "unknown option for task shells: $1. $SHELLS_USAGE" ;;
      *) args+=("$1") ;;
    esac
    shift
  done
  [ "${#args[@]}" -eq 2 ] || die "$SHELLS_USAGE"
  [ -z "$end" ] || [ "$json" = 0 ] || die "$SHELLS_USAGE"
  # Digits alone, spelt out, since a range lets other characters through in
  # some locales.
  case $end in *[!0123456789]*) die "'$end' is not a process ID. $SHELLS_USAGE" ;; esac
  local name=${args[0]} card=${args[1]} dir='' low='' kind='' phase='' step=new out='' ids='' root='' fg='' ms='' turn='' t='' tab=''
  local sep=$'\x1f' rows='' pid start secs cmd items='' n=0 found='' found_cmd=''
  dir=$(space_dir "$name")
  [[ $card =~ $CARD_RE ]] || die "'$card' is not a card ID like ABC-122. $SHELLS_USAGE"
  card=$(printf '%s' "$card" | tr '[:lower:]' '[:upper:]')
  low=$(printf '%s' "$card" | tr '[:upper:]' '[:lower:]')
  command -v jq >/dev/null 2>&1 || die "jq is not installed, so $card's tab could not be found. Nothing was ended."
  have_hc || die "Herdr's hc is not installed, so $card's tab could not be found. Nothing was ended."

  # The tab of the phase the card is in, as `task close` picks it: the
  # task's tab once the work has started, else the one named after the card.
  kind=$(close_kind "$name" "$card")
  phase=$(close_phase "$kind")
  step=new
  [ "$kind" != build ] || step=build
  agents_read "$name" "$dir"
  [ "$AGENTS_ON" = 1 ] ||
    die "neither herdr-core nor the Herdr app could list the tabs of the space for '$name', so $card's tab could not be found. Nothing was ended."
  card_seen "$card" "$low" "$step"
  t=$AGENT_TERMINAL tab=$AGENT_TAB

  # The agent: the program in the terminal's foreground, when it is not the
  # terminal's own shell.
  if [ -n "$t" ] && out=$(hc_cmd get "$t" --json 2>/dev/null) && [ -n "$out" ]; then
    ids=$(printf '%s' "$out" | jq -r '"\(.pid // "") \(.foreground.pid? // "") \(.status_ms | if type == "number" and . >= 0 then floor | tostring else "" end)"' 2>/dev/null) || ids=''
    read -r root fg ms <<< "$ids" || true
  fi
  case $root in '' | *[!0123456789]*) fg='' ;; esac
  case $fg in '' | *[!0123456789]*) fg='' ;; esac
  [ "$fg" != "$root" ] || fg=''
  turn='not known'
  if [ -n "$fg" ]; then
    turn=$(shells_turn "$name" "$card" "$phase" "$t" "$ms")
    rows=$(shells_under "$fg")
  fi
  while IFS=$sep read -r pid start secs cmd; do
    [ -n "$pid" ] || continue
    n=$((n + 1))
    if [ "$pid" = "$end" ]; then found="$pid=$start" found_cmd=$cmd; fi
    took_text "$secs"
    items="$items${items:+,}{\"pid\":$pid,\"seconds\":$secs,\"for\":\"$TOOK\",\"command\":\"$(json_str "$cmd")\"}"
  done <<< "$rows"

  if [ -n "$end" ]; then
    [ -n "$fg" ] || die "no agent of $card's runs in the space for '$name', so it has no shell $end. Nothing was ended."
    [ -n "$found" ] ||
      die "$end is no shell of $card's agent, in $t, so it was not ended. Its shells are those \`ocnus task shells $name $card\` lists. Nothing was ended."
    [ "$turn" != 'going on' ] ||
      die "$card's agent, in $t, is in a turn, which may be waiting on the shell $end, so it was not ended. Nothing was ended."
    say "Ending the shell $end of $card's agent, in $t: $found_cmd"
    close_end '  shell     ' "the shell and what runs under it" "$found" ||
      die "the shell $end, or a process under it, still runs, as said above."
    say "Ended the shell $end of $card's agent"
    return 0
  fi

  if [ "$json" = 1 ]; then
    printf '{"space":"%s","card":"%s","tab":%s,"terminal":%s,"turn":%s,"shells":[%s]}\n' \
      "$(json_str "$name")" "$card" \
      "$(if [ -n "$fg" ]; then printf '"%s"' "$(json_str "$tab")"; else printf null; fi)" \
      "$(if [ -n "$fg" ]; then printf '"%s"' "$(json_str "$t")"; else printf null; fi)" \
      "$(if [ -n "$fg" ]; then printf '"%s"' "$turn"; else printf null; fi)" "$items"
    return 0
  fi
  if [ -z "$fg" ]; then
    if [ -z "$t" ]; then
      say "No tab of $card's is open in the space for '$name', so no agent of its runs, and it has no shell."
    else
      say "No agent of $card's runs in $t, of the tab $tab, so it has no shell."
    fi
    return 0
  fi
  case $turn in
    ended) turn='its turn has ended' ;;
    'going on') turn='its turn goes on' ;;
    *) turn='whether its turn has ended is not known' ;;
  esac
  if [ "$n" = 0 ]; then
    say "$card's agent, in $t of the tab $tab, has no shell running, and $turn."
    return 0
  fi
  say "$card's agent, in $t of the tab $tab, has $n shell$([ "$n" = 1 ] || printf s) running, and $turn:"
  while IFS=$sep read -r pid start secs cmd; do
    [ -n "$pid" ] || continue
    took_text "$secs"
    printf '  %-7s for %-8s %s\n' "$pid" "$TOOK" "$cmd"
  done <<< "$rows"
  [ "$turn" = 'its turn goes on' ] || say "End one with: ocnus task shells $name $card --end <pid>"
}
