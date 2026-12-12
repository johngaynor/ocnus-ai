# Linear: the ocnus attachment on a card, which says which machine holds the
# card, and carries the card's whole hand-off log from one machine to
# another. Sourced by cli/ocnus.
#
# A card's hand-offs are recorded in the store of the machine it was started
# on, and the skills, the brief and a team's map read the whole of a card's
# log, not just its newest hand-off. So when a card is handed over to
# another machine (handover.sh), its log goes with it, in one attachment
# that ocnus makes on the card in Linear, at HOLDER_URL and the card's ID.
# Linear keys an attachment by its URL on a card, so writing it again
# updates the one there, and a card has one such attachment however often it
# is handed over.
#
# Its title says who has the card, as `ocnus: held by <machine>` or `ocnus:
# released by <machine>`, and its subtitle the newest hand-off, as `<step>
# <status>, then <next>`. Its metadata is what ocnus reads back:
#   machine   the machine that holds the card, or released it
#   released  true once that machine has handed the card over, and false
#             while it holds it, once it has picked it up
#   at        when that machine wrote it, in UTC
#   step, status, next
#             the card's newest hand-off, which the subtitle says too
#   repos     the repos the card's work is in, none for a card that has no
#             branch, such as a write-up or researched card: for a card
#             handed over in its build phase, one for each worktree of its
#             task, as {repo, branch, head, wip: true} for one whose commits
#             the handover pushed to refs/ocnus/wip/<branch> on origin,
#             head being the commit pushed, or {repo, branch, wip: false}
#             for one with nothing its default branch lacks (handover.sh)
#   stack     for a card in its build phase in a stack of slices, stacked
#             on the slice below or the slice below another, the stack's
#             record, {cards, rows, links, merged} (stack_export, in
#             stack.sh): the slices of the stack, which task pickup picks up
#             together, and task pickup --take takes together from a
#             machine that is lost, the card's rows of the stacks and
#             github_stacks tables, which it records (stack_import), and the
#             merge of each slice below that has merged, which it records
#             too (stack_merged_sql). Each hand-off writes it while the card
#             is in a stack, and it goes once the card is in none; a
#             handover writes it as it hands the whole stack over. An
#             ocnus from before LAB-538 wrote, at each hand-off, the text
#             that said why the card was in a stack, which task pickup
#             refuses, as no stack can be rebuilt from it
#   log       the card's hand-offs, oldest first, as one string of JSON
#             (log_export), so that Linear keeps it as it was given
#   from      the machine the holder picked the card up from, or took it
#             from with task pickup --take (handover.sh)
#   taken     the machines the card was taken from before a run took over
#             one that had ended, which keeps them in place of from and of
#             the log's rows, so that each of them still sees the card was
#             taken from it (holder_sync, holder_took); each later write
#             keeps it, a handover's too
#   parent    for a sub-issue released with the card it was sliced from,
#             as a handover of that card, approved and not started,
#             releases each (holder_release), that card's ID: the machine
#             that released it leaves it alone (holder_check), and a pickup
#             of that card holds it where it is picked up
#             (holder_hold_released), whose write drops it
#
# The attachment is the only thing ocnus writes on a card for a handover:
# no comment, no status and nothing else on it changes.

# What an attachment's URL starts with: an address that is never anyone's
# (RFC 2606), so that it leads nowhere and cannot be taken for a link a
# person made.
HOLDER_URL=https://ocnus.invalid/card/

# The question that writes the attachment, as attachmentCreate makes it or,
# for a card that has one at the same URL, updates it. Linear takes the card
# by its ID, such as ABC-122.
HOLDER_WRITE='mutation($input: AttachmentCreateInput!) {
  attachmentCreate(input: $input) { success attachment { url issue { identifier } } }
}'

# The question that reads it back, by its URL among the card's attachments.
# A card has one at that URL at most, so one is asked for.
HOLDER_READ='query($card: String!, $url: String!) {
  issue(id: $card) { identifier attachments(first: 1, filter: {url: {eq: $url}}) { nodes { url metadata } } }
}'

# Write the card's attachment: held by this machine, or released by it, with
# the metadata given, whose machine and released say which, and read back
# from Linear's answer that it was written on that card, or stop and say
# why. Its metadata is read back with holder_read, not here.
#   holder_write <card ID, in upper case> <the metadata, as JSON>
holder_write() {
  local card=$1 meta=$2 key vars made
  linear_tools
  key=$(linear_saved_key) || exit 1
  vars=$(jq -cn --arg card "$card" --arg url "$HOLDER_URL$card" --argjson meta "$meta" '
    {input: {issueId: $card, url: $url, metadata: $meta,
      title: ("ocnus: " + (if $meta.released then "released by " else "held by " end) + $meta.machine),
      subtitle: ($meta.step + " " + $meta.status + (if ($meta.next // "") == "" then "" else ", then " + $meta.next end))}}' \
    2>/dev/null) || die "could not put $card's attachment together."
  made=$(linear_ask "$key" "$HOLDER_WRITE" "$vars") || exit 1
  [ "$(printf '%s' "$made" | jq -r --arg card "$card" --arg url "$HOLDER_URL$card" '
      .attachmentCreate | type == "object" and .success == true and (.attachment | type == "object")
      and .attachment.url == $url and .attachment.issue.identifier? == $card' 2>/dev/null)" = true ] ||
    die "Linear's answer did not show ocnus's attachment written on $card. Look at $card in Linear."
}

# Print the metadata of the card's attachment, as one line of JSON, or
# nothing when the card has none, or stop and say why: Linear could not be
# asked, has no such card, or answered with something that is not one.
#   holder_read <card ID, in upper case>
holder_read() {
  local card=$1 key vars data out
  linear_tools
  key=$(linear_saved_key) || exit 1
  vars=$(jq -cn --arg card "$card" --arg url "$HOLDER_URL$card" '{card: $card, url: $url}') ||
    die "could not put the question about $card's attachment together."
  data=$(linear_ask "$key" "$HOLDER_READ" "$vars") || exit 1
  # Judged by what jq prints: some versions exit zero on an empty answer.
  out=$(printf '%s' "$data" | jq -c --arg card "$card" --arg url "$HOLDER_URL$card" '
    def text: type == "string" and length > 0;
    if (.issue | type) != "object" or .issue.identifier != $card or (.issue.attachments.nodes | type) != "array"
      then error("not the card")
    else [.issue.attachments.nodes[] | select(.url == $url)] | if length == 0 then {none: true}
      else .[0].metadata
        | if type == "object" and (.machine | text) and (.released | type) == "boolean" and (.at | text)
            and (.step | text) and (.status | text) and (.log | type) == "string"
          then {meta: .} else error("not the metadata ocnus writes") end
      end
    end' 2>/dev/null) || out=''
  case $out in
    '{"none":true}') return 0 ;;
    '{"meta":'*) printf '%s' "$out" | jq -c .meta ;;
    *) die "Linear's answer about $card's attachment was not one ocnus can read. Look at $card in Linear." ;;
  esac
}

# --- the log ----------------------------------------------------------------
#
# Each of the three that read the store, log_export, log_missing and
# log_import, readies it first (store_ready, in handoff.sh): they read the
# columns origin and origin_id, which a store made before handovers has
# only once store_ready has added them.

# Print the card's hand-offs in the space, oldest first, as one line of JSON:
# a list with an object for each, whose origin and id say where it was first
# recorded, this machine, named $3, and its id here for a row recorded here,
# and the origin and id it came with for a row picked up from another
# machine; and its time and lines, each null when it has none. The row a
# handover recorded here is left out: it says where the card went, which is
# no hand-off of its own.
#   log_export <space> <card ID, in upper case> <this machine's name>
log_export() {
  local s c
  s=$(sql_str "$1") c=$(sql_str "$2")
  store_ready || return 1
  store "$STORE" "select coalesce((select json_group_array(json(r)) from (
      select json_object('origin', coalesce(origin, $(sql_str "$3")),
        'id', cast(coalesce(origin_id, id) as integer), 'at', at, 'step', step, 'status', status,
        'next', next, 'summary', summary, 'flags', flags, 'question', question, 'options', options,
        'answer', answer, 'reason', reason, 'approved', approved, 'closed', closed, 'risk', risk,
        'findings', findings) as r
      from handoffs where space = $s and card = $c and step <> 'handover' order by id)), '[]');"
}

# The SQL that selects, from the log $3 (as log_export prints it), the rows
# the card's log in the space does not have yet, as the table missing, in
# the log's order, for this machine, named $4: a row whose origin is this
# machine counts by its id here, and any other by its origin and its id
# there. So a card that comes back to a machine it was on gets only the rows
# it has not seen. It prints several tables, a comma between them, for the
# with of the statement that uses them:
#   - lacking, the rows of the log that the card's log here does not have;
#   - extra, the card's rows here, but a handover row, that the log does
#     not have, by the same rule, recorded after this machine's latest
#     handover row of the card, if it has one: a row before it is one this
#     machine recorded before it saw the card go (holder_moved records the
#     handover row once task_handoff has stored the row);
#   - missing, the rows to add: none when this machine is ahead of the log,
#     and lacking otherwise.
# This machine is ahead when the log has rows it lacks, holds no row first
# recorded here, and this machine has a row of extra recorded after the
# newest of them, as when it carried the card on while the log's machine,
# which never had it from here, still held it in Linear (LAB-645): those
# rows would put the card back where that machine left it, so they are
# left out (log_ahead). A log that holds a row first recorded here comes
# from a machine that carried the card on from this one's rows, as a take
# carries the whole log of the machine it took the card from. Times are
# compared only where the two logs have split, so a machine whose rows are
# all in the log is never ahead, whatever its clock says, and a card that
# comes back to a machine it was on still gets the rows recorded since.
# With --lacking, missing is lacking, whatever extra holds: for a log that
# is a part of the card's, such as the merge of a slice below that a stack
# carries (stack_merged_sql, in stack.sh), and for a caller that has the
# attachment and judged this machine not ahead of it, as one whose
# attachment says the card was taken from here (holder_took), though its
# log holds none of this machine's rows: the rows this machine recorded
# before it saw the card taken, whether or not it could record its
# handover then, never make it ahead.
#   log_missing_sql <space> <card ID, in upper case> <the log> <this machine's name> [--lacking]
log_missing_sql() {
  local s c ahead='0'
  s=$(sql_str "$1") c=$(sql_str "$2")
  [ "${5:-}" = --lacking ] ||
    ahead="not exists (select 1 from json_each($(sql_str "$3")) as o where json_extract(o.value, '\$.origin') = $(sql_str "$4"))
      and exists (select 1 from extra where extra.at > (select max(json_extract(r, '\$.at')) from lacking))"
  printf "lacking as (
      select j.key as nth, j.value as r, json_extract(j.value, '\$.origin') as origin,
        cast(json_extract(j.value, '\$.id') as text) as origin_id
      from json_each(%s) as j
      where not exists (select 1 from handoffs h where h.space = %s and h.card = %s
        and ((json_extract(j.value, '\$.origin') = %s and h.origin is null
            and cast(h.id as text) = cast(json_extract(j.value, '\$.id') as text))
          or (h.origin = json_extract(j.value, '\$.origin')
            and h.origin_id = cast(json_extract(j.value, '\$.id') as text))))),
    extra as (
      select h.id, h.at from handoffs h
      where h.space = %s and h.card = %s and h.step <> 'handover'
        and h.id > coalesce((select max(id) from handoffs
          where space = h.space and card = h.card and step = 'handover'), 0)
        and not exists (select 1 from json_each(%s) as j
          where (json_extract(j.value, '\$.origin') = %s and h.origin is null
              and cast(h.id as text) = cast(json_extract(j.value, '\$.id') as text))
            or (h.origin = json_extract(j.value, '\$.origin')
              and h.origin_id = cast(json_extract(j.value, '\$.id') as text)))),
    missing as (select * from lacking where not (%s))" \
    "$(sql_str "$3")" "$s" "$c" "$(sql_str "$4")" "$s" "$c" "$(sql_str "$3")" "$(sql_str "$4")" "$ahead"
}

# How many of the rows of the log $3 the card's log in the space does not
# have yet and would add (log_missing_sql's missing), or fail when the store
# cannot be read.
#   log_missing <space> <card ID, in upper case> <the log> <this machine's name> [--lacking]
log_missing() {
  store_ready || return 1
  printf '%s\n' "with $(log_missing_sql "$@") select count(*) from missing;" | store "$STORE"
}

# When this machine is ahead of the log $3 (log_missing_sql), print the
# card's latest row here, but a handover row, and how many of the log's
# rows it lacks, on one line, \x1f between them: its step, its status, its
# next, or nothing, its time and the count. Otherwise print nothing. It
# fails when the store cannot be read.
#   log_ahead <space> <card ID, in upper case> <the log> <this machine's name> [--lacking]
log_ahead() {
  local s c
  s=$(sql_str "$1") c=$(sql_str "$2")
  store_ready || return 1
  printf '%s\n' "with $(log_missing_sql "$@")
    select h.step, h.status, coalesce(h.next, ''), h.at, (select count(*) from lacking)
    from handoffs h
    where h.space = $s and h.card = $c and h.step <> 'handover'
      and exists (select 1 from lacking) and not exists (select 1 from missing)
    order by h.id desc limit 1;" | store -separator $'\x1f' "$STORE"
}

# Add to the card's log in the space each row of the log $3 that it does not
# have yet and would add (log_missing_sql's missing: none when this machine
# is ahead of the log), in the log's order, after the rows it has, each
# with its time, its lines and where it was first recorded, in one
# statement. The SQL goes to sqlite3 on stdin, since a long log is too long
# for an argument. Then, when the card's latest row is still the row a
# handover recorded here, as when this machine picks up a card it released
# with nothing recorded of it since, that row goes: the card is this
# machine's again. It fails when the store cannot be written.
#   log_import <space> <card ID, in upper case> <the log> <this machine's name>
log_import() {
  store_ready || return 1
  printf '%s\n' "begin immediate;
    $(log_import_sql "$@")
    commit;" | store -bail "$STORE"
}

# The statements of log_import, without the transaction around them, so
# that task pickup can import the logs of every slice of a stack in one
# (handover.sh), and none of them when one fails. --lacking is log_missing_sql's.
#   log_import_sql <space> <card ID, in upper case> <the log> <this machine's name> [--lacking]
log_import_sql() {
  local s c
  s=$(sql_str "$1") c=$(sql_str "$2")
  printf '%s\n' "with $(log_missing_sql "$@")
    insert into handoffs (at, space, card, step, status, next, summary, flags, question, options,
      answer, reason, approved, closed, risk, findings, origin, origin_id)
    select json_extract(r, '\$.at'), $s, $c, json_extract(r, '\$.step'), json_extract(r, '\$.status'),
      json_extract(r, '\$.next'), json_extract(r, '\$.summary'), json_extract(r, '\$.flags'),
      json_extract(r, '\$.question'), json_extract(r, '\$.options'), json_extract(r, '\$.answer'),
      json_extract(r, '\$.reason'), json_extract(r, '\$.approved'), json_extract(r, '\$.closed'),
      json_extract(r, '\$.risk'), json_extract(r, '\$.findings'), origin, origin_id
    from missing order by nth;
    delete from handoffs where id = (select id from handoffs where space = $s and card = $c order by id desc limit 1)
      and step = 'handover';"
}

# --- every hand-off, and a card taken ---------------------------------------
#
# The attachment is brought up to date at each hand-off on the machine that
# holds the card, not only at a handover: holder_sync writes it held by this
# machine, with the card's whole log, once task handoff, task new, task
# start or ocnus's watch has recorded a row, and in the build phase it first
# pushes the commits of the card's task that origin lacks to
# refs/ocnus/wip/<branch> (wip_push, in handover.sh), naming each repo of the
# task as a handover names it. So a machine that is lost loses nothing of a
# card up to its last hand-off: another machine takes the card with `task
# pickup --take` (handover.sh), from the attachment and the wip refs. The
# machine it was taken from learns it from the attachment before it next
# acts on the card (holder_check, and holder_watch for ocnus's watch), or as
# it next records a row (holder_sync), records the card as handed over
# (holder_moved), and from then on leaves it alone, as it leaves a card it
# handed over, with its task left as it is. A machine that never held the
# card in Linear leaves a card another machine holds alone too, but records
# nothing of it (holder_elsewhere), and a run of the card that has ended
# holds it for no machine (holder_ended). But a card started here while
# another machine held it approved and never started it is held here from
# the first hand-off or watch pass here that can write Linear
# (holder_unstarted_elsewhere), and the machine that approved it sees it
# taken from it (holder_took). The approval at breakdown holds
# each open sub-issue of the card for this machine too, before they move to
# Todo (holder_approve), since a sub-issue has no row of its own until it
# starts: so another machine's watch and its task start leave the card's
# slices alone, as they leave the card, from its approval on. A handover of
# the card before its build phase starts releases each of them with it
# (holder_release), and the pickup of the card holds each where it is
# picked up (holder_hold_released). None of them
# ever fails what called it, but holder_check, which stops it, and
# holder_release, which stops the handover: what went wrong is a note on
# stderr, and a machine with no name, or no Linear key, asks Linear
# nothing.

# How many cards ocnus's watch asks Linear about in one question
# (holder_read_many).
HOLDER_CARDS=20

# The question that reads the attachments of several cards at once, by each
# card's team and number, in a filter that names those cards alone
# (CARDS_NAMED_DEF, in linear.sh), as stack_needs asks for them (stack.sh),
# and the attachment by its URL among each card's. A card has one at its URL
# at most, so one is asked for.
HOLDER_READ_MANY='query($filter: IssueFilter, $first: Int, $urls: [String!]) {
  issues(first: $first, includeArchived: true, filter: $filter) {
    nodes { identifier attachments(first: 1, filter: {url: {in: $urls}}) { nodes { url metadata } } }
  }
}'

# Say a note on stderr, as a line of what a command says.
#   holder_note <the note>
holder_note() { printf '  note      %s\n' "$1" >&2; }

# Print this machine's name when the card's holder is kept in Linear here:
# the machine has a name, a Linear key is in LINEAR_API_KEY, curl and jq are
# there to ask Linear with, and the store holds hand-offs. It fails,
# printing nothing, when any of them is missing.
holder_on() {
  local me
  me=$(machine_name) || return 1
  [ -n "${LINEAR_API_KEY:-}" ] && [[ $LINEAR_API_KEY =~ $KEY_RE ]] || return 1
  command -v curl >/dev/null 2>&1 && command -v jq >/dev/null 2>&1 || return 1
  have_sqlite && [ -f "$STORE" ] || return 1
  printf '%s\n' "$me"
}

# Whether the run of the card that the attachment's metadata $1 holds has
# ended: its work merged, or the card was closed, as task pickup reads it.
# An ended run holds the card for no machine, so a run started on another
# machine since holds it from its first row there (holder_sync --new).
#   holder_ended <the attachment's metadata>
holder_ended() {
  [ "$(jq -r '(.status // "") + " " + (.next // "")' <<< "$1" 2>/dev/null)" = 'done merged' ]
}

# Whether the machine the attachment's metadata $1 names took the card from
# this one, named $2, or from a machine that had it from this one: the
# attachment says it came from here, or names this machine in taken, as a
# run that took over one that had ended keeps the machines the card was
# taken from (holder_sync), or its log holds a row first recorded here, as
# a take carries the whole log of the machine it took the card from. A
# machine named in an attachment that holds none of them had the card from
# somewhere else, as one that wrote it up while this one never held it in
# Linear, and took nothing from here.
#   holder_took <the attachment's metadata> <this machine's name>
holder_took() {
  [ "$(jq -r --arg me "$2" '.from == $me
    or ((.taken // []) | if type == "array" then any(.[]; . == $me) else false end)
    or ((.log // "[]") | (fromjson? // []) | if type == "array" then any(.[]; type == "object" and .origin == $me) else false end)' \
    <<< "$1" 2>/dev/null)" = true ]
}

# Whether the card is one this machine, named $4, started while Linear held
# it for another machine that approved it and never started it, as when
# task start here could not ask Linear who held it (holder_check), so that
# this machine holds it from then on (holder_sync): the attachment's
# metadata $3 names another machine, which holds the card, not released,
# at an approval it has not started (approved_unstarted, in handover.sh),
# in a run that has not ended (holder_ended); and the card's log here has a
# start, done, recorded here, with no new or handover row after it, which
# would begin another run of it or hand it over, nor a merge row with a row
# after it, as of a run here that ended before another began. The merge row
# that is the card's latest is this run's own: the merge's write holds the
# card at its merge (merge_record, in merges.sh), when Linear refused every
# write before it. A card that machine has started since, whose attachment
# is past its approval, is not one: it stays there (holder_elsewhere).
#   holder_unstarted_elsewhere <space> <card ID, in upper case> <the attachment's metadata> <this machine's name>
holder_unstarted_elsewhere() {
  local name=$1 card=$2 meta=$3 me=$4 step='' status='' next='' s c n=''
  [ "$(jq -r --arg me "$me" '.machine != $me and .released == false' <<< "$meta" 2>/dev/null)" = true ] || return 1
  ! holder_ended "$meta" || return 1
  IFS=$'\x1f' read -r step status next <<< "$(jq -r '[.step, .status, .next] | map(. // "" | tostring) | join("\u001f")' \
    <<< "$meta" 2>/dev/null)"
  approved_unstarted "$step" "$status" "$next" || return 1
  have_sqlite && [ -f "$STORE" ] || return 1
  s=$(sql_str "$name") c=$(sql_str "$card")
  n=$(store "$STORE" "select count(*) from handoffs h where h.space = $s and h.card = $c
    and h.step = 'start' and h.status = 'done' and h.origin is null
    and not exists (select 1 from handoffs a where a.space = $s and a.card = $c and a.id > h.id
      and (a.step in ('new', 'handover') or (a.status = 'done' and a.next = 'merged'
        and exists (select 1 from handoffs b where b.space = $s and b.card = $c and b.id > a.id))));" 2>/dev/null) || n=''
  case $n in '' | 0 | *[!0-9]*) return 1 ;; esac
}

# Why a command leaves alone a card that another machine holds in Linear, or
# released there, and that took nothing from this one (holder_took), as
# HOLDER_WHY, from the attachment's metadata $3. This machine never held the
# card there, so nothing of it is recorded here as handed over, and the
# card goes on here only once it is picked up here. A card that machine
# approved and has not started (approved_unstarted, in handover.sh), as its
# approval holds it (holder_sync, and holder_approve for a sub-issue), is
# that machine's to start once it is ready, or to hand over, with its
# sub-issues (holder_release), and should that machine be lost, a take
# holds it here and opens no tab, for task start or the chain here to start
# it (task_pickup). A sub-issue released with the card it was sliced from,
# as its attachment's parent names it (holder_parent), is picked up with
# that card, whose pickup holds it too (holder_hold_released), and one
# released with a stack of slices of that card, as its with names a slice
# of the stack (holder_with), with that stack.
#   holder_elsewhere <space> <card ID, in upper case> <the attachment's metadata>
holder_elsewhere() {
  local name=$1 card=$2 holder step='' status='' next='' parent='' with=''
  holder=$(jq -r '.machine // ""' <<< "$3" 2>/dev/null) || holder=''
  machine_valid "$holder" || holder='another machine'
  if [ "$(jq -r '.released' <<< "$3" 2>/dev/null)" = true ]; then
    parent=$(holder_parent "$3") with=$(holder_with "$3")
    if [ -n "$parent" ] && [ -n "$with" ]; then
      HOLDER_WHY="$card is released by $holder in Linear, a slice of $parent that had not started, with the stack of slices $with is in, and this machine never held it there, so this machine leaves it alone. To go on with it here, pick that stack up: ocnus task pickup $name $with."
    elif [ -n "$parent" ]; then
      HOLDER_WHY="$card is released by $holder in Linear, with $parent, the card it was sliced from, and this machine never held it there, so this machine leaves it alone. To go on with it here, pick it up with $parent: ocnus task pickup $name $parent."
    else
      HOLDER_WHY="$card is released by $holder in Linear, and this machine never held it there, so this machine leaves it alone. To go on with it here, pick it up with: ocnus task pickup $name $card."
    fi
  elif IFS=$'\x1f' read -r step status next <<< "$(jq -r '[.step, .status, .next] | map(. // "" | tostring) | join("\u001f")' \
        <<< "$3" 2>/dev/null)" && approved_unstarted "$step" "$status" "$next"; then
    HOLDER_WHY="$card is held by $holder in Linear, which approved it and starts it once it is ready, and this machine never held it there, so this machine leaves it alone. Should $holder be lost, take it here with: ocnus task pickup $name $card --take."
  else
    HOLDER_WHY="$card is held by $holder in Linear, which has not released it, and this machine never held it there, so this machine leaves it alone. To go on with it here, hand it over on $holder with: ocnus task handover <space> $card, then pick it up here with: ocnus task pickup $name $card."
  fi
}

# The card a sub-issue was released with, as the attachment's metadata $1
# names it in parent (holder_release), or nothing when it names none that
# ocnus can read.
#   holder_parent <the attachment's metadata>
holder_parent() {
  local parent
  parent=$(jq -r '.parent // "" | if type == "string" then . else "" end' <<< "$1" 2>/dev/null) || parent=''
  [[ $parent =~ $CARD_RE ]] || parent=''
  printf '%s' "$parent"
}

# The slice of the stack of slices a sub-issue was released with, as the
# attachment's metadata $1 names it in with (holder_release_subs), or
# nothing when it names none that ocnus can read.
#   holder_with <the attachment's metadata>
holder_with() {
  local with
  with=$(jq -r '.with // "" | if type == "string" then . else "" end' <<< "$1" 2>/dev/null) || with=''
  [[ $with =~ $CARD_RE ]] || with=''
  printf '%s' "$with"
}

# The jq of a run that takes the card over from one that has ended, on the
# ended run's metadata, for the machine $machine that takes it over: it
# comes from nowhere, but keeps the machines the card was taken from, in
# taken, without repeats. They are each that holder_took counts, by its
# from, its taken and the origins of its log's rows, but the machine whose
# run ended, which gave the card up when its run ended, and the one that
# takes it over, which holds it now. Both holder_sync and task_handover
# (handover.sh) take a card over so. Its take_unstarted is the jq of a card
# this machine started while another machine held it approved and
# unstarted (holder_unstarted_elsewhere): the same, but the machine that
# approved it is kept in taken too, since it gave nothing up, so that it
# sees the card was taken from it (holder_took) and leaves it alone.
HOLDER_TAKE_OVER='def taken_but($machine; $gave_up):
  ((.taken // [] | if type == "array" then . else [] end) + [.from, .machine]
      + ((.log // "[]") | (fromjson? // []) | if type == "array" then map(objects | .origin) else [] end)
    | map(select(type == "string" and length > 0 and . != $machine and . != $gave_up)) | unique) as $taken
  | del(.from, .taken) + (if $taken == [] then {} else {taken: $taken} end);
def take_over($machine): taken_but($machine; .machine);
def take_unstarted($machine): taken_but($machine; "");'

# Bring the card's attachment up to date once a row of it is recorded here:
# held by this machine, at the card's latest hand-off, with its whole log
# (log_export), and in the build phase with each repo of its task, its
# commits that origin lacks pushed to the wip ref first (holder_repos), and
# while the card is in a stack of slices, the stack's record (stack_export,
# in stack.sh), from which a take rebuilds the stack, should this machine be
# lost (task_pickup, in handover.sh). It
# reads the attachment first, and writes nothing when another machine is
# named there, held or released: when that machine took the card from here
# (holder_took), the card is recorded as handed over here (holder_moved),
# and when it took nothing from here, this machine never held the card in
# Linear, and it is noted alone (holder_elsewhere). But for a run of the
# card that has ended there (holder_ended): a run of it here holds the card
# from then on, as one that task new or task start began, with --new, does
# even when the run that ended had taken the card from here. The attachment
# then carries this machine's log alone, as at any hand-off here, since the
# rows of the run that ended are no part of this run's, and a log with rows
# this machine lacks would stop each hand-off after it. So it keeps the
# machines the card was taken from in taken instead: each that holder_took
# counts in the run that ended, by its from, any taken it had and each
# machine with a row in its log, but the machine whose run ended, which
# gave the card up when its run ended, and this one, which holds it now.
# Each of them still sees that the card was taken from it, though the log
# holds none of its rows, and later writes keep taken, as task pickup and
# task handover do too (handover.sh). A card this machine started while
# another machine held it approved and unstarted, as when task start here
# could not ask Linear who held it (holder_unstarted_elsewhere), is held
# here the same way, but with the machine that approved it kept in taken
# too (take_unstarted), since it gave nothing up: so that machine sees the
# card was taken from it (holder_took), records it as handed over
# (holder_moved), and its task start, its chain and its watch leave it
# alone, as LAB-645 was not, whose hold stayed on the machine that approved
# it at every hand-off here. Nor does it write
# when this machine released the card, nor when the attachment's log has
# hand-offs this machine lacks, as once a pickup here stopped part way: the
# write would lose them. But it writes when this machine is ahead of that
# log (log_missing_sql), as once a take here kept a card that this machine
# had carried past it (task_pickup, in handover.sh): its hand-offs are left
# out here, so the attachment carries this machine's log in place of them.
# Once it has written the attachment, the card's
# Machine label follows it (holder_label, in linear-machine.sh): this
# machine's, or none once the row written ends the card's run, done with
# merged next. It never fails: each thing that goes wrong is a note on
# stderr, and a machine with no name or no key (holder_on) asks Linear
# nothing. It says how it ended in HOLDER_SYNCED, for a write Linear refused
# that is kept for ocnus's watch to make (kept_run, in linear-kept.sh):
# wrote, when it wrote the attachment and the label followed it, or the
# label could not, since Linear lacks the group or this machine's label in
# it (HOLDER_LABELLED); left, when it wrote nothing on purpose, as when
# another machine holds the card or took it, or nothing was to be asked; or
# failed, when Linear could not be asked, refused a write or answered with
# what ocnus cannot read, or the attachment could not be put together.
#   holder_sync <space> <card ID, in upper case> [--new]
HOLDER_SYNCED=''
holder_sync() {
  local name=$1 card=$2 new=0 me old='' holder='' released='' n row step='' status='' next='' log at meta said
  local repos='[]' kind sep=$'\x1f' claim=false unstarted=false stack='' group='' lack=''
  [ "${3:-}" != --new ] || new=1
  HOLDER_SYNCED=left
  me=$(holder_on) || return 0
  ! handed_over "$name" "$card" || return 0
  if ! old=$(holder_read "$card" 2>&1); then
    HOLDER_SYNCED=failed
    holder_note "could not ask Linear who holds $card, so its attachment there was not brought up to date: $(first_sentence "$old")."
    return 0
  fi
  if [ -n "$old" ]; then
    holder=$(jq -r '.machine' <<< "$old" 2>/dev/null) || holder=''
    released=$(jq -r '.released' <<< "$old" 2>/dev/null) || released=''
    if [ "$holder" != "$me" ]; then
      if holder_ended "$old" && { [ "$new" = 1 ] || ! holder_took "$old" "$me"; }; then
        claim=true
      elif holder_unstarted_elsewhere "$name" "$card" "$old" "$me"; then
        claim=true unstarted=true
      elif holder_took "$old" "$me"; then
        holder_moved "$name" "$card" "$old"
        return 0
      else
        holder_elsewhere "$name" "$card" "$old"
        holder_note "$HOLDER_WHY"
        return 0
      fi
    elif [ "$released" = true ]; then
      holder_note "$card is released by $me in Linear, so its attachment there was left as it is. To go on with it here, pick it up again with: ocnus task pickup $name $card"
      return 0
    else
      # A card taken from here is one this machine is never ahead on
      # (log_missing_sql).
      lack=''
      ! holder_took "$old" "$me" || lack=--lacking
      n=$(log_missing "$name" "$card" "$(jq -r '.log' <<< "$old")" "$me" ${lack:+"$lack"} 2>/dev/null) || n=''
      if [ "$n" != 0 ]; then
        holder_note "$card's attachment in Linear has hand-offs that this machine's log lacks, as when a pickup here stopped part way, so it was left as it is. Add them with: ocnus task pickup $name $card"
        return 0
      fi
    fi
  fi
  row=$(store -separator "$sep" "$STORE" "select step, status, coalesce(next, '') from handoffs
    where space = $(sql_str "$name") and card = $(sql_str "$card") and step <> 'handover'
    order by id desc limit 1;" 2>/dev/null) || row=''
  IFS=$sep read -r step status next <<< "$row"
  [ -n "$step" ] || return 0
  if ! log=$(log_export "$name" "$card" "$me" 2>/dev/null) || [ -z "$log" ]; then
    HOLDER_SYNCED=failed
    holder_note "could not read $card's hand-offs in $STORE, so its attachment in Linear was not brought up to date."
    return 0
  fi
  # A build card's repos, once its task is made: each with its commits on
  # origin, which a take makes the task again from. A card in its write-up
  # phase, a researched card among them, has none, and a card that has ended
  # keeps those its attachment named, since its task is gone.
  kind=$(close_kind "$name" "$card")
  if [ "$kind" = build ]; then
    [ -z "$old" ] || [ "$claim" = true ] ||
      repos=$(jq -c '.repos // [] | if type == "array" then . else [] end' <<< "$old" 2>/dev/null) || repos='[]'
    if [ "$status $next" != 'done merged' ]; then
      if holder_repos "$name" "$card"; then
        repos=$HOLDER_REPOS
      else
        holder_note "$HOLDER_WHY, so $card's attachment in Linear names the commits of its task that an earlier hand-off pushed, or none."
      fi
    fi
    # A slice in a stack of slices carries the stack's record, as a handover
    # writes it, so that a take of any slice can take the whole stack from
    # this machine, should it be lost, and rebuild it there: for a slice of
    # a stack, and for a card whose own rows of the stacks table say it is
    # stacked, though no other slice of its stack is open here. The field
    # goes once the card is in none.
    if group=$(stack_group "$name" "$card") &&
        stack=$(stack_export "$name" "$card" "$group" "$me"); then
      [ "$(grep -c . <<< "$group")" -gt 1 ] || [ "$(jq -c '.rows' <<< "$stack" 2>/dev/null)" != '[]' ] || stack=''
    else
      stack=''
      holder_note "could not read $card's stack in $STORE, so its attachment in Linear carries none, and a take of it would take it alone."
    fi
  fi
  at=$(date -u +%Y-%m-%dT%H:%M:%SZ)
  # A run that took the card over from one that ended, or a card started
  # here over another machine's approval (HOLDER_TAKE_OVER).
  if ! meta=$(jq -cn --argjson old "${old:-null}" --arg machine "$me" --arg at "$at" --arg step "$step" \
      --arg status "$status" --arg next "$next" --argjson repos "$repos" --arg log "$log" --argjson claim "$claim" \
      --argjson unstarted "$unstarted" --argjson stack "${stack:-null}" '
      '"$HOLDER_TAKE_OVER"'
      ($old // {} | if $unstarted then take_unstarted($machine) elif $claim then take_over($machine) else . end
        | del(.stack)) + {machine: $machine, released: false, at: $at,
        step: $step, status: $status, next: (if $next == "" then null else $next end), repos: $repos}
        + (if $stack == null then {} else {stack: $stack} end) + {log: $log}' 2>/dev/null); then
    HOLDER_SYNCED=failed
    holder_note "could not put $card's attachment together, so it was not brought up to date in Linear."
    return 0
  fi
  if ! said=$(holder_write "$card" "$meta" 2>&1); then
    HOLDER_SYNCED=failed
    holder_note "could not write $card's attachment in Linear, so it holds the card as an earlier hand-off left it: $(first_sentence "$said")."
    return 0
  fi
  # The card's Machine label follows the attachment: this machine's while it
  # holds the card, and none once the card's run has ended (linear-machine.sh).
  if [ "$status $next" = 'done merged' ]; then
    holder_label "$card" off
  else
    holder_label "$card" on
  fi
  HOLDER_SYNCED=wrote
  [ "$HOLDER_LABELLED" != failed ] || HOLDER_SYNCED=failed
  return 0
}

# Hold each of the card's sub-issues for this machine in Linear, at
# breakdown's approval and before the approval moves them to Todo
# (task_handoff, in handoff.sh), as each hand-off holds the card itself
# (holder_sync): so that another machine's watch, at a merge and at its
# catch-up, and its task start leave each of them alone (holder_check), as
# they leave any card another machine holds, and this machine starts them
# as it starts any card it holds. A sub-issue has no row of its own until it
# starts, so its attachment is the approval's, breakdown done with start
# next, with no repos and an empty log, which its start here makes whole
# (holder_sync --new). One question reads the card's sub-issues
# (linear_read), one their attachments (holder_read_many), and one more
# writes each that is open, neither completed nor canceled, and has none
# (holder_write), then puts this machine's Machine label on it
# (holder_label, in linear-machine.sh). One with another machine's
# attachment, or one this machine released, is left as it is. One this
# machine holds keeps its attachment, and gets this machine's Machine label
# as after a write, so that the approval made again, as a kept write of it
# is (kept_run, in linear-kept.sh), puts on a label Linear refused the first
# time. Each sub-issue left without this machine's hold, as when
# Linear cannot be asked or refuses the write, or when another machine
# holds it or released it there, is a note on stderr and a part of
# HOLDER_UNHELD, `; ` between them, for the row's flags. It never fails, and
# a machine with no name or no key (holder_on) asks Linear nothing. It says
# how it ended in HOLDER_APPROVED, for a write Linear refused that is kept
# for ocnus's watch to make (kept_run, in linear-kept.sh): failed, when a
# sub-issue was left without this machine's hold because Linear could not be
# asked, refused a write or a label or answered with what ocnus cannot
# read; or else wrote, when it held a sub-issue or put the label on one this
# machine holds, or left, when it did neither, as when another machine holds
# or released each open sub-issue, or there is none.
#   holder_approve <card ID, in upper case>
HOLDER_UNHELD='' HOLDER_APPROVED=''
holder_approve() {
  local card=$1 me read='' ids='' metas='' meta='' sub='' holder='' released='' at='' said=''
  HOLDER_UNHELD='' HOLDER_APPROVED=left
  me=$(holder_on) || return 0
  if ! read=$(linear_read "$card" --json 2>&1); then
    HOLDER_APPROVED=failed
    holder_unheld "$card's sub-issues, if it has any, were not held for $me in Linear: Linear could not be asked for them: $(first_sentence "$read")"
    return 0
  fi
  ids=$(jq -c '[.subIssues[] | select(.status.type != "completed" and .status.type != "canceled") | .id]' \
    <<< "$read" 2>/dev/null) || ids=''
  if [ -z "$ids" ]; then
    HOLDER_APPROVED=failed
    holder_unheld "$card's sub-issues, if it has any, were not held for $me in Linear: Linear's answer about them was not one ocnus can read"
    return 0
  fi
  [ "$ids" != '[]' ] || return 0
  if ! metas=$(holder_read_many "$ids" 2>&1); then
    HOLDER_APPROVED=failed
    for sub in $(jq -r '.[]' <<< "$ids"); do
      holder_unheld "$sub was not held for $me in Linear: Linear could not be asked who holds it: $(first_sentence "$metas")"
    done
    return 0
  fi
  for sub in $(jq -r '.[]' <<< "$ids"); do
    [[ $sub =~ $CARD_RE ]] || continue
    meta=$(jq -c --arg c "$sub" '.[$c] // empty' <<< "$metas" 2>/dev/null) || meta=''
    if [ -n "$meta" ]; then
      holder=$(jq -r '.machine // ""' <<< "$meta" 2>/dev/null) || holder=''
      released=$(jq -r '.released' <<< "$meta" 2>/dev/null) || released=''
      if [ "$holder" != "$me" ] || [ "$released" = true ]; then
        [ "$holder" != "$me" ] || continue
        machine_valid "$holder" || holder='another machine'
        if [ "$released" = true ]; then
          holder_unheld "$sub was not held for $me in Linear: $holder released it there, so its attachment was left as it is"
        else
          holder_unheld "$sub was not held for $me in Linear: $holder holds it there, so its attachment was left as it is"
        fi
        continue
      fi
      # This machine holds it already, as after an approval whose label
      # Linear refused: its attachment stays, and its label goes on below.
    else
      at=$(date -u +%Y-%m-%dT%H:%M:%SZ)
      meta=$(jq -cn --arg machine "$me" --arg at "$at" '{machine: $machine, released: false, at: $at,
        step: "breakdown", status: "done", next: "start", repos: [], log: "[]"}')
      if ! said=$(holder_write "$sub" "$meta" 2>&1); then
        HOLDER_APPROVED=failed
        holder_unheld "$sub was not held for $me in Linear: its attachment could not be written: $(first_sentence "$said")"
        continue
      fi
    fi
    holder_label "$sub" on
    if [ "$HOLDER_LABELLED" = failed ]; then HOLDER_APPROVED=failed
    elif [ "$HOLDER_APPROVED" = left ]; then HOLDER_APPROVED=wrote
    fi
  done
  return 0
}
# Note that a sub-issue was left without this machine's hold at its
# approval, as holder_approve says why: on stderr, and in HOLDER_UNHELD.
#   holder_unheld <why>
holder_unheld() {
  local why
  why=$(plain_note "$1")
  holder_note "$why"
  HOLDER_UNHELD=${HOLDER_UNHELD:+$HOLDER_UNHELD; }$why
}

# The notes of what holder_approve said, $1, that each say a sub-issue was
# left without this machine's hold (holder_unheld), joined by "; " as
# HOLDER_UNHELD joins them, for a caller that ran it in a subshell, which
# keeps no variable it set, as kept_try does (linear-kept.sh).
#   holder_unheld_notes <what holder_approve said>
HOLDER_UNHELD_RE='^  note      (.* (was|were) not held for .* in Linear: .*)$'
holder_unheld_notes() {
  local line notes=''
  while IFS= read -r line; do
    [[ $line =~ $HOLDER_UNHELD_RE ]] || continue
    notes=${notes:+$notes; }${BASH_REMATCH[1]}
  done <<< "$1"
  printf '%s' "$notes"
}

# Whether the card has a row in the space here other than a handover row,
# as once it started here, though it was handed over since. Handover rows
# alone, as this machine records for a sub-issue it sees taken
# (holder_moved), are no start. Without the store, it has none.
#   holder_started_here <space> <card ID, in upper case>
holder_started_here() {
  have_sqlite && [ -f "$STORE" ] || return 1
  [ "$(store "$STORE" "select count(*) from handoffs where space = $(sql_str "$1") and card = $(sql_str "$2")
    and step <> 'handover';" 2>/dev/null)" != 0 ]
}

# Whether the attachment's metadata $1, or none when it is empty, holds a
# card that has not started anywhere: none at all, or the approval's, at
# breakdown done with start next, the chain's question or its answer
# (approved_unstarted, in handover.sh), with no repos and an empty log.
#   holder_unstarted <the attachment's metadata, or nothing>
holder_unstarted() {
  local step='' status='' next=''
  [ -n "$1" ] || return 0
  [ "$(jq -r '((.repos // []) == []) and ((.log // "[]") | (fromjson? // [1]) == [])' <<< "$1" 2>/dev/null)" = true ] ||
    return 1
  IFS=$'\x1f' read -r step status next <<< "$(jq -r '[.step, .status, .next] | map(. // "" | tostring) | join("\u001f")' \
    <<< "$1" 2>/dev/null)"
  approved_unstarted "$step" "$status" "$next"
}

# The card's open sub-issues, neither completed nor canceled, as a JSON list
# of their IDs in HOLDER_SUBS, and all of them, open or not, the same way in
# HOLDER_ALL_SUBS, from one question (linear_read), or fail, saying why in
# HOLDER_WHY.
#   holder_open_subs <card ID, in upper case>
HOLDER_SUBS='[]' HOLDER_ALL_SUBS='[]'
holder_open_subs() {
  local card=$1 read='' ids='' all=''
  HOLDER_WHY='' HOLDER_SUBS='[]' HOLDER_ALL_SUBS='[]'
  if ! read=$(linear_read "$card" --json 2>&1); then
    HOLDER_WHY="Linear could not be asked for $card's sub-issues: $(first_sentence "$read")"
    return 1
  fi
  ids=$(jq -c '[.subIssues[] | select(.status.type != "completed" and .status.type != "canceled") | .id]' \
    <<< "$read" 2>/dev/null) || ids=''
  all=$(jq -c '[.subIssues[] | .id]' <<< "$read" 2>/dev/null) || all=''
  if [ -z "$ids" ] || [ -z "$all" ]; then
    HOLDER_WHY="Linear's answer about $card's sub-issues was not one ocnus can read"
    return 1
  fi
  HOLDER_SUBS=$ids HOLDER_ALL_SUBS=$all
}

# The open sub-issues of the card $1 that the machine $2 holds in Linear as
# its approval held them (holder_approve), not released and not started
# (holder_unstarted): one question reads the card's open sub-issues
# (holder_open_subs), in the order they were made, and one their
# attachments (holder_read_many). It leaves them in HOLDER_UNSTARTED as one
# JSON object, each sub-issue's attachment's metadata by its ID, in that
# order, so that a take from $2, should it be lost, takes them with the
# stack, or with the card itself when it is in no stack (task_pickup, in
# handover.sh). One with no attachment is no one's to take. Given this
# machine's name as $3, it also takes one that this machine holds, unstarted,
# from $2, as a take of the card holds it, so that a take run again, after
# one that stopped once it held them, takes them still. It leaves each open
# sub-issue it does not take in HOLDER_LEFT, a JSON list of their IDs, in
# that order, for the take of a card in no stack to name (pickup_name_subs).
# It fails, saying why in HOLDER_WHY, when Linear cannot be asked, or
# answers with something ocnus cannot read.
#   holder_unstarted_subs <card ID, in upper case> <the machine> [<this machine's name>]
HOLDER_UNSTARTED='{}' HOLDER_LEFT='[]'
holder_unstarted_subs() {
  local card=$1 machine=$2 me=${3:-} metas='' sub='' meta='' out='{}' left='[]'
  HOLDER_UNSTARTED='{}' HOLDER_LEFT='[]'
  holder_open_subs "$card" || return 1
  [ "$HOLDER_SUBS" != '[]' ] || return 0
  if ! metas=$(holder_read_many "$HOLDER_SUBS" 2>&1); then
    HOLDER_WHY="Linear could not be asked who holds $card's sub-issues: $(first_sentence "$metas")"
    return 1
  fi
  for sub in $(jq -r '.[]' <<< "$HOLDER_SUBS"); do
    [[ $sub =~ $CARD_RE ]] || continue
    meta=$(jq -c --arg c "$sub" --arg m "$machine" --arg me "$me" '.[$c] // empty | select(.released == false
        and (.machine == $m or ($me != "" and .machine == $me and .from == $m)))' \
      <<< "$metas" 2>/dev/null) || meta=''
    if [ -n "$meta" ] && holder_unstarted "$meta"; then
      out=$(jq -c --arg c "$sub" --argjson m "$meta" '. + {($c): $m}' <<< "$out") || out=''
    else
      left=$(jq -c --arg c "$sub" '. + [$c]' <<< "$left") || left=''
    fi
    [ -n "$out" ] && [ -n "$left" ] || {
      HOLDER_WHY="could not put the attachments of $card's sub-issues together"
      return 1
    }
  done
  HOLDER_UNSTARTED=$out HOLDER_LEFT=$left
}

# Release each open sub-issue of the card in the space, as `task handover`
# releases a card approved whose build phase has not started (handover.sh),
# before the card itself, so that the machine that picks the card up takes
# its slices too, and this one leaves them alone (holder_check). A sub-issue
# has no row of its own until it starts, so each is released as the
# approval held it (holder_approve): breakdown done with start next, no
# repos and an empty log, released by this machine, with the card's ID in
# parent. Before it writes anything, it reads the sub-issues (linear_read)
# and their attachments (holder_read_many), and stops, writing nothing, when
# Linear cannot be asked, when one has started, as its rows here, a
# handover row aside, or its attachment's log or repos show it
# (holder_started_here, holder_unstarted), or when another machine holds it
# or released it there, in a run that has
# not ended. One with no attachment, as one the approval could not hold, is
# released all the same, and one this machine released already, as when a
# handover stopped part way, is written again. Then it writes each, and
# reads them all back (holder_release_subs). It leaves the IDs it released
# in HOLDER_RELEASED, and fails, saying why in HOLDER_WHY, when anything
# stops it.
#   holder_release <space> <card ID, in upper case>
HOLDER_RELEASED=()
holder_release() {
  local name=$1 card=$2 me ids metas meta sub holder why='' subs=()
  HOLDER_RELEASED=() HOLDER_WHY=''
  me=$(machine_name) || { HOLDER_WHY="this machine has no name"; return 1; }
  holder_open_subs "$card" || {
    HOLDER_WHY="$HOLDER_WHY, so $card was not handed over, and nothing was written in Linear. Run this again once Linear answers."
    return 1
  }
  ids=$HOLDER_SUBS
  [ "$ids" != '[]' ] || return 0
  if ! metas=$(holder_read_many "$ids" 2>&1); then
    HOLDER_WHY="Linear could not be asked who holds $card's sub-issues: $(first_sentence "$metas"). So $card was not handed over, and nothing was written in Linear. Run this again once Linear answers."
    return 1
  fi
  for sub in $(jq -r '.[]' <<< "$ids"); do
    [[ $sub =~ $CARD_RE ]] || continue
    # A sub-issue with a row here, a handover row aside, has started here,
    # though it was handed over since; one with handover rows alone, as one
    # this machine recorded as taken once another machine picked the card
    # up, has not (holder_started_here). Nor has one whose attachment is
    # still the approval's, with no repos and an empty log: one that
    # carries either started somewhere, wherever its rows are.
    meta=$(jq -c --arg c "$sub" '.[$c] // empty' <<< "$metas" 2>/dev/null) || meta=''
    holder=''
    [ -z "$meta" ] || holder=$(jq -r '.machine // ""' <<< "$meta" 2>/dev/null) || holder=''
    if [ -n "$meta" ] && [ "$holder" != "$me" ] && ! holder_ended "$meta"; then
      machine_valid "$holder" || holder='another machine'
      if [ "$(jq -r '.released' <<< "$meta" 2>/dev/null)" = true ]; then
        why="$why"$'\n'"  $sub is released by $holder in Linear"
      else
        why="$why"$'\n'"  $sub is held by $holder in Linear"
      fi
    elif holder_started_here "$name" "$sub"; then
      why="$why"$'\n'"  $sub has started here (see: ocnus task log $name $sub)"
    elif ! holder_unstarted "$meta"; then
      why="$why"$'\n'"  $sub has started, as its attachment in Linear shows, at $(jq -r '(.step // "") + " " + (.status // "")' <<< "$meta" 2>/dev/null || true)"
    else
      subs+=("$sub")
    fi
  done
  if [ -n "$why" ]; then
    HOLDER_WHY="$card was not handed over, since its sub-issues go with it, and not each of them can:$why"$'\n'"Nothing was written in Linear, and $card stays on this machine."
    return 1
  fi
  HOLDER_SUB_METAS=$metas
  holder_release_subs "$card" '' "$card" ${subs[@]+"${subs[@]}"}
}

# Write each sub-issue $4 and on as released by this machine, as the
# approval held it (holder_approve): breakdown done with start next, no
# repos and an empty log, with the card $1 it was sliced from in parent,
# and, when $2 is a card, that card in with: a slice of the stack it was
# released with, whose pickup holds it again (holder_hold_released), as
# holder_released_here and holder_elsewhere name it. Then read them all
# back, in one question. Each keeps in taken the machines its attachment
# before it, from HOLDER_SUB_METAS, which the caller sets to the
# attachments it read (holder_read_many), named it was taken from, in from
# or in taken, but this one, so that a machine the sub-issue was taken
# from is still named wherever it goes (holder_took), as a pickup keeps
# them (task_pickup, in handover.sh). It leaves the IDs it wrote in
# HOLDER_RELEASED, and fails, saying why in HOLDER_WHY, at the first that
# cannot be written or does not read back, where $3 is what was not handed
# over then.
#   holder_release_subs <the card they were sliced from> <the stack's card, or ''> <what is handed over> <sub-issue>...
holder_release_subs() {
  local card=$1 with=$2 who=$3 me sub at meta said back n=0 old=${HOLDER_SUB_METAS:-} taken
  shift 3
  HOLDER_RELEASED=() HOLDER_WHY='' HOLDER_SUB_METAS=''
  [ -n "$old" ] || old='{}'
  [ "$#" != 0 ] || return 0
  me=$(machine_name) || { HOLDER_WHY="this machine has no name"; return 1; }
  for sub in "$@"; do
    at=$(date -u +%Y-%m-%dT%H:%M:%SZ)
    taken=$(jq -c --arg c "$sub" --arg me "$me" '(.[$c] // {}) | if type == "object" then . else {} end
      | (.taken // [] | if type == "array" then . else [] end) + [.from]
      | map(select(type == "string" and length > 0 and . != $me)) | unique' <<< "$old" 2>/dev/null) || taken='[]'
    meta=$(jq -cn --arg machine "$me" --arg at "$at" --arg parent "$card" --arg with "$with" --argjson taken "${taken:-[]}" \
      '{machine: $machine, released: true, at: $at,
      step: "breakdown", status: "done", next: "start", repos: [], log: "[]", parent: $parent}
      + (if $with == "" then {} else {with: $with} end) + (if $taken == [] then {} else {taken: $taken} end)')
    if ! said=$(holder_write "$sub" "$meta" 2>&1); then
      HOLDER_WHY="could not write $sub's attachment in Linear: $(first_sentence "$said"). So $who was not handed over"
      [ "$n" = 0 ] || HOLDER_WHY="$HOLDER_WHY, though Linear has ${HOLDER_RELEASED[*]} released by $me already"
      HOLDER_WHY="$HOLDER_WHY. Run this again."
      return 1
    fi
    HOLDER_RELEASED+=("$sub")
    n=$((n + 1))
  done
  [ "$n" != 0 ] || return 0
  # Read back, all at once.
  if ! back=$(holder_read_many "$(printf '%s\n' "${HOLDER_RELEASED[@]}" | jq -Rsc 'split("\n") | map(select(length > 0))')" 2>&1); then
    HOLDER_WHY="Linear could not be asked for $card's sub-issues once they were written: $(first_sentence "$back"). So $who was not handed over. Run this again."
    return 1
  fi
  for sub in "${HOLDER_RELEASED[@]}"; do
    [ "$(jq -r --arg c "$sub" --arg m "$me" --arg p "$card" \
        '.[$c] | type == "object" and .machine == $m and .released == true and .parent == $p' <<< "$back" 2>/dev/null)" = true ] || {
      HOLDER_WHY="$sub's attachment in Linear does not read back as released by $me with $card, so $who was not handed over. Look at $sub in Linear, then run this again."
      return 1
    }
  done
}

# The open sub-issues of the card $2 that this machine holds and that have
# not started, as `task handover` hands them over with a stack of slices of
# it (handover.sh), so that the machine that picks the stack up builds them
# too: each whose attachment names this machine and is still the
# approval's (holder_approve, holder_unstarted), or this machine's release
# of it, as when a handover stopped part way, and one with no attachment, as
# one the approval could not hold, as holder_release takes them, with no row
# here, a handover row aside (holder_started_here). The slices of the stack,
# $3, a line each, are left out, as are those that have merged here. Each
# other one is left out with a note on stderr, saying why it stays: another
# machine holds it or released it there, or it has started, here or, as its
# attachment shows, elsewhere. One question for the sub-issues
# (holder_open_subs) and one for their attachments (holder_read_many). It
# leaves the IDs in HOLDER_SUBS, as JSON, and fails, saying why in
# HOLDER_WHY, when Linear cannot be asked, having changed nothing.
#   holder_stack_subs <space> <card ID, in upper case> <the slices of the stack, a line each>
holder_stack_subs() {
  local name=$1 card=$2 stack=$3 me ids metas meta sub holder subs='[]'
  HOLDER_WHY='' HOLDER_SUB_METAS=''
  me=$(machine_name) || { HOLDER_WHY="this machine has no name"; return 1; }
  holder_open_subs "$card" || return 1
  ids=$HOLDER_SUBS HOLDER_SUBS='[]'
  [ "$ids" != '[]' ] || return 0
  if ! metas=$(holder_read_many "$ids" 2>&1); then
    HOLDER_WHY="Linear could not be asked who holds $card's sub-issues: $(first_sentence "$metas")"
    return 1
  fi
  for sub in $(jq -r '.[]' <<< "$ids"); do
    [[ $sub =~ $CARD_RE ]] || continue
    ! grep -qxF "$sub" <<< "$stack" || continue
    meta=$(jq -c --arg c "$sub" '.[$c] // empty' <<< "$metas" 2>/dev/null) || meta=''
    holder=''
    [ -z "$meta" ] || holder=$(jq -r '.machine // ""' <<< "$meta" 2>/dev/null) || holder=''
    if [ -n "$meta" ] && [ "$holder" != "$me" ]; then
      machine_valid "$holder" || holder='another machine'
      if [ "$(jq -r '.released' <<< "$meta" 2>/dev/null)" = true ]; then
        holder_note "$sub, a slice of $card, stays as it is: $holder released it in Linear"
      else
        holder_note "$sub, a slice of $card, stays as it is: $holder holds it in Linear"
      fi
    elif holder_started_here "$name" "$sub"; then
      chain_merged "$name" "$sub" ||
        holder_note "$sub, a slice of $card, stays on this machine: it has started here (see: ocnus task log $name $sub)"
    elif ! holder_unstarted "$meta"; then
      holder_note "$sub, a slice of $card, stays as it is: it has started, as its attachment in Linear shows"
    else
      subs=$(jq -c --arg s "$sub" '. + [$s]' <<< "$subs")
    fi
  done
  HOLDER_SUBS=$subs HOLDER_SUB_METAS=$metas
}

# Hold here each open sub-issue of the card $2 that the machine $3 released
# with it (holder_release), as its parent says, once `task pickup` holds the
# card here in the space $1 (handover.sh): written as held by this machine,
# with no parent and no from, since $3, which released it, has no row of it
# and took nothing from it: with from, it would count the sub-issue as
# taken from it (holder_took) and record a handover row of it at its next
# look. It keeps taken, the machines the sub-issue was taken from, which
# the release kept (holder_release_subs). Then this machine's Machine label goes on it (holder_label, in
# linear-machine.sh), and a handover row this machine recorded of it, as
# its latest row, is dropped (log_import). A sub-issue another machine
# holds or released, or that $3 released with no parent or with another,
# is left as it is. It leaves the IDs it held in HOLDER_HELD. It never fails, since the card is
# picked up by then: each sub-issue it could not hold is a note on stderr,
# saying how to pick it up alone, and a part of HOLDER_UNHELD
# (holder_unheld).
#   holder_hold_released <space> <card ID, in upper case> <the machine that released it>
HOLDER_HELD=()
holder_hold_released() {
  local name=$1 card=$2 from=$3 me ids metas meta sub at said
  HOLDER_HELD=() HOLDER_UNHELD=''
  me=$(machine_name) || return 0
  if holder_open_subs "$card"; then
    ids=$HOLDER_SUBS
  else
    holder_unheld "$card's sub-issues, if $from released any with it, were not held for $me in Linear: $HOLDER_WHY. Pick each up here with: ocnus task pickup $name <sub-issue>"
    return 0
  fi
  [ "$ids" != '[]' ] || return 0
  if ! metas=$(holder_read_many "$ids" 2>&1); then
    holder_unheld "$card's sub-issues, if $from released any with it, were not held for $me in Linear: Linear could not be asked who holds them: $(first_sentence "$metas"). Pick each up here with: ocnus task pickup $name <sub-issue>"
    return 0
  fi
  for sub in $(jq -r '.[]' <<< "$ids"); do
    [[ $sub =~ $CARD_RE ]] || continue
    meta=$(jq -c --arg c "$sub" '.[$c] // empty' <<< "$metas" 2>/dev/null) || meta=''
    [ -n "$meta" ] && [ "$(jq -r --arg m "$from" --arg p "$card" \
        '.machine == $m and .released == true and .parent == $p' <<< "$meta" 2>/dev/null)" = true ] || continue
    at=$(date -u +%Y-%m-%dT%H:%M:%SZ)
    meta=$(jq -c --arg m "$me" --arg at "$at" \
      'del(.parent, .from, .with) | .machine = $m | .released = false | .at = $at' <<< "$meta")
    if said=$(holder_write "$sub" "$meta" 2>&1); then
      HOLDER_HELD+=("$sub")
      holder_label "$sub" on
      # It is this machine's again: a handover row this machine recorded
      # for it, as once another machine picked the card up from here and
      # this one saw the sub-issue taken (holder_moved), goes, as a pickup's
      # log_import drops the card's, so that task start here starts it. But
      # only when it has no other row here: rows of a run of it here that
      # came before are no part of the unstarted sub-issue the card brought,
      # and dropping the handover would make the last of them its latest.
      if holder_started_here "$name" "$sub"; then
        handed_over "$name" "$sub" &&
          holder_note "$sub is held by $me in Linear now, unstarted, but this machine has rows of an earlier run of it, which end in its handover, so task start here refuses it. See: ocnus task log $name $sub"
      else
        log_import "$name" "$sub" '[]' "$me" >/dev/null 2>&1 ||
          holder_note "$sub is held by $me in Linear now, but a handover row of it here could not be cleared from $STORE, so task start here may refuse it: pick it up here with: ocnus task pickup $name $sub"
      fi
    else
      holder_unheld "$sub was not held for $me in Linear: its attachment could not be written: $(first_sentence "$said"). Pick it up here with: ocnus task pickup $name $sub"
    fi
  done
  return 0
}

# The repos of the card's task here, for its attachment, as task_handover
# names them: each worktree's repo, its branch, and where origin has its
# commits. A worktree whose HEAD is in origin's branch of that name, or, for
# a branch origin does not have, in the default branch, has nothing to push,
# and a wip ref an earlier hand-off left for it goes (wip_drop). Any other is
# pushed to refs/ocnus/wip/<branch> (wip_push), unless the wip ref is at its
# HEAD already. A wip ref at a commit the branch here never had (wip_ours, in
# handover.sh), as one a take left, is neither pushed over nor deleted.
# When the worktree has commits to push, they are not pushed, saying so,
# and the list names none of the task's repos, so that a take refuses the
# card (task_pickup) rather than make its task without them, from the
# default branch or with that repo left out; when it has none, its entry
# is as it would be with no wip ref. The list goes in HOLDER_REPOS, as JSON. It fails, saying why
# in HOLDER_WHY, at the first worktree it cannot read or push, having pushed
# those before it.
#   holder_repos <space> <card ID, in upper case>
HOLDER_REPOS='[]' HOLDER_WHY=''
holder_repos() {
  local name=$1 card=$2 dir tdir f repo branch head out onorigin wip base on push repos='[]' n=0 left=0
  HOLDER_REPOS='[]' HOLDER_WHY=''
  if ! dir=$(cd -P "$SPACES/$name" 2>/dev/null && pwd); then
    HOLDER_WHY="there is no space called '$name' here"
    return 1
  fi
  task_folders "$dir" "$card" folder
  case ${#TASK_FOLDERS[@]} in
    0) HOLDER_WHY="$card has no task in $dir/tasks"; return 1 ;;
    1) tdir=${TASK_FOLDERS[0]} ;;
    *) HOLDER_WHY="$card has more than one task folder in $dir/tasks"; return 1 ;;
  esac
  for f in "$tdir"/* "$tdir"/.[!.]* "$tdir"/..?*; do
    [ -f "$f/.git" ] && [ ! -L "$f" ] || continue
    n=$((n + 1))
    if ! repo=$(worktree_repo "$f"); then
      HOLDER_WHY="git cannot read ${f#"$dir"/} as a worktree"
      return 1
    fi
    if ! branch=$(git -C "$f" symbolic-ref -q --short HEAD 2>/dev/null); then
      HOLDER_WHY="${f#"$dir"/} is on no branch"
      return 1
    fi
    if ! head=$(git -C "$f" rev-parse -q --verify 'HEAD^{commit}' 2>/dev/null); then
      HOLDER_WHY="${f#"$dir"/} has no commit git can read"
      return 1
    fi
    if ! has_origin "$repo"; then
      HOLDER_WHY="${repo##*/} has no origin to put ${f#"$dir"/}'s work on"
      return 1
    fi
    if ! out=$(git -C "$repo" ls-remote origin "refs/heads/$branch" "refs/ocnus/wip/$branch" 2>&1); then
      HOLDER_WHY="origin could not be asked about $branch for ${f#"$dir"/}: $(first_sentence "$out")"
      return 1
    fi
    onorigin=$(awk -v ref="refs/heads/$branch" '$2 == ref { print $1; exit }' <<< "$out")
    wip=$(awk -v ref="refs/ocnus/wip/$branch" '$2 == ref { print $1; exit }' <<< "$out")
    on=false push=1
    if [ -n "$onorigin" ]; then
      on=true
      ! git -C "$repo" merge-base --is-ancestor "$head" "$onorigin" 2>/dev/null || push=0
    else
      base=$(base_ref "$repo" 2>/dev/null) || base=''
      if [ -n "$base" ] && [ "$base" != "$branch" ] && resolves "$repo" "$base" &&
          git -C "$repo" merge-base --is-ancestor "$head" "$base" 2>/dev/null; then
        push=0
      fi
    fi
    if ! wip_ours "$f" "$branch" "$wip" "$head"; then
      if [ "$push" = 1 ]; then
        left=1
        holder_note "origin's refs/ocnus/wip/$branch is at $wip, a commit $branch here never had, as one a take left from the machine $card came from, so it was left, and ${f#"$dir"/}'s commits were not pushed there. Look at it with: git -C $repo fetch origin refs/ocnus/wip/$branch, then git -C $repo log FETCH_HEAD. Once it holds nothing you need, delete it with: git -C $repo push --no-verify origin :refs/ocnus/wip/$branch, and the next hand-off pushes them."
      else
        holder_note "origin's refs/ocnus/wip/$branch is at $wip, a commit $branch here never had, as one a take left from the machine $card came from, so it was left, though origin has every commit of ${f#"$dir"/}'s. Look at it with: git -C $repo fetch origin refs/ocnus/wip/$branch, then git -C $repo log FETCH_HEAD. Once it holds nothing you need, delete it with: git -C $repo push --no-verify origin :refs/ocnus/wip/$branch"
      fi
      push=0
    elif [ "$push" = 1 ]; then
      if ! wip_push "$f" "$branch" "$wip" "$head"; then
        HOLDER_WHY="could not push ${f#"$dir"/}'s commits to refs/ocnus/wip/$branch on origin (git says why above)"
        return 1
      fi
    elif [ -n "$wip" ] && ! wip_drop "$f" "$branch" "$wip"; then
      holder_note "could not delete refs/ocnus/wip/$branch on origin, which an earlier hand-off of $card pushed and which origin's branches hold now (git says why above)"
    fi
    if ! repos=$(jq -c --arg repo "${f##*/}" --arg branch "$branch" --arg head "$head" \
        --argjson wip "$([ "$push" = 1 ] && echo true || echo false)" --argjson on "$on" '
        . + [{repo: $repo, branch: $branch} + (if $wip or $on then {head: $head} else {} end) + {wip: $wip}
          + (if $on then {onOrigin: true} else {} end)]' <<< "$repos" 2>/dev/null); then
      HOLDER_WHY="could not put the repos of $card's task together"
      return 1
    fi
  done
  if [ "$n" = 0 ]; then
    HOLDER_WHY="$card's task, ${tdir#"$dir"/}, has no worktree"
    return 1
  fi
  if [ "$left" = 1 ]; then
    holder_note "$card's attachment in Linear names none of its task's repos, as a worktree's commits were not pushed, so that a take refuses it rather than make its task without them."
    repos='[]'
  fi
  HOLDER_REPOS=$repos
}

# Whether this machine may act on the card, as far as Linear says, before
# the command does anything: it fails once the attachment names another
# machine, with why the command stops in HOLDER_WHY. When that machine took
# the card from here (holder_took), the card is recorded as handed over
# here first (holder_moved); when it took nothing from here, nothing is
# recorded (holder_elsewhere). A run of the card that has ended there
# (holder_ended) holds it for no machine: with --new, for a command that
# begins a run of the card, as task new, task start and the chain do, it
# never stops one, and without it, it stops only a card taken from here.
# It succeeds asking Linear nothing on a machine with no name or no key
# (holder_on), and with a note when Linear cannot be asked, so that the
# command goes on as it would have. A card whose latest row here is its
# handover is left to the command's own checks, which refuse it; but with
# --new, which begins a run of the card whatever its rows say, it stops,
# as handed over (handed_over_why), unless Linear says the run of it there
# has ended, asking nothing more and recording nothing. The attachment's
# metadata it read goes in HOLDER_META, or nothing when it read none, so
# that a command that writes the attachment next, as task handover does,
# keeps what it does not change without asking Linear again. HOLDER_UNREAD
# is 1 when it asked Linear and got no answer, and 0 otherwise, so that
# such a command can tell a card with no attachment from one whose
# attachment could not be read. A card this machine released in Linear
# that has no handover row here, as a sub-issue released with the card it
# was sliced from (holder_release), which has no row of its own until it
# starts, stops it too, with or without --new: this machine leaves it alone
# until it is picked up here again (holder_released_here).
#   holder_check <space> <card ID, in upper case> [--new]
HOLDER_META='' HOLDER_UNREAD=0
holder_check() {
  local name=$1 card=$2 new=0 me='' meta='' holder=''
  [ "${3:-}" != --new ] || new=1
  HOLDER_WHY='' HOLDER_META='' HOLDER_UNREAD=0
  if handed_over "$name" "$card"; then
    [ "$new" = 1 ] || return 0
    HOLDER_WHY="$(handed_over_why "$name" "$card")"
    holder_on >/dev/null && meta=$(holder_read "$card" 2>/dev/null) && [ -n "$meta" ] && holder_ended "$meta" || return 1
    HOLDER_WHY=''
    return 0
  fi
  me=$(holder_on) || return 0
  if ! meta=$(holder_read "$card" 2>&1); then
    HOLDER_UNREAD=1
    holder_note "could not ask Linear who holds $card, so it is taken to be this machine's still: $(first_sentence "$meta")."
    return 0
  fi
  [ -n "$meta" ] || return 0
  HOLDER_META=$meta
  holder=$(jq -r '.machine' <<< "$meta" 2>/dev/null) || holder=''
  if [ "$holder" = "$me" ]; then
    holder_released_here "$name" "$card" "$meta" || return 0
    return 1
  fi
  if holder_ended "$meta" && { [ "$new" = 1 ] || ! holder_took "$meta" "$me"; }; then
    return 0
  elif holder_took "$meta" "$me"; then
    holder_moved "$name" "$card" "$meta"
  else
    holder_elsewhere "$name" "$card" "$meta"
  fi
  return 1
}

# Whether the attachment's metadata $3, which names this machine, has the
# card released by it, in a run that has not ended (holder_ended), and why
# a command leaves it alone then, in HOLDER_WHY: for a sub-issue released
# with the card it was sliced from, the pickup of that card, as its parent
# names it (holder_parent), for one released with a stack of slices of that
# card, the pickup of that stack, as its with names a slice of it
# (holder_with), and for any other card, its own. Nothing is
# recorded: a sub-issue has no row here until it starts.
#   holder_released_here <space> <card ID, in upper case> <the attachment's metadata>
holder_released_here() {
  local name=$1 card=$2 meta=$3 me parent with
  [ "$(jq -r '.released' <<< "$meta" 2>/dev/null)" = true ] && ! holder_ended "$meta" || return 1
  me=$(jq -r '.machine' <<< "$meta" 2>/dev/null) || me='this machine'
  parent=$(holder_parent "$meta") with=$(holder_with "$meta")
  if [ -n "$parent" ] && [ -n "$with" ]; then
    HOLDER_WHY="$card is released by $me in Linear, a slice of $parent that had not started, with the stack of slices $with is in, for another machine to pick up, so this machine leaves it alone until that stack is picked up here again, with: ocnus task pickup $name $with."
  elif [ -n "$parent" ]; then
    HOLDER_WHY="$card is released by $me in Linear, with $parent, the card it was sliced from, for another machine to pick up, so this machine leaves it alone until $parent is picked up here again, with: ocnus task pickup $name $parent."
  else
    HOLDER_WHY="$card is released by $me in Linear, for another machine to pick up, so this machine leaves it alone until it is picked up here again, with: ocnus task pickup $name $card."
  fi
}

# The cards of a pass of ocnus's watch, as merges_waiting prints them, but
# each that another machine holds now: one question to Linear for them all
# (holder_read_many), and each card whose attachment names another machine
# is left out, as holder_check leaves it alone: recorded as handed over here
# when that machine took it from here (holder_moved), and with a note alone
# when it took nothing from here (holder_elsewhere). For such a card, the
# note goes in merges/<space>/<card>.holder too, as one line, the time, then
# the note, then how to record its merge here (task_merged, in merges.sh), for
# `task log` and `status` to say why the watch leaves it (merges_seen and
# merges_status): with nothing else waiting, the watch ends without writing
# merges/.alive, and they would blame a watch that is not running. The watch
# keeps the file while the card waits on its merge (merges_tidy), and the
# launchd agent wakes it every minute while the card waits, so the file is
# written afresh each minute. A card whose run there has ended, and that took
# nothing from here, is watched. So is a card this machine started while
# another machine held it approved and unstarted (holder_unstarted_elsewhere),
# which a write of its attachment holds here first (holder_sync), kept for
# the watch to make when Linear refused it for a reason that may pass, and
# not written again while one is kept (kept_write, kept_hold_waits, in
# linear-kept.sh), and which is watched whether or not Linear took that
# write, as any card this machine holds is, so that its merge is recorded
# here. All of them, asking nothing,
# on a machine with no name or no key (holder_on), and with a note when
# Linear cannot be asked.
#   holder_watch <the cards, as merges_waiting prints them>
holder_watch() {
  local waiting=$1 me sep=$'\x1f' space card ids metas meta holder
  if ! me=$(holder_on) || [ -z "$waiting" ]; then
    printf '%s\n' "$waiting"
    return 0
  fi
  ids=$(while IFS=$sep read -r space card; do [ -z "$card" ] || printf '%s\n' "$card"; done <<< "$waiting")
  ids=$(jq -Rsc 'split("\n") | map(select(length > 0)) | unique' <<< "$ids")
  if ! metas=$(holder_read_many "$ids" 2>&1); then
    holder_note "could not ask Linear who holds the cards that wait on their merge, so this pass watches each of them: $(first_sentence "$metas")."
    printf '%s\n' "$waiting"
    return 0
  fi
  while IFS=$sep read -r space card; do
    [ -n "$card" ] || continue
    meta=$(jq -c --arg c "$card" '.[$c] // empty' <<< "$metas" 2>/dev/null) || meta=''
    holder=''
    [ -z "$meta" ] || holder=$(jq -r '.machine' <<< "$meta" 2>/dev/null) || holder=''
    if [ -n "$meta" ] && [ "$holder" != "$me" ] && ! handed_over "$space" "$card" &&
        ! { holder_ended "$meta" && ! holder_took "$meta" "$me"; }; then
      if holder_unstarted_elsewhere "$space" "$card" "$meta" "$me"; then
        kept_hold_waits "$space" "$card" ||
          kept_write "$space" "$card" "$(kept_last_row "$space" "$card")" hold sync </dev/null >&2
        printf '%s\n' "$space$sep$card"
      elif holder_took "$meta" "$me"; then
        holder_moved "$space" "$card" "$meta"
      else
        holder_elsewhere "$space" "$card" "$meta"
        holder_note "$HOLDER_WHY"
        # On stderr, with the notes: what it prints on stdout is the cards kept.
        merges_write "$space/$card.holder" \
          "$(date +%s) $HOLDER_WHY Once its pull requests have merged, record the merge here with: ocnus task merged $space $card." >&2
      fi
      continue
    fi
    printf '%s\n' "$space$sep$card"
  done <<< "$waiting"
}

# Print the metadata of the attachments of the cards $1, a JSON list of card
# IDs in upper case, as one JSON object with each card that has one, by its
# ID: HOLDER_CARDS cards to a question (HOLDER_READ_MANY). A card with no
# attachment, or one whose metadata is not what ocnus writes, is left out.
# It stops, saying why, when Linear cannot be asked or answers with
# something that is not the cards.
#   holder_read_many <the card IDs, as a JSON list>
holder_read_many() {
  local ids=$1 key n at=0 vars data out all='{}'
  linear_tools
  key=$(linear_saved_key) || exit 1
  n=$(jq length <<< "$ids" 2>/dev/null) || die "could not put the question about the cards' attachments together."
  while [ "$at" -lt "$n" ]; do
    vars=$(jq -c --argjson at "$at" --argjson first "$HOLDER_CARDS" --arg url "$HOLDER_URL" "$CARDS_NAMED_DEF"'
      .[$at:($at + $first)] | {first: length, urls: map($url + .), filter: cards_named}' <<< "$ids" 2>/dev/null) ||
      die "could not put the question about the cards' attachments together."
    data=$(linear_ask "$key" "$HOLDER_READ_MANY" "$vars") || exit 1
    out=$(printf '%s' "$data" | jq -c --arg url "$HOLDER_URL" '
      def text: type == "string" and length > 0;
      if (.issues.nodes | type) != "array" then error("not the cards") else . end
      | [.issues.nodes[] | . as $i | select($i.identifier | text)
         | [$i.attachments.nodes[]? | select(.url == $url + $i.identifier) | .metadata
            | select(type == "object" and (.machine | text) and (.released | type) == "boolean" and (.at | text))]
         | select(length > 0) | {key: $i.identifier, value: .[0]}]
      | from_entries' 2>/dev/null) && [ -n "$out" ] ||
      die "Linear's answer about the cards' attachments was not one ocnus can read."
    all=$(jq -c --argjson more "$out" '. + $more' <<< "$all")
    at=$((at + HOLDER_CARDS))
  done
  printf '%s\n' "$all"
}

# Record that another machine holds the card now, from its attachment's
# metadata $3: a row of the card's own, its step handover, done with no
# next, as task_handover records one, whose summary says which machine took
# the card and when, and whose flags say what of it is left here
# (holder_left). Nothing here is removed or changed. From then on this
# machine leaves the card alone, as it leaves one it handed over
# (handed_over, in handover.sh), until it is picked up here again. Nothing
# is recorded once the card's merge is. It says so on stderr, and leaves why
# the command that found it stops in HOLDER_WHY.
#   holder_moved <space> <card ID, in upper case> <the attachment's metadata>
holder_moved() {
  local name=$1 card=$2 meta=$3 holder at how=held left id=''
  holder=$(jq -r '.machine // ""' <<< "$meta" 2>/dev/null) || holder=''
  machine_valid "$holder" || holder='another machine'
  at=$(jq -r '.at // "" | tostring' <<< "$meta" 2>/dev/null) || at=''
  at=$(plain_note "$at")
  [ "$(jq -r '.released' <<< "$meta" 2>/dev/null)" != true ] || how=released
  left=$(holder_left "$name" "$card" "$meta")
  [ "${#left}" -le "$HANDOFF_LINE_MAX" ] || left="${left:0:$((HANDOFF_LINE_MAX - 3))}..."
  { store_ready && id=$(store_handoff --unless-merged "$name" "$card" handover done '' \
      "Taken by $holder at ${at:-a time Linear does not say}: Linear has it $how by $holder, so this machine leaves it alone until it is picked up here again." \
      "$left" '' '' '' '' '' '' '' ''); } 2>/dev/null || id=''
  HOLDER_WHY="$card was taken by $holder at ${at:-a time Linear does not say}, and Linear has it $how by $holder now, so this machine leaves it alone"
  case $id in
    merged) HOLDER_WHY="$HOLDER_WHY, though its merge is recorded here already, so nothing more was recorded of it." ;;
    '' | *[!0-9]*) HOLDER_WHY="$HOLDER_WHY, though that could not be recorded in $STORE." ;;
    *) HOLDER_WHY="$HOLDER_WHY: it is recorded here as handed over, and anything of it here is left as it is (see: ocnus task log $name $card)." ;;
  esac
  holder_note "$HOLDER_WHY"
  [ -z "$left" ] || holder_note "$left"
}

# What of the card is left on this machine once another has taken it, as
# one line: each task folder of its here, and in each worktree in it, the
# commits that origin lacks and the changes not committed, which did not go
# with the card. A commit counts as on origin once origin's branch of the
# worktree's name, its wip ref or its default branch has it, or the
# attachment names it for that repo: the machine that took the card took it
# from there. Origin is asked with ls-remote alone, and a commit there that
# is not here counts as none, so the count errs on the side of more. git
# status takes no optional locks, so that the worktree's index is left as it
# was. Nothing when the card has no task here.
#   holder_left <space> <card ID, in upper case> <the attachment's metadata>
holder_left() {
  local name=$1 card=$2 meta=$3 dir tdir f repo branch head base out t list count dirty text='' part
  local tips=()
  dir=$(cd -P "$SPACES/$name" 2>/dev/null && pwd) || return 0
  task_folders "$dir" "$card" folder
  for tdir in ${TASK_FOLDERS[@]+"${TASK_FOLDERS[@]}"}; do
    text="${text:+$text }Its task is left here as it was, at $tdir."
    for f in "$tdir"/* "$tdir"/.[!.]* "$tdir"/..?*; do
      [ -f "$f/.git" ] && [ ! -L "$f" ] || continue
      repo=$(worktree_repo "$f") || continue
      part=''
      tips=()
      head=$(git -C "$f" rev-parse -q --verify 'HEAD^{commit}' 2>/dev/null) || head=''
      if [ -n "$head" ]; then
        base=$(base_ref "$repo" 2>/dev/null) || base=''
        [ -z "$base" ] || ! resolves "$repo" "$base" || tips+=("$base")
        branch=$(git -C "$f" symbolic-ref -q --short HEAD 2>/dev/null) || branch=''
        if [ -n "$branch" ] && has_origin "$repo" &&
            out=$(git -C "$repo" ls-remote origin "refs/heads/$branch" "refs/ocnus/wip/$branch" 2>/dev/null); then
          for t in $(awk '{ print $1 }' <<< "$out"); do ! resolves "$repo" "$t" || tips+=("$t"); done
        fi
        for t in $(jq -r --arg r "${f##*/}" '.repos[]? | select(.repo == $r) | .head // empty | strings' <<< "$meta" 2>/dev/null); do
          ! resolves "$repo" "$t" || tips+=("$t")
        done
        if [ "${#tips[@]}" -gt 0 ]; then
          list=$(git -C "$f" rev-list --abbrev-commit HEAD --not "${tips[@]}" 2>/dev/null) || list=''
          count=$(grep -c . <<< "$list" || true)
          if [ "$count" != 0 ]; then
            part="$count commit$([ "$count" = 1 ] || echo s) that origin lacks, $(head -n 3 <<< "$list" | paste -sd, - | sed 's/,/, /g')"
            [ "$count" -le 3 ] || part="$part and more"
          fi
        fi
      fi
      dirty=$(GIT_OPTIONAL_LOCKS=0 git -C "$f" status --porcelain --untracked-files=all 2>/dev/null) || dirty=''
      [ -z "$dirty" ] || part="${part:+$part, and }changes not committed"
      [ -z "$part" ] || text="$text ${f##*/} has $part."
    done
  done
  printf '%s' "$text"
}
