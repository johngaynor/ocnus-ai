# Tests for spaces. Sourced by test/run.sh.

# A folder that looks like a clone, under the throwaway HOME.
make_repo() { mkdir -p "$1/.git"; }

case_space_new_creates_from_template() {
  "$E" space new demo >/dev/null || fail "new exited non-zero"
  grep -q '^# demo$' "$P/demo/SPACE.md" || fail "name not put in the doc title"
  grep -qF '<!-- ocnus:template -->' "$P/demo/SPACE.md" || fail "template marker missing"
  [ -f "$P/demo/repos" ] && [ ! -s "$P/demo/repos" ] || fail "repos file not created empty"
  is_link_to "$P/demo/CLAUDE.md" SPACE.md || fail "CLAUDE.md not linked to the doc"
  is_link_to "$P/demo/AGENTS.md" SPACE.md || fail "AGENTS.md not linked to the doc"
  [ -f "$P/demo/CLAUDE.md" ] || fail "the CLAUDE.md link does not resolve"
  [ ! -e "$P/demo/PROJECT.md" ] || fail "made a PROJECT.md too"
  [ ! -e "$HOME/.config/ocnus/projects" ] || fail "made a projects folder"
}

# Spaces are only ever in spaces/. A projects/ folder, each space in it with
# a PROJECT.md, holds no spaces even on a machine with no spaces/: space ls
# lists none of them, space new makes its space in spaces/, and projects/ is
# left as it was.
case_a_projects_folder_holds_no_spaces() {
  local old=$HOME/.config/ocnus/projects before after out
  mkdir -p "$old/demo/links"
  printf '# demo\n' > "$old/demo/PROJECT.md"
  : > "$old/demo/repos"
  ln -s PROJECT.md "$old/demo/CLAUDE.md"
  ln -s PROJECT.md "$old/demo/AGENTS.md"
  before=$(cd "$old" && ls -lAR && cat demo/PROJECT.md)
  [ ! -e "$P" ] || fail "the case started with a spaces folder"
  out=$("$E" space ls --json) || fail "space ls --json exited non-zero"
  case $out in
    '{"spaces":[],'*) ;;
    *) fail "space ls --json listed a space in projects/: $out" ;;
  esac
  "$E" space new other >/dev/null || fail "space new exited non-zero"
  grep -q '^# other$' "$P/other/SPACE.md" || fail "space new made no SPACE.md in spaces/"
  is_link_to "$P/other/CLAUDE.md" SPACE.md || fail "CLAUDE.md not linked to SPACE.md"
  is_link_to "$P/other/AGENTS.md" SPACE.md || fail "AGENTS.md not linked to SPACE.md"
  [ ! -e "$P/other/PROJECT.md" ] || fail "space new made a PROJECT.md"
  after=$(cd "$old" && ls -lAR && cat demo/PROJECT.md)
  [ "$after" = "$before" ] || fail "projects/ changed:"$'\n'"$before"$'\n'"---"$'\n'"$after"
}

case_space_new_refuses_existing() {
  "$E" space new demo >/dev/null
  echo mine > "$P/demo/SPACE.md"
  "$E" space new demo >/dev/null 2>&1 && fail "second new exited zero"
  [ "$(cat "$P/demo/SPACE.md")" = mine ] || fail "existing space was overwritten"
}

case_space_new_refuses_bad_name() {
  for n in Bad_Name ../up "two words" ""; do
    "$E" space new "$n" >/dev/null 2>&1 && fail "accepted the name '$n'"
  done
  [ ! -e "$HOME/.config/ocnus/up" ] || fail "wrote outside the spaces folder"
}

# What the Ocnus spaces panel runs: the space and its repos in one command.
case_space_new_takes_repos() {
  make_repo "$HOME/code/api"; make_repo "$HOME/my code/web app"; make_repo "$TMP/elsewhere/tools"
  out=$(cd "$HOME/code" && "$E" space new demo api "$HOME/my code/web app" "$TMP/elsewhere/tools") ||
    fail "new with repos exited non-zero"
  want=$(printf '%s\n' '~/code/api' '~/my code/web app' "$TMP/elsewhere/tools")
  [ "$(cat "$P/demo/repos")" = "$want" ] || fail "repos file is: $(cat "$P/demo/repos")"
  is_link_to "$P/demo/links/api" "$HOME/code/api" || fail "relative path not linked"
  is_link_to "$P/demo/links/web app" "$HOME/my code/web app" || fail "path with spaces not linked"
  is_link_to "$P/demo/links/tools" "$TMP/elsewhere/tools" || fail "repo outside the home folder not linked"
  grep -q '^# demo$' "$P/demo/SPACE.md" || fail "doc not made from the template"
  case $out in *"ocnus space add"*) fail "told to add a repo when it has some: $out" ;; esac
  case $out in *"ocnus space open demo"*) ;; *) fail "no hint to open it: $out" ;; esac
}

# A dialog that failed must leave nothing to clean up before the next try.
case_space_new_makes_nothing_when_a_repo_is_bad() {
  make_repo "$HOME/code/api"; make_repo "$HOME/other/api"; mkdir -p "$HOME/code/plain"
  out=$("$E" space new demo "$HOME/code/api" "$HOME/code/plain" 2>&1) && fail "took a folder that is not a repo"
  case $out in *"code/plain is not a git repo"*) ;; *) fail "did not say which folder: $out" ;; esac
  "$E" space new demo "$HOME/code/api" "$HOME/code/nowhere" >/dev/null 2>&1 && fail "took a folder that does not exist"
  out=$("$E" space new demo "$HOME/code/api" "$HOME/code/api" 2>&1) && fail "took the same repo twice"
  case $out in *"twice"*) ;; *) fail "did not say it was given twice: $out" ;; esac
  out=$("$E" space new demo "$HOME/code/api" "$HOME/other/api" 2>&1) && fail "took two repos with the same folder name"
  case $out in *"cannot share a folder name"*) ;; *) fail "did not explain the clash: $out" ;; esac
  [ ! -e "$P/demo" ] || fail "left a space behind"
  "$E" space new demo "$HOME/code/api" >/dev/null || fail "could not make it after the failures"
}

# --- space new: the folder is trusted by Claude Code ------------------------

case_space_new_trusts_its_folder() {
  claude_state '{"numStartups":3,"cost":0.1234,"at":1764259200123,"name":"café","projects":{"/other":{"allowedTools":["x"],"hasTrustDialogAccepted":false}}}'
  local out
  out=$("$E" space new demo) || fail "new exited non-zero"
  is_trusted "$P/demo" || fail "the space's folder is not trusted: $(cat "$HOME/.claude.json")"
  jq -e '.numStartups == 3 and .cost == 0.1234 and .at == 1764259200123 and .name == "café"
    and .projects["/other"].allowedTools == ["x"] and .projects["/other"].hasTrustDialogAccepted == false' \
    "$HOME/.claude.json" >/dev/null || fail "the rest of the file changed: $(cat "$HOME/.claude.json")"
  case $(ls -l "$HOME/.claude.json") in -rw-------*) ;; *) fail "permissions changed: $(ls -l "$HOME/.claude.json")" ;; esac
  case $'\n'$out in *$'\n'"  trusted   $P/demo "*) ;; *) fail "did not say the folder is trusted: $out" ;; esac
  no_trust_litter
}

case_space_new_without_claude_state_writes_none() {
  local out
  out=$("$E" space new demo) || fail "new exited non-zero"
  [ -f "$P/demo/SPACE.md" ] || fail "the space was not made"
  [ ! -e "$HOME/.claude.json" ] || fail "made a state file for Claude Code"
  case $out in *"  note      "*"there is no $HOME/.claude.json yet"*) ;; *) fail "did not say why the folder is not trusted: $out" ;; esac
  no_trust_litter
}

case_space_new_without_jq_leaves_claude_state() {
  claude_state
  cp "$HOME/.claude.json" "$TMP/before"
  hide_cmd jq
  local out
  out=$("$E" space new demo) || fail "new exited non-zero"
  [ -f "$P/demo/SPACE.md" ] || fail "the space was not made"
  cmp -s "$HOME/.claude.json" "$TMP/before" || fail "the state file changed"
  # "may ask": without jq there is no telling whether the folder is trusted already.
  case $out in
    *"Claude Code may ask to trust $P/demo: jq is not installed"*) ;;
    *) fail "did not say jq is missing: $out" ;;
  esac
  no_trust_litter
}

# An rm that cannot remove the temp file, as when the state file is immutable
# and so is every copy of it.
case_space_new_survives_a_temp_file_it_cannot_remove() {
  claude_state
  stand_in "$TMP/bin/rm" <<'EOF'
#!/usr/bin/env bash
for a in "$@"; do
  case $a in *.claude.json.ocnus.*) echo "rm: $a: Operation not permitted" >&2; exit 1 ;; esac
done
exec /bin/rm "$@"
EOF
  local out
  out=$("$E" space new demo 2>&1) || fail "new exited non-zero: $out"
  case $out in *"Made space 'demo'"*) ;; *) fail "the space was not reported made: $out" ;; esac
  case $out in *"Operation not permitted"*) fail "showed a raw error: $out" ;; esac
  is_trusted "$P/demo" || fail "the folder is not trusted"
  [ ! -e "$HOME/.claude.json.lock" ] || fail "left the lock behind"
}

# A sleep that fails, as one that does not take a fraction of a second would.
case_space_new_survives_a_sleep_that_fails() {
  claude_state
  mkdir "$HOME/.claude.json.lock"
  stub sleep 1
  local out
  out=$("$E" space new demo 2>&1) || fail "new exited non-zero: $out"
  case $out in *"is in use"*"Made space 'demo'"*) ;; *) fail "did not carry on past the wait: $out" ;; esac
}

# Reading through a link is harmless, so a linked file that already trusts the
# folder is nothing to speak of.
case_space_new_is_quiet_when_a_linked_claude_state_trusts_it() {
  printf '{"projects":{"%s":{"hasTrustDialogAccepted":true}}}\n' "$P/demo" > "$TMP/real.json"
  ln -s "$TMP/real.json" "$HOME/.claude.json"
  local out
  out=$("$E" space new demo) || fail "new exited non-zero"
  case $out in
    # The words of the two trust lines, not any note: another part of the CLI
    # may have a note of its own to print.
    *"Claude Code may ask to trust"* | *"Claude Code will not ask to trust"*)
      fail "spoke of trust for a folder that is trusted already: $out" ;;
  esac
  [ -L "$HOME/.claude.json" ] || fail "the link was replaced"
}

# Not JSON, empty (jq prints nothing for it and exits zero), JSON that is not
# the object Claude Code keeps, and two values where there should be one.
case_space_new_leaves_broken_claude_state() {
  local name text out
  for name in a b c d e; do
    case $name in
      a) text='{broken' ;; b) text='' ;; c) text='[]' ;; d) text='null' ;;
      e) text='{"a":1} {"b":2}' ;;
    esac
    printf '%s' "$text" > "$HOME/.claude.json"
    cp "$HOME/.claude.json" "$TMP/before"
    out=$("$E" space new "$name") || fail "new exited non-zero with the state file '$text'"
    [ -f "$P/$name/SPACE.md" ] || fail "the space was not made with the state file '$text'"
    cmp -s "$HOME/.claude.json" "$TMP/before" || fail "the state file '$text' changed: $(cat "$HOME/.claude.json")"
    case $out in *"could not be updated"*) ;; *) fail "did not say the state file '$text' was left alone: $out" ;; esac
    no_trust_litter
  done
}

# jq 1.6, which Debian 12 and Ubuntu 22.04 ship, exits zero for an empty file
# even when it is asked to judge its answer. The stand-in (old_jq, in
# helpers/tools.sh) does the same.
case_space_new_is_not_fooled_by_an_old_jq() {
  local out
  old_jq
  : > "$HOME/.claude.json"
  out=$("$E" space new demo) || fail "new exited non-zero"
  [ ! -s "$HOME/.claude.json" ] || fail "the empty state file changed: $(cat "$HOME/.claude.json")"
  case $out in
    *"could not be updated"*) ;;
    *) fail "took an empty state file for one that trusts the folder: $out" ;;
  esac
  no_trust_litter
}

case_space_new_leaves_linked_claude_state() {
  echo '{}' > "$TMP/real.json"
  ln -s "$TMP/real.json" "$HOME/.claude.json"
  local out
  out=$("$E" space new demo) || fail "new exited non-zero"
  [ -L "$HOME/.claude.json" ] || fail "the link was replaced"
  [ "$(cat "$TMP/real.json")" = '{}' ] || fail "the linked file changed"
  case $out in *"is a link"*) ;; *) fail "did not say the state file is a link: $out" ;; esac
  no_trust_litter
}

# Claude Code holds a lock, a folder beside the file, while it writes.
case_space_new_leaves_claude_state_in_use() {
  claude_state
  cp "$HOME/.claude.json" "$TMP/before"
  mkdir "$HOME/.claude.json.lock"
  local out
  out=$("$E" space new demo) || fail "new exited non-zero"
  [ -f "$P/demo/SPACE.md" ] || fail "the space was not made"
  cmp -s "$HOME/.claude.json" "$TMP/before" || fail "the state file changed while another program held it"
  [ -d "$HOME/.claude.json.lock" ] || fail "removed a lock it did not make"
  case $out in *"is in use"*) ;; *) fail "did not say the state file is in use: $out" ;; esac
  set -- "$HOME"/.claude.json.ocnus.*
  [ ! -e "$1" ] || fail "left a temp file behind: $1"
}

case_space_new_trust_honors_claude_config_dir() {
  export CLAUDE_CONFIG_DIR=$TMP/cc
  mkdir "$CLAUDE_CONFIG_DIR"
  echo '{}' > "$CLAUDE_CONFIG_DIR/.claude.json"
  echo '{}' > "$HOME/.claude.json"
  "$E" space new demo >/dev/null || fail "new exited non-zero"
  is_trusted "$P/demo" "$CLAUDE_CONFIG_DIR/.claude.json" || fail "did not use CLAUDE_CONFIG_DIR"
  [ "$(cat "$HOME/.claude.json")" = '{}' ] || fail "wrote to the file in HOME too"
  no_trust_litter "$CLAUDE_CONFIG_DIR"
}

case_space_new_trusts_a_path_with_quotes() {
  claude_state
  export OCNUS_HOME="$TMP/it's a \"home\""
  "$E" space new demo >/dev/null || fail "new exited non-zero"
  is_trusted "$OCNUS_HOME/spaces/demo" || fail "wrong key for a path with quotes: $(cat "$HOME/.claude.json")"
  no_trust_litter
}

# Claude Code looks a folder up by its real path, and /tmp on macOS is a link.
case_space_new_trusts_the_real_path() {
  claude_state
  mkdir "$TMP/real"
  ln -s "$TMP/real" "$TMP/link"
  export OCNUS_HOME=$TMP/link
  "$E" space new demo >/dev/null || fail "new exited non-zero"
  is_trusted "$TMP/real/spaces/demo" || fail "the real path is not trusted: $(cat "$HOME/.claude.json")"
  is_trusted "$TMP/link/spaces/demo" && fail "the path through the link was written as a key"
  no_trust_litter
}

# --- the space a case is given ------------------------------------------------

# The cases' own spaces are made by space_made, space_repo_made and
# space_team_made (test/helpers/space.sh), not by starting the CLI. Each way
# makes the space demo in a home of its own: with no repo and no Claude Code
# state file, then with a repo given to space new, a repo in the home and
# one outside it added after, three team keys of which two are one, and a
# state file. Both homes then hold the same files, with the same modes and
# the same contents, and the same links to the same targets, with each
# home's paths swapped for a word.
case_space_made_matches_the_commands() {
  local row way home out real=$HOME
  for row in bare repos; do
    for way in commands helpers; do
      home=$TMP/$row-$way out=$TMP/$row-$way-out
      mkdir -p "$home/Dev/api/.git" "$home/Dev/web/.git" "$out/lib/.git"
      export HOME=$home
      if [ "$row" = bare ]; then
        if [ "$way" = commands ]; then
          "$E" space new demo >/dev/null || fail "space new exited non-zero"
        else
          space_made demo
        fi
      else
        echo '{"projects":{"/elsewhere":{"hasTrustDialogAccepted":true}}}' > "$home/.claude.json"
        if [ "$way" = commands ]; then
          "$E" space new demo "$home/Dev/api" >/dev/null || fail "space new with a repo exited non-zero"
          "$E" space add demo "$home/Dev/web" >/dev/null || fail "space add exited non-zero"
          "$E" space add demo "$out/lib" >/dev/null || fail "space add of a repo outside the home exited non-zero"
          "$E" space team demo abc Def ABC >/dev/null || fail "space team exited non-zero"
        else
          space_made demo "$home/Dev/api"
          space_repo_made demo "$home/Dev/web" "$out/lib"
          space_team_made demo abc Def ABC
        fi
      fi
      space_listing "$home" "$out" > "$TMP/$row-$way.list"
    done
    export HOME=$real
    [ -s "$TMP/$row-commands.list" ] || fail "with $row, the commands' space listed nothing"
    cmp -s "$TMP/$row-commands.list" "$TMP/$row-helpers.list" ||
      fail "with $row, the helpers made another space than the commands:"$'\n'"$(diff "$TMP/$row-commands.list" "$TMP/$row-helpers.list")"
  done
  grep -q '^teams ' "$TMP/repos-commands.list" || fail "the commands' space has no teams file: $(cat "$TMP/repos-commands.list")"
  grep -qF 'HOME/.config/ocnus/spaces/demo' "$TMP/repos-commands.list" || fail "the commands' space was not trusted: $(cat "$TMP/repos-commands.list")"
}
# Each path in the space demo in the home $1, as the line of its kind: a
# folder, a link and its target, or a file and its mode, then its text; then
# Claude Code's state file, with its mode, its keys sorted, or none. The home
# reads HOME, and the folder $2, for a repo outside it, OUT.
space_listing() {
  local f state=$1/.claude.json
  {
    (cd "$1/.config/ocnus/spaces/demo" && find . | LC_ALL=C sort | while IFS= read -r f; do
      if [ -L "$f" ]; then printf '%s -> %s\n' "${f#./}" "$(readlink "$f")"
      elif [ -d "$f" ]; then printf '%s/\n' "${f#./}"
      else printf '%s %s\n' "${f#./}" "$(ls -l "$f" | cut -c1-10)"; cat "$f"
      fi
    done)
    if [ -e "$state" ]; then printf 'state %s\n' "$(ls -l "$state" | cut -c1-10)"; jq -S . "$state"; else echo 'no state'; fi
  } | OUT=$2 HOMEDIR=$1 perl -pe 's/\Q$ENV{OUT}\E/OUT/g; s/\Q$ENV{HOMEDIR}\E/HOME/g'
}

case_space_ls_lists() {
  out=$("$E" space ls) || fail "ls exited non-zero with no spaces"
  case $out in *"No spaces yet"*) ;; *) fail "no hint when empty: $out" ;; esac
  make_repo "$HOME/code/api"
  space_made demo; space_repo_made demo "$HOME/code/api"
  out=$("$E" space ls)
  case $out in *demo*"$HOME/code/api"*) ;; *) fail "ls did not list the space and repo: $out" ;; esac
}

# What the Ocnus spaces panel reads: one line of JSON, each space with
# its folder, under the key spaces, and after them the Dashboard's folder,
# under the key dashboard, which is there before the folder is made.
case_space_ls_json_lists() {
  out=$("$E" space ls --json) || fail "ls --json exited non-zero with no spaces"
  dash=$(printf ',"dashboard":{"folder":"%s/.config/ocnus/dashboard"}' "$HOME")
  [ "$out" = "{\"spaces\":[]$dash}" ] || fail "empty listing is: $out"
  make_repo "$HOME/code/api"; make_repo "$HOME/code/we\"b"; make_repo "$HOME/code/back\\slash"
  space_made demo
  space_repo_made demo "$HOME/code/api"
  space_repo_made demo "$HOME/code/we\"b"
  space_repo_made demo "$HOME/code/back\\slash"
  space_made alpha
  rm "$P/alpha/repos"
  out=$("$E" space ls --json) || fail "ls --json exited non-zero"
  want=$(printf '{"spaces":[{"name":"alpha","folder":"%s/alpha","repos":[]},{"name":"demo","folder":"%s/demo","repos":["%s/code/api","%s/code/we\\"b","%s/code/back\\\\slash"]}]%s}' "$P" "$P" "$HOME" "$HOME" "$HOME" "$dash")
  [ "$out" = "$want" ] || fail "listing is: $out"
  "$E" space ls --bogus >/dev/null 2>&1 && fail "accepted an unknown option"
}

# The Ocnus spaces panel asks for this list every 15 seconds, so names
# and paths that need no escaping must not each start helper programs.
case_space_ls_json_starts_no_helpers_for_plain_paths() {
  make_repo "$HOME/code/api"
  space_made demo; space_repo_made demo "$HOME/code/api"
  printf '#!/bin/sh\necho x >> "%s"\nexec /usr/bin/awk "$@"\n' "$TMP/awk-calls.log" | stand_in "$TMP/bin/awk"
  out=$("$E" space ls --json) || fail "ls --json exited non-zero"
  [ "$out" = "{\"spaces\":[{\"name\":\"demo\",\"folder\":\"$P/demo\",\"repos\":[\"$HOME/code/api\"]}],\"dashboard\":{\"folder\":\"$HOME/.config/ocnus/dashboard\"}}" ] || fail "listing is: $out"
  [ ! -e "$TMP/awk-calls.log" ] ||
    fail "started a helper $(grep -c x "$TMP/awk-calls.log") times for strings that need no escaping"
}

case_space_add_links_repo() {
  make_repo "$HOME/code/api"
  "$E" space new demo >/dev/null
  "$E" space add demo "$HOME/code/api" >/dev/null || fail "add exited non-zero"
  [ "$(cat "$P/demo/repos")" = '~/code/api' ] || fail "repos file is: $(cat "$P/demo/repos")"
  is_link_to "$P/demo/links/api" "$HOME/code/api" || fail "repo not linked"
}

case_space_add_refuses_non_repo() {
  mkdir -p "$HOME/code/plain"
  "$E" space new demo >/dev/null
  "$E" space add demo "$HOME/code/plain" >/dev/null 2>&1 && fail "added a folder that is not a repo"
  "$E" space add demo "$HOME/code/nowhere" >/dev/null 2>&1 && fail "added a folder that does not exist"
  [ ! -s "$P/demo/repos" ] || fail "repos file was written"
}

case_space_add_refuses_duplicates() {
  make_repo "$HOME/code/api"; make_repo "$HOME/other/api"
  "$E" space new demo >/dev/null
  "$E" space add demo "$HOME/code/api" >/dev/null
  "$E" space add demo "$HOME/code/api" >/dev/null 2>&1 && fail "added the same repo twice"
  "$E" space add demo "$HOME/other/api" >/dev/null 2>&1 && fail "added a second repo with the same folder name"
  [ "$(wc -l < "$P/demo/repos" | tr -d ' ')" = 1 ] || fail "repos file has extra lines"
}

case_space_add_unknown_space() {
  make_repo "$HOME/code/api"
  out=$("$E" space add nope "$HOME/code/api" 2>&1) && fail "add to an unknown space exited zero"
  case $out in *"ocnus space new nope"*) ;; *) fail "no hint to make it: $out" ;; esac
  [ ! -e "$P/nope" ] || fail "created the space"
}

case_a_repo_can_be_in_two_spaces() {
  make_repo "$HOME/code/api"
  "$E" space new one >/dev/null; "$E" space new two >/dev/null
  "$E" space add one "$HOME/code/api" >/dev/null || fail "first add failed"
  "$E" space add two "$HOME/code/api" >/dev/null || fail "second add failed"
  is_link_to "$P/one/links/api" "$HOME/code/api" && is_link_to "$P/two/links/api" "$HOME/code/api" || fail "not linked in both"
}

case_stale_link_removed_real_file_kept() {
  make_repo "$HOME/code/api"; make_repo "$HOME/code/web"
  space_made demo
  space_repo_made demo "$HOME/code/api"
  space_repo_made demo "$HOME/code/web"
  echo '~/code/web' > "$P/demo/repos"
  echo mine > "$P/demo/links/notes.txt"
  rm "$P/demo/links/web"; mkdir "$P/demo/links/web"
  out=$("$E" space open demo) || fail "open exited non-zero"
  [ ! -L "$P/demo/links/api" ] || fail "stale link left behind"
  [ -d "$HOME/code/api/.git" ] || fail "the repo itself was touched"
  [ "$(cat "$P/demo/links/notes.txt")" = mine ] || fail "a real file in links/ was removed"
  [ -d "$P/demo/links/web" ] && [ ! -L "$P/demo/links/web" ] || fail "a real folder was replaced"
  case $out in *"a real file is in the way"*) ;; *) fail "no warning about the real folder" ;; esac
}

case_space_open_makes_space() {
  stub_core
  make_repo "$HOME/code/api"
  space_made demo; space_repo_made demo "$HOME/code/api"
  "$E" space open demo >/dev/null || fail "open exited non-zero"
  grep -qF "do space.new {\"name\":\"demo\",\"folder\":\"$P/demo\"}" "$TMP/herdr-calls.log" || fail "did not make the space: $(cat "$TMP/herdr-calls.log")"
}

case_space_open_selects_existing() {
  stub_core
  space_made demo
  cat > "$TMP/herdr-ls.json" <<EOF
{
  "spaces": [
    {
      "id": "spcother",
      "name": "demo",
      "folder": "$HOME/somewhere/else",
      "tabs": [
        {
          "id": "tb1",
          "name": "1"
        }
      ]
    },
    {
      "id": "spcmine",
      "name": "renamed",
      "folder": "$P/demo",
      "tabs": [
        {
          "id": "tb2",
          "name": "1"
        }
      ]
    }
  ],
  "recent": []
}
EOF
  "$E" space open demo >/dev/null || fail "open exited non-zero"
  grep -qF 'do space.select {"id":"spcmine"}' "$TMP/herdr-calls.log" || fail "did not select the open space: $(cat "$TMP/herdr-calls.log")"
  grep -q 'space.new' "$TMP/herdr-calls.log" && fail "made a second space"
}

# A closed space is still listed under "recent"; it must not be mistaken for an open one.
case_space_open_ignores_closed_spaces() {
  stub_core
  space_made demo
  cat > "$TMP/herdr-ls.json" <<EOF
{
  "spaces": [
    {
      "id": "spcother",
      "name": "other",
      "folder": "$HOME/somewhere/else",
      "tabs": []
    }
  ],
  "recent": [
    {
      "name": "demo",
      "folder": "$P/demo"
    }
  ]
}
EOF
  "$E" space open demo >/dev/null || fail "open exited non-zero"
  grep -q 'space.select' "$TMP/herdr-calls.log" && fail "selected another space for a closed space"
  grep -q 'space.new' "$TMP/herdr-calls.log" || fail "did not make a new space"
}

# An agent `task start` started with the app closed is in the Herdr space the
# app made of its herdr.space label, whose folder is the agent's worktree,
# not the space's. space open finds that space by the terminal herdr-core
# labels with the space, and shows it rather than making a second one. A
# space holding another ocnus space's terminal is passed over.
case_space_open_finds_the_space_by_its_terminals() {
  stub_core
  space_made demo
  jq -n --arg wt "$P/demo/tasks/abc-122-fix-it/api" --arg else "$HOME/somewhere/else" '{
    spaces: [
      {id: "spcothers", name: "other", folder: $else, tabs: [{id: "tb1", name: "1", terminals: [{terminal: "t4"}]}]},
      {id: "spcagents", name: "api", folder: $wt, tabs: [
        {id: "tb2", name: "1", terminals: [{terminal: "t3"}]},
        {id: "tb3", name: "2", terminals: [{terminal: "t5"}]}]}],
    recent: [{name: "demo", folder: $else}]}' > "$TMP/herdr-ls.json"
  jq -n '{terminals: [
    {address: "t3", state: "live", labels: {}},
    {address: "t4", state: "live", labels: {"ocnus.space": "other", "ocnus.tab": "abc-122-fix-it"}},
    {address: "t5", state: "live", labels: {"ocnus.space": "demo", "ocnus.card": "ABC-122", "ocnus.tab": "abc-122-fix-it"}}]}' \
    > "$TMP/hc-ls.json"
  out=$("$E" space open demo 2>&1) || fail "open exited non-zero: $out"
  grep -qF 'do space.select {"id":"spcagents"}' "$TMP/herdr-calls.log" ||
    fail "did not select the space holding the space's terminal: $(cat "$TMP/herdr-calls.log")"
  grep -q 'space.new' "$TMP/herdr-calls.log" && fail "made a second space"
  grep -qF 'ls --json --label ocnus.space=demo' "$TMP/hc-calls.log" ||
    fail "did not ask herdr-core for the space's terminals: $(hc_calls)"
  case $out in *"Showing the space for 'demo'"*) ;; *) fail "did not say it showed the space: $out" ;; esac
}

# With the app closed there is no window to show a space in, so space open
# says to open Herdr and changes nothing: no link is made again, and Herdr is
# asked nothing but whether it is open.
case_space_open_needs_the_app() {
  stub_core
  make_repo "$HOME/code/api"
  space_made demo; space_repo_made demo "$HOME/code/api"
  rm "$P/demo/CLAUDE.md" "$P/demo/AGENTS.md" "$P/demo/links/api"
  touch "$TMP/herdr-closed"
  rm -f "$TMP/herdr-calls.log"
  out=$("$E" space open demo 2>&1); code=$?
  [ "$code" = 1 ] || fail "open exited $code with the app closed, not 1: $out"
  case $out in *"Herdr app is not open"*"Open Herdr, then run this again"*) ;; *) fail "did not say to open Herdr: $out" ;; esac
  ! grep -q '^do ' "$TMP/herdr-calls.log" 2>/dev/null || fail "asked Herdr to do something: $(cat "$TMP/herdr-calls.log")"
  [ ! -e "$P/demo/CLAUDE.md" ] && [ ! -L "$P/demo/CLAUDE.md" ] || fail "made CLAUDE.md again"
  [ ! -e "$P/demo/AGENTS.md" ] && [ ! -L "$P/demo/AGENTS.md" ] || fail "made AGENTS.md again"
  [ ! -L "$P/demo/links/api" ] || fail "made the repo's link again"
}

case_space_open_warns_missing_repo() {
  stub_core
  make_repo "$HOME/code/api"
  space_made demo; space_repo_made demo "$HOME/code/api"
  rm -rf "$HOME/code/api"
  out=$("$E" space open demo) || fail "open exited non-zero with a missing repo"
  case $out in *"missing or is not a git repo"*) ;; *) fail "no warning: $out" ;; esac
}

case_space_open_unknown_space() {
  stub_core
  "$E" space open nope >/dev/null 2>&1 && fail "open of an unknown space exited zero"
  [ ! -e "$TMP/herdr-calls.log" ] || fail "called Herdr for an unknown space"
}

# --- the Dashboard ----------------------------------------------------------

# `ocnus dashboard` shows the Dashboard: a Herdr space of its own, named
# Dashboard, in a folder ocnus makes beside the spaces folder and tells
# Claude Code to trust. With no Herdr space at that folder, it makes one. The
# folder is no space: `space ls` does not list it, and `space ls --json`
# gives it under a key of its own, dashboard. The command takes nothing
# after it.
case_dashboard_makes_its_space() {
  stub_core
  claude_state
  space_made demo
  local dir=$HOME/.config/ocnus/dashboard
  out=$("$E" dashboard 2>&1) || fail "dashboard exited non-zero: $out"
  [ -d "$dir" ] || fail "did not make $dir"
  grep -qF "do space.new {\"name\":\"Dashboard\",\"folder\":\"$dir\"}" "$TMP/herdr-calls.log" ||
    fail "did not make the Dashboard's space: $(cat "$TMP/herdr-calls.log")"
  ! grep -q 'space.select' "$TMP/herdr-calls.log" || fail "selected a space when none was open at the Dashboard's folder"
  is_trusted "$dir" || fail "did not mark $dir as trusted: $(cat "$HOME/.claude.json")"
  no_trust_litter
  case $out in *"Opened the Dashboard in $dir"*) ;; *) fail "did not say it opened the Dashboard: $out" ;; esac
  out=$("$E" space ls --json) || fail "space ls --json exited non-zero"
  [ "$(printf '%s' "$out" | jq -r '.dashboard.folder')" = "$dir" ] ||
    fail "space ls --json does not give the Dashboard's folder: $out"
  [ "$(printf '%s' "$out" | jq -c '[.spaces[].name]')" = '["demo"]' ] || fail "space ls --json lists the Dashboard as a space: $out"
  out=$("$E" space ls) || fail "space ls exited non-zero"
  case $out in *dashboard*) fail "space ls lists the Dashboard's folder: $out" ;; esac
  rm -f "$TMP/herdr-calls.log"
  out=$("$E" dashboard demo 2>&1) && fail "dashboard took a space after it"
  case $out in *'usage: ocnus dashboard'*) ;; *) fail "no usage for dashboard with a space after it: $out" ;; esac
  [ ! -e "$TMP/herdr-calls.log" ] || fail "called Herdr before refusing what it was given: $(cat "$TMP/herdr-calls.log")"
}

# With a Herdr space open at the Dashboard's folder, `ocnus dashboard` shows
# that one, whatever it is called now, and makes no second one. A space at
# another folder is not the Dashboard, even one called Dashboard, and nor is
# a closed one, listed under "recent".
case_dashboard_selects_its_open_space() {
  stub_core
  local dir=$HOME/.config/ocnus/dashboard
  mkdir -p "$dir"
  cat > "$TMP/herdr-ls.json" <<EOF
{
  "spaces": [
    {
      "id": "spcother",
      "name": "Dashboard",
      "folder": "$HOME/somewhere/else",
      "tabs": []
    },
    {
      "id": "spcdash",
      "name": "renamed",
      "folder": "$dir",
      "tabs": [
        {
          "id": "tb1",
          "name": "1"
        }
      ]
    }
  ],
  "recent": []
}
EOF
  out=$("$E" dashboard 2>&1) || fail "dashboard exited non-zero: $out"
  grep -qF 'do space.select {"id":"spcdash"}' "$TMP/herdr-calls.log" ||
    fail "did not select the Dashboard's open space: $(cat "$TMP/herdr-calls.log")"
  ! grep -q 'space.new' "$TMP/herdr-calls.log" || fail "made a second space"
  case $out in *"Showing the Dashboard"*) ;; *) fail "did not say it showed the Dashboard: $out" ;; esac
  rm -f "$TMP/herdr-calls.log"
  jq -n --arg dir "$dir" '{spaces: [], recent: [{name: "Dashboard", folder: $dir}]}' > "$TMP/herdr-ls.json"
  "$E" dashboard >/dev/null 2>&1 || fail "dashboard exited non-zero with the Dashboard closed"
  ! grep -q 'space.select' "$TMP/herdr-calls.log" || fail "selected a closed space"
  grep -q 'space.new' "$TMP/herdr-calls.log" || fail "did not make the Dashboard's space again once it was closed"
}

# With the app closed there is no window to show the Dashboard in, so
# `ocnus dashboard` says to open Herdr and changes nothing: it makes no
# folder, leaves Claude Code's file as it is, and asks Herdr nothing but
# whether it is open.
case_dashboard_needs_the_app() {
  stub_core
  claude_state
  touch "$TMP/herdr-closed"
  out=$("$E" dashboard 2>&1); code=$?
  [ "$code" = 1 ] || fail "dashboard exited $code with the app closed, not 1: $out"
  case $out in *"Herdr app is not open"*"Open Herdr, then run this again"*) ;; *) fail "did not say to open Herdr: $out" ;; esac
  ! grep -q '^do ' "$TMP/herdr-calls.log" 2>/dev/null || fail "asked Herdr to do something: $(cat "$TMP/herdr-calls.log")"
  [ ! -e "$HOME/.config/ocnus/dashboard" ] || fail "made the Dashboard's folder"
  [ "$(cat "$HOME/.claude.json")" = '{}' ] || fail "changed Claude Code's file: $(cat "$HOME/.claude.json")"
}

# The panels tell the Dashboard by the folder of the space Herdr shows, so
# Herdr is given the folder's real path, and `space ls --json` gives that
# path before the folder is made as after, though the ocnus folder is
# reached through a link.
case_dashboard_folder_is_its_real_path() {
  stub_core
  mkdir -p "$TMP/real"
  ln -s "$TMP/real" "$TMP/linked"
  export OCNUS_HOME=$TMP/linked
  out=$("$E" space ls --json) || fail "space ls --json exited non-zero"
  [ "$(printf '%s' "$out" | jq -r '.dashboard.folder')" = "$TMP/real/dashboard" ] ||
    fail "before the folder is made, space ls --json gives: $out"
  "$E" dashboard >/dev/null || fail "dashboard exited non-zero"
  grep -qF "do space.new {\"name\":\"Dashboard\",\"folder\":\"$TMP/real/dashboard\"}" "$TMP/herdr-calls.log" ||
    fail "did not give Herdr the folder's real path: $(cat "$TMP/herdr-calls.log")"
  out=$("$E" space ls --json) || fail "space ls --json exited non-zero"
  [ "$(printf '%s' "$out" | jq -r '.dashboard.folder')" = "$TMP/real/dashboard" ] ||
    fail "once the folder is made, space ls --json gives: $out"
}

case_status_reports_space_problems() {
  stub_core
  "$E" install >/dev/null
  make_repo "$HOME/code/api"
  space_made demo; space_repo_made demo "$HOME/code/api"
  out=$("$E" status) && fail "status exited zero with an unfinished doc"
  case $out in *"still the template"*) ;; *) fail "did not report the template doc: $out" ;; esac
  echo "# demo" > "$P/demo/SPACE.md"
  "$E" status >/dev/null || fail "status exited non-zero for a good space"
  rm -rf "$HOME/code/api"
  out=$("$E" status) && fail "status exited zero with a missing repo"
  case $out in *"code/api is missing"*) ;; *) fail "did not report the missing repo: $out" ;; esac
}

case_honors_ocnus_home() {
  export OCNUS_HOME=$TMP/custom-ent
  "$E" space new demo >/dev/null || fail "new exited non-zero"
  [ -f "$OCNUS_HOME/spaces/demo/SPACE.md" ] || fail "did not use OCNUS_HOME"
  [ ! -e "$P/demo" ] || fail "wrote to the default folder too"
}

# --- status: what a repo provides -------------------------------------------

# The space "demo" with a filled-in doc and a repo folder for each name
# given, on a machine with herdr-core running.
status_demo() {
  local r
  stub_core
  "$E" install >/dev/null
  space_made demo
  echo "# demo" > "$P/demo/SPACE.md"
  for r in "$@"; do
    make_repo "$HOME/Dev/$r"
    space_repo_made demo "$HOME/Dev/$r"
  done
}

case_status_notes_a_repo_without_a_justfile() {
  stub_just; status_demo api
  out=$("$E" status) || fail "status exited non-zero for a note"
  case $out in *"note       demo: api has no justfile, so tasks start without setup"*) ;; *) fail "no note: $out" ;; esac
  case $out in *"ok         demo"*) ;; *) fail "the space is no longer ok: $out" ;; esac
}

case_status_notes_a_justfile_without_setup() {
  stub_just; status_demo api
  printf 'setup-db:\n\techo\npresetup:\n\techo\n' > "$HOME/Dev/api/justfile"
  out=$("$E" status) || fail "status exited non-zero for a note"
  case $out in *"note       demo: api's justfile has no setup recipe"*) ;; *) fail "no note: $out" ;; esac
}

case_status_is_quiet_when_setup_exists() {
  stub_just; status_demo api web
  printf 'setup:\n\techo\n' > "$HOME/Dev/api/justfile"
  printf 'build:\n\techo\nsetup: build\n\techo\n' > "$HOME/Dev/web/Justfile"
  out=$("$E" status) || fail "status exited non-zero"
  # Up to the Linear key, which has a note of its own when none is saved.
  case ${out%%Linear key:*} in *note*) fail "a note for repos that have setup: $out" ;; esac
}

# ocnus's own repo provides what it asks of others: its justfile, copied
# into a repo of the space, gets no note.
case_status_is_quiet_for_ocnus_own_justfile() {
  stub_just; status_demo ocnus
  cp "$ROOT/justfile" "$HOME/Dev/ocnus/justfile" || fail "ocnus has no justfile at its root"
  out=$("$E" status) || fail "status exited non-zero"
  case ${out%%Linear key:*} in *note*) fail "a note for ocnus's own justfile: $out" ;; esac
}

case_status_ignores_a_parent_justfile() {
  stub_just; status_demo api
  printf 'setup:\n\techo\n' > "$HOME/Dev/justfile"
  out=$("$E" status) || fail "status exited non-zero"
  case $out in *"api has no justfile"*) ;; *) fail "used a justfile from the folder above: $out" ;; esac
}

case_status_notes_an_unreadable_justfile() {
  stub_just; status_demo api
  printf 'BROKEN\nsetup:\n\techo\n' > "$HOME/Dev/api/justfile"
  out=$("$E" status) || fail "status exited non-zero for a note"
  case $out in *"note       demo: api's justfile could not be read by just"*) ;; *) fail "no note: $out" ;; esac
}

case_status_says_once_when_just_is_missing() {
  status_demo api web
  out=$("$E" status) || fail "status exited non-zero without just"
  [ "$(printf '%s\n' "$out" | grep -c 'just is not installed')" = 1 ] || fail "did not say once that just is missing: $out"
  case $out in *"has no justfile"*) fail "checked recipes without just: $out" ;; esac
}

# A stray file in the spaces folder is not a space.
case_status_is_quiet_about_just_without_spaces() {
  stub_core
  "$E" install >/dev/null
  mkdir -p "$P"; : > "$P/.DS_Store"
  out=$("$E" status) || fail "status exited non-zero"
  case $out in *"just is not installed"*) fail "mentioned just on a machine with no spaces: $out" ;; esac
}

# --- a space's Linear team --------------------------------------------------

case_space_team_replaces_the_team() {
  "$E" space new demo >/dev/null
  "$E" space team demo PHY >/dev/null
  "$E" space team demo LAB >/dev/null || fail "the second team exited non-zero"
  [ "$(cat "$P/demo/teams" 2>&1)" = LAB ] || fail "the team file holds: $(cat "$P/demo/teams" 2>&1)"
}

# A space's cards can be spread over several Linear teams, and a team can be
# named by several spaces. Linear writes a team's key in upper case, however
# it is typed here.
case_space_team_takes_several_teams() {
  "$E" space new demo >/dev/null
  "$E" space team demo PHY lab >/dev/null || fail "team exited non-zero"
  [ "$(cat "$P/demo/teams" 2>&1)" = "$(printf 'PHY\nLAB')" ] ||
    fail "the teams file holds: $(cat "$P/demo/teams" 2>&1)"
}

case_space_team_prints_every_team() {
  "$E" space new demo >/dev/null
  "$E" space team demo PHY LAB >/dev/null
  out=$("$E" space team demo) || fail "printing the teams exited non-zero"
  [ "$out" = "$(printf 'PHY\nLAB')" ] || fail "printed: $out"
}

case_space_team_lists_a_team_once() {
  "$E" space new demo >/dev/null
  "$E" space team demo PHY phy >/dev/null || fail "team exited non-zero"
  [ "$(cat "$P/demo/teams" 2>&1)" = PHY ] || fail "the teams file holds: $(cat "$P/demo/teams" 2>&1)"
}

# One bad key must not leave the space with only some of its teams.
case_space_team_keeps_the_old_teams_when_a_key_is_bad() {
  "$E" space new demo >/dev/null
  "$E" space team demo PHY >/dev/null
  "$E" space team demo LAB "A B" >/dev/null 2>&1 && fail "accepted a bad key among good ones"
  [ "$(cat "$P/demo/teams" 2>&1)" = PHY ] || fail "the teams file holds: $(cat "$P/demo/teams" 2>&1)"
}

# The file is the human's to edit: lower case, spaces, blank lines and
# comments are all read as they mean, and a team named twice is one team.
# `space team` and `task ls` read it with one parser, and both are run on it.
case_space_team_reads_a_hand_edited_file() {
  "$E" space new demo >/dev/null
  printf '%s\n' '  # our teams' 'abc # ours  ' '' 'ABC' 'lab' > "$P/demo/teams"
  out=$("$E" space team demo) || fail "printing the teams exited non-zero"
  [ "$out" = "$(printf 'ABC\nLAB')" ] || fail "printed: $out"
  saved_key; stub_linear
  linear_answers '{"data":{"teams":{"nodes":[{"key":"ABC"},{"key":"LAB"}]},"workflowStates":{"nodes":[]},"issues":{"nodes":[],"pageInfo":{"hasNextPage":false,"endCursor":null}}}}'
  "$E" task ls demo >/dev/null || fail "task ls exited non-zero"
  case $(curl_calls) in
    *'"teams":["ABC","LAB"]'*) ;;
    *) fail "task ls did not ask for the two teams: $(curl_calls)" ;;
  esac
}

# The mark some editors put at the start of a file is not part of the first
# key, in a UTF-8 locale or not.
case_space_team_reads_a_teams_file_that_starts_with_a_bom() {
  "$E" space new demo >/dev/null
  printf '\357\273\277ABC\nlab\n' > "$P/demo/teams"
  for locale in C C.UTF-8; do
    out=$(LC_ALL=$locale "$E" space team demo 2>"$TMP/err") ||
      fail "printing the teams exited non-zero in the $locale locale: $(cat "$TMP/err")"
    [ "$out" = "$(printf 'ABC\nLAB')" ] || fail "in the $locale locale printed: $out"
  done
}

# A teams file ocnus cannot read stops it in a sentence. It is not taken
# for a space with no team.
case_space_team_says_when_the_teams_file_cannot_be_read() {
  "$E" space new demo >/dev/null
  "$E" space team demo PHY >/dev/null
  chmod 000 "$P/demo/teams"
  # As root the file can still be read, so there is nothing to test.
  if [ -r "$P/demo/teams" ]; then chmod 600 "$P/demo/teams"; return; fi
  out=$("$E" space team demo 2>&1) && fail "exited zero with a teams file it cannot read"
  chmod 600 "$P/demo/teams"
  case $out in *"cannot read $P/demo/teams"*) ;; *) fail "did not say it cannot read the file: $out" ;; esac
  case $out in *"no Linear team"*) fail "said the space has no team: $out" ;; esac
  case $out in *"line "[0-9]*) fail "gave bash's own message: $out" ;; esac
}

case_space_team_without_one_says_how_to_set_it() {
  "$E" space new demo >/dev/null
  out=$("$E" space team demo 2>&1) && fail "exited zero for a space with no team"
  case $out in *"ocnus space team demo "*) ;; *) fail "did not say how to set it: $out" ;; esac
}

case_space_team_refuses_what_is_not_a_team_key() {
  "$E" space new demo >/dev/null
  for k in "A B" 12 AB-1 'A"B' 'A/B'; do
    "$E" space team demo "$k" >/dev/null 2>&1 && fail "accepted the team key '$k'"
  done
  [ ! -e "$P/demo/teams" ] || fail "wrote a team file: $(cat "$P/demo/teams")"
}

case_space_team_unknown_space() {
  "$E" space team nope PHY >/dev/null 2>&1 && fail "set a team on a space that does not exist"
  [ ! -e "$P/nope" ] || fail "made the space"
}

# --- a space's auto merge ---------------------------------------------------

# `space automerge <name>` says whether auto merge is on in the space, in a
# sentence or, with --json, as one line of JSON. A space that has never set
# it has it off, with no file.
case_space_automerge_is_off_in_a_new_space() {
  "$E" space new demo >/dev/null
  local out
  out=$("$E" space automerge demo 2>&1) || fail "space automerge exited non-zero: $out"
  case $out in *"Auto merge is off in 'demo'"*"ocnus space automerge demo on"*) ;;
    *) fail "did not say auto merge is off, and how to turn it on: $out" ;; esac
  out=$("$E" space automerge demo --json 2>&1) || fail "space automerge --json exited non-zero: $out"
  [ "$(jq -c . <<< "$out" 2>&1)" = "{\"space\":\"demo\",\"automerge\":false,\"file\":\"$(cd -P "$P/demo" && pwd)/automerge\"}" ] ||
    fail "--json printed: $out"
  [ ! -e "$P/demo/automerge" ] || fail "reading it wrote a file: $(cat "$P/demo/automerge")"
}

# on writes the space's automerge file, holding on, and says so; --json then
# says it is on. off removes the file, and says so. Another space is left as
# it is.
case_space_automerge_turns_on_and_off() {
  "$E" space new demo >/dev/null
  "$E" space new other >/dev/null
  local out
  out=$("$E" space automerge demo on 2>&1) || fail "turning it on exited non-zero: $out"
  case $out in *"Auto merge is on in 'demo'"*) ;; *) fail "did not say it is on: $out" ;; esac
  [ "$(cat "$P/demo/automerge" 2>&1)" = on ] || fail "the automerge file holds: $(cat "$P/demo/automerge" 2>&1)"
  out=$("$E" space automerge demo --json 2>&1) || fail "--json exited non-zero: $out"
  [ "$(jq -c .automerge <<< "$out" 2>&1)" = true ] || fail "--json does not say it is on: $out"
  out=$("$E" space automerge demo 2>&1) || fail "saying it exited non-zero: $out"
  case $out in *"Auto merge is on in 'demo'"*) ;; *) fail "did not say it is on: $out" ;; esac
  [ ! -e "$P/other/automerge" ] || fail "turned it on in another space too"
  out=$("$E" space automerge demo on 2>&1) || fail "turning it on twice exited non-zero: $out"
  out=$("$E" space automerge demo off 2>&1) || fail "turning it off exited non-zero: $out"
  case $out in *"Auto merge is off in 'demo'"*) ;; *) fail "did not say it is off: $out" ;; esac
  [ ! -e "$P/demo/automerge" ] || fail "turning it off left the file: $(cat "$P/demo/automerge")"
  out=$("$E" space automerge demo off 2>&1) || fail "turning it off twice exited non-zero: $out"
  out=$("$E" space automerge demo --json 2>&1) || fail "--json exited non-zero: $out"
  [ "$(jq -c .automerge <<< "$out" 2>&1)" = false ] || fail "--json does not say it is off: $out"
}

# The file is the human's to edit: on, with blanks or a line break after it,
# is on, and anything else is off.
case_space_automerge_reads_a_hand_edited_file() {
  "$E" space new demo >/dev/null
  local text out
  for text in 'on' ' on ' $'on\r' $'on\n\n'; do
    printf '%s\n' "$text" > "$P/demo/automerge"
    out=$("$E" space automerge demo --json 2>&1) || fail "--json exited non-zero: $out"
    [ "$(jq -c .automerge <<< "$out" 2>&1)" = true ] || fail "'$text' is not read as on: $out"
  done
  for text in 'off' 'yes' 'ON' ''; do
    printf '%s\n' "$text" > "$P/demo/automerge"
    out=$("$E" space automerge demo --json 2>&1) || fail "--json exited non-zero: $out"
    [ "$(jq -c .automerge <<< "$out" 2>&1)" = false ] || fail "'$text' is not read as off: $out"
  done
}

# A space that does not exist is refused, and so is any word but on, off or
# --json, or one word too many: nothing is written, and on is left on.
case_space_automerge_refuses_what_it_does_not_take() {
  "$E" space new demo >/dev/null
  local out args
  out=$("$E" space automerge nope on 2>&1) && fail "turned it on in a space that does not exist: $out"
  case $out in *"no space called 'nope'"*) ;; *) fail "did not say there is no such space: $out" ;; esac
  [ ! -e "$P/nope" ] || fail "made the space"
  out=$("$E" space automerge 2>&1) && fail "exited zero with no space: $out"
  for args in 'demo yes' 'demo ON' 'demo on off' 'demo --json on'; do
    # shellcheck disable=SC2086
    out=$("$E" space automerge $args 2>&1) && fail "space automerge $args exited zero: $out"
    case $out in *'usage: ocnus space automerge <name> [on|off|--json]'*) ;;
      *) fail "space automerge $args did not give the usage: $out" ;; esac
    [ ! -e "$P/demo/automerge" ] || fail "space automerge $args wrote a file: $(cat "$P/demo/automerge")"
  done
  "$E" space automerge demo on >/dev/null
  out=$("$E" space automerge demo of 2>&1) && fail "space automerge demo of exited zero: $out"
  [ "$(cat "$P/demo/automerge" 2>&1)" = on ] || fail "a word it refused changed the file: $(cat "$P/demo/automerge" 2>&1)"
}

# --- a space's retries ------------------------------------------------------

# `space retry <name>` says whether ocnus's watch retries an agent that hit
# an error in the space, in a sentence or, with --json, as one line of JSON.
# A space that has never set it has them on, with no file.
case_space_retry_is_on_in_a_new_space() {
  "$E" space new demo >/dev/null
  local out
  out=$("$E" space retry demo 2>&1) || fail "space retry exited non-zero: $out"
  case $out in *"Retries are on in 'demo'"*"ocnus space retry demo off"*) ;;
    *) fail "did not say the retries are on, and how to turn them off: $out" ;; esac
  out=$("$E" space retry demo --json 2>&1) || fail "space retry --json exited non-zero: $out"
  [ "$(jq -c . <<< "$out" 2>&1)" = "{\"space\":\"demo\",\"retry\":true,\"file\":\"$(cd -P "$P/demo" && pwd)/retry\"}" ] ||
    fail "--json printed: $out"
  [ ! -e "$P/demo/retry" ] || fail "reading it wrote a file: $(cat "$P/demo/retry")"
}

# off writes the space's retry file, holding off, and says so; --json then
# says they are off. on removes the file, and says so. Each says the same
# run twice, and another space is left as it is.
case_space_retry_turns_off_and_on() {
  "$E" space new demo >/dev/null
  "$E" space new other >/dev/null
  local out
  out=$("$E" space retry demo off 2>&1) || fail "turning them off exited non-zero: $out"
  case $out in *"Retries are off in 'demo'"*"ocnus space retry demo on"*) ;; *) fail "did not say they are off: $out" ;; esac
  [ "$(cat "$P/demo/retry" 2>&1)" = off ] || fail "the retry file holds: $(cat "$P/demo/retry" 2>&1)"
  out=$("$E" space retry demo --json 2>&1) || fail "--json exited non-zero: $out"
  [ "$(jq -c .retry <<< "$out" 2>&1)" = false ] || fail "--json does not say they are off: $out"
  out=$("$E" space retry demo 2>&1) || fail "saying it exited non-zero: $out"
  case $out in *"Retries are off in 'demo'"*) ;; *) fail "did not say they are off: $out" ;; esac
  [ ! -e "$P/other/retry" ] || fail "turned them off in another space too"
  out=$("$E" space retry other --json 2>&1) || fail "--json for another space exited non-zero: $out"
  [ "$(jq -c .retry <<< "$out" 2>&1)" = true ] || fail "another space does not have them on: $out"
  out=$("$E" space retry demo off 2>&1) || fail "turning them off twice exited non-zero: $out"
  case $out in *"Retries are off in 'demo'"*) ;; *) fail "turning them off twice did not say they are off: $out" ;; esac
  [ "$(cat "$P/demo/retry" 2>&1)" = off ] || fail "turning them off twice left the file holding: $(cat "$P/demo/retry" 2>&1)"
  out=$("$E" space retry demo on 2>&1) || fail "turning them on exited non-zero: $out"
  case $out in *"Retries are on in 'demo'"*"ocnus space retry demo off"*) ;; *) fail "did not say they are on: $out" ;; esac
  [ ! -e "$P/demo/retry" ] || fail "turning them on left the file: $(cat "$P/demo/retry")"
  out=$("$E" space retry demo on 2>&1) || fail "turning them on twice exited non-zero: $out"
  case $out in *"Retries are on in 'demo'"*) ;; *) fail "turning them on twice did not say they are on: $out" ;; esac
  out=$("$E" space retry demo --json 2>&1) || fail "--json exited non-zero: $out"
  [ "$(jq -c .retry <<< "$out" 2>&1)" = true ] || fail "--json does not say they are on: $out"
}

# The file is the human's to edit: off, with blanks or a line break after
# it, is off, and anything else is on.
case_space_retry_reads_a_hand_edited_file() {
  "$E" space new demo >/dev/null
  local text out
  for text in 'off' ' off ' $'off\r' $'off\n\n'; do
    printf '%s\n' "$text" > "$P/demo/retry"
    out=$("$E" space retry demo --json 2>&1) || fail "--json exited non-zero: $out"
    [ "$(jq -c .retry <<< "$out" 2>&1)" = false ] || fail "'$text' is not read as off: $out"
  done
  for text in 'on' 'no' 'OFF' ''; do
    printf '%s\n' "$text" > "$P/demo/retry"
    out=$("$E" space retry demo --json 2>&1) || fail "--json exited non-zero: $out"
    [ "$(jq -c .retry <<< "$out" 2>&1)" = true ] || fail "'$text' is not read as on: $out"
  done
}

# A space that does not exist is refused, and so is any word but on, off or
# --json, or one word too many: nothing is written, and off is left off.
case_space_retry_refuses_what_it_does_not_take() {
  "$E" space new demo >/dev/null
  local out args
  out=$("$E" space retry nope off 2>&1) && fail "turned them off in a space that does not exist: $out"
  case $out in *"no space called 'nope'"*) ;; *) fail "did not say there is no such space: $out" ;; esac
  [ ! -e "$P/nope" ] || fail "made the space"
  out=$("$E" space retry 2>&1) && fail "exited zero with no space: $out"
  for args in 'demo no' 'demo OFF' 'demo off on' 'demo --json off'; do
    # shellcheck disable=SC2086
    out=$("$E" space retry $args 2>&1) && fail "space retry $args exited zero: $out"
    case $out in *'usage: ocnus space retry <name> [on|off|--json]'*) ;;
      *) fail "space retry $args did not give the usage: $out" ;; esac
    [ ! -e "$P/demo/retry" ] || fail "space retry $args wrote a file: $(cat "$P/demo/retry")"
  done
  "$E" space retry demo off >/dev/null
  out=$("$E" space retry demo of 2>&1) && fail "space retry demo of exited zero: $out"
  [ "$(cat "$P/demo/retry" 2>&1)" = off ] || fail "a word it refused changed the file: $(cat "$P/demo/retry" 2>&1)"
}

# --- the help ---------------------------------------------------------------

# It lists the seven space commands, and none under the old name.
case_help_lists_space_commands() {
  local out sub
  out=$("$E" help) || fail "help exited non-zero"
  # No pipe: grep -q stops at its match, and under pipefail the cut pipe fails the case.
  for sub in new add open ls team automerge retry; do
    grep -qE "^  ocnus space $sub( |\$)" <<<"$out" || fail "help does not list: ocnus space $sub"
  done
  ! grep -E '^ *ocnus project( |$)' <<<"$out" >"$TMP/old" ||
    fail "help lists the old name: $(cat "$TMP/old")"
}

# --- no old name ------------------------------------------------------------

# There is no `ocnus project` command: a machine starts with spaces. Each
# of the space commands, under that word, is refused as a word ocnus does
# not know is, with the usage on stderr and exit 2, and makes nothing.
case_project_is_not_a_command() {
  local before sub code
  make_repo "$HOME/code/api"
  space_made demo
  rm -f "$TMP/herdr-calls.log"
  before=$(machine_snapshot)
  for sub in "new other" "add demo $HOME/code/api" "open demo" "ls" "ls --json" "team demo ABC" "team demo" ""; do
    # shellcheck disable=SC2086
    "$E" project $sub >"$TMP/out" 2>"$TMP/err" && code=0 || code=$?
    [ "$code" = 2 ] || fail "\`project $sub\` exited $code, not 2 as for a word ocnus does not know"
    [ ! -s "$TMP/out" ] || fail "\`project $sub\` printed: $(cat "$TMP/out")"
    grep -q '^  ocnus space new ' "$TMP/err" || fail "\`project $sub\` did not give the usage: $(cat "$TMP/err")"
  done
  [ "$(machine_snapshot)" = "$before" ] || fail "the project word changed the machine"
  [ ! -s "$TMP/herdr-calls.log" ] || fail "the project word asked Herdr: $(cat "$TMP/herdr-calls.log")"
}

# The Ocnus spaces, Cards and Steps panels, the card list and Needs you get
# their spaces from `space ls --json`, under its key spaces, and the Ocnus
# spaces panel opens and makes one with `space open` and `space new`. None of
# them runs `ocnus project`, which is no command, or reads a key called
# project or projects. On the Dashboard, which the Ocnus spaces, Cards and
# Steps panels, the card list and Needs you tell by the folder under the key
# dashboard, the Cards panel reads every space's cards with `task ls --all`
# and their agents with `task log --all`, and starts a card with `task new
# --no-focus`, so that Herdr keeps showing the Dashboard, and the Steps
# panel every space's list with `task log --all`, where a card picked keeps
# its space, for `task log <space> <card>`.
case_the_panels_run_space() {
  local mod f want
  for mod in ocnus-spaces cards steps card-list needs-you; do
    f=$ROOT/herdr/mods/$mod/main.js
    [ -f "$f" ] || { fail "there is no herdr/mods/$mod/main.js"; continue; }
    grep -qF '["space", "ls", "--json"]' "$f" || fail "the $mod mod does not list the spaces with space ls --json"
    ! grep -nF '["project"' "$f" >"$TMP/old" || fail "the $mod mod runs ocnus project: $(cat "$TMP/old")"
    grep -qE '\)\??\.spaces([^A-Za-z0-9_]|$)' "$f" || fail "the $mod mod does not read the key spaces of space ls --json"
    ! grep -nE '\.projects?([^A-Za-z0-9_]|$)' "$f" >"$TMP/old" || fail "the $mod mod reads a key called project: $(cat "$TMP/old")"
  done
  f=$ROOT/herdr/mods/ocnus-spaces/main.js
  for want in '["space", "open", s.name]' '["space", "open", name]' '["space", "new", name, ...this.repos]'; do
    grep -qF -- "$want" "$f" || fail "the ocnus-spaces mod does not run $want"
  done
  for mod in ocnus-spaces cards steps card-list needs-you; do
    grep -qF '.dashboard?.folder' "$ROOT/herdr/mods/$mod/main.js" ||
      fail "the $mod mod does not read the key dashboard of space ls --json"
  done
  f=$ROOT/herdr/mods/cards/main.js
  for want in '["task", "ls", "--all", "--json"]' '["task", "log", "--all", "--json"]' \
    'got.dashboard?.folder === folder' 'this.start(space, card, cx)' 'cardTabs(f)' \
    'const stay = this.lists.get(shownFolder())?.dashboard ? ["--no-focus"] : [];' '["task", "new", space, card.id, ...stay]'; do
    grep -qF -- "$want" "$f" || fail "the cards mod does not have: $want"
  done
  f=$ROOT/herdr/mods/steps/main.js
  for want in '["task", "log", "--all", "--json"]' '["task", "log", now.space, now.card, "--json"]' \
    'this.pick(c.card, space, cx)' '{ card, space, tab: selected().tab }'; do
    grep -qF -- "$want" "$f" || fail "the steps mod does not have: $want"
  done
}

# The Dashboard button: on every layout, the Ocnus spaces panel draws a
# button that says Dashboard above its heading, as wide as the panel, or a D
# on the sidebar's rail, whenever ocnus gives the Dashboard's folder: whether
# the layout has a card list or not. It is marked by the folder that `space
# ls --json` gives under the key dashboard alone, so while the Dashboard shows
# no space's row is marked. A click shows the Herdr space at that folder, or
# runs `ocnus dashboard` when Herdr has none, as a click on a space does with
# `space open`: either way with the commands show.js gives, as pick() shows a
# space, the Dashboard's once the command has answered with no error, after
# DRAWN_MS. Its sample, which `herdr-app check` draws, has the button.
case_ocnus_spaces_mod_has_the_dashboard_button() {
  local f=$ROOT/herdr/mods/ocnus-spaces/main.js list want before shower
  [ -f "$f" ] || { fail "there is no herdr/mods/ocnus-spaces/main.js"; return; }
  list=$(awk '/^  list\(\) \{/{ on = 1 } on { print } on && /^  }$/{ exit }' "$f")
  [ -n "$list" ] || { fail "main.js has no list()"; return; }
  for want in 'const button = Boolean(dashboard);' 'local.find((h) => h.folder === dashboard)' \
    'this.dashboardCell(board, t)' 'this.dashboardButton(board, opening, t)'; do
    case $list in *"$want"*) ;; *) fail "list() does not have: $want" ;; esac
  done
  # On every layout: nothing in the file asks which mods the layout places.
  ! grep -nE 'places\(|"card-list"|"needs-you"' "$f" >"$TMP/layout-asked" ||
    fail "main.js draws the button by what the layout places: $(cat "$TMP/layout-asked")"
  # Above the heading: the button comes before the heading's words.
  before=${list%%'"Ocnus spaces"'*}
  [ "$before" != "$list" ] || fail "list() has no heading that says Ocnus spaces"
  case $before in *'this.dashboardButton('*) ;; *) fail "list() does not draw the Dashboard button above the heading" ;; esac
  for want in 'const DASHBOARD = "Dashboard";' 'child(DASHBOARD)' '.child("D")' \
    'this.dashboard = dashboardOf(r.stdout)' 'const SAMPLE_DASHBOARD = '; do
    grep -qF -- "$want" "$f" || fail "main.js does not have: $want"
  done
  shower=$(awk '/^  showDashboard\(open, cx\) \{/{ on = 1 } on { print } on && /^  }$/{ exit }' "$f")
  [ -n "$shower" ] || { fail "main.js has no showDashboard(open, cx)"; return; }
  grep -qxF '      this.show(commands(layout(), open));' <<<"$shower" ||
    fail "showDashboard() does not run the commands show.js gives for the Dashboard when it is open: $shower"
  awk '
    /await this\.ocnus\(\["dashboard"\]\)/ { answered = NR }
    /^      if \(failed !== null\) notify\(/ { if (answered) said = NR }
    /^      else cx\.timer\.after\(DRAWN_MS, \(\) => this\.show\(opened\(layout\(\), spaces\(\), this\.dashboard\)\)\);$/ {
      if (said && NR == said + 1) shown = 1
    }
    END { exit !shown }' <<<"$shower" ||
    fail "showDashboard() does not run ocnus dashboard, then the commands show.js gives for the Dashboard DRAWN_MS after it has answered with no error: $shower"
  # Marked by the space at the Dashboard's folder alone.
  for want in dashboardButton dashboardCell; do
    grep -qF 'const on = Boolean(open?.active);' <<<"$(awk -v m="  $want(" 'index($0, m) == 1 { on = 1 } on { print } on && /^  }$/{ exit }' "$f")" ||
      fail "$want() is not marked by the Dashboard's own space"
  done
}

# On vibe and showcase, the Dashboard is shown as a space is: show.js gives
# the same commands for the Herdr space at the Dashboard's folder as for any
# space. On vibe with the Brainstorm block shown, layout.hide for that block
# and then space.select with the Dashboard's id, so that the selection holds;
# with the block hidden, and on showcase, which has no such block,
# space.select alone. Once `ocnus dashboard` has made it, opened() finds it
# by its folder and gives the same, and none once Herdr shows it. From the
# Dashboard, a space is shown the same way: the Dashboard is no exception.
case_spaces_panel_shows_the_dashboard_on_vibe_and_showcase() {
  local out want
  out=$(show_js '
    const block = (node) =>
      node?.id === "brainstorm-chat" ? node : (node?.children ?? []).map(block).find(Boolean) ?? null;
    const copy = (value) => JSON.parse(JSON.stringify(value));
    const say = (what, list) => console.log(what, JSON.stringify(list));
    const shown = copy(layouts.vibe);
    block(shown).hidden = false;
    const dir = "/home/.config/ocnus/dashboard";
    const ocnus = { id: "s1", folder: "/spaces/ocnus", machine: null, active: true };
    const board = { id: "sd", folder: dir, machine: null, active: false };
    say("vibe, the block shown:", commands(shown, board));
    say("vibe, the block hidden:", commands(layouts.vibe, board));
    say("showcase:", commands(layouts.showcase, board));
    say("opened, vibe:", opened(shown, [ocnus, board], dir));
    say("opened, showcase:", opened(layouts.showcase, [ocnus, board], dir));
    say("opened, showing:", opened(shown, [{ ...ocnus, active: false }, { ...board, active: true }], dir));
    say("from the Dashboard, vibe:", commands(shown, { ...ocnus, active: false }));') ||
    { fail "$out"; return; }
  want='vibe, the block shown: [["layout.hide",{"id":"brainstorm-chat"}],["space.select",{"id":"sd"}]]
vibe, the block hidden: [["space.select",{"id":"sd"}]]
showcase: [["space.select",{"id":"sd"}]]
opened, vibe: [["layout.hide",{"id":"brainstorm-chat"}],["space.select",{"id":"sd"}]]
opened, showcase: [["space.select",{"id":"sd"}]]
opened, showing: []
from the Dashboard, vibe: [["layout.hide",{"id":"brainstorm-chat"}],["space.select",{"id":"s1"}]]'
  [ "$out" = "$want" ] || fail "show.js does not show the Dashboard as it shows a space (< is wanted, > is what it gave):
$(diff <(printf '%s\n' "$want") <(printf '%s\n' "$out"))"
}

# A space whose cards cannot be listed is that space's part of the Cards
# panel alone: the part says why, in the words `task ls --all` gives for it,
# and the loop over the parts goes on to the next. The one space shown is a
# part too, drawn with the same code. Its sample holds such a space, so
# `herdr-app check` draws it.
case_cards_mod_draws_a_space_it_cannot_list_alone() {
  local f=$ROOT/herdr/mods/cards/main.js part render sample
  [ -f "$f" ] || { fail "there is no herdr/mods/cards/main.js"; return; }
  part=$(awk '/^  part\(items, p, named, at, t\) \{/{ on = 1 } on { print } on && /^  }$/{ exit }' "$f")
  [ -n "$part" ] || { fail "main.js has no part(items, p, named, at, t)"; return; }
  case $part in *'if (p.error) {'*'note(p.error, t.blocked)'*'return;'*'p.statuses.forEach('*) ;;
    *) fail "part() does not draw a space's error as its part alone, before its statuses: $part" ;;
  esac
  render=$(awk '/^  render\(\) \{/{ on = 1 } on { print } on && /^  }$/{ exit }' "$f")
  for want in 'for (const p of got.parts) this.part(items, p, true, at, t);' 'this.part(items, got, false, at, t);'; do
    case $render in *"$want"*) ;; *) fail "render() does not have: $want" ;; esac
  done
  grep -qF ': { space: p?.space ?? "", error: p?.error || ' "$f" ||
    fail "readAll() does not keep what task ls --all says for a space it could not list"
  sample=$(awk '/^const SAMPLE = /{ on = 1 } on { print } on && /^};/{ exit }' "$f")
  [ "$(printf '%s\n' "$sample" | grep -c '^    statuses: ')" = 2 ] || fail "the sample does not have two spaces' cards: $sample"
  case $sample in *"error: \"space 'notes' has no Linear team"*) ;; *) fail "the sample has no space whose cards cannot be listed: $sample" ;; esac
}

# --- the Ocnus spaces panel shows a space -----------------------------------

# A click in the Ocnus spaces panel shows a space with Herdr's commands. Which
# ones, and in which order, is worked out in show.js, which imports nothing,
# so node runs it here on the repo's own layouts. What main.js runs is read
# from its source, since only Herdr can run it.
OCNUS_SPACES=$ROOT/herdr/mods/ocnus-spaces

# node, which runs show.js: the binary of the one on the PATH the run starts
# with, as test/memory.sh finds it, since setup narrows the PATH to /usr/bin
# and /bin. Empty when there is no node.
NODE=$(node -p 'process.execPath' 2>/dev/null) || NODE=

# show_js <checks>: what node prints for the checks, which are JavaScript run
# after show.js as one module, so they call what it exports by name. layouts
# holds each layout in herdr/layouts, as it is in its file, by its name:
# layouts.vibe is vibe.json. Fails, saying why, when there is no node or no
# show.js.
show_js() {
  local f name all= sep=
  [ -n "$NODE" ] ||
    { echo "there is no node on the PATH the tests started with, and it takes one to run show.js"; return 1; }
  [ -f "$OCNUS_SPACES/show.js" ] || { echo "there is no herdr/mods/ocnus-spaces/show.js"; return 1; }
  for f in "$ROOT"/herdr/layouts/*.json; do
    name=${f##*/}
    all="$all$sep\"${name%.json}\":$(cat "$f")"
    sep=,
  done
  {
    cat "$OCNUS_SPACES/show.js"
    printf '\n%s\n%s\n' 'const layouts = JSON.parse(process.env.SHOW_LAYOUTS);' "$1"
  } | SHOW_LAYOUTS="{$all}" "$NODE" --input-type=module 2>&1
}

# On vibe, Herdr's agent block, brainstorm-chat, shows a Brainstorm chat of
# the space that is showing, and while it shows, Herdr keeps the space of the
# terminal that has the keyboard, the chat's, as the one that shows: a
# space.select alone holds for one frame. So for a space that is not showing,
# show.js gives layout.hide for that block and then space.select with the
# space's id, in that order, whether Herdr gives the shown block's hidden as
# false or not at all. With the block hidden, as vibe.json has it until the
# brainstorm mod shows it, and for the space that is showing, it gives
# space.select alone, which is what the click ran before. It gives that on
# default and showcase too, which have no such block, and with no layout:
# Herdr refuses, with a toast, to hide a block the layout does not have.
#
# For a space the click had to open, it gives the same commands once Herdr
# has the space and does not show it, found by its folder among the spaces on
# this computer: none when Herdr shows it, has none with that folder, or has
# one only on another machine. It changes neither the layout nor the spaces
# it is given.
case_spaces_panel_hides_the_chat_block_before_it_selects() {
  local out want
  out=$(show_js '
    const block = (node) =>
      node?.id === "brainstorm-chat" ? node : (node?.children ?? []).map(block).find(Boolean) ?? null;
    const copy = (value) => JSON.parse(JSON.stringify(value));
    const say = (what, list) => console.log(what, JSON.stringify(list));
    // vibe once the brainstorm mod has shown the block, as layout() gives it.
    const shown = copy(layouts.vibe);
    block(shown).hidden = false;
    const bare = copy(layouts.vibe);
    delete block(bare).hidden;
    const ocnus = { id: "s1", folder: "/spaces/ocnus", machine: null, active: true };
    const physiq = { id: "s2", folder: "/spaces/physiq", machine: null, active: false };
    const spaces = [
      { id: "vps/s9", folder: "/spaces/physiq", machine: "vps", active: false },
      ocnus,
      physiq,
      { id: "vps/s3", folder: "/spaces/away", machine: "vps", active: false },
    ];
    const before = JSON.stringify([shown, bare, layouts, spaces]);
    console.log(CHAT, block(layouts.vibe)?.content?.agent, block(layouts.vibe)?.hidden,
      block(layouts.default), block(layouts.showcase));
    say("vibe, the block shown:", commands(shown, physiq));
    say("vibe, the block shown, with no hidden:", commands(bare, physiq));
    say("vibe, the block hidden:", commands(layouts.vibe, physiq));
    say("vibe, the space that is showing:", commands(shown, ocnus));
    say("default:", commands(layouts.default, physiq));
    say("showcase:", commands(layouts.showcase, physiq));
    say("no layout:", commands(null, physiq));
    say("opened, not showing:", opened(shown, spaces, "/spaces/physiq"));
    say("opened, the block hidden:", opened(layouts.vibe, spaces, "/spaces/physiq"));
    say("opened, default:", opened(layouts.default, spaces, "/spaces/physiq"));
    say("opened, showing:", opened(shown, spaces, "/spaces/ocnus"));
    say("opened, not open:", opened(shown, spaces, "/spaces/nowhere"));
    say("opened, on another machine:", opened(shown, spaces, "/spaces/away"));
    say("opened, no spaces:", opened(shown, [], "/spaces/physiq"));
    console.log("unchanged:", JSON.stringify([shown, bare, layouts, spaces]) === before);') ||
    { fail "$out"; return; }
  want='brainstorm-chat focused true null null
vibe, the block shown: [["layout.hide",{"id":"brainstorm-chat"}],["space.select",{"id":"s2"}]]
vibe, the block shown, with no hidden: [["layout.hide",{"id":"brainstorm-chat"}],["space.select",{"id":"s2"}]]
vibe, the block hidden: [["space.select",{"id":"s2"}]]
vibe, the space that is showing: [["space.select",{"id":"s1"}]]
default: [["space.select",{"id":"s2"}]]
showcase: [["space.select",{"id":"s2"}]]
no layout: [["space.select",{"id":"s2"}]]
opened, not showing: [["layout.hide",{"id":"brainstorm-chat"}],["space.select",{"id":"s2"}]]
opened, the block hidden: [["space.select",{"id":"s2"}]]
opened, default: [["space.select",{"id":"s2"}]]
opened, showing: []
opened, not open: []
opened, on another machine: []
opened, no spaces: []
unchanged: true'
  [ "$out" = "$want" ] || fail "show.js does not give the commands it should (< is wanted, > is what it gave):
$(diff <(printf '%s\n' "$want") <(printf '%s\n' "$out"))"
}

# main.js selects no space itself: it runs the commands show.js gives. A
# click on a space Herdr has open runs commands(layout(), open). A click on
# one it has not runs `space open`, and once that has answered with no error,
# opened(layout(), spaces(), s.folder), after DRAWN_MS: Herdr puts the first
# space back when it draws its next frame, which can come after the command
# has answered, and the panel has to see which space Herdr shows then. Each
# list is run by show(), with run, in the order given and with nothing
# awaited between two commands, so that Herdr draws no frame between them and
# the brainstorm mod cannot show the block again before the space is
# selected. Nothing else in the file runs a Herdr command but the dialog's
# word to the list, and the file names no command that selects a space, a
# tab, a pane or an agent.
#
# show.js imports nothing and reads nothing of the process it runs in, which
# is what lets node run it as Herdr does. It, the brainstorm mod and vibe.json
# name the block by the same id, so the block the panel hides is the one that
# mod shows again. The card list, Needs you and the Step counts section each
# take the space that is showing from Herdr's spaces(), the one active, so
# they follow once the selection holds.
case_spaces_panel_shows_a_space_with_show_js() {
  local f=$OCNUS_SPACES/main.js code shower pick runs from mod
  [ -f "$f" ] || { fail "there is no herdr/mods/ocnus-spaces/main.js"; return; }
  [ -f "$OCNUS_SPACES/show.js" ] || { fail "there is no herdr/mods/ocnus-spaces/show.js"; return; }
  # Its code, without the lines that are comments.
  code=$(grep -v '^ *//' "$f")
  grep -qxF 'import { commands, opened } from "./show.js";' <<<"$code" ||
    fail "main.js does not import commands and opened from show.js"
  from=$(sed -n -E 's/^(import .*|\}) from "(.*)";$/\2/p' <<<"$code" | LC_ALL=C sort | tr '\n' ' ')
  [ "$from" = './show.js gpui-base gpui-kit herdr ' ] ||
    fail "main.js imports from something other than Herdr's modules and show.js: $from"
  ! grep -qE '^import |require\(|process\.' <<<"$(grep -v '^ *//' "$OCNUS_SPACES/show.js")" ||
    fail "show.js imports something, or reads the process it runs in, so node cannot run it as Herdr does"
  # show() runs a list in order, and awaits nothing.
  shower=$(awk '/^  show\(list\) \{/{ on = 1 } on { print } on && /^  }/{ exit }' <<<"$code")
  [ "$(tr -d ' \n' <<<"$shower")" = 'show(list){for(const[name,args]oflist)run(name,args);}' ] ||
    fail "show() in main.js does not run each command of a list in order, and nothing else: $shower"
  # A click: the commands for a space that is open, and for one that is not,
  # those for the space once `space open` has answered with no error.
  pick=$(awk '/^  pick\(s, open, cx\) \{/{ on = 1 } on { print } on && /^  }/{ exit }' <<<"$code")
  [ -n "$pick" ] || { fail "main.js has no pick(s, open, cx)"; return; }
  grep -qxF '      this.show(commands(layout(), open));' <<<"$pick" ||
    fail "pick() does not run the commands show.js gives for a space that is open: $pick"
  awk '
    /await this\.ocnus\(\["space", "open", s\.name\]\)/ { answered = NR }
    /^      if \(failed !== null\) notify\(/ { if (answered) said = NR }
    /^      else cx\.timer\.after\(DRAWN_MS, \(\) => this\.show\(opened\(layout\(\), spaces\(\), s\.folder\)\)\);$/ {
      if (said && NR == said + 1) shown = 1
    }
    END { exit !shown }' <<<"$pick" ||
    fail "pick() does not run the commands show.js gives for the space it opened, DRAWN_MS after \`space open\` has answered with no error: $pick"
  grep -qxE 'const DRAWN_MS = [1-9][0-9]{2};' <<<"$code" ||
    fail "main.js does not wait a tenth of a second or more, and less than a second, for Herdr to draw: $(grep -F 'DRAWN_MS =' <<<"$code")"
  # Herdr's commands are run by show() alone, but for the dialog's word to
  # the list, and none that selects is named here: those are show.js's.
  runs=$(grep -n 'run(' <<<"$code" | grep -vF 'run(name, args)' | grep -vF 'run("ocnus-spaces.refresh")' || true)
  [ -z "$runs" ] || fail "main.js runs a Herdr command outside show(): $runs"
  runs=$(grep -nE '"(space\.(select|next|prev)|tab\.(select|next|prev)|pane\.(focus|go)|agent\.(focus|select|next|prev)|layout\.(hide|show|toggle))"' <<<"$code" || true)
  [ -z "$runs" ] || fail "main.js names a command that selects a space or hides a block, which is show.js's to give: $runs"
  # The block is one block: show.js's, the brainstorm mod's and vibe.json's.
  code=$(grep -v '^ *//' "$OCNUS_SPACES/show.js")
  grep -qxF 'export const CHAT = "brainstorm-chat";' <<<"$code" || fail "show.js does not name the brainstorm-chat block"
  grep -qF '["layout.hide", { id: CHAT }]' <<<"$code" || fail "show.js does not hide the block it names"
  grep -qxF 'const CHAT = "brainstorm-chat";' "$ROOT/herdr/mods/brainstorm/main.js" ||
    fail "the brainstorm mod does not name the brainstorm-chat block, which show.js hides"
  jq -e '[.. | objects | select(.id? == "brainstorm-chat")] | length == 1 and .[0].content == {agent: "focused"}' \
    "$ROOT/herdr/layouts/vibe.json" >/dev/null 2>&1 ||
    fail "vibe.json does not have one block brainstorm-chat, Herdr's agent block: $(jq -c '[.. | objects | select(.id? == "brainstorm-chat")]' "$ROOT/herdr/layouts/vibe.json" 2>&1)"
  # What follows the space that is showing takes it from Herdr.
  for mod in card-list needs-you step-counts; do
    grep -qE 'spaces\(\)\.find\(\(s\) => s\.active( && !s\.machine)?\)' "$ROOT/herdr/mods/$mod/main.js" ||
      fail "the $mod mod does not take the space that is showing from Herdr's spaces(), the one active"
  done
}

# --- the words --------------------------------------------------------------

# A group of repos is a space wherever ocnus speaks of one: in its help,
# its docs, the two READMEs and the files docs_files lists beside them, the
# skills, the prompts, the phase profiles and the template. Project is left
# for a Linear project. There is no `ocnus
# project` command to name, no projects mod and no --json key called project
# but the one `linear read --json` gives a card's Linear project in,
# "project": {"name"}, which is let through as it is written there.
# Each line that says project is read without the Linear project and the old
# names below, and a line that still says it is named. The glossary is not
# read for the word, since its entry for space says what project means.
#
# A space's folder is in spaces/ and its doc is SPACE.md, and the docs, the
# glossary too, say so. The old names, the projects/ folder and PROJECT.md,
# are named nowhere.
case_words_say_space() {
  local f name n
  "$E" help >"$TMP/help" || fail "help exited non-zero"
  : >"$TMP/left"
  : >"$TMP/old"
  for f in "$TMP/help" $(docs_files) "$ROOT/GLOSSARY.md" \
      "$ROOT"/skills/*/SKILL.md "$ROOT"/prompts/*.md "$ROOT"/agents/*.md \
      "$ROOT/herdr/spaces/template/SPACE.md"; do
    case $f in /*) ;; *) f=$ROOT/$f ;; esac
    [ -f "$f" ] || { fail "there is no $f"; continue; }
    name=${f#"$ROOT"/}
    [ "$f" != "$TMP/help" ] || name='ocnus help'
    grep -n -E 'PROJECT\.md|projects/|/projects([^A-Za-z]|$)' "$f" |
      sed "s#^#$name:#" >>"$TMP/old"
    [ "$f" != "$ROOT/GLOSSARY.md" ] || continue
    sed -E \
      -e 's/PROJECT\.md//g' \
      -e 's#[^[:space:]`"(]*/projects##g' \
      -e 's#projects/##g' \
      -e 's/"project": \{"name"\}//g' \
      -e 's/Linear projects?//g' \
      "$f" | grep -n -i project | cut -d: -f1 | while IFS= read -r n; do
        printf '%s:%s: %s\n' "$name" "$n" "$(sed -n "${n}p" "$f")"
      done >>"$TMP/left"
  done
  [ ! -s "$TMP/left" ] || fail "these lines say project for a space:"$'\n'"$(cat "$TMP/left")"
  [ ! -s "$TMP/old" ] || fail "these lines name projects/ or PROJECT.md:"$'\n'"$(cat "$TMP/old")"
  for f in "$ROOT/guide/spaces.md"; do
    name=${f#"$ROOT"/}
    grep -qF 'SPACE.md' "$f" || fail "$name does not name SPACE.md"
    grep -qF '.config/ocnus/spaces' "$f" || fail "$name does not say spaces are in ~/.config/ocnus/spaces"
  done
  grep -qF 'SPACE.md' "$ROOT/GLOSSARY.md" || fail "GLOSSARY.md does not name SPACE.md"
}
