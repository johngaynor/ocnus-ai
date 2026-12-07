# uninstall: take ocnus out of the tools on this machine and keep its data,
# so that `ocnus install` brings everything back. Sourced by cli/ocnus.
#
# It undoes what install does (cmd_install, in commands.sh), a step each,
# each next to the code it undoes: the launchd agent (merges_unload) and
# ocnus's watch on the merges (merges_stop), in merges.sh; the host
# recorder (host_stop, in host.sh), which leaves recording on; the links
# into this ocnus (unlink_all, in links.sh); the dev profiles it wrote
# (remove_review_profiles, in settings.sh); and Herdr's panels, which go
# once Herdr reads its layout again (refresh_herdr leave, in links.sh).
# $ENT_HOME, with the spaces, their tasks, the settings, the keys and what
# ocnus recorded, is left as it is.
#
# Before it removes anything, it refuses while agents run in ocnus's tabs,
# since the skills and profiles would go from under them, then says what it
# will remove and asks.

UNINSTALL_USAGE='usage: ocnus uninstall [--yes]'

# Whether herdr-core runs: up or down, as uninstall_agents found it. While it
# is down no agent runs, and nothing asks it anything more, since an hc
# command starts herdr-core when it does not run.
UNINSTALL_CORE=down
UNINSTALL_RUNNING=''

# The agents that run in ocnus's tabs, into UNINSTALL_RUNNING, a line each,
# as "  <space>: <tab> (<what it is doing>)", or nothing when none runs, and
# whether herdr-core runs, into UNINSTALL_CORE. It looks at every live
# terminal in herdr-core that is labelled ocnus.space, as a card's agent's
# is, or ocnus.brainstorm, as a Brainstorm chat's is, and at every
# ocnus-close-* terminal, a `task close` that waits for an agent's turn to
# end (start_close, in close.sh), which has no labels. Each is asked what it
# runs (terminal_doing, in close.sh), and anything but none counts as running,
# unknown with it. The watch on the merges and the recorder have neither
# label nor such a name, so they never count. With hc not installed, or
# herdr-core not running, no agent can run. It changes nothing, and stops,
# saying why, when it cannot tell.
uninstall_agents() {
  local out addr name got space tab doing sep=$'\037' nl=$'\n'
  UNINSTALL_CORE=down UNINSTALL_RUNNING=''
  have_hc || return 0
  hc_cmd server status --json >/dev/null 2>&1 || return 0
  UNINSTALL_CORE=up
  command -v jq >/dev/null 2>&1 ||
    die "jq is not installed, and whether agents run in ocnus's tabs is read with it from herdr-core, which runs. Nothing was removed. Install jq, or stop herdr-core with: hc server stop, then run this again."
  out=$(hc_cmd ls --json 2>/dev/null) && out=$(printf '%s' "$out" | jq -r '.terminals[]?
      | select((.state // "live") == "live") | select(.address | type == "string")
      | [.address, (.name // "" | strings)] | join("\u001f")' 2>/dev/null) ||
    die "herdr-core could not list its terminals, so whether agents run in ocnus's tabs is not known. Nothing was removed. Run this again."
  while IFS=$sep read -r addr name; do
    [ -n "$addr" ] || continue
    # A terminal hc cannot answer for has ended since it was listed.
    got=$(hc_cmd get "$addr" --json 2>/dev/null) && [ -n "$got" ] || continue
    got=$(printf '%s' "$got" | jq -r '.labels | objects
      | [(.["ocnus.space"] // .["ocnus.brainstorm"] // "" | strings), (.["ocnus.tab"] // "" | strings)]
      | join("\u001f")' 2>/dev/null) || got=''
    IFS=$sep read -r space tab <<< "$got"
    if [ -n "$space" ]; then
      [ "$space" != "$BRAINSTORM_DASHBOARD" ] || space='the Dashboard'
    else
      case $name in ocnus-close-*) ;; *) continue ;; esac
      space='herdr-core' tab="$name, a task close waiting for an agent's turn to end"
    fi
    doing=$(terminal_doing "$addr")
    [ "$doing" != none ] || continue
    UNINSTALL_RUNNING="$UNINSTALL_RUNNING${UNINSTALL_RUNNING:+$nl}  $space: ${tab:-$addr} ($doing)"
  done <<< "$out"
}

# What uninstall removes and what it keeps, printed before it asks.
uninstall_summary() {
  local dst any=0
  say "ocnus uninstall takes ocnus out of the tools on this machine, and keeps its data."
  say "It removes:"
  while IFS= read -r dst; do
    say "  link     $(label "$dst")"
    any=1
  done < <(our_links)
  while IFS= read -r dst; do
    say "  profile  $(label "$dst"), a dev profile ocnus wrote"
    any=1
  done < <(our_review_profiles)
  if [ -e "$MERGES_PLIST" ] || [ -L "$MERGES_PLIST" ]; then
    say "  launchd  $MERGES_PLIST, the launchd agent that wakes ocnus's watch on the merges, booted out first"
    any=1
  fi
  [ "$any" = 1 ] || say "  nothing: no link, dev profile or launchd agent of this ocnus is left"
  [ "$UNINSTALL_CORE" != up ] ||
    say "  stops    $MERGES_TERMINAL and $HOST_TERMINAL in herdr-core, ocnus's watch on the merges and the host recorder, while they run"
  say "It keeps:"
  say "  $ENT_HOME, with the spaces and their tasks, the settings, the keys and what ocnus recorded"
}

# Ask before anything is removed, reading one line from stdin, so that
# `echo y | ocnus uninstall` answers it too. y or yes goes on; anything
# else, or no answer at all, removes nothing and exits 1.
uninstall_ask() {
  local answer=''
  printf 'Remove them? [y/N] '
  IFS= read -r answer || true
  # A terminal echoes the answer and its newline; a pipe does not.
  [ -t 0 ] || say ''
  answer=$(printf '%s' "$answer" | tr -d '[:space:]' | tr '[:upper:]' '[:lower:]')
  case $answer in y | yes) return 0 ;; esac
  die "nothing was removed. To remove them without the question, run: ocnus uninstall --yes"
}

# uninstall [--yes]: the agents check, which changes nothing; what goes and
# what stays, and the question, which --yes skips; then the unhook.
cmd_uninstall() {
  local yes=0 a again was
  for a in "$@"; do
    case $a in
      --yes) yes=1 ;;
      *) die "unknown option for uninstall: $a. It takes --yes." ;;
    esac
  done

  uninstall_agents
  [ -z "$UNINSTALL_RUNNING" ] || die "agents still run in ocnus's tabs, so nothing was removed:
$UNINSTALL_RUNNING
Close those tabs first, then run this again."

  uninstall_summary
  [ "$yes" = 1 ] || uninstall_ask

  # launchd first, so that it cannot wake the watch again once it stops.
  say "Booting out the launchd agent that wakes ocnus's watch on the merges"
  merges_unload
  if [ "$UNINSTALL_CORE" = up ]; then
    say "Stopping ocnus's watch on the merges and the host recorder"
    # Each is told to stop whether or not it is live, in case it has just
    # started, and said as stopped only when it was live.
    was=running
    merges_live || was=''
    if ! merges_stop; then note "  problem  $MERGES_TERMINAL did not stop. Stop it with: hc kill $MERGES_TERMINAL"
    elif [ -n "$was" ]; then say "  stopped  $MERGES_TERMINAL"
    else say "  $MERGES_TERMINAL was not running"
    fi
    was=running
    host_recording || was=''
    if ! host_stop; then note "  problem  $HOST_TERMINAL did not stop. Stop it with: hc kill $HOST_TERMINAL"
    elif [ -n "$was" ]; then say "  stopped  $HOST_TERMINAL"
    else say "  $HOST_TERMINAL was not running"
    fi
  fi
  say "Removing the links into $REPO"
  unlink_all
  say "Removing the dev profiles ocnus wrote"
  remove_review_profiles
  # Before Herdr's first run there is no app to refresh.
  if herdr_opened; then
    say "Refreshing Herdr"
    refresh_herdr leave
  fi

  # On a clone the PATH link is gone, so the clone's own copy brings it back.
  again='ocnus install'
  ! is_clone || again="$REPO/cli/ocnus install"
  say "Done. ocnus is out of the tools on this machine, and $ENT_HOME is kept. To bring everything back, run: $again"
}
