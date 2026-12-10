# A case's spaces, and the parts of install it reads, made in the case's own
# shell rather than by starting the CLI: what `ocnus space new`, `space add`
# and `space team` write, as cli/lib/space.sh writes it, for a case that only
# needs a space to start from, and the settings file and the links in Claude
# Code's folders that install makes, for one that only needs those. A start
# of the CLI costs a case far more than these few files, and the demos make
# a space in nearly every case. The cases that test those commands still run
# them, and case_space_made_matches_the_commands in test/space.sh, and
# case_settings_made_matches_install and case_claude_links_made_match_install
# in test/install.sh, check, file for file, that these make what they make.
# Sourced by test/run.sh.

# The folder of the space $1, as cli/ocnus finds it.
space_home() { printf '%s\n' "${OCNUS_HOME:-$HOME/.config/ocnus}/spaces/$1"; }

# space_made <name> [<repo>...]: the space <name>, with the repos given, as
# `ocnus space new <name> [<repo>...]` makes it: SPACE.md from the template,
# with its name, the repos file, the links, and the trust entry in Claude
# Code's state file when there is one (trust_folder, in cli/lib/trust.sh).
# Fails the case, making nothing, when the space is there already.
space_made() {
  local name=$1 dir
  shift
  dir=$(space_home "$name")
  [ ! -e "$dir" ] || { fail "space_made: the space $name is there already"; return 1; }
  mkdir -p "$dir/links" &&
    sed "s/__NAME__/$name/" "$REPO/herdr/spaces/template/SPACE.md" > "$dir/SPACE.md" &&
    : > "$dir/repos" &&
    ln -s SPACE.md "$dir/CLAUDE.md" &&
    ln -s SPACE.md "$dir/AGENTS.md" || { fail "space_made: could not make the space $name"; return 1; }
  [ "$#" = 0 ] || space_repo_made "$name" "$@" || return 1
  space_trusted "$(cd -P "$dir" && pwd)"
}

# space_repo_made <space> <repo>...: each repo added to the space, as
# `ocnus space add` adds one: a line in repos, with ~/ for the home folder
# (store_repo), and its link in links/ (sync_links). Fails the case at a
# path that is not a repo, as the command refuses one.
space_repo_made() {
  local dir abs line
  dir=$(space_home "$1")
  shift
  for abs in "$@"; do
    [ -e "$abs/.git" ] || { fail "space_repo_made: $abs is not a git repo"; return 1; }
    abs=$(cd -P "$abs" && pwd)
    line=$abs
    case $abs in "$HOME"/*) line="~/${abs#"$HOME"/}" ;; esac
    printf '%s\n' "$line" >> "$dir/repos" && ln -s "$abs" "$dir/links/${abs##*/}" ||
      { fail "space_repo_made: could not add $abs to $dir"; return 1; }
  done
}

# space_team_made <space> <team key>...: the space's teams, as `ocnus space
# team` sets them: each key in upper case, once, in the order given, in
# place of the ones there.
space_team_made() {
  local dir
  dir=$(space_home "$1")
  shift
  printf '%s\n' "$@" | tr '[:lower:]' '[:upper:]' | awk '!seen[$0]++' > "$dir/teams"
}

# The folder $1, a real path, recorded as trusted in Claude Code's state
# file, as trust_folder records it: only when the file is there and is not a
# link, and jq is on the PATH, and with the file made again for its owner
# alone.
space_trusted() {
  local file=${CLAUDE_CONFIG_DIR:-$HOME}/.claude.json
  [ -f "$file" ] && [ ! -L "$file" ] && command -v jq >/dev/null 2>&1 || return 0
  [ "$(jq --arg d "$1" '.projects[$d].hasTrustDialogAccepted == true' "$file" 2>/dev/null)" != true ] || return 0
  (umask 077 && jq --arg d "$1" '.projects[$d].hasTrustDialogAccepted = true' "$file" > "$file.made") &&
    mv -f "$file.made" "$file" || fail "space_made: could not trust $1 in $file"
}

# --- what a case reads of install ---------------------------------------------

# settings_made: the settings file as `ocnus install` makes it on a machine
# with none, every profile on the default model at the default effort
# (settings_init and settings_default, in cli/lib/settings.sh), for a case
# that reads or changes the file and checks nothing else install does.
# case_settings_made_matches_install in test/install.sh checks it byte for
# byte against install's.
settings_made() {
  local file=${OCNUS_HOME:-$HOME/.config/ocnus}/settings.json
  mkdir -p "${file%/*}" && cat > "$file" <<'JSON' || fail "settings_made: could not write $file"
{
  "profiles": {
    "write-up": { "model": "opus", "effort": "xhigh" },
    "build": { "model": "opus", "effort": "xhigh" },
    "reviewer": { "model": "opus", "effort": "xhigh" },
    "verifier": { "model": "opus", "effort": "xhigh" }
  }
}
JSON
}

# claude_links_made: the links install makes in Claude Code's folders, as
# link_all and wanted, in cli/lib/links.sh, make them: each skill folder of
# the repo that holds a SKILL.md, in its skills folder, and each agent
# profile, agents/*.md, in its agents folder, under CLAUDE_CONFIG_DIR when it
# is set. For a case that starts an agent, which needs its skills and its
# profile, and checks nothing else install does.
# case_claude_links_made_match_install in test/install.sh checks them
# against install's.
claude_links_made() {
  local dir=${CLAUDE_CONFIG_DIR:-$HOME/.claude} s a
  mkdir -p "$dir/skills" "$dir/agents" || { fail "claude_links_made: could not make $dir's folders"; return 1; }
  for s in "$REPO"/skills/*/; do
    s=${s%/}
    [ -f "$s/SKILL.md" ] && [ ! -e "$dir/skills/${s##*/}" ] || continue
    ln -s "$s" "$dir/skills/${s##*/}" || fail "claude_links_made: could not link $s"
  done
  for a in "$REPO"/agents/*.md; do
    [ -f "$a" ] && [ ! -e "$dir/agents/${a##*/}" ] || continue
    ln -s "$a" "$dir/agents/${a##*/}" || fail "claude_links_made: could not link $a"
  done
}
