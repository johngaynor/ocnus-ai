# `task screen`: what a card's agent's terminal shows now, as text, which the
# web page's card view shows (web/server.mjs, GET /api/screen). Sourced by
# cli/ocnus.
#
# The card's agent is the one card_seen finds in the tab of the phase the
# card is in (agents.sh), as `task shells` finds it (shells.sh): the most
# urgent of that tab's terminals, or, with none reporting a status, its first
# live one. Its screen is what `hc read <terminal>` prints, Herdr's own text
# of it, with no escape sequences and no history above it, and every control
# character in it but a tab and a line break is left out, so that it is text
# whatever the program in the terminal drew. It is read only while an agent
# may run there: not when no tab of the card's is open (closed), nor when its
# terminals hold their own shell alone (none). It only reads, so a worktree's
# copy runs it (guard.sh).
#
# In words, it says where the agent is and what it is doing, then prints the
# screen as it is; or it says that no agent of the card's runs. With --json,
# one object: {space, card, tab, terminal, seen, text}, seen being what
# card_seen says the agent is doing (idle, done, working, blocked, error or
# unknown, or closed or none with no agent running), and tab, terminal and
# text null when no agent runs.

SCREEN_USAGE='usage: ocnus task screen <space> <card> [--json]'

# What the agent is doing, after its name, as card_seen's word $1 says it.
#   screen_doing <idle | done | working | blocked | error | unknown>
screen_doing() {
  case $1 in
    idle) printf 'is idle\n' ;;
    done) printf 'is done with its turn\n' ;;
    working) printf 'is working\n' ;;
    blocked) printf 'is blocked, waiting on you\n' ;;
    error) printf 'has stopped on an error\n' ;;
    *) printf 'is doing what Herdr cannot tell\n' ;;
  esac
}

task_screen() {
  local json=0 args=()
  while [ "$#" -gt 0 ]; do
    case $1 in
      --json) json=1 ;;
      -*) die "unknown option for task screen: $1. $SCREEN_USAGE" ;;
      *) args+=("$1") ;;
    esac
    shift
  done
  [ "${#args[@]}" -eq 2 ] || die "$SCREEN_USAGE"
  local name=${args[0]} card=${args[1]} dir='' low='' kind='' step=new seen='' t='' tab='' text='' running=0
  dir=$(space_dir "$name")
  [[ $card =~ $CARD_RE ]] || die "'$card' is not a card ID like ABC-122. $SCREEN_USAGE"
  card=$(printf '%s' "$card" | tr '[:lower:]' '[:upper:]')
  low=$(printf '%s' "$card" | tr '[:upper:]' '[:lower:]')
  command -v jq >/dev/null 2>&1 || die "jq is not installed, so $card's tab could not be found, and no screen was read."
  have_hc || die "Herdr's hc is not installed, so $card's tab could not be found, and no screen was read."

  # The tab of the phase the card is in, as `task close` picks it: the
  # task's tab once the work has started, else the one named after the card.
  kind=$(close_kind "$name" "$card")
  [ "$kind" != build ] || step=build
  agents_read "$name" "$dir"
  [ "$AGENTS_ON" = 1 ] ||
    die "neither herdr-core nor the Herdr app could list the tabs of the space for '$name', so $card's tab could not be found, and no screen was read."
  card_seen "$card" "$low" "$step"
  seen=$AGENT_SEEN t=$AGENT_TERMINAL tab=$AGENT_TAB
  case $seen in closed | none) ;; *) [ -z "$t" ] || running=1 ;; esac

  if [ "$running" = 1 ]; then
    text=$(hc_cmd read "$t" 2>/dev/null) ||
      die "Herdr's hc could not read the screen of $t, the terminal of $card's agent in the tab $tab, which may have closed since."
    # Bytes alone, in the C locale, so that no locale's range takes more,
    # and a character of several bytes keeps each of them.
    text=$(LC_ALL=C tr -d '\000-\010\013-\037\177' <<< "$text")
  fi

  if [ "$json" = 1 ]; then
    if [ "$running" = 1 ]; then
      # jq writes the screen as a JSON string, its tabs among it, which
      # json_str would make spaces.
      text=$(printf '%s' "$text" | jq -Rs .) || die "jq could not write $card's screen as JSON."
      printf '{"space":"%s","card":"%s","tab":"%s","terminal":"%s","seen":"%s","text":%s}\n' \
        "$(json_str "$name")" "$card" "$(json_str "$tab")" "$(json_str "$t")" "$(json_str "$seen")" "$text"
    else
      printf '{"space":"%s","card":"%s","tab":null,"terminal":null,"seen":"%s","text":null}\n' \
        "$(json_str "$name")" "$card" "$(json_str "$seen")"
    fi
    return 0
  fi
  if [ "$running" = 0 ]; then
    if [ "$seen" = closed ]; then
      say "No tab of $card's is open in the space for '$name', so no agent of its runs, and it has no screen to show."
    elif [ -n "$t" ]; then
      say "No agent of $card's runs in $t, of the tab $tab, so it has no screen to show."
    else
      say "No agent of $card's runs in the tab $tab, so it has no screen to show."
    fi
    return 0
  fi
  say "$card's agent, in $t of the tab $tab, $(screen_doing "$seen"). Its screen:"
  printf '%s\n' "$text"
}
