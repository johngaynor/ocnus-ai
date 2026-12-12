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

# --- a card another machine holds, which it took nothing from here ---------

# The metadata of an attachment that has a card held by mac-b, which wrote it
# at 2026-12-08T10:00:00Z, as once mac-b wrote the card up: it names no
# machine it came from, and its log is one row that mac-b recorded, at
# 2026-01-01T09:00:00Z. At plan, done with breakdown next; or with ended as
# $1, at pr, done with merged next, as once its merge was recorded there.
#   b_attachment [ended]
b_attachment() {
  jq -cn --arg ended "${1:-}" '{machine: "mac-b", released: false, at: "2026-12-08T10:00:00Z",
    step: "plan", status: "done", next: "breakdown", repos: [],
    log: ([{origin: "mac-b", id: 1, at: "2026-01-01T09:00:00Z", step: "define", status: "done",
      next: "plan", summary: "Wrote it up on mac-b."}] | tojson)}
    + (if $ended == "ended" then {step: "pr", next: "merged"} else {} end)'
}
# This machine named mac-a, with a key, and the stand-in Linear that keeps
# attachments (stub_linear_holder), which has each card given held by mac-b
# as b_attachment has it: mac-b took nothing from mac-a, which never held
# the card in Linear.
#   held_by_b <card>...
held_by_b() {
  local card
  machine_named mac-a
  export LINEAR_API_KEY=$KEY
  stub_linear_holder
  for card in "$@"; do b_attachment > "$TMP/linear/attachment-$card.json"; done
}
# What a command says of the card $1 of demo once it finds mac-b holds it, as
# held_by_b leaves it, recording nothing.
held_says() {
  printf '%s is held by mac-b in Linear, which has not released it, and this machine never held it there, so this machine leaves it alone. To go on with it here, hand it over on mac-b with: ocnus task handover <space> %s, then pick it up here with: ocnus task pickup demo %s.' \
    "$1" "$1" "$1"
}
# What ocnus's watch leaves for task log and status of the card $1 of demo,
# waiting on its merge, once it finds mac-b holds it, as held_by_b leaves it:
# what it says of the card (held_says), then how to record its merge here.
held_watch_says() {
  printf '%s Once its pull requests have merged, record the merge here with: ocnus task merged demo %s.' \
    "$(held_says "$1")" "$1"
}

# --- a card another machine approved, which it has not started -------------

# The metadata of an attachment that has a card held by mac-b at its
# approval, as mac-b's approval writes it on each open sub-issue
# (holder_approve): written at 2026-12-08T10:00:00Z, breakdown done with
# start next, with no repos and an empty log. mac-b took nothing from mac-a.
b_approval() {
  printf '%s\n' '{"machine":"mac-b","released":false,"at":"2026-12-08T10:00:00Z","step":"breakdown","status":"done","next":"start","repos":[],"log":"[]"}'
}
# What a command says of the card $1 of demo once it finds mac-b holds it,
# as b_approval has it, recording nothing: how to take it, should mac-b be
# lost, since task handover on mac-b refuses a card approved and not started.
approved_says() {
  printf '%s is held by mac-b in Linear, which approved it and starts it once it is ready, and this machine never held it there, so this machine leaves it alone. Should mac-b be lost, take it here with: ocnus task pickup demo %s --take.' "$1" "$1"
}
