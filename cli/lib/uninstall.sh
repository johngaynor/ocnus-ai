# uninstall: take ocnus out of the tools on this machine and keep its data,
# so that `ocnus install` brings everything back but starting the web page
# at login, which `ocnus web login on` turns on again, as uninstall says
# when it turned it off. Sourced by cli/ocnus.
#
# It undoes what install does (cmd_install, in commands.sh), a step each,
# each next to the code it undoes: the launchd agent (merges_unload) and
# ocnus's watch on the merges (merges_stop), in merges.sh; the host
# recorder (host_stop, in host.sh), which leaves recording on; the links
# into this ocnus (unlink_all, in links.sh); the dev profiles it wrote
# (remove_review_profiles, in settings.sh); and Herdr's panels, which go
# once Herdr reads its layout again (refresh_herdr leave, in links.sh).
# It also boots out the launchd agent that `ocnus web login on` writes to
# start the web page at login (web_at_login_unload, in web-login.sh), and
# leaves a page that serves as it is.
# $ENT_HOME, with the spaces, their tasks, the settings, the keys and what
# ocnus recorded, is left as it is.
#
# With --purge it goes on, once that is done: it removes each task's
# worktree with `git worktree remove`, as `task finish` does, keeping its
# branch, then deletes $ENT_HOME whole, and on an npm install it ends by
# uninstalling the package. A clone is left as it is. With --transcripts
# too, it removes Claude Code's transcripts of the sessions started under
# $ENT_HOME, ocnus's tasks and Brainstorm chats, before $ENT_HOME, and
# leaves every other folder's.
#
# Before it removes anything, it refuses while agents run in ocnus's tabs,
# since the skills and profiles would go from under them, which --force
# never skips. With --purge it also refuses while a task's worktree has
# changes that are not committed, unless --force is given, and for a
# $ENT_HOME it must not delete. Then it says what it will remove and asks.

UNINSTALL_USAGE='usage: ocnus uninstall [--yes], or ocnus uninstall --purge [--transcripts] [--force] [--yes]'
UNINSTALL_OPTIONS='It takes --yes and --purge, and --force and --transcripts with --purge.'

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

# The task worktrees that --purge removes, in three lists in the same order:
# each worktree's path, its repo, and the branch it is on. A worktree is a
# folder holding a .git file, and no link, in a task's folder,
# <folder>/<space>/tasks/<task>/, as `task finish` finds them
# (task_finish, in finish.sh). Each space's task folders are the ones
# task_folders gives with no card and its real rule (finish.sh): every
# folder in tasks/ that is not a link. Every such folder under $ENT_HOME
# is looked at, not only $SPACES, since deleting $ENT_HOME deletes them
# all, and git has to remove each one for its repo to stop listing it. No
# folder on the way may be a link, since one leads out of what is deleted.
# The repo is empty when git cannot read the worktree, or its repo has no
# record of it, and the branch is empty when it is detached, as a
# researched card's research task's is.
UNINSTALL_WTS=() UNINSTALL_REPOS=() UNINSTALL_BRANCHES=()
uninstall_worktrees() {
  local space tdir f repo record
  UNINSTALL_WTS=() UNINSTALL_REPOS=() UNINSTALL_BRANCHES=()
  for space in "$ENT_HOME"/*/*; do
    [ -d "$space/tasks" ] && [ ! -L "$space" ] && [ ! -L "${space%/*}" ] && [ ! -L "$space/tasks" ] || continue
    task_folders "$space" '' real
    for tdir in ${TASK_FOLDERS[@]+"${TASK_FOLDERS[@]}"}; do
      for f in "$tdir"/* "$tdir"/.[!.]* "$tdir"/..?*; do
        [ -f "$f/.git" ] && [ ! -L "$f" ] || continue
        repo='' record=''
        if repo=$(worktree_repo "$f"); then
          record=$(worktree_record "$repo" "$(cd -P "$f" && pwd)") || record=''
        fi
        [ -n "$record" ] || repo=''
        UNINSTALL_WTS+=("$f") UNINSTALL_REPOS+=("$repo")
        UNINSTALL_BRANCHES+=("$(printf '%s\n' "$record" | sed -n 's|^branch refs/heads/||p')")
      done
    done
  done
}

# The task worktrees with changes that are not committed, staged, unstaged
# or untracked, as `task finish` counts them, into UNINSTALL_DIRTY: each
# worktree's path, then its files, as git status lists them (listed, in
# finish.sh). Ignored files do not count. A worktree git cannot read counts,
# since what it holds is not known. It changes nothing.
UNINSTALL_DIRTY=''
uninstall_dirty() {
  local i=0 wt out nl=$'\n'
  UNINSTALL_DIRTY=''
  for wt in ${UNINSTALL_WTS[@]+"${UNINSTALL_WTS[@]}"}; do
    out=''
    if [ -z "${UNINSTALL_REPOS[$i]}" ]; then
      out="git cannot read it as a worktree of its repo, so whether it has changes is not known"
    elif ! out=$(git -C "$wt" status --porcelain --untracked-files=all 2>&1); then
      out="git status failed, so whether it has changes is not known:$nl$out"
    fi
    i=$((i + 1))
    [ -n "$out" ] || continue
    UNINSTALL_DIRTY="$UNINSTALL_DIRTY  $wt$nl$(printf '%s\n' "$out" | listed)$nl"
  done
}

# Whether the path $1 is the folder $2 or under it. An empty $2 holds none.
uninstall_under() {
  [ -n "$2" ] || return 1
  case $1 in "$2" | "$2"/*) return 0 ;; esac
  return 1
}

# Claude Code's transcripts that --transcripts removes, into UNINSTALL_TX: a
# folder under $TRANSCRIPTS, whole, or a session's transcript, <id>.jsonl,
# and UNINSTALL_TX_FOLDERS, how many of them are folders. Claude Code keeps a
# folder for each folder a session started in, named by its path with each
# character that is not a letter or a digit as -, so a folder of ocnus's is
# one whose name starts as $ENT_HOME's does, or as its real path's does,
# since a space's folder and the Dashboard's are given by their real paths
# (space_dir, dashboard_dir). Names can be the same for two paths, as for
# ~/.config/ocnus/x and ~/.config/ocnus-x, so the cwd each transcript
# records first decides whose it is: one that is $ENT_HOME, or its real
# path, or is under it, is ocnus's. A folder goes whole, with the subagents'
# folders in it, when it holds a transcript of ocnus's and none of another
# folder's. When it holds both, only ocnus's go, each with its <id>/ folder.
# A transcript that records no cwd stays, as does a link. It changes
# nothing, and stops, saying why, when jq is not there to read them.
UNINSTALL_TX=() UNINSTALL_TX_FOLDERS=0


uninstall_transcript_folders() {
  local real='' root enc d f cwd ours=() theirs seen=$'\n' nl=$'\n'
  UNINSTALL_TX=() UNINSTALL_TX_FOLDERS=0
  [ -d "$TRANSCRIPTS" ] || return 0
  real=$(cd -P "$ENT_HOME" 2>/dev/null && pwd) || real=''
  [ "$real" != "$ENT_HOME" ] || real=''
  for root in "$ENT_HOME" ${real:+"$real"}; do
    enc=$(printf '%s' "$root" | LC_ALL=C tr -c 'A-Za-z0-9' '-')
    for d in "$TRANSCRIPTS/$enc"*; do
      [ -d "$d" ] && [ ! -L "$d" ] || continue
      case $seen in *"$nl$d$nl"*) continue ;; esac
      seen="$seen$d$nl"
      command -v jq >/dev/null 2>&1 ||
        die "jq is not installed, and which of Claude Code's transcripts are ocnus's is read with it. Nothing was removed. Install jq, or run this without --transcripts."
      ours=() theirs=0
      for f in "$d"/*.jsonl; do
        [ -f "$f" ] && [ ! -L "$f" ] || continue
        cwd=$(jq -Rrn 'first(inputs | (try fromjson catch null) | objects | .cwd | strings) // empty' "$f" 2>/dev/null) || cwd=''
        [ -n "$cwd" ] || continue
        if uninstall_under "$cwd" "$ENT_HOME" || uninstall_under "$cwd" "$real"; then
          ours+=("$f")
        else
          theirs=1
        fi
      done
      [ "${#ours[@]}" -gt 0 ] || continue
      if [ "$theirs" = 0 ]; then
        UNINSTALL_TX+=("$d")
        UNINSTALL_TX_FOLDERS=$((UNINSTALL_TX_FOLDERS + 1))
      else
        UNINSTALL_TX+=("${ours[@]}")
      fi
    done
  done
}

# How many of Claude Code's transcripts --transcripts removes, as
# uninstall_transcript_folders counted them: "<n> folders", then, for those
# in folders that hold another folder's too, "<n> transcripts in folders that
# also hold other folders'", joined by ", and ", or "none".
uninstall_transcript_count() {
  local folders=$UNINSTALL_TX_FOLDERS files out=''
  files=$((${#UNINSTALL_TX[@]} - folders))
  if [ "$folders" = 1 ]; then out='1 folder'
  elif [ "$folders" -gt 1 ]; then out="$folders folders"
  fi
  if [ "$files" = 1 ]; then out="$out${out:+, and }1 transcript in a folder that also holds another folder's"
  elif [ "$files" -gt 1 ]; then out="$out${out:+, and }$files transcripts in folders that also hold other folders'"
  fi
  printf '%s\n' "${out:-none}"
}

# Stop, before anything is removed, when deleting $ENT_HOME would delete
# more than ocnus's data: when it is /, the home folder or a folder that
# holds it, or when it holds this ocnus, a repo a space links to or a
# worktree's repo. Each is compared by its real path. A $ENT_HOME that is
# not there has nothing to delete.
uninstall_home_safe() {
  local real home r rp
  [ -n "$ENT_HOME" ] || die "OCNUS_HOME is empty, so the folder to delete is not known. Nothing was removed."
  real=$(cd -P "$ENT_HOME" 2>/dev/null && pwd) || return 0
  home=$(cd -P "$HOME" 2>/dev/null && pwd) || home=$HOME
  if [ "$real" = / ]; then
    die "$ENT_HOME is /, and --purge deletes it whole. Nothing was removed. Set OCNUS_HOME to ocnus's own folder, or unset it."
  fi
  case $home/ in
    "$real"/*) die "$ENT_HOME is your home folder or holds it, and --purge deletes it whole. Nothing was removed. Set OCNUS_HOME to ocnus's own folder, or unset it." ;;
  esac
  while IFS= read -r r; do
    [ -n "$r" ] || continue
    rp=$(cd -P "$r" 2>/dev/null && pwd) || continue
    case $rp/ in
      "$real"/*) die "$ENT_HOME holds $r, and --purge deletes it whole. Nothing was removed. Move $r out of it first." ;;
    esac
  done < <(
    printf '%s\n' "$REPO" ${UNINSTALL_REPOS[@]+"${UNINSTALL_REPOS[@]}"}
    for r in "$SPACES"/*; do [ ! -d "$r" ] || space_repos "$r"; done
  )
}

# What uninstall removes and what it keeps, printed before it asks. With
# purge, also each task's worktree, $ENT_HOME and on an npm install the
# package, under what it removes, and each task's branch, as
# <repo>: <branch>, under what it keeps. With transcripts too, how many of
# Claude Code's transcripts it removes, under what it removes, and the rest,
# under what it keeps; without it, that it keeps them all.
#   uninstall_summary [purge] [transcripts]
uninstall_summary() {
  local purge=${1:-} transcripts=${2:-} dst any=0 i
  if [ -n "$transcripts" ]; then
    say "ocnus uninstall --purge --transcripts takes ocnus out of the tools on this machine, then removes its data, the task worktrees and Claude Code's transcripts of its tasks and Brainstorm chats."
  elif [ -n "$purge" ]; then
    say "ocnus uninstall --purge takes ocnus out of the tools on this machine, then removes its data and the task worktrees."
  else
    say "ocnus uninstall takes ocnus out of the tools on this machine, and keeps its data."
  fi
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
  if web_at_login_is_on; then
    say "  launchd  $WEB_AT_LOGIN_PLIST, the launchd agent that starts the web page at login, booted out first"
    any=1
  fi
  [ "$any" = 1 ] || say "  nothing: no link, dev profile or launchd agent of this ocnus is left"
  [ "$UNINSTALL_CORE" != up ] ||
    say "  stops    $MERGES_TERMINAL and $HOST_TERMINAL in herdr-core, ocnus's watch on the merges and the host recorder, while they run"
  if [ -z "$purge" ]; then
    say "It keeps:"
    say "  $ENT_HOME, with the spaces and their tasks, the settings, the keys and what ocnus recorded"
    return 0
  fi
  i=0
  for dst in ${UNINSTALL_WTS[@]+"${UNINSTALL_WTS[@]}"}; do
    if [ -n "${UNINSTALL_REPOS[$i]}" ]; then say "  worktree $dst"
    else say "  worktree $dst, which git cannot read, with the folder"
    fi
    i=$((i + 1))
  done
  if [ -n "$transcripts" ]; then
    if [ "${#UNINSTALL_TX[@]}" -gt 0 ]; then
      say "  sessions Claude Code's transcripts of ocnus's tasks and Brainstorm chats in $TRANSCRIPTS: $(uninstall_transcript_count)"
    else
      say "  sessions none: no transcript of ocnus's tasks or Brainstorm chats is in $TRANSCRIPTS"
    fi
  fi
  if [ -e "$ENT_HOME" ] || [ -L "$ENT_HOME" ]; then
    say "  folder   $ENT_HOME, whole: the spaces and their tasks, the settings, the keys and what ocnus recorded"
  fi
  is_clone || say "  package  $NPM_PACKAGE, with npm uninstall -g, last"
  say "It keeps:"
  i=0
  for dst in ${UNINSTALL_BRANCHES[@]+"${UNINSTALL_BRANCHES[@]}"}; do
    [ -z "$dst" ] || say "  branch   ${UNINSTALL_REPOS[$i]}: $dst"
    i=$((i + 1))
  done
  say "  the repos the spaces link to, as they are"
  if [ -n "$transcripts" ]; then
    say "  the transcripts of every other folder, in $TRANSCRIPTS"
  else
    say "  Claude Code's transcripts, in $TRANSCRIPTS, those of ocnus's tasks and Brainstorm chats among them"
  fi
  ! is_clone || say "  $REPO, the clone of ocnus this runs from"
}

# Ask before anything is removed, reading one line from stdin, so that
# `echo y | ocnus uninstall` answers it too. y or yes goes on; anything
# else, or no answer at all, removes nothing and exits 1, naming the
# command, $1, to run with --yes.
uninstall_ask() {
  local cmd=$1 answer=''
  printf 'Remove them? [y/N] '
  IFS= read -r answer || true
  # A terminal echoes the answer and its newline; a pipe does not.
  [ -t 0 ] || say ''
  answer=$(printf '%s' "$answer" | tr -d '[:space:]' | tr '[:upper:]' '[:lower:]')
  case $answer in y | yes) return 0 ;; esac
  die "nothing was removed. To remove them without the question, run: $cmd --yes"
}

# After the unhook, for --purge: remove each task's worktree with
# `git worktree remove`, as `task finish` does, with --force when $1 is
# force, so that its repo lists it no more, and keep its branch. One git
# refuses stops it, with git's reason, before $ENT_HOME is touched, and a
# run again goes on from there. One git cannot read goes with the folder.
# When $2 is transcripts, remove Claude Code's transcripts of ocnus's
# (uninstall_transcripts). Then delete $ENT_HOME whole, and, when it is a
# link, the folder it leads to, which uninstall_home_safe checked. rm -rf
# removes the links in it, such as a space's links to its repos, and never
# follows them.
#   uninstall_purge [force] [transcripts]
uninstall_purge() {
  local force=${1:-} transcripts=${2:-} i=0 wt repo branch real
  # The command may be running in a worktree, or in $ENT_HOME.
  cd "$HOME" 2>/dev/null || cd /
  if [ "${#UNINSTALL_WTS[@]}" -gt 0 ]; then
    say "Removing the task worktrees"
  fi
  for wt in ${UNINSTALL_WTS[@]+"${UNINSTALL_WTS[@]}"}; do
    repo=${UNINSTALL_REPOS[$i]} branch=${UNINSTALL_BRANCHES[$i]}
    i=$((i + 1))
    if [ -z "$repo" ]; then
      say "  left     $wt, which git cannot read, to go with $ENT_HOME"
      continue
    fi
    if [ -n "$force" ]; then
      git -C "$repo" worktree remove --force "$wt" ||
        die "could not remove the worktree $wt (git says why above), so $ENT_HOME was left as it is. Settle that, then run this again."
    else
      git -C "$repo" worktree remove "$wt" ||
        die "could not remove the worktree $wt (git says why above), so $ENT_HOME was left as it is. Settle that, then run this again."
    fi
    if [ -n "$branch" ]; then say "  removed  $wt, and kept its branch $branch in $repo"
    else say "  removed  $wt"
    fi
  done
  [ -z "$transcripts" ] || uninstall_transcripts
  [ -e "$ENT_HOME" ] || [ -L "$ENT_HOME" ] || return 0
  say "Deleting $ENT_HOME"
  real=$(cd -P "$ENT_HOME" 2>/dev/null && pwd) || real=''
  [ -z "$real" ] || rm -rf "$real"
  rm -rf "$ENT_HOME"
  if [ -e "$ENT_HOME" ] || [ -L "$ENT_HOME" ] || { [ -n "$real" ] && [ -e "$real" ]; }; then
    die "could not delete all of $ENT_HOME (rm says why above). Delete what is left yourself."
  fi
  say "  deleted  $ENT_HOME"
}

# For --transcripts, after the task worktrees: remove each of Claude Code's
# transcripts that uninstall_transcript_folders found, a folder whole or a
# session's transcript with its <id>/ folder. One rm cannot remove stops it
# before $ENT_HOME is touched, and a run again goes on from there.
uninstall_transcripts() {
  local p
  [ "${#UNINSTALL_TX[@]}" -gt 0 ] || return 0
  say "Removing Claude Code's transcripts of ocnus's tasks and Brainstorm chats"
  for p in "${UNINSTALL_TX[@]}"; do
    rm -rf "$p"
    case $p in *.jsonl) rm -rf "${p%.jsonl}" ;; esac
    if [ -e "$p" ] || [ -L "$p" ]; then
      die "could not remove $p (rm says why above), so $ENT_HOME was left as it is. Settle that, then run this again."
    fi
  done
  say "  removed  the transcripts of ocnus's tasks and Brainstorm chats in $TRANSCRIPTS: $(uninstall_transcript_count)"
}

# uninstall [--yes], or uninstall --purge [--transcripts] [--force] [--yes]: the agents
# check, which changes nothing and which --force never skips; with --purge,
# the check that $ENT_HOME may be deleted and the check for changes that
# are not committed, which --force skips; with --transcripts, the
# transcripts of ocnus's that go; what goes and what stays, and the
# question, which --yes skips; then the unhook, and with --purge the
# worktrees, the transcripts with --transcripts, $ENT_HOME and on an npm
# install the package.
cmd_uninstall() {
  local yes=0 purge='' force='' transcripts='' a cmd again was dirty login=''
  for a in "$@"; do
    case $a in
      --yes) yes=1 ;;
      --purge) purge=purge ;;
      --force) force=force ;;
      --transcripts) transcripts=transcripts ;;
      *) die "unknown option for uninstall: $a. $UNINSTALL_OPTIONS" ;;
    esac
  done
  [ -z "$force" ] || [ -n "$purge" ] ||
    die "--force goes with --purge alone, as in: ocnus uninstall --purge --force. Nothing was removed. $UNINSTALL_OPTIONS"
  [ -z "$transcripts" ] || [ -n "$purge" ] ||
    die "--transcripts goes with --purge alone, as in: ocnus uninstall --purge --transcripts. Nothing was removed. $UNINSTALL_OPTIONS"

  uninstall_agents
  [ -z "$UNINSTALL_RUNNING" ] || die "agents still run in ocnus's tabs, so nothing was removed:
$UNINSTALL_RUNNING
Close those tabs first, then run this again."

  if [ -n "$purge" ]; then
    uninstall_worktrees
    uninstall_home_safe
    if [ -z "$force" ]; then
      uninstall_dirty
      dirty=${UNINSTALL_DIRTY%$'\n'}
      [ -z "$dirty" ] || die "task worktrees have changes that are not committed, so nothing was removed:
$dirty
Commit them or move them out first, then run this again. To remove them anyway, with the worktrees, run: ocnus uninstall --purge${transcripts:+ --transcripts} --force"
    fi
    [ -z "$transcripts" ] || uninstall_transcript_folders
  fi

  uninstall_summary "$purge" "$transcripts"
  cmd="ocnus uninstall${purge:+ --purge}${transcripts:+ --transcripts}${force:+ --force}"
  [ "$yes" = 1 ] || uninstall_ask "$cmd"

  # launchd first, so that it cannot wake the watch again once it stops.
  say "Booting out the launchd agent that wakes ocnus's watch on the merges"
  merges_unload
  # Install does not write it again, so the end says to turn it on again.
  ! web_at_login_is_on || login=on
  say "Booting out the launchd agent that starts the web page at login"
  web_at_login_unload || true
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
  if [ -z "$purge" ]; then
    if [ -n "$login" ]; then
      say "Done. ocnus is out of the tools on this machine, and $ENT_HOME is kept. To bring everything back, run: $again, then, since the web page started at each login, which install does not turn on again, run: ocnus web login on"
    else
      say "Done. ocnus is out of the tools on this machine, and $ENT_HOME is kept. To bring everything back, run: $again"
    fi
    return 0
  fi

  uninstall_purge "$force" "$transcripts"
  if is_clone; then
    say "Done. ocnus is off this machine, and the task branches are kept in their repos. The clone, $REPO, is left as it is: to set ocnus up again, run: $again"
    return 0
  fi
  # Last, since the package holds this very script: exec hands over to npm.
  command -v npm >/dev/null 2>&1 ||
    die "ocnus is off this machine but for its package: npm is not on your PATH, so $NPM_PACKAGE is still installed. Remove it with: npm uninstall -g $NPM_PACKAGE"
  say "Done but for the package, and the task branches are kept in their repos. Removing $NPM_PACKAGE with npm"
  exec npm uninstall -g "$NPM_PACKAGE"
}
