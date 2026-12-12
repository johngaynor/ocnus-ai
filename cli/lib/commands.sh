# The top-level commands: install, update, status. Sourced by cli/ocnus.

# What install and update link, and where. Before Herdr's first run that is
# the skills and the profiles, and the mods and layouts wait.
link_line() {
  if herdr_opened; then
    say "Linking mods and layouts into $APP_HOME, skills into $SKILLS_HOME, and agent profiles into $AGENTS_HOME"
  else
    say "Linking skills into $SKILLS_HOME, and agent profiles into $AGENTS_HOME"
  fi
}

# lib_index_write: write cli/lib.index again when it is not fresh
# (lib_fresh, in cli/ocnus), so that each start of ocnus loads only what
# its command reaches. cli/lib-index runs as a program of its own, so that
# after update's pull it is the pulled copy that writes it. Until it is
# written, each start loads every file of cli/lib, as it did before, so a
# failure is a note and stops nothing.
lib_index_write() {
  local out=''
  lib_fresh && return 0
  out=$("$REPO/cli/lib-index" 2>&1) ||
    note "  note     could not write $REPO/cli/lib.index, so each start of ocnus loads all of cli/lib: ${out:-cli/lib-index failed}"
}

# install's steps, each named on the line under the bar while it runs, in a
# terminal that shows the picture (progress.sh): linking, the settings file
# and the launchd agent on every machine, the dev profiles and PATH on a
# clone only, and refreshing Herdr once Herdr has been opened. What says
# that something was skipped, is waiting, could not be done or is left for
# the human to do is a note, which install prints below the picture once
# the bar is full. Before any of it, --leave-out is read and checked, and the
# layouts it leaves out are kept in the settings file (layouts.sh), so that a
# refusal changes nothing, and a machine with no name yet is asked for one
# (machine_ask, in machine.sh), since the picture would hide the question,
# and what came of it is said with the settings file. Then, in a terminal
# and with no --leave-out, a checklist asks which layouts to link, and keeps
# what the person confirms as --leave-out does (layouts_ask, in layouts.sh),
# before anything is linked.
#   install [--leave-out <layout>[,<layout>...]|none]
cmd_install() {
  local steps=3
  layouts_flag "$@"
  layouts_keep
  if is_clone; then steps=$((steps + 2)); fi
  if herdr_opened; then steps=$((steps + 1)); fi
  machine_ask
  layouts_ask
  progress_begin install "$steps"
  require_herdr
  CHANGED=0 SKIPPED=0
  if herdr_opened; then progress_next "Linking the mods, layouts, skills and agent profiles"
  else progress_next "Linking the skills and agent profiles"
  fi
  lib_index_write
  link_line
  layouts_read
  link_all
  prune
  layouts_note
  herdr_opened || note "  waiting  $HERDR_WAITS"
  progress_next "Checking the settings file"
  settings_init
  case $MACHINE_SAID in
    '  note'*) note "$MACHINE_SAID" ;;
    ?*) say "$MACHINE_SAID" ;;
  esac
  if is_clone; then progress_next "Writing the dev profiles"; fi
  write_review_profiles

  # npm already put the command on PATH; a clone has to do it itself.
  if is_clone; then
    progress_next "Putting ocnus on your PATH"
    say "Putting ocnus on your PATH"
    mkdir -p "$BIN_DIR"
    local me=$REPO/cli/ocnus dst=$BIN_DIR/ocnus
    case $(state_of "$me" "$dst") in
      linked) say "  already at $dst" ;;
      missing) ln -s "$me" "$dst"; say "  linked   $dst" ;;
      *) note "  skipped  $dst (something else is already there)" ;;
    esac
    case ":$PATH:" in
      *":$BIN_DIR:"*) ;;
      *) note "  note: $BIN_DIR is not on your PATH; add it to run 'ocnus' from anywhere" ;;
    esac
  fi
  # What brings ocnus's watch on the merges back after a restart.
  progress_next "Loading the launchd agent"
  merges_launchd

  # Before Herdr's first run there is no app to refresh, and nothing linked
  # for it to read.
  if herdr_opened; then
    progress_next "Refreshing Herdr"
    say "Refreshing Herdr"
    refresh_herdr
  fi
  progress_end
  say "Done. Switch Herdr to the default layout: pick it from the Layout dropdown, or press ctrl-shift-l until it shows, as you must from Herdr's own layout, which has no dropdown."
}

# update [--next] [--no-pull]: on an npm install, reinstall what the
# channel says, or the latest merge build for --next alone (channel.sh), then
# hand over to the new copy; on a clone, pull. --no-pull relinks and
# refreshes the copy as it is.
cmd_update() {
  local pull=1 next=0 a
  for a in "$@"; do
    case $a in
      --no-pull) pull=0 ;;
      --next) next=1 ;;
      *) die "unknown option for update: $a. It takes --next and --no-pull." ;;
    esac
  done
  require_herdr
  CHANGED=0 SKIPPED=0
  local before=none after=none
  if [ "$pull" = 1 ] && ! is_clone; then
    # Installed by npm: reinstall, then hand over to the new copy to relink.
    command -v npm >/dev/null 2>&1 || die "npm is needed to update this install, and it is not on your PATH."
    channel_spec "$next"
    say "Updating ocnus with npm ($UPDATE_SPEC, since $UPDATE_WHY)"
    npm install -g "$UPDATE_SPEC" || die "npm install failed; nothing was changed in Herdr."
    exec ocnus update --no-pull
  fi
  if [ "$next" = 1 ] && is_clone; then
    say "  note     --next has no effect on a clone of ocnus, which ocnus update pulls with git, whatever the channel."
  fi
  if is_clone; then before=$(git -C "$REPO" rev-parse HEAD 2>/dev/null || echo none); fi
  if [ "$pull" = 1 ]; then
    say "Pulling $REPO"
    git -C "$REPO" pull --ff-only || die "git pull failed; fix that in $REPO and run update again."
  fi
  if is_clone; then after=$(git -C "$REPO" rev-parse HEAD 2>/dev/null || echo none); fi
  lib_index_write

  link_line
  layouts_read
  link_all
  prune
  layouts_note
  herdr_opened || say "  waiting  $HERDR_WAITS"
  settings_init
  write_review_profiles
  # What brings ocnus's watch on the merges back after a restart, written
  # again when it has changed, such as with another PATH.
  merges_launchd

  if herdr_opened; then
    say "Refreshing Herdr"
    if [ "$before" != "$after" ] || [ "$CHANGED" -gt 0 ] || [ "$pull" = 0 ]; then
      refresh_herdr
    else
      say "  nothing changed"
    fi
  fi
  # ocnus's watch on the merges, for a card that waits on one, such as
  # one that waited before the watch was there.
  # Only while herdr-core runs: an update never starts it (merges.sh).
  merges_wake
}

# status's checks, each a step of the picture's (progress.sh): herdr-core,
# the links, the settings file, the dev profiles on a clone only, the
# spaces, the watch on the merges, the Linear key, which asks Linear and is
# the slowest, and billing. Under the picture, status prints its report once
# the bar is full, as it prints it without the picture.
cmd_status() {
  local steps=7
  if is_clone; then steps=8; fi
  progress_begin status "$steps"
  say "Repo:  $REPO"
  say "Herdr: $APP_HOME"
  say "Skills: $SKILLS_HOME"
  say "Agents: $AGENTS_HOME"
  # This machine's name, which a card handed over names (machine.sh). A
  # machine with none is in order until a card is handed over.
  local machine=''
  if machine=$(machine_name); then say "Machine: $machine"
  else say "Machine: no name yet, which task handover and task pickup need: run ocnus install in a terminal to give it one"
  fi
  local src dst s problems=0 herdr_problems=0 settings_problems=0 unread='' core=none
  # herdr-core runs each agent's terminal, so whether it is running is what
  # matters, not whether the app's window is open. Not running is in order: task new and
  # task start start it. herdr-app and hc both come with Herdr, so either one
  # missing is Herdr not installed. It is asked once, and what it answered
  # goes to the watch on the merges below.
  progress_next "Checking herdr-core"
  if ! { have_herdr && have_hc; }; then
    printf '  %-10s %s\n' problem "Herdr is not installed. Install it: $HERDR_INSTALL"
    herdr_problems=1
  elif hc_cmd server status --json >/dev/null 2>&1; then
    core=up
    printf '  %-10s %s\n' herdr-core running
  else
    core=down
    printf '  %-10s %s\n' herdr-core "not running; ocnus starts it when a task needs it"
  fi
  progress_next "Checking the links"
  # Before Herdr's first run the mods and layouts wait for its folder, which
  # is in order. A layout left out, and its picture, are listed as left out,
  # which is in order too, whether or not Herdr has been opened.
  layouts_read
  if ! herdr_opened; then
    while IFS=$'\t' read -r src dst; do
      printf '  %-10s %s\n' waiting "$(label "$dst")"
    done < <(herdr_wanted)
  fi
  while IFS=$'\t' read -r src dst; do
    s=$(state_of "$src" "$dst")
    [ "$s" = linked ] || problems=$((problems + 1))
    printf '  %-10s %s\n' "$s" "$(label "$dst")"
  done < <(wanted)
  while IFS=$'\t' read -r src dst; do
    printf '  %-10s %s\n' 'left out' "$(label "$dst")"
  done < <(layouts_left_out)
  progress_next "Checking the settings file"
  # The settings file, which stops task new and task build when it is not
  # valid settings. Without it read, a review subagent ocnus wrote cannot
  # be compared with what it would write now.
  if ! settings_load; then
    say "  problem    $SETTINGS_WHY"
    settings_problems=1 unread=1
  fi
  # The review subagents a clone writes, rather than links (settings.sh).
  if is_clone; then
    progress_next "Checking the dev profiles"
    for src in "$REVIEW_SOURCES"/*.md; do
      [ -f "$src" ] || continue
      is_profile "$(review_profile_of "$src")" || continue
      dst=$AGENTS_HOME/${src##*/}
      s=$(review_state "$src" "$dst" "$unread")
      [ "$s" = written ] || problems=$((problems + 1))
      printf '  %-10s %s\n' "$s" "$(label "$dst")"
    done
  fi
  [ "$problems" = 0 ] || say "$problems not linked or not up to date. Run: ocnus update"
  herdr_opened || say "Herdr has not been opened yet, so the mods and layouts wait. Open it once, then run: ocnus update"
  progress_next "Checking the spaces"
  say "Spaces: $SPACES"
  local space_problems=0
  check_spaces || space_problems=$?
  # Only worth saying on a machine that has spaces to start tasks in.
  if ! have_just && [ -n "$(ls -d "$SPACES"/*/ 2>/dev/null)" ]; then
    say "  note       just is not installed, so tasks start without setup. Install it: https://just.systems"
  fi
  if ! have_sqlite && [ -n "$(ls -d "$SPACES"/*/ 2>/dev/null)" ]; then
    say "  note       $SQLITE is not installed, so hand-offs are not recorded."
  fi
  progress_next "Checking the watch on the merges"
  # ocnus's watch on the merges, and the launchd agent that brings it
  # back after a restart (merges.sh). It only reads: it starts neither.
  local merges_problems=0
  merges_status "$core" || merges_problems=$?
  progress_next "Checking the Linear key"
  # The Linear key, asked of Linear itself. A key Linear rejects, one that is
  # no key at all, and one that works but cannot change cards are problems.
  # With none saved the rest of ocnus still works, and a key that could
  # not be checked may work too.
  local key_problems=0 key_rc=0 key_out writes_rc=0 writes_out
  if [ -n "$KEY_EXPORTED" ]; then say "Linear key: LINEAR_API_KEY, exported in your environment"
  else say "Linear key: $ENV_FILE"
  fi
  key_out=$(linear_key_state 2>&1) || key_rc=$?
  case $key_rc in
    0) printf '  %-10s %s\n' works "the key of ${key_out:-a user with no name}"
       # Only a key that works is asked whether it can change cards too.
       writes_out=$(linear_key_writes "$LINEAR_API_KEY" 2>&1) || writes_rc=$?
       case $writes_rc in
         0) printf '  %-10s %s\n' writes "the key can change cards" ;;
         1) printf '  %-10s %s\n' problem "$NO_WRITE_WHY"
            key_problems=1 ;;
         *) printf '  %-10s %s\n' note "whether the key can change cards was not checked${writes_out:+: $writes_out}" ;;
       esac ;;
    1) key_out=${key_out#ocnus: }
       printf '  %-10s %s\n' problem "${key_out%%$'\n'*}"
       key_problems=1 ;;
    2) printf '  %-10s %s\n' note "no Linear key is saved, and task ls and the Cards panel need one, as does task start unless it is given the card's type and title. Make one in $KEY_PLACE, then save it with: ocnus linear key" ;;
    # Only the first sentence of why, as task new gives it: the rest of
    # linear_ask's message is advice for a command that stops.
    *) key_out=$(first_sentence "$key_out")
       printf '  %-10s %s\n' note "the key was not checked${key_out:+: $key_out}" ;;
  esac
  # The writes Linear refused that this machine keeps for ocnus's watch to
  # make (linear-kept.sh): how many wait, in every space, and when the watch
  # makes the next, which is in order, and nothing of them with none. It
  # only reads the store, and never makes their table.
  local kept_n='' kept_at='' kept_words=''
  kept_n=$(kept_count)
  if [ "$kept_n" -gt 0 ]; then
    if [ "$kept_n" = 1 ]; then kept_words="1 write waits for Linear on this machine; ocnus's watch makes it"
    else kept_words="$kept_n writes wait for Linear on this machine; ocnus's watch makes the next"
    fi
    if kept_at=$(kept_due); then
      printf '  %-10s %s\n' kept "$kept_words at $(kept_clock "$kept_at")"
    else
      printf '  %-10s %s\n' kept "${kept_words%%;*}"
    fi
  fi
  progress_next "Checking billing"
  # Which account the agents run on (billing.sh), and whether an Anthropic
  # API key is saved, never the key itself. On api with none saved, task new
  # and task build stop before an agent starts, so that is a problem. From a
  # settings file that cannot be read, listed above, nothing is said.
  local billing_problems=0
  if [ -z "$unread" ]; then
    say "Billing: $SETTINGS"
    if [ "$SET_BILLING" = api ]; then
      printf '  %-10s %s\n' mode "api: every agent task new and task build start runs on an Anthropic API key"
    else
      printf '  %-10s %s\n' mode "subscription: every agent task new and task build start runs on the Claude subscription Claude Code is signed in to"
    fi
    if [ -n "$SAVED_ANTHROPIC_KEY" ]; then
      printf '  %-10s %s\n' key "an Anthropic API key is saved in $ENV_FILE"
    elif [ "$SET_BILLING" = api ]; then
      printf '  %-10s %s\n' problem "no Anthropic API key is saved, so task new and task build stop before an agent starts. Save one with: ocnus billing key, or go back to the subscription with: ocnus billing subscription"
      billing_problems=1
    else
      printf '  %-10s %s\n' key "no Anthropic API key is saved, and the subscription needs none"
    fi
  fi
  # The bar is full, and the report is printed below the picture: the
  # lines that close it are printed after it, as without the picture.
  progress_end
  if [ "$problems" -gt 0 ] || [ "$herdr_problems" -gt 0 ] || [ "$space_problems" -gt 0 ] ||
    [ "$merges_problems" -gt 0 ] || [ "$settings_problems" -gt 0 ] || [ "$key_problems" -gt 0 ] ||
    [ "$billing_problems" -gt 0 ]; then
    [ "$space_problems" = 0 ] || say "$space_problems space problem(s)."
    return 1
  fi
  say "Everything is in order."
}
