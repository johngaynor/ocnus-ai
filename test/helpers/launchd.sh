# Reading a launchd agent's plist as ocnus writes it, a tag a line, and
# running its command as launchd does. Each area that reads one sets
# LAUNCHD_LABEL to its agent's label: test/install.sh the agent that wakes
# ocnus's watch on the merges, and test/web.sh the one that starts the web
# page at login. Sourced by test/run.sh, as every file in test/helpers/ is,
# for every case.

# The file the agent's plist is written to.
launchd_plist() { printf '%s' "$HOME/Library/LaunchAgents/$LAUNCHD_LABEL.plist"; }
# The service launchctl knows it as, in the user's own domain.
launchd_service() { printf 'gui/%s/%s' "$(id -u)" "$LAUNCHD_LABEL"; }
# The line after <key>$1</key> in the plist, with its tags and the tabs
# before it taken off: the key's value, as ocnus writes the file, a tag
# a line.
launchd_value() {
  grep -A1 -xF "$(printf '\t')<key>$1</key>" "$(launchd_plist)" | tail -n 1 |
    sed -e 's/^[[:space:]]*//' -e 's/^<[a-z]*>//' -e 's/<\/[a-z]*>$//'
}
# The value of the variable $1 that the plist gives the agent, or nothing.
launchd_env() {
  sed -n '/<key>EnvironmentVariables<\/key>/,/<\/dict>/p' "$(launchd_plist)" |
    grep -A1 -xF "$(printf '\t\t')<key>$1</key>" | tail -n +2 |
    sed -e 's/^[[:space:]]*<string>//' -e 's/<\/string>$//' -e 's/&lt;/</g' -e 's/&gt;/>/g' -e 's/&amp;/\&/g'
}
# The program launchd runs and its arguments, a line each, as the plist
# holds them.
launchd_argv() {
  sed -n '/<key>ProgramArguments<\/key>/,/<\/array>/p' "$(launchd_plist)" |
    sed -n 's/^[[:space:]]*<string>\(.*\)<\/string>$/\1/p' |
    sed -e 's/&lt;/</g' -e 's/&gt;/>/g' -e 's/&amp;/\&/g'
}
# Run the agent's command as launchd runs it: with only HOME and the
# variables the plist gives it, and its output and errors appended to the
# files the plist names for them, or else printed.
launchd_run() {
  local argv=() line env=(HOME="$HOME" PATH="$(launchd_env PATH)") home out err
  [ -f "$(launchd_plist)" ] || { echo "there is no plist to run"; return 1; }
  while IFS= read -r line; do argv+=("$line"); done < <(launchd_argv)
  home=$(launchd_env OCNUS_HOME)
  [ -z "$home" ] || env+=(OCNUS_HOME="$home")
  out=$(launchd_value StandardOutPath)
  err=$(launchd_value StandardErrorPath)
  if [ -n "$out" ] && [ -n "$err" ]; then
    env -i "${env[@]}" "${argv[@]}" </dev/null >> "$out" 2>> "$err"
  else
    env -i "${env[@]}" "${argv[@]}" </dev/null 2>&1
  fi
}
# Fail unless the plist is one launchd reads, where macOS's plutil is there
# to say so. $1 says what the case is.
launchd_lint() {
  [ -x /usr/bin/plutil ] || return 0
  /usr/bin/plutil -lint "$(launchd_plist)" >/dev/null 2>&1 ||
    fail "$1: the plist is not one launchd reads: $(/usr/bin/plutil -lint "$(launchd_plist)" 2>&1)"
}
