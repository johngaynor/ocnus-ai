# What `ocnus update` installs on a machine installed through npm: the
# latest release, or the latest merge build. Sourced by cli/ocnus.

# The choice is "channel" in the settings file (settings.sh), "release" or
# "next", and release when the file leaves it out. Each is an npm tag of
# $NPM_PACKAGE: release installs latest, which only a release moves, and
# next installs next, the merge build every push to main publishes. latest
# is named, not left to npm, so that npm goes back to the latest release
# from a newer merge build.
#
# What `update` installs is worked out once, by channel_spec, in this order:
# OCNUS_NPM_SPEC when it is set, for trying a package such as a version or a
# tarball; then the latest merge build for `update --next`, for that run
# alone; then the channel. Only the channel reads the settings file, so a
# file that is not valid settings stops an npm update before npm runs only
# when neither of the others is given: going on to the latest release would
# quietly undo next.
#
# A clone updates with git pull, so the channel has no effect there, and
# `channel` says so; it still shows and sets it.

# What `ocnus channel` takes after it.
TAKES_CHANNEL='release or next, or nothing to say which is set (--json for programs)'
CHANNEL_USAGE="usage: ocnus channel [--json | release | next]: it takes $TAKES_CHANNEL"

# ocnus channel [--json | release | next]: say what `update`
# installs, or set it. --json prints it as one line for programs, with the
# file it is kept in. release and next write "channel" into the settings
# file as billing_set writes "billing": everything is checked before the
# file is touched, and the new file is checked before it takes the old one's
# place, so a refusal or a failure leaves the file as it was.
cmd_channel() {
  case $# in
    0) channel_show plain ;;
    1)
      case $1 in
        --json) channel_show json ;;
        release | next) channel_set "$1" ;;
        *) die "'$1' is not release or next. ocnus channel takes $TAKES_CHANNEL." ;;
      esac
      ;;
    *) die "$CHANNEL_USAGE" ;;
  esac
}

# The npm tag a channel installs.
channel_tag() { if [ "$1" = next ]; then printf next; else printf latest; fi; }

# What `update` installs on an npm install, into UPDATE_SPEC, and why, into
# UPDATE_WHY, or stop when the settings file, which says the channel, cannot
# be read. $1 is 1 for --next.
channel_spec() {
  if [ -n "${OCNUS_NPM_SPEC:-}" ]; then
    UPDATE_SPEC=$OCNUS_NPM_SPEC UPDATE_WHY='OCNUS_NPM_SPEC is set'
  elif [ "${1:-0}" = 1 ]; then
    UPDATE_SPEC=$NPM_PACKAGE@next UPDATE_WHY='--next asks for the latest merge build, for this run only'
  else
    settings_check
    UPDATE_SPEC=$NPM_PACKAGE@$(channel_tag "$SET_CHANNEL") UPDATE_WHY="the channel is $SET_CHANNEL"
  fi
}

# The lines that say the channel decides nothing here: on a clone, which
# update pulls with git, or with OCNUS_NPM_SPEC set, which update installs
# in its place.
channel_notes() {
  if is_clone; then
    say "  note      this is a clone of ocnus, which ocnus update pulls with git, so the channel has no effect here."
  elif [ -n "${OCNUS_NPM_SPEC:-}" ]; then
    say "  note      OCNUS_NPM_SPEC is set, to $OCNUS_NPM_SPEC, so ocnus update installs that, whatever the channel."
  fi
}

# Say what `update` installs: plain, for a person, or json, for
# programs, as {"file":…,"channel":"release"}.
channel_show() {
  need_jq
  settings_check
  if [ "$1" = json ]; then
    printf '{"file":"%s","channel":"%s"}\n' "$(json_str "$SETTINGS")" "$SET_CHANNEL"
    return
  fi
  if [ "$SET_CHANNEL" = next ]; then
    say "The channel is next: ocnus update installs the latest merge build, $NPM_PACKAGE@next, which every push to main publishes."
    channel_notes
    say "Go back to the latest release with: ocnus channel release"
  else
    say "The channel is release: ocnus update installs the latest release, $NPM_PACKAGE@latest."
    channel_notes
    say "Switch to the latest merge build with: ocnus channel next, or take one once, without changing the channel: ocnus update --next"
  fi
}

# Write "channel": "release" or "next" into the settings file, leaving the
# rest of it as it is. With no file yet, the new one starts from the
# defaults, so that it names every profile.
channel_set() {
  local want=$1 tmp ok=0
  need_jq
  settings_check
  mkdir -p "${SETTINGS%/*}"
  tmp=$SETTINGS.ocnus.$$
  if { if [ -e "$SETTINGS" ]; then cat "$SETTINGS"; else settings_default; fi; } |
      jq --arg v "$want" '.channel = $v' > "$tmp" 2>/dev/null &&
    [ "$(SETTINGS=$tmp; settings_load && printf '%s' "$SET_CHANNEL")" = "$want" ] &&
    mv -f "$tmp" "$SETTINGS"; then
    ok=1
  fi
  rm -f "$tmp"
  [ "$ok" = 1 ] || die "could not change $SETTINGS, so it is as it was."
  settings_check
  if [ "$want" = next ]; then
    say "The channel is next now. The next ocnus update installs the latest merge build, $NPM_PACKAGE@next."
  else
    say "The channel is release now. The next ocnus update installs the latest release, $NPM_PACKAGE@latest, even over a newer merge build."
  fi
  channel_notes
}
