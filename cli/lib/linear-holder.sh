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
#   log       the card's hand-offs, oldest first, as one string of JSON
#             (log_export), so that Linear keeps it as it was given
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
# it has not seen.
#   log_missing_sql <space> <card ID, in upper case> <the log> <this machine's name>
log_missing_sql() {
  local s c
  s=$(sql_str "$1") c=$(sql_str "$2")
  printf "missing as (
      select j.key as nth, j.value as r, json_extract(j.value, '\$.origin') as origin,
        cast(json_extract(j.value, '\$.id') as text) as origin_id
      from json_each(%s) as j
      where not exists (select 1 from handoffs h where h.space = %s and h.card = %s
        and ((json_extract(j.value, '\$.origin') = %s and h.origin is null
            and cast(h.id as text) = cast(json_extract(j.value, '\$.id') as text))
          or (h.origin = json_extract(j.value, '\$.origin')
            and h.origin_id = cast(json_extract(j.value, '\$.id') as text)))))" \
    "$(sql_str "$3")" "$s" "$c" "$(sql_str "$4")"
}

# How many of the rows of the log $3 the card's log in the space does not
# have yet (log_missing_sql), or fail when the store cannot be read.
#   log_missing <space> <card ID, in upper case> <the log> <this machine's name>
log_missing() {
  store_ready || return 1
  printf '%s\n' "with $(log_missing_sql "$@") select count(*) from missing;" | store "$STORE"
}

# Add to the card's log in the space each row of the log $3 that it does not
# have yet (log_missing_sql), in the log's order, after the rows it has, each
# with its time, its lines and where it was first recorded, in one
# statement. The SQL goes to sqlite3 on stdin, since a long log is too long
# for an argument. Then, when the card's latest row is still the row a
# handover recorded here, as when this machine picks up a card it released
# with nothing recorded of it since, that row goes: the card is this
# machine's again. It fails when the store cannot be written.
#   log_import <space> <card ID, in upper case> <the log> <this machine's name>
log_import() {
  local s c
  s=$(sql_str "$1") c=$(sql_str "$2")
  store_ready || return 1
  printf '%s\n' "begin immediate;
    with $(log_missing_sql "$@")
    insert into handoffs (at, space, card, step, status, next, summary, flags, question, options,
      answer, reason, approved, closed, risk, findings, origin, origin_id)
    select json_extract(r, '\$.at'), $s, $c, json_extract(r, '\$.step'), json_extract(r, '\$.status'),
      json_extract(r, '\$.next'), json_extract(r, '\$.summary'), json_extract(r, '\$.flags'),
      json_extract(r, '\$.question'), json_extract(r, '\$.options'), json_extract(r, '\$.answer'),
      json_extract(r, '\$.reason'), json_extract(r, '\$.approved'), json_extract(r, '\$.closed'),
      json_extract(r, '\$.risk'), json_extract(r, '\$.findings'), origin, origin_id
    from missing order by nth;
    delete from handoffs where id = (select id from handoffs where space = $s and card = $c order by id desc limit 1)
      and step = 'handover';
    commit;" | store -bail "$STORE"
}
