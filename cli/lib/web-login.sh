# `ocnus web login on|off`: whether the page `ocnus web` serves starts by
# itself at each login, as an ordinary page in the background, which `ocnus
# web status`, `ocnus web stop` and Herdr's Web section already handle.
# Sourced by cli/ocnus.
#
# `ocnus web login on` writes a launchd agent into the user's LaunchAgents
# folder and loads it into the user's own domain, gui/<uid>, as install does
# the one that wakes ocnus's watch on the merges (merges.sh). launchd loads
# every plist in that folder at login, and runs this one once it is loaded
# (RunAtLoad): at once, then at each login, and at no other time, since it
# has no KeepAlive and no StartInterval. So once `ocnus web stop` has ended
# the page, nothing starts it again until the next login or `ocnus web
# start`. It runs `ocnus web start --at-login`, with the PATH and
# OCNUS_HOME of the run that wrote it, its output in web-login.log in
# ocnus's folder. That run writes a dated line there, starts herdr-core when
# it is not running (web_at_login_core), does what `ocnus web start` does
# (web_start, in web.sh), and ends with a line that gives its exit code,
# which `web login on` waits for. Before it starts the page, it waits for
# Tailscale to connect, as after a power cut that took the router down too it
# may not have by the time the Mac logs in (web_at_login_wait), and `web
# login on` says so rather than wait for it. With AbandonProcessGroup,
# launchd ends nothing the run started once the run exits, so that what it
# leaves running goes on: herdr-core, and the page, which leads a session of
# its own anyway.
#
# The run starts herdr-core, never the Herdr app, since herdr-core runs every
# card's tab with the app closed. Start and Resume on the page start it
# themselves, but ocnus's watch on the merges waits for it and never starts
# it (merges.sh), so after a restart a card that waits on its merge would
# not be finished until something started herdr-core.
#
# Rejected: having launchd run `ocnus web` itself, under KeepAlive. `web
# stop`'s TERM makes the page exit non-zero, so launchd would start it
# again, and booting the agent out would end the page.
#
# `ocnus web login off`, and `ocnus uninstall`, boot the agent out and
# remove its plist (web_at_login_unload), and leave a page that serves as it
# is. A worktree's copy refuses both, as it does any command that changes
# the machine (guard.sh).

WEB_AT_LOGIN_USAGE='usage: ocnus web login on|off'
WEB_AT_LOGIN_LABEL=com.johngaynor.ocnus.web
WEB_AT_LOGIN_PLIST=$HOME/Library/LaunchAgents/$WEB_AT_LOGIN_LABEL.plist
# What launchd runs, with /bin/sh: the ocnus that wrote it is $0, the plist
# $1 and its service $2. Once that ocnus is gone, as after `npm uninstall`
# alone, the launchd agent removes its plist and boots itself out of
# launchd, at its next run, as MERGES_SH does. They are arguments, never
# part of the line, so that nothing in a path is read by sh.
WEB_AT_LOGIN_SH='if [ -e "$0" ]; then exec "$0" web start --at-login; else rm -f "$1"; exec launchctl bootout "$2"; fi'
# How long `web login on` waits for launchd to start its run, in tenths of a
# second, past what that run's web start waits for the page.
WEB_AT_LOGIN_SPARE_TENTHS=50
# What the run at login writes in web-login.log after the date, as it starts
# and as it ends, before its exit code; as it waits for Tailscale, before
# why, and again each time Tailscale's state changes; and once Tailscale has
# connected after a wait.
WEB_AT_LOGIN_BEGAN='ocnus web start --at-login: starting the page at login'
WEB_AT_LOGIN_ENDED='ocnus web start --at-login: ended, exit '
WEB_AT_LOGIN_WAITS='ocnus web start --at-login: waiting for Tailscale to connect, as '
WEB_AT_LOGIN_CONNECTED='ocnus web start --at-login: Tailscale is connected, so starting the page'
# How often the run at login reads Tailscale's state while it waits for it
# to connect, in seconds.
WEB_AT_LOGIN_EVERY_S=5

# web_at_login_log: the path of the file launchd gives the run's output.
web_at_login_log() { printf '%s\n' "$ENT_HOME/web-login.log"; }

# web_at_login_is_on: whether the page starts at login: its plist is there,
# which launchd loads at each login.
web_at_login_is_on() { [ -e "$WEB_AT_LOGIN_PLIST" ] || [ -L "$WEB_AT_LOGIN_PLIST" ]; }

# The launchd agent's plist, for its service: gui/<uid>/<label>. It gives
# the launchd agent the PATH of the run that writes it, since launchd's own
# has no node or tailscale, and OCNUS_HOME when it is set, so that the page
# reads the same store. A tag a line, indented with tabs, as merges_plist
# writes it.
#   web_at_login_plist <service>
web_at_login_plist() {
  local a log
  log=$(web_at_login_log)
  printf '%s\n' '<?xml version="1.0" encoding="UTF-8"?>' \
    '<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">' \
    '<plist version="1.0">' '<dict>'
  printf '\t<key>Label</key>\n\t<string>%s</string>\n' "$WEB_AT_LOGIN_LABEL"
  printf '\t<key>ProgramArguments</key>\n\t<array>\n'
  for a in /bin/sh -c "$WEB_AT_LOGIN_SH" "$REPO/cli/ocnus" "$WEB_AT_LOGIN_PLIST" "$1"; do
    printf '\t\t<string>%s</string>\n' "$(plist_str "$a")"
  done
  printf '\t</array>\n\t<key>EnvironmentVariables</key>\n\t<dict>\n'
  printf '\t\t<key>PATH</key>\n\t\t<string>%s</string>\n' "$(plist_str "$PATH")"
  [ -z "${OCNUS_HOME:-}" ] ||
    printf '\t\t<key>OCNUS_HOME</key>\n\t\t<string>%s</string>\n' "$(plist_str "$OCNUS_HOME")"
  printf '\t</dict>\n\t<key>RunAtLoad</key>\n\t<true/>\n'
  printf '\t<key>AbandonProcessGroup</key>\n\t<true/>\n'
  printf '\t<key>StandardOutPath</key>\n\t<string>%s</string>\n' "$(plist_str "$log")"
  printf '\t<key>StandardErrorPath</key>\n\t<string>%s</string>\n' "$(plist_str "$log")"
  printf '%s\n' '</dict>' '</plist>'
}

# web_at_login_date: the time now, for the lines the run at login writes.
web_at_login_date() { date '+%Y-%m-%d %H:%M:%S %z'; }

# web_at_login_began: for the run launchd starts at login, `ocnus web start
# --at-login`: write the dated line that opens its part of web-login.log,
# and have it end, however it ends, with the line that gives its exit code.
# Then start herdr-core, before anything else, since it needs no network.
web_at_login_began() {
  say "$(web_at_login_date)  $WEB_AT_LOGIN_BEGAN"
  trap 'web_at_login_ended "$?"' EXIT
  web_at_login_core
}
web_at_login_ended() { say "$(web_at_login_date)  $WEB_AT_LOGIN_ENDED$1"; }

# web_at_login_wait: for the run at login, before it starts the page: run
# the checks a wait cannot fix, which end it at once, saying why (web_needs,
# in web.sh), then read Tailscale's state every WEB_AT_LOGIN_EVERY_S seconds
# until it is Running, since after a power cut that took the router down
# too, Tailscale may not have connected by the time the Mac logs in. It waits
# on every other state, its daemon not answering included, for as long as it
# takes, as one sleeping shell: booting the launchd agent out ends it, as
# `ocnus web login off` and a second `ocnus web login on` do. It writes a
# dated line in web-login.log as it starts to wait, which `web login on`
# reads, and again each time the state changes. Returns once Tailscale is
# Running, or once a page serves, as when someone ran `ocnus web start`
# meanwhile, which web_start then says, starting none.
web_at_login_wait() {
  local state='' was=- why=''
  web_needs 'the page did not start at this login' 'ocnus web login on'
  while :; do
    state=$(web_ts_state "$("$WEB_TS" status --json 2>/dev/null || true)")
    if [ "$state" = Running ]; then
      [ "$was" = - ] || say "$(web_at_login_date)  $WEB_AT_LOGIN_CONNECTED"
      return 0
    fi
    if [ "$state" != "$was" ]; then
      if [ -n "$state" ]; then why="its state is $state"; else why="$WEB_TS status --json gave no state"; fi
      say "$(web_at_login_date)  $WEB_AT_LOGIN_WAITS$why"
      was=$state
    fi
    sleep "$WEB_AT_LOGIN_EVERY_S"
    ! web_serving || return 0
  done
}

# web_at_login_core: for the run at login, start herdr-core when it is not
# running, with core_ready, as task new does, and never the Herdr app. In a
# subshell, since core_ready stops the run when Herdr is not installed or
# herdr-core does not start: what it said goes to web-login.log, with a line
# that says the page starts all the same.
web_at_login_core() {
  ( core_ready ) && return 0
  say "herdr-core is not running, so the page starts without it. Start and Resume on the page start herdr-core themselves, and ocnus's watch on the merges waits until it runs."
}

# web_at_login_since <log> <bytes>: what the log holds past its first <bytes>.
web_at_login_since() {
  [ -f "$1" ] || return 0
  tail -c +"$(($2 + 1))" "$1" 2>/dev/null || true
}

# web_at_login_words: of the lines the run at login wrote, on stdin, what web
# start said, without the dated lines of the run itself: those that open and
# end it, and those of its wait for Tailscale.
web_at_login_words() {
  grep -vF -e "  $WEB_AT_LOGIN_BEGAN" -e "  $WEB_AT_LOGIN_ENDED" \
    -e "  $WEB_AT_LOGIN_WAITS" -e "  $WEB_AT_LOGIN_CONNECTED" || true
}

# ocnus web login on: run the checks a wait cannot fix, then write the
# launchd agent and load it, which runs it at once, and wait for that run,
# as web start waits for the page: print what it said, and that the page
# starts at each login. When the run waits for Tailscale to connect, it says
# so, from the line the run wrote as it began to wait, and leaves it waiting.
# When the run did not serve the page, the agent stays, and it stops with
# what the run said.
web_at_login_on() {
  local uid service text tmp why log from=0 n tenths said code='' waits=''
  command -v launchctl >/dev/null 2>&1 ||
    die "launchctl is not on this machine, so there is no launchd to start the page at each login, and starting the page at login was not turned on."
  web_needs 'starting the page at login was not turned on' 'ocnus web login on'
  uid=$(id -u) && service=gui/$uid/$WEB_AT_LOGIN_LABEL
  text=$(web_at_login_plist "$service")
  # Written beside itself and moved into place whole, so that launchd never
  # reads half of one.
  tmp=$WEB_AT_LOGIN_PLIST.ocnus.$$
  if ! { mkdir -p "${WEB_AT_LOGIN_PLIST%/*}" && printf '%s\n' "$text" > "$tmp" && mv -f "$tmp" "$WEB_AT_LOGIN_PLIST"; } 2>/dev/null; then
    rm -f "$tmp" 2>/dev/null || true
    die "could not write $WEB_AT_LOGIN_PLIST, so starting the page at login was not turned on."
  fi
  # launchd keeps what it loaded, so one loaded already is booted out, to be
  # loaded from the plist written now. A page its run started leads a
  # session of its own, and goes on.
  ! launchctl print "$service" >/dev/null 2>&1 || launchctl bootout "$service" >/dev/null 2>&1 || true
  log=$(web_at_login_log)
  mkdir -p "$ENT_HOME"
  # Taken before launchd can run it, so that what the log held already, from
  # an earlier login, is not read as this run's.
  [ ! -f "$log" ] || from=$(wc -c < "$log" | tr -d ' ')
  if ! why=$(launchctl bootstrap "gui/$uid" "$WEB_AT_LOGIN_PLIST" 2>&1); then
    # Left there, launchd would load it at the next login all the same.
    rm -f "$WEB_AT_LOGIN_PLIST" 2>/dev/null || true
    why=$(printf '%s' "$why" | tr -s '\n' ' ')
    why=${why% }
    die "launchctl could not load $WEB_AT_LOGIN_PLIST${why:+ ($why)}, so starting the page at login was not turned on."
  fi

  # launchd runs it at once: wait until the run has written its last line,
  # or the line it writes as it begins to wait for Tailscale, which may take
  # far longer than this to connect.
  tenths=$((WEB_UP_TENTHS + WEB_HOLD_TENTHS + WEB_AT_LOGIN_SPARE_TENTHS))
  n=$tenths
  while :; do
    said=$(web_at_login_since "$log" "$from")
    code=$(sed -n "s/^.*  ${WEB_AT_LOGIN_ENDED}\([0123456789][0123456789]*\)\$/\1/p" <<< "$said" | tail -n 1)
    [ -z "$code" ] || break
    waits=$(sed -n "s/^.*  ${WEB_AT_LOGIN_WAITS}//p" <<< "$said")
    waits=${waits%%$'\n'*}
    [ -z "$waits" ] || break
    if [ "$n" -le 0 ]; then
      said=$(web_at_login_words <<< "$said")
      [ -z "$said" ] || printf '%s\n' "$said" >&2
      die "the page starts at each login, but launchd had not run ocnus web start --at-login to its end $((tenths / 10))s after it was loaded, so the page may not serve now. What it said so far, in $log, is above."
    fi
    n=$((n - 1))
    sleep 0.1
  done
  said=$(web_at_login_words <<< "$said")
  if [ -z "$code" ]; then
    [ -z "$said" ] || say "$said"
    say "The page does not serve yet: it waits for Tailscale to connect, as $waits, and starts once Tailscale has."
    say "The page starts at each login, with the output of each start in $log. To turn that off, run: ocnus web login off"
    return 0
  fi
  if [ "$code" != 0 ]; then
    [ -z "$said" ] || printf '%s\n' "$said" >&2
    die "the page starts at each login all the same, but it did not serve now: what launchd's run of ocnus web start said, in $log, is above. Once that is fixed, run: ocnus web start"
  fi
  [ -z "$said" ] || say "$said"
  say "The page starts at each login, with the output of each start in $log. To turn that off, run: ocnus web login off"
}

# Undo web_at_login_on, for `web login off` and uninstall: boot the launchd
# agent out of launchd, then remove its plist, so that nothing starts the
# page at the next login. A page that serves is left as it is. A bootout
# that fails because nothing is loaded still removes the plist, and one that
# leaves the agent loaded is said: it has run already, and runs no more. A
# machine with no launchctl has no launchd, and only its plist, if any, is
# removed. Fails, saying so, only when the plist is left.
web_at_login_unload() {
  local service why
  if command -v launchctl >/dev/null 2>&1; then
    service=gui/$(id -u)/$WEB_AT_LOGIN_LABEL
    if why=$(launchctl bootout "$service" 2>&1); then
      say "  booted out $service"
    elif launchctl print "$service" >/dev/null 2>&1; then
      why=$(printf '%s' "$why" | tr -s '\n' ' ')
      why=${why% }
      note "  problem  launchctl could not boot out $service${why:+ ($why)}, so it stays loaded until you log out, though it does not run again. Run: launchctl bootout $service"
    fi
  fi
  if web_at_login_is_on; then
    if rm -f "$WEB_AT_LOGIN_PLIST" 2>/dev/null; then
      say "  removed  $WEB_AT_LOGIN_PLIST"
    else
      note "  problem  could not remove $WEB_AT_LOGIN_PLIST, so the page still starts at the next login. Remove it yourself."
      return 1
    fi
  else
    say "  no launchd agent at $WEB_AT_LOGIN_PLIST"
  fi
}

# ocnus web login off: turn starting the page at login off, and leave a page
# that serves as it is.
web_at_login_off() {
  say "Booting out the launchd agent that starts the web page at login"
  web_at_login_unload || die "the page still starts at each login, since its launchd agent's plist could not be removed."
  say "The page no longer starts at login. A page that serves now goes on serving until: ocnus web stop"
}

# ocnus web login on|off
web_at_login() {
  [ "$#" -eq 1 ] || die "$WEB_AT_LOGIN_USAGE"
  case $1 in
    on) web_at_login_on ;;
    off) web_at_login_off ;;
    *) die "$WEB_AT_LOGIN_USAGE" ;;
  esac
}
