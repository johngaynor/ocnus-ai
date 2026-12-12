# Linear: the one place ocnus talks to Linear. Sourced by cli/ocnus.

# Cards live in Linear. An agent reaches them through its own Linear tools.
# ocnus reaches them here, with a Linear API key the human saves once, so
# that listing cards needs no agent and a Linear step goes the same way on
# every run.
#
# Linear is asked through its GraphQL API with curl, and its answers are read
# with jq. The rest of ocnus needs neither, so a command here says which
# one is missing.

LINEAR_URL=https://api.linear.app/graphql
# The key is one of ocnus's variables, LINEAR_API_KEY. It comes from the
# environment, or from ocnus's env file ($ENV_FILE), which cli/ocnus
# has read by now and `linear key` writes.
#
# What a key is made of. Linear's are lin_api_ and then letters and digits. A
# key with a quote, a backslash or a space in it is not one, and could not be
# handed to curl as a line of its config.
KEY_RE='^[A-Za-z0-9_.-]+$'
# How many seconds to wait for Linear before giving up.
LINEAR_WAIT=20
# Where the human makes a key.
KEY_PLACE='Linear, under Settings, Account, Security & access, Personal API keys'
# What is said of a LINEAR_API_KEY that does not hold a key at all.
NOT_A_KEY="LINEAR_API_KEY does not hold a Linear API key. Check your environment and $ENV_FILE, or save a new key with: ocnus linear key"
# How linear_ask exits when Linear rejects the key, so that `status` can tell
# it from Linear out of reach. It exits 1, as die does, for everything else.
KEY_REJECTED=2

# Stop unless the two programs every Linear command needs are here.
linear_tools() {
  local tool
  for tool in curl jq; do
    command -v "$tool" >/dev/null 2>&1 ||
      die "$tool is not installed, and ocnus needs it to ask Linear anything. Install it, then run this again."
  done
}

# Put one question to Linear and print its answer as it came, then the HTTP
# status on a last line of its own.
#   linear_post <key> <query> [<the query's variables, as JSON>]
# The key goes to curl on stdin, as a line of its config: other programs on
# the machine can read a command's arguments, and cannot read its stdin. It
# stops, as die does, only when the question cannot be put together, Linear
# cannot be reached, or Linear's rate limit holds. What Linear answered is
# for the caller to judge, but for its refusal for the rate limit: then it
# notes until when the limit holds and stops, saying so with the reset time,
# and until then it stops so before it asks, sending Linear nothing
# (linear-limit.sh). Each request Linear answers adds a line to the request
# log, which `linear usage` adds up (linear-usage.sh): one stopped before it
# is sent adds none. A mutation empties the cache of Linear's answers before
# it is sent and once it has been, answered or not, so that no answer from
# before the change is served after it (linear-cache.sh). WRITE_QUERY, which
# asks to change a card that cannot exist, changes nothing, so it leaves the
# cache as it is. Before it stops for the rate limit, or for Linear out of
# reach, it notes why in the file OCNUS_LINEAR_REFUSED names, when it names
# one (linear_refused).
linear_post() {
  local key=$1 query=$2 vars=${3:-} body out code=0 said reset headers status changes=0 leave=''
  local -a dump=()
  reset=$(linear_limited_until)
  [ -z "$reset" ] || { linear_refused limit "$reset"; die "$(linear_limit_said "$reset")"; }
  case ${query#"${query%%[![:space:]]*}"} in mutation*) [ "$query" = "$WRITE_QUERY" ] || changes=1 ;; esac
  [ -n "$vars" ] || vars='{}'
  body=$(jq -cn --arg q "$query" --argjson v "$vars" '{query: $q, variables: $v}') ||
    die "could not put a question to Linear together."
  [ "$changes" = 0 ] || linear_cache_clear
  # Linear's headers, which say when its rate limit resets. With no file to
  # save them in, a limit is held for LINEAR_LIMIT_WAIT. The file goes however
  # this ends, a Ctrl-C while curl waits too: linear_post is only ever run in
  # a command substitution, so the EXIT trap is its subshell's own, and bash
  # runs it when a signal ends the subshell. The trap holds the file's name
  # itself, since the local is gone by the time a subshell that returned
  # exits.
  headers=$(mktemp "${TMPDIR:-/tmp}/ocnus-linear.XXXXXX" 2>/dev/null) || headers=''
  [ -z "$headers" ] || dump=(--dump-header "$headers")
  # The trap also empties the cache once more after a mutation, so that an
  # answer asked while the change was sent is not kept even when a Ctrl-C
  # ends this before the clearing below it (linear-cache.sh).
  [ -z "$headers" ] || leave="rm -f $(sh_quote "$headers")"
  [ "$changes" = 0 ] || leave="${leave:+$leave; }linear_cache_clear"
  # shellcheck disable=SC2064
  [ -z "$leave" ] || trap "$leave" EXIT
  # --disable has to be curl's first argument. It keeps a person's ~/.curlrc
  # from changing how Linear's answers are read, as -init /dev/null does for
  # sqlite3 in handoff.sh: a --fail or --include there would make a rejected
  # key look like the network, or a good answer unreadable. The key's own
  # --config - is still read. --dump-header goes before --data-binary, since
  # the tests read the question between --data-binary and --write-out.
  out=$(printf 'header = "Authorization: %s"\n' "$key" |
    curl --disable --silent --show-error --max-time "$LINEAR_WAIT" --config - \
      --header 'Content-Type: application/json' ${dump[@]+"${dump[@]}"} --data-binary "$body" \
      --write-out '\n%{http_code}' "$LINEAR_URL" 2>&1) || code=$?
  [ "$changes" = 0 ] || linear_cache_clear
  if [ "$code" -ne 0 ]; then
    [ -z "$headers" ] || rm -f "$headers"
    said=$(printf '%s\n' "$out" | grep -m 1 '^curl: ') || said=
    linear_refused passing
    die "could not reach Linear${said:+ ($said)}. Check the network, then run this again."
  fi
  status=${out##*$'\n'}
  # Counted before anything else, a refusal for the rate limit too
  # (linear-usage.sh).
  linear_request_log "$status" "${headers:-/dev/null}"
  if linear_limit_answer "$status" "${out%$'\n'*}"; then
    reset=$(linear_limit_hold "${headers:-/dev/null}")
    [ -z "$headers" ] || rm -f "$headers"
    linear_refused limit "$reset"
    die "$(linear_limit_said "$reset")"
  fi
  [ -z "$headers" ] || rm -f "$headers"
  printf '%s' "$out"
}

# Ask Linear one thing and print the data it answers with, as one line of JSON.
#   linear_ask <key> <query> [<the query's variables, as JSON>]
# It asks through linear_post. The ways this fails are told apart, because
# what the human does next differs: check the network, or replace the key. A
# rejected key also has an exit code of its own, KEY_REJECTED; every other
# failure exits 1. Before it stops for an empty answer, or for an answer at
# HTTP status 5xx, which may pass, it notes so in the file
# OCNUS_LINEAR_REFUSED names, when it names one, as linear_post does for the
# rate limit and for Linear out of reach (linear_refused).
linear_ask() {
  local key=$1 out status said
  # linear_post has said why on stderr when it stops.
  out=$(linear_post "$@") || exit 1
  # curl ends what it prints with the HTTP status, on a line of its own.
  status=${out##*$'\n'}
  out=${out%$'\n'*}
  # A key Linear does not know: a 401, whatever comes with it.
  [ "$status" != 401 ] || key_rejected
  # Linear's API always answers with JSON, so an empty answer did not come
  # from it. It is stopped here, before jq judges it: jq 1.6 exits zero for
  # -e when it is given no JSON at all, so the tests below would pass on it.
  case $out in
    *[![:space:]]*) ;;
    *) linear_refused passing
       die "Linear's answer was empty, with HTTP status $status. Something between this machine and Linear may be answering for it: check the network, then run this again." ;;
  esac
  # Linear's own word for a key it does not know, at any status. A 403 counts
  # only when it is Linear's own answer: a page from a proxy or a firewall
  # says nothing about the key, and a new key would not get past it.
  if { [ "$status" = 403 ] && printf '%s' "$out" | jq -e 'type == "object" and has("errors")' >/dev/null 2>&1; } ||
    [ "$(printf '%s' "$out" | jq -r '[.errors[]?.extensions | ((.type // "") + " " + (.code // "")) | test("authentication"; "i")] | any' 2>/dev/null)" = true ]; then
    key_rejected
  fi
  # A server's error may pass, and every way on from here stops for one.
  case $status in 5[0123456789][0123456789]) linear_refused passing ;; esac
  said=$(printf '%s' "$out" | jq -r '.errors[0].message // empty' 2>/dev/null) || said=
  [ -z "$said" ] || die "Linear answered with an error: ${said//"$key"/<the key>}"
  # An answer that is not JSON did not come from Linear's API.
  [ "$status" = 200 ] || printf '%s' "$out" | jq -e . >/dev/null 2>&1 ||
    die "something between this machine and Linear answered for it, with HTTP status $status. Check the network, then run this again."
  [ "$status" = 200 ] || die "Linear answered with HTTP status $status and no result. Try again in a minute."
  printf '%s' "$out" | jq -ce '.data // empty' 2>/dev/null ||
    die "Linear's answer was not one ocnus can read. Something between this machine and Linear may be answering for it."
}

# Note why Linear refused a request, for a refusal that may pass, in the file
# OCNUS_LINEAR_REFUSED names, when it names one: limit and the time the rate
# limit resets, in seconds since the epoch, or passing, for Linear out of
# reach, an answer at HTTP status 5xx or an empty one. A refusal for good,
# such as a rejected key or Linear's own error, is noted nothing. The file
# says it through every command substitution between the request and what
# set the name, which catches failures as notes and never stops, so that its
# exit code cannot say it (kept_attempt, in linear-kept.sh). The last
# refusal is the one noted.
# Nothing, when no file is named or it cannot be written.
#   linear_refused <limit <time> | passing>
linear_refused() {
  [ -n "${OCNUS_LINEAR_REFUSED:-}" ] || return 0
  { printf '%s\n' "$*" > "$OCNUS_LINEAR_REFUSED"; } 2>/dev/null || true
}

# Stop as die does, saying Linear rejected the key, with the exit code that
# says so.
key_rejected() {
  printf 'ocnus: Linear rejected the key. Make a new one in %s, then save it with: ocnus linear key\n' "$KEY_PLACE" >&2
  exit "$KEY_REJECTED"
}

# Print the key ocnus has been given, or stop and say how to save one.
linear_saved_key() {
  local key=${LINEAR_API_KEY:-}
  [ -n "$key" ] ||
    die "no Linear key is saved, so ocnus cannot read Linear. Make one in $KEY_PLACE, then save it with: ocnus linear key"
  [[ $key =~ $KEY_RE ]] || die "$NOT_A_KEY"
  printf '%s' "$key"
}

# The question that tells whose a key is. `linear key` asks it before it saves
# a key, and `status` asks it of the saved one.
VIEWER_QUERY='query { viewer { id name } }'

# Whether the saved key works, for `status` to say. It asks Linear whose the
# key is, as `linear key` does, but it never stops: what it found is in how it
# returns, as with linear_card_known.
#   linear_key_state
# It returns:
#   0  the key works; its owner's name is on stdout, with every control
#      character made a space, as `task ls` does for titles
#   1  Linear rejected the key, or LINEAR_API_KEY does not hold a key; why is
#      on stderr
#   2  no key is saved, so nothing was asked
#   3  the key could not be checked; why is on stderr
# Only 1 says the key is bad. 3 says nothing of it: curl or jq is missing,
# Linear is out of reach, or something else answered in its place.
linear_key_state() {
  local key=${LINEAR_API_KEY:-} tool data rc=0
  [ -n "$key" ] || return 2
  # Not a key, whether or not curl and jq are here to ask Linear about it.
  [[ $key =~ $KEY_RE ]] || { printf '%s\n' "$NOT_A_KEY" >&2; return 1; }
  for tool in curl jq; do
    command -v "$tool" >/dev/null 2>&1 || { printf '%s is not installed\n' "$tool" >&2; return 3; }
  done
  # linear_ask stops with its own message, on stderr, when it cannot ask.
  data=$(linear_ask "$key" "$VIEWER_QUERY") || rc=$?
  case $rc in
    0) ;;
    "$KEY_REJECTED") return 1 ;;
    *) return 3 ;;
  esac
  # As in linear_key: an answer that names nobody did not come from Linear.
  [ -n "$(printf '%s' "$data" | jq -r '.viewer.id | strings' 2>/dev/null)" ] ||
    { printf "Linear's answer did not say whose key it is\n" >&2; return 3; }
  printf '%s' "$data" |
    jq -r 'def plain: explode | map(if . < 32 or (. > 126 and . < 160) then 32 else . end) | implode;
      .viewer.name | strings | plain' 2>/dev/null || true
}

# The change that tells whether a key may change cards. Linear's API has no
# field that says what a personal key may do, so it is asked to change a card
# that cannot exist, the nil UUID, with nothing in the change. A key without
# Write permission is refused for want of the write scope; a key with it is
# told there is no such card. Nothing is changed either way.
WRITE_QUERY='mutation { issueUpdate(id: "00000000-0000-0000-0000-000000000000", input: {}) { success } }'

# What is said of a key that can read cards but not change them, by `status`
# as a problem and by `linear key` once it has saved such a key.
NO_WRITE_WHY="The key can read cards but not change them, so linear type, linear section, linear slices, linear block, linear move, linear comment, linear relate and linear unrelate fail with it. Make a key with Write permission in $KEY_PLACE, then save it with: ocnus linear key"

# How Linear's answer to WRITE_QUERY reads, as one word and what follows it:
#   cannot  a refusal: an error of type or code forbidden, or one whose
#           message names the write scope
#   can     an error saying there is no such card
#   error   another error; Linear's message for the first one follows
#   none    no error at all
# It prints nothing for what is not JSON. It needs PLAIN_DEF before it.
WRITE_VERDICT='
  def message: .message? | strings // "";
  def kind: [.extensions.type?, .extensions.code?] | map(strings) | join(" ");
  def said: message + " " + (.extensions.userPresentableMessage? | strings // "");
  (if type == "object" then [.errors[]? | objects] else [] end) as $errors
  | if any($errors[]; (kind | test("forbidden"; "i"))
        or (message | test("scope"; "i") and test("write"; "i")))
    then "cannot"
    elif any($errors[]; said | test("not found|could not find"; "i")) then "can"
    elif ($errors | length) > 0 then "error " + ($errors[0] | message | plain)
    else "none" end'

# Whether a key Linear knows may change cards, for `status` and `linear key`
# to say. It asks WRITE_QUERY, and never stops: what it found is in how it
# returns, as with linear_key_state.
#   linear_key_writes <key>
# It returns:
#   0  the key can change cards
#   1  it cannot
#   3  that was not checked; why is on stderr, with any key in what Linear
#      said shown as <the key>
# Only Linear's own answer decides, at any HTTP status: a 403 that names the
# write scope is a refusal, not a rejected key, since the key has said whose
# it is by now.
linear_key_writes() {
  local key=$1 out status verdict
  # linear_post prints nothing on stdout when it stops, only why on stderr.
  if ! out=$(linear_post "$key" "$WRITE_QUERY" 2>&1); then
    printf '%s\n' "$(first_sentence "$out")" >&2
    return 3
  fi
  status=${out##*$'\n'}
  out=${out%$'\n'*}
  # What jq prints decides, not how it exits: jq 1.6 exits zero when it is
  # given no JSON at all.
  verdict=$(printf '%s' "$out" | jq -r "$PLAIN_DEF$WRITE_VERDICT" 2>/dev/null) || verdict=
  case $verdict in
    can) return 0 ;;
    cannot) return 1 ;;
    none) printf "Linear's answer did not say whether the key can change cards\n" >&2 ;;
    'error '*) verdict=${verdict#error }
      printf 'Linear answered with an error%s\n' "${verdict:+: ${verdict//"$key"/<the key>}}" >&2 ;;
    *) printf 'something between this machine and Linear answered for it, with HTTP status %s\n' "$status" >&2 ;;
  esac
  return 3
}

# The kinds of status an open card is in, as Linear names them, in the order
# Linear shows them. A card that is done, cancelled or a duplicate is in one
# of the other kinds, and is never asked for.
OPEN_TYPES='["triage","backlog","unstarted","started"]'
# A jq def: the IssueFilter that picks the cards of some card IDs, a JSON
# list of IDs in upper case, by each card's team and number, as
#   {or: [{and: [{team: {key: {eq: "ABC"}}}, {number: {in: [1, 2]}}]}, ...]}
# with an and of its own for each team's key and numbers. Linear joins the
# fields of one item of an or with or too, so {or: [{team, number}]} would
# pick every card of the team, and every card of another team with one of
# the numbers, up to the question's first, which are the newest. Each
# question that names cards by their IDs builds its filter with it.
#   ["ABC-1","ABC-2","XYZ-1"] | cards_named
CARDS_NAMED_DEF='
  def cards_named:
    {or: (group_by(sub("-[0-9]+$"; ""))
      | map({and: [{team: {key: {eq: (.[0] | sub("-[0-9]+$"; ""))}}},
                   {number: {in: (map(sub("^.*-"; "") | tonumber) | unique)}}]}))};'
# How many cards to ask for at a time, and how many times to ask before
# deciding that Linear will never say it has no more.
LINEAR_PAGE=100
LINEAR_PAGES=50
# For `task ls --json`: how many cards one question about blockers asks
# about, and how many of each card's relations it reads. Linear caps what one
# question may cost, and a list inside a list counts once for each card it is
# asked of, however few it holds (SLICE_RELATIONS), so both are kept small. A
# card with more relations than are read may have blockers that were not
# read, which the list says of it.
LIST_BLOCKED=50
LIST_RELATIONS=20

# The teams Linear knows of those asked for, their open statuses, and one page
# of their open cards, with when each was last changed. Linear pages through
# the cards in the order it is asked for, each page starting where the last
# ended. That order is when each card was made, which nothing changes: in the
# order they were last changed, a card edited while the pages are fetched
# would move onto a page already fetched, and never be listed. Each card
# comes with Linear's own id for it, its parent, and the first of the
# relations that name it as the related card, archived or not, since
# archiving a card archives its relations with it (CARD_BLOCKERS_READ). That
# one tells whether any card is related to it at all, and so whether one may
# block it: the blockers themselves are asked for afterwards, of those cards
# alone (LIST_BLOCKERS_QUERY), since reading them here would cost every card
# on the page a list of them. The first of its sub-issues tells the same way
# whether it has any, as a card whose sub-issues have all merged has though
# no card of the list names it as its parent: they are asked for afterwards,
# with those of the parents the cards name (LIST_SUBS_QUERY), and it leaves
# archived ones out, as that question does. Each card comes with its ocnus
# attachment too, whose URL starts with $holder, HOLDER_URL
# (linear-holder.sh): its title and subtitle, which say which machine holds
# the card and the card's newest hand-off, and when it was last written, but
# never its metadata, which carries the card's whole log.
LIST_QUERY='query($teams: [String!], $types: [String!], $holder: String, $first: Int, $after: String) {
  teams(filter: {key: {in: $teams}}) { nodes { key } }
  workflowStates(first: 250, filter: {team: {key: {in: $teams}}, type: {in: $types}}) {
    nodes { name type position team { key } }
  }
  issues(first: $first, after: $after, orderBy: createdAt,
      filter: {team: {key: {in: $teams}}, state: {type: {in: $types}}}) {
    nodes { id identifier title url updatedAt state { name type position }
      parent { id identifier title }
      inverseRelations(first: 1, includeArchived: true) { nodes { id } }
      children(first: 1) { nodes { id } }
      attachments(first: 1, filter: {url: {startsWith: $holder}}) { nodes { url title subtitle updatedAt } } }
    pageInfo { hasNextPage endCursor }
  }
}'

# One page of the sub-issues of some cards, the parents the open cards name
# and the open cards that have a sub-issue, by Linear's own ids for them:
# every sub-issue, whatever its status and its team, with when it was made,
# the kind of status it is in and which of the cards it is a sub-issue of.
# All the parents are asked about in one question, which is paged through as
# the list is, in the order the sub-issues were made, so that no parent's
# count stops short.
LIST_SUBS_QUERY='query($parents: [ID!], $first: Int, $after: String) {
  issues(first: $first, after: $after, orderBy: createdAt, filter: {parent: {id: {in: $parents}}}) {
    nodes { identifier createdAt state { type } parent { id } }
    pageInfo { hasNextPage endCursor }
  }
}'

# The relations of some cards, by Linear's own ids for them, that name each
# as the related card, as CARD_BLOCKERS_READ reads them for one card,
# archived or not, with the other card's title too, and whether it is in
# Linear's trash. Those of the kind "blocks" name a card that blocks it.
# Whether a card has more of them than were read comes with them.
LIST_BLOCKERS_QUERY='query($ids: [ID!], $first: Int) {
  issues(first: $first, filter: {id: {in: $ids}}) {
    nodes { id
      inverseRelations(first: '$LIST_RELATIONS', includeArchived: true) { nodes { type issue { identifier title trashed state { name type } } } pageInfo { hasNextPage } } }
  }
}'

# What tells whether a card of the list waits to start, or has not started,
# for LIST_ASK and LIST_SHAPE: by its status in a team with no map, and in a
# team with a map by what the store holds of it in the space too, since a
# map can put a card that is not approved in a not-started status and keep
# an approved one out of it (moves.sh). $records is what moves_records
# prints, and $space the space. A card is one of the list's, with its
# identifier and its parent's.
#   - mapped is whether the team an ID starts with has a map.
#   - recorded($as) is whether the store has the ID's approval in the space,
#     for "approved", or its start, for "started".
#   - waiting is whether the card waits to start, as far as the list's own
#     pages tell: in a team with no map, it is in a not-started status; in a
#     team with a map, the store has its approval, or that of its parent, the
#     card it was sliced from, and not its start.
#   - unbegun is whether the card has not started, approved or not, as far
#     as the list's own pages tell: it is in a status of type triage, backlog
#     or unstarted, as Triage, Backlog and Todo are, and, in a team with a
#     map, the store does not have its start.
#   - done is whether a card that blocks another, as READ_SHAPE gives it, no
#     longer holds it: it is in a completed status, or, in a team with a map,
#     the store has its merge, in any space (CHAIN_VERDICTS, in chain.sh).
LIST_DEFS='
  def mapped: (sub("-[0-9]+$"; "") | ascii_upcase) as $team | any($records.teams[]; . == $team);
  def recorded($as): . as $id | any(($records.spaces[$space][$as] // [])[]; . == $id);
  def done: .status.type == "completed"
    or (((.id | strings) // "" | mapped) and (.id as $id | any($records.spaces[]?.merged[]?; . == $id)));
  def waiting: ((.identifier | strings) // "") as $id
    | ((.parent | objects | .identifier | strings) // "") as $above
    | if $id | mapped then (($id | recorded("approved")) or ($above | recorded("approved"))) and ($id | recorded("started") | not)
      else .state.type? == "unstarted" end;
  def unbegun: ((.identifier | strings) // "") as $id
    | (.state.type? as $type | any("triage", "backlog", "unstarted"; . == $type))
      and (($id | mapped | not) or ($id | recorded("started") | not));'

# From the pages of the list (as for LIST_SHAPE, on stdin), what `task ls
# --json` asks Linear next, by Linear's own ids: parents, the cards whose
# sub-issues to read, which are the parents the cards name and the cards
# that have a sub-issue (LIST_QUERY's children); and ids, the cards whose
# blockers to read, which are the cards that some card is related to and
# the parents of the cards that wait to start or have not started
# (LIST_DEFS), since a card that blocks its parent holds such a card too.
# Each id is there once.
LIST_ASK=$LIST_DEFS'
  [.[].list.issues.nodes[]?] as $cards
  | {parents: ([$cards[]
                | .parent.id?, (select((.children.nodes? // []) | length > 0) | .id?)
                | strings] | unique),
     ids: ([$cards[]
            | (select((.inverseRelations.nodes? // []) | length > 0) | .id?),
              (select(waiting or unbegun) | .parent.id?)
            | strings] | unique)}'

# Turn what Linear answered (on stdin, a line of JSON for each answer, under
# a name that says which question it answers: list for a page of the list,
# subs for a page of sub-issues and blockers for an answer about blockers)
# into the list: every open status, in Linear's order, with its cards. Teams
# often share a status name; a status of one name and kind is one group,
# whichever teams have it. $space, $teams, $types, $detail, $past and
# $records are given by the caller.
#   - Under each status the card changed last comes first. Cards changed at
#     the same moment keep the order Linear gave them in.
#   - Should a card come on two pages, the first copy is kept.
#   - The statuses are the ones the first page names, and any a card is in
#     that it did not, such as one made while the pages were fetched, so that
#     no card is dropped for want of a group.
#   - A closed status is never listed, should Linear send one.
# A card is its id, title and url. When $detail is true, it also says where
# it stands, from the other two questions' answers:
#   - parent is the card it is a sub-issue of, with how many sub-issues that
#     card has and how many of them are done, which is in a completed status.
#     Every sub-issue counts, whatever its status. place is where the card
#     comes among them, from 1, in the order they were made, the order
#     READ_SHAPE gives subIssues in; it is null should the card not be among
#     them, as when its parent changed between the questions. Both are null
#     for a card with no parent.
#   - children is the card's own sub-issues, as {subIssues, done}: how many
#     it has and how many of them are done, counted as a parent's are, so
#     that an open card whose sub-issues have all merged, which no card of
#     the list names as its parent, can be told from one with none. It is
#     null for a card with none.
#   - blockedBy is the cards that block it, done or not, archived or not, as
#     READ_SHAPE gives them, and none for a card no card is related to. A card
#     in Linear's trash has been deleted, and blocks nothing.
#   - waits is whether it waits to start: approved, and not started. In a
#     team with no map, that is a card in a not-started status. In a team
#     with a map, it is a card whose approval the store has in the space, or
#     its parent's, and not its start, whatever status it is in (LIST_DEFS);
#     and one of its own sub-issues that has started, or is done, has started
#     it, as a slice's start moves the card it was sliced from. Its
#     sub-issues start it only when a card of the list names it as its
#     parent, $named, as before the list read a card's own sub-issues for
#     its children, so that a card whose sub-issues are all done waits and
#     is held as it was.
#   - held is whether it has not started and a card that blocks it or its
#     parent is not done (done, in LIST_DEFS), the test card_branch applies
#     to a card `task start` is given (task.sh). It has not started when it
#     waits to start, or when it is unbegun (LIST_DEFS), approved or not,
#     and none of its own sub-issues has started or is done, those that
#     start it as for waits, so a card in Triage, Backlog or Todo can be
#     held, and a card that has started, as one in progress, never is. With
#     stacking on, its slice below holds it no more once its review step has
#     handed on to pr: the one of its own blockers among its parent's
#     sub-issues, done or not, that STACK_BELOW_DEF takes, from $past, the
#     cards past their review step in the space, and the blockers read of
#     each card of the list, nor do those of them it needs that are past
#     their review step too (stack.sh). waitsOn is the cards that hold it,
#     its own blockers and then its parent's, each once, and none when it is
#     not held.
#   - blockersCut is true when blockers may be missing from that: the card
#     has more relations than were read, or its parent has, when the parent's
#     can hold it, or Linear's answer left one of the two out.
#   - holder is the machine its ocnus attachment names (linear-holder.sh),
#     from the attachment's title and subtitle alone, as {machine, released,
#     at, step}: the machine, whether it has released the card or holds it,
#     when it last wrote the attachment, which it does at each of its
#     hand-offs (holder_sync) and at its handover, and the step of the card's
#     newest hand-off. It is null for a card with no attachment at its own
#     URL ($holder and its ID), for one whose title or subtitle is not as
#     ocnus writes them, and for one whose run has ended, `<step> done, then
#     merged`, which holds the card for no machine (holder_ended).
# With the detail, the list also gives machine, this machine's name
# ($machine), or null when it has none, so that a program can tell a card
# another machine holds from one this machine holds.
# A sub-issue or a blocker that is not in the form Linear gives it in did not
# come from Linear, so nothing is listed. The list's own pages are read as
# they always were: a card with no parent or relations in the answer has
# neither.
LIST_SHAPE=$LIST_DEFS'
  def text: if type == "string" then . else error("unreadable") end;
  def nodes: if (.issues.nodes | type) == "array" then .issues.nodes[] else error("unreadable") end;
  def status: if type == "object" then {name: (.name | text), type: (.type | text)} else error("unreadable") end;
  ($types | to_entries | map({key: .value, value: .key}) | from_entries) as $rank
  | [.[] | .list | values] as $pages
  | $pages[0] as $first
  | ([$pages[].issues.nodes[]] | to_entries | unique_by(.value.identifier)
      | sort_by([.value.updatedAt, -.key]) | reverse | map(.value)) as $cards
  | ([.[] | .subs | values | nodes
        | {id: (.identifier | text), at: (.createdAt | text), done: ((.state.type | text) == "completed"),
           type: (.state.type | text), of: (.parent.id | text)}]
      | to_entries | unique_by(.value.id) | sort_by([.value.at, .key]) | map(.value)
      | group_by(.of) | map({key: .[0].of, value: .}) | from_entries) as $subs
  | ([.[] | .blockers | values | nodes
        | {key: (.id | text),
           value: (.inverseRelations
             | if type == "object" and (.nodes | type) == "array" and (.pageInfo.hasNextPage | type) == "boolean"
               then {cut: .pageInfo.hasNextPage,
                     by: [.nodes[] | select((.type | text) == "blocks") | .issue
                          | if type == "object"
                            then select(.trashed != true)
                              | {id: (.identifier | text), title: (.title | text), status: (.state | status)}
                            else error("unreadable") end]}
               else error("unreadable") end)}]
      | from_entries) as $read
  | def none: {by: [], cut: false};
    def read($id): if ($id | type) == "string" and ($read | has($id)) then $read[$id] else {by: [], cut: true} end;
    def holding: ((.identifier | strings) // "") as $id
      | ([.attachments | objects | .nodes | arrays | .[] | objects | select(.url == $holder + $id)] | first) as $a
      | if $a == null then null
        else ([$a.title | strings | capture("^ocnus: (?<how>held|released) by (?<machine>[A-Za-z0-9._-]+)$")] | first) as $t
          | ([$a.subtitle | strings | capture("^(?<step>[^ ,]+) (?<status>[^ ,]+)(, then (?<next>[^ ,]+))?$")] | first) as $s
          | if $t == null or $s == null or ($a.updatedAt | type) != "string" then null
            elif $s.status == "done" and $s.next == "merged" then null
            else {machine: $t.machine, released: ($t.how == "released"), at: $a.updatedAt, step: $s.step} end
        end;
    ([$cards[] | select(.identifier | type == "string") | {key: .identifier, value: [read(.id).by[].id]}]
      | from_entries) as $needs
    | ([$cards[] | .parent | objects | .id | strings | {key: ., value: true}] | from_entries) as $named
    | def detail:
      . as $card
      | (if .parent == null then null
         elif (.parent | type) == "object"
           then .parent | {key: (.id | text), id: (.identifier | text), title: (.title | text)}
         else error("unreadable") end) as $parent
      | (if $parent == null then [] else $subs[$parent.key] // [] end) as $among
      | (if (.id | type) == "string" then $subs[.id] // [] else [] end) as $mine
      | (if (.id | type) == "string" and $named[.id] == true then $mine else [] end) as $starts
      | any($starts[]; .done or (if .id | mapped then .id | recorded("started") else .type == "started" end)) as $begun
      | (waiting and ((((.identifier | strings) // "") | mapped | not) or ($begun | not))) as $waits
      | ($waits or (unbegun and ($begun | not))) as $before
      | (if ((.inverseRelations.nodes? // []) | length) > 0 then read(.id) else none end) as $own
      | (if $parent != null and $before then read($parent.key) else none end) as $above
      | ([$own.by[] | select(.id as $b | any($among[]; .id == $b)) | {id, done: done}]
         | freed($past; $needs)) as $freed
      | (reduce ($own.by[], $above.by[] | select((done | not) and (.id as $b | any($freed[]; . == $b) | not))) as $by ([];
           if any(.[]; .id == $by.id) then . else . + [$by] end)) as $open
      | ($before and ($open | length) > 0) as $held
      | {parent: (if $parent == null then null
           else {id: $parent.id, title: $parent.title, subIssues: ($among | length),
                 done: ([$among[] | select(.done)] | length)} end),
         place: (($among | map(.id) | index($card.identifier)) as $at | if $at == null then null else $at + 1 end),
         children: (if ($mine | length) == 0 then null
           else {subIssues: ($mine | length), done: ([$mine[] | select(.done)] | length)} end),
         blockedBy: $own.by,
         blockersCut: ($own.cut or $above.cut),
         waits: $waits,
         held: $held,
         waitsOn: (if $held then $open else [] end),
         holder: holding};
    {
      missing: ($teams - [$first.teams.nodes[].key]),
      space: $space,
      teams: $teams
    }
    + (if $detail then {machine: $machine} else {} end)
    + {
      statuses: [
        ($first.workflowStates.nodes + [$cards[].state])
        | map(select($rank[.type] != null))
        | group_by([.type, .name])
        | map({name: .[0].name, type: .[0].type, position: ((map(.position | numbers) | min) // 1000000)})
        | sort_by([$rank[.type], .position, .name])
        | .[]
        | . as $status
        | {
            name: $status.name,
            type: $status.type,
            cards: [
              $cards[]
              | select(.state.name == $status.name and .state.type == $status.type)
              | {id: .identifier, title: .title, url: .url} + (if $detail then detail else {} end)
            ]
          }
      ]
    }'

# Ask Linear a question that pages through cards, up to the last page, and
# print each page's answer as a line of JSON under a name, like
# {"list": <the answer>}, for LIST_SHAPE to tell the questions' answers
# apart by. The query takes $first and $after with the variables given, and
# answers with issues { nodes pageInfo { hasNextPage endCursor } }. When the
# pages cannot be read to the last one, it stops, as die does: what came so
# far would pass a part for the whole. Each page is asked with the ask
# given, linear_ask or, for a question the views repeat, linear_ask_cached
# (linear-cache.sh), or linear_ask when none is given.
#   linear_pages <key> <name> <what the pages hold, for a message> <query> <its other variables, as JSON> [<the ask>]
linear_pages() {
  local key=$1 name=$2 what=$3 query=$4 base=$5 ask=${6:-linear_ask} vars data after='' more asked=0
  while :; do
    asked=$((asked + 1))
    [ "$asked" -le "$LINEAR_PAGES" ] ||
      die "Linear still had more $what after $LINEAR_PAGES pages of $LINEAR_PAGE, which is more than ocnus lists."
    vars=$(jq -cn --argjson base "$base" --argjson first "$LINEAR_PAGE" --arg after "$after" \
      '$base + {first: $first, after: (if $after == "" then null else $after end)}') ||
      die "could not put a question to Linear together."
    data=$("$ask" "$key" "$query" "$vars") || exit 1
    printf '{"%s":%s}\n' "$name" "$data"
    more=$(printf '%s' "$data" | jq -r '.issues.pageInfo.hasNextPage == true' 2>/dev/null) ||
      die "Linear's answer was not one ocnus can read."
    [ "$more" = true ] || break
    # Listing what came so far would pass a part of the list for the whole.
    after=$(printf '%s' "$data" | jq -r '.issues.pageInfo.endCursor | strings' 2>/dev/null) || after=
    [ -n "$after" ] ||
      die "Linear said it had more $what but not where the next ones start, so the list would be cut short."
  done
}

# Print the open cards of some Linear teams as one line of JSON, grouped by
# status:
#   {"space":"demo","teams":["ABC"],"statuses":[
#     {"name":"Backlog","type":"backlog","cards":[{"id":"ABC-1","title":"…","url":"…"}]}]}
# Every open status of the teams is there, with no cards when it has none.
# With the detail, which `task ls --json` asks for, each card also says
# where it stands (LIST_SHAPE):
#   {"id":"ABC-123","title":"…","url":"…",
#    "parent":{"id":"ABC-100","title":"…","subIssues":3,"done":1},"place":2,"children":null,
#    "blockedBy":[{"id":"ABC-122","title":"…","status":{"name":"In Progress","type":"started"}}],
#    "blockersCut":false,"waits":true,"held":true,
#    "waitsOn":[{"id":"ABC-122","title":"…","status":{"name":"In Progress","type":"started"}}],
#    "holder":{"machine":"mac-b","released":true,"at":"2026-12-08T14:02:11.000Z","step":"plan"}}
# and the list gives this machine's name, as "machine", after "teams", or
# null for a machine with none (machine_name, in machine.sh).
# That takes up to two more questions, each asked only when the list holds
# something to ask about: the sub-issues of the parents the cards name and
# of the cards that have any, all in one question, paged to its end, and
# then the blockers of the cards that some card is related to and of the
# parents of the cards that wait to start or have not started, LIST_BLOCKED
# cards at a time. When one of them fails, or cannot be read to its end,
# nothing is printed, as for the list itself. Which cards of a team with a
# map wait to start, or have started, is told from the store (moves_records,
# in moves.sh), which is read first, and only for the detail: when a map or
# the store cannot be read, it stops and says why, before Linear is asked.
# The views run `task ls` on their timers, so each of its questions is
# asked through the cache, which serves them all one answer for a while
# (linear_ask_cached, in linear-cache.sh).
#   linear_open_cards <space> <true, for the detail, or false> <team key>...
linear_open_cards() {
  local space=$1 detail=$2 key teams pages ask count at=0 vars data list missing past me='' machine=null
  local records='{"teams":[],"spaces":{}}'
  shift 2
  linear_tools
  key=$(linear_saved_key) || exit 1
  if [ "$detail" = true ]; then records=$(moves_records) || exit 1; fi
  teams=$(printf '%s\n' "$@" | jq -Rcn '[inputs]')
  pages=$(linear_pages "$key" list cards "$LIST_QUERY" \
    "$(jq -cn --argjson teams "$teams" --argjson types "$OPEN_TYPES" --arg holder "$HOLDER_URL" \
      '{teams: $teams, types: $types, holder: $holder}')" linear_ask_cached) || exit 1
  if [ "$detail" = true ]; then
    # The pages go to jq on stdin, here and below, not as an argument: a
    # long list of cards is more than a command's arguments may hold.
    ask=$(printf '%s\n' "$pages" | jq -cs --arg space "$space" --argjson records "$records" "$LIST_ASK" 2>/dev/null) ||
      die "Linear's answer was not one ocnus can read."
    if [ "$(printf '%s' "$ask" | jq -r '.parents | length')" != 0 ]; then
      data=$(linear_pages "$key" subs sub-issues "$LIST_SUBS_QUERY" "$(printf '%s' "$ask" | jq -c '{parents}')" linear_ask_cached) ||
        exit 1
      pages+=$'\n'$data
    fi
    count=$(printf '%s' "$ask" | jq -r '.ids | length')
    while [ "$at" -lt "$count" ]; do
      # As many cards are asked for as are named, and no more.
      vars=$(printf '%s' "$ask" |
        jq -c --argjson at "$at" --argjson n "$LIST_BLOCKED" '.ids[$at:($at + $n)] | {ids: ., first: length}')
      data=$(linear_ask_cached "$key" "$LIST_BLOCKERS_QUERY" "$vars") || exit 1
      pages+=$'\n'"{\"blockers\":$data}"
      at=$((at + LIST_BLOCKED))
    done
  fi
  # The cards of the space past their review step, which with stacking on
  # no more hold the slices above them.
  past=$(stack_past | jq -c --arg space "$space" '.[$space] // []' 2>/dev/null) || past='[]'
  # This machine's name, which the detail gives, so that a card another
  # machine holds can be told from one this machine holds.
  if [ "$detail" = true ] && me=$(machine_name); then machine=$(jq -cn --arg me "$me" '$me'); fi
  list=$(printf '%s\n' "$pages" |
    jq -cs --arg space "$space" --argjson teams "$teams" --argjson types "$OPEN_TYPES" --argjson detail "$detail" \
      --argjson past "${past:-[]}" --argjson records "$records" --arg holder "$HOLDER_URL" --argjson machine "$machine" \
      "$STACK_BELOW_DEF$LIST_SHAPE" 2>/dev/null) ||
    die "Linear's answer was not one ocnus can read."
  missing=$(printf '%s' "$list" | jq -r '.missing | join(", ")')
  [ -z "$missing" ] ||
    die "Linear has no team with the key $missing that the saved key can see. See the space's teams with: ocnus space team $space"
  printf '%s' "$list" | jq -c 'del(.missing)'
}

# How many of a card's relations, and of its parent's, the card's question
# reads, to find the cards that block it. A card with more than that has
# blockers that were not read, which CARD_SHAPE says.
CARD_RELATIONS=50
# A card's relations of every kind that name it as the related card. Those of
# the kind "blocks" name a card that blocks it, its blocker, as their issue,
# with the card that blocker was sliced from, which says whether it is the
# slice below a slice (stack.sh). They are read archived or not: Linear
# leaves an archived card's relations out of a list that does not ask for
# them, and an archived blocker is judged by its status, so that a canceled
# one still holds the card (linear-waiting.sh). Each blocker says whether it
# is in Linear's trash, which a list that asks for archived cards gives back
# too: it has been deleted, and blocks nothing.
CARD_BLOCKERS_READ='inverseRelations(first: '$CARD_RELATIONS', includeArchived: true) {
        nodes { type issue { identifier trashed state { name type } parent { identifier } } } pageInfo { hasNextPage } }'
# Find a card by its team's key and its number, as Linear keeps them: ABC-122
# is team ABC, number 122. Its title, its status, its labels, the card it was
# sliced from, its parent, and the cards that block either of them, come with
# it.
CARD_QUERY='query($team: String!, $number: Float!) {
  issues(first: 1, filter: {team: {key: {eq: $team}}, number: {eq: $number}}) {
    nodes { identifier title state { name } labels { nodes { name parent { name } } }
      '$CARD_BLOCKERS_READ'
      parent { identifier
        '$CARD_BLOCKERS_READ' } }
  }
}'
# The label group a card's type is in. sdlc-define sets the type there.
TYPE_GROUP=Type
# The label group that says which path a card's write-up takes: its quick
# label has `task new` take the quick path, and its research label start the
# card at the research step (task_new, in task.sh). The human makes the
# group and its labels in Linear, as they make the Type group.
FLOW_GROUP=Flow
# The label group that says a card is to be handed over to another machine,
# and its label that says when: before build has the card's approval
# release it with task handover, in place of task start, for another machine
# to pick up and build (sdlc-breakdown), and the release take the label off
# (handover_label_off, in linear-machine.sh). linear read shows it. The
# human makes the group and its label in Linear, as they make the Type group.
# Not HANDOVER_GROUP, which handover.sh sets to the cards a handover takes
# together: once both files had loaded, the one name held whichever was set
# last, and the release looked for the label in a group named for a card.
HANDOVER_LABEL_GROUP=Handover
HANDOVER_BEFORE_BUILD='before build'
# Turn Linear's answer to CARD_QUERY into the card, {id, title, type, flow,
# parent, status, blockers, blockersCut}, or "none" when Linear has no such
# card. type is null when the card has no label in the Type group ($group),
# flow when it has none in the Flow group ($flow), parent, the parent's ID,
# when it has no parent, and status, the name of its status, when the answer
# has none. blockers are the cards that block it and those
# that block its parent, each as {id, status, type, of, parent}: its ID, the
# name and kind of its status (completed for a card that is done), the ID of
# the card it blocks, and the ID of the card it was sliced from, or null. A
# blocker in Linear's trash has been deleted, and is left out. blockersCut is true when the card or its parent has more
# relations than were read, so that blockers may not be all of them. An
# answer with no list of cards in it is not Linear saying it has none, so it
# is an error.
CARD_SHAPE='
  def blockers: (.identifier? | strings) as $of
    | [.inverseRelations.nodes[]? | select(.type? == "blocks") | .issue
       | select((.identifier? | strings) and .trashed? != true)
       | {id: .identifier, status: ((.state.name? | strings) // ""), type: ((.state.type? | strings) // ""), of: $of,
          parent: ((.parent.identifier? | strings) // null)}];
  def cut: .inverseRelations.pageInfo.hasNextPage? == true;
  if (.issues.nodes | type) != "array" then error("no list of cards")
  elif (.issues.nodes | length) == 0 then "none"
  else .issues.nodes[0]
    | {id: .identifier, title: (.title // ""),
       type: ([.labels.nodes[]? | select(.parent.name? == $group) | .name] | first),
       flow: ([.labels.nodes[]? | select(.parent.name? == $flow) | .name] | first),
       parent: ((.parent.identifier? | strings) // null),
       status: ((.state.name? | strings) // null),
       blockers: (blockers + (if (.parent | type) == "object" then (.parent | blockers) else [] end)),
       blockersCut: (cut or ((.parent | type) == "object" and (.parent | cut)))}
  end'

# Print one card as one line of JSON, or stop and say why:
#   {"id":"ABC-122","title":"Export orders as CSV","type":"feat","flow":"quick","parent":"ABC-100","status":"Todo",
#    "blockers":[{"id":"ABC-121","status":"In Progress","type":"started","of":"ABC-122","parent":"ABC-100"}],
#    "blockersCut":false}
# type is null when the card has no label in the Type group, flow when it has
# none in the Flow group, parent when it has no parent, and status when Linear
# did not say it. blockers are the
# cards that block it or its parent, done or not (CARD_SHAPE).
#   linear_card <card ID, in upper case>
linear_card() {
  local card=$1 key vars data found
  linear_tools
  key=$(linear_saved_key) || exit 1
  vars=$(jq -cn --arg team "${card%-*}" --arg number "${card##*-}" \
    '{team: $team, number: ($number | tonumber)}' 2>/dev/null) ||
    die "'$card' is not a card ID like ABC-122."
  data=$(linear_ask "$key" "$CARD_QUERY" "$vars") || exit 1
  found=$(printf '%s' "$data" | jq -c --arg group "$TYPE_GROUP" --arg flow "$FLOW_GROUP" "$CARD_SHAPE" 2>/dev/null) || found=
  case $found in
    '') die "Linear's answer was not one ocnus can read. Something between this machine and Linear may be answering for it." ;;
    '"none"') die "Linear has no card $card that the saved key can see. Check the ID, then run this again." ;;
  esac
  printf '%s\n' "$found"
}

# Whether Linear has a card, for `task new` to check before it starts one, and
# for `task start` when it is given the card's type and title. It asks the
# same question as linear_card, but it never stops: what it found is in how
# it returns.
#   linear_card_known <card ID, in upper case>
# It returns how that went:
#   0  Linear has the card, which it prints on stdout as linear_card does
#   1  Linear has no such card, that the saved key can see
#   2  no key is saved, so nothing was asked
#   3  Linear could not be asked; why is on stderr
# Only 1 is a no. The rest leave the card to start, so that a missing key,
# the network or a rejected key never keeps an agent from starting. Only 0
# prints anything on stdout.
linear_card_known() {
  local card=$1 key=${LINEAR_API_KEY:-} tool vars data found
  [ -n "$key" ] || return 2
  for tool in curl jq; do
    command -v "$tool" >/dev/null 2>&1 || { printf '%s is not installed\n' "$tool" >&2; return 3; }
  done
  [[ $key =~ $KEY_RE ]] || { printf 'LINEAR_API_KEY does not hold a Linear API key\n' >&2; return 3; }
  vars=$(jq -cn --arg team "${card%-*}" --arg number "${card##*-}" \
    '{team: $team, number: ($number | tonumber)}' 2>/dev/null) ||
    { printf '%s is not a card ID\n' "$card" >&2; return 3; }
  # linear_ask stops with its own message, on stderr, when it cannot ask.
  data=$(linear_ask "$key" "$CARD_QUERY" "$vars") || return 3
  # Judged by what jq prints: some versions exit zero on an empty answer. Only
  # a real list counts (CARD_SHAPE), and a missing one must not read as
  # Linear saying it has no such card.
  found=$(printf '%s' "$data" | jq -c --arg group "$TYPE_GROUP" --arg flow "$FLOW_GROUP" "$CARD_SHAPE" 2>/dev/null) || found=
  case $found in
    '"none"') return 1 ;;
    '{'*) printf '%s\n' "$found" ;;
    *) printf "Linear's answer was not one ocnus can read\n" >&2; return 3 ;;
  esac
}

# Save the human's Linear API key as LINEAR_API_KEY in ocnus's env file,
# once Linear has said whose it is, and say when the key cannot change cards
# or that could not be checked. The key is asked for or read from stdin,
# never taken as an argument, so that it stays out of the shell's history.
linear_key() {
  local key data who writes writes_rc=0
  [ "$#" -eq 0 ] ||
    die "usage: ocnus linear key (it asks for the key, or reads it from stdin; the key is never an argument)"
  # Before the key is asked for, so nobody pastes one for nothing.
  env_file_writable LINEAR_API_KEY
  linear_tools
  read_secret 'Linear API key (it is not shown as you type or paste it): '
  key=$SECRET
  [ -n "$key" ] || die "no key was given. Make one in $KEY_PLACE, then run this again."
  [[ $key =~ $KEY_RE ]] ||
    die "that is not a Linear API key. A key is lin_api_ and then letters and digits. Make one in $KEY_PLACE."
  data=$(linear_ask "$key" "$VIEWER_QUERY") || die "the key was not saved."
  # Linear always says who a good key belongs to. An answer that names nobody
  # did not come from Linear, so it checked nothing. What jq prints decides,
  # not how it exits: jq 1.6 exits zero for -e when it is given no JSON.
  [ -n "$(printf '%s' "$data" | jq -r '.viewer.id | strings' 2>/dev/null)" ] ||
    die "Linear's answer did not say whose key it is, so the key was not saved. Something between this machine and Linear may be answering for it."
  who=$(printf '%s' "$data" | jq -r '.viewer.name // empty' 2>/dev/null) || who=
  # Whether the key can change cards too. A key that cannot is still saved,
  # since task ls and the Cards panel work with it, and it is said below.
  writes=$(linear_key_writes "$key" 2>&1) || writes_rc=$?
  # The key gets one line, in place of any it had (common.sh).
  env_file_put LINEAR_API_KEY "$key" || die "could not write $ENV_FILE, so the key was not saved."
  say "Saved the Linear key of ${who:-a user with no name} in $ENV_FILE"
  case $writes_rc in
    0) ;;
    1) say "  note      $NO_WRITE_WHY" ;;
    *) say "  note      could not check whether the key can change cards${writes:+: $writes}" ;;
  esac
  # A key exported in the shell wins over the file, so a different one there
  # would go on being used.
  if [ -n "$KEY_EXPORTED" ] && [ "${LINEAR_API_KEY:-}" != "$key" ]; then
    say "  note      LINEAR_API_KEY is also set in your environment, to another key. That one is used while it is set, not the one just saved."
  fi
}
