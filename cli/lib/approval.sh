# Whether breakdown asks the human to approve a card, or approves it by
# itself, and whether the review step asks the human before it sends the
# work back to the build step again, or sends it back by itself. Sourced by
# cli/ocnus.

# Breakdown, the last step of the write-up phase, ends with the card
# approved (skills/sdlc-breakdown). With the breakdown approval on, it asks
# the human and waits for the answer. That is the default. With it off, it
# approves a card it has no doubt about by itself and runs `task start`, as
# for the human's approval, without asking; a card it has a doubt about,
# such as one it thinks too big, still waits for the human.
# The review step sends work that falls short back to the build step
# (skills/sdlc-review). It sends it back the first time without asking, and
# with the rebuild approval on, the default, it asks the human before each
# send-back after that. With it off, it sends the work back the second and
# the third time without asking, and asks before a fourth and each one
# after, so that a card whose work never comes right still stops.
# The choice is "approval": {"breakdown": true|false, "rebuild": true|false}
# in the settings file (settings.sh), an object so that each approval has a
# key in it, and each is on when the file leaves it out. sdlc-breakdown and
# sdlc-review read it with `ocnus approval --json` when they get to the
# ask, so a change reaches every card that has not got there yet.

# What `ocnus approval` takes after it.
TAKES_APPROVAL='--breakdown on or --breakdown off, --rebuild on or --rebuild off, or nothing to say whether each approval is on (--json for programs)'

# ocnus approval [--json | --breakdown on|off | --rebuild on|off]: say
# whether each approval is on, or turn one on or off. --json prints them as
# one line for programs, with the file they are kept in. --breakdown and
# --rebuild, with on or off, write "approval" into the settings file with
# settings_write (settings.sh): everything is checked before the file is
# touched, and the new file is checked before it takes the old one's place,
# so a refusal or a failure leaves the file as it was.
cmd_approval() {
  local usage="usage: ocnus approval [--json | --breakdown on|off | --rebuild on|off]: it takes $TAKES_APPROVAL"
  case $# in
    0) approval_show plain ;;
    1)
      case $1 in
        --json) approval_show json ;;
        --breakdown | --rebuild) die "$usage" ;;
        *) die "'$1' is not something ocnus approval takes. It takes $TAKES_APPROVAL." ;;
      esac
      ;;
    2)
      case $1 in
        --breakdown | --rebuild)
          case $2 in
            on) approval_set "${1#--}" true ;;
            off) approval_set "${1#--}" false ;;
            *) die "'$2' is not on or off. ocnus approval takes $TAKES_APPROVAL." ;;
          esac
          ;;
        --json) die "$usage" ;;
        --*) die "'$1' is not an approval: breakdown and rebuild are the only ones. ocnus approval takes $TAKES_APPROVAL." ;;
        *) die "$usage" ;;
      esac
      ;;
    *) die "$usage" ;;
  esac
}

# Say whether each approval is on: plain, for a person, the breakdown
# approval first, or json, for programs, as
# {"file":…,"approval":{"breakdown":true,"rebuild":true}}.
approval_show() {
  need_jq
  settings_check
  if [ "$1" = json ]; then
    printf '{"file":"%s","approval":{"breakdown":%s,"rebuild":%s}}\n' \
      "$(json_str "$SETTINGS")" "$SET_APPROVAL_BREAKDOWN" "$SET_APPROVAL_REBUILD"
    return
  fi
  if [ "$SET_APPROVAL_BREAKDOWN" = true ]; then
    say "The breakdown approval is on: breakdown asks you to approve each card, and waits for your answer."
    say "Turn it off with: ocnus approval --breakdown off"
  else
    say "The breakdown approval is off: breakdown approves a card it has no doubt about by itself, and starts its build phase, without asking. A card it has a doubt about, such as one it thinks too big, still waits for you."
    say "Turn it on with: ocnus approval --breakdown on"
  fi
  if [ "$SET_APPROVAL_REBUILD" = true ]; then
    say "The rebuild approval is on: the review step sends work that falls short back to the build step once without asking, then asks you before each send-back after that, and waits for your answer."
    say "Turn it off with: ocnus approval --rebuild off"
  else
    say "The rebuild approval is off: the review step sends work that falls short back to the build step the second and the third time without asking too. It still asks you before a fourth send-back, and each one after, and waits for your answer."
    say "Turn it on with: ocnus approval --rebuild on"
  fi
}

# Write one approval, breakdown or rebuild, as true or false into the
# settings file's "approval", leaving the rest of it as it is. With no file
# yet, the new one starts from the defaults, so that it names every profile.
#   approval_set <breakdown|rebuild> <true|false>
approval_set() {
  local which=$1 want=$2 var=SET_APPROVAL_BREAKDOWN
  [ "$which" = breakdown ] || var=SET_APPROVAL_REBUILD
  settings_write "$want" '.approval[$k] = $on' --arg k "$which" --argjson on "$want" -- settings_value "$var"
  case $which-$want in
    breakdown-true) say "The breakdown approval is on now. The next breakdown to reach its approval asks you, and waits for your answer." ;;
    breakdown-false) say "The breakdown approval is off now. The next breakdown to reach its approval approves a card it has no doubt about by itself, and starts it." ;;
    rebuild-true) say "The rebuild approval is on now. The next review step that would send work back to the build step a second time asks you first, and waits for your answer." ;;
    rebuild-false) say "The rebuild approval is off now. The next review step that would send work back to the build step a second or a third time does it without asking, and still asks you before a fourth." ;;
  esac
}
