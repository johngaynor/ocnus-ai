# Where a team's cards go in Linear at each of ocnus's moves, when the team
# chooses. Sourced by cli/ocnus.

# ocnus moves a card in Linear at points of its life that it sees itself,
# its moves (linear.sh). With no map, each move follows ocnus's own rule,
# which picks a status by its kind and its place in the team's order, never
# by its name, or leaves the card where it is. A team whose board is longer,
# with statuses such as Code Review, QA and Ready to Deploy, maps a move to
# one of its own statuses, by its name, or to leave, which keeps its cards
# where they are at that move. A move the team does not map follows ocnus's
# own rule. The map is kept in the settings file, under "teams", by each
# team's key, as `linear moves` writes it:
#   {"teams": {"ACME": {"moves": {"built": "Code Review", "prs-open": "leave"}}}}
# Each card goes by its own team's map, the team its ID starts with: ACME's
# for ACME-12. A mapped move still only takes a card forward, and never
# moves a closed card, as linear.sh's moves do; a name the team no longer
# has in Linear moves nothing, and says which name it could not find.
#
# A map can put a card that is not approved yet in a not-started status, and
# keep an approved one out of one, so for a card of a team with a map, a
# team that maps any move, ocnus tells that the card is approved, and that
# it has started, from the hand-offs it recorded, not from the card's status
# (moves_records). The chain (chain.sh) and `task ls --json` (linear.sh) go
# by them for such a team, and by the card's status for any other. A map
# can leave a merged card open too, such as in Ready to Deploy, so such a
# team's card that blocks another is done once its merge is recorded, for
# the chain, `task start` (task.sh) and `task ls --json` alike.

# The moves, in the order a card goes through them. A team can map each of
# them.
MOVES='written-up approved started built reviewed prs-open merged'

# Whether a word is a move, which a team can map. completed, the move a card
# that ends with nothing merged makes (linear.sh), is none.
# shellcheck disable=SC2086
is_mapped_move() { one_of "${1-}" $MOVES; }

# Whether ocnus's own rule moves a card at the move: at the others a card
# moves only by its team's map (move_rule).
move_has_rule() {
  case ${1-} in approved | started | prs-open | merged) return 0 ;; *) return 1 ;; esac
}

# Whether the move takes other cards with the card: the approval moves the
# card's sub-issues, and a slice's start and its merge move the card it was
# sliced from (linear.sh). Each of those goes by its own team's map, and
# only Linear says which cards they are.
move_takes_others() {
  case ${1-} in approved | started | merged) return 0 ;; *) return 1 ;; esac
}

# The move linear.sh makes when it moves a card to the place given: review,
# the move sdlc-pr makes once every pull request is open, is prs-open, and
# merged, a pull request's merge, is merged. completed, where a card goes
# when it ends with nothing merged, such as a research card's close, is no
# move a team can map: it stays completed, and the card goes to its team's
# first completed status whatever the map says.
move_of() {
  case $1 in
    review) printf 'prs-open' ;;
    *) printf '%s' "$1" ;;
  esac
}

# When ocnus makes each move.
move_when() {
  case $1 in
    written-up) printf 'once the write-up phase asks you to approve the card' ;;
    approved) printf 'once your approval is recorded' ;;
    started) printf 'once task start has opened its tab' ;;
    built) printf 'once the build step hands off done' ;;
    reviewed) printf 'once the review step hands off done' ;;
    prs-open) printf 'once every pull request is open' ;;
    merged) printf 'once its merge is recorded' ;;
  esac
}

# Where ocnus's own rule puts a card at each move.
move_rule() {
  case $1 in
    approved) printf "the team's first not-started status, such as Todo" ;;
    started) printf "the team's first started status, such as In Progress" ;;
    prs-open) printf "the team's last started status, such as In Review" ;;
    merged) printf "the team's first completed status, such as Done" ;;
    *) printf 'where it is' ;;
  esac
}

# Words joined for a sentence: a, b and c.
and_list() {
  local out=''
  while [ "$#" -gt 0 ]; do
    if [ -z "$out" ]; then out=$1
    elif [ "$#" -eq 1 ]; then out="$out and $1"
    else out="$out, $1"
    fi
    shift
  done
  printf '%s' "$out"
}

# --- the map in the settings file -------------------------------------------

# What is wrong with a "teams", as jq: teams_why, given the value, is a
# reason in the words settings.sh gives one in, or null when nothing is.
# Each key is a team's key in upper case, as its cards' IDs start, and each
# value holds "moves" alone: an object that maps each move a team maps to a
# status's name or to leave. A name is plain text: not blank, and with
# no control character, so that it stays on its line in what ocnus says.
# settings.sh puts it before SETTINGS_JQ, so that a bad map makes the file
# not valid settings, and MOVES_READ uses it too.
TEAMS_DEF='
  def moves: "'"$MOVES"'" | split(" ");
  def words: if length > 1 then (.[:-1] | join(", ")) + " and " + .[-1] else join("") end;
  def teams_why:
    if type != "object"
      then "its \"teams\" is \(tojson), which is not an object like {\"ABC\":{\"moves\":{\"prs-open\":\"leave\"}}}"
    else [to_entries[] | .key as $team | .value as $entry
      | if ($team | test("^[A-Z][A-Z0-9]*$") | not)
          then "its \"teams\" names \($team | tojson), which is not a Linear team key in upper case, like ABC"
        elif ($entry | type) != "object"
          then "its \"teams\" has \($team) as \($entry | tojson), which is not an object like {\"moves\":{\"prs-open\":\"leave\"}}"
        elif ($entry | keys | map(select(. != "moves")) | length) > 0
          then "its \"teams\" gives \($team) \($entry | keys | map(select(. != "moves")) | .[0] | tojson), which a team does not have: a team has \"moves\" alone"
        elif ($entry.moves | type) != "object"
          then "its \"teams\" has \($team)\u0027s \"moves\" as \($entry.moves | tojson), which is not an object like {\"prs-open\":\"leave\"}"
        else $entry.moves | to_entries[] | .key as $move | .value as $to
          | if (any(moves[]; . == $move) | not)
              then "its \"teams\" maps \($team)\u0027s \($move | tojson), which is not a move: the moves are \(moves | words)"
            elif ($to | type) != "string" or ($to | explode | all(. == 32))
                or ($to | explode | any(. < 32 or . == 127))
              then "its \"teams\" maps \($team)\u0027s \($move) to \($to | tojson), which is not the name of a status or leave"
            else empty end
        end] | .[0]
    end;'

# From the settings file read with -s, what team $team's map says for the
# move $move: a status's name or leave, as JSON, or null when the team maps
# nothing for it. Only "teams" is read, and in it only the team's own map, so
# a bad value elsewhere in the file, another team's map among them, never
# stops the team's move. A line starting with ! says why the map cannot be
# read.
MOVES_READ='
  if length == 0 then "!it is empty"
  elif length > 1 then "!it holds more than one JSON value"
  elif (.[0] | type) != "object" then "!it is not a JSON object"
  elif (.[0] | has("teams") | not) then "null"
  elif (.[0].teams | type) != "object" then "!" + (.[0].teams | teams_why)
  elif (.[0].teams | has($team) | not) then "null"
  else ({($team): .[0].teams[$team]} | teams_why) as $why
    | if $why != null then "!" + $why else .[0].teams[$team].moves[$move] // null | tojson end
  end'

# From the settings file read with -s, the teams with a map, as a JSON list
# of their keys: each team that maps a move. Every team's map is read, so
# one that is not a map leaves none to go by, and a line starting with !
# says why, as for MOVES_READ.
MOVES_TEAMS='
  if length == 0 then "!it is empty"
  elif length > 1 then "!it holds more than one JSON value"
  elif (.[0] | type) != "object" then "!it is not a JSON object"
  elif (.[0] | has("teams") | not) then "[]"
  else (.[0].teams | teams_why) as $why
    | if $why != null then "!" + $why
      else [.[0].teams | to_entries[] | select((.value.moves | length) > 0) | .key] | tojson end
  end'

# Print what the jq program $2 makes of the settings file, read with -s and
# given TEAMS_DEF and the jq arguments after it, or $1 with no settings file
# or one that never names "teams": no team maps anything then, whatever else
# is in the file, and it is not read with jq, so a move with no map is made
# as it was before teams could map one, on a machine with no jq too. It
# stops, as die does, when the file cannot be read, or the program's line
# starts with !, which says why.
#   moves_read <what to print when no team maps anything> <the program> [<a jq argument>...]
moves_read() {
  local none=$1 program=$2 out fix='Fix that in the file, or move the file aside to go back to the defaults.'
  shift 2
  if [ ! -f "$SETTINGS" ]; then printf '%s\n' "$none"; return 0; fi
  [ -r "$SETTINGS" ] ||
    die "cannot read $SETTINGS, which holds each team's map. Check its owner and permissions, then run this again."
  if ! grep -q '"teams"' "$SETTINGS"; then printf '%s\n' "$none"; return 0; fi
  command -v jq >/dev/null 2>&1 ||
    die "jq is not installed, so $SETTINGS, which holds each team's map, cannot be read. Install it, then run this again."
  out=$(jq -rs "$@" "$TEAMS_DEF$program" "$SETTINGS" 2>&1) ||
    die "$SETTINGS is not valid settings: it is not JSON ($(printf '%s' "$out" | head -n 1 | sed 's/^jq: //')). $fix"
  case $out in '!'*) die "$SETTINGS is not valid settings: ${out#!}. $fix" ;; esac
  printf '%s\n' "$out"
}

# Whether the settings file may hold a map at all: there is one, and it
# names "teams". Without that no team maps anything (moves_read).
moves_any() { [ -f "$SETTINGS" ] && grep -q '"teams"' "$SETTINGS" 2>/dev/null; }

# What team $1's map says for the move $2: a status's name or leave, as a
# JSON string, or null when the team maps nothing for it. It stops, as die
# does, when the map cannot be read (moves_read).
#   moves_entry <team key, in upper case> <move>
moves_entry() { moves_read null "$MOVES_READ" --arg team "$1" --arg move "$2"; }

# Whether the card's team maps the move: to a status's name or to leave. A
# map that cannot be read counts as mapping it, so that the move is tried,
# and says why the card was not moved.
#   moves_mapped <card ID, in upper case> <move>
moves_mapped() {
  local entry
  entry=$(moves_entry "${1%-*}" "$2" 2>/dev/null) || return 0
  [ "$entry" != null ]
}

# The teams with a map, as a JSON list of their keys, like ["ACME"]: each
# team that maps a move, to a status's name or to leave. It stops, as die
# does, when the maps cannot be read (moves_read).
moves_teams() { moves_read '[]' "$MOVES_TEAMS"; }

# --- what the store holds of a card -----------------------------------------

# For the teams with a map, what the hand-off store holds of each card's
# approval, of its start and of its merge, as one line of JSON: the teams,
# and for each space, the cards whose latest run there has an approval,
# those whose latest run there has a start, and those whose merge is the
# last thing recorded of them there, like
#   {"teams":["ACME"],"spaces":{"demo":{"approved":["ACME-12","ACME-14"],"started":["ACME-12"],"merged":["ACME-12"]}}}
# An approval is a done hand-off with start next, whatever step recorded it:
# breakdown's, the human's or the setting's, and the quick step's. A start is
# the row `task start` records once the card's tab is open, a start that is
# done. A merge is a done row with merged next, as chain_merged (chain.sh)
# reads one: pr's, whether ocnus's watch or a hand-off recorded it, and the
# row ocnus records of a sliced card once its last open slice has merged
# (linear_move, in linear.sh). A run of a card starts at its latest `new`
# row, which `task new` records, so what an earlier run recorded counts no
# more, and a card with no such row has one run.
#
# So a card of such a team is approved once it is among a space's approved
# cards, or the card it was sliced from is, since a slice has no approval of
# its own; and it waits to start until it is among the started ones, wherever
# its team's map has put it in Linear meanwhile. A card of such a team that
# blocks another is done once it is among the merged cards of any space, or
# is closed in Linear, wherever its team's map has put it at its merge. The
# store is this machine's: an approval or a merge recorded on another
# machine is not known here.
#
# With no team mapped, the store is not read, and there are no spaces:
# every card goes by its status. Without sqlite3, or with no store or no
# hand-off in it yet, there are none either, so no card of a mapped team is
# approved. It stops, as die does, when the maps cannot be read, or the
# store cannot.
moves_records() {
  local teams rows
  teams=$(moves_teams) || exit 1
  if [ "$teams" = '[]' ] || ! have_sqlite || [ ! -e "$STORE" ] ||
    [ "$(store "$STORE" "select count(*) from sqlite_master where type = 'table' and name = 'handoffs';")" = 0 ]; then
    printf '{"teams":%s,"spaces":{}}\n' "$teams"
    return 0
  fi
  rows=$(store -separator $'\t' "$STORE" "with runs as (
      select space, card, coalesce(max(case when step = 'new' then id end), 0) as since, max(id) as last
      from handoffs group by space, card)
    select h.space, h.card,
      max(case when h.status = 'done' and h.next = 'start' then 1 else 0 end),
      max(case when h.step = 'start' and h.status = 'done' then 1 else 0 end),
      max(case when h.id = r.last and h.status = 'done' and h.next = 'merged' then 1 else 0 end)
    from handoffs h join runs r on r.space = h.space and r.card = h.card and h.id > r.since
    group by h.space, h.card order by h.space, h.card;") ||
    die "could not read $STORE, which holds each card's approval, its start and its merge, so ocnus cannot tell which cards of a team with a map are approved."
  printf '%s\n' "$rows" |
    jq -Rcn --argjson teams "$teams" '[inputs | select(length > 0) | split("\t") | select(length == 5)]
      | {teams: $teams,
         spaces: (reduce .[] as $r ({};
           if $r[2] == "1" then .[$r[0]].approved += [$r[1]] else . end
           | if $r[3] == "1" then .[$r[0]].started += [$r[1]] else . end
           | if $r[4] == "1" then .[$r[0]].merged += [$r[1]] else . end)
           | map_values({approved: (.approved // []), started: (.started // []), merged: (.merged // [])}))}' 2>/dev/null ||
    die "could not read $STORE, which holds each card's approval, its start and its merge, so ocnus cannot tell which cards of a team with a map are approved."
}

# What the store holds of the merges, for a move at merged (MOVE_PLAN, in
# linear.sh), as one line of JSON: the teams with a map, and every card
# whose merge is the last thing recorded of it in any space, like
#   {"teams":["ACME"],"merged":["ACME-12"]}
# When the maps or the store cannot be read, it says there are none, and a
# sliced card goes by the statuses of its slices alone.
moves_landed() {
  local records
  if records=$(moves_records 2>/dev/null) &&
    printf '%s' "$records" | jq -c '{teams, merged: ([.spaces[].merged[]?] | unique)}' 2>/dev/null; then
    return 0
  fi
  printf '{"teams":[],"merged":[]}\n'
}

# --- the command ------------------------------------------------------------

# The question that tells whether Linear has a team, and its statuses, as
# LIST_QUERY asks for the statuses of the teams it lists.
MOVES_STATES_QUERY='query($team: String!) {
  teams(filter: {key: {eq: $team}}) { nodes { key } }
  workflowStates(first: 250, filter: {team: {key: {eq: $team}}}) { nodes { name type position } }
}'
# From the answer to it, the status named $name, as Linear spells it: one
# whose name is that, or else the one whose name is that in any case. Its
# line is "found", a tab and the name; "none", a tab and the team's statuses
# in their order, when it has no such status; or "noteam".
MOVES_FIND='
  def order: {"triage": 0, "backlog": 1, "unstarted": 2, "started": 3, "completed": 4, "canceled": 5}[.type] // 6;
  if (.teams.nodes | type) != "array" or (.workflowStates.nodes | type) != "array" then error("unreadable")
  elif (.teams.nodes | length) == 0 then "noteam"
  else [.workflowStates.nodes[] | select((.name | type) == "string")] as $all
    | [$all[] | select(.name == $name)] as $same
    | [$all[] | select((.name | ascii_downcase) == ($name | ascii_downcase))] as $alike
    | if ($same | length) > 0 then "found\t" + $same[0].name
      elif ($alike | length) == 1 then "found\t" + $alike[0].name
      else "none\t" + ($all | sort_by(order, ((.position | numbers) // 1000000)) | map(.name) | join(", "))
      end
  end'

# Print the name team $1 has in Linear for the status named $2, as Linear
# spells it, or stop and say why there is none.
#   moves_status <team key, in upper case> <name>
moves_status() {
  local team=$1 name=$2 key vars data found
  linear_tools
  key=$(linear_saved_key) || exit 1
  vars=$(jq -cn --arg team "$team" '{team: $team}') || die "could not put a question to Linear together."
  data=$(linear_ask "$key" "$MOVES_STATES_QUERY" "$vars") || exit 1
  found=$(printf '%s' "$data" | jq -r --arg name "$name" "$MOVES_FIND" 2>/dev/null) ||
    die "Linear's answer was not one ocnus can read. Something between this machine and Linear may be answering for it."
  case $found in
    found$'\t'*) printf '%s\n' "${found#found$'\t'}" ;;
    none$'\t'*) die "team $team has no status named '$name' in Linear. Its statuses are: ${found#none$'\t'}." ;;
    noteam) die "Linear has no team with the key $team that the saved key can see." ;;
    *) die "Linear's answer was not one ocnus can read. Something between this machine and Linear may be answering for it." ;;
  esac
}

# Set, or with no value clear, the move $2 in team $1's map, as archive_set
# writes "archive": the new file is checked before it takes the old one's
# place, so a failure leaves the file as it was. With no file yet, the new
# one starts from the defaults, so that it names every profile. A cleared
# move takes its team with it when the team maps nothing else, and "teams"
# goes once no team is left.
#   moves_write <team key, in upper case> <move> <a status's name, leave, or nothing>
moves_write() {
  local team=$1 move=$2 to=$3 want tmp ok=0
  want=$(jq -cn --arg to "$to" 'if $to == "" then null else $to end')
  mkdir -p "${SETTINGS%/*}"
  tmp=$SETTINGS.ocnus.$$
  if { if [ -e "$SETTINGS" ]; then cat "$SETTINGS"; else settings_default; fi; } |
      jq --arg team "$team" --arg move "$move" --arg to "$to" '
        if $to != "" then .teams[$team].moves[$move] = $to
        else del(.teams[$team].moves[$move])
          | if (.teams[$team].moves | length) == 0 then del(.teams[$team]) else . end
          | if (.teams | length) == 0 then del(.teams) else . end
        end' > "$tmp" 2>/dev/null &&
    [ "$(SETTINGS=$tmp; settings_load && moves_entry "$team" "$move")" = "$want" ] &&
    mv -f "$tmp" "$SETTINGS"; then
    ok=1
  fi
  rm -f "$tmp"
  [ "$ok" = 1 ] || die "could not change $SETTINGS, so it is as it was."
  settings_check
}

# ocnus linear moves <team> [<move> <status|leave|--clear>]: show where the
# team's cards go in Linear at each move, or set one move the team can map
# to one of its statuses, by its name, or to leave, or clear it back to
# ocnus's own rule. Everything is checked before the file is touched: the
# move, the file, and a status's name with Linear, which it is saved as
# Linear spells it.
linear_moves_cmd() {
  local team=${1:-}
  case $# in
    1 | 3) ;;
    *) die "usage: ocnus linear moves <team> [<move> <status|leave|--clear>], like: ocnus linear moves ABC prs-open 'Code Review'" ;;
  esac
  [[ $team =~ $TEAM_RE ]] ||
    die "'$team' is not a Linear team key. A team's key is what its cards' IDs start with: ABC for ABC-122."
  team=$(printf '%s' "$team" | tr '[:lower:]' '[:upper:]')
  if [ "$#" -eq 1 ]; then moves_show "$team"; else moves_set "$team" "$2" "$3"; fi
}

# Say where team $1's cards go at each move: by ocnus's own rule, or by the
# team's map.
moves_show() {
  local team=$1 move entry where
  need_jq
  settings_check
  say "Where team $team's cards go in Linear at each move:"
  for move in $MOVES; do
    entry=$(moves_entry "$team" "$move") || exit 1
    case $entry in
      null) where="$(move_rule "$move") (ocnus's own rule)" ;;
      '"leave"') where="where it is ($team's map: leave)" ;;
      *) where="$(printf '%s' "$entry" | jq -r '.') ($team's map)" ;;
    esac
    printf '  %-10s  %s\n' "$move" "$where"
  done
  say "A team can map each of these moves: ocnus linear moves $team <move> <status|leave> sets one, and ocnus linear moves $team <move> --clear clears it."
}

# Set team $1's move $2 to $3: a status's name, leave, or --clear.
moves_set() {
  local team=$1 move=$2 to=$3 entry name when
  # shellcheck disable=SC2086
  is_mapped_move "$move" || die "'$move' is not a move. The moves are $(and_list $MOVES)."
  [ -n "$to" ] ||
    die "usage: ocnus linear moves <team> [<move> <status|leave|--clear>], like: ocnus linear moves ABC prs-open 'Code Review'"
  case $to in
    --clear) ;;
    -*) die "'$to' is not a status's name, leave or --clear." ;;
    *[[:cntrl:]]*) die "a status's name has no tab or other control character in it." ;;
  esac
  need_jq
  settings_check
  entry=$(moves_entry "$team" "$move") || exit 1
  when="$(move_when "$move") ($move)"
  case $to in
    --clear)
      if [ "$entry" = null ]; then
        say "Team $team maps nothing for $move already, so its cards go where ocnus's own rule puts them $when: $(move_rule "$move")."
        return
      fi
      moves_write "$team" "$move" ''
      say "Team $team's cards go where ocnus's own rule puts them again $when: $(move_rule "$move")."
      ;;
    leave)
      moves_write "$team" "$move" leave
      say "Team $team's cards stay where they are now $when."
      ;;
    *)
      name=$(moves_status "$team" "$to") || exit 1
      moves_write "$team" "$move" "$name"
      say "Team $team's cards go to $name now $when."
      ;;
  esac
}
