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

# --- a card another machine took --------------------------------------------

# This machine named mac-a, with a key, and the stand-in Linear that keeps
# attachments (stub_linear_holder), which has each card given held by
# mac-b, which wrote it at 2026-12-08T10:00:00Z and has not released it, as
# once mac-b took it with task pickup --take.
#   taken_by_b <card>...
taken_by_b() {
  local card
  machine_named mac-a
  export LINEAR_API_KEY=$KEY
  stub_linear_holder
  for card in "$@"; do
    printf '%s\n' '{"machine":"mac-b","released":false,"at":"2026-12-08T10:00:00Z","from":"mac-a","step":"plan","status":"done","next":"breakdown","repos":[],"log":"[]"}' \
      > "$TMP/linear/attachment-$card.json"
  done
}
# What a command says of the card $1 of demo once it finds mac-b holds it,
# as taken_by_b leaves it, and records the card as handed over.
taken_says() {
  printf '%s was taken by mac-b at 2026-12-08T10:00:00Z, and Linear has it held by mac-b now, so this machine leaves it alone: it is recorded here as handed over, and anything of it here is left as it is (see: ocnus task log demo %s).' "$1" "$1"
}
# Fail unless the card $1's latest row in demo records that mac-b took it, as
# taken_by_b leaves it: a handover, done with no next, whose flags are $2,
# what of the card is left here, or none when $2 is left out.
#   taken_recorded <card> [<its flags>]
taken_recorded() {
  local row
  row=$(store_q "select step || '|' || status || '|' || coalesce(next, '') || '|' || summary || '|' || coalesce(flags, '')
    from handoffs where card = '$1' order by id desc limit 1")
  [ "$row" = "handover|done||Taken by mac-b at 2026-12-08T10:00:00Z: Linear has it held by mac-b, so this machine leaves it alone until it is picked up here again.|${2:-}" ] ||
    fail "$1's latest row does not record that mac-b took it: $row"
}
# What the flags of taken_recorded say of a task left here: the task's
# folder $1, its links resolved as ocnus resolves them, and the one commit
# of the worktree $1/api that origin lacks.
#   taken_left <the task's folder>
taken_left() {
  local dir
  dir=$(cd -P "$1" && pwd)
  printf 'Its task is left here as it was, at %s. api has 1 commit that origin lacks, %s.' \
    "$dir" "$(git -C "$1/api" rev-parse --short HEAD)"
}
