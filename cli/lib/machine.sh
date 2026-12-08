# This machine's name. Sourced by cli/ocnus.
#
# A card handed over to another machine names the machine that released it,
# and the one that picked it up, in the ocnus attachment on the card in
# Linear (handover.sh). So each machine has a name: one line in ocnus's
# folder, set once by `ocnus install` from a name the human gives, and kept
# from then on. It is not kept in settings.json, which a Herdr mod rewrites,
# and whose values settings_load checks against the ones it knows.
#
# A name holds letters, digits, ., _ and - alone, at most MACHINE_MAX of
# them, so that it is one plain word wherever it is written: in Linear, in a
# hand-off's summary, and on the command line of the tab a pickup opens.

MACHINE_FILE=$ENT_HOME/machine
# The characters a name may hold, spelt out, since a range lets other
# characters through in some locales. The - is last, so that tr and a
# bracket expression read it as itself.
MACHINE_CHARS='abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._-'
MACHINE_MAX=40

# Whether $1 is a name a machine may have.
#   machine_valid <name>
machine_valid() {
  case ${1:-} in '' | *[!$MACHINE_CHARS]*) return 1 ;; esac
  [ "${#1}" -le "$MACHINE_MAX" ]
}

# Print the text $1 made a name a machine may have: each run of other
# characters one -, with none at either end, and cut to MACHINE_MAX
# characters. It prints nothing when nothing is left.
#   machine_safe <text>
machine_safe() {
  local s
  s=$(printf '%s' "$1" | LC_ALL=C tr -cs "$MACHINE_CHARS" '-')
  while [ "${s#-}" != "$s" ]; do s=${s#-}; done
  s=${s:0:$MACHINE_MAX}
  while [ "${s%-}" != "$s" ]; do s=${s%-}; done
  printf '%s' "$s"
}

# Print this machine's name, or fail when it has none: no file, or one whose
# first line is not a name a machine may have.
machine_name() {
  local name=''
  [ -f "$MACHINE_FILE" ] || return 1
  { IFS= read -r name || [ -n "$name" ]; } < "$MACHINE_FILE" 2>/dev/null || return 1
  machine_valid "$name" || return 1
  printf '%s\n' "$name"
}

# The name install offers, which Enter takes: the Mac's own name for itself,
# as scutil gives it, or else the host's name before its first dot, made
# safe. It prints nothing when neither gives one.
machine_default() {
  local name=''
  if command -v scutil >/dev/null 2>&1; then name=$(scutil --get ComputerName 2>/dev/null) || name=''; fi
  if [ -z "$name" ]; then
    name=$(uname -n 2>/dev/null) || name=''
    name=${name%%.*}
  fi
  machine_safe "$name"
}

# What `ocnus install` says of this machine's name, once its work is under
# way, in MACHINE_SAID: the name it gave the machine, or, with no terminal
# to ask in, that the machine has none yet. Empty when the machine kept the
# name it had.
MACHINE_SAID=''

# Give this machine its name, when it has none, as `ocnus install` does
# before anything else: asked in the terminal, with the default Enter takes,
# and made safe. A machine that has a name keeps it, and nothing is asked.
# With stdin not a terminal, as when install is piped, nothing is asked and
# no name is set. An answer that leaves nothing, or the end of stdin, sets
# none either. It never fails: install goes on, and says what came of it
# (MACHINE_SAID).
machine_ask() {
  local default answer='' name
  MACHINE_SAID=''
  machine_name >/dev/null && return 0
  if [ ! -t 0 ]; then
    MACHINE_SAID="  note     this machine has no name yet, which task handover and task pickup need: run ocnus install in a terminal to give it one"
    return 0
  fi
  default=$(machine_default)
  printf 'Name this machine, for the cards handed over to it and from it%s: ' "${default:+ [$default]}" >&2
  IFS= read -r answer || answer=''
  answer=${answer%$'\r'}
  answer=${answer#"${answer%%[![:space:]]*}"}
  answer=${answer%"${answer##*[![:space:]]}"}
  [ -n "$answer" ] || answer=$default
  name=$(machine_safe "$answer")
  if [ -z "$name" ]; then
    MACHINE_SAID="  note     this machine has no name yet, which task handover and task pickup need: run ocnus install again to give it one"
    return 0
  fi
  if ! { mkdir -p "$ENT_HOME" && printf '%s\n' "$name" > "$MACHINE_FILE"; } 2>/dev/null; then
    MACHINE_SAID="  note     could not write this machine's name to $MACHINE_FILE: run ocnus install again"
    return 0
  fi
  MACHINE_SAID="  machine  named this machine $name"
}
