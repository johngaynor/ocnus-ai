# The model and effort each agent profile runs on, whether a merged card is
# archived, how the runs of ocnus's own tests use the processors,
# whether breakdown asks the human to approve a card, whether the review
# step asks the human before it sends the work back to the build step again,
# which account the agents run on, whether the watch starts the cards a
# merge frees, whether a slice starts on the slice below's pull request, what
# `ocnus update` installs, which code host ocnus works on, where each team's
# cards go in Linear at ocnus's moves, and which of ocnus's Herdr layouts are
# left out, kept in ocnus's settings file. Sourced by cli/ocnus.

# The file is $SETTINGS, ~/.config/ocnus/settings.json, beside the
# spaces. It is JSON, not lines of the env file: the settings button in
# Herdr, the agent-settings mod, reads and changes it through `ocnus
# profile`, `approval`, `linear archive`, `tests`, `billing`, `chain`,
# `stack` and `channel`, and the env file holds the keys. `linear moves`
# changes each team's map, and `forge` the code host, which the settings
# button does not show.
#   {"profiles": {"write-up": {"model": "opus", "effort": "xhigh"}, ...},
#    "archive": true, "tests": "queue", "approval": {"breakdown": false, "rebuild": false},
#    "billing": "api", "chain": false, "stack": true, "channel": "next",
#    "forge": "gitlab", "teams": {"ACME": {"moves": {"prs-open": "Code Review"}}},
#    "layouts": {"off": ["vibe"]}, "fast": ["LAB-548"], "tests_hosts": {"mac-b": "me@mac-b"},
#    "tests_send": true}
# `install` and `update` make it when it is missing, and never change one
# that is there, but for the layouts install is given with --leave-out. A
# profile or a value the file leaves out is the default.
# "archive" is true or false, and off when the file leaves it out; neither
# `install` nor `update` writes it, so archiving is on only once the human
# turns it on with `ocnus linear archive on` (archive.sh). "tests" is
# share or queue, and share when the file leaves it out; neither writes it
# either, so the test runs go one at a time only once the human sets it with
# `ocnus tests queue` (tests.sh). test/run.sh reads it with jq alone.
# "approval" is an object holding true or false for each approval there is,
# breakdown and rebuild, and an approval it leaves out is on; neither writes
# it, so breakdown approves a card by itself only once the human sets it
# with `ocnus approval --breakdown off`, and the review step sends the work
# back to the build step a second and a third time without asking only once
# the human sets it with `ocnus approval --rebuild off` (approval.sh).
# "billing" is subscription or api, and subscription when the file leaves it
# out; neither writes it, so the agents run on an Anthropic API key only once
# the human sets it with `ocnus billing api` (billing.sh). "chain" is
# true or false, and on when the file leaves it out; neither writes it, so
# the watch on the merges stops starting the cards a merge frees only once
# the human sets it with `ocnus chain off` (chain.sh). "stack" is true or
# false, and off when the file leaves it out; neither writes it, so a slice
# starts on the slice below's pull request only once the human turns it on
# with `ocnus stack on` (stack.sh). "channel" is release or next, and
# release when the file leaves it out; neither writes it, so `update`
# installs the latest merge build on an npm install only once the human sets
# it with `ocnus channel next` (channel.sh). "forge" is github or gitlab,
# and github when the file leaves it out; neither writes it, so ocnus opens,
# watches and records the merges of GitLab's merge requests in place of
# GitHub's pull requests only once the human sets it with `ocnus forge
# gitlab` (forge.sh). "teams" maps each team's key
# to the moves it maps, each to a status's name or to leave, and no team maps
# any when the file leaves it out; neither writes it, so a team's cards move
# by ocnus's own rule until the human maps a move with `ocnus linear moves`
# (moves.sh). "layouts" holds "off", the list of the layouts left out of
# Herdr, and none is left out when the file leaves it out; install writes it
# only when given --leave-out, and update never does, so a layout is left
# out only once the human runs `ocnus install --leave-out` (layouts.sh).
# "fast" is the list of the cards on the fast track, as ["LAB-548"], whose
# test runs that name areas skip the queue, and no card is on it when the
# file leaves it out; neither writes it, so a card is on it only once the
# human puts it there with `ocnus tests fast <card> on` (tests.sh).
# test/run.sh reads it with jq alone, as it reads "tests".
# "tests_hosts" maps the name of each machine a run of ocnus's own tests
# may be sent to, with OCNUS_TEST_ON, to its SSH destination, as
# {"mac-b": "me@mac-b"}, and names none when the file leaves it out; neither
# writes it, so a run is sent only once the human has set a machine up and
# named it there, with `ocnus tests host add` (tests_host_add), which only
# the human runs, or by hand, as
# guide/setting-up/test-runs-on-another-machine.md says (tests-away.sh).
# "tests_send" is true or false, and off when the file leaves it out;
# neither writes it, so a run that would wait its turn here goes by itself
# to a machine "tests_hosts" names that is free only once the human turns it
# on with `ocnus tests send on` (tests.sh, tests-away.sh).
# Any other value makes the file not valid settings.
#
# Each profile's values reach claude in their own way:
#   write-up, build     `task new` and `task build` start claude with
#                       --model= and --effort=, which beat the profile's own
#                       model and the human's own Claude Code settings:
#                       `task new` starts every card's agent on write-up's,
#                       a researched card's too, from its research step on
#   reviewer, verifier  written into the frontmatter of the ocnus-reviewer
#                       and ocnus-verifier subagents in $AGENTS_HOME, on a
#                       clone: a subagent runs on the model and effort its own
#                       file names (write_review_profiles below)

# The profiles, in the order they are listed: the phase profiles, then the
# dev profiles. There was a research profile too, until a researched card's
# research step came to run in its write-up session, on write-up's:
# settings_load skips the "research" entry every file install wrote before
# then still holds, and profile_set refuses it, saying so.
PROFILES='write-up build reviewer verifier'
DEFAULT_MODEL=opus
DEFAULT_EFFORT=xhigh
# claude's aliases for a model, each the latest of its kind.
MODEL_ALIASES='fable opus sonnet haiku'
# A model's full name: claude-opus-5-5, or claude-opus-5-5[1m] for its long
# context. Every letter is spelled out, as in valid_group.
MODEL_RE='^claude-[abcdefghijklmnopqrstuvwxyz0123456789.-]+(\[1m\])?$'
EFFORTS='low medium high xhigh max'
# What each of them takes, for the messages that refuse a value.
TAKES_PROFILE='write-up, build, reviewer or verifier'
TAKES_MODEL='an alias (fable, opus, sonnet or haiku) or a full model name, like claude-opus-5-5'
TAKES_EFFORT='low, medium, high, xhigh or max'

# Whether a word is one of the words after it.
one_of() {
  local want=$1 w
  shift
  for w in "$@"; do [ "$w" != "$want" ] || return 0; done
  return 1
}
# shellcheck disable=SC2086
is_profile() { one_of "${1-}" $PROFILES; }
# shellcheck disable=SC2086
is_effort() { one_of "${1-}" $EFFORTS; }
# shellcheck disable=SC2086
is_model() { one_of "${1-}" $MODEL_ALIASES || [[ ${1-} =~ $MODEL_RE ]]; }

# A profile's place in PROFILES, from 0.
profile_index() {
  local p i=0
  for p in $PROFILES; do
    [ "$p" != "$1" ] || { printf '%s' "$i"; return 0; }
    i=$((i + 1))
  done
  return 1
}

# What starts on each profile.
profile_for() {
  case $1 in
    write-up) say "task new" ;;
    build) say "task build" ;;
    reviewer) say "the ocnus-reviewer subagent" ;;
    verifier) say "the ocnus-verifier subagent" ;;
  esac
}

# --- reading the file -------------------------------------------------------

# What settings_load read: each profile's model and effort, in the order of
# PROFILES, the default where the file names none, whether archiving is on,
# true or false, how the test runs use the processors, share or queue,
# whether the breakdown approval and the rebuild approval are on, each true
# or false, which account the agents run on, subscription or api, whether
# the chain is on, true or false, whether stacking is on, true or false, what
# `update` installs, release or next, the forge, github or gitlab, and the
# layouts left out, a line each, as the file lists them, or nothing, and the
# cards on the fast track, a line each in capitals, as the file lists them,
# or nothing, the machines a test run may be sent to, a line each,
# "<name> <destination>", or nothing, and whether a run that would wait its
# turn goes by itself to one that is free, true or false. When the file cannot be read, SETTINGS_WHY says why, as a
# message that stops a command.
SET_MODELS=() SET_EFFORTS=() SET_ARCHIVE=false SET_TESTS=share SET_APPROVAL_BREAKDOWN=true SET_APPROVAL_REBUILD=true SET_BILLING=subscription
SET_CHAIN=true SET_STACK=false SET_CHANNEL=release SET_FORGE=github SET_LAYOUTS_OFF='' SET_FAST='' SET_HOSTS='' SET_SEND=false
SETTINGS_WHY='' SETTINGS_LOADED=0

# Every value the file holds, read with jq: one line for each profile it
# names, holding the profile, what its value is, its model and its effort,
# each as JSON and separated by tabs, so that no text in the file can add a
# line or a field. When the file has an "archive", a "tests", a "billing", a
# "chain", a "stack", a "channel", a "forge" or a "tests_send", a line
# @archive, @tests, @billing, @chain, @stack, @channel, @forge or @send and
# its value, as JSON, comes first: a profile's name is a JSON string, so
# it never starts with @. When it has an "approval" that is
# an object, a line @approval, the approval's name and its value, each as
# JSON, comes next for each approval it names. When it has a "layouts"
# that is an object whose "off" is a list of strings, a line @layouts and
# the layout, as JSON, comes next for each layout the list names. When it
# has a "fast" that is a list of card IDs, a line @fast and the card, in
# capitals, as JSON, comes next for each card the list names. When it has a
# "tests_hosts" that is an object of strings, a line @hosts, the machine's
# name and its destination, each as JSON, comes next for each machine it
# names. A line
# starting with ! says what is wrong with the file as a whole, an "approval",
# a "layouts", a "fast" or a "tests_hosts" of another shape among them, or a "teams" that is not each
# team's map, which teams_why in
# TEAMS_DEF (moves.sh) tells, and settings_load puts before this. -s reads
# every value in the file, so that an empty file, or one with two values, is
# caught.
SETTINGS_JQ='
  def layouts_why: "its \"layouts\" is " + (.layouts | tojson) + ", which is not an object like {\"off\":[\"vibe\"]}";
  def fast_why: "its \"fast\" is " + (.fast | tojson) + ", which is not a list of card IDs like [\"LAB-548\"]";
  def hosts_why: "its \"tests_hosts\" is " + (.tests_hosts | tojson) + ", which is not an object of each machine'"'"'s name to its SSH destination like {\"mac-b\":\"me@mac-b\"}";
  if length == 0 then "!it is empty"
  elif length > 1 then "!it holds more than one JSON value"
  else .[0] |
    if type != "object" then "!it is not a JSON object"
    else
      (if has("teams") then (.teams | teams_why | if . == null then empty else "!" + . end) else empty end),
      (if has("archive") then "@archive\t" + (.archive | tojson) else empty end),
      (if has("tests") then "@tests\t" + (.tests | tojson) else empty end),
      (if has("billing") then "@billing\t" + (.billing | tojson) else empty end),
      (if has("chain") then "@chain\t" + (.chain | tojson) else empty end),
      (if has("stack") then "@stack\t" + (.stack | tojson) else empty end),
      (if has("channel") then "@channel\t" + (.channel | tojson) else empty end),
      (if has("forge") then "@forge\t" + (.forge | tojson) else empty end),
      (if has("tests_send") then "@send\t" + (.tests_send | tojson) else empty end),
      (if has("approval") | not then empty
       elif (.approval | type) != "object"
         then "!its \"approval\" is " + (.approval | tojson) + ", which is not an object like {\"breakdown\":false}"
       else .approval | to_entries[] | ["@approval", (.key | tojson), (.value | tojson)] | join("\t")
       end),
      (if has("layouts") | not then empty
       elif (.layouts | type) != "object" then "!" + layouts_why
       elif (.layouts.off | type) != "array" then "!" + layouts_why
       elif any(.layouts.off[]; type != "string") then "!" + layouts_why
       else .layouts.off[] | "@layouts\t" + tojson
       end),
      (if has("fast") | not then empty
       elif (.fast | type) != "array" then "!" + fast_why
       elif any(.fast[]; type != "string") then "!" + fast_why
       elif any(.fast[]; test("^[A-Za-z][A-Za-z0-9]*-[0-9]+$") | not) then "!" + fast_why
       else .fast[] | "@fast\t" + (ascii_upcase | tojson)
       end),
      (if has("tests_hosts") | not then empty
       elif (.tests_hosts | type) != "object" then "!" + hosts_why
       elif any(.tests_hosts[]; type != "string") then "!" + hosts_why
       else .tests_hosts | to_entries[] | ["@hosts", (.key | tojson), (.value | tojson)] | join("\t")
       end),
      (if .profiles == null then empty
       elif (.profiles | type) != "object" then "!its \"profiles\" is not an object"
       else .profiles | to_entries[] |
         [(.key | tojson), (.value | type),
          (if (.value | type) == "object" then (.value.model | tojson), (.value.effort | tojson)
           else "null", "null" end)] | join("\t")
       end)
    end
  end'

# A JSON string's text, when it is a plain one; anything else as it is, so
# that it is refused and shown as the file has it.
json_plain() {
  case $1 in
    \"*\\*) printf '%s' "$1" ;;
    \"*\") local s=${1#\"}; printf '%s' "${s%\"}" ;;
    *) printf '%s' "$1" ;;
  esac
}

# Read the settings file into SET_MODELS, SET_EFFORTS, SET_ARCHIVE,
# SET_TESTS, SET_APPROVAL_BREAKDOWN, SET_APPROVAL_REBUILD, SET_BILLING,
# SET_CHAIN, SET_STACK, SET_CHANNEL, SET_FORGE, SET_LAYOUTS_OFF, SET_FAST,
# SET_HOSTS and SET_SEND, or
# return 1 with SETTINGS_WHY saying what is wrong. With no file there is
# nothing to read, and no jq is needed.
settings_load() {
  local out name kind model effort p i why=''
  SET_MODELS=() SET_EFFORTS=() SET_ARCHIVE=false SET_TESTS=share SET_APPROVAL_BREAKDOWN=true SET_APPROVAL_REBUILD=true SET_BILLING=subscription
  SET_CHAIN=true SET_STACK=false SET_CHANNEL=release SET_FORGE=github SET_LAYOUTS_OFF='' SET_FAST='' SET_HOSTS='' SET_SEND=false
  SETTINGS_WHY='' SETTINGS_LOADED=0
  for p in $PROFILES; do SET_MODELS+=("$DEFAULT_MODEL"); SET_EFFORTS+=("$DEFAULT_EFFORT"); done
  if [ ! -e "$SETTINGS" ] && [ ! -L "$SETTINGS" ]; then SETTINGS_LOADED=1; return 0; fi
  if [ ! -f "$SETTINGS" ]; then
    SETTINGS_WHY="$SETTINGS is not a file, and ocnus reads each profile's model and effort from a file there. Move it aside, then run: ocnus update"
    return 1
  fi
  if [ ! -r "$SETTINGS" ]; then
    SETTINGS_WHY="cannot read $SETTINGS, which holds each profile's model and effort. Check its owner and permissions, then run this again."
    return 1
  fi
  if ! command -v jq >/dev/null 2>&1; then
    SETTINGS_WHY="jq is not installed, so $SETTINGS, which holds each profile's model and effort, cannot be read. Install it, then run this again."
    return 1
  fi
  if ! out=$(jq -rs "$TEAMS_DEF$SETTINGS_JQ" "$SETTINGS" 2>&1); then
    why="it is not JSON ($(printf '%s' "$out" | head -n 1 | sed 's/^jq: //'))"
  else
    while IFS=$'\t' read -r name kind model effort; do
      [ -n "$name" ] || continue
      case $name in '!'*) why=${name#!}; break ;; esac
      if [ "$name" = @archive ]; then
        case $kind in
          true | false) SET_ARCHIVE=$kind ;;
          *) why="its \"archive\" is $kind, which is not true or false"; break ;;
        esac
        continue
      fi
      if [ "$name" = @tests ]; then
        case $kind in
          '"share"' | '"queue"') SET_TESTS=$(json_plain "$kind") ;;
          *) why="its \"tests\" is $kind, which is not share or queue"; break ;;
        esac
        continue
      fi
      if [ "$name" = @billing ]; then
        case $kind in
          '"subscription"' | '"api"') SET_BILLING=$(json_plain "$kind") ;;
          *) why="its \"billing\" is $kind, which is not subscription or api"; break ;;
        esac
        continue
      fi
      if [ "$name" = @chain ]; then
        case $kind in
          true | false) SET_CHAIN=$kind ;;
          *) why="its \"chain\" is $kind, which is not true or false"; break ;;
        esac
        continue
      fi
      if [ "$name" = @stack ]; then
        case $kind in
          true | false) SET_STACK=$kind ;;
          *) why="its \"stack\" is $kind, which is not true or false"; break ;;
        esac
        continue
      fi
      if [ "$name" = @channel ]; then
        case $kind in
          '"release"' | '"next"') SET_CHANNEL=$(json_plain "$kind") ;;
          *) why="its \"channel\" is $kind, which is not release or next"; break ;;
        esac
        continue
      fi
      if [ "$name" = @send ]; then
        case $kind in
          true | false) SET_SEND=$kind ;;
          *) why="its \"tests_send\" is $kind, which is not true or false"; break ;;
        esac
        continue
      fi
      if [ "$name" = @forge ]; then
        case $kind in
          '"github"' | '"gitlab"') SET_FORGE=$(json_plain "$kind") ;;
          *) why="its \"forge\" is $kind, which is not github or gitlab"; break ;;
        esac
        continue
      fi
      # A layout left out, which the file may name whether or not ocnus
      # ships it: layout_left_out (layouts.sh) reads only the ones it does.
      if [ "$name" = @layouts ]; then
        SET_LAYOUTS_OFF=${SET_LAYOUTS_OFF:+$SET_LAYOUTS_OFF$'\n'}$(json_plain "$kind")
        continue
      fi
      # A card on the fast track, its ID checked by SETTINGS_JQ.
      if [ "$name" = @fast ]; then
        SET_FAST=${SET_FAST:+$SET_FAST$'\n'}$(json_plain "$kind")
        continue
      fi
      # A machine a test run may be sent to: its name, in kind, as a
      # machine's name is (machine_valid, machine.sh), and its SSH
      # destination, in model, which may not start with -, so that ssh
      # cannot take it for an option.
      if [ "$name" = @hosts ]; then
        if ! machine_valid "$(json_plain "$kind")" || ! tests_host_valid "$(json_plain "$model")"; then
          why="its \"tests_hosts\" has $kind: $model, which is not a machine's name, like mac-b, and an SSH destination, like me@mac-b"
          break
        fi
        SET_HOSTS=${SET_HOSTS:+$SET_HOSTS$'\n'}"$(json_plain "$kind") $(json_plain "$model")"
        continue
      fi
      # The approval's name is in kind, and its value in model.
      if [ "$name" = @approval ]; then
        case $kind in
          '"breakdown"' | '"rebuild"') ;;
          *) why="its \"approval\" names $kind, which is not an approval: breakdown and rebuild are the only ones"; break ;;
        esac
        case $model in
          true | false) ;;
          *) why="its \"approval\" has $kind: $model, which is not true or false"; break ;;
        esac
        if [ "$kind" = '"breakdown"' ]; then SET_APPROVAL_BREAKDOWN=$model; else SET_APPROVAL_REBUILD=$model; fi
        continue
      fi
      p=$(json_plain "$name")
      # The research profile that is no more, which the file is left
      # holding: it is the human's, so it is never rewritten to drop it.
      [ "$name" != '"research"' ] || continue
      if ! is_profile "$p"; then why="it names the profile $name, which is not one of $TAKES_PROFILE"; break; fi
      if [ "$kind" != object ]; then why="its profile $name is a $kind, not an object holding a model and an effort"; break; fi
      i=$(profile_index "$p")
      if [ "$model" != null ]; then
        if ! is_model "$(json_plain "$model")"; then why="the model of $p is $model, which is not $TAKES_MODEL"; break; fi
        SET_MODELS[$i]=$(json_plain "$model")
      fi
      if [ "$effort" != null ]; then
        if ! is_effort "$(json_plain "$effort")"; then why="the effort of $p is $effort, which is not $TAKES_EFFORT"; break; fi
        SET_EFFORTS[$i]=$(json_plain "$effort")
      fi
    done <<< "$out"
  fi
  if [ -n "$why" ]; then
    SETTINGS_WHY="$SETTINGS is not valid settings: $why. Fix that in the file, or move the file aside to go back to the defaults."
    return 1
  fi
  SETTINGS_LOADED=1
}

# Read the settings file, or stop, saying what is wrong with it.
settings_check() { settings_load || die "$SETTINGS_WHY"; }

# Whether $1 is an SSH destination "tests_hosts" may name: letters, digits,
# ., _, @ and - alone, spelt out as in valid_group, not starting with -.
TESTS_HOST_CHARS='abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._@-'
tests_host_valid() {
  case ${1:-} in '' | -* | *[!$TESTS_HOST_CHARS]*) return 1 ;; esac
}

# A profile's model and effort, the default where the file names none.
profile_model() {
  [ "$SETTINGS_LOADED" = 1 ] || settings_check
  printf '%s\n' "${SET_MODELS[$(profile_index "$1")]}"
}
profile_effort() {
  [ "$SETTINGS_LOADED" = 1 ] || settings_check
  printf '%s\n' "${SET_EFFORTS[$(profile_index "$1")]}"
}

# --- making and changing the file -------------------------------------------

# The file `install` and `update` make: every profile on the default model at
# the default effort.
settings_default() {
  local p sep=''
  printf '{\n  "profiles": {\n'
  for p in $PROFILES; do
    printf '%s    "%s": { "model": "%s", "effort": "%s" }' "$sep" "$p" "$DEFAULT_MODEL" "$DEFAULT_EFFORT"
    sep=$',\n'
  done
  printf '\n  }\n}\n'
}

# Make the settings file when there is none. One that is there is the
# human's, so it is never changed, even when it is not valid settings.
settings_init() {
  local tmp=$SETTINGS.ocnus.$$
  [ ! -e "$SETTINGS" ] && [ ! -L "$SETTINGS" ] || return 0
  mkdir -p "${SETTINGS%/*}"
  if settings_default > "$tmp" && mv -f "$tmp" "$SETTINGS"; then
    say "  made     $SETTINGS (every profile on $DEFAULT_MODEL at $DEFAULT_EFFORT effort)"
  else
    rm -f "$tmp"
    note "  note     could not make $SETTINGS, so every profile runs on $DEFAULT_MODEL at $DEFAULT_EFFORT effort"
  fi
}

# Change the settings file, as every command that sets a value in it does:
# run the file through a jq filter into a new file beside it, check the new
# file, and only then move it into the old one's place, so that a failure
# leaves the file as it was. With no file yet, the new one starts from the
# defaults, so that it names every profile. The filter's own jq args, such
# as --arg, come after it, and after -- comes the setter's own check: a
# command and its args that print what the new file holds, which runs with
# the new file loaded as the settings and must print <want>. Once the new
# file is in place, the settings are read from it, so that what the setter
# says next reads the new values.
#   settings_write <want> <jq filter> [<jq arg>...] -- <check> [<check arg>...]
# as in: settings_write true '.chain = $on' --argjson on true -- settings_value SET_CHAIN
settings_write() {
  local want=$1 filter=$2 tmp ok=0
  local -a args=()
  shift 2
  while [ "$#" -gt 0 ] && [ "$1" != -- ]; do args+=("$1"); shift; done
  [ "$#" -gt 1 ] || die "settings_write takes a check after --, so $SETTINGS was not changed."
  shift
  need_jq
  settings_check
  mkdir -p "${SETTINGS%/*}"
  tmp=$SETTINGS.ocnus.$$
  if { if [ -e "$SETTINGS" ]; then cat "$SETTINGS"; else settings_default; fi; } |
      jq "$filter" ${args[@]+"${args[@]}"} > "$tmp" 2>/dev/null &&
    [ "$(SETTINGS=$tmp; settings_load && "$@")" = "$want" ] &&
    mv -f "$tmp" "$SETTINGS"; then
    ok=1
  fi
  rm -f "$tmp"
  [ "$ok" = 1 ] || die "could not change $SETTINGS, so it is as it was."
  settings_check
}

# The value of the variable named $1: the check settings_write runs for a
# setting that settings_load reads into a variable of its own, such as
# SET_CHAIN.
settings_value() { printf '%s' "${!1}"; }

need_jq() {
  command -v jq >/dev/null 2>&1 ||
    die "jq is not installed, and ocnus reads and changes $SETTINGS with it. Install it, then run this again."
}

# ocnus profile ls [--json]: each profile's model and effort, and what
# starts on it. --json prints them as one line for programs, with the models
# and efforts there are to choose from; the agent-settings mod reads it.
profile_ls() {
  local json=0 p sep=''
  case ${1:-} in
    --json) json=1 ;;
    '') ;;
    *) die "unknown option for profile ls: $1" ;;
  esac
  [ "$#" -le 1 ] || die "usage: ocnus profile ls [--json]"
  need_jq
  settings_check
  if [ "$json" = 0 ]; then
    for p in $PROFILES; do
      printf '%-9s %-8s %-7s %s\n' "$p" "$(profile_model "$p")" "$(profile_effort "$p")" "$(profile_for "$p")"
    done
    [ -e "$SETTINGS" ] || say "(no $SETTINGS, so these are the defaults; ocnus update makes the file)"
    return
  fi
  printf '{"file":"%s","profiles":[' "$(json_str "$SETTINGS")"
  for p in $PROFILES; do
    printf '%s{"name":"%s","model":"%s","effort":"%s","for":"%s"}' "$sep" "$p" \
      "$(json_str "$(profile_model "$p")")" "$(profile_effort "$p")" "$(profile_for "$p")"
    sep=,
  done
  printf '],"models":['
  sep=''
  for p in $MODEL_ALIASES; do printf '%s"%s"' "$sep" "$p"; sep=,; done
  printf '],"efforts":['
  sep=''
  for p in $EFFORTS; do printf '%s"%s"' "$sep" "$p"; sep=,; done
  printf ']}\n'
}

# ocnus profile set <profile> <model|effort> <value>: change one value in
# the settings file, with settings_write. Everything is checked before the
# file is touched, and the new file is checked before it takes the old one's
# place, so a refusal or a failure leaves the file as it was.
profile_set() {
  local p=${1:-} field=${2:-} value=${3:-}
  [ "$#" -eq 3 ] ||
    die "usage: ocnus profile set <profile> <model|effort> <value>, like: ocnus profile set build effort high"
  [ "$p" != research ] ||
    die "There is no research profile any more: a researched card's research step runs in its write-up session, on the write-up profile. Set that one instead, like: ocnus profile set write-up effort high"
  is_profile "$p" || die "'$p' is not a profile. It takes $TAKES_PROFILE."
  case $field in
    model) is_model "$value" || die "'$value' is not a model. A model is $TAKES_MODEL." ;;
    effort) is_effort "$value" || die "'$value' is not an effort. An effort is $TAKES_EFFORT." ;;
    *) die "'$field' is not something a profile sets. It takes model or effort, like: ocnus profile set $p effort high" ;;
  esac
  settings_write "$value" '.profiles[$p][$f] = $v' --arg p "$p" --arg f "$field" --arg v "$value" -- "profile_$field" "$p"
  say "The $p profile's $field is $value now."
  case $p in
    write-up) say "The next ocnus task new for a card to write up starts with it." ;;
    build) say "The next ocnus task build starts with it." ;;
    *) if is_clone; then write_review_profiles "$p"
       else say "Only a clone of ocnus has the review subagents, so nothing else was changed."
       fi ;;
  esac
}

# --- the review subagents ---------------------------------------------------

# The subagents for work on ocnus itself, ocnus-reviewer and
# ocnus-verifier, are .claude/profiles/<name>.md in the repo. They are
# written into $AGENTS_HOME with the model and effort the settings file names,
# rather than linked as the other profiles are: a subagent runs on the model
# and effort of its own frontmatter, the Agent tool takes no effort, and the
# files in the repo are the same in every checkout and worktree. They are out
# of .claude/agents/, because Claude Code prefers the agent of the repo it
# runs in to a person's of the same name. Only a clone writes them, since only a clone
# works on ocnus.
REVIEW_SOURCES=$REPO/.claude/profiles
# The comment that marks a file in $AGENTS_HOME as one ocnus wrote,
# followed by the file it was written from. ocnus replaces, and removes,
# only a file with this line in its frontmatter.
REVIEW_MARK='# Written by ocnus from '

# The settings profile of a source: ocnus-reviewer.md is the reviewer's.
review_profile_of() { local n=${1##*/}; n=${n%.md}; printf '%s' "${n#ocnus-}"; }

# The text ocnus writes for a source: the source, with model:, effort:
# and the mark after its tools: line, or at the end of its frontmatter.
#   $1 the source   $2 the model   $3 the effort
review_text() {
  SRC=$1 MODEL=$2 EFFORT=$3 MARK=$REVIEW_MARK P=$(review_profile_of "$1") awk '
    function extra() {
      print "model: " ENVIRON["MODEL"]
      print "effort: " ENVIRON["EFFORT"]
      print ENVIRON["MARK"] ENVIRON["SRC"]
      print "# Change its model and effort with: ocnus profile set " ENVIRON["P"] " model|effort <value>"
      done = 1
    }
    NR == 1 { print; head = ($0 == "---"); next }
    head && $0 == "---" { if (!done) extra(); print; head = 0; next }
    head && /^(model|effort):/ { next }
    { print }
    head && !done && /^tools:/ { extra() }
  ' "$1"
}

# The source a file in $AGENTS_HOME says ocnus wrote it from, or nothing
# when ocnus did not write it: a link, or a file with no mark in its
# frontmatter, is someone else's.
review_source_of() {
  [ -f "$1" ] && [ ! -L "$1" ] || return 0
  MARK=$REVIEW_MARK awk '
    NR == 1 { if ($0 != "---") exit; next }
    $0 == "---" { exit }
    index($0, ENVIRON["MARK"]) == 1 { print substr($0, length(ENVIRON["MARK"]) + 1); exit }
  ' "$1" 2>/dev/null || true
}

# written | stale | missing | skipped (someone else's file is there). With
# $3 set, the settings could not be read, so a file of ocnus's is taken
# as written without comparing it.
review_state() {
  local src=$1 dst=$2 unread=${3:-} p
  if [ ! -e "$dst" ] && [ ! -L "$dst" ]; then echo missing; return; fi
  [ -n "$(review_source_of "$dst")" ] || { echo skipped; return; }
  [ -z "$unread" ] || { echo written; return; }
  p=$(review_profile_of "$src")
  if [ "$(cat "$dst")" = "$(review_text "$src" "$(profile_model "$p")" "$(profile_effort "$p")")" ]; then
    echo written
  else
    echo stale
  fi
}

# Write each review subagent into $AGENTS_HOME, or only the profile named,
# where it is missing or stale, and remove one ocnus wrote whose source
# is no longer in the repo. A file of someone else's is left alone. Nothing is
# written when the settings cannot be read, and none of it stops the command
# it is part of.
write_review_profiles() {
  local only=${1:-} src dst p model effort tmp from
  is_clone || return 0
  [ -d "$REVIEW_SOURCES" ] || [ -d "$AGENTS_HOME" ] || return 0
  if ! settings_load; then
    note "  skipped  the review subagents: $SETTINGS_WHY"
    return 0
  fi
  for src in "$REVIEW_SOURCES"/*.md; do
    [ -f "$src" ] || continue
    p=$(review_profile_of "$src")
    is_profile "$p" || continue
    [ -z "$only" ] || [ "$p" = "$only" ] || continue
    dst=$AGENTS_HOME/${src##*/}
    model=$(profile_model "$p") effort=$(profile_effort "$p")
    case $(review_state "$src" "$dst") in
      written) [ -z "$only" ] || say "  written  $(label "$dst") ($model, $effort effort)" ;;
      missing | stale)
        mkdir -p "$AGENTS_HOME"
        tmp=$dst.ocnus.$$
        if review_text "$src" "$model" "$effort" > "$tmp" && mv -f "$tmp" "$dst"; then
          say "  wrote    $(label "$dst") ($model, $effort effort)"
        else
          rm -f "$tmp"
          note "  skipped  $(label "$dst") (it could not be written)"
        fi
        ;;
      skipped) note "  skipped  $(label "$dst") (a file of your own is there; move it aside to use ocnus's)" ;;
    esac
  done
  [ -z "$only" ] || return 0
  for dst in "$AGENTS_HOME"/*.md; do
    from=$(review_source_of "$dst")
    case $from in "$REVIEW_SOURCES"/*) ;; *) continue ;; esac
    [ ! -e "$from" ] || continue
    rm -f "$dst"
    say "  removed  $(label "$dst") (no longer in the repo)"
  done
}

# Each review subagent in $AGENTS_HOME that this ocnus wrote, a line each,
# for uninstall: a file whose mark names a source in $REVIEW_SOURCES. A file
# with no mark, a link, and one written from another clone's sources are
# someone else's, and are not listed.
our_review_profiles() {
  local dst
  for dst in "$AGENTS_HOME"/*.md; do
    case $(review_source_of "$dst") in "$REVIEW_SOURCES"/*) printf '%s\n' "$dst" ;; esac
  done
}

# Undo write_review_profiles, for uninstall: remove each review subagent
# our_review_profiles lists, saying each one.
remove_review_profiles() {
  local dst removed=0
  while IFS= read -r dst; do
    if rm -f "$dst" 2>/dev/null; then
      say "  removed  $(label "$dst")"
      removed=$((removed + 1))
    else
      note "  problem  could not remove $(label "$dst"). Remove it yourself."
    fi
  done < <(our_review_profiles)
  [ "$removed" -gt 0 ] || say "  no dev profile of this ocnus is there"
}

cmd_profile() {
  case ${1:-} in
    ls | list) shift; profile_ls "$@" ;;
    set) shift; profile_set "$@" ;;
    *) die "usage: ocnus profile ls [--json], or: ocnus profile set <profile> <model|effort> <value> (see: ocnus help)" ;;
  esac
}
