# `ocnus web machines [--json]`: the other machines whose ocnus page is on
# the tailnet, for the buttons at the top of the page that `ocnus web`
# serves (web/page/), which go to each one's page. Sourced by cli/ocnus.
#
# Nothing is set up for it. It takes the peers that `tailscale status --json`
# gives as online, and asks each one's https://<its name on the tailnet>/
# api/machine at once, with curl, the page's header and a limit of
# WEB_MACHINES_S seconds each: a peer that answers with a name a machine may
# have (machine_valid, in machine.sh) serves an ocnus page. A phone, or a Mac
# without ocnus, answers no such name, or nothing, and is not listed. Each
# serving machine carries the shares its /api/machine gave, how its page's
# server shares its work with another machine's page (web/server.mjs), or 0
# when it gave none, as an ocnus from before that does, so that a page can
# tell a machine whose ocnus is too old to share its work.
#
# What it finds is remembered in web-machines.json in ocnus's folder, by each
# machine's name with its address, so that a machine found before is listed
# still, as not serving, while its page is not, and across a restart of
# `ocnus web`. It is written only when what it remembers changes, in one
# rename, as web_record_mine writes web.json. Its shares is not remembered.
# This machine, by its name, is never listed, nor remembered.
#
# It prints {"machines": [{"machine", "url", "serving", "shares"}]}, ordered
# by name, with --json, shares 0 for a machine not serving, and a line for
# each machine without. When Tailscale cannot be read, it fails, saying why,
# and remembers nothing new.
#
# A worktree's copy refuses it, as it does any `ocnus web` but `web status`
# (guard.sh), since it writes what it remembers.

WEB_MACHINES_USAGE='usage: ocnus web machines [--json]'
# How long each peer has to answer, in whole seconds, as curl's --max-time
# takes them.
WEB_MACHINES_S=3

# web_machines_record: the path of what it remembers.
web_machines_record() { printf '%s\n' "$ENT_HOME/web-machines.json"; }

# web_machines_kept: the machines it remembers, as a JSON array of
# {machine, url}, each a name a machine may have and an address of the form
# https://<name on the tailnet>/; [] when there is no record, or one that
# cannot be read.
web_machines_kept() {
  local file
  file=$(web_machines_record)
  [ -f "$file" ] || { printf '[]\n'; return 0; }
  jq -c '[if type == "object" and (.machines | type) == "array" then .machines[] else empty end
    | select(type == "object" and (.machine | type) == "string" and (.url | type) == "string")
    | select(.machine | test("^[A-Za-z0-9._-]{1,40}$"))
    | select(.url | test("^https://[a-z0-9-]+(\\.[a-z0-9-]+)*/$"))
    | {machine, url}]' "$file" 2>/dev/null || printf '[]\n'
}

# web_machines_peers <tailscale>: the names on the tailnet of the peers that
# Tailscale gives as online, a line each, without the dot that ends each,
# and only those an address can use, as web_name takes this machine's. Fails,
# saying why, when Tailscale is not running and signed in.
web_machines_peers() {
  local ts=$1 status='' state='' name
  status=$("$ts" status --json 2>/dev/null) || true
  state=$(jq -r 'if type == "object" then .BackendState // "" else "" end' <<< "$status" 2>/dev/null) || state=''
  case $state in
    Running) ;;
    '') die "Tailscale is not running: $ts status --json gave no state, so ocnus web machines could not look for the other machines' pages." ;;
    *) die "Tailscale is not connected: its state is $state, so ocnus web machines could not look for the other machines' pages." ;;
  esac
  jq -r '.Peer // {} | if type == "object" then .[] else empty end
    | select(type == "object" and .Online == true) | .DNSName // "" | strings' <<< "$status" 2>/dev/null |
    while IFS= read -r name; do
      name=${name%.}
      case $name in
        '' | *[!abcdefghijklmnopqrstuvwxyz0123456789.-]* | .* | *..* | *.) ;;
        *) printf '%s\n' "$name" ;;
      esac
    done
}

# web_machines_remember <list>: write what it remembers, the JSON array of
# {machine, url} given, in one rename, unless it remembers that already.
web_machines_remember() {
  local file tmp was
  file=$(web_machines_record)
  was=$(web_machines_kept)
  [ "$(jq -cS . <<< "$was")" != "$(jq -cS . <<< "$1")" ] || return 0
  mkdir -p "$ENT_HOME"
  tmp=$(mktemp "$file.XXXXXX") || return 0
  if jq '{machines: .}' <<< "$1" > "$tmp" 2>/dev/null; then
    mv -f "$tmp" "$file"
  else
    rm -f "$tmp"
  fi
}

# web_machines_line <machine> <url> <serving>: one machine as the line
# without --json gives it.
web_machines_line() {
  if [ "$3" = true ]; then
    printf '%s  %s  serving\n' "$1" "$2"
  else
    printf '%s  %s  not serving\n' "$1" "$2"
  fi
}

# ocnus web machines [--json]: the other machines whose ocnus page has been
# found on the tailnet, now or before, and whether each one's page serves.
web_machines() {
  local json=0 ts names='' me='' scratch name pids='' pid i=0 n said='' shares=0 found='' list machines
  case $# in
    0) ;;
    1) [ "$1" = --json ] || die "$WEB_MACHINES_USAGE"; json=1 ;;
    *) die "$WEB_MACHINES_USAGE" ;;
  esac
  command -v jq >/dev/null 2>&1 ||
    die "jq is not installed, and ocnus web machines needs it to read what Tailscale says. Install it, then run ocnus web machines again."
  ts=$(web_tailscale) ||
    die "Tailscale is not installed: there is no tailscale command on the PATH, and none at ${OCNUS_TAILSCALE_APP:-$WEB_TAILSCALE_APP}, so ocnus web machines could not look for the other machines' pages."
  names=$(web_machines_peers "$ts") || exit 1
  me=$(machine_name) || me=''

  # Every peer at once, each one's answer and curl's exit code in files of
  # its own, numbered as the peers are, so that the slowest one alone sets
  # how long it takes.
  scratch=$(mktemp -d)
  while IFS= read -r name; do
    [ -n "$name" ] || continue
    i=$((i + 1))
    printf '%s\n' "$name" > "$scratch/$i.name"
    {
      n=0
      curl -q -sS -f --max-time "$WEB_MACHINES_S" -H 'X-Ocnus-Web: 1' "https://$name/api/machine" \
        > "$scratch/$i.said" 2>/dev/null || n=$?
      printf '%s\n' "$n" > "$scratch/$i.code"
    } &
    pids="$pids $!"
  done <<< "$names"
  for pid in $pids; do wait "$pid" 2>/dev/null || true; done

  # A peer serves an ocnus page when its curl ended well with an answer
  # that names a machine, a name a machine may have, but this one's. Its
  # shares is the whole number the answer gives, or 0, after the name, which
  # has no space in it.
  n=0
  while [ "$n" -lt "$i" ]; do
    n=$((n + 1))
    [ "$(cat "$scratch/$n.code" 2>/dev/null)" = 0 ] || continue
    said=$(jq -r 'if type == "object" then
        "\(.machine | if type == "string" then . else "" end) \(.shares | if type == "number" and . >= 0 and . < 1000000 and . == floor then . else 0 end)"
      else "" end' "$scratch/$n.said" 2>/dev/null) || said=''
    shares=${said##* }
    said=${said% *}
    machine_valid "$said" || continue
    [ "$said" != "$me" ] || continue
    name=$(cat "$scratch/$n.name")
    found="$found$(jq -cn --arg m "$said" --arg u "https://$name/" --argjson s "$shares" '{machine: $m, url: $u, shares: $s}')"$'\n'
  done
  rm -rf "$scratch"

  # What it remembers, with what it found now in place of what it
  # remembered of the same machine, ordered by name, and whether each one's
  # page serves now, with the shares it gave then. A name two peers both
  # gave is taken from the first.
  found=$(jq -cs '.' <<< "$found")
  list=$(jq -cn --argjson found "$found" --argjson kept "$(web_machines_kept)" --arg me "$me" '
    ($found | map(.machine)) as $now
    | ([$found[] | {machine, url}] + [$kept[] | select(.machine as $m | $now | index($m) | not)])
    | map(select(.machine != $me))
    | unique_by(.machine)')
  web_machines_remember "$list"
  machines=$(jq -c --argjson found "$found" '
    map(. as $m | ([$found[] | select(.machine == $m.machine and .url == $m.url)] | first) as $f
      | $m + {serving: ($f != null), shares: (if $f == null then 0 else $f.shares end)})' <<< "$list")

  if [ "$json" = 1 ]; then
    jq -cn --argjson machines "$machines" '{machines: $machines}'
    return 0
  fi
  if [ "$(jq 'length' <<< "$machines")" = 0 ]; then
    say "No other machine's ocnus page has been found on the tailnet."
    return 0
  fi
  jq -r '.[] | [.machine, .url, (.serving | tostring)] | join("\u001f")' <<< "$machines" |
    while IFS=$'\037' read -r name said n; do web_machines_line "$name" "$said" "$n"; done
}
