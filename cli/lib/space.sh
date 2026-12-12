# Spaces: groups of repos, each of which opens in Herdr as one space. Sourced
# by cli/ocnus.

# A space is a folder in $SPACES:
#   SPACE.md     what the space is and what belongs in each repo
#   repos        one repo path per line (~/ for the home folder, # for comments)
#   teams        the keys of the space's Linear teams, like ABC, one per line
#   automerge    on, while ocnus's watch merges the space's cards' pull
#                requests once their checks pass (automerge.sh)
#   retry        off, while ocnus's watch retries no agent of the space's
#                cards that hit an error (retry.sh)
#   links/       generated: a link to each repo, named after its folder
#   CLAUDE.md, AGENTS.md   generated: links to the doc, so agents read it

valid_name() { case ${1:-} in '' | *[!a-z0-9-]*) return 1 ;; esac; }

# Print a space's folder, or stop if there is no such space.
space_dir() {
  local name=${1:-}
  [ -n "$name" ] || die "which space? See: ocnus space ls"
  valid_name "$name" && [ -d "$SPACES/$name" ] ||
    die "no space called '$name'. Make it with: ocnus space new $name"
  (cd -P "$SPACES/$name" && pwd)
}

# Mark a space's folder as trusted by Claude Code (see trust.sh), when
# ocnus made it: a folder of its own in $SPACES. A space name that is
# a link leads to a folder someone else made, perhaps a repo, and ocnus
# does not answer for that. Claude Code asks about it itself, once.
trust_space() {
  local name=$1
  [ ! -L "$SPACES/$name" ] || return 0
  # The real path, which is what Claude Code looks up: $SPACES may run
  # through a link.
  trust_folder "$(space_dir "$name")"
}

# Print a space's repo paths, absolute, one per line.
space_repos() {
  local dir=$1 line
  [ -f "$dir/repos" ] || return 0
  while IFS= read -r line || [ -n "$line" ]; do
    case $line in
      '' | '#'*) continue ;;
      '~/'*) line=$HOME/${line#'~/'} ;;
    esac
    printf '%s\n' "$line"
  done < "$dir/repos"
}

is_repo() { [ -e "$1/.git" ]; }

# Rebuild what is generated in a space folder. Only links are ever removed
# or replaced; a real file in the way is reported and left alone.
sync_links() {
  local dir=$1 src dst base names=$'\n'
  mkdir -p "$dir/links"
  while IFS= read -r src; do
    base=${src##*/}
    dst=$dir/links/$base
    names+=$base$'\n'
    is_repo "$src" || say "  warning: $src is missing or is not a git repo"
    if [ -L "$dst" ]; then
      [ "$(readlink "$dst")" = "$src" ] || { rm "$dst"; ln -s "$src" "$dst"; }
    elif [ -e "$dst" ]; then
      say "  skipped  links/$base (a real file is in the way)"
    else
      ln -s "$src" "$dst"
    fi
  done < <(space_repos "$dir")
  for dst in "$dir"/links/*; do
    [ -L "$dst" ] || continue
    case $names in *$'\n'"${dst##*/}"$'\n'*) ;; *) rm "$dst" ;; esac
  done
  for base in CLAUDE.md AGENTS.md; do
    [ -e "$dir/$base" ] || [ -L "$dir/$base" ] || ln -s SPACE.md "$dir/$base"
  done
}

# Print the real folder of the repo a path names, or stop if it is not one.
repo_at() {
  local path=$1 abs
  [ -d "$path" ] || die "$path is not a folder"
  abs=$(cd "$path" && pwd -P)
  is_repo "$abs" || die "$abs is not a git repo (the top folder of a clone is needed)"
  printf '%s\n' "$abs"
}

# Add a line for a repo to a space's repos file, with ~/ for the home folder.
store_repo() {
  local dir=$1 abs=$2
  case $abs in
    "$HOME"/*) abs="~/${abs#"$HOME"/}" ;;
  esac
  printf '%s\n' "$abs" >> "$dir/repos"
}

# With repo paths after the name, the space starts with those repos. The
# ocnus-spaces mod makes a space this way, in one command.
space_new() {
  local name=${1:-} dir path abs other
  local -a repos=()
  valid_name "$name" || die "a space name is lowercase letters, digits and dashes, like: my-space"
  dir=$SPACES/$name
  [ ! -e "$dir" ] || die "space '$name' already exists at $dir"
  [ -f "$TEMPLATE/SPACE.md" ] || die "the space template is missing from $TEMPLATE"
  shift
  # Every repo is checked before anything is made, so that a bad one does not
  # leave a space behind with only some of them.
  for path in "$@"; do
    abs=$(repo_at "$path")
    for other in ${repos[@]+"${repos[@]}"}; do
      [ "$other" != "$abs" ] || die "$abs is listed twice"
      [ "${other##*/}" != "${abs##*/}" ] ||
        die "$other and $abs are both called ${abs##*/}; two repos in a space cannot share a folder name"
    done
    repos+=("$abs")
  done
  mkdir -p "$dir"
  sed "s/__NAME__/$name/" "$TEMPLATE/SPACE.md" > "$dir/SPACE.md"
  : > "$dir/repos"
  for abs in ${repos[@]+"${repos[@]}"}; do store_repo "$dir" "$abs"; done
  sync_links "$dir"
  trust_space "$name"
  say "Made space '$name' at $dir"
  for abs in ${repos[@]+"${repos[@]}"}; do say "  added ${abs##*/}"; done
  say "Next:"
  [ "${#repos[@]}" -gt 0 ] || say "  ocnus space add $name <path to a repo>"
  say "  fill in $dir/SPACE.md"
  say "  ocnus space open $name"
}

space_add() {
  local name=${1:-} path=${2:-} dir abs other
  dir=$(space_dir "$name")
  [ -n "$path" ] || die "which repo? Usage: ocnus space add $name <path>"
  abs=$(repo_at "$path")
  while IFS= read -r other; do
    [ "$other" != "$abs" ] || die "$abs is already in space '$name'"
    [ "${other##*/}" != "${abs##*/}" ] ||
      die "space '$name' already has a repo called ${abs##*/} ($other); two repos in a space cannot share a folder name"
  done < <(space_repos "$dir")
  store_repo "$dir" "$abs"
  sync_links "$dir"
  say "Added ${abs##*/} to space '$name'"
  say "Describe what it owns in $dir/SPACE.md"
}

# Print the id of the open Herdr space that holds a terminal herdr-core labels
# with the space, or fail when there is none. That is the space the app made
# of an agent's herdr.space label, for an agent `task new` or `task start`
# started with the app closed: its folder is where the agent's terminal
# started, which is not the space's folder for a task's agent. The space's
# terminals are listed by hc and found in the tabs of `herdr-app ls`, whose
# output is given. This needs jq.
#   space_of_terminals <space> <what herdr-app ls printed>
space_of_terminals() {
  local name=$1 listed=$2 terms
  command -v jq >/dev/null 2>&1 && [ -n "$listed" ] || return 1
  terms=$(hc_cmd ls --json --label "ocnus.space=$name" 2>/dev/null |
    jq -c '[.terminals[]? | .address | strings]' 2>/dev/null) && [ -n "$terms" ] || return 1
  printf '%s' "$listed" | jq -er --argjson terms "$terms" '
    first(.spaces[]? | select(any(.tabs[]?.terminals[]?.terminal; . as $t | any($terms[]; . == $t)))
      | .id | strings)' 2>/dev/null
}

# Print the id of the open Herdr space whose folder is the one given, or
# nothing when none is open there. `herdr-app ls` prints indented JSON; a
# Herdr space's own "id" and "folder" are indented six columns. Closed ones
# are listed after "recent" in the same shape, so it stops there.
#   herdr_space_at <folder> <what herdr-app ls printed>
herdr_space_at() {
  printf '%s\n' "$2" | awk -v want="$1" '
    /^  "recent"/       { exit }
    /^      "id": /     { id = $2; gsub(/[",]/, "", id) }
    /^      "folder": / { f = $0; sub(/^ *"folder": "/, "", f); sub(/",?$/, "", f)
                          if (f == want) { print id; exit } }' || true
}

# Print the id of the open Herdr space for a space, or nothing when Herdr
# has none open: the one whose folder is the space's, or else the one holding
# the space's agents, which the app took in from herdr-core, so that the
# space does not get a second one.
#   open_herdr_space <space> <folder> <what herdr-app ls printed>
open_herdr_space() {
  local id
  id=$(herdr_space_at "$2" "$3")
  [ -n "$id" ] || id=$(space_of_terminals "$1" "$3") || id=''
  printf '%s\n' "$id"
}

# Show a space in Herdr, making Herdr's space for it if it is not open.
show_space() {
  local name=$1 dir=$2 listed id
  listed=$(herdr_app ls 2>/dev/null) || true
  id=$(open_herdr_space "$name" "$dir" "$listed")
  if [ -n "$id" ]; then
    herdr_app do space.select "{\"id\":\"$id\"}" >/dev/null 2>&1 ||
      die "could not show the space for '$name'. Is Herdr open?"
    say "Showing the space for '$name'"
  else
    herdr_app do space.new "{\"name\":\"$name\",\"folder\":\"$dir\"}" >/dev/null 2>&1 ||
      die "could not make a space for '$name'. Is Herdr open?"
    say "Opened a space for '$name' in $dir"
  fi
}

# Find Herdr's space for a space without showing it, for a tab opened behind
# what Herdr shows, as `task new --no-focus` opens one: the open one, as
# show_space finds it, or else one made with focus false, which keeps the
# space Herdr shows. Its id is left in HERDR_SPACE. `herdr-app do` prints
# the id of the space it made, and when it does not, the space is found by
# its folder. Fails, leaving HERDR_SPACE empty, when Herdr cannot make one.
#   herdr_space_behind <space> <folder>
HERDR_SPACE=''
herdr_space_behind() {
  local name=$1 dir=$2 listed out
  listed=$(herdr_app ls 2>/dev/null) || true
  HERDR_SPACE=$(open_herdr_space "$name" "$dir" "$listed")
  [ -z "$HERDR_SPACE" ] || return 0
  out=$(herdr_app do space.new "{\"name\":\"$(json_str "$name")\",\"folder\":\"$(json_str "$dir")\",\"focus\":false}" 2>/dev/null) ||
    return 1
  HERDR_SPACE=$(json_value space "$out") || HERDR_SPACE=''
  [ -n "$HERDR_SPACE" ] || HERDR_SPACE=$(herdr_space_at "$dir" "$(herdr_app ls 2>/dev/null)")
  [ -n "$HERDR_SPACE" ] || return 1
  say "Opened a space for '$name' in $dir, behind the one Herdr shows"
}

# Showing a space needs the app's window. With it closed, nothing is changed:
# not even the links, which the next open makes again.
space_open() {
  local name=${1:-} dir
  dir=$(space_dir "$name")
  require_herdr
  herdr_running ||
    die "the Herdr app is not open, so there is no window to show space '$name' in. Open Herdr, then run this again."
  sync_links "$dir"
  show_space "$name" "$dir"
}

# The same list for programs: one line of JSON, under the key spaces, each
# space with its folder (as space_dir prints it) and its repos, then under
# the key dashboard, the Dashboard's folder (dashboard_dir, in dashboard.sh),
# which each panel tells the Dashboard by. The folder is given whether or not
# it has been made, so the list still changes nothing. The ocnus-spaces,
# cards and steps mods read this.
space_ls_json() {
  local d repo sep='' rsep
  printf '{"spaces":['
  for d in "$SPACES"/*/; do
    [ -d "$d" ] || continue
    d=${d%/}
    printf '%s{"name":"%s","folder":"%s","repos":[' "$sep" \
      "$(json_str "${d##*/}")" "$(json_str "$(cd -P "$d" && pwd)")"
    rsep=''
    while IFS= read -r repo; do
      printf '%s"%s"' "$rsep" "$(json_str "$repo")"
      rsep=,
    done < <(space_repos "$d")
    printf ']}'
    sep=,
  done
  printf '],"dashboard":{"folder":"%s"}}\n' "$(json_str "$(dashboard_dir)")"
}

NO_SPACES='No spaces yet. Make one with: ocnus space new <name>'

space_ls() {
  local d any=0 repo
  case ${1:-} in
    --json) space_ls_json; return ;;
    '') ;;
    *) die "unknown option for space ls: $1" ;;
  esac
  for d in "$SPACES"/*/; do
    [ -d "$d" ] || continue
    any=1
    d=${d%/}
    say "${d##*/}"
    while IFS= read -r repo; do say "  $repo"; done < <(space_repos "$d")
  done
  [ "$any" = 1 ] || say "$NO_SPACES"
}

# --- every space at once ----------------------------------------------------

# The spaces' names, one a line, in the order `space ls` lists them.
space_names() {
  local d
  for d in "$SPACES"/*/; do
    [ -d "$d" ] || continue
    d=${d%/}
    printf '%s\n' "${d##*/}"
  done
}

# Run a command's code for one space for every space at once, as `task ls
# --all`, `task log --all` and `task asks --all` do: <function> <space>
# [<argument>...], each space in a subshell of its own, as a background job,
# so that the whole takes about as long as the slowest space, and a space
# that stops, as die does, stops its own subshell alone. Once every job has
# ended, EACH_NAMES holds the spaces in the order `space ls` lists them,
# EACH_CODES how each one's job exited, and EACH_DIR a folder that mktemp -d
# made, where <n>.out holds what the nth space's job printed and <n>.err what
# it said on stderr, counting from 0. The folder is removed as ocnus ends.
#   each_space <function> [<argument after the space>...]
EACH_DIR=''
EACH_NAMES=()
EACH_CODES=()
each_space() {
  local fn=$1 name n=0
  local -a pids=()
  shift
  EACH_NAMES=() EACH_CODES=()
  EACH_DIR=$(mktemp -d) || die "could not make a folder to read every space in."
  # shellcheck disable=SC2064
  trap "rm -rf $(sh_quote "$EACH_DIR")" EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM
  while IFS= read -r name; do
    [ -n "$name" ] || continue
    EACH_NAMES[$n]=$name
    ("$fn" "$name" ${@+"$@"}) < /dev/null > "$EACH_DIR/$n.out" 2> "$EACH_DIR/$n.err" &
    pids[$n]=$!
    n=$((n + 1))
  done < <(space_names)
  n=0
  while [ "$n" -lt "${#EACH_NAMES[@]}" ]; do
    if wait "${pids[$n]}"; then EACH_CODES[$n]=0; else EACH_CODES[$n]=$?; fi
    n=$((n + 1))
  done
}

# What the nth space's job said when it failed, without the `ocnus: ` that
# die starts it with: what the one-space command says for that space alone.
# One that failed saying nothing is given how it exited.
#   each_error <n>
each_error() {
  local said
  said=$(cat "$EACH_DIR/$1.err" 2>/dev/null) || said=''
  said=${said#ocnus: }
  [ -n "$said" ] || said="it stopped with exit code ${EACH_CODES[$1]} and did not say why."
  printf '%s' "$said"
}

# Every space's part as one line of JSON, {"spaces":[…]}, in the order
# `space ls` lists them: what the space's job printed, put through the jq
# filter given, which has the space's name as $space, or {"space","error"}
# for a space whose job failed, the error being each_error's, or for one
# that printed what is not JSON, saying so.
#   each_json <jq filter>
each_json() {
  local filter=$1 n=0 part error
  while [ "$n" -lt "${#EACH_NAMES[@]}" ]; do
    error=''
    if [ "${EACH_CODES[$n]}" != 0 ]; then
      error=$(each_error "$n")
    elif ! part=$(jq -ce --arg space "${EACH_NAMES[$n]}" "$filter" "$EACH_DIR/$n.out" 2>/dev/null) ||
      [ -z "$part" ]; then
      error='what it printed was not JSON ocnus can read.'
    fi
    if [ -n "$error" ]; then
      jq -cn --arg space "${EACH_NAMES[$n]}" --arg error "$error" '{space: $space, error: $error}'
    else
      printf '%s\n' "$part"
    fi
    n=$((n + 1))
  done | jq -cs '{spaces: .}'
}

# Print every space's part of a plain list, in the order `space ls` lists
# them, with a blank line between two: what the space's job printed, as it
# printed it, or for a space whose job failed, a line that names the space
# with what it said (each_error), after the words given, as in: Could not
# list the cards in 'demo': <what it said>. A space whose job printed nothing
# is left out. EACH_LISTED is how many spaces printed something, and
# EACH_FAILED how many failed.
#   each_plain <the words before the name of a space that failed>
EACH_LISTED=0
EACH_FAILED=0
each_plain() {
  local lead=$1 n=0 text
  EACH_LISTED=0 EACH_FAILED=0
  while [ "$n" -lt "${#EACH_NAMES[@]}" ]; do
    if [ "${EACH_CODES[$n]}" != 0 ]; then
      text="$lead '${EACH_NAMES[$n]}': $(each_error "$n")"
      EACH_FAILED=$((EACH_FAILED + 1))
    else
      text=$(cat "$EACH_DIR/$n.out" 2>/dev/null) || text=''
      [ -z "$text" ] || EACH_LISTED=$((EACH_LISTED + 1))
    fi
    if [ -n "$text" ]; then
      [ "$((EACH_LISTED + EACH_FAILED))" -le 1 ] || printf '\n'
      printf '%s\n' "$text"
    fi
    n=$((n + 1))
  done
}

# The line that ends a plain list of every space when no space listed
# anything: the words given, then "in any space.", or "in any other space."
# when a space could not be read.
#   each_none <words>
each_none() {
  if [ "$EACH_FAILED" = 0 ]; then say "$1 in any space."; else say "$1 in any other space."; fi
}

# A team's key is what its cards' IDs start with: ABC for ABC-122.
TEAM_RE='^[A-Za-z][A-Za-z0-9]*$'

# Print a space's Linear teams, one key per line in upper case, each once,
# or nothing when it has none. The file is the human's to edit, so a # starts
# a comment anywhere on a line, and white space and blank lines are skipped.
# A line that is still not a team key stops it, naming the line, before
# anything is printed: a typo here would otherwise read as a team Linear does
# not have.
space_teams() {
  local dir=$1 line n=0 keys=''
  [ -f "$dir/teams" ] || return 0
  # Not read, it would pass for a space with no team.
  [ -r "$dir/teams" ] || die "cannot read $dir/teams. Check its owner and permissions, then run this again."
  while IFS= read -r line || [ -n "$line" ]; do
    n=$((n + 1))
    # The mark some editors put at the start of a file.
    line=${line#$'\357\273\277'}
    line=${line%%#*}
    line=${line#"${line%%[![:space:]]*}"}
    line=${line%"${line##*[![:space:]]}"}
    [ -n "$line" ] || continue
    [[ $line =~ $TEAM_RE ]] ||
      die "line $n of $dir/teams is '$line', which is not a Linear team key. A team's key is what its cards' IDs start with: ABC for ABC-122."
    keys+=$line$'\n'
  done < "$dir/teams"
  [ -n "$keys" ] || return 0
  printf '%s' "$keys" | tr '[:lower:]' '[:upper:]' | awk '!seen[$0]++'
}

# Set the Linear teams whose cards are a space's, or print them when no key
# is given. `task ls` lists those teams' cards. A space can name several
# teams, and several spaces can name the same team. The keys given replace
# the ones there. They are not checked with Linear here, so teams can be set
# with no network and before a Linear key is saved.
space_team() {
  local name=${1:-} dir key keys='' teams
  dir=$(space_dir "$name")
  shift
  if [ "$#" -eq 0 ]; then
    teams=$(space_teams "$dir") || exit 1
    [ -n "$teams" ] ||
      die "space '$name' has no Linear team. Set it with: ocnus space team $name <team key>, like: ocnus space team $name ABC"
    say "$teams"
    return
  fi
  # Every key is checked before the file is written, so a bad one does not
  # leave the space with only some of its teams.
  for key in "$@"; do
    [[ $key =~ $TEAM_RE ]] ||
      die "'$key' is not a Linear team key. A team's key is what its cards' IDs start with: ABC for ABC-122."
    key=$(printf '%s' "$key" | tr '[:lower:]' '[:upper:]')
    case $'\n'$keys in *$'\n'"$key"$'\n'*) continue ;; esac
    keys+=$key$'\n'
  done
  printf '%s' "$keys" > "$dir/teams"
  say "Space '$name' lists the cards of: $(printf '%s' "$keys" | tr '\n' ' ' | sed 's/ $//')"
}

# Print what is wrong with each space; return how many problems there are.
check_spaces() {
  local d repo problems=0 bad
  for d in "$SPACES"/*/; do
    [ -d "$d" ] || continue
    d=${d%/}
    bad=0
    if [ ! -f "$d/SPACE.md" ]; then
      say "  problem    ${d##*/}: SPACE.md is missing"; bad=$((bad + 1))
    elif grep -qF -- "$TEMPLATE_MARK" "$d/SPACE.md"; then
      say "  problem    ${d##*/}: SPACE.md is still the template; fill it in and delete its first line"; bad=$((bad + 1))
    fi
    while IFS= read -r repo; do
      is_repo "$repo" || { say "  problem    ${d##*/}: $repo is missing or is not a git repo"; bad=$((bad + 1)); }
    done < <(space_repos "$d")
    [ "$bad" -gt 0 ] || say "  ok         ${d##*/}"
    # Notes say what a repo does not provide. They are not problems: a task
    # in the space still starts, only without that step.
    if have_just; then
      while IFS= read -r repo; do
        is_repo "$repo" || continue
        case $(recipe_state "$repo" setup) in
          no-justfile) say "  note       ${d##*/}: ${repo##*/} has no justfile, so tasks start without setup" ;;
          no-recipe) say "  note       ${d##*/}: ${repo##*/}'s justfile has no setup recipe" ;;
          unreadable) say "  note       ${d##*/}: ${repo##*/}'s justfile could not be read by just" ;;
        esac
      done < <(space_repos "$d")
    fi
    problems=$((problems + bad))
  done
  return "$problems"
}

cmd_space() {
  case ${1:-} in
    new) shift; space_new "$@" ;;
    add) shift; space_add "$@" ;;
    open) shift; space_open "$@" ;;
    ls | list) shift; space_ls "$@" ;;
    team) shift; space_team "$@" ;;
    automerge) shift; space_automerge "$@" ;;
    retry) shift; space_retry "$@" ;;
    *) die "usage: ocnus space new|add|open|ls|team|automerge|retry (see: ocnus help)" ;;
  esac
}
