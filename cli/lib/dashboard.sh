# The Dashboard: a Herdr space of its own, where the sidebar's panels show
# every space at once. Sourced by cli/ocnus.
#
# Its folder is beside the spaces folder, not in it, so nothing that goes
# through the spaces lists it as one. `space ls --json` gives the folder
# under the key dashboard (space_ls_json, in space.sh), and each panel tells
# that the Dashboard shows the way it tells which space does: by the folder
# of the space Herdr shows. On the Dashboard the panels read the `--all`
# forms of `task ls` and `task log`.

DASHBOARD_NAME=Dashboard

# The Dashboard's folder, as its real path, which is what Herdr is given and
# what it gives back as the shown space's folder: dashboard in the ocnus
# folder. It is the same path before the folder is made as after, so `space
# ls --json` can give it without making anything.
dashboard_dir() {
  local dir=$ENT_HOME/dashboard
  if [ -d "$dir" ]; then
    (cd -P "$dir" && pwd)
  elif [ -d "$ENT_HOME" ]; then
    printf '%s/dashboard\n' "$(cd -P "$ENT_HOME" && pwd)"
  else
    printf '%s\n' "$dir"
  fi
}

# `ocnus dashboard`: show the Dashboard in Herdr. It selects the open Herdr
# space whose folder is the Dashboard's, whatever it is called now, or else
# makes one named Dashboard there. As for `space open`, it needs the app's
# window, and with it closed it changes nothing. The folder is made, and
# marked as trusted in Claude Code's own file (trust.sh), since ocnus made
# it, so a Claude session started there is not stopped by the trust question.
cmd_dashboard() {
  local dir listed id
  [ "$#" = 0 ] || die "usage: ocnus dashboard"
  require_herdr
  herdr_running ||
    die "the Herdr app is not open, so there is no window to show the Dashboard in. Open Herdr, then run this again."
  mkdir -p "$ENT_HOME/dashboard" || die "could not make the Dashboard's folder, $ENT_HOME/dashboard."
  dir=$(dashboard_dir)
  trust_folder "$dir"
  listed=$(herdr_app ls 2>/dev/null) || true
  id=$(herdr_space_at "$dir" "$listed")
  if [ -n "$id" ]; then
    herdr_app do space.select "{\"id\":\"$id\"}" >/dev/null 2>&1 ||
      die "could not show the Dashboard. Is Herdr open?"
    say "Showing the Dashboard"
  else
    herdr_app do space.new "{\"name\":\"$DASHBOARD_NAME\",\"folder\":\"$(json_str "$dir")\"}" >/dev/null 2>&1 ||
      die "could not make the Dashboard's space. Is Herdr open?"
    say "Opened the Dashboard in $dir"
  fi
}
