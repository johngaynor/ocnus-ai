# Auto merge: a setting for each space with which ocnus's watch on the
# merges merges a card's pull requests itself once their checks pass, in
# place of waiting for the human to merge them. Sourced by cli/ocnus.
#
# The setting is the space's automerge file, holding on, which `ocnus space
# automerge <name> on` writes and `off` removes. A space with no such file,
# or with anything else in it, has auto merge off, as a space that has never
# set it does. It is kept for each space, as its Linear teams are
# (space.sh), since whether CI can be trusted belongs to the repos, and it
# goes with the space's folder.
#
# With it on, a pass of the watch (merges.sh) that sees every pull request
# of a card open and ready to merge (merges_saw) merges them (automerge_card)
# with `task answer`'s merge (merge_open, in asks.sh): one more call asks the
# forge what the merge of each needs, and each is merged by the method the
# forge's merge button would use for the human, and only at the commit whose
# checks it saw. auto adds what the human's merge does not ask: at least one
# check on the newest commit of each, every one passed, and each going into
# its repo's default branch. A stacked slice waits too while the merge of the
# slice below is not recorded (stack_waits_on, in stack.sh), so that a stack
# merges from the bottom up, and so does a card whose agent is at work in
# its tab, as the record of a merge does. Nothing is forced past what
# protects the branch, and no auto-merge is turned on on the forge.
#
# Each pull request the watch merged is named in merges/<space>/<card>.auto,
# a line each, until the card no longer waits (merges_tidy). The next pass
# records the merge as it does any (merge_record), as merged by ocnus when
# that file names every pull request it records.
#
# This file defines functions and sets variables alone as it loads.

AUTOMERGE_USAGE='usage: ocnus space automerge <name> [on|off|--json]'

# Whether auto merge is on in the space whose folder is given: the first line
# of its automerge file is on, with any blanks around it. A file that cannot
# be read is off.
#   automerge_on <the space's folder>
automerge_on() {
  local line=''
  [ -f "$1/automerge" ] || return 1
  { IFS= read -r line || [ -n "$line" ]; } < "$1/automerge" 2>/dev/null || return 1
  line=${line#"${line%%[![:space:]]*}"}
  line=${line%"${line##*[![:space:]]}"}
  [ "$line" = on ]
}

# ocnus space automerge <name> [on|off|--json]: say whether auto merge is on
# in the space, or turn it on or off there. --json says it as one line for
# programs: the space, whether it is on, and the file it is kept in. Every
# word is checked, and the space too, before anything is written.
space_automerge() {
  local name=${1:-} dir file
  [ "$#" -le 2 ] || die "$AUTOMERGE_USAGE"
  case ${2:-} in
    '' | on | off | --json) ;;
    *) die "'$2' is not on, off or --json. $AUTOMERGE_USAGE" ;;
  esac
  dir=$(space_dir "$name")
  file=$dir/automerge
  case ${2:-} in
    on)
      { printf 'on\n' > "$file.new.$$" && mv -f "$file.new.$$" "$file"; } 2>/dev/null || {
        rm -f "$file.new.$$" 2>/dev/null || true
        die "could not write $file, so auto merge is as it was in '$name'."
      }
      automerge_say "$name" on
      ;;
    off)
      rm -f "$file" 2>/dev/null || die "could not remove $file, so auto merge is still on in '$name'."
      automerge_say "$name" off
      ;;
    --json)
      local on=false
      ! automerge_on "$dir" || on=true
      printf '{"space":"%s","automerge":%s,"file":"%s"}\n' "$(json_str "$name")" "$on" "$(json_str "$file")"
      ;;
    *)
      if automerge_on "$dir"; then automerge_say "$name" on; else automerge_say "$name" off; fi
      ;;
  esac
}

# What auto merge does in a space, on or off, and how to turn it the other
# way.
#   automerge_say <space> <on|off>
automerge_say() {
  if [ "$2" = on ]; then
    say "Auto merge is on in '$1': once every $FORGE_PULL of a card here is open, has at least one check on its newest commit, every one passed, and $FORGE_NAME would merge it as it stands, ocnus's watch merges them and finishes the task."
    say "Turn it off with: ocnus space automerge $1 off"
  else
    say "Auto merge is off in '$1': you merge each card's ${FORGE_PULL}s, and ocnus's watch records the merge."
    say "Turn it on with: ocnus space automerge $1 on"
  fi
}

# The human's answer that the watch records once every pull request of a card
# that it merged itself has merged, in place of merges_answer's.
#   automerge_answer
automerge_answer() { printf 'merged by ocnus on %s once its checks passed' "$FORGE_NAME"; }

# The file in which the watch names each pull request of a card that it
# merged, a line each.
#   auto_file <space> <card ID, in upper case>
auto_file() { printf '%s/merges/%s/%s.auto' "$ENT_HOME" "$1" "$2"; }

# Whether the watch merged every pull request given itself, as the card's
# .auto file names them. It fails when it names none of them, or only some,
# as when the human merged one.
#   automerge_merged <space> <card ID, in upper case> <each URL, a space between>
automerge_merged() {
  local f url
  f=$(auto_file "$1" "$2")
  [ -f "$f" ] && [ -n "$3" ] || return 1
  for url in $3; do
    grep -qxF -- "$url" "$f" 2>/dev/null || return 1
  done
}

# The watch's merge of a card that the pass saw ready to merge, every pull
# request of it open, mergeable and its checks passed, in merges_check. Where
# the card's space has auto merge on, it merges them with merge_open, with
# auto, and names each it merged in the card's .auto file. It merges nothing
# while the card is a stacked slice whose slice below's merge is not recorded
# (stack_waits_on), nor while an agent is at work in the task's tab, or what
# runs there is not known, as card_seen reads it: only while it is closed,
# none, idle or done. What stood in the way of a merge is said, and the next
# pass tries again. It records nothing: the next pass records the merge.
#   automerge_card <space> <the space's folder> <card ID, in upper case> <a folder for its merge>
automerge_card() {
  local space=$1 dir=$2 card=$3 scratch=$4 below low tdir work f kept='' url
  automerge_on "$dir" || return 0
  if below=$(stack_waits_on "$space" "$card" 2>/dev/null); then
    say "$card in '$space': its ${FORGE_PULL}s are ready, but auto merge waits until the merge of $below, the slice below, is recorded"
    return 0
  fi
  [ "$AGENTS_ON" = 1 ] || return 0
  low=$(printf '%s' "$card" | tr '[:upper:]' '[:lower:]')
  card_seen "$card" "$low" pr
  case $AGENT_SEEN in
    closed | none | idle | done) ;;
    *)
      say "$card in '$space': its ${FORGE_PULL}s are ready, but its agent is at work, so auto merge waits for a later pass"
      return 0
      ;;
  esac
  tdir=$(task_folder "$dir" "$card" 2>/dev/null) || return 0
  task_worktrees "$dir" "$tdir" "$card" || return 0
  # A folder of its own, so that the pass's own files are left as they are.
  work=$scratch/auto
  rm -rf "$work" && mkdir "$work" || return 0
  if merge_open "$space" "$card" "$work" auto; then
    say "$card in '$space': auto merge is on, and every $FORGE_PULL's checks passed, so ocnus merged them. The next pass records the merge."
  else
    case $MERGE_HOW in
      refused) say "$card in '$space': auto merge is on, but nothing was merged, since not every $FORGE_PULL can be merged by it:$MERGE_WHY" ;;
      failed) say "$card in '$space': auto merge is on, but $MERGE_WHY${MERGE_DONE:+. Merged before it:$MERGE_DONE}" ;;
    esac
  fi
  [ -n "$MERGE_DONE" ] || return 0
  f=$(auto_file "$space" "$card")
  [ ! -f "$f" ] || kept=$(cat "$f" 2>/dev/null) || kept=''
  for url in $MERGE_DONE; do
    grep -qxF -- "$url" <<< "$kept" || kept=${kept:+$kept$'\n'}$url
  done
  merges_write "$space/$card.auto" "$kept"
}
