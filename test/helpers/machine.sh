# A machine's name, as `ocnus install` gives it (machine.sh), for the cases
# that need one, or that need install to ask for none. Sourced by
# test/run.sh.

# Give the machine whose ocnus folder is $2, the case's own when it is left
# out, the name $1, as install writes it when the human gives one.
#   machine_named <name> [<ocnus folder>]
machine_named() {
  local home=${2:-$HOME/.config/ocnus}
  mkdir -p "$home"
  printf '%s\n' "$1" > "$home/machine"
}

# The name of the machine whose ocnus folder is $1, the case's own when it
# is left out, as its file holds it, or nothing.
machine_file() { cat "${1:-$HOME/.config/ocnus}/machine" 2>/dev/null; }
