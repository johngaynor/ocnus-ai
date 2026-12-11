# Which of ocnus's Herdr layouts are left out of Herdr. Sourced by
# cli/ocnus.
#
# A layout is a .json in herdr/layouts, named by its stem: default, gym,
# hive, showcase, vibe. Its picture is the .svg of the same name beside it.
# `ocnus install --leave-out <layout>,...` leaves those layouts out, and
# `--leave-out none` leaves none out (layouts_flag). The choice is kept in
# the settings file as the layouts left out, "layouts": {"off": [...]}
# (layouts_keep), so a layout ocnus ships later is linked, since nothing
# names it. install with no --leave-out, in a terminal, shows a checklist of
# the layouts with the choice ticked, and keeps what the person confirms
# (layouts_ask); piped, it keeps the choice as it is.
#
# is_linkable (links.sh) asks layout_left_out of a layout and its picture,
# so install, update, status and prune all leave a layout left out out:
# herdr_wanted does not list it, link_all does not link it, prune removes its
# link, and status lists it as left out (layouts_left_out). default is never
# left out, whatever the file says, since it holds ocnus's panels. When the
# file cannot be read, nothing is left out, and install and update say why
# (layouts_note).

# The layout that is always linked.
LAYOUT_ALWAYS=default

# What layouts_read read: whether it has, and when the settings file could
# not be read, why, as settings_load said it.
LAYOUTS_READ=0 LAYOUTS_WHY=''

# install's --leave-out: whether it was given, 1 or 0, and the layouts it
# leaves out, a line each, in the order layout_names lists them.
LAYOUTS_FLAG=0 LAYOUTS_CHOSEN=''

# The layouts ocnus ships, a line each: default first, then the rest in the
# order of their names.
layout_names() {
  local l n
  [ ! -f "$REPO/herdr/layouts/$LAYOUT_ALWAYS.json" ] || printf '%s\n' "$LAYOUT_ALWAYS"
  for l in "$REPO"/herdr/layouts/*.json; do
    [ -f "$l" ] || continue
    n=${l##*/}
    n=${n%.json}
    [ "$n" = "$LAYOUT_ALWAYS" ] || printf '%s\n' "$n"
  done
}

# The layout a file in herdr/layouts belongs to: its name without .json or
# .svg, so that vibe.svg is vibe's picture.
layout_of() {
  local n=${1##*/}
  n=${n%.json}
  printf '%s' "${n%.svg}"
}

# Whether a line of $2 is $1.
layout_in() {
  local n
  while IFS= read -r n; do
    [ "$n" != "$1" ] || return 0
  done <<< "$2"
  return 1
}

# Read the layouts the settings file leaves out into SET_LAYOUTS_OFF, once,
# with settings_load (settings.sh). When the file cannot be read, nothing is
# left out, and LAYOUTS_WHY says why.
layouts_read() {
  [ "$LAYOUTS_READ" = 0 ] || return 0
  LAYOUTS_READ=1 LAYOUTS_WHY=''
  if [ "$SETTINGS_LOADED" = 1 ]; then return 0; fi
  if ! settings_load; then
    LAYOUTS_WHY=$SETTINGS_WHY
  fi
}

# Whether the layout named is left out: the settings file names it, and it is
# not default. Nothing is left out when the file cannot be read.
layout_left_out() {
  [ -n "$1" ] && [ "$1" != "$LAYOUT_ALWAYS" ] || return 1
  layouts_read
  [ -z "$LAYOUTS_WHY" ] || return 1
  layout_in "$1" "$SET_LAYOUTS_OFF"
}

# The layouts ocnus ships that are left out, a line each, in the order
# layout_names lists them.
layout_names_left_out() {
  local n
  while IFS= read -r n; do
    ! layout_left_out "$n" || printf '%s\n' "$n"
  done < <(layout_names)
}

# Each file of a layout left out, its .json and its picture, as a (source,
# destination) pair one per line, tab-separated, as herdr_wanted gives the
# ones it links: what status lists as left out.
layouts_left_out() {
  local l
  for l in "$REPO"/herdr/layouts/*.json "$REPO"/herdr/layouts/*.svg; do
    [ -f "$l" ] || continue
    layout_left_out "$(layout_of "$l")" || continue
    printf '%s\t%s\n' "$l" "$APP_HOME/layouts/${l##*/}"
  done
}

# The lines given, one each, as words: a, a and b, or a, b and c.
layout_words() {
  local n out='' last='' count=0
  while IFS= read -r n; do
    [ -n "$n" ] || continue
    if [ -n "$last" ]; then out=${out:+$out, }$last; fi
    last=$n
    count=$((count + 1))
  done <<< "$1"
  if [ "$count" -gt 1 ]; then printf '%s and %s' "$out" "$last"; else printf '%s' "$last"; fi
}

# What a --leave-out that is refused says after why: the layouts that can be
# left out.
layouts_takes() {
  local can
  can=$(layout_names | grep -vxF "$LAYOUT_ALWAYS" || true)
  if [ -z "$can" ]; then
    printf 'ocnus ships no layout but %s, so there is none to leave out.' "$LAYOUT_ALWAYS"
  else
    printf 'The layouts that can be left out are %s, a comma between each, as in: ocnus install --leave-out %s; --leave-out none links every layout.' \
      "$(layout_words "$can")" "${can%%$'\n'*}"
  fi
}

# Read install's arguments: --leave-out <layout>[,<layout>...], or
# --leave-out none, into LAYOUTS_FLAG and LAYOUTS_CHOSEN. Every name is
# checked before anything is changed: default, a layout ocnus does not ship,
# an empty name, and none beside a layout are refused, as is any other
# argument, each naming the layouts that can be left out.
#   layouts_flag [<install's arguments>...]
layouts_flag() {
  local given='' rest n picked='' l
  LAYOUTS_FLAG=0 LAYOUTS_CHOSEN=''
  while [ "$#" -gt 0 ]; do
    case $1 in
      --leave-out)
        [ "$LAYOUTS_FLAG" = 0 ] || die "install takes --leave-out once, with every layout to leave out. $(layouts_takes)"
        [ "$#" -ge 2 ] || die "--leave-out takes the layouts to leave out. $(layouts_takes)"
        given=$2 LAYOUTS_FLAG=1
        shift 2
        ;;
      *) die "unknown option for install: $1. It takes only --leave-out, with the layouts to leave out. $(layouts_takes)" ;;
    esac
  done
  [ "$LAYOUTS_FLAG" = 1 ] || return 0
  [ "$given" != none ] || return 0
  rest=$given,
  while [ -n "$rest" ]; do
    n=${rest%%,*}
    rest=${rest#*,}
    case $n in
      '') die "--leave-out $given names an empty layout. $(layouts_takes)" ;;
      none) die "--leave-out none leaves no layout out, so it goes alone. $(layouts_takes)" ;;
      "$LAYOUT_ALWAYS") die "$LAYOUT_ALWAYS cannot be left out: it holds ocnus's panels. $(layouts_takes)" ;;
    esac
    layout_in "$n" "$(layout_names)" || die "'$n' is not a layout ocnus ships. $(layouts_takes)"
    picked=$picked$n$'\n'
  done
  while IFS= read -r l; do
    ! layout_in "$l" "$picked" || LAYOUTS_CHOSEN=${LAYOUTS_CHOSEN:+$LAYOUTS_CHOSEN$'\n'}$l
  done < <(layout_names)
}

# Keep the choice layouts_flag read in the settings file, with
# settings_write, as the layouts left out: none for --leave-out none. With
# no --leave-out, the file is left as it is.
layouts_keep() {
  [ "$LAYOUTS_FLAG" = 1 ] || return 0
  settings_write "$LAYOUTS_CHOSEN" '.layouts.off = ($off | split("\n") | map(select(. != "")))' \
    --arg off "$LAYOUTS_CHOSEN" -- settings_value SET_LAYOUTS_OFF
  LAYOUTS_READ=1 LAYOUTS_WHY=''
}

# Print the checklist of layouts on stderr: a numbered row for each layout
# layout_names lists, ticked unless the lines of $1 name it, and default's
# saying it is always installed.
layouts_rows() {
  local n='' i=0
  printf "Choose which of ocnus's Herdr layouts install links:\n" >&2
  while IFS= read -r n; do
    i=$((i + 1))
    if [ "$n" = "$LAYOUT_ALWAYS" ]; then
      printf "  %2s [x] %s (always installed: it holds ocnus's panels)\n" "$i" "$n" >&2
    elif layout_in "$n" "$1"; then
      printf '  %2s [ ] %s\n' "$i" "$n" >&2
    else
      printf '  %2s [x] %s\n' "$i" "$n" >&2
    fi
  done < <(layout_names)
}

# In a terminal, with no --leave-out, ask which layouts install links, as a
# checklist, as machine_ask asks for the machine's name: on stderr, read
# from the terminal, and before the picture, which would hide it. Each layout
# ocnus ships is ticked unless the settings file leaves it out. A layout's
# number ticks or unticks it, and Enter, or the end of input, takes the
# checklist as it shows. default's number is refused, since default is
# always installed, as is any other answer, saying what the checklist takes,
# and the checklist shows again. The layouts left unticked are kept with
# layouts_keep, as --leave-out keeps them, and only when they changed, so
# that a checklist taken as it first showed leaves the settings file as it
# is. Nothing is asked with stdin not a terminal, as when install is piped,
# when ocnus ships no layout but default, or when the settings file cannot
# be read, since no choice could be kept: layouts_note says then why every
# layout is linked.
layouts_ask() {
  local answer='' off='' was='' n='' i=0 hit='' rest='' count=0
  [ "$LAYOUTS_FLAG" = 0 ] && [ -t 0 ] || return 0
  while IFS= read -r n; do count=$((count + 1)); done < <(layout_names)
  [ "$count" -gt 1 ] || return 0
  layouts_read
  [ -z "$LAYOUTS_WHY" ] || return 0
  off=$(layout_names_left_out)
  was=$off
  while :; do
    layouts_rows "$off"
    printf "Type a layout's number to tick or untick it, or press Enter to link the ticked ones: " >&2
    IFS= read -r answer || break
    answer=${answer%$'\r'}
    answer=${answer#"${answer%%[![:space:]]*}"}
    answer=${answer%"${answer##*[![:space:]]}"}
    [ -n "$answer" ] || break
    i=0 hit=''
    while IFS= read -r n; do
      i=$((i + 1))
      [ "$answer" != "$i" ] || hit=$n
    done < <(layout_names)
    if [ -z "$hit" ]; then
      printf "'%s' is not a layout's number. The checklist takes a number from 1 to %s, or Enter.\n" "$answer" "$count" >&2
    elif [ "$hit" = "$LAYOUT_ALWAYS" ]; then
      printf "%s is always installed, since it holds ocnus's panels, so it cannot be unticked.\n" "$hit" >&2
    elif layout_in "$hit" "$off"; then
      rest=''
      while IFS= read -r n; do
        [ "$n" = "$hit" ] || rest=${rest:+$rest$'\n'}$n
      done <<< "$off"
      off=$rest
    else
      off=${off:+$off$'\n'}$hit
    fi
    printf '\n' >&2
  done
  # In the order layout_names lists them, as layout_names_left_out gave them.
  rest=''
  while IFS= read -r n; do
    ! layout_in "$n" "$off" || rest=${rest:+$rest$'\n'}$n
  done < <(layout_names)
  [ "$rest" != "$was" ] || return 0
  LAYOUTS_FLAG=1 LAYOUTS_CHOSEN=$rest
  layouts_keep
}

# What install and update say of the layouts left out, once they have
# linked: each layout left out, on a line, or why the settings file could
# not be read, so that every layout was linked.
layouts_note() {
  local off
  layouts_read
  if [ -n "$LAYOUTS_WHY" ]; then
    note "  note     could not read which layouts are left out, so every layout is linked: $LAYOUTS_WHY"
    return 0
  fi
  off=$(layout_names_left_out)
  [ -z "$off" ] || say "  left out $(layout_words "$off"), as $SETTINGS keeps; ocnus install --leave-out none links every layout"
}
